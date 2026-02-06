/**
 * @file sram_scoreboard.sv
 * @brief SRAM UVM记分板
 * @details 验证SRAM功能的正确性，包括读写一致性、EDAC功能等
 */

`ifndef SRAM_SCOREBOARD_SV
`define SRAM_SCOREBOARD_SV

//=====================================================================
// SRAM记分板
//=====================================================================
class sram_scoreboard extends uvm_scoreboard;
    
    `uvm_component_utils(sram_scoreboard)
    
    // 分析端口
    uvm_analysis_imp #(sram_transaction, sram_scoreboard) item_collected_export;
    
    // 配置对象
    sram_config cfg;
    
    // 内存模型 - 每个芯片的存储器模型
    bit [39:0] memory_model[2][bit[18:0]]; // [chip][address] -> data
    
    // 错误计数器模型
    int error_counters[2][4]; // [chip][error_type] -> count
    // error_type: 0=reserved, 1=single_bit, 2=double_bit, 3=triple_bit
    
    // 统计信息
    int total_transactions = 0;
    int write_count = 0;
    int read_count = 0;
    int error_injection_count = 0;
    int functional_test_count = 0;
    int pass_count = 0;
    int fail_count = 0;
    
    // 覆盖率统计
    bit [18:0] addr_coverage[2]; // 记录已访问的地址
    int pattern_coverage[int]; // 记录每种数据模式的使用次数
    
    function new(string name = "sram_scoreboard", uvm_component parent = null);
        super.new(name, parent);
        item_collected_export = new("item_collected_export", this);
    endfunction
    
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        
        if (!uvm_config_db#(sram_config)::get(this, "", "cfg", cfg)) begin
            `uvm_fatal("NOCFG", "Configuration object not found")
        end
        
        // 初始化错误计数器
        foreach (error_counters[i, j]) begin
            error_counters[i][j] = 0;
        end
    endfunction
    
    function void write(sram_transaction trans);
        total_transactions++;
        
        `uvm_info("SRAM_SB", $sformatf("Received transaction: %s", trans.convert2string()), UVM_HIGH)
        
        case (trans.operation)
            SRAM_WRITE: check_write_operation(trans);
            SRAM_READ: check_read_operation(trans);
            ERROR_INJECTION: check_error_injection(trans);
            ERROR_COUNTER_READ: check_error_counter_read(trans);
            FUNCTIONAL_TEST: check_functional_test(trans);
            SRAM_STANDBY: check_standby_operation(trans);
            default: begin
                `uvm_error("SRAM_SB", $sformatf("Unknown operation: %s", trans.operation.name()))
                fail_count++;
            end
        endcase
        
        // 更新覆盖率统计
        update_coverage(trans);
    endfunction
    
    // 检查写操作
    function void check_write_operation(sram_transaction trans);
        int chip_idx;
        bit [39:0] expected_data;
        
        write_count++;
        chip_idx = (trans.chip_select == CHIP_0) ? 0 : 1;
        
        if (trans.chip_select == NO_CHIP) begin
            `uvm_error("SRAM_SB", "Write operation with no chip selected")
            fail_count++;
            return;
        end
        
        // 获取期望的数据
        expected_data = trans.get_pattern_data();
        
        // 更新内存模型
        memory_model[chip_idx][trans.addr] = expected_data;
        
        // 标记地址覆盖率
        addr_coverage[chip_idx][trans.addr] = 1'b1;
        
        `uvm_info("SRAM_SB", $sformatf("Write check: chip=%0d, addr=0x%h, data=0x%h", 
                  chip_idx, trans.addr, expected_data), UVM_MEDIUM)
        
        pass_count++;
    endfunction
    
    // 检查读操作
    function void check_read_operation(sram_transaction trans);
        int chip_idx;
        bit [39:0] expected_data;
        bit address_written;
        
        read_count++;
        chip_idx = (trans.chip_select == CHIP_0) ? 0 : 1;
        
        if (trans.chip_select == NO_CHIP) begin
            `uvm_error("SRAM_SB", "Read operation with no chip selected")
            fail_count++;
            return;
        end
        
        // 检查地址是否已写入
        address_written = memory_model[chip_idx].exists(trans.addr);
        
        if (address_written) begin
            expected_data = memory_model[chip_idx][trans.addr];
            
            // 比较读取的数据
            if (trans.read_data !== expected_data) begin
                `uvm_error("SRAM_SB", $sformatf("Read data mismatch: chip=%0d, addr=0x%h, expected=0x%h, actual=0x%h", 
                          chip_idx, trans.addr, expected_data, trans.read_data))
                fail_count++;
            end else begin
                `uvm_info("SRAM_SB", $sformatf("Read check passed: chip=%0d, addr=0x%h, data=0x%h", 
                          chip_idx, trans.addr, trans.read_data), UVM_MEDIUM)
                pass_count++;
            end
        end else begin
            `uvm_warning("SRAM_SB", $sformatf("Reading from uninitialized address: chip=%0d, addr=0x%h", 
                        chip_idx, trans.addr))
        end
    endfunction
    
    // 检查错误注入操作
    function void check_error_injection(sram_transaction trans);
        int chip_idx;
        int error_type_idx;
        
        error_injection_count++;
        chip_idx = (trans.chip_select == CHIP_0) ? 0 : 1;
        
        // 将错误类型转换为索引
        case (trans.error_type)
            SINGLE_BIT_ERROR: error_type_idx = 1;
            DOUBLE_BIT_ERROR: error_type_idx = 2;
            TRIPLE_BIT_ERROR: error_type_idx = 3;
            default: begin
                `uvm_error("SRAM_SB", $sformatf("Invalid error type for injection: %s", trans.error_type.name()))
                fail_count++;
                return;
            end
        endcase
        
        // 更新错误计数器模型
        error_counters[chip_idx][error_type_idx]++;
        
        // 检查ERR_SYS信号
        if (trans.error_type == TRIPLE_BIT_ERROR) begin
            if (!trans.err_sys) begin
                `uvm_error("SRAM_SB", "ERR_SYS signal should be asserted for triple bit error")
                fail_count++;
            end else begin
                `uvm_info("SRAM_SB", "ERR_SYS signal correctly asserted for triple bit error", UVM_MEDIUM)
                pass_count++;
            end
        end else begin
            if (trans.err_sys) begin
                `uvm_warning("SRAM_SB", $sformatf("Unexpected ERR_SYS signal for %s", trans.error_type.name()))
            end
        end
        
        `uvm_info("SRAM_SB", $sformatf("Error injection: chip=%0d, type=%s, expected_count=%0d", 
                  chip_idx, trans.error_type.name(), error_counters[chip_idx][error_type_idx]), UVM_MEDIUM)
    endfunction
    
    // 检查错误计数器读取操作
    function void check_error_counter_read(sram_transaction trans);
        int chip_idx;
        int error_type_idx;
        int expected_count;
        
        chip_idx = (trans.chip_select == CHIP_0) ? 0 : 1;
        
        // 将错误类型转换为索引
        case (trans.error_type)
            NO_ERROR: error_type_idx = 0; // 错误地址寄存器
            SINGLE_BIT_ERROR: error_type_idx = 1;
            DOUBLE_BIT_ERROR: error_type_idx = 2;
            TRIPLE_BIT_ERROR: error_type_idx = 3;
            default: begin
                `uvm_error("SRAM_SB", $sformatf("Invalid error type for counter read: %s", trans.error_type.name()))
                fail_count++;
                return;
            end
        endcase
        
        expected_count = error_counters[chip_idx][error_type_idx];
        
        // 检查错误计数器值
        if (error_type_idx > 0) begin // 1,2,3位错误计数器
            if (trans.err_counter !== expected_count) begin
                `uvm_error("SRAM_SB", $sformatf("Error counter mismatch: chip=%0d, type=%s, expected=%0d, actual=%0d", 
                          chip_idx, trans.error_type.name(), expected_count, trans.err_counter))
                fail_count++;
            end else begin
                `uvm_info("SRAM_SB", $sformatf("Error counter check passed: chip=%0d, type=%s, count=%0d", 
                          chip_idx, trans.error_type.name(), trans.err_counter), UVM_MEDIUM)
                pass_count++;
            end
        end else begin // 错误地址寄存器
            `uvm_info("SRAM_SB", $sformatf("Error address register read: chip=%0d, addr=0x%h", 
                      chip_idx, trans.err_addr), UVM_MEDIUM)
        end
    endfunction
    
    // 检查功能测试操作
    function void check_functional_test(sram_transaction trans);
        functional_test_count++;
        
        // 检查测试结果
        if (trans.transaction_ok) begin
            `uvm_info("SRAM_SB", $sformatf("Functional test passed: pattern=%s, chip=%s", 
                      trans.data_pattern.name(), trans.chip_select.name()), UVM_MEDIUM)
            pass_count++;
        end else begin
            `uvm_error("SRAM_SB", $sformatf("Functional test failed: pattern=%s, chip=%s", 
                      trans.data_pattern.name(), trans.chip_select.name()))
            fail_count++;
        end
    endfunction
    
    // 检查待机操作
    function void check_standby_operation(sram_transaction trans);
        // 待机操作没有特定的检查要求，只记录
        `uvm_info("SRAM_SB", "Standby operation observed", UVM_HIGH)
        pass_count++;
    endfunction
    
    // 更新覆盖率统计
    function void update_coverage(sram_transaction trans);
        // 更新数据模式覆盖率
        if (!pattern_coverage.exists(trans.data_pattern)) begin
            pattern_coverage[trans.data_pattern] = 0;
        end
        pattern_coverage[trans.data_pattern]++;
    endfunction
    
    // 报告阶段
    function void report_phase(uvm_phase phase);
        super.report_phase(phase);
        
        `uvm_info("SRAM_SB", "========== SRAM Scoreboard Report ==========", UVM_LOW)
        `uvm_info("SRAM_SB", $sformatf("Total Transactions: %0d", total_transactions), UVM_LOW)
        `uvm_info("SRAM_SB", $sformatf("Write Operations: %0d", write_count), UVM_LOW)
        `uvm_info("SRAM_SB", $sformatf("Read Operations: %0d", read_count), UVM_LOW)
        `uvm_info("SRAM_SB", $sformatf("Error Injections: %0d", error_injection_count), UVM_LOW)
        `uvm_info("SRAM_SB", $sformatf("Functional Tests: %0d", functional_test_count), UVM_LOW)
        `uvm_info("SRAM_SB", $sformatf("Pass Count: %0d", pass_count), UVM_LOW)
        `uvm_info("SRAM_SB", $sformatf("Fail Count: %0d", fail_count), UVM_LOW)
        
        if (fail_count == 0) begin
            `uvm_info("SRAM_SB", "*** ALL TESTS PASSED ***", UVM_LOW)
        end else begin
            `uvm_error("SRAM_SB", $sformatf("*** %0d TESTS FAILED ***", fail_count))
        end
        
        // 地址覆盖率报告
        report_address_coverage();
        
        // 数据模式覆盖率报告
        report_pattern_coverage();
        
        // 错误计数器报告
        report_error_counters();
    endfunction
    
    // 地址覆盖率报告
    function void report_address_coverage();
        int chip0_covered = 0, chip1_covered = 0;
        int total_addresses = (cfg.addr_max - cfg.addr_min + 1);
        real coverage_percentage;
        
        // 统计芯片0的地址覆盖率
        for (bit [18:0] addr = cfg.addr_min; addr <= cfg.addr_max; addr++) begin
            if (addr_coverage[0][addr]) chip0_covered++;
        end
        
        // 统计芯片1的地址覆盖率
        for (bit [18:0] addr = cfg.addr_min; addr <= cfg.addr_max; addr++) begin
            if (addr_coverage[1][addr]) chip1_covered++;
        end
        
        `uvm_info("SRAM_SB", "---------- Address Coverage ----------", UVM_LOW)
        
        coverage_percentage = (real'(chip0_covered) / real'(total_addresses)) * 100.0;
        `uvm_info("SRAM_SB", $sformatf("CHIP_0 Address Coverage: %0d/%0d (%.2f%%)", 
                  chip0_covered, total_addresses, coverage_percentage), UVM_LOW)
        
        coverage_percentage = (real'(chip1_covered) / real'(total_addresses)) * 100.0;
        `uvm_info("SRAM_SB", $sformatf("CHIP_1 Address Coverage: %0d/%0d (%.2f%%)", 
                  chip1_covered, total_addresses, coverage_percentage), UVM_LOW)
    endfunction
    
    // 数据模式覆盖率报告
    function void report_pattern_coverage();
        `uvm_info("SRAM_SB", "---------- Data Pattern Coverage ----------", UVM_LOW)
        
        foreach (pattern_coverage[pattern]) begin
            `uvm_info("SRAM_SB", $sformatf("Pattern %0d: %0d transactions", pattern, pattern_coverage[pattern]), UVM_LOW)
        end
    endfunction
    
    // 错误计数器报告
    function void report_error_counters();
        string error_names[] = {"Reserved", "Single Bit", "Double Bit", "Triple Bit"};
        
        `uvm_info("SRAM_SB", "---------- Error Counter Summary ----------", UVM_LOW)
        
        for (int chip = 0; chip < 2; chip++) begin
            `uvm_info("SRAM_SB", $sformatf("CHIP_%0d Error Counters:", chip), UVM_LOW)
            for (int err_type = 1; err_type < 4; err_type++) begin
                `uvm_info("SRAM_SB", $sformatf("  %s Errors: %0d", 
                          error_names[err_type], error_counters[chip][err_type]), UVM_LOW)
            end
        end
    endfunction
    
    // 最终检查阶段
    function void check_phase(uvm_phase phase);
        super.check_phase(phase);
        
        // 执行最终的一致性检查
        if (total_transactions == 0) begin
            `uvm_warning("SRAM_SB", "No transactions received by scoreboard")
        end
        
        // 检查是否有严重错误
        if (fail_count > total_transactions * 0.1) begin // 超过10%的失败率
            `uvm_fatal("SRAM_SB", $sformatf("High failure rate detected: %0d/%0d (%.1f%%)", 
                      fail_count, total_transactions, (real'(fail_count)/real'(total_transactions))*100.0))
        end
    endfunction
    
endclass : sram_scoreboard

`endif // SRAM_SCOREBOARD_SV 