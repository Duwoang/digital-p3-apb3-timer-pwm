# APB3 Timer / PWM Peripheral in SystemVerilog

[![ci](https://github.com/Duwoang/digital-p3-apb3-timer-pwm/actions/workflows/ci.yml/badge.svg)](https://github.com/Duwoang/digital-p3-apb3-timer-pwm/actions/workflows/ci.yml)

A complete APB3 timer / PWM / interrupt IP taken from specification to `sky130_fd_sc_hd` standard cells: full I/O timing constraints, 3-corner pre-layout OpenSTA, a timing-driven redesign of the bus outputs (`REG_OUT = 0 → 1`), and zero-delay gate-level simulation.

Author: **DungHoang**, Electronics & Telecommunications student at HCMUT. Companion projects: [verilog-datapath-arithmetic](https://github.com/Duwoang/verilog-datapath-arithmetic) (architecture comparison), [digital-p1-rtl-cpu9](https://github.com/Duwoang/digital-p1-rtl-cpu9) (9-bit CPU, FSM and datapath control), [digital-p2-uart-fifo-ip](https://github.com/Duwoang/digital-p2-uart-fifo-ip) (verification: coverage, mutation, baud tolerance), [digital-p4-async-fifo-cdc](https://github.com/Duwoang/digital-p4-async-fifo-cdc) (async FIFO, CDC).

## At a Glance

| | |
| :--- | :--- |
| **Design** | 6-register APB3 slave (0 wait states), 16-bit period counter, glitch-free registered `pwm_out`, sticky W1C `irq_pending` (SET wins over CLEAR); two output variants (`REG_OUT = 0` comb, `REG_OUT = 1` registered at end of `SETUP`, `v1.1` gates writes with registered `pslverr_q`) |
| **Verification** | `3/3` testbenches PASS (`tb_timer_pwm`, `tb_apb_timer_top` for both variants), `5/5` lint PASS (`0` warnings), `4/4` SVA cover points hit, `20/20` random seeds PASS (`REG_OUT = 1`), `45/45` gate-level checks PASS on both mapped netlists |
| **ASIC (pre-layout)** | Yosys `0.33` + OpenSTA `2.3.1` on `sky130_fd_sc_hd` (`ss −40 °C 1.40 V`, `tt 25 °C 1.80 V`, `ff −40 °C 1.95 V`), `buf_4` output pads, full I/O SDC |

Specification: [docs/SPEC.md](docs/SPEC.md) · status: [STATUS.md](STATUS.md) · bug log: [notes/bugs.md](notes/bugs.md) · tool versions: [docs/TOOLCHAIN.md](docs/TOOLCHAIN.md) · future work: [notes/improvements.md](notes/improvements.md)

![Block diagram](docs/block_diagram.png)

Not drawn: `PCLK`, `PRESETn`, and the read-back of `count`, `irq_pending`, `pwm_out` into `apb_regs`.

## Key Results (`sky130_fd_sc_hd`, Pre-Layout, Ideal Clock)

| | `REG_OUT = 0` | `REG_OUT = 1`, v1.0 | `REG_OUT = 1`, v1.1 |
| :--- | :---: | :---: | :---: |
| Critical path | `PWDATA → PSLVERR` | `PWDATA →` register | `PADDR[4] →` register |
| Shortest period, `ss` | 19.2 ns | 13.6 ns | **10.8 ns** |
| Shortest period, `tt` | 5.3 ns | 3.5 ns | **3.0 ns** |
| Setup slack at 20 ns, `ss` / `tt` / `ff` | +0.324 / +5.916 / +6.655 ns | +3.854 / +9.914 / +10.704 ns | +5.562 / +10.201 / +10.879 ns |
| Hold slack at 20 ns, `ss` / `tt` / `ff` | +0.487 / +0.243 / +0.177 ns | +0.487 / +0.243 / +0.160 ns | +0.520 / +0.252 / +0.160 ns |
| Cell area (`tt`) | 4,693 µm² | 5,121 µm² | 4,946 µm² |
| Flip-flops | 53 | 71 | 71 |

The same 45 top-level checks pass on both mapped netlists. The logs of the v1.0 column are in tag [`v1.0.1`](https://github.com/Duwoang/digital-p3-apb3-timer-pwm/tree/v1.0.1/results/asic).

Evidence: [results/asic/sweep_ss_n40C_1v40.csv](results/asic/sweep_ss_n40C_1v40.csv), [results/asic/sweep_tt_025C_1v80.csv](results/asic/sweep_tt_025C_1v80.csv), [results/asic/stat_r0.txt](results/asic/stat_r0.txt), [results/asic/stat_r1.txt](results/asic/stat_r1.txt), [results/asic/sta_r1_p20_ss_n40C_1v40.log](results/asic/sta_r1_p20_ss_n40C_1v40.log), [results/asic/gls_r0.log](results/asic/gls_r0.log), [results/asic/gls_r1.log](results/asic/gls_r1.log).

![Setup slack vs clock period](docs/timing_sweep.svg)

![APB3 read, both versions](docs/apb_read_timing.png)

With `REG_OUT = 0` the logic delay is spent inside `ACCESS`, in the same cycle as both I/O delays. With `REG_OUT = 1` the data is captured at the end of `SETUP` and leaves a flip-flop, with no wait state.

v1.1 uses the error bit that is already registered at the end of `SETUP` to gate the write. The error check no longer sits in front of the register enables, so the path is shorter and the area is smaller.

## Verification Approach

- **Pin-only reference model:** `tb_apb_timer_top` predicts the outputs from the bus pins and compares them every cycle; it never reads DUT internals, so the same testbench runs on the RTL and on the mapped netlist.
- **Directed + random:** legal, illegal, back-to-back and mid-run accesses, then at least 300 random transfers, for both `REG_OUT` versions.
- **Assertions (SVA):** protocol rules for the bus driver and design invariants (`DUTY <= PERIOD`, `COUNT < PERIOD`, no commit on an error), attached with `bind`; 4 cover points show that the corner cases happened.
- **Gate level:** the 45 top-level checks run again on both `sky130` netlists; changing one NAND to a NOR makes the run fail.
- Large mutation and seed campaigns are in [digital-p2-uart-fifo-ip](https://github.com/Duwoang/digital-p2-uart-fifo-ip) and are not repeated here.

## Specifications & Assumptions

- **Bus:** APB3, `PREADY` always 1, 2 cycles per transfer; illegal accesses return `PSLVERR = 1` and change nothing.
- **Configuration rule:** `1 <= PERIOD` and `DUTY <= PERIOD`; both can be written only while `ENABLE = 0` (no shadow registers).
- **Reset:** `PRESETn`, synchronous, active-low, and timed like any other input (not a false path).
- **I/O timing (assumed, not given by a real chip):** input delay 40% and output delay 20% of the period, clock uncertainty 0.20 ns setup / 0.10 ns hold, output load 0.02 pF.
- **`REG_OUT = 1`** returns `COUNT` / `STATUS` as they were at the end of `SETUP`, one cycle earlier than `REG_OUT = 0`.

## Limitations

- Pre-layout only: ideal clock, zero wire parasitics, cell synthesis at `tt` corner (`buf_4` added to outputs). Real post-P&R slack will be worse.
- Gate-level simulation uses Yosys zero-delay functional cell models, so it checks the function of the netlist for the tested transfers only. It is not a formal equivalence proof and not a timing check.
- Single APB3 clock domain, no wait states, no shadow registers, no prescaler, no multiple PWM channels.

## What I Learned

1. **Combinational `PRDATA`/`PSLVERR` loses first at the `in2out` budget.** Even when `reg2reg` had >10 ns slack at `ss`, `in2out` barely cleared `20 ns` (`+0.324 ns`) because `input_delay` (40%) + `output_delay` (20%) consume 60% of the period.
2. **APB3 `SETUP` phase gives free pipelining.** Capturing `PRDATA`/`PSLVERR` at the end of `SETUP` (`REG_OUT = 1`) completely removes `in2out` with zero wait states, cutting the shortest `ss` period from `19.2 ns` to `13.6 ns` (`v1.0`) for `18` extra FFs.
3. **Reusing registered error state shrinks both delay and area (`v1.1`).** In `REG_OUT = 1`, `pslverr_q` already holds the error check at the end of `SETUP`. Gating `wr_ok` with `pslverr_q` instead of recomputing `err_val` in `ACCESS` moved the write-enable gating out of the critical cone, cutting shortest `ss` period from `13.6 ns` to `10.8 ns` and dropping area from `5,121 µm²` to `4,946 µm²` with the same `71` flip-flops.
4. **Pin-only testbenches pay off at gate level.** Because `tb_apb_timer_top` never peeks at `dut.count`, the exact same testbench passed unchanged on both `sky130` mapped netlists (`gls_r0`, `gls_r1`).

## Sources & AI Assistance

- ARM AMBA 3 APB Protocol Specification (v1.0) for `PSEL`/`PENABLE`/`PREADY`/`PSLVERR` phase rules; SkyWater `sky130_fd_sc_hd` Liberty libraries (Apache-2.0) via OpenROAD.
- AI tools (Claude) set the direction of the project and prepared the skeleton: the RTL structure, the scripts and the diagrams. The author implemented the RTL, the assertions, the constraints and the testbenches on that skeleton. The idea of v1.1 (reuse the registered error bit) came from an AI review of the critical path; the author implemented it and repeated all checks. AI also helped with the wording of the documents.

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

```text
rtl/          synthesizable RTL (5 modules)
tb/           testbenches; tb/bfm/ holds the APB master
sva/          assertions and cover points, attached with bind
constraints/  SDC file used by OpenSTA
common/       shared check macros
docs/         specification, toolchain notes, figures and their sources
results/      simulation logs; results/asic/ holds netlists, STA, sweeps, gate-level logs
notes/        bug log and future work
scripts/      regression, lint, coverage, synthesis, STA, sweep, gate-level simulation, plot
```
