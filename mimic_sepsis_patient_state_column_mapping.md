# mimic_sepsis_patient_state 表列来源映射

## 表结构与数据来源分析

根据 `mimic_patient_state_table_v6.sql` 脚本，`mimic_sepsis_patient_state` 表的每一列来自以下Derived表：

---

## 1. 患者标识列

| 列名 | 数据类型 | 来源表 | 说明 |
|------|---------|--------|------|
| `subject_id` | INT | `Derived.icustay_detail` | 患者唯一标识符 |
| `stay_id` | INT | `Derived.icustay_detail` | ICU住院唯一标识符 |
| `hadm_id` | INT | `Derived.icustay_detail` | 住院记录唯一标识符（在extract_sepsis_from_patient_state.sql中添加） |

---

## 2. 时间相关列

| 列名 | 数据类型 | 来源表 | 说明 |
|------|---------|--------|------|
| `state_hour` | INT | 计算字段 | 从ICU入院开始的小时数（DATEDIFF计算） |
| `state_time` | DATETIME | `Derived.measurement_vital_sign` | 状态时间戳（按小时聚合） |

---

## 3. 患者基础信息列

| 列名 | 数据类型 | 来源表 | 说明 |
|------|---------|--------|------|
| `age` | INT | `Derived.icustay_detail` | 入院年龄（admission_age） |
| `gender` | VARCHAR(10) | `Derived.icustay_detail` | 患者性别 |

---

## 4. 生命体征列（共7个）

| 列名 | 数据类型 | 来源表 | 说明 |
|------|---------|--------|------|
| `heart_rate` | FLOAT | `Derived.measurement_vital_sign` | 心率（次/分钟） |
| `systolic_bp` | FLOAT | `Derived.measurement_vital_sign` | 收缩压（mmHg） |
| `diastolic_bp` | FLOAT | `Derived.measurement_vital_sign` | 舒张压（mmHg） |
| `mean_bp` | FLOAT | `Derived.measurement_vital_sign` | 平均动脉压（mmHg） |
| `respiratory_rate` | FLOAT | `Derived.measurement_vital_sign` | 呼吸频率（次/分钟） |
| `temperature` | FLOAT | `Derived.measurement_vital_sign` | 体温（摄氏度） |
| `spo2` | FLOAT | `Derived.measurement_vital_sign` | 血氧饱和度（%） |

**来源表详情**：
- 表名：`Derived.measurement_vital_sign`
- 字段映射：
  - `sbp` → `systolic_bp`
  - `dbp` → `diastolic_bp`
  - `mbp` → `mean_bp`
  - `resp_rate` → `respiratory_rate`

---

## 5. 血气分析列（共5个）

| 列名 | 数据类型 | 来源表 | 说明 |
|------|---------|--------|------|
| `ph` | FLOAT | `Derived.measurement_bg` | 酸碱度 |
| `pao2` | FLOAT | `Derived.measurement_bg` | 动脉血氧分压（mmHg） |
| `paco2` | FLOAT | `Derived.measurement_bg` | 动脉血二氧化碳分压（mmHg） |
| `fio2` | FLOAT | `Derived.measurement_bg` | 吸入氧浓度（%） |
| `pao2_fio2_ratio` | FLOAT | `Derived.measurement_bg` | 氧合指数（P/F比值） |

**来源表详情**：
- 表名：`Derived.measurement_bg`
- 字段映射：
  - `po2` → `pao2`
  - `pco2` → `paco2`
  - `pao2fio2ratio` → `pao2_fio2_ratio`

---

## 6. 血常规列（共3个）

| 列名 | 数据类型 | 来源表 | 说明 |
|------|---------|--------|------|
| `wbc` | FLOAT | `Derived.measurement_complete_blood_count` | 白细胞计数（K/uL） |
| `hemoglobin` | FLOAT | `Derived.measurement_complete_blood_count` | 血红蛋白（g/dL） |
| `platelet` | FLOAT | `Derived.measurement_complete_blood_count` | 血小板计数（K/uL） |

**来源表详情**：
- 表名：`Derived.measurement_complete_blood_count`

---

## 7. 电解质和肾功能列（共7个）

| 列名 | 数据类型 | 来源表 | 说明 |
|------|---------|--------|------|
| `sodium` | FLOAT | `Derived.measurement_chemistry` | 钠离子（mEq/L） |
| `potassium` | FLOAT | `Derived.measurement_chemistry` | 钾离子（mEq/L） |
| `chloride` | FLOAT | `Derived.measurement_chemistry` | 氯离子（mEq/L） |
| `bicarbonate` | FLOAT | `Derived.measurement_chemistry` | 碳酸氢根（mEq/L） |
| `creatinine` | FLOAT | `Derived.measurement_chemistry` | 肌酐（mg/dL） |
| `bun` | FLOAT | `Derived.measurement_chemistry` | 血尿素氮（mg/dL） |
| `albumin` | FLOAT | `Derived.measurement_chemistry` | 白蛋白（g/dL） |

**来源表详情**：
- 表名：`Derived.measurement_chemistry`

---

## 8. 肝功能和代谢列（共2个）

| 列名 | 数据类型 | 来源表 | 说明 |
|------|---------|--------|------|
| `bilirubin` | FLOAT | **未在v6脚本中处理** | 胆红素（mg/dL） |
| `lactate` | FLOAT | `Derived.measurement_bg` | 乳酸（mmol/L） |

**注意**：
- `bilirubin` 在v6脚本中**没有被填充**，始终为NULL
- `lactate` 来自血气分析表 `Derived.measurement_bg`

---

## 9. 临床评分列（共3个）

| 列名 | 数据类型 | 来源表 | 说明 |
|------|---------|--------|------|
| `apache_score` | INT | `Derived.score_apsiii` | APACHE III评分 |
| `gcs_score` | INT | `Derived.measurement_gcs` | 格拉斯哥昏迷评分 |
| `sofa_score` | INT | `Derived.score_sofa` | SOFA评分 |

**来源表详情**：
- `apache_score`：来自 `Derived.score_apsiii` 表的 `apsiii` 字段
- `gcs_score`：来自 `Derived.measurement_gcs` 表（按小时聚合平均值）
- `sofa_score`：来自 `Derived.score_sofa` 表的 `sofa_24hours` 字段

---

## 10. 治疗干预标志列（共2个）

| 列名 | 数据类型 | 来源表 | 说明 |
|------|---------|--------|------|
| `is_ventilated` | INT | `Derived.treatment_ventilation` | 是否机械通气（1=是，0=否） |
| `is_on_rrt` | INT | `Derived.treatment_rrt` | 是否肾脏替代治疗（1=是，0=否） |

**来源表详情**：
- `is_ventilated`：检查 `Derived.treatment_ventilation` 表中是否存在时间重叠的记录
- `is_on_rrt`：检查 `Derived.treatment_rrt` 表中是否存在时间差≤120分钟的记录

---

## 11. 患者预后列（共2个）

| 列名 | 数据类型 | 来源表 | 说明 |
|------|---------|--------|------|
| `hospital_expire_flag` | INT | `Derived.icustay_detail` | 院内死亡标志（1=死亡，0=存活） |
| `icu_los_days` | FLOAT | `Derived.icustay_detail` | ICU住院天数（los_icu） |

---

## 数据聚合方式

### 按小时聚合的表
以下表中的数据按小时聚合（取平均值）：
- `Derived.measurement_vital_sign` - 生命体征
- `Derived.measurement_bg` - 血气分析
- `Derived.measurement_complete_blood_count` - 血常规
- `Derived.measurement_chemistry` - 生化检查
- `Derived.measurement_gcs` - GCS评分

### 直接关联的表
以下表直接关联，不进行聚合：
- `Derived.icustay_detail` - 患者基础信息
- `Derived.score_apsiii` - APACHE评分
- `Derived.score_sofa` - SOFA评分
- `Derived.treatment_ventilation` - 机械通气
- `Derived.treatment_rrt` - 肾脏替代治疗

---

## 缺失值处理

### 第一层：患者级别填补
- 使用同一患者同一ICU住院中的平均值填补生命体征和实验室检查的缺失值

### 第二层：全局填补
- 使用全局平均值填补临床评分的缺失值

### 未处理的列
- `bilirubin` - 在v6脚本中完全未处理，始终为NULL

---

## 问题总结

### 已识别的问题

1. **bilirubin 列未被填充**
   - 在v6脚本中没有从任何Derived表中提取bilirubin数据
   - 该列始终为NULL
   - 需要从 `Derived.measurement_bg` 或其他表中补充

2. **数据来源不完整**
   - v6脚本中没有处理所有可用的Derived表
   - 某些临床指标可能被遗漏

3. **时间对齐问题**
   - 不同表的时间戳可能不完全对齐
   - 某些记录可能因为时间窗口不匹配而被遗漏

---

## 建议

1. **补充bilirubin数据**
   - 从 `Derived.measurement_bg` 表中提取bilirubin
   - 或从其他肝功能相关的表中提取

2. **验证数据完整性**
   - 检查每个Derived表中是否真的存在这些字段
   - 确认字段名称是否与脚本中使用的名称一致

3. **优化时间窗口**
   - 考虑扩大时间匹配窗口以获取更多数据
   - 或使用更灵活的时间对齐策略
