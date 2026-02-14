"""
核心接口定义

定义MIMIC数据库分析系统的核心接口和抽象基类。
"""

from abc import ABC, abstractmethod
from typing import List, Dict, Optional, Any
from .models import TableInfo, ColumnInfo, Constraint, Index, DatabaseAnalysisResult


class DatabaseConnectionInterface(ABC):
    """数据库连接接口"""
    
    @abstractmethod
    def connect_to_database(self) -> bool:
        """连接到数据库"""
        pass
    
    @abstractmethod
    def list_schemas(self) -> List[str]:
        """列出所有数据库模式"""
        pass
    
    @abstractmethod
    def verify_derived_schema(self) -> bool:
        """验证derived子数据库是否存在"""
        pass
    
    @abstractmethod
    def execute_query(self, query: str) -> List[Dict[str, Any]]:
        """执行SQL查询"""
        pass
    
    @abstractmethod
    def close_connection(self) -> None:
        """关闭数据库连接"""
        pass


class TableAnalyzerInterface(ABC):
    """表分析器接口"""
    
    @abstractmethod
    def get_all_tables(self, schema: str) -> List[str]:
        """获取指定模式中的所有表名"""
        pass
    
    @abstractmethod
    def get_table_info(self, table_name: str, schema: str) -> TableInfo:
        """获取表的详细信息"""
        pass
    
    @abstractmethod
    def analyze_table_relationships(self, schema: str) -> Dict[str, List[str]]:
        """分析表之间的关系"""
        pass


class FieldAnalyzerInterface(ABC):
    """字段分析器接口"""
    
    @abstractmethod
    def get_table_columns(self, table_name: str, schema: str) -> List[ColumnInfo]:
        """获取表的所有字段信息"""
        pass
    
    @abstractmethod
    def get_constraints(self, table_name: str, schema: str) -> List[Constraint]:
        """获取表的约束信息"""
        pass
    
    @abstractmethod
    def get_indexes(self, table_name: str, schema: str) -> List[Index]:
        """获取表的索引信息"""
        pass


class MedicalTermInterpreterInterface(ABC):
    """医疗术语解释器接口"""
    
    @abstractmethod
    def interpret_table_name(self, table_name: str) -> str:
        """解释表名的医疗含义"""
        pass
    
    @abstractmethod
    def interpret_field_name(self, field_name: str) -> str:
        """解释字段名的医疗含义"""
        pass
    
    @abstractmethod
    def get_medical_context(self, term: str) -> str:
        """获取医疗术语的上下文信息"""
        pass


class DataStatisticsInterface(ABC):
    """数据统计接口"""
    
    @abstractmethod
    def get_table_row_count(self, table_name: str, schema: str) -> int:
        """获取表的记录数量"""
        pass
    
    @abstractmethod
    def get_null_percentage(self, table_name: str, column_name: str, schema: str) -> float:
        """获取字段的空值比例"""
        pass
    
    @abstractmethod
    def get_data_distribution(self, table_name: str, column_name: str, schema: str) -> Dict[str, Any]:
        """获取字段的数据分布信息"""
        pass


class DocumentGeneratorInterface(ABC):
    """文档生成器接口"""
    
    @abstractmethod
    def generate_markdown_document(self, analysis_result: DatabaseAnalysisResult) -> str:
        """生成Markdown格式的分析文档"""
        pass
    
    @abstractmethod
    def save_document(self, content: str, file_path: str) -> bool:
        """保存文档到文件"""
        pass


class DatabaseAnalyzerInterface(ABC):
    """数据库分析器主接口"""
    
    @abstractmethod
    def analyze_database(self, schema_name: str) -> DatabaseAnalysisResult:
        """分析整个数据库模式"""
        pass
    
    @abstractmethod
    def analyze_table(self, table_name: str, schema_name: str) -> TableInfo:
        """分析单个表"""
        pass
    
    @abstractmethod
    def generate_report(self, analysis_result: DatabaseAnalysisResult, output_path: str) -> bool:
        """生成分析报告"""
        pass