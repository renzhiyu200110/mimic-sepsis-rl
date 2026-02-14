-- ============================================================================
-- 清理无药物数据的脓毒症患者记录
-- 功能：
--   1. 找出5个药物表中都没有数据的stay_id
--   2. 从mimic_sepsis_patient_state表删除这些stay_id的行
--   3. 从mimic_sepsis_patient_action表删除这些stay_id的行
-- ============================================================================

-- 第一步：创建临时表，存储5个药物表中都没有数据的stay_id
PRINT '第一步：识别无药物数据的stay_id';

CREATE TABLE #empty_medication_stays (
    stay_id INT PRIMARY KEY
);

-- 找出在5个药物表中都没有数据的stay_id
INSERT INTO #empty_medication_stays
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

-- 显示找到的无药物数据的stay_id数量
SELECT COUNT(*) AS empty_medication_stays_count FROM #empty_medication_stays;

-- 显示样本数据
PRINT '无药物数据的stay_id样本（前20条）：';
SELECT TOP 20 stay_id FROM #empty_medication_stays;

-- 第二步：从mimic_sepsis_patient_state表删除无药物数据的记录
PRINT '第二步：从mimic_sepsis_patient_state表删除无药物数据的记录';

DECLARE @deleted_state_count INT;

DELETE FROM dbo.mimic_sepsis_patient_state
WHERE stay_id IN (SELECT stay_id FROM #empty_medication_stays);

SET @deleted_state_count = @@ROWCOUNT;

PRINT '从mimic_sepsis_patient_state表删除了 ' + CAST(@deleted_state_count AS VARCHAR) + ' 条记录';

-- 第三步：从mimic_sepsis_patient_action表删除无药物数据的记录
PRINT '第三步：从mimic_sepsis_patient_action表删除无药物数据的记录';

DECLARE @deleted_action_count INT;

DELETE FROM dbo.mimic_sepsis_patient_action
WHERE stay_id IN (SELECT stay_id FROM #empty_medication_stays);

SET @deleted_action_count = @@ROWCOUNT;

PRINT '从mimic_sepsis_patient_action表删除了 ' + CAST(@deleted_action_count AS VARCHAR) + ' 条记录';

-- 第四步：验证删除结果
PRINT '========== 删除结果验证 ==========';

SELECT 
    '无药物数据的stay_id总数' AS metric,
    COUNT(*) AS value
FROM #empty_medication_stays
UNION ALL
SELECT 
    'mimic_sepsis_patient_state删除的记录数',
    @deleted_state_count
UNION ALL
SELECT 
    'mimic_sepsis_patient_action删除的记录数',
    @deleted_action_count
UNION ALL
SELECT 
    'mimic_sepsis_patient_state剩余记录数',
    COUNT(*)
FROM dbo.mimic_sepsis_patient_state
UNION ALL
SELECT 
    'mimic_sepsis_patient_action剩余记录数',
    COUNT(*)
FROM dbo.mimic_sepsis_patient_action
UNION ALL
SELECT 
    'mimic_sepsis_patient_state剩余stay_id数',
    COUNT(DISTINCT stay_id)
FROM dbo.mimic_sepsis_patient_state
UNION ALL
SELECT 
    'mimic_sepsis_patient_action剩余stay_id数',
    COUNT(DISTINCT stay_id)
FROM dbo.mimic_sepsis_patient_action;

-- 第五步：验证删除后的数据一致性
PRINT '========== 数据一致性验证 ==========';

-- 检查是否还有无药物数据的stay_id
DECLARE @remaining_empty INT;

SELECT @remaining_empty = COUNT(DISTINCT sp.stay_id)
FROM dbo.mimic_sepsis_patient_state sp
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

IF @remaining_empty = 0
    PRINT '✓ 验证通过：mimic_sepsis_patient_state中所有stay_id都有药物数据'
ELSE
    PRINT '✗ 验证失败：mimic_sepsis_patient_state中还有 ' + CAST(@remaining_empty AS VARCHAR) + ' 个stay_id无药物数据';

SELECT @remaining_empty = COUNT(DISTINCT sp.stay_id)
FROM dbo.mimic_sepsis_patient_action sp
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

IF @remaining_empty = 0
    PRINT '✓ 验证通过：mimic_sepsis_patient_action中所有stay_id都有药物数据'
ELSE
    PRINT '✗ 验证失败：mimic_sepsis_patient_action中还有 ' + CAST(@remaining_empty AS VARCHAR) + ' 个stay_id无药物数据';

-- 第六步：显示各药物表的stay_id覆盖情况
PRINT '========== 各药物表的stay_id覆盖情况 ==========';

SELECT 
    '去甲肾上腺素' AS drug_name,
    COUNT(DISTINCT stay_id) AS stay_id_count
FROM Derived.medication_norepinephrine
UNION ALL
SELECT 
    '肾上腺素',
    COUNT(DISTINCT stay_id)
FROM Derived.medication_epinephrine
UNION ALL
SELECT 
    '去氧肾上腺素',
    COUNT(DISTINCT stay_id)
FROM Derived.medication_phenylephrine
UNION ALL
SELECT 
    '多巴胺',
    COUNT(DISTINCT stay_id)
FROM Derived.medication_dopamine
UNION ALL
SELECT 
    '血管加压素',
    COUNT(DISTINCT stay_id)
FROM Derived.medication_vasopressin
UNION ALL
SELECT 
    '所有药物的并集',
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
) t;

-- 清理临时表
DROP TABLE #empty_medication_stays;

PRINT '========== 执行完成 ==========';
