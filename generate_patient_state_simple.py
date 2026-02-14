#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""
简化版的MIMIC患者状态表生成脚本
分步执行，避免复杂的JOIN操作
"""

import pyodbc
import sys
from datetime import datetime

def execute_step(cursor, step_name, sql_statement):
    """执行单个步骤"""
    try:
        print(f"[{datetime.now()}] 执行: {step_name}")
        cursor.execute(sql_statement)
        cursor.commit()
        print(f"[{datetime.now()}] ✓ {step_name} 完成")
        return True
    except Exception as e:
        print(f"[{datetime.now()}] ✗ {step_name} 失败: {str(e)}")
        cursor.rollback()
        return False

def main():
    try:
        # 连接到SQL Server
        connection_string = (
            'DRIVER={ODBC Driver 17 for SQL Server};'
            'SERVER=localhost;'
            'DATABASE=raw_MIMIC;'
            'Trusted_Connection=yes'
        )
        
        print(f"[{datetime.now()}] 正在连接到 SQL Server...")
        conn = pyodbc.connect(connection_string)
        cursor = conn.cursor()
        print(f"[{datetime.now()}] 连接成功！\n")
        
        # 步骤1：删除旧表
        print(f"[{datetime.now()}] ========== 步骤1: 删除旧表 ==========")
        execute_step(cursor, "删除旧表", """
        IF OBJECT_ID('dbo.mimic_patient_state', 'U') IS NOT NULL
            DROP TABLE dbo.mimic_patient_state;
        """)
        
        # 步骤2：创建表
        print(f"\n[{datetime.now()}] ========== 步骤2: 创建表 ==========")
        execute_step(cursor, "创建表", """
        CREATE TABLE dbo.mimic_patient_state (
            subject_id INT NOT NULL,
            stay_id INT NOT NULL,
            state_hour INT NOT NULL,
            state_time DATETIME NOT NULL,
            age INT,
            gender VARCHAR(10),
            heart_rate FLOAT,
            systolic_bp FLOAT,
            diastolic_bp FLOAT,
            mean_bp FLOAT,
            respiratory_rate FLOAT,
            temperature FLOAT,
            spo2 FLOAT,
            ph FLOAT,
            pao2 FLOAT,
            paco2 FLOAT,
            fio2 FLOAT,
            pao2_fio2_ratio FLOAT,
            wbc FLOAT,
            hemoglobin FLOAT,
            platelet FLOAT,
            sodium FLOAT,
            potassium FLOAT,
            chloride FLOAT,
            bicarbonate FLOAT,
            creatinine FLOAT,
            bun FLOAT,
            bilirubin FLOAT,
            albumin FLOAT,
            lactate FLOAT,
            apache_score INT,
            gcs_score INT,
            sofa_score INT,
            is_ventilated INT,
            is_on_rrt INT,
            hospital_expire_flag INT,
            icu_los_days FLOAT,
            PRIMARY KEY (subject_id, stay_id, state_hour)
        );
        """)
        
        # 步骤3：插入生命体征数据（聚合每小时）
        print(f"\n[{datetime.now()}] ========== 步骤3: 插入生命体征数据 ==========")
        execute_step(cursor, "插入生命体征数据", """
        INSERT INTO dbo.mimic_patient_state (
            subject_id, stay_id, state_hour, state_time, age, gender,
            heart_rate, systolic_bp, diastolic_bp, mean_bp, 
            respiratory_rate, temperature, spo2,
            hospital_expire_flag, icu_los_days
        )
        SELECT 
            d.subject_id,
            d.stay_id,
            DATEDIFF(HOUR, d.icu_intime, vs_agg.state_time) AS state_hour,
            vs_agg.state_time,
            d.admission_age,
            d.gender,
            vs_agg.avg_heart_rate,
            vs_agg.avg_sbp,
            vs_agg.avg_dbp,
            vs_agg.avg_mbp,
            vs_agg.avg_resp_rate,
            vs_agg.avg_temperature,
            vs_agg.avg_spo2,
            d.hospital_expire_flag,
            d.los_icu
        FROM Derived.icustay_detail d
        INNER JOIN (
            SELECT 
                subject_id,
                stay_id,
                DATEADD(HOUR, DATEDIFF(HOUR, 0, charttime), 0) AS state_time,
                AVG(CAST(heart_rate AS FLOAT)) AS avg_heart_rate,
                AVG(CAST(sbp AS FLOAT)) AS avg_sbp,
                AVG(CAST(dbp AS FLOAT)) AS avg_dbp,
                AVG(CAST(mbp AS FLOAT)) AS avg_mbp,
                AVG(CAST(resp_rate AS FLOAT)) AS avg_resp_rate,
                AVG(CAST(temperature AS FLOAT)) AS avg_temperature,
                AVG(CAST(spo2 AS FLOAT)) AS avg_spo2
            FROM Derived.measurement_vital_sign
            GROUP BY subject_id, stay_id, DATEADD(HOUR, DATEDIFF(HOUR, 0, charttime), 0)
        ) vs_agg ON d.stay_id = vs_agg.stay_id
            AND vs_agg.state_time >= d.icu_intime 
            AND vs_agg.state_time <= d.icu_outtime
        WHERE DATEDIFF(HOUR, d.icu_intime, d.icu_outtime) >= 6;
        """)
        
        # 查询记录数
        cursor.execute("SELECT COUNT(*) FROM dbo.mimic_patient_state")
        count = cursor.fetchone()[0]
        print(f"[{datetime.now()}] 当前记录数: {count}")
        
        if count == 0:
            print(f"[{datetime.now()}] ⚠ 警告: 没有插入任何记录！")
            print(f"[{datetime.now()}] 检查数据可用性...")
            
            cursor.execute("""
            SELECT COUNT(*) FROM Derived.icustay_detail
            WHERE DATEDIFF(HOUR, icu_intime, icu_outtime) >= 6
            """)
            valid_patients = cursor.fetchone()[0]
            print(f"[{datetime.now()}] 符合条件的患者数: {valid_patients}")
            
            cursor.execute("""
            SELECT COUNT(*) FROM Derived.measurement_vital_sign
            """)
            vital_records = cursor.fetchone()[0]
            print(f"[{datetime.now()}] 生命体征记录数: {vital_records}")
            
            conn.close()
            return False
        
        # 步骤4：添加血气分析数据
        print(f"\n[{datetime.now()}] ========== 步骤4: 添加血气分析数据 ==========")
        execute_step(cursor, "添加血气分析数据", """
        UPDATE ps
        SET 
            ph = bg_agg.avg_ph,
            pao2 = bg_agg.avg_pao2,
            paco2 = bg_agg.avg_paco2,
            fio2 = bg_agg.avg_fio2,
            pao2_fio2_ratio = bg_agg.avg_pao2fio2ratio,
            lactate = bg_agg.avg_lactate
        FROM dbo.mimic_patient_state ps
        INNER JOIN Derived.icustay_detail d ON ps.subject_id = d.subject_id AND ps.stay_id = d.stay_id
        INNER JOIN (
            SELECT 
                hadm_id,
                DATEADD(HOUR, DATEDIFF(HOUR, 0, charttime), 0) AS state_time,
                AVG(CAST(ph AS FLOAT)) AS avg_ph,
                AVG(CAST(po2 AS FLOAT)) AS avg_pao2,
                AVG(CAST(pco2 AS FLOAT)) AS avg_paco2,
                AVG(CAST(fio2 AS FLOAT)) AS avg_fio2,
                AVG(CAST(pao2fio2ratio AS FLOAT)) AS avg_pao2fio2ratio,
                AVG(CAST(lactate AS FLOAT)) AS avg_lactate
            FROM Derived.measurement_bg
            WHERE po2 IS NOT NULL
            GROUP BY hadm_id, DATEADD(HOUR, DATEDIFF(HOUR, 0, charttime), 0)
        ) bg_agg ON d.hadm_id = bg_agg.hadm_id AND ps.state_time = bg_agg.state_time;
        """)
        
        # 步骤5：添加血常规数据
        print(f"\n[{datetime.now()}] ========== 步骤5: 添加血常规数据 ==========")
        execute_step(cursor, "添加血常规数据", """
        UPDATE ps
        SET 
            wbc = cbc_agg.avg_wbc,
            hemoglobin = cbc_agg.avg_hemoglobin,
            platelet = cbc_agg.avg_platelet
        FROM dbo.mimic_patient_state ps
        INNER JOIN Derived.icustay_detail d ON ps.subject_id = d.subject_id AND ps.stay_id = d.stay_id
        INNER JOIN (
            SELECT 
                hadm_id,
                DATEADD(HOUR, DATEDIFF(HOUR, 0, charttime), 0) AS state_time,
                AVG(CAST(wbc AS FLOAT)) AS avg_wbc,
                AVG(CAST(hemoglobin AS FLOAT)) AS avg_hemoglobin,
                AVG(CAST(platelet AS FLOAT)) AS avg_platelet
            FROM Derived.measurement_complete_blood_count
            WHERE wbc IS NOT NULL
            GROUP BY hadm_id, DATEADD(HOUR, DATEDIFF(HOUR, 0, charttime), 0)
        ) cbc_agg ON d.hadm_id = cbc_agg.hadm_id AND ps.state_time = cbc_agg.state_time;
        """)
        
        # 步骤6：添加电解质和肾功能数据
        print(f"\n[{datetime.now()}] ========== 步骤6: 添加电解质和肾功能数据 ==========")
        execute_step(cursor, "添加电解质和肾功能数据", """
        UPDATE ps
        SET 
            sodium = ch_agg.avg_sodium,
            potassium = ch_agg.avg_potassium,
            chloride = ch_agg.avg_chloride,
            bicarbonate = ch_agg.avg_bicarbonate,
            creatinine = ch_agg.avg_creatinine,
            bun = ch_agg.avg_bun,
            albumin = ch_agg.avg_albumin
        FROM dbo.mimic_patient_state ps
        INNER JOIN Derived.icustay_detail d ON ps.subject_id = d.subject_id AND ps.stay_id = d.stay_id
        INNER JOIN (
            SELECT 
                hadm_id,
                DATEADD(HOUR, DATEDIFF(HOUR, 0, charttime), 0) AS state_time,
                AVG(CAST(sodium AS FLOAT)) AS avg_sodium,
                AVG(CAST(potassium AS FLOAT)) AS avg_potassium,
                AVG(CAST(chloride AS FLOAT)) AS avg_chloride,
                AVG(CAST(bicarbonate AS FLOAT)) AS avg_bicarbonate,
                AVG(CAST(creatinine AS FLOAT)) AS avg_creatinine,
                AVG(CAST(bun AS FLOAT)) AS avg_bun,
                AVG(CAST(albumin AS FLOAT)) AS avg_albumin
            FROM Derived.measurement_chemistry
            WHERE sodium IS NOT NULL
            GROUP BY hadm_id, DATEADD(HOUR, DATEDIFF(HOUR, 0, charttime), 0)
        ) ch_agg ON d.hadm_id = ch_agg.hadm_id AND ps.state_time = ch_agg.state_time;
        """)
        
        # 步骤7：添加临床评分数据
        print(f"\n[{datetime.now()}] ========== 步骤7: 添加临床评分数据 ==========")
        execute_step(cursor, "添加临床评分数据", """
        UPDATE ps
        SET 
            apache_score = ap.apsiii,
            sofa_score = sf.sofa_24hours
        FROM dbo.mimic_patient_state ps
        INNER JOIN Derived.score_apsiii ap ON ps.stay_id = ap.stay_id
        LEFT JOIN Derived.score_sofa sf ON ps.stay_id = sf.stay_id;
        """)
        
        # 步骤8：添加治疗干预标志
        print(f"\n[{datetime.now()}] ========== 步骤8: 添加治疗干预标志 ==========")
        execute_step(cursor, "添加治疗干预标志", """
        UPDATE ps
        SET 
            is_ventilated = CASE 
                WHEN EXISTS (
                    SELECT 1 FROM Derived.treatment_ventilation vent 
                    WHERE vent.stay_id = ps.stay_id 
                    AND vent.starttime <= ps.state_time 
                    AND (vent.endtime IS NULL OR vent.endtime >= ps.state_time)
                ) THEN 1 
                ELSE 0 
            END,
            is_on_rrt = CASE 
                WHEN EXISTS (
                    SELECT 1 FROM Derived.treatment_rrt rrt 
                    WHERE rrt.stay_id = ps.stay_id 
                    AND ABS(DATEDIFF(MINUTE, ps.state_time, rrt.charttime)) <= 120
                ) THEN 1 
                ELSE 0 
            END
        FROM dbo.mimic_patient_state ps;
        """)
        
        # 步骤9：处理缺失值
        print(f"\n[{datetime.now()}] ========== 步骤9: 处理缺失值 ==========")
        execute_step(cursor, "处理缺失值", """
        WITH patient_means AS (
            SELECT 
                subject_id,
                stay_id,
                AVG(CAST(heart_rate AS FLOAT)) AS avg_hr,
                AVG(CAST(systolic_bp AS FLOAT)) AS avg_sbp,
                AVG(CAST(diastolic_bp AS FLOAT)) AS avg_dbp,
                AVG(CAST(mean_bp AS FLOAT)) AS avg_map,
                AVG(CAST(respiratory_rate AS FLOAT)) AS avg_rr,
                AVG(CAST(temperature AS FLOAT)) AS avg_temp,
                AVG(CAST(spo2 AS FLOAT)) AS avg_spo2,
                AVG(CAST(ph AS FLOAT)) AS avg_ph,
                AVG(CAST(pao2 AS FLOAT)) AS avg_pao2,
                AVG(CAST(paco2 AS FLOAT)) AS avg_paco2,
                AVG(CAST(fio2 AS FLOAT)) AS avg_fio2,
                AVG(CAST(wbc AS FLOAT)) AS avg_wbc,
                AVG(CAST(hemoglobin AS FLOAT)) AS avg_hgb,
                AVG(CAST(platelet AS FLOAT)) AS avg_plt,
                AVG(CAST(sodium AS FLOAT)) AS avg_na,
                AVG(CAST(potassium AS FLOAT)) AS avg_k,
                AVG(CAST(chloride AS FLOAT)) AS avg_cl,
                AVG(CAST(bicarbonate AS FLOAT)) AS avg_hco3,
                AVG(CAST(creatinine AS FLOAT)) AS avg_creat,
                AVG(CAST(bun AS FLOAT)) AS avg_bun,
                AVG(CAST(albumin AS FLOAT)) AS avg_alb,
                AVG(CAST(lactate AS FLOAT)) AS avg_lac
            FROM dbo.mimic_patient_state
            GROUP BY subject_id, stay_id
        )
        UPDATE ps
        SET 
            heart_rate = ISNULL(ps.heart_rate, pm.avg_hr),
            systolic_bp = ISNULL(ps.systolic_bp, pm.avg_sbp),
            diastolic_bp = ISNULL(ps.diastolic_bp, pm.avg_dbp),
            mean_bp = ISNULL(ps.mean_bp, pm.avg_map),
            respiratory_rate = ISNULL(ps.respiratory_rate, pm.avg_rr),
            temperature = ISNULL(ps.temperature, pm.avg_temp),
            spo2 = ISNULL(ps.spo2, pm.avg_spo2),
            ph = ISNULL(ps.ph, pm.avg_ph),
            pao2 = ISNULL(ps.pao2, pm.avg_pao2),
            paco2 = ISNULL(ps.paco2, pm.avg_paco2),
            fio2 = ISNULL(ps.fio2, pm.avg_fio2),
            wbc = ISNULL(ps.wbc, pm.avg_wbc),
            hemoglobin = ISNULL(ps.hemoglobin, pm.avg_hgb),
            platelet = ISNULL(ps.platelet, pm.avg_plt),
            sodium = ISNULL(ps.sodium, pm.avg_na),
            potassium = ISNULL(ps.potassium, pm.avg_k),
            chloride = ISNULL(ps.chloride, pm.avg_cl),
            bicarbonate = ISNULL(ps.bicarbonate, pm.avg_hco3),
            creatinine = ISNULL(ps.creatinine, pm.avg_creat),
            bun = ISNULL(ps.bun, pm.avg_bun),
            albumin = ISNULL(ps.albumin, pm.avg_alb),
            lactate = ISNULL(ps.lactate, pm.avg_lac)
        FROM dbo.mimic_patient_state ps
        INNER JOIN patient_means pm ON ps.subject_id = pm.subject_id AND ps.stay_id = pm.stay_id;
        """)
        
        # 步骤10：创建索引
        print(f"\n[{datetime.now()}] ========== 步骤10: 创建索引 ==========")
        execute_step(cursor, "创建索引", """
        CREATE INDEX idx_subject_stay ON dbo.mimic_patient_state(subject_id, stay_id);
        CREATE INDEX idx_state_time ON dbo.mimic_patient_state(state_time);
        CREATE INDEX idx_state_hour ON dbo.mimic_patient_state(state_hour);
        """)
        
        # 步骤11：数据质量验证
        print(f"\n[{datetime.now()}] ========== 步骤11: 数据质量验证 ==========")
        cursor.execute("""
        SELECT 
            '总记录数' AS metric,
            COUNT(*) AS value
        FROM dbo.mimic_patient_state
        UNION ALL
        SELECT 
            '患者数',
            COUNT(DISTINCT subject_id)
        FROM dbo.mimic_patient_state
        UNION ALL
        SELECT 
            'ICU住院数',
            COUNT(DISTINCT stay_id)
        FROM dbo.mimic_patient_state
        UNION ALL
        SELECT 
            '平均每个患者的记录数',
            ROUND(CAST(COUNT(*) AS FLOAT) / NULLIF(COUNT(DISTINCT subject_id), 0), 2)
        FROM dbo.mimic_patient_state
        UNION ALL
        SELECT 
            '生命体征缺失比例 (%)',
            ROUND(100.0 * SUM(CASE WHEN heart_rate IS NULL THEN 1 ELSE 0 END) / NULLIF(COUNT(*), 0), 2)
        FROM dbo.mimic_patient_state
        UNION ALL
        SELECT 
            '血气分析缺失比例 (%)',
            ROUND(100.0 * SUM(CASE WHEN ph IS NULL THEN 1 ELSE 0 END) / NULLIF(COUNT(*), 0), 2)
        FROM dbo.mimic_patient_state
        """)
        
        print(f"[{datetime.now()}] 数据质量统计:")
        for row in cursor.fetchall():
            print(f"  {row[0]}: {row[1]}")
        
        # 步骤12：显示样本数据
        print(f"\n[{datetime.now()}] ========== 步骤12: 样本数据 ==========")
        cursor.execute("""
        SELECT TOP 5 
            subject_id, stay_id, state_hour, age, gender,
            heart_rate, systolic_bp, respiratory_rate, temperature,
            ph, pao2, apache_score, sofa_score,
            is_ventilated, is_on_rrt
        FROM dbo.mimic_patient_state
        ORDER BY subject_id, stay_id, state_hour
        """)
        
        print(f"[{datetime.now()}] 样本数据:")
        for row in cursor.fetchall():
            print(f"  {row}")
        
        conn.close()
        print(f"\n[{datetime.now()}] ========== 执行完成 ==========")
        return True
        
    except Exception as e:
        print(f"[{datetime.now()}] 错误: {str(e)}")
        return False

if __name__ == '__main__':
    success = main()
    sys.exit(0 if success else 1)
