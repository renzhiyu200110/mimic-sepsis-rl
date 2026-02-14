# 填充状态表和动作表的时间排序逻辑

## 一、动作表的时间排序

### 1. 生成小时序列的排序方式

```sql
-- 生成小时序列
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

### 2. 排序原理

```
hour_num 序列：0, 1, 2, 3, 4, ..., 999

对于患者A（icu_intime = 2180-07-20 10:00:00）：

hour_num=0   → action_time = 2180-07-20 10:00:00 (action_hour=0)
hour_num=1   → action_time = 2180-07-20 11:00:00 (action_hour=1)
hour_num=2   → action_time = 2180-07-20 12:00:00 (action_hour=2)
hour_num=3   → action_time = 2180-07-20 13:00:00 (action_hour=3)
...
hour_num=122 → action_time = 2180-07-25 12:00:00 (action_hour=122)
```

### 3. 时间排序的关键点

**排序依据**：`hour_num` 的递增顺序

```
hour_num 从小到大 → action_time 从早到晚 → action_hour 从0递增
```

**结果**：
- 时间是**严格递增**的
- 每个患者的小时序列都是**连续的**
- 没有时间重复或跳跃

### 4. 动作表最终的时间排序

```sql
-- 最终插入时的排序（隐式）
INSERT INTO dbo.mimic_sepsis_patient_action
SELECT 
    ph.subject_id,
    ph.stay_id,
    ph.hadm_id,
    ph.action_hour,      -- 0, 1, 2, 3, ...
    ph.action_time,      -- 10:00, 11:00, 12:00, 13:00, ...
    ...
FROM patient_hours ph
LEFT JOIN nor_agg nor ON ...
LEFT JOIN epi_agg epi ON ...
...
```

**隐式排序**：
- 按 `patient_hours` 的顺序插入
- `patient_hours` 中的数据已经按 `hour_num` 排序
- 所以最终插入的数据也是按时间递增排序的

---

## 二、状态表的时间排序

### 1. 状态表的数据来源

```sql
-- 状态表从多个测量表聚合数据
INSERT INTO dbo.mimic_sepsis_patient_state (...)
SELECT 
    d.subject_id,
    d.stay_id,
    d.hadm_id,
    DATEDIFF(HOUR, d.icu_intime, vs_agg.state_time) AS state_hour,
    vs_agg.state_time,
    ...
FROM Derived.icustay_detail d
LEFT JOIN (
    -- 生命体征聚合
    SELECT 
        subject_id, stay_id,
        DATEADD(HOUR, DATEDIFF(HOUR, 0, charttime), 0) AS state_time,
        AVG(...) AS avg_heart_rate,
        ...
    FROM Derived.measurement_vital_sign
    GROUP BY subject_id, stay_id, DATEADD(HOUR, DATEDIFF(HOUR, 0, charttime), 0)
) vs_agg ON d.stay_id = vs_agg.stay_id
LEFT JOIN (
    -- 血气分析聚合
    SELECT 
        subject_id, hadm_id,
        DATEADD(HOUR, DATEDIFF(HOUR, 0, charttime), 0) AS state_time,
        AVG(...) AS avg_ph,
        ...
    FROM Derived.measurement_bg
    GROUP BY subject_id, hadm_id, DATEADD(HOUR, DATEDIFF(HOUR, 0, charttime), 0)
) bg_agg ON d.subject_id = bg_agg.subject_id
...
```

### 2. 状态表的排序方式

**关键点**：状态表**没有显式的排序**

```sql
-- 状态表的插入方式
INSERT INTO dbo.mimic_sepsis_patient_state
SELECT 
    d.subject_id,
    d.stay_id,
    d.hadm_id,
    DATEDIFF(HOUR, d.icu_intime, vs_agg.state_time) AS state_hour,
    vs_agg.state_time,
    ...
FROM Derived.icustay_detail d
LEFT JOIN vs_agg ON ...
LEFT JOIN bg_agg ON ...
LEFT JOIN cbc_agg ON ...
...
```

**排序特点**：
- 数据按 `Derived.icustay_detail` 的顺序处理
- 每个患者的多个测量时间点可能**无序**
- 最终插入的数据**可能不是按时间排序的**

### 3. 状态表的实际排序情况

```
假设患者A有以下测量数据：

原始测量时间（无序）：
  - 2180-07-20 14:30:00 (heart_rate=85)
  - 2180-07-20 10:15:00 (heart_rate=80)
  - 2180-07-20 12:45:00 (heart_rate=82)
  - 2180-07-20 11:20:00 (heart_rate=81)

对齐后的state_time（无序）：
  - 2180-07-20 14:00:00 (state_hour=4)
  - 2180-07-20 10:00:00 (state_hour=0)
  - 2180-07-20 12:00:00 (state_hour=2)
  - 2180-07-20 11:00:00 (state_hour=1)

插入到状态表的顺序（可能无序）：
  state_hour=4, state_time=2180-07-20 14:00:00
  state_hour=0, state_time=2180-07-20 10:00:00
  state_hour=2, state_time=2180-07-20 12:00:00
  state_hour=1, state_time=2180-07-20 11:00:00
```

---

## 三、排序对比

| 方面 | 动作表 | 状态表 |
|------|--------|--------|
| **排序方式** | 显式排序（通过hour_num） | 隐式排序（无显式排序） |
| **排序依据** | hour_num递增 | 数据库返回顺序 |
| **时间顺序** | 严格递增 | 可能无序 |
| **连续性** | 连续的小时序列 | 可能有间隙 |
| **查询时需要排序** | 否（已排序） | 是（需要ORDER BY） |

---

## 四、查询时的排序

### 动作表查询

```sql
-- 动作表已经按时间排序，但查询时最好显式排序
SELECT * FROM dbo.mimic_sepsis_patient_action
WHERE stay_id = 39554
ORDER BY action_hour;  -- 或 ORDER BY action_time
```

### 状态表查询

```sql
-- 状态表需要显式排序
SELECT * FROM dbo.mimic_sepsis_patient_state
WHERE stay_id = 39554
ORDER BY state_hour;  -- 或 ORDER BY state_time
```

---

## 五、为什么动作表有很多0值的真正原因

### 根本原因：LEFT JOIN的关联方式

```sql
-- 动作表的关联逻辑
FROM patient_hours ph
LEFT JOIN nor_agg nor ON ph.stay_id = nor.stay_id AND ph.action_time = nor.action_time
```

**问题**：
1. `patient_hours` 生成了**所有小时**（0-999）
2. `nor_agg` 只有**有药物数据的小时**
3. LEFT JOIN 时，如果没有匹配的药物数据，就返回 NULL
4. NULL 被 ISNULL() 转换为 0

### 具体例子

```
patient_hours 表：
action_hour | action_time
0           | 2180-07-20 10:00:00
1           | 2180-07-20 11:00:00
2           | 2180-07-20 12:00:00
3           | 2180-07-20 13:00:00

nor_agg 表（只有有数据的小时）：
action_time           | avg_norepinephrine
2180-07-20 10:00:00   | 5.0
2180-07-20 12:00:00   | 6.5

LEFT JOIN 结果：
action_hour | action_time           | norepinephrine
0           | 2180-07-20 10:00:00   | 5.0      ✓ 匹配
1           | 2180-07-20 11:00:00   | NULL → 0 ✗ 无匹配
2           | 2180-07-20 12:00:00   | 6.5      ✓ 匹配
3           | 2180-07-20 13:00:00   | NULL → 0 ✗ 无匹配
```

---

## 六、总结

### 动作表的时间排序
- **方式**：通过 `hour_num` 显式生成递增序列
- **结果**：时间严格递增，连续无间隙
- **0值原因**：LEFT JOIN 时无匹配数据

### 状态表的时间排序
- **方式**：隐式排序，依赖数据库返回顺序
- **结果**：时间可能无序
- **查询时**：需要显式 ORDER BY

### 改进建议
1. **动作表**：如果想在整个给药时间段都有数据，需要修改SQL逻辑
2. **状态表**：查询时始终使用 ORDER BY 确保时间顺序
3. **两个表**：可以通过 `stay_id` 和 `state_hour`/`action_hour` 进行关联
