-- ============================================================================
-- Fill NULL values in eicu_sepsis_initial_state
-- Strategy: 
--   1. Try to fill gcs_score and sofa_score from available data
--   2. Fill remaining NULLs with global mean of that column
-- ============================================================================

-- ============================================================================
-- PART A: Fill gcs_score
-- For patients still NULL, try additional sources from nurseCharting
-- (GCS sub-scores: Eyes, Motor, Verbal separately)
-- ============================================================================

-- Try GCS from sub-component sum in nurseCharting
-- Some hospitals record Eyes/Motor/Verbal separately instead of total
UPDATE eicu_sepsis_initial_state s
INNER JOIN (
    SELECT 
        nc_e.patientunitstayid,
        (nc_e.eyes_val + nc_m.motor_val + nc_v.verbal_val) AS gcs_total
    FROM (
        SELECT patientunitstayid, 
               CAST(nursingchartvalue AS DECIMAL(5,2)) AS eyes_val
        FROM nursecharting
        WHERE patientunitstayid IN (
            SELECT patientunitstayid FROM eicu_sepsis_initial_state WHERE gcs_score IS NULL
        )
        AND nursingchartoffset >= 0
        AND LOWER(nursingchartcelltypevalname) = 'eyes'
        AND nursingchartvalue REGEXP '^[0-9]+$'
        AND CAST(nursingchartvalue AS UNSIGNED) BETWEEN 1 AND 4
        GROUP BY patientunitstayid
        HAVING MIN(nursingchartoffset) = MIN(nursingchartoffset)
    ) nc_e
    INNER JOIN (
        SELECT patientunitstayid,
               CAST(nursingchartvalue AS DECIMAL(5,2)) AS motor_val
        FROM nursecharting
        WHERE patientunitstayid IN (
            SELECT patientunitstayid FROM eicu_sepsis_initial_state WHERE gcs_score IS NULL
        )
        AND nursingchartoffset >= 0
        AND LOWER(nursingchartcelltypevalname) = 'motor'
        AND nursingchartvalue REGEXP '^[0-9]+$'
        AND CAST(nursingchartvalue AS UNSIGNED) BETWEEN 1 AND 6
        GROUP BY patientunitstayid
    ) nc_m ON nc_e.patientunitstayid = nc_m.patientunitstayid
    INNER JOIN (
        SELECT patientunitstayid,
               CAST(nursingchartvalue AS DECIMAL(5,2)) AS verbal_val
        FROM nursecharting
        WHERE patientunitstayid IN (
            SELECT patientunitstayid FROM eicu_sepsis_initial_state WHERE gcs_score IS NULL
        )
        AND nursingchartoffset >= 0
        AND LOWER(nursingchartcelltypevalname) = 'verbal'
        AND nursingchartvalue REGEXP '^[0-9]+$'
        AND CAST(nursingchartvalue AS UNSIGNED) BETWEEN 1 AND 5
        GROUP BY patientunitstayid
    ) nc_v ON nc_e.patientunitstayid = nc_v.patientunitstayid
) g ON s.patientunitstayid = g.patientunitstayid
SET s.gcs_score = g.gcs_total
WHERE s.gcs_score IS NULL;

SELECT 'PART A DONE: gcs_score additional fill from sub-components' AS progress;
SELECT 
    SUM(gcs_score IS NOT NULL) AS gcs_filled,
    SUM(gcs_score IS NULL) AS gcs_still_null
FROM eicu_sepsis_initial_state;


-- ============================================================================
-- PART B: Fill bilirubin from lab (needed for SOFA liver component)
-- Add a temporary column, fill it, use for SOFA, then drop
-- ============================================================================

ALTER TABLE eicu_sepsis_initial_state ADD COLUMN bilirubin FLOAT DEFAULT NULL;

UPDATE eicu_sepsis_initial_state s
INNER JOIN (
    SELECT l.patientunitstayid, l.labresult AS val
    FROM lab l
    INNER JOIN (
        SELECT patientunitstayid, MIN(labresultoffset) AS min_offset
        FROM lab
        WHERE patientunitstayid IN (SELECT patientunitstayid FROM patient3)
          AND labresultoffset >= 0
          AND LOWER(labname) = 'total bilirubin'
          AND labresult IS NOT NULL
        GROUP BY patientunitstayid
    ) first_t ON l.patientunitstayid = first_t.patientunitstayid 
             AND l.labresultoffset = first_t.min_offset
    WHERE LOWER(l.labname) = 'total bilirubin' AND l.labresult IS NOT NULL
) t ON s.patientunitstayid = t.patientunitstayid
SET s.bilirubin = t.val;

SELECT 'PART B DONE: bilirubin fetched for SOFA calculation' AS progress;
SELECT 
    SUM(bilirubin IS NOT NULL) AS bilirubin_filled,
    SUM(bilirubin IS NULL) AS bilirubin_null
FROM eicu_sepsis_initial_state;


-- ============================================================================
-- PART C: Calculate SOFA score
-- SOFA = Respiration + Coagulation + Liver + Cardiovascular + CNS + Renal
-- Each component: 0-4 points, total: 0-24
--
-- Respiration (PaO2/FiO2 ratio):
--   >= 400 -> 0, < 400 -> 1, < 300 -> 2, < 200 -> 3, < 100 -> 4
-- Coagulation (Platelets x10^3/uL):
--   >= 150 -> 0, < 150 -> 1, < 100 -> 2, < 50 -> 3, < 20 -> 4
-- Liver (Bilirubin mg/dL):
--   < 1.2 -> 0, 1.2-1.9 -> 1, 2.0-5.9 -> 2, 6.0-11.9 -> 3, >= 12 -> 4
-- Cardiovascular (MAP):
--   MAP >= 70 -> 0, MAP < 70 -> 1
--   (vasopressor info not available in initial state, simplified to MAP only)
-- CNS (GCS):
--   15 -> 0, 13-14 -> 1, 10-12 -> 2, 6-9 -> 3, < 6 -> 4
-- Renal (Creatinine mg/dL):
--   < 1.2 -> 0, 1.2-1.9 -> 1, 2.0-3.4 -> 2, 3.5-4.9 -> 3, >= 5.0 -> 4
-- ============================================================================

UPDATE eicu_sepsis_initial_state
SET sofa_score = 
    -- Respiration component
    COALESCE(
        CASE 
            WHEN pao2_fio2_ratio IS NULL THEN NULL
            WHEN pao2_fio2_ratio >= 400 THEN 0
            WHEN pao2_fio2_ratio >= 300 THEN 1
            WHEN pao2_fio2_ratio >= 200 THEN 2
            WHEN pao2_fio2_ratio >= 100 THEN 3
            ELSE 4
        END, 0)
    +
    -- Coagulation component
    COALESCE(
        CASE 
            WHEN platelet IS NULL THEN NULL
            WHEN platelet >= 150 THEN 0
            WHEN platelet >= 100 THEN 1
            WHEN platelet >= 50 THEN 2
            WHEN platelet >= 20 THEN 3
            ELSE 4
        END, 0)
    +
    -- Liver component
    COALESCE(
        CASE 
            WHEN bilirubin IS NULL THEN NULL
            WHEN bilirubin < 1.2 THEN 0
            WHEN bilirubin < 2.0 THEN 1
            WHEN bilirubin < 6.0 THEN 2
            WHEN bilirubin < 12.0 THEN 3
            ELSE 4
        END, 0)
    +
    -- Cardiovascular component (MAP only, no vasopressor info)
    COALESCE(
        CASE 
            WHEN mean_bp IS NULL THEN NULL
            WHEN mean_bp >= 70 THEN 0
            ELSE 1
        END, 0)
    +
    -- CNS component
    COALESCE(
        CASE 
            WHEN gcs_score IS NULL THEN NULL
            WHEN gcs_score >= 15 THEN 0
            WHEN gcs_score >= 13 THEN 1
            WHEN gcs_score >= 10 THEN 2
            WHEN gcs_score >= 6 THEN 3
            ELSE 4
        END, 0)
    +
    -- Renal component
    COALESCE(
        CASE 
            WHEN creatinine IS NULL THEN NULL
            WHEN creatinine < 1.2 THEN 0
            WHEN creatinine < 2.0 THEN 1
            WHEN creatinine < 3.5 THEN 2
            WHEN creatinine < 5.0 THEN 3
            ELSE 4
        END, 0);

SELECT 'PART C DONE: sofa_score calculated' AS progress;
SELECT 
    SUM(sofa_score IS NOT NULL) AS sofa_filled,
    ROUND(AVG(sofa_score), 2) AS avg_sofa,
    MIN(sofa_score) AS min_sofa,
    MAX(sofa_score) AS max_sofa
FROM eicu_sepsis_initial_state;

-- Drop temporary bilirubin column
ALTER TABLE eicu_sepsis_initial_state DROP COLUMN bilirubin;

SELECT 'Bilirubin column dropped' AS progress;


-- ============================================================================
-- PART D: Fill remaining NULLs with global mean
-- For each numeric column, calculate the mean of non-null values,
-- then fill NULLs with that mean
-- ============================================================================

-- Calculate global means into a temp table
DROP TABLE IF EXISTS tmp_global_means;

CREATE TABLE tmp_global_means (
    col_name VARCHAR(50) PRIMARY KEY,
    mean_val FLOAT
);

INSERT INTO tmp_global_means VALUES
('heart_rate',       (SELECT AVG(heart_rate) FROM eicu_sepsis_initial_state WHERE heart_rate IS NOT NULL)),
('systolic_bp',      (SELECT AVG(systolic_bp) FROM eicu_sepsis_initial_state WHERE systolic_bp IS NOT NULL)),
('diastolic_bp',     (SELECT AVG(diastolic_bp) FROM eicu_sepsis_initial_state WHERE diastolic_bp IS NOT NULL)),
('mean_bp',          (SELECT AVG(mean_bp) FROM eicu_sepsis_initial_state WHERE mean_bp IS NOT NULL)),
('respiratory_rate', (SELECT AVG(respiratory_rate) FROM eicu_sepsis_initial_state WHERE respiratory_rate IS NOT NULL)),
('temperature',      (SELECT AVG(temperature) FROM eicu_sepsis_initial_state WHERE temperature IS NOT NULL)),
('spo2',             (SELECT AVG(spo2) FROM eicu_sepsis_initial_state WHERE spo2 IS NOT NULL)),
('ph',               (SELECT AVG(ph) FROM eicu_sepsis_initial_state WHERE ph IS NOT NULL)),
('pao2',             (SELECT AVG(pao2) FROM eicu_sepsis_initial_state WHERE pao2 IS NOT NULL)),
('paco2',            (SELECT AVG(paco2) FROM eicu_sepsis_initial_state WHERE paco2 IS NOT NULL)),
('fio2',             (SELECT AVG(fio2) FROM eicu_sepsis_initial_state WHERE fio2 IS NOT NULL)),
('pao2_fio2_ratio',  (SELECT AVG(pao2_fio2_ratio) FROM eicu_sepsis_initial_state WHERE pao2_fio2_ratio IS NOT NULL)),
('lactate',          (SELECT AVG(lactate) FROM eicu_sepsis_initial_state WHERE lactate IS NOT NULL)),
('wbc',              (SELECT AVG(wbc) FROM eicu_sepsis_initial_state WHERE wbc IS NOT NULL)),
('hemoglobin',       (SELECT AVG(hemoglobin) FROM eicu_sepsis_initial_state WHERE hemoglobin IS NOT NULL)),
('platelet',         (SELECT AVG(platelet) FROM eicu_sepsis_initial_state WHERE platelet IS NOT NULL)),
('sodium',           (SELECT AVG(sodium) FROM eicu_sepsis_initial_state WHERE sodium IS NOT NULL)),
('potassium',        (SELECT AVG(potassium) FROM eicu_sepsis_initial_state WHERE potassium IS NOT NULL)),
('chloride',         (SELECT AVG(chloride) FROM eicu_sepsis_initial_state WHERE chloride IS NOT NULL)),
('bicarbonate',      (SELECT AVG(bicarbonate) FROM eicu_sepsis_initial_state WHERE bicarbonate IS NOT NULL)),
('creatinine',       (SELECT AVG(creatinine) FROM eicu_sepsis_initial_state WHERE creatinine IS NOT NULL)),
('bun',              (SELECT AVG(bun) FROM eicu_sepsis_initial_state WHERE bun IS NOT NULL)),
('albumin',          (SELECT AVG(albumin) FROM eicu_sepsis_initial_state WHERE albumin IS NOT NULL)),
('apache_score',     (SELECT AVG(apache_score) FROM eicu_sepsis_initial_state WHERE apache_score IS NOT NULL)),
('gcs_score',        (SELECT AVG(gcs_score) FROM eicu_sepsis_initial_state WHERE gcs_score IS NOT NULL)),
('sofa_score',       (SELECT AVG(sofa_score) FROM eicu_sepsis_initial_state WHERE sofa_score IS NOT NULL));

-- Show the global means
SELECT * FROM tmp_global_means;


-- Now fill each column one by one

UPDATE eicu_sepsis_initial_state SET heart_rate = (SELECT mean_val FROM tmp_global_means WHERE col_name = 'heart_rate') WHERE heart_rate IS NULL;
SELECT 'heart_rate filled' AS progress;

UPDATE eicu_sepsis_initial_state SET systolic_bp = (SELECT mean_val FROM tmp_global_means WHERE col_name = 'systolic_bp') WHERE systolic_bp IS NULL;
SELECT 'systolic_bp filled' AS progress;

UPDATE eicu_sepsis_initial_state SET diastolic_bp = (SELECT mean_val FROM tmp_global_means WHERE col_name = 'diastolic_bp') WHERE diastolic_bp IS NULL;
SELECT 'diastolic_bp filled' AS progress;

UPDATE eicu_sepsis_initial_state SET mean_bp = (SELECT mean_val FROM tmp_global_means WHERE col_name = 'mean_bp') WHERE mean_bp IS NULL;
SELECT 'mean_bp filled' AS progress;

UPDATE eicu_sepsis_initial_state SET respiratory_rate = (SELECT mean_val FROM tmp_global_means WHERE col_name = 'respiratory_rate') WHERE respiratory_rate IS NULL;
SELECT 'respiratory_rate filled' AS progress;

UPDATE eicu_sepsis_initial_state SET temperature = (SELECT mean_val FROM tmp_global_means WHERE col_name = 'temperature') WHERE temperature IS NULL;
SELECT 'temperature filled' AS progress;

UPDATE eicu_sepsis_initial_state SET spo2 = (SELECT mean_val FROM tmp_global_means WHERE col_name = 'spo2') WHERE spo2 IS NULL;
SELECT 'spo2 filled' AS progress;

UPDATE eicu_sepsis_initial_state SET ph = (SELECT mean_val FROM tmp_global_means WHERE col_name = 'ph') WHERE ph IS NULL;
SELECT 'ph filled' AS progress;

UPDATE eicu_sepsis_initial_state SET pao2 = (SELECT mean_val FROM tmp_global_means WHERE col_name = 'pao2') WHERE pao2 IS NULL;
SELECT 'pao2 filled' AS progress;

UPDATE eicu_sepsis_initial_state SET paco2 = (SELECT mean_val FROM tmp_global_means WHERE col_name = 'paco2') WHERE paco2 IS NULL;
SELECT 'paco2 filled' AS progress;

UPDATE eicu_sepsis_initial_state SET fio2 = (SELECT mean_val FROM tmp_global_means WHERE col_name = 'fio2') WHERE fio2 IS NULL;
SELECT 'fio2 filled' AS progress;

UPDATE eicu_sepsis_initial_state SET pao2_fio2_ratio = (SELECT mean_val FROM tmp_global_means WHERE col_name = 'pao2_fio2_ratio') WHERE pao2_fio2_ratio IS NULL;
SELECT 'pao2_fio2_ratio filled' AS progress;

UPDATE eicu_sepsis_initial_state SET lactate = (SELECT mean_val FROM tmp_global_means WHERE col_name = 'lactate') WHERE lactate IS NULL;
SELECT 'lactate filled' AS progress;

UPDATE eicu_sepsis_initial_state SET wbc = (SELECT mean_val FROM tmp_global_means WHERE col_name = 'wbc') WHERE wbc IS NULL;
SELECT 'wbc filled' AS progress;

UPDATE eicu_sepsis_initial_state SET hemoglobin = (SELECT mean_val FROM tmp_global_means WHERE col_name = 'hemoglobin') WHERE hemoglobin IS NULL;
SELECT 'hemoglobin filled' AS progress;

UPDATE eicu_sepsis_initial_state SET platelet = (SELECT mean_val FROM tmp_global_means WHERE col_name = 'platelet') WHERE platelet IS NULL;
SELECT 'platelet filled' AS progress;

UPDATE eicu_sepsis_initial_state SET sodium = (SELECT mean_val FROM tmp_global_means WHERE col_name = 'sodium') WHERE sodium IS NULL;
SELECT 'sodium filled' AS progress;

UPDATE eicu_sepsis_initial_state SET potassium = (SELECT mean_val FROM tmp_global_means WHERE col_name = 'potassium') WHERE potassium IS NULL;
SELECT 'potassium filled' AS progress;

UPDATE eicu_sepsis_initial_state SET chloride = (SELECT mean_val FROM tmp_global_means WHERE col_name = 'chloride') WHERE chloride IS NULL;
SELECT 'chloride filled' AS progress;

UPDATE eicu_sepsis_initial_state SET bicarbonate = (SELECT mean_val FROM tmp_global_means WHERE col_name = 'bicarbonate') WHERE bicarbonate IS NULL;
SELECT 'bicarbonate filled' AS progress;

UPDATE eicu_sepsis_initial_state SET creatinine = (SELECT mean_val FROM tmp_global_means WHERE col_name = 'creatinine') WHERE creatinine IS NULL;
SELECT 'creatinine filled' AS progress;

UPDATE eicu_sepsis_initial_state SET bun = (SELECT mean_val FROM tmp_global_means WHERE col_name = 'bun') WHERE bun IS NULL;
SELECT 'bun filled' AS progress;

UPDATE eicu_sepsis_initial_state SET albumin = (SELECT mean_val FROM tmp_global_means WHERE col_name = 'albumin') WHERE albumin IS NULL;
SELECT 'albumin filled' AS progress;

UPDATE eicu_sepsis_initial_state SET apache_score = (SELECT mean_val FROM tmp_global_means WHERE col_name = 'apache_score') WHERE apache_score IS NULL;
SELECT 'apache_score filled' AS progress;

UPDATE eicu_sepsis_initial_state SET gcs_score = (SELECT mean_val FROM tmp_global_means WHERE col_name = 'gcs_score') WHERE gcs_score IS NULL;
SELECT 'gcs_score filled' AS progress;

UPDATE eicu_sepsis_initial_state SET sofa_score = (SELECT mean_val FROM tmp_global_means WHERE col_name = 'sofa_score') WHERE sofa_score IS NULL;
SELECT 'sofa_score filled' AS progress;

DROP TABLE IF EXISTS tmp_global_means;


-- ============================================================================
-- PART E: Final verification - confirm no NULLs remain
-- ============================================================================

SELECT 'FINAL CHECK: NULL counts per column' AS progress;

SELECT 
    SUM(heart_rate IS NULL) AS heart_rate_null,
    SUM(systolic_bp IS NULL) AS systolic_bp_null,
    SUM(diastolic_bp IS NULL) AS diastolic_bp_null,
    SUM(mean_bp IS NULL) AS mean_bp_null,
    SUM(respiratory_rate IS NULL) AS respiratory_rate_null,
    SUM(temperature IS NULL) AS temperature_null,
    SUM(spo2 IS NULL) AS spo2_null,
    SUM(ph IS NULL) AS ph_null,
    SUM(pao2 IS NULL) AS pao2_null,
    SUM(paco2 IS NULL) AS paco2_null,
    SUM(fio2 IS NULL) AS fio2_null,
    SUM(pao2_fio2_ratio IS NULL) AS pf_ratio_null,
    SUM(lactate IS NULL) AS lactate_null,
    SUM(wbc IS NULL) AS wbc_null,
    SUM(hemoglobin IS NULL) AS hemoglobin_null,
    SUM(platelet IS NULL) AS platelet_null,
    SUM(sodium IS NULL) AS sodium_null,
    SUM(potassium IS NULL) AS potassium_null,
    SUM(chloride IS NULL) AS chloride_null,
    SUM(bicarbonate IS NULL) AS bicarbonate_null,
    SUM(creatinine IS NULL) AS creatinine_null,
    SUM(bun IS NULL) AS bun_null,
    SUM(albumin IS NULL) AS albumin_null,
    SUM(apache_score IS NULL) AS apache_null,
    SUM(gcs_score IS NULL) AS gcs_null,
    SUM(sofa_score IS NULL) AS sofa_null
FROM eicu_sepsis_initial_state;

-- Summary statistics
SELECT 
    COUNT(*) AS total_patients,
    ROUND(AVG(heart_rate), 2) AS avg_hr,
    ROUND(AVG(mean_bp), 2) AS avg_mbp,
    ROUND(AVG(temperature), 2) AS avg_temp,
    ROUND(AVG(lactate), 2) AS avg_lactate,
    ROUND(AVG(apache_score), 2) AS avg_apache,
    ROUND(AVG(gcs_score), 2) AS avg_gcs,
    ROUND(AVG(sofa_score), 2) AS avg_sofa,
    SUM(hospital_expire_flag) AS expired,
    ROUND(100.0 * SUM(hospital_expire_flag) / COUNT(*), 2) AS mortality_pct
FROM eicu_sepsis_initial_state;

-- Sample
SELECT * FROM eicu_sepsis_initial_state LIMIT 10;

SELECT 'ALL DONE! Table is fully filled.' AS progress;

