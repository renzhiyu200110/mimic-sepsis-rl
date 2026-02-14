# 动作表SQL语句逐行分析

## CTE 1: sepsis_patients（脓毒症患者基础信息）

```sql
WITH sepsis_patients AS (
    SELECT DISTINCT
        s.subject_id,      -- 患者ID
        s.stay_id,         -- ICU住院ID
        d.hadm_id,         -- 医院住院ID
        d.icu_intime,      -- ICU入科时间
        d.icu_outtime      -- ICU出科时间
    FROM Derived.sepsis_sepsis3 s
    INNER JOIN Derived.icustay_detail d ON s.stay_id = d.stay_id
),
```

**作用**：获取所有脓毒症患者的基本信息和ICU住院时间范围

**详细说明**：
- `Derived.sepsis_sepsis3`：脓毒症患者表（约34,000条记录）
- `Derived.icustay_detail`：ICU住院详情表
- `INNER JOIN`：只保留既是脓毒症患者又有ICU住院记录的数据
- `DISTINCT`：去除重复记录

**结果示例**：
```
subject_id | stay_id | hadm_id  | icu_intime          | icu_outtime
10001      | 39554   | 29079034 | 2180-07-20 10:00:00 | 2180-07-25 14:30:00
10002      | 39555   | 29079035 | 2180-07-21 08:00:00 | 2180-07-21 20:00:00
```

---

## CTE 2: patient_hours（生成小时时间序列）

```sql
patient_hours AS (
    SELECT 
        sp.subject_id,     -- 患者ID
        sp.stay_id,        -- ICU住院ID
        sp.hadm_id,        -- 医院住院ID
        DATEDIFF(HOUR, sp.icu_intime, DATEADD(HOUR, hours.hour_num, sp.icu_intime)) AS action_hour,
        DATEADD(HOUR, hours.hour_num, sp.icu_intime) AS action_time
    FROM sepsis_patients sp
    CROSS JOIN (
        SELECT TOP 1000 ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1 AS hour_num
        FROM master..spt_values
    ) hours
    WHERE DATEADD(HOUR, hours.hour_num, sp.icu_intime) <= sp.icu_outtime
),
```

**作用**：为每个脓毒症患者生成从入科到出科的每一小时记录

**详细说明**：

### 第1行：生成0-999的数字序列
```sql
SELECT TOP 1000 ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1 AS hour_num
FROM master..spt_values
```
- `master..spt_values`：系统表，用于生成序列
- `ROW_NUMBER() - 1`：生成 0, 1, 2, 3, ..., 999
- `TOP 1000`：最多支持1000小时（约42天）

### 第2行：CROSS JOIN（笛卡尔积）
```sql
FROM sepsis_patients sp
CROSS JOIN (...) hours
```
- 每个患者与0-999的每个数字组合
- 患者A × (0, 1, 2, ..., 999) = 1000条记录

### 第3行：计算action_time（具体时间戳）
```sql
DATEADD(HOUR, hours.hour_num, sp.icu_intime) AS action_time
```
- `hour_num=0`：icu_intime + 0小时 = 入科时间
- `hour_num=1`：icu_intime + 1小时
- `hour_num=2`：icu_intime + 2小时

### 第4行：计算action_hour（从入科起的小时数）
```sql
DATEDIFF(HOUR, sp.icu_intime, DATEADD(HOUR, hours.hour_num, sp.icu_intime)) AS action_hour
```
- 实际上就是 `hour_num` 的值
- 表示从入科起的第几个小时

### 第5行：过滤条件
```sql
WHERE DATEADD(HOUR, hours.hour_num, sp.icu_intime) <= sp.icu_outtime
```
- 只保留在ICU住院期间的小时
- 超过出科时间的记录被删除

**结果示例**（患者A，住院5天）：
```
subject_id | stay_id | action_hour | action_time
10001      | 39554   | 0           | 2180-07-20 10:00:00
10001      | 39554   | 1           | 2180-07-20 11:00:00
10001      | 39554   | 2           | 2180-07-20 12:00:00
...
10001      | 39554   | 124         | 2180-07-25 14:00:00
```

---

## CTE 3: nor_agg（去甲肾上腺素聚合）

```sql
nor_agg AS (
    SELECT 
        sp.stay_id,        -- ICU住院ID
        DATEADD(HOUR, DATEDIFF(HOUR, 0, nor.starttime), 0) AS action_time,
        AVG(CAST(nor.vaso_rate AS FLOAT)) AS avg_norepinephrine
    FROM sepsis_patients sp
    INNER JOIN Derived.medication_norepinephrine nor ON sp.stay_id = nor.stay_id
    WHERE nor.starttime >= sp.icu_intime AND nor.endtime <= sp.icu_outtime
    GROUP BY sp.stay_id, DATEADD(HOUR, DATEDIFF(HOUR, 0, nor.starttime), 0)
),
```

**作用**：聚合去甲肾上腺素的小时平均剂量

**详细说明**：

### 第1行：时间对齐
```sql
DATEADD(HOUR, DATEDIFF(HOUR, 0, nor.starttime), 0) AS action_time
```
- 将药物开始时间对齐到整点小时
- `10:15:30` → `10:00:00`
- `10:45:00` → `10:00:00`

### 第2行：计算平均值
```sql
AVG(CAST(nor.vaso_rate AS FLOAT)) AS avg_norepinephrine
```
- 同一小时内的多条药物记录取平均值
- `CAST(...AS FLOAT)`：转换为浮点数

### 第3行：关联药物表
```sql
INNER JOIN Derived.medication_norepinephrine nor ON sp.stay_id = nor.stay_id
```
- 只保留有去甲肾上腺素数据的患者

### 第4行：时间范围过滤
```sql
WHERE nor.starttime >= sp.icu_intime AND nor.endtime <= sp.icu_outtime
```
- 药物开始时间不早于入科
- 药物结束时间不晚于出科
- **关键点**：整个给药时间段必须在ICU住院期间

### 第5行：按小时分组
```sql
GROUP BY sp.stay_id, DATEADD(HOUR, DATEDIFF(HOUR, 0, nor.starttime), 0)
```
- 按患者和小时分组
- 同一患者、同一小时的多条记录合并

**结果示例**：
```
stay_id | action_time         | avg_norepinephrine
39554   | 2180-07-20 10:00:00 | 5.0
39554   | 2180-07-20 12:00:00 | 6.5
39554   | 2180-07-20 15:00:00 | 7.2
```

---

## CTE 4-6: epi_agg, phe_agg, dop_agg（其他药物聚合）

```sql
epi_agg AS (...),  -- 肾上腺素
phe_agg AS (...),  -- 去氧肾上腺素
dop_agg AS (...),  -- 多巴胺
```

**作用**：与 `nor_agg` 完全相同的逻辑，只是针对不同的药物表

**区别**：
- `epi_agg`：`Derived.medication_epinephrine`
- `phe_agg`：`Derived.medication_phenylephrine`
- `dop_agg`：`Derived.medication_dopamine`

---

## CTE 7: vas_agg（血管加压素聚合）

```sql
vas_agg AS (
    SELECT 
        sp.stay_id,
        DATEADD(HOUR, DATEDIFF(HOUR, 0, vas.vaso_start), 0) AS action_time,
        AVG(CAST(vas.vaso_rate AS FLOAT)) AS avg_vasopressin
    FROM sepsis_patients sp
    INNER JOIN Derived.medication_vasopressin vas ON sp.stay_id = vas.stay_id
    WHERE vas.vaso_start >= sp.icu_intime AND vas.vaso_end <= sp.icu_outtime
    GROUP BY sp.stay_id, DATEADD(HOUR, DATEDIFF(HOUR, 0, vas.vaso_start), 0)
),
```

**作用**：聚合血管加压素的小时平均剂量

**特殊之处**：
- 使用 `vaso_start` 和 `vaso_end` 而不是 `starttime` 和 `endtime`
- 血管加压素表的字段名不同

---

## CTE 8: fluid_agg（液体输入聚合）

```sql
fluid_agg AS (
    SELECT 
        ie.stay_id,
        DATEADD(HOUR, DATEDIFF(HOUR, 0, ie.starttime), 0) AS action_time,
        SUM(CAST(ie.amount AS FLOAT)) AS total_fluid_input
    FROM sepsis_patients sp
    INNER JOIN ICU.inputevents ie ON sp.stay_id = ie.stay_id
    WHERE ie.starttime >= sp.icu_intime AND ie.starttime <= sp.icu_outtime
    GROUP BY ie.stay_id, DATEADD(HOUR, DATEDIFF(HOUR, 0, ie.starttime), 0)
)
```

**作用**：聚合每小时的液体输入总量

**详细说明**：

### 第1行：使用SUM而不是AVG
```sql
SUM(CAST(ie.amount AS FLOAT)) AS total_fluid_input
```
- 液体输入需要**求和**，不是平均
- 同一小时内的多次输入累加

### 第2行：数据来源
```sql
FROM ICU.inputevents ie
```
- 注意：是 `ICU.inputevents`，不是 `Derived.inputevents`

### 第3行：时间过滤
```sql
WHERE ie.starttime >= sp.icu_intime AND ie.starttime <= sp.icu_outtime
```
- 只需要检查开始时间，不需要检查结束时间

**结果示例**：
```
stay_id | action_time         | total_fluid_input
39554   | 2180-07-20 10:00:00 | 250.0
39554   | 2180-07-20 11:00:00 | 300.0
39554   | 2180-07-20 12:00:00 | 200.0
```

---

## INSERT INTO 语句（插入数据）

```sql
INSERT INTO dbo.mimic_sepsis_patient_action
SELECT 
    ph.subject_id,
    ph.stay_id,
    ph.hadm_id,
    ph.action_hour,
    ph.action_time,
```

**作用**：将查询结果插入到动作表

**数据来源**：`patient_hours`（所有小时的时间序列）

---

## SELECT 子句（药物数据）

```sql
    ISNULL(nor.avg_norepinephrine, 0) AS norepinephrine,
    ISNULL(epi.avg_epinephrine, 0) AS epinephrine,
    ISNULL(phe.avg_phenylephrine, 0) AS phenylephrine,
    ISNULL(dop.avg_dopamine, 0) AS dopamine,
    ISNULL(vas.avg_vasopressin, 0) AS vasopressin,
```

**作用**：获取5种药物的剂量，如果没有数据则设为0

**ISNULL函数**：
- `ISNULL(value, 0)`：如果value是NULL，返回0
- 用于处理LEFT JOIN时没有匹配的情况

---

## SELECT 子句（NEE计算）

```sql
    ISNULL(nor.avg_norepinephrine, 0) 
    + ISNULL(epi.avg_epinephrine, 0)
    + ISNULL(phe.avg_phenylephrine, 0) / 10.0
    + ISNULL(dop.avg_dopamine, 0) / 100.0
    + ISNULL(vas.avg_vasopressin, 0) * 2.5 AS norepinephrine_equivalent,
```

**作用**：计算去甲肾上腺素等效剂量（NEE）

**公式**：
```
NEE = NE×1.0 + Epi×1.0 + Phe×0.1 + Dop×0.01 + Vaso×2.5
```

**系数说明**：
- 去甲肾上腺素：1.0（基准）
- 肾上腺素：1.0（等效）
- 去氧肾上腺素：0.1（1/10）
- 多巴胺：0.01（1/100）
- 血管加压素：2.5

---

## SELECT 子句（液体输入）

```sql
    ISNULL(fluid.total_fluid_input, 0) AS fluid_input,
```

**作用**：获取液体输入量，如果没有数据则设为0

---

## SELECT 子句（血管活性药物标志）

```sql
    CASE 
        WHEN ISNULL(nor.avg_norepinephrine, 0) > 0 
          OR ISNULL(epi.avg_epinephrine, 0) > 0
          OR ISNULL(phe.avg_phenylephrine, 0) > 0
          OR ISNULL(dop.avg_dopamine, 0) > 0
          OR ISNULL(vas.avg_vasopressin, 0) > 0
        THEN 1 
        ELSE 0 
    END AS is_on_vasopressor
```

**作用**：判断该小时是否使用了血管活性药物

**逻辑**：
- 如果任何一种药物 > 0，返回1
- 否则返回0

---

## FROM 和 LEFT JOIN 子句

```sql
FROM patient_hours ph
LEFT JOIN nor_agg nor ON ph.stay_id = nor.stay_id AND ph.action_time = nor.action_time
LEFT JOIN epi_agg epi ON ph.stay_id = epi.stay_id AND ph.action_time = epi.action_time
LEFT JOIN phe_agg phe ON ph.stay_id = phe.stay_id AND ph.action_time = phe.action_time
LEFT JOIN dop_agg dop ON ph.stay_id = dop.stay_id AND ph.action_time = dop.action_time
LEFT JOIN vas_agg vas ON ph.stay_id = vas.stay_id AND ph.action_time = vas.action_time
LEFT JOIN fluid_agg fluid ON ph.stay_id = fluid.stay_id AND ph.action_time = fluid.action_time;
```

**作用**：将所有小时的时间序列与药物和液体数据关联

**LEFT JOIN的关键**：
- 保留 `patient_hours` 中的所有记录
- 即使没有药物数据，也会保留该小时记录
- 没有匹配的数据返回NULL，然后被ISNULL转换为0

**关联条件**：
1. `stay_id` 相同（同一患者）
2. `action_time` 相同（同一小时）

**为什么会有很多0值**：
- `patient_hours` 有所有小时（0-124）
- 药物表只有有数据的小时（如10:00, 12:00, 15:00）
- LEFT JOIN后，没有药物的小时返回NULL → 0

---

## 创建索引

```sql
CREATE INDEX idx_subject_stay ON dbo.mimic_sepsis_patient_action(subject_id, stay_id);
CREATE INDEX idx_action_time ON dbo.mimic_sepsis_patient_action(action_time);
CREATE INDEX idx_is_on_vasopressor ON dbo.mimic_sepsis_patient_action(is_on_vasopressor);
```

**作用**：提高查询性能

**索引说明**：
- `idx_subject_stay`：用于按患者查询
- `idx_action_time`：用于按时间查询
- `idx_is_on_vasopressor`：用于过滤使用药物的记录

---

## 验证查询

```sql
SELECT 
    COUNT(*) AS total_records,
    COUNT(DISTINCT subject_id) AS patient_count,
    COUNT(DISTINCT stay_id) AS stay_count,
    SUM(CASE WHEN is_on_vasopressor = 1 THEN 1 ELSE 0 END) AS vasopressor_records
FROM dbo.mimic_sepsis_patient_action;
```

**作用**：验证数据插入结果

**统计信息**：
- `total_records`：总记录数
- `patient_count`：患者数
- `stay_count`：ICU住院数
- `vasopressor_records`：使用血管活性药物的记录数

---

## 总结

| CTE | 作用 | 输出 |
|-----|------|------|
| `sepsis_patients` | 获取脓毒症患者基本信息 | 患者ID + ICU时间范围 |
| `patient_hours` | 生成小时时间序列 | 每个患者的每一小时 |
| `nor_agg` | 聚合去甲肾上腺素 | 有数据的小时 + 平均剂量 |
| `epi_agg` | 聚合肾上腺素 | 有数据的小时 + 平均剂量 |
| `phe_agg` | 聚合去氧肾上腺素 | 有数据的小时 + 平均剂量 |
| `dop_agg` | 聚合多巴胺 | 有数据的小时 + 平均剂量 |
| `vas_agg` | 聚合血管加压素 | 有数据的小时 + 平均剂量 |
| `fluid_agg` | 聚合液体输入 | 有数据的小时 + 总量 |
| `INSERT` | 关联所有数据并插入 | 完整的动作表 |

**核心逻辑**：
1. 生成所有小时的时间序列（完整）
2. 聚合各种药物和液体数据（部分）
3. LEFT JOIN关联（保留所有小时）
4. 没有数据的小时设为0
