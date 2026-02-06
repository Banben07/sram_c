#!/bin/bash
# Debug script for reset signal X-state issues

echo "=== Starting Reset Debug Session ==="
echo "Using xrun with Indago debugging capabilities"

# Clean previous simulation data
rm -rf xcelium.d/ net.db/ reset_debug.db/
rm -f xrun.log xrun.history

# Run simulation with debug capabilities
echo "Running xrun with debug configuration..."
xrun -f debug_reset.tcl

echo ""
echo "=== Debug Instructions ==="
echo "1. 查看X状态传播: Check xrun.log for X-state warnings"
echo "2. 使用Indago GUI: Run 'indago reset_debug.db' for visual debugging"
echo "3. 波形分析: Waveforms are saved in reset_debug.db"
echo "4. X状态报告: Look for X-state propagation reports in logs"
echo ""
echo "=== Common Debug Commands ==="
echo "• indago reset_debug.db          # Open Indago GUI"
echo "• xrun -R -input debug_wave.tcl  # Re-run with wave analysis"
echo "• grep -i 'x.*propagat' *.log    # Search for X propagation in logs"