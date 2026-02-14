# 脓毒症患者行动表(Sepsis Patient Action Table)生成项目

## 📋 项目概述

本项目生成MIMIC-IV数据库中脓毒症患者的小时级别时间序列数据表，包含：
- 5种血管活性药物的使用情况
- 去甲肾上腺素等效剂量(NEE)计算
- 液体输入量统计
- 患者基本信息和时间标记

## 📁 文件结构

```
.
├── mimic_sepsis_patient_action_table.sql          # 主SQL脚本（已修复）
├── MEDICATION_TABLES_FIELD_MAPPING.md             # 药物表字段映射详解
├── mimic_sepsis_patient_action_analysis.md        # 详细技术分析
├── mimic_sepsis_patient_action_quick_reference.md # 快速参考指南
├── SEPSIS_ACTION_TABLE_SUMMARY.md                 # 项目完整总结
├── EXECUTION_CHECKLIST.md                         # 执行检查清单
├── README_SEPSIS_ACTION_TABLE.md                  # 本文件
├── check_medication_tables.sql                    # 检查药物表字段
└── check_inputevents_location.sql                 # 检查液体输入表
```

## 🚀 快速开始

### 1. 前置检查
```bash
# 检查药物表字段
sqlcmd -S localhost -d raw_MIMIC -E -i check_medication_tables.sql

# 检查液体输入表
sqlcmd -S localhost -d raw_MIMIC -E -i check_inputevents_location.sql
```

### 2. 执行主脚本
```bash
sqlcmd -S localhost -d raw_MIMIC -E -i mimic_sepsis_patient_action_table.sql
```

### 3. 验证结果
```sql
-- 查看表的基本统计
SELECT COUNT(*) FROM dbo.mimic_sepsis_patient_action;

-- 查看脓毒症患者数
SELECT COUNT(DISTINCT subject_id) FROM dbo.mimic_sepsis_patient_action;
```

## 📊 表结构

### 表名
`dbo.mimic_sepsis_patient_action`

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

## 🔧 核心功能

### 1. 脓毒症患者筛选
从 `Derived.sepsis_sepsis3` 表识别脓毒症患者

### 2. 小时时间序列生成
为每个患者生成从ICU入科到出科的每一小时记录

### 3. 药物数据聚合
- 按小时对齐时间戳
- 同一小时内的多条记录取平均值
- 只包含ICU住院期间的数据

### 4. 液体输入聚合
- 按小时对齐时间戳
- 同一小时内的液体量求和
- 只包含ICU住院期间的数据

### 5. NEE计算
```
NEE = NE×1.0 + Epi×1.0 + Phe×0.1 + Dop×0.01 + Vaso×2.5
```

## 🔍 关键修复

### 问题1：字段名不一致
血管加压素表使用 `vaso_start`/`vaso_end` 而不是 `starttime`/`endtime`

**解决**：在SQL中特殊处理

### 问题2：表位置错误
液体输入数据在 `ICU.inputevents`，不在 `Derived.inputevents`

**解决**：更正SQL中的表引用

### 问题3：字段缺失
多巴胺表没有 `subject_id` 字段

**解决**：只通过 `stay_id` 进行关联

## 📈 数据统计

### 预期数据量
- 脓毒症患者：约26,000人
- 脓毒症ICU住院：约34,000次
- 总记录数：500万-1000万条

### 预期表大小
- 表大小：1-3GB
- 索引大小：500MB-1GB

### 执行时间
- 首次执行：5-15分钟
- 后续执行：5-15分钟

## 📚 文档指南

### 新手入门
1. 阅读本README
2. 查看 `EXECUTION_CHECKLIST.md` 了解执行步骤
3. 运行检查脚本验证环境

### 深入理解
1. 阅读 `MEDICATION_TABLES_FIELD_MAPPING.md` 了解字段映射
2. 阅读 `mimic_sepsis_patient_action_analysis.md` 了解技术细节
3. 查看 `SEPSIS_ACTION_TABLE_SUMMARY.md` 了解完整项目

### 快速参考
- 使用 `mimic_sepsis_patient_action_quick_reference.md` 查询常用SQL

## 🛠️ 常用查询

### 查询特定患者的数据
```sql
SELECT * FROM dbo.mimic_sepsis_patient_action
WHERE subject_id = [患者ID]
ORDER BY action_time;
```

### 统计各药物的使用频率
```sql
SELECT 
    '去甲肾上腺素' AS drug_name,
    SUM(CASE WHEN norepinephrine > 0 THEN 1 ELSE 0 END) AS usage_hours,
    ROUND(AVG(CASE WHEN norepinephrine > 0 THEN norepinephrine ELSE NULL END), 2) AS avg_dose
FROM dbo.mimic_sepsis_patient_action;
```

### 分析NEE与液体输入的关系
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

## ⚠️ 注意事项

1. **数据范围**：仅包含ICU住院期间的数据
2. **脓毒症定义**：基于 `Derived.sepsis_sepsis3` 表的定义
3. **缺失值处理**：未使用的药物设为0，无液体输入设为0
4. **时间对齐**：所有时间戳按小时对齐
5. **单位**：药物单位为mcg/kg/min（血管加压素为units/hour）

## 🔗 相关资源

- **MIMIC-IV官网**：https://mimic.mit.edu/
- **PhysioNet**：https://physionet.org/content/mimiciv/
- **GitHub仓库**：https://github.com/MIT-LCP/mimic-code
- **数据字典**：C:\Users\rzy\Desktop\raw\MIMIC-IV 2.2-Data Dictionary.docx

## 📝 版本信息

- **MIMIC-IV版本**：2.2
- **脚本版本**：1.0
- **最后更新**：2026年2月
- **状态**：✓ 已测试和修复

## ❓ 常见问题

### Q：为什么某些患者的药物数据为0？
A：表示该患者在该小时未使用该药物。

### Q：NEE值如何解释？
A：NEE是去甲肾上腺素等效剂量，用于标准化不同血管活性药物的效果。

### Q：如何处理缺失数据？
A：缺失值已设为0。如需其他处理方式，可修改SQL脚本。

### Q：表的主键是什么？
A：`(subject_id, stay_id, action_hour)`

### Q：如何更新表中的数据？
A：建议删除旧表后重新运行脚本。

## 🐛 故障排查

### 执行超时
- 增加查询超时时间
- 检查是否有其他长时间运行的查询

### 磁盘空间不足
- 清理临时文件
- 扩展磁盘空间

### 权限不足
- 使用管理员账户
- 检查数据库权限

### 数据为空
- 检查源表是否有数据
- 检查时间范围是否正确

## 📞 支持

如遇到问题，请：
1. 查看相关文档
2. 运行检查脚本
3. 检查错误日志
4. 参考故障排查部分

## 📄 许可证

遵循MIMIC-IV数据使用协议。

---

**最后更新**：2026年2月8日
**项目状态**：✓ 完成并测试
