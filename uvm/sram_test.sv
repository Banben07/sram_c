/**
 * @file sram_test.sv
 * @brief SRAM UVM测试用例
 * @details 定义各种测试场景和测试用例
 */

`ifndef SRAM_TEST_SV
`define SRAM_TEST_SV

//=====================================================================
// 基础测试类
//=====================================================================
class sram_base_test extends uvm_test;
    
    `uvm_component_utils(sram_base_test)
    
    // 环境实例
    sram_env m_env;
    
    // 配置对象
    sram_config cfg;
    
    function new(string name = "sram_base_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction
    
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        
        // 创建配置对象
        cfg = sram_config::type_id::create("cfg");
        configure_test();
        
        // 设置配置对象
        uvm_config_db#(sram_config)::set(this, "*", "cfg", cfg);
        
        // 创建环境
        m_env = sram_env::type_id::create("m_env", this);
        
        `uvm_info("SRAM_BASE_TEST", "Build phase completed", UVM_MEDIUM)
    endfunction
    
    virtual function void configure_test();
        // 基础配置
        cfg.is_active = 1;
        cfg.coverage_enable = 1;
        cfg.checks_enable = 1;
        cfg.num_transactions = 100;
        cfg.timeout_cycles = 10000;
        cfg.enable_error_injection = 1;
        cfg.enable_functional_test = 1;
        cfg.enable_timing_test = 1;
        cfg.enable_power_test = 0; // 功耗测试需要特殊硬件
        cfg.default_freq = 3'b000;
        cfg.addr_min = 19'h00000;
        cfg.addr_max = 19'h0FFFF; // 缩小地址范围以加快测试
    endfunction
    
    function void end_of_elaboration_phase(uvm_phase phase);
        super.end_of_elaboration_phase(phase);
        
        // 设置默认序列
        uvm_config_db#(uvm_object_wrapper)::set(this, "m_env.m_agent.m_sequencer.main_phase",
                                               "default_sequence", sram_random_sequence::type_id::get());
    endfunction
    
endclass : sram_base_test

//=====================================================================
// 基本读写测试
//=====================================================================
class sram_basic_test extends sram_base_test;
    
    `uvm_component_utils(sram_basic_test)
    
    function new(string name = "sram_basic_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction
    
    function void configure_test();
        super.configure_test();
        cfg.num_transactions = 50;
    endfunction
    
    function void end_of_elaboration_phase(uvm_phase phase);
        // 设置基本读写序列
        uvm_config_db#(uvm_object_wrapper)::set(this, "m_env.m_agent.m_sequencer.main_phase",
                                               "default_sequence", sram_basic_rw_sequence::type_id::get());
    endfunction
    
endclass : sram_basic_test

//=====================================================================
// 全地址测试
//=====================================================================
class sram_full_address_test extends sram_base_test;
    
    `uvm_component_utils(sram_full_address_test)
    
    function new(string name = "sram_full_address_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction
    
    function void configure_test();
        super.configure_test();
        cfg.num_transactions = 200;
        cfg.timeout_cycles = 50000;
    endfunction
    
    function void end_of_elaboration_phase(uvm_phase phase);
        // 设置全地址测试序列
        uvm_config_db#(uvm_object_wrapper)::set(this, "m_env.m_agent.m_sequencer.main_phase",
                                               "default_sequence", sram_full_address_sequence::type_id::get());
    endfunction
    
endclass : sram_full_address_test

//=====================================================================
// 数据模式测试
//=====================================================================
class sram_data_pattern_test extends sram_base_test;
    
    `uvm_component_utils(sram_data_pattern_test)
    
    function new(string name = "sram_data_pattern_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction
    
    function void configure_test();
        super.configure_test();
        cfg.num_transactions = 160; // 8种模式 × 20次
    endfunction
    
    function void end_of_elaboration_phase(uvm_phase phase);
        // 设置数据模式测试序列
        uvm_config_db#(uvm_object_wrapper)::set(this, "m_env.m_agent.m_sequencer.main_phase",
                                               "default_sequence", sram_data_pattern_sequence::type_id::get());
    endfunction
    
endclass : sram_data_pattern_test

//=====================================================================
// 错误注入测试
//=====================================================================
class sram_error_injection_test extends sram_base_test;
    
    `uvm_component_utils(sram_error_injection_test)
    
    function new(string name = "sram_error_injection_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction
    
    function void configure_test();
        super.configure_test();
        cfg.num_transactions = 90; // 3种错误类型 × 30次
        cfg.enable_error_injection = 1;
    endfunction
    
    function void end_of_elaboration_phase(uvm_phase phase);
        // 设置错误注入测试序列
        uvm_config_db#(uvm_object_wrapper)::set(this, "m_env.m_agent.m_sequencer.main_phase",
                                               "default_sequence", sram_error_injection_sequence::type_id::get());
    endfunction
    
endclass : sram_error_injection_test

//=====================================================================
// EDAC功能测试
//=====================================================================
class sram_edac_test extends sram_base_test;
    
    `uvm_component_utils(sram_edac_test)
    
    function new(string name = "sram_edac_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction
    
    function void configure_test();
        super.configure_test();
        cfg.num_transactions = 30;
        cfg.enable_error_injection = 1;
        cfg.timeout_cycles = 20000;
    endfunction
    
    function void end_of_elaboration_phase(uvm_phase phase);
        // 设置EDAC测试序列
        uvm_config_db#(uvm_object_wrapper)::set(this, "m_env.m_agent.m_sequencer.main_phase",
                                               "default_sequence", sram_edac_test_sequence::type_id::get());
    endfunction
    
endclass : sram_edac_test

//=====================================================================
// 功能测试
//=====================================================================
class sram_functional_test extends sram_base_test;
    
    `uvm_component_utils(sram_functional_test)
    
    function new(string name = "sram_functional_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction
    
    function void configure_test();
        super.configure_test();
        cfg.num_transactions = 24; // 8种模式 × 3种频率
        cfg.enable_functional_test = 1;
        cfg.timeout_cycles = 30000;
    endfunction
    
    function void end_of_elaboration_phase(uvm_phase phase);
        // 设置功能测试序列
        uvm_config_db#(uvm_object_wrapper)::set(this, "m_env.m_agent.m_sequencer.main_phase",
                                               "default_sequence", sram_functional_test_sequence::type_id::get());
    endfunction
    
endclass : sram_functional_test

//=====================================================================
// 压力测试
//=====================================================================
class sram_stress_test extends sram_base_test;
    
    `uvm_component_utils(sram_stress_test)
    
    function new(string name = "sram_stress_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction
    
    function void configure_test();
        super.configure_test();
        cfg.num_transactions = 500;
        cfg.timeout_cycles = 100000;
        cfg.enable_error_injection = 1;
        cfg.enable_functional_test = 1;
    endfunction
    
    function void end_of_elaboration_phase(uvm_phase phase);
        // 设置压力测试序列
        uvm_config_db#(uvm_object_wrapper)::set(this, "m_env.m_agent.m_sequencer.main_phase",
                                               "default_sequence", sram_stress_test_sequence::type_id::get());
    endfunction
    
endclass : sram_stress_test

//=====================================================================
// 综合测试（所有功能）
//=====================================================================
class sram_comprehensive_test extends sram_base_test;
    
    `uvm_component_utils(sram_comprehensive_test)
    
    function new(string name = "sram_comprehensive_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction
    
    function void configure_test();
        super.configure_test();
        cfg.num_transactions = 1000;
        cfg.timeout_cycles = 200000;
        cfg.enable_error_injection = 1;
        cfg.enable_functional_test = 1;
        cfg.enable_timing_test = 1;
        cfg.addr_max = 19'h7FFFF; // 使用全地址范围
    endfunction
    
    task run_phase(uvm_phase phase);
        sram_basic_rw_sequence        basic_seq;
        sram_full_address_sequence    addr_seq;
        sram_data_pattern_sequence    pattern_seq;
        sram_error_injection_sequence error_seq;
        sram_edac_test_sequence       edac_seq;
        sram_functional_test_sequence func_seq;
        sram_stress_test_sequence     stress_seq;
        
        phase.raise_objection(this);
        
        `uvm_info("COMPREHENSIVE_TEST", "Starting comprehensive SRAM test", UVM_LOW)
        
        // 阶段1：基本读写测试
        `uvm_info("COMPREHENSIVE_TEST", "Phase 1: Basic Read/Write Test", UVM_LOW)
        basic_seq = sram_basic_rw_sequence::type_id::create("basic_seq");
        basic_seq.num_trans = 20;
        basic_seq.start(m_env.m_agent.m_sequencer);
        
        // 阶段2：数据模式测试
        `uvm_info("COMPREHENSIVE_TEST", "Phase 2: Data Pattern Test", UVM_LOW)
        pattern_seq = sram_data_pattern_sequence::type_id::create("pattern_seq");
        pattern_seq.num_trans = 64;
        pattern_seq.start(m_env.m_agent.m_sequencer);
        
        // 阶段3：错误注入测试
        `uvm_info("COMPREHENSIVE_TEST", "Phase 3: Error Injection Test", UVM_LOW)
        error_seq = sram_error_injection_sequence::type_id::create("error_seq");
        error_seq.num_trans = 30;
        error_seq.start(m_env.m_agent.m_sequencer);
        
        // 阶段4：EDAC测试
        `uvm_info("COMPREHENSIVE_TEST", "Phase 4: EDAC Functionality Test", UVM_LOW)
        edac_seq = sram_edac_test_sequence::type_id::create("edac_seq");
        edac_seq.num_trans = 15;
        edac_seq.start(m_env.m_agent.m_sequencer);
        
        // 阶段5：功能测试
        `uvm_info("COMPREHENSIVE_TEST", "Phase 5: Functional Test", UVM_LOW)
        func_seq = sram_functional_test_sequence::type_id::create("func_seq");
        func_seq.start(m_env.m_agent.m_sequencer);
        
        // 阶段6：地址范围测试
        `uvm_info("COMPREHENSIVE_TEST", "Phase 6: Address Range Test", UVM_LOW)
        addr_seq = sram_full_address_sequence::type_id::create("addr_seq");
        addr_seq.num_trans = 100;
        addr_seq.start(m_env.m_agent.m_sequencer);
        
        // 阶段7：压力测试
        `uvm_info("COMPREHENSIVE_TEST", "Phase 7: Stress Test", UVM_LOW)
        stress_seq = sram_stress_test_sequence::type_id::create("stress_seq");
        stress_seq.start(m_env.m_agent.m_sequencer);
        
        `uvm_info("COMPREHENSIVE_TEST", "Comprehensive SRAM test completed", UVM_LOW)
        
        phase.drop_objection(this);
    endtask
    
endclass : sram_comprehensive_test

`endif // SRAM_TEST_SV 