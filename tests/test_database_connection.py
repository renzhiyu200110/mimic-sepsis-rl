"""
数据库连接管理器测试

测试数据库连接管理器的各种功能。
"""

import unittest
import logging
from unittest.mock import Mock, patch
from mimic_analyzer.database_connection import DatabaseConnectionManager, MCPDatabaseConnectionManager
from mimic_analyzer.config import DatabaseConfig


class TestDatabaseConnectionManager(unittest.TestCase):
    """数据库连接管理器测试类"""
    
    def setUp(self):
        """测试前准备"""
        self.config = DatabaseConfig(
            host="localhost",
            port=5432,
            database="raw_MIMIC",
            schema="derived",
            username="test_user"
        )
        self.manager = DatabaseConnectionManager(self.config)
        
        # 设置日志级别
        logging.basicConfig(level=logging.DEBUG)
    
    def test_init(self):
        """测试初始化"""
        self.assertEqual(self.manager.config.host, "localhost")
        self.assertEqual(self.manager.config.database, "raw_MIMIC")
        self.assertEqual(self.manager.config.schema, "derived")
        self.assertFalse(self.manager.is_connected)
    
    def test_connect_to_database_success(self):
        """测试成功连接数据库"""
        result = self.manager.connect_to_database()
        self.assertTrue(result)
        self.assertTrue(self.manager.is_connected)
    
    def test_connect_to_database_invalid_config(self):
        """测试无效配置连接数据库"""
        invalid_config = DatabaseConfig(host="", database="")
        invalid_manager = DatabaseConnectionManager(invalid_config)
        
        result = invalid_manager.connect_to_database()
        self.assertFalse(result)
        self.assertFalse(invalid_manager.is_connected)
    
    def test_list_schemas_not_connected(self):
        """测试未连接时列出模式"""
        with self.assertRaises(ConnectionError):
            self.manager.list_schemas()
    
    def test_execute_query_not_connected(self):
        """测试未连接时执行查询"""
        with self.assertRaises(ConnectionError):
            self.manager.execute_query("SELECT 1;")
    
    def test_execute_query_not_implemented(self):
        """测试查询执行（未实现MCP集成）"""
        self.manager.connect_to_database()
        
        with self.assertRaises(NotImplementedError):
            self.manager.execute_query("SELECT 1;")
    
    def test_close_connection(self):
        """测试关闭连接"""
        self.manager.connect_to_database()
        self.assertTrue(self.manager.is_connected)
        
        self.manager.close_connection()
        self.assertFalse(self.manager.is_connected)
    
    def test_get_connection_info(self):
        """测试获取连接信息"""
        info = self.manager.get_connection_info()
        
        self.assertEqual(info['host'], "localhost")
        self.assertEqual(info['database'], "raw_MIMIC")
        self.assertEqual(info['schema'], "derived")
        self.assertFalse(info['is_connected'])
        
        # 连接后再测试
        self.manager.connect_to_database()
        info = self.manager.get_connection_info()
        self.assertTrue(info['is_connected'])


class TestMCPDatabaseConnectionManager(unittest.TestCase):
    """MCP数据库连接管理器测试类"""
    
    def setUp(self):
        """测试前准备"""
        self.config = DatabaseConfig(
            host="localhost",
            port=5432,
            database="raw_MIMIC",
            schema="derived"
        )
        self.mcp_manager = MCPDatabaseConnectionManager(self.config)
    
    def test_init(self):
        """测试MCP管理器初始化"""
        self.assertFalse(self.mcp_manager.mcp_available)
        self.assertEqual(self.mcp_manager.config.database, "raw_MIMIC")
    
    def test_check_mcp_availability(self):
        """测试MCP可用性检查"""
        result = self.mcp_manager.check_mcp_availability()
        # 当前实现总是返回True（临时）
        self.assertTrue(result)
        self.assertTrue(self.mcp_manager.mcp_available)
    
    def test_execute_query_mcp(self):
        """测试通过MCP执行查询"""
        self.mcp_manager.connect_to_database()
        
        # 当前实现返回空列表
        result = self.mcp_manager.execute_query("SELECT 1;")
        self.assertEqual(result, [])


class TestDatabaseConfig(unittest.TestCase):
    """数据库配置测试类"""
    
    def test_from_connection_string_basic(self):
        """测试从基本连接字符串创建配置"""
        conn_str = "postgresql://localhost/raw_MIMIC"
        config = DatabaseConfig.from_connection_string(conn_str)
        
        self.assertEqual(config.host, "localhost")
        self.assertEqual(config.database, "raw_MIMIC")
        self.assertEqual(config.port, 5432)  # 默认端口
    
    def test_from_connection_string_with_port(self):
        """测试从带端口的连接字符串创建配置"""
        conn_str = "postgresql://localhost:5433/raw_MIMIC"
        config = DatabaseConfig.from_connection_string(conn_str)
        
        self.assertEqual(config.host, "localhost")
        self.assertEqual(config.port, 5433)
        self.assertEqual(config.database, "raw_MIMIC")
    
    def test_from_connection_string_with_auth(self):
        """测试从带认证的连接字符串创建配置"""
        conn_str = "postgresql://user:pass@localhost/raw_MIMIC"
        config = DatabaseConfig.from_connection_string(conn_str)
        
        self.assertEqual(config.username, "user")
        self.assertEqual(config.password, "pass")
        self.assertEqual(config.host, "localhost")
        self.assertEqual(config.database, "raw_MIMIC")
    
    def test_from_connection_string_with_options(self):
        """测试从带选项的连接字符串创建配置"""
        conn_str = "postgresql://localhost/raw_MIMIC?sslmode=require"
        config = DatabaseConfig.from_connection_string(conn_str)
        
        self.assertEqual(config.host, "localhost")
        self.assertEqual(config.database, "raw_MIMIC")
        self.assertEqual(config.ssl_mode, "require")


if __name__ == '__main__':
    # 运行测试
    unittest.main(verbosity=2)