-- ============================================================================
-- 检查 ICU.inputevents 表的列名
-- ============================================================================

-- 第一步：查看表的所有列
PRINT '========== ICU.inputevents 表的列名 ==========';
SELECT 
    COLUMN_NAME,
    DATA_TYPE,
    IS_NULLABLE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'ICU' AND TABLE_NAME = 'inputevents'
ORDER BY ORDINAL_POSITION;

-- 第二步：查看表的基本信息
PRINT '========== 表的基本统计 ==========';
SELECT 
    COUNT(*) AS total_records,
    COUNT(DISTINCT subject_id) AS unique_patients,
    COUNT(DISTINCT stay_id) AS unique_stays
FROM ICU.inputevents;

-- 第三步：查看样本数据
PRINT '========== 样本数据（前5条）==========';
SELECT TOP 5 *
FROM ICU.inputevents;

PRINT '========== 执行完成 ==========';
