"""
命令行接口

提供MIMIC数据库分析工具的命令行接口。
"""

import argparse
import logging
import os
import sys
from datetime import datetime
from .config import AppConfig
from .analyzer import MimicDatabaseAnalyzer


def setup_logging(verbose: bool = False, log_file: str = None):
    """设置日志配置"""
    level = logging.DEBUG if verbose else logging.INFO
    
    # 日志格式
    formatter = logging.Formatter(
        '%(asctime)s - %(name)s - %(levelname)s - %(message)s'
    )
    
    # 控制台处理器
    console_handler = logging.StreamHandler()
    console_handler.setLevel(level)
    console_handler.setFormatter(formatter)
    
    # 根日志器配置
    root_logger = logging.getLogger()
    root_logger.setLevel(level)
    root_logger.addHandler(console_handler)
    
    # 文件处理器（如果指定了日志文件）
    if log_file:
        file_handler = logging.FileHandler(log_file, encoding='utf-8')
        file_handler.setLevel(logging.DEBUG)
        file_handler.setFormatter(formatter)
        root_logger.addHandler(file_handler)


def create_parser():
    """创建命令行参数解析器"""
    parser = argparse.ArgumentParser(
        description='MIMIC-IV数据库分析工具',
        formatter_class=argparse.RawDescriptionHelpFormatter,
        epilog="""
示例用法:
  %(prog)s analyze derived --output report.md
  %(prog)s analyze derived --config config.json --verbose
  %(prog)s analyze derived --host localhost --database raw_MIMIC
        """
    )
    
    # 子命令
    subparsers = parser.add_subparsers(dest='command', help='可用命令')
    
    # analyze 命令
    analyze_parser = subparsers.add_parser('analyze', help='分析数据库模式')
    analyze_parser.add_argument('schema', help='要分析的数据库模式名称')
    analyze_parser.add_argument('--output', '-o', help='输出文件路径')
    analyze_parser.add_argument('--config', '-c', help='配置文件路径')
    
    # 数据库连接参数
    db_group = analyze_parser.add_argument_group('数据库连接')
    db_group.add_argument('--host', help='数据库主机地址')
    db_group.add_argument('--port', type=int, help='数据库端口')
    db_group.add_argument('--database', help='数据库名称')
    db_group.add_argument('--username', help='用户名')
    db_group.add_argument('--password', help='密码')
    
    # 分析选项
    analysis_group = analyze_parser.add_argument_group('分析选项')
    analysis_group.add_argument('--include-empty', action='store_true', 
                               help='包含空表')
    analysis_group.add_argument('--max-sample-rows', type=int, default=1000,
                               help='数据分布分析的最大样本行数')
    analysis_group.add_argument('--batch-size', type=int, default=100,
                               help='批处理大小')
    
    # 输出选项
    output_group = analyze_parser.add_argument_group('输出选项')
    output_group.add_argument('--output-dir', help='输出目录')
    output_group.add_argument('--include-stats', action='store_true', default=True,
                             help='包含统计信息')
    output_group.add_argument('--include-medical', action='store_true', default=True,
                             help='包含医疗术语解释')
    
    # test 命令
    test_parser = subparsers.add_parser('test', help='测试数据库连接')
    test_parser.add_argument('--config', '-c', help='配置文件路径')
    test_parser.add_argument('--host', help='数据库主机地址')
    test_parser.add_argument('--port', type=int, help='数据库端口')
    test_parser.add_argument('--database', help='数据库名称')
    
    # version 命令
    version_parser = subparsers.add_parser('version', help='显示版本信息')
    
    # 全局选项
    parser.add_argument('--verbose', '-v', action='store_true', help='详细输出')
    parser.add_argument('--log-file', help='日志文件路径')
    parser.add_argument('--quiet', '-q', action='store_true', help='静默模式')
    
    return parser


def load_config(args) -> AppConfig:
    """加载配置"""
    # 从环境变量创建基础配置
    config = AppConfig.from_environment()
    
    # 从配置文件加载（如果指定）
    if hasattr(args, 'config') and args.config:
        # 这里可以实现从JSON/YAML文件加载配置
        pass
    
    # 从命令行参数覆盖配置
    if hasattr(args, 'host') and args.host:
        config.database.host = args.host
    if hasattr(args, 'port') and args.port:
        config.database.port = args.port
    if hasattr(args, 'database') and args.database:
        config.database.database = args.database
    if hasattr(args, 'username') and args.username:
        config.database.username = args.username
    if hasattr(args, 'password') and args.password:
        config.database.password = args.password
    
    # 分析选项
    if hasattr(args, 'include_empty') and args.include_empty:
        config.analysis.include_empty_tables = args.include_empty
    if hasattr(args, 'max_sample_rows') and args.max_sample_rows:
        config.analysis.max_sample_rows = args.max_sample_rows
    if hasattr(args, 'batch_size') and args.batch_size:
        config.analysis.batch_size = args.batch_size
    
    # 输出选项
    if hasattr(args, 'output_dir') and args.output_dir:
        config.output.output_directory = args.output_dir
    if hasattr(args, 'include_stats') and args.include_stats is not None:
        config.output.include_statistics = args.include_stats
    if hasattr(args, 'include_medical') and args.include_medical is not None:
        config.output.include_medical_interpretations = args.include_medical
    
    return config


def generate_output_path(schema_name: str, output_dir: str = None, filename: str = None) -> str:
    """生成输出文件路径"""
    if filename:
        if output_dir:
            return os.path.join(output_dir, filename)
        return filename
    
    # 生成默认文件名
    timestamp = datetime.now().strftime("%Y%m%d_%H%M%S")
    default_filename = f"mimic_{schema_name}_analysis_{timestamp}.md"
    
    if output_dir:
        return os.path.join(output_dir, default_filename)
    
    return default_filename


def command_analyze(args):
    """执行分析命令"""
    logger = logging.getLogger(__name__)
    
    try:
        # 加载配置
        config = load_config(args)
        
        # 生成输出路径
        output_path = None
        if args.output or config.output.output_directory:
            output_path = generate_output_path(
                args.schema, 
                config.output.output_directory,
                args.output
            )
        
        logger.info(f"开始分析数据库模式: {args.schema}")
        logger.info(f"数据库: {config.database.host}:{config.database.port}/{config.database.database}")
        
        if output_path:
            logger.info(f"输出文件: {output_path}")
        
        # 创建分析器
        analyzer = MimicDatabaseAnalyzer(config)
        
        # 执行分析
        result = analyzer.run_full_analysis(args.schema, output_path)
        
        # 显示结果摘要
        print(f"\n✅ 分析完成!")
        print(f"📊 分析的模式: {result.schema_name}")
        print(f"📋 表总数: {result.total_tables}")
        print(f"📈 总记录数: {result.summary_statistics.get('total_records', 'N/A'):,}")
        print(f"💾 总大小: {result.summary_statistics.get('total_size_mb', 'N/A'):.1f} MB")
        print(f"⏰ 分析时间: {result.analysis_timestamp.strftime('%Y-%m-%d %H:%M:%S')}")
        
        if output_path:
            print(f"📄 报告已保存: {output_path}")
        
        return 0
        
    except Exception as e:
        logger.error(f"分析失败: {e}")
        if args.verbose:
            import traceback
            traceback.print_exc()
        return 1


def command_test(args):
    """执行测试命令"""
    logger = logging.getLogger(__name__)
    
    try:
        # 加载配置
        config = load_config(args)
        
        logger.info("测试数据库连接...")
        logger.info(f"主机: {config.database.host}:{config.database.port}")
        logger.info(f"数据库: {config.database.database}")
        logger.info(f"模式: {config.database.schema}")
        
        # 创建分析器并测试连接
        analyzer = MimicDatabaseAnalyzer(config)
        
        # 测试连接
        if analyzer._ensure_connection():
            print("✅ 数据库连接成功!")
            
            # 显示连接信息
            conn_info = analyzer.db_manager.get_connection_info()
            print(f"📡 连接信息:")
            for key, value in conn_info.items():
                print(f"   {key}: {value}")
            
            return 0
        else:
            print("❌ 数据库连接失败!")
            return 1
            
    except Exception as e:
        logger.error(f"连接测试失败: {e}")
        if args.verbose:
            import traceback
            traceback.print_exc()
        return 1


def command_version(args):
    """显示版本信息"""
    from . import __version__, __author__
    
    print(f"MIMIC Database Analyzer v{__version__}")
    print(f"作者: {__author__}")
    print("用于分析MIMIC-IV医疗数据库的工具")
    return 0


def main():
    """主函数"""
    parser = create_parser()
    args = parser.parse_args()
    
    # 如果没有指定命令，显示帮助
    if not args.command:
        parser.print_help()
        return 1
    
    # 设置日志
    if not args.quiet:
        setup_logging(args.verbose, args.log_file)
    
    # 执行相应的命令
    if args.command == 'analyze':
        return command_analyze(args)
    elif args.command == 'test':
        return command_test(args)
    elif args.command == 'version':
        return command_version(args)
    else:
        print(f"未知命令: {args.command}")
        return 1


if __name__ == '__main__':
    sys.exit(main())