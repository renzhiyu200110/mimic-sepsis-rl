-- ============================================================================
-- 查找 Metaraminol（甲氧胺）在 MIMIC-IV 中的 itemid
-- ============================================================================

-- 1. 在 d_items 表中搜索 metaraminol
SELECT 
    itemid,
    label,
    abbreviation,
    category,
    unitname,
    param_type,
    lownormalvalue,
    highnormalvalue
FROM ICU.d_items
WHERE LOWER(label) LIKE '%metaraminol%'
   OR LOWER(label) LIKE '%aramine%'  -- Aramine 是 metaraminol 的商品名
ORDER BY itemid;

-- 2. 在 inputevents 表中搜索可能的 metaraminol 记录
SELECT DISTINCT
    ie.itemid,
    di.label,
    COUNT(*) AS record_count,
    COUNT(DISTINCT ie.stay_id) AS patient_count
FROM ICU.inputevents ie
LEFT JOIN ICU.d_items di ON ie.itemid = di.itemid
WHERE LOWER(di.label) LIKE '%metaraminol%'
   OR LOWER(di.label) LIKE '%aramine%'
GROUP BY ie.itemid, di.label
ORDER BY record_count DESC;

-- 3. 检查是否有 Derived 表包含 metaraminol
-- 查看所有 medication_ 开头的表
SELECT 
    TABLE_SCHEMA,
    TABLE_NAME
FROM INFORMATION_SCHEMA.TABLES
WHERE TABLE_SCHEMA = 'Derived'
  AND TABLE_NAME LIKE 'medication_%'
ORDER BY TABLE_NAME;

-- 4. 如果存在 medication_metaraminol 表，查看其结构
IF OBJECT_ID('Derived.medication_metaraminol', 'U') IS NOT NULL
BEGIN
    SELECT TOP 10 *
    FROM Derived.medication_metaraminol;
END
ELSE
BEGIN
    SELECT 'Derived.medication_metaraminol 表不存在' AS result;
END

-- 5. 搜索所有血管活性药物相关的 itemid
SELECT 
    itemid,
    label,
    category
FROM ICU.d_items
WHERE LOWER(label) LIKE '%vasopress%'
   OR LOWER(label) LIKE '%norepinephrine%'
   OR LOWER(label) LIKE '%epinephrine%'
   OR LOWER(label) LIKE '%phenylephrine%'
   OR LOWER(label) LIKE '%dopamine%'
   OR LOWER(label) LIKE '%dobutamine%'
   OR LOWER(label) LIKE '%metaraminol%'
   OR LOWER(label) LIKE '%vasopressor%'
ORDER BY label;
