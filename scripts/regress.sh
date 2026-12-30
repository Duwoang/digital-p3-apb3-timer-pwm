#!/usr/bin/env bash
# Runs every tb/tb_*.sv, then lint. A testbench PASSES only when the simulation exits with status 0,
# its log contains "ALL PASS", and the log has no line starting with "FAIL".
# A testbench with a REG_OUT parameter runs twice (REG_OUT=0 and 1). "// @WIP" testbenches are SKIP, never PASS.
# Logs: results/<tb>[_r<REG_OUT>].log (committed as evidence for the PASS entries in STATUS.md).
set -u
cd "$(dirname "$0")/.."
mkdir -p results
pass=0; fail=0; skip=0
run() {  # run <testbench> <log name> <REG_OUT>
  local log="results/$2.log" rc
  make -s --no-print-directory sim T="$1" REG_OUT="$3" >"$log" 2>&1; rc=$?
  if [ "$rc" -eq 0 ] && grep -q "ALL PASS" "$log" && ! grep -q "^FAIL" "$log"; then
    echo "PASS $2"; pass=$((pass+1))
  else
    echo "FAIL $2  (exit=$rc, see $log)"; fail=$((fail+1))
  fi
}
for tb in tb/tb_*.sv; do
  t=$(basename "$tb" .sv)
  if grep -q "^// @WIP" "$tb"; then echo "SKIP $t  (@WIP)"; skip=$((skip+1)); continue; fi
  if grep -q "parameter int REG_OUT" "$tb"; then run "$t" "${t}_r0" 0; run "$t" "${t}_r1" 1
  else run "$t" "$t" 0; fi
done
echo "== $pass pass, $fail fail, $skip skip =="
bash scripts/lint.sh; lrc=$?
if [ $((pass+fail)) -eq 0 ]; then echo "NO TESTS RUN: every testbench is still @WIP"; exit 1; fi
[ "$fail" -eq 0 ] && [ "$lrc" -eq 0 ]
