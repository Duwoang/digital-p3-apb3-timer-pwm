# apb_timer.sdc: timing assumptions for apb_timer_top. Read by scripts/sta.tcl, which sets $period (ns) first.
# Every number except the clock is an assumption about the chip around this block; reasons are in SPEC section 7.
create_clock -name PCLK -period $period [get_ports PCLK]

set_clock_uncertainty -setup 0.20 [get_clocks PCLK]
set_clock_uncertainty -hold  0.10 [get_clocks PCLK]

# All non-clock inputs, including synchronous reset PRESETn (NOT a false path)
set in_ports [delete_from_list [all_inputs] [get_ports PCLK]]
set_input_delay  -max [expr {0.4 * $period}] -clock PCLK $in_ports
set_input_delay  -min 0.20                  -clock PCLK $in_ports
set_input_transition  0.10                              $in_ports

# All outputs (note: PREADY tied to 1'b1 may appear unconstrained in check_setup)
set out_ports [all_outputs]
set_output_delay -max [expr {0.2 * $period}] -clock PCLK $out_ports
set_output_delay -min 0.00                  -clock PCLK $out_ports
set_load              0.02                              $out_ports
