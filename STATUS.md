# STATUS: APB3 Timer / PWM Peripheral

Last updated: 2026-12-22

## Gates

| Gate | Scope | Status | Evidence |
|---|---|---|---|
| G0 | `docs/SPEC.md` frozen, 3 `sky130` libs downloaded & SHA-256 verified | PASS | `docs/SPEC.md`, `~/pdk/sky130_fd_sc_hd__*.lib` |
| G1 | `timer_core`, `pwm_core`, `irq_ctrl`, `tb_timer_pwm` (S10, S11) | PASS | `results/tb_timer_pwm.log` |
| G2 | `apb_regs` (`REG_OUT=0,1`), `apb_timer_top`, `apb_master`, `apb_timer_sva`, `tb_apb_timer_top` (S01–S09, S12–S17) | PASS | `results/tb_apb_timer_top_r0.log`, `results/tb_apb_timer_top_r1.log`, `results/func_cov.log` (`4/4`) |
| G3 | `constraints/apb_timer.sdc`, Yosys synth, 3-corner OpenSTA (`REG_OUT=0`, `PERIOD=20`) | PASS | `STA_FLOW_OK=YES`, `TIMING_TARGET_MET=PASS`, `results/asic/sta_r0_p20_*.log` |
| G4 | `REG_OUT=1`, `ss` & `tt` timing sweeps | PASS | `results/asic/sweep_ss_n40C_1v40.csv`, `results/asic/sweep_tt_025C_1v80.csv` |
| G5 | Gate-level simulation (`REG_OUT=0,1` + 1-gate negative test), README filled | PASS | `results/asic/gls_r0.log`, `results/asic/gls_r1.log` |

## Notes

- **Lint:** `5/5` RTL modules PASS (`0` warnings).
- **GLS negative check:** flipping 1 `sky130_fd_sc_hd__nand2_1` → `nor2_1` in `net_r0.v` made `gls.sh` fail immediately (`S05_unmap_rd_err`, `sb_pslverr`), then restored clean (`45/45` checks PASS).
- **Not run:** S18 checker self-test, CI on GitHub (runs at the first push), P&R / SDF timing.
