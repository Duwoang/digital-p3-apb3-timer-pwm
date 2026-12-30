// timer_core: 16-bit period counter. REQ-08, REQ-09 (SPEC section 5).
module timer_core (
  input  logic        clk,
  input  logic        rst_n,      // synchronous, active-low
  input  logic        enable,
  input  logic [15:0] period,     // N, 1 .. 65535 (0 is rejected by apb_regs)
  output logic [15:0] count,      // 0 .. N-1; returns to 0 on the edge after enable goes 0
  output logic        rollover    // 1 during the last cycle of a period (enable && count == N-1)
);
  logic [15:0] cnt_q;

  assign count    = cnt_q;
  assign rollover = enable && (cnt_q == (period - 16'd1));

  always_ff @(posedge clk) begin
    if (!rst_n || !enable) begin
      cnt_q <= 16'd0;
    end else if (rollover) begin
      cnt_q <= 16'd0;
    end else begin
      cnt_q <= cnt_q + 16'd1;
    end
  end
endmodule
