# Run by scripts/sta.sh. Environment: LIB, NET, PERIOD.
read_liberty $::env(LIB)
read_verilog $::env(NET)
link_design apb_timer_top
set period $::env(PERIOD)
source constraints/apb_timer.sdc
puts "== units"; report_units
puts "== check_setup (only outputs tied to a constant may appear below)"
check_setup -verbose
puts "== end check_setup"
set inputs {}
foreach p [all_inputs] { if {[get_property $p full_name] ne "PCLK"} { lappend inputs $p } }
set regs [all_registers -clock_pins]
set outs [all_outputs]
puts "== PATH setup in2reg";  report_checks -path_delay max -from $inputs -to [all_registers -data_pins] -digits 3
puts "== PATH setup reg2reg"; report_checks -path_delay max -from $regs   -to [all_registers -data_pins] -digits 3
puts "== PATH setup reg2out"; report_checks -path_delay max -from $regs   -to $outs -digits 3
puts "== PATH setup in2out";  report_checks -path_delay max -from $inputs -to $outs -digits 3
puts "== PATH hold worst";    report_checks -path_delay min -digits 3
puts "== SUMMARY"
report_worst_slack -max -digits 3
report_worst_slack -min -digits 3
report_tns -digits 3
