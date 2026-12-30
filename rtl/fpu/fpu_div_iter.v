// ============================================================================
// RICK-III 4k Processor Release
// RELEASE   : 0.1 (Pre-release)
// SOURCE    : rtl/fpu/fpu_div_iter.v
// ============================================================================
`timescale 1ns / 1ps

module fpu_div_iter (
    input  wire [53:0] r_in,
    input  wire [53:0] b_in,
    input  wire        x_in,
    output wire [53:0] r_out,
    output wire        q_out
);

wire [54:0] r1   = {r_in, x_in};
wire [54:0] rsub = r1 - {1'b0, b_in};

assign q_out = (r1 >= {1'b0, b_in});

assign r_out = q_out ? rsub[53:0] : r1[53:0];

endmodule
