#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""
简化版的MIMIC患者状态表生成脚本
直接执行SQL文件
"""

import pyodbc
import sys
import os
from datetime import datetime

def execute_sql_file(server, database, sql_file):
    """执行SQL文件"""
    try:
        # 连接到SQL Server（使用Windows认证）
        connection_string = (
            f'DRIVER={{ODBC Driver 17 for SQL Server}};'
            f'SERVER={server};'
            f'DATABASE={database};'
            f'Trusted_Connection=yes'
        )
        
        print(f"[{datetime.now()}] 正在连接到 {server}/{database}...")
        conn = pyodbc.connect(connection_string)
        cursor = conn.cursor()
        print(f"[{datetime.now()}] 连接成功！")
        
        # 读取SQL文件
        print(f"[{datetime.now()}] 读取SQL文件: {sql_file}")
        with open(sql_file, 'r', encoding='utf-8') as f:
            sql_content = f.read()
        
        # 分割SQL语句
        sql_statements = sql_content.split('GO')
        print(f"[{datetime.now()}] 共有 {len(sql_statements)} 个SQL语句块")
        
        # 执行每个SQL语句
        for i, statement in enumerate(sql_statements):
            statement = statement.strip()
            if statement:
                print(f"[{datetime.now()}] 执行语句块 {i+1}/{len(sql_statements)}...")
                try:
                    cursor.execute(statement)
                    conn.commit()
                    print(f"[{datetime.now()}] 语句块 {i+1} 执行成功")
                except Exception as e:
                    print(f"[{datetime.now()}] 警告: 语句块 {i+1} 执行出错: {str(e)}")
                    conn.rollback()
        
        # 获取统计信息
        print(f"[{datetime.now()}] 获取数据统计信息...")
        
        try:
            result = cursor.execute("SELECT COUNT(*) FROM mimic_patient_state").fetchone()
            total_records = result[0] if result else 0
            print(f"[{datetime.now()}] 总记录数: {total_records}")
        except:
            print(f"[{datetime.now()}] 无法获取记录数")
        
        try:
            result = cursor.execute("SELECT COUNT(DISTINCT subject_id) FROM mimic_patient_state").fetchone()
            unique_patients = result[0] if result else 0
            print(f"[{datetime.now()}] 患者数: {unique_patients}")
        except:
            print(f"[{datetime.now()}] 无法获取患者数")
        
        try:
            result = cursor.execute("SELECT COUNT(DISTINCT stay_id) FROM mimic_patient_state").fetchone()
            unique_stays = result[0] if result else 0
            print(f"[{datetime.now()}] ICU住院数: {unique_stays}")
        except:
            print(f"[{datetime.now()}] 无法获取ICU住院数")
        
        # 查询样本数据
        print(f"[{datetime.now()}] 查询样本数据...")
        try:
            cursor.execute("""
            SELECT TOP 5 
                subject_id, stay_id, state_hour, age, gender,
                heart_rate, systolic_bp, respiratory_rate, temperature,
                ph, pao2, apache_score, gcs_score, is_ventilated, is_on_rrt
            FROM mimic_patient_state
            ORDER BY subject_id, stay_id, state_hour
            """)
            
            columns = [description[0] for description in cursor.description]
            print(f"[{datetime.now()}] 样本数据:")
            print(f"[{datetime.now()}] 列名: {', '.join(columns)}")
            
            for row in cursor.fetchall():
                print(f"[{datetime.now()}] {row}")
        except Exception as e:
            print(f"[{datetime.now()}] 查询样本数据失败: {str(e)}")
        
        cursor.close()
        conn.close()
        print(f"[{datetime.now()}] 数据库连接已关闭")
        print(f"[{datetime.now()}] ========== 执行完成 ==========")
        return True
        
    except Exception as e:
        print(f"[{datetime.now()}] 错误: {str(e)}")
        return False

if __name__ == '__main__':
    # 配置参数
    SERVER = 'localhost'  # 修改为你的SQL Server地址
    DATABASE = 'raw_MIMIC'  # MIMIC-IV数据库名称
    SQL_FILE = 'mimic_patient_state_table_v6.sql'
    
    print(f"[{datetime.now()}] ========== MIMIC-IV患者状态表生成 ==========")
    print(f"[{datetime.now()}] 服务器: {SERVER}")
    print(f"[{datetime.now()}] 数据库: {DATABASE}")
    print(f"[{datetime.now()}] SQL文件: {SQL_FILE}")
    print(f"[{datetime.now()}] ==========================================")
    
    # 检查SQL文件是否存在
    if not os.path.exists(SQL_FILE):
        print(f"[{datetime.now()}] 错误: SQL文件不存在: {SQL_FILE}")
        sys.exit(1)
    
    # 执行SQL文件
    success = execute_sql_file(SERVER, DATABASE, SQL_FILE)
    
    if success:
        print(f"[{datetime.now()}] 患者状态表生成成功！")
        sys.exit(0)
    else:
        print(f"[{datetime.now()}] 患者状态表生成失败！")
        sys.exit(1)
