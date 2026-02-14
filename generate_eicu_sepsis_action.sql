-- ============================================================================
-- eICU 脓毒症患者药物行动表 (MySQL) - 修正版v3
-- 修正: 每条记录视为一瓶新药，effective_end = min(next_offset, offset + vol/rate*60)
-- ============================================================================

-- ============================================================================
-- STEP 0: 创建目标表
-- ============================================================================
DROP TABLE IF EXISTS eicu_sepsis_patient_action;

CREATE TABLE eicu_sepsis_patient_action (
    patientunitstayid INT NOT NULL,
    action_hour INT NOT NULL,
    norepinephrine FLOAT DEFAULT 0,
    epinephrine FLOAT DEFAULT 0,
    phenylephrine FLOAT DEFAULT 0,
    dopamine FLOAT DEFAULT 0,
    vasopressin FLOAT DEFAULT 0,
    norepinephrine_equivalent FLOAT DEFAULT 0,
    fluid_input FLOAT DEFAULT 0,
    is_on_vasopressor INT DEFAULT 0,
    PRIMARY KEY (patientunitstayid, action_hour)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

SELECT 'STEP 0 DONE: table created' AS progress;


-- ============================================================================
-- STEP 1: 数字辅助表 (0-2000) + 展开时间序列
-- ============================================================================
DROP TABLE IF EXISTS tmp_nums;
CREATE TABLE tmp_nums (n INT PRIMARY KEY);

INSERT INTO tmp_nums
SELECT a.n + b.n*10 + c.n*100 + d.n*1000 AS n
FROM (SELECT 0 AS n UNION SELECT 1 UNION SELECT 2 UNION SELECT 3 UNION SELECT 4
      UNION SELECT 5 UNION SELECT 6 UNION SELECT 7 UNION SELECT 8 UNION SELECT 9) a
CROSS JOIN (SELECT 0 AS n UNION SELECT 1 UNION SELECT 2 UNION SELECT 3 UNION SELECT 4
            UNION SELECT 5 UNION SELECT 6 UNION SELECT 7 UNION SELECT 8 UNION SELECT 9) b
CROSS JOIN (SELECT 0 AS n UNION SELECT 1 UNION SELECT 2 UNION SELECT 3 UNION SELECT 4
            UNION SELECT 5 UNION SELECT 6 UNION SELECT 7 UNION SELECT 8 UNION SELECT 9) c
CROSS JOIN (SELECT 0 AS n UNION SELECT 1 UNION SELECT 2) d
WHERE a.n + b.n*10 + c.n*100 + d.n*1000 <= 2000;

INSERT INTO eicu_sepsis_patient_action (patientunitstayid, action_hour)
SELECT p.patientunitstayid, t.n
FROM patient3 p
INNER JOIN tmp_nums t ON t.n <= FLOOR(p.unitdischargeoffset / 60)
WHERE p.unitdischargeoffset > 0;

SELECT 'STEP 1 DONE: time series expanded' AS progress;
SELECT COUNT(*) AS total_rows, COUNT(DISTINCT patientunitstayid) AS total_patients
FROM eicu_sepsis_patient_action;


-- ============================================================================
-- STEP 2: 提取血管活性药物记录
-- ============================================================================
DROP TABLE IF EXISTS tmp_vaso_events;

CREATE TABLE tmp_vaso_events (
    id INT AUTO_INCREMENT PRIMARY KEY,
    patientunitstayid INT,
    infusionoffset INT,
    drug_standard VARCHAR(50),
    drugrate_val FLOAT,
    rate_unit VARCHAR(30),
    patientweight_val FLOAT,
    infusionrate_val FLOAT DEFAULT 0,
    volumeoffluid_val FLOAT DEFAULT NULL,
    next_offset INT,
    effective_end INT,
    rate_per_min FLOAT DEFAULT 0,
    INDEX idx_pid_drug_offset (patientunitstayid, drug_standard, infusionoffset)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

INSERT INTO tmp_vaso_events (
    patientunitstayid, infusionoffset, drug_standard,
    drugrate_val, rate_unit, patientweight_val,
    infusionrate_val, volumeoffluid_val
)
SELECT
    d.patientunitstayid,
    d.infusionoffset,
    CASE
        WHEN UPPER(d.drugname) LIKE '%NOREPINEPHRINE%' THEN 'Norepinephrine'
        WHEN UPPER(d.drugname) LIKE '%PHENYLEPHRINE%' THEN 'Phenylephrine'
        WHEN (UPPER(d.drugname) LIKE '%EPINEPHRINE%' OR UPPER(d.drugname) LIKE '%ADRENALIN%')
             AND UPPER(d.drugname) NOT LIKE '%NOREPINEPHRINE%' THEN 'Epinephrine'
        WHEN UPPER(d.drugname) LIKE '%DOPAMINE%' THEN 'Dopamine'
        WHEN UPPER(d.drugname) LIKE '%VASOPRESSIN%' THEN 'Vasopressin'
    END,
    CASE
        WHEN d.drugrate IS NOT NULL AND TRIM(d.drugrate) != ''
             AND TRIM(d.drugrate) REGEXP '^[0-9]+(\\.[0-9]+)?$'
            THEN CAST(TRIM(d.drugrate) AS DECIMAL(20,6))
        ELSE 0
    END,
    CASE
        WHEN LOWER(d.drugname) LIKE '%mg/kg/min%' THEN 'mg/kg/min'
        WHEN LOWER(d.drugname) LIKE '%mg/kg/hr%' THEN 'mg/kg/hr'
        WHEN LOWER(d.drugname) LIKE '%mcg/kg/min%' THEN 'mcg/kg/min'
        WHEN LOWER(d.drugname) LIKE '%mcg/kg/hr%' THEN 'mcg/kg/hr'
        WHEN LOWER(d.drugname) LIKE '%units/min%' THEN 'units/min'
        WHEN LOWER(d.drugname) LIKE '%units/hr%' THEN 'units/hr'
        WHEN LOWER(d.drugname) LIKE '%mg/min%' THEN 'mg/min'
        WHEN LOWER(d.drugname) LIKE '%mg/hr%' THEN 'mg/hr'
        WHEN LOWER(d.drugname) LIKE '%mcg/min%' THEN 'mcg/min'
        WHEN LOWER(d.drugname) LIKE '%mcg/hr%' THEN 'mcg/hr'
        ELSE 'mcg/min'
    END,
    CASE
        WHEN d.patientweight IS NOT NULL AND TRIM(d.patientweight) != ''
             AND TRIM(d.patientweight) REGEXP '^[0-9]+(\\.[0-9]+)?$'
            THEN CAST(TRIM(d.patientweight) AS DECIMAL(20,6))
        ELSE NULL
    END,
    CASE
        WHEN d.infusionrate IS NOT NULL AND TRIM(d.infusionrate) != ''
             AND TRIM(d.infusionrate) REGEXP '^[0-9]+(\\.[0-9]+)?$'
            THEN CAST(TRIM(d.infusionrate) AS DECIMAL(20,6))
        ELSE 0
    END,
    CASE
        WHEN d.volumeoffluid IS NOT NULL AND TRIM(d.volumeoffluid) != ''
             AND TRIM(d.volumeoffluid) REGEXP '^[0-9]+(\\.[0-9]+)?$'
            THEN CAST(TRIM(d.volumeoffluid) AS DECIMAL(20,6))
        ELSE NULL
    END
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

SELECT 'STEP 2A: vaso events extracted' AS progress;
SELECT drug_standard, COUNT(*) AS cnt FROM tmp_vaso_events GROUP BY drug_standard;


-- ============================================================================
-- STEP 2B: 计算 next_offset + effective_end
-- 每条记录视为一瓶新药:
--   effective_end = min(next_offset, infusionoffset + volumeoffluid/infusionrate*60)
--   如果没有 volumeoffluid 或 infusionrate=0，则 effective_end = next_offset
-- ============================================================================

-- next_offset: 同患者同药物的下一条记录（临时表中转避免MySQL 1093）
DROP TABLE IF EXISTS tmp_next_offsets;
CREATE TABLE tmp_next_offsets (id INT PRIMARY KEY, next_off INT) ENGINE=InnoDB;

INSERT INTO tmp_next_offsets
SELECT e.id, (
    SELECT MIN(e2.infusionoffset)
    FROM tmp_vaso_events e2
    WHERE e2.patientunitstayid = e.patientunitstayid
      AND e2.drug_standard = e.drug_standard
      AND e2.infusionoffset > e.infusionoffset
) FROM tmp_vaso_events e;

UPDATE tmp_vaso_events e
INNER JOIN tmp_next_offsets t ON e.id = t.id
SET e.next_offset = t.next_off
WHERE t.next_off IS NOT NULL;

DROP TABLE IF EXISTS tmp_next_offsets;

-- 没有下一条的用ICU出院时间
UPDATE tmp_vaso_events e
INNER JOIN patient3 p ON e.patientunitstayid = p.patientunitstayid
SET e.next_offset = p.unitdischargeoffset
WHERE e.next_offset IS NULL;

-- effective_end: 考虑液体总量限制
-- 每条记录是一瓶新药，能输多久 = volumeoffluid / infusionrate * 60 分钟
UPDATE tmp_vaso_events
SET effective_end = CASE
    WHEN volumeoffluid_val IS NOT NULL AND volumeoffluid_val > 0 AND infusionrate_val > 0
    THEN LEAST(next_offset, ROUND(infusionoffset + volumeoffluid_val / infusionrate_val * 60))
    ELSE next_offset
END;

SELECT 'STEP 2B: next_offset + effective_end calculated' AS progress;
SELECT
    SUM(effective_end < next_offset) AS truncated_by_volume,
    SUM(effective_end = next_offset) AS not_truncated
FROM tmp_vaso_events;


-- ============================================================================
-- STEP 2C: 统一速率 (rate_per_min)
-- ============================================================================
UPDATE tmp_vaso_events SET rate_per_min = CASE rate_unit
    WHEN 'mcg/min'    THEN drugrate_val
    WHEN 'mcg/hr'     THEN drugrate_val / 60
    WHEN 'mcg/kg/min' THEN drugrate_val * COALESCE(patientweight_val, 80)
    WHEN 'mcg/kg/hr'  THEN drugrate_val * COALESCE(patientweight_val, 80) / 60
    WHEN 'mg/min'     THEN drugrate_val * 1000
    WHEN 'mg/hr'      THEN drugrate_val * 1000 / 60
    WHEN 'mg/kg/min'  THEN drugrate_val * 1000 * COALESCE(patientweight_val, 80)
    WHEN 'mg/kg/hr'   THEN drugrate_val * 1000 * COALESCE(patientweight_val, 80) / 60
    ELSE 0
END WHERE drug_standard != 'Vasopressin';

UPDATE tmp_vaso_events SET rate_per_min = CASE rate_unit
    WHEN 'units/min'  THEN drugrate_val
    WHEN 'units/hr'   THEN drugrate_val / 60
    WHEN 'mcg/min'    THEN drugrate_val / 1000
    WHEN 'mcg/hr'     THEN drugrate_val / 60 / 1000
    WHEN 'mcg/kg/min' THEN drugrate_val * COALESCE(patientweight_val, 80) / 1000
    WHEN 'mcg/kg/hr'  THEN drugrate_val * COALESCE(patientweight_val, 80) / 60 / 1000
    WHEN 'mg/min'     THEN drugrate_val
    WHEN 'mg/hr'      THEN drugrate_val / 60
    WHEN 'mg/kg/min'  THEN drugrate_val * COALESCE(patientweight_val, 80)
    WHEN 'mg/kg/hr'   THEN drugrate_val * COALESCE(patientweight_val, 80) / 60
    ELSE 0
END WHERE drug_standard = 'Vasopressin';

-- 删除无效记录
DELETE FROM tmp_vaso_events WHERE rate_per_min = 0 OR effective_end <= infusionoffset;

SELECT 'STEP 2C: unified rate, zero removed' AS progress;
SELECT drug_standard, COUNT(*) AS active_records,
    ROUND(AVG(rate_per_min), 6) AS avg_rate
FROM tmp_vaso_events GROUP BY drug_standard;


-- ============================================================================
-- STEP 3: 按小时展开血管活性药物（使用 effective_end）
-- ============================================================================
DROP TABLE IF EXISTS tmp_hourly_drug;

CREATE TABLE tmp_hourly_drug (
    patientunitstayid INT,
    action_hour INT,
    drug_standard VARCHAR(50),
    hourly_amount FLOAT,
    INDEX idx_pid_hour_drug (patientunitstayid, action_hour, drug_standard)
) ENGINE=InnoDB;

INSERT INTO tmp_hourly_drug (patientunitstayid, action_hour, drug_standard, hourly_amount)
SELECT
    e.patientunitstayid,
    t.n AS action_hour,
    e.drug_standard,
    e.rate_per_min * GREATEST(0,
        LEAST(e.effective_end, (t.n + 1) * 60)
        - GREATEST(e.infusionoffset, t.n * 60)
    ) AS hourly_amount
FROM tmp_vaso_events e
INNER JOIN tmp_nums t
    ON t.n >= FLOOR(e.infusionoffset / 60)
    AND t.n <= FLOOR((e.effective_end - 1) / 60)
WHERE e.effective_end > e.infusionoffset;

SELECT 'STEP 3 DONE: hourly drug amounts expanded' AS progress;
SELECT COUNT(*) AS total_hourly_rows FROM tmp_hourly_drug;
SELECT drug_standard, COUNT(*) AS rows_count,
    ROUND(AVG(hourly_amount), 4) AS avg_amount
FROM tmp_hourly_drug WHERE hourly_amount > 0 GROUP BY drug_standard;


-- ============================================================================
-- STEP 4: 聚合写入各药物列（同一小时累加）
-- ============================================================================
UPDATE eicu_sepsis_patient_action a
INNER JOIN (
    SELECT patientunitstayid, action_hour, SUM(hourly_amount) AS amt
    FROM tmp_hourly_drug WHERE drug_standard = 'Norepinephrine'
    GROUP BY patientunitstayid, action_hour
) t ON a.patientunitstayid = t.patientunitstayid AND a.action_hour = t.action_hour
SET a.norepinephrine = t.amt;

UPDATE eicu_sepsis_patient_action a
INNER JOIN (
    SELECT patientunitstayid, action_hour, SUM(hourly_amount) AS amt
    FROM tmp_hourly_drug WHERE drug_standard = 'Epinephrine'
    GROUP BY patientunitstayid, action_hour
) t ON a.patientunitstayid = t.patientunitstayid AND a.action_hour = t.action_hour
SET a.epinephrine = t.amt;

UPDATE eicu_sepsis_patient_action a
INNER JOIN (
    SELECT patientunitstayid, action_hour, SUM(hourly_amount) AS amt
    FROM tmp_hourly_drug WHERE drug_standard = 'Phenylephrine'
    GROUP BY patientunitstayid, action_hour
) t ON a.patientunitstayid = t.patientunitstayid AND a.action_hour = t.action_hour
SET a.phenylephrine = t.amt;

UPDATE eicu_sepsis_patient_action a
INNER JOIN (
    SELECT patientunitstayid, action_hour, SUM(hourly_amount) AS amt
    FROM tmp_hourly_drug WHERE drug_standard = 'Dopamine'
    GROUP BY patientunitstayid, action_hour
) t ON a.patientunitstayid = t.patientunitstayid AND a.action_hour = t.action_hour
SET a.dopamine = t.amt;

UPDATE eicu_sepsis_patient_action a
INNER JOIN (
    SELECT patientunitstayid, action_hour, SUM(hourly_amount) AS amt
    FROM tmp_hourly_drug WHERE drug_standard = 'Vasopressin'
    GROUP BY patientunitstayid, action_hour
) t ON a.patientunitstayid = t.patientunitstayid AND a.action_hour = t.action_hour
SET a.vasopressin = t.amt;

SELECT 'STEP 4 DONE: all drugs written' AS progress;


-- ============================================================================
-- STEP 5: 计算 NEE + is_on_vasopressor
-- ============================================================================
UPDATE eicu_sepsis_patient_action
SET norepinephrine_equivalent =
      COALESCE(norepinephrine, 0) * 1.0
    + COALESCE(epinephrine, 0) * 1.0
    + COALESCE(phenylephrine, 0) * (1.0/10)
    + COALESCE(dopamine, 0) * (1.0/100)
    + COALESCE(vasopressin, 0) * 2.5;

UPDATE eicu_sepsis_patient_action
SET is_on_vasopressor = CASE
    WHEN COALESCE(norepinephrine, 0) > 0
      OR COALESCE(epinephrine, 0) > 0
      OR COALESCE(phenylephrine, 0) > 0
      OR COALESCE(dopamine, 0) > 0
      OR COALESCE(vasopressin, 0) > 0
    THEN 1 ELSE 0
END;

SELECT 'STEP 5 DONE: NEE and vasopressor flag' AS progress;


-- ============================================================================
-- STEP 6: 液体输入 - 只统计5种血管活性药物输注时的液体(infusionrate)
-- 直接复用 tmp_vaso_events（删除rate_per_min=0之前的数据已经没了，
-- 但infusionrate_val=0的也不产生液体，所以用删除后的数据即可）
-- 注意: 这里需要用删除前的 tmp_vaso_events，所以在 STEP 2C 删除之前先算液体
-- 但当前流程 STEP 2C 已经删了，所以改为从 tmp_hourly_drug 的时间范围反推
-- 
-- 更简单的方案: 直接用 tmp_vaso_events 的 infusionrate_val 和 effective_end
-- tmp_vaso_events 在 STEP 2C 只删了 rate_per_min=0 的记录
-- 但 infusionrate_val>0 的记录可能 drugrate=0（即停药但还在输液）
-- 实际上 drugrate=0 时 rate_per_min=0 会被删除，此时液体也应该停
-- 所以直接用现有的 tmp_vaso_events 是正确的
-- ============================================================================
DROP TABLE IF EXISTS tmp_hourly_fluid;

CREATE TABLE tmp_hourly_fluid (
    patientunitstayid INT,
    action_hour INT,
    hourly_fluid FLOAT,
    PRIMARY KEY (patientunitstayid, action_hour)
) ENGINE=InnoDB;

-- 从 tmp_vaso_events 计算液体: ml = infusionrate(ml/h) × 重叠分钟数 / 60
-- 只取 infusionrate_val > 0 的记录
INSERT INTO tmp_hourly_fluid
SELECT
    e.patientunitstayid,
    t.n AS action_hour,
    SUM(
        e.infusionrate_val *
        GREATEST(0,
            LEAST(e.effective_end, (t.n + 1) * 60)
            - GREATEST(e.infusionoffset, t.n * 60)
        ) / 60.0
    ) AS hourly_fluid
FROM tmp_vaso_events e
INNER JOIN tmp_nums t
    ON t.n >= FLOOR(e.infusionoffset / 60)
    AND t.n <= FLOOR((e.effective_end - 1) / 60)
WHERE e.effective_end > e.infusionoffset
  AND e.infusionrate_val > 0
GROUP BY e.patientunitstayid, t.n;

UPDATE eicu_sepsis_patient_action a
INNER JOIN tmp_hourly_fluid f
    ON a.patientunitstayid = f.patientunitstayid AND a.action_hour = f.action_hour
SET a.fluid_input = f.hourly_fluid;

DROP TABLE IF EXISTS tmp_hourly_fluid;

SELECT 'STEP 6 DONE: fluid_input filled (vaso drugs only)' AS progress;


-- ============================================================================
-- STEP 7: 清理
-- ============================================================================
DROP TABLE IF EXISTS tmp_vaso_events;
DROP TABLE IF EXISTS tmp_hourly_drug;
DROP TABLE IF EXISTS tmp_nums;

SELECT 'STEP 7 DONE: temp tables cleaned' AS progress;


-- ============================================================================
-- STEP 8: 最终验证
-- ============================================================================
SELECT 'FINAL VERIFICATION' AS progress;

SELECT
    COUNT(*) AS total_rows,
    COUNT(DISTINCT patientunitstayid) AS total_patients,
    SUM(is_on_vasopressor) AS vasopressor_hours,
    SUM(norepinephrine > 0) AS nor_hours,
    SUM(epinephrine > 0) AS epi_hours,
    SUM(phenylephrine > 0) AS phe_hours,
    SUM(dopamine > 0) AS dop_hours,
    SUM(vasopressin > 0) AS vas_hours,
    SUM(fluid_input > 0) AS fluid_hours,
    ROUND(AVG(norepinephrine_equivalent), 4) AS avg_nee,
    ROUND(AVG(fluid_input), 2) AS avg_fluid
FROM eicu_sepsis_patient_action;

SELECT
    ROUND(AVG(cnt), 1) AS avg_hours_per_patient,
    MIN(cnt) AS min_hours,
    MAX(cnt) AS max_hours
FROM (
    SELECT patientunitstayid, COUNT(*) AS cnt
    FROM eicu_sepsis_patient_action
    GROUP BY patientunitstayid
) sub;

SELECT
    ROUND(AVG(CASE WHEN norepinephrine > 0 THEN norepinephrine END), 4) AS avg_nor_mcg,
    ROUND(AVG(CASE WHEN epinephrine > 0 THEN epinephrine END), 4) AS avg_epi_mcg,
    ROUND(AVG(CASE WHEN phenylephrine > 0 THEN phenylephrine END), 4) AS avg_phe_mcg,
    ROUND(AVG(CASE WHEN dopamine > 0 THEN dopamine END), 4) AS avg_dop_mcg,
    ROUND(AVG(CASE WHEN vasopressin > 0 THEN vasopressin END), 6) AS avg_vas_units
FROM eicu_sepsis_patient_action;

-- 验证患者245240（用户测试案例）
SELECT * FROM eicu_sepsis_patient_action
WHERE patientunitstayid = 245240
ORDER BY action_hour
LIMIT 30;

SELECT 'ALL DONE!' AS progress;
