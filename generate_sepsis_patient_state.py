#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""
MIMIC-IV 脓毒症患者状态表生成脚本
基于 Derived.sepsis_sepsis3 表，为脓毒症患者创建综合状态表
"""

import pyodbc
import sys
import os
from datetime import datetime
from config import DATABASE_CONFIG, SEPSIS_CONFIG

def execute_sepsis_sql_file(sql_file):
    """执行脓毒症患者状态表生成SQL文件"""
    try:
        # 连接到SQL Server（使用Windows认证）
        connection_string = (
            f'DRIVER={{{DATABASE_CONFIG["driver"]}}};'
            f'SERVER={DATABASE_CONFIG["server"]};'
            f'DATABASE={DATABASE_CONFIG["database"]};'
            f'Trusted_Connection=yes'
        )
        
        print(f"[{datetime.now()}] 正在连接到 {DATABASE_CONFIG['server']}/{DATABASE_CONFIG['database']}...")
        conn = pyodbc.connect(connection_string)
        cursor = conn.cursor()
        print(f"[{datetime.now()}] 连接成功！\n")
        
        # 读取SQL文件
        print(f"[{datetime.now()}] 读取SQL文件: {sql_file}")
        with open(sql_file, 'r', encoding='utf-8') as f:
            sql_content = f.read()
        
        # 分割SQL语句
        sql_statements = sql_content.split('GO')
        print(f"[{datetime.now()}] 共有 {len(sql_statements)} 个SQL语句块\n")
        
        # 执行每个SQL语句
        for i, statement in enumerate(sql_statements):
            statement = statement.strip()
            if statement:
                print(f"[{datetime.now()}] 执行语句块 {i+1}/{len(sql_statements)}...")
                try:
                    cursor.execute(statement)
                    conn.commit()
                    print(f"[{datetime.now()}] ✓ 语句块 {i+1} 执行成功\n")
                except Exception as e:
                    print(f"[{datetime.now()}] ✗ 语句块 {i+1} 执行出错: {str(e)}\n")
                    conn.rollback()
        
        # 获取统计信息
        print(f"[{datetime.now()}] ========== 获取数据统计信息 ==========")
        
        try:
            result = cursor.execute("SELECT COUNT(*) FROM dbo.mimic_sepsis_patient_state").fetchone()
            total_records = result[0] if result else 0
            print(f"[{datetime.now()}] 总记录数: {total_records}")
        except:
            print(f"[{datetime.now()}] 无法获取记录数")
        
        try:
            result = cursor.execute("SELECT COUNT(DISTINCT subject_id) FROM dbo.mimic_sepsis_patient_state").fetchone()
            unique_patients = result[0] if result else 0
            print(f"[{datetime.now()}] 脓毒症患者数: {unique_patients}")
        except:
            print(f"[{datetime.now()}] 无法获取患者数")
        
        try:
            result = cursor.execute("SELECT COUNT(DISTINCT stay_id) FROM dbo.mimic_sepsis_patient_state").fetchone()
            unique_stays = result[0] if result else 0
            print(f"[{datetime.now()}] 脓毒症ICU住院数: {unique_stays}")
        except:
            print(f"[{datetime.now()}] 无法获取ICU住院数")
        
        try:
            result = cursor.execute("""
            SELECT 
                SUM(CASE WHEN hospital_expire_flag = 1 THEN 1 ELSE 0 END) AS deceased_count,
                COUNT(DISTINCT subject_id) AS total_patients
            FROM dbo.mimic_sepsis_patient_state
            """).fetchone()
            if result:
                deceased = result[0] if result[0] else 0
                total = result[1] if result[1] else 1
                mortality_rate = (deceased / total * 100) if total > 0 else 0
                print(f"[{datetime.now()}] 脓毒症患者死亡数: {deceased}")
                print(f"[{datetime.now()}] 脓毒症患者死亡率: {mortality_rate:.2f}%")
        except Exception as e:
            print(f"[{datetime.now()}] 无法获取死亡率: {str(e)}")
        
        # 查询样本数据
        print(f"\n[{datetime.now()}] ========== 样本数据 ==========")
        try:
            cursor.execute("""
            SELECT TOP 5 
                subject_id, stay_id, hadm_id, state_hour, age, gender,
                heart_rate, systolic_bp, respiratory_rate, temperature,
                ph, pao2, apache_score, sofa_score, is_ventilated, is_on_rrt, hospital_expire_flag
            FROM dbo.mimic_sepsis_patient_state
            ORDER BY subject_id, stay_id, state_hour
            """)
            
            columns = [description[0] for description in cursor.description]
            print(f"[{datetime.now()}] 列名: {', '.join(columns)}\n")
            
            for row in cursor.fetchall():
                print(f"[{datetime.now()}] {row}")
        except Exception as e:
            print(f"[{datetime.now()}] 查询样本数据失败: {str(e)}")
        
        cursor.close()
        conn.close()
        print(f"\n[{datetime.now()}] 数据库连接已关闭")
        print(f"[{datetime.now()}] ========== 执行完成 ==========")
        return True
        
    except Exception as e:
        print(f"[{datetime.now()}] 错误: {str(e)}")
        return False

if __name__ == '__main__':
    print(f"[{datetime.now()}] ========== MIMIC-IV 脓毒症患者状态表生成 ==========")
    print(f"[{datetime.now()}] 服务器: {DATABASE_CONFIG['server']}")
    print(f"[{datetime.now()}] 数据库: {DATABASE_CONFIG['database']}")
    print(f"[{datetime.now()}] 脓毒症患者源表: {SEPSIS_CONFIG['source_table']}")
    print(f"[{datetime.now()}] 脓毒症患者统计:")
    print(f"[{datetime.now()}]   - 总脓毒症ICU住院记录: {SEPSIS_CONFIG['statistics']['total_sepsis_records']}")
    print(f"[{datetime.now()}]   - 脓毒症患者总数: {SEPSIS_CONFIG['statistics']['unique_sepsis_patients']}")
    print(f"[{datetime.now()}]   - 脓毒症患者死亡率: {SEPSIS_CONFIG['statistics']['mortality_rate']*100:.2f}%")
    print(f"[{datetime.now()}] ==========================================\n")
    
    SQL_FILE = 'mimic_sepsis_patient_state_table.sql'
    
    # 检查SQL文件是否存在
    if not os.path.exists(SQL_FILE):
        print(f"[{datetime.now()}] 错误: SQL文件不存在: {SQL_FILE}")
        sys.exit(1)
    
    # 执行SQL文件
    success = execute_sepsis_sql_file(SQL_FILE)
    
    if success:
        print(f"\n[{datetime.now()}] 脓毒症患者状态表生成成功！")
        sys.exit(0)
    else:
        print(f"\n[{datetime.now()}] 脓毒症患者状态表生成失败！")
        sys.exit(1)
