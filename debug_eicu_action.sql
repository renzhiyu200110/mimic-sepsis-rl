-- 诊断: 检查每一步的数据量

-- 1. 行动表有多少行？
SELECT 'eicu_sepsis_patient_action' AS tbl, COUNT(*) AS cnt FROM eicu_sepsis_patient_action;

-- 2. tmp_vaso_events 还在吗？（如果已清理就跳过）
-- SELECT 'tmp_vaso_events' AS tbl, COUNT(*) AS cnt FROM tmp_vaso_events;

-- 3. patient3 的 unitdischargeoffset 分布
SELECT
    COUNT(*) AS total,
    SUM(unitdischargeoffset > 0) AS positive_offset,
    SUM(unitdischargeoffset <= 0) AS non_positive,
    SUM(unitdischargeoffset IS NULL) AS null_offset,
    MIN(unitdischargeoffset) AS min_offset,
    MAX(unitdischargeoffset) AS max_offset
FROM patient3;

-- 4. infusiondrug 中脓毒症患者的血管活性药物记录数
SELECT COUNT(*) AS vaso_records
FROM infusiondrug d
WHERE d.patientunitstayid IN (SELECT patientunitstayid FROM patient3)
  AND d.infusionoffset >= 0
  AND (
      UPPER(d.drugname) LIKE '%NOREPINEPHRINE%'
      OR UPPER(d.drugname) LIKE '%EPINEPHRINE%'
      OR UPPER(d.drugname) LIKE '%ADRENALIN%'
      OR UPPER(d.drugname) LIKE '%PHENYLEPHRINE%'
      OR UPPER(d.drugname) LIKE '%DOPAMINE%'
      OR UPPER(d.drugname) LIKE '%VASOPRESSIN%'
  );

-- 5. drugrate 有效值的比例
SELECT
    SUM(drugrate IS NOT NULL AND TRIM(drugrate) != ''
        AND TRIM(drugrate) REGEXP '^[0-9]+(\\.[0-9]+)?$') AS valid_rate,
    SUM(drugrate IS NULL OR TRIM(drugrate) = ''
        OR TRIM(drugrate) NOT REGEXP '^[0-9]+(\\.[0-9]+)?$') AS invalid_rate
FROM infusiondrug d
WHERE d.patientunitstayid IN (SELECT patientunitstayid FROM patient3)
  AND d.infusionoffset >= 0
  AND (
      UPPER(d.drugname) LIKE '%NOREPINEPHRINE%'
      OR UPPER(d.drugname) LIKE '%EPINEPHRINE%'
      OR UPPER(d.drugname) LIKE '%ADRENALIN%'
      OR UPPER(d.drugname) LIKE '%PHENYLEPHRINE%'
      OR UPPER(d.drugname) LIKE '%DOPAMINE%'
      OR UPPER(d.drugname) LIKE '%VASOPRESSIN%'
  );

-- 6. 看几条样本数据
SELECT patientunitstayid, infusionoffset, TRIM(drugname) AS drugname,
       drugrate, drugamount, infusionrate, patientweight
FROM infusiondrug
WHERE patientunitstayid IN (SELECT patientunitstayid FROM patient3 LIMIT 3)
  AND (UPPER(drugname) LIKE '%NOREPINEPHRINE%' OR UPPER(drugname) LIKE '%DOPAMINE%')
  AND infusionoffset >= 0
ORDER BY patientunitstayid, infusionoffset
LIMIT 30;
