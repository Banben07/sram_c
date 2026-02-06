# Enhanced debug wave script for reset signal X-state analysis
ida_database -open -name=reset_debug.db

# Enable X-state propagation tracking
ida_probe -log -x_propagation

# Probe specific reset-related signals
ida_probe -create -name reset_signals \
  top_tb.ext_rst_n \
  top_tb.uut.rst_n_buf1 \
  top_tb.uut.rst_n_buf2 \
  top_tb.uut.rst_n_buf3 \
  top_tb.uut.uut_sram_controller.sram_addr_w \
  top_tb.uut.uut_sram_controller.sram_addr_r \
  top_tb.uut.uut_timing.cstate \
  top_tb.uut.uut_timing.cstate_reg

# Probe all HDL signals for comprehensive analysis
ida_probe -wave -wave_probe_args=" -all -depth all -memories -packed 0 -unpacked 0 -tasks"

# Set up X-state breakpoints
ida_break -create -name x_on_reset -condition {top_tb.ext_rst_n === 1'bx}
ida_break -create -name x_on_addr -condition {top_tb.uut.uut_sram_controller.sram_addr_w === {19{1'bx}}}

# Add specific monitors for reset signal transitions
ida_monitor -create -name reset_monitor -signal top_tb.ext_rst_n -event change
ida_monitor -create -name addr_monitor -signal top_tb.uut.uut_sram_controller.sram_addr_w -event change

# Start simulation
run 100ns

# Stop and analyze if X-states are detected
ida_analysis -x_state_report

echo "=== Reset Debug Analysis ==="
echo "Use 'ida_gui' to open Indago for detailed X-state analysis"
echo "Breakpoints set for X-state detection on reset and address signals"
echo "Run 'ida_analysis -x_state_trace' for X-state propagation trace"

run