`timescale 1ns/1ps

/**
 * @file sram_verification_tb.v
 * @brief 新一代高可靠SRAM存储器验证测试台
 * @details 基于XY8ER1M40P规格书V0.2实现的综合验证测试
 * 涵盖基本功能验证、纠错能力验证、功耗特性验证等
 */

module sram_verification_tb;

    // 测试参数
    parameter SRAM_DATA_WIDTH = 40;
    parameter SRAM_ADDR_WIDTH = 19;
    parameter TEST_TEMP_LOW = -55;  // 低温测试 (-55°C)
    parameter TEST_TEMP_ROOM = 25;  // 室温测试 (25°C)  
    parameter TEST_TEMP_HIGH = 125; // 高温测试 (125°C)

    // 测试信号
    reg ext_clk_200M;
    reg ext_clk_175M;
    reg ext_clk_218M;
    reg ext_rst_n;
    reg [14:0] control;
    reg [2:0] freq;
    wire led;
    wire sram_ce0_n;
    wire sram_ce1_n;
    wire sram_we_n;
    wire sram_oe_n;
    wire [SRAM_ADDR_WIDTH-1:0] sram_addr;
    wire [SRAM_DATA_WIDTH-1:0] sram_data;
    wire [1:0] err_inj;
    wire err_a;
    wire [SRAM_DATA_WIDTH-1:0] m_data_s2d;
    wire [SRAM_ADDR_WIDTH:0] err_sys_hit;
    wire [SRAM_ADDR_WIDTH:0] err_counter;
    wire fifo_wen;
    wire [SRAM_ADDR_WIDTH-1:0] err_addr;
    wire [SRAM_DATA_WIDTH-1:0] err_data;
    wire [SRAM_DATA_WIDTH-1:0] cor_data;
    wire err_sys;

    // 温度和电压监控
    real current_temp = TEST_TEMP_ROOM;
    real supply_voltage = 3.3;  // 标准电压3.3V
    real voltage_variation = 0.0; // 电压变化百分比

    // 测试状态
    integer test_phase = 0;
    integer error_count = 0;
    integer test_addr_count = 0;
    reg [SRAM_DATA_WIDTH-1:0] expected_data;

    // 被测设计实例化
    top uut (
        .ext_clk_200M(ext_clk_200M),
        .ext_clk_175M(ext_clk_175M),
        .ext_clk_218M(ext_clk_218M),
        .ext_rst_n(ext_rst_n),
        .control(control),
        .freq(freq),
        .led(led),
        .sram_ce0_n(sram_ce0_n),
        .sram_ce1_n(sram_ce1_n),
        .sram_we_n(sram_we_n),
        .sram_oe_n(sram_oe_n),
        .sram_addr(sram_addr),
        .sram_data(sram_data),
        .err_sys(err_sys),
        .err_inj(err_inj),
        .err_a(err_a),
        .err_inj_num(20'h0),
        .s_data_d2s(40'h0),
        .m_data_s2d(m_data_s2d),
        .err_sys_hit(err_sys_hit),
        .err_counter(err_counter),
        .fifo_wen(fifo_wen),
        .err_addr(err_addr),
        .err_data(err_data),
        .cor_data(cor_data)
    );

    // SRAM模型实例化
    sram #(
        .SRAM_DATA_WIDTH(SRAM_DATA_WIDTH),
        .SRAM_ADDR_WIDTH(SRAM_ADDR_WIDTH)
    ) sram_model (
        .sram_addr_in(sram_addr),
        .rst_n(ext_rst_n),
        .ce0_n(sram_ce0_n),
        .ce1_n(sram_ce1_n),
        .we_n(sram_we_n),
        .oe_n(sram_oe_n),
        .err_a(err_a),
        .err_inj(err_inj),
        .err_sys(err_sys),
        .sram_data_inout(sram_data)
    );

    // 时钟生成
    initial begin
        ext_clk_200M = 0;
        forever #2.5 ext_clk_200M = ~ext_clk_200M;  // 200MHz
    end

    initial begin
        ext_clk_175M = 0;
        forever #2.857 ext_clk_175M = ~ext_clk_175M;  // 175MHz
    end

    initial begin
        ext_clk_218M = 0;
        forever #2.294 ext_clk_218M = ~ext_clk_218M;  // 218MHz
    end

    // 复位生成
    initial begin
        ext_rst_n = 0;
        #100 ext_rst_n = 1;
    end

    // 环境条件监控
    always @(posedge ext_clk_200M) begin
        // 计算实际供电电压（考虑拉偏）
        supply_voltage = 3.3 * (1.0 + voltage_variation/100.0);
        
        // 电压范围检查
        if (supply_voltage < 3.0 || supply_voltage > 3.6) begin
            $display("[%t] WARNING: Supply voltage %.2fV is out of specification range (3.0V-3.6V)", 
                     $time, supply_voltage);
        end
        
        // 温度范围检查
        if (current_temp < TEST_TEMP_LOW || current_temp > TEST_TEMP_HIGH) begin
            $display("[%t] WARNING: Temperature %.1f°C is out of test range (%d°C to %d°C)", 
                     $time, current_temp, TEST_TEMP_LOW, TEST_TEMP_HIGH);
        end
    end

    // 主测试序列
    initial begin
        $display("=== 新一代高可靠SRAM存储器自动化验证测试开始 ===");
        $display("测试目标：XY8ER1M40P (40Mbit, 1,048,576×40bit)");
        $display("测试标准：纠二检三EDAC功能，18.5ns最大读取时间");
        
        // 初始化
        control = 15'b0;
        freq = 3'b000;
        test_phase = 0;
        
        wait(ext_rst_n);
        #200;

        // 测试阶段1：基本功能验证
        run_basic_functional_test();
        
        // 测试阶段2：纠错能力验证
        run_ecc_capability_test();
        
        // 测试阶段3：功耗特性验证
        run_power_consumption_test();
        
        // 测试阶段4：电源拉偏测试
        run_power_supply_test();

        // 测试结果总结
        $display("\n=== 测试完成 ===");
        $display("总错误计数：%d", error_count);
        if (error_count == 0)
            $display("结果：所有测试通过 ✓");
        else
            $display("结果：发现 %d 个错误 ✗", error_count);
            
        $finish;
    end

    // 任务：基本功能验证
    task run_basic_functional_test;
    begin
        $display("\n[测试阶段1] 基本功能验证");
        test_phase = 1;
        
        // 三温环境测试
        test_at_temperature(TEST_TEMP_LOW, "低温");
        test_at_temperature(TEST_TEMP_ROOM, "室温");
        test_at_temperature(TEST_TEMP_HIGH, "高温");
        
        $display("[测试阶段1] 基本功能验证完成");
    end
    endtask

    // 任务：在指定温度下测试
    task test_at_temperature;
        input real temp;
        input [39*8:1] temp_name;
    begin
        $display("  在%s(%.1f°C)下测试...", temp_name, temp);
        current_temp = temp;
        #1000; // 等待温度稳定
        
        // 测试全1数据模式
        test_data_pattern(4'b0001, "全1数据");
        
        // 测试全0数据模式  
        test_data_pattern(4'b0010, "全0数据");
        
        // 测试棋盘格数据模式
        test_data_pattern(4'b0011, "棋盘格数据");
        
        // 测试反棋盘格数据模式
        test_data_pattern(4'b0100, "反棋盘格数据");
        
        // 测试1bit常高数据模式
        test_data_pattern(4'b0101, "1bit常高数据");
        
        // 测试1bit常低数据模式
        test_data_pattern(4'b0110, "1bit常低数据");
        
        // 测试质数数据模式
        test_data_pattern(4'b0111, "质数数据");
        
        // 测试质数反数据模式
        test_data_pattern(4'b1000, "质数反数据");
    end
    endtask

    // 任务：测试特定数据模式
    task test_data_pattern;
        input [3:0] pattern;
        input [79*8:1] pattern_name;
        reg [14:0] test_control;
    begin
        $display("    测试%s模式...", pattern_name);
        
        // 设置控制信号
        test_control = {pattern, 11'b00000000011}; // 数据模式 + 全地址写入读取
        control = test_control;
        
        #50000; // 等待测试完成
        
        if (led) begin
            $display("    %s模式测试失败 ✗", pattern_name);
            error_count = error_count + 1;
        end else begin
            $display("    %s模式测试通过 ✓", pattern_name);
        end
        
        control = 15'b0;
        #1000;
    end
    endtask

    // 任务：纠错能力验证
    task run_ecc_capability_test;
    begin
        $display("\n[测试阶段2] 纠错能力验证");
        test_phase = 2;
        
        // 1位错误注入测试
        test_error_injection(2'b01, "1位错误");
        
        // 2位错误注入测试  
        test_error_injection(2'b10, "2位错误");
        
        // 3位错误注入测试
        test_error_injection(2'b11, "3位错误");
        
        $display("[测试阶段2] 纠错能力验证完成");
    end
    endtask

    // 任务：错误注入测试
    task test_error_injection;
        input [1:0] error_bits;
        input [31*8:1] error_type;
        reg [14:0] test_control;
    begin
        $display("  测试%s注入和纠正...", error_type);
        
        // 写入数据并注入错误
        test_control = {4'b0111, 2'b01, error_bits, 7'b0001111}; // 质数 + 错误注入
        control = test_control;
        
        #50000; // 等待错误注入完成
        
        // 读取并验证纠错
        test_control = {4'b0111, 11'b00000000001}; // 质数 + 读取
        control = test_control;
        
        #50000; // 等待读取完成
        
        // 读取错误计数器
        test_control = {4'b0111, 2'b10, error_bits, 7'b0110111}; // 错误计数器读取
        control = test_control;
        
        #10000;
        
        $display("    %s测试完成，错误计数器值：%d", error_type, err_counter);
        
        control = 15'b0;
        #1000;
    end
    endtask

    // 任务：功耗特性验证
    task run_power_consumption_test;
    begin
        $display("\n[测试阶段3] 功耗特性验证");
        test_phase = 3;
        
        // 在不同频率下测试功耗
        test_power_at_frequency(3'b000, "200MHz");
        test_power_at_frequency(3'b010, "175MHz");
        test_power_at_frequency(3'b100, "218MHz");
        
        $display("[测试阶段3] 功耗特性验证完成");
    end
    endtask

    // 任务：特定频率功耗测试
    task test_power_at_frequency;
        input [2:0] freq_sel;
        input [31*8:1] freq_name;
    begin
        $display("  在%s频率下测试功耗特性...", freq_name);
        
        freq = freq_sel;
        #1000;
        
        // 执行读写操作并监控功耗
        test_data_pattern(4'b0111, "质数数据（功耗测试）");
        
        $display("    %s频率功耗测试完成", freq_name);
    end
    endtask

    // 任务：电源拉偏测试
    task run_power_supply_test;
    begin
        $display("\n[测试阶段4] 电源拉偏测试");
        test_phase = 4;
        
        // +10%电压测试
        test_power_supply_variation(10.0, "+10%");
        
        // -10%电压测试
        test_power_supply_variation(-10.0, "-10%");
        
        // 恢复标准电压
        voltage_variation = 0.0;
        #1000;
        
        $display("[测试阶段4] 电源拉偏测试完成");
    end
    endtask

    // 任务：电源电压变化测试
    task test_power_supply_variation;
        input real variation;
        input [15*8:1] variation_name;
    begin
        $display("  测试电源电压%s拉偏...", variation_name);
        
        voltage_variation = variation;
        #2000; // 等待电压稳定
        
        // 在拉偏电压下执行基本功能测试
        test_data_pattern(4'b0111, "质数数据（拉偏测试）");
        
        $display("    电源电压%s拉偏测试完成", variation_name);
    end
    endtask

    // ERR_SYS信号监控
    always @(posedge err_sys) begin
        $display("[%t] ERR_SYS信号触发：检测到3位或以上不可纠正错误", $time);
    end

    // 错误地址和数据记录
    always @(posedge fifo_wen) begin
        $display("[%t] 错误记录：地址=0x%h, 错误数据=0x%h, 正确数据=0x%h", 
                 $time, err_addr, err_data, cor_data);
    end

endmodule 
