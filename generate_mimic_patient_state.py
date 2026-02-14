#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
MIMIC-IV 患者状态表生成脚本

功能：
1. 从MIMIC-IV数据库读取原始数据
2. 进行数据融合和特征工程
3. 生成患者状态表
4. 处理缺失值
5. 验证数据质量
"""

import pyodbc
import pandas as pd
import numpy as np
from datetime import datetime, timedelta
import logging
from typing import Tuple, Dict, List
import sys

# 配置日志
logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s - %(levelname)s - %(message)s',
    handlers=[
        logging.FileHandler('mimic_patient_state_generation.log'),
        logging.StreamHandler()
    ]
)
logger = logging.getLogger(__name__)


class MIMICPatientStateGenerator:
    """MIMIC-IV患者状态表生成器"""
    
    def __init__(self, server: str, database: str, username: str = None, password: str = None):
        """
        初始化数据库连接
        
        Args:
            server: SQL Server服务器地址
            database: 数据库名称
            username: 用户名（可选，使用Windows认证时不需要）
            password: 密码（可选）
        """
        self.server = server
        self.database = database
        self.username = username
        self.password = password
        self.connection = None
        self.cursor = None
        
    def connect(self) -> bool:
        """连接到SQL Server数据库"""
        try:
            if self.username and self.password:
                # SQL Server认证
                connection_string = (
                    f'DRIVER={{ODBC Driver 17 for SQL Server}};'
                    f'SERVER={self.server};'
                    f'DATABASE={self.database};'
                    f'UID={self.username};'
                    f'PWD={self.password}'
                )
            else:
                # Windows认证
                connection_string = (
                    f'DRIVER={{ODBC Driver 17 for SQL Server}};'
                    f'SERVER={self.server};'
                    f'DATABASE={self.database};'
                    f'Trusted_Connection=yes'
                )
            
            self.connection = pyodbc.connect(connection_string)
            self.cursor = self.connection.cursor()
            logger.info(f"成功连接到 {self.server}/{self.database}")
            return True
        except Exception as e:
            logger.error(f"数据库连接失败: {str(e)}")
            return False
    
    def disconnect(self):
        """断开数据库连接"""
        if self.cursor:
            self.cursor.close()
        if self.connection:
            self.connection.close()
        logger.info("数据库连接已关闭")
    
    def execute_sql_file(self, sql_file: str) -> bool:
        """
        执行SQL文件
        
        Args:
            sql_file: SQL文件路径
            
        Returns:
            是否执行成功
        """
        try:
            with open(sql_file, 'r', encoding='utf-8') as f:
                sql_content = f.read()
            
            # 分割SQL语句（按GO分割）
            sql_statements = sql_content.split('GO')
            
            for i, statement in enumerate(sql_statements):
                statement = statement.strip()
                if statement:
                    logger.info(f"执行SQL语句 {i+1}/{len(sql_statements)}...")
                    self.cursor.execute(statement)
                    self.connection.commit()
            
            logger.info("SQL文件执行完成")
            return True
        except Exception as e:
            logger.error(f"SQL文件执行失败: {str(e)}")
            self.connection.rollback()
            return False
    
    def execute_sql_string(self, sql: str) -> bool:
        """
        执行SQL字符串
        
        Args:
            sql: SQL语句
            
        Returns:
            是否执行成功
        """
        try:
            self.cursor.execute(sql)
            self.connection.commit()
            logger.info("SQL语句执行成功")
            return True
        except Exception as e:
            logger.error(f"SQL语句执行失败: {str(e)}")
            self.connection.rollback()
            return False
    
    def query_data(self, sql: str) -> pd.DataFrame:
        """
        查询数据并返回DataFrame
        
        Args:
            sql: SQL查询语句
            
        Returns:
            查询结果DataFrame
        """
        try:
            df = pd.read_sql(sql, self.connection)
            logger.info(f"查询成功，返回 {len(df)} 行数据")
            return df
        except Exception as e:
            logger.error(f"查询失败: {str(e)}")
            return pd.DataFrame()
    
    def get_table_statistics(self) -> Dict:
        """获取患者状态表的统计信息"""
        try:
            stats = {}
            
            # 总记录数
            result = self.cursor.execute(
                "SELECT COUNT(*) as count FROM mimic_patient_state"
            ).fetchone()
            stats['total_records'] = result[0] if result else 0
            
            # 患者数
            result = self.cursor.execute(
                "SELECT COUNT(DISTINCT subject_id) as count FROM mimic_patient_state"
            ).fetchone()
            stats['unique_patients'] = result[0] if result else 0
            
            # ICU住院数
            result = self.cursor.execute(
                "SELECT COUNT(DISTINCT stay_id) as count FROM mimic_patient_state"
            ).fetchone()
            stats['unique_stays'] = result[0] if result else 0
            
            # 缺失值统计
            missing_query = """
            SELECT 
                SUM(CASE WHEN heart_rate IS NULL THEN 1 ELSE 0 END) as missing_hr,
                SUM(CASE WHEN systolic_bp IS NULL THEN 1 ELSE 0 END) as missing_sbp,
                SUM(CASE WHEN ph IS NULL THEN 1 ELSE 0 END) as missing_ph,
                SUM(CASE WHEN apache_score IS NULL THEN 1 ELSE 0 END) as missing_apache,
                COUNT(*) as total
            FROM mimic_patient_state
            """
            result = self.cursor.execute(missing_query).fetchone()
            if result:
                stats['missing_values'] = {
                    'heart_rate': f"{result[0]/result[4]*100:.2f}%" if result[4] > 0 else "0%",
                    'systolic_bp': f"{result[1]/result[4]*100:.2f}%" if result[4] > 0 else "0%",
                    'ph': f"{result[2]/result[4]*100:.2f}%" if result[4] > 0 else "0%",
                    'apache_score': f"{result[3]/result[4]*100:.2f}%" if result[4] > 0 else "0%"
                }
            
            return stats
        except Exception as e:
            logger.error(f"获取统计信息失败: {str(e)}")
            return {}
    
    def generate_patient_state_table(self) -> bool:
        """生成患者状态表的主函数"""
        try:
            logger.info("开始生成MIMIC-IV患者状态表...")
            
            # 执行SQL文件
            if not self.execute_sql_file('mimic_patient_state_table.sql'):
                return False
            
            # 获取统计信息
            logger.info("获取数据统计信息...")
            stats = self.get_table_statistics()
            
            logger.info("=" * 60)
            logger.info("患者状态表生成完成！")
            logger.info("=" * 60)
            logger.info(f"总记录数: {stats.get('total_records', 'N/A')}")
            logger.info(f"患者数: {stats.get('unique_patients', 'N/A')}")
            logger.info(f"ICU住院数: {stats.get('unique_stays', 'N/A')}")
            logger.info("缺失值统计:")
            for key, value in stats.get('missing_values', {}).items():
                logger.info(f"  {key}: {value}")
            logger.info("=" * 60)
            
            return True
        except Exception as e:
            logger.error(f"生成患者状态表失败: {str(e)}")
            return False


def main():
    """主函数"""
    # 配置数据库连接参数
    # 注意：请根据你的实际环境修改这些参数
    SERVER = 'localhost'  # 或你的SQL Server地址
    DATABASE = 'raw_MIMIC'  # MIMIC-IV数据库名称
    USERNAME = None  # 如果使用Windows认证，设置为None
    PASSWORD = None  # 如果使用Windows认证，设置为None
    
    # 创建生成器实例
    generator = MIMICPatientStateGenerator(SERVER, DATABASE, USERNAME, PASSWORD)
    
    # 连接到数据库
    if not generator.connect():
        logger.error("无法连接到数据库，程序退出")
        sys.exit(1)
    
    try:
        # 生成患者状态表
        if generator.generate_patient_state_table():
            logger.info("患者状态表生成成功！")
            
            # 查询样本数据
            logger.info("查询样本数据...")
            sample_query = """
            SELECT TOP 5 
                subject_id, stay_id, state_hour, state_time, age, gender,
                heart_rate, systolic_bp, diastolic_bp, respiratory_rate,
                temperature, spo2, ph, pao2, apache_score, gcs_score,
                is_ventilated, is_on_rrt, hospital_expire_flag
            FROM mimic_patient_state
            ORDER BY subject_id, stay_id, state_hour
            """
            sample_data = generator.query_data(sample_query)
            logger.info("样本数据:")
            logger.info(sample_data.to_string())
        else:
            logger.error("患者状态表生成失败")
            sys.exit(1)
    finally:
        # 断开数据库连接
        generator.disconnect()


if __name__ == '__main__':
    main()
