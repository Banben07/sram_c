/**
 * @file sram_agent.sv
 * @brief SRAM UVM Agent实现
 * @details 包含Driver、Monitor和Sequencer组件
 */

`ifndef SRAM_AGENT_SV
`define SRAM_AGENT_SV

//=====================================================================
// SRAM Sequencer
//=====================================================================
class sram_sequencer extends uvm_sequencer #(sram_transaction);
    
    `uvm_component_utils(sram_sequencer)
    
    function new(string name = "sram_sequencer", uvm_component parent = null);
        super.new(name, parent);
    endfunction
    
endclass : sram_sequencer

//=====================================================================
// SRAM Driver
//=====================================================================
class sram_driver extends uvm_driver #(sram_transaction);
    
    `uvm_component_utils(sram_driver)
    
    // 虚接口
    virtual sram_interface vif;
    
    // 配置对象
    sram_config cfg;
    
    function new(string name = "sram_driver", uvm_component parent = null);
        super.new(name, parent);
    endfunction
    
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        
        if (!uvm_config_db#(virtual sram_interface)::get(this, "", "vif", vif)) begin
            `uvm_fatal("NOVIF", "Virtual interface not found")
        end
        
        if (!uvm_config_db#(sram_config)::get(this, "", "cfg", cfg)) begin
            `uvm_fatal("NOCFG", "Configuration object not found")
        end
    endfunction
    
    function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
    endfunction
    
    task run_phase(uvm_phase phase);
        super.run_phase(phase);
        
        // 初始化接口
        initialize_interface();
        
        forever begin
            seq_item_port.get_next_item(req);
            drive_transaction(req);
            seq_item_port.item_done();
        end
    endtask
    
    // 初始化接口信号
    task initialize_interface();
        vif.reset_interface();
        @(posedge vif.rst_n);
        repeat(5) @(posedge vif.clk);
    endtask
    
    // 驱动事务
    task drive_transaction(sram_transaction trans);
        `uvm_info("SRAM_DRIVER", $sformatf("Driving transaction: %s", trans.convert2string()), UVM_HIGH)
        
        // 前延时
        if (trans.pre_delay > 0) begin
            repeat(trans.pre_delay) @(posedge vif.clk);
        end
        
        case (trans.operation)
            SRAM_WRITE: drive_write(trans);
            SRAM_READ: drive_read(trans);
            SRAM_STANDBY: drive_standby(trans);
            ERROR_INJECTION: drive_error_injection(trans);
            ERROR_COUNTER_READ: drive_error_counter_read(trans);
            FUNCTIONAL_TEST: drive_functional_test(trans);
            default: `uvm_error("SRAM_DRIVER", "Unknown operation type")
        endcase
        
        // 后延时
        if (trans.post_delay > 0) begin
            repeat(trans.post_delay) @(posedge vif.clk);
        end
    endtask
    
    // 写操作
    task drive_write(sram_transaction trans);
        bit [39:0] write_data;
        
        @(posedge vif.clk);
        
        // 设置地址和数据
        vif.addr <= trans.addr;
        write_data = trans.get_pattern_data();
        vif.data <= write_data;
        
        // 设置控制信号
        set_chip_select(trans.chip_select);
        vif.we_n <= 1'b0;  // 写使能
        vif.oe_n <= 1'b1;  // 禁用输出
        vif.err_a <= 1'b0; // 正常操作
        
        @(posedge vif.clk);
        
        // 结束写操作
        vif.we_n <= 1'b1;
        set_chip_select(NO_CHIP);
        
        @(posedge vif.clk);
        
        `uvm_info("SRAM_DRIVER", $sformatf("Write: addr=0x%h, data=0x%h", trans.addr, write_data), UVM_MEDIUM)
    endtask
    
    // 读操作
    task drive_read(sram_transaction trans);
        @(posedge vif.clk);
        
        // 设置地址
        vif.addr <= trans.addr;
        
        // 设置控制信号
        set_chip_select(trans.chip_select);
        vif.we_n <= 1'b1;  // 禁用写
        vif.oe_n <= 1'b0;  // 输出使能
        vif.err_a <= 1'b0; // 正常操作
        
        // 等待数据稳定
        repeat(2) @(posedge vif.clk);
        
        // 读取数据
        trans.read_data = vif.data;
        
        // 结束读操作
        vif.oe_n <= 1'b1;
        set_chip_select(NO_CHIP);
        
        @(posedge vif.clk);
        
        `uvm_info("SRAM_DRIVER", $sformatf("Read: addr=0x%h, data=0x%h", trans.addr, trans.read_data), UVM_MEDIUM)
    endtask
    
    // 待机操作
    task drive_standby(sram_transaction trans);
        @(posedge vif.clk);
        
        // 设置所有控制信号为非激活状态
        vif.ce0_n <= 1'b1;
        vif.ce1_n <= 1'b1;
        vif.we_n <= 1'b1;
        vif.oe_n <= 1'b1;
        vif.err_a <= 1'b0;
        
        repeat(10) @(posedge vif.clk);
        
        `uvm_info("SRAM_DRIVER", "Standby operation completed", UVM_MEDIUM)
    endtask
    
    // 错误注入操作
    task drive_error_injection(sram_transaction trans);
        @(posedge vif.clk);
        
        // 设置错误注入控制
        case (trans.error_type)
            SINGLE_BIT_ERROR: vif.err_inj <= 2'b01;
            DOUBLE_BIT_ERROR: vif.err_inj <= 2'b10;
            TRIPLE_BIT_ERROR: vif.err_inj <= 2'b11;
            default: vif.err_inj <= 2'b00;
        endcase
        
        // 设置控制信号
        vif.control <= trans.get_control_word();
        
        // 等待操作完成
        wait(vif.done == 1'b1);
        
        // 清除错误注入
        vif.err_inj <= 2'b00;
        vif.control <= 15'h0;
        
        @(posedge vif.clk);
        
        `uvm_info("SRAM_DRIVER", $sformatf("Error injection: type=%s", trans.error_type.name()), UVM_MEDIUM)
    endtask
    
    // 错误计数器读取操作
    task drive_error_counter_read(sram_transaction trans);
        @(posedge vif.clk);
        
        // 设置ERR_A信号
        vif.err_a <= 1'b1;
        
        // 设置地址读取对应的错误计数器
        case (trans.error_type)
            SINGLE_BIT_ERROR: vif.addr <= 19'h00001;
            DOUBLE_BIT_ERROR: vif.addr <= 19'h00002;
            TRIPLE_BIT_ERROR: vif.addr <= 19'h00003;
            default: vif.addr <= 19'h00000; // 错误地址寄存器
        endcase
        
        // 设置控制信号
        set_chip_select(trans.chip_select);
        vif.we_n <= 1'b1;
        vif.oe_n <= 1'b0;
        
        // 等待数据稳定
        repeat(2) @(posedge vif.clk);
        
        // 读取错误计数器
        trans.err_counter = vif.data[19:0];
        
        // 清除控制信号
        vif.err_a <= 1'b0;
        vif.oe_n <= 1'b1;
        set_chip_select(NO_CHIP);
        
        @(posedge vif.clk);
        
        `uvm_info("SRAM_DRIVER", $sformatf("Error counter read: type=%s, count=%0d", 
                  trans.error_type.name(), trans.err_counter), UVM_MEDIUM)
    endtask
    
    // 功能测试操作
    task drive_functional_test(sram_transaction trans);
        @(posedge vif.clk);
        
        // 设置控制信号进行全地址测试
        vif.control <= trans.get_control_word();
        vif.freq <= trans.freq;
        
        // 等待测试完成
        wait(vif.done == 1'b1);
        
        // 检查LED状态
        trans.transaction_ok = (vif.led == 1'b0);
        
        // 清除控制信号
        vif.control <= 15'h0;
        
        @(posedge vif.clk);
        
        `uvm_info("SRAM_DRIVER", $sformatf("Functional test: pattern=%s, result=%s", 
                  trans.data_pattern.name(), trans.transaction_ok ? "PASS" : "FAIL"), UVM_MEDIUM)
    endtask
    
    // 设置芯片选择信号
    task set_chip_select(sram_chip_select_e chip);
        case (chip)
            CHIP_0: begin
                vif.ce0_n <= 1'b0;
                vif.ce1_n <= 1'b1;
            end
            CHIP_1: begin
                vif.ce0_n <= 1'b1;
                vif.ce1_n <= 1'b0;
            end
            NO_CHIP: begin
                vif.ce0_n <= 1'b1;
                vif.ce1_n <= 1'b1;
            end
        endcase
    endtask
    
endclass : sram_driver

//=====================================================================
// SRAM Monitor
//=====================================================================
class sram_monitor extends uvm_monitor;
    
    `uvm_component_utils(sram_monitor)
    
    // 虚接口
    virtual sram_interface vif;
    
    // 配置对象
    sram_config cfg;
    
    // 分析端口
    uvm_analysis_port #(sram_transaction) item_collected_port;
    
    // 覆盖率
    sram_transaction trans_for_coverage;
    
    function new(string name = "sram_monitor", uvm_component parent = null);
        super.new(name, parent);
        item_collected_port = new("item_collected_port", this);
    endfunction
    
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        
        if (!uvm_config_db#(virtual sram_interface)::get(this, "", "vif", vif)) begin
            `uvm_fatal("NOVIF", "Virtual interface not found")
        end
        
        if (!uvm_config_db#(sram_config)::get(this, "", "cfg", cfg)) begin
            `uvm_fatal("NOCFG", "Configuration object not found")
        end
        
        trans_for_coverage = sram_transaction::type_id::create("trans_for_coverage");
    endfunction
    
    task run_phase(uvm_phase phase);
        super.run_phase(phase);
        
        forever begin
            collect_transaction();
        end
    endtask
    
    // 收集事务
    task collect_transaction();
        sram_transaction trans;
        
        // 等待有效操作
        wait_for_valid_operation();
        
        trans = sram_transaction::type_id::create("monitored_trans");
        
        // 收集信号
        collect_signals(trans);
        
        // 发送到分析端口
        item_collected_port.write(trans);
        
        // 更新覆盖率
        if (cfg.coverage_enable) begin
            update_coverage(trans);
        end
        
        `uvm_info("SRAM_MONITOR", $sformatf("Collected transaction: %s", trans.convert2string()), UVM_HIGH)
    endtask
    
    // 等待有效操作
    task wait_for_valid_operation();
        do begin
            @(posedge vif.clk);
        end while ((vif.ce0_n == 1'b1) && (vif.ce1_n == 1'b1) && (vif.control == 15'h0));
    endtask
    
    // 收集信号
    task collect_signals(sram_transaction trans);
        // 收集基本信号
        trans.addr = vif.addr;
        trans.data = vif.data;
        trans.control = vif.control;
        trans.freq = vif.freq;
        
        // 确定操作类型
        if (vif.err_a == 1'b1) begin
            trans.operation = ERROR_COUNTER_READ;
        end else if (vif.err_inj != 2'b00) begin
            trans.operation = ERROR_INJECTION;
            case (vif.err_inj)
                2'b01: trans.error_type = SINGLE_BIT_ERROR;
                2'b10: trans.error_type = DOUBLE_BIT_ERROR;
                2'b11: trans.error_type = TRIPLE_BIT_ERROR;
                default: trans.error_type = NO_ERROR;
            endcase
        end else if (vif.control != 15'h0) begin
            trans.operation = FUNCTIONAL_TEST;
        end else if ((vif.ce0_n == 1'b0) || (vif.ce1_n == 1'b0)) begin
            if (vif.we_n == 1'b0) begin
                trans.operation = SRAM_WRITE;
            end else begin
                trans.operation = SRAM_READ;
            end
        end else begin
            trans.operation = SRAM_STANDBY;
        end
        
        // 确定芯片选择
        if ((vif.ce0_n == 1'b0) && (vif.ce1_n == 1'b1)) begin
            trans.chip_select = CHIP_0;
        end else if ((vif.ce0_n == 1'b1) && (vif.ce1_n == 1'b0)) begin
            trans.chip_select = CHIP_1;
        end else begin
            trans.chip_select = NO_CHIP;
        end
        
        // 收集响应信号
        trans.err_sys = vif.err_sys;
        trans.err_counter = vif.err_counter;
        trans.err_addr = vif.err_addr;
        trans.err_data = vif.err_data;
        trans.cor_data = vif.cor_data;
        trans.transaction_ok = (vif.led == 1'b0);
        
        // 等待操作完成
        if (trans.operation == FUNCTIONAL_TEST) begin
            wait(vif.done == 1'b1);
        end else begin
            repeat(3) @(posedge vif.clk);
        end
    endtask
    
    // 更新覆盖率
    function void update_coverage(sram_transaction trans);
        trans_for_coverage.copy(trans);
    endfunction
    
endclass : sram_monitor

//=====================================================================
// SRAM Agent
//=====================================================================
class sram_agent extends uvm_agent;
    
    `uvm_component_utils(sram_agent)
    
    // 组件
    sram_sequencer m_sequencer;
    sram_driver    m_driver;
    sram_monitor   m_monitor;
    
    // 配置对象
    sram_config cfg;
    
    function new(string name = "sram_agent", uvm_component parent = null);
        super.new(name, parent);
    endfunction
    
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        
        if (!uvm_config_db#(sram_config)::get(this, "", "cfg", cfg)) begin
            `uvm_fatal("NOCFG", "Configuration object not found")
        end
        
        // 创建monitor（总是需要）
        m_monitor = sram_monitor::type_id::create("m_monitor", this);
        
        // 根据配置创建active组件
        if (cfg.is_active == UVM_ACTIVE) begin
            m_sequencer = sram_sequencer::type_id::create("m_sequencer", this);
            m_driver = sram_driver::type_id::create("m_driver", this);
        end
    endfunction
    
    function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        
        // 连接driver和sequencer
        if (cfg.is_active == UVM_ACTIVE) begin
            m_driver.seq_item_port.connect(m_sequencer.seq_item_export);
        end
    endfunction
    
endclass : sram_agent

`endif // SRAM_AGENT_SV 