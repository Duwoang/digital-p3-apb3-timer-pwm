// apb_master: APB3 master bus functional model (testbench only). Reads only bus pins, never DUT internals.
// Drives at negedge clk, samples at posedge clk: no race with the DUT.
`timescale 1ns/1ps
module apb_master (
  input  logic        clk,
  output logic        psel, penable, pwrite,
  output logic [7:0]  paddr,
  output logic [31:0] pwdata,
  input  logic [31:0] prdata,
  input  logic        pready, pslverr
);
  initial begin psel = 1'b0; penable = 1'b0; pwrite = 1'b0; paddr = '0; pwdata = '0; end

  // Call both tasks just after a negedge; they return just after a negedge.
  // keep_sel = 1 leaves PSEL HIGH so that the next call is a back-to-back transfer (no IDLE cycle).
  task automatic write(input logic [7:0] addr, input logic [31:0] data, output logic err, input logic keep_sel = 1'b0);
    // SETUP phase (1 cycle)
    psel    = 1'b1;
    penable = 1'b0;
    pwrite  = 1'b1;
    paddr   = addr;
    pwdata  = data;
    @(posedge clk);
    // ACCESS phase
    @(negedge clk);
    penable = 1'b1;
    do @(posedge clk); while (!pready);
    err = pslverr;
    @(negedge clk);
    penable = 1'b0;
    if (!keep_sel) begin
      psel   = 1'b0;
      pwrite = 1'b0;
    end
  endtask

  task automatic read(input logic [7:0] addr, output logic [31:0] data, output logic err, input logic keep_sel = 1'b0);
    // SETUP phase (1 cycle)
    psel    = 1'b1;
    penable = 1'b0;
    pwrite  = 1'b0;
    paddr   = addr;
    pwdata  = 32'd0;
    @(posedge clk);
    // ACCESS phase
    @(negedge clk);
    penable = 1'b1;
    do @(posedge clk); while (!pready);
    data = prdata;
    err  = pslverr;
    @(negedge clk);
    penable = 1'b0;
    if (!keep_sel) begin
      psel = 1'b0;
    end
  endtask
endmodule
