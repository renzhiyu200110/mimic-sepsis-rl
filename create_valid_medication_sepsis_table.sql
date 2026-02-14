-- ============================================================================
-- 创建有药物数据且有状态数据的脓毒症患者表
-- 功能：生成包含5个药物表中有数据且mimic_sepsis_patient_state中有数据的脓毒症患者stay_id的表
-- ============================================================================

-- 删除旧表（如果存在）
IF OBJECT_ID('dbo.valid_medication_sepsis_id', 'U') IS NOT NULL
    DROP TABLE dbo.valid_medication_sepsis_id;

-- 创建表
CREATE TABLE dbo.valid_medication_sepsis_id (
    stay_id INT PRIMARY KEY
);

-- 插入有药物数据且有状态数据的脓毒症患者stay_id
INSERT INTO dbo.valid_medication_sepsis_id
SELECT DISTINCT sp.stay_id
FROM Derived.sepsis_sepsis3 sp
WHERE sp.stay_id IN (
    -- 5个药物表中至少有一个有数据
    SELECT DISTINCT stay_id FROM Derived.medication_norepinephrine
    UNION
    SELECT DISTINCT stay_id FROM Derived.medication_epinephrine
    UNION
    SELECT DISTINCT stay_id FROM Derived.medication_phenylephrine
    UNION
    SELECT DISTINCT stay_id FROM Derived.medication_dopamine
    UNION
    SELECT DISTINCT stay_id FROM Derived.medication_vasopressin
)
AND sp.stay_id IN (
    -- 且在mimic_sepsis_patient_state中有数据
    SELECT DISTINCT stay_id FROM dbo.mimic_sepsis_patient_state
);

-- 显示统计信息
PRINT '========== 有药物数据且有状态数据的脓毒症患者统计 ==========';
SELECT 
    COUNT(*) AS valid_medication_sepsis_count
FROM dbo.valid_medication_sepsis_id;

-- 显示样本数据
PRINT '========== 样本数据（前20条）==========';
SELECT TOP 20 stay_id FROM dbo.valid_medication_sepsis_id;

-- 显示详细统计
PRINT '========== 详细统计 ==========';
SELECT 
    '有药物数据且有状态数据的脓毒症stay_id总数' AS metric,
    COUNT(*) AS value
FROM dbo.valid_medication_sepsis_id
UNION ALL
SELECT 
    '脓毒症患者总数',
    COUNT(DISTINCT stay_id)
FROM Derived.sepsis_sepsis3
UNION ALL
SELECT 
    '有药物数据的脓毒症患者数',
    COUNT(DISTINCT stay_id)
FROM (
    SELECT stay_id FROM Derived.medication_norepinephrine
    UNION
    SELECT stay_id FROM Derived.medication_epinephrine
    UNION
    SELECT stay_id FROM Derived.medication_phenylephrine
    UNION
    SELECT stay_id FROM Derived.medication_dopamine
    UNION
    SELECT stay_id FROM Derived.medication_vasopressin
) t
UNION ALL
SELECT 
    'mimic_sepsis_patient_state中的stay_id数',
    COUNT(DISTINCT stay_id)
FROM dbo.mimic_sepsis_patient_state
UNION ALL
SELECT 
    '有药物数据且有状态数据的脓毒症患者占比(%)',
    ROUND(100.0 * COUNT(*) / (SELECT COUNT(DISTINCT stay_id) FROM Derived.sepsis_sepsis3), 2)
FROM dbo.valid_medication_sepsis_id;

PRINT '========== 执行完成 ==========';
