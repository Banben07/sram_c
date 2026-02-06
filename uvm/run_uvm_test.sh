#!/bin/bash

# SRAM UVM测试运行脚本
# 使用方法: ./run_uvm_test.sh [test_name] [simulator]

# 默认参数
TEST_NAME=${1:-"sram_basic_test"}
SIMULATOR=${2:-"vcs"}
UVM_VERSION="uvm-1.2"

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo -e "${GREEN}=== SRAM UVM测试运行脚本 ===${NC}"
echo "测试名称: $TEST_NAME"
echo "仿真器: $SIMULATOR"
echo "UVM版本: $UVM_VERSION"

# 设置环境变量
export UVM_HOME=${UVM_HOME:-"/usr/synopsys/vcs/R-2020.12-SP2/etc/uvm"}
export VCS_HOME=${VCS_HOME:-"/usr/synopsys/vcs/R-2020.12-SP2"}

# 检查UVM库
if [ ! -d "$UVM_HOME" ]; then
    echo -e "${RED}错误: 找不到UVM库目录: $UVM_HOME${NC}"
    echo "请设置正确的UVM_HOME环境变量"
    exit 1
fi

# 创建工作目录
WORK_DIR="work_${TEST_NAME}_$(date +%Y%m%d_%H%M%S)"
mkdir -p $WORK_DIR
cd $WORK_DIR

# 复制源文件
echo -e "${YELLOW}复制源文件...${NC}"
cp -r ../RTL .
cp -r ../uvm .
cp -r ../tb .

# 根据仿真器执行不同的编译命令
case $SIMULATOR in
    "vcs")
        echo -e "${YELLOW}使用VCS编译...${NC}"
        
        # VCS编译命令
        vcs -sverilog \
            -timescale=1ns/1ps \
            +incdir+${UVM_HOME}/src \
            +incdir+./uvm \
            +incdir+./RTL/rtl \
            +incdir+./tb \
            -Mupdate \
            -debug_access+all \
            -kdb \
            -lca \
            -full64 \
            +vcs+lic+wait \
            +define+UVM_NO_DPI \
            +define+UVM_OBJECT_MUST_HAVE_CONSTRUCTOR \
            ${UVM_HOME}/src/uvm_pkg.sv \
            ./uvm/sram_pkg.sv \
            ./uvm/sram_interface.sv \
            ./RTL/rtl/*.v \
            ./uvm/sram_tb_top.sv \
            +UVM_TESTNAME=$TEST_NAME \
            +UVM_VERBOSITY=UVM_MEDIUM \
            -o simv_${TEST_NAME}
        
        if [ $? -eq 0 ]; then
            echo -e "${GREEN}编译成功!${NC}"
            echo -e "${YELLOW}运行仿真...${NC}"
            
            # 运行仿真
            ./simv_${TEST_NAME} \
                +UVM_TESTNAME=$TEST_NAME \
                +UVM_VERBOSITY=UVM_MEDIUM \
                +DUMP_VCD \
                -l sim_${TEST_NAME}.log
        else
            echo -e "${RED}编译失败!${NC}"
            exit 1
        fi
        ;;
        
    "questa"|"modelsim")
        echo -e "${YELLOW}使用QuestaSim/ModelSim编译...${NC}"
        
        # 创建工作库
        vlib work
        vmap work work
        
        # 编译UVM库
        vlog -work work \
            +incdir+$UVM_HOME/src \
            $UVM_HOME/src/uvm_pkg.sv
            
        # 编译设计文件
        vlog -work work \
            +incdir+./uvm \
            +incdir+./RTL/rtl \
            +incdir+./tb \
            +define+UVM_NO_DPI \
            ./uvm/sram_pkg.sv \
            ./uvm/sram_interface.sv \
            ./RTL/rtl/*.v \
            ./uvm/sram_tb_top.sv
        
        if [ $? -eq 0 ]; then
            echo -e "${GREEN}编译成功!${NC}"
            echo -e "${YELLOW}运行仿真...${NC}"
            
            # 运行仿真
            vsim -c work.sram_tb_top \
                +UVM_TESTNAME=$TEST_NAME \
                +UVM_VERBOSITY=UVM_MEDIUM \
                +DUMP_VCD \
                -do "run -all; quit" \
                -l sim_${TEST_NAME}.log
        else
            echo -e "${RED}编译失败!${NC}"
            exit 1
        fi
        ;;
        
    "xcelium")
        echo -e "${YELLOW}使用Xcelium编译...${NC}"
        
        # Xcelium编译和仿真
        xrun -64bit \
            -sv \
            -uvm \
            +incdir+./uvm \
            +incdir+./RTL/rtl \
            +incdir+./tb \
            -timescale 1ns/1ps \
            +define+UVM_NO_DPI \
            ./uvm/sram_pkg.sv \
            ./uvm/sram_interface.sv \
            ./RTL/rtl/*.v \
            ./uvm/sram_tb_top.sv \
            +UVM_TESTNAME=$TEST_NAME \
            +UVM_VERBOSITY=UVM_MEDIUM \
            +DUMP_VCD \
            -log sim_${TEST_NAME}.log
        ;;
        
    *)
        echo -e "${RED}不支持的仿真器: $SIMULATOR${NC}"
        echo "支持的仿真器: vcs, questa, modelsim, xcelium"
        exit 1
        ;;
esac

# 检查仿真结果
if [ $? -eq 0 ]; then
    echo -e "${GREEN}=== 仿真完成 ===${NC}"
    
    # 显示测试结果摘要
    if [ -f sim_${TEST_NAME}.log ]; then
        echo -e "${YELLOW}测试结果摘要:${NC}"
        grep -E "(PASS|FAIL|ERROR|UVM_FATAL|UVM_ERROR)" sim_${TEST_NAME}.log | tail -20
        
        # 检查是否有严重错误
        if grep -q "UVM_FATAL\|UVM_ERROR" sim_${TEST_NAME}.log; then
            echo -e "${RED}发现错误，请检查日志文件${NC}"
        else
            echo -e "${GREEN}测试通过!${NC}"
        fi
    fi
    
    echo "日志文件: $PWD/sim_${TEST_NAME}.log"
    if [ -f sram_uvm_test.vcd ]; then
        echo "波形文件: $PWD/sram_uvm_test.vcd"
    fi
else
    echo -e "${RED}仿真失败!${NC}"
fi

echo -e "${GREEN}=== 脚本执行完成 ===${NC}" 