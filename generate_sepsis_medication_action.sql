-- ============================================================================
-- 脓毒症患者药物行动表生成脚本
-- 功能：生成脓毒症患者的小时级别药物使用和液体输入时间序列
-- ============================================================================

-- 删除旧表
IF OBJECT_ID('dbo.mimic_sepsis_patient_action', 'U') IS NOT NULL
    DROP TABLE dbo.mimic_sepsis_patient_action;

-- 创建表
CREATE TABLE dbo.mimic_sepsis_patient_action (
    subject_id INT NOT NULL,
    stay_id INT NOT NULL,
    hadm_id INT,
    action_hour INT NOT NULL,
    action_time DATETIME NOT NULL,
    norepinephrine FLOAT,
    epinephrine FLOAT,
    phenylephrine FLOAT,
    dopamine FLOAT,
    vasopressin FLOAT,
    norepinephrine_equivalent FLOAT,
    fluid_input FLOAT,
    is_on_vasopressor INT,
    PRIMARY KEY (subject_id, stay_id, action_hour)
);

-- 插入数据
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
patient_hours AS (
    SELECT 
        sp.subject_id,
        sp.stay_id,
        sp.hadm_id,
        -- 将 icu_intime 对齐到小时
        DATEADD(HOUR, DATEDIFF(HOUR, 0, sp.icu_intime), 0) AS aligned_intime,
        DATEADD(HOUR, DATEDIFF(HOUR, 0, sp.icu_outtime), 0) AS aligned_outtime
    FROM sepsis_patients sp
),
patient_hours_expanded AS (
    SELECT 
        ph.subject_id,
        ph.stay_id,
        ph.hadm_id,
        DATEDIFF(HOUR, ph.aligned_intime, DATEADD(HOUR, hours.hour_num, ph.aligned_intime)) AS action_hour,
        DATEADD(HOUR, hours.hour_num, ph.aligned_intime) AS action_time
    FROM patient_hours ph
    CROSS JOIN (
        SELECT TOP 1000 ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1 AS hour_num
        FROM master..spt_values
    ) hours
    WHERE DATEADD(HOUR, hours.hour_num, ph.aligned_intime) <= ph.aligned_outtime
),
nor_agg AS (
    SELECT 
        sp.stay_id,
        DATEADD(HOUR, DATEDIFF(HOUR, 0, nor.starttime), 0) AS action_time,
        AVG(CAST(nor.vaso_rate AS FLOAT)) AS avg_norepinephrine
    FROM sepsis_patients sp
    INNER JOIN Derived.medication_norepinephrine nor ON sp.stay_id = nor.stay_id
    WHERE nor.starttime >= sp.icu_intime AND nor.endtime <= sp.icu_outtime
    GROUP BY sp.stay_id, DATEADD(HOUR, DATEDIFF(HOUR, 0, nor.starttime), 0)
),
epi_agg AS (
    SELECT 
        sp.stay_id,
        DATEADD(HOUR, DATEDIFF(HOUR, 0, epi.starttime), 0) AS action_time,
        AVG(CAST(epi.vaso_rate AS FLOAT)) AS avg_epinephrine
    FROM sepsis_patients sp
    INNER JOIN Derived.medication_epinephrine epi ON sp.stay_id = epi.stay_id
    WHERE epi.starttime >= sp.icu_intime AND epi.endtime <= sp.icu_outtime
    GROUP BY sp.stay_id, DATEADD(HOUR, DATEDIFF(HOUR, 0, epi.starttime), 0)
),
phe_agg AS (
    SELECT 
        sp.stay_id,
        DATEADD(HOUR, DATEDIFF(HOUR, 0, phe.starttime), 0) AS action_time,
        AVG(CAST(phe.vaso_rate AS FLOAT)) AS avg_phenylephrine
    FROM sepsis_patients sp
    INNER JOIN Derived.medication_phenylephrine phe ON sp.stay_id = phe.stay_id
    WHERE phe.starttime >= sp.icu_intime AND phe.endtime <= sp.icu_outtime
    GROUP BY sp.stay_id, DATEADD(HOUR, DATEDIFF(HOUR, 0, phe.starttime), 0)
),
dop_agg AS (
    SELECT 
        sp.stay_id,
        DATEADD(HOUR, DATEDIFF(HOUR, 0, dop.starttime), 0) AS action_time,
        AVG(CAST(dop.vaso_rate AS FLOAT)) AS avg_dopamine
    FROM sepsis_patients sp
    INNER JOIN Derived.medication_dopamine dop ON sp.stay_id = dop.stay_id
    WHERE dop.starttime >= sp.icu_intime AND dop.endtime <= sp.icu_outtime
    GROUP BY sp.stay_id, DATEADD(HOUR, DATEDIFF(HOUR, 0, dop.starttime), 0)
),
vas_agg AS (
    SELECT 
        sp.stay_id,
        DATEADD(HOUR, DATEDIFF(HOUR, 0, vas.vaso_start), 0) AS action_time,
        AVG(CAST(vas.vaso_rate AS FLOAT)) AS avg_vasopressin
    FROM sepsis_patients sp
    INNER JOIN Derived.medication_vasopressin vas ON sp.stay_id = vas.stay_id
    WHERE vas.vaso_start >= sp.icu_intime AND vas.vaso_end <= sp.icu_outtime
    GROUP BY sp.stay_id, DATEADD(HOUR, DATEDIFF(HOUR, 0, vas.vaso_start), 0)
),
fluid_agg AS (
    SELECT 
        ie.stay_id,
        DATEADD(HOUR, DATEDIFF(HOUR, 0, ie.starttime), 0) AS action_time,
        SUM(CAST(ie.amount AS FLOAT)) AS total_fluid_input
    FROM sepsis_patients sp
    INNER JOIN ICU.inputevents ie ON sp.stay_id = ie.stay_id
    WHERE ie.starttime >= sp.icu_intime AND ie.starttime <= sp.icu_outtime
    GROUP BY ie.stay_id, DATEADD(HOUR, DATEDIFF(HOUR, 0, ie.starttime), 0)
)
INSERT INTO dbo.mimic_sepsis_patient_action
SELECT 
    ph.subject_id,
    ph.stay_id,
    ph.hadm_id,
    ph.action_hour,
    ph.action_time,
    ISNULL(nor.avg_norepinephrine, 0) AS norepinephrine,
    ISNULL(epi.avg_epinephrine, 0) AS epinephrine,
    ISNULL(phe.avg_phenylephrine, 0) AS phenylephrine,
    ISNULL(dop.avg_dopamine, 0) AS dopamine,
    ISNULL(vas.avg_vasopressin, 0) AS vasopressin,
    ISNULL(nor.avg_norepinephrine, 0) 
    + ISNULL(epi.avg_epinephrine, 0)
    + ISNULL(phe.avg_phenylephrine, 0) / 10.0
    + ISNULL(dop.avg_dopamine, 0) / 100.0
    + ISNULL(vas.avg_vasopressin, 0) * 2.5 AS norepinephrine_equivalent,
    ISNULL(fluid.total_fluid_input, 0) AS fluid_input,
    CASE 
        WHEN ISNULL(nor.avg_norepinephrine, 0) > 0 
          OR ISNULL(epi.avg_epinephrine, 0) > 0
          OR ISNULL(phe.avg_phenylephrine, 0) > 0
          OR ISNULL(dop.avg_dopamine, 0) > 0
          OR ISNULL(vas.avg_vasopressin, 0) > 0
        THEN 1 
        ELSE 0 
    END AS is_on_vasopressor
FROM patient_hours_expanded ph
LEFT JOIN nor_agg nor ON ph.stay_id = nor.stay_id AND ph.action_time = nor.action_time
LEFT JOIN epi_agg epi ON ph.stay_id = epi.stay_id AND ph.action_time = epi.action_time
LEFT JOIN phe_agg phe ON ph.stay_id = phe.stay_id AND ph.action_time = phe.action_time
LEFT JOIN dop_agg dop ON ph.stay_id = dop.stay_id AND ph.action_time = dop.action_time
LEFT JOIN vas_agg vas ON ph.stay_id = vas.stay_id AND ph.action_time = vas.action_time
LEFT JOIN fluid_agg fluid ON ph.stay_id = fluid.stay_id AND ph.action_time = fluid.action_time;

-- 创建索引
CREATE INDEX idx_subject_stay ON dbo.mimic_sepsis_patient_action(subject_id, stay_id);
CREATE INDEX idx_action_time ON dbo.mimic_sepsis_patient_action(action_time);
CREATE INDEX idx_is_on_vasopressor ON dbo.mimic_sepsis_patient_action(is_on_vasopressor);

-- 验证
SELECT 
    COUNT(*) AS total_records,
    COUNT(DISTINCT subject_id) AS patient_count,
    COUNT(DISTINCT stay_id) AS stay_count,
    SUM(CASE WHEN is_on_vasopressor = 1 THEN 1 ELSE 0 END) AS vasopressor_records
FROM dbo.mimic_sepsis_patient_action;
