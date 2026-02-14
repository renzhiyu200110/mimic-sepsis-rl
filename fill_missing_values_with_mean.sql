-- ============================================================================
-- 使用平均值填补 mimic_sepsis_patient_state 表中的缺失值
-- 功能：
--   1. 创建临时表存储所有列的平均值
--   2. 用平均值替换指定列的NULL值
-- 处理的列：
--   - 血气分析：ph, pao2, paco2, fio2, pao2_fio2_ratio
--   - 血液检查：wbc, hemoglobin, platelet
--   - 电解质：sodium, potassium, chloride, bicarbonate
--   - 肾功能：creatinine, bun
--   - 肝功能：bilirubin, albumin
--   - 代谢：lactate
-- ============================================================================

-- 第一步：创建临时表存储所有列的平均值
CREATE TABLE #column_means (
    column_name VARCHAR(50),
    mean_value FLOAT
);

-- 第二步：计算并插入每列的平均值
INSERT INTO #column_means VALUES
('ph', (SELECT AVG(CAST(ph AS FLOAT)) FROM dbo.mimic_sepsis_patient_state WHERE ph IS NOT NULL)),
('pao2', (SELECT AVG(CAST(pao2 AS FLOAT)) FROM dbo.mimic_sepsis_patient_state WHERE pao2 IS NOT NULL)),
('paco2', (SELECT AVG(CAST(paco2 AS FLOAT)) FROM dbo.mimic_sepsis_patient_state WHERE paco2 IS NOT NULL)),
('fio2', (SELECT AVG(CAST(fio2 AS FLOAT)) FROM dbo.mimic_sepsis_patient_state WHERE fio2 IS NOT NULL)),
('pao2_fio2_ratio', (SELECT AVG(CAST(pao2_fio2_ratio AS FLOAT)) FROM dbo.mimic_sepsis_patient_state WHERE pao2_fio2_ratio IS NOT NULL)),
('wbc', (SELECT AVG(CAST(wbc AS FLOAT)) FROM dbo.mimic_sepsis_patient_state WHERE wbc IS NOT NULL)),
('hemoglobin', (SELECT AVG(CAST(hemoglobin AS FLOAT)) FROM dbo.mimic_sepsis_patient_state WHERE hemoglobin IS NOT NULL)),
('platelet', (SELECT AVG(CAST(platelet AS FLOAT)) FROM dbo.mimic_sepsis_patient_state WHERE platelet IS NOT NULL)),
('sodium', (SELECT AVG(CAST(sodium AS FLOAT)) FROM dbo.mimic_sepsis_patient_state WHERE sodium IS NOT NULL)),
('potassium', (SELECT AVG(CAST(potassium AS FLOAT)) FROM dbo.mimic_sepsis_patient_state WHERE potassium IS NOT NULL)),
('chloride', (SELECT AVG(CAST(chloride AS FLOAT)) FROM dbo.mimic_sepsis_patient_state WHERE chloride IS NOT NULL)),
('bicarbonate', (SELECT AVG(CAST(bicarbonate AS FLOAT)) FROM dbo.mimic_sepsis_patient_state WHERE bicarbonate IS NOT NULL)),
('creatinine', (SELECT AVG(CAST(creatinine AS FLOAT)) FROM dbo.mimic_sepsis_patient_state WHERE creatinine IS NOT NULL)),
('bun', (SELECT AVG(CAST(bun AS FLOAT)) FROM dbo.mimic_sepsis_patient_state WHERE bun IS NOT NULL)),
('bilirubin', (SELECT AVG(CAST(bilirubin AS FLOAT)) FROM dbo.mimic_sepsis_patient_state WHERE bilirubin IS NOT NULL)),
('albumin', (SELECT AVG(CAST(albumin AS FLOAT)) FROM dbo.mimic_sepsis_patient_state WHERE albumin IS NOT NULL)),
('lactate', (SELECT AVG(CAST(lactate AS FLOAT)) FROM dbo.mimic_sepsis_patient_state WHERE lactate IS NOT NULL));

PRINT '第一步完成：创建临时表并计算平均值';

-- 第三步：显示所有列的平均值
PRINT '========== 各列的平均值 ==========';
SELECT * FROM #column_means ORDER BY column_name;

-- 第四步：提取平均值到变量
DECLARE @mean_ph FLOAT = (SELECT mean_value FROM #column_means WHERE column_name = 'ph');
DECLARE @mean_pao2 FLOAT = (SELECT mean_value FROM #column_means WHERE column_name = 'pao2');
DECLARE @mean_paco2 FLOAT = (SELECT mean_value FROM #column_means WHERE column_name = 'paco2');
DECLARE @mean_fio2 FLOAT = (SELECT mean_value FROM #column_means WHERE column_name = 'fio2');
DECLARE @mean_pao2_fio2_ratio FLOAT = (SELECT mean_value FROM #column_means WHERE column_name = 'pao2_fio2_ratio');
DECLARE @mean_wbc FLOAT = (SELECT mean_value FROM #column_means WHERE column_name = 'wbc');
DECLARE @mean_hemoglobin FLOAT = (SELECT mean_value FROM #column_means WHERE column_name = 'hemoglobin');
DECLARE @mean_platelet FLOAT = (SELECT mean_value FROM #column_means WHERE column_name = 'platelet');
DECLARE @mean_sodium FLOAT = (SELECT mean_value FROM #column_means WHERE column_name = 'sodium');
DECLARE @mean_potassium FLOAT = (SELECT mean_value FROM #column_means WHERE column_name = 'potassium');
DECLARE @mean_chloride FLOAT = (SELECT mean_value FROM #column_means WHERE column_name = 'chloride');
DECLARE @mean_bicarbonate FLOAT = (SELECT mean_value FROM #column_means WHERE column_name = 'bicarbonate');
DECLARE @mean_creatinine FLOAT = (SELECT mean_value FROM #column_means WHERE column_name = 'creatinine');
DECLARE @mean_bun FLOAT = (SELECT mean_value FROM #column_means WHERE column_name = 'bun');
DECLARE @mean_bilirubin FLOAT = (SELECT mean_value FROM #column_means WHERE column_name = 'bilirubin');
DECLARE @mean_albumin FLOAT = (SELECT mean_value FROM #column_means WHERE column_name = 'albumin');
DECLARE @mean_lactate FLOAT = (SELECT mean_value FROM #column_means WHERE column_name = 'lactate');

PRINT '第二步完成：提取平均值到变量';

-- 第五步：用平均值替换NULL值
UPDATE dbo.mimic_sepsis_patient_state
SET 
    ph = ISNULL(ph, @mean_ph),
    pao2 = ISNULL(pao2, @mean_pao2),
    paco2 = ISNULL(paco2, @mean_paco2),
    fio2 = ISNULL(fio2, @mean_fio2),
    pao2_fio2_ratio = ISNULL(pao2_fio2_ratio, @mean_pao2_fio2_ratio),
    wbc = ISNULL(wbc, @mean_wbc),
    hemoglobin = ISNULL(hemoglobin, @mean_hemoglobin),
    platelet = ISNULL(platelet, @mean_platelet),
    sodium = ISNULL(sodium, @mean_sodium),
    potassium = ISNULL(potassium, @mean_potassium),
    chloride = ISNULL(chloride, @mean_chloride),
    bicarbonate = ISNULL(bicarbonate, @mean_bicarbonate),
    creatinine = ISNULL(creatinine, @mean_creatinine),
    bun = ISNULL(bun, @mean_bun),
    bilirubin = ISNULL(bilirubin, @mean_bilirubin),
    albumin = ISNULL(albumin, @mean_albumin),
    lactate = ISNULL(lactate, @mean_lactate);

PRINT '第三步完成：用平均值替换NULL值';

-- 第六步：验证填补结果
PRINT '========== 填补前后对比 ==========';
SELECT 
    '总记录数' AS metric,
    COUNT(*) AS value
FROM dbo.mimic_sepsis_patient_state
UNION ALL
SELECT 
    'ph 缺失值',
    SUM(CASE WHEN ph IS NULL THEN 1 ELSE 0 END)
FROM dbo.mimic_sepsis_patient_state
UNION ALL
SELECT 
    'pao2 缺失值',
    SUM(CASE WHEN pao2 IS NULL THEN 1 ELSE 0 END)
FROM dbo.mimic_sepsis_patient_state
UNION ALL
SELECT 
    'paco2 缺失值',
    SUM(CASE WHEN paco2 IS NULL THEN 1 ELSE 0 END)
FROM dbo.mimic_sepsis_patient_state
UNION ALL
SELECT 
    'fio2 缺失值',
    SUM(CASE WHEN fio2 IS NULL THEN 1 ELSE 0 END)
FROM dbo.mimic_sepsis_patient_state
UNION ALL
SELECT 
    'pao2_fio2_ratio 缺失值',
    SUM(CASE WHEN pao2_fio2_ratio IS NULL THEN 1 ELSE 0 END)
FROM dbo.mimic_sepsis_patient_state
UNION ALL
SELECT 
    'wbc 缺失值',
    SUM(CASE WHEN wbc IS NULL THEN 1 ELSE 0 END)
FROM dbo.mimic_sepsis_patient_state
UNION ALL
SELECT 
    'hemoglobin 缺失值',
    SUM(CASE WHEN hemoglobin IS NULL THEN 1 ELSE 0 END)
FROM dbo.mimic_sepsis_patient_state
UNION ALL
SELECT 
    'platelet 缺失值',
    SUM(CASE WHEN platelet IS NULL THEN 1 ELSE 0 END)
FROM dbo.mimic_sepsis_patient_state
UNION ALL
SELECT 
    'sodium 缺失值',
    SUM(CASE WHEN sodium IS NULL THEN 1 ELSE 0 END)
FROM dbo.mimic_sepsis_patient_state
UNION ALL
SELECT 
    'potassium 缺失值',
    SUM(CASE WHEN potassium IS NULL THEN 1 ELSE 0 END)
FROM dbo.mimic_sepsis_patient_state
UNION ALL
SELECT 
    'chloride 缺失值',
    SUM(CASE WHEN chloride IS NULL THEN 1 ELSE 0 END)
FROM dbo.mimic_sepsis_patient_state
UNION ALL
SELECT 
    'bicarbonate 缺失值',
    SUM(CASE WHEN bicarbonate IS NULL THEN 1 ELSE 0 END)
FROM dbo.mimic_sepsis_patient_state
UNION ALL
SELECT 
    'creatinine 缺失值',
    SUM(CASE WHEN creatinine IS NULL THEN 1 ELSE 0 END)
FROM dbo.mimic_sepsis_patient_state
UNION ALL
SELECT 
    'bun 缺失值',
    SUM(CASE WHEN bun IS NULL THEN 1 ELSE 0 END)
FROM dbo.mimic_sepsis_patient_state
UNION ALL
SELECT 
    'bilirubin 缺失值',
    SUM(CASE WHEN bilirubin IS NULL THEN 1 ELSE 0 END)
FROM dbo.mimic_sepsis_patient_state
UNION ALL
SELECT 
    'albumin 缺失值',
    SUM(CASE WHEN albumin IS NULL THEN 1 ELSE 0 END)
FROM dbo.mimic_sepsis_patient_state
UNION ALL
SELECT 
    'lactate 缺失值',
    SUM(CASE WHEN lactate IS NULL THEN 1 ELSE 0 END)
FROM dbo.mimic_sepsis_patient_state;

-- 第七步：显示样本数据
PRINT '========== 样本数据（前10条记录）==========';
SELECT TOP 10 
    subject_id, stay_id, state_hour, age, gender,
    ph, pao2, paco2, fio2, pao2_fio2_ratio,
    wbc, hemoglobin, platelet,
    sodium, potassium, chloride, bicarbonate,
    creatinine, bun, bilirubin, albumin, lactate
FROM dbo.mimic_sepsis_patient_state
ORDER BY subject_id, stay_id, state_hour;

-- 第八步：清理临时表
DROP TABLE #column_means;

PRINT '========== 执行完成 ==========';
