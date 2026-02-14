-- ============================================================================
-- 查询 Derived schema 中所有存在的表
-- ============================================================================

-- 第一步：列出 Derived schema 中的所有表
PRINT '========== Derived Schema 中的所有表 ==========';
SELECT 
    TABLE_SCHEMA,
    TABLE_NAME,
    TABLE_TYPE
FROM INFORMATION_SCHEMA.TABLES
WHERE TABLE_SCHEMA = 'Derived'
ORDER BY TABLE_NAME;

-- 第二步：查询 Derived schema 中的表数量
PRINT '========== 表数量统计 ==========';
SELECT 
    COUNT(*) AS total_tables
FROM INFORMATION_SCHEMA.TABLES
WHERE TABLE_SCHEMA = 'Derived';

-- 第三步：检查特定的表是否存在
PRINT '========== 检查特定表是否存在 ==========';
SELECT 
    CASE WHEN EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = 'Derived' AND TABLE_NAME = 'chemistry') 
        THEN 'EXISTS' ELSE 'NOT EXISTS' END AS chemistry_table,
    CASE WHEN EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = 'Derived' AND TABLE_NAME = 'labevents') 
        THEN 'EXISTS' ELSE 'NOT EXISTS' END AS labevents_table,
    CASE WHEN EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = 'Derived' AND TABLE_NAME = 'measurement_chemistry') 
        THEN 'EXISTS' ELSE 'NOT EXISTS' END AS measurement_chemistry_table;

-- 第四步：查找包含 'bilirubin' 的表和列
PRINT '========== 查找包含 bilirubin 的表 ==========';
SELECT 
    TABLE_SCHEMA,
    TABLE_NAME,
    COLUMN_NAME
FROM INFORMATION_SCHEMA.COLUMNS
WHERE COLUMN_NAME LIKE '%bilirubin%'
ORDER BY TABLE_SCHEMA, TABLE_NAME;

-- 第五步：查找包含 'chemistry' 的表
PRINT '========== 查找包含 chemistry 的表 ==========';
SELECT 
    TABLE_SCHEMA,
    TABLE_NAME
FROM INFORMATION_SCHEMA.TABLES
WHERE TABLE_NAME LIKE '%chemistry%'
ORDER BY TABLE_SCHEMA, TABLE_NAME;

-- 第六步：查找所有 measurement_ 前缀的表
PRINT '========== 查找所有 measurement_ 前缀的表 ==========';
SELECT 
    TABLE_SCHEMA,
    TABLE_NAME
FROM INFORMATION_SCHEMA.TABLES
WHERE TABLE_NAME LIKE 'measurement_%'
ORDER BY TABLE_SCHEMA, TABLE_NAME;

PRINT '========== 执行完成 ==========';
