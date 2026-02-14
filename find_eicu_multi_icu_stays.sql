-- ============================================================================
-- eICU: 筛选多次进入ICU的脓毒症患者 (MySQL)
-- 通过 patienthealthsystemstayid 关联同一次住院的多次ICU入住
-- ============================================================================

-- 1. 同一次住院中多次进ICU的患者
SELECT
    p.patienthealthsystemstayid,
    COUNT(*) AS icu_stay_count,
    GROUP_CONCAT(p.patientunitstayid ORDER BY p.hospitaladmitoffset) AS stay_ids
FROM patient3 p
GROUP BY p.patienthealthsystemstayid
HAVING COUNT(*) > 1
ORDER BY icu_stay_count DESC;

-- 2. 汇总统计
SELECT
    COUNT(*) AS multi_stay_hospital_admissions,
    SUM(cnt) AS total_icu_stays_involved
FROM (
    SELECT patienthealthsystemstayid, COUNT(*) AS cnt
    FROM patient3
    GROUP BY patienthealthsystemstayid
    HAVING COUNT(*) > 1
) sub;

-- 3. 对比: 单次 vs 多次ICU入住的患者数
SELECT
    CASE WHEN cnt = 1 THEN 'single_icu_stay' ELSE 'multi_icu_stay' END AS category,
    COUNT(*) AS hospital_admissions,
    SUM(cnt) AS total_icu_stays
FROM (
    SELECT patienthealthsystemstayid, COUNT(*) AS cnt
    FROM patient3
    GROUP BY patienthealthsystemstayid
) sub
GROUP BY category;
