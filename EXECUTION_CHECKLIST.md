# 脓毒症患者行动表执行检查清单

## 执行前检查

### 数据库连接
- [ ] SQL Server已启动
- [ ] 数据库 `raw_MIMIC` 可访问
- [ ] 具有足够的权限（CREATE TABLE, INSERT, CREATE INDEX）

### 源表验证
- [ ] `Derived.sepsis_sepsis3` 表存在
- [ ] `Derived.icustay_detail` 表存在
- [ ] `Derived.medication_norepinephrine` 表存在
- [ ] `Derived.medication_epinephrine` 表存在
- [ ] `Derived.medication_phenylephrine` 表存在
- [ ] `Derived.medication_dopamine` 表存在
- [ ] `Derived.medication_vasopressin` 表存在
- [ ] `ICU.inputevents` 表存在

### 字段验证
- [ ] `medication_norepinephrine` 有 `starttime`, `endtime`, `vaso_rate` 字段
- [ ] `medication_epinephrine` 有 `starttime`, `endtime`, `vaso_rate` 字段
- [ ] `medication_phenylephrine` 有 `starttime`, `endtime`, `vaso_rate` 字段
- [ ] `medication_dopamine` 有 `starttime`, `endtime`, `vaso_rate` 字段
- [ ] `medication_vasopressin` 有 `vaso_start`, `vaso_end`, `vaso_rate` 字段
- [ ] `ICU.inputevents` 有 `starttime`, `amount`, `stay_id` 字段

### 磁盘空间
- [ ] 至少有 10GB 可用磁盘空间
- [ ] 数据库文件所在磁盘有足够空间

### 备份
- [ ] 已备份重要数据（如果需要）
- [ ] 已记录现有表的统计信息

## 执行步骤

### 步骤1：运行检查脚本
```bash
# 检查药物表字段
sqlcmd -S localhost -d raw_MIMIC -E -i check_medication_tables.sql

# 检查液体输入表
sqlcmd -S localhost -d raw_MIMIC -E -i check_inputevents_location.sql
```

**检查项**：
- [ ] 所有表都能成功查询
- [ ] 字段名称与预期一致
- [ ] 数据量不为0

### 步骤2：执行主脚本
```bash
sqlcmd -S localhost -d raw_MIMIC -E -i mimic_sepsis_patient_action_table.sql
```

**监控项**：
- [ ] 脚本开始执行
- [ ] 第一步：创建表结构 ✓
- [ ] 第二步：插入数据 ✓
- [ ] 第三步：创建索引 ✓
- [ ] 第四步：数据质量验证 ✓
- [ ] 脚本成功完成

### 步骤3：验证结果

#### 3.1 检查表是否创建
```sql
SELECT * FROM INFORMATION_SCHEMA.TABLES 
WHERE TABLE_NAME = 'mimic_sepsis_patient_action';
```
- [ ] 表存在

#### 3.2 检查数据量
```sql
SELECT COUNT(*) AS total_records FROM dbo.mimic_sepsis_patient_action;
```
- [ ] 记录数 > 0
- [ ] 记录数合理（预期：数百万条）

#### 3.3 检查脓毒症患者数
```sql
SELECT COUNT(DISTINCT subject_id) AS patient_count 
FROM dbo.mimic_sepsis_patient_action;
```
- [ ] 患者数 > 0
- [ ] 患者数合理（预期：20,000-30,000）

#### 3.4 检查脓毒症ICU住院数
```sql
SELECT COUNT(DISTINCT stay_id) AS stay_count 
FROM dbo.mimic_sepsis_patient_action;
```
- [ ] 住院数 > 0
- [ ] 住院数合理（预期：30,000-40,000）

#### 3.5 检查血管活性药物使用
```sql
SELECT 
    SUM(CASE WHEN is_on_vasopressor = 1 THEN 1 ELSE 0 END) AS vasopressor_hours,
    ROUND(100.0 * SUM(CASE WHEN is_on_vasopressor = 1 THEN 1 ELSE 0 END) / COUNT(*), 2) AS percentage
FROM dbo.mimic_sepsis_patient_action;
```
- [ ] 使用血管活性药物的记录数 > 0
- [ ] 使用比例在 10%-50% 之间（合理范围）

#### 3.6 检查NEE值
```sql
SELECT 
    MIN(norepinephrine_equivalent) AS min_nee,
    MAX(norepinephrine_equivalent) AS max_nee,
    AVG(norepinephrine_equivalent) AS avg_nee
FROM dbo.mimic_sepsis_patient_action
WHERE norepinephrine_equivalent > 0;
```
- [ ] 最小值 >= 0
- [ ] 最大值 <= 100（合理范围）
- [ ] 平均值在 5-20 之间（合理范围）

#### 3.7 检查液体输入
```sql
SELECT 
    MIN(fluid_input) AS min_fluid,
    MAX(fluid_input) AS max_fluid,
    AVG(fluid_input) AS avg_fluid
FROM dbo.mimic_sepsis_patient_action
WHERE fluid_input > 0;
```
- [ ] 最小值 > 0
- [ ] 最大值 <= 10000（合理范围）
- [ ] 平均值在 100-1000 之间（合理范围）

#### 3.8 检查索引
```sql
SELECT * FROM sys.indexes 
WHERE object_id = OBJECT_ID('dbo.mimic_sepsis_patient_action');
```
- [ ] idx_subject_stay 存在
- [ ] idx_action_time 存在
- [ ] idx_action_hour 存在
- [ ] idx_is_on_vasopressor 存在

#### 3.9 检查主键
```sql
SELECT * FROM INFORMATION_SCHEMA.TABLE_CONSTRAINTS 
WHERE TABLE_NAME = 'mimic_sepsis_patient_action' 
AND CONSTRAINT_TYPE = 'PRIMARY KEY';
```
- [ ] 主键存在

#### 3.10 检查样本数据
```sql
SELECT TOP 10 * FROM dbo.mimic_sepsis_patient_action 
WHERE is_on_vasopressor = 1 
ORDER BY subject_id, action_time;
```
- [ ] 数据格式正确
- [ ] 时间戳合理
- [ ] 药物值合理
- [ ] 液体输入值合理

## 常见问题排查

### 问题：执行超时
**解决**：
- [ ] 增加查询超时时间
- [ ] 检查是否有其他长时间运行的查询
- [ ] 考虑分批执行

### 问题：磁盘空间不足
**解决**：
- [ ] 清理临时文件
- [ ] 删除旧表
- [ ] 扩展磁盘空间

### 问题：权限不足
**解决**：
- [ ] 使用管理员账户
- [ ] 检查数据库权限
- [ ] 检查文件系统权限

### 问题：表已存在
**解决**：
- [ ] 脚本会自动删除旧表
- [ ] 如果需要保留旧表，先重命名

### 问题：数据为空
**解决**：
- [ ] 检查源表是否有数据
- [ ] 检查时间范围是否正确
- [ ] 检查脓毒症患者是否存在

### 问题：NEE值异常
**解决**：
- [ ] 检查药物表的单位
- [ ] 验证NEE计算公式
- [ ] 检查是否有NULL值

## 执行后清理

### 临时文件
- [ ] 删除检查脚本（可选）
- [ ] 清理日志文件（可选）

### 备份
- [ ] 备份新生成的表（可选）
- [ ] 记录执行时间和数据量

### 文档
- [ ] 更新项目文档
- [ ] 记录执行日期和版本
- [ ] 保存执行日志

## 性能基准

### 预期执行时间
- 首次执行：5-15分钟
- 后续执行：5-15分钟

### 预期数据量
- 总记录数：500万-1000万
- 脓毒症患者：20,000-30,000
- 脓毒症ICU住院：30,000-40,000

### 预期表大小
- 表大小：1-3GB
- 索引大小：500MB-1GB

## 成功标志

✓ 所有检查项都已完成
✓ 表成功创建
✓ 数据成功插入
✓ 索引成功创建
✓ 数据质量验证通过
✓ 样本数据检查通过

## 后续步骤

1. [ ] 运行分析查询验证数据质量
2. [ ] 导出数据用于进一步分析
3. [ ] 更新相关文档
4. [ ] 通知相关人员
5. [ ] 归档执行日志

## 联系方式

如遇到问题，请参考：
- MEDICATION_TABLES_FIELD_MAPPING.md - 字段映射说明
- mimic_sepsis_patient_action_analysis.md - 技术分析
- SEPSIS_ACTION_TABLE_SUMMARY.md - 项目总结
