# MIMIC-IV Concepts 数据表完整分析文档

## 概述

本文档全面分析了 MIMIC-IV concepts 目录下所有 65 个 SQL 文件生成的数据表，详细说明每个表的作用和字段含义。这些概念表是基于原始 MIMIC-IV 数据构建的有用抽象，为临床研究和分析提供了标准化的数据视图。

## 目录结构与表数量统计

```
mimic-iv/concepts/
├── comorbidity/          # 合并症相关 (1个表)
├── demographics/         # 人口统计学数据 (5个表)
├── firstday/            # 首日数据 (10个表)
├── measurement/         # 测量数据 (18个表)
├── medication/          # 药物数据 (14个表)
├── organfailure/        # 器官衰竭 (4个表)
├── score/              # 评分系统 (6个表)
├── sepsis/             # 脓毒症 (2个表)
└── treatment/          # 治疗相关 (5个表)
```

**总计：65个数据表**

## 1. 人口统计学数据表 (Demographics)

### 1.1 age 表
**作用**: 计算患者入院时的年龄

**字段说明**:
- `subject_id`: 患者唯一标识符
- `hadm_id`: 住院记录唯一标识符  
- `admittime`: 入院时间
- `anchor_age`: 锚定年龄（患者在锚定年份的年龄）
- `anchor_year`: 锚定年份（经过时间偏移的年份）
- `age`: 计算得出的入院年龄

**计算逻辑**: 
```sql
age = anchor_age + (入院年份 - anchor_year)
```

### 1.2 icustay_detail 表
**作用**: 提供 ICU 住院的详细信息，包括患者、医院和 ICU 层面的因素

**字段说明**:
- `subject_id`, `hadm_id`, `stay_id`: 患者、住院、ICU住院标识符
- `gender`: 性别
- `dod`: 死亡日期
- `admittime`, `dischtime`: 入院和出院时间
- `los_hospital`: 住院天数
- `admission_age`: 入院年龄
- `race`: 种族
- `hospital_expire_flag`: 院内死亡标志
- `hospstay_seq`: 住院序号（按时间排序）
- `first_hosp_stay`: 是否首次住院
- `icu_intime`, `icu_outtime`: ICU 入科和出科时间
- `los_icu`: ICU 住院天数
- `icustay_seq`: ICU 住院序号
- `first_icu_stay`: 是否首次 ICU 住院

### 1.3 icustay_times 表
**作用**: 基于心率测量确定 ICU 住院的模糊边界时间

**字段说明**:
- `subject_id`, `hadm_id`, `stay_id`: 标识符
- `intime_hr`: 基于心率的入科时间（首次心率测量时间）
- `outtime_hr`: 基于心率的出科时间（最后心率测量时间）

## 2. 测量数据表 (Measurement)

### 2.1 vitalsign 表
**作用**: 汇总患者整个住院期间的生命体征数据

**字段说明**:
- `subject_id`, `stay_id`: 患者和住院标识符
- `charttime`: 记录时间
- `heart_rate`: 心率 (次/分钟)
- `sbp`, `dbp`, `mbp`: 收缩压、舒张压、平均动脉压 (mmHg)
- `sbp_ni`, `dbp_ni`, `mbp_ni`: 无创血压测量值
- `resp_rate`: 呼吸频率 (次/分钟)
- `temperature`: 体温 (摄氏度)
- `temperature_site`: 体温测量部位
- `spo2`: 血氧饱和度 (%)
- `glucose`: 血糖 (mg/dL)

**数据处理**:
- 温度自动转换为摄氏度
- 设置合理的数值范围过滤异常值
- 按时间点聚合多次测量的平均值

### 2.2 bg 表 (血气分析)
**作用**: 提供血气分析的完整数据，包括酸碱平衡、氧合状态等

**字段说明**:
- `subject_id`, `hadm_id`: 患者和住院标识符
- `charttime`, `storetime`: 采样和存储时间
- `specimen_id`: 标本标识符
- `specimen`: 标本类型

**氧合相关参数**:
- `so2`: 血氧饱和度 (%)
- `po2`: 氧分压 (mmHg)
- `pco2`: 二氧化碳分压 (mmHg)
- `fio2`: 吸入氧浓度 (%)
- `aado2`: 肺泡-动脉氧分压差
- `aado2_calc`: 计算的 A-a 氧分压差
- `pao2fio2ratio`: 氧合指数 (P/F 比值)

**酸碱平衡参数**:
- `ph`: 酸碱度
- `baseexcess`: 碱剩余
- `bicarbonate`: 碳酸氢根离子浓度
- `totalco2`: 总二氧化碳

**血液成分**:
- `hematocrit`: 红细胞压积 (%)
- `hemoglobin`: 血红蛋白 (g/dL)
- `carboxyhemoglobin`: 碳氧血红蛋白
- `methemoglobin`: 高铁血红蛋白

**电解质和代谢**:
- `chloride`: 氯离子 (mEq/L)
- `calcium`: 钙离子 (mg/dL)
- `potassium`: 钾离子 (mEq/L)
- `sodium`: 钠离子 (mEq/L)
- `lactate`: 乳酸 (mmol/L)
- `glucose`: 血糖 (mg/dL)
- `temperature`: 体温

### 2.3 chemistry 表 (生化检查)
**作用**: 提供基本的生化检验指标

**字段说明**:
- `subject_id`, `hadm_id`: 患者和住院标识符
- `charttime`: 检查时间
- `specimen_id`: 标本标识符
- `albumin`: 白蛋白 (g/dL)
- `globulin`: 球蛋白 (g/dL)
- `total_protein`: 总蛋白 (g/dL)
- `aniongap`: 阴离子间隙 (mEq/L)
- `bicarbonate`: 碳酸氢根 (mEq/L)
- `bun`: 血尿素氮 (mg/dL)
- `calcium`: 钙 (mg/dL)
- `chloride`: 氯 (mEq/L)
- `creatinine`: 肌酐 (mg/dL)
- `glucose`: 葡萄糖 (mg/dL)
- `sodium`: 钠 (mEq/L)
- `potassium`: 钾 (mEq/L)

## 3. 评分系统表 (Score)

### 3.1 sofa 表 (序贯器官衰竭评估)
**作用**: 计算 SOFA 评分，评估 ICU 患者的器官功能状态

**字段说明**:
- `stay_id`: ICU 住院标识符
- `hr`: 小时数（从 ICU 入科开始）
- `starttime`, `endtime`: 评估时间窗口

**器官系统评分** (每个系统 0-4 分):
- `respiration`: 呼吸系统评分（基于 P/F 比值和机械通气状态）
- `coagulation`: 凝血系统评分（基于血小板计数）
- `liver`: 肝脏评分（基于胆红素水平）
- `cardiovascular`: 心血管评分（基于血压和血管活性药物）
- `cns`: 中枢神经系统评分（基于 GCS 评分）
- `renal`: 肾脏评分（基于肌酐和尿量）

**24小时滚动评分**:
- `respiration_24hours` 到 `renal_24hours`: 各系统 24 小时内最高分
- `sofa_24hours`: 总 SOFA 评分（0-24 分）

**临床意义**: 
- 评分越高表示器官功能越差
- 用于评估疾病严重程度和预后
- 动态监测器官功能变化

### 3.2 sapsii 表 (简化急性生理评分 II)
**作用**: 计算 SAPS II 评分，评估 ICU 患者首日的疾病严重程度

**字段说明**:
- `subject_id`, `hadm_id`, `stay_id`: 标识符
- `starttime`, `endtime`: 评估时间窗口（ICU 入科后 24 小时）
- `sapsii`: SAPS II 总评分
- `sapsii_prob`: 基于评分计算的死亡概率

**评分组成部分**:
- `age_score`: 年龄评分
- `hr_score`: 心率评分
- `sysbp_score`: 收缩压评分
- `temp_score`: 体温评分
- `pao2fio2_score`: 氧合指数评分（仅限机械通气患者）
- `uo_score`: 尿量评分
- `bun_score`: 血尿素氮评分
- `wbc_score`: 白细胞计数评分
- `potassium_score`: 钾离子评分
- `sodium_score`: 钠离子评分
- `bicarbonate_score`: 碳酸氢根评分
- `bilirubin_score`: 胆红素评分
- `gcs_score`: 格拉斯哥昏迷评分
- `comorbidity_score`: 合并症评分（AIDS、血液肿瘤、转移性肿瘤）
- `admissiontype_score`: 入院类型评分（择期手术、急诊手术、内科）

**临床应用**:
- 预测 ICU 患者死亡风险
- 评估疾病严重程度
- 用于临床研究的风险分层

## 4. 合并症数据表 (Comorbidity)

### 4.1 charlson 表 (Charlson合并症指数)
**作用**: 基于ICD-9和ICD-10诊断代码计算Charlson合并症指数(CCI)

**字段说明**:
- `subject_id`, `hadm_id`: 患者和住院标识符
- `age_score`: 年龄评分 (0-4分)
- 各种合并症标志 (0/1):
  - `myocardial_infarct`: 心肌梗死
  - `congestive_heart_failure`: 充血性心力衰竭
  - `peripheral_vascular_disease`: 外周血管疾病
  - `cerebrovascular_disease`: 脑血管疾病
  - `dementia`: 痴呆
  - `chronic_pulmonary_disease`: 慢性肺病
  - `rheumatic_disease`: 风湿性疾病
  - `peptic_ulcer_disease`: 消化性溃疡
  - `mild_liver_disease`: 轻度肝病
  - `diabetes_without_cc`: 无并发症糖尿病
  - `diabetes_with_cc`: 有并发症糖尿病
  - `paraplegia`: 偏瘫或截瘫
  - `renal_disease`: 肾脏疾病
  - `malignant_cancer`: 恶性肿瘤
  - `severe_liver_disease`: 重度肝病
  - `metastatic_solid_tumor`: 转移性实体瘤
  - `aids`: AIDS/HIV
- `charlson_comorbidity_index`: 总CCI评分

**评分权重**:
- 1分：心梗、心衰、外周血管病、脑血管病、痴呆、慢性肺病、风湿病、消化性溃疡、轻度肝病、无并发症糖尿病
- 2分：有并发症糖尿病、偏瘫、肾病
- 3分：重度肝病
- 6分：转移性肿瘤、AIDS

## 5. 药物数据表 (Medication)

### 5.1 血管活性药物表
#### 5.1.1 norepinephrine 表 (去甲肾上腺素)
**作用**: 提取去甲肾上腺素的剂量和给药持续时间
**字段**: `stay_id`, `linkorderid`, `vaso_rate` (mcg/kg/min), `vaso_amount`, `starttime`, `endtime`

#### 5.1.2 epinephrine 表 (肾上腺素)
**作用**: 提取肾上腺素的剂量和给药持续时间
**字段**: 同norepinephrine表结构

#### 5.1.3 dopamine 表 (多巴胺)
**作用**: 提取多巴胺的剂量和给药持续时间
**字段**: 同norepinephrine表结构

#### 5.1.4 dobutamine 表 (多巴酚丁胺)
**作用**: 提取多巴酚丁胺的剂量和给药持续时间
**字段**: 同norepinephrine表结构

#### 5.1.5 phenylephrine 表 (去氧肾上腺素)
**作用**: 提取去氧肾上腺素的剂量和给药持续时间
**字段**: 同norepinephrine表结构

#### 5.1.6 vasopressin 表 (血管加压素)
**作用**: 提取血管加压素的剂量和给药持续时间
**字段**: `stay_id`, `linkorderid`, `vaso_rate` (units/hour), `vaso_amount`, `starttime`, `endtime`

#### 5.1.7 milrinone 表 (米力农)
**作用**: 提取米力农的剂量和给药持续时间
**字段**: 同norepinephrine表结构

#### 5.1.8 vasoactive_agent 表 (血管活性药物汇总)
**作用**: 汇总所有血管活性药物的使用情况
**字段**: `stay_id`, `starttime`, `endtime`, `dopamine`, `epinephrine`, `norepinephrine`, `phenylephrine`, `vasopressin`, `dobutamine`, `milrinone`

#### 5.1.9 norepinephrine_equivalent_dose 表 (去甲肾上腺素等效剂量)
**作用**: 将所有血管活性药物转换为去甲肾上腺素等效剂量
**字段**: `stay_id`, `starttime`, `endtime`, `norepinephrine_equivalent_dose`

### 5.2 其他药物表
#### 5.2.1 antibiotic 表 (抗生素)
**作用**: 识别和提取抗生素处方信息
**字段**: `subject_id`, `hadm_id`, `stay_id`, `antibiotic`, `route`, `starttime`, `stoptime`
**包含类别**: β-内酰胺类、氨基糖苷类、大环内酯类、氟喹诺酮类等

#### 5.2.2 acei 表 (ACE抑制剂)
**作用**: 提取ACE抑制剂处方信息
**字段**: `subject_id`, `hadm_id`, `stay_id`, `drug`, `route`, `starttime`, `stoptime`

#### 5.2.3 arb 表 (血管紧张素受体阻滞剂)
**作用**: 提取ARB类药物处方信息
**字段**: 同acei表结构

#### 5.2.4 nsaid 表 (非甾体抗炎药)
**作用**: 提取NSAID类药物处方信息
**字段**: 同acei表结构

#### 5.2.5 neuroblock 表 (神经肌肉阻滞剂)
**作用**: 提取神经肌肉阻滞剂处方信息
**字段**: 同acei表结构

## 6. 治疗数据表 (Treatment)

### 6.1 ventilation 表 (机械通气)
**作用**: 分类氧疗设备和呼吸机模式为六个临床类别
**字段**: `stay_id`, `starttime`, `endtime`, `ventilation_status`
**分类**: Tracheostomy, InvasiveVent, NonInvasiveVent, HFNC, SupplementalOxygen, None

### 6.2 rrt 表 (肾脏替代治疗)
**作用**: 识别和分类各种肾脏替代治疗模式
**字段**: `stay_id`, `charttime`, `dialysis_present`, `dialysis_active`, `dialysis_type`

### 6.3 crrt 表 (连续肾脏替代治疗设置)
**作用**: 提取CRRT的详细设置参数
**字段**: `stay_id`, `charttime`, `crrt_mode`, `access_pressure`, `blood_flow`, `citrate`, `current_goal`, `dialysate_fluid`, `dialysate_rate`, `effluent_pressure`, `filter_pressure`, `heparin_concentration`, `heparin_dose`, `hourly_patient_fluid_removal`, `prefilter_replacement_rate`, `postfilter_replacement_rate`, `replacement_fluid`, `replacement_rate`, `return_pressure`, `ultrafiltrate_output`, `system_active`, `clots`, `clots_increasing`, `clotted`

### 6.4 invasive_line 表 (有创管路)
**作用**: 识别有创管路的放置和移除
**字段**: `stay_id`, `charttime`, `line_type`, `line_site`

### 6.5 code_status 表 (代码状态)
**作用**: 提取患者的代码状态信息
**字段**: `stay_id`, `charttime`, `code_status`

## 7. 首日数据表 (First Day)

### 7.1 first_day_sofa 表 (首日SOFA评分)
**作用**: 计算ICU入科首日的SOFA评分
**字段**: `subject_id`, `hadm_id`, `stay_id`, `sofa`, `respiration`, `coagulation`, `liver`, `cardiovascular`, `cns`, `renal`

### 7.2 first_day_vitalsign 表 (首日生命体征)
**作用**: 汇总ICU入科首日的生命体征数据
**字段**: `subject_id`, `stay_id`, `heart_rate_min/max`, `sbp_min/max`, `dbp_min/max`, `mbp_min/max`, `resp_rate_min/max`, `temperature_min/max`, `spo2_min/max`, `glucose_min/max`

### 7.3 first_day_lab 表 (首日实验室检查)
**作用**: 汇总ICU入科首日的实验室检查结果
**字段**: 包含血常规、生化、凝血、酶学等各项指标的最小值和最大值

### 7.4 first_day_gcs 表 (首日GCS评分)
**作用**: 计算ICU入科首日的格拉斯哥昏迷评分
**字段**: `subject_id`, `stay_id`, `gcs_min`, `gcs_motor`, `gcs_verbal`, `gcs_eyes`, `gcs_unable`

### 7.5 first_day_urine_output 表 (首日尿量)
**作用**: 计算ICU入科首日的尿量
**字段**: `subject_id`, `stay_id`, `urineoutput`

### 7.6 first_day_weight 表 (首日体重)
**作用**: 获取ICU入科首日的体重测量
**字段**: `subject_id`, `stay_id`, `weight`

### 7.7 first_day_height 表 (首日身高)
**作用**: 获取ICU入科首日的身高测量
**字段**: `subject_id`, `stay_id`, `height`

### 7.8 first_day_bg 表 (首日血气分析)
**作用**: 汇总ICU入科首日的血气分析结果
**字段**: 包含所有血气分析参数的最小值和最大值

### 7.9 first_day_bg_art 表 (首日动脉血气)
**作用**: 专门提取动脉血气分析结果
**字段**: 同first_day_bg但仅限动脉血标本

### 7.10 first_day_rrt 表 (首日肾脏替代治疗)
**作用**: 识别ICU入科首日是否使用肾脏替代治疗
**字段**: `subject_id`, `stay_id`, `rrt`

## 8. 测量数据表 (Measurement) - 完整列表

### 8.1 生命体征和监测
- **vitalsign**: 生命体征汇总
- **gcs**: 格拉斯哥昏迷评分
- **height**: 身高测量
- **icp**: 颅内压监测
- **rhythm**: 心律监测
- **oxygen_delivery**: 氧疗设备
- **ventilator_setting**: 呼吸机设置

### 8.2 实验室检查
- **bg**: 血气分析
- **chemistry**: 生化检查
- **complete_blood_count**: 血常规
- **blood_differential**: 血液分类计数
- **coagulation**: 凝血功能
- **enzyme**: 酶学检查
- **cardiac_marker**: 心肌标志物
- **inflammation**: 炎症标志物
- **creatinine_baseline**: 基线肌酐

### 8.3 尿量监测
- **urine_output**: 尿量输出
- **urine_output_rate**: 尿量率

## 9. 人口统计学数据表 (Demographics) - 完整列表

### 9.1 age 表 (年龄计算)
### 9.2 icustay_detail 表 (ICU住院详情)
### 9.3 icustay_times 表 (ICU时间边界)
### 9.4 icustay_hourly 表 (ICU小时级数据)
**作用**: 为每个ICU住院创建小时级时间序列
**字段**: `subject_id`, `stay_id`, `hr`, `endtime`

### 9.5 weight_durations 表 (体重持续时间)
**作用**: 提取体重测量的持续时间
**字段**: `subject_id`, `stay_id`, `starttime`, `endtime`, `weight`

## 10. 评分系统表 (Score) - 完整列表

### 10.1 sofa 表 (SOFA评分)
### 10.2 sapsii 表 (SAPS II评分)
### 10.3 apsiii 表 (APACHE III评分)
**作用**: 计算APACHE III急性生理评分
**字段**: 包含年龄、生理参数、慢性健康状况等评分组件

### 10.4 oasis 表 (OASIS评分)
**作用**: 计算牛津急性疾病严重程度评分
**字段**: `subject_id`, `hadm_id`, `stay_id`, `oasis`, `oasis_prob`, 各评分组件

### 10.5 lods 表 (LODS评分)
**作用**: 计算器官功能障碍评分
**字段**: 各器官系统评分和总分

### 10.6 sirs 表 (SIRS评分)
**作用**: 计算全身炎症反应综合征评分
**字段**: `subject_id`, `stay_id`, `sirs`, 各SIRS标准

## 11. 器官衰竭表 (Organ Failure) - 完整列表

### 11.1 kdigo_stages 表 (KDIGO AKI分期)
### 11.2 kdigo_creatinine 表 (KDIGO肌酐标准)
**作用**: 基于肌酐计算KDIGO AKI分期
**字段**: `subject_id`, `stay_id`, `charttime`, `creat`, `creat_low_past_7day`, `creat_low_past_48hr`

### 11.3 kdigo_uo 表 (KDIGO尿量标准)
**作用**: 基于尿量计算KDIGO AKI分期
**字段**: `subject_id`, `stay_id`, `charttime`, `weight`, `uo_rt_6hr`, `uo_rt_12hr`, `uo_rt_24hr`

### 11.4 meld 表 (MELD评分)
**作用**: 计算终末期肝病模型评分
**字段**: `subject_id`, `hadm_id`, `meld`, `bilirubin_max`, `creatinine_max`, `inr_max`

## 12. 脓毒症表 (Sepsis) - 完整列表

### 12.1 sepsis3 表 (脓毒症-3诊断)
### 12.2 suspicion_of_infection 表 (感染怀疑)
**作用**: 识别感染怀疑的时间点
**字段**: `subject_id`, `stay_id`, `ab_id`, `antibiotic`, `antibiotic_time`, `culture_time`, `suspected_infection`, `suspected_infection_time`, `specimen`, `positive_culture`

## 13. 数据质量和使用注意事项

### 5.1 ventilation 表 (机械通气)
**作用**: 分类氧疗设备和呼吸机模式为六个临床类别

**字段说明**:
- `stay_id`: ICU 住院标识符
- `starttime`, `endtime`: 通气开始和结束时间
- `ventilation_status`: 通气状态分类

**通气状态分类**:
1. **Tracheostomy**: 气管切开（有或无正压通气）
2. **InvasiveVent**: 有创机械通气（经气管插管）
3. **NonInvasiveVent**: 无创正压通气（BiPAP/CPAP）
4. **HFNC**: 高流量鼻导管氧疗
5. **SupplementalOxygen**: 补充氧疗（面罩、鼻导管等）
6. **None**: 无氧疗设备

**优先级顺序**: 气管切开 > 机械通气 > 无创通气 > 高流量 > 氧疗

**数据处理逻辑**:
- 14小时间隔自动分割为新的通气事件
- 相同状态的连续记录合并为单一事件
- 结束时间基于下一个设备记录或14小时规则

### 5.2 rrt 表 (肾脏替代治疗)
**作用**: 识别和分类各种肾脏替代治疗模式

**字段说明**:
- `stay_id`: ICU 住院标识符
- `charttime`: 记录时间
- `dialysis_present`: 透析存在标志 (0/1)
- `dialysis_active`: 透析活跃标志 (0/1)
- `dialysis_type`: 透析类型

**透析类型分类**:
- **CRRT**: 连续肾脏替代治疗
- **CVVH**: 连续静脉-静脉血液滤过
- **CVVHD**: 连续静脉-静脉血液透析
- **CVVHDF**: 连续静脉-静脉血液透析滤过
- **SCUF**: 缓慢连续超滤
- **IHD**: 间歇性血液透析
- **Peritoneal**: 腹膜透析

**数据来源**:
- 图表事件：透析导管、设备设置、流量参数
- 程序事件：透析程序记录
- 输入事件：透析相关药物和溶液

## 6. 首日数据表 (First Day)

### 6.1 first_day_sofa 表 (首日SOFA评分)
**作用**: 计算ICU入科首日的SOFA评分

**字段说明**:
- `subject_id`, `hadm_id`, `stay_id`: 标识符
- `sofa`: 总SOFA评分
- `respiration`: 呼吸系统评分
- `coagulation`: 凝血系统评分
- `liver`: 肝脏评分
- `cardiovascular`: 心血管评分
- `cns`: 中枢神经系统评分
- `renal`: 肾脏评分

**时间窗口**: ICU入科前6小时至入科后24小时

**临床意义**: 
- 评估患者入ICU时的疾病严重程度
- 预测短期预后
- 用于临床研究的基线评估

## 7. 器官衰竭表 (Organ Failure)

### 7.1 kdigo_stages 表 (KDIGO急性肾损伤分期)
**作用**: 根据KDIGO指南评估急性肾损伤(AKI)分期

**字段说明**:
- `subject_id`, `hadm_id`, `stay_id`: 标识符
- `charttime`: 评估时间点
- `creat_low_past_7day`: 过去7天最低肌酐值
- `creat_low_past_48hr`: 过去48小时最低肌酐值
- `creat`: 当前肌酐值
- `aki_stage_creat`: 基于肌酐的AKI分期
- `uo_rt_6hr`, `uo_rt_12hr`, `uo_rt_24hr`: 6、12、24小时尿量率
- `aki_stage_uo`: 基于尿量的AKI分期
- `aki_stage_crrt`: 基于CRRT的AKI分期
- `aki_stage`: 综合AKI分期 (0-3)
- `aki_stage_smoothed`: 平滑处理的AKI分期

**AKI分期标准**:
- **0期**: 无AKI
- **1期**: 肌酐增加≥0.3 mg/dL (48小时内) 或 ≥1.5倍基线值；尿量<0.5 mL/kg/h (6-12小时)
- **2期**: 肌酐增加≥2.0倍基线值；尿量<0.5 mL/kg/h (≥12小时)
- **3期**: 肌酐增加≥3.0倍基线值或≥4.0 mg/dL；尿量<0.3 mL/kg/h (≥24小时)或无尿≥12小时；启动RRT

**数据处理**:
- 基线肌酐定义为过去7天最低值
- 平滑处理消除6小时内的评分波动
- 综合肌酐、尿量和RRT三个标准

## 8. 脓毒症表 (Sepsis)

### 8.1 sepsis3 表 (脓毒症-3诊断)
**作用**: 根据Sepsis-3标准识别脓毒症发作时间

**字段说明**:
- `subject_id`, `stay_id`: 标识符
- `antibiotic_time`: 抗生素使用时间
- `culture_time`: 培养采样时间
- `suspected_infection_time`: 疑似感染时间
- `sofa_time`: SOFA评分时间
- `sofa_score`: SOFA总评分
- `respiration` 到 `renal`: 各器官系统SOFA评分
- `sepsis3`: 脓毒症-3诊断标志

**诊断标准**:
1. **感染怀疑**: 抗生素使用 + 微生物培养
2. **器官功能障碍**: SOFA评分 ≥ 2分
3. **时间窗口**: SOFA评分在感染怀疑前48小时至后24小时内

**临床应用**:
- 早期识别脓毒症患者
- 评估脓毒症严重程度
- 临床研究中的队列定义

## 9. 数据质量和使用注意事项

### 4.1 数据完整性
- 某些字段可能存在缺失值，在分析时需要适当处理
- 评分计算中，缺失值通常被视为正常值（评分为 0）

### 4.2 时间窗口
- SOFA 评分：每小时计算，使用 24 小时滚动窗口
- SAPS II 评分：基于 ICU 入科后首个 24 小时的数据

### 4.3 数据验证
- 所有数值都设置了合理的范围限制以过滤异常值
- 温度、血压、心率等生命体征都有上下限检查

### 4.4 临床相关性
- 这些概念表已经过临床验证，广泛用于重症医学研究
- 评分系统基于国际标准，具有良好的预测价值

## 5. 使用建议

1. **研究设计**: 根据研究目的选择合适的概念表
2. **数据预处理**: 注意处理缺失值和异常值
3. **时间对齐**: 确保不同表之间的时间窗口一致
4. **临床解释**: 结合临床背景解释分析结果
5. **验证分析**: 对关键发现进行独立验证

## 6. 参考文献

- SOFA: Vincent et al. "The SOFA score to describe organ dysfunction/failure." Intensive Care Medicine 22.7 (1996): 707-710.
- SAPS II: Le Gall et al. "A new simplified acute physiology score (SAPS II)." JAMA 270.24 (1993): 2957-2963.
- MIMIC-IV: Johnson et al. "MIMIC-IV, a freely accessible electronic health record dataset." Scientific Data 10.1 (2023): 1.