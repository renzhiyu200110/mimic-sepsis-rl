# 脓毒症患者行动表(Action Table)生成分析

## 概述

本文档详细说明了 `mimic_sepsis_patient_action_table.sql` 脚本的设计和实现逻辑。该脚本生成脓毒症患者的小时级别时间序列数据，包含药物使用和液体输入信息。

## 表结构设计

### 表名
`dbo.mimic_sepsis_patient_action`

### 主要列说明

#### 患者标识列
| 列名 | 数据类型 | 说明 |
|------|---------|------|
| `subject_id` | INT | 患者唯一标识符 |
| `stay_id` | INT | ICU住院唯一标识符 |
| `hadm_id` | INT | 医院住院唯一标识符 |

#### 时间列
| 列名 | 数据类型 | 说明 |
|------|---------|------|
| `action_hour` | INT | 从ICU入科起的小时数 |
| `action_time` | DATETIME | 具体的时间戳 |

#### 血管活性药物列（单位：mcg/kg/min，除特殊说明）
| 列名 | 数据类型 | 来源表 | 说明 |
|------|---------|--------|------|
| `norepinephrine` | FLOAT | `Derived.medication_norepinephrine` | 去甲肾上腺素 |
| `epinephrine` | FLOAT | `Derived.medication_epinephrine` | 肾上腺素 |
| `phenylephrine` | FLOAT | `Derived.medication_phenylephrine` | 去氧肾上腺素 |
| `dopamine` | FLOAT | `Derived.medication_dopamine` | 多巴胺 |
| `vasopressin` | FLOAT | `Derived.medication_vasopressin` | 血管加压素（单位：units/hour） |

#### 计算列
| 列名 | 数据类型 | 计算公式 | 说明 |
|------|---------|---------|------|
| `norepinephrine_equivalent` | FLOAT | NEE公式 | 去甲肾上腺素等效剂量 |
| `fluid_input` | FLOAT | 求和 | 液体输入量（mL） |
| `is_on_vasopressor` | INT | 条件判断 | 是否使用血管活性药物（1/0） |

## 核心算法

### 1. 脓毒症患者筛选

```sql
WITH sepsis_patients AS (
    SELECT DISTINCT
        s.subject_id,
        s.stay_id,
        d.hadm_id,
        d.icu_intime,
        d.icu_outtime
    FROM Derived.sepsis_sepsis3 s
    INNER JOIN Derived.icustay_detail d ON s.stay_id = d.stay_id
)
```

**逻辑**：
- 从 `Derived.sepsis_sepsis3` 表获取脓毒症患者
- 与 `Derived.icustay_detail` 表关联获取ICU入出时间
- 结果：脓毒症患者的基本信息和时间范围

### 2. 小时时间序列生成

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

**逻辑**：
- 使用 `CROSS JOIN` 生成每个患者的每一小时
- `TOP 1000` 支持最长1000小时（约42天）的ICU住院
- 时间范围：从ICU入科到出科
- 结果：每个患者每一小时的基础记录

### 3. 药物数据聚合

以去甲肾上腺素为例：

```sql
nor_agg AS (
    SELECT 
        sp.stay_id,
        DATEADD(HOUR, DATEDIFF(HOUR, 0, nor.starttime), 0) AS action_time,
        AVG(CAST(nor.vaso_rate AS FLOAT)) AS avg_norepinephrine
    FROM sepsis_patients sp
    INNER JOIN Derived.medication_norepinephrine nor ON sp.stay_id = nor.stay_id
    WHERE nor.starttime >= sp.icu_intime AND nor.starttime <= sp.icu_outtime
    GROUP BY sp.stay_id, DATEADD(HOUR, DATEDIFF(HOUR, 0, nor.starttime), 0)
)
```

**聚合规则**：
- 按小时对齐时间戳：`DATEADD(HOUR, DATEDIFF(HOUR, 0, starttime), 0)`
- 同一小时内的多条记录取平均值：`AVG(vaso_rate)`
- 时间范围过滤：只包含ICU住院期间的数据
- 其他4种药物使用相同逻辑

### 4. 液体输入聚合

```sql
fluid_agg AS (
    SELECT 
        sp.stay_id,
        DATEADD(HOUR, DATEDIFF(HOUR, 0, ie.starttime), 0) AS action_time,
        SUM(CAST(ie.amount AS FLOAT)) AS total_fluid_input
    FROM sepsis_patients sp
    INNER JOIN Derived.inputevents ie ON sp.stay_id = ie.stay_id
    WHERE ie.starttime >= sp.icu_intime AND ie.starttime <= sp.icu_outtime
    GROUP BY sp.stay_id, DATEADD(HOUR, DATEDIFF(HOUR, 0, ie.starttime), 0)
)
```

**聚合规则**：
- 按小时对齐时间戳
- 同一小时内的液体量求和：`SUM(amount)`
- 结果单位：mL

### 5. 去甲肾上腺素等效剂量(NEE)计算

```sql
ISNULL(nor.avg_norepinephrine, 0) 
+ ISNULL(epi.avg_epinephrine, 0)
+ ISNULL(phe.avg_phenylephrine, 0) / 10.0
+ ISNULL(dop.avg_dopamine, 0) / 100.0
+ ISNULL(vas.avg_vasopressin, 0) * 2.5 AS norepinephrine_equivalent
```

**计算公式**：
```
NEE = NE×1.0 + Epi×1.0 + Phe×(1/10) + Dop×(1/100) + Vaso×2.5
```

**系数说明**：
- 去甲肾上腺素(NE)：系数 1.0
- 肾上腺素(Epi)：系数 1.0
- 去氧肾上腺素(Phe)：系数 1/10 = 0.1
- 多巴胺(Dop)：系数 1/100 = 0.01
- 血管加压素(Vaso)：系数 2.5

**单位**：
- 结果单位：mcg/kg/min等效剂量
- 血管加压素原始单位为 units/hour，乘以系数2.5后转换为等效剂量

### 6. 血管活性药物使用标志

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

**逻辑**：
- 如果任何一种血管活性药物剂量 > 0，则标记为1
- 否则标记为0

## 数据质量验证

脚本包含以下验证查询：

1. **总记录数**：表中的总行数
2. **脓毒症患者数**：不同的 `subject_id` 数量
3. **脓毒症ICU住院数**：不同的 `stay_id` 数量
4. **使用血管活性药物的记录数**：`is_on_vasopressor = 1` 的记录数
5. **使用血管活性药物的比例**：百分比
6. **平均NEE**：使用血管活性药物时的平均等效剂量
7. **平均液体输入量**：有液体输入时的平均量

## 性能优化

### 索引创建

```sql
CREATE INDEX idx_subject_stay ON dbo.mimic_sepsis_patient_action(subject_id, stay_id);
CREATE INDEX idx_action_time ON dbo.mimic_sepsis_patient_action(action_time);
CREATE INDEX idx_action_hour ON dbo.mimic_sepsis_patient_action(action_hour);
CREATE INDEX idx_is_on_vasopressor ON dbo.mimic_sepsis_patient_action(is_on_vasopressor);
```

**索引用途**：
- `idx_subject_stay`：患者级别查询
- `idx_action_time`：时间范围查询
- `idx_action_hour`：按小时查询
- `idx_is_on_vasopressor`：药物使用过滤

## 缺失值处理

- **药物数据**：缺失值设为0（表示未使用）
- **液体输入**：缺失值设为0（表示无输入）
- **NEE计算**：使用 `ISNULL()` 函数处理NULL值

## 时间对齐规则

所有时间戳都按小时对齐：

```sql
DATEADD(HOUR, DATEDIFF(HOUR, 0, original_time), 0)
```

**效果**：
- 09:15 → 09:00
- 09:45 → 09:00
- 10:00 → 10:00

## 使用示例

### 查询特定患者的药物使用情况

```sql
SELECT 
    action_time,
    norepinephrine,
    epinephrine,
    phenylephrine,
    dopamine,
    vasopressin,
    norepinephrine_equivalent
FROM dbo.mimic_sepsis_patient_action
WHERE subject_id = 10001
  AND is_on_vasopressor = 1
ORDER BY action_time;
```

### 统计药物使用频率

```sql
SELECT 
    '去甲肾上腺素' AS drug_name,
    COUNT(*) AS usage_hours,
    ROUND(100.0 * COUNT(*) / (SELECT COUNT(*) FROM dbo.mimic_sepsis_patient_action), 2) AS percentage
FROM dbo.mimic_sepsis_patient_action
WHERE norepinephrine > 0;
```

### 分析液体输入与NEE的关系

```sql
SELECT 
    CASE 
        WHEN norepinephrine_equivalent = 0 THEN '无血管活性药物'
        WHEN norepinephrine_equivalent <= 5 THEN '低剂量'
        WHEN norepinephrine_equivalent <= 15 THEN '中等剂量'
        ELSE '高剂量'
    END AS nee_category,
    COUNT(*) AS record_count,
    ROUND(AVG(fluid_input), 2) AS avg_fluid_input
FROM dbo.mimic_sepsis_patient_action
GROUP BY CASE 
    WHEN norepinephrine_equivalent = 0 THEN '无血管活性药物'
    WHEN norepinephrine_equivalent <= 5 THEN '低剂量'
    WHEN norepinephrine_equivalent <= 15 THEN '中等剂量'
    ELSE '高剂量'
END;
```

## 注意事项

1. **时间范围**：数据仅包含ICU住院期间
2. **脓毒症定义**：基于 `Derived.sepsis_sepsis3` 表的定义
3. **药物表依赖**：所有5个药物表必须存在
4. **性能考虑**：大规模数据集可能需要较长执行时间
5. **缺失表处理**：如果某个药物表不存在，需要修改SQL脚本

## 相关表字段映射

### 药物表字段
- `Derived.medication_norepinephrine.vaso_rate`
- `Derived.medication_epinephrine.vaso_rate`
- `Derived.medication_phenylephrine.vaso_rate`
- `Derived.medication_dopamine.vaso_rate`
- `Derived.medication_vasopressin.vaso_rate`

### 输入事件表字段
- `Derived.inputevents.amount`
- `Derived.inputevents.starttime`

### 患者信息表字段
- `Derived.icustay_detail.icu_intime`
- `Derived.icustay_detail.icu_outtime`

### 脓毒症表字段
- `Derived.sepsis_sepsis3.stay_id`
