// tb_timer_pwm: S10, S11 (timer_core + pwm_core without the bus).
//   for (N,H) = (1,0) (1,1) (2,1) (5,2) (4,4) and (100,37): over 3 periods, count HIGH cycles and rollovers
`timescale 1ns/1ps
`include "check.svh"
module tb_timer_pwm;
  int errors = 0;
  logic        clk = 1'b0, rst_n = 1'b0, enable = 1'b0, pwm_en = 1'b0;
  logic [15:0] period = 16'd1, duty = 16'd0, count;
  logic        rollover, pwm_out;

  timer_core u_timer (.*);
  pwm_core   u_pwm   (.*);

  always #10 clk = ~clk;   // 50 MHz

  task automatic run_case(input int n, input int h, input string name);
    int hi_cnt, ro_cnt;
    @(negedge clk);
    enable = 1'b0; pwm_en = 1'b0;
    period = 16'(n); duty = 16'(h);
    @(posedge clk); @(negedge clk);
    enable = 1'b1; pwm_en = 1'b1;
    hi_cnt = 0; ro_cnt = 0;
    // Measure 3 full periods (pwm_out lags comparison by 1 cycle)
    for (int c = 0; c < 3 * n; c++) begin
      @(posedge clk);
      if (rollover) ro_cnt++;
      if (c > 0 && pwm_out) hi_cnt++;
    end
    // Capture final lagged pwm_out bit of the 3rd period
    @(posedge clk);
    if (pwm_out) hi_cnt++;
    `CHECK({name, "_rollovers"}, 3, ro_cnt)
    `CHECK({name, "_hi_cycles"}, 3 * h, hi_cnt)
    @(negedge clk);
    enable = 1'b0; pwm_en = 1'b0;
    @(posedge clk);
    @(negedge clk);
    `CHECK({name, "_count_clr"}, 16'd0, count)
    `CHECK({name, "_pwm_low"},   1'b0,  pwm_out)
  endtask

  initial begin
`ifdef WAVE
    $dumpfile("wave.vcd"); $dumpvars(0, tb_timer_pwm);
`endif
    repeat (3) @(negedge clk);
    rst_n = 1'b1;
    run_case(1,   0,  "N1_H0");
    run_case(1,   1,  "N1_H1");
    run_case(2,   1,  "N2_H1");
    run_case(5,   2,  "N5_H2");
    run_case(4,   4,  "N4_H4");
    run_case(100, 37, "N100_H37");
    `TB_DONE
  end

  initial begin #5ms; $fatal(1, "FAIL timeout"); end
endmodule
