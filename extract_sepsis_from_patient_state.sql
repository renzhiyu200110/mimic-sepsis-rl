-- ============================================================================
-- 从 mimic_patient_state 表中提取脓毒症患者数据
-- 功能：基于 Derived.sepsis_sepsis3 表，从已生成的 mimic_patient_state 表中
--       提取脓毒症患者的数据，生成新的脓毒症患者状态表
-- 数据来源：mimic_patient_state（已生成的通用患者状态表）
-- 脓毒症患者统计：
--   - 总脓毒症ICU住院记录：33,979
--   - 脓毒症患者数：26,048
--   - 脓毒症患者死亡率：15.65%
-- ============================================================================

-- 第一步：删除旧表（如果存在）
IF OBJECT_ID('dbo.mimic_sepsis_patient_state', 'U') IS NOT NULL
    DROP TABLE dbo.mimic_sepsis_patient_state;

-- 第二步：创建脓毒症患者状态表结构
CREATE TABLE dbo.mimic_sepsis_patient_state (
    subject_id INT NOT NULL,
    stay_id INT NOT NULL,
    hadm_id INT,
    state_hour INT NOT NULL,
    state_time DATETIME NOT NULL,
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
    wbc FLOAT,
    hemoglobin FLOAT,
    platelet FLOAT,
    sodium FLOAT,
    potassium FLOAT,
    chloride FLOAT,
    bicarbonate FLOAT,
    creatinine FLOAT,
    bun FLOAT,
    bilirubin FLOAT,
    albumin FLOAT,
    lactate FLOAT,
    apache_score INT,
    gcs_score INT,
    sofa_score INT,
    is_ventilated INT,
    is_on_rrt INT,
    hospital_expire_flag INT,
    icu_los_days FLOAT,
    sepsis_flag INT DEFAULT 1,
    PRIMARY KEY (subject_id, stay_id, state_hour)
);

-- 第三步：从 mimic_patient_state 表中提取脓毒症患者数据
-- 添加 sepsis_flag 标记和 hadm_id 字段
INSERT INTO dbo.mimic_sepsis_patient_state
SELECT 
    ps.subject_id,
    ps.stay_id,
    d.hadm_id,
    ps.state_hour,
    ps.state_time,
    ps.age,
    ps.gender,
    ps.heart_rate,
    ps.systolic_bp,
    ps.diastolic_bp,
    ps.mean_bp,
    ps.respiratory_rate,
    ps.temperature,
    ps.spo2,
    ps.ph,
    ps.pao2,
    ps.paco2,
    ps.fio2,
    ps.pao2_fio2_ratio,
    ps.wbc,
    ps.hemoglobin,
    ps.platelet,
    ps.sodium,
    ps.potassium,
    ps.chloride,
    ps.bicarbonate,
    ps.creatinine,
    ps.bun,
    ps.bilirubin,
    ps.albumin,
    ps.lactate,
    ps.apache_score,
    ps.gcs_score,
    ps.sofa_score,
    ps.is_ventilated,
    ps.is_on_rrt,
    ps.hospital_expire_flag,
    ps.icu_los_days,
    1 AS sepsis_flag
FROM 
    dbo.mimic_patient_state ps
    INNER JOIN Derived.icustay_detail d ON ps.subject_id = d.subject_id AND ps.stay_id = d.stay_id
    INNER JOIN Derived.sepsis_sepsis3 s ON ps.stay_id = s.stay_id;

PRINT '第三步完成：从 mimic_patient_state 提取脓毒症患者数据';
SELECT COUNT(*) AS total_records FROM dbo.mimic_sepsis_patient_state;

-- 第四步：创建索引以提高查询性能
CREATE INDEX idx_subject_stay ON dbo.mimic_sepsis_patient_state(subject_id, stay_id);
CREATE INDEX idx_state_time ON dbo.mimic_sepsis_patient_state(state_time);
CREATE INDEX idx_state_hour ON dbo.mimic_sepsis_patient_state(state_hour);
CREATE INDEX idx_sepsis_flag ON dbo.mimic_sepsis_patient_state(sepsis_flag);
CREATE INDEX idx_hadm_id ON dbo.mimic_sepsis_patient_state(hadm_id);

PRINT '第四步完成：创建索引';

-- 第五步：验证数据质量
PRINT '========== 脓毒症患者状态表数据质量验证 ==========';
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
    '脓毒症住院数',
    COUNT(DISTINCT hadm_id)
FROM dbo.mimic_sepsis_patient_state
UNION ALL
SELECT 
    '平均每个患者的记录数',
    ROUND(CAST(COUNT(*) AS FLOAT) / NULLIF(COUNT(DISTINCT subject_id), 0), 2)
FROM dbo.mimic_sepsis_patient_state
UNION ALL
SELECT 
    '生命体征缺失比例 (%)',
    ROUND(100.0 * SUM(CASE WHEN heart_rate IS NULL THEN 1 ELSE 0 END) / NULLIF(COUNT(*), 0), 2)
FROM dbo.mimic_sepsis_patient_state
UNION ALL
SELECT 
    '血气分析缺失比例 (%)',
    ROUND(100.0 * SUM(CASE WHEN ph IS NULL THEN 1 ELSE 0 END) / NULLIF(COUNT(*), 0), 2)
FROM dbo.mimic_sepsis_patient_state
UNION ALL
SELECT 
    '脓毒症患者死亡率 (%)',
    ROUND(100.0 * SUM(CASE WHEN hospital_expire_flag = 1 THEN 1 ELSE 0 END) / NULLIF(COUNT(DISTINCT subject_id), 0), 2)
FROM dbo.mimic_sepsis_patient_state;

-- 第五步：显示样本数据
PRINT '========== 样本数据 ==========';
SELECT TOP 10 
    subject_id, stay_id, hadm_id, state_hour, age, gender,
    heart_rate, systolic_bp, respiratory_rate, temperature,
    ph, pao2, apache_score, sofa_score,
    is_ventilated, is_on_rrt, hospital_expire_flag, sepsis_flag
FROM dbo.mimic_sepsis_patient_state
ORDER BY subject_id, stay_id, state_hour;

-- 第六步：对比统计 - 脓毒症患者 vs 所有患者
PRINT '========== 对比统计：脓毒症患者 vs 所有患者 ==========';
SELECT 
    '总记录数' AS metric,
    (SELECT COUNT(*) FROM dbo.mimic_patient_state) AS all_patients,
    (SELECT COUNT(*) FROM dbo.mimic_sepsis_patient_state) AS sepsis_patients,
    ROUND(100.0 * (SELECT COUNT(*) FROM dbo.mimic_sepsis_patient_state) / NULLIF((SELECT COUNT(*) FROM dbo.mimic_patient_state), 0), 2) AS sepsis_percentage
UNION ALL
SELECT 
    '患者数',
    (SELECT COUNT(DISTINCT subject_id) FROM dbo.mimic_patient_state),
    (SELECT COUNT(DISTINCT subject_id) FROM dbo.mimic_sepsis_patient_state),
    ROUND(100.0 * (SELECT COUNT(DISTINCT subject_id) FROM dbo.mimic_sepsis_patient_state) / NULLIF((SELECT COUNT(DISTINCT subject_id) FROM dbo.mimic_patient_state), 0), 2)
UNION ALL
SELECT 
    'ICU住院数',
    (SELECT COUNT(DISTINCT stay_id) FROM dbo.mimic_patient_state),
    (SELECT COUNT(DISTINCT stay_id) FROM dbo.mimic_sepsis_patient_state),
    ROUND(100.0 * (SELECT COUNT(DISTINCT stay_id) FROM dbo.mimic_sepsis_patient_state) / NULLIF((SELECT COUNT(DISTINCT stay_id) FROM dbo.mimic_patient_state), 0), 2);

PRINT '========== 执行完成 ==========';
