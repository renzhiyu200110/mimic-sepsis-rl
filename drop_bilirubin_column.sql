-- ============================================================================
-- 删除 mimic_sepsis_patient_state 表的 bilirubin 列
-- ============================================================================

-- 第一步：检查列是否存在
IF EXISTS (
    SELECT 1 
    FROM INFORMATION_SCHEMA.COLUMNS 
    WHERE TABLE_NAME = 'mimic_sepsis_patient_state' 
    AND COLUMN_NAME = 'bilirubin'
)
BEGIN
    -- 第二步：删除列
    ALTER TABLE dbo.mimic_sepsis_patient_state
    DROP COLUMN bilirubin;
    
    PRINT '成功删除 bilirubin 列';
END
ELSE
BEGIN
    PRINT 'bilirubin 列不存在，无需删除';
END

-- 第三步：验证列是否已删除
PRINT '========== 验证结果 ==========';
SELECT 
    COLUMN_NAME,
    DATA_TYPE,
    IS_NULLABLE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_NAME = 'mimic_sepsis_patient_state'
ORDER BY ORDINAL_POSITION;

PRINT '========== 执行完成 ==========';
