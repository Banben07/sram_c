# 复位信号X状态调试指南

## 问题描述
复位信号`ext_rst_n`设置为0时会变成X状态，可能原因：
1. 复位信号扇出过大，驱动能力不足
2. SDF时序约束问题
3. 时钟域crossing问题

## 解决方案
已在`RTL/rtl/top.v`中添加复位缓冲器树来减少扇出负载。

## 调试步骤

### 1. 基础仿真调试
```bash
cd run
./run_debug.sh
```

### 2. 详细复位分析
```bash
# 运行专门的复位分析
xrun -f debug_reset.tcl -input analyze_reset.tcl

# 查看X状态分析报告
cat reset_x_analysis.rpt
```

### 3. 使用Indago GUI调试
```bash
# 打开Indago进行可视化调试
indago reset_analysis.db

# 或者使用SimVision
simvision net.db/net.shm
```

### 4. 检查关键信号
需要重点关注以下信号：
- `ext_rst_n`: 外部复位输入
- `rst_n_buf1/2/3`: 复位缓冲器输出
- `sram_addr_w/r`: 地址寄存器（容易出现X状态）
- DFFR_X1相关的时序违例

### 5. SDF时序问题分析
```bash
# 检查SDF注释警告
grep -i "removal\|setup\|hold" top_typical.sdf.X_sdf_annotation.log

# 查看具体的时序违例
grep -A5 -B5 "SDFNET.*Unable" top_typical.sdf.X_sdf_annotation.log
```

## 调试命令速查

| 命令 | 功能 |
|------|------|
| `./run_debug.sh` | 运行基础调试脚本 |
| `xrun -R -input analyze_reset.tcl` | 重新运行复位分析 |
| `indago reset_analysis.db` | 打开Indago GUI |
| `grep -i "x.*prop" *.log` | 搜索X状态传播日志 |

## 预期结果
修复后应该看到：
1. 复位信号不再出现X状态
2. 地址寄存器在复位时正确初始化为0
3. 没有SDF时序违例相关的X状态传播