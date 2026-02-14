-- ============================================================================
-- 测试时间对齐修复效果
-- 测试 stay_id: 37510196
-- ============================================================================

-- 1. 查看该患者的基本信息
SELECT 
    stay_id,
    icu_intime,
    icu_outtime,
    DATEADD(HOUR, DATEDIFF(HOUR, 0, icu_intime), 0) AS aligned_intime,
    DATEADD(HOUR, DATEDIFF(HOUR, 0, icu_outtime), 0) AS aligned_outtime
FROM Derived.icustay_detail
WHERE stay_id = 37510196;

-- 2. 查看该患者的dopamine原始数据
SELECT 
    stay_id,
    vaso_rate,
    starttime,
    endtime,
    DATEADD(HOUR, DATEDIFF(HOUR, 0, starttime), 0) AS aligned_starttime
FROM Derived.medication_dopamine
WHERE stay_id = 37510196
ORDER BY starttime;

-- 3. 测试修复后的patient_hours生成逻辑
WITH sepsis_patients AS (
    SELECT DISTINCT
        s.subject_id,
        s.stay_id,
        d.hadm_id,
        d.icu_intime,
        d.icu_outtime
    FROM Derived.sepsis_sepsis3 s
    INNER JOIN Derived.icustay_detail d ON s.stay_id = d.stay_id
    WHERE s.stay_id = 37510196
),
patient_hours AS (
    SELECT 
        sp.subject_id,
        sp.stay_id,
        sp.hadm_id,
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
)
SELECT TOP 10
    action_hour,
    action_time
FROM patient_hours_expanded
ORDER BY action_hour;

-- 4. 测试dopamine聚合逻辑
WITH sepsis_patients AS (
    SELECT DISTINCT
        s.subject_id,
        s.stay_id,
        d.hadm_id,
        d.icu_intime,
        d.icu_outtime
    FROM Derived.sepsis_sepsis3 s
    INNER JOIN Derived.icustay_detail d ON s.stay_id = d.stay_id
    WHERE s.stay_id = 37510196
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
)
SELECT 
    stay_id,
    action_time,
    avg_dopamine
FROM dop_agg
ORDER BY action_time;

-- 5. 测试完整的JOIN逻辑（前10小时）
WITH sepsis_patients AS (
    SELECT DISTINCT
        s.subject_id,
        s.stay_id,
        d.hadm_id,
        d.icu_intime,
        d.icu_outtime
    FROM Derived.sepsis_sepsis3 s
    INNER JOIN Derived.icustay_detail d ON s.stay_id = d.stay_id
    WHERE s.stay_id = 37510196
),
patient_hours AS (
    SELECT 
        sp.subject_id,
        sp.stay_id,
        sp.hadm_id,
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
dop_agg AS (
    SELECT 
        sp.stay_id,
        DATEADD(HOUR, DATEDIFF(HOUR, 0, dop.starttime), 0) AS action_time,
        AVG(CAST(dop.vaso_rate AS FLOAT)) AS avg_dopamine
    FROM sepsis_patients sp
    INNER JOIN Derived.medication_dopamine dop ON sp.stay_id = dop.stay_id
    WHERE dop.starttime >= sp.icu_intime AND dop.endtime <= sp.icu_outtime
    GROUP BY sp.stay_id, DATEADD(HOUR, DATEDIFF(HOUR, 0, dop.starttime), 0)
)
SELECT 
    ph.action_hour,
    ph.action_time,
    ISNULL(dop.avg_dopamine, 0) AS dopamine
FROM patient_hours_expanded ph
LEFT JOIN dop_agg dop ON ph.stay_id = dop.stay_id AND ph.action_time = dop.action_time
WHERE ph.action_hour < 10
ORDER BY ph.action_hour;
