-- Update fluid_input in mimic_sepsis_patient_action
-- Step 1: Clear fluid_input
-- Step 2: Group inputevents by stay_id + linkorderid, get min starttime and max endtime
-- Step 3: Distribute totalamount proportionally to each hour, then sum

-- Step 1: Clear
UPDATE dbo.mimic_sepsis_patient_action
SET fluid_input = 0;
GO

-- Step 2 & 3: Calculate and update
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
