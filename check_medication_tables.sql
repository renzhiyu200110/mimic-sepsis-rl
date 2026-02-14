-- 检查药物表的列名
PRINT '========== 检查药物表的列名 ==========';

-- 检查去甲肾上腺素表
PRINT '去甲肾上腺素表 (medication_norepinephrine):';
SELECT COLUMN_NAME, DATA_TYPE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'Derived' AND TABLE_NAME = 'medication_norepinephrine'
ORDER BY ORDINAL_POSITION;

-- 检查肾上腺素表
PRINT '肾上腺素表 (medication_epinephrine):';
SELECT COLUMN_NAME, DATA_TYPE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'Derived' AND TABLE_NAME = 'medication_epinephrine'
ORDER BY ORDINAL_POSITION;

-- 检查去氧肾上腺素表
PRINT '去氧肾上腺素表 (medication_phenylephrine):';
SELECT COLUMN_NAME, DATA_TYPE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'Derived' AND TABLE_NAME = 'medication_phenylephrine'
ORDER BY ORDINAL_POSITION;

-- 检查多巴胺表
PRINT '多巴胺表 (medication_dopamine):';
SELECT COLUMN_NAME, DATA_TYPE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'Derived' AND TABLE_NAME = 'medication_dopamine'
ORDER BY ORDINAL_POSITION;

-- 检查血管加压素表
PRINT '血管加压素表 (medication_vasopressin):';
SELECT COLUMN_NAME, DATA_TYPE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'Derived' AND TABLE_NAME = 'medication_vasopressin'
ORDER BY ORDINAL_POSITION;

-- 检查液体输入表
PRINT '液体输入表 (inputevents):';
SELECT COLUMN_NAME, DATA_TYPE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'Derived' AND TABLE_NAME = 'inputevents'
ORDER BY ORDINAL_POSITION;
