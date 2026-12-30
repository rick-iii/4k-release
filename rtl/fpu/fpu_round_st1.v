// ============================================================================
// RICK-III 4k Processor Release
// RELEASE   : 0.1 (Pre-release)
// SOURCE    : rtl/fpu/fpu_round_st1.v
// ============================================================================
`timescale 1ns / 1ps

module fpu_round_st1 (
    input  wire        [63:0] mag_in,
    input  wire              stick_in,
    input  wire signed [15:0] e_base,
    input  wire              sgn,
    input  wire        [5:0]  p,
    input  wire        [1:0]  rmc,
    input  wire              p_in_val,
    input  wire        [6:0]  p_in,
    output reg         [63:0] kept_inc,
    output wire signed [15:0] ew,
    output reg              inex,
    output reg              nz
);

wire [6:0]  msb_mag;
wire signed [15:0] p16 = {10'd0, p};
wire [6:0] p7 = {1'b0, p};

fpu_msb u_msb_mag (.v(mag_in), .idx(msb_mag));
wire [6:0] P = p_in_val ? p_in : msb_mag;
wire signed [15:0] P16 = {9'd0, P};

wire signed [15:0] ew_shift = (P >= p7) ? (P16 - (p16 - 16'sd1)) : 16'sd0;
assign ew = e_base + ew_shift;

wire        is_p53 = (p == 6'd53);
wire [5:0]  lshift = ~P[5:0];
wire [63:0] aligned = mag_in << lshift;
wire [63:0] kept_al  = is_p53 ? {11'd0, aligned[63:11]}
                              : {40'd0, aligned[63:40]};
wire        guard_al = is_p53 ? aligned[10] : aligned[39];
wire        sticky_al= is_p53 ? (|aligned[9:0]) : (|aligned[38:0]);

reg        guard, sticky, round_up;
reg [63:0] kept;
reg [53:0] kept54;

always @(*) begin

    kept = 64'd0; guard = 1'b0; sticky = 1'b0; round_up = 1'b0;
    kept54 = 54'd0;
    kept_inc = 64'd0; inex = 1'b0; nz = 1'b0;
    if (mag_in != 64'd0 || stick_in) begin
        nz = 1'b1;
        if (P >= p7) begin
            kept   = kept_al;
            guard  = guard_al;
            sticky = sticky_al;
        end else begin
            kept   = mag_in;
            guard  = 1'b0;
            sticky = 1'b0;
        end
        sticky = sticky | stick_in;
        inex = guard | sticky;
        case (rmc)
            2'b00: round_up = guard & (kept[0] | sticky);
            2'b01: round_up = 1'b0;
            2'b10: round_up = (~sgn) & inex;
            2'b11: round_up =  sgn  & inex;
            default: round_up = 1'b0;
        endcase

        kept54 = {1'b0, kept[52:0]} + {53'd0, round_up};
        kept_inc = {10'd0, kept54};
    end
end

endmodule
