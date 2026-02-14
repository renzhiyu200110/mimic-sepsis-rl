-- Drop gcs_score and sofa_score from MIMIC-IV sepsis patient state table
-- SQL Server syntax

ALTER TABLE dbo.mimic_sepsis_patient_state DROP COLUMN gcs_score;
ALTER TABLE dbo.mimic_sepsis_patient_state DROP COLUMN sofa_score;

SELECT 'DONE: gcs_score and sofa_score dropped from mimic_sepsis_patient_state' AS progress;

SELECT COUNT(*) AS total_rows FROM dbo.mimic_sepsis_patient_state;
