// apb_regs: APB3 slave and register bank. REQ-01 .. REQ-07, REQ-13 (SPEC sections 3, 4 and 6).
// REG_OUT selects how PRDATA / PSLVERR are produced (SPEC section 6):
//   0 : combinational from PADDR / PWDATA, valid during ACCESS
//   1 : captured in flip-flops at the end of SETUP, still no wait state
module apb_regs #(
  parameter int REG_OUT = 0
)(
  input  logic        clk,
  input  logic        rst_n,        // synchronous, active-low
  // APB3 slave
  input  logic        psel, penable, pwrite,
  input  logic [7:0]  paddr,
  input  logic [31:0] pwdata,
  output logic [31:0] prdata,
  output logic        pready,       // always 1
  output logic        pslverr,
  // configuration
  output logic        enable, pwm_en, irq_en,
  output logic [15:0] period, duty,
  output logic        irq_clr,      // 1-cycle pulse: accepted write of 1 to STATUS[0]
  // status
  input  logic [15:0] count,
  input  logic        irq_pending, pwm_state
);
  localparam logic [7:0]  ADDR_CTRL   = 8'h00;
  localparam logic [7:0]  ADDR_PERIOD = 8'h04;
  localparam logic [7:0]  ADDR_DUTY   = 8'h08;
  localparam logic [7:0]  ADDR_COUNT  = 8'h0C;
  localparam logic [7:0]  ADDR_STATUS = 8'h10;
  localparam logic [7:0]  ADDR_IP_ID  = 8'h14;
  localparam logic [31:0] IP_ID_VAL   = 32'h41504233;

  logic [2:0]  ctrl_q;
  logic [15:0] period_q, duty_q;

  assign {irq_en, pwm_en, enable} = ctrl_q;
  assign period = period_q;
  assign duty   = duty_q;
  assign pready = 1'b1;

  // Combinational read data & error decode (independent of penable so SETUP can pre-latch it)
  logic [31:0] rd_val;
  logic        err_val;

  always_comb begin
    rd_val  = 32'd0;
    err_val = 1'b0;
    unique case (paddr)
      ADDR_CTRL: begin
        if (!pwrite) rd_val = {29'd0, ctrl_q};
      end
      ADDR_PERIOD: begin
        if (pwrite) begin
          err_val = enable || (pwdata[31:16] != 16'd0) || (pwdata[15:0] == 16'd0) || (pwdata[15:0] < duty_q);
        end else begin
          rd_val = {16'd0, period_q};
        end
      end
      ADDR_DUTY: begin
        if (pwrite) begin
          err_val = enable || (pwdata[31:16] != 16'd0) || (pwdata[15:0] > period_q);
        end else begin
          rd_val = {16'd0, duty_q};
        end
      end
      ADDR_COUNT: begin
        if (pwrite) err_val = 1'b1;
        else        rd_val  = {16'd0, count};
      end
      ADDR_STATUS: begin
        if (!pwrite) rd_val = {30'd0, pwm_state, irq_pending};
      end
      ADDR_IP_ID: begin
        if (pwrite) err_val = 1'b1;
        else        rd_val  = IP_ID_VAL;
      end
      default: begin
        err_val = 1'b1;
      end
    endcase
  end

  logic wr_ok, err_wr;
  assign wr_ok   = psel && penable && pwrite && !err_wr;
  assign irq_clr = wr_ok && (paddr == ADDR_STATUS) && pwdata[0];

  // Register bank writes (only at completing ACCESS edge with !err_val)
  always_ff @(posedge clk) begin
    if (!rst_n) begin
      ctrl_q   <= 3'd0;
      period_q <= 16'd1000;
      duty_q   <= 16'd500;
    end else if (wr_ok) begin
      unique case (paddr)
        ADDR_CTRL:   ctrl_q   <= pwdata[2:0];
        ADDR_PERIOD: period_q <= pwdata[15:0];
        ADDR_DUTY:   duty_q   <= pwdata[15:0];
        default: ;
      endcase
    end
  end

  // Bus output stage: REG_OUT=0 combinational, REG_OUT=1 registered at end of SETUP
  generate
    if (REG_OUT != 0) begin : g_reg_out
      logic [31:0] prdata_q;
      logic        pslverr_q;
      always_ff @(posedge clk) begin
        if (!rst_n) begin
          prdata_q  <= 32'd0;
          pslverr_q <= 1'b0;
        end else if (psel && !penable) begin
          prdata_q  <= (pwrite || err_val) ? 32'd0 : rd_val;
          pslverr_q <= err_val;
        end else begin
          prdata_q  <= 32'd0;
          pslverr_q <= 1'b0;
        end
      end
      assign prdata  = prdata_q;
      assign pslverr = pslverr_q;
      assign err_wr  = pslverr_q;   // v1.1: gate writes from registered SETUP error bit
    end else begin : g_comb_out
      assign prdata  = (psel && penable && !pwrite && !err_val) ? rd_val : 32'd0;
      assign pslverr = psel && penable && err_val;
      assign err_wr  = err_val;
    end
  endgenerate
endmodule
