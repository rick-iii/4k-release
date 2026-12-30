// ============================================================================
// RICK-III 4k Processor Release
// RELEASE   : 0.1 (Pre-release)
// SOURCE    : rtl/fpu/fpu_sqrt_iter.v
// ============================================================================
`timescale 1ns / 1ps

module fpu_sqrt_iter (
    input  wire [80:0] q_in,
    input  wire [82:0] r_in,
    input  wire [1:0]  sli,
    output wire [80:0] q_out,
    output wire [82:0] r_out
);

wire [82:0] rem1 = (r_in << 2) | {81'd0, sli};
wire [82:0] tryq = (q_in << 2) | 83'd1;

assign q_out = (rem1 >= tryq) ? ((q_in << 1) | 81'd1) : (q_in << 1);
assign r_out = (rem1 >= tryq) ? (rem1 - tryq) : rem1;

endmodule
