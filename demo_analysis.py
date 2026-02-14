"""
MIMIC数据库分析演示

演示完整的数据库分析流程。
"""

import logging
import os
from datetime import datetime
from mimic_analyzer import (
    MimicDatabaseAnalyzer,
    AppConfig,
    DatabaseConfig,
    AnalysisConfig,
    OutputConfig
)

# 设置日志
logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s - %(name)s - %(levelname)s - %(message)s'
)

def main():
    """主演示函数"""
    print("🔬 MIMIC-IV数据库分析工具演示")
    print("=" * 50)
    
    try:
        # 1. 创建配置
        print("📋 创建分析配置...")
        config = AppConfig()
        config.database = DatabaseConfig(
            host="localhost",
            port=5432,
            database="raw_MIMIC",
            schema="derived"
        )
        config.analysis = AnalysisConfig(
            max_sample_rows=1000,
            include_empty_tables=True,
            analyze_data_distribution=True
        )
        config.output = OutputConfig(
            output_directory="./output",
            include_statistics=True,
            include_medical_interpretations=True
        )
        
        print(f"✅ 配置完成")
        print(f"   数据库: {config.database.host}:{config.database.port}/{config.database.database}")
        print(f"   模式: {config.database.schema}")
        
        # 2. 创建分析器
        print("\n🔧 初始化分析器...")
        analyzer = MimicDatabaseAnalyzer(config)
        print("✅ 分析器初始化完成")
        
        # 3. 执行分析
        print(f"\n📊 开始分析 {config.database.schema} 模式...")
        
        # 生成输出文件名
        timestamp = datetime.now().strftime("%Y%m%d_%H%M%S")
        output_file = f"./output/mimic_derived_analysis_{timestamp}.md"
        
        # 确保输出目录存在
        os.makedirs("./output", exist_ok=True)
        
        # 执行完整分析
        result = analyzer.run_full_analysis(config.database.schema, output_file)
        
        # 4. 显示结果
        print(f"\n🎉 分析完成!")
        print(f"📈 分析结果:")
        print(f"   模式名称: {result.schema_name}")
        print(f"   表总数: {result.total_tables}")
        print(f"   分析时间: {result.analysis_timestamp.strftime('%Y-%m-%d %H:%M:%S')}")
        
        if result.summary_statistics:
            stats = result.summary_statistics
            print(f"   总记录数: {stats.get('total_records', 'N/A'):,}")
            print(f"   总大小: {stats.get('total_size_mb', 'N/A'):.1f} MB")
            
            if 'table_categories' in stats:
                print(f"   表分类:")
                for category, count in stats['table_categories'].items():
                    if count > 0:
                        print(f"     {category}: {count}")
        
        print(f"\n📄 报告已保存到: {output_file}")
        
        # 5. 显示部分表信息
        print(f"\n📋 表信息预览 (前5个表):")
        for i, table in enumerate(result.tables[:5], 1):
            print(f"   {i}. {table.name}")
            print(f"      用途: {table.medical_purpose[:80]}{'...' if len(table.medical_purpose) > 80 else ''}")
            print(f"      记录数: {table.row_count:,}")
            print(f"      字段数: {len(table.columns)}")
            print()
        
        if len(result.tables) > 5:
            print(f"   ... 还有 {len(result.tables) - 5} 个表")
        
        print("✅ 演示完成!")
        return True
        
    except Exception as e:
        print(f"❌ 演示失败: {e}")
        import traceback
        traceback.print_exc()
        return False

if __name__ == "__main__":
    success = main()
    if not success:
        exit(1)