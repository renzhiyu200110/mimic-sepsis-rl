-- ============================================================================
-- 诊断mimic_sepsis_patient_action表中药物含量为0的原因
-- ============================================================================

PRINT '========== 第一步：统计药物含量为0的记录 ==========';

SELECT 
    '总记录数' AS metric,
    COUNT(*) AS value
FROM dbo.mimic_sepsis_patient_action
UNION ALL
SELECT 
    '药物含量全为0的记录数',
    SUM(CASE WHEN norepinephrine = 0 AND epinephrine = 0 AND phenylephrine = 0 
             AND dopamine = 0 AND vasopressin = 0 THEN 1 ELSE 0 END)
FROM dbo.mimic_sepsis_patient_action
UNION ALL
SELECT 
    '药物含量全为0的记录占比(%)',
    ROUND(100.0 * SUM(CASE WHEN norepinephrine = 0 AND epinephrine = 0 AND phenylephrine = 0 
                           AND dopamine = 0 AND vasopressin = 0 THEN 1 ELSE 0 END) / COUNT(*), 2)
FROM dbo.mimic_sepsis_patient_action
UNION ALL
SELECT 
    '至少有一种药物含量>0的记录数',
    SUM(CASE WHEN norepinephrine > 0 OR epinephrine > 0 OR phenylephrine > 0 
             OR dopamine > 0 OR vasopressin > 0 THEN 1 ELSE 0 END)
FROM dbo.mimic_sepsis_patient_action;

PRINT '========== 第二步：分析药物含量为0的stay_id ==========';

-- 找出所有药物含量都为0的stay_id
SELECT 
    stay_id,
    COUNT(*) AS zero_medication_hours,
    MIN(action_time) AS first_time,
    MAX(action_time) AS last_time
INTO #zero_medication_stays
FROM dbo.mimic_sepsis_patient_action
WHERE norepinephrine = 0 AND epinephrine = 0 AND phenylephrine = 0 
  AND dopamine = 0 AND vasopressin = 0
GROUP BY stay_id;

SELECT 
    '药物含量全为0的stay_id数' AS metric,
    COUNT(*) AS value
FROM #zero_medication_stays
UNION ALL
SELECT 
    '这些stay_id的平均零药物小时数',
    ROUND(AVG(CAST(zero_medication_hours AS FLOAT)), 2)
FROM #zero_medication_stays
UNION ALL
SELECT 
    '这些stay_id的最大零药物小时数',
    MAX(zero_medication_hours)
FROM #zero_medication_stays;

PRINT '========== 第三步：检查这些stay_id在药物表中是否真的有数据 ==========';

-- 检查药物含量为0的stay_id在各药物表中的数据
SELECT 
    '去甲肾上腺素表中的记录数' AS metric,
    COUNT(*) AS value
FROM Derived.medication_norepinephrine
WHERE stay_id IN (SELECT stay_id FROM #zero_medication_stays)
UNION ALL
SELECT 
    '肾上腺素表中的记录数',
    COUNT(*)
FROM Derived.medication_epinephrine
WHERE stay_id IN (SELECT stay_id FROM #zero_medication_stays)
UNION ALL
SELECT 
    '去氧肾上腺素表中的记录数',
    COUNT(*)
FROM Derived.medication_phenylephrine
WHERE stay_id IN (SELECT stay_id FROM #zero_medication_stays)
UNION ALL
SELECT 
    '多巴胺表中的记录数',
    COUNT(*)
FROM Derived.medication_dopamine
WHERE stay_id IN (SELECT stay_id FROM #zero_medication_stays)
UNION ALL
SELECT 
    '血管加压素表中的记录数',
    COUNT(*)
FROM Derived.medication_vasopressin
WHERE stay_id IN (SELECT stay_id FROM #zero_medication_stays);

PRINT '========== 第四步：检查时间范围是否匹配 ==========';

-- 检查药物表中的时间范围是否在ICU住院期间
SELECT TOP 10
    z.stay_id,
    d.icu_intime,
    d.icu_outtime,
    (SELECT MIN(starttime) FROM Derived.medication_norepinephrine WHERE stay_id = z.stay_id) AS nor_min_time,
    (SELECT MAX(endtime) FROM Derived.medication_norepinephrine WHERE stay_id = z.stay_id) AS nor_max_time,
    (SELECT COUNT(*) FROM Derived.medication_norepinephrine WHERE stay_id = z.stay_id) AS nor_count
FROM #zero_medication_stays z
INNER JOIN Derived.icustay_detail d ON z.stay_id = d.stay_id
WHERE (SELECT COUNT(*) FROM Derived.medication_norepinephrine WHERE stay_id = z.stay_id) > 0;

PRINT '========== 第五步：检查时间过滤条件 ==========';

-- 检查是否因为时间范围过滤导致数据被排除
SELECT TOP 10
    nor.stay_id,
    nor.starttime,
    nor.endtime,
    d.icu_intime,
    d.icu_outtime,
    CASE 
        WHEN nor.starttime >= d.icu_intime AND nor.endtime <= d.icu_outtime THEN '✓ 在范围内'
        WHEN nor.starttime < d.icu_intime THEN '✗ 开始时间早于入科'
        WHEN nor.endtime > d.icu_outtime THEN '✗ 结束时间晚于出科'
        ELSE '✗ 其他原因'
    END AS time_check
FROM Derived.medication_norepinephrine nor
INNER JOIN Derived.icustay_detail d ON nor.stay_id = d.stay_id
WHERE nor.stay_id IN (SELECT stay_id FROM #zero_medication_stays)
ORDER BY nor.stay_id, nor.starttime;

PRINT '========== 第六步：检查时间对齐是否正确 ==========';

-- 检查时间对齐后是否能匹配到patient_hours
SELECT TOP 10
    nor.stay_id,
    nor.starttime,
    DATEADD(HOUR, DATEDIFF(HOUR, 0, nor.starttime), 0) AS aligned_time,
    CASE 
        WHEN EXISTS (
            SELECT 1 FROM dbo.mimic_sepsis_patient_action pa
            WHERE pa.stay_id = nor.stay_id 
            AND pa.action_time = DATEADD(HOUR, DATEDIFF(HOUR, 0, nor.starttime), 0)
        ) THEN '✓ 能匹配到patient_hours'
        ELSE '✗ 无法匹配到patient_hours'
    END AS match_check
FROM Derived.medication_norepinephrine nor
WHERE nor.stay_id IN (SELECT stay_id FROM #zero_medication_stays)
ORDER BY nor.stay_id, nor.starttime;

PRINT '========== 第七步：检查LEFT JOIN是否正确关联 ==========';

-- 检查LEFT JOIN的关联情况
SELECT TOP 20
    pa.stay_id,
    pa.action_time,
    pa.norepinephrine,
    (SELECT COUNT(*) FROM Derived.medication_norepinephrine nor 
     WHERE nor.stay_id = pa.stay_id 
     AND DATEADD(HOUR, DATEDIFF(HOUR, 0, nor.starttime), 0) = pa.action_time) AS matching_nor_records
FROM dbo.mimic_sepsis_patient_action pa
WHERE pa.stay_id IN (SELECT stay_id FROM #zero_medication_stays)
AND pa.norepinephrine = 0
ORDER BY pa.stay_id, pa.action_time;

PRINT '========== 第八步：样本数据对比 ==========';

-- 显示一个具体的stay_id的详细对比
DECLARE @sample_stay_id INT;
SELECT TOP 1 @sample_stay_id = stay_id FROM #zero_medication_stays;

PRINT '样本stay_id: ' + CAST(@sample_stay_id AS VARCHAR);

PRINT '药物表中的数据：';
SELECT TOP 5
    'medication_norepinephrine' AS table_name,
    starttime,
    endtime,
    vaso_rate
FROM Derived.medication_norepinephrine
WHERE stay_id = @sample_stay_id
UNION ALL
SELECT 
    'medication_epinephrine',
    starttime,
    endtime,
    vaso_rate
FROM Derived.medication_epinephrine
WHERE stay_id = @sample_stay_id
UNION ALL
SELECT 
    'medication_phenylephrine',
    starttime,
    endtime,
    vaso_rate
FROM Derived.medication_phenylephrine
WHERE stay_id = @sample_stay_id
UNION ALL
SELECT 
    'medication_dopamine',
    starttime,
    endtime,
    vaso_rate
FROM Derived.medication_dopamine
WHERE stay_id = @sample_stay_id
UNION ALL
SELECT 
    'medication_vasopressin',
    vaso_start,
    vaso_end,
    vaso_rate
FROM Derived.medication_vasopressin
WHERE stay_id = @sample_stay_id
ORDER BY starttime;

PRINT 'mimic_sepsis_patient_action表中的数据：';
SELECT TOP 10
    action_time,
    norepinephrine,
    epinephrine,
    phenylephrine,
    dopamine,
    vasopressin
FROM dbo.mimic_sepsis_patient_action
WHERE stay_id = @sample_stay_id
ORDER BY action_time;

-- 清理临时表
DROP TABLE #zero_medication_stays;

PRINT '========== 诊断完成 ==========';
