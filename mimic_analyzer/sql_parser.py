"""
SQL解析器模块

负责解析MIMIC-IV概念脚本中的SQL语句，提取表创建逻辑和字段计算信息。
"""

import logging
import re
import os
from typing import Dict, List, Optional, Tuple
from dataclasses import dataclass
from .interfaces import SQLParserInterface


@dataclass
class FieldCalculation:
    """字段计算信息"""
    field_name: str
    calculation_type: str  # direct, computed, aggregated, case_when
    source_fields: List[str]
    calculation_logic: str
    transformation_steps: List[str]
    alias_name: Optional[str] = None


@dataclass
class JoinInfo:
    """JOIN关系信息"""
    join_type: str  # INNER, LEFT, RIGHT, FULL
    table_name: str
    join_condition: str
    alias: Optional[str] = None


@dataclass
class FilterCondition:
    """过滤条件信息"""
    condition_type: str  # WHERE, HAVING
    condition_logic: str
    affected_fields: List[str]


@dataclass
class AggregationInfo:
    """聚合信息"""
    function_name: str  # COUNT, SUM, AVG, MAX, MIN, etc.
    target_field: str
    group_by_fields: List[str]
    result_field: str


@dataclass
class TableCreationInfo:
    """表创建信息"""
    table_name: str
    creation_type: str  # VIEW or TABLE
    sql_content: str
    source_tables: List[str]
    field_calculations: List[FieldCalculation]
    join_logic: List[JoinInfo]
    filter_conditions: List[FilterCondition]
    aggregation_logic: List[AggregationInfo]


@dataclass
class SQLAnalysisResult:
    """SQL分析结果"""
    file_path: str
    table_creation_info: TableCreationInfo
    parsing_errors: List[str]
    parsing_warnings: List[str]
    complexity_score: int


class SQLParser(SQLParserInterface):
    """SQL解析器实现"""
    
    def __init__(self):
        """初始化SQL解析器"""
        self.logger = logging.getLogger(__name__)
        self._init_sql_patterns()
    
    def parse_sql_file(self, file_path: str) -> SQLAnalysisResult:
        """
        解析SQL文件
        
        Args:
            file_path: SQL文件路径
            
        Returns:
            SQLAnalysisResult: SQL分析结果
        """
        try:
            # 读取SQL文件内容
            with open(file_path, 'r', encoding='utf-8') as f:
                sql_content = f.read()
            
            # 预处理SQL内容
            processed_sql = self._preprocess_sql(sql_content)
            
            # 提取表创建逻辑
            table_info = self.extract_table_creation_logic(processed_sql)
            
            # 计算复杂度评分
            complexity_score = self._calculate_complexity_score(table_info)
            
            return SQLAnalysisResult(
                file_path=file_path,
                table_creation_info=table_info,
                parsing_errors=[],
                parsing_warnings=[],
                complexity_score=complexity_score
            )
            
        except Exception as e:
            self.logger.error(f"解析SQL文件失败 {file_path}: {e}")
            return SQLAnalysisResult(
                file_path=file_path,
                table_creation_info=TableCreationInfo(
                    table_name="",
                    creation_type="",
                    sql_content="",
                    source_tables=[],
                    field_calculations=[],
                    join_logic=[],
                    filter_conditions=[],
                    aggregation_logic=[]
                ),
                parsing_errors=[str(e)],
                parsing_warnings=[],
                complexity_score=0
            )
    
    def extract_table_creation_logic(self, sql_content: str) -> TableCreationInfo:
        """
        提取表创建逻辑
        
        Args:
            sql_content: SQL内容
            
        Returns:
            TableCreationInfo: 表创建信息
        """
        try:
            # 识别CREATE语句类型和表名
            creation_type, table_name = self._extract_create_statement(sql_content)
            
            # 提取SELECT部分
            select_part = self._extract_select_part(sql_content)
            
            # 分析字段计算
            field_calculations = self.analyze_field_calculations(select_part)
            
            # 识别源表
            source_tables = self.identify_source_tables(sql_content)
            
            # 分析JOIN逻辑
            join_logic = self._analyze_join_logic(sql_content)
            
            # 分析过滤条件
            filter_conditions = self._analyze_filter_conditions(sql_content)
            
            # 分析聚合逻辑
            aggregation_logic = self._analyze_aggregation_logic(select_part)
            
            return TableCreationInfo(
                table_name=table_name,
                creation_type=creation_type,
                sql_content=sql_content,
                source_tables=source_tables,
                field_calculations=field_calculations,
                join_logic=join_logic,
                filter_conditions=filter_conditions,
                aggregation_logic=aggregation_logic
            )
            
        except Exception as e:
            self.logger.error(f"提取表创建逻辑失败: {e}")
            raise
    
    def analyze_field_calculations(self, sql_content: str) -> List[FieldCalculation]:
        """
        分析字段计算逻辑
        
        Args:
            sql_content: SQL内容
            
        Returns:
            List[FieldCalculation]: 字段计算列表
        """
        calculations = []
        
        try:
            # 提取SELECT子句中的字段
            select_fields = self._extract_select_fields(sql_content)
            
            for field_expr in select_fields:
                calculation = self._analyze_single_field_calculation(field_expr)
                if calculation:
                    calculations.append(calculation)
            
            return calculations
            
        except Exception as e:
            self.logger.error(f"分析字段计算失败: {e}")
            return calculations
    
    def identify_source_tables(self, sql_content: str) -> List[str]:
        """
        识别源表
        
        Args:
            sql_content: SQL内容
            
        Returns:
            List[str]: 源表列表
        """
        source_tables = []
        
        try:
            # 从FROM子句提取主表
            from_tables = self._extract_from_tables(sql_content)
            source_tables.extend(from_tables)
            
            # 从JOIN子句提取关联表
            join_tables = self._extract_join_tables(sql_content)
            source_tables.extend(join_tables)
            
            # 从子查询提取表
            subquery_tables = self._extract_subquery_tables(sql_content)
            source_tables.extend(subquery_tables)
            
            # 去重并排序
            return sorted(list(set(source_tables)))
            
        except Exception as e:
            self.logger.error(f"识别源表失败: {e}")
            return source_tables
    
    def _init_sql_patterns(self):
        """初始化SQL正则表达式模式"""
        
        # CREATE语句模式
        self.create_view_pattern = re.compile(
            r'CREATE\s+(?:OR\s+REPLACE\s+)?VIEW\s+(\w+)\s+AS',
            re.IGNORECASE | re.MULTILINE
        )
        
        self.create_table_pattern = re.compile(
            r'CREATE\s+(?:TEMP\s+|TEMPORARY\s+)?TABLE\s+(\w+)',
            re.IGNORECASE | re.MULTILINE
        )
        
        # SELECT字段模式
        self.select_field_pattern = re.compile(
            r'SELECT\s+(.*?)\s+FROM',
            re.IGNORECASE | re.DOTALL
        )
        
        # FROM表模式
        self.from_table_pattern = re.compile(
            r'FROM\s+(\w+)(?:\s+(?:AS\s+)?(\w+))?',
            re.IGNORECASE
        )
        
        # JOIN模式
        self.join_pattern = re.compile(
            r'((?:INNER|LEFT|RIGHT|FULL|CROSS)?\s*JOIN)\s+(\w+)(?:\s+(?:AS\s+)?(\w+))?\s+ON\s+(.*?)(?=\s+(?:INNER|LEFT|RIGHT|FULL|CROSS)?\s*JOIN|\s+WHERE|\s+GROUP\s+BY|\s+ORDER\s+BY|\s+LIMIT|$)',
            re.IGNORECASE | re.DOTALL
        )
        
        # WHERE条件模式
        self.where_pattern = re.compile(
            r'WHERE\s+(.*?)(?=\s+GROUP\s+BY|\s+ORDER\s+BY|\s+LIMIT|$)',
            re.IGNORECASE | re.DOTALL
        )
        
        # GROUP BY模式
        self.group_by_pattern = re.compile(
            r'GROUP\s+BY\s+(.*?)(?=\s+HAVING|\s+ORDER\s+BY|\s+LIMIT|$)',
            re.IGNORECASE | re.DOTALL
        )
        
        # 聚合函数模式
        self.aggregation_pattern = re.compile(
            r'(COUNT|SUM|AVG|MAX|MIN|STDDEV|VARIANCE)\s*\(\s*(.*?)\s*\)',
            re.IGNORECASE
        )
        
        # CASE WHEN模式
        self.case_when_pattern = re.compile(
            r'CASE\s+(?:WHEN\s+.*?\s+THEN\s+.*?\s*)+(?:ELSE\s+.*?\s+)?END',
            re.IGNORECASE | re.DOTALL
        )
    
    def _preprocess_sql(self, sql_content: str) -> str:
        """
        预处理SQL内容
        
        Args:
            sql_content: 原始SQL内容
            
        Returns:
            str: 预处理后的SQL内容
        """
        # 移除注释
        sql_content = re.sub(r'--.*$', '', sql_content, flags=re.MULTILINE)
        sql_content = re.sub(r'/\*.*?\*/', '', sql_content, flags=re.DOTALL)
        
        # 标准化空白字符
        sql_content = re.sub(r'\s+', ' ', sql_content)
        
        # 移除首尾空白
        sql_content = sql_content.strip()
        
        return sql_content
    
    def _extract_create_statement(self, sql_content: str) -> Tuple[str, str]:
        """
        提取CREATE语句信息
        
        Args:
            sql_content: SQL内容
            
        Returns:
            Tuple[str, str]: (创建类型, 表名)
        """
        # 尝试匹配CREATE VIEW
        view_match = self.create_view_pattern.search(sql_content)
        if view_match:
            return "VIEW", view_match.group(1)
        
        # 尝试匹配CREATE TABLE
        table_match = self.create_table_pattern.search(sql_content)
        if table_match:
            return "TABLE", table_match.group(1)
        
        return "", ""
    
    def _extract_select_part(self, sql_content: str) -> str:
        """
        提取SELECT部分
        
        Args:
            sql_content: SQL内容
            
        Returns:
            str: SELECT部分内容
        """
        # 找到SELECT关键字的位置
        select_match = re.search(r'SELECT\s+', sql_content, re.IGNORECASE)
        if not select_match:
            return ""
        
        # 从SELECT开始到语句结束
        select_part = sql_content[select_match.start():]
        
        return select_part
    
    def _extract_select_fields(self, sql_content: str) -> List[str]:
        """
        提取SELECT字段列表
        
        Args:
            sql_content: SQL内容
            
        Returns:
            List[str]: 字段表达式列表
        """
        # 提取SELECT和FROM之间的内容
        select_match = self.select_field_pattern.search(sql_content)
        if not select_match:
            return []
        
        fields_str = select_match.group(1)
        
        # 分割字段，考虑括号嵌套
        fields = self._split_fields_with_parentheses(fields_str)
        
        # 清理每个字段表达式
        cleaned_fields = []
        for field in fields:
            field = field.strip()
            if field and field != ',':
                cleaned_fields.append(field)
        
        return cleaned_fields
    
    def _split_fields_with_parentheses(self, fields_str: str) -> List[str]:
        """
        考虑括号嵌套的字段分割
        
        Args:
            fields_str: 字段字符串
            
        Returns:
            List[str]: 分割后的字段列表
        """
        fields = []
        current_field = ""
        paren_count = 0
        
        for char in fields_str:
            if char == '(':
                paren_count += 1
                current_field += char
            elif char == ')':
                paren_count -= 1
                current_field += char
            elif char == ',' and paren_count == 0:
                if current_field.strip():
                    fields.append(current_field.strip())
                current_field = ""
            else:
                current_field += char
        
        # 添加最后一个字段
        if current_field.strip():
            fields.append(current_field.strip())
        
        return fields
    
    def _analyze_single_field_calculation(self, field_expr: str) -> Optional[FieldCalculation]:
        """
        分析单个字段计算
        
        Args:
            field_expr: 字段表达式
            
        Returns:
            Optional[FieldCalculation]: 字段计算信息
        """
        try:
            # 提取别名
            alias_match = re.search(r'\s+(?:AS\s+)?(\w+)$', field_expr, re.IGNORECASE)
            alias_name = alias_match.group(1) if alias_match else None
            
            # 移除别名部分获取计算表达式
            if alias_match:
                calc_expr = field_expr[:alias_match.start()].strip()
            else:
                calc_expr = field_expr.strip()
            
            # 确定字段名
            field_name = alias_name if alias_name else self._extract_field_name(calc_expr)
            
            # 分析计算类型
            calculation_type = self._determine_calculation_type(calc_expr)
            
            # 提取源字段
            source_fields = self._extract_source_fields(calc_expr)
            
            # 生成转换步骤
            transformation_steps = self._generate_transformation_steps(calc_expr, calculation_type)
            
            return FieldCalculation(
                field_name=field_name,
                calculation_type=calculation_type,
                source_fields=source_fields,
                calculation_logic=calc_expr,
                transformation_steps=transformation_steps,
                alias_name=alias_name
            )
            
        except Exception as e:
            self.logger.warning(f"分析字段计算失败 {field_expr}: {e}")
            return None
    
    def _extract_field_name(self, calc_expr: str) -> str:
        """
        从计算表达式中提取字段名
        
        Args:
            calc_expr: 计算表达式
            
        Returns:
            str: 字段名
        """
        # 如果是简单字段引用
        simple_field_match = re.match(r'^(\w+\.)?(\w+)$', calc_expr)
        if simple_field_match:
            return simple_field_match.group(2)
        
        # 如果是聚合函数
        agg_match = re.match(r'^(COUNT|SUM|AVG|MAX|MIN)\s*\(.*\)$', calc_expr, re.IGNORECASE)
        if agg_match:
            return f"{agg_match.group(1).lower()}_value"
        
        # 默认使用表达式的哈希值
        return f"calculated_field_{abs(hash(calc_expr)) % 10000}"
    
    def _determine_calculation_type(self, calc_expr: str) -> str:
        """
        确定计算类型
        
        Args:
            calc_expr: 计算表达式
            
        Returns:
            str: 计算类型
        """
        # 检查是否为聚合函数
        if self.aggregation_pattern.search(calc_expr):
            return "aggregated"
        
        # 检查是否为CASE WHEN
        if self.case_when_pattern.search(calc_expr):
            return "case_when"
        
        # 检查是否为简单字段引用
        if re.match(r'^(\w+\.)?(\w+)$', calc_expr):
            return "direct"
        
        # 其他情况为计算字段
        return "computed"
    
    def _extract_source_fields(self, calc_expr: str) -> List[str]:
        """
        提取源字段
        
        Args:
            calc_expr: 计算表达式
            
        Returns:
            List[str]: 源字段列表
        """
        # 使用正则表达式匹配字段引用
        field_pattern = re.compile(r'(?:\w+\.)?(\w+)(?!\s*\()', re.IGNORECASE)
        matches = field_pattern.findall(calc_expr)
        
        # 过滤掉SQL关键字和函数名
        sql_keywords = {
            'select', 'from', 'where', 'group', 'by', 'order', 'having',
            'case', 'when', 'then', 'else', 'end', 'and', 'or', 'not',
            'in', 'exists', 'between', 'like', 'is', 'null', 'true', 'false',
            'count', 'sum', 'avg', 'max', 'min', 'stddev', 'variance'
        }
        
        source_fields = []
        for field in matches:
            if field.lower() not in sql_keywords and not field.isdigit():
                source_fields.append(field)
        
        return list(set(source_fields))  # 去重
    
    def _generate_transformation_steps(self, calc_expr: str, calculation_type: str) -> List[str]:
        """
        生成转换步骤
        
        Args:
            calc_expr: 计算表达式
            calculation_type: 计算类型
            
        Returns:
            List[str]: 转换步骤列表
        """
        steps = []
        
        if calculation_type == "direct":
            steps.append(f"直接引用字段: {calc_expr}")
        elif calculation_type == "aggregated":
            agg_match = self.aggregation_pattern.search(calc_expr)
            if agg_match:
                func_name = agg_match.group(1)
                target_field = agg_match.group(2)
                steps.append(f"对字段 {target_field} 执行 {func_name} 聚合")
        elif calculation_type == "case_when":
            steps.append("执行条件判断逻辑")
            steps.append("根据不同条件返回相应值")
        elif calculation_type == "computed":
            steps.append("执行字段计算")
            steps.append(f"计算表达式: {calc_expr}")
        
        return steps
    
    def _extract_from_tables(self, sql_content: str) -> List[str]:
        """
        从FROM子句提取表名
        
        Args:
            sql_content: SQL内容
            
        Returns:
            List[str]: 表名列表
        """
        tables = []
        
        # 匹配FROM子句
        from_matches = self.from_table_pattern.findall(sql_content)
        for match in from_matches:
            table_name = match[0]
            if table_name:
                tables.append(table_name)
        
        return tables
    
    def _extract_join_tables(self, sql_content: str) -> List[str]:
        """
        从JOIN子句提取表名
        
        Args:
            sql_content: SQL内容
            
        Returns:
            List[str]: 表名列表
        """
        tables = []
        
        # 匹配JOIN子句
        join_matches = self.join_pattern.findall(sql_content)
        for match in join_matches:
            table_name = match[1]  # 第二个组是表名
            if table_name:
                tables.append(table_name)
        
        return tables
    
    def _extract_subquery_tables(self, sql_content: str) -> List[str]:
        """
        从子查询提取表名
        
        Args:
            sql_content: SQL内容
            
        Returns:
            List[str]: 表名列表
        """
        # 这里简化处理，实际实现可能需要更复杂的解析
        # 暂时返回空列表，后续可以扩展
        return []
    
    def _analyze_join_logic(self, sql_content: str) -> List[JoinInfo]:
        """
        分析JOIN逻辑
        
        Args:
            sql_content: SQL内容
            
        Returns:
            List[JoinInfo]: JOIN信息列表
        """
        join_info_list = []
        
        # 匹配JOIN子句
        join_matches = self.join_pattern.findall(sql_content)
        for match in join_matches:
            join_type = match[0].strip() if match[0] else "INNER JOIN"
            table_name = match[1]
            alias = match[2] if match[2] else None
            join_condition = match[3].strip()
            
            join_info = JoinInfo(
                join_type=join_type,
                table_name=table_name,
                join_condition=join_condition,
                alias=alias
            )
            join_info_list.append(join_info)
        
        return join_info_list
    
    def _analyze_filter_conditions(self, sql_content: str) -> List[FilterCondition]:
        """
        分析过滤条件
        
        Args:
            sql_content: SQL内容
            
        Returns:
            List[FilterCondition]: 过滤条件列表
        """
        conditions = []
        
        # 分析WHERE条件
        where_match = self.where_pattern.search(sql_content)
        if where_match:
            where_condition = where_match.group(1).strip()
            affected_fields = self._extract_source_fields(where_condition)
            
            condition = FilterCondition(
                condition_type="WHERE",
                condition_logic=where_condition,
                affected_fields=affected_fields
            )
            conditions.append(condition)
        
        return conditions
    
    def _analyze_aggregation_logic(self, sql_content: str) -> List[AggregationInfo]:
        """
        分析聚合逻辑
        
        Args:
            sql_content: SQL内容
            
        Returns:
            List[AggregationInfo]: 聚合信息列表
        """
        aggregations = []
        
        # 提取GROUP BY字段
        group_by_fields = []
        group_by_match = self.group_by_pattern.search(sql_content)
        if group_by_match:
            group_by_str = group_by_match.group(1)
            group_by_fields = [field.strip() for field in group_by_str.split(',')]
        
        # 查找聚合函数
        agg_matches = self.aggregation_pattern.findall(sql_content)
        for match in agg_matches:
            function_name = match[0]
            target_field = match[1]
            
            # 生成结果字段名
            result_field = f"{function_name.lower()}_{target_field}"
            
            aggregation = AggregationInfo(
                function_name=function_name,
                target_field=target_field,
                group_by_fields=group_by_fields,
                result_field=result_field
            )
            aggregations.append(aggregation)
        
        return aggregations
    
    def _calculate_complexity_score(self, table_info: TableCreationInfo) -> int:
        """
        计算SQL复杂度评分
        
        Args:
            table_info: 表创建信息
            
        Returns:
            int: 复杂度评分
        """
        score = 0
        
        # 基础分数
        score += 10
        
        # 源表数量
        score += len(table_info.source_tables) * 5
        
        # 字段计算复杂度
        for calc in table_info.field_calculations:
            if calc.calculation_type == "direct":
                score += 1
            elif calc.calculation_type == "computed":
                score += 3
            elif calc.calculation_type == "aggregated":
                score += 5
            elif calc.calculation_type == "case_when":
                score += 4
        
        # JOIN复杂度
        score += len(table_info.join_logic) * 8
        
        # 过滤条件复杂度
        score += len(table_info.filter_conditions) * 3
        
        # 聚合逻辑复杂度
        score += len(table_info.aggregation_logic) * 6
        
        return score