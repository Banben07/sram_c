# 解决综合后仿真 ext_rst_n 初始 X 态问题

## 问题描述
在综合后仿真（Post-Synthesis Simulation）中，复位信号 `ext_rst_n` 在仿真开始时显示为 'X'（未知）状态，而不是预期的 '0'。

## 根本原因
1. **Verilog 初始化时序**：所有信号在时间 0 默认为 'X' 状态
2. **SDF 延迟影响**：综合后网表使用 SDF 文件，信号传播有实际延迟
3. **异步复位传播**：`ext_rst_n` 需要时间传播到所有 DFFR_X1 触发器的复位端

## 解决方案

### 方案 1：添加初始延迟（已实施）
```verilog
initial begin
    // Initialize reset to 0 before simulation starts
    ext_rst_n = 1'b0;  // Explicitly set to 0 with width
    up_down = 1'b0;
    freq = 2'b01;
    err_inj_num = 20'd678;
    
    // Add small delay to ensure reset propagates through SDF delays
    #1;  // Wait for SDF delays to settle
    ext_rst_n = 1'b0;  // Re-assert reset
    
    #20 ext_rst_n = 1'b1;  // Release reset
end
```

### 方案 2：使用 force/release（已实施）
```verilog
initial begin
    // Force reset at very beginning to avoid X propagation
    force ext_rst_n = 1'b0;
    #1;
    release ext_rst_n;
    // ... rest of test sequence
end
```

### 方案 3：仿真器选项
在运行脚本中添加：
- `+sdf_cond_zero`：将条件延迟设为 0
- `+sdf_no_warnings`：禁用 SDF 警告

### 方案 4：使用 $deposit（推荐用于复杂情况）
```verilog
initial begin
    // Deposit value directly to avoid timing issues
    $deposit(ext_rst_n, 1'b0);
    #1;
    ext_rst_n = 1'b0;  // Normal assignment
    #20 ext_rst_n = 1'b1;
end
```

## 最佳实践建议

1. **使用明确的位宽**：写 `1'b0` 而不是 `0`
2. **添加小延迟**：在初始赋值后等待 #1 让信号稳定
3. **考虑使用系统任务**：如 `$deposit` 或 `force` 用于关键信号
4. **检查 SDF 选项**：确保 SDF 反标配置正确

## 验证方法
运行仿真并检查波形，确认：
- `ext_rst_n` 在时间 0 后立即变为 0
- 所有触发器的复位端收到正确的复位信号
- 没有 X 态传播到设计内部