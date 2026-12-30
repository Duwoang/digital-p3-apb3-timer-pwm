#!/usr/bin/env bash
# Worst setup slack versus clock period, both variants, one corner. Usage: PERIODS="20 10 6" CORNER=tt_025C_1v80 make sweep
# Output: results/asic/sweep_<corner>.csv. The netlist is fixed; only the constraint changes.
set -u
cd "$(dirname "$0")/.."
PDK=${PDK:-$HOME/pdk}; C=${CORNER:-tt_025C_1v80}; OUT=results/asic; csv=$OUT/sweep_$C.csv; tmp=$(mktemp); trap 'rm -f "$tmp"' EXIT
grep -q "^# @WIP" constraints/apb_timer.sdc && { echo "constraints/apb_timer.sdc is still @WIP"; exit 1; }
for v in 0 1; do [ -f $OUT/net_r$v.v ] || { echo "Missing $OUT/net_r$v.v: run 'make synth REG_OUT=$v'"; exit 1; }; done
echo "period_ns,slack_reg_out0,slack_reg_out1" >"$csv"
for p in ${PERIODS:-20 10 8 6 5 4 3 2.5 2}; do
  row=$p
  for v in 0 1; do
    LIB=$PDK/sky130_fd_sc_hd__$C.lib NET=$OUT/net_r$v.v PERIOD=$p sta -exit scripts/sta.tcl >"$tmp" 2>&1
    row="$row,$(awk '/worst slack/{print $NF; exit}' "$tmp")"
  done
  echo "$row" >>"$csv"
done
cat "$csv"; echo "-> $csv"
