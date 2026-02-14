"""
MIMIC数据库分析器主控制器

集成所有分析组件，实现完整的数据库分析流程。
"""

import logging
from datetime import datetime
from typing import List, Dict, Any, Optional
from .interfaces import DatabaseAnalyzerInterface
from .models import DatabaseAnalysisResult, TableInfo, ColumnInfo
from .config import AppConfig
from .database_connection import DatabaseConnectionManager
from .table_analyzer import TableStructureAnalyzer
from .field_analyzer import FieldAnalyzer
from .medical_interpreter import MedicalTermInterpreter
from .data_statistics import DataStatisticsAnalyzer
from .document_generator import DocumentGenerator


class MimicDatabaseAnalyzer(DatabaseAnalyzerInterface):
    """MIMIC数据库分析器主控制器"""
    
    def __init__(self, config: AppConfig):
        """
        初始化数据库分析器
        
        Args:
            config: 应用程序配置
        """
        self.config = config
        self.logger = logging.getLogger(__name__)
        
        # 初始化组件
        self.db_manager = DatabaseConnectionManager(config.database)
        self.table_analyzer = TableStructureAnalyzer(self.db_manager)
        self.field_analyzer = FieldAnalyzer(self.db_manager)
        self.medical_interpreter = MedicalTermInterpreter()
        self.statistics_analyzer = DataStatisticsAnalyzer(self.db_manager)
        self.document_generator = DocumentGenerator()
        
        # 分析状态
        self.is_connected = False
        self.current_analysis = None
    
    def analyze_database(self, schema_name: str) -> DatabaseAnalysisResult:
        """
        分析整个数据库模式
        
        Args:
            schema_name: 数据库模式名
            
        Returns:
            DatabaseAnalysisResult: 分析结果
        """
        try:
            self.logger.info(f"开始分析数据库模式: {schema_name}")
            
            # 1. 建立数据库连接
            if not self._ensure_connection():
                raise ConnectionError("无法连接到数据库")
            
            # 2. 验证模式存在
            if not self._verify_schema(schema_name):
                raise ValueError(f"数据库模式 {schema_name} 不存在")
            
            # 3. 获取所有表
            table_names = self.table_analyzer.get_all_tables(schema_name)
            if not table_names:
                raise ValueError(f"模式 {schema_name} 中没有找到表")
            
            self.logger.info(f"找到 {len(table_names)} 个表")
            
            # 4. 分析每个表
            tables = []
            for i, table_name in enumerate(table_names, 1):
                self.logger.info(f"分析表 {i}/{len(table_names)}: {table_name}")
                
                try:
                    table_info = self.analyze_table(table_name, schema_name)
                    tables.append(table_info)
                except Exception as e:
                    self.logger.error(f"分析表 {table_name} 失败: {e}")
                    # 继续分析其他表
                    continue
            
            # 5. 收集汇总统计信息
            summary_stats = self._collect_summary_statistics(schema_name, tables)
            
            # 6. 创建分析结果
            analysis_result = DatabaseAnalysisResult(
                schema_name=schema_name,
                tables=tables,
                total_tables=len(tables),
                analysis_timestamp=datetime.now(),
                summary_statistics=summary_stats
            )
            
            self.current_analysis = analysis_result
            self.logger.info(f"数据库分析完成，共分析 {len(tables)} 个表")
            
            return analysis_result
            
        except Exception as e:
            self.logger.error(f"数据库分析失败: {e}")
            raise
        finally:
            self._cleanup_connection()
    
    def analyze_table(self, table_name: str, schema_name: str) -> TableInfo:
        """
        分析单个表
        
        Args:
            table_name: 表名
            schema_name: 数据库模式名
            
        Returns:
            TableInfo: 表信息
        """
        try:
            self.logger.debug(f"开始分析表: {schema_name}.{table_name}")
            
            # 1. 获取表基本信息
            table_info = self.table_analyzer.get_table_info(table_name, schema_name)
            
            # 2. 分析字段信息
            columns = self.field_analyzer.get_table_columns(table_name, schema_name)
            
            # 3. 增强字段信息（添加医疗含义和统计信息）
            enhanced_columns = []
            for column in columns:
                # 获取医疗含义
                if not column.medical_meaning:
                    column.medical_meaning = self.medical_interpreter.interpret_field_name(column.name)
                
                # 获取空值比例
                if column.null_percentage == 0.0:
                    column.null_percentage = self.statistics_analyzer.get_null_percentage(
                        table_name, column.name, schema_name
                    )
                
                enhanced_columns.append(column)
            
            # 4. 获取约束和索引信息
            constraints = self.field_analyzer.get_constraints(table_name, schema_name)
            indexes = self.field_analyzer.get_indexes(table_name, schema_name)
            
            # 5. 增强表信息
            if not table_info.medical_purpose:
                table_info.medical_purpose = self.medical_interpreter.interpret_table_name(table_name)
            
            # 6. 更新表信息
            table_info.columns = enhanced_columns
            table_info.constraints = constraints
            table_info.indexes = indexes
            
            self.logger.debug(f"表 {table_name} 分析完成")
            return table_info
            
        except Exception as e:
            self.logger.error(f"分析表 {table_name} 失败: {e}")
            raise
    
    def generate_report(self, analysis_result: DatabaseAnalysisResult, output_path: str) -> bool:
        """
        生成分析报告
        
        Args:
            analysis_result: 分析结果
            output_path: 输出文件路径
            
        Returns:
            bool: 生成是否成功
        """
        try:
            self.logger.info(f"生成分析报告: {output_path}")
            
            # 生成Markdown文档
            document_content = self.document_generator.generate_markdown_document(analysis_result)
            
            # 保存文档
            success = self.document_generator.save_document(document_content, output_path)
            
            if success:
                self.logger.info(f"报告已生成: {output_path}")
            else:
                self.logger.error("报告生成失败")
            
            return success
            
        except Exception as e:
            self.logger.error(f"生成报告失败: {e}")
            return False
    
    def run_full_analysis(self, schema_name: str, output_path: Optional[str] = None) -> DatabaseAnalysisResult:
        """
        运行完整的分析流程
        
        Args:
            schema_name: 数据库模式名
            output_path: 输出文件路径（可选）
            
        Returns:
            DatabaseAnalysisResult: 分析结果
        """
        try:
            self.logger.info("开始完整的数据库分析流程")
            
            # 1. 分析数据库
            analysis_result = self.analyze_database(schema_name)
            
            # 2. 生成报告（如果指定了输出路径）
            if output_path:
                self.generate_report(analysis_result, output_path)
            
            self.logger.info("完整分析流程完成")
            return analysis_result
            
        except Exception as e:
            self.logger.error(f"完整分析流程失败: {e}")
            raise
    
    def get_analysis_progress(self) -> Dict[str, Any]:
        """
        获取分析进度信息
        
        Returns:
            Dict[str, Any]: 进度信息
        """
        if not self.current_analysis:
            return {
                'status': 'not_started',
                'progress': 0,
                'message': '分析尚未开始'
            }
        
        return {
            'status': 'completed',
            'progress': 100,
            'message': f'已完成 {len(self.current_analysis.tables)} 个表的分析',
            'tables_analyzed': len(self.current_analysis.tables),
            'total_tables': self.current_analysis.total_tables
        }
    
    def _ensure_connection(self) -> bool:
        """确保数据库连接"""
        try:
            if not self.is_connected:
                self.is_connected = self.db_manager.connect_to_database()
            return self.is_connected
        except Exception as e:
            self.logger.error(f"建立数据库连接失败: {e}")
            return False
    
    def _verify_schema(self, schema_name: str) -> bool:
        """验证数据库模式是否存在"""
        try:
            if schema_name == self.config.database.schema:
                # 对于配置的模式，假设存在
                return True
            
            # 实际实现中应该通过数据库查询验证
            return True
        except Exception as e:
            self.logger.error(f"验证模式失败: {e}")
            return False
    
    def _collect_summary_statistics(self, schema_name: str, tables: List[TableInfo]) -> Dict[str, Any]:
        """收集汇总统计信息"""
        try:
            total_records = sum(table.row_count for table in tables)
            total_size = sum(table.size_mb for table in tables)
            
            # 按类别分组表
            table_categories = self._categorize_tables(tables)
            
            # 数据质量统计
            quality_stats = self._calculate_quality_statistics(tables)
            
            return {
                'total_records': total_records,
                'total_size_mb': total_size,
                'table_categories': table_categories,
                'quality_statistics': quality_stats,
                'largest_table': max(tables, key=lambda t: t.row_count).name if tables else None,
                'smallest_table': min(tables, key=lambda t: t.row_count).name if tables else None,
                'analysis_date': datetime.now().isoformat()
            }
        except Exception as e:
            self.logger.error(f"收集统计信息失败: {e}")
            return {}
    
    def _categorize_tables(self, tables: List[TableInfo]) -> Dict[str, int]:
        """按类别分组表"""
        categories = {
            'first_day_tables': 0,
            'time_series_tables': 0,
            'lab_result_tables': 0,
            'scoring_tables': 0,
            'demographic_tables': 0,
            'treatment_tables': 0,
            'other_tables': 0
        }
        
        for table in tables:
            name = table.name.lower()
            
            if name.startswith('first_day_'):
                categories['first_day_tables'] += 1
            elif name in ['vitalsign', 'urine_output', 'gcs', 'sofa', 'bg']:
                categories['time_series_tables'] += 1
            elif name in ['chemistry', 'complete_blood_count', 'coagulation', 'blood_differential']:
                categories['lab_result_tables'] += 1
            elif name in ['sofa', 'gcs', 'sepsis3', 'kdigo_stages']:
                categories['scoring_tables'] += 1
            elif name in ['icustay_detail', 'age', 'height']:
                categories['demographic_tables'] += 1
            elif name in ['rrt', 'ventilation', 'norepinephrine']:
                categories['treatment_tables'] += 1
            else:
                categories['other_tables'] += 1
        
        return categories
    
    def _calculate_quality_statistics(self, tables: List[TableInfo]) -> Dict[str, Any]:
        """计算数据质量统计"""
        if not tables:
            return {}
        
        # 计算平均空值比例
        all_null_percentages = []
        for table in tables:
            for column in table.columns:
                all_null_percentages.append(column.null_percentage)
        
        avg_null_percentage = sum(all_null_percentages) / len(all_null_percentages) if all_null_percentages else 0
        
        # 识别高质量和低质量的表
        high_quality_tables = [t.name for t in tables if self._calculate_table_quality_score(t) > 90]
        low_quality_tables = [t.name for t in tables if self._calculate_table_quality_score(t) < 70]
        
        return {
            'average_null_percentage': round(avg_null_percentage, 2),
            'high_quality_tables': high_quality_tables,
            'low_quality_tables': low_quality_tables,
            'total_columns': sum(len(t.columns) for t in tables)
        }
    
    def _calculate_table_quality_score(self, table: TableInfo) -> float:
        """计算表的质量分数"""
        if not table.columns:
            return 50.0
        
        # 基于空值比例计算质量分数
        null_percentages = [col.null_percentage for col in table.columns]
        avg_null_percentage = sum(null_percentages) / len(null_percentages)
        
        # 质量分数 = 100 - 平均空值比例
        quality_score = max(0, 100 - avg_null_percentage)
        
        return quality_score
    
    def _cleanup_connection(self):
        """清理数据库连接"""
        try:
            if self.is_connected:
                self.db_manager.close_connection()
                self.is_connected = False
        except Exception as e:
            self.logger.error(f"清理连接失败: {e}")


class AnalysisProgressTracker:
    """分析进度跟踪器"""
    
    def __init__(self):
        self.current_step = ""
        self.total_steps = 0
        self.completed_steps = 0
        self.start_time = None
        self.errors = []
    
    def start_analysis(self, total_steps: int):
        """开始分析"""
        self.total_steps = total_steps
        self.completed_steps = 0
        self.start_time = datetime.now()
        self.errors = []
    
    def update_step(self, step_name: str):
        """更新当前步骤"""
        self.current_step = step_name
        self.completed_steps += 1
    
    def add_error(self, error_message: str):
        """添加错误信息"""
        self.errors.append({
            'timestamp': datetime.now(),
            'message': error_message,
            'step': self.current_step
        })
    
    def get_progress(self) -> Dict[str, Any]:
        """获取进度信息"""
        if self.total_steps == 0:
            progress_percentage = 0
        else:
            progress_percentage = (self.completed_steps / self.total_steps) * 100
        
        elapsed_time = None
        if self.start_time:
            elapsed_time = (datetime.now() - self.start_time).total_seconds()
        
        return {
            'current_step': self.current_step,
            'progress_percentage': round(progress_percentage, 1),
            'completed_steps': self.completed_steps,
            'total_steps': self.total_steps,
            'elapsed_time_seconds': elapsed_time,
            'errors_count': len(self.errors),
            'errors': self.errors[-5:]  # 最近5个错误
        }