// ============================================================================
// RICK-III 4k Processor Release
// RELEASE   : 0.1 (Pre-release)
// SOURCE    : rtl/fpu/fpu_pack_float.v
// ============================================================================
`timescale 1ns / 1ps

module fpu_pack_float (
    input  wire        sgn,
    input  wire [53:0] m_in,
    input  wire signed [15:0] e_in,
    input  wire [5:0]  p_in,
    input  wire        in_inex,
    input  wire        f_fs,
    input  wire        f_u_en,
    input  wire        f_i_en,
    input  wire [1:0]  f_rm,
    output reg  [63:0] o_box,
    output reg  [5:0]  o_cause
);

reg signed [16:0] bexp;
reg signed [16:0] emax;
reg  [63:0] infs, maxn, minn, sign_bit;

always @(*) begin
    infs = 64'h7FF0_0000_0000_0000; maxn = 64'h7FEF_FFFF_FFFF_FFFF;
    minn = 64'h0010_0000_0000_0000; sign_bit = 64'h8000_0000_0000_0000;
    bexp = e_in + (p_in == 6'd24 ? 17'sd127 : 17'sd1023);
    emax = (p_in == 6'd24) ? 17'sd254 : 17'sd2046;
    if (p_in == 6'd24) begin
        infs = 64'h0000_0000_7F80_0000; maxn = 64'h0000_0000_7F7F_FFFF;
        minn = 64'h0000_0000_0080_0000; sign_bit = 64'h0000_0000_8000_0000;
    end
    if (bexp > emax) begin

        case (f_rm)
            2'b00: o_box = infs | (sgn ? sign_bit : 64'd0);
            2'b01: o_box = maxn | (sgn ? sign_bit : 64'd0);
            2'b10: o_box = sgn ? (maxn | sign_bit) : infs;
            2'b11: o_box = sgn ? (infs | sign_bit)  : maxn;
            default: o_box = infs;
        endcase
        if (p_in == 6'd24) o_box = {32'b0, o_box[31:0]};

        o_cause = 6'b000101;
    end else if (bexp < 17'sd1) begin

        if (!f_fs || f_u_en || f_i_en) begin
            o_cause = 6'b100000;
            o_box   = 64'd0;
        end else begin
            o_cause = 6'b000011;
            case (f_rm)
                2'b00, 2'b01: o_box = sgn ? sign_bit          : 64'd0;
                2'b10:        o_box = sgn ? sign_bit          : minn;
                2'b11:        o_box = sgn ? (minn | sign_bit) : 64'd0;
                default:      o_box = 64'd0;
            endcase
            if (p_in == 6'd24) o_box = {32'b0, o_box[31:0]};
        end
    end else begin
        if (p_in == 6'd24)
            o_box = {32'b0, sgn, bexp[7:0], m_in[22:0]};
        else
            o_box = {sgn, bexp[10:0], m_in[51:0]};
        o_cause = in_inex ? 6'b000001 : 6'd0;
    end
end

endmodule
