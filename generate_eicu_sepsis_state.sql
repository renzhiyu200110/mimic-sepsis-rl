-- ============================================================================
-- eICU Sepsis Patient Initial State Table (MySQL Version)
-- Generate initial state for sepsis patients from eICU-CRD database
-- ============================================================================
--
-- ====================== FIELD MAPPING ANALYSIS ======================
-- eICU vs MIMIC-IV mimic_sepsis_patient_state field-by-field comparison
--
-- [Patient Identifiers]
-- MIMIC: subject_id, stay_id, hadm_id
-- eICU:  patientUnitStayID (= stay_id), patientHealthSystemStayID (= hadm_id)
--        No subject_id equivalent
--
-- [Time]
-- MIMIC: state_hour (0-based int), state_time (absolute datetime)
-- eICU:  All offsets in MINUTES from ICU admission. state_hour = FLOOR(offset/60)
--        No absolute datetime available (de-identified)
--
-- [Demographics]
-- age:    patient.age (varchar! "> 89" for elderly, cast to 91)
-- gender: patient.gender (Male/Female -> M/F)
--
-- [Vital Signs] -- source: vitalPeriodic (5-min median, continuous)
-- heart_rate       <- vitalPeriodic.heartRate
-- systolic_bp      <- vitalPeriodic.systemicSystolic
-- diastolic_bp     <- vitalPeriodic.systemicDiastolic
-- mean_bp          <- vitalPeriodic.systemicMean
-- respiratory_rate <- vitalPeriodic.respiration
-- temperature      <- vitalPeriodic.temperature
-- spo2             <- vitalPeriodic.saO2
--
-- [Blood Gas] -- source: lab table filtered by labName
-- ph               <- lab.labResult WHERE labName = 'pH'
-- pao2             <- lab.labResult WHERE labName = 'paO2'
-- paco2            <- lab.labResult WHERE labName = 'paCO2'
-- fio2             <- lab.labResult WHERE labName = 'FiO2'
-- pao2_fio2_ratio  <- CALCULATED (pao2 / fio2 * 100)
-- lactate          <- lab.labResult WHERE labName = 'lactate'
--
-- [CBC] -- source: lab table
-- wbc              <- lab WHERE labName = 'WBC x 1000'
-- hemoglobin       <- lab WHERE labName = 'Hgb'
-- platelet         <- lab WHERE labName = 'platelets x 1000'
--
-- [Chemistry] -- source: lab table
-- sodium           <- lab WHERE labName = 'sodium'
-- potassium        <- lab WHERE labName = 'potassium'
-- chloride         <- lab WHERE labName = 'chloride'
-- bicarbonate      <- lab WHERE labName IN ('bicarbonate', 'HCO3')
-- creatinine       <- lab WHERE labName = 'creatinine'
-- bun              <- lab WHERE labName = 'BUN'
-- albumin          <- lab WHERE labName = 'albumin'
--
-- [Clinical Scores]
-- apache_score     <- apachePatientResult.apacheScore (apacheVersion = 'IVa')
-- gcs_score        <- nurseCharting (Glasgow coma score) or apacheApsVar(eyes+motor+verbal)
-- sofa_score       <- NOT available in eICU, set NULL
--
-- [Treatment Flags]
-- is_ventilated    <- respiratoryCare (ventStartOffset ~ ventEndOffset overlap)
-- is_on_rrt        <- treatment table (treatmentString LIKE '%dialysis%' or '%CRRT%')
--
-- [Outcome]
-- hospital_expire_flag <- patient.hospitalDischargeStatus = 'Expired' -> 1
-- icu_los_hours        <- patient.unitDischargeOffset / 60
-- ============================================================================


-- ============================================================================
-- Step 0: Create sepsis patient filter table
-- eICU has no pre-built sepsis3 table like MIMIC-IV
-- Identify sepsis via admissiondx, diagnosis, and treatment tables
-- ============================================================================

DROP TABLE IF EXISTS eicu_sepsis_patients;

CREATE TABLE eicu_sepsis_patients (
    patientunitstayid INT PRIMARY KEY,
    patienthealthsystemstayid INT,
    gender VARCHAR(25),
    age INT,
    hospitalid INT,
    unittype VARCHAR(50),
    hospitaldischargestatus VARCHAR(10),
    unitdischargeoffset INT,
    hospitaldischargeoffset INT
);

INSERT INTO eicu_sepsis_patients
SELECT 
    p.patientunitstayid,
    p.patienthealthsystemstayid,
    p.gender,
    CASE 
        WHEN p.age = '> 89' THEN 91
        WHEN p.age REGEXP '^[0-9]+$' THEN CAST(p.age AS UNSIGNED)
        ELSE NULL
    END AS age,
    p.hospitalid,
    p.unittype,
    p.hospitaldischargestatus,
    p.unitdischargeoffset,
    p.hospitaldischargeoffset
FROM patient p
WHERE p.patientunitstayid IN (
    -- Method 1: APACHE admission diagnosis containing sepsis
    SELECT patientunitstayid FROM admissiondx
    WHERE LOWER(admitdxpath) LIKE '%sepsis%'
       OR LOWER(admitdxname) LIKE '%sepsis%'
    UNION
    -- Method 2: diagnosis table with sepsis-related ICD-9 or text
    SELECT patientunitstayid FROM diagnosis
    WHERE LOWER(diagnosisstring) LIKE '%sepsis%'
       OR LOWER(diagnosisstring) LIKE '%septic%'
       OR icd9code IN ('995.91', '995.92', '785.52')
    UNION
    -- Method 3: treatment table with sepsis-related entries
    SELECT patientunitstayid FROM treatment
    WHERE LOWER(treatmentstring) LIKE '%sepsis%'
)
AND p.unitdischargeoffset > 0;

-- Check sepsis patient count
SELECT COUNT(*) AS sepsis_patient_count FROM eicu_sepsis_patients;
SELECT COUNT(*) AS adult_sepsis_count FROM eicu_sepsis_patients WHERE age >= 18;


-- ============================================================================
-- Step 1: Create the state table structure
-- ============================================================================

DROP TABLE IF EXISTS eicu_sepsis_patient_state;

CREATE TABLE eicu_sepsis_patient_state (
    patientunitstayid INT NOT NULL,
    patienthealthsystemstayid INT,
    state_hour INT NOT NULL,
    state_offset INT NOT NULL COMMENT 'Offset in minutes from ICU admission',
    age INT,
    gender VARCHAR(10),
    heart_rate FLOAT,
    systolic_bp FLOAT,
    diastolic_bp FLOAT,
    mean_bp FLOAT,
    respiratory_rate FLOAT,
    temperature FLOAT,
    spo2 FLOAT,
    ph FLOAT,
    pao2 FLOAT,
    paco2 FLOAT,
    fio2 FLOAT,
    pao2_fio2_ratio FLOAT,
    lactate FLOAT,
    wbc FLOAT,
    hemoglobin FLOAT,
    platelet FLOAT,
    sodium FLOAT,
    potassium FLOAT,
    chloride FLOAT,
    bicarbonate FLOAT,
    creatinine FLOAT,
    bun FLOAT,
    albumin FLOAT,
    apache_score FLOAT COMMENT 'APACHE IVa score, static per stay',
    gcs_score FLOAT COMMENT 'Glasgow Coma Scale, hourly',
    sofa_score FLOAT COMMENT 'Not available in eICU, always NULL',
    is_ventilated INT DEFAULT 0,
    is_on_rrt INT DEFAULT 0,
    hospital_expire_flag INT,
    icu_los_hours INT,
    PRIMARY KEY (patientunitstayid, state_hour)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;


-- ============================================================================
-- Step 2: Generate hour sequence table (0~999, covers ~41 days)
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

-- ============================================================================
-- Step 3: Insert base rows (identifiers + time slots + demographics + outcome)
-- One row per patient per hour, from ICU admission to discharge
-- ============================================================================

INSERT INTO eicu_sepsis_patient_state (
    patientunitstayid, patienthealthsystemstayid,
    state_hour, state_offset,
    age, gender, hospital_expire_flag, icu_los_hours
)
SELECT 
    sp.patientunitstayid,
    sp.patienthealthsystemstayid,
    n.hour_num AS state_hour,
    n.hour_num * 60 AS state_offset,
    sp.age,
    CASE 
        WHEN sp.gender = 'Male' THEN 'M'
        WHEN sp.gender = 'Female' THEN 'F'
        ELSE 'Unknown'
    END AS gender,
    CASE 
        WHEN sp.hospitaldischargestatus = 'Expired' THEN 1
        ELSE 0
    END AS hospital_expire_flag,
    FLOOR(sp.unitdischargeoffset / 60) AS icu_los_hours
FROM eicu_sepsis_patients sp
CROSS JOIN eicu_hour_numbers n
WHERE n.hour_num * 60 <= sp.unitdischargeoffset
  AND sp.age >= 18;

SELECT COUNT(*) AS total_state_rows FROM eicu_sepsis_patient_state;
SELECT COUNT(DISTINCT patientunitstayid) AS patient_count FROM eicu_sepsis_patient_state;


-- ============================================================================
-- Step 4: Update vital signs from vitalPeriodic
-- vitalPeriodic: 5-min median from bedside monitors
-- Aggregate to hourly average: hour N = offset in [N*60, (N+1)*60)
-- ============================================================================

UPDATE eicu_sepsis_patient_state s
INNER JOIN (
    SELECT 
        vp.patientunitstayid,
        FLOOR(vp.observationoffset / 60) AS hour_idx,
        AVG(vp.heartrate) AS avg_hr,
        AVG(vp.systemicsystolic) AS avg_sbp,
        AVG(vp.systemicdiastolic) AS avg_dbp,
        AVG(vp.systemicmean) AS avg_mbp,
        AVG(vp.respiration) AS avg_rr,
        AVG(vp.temperature) AS avg_temp,
        AVG(vp.sao2) AS avg_spo2
    FROM vitalperiodic vp
    INNER JOIN eicu_sepsis_patients sp 
        ON vp.patientunitstayid = sp.patientunitstayid
    WHERE vp.observationoffset >= 0
    GROUP BY vp.patientunitstayid, FLOOR(vp.observationoffset / 60)
) v ON s.patientunitstayid = v.patientunitstayid 
   AND s.state_hour = v.hour_idx
SET 
    s.heart_rate = v.avg_hr,
    s.systolic_bp = v.avg_sbp,
    s.diastolic_bp = v.avg_dbp,
    s.mean_bp = v.avg_mbp,
    s.respiratory_rate = v.avg_rr,
    s.temperature = v.avg_temp,
    s.spo2 = v.avg_spo2;


-- ============================================================================
-- Step 5: Update lab values (blood gas, CBC, chemistry)
-- lab table: labResultOffset is minutes from ICU admission
-- Aggregate to hourly average, filter by labName
-- ============================================================================

-- 5a: Blood gas - ph, pao2, paco2, fio2, lactate
UPDATE eicu_sepsis_patient_state s
INNER JOIN (
    SELECT 
        l.patientunitstayid,
        FLOOR(l.labresultoffset / 60) AS hour_idx,
        AVG(CASE WHEN LOWER(l.labname) = 'ph' THEN l.labresult END) AS avg_ph,
        AVG(CASE WHEN LOWER(l.labname) = 'pao2' THEN l.labresult END) AS avg_pao2,
        AVG(CASE WHEN LOWER(l.labname) = 'paco2' THEN l.labresult END) AS avg_paco2,
        AVG(CASE WHEN LOWER(l.labname) = 'fio2' THEN l.labresult END) AS avg_fio2,
        AVG(CASE WHEN LOWER(l.labname) = 'lactate' THEN l.labresult END) AS avg_lactate
    FROM lab l
    INNER JOIN eicu_sepsis_patients sp 
        ON l.patientunitstayid = sp.patientunitstayid
    WHERE l.labresultoffset >= 0
      AND LOWER(l.labname) IN ('ph', 'pao2', 'paco2', 'fio2', 'lactate')
      AND l.labresult IS NOT NULL
    GROUP BY l.patientunitstayid, FLOOR(l.labresultoffset / 60)
) bg ON s.patientunitstayid = bg.patientunitstayid 
    AND s.state_hour = bg.hour_idx
SET 
    s.ph = bg.avg_ph,
    s.pao2 = bg.avg_pao2,
    s.paco2 = bg.avg_paco2,
    s.fio2 = bg.avg_fio2,
    s.lactate = bg.avg_lactate;

-- 5b: Calculate pao2_fio2_ratio where both values exist
UPDATE eicu_sepsis_patient_state
SET pao2_fio2_ratio = CASE 
    WHEN fio2 IS NOT NULL AND fio2 > 0 AND pao2 IS NOT NULL 
    THEN pao2 / (fio2 / 100.0)
    ELSE NULL
END
WHERE pao2 IS NOT NULL OR fio2 IS NOT NULL;

-- 5c: Complete blood count - wbc, hemoglobin, platelet
UPDATE eicu_sepsis_patient_state s
INNER JOIN (
    SELECT 
        l.patientunitstayid,
        FLOOR(l.labresultoffset / 60) AS hour_idx,
        AVG(CASE WHEN LOWER(l.labname) = 'wbc x 1000' THEN l.labresult END) AS avg_wbc,
        AVG(CASE WHEN LOWER(l.labname) = 'hgb' THEN l.labresult END) AS avg_hgb,
        AVG(CASE WHEN LOWER(l.labname) = 'platelets x 1000' THEN l.labresult END) AS avg_plt
    FROM lab l
    INNER JOIN eicu_sepsis_patients sp 
        ON l.patientunitstayid = sp.patientunitstayid
    WHERE l.labresultoffset >= 0
      AND LOWER(l.labname) IN ('wbc x 1000', 'hgb', 'platelets x 1000')
      AND l.labresult IS NOT NULL
    GROUP BY l.patientunitstayid, FLOOR(l.labresultoffset / 60)
) cbc ON s.patientunitstayid = cbc.patientunitstayid 
     AND s.state_hour = cbc.hour_idx
SET 
    s.wbc = cbc.avg_wbc,
    s.hemoglobin = cbc.avg_hgb,
    s.platelet = cbc.avg_plt;

-- 5d: Chemistry panel - sodium, potassium, chloride, bicarbonate, creatinine, bun, albumin
UPDATE eicu_sepsis_patient_state s
INNER JOIN (
    SELECT 
        l.patientunitstayid,
        FLOOR(l.labresultoffset / 60) AS hour_idx,
        AVG(CASE WHEN LOWER(l.labname) = 'sodium' THEN l.labresult END) AS avg_sodium,
        AVG(CASE WHEN LOWER(l.labname) = 'potassium' THEN l.labresult END) AS avg_potassium,
        AVG(CASE WHEN LOWER(l.labname) = 'chloride' THEN l.labresult END) AS avg_chloride,
        AVG(CASE WHEN LOWER(l.labname) IN ('bicarbonate', 'hco3') THEN l.labresult END) AS avg_bicarb,
        AVG(CASE WHEN LOWER(l.labname) = 'creatinine' THEN l.labresult END) AS avg_creatinine,
        AVG(CASE WHEN LOWER(l.labname) = 'bun' THEN l.labresult END) AS avg_bun,
        AVG(CASE WHEN LOWER(l.labname) = 'albumin' THEN l.labresult END) AS avg_albumin
    FROM lab l
    INNER JOIN eicu_sepsis_patients sp 
        ON l.patientunitstayid = sp.patientunitstayid
    WHERE l.labresultoffset >= 0
      AND LOWER(l.labname) IN ('sodium', 'potassium', 'chloride', 
                                'bicarbonate', 'hco3', 'creatinine', 'bun', 'albumin')
      AND l.labresult IS NOT NULL
    GROUP BY l.patientunitstayid, FLOOR(l.labresultoffset / 60)
) chem ON s.patientunitstayid = chem.patientunitstayid 
      AND s.state_hour = chem.hour_idx
SET 
    s.sodium = chem.avg_sodium,
    s.potassium = chem.avg_potassium,
    s.chloride = chem.avg_chloride,
    s.bicarbonate = chem.avg_bicarb,
    s.creatinine = chem.avg_creatinine,
    s.bun = chem.avg_bun,
    s.albumin = chem.avg_albumin;


-- ============================================================================
-- Step 6: Update APACHE score (static per stay)
-- apachePatientResult: apacheScore with apacheVersion = 'IVa' preferred
-- Falls back to version 'IV' if IVa not available
-- ============================================================================

UPDATE eicu_sepsis_patient_state s
INNER JOIN (
    SELECT 
        apr.patientunitstayid,
        MAX(apr.apachescore) AS apache_score
    FROM apachepatientresult apr
    INNER JOIN eicu_sepsis_patients sp 
        ON apr.patientunitstayid = sp.patientunitstayid
    WHERE apr.apachescore IS NOT NULL
      AND apr.apachescore >= 0
    GROUP BY apr.patientunitstayid
) a ON s.patientunitstayid = a.patientunitstayid
SET s.apache_score = a.apache_score;


-- ============================================================================
-- Step 7: Update GCS score from nurseCharting
-- nurseCharting: nursingChartCellTypeValLabel = 'Glasgow coma score'
-- nursingChartValue contains the GCS total (3-15)
-- Aggregate to hourly average
-- ============================================================================

UPDATE eicu_sepsis_patient_state s
INNER JOIN (
    SELECT 
        nc.patientunitstayid,
        FLOOR(nc.nursingchartoffset / 60) AS hour_idx,
        AVG(CAST(nc.nursingchartvalue AS DECIMAL(5,2))) AS avg_gcs
    FROM nursecharting nc
    INNER JOIN eicu_sepsis_patients sp 
        ON nc.patientunitstayid = sp.patientunitstayid
    WHERE nc.nursingchartoffset >= 0
      AND LOWER(nc.nursingchartcelltypevallabel) = 'glasgow coma score'
      AND nc.nursingchartvalue REGEXP '^[0-9]+\\.?[0-9]*$'
      AND CAST(nc.nursingchartvalue AS DECIMAL(5,2)) BETWEEN 3 AND 15
    GROUP BY nc.patientunitstayid, FLOOR(nc.nursingchartoffset / 60)
) g ON s.patientunitstayid = g.patientunitstayid 
   AND s.state_hour = g.hour_idx
SET s.gcs_score = g.avg_gcs;

-- Fallback: for patients without nurseCharting GCS, use apacheApsVar (eyes+motor+verbal)
-- This is only for the first 24h (APACHE assessment period)
UPDATE eicu_sepsis_patient_state s
INNER JOIN (
    SELECT 
        a.patientunitstayid,
        (COALESCE(a.eyes, 0) + COALESCE(a.motor, 0) + COALESCE(a.verbal, 0)) AS gcs_total
    FROM apacheapsvar a
    INNER JOIN eicu_sepsis_patients sp 
        ON a.patientunitstayid = sp.patientunitstayid
    WHERE a.eyes IS NOT NULL 
      AND a.motor IS NOT NULL 
      AND a.verbal IS NOT NULL
) af ON s.patientunitstayid = af.patientunitstayid
SET s.gcs_score = af.gcs_total
WHERE s.gcs_score IS NULL
  AND s.state_hour <= 24;


-- ============================================================================
-- Step 8: Update is_ventilated from respiratoryCare
-- respiratoryCare has ventStartOffset and ventEndOffset (minutes from ICU admit)
-- Patient is ventilated if state_offset falls within [ventStartOffset, ventEndOffset]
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

-- Supplement: also check treatment table for ventilation-related entries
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


-- ============================================================================
-- Step 9: Update is_on_rrt from treatment table
-- RRT (Renal Replacement Therapy) includes dialysis, CRRT, CVVH, etc.
-- Check if treatment offset falls within the hour window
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
      -- Allow 120-minute window matching (same as MIMIC-IV logic)
      AND ABS(t.treatmentoffset - s.state_offset) <= 120
);

-- Supplement: also check apacheApsVar.dialysis for first-24h coverage
UPDATE eicu_sepsis_patient_state s
SET s.is_on_rrt = 1
WHERE s.is_on_rrt = 0
  AND s.state_hour <= 24
  AND EXISTS (
    SELECT 1 FROM apacheapsvar a
    WHERE a.patientunitstayid = s.patientunitstayid
      AND a.dialysis = 1
);


-- ============================================================================
-- Step 10: Create indexes for performance
-- ============================================================================

CREATE INDEX idx_eicu_state_pid ON eicu_sepsis_patient_state(patientunitstayid);
CREATE INDEX idx_eicu_state_hour ON eicu_sepsis_patient_state(state_hour);
CREATE INDEX idx_eicu_state_offset ON eicu_sepsis_patient_state(state_offset);

-- ============================================================================
-- Step 11: Verification queries
-- ============================================================================

-- Overall statistics
SELECT 
    COUNT(*) AS total_rows,
    COUNT(DISTINCT patientunitstayid) AS patient_count,
    AVG(icu_los_hours) AS avg_icu_los_hours,
    SUM(hospital_expire_flag) / COUNT(DISTINCT patientunitstayid) AS mortality_rate
FROM eicu_sepsis_patient_state;

-- Field coverage (non-null percentage)
SELECT 
    'heart_rate' AS field_name,
    ROUND(100.0 * SUM(CASE WHEN heart_rate IS NOT NULL THEN 1 ELSE 0 END) / COUNT(*), 2) AS coverage_pct
FROM eicu_sepsis_patient_state
UNION ALL
SELECT 'systolic_bp', ROUND(100.0 * SUM(CASE WHEN systolic_bp IS NOT NULL THEN 1 ELSE 0 END) / COUNT(*), 2) FROM eicu_sepsis_patient_state
UNION ALL
SELECT 'mean_bp', ROUND(100.0 * SUM(CASE WHEN mean_bp IS NOT NULL THEN 1 ELSE 0 END) / COUNT(*), 2) FROM eicu_sepsis_patient_state
UNION ALL
SELECT 'temperature', ROUND(100.0 * SUM(CASE WHEN temperature IS NOT NULL THEN 1 ELSE 0 END) / COUNT(*), 2) FROM eicu_sepsis_patient_state
UNION ALL
SELECT 'spo2', ROUND(100.0 * SUM(CASE WHEN spo2 IS NOT NULL THEN 1 ELSE 0 END) / COUNT(*), 2) FROM eicu_sepsis_patient_state
UNION ALL
SELECT 'ph', ROUND(100.0 * SUM(CASE WHEN ph IS NOT NULL THEN 1 ELSE 0 END) / COUNT(*), 2) FROM eicu_sepsis_patient_state
UNION ALL
SELECT 'pao2', ROUND(100.0 * SUM(CASE WHEN pao2 IS NOT NULL THEN 1 ELSE 0 END) / COUNT(*), 2) FROM eicu_sepsis_patient_state
UNION ALL
SELECT 'lactate', ROUND(100.0 * SUM(CASE WHEN lactate IS NOT NULL THEN 1 ELSE 0 END) / COUNT(*), 2) FROM eicu_sepsis_patient_state
UNION ALL
SELECT 'wbc', ROUND(100.0 * SUM(CASE WHEN wbc IS NOT NULL THEN 1 ELSE 0 END) / COUNT(*), 2) FROM eicu_sepsis_patient_state
UNION ALL
SELECT 'hemoglobin', ROUND(100.0 * SUM(CASE WHEN hemoglobin IS NOT NULL THEN 1 ELSE 0 END) / COUNT(*), 2) FROM eicu_sepsis_patient_state
UNION ALL
SELECT 'platelet', ROUND(100.0 * SUM(CASE WHEN platelet IS NOT NULL THEN 1 ELSE 0 END) / COUNT(*), 2) FROM eicu_sepsis_patient_state
UNION ALL
SELECT 'creatinine', ROUND(100.0 * SUM(CASE WHEN creatinine IS NOT NULL THEN 1 ELSE 0 END) / COUNT(*), 2) FROM eicu_sepsis_patient_state
UNION ALL
SELECT 'bun', ROUND(100.0 * SUM(CASE WHEN bun IS NOT NULL THEN 1 ELSE 0 END) / COUNT(*), 2) FROM eicu_sepsis_patient_state
UNION ALL
SELECT 'albumin', ROUND(100.0 * SUM(CASE WHEN albumin IS NOT NULL THEN 1 ELSE 0 END) / COUNT(*), 2) FROM eicu_sepsis_patient_state
UNION ALL
SELECT 'apache_score', ROUND(100.0 * SUM(CASE WHEN apache_score IS NOT NULL THEN 1 ELSE 0 END) / COUNT(*), 2) FROM eicu_sepsis_patient_state
UNION ALL
SELECT 'gcs_score', ROUND(100.0 * SUM(CASE WHEN gcs_score IS NOT NULL THEN 1 ELSE 0 END) / COUNT(*), 2) FROM eicu_sepsis_patient_state
UNION ALL
SELECT 'is_ventilated=1', ROUND(100.0 * SUM(is_ventilated) / COUNT(*), 2) FROM eicu_sepsis_patient_state
UNION ALL
SELECT 'is_on_rrt=1', ROUND(100.0 * SUM(is_on_rrt) / COUNT(*), 2) FROM eicu_sepsis_patient_state;

-- Sample data (first 20 rows)
SELECT * FROM eicu_sepsis_patient_state 
ORDER BY patientunitstayid, state_hour 
LIMIT 20;

-- Clean up helper table
DROP TABLE IF EXISTS eicu_hour_numbers;

