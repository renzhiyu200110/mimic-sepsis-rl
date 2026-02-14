# 状态表和动作表的时间匹配逻辑详解

## 问题核心

你提出的问题非常关键：
- **状态表**：病人在某个时间点的状态（如心率、血压等）
- **动作表**：病人在某个时间段内的动作（如药物使用，有开始时间和结束时间）

这两者的时间维度不同，需要不同的匹配策略。

---

## 一、状态表的时间判断逻辑

### 1. 状态表的数据特点

状态表中的数据来自各种测量表，每条记录都有一个**具体的测量时间点**：

```sql
-- 生命体征表
Derived.measurement_vital_sign
  - charttime: 2180-07-20 10:15:30  (具体的测量时间)
  - heart_rate: 85
  - systolic_bp: 120

-- 血气分析表
Derived.measurement_bg
  - charttime: 2180-07-20 10:20:45  (具体的测量时间)
  - ph: 7.35
  - pao2: 95
```

### 2. 状态表的时间对齐方式

```sql
-- 状态表中的时间对齐
DATEADD(HOUR, DATEDIFF(HOUR, 0, charttime), 0) AS state_time

示例：
charttime = 2180-07-20 10:15:30  →  state_time = 2180-07-20 10:00:00
charttime = 2180-07-20 10:45:45  →  state_time = 2180-07-20 10:00:00
charttime = 2180-07-20 11:05:00  →  state_time = 2180-07-20 11:00:00
```

### 3. 状态表的时间判断规则

```sql
-- 判断测量时间是否在ICU住院期间
WHERE charttime >= icu_intime AND charttime <= icu_outtime

示例：
icu_intime = 2180-07-20 10:00:00
icu_outtime = 2180-07-25 14:30:00

charttime = 2180-07-20 09:30:00  ✗ 删除（早于入科）
charttime = 2180-07-20 10:15:30  ✓ 保留（在范围内）
charttime = 2180-07-25 14:45:00  ✗ 删除（晚于出科）
```

### 4. 状态表的时间序列映射

```
ICU入科时间                    ICU出科时间
    ↓                              ↓
2180-07-20 10:00:00 ←→ 2180-07-25 14:30:00
    |                              |
    +--→ 生成小时序列 ←--+
         |                |
    state_hour=0      state_hour=1      state_hour=2  ...
    state_time=       state_time=       state_time=
    10:00:00          11:00:00          12:00:00
         |                |                |
    关联测量数据
         |                |                |
    charttime=        charttime=        charttime=
    10:15:30          11:05:00          12:30:45
    (对齐到10:00)     (对齐到11:00)     (对齐到12:00)
```

---

## 二、动作表的时间判断逻辑

### 1. 动作表的数据特点

动作表中的数据来自药物表，每条记录都有**开始时间和结束时间**：

```sql
-- 去甲肾上腺素表
Derived.medication_norepinephrine
  - starttime: 2180-07-20 10:30:00  (给药开始时间)
  - endtime: 2180-07-20 12:45:00    (给药结束时间)
  - vaso_rate: 5.0 mcg/kg/min

-- 血管加压素表
Derived.medication_vasopressin
  - vaso_start: 2180-07-20 11:00:00  (给药开始时间)
  - vaso_end: 2180-07-20 13:30:00    (给药结束时间)
  - vaso_rate: 2.5 units/hour
```

### 2. 动作表的时间对齐方式

```sql
-- 动作表中的时间对齐（使用开始时间）
DATEADD(HOUR, DATEDIFF(HOUR, 0, starttime), 0) AS action_time

示例：
starttime = 2180-07-20 10:30:00  →  action_time = 2180-07-20 10:00:00
starttime = 2180-07-20 10:45:00  →  action_time = 2180-07-20 10:00:00
starttime = 2180-07-20 11:15:00  →  action_time = 2180-07-20 11:00:00
```

### 3. 动作表的时间判断规则 ⚠️ 关键点

```sql
-- 判断药物给药时间是否在ICU住院期间
WHERE starttime >= icu_intime AND endtime <= icu_outtime

这里使用的是：
- starttime >= icu_intime  (给药开始时间不早于入科)
- endtime <= icu_outtime   (给药结束时间不晚于出科)
```

### 4. 动作表的时间判断示例

```
icu_intime = 2180-07-20 10:00:00
icu_outtime = 2180-07-25 14:30:00

药物记录1：
  starttime = 2180-07-20 09:00:00
  endtime = 2180-07-20 11:00:00
  ✗ 删除（starttime 09:00 < icu_intime 10:00）

药物记录2：
  starttime = 2180-07-20 10:30:00
  endtime = 2180-07-20 12:00:00
  ✓ 保留（10:30 >= 10:00 AND 12:00 <= 14:30）

药物记录3：
  starttime = 2180-07-25 13:00:00
  endtime = 2180-07-25 15:00:00
  ✗ 删除（endtime 15:00 > icu_outtime 14:30）

药物记录4：
  starttime = 2180-07-20 10:00:00
  endtime = 2180-07-25 14:30:00
  ✓ 保留（完全覆盖ICU住院期间）
```

### 5. 动作表的时间序列映射

```
ICU入科时间                    ICU出科时间
    ↓                              ↓
2180-07-20 10:00:00 ←→ 2180-07-25 14:30:00
    |                              |
    +--→ 生成小时序列 ←--+
         |                |
    action_hour=0     action_hour=1     action_hour=2  ...
    action_time=      action_time=      action_time=
    10:00:00          11:00:00          12:00:00
         |                |                |
    关联药物数据
         |                |                |
    starttime=        starttime=        starttime=
    10:30:00          11:15:00          12:45:00
    endtime=          endtime=          endtime=
    12:00:00          13:30:00          14:15:00
    (对齐到10:00)     (对齐到11:00)     (对齐到12:00)
```

---

## 三、关键区别对比

| 维度 | 状态表 | 动作表 |
|------|--------|--------|
| **数据来源** | 测量表（生命体征、血气等） | 药物表 |
| **时间特点** | 单一时间点（charttime） | 时间段（starttime-endtime） |
| **时间对齐** | 基于charttime对齐 | 基于starttime对齐 |
| **时间判断** | `charttime >= icu_intime AND charttime <= icu_outtime` | `starttime >= icu_intime AND endtime <= icu_outtime` |
| **含义** | 病人在该时间点的状态 | 病人在该时间段内的动作 |
| **聚合方式** | 同一小时内取平均值 | 同一小时内取平均值 |

---

## 四、为什么动作表中有很多0值？

### 原因分析

```
药物记录：
  starttime = 2180-07-20 10:30:00
  endtime = 2180-07-20 12:00:00
  vaso_rate = 5.0

生成的小时序列：
  action_hour=0, action_time=2180-07-20 10:00:00
  action_hour=1, action_time=2180-07-20 11:00:00
  action_hour=2, action_time=2180-07-20 12:00:00
  action_hour=3, action_time=2180-07-20 13:00:00

时间对齐后的药物时间：
  starttime=2180-07-20 10:30:00 → 对齐到 2180-07-20 10:00:00

关联结果：
  action_hour=0 (10:00:00) ✓ 匹配 → vaso_rate = 5.0
  action_hour=1 (11:00:00) ✗ 不匹配 → vaso_rate = 0
  action_hour=2 (12:00:00) ✗ 不匹配 → vaso_rate = 0
  action_hour=3 (13:00:00) ✗ 不匹配 → vaso_rate = 0
```

### 问题所在

**当前的SQL逻辑只在药物的开始小时记录药物数据，而不是在整个给药时间段内都记录。**

这导致：
- 药物只在 `starttime` 对齐的小时出现
- 其他小时都是0

---

## 五、改进方案

### 方案1：在整个给药时间段内都记录药物

```sql
-- 生成药物时间段内的所有小时
WITH medication_hours AS (
    SELECT 
        nor.stay_id,
        DATEADD(HOUR, hours.hour_num, DATEADD(HOUR, DATEDIFF(HOUR, 0, nor.starttime), 0)) AS action_time,
        AVG(CAST(nor.vaso_rate AS FLOAT)) AS avg_norepinephrine
    FROM sepsis_patients sp
    INNER JOIN Derived.medication_norepinephrine nor ON sp.stay_id = nor.stay_id
    CROSS JOIN (
        SELECT TOP 1000 ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1 AS hour_num
        FROM master..spt_values
    ) hours
    WHERE nor.starttime >= sp.icu_intime AND nor.endtime <= sp.icu_outtime
    AND DATEADD(HOUR, hours.hour_num, DATEADD(HOUR, DATEDIFF(HOUR, 0, nor.starttime), 0)) 
        <= DATEADD(HOUR, DATEDIFF(HOUR, 0, nor.endtime), 0)
    GROUP BY nor.stay_id, DATEADD(HOUR, hours.hour_num, DATEADD(HOUR, DATEDIFF(HOUR, 0, nor.starttime), 0))
)
```

### 方案2：使用时间范围匹配

```sql
-- 在关联时使用时间范围判断
LEFT JOIN medication_data med 
    ON ph.stay_id = med.stay_id 
    AND ph.action_time >= DATEADD(HOUR, DATEDIFF(HOUR, 0, med.starttime), 0)
    AND ph.action_time <= DATEADD(HOUR, DATEDIFF(HOUR, 0, med.endtime), 0)
```

---

## 六、总结

### 状态表的时间判断
- **单一时间点**：使用 `charttime`
- **判断规则**：`charttime >= icu_intime AND charttime <= icu_outtime`
- **对齐方式**：按小时对齐，同一小时内取平均值

### 动作表的时间判断
- **时间段**：使用 `starttime` 和 `endtime`
- **判断规则**：`starttime >= icu_intime AND endtime <= icu_outtime`
- **对齐方式**：按 `starttime` 对齐，但**只在开始小时记录**（这可能是导致0值的原因）

### 改进建议
如果你想让动作表在整个给药时间段内都有数据，需要修改SQL逻辑，在给药时间段内的每一小时都生成记录。
