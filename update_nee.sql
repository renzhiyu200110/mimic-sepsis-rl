-- Recalculate norepinephrine_equivalent (NEE)
-- Drug units: mg (except vasopressin = units)
-- NEE formula:
--   NEE = Norepinephrine * 1.0
--       + Epinephrine * 1.0
--       + Phenylephrine / 10.0
--       + Dopamine / 100.0
--       + Vasopressin * 2.5
--       + Angiotensin * 10.0

UPDATE dbo.mimic_sepsis_patient_action
SET norepinephrine_equivalent = 
    ISNULL(norepinephrine, 0) * 1.0
    + ISNULL(epinephrine, 0) * 1.0
    + ISNULL(phenylephrine, 0) / 10.0
    + ISNULL(dopamine, 0) / 100.0
    + ISNULL(vasopressin, 0) * 2.5
    + ISNULL(angiotensin, 0) * 10.0;

-- Verify
SELECT TOP 20
    stay_id,
    action_hour,
    norepinephrine,
    epinephrine,
    phenylephrine,
    dopamine,
    vasopressin,
    angiotensin,
    norepinephrine_equivalent
FROM dbo.mimic_sepsis_patient_action
WHERE norepinephrine_equivalent > 0
ORDER BY norepinephrine_equivalent DESC;
