#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""检查MIMIC数据库结构"""

import pyodbc

try:
    conn = pyodbc.connect('DRIVER={ODBC Driver 17 for SQL Server};SERVER=localhost;DATABASE=raw_MIMIC;Trusted_Connection=yes')
    cursor = conn.cursor()
    
    # 获取所有表
    cursor.execute("SELECT TABLE_SCHEMA, TABLE_NAME FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_TYPE='BASE TABLE' ORDER BY TABLE_SCHEMA, TABLE_NAME")
    
    print('数据库中的表:')
    print('=' * 80)
    current_schema = None
    for row in cursor.fetchall():
        schema, table = row
        if schema != current_schema:
            print(f'\n[{schema}]')
            current_schema = schema
        print(f'  - {table}')
    
    # 检查特定的表
    print('\n' + '=' * 80)
    print('检查关键表是否存在:')
    print('=' * 80)
    
    key_tables = [
        'icustay_detail', 'vitalsign', 'bg', 'complete_blood_count', 
        'chemistry', 'apsiii', 'gcs', 'sofa', 'ventilation', 'rrt'
    ]
    
    for table_name in key_tables:
        cursor.execute(f"SELECT COUNT(*) FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME='{table_name}'")
        exists = cursor.fetchone()[0] > 0
        status = '✓ 存在' if exists else '✗ 不存在'
        print(f'{table_name}: {status}')
    
    conn.close()
    
except Exception as e:
    print(f'错误: {str(e)}')
