"""
数据库连接管理器

负责管理与PostgreSQL数据库的连接，使用MCP连接器。
"""

import logging
from typing import List, Dict, Any, Optional
from .interfaces import DatabaseConnectionInterface
from .config import DatabaseConfig


class DatabaseConnectionManager(DatabaseConnectionInterface):
    """数据库连接管理器实现"""
    
    def __init__(self, config: DatabaseConfig):
        """
        初始化数据库连接管理器
        
        Args:
            config: 数据库配置
        """
        self.config = config
        self.connection = None
        self.is_connected = False
        self.logger = logging.getLogger(__name__)
        
    def connect_to_database(self) -> bool:
        """
        连接到数据库
        
        Returns:
            bool: 连接是否成功
        """
        try:
            self.logger.info(f"尝试连接到数据库: {self.config.host}:{self.config.port}/{self.config.database}")
            
            # 由于我们使用MCP连接器，这里主要是验证配置
            # 实际的连接将通过MCP工具进行
            if not self.config.host or not self.config.database:
                self.logger.error("数据库配置不完整")
                return False
                
            # 标记为已连接（MCP连接器会处理实际连接）
            self.is_connected = True
            self.logger.info("数据库连接配置验证成功")
            return True
            
        except Exception as e:
            self.logger.error(f"数据库连接失败: {e}")
            self.is_connected = False
            return False
    
    def list_schemas(self) -> List[str]:
        """
        列出所有数据库模式
        
        Returns:
            List[str]: 模式名称列表
        """
        if not self.is_connected:
            raise ConnectionError("数据库未连接")
            
        try:
            # 使用标准的PostgreSQL查询获取所有模式
            query = """
            SELECT schema_name 
            FROM information_schema.schemata 
            WHERE schema_name NOT IN ('information_schema', 'pg_catalog', 'pg_toast')
            ORDER BY schema_name;
            """
            
            result = self.execute_query(query)
            schemas = [row['schema_name'] for row in result]
            
            self.logger.info(f"找到 {len(schemas)} 个数据库模式")
            return schemas
            
        except Exception as e:
            self.logger.error(f"获取数据库模式失败: {e}")
            return []
    
    def verify_derived_schema(self) -> bool:
        """
        验证derived子数据库是否存在
        
        Returns:
            bool: derived模式是否存在
        """
        try:
            schemas = self.list_schemas()
            exists = self.config.schema in schemas
            
            if exists:
                self.logger.info(f"验证成功: {self.config.schema} 模式存在")
            else:
                self.logger.warning(f"警告: {self.config.schema} 模式不存在")
                self.logger.info(f"可用的模式: {', '.join(schemas)}")
                
            return exists
            
        except Exception as e:
            self.logger.error(f"验证derived模式失败: {e}")
            return False
    
    def execute_query(self, query: str) -> List[Dict[str, Any]]:
        """
        执行SQL查询
        
        Args:
            query: SQL查询语句
            
        Returns:
            List[Dict[str, Any]]: 查询结果
        """
        if not self.is_connected:
            raise ConnectionError("数据库未连接")
            
        try:
            self.logger.debug(f"执行查询: {query[:100]}...")
            
            # 这里应该通过MCP工具执行查询
            # 由于我们在这个实现中无法直接调用MCP工具，
            # 我们将返回一个模拟的结果或抛出异常提示需要MCP工具
            
            # 注意：在实际使用中，这个方法需要通过MCP工具来执行
            raise NotImplementedError(
                "此方法需要通过MCP工具执行。请使用MCP PostgreSQL连接器来执行查询。"
            )
            
        except Exception as e:
            self.logger.error(f"查询执行失败: {e}")
            raise
    
    def close_connection(self) -> None:
        """关闭数据库连接"""
        try:
            if self.is_connected:
                self.logger.info("关闭数据库连接")
                self.is_connected = False
                self.connection = None
                
        except Exception as e:
            self.logger.error(f"关闭连接失败: {e}")
    
    def test_connection(self) -> bool:
        """
        测试数据库连接
        
        Returns:
            bool: 连接测试是否成功
        """
        try:
            if not self.is_connected:
                if not self.connect_to_database():
                    return False
            
            # 执行简单的测试查询
            test_query = "SELECT 1 as test_value;"
            result = self.execute_query(test_query)
            
            success = len(result) > 0 and result[0].get('test_value') == 1
            
            if success:
                self.logger.info("数据库连接测试成功")
            else:
                self.logger.error("数据库连接测试失败")
                
            return success
            
        except Exception as e:
            self.logger.error(f"数据库连接测试失败: {e}")
            return False
    
    def get_connection_info(self) -> Dict[str, Any]:
        """
        获取连接信息
        
        Returns:
            Dict[str, Any]: 连接信息
        """
        return {
            'host': self.config.host,
            'port': self.config.port,
            'database': self.config.database,
            'schema': self.config.schema,
            'username': self.config.username,
            'is_connected': self.is_connected,
            'ssl_mode': self.config.ssl_mode
        }


class MCPDatabaseConnectionManager(DatabaseConnectionManager):
    """
    使用MCP工具的数据库连接管理器
    
    这个类专门设计用于与MCP PostgreSQL连接器配合使用
    """
    
    def __init__(self, config: DatabaseConfig):
        super().__init__(config)
        self.mcp_available = False
        
    def execute_query(self, query: str) -> List[Dict[str, Any]]:
        """
        通过MCP工具执行SQL查询
        
        Args:
            query: SQL查询语句
            
        Returns:
            List[Dict[str, Any]]: 查询结果
        """
        if not self.is_connected:
            raise ConnectionError("数据库未连接")
            
        try:
            self.logger.debug(f"通过MCP执行查询: {query[:100]}...")
            
            # 这里需要实际的MCP工具调用
            # 在实际实现中，这将通过MCP工具来完成
            # 目前返回空结果，实际使用时需要集成MCP工具
            
            self.logger.warning("MCP工具集成待实现")
            return []
            
        except Exception as e:
            self.logger.error(f"MCP查询执行失败: {e}")
            raise
    
    def check_mcp_availability(self) -> bool:
        """
        检查MCP工具是否可用
        
        Returns:
            bool: MCP工具是否可用
        """
        try:
            # 这里应该检查MCP PostgreSQL连接器是否可用
            # 实际实现需要与MCP系统集成
            self.logger.info("检查MCP工具可用性...")
            
            # 临时返回True，实际实现需要真正的检查
            self.mcp_available = True
            return True
            
        except Exception as e:
            self.logger.error(f"MCP可用性检查失败: {e}")
            self.mcp_available = False
            return False