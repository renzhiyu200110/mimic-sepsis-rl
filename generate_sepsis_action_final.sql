-- ============================================================================
-- Sepsis Patient Action Table - Final Version
-- Step 1: Create action table with vasopressor amounts (vaso_amount, mg/units)
-- Step 2: Update fluid_input using linkorderid grouping + totalamount
-- ============================================================================

-- ======================== STEP 1: Action Table ========================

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
    -- NEE (units: mg-equivalent)
    ISNULL(nor.hourly_amount, 0) * 1.0
    + ISNULL(epi.hourly_amount, 0) * 1.0
    + ISNULL(phe.hourly_amount, 0) / 10.0
    + ISNULL(dop.hourly_amount, 0) / 100.0
    + ISNULL(vas.hourly_amount, 0) * 2.5
    + ISNULL(ang.hourly_amount, 0) * 10.0 AS norepinephrine_equivalent,
    0 AS fluid_input,  -- placeholder, updated in Step 2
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
LEFT JOIN ang_agg ang ON ph.stay_id = ang.stay_id AND ph.action_time = ang.action_time;
GO

-- Index
CREATE INDEX idx_subject_stay ON dbo.mimic_sepsis_patient_action(subject_id, stay_id);
CREATE INDEX idx_action_time ON dbo.mimic_sepsis_patient_action(action_time);
CREATE INDEX idx_is_on_vasopressor ON dbo.mimic_sepsis_patient_action(is_on_vasopressor);
GO

-- ======================== STEP 2: Update fluid_input ========================
-- Group inputevents by stay_id + linkorderid
-- Find min(starttime), max(endtime) per group
-- Distribute totalamount proportionally to each hour

WITH fluid_orders AS (
    SELECT 
        ie.stay_id,
        ie.linkorderid,
        MIN(ie.starttime) AS order_starttime,
        MAX(ie.endtime) AS order_endtime,
        MAX(ie.totalamount) AS totalamount
    FROM ICU.inputevents ie
    INNER JOIN (
        SELECT DISTINCT stay_id FROM dbo.mimic_sepsis_patient_action
    ) sp ON ie.stay_id = sp.stay_id
    WHERE ie.totalamount IS NOT NULL
      AND ie.totalamount > 0
    GROUP BY ie.stay_id, ie.linkorderid
    HAVING MIN(ie.starttime) < MAX(ie.endtime)
),
patient_action_hours AS (
    SELECT DISTINCT
        stay_id,
        action_time
    FROM dbo.mimic_sepsis_patient_action
),
fluid_hourly AS (
    SELECT 
        ph.stay_id,
        ph.action_time,
        SUM(
            fo.totalamount
            * DATEDIFF(MINUTE,
                CASE WHEN fo.order_starttime > ph.action_time THEN fo.order_starttime ELSE ph.action_time END,
                CASE WHEN fo.order_endtime < DATEADD(HOUR, 1, ph.action_time) THEN fo.order_endtime ELSE DATEADD(HOUR, 1, ph.action_time) END
              )
            / NULLIF(CAST(DATEDIFF(MINUTE, fo.order_starttime, fo.order_endtime) AS FLOAT), 0)
        ) AS hourly_fluid
    FROM patient_action_hours ph
    INNER JOIN fluid_orders fo ON ph.stay_id = fo.stay_id
    WHERE fo.order_starttime < DATEADD(HOUR, 1, ph.action_time)
      AND fo.order_endtime > ph.action_time
    GROUP BY ph.stay_id, ph.action_time
)
UPDATE a
SET a.fluid_input = ISNULL(f.hourly_fluid, 0)
FROM dbo.mimic_sepsis_patient_action a
INNER JOIN fluid_hourly f ON a.stay_id = f.stay_id AND a.action_time = f.action_time;
GO

-- ======================== Verify ========================
SELECT 
    COUNT(*) AS total_records,
    COUNT(DISTINCT subject_id) AS patient_count,
    COUNT(DISTINCT stay_id) AS stay_count,
    SUM(CASE WHEN is_on_vasopressor = 1 THEN 1 ELSE 0 END) AS vasopressor_hours,
    SUM(CASE WHEN norepinephrine > 0 THEN 1 ELSE 0 END) AS nor_hours,
    SUM(CASE WHEN epinephrine > 0 THEN 1 ELSE 0 END) AS epi_hours,
    SUM(CASE WHEN phenylephrine > 0 THEN 1 ELSE 0 END) AS phe_hours,
    SUM(CASE WHEN dopamine > 0 THEN 1 ELSE 0 END) AS dop_hours,
    SUM(CASE WHEN vasopressin > 0 THEN 1 ELSE 0 END) AS vas_hours,
    SUM(CASE WHEN angiotensin > 0 THEN 1 ELSE 0 END) AS ang_hours,
    SUM(CASE WHEN fluid_input > 0 THEN 1 ELSE 0 END) AS fluid_hours
FROM dbo.mimic_sepsis_patient_action;
