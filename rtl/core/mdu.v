// ============================================================================
// RICK-III 4k Processor Release
// RELEASE   : 0.1 (Pre-release)
// SOURCE    : rtl/core/mdu.v
// ============================================================================
`timescale 1ns / 1ps

module mdu (
    input  wire                     clk,
    input  wire                     rst_n,

    input  wire [63:0]              pipe_rs1data_rf,
    input  wire [63:0]              pipe_rs2data_rf,
	input  wire [4:0]               pipe_rd_rf,
    input  wire                     pipe_is_mdu_rf,
    input  wire [5:0]               pipe_funct_rf,

    input  wire                     pipe_stall_rf,

    input  wire                     mdu_oper_rdy_rf,

    input  wire [63:0]              alu_pc_rf,

    input  wire                     pipe_flush_ex,
    input  wire                     pipe_br_likely_nullify,

    output wire                     mdu_start_ex,
    output wire                     mdu_read_lohi_ex,

    output wire [63:0]              mdu_lo_ex,
    output wire [63:0]              mdu_hi_ex,
    output wire [4:0]               mdu_rd_ex,
    output wire                     mdu_regwrite_ex,

    output wire                     mdu_stallreq_ex,
    output wire                     mdu_slipreq_rf,
    output wire                     mdu_prod_pending
);

wire is_mult_rf = pipe_is_mdu_rf && (
    pipe_funct_rf == 6'd24 || pipe_funct_rf == 6'd25 ||
    pipe_funct_rf == 6'd28 || pipe_funct_rf == 6'd29);

wire is_div_rf = pipe_is_mdu_rf && (
    pipe_funct_rf == 6'd26 || pipe_funct_rf == 6'd27 ||
    pipe_funct_rf == 6'd30 || pipe_funct_rf == 6'd31);

wire is_mfxx_rf = pipe_is_mdu_rf &&
    (pipe_funct_rf == 6'd18 || pipe_funct_rf == 6'd16);

wire is_mtxx_rf = pipe_is_mdu_rf &&
    (pipe_funct_rf == 6'd19 || pipe_funct_rf == 6'd17);

wire is_32_rf = pipe_is_mdu_rf &&
    (pipe_funct_rf == 6'd24 || pipe_funct_rf == 6'd25 ||
     pipe_funct_rf == 6'd26 || pipe_funct_rf == 6'd27);

wire is_signed_rf = pipe_is_mdu_rf &&
    (pipe_funct_rf == 6'd24 || pipe_funct_rf == 6'd26 ||
     pipe_funct_rf == 6'd28 || pipe_funct_rf == 6'd30);

wire [63:0] rs32_s = {{32{pipe_rs1data_rf[31]}}, pipe_rs1data_rf[31:0]};
wire [63:0] rt32_s = {{32{pipe_rs2data_rf[31]}}, pipe_rs2data_rf[31:0]};
wire [63:0] rs32_u = {32'd0, pipe_rs1data_rf[31:0]};
wire [63:0] rt32_u = {32'd0, pipe_rs2data_rf[31:0]};

wire [63:0] mdu_a_in = is_32_rf ? (is_signed_rf ? rs32_s : rs32_u) : pipe_rs1data_rf;
wire [63:0] mdu_b_in = is_32_rf ? (is_signed_rf ? rt32_s : rt32_u) : pipe_rs2data_rf;

wire mdu_a_neg = is_signed_rf && (is_32_rf ? pipe_rs1data_rf[31] : pipe_rs1data_rf[63]);
wire mdu_b_neg = is_signed_rf && (is_32_rf ? pipe_rs2data_rf[31] : pipe_rs2data_rf[63]);
wire [63:0] mdu_a_mag = mdu_a_neg ? (~mdu_a_in + 64'd1) : mdu_a_in;
wire [63:0] mdu_b_mag = mdu_b_neg ? (~mdu_b_in + 64'd1) : mdu_b_in;

wire mdu_b32_zero = (pipe_rs2data_rf[31:0] == 32'd0);
wire mdu_b64_zero = (pipe_rs2data_rf == 64'd0);

wire [31:0] mdu_a32_mag = mdu_a_neg ? (~pipe_rs1data_rf[31:0] + 32'd1)
                                    : pipe_rs1data_rf[31:0];
wire [31:0] mdu_b32_mag = mdu_b_neg ? (~pipe_rs2data_rf[31:0] + 32'd1)
                                    : pipe_rs2data_rf[31:0];

assign mdu_start_ex     = (pipe_is_mdu_rf && (is_mult_rf || is_div_rf));
assign mdu_read_lohi_ex = is_mfxx_rf;

reg        mdu_busy_q;
reg [6:0]  mdu_cnt_q;
reg        mdu_opcode_q;
reg        mdu_32_q;
reg        mdu_signed_q;
reg        mdu_landed_q;
reg        mdu_wr_q;
reg [63:0] mdu_op_pc_q;
reg [63:0] mdu_a_q;
reg [63:0] mdu_b_q;
reg [127:0] mdu_acc_q;
reg [63:0]  mdu_quot_q;
reg        mdu_a_sgn_q;
reg        mdu_b_sgn_q;

reg [63:0] mdu_lo_reg, mdu_hi_reg;

wire [6:0] mdu_mul_total_it = mdu_32_q ? 7'd4 : 7'd8;
wire [6:0] mdu_div_total_it = 7'd64;
wire [6:0] mdu_total_it = mdu_opcode_q ? mdu_div_total_it : mdu_mul_total_it;

wire [127:0] mdu_pp_0  = 128'd0;
wire [127:0] mdu_pp_1  = {64'd0, mdu_a_q};
wire [127:0] mdu_pp_2  = mdu_pp_1 << 1;
wire [127:0] mdu_pp_3  = mdu_pp_1 + mdu_pp_2;
wire [1:0]  mdu_g0     = mdu_b_q[1:0];
wire [1:0]  mdu_g1     = mdu_b_q[3:2];
wire [1:0]  mdu_g2     = mdu_b_q[5:4];
wire [1:0]  mdu_g3     = mdu_b_q[7:6];
wire [127:0] mdu_pp_g0 = (mdu_g0 == 2'd0) ? mdu_pp_0 :
                         (mdu_g0 == 2'd1) ? mdu_pp_1 :
                         (mdu_g0 == 2'd2) ? mdu_pp_2 : mdu_pp_3;
wire [127:0] mdu_pp_g1 = (mdu_g1 == 2'd0) ? mdu_pp_0 :
                         (mdu_g1 == 2'd1) ? mdu_pp_1 :
                         (mdu_g1 == 2'd2) ? mdu_pp_2 : mdu_pp_3;
wire [127:0] mdu_pp_g2 = (mdu_g2 == 2'd0) ? mdu_pp_0 :
                         (mdu_g2 == 2'd1) ? mdu_pp_1 :
                         (mdu_g2 == 2'd2) ? mdu_pp_2 : mdu_pp_3;
wire [127:0] mdu_pp_g3 = (mdu_g3 == 2'd0) ? mdu_pp_0 :
                         (mdu_g3 == 2'd1) ? mdu_pp_1 :
                         (mdu_g3 == 2'd2) ? mdu_pp_2 : mdu_pp_3;

wire [127:0] mdu_pp_quad =
    (mdu_pp_g0 + (mdu_pp_g1 << 2)) + ((mdu_pp_g2 << 4) + (mdu_pp_g3 << 6));
wire [127:0] mdu_pp_shifted = mdu_pp_quad << (8 * mdu_cnt_q[5:0]);

wire [63:0] mdu_rem_sh  = {mdu_acc_q[62:0], mdu_a_q[63 - mdu_cnt_q]};
wire        mdu_div_geb = mdu_rem_sh >= mdu_b_q;
wire [63:0] mdu_rem_nxt = mdu_div_geb ? (mdu_rem_sh - mdu_b_q) : mdu_rem_sh;
wire [63:0] mdu_qbit_nxt = (64'h1 << (63 - mdu_cnt_q));
wire [63:0] mdu_quot_nxt = mdu_div_geb ? (mdu_quot_q | mdu_qbit_nxt) : mdu_quot_q;

wire [127:0] mdu_prod_sign = (mdu_signed_q && (mdu_a_sgn_q ^ mdu_b_sgn_q))
    ? (~mdu_acc_q + 128'd1) : mdu_acc_q;
wire [63:0] mdu_mult_lo = mdu_32_q
    ? { {32{mdu_prod_sign[31]}}, mdu_prod_sign[31:0] } : mdu_prod_sign[63:0];
wire [63:0] mdu_mult_hi = mdu_32_q
    ? { {32{mdu_prod_sign[63]}}, mdu_prod_sign[63:32] } : mdu_prod_sign[127:64];

wire [63:0] mdu_div_q_abs = mdu_quot_q;
wire [63:0] mdu_div_r_abs = mdu_acc_q[63:0];
wire        mdu_q_neg = mdu_signed_q && (mdu_a_sgn_q ^ mdu_b_sgn_q);
wire        mdu_r_neg = mdu_signed_q && mdu_a_sgn_q;
wire [63:0] mdu_div_lo_raw = mdu_q_neg ? (~mdu_div_q_abs + 64'd1) : mdu_div_q_abs;
wire [63:0] mdu_div_hi_raw = mdu_r_neg ? (~mdu_div_r_abs + 64'd1) : mdu_div_r_abs;

wire [63:0] mdu_div_lo = mdu_32_q
    ? {{32{mdu_div_lo_raw[31]}}, mdu_div_lo_raw[31:0]} : mdu_div_lo_raw;
wire [63:0] mdu_div_hi = mdu_32_q
    ? {{32{mdu_div_hi_raw[31]}}, mdu_div_hi_raw[31:0]} : mdu_div_hi_raw;

wire [63:0] mdu_lo_result = mdu_opcode_q ? mdu_div_lo : mdu_mult_lo;
wire [63:0] mdu_hi_result = mdu_opcode_q ? mdu_div_hi : mdu_mult_hi;

wire mdu_has_op    = is_mult_rf || is_div_rf;
wire mdu_want_mult = mdu_oper_rdy_rf && is_mult_rf;
wire mdu_want_div  = mdu_oper_rdy_rf && is_div_rf;
wire mdu_want_op   = mdu_want_mult || mdu_want_div;

wire mdu_mult_done = mdu_busy_q && !mdu_opcode_q && (mdu_cnt_q == mdu_mul_total_it);
wire mdu_div_write = mdu_busy_q &&  mdu_opcode_q && !mdu_wr_q && (mdu_cnt_q == mdu_div_total_it);
wire mdu_div_rele  = mdu_busy_q &&  mdu_opcode_q &&  mdu_wr_q;

wire mdu_free_next = !mdu_busy_q || mdu_mult_done;

wire mdu_rf_killed = pipe_flush_ex || pipe_br_likely_nullify;
wire mdu_rf_issue  = !pipe_stall_rf && !mdu_rf_killed;
wire mdu_capture = mdu_want_op && mdu_free_next &&
                   (alu_pc_rf != mdu_op_pc_q) && mdu_rf_issue;

assign mdu_prod_pending = mdu_busy_q && !mdu_opcode_q;

assign mdu_slipreq_rf =
    (mdu_has_op && !mdu_free_next) ||
    ((mdu_prod_pending || mdu_landed_q) && (is_mfxx_rf || is_mtxx_rf));

assign mdu_stallreq_ex = mdu_busy_q && mdu_opcode_q;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        mdu_busy_q   <= 1'b0;
        mdu_cnt_q    <= 7'd0;
        mdu_opcode_q <= 1'b0;
        mdu_32_q     <= 1'b0;
        mdu_signed_q <= 1'b0;
        mdu_landed_q <= 1'b0;
        mdu_wr_q     <= 1'b0;
        mdu_a_q      <= 64'd0;
        mdu_b_q      <= 64'd0;
        mdu_acc_q    <= 128'd0;
        mdu_quot_q   <= 64'd0;
        mdu_a_sgn_q  <= 1'b0;
        mdu_b_sgn_q  <= 1'b0;
        mdu_lo_reg   <= 64'd0;
        mdu_hi_reg   <= 64'd0;
        mdu_op_pc_q  <= 64'd0;
    end else if (mdu_capture) begin

        if (mdu_mult_done) begin
            mdu_lo_reg <= mdu_lo_result;
            mdu_hi_reg <= mdu_hi_result;
        end

        mdu_busy_q   <= 1'b1;
        mdu_cnt_q    <= 7'd0;
        mdu_opcode_q <= is_div_rf;
        mdu_32_q     <= is_32_rf;
        mdu_signed_q <= is_signed_rf;
        mdu_landed_q <= 1'b0;
        mdu_wr_q     <= 1'b0;
        mdu_acc_q    <= 128'd0;
        mdu_quot_q   <= 64'd0;
        mdu_a_sgn_q  <= mdu_a_neg;
        mdu_b_sgn_q  <= mdu_b_neg;
        mdu_a_q      <= is_32_rf ? {32'd0, mdu_a32_mag} : mdu_a_mag;
        mdu_b_q      <= (is_div_rf && (is_32_rf ? mdu_b32_zero : mdu_b64_zero))
                        ? 64'd1
                        : (is_32_rf ? {32'd0, mdu_b32_mag} : mdu_b_mag);
        mdu_op_pc_q  <= alu_pc_rf;
    end else if (mdu_op_pc_q != 64'd0 && (alu_pc_rf != mdu_op_pc_q)) begin

        mdu_op_pc_q <= 64'd0;
    end else if (mdu_mult_done) begin

        mdu_lo_reg   <= mdu_lo_result;
        mdu_hi_reg   <= mdu_hi_result;
        mdu_busy_q   <= 1'b0;
        mdu_landed_q <= 1'b1;
    end else if (mdu_div_write) begin

        mdu_lo_reg   <= mdu_lo_result;
        mdu_hi_reg   <= mdu_hi_result;
        mdu_landed_q <= 1'b1;
        mdu_wr_q     <= 1'b1;
    end else if (mdu_div_rele) begin

        mdu_busy_q   <= 1'b0;
        mdu_landed_q <= 1'b0;
        mdu_wr_q     <= 1'b0;
    end else if (mdu_busy_q) begin

        mdu_landed_q <= 1'b0;
        mdu_cnt_q <= mdu_cnt_q + 7'd1;
        if (mdu_opcode_q) begin
            mdu_acc_q  <= {64'd0, mdu_rem_nxt};
            mdu_quot_q <= mdu_quot_nxt;
        end else begin
            mdu_acc_q  <= mdu_acc_q + mdu_pp_shifted;
            mdu_b_q    <= {8'b00000000, mdu_b_q[63:8]};
        end
    end else begin

        mdu_busy_q   <= 1'b0;
        mdu_landed_q <= 1'b0;
        if (mdu_rf_issue) begin
            if (pipe_is_mdu_rf && pipe_funct_rf == 6'd19) mdu_lo_reg <= pipe_rs1data_rf;
            if (pipe_is_mdu_rf && pipe_funct_rf == 6'd17) mdu_hi_reg <= pipe_rs1data_rf;
        end
    end
end

assign mdu_lo_ex =
    pipe_is_mdu_rf ?
        ((pipe_funct_rf == 6'd18) ? mdu_lo_reg :
         (pipe_funct_rf == 6'd16) ? mdu_hi_reg :
         64'd0) :
    64'd0;

assign mdu_hi_ex = 64'd0;

assign mdu_rd_ex =
    pipe_is_mdu_rf && (pipe_funct_rf == 6'd18 || pipe_funct_rf == 6'd16) ? pipe_rd_rf : 5'd0;

assign mdu_regwrite_ex =
    pipe_is_mdu_rf && (pipe_funct_rf == 6'd18 || pipe_funct_rf == 6'd16);

endmodule
