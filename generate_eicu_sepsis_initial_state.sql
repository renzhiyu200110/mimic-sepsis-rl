-- ============================================================================
-- eICU Sepsis Patient INITIAL State (MySQL)
-- Each patient has exactly ONE row: earliest available data after ICU admission
-- Source: patient3 table (~6000 sepsis patients)
-- ============================================================================

-- ============================================================================
-- STEP 0: Create table structure
-- ============================================================================
DROP TABLE IF EXISTS eicu_sepsis_initial_state;

CREATE TABLE eicu_sepsis_initial_state (
    patientunitstayid INT PRIMARY KEY,
    patienthealthsystemstayid INT,
    age INT,
    gender VARCHAR(10),
    -- Vital signs (earliest available after ICU admission)
    heart_rate FLOAT DEFAULT NULL,
    systolic_bp FLOAT DEFAULT NULL,
    diastolic_bp FLOAT DEFAULT NULL,
    mean_bp FLOAT DEFAULT NULL,
    respiratory_rate FLOAT DEFAULT NULL,
    temperature FLOAT DEFAULT NULL,
    spo2 FLOAT DEFAULT NULL,
    -- Blood gas
    ph FLOAT DEFAULT NULL,
    pao2 FLOAT DEFAULT NULL,
    paco2 FLOAT DEFAULT NULL,
    fio2 FLOAT DEFAULT NULL,
    pao2_fio2_ratio FLOAT DEFAULT NULL,
    lactate FLOAT DEFAULT NULL,
    -- CBC
    wbc FLOAT DEFAULT NULL,
    hemoglobin FLOAT DEFAULT NULL,
    platelet FLOAT DEFAULT NULL,
    -- Chemistry
    sodium FLOAT DEFAULT NULL,
    potassium FLOAT DEFAULT NULL,
    chloride FLOAT DEFAULT NULL,
    bicarbonate FLOAT DEFAULT NULL,
    creatinine FLOAT DEFAULT NULL,
    bun FLOAT DEFAULT NULL,
    albumin FLOAT DEFAULT NULL,
    -- Clinical scores
    apache_score FLOAT DEFAULT NULL,
    gcs_score FLOAT DEFAULT NULL,
    sofa_score FLOAT DEFAULT NULL COMMENT 'Not available in eICU, always NULL',
    -- Treatment flags (at admission)
    is_ventilated INT DEFAULT 0,
    is_on_rrt INT DEFAULT 0,
    -- Outcome
    hospital_expire_flag INT DEFAULT 0,
    icu_los_hours INT DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Insert base rows: one per patient
INSERT INTO eicu_sepsis_initial_state (
    patientunitstayid, patienthealthsystemstayid,
    age, gender, hospital_expire_flag, icu_los_hours
)
SELECT 
    p.patientunitstayid,
    p.patienthealthsystemstayid,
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
WHERE p.unitdischargeoffset > 0;

SELECT 'STEP 0 DONE: base table created' AS progress;
SELECT COUNT(*) AS patient_count FROM eicu_sepsis_initial_state;


-- ============================================================================
-- STEP 1: Update heart_rate (earliest after admission)
-- For each patient, find the first non-null heartRate with offset >= 0
-- ============================================================================
UPDATE eicu_sepsis_initial_state s
INNER JOIN (
    SELECT vp.patientunitstayid, vp.heartrate AS val
    FROM vitalperiodic vp
    INNER JOIN (
        SELECT patientunitstayid, MIN(observationoffset) AS min_offset
        FROM vitalperiodic
        WHERE patientunitstayid IN (SELECT patientunitstayid FROM patient3)
          AND observationoffset >= 0
          AND heartrate IS NOT NULL
        GROUP BY patientunitstayid
    ) first_t ON vp.patientunitstayid = first_t.patientunitstayid 
             AND vp.observationoffset = first_t.min_offset
    WHERE vp.heartrate IS NOT NULL
) t ON s.patientunitstayid = t.patientunitstayid
SET s.heart_rate = t.val;

SELECT 'STEP 1 DONE: heart_rate' AS progress;
SELECT COUNT(*) AS filled FROM eicu_sepsis_initial_state WHERE heart_rate IS NOT NULL;

-- ============================================================================
-- STEP 2: Update systolic_bp (earliest)
-- ============================================================================
UPDATE eicu_sepsis_initial_state s
INNER JOIN (
    SELECT vp.patientunitstayid, vp.systemicsystolic AS val
    FROM vitalperiodic vp
    INNER JOIN (
        SELECT patientunitstayid, MIN(observationoffset) AS min_offset
        FROM vitalperiodic
        WHERE patientunitstayid IN (SELECT patientunitstayid FROM patient3)
          AND observationoffset >= 0
          AND systemicsystolic IS NOT NULL
        GROUP BY patientunitstayid
    ) first_t ON vp.patientunitstayid = first_t.patientunitstayid 
             AND vp.observationoffset = first_t.min_offset
    WHERE vp.systemicsystolic IS NOT NULL
) t ON s.patientunitstayid = t.patientunitstayid
SET s.systolic_bp = t.val;

SELECT 'STEP 2 DONE: systolic_bp' AS progress;
SELECT COUNT(*) AS filled FROM eicu_sepsis_initial_state WHERE systolic_bp IS NOT NULL;

-- ============================================================================
-- STEP 3: Update diastolic_bp (earliest)
-- ============================================================================
UPDATE eicu_sepsis_initial_state s
INNER JOIN (
    SELECT vp.patientunitstayid, vp.systemicdiastolic AS val
    FROM vitalperiodic vp
    INNER JOIN (
        SELECT patientunitstayid, MIN(observationoffset) AS min_offset
        FROM vitalperiodic
        WHERE patientunitstayid IN (SELECT patientunitstayid FROM patient3)
          AND observationoffset >= 0
          AND systemicdiastolic IS NOT NULL
        GROUP BY patientunitstayid
    ) first_t ON vp.patientunitstayid = first_t.patientunitstayid 
             AND vp.observationoffset = first_t.min_offset
    WHERE vp.systemicdiastolic IS NOT NULL
) t ON s.patientunitstayid = t.patientunitstayid
SET s.diastolic_bp = t.val;

SELECT 'STEP 3 DONE: diastolic_bp' AS progress;
SELECT COUNT(*) AS filled FROM eicu_sepsis_initial_state WHERE diastolic_bp IS NOT NULL;

-- ============================================================================
-- STEP 4: Update mean_bp (earliest)
-- ============================================================================
UPDATE eicu_sepsis_initial_state s
INNER JOIN (
    SELECT vp.patientunitstayid, vp.systemicmean AS val
    FROM vitalperiodic vp
    INNER JOIN (
        SELECT patientunitstayid, MIN(observationoffset) AS min_offset
        FROM vitalperiodic
        WHERE patientunitstayid IN (SELECT patientunitstayid FROM patient3)
          AND observationoffset >= 0
          AND systemicmean IS NOT NULL
        GROUP BY patientunitstayid
    ) first_t ON vp.patientunitstayid = first_t.patientunitstayid 
             AND vp.observationoffset = first_t.min_offset
    WHERE vp.systemicmean IS NOT NULL
) t ON s.patientunitstayid = t.patientunitstayid
SET s.mean_bp = t.val;

SELECT 'STEP 4 DONE: mean_bp' AS progress;
SELECT COUNT(*) AS filled FROM eicu_sepsis_initial_state WHERE mean_bp IS NOT NULL;

-- ============================================================================
-- STEP 5: Update respiratory_rate (earliest)
-- ============================================================================
UPDATE eicu_sepsis_initial_state s
INNER JOIN (
    SELECT vp.patientunitstayid, vp.respiration AS val
    FROM vitalperiodic vp
    INNER JOIN (
        SELECT patientunitstayid, MIN(observationoffset) AS min_offset
        FROM vitalperiodic
        WHERE patientunitstayid IN (SELECT patientunitstayid FROM patient3)
          AND observationoffset >= 0
          AND respiration IS NOT NULL
        GROUP BY patientunitstayid
    ) first_t ON vp.patientunitstayid = first_t.patientunitstayid 
             AND vp.observationoffset = first_t.min_offset
    WHERE vp.respiration IS NOT NULL
) t ON s.patientunitstayid = t.patientunitstayid
SET s.respiratory_rate = t.val;

SELECT 'STEP 5 DONE: respiratory_rate' AS progress;
SELECT COUNT(*) AS filled FROM eicu_sepsis_initial_state WHERE respiratory_rate IS NOT NULL;

-- ============================================================================
-- STEP 6: Update temperature (earliest)
-- ============================================================================
UPDATE eicu_sepsis_initial_state s
INNER JOIN (
    SELECT vp.patientunitstayid, vp.temperature AS val
    FROM vitalperiodic vp
    INNER JOIN (
        SELECT patientunitstayid, MIN(observationoffset) AS min_offset
        FROM vitalperiodic
        WHERE patientunitstayid IN (SELECT patientunitstayid FROM patient3)
          AND observationoffset >= 0
          AND temperature IS NOT NULL
        GROUP BY patientunitstayid
    ) first_t ON vp.patientunitstayid = first_t.patientunitstayid 
             AND vp.observationoffset = first_t.min_offset
    WHERE vp.temperature IS NOT NULL
) t ON s.patientunitstayid = t.patientunitstayid
SET s.temperature = t.val;

SELECT 'STEP 6 DONE: temperature' AS progress;
SELECT COUNT(*) AS filled FROM eicu_sepsis_initial_state WHERE temperature IS NOT NULL;

-- ============================================================================
-- STEP 7: Update spo2 (earliest)
-- ============================================================================
UPDATE eicu_sepsis_initial_state s
INNER JOIN (
    SELECT vp.patientunitstayid, vp.sao2 AS val
    FROM vitalperiodic vp
    INNER JOIN (
        SELECT patientunitstayid, MIN(observationoffset) AS min_offset
        FROM vitalperiodic
        WHERE patientunitstayid IN (SELECT patientunitstayid FROM patient3)
          AND observationoffset >= 0
          AND sao2 IS NOT NULL
        GROUP BY patientunitstayid
    ) first_t ON vp.patientunitstayid = first_t.patientunitstayid 
             AND vp.observationoffset = first_t.min_offset
    WHERE vp.sao2 IS NOT NULL
) t ON s.patientunitstayid = t.patientunitstayid
SET s.spo2 = t.val;

SELECT 'STEP 7 DONE: spo2' AS progress;
SELECT COUNT(*) AS filled FROM eicu_sepsis_initial_state WHERE spo2 IS NOT NULL;


-- ============================================================================
-- STEP 8: Update ph (earliest from lab)
-- ============================================================================
UPDATE eicu_sepsis_initial_state s
INNER JOIN (
    SELECT l.patientunitstayid, l.labresult AS val
    FROM lab l
    INNER JOIN (
        SELECT patientunitstayid, MIN(labresultoffset) AS min_offset
        FROM lab
        WHERE patientunitstayid IN (SELECT patientunitstayid FROM patient3)
          AND labresultoffset >= 0
          AND LOWER(labname) = 'ph'
          AND labresult IS NOT NULL
        GROUP BY patientunitstayid
    ) first_t ON l.patientunitstayid = first_t.patientunitstayid 
             AND l.labresultoffset = first_t.min_offset
    WHERE LOWER(l.labname) = 'ph' AND l.labresult IS NOT NULL
) t ON s.patientunitstayid = t.patientunitstayid
SET s.ph = t.val;

SELECT 'STEP 8 DONE: ph' AS progress;
SELECT COUNT(*) AS filled FROM eicu_sepsis_initial_state WHERE ph IS NOT NULL;

-- ============================================================================
-- STEP 9: Update pao2 (earliest from lab)
-- ============================================================================
UPDATE eicu_sepsis_initial_state s
INNER JOIN (
    SELECT l.patientunitstayid, l.labresult AS val
    FROM lab l
    INNER JOIN (
        SELECT patientunitstayid, MIN(labresultoffset) AS min_offset
        FROM lab
        WHERE patientunitstayid IN (SELECT patientunitstayid FROM patient3)
          AND labresultoffset >= 0
          AND LOWER(labname) = 'pao2'
          AND labresult IS NOT NULL
        GROUP BY patientunitstayid
    ) first_t ON l.patientunitstayid = first_t.patientunitstayid 
             AND l.labresultoffset = first_t.min_offset
    WHERE LOWER(l.labname) = 'pao2' AND l.labresult IS NOT NULL
) t ON s.patientunitstayid = t.patientunitstayid
SET s.pao2 = t.val;

SELECT 'STEP 9 DONE: pao2' AS progress;
SELECT COUNT(*) AS filled FROM eicu_sepsis_initial_state WHERE pao2 IS NOT NULL;

-- ============================================================================
-- STEP 10: Update paco2 (earliest from lab)
-- ============================================================================
UPDATE eicu_sepsis_initial_state s
INNER JOIN (
    SELECT l.patientunitstayid, l.labresult AS val
    FROM lab l
    INNER JOIN (
        SELECT patientunitstayid, MIN(labresultoffset) AS min_offset
        FROM lab
        WHERE patientunitstayid IN (SELECT patientunitstayid FROM patient3)
          AND labresultoffset >= 0
          AND LOWER(labname) = 'paco2'
          AND labresult IS NOT NULL
        GROUP BY patientunitstayid
    ) first_t ON l.patientunitstayid = first_t.patientunitstayid 
             AND l.labresultoffset = first_t.min_offset
    WHERE LOWER(l.labname) = 'paco2' AND l.labresult IS NOT NULL
) t ON s.patientunitstayid = t.patientunitstayid
SET s.paco2 = t.val;

SELECT 'STEP 10 DONE: paco2' AS progress;
SELECT COUNT(*) AS filled FROM eicu_sepsis_initial_state WHERE paco2 IS NOT NULL;

-- ============================================================================
-- STEP 11: Update fio2 (earliest from lab)
-- ============================================================================
UPDATE eicu_sepsis_initial_state s
INNER JOIN (
    SELECT l.patientunitstayid, l.labresult AS val
    FROM lab l
    INNER JOIN (
        SELECT patientunitstayid, MIN(labresultoffset) AS min_offset
        FROM lab
        WHERE patientunitstayid IN (SELECT patientunitstayid FROM patient3)
          AND labresultoffset >= 0
          AND LOWER(labname) = 'fio2'
          AND labresult IS NOT NULL
        GROUP BY patientunitstayid
    ) first_t ON l.patientunitstayid = first_t.patientunitstayid 
             AND l.labresultoffset = first_t.min_offset
    WHERE LOWER(l.labname) = 'fio2' AND l.labresult IS NOT NULL
) t ON s.patientunitstayid = t.patientunitstayid
SET s.fio2 = t.val;

SELECT 'STEP 11 DONE: fio2' AS progress;
SELECT COUNT(*) AS filled FROM eicu_sepsis_initial_state WHERE fio2 IS NOT NULL;

-- ============================================================================
-- STEP 12: Calculate pao2_fio2_ratio
-- ============================================================================
UPDATE eicu_sepsis_initial_state
SET pao2_fio2_ratio = pao2 / (fio2 / 100.0)
WHERE pao2 IS NOT NULL AND fio2 IS NOT NULL AND fio2 > 0;

SELECT 'STEP 12 DONE: pao2_fio2_ratio' AS progress;
SELECT COUNT(*) AS filled FROM eicu_sepsis_initial_state WHERE pao2_fio2_ratio IS NOT NULL;

-- ============================================================================
-- STEP 13: Update lactate (earliest from lab)
-- ============================================================================
UPDATE eicu_sepsis_initial_state s
INNER JOIN (
    SELECT l.patientunitstayid, l.labresult AS val
    FROM lab l
    INNER JOIN (
        SELECT patientunitstayid, MIN(labresultoffset) AS min_offset
        FROM lab
        WHERE patientunitstayid IN (SELECT patientunitstayid FROM patient3)
          AND labresultoffset >= 0
          AND LOWER(labname) = 'lactate'
          AND labresult IS NOT NULL
        GROUP BY patientunitstayid
    ) first_t ON l.patientunitstayid = first_t.patientunitstayid 
             AND l.labresultoffset = first_t.min_offset
    WHERE LOWER(l.labname) = 'lactate' AND l.labresult IS NOT NULL
) t ON s.patientunitstayid = t.patientunitstayid
SET s.lactate = t.val;

SELECT 'STEP 13 DONE: lactate' AS progress;
SELECT COUNT(*) AS filled FROM eicu_sepsis_initial_state WHERE lactate IS NOT NULL;


-- ============================================================================
-- STEP 14: Update wbc (earliest from lab)
-- ============================================================================
UPDATE eicu_sepsis_initial_state s
INNER JOIN (
    SELECT l.patientunitstayid, l.labresult AS val
    FROM lab l
    INNER JOIN (
        SELECT patientunitstayid, MIN(labresultoffset) AS min_offset
        FROM lab
        WHERE patientunitstayid IN (SELECT patientunitstayid FROM patient3)
          AND labresultoffset >= 0
          AND LOWER(labname) = 'wbc x 1000'
          AND labresult IS NOT NULL
        GROUP BY patientunitstayid
    ) first_t ON l.patientunitstayid = first_t.patientunitstayid 
             AND l.labresultoffset = first_t.min_offset
    WHERE LOWER(l.labname) = 'wbc x 1000' AND l.labresult IS NOT NULL
) t ON s.patientunitstayid = t.patientunitstayid
SET s.wbc = t.val;

SELECT 'STEP 14 DONE: wbc' AS progress;
SELECT COUNT(*) AS filled FROM eicu_sepsis_initial_state WHERE wbc IS NOT NULL;

-- ============================================================================
-- STEP 15: Update hemoglobin (earliest from lab)
-- ============================================================================
UPDATE eicu_sepsis_initial_state s
INNER JOIN (
    SELECT l.patientunitstayid, l.labresult AS val
    FROM lab l
    INNER JOIN (
        SELECT patientunitstayid, MIN(labresultoffset) AS min_offset
        FROM lab
        WHERE patientunitstayid IN (SELECT patientunitstayid FROM patient3)
          AND labresultoffset >= 0
          AND LOWER(labname) = 'hgb'
          AND labresult IS NOT NULL
        GROUP BY patientunitstayid
    ) first_t ON l.patientunitstayid = first_t.patientunitstayid 
             AND l.labresultoffset = first_t.min_offset
    WHERE LOWER(l.labname) = 'hgb' AND l.labresult IS NOT NULL
) t ON s.patientunitstayid = t.patientunitstayid
SET s.hemoglobin = t.val;

SELECT 'STEP 15 DONE: hemoglobin' AS progress;
SELECT COUNT(*) AS filled FROM eicu_sepsis_initial_state WHERE hemoglobin IS NOT NULL;

-- ============================================================================
-- STEP 16: Update platelet (earliest from lab)
-- ============================================================================
UPDATE eicu_sepsis_initial_state s
INNER JOIN (
    SELECT l.patientunitstayid, l.labresult AS val
    FROM lab l
    INNER JOIN (
        SELECT patientunitstayid, MIN(labresultoffset) AS min_offset
        FROM lab
        WHERE patientunitstayid IN (SELECT patientunitstayid FROM patient3)
          AND labresultoffset >= 0
          AND LOWER(labname) = 'platelets x 1000'
          AND labresult IS NOT NULL
        GROUP BY patientunitstayid
    ) first_t ON l.patientunitstayid = first_t.patientunitstayid 
             AND l.labresultoffset = first_t.min_offset
    WHERE LOWER(l.labname) = 'platelets x 1000' AND l.labresult IS NOT NULL
) t ON s.patientunitstayid = t.patientunitstayid
SET s.platelet = t.val;

SELECT 'STEP 16 DONE: platelet' AS progress;
SELECT COUNT(*) AS filled FROM eicu_sepsis_initial_state WHERE platelet IS NOT NULL;

-- ============================================================================
-- STEP 17: Update sodium (earliest from lab)
-- ============================================================================
UPDATE eicu_sepsis_initial_state s
INNER JOIN (
    SELECT l.patientunitstayid, l.labresult AS val
    FROM lab l
    INNER JOIN (
        SELECT patientunitstayid, MIN(labresultoffset) AS min_offset
        FROM lab
        WHERE patientunitstayid IN (SELECT patientunitstayid FROM patient3)
          AND labresultoffset >= 0
          AND LOWER(labname) = 'sodium'
          AND labresult IS NOT NULL
        GROUP BY patientunitstayid
    ) first_t ON l.patientunitstayid = first_t.patientunitstayid 
             AND l.labresultoffset = first_t.min_offset
    WHERE LOWER(l.labname) = 'sodium' AND l.labresult IS NOT NULL
) t ON s.patientunitstayid = t.patientunitstayid
SET s.sodium = t.val;

SELECT 'STEP 17 DONE: sodium' AS progress;
SELECT COUNT(*) AS filled FROM eicu_sepsis_initial_state WHERE sodium IS NOT NULL;

-- ============================================================================
-- STEP 18: Update potassium (earliest from lab)
-- ============================================================================
UPDATE eicu_sepsis_initial_state s
INNER JOIN (
    SELECT l.patientunitstayid, l.labresult AS val
    FROM lab l
    INNER JOIN (
        SELECT patientunitstayid, MIN(labresultoffset) AS min_offset
        FROM lab
        WHERE patientunitstayid IN (SELECT patientunitstayid FROM patient3)
          AND labresultoffset >= 0
          AND LOWER(labname) = 'potassium'
          AND labresult IS NOT NULL
        GROUP BY patientunitstayid
    ) first_t ON l.patientunitstayid = first_t.patientunitstayid 
             AND l.labresultoffset = first_t.min_offset
    WHERE LOWER(l.labname) = 'potassium' AND l.labresult IS NOT NULL
) t ON s.patientunitstayid = t.patientunitstayid
SET s.potassium = t.val;

SELECT 'STEP 18 DONE: potassium' AS progress;
SELECT COUNT(*) AS filled FROM eicu_sepsis_initial_state WHERE potassium IS NOT NULL;

-- ============================================================================
-- STEP 19: Update chloride (earliest from lab)
-- ============================================================================
UPDATE eicu_sepsis_initial_state s
INNER JOIN (
    SELECT l.patientunitstayid, l.labresult AS val
    FROM lab l
    INNER JOIN (
        SELECT patientunitstayid, MIN(labresultoffset) AS min_offset
        FROM lab
        WHERE patientunitstayid IN (SELECT patientunitstayid FROM patient3)
          AND labresultoffset >= 0
          AND LOWER(labname) = 'chloride'
          AND labresult IS NOT NULL
        GROUP BY patientunitstayid
    ) first_t ON l.patientunitstayid = first_t.patientunitstayid 
             AND l.labresultoffset = first_t.min_offset
    WHERE LOWER(l.labname) = 'chloride' AND l.labresult IS NOT NULL
) t ON s.patientunitstayid = t.patientunitstayid
SET s.chloride = t.val;

SELECT 'STEP 19 DONE: chloride' AS progress;
SELECT COUNT(*) AS filled FROM eicu_sepsis_initial_state WHERE chloride IS NOT NULL;

-- ============================================================================
-- STEP 20: Update bicarbonate (earliest from lab)
-- ============================================================================
UPDATE eicu_sepsis_initial_state s
INNER JOIN (
    SELECT l.patientunitstayid, l.labresult AS val
    FROM lab l
    INNER JOIN (
        SELECT patientunitstayid, MIN(labresultoffset) AS min_offset
        FROM lab
        WHERE patientunitstayid IN (SELECT patientunitstayid FROM patient3)
          AND labresultoffset >= 0
          AND LOWER(labname) IN ('bicarbonate', 'hco3')
          AND labresult IS NOT NULL
        GROUP BY patientunitstayid
    ) first_t ON l.patientunitstayid = first_t.patientunitstayid 
             AND l.labresultoffset = first_t.min_offset
    WHERE LOWER(l.labname) IN ('bicarbonate', 'hco3') AND l.labresult IS NOT NULL
) t ON s.patientunitstayid = t.patientunitstayid
SET s.bicarbonate = t.val;

SELECT 'STEP 20 DONE: bicarbonate' AS progress;
SELECT COUNT(*) AS filled FROM eicu_sepsis_initial_state WHERE bicarbonate IS NOT NULL;

-- ============================================================================
-- STEP 21: Update creatinine (earliest from lab)
-- ============================================================================
UPDATE eicu_sepsis_initial_state s
INNER JOIN (
    SELECT l.patientunitstayid, l.labresult AS val
    FROM lab l
    INNER JOIN (
        SELECT patientunitstayid, MIN(labresultoffset) AS min_offset
        FROM lab
        WHERE patientunitstayid IN (SELECT patientunitstayid FROM patient3)
          AND labresultoffset >= 0
          AND LOWER(labname) = 'creatinine'
          AND labresult IS NOT NULL
        GROUP BY patientunitstayid
    ) first_t ON l.patientunitstayid = first_t.patientunitstayid 
             AND l.labresultoffset = first_t.min_offset
    WHERE LOWER(l.labname) = 'creatinine' AND l.labresult IS NOT NULL
) t ON s.patientunitstayid = t.patientunitstayid
SET s.creatinine = t.val;

SELECT 'STEP 21 DONE: creatinine' AS progress;
SELECT COUNT(*) AS filled FROM eicu_sepsis_initial_state WHERE creatinine IS NOT NULL;

-- ============================================================================
-- STEP 22: Update bun (earliest from lab)
-- ============================================================================
UPDATE eicu_sepsis_initial_state s
INNER JOIN (
    SELECT l.patientunitstayid, l.labresult AS val
    FROM lab l
    INNER JOIN (
        SELECT patientunitstayid, MIN(labresultoffset) AS min_offset
        FROM lab
        WHERE patientunitstayid IN (SELECT patientunitstayid FROM patient3)
          AND labresultoffset >= 0
          AND LOWER(labname) = 'bun'
          AND labresult IS NOT NULL
        GROUP BY patientunitstayid
    ) first_t ON l.patientunitstayid = first_t.patientunitstayid 
             AND l.labresultoffset = first_t.min_offset
    WHERE LOWER(l.labname) = 'bun' AND l.labresult IS NOT NULL
) t ON s.patientunitstayid = t.patientunitstayid
SET s.bun = t.val;

SELECT 'STEP 22 DONE: bun' AS progress;
SELECT COUNT(*) AS filled FROM eicu_sepsis_initial_state WHERE bun IS NOT NULL;

-- ============================================================================
-- STEP 23: Update albumin (earliest from lab)
-- ============================================================================
UPDATE eicu_sepsis_initial_state s
INNER JOIN (
    SELECT l.patientunitstayid, l.labresult AS val
    FROM lab l
    INNER JOIN (
        SELECT patientunitstayid, MIN(labresultoffset) AS min_offset
        FROM lab
        WHERE patientunitstayid IN (SELECT patientunitstayid FROM patient3)
          AND labresultoffset >= 0
          AND LOWER(labname) = 'albumin'
          AND labresult IS NOT NULL
        GROUP BY patientunitstayid
    ) first_t ON l.patientunitstayid = first_t.patientunitstayid 
             AND l.labresultoffset = first_t.min_offset
    WHERE LOWER(l.labname) = 'albumin' AND l.labresult IS NOT NULL
) t ON s.patientunitstayid = t.patientunitstayid
SET s.albumin = t.val;

SELECT 'STEP 23 DONE: albumin' AS progress;
SELECT COUNT(*) AS filled FROM eicu_sepsis_initial_state WHERE albumin IS NOT NULL;


-- ============================================================================
-- STEP 24: Update apache_score (static per stay)
-- ============================================================================
UPDATE eicu_sepsis_initial_state s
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

SELECT 'STEP 24 DONE: apache_score' AS progress;
SELECT COUNT(*) AS filled FROM eicu_sepsis_initial_state WHERE apache_score IS NOT NULL;

-- ============================================================================
-- STEP 25: Update gcs_score (earliest from nurseCharting)
-- ============================================================================
UPDATE eicu_sepsis_initial_state s
INNER JOIN (
    SELECT nc.patientunitstayid, CAST(nc.nursingchartvalue AS DECIMAL(5,2)) AS val
    FROM nursecharting nc
    INNER JOIN (
        SELECT patientunitstayid, MIN(nursingchartoffset) AS min_offset
        FROM nursecharting
        WHERE patientunitstayid IN (SELECT patientunitstayid FROM patient3)
          AND nursingchartoffset >= 0
          AND LOWER(nursingchartcelltypevallabel) = 'glasgow coma score'
          AND nursingchartvalue REGEXP '^[0-9]+\\.?[0-9]*$'
        GROUP BY patientunitstayid
    ) first_t ON nc.patientunitstayid = first_t.patientunitstayid 
             AND nc.nursingchartoffset = first_t.min_offset
    WHERE LOWER(nc.nursingchartcelltypevallabel) = 'glasgow coma score'
      AND nc.nursingchartvalue REGEXP '^[0-9]+\\.?[0-9]*$'
      AND CAST(nc.nursingchartvalue AS DECIMAL(5,2)) BETWEEN 3 AND 15
) t ON s.patientunitstayid = t.patientunitstayid
SET s.gcs_score = t.val;

-- Fallback: apacheApsVar (eyes+motor+verbal)
UPDATE eicu_sepsis_initial_state s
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
WHERE s.gcs_score IS NULL;

SELECT 'STEP 25 DONE: gcs_score' AS progress;
SELECT COUNT(*) AS filled FROM eicu_sepsis_initial_state WHERE gcs_score IS NOT NULL;

-- ============================================================================
-- STEP 26: Update is_ventilated (at admission, first hour)
-- ============================================================================
UPDATE eicu_sepsis_initial_state s
SET s.is_ventilated = 1
WHERE EXISTS (
    SELECT 1 FROM respiratorycare rc
    WHERE rc.patientunitstayid = s.patientunitstayid
      AND rc.ventstartoffset IS NOT NULL
      AND rc.ventstartoffset <= 60
      AND (rc.ventendoffset IS NULL OR rc.ventendoffset >= 0)
);

-- Supplement from treatment table (first hour)
UPDATE eicu_sepsis_initial_state s
SET s.is_ventilated = 1
WHERE s.is_ventilated = 0
  AND EXISTS (
    SELECT 1 FROM treatment t
    WHERE t.patientunitstayid = s.patientunitstayid
      AND (LOWER(t.treatmentstring) LIKE '%ventilation%'
           OR LOWER(t.treatmentstring) LIKE '%intubation%'
           OR LOWER(t.treatmentstring) LIKE '%mechanical vent%')
      AND t.treatmentoffset >= 0
      AND t.treatmentoffset <= 60
);

SELECT 'STEP 26 DONE: is_ventilated' AS progress;
SELECT SUM(is_ventilated) AS ventilated_count FROM eicu_sepsis_initial_state;

-- ============================================================================
-- STEP 27: Update is_on_rrt (at admission, within 120 min)
-- ============================================================================
UPDATE eicu_sepsis_initial_state s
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
      AND ABS(t.treatmentoffset) <= 120
);

-- Supplement from apacheApsVar
UPDATE eicu_sepsis_initial_state s
SET s.is_on_rrt = 1
WHERE s.is_on_rrt = 0
  AND EXISTS (
    SELECT 1 FROM apacheapsvar a
    WHERE a.patientunitstayid = s.patientunitstayid
      AND a.dialysis = 1
);

SELECT 'STEP 27 DONE: is_on_rrt' AS progress;
SELECT SUM(is_on_rrt) AS rrt_count FROM eicu_sepsis_initial_state;


-- ============================================================================
-- STEP 28: Final verification
-- ============================================================================

-- Overall stats
SELECT 
    COUNT(*) AS total_patients,
    SUM(hospital_expire_flag) AS expired_count,
    ROUND(100.0 * SUM(hospital_expire_flag) / COUNT(*), 2) AS mortality_pct,
    ROUND(AVG(icu_los_hours), 1) AS avg_icu_los_hours,
    ROUND(AVG(age), 1) AS avg_age
FROM eicu_sepsis_initial_state;

-- Field coverage
SELECT 'heart_rate' AS field_name, ROUND(100.0 * SUM(heart_rate IS NOT NULL) / COUNT(*), 2) AS pct FROM eicu_sepsis_initial_state
UNION ALL SELECT 'systolic_bp', ROUND(100.0 * SUM(systolic_bp IS NOT NULL) / COUNT(*), 2) FROM eicu_sepsis_initial_state
UNION ALL SELECT 'mean_bp', ROUND(100.0 * SUM(mean_bp IS NOT NULL) / COUNT(*), 2) FROM eicu_sepsis_initial_state
UNION ALL SELECT 'temperature', ROUND(100.0 * SUM(temperature IS NOT NULL) / COUNT(*), 2) FROM eicu_sepsis_initial_state
UNION ALL SELECT 'spo2', ROUND(100.0 * SUM(spo2 IS NOT NULL) / COUNT(*), 2) FROM eicu_sepsis_initial_state
UNION ALL SELECT 'ph', ROUND(100.0 * SUM(ph IS NOT NULL) / COUNT(*), 2) FROM eicu_sepsis_initial_state
UNION ALL SELECT 'pao2', ROUND(100.0 * SUM(pao2 IS NOT NULL) / COUNT(*), 2) FROM eicu_sepsis_initial_state
UNION ALL SELECT 'lactate', ROUND(100.0 * SUM(lactate IS NOT NULL) / COUNT(*), 2) FROM eicu_sepsis_initial_state
UNION ALL SELECT 'wbc', ROUND(100.0 * SUM(wbc IS NOT NULL) / COUNT(*), 2) FROM eicu_sepsis_initial_state
UNION ALL SELECT 'hemoglobin', ROUND(100.0 * SUM(hemoglobin IS NOT NULL) / COUNT(*), 2) FROM eicu_sepsis_initial_state
UNION ALL SELECT 'platelet', ROUND(100.0 * SUM(platelet IS NOT NULL) / COUNT(*), 2) FROM eicu_sepsis_initial_state
UNION ALL SELECT 'creatinine', ROUND(100.0 * SUM(creatinine IS NOT NULL) / COUNT(*), 2) FROM eicu_sepsis_initial_state
UNION ALL SELECT 'bun', ROUND(100.0 * SUM(bun IS NOT NULL) / COUNT(*), 2) FROM eicu_sepsis_initial_state
UNION ALL SELECT 'albumin', ROUND(100.0 * SUM(albumin IS NOT NULL) / COUNT(*), 2) FROM eicu_sepsis_initial_state
UNION ALL SELECT 'apache_score', ROUND(100.0 * SUM(apache_score IS NOT NULL) / COUNT(*), 2) FROM eicu_sepsis_initial_state
UNION ALL SELECT 'gcs_score', ROUND(100.0 * SUM(gcs_score IS NOT NULL) / COUNT(*), 2) FROM eicu_sepsis_initial_state
UNION ALL SELECT 'is_ventilated=1', ROUND(100.0 * SUM(is_ventilated) / COUNT(*), 2) FROM eicu_sepsis_initial_state
UNION ALL SELECT 'is_on_rrt=1', ROUND(100.0 * SUM(is_on_rrt) / COUNT(*), 2) FROM eicu_sepsis_initial_state;

-- Sample data
SELECT * FROM eicu_sepsis_initial_state LIMIT 20;

SELECT 'ALL 28 STEPS COMPLETE!' AS progress;

