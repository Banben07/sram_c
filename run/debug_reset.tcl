# Debug script for reset signal X-state propagation
# Optimized for xrun with indago debugging

# Compile phase with enhanced X-state debugging
-64bit \
-access +rwc \
-timescale 1ns/1ps \
-sv \
+define+NETLIST_SIM \
-sdf_file /home/sakamoto/sram/results/top_typical.sdf \
+sdf_cond_zero \
+sdf_no_warnings \
+sdf_delay_sel_minimum \
-v /home/sakamoto/NangateOpenCellLibrary/Front_End/Verilog/NangateOpenCellLibrary.v \
/home/sakamoto/sram/results/top_netlist.v \
/home/sakamoto/sram/RTL/rtl/sram.v \
/home/sakamoto/sram/RTL/rtl/apb_slave.v \
/home/sakamoto/sram/RTL/rtl/fifo.v \
/home/sakamoto/sram/tb/tb.v \
-elaborate \
-licqueue \
+sdf_verbose \
+xprop \
+pulse_e/1 \
+pulse_r/1 \
-input debug_wave.tcl