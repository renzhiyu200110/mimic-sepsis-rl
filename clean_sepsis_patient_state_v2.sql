-- ============================================================================
-- 脓毒症患者状态表数据清洗脚本 (版本2 - 简化众数计算)
-- 功能：
--   1. 修复年龄负数问题
--   2. 使用前向填补、后向填补、众数填补处理缺失值
-- ============================================================================

-- 第一步：修复年龄负数问题
UPDATE dbo.mimic_sepsis_patient_state
SET age = NULL
WHERE age < 0 OR age > 120;

PRINT '第一步完成：修复年龄负数';

-- 第二步：前向填补 - 使用同一患者前面的值
UPDATE dbo.mimic_sepsis_patient_state
SET 
    age = ISNULL(age, (SELECT TOP 1 age FROM dbo.mimic_sepsis_patient_state t2 WHERE t2.subject_id = dbo.mimic_sepsis_patient_state.subject_id AND t2.stay_id = dbo.mimic_sepsis_patient_state.stay_id AND t2.state_hour < dbo.mimic_sepsis_patient_state.state_hour AND t2.age IS NOT NULL ORDER BY t2.state_hour DESC)),
    gender = ISNULL(gender, (SELECT TOP 1 gender FROM dbo.mimic_sepsis_patient_state t2 WHERE t2.subject_id = dbo.mimic_sepsis_patient_state.subject_id AND t2.stay_id = dbo.mimic_sepsis_patient_state.stay_id AND t2.state_hour < dbo.mimic_sepsis_patient_state.state_hour AND t2.gender IS NOT NULL ORDER BY t2.state_hour DESC)),
    heart_rate = ISNULL(heart_rate, (SELECT TOP 1 heart_rate FROM dbo.mimic_sepsis_patient_state t2 WHERE t2.subject_id = dbo.mimic_sepsis_patient_state.subject_id AND t2.stay_id = dbo.mimic_sepsis_patient_state.stay_id AND t2.state_hour < dbo.mimic_sepsis_patient_state.state_hour AND t2.heart_rate IS NOT NULL ORDER BY t2.state_hour DESC)),
    systolic_bp = ISNULL(systolic_bp, (SELECT TOP 1 systolic_bp FROM dbo.mimic_sepsis_patient_state t2 WHERE t2.subject_id = dbo.mimic_sepsis_patient_state.subject_id AND t2.stay_id = dbo.mimic_sepsis_patient_state.stay_id AND t2.state_hour < dbo.mimic_sepsis_patient_state.state_hour AND t2.systolic_bp IS NOT NULL ORDER BY t2.state_hour DESC)),
    diastolic_bp = ISNULL(diastolic_bp, (SELECT TOP 1 diastolic_bp FROM dbo.mimic_sepsis_patient_state t2 WHERE t2.subject_id = dbo.mimic_sepsis_patient_state.subject_id AND t2.stay_id = dbo.mimic_sepsis_patient_state.stay_id AND t2.state_hour < dbo.mimic_sepsis_patient_state.state_hour AND t2.diastolic_bp IS NOT NULL ORDER BY t2.state_hour DESC)),
    mean_bp = ISNULL(mean_bp, (SELECT TOP 1 mean_bp FROM dbo.mimic_sepsis_patient_state t2 WHERE t2.subject_id = dbo.mimic_sepsis_patient_state.subject_id AND t2.stay_id = dbo.mimic_sepsis_patient_state.stay_id AND t2.state_hour < dbo.mimic_sepsis_patient_state.state_hour AND t2.mean_bp IS NOT NULL ORDER BY t2.state_hour DESC)),
    respiratory_rate = ISNULL(respiratory_rate, (SELECT TOP 1 respiratory_rate FROM dbo.mimic_sepsis_patient_state t2 WHERE t2.subject_id = dbo.mimic_sepsis_patient_state.subject_id AND t2.stay_id = dbo.mimic_sepsis_patient_state.stay_id AND t2.state_hour < dbo.mimic_sepsis_patient_state.state_hour AND t2.respiratory_rate IS NOT NULL ORDER BY t2.state_hour DESC)),
    temperature = ISNULL(temperature, (SELECT TOP 1 temperature FROM dbo.mimic_sepsis_patient_state t2 WHERE t2.subject_id = dbo.mimic_sepsis_patient_state.subject_id AND t2.stay_id = dbo.mimic_sepsis_patient_state.stay_id AND t2.state_hour < dbo.mimic_sepsis_patient_state.state_hour AND t2.temperature IS NOT NULL ORDER BY t2.state_hour DESC)),
    spo2 = ISNULL(spo2, (SELECT TOP 1 spo2 FROM dbo.mimic_sepsis_patient_state t2 WHERE t2.subject_id = dbo.mimic_sepsis_patient_state.subject_id AND t2.stay_id = dbo.mimic_sepsis_patient_state.stay_id AND t2.state_hour < dbo.mimic_sepsis_patient_state.state_hour AND t2.spo2 IS NOT NULL ORDER BY t2.state_hour DESC)),
    ph = ISNULL(ph, (SELECT TOP 1 ph FROM dbo.mimic_sepsis_patient_state t2 WHERE t2.subject_id = dbo.mimic_sepsis_patient_state.subject_id AND t2.stay_id = dbo.mimic_sepsis_patient_state.stay_id AND t2.state_hour < dbo.mimic_sepsis_patient_state.state_hour AND t2.ph IS NOT NULL ORDER BY t2.state_hour DESC)),
    pao2 = ISNULL(pao2, (SELECT TOP 1 pao2 FROM dbo.mimic_sepsis_patient_state t2 WHERE t2.subject_id = dbo.mimic_sepsis_patient_state.subject_id AND t2.stay_id = dbo.mimic_sepsis_patient_state.stay_id AND t2.state_hour < dbo.mimic_sepsis_patient_state.state_hour AND t2.pao2 IS NOT NULL ORDER BY t2.state_hour DESC)),
    paco2 = ISNULL(paco2, (SELECT TOP 1 paco2 FROM dbo.mimic_sepsis_patient_state t2 WHERE t2.subject_id = dbo.mimic_sepsis_patient_state.subject_id AND t2.stay_id = dbo.mimic_sepsis_patient_state.stay_id AND t2.state_hour < dbo.mimic_sepsis_patient_state.state_hour AND t2.paco2 IS NOT NULL ORDER BY t2.state_hour DESC)),
    fio2 = ISNULL(fio2, (SELECT TOP 1 fio2 FROM dbo.mimic_sepsis_patient_state t2 WHERE t2.subject_id = dbo.mimic_sepsis_patient_state.subject_id AND t2.stay_id = dbo.mimic_sepsis_patient_state.stay_id AND t2.state_hour < dbo.mimic_sepsis_patient_state.state_hour AND t2.fio2 IS NOT NULL ORDER BY t2.state_hour DESC)),
    wbc = ISNULL(wbc, (SELECT TOP 1 wbc FROM dbo.mimic_sepsis_patient_state t2 WHERE t2.subject_id = dbo.mimic_sepsis_patient_state.subject_id AND t2.stay_id = dbo.mimic_sepsis_patient_state.stay_id AND t2.state_hour < dbo.mimic_sepsis_patient_state.state_hour AND t2.wbc IS NOT NULL ORDER BY t2.state_hour DESC)),
    hemoglobin = ISNULL(hemoglobin, (SELECT TOP 1 hemoglobin FROM dbo.mimic_sepsis_patient_state t2 WHERE t2.subject_id = dbo.mimic_sepsis_patient_state.subject_id AND t2.stay_id = dbo.mimic_sepsis_patient_state.stay_id AND t2.state_hour < dbo.mimic_sepsis_patient_state.state_hour AND t2.hemoglobin IS NOT NULL ORDER BY t2.state_hour DESC)),
    platelet = ISNULL(platelet, (SELECT TOP 1 platelet FROM dbo.mimic_sepsis_patient_state t2 WHERE t2.subject_id = dbo.mimic_sepsis_patient_state.subject_id AND t2.stay_id = dbo.mimic_sepsis_patient_state.stay_id AND t2.state_hour < dbo.mimic_sepsis_patient_state.state_hour AND t2.platelet IS NOT NULL ORDER BY t2.state_hour DESC)),
    sodium = ISNULL(sodium, (SELECT TOP 1 sodium FROM dbo.mimic_sepsis_patient_state t2 WHERE t2.subject_id = dbo.mimic_sepsis_patient_state.subject_id AND t2.stay_id = dbo.mimic_sepsis_patient_state.stay_id AND t2.state_hour < dbo.mimic_sepsis_patient_state.state_hour AND t2.sodium IS NOT NULL ORDER BY t2.state_hour DESC)),
    potassium = ISNULL(potassium, (SELECT TOP 1 potassium FROM dbo.mimic_sepsis_patient_state t2 WHERE t2.subject_id = dbo.mimic_sepsis_patient_state.subject_id AND t2.stay_id = dbo.mimic_sepsis_patient_state.stay_id AND t2.state_hour < dbo.mimic_sepsis_patient_state.state_hour AND t2.potassium IS NOT NULL ORDER BY t2.state_hour DESC)),
    chloride = ISNULL(chloride, (SELECT TOP 1 chloride FROM dbo.mimic_sepsis_patient_state t2 WHERE t2.subject_id = dbo.mimic_sepsis_patient_state.subject_id AND t2.stay_id = dbo.mimic_sepsis_patient_state.stay_id AND t2.state_hour < dbo.mimic_sepsis_patient_state.state_hour AND t2.chloride IS NOT NULL ORDER BY t2.state_hour DESC)),
    bicarbonate = ISNULL(bicarbonate, (SELECT TOP 1 bicarbonate FROM dbo.mimic_sepsis_patient_state t2 WHERE t2.subject_id = dbo.mimic_sepsis_patient_state.subject_id AND t2.stay_id = dbo.mimic_sepsis_patient_state.stay_id AND t2.state_hour < dbo.mimic_sepsis_patient_state.state_hour AND t2.bicarbonate IS NOT NULL ORDER BY t2.state_hour DESC)),
    creatinine = ISNULL(creatinine, (SELECT TOP 1 creatinine FROM dbo.mimic_sepsis_patient_state t2 WHERE t2.subject_id = dbo.mimic_sepsis_patient_state.subject_id AND t2.stay_id = dbo.mimic_sepsis_patient_state.stay_id AND t2.state_hour < dbo.mimic_sepsis_patient_state.state_hour AND t2.creatinine IS NOT NULL ORDER BY t2.state_hour DESC)),
    bun = ISNULL(bun, (SELECT TOP 1 bun FROM dbo.mimic_sepsis_patient_state t2 WHERE t2.subject_id = dbo.mimic_sepsis_patient_state.subject_id AND t2.stay_id = dbo.mimic_sepsis_patient_state.stay_id AND t2.state_hour < dbo.mimic_sepsis_patient_state.state_hour AND t2.bun IS NOT NULL ORDER BY t2.state_hour DESC)),
    albumin = ISNULL(albumin, (SELECT TOP 1 albumin FROM dbo.mimic_sepsis_patient_state t2 WHERE t2.subject_id = dbo.mimic_sepsis_patient_state.subject_id AND t2.stay_id = dbo.mimic_sepsis_patient_state.stay_id AND t2.state_hour < dbo.mimic_sepsis_patient_state.state_hour AND t2.albumin IS NOT NULL ORDER BY t2.state_hour DESC)),
    lactate = ISNULL(lactate, (SELECT TOP 1 lactate FROM dbo.mimic_sepsis_patient_state t2 WHERE t2.subject_id = dbo.mimic_sepsis_patient_state.subject_id AND t2.stay_id = dbo.mimic_sepsis_patient_state.stay_id AND t2.state_hour < dbo.mimic_sepsis_patient_state.state_hour AND t2.lactate IS NOT NULL ORDER BY t2.state_hour DESC)),
    apache_score = ISNULL(apache_score, (SELECT TOP 1 apache_score FROM dbo.mimic_sepsis_patient_state t2 WHERE t2.subject_id = dbo.mimic_sepsis_patient_state.subject_id AND t2.stay_id = dbo.mimic_sepsis_patient_state.stay_id AND t2.state_hour < dbo.mimic_sepsis_patient_state.state_hour AND t2.apache_score IS NOT NULL ORDER BY t2.state_hour DESC)),
    gcs_score = ISNULL(gcs_score, (SELECT TOP 1 gcs_score FROM dbo.mimic_sepsis_patient_state t2 WHERE t2.subject_id = dbo.mimic_sepsis_patient_state.subject_id AND t2.stay_id = dbo.mimic_sepsis_patient_state.stay_id AND t2.state_hour < dbo.mimic_sepsis_patient_state.state_hour AND t2.gcs_score IS NOT NULL ORDER BY t2.state_hour DESC)),
    sofa_score = ISNULL(sofa_score, (SELECT TOP 1 sofa_score FROM dbo.mimic_sepsis_patient_state t2 WHERE t2.subject_id = dbo.mimic_sepsis_patient_state.subject_id AND t2.stay_id = dbo.mimic_sepsis_patient_state.stay_id AND t2.state_hour < dbo.mimic_sepsis_patient_state.state_hour AND t2.sofa_score IS NOT NULL ORDER BY t2.state_hour DESC));

PRINT '第二步完成：前向填补';

-- 第三步：后向填补 - 如果前向填补后仍有缺失，使用后面的值
UPDATE dbo.mimic_sepsis_patient_state
SET 
    age = ISNULL(age, (SELECT TOP 1 age FROM dbo.mimic_sepsis_patient_state t2 WHERE t2.subject_id = dbo.mimic_sepsis_patient_state.subject_id AND t2.stay_id = dbo.mimic_sepsis_patient_state.stay_id AND t2.state_hour > dbo.mimic_sepsis_patient_state.state_hour AND t2.age IS NOT NULL ORDER BY t2.state_hour ASC)),
    gender = ISNULL(gender, (SELECT TOP 1 gender FROM dbo.mimic_sepsis_patient_state t2 WHERE t2.subject_id = dbo.mimic_sepsis_patient_state.subject_id AND t2.stay_id = dbo.mimic_sepsis_patient_state.stay_id AND t2.state_hour > dbo.mimic_sepsis_patient_state.state_hour AND t2.gender IS NOT NULL ORDER BY t2.state_hour ASC)),
    heart_rate = ISNULL(heart_rate, (SELECT TOP 1 heart_rate FROM dbo.mimic_sepsis_patient_state t2 WHERE t2.subject_id = dbo.mimic_sepsis_patient_state.subject_id AND t2.stay_id = dbo.mimic_sepsis_patient_state.stay_id AND t2.state_hour > dbo.mimic_sepsis_patient_state.state_hour AND t2.heart_rate IS NOT NULL ORDER BY t2.state_hour ASC)),
    systolic_bp = ISNULL(systolic_bp, (SELECT TOP 1 systolic_bp FROM dbo.mimic_sepsis_patient_state t2 WHERE t2.subject_id = dbo.mimic_sepsis_patient_state.subject_id AND t2.stay_id = dbo.mimic_sepsis_patient_state.stay_id AND t2.state_hour > dbo.mimic_sepsis_patient_state.state_hour AND t2.systolic_bp IS NOT NULL ORDER BY t2.state_hour ASC)),
    diastolic_bp = ISNULL(diastolic_bp, (SELECT TOP 1 diastolic_bp FROM dbo.mimic_sepsis_patient_state t2 WHERE t2.subject_id = dbo.mimic_sepsis_patient_state.subject_id AND t2.stay_id = dbo.mimic_sepsis_patient_state.stay_id AND t2.state_hour > dbo.mimic_sepsis_patient_state.state_hour AND t2.diastolic_bp IS NOT NULL ORDER BY t2.state_hour ASC)),
    mean_bp = ISNULL(mean_bp, (SELECT TOP 1 mean_bp FROM dbo.mimic_sepsis_patient_state t2 WHERE t2.subject_id = dbo.mimic_sepsis_patient_state.subject_id AND t2.stay_id = dbo.mimic_sepsis_patient_state.stay_id AND t2.state_hour > dbo.mimic_sepsis_patient_state.state_hour AND t2.mean_bp IS NOT NULL ORDER BY t2.state_hour ASC)),
    respiratory_rate = ISNULL(respiratory_rate, (SELECT TOP 1 respiratory_rate FROM dbo.mimic_sepsis_patient_state t2 WHERE t2.subject_id = dbo.mimic_sepsis_patient_state.subject_id AND t2.stay_id = dbo.mimic_sepsis_patient_state.stay_id AND t2.state_hour > dbo.mimic_sepsis_patient_state.state_hour AND t2.respiratory_rate IS NOT NULL ORDER BY t2.state_hour ASC)),
    temperature = ISNULL(temperature, (SELECT TOP 1 temperature FROM dbo.mimic_sepsis_patient_state t2 WHERE t2.subject_id = dbo.mimic_sepsis_patient_state.subject_id AND t2.stay_id = dbo.mimic_sepsis_patient_state.stay_id AND t2.state_hour > dbo.mimic_sepsis_patient_state.state_hour AND t2.temperature IS NOT NULL ORDER BY t2.state_hour ASC)),
    spo2 = ISNULL(spo2, (SELECT TOP 1 spo2 FROM dbo.mimic_sepsis_patient_state t2 WHERE t2.subject_id = dbo.mimic_sepsis_patient_state.subject_id AND t2.stay_id = dbo.mimic_sepsis_patient_state.stay_id AND t2.state_hour > dbo.mimic_sepsis_patient_state.state_hour AND t2.spo2 IS NOT NULL ORDER BY t2.state_hour ASC)),
    ph = ISNULL(ph, (SELECT TOP 1 ph FROM dbo.mimic_sepsis_patient_state t2 WHERE t2.subject_id = dbo.mimic_sepsis_patient_state.subject_id AND t2.stay_id = dbo.mimic_sepsis_patient_state.stay_id AND t2.state_hour > dbo.mimic_sepsis_patient_state.state_hour AND t2.ph IS NOT NULL ORDER BY t2.state_hour ASC)),
    pao2 = ISNULL(pao2, (SELECT TOP 1 pao2 FROM dbo.mimic_sepsis_patient_state t2 WHERE t2.subject_id = dbo.mimic_sepsis_patient_state.subject_id AND t2.stay_id = dbo.mimic_sepsis_patient_state.stay_id AND t2.state_hour > dbo.mimic_sepsis_patient_state.state_hour AND t2.pao2 IS NOT NULL ORDER BY t2.state_hour ASC)),
    paco2 = ISNULL(paco2, (SELECT TOP 1 paco2 FROM dbo.mimic_sepsis_patient_state t2 WHERE t2.subject_id = dbo.mimic_sepsis_patient_state.subject_id AND t2.stay_id = dbo.mimic_sepsis_patient_state.stay_id AND t2.state_hour > dbo.mimic_sepsis_patient_state.state_hour AND t2.paco2 IS NOT NULL ORDER BY t2.state_hour ASC)),
    fio2 = ISNULL(fio2, (SELECT TOP 1 fio2 FROM dbo.mimic_sepsis_patient_state t2 WHERE t2.subject_id = dbo.mimic_sepsis_patient_state.subject_id AND t2.stay_id = dbo.mimic_sepsis_patient_state.stay_id AND t2.state_hour > dbo.mimic_sepsis_patient_state.state_hour AND t2.fio2 IS NOT NULL ORDER BY t2.state_hour ASC)),
    wbc = ISNULL(wbc, (SELECT TOP 1 wbc FROM dbo.mimic_sepsis_patient_state t2 WHERE t2.subject_id = dbo.mimic_sepsis_patient_state.subject_id AND t2.stay_id = dbo.mimic_sepsis_patient_state.stay_id AND t2.state_hour > dbo.mimic_sepsis_patient_state.state_hour AND t2.wbc IS NOT NULL ORDER BY t2.state_hour ASC)),
    hemoglobin = ISNULL(hemoglobin, (SELECT TOP 1 hemoglobin FROM dbo.mimic_sepsis_patient_state t2 WHERE t2.subject_id = dbo.mimic_sepsis_patient_state.subject_id AND t2.stay_id = dbo.mimic_sepsis_patient_state.stay_id AND t2.state_hour > dbo.mimic_sepsis_patient_state.state_hour AND t2.hemoglobin IS NOT NULL ORDER BY t2.state_hour ASC)),
    platelet = ISNULL(platelet, (SELECT TOP 1 platelet FROM dbo.mimic_sepsis_patient_state t2 WHERE t2.subject_id = dbo.mimic_sepsis_patient_state.subject_id AND t2.stay_id = dbo.mimic_sepsis_patient_state.stay_id AND t2.state_hour > dbo.mimic_sepsis_patient_state.state_hour AND t2.platelet IS NOT NULL ORDER BY t2.state_hour ASC)),
    sodium = ISNULL(sodium, (SELECT TOP 1 sodium FROM dbo.mimic_sepsis_patient_state t2 WHERE t2.subject_id = dbo.mimic_sepsis_patient_state.subject_id AND t2.stay_id = dbo.mimic_sepsis_patient_state.stay_id AND t2.state_hour > dbo.mimic_sepsis_patient_state.state_hour AND t2.sodium IS NOT NULL ORDER BY t2.state_hour ASC)),
    potassium = ISNULL(potassium, (SELECT TOP 1 potassium FROM dbo.mimic_sepsis_patient_state t2 WHERE t2.subject_id = dbo.mimic_sepsis_patient_state.subject_id AND t2.stay_id = dbo.mimic_sepsis_patient_state.stay_id AND t2.state_hour > dbo.mimic_sepsis_patient_state.state_hour AND t2.potassium IS NOT NULL ORDER BY t2.state_hour ASC)),
    chloride = ISNULL(chloride, (SELECT TOP 1 chloride FROM dbo.mimic_sepsis_patient_state t2 WHERE t2.subject_id = dbo.mimic_sepsis_patient_state.subject_id AND t2.stay_id = dbo.mimic_sepsis_patient_state.stay_id AND t2.state_hour > dbo.mimic_sepsis_patient_state.state_hour AND t2.chloride IS NOT NULL ORDER BY t2.state_hour ASC)),
    bicarbonate = ISNULL(bicarbonate, (SELECT TOP 1 bicarbonate FROM dbo.mimic_sepsis_patient_state t2 WHERE t2.subject_id = dbo.mimic_sepsis_patient_state.subject_id AND t2.stay_id = dbo.mimic_sepsis_patient_state.stay_id AND t2.state_hour > dbo.mimic_sepsis_patient_state.state_hour AND t2.bicarbonate IS NOT NULL ORDER BY t2.state_hour ASC)),
    creatinine = ISNULL(creatinine, (SELECT TOP 1 creatinine FROM dbo.mimic_sepsis_patient_state t2 WHERE t2.subject_id = dbo.mimic_sepsis_patient_state.subject_id AND t2.stay_id = dbo.mimic_sepsis_patient_state.stay_id AND t2.state_hour > dbo.mimic_sepsis_patient_state.state_hour AND t2.creatinine IS NOT NULL ORDER BY t2.state_hour ASC)),
    bun = ISNULL(bun, (SELECT TOP 1 bun FROM dbo.mimic_sepsis_patient_state t2 WHERE t2.subject_id = dbo.mimic_sepsis_patient_state.subject_id AND t2.stay_id = dbo.mimic_sepsis_patient_state.stay_id AND t2.state_hour > dbo.mimic_sepsis_patient_state.state_hour AND t2.bun IS NOT NULL ORDER BY t2.state_hour ASC)),
    albumin = ISNULL(albumin, (SELECT TOP 1 albumin FROM dbo.mimic_sepsis_patient_state t2 WHERE t2.subject_id = dbo.mimic_sepsis_patient_state.subject_id AND t2.stay_id = dbo.mimic_sepsis_patient_state.stay_id AND t2.state_hour > dbo.mimic_sepsis_patient_state.state_hour AND t2.albumin IS NOT NULL ORDER BY t2.state_hour ASC)),
    lactate = ISNULL(lactate, (SELECT TOP 1 lactate FROM dbo.mimic_sepsis_patient_state t2 WHERE t2.subject_id = dbo.mimic_sepsis_patient_state.subject_id AND t2.stay_id = dbo.mimic_sepsis_patient_state.stay_id AND t2.state_hour > dbo.mimic_sepsis_patient_state.state_hour AND t2.lactate IS NOT NULL ORDER BY t2.state_hour ASC)),
    apache_score = ISNULL(apache_score, (SELECT TOP 1 apache_score FROM dbo.mimic_sepsis_patient_state t2 WHERE t2.subject_id = dbo.mimic_sepsis_patient_state.subject_id AND t2.stay_id = dbo.mimic_sepsis_patient_state.stay_id AND t2.state_hour > dbo.mimic_sepsis_patient_state.state_hour AND t2.apache_score IS NOT NULL ORDER BY t2.state_hour ASC)),
    gcs_score = ISNULL(gcs_score, (SELECT TOP 1 gcs_score FROM dbo.mimic_sepsis_patient_state t2 WHERE t2.subject_id = dbo.mimic_sepsis_patient_state.subject_id AND t2.stay_id = dbo.mimic_sepsis_patient_state.stay_id AND t2.state_hour > dbo.mimic_sepsis_patient_state.state_hour AND t2.gcs_score IS NOT NULL ORDER BY t2.state_hour ASC)),
    sofa_score = ISNULL(sofa_score, (SELECT TOP 1 sofa_score FROM dbo.mimic_sepsis_patient_state t2 WHERE t2.subject_id = dbo.mimic_sepsis_patient_state.subject_id AND t2.stay_id = dbo.mimic_sepsis_patient_state.stay_id AND t2.state_hour > dbo.mimic_sepsis_patient_state.state_hour AND t2.sofa_score IS NOT NULL ORDER BY t2.state_hour ASC));

PRINT '第三步完成：后向填补';

-- 第四步：众数填补 - 使用简单的中位数替代众数（更稳定）
UPDATE dbo.mimic_sepsis_patient_state
SET 
    age = ISNULL(age, (SELECT PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY age) OVER () FROM dbo.mimic_sepsis_patient_state WHERE age IS NOT NULL)),
    heart_rate = ISNULL(heart_rate, (SELECT PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY heart_rate) OVER () FROM dbo.mimic_sepsis_patient_state WHERE heart_rate IS NOT NULL)),
    systolic_bp = ISNULL(systolic_bp, (SELECT PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY systolic_bp) OVER () FROM dbo.mimic_sepsis_patient_state WHERE systolic_bp IS NOT NULL)),
    diastolic_bp = ISNULL(diastolic_bp, (SELECT PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY diastolic_bp) OVER () FROM dbo.mimic_sepsis_patient_state WHERE diastolic_bp IS NOT NULL)),
    mean_bp = ISNULL(mean_bp, (SELECT PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY mean_bp) OVER () FROM dbo.mimic_sepsis_patient_state WHERE mean_bp IS NOT NULL)),
    respiratory_rate = ISNULL(respiratory_rate, (SELECT PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY respiratory_rate) OVER () FROM dbo.mimic_sepsis_patient_state WHERE respiratory_rate IS NOT NULL)),
    temperature = ISNULL(temperature, (SELECT PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY temperature) OVER () FROM dbo.mimic_sepsis_patient_state WHERE temperature IS NOT NULL)),
    spo2 = ISNULL(spo2, (SELECT PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY spo2) OVER () FROM dbo.mimic_sepsis_patient_state WHERE spo2 IS NOT NULL)),
    ph = ISNULL(ph, (SELECT PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY ph) OVER () FROM dbo.mimic_sepsis_patient_state WHERE ph IS NOT NULL)),
    pao2 = ISNULL(pao2, (SELECT PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY pao2) OVER () FROM dbo.mimic_sepsis_patient_state WHERE pao2 IS NOT NULL)),
    paco2 = ISNULL(paco2, (SELECT PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY paco2) OVER () FROM dbo.mimic_sepsis_patient_state WHERE paco2 IS NOT NULL)),
    fio2 = ISNULL(fio2, (SELECT PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY fio2) OVER () FROM dbo.mimic_sepsis_patient_state WHERE fio2 IS NOT NULL)),
    wbc = ISNULL(wbc, (SELECT PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY wbc) OVER () FROM dbo.mimic_sepsis_patient_state WHERE wbc IS NOT NULL)),
    hemoglobin = ISNULL(hemoglobin, (SELECT PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY hemoglobin) OVER () FROM dbo.mimic_sepsis_patient_state WHERE hemoglobin IS NOT NULL)),
    platelet = ISNULL(platelet, (SELECT PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY platelet) OVER () FROM dbo.mimic_sepsis_patient_state WHERE platelet IS NOT NULL)),
    sodium = ISNULL(sodium, (SELECT PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY sodium) OVER () FROM dbo.mimic_sepsis_patient_state WHERE sodium IS NOT NULL)),
    potassium = ISNULL(potassium, (SELECT PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY potassium) OVER () FROM dbo.mimic_sepsis_patient_state WHERE potassium IS NOT NULL)),
    chloride = ISNULL(chloride, (SELECT PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY chloride) OVER () FROM dbo.mimic_sepsis_patient_state WHERE chloride IS NOT NULL)),
    bicarbonate = ISNULL(bicarbonate, (SELECT PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY bicarbonate) OVER () FROM dbo.mimic_sepsis_patient_state WHERE bicarbonate IS NOT NULL)),
    creatinine = ISNULL(creatinine, (SELECT PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY creatinine) OVER () FROM dbo.mimic_sepsis_patient_state WHERE creatinine IS NOT NULL)),
    bun = ISNULL(bun, (SELECT PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY bun) OVER () FROM dbo.mimic_sepsis_patient_state WHERE bun IS NOT NULL)),
    albumin = ISNULL(albumin, (SELECT PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY albumin) OVER () FROM dbo.mimic_sepsis_patient_state WHERE albumin IS NOT NULL)),
    lactate = ISNULL(lactate, (SELECT PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY lactate) OVER () FROM dbo.mimic_sepsis_patient_state WHERE lactate IS NOT NULL)),
    apache_score = ISNULL(apache_score, (SELECT PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY apache_score) OVER () FROM dbo.mimic_sepsis_patient_state WHERE apache_score IS NOT NULL)),
    gcs_score = ISNULL(gcs_score, (SELECT PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY gcs_score) OVER () FROM dbo.mimic_sepsis_patient_state WHERE gcs_score IS NOT NULL)),
    sofa_score = ISNULL(sofa_score, (SELECT PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY sofa_score) OVER () FROM dbo.mimic_sepsis_patient_state WHERE sofa_score IS NOT NULL));

PRINT '第四步完成：中位数填补';

-- 第五步：验证数据质量
PRINT '========== 数据清洗后质量验证 ==========';
SELECT 
    '总记录数' AS metric,
    COUNT(*) AS value
FROM dbo.mimic_sepsis_patient_state
UNION ALL
SELECT 
    '缺失值总数',
    SUM(CASE WHEN age IS NULL THEN 1 ELSE 0 END +
        CASE WHEN gender IS NULL THEN 1 ELSE 0 END +
        CASE WHEN heart_rate IS NULL THEN 1 ELSE 0 END +
        CASE WHEN systolic_bp IS NULL THEN 1 ELSE 0 END +
        CASE WHEN diastolic_bp IS NULL THEN 1 ELSE 0 END +
        CASE WHEN mean_bp IS NULL THEN 1 ELSE 0 END +
        CASE WHEN respiratory_rate IS NULL THEN 1 ELSE 0 END +
        CASE WHEN temperature IS NULL THEN 1 ELSE 0 END +
        CASE WHEN spo2 IS NULL THEN 1 ELSE 0 END +
        CASE WHEN ph IS NULL THEN 1 ELSE 0 END +
        CASE WHEN pao2 IS NULL THEN 1 ELSE 0 END +
        CASE WHEN paco2 IS NULL THEN 1 ELSE 0 END +
        CASE WHEN fio2 IS NULL THEN 1 ELSE 0 END +
        CASE WHEN wbc IS NULL THEN 1 ELSE 0 END +
        CASE WHEN hemoglobin IS NULL THEN 1 ELSE 0 END +
        CASE WHEN platelet IS NULL THEN 1 ELSE 0 END +
        CASE WHEN sodium IS NULL THEN 1 ELSE 0 END +
        CASE WHEN potassium IS NULL THEN 1 ELSE 0 END +
        CASE WHEN chloride IS NULL THEN 1 ELSE 0 END +
        CASE WHEN bicarbonate IS NULL THEN 1 ELSE 0 END +
        CASE WHEN creatinine IS NULL THEN 1 ELSE 0 END +
        CASE WHEN bun IS NULL THEN 1 ELSE 0 END +
        CASE WHEN albumin IS NULL THEN 1 ELSE 0 END +
        CASE WHEN lactate IS NULL THEN 1 ELSE 0 END +
        CASE WHEN apache_score IS NULL THEN 1 ELSE 0 END +
        CASE WHEN gcs_score IS NULL THEN 1 ELSE 0 END +
        CASE WHEN sofa_score IS NULL THEN 1 ELSE 0 END)
FROM dbo.mimic_sepsis_patient_state
UNION ALL
SELECT 
    '年龄范围',
    CAST(MIN(age) AS INT) * 1000 + CAST(MAX(age) AS INT)
FROM dbo.mimic_sepsis_patient_state
UNION ALL
SELECT 
    '脓毒症患者数',
    COUNT(DISTINCT subject_id)
FROM dbo.mimic_sepsis_patient_state;

PRINT '========== 执行完成 ==========';
