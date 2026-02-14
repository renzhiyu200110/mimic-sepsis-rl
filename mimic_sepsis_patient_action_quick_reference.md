# 脓毒症患者行动表 - 快速参考指南

## 表概览

**表名**：`dbo.mimic_sepsis_patient_action`

**用途**：存储脓毒症患者的小时级别时间序列数据，包含药物使用和液体输入

**数据范围**：ICU住院期间，按小时聚合

## 字段速查表

### 患者标识
| 字段 | 类型 | 说明 |
|------|------|------|
| `subject_id` | INT | 患者ID |
| `stay_id` | INT | ICU住院ID |
| `hadm_id` | INT | 医院住院ID |

### 时间
| 字段 | 类型 | 说明 |
|------|------|------|
| `action_hour` | INT | 从ICU入科起的小时数 |
| `action_time` | DATETIME | 具体时间戳 |

### 血管活性药物（单位：mcg/kg/min）
| 字段 | 类型 | 说明 |
|------|------|------|
| `norepinephrine` | FLOAT | 去甲肾上腺素 |
| `epinephrine` | FLOAT | 肾上腺素 |
| `phenylephrine` | FLOAT | 去氧肾上腺素 |
| `dopamine` | FLOAT | 多巴胺 |
| `vasopressin` | FLOAT | 血管加压素（units/hour） |

### 计算字段
| 字段 | 类型 | 说明 |
|------|------|------|
| `norepinephrine_equivalent` | FLOAT | NEE等效剂量（mcg/kg/min） |
| `fluid_input` | FLOAT | 液体输入量（mL） |
| `is_on_vasopressor` | INT | 是否使用血管活性药物（1/0） |

## NEE计算公式

```
NEE = NE×1.0 + Epi×1.0 + Phe×0.1 + Dop×0.01 + Vaso×2.5
```

**系数表**：
| 药物 | 系数 |
|------|------|
| 去甲肾上腺素 | 1.0 |
| 肾上腺素 | 1.0 |
| 去氧肾上腺素 | 0.1 |
| 多巴胺 | 0.01 |
| 血管加压素 | 2.5 |

## 常用查询

### 1. 查看患者的药物使用时间线

```sql
SELECT 
    action_time,
    norepinephrine,
    epinephrine,
    phenylephrine,
    dopamine,
    vasopressin,
    norepinephrine_equivalent,
    fluid_input
FROM dbo.mimic_sepsis_patient_action
WHERE subject_id = [患者ID]
ORDER BY action_time;
```

### 2. 统计使用血管活性药物的患者

```sql
SELECT 
    COUNT(DISTINCT subject_id) AS patient_count,
    COUNT(DISTINCT stay_id) AS stay_count,
    SUM(CASE WHEN is_on_vasopressor = 1 THEN 1 ELSE 0 END) AS vasopressor_hours
FROM dbo.mimic_sepsis_patient_action;
```

### 3. 按NEE剂量分类统计

```sql
SELECT 
    CASE 
        WHEN norepinephrine_equivalent = 0 THEN '无血管活性药物'
        WHEN norepinephrine_equivalent <= 5 THEN '低剂量 (≤5)'
        WHEN norepinephrine_equivalent <= 15 THEN '中等剂量 (5-15)'
        ELSE '高剂量 (>15)'
    END AS nee_category,
    COUNT(*) AS record_count,
    ROUND(AVG(fluid_input), 2) AS avg_fluid_input
FROM dbo.mimic_sepsis_patient_action
GROUP BY CASE 
    WHEN norepinephrine_equivalent = 0 THEN '无血管活性药物'
    WHEN norepinephrine_equivalent <= 5 THEN '低剂量 (≤5)'
    WHEN norepinephrine_equivalent <= 15 THEN '中等剂量 (5-15)'
    ELSE '高剂量 (>15)'
END
ORDER BY nee_category;
```

### 4. 查看各药物的使用统计

```sql
SELECT 
    '去甲肾上腺素' AS drug_name,
    SUM(CASE WHEN norepinephrine > 0 THEN 1 ELSE 0 END) AS usage_hours,
    ROUND(AVG(CASE WHEN norepinephrine > 0 THEN norepinephrine ELSE NULL END), 2) AS avg_dose
FROM dbo.mimic_sepsis_patient_action
UNION ALL
SELECT 
    '肾上腺素',
    SUM(CASE WHEN epinephrine > 0 THEN 1 ELSE 0 END),
    ROUND(AVG(CASE WHEN epinephrine > 0 THEN epinephrine ELSE NULL END), 2)
FROM dbo.mimic_sepsis_patient_action
UNION ALL
SELECT 
    '去氧肾上腺素',
    SUM(CASE WHEN phenylephrine > 0 THEN 1 ELSE 0 END),
    ROUND(AVG(CASE WHEN phenylephrine > 0 THEN phenylephrine ELSE NULL END), 2)
FROM dbo.mimic_sepsis_patient_action
UNION ALL
SELECT 
    '多巴胺',
    SUM(CASE WHEN dopamine > 0 THEN 1 ELSE 0 END),
    ROUND(AVG(CASE WHEN dopamine > 0 THEN dopamine ELSE NULL END), 2)
FROM dbo.mimic_sepsis_patient_action
UNION ALL
SELECT 
    '血管加压素',
    SUM(CASE WHEN vasopressin > 0 THEN 1 ELSE 0 END),
    ROUND(AVG(CASE WHEN vasopressin > 0 THEN vasopressin ELSE NULL END), 2)
FROM dbo.mimic_sepsis_patient_action;
```

### 5. 分析液体输入与NEE的关系

```sql
SELECT 
    ROUND(norepinephrine_equivalent, 1) AS nee_value,
    COUNT(*) AS record_count,
    ROUND(AVG(fluid_input), 2) AS avg_fluid_input,
    ROUND(SUM(fluid_input), 0) AS total_fluid_input
FROM dbo.mimic_sepsis_patient_action
WHERE is_on_vasopressor = 1
GROUP BY ROUND(norepinephrine_equivalent, 1)
ORDER BY nee_value;
```

### 6. 查找使用多种血管活性药物的时间段

```sql
SELECT 
    subject_id,
    stay_id,
    action_time,
    CASE WHEN norepinephrine > 0 THEN 1 ELSE 0 END +
    CASE WHEN epinephrine > 0 THEN 1 ELSE 0 END +
    CASE WHEN phenylephrine > 0 THEN 1 ELSE 0 END +
    CASE WHEN dopamine > 0 THEN 1 ELSE 0 END +
    CASE WHEN vasopressin > 0 THEN 1 ELSE 0 END AS drug_count,
    norepinephrine_equivalent
FROM dbo.mimic_sepsis_patient_action
WHERE is_on_vasopressor = 1
  AND (CASE WHEN norepinephrine > 0 THEN 1 ELSE 0 END +
       CASE WHEN epinephrine > 0 THEN 1 ELSE 0 END +
       CASE WHEN phenylephrine > 0 THEN 1 ELSE 0 END +
       CASE WHEN dopamine > 0 THEN 1 ELSE 0 END +
       CASE WHEN vasopressin > 0 THEN 1 ELSE 0 END) >= 2
ORDER BY subject_id, action_time;
```

## 数据特性

### 缺失值处理
- 未使用的药物：0
- 无液体输入：0
- 无血管活性药物：`is_on_vasopressor = 0`

### 时间对齐
- 所有时间戳按小时对齐
- 同一小时内的多条记录已聚合
- 药物数据：取平均值
- 液体输入：求和

### 数据范围
- 仅包含ICU住院期间
- 脓毒症患者定义基于 `Derived.sepsis_sepsis3`

## 索引信息

表上已创建以下索引以提高查询性能：

```
idx_subject_stay      - (subject_id, stay_id)
idx_action_time       - (action_time)
idx_action_hour       - (action_hour)
idx_is_on_vasopressor - (is_on_vasopressor)
```

## 主键

```
PRIMARY KEY (subject_id, stay_id, action_hour)
```

## 相关表

| 表名 | 用途 |
|------|------|
| `Derived.sepsis_sepsis3` | 脓毒症患者识别 |
| `Derived.icustay_detail` | ICU住院信息 |
| `Derived.medication_norepinephrine` | 去甲肾上腺素数据 |
| `Derived.medication_epinephrine` | 肾上腺素数据 |
| `Derived.medication_phenylephrine` | 去氧肾上腺素数据 |
| `Derived.medication_dopamine` | 多巴胺数据 |
| `Derived.medication_vasopressin` | 血管加压素数据 |
| `Derived.inputevents` | 液体输入数据 |

## 执行建议

1. **首次执行**：预计需要5-15分钟（取决于数据量）
2. **后续执行**：建议先删除旧表再重新生成
3. **监控**：查看执行日志中的数据质量验证结果
4. **备份**：重要分析前建议备份表数据

## 故障排查

### 问题：表为空
- 检查 `Derived.sepsis_sepsis3` 表是否有数据
- 检查 `Derived.icustay_detail` 表是否有数据

### 问题：NEE值异常
- 检查各药物表的 `vaso_rate` 字段是否有数据
- 验证单位是否正确（mcg/kg/min）

### 问题：液体输入为0
- 检查 `Derived.inputevents` 表是否有数据
- 验证时间范围是否正确

### 问题：查询性能慢
- 使用索引进行过滤
- 考虑按时间范围分批查询
- 检查是否有其他长时间运行的查询
