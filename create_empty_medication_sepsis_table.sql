-- ============================================================================
-- 创建无药物数据的脓毒症患者表
-- 功能：生成包含5个药物表中都没有数据的脓毒症患者stay_id的表
-- ============================================================================

-- 删除旧表（如果存在）
IF OBJECT_ID('dbo.empty_medication_sepsis_id', 'U') IS NOT NULL
    DROP TABLE dbo.empty_medication_sepsis_id;

-- 创建表
CREATE TABLE dbo.empty_medication_sepsis_id (
    stay_id INT PRIMARY KEY
);

-- 插入无药物数据的脓毒症患者stay_id
INSERT INTO dbo.empty_medication_sepsis_id
SELECT DISTINCT sp.stay_id
FROM Derived.sepsis_sepsis3 sp
WHERE sp.stay_id NOT IN (
    SELECT DISTINCT stay_id FROM Derived.medication_norepinephrine
    UNION
    SELECT DISTINCT stay_id FROM Derived.medication_epinephrine
    UNION
    SELECT DISTINCT stay_id FROM Derived.medication_phenylephrine
    UNION
    SELECT DISTINCT stay_id FROM Derived.medication_dopamine
    UNION
    SELECT DISTINCT stay_id FROM Derived.medication_vasopressin
);

-- 显示统计信息
PRINT '========== 无药物数据的脓毒症患者统计 ==========';
SELECT 
    COUNT(*) AS empty_medication_sepsis_count
FROM dbo.empty_medication_sepsis_id;

-- 显示样本数据
PRINT '========== 样本数据（前20条）==========';
SELECT TOP 20 stay_id FROM dbo.empty_medication_sepsis_id;

-- 显示详细统计
PRINT '========== 详细统计 ==========';
SELECT 
    '无药物数据的脓毒症stay_id总数' AS metric,
    COUNT(*) AS value
FROM dbo.empty_medication_sepsis_id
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
    '无药物数据的脓毒症患者占比(%)',
    ROUND(100.0 * COUNT(*) / (SELECT COUNT(DISTINCT stay_id) FROM Derived.sepsis_sepsis3), 2)
FROM dbo.empty_medication_sepsis_id;

PRINT '========== 执行完成 ==========';
