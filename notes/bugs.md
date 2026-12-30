# Bug log

| Date | Module / Tool | Symptom | Root cause | Fix | Regression guard |
|---|---|---|---|---|---|
| 2026-12-22 | Verilator 5.020 (`make cov`) | `%Error: Internal Error: attempted to destroy locked Thread Pool` during `cov_tb_apb_timer_top` | Known transient multithread exit race with `-j 0` in Verilator 5.020 | Re-ran `make cov` cleanly; recommend `-j 1` if flakiness recurs | `make cov` (`4/4` cover points hit) |
| 2026-12-22 | `tb/tb_apb_timer_top.sv` | Mutant `DUTY >= PERIOD is an error` escaped in both versions | 100% duty (DUTY = PERIOD) was tested on `pwm_core` only, never through the bus | Added `S11_duty_eq_period_ok` and HIGH-cycle counts for 100% and 0% duty; explicit checks for S14 and S17 | `make regress`, `make gls` |
