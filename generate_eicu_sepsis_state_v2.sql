-- ============================================================================
-- eICU Sepsis Patient State Table v2 (MySQL, optimized)
-- Source: patient3 table (sepsis patients, ~6000 records)
-- Strategy: build skeleton first, then update column by column
-- ============================================================================

-- ============================================================================
-- STEP 0: Prepare hour sequence helper table
-- ============================================================================
DROP TABLE IF EXISTS eicu_hour_numbers;
CREATE TABLE eicu_hour_numbers (hour_num INT PRIMARY KEY);

INSERT INTO eicu_hour_numbers (hour_num)
WITH RECURSIVE nums AS (
    SELECT 0 AS hour_num
    UNION ALL
    SELECT hour_num + 1 FROM nums WHERE hour_num < 999
)
SELECT hour_num FROM nums;

SELECT 'STEP 0 DONE: hour sequence table created (0-999)' AS progress;


-- ============================================================================
-- STEP 1: Create skeleton table with time slots + demographics + outcome
-- One row per patient per hour, from admission to discharge
-- ============================================================================
DROP TABLE IF EXISTS eicu_sepsis_patient_state;

CREATE TABLE eicu_sepsis_patient_state (
    patientunitstayid INT NOT NULL,
    patienthealthsystemstayid INT,
    state_hour INT NOT NULL,
    state_offset INT NOT NULL,
    age INT,
    gender VARCHAR(10),
    heart_rate FLOAT DEFAULT NULL,
    systolic_bp FLOAT DEFAULT NULL,
    diastolic_bp FLOAT DEFAULT NULL,
    mean_bp FLOAT DEFAULT NULL,
    respiratory_rate FLOAT DEFAULT NULL,
    temperature FLOAT DEFAULT NULL,
    spo2 FLOAT DEFAULT NULL,
    ph FLOAT DEFAULT NULL,
    pao2 FLOAT DEFAULT NULL,
    paco2 FLOAT DEFAULT NULL,
    fio2 FLOAT DEFAULT NULL,
    pao2_fio2_ratio FLOAT DEFAULT NULL,
    lactate FLOAT DEFAULT NULL,
    wbc FLOAT DEFAULT NULL,
    hemoglobin FLOAT DEFAULT NULL,
    platelet FLOAT DEFAULT NULL,
    sodium FLOAT DEFAULT NULL,
    potassium FLOAT DEFAULT NULL,
    chloride FLOAT DEFAULT NULL,
    bicarbonate FLOAT DEFAULT NULL,
    creatinine FLOAT DEFAULT NULL,
    bun FLOAT DEFAULT NULL,
    albumin FLOAT DEFAULT NULL,
    apache_score FLOAT DEFAULT NULL,
    gcs_score FLOAT DEFAULT NULL,
    sofa_score FLOAT DEFAULT NULL,
    is_ventilated INT DEFAULT 0,
    is_on_rrt INT DEFAULT 0,
    hospital_expire_flag INT DEFAULT 0,
    icu_los_hours INT DEFAULT NULL,
    PRIMARY KEY (patientunitstayid, state_hour)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

INSERT INTO eicu_sepsis_patient_state (
    patientunitstayid, patienthealthsystemstayid,
    state_hour, state_offset,
    age, gender, hospital_expire_flag, icu_los_hours
)
SELECT 
    p.patientunitstayid,
    p.patienthealthsystemstayid,
    n.hour_num,
    n.hour_num * 60,
    CASE 
        WHEN p.age = '> 89' THEN 91
        WHEN p.age REGEXP '^[0-9]+$' THEN CAST(p.age AS UNSIGNED)
        ELSE NULL
    END,
    CASE 
        WHEN p.gender = 'Male' THEN 'M'
        WHEN p.gender = 'Female' THEN 'F'
        ELSE 'Unknown'
    END,
    CASE WHEN p.hospitaldischargestatus = 'Expired' THEN 1 ELSE 0 END,
    FLOOR(p.unitdischargeoffset / 60)
FROM patient3 p
CROSS JOIN eicu_hour_numbers n
WHERE n.hour_num * 60 <= p.unitdischargeoffset
  AND p.unitdischargeoffset > 0;

SELECT 'STEP 1 DONE: skeleton table created' AS progress;
SELECT COUNT(*) AS total_rows, COUNT(DISTINCT patientunitstayid) AS patient_count 
FROM eicu_sepsis_patient_state;


-- ============================================================================
-- STEP 2: Update heart_rate
-- Use temp table approach: aggregate first, then join update
-- ============================================================================
DROP TABLE IF EXISTS tmp_vital_hr;

CREATE TABLE tmp_vital_hr (
    patientunitstayid INT NOT NULL,
    hour_idx INT NOT NULL,
    val FLOAT,
    PRIMARY KEY (patientunitstayid, hour_idx)
);

INSERT INTO tmp_vital_hr
SELECT 
    vp.patientunitstayid,
    FLOOR(vp.observationoffset / 60) AS hour_idx,
    AVG(vp.heartrate) AS val
FROM vitalperiodic vp
WHERE vp.patientunitstayid IN (SELECT patientunitstayid FROM patient3)
  AND vp.observationoffset >= 0
  AND vp.heartrate IS NOT NULL
GROUP BY vp.patientunitstayid, FLOOR(vp.observationoffset / 60);

UPDATE eicu_sepsis_patient_state s
INNER JOIN tmp_vital_hr t 
    ON s.patientunitstayid = t.patientunitstayid AND s.state_hour = t.hour_idx
SET s.heart_rate = t.val;

DROP TABLE IF EXISTS tmp_vital_hr;

SELECT 'STEP 2 DONE: heart_rate updated' AS progress;
SELECT COUNT(*) AS heart_rate_filled FROM eicu_sepsis_patient_state WHERE heart_rate IS NOT NULL;


-- ============================================================================
-- STEP 3: Update systolic_bp
-- ============================================================================
DROP TABLE IF EXISTS tmp_vital_sbp;

CREATE TABLE tmp_vital_sbp (
    patientunitstayid INT NOT NULL,
    hour_idx INT NOT NULL,
    val FLOAT,
    PRIMARY KEY (patientunitstayid, hour_idx)
);

INSERT INTO tmp_vital_sbp
SELECT 
    vp.patientunitstayid,
    FLOOR(vp.observationoffset / 60),
    AVG(vp.systemicsystolic)
FROM vitalperiodic vp
WHERE vp.patientunitstayid IN (SELECT patientunitstayid FROM patient3)
  AND vp.observationoffset >= 0
  AND vp.systemicsystolic IS NOT NULL
GROUP BY vp.patientunitstayid, FLOOR(vp.observationoffset / 60);

UPDATE eicu_sepsis_patient_state s
INNER JOIN tmp_vital_sbp t 
    ON s.patientunitstayid = t.patientunitstayid AND s.state_hour = t.hour_idx
SET s.systolic_bp = t.val;

DROP TABLE IF EXISTS tmp_vital_sbp;

SELECT 'STEP 3 DONE: systolic_bp updated' AS progress;
SELECT COUNT(*) AS systolic_bp_filled FROM eicu_sepsis_patient_state WHERE systolic_bp IS NOT NULL;


-- ============================================================================
-- STEP 4: Update diastolic_bp
-- ============================================================================
DROP TABLE IF EXISTS tmp_vital_dbp;

CREATE TABLE tmp_vital_dbp (
    patientunitstayid INT NOT NULL,
    hour_idx INT NOT NULL,
    val FLOAT,
    PRIMARY KEY (patientunitstayid, hour_idx)
);

INSERT INTO tmp_vital_dbp
SELECT 
    vp.patientunitstayid,
    FLOOR(vp.observationoffset / 60),
    AVG(vp.systemicdiastolic)
FROM vitalperiodic vp
WHERE vp.patientunitstayid IN (SELECT patientunitstayid FROM patient3)
  AND vp.observationoffset >= 0
  AND vp.systemicdiastolic IS NOT NULL
GROUP BY vp.patientunitstayid, FLOOR(vp.observationoffset / 60);

UPDATE eicu_sepsis_patient_state s
INNER JOIN tmp_vital_dbp t 
    ON s.patientunitstayid = t.patientunitstayid AND s.state_hour = t.hour_idx
SET s.diastolic_bp = t.val;

DROP TABLE IF EXISTS tmp_vital_dbp;

SELECT 'STEP 4 DONE: diastolic_bp updated' AS progress;
SELECT COUNT(*) AS diastolic_bp_filled FROM eicu_sepsis_patient_state WHERE diastolic_bp IS NOT NULL;

-- ============================================================================
-- STEP 5: Update mean_bp
-- ============================================================================
DROP TABLE IF EXISTS tmp_vital_mbp;

CREATE TABLE tmp_vital_mbp (
    patientunitstayid INT NOT NULL,
    hour_idx INT NOT NULL,
    val FLOAT,
    PRIMARY KEY (patientunitstayid, hour_idx)
);

INSERT INTO tmp_vital_mbp
SELECT 
    vp.patientunitstayid,
    FLOOR(vp.observationoffset / 60),
    AVG(vp.systemicmean)
FROM vitalperiodic vp
WHERE vp.patientunitstayid IN (SELECT patientunitstayid FROM patient3)
  AND vp.observationoffset >= 0
  AND vp.systemicmean IS NOT NULL
GROUP BY vp.patientunitstayid, FLOOR(vp.observationoffset / 60);

UPDATE eicu_sepsis_patient_state s
INNER JOIN tmp_vital_mbp t 
    ON s.patientunitstayid = t.patientunitstayid AND s.state_hour = t.hour_idx
SET s.mean_bp = t.val;

DROP TABLE IF EXISTS tmp_vital_mbp;

SELECT 'STEP 5 DONE: mean_bp updated' AS progress;
SELECT COUNT(*) AS mean_bp_filled FROM eicu_sepsis_patient_state WHERE mean_bp IS NOT NULL;

-- ============================================================================
-- STEP 6: Update respiratory_rate
-- ============================================================================
DROP TABLE IF EXISTS tmp_vital_rr;

CREATE TABLE tmp_vital_rr (
    patientunitstayid INT NOT NULL,
    hour_idx INT NOT NULL,
    val FLOAT,
    PRIMARY KEY (patientunitstayid, hour_idx)
);

INSERT INTO tmp_vital_rr
SELECT 
    vp.patientunitstayid,
    FLOOR(vp.observationoffset / 60),
    AVG(vp.respiration)
FROM vitalperiodic vp
WHERE vp.patientunitstayid IN (SELECT patientunitstayid FROM patient3)
  AND vp.observationoffset >= 0
  AND vp.respiration IS NOT NULL
GROUP BY vp.patientunitstayid, FLOOR(vp.observationoffset / 60);

UPDATE eicu_sepsis_patient_state s
INNER JOIN tmp_vital_rr t 
    ON s.patientunitstayid = t.patientunitstayid AND s.state_hour = t.hour_idx
SET s.respiratory_rate = t.val;

DROP TABLE IF EXISTS tmp_vital_rr;

SELECT 'STEP 6 DONE: respiratory_rate updated' AS progress;
SELECT COUNT(*) AS respiratory_rate_filled FROM eicu_sepsis_patient_state WHERE respiratory_rate IS NOT NULL;

-- ============================================================================
-- STEP 7: Update temperature
-- ============================================================================
DROP TABLE IF EXISTS tmp_vital_temp;

CREATE TABLE tmp_vital_temp (
    patientunitstayid INT NOT NULL,
    hour_idx INT NOT NULL,
    val FLOAT,
    PRIMARY KEY (patientunitstayid, hour_idx)
);

INSERT INTO tmp_vital_temp
SELECT 
    vp.patientunitstayid,
    FLOOR(vp.observationoffset / 60),
    AVG(vp.temperature)
FROM vitalperiodic vp
WHERE vp.patientunitstayid IN (SELECT patientunitstayid FROM patient3)
  AND vp.observationoffset >= 0
  AND vp.temperature IS NOT NULL
GROUP BY vp.patientunitstayid, FLOOR(vp.observationoffset / 60);

UPDATE eicu_sepsis_patient_state s
INNER JOIN tmp_vital_temp t 
    ON s.patientunitstayid = t.patientunitstayid AND s.state_hour = t.hour_idx
SET s.temperature = t.val;

DROP TABLE IF EXISTS tmp_vital_temp;

SELECT 'STEP 7 DONE: temperature updated' AS progress;
SELECT COUNT(*) AS temperature_filled FROM eicu_sepsis_patient_state WHERE temperature IS NOT NULL;

-- ============================================================================
-- STEP 8: Update spo2
-- ============================================================================
DROP TABLE IF EXISTS tmp_vital_spo2;

CREATE TABLE tmp_vital_spo2 (
    patientunitstayid INT NOT NULL,
    hour_idx INT NOT NULL,
    val FLOAT,
    PRIMARY KEY (patientunitstayid, hour_idx)
);

INSERT INTO tmp_vital_spo2
SELECT 
    vp.patientunitstayid,
    FLOOR(vp.observationoffset / 60),
    AVG(vp.sao2)
FROM vitalperiodic vp
WHERE vp.patientunitstayid IN (SELECT patientunitstayid FROM patient3)
  AND vp.observationoffset >= 0
  AND vp.sao2 IS NOT NULL
GROUP BY vp.patientunitstayid, FLOOR(vp.observationoffset / 60);

UPDATE eicu_sepsis_patient_state s
INNER JOIN tmp_vital_spo2 t 
    ON s.patientunitstayid = t.patientunitstayid AND s.state_hour = t.hour_idx
SET s.spo2 = t.val;

DROP TABLE IF EXISTS tmp_vital_spo2;

SELECT 'STEP 8 DONE: spo2 updated' AS progress;
SELECT COUNT(*) AS spo2_filled FROM eicu_sepsis_patient_state WHERE spo2 IS NOT NULL;


-- ============================================================================
-- STEP 9: Update ph (from lab table)
-- ============================================================================
DROP TABLE IF EXISTS tmp_lab_ph;

CREATE TABLE tmp_lab_ph (
    patientunitstayid INT NOT NULL,
    hour_idx INT NOT NULL,
    val FLOAT,
    PRIMARY KEY (patientunitstayid, hour_idx)
);

INSERT INTO tmp_lab_ph
SELECT 
    l.patientunitstayid,
    FLOOR(l.labresultoffset / 60),
    AVG(l.labresult)
FROM lab l
WHERE l.patientunitstayid IN (SELECT patientunitstayid FROM patient3)
  AND l.labresultoffset >= 0
  AND LOWER(l.labname) = 'ph'
  AND l.labresult IS NOT NULL
GROUP BY l.patientunitstayid, FLOOR(l.labresultoffset / 60);

UPDATE eicu_sepsis_patient_state s
INNER JOIN tmp_lab_ph t 
    ON s.patientunitstayid = t.patientunitstayid AND s.state_hour = t.hour_idx
SET s.ph = t.val;

DROP TABLE IF EXISTS tmp_lab_ph;

SELECT 'STEP 9 DONE: ph updated' AS progress;
SELECT COUNT(*) AS ph_filled FROM eicu_sepsis_patient_state WHERE ph IS NOT NULL;

-- ============================================================================
-- STEP 10: Update pao2
-- ============================================================================
DROP TABLE IF EXISTS tmp_lab_pao2;

CREATE TABLE tmp_lab_pao2 (
    patientunitstayid INT NOT NULL,
    hour_idx INT NOT NULL,
    val FLOAT,
    PRIMARY KEY (patientunitstayid, hour_idx)
);

INSERT INTO tmp_lab_pao2
SELECT 
    l.patientunitstayid,
    FLOOR(l.labresultoffset / 60),
    AVG(l.labresult)
FROM lab l
WHERE l.patientunitstayid IN (SELECT patientunitstayid FROM patient3)
  AND l.labresultoffset >= 0
  AND LOWER(l.labname) = 'pao2'
  AND l.labresult IS NOT NULL
GROUP BY l.patientunitstayid, FLOOR(l.labresultoffset / 60);

UPDATE eicu_sepsis_patient_state s
INNER JOIN tmp_lab_pao2 t 
    ON s.patientunitstayid = t.patientunitstayid AND s.state_hour = t.hour_idx
SET s.pao2 = t.val;

DROP TABLE IF EXISTS tmp_lab_pao2;

SELECT 'STEP 10 DONE: pao2 updated' AS progress;
SELECT COUNT(*) AS pao2_filled FROM eicu_sepsis_patient_state WHERE pao2 IS NOT NULL;

-- ============================================================================
-- STEP 11: Update paco2
-- ============================================================================
DROP TABLE IF EXISTS tmp_lab_paco2;

CREATE TABLE tmp_lab_paco2 (
    patientunitstayid INT NOT NULL,
    hour_idx INT NOT NULL,
    val FLOAT,
    PRIMARY KEY (patientunitstayid, hour_idx)
);

INSERT INTO tmp_lab_paco2
SELECT 
    l.patientunitstayid,
    FLOOR(l.labresultoffset / 60),
    AVG(l.labresult)
FROM lab l
WHERE l.patientunitstayid IN (SELECT patientunitstayid FROM patient3)
  AND l.labresultoffset >= 0
  AND LOWER(l.labname) = 'paco2'
  AND l.labresult IS NOT NULL
GROUP BY l.patientunitstayid, FLOOR(l.labresultoffset / 60);

UPDATE eicu_sepsis_patient_state s
INNER JOIN tmp_lab_paco2 t 
    ON s.patientunitstayid = t.patientunitstayid AND s.state_hour = t.hour_idx
SET s.paco2 = t.val;

DROP TABLE IF EXISTS tmp_lab_paco2;

SELECT 'STEP 11 DONE: paco2 updated' AS progress;
SELECT COUNT(*) AS paco2_filled FROM eicu_sepsis_patient_state WHERE paco2 IS NOT NULL;

-- ============================================================================
-- STEP 12: Update fio2
-- ============================================================================
DROP TABLE IF EXISTS tmp_lab_fio2;

CREATE TABLE tmp_lab_fio2 (
    patientunitstayid INT NOT NULL,
    hour_idx INT NOT NULL,
    val FLOAT,
    PRIMARY KEY (patientunitstayid, hour_idx)
);

INSERT INTO tmp_lab_fio2
SELECT 
    l.patientunitstayid,
    FLOOR(l.labresultoffset / 60),
    AVG(l.labresult)
FROM lab l
WHERE l.patientunitstayid IN (SELECT patientunitstayid FROM patient3)
  AND l.labresultoffset >= 0
  AND LOWER(l.labname) = 'fio2'
  AND l.labresult IS NOT NULL
GROUP BY l.patientunitstayid, FLOOR(l.labresultoffset / 60);

UPDATE eicu_sepsis_patient_state s
INNER JOIN tmp_lab_fio2 t 
    ON s.patientunitstayid = t.patientunitstayid AND s.state_hour = t.hour_idx
SET s.fio2 = t.val;

DROP TABLE IF EXISTS tmp_lab_fio2;

SELECT 'STEP 12 DONE: fio2 updated' AS progress;
SELECT COUNT(*) AS fio2_filled FROM eicu_sepsis_patient_state WHERE fio2 IS NOT NULL;

-- ============================================================================
-- STEP 13: Calculate pao2_fio2_ratio
-- ============================================================================
UPDATE eicu_sepsis_patient_state
SET pao2_fio2_ratio = pao2 / (fio2 / 100.0)
WHERE pao2 IS NOT NULL AND fio2 IS NOT NULL AND fio2 > 0;

SELECT 'STEP 13 DONE: pao2_fio2_ratio calculated' AS progress;
SELECT COUNT(*) AS pf_ratio_filled FROM eicu_sepsis_patient_state WHERE pao2_fio2_ratio IS NOT NULL;

-- ============================================================================
-- STEP 14: Update lactate
-- ============================================================================
DROP TABLE IF EXISTS tmp_lab_lactate;

CREATE TABLE tmp_lab_lactate (
    patientunitstayid INT NOT NULL,
    hour_idx INT NOT NULL,
    val FLOAT,
    PRIMARY KEY (patientunitstayid, hour_idx)
);

INSERT INTO tmp_lab_lactate
SELECT 
    l.patientunitstayid,
    FLOOR(l.labresultoffset / 60),
    AVG(l.labresult)
FROM lab l
WHERE l.patientunitstayid IN (SELECT patientunitstayid FROM patient3)
  AND l.labresultoffset >= 0
  AND LOWER(l.labname) = 'lactate'
  AND l.labresult IS NOT NULL
GROUP BY l.patientunitstayid, FLOOR(l.labresultoffset / 60);

UPDATE eicu_sepsis_patient_state s
INNER JOIN tmp_lab_lactate t 
    ON s.patientunitstayid = t.patientunitstayid AND s.state_hour = t.hour_idx
SET s.lactate = t.val;

DROP TABLE IF EXISTS tmp_lab_lactate;

SELECT 'STEP 14 DONE: lactate updated' AS progress;
SELECT COUNT(*) AS lactate_filled FROM eicu_sepsis_patient_state WHERE lactate IS NOT NULL;


-- ============================================================================
-- STEP 15: Update wbc
-- ============================================================================
DROP TABLE IF EXISTS tmp_lab_wbc;

CREATE TABLE tmp_lab_wbc (
    patientunitstayid INT NOT NULL,
    hour_idx INT NOT NULL,
    val FLOAT,
    PRIMARY KEY (patientunitstayid, hour_idx)
);

INSERT INTO tmp_lab_wbc
SELECT 
    l.patientunitstayid,
    FLOOR(l.labresultoffset / 60),
    AVG(l.labresult)
FROM lab l
WHERE l.patientunitstayid IN (SELECT patientunitstayid FROM patient3)
  AND l.labresultoffset >= 0
  AND LOWER(l.labname) = 'wbc x 1000'
  AND l.labresult IS NOT NULL
GROUP BY l.patientunitstayid, FLOOR(l.labresultoffset / 60);

UPDATE eicu_sepsis_patient_state s
INNER JOIN tmp_lab_wbc t 
    ON s.patientunitstayid = t.patientunitstayid AND s.state_hour = t.hour_idx
SET s.wbc = t.val;

DROP TABLE IF EXISTS tmp_lab_wbc;

SELECT 'STEP 15 DONE: wbc updated' AS progress;
SELECT COUNT(*) AS wbc_filled FROM eicu_sepsis_patient_state WHERE wbc IS NOT NULL;

-- ============================================================================
-- STEP 16: Update hemoglobin
-- ============================================================================
DROP TABLE IF EXISTS tmp_lab_hgb;

CREATE TABLE tmp_lab_hgb (
    patientunitstayid INT NOT NULL,
    hour_idx INT NOT NULL,
    val FLOAT,
    PRIMARY KEY (patientunitstayid, hour_idx)
);

INSERT INTO tmp_lab_hgb
SELECT 
    l.patientunitstayid,
    FLOOR(l.labresultoffset / 60),
    AVG(l.labresult)
FROM lab l
WHERE l.patientunitstayid IN (SELECT patientunitstayid FROM patient3)
  AND l.labresultoffset >= 0
  AND LOWER(l.labname) = 'hgb'
  AND l.labresult IS NOT NULL
GROUP BY l.patientunitstayid, FLOOR(l.labresultoffset / 60);

UPDATE eicu_sepsis_patient_state s
INNER JOIN tmp_lab_hgb t 
    ON s.patientunitstayid = t.patientunitstayid AND s.state_hour = t.hour_idx
SET s.hemoglobin = t.val;

DROP TABLE IF EXISTS tmp_lab_hgb;

SELECT 'STEP 16 DONE: hemoglobin updated' AS progress;
SELECT COUNT(*) AS hemoglobin_filled FROM eicu_sepsis_patient_state WHERE hemoglobin IS NOT NULL;

-- ============================================================================
-- STEP 17: Update platelet
-- ============================================================================
DROP TABLE IF EXISTS tmp_lab_plt;

CREATE TABLE tmp_lab_plt (
    patientunitstayid INT NOT NULL,
    hour_idx INT NOT NULL,
    val FLOAT,
    PRIMARY KEY (patientunitstayid, hour_idx)
);

INSERT INTO tmp_lab_plt
SELECT 
    l.patientunitstayid,
    FLOOR(l.labresultoffset / 60),
    AVG(l.labresult)
FROM lab l
WHERE l.patientunitstayid IN (SELECT patientunitstayid FROM patient3)
  AND l.labresultoffset >= 0
  AND LOWER(l.labname) = 'platelets x 1000'
  AND l.labresult IS NOT NULL
GROUP BY l.patientunitstayid, FLOOR(l.labresultoffset / 60);

UPDATE eicu_sepsis_patient_state s
INNER JOIN tmp_lab_plt t 
    ON s.patientunitstayid = t.patientunitstayid AND s.state_hour = t.hour_idx
SET s.platelet = t.val;

DROP TABLE IF EXISTS tmp_lab_plt;

SELECT 'STEP 17 DONE: platelet updated' AS progress;
SELECT COUNT(*) AS platelet_filled FROM eicu_sepsis_patient_state WHERE platelet IS NOT NULL;

-- ============================================================================
-- STEP 18: Update sodium
-- ============================================================================
DROP TABLE IF EXISTS tmp_lab_sodium;

CREATE TABLE tmp_lab_sodium (
    patientunitstayid INT NOT NULL,
    hour_idx INT NOT NULL,
    val FLOAT,
    PRIMARY KEY (patientunitstayid, hour_idx)
);

INSERT INTO tmp_lab_sodium
SELECT 
    l.patientunitstayid,
    FLOOR(l.labresultoffset / 60),
    AVG(l.labresult)
FROM lab l
WHERE l.patientunitstayid IN (SELECT patientunitstayid FROM patient3)
  AND l.labresultoffset >= 0
  AND LOWER(l.labname) = 'sodium'
  AND l.labresult IS NOT NULL
GROUP BY l.patientunitstayid, FLOOR(l.labresultoffset / 60);

UPDATE eicu_sepsis_patient_state s
INNER JOIN tmp_lab_sodium t 
    ON s.patientunitstayid = t.patientunitstayid AND s.state_hour = t.hour_idx
SET s.sodium = t.val;

DROP TABLE IF EXISTS tmp_lab_sodium;

SELECT 'STEP 18 DONE: sodium updated' AS progress;
SELECT COUNT(*) AS sodium_filled FROM eicu_sepsis_patient_state WHERE sodium IS NOT NULL;

-- ============================================================================
-- STEP 19: Update potassium
-- ============================================================================
DROP TABLE IF EXISTS tmp_lab_k;

CREATE TABLE tmp_lab_k (
    patientunitstayid INT NOT NULL,
    hour_idx INT NOT NULL,
    val FLOAT,
    PRIMARY KEY (patientunitstayid, hour_idx)
);

INSERT INTO tmp_lab_k
SELECT 
    l.patientunitstayid,
    FLOOR(l.labresultoffset / 60),
    AVG(l.labresult)
FROM lab l
WHERE l.patientunitstayid IN (SELECT patientunitstayid FROM patient3)
  AND l.labresultoffset >= 0
  AND LOWER(l.labname) = 'potassium'
  AND l.labresult IS NOT NULL
GROUP BY l.patientunitstayid, FLOOR(l.labresultoffset / 60);

UPDATE eicu_sepsis_patient_state s
INNER JOIN tmp_lab_k t 
    ON s.patientunitstayid = t.patientunitstayid AND s.state_hour = t.hour_idx
SET s.potassium = t.val;

DROP TABLE IF EXISTS tmp_lab_k;

SELECT 'STEP 19 DONE: potassium updated' AS progress;
SELECT COUNT(*) AS potassium_filled FROM eicu_sepsis_patient_state WHERE potassium IS NOT NULL;

-- ============================================================================
-- STEP 20: Update chloride
-- ============================================================================
DROP TABLE IF EXISTS tmp_lab_cl;

CREATE TABLE tmp_lab_cl (
    patientunitstayid INT NOT NULL,
    hour_idx INT NOT NULL,
    val FLOAT,
    PRIMARY KEY (patientunitstayid, hour_idx)
);

INSERT INTO tmp_lab_cl
SELECT 
    l.patientunitstayid,
    FLOOR(l.labresultoffset / 60),
    AVG(l.labresult)
FROM lab l
WHERE l.patientunitstayid IN (SELECT patientunitstayid FROM patient3)
  AND l.labresultoffset >= 0
  AND LOWER(l.labname) = 'chloride'
  AND l.labresult IS NOT NULL
GROUP BY l.patientunitstayid, FLOOR(l.labresultoffset / 60);

UPDATE eicu_sepsis_patient_state s
INNER JOIN tmp_lab_cl t 
    ON s.patientunitstayid = t.patientunitstayid AND s.state_hour = t.hour_idx
SET s.chloride = t.val;

DROP TABLE IF EXISTS tmp_lab_cl;

SELECT 'STEP 20 DONE: chloride updated' AS progress;
SELECT COUNT(*) AS chloride_filled FROM eicu_sepsis_patient_state WHERE chloride IS NOT NULL;

-- ============================================================================
-- STEP 21: Update bicarbonate
-- ============================================================================
DROP TABLE IF EXISTS tmp_lab_bicarb;

CREATE TABLE tmp_lab_bicarb (
    patientunitstayid INT NOT NULL,
    hour_idx INT NOT NULL,
    val FLOAT,
    PRIMARY KEY (patientunitstayid, hour_idx)
);

INSERT INTO tmp_lab_bicarb
SELECT 
    l.patientunitstayid,
    FLOOR(l.labresultoffset / 60),
    AVG(l.labresult)
FROM lab l
WHERE l.patientunitstayid IN (SELECT patientunitstayid FROM patient3)
  AND l.labresultoffset >= 0
  AND LOWER(l.labname) IN ('bicarbonate', 'hco3')
  AND l.labresult IS NOT NULL
GROUP BY l.patientunitstayid, FLOOR(l.labresultoffset / 60);

UPDATE eicu_sepsis_patient_state s
INNER JOIN tmp_lab_bicarb t 
    ON s.patientunitstayid = t.patientunitstayid AND s.state_hour = t.hour_idx
SET s.bicarbonate = t.val;

DROP TABLE IF EXISTS tmp_lab_bicarb;

SELECT 'STEP 21 DONE: bicarbonate updated' AS progress;
SELECT COUNT(*) AS bicarbonate_filled FROM eicu_sepsis_patient_state WHERE bicarbonate IS NOT NULL;

-- ============================================================================
-- STEP 22: Update creatinine
-- ============================================================================
DROP TABLE IF EXISTS tmp_lab_cr;

CREATE TABLE tmp_lab_cr (
    patientunitstayid INT NOT NULL,
    hour_idx INT NOT NULL,
    val FLOAT,
    PRIMARY KEY (patientunitstayid, hour_idx)
);

INSERT INTO tmp_lab_cr
SELECT 
    l.patientunitstayid,
    FLOOR(l.labresultoffset / 60),
    AVG(l.labresult)
FROM lab l
WHERE l.patientunitstayid IN (SELECT patientunitstayid FROM patient3)
  AND l.labresultoffset >= 0
  AND LOWER(l.labname) = 'creatinine'
  AND l.labresult IS NOT NULL
GROUP BY l.patientunitstayid, FLOOR(l.labresultoffset / 60);

UPDATE eicu_sepsis_patient_state s
INNER JOIN tmp_lab_cr t 
    ON s.patientunitstayid = t.patientunitstayid AND s.state_hour = t.hour_idx
SET s.creatinine = t.val;

DROP TABLE IF EXISTS tmp_lab_cr;

SELECT 'STEP 22 DONE: creatinine updated' AS progress;
SELECT COUNT(*) AS creatinine_filled FROM eicu_sepsis_patient_state WHERE creatinine IS NOT NULL;

-- ============================================================================
-- STEP 23: Update bun
-- ============================================================================
DROP TABLE IF EXISTS tmp_lab_bun;

CREATE TABLE tmp_lab_bun (
    patientunitstayid INT NOT NULL,
    hour_idx INT NOT NULL,
    val FLOAT,
    PRIMARY KEY (patientunitstayid, hour_idx)
);

INSERT INTO tmp_lab_bun
SELECT 
    l.patientunitstayid,
    FLOOR(l.labresultoffset / 60),
    AVG(l.labresult)
FROM lab l
WHERE l.patientunitstayid IN (SELECT patientunitstayid FROM patient3)
  AND l.labresultoffset >= 0
  AND LOWER(l.labname) = 'bun'
  AND l.labresult IS NOT NULL
GROUP BY l.patientunitstayid, FLOOR(l.labresultoffset / 60);

UPDATE eicu_sepsis_patient_state s
INNER JOIN tmp_lab_bun t 
    ON s.patientunitstayid = t.patientunitstayid AND s.state_hour = t.hour_idx
SET s.bun = t.val;

DROP TABLE IF EXISTS tmp_lab_bun;

SELECT 'STEP 23 DONE: bun updated' AS progress;
SELECT COUNT(*) AS bun_filled FROM eicu_sepsis_patient_state WHERE bun IS NOT NULL;

-- ============================================================================
-- STEP 24: Update albumin
-- ============================================================================
DROP TABLE IF EXISTS tmp_lab_alb;

CREATE TABLE tmp_lab_alb (
    patientunitstayid INT NOT NULL,
    hour_idx INT NOT NULL,
    val FLOAT,
    PRIMARY KEY (patientunitstayid, hour_idx)
);

INSERT INTO tmp_lab_alb
SELECT 
    l.patientunitstayid,
    FLOOR(l.labresultoffset / 60),
    AVG(l.labresult)
FROM lab l
WHERE l.patientunitstayid IN (SELECT patientunitstayid FROM patient3)
  AND l.labresultoffset >= 0
  AND LOWER(l.labname) = 'albumin'
  AND l.labresult IS NOT NULL
GROUP BY l.patientunitstayid, FLOOR(l.labresultoffset / 60);

UPDATE eicu_sepsis_patient_state s
INNER JOIN tmp_lab_alb t 
    ON s.patientunitstayid = t.patientunitstayid AND s.state_hour = t.hour_idx
SET s.albumin = t.val;

DROP TABLE IF EXISTS tmp_lab_alb;

SELECT 'STEP 24 DONE: albumin updated' AS progress;
SELECT COUNT(*) AS albumin_filled FROM eicu_sepsis_patient_state WHERE albumin IS NOT NULL;


-- ============================================================================
-- STEP 25: Update apache_score (static per stay)
-- ============================================================================
UPDATE eicu_sepsis_patient_state s
INNER JOIN (
    SELECT 
        apr.patientunitstayid,
        MAX(apr.apachescore) AS score
    FROM apachepatientresult apr
    WHERE apr.patientunitstayid IN (SELECT patientunitstayid FROM patient3)
      AND apr.apachescore IS NOT NULL
      AND apr.apachescore >= 0
    GROUP BY apr.patientunitstayid
) a ON s.patientunitstayid = a.patientunitstayid
SET s.apache_score = a.score;

SELECT 'STEP 25 DONE: apache_score updated' AS progress;
SELECT COUNT(*) AS apache_filled FROM eicu_sepsis_patient_state WHERE apache_score IS NOT NULL;

-- ============================================================================
-- STEP 26: Update gcs_score from nurseCharting
-- ============================================================================
DROP TABLE IF EXISTS tmp_gcs;

CREATE TABLE tmp_gcs (
    patientunitstayid INT NOT NULL,
    hour_idx INT NOT NULL,
    val FLOAT,
    PRIMARY KEY (patientunitstayid, hour_idx)
);

INSERT INTO tmp_gcs
SELECT 
    nc.patientunitstayid,
    FLOOR(nc.nursingchartoffset / 60),
    AVG(CAST(nc.nursingchartvalue AS DECIMAL(5,2)))
FROM nursecharting nc
WHERE nc.patientunitstayid IN (SELECT patientunitstayid FROM patient3)
  AND nc.nursingchartoffset >= 0
  AND LOWER(nc.nursingchartcelltypevallabel) = 'glasgow coma score'
  AND nc.nursingchartvalue REGEXP '^[0-9]+\\.?[0-9]*$'
  AND CAST(nc.nursingchartvalue AS DECIMAL(5,2)) BETWEEN 3 AND 15
GROUP BY nc.patientunitstayid, FLOOR(nc.nursingchartoffset / 60);

UPDATE eicu_sepsis_patient_state s
INNER JOIN tmp_gcs t 
    ON s.patientunitstayid = t.patientunitstayid AND s.state_hour = t.hour_idx
SET s.gcs_score = t.val;

DROP TABLE IF EXISTS tmp_gcs;

-- Fallback: use apacheApsVar (eyes+motor+verbal) for first 24h if still NULL
UPDATE eicu_sepsis_patient_state s
INNER JOIN (
    SELECT 
        a.patientunitstayid,
        (COALESCE(a.eyes, 0) + COALESCE(a.motor, 0) + COALESCE(a.verbal, 0)) AS gcs_total
    FROM apacheapsvar a
    WHERE a.patientunitstayid IN (SELECT patientunitstayid FROM patient3)
      AND a.eyes IS NOT NULL 
      AND a.motor IS NOT NULL 
      AND a.verbal IS NOT NULL
) af ON s.patientunitstayid = af.patientunitstayid
SET s.gcs_score = af.gcs_total
WHERE s.gcs_score IS NULL AND s.state_hour <= 24;

SELECT 'STEP 26 DONE: gcs_score updated' AS progress;
SELECT COUNT(*) AS gcs_filled FROM eicu_sepsis_patient_state WHERE gcs_score IS NOT NULL;

-- ============================================================================
-- STEP 27: Update is_ventilated from respiratoryCare
-- ============================================================================
UPDATE eicu_sepsis_patient_state s
SET s.is_ventilated = 1
WHERE EXISTS (
    SELECT 1 FROM respiratorycare rc
    WHERE rc.patientunitstayid = s.patientunitstayid
      AND rc.ventstartoffset IS NOT NULL
      AND rc.ventstartoffset <= s.state_offset + 60
      AND (rc.ventendoffset IS NULL OR rc.ventendoffset >= s.state_offset)
);

-- Supplement from treatment table
UPDATE eicu_sepsis_patient_state s
SET s.is_ventilated = 1
WHERE s.is_ventilated = 0
  AND EXISTS (
    SELECT 1 FROM treatment t
    WHERE t.patientunitstayid = s.patientunitstayid
      AND (LOWER(t.treatmentstring) LIKE '%ventilation%'
           OR LOWER(t.treatmentstring) LIKE '%intubation%'
           OR LOWER(t.treatmentstring) LIKE '%mechanical vent%')
      AND t.treatmentoffset >= s.state_offset
      AND t.treatmentoffset < s.state_offset + 60
);

SELECT 'STEP 27 DONE: is_ventilated updated' AS progress;
SELECT SUM(is_ventilated) AS ventilated_hours FROM eicu_sepsis_patient_state;

-- ============================================================================
-- STEP 28: Update is_on_rrt from treatment table
-- ============================================================================
UPDATE eicu_sepsis_patient_state s
SET s.is_on_rrt = 1
WHERE EXISTS (
    SELECT 1 FROM treatment t
    WHERE t.patientunitstayid = s.patientunitstayid
      AND (LOWER(t.treatmentstring) LIKE '%dialysis%'
           OR LOWER(t.treatmentstring) LIKE '%crrt%'
           OR LOWER(t.treatmentstring) LIKE '%cvvh%'
           OR LOWER(t.treatmentstring) LIKE '%cvvhd%'
           OR LOWER(t.treatmentstring) LIKE '%cvvhdf%'
           OR LOWER(t.treatmentstring) LIKE '%hemodialysis%'
           OR LOWER(t.treatmentstring) LIKE '%ultrafiltration%'
           OR LOWER(t.treatmentstring) LIKE '%renal replacement%')
      AND ABS(t.treatmentoffset - s.state_offset) <= 120
);

-- Supplement from apacheApsVar for first 24h
UPDATE eicu_sepsis_patient_state s
SET s.is_on_rrt = 1
WHERE s.is_on_rrt = 0
  AND s.state_hour <= 24
  AND EXISTS (
    SELECT 1 FROM apacheapsvar a
    WHERE a.patientunitstayid = s.patientunitstayid
      AND a.dialysis = 1
);

SELECT 'STEP 28 DONE: is_on_rrt updated' AS progress;
SELECT SUM(is_on_rrt) AS rrt_hours FROM eicu_sepsis_patient_state;


-- ============================================================================
-- STEP 29: Create indexes
-- ============================================================================
CREATE INDEX idx_eicu_state_hour ON eicu_sepsis_patient_state(state_hour);
CREATE INDEX idx_eicu_state_offset ON eicu_sepsis_patient_state(state_offset);

SELECT 'STEP 29 DONE: indexes created' AS progress;

-- ============================================================================
-- STEP 30: Final verification
-- ============================================================================

-- Overall stats
SELECT 
    COUNT(*) AS total_rows,
    COUNT(DISTINCT patientunitstayid) AS patient_count,
    ROUND(AVG(icu_los_hours), 1) AS avg_icu_los_hours,
    ROUND(SUM(hospital_expire_flag) / COUNT(DISTINCT patientunitstayid) * 100, 2) AS mortality_pct
FROM eicu_sepsis_patient_state;

-- Field coverage summary
SELECT 
    'heart_rate' AS field_name, ROUND(100.0 * SUM(heart_rate IS NOT NULL) / COUNT(*), 2) AS pct FROM eicu_sepsis_patient_state
UNION ALL SELECT 'systolic_bp', ROUND(100.0 * SUM(systolic_bp IS NOT NULL) / COUNT(*), 2) FROM eicu_sepsis_patient_state
UNION ALL SELECT 'mean_bp', ROUND(100.0 * SUM(mean_bp IS NOT NULL) / COUNT(*), 2) FROM eicu_sepsis_patient_state
UNION ALL SELECT 'temperature', ROUND(100.0 * SUM(temperature IS NOT NULL) / COUNT(*), 2) FROM eicu_sepsis_patient_state
UNION ALL SELECT 'spo2', ROUND(100.0 * SUM(spo2 IS NOT NULL) / COUNT(*), 2) FROM eicu_sepsis_patient_state
UNION ALL SELECT 'ph', ROUND(100.0 * SUM(ph IS NOT NULL) / COUNT(*), 2) FROM eicu_sepsis_patient_state
UNION ALL SELECT 'lactate', ROUND(100.0 * SUM(lactate IS NOT NULL) / COUNT(*), 2) FROM eicu_sepsis_patient_state
UNION ALL SELECT 'wbc', ROUND(100.0 * SUM(wbc IS NOT NULL) / COUNT(*), 2) FROM eicu_sepsis_patient_state
UNION ALL SELECT 'creatinine', ROUND(100.0 * SUM(creatinine IS NOT NULL) / COUNT(*), 2) FROM eicu_sepsis_patient_state
UNION ALL SELECT 'apache_score', ROUND(100.0 * SUM(apache_score IS NOT NULL) / COUNT(*), 2) FROM eicu_sepsis_patient_state
UNION ALL SELECT 'gcs_score', ROUND(100.0 * SUM(gcs_score IS NOT NULL) / COUNT(*), 2) FROM eicu_sepsis_patient_state
UNION ALL SELECT 'is_ventilated=1', ROUND(100.0 * SUM(is_ventilated) / COUNT(*), 2) FROM eicu_sepsis_patient_state
UNION ALL SELECT 'is_on_rrt=1', ROUND(100.0 * SUM(is_on_rrt) / COUNT(*), 2) FROM eicu_sepsis_patient_state;

-- Sample data
SELECT * FROM eicu_sepsis_patient_state 
ORDER BY patientunitstayid, state_hour 
LIMIT 20;

-- Clean up
DROP TABLE IF EXISTS eicu_hour_numbers;

SELECT 'ALL STEPS COMPLETE!' AS progress;

