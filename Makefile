# APB3 Timer/PWM IP. Run in WSL2 (make, Verilator 5.020, Yosys 0.33, OpenSTA).
#   make sim T=tb_timer_pwm              # one testbench; WAVE=1 dumps wave.vcd; SEED=7 picks the $urandom seed
#   make sim T=tb_apb_timer_top REG_OUT=1 # same tests on the variant with registered PRDATA / PSLVERR
#   make regress                         # every testbench (both variants) + lint, logs in results/
#   make seeds T=tb_apb_timer_top N=20   # seeds 1..N
#   make lint | cov
#   make libs                            # download the 3 sky130 corner libraries to $(PDK) (about 100 MB)
#   make synth REG_OUT=0                 # Yosys mapping to sky130 (tt) -> results/asic/net_r0.v
#   make sta   REG_OUT=0 PERIOD=20       # OpenSTA, 3 corners, constraints/apb_timer.sdc
#   make sweep                           # worst slack versus clock period for both variants
#   make gls   REG_OUT=0                 # tb_apb_timer_top on the mapped netlist
T       ?= tb_timer_pwm
SEED    ?= 1
N       ?= 20
REG_OUT ?= 0
PERIOD  ?= 20
RTL_DIR ?= rtl
PDK     ?= $(HOME)/pdk
BLD     ?= $(HOME)/.cache/p3-build/$(T)_r$(REG_OUT)
export PDK REG_OUT PERIOD SEED

HAS_VAR := $(shell grep -l 'parameter int REG_OUT' tb/$(T).sv 2>/dev/null)
SRC     := $(wildcard $(RTL_DIR)/*.sv) $(wildcard sva/*.sv) $(wildcard tb/bfm/*.sv) tb/$(T).sv
# --assert is required: without it Verilator skips every SVA assertion silently.
VFLAGS  := --binary --timing --assert -j 0 -Icommon -Wno-TIMESCALEMOD $(if $(HAS_VAR),-GREG_OUT=$(REG_OUT))

.PHONY: sim regress lint cov seeds libs synth sta sweep gls clean

sim:
	@mkdir -p $(BLD)
	@verilator $(VFLAGS) --Mdir $(BLD) --top-module $(T) $(if $(WAVE),--trace -DWAVE=1) $(SRC) >$(BLD)/build.log 2>&1 || { cat $(BLD)/build.log; echo "BUILD ERROR"; exit 1; }
	@echo "INFO $(T) seed=$(SEED)$(if $(HAS_VAR), REG_OUT=$(REG_OUT))"
	@$(BLD)/V$(T) +verilator+seed+$(SEED)

regress:
	@bash scripts/regress.sh
lint:
	@bash scripts/lint.sh
cov:
	@bash scripts/func_cov.sh
seeds:
	@bash scripts/seeds.sh $(T) $(N)
libs:
	@bash scripts/get_libs.sh
synth:
	@bash scripts/synth.sh
sta:
	@bash scripts/sta.sh
sweep:
	@bash scripts/sweep.sh
gls:
	@bash scripts/gls.sh
clean:
	rm -rf $(HOME)/.cache/p3-build wave.vcd
