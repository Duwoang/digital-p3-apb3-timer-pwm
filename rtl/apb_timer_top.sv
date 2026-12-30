// apb_timer_top: APB3 timer / PWM / interrupt peripheral. One clock (PCLK), synchronous active-low PRESETn.
module apb_timer_top #(
  parameter int REG_OUT = 0         // see apb_regs
)(
  input  logic        PCLK, PRESETn,
  input  logic        PSEL, PENABLE, PWRITE,
  input  logic [7:0]  PADDR,
  input  logic [31:0] PWDATA,
  output logic [31:0] PRDATA,
  output logic        PREADY, PSLVERR,
  output logic        pwm_out, irq
);
  // Keep these names: sva/apb_timer_sva.sv is bound to them.
  logic        enable, pwm_en, irq_en, irq_clr, irq_pending, rollover;
  logic [15:0] period, duty, count;

  apb_regs #(.REG_OUT(REG_OUT)) u_regs (
    .clk         (PCLK),
    .rst_n       (PRESETn),
    .psel        (PSEL),
    .penable     (PENABLE),
    .pwrite      (PWRITE),
    .paddr       (PADDR),
    .pwdata      (PWDATA),
    .prdata      (PRDATA),
    .pready      (PREADY),
    .pslverr     (PSLVERR),
    .enable      (enable),
    .pwm_en      (pwm_en),
    .irq_en      (irq_en),
    .period      (period),
    .duty        (duty),
    .irq_clr     (irq_clr),
    .count       (count),
    .irq_pending (irq_pending),
    .pwm_state   (pwm_out)
  );

  timer_core u_timer (
    .clk      (PCLK),
    .rst_n    (PRESETn),
    .enable   (enable),
    .period   (period),
    .count    (count),
    .rollover (rollover)
  );

  pwm_core u_pwm (
    .clk     (PCLK),
    .rst_n   (PRESETn),
    .enable  (enable),
    .pwm_en  (pwm_en),
    .count   (count),
    .duty    (duty),
    .pwm_out (pwm_out)
  );

  irq_ctrl u_irq (
    .clk         (PCLK),
    .rst_n       (PRESETn),
    .rollover    (rollover),
    .irq_clr     (irq_clr),
    .irq_en      (irq_en),
    .irq_pending (irq_pending),
    .irq         (irq)
  );
endmodule
