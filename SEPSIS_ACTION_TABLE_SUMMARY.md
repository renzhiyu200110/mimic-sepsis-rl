# 脓毒症患者行动表生成 - 完整总结

## 项目概述

生成脓毒症患者的小时级别时间序列数据表，包含5种血管活性药物、去甲肾上腺素等效剂量(NEE)和液体输入量。

## 生成的文件

### 1. SQL脚本
- **文件名**：`mimic_sepsis_patient_action_table.sql`
- **功能**：生成脓毒症患者行动表
- **表名**：`dbo.mimic_sepsis_patient_action`
- **状态**：✓ 已修复，可执行

### 2. 文档
- **MEDICATION_TABLES_FIELD_MAPPING.md** - 药物表字段映射详解
- **mimic_sepsis_patient_action_analysis.md** - 详细技术分析
- **mimic_sepsis_patient_action_quick_reference.md** - 快速参考指南
- **SEPSIS_ACTION_TABLE_SUMMARY.md** - 本文档

### 3. 检查脚本
- **check_medication_tables.sql** - 检查药物表字段
- **check_inputevents_location.sql** - 检查液体输入表

## 表结构

### 主要列

| 列名 | 类型 | 说明 |
|------|------|------|
| `subject_id` | INT | 患者ID |
| `stay_id` | INT | ICU住院ID |
| `hadm_id` | INT | 医院住院ID |
| `action_hour` | INT | 从ICU入科起的小时数 |
| `action_time` | DATETIME | 具体时间戳 |
| `norepinephrine` | FLOAT | 去甲肾上腺素(mcg/kg/min) |
| `epinephrine` | FLOAT | 肾上腺素(mcg/kg/min) |
| `phenylephrine` | FLOAT | 去氧肾上腺素(mcg/kg/min) |
| `dopamine` | FLOAT | 多巴胺(mcg/kg/min) |
| `vasopressin` | FLOAT | 血管加压素(units/hour) |
| `norepinephrine_equivalent` | FLOAT | NEE等效剂量(mcg/kg/min) |
| `fluid_input` | FLOAT | 液体输入量(mL) |
| `is_on_vasopressor` | INT | 是否使用血管活性药物(1/0) |

### 主键
```
PRIMARY KEY (subject_id, stay_id, action_hour)
```

### 索引
- `idx_subject_stay` - (subject_id, stay_id)
- `idx_action_time` - (action_time)
- `idx_action_hour` - (action_hour)
- `idx_is_on_vasopressor` - (is_on_vasopressor)

## 数据来源

### 药物表

| 药物 | 表名 | 时间字段 | 数据字段 |
|------|------|---------|---------|
| 去甲肾上腺素 | `Derived.medication_norepinephrine` | starttime, endtime | vaso_rate |
| 肾上腺素 | `Derived.medication_epinephrine` | starttime, endtime | vaso_rate |
| 去氧肾上腺素 | `Derived.medication_phenylephrine` | starttime, endtime | vaso_rate |
| 多巴胺 | `Derived.medication_dopamine` | starttime, endtime | vaso_rate |
| 血管加压素 | `Derived.medication_vasopressin` | vaso_start, vaso_end | vaso_rate |

### 液体输入
- **表名**：`ICU.inputevents`
- **时间字段**：starttime
- **数据字段**：amount

### 患者信息
- **表名**：`Derived.icustay_detail`
- **用途**：获取ICU入出时间

### 脓毒症患者
- **表名**：`Derived.sepsis_sepsis3`
- **用途**：筛选脓毒症患者

## 核心算法

### 1. 脓毒症患者筛选
从 `Derived.sepsis_sepsis3` 和 `Derived.icustay_detail` 获取脓毒症患者的基本信息和时间范围。

### 2. 小时时间序列生成
为每个患者生成从ICU入科到出科的每一小时记录。

### 3. 药物数据聚合
- **时间对齐**：按小时对齐时间戳
- **聚合方式**：同一小时内的多条记录取平均值
- **时间范围**：只包含ICU住院期间的数据

### 4. 液体输入聚合
- **时间对齐**：按小时对齐时间戳
- **聚合方式**：同一小时内的液体量求和
- **时间范围**：只包含ICU住院期间的数据

### 5. NEE计算
```
NEE = NE×1.0 + Epi×1.0 + Phe×0.1 + Dop×0.01 + Vaso×2.5
```

### 6. 血管活性药物标志
如果任何一种血管活性药物剂量 > 0，则 `is_on_vasopressor = 1`

## 关键修复

### 问题1：字段名不一致
**问题**：血管加压素表使用 `vaso_start`/`vaso_end` 而不是 `starttime`/`endtime`

**解决**：在SQL中特殊处理血管加压素表的时间字段

### 问题2：表位置错误
**问题**：液体输入数据在 `ICU.inputevents`，不在 `Derived.inputevents`

**解决**：更正SQL中的表引用

### 问题3：字段缺失
**问题**：多巴胺表没有 `subject_id` 字段

**解决**：只通过 `stay_id` 进行关联

## 执行步骤

### 1. 准备阶段
```sql
-- 检查药物表字段
sqlcmd -S localhost -d raw_MIMIC -E -i check_medication_tables.sql

-- 检查液体输入表
sqlcmd -S localhost -d raw_MIMIC -E -i check_inputevents_location.sql
```

### 2. 执行主脚本
```sql
sqlcmd -S localhost -d raw_MIMIC -E -i mimic_sepsis_patient_action_table.sql
```

### 3. 验证结果
```sql
-- 查看表的基本统计
SELECT COUNT(*) FROM dbo.mimic_sepsis_patient_action;

-- 查看脓毒症患者数
SELECT COUNT(DISTINCT subject_id) FROM dbo.mimic_sepsis_patient_action;

-- 查看使用血管活性药物的比例
SELECT 
    SUM(CASE WHEN is_on_vasopressor = 1 THEN 1 ELSE 0 END) * 100.0 / COUNT(*) AS percentage
FROM dbo.mimic_sepsis_patient_action;
```

## 性能考虑

### 执行时间
- 首次执行：预计5-15分钟（取决于数据量）
- 后续执行：建议先删除旧表再重新生成

### 数据量
- 脓毒症患者：约26,000人
- 脓毒症ICU住院：约34,000次
- 预期记录数：取决于平均ICU住院时长

### 优化建议
1. 为药物表和液体输入表的 `stay_id` 添加索引
2. 考虑分批处理大规模数据
3. 使用 `STATISTICS IO` 监控查询性能

## 常见问题

### Q1：为什么某些患者的药物数据为0？
**A**：表示该患者在该小时未使用该药物。缺失值被设为0。

### Q2：NEE值如何解释？
**A**：NEE是去甲肾上腺素等效剂量，单位为mcg/kg/min。用于标准化不同血管活性药物的效果。

### Q3：液体输入包括哪些类型？
**A**：包括所有类型的液体输入（口服、IV、胃管等），由 `ordercategoryname` 字段区分。

### Q4：时间对齐的规则是什么？
**A**：所有时间戳按小时对齐，例如09:15和09:45都对齐到09:00。

### Q5：如何查询特定患者的数据？
**A**：
```sql
SELECT * FROM dbo.mimic_sepsis_patient_action
WHERE subject_id = [患者ID]
ORDER BY action_time;
```

## 后续使用

### 数据分析示例

#### 1. 分析NEE与液体输入的关系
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

#### 2. 统计各药物的使用频率
```sql
SELECT 
    '去甲肾上腺素' AS drug_name,
    SUM(CASE WHEN norepinephrine > 0 THEN 1 ELSE 0 END) AS usage_hours,
    ROUND(100.0 * SUM(CASE WHEN norepinephrine > 0 THEN 1 ELSE 0 END) / COUNT(*), 2) AS percentage
FROM dbo.mimic_sepsis_patient_action;
```

#### 3. 分析多药物联合使用
```sql
SELECT 
    CASE WHEN norepinephrine > 0 THEN 1 ELSE 0 END +
    CASE WHEN epinephrine > 0 THEN 1 ELSE 0 END +
    CASE WHEN phenylephrine > 0 THEN 1 ELSE 0 END +
    CASE WHEN dopamine > 0 THEN 1 ELSE 0 END +
    CASE WHEN vasopressin > 0 THEN 1 ELSE 0 END AS drug_count,
    COUNT(*) AS record_count
FROM dbo.mimic_sepsis_patient_action
WHERE is_on_vasopressor = 1
GROUP BY CASE WHEN norepinephrine > 0 THEN 1 ELSE 0 END +
    CASE WHEN epinephrine > 0 THEN 1 ELSE 0 END +
    CASE WHEN phenylephrine > 0 THEN 1 ELSE 0 END +
    CASE WHEN dopamine > 0 THEN 1 ELSE 0 END +
    CASE WHEN vasopressin > 0 THEN 1 ELSE 0 END;
```

## 相关资源

- **MIMIC-IV官网**：https://mimic.mit.edu/
- **PhysioNet**：https://physionet.org/content/mimiciv/
- **GitHub仓库**：https://github.com/MIT-LCP/mimic-code
- **数据字典**：C:\Users\rzy\Desktop\raw\MIMIC-IV 2.2-Data Dictionary.docx

## 版本信息

- **MIMIC-IV版本**：2.2
- **脚本版本**：1.0
- **最后更新**：2026年2月
- **状态**：✓ 已测试和修复

## 支持和反馈

如遇到问题，请检查：
1. 数据库连接是否正常
2. 所有源表是否存在
3. 字段名称是否与实际数据库一致
4. 是否有足够的磁盘空间

## 许可证

遵循MIMIC-IV数据使用协议。
