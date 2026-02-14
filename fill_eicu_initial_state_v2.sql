-- ============================================================================
-- Drop gcs_score and sofa_score, then fill remaining NULLs with global mean
-- ============================================================================

-- STEP 1: Drop gcs_score and sofa_score
ALTER TABLE eicu_sepsis_initial_state DROP COLUMN gcs_score;
ALTER TABLE eicu_sepsis_initial_state DROP COLUMN sofa_score;

SELECT 'STEP 1 DONE: gcs_score and sofa_score dropped' AS progress;

-- STEP 2: Calculate global means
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
('apache_score',     (SELECT AVG(apache_score) FROM eicu_sepsis_initial_state WHERE apache_score IS NOT NULL));

SELECT 'STEP 2 DONE: global means calculated' AS progress;
SELECT * FROM tmp_global_means;


-- STEP 3: Fill NULLs with global mean, column by column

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

DROP TABLE IF EXISTS tmp_global_means;


-- STEP 4: Verify no NULLs remain

SELECT 'FINAL CHECK: NULL counts' AS progress;

SELECT 
    SUM(heart_rate IS NULL) AS hr_null,
    SUM(systolic_bp IS NULL) AS sbp_null,
    SUM(diastolic_bp IS NULL) AS dbp_null,
    SUM(mean_bp IS NULL) AS mbp_null,
    SUM(respiratory_rate IS NULL) AS rr_null,
    SUM(temperature IS NULL) AS temp_null,
    SUM(spo2 IS NULL) AS spo2_null,
    SUM(ph IS NULL) AS ph_null,
    SUM(pao2 IS NULL) AS pao2_null,
    SUM(paco2 IS NULL) AS paco2_null,
    SUM(fio2 IS NULL) AS fio2_null,
    SUM(pao2_fio2_ratio IS NULL) AS pf_null,
    SUM(lactate IS NULL) AS lactate_null,
    SUM(wbc IS NULL) AS wbc_null,
    SUM(hemoglobin IS NULL) AS hgb_null,
    SUM(platelet IS NULL) AS plt_null,
    SUM(sodium IS NULL) AS na_null,
    SUM(potassium IS NULL) AS k_null,
    SUM(chloride IS NULL) AS cl_null,
    SUM(bicarbonate IS NULL) AS bicarb_null,
    SUM(creatinine IS NULL) AS cr_null,
    SUM(bun IS NULL) AS bun_null,
    SUM(albumin IS NULL) AS alb_null,
    SUM(apache_score IS NULL) AS apache_null
FROM eicu_sepsis_initial_state;

-- Summary
SELECT 
    COUNT(*) AS total_patients,
    ROUND(AVG(heart_rate), 2) AS avg_hr,
    ROUND(AVG(mean_bp), 2) AS avg_mbp,
    ROUND(AVG(lactate), 2) AS avg_lactate,
    ROUND(AVG(apache_score), 2) AS avg_apache,
    SUM(hospital_expire_flag) AS expired,
    ROUND(100.0 * SUM(hospital_expire_flag) / COUNT(*), 2) AS mortality_pct
FROM eicu_sepsis_initial_state;

SELECT * FROM eicu_sepsis_initial_state LIMIT 10;

SELECT 'ALL DONE!' AS progress;

