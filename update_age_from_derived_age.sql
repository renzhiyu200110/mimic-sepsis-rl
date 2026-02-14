-- ============================================================================
-- 使用 Derived.derived_age 更新 mimic_sepsis_patient_state 的年龄
-- ============================================================================

-- 查看更新前的年龄分布
SELECT 'BEFORE UPDATE' AS stage,
    COUNT(*) AS total_rows,
    SUM(CASE WHEN age IS NULL THEN 1 ELSE 0 END) AS age_null,
    SUM(CASE WHEN age < 0 THEN 1 ELSE 0 END) AS age_negative,
    MIN(age) AS min_age,
    MAX(age) AS max_age,
    AVG(CAST(age AS FLOAT)) AS avg_age
FROM dbo.mimic_sepsis_patient_state;

-- 更新年龄：按 subject_id 匹配
UPDATE ps
SET ps.age = da.age
FROM dbo.mimic_sepsis_patient_state ps
INNER JOIN Derived.derived_age da
    ON ps.subject_id = da.subject_id;

PRINT 'Age updated from Derived.derived_age';

-- 查看更新后的年龄分布
SELECT 'AFTER UPDATE' AS stage,
    COUNT(*) AS total_rows,
    SUM(CASE WHEN age IS NULL THEN 1 ELSE 0 END) AS age_null,
    SUM(CASE WHEN age < 0 THEN 1 ELSE 0 END) AS age_negative,
    MIN(age) AS min_age,
    MAX(age) AS max_age,
    AVG(CAST(age AS FLOAT)) AS avg_age
FROM dbo.mimic_sepsis_patient_state;
