/**
 * @file sram_env.sv
 * @brief SRAM UVM环境
 * @details 集成所有UVM组件，构建完整的验证环境
 */

`ifndef SRAM_ENV_SV
`define SRAM_ENV_SV

//=====================================================================
// SRAM UVM环境
//=====================================================================
class sram_env extends uvm_env;
    
    `uvm_component_utils(sram_env)
    
    // 环境组件
    sram_agent      m_agent;
    sram_scoreboard m_scoreboard;
    
    // 配置对象
    sram_config cfg;
    
    function new(string name = "sram_env", uvm_component parent = null);
        super.new(name, parent);
    endfunction
    
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        
        // 获取配置对象
        if (!uvm_config_db#(sram_config)::get(this, "", "cfg", cfg)) begin
            `uvm_info("SRAM_ENV", "No config found, creating default config", UVM_LOW)
            cfg = sram_config::type_id::create("cfg");
        end
        
        // 设置配置对象给子组件
        uvm_config_db#(sram_config)::set(this, "*", "cfg", cfg);
        
        // 创建组件
        m_agent = sram_agent::type_id::create("m_agent", this);
        m_scoreboard = sram_scoreboard::type_id::create("m_scoreboard", this);
        
        `uvm_info("SRAM_ENV", "Build phase completed", UVM_MEDIUM)
    endfunction
    
    function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        
        // 连接monitor的分析端口到scoreboard
        m_agent.m_monitor.item_collected_port.connect(m_scoreboard.item_collected_export);
        
        `uvm_info("SRAM_ENV", "Connect phase completed", UVM_MEDIUM)
    endfunction
    
    function void end_of_elaboration_phase(uvm_phase phase);
        super.end_of_elaboration_phase(phase);
        
        // 打印拓扑结构
        if (cfg.checks_enable) begin
            this.print();
        end
    endfunction
    
endclass : sram_env

`endif // SRAM_ENV_SV 