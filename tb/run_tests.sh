#!/usr/bin/env bash
# Jalankan lint + simulasi, simpan log dan waveform sebagai bukti verifikasi.
# Dipanggil dari root repo:  bash tb/run_tests.sh
set -u
cd "$(dirname "$0")/.."
mkdir -p tb/logs tb/waveforms
python3 tb/gen_fixedkey.py > /dev/null

{
  echo "# verilator lint ($(date -u +%F))"
  verilator --lint-only -Wall --top-module xtea_core   src/xtea_core.sv   && echo "LINT_OK xtea_core"
  verilator --lint-only -Wall --top-module xtea_stream src/xtea_stream.sv src/xtea_core.sv && echo "LINT_OK xtea_stream"
  verilator --lint-only -Wall --top-module uart_xtea_top src/*.sv && echo "LINT_OK uart_xtea_top"
} 2>&1 | tee tb/logs/lint.log

{
  echo "# xtea_core_quick_tb ($(date -u +%F))"
  iverilog -g2012 -o /tmp/sim_core tb/xtea_core_quick_tb.sv src/xtea_core.sv && vvp /tmp/sim_core +dump
} 2>&1 | tee tb/logs/xtea_core_sim.log
mv -f xtea_core.vcd tb/waveforms/ 2>/dev/null

{
  echo "# xtea_core_tb: vektor, skenario terarah, coverage FSM ($(date -u +%F))"
  iverilog -g2012 -o /tmp/sim_core_full tb/xtea_core_tb.sv src/xtea_core.sv && vvp /tmp/sim_core_full +dump
} 2>&1 | tee tb/logs/xtea_core_full_sim.log
mv -f xtea_core_full.vcd tb/waveforms/ 2>/dev/null

{
  echo "# xtea_stream_tb ($(date -u +%F))"
  iverilog -g2012 -o /tmp/sim_stream tb/xtea_stream_tb.sv src/xtea_stream.sv src/xtea_core.sv && vvp /tmp/sim_stream +dump
} 2>&1 | tee tb/logs/xtea_stream_sim.log
mv -f xtea_stream.vcd tb/waveforms/ 2>/dev/null

# Vektor referensi independen (Go crypto/xtea): dijalankan lewat testbench core yang sama
{
  echo "# xtea_core terhadap tb/vectors_go.txt ($(date -u +%F))"
  sed 's#tb/vectors.txt#tb/vectors_go.txt#' tb/xtea_core_quick_tb.sv > /tmp/xtea_core_go_tb.sv
  iverilog -g2012 -o /tmp/sim_go /tmp/xtea_core_go_tb.sv src/xtea_core.sv && vvp /tmp/sim_go
} 2>&1 | tee tb/logs/xtea_core_go_vectors.log
