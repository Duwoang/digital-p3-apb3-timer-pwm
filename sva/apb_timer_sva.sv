// apb_timer_sva: assertions and cover points for apb_timer_top, attached with `bind` (the RTL is not edited).
module apb_timer_sva (
  input logic        PCLK, PRESETn, PSEL, PENABLE, PWRITE,
  input logic [7:0]  PADDR,
  input logic [31:0] PWDATA, PRDATA,
  input logic        PREADY, PSLVERR, pwm_out, irq,
  input logic        enable, irq_pending,
  input logic [15:0] period, duty, count
);
  logic _unused_ok;
  assign _unused_ok = &{1'b0, PRDATA, pwm_out, irq, PREADY};

  // Protocol rules (check the BFM / master)
  a_setup_then_access: assert property (@(posedge PCLK) disable iff (!PRESETn)
      PSEL && !PENABLE |=> PSEL && PENABLE)
    else $fatal(1, "FAIL a_setup_then_access");

  a_stable_in_access: assert property (@(posedge PCLK) disable iff (!PRESETn)
      PSEL && !PENABLE |=> ($stable(PADDR) && $stable(PWRITE) && $stable(PWDATA)))
    else $fatal(1, "FAIL a_stable_in_access");

  // Design invariants
  a_config_invariant: assert property (@(posedge PCLK) disable iff (!PRESETn)
      (period != 16'd0) && (duty <= period))
    else $fatal(1, "FAIL a_config_invariant period=%0d duty=%0d", period, duty);

  a_error_no_commit: assert property (@(posedge PCLK) disable iff (!PRESETn)
      (PSEL && PENABLE && PSLVERR) |=> ($stable(period) && $stable(duty)))
    else $fatal(1, "FAIL a_error_no_commit");

  a_count_in_range: assert property (@(posedge PCLK) disable iff (!PRESETn)
      enable |-> (count < period))
    else $fatal(1, "FAIL a_count_in_range count=%0d period=%0d", count, period);

  c_write_error:       cover property (@(posedge PCLK) disable iff (!PRESETn) PSEL && PENABLE && PWRITE && PSLVERR);
  c_back_to_back:      cover property (@(posedge PCLK) disable iff (!PRESETn) (PSEL && PENABLE) |=> (PSEL && !PENABLE));
  c_clear_at_rollover: cover property (@(posedge PCLK) disable iff (!PRESETn)
      enable && (count == (period - 16'd1)) && PSEL && PENABLE && PWRITE && (PADDR == 8'h10) && PWDATA[0] && irq_pending);
  c_read_count_running: cover property (@(posedge PCLK) disable iff (!PRESETn)
      enable && PSEL && PENABLE && !PWRITE && (PADDR == 8'h0C));
endmodule

bind apb_timer_top apb_timer_sva u_sva (.*);
