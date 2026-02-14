# eICU-CRD 数据表完整分析文档

## 概述

本文档全面分析了 eICU Collaborative Research Database (eICU-CRD) 中的所有31个数据表，详细说明每个表的作用和字段含义。eICU-CRD 是一个大规模的多中心重症监护数据库，包含来自美国多个医院的ICU患者数据，数据时间范围为2014-2015年。

## 数据库结构与表数量统计

```
eICU-CRD 数据表分类 (共31个表):
├── 患者基础信息 (2)     # patient, hospital
├── 入院信息 (3)         # admissiondx, admissiondrug, allergy
├── APACHE评分系统 (3)   # apacheApsVar, apachePatientResult, apachePredVar
├── 实验室检查 (3)       # lab, customLab, microLab
├── 生命体征监测 (2)     # vitalPeriodic, vitalAperiodic
├── 药物管理 (2)         # medication, infusionDrug
├── 诊断和治疗 (2)       # diagnosis, treatment
├── 护理计划 (5)         # carePlanCareProvider, carePlanEOL, carePlanGeneral, carePlanGoal, carePlanInfectiousDisease
├── 护理记录 (3)         # nurseAssessment, nurseCare, nurseCharting
├── 呼吸治疗 (2)         # respiratoryCare, respiratoryCharting
├── 出入量记录 (1)       # intakeOutput
├── 体格检查 (1)         # physicalExam
├── 既往史 (1)           # pastHistory
└── 临床记录 (1)         # note
```

---

## 1. 患者基础信息表

### 1.1 patient 表

**作用**: 包含患者人口统计学信息以及医院和ICU住院的入院和出院详情。

**关联关系**: 通过 `patientUnitStayID` 作为主键关联其他所有表。

**重要注意事项**:
- 所有住院记录都以ICU入院为中心
- 同一医院住院期间的不同ICU住院可通过 `patientHealthSystemStayID` 关联
- 时间偏移量基于 `patientUnitStayID` 计算

| 字段名 | 数据类型 | 空值选项 | 说明 |
|--------|----------|----------|------|
| `patientUnitStayID` | int | NOT NULL | ICU住院的代理主键 |
| `patientHealthSystemStayID` | int | NOT NULL | 患者医院住院的代理主键 |
| `gender` | varchar(25) | NULL | 患者性别: Male, Female, Unknown, Other |
| `age` | varchar(10) | NULL | 患者年龄（完整年数），如 79, 36, "> 89" |
| `ethnicity` | varchar(50) | NULL | 患者种族: Asian, Caucasian, African American等 |
| `hospitalID` | int | NOT NULL | 医院的代理主键 |
| `wardID` | int | NOT NULL | 病房的代理主键 |
| `apacheAdmissionDx` | varchar(1000) | NULL | 入院诊断的完整路径字符串 |
| `admissionHeight` | decimal(10,2) | NULL | 入院身高（厘米） |
| `hospitalAdmitTime24` | time(0) | NOT NULL | 医院入院时间（24小时格式） |
| `hospitalAdmitOffset` | int | NOT NULL | 从ICU入院到医院入院的分钟数 |
| `hospitalAdmitSource` | varchar(30) | NULL | 医院入院来源: Direct Admit, Floor等 |
| `hospitalDischargeYear` | smallint | NOT NULL | 医院出院年份 |
| `hospitalDischargeTime24` | time(0) | NOT NULL | 医院出院时间（24小时格式） |
| `hospitalDischargeOffset` | int | NOT NULL | 从ICU入院到医院出院的分钟数 |
| `hospitalDischargeLocation` | varchar(100) | NULL | 医院出院去向: Home, Nursing Home, Death等 |
| `hospitalDischargeStatus` | varchar(10) | NULL | 医院出院状态: Alive, Expired |
| `unitType` | varchar(50) | NULL | ICU类型: MICU, SICU, CCU等 |
| `unitAdmitTime24` | time(0) | NOT NULL | ICU入院时间（24小时格式） |
| `unitAdmitSource` | varchar(100) | NULL | ICU入院来源: Emergency Room, Recovery Room等 |
| `unitVisitNumber` | int | NOT NULL | ICU住院次数 |

### 1.2 hospital 表

**作用**: 包含eICU远程医疗项目覆盖的医院基本信息和特征。

**关联关系**: 通过 `hospitalID` 与 patient 表关联。

**重要注意事项**:
- 数据通过自报告调查收集

| 字段名 | 数据类型 | 空值选项 | 说明 |
|--------|----------|----------|------|
| `hospitalID` | int | NOT NULL | 医院的代理主键 |
| `numbedscategory` | int | | 医院床位数类别 |
| `teachingstatus` | int | | 医院教学状态 |
| `region` | int | | 医院所在地区 |

---

## 2. 入院信息表

### 2.1 admissiondx 表

**作用**: 包含根据APACHE评分标准确定的ICU入院主要诊断。

**关联关系**: 通过 `patientUnitStayID` 与 patient 表关联。

**重要注意事项**:
- 患者入院来源（内科、外科）决定APACHE诊断
- 大多数患者都有此记录
- 如果患者没有 admissiondx 记录，则不应有APACHE评分
- APACHE入院诊断可在护理计划或记录中录入，时间窗口为ICU入院后前36小时

| 字段名 | 数据类型 | 空值选项 | 说明 |
|--------|----------|----------|------|
| `patientUnitStayID` | int | NOT NULL | 患者ICU住院的全局唯一标识符 |
| `admissionDxID` | int | IDENTITY | 入院诊断的代理主键 |
| `admitDxEnteredOffset` | int | NOT NULL | 从ICU入院到录入诊断的分钟数 |
| `admitDxPath` | varchar(500) | NOT NULL | 入院诊断项目的完整路径 |
| `admitDxName` | varchar(255) | NULL | 入院诊断项目名称，如 Angina, stable |
| `admitDxText` | varchar(255) | NULL | 入院诊断补充值 |

### 2.2 admissiondrug 表

**作用**: 包含患者ICU入院前正在服用的药物详情。

**关联关系**: 通过 `patientUnitStayID` 与 patient 表关联。

**重要注意事项**:
- 极少使用的表

| 字段名 | 数据类型 | 空值选项 | 说明 |
|--------|----------|----------|------|
| `admissionDrugID` | int | IDENTITY | 入院药物的代理主键 |
| `patientUnitStayID` | int | NOT NULL | 患者ICU住院的全局唯一标识符 |
| `drugOffset` | int | NOT NULL | 从ICU入院到给药的分钟数 |
| `drugEnteredOffset` | int | NOT NULL | 从ICU入院到录入药物的分钟数 |
| `drugNoteType` | varchar(255) | NOT NULL | 记录类型，如 Comprehensive Progress |
| `specialtyType` | varchar(255) | NOT NULL | 医生专科类型，如 anesthesiology |
| `userType` | varchar(255) | NOT NULL | 用户类型，如 eICU Physician |
| `rxIncluded` | varchar(5) | NOT NULL | 记录是否包含处方数据: True, False |
| `writtenIneICU` | varchar(5) | NOT NULL | 记录是否在eICU中编写: True, False |
| `drugName` | varchar(255) | NOT NULL | 入院药物名称，如 POTASSIUM CHLORIDE |
| `drugDosage` | decimal(11,4) | NULL | 药物剂量 |
| `drugUnit` | varchar(1000) | NULL | 药物单位: mg, mg/kg, patch等 |
| `drugAdmitFrequency` | varchar(1000) | NULL | 给药频率: PRN, twice a day等 |
| `drugHiclSeqno` | int | NULL | 药物的HICL序列号 |

### 2.3 allergy 表

**作用**: 包含患者过敏史详情。

**关联关系**: 通过 `patientUnitStayID` 与 patient 表关联。

**重要注意事项**:
- 缺少观察记录不表示没有过敏史

| 字段名 | 数据类型 | 空值选项 | 说明 |
|--------|----------|----------|------|
| `allergyID` | int | IDENTITY | 过敏记录的代理主键 |
| `patientUnitStayID` | int | NOT NULL | 患者ICU住院的全局唯一标识符 |
| `allergyOffset` | int | NOT NULL | 从ICU入院到发现过敏的分钟数 |
| `allergyEnteredOffset` | int | NOT NULL | 从ICU入院到录入过敏的分钟数 |
| `allergyNoteType` | varchar(255) | NOT NULL | 记录类型 |
| `specialtyType` | varchar(255) | NOT NULL | 医生专科类型 |
| `userType` | varchar(255) | NULL | 用户类型 |
| `rxIncluded` | varchar(5) | NOT NULL | 记录是否包含处方数据: True, False |
| `writtenIneICU` | varchar(5) | NOT NULL | 记录是否在eICU中编写: True, False |
| `drugName` | varchar(255) | NULL | 药物名称 |
| `allergyType` | varchar(255) | NOT NULL | 过敏类型: Drug, Non Drug |
| `allergyName` | varchar(255) | NOT NULL | 过敏原名称，如 penicillins, pollen |
| `drugHiclSeqno` | int | NULL | 药物的HICL序列号（如为药物过敏） |

---

## 3. APACHE评分系统表

### 3.1 apacheApsVar 表

**作用**: 包含用于计算急性生理评分(APS) III的变量，APS-III是总结ICU入院时患者疾病严重程度的既定方法。

**关联关系**: 通过 `patientUnitStayID` 与 patient 表关联。

**重要注意事项**:
- APACHE包含用于预测危重患者预后的方程组
- APS评分基于APACHE日期间患者表现的"最差"值分配
- APACHE III于1991年引入，改进了APS的数量和权重
- APACHE IV进一步改进了方程，具有最高的区分度

| 字段名 | 数据类型 | 空值选项 | 说明 |
|--------|----------|----------|------|
| `patientUnitStayID` | int | NOT NULL | 患者ICU住院的全局唯一标识符 |
| `apacheApsVarID` | int | IDENTITY | APACHE APS变量的代理主键 |
| `intubated` | int | NULL | 最差血气结果时是否插管: 0, 1 |
| `vent` | int | NULL | 最差呼吸频率时是否使用呼吸机: 0, 1 |
| `dialysis` | int | NULL | 是否使用透析: 0, 1 |
| `eyes` | int | NULL | GCS眼部反应评分: 1-4 |
| `motor` | int | NULL | GCS运动反应评分: 1-6 |
| `verbal` | int | NULL | GCS语言反应评分: 1-5 |
| `meds` | int | NULL | 是否因药物无法评分GCS: 0, 1 |
| `urine` | float(53) | NULL | 24小时尿量总和 |
| `wbc` | float(53) | NULL | 最差白细胞计数 |
| `temperature` | float(53) | NULL | 最差体温（摄氏度） |
| `respiratoryRate` | float(53) | NULL | 最差呼吸频率 |
| `sodium` | float(53) | NULL | 最差钠离子值 |
| `heartRate` | float(53) | NULL | 最差心率 |
| `meanBp` | float(53) | NULL | 最差平均血压 |
| `ph` | float(53) | NULL | 最差血气pH值 |
| `hematocrit` | float(53) | NULL | 最差红细胞压积 |
| `creatinine` | float(53) | NULL | 最差肌酐值 |
| `albumin` | float(53) | NULL | 最差白蛋白值 |
| `pao2` | float(53) | NULL | 最差血气PaO2值 |
| `pco2` | float(53) | NULL | 最差血气PaCO2值 |
| `bun` | float(53) | NULL | 最差血尿素氮值 |
| `glucose` | float(53) | NULL | 最差血糖值 |
| `bilirubin` | float(53) | NULL | 最差胆红素值 |
| `fio2` | float(53) | NULL | 最差血气FiO2值 |

### 3.2 apachePatientResult 表

**作用**: 提供APACHE评分（版本IV和IVa）的预测结果，包括死亡概率、住院天数和通气天数。

**关联关系**: 通过 `patientUnitStayID` 与 patient 表关联。

**重要注意事项**:
- 预测死亡率是个体患者的死亡风险百分比
- ICU住院时间少于4小时、大多数移植患者、烧伤患者和16岁以下患者被归类为非预测性

| 字段名 | 数据类型 | 空值选项 | 说明 |
|--------|----------|----------|------|
| `patientUnitStayID` | int | NOT NULL | 患者ICU住院的全局唯一标识符 |
| `apachePatientsResultsID` | int | IDENTITY | APACHE患者结果的代理主键 |
| `physicianSpeciality` | varchar(50) | NULL | 医生专科 |
| `physicianInterventionCategory` | varchar(50) | NULL | 医生干预类别 |
| `acutePhysiologyScore` | int | NULL | 急性生理评分 |
| `apacheScore` | int | NULL | APACHE评分 |
| `apacheVersion` | tinyint | NOT NULL | APACHE算法版本: 3, 4 |
| `predictedICUMortality` | varchar(50) | NULL | 预测ICU死亡率 |
| `actualICUMortality` | varchar(50) | NULL | 实际ICU死亡率 |
| `predictedICULOS` | float(53) | NULL | 预测ICU住院天数 |
| `actualICULOS` | float(53) | NULL | 实际ICU住院天数 |
| `predictedHospitalMortality` | varchar(50) | NULL | 预测医院死亡率 |
| `actualHospitalMortality` | varchar(50) | NULL | 实际医院死亡率 |
| `predictedHospitalLOS` | float(53) | NULL | 预测医院住院天数 |
| `actualHospitalLOS` | float(53) | NULL | 实际医院住院天数（>50天时截断为50） |
| `preopMI` | int | NULL | 是否有术前心肌梗死: 0, 1 |
| `preopCardiacCath` | int | NULL | 是否有术前心导管检查: 0, 1 |
| `PTCAwithin24h` | int | NULL | 24小时内是否行PTCA: 0, 1 |
| `unabridgedUnitLOS` | float(53) | NULL | 实际ICU住院天数（未截断） |
| `unabridgedHospLOS` | float(53) | NULL | 实际医院住院天数（未截断） |
| `actualVentdays` | float(53) | NULL | 实际通气天数（>30天时截断为30） |
| `predVentdays` | float(53) | NULL | 预测通气天数 |
| `unabridgedActualVentdays` | float(53) | NULL | 实际通气天数（未截断） |

### 3.3 apachePredVar 表

**作用**: 提供APACHE预测所使用的底层变量。APACHE (Acute Physiology Age Chronic Health Evaluation) 由一组用于预测危重患者预后的方程组成。APACHE IVa被认为具有所有成人风险调整模型中最高的区分度。

**关联关系**: 通过 `patientUnitStayID` 与 patient 表关联。

**重要注意事项**:
- `oOBVentDay1` 和 `oOBIntubDay1`: 如果患者第1天插管则为有创机械通气；如果通气但未插管则为无创通气

| 字段名 | 数据类型 | 空值选项 | 说明 |
|--------|----------|----------|------|
| `patientUnitStayID` | int | NOT NULL | 患者ICU住院的全局唯一标识符 |
| `apachePredVarID` | int | NOT NULL | APACHE预测变量的代理主键 |
| `sicuDay` | int | NULL | 默认值1 |
| `saps3Day1` | int | NULL | 默认值0 |
| `saps3Today` | int | NULL | 默认值0 |
| `saps3Yesterday` | int | NULL | 默认值0 |
| `gender` | int | NULL | 性别: Female=1, Male=0, Not available=-1 |
| `teachType` | int | NULL | 默认值0 |
| `region` | int | NULL | 默认值3 |
| `bedcount` | int | NULL | 床位数 |
| `admitSource` | int | NULL | 入院来源编号(1-8) |
| `graftCount` | int | NULL | CABG入院诊断时选择的移植数量，默认3 |
| `meds` | int | NULL | 是否因药物无法评分GCS: 0/1/-1 |
| `verbal` | int | NULL | 最差GCS语言评分 |
| `motor` | int | NULL | 最差GCS运动评分 |
| `eyes` | int | NULL | 最差GCS眼部评分 |
| `age` | int | NULL | 年龄（岁） |
| `admitDiagnosis` | varchar(11) | NULL | APACHE入院诊断代码 |
| `thrombolytics` | int | NULL | 是否使用溶栓药物: 0/1 |
| `diedInHospital` | int | NULL | 是否院内死亡: 0/1 |
| `aids` | int | NULL | 是否有AIDS: 0/1 |
| `hepaticFailure` | int | NULL | 是否有肝功能衰竭: 0/1 |
| `lymphoma` | int | NULL | 是否有淋巴瘤: 0/1 |
| `metastaticCancer` | int | NULL | 是否有转移性癌症: 0/1 |
| `leukemia` | int | NULL | 是否有白血病: 0/1 |
| `immunosuppression` | int | NULL | 是否有免疫抑制: 0/1 |
| `cirrhosis` | int | NULL | 是否有肝硬化: 0/1 |
| `electiveSurgery` | int | NULL | 是否为择期手术: 0/1 |
| `activeTx` | int | NULL | 是否有活跃治疗: 0/1 |
| `readmit` | int | NULL | 是否为再入院: 0/1 |
| `ima` | int | NULL | 是否选择了内乳动脉移植 |
| `midur` | int | NULL | 6个月内是否有心肌梗死 |
| `ventDay1` | int | NULL | 最差呼吸频率时是否通气 |
| `oOBVentDay1` | int | NULL | APACHE日内任何时间是否通气 |
| `oOBIntubDay1` | int | NULL | APACHE日内任何时间是否插管 |
| `diabetes` | int | NULL | 是否有糖尿病: 0/1 |
| `pao2` | float(53) | NULL | APACHE日最差ABG数据集的PaO2值 |
| `fio2` | float(53) | NULL | APACHE日最差ABG数据集的FiO2值 |
| `ejectFx` | float(53) | NULL | 射血分数 |
| `creatinine` | float(53) | NULL | APACHE日最差肌酐值 |
| `dischargelocation` | int | NULL | 出院去向编号 |
| `visitNumber` | int | NULL | ICU入院次数 |
| `amilocation` | int | NULL | AMI位置(1-7) |
| `day1meds` | int | NULL | 第1天是否因药物无法评分GCS |
| `day1verbal` | int | NULL | 第1天最差GCS语言评分 |
| `day1motor` | int | NULL | 第1天最差GCS运动评分 |
| `day1eyes` | int | NULL | 第1天最差GCS眼部评分 |
| `day1pao2` | float(53) | NULL | 第1天最差ABG的PaO2值 |
| `day1fio2` | float(53) | NULL | 第1天最差ABG的FiO2值 |

---

## 4. 实验室检查表

### 4.1 lab 表

**作用**: 已映射到标准测量集的实验室检查。未映射的测量记录在 customLab 表中。

**关联关系**: 通过 `patientUnitStayID` 与 patient 表关联。

**重要注意事项**:
- 某些罕见的实验室测量可能未接入系统
- 缺少罕见实验室测量不表示未进行检查
- 缺少血小板计数表示未获得该值

| 字段名 | 数据类型 | 空值选项 | 说明 |
|--------|----------|----------|------|
| `patientUnitStayID` | int | NOT NULL | 患者表的外键 |
| `labID` | int | IDENTITY | 实验室数据的代理主键 |
| `labResultOffset` | int | NOT NULL | 从ICU入院到抽取实验室值的分钟数 |
| `labTypeID` | tinyint | NOT NULL | 实验室类型(1-7: 化学、药物浓度等) |
| `labName` | varchar(255) | NULL | 实验室检查名称，如 CPK, troponin - I, RBC |
| `labResult` | decimal(11,4) | NULL | 实验室检查数值 |
| `labResultText` | varchar(255) | NULL | 实验室检查文本值 |
| `labMeasureNameSystem` | varchar(255) | NULL | 实验室测量单位，如 mm Hg, mmol/L |
| `labMeasureNameInterface` | varchar(255) | NULL | 接口实验室测量单位 |
| `labResultRevisedOffset` | int | NOT NULL | 从ICU入院到录入修订实验室值的分钟数 |

### 4.2 customLab 表

**作用**: 标准实验室检查包含在 lab 表中。未在标准接口中配置的实验室测量（例如未映射的检测）包含在 customLab 表中。

**关联关系**: 通过 `patientUnitStayID` 与 patient 表关联。

| 字段名 | 数据类型 | 空值选项 | 说明 |
|--------|----------|----------|------|
| `customLabID` | bigint | NOT NULL | 自定义实验室的代理主键 |
| `patientUnitStayID` | bigint | NOT NULL | 患者表的外键 |
| `labOtherOffset` | bigint | NOT NULL | 从ICU入院到实验室值的分钟数 |
| `labOtherTypeID` | bigint | NOT NULL | 实验室类型ID |
| `labOtherName` | varchar(64) | | 实验室检查名称 |
| `labOtherResult` | varchar(64) | | 实验室检查结果 |
| `labOtherValueText` | varchar(128) | | 实验室检查文本值 |

### 4.3 microLab 表

**作用**: 微生物学检查数据。

**关联关系**: 通过 `patientUnitStayID` 与 patient 表关联。

**重要注意事项**:
- 由于微生物学接口的有限可用性，该数据集填充不完整

| 字段名 | 数据类型 | 空值选项 | 说明 |
|--------|----------|----------|------|
| `patientUnitStayID` | int | NOT NULL | 患者表的外键 |
| `microLabID` | int | IDENTITY | 微生物实验室的代理主键 |
| `cultureTakenOffset` | int | NOT NULL | 从ICU入院到采集培养的分钟数 |
| `cultureSite` | varchar(255) | NOT NULL | 培养采集部位，如 Wound, Sputum, Nasopharynx等 |
| `organism` | varchar(255) | NOT NULL | 发现的微生物，如 Staphylococcus aureus, no growth等 |
| `antibiotic` | varchar(255) | NULL | 使用的抗生素，如 ceftazidime, aztreonam等 |
| `sensitivityLevel` | varchar(255) | NULL | 抗生素敏感性: Intermediate, Resistant, Sensitive |

---

## 5. 生命体征监测表

### 5.1 vitalPeriodic 表

**作用**: "周期性"数据指从床旁生命体征监护仪持续接入eCareManager的数据。

**关联关系**: 通过 `patientUnitStayID` 与 patient 表关联。

**重要注意事项**:
- 数据代表床旁生命体征监护仪的5分钟中位值，是未验证数据
- SaO2列包含通过生命体征监护仪捕获的氧气测量值，应视为SpO2值

| 字段名 | 数据类型 | 空值选项 | 说明 |
|--------|----------|----------|------|
| `patientUnitStayID` | int | NOT NULL | 患者表的外键 |
| `vitalPeriodicID` | int | IDENTITY | 周期性值的代理主键 |
| `observationOffset` | int | NOT NULL | 从ICU入院到录入周期性值的分钟数 |
| `temperature` | decimal(11,4) | NULL | 患者体温值（摄氏度） |
| `saO2` | int | NULL | 患者SpO2值 |
| `heartRate` | int | NULL | 患者心率值 |
| `respiration` | int | NULL | 患者呼吸频率值 |
| `cvp` | int | NULL | 患者中心静脉压值 |
| `etCo2` | int | NULL | 患者呼气末CO2值 |
| `systemicSystolic` | int | NULL | 患者收缩压值 |
| `systemicDiastolic` | int | NULL | 患者舒张压值 |
| `systemicMean` | int | NULL | 患者平均动脉压值 |
| `paSystolic` | int | NULL | 患者肺动脉收缩压 |
| `paDiastolic` | int | NULL | 患者肺动脉舒张压值 |
| `paMean` | int | NULL | 患者肺动脉平均压值 |
| `st1` | real | NULL | 患者ST1值 |
| `st2` | real | NULL | 患者ST2值 |
| `st3` | real | NULL | 患者ST3值 |
| `ICP` | int | NULL | 患者颅内压值 |

### 5.2 vitalAperiodic 表

**作用**: 提供以不规则间隔接入eCareManager的有创生命体征数据。

**关联关系**: 通过 `patientUnitStayID` 与 patient 表关联。

**重要注意事项**:
- 非周期性生命体征包括心输出量、心脏指数、肺动脉楔压、SVR/SVRI、PVR/PVRI、无创血压

| 字段名 | 数据类型 | 空值选项 | 说明 |
|--------|----------|----------|------|
| `patientUnitStayID` | int | NOT NULL | 患者表的外键 |
| `vitalAperiodicID` | int | IDENTITY | 非周期性值的代理主键 |
| `observationOffset` | int | NOT NULL | 从ICU入院到录入非周期性值的分钟数 |
| `nonInvasiveSystolic` | real | NULL | 患者无创收缩压值 |
| `nonInvasiveDiastolic` | real | NULL | 患者无创舒张压值 |
| `nonInvasiveMean` | real | NULL | 患者无创平均压值 |
| `paop` | real | NULL | 患者肺动脉楔压值 |
| `cardiacOutput` | real | NULL | 患者心输出量值 |
| `cardiacInput` | real | NULL | 患者心脏输入值 |
| `svr` | real | NULL | 患者体循环血管阻力值 |
| `svri` | real | NULL | 患者体循环血管阻力指数值 |
| `pvr` | real | NULL | 患者肺血管阻力值 |
| `pvri` | real | NULL | 患者肺血管阻力指数值 |

---

## 6. 药物管理表

### 6.1 medication 表

**作用**: 反映患者的活跃药物医嘱。这些是医嘱但不一定反映给患者的实际用药。

**关联关系**: 通过 `patientUnitStayID` 与 patient 表关联。

**重要注意事项**:
- 大多数医院都有HL7药物接口系统，自动同步药房系统验证的医嘱
- 持续输注药物的滴定可在 infusionDrug 表中获得

| 字段名 | 数据类型 | 空值选项 | 说明 |
|--------|----------|----------|------|
| `patientUnitStayID` | int | NOT NULL | 患者表的外键 |
| `medicationID` | int | IDENTITY | 药物的代理主键 |
| `drugOrderOffset` | int | NOT NULL | 从ICU入院到药物医嘱的分钟数 |
| `drugStartOffset` | int | NOT NULL | 从ICU入院到药物开始的分钟数 |
| `drugIVAdmixture` | varchar(3) | NOT NULL | 是否为静脉混合液: Yes, No |
| `drugOrderCancelled` | varchar(3) | NOT NULL | 药物医嘱是否取消: Yes, No |
| `drugName` | varchar(255) | NOT NULL | 选定药物名称，如 SODIUM CHLORIDE 0.9% |
| `drugHiclSeqno` | int | NULL | 药物的HICL编号 |
| `dosage` | varchar(400) | NOT NULL | 药物剂量，如 500 ml, 1 mcg/kg/min |
| `routeAdmin` | varchar(100) | NOT NULL | 给药途径: IV, PO等 |
| `frequency` | varchar(255) | NOT NULL | 给药频率，如 Every 6 hour(s) |
| `loadingDose` | varchar(100) | NOT NULL | 负荷剂量 |
| `PRN` | varchar(25) | NOT NULL | 是否为PRN用药: Yes, No, BLANK |
| `drugStopOffset` | int | NULL | 从ICU入院到药物停止的分钟数 |
| `GTC` | int | NULL | 与药物相关的NDDF GTC代码 |

### 6.2 infusionDrug 表

**作用**: 药物输注详情。从护理流程表录入（手动或从医院电子健康记录系统接口导入）。

**关联关系**: 通过 `patientUnitStayID` 与 patient 表关联。

**重要注意事项**:
- 直接录入eCareManager的输注药物必须包含药物浓度（通过 drugAmount 和 volumeOfFluid 录入）
- 许多EHR只会传出输注速率(mL/hr)，可能难以获得实际药物速率
- 药物浓度通常以mg和ml为单位记录
- 输注速率通常以ml/hr记录
- 药物速率单位应与输注速率×浓度的计算结果匹配

| 字段名 | 数据类型 | 空值选项 | 说明 |
|--------|----------|----------|------|
| `patientUnitStayID` | int | NOT NULL | 患者表的外键 |
| `infusionDrugID` | int | IDENTITY | 输注药物的代理主键 |
| `infusionOffset` | int | NOT NULL | 从ICU入院到录入输注药物的分钟数 |
| `drugName` | varchar(255) | NOT NULL | 输注药物名称，如 Heparin (units/hr), Propofol (mcg/kg/min)等 |
| `drugRate` | varchar(255) | NULL | 药物速率，如 1300, 0.7, 0.49等 |
| `infusionRate` | varchar(255) | NULL | 输注速率，如 13, 1.25, 25000等 |
| `drugAmount` | varchar(255) | NULL | 药物量，如 250, 100, 50等 |
| `volumeOfFluid` | varchar(255) | NULL | 输注液体量，如 250, 100, 50等 |
| `patientWeight` | varchar(255) | NULL | 输注期间记录的患者体重（千克） |

---

## 7. 诊断和治疗表

### 7.1 diagnosis 表

**作用**: 记录在活跃诊断表中的患者诊断。序列确实表示相对严重程度。

**关联关系**: 通过 `patientUnitStayID` 与 patient 表关联。

**重要注意事项**:
- 包含ICU住院期间临床工作人员记录的诊断
- 可能与专业计费或医院报销用途的诊断不一致
- 不包括ICU住院前后记录的诊断

| 字段名 | 数据类型 | 空值选项 | 说明 |
|--------|----------|----------|------|
| `patientUnitStayID` | int | NOT NULL | 患者表的全局唯一标识符 |
| `activeUponDischarge` | varchar(10) | NULL | 出院时诊断是否仍活跃: True, False |
| `diagnosisID` | int | IDENTITY | 诊断的代理主键 |
| `diagnosisOffset` | int | NOT NULL | 从ICU入院到录入诊断的分钟数 |
| `diagnosisString` | varchar(200) | NOT NULL | 诊断完整路径字符串 |
| `ICD9Code` | varchar(100) | NOT NULL | 诊断的ICD-9代码 |
| `diagnosisPriority` | varchar(10) | NOT NULL | 诊断优先级: Primary, Major, Other |

### 7.2 treatment 表

**作用**: 允许用户以结构化格式记录患者的特定活跃治疗。

**关联关系**: 通过 `patientUnitStayID` 与 patient 表关联。

**重要注意事项**:
- 只能直接在eCareManager中以结构化文本录入
- 此表中缺少某项治疗记录不应作为未实施该治疗的证据
- 数据包括治疗的日期/时间、出院时是否活跃、治疗路径等

| 字段名 | 数据类型 | 空值选项 | 说明 |
|--------|----------|----------|------|
| `patientUnitStayID` | int | NOT NULL | 患者表的外键 |
| `treatmentID` | int | IDENTITY | 治疗的代理主键 |
| `treatmentOffset` | int | NOT NULL | 从ICU入院到录入治疗的分钟数 |
| `treatmentString` | varchar(200) | NOT NULL | 治疗路径，如 neurologic \| ICH/ cerebral infarct \| thrombolytics |
| `activeUponDischarge` | varchar(10) | NOT NULL | 出院时治疗是否仍活跃: True, False |

---

## 8. 护理计划表

### 8.1 carePlanCareProvider 表

**作用**: 记录管理或会诊医生的详情，包括专科和干预类别。

**关联关系**: 通过 `patientUnitStayID` 与 patient 表关联。

**详细描述**:
- 管理医生(Managing Physician)指对患者护理负总责的医生
- 干预类别表示eICU临床医生对患者的监督和干预授权级别
- Category I: 仅紧急交互; Category II: 紧急和最佳实践干预; Category III/IV: 完全交互

| 字段名 | 数据类型 | 空值选项 | 说明 |
|--------|----------|----------|------|
| `cplCareProviderID` | int | IDENTITY | 护理计划提供者的代理主键 |
| `patientUnitStayID` | int | NOT NULL | 患者表的外键 |
| `careProviderSaveOffset` | int | NOT NULL | 从ICU入院到录入护理提供者的分钟数 |
| `providerType` | varchar(255) | NULL | 提供者类型: Admitting, Consultant, Referring, Primary |
| `specialty` | varchar(255) | NULL | 提供者专科，如 cardiology, obstetrics/gynecology等 |
| `interventionCategory` | varchar(255) | NULL | eICU干预类别: I, II, III, IV, Unknown, NULL |
| `managingPhysician` | varchar(50) | NULL | 是否为管理医生: Managing, Consulting |
| `activeUponDischarge` | varchar(10) | NOT NULL | 出院时是否仍活跃: True, False |

### 8.2 carePlanEOL 表

**作用**: 记录与临终关怀和讨论相关的文档。

**关联关系**: 通过 `patientUnitStayID` 与 patient 表关联。

**重要注意事项**:
- 护理计划中的临终讨论部分允许记录进行讨论的护理提供者、讨论的日期/时间以及描述讨论的自由文本评论

| 字段名 | 数据类型 | 空值选项 | 说明 |
|--------|----------|----------|------|
| `patientUnitStayID` | int | NOT NULL | 患者表的外键 |
| `cplEolSaveOffset` | int | NOT NULL | 从ICU入院到录入EOL讨论的分钟数 |
| `cplEolDiscussionTime` | varchar(20) | NULL | EOL讨论发生的时间段: midnight, morning, midday, noon, evening, night |
| `cplEolDiscussionOffset` | int | NULL | 从ICU入院到EOL讨论发生的分钟数 |
| `activeUponDischarge` | varchar(10) | NULL | 出院时EOL讨论是否仍活跃: True, False |

### 8.3 carePlanGeneral 表

**作用**: 与护理计划相关的文档，在患者住院期间持续更新。

**关联关系**: 通过 `patientUnitStayID` 与 patient 表关联。

**重要注意事项**:
- 护理计划主要用作专业间沟通工具
- 可记录护理提供者类型和专科、代码状态、预后、家属/医疗代理人、临终讨论以及各种治疗（镇静镇痛、气道和通气状态、应激性溃疡和深静脉血栓预防）
- 主要由结构化选择列表项组成
- 确定患者是否接受特定治疗时，通常先使用数据库中的其他字段，缺失时才使用护理计划中的变量

**护理计划包含的患者信息**: 入院日期、严重程度、入院诊断、入院身高/体重、代码状态（全面治疗/不复苏/不增强治疗）、护理限制、患者-家属信息等。

| 字段名 | 数据类型 | 空值选项 | 说明 |
|--------|----------|----------|------|
| `patientUnitStayID` | int | NOT NULL | 患者表的外键 |
| `activeUponDischarge` | varchar(10) | NOT NULL | 出院时是否仍活跃: True, False |
| `cplGeneralID` | int | IDENTITY | 护理计划通用项的代理主键 |
| `cplItemOffset` | int | NOT NULL | 从ICU入院到录入护理计划项的分钟数 |
| `cplGroup` | varchar(255) | NOT NULL | 护理计划选择列表组类型，如 Activity, Daily Goals, Safety/Restraints, Acuity等 |
| `cplItemValue` | varchar(1024) | NULL | 选择/录入的值，如 Very low mortality risk, Non-invasive ventilation等 |

### 8.4 carePlanGoal 表

**作用**: 主要由医院工作人员在eCareManager作为床旁主要文档工具时完成。患者护理目标部分用于记录患者的治疗目标并按需更新。

**关联关系**: 通过 `patientUnitStayID` 与 patient 表关联。

**重要注意事项**:
- 如果某医院存在 carePlanGoal 数据，则该医院可能广泛使用此功能作为床旁提供者之间的目标设定沟通工具
- 此部分不常被填写

| 字段名 | 数据类型 | 空值选项 | 说明 |
|--------|----------|----------|------|
| `cplGoalID` | int | IDENTITY | 护理计划目标的代理主键 |
| `patientUnitStayID` | int | NOT NULL | 患者表的外键 |
| `cplGoalOffset` | int | NOT NULL | 从ICU入院到录入目标的分钟数 |
| `cplGoalCategory` | varchar(255) | NULL | 目标关联的类别，如 Nutrition/Skin, Pulmonary, Cardiovascular等 |
| `cplGoalValue` | varchar(1000) | NULL | 目标的字符串值，如 Vital signs within normal parameters, Orient patient to unit等 |
| `cplGoalStatus` | varchar(255) | NULL | 目标状态: Active, Resolved, Deferred |
| `activeUponDischarge` | varchar(10) | NULL | 出院时目标是否仍活跃: True, False |

### 8.5 carePlanInfectiousDisease 表

**作用**: 作为护理计划表单一部分记录的感染性疾病高级记录。

**关联关系**: 通过 `patientUnitStayID` 与 patient 表关联。

**重要注意事项**:
- 如果某医院存在感染性疾病数据，则该医院可能使用此功能在床旁提供者之间沟通感染过程的部位/来源和感染控制预防措施
- 此部分很少被填写

| 字段名 | 数据类型 | 空值选项 | 说明 |
|--------|----------|----------|------|
| `patientUnitStayID` | int | NOT NULL | 患者表的外键 |
| `activeUponDischarge` | varchar(10) | NOT NULL | 出院时感染性疾病是否仍活跃: True, False |
| `cplInfectID` | int | IDENTITY | 护理计划感染性疾病的代理主键 |
| `cplInfectDiseaseOffset` | int | NOT NULL | 从ICU入院到录入感染性疾病的分钟数 |
| `infectDiseaseSite` | varchar(255) | NULL | 感染部位，如 Intra-abdominal, Blood, Catheter related bloodstream等 |
| `infectDiseaseAssessment` | varchar(255) | NULL | 感染评估: Definite infection, Probable infection, Possible infection |
| `responseToTherapy` | varchar(255) | NULL | 治疗反应: Improving, No change, Worsening, Resolved, BLANK |
| `treatment` | varchar(255) | NULL | 治疗方式: Prophylactic, Empiric, Directed, BLANK |

---

## 9. 护理记录表

### 9.1 nurseAssessment 表

**作用**: 护理评估流程表提供评估和记录患者项目的功能，包括疼痛、心理社会状态、患者/家属教育、神经系统、心血管、呼吸、口腔/消化/泌尿、皮肤及其他护理评估数据。

**关联关系**: 通过 `patientUnitStayID` 与 patient 表关联。

| 字段名 | 数据类型 | 空值选项 | 说明 |
|--------|----------|----------|------|
| `nurseAssessID` | int | IDENTITY | 护理评估的代理主键 |
| `patientUnitStayID` | int | NOT NULL | 患者表的外键 |
| `nurseAssessOffset` | int | NOT NULL | 从ICU入院到护理评估的分钟数 |
| `nurseAssessEntryOffset` | int | NOT NULL | 从ICU入院到录入护理评估的分钟数 |
| `cellAttributePath` | varchar(255) | NOT NULL | 护理评估条目的完整路径字符串，各部分用 \| 分隔 |
| `cellLabel` | varchar(255) | NOT NULL | 选定护理评估条目的标签 |
| `cellAttribute` | varchar(255) | NOT NULL | 护理评估条目的属性 |
| `cellAttributeValue` | varchar(7500) | NULL | 护理评估属性的值 |

### 9.2 nurseCare 表

**作用**: 护理护理流程表提供护士记录患者护理信息的功能，涵盖以下类别：营养、活动、卫生/日常生活活动、呼吸、切口/伤口护理、管路护理、引流管/管道护理、安全、报警开启、隔离预防、设备、约束、其他护理数据。

**关联关系**: 通过 `patientUnitStayID` 与 patient 表关联。

| 字段名 | 数据类型 | 空值选项 | 说明 |
|--------|----------|----------|------|
| `patientUnitStayID` | int | NOT NULL | 患者表的外键 |
| `cellLabel` | varchar(255) | NOT NULL | 选定护理护理条目的标签 |
| `nurseCareID` | int | IDENTITY | 护理护理的代理主键 |
| `nurseCareOffset` | int | NOT NULL | 从ICU入院到护理护理的分钟数 |
| `nurseCareEntryOffset` | int | NOT NULL | 从ICU入院到录入护理护理的分钟数 |
| `cellAttributePath` | varchar(255) | NOT NULL | 护理护理条目的完整路径字符串，各部分用 \| 分隔 |
| `cellAttribute` | varchar(255) | NOT NULL | 护理护理条目的属性 |
| `cellAttributeValue` | varchar(7500) | NULL | 护理护理属性的值 |

### 9.3 nurseCharting 表

**作用**: 大型表，包含护士以半结构化形式录入的信息。三列 nursingChartCellTypeCat、nursingChartCellTypeValLabel 和 nursingChartCellTypeValName 提供了有组织的数据结构，但 nursingChartValue 为自由文本录入，因此相当非结构化。

**关联关系**: 通过 `patientUnitStayID` 与 patient 表关联。

**重要注意事项**:
- 护士记录数据可以直接录入系统，也可以代表从床旁EMR记录中接口导入的数据

| 字段名 | 数据类型 | 空值选项 | 说明 |
|--------|----------|----------|------|
| `patientUnitStayID` | int | NOT NULL | 患者表的外键 |
| `nursingChartID` | int | IDENTITY | 护士记录的代理主键 |
| `nursingChartOffset` | int | NOT NULL | 从ICU入院到护士记录的分钟数 |
| `nursingChartEntryOffset` | int | NOT NULL | 从ICU入院到录入护士记录的分钟数 |
| `nursingChartCellTypeCat` | varchar(255) | NOT NULL | 护士记录类别类型，如 Vital Signs, Scores, Other Vital Signs and Infusions等 |
| `nursingChartCellTypeValLabel` | varchar(255) | NOT NULL | 护士记录值标签，如 O2 Saturation, Glasgow coma score, Respiratory Rate等 |
| `nursingChartCellTypeValName` | varchar(255) | NOT NULL | 护士记录值名称，如 Value, GCS Eyes, Non-Invasive BP Systolic等 |
| `nursingChartValue` | varchar(255) | NULL | 手动或通过接口录入的文本，如 100, 4 units, 35%等 |

---

## 10. 呼吸治疗表

### 10.1 respiratoryCare 表

**作用**: 包含与呼吸护理相关的信息。患者数据包括历史排序的记录序列、气道类型/大小/位置、气囊压力以及各种呼吸机详情（包括呼吸机开始和结束日期/时间、压力限制等）。

**关联关系**: 通过 `patientUnitStayID` 与 patient 表关联。

| 字段名 | 数据类型 | 空值选项 | 说明 |
|--------|----------|----------|------|
| `patientUnitStayID` | int | NOT NULL | 患者表的外键 |
| `respCareID` | int | IDENTITY | 呼吸数据的代理主键 |
| `respCareStatusOffset` | int | NOT NULL | 从ICU入院到录入呼吸值的分钟数 |
| `currentHistorySeqNum` | int | NULL | 历史排序的记录序列号 |
| `airwayType` | varchar(30) | NULL | 气道类型，如 Laryngectomy, Tracheostomy, Oral ETT等 |
| `airwaySize` | varchar(10) | NULL | 气道大小，如 35F, 9.5等 |
| `airwayPosition` | varchar(32) | NULL | 气道位置，如 23 @ lip, 26 @ teeth等 |
| `cuffPressure` | decimal(5,1) | NULL | 气囊压力 |
| `ventStartOffset` | int | NULL | 从ICU入院到呼吸机开始的分钟数 |
| `ventEndOffset` | int | NULL | 从ICU入院到呼吸机结束的分钟数 |
| `priorVentStartYear` | smallint | NULL | 前次呼吸机开始年份 |
| `priorVentStartTime24` | time(0) | NULL | 前次呼吸机开始时间（24小时格式） |
| `priorVentStartTime` | varchar(20) | NULL | 前次呼吸机开始时间段 |
| `priorVentStartOffset` | int | NULL | 从ICU入院到前次呼吸机开始的分钟数 |
| `priorVentEndYear` | smallint | NULL | 前次呼吸机结束年份 |
| `priorVentEndTime24` | time(0) | NULL | 前次呼吸机结束时间（24小时格式） |
| `priorVentEndTime` | varchar(20) | NULL | 前次呼吸机结束时间段 |
| `priorVentEndOffset` | int | NULL | 从ICU入院到前次呼吸机结束的分钟数 |
| `apneaParams` | varchar(80) | NULL | 呼吸机窒息参数 |
| `lowExhMVLimit` | decimal(11,4) | NULL | 低呼气分钟通气量限制 |
| `hiExhMVLimit` | decimal(11,4) | NULL | 高呼气分钟通气量限制 |
| `lowExhTVLimit` | decimal(11,4) | NULL | 低呼气潮气量限制 |
| `hiPeakPresLimit` | decimal(11,4) | NULL | 高峰值压力限制 |
| `lowPeakPresLimit` | decimal(11,4) | NULL | 低峰值压力限制 |
| `hiRespRateLimit` | decimal(11,4) | NULL | 高呼吸频率限制 |
| `lowRespRateLimit` | decimal(11,4) | NULL | 低呼吸频率限制 |
| `sighPresLimit` | decimal(11,4) | NULL | 叹息压力限制 |
| `lowIronOxLimit` | decimal(11,4) | NULL | 低氧浓度限制 |
| `highIronOxLimit` | decimal(11,4) | NULL | 高氧浓度限制 |
| `meanAirwayPresLimit` | decimal(11,4) | NULL | 平均气道压力限制 |
| `PEEPLimit` | decimal(11,4) | NULL | PEEP限制 |
| `CPAPLimit` | decimal(11,4) | NULL | CPAP限制 |
| `setApneaInterval` | varchar(80) | NULL | 窒息间隔设置 |
| `setApneaTV` | varchar(80) | NULL | 窒息潮气量设置 |
| `setApneaIPPEEPHigh` | varchar(80) | NULL | 窒息IPPEEP高值设置 |
| `setApneaRR` | varchar(80) | NULL | 窒息呼吸频率设置 |
| `setApneaPeakFlow` | varchar(80) | NULL | 窒息峰值流量设置 |
| `setApneaInspTime` | varchar(80) | NULL | 窒息吸气时间设置 |
| `setApneaIE` | varchar(80) | NULL | 窒息吸呼比设置 |
| `setApneaFIO2` | varchar(80) | NULL | 窒息FiO2设置 |

### 10.2 respiratoryCharting 表

**作用**: 呼吸图表中提供的数据包括偏移量、图表类型（如呼吸流量设置、呼吸机数据）和呼吸值。

**关联关系**: 通过 `patientUnitStayID` 与 patient 表关联。

| 字段名 | 数据类型 | 空值选项 | 说明 |
|--------|----------|----------|------|
| `patientUnitStayID` | int | NOT NULL | 患者表的外键 |
| `respChartID` | int | IDENTITY | 呼吸值的代理主键 |
| `respChartOffset` | int | NOT NULL | 从ICU入院到呼吸值的分钟数 |
| `respChartEntryOffset` | int | NOT NULL | 从ICU入院到录入呼吸值的分钟数 |
| `respChartTypeCat` | varchar(255) | NOT NULL | 呼吸值类别类型，如 respFlowSettings, respFlowPtVentData等 |
| `respChartValueLabel` | varchar(255) | NOT NULL | 呼吸值行标签，如 Bag/Mask, HR, I:E Ratio等 |
| `respChartValue` | varchar(1000) | NULL | 手动或通过接口录入的文本，如 in room, 102, 1:2.0等 |

---

## 11. 出入量记录表

### 11.1 intakeOutput 表

**作用**: 记录患者的出入量。从护理流程表录入（手动或通过医院系统接口导入）。

**关联关系**: 通过 `patientUnitStayID` 与 patient 表关联。

**重要注意事项**:
- 缺少测量不表示没有出入量
- intakeTotal、outputTotal、dialysisTotal 和 netTotal 是截至当前偏移量的累计测量值，当前行的值存储在 cellValueNumeric 和 cellValueText 中
- 同一时间记录多个条目时，intakeTotal、outputTotal、dialysisTotal 和 netTotal 的值会重复
- outputTotal 不仅对应尿量，还包括引流、失血等
- cellValueNumeric 始终为正值，而 dialysisTotal 在液体移除时为负值，在通过透析机给予液体时为正值
- 计算每日液体平衡时，需先隔离唯一的每日净总量实例（select distinct patientunitstayid, intakeoutputoffset, nettotal），然后求和

| 字段名 | 数据类型 | 空值选项 | 说明 |
|--------|----------|----------|------|
| `patientUnitStayID` | int | NOT NULL | 患者表的外键 |
| `intakeOutputID` | int | IDENTITY | 出入量数据的代理主键 |
| `intakeOutputOffset` | int | NOT NULL | 从ICU入院到观察出入量值的分钟数 |
| `intakeTotal` | decimal(12,4) | NULL | 截至当前偏移量的总入量 |
| `outputTotal` | decimal(12,4) | NULL | 截至当前偏移量的总出量 |
| `dialysisTotal` | decimal(12,4) | NULL | 截至当前偏移量的总透析量（负值=液体移除） |
| `netTotal` | decimal(12,4) | NULL | 计算净值: intakeTotal - outputTotal + dialysisTotal |
| `intakeOutputEntryOffset` | int | NOT NULL | 从ICU入院到录入出入量值的分钟数 |
| `cellPath` | varchar(500) | NOT NULL | 出入量标签的根路径 |
| `cellLabel` | varchar(255) | NOT NULL | 出入量预定义行标签文本 |
| `cellValueNumeric` | decimal(12,4) | NOT NULL | 当前出入量行的数值 |
| `cellValueText` | varchar(255) | NOT NULL | 出入量行数值的文本转换 |

---

## 12. 体格检查表

### 12.1 physicalExam 表

**作用**: 体格检查部分允许用户记录体格检查结果。

**关联关系**: 通过 `patientUnitStayID` 与 patient 表关联。

**重要注意事项**:
- 数据直接录入eCareManager
- 体格检查选项包括：未执行、已执行-自由文本、已执行-结构化，但自由文本部分未包含在研究数据库中以最小化PHI风险
- 结构化选项允许大量选择列表选择和特定文本录入框
- 体征数据包括心率、血压、体温、呼吸频率和SpO2的24小时范围和当前值

| 字段名 | 数据类型 | 空值选项 | 说明 |
|--------|----------|----------|------|
| `physicalExamID` | int | IDENTITY | 体格检查项的代理主键 |
| `patientUnitStayID` | int | NOT NULL | 患者表的外键 |
| `physicalExamOffset` | int | NOT NULL | 从ICU入院到录入体格检查项的分钟数 |
| `physicalExamPath` | varchar(255) | NOT NULL | 体格检查项的根路径 |
| `physicalExamValue` | varchar(100) | NULL | 体格检查项的结构化选择列表值，如 O2 Sat% Highest, HR Current等 |
| `physicalExamText` | varchar(500) | NOT NULL | 体格检查项的字符串值，如 manual entry, 85, no wheezing等 |

---

## 13. 既往史表

### 13.1 pastHistory 表

**作用**: 提供与患者相关既往病史有关的信息。

**关联关系**: 通过 `patientUnitStayID` 与 patient 表关联。

**重要注意事项**:
- 提供详细既往史并不常见，但AIDS、肝硬化、肝功能衰竭、慢性肾衰竭、移植和既往癌症/免疫抑制等项目因其在严重程度评分中的重要性而更可靠
- 数据录入字段按以下器官系统组织：神经系统、心血管、肺部、消化系统、感染性疾病、血液学/肿瘤学、内分泌、风湿病

| 字段名 | 数据类型 | 空值选项 | 说明 |
|--------|----------|----------|------|
| `pastHistoryID` | int | IDENTITY | 既往史项的代理主键 |
| `patientUnitStayID` | int | NOT NULL | 患者表的外键 |
| `pastHistoryOffset` | int | NOT NULL | 从ICU入院到既往史项的分钟数 |
| `pastHistoryEnteredOffset` | int | NOT NULL | 从ICU入院到录入既往史项的分钟数 |
| `pastHistoryNoteType` | varchar(20) | NULL | 既往史项的记录类型，如 Admission, Initial Consultation/Other, Re-Admission等 |
| `pastHistoryPath` | varchar(255) | NOT NULL | 既往史项的根路径 |
| `pastHistoryValue` | varchar(100) | NULL | 既往史项的结构化选择列表值，如 Performed, COPD - no limitations等 |
| `pastHistoryValueText` | varchar(255) | NULL | 既往史项的选择列表文本值，如 COPD - Moderate, CHF, Medication dependent等 |

---

## 14. 临床记录表

### 14.1 note 表

**作用**: 系统中可以录入多种类型的记录。记录通常由主要负责患者ICU护理文档的医生或医生助理录入。

**关联关系**: 通过 `patientUnitStayID` 与 patient 表关联。

**重要注意事项**:
- 记录中录入的大部分数据以结构化格式存在并可在数据库中获取
- 以叙述性文本格式为主的记录或记录部分已被移除，目前不可用于研究，以最小化包含PHI的风险

**记录类型说明**:
- Admission Note（入院记录）: 反映患者初次到达ICU时的状况
- Readmission Note（再入院记录）: 反映同一住院期间后续到达ICU的状况
- Comprehensive Progress Note（综合进展记录）: 记录每日病程和患者护理结果
- Daily Progress Note（每日进展记录）: 提供简便的每日患者状态记录方式
- Brief Progress Note（简要进展记录）: 记录特定观察、重要事件和临床管理问题
- Initial Consultation/Other Note（初始会诊/其他记录）: 由非主管医生的医生和临床医生使用
- Follow-up Consultation/Other Note（随访会诊/其他记录）: 由会诊医生记录持续会诊活动
- Procedure Note（操作记录）: 记录和追踪对患者执行的操作

| 字段名 | 数据类型 | 空值选项 | 说明 |
|--------|----------|----------|------|
| `noteID` | int | IDENTITY | 记录项的代理主键 |
| `patientUnitStayID` | int | NOT NULL | 患者表的外键 |
| `noteOffset` | int | NOT NULL | 从ICU入院到记录项的分钟数（基于记录的服务日期） |
| `noteEnteredOffset` | int | NOT NULL | 从ICU入院到录入记录项的分钟数 |
| `noteType` | varchar(50) | NULL | 记录类型，如 Admission, Comprehensive Progress, Brief Progress等 |
| `notePath` | varchar(255) | NOT NULL | 记录项的根路径 |
| `noteValue` | varchar(150) | NULL | 记录项的选择列表值名称，如 HR Highest, Dx, Verified procedure等 |
| `noteText` | varchar(255) | NULL | 记录项的选择列表值文本，如 ABDOMINAL PAIN, nausea-with vomiting等 |

---

## 15. 数据质量和使用注意事项

### 15.1 数据完整性
- 某些字段可能存在缺失值，在分析时需要适当处理
- 缺少观察记录不一定表示缺少相应的临床情况
- 不同医院的数据采集完整度可能存在差异

### 15.2 时间偏移量
- 所有时间偏移量都基于ICU入院时间（unitAdmitOffset = 0）
- 负偏移量表示事件发生在ICU入院之前
- 正偏移量表示事件发生在ICU入院之后

### 15.3 数据验证
- vitalPeriodic 数据是未验证的床旁监护仪数据（5分钟中位值）
- 某些实验室值可能包含噪声，需要临床验证
- medication 表反映医嘱而非实际给药

### 15.4 临床相关性
- eICU-CRD数据来自多个医院的真实临床环境
- 数据反映了实际的临床实践和决策过程
- 适用于大规模临床研究和机器学习应用

---

## 16. 参考文献

- eICU-CRD官方文档: https://eicu-crd.mit.edu/
- PhysioNet: https://physionet.org/content/eicu-crd/
- APACHE评分系统: https://www.cerner.com/Solutions/Hospitals_and_Health_Systems/Critical_Care/APACHE_Outcomes/

---

**文档版本**: eICU-CRD v2.0
**数据表总数**: 31个
**最后更新**: 2026年2月8日
**数据时间范围**: 2014-2015年
**数据来源**: 多中心ICU数据库（eICU远程医疗项目）
