/**
 * @file sram_sequences.sv
 * @brief SRAM UVM测试序列
 * @details 包含各种测试场景的序列实现
 */

`ifndef SRAM_SEQUENCES_SV
`define SRAM_SEQUENCES_SV

//=====================================================================
// 基础序列类
//=====================================================================
class sram_base_sequence extends uvm_sequence #(sram_transaction);
    
    `uvm_object_utils(sram_base_sequence)
    
    // 配置参数
    rand int num_trans = 10;
    sram_config cfg;
    
    constraint c_num_trans_reasonable {
        num_trans inside {[1:100]};
    }
    
    function new(string name = "sram_base_sequence");
        super.new(name);
    endfunction
    
    task pre_body();
        if (starting_phase != null) begin
            starting_phase.raise_objection(this);
        end
    endtask
    
    task post_body();
        if (starting_phase != null) begin
            starting_phase.drop_objection(this);
        end
    endtask
    
endclass : sram_base_sequence

//=====================================================================
// 基本读写序列
//=====================================================================
class sram_basic_rw_sequence extends sram_base_sequence;
    
    `uvm_object_utils(sram_basic_rw_sequence)
    
    function new(string name = "sram_basic_rw_sequence");
        super.new(name);
    endfunction
    
    virtual task body();
        sram_transaction trans;
        
        `uvm_info("BASIC_RW_SEQ", $sformatf("Starting basic read/write sequence with %0d transactions", num_trans), UVM_MEDIUM)
        
        repeat(num_trans) begin
            // 写操作
            `uvm_do_with(trans, {
                operation == SRAM_WRITE;
                chip_select inside {CHIP_0, CHIP_1};
                data_pattern == DATA_RANDOM;
            })
            
            // 读操作 - 读取同一地址
            `uvm_do_with(trans, {
                operation == SRAM_READ;
                addr == trans.addr;
                chip_select == trans.chip_select;
            })
        end
        
        `uvm_info("BASIC_RW_SEQ", "Basic read/write sequence completed", UVM_MEDIUM)
    endtask
    
endclass : sram_basic_rw_sequence

//=====================================================================
// 全地址测试序列
//=====================================================================
class sram_full_address_sequence extends sram_base_sequence;
    
    `uvm_object_utils(sram_full_address_sequence)
    
    // 测试模式
    rand sram_data_pattern_e test_pattern;
    
    constraint c_pattern_valid {
        test_pattern inside {DATA_ALL_ZEROS, DATA_ALL_ONES, DATA_CHECKERBOARD, 
                           DATA_INVERTED_CHECKERBOARD, DATA_WALKING_ONES, 
                           DATA_WALKING_ZEROS, DATA_PRIME_NUMBERS, DATA_INVERTED_PRIME};
    }
    
    function new(string name = "sram_full_address_sequence");
        super.new(name);
    endfunction
    
    virtual task body();
        sram_transaction trans;
        bit [18:0] addr_start, addr_end, addr_step;
        
        `uvm_info("FULL_ADDR_SEQ", $sformatf("Starting full address test with pattern: %s", test_pattern.name()), UVM_MEDIUM)
        
        // 配置地址范围和步长
        addr_start = 19'h00000;
        addr_end = 19'h7FFFF;
        addr_step = (addr_end - addr_start) / num_trans;
        if (addr_step == 0) addr_step = 1;
        
        for (bit [18:0] addr = addr_start; addr <= addr_end; addr += addr_step) begin
            // 对两个芯片都进行测试
            foreach ({CHIP_0, CHIP_1}[i]) begin
                sram_chip_select_e chip = (i == 0) ? CHIP_0 : CHIP_1;
                
                // 写操作
                `uvm_do_with(trans, {
                    operation == SRAM_WRITE;
                    addr == local::addr;
                    chip_select == chip;
                    data_pattern == local::test_pattern;
                })
                
                // 读操作验证
                `uvm_do_with(trans, {
                    operation == SRAM_READ;
                    addr == local::addr;
                    chip_select == chip;
                })
            end
        end
        
        `uvm_info("FULL_ADDR_SEQ", "Full address test completed", UVM_MEDIUM)
    endtask
    
endclass : sram_full_address_sequence

//=====================================================================
// 数据模式测试序列
//=====================================================================
class sram_data_pattern_sequence extends sram_base_sequence;
    
    `uvm_object_utils(sram_data_pattern_sequence)
    
    function new(string name = "sram_data_pattern_sequence");
        super.new(name);
    endfunction
    
    virtual task body();
        sram_transaction trans;
        sram_data_pattern_e patterns[] = {
            DATA_ALL_ZEROS,
            DATA_ALL_ONES,
            DATA_CHECKERBOARD,
            DATA_INVERTED_CHECKERBOARD,
            DATA_WALKING_ONES,
            DATA_WALKING_ZEROS,
            DATA_PRIME_NUMBERS,
            DATA_INVERTED_PRIME
        };
        
        `uvm_info("DATA_PATTERN_SEQ", "Starting data pattern test", UVM_MEDIUM)
        
        foreach (patterns[i]) begin
            repeat(num_trans / patterns.size()) begin
                // 写操作
                `uvm_do_with(trans, {
                    operation == SRAM_WRITE;
                    chip_select inside {CHIP_0, CHIP_1};
                    data_pattern == patterns[i];
                })
                
                // 读操作验证
                `uvm_do_with(trans, {
                    operation == SRAM_READ;
                    addr == trans.addr;
                    chip_select == trans.chip_select;
                })
            end
        end
        
        `uvm_info("DATA_PATTERN_SEQ", "Data pattern test completed", UVM_MEDIUM)
    endtask
    
endclass : sram_data_pattern_sequence

//=====================================================================
// 错误注入测试序列
//=====================================================================
class sram_error_injection_sequence extends sram_base_sequence;
    
    `uvm_object_utils(sram_error_injection_sequence)
    
    function new(string name = "sram_error_injection_sequence");
        super.new(name);
    endfunction
    
    virtual task body();
        sram_transaction trans;
        sram_error_type_e error_types[] = {
            SINGLE_BIT_ERROR,
            DOUBLE_BIT_ERROR,
            TRIPLE_BIT_ERROR
        };
        
        `uvm_info("ERROR_INJ_SEQ", "Starting error injection test", UVM_MEDIUM)
        
        foreach (error_types[i]) begin
            repeat(num_trans / error_types.size()) begin
                
                // 先写入正常数据
                `uvm_do_with(trans, {
                    operation == SRAM_WRITE;
                    chip_select inside {CHIP_0, CHIP_1};
                    data_pattern == DATA_RANDOM;
                })
                
                // 执行错误注入
                `uvm_do_with(trans, {
                    operation == ERROR_INJECTION;
                    error_type == error_types[i];
                    addr == trans.addr;
                    chip_select == trans.chip_select;
                })
                
                // 读取并观察错误处理
                `uvm_do_with(trans, {
                    operation == SRAM_READ;
                    addr == trans.addr;
                    chip_select == trans.chip_select;
                })
                
                // 读取错误计数器
                `uvm_do_with(trans, {
                    operation == ERROR_COUNTER_READ;
                    error_type == error_types[i];
                    chip_select == trans.chip_select;
                })
            end
        end
        
        `uvm_info("ERROR_INJ_SEQ", "Error injection test completed", UVM_MEDIUM)
    endtask
    
endclass : sram_error_injection_sequence

//=====================================================================
// EDAC功能测试序列
//=====================================================================
class sram_edac_test_sequence extends sram_base_sequence;
    
    `uvm_object_utils(sram_edac_test_sequence)
    
    function new(string name = "sram_edac_test_sequence");
        super.new(name);
    endfunction
    
    virtual task body();
        sram_transaction trans;
        
        `uvm_info("EDAC_TEST_SEQ", "Starting EDAC functionality test", UVM_MEDIUM)
        
        repeat(num_trans) begin
            // 第1阶段：正常写入测试
            `uvm_do_with(trans, {
                operation == SRAM_WRITE;
                chip_select inside {CHIP_0, CHIP_1};
                data_pattern inside {DATA_ALL_ZEROS, DATA_ALL_ONES, DATA_CHECKERBOARD};
            })
            
            // 第2阶段：注入单比特错误（应该被纠正）
            `uvm_do_with(trans, {
                operation == ERROR_INJECTION;
                error_type == SINGLE_BIT_ERROR;
                addr == trans.addr;
                chip_select == trans.chip_select;
            })
            
            // 第3阶段：读取并验证纠错
            `uvm_do_with(trans, {
                operation == SRAM_READ;
                addr == trans.addr;
                chip_select == trans.chip_select;
            })
            
            // 第4阶段：注入双比特错误（应该被检测但可能不能纠正）
            `uvm_do_with(trans, {
                operation == ERROR_INJECTION;
                error_type == DOUBLE_BIT_ERROR;
                addr == trans.addr;
                chip_select == trans.chip_select;
            })
            
            // 第5阶段：读取并观察错误检测
            `uvm_do_with(trans, {
                operation == SRAM_READ;
                addr == trans.addr;
                chip_select == trans.chip_select;
            })
            
            // 第6阶段：注入三比特错误（应该触发ERR_SYS）
            `uvm_do_with(trans, {
                operation == ERROR_INJECTION;
                error_type == TRIPLE_BIT_ERROR;
                addr == trans.addr;
                chip_select == trans.chip_select;
            })
            
            // 第7阶段：读取并观察系统错误信号
            `uvm_do_with(trans, {
                operation == SRAM_READ;
                addr == trans.addr;
                chip_select == trans.chip_select;
            })
            
            // 第8阶段：读取所有错误计数器
            foreach ({SINGLE_BIT_ERROR, DOUBLE_BIT_ERROR, TRIPLE_BIT_ERROR}[j]) begin
                `uvm_do_with(trans, {
                    operation == ERROR_COUNTER_READ;
                    error_type == {SINGLE_BIT_ERROR, DOUBLE_BIT_ERROR, TRIPLE_BIT_ERROR}[j];
                    chip_select == trans.chip_select;
                })
            end
        end
        
        `uvm_info("EDAC_TEST_SEQ", "EDAC functionality test completed", UVM_MEDIUM)
    endtask
    
endclass : sram_edac_test_sequence

//=====================================================================
// 功能测试序列
//=====================================================================
class sram_functional_test_sequence extends sram_base_sequence;
    
    `uvm_object_utils(sram_functional_test_sequence)
    
    function new(string name = "sram_functional_test_sequence");
        super.new(name);
    endfunction
    
    virtual task body();
        sram_transaction trans;
        sram_data_pattern_e patterns[] = {
            DATA_ALL_ZEROS,
            DATA_ALL_ONES,
            DATA_CHECKERBOARD,
            DATA_INVERTED_CHECKERBOARD,
            DATA_WALKING_ONES,
            DATA_WALKING_ZEROS,
            DATA_PRIME_NUMBERS,
            DATA_INVERTED_PRIME
        };
        
        `uvm_info("FUNC_TEST_SEQ", "Starting comprehensive functional test", UVM_MEDIUM)
        
        foreach (patterns[i]) begin
            // 对每种数据模式进行功能测试
            `uvm_do_with(trans, {
                operation == FUNCTIONAL_TEST;
                data_pattern == patterns[i];
                chip_select inside {CHIP_0, CHIP_1};
                freq inside {3'b000, 3'b001, 3'b010}; // 测试不同频率
            })
            
            // 检查测试结果
            if (!trans.transaction_ok) begin
                `uvm_error("FUNC_TEST_SEQ", $sformatf("Functional test failed for pattern %s", patterns[i].name()))
            end
        end
        
        `uvm_info("FUNC_TEST_SEQ", "Comprehensive functional test completed", UVM_MEDIUM)
    endtask
    
endclass : sram_functional_test_sequence

//=====================================================================
// 压力测试序列
//=====================================================================
class sram_stress_test_sequence extends sram_base_sequence;
    
    `uvm_object_utils(sram_stress_test_sequence)
    
    rand int burst_length;
    rand int num_bursts;
    
    constraint c_stress_params {
        burst_length inside {[10:50]};
        num_bursts inside {[5:20]};
        burst_length * num_bursts <= 1000;
    }
    
    function new(string name = "sram_stress_test_sequence");
        super.new(name);
    endfunction
    
    virtual task body();
        sram_transaction trans;
        
        `uvm_info("STRESS_TEST_SEQ", $sformatf("Starting stress test: %0d bursts of %0d transactions", num_bursts, burst_length), UVM_MEDIUM)
        
        repeat(num_bursts) begin
            // 随机操作序列
            repeat(burst_length) begin
                `uvm_do_with(trans, {
                    operation inside {SRAM_WRITE, SRAM_READ, ERROR_INJECTION};
                    if (operation == ERROR_INJECTION) {
                        error_type inside {SINGLE_BIT_ERROR, DOUBLE_BIT_ERROR, TRIPLE_BIT_ERROR};
                    }
                    chip_select inside {CHIP_0, CHIP_1};
                    pre_delay inside {[0:3]};
                    post_delay inside {[0:3]};
                })
            end
            
            // burst间隔
            repeat($urandom_range(5, 15)) begin
                `uvm_do_with(trans, {
                    operation == SRAM_STANDBY;
                })
            end
        end
        
        `uvm_info("STRESS_TEST_SEQ", "Stress test completed", UVM_MEDIUM)
    endtask
    
endclass : sram_stress_test_sequence

//=====================================================================
// 随机测试序列
//=====================================================================
class sram_random_sequence extends sram_base_sequence;
    
    `uvm_object_utils(sram_random_sequence)
    
    function new(string name = "sram_random_sequence");
        super.new(name);
    endfunction
    
    virtual task body();
        sram_transaction trans;
        
        `uvm_info("RANDOM_SEQ", $sformatf("Starting random sequence with %0d transactions", num_trans), UVM_MEDIUM)
        
        repeat(num_trans) begin
            `uvm_do(trans) // 完全随机化的事务
        end
        
        `uvm_info("RANDOM_SEQ", "Random sequence completed", UVM_MEDIUM)
    endtask
    
endclass : sram_random_sequence

`endif // SRAM_SEQUENCES_SV 