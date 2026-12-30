// ============================================================================
// RICK-III 4k Processor Release
// RELEASE   : 0.1 (Pre-release)
// SOURCE    : rtl/fpu/fpu_round_exact.v
// ============================================================================
`timescale 1ns / 1ps

module fpu_round_exact (
    input  wire        [63:0] mag_in,
    input  wire              stick_in,
    input  wire signed [15:0] e_base,
    input  wire              sgn,
    input  wire        [5:0]  p,
    input  wire        [1:0]  rmc,
    input  wire              p_in_val,
    input  wire        [6:0]  p_in,
    output wire         [53:0] o_m,
    output wire  signed [15:0] o_e,
    output wire              o_inex
);

wire [63:0] kept_inc;
wire signed [15:0] ew;
wire        inex, nz;

fpu_round_st1 u_st1 (.mag_in(mag_in), .stick_in(stick_in), .e_base(e_base),
                     .sgn(sgn), .p(p), .rmc(rmc),
                     .p_in_val(p_in_val), .p_in(p_in),
                     .kept_inc(kept_inc), .ew(ew), .inex(inex), .nz(nz));
fpu_round_st2 u_st2 (.kept_inc(kept_inc), .ew(ew), .inex(inex), .nz(nz),
                     .p(p), .o_m(o_m), .o_e(o_e), .o_inex(o_inex));

endmodule
