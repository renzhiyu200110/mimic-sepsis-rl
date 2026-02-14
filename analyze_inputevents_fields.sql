-- ============================================================================
-- 分析 ICU.inputevents 表的字段含义
-- ============================================================================

-- 1. 查看 inputevents 表的所有列
SELECT TOP 1 * FROM ICU.inputevents;

-- 2. 查看 amount vs originalamount 的关系
SELECT TOP 20
    stay_id,
    starttime,
    itemid,
    amount,
    amountuom,
    originalamount,
    originalamountuom,
    rate,
    rateuom,
    ordercategoryname,
    ordercategorydescription
FROM ICU.inputevents
WHERE originalamount IS NOT NULL
ORDER BY starttime;

-- 3. 统计 amount 和 originalamount 的差异情况
SELECT 
    '有 originalamount' AS category,
    COUNT(*) AS record_count,
    COUNT(DISTINCT stay_id) AS patient_count
FROM ICU.inputevents
WHERE originalamount IS NOT NULL
UNION ALL
SELECT 
    '无 originalamount' AS category,
    COUNT(*) AS record_count,
    COUNT(DISTINCT stay_id) AS patient_count
FROM ICU.inputevents
WHERE originalamount IS NULL;

-- 4. 查看不同 ordercategoryname 的分布（区分药物和液体）
SELECT 
    ordercategoryname,
    COUNT(*) AS record_count,
    COUNT(DISTINCT stay_id) AS patient_count,
    AVG(CAST(amount AS FLOAT)) AS avg_amount,
    AVG(CAST(originalamount AS FLOAT)) AS avg_originalamount
FROM ICU.inputevents
GROUP BY ordercategoryname
ORDER BY record_count DESC;

-- 5. 查看血管活性药物的记录（通过 itemid）
-- 去甲肾上腺素、肾上腺素、多巴胺等
SELECT TOP 20
    ie.stay_id,
    ie.starttime,
    ie.itemid,
    di.label AS item_name,
    ie.amount,
    ie.amountuom,
    ie.originalamount,
    ie.originalamountuom,
    ie.rate,
    ie.rateuom,
    ie.ordercategoryname
FROM ICU.inputevents ie
LEFT JOIN ICU.d_items di ON ie.itemid = di.itemid
WHERE di.label LIKE '%norepinephrine%'
   OR di.label LIKE '%epinephrine%'
   OR di.label LIKE '%dopamine%'
ORDER BY ie.starttime;

-- 6. 查看液体输入的记录
SELECT TOP 20
    ie.stay_id,
    ie.starttime,
    ie.itemid,
    di.label AS item_name,
    ie.amount,
    ie.amountuom,
    ie.originalamount,
    ie.originalamountuom,
    ie.ordercategoryname
FROM ICU.inputevents ie
LEFT JOIN ICU.d_items di ON ie.itemid = di.itemid
WHERE ie.ordercategoryname LIKE '%fluid%'
   OR di.label LIKE '%saline%'
   OR di.label LIKE '%lactated ringer%'
ORDER BY ie.starttime;

-- 7. 对比 amount 和 originalamount 的单位
SELECT 
    amountuom,
    originalamountuom,
    COUNT(*) AS record_count
FROM ICU.inputevents
WHERE originalamount IS NOT NULL
GROUP BY amountuom, originalamountuom
ORDER BY record_count DESC;

-- 8. 查看 Angiotensin II (itemid=229709) 的详细信息
SELECT TOP 20
    stay_id,
    starttime,
    endtime,
    amount,
    amountuom,
    originalamount,
    originalamountuom,
    rate,
    rateuom,
    ordercategoryname
FROM ICU.inputevents
WHERE itemid = 229709
ORDER BY starttime;
