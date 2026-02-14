"""
数据模型定义

定义用于MIMIC数据库分析的核心数据结构。
"""

from datetime import datetime
from typing import List, Optional, Dict, Any

try:
    from dataclasses import dataclass
except ImportError:
    # 为Python < 3.7提供简单的dataclass替代
    def dataclass(cls):
        return cls


@dataclass
class ColumnInfo:
    """表字段信息"""
    def __init__(self, name: str, data_type: str, is_nullable: bool, 
                 default_value: Optional[str], description: str, 
                 medical_meaning: str, null_percentage: float):
        self.name = name
        self.data_type = data_type
        self.is_nullable = is_nullable
        self.default_value = default_value
        self.description = description or ""
        self.medical_meaning = medical_meaning or ""
        self.null_percentage = null_percentage


@dataclass
class Constraint:
    """数据库约束信息"""
    def __init__(self, name: str, type: str, columns: List[str], 
                 referenced_table: Optional[str] = None, 
                 referenced_columns: Optional[List[str]] = None):
        self.name = name
        self.type = type  # PRIMARY KEY, FOREIGN KEY, UNIQUE, CHECK
        self.columns = columns
        self.referenced_table = referenced_table
        self.referenced_columns = referenced_columns


@dataclass
class Index:
    """数据库索引信息"""
    def __init__(self, name: str, columns: List[str], is_unique: bool, is_primary: bool):
        self.name = name
        self.columns = columns
        self.is_unique = is_unique
        self.is_primary = is_primary


@dataclass
class TableInfo:
    """表信息"""
    def __init__(self, name: str, schema: str, row_count: int, size_mb: float, 
                 description: str, medical_purpose: str, 
                 columns: Optional[List[ColumnInfo]] = None,
                 constraints: Optional[List[Constraint]] = None,
                 indexes: Optional[List[Index]] = None):
        self.name = name
        self.schema = schema
        self.row_count = row_count
        self.size_mb = size_mb
        self.description = description or ""
        self.medical_purpose = medical_purpose or ""
        self.columns = columns or []
        self.constraints = constraints or []
        self.indexes = indexes or []


@dataclass
class DatabaseAnalysisResult:
    """数据库分析结果"""
    def __init__(self, schema_name: str, tables: Optional[List[TableInfo]] = None,
                 total_tables: int = 0, analysis_timestamp: Optional[datetime] = None,
                 summary_statistics: Optional[Dict[str, Any]] = None):
        self.schema_name = schema_name
        self.tables = tables or []
        self.total_tables = total_tables or len(self.tables)
        self.analysis_timestamp = analysis_timestamp or datetime.now()
        self.summary_statistics = summary_statistics or {}