# Enhanced analysis script for reset signal issues
# Focus on SDF timing and X-state propagation

echo "=== Reset Signal Analysis ==="
echo "1. Checking SDF annotation warnings..."
echo "2. Setting up X-state monitors..."
echo "3. Running targeted simulation..."

# Setup database
ida_database -open -name=reset_analysis.db

# Monitor specific reset signals with detailed tracing
ida_probe -create -name reset_tree \
  top_tb.ext_rst_n \
  top_tb.uut.rst_buf1 \
  top_tb.uut.rst_buf2 \
  top_tb.uut.rst_buf3 \
  top_tb.uut.rst_n_buf1 \
  top_tb.uut.rst_n_buf2 \
  top_tb.uut.rst_n_buf3

# Monitor critical address registers that show X-states
ida_probe -create -name critical_regs \
  top_tb.uut.uut_sram_controller.sram_addr_w \
  top_tb.uut.uut_sram_controller.sram_addr_r \
  top_tb.uut.uut_timing.*_reg*

# Enable comprehensive wave capture
ida_probe -wave -wave_probe_args=" -all -depth all"

# Set breakpoints for X-state detection
ida_break -create -name x_addr_w -condition {top_tb.uut.uut_sram_controller.sram_addr_w === {19{1'bx}}}
ida_break -create -name x_addr_r -condition {top_tb.uut.uut_sram_controller.sram_addr_r === {19{1'bx}}}

# Monitor reset transitions
ida_monitor -create -name rst_transitions -signal top_tb.ext_rst_n -event change -time
ida_monitor -create -name buf_transitions -signal top_tb.uut.rst_n_buf1 -event change -time

echo "Starting simulation with reset analysis..."
run 200ns

# Generate X-state report
echo "=== X-State Analysis Report ==="
ida_analysis -x_state_report -file reset_x_analysis.rpt

echo "=== Analysis Complete ==="
echo "Results saved to:"
echo "  - Database: reset_analysis.db"
echo "  - Report: reset_x_analysis.rpt"
echo ""
echo "To continue debugging:"
echo "  1. indago reset_analysis.db    # Open GUI for visual analysis"
echo "  2. Check reset_x_analysis.rpt  # Review X-state propagation report"
echo "  3. Look for timing violations in SDF annotation warnings"