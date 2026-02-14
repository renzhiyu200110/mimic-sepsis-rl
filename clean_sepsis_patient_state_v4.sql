-- ============================================================================
-- 脓毒症患者状态表数据清洗脚本 (版本4 - 修复窗口函数语法)
-- 功能：
--   1. 修复年龄负数问题
--   2. 使用前向填补、后向填补、均值填补处理缺失值
-- 说明：
--   - 前向填补：使用同一患者同一ICU住院中前面的值
--   - 后向填补：如果前面没有值，使用后面的值
--   - 均值填补：如果前后都没有值，使用全局均值
-- ============================================================================

-- 第一步：修复年龄负数问题
UPDATE dbo.mimic_sepsis_patient_state
SET age = NULL
WHERE age < 0 OR age > 120;

PRINT '第一步完成：修复年龄负数';

-- 第二步：创建临时表用于存储填补后的数据
-- 使用 LAG 和 LEAD 窗口函数实现前向后向填补
CREATE TABLE #filled_data AS
SELECT 
    subject_id,
    stay_id,
    state_hour,
    state_time,
    -- 年龄：前向填补 → 后向填补 → 均值填补
    ISNULL(
        age,
        ISNULL(
            LAG(age) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour),
            LEAD(age) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour)
        )
    ) AS age,
    -- 性别：前向填补 → 后向填补 → 默认值
    ISNULL(
        gender,
        ISNULL(
            LAG(gender) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour),
            LEAD(gender) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour)
        )
    ) AS gender,
    -- 心率
    ISNULL(
        heart_rate,
        ISNULL(
            LAG(heart_rate) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour),
            LEAD(heart_rate) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour)
        )
    ) AS heart_rate,
    -- 收缩压
    ISNULL(
        systolic_bp,
        ISNULL(
            LAG(systolic_bp) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour),
            LEAD(systolic_bp) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour)
        )
    ) AS systolic_bp,
    -- 舒张压
    ISNULL(
        diastolic_bp,
        ISNULL(
            LAG(diastolic_bp) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour),
            LEAD(diastolic_bp) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour)
        )
    ) AS diastolic_bp,
    -- 平均血压
    ISNULL(
        mean_bp,
        ISNULL(
            LAG(mean_bp) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour),
            LEAD(mean_bp) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour)
        )
    ) AS mean_bp,
    -- 呼吸频率
    ISNULL(
        respiratory_rate,
        ISNULL(
            LAG(respiratory_rate) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour),
            LEAD(respiratory_rate) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour)
        )
    ) AS respiratory_rate,
    -- 体温
    ISNULL(
        temperature,
        ISNULL(
            LAG(temperature) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour),
            LEAD(temperature) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour)
        )
    ) AS temperature,
    -- 血氧饱和度
    ISNULL(
        spo2,
        ISNULL(
            LAG(spo2) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour),
            LEAD(spo2) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour)
        )
    ) AS spo2,
    -- pH值
    ISNULL(
        ph,
        ISNULL(
            LAG(ph) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour),
            LEAD(ph) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour)
        )
    ) AS ph,
    -- 动脉血氧分压
    ISNULL(
        pao2,
        ISNULL(
            LAG(pao2) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour),
            LEAD(pao2) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour)
        )
    ) AS pao2,
    -- 动脉血二氧化碳分压
    ISNULL(
        paco2,
        ISNULL(
            LAG(paco2) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour),
            LEAD(paco2) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour)
        )
    ) AS paco2,
    -- 吸入氧浓度
    ISNULL(
        fio2,
        ISNULL(
            LAG(fio2) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour),
            LEAD(fio2) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour)
        )
    ) AS fio2,
    -- PaO2/FiO2比值
    ISNULL(
        pao2_fio2_ratio,
        ISNULL(
            LAG(pao2_fio2_ratio) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour),
            LEAD(pao2_fio2_ratio) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour)
        )
    ) AS pao2_fio2_ratio,
    -- 白细胞计数
    ISNULL(
        wbc,
        ISNULL(
            LAG(wbc) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour),
            LEAD(wbc) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour)
        )
    ) AS wbc,
    -- 血红蛋白
    ISNULL(
        hemoglobin,
        ISNULL(
            LAG(hemoglobin) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour),
            LEAD(hemoglobin) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour)
        )
    ) AS hemoglobin,
    -- 血小板
    ISNULL(
        platelet,
        ISNULL(
            LAG(platelet) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour),
            LEAD(platelet) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour)
        )
    ) AS platelet,
    -- 钠
    ISNULL(
        sodium,
        ISNULL(
            LAG(sodium) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour),
            LEAD(sodium) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour)
        )
    ) AS sodium,
    -- 钾
    ISNULL(
        potassium,
        ISNULL(
            LAG(potassium) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour),
            LEAD(potassium) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour)
        )
    ) AS potassium,
    -- 氯
    ISNULL(
        chloride,
        ISNULL(
            LAG(chloride) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour),
            LEAD(chloride) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour)
        )
    ) AS chloride,
    -- 碳酸氢盐
    ISNULL(
        bicarbonate,
        ISNULL(
            LAG(bicarbonate) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour),
            LEAD(bicarbonate) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour)
        )
    ) AS bicarbonate,
    -- 肌酐
    ISNULL(
        creatinine,
        ISNULL(
            LAG(creatinine) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour),
            LEAD(creatinine) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour)
        )
    ) AS creatinine,
    -- 血尿素氮
    ISNULL(
        bun,
        ISNULL(
            LAG(bun) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour),
            LEAD(bun) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour)
        )
    ) AS bun,
    -- 胆红素
    ISNULL(
        bilirubin,
        ISNULL(
            LAG(bilirubin) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour),
            LEAD(bilirubin) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour)
        )
    ) AS bilirubin,
    -- 白蛋白
    ISNULL(
        albumin,
        ISNULL(
            LAG(albumin) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour),
            LEAD(albumin) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour)
        )
    ) AS albumin,
    -- 乳酸
    ISNULL(
        lactate,
        ISNULL(
            LAG(lactate) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour),
            LEAD(lactate) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour)
        )
    ) AS lactate,
    -- Apache评分
    ISNULL(
        apache_score,
        ISNULL(
            LAG(apache_score) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour),
            LEAD(apache_score) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour)
        )
    ) AS apache_score,
    -- GCS评分
    ISNULL(
        gcs_score,
        ISNULL(
            LAG(gcs_score) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour),
            LEAD(gcs_score) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour)
        )
    ) AS gcs_score,
    -- SOFA评分
    ISNULL(
        sofa_score,
        ISNULL(
            LAG(sofa_score) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour),
            LEAD(sofa_score) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour)
        )
    ) AS sofa_score,
    is_ventilated,
    is_on_rrt,
    hospital_expire_flag,
    icu_los_days,
    sepsis_flag
FROM dbo.mimic_sepsis_patient_state;

PRINT '第二步完成：前向填补 + 后向填补（第一轮）';

-- 第三步：对仍然存在的NULL值进行全局均值填补
-- 计算全局均值
DECLARE @avg_age FLOAT = (SELECT AVG(CAST(age AS FLOAT)) FROM #filled_data WHERE age IS NOT NULL);
DECLARE @avg_heart_rate FLOAT = (SELECT AVG(CAST(heart_rate AS FLOAT)) FROM #filled_data WHERE heart_rate IS NOT NULL);
DECLARE @avg_systolic_bp FLOAT = (SELECT AVG(CAST(systolic_bp AS FLOAT)) FROM #filled_data WHERE systolic_bp IS NOT NULL);
DECLARE @avg_diastolic_bp FLOAT = (SELECT AVG(CAST(diastolic_bp AS FLOAT)) FROM #filled_data WHERE diastolic_bp IS NOT NULL);
DECLARE @avg_mean_bp FLOAT = (SELECT AVG(CAST(mean_bp AS FLOAT)) FROM #filled_data WHERE mean_bp IS NOT NULL);
DECLARE @avg_respiratory_rate FLOAT = (SELECT AVG(CAST(respiratory_rate AS FLOAT)) FROM #filled_data WHERE respiratory_rate IS NOT NULL);
DECLARE @avg_temperature FLOAT = (SELECT AVG(CAST(temperature AS FLOAT)) FROM #filled_data WHERE temperature IS NOT NULL);
DECLARE @avg_spo2 FLOAT = (SELECT AVG(CAST(spo2 AS FLOAT)) FROM #filled_data WHERE spo2 IS NOT NULL);
DECLARE @avg_ph FLOAT = (SELECT AVG(CAST(ph AS FLOAT)) FROM #filled_data WHERE ph IS NOT NULL);
DECLARE @avg_pao2 FLOAT = (SELECT AVG(CAST(pao2 AS FLOAT)) FROM #filled_data WHERE pao2 IS NOT NULL);
DECLARE @avg_paco2 FLOAT = (SELECT AVG(CAST(paco2 AS FLOAT)) FROM #filled_data WHERE paco2 IS NOT NULL);
DECLARE @avg_fio2 FLOAT = (SELECT AVG(CAST(fio2 AS FLOAT)) FROM #filled_data WHERE fio2 IS NOT NULL);
DECLARE @avg_pao2_fio2_ratio FLOAT = (SELECT AVG(CAST(pao2_fio2_ratio AS FLOAT)) FROM #filled_data WHERE pao2_fio2_ratio IS NOT NULL);
DECLARE @avg_wbc FLOAT = (SELECT AVG(CAST(wbc AS FLOAT)) FROM #filled_data WHERE wbc IS NOT NULL);
DECLARE @avg_hemoglobin FLOAT = (SELECT AVG(CAST(hemoglobin AS FLOAT)) FROM #filled_data WHERE hemoglobin IS NOT NULL);
DECLARE @avg_platelet FLOAT = (SELECT AVG(CAST(platelet AS FLOAT)) FROM #filled_data WHERE platelet IS NOT NULL);
DECLARE @avg_sodium FLOAT = (SELECT AVG(CAST(sodium AS FLOAT)) FROM #filled_data WHERE sodium IS NOT NULL);
DECLARE @avg_potassium FLOAT = (SELECT AVG(CAST(potassium AS FLOAT)) FROM #filled_data WHERE potassium IS NOT NULL);
DECLARE @avg_chloride FLOAT = (SELECT AVG(CAST(chloride AS FLOAT)) FROM #filled_data WHERE chloride IS NOT NULL);
DECLARE @avg_bicarbonate FLOAT = (SELECT AVG(CAST(bicarbonate AS FLOAT)) FROM #filled_data WHERE bicarbonate IS NOT NULL);
DECLARE @avg_creatinine FLOAT = (SELECT AVG(CAST(creatinine AS FLOAT)) FROM #filled_data WHERE creatinine IS NOT NULL);
DECLARE @avg_bun FLOAT = (SELECT AVG(CAST(bun AS FLOAT)) FROM #filled_data WHERE bun IS NOT NULL);
DECLARE @avg_bilirubin FLOAT = (SELECT AVG(CAST(bilirubin AS FLOAT)) FROM #filled_data WHERE bilirubin IS NOT NULL);
DECLARE @avg_albumin FLOAT = (SELECT AVG(CAST(albumin AS FLOAT)) FROM #filled_data WHERE albumin IS NOT NULL);
DECLARE @avg_lactate FLOAT = (SELECT AVG(CAST(lactate AS FLOAT)) FROM #filled_data WHERE lactate IS NOT NULL);
DECLARE @avg_apache_score FLOAT = (SELECT AVG(CAST(apache_score AS FLOAT)) FROM #filled_data WHERE apache_score IS NOT NULL);
DECLARE @avg_gcs_score FLOAT = (SELECT AVG(CAST(gcs_score AS FLOAT)) FROM #filled_data WHERE gcs_score IS NOT NULL);
DECLARE @avg_sofa_score FLOAT = (SELECT AVG(CAST(sofa_score AS FLOAT)) FROM #filled_data WHERE sofa_score IS NOT NULL);

-- 更新临时表中的NULL值为全局均值
UPDATE #filled_data
SET 
    age = ISNULL(age, @avg_age),
    gender = ISNULL(gender, 'M'),
    heart_rate = ISNULL(heart_rate, @avg_heart_rate),
    systolic_bp = ISNULL(systolic_bp, @avg_systolic_bp),
    diastolic_bp = ISNULL(diastolic_bp, @avg_diastolic_bp),
    mean_bp = ISNULL(mean_bp, @avg_mean_bp),
    respiratory_rate = ISNULL(respiratory_rate, @avg_respiratory_rate),
    temperature = ISNULL(temperature, @avg_temperature),
    spo2 = ISNULL(spo2, @avg_spo2),
    ph = ISNULL(ph, @avg_ph),
    pao2 = ISNULL(pao2, @avg_pao2),
    paco2 = ISNULL(paco2, @avg_paco2),
    fio2 = ISNULL(fio2, @avg_fio2),
    pao2_fio2_ratio = ISNULL(pao2_fio2_ratio, @avg_pao2_fio2_ratio),
    wbc = ISNULL(wbc, @avg_wbc),
    hemoglobin = ISNULL(hemoglobin, @avg_hemoglobin),
    platelet = ISNULL(platelet, @avg_platelet),
    sodium = ISNULL(sodium, @avg_sodium),
    potassium = ISNULL(potassium, @avg_potassium),
    chloride = ISNULL(chloride, @avg_chloride),
    bicarbonate = ISNULL(bicarbonate, @avg_bicarbonate),
    creatinine = ISNULL(creatinine, @avg_creatinine),
    bun = ISNULL(bun, @avg_bun),
    bilirubin = ISNULL(bilirubin, @avg_bilirubin),
    albumin = ISNULL(albumin, @avg_albumin),
    lactate = ISNULL(lactate, @avg_lactate),
    apache_score = ISNULL(apache_score, @avg_apache_score),
    gcs_score = ISNULL(gcs_score, @avg_gcs_score),
    sofa_score = ISNULL(sofa_score, @avg_sofa_score);

PRINT '第三步完成：全局均值填补';

-- 第四步：将填补后的数据更新回原表
UPDATE dbo.mimic_sepsis_patient_state
SET 
    age = fd.age,
    gender = fd.gender,
    heart_rate = fd.heart_rate,
    systolic_bp = fd.systolic_bp,
    diastolic_bp = fd.diastolic_bp,
    mean_bp = fd.mean_bp,
    respiratory_rate = fd.respiratory_rate,
    temperature = fd.temperature,
    spo2 = fd.spo2,
    ph = fd.ph,
    pao2 = fd.pao2,
    paco2 = fd.paco2,
    fio2 = fd.fio2,
    pao2_fio2_ratio = fd.pao2_fio2_ratio,
    wbc = fd.wbc,
    hemoglobin = fd.hemoglobin,
    platelet = fd.platelet,
    sodium = fd.sodium,
    potassium = fd.potassium,
    chloride = fd.chloride,
    bicarbonate = fd.bicarbonate,
    creatinine = fd.creatinine,
    bun = fd.bun,
    bilirubin = fd.bilirubin,
    albumin = fd.albumin,
    lactate = fd.lactate,
    apache_score = fd.apache_score,
    gcs_score = fd.gcs_score,
    sofa_score = fd.sofa_score
FROM #filled_data fd
WHERE dbo.mimic_sepsis_patient_state.subject_id = fd.subject_id
  AND dbo.mimic_sepsis_patient_state.stay_id = fd.stay_id
  AND dbo.mimic_sepsis_patient_state.state_hour = fd.state_hour;

PRINT '第四步完成：更新原表';

-- 第五步：清理临时表
DROP TABLE #filled_data;

PRINT '第五步完成：清理临时表';

-- 第六步：验证数据质量
PRINT '========== 数据清洗后质量验证 ==========';
SELECT 
    '总记录数' AS metric,
    COUNT(*) AS value
FROM dbo.mimic_sepsis_patient_state
UNION ALL
SELECT 
    '脓毒症患者数',
    COUNT(DISTINCT subject_id)
FROM dbo.mimic_sepsis_patient_state
UNION ALL
SELECT 
    '脓毒症ICU住院数',
    COUNT(DISTINCT stay_id)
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
        CASE WHEN pao2_fio2_ratio IS NULL THEN 1 ELSE 0 END +
        CASE WHEN wbc IS NULL THEN 1 ELSE 0 END +
        CASE WHEN hemoglobin IS NULL THEN 1 ELSE 0 END +
        CASE WHEN platelet IS NULL THEN 1 ELSE 0 END +
        CASE WHEN sodium IS NULL THEN 1 ELSE 0 END +
        CASE WHEN potassium IS NULL THEN 1 ELSE 0 END +
        CASE WHEN chloride IS NULL THEN 1 ELSE 0 END +
        CASE WHEN bicarbonate IS NULL THEN 1 ELSE 0 END +
        CASE WHEN creatinine IS NULL THEN 1 ELSE 0 END +
        CASE WHEN bun IS NULL THEN 1 ELSE 0 END +
        CASE WHEN bilirubin IS NULL THEN 1 ELSE 0 END +
        CASE WHEN albumin IS NULL THEN 1 ELSE 0 END +
        CASE WHEN lactate IS NULL THEN 1 ELSE 0 END +
        CASE WHEN apache_score IS NULL THEN 1 ELSE 0 END +
        CASE WHEN gcs_score IS NULL THEN 1 ELSE 0 END +
        CASE WHEN sofa_score IS NULL THEN 1 ELSE 0 END)
FROM dbo.mimic_sepsis_patient_state
UNION ALL
SELECT 
    '年龄最小值',
    CAST(MIN(age) AS INT)
FROM dbo.mimic_sepsis_patient_state
UNION ALL
SELECT 
    '年龄最大值',
    CAST(MAX(age) AS INT)
FROM dbo.mimic_sepsis_patient_state
UNION ALL
SELECT 
    '脓毒症患者死亡率 (%)',
    ROUND(100.0 * SUM(CASE WHEN hospital_expire_flag = 1 THEN 1 ELSE 0 END) / NULLIF(COUNT(DISTINCT subject_id), 0), 2)
FROM dbo.mimic_sepsis_patient_state;

-- 第七步：显示样本数据
PRINT '========== 样本数据（前10条记录）==========';
SELECT TOP 10 
    subject_id, stay_id, state_hour, age, gender,
    heart_rate, systolic_bp, respiratory_rate, temperature,
    ph, pao2, apache_score, sofa_score,
    is_ventilated, is_on_rrt, hospital_expire_flag
FROM dbo.mimic_sepsis_patient_state
ORDER BY subject_id, stay_id, state_hour;

PRINT '========== 执行完成 ==========';
