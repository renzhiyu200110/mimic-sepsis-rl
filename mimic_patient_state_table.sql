-- ============================================================================
-- MIMIC-IV 患者状态表生成脚本
-- 功能：创建包含患者ID、状态时间、人口统计学信息、生命体征、实验室检查、
--       临床评分和治疗干预的综合患者状态表
-- ============================================================================

-- 第一步：创建临时表用于数据整合
-- 这个表将包含所有必需的患者信息

IF OBJECT_ID('mimic_patient_state', 'U') IS NOT NULL
    DROP TABLE mimic_patient_state;

-- 创建主状态表
CREATE TABLE mimic_patient_state (
    -- 患者标识
    subject_id INT NOT NULL,
    stay_id INT NOT NULL,
    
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
    
    PRIMARY KEY (subject_id, stay_id, state_hour)
);

-- 第二步：插入数据
-- 使用MIMIC-IV的各个概念表进行数据融合

INSERT INTO mimic_patient_state
SELECT 
    -- 患者标识
    d.subject_id,
    d.stay_id,
    
    -- 计算状态小时数（从ICU入院开始）
    DATEDIFF(HOUR, d.icu_intime, vs.charttime) AS state_hour,
    vs.charttime AS state_time,
    
    -- 患者基础信息
    d.admission_age AS age,
    d.gender,
    
    -- 生命体征
    vs.heart_rate,
    vs.sbp AS systolic_bp,
    vs.dbp AS diastolic_bp,
    vs.mbp AS mean_bp,
    vs.resp_rate AS respiratory_rate,
    vs.temperature,
    vs.spo2,
    
    -- 血气分析
    bg.ph,
    bg.po2 AS pao2,
    bg.pco2,
    bg.fio2,
    bg.pao2fio2ratio AS pao2_fio2_ratio,
    
    -- 血常规
    cbc.wbc,
    cbc.hemoglobin,
    cbc.platelet,
    
    -- 电解质和肾功能
    ch.sodium,
    ch.potassium,
    ch.chloride,
    ch.bicarbonate,
    ch.creatinine,
    ch.bun,
    
    -- 肝功能和其他
    ch.bilirubin,
    ch.albumin,
    bg.lactate,
    
    -- 临床评分
    ap.apsiii AS apache_score,
    gcs.gcs_score,
    sf.sofa_24hours AS sofa_score,
    
    -- 治疗干介标志
    CASE WHEN vent.stay_id IS NOT NULL THEN 1 ELSE 0 END AS is_ventilated,
    CASE WHEN rrt.stay_id IS NOT NULL THEN 1 ELSE 0 END AS is_on_rrt,
    
    -- 患者预后
    d.hospital_expire_flag,
    d.los_icu AS icu_los_days

FROM 
    -- 基础表：ICU住院详情
    Derived.icustay_detail d
    
    -- 生命体征
    LEFT JOIN Derived.measurement_vital_sign vs 
        ON d.stay_id = vs.stay_id
        AND vs.charttime >= d.icu_intime 
        AND vs.charttime <= d.icu_outtime
    
    -- 血气分析
    LEFT JOIN Derived.measurement_bg bg
        ON d.subject_id = bg.subject_id
        AND bg.charttime >= d.icu_intime 
        AND bg.charttime <= d.icu_outtime
        AND ABS(DATEDIFF(MINUTE, vs.charttime, bg.charttime)) <= 60  -- 匹配时间窗口
    
    -- 血常规
    LEFT JOIN Derived.measurement_complete_blood_count cbc
        ON d.subject_id = cbc.subject_id
        AND cbc.charttime >= d.icu_intime 
        AND cbc.charttime <= d.icu_outtime
        AND ABS(DATEDIFF(MINUTE, vs.charttime, cbc.charttime)) <= 120
    
    -- 生化检查
    LEFT JOIN Derived.measurement_chemistry ch
        ON d.subject_id = ch.subject_id
        AND ch.charttime >= d.icu_intime 
        AND ch.charttime <= d.icu_outtime
        AND ABS(DATEDIFF(MINUTE, vs.charttime, ch.charttime)) <= 120
    
    -- APACHE评分
    LEFT JOIN Derived.score_apsiii ap
        ON d.stay_id = ap.stay_id
    
    -- GCS评分
    LEFT JOIN Derived.measurement_gcs gcs
        ON d.stay_id = gcs.stay_id
        AND gcs.charttime >= d.icu_intime 
        AND gcs.charttime <= d.icu_outtime
        AND ABS(DATEDIFF(MINUTE, vs.charttime, gcs.charttime)) <= 60
    
    -- SOFA评分
    LEFT JOIN Derived.score_sofa sf
        ON d.stay_id = sf.stay_id
        AND sf.starttime >= d.icu_intime 
        AND sf.starttime <= d.icu_outtime
        AND ABS(DATEDIFF(HOUR, vs.charttime, sf.starttime)) <= 1
    
    -- 机械通气
    LEFT JOIN Derived.treatment_ventilation vent
        ON d.stay_id = vent.stay_id
        AND vent.starttime <= vs.charttime
        AND (vent.endtime IS NULL OR vent.endtime >= vs.charttime)
    
    -- 肾脏替代治疗
    LEFT JOIN Derived.treatment_rrt rrt
        ON d.stay_id = rrt.stay_id
        AND rrt.charttime >= d.icu_intime 
        AND rrt.charttime <= d.icu_outtime
        AND ABS(DATEDIFF(MINUTE, vs.charttime, rrt.charttime)) <= 120

WHERE 
    -- 只包含有生命体征数据的记录
    vs.charttime IS NOT NULL
    -- 排除ICU住院时间过短的患者（< 6小时）
    AND DATEDIFF(HOUR, d.icu_intime, d.icu_outtime) >= 6
    -- 排除年龄异常的患者
    AND d.admission_age >= 18 
    AND d.admission_age <= 120;

-- 第三步：处理缺失值
-- 使用前向填充和后向填充策略

-- 创建临时表用于缺失值填补
WITH ranked_data AS (
    SELECT 
        *,
        ROW_NUMBER() OVER (PARTITION BY subject_id, stay_id ORDER BY state_hour) AS rn
    FROM mimic_patient_state
)
UPDATE mimic_patient_state
SET 
    -- 生命体征的缺失值填补（使用同患者的前一个值）
    heart_rate = ISNULL(heart_rate, 
        (SELECT TOP 1 heart_rate 
         FROM mimic_patient_state t2 
         WHERE t2.subject_id = mimic_patient_state.subject_id 
         AND t2.stay_id = mimic_patient_state.stay_id
         AND t2.state_hour < mimic_patient_state.state_hour
         AND t2.heart_rate IS NOT NULL
         ORDER BY t2.state_hour DESC)),
    
    systolic_bp = ISNULL(systolic_bp,
        (SELECT TOP 1 systolic_bp 
         FROM mimic_patient_state t2 
         WHERE t2.subject_id = mimic_patient_state.subject_id 
         AND t2.stay_id = mimic_patient_state.stay_id
         AND t2.state_hour < mimic_patient_state.state_hour
         AND t2.systolic_bp IS NOT NULL
         ORDER BY t2.state_hour DESC)),
    
    diastolic_bp = ISNULL(diastolic_bp,
        (SELECT TOP 1 diastolic_bp 
         FROM mimic_patient_state t2 
         WHERE t2.subject_id = mimic_patient_state.subject_id 
         AND t2.stay_id = mimic_patient_state.stay_id
         AND t2.state_hour < mimic_patient_state.state_hour
         AND t2.diastolic_bp IS NOT NULL
         ORDER BY t2.state_hour DESC)),
    
    mean_bp = ISNULL(mean_bp,
        (SELECT TOP 1 mean_bp 
         FROM mimic_patient_state t2 
         WHERE t2.subject_id = mimic_patient_state.subject_id 
         AND t2.stay_id = mimic_patient_state.stay_id
         AND t2.state_hour < mimic_patient_state.state_hour
         AND t2.mean_bp IS NOT NULL
         ORDER BY t2.state_hour DESC)),
    
    respiratory_rate = ISNULL(respiratory_rate,
        (SELECT TOP 1 respiratory_rate 
         FROM mimic_patient_state t2 
         WHERE t2.subject_id = mimic_patient_state.subject_id 
         AND t2.stay_id = mimic_patient_state.stay_id
         AND t2.state_hour < mimic_patient_state.state_hour
         AND t2.respiratory_rate IS NOT NULL
         ORDER BY t2.state_hour DESC)),
    
    temperature = ISNULL(temperature,
        (SELECT TOP 1 temperature 
         FROM mimic_patient_state t2 
         WHERE t2.subject_id = mimic_patient_state.subject_id 
         AND t2.stay_id = mimic_patient_state.stay_id
         AND t2.state_hour < mimic_patient_state.state_hour
         AND t2.temperature IS NOT NULL
         ORDER BY t2.state_hour DESC)),
    
    spo2 = ISNULL(spo2,
        (SELECT TOP 1 spo2 
         FROM mimic_patient_state t2 
         WHERE t2.subject_id = mimic_patient_state.subject_id 
         AND t2.stay_id = mimic_patient_state.stay_id
         AND t2.state_hour < mimic_patient_state.state_hour
         AND t2.spo2 IS NOT NULL
         ORDER BY t2.state_hour DESC))
WHERE 
    heart_rate IS NULL 
    OR systolic_bp IS NULL 
    OR diastolic_bp IS NULL 
    OR mean_bp IS NULL 
    OR respiratory_rate IS NULL 
    OR temperature IS NULL 
    OR spo2 IS NULL;

-- 第四步：对于仍然存在的缺失值，使用均值填补
-- 计算每个患者的生命体征均值
WITH vital_means AS (
    SELECT 
        subject_id,
        stay_id,
        AVG(heart_rate) AS avg_hr,
        AVG(systolic_bp) AS avg_sbp,
        AVG(diastolic_bp) AS avg_dbp,
        AVG(mean_bp) AS avg_map,
        AVG(respiratory_rate) AS avg_rr,
        AVG(temperature) AS avg_temp,
        AVG(spo2) AS avg_spo2,
        AVG(ph) AS avg_ph,
        AVG(pao2) AS avg_pao2,
        AVG(paco2) AS avg_paco2,
        AVG(fio2) AS avg_fio2,
        AVG(wbc) AS avg_wbc,
        AVG(hemoglobin) AS avg_hgb,
        AVG(platelet) AS avg_plt,
        AVG(sodium) AS avg_na,
        AVG(potassium) AS avg_k,
        AVG(chloride) AS avg_cl,
        AVG(bicarbonate) AS avg_hco3,
        AVG(creatinine) AS avg_creat,
        AVG(bun) AS avg_bun,
        AVG(bilirubin) AS avg_bili,
        AVG(albumin) AS avg_alb,
        AVG(lactate) AS avg_lac
    FROM mimic_patient_state
    GROUP BY subject_id, stay_id
)
UPDATE mimic_patient_state
SET 
    heart_rate = ISNULL(heart_rate, vm.avg_hr),
    systolic_bp = ISNULL(systolic_bp, vm.avg_sbp),
    diastolic_bp = ISNULL(diastolic_bp, vm.avg_dbp),
    mean_bp = ISNULL(mean_bp, vm.avg_map),
    respiratory_rate = ISNULL(respiratory_rate, vm.avg_rr),
    temperature = ISNULL(temperature, vm.avg_temp),
    spo2 = ISNULL(spo2, vm.avg_spo2),
    ph = ISNULL(ph, vm.avg_ph),
    pao2 = ISNULL(pao2, vm.avg_pao2),
    paco2 = ISNULL(paco2, vm.avg_paco2),
    fio2 = ISNULL(fio2, vm.avg_fio2),
    wbc = ISNULL(wbc, vm.avg_wbc),
    hemoglobin = ISNULL(hemoglobin, vm.avg_hgb),
    platelet = ISNULL(platelet, vm.avg_plt),
    sodium = ISNULL(sodium, vm.avg_na),
    potassium = ISNULL(potassium, vm.avg_k),
    chloride = ISNULL(chloride, vm.avg_cl),
    bicarbonate = ISNULL(bicarbonate, vm.avg_hco3),
    creatinine = ISNULL(creatinine, vm.avg_creat),
    bun = ISNULL(bun, vm.avg_bun),
    bilirubin = ISNULL(bilirubin, vm.avg_bili),
    albumin = ISNULL(albumin, vm.avg_alb),
    lactate = ISNULL(lactate, vm.avg_lac)
FROM vital_means vm
WHERE 
    mimic_patient_state.subject_id = vm.subject_id
    AND mimic_patient_state.stay_id = vm.stay_id;

-- 第五步：对于临床评分的缺失值，使用全局均值填补
UPDATE mimic_patient_state
SET 
    apache_score = ISNULL(apache_score, (SELECT AVG(apache_score) FROM mimic_patient_state WHERE apache_score IS NOT NULL)),
    gcs_score = ISNULL(gcs_score, (SELECT AVG(gcs_score) FROM mimic_patient_state WHERE gcs_score IS NOT NULL)),
    sofa_score = ISNULL(sofa_score, (SELECT AVG(sofa_score) FROM mimic_patient_state WHERE sofa_score IS NOT NULL))
WHERE 
    apache_score IS NULL 
    OR gcs_score IS NULL 
    OR sofa_score IS NULL;

-- 第六步：创建索引以提高查询性能
CREATE INDEX idx_subject_stay ON mimic_patient_state(subject_id, stay_id);
CREATE INDEX idx_state_time ON mimic_patient_state(state_time);
CREATE INDEX idx_state_hour ON mimic_patient_state(state_hour);

-- 第七步：验证数据质量
SELECT 
    '总记录数' AS metric,
    COUNT(*) AS value
FROM mimic_patient_state
UNION ALL
SELECT 
    '患者数',
    COUNT(DISTINCT subject_id)
FROM mimic_patient_state
UNION ALL
SELECT 
    'ICU住院数',
    COUNT(DISTINCT stay_id)
FROM mimic_patient_state
UNION ALL
SELECT 
    '缺失值比例 (%)',
    ROUND(100.0 * SUM(CASE WHEN heart_rate IS NULL THEN 1 ELSE 0 END) / COUNT(*), 2)
FROM mimic_patient_state;

-- 显示表结构和样本数据
SELECT TOP 10 * FROM mimic_patient_state;
