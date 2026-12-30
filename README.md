# APB3 Timer / PWM Peripheral in SystemVerilog

[![ci](https://github.com/Duwoang/digital-p3-apb3-timer-pwm/actions/workflows/ci.yml/badge.svg)](https://github.com/Duwoang/digital-p3-apb3-timer-pwm/actions/workflows/ci.yml)

A complete APB3 timer / PWM / interrupt IP taken from specification to `sky130_fd_sc_hd` standard cells: full I/O timing constraints, 3-corner pre-layout OpenSTA, a timing-driven redesign of the bus outputs (`REG_OUT = 0 → 1`), and zero-delay gate-level simulation.

Author: **DungHoang**, Electronics & Telecommunications student at HCMUT. Companion projects: [digital-p1-rtl-cpu9](https://github.com/Duwoang/digital-p1-rtl-cpu9) (9-bit CPU), [verilog-datapath-arithmetic](https://github.com/Duwoang/verilog-datapath-arithmetic).

## At a Glance

| | |
| :--- | :--- |
| **Design** | 6-register APB3 slave (0 wait states), 16-bit period counter, glitch-free registered `pwm_out`, sticky W1C `irq_pending` (SET wins over CLEAR); two output variants (`REG_OUT = 0` comb, `REG_OUT = 1` registered at end of `SETUP`) |
| **Verification** | `3/3` testbenches PASS (`tb_timer_pwm`, `tb_apb_timer_top` for both variants), `5/5` lint PASS (`0` warnings), `4/4` SVA cover points hit, `45/45` gate-level checks PASS on both mapped netlists |
| **ASIC (pre-layout)** | Yosys `0.33` + OpenSTA `2.3.1` on `sky130_fd_sc_hd` (`ss −40 °C 1.40 V`, `tt 25 °C 1.80 V`, `ff −40 °C 1.95 V`), `buf_4` output pads, full I/O SDC |

Specification: [docs/SPEC.md](docs/SPEC.md) · status: [STATUS.md](STATUS.md) · bug log: [notes/bugs.md](notes/bugs.md) · future work: [notes/improvements.md](notes/improvements.md)

![Block diagram](docs/block_diagram.png)

## Key Results (`sky130_fd_sc_hd`, Pre-Layout, Ideal Clock)

| Metric | `REG_OUT = 0` (comb bus) | `REG_OUT = 1` (registered in `SETUP`) | Delta |
| :--- | :---: | :---: | :---: |
| Critical path type | `in2out` (`PWDATA → PSLVERR`, the error check) | `in2reg` (`PWDATA →` register; no `in2out` path left) | — |
| Setup slack @ `20 ns` (`ss` / `tt` / `ff`) | `+0.324` / `+5.916` / `+6.655 ns` | **`+3.854`** / **`+9.914`** / **`+10.704 ns`** | `+3.53 ns` (`ss`) |
| Hold slack @ `20 ns` (`ss` / `tt` / `ff`) | `+0.487` / `+0.243` / `+0.177 ns` | `+0.487` / `+0.243` / `+0.160 ns` | all `> 0` |
| Shortest period (`ss`, swept) | `19.2 ns` pass / `19 ns` fail | **`13.6 ns` pass / `13.5 ns` fail** | **`−29%`** |
| Shortest period (`tt`, swept) | `5.3 ns` pass / `5.2 ns` fail | **`3.5 ns` pass / `3.4 ns` fail** | **`−34%`** |
| Flip-flops / Cell area (`tt`) | `53` / `4,693.25 µm²` | `71` / `5,121.16 µm²` | `+18` FFs / `+9.1%` area |
| Gate-level simulation | `PASS` (`45` checks) | `PASS` (`45` checks) | `0` mismatches |

Evidence: [results/asic/sweep_ss_n40C_1v40.csv](results/asic/sweep_ss_n40C_1v40.csv), [results/asic/sweep_tt_025C_1v80.csv](results/asic/sweep_tt_025C_1v80.csv), [results/asic/stat_r0.txt](results/asic/stat_r0.txt), [results/asic/stat_r1.txt](results/asic/stat_r1.txt), [results/asic/gls_r0.log](results/asic/gls_r0.log), [results/asic/gls_r1.log](results/asic/gls_r1.log).

![Setup slack vs clock period](docs/timing_sweep.svg)

### 3-Corner STA @ `20 ns` (`STA_FLOW_OK=YES`, `TIMING_TARGET_MET=PASS`)
- **`REG_OUT = 0`:** `in2out` dominates (`ss: +0.324`, `tt: +5.916`, `ff: +6.655 ns`); `reg2reg` still has `10.831 ns` slack at `ss`.
- **`REG_OUT = 1`:** `in2out` is `-` (gone); worst path moves to `in2reg` (`ss: +3.854`, `tt: +9.914`, `ff: +10.704 ns`).

## Limitations

- Pre-layout only: ideal clock, zero wire parasitics, cell synthesis at `tt` corner (`buf_4` added to outputs). Real post-P&R slack will be worse.
- Gate-level simulation uses Yosys zero-delay functional cell models, so it checks the function of the netlist for the tested transfers only. It is not a formal equivalence proof and not a timing check.
- Single APB3 clock domain, no wait states, no shadow registers, no prescaler, no multiple PWM channels.

## What I Learned

1. **Combinational `PRDATA`/`PSLVERR` loses first at the `in2out` budget.** Even when `reg2reg` had >10 ns slack at `ss`, `in2out` barely cleared `20 ns` (`+0.324 ns`) because `input_delay` (40%) + `output_delay` (20%) consume 60% of the period.
2. **APB3 `SETUP` phase gives free pipelining.** Capturing `PRDATA`/`PSLVERR` at the end of `SETUP` (`REG_OUT = 1`) completely removes `in2out` with zero wait states, cutting the shortest `ss` period from `19.2 ns` to `13.6 ns` for only `18` extra FFs.
3. **Pin-only testbenches pay off at gate level.** Because `tb_apb_timer_top` never peeks at `dut.count`, the exact same testbench passed unchanged on both `sky130` mapped netlists (`gls_r0`, `gls_r1`).

## Quick Start

```bash
make regress                                 # all TBs (both REG_OUT variants) + lint
make cov                                     # SVA functional coverage (4/4)
make libs                                    # fetch & SHA-256 check 3 sky130 corners
make synth REG_OUT=0 && make synth REG_OUT=1 # Yosys -> sky130 netlists
make sta REG_OUT=0 PERIOD=20                 # 3-corner OpenSTA
make sweep                                   # period sweep (set CORNER=ss_n40C_1v40 for ss)
make gls REG_OUT=0 && make gls REG_OUT=1     # gate-level simulation
```

## Sources & AI Assistance

- ARM AMBA 3 APB Protocol Specification (v1.0) for `PSEL`/`PENABLE`/`PREADY`/`PSLVERR` phase rules; SkyWater `sky130_fd_sc_hd` Liberty libraries (Apache-2.0) via OpenROAD.
- AI tools provided the project skeleton, scripts, and diagram templates, and assisted in implementing RTL, SVA, SDC, BFM, testbenches, and running/documenting the full verification + STA + GLS flows. All results are backed by logs in `results/`.
