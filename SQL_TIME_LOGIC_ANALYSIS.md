# 脓毒症患者药物行动表SQL - 时间处理逻辑详解

## 核心时间处理流程

### 第一步：获取患者的ICU住院时间范围

```sql
WITH sepsis_patients AS (
    SELECT DISTINCT
        s.subject_id,
        s.stay_id,
        d.hadm_id,
        d.icu_intime,      -- ICU入科时间
        d.icu_outtime      -- ICU出科时间
    FROM Derived.sepsis_sepsis3 s
    INNER JOIN Derived.icustay_detail d ON s.stay_id = d.stay_id
)
```

**作用**：获取每个脓毒症患者的ICU住院时间范围

**示例**：
```
患者A：
  icu_intime  = 2180-07-20 10:00:00
  icu_outtime = 2180-07-25 14:30:00
  住院时长 = 5天4.5小时
```

---

## 第二步：生成小时时间序列

### 关键代码
```sql
patient_hours AS (
    SELECT 
        sp.subject_id,
        sp.stay_id,
        sp.hadm_id,
        DATEDIFF(HOUR, sp.icu_intime, DATEADD(HOUR, hours.hour_num, sp.icu_intime)) AS action_hour,
        DATEADD(HOUR, hours.hour_num, sp.icu_intime) AS action_time
    FROM sepsis_patients sp
    CROSS JOIN (
        SELECT TOP 1000 ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1 AS hour_num
        FROM master..spt_values
    ) hours
    WHERE DATEADD(HOUR, hours.hour_num, sp.icu_intime) <= sp.icu_outtime
)
```

### 逐行解析

#### 1. 生成小时序列
```sql
SELECT TOP 1000 ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1 AS hour_num
FROM master..spt_values
```

**作用**：生成 0 到 999 的数字序列

**结果**：
```
hour_num
0
1
2
3
...
999
```

#### 2. 计算每一小时的时间戳
```sql
DATEADD(HOUR, hours.hour_num, sp.icu_intime) AS action_time
```

**作用**：从ICU入科时间开始，每次加1小时

**示例**（患者A）：
```
hour_num = 0  →  action_time = 2180-07-20 10:00:00 + 0小时 = 2180-07-20 10:00:00
hour_num = 1  →  action_time = 2180-07-20 10:00:00 + 1小时 = 2180-07-20 11:00:00
hour_num = 2  →  action_time = 2180-07-20 10:00:00 + 2小时 = 2180-07-20 12:00:00
hour_num = 3  →  action_time = 2180-07-20 10:00:00 + 3小时 = 2180-07-20 13:00:00
...
hour_num = 122 → action_time = 2180-07-20 10:00:00 + 122小时 = 2180-07-25 12:00:00
```

#### 3. 计算从入科起的小时数
```sql
DATEDIFF(HOUR, sp.icu_intime, DATEADD(HOUR, hours.hour_num, sp.icu_intime)) AS action_hour
```

**作用**：计算该时间点距离ICU入科有多少小时

**示例**（患者A）：
```
action_time = 2180-07-20 10:00:00  →  action_hour = DATEDIFF(HOUR, 2180-07-20 10:00:00, 2180-07-20 10:00:00) = 0
action_time = 2180-07-20 11:00:00  →  action_hour = DATEDIFF(HOUR, 2180-07-20 10:00:00, 2180-07-20 11:00:00) = 1
action_time = 2180-07-20 12:00:00  →  action_hour = DATEDIFF(HOUR, 2180-07-20 10:00:00, 2180-07-20 12:00:00) = 2
action_time = 2180-07-25 12:00:00  →  action_hour = DATEDIFF(HOUR, 2180-07-20 10:00:00, 2180-07-25 12:00:00) = 122
```

#### 4. 时间范围过滤
```sql
WHERE DATEADD(HOUR, hours.hour_num, sp.icu_intime) <= sp.icu_outtime
```

**作用**：只保留在ICU住院期间的小时记录

**示例**（患者A）：
```
icu_outtime = 2180-07-25 14:30:00

hour_num = 122  →  action_time = 2180-07-25 12:00:00  ✓ 保留（12:00 <= 14:30）
hour_num = 123  →  action_time = 2180-07-25 13:00:00  ✓ 保留（13:00 <= 14:30）
hour_num = 124  →  action_time = 2180-07-25 14:00:00  ✓ 保留（14:00 <= 14:30）
hour_num = 125  →  action_time = 2180-07-25 15:00:00  ✗ 删除（15:00 > 14:30）
```

**最终结果**：患者A生成 0-124 共125条小时记录

---

## 第三步：药物数据聚合（以去甲肾上腺素为例）

### 关键代码
```sql
nor_agg AS (
    SELECT 
        sp.stay_id,
        DATEADD(HOUR, DATEDIFF(HOUR, 0, nor.starttime), 0) AS action_time,
        AVG(CAST(nor.vaso_rate AS FLOAT)) AS avg_norepinephrine
    FROM sepsis_patients sp
    INNER JOIN Derived.medication_norepinephrine nor ON sp.stay_id = nor.stay_id
    WHERE nor.starttime >= sp.icu_intime AND nor.endtime <= sp.icu_outtime
    GROUP BY sp.stay_id, DATEADD(HOUR, DATEDIFF(HOUR, 0, nor.starttime), 0)
)
```

### 时间处理步骤

#### 1. 时间对齐（小时对齐）
```sql
DATEADD(HOUR, DATEDIFF(HOUR, 0, nor.starttime), 0) AS action_time
```

**作用**：将任意时间戳对齐到整点小时

**示例**：
```
原始时间                    →  对齐后时间
2180-07-20 10:15:30        →  2180-07-20 10:00:00
2180-07-20 10:45:45        →  2180-07-20 10:00:00
2180-07-20 11:00:00        →  2180-07-20 11:00:00
2180-07-20 11:30:15        →  2180-07-20 11:00:00
```

**原理**：
```
DATEDIFF(HOUR, 0, nor.starttime)
  = 从1900-01-01 00:00:00到nor.starttime的小时数

DATEADD(HOUR, 小时数, 0)
  = 从1900-01-01 00:00:00加上这些小时
  = 结果是整点时间
```

#### 2. 时间范围过滤
```sql
WHERE nor.starttime >= sp.icu_intime AND nor.endtime <= sp.icu_outtime
```

**作用**：只保留在ICU住院期间的药物记录

**示例**（患者A）：
```
icu_intime  = 2180-07-20 10:00:00
icu_outtime = 2180-07-25 14:30:00

药物记录1：starttime = 2180-07-20 09:00:00, endtime = 2180-07-20 11:00:00
  ✗ 删除（starttime 09:00 < icu_intime 10:00）

药物记录2：starttime = 2180-07-20 10:30:00, endtime = 2180-07-20 12:00:00
  ✓ 保留（10:30 >= 10:00 AND 12:00 <= 14:30）

药物记录3：starttime = 2180-07-25 13:00:00, endtime = 2180-07-25 15:00:00
  ✗ 删除（endtime 15:00 > icu_outtime 14:30）
```

#### 3. 按小时分组聚合
```sql
GROUP BY sp.stay_id, DATEADD(HOUR, DATEDIFF(HOUR, 0, nor.starttime), 0)
```

**作用**：同一小时内的多条药物记录取平均值

**示例**：
```
2180-07-20 10:00:00 这一小时内的药物记录：
  记录1：starttime = 2180-07-20 10:15:00, vaso_rate = 5.0
  记录2：starttime = 2180-07-20 10:30:00, vaso_rate = 6.0
  记录3：starttime = 2180-07-20 10:45:00, vaso_rate = 7.0
  
  聚合结果：
  action_time = 2180-07-20 10:00:00
  avg_norepinephrine = (5.0 + 6.0 + 7.0) / 3 = 6.0
```

---

## 第四步：最终数据关联

### 关键代码
```sql
FROM patient_hours ph
LEFT JOIN nor_agg nor ON ph.stay_id = nor.stay_id AND ph.action_time = nor.action_time
LEFT JOIN epi_agg epi ON ph.stay_id = epi.stay_id AND ph.action_time = epi.action_time
...
```

### 关联逻辑

**作用**：将每一小时的时间序列与药物数据关联

**示例**：
```
patient_hours 表：
stay_id | action_time           | action_hour
1       | 2180-07-20 10:00:00   | 0
1       | 2180-07-20 11:00:00   | 1
1       | 2180-07-20 12:00:00   | 2

nor_agg 表：
stay_id | action_time           | avg_norepinephrine
1       | 2180-07-20 10:00:00   | 5.0
1       | 2180-07-20 12:00:00   | 6.5

关联结果：
stay_id | action_time           | action_hour | norepinephrine
1       | 2180-07-20 10:00:00   | 0           | 5.0      ✓ 匹配
1       | 2180-07-20 11:00:00   | 1           | 0        ✗ 无匹配，设为0
1       | 2180-07-20 12:00:00   | 2           | 6.5      ✓ 匹配
```

---

## 完整时间处理流程图

```
患者入科时间                    患者出科时间
    ↓                              ↓
2180-07-20 10:00:00 ←→ 2180-07-25 14:30:00
    |                              |
    +--→ 生成小时序列 ←--+
         |                |
         hour_num=0       hour_num=1       hour_num=2  ...  hour_num=124
         |                |                |                |
         ↓                ↓                ↓                ↓
    10:00:00         11:00:00         12:00:00  ...  14:00:00
    (action_hour=0)  (action_hour=1)  (action_hour=2) (action_hour=124)
         |                |                |                |
         +────────────────+────────────────+────────────────+
                          |
                    关联药物数据
                          |
         +────────────────+────────────────+────────────────+
         |                |                |                |
    nor=5.0          nor=0            nor=6.5  ...     nor=0
    epi=0            epi=2.0          epi=0            epi=0
    ...              ...              ...              ...
```

---

## 关键时间判断点

### 1. 患者是否在ICU住院期间？
```sql
WHERE DATEADD(HOUR, hours.hour_num, sp.icu_intime) <= sp.icu_outtime
```
✓ 判断：生成的小时时间 <= 出科时间

### 2. 药物记录是否在ICU住院期间？
```sql
WHERE nor.starttime >= sp.icu_intime AND nor.endtime <= sp.icu_outtime
```
✓ 判断：药物开始时间 >= 入科时间 AND 药物结束时间 <= 出科时间

### 3. 药物数据是否属于该小时？
```sql
ON ph.stay_id = nor.stay_id AND ph.action_time = nor.action_time
```
✓ 判断：同一患者 AND 同一小时时间戳

---

## 实际例子

### 患者B的完整处理过程

**患者信息**：
```
subject_id = 10002
stay_id = 39554
icu_intime = 2180-07-21 08:00:00
icu_outtime = 2180-07-21 20:00:00
住院时长 = 12小时
```

**生成的小时序列**：
```
action_hour | action_time
0           | 2180-07-21 08:00:00
1           | 2180-07-21 09:00:00
2           | 2180-07-21 10:00:00
3           | 2180-07-21 11:00:00
...
11          | 2180-07-21 19:00:00
(12         | 2180-07-21 20:00:00 - 被过滤掉，因为 20:00 > 20:00 不成立)
```

**去甲肾上腺素原始数据**：
```
starttime              | endtime                | vaso_rate
2180-07-21 08:15:00   | 2180-07-21 10:30:00   | 5.0
2180-07-21 08:45:00   | 2180-07-21 10:15:00   | 4.5
2180-07-21 10:00:00   | 2180-07-21 12:00:00   | 6.0
2180-07-21 15:30:00   | 2180-07-21 17:45:00   | 7.5
```

**时间对齐后**：
```
原始starttime          | 对齐后action_time
2180-07-21 08:15:00   | 2180-07-21 08:00:00
2180-07-21 08:45:00   | 2180-07-21 08:00:00
2180-07-21 10:00:00   | 2180-07-21 10:00:00
2180-07-21 15:30:00   | 2180-07-21 15:00:00
```

**按小时分组聚合**：
```
action_time           | avg_norepinephrine
2180-07-21 08:00:00   | (5.0 + 4.5) / 2 = 4.75
2180-07-21 10:00:00   | 6.0
2180-07-21 15:00:00   | 7.5
```

**最终关联结果**：
```
action_hour | action_time           | norepinephrine
0           | 2180-07-21 08:00:00   | 4.75
1           | 2180-07-21 09:00:00   | 0
2           | 2180-07-21 10:00:00   | 6.0
3           | 2180-07-21 11:00:00   | 0
...
7           | 2180-07-21 15:00:00   | 7.5
8           | 2180-07-21 16:00:00   | 0
...
11          | 2180-07-21 19:00:00   | 0
```

---

## 总结

### 三个关键时间判断

| 步骤 | 判断条件 | 作用 |
|------|---------|------|
| 1. 生成序列 | `action_time <= icu_outtime` | 只生成住院期间的小时 |
| 2. 过滤药物 | `starttime >= icu_intime AND endtime <= icu_outtime` | 只保留住院期间的药物 |
| 3. 关联数据 | `action_time = 对齐后的药物时间` | 将药物数据关联到对应小时 |

### 时间对齐的目的

将不同的时间戳（如10:15、10:30、10:45）都对齐到整点（10:00），便于按小时聚合数据。
