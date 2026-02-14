#!/usr/bin/env python
# -*- coding: utf-8 -*-
import pyodbc

conn = pyodbc.connect('DRIVER={ODBC Driver 17 for SQL Server};SERVER=localhost;DATABASE=raw_MIMIC;Trusted_Connection=yes')
cursor = conn.cursor()

# 查询icustay_detail表的列
cursor.execute("""
SELECT COLUMN_NAME 
FROM INFORMATION_SCHEMA.COLUMNS 
WHERE TABLE_SCHEMA = 'Derived' AND TABLE_NAME = 'icustay_detail'
ORDER BY ORDINAL_POSITION
""")

print('icustay_detail 表的列:')
for row in cursor.fetchall():
    print(f'  - {row[0]}')

# 查询一些样本数据
cursor.execute('SELECT TOP 3 subject_id, stay_id, hadm_id, icu_intime, icu_outtime FROM Derived.icustay_detail')
print('\n样本数据:')
for row in cursor.fetchall():
    print(f'  {row}')

# 检查vital_sign表中是否有数据
cursor.execute('SELECT COUNT(*) FROM Derived.measurement_vital_sign')
print(f'\nmeasurement_vital_sign 记录数: {cursor.fetchone()[0]}')

# 检查vital_sign表中的stay_id是否有值
cursor.execute('SELECT COUNT(DISTINCT stay_id) FROM Derived.measurement_vital_sign')
print(f'measurement_vital_sign 不同的stay_id数: {cursor.fetchone()[0]}')

# 检查icustay_detail中的数据
cursor.execute('SELECT COUNT(*) FROM Derived.icustay_detail')
print(f'\nicustay_detail 记录数: {cursor.fetchone()[0]}')

# 检查是否有匹配的stay_id
cursor.execute("""
SELECT COUNT(*) 
FROM Derived.icustay_detail d
INNER JOIN Derived.measurement_vital_sign vs ON d.stay_id = vs.stay_id
""")
print(f'匹配的记录数 (icustay_detail JOIN vital_sign): {cursor.fetchone()[0]}')

conn.close()
