# Specification: APB3 Timer / PWM Peripheral

Status: **v1.1** (updated from FROZEN v1.0 for `REG_OUT = 1` registered error gating; `REG_OUT = 0` unchanged). Any later change here goes in the same commit as the RTL and the test that it affects.

## 1. Scope

| In scope | Out of scope |
|---|---|
| APB3 slave without wait states, 6 registers, 16-bit timer, one PWM output, one interrupt; mapping to `sky130_fd_sc_hd`, SDC, pre-layout STA at 3 corners, gate-level simulation | APB4, AXI/AHB, prescaler, shadow registers, several channels, clock gating, UVM, place and route, sign-off |

## 2. Requirements

| ID | Requirement |
|---|---|
| REQ-01 | A register changes only at the clock edge that completes an ACCESS (`PSEL && PENABLE && PREADY`), never in SETUP |
| REQ-02 | Back-to-back transfers: exactly one commit per transfer |
| REQ-03 | `PREADY` is always 1: every transfer takes 2 cycles |
| REQ-04 | An illegal access gives `PSLVERR = 1` in ACCESS and changes no register |
| REQ-05 | The 6 registers have the offsets, reset values and access types of section 4 |
| REQ-06 | Reserved bits of CTRL and STATUS read 0 and ignore writes; non-zero bits [31:16] in PERIOD / DUTY are an error |
| REQ-07 | Always `1 <= PERIOD` and `DUTY <= PERIOD`; both can be written only while ENABLE = 0 |
| REQ-08 | One timer period is exactly PERIOD cycles, including PERIOD = 1 |
| REQ-09 | ENABLE = 0 returns COUNT to 0 at the next edge; pending interrupts are kept |
| REQ-10 | `pwm_out` is HIGH for exactly DUTY cycles per period and comes from a flip-flop |
| REQ-11 | IRQ_PENDING is sticky; IRQ_EN masks only the `irq` output |
| REQ-12 | Write-1-to-clear and rollover at the same edge: SET wins |
| REQ-13 | A read returns the register value before the completing edge (`REG_OUT = 0`) or before the end of SETUP (`REG_OUT = 1`) |
| REQ-14 | Lint and synthesis: no latch, no multiple driver, no unmapped cell |
| REQ-15 | Every path is constrained; the only unconstrained endpoints are outputs tied to a constant |
| REQ-16 | STA is reported at 3 corners with two separate verdicts: `STA_FLOW_OK` and `TIMING_TARGET_MET` |
| REQ-17 | The top-level testbench passes on RTL and on the mapped netlist |

## 3. Bus

| Phase | PSEL | PENABLE | What happens |
|---|:-:|:-:|---|
| IDLE | 0 | 0 | nothing |
| SETUP | 1 | 0 | address, direction and write data become valid and stay stable through ACCESS |
| ACCESS | 1 | 1 | completes at the next rising edge because `PREADY = 1` |

`PSLVERR` is 0 outside ACCESS. `PRDATA` is 0 for a write and for an illegal read (choice of this project, not an APB rule).

## 4. Registers

| Offset | Name | Access | Bits | Reset |
|---|---|---|---|---|
| 0x00 | CTRL | RW | [0] ENABLE, [1] PWM_EN, [2] IRQ_EN | 0 |
| 0x04 | PERIOD | RW while ENABLE = 0 | [15:0] N | 1000 |
| 0x08 | DUTY | RW while ENABLE = 0 | [15:0] H | 500 |
| 0x0C | COUNT | RO | [15:0] | 0 |
| 0x10 | STATUS | [0] W1C, [1] RO | [0] IRQ_PENDING, [1] PWM_STATE (= `pwm_out`) | 0 |
| 0x14 | IP_ID | RO | `0x41504233` | same |

| Access | PSLVERR | Why |
|---|:-:|---|
| Any address other than the six offsets (unaligned included) | 1 | Undefined or unaligned register offset; prevents silent aliasing |
| Write COUNT or IP_ID | 1 | Read-only registers cannot be modified by software |
| Write PERIOD = 0, or PERIOD < current DUTY | 1 | Rejects invalid config explicitly instead of silently clamping DUTY |
| Write DUTY > current PERIOD | 1 | Prevents impossible duty cycle > 100% and preserves `DUTY <= PERIOD` invariant |
| Write PERIOD or DUTY while ENABLE = 1 | 1 | No shadow registers in scope; avoids mid-period glitch/inconsistency |
| Write STATUS with any value | 0 | W1C register: writing `0` is a legal no-op, writing `1` to bit 0 clears `IRQ_PENDING` |

Because of the DUTY / PERIOD rule the order of writes matters. Legal sequence from reset `(1000, 500)`:
- To `(N = 1, H = 0)`: write **`DUTY = 0`**, then **`PERIOD = 1`**.
- To `(N = 2000, H = 1500)`: write **`PERIOD = 2000`**, then **`DUTY = 1500`**.

## 5. Timer, PWM, interrupt

- COUNT runs 0, 1, ..., N−1, 0. `rollover` is 1 in the cycle with COUNT = N−1.
- `pwm_out` is one cycle later than the comparison `ENABLE && PWM_EN && COUNT < DUTY`. The number of HIGH cycles per period does not change.
- IRQ_PENDING is set at the edge that ends the rollover cycle.

Hand trace for `N = 5, H = 2`, first cycles after `ENABLE` is written:

| Cycle | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 |
|---|:-:|:-:|:-:|:-:|:-:|:-:|:-:|:-:|
| ENABLE | 0 | 1 | 1 | 1 | 1 | 1 | 1 | 1 |
| COUNT | 0 | 0 | 1 | 2 | 3 | 4 | 0 | 1 |
| rollover | 0 | 0 | 0 | 0 | 0 | 1 | 0 | 0 |
| pwm_out | 0 | 0 | 1 | 1 | 0 | 0 | 0 | 1 |
| IRQ_PENDING | 0 | 0 | 0 | 0 | 0 | 0 | 1 | 1 |

## 6. Two versions of the bus outputs

| | `REG_OUT = 0` | `REG_OUT = 1` |
|---|---|---|
| `PRDATA`, `PSLVERR` | combinational from `PADDR` / `PWDATA` | captured at the end of SETUP |
| Write-enable error gating (`wr_ok`) | combinational `err_val` | `v1.0`: combinational `err_val`; **`v1.1`**: registered `pslverr_q` (`err_wr`) captured at end of SETUP |
| Longest path type | input → output | input → flip-flop (`in2reg`) |
| COUNT / STATUS value returned | value before the completing edge (end of ACCESS) | value at the end of SETUP (1 cycle earlier) |
| Wait states | 0 | 0; `PADDR`/`PWRITE`/`PWDATA` are already valid and stable during SETUP |
| Cost / measured period (`ss`, `tt`) | `53` FFs, `4,693 µm²`; `19.2 ns` (`ss`), `5.3 ns` (`tt`) | `71` FFs (`+18`), `4,946 µm²` (`v1.0`: `5,121 µm²`); **`10.8 ns`** (`ss`, `v1.0`: `13.6 ns`), **`3.0 ns`** (`tt`, `v1.0`: `3.5 ns`) |

![APB3 read, both versions](apb_read_timing.png)

Version 0 is kept in the repository to show the result before and after; `v1.0` `REG_OUT = 1` numbers are retained in `README.md` alongside `v1.1`.

## 7. Timing assumptions

Reference clock 50 MHz (20 ns). Cells from the tt corner; STA at ss (−40 °C, 1.40 V), tt (25 °C, 1.80 V), ff (−40 °C, 1.95 V). Ideal clock, no wire delay.

| Constraint | Value | Reason |
|---|---|---|
| Clock uncertainty, setup / hold | 0.20 ns / 0.10 ns | Ideal-clock margin for PLL/tree jitter & skew |
| Input delay, max / min | `0.4 * PERIOD` / 0.20 ns | Bus master + interconnect budget (40% of cycle) |
| Output delay, max / min | `0.2 * PERIOD` / 0.00 ns | Downstream receiver setup budget (20% of cycle) |
| Input transition | 0.10 ns | Typical sky130 driven input slew |
| Output load | 0.02 pF | `scripts/synth.sh` puts a `buf_4` on every output |

Prediction before running STA: `slack = P - 0.2 - 0.4P - 0.2P - logic = 0.4P - 0.2 - logic`.
- At `P = 20 ns`: **`7.8 ns`** left for `in2out` logic.
- At `P = 10 ns`: **`3.8 ns`** left for `in2out` logic.

## 8. Test matrix

Results are recorded in [STATUS.md](../STATUS.md).

| Test | REQ | Stimulus | Expected | Testbench |
|---|---|---|---|---|
| S01 | 05 | read all registers after reset | reset values | `tb_apb_timer_top` |
| S02 | 05 | write then read CTRL, PERIOD, DUTY | same values | `tb_apb_timer_top` |
| S03 | 01 | observe outputs during SETUP | no change before ACCESS completes | `tb_apb_timer_top` |
| S04 | 02 | back-to-back writes and reads | one commit each | `tb_apb_timer_top` |
| S05 | 04 | unmapped and unaligned addresses | `PSLVERR`, no change | `tb_apb_timer_top` |
| S06 | 04 | write COUNT, IP_ID | `PSLVERR`, no change | `tb_apb_timer_top` |
| S07 | 04, 07 | PERIOD = 0, DUTY > PERIOD, PERIOD < DUTY | `PSLVERR`, old value kept | `tb_apb_timer_top` |
| S08 | 04, 07 | write PERIOD / DUTY while running | `PSLVERR`, timer keeps running | `tb_apb_timer_top` |
| S09 | 06 | reserved bits, upper 16 bits | section 4 | `tb_apb_timer_top` |
| S10 | 08 | N = 1, 2, 5 | exact period | `tb_timer_pwm` |
| S11 | 10 | H = 0, H = N, H/N = 2/5 | exact number of HIGH cycles | `tb_timer_pwm` |
| S12 | 09 | clear ENABLE / PWM_EN in mid-period | COUNT 0, `pwm_out` LOW | `tb_apb_timer_top` |
| S13 | 11 | interrupt with IRQ_EN = 0, then 1 | pending kept, `irq` masked | `tb_apb_timer_top` |
| S14 | 12 | clear at the rollover edge | pending stays 1 | `tb_apb_timer_top` |
| S15 | 05 | reset while running | reset values | `tb_apb_timer_top` |
| S16 | 13 | read COUNT while running | value defined by REG_OUT | `tb_apb_timer_top` |
| S17 | 04, 05 | ≥ 300 random transfers, legal and illegal | matches the model | `tb_apb_timer_top` |
| S18 | — | one wrong expected value on purpose | the checker reports it | `tb_apb_timer_top` |
| E01 | 14 | `make lint`, `make synth` for both versions | no latch, all cells mapped | `scripts/synth.sh` |
| E02 | 15, 16 | `make sta PERIOD=20` | `STA_FLOW_OK`, slack table | `scripts/sta.sh` |
| E03 | 16 | `make sweep` at ss and tt | shortest period of each version | `scripts/sweep.sh` |
| E04 | 17 | `make gls` for both versions | same tests pass on the netlist | `scripts/gls.sh` |
| E05 | — | clean checkout | regression passes on GitHub Actions | `.github/workflows/ci.yml` |

Not included: long random regressions, wait states and a large mutation suite. They would repeat what `digital-p2-uart-fifo-ip` covers.
