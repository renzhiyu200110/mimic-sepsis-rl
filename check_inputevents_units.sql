-- ============================================================================
-- 检查 ICU.inputevents 表的单位分布
-- ============================================================================

-- 1. 查看 amountuom 字段的所有不同单位
SELECT 
    amountuom,
    COUNT(*) AS record_count,
    COUNT(DISTINCT stay_id) AS patient_count
FROM ICU.inputevents
GROUP BY amountuom
ORDER BY record_count DESC;

-- 2. 查看 rateuom 字段的所有不同单位
SELECT 
    rateuom,
    COUNT(*) AS record_count,
    COUNT(DISTINCT stay_id) AS patient_count
FROM ICU.inputevents
GROUP BY rateuom
ORDER BY record_count DESC;

-- 3. 查看脓毒症患者的液体输入单位分布
SELECT 
    ie.amountuom,
    COUNT(*) AS record_count,
    COUNT(DISTINCT ie.stay_id) AS patient_count,
    AVG(CAST(ie.amount AS FLOAT)) AS avg_amount,
    MIN(CAST(ie.amount AS FLOAT)) AS min_amount,
    MAX(CAST(ie.amount AS FLOAT)) AS max_amount
FROM ICU.inputevents ie
INNER JOIN Derived.sepsis_sepsis3 s ON ie.stay_id = s.stay_id
GROUP BY ie.amountuom
ORDER BY record_count DESC;

-- 4. 查看一个具体患者的液体输入数据示例
SELECT TOP 20
    stay_id,
    starttime,
    endtime,
    amount,
    amountuom,
    rate,
    rateuom,
    ordercategoryname
FROM ICU.inputevents
WHERE stay_id = 37510196
ORDER BY starttime;
