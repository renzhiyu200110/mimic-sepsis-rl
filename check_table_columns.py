#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""检查表的列名"""

import pyodbc

try:
    conn = pyodbc.connect('DRIVER={ODBC Driver 17 for SQL Server};SERVER=localhost;DATABASE=raw_MIMIC;Trusted_Connection=yes')
    cursor = conn.cursor()
    
    tables_to_check = [
        'Derived.measurement_vital_sign',
        'Derived.measurement_bg',
        'Derived.measurement_complete_blood_count',
        'Derived.measurement_chemistry',
        'Derived.measurement_gcs',
        'Derived.score_sofa',
        'Derived.score_apsiii',
        'Derived.treatment_ventilation',
        'Derived.treatment_rrt'
    ]
    
    for table_name in tables_to_check:
        print(f'\n{"="*80}')
        print(f'表: {table_name}')
        print(f'{"="*80}')
        
        try:
            cursor.execute(f"SELECT TOP 0 * FROM {table_name}")
            columns = [description[0] for description in cursor.description]
            for col in columns:
                print(f'  - {col}')
        except Exception as e:
            print(f'  错误: {str(e)}')
    
    conn.close()
    
except Exception as e:
    print(f'连接错误: {str(e)}')
