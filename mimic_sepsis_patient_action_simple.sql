-- ============================================================================
-- 脓毒症患者药物和液体输入状态表生成脚本（简化版）
-- 功能：
--   1. 计算去甲肾上腺素等效剂量(NEE)
--   2. 统计患者输入的液体量
--   3. 按小时聚合数据
--
-- NEE公式：
--   NEE = Norepinephrine × 1.0
--       + Epinephrine × 1.0
--       + Phenylephrine × (1/10)
--       + Dopamine × (1/100)
--       + Vasopressin × 2.5
--       + Metaraminol × (1/8)        [不存在，设为0]
--       + Angiotensin_II × 10        [不存在，设为0]
-- ============================================================================

-- 第一步：删除旧表（如果存在）
IF OBJECT_ID('dbo.mimic_sepsis_patient_action', 'U') IS NOT NULL
    DROP TABLE dbo.mimic_sepsis_patient_action;

-- 第二步：创建脓毒症患者药物和液体输入状态表
CREATE TABLE dbo.mimic_sepsis_patient_action (
    subject_id INT NOT NULL,
    stay_id INT NOT NULL,
    hadm_id INT,
    action_hour INT NOT NULL,
    action_time DATETIME NOT NULL,
    
    -- 去甲肾上腺素等效剂量(mcg/kg/min)
    norepinephrine_equivalent FLOAT,
    
    -- 液体输入量(mL)
    fluid_input FLOAT,
    
    PRIMARY KEY (subject_id, stay_id, action_hour)
);

PRINT '第一步完成：创建表结构';

-- 第三步：插入数据 - 从脓毒症患者开始
-- 先获取脓毒症患者的基本信息和时间范围
WITH sepsis_patients AS (
    SELECT DISTINCT
        s.subject_id,
        s.stay_id,
        d.hadm_id,
        d.icu_intime,
        d.icu_outtime
    FROM Derived.sepsis_sepsis3 s
    INNER JOIN Derived.icustay_detail d ON s.stay_id = d.stay_id
),
-- 生成每个脓毒症患者的小时时间序列
patient_hours AS (
    SELECT 
        sp.subject_id,
        sp.stay_id,
        sp.hadm_id,
        DATEDIFF(HOUR, sp.icu_intime, DATEADD(HOUR, hours.hour_num, sp.icu_intime)) AS action_hour,
        DATEADD(HOUR, hours.hour_num, sp.icu_intime) AS action_time
    FROM sepsis_patients sp
    CROSS JOIN (
        SELECT TOP 1000 ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1 AS hour_num
        FROM master..spt_values
    ) hours
    WHERE DATEADD(HOUR, hours.hour_num, sp.icu_intime) <= sp.icu_outtime
),
-- 聚合去甲肾上腺素
nor_agg AS (
    SELECT 
        sp.stay_id,
        DATEADD(HOUR, DATEDIFF(HOUR, 0, nor.starttime), 0) AS action_time,
        AVG(CAST(nor.vaso_rate AS FLOAT)) AS avg_norepinephrine
    FROM sepsis_patients sp
    INNER JOIN Derived.medication_norepinephrine nor ON sp.stay_id = nor.stay_id
    WHERE nor.starttime >= sp.icu_intime AND nor.starttime <= sp.icu_outtime
    GROUP BY sp.stay_id, DATEADD(HOUR, DATEDIFF(HOUR, 0, nor.starttime), 0)
),
-- 聚合肾上腺素
epi_agg AS (
    SELECT 
        sp.stay_id,
        DATEADD(HOUR, DATEDIFF(HOUR, 0, epi.starttime), 0) AS action_time,
        AVG(CAST(epi.vaso_rate AS FLOAT)) AS avg_epinephrine
    FROM sepsis_patients sp
    INNER JOIN Derived.medication_epinephrine epi ON sp.stay_id = epi.stay_id
    WHERE epi.starttime >= sp.icu_intime AND epi.starttime <= sp.icu_outtime
    GROUP BY sp.stay_id, DATEADD(HOUR, DATEDIFF(HOUR, 0, epi.starttime), 0)
),
-- 聚合去氧肾上腺素
phe_agg AS (
    SELECT 
        sp.stay_id,
        DATEADD(HOUR, DATEDIFF(HOUR, 0, phe.starttime), 0) AS action_time,
        AVG(CAST(phe.vaso_rate AS FLOAT)) AS avg_phenylephrine
    FROM sepsis_patients sp
    INNER JOIN Derived.medication_phenylephrine phe ON sp.stay_id = phe.stay_id
    WHERE phe.starttime >= sp.icu_intime AND phe.starttime <= sp.icu_outtime
    GROUP BY sp.stay_id, DATEADD(HOUR, DATEDIFF(HOUR, 0, phe.starttime), 0)
),
-- 聚合多巴胺
dop_agg AS (
    SELECT 
        sp.stay_id,
        DATEADD(HOUR, DATEDIFF(HOUR, 0, dop.starttime), 0) AS action_time,
        AVG(CAST(dop.vaso_rate AS FLOAT)) AS avg_dopamine
    FROM sepsis_patients sp
    INNER JOIN Derived.medication_dopamine dop ON sp.stay_id = dop.stay_id
    WHERE dop.starttime >= sp.icu_intime AND dop.starttime <= sp.icu_outtime
    GROUP BY sp.stay_id, DATEADD(HOUR, DATEDIFF(HOUR, 0, dop.starttime), 0)
),
-- 聚合血管加压素
vas_agg AS (
    SELECT 
        sp.stay_id,
        DATEADD(HOUR, DATEDIFF(HOUR, 0, vas.starttime), 0) AS action_time,
        AVG(CAST(vas.vaso_rate AS FLOAT)) AS avg_vasopressin
    FROM sepsis_patients sp
    INNER JOIN Derived.medication_vasopressin vas ON sp.stay_id = vas.stay_id
    WHERE vas.starttime >= sp.icu_intime AND vas.starttime <= sp.icu_outtime
    GROUP BY sp.stay_id, DATEADD(HOUR, DATEDIFF(HOUR, 0, vas.starttime), 0)
),
-- 聚合液体输入
fluid_agg AS (
    SELECT 
        sp.stay_id,
        DATEADD(HOUR, DATEDIFF(HOUR, 0, ie.starttime), 0) AS action_time,
        SUM(CAST(ie.amount AS FLOAT)) AS total_fluid_input
    FROM sepsis_patients sp
    INNER JOIN Derived.inputevents ie ON sp.stay_id = ie.stay_id
    WHERE ie.starttime >= sp.icu_intime AND ie.starttime <= sp.icu_outtime
    GROUP BY sp.stay_id, DATEADD(HOUR, DATEDIFF(HOUR, 0, ie.starttime), 0)
)
INSERT INTO dbo.mimic_sepsis_patient_action
SELECT 
    ph.subject_id,
    ph.stay_id,
    ph.hadm_id,
    ph.action_hour,
    ph.action_time,
    -- 计算去甲肾上腺素等效剂量
    ISNULL(nor.avg_norepinephrine, 0) * 1.0
    + ISNULL(epi.avg_epinephrine, 0) * 1.0
    + ISNULL(phe.avg_phenylephrine, 0) / 10.0
    + ISNULL(dop.avg_dopamine, 0) / 100.0
    + ISNULL(vas.avg_vasopressin, 0) * 2.5
    AS norepinephrine_equivalent,
    ISNULL(fluid.total_fluid_input, 0) AS fluid_input
FROM patient_hours ph
LEFT JOIN nor_agg nor ON ph.stay_id = nor.stay_id AND ph.action_time = nor.action_time
LEFT JOIN epi_agg epi ON ph.stay_id = epi.stay_id AND ph.action_time = epi.action_time
LEFT JOIN phe_agg phe ON ph.stay_id = phe.stay_id AND ph.action_time = phe.action_time
LEFT JOIN dop_agg dop ON ph.stay_id = dop.stay_id AND ph.action_time = dop.action_time
LEFT JOIN vas_agg vas ON ph.stay_id = vas.stay_id AND ph.action_time = vas.action_time
LEFT JOIN fluid_agg fluid ON ph.stay_id = fluid.stay_id AND ph.action_time = fluid.action_time;

PRINT '第二步完成：插入NEE和液体数据';
SELECT COUNT(*) AS total_records FROM dbo.mimic_sepsis_patient_action;

-- 第四步：创建索引以提高查询性能
CREATE INDEX idx_subject_stay ON dbo.mimic_sepsis_patient_action(subject_id, stay_id);
CREATE INDEX idx_action_time ON dbo.mimic_sepsis_patient_action(action_time);
CREATE INDEX idx_action_hour ON dbo.mimic_sepsis_patient_action(action_hour);

PRINT '第三步完成：创建索引';

-- 第五步：验证数据质量
PRINT '========== 数据质量验证 ==========';
SELECT 
    '总记录数' AS metric,
    COUNT(*) AS value
FROM dbo.mimic_sepsis_patient_action
UNION ALL
SELECT 
    '脓毒症患者数',
    COUNT(DISTINCT subject_id)
FROM dbo.mimic_sepsis_patient_action
UNION ALL
SELECT 
    '脓毒症ICU住院数',
    COUNT(DISTINCT stay_id)
FROM dbo.mimic_sepsis_patient_action
UNION ALL
SELECT 
    '使用血管活性药物的记录数',
    SUM(CASE WHEN norepinephrine_equivalent > 0 THEN 1 ELSE 0 END)
FROM dbo.mimic_sepsis_patient_action
UNION ALL
SELECT 
    '使用血管活性药物的比例 (%)',
    ROUND(100.0 * SUM(CASE WHEN norepinephrine_equivalent > 0 THEN 1 ELSE 0 END) / NULLIF(COUNT(*), 0), 2)
FROM dbo.mimic_sepsis_patient_action
UNION ALL
SELECT 
    '平均NEE (mcg/kg/min)',
    ROUND(AVG(CAST(norepinephrine_equivalent AS FLOAT)), 2)
FROM dbo.mimic_sepsis_patient_action
WHERE norepinephrine_equivalent > 0
UNION ALL
SELECT 
    '平均液体输入量 (mL)',
    ROUND(AVG(CAST(fluid_input AS FLOAT)), 2)
FROM dbo.mimic_sepsis_patient_action
WHERE fluid_input > 0;

-- 第六步：显示样本数据
PRINT '========== 样本数据（前10条记录）==========';
SELECT TOP 10 
    subject_id, stay_id, action_hour, action_time,
    norepinephrine_equivalent,
    fluid_input
FROM dbo.mimic_sepsis_patient_action
WHERE norepinephrine_equivalent > 0 OR fluid_input > 0
ORDER BY subject_id, stay_id, action_hour;

PRINT '========== 执行完成 ==========';
