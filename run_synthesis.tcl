# Genus 综合脚本 - SRAM控制器时序分析
# 使用单时钟ext_clk_200M进行SRAM控制器综合

# ============= 环境设置 =============
set DESIGN_NAME "top"
set VERILOG_DIR "./RTL/rtl"
set REPORTS_DIR "./reports"
set RESULTS_DIR "./results"

# 创建报告目录
exec mkdir -p $REPORTS_DIR
exec mkdir -p $RESULTS_DIR

# SRAM控制器使用单一时钟ext_clk_200M (200MHz, 5.0ns周期)
# 简化设计，避免多时钟域复杂性

# ============= 工艺库设置 =============
# 使用 NangateOpenCellLibrary 45nm 工艺库
set NANGATE_LIB_PATH "/home/sakamoto/NangateOpenCellLibrary/Front_End/Liberty/ECSM"

# 设置多CPU使用
set_db max_cpus_per_server 8
set_multi_cpu_usage -local_cpu 8

# 设置库搜索路径
set_db init_lib_search_path [list \
    "$NANGATE_LIB_PATH" \
]

# 读取标准单元库
read_libs [list \
    "NangateOpenCellLibrary_typical_ecsm.lib" \
]

# 设置调试信息
set_db hdl_track_filename_row_col true
set_db information_level 1

# ============= 设计读取 =============
puts "========================================"
puts "读取 SRAM控制器 Verilog 设计文件"
puts "========================================"

# 读取SRAM控制器模块
set MODULES {top}

# 分析每个模块
foreach module $MODULES {
    puts "\n分析模块: $module"
    puts "========================================"
    
    # 读取所有相关 Verilog 文件（按依赖顺序）
    set verilog_files [list \
        "$VERILOG_DIR/prime_number.v" \
        "$VERILOG_DIR/clk_divider.v" \
        "$VERILOG_DIR/timing.v" \
        "$VERILOG_DIR/IOBUF.v" \
        "$VERILOG_DIR/sram_controller.v" \
        "$VERILOG_DIR/top.v" \IO
    ]
    
    # 检查并读取存在的文件
    foreach vfile $verilog_files {
        if {[file exists $vfile]} {
            read_hdl $vfile
        } else {
            puts "    警告: 文件 $vfile 不存在"
        }
    }
    
    # elaborate模块
    if {[catch {elaborate $module} result]} {
        puts "    错误: 无法elaborate模块 $module: $result"
        continue
    }
        
    # 检查设计
    check_design -unresolved
    
    # 创建约束
    # 查找时钟端口 - 只使用ext_clk_200M
    set clock_ports ""
    set clk_name "ext_clk_200M"
    if {![catch {set found_port [get_ports $clk_name]} result]} {
        lappend clock_ports $found_port
        puts "    找到时钟端口: $clk_name"
    }
    
    if {[llength $clock_ports] == 0} {
        puts "    警告: 未找到预期的时钟端口"
        puts "    可用端口: [get_ports]"
        continue
    }
    
         # 执行综合（使用固定的时钟频率）
     puts "  使用固定时钟频率进行综合..."
     
     # 清理之前的时序约束
     reset_design -timing
        
             # 为ext_clk_200M创建时钟约束
     if {[llength $clock_ports] > 0} {
         set clock_port [lindex $clock_ports 0]
         set port_name [get_object_name $clock_port]
         set clk_period [expr 1000.0 / 200]  ; # 200MHz = 5.0ns
         puts "    设置 $port_name 为 200MHz (5.0ns)"
         
         create_clock -name "clk_200M" -period $clk_period $clock_port
         
         # 设置更小的时钟不确定性
         set_clock_uncertainty -setup 0.05 [get_clocks "clk_200M"]
         set_clock_uncertainty -hold 0.02 [get_clocks "clk_200M"]
     }
        
             # 设置输入输出延迟约束（更宽松的约束）
     set all_clocks [get_clocks]
     
     # 获取所有时钟端口的名称
     set clock_port_names ""
     foreach clock_port $clock_ports {
         lappend clock_port_names [get_object_name $clock_port]
     }
     puts "    时钟端口: $clock_port_names"
     
     # 从输入端口中排除时钟端口（避免SDC-201警告）
     set all_input_ports [all_inputs]
     set non_clock_inputs $all_input_ports
     foreach clk_port_name $clock_port_names {
         if {![catch {set clk_port [get_ports $clk_port_name]} result]} {
             set non_clock_inputs [remove_from_collection $non_clock_inputs $clk_port]
         }
     }
     
     set output_ports [all_outputs]
     
     # 使用主时钟作为参考，设置更合理的延迟约束
     if {[sizeof_collection $non_clock_inputs] > 0 && [sizeof_collection $all_clocks] > 0} {
         set main_clock [get_object_name [index_collection $all_clocks 0]]
         # 减少输入延迟约束到20%的时钟周期
         set_input_delay -max 0.2 -clock $main_clock $non_clock_inputs
         set_input_delay -min 0.1 -clock $main_clock $non_clock_inputs
         puts "    设置输入延迟: 0.2ns (max), 0.1ns (min) for [sizeof_collection $non_clock_inputs] ports"
     }
     
     if {[sizeof_collection $output_ports] > 0 && [sizeof_collection $all_clocks] > 0} {
         set main_clock [get_object_name [index_collection $all_clocks 0]]
         # 减少输出延迟约束到20%的时钟周期  
         set_output_delay -max 0.2 -clock $main_clock $output_ports
         set_output_delay -min 0.1 -clock $main_clock $output_ports
         puts "    设置输出延迟: 0.2ns (max), 0.1ns (min) for [sizeof_collection $output_ports] ports"
     }
     
     # 单时钟域设计，无需设置时钟域crossing约束
     puts "    使用单时钟域设计 (ext_clk_200M)，无需时钟域crossing约束"
        
             # 设置驱动强度和负载
     if {[sizeof_collection $non_clock_inputs] > 0} {
         set_driving_cell -lib_cell INV_X1 $non_clock_inputs
     }
     if {[sizeof_collection $output_ports] > 0} {
         set_load 0.1 $output_ports
     }
     
     # 对频率控制信号设置特殊约束（这些是准静态信号）
     if {![catch {set freq_ports [get_ports freq*]} result]} {
         puts "    为频率控制信号设置准静态约束..."
         if {[sizeof_collection $freq_ports] > 0 && [sizeof_collection $all_clocks] > 0} {
             set main_clock [get_object_name [index_collection $all_clocks 0]]
             # 这些信号变化很慢，设置更宽松的约束
             set_input_delay -max 0.1 -clock $main_clock $freq_ports
             set_input_delay -min 0.0 -clock $main_clock $freq_ports
             puts "      频率控制端口([sizeof_collection $freq_ports]个): 设置为准静态信号"
             
             # 设置这些信号的false path，因为它们是配置信号
             set_false_path -from $freq_ports
         }
     }
     
     # 设置综合努力程度和优化选项
     set_db syn_generic_effort high
     set_db syn_map_effort high
     set_db syn_opt_effort high
     
     # 启用时序驱动优化（兼容老版本工具）
     if {![catch {set_db syn_opt_timing_high_effort_script true} result]} {
         puts "    启用高级时序优化"
     } else {
         puts "    警告: 当前版本不支持高级时序优化选项"
     }
     
     if {![catch {set_db timing_enable_multiple_clocks_per_reg true} result]} {
         puts "    启用多时钟寄存器支持"
     }
     
     # 设置面积和时序权重
     if {![catch {set_db syn_global_effort high} result]} {
         puts "    设置全局综合努力度为高"
     }
     
     # 执行综合
     syn_generic
     syn_map
     syn_opt
     
     # 生成报告
     puts "    生成报告..."
     report_timing -max_paths 10 > "$REPORTS_DIR/${module}_timing.rpt"
     report_area > "$REPORTS_DIR/${module}_area.rpt"
     report_power > "$REPORTS_DIR/${module}_power.rpt"
        
             # 时序分析
     puts "    解析时序结果..."
     set temp_file "/tmp/timing_${module}.rpt"
     report_timing -max_paths 1 -nworst 1 > $temp_file

     # 初始化变量
     set slack "N/A"
     set critical_path_delay "N/A"
     set achieved_freq "N/A"
     set timing_met "Unknown"
     set data_path_delay "N/A"

     set file_handle [open $temp_file "r"]
     set file_content [read $file_handle]
     close $file_handle

     # 检查是否有时序路径
     if {[regexp {No unconstrained paths found} $file_content] || [regexp {No paths found} $file_content]} {
         set timing_met "✓ 满足"
         set slack "正无穷"
         set critical_path_delay "N/A"
         set achieved_freq "满足所有约束"
         puts "    时序满足，无关键路径。"

     } else {
         # 解析slack值
         set slack_found 0
         if {[regexp {Slack:=\s*([-\.0-9]+)} $file_content - slack_value]} {
             set slack $slack_value
             set slack_found 1
             if {$slack_value >= 0} {
                 set timing_met "✓ 满足"
             } else {
                 set timing_met "✗ 违例"
             }
         }

         # 解析数据路径延迟
         if {[regexp {Data Path:-\s+([-\.0-9]+)} $file_content - path_delay]} {
             set data_path_delay $path_delay
         }
         
         # 计算实际关键路径延迟和频率
         if {$slack_found && [string is double $slack]} {
             # 使用ext_clk_200M的周期5.0ns (200MHz)作为基准
             set base_period_ps 5000.0
             
             # 实际关键路径延迟 = 基准周期 - slack
             set critical_path_delay [format "%.1f" [expr $base_period_ps - $slack]]
             
             # 计算实际可达频率
             if {$critical_path_delay > 0} {
                 set achieved_freq [format "%.1f" [expr 1000000.0 / $critical_path_delay]]
             } else {
                 set achieved_freq "N/A"
             }
         } else {
             # 如果没有slack信息，尝试用数据路径延迟估算
             if {[info exists data_path_delay] && [string is double $data_path_delay] && $data_path_delay > 0} {
                 set critical_path_delay $data_path_delay
                 set achieved_freq [format "%.1f" [expr 1000000.0 / $data_path_delay]]
             }
         }

         if {$slack_found} {
             puts "    提取到 Slack: ${slack}ps"
         } else {
             puts "    警告: 未能解析出slack信息。"
         }
     }
     
     file delete $temp_file

     puts "    数据路径延迟: ${data_path_delay}ps"
     puts "    关键路径延迟: ${critical_path_delay}ps"  
     puts "    实际可达频率: ${achieved_freq}MHz"
     puts "    时序裕量 (Slack): ${slack}ps"
     puts "    时序状态: $timing_met"

     set results_file [open "$RESULTS_DIR/${module}_synthesis_results.txt" "w"]
     puts $results_file "SRAM控制器综合结果(ext_clk_200M): 数据路径: ${data_path_delay}ps, 实际频率: ${achieved_freq}MHz, 裕量: ${slack}ps, 状态: $timing_met"
     close $results_file
    
    puts "\n    保存模块 ${module} 在ext_clk_200M约束下的结果..."
    write_hdl > "$RESULTS_DIR/${module}_netlist.v"
    write_sdc > "$RESULTS_DIR/${module}_constraints.sdc"
    write_sdf -design $module -version "3.0" -timescale ps -setuphold split -recrem split > "$RESULTS_DIR/${module}_typical.sdf"
    
    delete_obj [get_designs *]
}

# ============= 结果汇总 =============
puts "\n========================================"
puts "SRAM控制器综合结果汇总 (ext_clk_200M)"
puts "========================================"

set summary_file [open "$RESULTS_DIR/synthesis_summary.txt" "w"]
puts $summary_file "SRAM控制器综合结果汇总 (ext_clk_200M)"
puts $summary_file "生成时间: [clock format [clock seconds]]"
puts $summary_file "========================================"

foreach module $MODULES {
    if {[file exists "$RESULTS_DIR/${module}_synthesis_results.txt"]} {
        puts $summary_file "\n模块: $module"
        puts $summary_file "--------------------"
        set results_file [open "$RESULTS_DIR/${module}_synthesis_results.txt" "r"]
        puts $summary_file [read $results_file]
        close $results_file
    }
}
close $summary_file

puts "综合完成！结果保存在以下目录："
puts "  - 报告: $REPORTS_DIR"
puts "  - 结果: $RESULTS_DIR"
puts "  - 汇总: $RESULTS_DIR/synthesis_summary.txt"

puts "\n脚本执行完毕。"

exit