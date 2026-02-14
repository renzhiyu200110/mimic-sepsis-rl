"""
检查SQL Server连接

测试与SQL Server数据库的连接。
"""

import logging
from mimic_analyzer.config import DatabaseConfig, AppConfig
from mimic_analyzer.database_connection import DatabaseConnectionManager

# 设置日志
logging.basicConfig(level=logging.INFO, format='%(asctime)s - %(levelname)s - %(message)s')
logger = logging.getLogger(__name__)


def test_sqlserver_connection():
    """测试SQL Server连接"""
    logger.info("开始测试SQL Server连接...")
    
    # 创建SQL Server配置（用于测试）
    config = DatabaseConfig(
        host="localhost",
        port=1433,  # SQL Server默认端口
        database="master",
        schema="dbo"
    )
    
    manager = DatabaseConnectionManager(config)
    
    try:
        # 测试连接
        if manager.connect_to_database():
            logger.info("✅ SQL Server连接配置验证成功")
            
            # 显示连接信息
            info = manager.get_connection_info()
            logger.info(f"连接信息: {info}")
            
        else:
            logger.error("❌ SQL Server连接失败")
            
    except Exception as e:
        logger.error(f"❌ 连接测试异常: {e}")
    
    finally:
        manager.close_connection()


def test_postgres_connection():
    """测试PostgreSQL连接"""
    logger.info("开始测试PostgreSQL连接...")
    
    # 从环境变量或默认配置创建PostgreSQL配置
    config = AppConfig.from_environment()
    
    manager = DatabaseConnectionManager(config.database)
    
    try:
        # 测试连接
        if manager.connect_to_database():
            logger.info("✅ PostgreSQL连接配置验证成功")
            
            # 显示连接信息
            info = manager.get_connection_info()
            logger.info(f"连接信息: {info}")
            
        else:
            logger.error("❌ PostgreSQL连接失败")
            
    except Exception as e:
        logger.error(f"❌ 连接测试异常: {e}")
    
    finally:
        manager.close_connection()


if __name__ == "__main__":
    print("数据库连接测试工具")
    print("=" * 50)
    
    # 测试SQL Server连接
    test_sqlserver_connection()
    print()
    
    # 测试PostgreSQL连接
    test_postgres_connection()
    
    print("\n测试完成！")
    print("注意: 实际的数据库查询需要通过MCP工具执行。")