-- 简化诊断脚本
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
    '至少有一种药物含量>0的记录数',
    SUM(CASE WHEN norepinephrine > 0 OR epinephrine > 0 OR phenylephrine > 0 
             OR dopamine > 0 OR vasopressin > 0 THEN 1 ELSE 0 END)
FROM dbo.mimic_sepsis_patient_action;

PRINT '========== 第二步：找出药物含量全为0的stay_id ==========';

SELECT TOP 20
    stay_id,
    COUNT(*) AS zero_medication_hours
FROM dbo.mimic_sepsis_patient_action
WHERE norepinephrine = 0 AND epinephrine = 0 AND phenylephrine = 0 
  AND dopamine = 0 AND vasopressin = 0
GROUP BY stay_id
ORDER BY zero_medication_hours DESC;

PRINT '========== 第三步：检查这些stay_id在药物表中是否有数据 ==========';

-- 取一个药物含量为0的stay_id
DECLARE @sample_stay_id INT;
SELECT TOP 1 @sample_stay_id = stay_id 
FROM dbo.mimic_sepsis_patient_action
WHERE norepinephrine = 0 AND epinephrine = 0 AND phenylephrine = 0 
  AND dopamine = 0 AND vasopressin = 0;

PRINT '样本stay_id: ' + CAST(@sample_stay_id AS VARCHAR);

PRINT '该stay_id在各药物表中的记录数：';
SELECT 
    '去甲肾上腺素' AS table_name,
    COUNT(*) AS record_count
FROM Derived.medication_norepinephrine
WHERE stay_id = @sample_stay_id
UNION ALL
SELECT 
    '肾上腺素',
    COUNT(*)
FROM Derived.medication_epinephrine
WHERE stay_id = @sample_stay_id
UNION ALL
SELECT 
    '去氧肾上腺素',
    COUNT(*)
FROM Derived.medication_phenylephrine
WHERE stay_id = @sample_stay_id
UNION ALL
SELECT 
    '多巴胺',
    COUNT(*)
FROM Derived.medication_dopamine
WHERE stay_id = @sample_stay_id
UNION ALL
SELECT 
    '血管加压素',
    COUNT(*)
FROM Derived.medication_vasopressin
WHERE stay_id = @sample_stay_id;

PRINT '========== 第四步：检查ICU住院时间范围 ==========';

SELECT 
    @sample_stay_id AS stay_id,
    icu_intime,
    icu_outtime,
    DATEDIFF(HOUR, icu_intime, icu_outtime) AS icu_hours
FROM Derived.icustay_detail
WHERE stay_id = @sample_stay_id;

PRINT '========== 第五步：检查药物表中的时间范围 ==========';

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

PRINT '========== 第六步：检查action表中的数据 ==========';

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

PRINT '========== 诊断完成 ==========';
