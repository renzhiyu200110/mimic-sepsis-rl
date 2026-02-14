#!/usr/bin/env python
# -*- coding: utf-8 -*-
import pyodbc

conn = pyodbc.connect('DRIVER={ODBC Driver 17 for SQL Server};SERVER=localhost;DATABASE=raw_MIMIC;Trusted_Connection=yes')
cursor = conn.cursor()

print('========== 检查数据可用性 ==========\n')

# 检查icustay_detail表
cursor.execute('SELECT COUNT(*) FROM Derived.icustay_detail')
count = cursor.fetchone()[0]
print(f'Derived.icustay_detail 记录数: {count}')

if count > 0:
    cursor.execute("""
    SELECT TOP 1 
        subject_id, stay_id, hadm_id, icu_intime, icu_outtime, 
        admission_age, gender, hospital_expire_flag
    FROM Derived.icustay_detail
    """)
    row = cursor.fetchone()
    print(f'样本记录: {row}')
    
    # 检查这个患者的生命体征数据
    subject_id = row[0]
    stay_id = row[1]
    
    cursor.execute(f"""
    SELECT COUNT(*) FROM Derived.measurement_vital_sign 
    WHERE subject_id = {subject_id} AND stay_id = {stay_id}
    """)
    vs_count = cursor.fetchone()[0]
    print(f'\n该患者的生命体征记录数: {vs_count}')
    
    if vs_count > 0:
        cursor.execute(f"""
        SELECT TOP 3 subject_id, stay_id, charttime, heart_rate, sbp, dbp
        FROM Derived.measurement_vital_sign 
        WHERE subject_id = {subject_id} AND stay_id = {stay_id}
        ORDER BY charttime
        """)
        print('生命体征样本:')
        for r in cursor.fetchall():
            print(f'  {r}')
    
    # 检查时间范围
    cursor.execute(f"""
    SELECT 
        icu_intime, icu_outtime,
        DATEDIFF(HOUR, icu_intime, icu_outtime) AS hours
    FROM Derived.icustay_detail
    WHERE subject_id = {subject_id} AND stay_id = {stay_id}
    """)
    row = cursor.fetchone()
    print(f'\nICU时间范围: {row}')

# 检查是否有符合条件的患者
cursor.execute("""
SELECT COUNT(*) FROM Derived.icustay_detail
WHERE DATEDIFF(HOUR, icu_intime, icu_outtime) >= 6
  AND admission_age >= 18 
  AND admission_age <= 120
""")
count = cursor.fetchone()[0]
print(f'\n符合条件的患者数 (ICU >= 6小时, 年龄18-120): {count}')

# 检查是否有符合条件的患者有生命体征数据
cursor.execute("""
SELECT COUNT(DISTINCT d.stay_id)
FROM Derived.icustay_detail d
INNER JOIN Derived.measurement_vital_sign vs ON d.stay_id = vs.stay_id
WHERE DATEDIFF(HOUR, d.icu_intime, d.icu_outtime) >= 6
  AND d.admission_age >= 18 
  AND d.admission_age <= 120
  AND vs.charttime >= d.icu_intime 
  AND vs.charttime <= d.icu_outtime
""")
count = cursor.fetchone()[0]
print(f'有生命体征数据的符合条件患者数: {count}')

conn.close()
