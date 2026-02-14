-- ============================================================================
-- 脓毒症患者药物行动表生成脚本 V3
-- 功能：生成脓毒症患者的小时级别药物使用和液体输入时间序列
-- 核心逻辑：vaso_amount（药物总量mg）按时间比例分配到每个整点小时后累加
-- 
-- 分配逻辑示例：
--   一条记录 starttime=09:40, endtime=11:20, vaso_amount=100mg
--   总时长=100分钟，跨越3个小时：
--     09:00-10:00 → 20分钟 → 100 * 20/100 = 20mg
--     10:00-11:00 → 60分钟 → 100 * 60/100 = 60mg
--     11:00-12:00 → 20分钟 → 100 * 20/100 = 20mg
--   同一小时内多条记录的分配量相加
-- ============================================================================

DROP TABLE IF EXISTS dbo.mimic_sepsis_patient_action;
GO

CREATE TABLE dbo.mimic_sepsis_patient_action (
    subject_id INT NOT NULL,
    stay_id INT NOT NULL,
    hadm_id INT,
    action_hour INT NOT NULL,
    action_time DATETIME NOT NULL,
    norepinephrine FLOAT,
    epinephrine FLOAT,
    phenylephrine FLOAT,
    dopamine FLOAT,
    vasopressin FLOAT,
    angiotensin FLOAT,
    norepinephrine_equivalent FLOAT,
    fluid_input FLOAT,
    is_on_vasopressor INT,
    PRIMARY KEY (subject_id, stay_id, action_hour)
);
GO

WITH sepsis_patients AS (
    SELECT DISTINCT
        s.subject_id,
        s.stay_id,
        d.hadm_id,
        d.icu_intime,
        d.icu_outtime
    FROM Derived.sepsis_sepsis3 s
    INNER JOIN Derived.icustay_detail d ON s.stay_id = d.stay_id
),

-- 生成整点小时序列
patient_hours AS (
    SELECT 
        sp.subject_id,
        sp.stay_id,
        sp.hadm_id,
        sp.icu_intime,
        sp.icu_outtime,
        DATEADD(HOUR, DATEDIFF(HOUR, 0, sp.icu_intime), 0) AS aligned_intime,
        DATEADD(HOUR, DATEDIFF(HOUR, 0, sp.icu_outtime), 0) AS aligned_outtime
    FROM sepsis_patients sp
),
patient_hours_expanded AS (
    SELECT 
        ph.subject_id,
        ph.stay_id,
        ph.hadm_id,
        ph.icu_intime,
        ph.icu_outtime,
        hours.hour_num AS action_hour,
        DATEADD(HOUR, hours.hour_num, ph.aligned_intime) AS action_time
    FROM patient_hours ph
    CROSS JOIN (
        SELECT TOP 1000 ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1 AS hour_num
        FROM master..spt_values
    ) hours
    WHERE DATEADD(HOUR, hours.hour_num, ph.aligned_intime) <= ph.aligned_outtime
),

-- ============================================================================
-- 药物 vaso_amount 按时间比例分配到每个整点小时
-- 公式：某小时分配量 = vaso_amount * (此小时内的分钟数 / 记录总分钟数)
-- 同一小时内多条记录的分配量 SUM 累加
-- ============================================================================

-- 去甲肾上腺素
nor_agg AS (
    SELECT 
        ph.stay_id,
        ph.action_time,
        SUM(
            CAST(nor.vaso_amount AS FLOAT)
            * DATEDIFF(MINUTE,
                CASE WHEN nor.starttime > ph.action_time THEN nor.starttime ELSE ph.action_time END,
                CASE WHEN nor.endtime < DATEADD(HOUR, 1, ph.action_time) THEN nor.endtime ELSE DATEADD(HOUR, 1, ph.action_time) END
              )
            / NULLIF(CAST(DATEDIFF(MINUTE, nor.starttime, nor.endtime) AS FLOAT), 0)
        ) AS hourly_amount
    FROM patient_hours_expanded ph
    INNER JOIN Derived.medication_norepinephrine nor ON ph.stay_id = nor.stay_id
    WHERE nor.starttime < DATEADD(HOUR, 1, ph.action_time)
      AND nor.endtime > ph.action_time
      AND nor.starttime < nor.endtime
    GROUP BY ph.stay_id, ph.action_time
),

-- 肾上腺素
epi_agg AS (
    SELECT 
        ph.stay_id,
        ph.action_time,
        SUM(
            CAST(epi.vaso_amount AS FLOAT)
            * DATEDIFF(MINUTE,
                CASE WHEN epi.starttime > ph.action_time THEN epi.starttime ELSE ph.action_time END,
                CASE WHEN epi.endtime < DATEADD(HOUR, 1, ph.action_time) THEN epi.endtime ELSE DATEADD(HOUR, 1, ph.action_time) END
              )
            / NULLIF(CAST(DATEDIFF(MINUTE, epi.starttime, epi.endtime) AS FLOAT), 0)
        ) AS hourly_amount
    FROM patient_hours_expanded ph
    INNER JOIN Derived.medication_epinephrine epi ON ph.stay_id = epi.stay_id
    WHERE epi.starttime < DATEADD(HOUR, 1, ph.action_time)
      AND epi.endtime > ph.action_time
      AND epi.starttime < epi.endtime
    GROUP BY ph.stay_id, ph.action_time
),

-- 去氧肾上腺素
phe_agg AS (
    SELECT 
        ph.stay_id,
        ph.action_time,
        SUM(
            CAST(phe.vaso_amount AS FLOAT)
            * DATEDIFF(MINUTE,
                CASE WHEN phe.starttime > ph.action_time THEN phe.starttime ELSE ph.action_time END,
                CASE WHEN phe.endtime < DATEADD(HOUR, 1, ph.action_time) THEN phe.endtime ELSE DATEADD(HOUR, 1, ph.action_time) END
              )
            / NULLIF(CAST(DATEDIFF(MINUTE, phe.starttime, phe.endtime) AS FLOAT), 0)
        ) AS hourly_amount
    FROM patient_hours_expanded ph
    INNER JOIN Derived.medication_phenylephrine phe ON ph.stay_id = phe.stay_id
    WHERE phe.starttime < DATEADD(HOUR, 1, ph.action_time)
      AND phe.endtime > ph.action_time
      AND phe.starttime < phe.endtime
    GROUP BY ph.stay_id, ph.action_time
),

-- 多巴胺
dop_agg AS (
    SELECT 
        ph.stay_id,
        ph.action_time,
        SUM(
            CAST(dop.vaso_amount AS FLOAT)
            * DATEDIFF(MINUTE,
                CASE WHEN dop.starttime > ph.action_time THEN dop.starttime ELSE ph.action_time END,
                CASE WHEN dop.endtime < DATEADD(HOUR, 1, ph.action_time) THEN dop.endtime ELSE DATEADD(HOUR, 1, ph.action_time) END
              )
            / NULLIF(CAST(DATEDIFF(MINUTE, dop.starttime, dop.endtime) AS FLOAT), 0)
        ) AS hourly_amount
    FROM patient_hours_expanded ph
    INNER JOIN Derived.medication_dopamine dop ON ph.stay_id = dop.stay_id
    WHERE dop.starttime < DATEADD(HOUR, 1, ph.action_time)
      AND dop.endtime > ph.action_time
      AND dop.starttime < dop.endtime
    GROUP BY ph.stay_id, ph.action_time
),

-- 血管加压素（时间字段：vaso_start / vaso_end）
vas_agg AS (
    SELECT 
        ph.stay_id,
        ph.action_time,
        SUM(
            CAST(vas.vaso_amount AS FLOAT)
            * DATEDIFF(MINUTE,
                CASE WHEN vas.vaso_start > ph.action_time THEN vas.vaso_start ELSE ph.action_time END,
                CASE WHEN vas.vaso_end < DATEADD(HOUR, 1, ph.action_time) THEN vas.vaso_end ELSE DATEADD(HOUR, 1, ph.action_time) END
              )
            / NULLIF(CAST(DATEDIFF(MINUTE, vas.vaso_start, vas.vaso_end) AS FLOAT), 0)
        ) AS hourly_amount
    FROM patient_hours_expanded ph
    INNER JOIN Derived.medication_vasopressin vas ON ph.stay_id = vas.stay_id
    WHERE vas.vaso_start < DATEADD(HOUR, 1, ph.action_time)
      AND vas.vaso_end > ph.action_time
      AND vas.vaso_start < vas.vaso_end
    GROUP BY ph.stay_id, ph.action_time
),

-- 血管紧张素II
ang_agg AS (
    SELECT 
        ph.stay_id,
        ph.action_time,
        SUM(
            CAST(ang.vaso_amount AS FLOAT)
            * DATEDIFF(MINUTE,
                CASE WHEN ang.starttime > ph.action_time THEN ang.starttime ELSE ph.action_time END,
                CASE WHEN ang.endtime < DATEADD(HOUR, 1, ph.action_time) THEN ang.endtime ELSE DATEADD(HOUR, 1, ph.action_time) END
              )
            / NULLIF(CAST(DATEDIFF(MINUTE, ang.starttime, ang.endtime) AS FLOAT), 0)
        ) AS hourly_amount
    FROM patient_hours_expanded ph
    INNER JOIN Derived.angiotensin ang ON ph.stay_id = ang.stay_id
    WHERE ang.starttime < DATEADD(HOUR, 1, ph.action_time)
      AND ang.endtime > ph.action_time
      AND ang.starttime < ang.endtime
    GROUP BY ph.stay_id, ph.action_time
),

-- 液体输入：amount按时间比例分配
fluid_agg AS (
    SELECT 
        ph.stay_id,
        ph.action_time,
        SUM(
            CAST(ie.amount AS FLOAT)
            * DATEDIFF(MINUTE,
                CASE WHEN ie.starttime > ph.action_time THEN ie.starttime ELSE ph.action_time END,
                CASE WHEN ie.endtime < DATEADD(HOUR, 1, ph.action_time) THEN ie.endtime ELSE DATEADD(HOUR, 1, ph.action_time) END
              )
            / NULLIF(CAST(DATEDIFF(MINUTE, ie.starttime, ie.endtime) AS FLOAT), 0)
        ) AS hourly_fluid
    FROM patient_hours_expanded ph
    INNER JOIN ICU.inputevents ie ON ph.stay_id = ie.stay_id
    WHERE ie.starttime < DATEADD(HOUR, 1, ph.action_time)
      AND ie.endtime > ph.action_time
      AND ie.starttime < ie.endtime
      AND ie.amount IS NOT NULL
      AND ie.amount > 0
    GROUP BY ph.stay_id, ph.action_time
)

INSERT INTO dbo.mimic_sepsis_patient_action
SELECT 
    ph.subject_id,
    ph.stay_id,
    ph.hadm_id,
    ph.action_hour,
    ph.action_time,
    ISNULL(nor.hourly_amount, 0) AS norepinephrine,
    ISNULL(epi.hourly_amount, 0) AS epinephrine,
    ISNULL(phe.hourly_amount, 0) AS phenylephrine,
    ISNULL(dop.hourly_amount, 0) AS dopamine,
    ISNULL(vas.hourly_amount, 0) AS vasopressin,
    ISNULL(ang.hourly_amount, 0) AS angiotensin,
    -- NEE = 各药物每小时总量按系数计算
    ISNULL(nor.hourly_amount, 0) * 1.0
    + ISNULL(epi.hourly_amount, 0) * 1.0
    + ISNULL(phe.hourly_amount, 0) / 10.0
    + ISNULL(dop.hourly_amount, 0) / 100.0
    + ISNULL(vas.hourly_amount, 0) * 2.5
    + ISNULL(ang.hourly_amount, 0) * 10.0 AS norepinephrine_equivalent,
    ISNULL(fluid.hourly_fluid, 0) AS fluid_input,
    CASE 
        WHEN ISNULL(nor.hourly_amount, 0) > 0 
          OR ISNULL(epi.hourly_amount, 0) > 0
          OR ISNULL(phe.hourly_amount, 0) > 0
          OR ISNULL(dop.hourly_amount, 0) > 0
          OR ISNULL(vas.hourly_amount, 0) > 0
          OR ISNULL(ang.hourly_amount, 0) > 0
        THEN 1 ELSE 0 
    END AS is_on_vasopressor
FROM patient_hours_expanded ph
LEFT JOIN nor_agg nor ON ph.stay_id = nor.stay_id AND ph.action_time = nor.action_time
LEFT JOIN epi_agg epi ON ph.stay_id = epi.stay_id AND ph.action_time = epi.action_time
LEFT JOIN phe_agg phe ON ph.stay_id = phe.stay_id AND ph.action_time = phe.action_time
LEFT JOIN dop_agg dop ON ph.stay_id = dop.stay_id AND ph.action_time = dop.action_time
LEFT JOIN vas_agg vas ON ph.stay_id = vas.stay_id AND ph.action_time = vas.action_time
LEFT JOIN ang_agg ang ON ph.stay_id = ang.stay_id AND ph.action_time = ang.action_time
LEFT JOIN fluid_agg fluid ON ph.stay_id = fluid.stay_id AND ph.action_time = fluid.action_time;

-- 创建索引
CREATE INDEX idx_subject_stay ON dbo.mimic_sepsis_patient_action(subject_id, stay_id);
CREATE INDEX idx_action_time ON dbo.mimic_sepsis_patient_action(action_time);
CREATE INDEX idx_is_on_vasopressor ON dbo.mimic_sepsis_patient_action(is_on_vasopressor);
