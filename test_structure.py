"""
测试项目结构和核心接口

验证MIMIC分析器的基本结构是否正确设置。
"""

from mimic_analyzer import (
    ColumnInfo,
    TableInfo,
    DatabaseAnalysisResult,
    DatabaseConfig,
    AppConfig
)
from datetime import datetime


def test_basic_structure():
    """测试基本数据结构"""
    print("测试基本数据结构...")
    
    # 测试ColumnInfo
    column = ColumnInfo(
        name="patient_id",
        data_type="INTEGER",
        is_nullable=False,
        default_value=None,
        description="患者唯一标识符",
        medical_meaning="用于标识每个患者的唯一ID",
        null_percentage=0.0
    )
    print(f"✓ ColumnInfo创建成功: {column.name}")
    
    # 测试TableInfo
    table = TableInfo(
        name="patients",
        schema="derived",
        row_count=1000,
        size_mb=5.2,
        description="患者基本信息表",
        medical_purpose="存储患者的基本人口统计学信息",
        columns=[column],
        constraints=[],
        indexes=[]
    )
    print(f"✓ TableInfo创建成功: {table.name}")
    
    # 测试DatabaseAnalysisResult
    result = DatabaseAnalysisResult(
        schema_name="derived",
        tables=[table],
        total_tables=1,
        analysis_timestamp=datetime.now(),
        summary_statistics={"total_rows": 1000}
    )
    print(f"✓ DatabaseAnalysisResult创建成功: {result.schema_name}")
    
    return True


def test_config():
    """测试配置系统"""
    print("\n测试配置系统...")
    
    # 测试DatabaseConfig
    db_config = DatabaseConfig(
        host="localhost",
        database="raw_MIMIC",
        schema="derived"
    )
    print(f"✓ DatabaseConfig创建成功: {db_config.database}")
    
    # 测试从连接字符串创建配置
    connection_string = "postgresql://localhost/raw_MIMIC?sslmode=disable"
    db_config_from_string = DatabaseConfig.from_connection_string(connection_string)
    print(f"✓ 从连接字符串创建配置成功: {db_config_from_string.database}")
    
    # 测试AppConfig
    app_config = AppConfig()
    print(f"✓ AppConfig创建成功: {app_config.database.database}")
    
    return True


if __name__ == "__main__":
    print("开始测试MIMIC分析器项目结构...\n")
    
    try:
        test_basic_structure()
        test_config()
        print("\n✅ 所有测试通过！项目结构设置正确。")
    except Exception as e:
        print(f"\n❌ 测试失败: {e}")
        import traceback
        traceback.print_exc()