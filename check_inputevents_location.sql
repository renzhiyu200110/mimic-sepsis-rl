-- 检查inputevents表的位置和字段
PRINT '========== 检查inputevents表 ==========';

-- 检查ICU schema中的inputevents
PRINT '检查 ICU.inputevents:';
SELECT COLUMN_NAME, DATA_TYPE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'ICU' AND TABLE_NAME = 'inputevents'
ORDER BY ORDINAL_POSITION;

-- 检查Derived schema中的inputevents
PRINT '检查 Derived.inputevents:';
SELECT COLUMN_NAME, DATA_TYPE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'Derived' AND TABLE_NAME = 'inputevents'
ORDER BY ORDINAL_POSITION;

-- 查看ICU.inputevents的样本数据
PRINT '========== ICU.inputevents 样本数据 ==========';
SELECT TOP 5 * FROM ICU.inputevents;

-- 查看数据统计
PRINT '========== ICU.inputevents 数据统计 ==========';
SELECT 
    COUNT(*) AS total_records,
    COUNT(DISTINCT stay_id) AS unique_stays,
    MIN(starttime) AS min_time,
    MAX(starttime) AS max_time
FROM ICU.inputevents;
