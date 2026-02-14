"""
配置管理

管理MIMIC数据库分析工具的配置信息。
"""

from typing import Optional
import os

try:
    from dataclasses import dataclass
except ImportError:
    # 为Python < 3.7提供简单的dataclass替代
    def dataclass(cls):
        return cls


@dataclass
class DatabaseConfig:
    """数据库配置"""
    def __init__(self, host: str = "localhost", port: int = 5432, 
                 database: str = "raw_MIMIC", username: Optional[str] = None,
                 password: Optional[str] = None, schema: str = "derived", 
                 ssl_mode: str = "disable"):
        self.host = host
        self.port = port
        self.database = database
        self.username = username
        self.password = password
        self.schema = schema
        self.ssl_mode = ssl_mode
    
    @classmethod
    def from_connection_string(cls, connection_string: str) -> 'DatabaseConfig':
        """从连接字符串创建配置"""
        # 简单的连接字符串解析
        # 格式: postgresql://[username[:password]@]host[:port]/database[?options]
        config = cls()
        
        if connection_string.startswith("postgresql://"):
            connection_string = connection_string[13:]  # 移除 postgresql://
            
            # 解析用户名和密码
            if "@" in connection_string:
                auth_part, connection_string = connection_string.split("@", 1)
                if ":" in auth_part:
                    config.username, config.password = auth_part.split(":", 1)
                else:
                    config.username = auth_part
            
            # 解析主机、端口和数据库
            if "/" in connection_string:
                host_port, db_part = connection_string.split("/", 1)
                
                # 解析数据库名和选项
                if "?" in db_part:
                    config.database, options = db_part.split("?", 1)
                    # 解析选项（如sslmode）
                    for option in options.split("&"):
                        if "=" in option:
                            key, value = option.split("=", 1)
                            if key == "sslmode":
                                config.ssl_mode = value
                else:
                    config.database = db_part
                
                # 解析主机和端口
                if ":" in host_port:
                    config.host, port_str = host_port.split(":", 1)
                    config.port = int(port_str)
                else:
                    config.host = host_port
        
        return config


@dataclass
class AnalysisConfig:
    """分析配置"""
    def __init__(self, max_sample_rows: int = 1000, include_empty_tables: bool = True,
                 analyze_data_distribution: bool = True, batch_size: int = 100,
                 timeout_seconds: int = 300):
        self.max_sample_rows = max_sample_rows  # 用于数据分布分析的最大样本行数
        self.include_empty_tables = include_empty_tables  # 是否包含空表
        self.analyze_data_distribution = analyze_data_distribution  # 是否分析数据分布
        self.batch_size = batch_size  # 批处理大小
        self.timeout_seconds = timeout_seconds  # 查询超时时间


@dataclass
class OutputConfig:
    """输出配置"""
    def __init__(self, output_directory: str = "./output", 
                 filename_template: str = "mimic_derived_analysis_{timestamp}.md",
                 include_statistics: bool = True, include_medical_interpretations: bool = True,
                 include_table_relationships: bool = True):
        self.output_directory = output_directory
        self.filename_template = filename_template
        self.include_statistics = include_statistics
        self.include_medical_interpretations = include_medical_interpretations
        self.include_table_relationships = include_table_relationships


@dataclass
class AppConfig:
    """应用程序配置"""
    def __init__(self):
        self.database = DatabaseConfig()
        self.analysis = AnalysisConfig()
        self.output = OutputConfig()
    
    @classmethod
    def from_environment(cls) -> 'AppConfig':
        """从环境变量创建配置"""
        config = cls()
        
        # 数据库配置
        if os.getenv("POSTGRES_CONNECTION_STRING"):
            config.database = DatabaseConfig.from_connection_string(
                os.getenv("POSTGRES_CONNECTION_STRING")
            )
        else:
            config.database.host = os.getenv("DB_HOST", "localhost")
            config.database.port = int(os.getenv("DB_PORT", "5432"))
            config.database.database = os.getenv("DB_NAME", "raw_MIMIC")
            config.database.username = os.getenv("DB_USER")
            config.database.password = os.getenv("DB_PASSWORD")
            config.database.schema = os.getenv("DB_SCHEMA", "derived")
        
        # 分析配置
        config.analysis.max_sample_rows = int(os.getenv("MAX_SAMPLE_ROWS", "1000"))
        config.analysis.include_empty_tables = os.getenv("INCLUDE_EMPTY_TABLES", "true").lower() == "true"
        config.analysis.analyze_data_distribution = os.getenv("ANALYZE_DATA_DISTRIBUTION", "true").lower() == "true"
        
        # 输出配置
        config.output.output_directory = os.getenv("OUTPUT_DIR", "./output")
        config.output.include_statistics = os.getenv("INCLUDE_STATISTICS", "true").lower() == "true"
        
        return config