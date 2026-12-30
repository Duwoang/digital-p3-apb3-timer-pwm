#!/usr/bin/env bash
# OpenSTA on the mapped netlist at 3 corners. Usage: REG_OUT=0|1 PERIOD=<ns> bash scripts/sta.sh
# Logs: results/asic/sta_r<REG_OUT>_p<PERIOD>_<corner>.log. Two separate verdicts:
#   STA_FLOW_OK       : netlist links and check_setup reports nothing except outputs tied to a constant
#   TIMING_TARGET_MET : worst setup and hold slack >= 0 at every corner (pre-layout, ideal clock, no wires)
set -u
cd "$(dirname "$0")/.."
V=${REG_OUT:-0}; P=${PERIOD:-20}; PDK=${PDK:-$HOME/pdk}; OUT=results/asic; flow=YES; met=PASS
grep -q "^# @WIP" constraints/apb_timer.sdc && { echo "constraints/apb_timer.sdc is still @WIP"; exit 1; }
[ -f $OUT/net_r$V.v ] || { echo "Missing $OUT/net_r$V.v: run 'make synth REG_OUT=$V'"; exit 1; }
command -v sta >/dev/null || { echo "OpenSTA (sta) not found"; exit 1; }
printf "%-6s %8s %8s | %8s %8s %8s %8s\n" corner setup hold in2reg reg2reg reg2out in2out
for c in ss_n40C_1v40 tt_025C_1v80 ff_n40C_1v95; do
  log=$OUT/sta_r${V}_p${P}_$c.log
  LIB=$PDK/sky130_fd_sc_hd__$c.lib NET=$OUT/net_r$V.v PERIOD=$P sta -exit scripts/sta.tcl >"$log" 2>&1
  python3 scripts/sta_row.py "${c%%_*}" "$log" $OUT/net_r$V.v; case $? in 1) met=FAIL;; 2) flow=NO; met=FAIL;; esac
done
echo "STA_FLOW_OK=$flow  TIMING_TARGET_MET=$met  (REG_OUT=$V, period=$P ns, pre-layout)"
[ $flow = YES ]
