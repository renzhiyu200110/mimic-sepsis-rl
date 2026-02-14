"""
医疗术语解释器

负责解释MIMIC-IV数据库中的医疗术语和概念。
"""

import logging
import re
from typing import Dict, List
from .interfaces import MedicalTermInterpreterInterface


class MedicalTermInterpreter(MedicalTermInterpreterInterface):
    """医疗术语解释器实现"""
    
    def __init__(self):
        """初始化医疗术语解释器"""
        self.logger = logging.getLogger(__name__)
        self._init_medical_dictionaries()
    
    def interpret_table_name(self, table_name: str) -> str:
        """
        解释表名的医疗含义
        
        Args:
            table_name: 表名
            
        Returns:
            str: 医疗含义解释
        """
        try:
            # 直接查找表名映射
            if table_name in self.table_meanings:
                return self.table_meanings[table_name]
            
            # 基于模式匹配的解释
            interpretation = self._interpret_by_pattern(table_name)
            if interpretation:
                return interpretation
            
            # 默认解释
            return f"MIMIC-IV derived表: {table_name}"
            
        except Exception as e:
            self.logger.error(f"解释表名失败: {e}")
            return f"表: {table_name}"
    
    def interpret_field_name(self, field_name: str) -> str:
        """
        解释字段名的医疗含义
        
        Args:
            field_name: 字段名
            
        Returns:
            str: 医疗含义解释
        """
        try:
            # 标准化字段名
            normalized_name = field_name.lower().strip()
            
            # 直接查找字段映射
            if normalized_name in self.field_meanings:
                return self.field_meanings[normalized_name]
            
            # 基于词根的解释
            interpretation = self._interpret_by_medical_roots(normalized_name)
            if interpretation:
                return interpretation
            
            # 基于常见模式的解释
            pattern_interpretation = self._interpret_field_by_pattern(normalized_name)
            if pattern_interpretation:
                return pattern_interpretation
            
            # 默认解释
            return f"字段: {field_name}"
            
        except Exception as e:
            self.logger.error(f"解释字段名失败: {e}")
            return f"字段: {field_name}"
    
    def get_medical_context(self, term: str) -> str:
        """
        获取医疗术语的上下文信息
        
        Args:
            term: 医疗术语
            
        Returns:
            str: 上下文信息
        """
        try:
            normalized_term = term.lower().strip()
            
            # 查找上下文信息
            if normalized_term in self.medical_contexts:
                return self.medical_contexts[normalized_term]
            
            # 查找缩写展开
            if normalized_term in self.abbreviations:
                full_term = self.abbreviations[normalized_term]
                context = f"{term} = {full_term}"
                if full_term.lower() in self.medical_contexts:
                    context += f"\n{self.medical_contexts[full_term.lower()]}"
                return context
            
            return f"医疗术语: {term}"
            
        except Exception as e:
            self.logger.error(f"获取医疗上下文失败: {e}")
            return f"术语: {term}"
    
    def _init_medical_dictionaries(self):
        """初始化医疗词典"""
        
        # 表名含义映射
        self.table_meanings = {
            'age': '患者年龄信息表 - 记录患者入ICU时的年龄',
            'bg': '血气分析表 - 动脉血气分析结果，包含酸碱平衡指标',
            'blood_differential': '血液分化计数表 - 白细胞分类计数结果',
            'cardiac_marker': '心脏标志物表 - 心肌损伤标志物检测结果',
            'chemistry': '生化检验表 - 血液生化指标检测结果',
            'coagulation': '凝血功能表 - 凝血功能检查结果',
            'complete_blood_count': '全血细胞计数表 - 血常规检查结果',
            'creatinine': '肌酐表 - 血清肌酐水平，肾功能评估指标',
            'enzyme': '酶学检查表 - 各种酶活性检测结果',
            'first_day_bg': '入院首日血气表 - ICU入院第一天的血气分析',
            'first_day_gcs': '入院首日GCS表 - ICU入院第一天的格拉斯哥昏迷评分',
            'first_day_height': '入院首日身高表 - ICU入院第一天记录的身高',
            'first_day_lab': '入院首日实验室表 - ICU入院第一天的实验室检查汇总',
            'first_day_rrt': '入院首日RRT表 - ICU入院第一天的肾脏替代治疗',
            'first_day_sofa': '入院首日SOFA表 - ICU入院第一天的SOFA评分',
            'first_day_urine_output': '入院首日尿量表 - ICU入院第一天的尿量输出',
            'first_day_vitalsign': '入院首日生命体征表 - ICU入院第一天的生命体征',
            'first_day_weight': '入院首日体重表 - ICU入院第一天记录的体重',
            'gcs': '格拉斯哥昏迷评分表 - 意识水平评估的时间序列数据',
            'height': '身高表 - 患者身高的时间序列记录',
            'icustay_detail': 'ICU住院详情表 - ICU住院的基本信息和时间',
            'icustay_hourly': 'ICU小时数据表 - ICU住院期间的小时级汇总数据',
            'inflammation': '炎症指标表 - 炎症标志物检测结果',
            'kdigo_creatinine': 'KDIGO肌酐表 - 基于肌酐的急性肾损伤分期',
            'kdigo_stages': 'KDIGO分期表 - 急性肾损伤的KDIGO分期结果',
            'kdigo_uo': 'KDIGO尿量表 - 基于尿量的急性肾损伤分期',
            'norepinephrine': '去甲肾上腺素表 - 去甲肾上腺素使用记录',
            'rrt': '肾脏替代治疗表 - 透析和其他肾脏替代治疗记录',
            'sepsis3': 'Sepsis-3表 - 基于Sepsis-3标准的脓毒症识别',
            'sofa': 'SOFA评分表 - 序贯器官衰竭评估评分的时间序列',
            'urine_output': '尿量输出表 - 尿量测量的详细时间序列记录',
            'urine_output_rate': '尿量速率表 - 尿量输出速率的计算结果',
            'ventilation': '机械通气表 - 机械通气参数和设置记录',
            'vitalsign': '生命体征表 - 生命体征监测的时间序列数据',
            'weight_durations': '体重持续表 - 体重测量的持续时间和变化记录'
        }
        
        # 字段名含义映射
        self.field_meanings = {
            # 基本标识符
            'subject_id': '患者唯一标识符 - 用于标识每个患者的唯一ID',
            'hadm_id': '住院记录ID - 患者住院记录的唯一标识符',
            'stay_id': 'ICU住院ID - 患者ICU住院的唯一标识符',
            'icustay_id': 'ICU住院ID - 患者ICU住院的唯一标识符（旧版本）',
            
            # 时间字段
            'charttime': '记录时间 - 数据记录或测量的时间点',
            'starttime': '开始时间 - 事件或测量开始的时间',
            'endtime': '结束时间 - 事件或测量结束的时间',
            'intime': '入院时间 - 患者进入ICU的时间',
            'outtime': '出院时间 - 患者离开ICU的时间',
            
            # 生命体征
            'heart_rate': '心率 - 每分钟心跳次数（次/分）',
            'sbp': '收缩压 - 心脏收缩时的血压（mmHg）',
            'dbp': '舒张压 - 心脏舒张时的血压（mmHg）',
            'mbp': '平均动脉压 - 一个心动周期内的平均血压（mmHg）',
            'resp_rate': '呼吸频率 - 每分钟呼吸次数（次/分）',
            'temperature': '体温 - 患者体温（°C或°F）',
            'spo2': '血氧饱和度 - 血液中氧气饱和度百分比（%）',
            'glucose': '血糖 - 血液中葡萄糖浓度（mg/dL）',
            
            # 实验室检查
            'albumin': '白蛋白 - 血清白蛋白浓度，反映营养状态和肝功能（g/dL）',
            'globulin': '球蛋白 - 血清球蛋白浓度（g/dL）',
            'total_protein': '总蛋白 - 血清总蛋白浓度（g/dL）',
            'aniongap': '阴离子间隙 - 用于评估酸碱平衡的指标（mEq/L）',
            'bicarbonate': '碳酸氢根 - 血液中碳酸氢根离子浓度（mEq/L）',
            'bun': '尿素氮 - 血尿素氮，反映肾功能（mg/dL）',
            'calcium': '钙 - 血清钙离子浓度（mg/dL）',
            'chloride': '氯 - 血清氯离子浓度（mEq/L）',
            'creatinine': '肌酐 - 血清肌酐，评估肾功能的重要指标（mg/dL）',
            'sodium': '钠 - 血清钠离子浓度（mEq/L）',
            'potassium': '钾 - 血清钾离子浓度（mEq/L）',
            
            # 血气分析
            'ph': 'pH值 - 血液酸碱度',
            'pco2': '二氧化碳分压 - 血液中二氧化碳分压（mmHg）',
            'po2': '氧分压 - 血液中氧分压（mmHg）',
            'baseexcess': '碱剩余 - 标准碱剩余（mEq/L）',
            'totalco2': '总二氧化碳 - 血液中总二氧化碳含量（mEq/L）',
            
            # 血常规
            'hematocrit': '红细胞压积 - 红细胞在血液中的体积百分比（%）',
            'hemoglobin': '血红蛋白 - 血红蛋白浓度（g/dL）',
            'mch': '平均红细胞血红蛋白量 - 每个红细胞的平均血红蛋白含量（pg）',
            'mchc': '平均红细胞血红蛋白浓度 - 红细胞中血红蛋白的平均浓度（g/dL）',
            'mcv': '平均红细胞体积 - 红细胞的平均体积（fL）',
            'platelet': '血小板 - 血小板计数（×10³/μL）',
            'rbc': '红细胞 - 红细胞计数（×10⁶/μL）',
            'rdw': '红细胞分布宽度 - 红细胞大小变异系数（%）',
            'wbc': '白细胞 - 白细胞计数（×10³/μL）',
            
            # SOFA评分
            'respiration': 'SOFA呼吸评分 - 呼吸系统功能评分（0-4分）',
            'coagulation': 'SOFA凝血评分 - 凝血系统功能评分（0-4分）',
            'liver': 'SOFA肝脏评分 - 肝脏功能评分（0-4分）',
            'cardiovascular': 'SOFA心血管评分 - 心血管系统功能评分（0-4分）',
            'cns': 'SOFA神经评分 - 中枢神经系统功能评分（0-4分）',
            'renal': 'SOFA肾脏评分 - 肾脏功能评分（0-4分）',
            'sofa_24hours': 'SOFA总分 - 24小时内的SOFA总评分（0-24分）',
            
            # GCS评分
            'gcs_eyes': 'GCS睁眼反应 - 格拉斯哥昏迷评分睁眼反应（1-4分）',
            'gcs_verbal': 'GCS语言反应 - 格拉斯哥昏迷评分语言反应（1-5分）',
            'gcs_motor': 'GCS运动反应 - 格拉斯哥昏迷评分运动反应（1-6分）',
            'gcs_total': 'GCS总分 - 格拉斯哥昏迷评分总分（3-15分）',
            
            # 其他常见字段
            'age': '年龄 - 患者年龄（岁）',
            'height': '身高 - 患者身高（cm）',
            'weight': '体重 - 患者体重（kg）',
            'gender': '性别 - 患者性别',
            'ethnicity': '种族 - 患者种族信息',
            'urineoutput': '尿量 - 尿液输出量（mL）',
            'dialysis_present': '透析状态 - 是否正在接受透析治疗',
            'dialysis_type': '透析类型 - 透析治疗的类型',
            'dialysis_active': '透析活跃 - 透析是否处于活跃状态'
        }
        
        # 医疗缩写词典
        self.abbreviations = {
            'gcs': 'Glasgow Coma Scale（格拉斯哥昏迷评分）',
            'sofa': 'Sequential Organ Failure Assessment（序贯器官衰竭评估）',
            'rrt': 'Renal Replacement Therapy（肾脏替代治疗）',
            'kdigo': 'Kidney Disease: Improving Global Outcomes（改善全球肾脏病预后组织）',
            'bg': 'Blood Gas（血气分析）',
            'cbc': 'Complete Blood Count（全血细胞计数）',
            'bun': 'Blood Urea Nitrogen（血尿素氮）',
            'sbp': 'Systolic Blood Pressure（收缩压）',
            'dbp': 'Diastolic Blood Pressure（舒张压）',
            'mbp': 'Mean Blood Pressure（平均血压）',
            'spo2': 'Oxygen Saturation（血氧饱和度）',
            'pco2': 'Partial Pressure of Carbon Dioxide（二氧化碳分压）',
            'po2': 'Partial Pressure of Oxygen（氧分压）',
            'cns': 'Central Nervous System（中枢神经系统）',
            'icu': 'Intensive Care Unit（重症监护病房）',
            'mch': 'Mean Corpuscular Hemoglobin（平均红细胞血红蛋白量）',
            'mchc': 'Mean Corpuscular Hemoglobin Concentration（平均红细胞血红蛋白浓度）',
            'mcv': 'Mean Corpuscular Volume（平均红细胞体积）',
            'rdw': 'Red Cell Distribution Width（红细胞分布宽度）',
            'rbc': 'Red Blood Cell（红细胞）',
            'wbc': 'White Blood Cell（白细胞）'
        }
        
        # 医疗上下文信息
        self.medical_contexts = {
            'sofa': 'SOFA评分是评估ICU患者器官功能的重要工具，包括呼吸、凝血、肝脏、心血管、神经和肾脏六个系统，每个系统0-4分，总分0-24分，分数越高表示器官功能越差。',
            'gcs': 'GCS是评估意识水平的标准工具，包括睁眼反应（1-4分）、语言反应（1-5分）和运动反应（1-6分），总分3-15分，分数越低表示意识水平越差。',
            'kdigo': 'KDIGO是急性肾损伤的国际标准分期系统，基于血清肌酐变化和尿量减少程度分为1-3期，用于早期识别和管理急性肾损伤。',
            'sepsis3': 'Sepsis-3是最新的脓毒症定义标准，基于SOFA评分变化≥2分来识别脓毒症，强调器官功能障碍在脓毒症诊断中的重要性。',
            'rrt': '肾脏替代治疗包括血液透析、腹膜透析、连续性肾脏替代治疗等，用于治疗急性或慢性肾功能衰竭患者。',
            'blood gas': '血气分析是评估患者酸碱平衡、氧合状态和通气功能的重要检查，包括pH、PCO2、PO2、碳酸氢根等指标。',
            'vitalsign': '生命体征包括心率、血压、呼吸频率、体温和血氧饱和度，是监测患者基本生理状态的重要指标。'
        }
    
    def _interpret_by_pattern(self, table_name: str) -> str:
        """基于模式匹配解释表名"""
        patterns = [
            (r'first_day_(.+)', lambda m: f'入院首日{m.group(1)}表 - ICU入院第一天的{m.group(1)}相关数据'),
            (r'(.+)_hourly', lambda m: f'{m.group(1)}小时数据表 - {m.group(1)}的小时级时间序列数据'),
            (r'(.+)_daily', lambda m: f'{m.group(1)}日数据表 - {m.group(1)}的日级汇总数据'),
            (r'(.+)_output', lambda m: f'{m.group(1)}输出表 - {m.group(1)}输出相关的测量数据'),
            (r'(.+)_rate', lambda m: f'{m.group(1)}速率表 - {m.group(1)}的速率计算结果')
        ]
        
        for pattern, formatter in patterns:
            match = re.match(pattern, table_name)
            if match:
                return formatter(match)
        
        return None
    
    def _interpret_by_medical_roots(self, field_name: str) -> str:
        """基于医学词根解释字段名"""
        medical_roots = {
            'cardio': '心脏相关',
            'neuro': '神经相关', 
            'renal': '肾脏相关',
            'hepat': '肝脏相关',
            'pulmon': '肺部相关',
            'gastro': '胃肠相关',
            'hemo': '血液相关',
            'leuko': '白细胞相关',
            'erythro': '红细胞相关',
            'thrombo': '血小板相关',
            'glyc': '血糖相关',
            'lipid': '脂质相关',
            'protein': '蛋白质相关',
            'enzyme': '酶相关',
            'electro': '电解质相关'
        }
        
        for root, meaning in medical_roots.items():
            if root in field_name:
                return f'{meaning}的指标'
        
        return None
    
    def _interpret_field_by_pattern(self, field_name: str) -> str:
        """基于模式解释字段名"""
        patterns = [
            (r'(.+)_time$', lambda m: f'{m.group(1)}时间 - {m.group(1)}相关的时间戳'),
            (r'(.+)_id$', lambda m: f'{m.group(1)}标识符 - {m.group(1)}的唯一标识'),
            (r'(.+)_flag$', lambda m: f'{m.group(1)}标志 - {m.group(1)}的状态标志'),
            (r'(.+)_rate$', lambda m: f'{m.group(1)}速率 - {m.group(1)}的速率值'),
            (r'(.+)_count$', lambda m: f'{m.group(1)}计数 - {m.group(1)}的计数值'),
            (r'(.+)_level$', lambda m: f'{m.group(1)}水平 - {m.group(1)}的浓度或水平'),
            (r'(.+)_score$', lambda m: f'{m.group(1)}评分 - {m.group(1)}的评分结果'),
            (r'(.+)_duration$', lambda m: f'{m.group(1)}持续时间 - {m.group(1)}的持续时长'),
            (r'(.+)_dose$', lambda m: f'{m.group(1)}剂量 - {m.group(1)}的给药剂量'),
            (r'is_(.+)$', lambda m: f'是否{m.group(1)} - {m.group(1)}状态的布尔值'),
            (r'has_(.+)$', lambda m: f'具有{m.group(1)} - 是否具有{m.group(1)}的布尔值')
        ]
        
        for pattern, formatter in patterns:
            match = re.match(pattern, field_name)
            if match:
                return formatter(match)
        
        return None