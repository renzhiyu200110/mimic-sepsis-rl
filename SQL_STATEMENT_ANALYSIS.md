# SQL语句详细分段分析

## 完整语句
```sql
INSERT INTO dbo.mimic_patient_state (subject_id, stay_id, state_hour, state_time, age, gender,
heart_rate, systolic_bp, diastolic_bp, mean_bp, respiratory_rate, temperature, spo2,
hospital_expire_flag, icu_los_days)
SELECT d.subject_id,
       d.stay_id,
       DATEDIFF(HOUR, d.icu_intime, vs_agg.state_time) AS state_hour,
       vs_agg.state_time,
       d.admission_age AS age,
       d.gender,
       vs_agg.avg_heart_rate,
       vs_agg.avg_sbp,
       vs_agg.avg_dbp,
       vs_agg.avg_mbp,
       vs_agg.avg_resp_rate,
       vs_agg.avg_temperature,
       vs_agg.avg_spo2,
       d.hospital_expire_flag,
       d.los_icu AS icu_los_days
FROM Derived.icustay_detail d
INNER JOIN (
    -- 聚合每小时的生命体征数据
    SELECT subject_id,
           stay_id,
           DATEADD(HOUR, DATEDIFF(HOUR, 0, charttime), 0) AS state_time,
           AVG(CAST(heart_rate AS FLOAT)) AS avg_heart_rate,
           AVG(CAST(sbp AS FLOAT)) AS avg_sbp,
           AVG(CAST(dbp AS FLOAT)) AS avg_dbp,
           AVG(CAST(mbp AS FLOAT)) AS avg_mbp,
           AVG(CAST(resp_rate AS FLOAT)) AS avg_resp_rate,
           AVG(CAST(temperature AS FLOAT)) AS avg_temperature,
           AVG(CAST(spo2 AS FLOAT)) AS avg_spo2
    FROM Derived.measurement_vital_sign
    GROUP BY subject_id, stay_id, DATEADD(HOUR, DATEDIFF(HOUR, 0, charttime), 0)
) vs_agg ON d.stay_id = vs_agg.stay_id
           AND vs_agg.state_time >= d.icu_intime 
           AND vs_agg.state_time <= d.icu_outtime
WHERE DATEDIFF(HOUR, d.icu_intime, d.icu_outtime) >= 6;
```

---

## 第一部分：INSERT INTO 子句

```sql
INSERT INTO dbo.mimic_patient_state (
    subject_id,           -- 患者ID
    stay_id,              -- ICU住院ID
    state_hour,           -- 从入科起的小时数
    state_time,           -- 具体时间戳
    age,                  -- 年龄
    gender,               -- 性别
    heart_rate,           -- 心率
    systolic_bp,          -- 收缩压
    diastolic_bp,         -- 舒张压
    mean_bp,              -- 平均动脉压
    respiratory_rate,     -- 呼吸频率
    temperature,          -- 体温
    spo2,                 -- 血氧饱和度
    hospital_expire_flag, -- 院内死亡标志
    icu_los_days          -- ICU住院天数
)
```

**作用**：指定要插入数据的目标表和列

**表名**：`dbo.mimic_patient_state`（患者状态表）

**插入的列**：15列，包括患者标识、时间、生命体征和预后信息

---

## 第二部分：SELECT 子句（数据来源）

### 2.1 患者标识和时间信息

```sql
SELECT d.subject_id,                    -- 患者ID
       d.stay_id,                       -- ICU住院ID
       DATEDIFF(HOUR, d.icu_intime, vs_agg.state_time) AS state_hour,
       vs_agg.state_time,
```

**来源**：`Derived.icustay_detail` 表（别名 `d`）

**字段说明**：
- `subject_id`：患者唯一标识符
- `stay_id`：ICU住院唯一标识符
- `state_hour`：计算从ICU入科到测量时间的小时数
  ```
  示例：
  icu_intime = 2180-07-20 10:00:00
  state_time = 2180-07-20 14:30:00
  state_hour = DATEDIFF(HOUR, 10:00, 14:30) = 4
  ```
- `state_time`：具体的测量时间（已按小时对齐）

### 2.2 患者基础信息

```sql
       d.admission_age AS age,          -- 入院年龄
       d.gender,                        -- 性别
```

**来源**：`Derived.icustay_detail` 表

**说明**：
- `admission_age`：患者入院时的年龄
- `gender`：患者性别（M/F）

### 2.3 生命体征数据

```sql
       vs_agg.avg_heart_rate,           -- 平均心率
       vs_agg.avg_sbp,                  -- 平均收缩压
       vs_agg.avg_dbp,                  -- 平均舒张压
       vs_agg.avg_mbp,                  -- 平均动脉压
       vs_agg.avg_resp_rate,            -- 平均呼吸频率
       vs_agg.avg_temperature,          -- 平均体温
       vs_agg.avg_spo2,                 -- 平均血氧饱和度
```

**来源**：`vs_agg` 子查询（生命体征聚合表）

**说明**：这些都是**聚合后的平均值**，每个小时内的多条测量记录取平均

### 2.4 患者预后信息

```sql
       d.hospital_expire_flag,          -- 院内死亡标志（1=死亡，0=存活）
       d.los_icu AS icu_los_days        -- ICU住院天数
```

**来源**：`Derived.icustay_detail` 表

**说明**：
- `hospital_expire_flag`：患者是否在医院内死亡
- `los_icu`：ICU住院时长（天数）

---

## 第三部分：FROM 子句（主表）

```sql
FROM Derived.icustay_detail d
```

**作用**：指定主表为ICU住院详情表

**表的作用**：
- 提供患者的基本信息（年龄、性别、入出科时间）
- 提供患者的预后信息（死亡标志、住院天数）
- 作为关联的基础表

---

## 第四部分：INNER JOIN 子句（关键部分）

### 4.1 子查询：生命体征聚合

```sql
INNER JOIN (
    -- 聚合每小时的生命体征数据
    SELECT subject_id,
           stay_id,
           DATEADD(HOUR, DATEDIFF(HOUR, 0, charttime), 0) AS state_time,
           AVG(CAST(heart_rate AS FLOAT)) AS avg_heart_rate,
           AVG(CAST(sbp AS FLOAT)) AS avg_sbp,
           AVG(CAST(dbp AS FLOAT)) AS avg_dbp,
           AVG(CAST(mbp AS FLOAT)) AS avg_mbp,
           AVG(CAST(resp_rate AS FLOAT)) AS avg_resp_rate,
           AVG(CAST(temperature AS FLOAT)) AS avg_temperature,
           AVG(CAST(spo2 AS FLOAT)) AS avg_spo2
    FROM Derived.measurement_vital_sign
    GROUP BY subject_id, stay_id, DATEADD(HOUR, DATEDIFF(HOUR, 0, charttime), 0)
) vs_agg
```

**作用**：从生命体征表中聚合每小时的平均值

**详细步骤**：

#### 步骤1：时间对齐
```sql
DATEADD(HOUR, DATEDIFF(HOUR, 0, charttime), 0) AS state_time
```

**原理**：将任意时间戳对齐到整点小时

**示例**：
```
charttime = 2180-07-20 10:15:30  →  state_time = 2180-07-20 10:00:00
charttime = 2180-07-20 10:45:45  →  state_time = 2180-07-20 10:00:00
charttime = 2180-07-20 11:05:00  →  state_time = 2180-07-20 11:00:00
```

#### 步骤2：按小时分组
```sql
GROUP BY subject_id, stay_id, DATEADD(HOUR, DATEDIFF(HOUR, 0, charttime), 0)
```

**作用**：将同一患者、同一小时的多条测量记录分为一组

#### 步骤3：计算平均值
```sql
AVG(CAST(heart_rate AS FLOAT)) AS avg_heart_rate
AVG(CAST(sbp AS FLOAT)) AS avg_sbp
...
```

**作用**：对每组内的所有测量值取平均

**示例**：
```
同一小时内的心率测量：
  10:15:30 → 85
  10:30:45 → 87
  10:45:00 → 86

平均值 = (85 + 87 + 86) / 3 = 86
```

### 4.2 JOIN 条件

```sql
ON d.stay_id = vs_agg.stay_id
   AND vs_agg.state_time >= d.icu_intime 
   AND vs_agg.state_time <= d.icu_outtime
```

**三个关联条件**：

1. **`d.stay_id = vs_agg.stay_id`**
   - 确保关联同一患者的数据
   - 防止跨患者关联

2. **`vs_agg.state_time >= d.icu_intime`**
   - 测量时间不早于ICU入科时间
   - 排除入科前的测量数据

3. **`vs_agg.state_time <= d.icu_outtime`**
   - 测量时间不晚于ICU出科时间
   - 排除出科后的测量数据

**结果**：只保留ICU住院期间的生命体征数据

---

## 第五部分：WHERE 子句（过滤条件）

```sql
WHERE DATEDIFF(HOUR, d.icu_intime, d.icu_outtime) >= 6;
```

**作用**：只保留ICU住院时间 >= 6小时的患者

**原理**：
```
DATEDIFF(HOUR, icu_intime, icu_outtime) 
= ICU住院的小时数

示例：
icu_intime = 2180-07-20 10:00:00
icu_outtime = 2180-07-20 16:30:00
DATEDIFF = 6小时 ✓ 保留

icu_intime = 2180-07-20 10:00:00
icu_outtime = 2180-07-20 14:00:00
DATEDIFF = 4小时 ✗ 删除
```

**目的**：排除住院时间过短的患者（可能数据不完整）

---

## 完整执行流程

### 流程图

```
1. 从 Derived.icustay_detail 获取所有患者的基本信息
   ↓
2. 从 Derived.measurement_vital_sign 获取生命体征测量数据
   ↓
3. 按患者和小时对齐时间，计算每小时的平均值
   ↓
4. 通过 stay_id 和时间范围关联两个数据源
   ↓
5. 过滤出ICU住院时间 >= 6小时的患者
   ↓
6. 将结果插入 dbo.mimic_patient_state 表
```

### 具体例子

**患者A的数据**：

```
Derived.icustay_detail:
  subject_id = 10001
  stay_id = 39554
  icu_intime = 2180-07-20 10:00:00
  icu_outtime = 2180-07-25 14:30:00
  admission_age = 65
  gender = M
  hospital_expire_flag = 0
  los_icu = 5.19

Derived.measurement_vital_sign（原始数据）:
  charttime = 2180-07-20 10:15:30, heart_rate = 85, sbp = 120, ...
  charttime = 2180-07-20 10:45:00, heart_rate = 87, sbp = 122, ...
  charttime = 2180-07-20 11:05:30, heart_rate = 86, sbp = 121, ...
  charttime = 2180-07-20 11:35:00, heart_rate = 88, sbp = 123, ...

vs_agg（聚合后）:
  state_time = 2180-07-20 10:00:00
    avg_heart_rate = (85 + 87) / 2 = 86
    avg_sbp = (120 + 122) / 2 = 121
  
  state_time = 2180-07-20 11:00:00
    avg_heart_rate = (86 + 88) / 2 = 87
    avg_sbp = (121 + 123) / 2 = 122

最终插入 dbo.mimic_patient_state:
  subject_id = 10001
  stay_id = 39554
  state_hour = 0
  state_time = 2180-07-20 10:00:00
  age = 65
  gender = M
  heart_rate = 86
  systolic_bp = 121
  ...
  hospital_expire_flag = 0
  icu_los_days = 5.19
```

---

## 总结

| 部分 | 作用 | 关键点 |
|------|------|--------|
| **INSERT INTO** | 指定目标表和列 | 15列数据 |
| **SELECT** | 选择要插入的数据 | 来自两个数据源 |
| **FROM** | 主表（患者基本信息） | `Derived.icustay_detail` |
| **INNER JOIN** | 关联生命体征数据 | 按小时聚合平均值 |
| **JOIN ON** | 关联条件 | 患者ID + 时间范围 |
| **WHERE** | 过滤条件 | ICU住院时间 >= 6小时 |

**核心逻辑**：
1. 获取患者的基本信息和时间范围
2. 从生命体征表中提取该患者在该时间范围内的所有测量数据
3. 按小时对齐并计算平均值
4. 关联两个数据源
5. 过滤出符合条件的患者
6. 将结果插入状态表
