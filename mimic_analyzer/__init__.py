"""
MIMIC-IV数据库分析工具

用于分析MIMIC-IV医疗数据库中derived子数据库的表结构和字段信息，
并生成详细的文档。
"""

__version__ = "1.0.0"
__author__ = "MIMIC Database Analysis Team"

# 导入核心模型和接口
from .models import (
    ColumnInfo,
    Constraint,
    Index,
    TableInfo,
    DatabaseAnalysisResult
)

from .interfaces import (
    DatabaseConnectionInterface,
    TableAnalyzerInterface,
    FieldAnalyzerInterface,
    MedicalTermInterpreterInterface,
    DataStatisticsInterface,
    DocumentGeneratorInterface,
    DatabaseAnalyzerInterface
)

from .config import (
    DatabaseConfig,
    AnalysisConfig,
    OutputConfig,
    AppConfig
)

# 导入主要组件
from .analyzer import MimicDatabaseAnalyzer
from .database_connection import DatabaseConnectionManager
from .document_generator import DocumentGenerator

# 异常类
class MimicAnalyzerError(Exception):
    """MIMIC分析器基础异常"""
    pass

class DatabaseConnectionError(MimicAnalyzerError):
    """数据库连接异常"""
    pass

class AnalysisError(MimicAnalyzerError):
    """分析过程异常"""
    pass

class ConfigurationError(MimicAnalyzerError):
    """配置异常"""
    pass

__all__ = [
    # 模型
    'ColumnInfo',
    'Constraint', 
    'Index',
    'TableInfo',
    'DatabaseAnalysisResult',
    
    # 接口
    'DatabaseConnectionInterface',
    'TableAnalyzerInterface',
    'FieldAnalyzerInterface',
    'MedicalTermInterpreterInterface',
    'DataStatisticsInterface',
    'DocumentGeneratorInterface',
    'DatabaseAnalyzerInterface',
    
    # 配置
    'DatabaseConfig',
    'AnalysisConfig',
    'OutputConfig',
    'AppConfig',
    
    # 主要组件
    'MimicDatabaseAnalyzer',
    'DatabaseConnectionManager',
    'DocumentGenerator',
    
    # 异常
    'MimicAnalyzerError',
    'DatabaseConnectionError',
    'AnalysisError',
    'ConfigurationError'
]