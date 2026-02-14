-- ============================================================================
-- MIMIC-IV 脓毒症患者状态表生成脚本
-- 功能：基于 Derived.sepsis_sepsis3 表，为脓毒症患者创建综合状态表
-- 数据来源：以 sepsis_sepsis3.stay_id 为准
-- 脓毒症患者统计：
--   - 总脓毒症ICU住院记录：33,979
--   - 脓毒症患者数：26,048
--   - 脓毒症患者死亡率：15.65%
-- ============================================================================

-- 第一步：删除旧表（如果存在）
IF OBJECT_ID('dbo.mimic_sepsis_patient_state', 'U') IS NOT NULL
    DROP TABLE dbo.mimic_sepsis_patient_state;

-- 创建脓毒症患者状态表
CREATE TABLE dbo.mimic_sepsis_patient_state (
    -- 患者标识
    subject_id INT NOT NULL,
    stay_id INT NOT NULL,
    hadm_id INT,
    
    -- 状态时间（以小时为单位，从ICU入院开始）
    state_hour INT NOT NULL,
    state_time DATETIME NOT NULL,
    
    -- 患者基础信息
    age INT,
    gender VARCHAR(10),
    
    -- 生命体征（共7个指标）
    heart_rate FLOAT,
    systolic_bp FLOAT,
    diastolic_bp FLOAT,
    mean_bp FLOAT,
    respiratory_rate FLOAT,
    temperature FLOAT,
    spo2 FLOAT,
    
    -- 实验室检查（共16个指标）
    -- 血气分析
    ph FLOAT,
    pao2 FLOAT,
    paco2 FLOAT,
    fio2 FLOAT,
    pao2_fio2_ratio FLOAT,
    
    -- 血常规
    wbc FLOAT,
    hemoglobin FLOAT,
    platelet FLOAT,
    
    -- 电解质和肾功能
    sodium FLOAT,
    potassium FLOAT,
    chloride FLOAT,
    bicarbonate FLOAT,
    creatinine FLOAT,
    bun FLOAT,
    
    -- 肝功能和其他
    bilirubin FLOAT,
    albumin FLOAT,
    lactate FLOAT,
    
    -- 临床评分（共3个）
    apache_score INT,
    gcs_score INT,
    sofa_score INT,
    
    -- 治疗干预标志
    is_ventilated INT,  -- 1: 是, 0: 否
    is_on_rrt INT,      -- 1: 是, 0: 否
    
    -- 患者预后
    hospital_expire_flag INT,
    icu_los_days FLOAT,
    
    -- 脓毒症相关信息
    sepsis_flag INT DEFAULT 1,  -- 标记为脓毒症患者
    
    PRIMARY KEY (subject_id, stay_id, state_hour)
);

-- 第二步：插入数据 - 从生命体征表开始，先聚合每小时的数据
-- 只包含 sepsis_sepsis3 表中的患者
INSERT INTO dbo.mimic_sepsis_patient_state (
    subject_id, stay_id, hadm_id, state_hour, state_time, age, gender,
    heart_rate, systolic_bp, diastolic_bp, mean_bp, respiratory_rate, temperature, spo2,
    hospital_expire_flag, icu_los_days, sepsis_flag
)
SELECT 
    d.subject_id,
    d.stay_id,
    d.hadm_id,
    DATEDIFF(HOUR, d.icu_intime, vs_agg.state_time) AS state_hour,
    vs_agg.state_time,
    d.admission_age AS age,
    d.gender,
    vs_agg.avg_heart_rate,
    vs_agg.avg_sbp,
    vs_agg.avg_dbp,
    vs_agg.avg_mbp,
    vs_agg.avg_resp_rate,
    vs_agg.avg_temperature,
    vs_agg.avg_spo2,
    d.hospital_expire_flag,
    d.los_icu AS icu_los_days,
    1 AS sepsis_flag
FROM 
    Derived.icustay_detail d
    -- 只选择脓毒症患者
    INNER JOIN Derived.sepsis_sepsis3 s ON d.stay_id = s.stay_id
    INNER JOIN (
        -- 聚合每小时的生命体征数据
        SELECT 
            subject_id,
            stay_id,
            DATEADD(HOUR, DATEDIFF(HOUR, 0, charttime), 0) AS state_time,
            AVG(CAST(heart_rate AS FLOAT)) AS avg_heart_rate,
            AVG(CAST(sbp AS FLOAT)) AS avg_sbp,
            AVG(CAST(dbp AS FLOAT)) AS avg_dbp,
            AVG(CAST(mbp AS FLOAT)) AS avg_mbp,
            AVG(CAST(resp_rate AS FLOAT)) AS avg_resp_rate,
            AVG(CAST(temperature AS FLOAT)) AS avg_temperature,
            AVG(CAST(spo2 AS FLOAT)) AS avg_spo2
        FROM Derived.measurement_vital_sign
        GROUP BY subject_id, stay_id, DATEADD(HOUR, DATEDIFF(HOUR, 0, charttime), 0)
    ) vs_agg ON d.stay_id = vs_agg.stay_id
        AND vs_agg.state_time >= d.icu_intime 
        AND vs_agg.state_time <= d.icu_outtime
WHERE 
    DATEDIFF(HOUR, d.icu_intime, d.icu_outtime) >= 6;

PRINT '第二步完成：插入脓毒症患者生命体征数据';
SELECT COUNT(*) AS total_records FROM dbo.mimic_sepsis_patient_state;

-- 第三步：添加血气分析数据
UPDATE ps
SET 
    ph = bg_agg.avg_ph,
    pao2 = bg_agg.avg_pao2,
    paco2 = bg_agg.avg_paco2,
    fio2 = bg_agg.avg_fio2,
    pao2_fio2_ratio = bg_agg.avg_pao2fio2ratio,
    lactate = bg_agg.avg_lactate
FROM dbo.mimic_sepsis_patient_state ps
INNER JOIN Derived.icustay_detail d ON ps.subject_id = d.subject_id AND ps.stay_id = d.stay_id
INNER JOIN (
    SELECT 
        hadm_id,
        DATEADD(HOUR, DATEDIFF(HOUR, 0, charttime), 0) AS state_time,
        AVG(CAST(ph AS FLOAT)) AS avg_ph,
        AVG(CAST(po2 AS FLOAT)) AS avg_pao2,
        AVG(CAST(pco2 AS FLOAT)) AS avg_paco2,
        AVG(CAST(fio2 AS FLOAT)) AS avg_fio2,
        AVG(CAST(pao2fio2ratio AS FLOAT)) AS avg_pao2fio2ratio,
        AVG(CAST(lactate AS FLOAT)) AS avg_lactate
    FROM Derived.measurement_bg
    WHERE po2 IS NOT NULL
    GROUP BY hadm_id, DATEADD(HOUR, DATEDIFF(HOUR, 0, charttime), 0)
) bg_agg ON d.hadm_id = bg_agg.hadm_id AND ps.state_time = bg_agg.state_time;

PRINT '第三步完成：添加血气分析数据';

-- 第四步：添加血常规数据
UPDATE ps
SET 
    wbc = cbc_agg.avg_wbc,
    hemoglobin = cbc_agg.avg_hemoglobin,
    platelet = cbc_agg.avg_platelet
FROM dbo.mimic_sepsis_patient_state ps
INNER JOIN Derived.icustay_detail d ON ps.subject_id = d.subject_id AND ps.stay_id = d.stay_id
INNER JOIN (
    SELECT 
        hadm_id,
        DATEADD(HOUR, DATEDIFF(HOUR, 0, charttime), 0) AS state_time,
        AVG(CAST(wbc AS FLOAT)) AS avg_wbc,
        AVG(CAST(hemoglobin AS FLOAT)) AS avg_hemoglobin,
        AVG(CAST(platelet AS FLOAT)) AS avg_platelet
    FROM Derived.measurement_complete_blood_count
    WHERE wbc IS NOT NULL
    GROUP BY hadm_id, DATEADD(HOUR, DATEDIFF(HOUR, 0, charttime), 0)
) cbc_agg ON d.hadm_id = cbc_agg.hadm_id AND ps.state_time = cbc_agg.state_time;

PRINT '第四步完成：添加血常规数据';

-- 第五步：添加电解质和肾功能数据
UPDATE ps
SET 
    sodium = ch_agg.avg_sodium,
    potassium = ch_agg.avg_potassium,
    chloride = ch_agg.avg_chloride,
    bicarbonate = ch_agg.avg_bicarbonate,
    creatinine = ch_agg.avg_creatinine,
    bun = ch_agg.avg_bun,
    albumin = ch_agg.avg_albumin
FROM dbo.mimic_sepsis_patient_state ps
INNER JOIN Derived.icustay_detail d ON ps.subject_id = d.subject_id AND ps.stay_id = d.stay_id
INNER JOIN (
    SELECT 
        hadm_id,
        DATEADD(HOUR, DATEDIFF(HOUR, 0, charttime), 0) AS state_time,
        AVG(CAST(sodium AS FLOAT)) AS avg_sodium,
        AVG(CAST(potassium AS FLOAT)) AS avg_potassium,
        AVG(CAST(chloride AS FLOAT)) AS avg_chloride,
        AVG(CAST(bicarbonate AS FLOAT)) AS avg_bicarbonate,
        AVG(CAST(creatinine AS FLOAT)) AS avg_creatinine,
        AVG(CAST(bun AS FLOAT)) AS avg_bun,
        AVG(CAST(albumin AS FLOAT)) AS avg_albumin
    FROM Derived.measurement_chemistry
    WHERE sodium IS NOT NULL
    GROUP BY hadm_id, DATEADD(HOUR, DATEDIFF(HOUR, 0, charttime), 0)
) ch_agg ON d.hadm_id = ch_agg.hadm_id AND ps.state_time = ch_agg.state_time;

PRINT '第五步完成：添加电解质和肾功能数据';

-- 第六步：添加临床评分数据
UPDATE ps
SET 
    apache_score = ap.apsiii,
    sofa_score = sf.sofa_24hours
FROM dbo.mimic_sepsis_patient_state ps
INNER JOIN Derived.score_apsiii ap ON ps.stay_id = ap.stay_id
LEFT JOIN Derived.score_sofa sf ON ps.stay_id = sf.stay_id;

PRINT '第六步完成：添加临床评分数据';

-- 第七步：添加治疗干预标志
UPDATE ps
SET 
    is_ventilated = CASE 
        WHEN EXISTS (
            SELECT 1 FROM Derived.treatment_ventilation vent 
            WHERE vent.stay_id = ps.stay_id 
            AND vent.starttime <= ps.state_time 
            AND (vent.endtime IS NULL OR vent.endtime >= ps.state_time)
        ) THEN 1 
        ELSE 0 
    END,
    is_on_rrt = CASE 
        WHEN EXISTS (
            SELECT 1 FROM Derived.treatment_rrt rrt 
            WHERE rrt.stay_id = ps.stay_id 
            AND ABS(DATEDIFF(MINUTE, ps.state_time, rrt.charttime)) <= 120
        ) THEN 1 
        ELSE 0 
    END
FROM dbo.mimic_sepsis_patient_state ps;

PRINT '第七步完成：添加治疗干预标志';

-- 第八步：处理缺失值 - 患者级别的均值填补
WITH patient_means AS (
    SELECT 
        subject_id,
        stay_id,
        AVG(CAST(heart_rate AS FLOAT)) AS avg_hr,
        AVG(CAST(systolic_bp AS FLOAT)) AS avg_sbp,
        AVG(CAST(diastolic_bp AS FLOAT)) AS avg_dbp,
        AVG(CAST(mean_bp AS FLOAT)) AS avg_map,
        AVG(CAST(respiratory_rate AS FLOAT)) AS avg_rr,
        AVG(CAST(temperature AS FLOAT)) AS avg_temp,
        AVG(CAST(spo2 AS FLOAT)) AS avg_spo2,
        AVG(CAST(ph AS FLOAT)) AS avg_ph,
        AVG(CAST(pao2 AS FLOAT)) AS avg_pao2,
        AVG(CAST(paco2 AS FLOAT)) AS avg_paco2,
        AVG(CAST(fio2 AS FLOAT)) AS avg_fio2,
        AVG(CAST(wbc AS FLOAT)) AS avg_wbc,
        AVG(CAST(hemoglobin AS FLOAT)) AS avg_hgb,
        AVG(CAST(platelet AS FLOAT)) AS avg_plt,
        AVG(CAST(sodium AS FLOAT)) AS avg_na,
        AVG(CAST(potassium AS FLOAT)) AS avg_k,
        AVG(CAST(chloride AS FLOAT)) AS avg_cl,
        AVG(CAST(bicarbonate AS FLOAT)) AS avg_hco3,
        AVG(CAST(creatinine AS FLOAT)) AS avg_creat,
        AVG(CAST(bun AS FLOAT)) AS avg_bun,
        AVG(CAST(albumin AS FLOAT)) AS avg_alb,
        AVG(CAST(lactate AS FLOAT)) AS avg_lac
    FROM dbo.mimic_sepsis_patient_state
    GROUP BY subject_id, stay_id
)
UPDATE ps
SET 
    heart_rate = ISNULL(ps.heart_rate, pm.avg_hr),
    systolic_bp = ISNULL(ps.systolic_bp, pm.avg_sbp),
    diastolic_bp = ISNULL(ps.diastolic_bp, pm.avg_dbp),
    mean_bp = ISNULL(ps.mean_bp, pm.avg_map),
    respiratory_rate = ISNULL(ps.respiratory_rate, pm.avg_rr),
    temperature = ISNULL(ps.temperature, pm.avg_temp),
    spo2 = ISNULL(ps.spo2, pm.avg_spo2),
    ph = ISNULL(ps.ph, pm.avg_ph),
    pao2 = ISNULL(ps.pao2, pm.avg_pao2),
    paco2 = ISNULL(ps.paco2, pm.avg_paco2),
    fio2 = ISNULL(ps.fio2, pm.avg_fio2),
    wbc = ISNULL(ps.wbc, pm.avg_wbc),
    hemoglobin = ISNULL(ps.hemoglobin, pm.avg_hgb),
    platelet = ISNULL(ps.platelet, pm.avg_plt),
    sodium = ISNULL(ps.sodium, pm.avg_na),
    potassium = ISNULL(ps.potassium, pm.avg_k),
    chloride = ISNULL(ps.chloride, pm.avg_cl),
    bicarbonate = ISNULL(ps.bicarbonate, pm.avg_hco3),
    creatinine = ISNULL(ps.creatinine, pm.avg_creat),
    bun = ISNULL(ps.bun, pm.avg_bun),
    albumin = ISNULL(ps.albumin, pm.avg_alb),
    lactate = ISNULL(ps.lactate, pm.avg_lac)
FROM dbo.mimic_sepsis_patient_state ps
INNER JOIN patient_means pm ON ps.subject_id = pm.subject_id AND ps.stay_id = pm.stay_id;

PRINT '第八步完成：患者级别缺失值填补';

-- 第九步：对于临床评分的缺失值，使用全局均值填补
UPDATE dbo.mimic_sepsis_patient_state
SET 
    apache_score = ISNULL(apache_score, (SELECT AVG(CAST(apache_score AS FLOAT)) FROM dbo.mimic_sepsis_patient_state WHERE apache_score IS NOT NULL)),
    gcs_score = ISNULL(gcs_score, (SELECT AVG(CAST(gcs_score AS FLOAT)) FROM dbo.mimic_sepsis_patient_state WHERE gcs_score IS NOT NULL)),
    sofa_score = ISNULL(sofa_score, (SELECT AVG(CAST(sofa_score AS FLOAT)) FROM dbo.mimic_sepsis_patient_state WHERE sofa_score IS NOT NULL))
WHERE 
    apache_score IS NULL 
    OR gcs_score IS NULL 
    OR sofa_score IS NULL;

PRINT '第九步完成：临床评分全局缺失值填补';

-- 第十步：创建索引以提高查询性能
CREATE INDEX idx_subject_stay ON dbo.mimic_sepsis_patient_state(subject_id, stay_id);
CREATE INDEX idx_state_time ON dbo.mimic_sepsis_patient_state(state_time);
CREATE INDEX idx_state_hour ON dbo.mimic_sepsis_patient_state(state_hour);
CREATE INDEX idx_sepsis_flag ON dbo.mimic_sepsis_patient_state(sepsis_flag);

PRINT '第十步完成：创建索引';

-- 第十一步：验证数据质量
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

-- 显示样本数据
PRINT '========== 样本数据 ==========';
SELECT TOP 10 
    subject_id, stay_id, hadm_id, state_hour, age, gender,
    heart_rate, systolic_bp, respiratory_rate, temperature,
    ph, pao2, apache_score, sofa_score,
    is_ventilated, is_on_rrt, hospital_expire_flag, sepsis_flag
FROM dbo.mimic_sepsis_patient_state
ORDER BY subject_id, stay_id, state_hour;

PRINT '========== 执行完成 ==========';
