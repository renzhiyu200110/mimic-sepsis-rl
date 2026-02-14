-- ============================================================================
-- eICU Sepsis Patient INITIAL State - FINAL (MySQL, all-in-one)
-- Each patient ONE row: earliest data after ICU admission
-- Source: patient3 table (~6000 sepsis patients)
-- Includes: build table -> fill all fields -> GCS/SOFA calc -> mean imputation
-- ============================================================================

-- ============================================================================
-- STEP 0: Create table + insert base rows
-- ============================================================================
DROP TABLE IF EXISTS eicu_sepsis_initial_state;

CREATE TABLE eicu_sepsis_initial_state (
    patientunitstayid INT PRIMARY KEY,
    patienthealthsystemstayid INT,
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
    icu_los_hours INT DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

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
    CASE WHEN p.gender = 'Male' THEN 'M' WHEN p.gender = 'Female' THEN 'F' ELSE 'Unknown' END,
    CASE WHEN p.hospitaldischargestatus = 'Expired' THEN 1 ELSE 0 END,
    FLOOR(p.unitdischargeoffset / 60)
FROM patient3 p
WHERE p.unitdischargeoffset > 0;

SELECT 'STEP 0 DONE: base table' AS progress;
SELECT COUNT(*) AS patient_count FROM eicu_sepsis_initial_state;


-- ============================================================================
-- STEP 1-7: Vital signs from vitalPeriodic (earliest per patient per field)
-- ============================================================================

-- STEP 1: heart_rate
UPDATE eicu_sepsis_initial_state s INNER JOIN (
    SELECT vp.patientunitstayid, vp.heartrate AS val FROM vitalperiodic vp INNER JOIN (
        SELECT patientunitstayid, MIN(observationoffset) AS mo FROM vitalperiodic
        WHERE patientunitstayid IN (SELECT patientunitstayid FROM patient3) AND observationoffset >= 0 AND heartrate IS NOT NULL
        GROUP BY patientunitstayid
    ) f ON vp.patientunitstayid = f.patientunitstayid AND vp.observationoffset = f.mo WHERE vp.heartrate IS NOT NULL
) t ON s.patientunitstayid = t.patientunitstayid SET s.heart_rate = t.val;
SELECT 'STEP 1: heart_rate' AS progress, COUNT(*) AS filled FROM eicu_sepsis_initial_state WHERE heart_rate IS NOT NULL;

-- STEP 2: systolic_bp
UPDATE eicu_sepsis_initial_state s INNER JOIN (
    SELECT vp.patientunitstayid, vp.systemicsystolic AS val FROM vitalperiodic vp INNER JOIN (
        SELECT patientunitstayid, MIN(observationoffset) AS mo FROM vitalperiodic
        WHERE patientunitstayid IN (SELECT patientunitstayid FROM patient3) AND observationoffset >= 0 AND systemicsystolic IS NOT NULL
        GROUP BY patientunitstayid
    ) f ON vp.patientunitstayid = f.patientunitstayid AND vp.observationoffset = f.mo WHERE vp.systemicsystolic IS NOT NULL
) t ON s.patientunitstayid = t.patientunitstayid SET s.systolic_bp = t.val;
SELECT 'STEP 2: systolic_bp' AS progress, COUNT(*) AS filled FROM eicu_sepsis_initial_state WHERE systolic_bp IS NOT NULL;

-- STEP 3: diastolic_bp
UPDATE eicu_sepsis_initial_state s INNER JOIN (
    SELECT vp.patientunitstayid, vp.systemicdiastolic AS val FROM vitalperiodic vp INNER JOIN (
        SELECT patientunitstayid, MIN(observationoffset) AS mo FROM vitalperiodic
        WHERE patientunitstayid IN (SELECT patientunitstayid FROM patient3) AND observationoffset >= 0 AND systemicdiastolic IS NOT NULL
        GROUP BY patientunitstayid
    ) f ON vp.patientunitstayid = f.patientunitstayid AND vp.observationoffset = f.mo WHERE vp.systemicdiastolic IS NOT NULL
) t ON s.patientunitstayid = t.patientunitstayid SET s.diastolic_bp = t.val;
SELECT 'STEP 3: diastolic_bp' AS progress, COUNT(*) AS filled FROM eicu_sepsis_initial_state WHERE diastolic_bp IS NOT NULL;

-- STEP 4: mean_bp
UPDATE eicu_sepsis_initial_state s INNER JOIN (
    SELECT vp.patientunitstayid, vp.systemicmean AS val FROM vitalperiodic vp INNER JOIN (
        SELECT patientunitstayid, MIN(observationoffset) AS mo FROM vitalperiodic
        WHERE patientunitstayid IN (SELECT patientunitstayid FROM patient3) AND observationoffset >= 0 AND systemicmean IS NOT NULL
        GROUP BY patientunitstayid
    ) f ON vp.patientunitstayid = f.patientunitstayid AND vp.observationoffset = f.mo WHERE vp.systemicmean IS NOT NULL
) t ON s.patientunitstayid = t.patientunitstayid SET s.mean_bp = t.val;
SELECT 'STEP 4: mean_bp' AS progress, COUNT(*) AS filled FROM eicu_sepsis_initial_state WHERE mean_bp IS NOT NULL;

-- STEP 5: respiratory_rate
UPDATE eicu_sepsis_initial_state s INNER JOIN (
    SELECT vp.patientunitstayid, vp.respiration AS val FROM vitalperiodic vp INNER JOIN (
        SELECT patientunitstayid, MIN(observationoffset) AS mo FROM vitalperiodic
        WHERE patientunitstayid IN (SELECT patientunitstayid FROM patient3) AND observationoffset >= 0 AND respiration IS NOT NULL
        GROUP BY patientunitstayid
    ) f ON vp.patientunitstayid = f.patientunitstayid AND vp.observationoffset = f.mo WHERE vp.respiration IS NOT NULL
) t ON s.patientunitstayid = t.patientunitstayid SET s.respiratory_rate = t.val;
SELECT 'STEP 5: respiratory_rate' AS progress, COUNT(*) AS filled FROM eicu_sepsis_initial_state WHERE respiratory_rate IS NOT NULL;

-- STEP 6: temperature
UPDATE eicu_sepsis_initial_state s INNER JOIN (
    SELECT vp.patientunitstayid, vp.temperature AS val FROM vitalperiodic vp INNER JOIN (
        SELECT patientunitstayid, MIN(observationoffset) AS mo FROM vitalperiodic
        WHERE patientunitstayid IN (SELECT patientunitstayid FROM patient3) AND observationoffset >= 0 AND temperature IS NOT NULL
        GROUP BY patientunitstayid
    ) f ON vp.patientunitstayid = f.patientunitstayid AND vp.observationoffset = f.mo WHERE vp.temperature IS NOT NULL
) t ON s.patientunitstayid = t.patientunitstayid SET s.temperature = t.val;
SELECT 'STEP 6: temperature' AS progress, COUNT(*) AS filled FROM eicu_sepsis_initial_state WHERE temperature IS NOT NULL;

-- STEP 7: spo2
UPDATE eicu_sepsis_initial_state s INNER JOIN (
    SELECT vp.patientunitstayid, vp.sao2 AS val FROM vitalperiodic vp INNER JOIN (
        SELECT patientunitstayid, MIN(observationoffset) AS mo FROM vitalperiodic
        WHERE patientunitstayid IN (SELECT patientunitstayid FROM patient3) AND observationoffset >= 0 AND sao2 IS NOT NULL
        GROUP BY patientunitstayid
    ) f ON vp.patientunitstayid = f.patientunitstayid AND vp.observationoffset = f.mo WHERE vp.sao2 IS NOT NULL
) t ON s.patientunitstayid = t.patientunitstayid SET s.spo2 = t.val;
SELECT 'STEP 7: spo2' AS progress, COUNT(*) AS filled FROM eicu_sepsis_initial_state WHERE spo2 IS NOT NULL;


-- ============================================================================
-- STEP 8-13: Blood gas from lab (earliest per patient per labName)
-- ============================================================================

-- STEP 8: ph
UPDATE eicu_sepsis_initial_state s INNER JOIN (
    SELECT l.patientunitstayid, l.labresult AS val FROM lab l INNER JOIN (
        SELECT patientunitstayid, MIN(labresultoffset) AS mo FROM lab
        WHERE patientunitstayid IN (SELECT patientunitstayid FROM patient3) AND labresultoffset >= 0 AND LOWER(labname) = 'ph' AND labresult IS NOT NULL
        GROUP BY patientunitstayid
    ) f ON l.patientunitstayid = f.patientunitstayid AND l.labresultoffset = f.mo WHERE LOWER(l.labname) = 'ph' AND l.labresult IS NOT NULL
) t ON s.patientunitstayid = t.patientunitstayid SET s.ph = t.val;
SELECT 'STEP 8: ph' AS progress, COUNT(*) AS filled FROM eicu_sepsis_initial_state WHERE ph IS NOT NULL;

-- STEP 9: pao2
UPDATE eicu_sepsis_initial_state s INNER JOIN (
    SELECT l.patientunitstayid, l.labresult AS val FROM lab l INNER JOIN (
        SELECT patientunitstayid, MIN(labresultoffset) AS mo FROM lab
        WHERE patientunitstayid IN (SELECT patientunitstayid FROM patient3) AND labresultoffset >= 0 AND LOWER(labname) = 'pao2' AND labresult IS NOT NULL
        GROUP BY patientunitstayid
    ) f ON l.patientunitstayid = f.patientunitstayid AND l.labresultoffset = f.mo WHERE LOWER(l.labname) = 'pao2' AND l.labresult IS NOT NULL
) t ON s.patientunitstayid = t.patientunitstayid SET s.pao2 = t.val;
SELECT 'STEP 9: pao2' AS progress, COUNT(*) AS filled FROM eicu_sepsis_initial_state WHERE pao2 IS NOT NULL;

-- STEP 10: paco2
UPDATE eicu_sepsis_initial_state s INNER JOIN (
    SELECT l.patientunitstayid, l.labresult AS val FROM lab l INNER JOIN (
        SELECT patientunitstayid, MIN(labresultoffset) AS mo FROM lab
        WHERE patientunitstayid IN (SELECT patientunitstayid FROM patient3) AND labresultoffset >= 0 AND LOWER(labname) = 'paco2' AND labresult IS NOT NULL
        GROUP BY patientunitstayid
    ) f ON l.patientunitstayid = f.patientunitstayid AND l.labresultoffset = f.mo WHERE LOWER(l.labname) = 'paco2' AND l.labresult IS NOT NULL
) t ON s.patientunitstayid = t.patientunitstayid SET s.paco2 = t.val;
SELECT 'STEP 10: paco2' AS progress, COUNT(*) AS filled FROM eicu_sepsis_initial_state WHERE paco2 IS NOT NULL;

-- STEP 11: fio2
UPDATE eicu_sepsis_initial_state s INNER JOIN (
    SELECT l.patientunitstayid, l.labresult AS val FROM lab l INNER JOIN (
        SELECT patientunitstayid, MIN(labresultoffset) AS mo FROM lab
        WHERE patientunitstayid IN (SELECT patientunitstayid FROM patient3) AND labresultoffset >= 0 AND LOWER(labname) = 'fio2' AND labresult IS NOT NULL
        GROUP BY patientunitstayid
    ) f ON l.patientunitstayid = f.patientunitstayid AND l.labresultoffset = f.mo WHERE LOWER(l.labname) = 'fio2' AND l.labresult IS NOT NULL
) t ON s.patientunitstayid = t.patientunitstayid SET s.fio2 = t.val;
SELECT 'STEP 11: fio2' AS progress, COUNT(*) AS filled FROM eicu_sepsis_initial_state WHERE fio2 IS NOT NULL;

-- STEP 12: pao2_fio2_ratio (calculated)
UPDATE eicu_sepsis_initial_state SET pao2_fio2_ratio = pao2 / (fio2 / 100.0)
WHERE pao2 IS NOT NULL AND fio2 IS NOT NULL AND fio2 > 0;
SELECT 'STEP 12: pao2_fio2_ratio' AS progress, COUNT(*) AS filled FROM eicu_sepsis_initial_state WHERE pao2_fio2_ratio IS NOT NULL;

-- STEP 13: lactate
UPDATE eicu_sepsis_initial_state s INNER JOIN (
    SELECT l.patientunitstayid, l.labresult AS val FROM lab l INNER JOIN (
        SELECT patientunitstayid, MIN(labresultoffset) AS mo FROM lab
        WHERE patientunitstayid IN (SELECT patientunitstayid FROM patient3) AND labresultoffset >= 0 AND LOWER(labname) = 'lactate' AND labresult IS NOT NULL
        GROUP BY patientunitstayid
    ) f ON l.patientunitstayid = f.patientunitstayid AND l.labresultoffset = f.mo WHERE LOWER(l.labname) = 'lactate' AND l.labresult IS NOT NULL
) t ON s.patientunitstayid = t.patientunitstayid SET s.lactate = t.val;
SELECT 'STEP 13: lactate' AS progress, COUNT(*) AS filled FROM eicu_sepsis_initial_state WHERE lactate IS NOT NULL;


-- ============================================================================
-- STEP 14-23: CBC + Chemistry from lab
-- ============================================================================

-- STEP 14: wbc
UPDATE eicu_sepsis_initial_state s INNER JOIN (
    SELECT l.patientunitstayid, l.labresult AS val FROM lab l INNER JOIN (
        SELECT patientunitstayid, MIN(labresultoffset) AS mo FROM lab
        WHERE patientunitstayid IN (SELECT patientunitstayid FROM patient3) AND labresultoffset >= 0 AND LOWER(labname) = 'wbc x 1000' AND labresult IS NOT NULL
        GROUP BY patientunitstayid
    ) f ON l.patientunitstayid = f.patientunitstayid AND l.labresultoffset = f.mo WHERE LOWER(l.labname) = 'wbc x 1000' AND l.labresult IS NOT NULL
) t ON s.patientunitstayid = t.patientunitstayid SET s.wbc = t.val;
SELECT 'STEP 14: wbc' AS progress, COUNT(*) AS filled FROM eicu_sepsis_initial_state WHERE wbc IS NOT NULL;

-- STEP 15: hemoglobin
UPDATE eicu_sepsis_initial_state s INNER JOIN (
    SELECT l.patientunitstayid, l.labresult AS val FROM lab l INNER JOIN (
        SELECT patientunitstayid, MIN(labresultoffset) AS mo FROM lab
        WHERE patientunitstayid IN (SELECT patientunitstayid FROM patient3) AND labresultoffset >= 0 AND LOWER(labname) = 'hgb' AND labresult IS NOT NULL
        GROUP BY patientunitstayid
    ) f ON l.patientunitstayid = f.patientunitstayid AND l.labresultoffset = f.mo WHERE LOWER(l.labname) = 'hgb' AND l.labresult IS NOT NULL
) t ON s.patientunitstayid = t.patientunitstayid SET s.hemoglobin = t.val;
SELECT 'STEP 15: hemoglobin' AS progress, COUNT(*) AS filled FROM eicu_sepsis_initial_state WHERE hemoglobin IS NOT NULL;

-- STEP 16: platelet
UPDATE eicu_sepsis_initial_state s INNER JOIN (
    SELECT l.patientunitstayid, l.labresult AS val FROM lab l INNER JOIN (
        SELECT patientunitstayid, MIN(labresultoffset) AS mo FROM lab
        WHERE patientunitstayid IN (SELECT patientunitstayid FROM patient3) AND labresultoffset >= 0 AND LOWER(labname) = 'platelets x 1000' AND labresult IS NOT NULL
        GROUP BY patientunitstayid
    ) f ON l.patientunitstayid = f.patientunitstayid AND l.labresultoffset = f.mo WHERE LOWER(l.labname) = 'platelets x 1000' AND l.labresult IS NOT NULL
) t ON s.patientunitstayid = t.patientunitstayid SET s.platelet = t.val;
SELECT 'STEP 16: platelet' AS progress, COUNT(*) AS filled FROM eicu_sepsis_initial_state WHERE platelet IS NOT NULL;

-- STEP 17: sodium
UPDATE eicu_sepsis_initial_state s INNER JOIN (
    SELECT l.patientunitstayid, l.labresult AS val FROM lab l INNER JOIN (
        SELECT patientunitstayid, MIN(labresultoffset) AS mo FROM lab
        WHERE patientunitstayid IN (SELECT patientunitstayid FROM patient3) AND labresultoffset >= 0 AND LOWER(labname) = 'sodium' AND labresult IS NOT NULL
        GROUP BY patientunitstayid
    ) f ON l.patientunitstayid = f.patientunitstayid AND l.labresultoffset = f.mo WHERE LOWER(l.labname) = 'sodium' AND l.labresult IS NOT NULL
) t ON s.patientunitstayid = t.patientunitstayid SET s.sodium = t.val;
SELECT 'STEP 17: sodium' AS progress, COUNT(*) AS filled FROM eicu_sepsis_initial_state WHERE sodium IS NOT NULL;

-- STEP 18: potassium
UPDATE eicu_sepsis_initial_state s INNER JOIN (
    SELECT l.patientunitstayid, l.labresult AS val FROM lab l INNER JOIN (
        SELECT patientunitstayid, MIN(labresultoffset) AS mo FROM lab
        WHERE patientunitstayid IN (SELECT patientunitstayid FROM patient3) AND labresultoffset >= 0 AND LOWER(labname) = 'potassium' AND labresult IS NOT NULL
        GROUP BY patientunitstayid
    ) f ON l.patientunitstayid = f.patientunitstayid AND l.labresultoffset = f.mo WHERE LOWER(l.labname) = 'potassium' AND l.labresult IS NOT NULL
) t ON s.patientunitstayid = t.patientunitstayid SET s.potassium = t.val;
SELECT 'STEP 18: potassium' AS progress, COUNT(*) AS filled FROM eicu_sepsis_initial_state WHERE potassium IS NOT NULL;

-- STEP 19: chloride
UPDATE eicu_sepsis_initial_state s INNER JOIN (
    SELECT l.patientunitstayid, l.labresult AS val FROM lab l INNER JOIN (
        SELECT patientunitstayid, MIN(labresultoffset) AS mo FROM lab
        WHERE patientunitstayid IN (SELECT patientunitstayid FROM patient3) AND labresultoffset >= 0 AND LOWER(labname) = 'chloride' AND labresult IS NOT NULL
        GROUP BY patientunitstayid
    ) f ON l.patientunitstayid = f.patientunitstayid AND l.labresultoffset = f.mo WHERE LOWER(l.labname) = 'chloride' AND l.labresult IS NOT NULL
) t ON s.patientunitstayid = t.patientunitstayid SET s.chloride = t.val;
SELECT 'STEP 19: chloride' AS progress, COUNT(*) AS filled FROM eicu_sepsis_initial_state WHERE chloride IS NOT NULL;

-- STEP 20: bicarbonate
UPDATE eicu_sepsis_initial_state s INNER JOIN (
    SELECT l.patientunitstayid, l.labresult AS val FROM lab l INNER JOIN (
        SELECT patientunitstayid, MIN(labresultoffset) AS mo FROM lab
        WHERE patientunitstayid IN (SELECT patientunitstayid FROM patient3) AND labresultoffset >= 0 AND LOWER(labname) IN ('bicarbonate', 'hco3') AND labresult IS NOT NULL
        GROUP BY patientunitstayid
    ) f ON l.patientunitstayid = f.patientunitstayid AND l.labresultoffset = f.mo WHERE LOWER(l.labname) IN ('bicarbonate', 'hco3') AND l.labresult IS NOT NULL
) t ON s.patientunitstayid = t.patientunitstayid SET s.bicarbonate = t.val;
SELECT 'STEP 20: bicarbonate' AS progress, COUNT(*) AS filled FROM eicu_sepsis_initial_state WHERE bicarbonate IS NOT NULL;

-- STEP 21: creatinine
UPDATE eicu_sepsis_initial_state s INNER JOIN (
    SELECT l.patientunitstayid, l.labresult AS val FROM lab l INNER JOIN (
        SELECT patientunitstayid, MIN(labresultoffset) AS mo FROM lab
        WHERE patientunitstayid IN (SELECT patientunitstayid FROM patient3) AND labresultoffset >= 0 AND LOWER(labname) = 'creatinine' AND labresult IS NOT NULL
        GROUP BY patientunitstayid
    ) f ON l.patientunitstayid = f.patientunitstayid AND l.labresultoffset = f.mo WHERE LOWER(l.labname) = 'creatinine' AND l.labresult IS NOT NULL
) t ON s.patientunitstayid = t.patientunitstayid SET s.creatinine = t.val;
SELECT 'STEP 21: creatinine' AS progress, COUNT(*) AS filled FROM eicu_sepsis_initial_state WHERE creatinine IS NOT NULL;

-- STEP 22: bun
UPDATE eicu_sepsis_initial_state s INNER JOIN (
    SELECT l.patientunitstayid, l.labresult AS val FROM lab l INNER JOIN (
        SELECT patientunitstayid, MIN(labresultoffset) AS mo FROM lab
        WHERE patientunitstayid IN (SELECT patientunitstayid FROM patient3) AND labresultoffset >= 0 AND LOWER(labname) = 'bun' AND labresult IS NOT NULL
        GROUP BY patientunitstayid
    ) f ON l.patientunitstayid = f.patientunitstayid AND l.labresultoffset = f.mo WHERE LOWER(l.labname) = 'bun' AND l.labresult IS NOT NULL
) t ON s.patientunitstayid = t.patientunitstayid SET s.bun = t.val;
SELECT 'STEP 22: bun' AS progress, COUNT(*) AS filled FROM eicu_sepsis_initial_state WHERE bun IS NOT NULL;

-- STEP 23: albumin
UPDATE eicu_sepsis_initial_state s INNER JOIN (
    SELECT l.patientunitstayid, l.labresult AS val FROM lab l INNER JOIN (
        SELECT patientunitstayid, MIN(labresultoffset) AS mo FROM lab
        WHERE patientunitstayid IN (SELECT patientunitstayid FROM patient3) AND labresultoffset >= 0 AND LOWER(labname) = 'albumin' AND labresult IS NOT NULL
        GROUP BY patientunitstayid
    ) f ON l.patientunitstayid = f.patientunitstayid AND l.labresultoffset = f.mo WHERE LOWER(l.labname) = 'albumin' AND l.labresult IS NOT NULL
) t ON s.patientunitstayid = t.patientunitstayid SET s.albumin = t.val;
SELECT 'STEP 23: albumin' AS progress, COUNT(*) AS filled FROM eicu_sepsis_initial_state WHERE albumin IS NOT NULL;


-- ============================================================================
-- STEP 24: apache_score (static per stay)
-- ============================================================================
UPDATE eicu_sepsis_initial_state s INNER JOIN (
    SELECT apr.patientunitstayid, MAX(apr.apachescore) AS score
    FROM apachepatientresult apr
    WHERE apr.patientunitstayid IN (SELECT patientunitstayid FROM patient3)
      AND apr.apachescore IS NOT NULL AND apr.apachescore >= 0
    GROUP BY apr.patientunitstayid
) a ON s.patientunitstayid = a.patientunitstayid SET s.apache_score = a.score;
SELECT 'STEP 24: apache_score' AS progress, COUNT(*) AS filled FROM eicu_sepsis_initial_state WHERE apache_score IS NOT NULL;

-- ============================================================================
-- STEP 25: gcs_score
-- Part A: from nurseCharting 'Glasgow coma score' (earliest)
-- Part B: fallback from apacheApsVar (eyes + motor + verbal)
-- ============================================================================

-- Part A: nurseCharting
UPDATE eicu_sepsis_initial_state s INNER JOIN (
    SELECT nc.patientunitstayid, CAST(nc.nursingchartvalue AS DECIMAL(5,2)) AS val
    FROM nursecharting nc INNER JOIN (
        SELECT patientunitstayid, MIN(nursingchartoffset) AS mo FROM nursecharting
        WHERE patientunitstayid IN (SELECT patientunitstayid FROM patient3)
          AND nursingchartoffset >= 0
          AND LOWER(nursingchartcelltypevallabel) = 'glasgow coma score'
          AND nursingchartvalue REGEXP '^[0-9]+\\.?[0-9]*$'
        GROUP BY patientunitstayid
    ) f ON nc.patientunitstayid = f.patientunitstayid AND nc.nursingchartoffset = f.mo
    WHERE LOWER(nc.nursingchartcelltypevallabel) = 'glasgow coma score'
      AND nc.nursingchartvalue REGEXP '^[0-9]+\\.?[0-9]*$'
      AND CAST(nc.nursingchartvalue AS DECIMAL(5,2)) BETWEEN 3 AND 15
) t ON s.patientunitstayid = t.patientunitstayid SET s.gcs_score = t.val;

SELECT 'STEP 25A: gcs from nurseCharting' AS progress, COUNT(*) AS filled FROM eicu_sepsis_initial_state WHERE gcs_score IS NOT NULL;

-- Part B: fallback from apacheApsVar
UPDATE eicu_sepsis_initial_state s INNER JOIN (
    SELECT a.patientunitstayid,
           (COALESCE(a.eyes, 0) + COALESCE(a.motor, 0) + COALESCE(a.verbal, 0)) AS gcs_total
    FROM apacheapsvar a
    WHERE a.patientunitstayid IN (SELECT patientunitstayid FROM patient3)
      AND a.eyes IS NOT NULL AND a.motor IS NOT NULL AND a.verbal IS NOT NULL
) af ON s.patientunitstayid = af.patientunitstayid
SET s.gcs_score = af.gcs_total
WHERE s.gcs_score IS NULL;

SELECT 'STEP 25B: gcs fallback from apacheApsVar' AS progress, COUNT(*) AS filled FROM eicu_sepsis_initial_state WHERE gcs_score IS NOT NULL;

-- ============================================================================
-- STEP 26: is_ventilated (来源: respiratorycare表)
-- 规则:
--   ventstartoffset < 0 → 进ICU前就在用呼吸机 → 入ICU时在用 → 1
--   ventstartoffset != 0 AND ventendoffset = 0 → 用上后一直没撤 → 1
--   ventstartoffset = 0 AND ventendoffset = 0 → 根本没用呼吸机 → 排除
--   ventstartoffset >= 0 AND ventendoffset > 0 → 正常使用期间，检查是否覆盖入ICU时刻(offset=0)
-- ============================================================================
UPDATE eicu_sepsis_initial_state s SET s.is_ventilated = 1
WHERE EXISTS (
    SELECT 1 FROM respiratorycare rc
    WHERE rc.patientunitstayid = s.patientunitstayid
      AND NOT (rc.ventstartoffset = 0 AND rc.ventendoffset = 0)  -- 排除根本没用的
      AND (
          -- 情况1: 进ICU前就在用呼吸机
          rc.ventstartoffset < 0
          -- 情况2: 用上后一直没撤 (ventendoffset=0代表未结束)
          OR (rc.ventstartoffset != 0 AND rc.ventendoffset = 0)
          -- 情况3: 正常记录，入ICU时刻(offset=0)落在使用区间内
          OR (rc.ventstartoffset <= 0 AND rc.ventendoffset > 0)
          -- 情况4: ICU入院后短时间内开始使用（1小时内）
          OR (rc.ventstartoffset > 0 AND rc.ventstartoffset <= 60)
      )
);
SELECT 'STEP 26: is_ventilated' AS progress, SUM(is_ventilated) AS ventilated_count, COUNT(*) AS total FROM eicu_sepsis_initial_state;

-- ============================================================================
-- STEP 27: is_on_rrt (来源: treatment表, treatmentstring包含'dialysis')
-- 规则: treatmentstring中包含dialysis就代表透析
-- 时间: 入ICU前后120分钟内有透析记录即算
-- ============================================================================
UPDATE eicu_sepsis_initial_state s SET s.is_on_rrt = 1
WHERE EXISTS (
    SELECT 1 FROM treatment t
    WHERE t.patientunitstayid = s.patientunitstayid
      AND LOWER(t.treatmentstring) LIKE '%dialysis%'
      AND ABS(t.treatmentoffset) <= 120
);
SELECT 'STEP 27: is_on_rrt' AS progress, SUM(is_on_rrt) AS rrt_count, COUNT(*) AS total FROM eicu_sepsis_initial_state;


-- ============================================================================
-- STEP 28: Fetch bilirubin for SOFA calculation (temp column)
-- ============================================================================
ALTER TABLE eicu_sepsis_initial_state ADD COLUMN bilirubin FLOAT DEFAULT NULL;

UPDATE eicu_sepsis_initial_state s INNER JOIN (
    SELECT l.patientunitstayid, l.labresult AS val FROM lab l INNER JOIN (
        SELECT patientunitstayid, MIN(labresultoffset) AS mo FROM lab
        WHERE patientunitstayid IN (SELECT patientunitstayid FROM patient3) AND labresultoffset >= 0 AND LOWER(labname) = 'total bilirubin' AND labresult IS NOT NULL
        GROUP BY patientunitstayid
    ) f ON l.patientunitstayid = f.patientunitstayid AND l.labresultoffset = f.mo WHERE LOWER(l.labname) = 'total bilirubin' AND l.labresult IS NOT NULL
) t ON s.patientunitstayid = t.patientunitstayid SET s.bilirubin = t.val;

SELECT 'STEP 28: bilirubin fetched' AS progress,
    SUM(bilirubin IS NOT NULL) AS filled, SUM(bilirubin IS NULL) AS still_null
FROM eicu_sepsis_initial_state;

-- ============================================================================
-- STEP 29: Calculate SOFA score
-- Respiration: PF ratio >= 400->0, <400->1, <300->2, <200->3, <100->4
-- Coagulation: Platelet >= 150->0, <150->1, <100->2, <50->3, <20->4
-- Liver: Bilirubin <1.2->0, <2.0->1, <6.0->2, <12.0->3, >=12->4
-- Cardiovascular: MAP >= 70->0, <70->1 (simplified, no vasopressor info)
-- CNS: GCS >= 15->0, >=13->1, >=10->2, >=6->3, <6->4
-- Renal: Creatinine <1.2->0, <2.0->1, <3.5->2, <5.0->3, >=5.0->4
-- ============================================================================
UPDATE eicu_sepsis_initial_state
SET sofa_score =
    COALESCE(CASE WHEN pao2_fio2_ratio IS NULL THEN NULL WHEN pao2_fio2_ratio >= 400 THEN 0 WHEN pao2_fio2_ratio >= 300 THEN 1 WHEN pao2_fio2_ratio >= 200 THEN 2 WHEN pao2_fio2_ratio >= 100 THEN 3 ELSE 4 END, 0)
  + COALESCE(CASE WHEN platelet IS NULL THEN NULL WHEN platelet >= 150 THEN 0 WHEN platelet >= 100 THEN 1 WHEN platelet >= 50 THEN 2 WHEN platelet >= 20 THEN 3 ELSE 4 END, 0)
  + COALESCE(CASE WHEN bilirubin IS NULL THEN NULL WHEN bilirubin < 1.2 THEN 0 WHEN bilirubin < 2.0 THEN 1 WHEN bilirubin < 6.0 THEN 2 WHEN bilirubin < 12.0 THEN 3 ELSE 4 END, 0)
  + COALESCE(CASE WHEN mean_bp IS NULL THEN NULL WHEN mean_bp >= 70 THEN 0 ELSE 1 END, 0)
  + COALESCE(CASE WHEN gcs_score IS NULL THEN NULL WHEN gcs_score >= 15 THEN 0 WHEN gcs_score >= 13 THEN 1 WHEN gcs_score >= 10 THEN 2 WHEN gcs_score >= 6 THEN 3 ELSE 4 END, 0)
  + COALESCE(CASE WHEN creatinine IS NULL THEN NULL WHEN creatinine < 1.2 THEN 0 WHEN creatinine < 2.0 THEN 1 WHEN creatinine < 3.5 THEN 2 WHEN creatinine < 5.0 THEN 3 ELSE 4 END, 0);

ALTER TABLE eicu_sepsis_initial_state DROP COLUMN bilirubin;

SELECT 'STEP 29: sofa_score calculated, bilirubin dropped' AS progress;
SELECT SUM(sofa_score IS NOT NULL) AS sofa_filled, ROUND(AVG(sofa_score), 2) AS avg_sofa,
       MIN(sofa_score) AS min_sofa, MAX(sofa_score) AS max_sofa
FROM eicu_sepsis_initial_state;


-- ============================================================================
-- STEP 30: Global mean imputation for ALL remaining NULLs
-- (26 numeric columns including gcs_score, sofa_score, apache_score)
-- ============================================================================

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

SELECT 'STEP 30: global means calculated' AS progress;
SELECT * FROM tmp_global_means;

-- Fill each column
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
SELECT 'STEP 30 DONE: all NULLs filled with global mean' AS progress;


-- ============================================================================
-- STEP 31: Final verification
-- ============================================================================

-- NULL count check (should all be 0)
SELECT 'STEP 31: NULL count check' AS progress;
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
    SUM(apache_score IS NULL) AS apache_null,
    SUM(gcs_score IS NULL) AS gcs_null,
    SUM(sofa_score IS NULL) AS sofa_null
FROM eicu_sepsis_initial_state;

-- Summary statistics
SELECT 
    COUNT(*) AS total_patients,
    ROUND(AVG(age), 1) AS avg_age,
    ROUND(AVG(heart_rate), 2) AS avg_hr,
    ROUND(AVG(mean_bp), 2) AS avg_mbp,
    ROUND(AVG(respiratory_rate), 2) AS avg_rr,
    ROUND(AVG(temperature), 2) AS avg_temp,
    ROUND(AVG(spo2), 2) AS avg_spo2,
    ROUND(AVG(lactate), 2) AS avg_lactate,
    ROUND(AVG(creatinine), 2) AS avg_cr,
    ROUND(AVG(apache_score), 2) AS avg_apache,
    ROUND(AVG(gcs_score), 2) AS avg_gcs,
    ROUND(AVG(sofa_score), 2) AS avg_sofa,
    SUM(is_ventilated) AS ventilated_count,
    SUM(is_on_rrt) AS rrt_count,
    SUM(hospital_expire_flag) AS expired,
    ROUND(100.0 * SUM(hospital_expire_flag) / COUNT(*), 2) AS mortality_pct
FROM eicu_sepsis_initial_state;

-- Sample data
SELECT * FROM eicu_sepsis_initial_state LIMIT 10;

SELECT 'ALL DONE! eicu_sepsis_initial_state table is complete.' AS progress;
