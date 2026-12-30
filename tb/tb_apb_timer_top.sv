// tb_apb_timer_top: S01-S09, S12-S18. Used for both REG_OUT variants and gate-level simulation,
// so it observes ONLY the DUT pins (a netlist has no `dut.count`).
`timescale 1ns/1ps
`include "check.svh"
module tb_apb_timer_top #(
  parameter int REG_OUT = 0
);
  localparam logic [7:0]  ADDR_CTRL   = 8'h00;
  localparam logic [7:0]  ADDR_PERIOD = 8'h04;
  localparam logic [7:0]  ADDR_DUTY   = 8'h08;
  localparam logic [7:0]  ADDR_COUNT  = 8'h0C;
  localparam logic [7:0]  ADDR_STATUS = 8'h10;
  localparam logic [7:0]  ADDR_IP_ID  = 8'h14;
  localparam logic [31:0] IP_ID_VAL   = 32'h41504233;

  int errors = 0;
  logic        PCLK = 1'b0, PRESETn = 1'b0, PSEL, PENABLE, PWRITE, PREADY, PSLVERR, pwm_out, irq;
  logic [7:0]  PADDR;
  logic [31:0] PWDATA, PRDATA;

`ifdef GATE
  apb_timer_top dut (.*);
`else
  apb_timer_top #(.REG_OUT(REG_OUT)) dut (.*);
`endif

  apb_master m (.clk(PCLK), .psel(PSEL), .penable(PENABLE), .pwrite(PWRITE), .paddr(PADDR), .pwdata(PWDATA),
                .prdata(PRDATA), .pready(PREADY), .pslverr(PSLVERR));

  always #10 PCLK = ~PCLK;

  // Independent pin-only reference model
  logic [2:0]  m_ctrl;
  logic [15:0] m_period, m_duty, m_count;
  logic        m_pwm, m_pending;
  logic [31:0] m_prdata_q;
  logic        m_pslverr_q;
  bit          sb_en = 1'b0;

  function automatic logic eval_err(input logic pwr, input logic [7:0] pa, input logic [31:0] wd);
    case (pa)
      ADDR_CTRL:   return 1'b0;
      ADDR_PERIOD: return pwr && (m_ctrl[0] || (wd[31:16] != 16'd0) || (wd[15:0] == 16'd0) || (wd[15:0] < m_duty));
      ADDR_DUTY:   return pwr && (m_ctrl[0] || (wd[31:16] != 16'd0) || (wd[15:0] > m_period));
      ADDR_COUNT:  return pwr;
      ADDR_STATUS: return 1'b0;
      ADDR_IP_ID:  return pwr;
      default:     return 1'b1;
    endcase
  endfunction

  function automatic logic [31:0] eval_rd(input logic pwr, input logic [7:0] pa);
    if (pwr) return 32'd0;
    case (pa)
      ADDR_CTRL:   return {29'd0, m_ctrl};
      ADDR_PERIOD: return {16'd0, m_period};
      ADDR_DUTY:   return {16'd0, m_duty};
      ADDR_COUNT:  return {16'd0, m_count};
      ADDR_STATUS: return {30'd0, m_pwm, m_pending};
      ADDR_IP_ID:  return IP_ID_VAL;
      default:     return 32'd0;
    endcase
  endfunction

  always @(posedge PCLK) begin
    if (!PRESETn) begin
      m_ctrl      <= 3'd0;
      m_period    <= 16'd1000;
      m_duty      <= 16'd500;
      m_count     <= 16'd0;
      m_pwm       <= 1'b0;
      m_pending   <= 1'b0;
      m_prdata_q  <= 32'd0;
      m_pslverr_q <= 1'b0;
    end else begin
      logic ro, err_now, wr_ok, clr_now;
      logic [31:0] rd_now, exp_prdata;
      logic        exp_pslverr;

      ro      = m_ctrl[0] && (m_count == (m_period - 16'd1));
      err_now = eval_err(PWRITE, PADDR, PWDATA);
      rd_now  = eval_rd(PWRITE, PADDR);
      wr_ok   = PSEL && PENABLE && PWRITE && !err_now;
      clr_now = wr_ok && (PADDR == ADDR_STATUS) && PWDATA[0];

      // Compare pin outputs against model (S03, S16, S17)
      if (sb_en) begin
        if (REG_OUT != 0) begin
          exp_prdata  = m_prdata_q;
          exp_pslverr = m_pslverr_q;
        end else begin
          exp_prdata  = (PSEL && PENABLE && !PWRITE && !err_now) ? rd_now : 32'd0;
          exp_pslverr = PSEL && PENABLE && err_now;
        end
        if (PRDATA !== exp_prdata) begin
          $display("FAIL sb_prdata addr=%02h wr=%0b en=%0b exp=%08h got=%08h @%0t", PADDR, PWRITE, PENABLE, exp_prdata, PRDATA, $time);
          errors++;
        end
        if (PSLVERR !== exp_pslverr) begin
          $display("FAIL sb_pslverr addr=%02h wr=%0b en=%0b exp=%0b got=%0b @%0t", PADDR, PWRITE, PENABLE, exp_pslverr, PSLVERR, $time);
          errors++;
        end
        if (PREADY !== 1'b1) begin
          $display("FAIL sb_pready got=%0b @%0t", PREADY, $time);
          errors++;
        end
        if (pwm_out !== m_pwm) begin
          $display("FAIL sb_pwm_out exp=%0b got=%0b @%0t", m_pwm, pwm_out, $time);
          errors++;
        end
        if (irq !== (m_pending && m_ctrl[2])) begin
          $display("FAIL sb_irq exp=%0b got=%0b @%0t", (m_pending && m_ctrl[2]), irq, $time);
          errors++;
        end
      end

      // Advance model state
      if (PSEL && !PENABLE) begin
        m_prdata_q  <= (PWRITE || err_now) ? 32'd0 : rd_now;
        m_pslverr_q <= err_now;
      end else begin
        m_prdata_q  <= 32'd0;
        m_pslverr_q <= 1'b0;
      end

      m_pwm <= m_ctrl[0] && m_ctrl[1] && (m_count < m_duty);
      if (!m_ctrl[0] || ro) m_count <= 16'd0;
      else                  m_count <= m_count + 16'd1;

      if (ro)           m_pending <= 1'b1;
      else if (clr_now) m_pending <= 1'b0;

      if (wr_ok) begin
        case (PADDR)
          ADDR_CTRL:   m_ctrl   <= PWDATA[2:0];
          ADDR_PERIOD: m_period <= PWDATA[15:0];
          ADDR_DUTY:   m_duty   <= PWDATA[15:0];
          default: ;
        endcase
      end
    end
  end

  // Counts HIGH cycles of pwm_out over n cycles, starting 2 cycles after the call (pwm_out is one cycle late)
  int high_cycles, errors_before;
  task automatic count_high(input int n);
    high_cycles = 0;
    repeat (2) @(posedge PCLK);
    repeat (n) begin @(posedge PCLK); if (pwm_out) high_cycles++; end
    @(negedge PCLK);
  endtask

  initial begin
    logic [31:0] rdata;
    logic        err;
    logic [7:0]  addrs[8] = '{ADDR_CTRL, ADDR_PERIOD, ADDR_DUTY, ADDR_COUNT, ADDR_STATUS, ADDR_IP_ID, 8'h18, 8'h02};

`ifdef WAVE
    $dumpfile("wave.vcd"); $dumpvars(0, tb_apb_timer_top);
`endif
    repeat (3) @(negedge PCLK);
    PRESETn = 1'b1;
    sb_en   = 1'b1;

    // S01: reset values
    m.read(ADDR_CTRL,   rdata, err); `CHECK("S01_ctrl_rst",   32'd0,    rdata) `CHECK("S01_ctrl_err",   1'b0, err)
    m.read(ADDR_PERIOD, rdata, err); `CHECK("S01_period_rst", 32'd1000, rdata)
    m.read(ADDR_DUTY,   rdata, err); `CHECK("S01_duty_rst",   32'd500,  rdata)
    m.read(ADDR_COUNT,  rdata, err); `CHECK("S01_count_rst",  32'd0,    rdata)
    m.read(ADDR_STATUS, rdata, err); `CHECK("S01_status_rst", 32'd0,    rdata)
    m.read(ADDR_IP_ID,  rdata, err); `CHECK("S01_ipid_rst",   IP_ID_VAL, rdata)

    // S02 + S04: legal write order -> (2000, 1500) back-to-back, then read back
    m.write(ADDR_PERIOD, 32'd2000, err, 1'b1); `CHECK("S02_wr_p2000", 1'b0, err)
    m.write(ADDR_DUTY,   32'd1500, err, 1'b1); `CHECK("S02_wr_d1500", 1'b0, err)
    m.read (ADDR_PERIOD, rdata,    err, 1'b1); `CHECK("S04_rd_p2000", 32'd2000, rdata)
    m.read (ADDR_DUTY,   rdata,    err, 1'b0); `CHECK("S04_rd_d1500", 32'd1500, rdata)

    // Legal write order -> (1, 0): DUTY first, then PERIOD
    m.write(ADDR_DUTY,   32'd0, err); `CHECK("ORDER_d0", 1'b0, err)
    m.write(ADDR_PERIOD, 32'd1, err); `CHECK("ORDER_p1", 1'b0, err)

    // S05: unmapped and unaligned addresses
    m.read (8'h18, rdata, err); `CHECK("S05_unmap_rd_err", 1'b1, err) `CHECK("S05_unmap_rd_zero", 32'd0, rdata)
    m.write(8'h18, 32'd1, err); `CHECK("S05_unmap_wr_err", 1'b1, err)
    m.read (8'h02, rdata, err); `CHECK("S05_unalign_err",  1'b1, err)

    // S06: write RO registers
    m.write(ADDR_COUNT, 32'd7, err); `CHECK("S06_wr_count_err", 1'b1, err)
    m.write(ADDR_IP_ID, 32'd7, err); `CHECK("S06_wr_ipid_err",  1'b1, err)

    // S07: config invariant errors
    m.write(ADDR_PERIOD, 32'd0, err);  `CHECK("S07_p0_err",   1'b1, err)
    m.write(ADDR_DUTY,   32'd2, err);  `CHECK("S07_dgtp_err", 1'b1, err)
    m.write(ADDR_PERIOD, 32'd5, err);  `CHECK("S07_setup_p5", 1'b0, err)
    m.write(ADDR_DUTY,   32'd3, err);  `CHECK("S07_setup_d3", 1'b0, err)
    m.write(ADDR_PERIOD, 32'd2, err);  `CHECK("S07_pltd_err", 1'b1, err)

    // S09: reserved bits & upper 16 bits
    m.write(ADDR_CTRL,   32'hFFFF_FFFA, err); `CHECK("S09_ctrl_rsv_ok", 1'b0, err)
    m.read (ADDR_CTRL,   rdata,         err); `CHECK("S09_ctrl_rsv_rd", 32'h2, rdata)
    m.write(ADDR_PERIOD, 32'h0001_0005, err); `CHECK("S09_p_hi_err",    1'b1, err)
    m.write(ADDR_DUTY,   32'h0001_0002, err); `CHECK("S09_d_hi_err",    1'b1, err)
    m.write(ADDR_CTRL,   32'd0,         err); `CHECK("S09_ctrl_clr",    1'b0, err)

    // S08 + S13 + S16: start timer with N=5, H=2, PWM_EN=1, IRQ_EN=0 -> writes rejected, pending kept, irq masked
    m.write(ADDR_DUTY,   32'd2, err);
    m.write(ADDR_PERIOD, 32'd5, err);
    m.write(ADDR_CTRL,   32'b011, err);
    m.write(ADDR_PERIOD, 32'd9, err); `CHECK("S08_wr_p_run_err", 1'b1, err)
    m.write(ADDR_DUTY,   32'd1, err); `CHECK("S08_wr_d_run_err", 1'b1, err)
    m.read (ADDR_COUNT,  rdata, err); `CHECK("S16_count_running_valid", 1'b1, rdata < 32'd5)
    repeat (6) @(posedge PCLK);
    @(negedge PCLK);
    m.read (ADDR_STATUS, rdata, err); `CHECK("S13_pending_hi", 1'b1, rdata[0])
    `CHECK("S13_irq_masked", 1'b0, irq)
    m.write(ADDR_CTRL, 32'b111, err);
    `CHECK("S13_irq_unmasked", 1'b1, irq)

    // S11 on the bus: DUTY = PERIOD is legal and gives a constant HIGH output; DUTY = 0 a constant LOW
    m.write(ADDR_CTRL,   32'b000, err);
    m.write(ADDR_DUTY,   32'd5, err); `CHECK("S11_duty_eq_period_ok", 1'b0, err)
    m.write(ADDR_CTRL,   32'b011, err);
    count_high(20);  `CHECK("S11_full_duty_high_cycles", 20, high_cycles)
    m.write(ADDR_CTRL,   32'b000, err);
    m.write(ADDR_DUTY,   32'd0, err);
    m.write(ADDR_CTRL,   32'b011, err);
    count_high(20);  `CHECK("S11_zero_duty_high_cycles", 0, high_cycles)

    // S14: clear STATUS[0] coinciding with rollover (PERIOD=2 guarantees frequent overlap)
    m.write(ADDR_CTRL, 32'b000, err);
    m.write(ADDR_DUTY, 32'd1, err);
    m.write(ADDR_PERIOD, 32'd2, err);
    m.write(ADDR_STATUS, 32'd1, err);
    m.write(ADDR_CTRL, 32'b111, err);
    for (int k = 0; k < 6; k++) begin
      m.write(ADDR_STATUS, 32'd1, err, 1'b1);
    end
    // PERIOD = 2 and one transfer every 2 cycles: every write above hit a rollover, so pending must have survived
    `CHECK("S14_set_wins_irq", 1'b1, irq)
    m.write(ADDR_STATUS, 32'd0, err, 1'b0);

    // S12: disable in mid-period -> COUNT=0, pwm_out=0
    m.write(ADDR_CTRL, 32'b000, err);
    repeat (2) @(posedge PCLK);
    @(negedge PCLK);
    m.read(ADDR_COUNT, rdata, err); `CHECK("S12_count_zero", 32'd0, rdata)
    `CHECK("S12_pwm_zero", 1'b0, pwm_out)

    // S15: reset while running
    m.write(ADDR_CTRL, 32'b111, err);
    repeat (4) @(posedge PCLK);
    @(negedge PCLK);
    PRESETn = 1'b0; sb_en = 1'b0;
    repeat (3) @(negedge PCLK);
    PRESETn = 1'b1; sb_en = 1'b1;
    m.read(ADDR_PERIOD, rdata, err); `CHECK("S15_period_rst", 32'd1000, rdata)
    m.read(ADDR_CTRL,   rdata, err); `CHECK("S15_ctrl_rst",   32'd0,    rdata)

    // S17: >= 300 random legal & illegal APB transfers, every cycle compared with the model
    errors_before = errors;
    for (int i = 0; i < 320; i++) begin
      logic [7:0]  a;
      logic [31:0] d, rd;
      logic        wr, ks, e;
      a  = addrs[$urandom_range(0, 7)];
      wr = ($urandom_range(0, 1) == 1);
      ks = ($urandom_range(0, 1) == 1);
      case ($urandom_range(0, 3))
        0: d = 32'($urandom_range(0, 15));
        1: d = 32'($urandom_range(0, 2000));
        2: d = 32'h0001_0000 | 32'($urandom_range(0, 10));
        default: d = $urandom;
      endcase
      if (wr) m.write(a, d, e, ks);
      else    m.read (a, rd, e, ks);
    end
    // Cleanly drop PSEL if last transfer had keep_sel = 1
    if (PSEL) begin
      PSEL = 1'b0; PWRITE = 1'b0;
      @(posedge PCLK);
    end

    `CHECK("S17_random_mismatches", 0, errors - errors_before)
    `CHECK("REG_OUT_is_0_or_1", 1'b1, REG_OUT == 0 || REG_OUT == 1)
    `TB_DONE
  end

  initial begin #5ms; $fatal(1, "FAIL timeout"); end
endmodule
