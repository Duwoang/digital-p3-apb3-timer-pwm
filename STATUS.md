# STATUS: APB3 Timer / PWM Peripheral

Last updated: 2027-01-01

## Gates

| Gate | Scope | Status | Evidence |
|---|---|---|---|
| G0 | `docs/SPEC.md` frozen, 3 `sky130` libs downloaded & SHA-256 verified | PASS | `docs/SPEC.md`, SHA-256 values in `scripts/get_libs.sh` |
| G1 | `timer_core`, `pwm_core`, `irq_ctrl`, `tb_timer_pwm` (S10, S11) | PASS | `results/tb_timer_pwm.log` |
| G2 | `apb_regs` (`REG_OUT=0,1`), `apb_timer_top`, `apb_master`, `apb_timer_sva`, `tb_apb_timer_top` (S01–S09, S12–S17) | PASS | `results/tb_apb_timer_top_r0.log`, `results/tb_apb_timer_top_r1.log`, `results/func_cov.log` (`4/4`) |
| G3 | `constraints/apb_timer.sdc`, Yosys synth, 3-corner OpenSTA (`REG_OUT=0`, `PERIOD=20`) | PASS | `STA_FLOW_OK=YES`, `TIMING_TARGET_MET=PASS`, `results/asic/sta_r0_p20_*.log` |
| G4 | `REG_OUT=1` (`v1.0` → `v1.1` registered `pslverr_q` write gate), `ss` & `tt` timing sweeps | PASS | `results/asic/sweep_ss_n40C_1v40.csv`, `results/asic/sweep_tt_025C_1v80.csv`, `results/asic/sta_r1_p20_*.log` |
| G5 | Gate-level simulation (`REG_OUT=0,1` + 1-gate negative test), README filled | PASS | `results/asic/gls_r0.log`, `results/asic/gls_r1.log` |
| G6 (`v1.1`) | `apb_regs.sv` `err_wr = pslverr_q` (REG_OUT=1): regress, cov, 20 seeds, fault test, synth, STA, sweeps, GLS | PASS | `ss` `13.6 → 10.8 ns`, `tt` `3.5 → 3.0 ns`, area `5,121 → 4,946 µm²` (`71` FFs); `err_wr=0` mutant caught |
| CI | GitHub Actions `ci` on `main` (`a2f08c6`, `make regress`: regression + lint only) | PASS | [Actions](https://github.com/Duwoang/digital-p3-apb3-timer-pwm/actions/workflows/ci.yml) |

## Notes

- **Lint:** `5/5` RTL modules PASS (`0` warnings).
- **`v1.1` fault check:** forcing `err_wr = 1'b0` in a temporary copy failed `tb_apb_timer_top` (`REG_OUT=1`) via `apb_timer_sva.sv:25 a_config_invariant` (`period=0 duty=0`), confirming the registered error bit protects writes.
- **`v1.1` seeds (`REG_OUT=1`):** `20/20` PASS (`make seeds T=tb_apb_timer_top N=20 REG_OUT=1`); coverage `4/4` (`c_back_to_back=807`, `c_clear_at_rollover=6`, `c_read_count_running=13`, `c_write_error=109`).
- **GLS negative check:** flipping 1 `sky130_fd_sc_hd__nand2_1` → `nor2_1` in `net_r0.v` made `gls.sh` fail immediately (`S05_unmap_rd_err`, `sb_pslverr`), then restored clean (`45/45` checks PASS on both `v1.1` netlists).
- **Not run:** S18 checker self-test, STA and gate-level simulation on CI (require `sky130` libs), P&R / SDF timing.
