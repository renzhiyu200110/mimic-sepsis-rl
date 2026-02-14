-- ============================================================================
-- 脓毒症患者状态表数据清洗脚本
-- 功能：
--   1. 修复年龄负数问题
--   2. 使用前向填补、后向填补、众数填补处理缺失值
-- ============================================================================

-- 第一步：修复年龄负数问题
-- MIMIC-IV中年龄为负数表示数据异常，设置为NULL后再填补
UPDATE dbo.mimic_sepsis_patient_state
SET age = NULL
WHERE age < 0 OR age > 120;

PRINT '第一步完成：修复年龄负数';

-- 第二步：计算每个维度的众数（最常见值）
-- 这些众数将用于最后的填补
DECLARE @age_mode INT;
DECLARE @gender_mode VARCHAR(10);
DECLARE @heart_rate_mode FLOAT;
DECLARE @systolic_bp_mode FLOAT;
DECLARE @diastolic_bp_mode FLOAT;
DECLARE @mean_bp_mode FLOAT;
DECLARE @respiratory_rate_mode FLOAT;
DECLARE @temperature_mode FLOAT;
DECLARE @spo2_mode FLOAT;
DECLARE @ph_mode FLOAT;
DECLARE @pao2_mode FLOAT;
DECLARE @paco2_mode FLOAT;
DECLARE @fio2_mode FLOAT;
DECLARE @wbc_mode FLOAT;
DECLARE @hemoglobin_mode FLOAT;
DECLARE @platelet_mode FLOAT;
DECLARE @sodium_mode FLOAT;
DECLARE @potassium_mode FLOAT;
DECLARE @chloride_mode FLOAT;
DECLARE @bicarbonate_mode FLOAT;
DECLARE @creatinine_mode FLOAT;
DECLARE @bun_mode FLOAT;
DECLARE @albumin_mode FLOAT;
DECLARE @lactate_mode FLOAT;
DECLARE @apache_score_mode INT;
DECLARE @gcs_score_mode INT;
DECLARE @sofa_score_mode INT;

-- 计算众数
SELECT TOP 1 @age_mode = age FROM dbo.mimic_sepsis_patient_state WHERE age IS NOT NULL GROUP BY age ORDER BY COUNT(*) DESC;
SELECT TOP 1 @gender_mode = gender FROM dbo.mimic_sepsis_patient_state WHERE gender IS NOT NULL GROUP BY gender ORDER BY COUNT(*) DESC;
SELECT TOP 1 @heart_rate_mode = heart_rate FROM dbo.mimic_sepsis_patient_state WHERE heart_rate IS NOT NULL GROUP BY CAST(heart_rate AS INT) ORDER BY COUNT(*) DESC;
SELECT TOP 1 @systolic_bp_mode = systolic_bp FROM dbo.mimic_sepsis_patient_state WHERE systolic_bp IS NOT NULL GROUP BY CAST(systolic_bp AS INT) ORDER BY COUNT(*) DESC;
SELECT TOP 1 @diastolic_bp_mode = diastolic_bp FROM dbo.mimic_sepsis_patient_state WHERE diastolic_bp IS NOT NULL GROUP BY CAST(diastolic_bp AS INT) ORDER BY COUNT(*) DESC;
SELECT TOP 1 @mean_bp_mode = mean_bp FROM dbo.mimic_sepsis_patient_state WHERE mean_bp IS NOT NULL GROUP BY CAST(mean_bp AS INT) ORDER BY COUNT(*) DESC;
SELECT TOP 1 @respiratory_rate_mode = respiratory_rate FROM dbo.mimic_sepsis_patient_state WHERE respiratory_rate IS NOT NULL GROUP BY CAST(respiratory_rate AS INT) ORDER BY COUNT(*) DESC;
SELECT TOP 1 @temperature_mode = temperature FROM dbo.mimic_sepsis_patient_state WHERE temperature IS NOT NULL GROUP BY CAST(temperature AS INT) ORDER BY COUNT(*) DESC;
SELECT TOP 1 @spo2_mode = spo2 FROM dbo.mimic_sepsis_patient_state WHERE spo2 IS NOT NULL GROUP BY CAST(spo2 AS INT) ORDER BY COUNT(*) DESC;
SELECT TOP 1 @ph_mode = ph FROM dbo.mimic_sepsis_patient_state WHERE ph IS NOT NULL GROUP BY CAST(ph*10 AS INT) ORDER BY COUNT(*) DESC;
SELECT TOP 1 @pao2_mode = pao2 FROM dbo.mimic_sepsis_patient_state WHERE pao2 IS NOT NULL GROUP BY CAST(pao2 AS INT) ORDER BY COUNT(*) DESC;
SELECT TOP 1 @paco2_mode = paco2 FROM dbo.mimic_sepsis_patient_state WHERE paco2 IS NOT NULL GROUP BY CAST(paco2 AS INT) ORDER BY COUNT(*) DESC;
SELECT TOP 1 @fio2_mode = fio2 FROM dbo.mimic_sepsis_patient_state WHERE fio2 IS NOT NULL GROUP BY CAST(fio2 AS INT) ORDER BY COUNT(*) DESC;
SELECT TOP 1 @wbc_mode = wbc FROM dbo.mimic_sepsis_patient_state WHERE wbc IS NOT NULL GROUP BY CAST(wbc AS INT) ORDER BY COUNT(*) DESC;
SELECT TOP 1 @hemoglobin_mode = hemoglobin FROM dbo.mimic_sepsis_patient_state WHERE hemoglobin IS NOT NULL GROUP BY CAST(hemoglobin AS INT) ORDER BY COUNT(*) DESC;
SELECT TOP 1 @platelet_mode = platelet FROM dbo.mimic_sepsis_patient_state WHERE platelet IS NOT NULL GROUP BY CAST(platelet AS INT) ORDER BY COUNT(*) DESC;
SELECT TOP 1 @sodium_mode = sodium FROM dbo.mimic_sepsis_patient_state WHERE sodium IS NOT NULL GROUP BY CAST(sodium AS INT) ORDER BY COUNT(*) DESC;
SELECT TOP 1 @potassium_mode = potassium FROM dbo.mimic_sepsis_patient_state WHERE potassium IS NOT NULL GROUP BY CAST(potassium*10 AS INT) ORDER BY COUNT(*) DESC;
SELECT TOP 1 @chloride_mode = chloride FROM dbo.mimic_sepsis_patient_state WHERE chloride IS NOT NULL GROUP BY CAST(chloride AS INT) ORDER BY COUNT(*) DESC;
SELECT TOP 1 @bicarbonate_mode = bicarbonate FROM dbo.mimic_sepsis_patient_state WHERE bicarbonate IS NOT NULL GROUP BY CAST(bicarbonate AS INT) ORDER BY COUNT(*) DESC;
SELECT TOP 1 @creatinine_mode = creatinine FROM dbo.mimic_sepsis_patient_state WHERE creatinine IS NOT NULL GROUP BY CAST(creatinine*10 AS INT) ORDER BY COUNT(*) DESC;
SELECT TOP 1 @bun_mode = bun FROM dbo.mimic_sepsis_patient_state WHERE bun IS NOT NULL GROUP BY CAST(bun AS INT) ORDER BY COUNT(*) DESC;
SELECT TOP 1 @albumin_mode = albumin FROM dbo.mimic_sepsis_patient_state WHERE albumin IS NOT NULL GROUP BY CAST(albumin AS INT) ORDER BY COUNT(*) DESC;
SELECT TOP 1 @lactate_mode = lactate FROM dbo.mimic_sepsis_patient_state WHERE lactate IS NOT NULL GROUP BY CAST(lactate*10 AS INT) ORDER BY COUNT(*) DESC;
SELECT TOP 1 @apache_score_mode = apache_score FROM dbo.mimic_sepsis_patient_state WHERE apache_score IS NOT NULL GROUP BY apache_score ORDER BY COUNT(*) DESC;
SELECT TOP 1 @gcs_score_mode = gcs_score FROM dbo.mimic_sepsis_patient_state WHERE gcs_score IS NOT NULL GROUP BY gcs_score ORDER BY COUNT(*) DESC;
SELECT TOP 1 @sofa_score_mode = sofa_score FROM dbo.mimic_sepsis_patient_state WHERE sofa_score IS NOT NULL GROUP BY sofa_score ORDER BY COUNT(*) DESC;

PRINT '第二步完成：计算众数';

-- 第三步：前向填补 - 使用同一患者前面的值
WITH ranked_data AS (
    SELECT 
        *,
        LAG(age) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour) AS prev_age,
        LAG(gender) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour) AS prev_gender,
        LAG(heart_rate) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour) AS prev_heart_rate,
        LAG(systolic_bp) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour) AS prev_systolic_bp,
        LAG(diastolic_bp) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour) AS prev_diastolic_bp,
        LAG(mean_bp) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour) AS prev_mean_bp,
        LAG(respiratory_rate) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour) AS prev_respiratory_rate,
        LAG(temperature) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour) AS prev_temperature,
        LAG(spo2) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour) AS prev_spo2,
        LAG(ph) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour) AS prev_ph,
        LAG(pao2) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour) AS prev_pao2,
        LAG(paco2) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour) AS prev_paco2,
        LAG(fio2) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour) AS prev_fio2,
        LAG(wbc) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour) AS prev_wbc,
        LAG(hemoglobin) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour) AS prev_hemoglobin,
        LAG(platelet) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour) AS prev_platelet,
        LAG(sodium) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour) AS prev_sodium,
        LAG(potassium) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour) AS prev_potassium,
        LAG(chloride) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour) AS prev_chloride,
        LAG(bicarbonate) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour) AS prev_bicarbonate,
        LAG(creatinine) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour) AS prev_creatinine,
        LAG(bun) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour) AS prev_bun,
        LAG(albumin) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour) AS prev_albumin,
        LAG(lactate) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour) AS prev_lactate,
        LAG(apache_score) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour) AS prev_apache_score,
        LAG(gcs_score) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour) AS prev_gcs_score,
        LAG(sofa_score) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour) AS prev_sofa_score
    FROM dbo.mimic_sepsis_patient_state
)
UPDATE dbo.mimic_sepsis_patient_state
SET 
    age = ISNULL(age, prev_age),
    gender = ISNULL(gender, prev_gender),
    heart_rate = ISNULL(heart_rate, prev_heart_rate),
    systolic_bp = ISNULL(systolic_bp, prev_systolic_bp),
    diastolic_bp = ISNULL(diastolic_bp, prev_diastolic_bp),
    mean_bp = ISNULL(mean_bp, prev_mean_bp),
    respiratory_rate = ISNULL(respiratory_rate, prev_respiratory_rate),
    temperature = ISNULL(temperature, prev_temperature),
    spo2 = ISNULL(spo2, prev_spo2),
    ph = ISNULL(ph, prev_ph),
    pao2 = ISNULL(pao2, prev_pao2),
    paco2 = ISNULL(paco2, prev_paco2),
    fio2 = ISNULL(fio2, prev_fio2),
    wbc = ISNULL(wbc, prev_wbc),
    hemoglobin = ISNULL(hemoglobin, prev_hemoglobin),
    platelet = ISNULL(platelet, prev_platelet),
    sodium = ISNULL(sodium, prev_sodium),
    potassium = ISNULL(potassium, prev_potassium),
    chloride = ISNULL(chloride, prev_chloride),
    bicarbonate = ISNULL(bicarbonate, prev_bicarbonate),
    creatinine = ISNULL(creatinine, prev_creatinine),
    bun = ISNULL(bun, prev_bun),
    albumin = ISNULL(albumin, prev_albumin),
    lactate = ISNULL(lactate, prev_lactate),
    apache_score = ISNULL(apache_score, prev_apache_score),
    gcs_score = ISNULL(gcs_score, prev_gcs_score),
    sofa_score = ISNULL(sofa_score, prev_sofa_score)
FROM ranked_data rd
WHERE dbo.mimic_sepsis_patient_state.subject_id = rd.subject_id 
  AND dbo.mimic_sepsis_patient_state.stay_id = rd.stay_id 
  AND dbo.mimic_sepsis_patient_state.state_hour = rd.state_hour;

PRINT '第三步完成：前向填补';

-- 第四步：后向填补 - 如果前向填补后仍有缺失，使用后面的值
WITH ranked_data_backward AS (
    SELECT 
        *,
        LEAD(age) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour) AS next_age,
        LEAD(gender) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour) AS next_gender,
        LEAD(heart_rate) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour) AS next_heart_rate,
        LEAD(systolic_bp) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour) AS next_systolic_bp,
        LEAD(diastolic_bp) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour) AS next_diastolic_bp,
        LEAD(mean_bp) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour) AS next_mean_bp,
        LEAD(respiratory_rate) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour) AS next_respiratory_rate,
        LEAD(temperature) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour) AS next_temperature,
        LEAD(spo2) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour) AS next_spo2,
        LEAD(ph) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour) AS next_ph,
        LEAD(pao2) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour) AS next_pao2,
        LEAD(paco2) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour) AS next_paco2,
        LEAD(fio2) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour) AS next_fio2,
        LEAD(wbc) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour) AS next_wbc,
        LEAD(hemoglobin) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour) AS next_hemoglobin,
        LEAD(platelet) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour) AS next_platelet,
        LEAD(sodium) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour) AS next_sodium,
        LEAD(potassium) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour) AS next_potassium,
        LEAD(chloride) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour) AS next_chloride,
        LEAD(bicarbonate) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour) AS next_bicarbonate,
        LEAD(creatinine) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour) AS next_creatinine,
        LEAD(bun) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour) AS next_bun,
        LEAD(albumin) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour) AS next_albumin,
        LEAD(lactate) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour) AS next_lactate,
        LEAD(apache_score) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour) AS next_apache_score,
        LEAD(gcs_score) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour) AS next_gcs_score,
        LEAD(sofa_score) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour) AS next_sofa_score
    FROM dbo.mimic_sepsis_patient_state
)
UPDATE dbo.mimic_sepsis_patient_state
SET 
    age = ISNULL(age, next_age),
    gender = ISNULL(gender, next_gender),
    heart_rate = ISNULL(heart_rate, next_heart_rate),
    systolic_bp = ISNULL(systolic_bp, next_systolic_bp),
    diastolic_bp = ISNULL(diastolic_bp, next_diastolic_bp),
    mean_bp = ISNULL(mean_bp, next_mean_bp),
    respiratory_rate = ISNULL(respiratory_rate, next_respiratory_rate),
    temperature = ISNULL(temperature, next_temperature),
    spo2 = ISNULL(spo2, next_spo2),
    ph = ISNULL(ph, next_ph),
    pao2 = ISNULL(pao2, next_pao2),
    paco2 = ISNULL(paco2, next_paco2),
    fio2 = ISNULL(fio2, next_fio2),
    wbc = ISNULL(wbc, next_wbc),
    hemoglobin = ISNULL(hemoglobin, next_hemoglobin),
    platelet = ISNULL(platelet, next_platelet),
    sodium = ISNULL(sodium, next_sodium),
    potassium = ISNULL(potassium, next_potassium),
    chloride = ISNULL(chloride, next_chloride),
    bicarbonate = ISNULL(bicarbonate, next_bicarbonate),
    creatinine = ISNULL(creatinine, next_creatinine),
    bun = ISNULL(bun, next_bun),
    albumin = ISNULL(albumin, next_albumin),
    lactate = ISNULL(lactate, next_lactate),
    apache_score = ISNULL(apache_score, next_apache_score),
    gcs_score = ISNULL(gcs_score, next_gcs_score),
    sofa_score = ISNULL(sofa_score, next_sofa_score)
FROM ranked_data_backward rd
WHERE dbo.mimic_sepsis_patient_state.subject_id = rd.subject_id 
  AND dbo.mimic_sepsis_patient_state.stay_id = rd.stay_id 
  AND dbo.mimic_sepsis_patient_state.state_hour = rd.state_hour;

PRINT '第四步完成：后向填补';

-- 第五步：众数填补 - 如果前向和后向都没有，使用众数
UPDATE dbo.mimic_sepsis_patient_state
SET 
    age = ISNULL(age, @age_mode),
    gender = ISNULL(gender, @gender_mode),
    heart_rate = ISNULL(heart_rate, @heart_rate_mode),
    systolic_bp = ISNULL(systolic_bp, @systolic_bp_mode),
    diastolic_bp = ISNULL(diastolic_bp, @diastolic_bp_mode),
    mean_bp = ISNULL(mean_bp, @mean_bp_mode),
    respiratory_rate = ISNULL(respiratory_rate, @respiratory_rate_mode),
    temperature = ISNULL(temperature, @temperature_mode),
    spo2 = ISNULL(spo2, @spo2_mode),
    ph = ISNULL(ph, @ph_mode),
    pao2 = ISNULL(pao2, @pao2_mode),
    paco2 = ISNULL(paco2, @paco2_mode),
    fio2 = ISNULL(fio2, @fio2_mode),
    wbc = ISNULL(wbc, @wbc_mode),
    hemoglobin = ISNULL(hemoglobin, @hemoglobin_mode),
    platelet = ISNULL(platelet, @platelet_mode),
    sodium = ISNULL(sodium, @sodium_mode),
    potassium = ISNULL(potassium, @potassium_mode),
    chloride = ISNULL(chloride, @chloride_mode),
    bicarbonate = ISNULL(bicarbonate, @bicarbonate_mode),
    creatinine = ISNULL(creatinine, @creatinine_mode),
    bun = ISNULL(bun, @bun_mode),
    albumin = ISNULL(albumin, @albumin_mode),
    lactate = ISNULL(lactate, @lactate_mode),
    apache_score = ISNULL(apache_score, @apache_score_mode),
    gcs_score = ISNULL(gcs_score, @gcs_score_mode),
    sofa_score = ISNULL(sofa_score, @sofa_score_mode);

PRINT '第五步完成：众数填补';

-- 第六步：验证数据质量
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
