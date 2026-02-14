-- ============================================================================
-- 多巴胺给药时间段提取脚本（修复版）
-- 功能：从 ICU.inputevents 表中提取多巴胺的给药时间段和剂量，生成新表
-- 原始脚本来自：mimic-code/mimic-iv/concepts/medication/dopamine.sql
-- 
-- 实际表结构：
--   - 使用 stay_id（不是 icustay_id）
--   - 使用 starttime/endtime（不是 charttime）
--   - 使用 statusdescription（不是 stopped）
-- ============================================================================

-- 第一步：删除旧表（如果存在）
IF OBJECT_ID('Derived.medication_dopamine', 'U') IS NOT NULL
    DROP TABLE Derived.medication_dopamine;

PRINT '第一步完成：删除旧表';

-- 第二步：创建新表
CREATE TABLE Derived.medication_dopamine (
    stay_id INT NOT NULL,
    vasonum INT NOT NULL,
    starttime DATETIME2 NOT NULL,
    endtime DATETIME2 NOT NULL,
    duration_hours INT,
    PRIMARY KEY (stay_id, vasonum)
);

PRINT '第二步完成：创建新表';

-- 第三步：从 ICU.inputevents 获取多巴胺给药数据
WITH vasomv1 AS (
    SELECT
        stay_id,
        starttime,
        -- 判断是否为多巴胺给药（itemid = 221662）
        MAX(CASE WHEN itemid = 221662 THEN 1 ELSE 0 END) AS vaso,
        -- 判断是否已停止给药（根据 statusdescription）
        MAX(CASE WHEN itemid = 221662 AND (statusdescription = 'Stopped' OR statusdescription LIKE 'D/C%') THEN 1 ELSE 0 END) AS vaso_stopped,
        -- 判断是否有给药速率
        MAX(CASE WHEN itemid = 221662 AND rate IS NOT NULL THEN 1 ELSE 0 END) AS vaso_null,
        -- 获取给药速率
        MAX(CASE WHEN itemid = 221662 THEN rate ELSE NULL END) AS vaso_rate,
        -- 获取给药量
        MAX(CASE WHEN itemid = 221662 THEN amount ELSE NULL END) AS vaso_amount
    FROM ICU.inputevents
    WHERE itemid = 221662  -- 多巴胺的 itemid
    GROUP BY stay_id, starttime
),
-- 第二步：为每个给药段分配分区号
vasomv2 AS (
    SELECT 
        v.*,
        SUM(vaso_null) OVER (PARTITION BY stay_id ORDER BY starttime) AS vaso_partition
    FROM vasomv1 v
),
-- 第三步：填补空值（使用前一个非空值）
vasomv3 AS (
    SELECT 
        v.*,
        FIRST_VALUE(vaso_rate) OVER (PARTITION BY stay_id, vaso_partition ORDER BY starttime) AS vaso_prevrate_ifnull
    FROM vasomv2 v
),
-- 第四步：标记给药开始时间
vasomv4 AS (
    SELECT
        stay_id,
        starttime,
        vaso,
        vaso_rate,
        vaso_amount,
        vaso_stopped,
        vaso_prevrate_ifnull,
        -- 标记给药开始
        CASE
            WHEN vaso = 0 THEN NULL
            -- 如果这是第一次给药
            WHEN vaso_rate > 0 AND LAG(vaso_prevrate_ifnull, 1) OVER (PARTITION BY stay_id, vaso, vaso_null ORDER BY starttime) IS NULL THEN 1
            -- 如果前面是一串0
            WHEN vaso_rate = 0 AND LAG(vaso_prevrate_ifnull, 1) OVER (PARTITION BY stay_id, vaso ORDER BY starttime) = 0 THEN 0
            -- 如果前面是一串NULL
            WHEN vaso_prevrate_ifnull = 0 AND LAG(vaso_prevrate_ifnull, 1) OVER (PARTITION BY stay_id, vaso ORDER BY starttime) = 0 THEN 0
            -- 如果前一个速率是0，标记为新的开始
            WHEN LAG(vaso_prevrate_ifnull, 1) OVER (PARTITION BY stay_id, vaso ORDER BY starttime) = 0 THEN 1
            -- 如果前一个给药已停止，标记为新的开始
            WHEN LAG(vaso_stopped, 1) OVER (PARTITION BY stay_id, vaso ORDER BY starttime) = 1 THEN 1
            -- 如果时间间隔超过4小时，标记为新的开始
            WHEN DATEDIFF(HOUR, LAG(starttime, 1) OVER (PARTITION BY stay_id, vaso ORDER BY starttime), starttime) > 4 THEN 1
            ELSE NULL
        END AS vaso_start
    FROM vasomv3
),
-- 第五步：传播开始标记
vasomv5 AS (
    SELECT 
        v.*,
        SUM(vaso_start) OVER (PARTITION BY stay_id, vaso ORDER BY starttime) AS vaso_first
    FROM vasomv4 v
),
-- 第六步：标记给药结束时间
vasomv6 AS (
    SELECT 
        v.*,
        CASE
            WHEN vaso = 0 THEN NULL
            -- 如果给药已停止，标记为结束
            WHEN vaso_stopped = 1 THEN vaso_first
            -- 如果速率为0，标记为结束
            WHEN vaso_rate = 0 THEN vaso_first
            -- 如果这是最后一条记录，标记为结束
            WHEN LEAD(starttime, 1) OVER (PARTITION BY stay_id, vaso ORDER BY starttime) IS NULL THEN vaso_first
            ELSE NULL
        END AS vaso_stop
    FROM vasomv5 v
)
-- 第四步：聚合给药时间段并插入新表
INSERT INTO Derived.medication_dopamine (stay_id, vasonum, starttime, endtime, duration_hours)
SELECT
    stay_id,
    -- 生成序列号
    ROW_NUMBER() OVER (PARTITION BY stay_id ORDER BY dopamine_starttime) AS vasonum,
    dopamine_starttime AS starttime,
    dopamine_endtime AS endtime,
    DATEDIFF(HOUR, dopamine_starttime, dopamine_endtime) AS duration_hours
FROM (
    -- 将多个给药记录聚合为一个时间段
    SELECT
        stay_id,
        -- 第一个非空速率时间作为开始时间
        MIN(CASE WHEN vaso_rate IS NOT NULL THEN starttime ELSE NULL END) AS dopamine_starttime,
        -- 第一个开始和结束标记一致的时间作为结束时间
        MIN(CASE WHEN vaso_first = vaso_stop THEN starttime ELSE NULL END) AS dopamine_endtime
    FROM vasomv6
    WHERE vaso_first IS NOT NULL  -- 排除无效数据
        AND vaso_first != 0  -- 排除只有速率为0的情况
        AND stay_id IS NOT NULL  -- 排除浮动入院
    GROUP BY stay_id, vaso_first
    HAVING 
        -- 确保开始时间不等于结束时间
        MIN(starttime) != MIN(CASE WHEN vaso_first = vaso_stop THEN starttime ELSE NULL END)
        AND MAX(vaso_rate) > 0  -- 确保速率大于0
) t
ORDER BY stay_id, vasonum;

PRINT '第三步完成：插入数据';

-- 第五步：创建索引
CREATE INDEX idx_stay_id ON Derived.medication_dopamine(stay_id);
CREATE INDEX idx_starttime ON Derived.medication_dopamine(starttime);

PRINT '第四步完成：创建索引';

-- 第六步：验证数据
PRINT '========== 数据验证 ==========';
SELECT 
    '总记录数' AS metric,
    COUNT(*) AS value
FROM Derived.medication_dopamine
UNION ALL
SELECT 
    '患者数',
    COUNT(DISTINCT stay_id)
FROM Derived.medication_dopamine
UNION ALL
SELECT 
    '平均给药时长(小时)',
    ROUND(AVG(CAST(duration_hours AS FLOAT)), 2)
FROM Derived.medication_dopamine;

-- 第七步：显示样本数据
PRINT '========== 样本数据（前10条）==========';
SELECT TOP 10 *
FROM Derived.medication_dopamine
ORDER BY stay_id, vasonum;

PRINT '========== 执行完成 ==========';
