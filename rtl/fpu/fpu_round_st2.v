// ============================================================================
// RICK-III 4k Processor Release
// RELEASE   : 0.1 (Pre-release)
// SOURCE    : rtl/fpu/fpu_round_st2.v
// ============================================================================
`timescale 1ns / 1ps

module fpu_round_st2 (
    input  wire        [63:0] kept_inc,
    input  wire signed [15:0] ew,
    input  wire              inex,
    input  wire              nz,
    input  wire        [5:0]  p,
    output reg         [53:0] o_m,
    output reg  signed [15:0] o_e,
    output reg              o_inex
);

wire [6:0]  msb_inc;
wire [6:0]  Pk;
wire [6:0]  p7 = {1'b0, p};
wire signed [15:0] p16 = {10'd0, p};
reg  [63:0] normv;

fpu_msb u_msb_inc (.v(kept_inc), .idx(msb_inc));
assign Pk = msb_inc;

always @(*) begin
    o_m = 54'd0; o_e = 16'sd0; o_inex = 1'b0;
    normv = 64'd0;
    if (!nz) begin
        o_e = 16'sd0;
    end else if (kept_inc == 64'd0) begin
        o_e = ew;
    end else begin
        if (Pk >= p7) begin
            o_m = 54'b1 << (p - 1);
            o_e = ew + {9'd0, Pk};
        end else begin
            normv = kept_inc << (p16 - 16'sd1 - {9'd0, Pk});
            o_m = normv[53:0];
            o_e = ew + {9'd0, Pk};
        end
    end
    o_inex = inex;
end

endmodule
