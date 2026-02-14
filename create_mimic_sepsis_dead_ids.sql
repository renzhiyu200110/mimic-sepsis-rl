-- ============================================================================
-- MIMIC-IV 脓毒症死亡患者ID列表 (SQL Server)
-- ============================================================================

IF OBJECT_ID('dbo.mimic_sepsis_dead_ids', 'U') IS NOT NULL
    DROP TABLE dbo.mimic_sepsis_dead_ids;

SELECT DISTINCT
    s.subject_id,
    s.stay_id,
    d.hadm_id
INTO dbo.mimic_sepsis_dead_ids
FROM Derived.sepsis_sepsis3 s
INNER JOIN Derived.icustay_detail d ON s.stay_id = d.stay_id
WHERE d.hospital_expire_flag = 1;

SELECT COUNT(*) AS total_dead_stays,
       COUNT(DISTINCT subject_id) AS total_dead_patients
FROM dbo.mimic_sepsis_dead_ids;
