/**
 * @file sram_tb_top.sv
 * @brief SRAM UVM顶层测试台
 * @details 连接DUT与UVM验证环境
 */

`timescale 1ns/1ps

`include "sram_interface.sv"

module sram_tb_top;
    
    import uvm_pkg::*;
    import sram_pkg::*;
    
    `include "uvm_macros.svh"
    `include "sram_agent.sv"
    `include "sram_sequences.sv"
    `include "sram_scoreboard.sv"
    `include "sram_env.sv"
    `include "sram_test.sv"
    
    // 时钟和复位信号
    logic clk;
    logic rst_n;
    
    // 时钟生成
    initial begin
        clk = 0;
        forever #2.5 clk = ~clk; // 200MHz时钟
    end
    
    // 复位生成
    initial begin
        rst_n = 0;
        repeat(10) @(posedge clk);
        rst_n = 1;
    end
    
    // 实例化接口
    sram_interface sram_if(clk, rst_n);
    
    // 实例化DUT
    top dut (
        .ext_clk_200M(clk),
        .ext_clk_175M(clk),
        .ext_clk_218M(clk),
        .ext_rst_n(rst_n),
        .control(sram_if.control),
        .freq(sram_if.freq),
        .led(sram_if.led),
        .sram_ce0_n(sram_if.ce0_n),
        .sram_ce1_n(sram_if.ce1_n),
        .sram_we_n(sram_if.we_n),
        .sram_oe_n(sram_if.oe_n),
        .sram_addr(sram_if.addr),
        .sram_data(sram_if.data),
        .err_inj(sram_if.err_inj),
        .err_a(sram_if.err_a),
        .m_data_s2d(),
        .m_addr_s2d(),
        .err_sys_hit(sram_if.err_sys_hit),
        .err_counter(sram_if.err_counter),
        .fifo_wen(sram_if.fifo_wen),
        .err_addr(sram_if.err_addr),
        .err_data(sram_if.err_data),
        .cor_data(sram_if.cor_data),
        .done(sram_if.done)
    );
    
    // SRAM存储器模型（可选，用于更真实的仿真）
    sram_model sram_chip0 (
        .addr(sram_if.addr),
        .data(sram_if.data),
        .ce_n(sram_if.ce0_n),
        .we_n(sram_if.we_n),
        .oe_n(sram_if.oe_n),
        .clk(clk),
        .rst_n(rst_n)
    );
    
    sram_model sram_chip1 (
        .addr(sram_if.addr),
        .data(sram_if.data),
        .ce_n(sram_if.ce1_n),
        .we_n(sram_if.we_n),
        .oe_n(sram_if.oe_n),
        .clk(clk),
        .rst_n(rst_n)
    );
    
    // UVM配置和启动
    initial begin
        // 设置接口到config_db
        uvm_config_db#(virtual sram_interface)::set(uvm_root::get(), "*", "vif", sram_if);
        
        // 设置超时时间
        uvm_config_db#(int)::set(uvm_root::get(), "*", "timeout", 500000);
        
        // 运行测试
        run_test();
    end
    
    // 波形转储（可选）
    initial begin
        if ($test$plusargs("DUMP_VCD")) begin
            $dumpfile("sram_uvm_test.vcd");
            $dumpvars(0, sram_tb_top);
        end
    end
    
    // 监控和调试信息
    initial begin
        // 等待测试完成或超时
        #500ms;
        `uvm_fatal("TIMEOUT", "Test timeout after 500ms")
    end
    
endmodule

//=====================================================================
// 简化的SRAM存储器模型
//=====================================================================
module sram_model(
    input  logic [18:0] addr,
    inout  logic [39:0] data,
    input  logic        ce_n,
    input  logic        we_n,
    input  logic        oe_n,
    input  logic        clk,
    input  logic        rst_n
);
    
    // 存储器阵列
    logic [39:0] memory [0:2**19-1];
    logic [39:0] data_out;
    
    // 写操作
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            // 复位时清除部分存储器（为了仿真速度）
            for (int i = 0; i < 1000; i++) begin
                memory[i] <= 40'h0;
            end
        end else if (!ce_n && !we_n && oe_n) begin
            memory[addr] <= data;
        end
    end
    
    // 读操作
    always_comb begin
        if (!ce_n && we_n && !oe_n) begin
            data_out = memory[addr];
        end else begin
            data_out = 40'hZ;
        end
    end
    
    assign data = data_out;
    
endmodule 