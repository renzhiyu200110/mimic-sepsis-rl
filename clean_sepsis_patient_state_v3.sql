-- ============================================================================
-- 脓毒症患者状态表数据清洗脚本 (版本3 - 使用窗口函数)
-- 功能：
--   1. 修复年龄负数问题
--   2. 使用前向填补、后向填补、均值填补处理缺失值
-- ============================================================================

-- 第一步：修复年龄负数问题
UPDATE dbo.mimic_sepsis_patient_state
SET age = NULL
WHERE age < 0 OR age > 120;

PRINT '第一步完成：修复年龄负数';

-- 第二步：前向填补 + 后向填补 + 均值填补（一步完成）
-- 使用窗口函数 FIRST_VALUE 和 LAST_VALUE 实现前向后向填补
WITH filled_data AS (
    SELECT 
        subject_id,
        stay_id,
        state_hour,
        state_time,
        -- 前向填补：使用前面的值，如果没有则用后面的值，都没有则用全局均值
        ISNULL(
            ISNULL(
                FIRST_VALUE(age) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING),
                LAST_VALUE(age) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour ROWS BETWEEN 1 FOLLOWING AND UNBOUNDED FOLLOWING)
            ),
            (SELECT AVG(CAST(age AS FLOAT)) FROM dbo.mimic_sepsis_patient_state WHERE age IS NOT NULL)
        ) AS age,
        ISNULL(
            ISNULL(
                FIRST_VALUE(gender) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING),
                LAST_VALUE(gender) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour ROWS BETWEEN 1 FOLLOWING AND UNBOUNDED FOLLOWING)
            ),
            'M'
        ) AS gender,
        ISNULL(
            ISNULL(
                FIRST_VALUE(heart_rate) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING),
                LAST_VALUE(heart_rate) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour ROWS BETWEEN 1 FOLLOWING AND UNBOUNDED FOLLOWING)
            ),
            (SELECT AVG(CAST(heart_rate AS FLOAT)) FROM dbo.mimic_sepsis_patient_state WHERE heart_rate IS NOT NULL)
        ) AS heart_rate,
        ISNULL(
            ISNULL(
                FIRST_VALUE(systolic_bp) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING),
                LAST_VALUE(systolic_bp) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour ROWS BETWEEN 1 FOLLOWING AND UNBOUNDED FOLLOWING)
            ),
            (SELECT AVG(CAST(systolic_bp AS FLOAT)) FROM dbo.mimic_sepsis_patient_state WHERE systolic_bp IS NOT NULL)
        ) AS systolic_bp,
        ISNULL(
            ISNULL(
                FIRST_VALUE(diastolic_bp) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING),
                LAST_VALUE(diastolic_bp) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour ROWS BETWEEN 1 FOLLOWING AND UNBOUNDED FOLLOWING)
            ),
            (SELECT AVG(CAST(diastolic_bp AS FLOAT)) FROM dbo.mimic_sepsis_patient_state WHERE diastolic_bp IS NOT NULL)
        ) AS diastolic_bp,
        ISNULL(
            ISNULL(
                FIRST_VALUE(mean_bp) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING),
                LAST_VALUE(mean_bp) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour ROWS BETWEEN 1 FOLLOWING AND UNBOUNDED FOLLOWING)
            ),
            (SELECT AVG(CAST(mean_bp AS FLOAT)) FROM dbo.mimic_sepsis_patient_state WHERE mean_bp IS NOT NULL)
        ) AS mean_bp,
        ISNULL(
            ISNULL(
                FIRST_VALUE(respiratory_rate) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING),
                LAST_VALUE(respiratory_rate) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour ROWS BETWEEN 1 FOLLOWING AND UNBOUNDED FOLLOWING)
            ),
            (SELECT AVG(CAST(respiratory_rate AS FLOAT)) FROM dbo.mimic_sepsis_patient_state WHERE respiratory_rate IS NOT NULL)
        ) AS respiratory_rate,
        ISNULL(
            ISNULL(
                FIRST_VALUE(temperature) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING),
                LAST_VALUE(temperature) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour ROWS BETWEEN 1 FOLLOWING AND UNBOUNDED FOLLOWING)
            ),
            (SELECT AVG(CAST(temperature AS FLOAT)) FROM dbo.mimic_sepsis_patient_state WHERE temperature IS NOT NULL)
        ) AS temperature,
        ISNULL(
            ISNULL(
                FIRST_VALUE(spo2) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING),
                LAST_VALUE(spo2) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour ROWS BETWEEN 1 FOLLOWING AND UNBOUNDED FOLLOWING)
            ),
            (SELECT AVG(CAST(spo2 AS FLOAT)) FROM dbo.mimic_sepsis_patient_state WHERE spo2 IS NOT NULL)
        ) AS spo2,
        ISNULL(
            ISNULL(
                FIRST_VALUE(ph) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING),
                LAST_VALUE(ph) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour ROWS BETWEEN 1 FOLLOWING AND UNBOUNDED FOLLOWING)
            ),
            (SELECT AVG(CAST(ph AS FLOAT)) FROM dbo.mimic_sepsis_patient_state WHERE ph IS NOT NULL)
        ) AS ph,
        ISNULL(
            ISNULL(
                FIRST_VALUE(pao2) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING),
                LAST_VALUE(pao2) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour ROWS BETWEEN 1 FOLLOWING AND UNBOUNDED FOLLOWING)
            ),
            (SELECT AVG(CAST(pao2 AS FLOAT)) FROM dbo.mimic_sepsis_patient_state WHERE pao2 IS NOT NULL)
        ) AS pao2,
        ISNULL(
            ISNULL(
                FIRST_VALUE(paco2) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING),
                LAST_VALUE(paco2) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour ROWS BETWEEN 1 FOLLOWING AND UNBOUNDED FOLLOWING)
            ),
            (SELECT AVG(CAST(paco2 AS FLOAT)) FROM dbo.mimic_sepsis_patient_state WHERE paco2 IS NOT NULL)
        ) AS paco2,
        ISNULL(
            ISNULL(
                FIRST_VALUE(fio2) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING),
                LAST_VALUE(fio2) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour ROWS BETWEEN 1 FOLLOWING AND UNBOUNDED FOLLOWING)
            ),
            (SELECT AVG(CAST(fio2 AS FLOAT)) FROM dbo.mimic_sepsis_patient_state WHERE fio2 IS NOT NULL)
        ) AS fio2,
        ISNULL(
            ISNULL(
                FIRST_VALUE(pao2_fio2_ratio) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING),
                LAST_VALUE(pao2_fio2_ratio) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour ROWS BETWEEN 1 FOLLOWING AND UNBOUNDED FOLLOWING)
            ),
            (SELECT AVG(CAST(pao2_fio2_ratio AS FLOAT)) FROM dbo.mimic_sepsis_patient_state WHERE pao2_fio2_ratio IS NOT NULL)
        ) AS pao2_fio2_ratio,
        ISNULL(
            ISNULL(
                FIRST_VALUE(wbc) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING),
                LAST_VALUE(wbc) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour ROWS BETWEEN 1 FOLLOWING AND UNBOUNDED FOLLOWING)
            ),
            (SELECT AVG(CAST(wbc AS FLOAT)) FROM dbo.mimic_sepsis_patient_state WHERE wbc IS NOT NULL)
        ) AS wbc,
        ISNULL(
            ISNULL(
                FIRST_VALUE(hemoglobin) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING),
                LAST_VALUE(hemoglobin) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour ROWS BETWEEN 1 FOLLOWING AND UNBOUNDED FOLLOWING)
            ),
            (SELECT AVG(CAST(hemoglobin AS FLOAT)) FROM dbo.mimic_sepsis_patient_state WHERE hemoglobin IS NOT NULL)
        ) AS hemoglobin,
        ISNULL(
            ISNULL(
                FIRST_VALUE(platelet) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING),
                LAST_VALUE(platelet) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour ROWS BETWEEN 1 FOLLOWING AND UNBOUNDED FOLLOWING)
            ),
            (SELECT AVG(CAST(platelet AS FLOAT)) FROM dbo.mimic_sepsis_patient_state WHERE platelet IS NOT NULL)
        ) AS platelet,
        ISNULL(
            ISNULL(
                FIRST_VALUE(sodium) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING),
                LAST_VALUE(sodium) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour ROWS BETWEEN 1 FOLLOWING AND UNBOUNDED FOLLOWING)
            ),
            (SELECT AVG(CAST(sodium AS FLOAT)) FROM dbo.mimic_sepsis_patient_state WHERE sodium IS NOT NULL)
        ) AS sodium,
        ISNULL(
            ISNULL(
                FIRST_VALUE(potassium) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING),
                LAST_VALUE(potassium) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour ROWS BETWEEN 1 FOLLOWING AND UNBOUNDED FOLLOWING)
            ),
            (SELECT AVG(CAST(potassium AS FLOAT)) FROM dbo.mimic_sepsis_patient_state WHERE potassium IS NOT NULL)
        ) AS potassium,
        ISNULL(
            ISNULL(
                FIRST_VALUE(chloride) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING),
                LAST_VALUE(chloride) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour ROWS BETWEEN 1 FOLLOWING AND UNBOUNDED FOLLOWING)
            ),
            (SELECT AVG(CAST(chloride AS FLOAT)) FROM dbo.mimic_sepsis_patient_state WHERE chloride IS NOT NULL)
        ) AS chloride,
        ISNULL(
            ISNULL(
                FIRST_VALUE(bicarbonate) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING),
                LAST_VALUE(bicarbonate) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour ROWS BETWEEN 1 FOLLOWING AND UNBOUNDED FOLLOWING)
            ),
            (SELECT AVG(CAST(bicarbonate AS FLOAT)) FROM dbo.mimic_sepsis_patient_state WHERE bicarbonate IS NOT NULL)
        ) AS bicarbonate,
        ISNULL(
            ISNULL(
                FIRST_VALUE(creatinine) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING),
                LAST_VALUE(creatinine) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour ROWS BETWEEN 1 FOLLOWING AND UNBOUNDED FOLLOWING)
            ),
            (SELECT AVG(CAST(creatinine AS FLOAT)) FROM dbo.mimic_sepsis_patient_state WHERE creatinine IS NOT NULL)
        ) AS creatinine,
        ISNULL(
            ISNULL(
                FIRST_VALUE(bun) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING),
                LAST_VALUE(bun) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour ROWS BETWEEN 1 FOLLOWING AND UNBOUNDED FOLLOWING)
            ),
            (SELECT AVG(CAST(bun AS FLOAT)) FROM dbo.mimic_sepsis_patient_state WHERE bun IS NOT NULL)
        ) AS bun,
        ISNULL(
            ISNULL(
                FIRST_VALUE(bilirubin) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING),
                LAST_VALUE(bilirubin) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour ROWS BETWEEN 1 FOLLOWING AND UNBOUNDED FOLLOWING)
            ),
            (SELECT AVG(CAST(bilirubin AS FLOAT)) FROM dbo.mimic_sepsis_patient_state WHERE bilirubin IS NOT NULL)
        ) AS bilirubin,
        ISNULL(
            ISNULL(
                FIRST_VALUE(albumin) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING),
                LAST_VALUE(albumin) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour ROWS BETWEEN 1 FOLLOWING AND UNBOUNDED FOLLOWING)
            ),
            (SELECT AVG(CAST(albumin AS FLOAT)) FROM dbo.mimic_sepsis_patient_state WHERE albumin IS NOT NULL)
        ) AS albumin,
        ISNULL(
            ISNULL(
                FIRST_VALUE(lactate) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING),
                LAST_VALUE(lactate) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour ROWS BETWEEN 1 FOLLOWING AND UNBOUNDED FOLLOWING)
            ),
            (SELECT AVG(CAST(lactate AS FLOAT)) FROM dbo.mimic_sepsis_patient_state WHERE lactate IS NOT NULL)
        ) AS lactate,
        ISNULL(
            ISNULL(
                FIRST_VALUE(apache_score) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING),
                LAST_VALUE(apache_score) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour ROWS BETWEEN 1 FOLLOWING AND UNBOUNDED FOLLOWING)
            ),
            (SELECT AVG(CAST(apache_score AS FLOAT)) FROM dbo.mimic_sepsis_patient_state WHERE apache_score IS NOT NULL)
        ) AS apache_score,
        ISNULL(
            ISNULL(
                FIRST_VALUE(gcs_score) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING),
                LAST_VALUE(gcs_score) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour ROWS BETWEEN 1 FOLLOWING AND UNBOUNDED FOLLOWING)
            ),
            (SELECT AVG(CAST(gcs_score AS FLOAT)) FROM dbo.mimic_sepsis_patient_state WHERE gcs_score IS NOT NULL)
        ) AS gcs_score,
        ISNULL(
            ISNULL(
                FIRST_VALUE(sofa_score) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING),
                LAST_VALUE(sofa_score) OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour ROWS BETWEEN 1 FOLLOWING AND UNBOUNDED FOLLOWING)
            ),
            (SELECT AVG(CAST(sofa_score AS FLOAT)) FROM dbo.mimic_sepsis_patient_state WHERE sofa_score IS NOT NULL)
        ) AS sofa_score,
        is_ventilated,
        is_on_rrt,
        hospital_expire_flag,
        icu_los_days,
        sepsis_flag
    FROM dbo.mimic_sepsis_patient_state
)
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
FROM filled_data fd
WHERE dbo.mimic_sepsis_patient_state.subject_id = fd.subject_id
  AND dbo.mimic_sepsis_patient_state.stay_id = fd.stay_id
  AND dbo.mimic_sepsis_patient_state.state_hour = fd.state_hour;

PRINT '第二步完成：前向填补 + 后向填补 + 均值填补';

-- 第三步：验证数据质量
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
