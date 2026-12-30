// irq_ctrl: the only owner of the sticky pending bit. REQ-11, REQ-12 (SPEC section 5).
module irq_ctrl (
  input  logic clk,
  input  logic rst_n,
  input  logic rollover,      // sets pending
  input  logic irq_clr,       // clears pending (accepted write of 1 to STATUS[0])
  input  logic irq_en,        // masks the output only, never clears pending
  output logic irq_pending,
  output logic irq
);
  // SET wins over CLEAR when rollover and irq_clr coincide (REQ-12)
  always_ff @(posedge clk) begin
    if (!rst_n) begin
      irq_pending <= 1'b0;
    end else if (rollover) begin
      irq_pending <= 1'b1;
    end else if (irq_clr) begin
      irq_pending <= 1'b0;
    end
  end

  assign irq = irq_pending && irq_en;
endmodule
