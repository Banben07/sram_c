module ODDR #(
    parameter DDR_CLK_EDGE = "OPPOSITE_EDGE",  // 时钟模式
    parameter INIT         = 1'b0,             // 初始值
    parameter SRTYPE       = "SYNC"            // 复位类型
)(
    output reg Q,          // DDR输出
    input      C,          // 时钟
    input      CE,         // 时钟使能
    input      D1,         // 上升沿数据
    input      D2,         // 下降沿数据
    input      R,          // 复位（高有效）
    input      S           // 置位（高有效）
);

// 内部寄存器声明
reg rise_data;  // 上升沿数据锁存
reg fall_data;  // 下降沿数据锁存

//---------------------------
// 同步复位/置位逻辑
//---------------------------
generate
if (SRTYPE == "SYNC") begin : sync_logic
    // 上升沿处理
    always @(posedge C) begin
        if (R) begin
            rise_data <= INIT;     // 同步复位
        end else if (S) begin
            rise_data <= 1'b1;     // 同步置位
        end else if (CE) begin
            rise_data <= D1;       // 正常数据锁存
        end
    end

    // 下降沿处理
    always @(negedge C) begin
        if (R) begin
            fall_data <= INIT;     // 同步复位
        end else if (S) begin
            fall_data <= 1'b1;     // 同步置位
        end else if (CE) begin
            fall_data <= D2;       // 正常数据锁存
        end
    end

end else begin : async_logic
    //---------------------------
    // 异步复位/置位逻辑
    //---------------------------
    // 上升沿处理
    always @(posedge C or posedge R or posedge S) begin
        if (R) begin
            rise_data <= INIT;     // 异步复位
        end else if (S) begin
            rise_data <= 1'b1;     // 异步置位
        end else if (CE) begin
            rise_data <= D1;       // 正常数据锁存
        end
    end

    // 下降沿处理
    always @(negedge C or posedge R or posedge S) begin
        if (R) begin
            fall_data <= INIT;     // 异步复位
        end else if (S) begin
            fall_data <= 1'b1;     // 异步置位
        end else if (CE) begin
            fall_data <= D2;       // 正常数据锁存
        end
    end
end
endgenerate

//---------------------------
// 数据输出选择逻辑
//---------------------------
always @(*) begin
    case(DDR_CLK_EDGE)
        "OPPOSITE_EDGE" : Q = C ? rise_data : fall_data;  // 双边沿输出
        "SAME_EDGE"     : Q = rise_data;                  // 单边沿输出（需额外逻辑）
        default         : Q = C ? rise_data : fall_data;  // 默认双边沿
    endcase
end

endmodule