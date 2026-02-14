-- ============================================================================
-- 探索 infusiondrug 表中7种血管活性药物的 drugname 不同写法
-- 只看脓毒症患者(patient3)的数据
-- ============================================================================

-- 1. Norepinephrine (去甲肾上腺素)
SELECT 'Norepinephrine' AS drug_category,
       TRIM(drugname) AS drugname_raw,
       COUNT(*) AS record_count,
       SUM(drugamount IS NOT NULL AND TRIM(drugamount) != '' AND TRIM(drugamount) REGEXP '^[0-9]+(\\.[0-9]+)?$') AS has_amount,
       SUM(drugrate IS NOT NULL AND TRIM(drugrate) != '' AND TRIM(drugrate) REGEXP '^[0-9]+(\\.[0-9]+)?$') AS has_rate
FROM infusiondrug
WHERE patientunitstayid IN (SELECT patientunitstayid FROM patient3)
  AND UPPER(drugname) LIKE '%NOREPINEPHRINE%'
GROUP BY TRIM(drugname)
ORDER BY record_count DESC;

-- 2. Epinephrine (肾上腺素)
SELECT 'Epinephrine' AS drug_category,
       TRIM(drugname) AS drugname_raw,
       COUNT(*) AS record_count,
       SUM(drugamount IS NOT NULL AND TRIM(drugamount) != '' AND TRIM(drugamount) REGEXP '^[0-9]+(\\.[0-9]+)?$') AS has_amount,
       SUM(drugrate IS NOT NULL AND TRIM(drugrate) != '' AND TRIM(drugrate) REGEXP '^[0-9]+(\\.[0-9]+)?$') AS has_rate
FROM infusiondrug
WHERE patientunitstayid IN (SELECT patientunitstayid FROM patient3)
  AND (UPPER(drugname) LIKE '%EPINEPHRINE%' OR UPPER(drugname) LIKE '%ADRENALIN%')
  AND UPPER(drugname) NOT LIKE '%NOREPINEPHRINE%'
GROUP BY TRIM(drugname)
ORDER BY record_count DESC;

-- 3. Phenylephrine (去氧肾上腺素)
SELECT 'Phenylephrine' AS drug_category,
       TRIM(drugname) AS drugname_raw,
       COUNT(*) AS record_count,
       SUM(drugamount IS NOT NULL AND TRIM(drugamount) != '' AND TRIM(drugamount) REGEXP '^[0-9]+(\\.[0-9]+)?$') AS has_amount,
       SUM(drugrate IS NOT NULL AND TRIM(drugrate) != '' AND TRIM(drugrate) REGEXP '^[0-9]+(\\.[0-9]+)?$') AS has_rate
FROM infusiondrug
WHERE patientunitstayid IN (SELECT patientunitstayid FROM patient3)
  AND UPPER(drugname) LIKE '%PHENYLEPHRINE%'
GROUP BY TRIM(drugname)
ORDER BY record_count DESC;

-- 4. Dopamine (多巴胺)
SELECT 'Dopamine' AS drug_category,
       TRIM(drugname) AS drugname_raw,
       COUNT(*) AS record_count,
       SUM(drugamount IS NOT NULL AND TRIM(drugamount) != '' AND TRIM(drugamount) REGEXP '^[0-9]+(\\.[0-9]+)?$') AS has_amount,
       SUM(drugrate IS NOT NULL AND TRIM(drugrate) != '' AND TRIM(drugrate) REGEXP '^[0-9]+(\\.[0-9]+)?$') AS has_rate
FROM infusiondrug
WHERE patientunitstayid IN (SELECT patientunitstayid FROM patient3)
  AND UPPER(drugname) LIKE '%DOPAMINE%'
GROUP BY TRIM(drugname)
ORDER BY record_count DESC;

-- 5. Vasopressin (血管加压素)
SELECT 'Vasopressin' AS drug_category,
       TRIM(drugname) AS drugname_raw,
       COUNT(*) AS record_count,
       SUM(drugamount IS NOT NULL AND TRIM(drugamount) != '' AND TRIM(drugamount) REGEXP '^[0-9]+(\\.[0-9]+)?$') AS has_amount,
       SUM(drugrate IS NOT NULL AND TRIM(drugrate) != '' AND TRIM(drugrate) REGEXP '^[0-9]+(\\.[0-9]+)?$') AS has_rate
FROM infusiondrug
WHERE patientunitstayid IN (SELECT patientunitstayid FROM patient3)
  AND UPPER(drugname) LIKE '%VASOPRESSIN%'
GROUP BY TRIM(drugname)
ORDER BY record_count DESC;

-- 6. Metaraminol (甲氧胺)
SELECT 'Metaraminol' AS drug_category,
       TRIM(drugname) AS drugname_raw,
       COUNT(*) AS record_count,
       SUM(drugamount IS NOT NULL AND TRIM(drugamount) != '' AND TRIM(drugamount) REGEXP '^[0-9]+(\\.[0-9]+)?$') AS has_amount,
       SUM(drugrate IS NOT NULL AND TRIM(drugrate) != '' AND TRIM(drugrate) REGEXP '^[0-9]+(\\.[0-9]+)?$') AS has_rate
FROM infusiondrug
WHERE patientunitstayid IN (SELECT patientunitstayid FROM patient3)
  AND UPPER(drugname) LIKE '%METARAMINOL%'
GROUP BY TRIM(drugname)
ORDER BY record_count DESC;

-- 7. Angiotensin (血管紧张素)
SELECT 'Angiotensin' AS drug_category,
       TRIM(drugname) AS drugname_raw,
       COUNT(*) AS record_count,
       SUM(drugamount IS NOT NULL AND TRIM(drugamount) != '' AND TRIM(drugamount) REGEXP '^[0-9]+(\\.[0-9]+)?$') AS has_amount,
       SUM(drugrate IS NOT NULL AND TRIM(drugrate) != '' AND TRIM(drugrate) REGEXP '^[0-9]+(\\.[0-9]+)?$') AS has_rate
FROM infusiondrug
WHERE patientunitstayid IN (SELECT patientunitstayid FROM patient3)
  AND UPPER(drugname) LIKE '%ANGIOTENSIN%'
GROUP BY TRIM(drugname)
ORDER BY record_count DESC;

-- 汇总: 每种药物的总记录数
SELECT '=== SUMMARY ===' AS info;
SELECT 
    CASE
        WHEN UPPER(drugname) LIKE '%NOREPINEPHRINE%' THEN 'Norepinephrine'
        WHEN UPPER(drugname) LIKE '%PHENYLEPHRINE%' THEN 'Phenylephrine'
        WHEN (UPPER(drugname) LIKE '%EPINEPHRINE%' OR UPPER(drugname) LIKE '%ADRENALIN%')
             AND UPPER(drugname) NOT LIKE '%NOREPINEPHRINE%' THEN 'Epinephrine'
        WHEN UPPER(drugname) LIKE '%DOPAMINE%' THEN 'Dopamine'
        WHEN UPPER(drugname) LIKE '%VASOPRESSIN%' THEN 'Vasopressin'
        WHEN UPPER(drugname) LIKE '%METARAMINOL%' THEN 'Metaraminol'
        WHEN UPPER(drugname) LIKE '%ANGIOTENSIN%' THEN 'Angiotensin'
    END AS drug_category,
    COUNT(*) AS total_records,
    COUNT(DISTINCT patientunitstayid) AS patient_count,
    COUNT(DISTINCT TRIM(drugname)) AS distinct_drugnames
FROM infusiondrug
WHERE patientunitstayid IN (SELECT patientunitstayid FROM patient3)
  AND (
      UPPER(drugname) LIKE '%NOREPINEPHRINE%'
      OR UPPER(drugname) LIKE '%EPINEPHRINE%'
      OR UPPER(drugname) LIKE '%ADRENALIN%'
      OR UPPER(drugname) LIKE '%PHENYLEPHRINE%'
      OR UPPER(drugname) LIKE '%DOPAMINE%'
      OR UPPER(drugname) LIKE '%VASOPRESSIN%'
      OR UPPER(drugname) LIKE '%METARAMINOL%'
      OR UPPER(drugname) LIKE '%ANGIOTENSIN%'
  )
GROUP BY drug_category
ORDER BY total_records DESC;
