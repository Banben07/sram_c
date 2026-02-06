`timescale 1ns/1ps

module apb_slave_fifo_tb;

  parameter SRAM_ADDR_WIDTH = 19;
  parameter SRAM_DATA_WIDTH = 40;
  parameter APB_DATA_WIDTH  = 32;
  parameter APB_ADDR_WIDTH  = 32;

  // Base地址
  parameter BASE_ADDR_0 = 32'h43c0_0000;
  parameter ERR_ADDR_REG_OFFSET_0 = 32'h10;

  reg clk, resetn;

  // APB0
  reg  [APB_ADDR_WIDTH-1:0] s_apb_paddr_0;
  reg                       s_apb_penable_0;
  reg                       s_apb_psel_0;
  reg  [APB_DATA_WIDTH-1:0] s_apb_pwdata_0;
  reg                       s_apb_pwrite_0;
  wire [APB_DATA_WIDTH-1:0] s_apb_prdata_0;
  wire                      s_apb_pready_0;
  wire                      s_apb_pslverr_0;

  // FIFO输入
  reg  [SRAM_ADDR_WIDTH-1:0] err_addr_0;
  reg                        fifo_wen_0;

  // 其他信号（置零即可）
  wire [14:0] control_0;
  wire freq_0;
  reg  [SRAM_DATA_WIDTH-1:0] m_data_s2d_0 = 0;
  reg  [SRAM_DATA_WIDTH-1:0] err_data_0   = 0;
  reg  [SRAM_DATA_WIDTH-1:0] cor_data_0   = 0;

  // unused port
  wire [APB_DATA_WIDTH-1:0] s_apb_prdata_1;
  wire s_apb_pready_1, s_apb_pslverr_1;
  reg  [APB_ADDR_WIDTH-1:0] s_apb_paddr_1 = 0;
  reg  s_apb_penable_1 = 0;
  reg  s_apb_psel_1 = 0;
  reg  [APB_DATA_WIDTH-1:0] s_apb_pwdata_1 = 0;
  reg  s_apb_pwrite_1 = 0;
  reg  fifo_wen_1 = 0;
  reg  [SRAM_DATA_WIDTH-1:0] m_data_s2d_1 = 0;
  reg  [SRAM_ADDR_WIDTH-1:0] err_addr_1 = 0;
  reg  [SRAM_DATA_WIDTH-1:0] err_data_1 = 0;
  reg  [SRAM_DATA_WIDTH-1:0] cor_data_1 = 0;
  wire [14:0] control_1;
  wire freq_1;

  // 实例化 DUT
  apb_slave #(
              .SRAM_ADDR_WIDTH(SRAM_ADDR_WIDTH),
              .SRAM_DATA_WIDTH(SRAM_DATA_WIDTH),
              .APB_DATA_WIDTH(APB_DATA_WIDTH),
              .APB_ADDR_WIDTH(APB_ADDR_WIDTH)
            ) dut (
              .resetn(resetn),
              .clk(clk),
              .s_apb_paddr_0(s_apb_paddr_0),
              .s_apb_penable_0(s_apb_penable_0),
              .s_apb_psel_0(s_apb_psel_0),
              .s_apb_pwdata_0(s_apb_pwdata_0),
              .s_apb_pwrite_0(s_apb_pwrite_0),
              .s_apb_prdata_0(s_apb_prdata_0),
              .s_apb_pready_0(s_apb_pready_0),
              .s_apb_pslverr_0(s_apb_pslverr_0),
              .s_apb_paddr_1(s_apb_paddr_1),
              .s_apb_penable_1(s_apb_penable_1),
              .s_apb_psel_1(s_apb_psel_1),
              .s_apb_pwdata_1(s_apb_pwdata_1),
              .s_apb_pwrite_1(s_apb_pwrite_1),
              .s_apb_prdata_1(s_apb_prdata_1),
              .s_apb_pready_1(s_apb_pready_1),
              .s_apb_pslverr_1(s_apb_pslverr_1),
              .m_data_s2d_0(m_data_s2d_0),
              .fifo_wen_0(fifo_wen_0),
              .err_addr_0(err_addr_0),
              .err_data_0(err_data_0),
              .cor_data_0(cor_data_0),
              .control_0(control_0),
              .freq_0(freq_0),
              .m_data_s2d_1(m_data_s2d_1),
              .fifo_wen_1(fifo_wen_1),
              .err_addr_1(err_addr_1),
              .err_data_1(err_data_1),
              .cor_data_1(cor_data_1),
              .control_1(control_1),
              .freq_1(freq_1)
            );

  // 生成时钟
  always #5 clk = ~clk;

  // 主测试流程
  initial
  begin
    $display("------ FIFO 测试开始 ------");

    clk = 0;
    resetn = 0;
    s_apb_pwrite_0 = 0;
    s_apb_psel_0 = 0;
    s_apb_penable_0 = 0;
    fifo_wen_0 = 0;
    #20;
    resetn = 1;
    #10;

    // 写入 FIFO
    err_addr_0 = 19'h12345;
    fifo_wen_0 = 1;
    #10;
    fifo_wen_0 = 0;

    // 读取 FIFO
    apb_read(BASE_ADDR_0 + ERR_ADDR_REG_OFFSET_0);
    if (s_apb_prdata_0 !== 32'h00012345)
      $error("FIFO 读取数据错误，期望 0x00012345，实际 %h", s_apb_prdata_0);
    else
      $display("FIFO 读写测试成功: %h", s_apb_prdata_0);

    $display("------ FIFO 测试结束 ------");
    $finish;
  end

  task apb_read(input [31:0] addr);
    begin
      @(posedge clk);
      s_apb_paddr_0   <= addr;
      s_apb_pwrite_0  <= 0;
      s_apb_psel_0    <= 1;
      s_apb_penable_0 <= 0;
      @(posedge clk);
      s_apb_penable_0 <= 1;
      @(posedge clk);
      s_apb_psel_0    <= 0;
      s_apb_penable_0 <= 0;
    end
  endtask

endmodule
