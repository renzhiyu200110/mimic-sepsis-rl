# 药物表字段映射和修复说明

## 问题描述

初始SQL脚本中使用了错误的字段名称，导致执行时出现"列名 'starttime' 无效"的错误。经过调查，发现各个药物表的字段名称存在差异。

## 药物表字段实际结构

### 1. 去甲肾上腺素表 (medication_norepinephrine)

| 字段名 | 数据类型 | 说明 |
|--------|---------|------|
| `subject_id` | INT | 患者ID |
| `stay_id` | INT | ICU住院ID |
| `linkorderid` | INT | 订单链接ID |
| `vasopressor` | VARCHAR | 血管活性药物名称 |
| `vaso_rate` | FLOAT | 给药速率（mcg/kg/min） |
| `vaso_amount` | FLOAT | 给药量 |
| `starttime` | DATETIME2 | 给药开始时间 ✓ |
| `endtime` | DATETIME2 | 给药结束时间 ✓ |

**时间字段**：`starttime`, `endtime`

### 2. 肾上腺素表 (medication_epinephrine)

| 字段名 | 数据类型 | 说明 |
|--------|---------|------|
| `subject_id` | INT | 患者ID |
| `stay_id` | INT | ICU住院ID |
| `linkorderid` | INT | 订单链接ID |
| `vasopressor` | VARCHAR | 血管活性药物名称 |
| `vaso_rate` | FLOAT | 给药速率（mcg/kg/min） |
| `vaso_amount` | FLOAT | 给药量 |
| `starttime` | DATETIME2 | 给药开始时间 ✓ |
| `endtime` | DATETIME2 | 给药结束时间 ✓ |

**时间字段**：`starttime`, `endtime`

### 3. 去氧肾上腺素表 (medication_phenylephrine)

| 字段名 | 数据类型 | 说明 |
|--------|---------|------|
| `subject_id` | INT | 患者ID |
| `stay_id` | INT | ICU住院ID |
| `linkorderid` | INT | 订单链接ID |
| `vasopressor` | VARCHAR | 血管活性药物名称 |
| `vaso_rate` | FLOAT | 给药速率（mcg/kg/min） |
| `vaso_amount` | FLOAT | 给药量 |
| `starttime` | DATETIME2 | 给药开始时间 ✓ |
| `endtime` | DATETIME2 | 给药结束时间 ✓ |

**时间字段**：`starttime`, `endtime`

### 4. 多巴胺表 (medication_dopamine)

| 字段名 | 数据类型 | 说明 |
|--------|---------|------|
| `stay_id` | INT | ICU住院ID |
| `linkorderid` | INT | 订单链接ID |
| `vaso_rate` | FLOAT | 给药速率（mcg/kg/min） |
| `vaso_amount` | FLOAT | 给药量 |
| `starttime` | DATETIME2 | 给药开始时间 ✓ |
| `endtime` | DATETIME2 | 给药结束时间 ✓ |

**特点**：
- 没有 `subject_id` 字段
- 时间字段：`starttime`, `endtime`

### 5. 血管加压素表 (medication_vasopressin)

| 字段名 | 数据类型 | 说明 |
|--------|---------|------|
| `subject_id` | INT | 患者ID |
| `stay_id` | INT | ICU住院ID |
| `linkorderid` | INT | 订单链接ID |
| `vasopressor` | VARCHAR | 血管活性药物名称 |
| `vaso_rate` | FLOAT | 给药速率（units/hour） |
| `vaso_amount` | FLOAT | 给药量 |
| `vaso_start` | DATETIME2 | 给药开始时间 ⚠️ |
| `vaso_end` | DATETIME2 | 给药结束时间 ⚠️ |

**特点**：
- 时间字段名称不同：`vaso_start`, `vaso_end`（而不是 `starttime`, `endtime`）
- 这是唯一使用不同时间字段名的表

## 液体输入表

### ICU.inputevents

| 字段名 | 数据类型 | 说明 |
|--------|---------|------|
| `subject_id` | INT | 患者ID |
| `hadm_id` | INT | 医院住院ID |
| `stay_id` | INT | ICU住院ID |
| `caregiver_id` | INT | 护理人员ID |
| `starttime` | DATETIME2 | 输入开始时间 ✓ |
| `endtime` | DATETIME2 | 输入结束时间 |
| `storetime` | DATETIME2 | 存储时间 |
| `itemid` | INT | 项目ID |
| `amount` | FLOAT | 输入量（mL） ✓ |
| `amountuom` | VARCHAR | 输入量单位 |
| `rate` | FLOAT | 输入速率 |
| `rateuom` | VARCHAR | 速率单位 |
| `ordercategoryname` | VARCHAR | 订单类别名称 |
| 其他字段 | ... | ... |

**特点**：
- 表位置：`ICU.inputevents`（不是 `Derived.inputevents`）
- 数据量：约900万条记录
- 包含所有类型的液体输入

## SQL脚本修复

### 修复内容

1. **去甲肾上腺素、肾上腺素、去氧肾上腺素**
   - 使用 `starttime` 和 `endtime` 字段
   - 时间范围过滤：`WHERE starttime >= icu_intime AND endtime <= icu_outtime`

2. **多巴胺**
   - 使用 `starttime` 和 `endtime` 字段
   - 注意：没有 `subject_id`，只能通过 `stay_id` 关联

3. **血管加压素**
   - 使用 `vaso_start` 和 `vaso_end` 字段（特殊处理）
   - 时间范围过滤：`WHERE vaso_start >= icu_intime AND vaso_end <= icu_outtime`

4. **液体输入**
   - 使用 `ICU.inputevents` 表（不是 `Derived.inputevents`）
   - 使用 `starttime` 字段
   - 时间范围过滤：`WHERE starttime >= icu_intime AND starttime <= icu_outtime`

### 修复后的聚合逻辑

```sql
-- 去甲肾上腺素、肾上腺素、去氧肾上腺素（标准模式）
WHERE nor.starttime >= sp.icu_intime AND nor.endtime <= sp.icu_outtime

-- 多巴胺（标准模式，但无subject_id）
WHERE dop.starttime >= sp.icu_intime AND dop.endtime <= sp.icu_outtime

-- 血管加压素（特殊字段名）
WHERE vas.vaso_start >= sp.icu_intime AND vas.vaso_end <= sp.icu_outtime

-- 液体输入（ICU表）
WHERE ie.starttime >= sp.icu_intime AND ie.starttime <= sp.icu_outtime
```

## 关键发现

### 1. 字段名不一致
- 大多数表使用 `starttime`/`endtime`
- 血管加压素表使用 `vaso_start`/`vaso_end`
- 这需要在SQL中特殊处理

### 2. 表位置差异
- 液体输入数据在 `ICU.inputevents`，不在 `Derived.inputevents`
- `Derived.inputevents` 表不存在或为空

### 3. 字段缺失
- 多巴胺表没有 `subject_id` 字段
- 只能通过 `stay_id` 进行关联

### 4. 时间范围过滤
- 药物表：使用 `starttime` 和 `endtime` 进行范围过滤
- 液体输入：只使用 `starttime` 进行范围过滤

## 验证方法

### 检查各表的数据量

```sql
-- 检查各药物表的数据量
SELECT 
    'medication_norepinephrine' AS table_name,
    COUNT(*) AS record_count,
    COUNT(DISTINCT stay_id) AS unique_stays
FROM Derived.medication_norepinephrine
UNION ALL
SELECT 'medication_epinephrine', COUNT(*), COUNT(DISTINCT stay_id)
FROM Derived.medication_epinephrine
UNION ALL
SELECT 'medication_phenylephrine', COUNT(*), COUNT(DISTINCT stay_id)
FROM Derived.medication_phenylephrine
UNION ALL
SELECT 'medication_dopamine', COUNT(*), COUNT(DISTINCT stay_id)
FROM Derived.medication_dopamine
UNION ALL
SELECT 'medication_vasopressin', COUNT(*), COUNT(DISTINCT stay_id)
FROM Derived.medication_vasopressin
UNION ALL
SELECT 'ICU.inputevents', COUNT(*), COUNT(DISTINCT stay_id)
FROM ICU.inputevents;
```

### 检查字段名称

```sql
-- 检查medication_vasopressin的时间字段
SELECT TOP 5 
    stay_id,
    vaso_start,
    vaso_end,
    vaso_rate
FROM Derived.medication_vasopressin;

-- 检查ICU.inputevents的字段
SELECT TOP 5 
    stay_id,
    starttime,
    amount
FROM ICU.inputevents;
```

## 更新的steering文件

已更新 `.kiro/steering/mimic-iv-references.md` 中的以下部分：

1. **药物表详细配置** - 添加了时间字段列
2. **输入事件表** - 更正为 `ICU.inputevents`
3. **数据来源** - 更正液体输入表位置
4. **按小时求和的表** - 更正表名

## 后续建议

1. **定期验证**：在使用这些表前，建议先运行验证查询确认字段名称
2. **文档维护**：如果MIMIC-IV版本更新，需要重新检查字段名称
3. **错误处理**：在生产环境中，建议添加 TRY-CATCH 块处理潜在的字段缺失问题
4. **性能优化**：考虑为这些表的 `stay_id` 和时间字段添加索引

## 相关文件

- `mimic_sepsis_patient_action_table.sql` - 已修复的SQL脚本
- `.kiro/steering/mimic-iv-references.md` - 已更新的参考文档
- `check_medication_tables.sql` - 字段检查脚本
- `check_inputevents_location.sql` - 液体输入表检查脚本
