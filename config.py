# -*- coding: utf-8 -*-
"""
数据库配置文件

重要说明：
- 本配置文件用于生成 SQL 语句
- 不再通过 MCP 执行脚本调用数据库（太慢）
- 工作流程：Kiro 生成 SQL 语句 → 用户复制粘贴到 Navicat → 在 Navicat 中执行
- 这样可以充分利用 Navicat 的性能优势和本地数据库连接速度
"""

# SQL Server 连接配置
DATABASE_CONFIG = {
    'server': 'localhost',  # 修改为你的SQL Server地址
    'database': 'raw_MIMIC',  # MIMIC-IV数据库名称
    'username': None,  # 如果使用Windows认证，设置为None
    'password': None,  # 如果使用Windows认证，设置为None
    'driver': 'ODBC Driver 17 for SQL Server'
}

# 数据处理配置
DATA_PROCESSING_CONFIG = {
    'min_icu_los_hours': 6,  # 最小ICU住院时间（小时）
    'min_age': 18,  # 最小年龄
    'max_age': 120,  # 最大年龄
    'time_window_minutes': 120,  # 时间窗口（分钟）
    'missing_value_strategy': 'forward_fill',  # 缺失值填补策略
}

# 脓毒症患者配置
SEPSIS_CONFIG = {
    'enabled': True,  # 是否启用脓毒症患者筛选
    'source_table': 'Derived.sepsis_sepsis3',  # 脓毒症患者源表
    'key_column': 'stay_id',  # 用于关联的关键列
    
    # 脓毒症患者数据统计（基于分析结果）
    'statistics': {
        'total_sepsis_records': 33979,  # 脓毒症ICU住院记录总数
        'unique_sepsis_patients': 26048,  # 脓毒症患者总数
        'unique_sepsis_stays': 33979,  # 脓毒症ICU住院总数
        'unique_sepsis_admissions': 32188,  # 脓毒症住院总数
        'mortality_rate': 0.1565,  # 脓毒症患者死亡率（15.65%）
        'survived_count': 28662,  # 存活患者数
        'deceased_count': 5317,  # 死亡患者数
        'sepsis_icu_percentage': 0.464,  # 脓毒症患者占全部ICU患者的比例（46.4%）
    },
    
    # 脓毒症患者的关键特征
    'characteristics': {
        'avg_stays_per_patient': 1.3,  # 平均每个患者的ICU住院次数
        'avg_admissions_per_stay': 1.06,  # 平均每次ICU住院对应的住院次数
        'note': '一次住院(hadm_id)中可能有多次ICU入住(stay_id)',
    }
}

# 特征配置
FEATURE_CONFIG = {
    'vital_signs': [
        'heart_rate',
        'systolic_bp',
        'diastolic_bp',
        'mean_bp',
        'respiratory_rate',
        'temperature',
        'spo2'
    ],
    'lab_values': [
        'ph', 'pao2', 'paco2', 'fio2', 'pao2_fio2_ratio',
        'wbc', 'hemoglobin', 'platelet',
        'sodium', 'potassium', 'chloride', 'bicarbonate',
        'creatinine', 'bun', 'bilirubin', 'albumin', 'lactate'
    ],
    'clinical_scores': [
        'apache_score',
        'gcs_score',
        'sofa_score'
    ],
    'treatment_flags': [
        'is_ventilated',
        'is_on_rrt'
    ]
}

# ============================================================================
# 药物表配置 (Medication Tables)
# ============================================================================
MEDICATION_TABLES = {
    'norepinephrine': {
        'table_name': 'Derived.medication_norepinephrine',
        'dose_column': 'vaso_rate',
        'unit': 'mcg/kg/min',
        'coefficient': 1.0
    },
    'epinephrine': {
        'table_name': 'Derived.medication_epinephrine',
        'dose_column': 'vaso_rate',
        'unit': 'mcg/kg/min',
        'coefficient': 1.0
    },
    'phenylephrine': {
        'table_name': 'Derived.medication_phenylephrine',
        'dose_column': 'vaso_rate',
        'unit': 'mcg/kg/min',
        'coefficient': 1.0 / 10.0
    },
    'dopamine': {
        'table_name': 'Derived.medication_dopamine',
        'dose_column': 'vaso_rate',
        'unit': 'mcg/kg/min',
        'coefficient': 1.0 / 100.0
    },
    'vasopressin': {
        'table_name': 'Derived.medication_vasopressin',
        'dose_column': 'vaso_rate',
        'unit': 'units/hour',
        'coefficient': 2.5
    },
    'dobutamine': {
        'table_name': 'Derived.medication_dobutamine',
        'dose_column': 'vaso_rate',
        'unit': 'mcg/kg/min',
        'coefficient': 0.0  # 不计入NEE计算
    },
    'antibiotics': {
        'table_name': 'Derived.medication_antibiotics',
        'dose_column': 'dose',
        'unit': 'varies',
        'coefficient': 0.0  # 不计入NEE计算
    }
}

# 去甲肾上腺素等效剂量(NEE)计算公式
NEE_FORMULA = """
Norepinephrine_equivalent = Norepinephrine × 1.0
                          + Epinephrine × 1.0
                          + Phenylephrine × (1/10)
                          + Dopamine × (1/100)
                          + Vasopressin × 2.5
                          + Metaraminol × (1/8)  [不存在，设为0]
                          + Angiotensin_II × 10  [不存在，设为0]
"""

# 日志配置
LOGGING_CONFIG = {
    'log_file': 'mimic_patient_state_generation.log',
    'log_level': 'INFO',
    'log_format': '%(asctime)s - %(levelname)s - %(message)s'
}

# ============================================================================
# 执行说明
# ============================================================================
EXECUTION_GUIDE = """
========== MIMIC-IV 数据库操作执行指南 ==========

【工作流程】
1. Kiro 生成 SQL 语句（保存在 .sql 文件中）
2. 用户复制 SQL 语句
3. 用户在 Navicat 中粘贴并执行

【为什么不用 MCP 执行？】
- MCP 通过网络调用数据库，速度慢
- Navicat 直接连接本地数据库，性能更好
- 大数据量操作（如 JOIN 9 百万条记录）在 Navicat 中执行更稳定

【使用 Navicat 的优势】
- 实时查看执行进度
- 可以随时中断长时间运行的查询
- 支持查询结果导出
- 提供更详细的错误信息
- 可以手动调整查询参数

【SQL 文件位置】
- 脓毒症患者状态表：mimic_sepsis_patient_state_table.sql
- 通用患者状态表：mimic_patient_state_table_v*.sql

【执行步骤】
1. 打开 Navicat
2. 连接到 raw_MIMIC 数据库
3. 打开 SQL 编辑器（Ctrl+Shift+N）
4. 复制 .sql 文件中的内容
5. 粘贴到编辑器
6. 点击"运行"按钮执行
7. 查看执行结果和统计信息

【注意事项】
- 确保 Derived schema 中的表已经生成
- 某些查询可能需要几分钟才能完成
- 如果出现超时，可以在 Navicat 中调整查询超时时间
"""
