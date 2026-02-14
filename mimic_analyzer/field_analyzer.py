"""
字段分析器

负责分析数据库表的字段详细信息。
"""

import logging
from typing import List, Dict, Any
from .interfaces import FieldAnalyzerInterface
from .models import ColumnInfo, Constraint, Index
from .database_connection import DatabaseConnectionManager


class FieldAnalyzer(FieldAnalyzerInterface):
    """字段分析器实现"""
    
    def __init__(self, db_manager: DatabaseConnectionManager):
        """
        初始化字段分析器
        
        Args:
            db_manager: 数据库连接管理器
        """
        self.db_manager = db_manager
        self.logger = logging.getLogger(__name__)
    
    def get_table_columns(self, table_name: str, schema: str) -> List[ColumnInfo]:
        """
        获取表的所有字段信息
        
        Args:
            table_name: 表名
            schema: 数据库模式名
            
        Returns:
            List[ColumnInfo]: 字段信息列表
        """
        try:
            self.logger.info(f"分析表 {schema}.{table_name} 的字段")
            
            # 模拟字段信息，基于MIMIC-IV常见字段
            mock_columns = self._get_mock_columns(table_name)
            
            columns = []
            for col_data in mock_columns:
                column = ColumnInfo(
                    name=col_data['name'],
                    data_type=col_data['data_type'],
                    is_nullable=col_data['is_nullable'],
                    default_value=col_data.get('default_value'),
                    description=col_data.get('description', ''),
                    medical_meaning=col_data.get('medical_meaning', ''),
                    null_percentage=col_data.get('null_percentage', 0.0)
                )
                columns.append(column)
            
            self.logger.info(f"找到 {len(columns)} 个字段")
            return columns
            
        except Exception as e:
            self.logger.error(f"获取字段信息失败: {e}")
            return []
    
    def get_constraints(self, table_name: str, schema: str) -> List[Constraint]:
        """
        获取表的约束信息
        
        Args:
            table_name: 表名
            schema: 数据库模式名
            
        Returns:
            List[Constraint]: 约束信息列表
        """
        try:
            self.logger.info(f"分析表 {schema}.{table_name} 的约束")
            
            constraints = []
            
            # 添加主键约束
            if table_name in ['icustay_detail', 'age', 'height', 'weight_durations']:
                constraints.append(Constraint(
                    name=f"pk_{table_name}",
                    type="PRIMARY KEY",
                    columns=['subject_id', 'hadm_id', 'stay_id']
                ))
            elif 'first_day' in table_name:
                constraints.append(Constraint(
                    name=f"pk_{table_name}",
                    type="PRIMARY KEY", 
                    columns=['subject_id', 'stay_id']
                ))
            
            # 添加外键约束
            if table_name != 'icustay_detail':
                constraints.append(Constraint(
                    name=f"fk_{table_name}_icustay",
                    type="FOREIGN KEY",
                    columns=['subject_id', 'stay_id'],
                    referenced_table='icustay_detail',
                    referenced_columns=['subject_id', 'stay_id']
                ))
            
            self.logger.info(f"找到 {len(constraints)} 个约束")
            return constraints
            
        except Exception as e:
            self.logger.error(f"获取约束信息失败: {e}")
            return []
    
    def get_indexes(self, table_name: str, schema: str) -> List[Index]:
        """
        获取表的索引信息
        
        Args:
            table_name: 表名
            schema: 数据库模式名
            
        Returns:
            List[Index]: 索引信息列表
        """
        try:
            self.logger.info(f"分析表 {schema}.{table_name} 的索引")
            
            indexes = []
            
            # 主键索引
            if table_name in ['icustay_detail', 'age', 'height', 'weight_durations']:
                indexes.append(Index(
                    name=f"idx_{table_name}_pk",
                    columns=['subject_id', 'hadm_id', 'stay_id'],
                    is_unique=True,
                    is_primary=True
                ))
            elif 'first_day' in table_name:
                indexes.append(Index(
                    name=f"idx_{table_name}_pk",
                    columns=['subject_id', 'stay_id'],
                    is_unique=True,
                    is_primary=True
                ))
            
            # 时间索引
            if table_name in ['vitalsign', 'urine_output', 'gcs', 'sofa']:
                indexes.append(Index(
                    name=f"idx_{table_name}_time",
                    columns=['charttime'],
                    is_unique=False,
                    is_primary=False
                ))
            
            # 患者ID索引
            indexes.append(Index(
                name=f"idx_{table_name}_subject",
                columns=['subject_id'],
                is_unique=False,
                is_primary=False
            ))
            
            self.logger.info(f"找到 {len(indexes)} 个索引")
            return indexes
            
        except Exception as e:
            self.logger.error(f"获取索引信息失败: {e}")
            return []
    
    def _get_mock_columns(self, table_name: str) -> List[Dict[str, Any]]:
        """获取模拟的字段数据"""
        
        # 通用字段
        common_columns = [
            {
                'name': 'subject_id',
                'data_type': 'INTEGER',
                'is_nullable': False,
                'description': '患者唯一标识符',
                'medical_meaning': '用于标识每个患者的唯一ID',
                'null_percentage': 0.0
            },
            {
                'name': 'hadm_id',
                'data_type': 'INTEGER', 
                'is_nullable': True,
                'description': '住院记录ID',
                'medical_meaning': '患者住院记录的唯一标识符',
                'null_percentage': 5.2
            },
            {
                'name': 'stay_id',
                'data_type': 'INTEGER',
                'is_nullable': False,
                'description': 'ICU住院记录ID',
                'medical_meaning': '患者ICU住院的唯一标识符',
                'null_percentage': 0.0
            }
        ]
        
        # 特定表的字段
        specific_columns = {
            'age': [
                {
                    'name': 'age',
                    'data_type': 'INTEGER',
                    'is_nullable': True,
                    'description': '患者年龄（岁）',
                    'medical_meaning': '患者入ICU时的年龄，超过89岁显示为>89',
                    'null_percentage': 0.1
                }
            ],
            'vitalsign': [
                {
                    'name': 'charttime',
                    'data_type': 'TIMESTAMP',
                    'is_nullable': False,
                    'description': '记录时间',
                    'medical_meaning': '生命体征测量的时间点',
                    'null_percentage': 0.0
                },
                {
                    'name': 'heart_rate',
                    'data_type': 'NUMERIC',
                    'is_nullable': True,
                    'description': '心率（次/分）',
                    'medical_meaning': '每分钟心跳次数',
                    'null_percentage': 15.3
                },
                {
                    'name': 'sbp',
                    'data_type': 'NUMERIC',
                    'is_nullable': True,
                    'description': '收缩压（mmHg）',
                    'medical_meaning': '心脏收缩时的血压',
                    'null_percentage': 12.7
                },
                {
                    'name': 'dbp',
                    'data_type': 'NUMERIC',
                    'is_nullable': True,
                    'description': '舒张压（mmHg）',
                    'medical_meaning': '心脏舒张时的血压',
                    'null_percentage': 12.8
                },
                {
                    'name': 'mbp',
                    'data_type': 'NUMERIC',
                    'is_nullable': True,
                    'description': '平均动脉压（mmHg）',
                    'medical_meaning': '一个心动周期内的平均血压',
                    'null_percentage': 11.9
                },
                {
                    'name': 'resp_rate',
                    'data_type': 'NUMERIC',
                    'is_nullable': True,
                    'description': '呼吸频率（次/分）',
                    'medical_meaning': '每分钟呼吸次数',
                    'null_percentage': 18.4
                },
                {
                    'name': 'temperature',
                    'data_type': 'NUMERIC',
                    'is_nullable': True,
                    'description': '体温（°C）',
                    'medical_meaning': '患者体温',
                    'null_percentage': 25.6
                },
                {
                    'name': 'spo2',
                    'data_type': 'NUMERIC',
                    'is_nullable': True,
                    'description': '血氧饱和度（%）',
                    'medical_meaning': '血液中氧气饱和度百分比',
                    'null_percentage': 22.1
                },
                {
                    'name': 'glucose',
                    'data_type': 'NUMERIC',
                    'is_nullable': True,
                    'description': '血糖（mg/dL）',
                    'medical_meaning': '血液中葡萄糖浓度',
                    'null_percentage': 45.8
                }
            ],
            'chemistry': [
                {
                    'name': 'charttime',
                    'data_type': 'TIMESTAMP',
                    'is_nullable': False,
                    'description': '检查时间',
                    'medical_meaning': '生化检验的采样时间',
                    'null_percentage': 0.0
                },
                {
                    'name': 'albumin',
                    'data_type': 'NUMERIC',
                    'is_nullable': True,
                    'description': '白蛋白（g/dL）',
                    'medical_meaning': '血清白蛋白浓度，反映营养状态和肝功能',
                    'null_percentage': 35.2
                },
                {
                    'name': 'globulin',
                    'data_type': 'NUMERIC',
                    'is_nullable': True,
                    'description': '球蛋白（g/dL）',
                    'medical_meaning': '血清球蛋白浓度',
                    'null_percentage': 78.9
                },
                {
                    'name': 'total_protein',
                    'data_type': 'NUMERIC',
                    'is_nullable': True,
                    'description': '总蛋白（g/dL）',
                    'medical_meaning': '血清总蛋白浓度',
                    'null_percentage': 42.1
                },
                {
                    'name': 'aniongap',
                    'data_type': 'NUMERIC',
                    'is_nullable': True,
                    'description': '阴离子间隙（mEq/L）',
                    'medical_meaning': '用于评估酸碱平衡的指标',
                    'null_percentage': 8.7
                },
                {
                    'name': 'bicarbonate',
                    'data_type': 'NUMERIC',
                    'is_nullable': True,
                    'description': '碳酸氢根（mEq/L）',
                    'medical_meaning': '血液中碳酸氢根离子浓度',
                    'null_percentage': 6.3
                },
                {
                    'name': 'bun',
                    'data_type': 'NUMERIC',
                    'is_nullable': True,
                    'description': '尿素氮（mg/dL）',
                    'medical_meaning': '血尿素氮，反映肾功能',
                    'null_percentage': 4.2
                },
                {
                    'name': 'calcium',
                    'data_type': 'NUMERIC',
                    'is_nullable': True,
                    'description': '钙（mg/dL）',
                    'medical_meaning': '血清钙离子浓度',
                    'null_percentage': 12.8
                },
                {
                    'name': 'chloride',
                    'data_type': 'NUMERIC',
                    'is_nullable': True,
                    'description': '氯（mEq/L）',
                    'medical_meaning': '血清氯离子浓度',
                    'null_percentage': 5.9
                },
                {
                    'name': 'creatinine',
                    'data_type': 'NUMERIC',
                    'is_nullable': True,
                    'description': '肌酐（mg/dL）',
                    'medical_meaning': '血清肌酐，评估肾功能的重要指标',
                    'null_percentage': 3.1
                },
                {
                    'name': 'glucose',
                    'data_type': 'NUMERIC',
                    'is_nullable': True,
                    'description': '血糖（mg/dL）',
                    'medical_meaning': '血液中葡萄糖浓度',
                    'null_percentage': 7.4
                },
                {
                    'name': 'sodium',
                    'data_type': 'NUMERIC',
                    'is_nullable': True,
                    'description': '钠（mEq/L）',
                    'medical_meaning': '血清钠离子浓度',
                    'null_percentage': 5.2
                },
                {
                    'name': 'potassium',
                    'data_type': 'NUMERIC',
                    'is_nullable': True,
                    'description': '钾（mEq/L）',
                    'medical_meaning': '血清钾离子浓度',
                    'null_percentage': 5.8
                }
            ],
            'sofa': [
                {
                    'name': 'starttime',
                    'data_type': 'TIMESTAMP',
                    'is_nullable': False,
                    'description': '评分开始时间',
                    'medical_meaning': 'SOFA评分计算的开始时间点',
                    'null_percentage': 0.0
                },
                {
                    'name': 'endtime',
                    'data_type': 'TIMESTAMP',
                    'is_nullable': False,
                    'description': '评分结束时间',
                    'medical_meaning': 'SOFA评分计算的结束时间点',
                    'null_percentage': 0.0
                },
                {
                    'name': 'respiration',
                    'data_type': 'INTEGER',
                    'is_nullable': True,
                    'description': '呼吸系统评分',
                    'medical_meaning': 'SOFA呼吸系统功能评分（0-4分）',
                    'null_percentage': 8.3
                },
                {
                    'name': 'coagulation',
                    'data_type': 'INTEGER',
                    'is_nullable': True,
                    'description': '凝血系统评分',
                    'medical_meaning': 'SOFA凝血系统功能评分（0-4分）',
                    'null_percentage': 15.7
                },
                {
                    'name': 'liver',
                    'data_type': 'INTEGER',
                    'is_nullable': True,
                    'description': '肝脏系统评分',
                    'medical_meaning': 'SOFA肝脏功能评分（0-4分）',
                    'null_percentage': 12.4
                },
                {
                    'name': 'cardiovascular',
                    'data_type': 'INTEGER',
                    'is_nullable': True,
                    'description': '心血管系统评分',
                    'medical_meaning': 'SOFA心血管系统功能评分（0-4分）',
                    'null_percentage': 9.1
                },
                {
                    'name': 'cns',
                    'data_type': 'INTEGER',
                    'is_nullable': True,
                    'description': '中枢神经系统评分',
                    'medical_meaning': 'SOFA中枢神经系统功能评分（0-4分）',
                    'null_percentage': 11.8
                },
                {
                    'name': 'renal',
                    'data_type': 'INTEGER',
                    'is_nullable': True,
                    'description': '肾脏系统评分',
                    'medical_meaning': 'SOFA肾脏功能评分（0-4分）',
                    'null_percentage': 6.2
                },
                {
                    'name': 'sofa_24hours',
                    'data_type': 'INTEGER',
                    'is_nullable': True,
                    'description': '24小时SOFA总分',
                    'medical_meaning': '24小时内的SOFA总评分（0-24分）',
                    'null_percentage': 3.5
                }
            ]
        }
        
        # 返回通用字段加上特定字段
        result = common_columns.copy()
        if table_name in specific_columns:
            result.extend(specific_columns[table_name])
        else:
            # 为其他表添加一些通用字段
            result.extend([
                {
                    'name': 'charttime',
                    'data_type': 'TIMESTAMP',
                    'is_nullable': True,
                    'description': '记录时间',
                    'medical_meaning': '数据记录的时间点',
                    'null_percentage': 2.1
                }
            ])
        
        return result