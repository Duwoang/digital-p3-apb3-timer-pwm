// pwm_core: compares the counter with DUTY and registers the result. REQ-10 (SPEC section 5).
// The output comes from a flip-flop, so the comparator cannot create glitches on the pin.
module pwm_core (
  input  logic        clk,
  input  logic        rst_n,
  input  logic        enable,
  input  logic        pwm_en,
  input  logic [15:0] count,
  input  logic [15:0] duty,       // H, 0 .. N
  output logic        pwm_out     // one cycle after (enable && pwm_en && count < duty)
);
  always_ff @(posedge clk) begin
    if (!rst_n) begin
      pwm_out <= 1'b0;
    end else begin
      pwm_out <= enable && pwm_en && (count < duty);
    end
  end
endmodule
