// ============================================================================
// RICK-III 4k Processor Release
// RELEASE   : 0.1 (Pre-release)
// SOURCE    : rtl/fpu/fpu_fadd.v
// ============================================================================
`timescale 1ns / 1ps

module fpu_fadd (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        fpu_active,

    input  wire        issue_valid,
    input  wire [4:0]  i_op,
    input  wire [1:0]  i_sfmt,
    input  wire [1:0]  i_dfmt,
    input  wire [4:0]  i_ccond,
    input  wire [1:0]  i_rdir,
    input  wire [1:0]  i_rm,
    input  wire        i_fs,
    input  wire        i_u_en,
    input  wire        i_i_en,
    input  wire        i_op_valid,
    input  wire        i_freg_bad,
    input  wire [63:0] i_a,
    input  wire [63:0] i_b,
    output wire        busy0, busy1,
    output wire        fadd_full,
    output wire        slot_load0,
    output wire        slot_load1,
    output wire        commit_valid0,
    output wire        commit_valid1,
    output wire [63:0] commit_res0,
    output wire [63:0] commit_res1,
    output wire [5:0]  commit_cause0,
    output wire [5:0]  commit_cause1,
    output wire        commit_c_we0,
    output wire        commit_c_we1,
    output wire        commit_c0,
    output wire        commit_c1,

    output wire        sch_fadd_idle2l,
    output wire        sch_fadd_cvt_sl_ex0
);

localparam [2:0] CLS_ZERO = 3'd0, CLS_DENORM = 3'd1, CLS_NORM = 3'd2,
               CLS_INF = 3'd3, CLS_SNAN = 3'd4, CLS_QNAN = 3'd5;

localparam [4:0] OP_NONE = 5'd0, OP_ADD = 5'd1, OP_SUB = 5'd2, OP_ABS = 5'd3,
                 OP_NEG = 5'd4, OP_MOV = 5'd5, OP_CMP = 5'd6, OP_CVT = 5'd7,
                 OP_RINT = 5'd8;

reg [8:0] fadd_lat_w;
always @(*) begin
    case (i_op)
        OP_MOV: fadd_lat_w = 9'd1;
        OP_ABS, OP_NEG: fadd_lat_w = 9'd2;
        OP_CMP: fadd_lat_w = 9'd3;
        OP_ADD, OP_SUB, OP_RINT: fadd_lat_w = 9'd4;
        OP_CVT: begin
            if (i_sfmt[1]) begin
                fadd_lat_w = i_dfmt[0] ? (i_sfmt[0] ? 9'd4 : 9'd5)
                                       : (i_sfmt[0] ? 9'd7 : 9'd6);
            end else if (i_dfmt[1]) begin
                fadd_lat_w = 9'd4;
            end else begin

                fadd_lat_w = i_sfmt[0] ? 9'd4 : 9'd2;
            end
        end
        default: fadd_lat_w = 9'd4;
    endcase
end

reg [8:0]  s0_rem, s1_rem;
reg [8:0]  s0_lat, s1_lat;
reg        s0_v, s1_v;
reg [4:0]  s0_op,  s1_op;
reg [1:0]  s0_sfmt, s1_sfmt, s0_dfmt, s1_dfmt, s0_rdir, s1_rdir, s0_rm, s1_rm;
reg [4:0]  s0_ccond, s1_ccond;
reg        s0_fs, s1_fs, s0_u_en, s1_u_en, s0_i_en, s1_i_en;
reg        s0_op_valid, s1_op_valid, s0_freg_bad, s1_freg_bad;
reg [63:0] s0_a, s1_a, s0_b, s1_b;
reg [63:0] lat_res0, lat_res1;
reg [5:0]  lat_cause0, lat_cause1;
reg        lat_c_we0, lat_c_we1, lat_c0, lat_c1;

reg [4:0]  u_op0, u_op1;
reg [1:0]  u_sfmt0, u_sfmt1, u_dfmt0, u_dfmt1, u_rdir0, u_rdir1, u_rm0, u_rm1;
reg [4:0]  u_ccond0, u_ccond1;
reg        u_fs0, u_fs1, u_u_en0, u_u_en1, u_i_en0, u_i_en1;
reg        u_op_valid0, u_op_valid1, u_freg_bad0, u_freg_bad1;
reg [63:0] u_a0, u_a1, u_b0, u_b1;
reg [2:0]  u_clsa0, u_clsa1, u_clsb0, u_clsb1;
reg        u_sa0, u_sa1, u_sb0, u_sb1;
reg signed [15:0] u_ea0, u_ea1, u_eb0, u_eb1;
reg [53:0] u_ma0, u_ma1, u_mb0, u_mb1;

reg [63:0] sn_mag0, sn_mag1;
reg        sn_stick0, sn_stick1;
reg signed [15:0] sn_ebase0, sn_ebase1;
reg        sn_sgn0, sn_sgn1;
reg [5:0]  sn_p0, sn_p1;
reg        sn_round0, sn_round1;
reg        sn_zero0, sn_zero1;
reg        sn_zero_sign0, sn_zero_sign1;
reg [5:0]  sn_cause0, sn_cause1;
reg signed [65:0] sn_intpart0, sn_intpart1;

reg [53:0] rr_m0, rr_m1;
reg signed [15:0] rr_e0, rr_e1;
reg        rr_inex0, rr_inex1;
reg        rr_sgn0, rr_sgn1;
reg [5:0]  rr_p0, rr_p1;

reg [2:0]  ph0, ph1;

wire [1:0] cph  = (ph0 == 3'd1) ? 2'b01 : (ph1 == 3'd1) ? 2'b10 : 2'b00;
wire       sa_sel = (ph0 == 3'd2) ? 1'b0 : ((ph1 == 3'd2) ? 1'b1 : 1'b0);
wire       rs_sel = (ph0 == 3'd3) ? 1'b0 : ((ph1 == 3'd3) ? 1'b1 : 1'b0);

wire [4:0]  e_op   = sa_sel ? u_op1    : u_op0;
wire [1:0]  e_sfmt = sa_sel ? u_sfmt1  : u_sfmt0;
wire [1:0]  e_dfmt = sa_sel ? u_dfmt1  : u_dfmt0;
wire [4:0]  e_ccond= sa_sel ? u_ccond1 : u_ccond0;
wire [1:0]  e_rdir = sa_sel ? u_rdir1  : u_rdir0;
wire [1:0]  e_rm   = sa_sel ? u_rm1    : u_rm0;
wire        e_fs   = sa_sel ? u_fs1    : u_fs0;
wire        e_u_en = sa_sel ? u_u_en1  : u_u_en0;
wire        e_i_en = sa_sel ? u_i_en1  : u_i_en0;
wire        e_op_valid = sa_sel ? u_op_valid1 : u_op_valid0;
wire        e_freg_bad = sa_sel ? u_freg_bad1 : u_freg_bad0;
wire [63:0] e_a    = sa_sel ? u_a1     : u_a0;
wire [63:0] e_b    = sa_sel ? u_b1     : u_b0;
wire [2:0]  e_clsa = sa_sel ? u_clsa1  : u_clsa0;
wire [2:0]  e_clsb = sa_sel ? u_clsb1  : u_clsb0;
wire        e_sa   = sa_sel ? u_sa1    : u_sa0;
wire        e_sb   = sa_sel ? u_sb1    : u_sb0;
wire signed [15:0] e_ea = sa_sel ? u_ea1 : u_ea0;
wire signed [15:0] e_eb = sa_sel ? u_eb1 : u_eb0;
wire [53:0] e_ma   = sa_sel ? u_ma1    : u_ma0;
wire [53:0] e_mb   = sa_sel ? u_mb1    : u_mb0;
wire [5:0]  e_psrc = e_sfmt[0] ? 6'd53 : 6'd24;
wire [5:0]  e_pdst = e_dfmt[0] ? 6'd53 : 6'd24;

wire [53:0]  rr_m        = rs_sel ? rr_m1        : rr_m0;
wire signed [15:0] rr_e = rs_sel ? rr_e1 : rr_e0;
wire         rr_inex    = rs_sel ? rr_inex1    : rr_inex0;
wire         rr_sgn     = rs_sel ? rr_sgn1     : rr_sgn0;
wire [5:0]   rr_p       = rs_sel ? rr_p1       : rr_p0;
wire [63:0]  sn_mag      = rs_sel ? sn_mag1      : sn_mag0;
wire         sn_stick    = rs_sel ? sn_stick1    : sn_stick0;
wire signed [15:0] sn_ebase = rs_sel ? sn_ebase1 : sn_ebase0;
wire         sn_sgn      = rs_sel ? sn_sgn1      : sn_sgn0;
wire [5:0]   sn_p        = rs_sel ? sn_p1        : sn_p0;
wire         sn_round    = rs_sel ? sn_round1    : sn_round0;
wire         sn_zero     = rs_sel ? sn_zero1     : sn_zero0;
wire         sn_zero_sign= rs_sel ? sn_zero_sign1: sn_zero_sign0;
wire [5:0]   sn_cause    = rs_sel ? sn_cause1    : sn_cause0;
wire signed [65:0] sn_intpart = rs_sel ? sn_intpart1 : sn_intpart0;
wire [4:0]   un_op    = rs_sel ? u_op1     : u_op0;
wire [1:0]   un_sfmt  = rs_sel ? u_sfmt1   : u_sfmt0;
wire [1:0]   un_dfmt  = rs_sel ? u_dfmt1   : u_dfmt0;
wire [4:0]   un_ccond = rs_sel ? u_ccond1  : u_ccond0;
wire [1:0]   un_rdir  = rs_sel ? u_rdir1   : u_rdir0;
wire [1:0]   un_rm    = rs_sel ? u_rm1     : u_rm0;
wire         un_fs    = rs_sel ? u_fs1     : u_fs0;
wire         un_u_en  = rs_sel ? u_u_en1   : u_u_en0;
wire         un_i_en  = rs_sel ? u_i_en1   : u_i_en0;
wire         un_op_valid = rs_sel ? u_op_valid1 : u_op_valid0;
wire         un_freg_bad = rs_sel ? u_freg_bad1 : u_freg_bad0;
wire [63:0]  un_a     = rs_sel ? u_a1      : u_a0;
wire [63:0]  un_b     = rs_sel ? u_b1      : u_b0;
wire [2:0]   un_clsa  = rs_sel ? u_clsa1   : u_clsa0;
wire [2:0]   un_clsb  = rs_sel ? u_clsb1   : u_clsb0;
wire         un_sa    = rs_sel ? u_sa1     : u_sa0;
wire         un_sb    = rs_sel ? u_sb1     : u_sb0;
wire signed [15:0] un_ea = rs_sel ? u_ea1 : u_ea0;
wire signed [15:0] un_eb = rs_sel ? u_eb1 : u_eb0;
wire [53:0] un_ma    = rs_sel ? u_ma1     : u_ma0;
wire [53:0] un_mb    = rs_sel ? u_mb1     : u_mb0;

wire [4:0]  d_op   = cph[0] ? s0_op   : s1_op;
wire [1:0]  d_sfmt = cph[0] ? s0_sfmt : s1_sfmt;
wire [1:0]  d_dfmt = cph[0] ? s0_dfmt : s1_dfmt;
wire [4:0]  d_ccond= cph[0] ? s0_ccond: s1_ccond;
wire [1:0]  d_rdir = cph[0] ? s0_rdir : s1_rdir;
wire [1:0]  d_rm   = cph[0] ? s0_rm   : s1_rm;
wire        d_fs   = cph[0] ? s0_fs   : s1_fs;
wire        d_u_en = cph[0] ? s0_u_en : s1_u_en;
wire        d_i_en = cph[0] ? s0_i_en : s1_i_en;
wire        d_op_valid = cph[0] ? s0_op_valid : s1_op_valid;
wire        d_freg_bad = cph[0] ? s0_freg_bad : s1_freg_bad;
wire [63:0] d_a    = cph[0] ? s0_a    : s1_a;
wire [63:0] d_b    = cph[0] ? s0_b    : s1_b;

wire [5:0] psrc = d_sfmt[0] ? 6'd53 : 6'd24;
wire [5:0] pdst = d_dfmt[0] ? 6'd53 : 6'd24;

wire [2:0]  clsa, clsb;
wire        sa, sb;
wire signed [15:0] ea, eb;
wire [53:0] ma, mb;

fpu_float_unpack u_un_a (.is_d(d_sfmt[0]), .q(d_a), .cls(clsa), .sign(sa),
                         .e(ea), .m(ma));
fpu_float_unpack u_un_b (.is_d(d_sfmt[0]), .q(d_b), .cls(clsb), .sign(sb),
                         .e(eb), .m(mb));

reg  [63:0] n_mag;
reg         n_stick;
reg  signed [15:0] n_ebase;
reg         n_sgn;
reg  [5:0]  n_p;
reg         n_round;
reg         n_zero;
reg         n_zero_sign;
wire [53:0] rd_m;
wire signed [15:0] rd_e;
wire        rd_inex;
wire [63:0] pk_box;
wire [5:0]  pk_cause;

reg [63:0] r1_kept_q;
reg signed [15:0] r1_ew_q;
reg r1_inex_q, r1_nz_q;
wire [63:0] r1_kept_w;
wire signed [15:0] r1_ew_w;
wire r1_inex_w, r1_nz_w;
fpu_round_st1 u_r1 (.mag_in(sn_mag), .stick_in(sn_stick), .e_base(sn_ebase),
                    .sgn(sn_sgn), .p(sn_p), .rmc(un_rm),
                    .p_in_val(1'b0), .p_in(7'd0),
                    .kept_inc(r1_kept_w), .ew(r1_ew_w),
                    .inex(r1_inex_w), .nz(r1_nz_w));
fpu_round_st2 u_r2 (.kept_inc(r1_kept_q), .ew(r1_ew_q),
                    .inex(r1_inex_q), .nz(r1_nz_q), .p(sn_p),
                    .o_m(rd_m), .o_e(rd_e), .o_inex(rd_inex));
fpu_pack_float u_pk (.sgn(rr_sgn), .m_in(rd_m), .e_in(rd_e), .p_in(rr_p),
                     .in_inex(rd_inex), .f_fs(un_fs), .f_u_en(un_u_en),
                     .f_i_en(un_i_en), .f_rm(un_rm),
                     .o_box(pk_box), .o_cause(pk_cause));

reg  [55:0] wa, wb, wsum;
reg         sub_swap;
reg         as_l, bs_l;
reg  signed [15:0] ae_l, be_l;
reg  [53:0] am_l, bm_l;
reg signed [15:0] d;
reg         t_signl;
reg  signed [15:0] t_el;
reg  [53:0] t_ml;
reg  signed [65:0] intpart;
reg  signed [65:0] ip_base;
reg         is_f2i;
reg  signed [65:0] intval;
reg         fg, fst, fup;
reg         too_big;
reg  [5:0]  d_cause;

wire signed [65:0] ip_p1   = ip_base + 66'sd1;
wire over64_p0 = (|ip_base[65:64]) ||
                 (ip_base[63] && ((|ip_base[62:0]) || !e_sa));
wire over64_p1 = (|ip_p1[65:64]) ||
                 (ip_p1[63] && ((|ip_p1[62:0]) || !e_sa));
wire over32_p0 = (|ip_base[65:32]) ||
                 (ip_base[31] && ((|ip_base[30:0]) || !e_sa));
wire over32_p1 = (|ip_p1[65:32]) ||
                 (ip_p1[31] && ((|ip_p1[30:0]) || !e_sa));
wire over_p0 = e_dfmt[0] ? over64_p0 : over32_p0;
wire over_p1 = e_dfmt[0] ? over64_p1 : over32_p1;

always @(*) begin

    n_mag = 64'd0; n_stick = 1'b0; n_ebase = 16'sd0; n_sgn = 1'b0;
    n_p = 6'd53; n_round = 1'b0; n_zero = 1'b0; n_zero_sign = 1'b0;
    d_cause = 6'd0;
    intpart = 66'sd0; ip_base = 66'sd0; is_f2i = 1'b0;
    fg = 1'b0; fst = 1'b0; fup = 1'b0; too_big = 1'b0;
    as_l = 1'b0; bs_l = 1'b0; ae_l = 16'sd0; be_l = 16'sd0;
    am_l = 54'd0; bm_l = 54'd0; d = 16'sd0;
    wsum = 56'sd0;
    sub_swap = 1'b0;

    if (!e_op_valid || e_freg_bad) begin
        d_cause[5] = 1'b1;
    end else begin
        case (e_op)

        OP_ABS, OP_NEG: begin

            if (e_clsa == CLS_SNAN) d_cause[4] = 1'b1;
            else if (e_clsa == CLS_QNAN || e_clsa == CLS_DENORM) d_cause[5] = 1'b1;
        end

        OP_MOV: begin

        end

        OP_CMP: begin

        end

        OP_ADD, OP_SUB: begin
            if (e_clsa == CLS_SNAN || e_clsb == CLS_SNAN) begin
                d_cause[4] = 1'b1;
            end else if (e_clsa == CLS_QNAN || e_clsb == CLS_QNAN ||
                         e_clsa == CLS_DENORM || e_clsb == CLS_DENORM) begin
                d_cause[5] = 1'b1;
            end else if (e_clsa == CLS_INF && e_clsb == CLS_INF) begin

                if (e_sa != (e_sb ^ (e_op == OP_SUB))) d_cause[4] = 1'b1;
            end else if (e_clsa == CLS_ZERO && e_clsb == CLS_ZERO) begin

            end else if (e_clsa != CLS_INF && e_clsb != CLS_INF) begin

                if (e_ea < e_eb) begin
                    ae_l = e_eb; be_l = e_ea;
                    as_l = e_sb; bs_l = e_sa;
                    am_l = e_mb; bm_l = e_ma;
                    sub_swap = (e_op == OP_SUB);
                    d = e_eb - e_ea;
                end else begin
                    ae_l = e_ea; be_l = e_eb;
                    as_l = e_sa; bs_l = e_sb;
                    am_l = e_ma; bm_l = e_mb;
                    d = e_ea - e_eb;
                end
                if (e_op == OP_SUB) bs_l = ~bs_l;
                if (d >= 16'd55) begin
                    wb = 56'd0;
                    n_stick = |bm_l;
                end else if (d > 16'd0) begin
                    wb = {2'b0, bm_l >> d[5:0]};

                    n_stick = |(bm_l << (6'd54 - d[5:0]));
                end else begin
                    wb = {2'b0, bm_l};
                    n_stick = 1'b0;
                end
                wa = {2'b0, am_l};
                if (as_l) wa = -wa;
                if (bs_l) wb = -wb;
                wsum = wa + wb;

                if (wsum[55]) begin
                    n_sgn = sub_swap ? 1'b0 : 1'b1;
                end else begin
                    n_sgn = sub_swap ? 1'b1 : 1'b0;
                end
                n_ebase = ae_l - 16'sd53;
                n_p = e_psrc;
                if (wsum == 56'sd0) begin
                    n_zero = 1'b1;
                    n_zero_sign = (as_l == bs_l) ? as_l : (e_rm == 2'b11);
                end else begin
                    n_round = 1'b1;
                end

                if (wsum[55])
                    n_mag = {9'd0, ~wsum[54:0]} + 64'd1;
                else
                    n_mag = {9'd0, wsum[54:0]};
            end
        end

        OP_CVT: begin
            if (e_sfmt[1]) begin

                if (e_a[e_sfmt[0] ? 63 : 31]) begin
                    n_sgn = 1'b1;
                    n_mag = e_sfmt[0] ? (~e_a + 64'd1) : {32'd0, (~e_a[31:0] + 32'd1)};
                end else begin
                    n_sgn = 1'b0;
                    n_mag = e_sfmt[0] ? e_a : {32'd0, e_a[31:0]};
                end
                n_stick = 1'b0; n_ebase = 16'sd0; n_p = e_pdst;
                if (n_mag == 64'd0) begin

                    n_zero = 1'b1;
                    n_zero_sign = 1'b0;
                end else begin
                    n_round = 1'b1;
                end
            end else if (e_dfmt[1]) begin

                if (e_clsa == CLS_SNAN || e_clsa == CLS_INF) d_cause[4] = 1'b1;
                else if (e_clsa == CLS_QNAN || e_clsa == CLS_DENORM) d_cause[5] = 1'b1;
                else begin
                    is_f2i = 1'b1;
                    too_big = 1'b0;
                    if (e_ea >= 16'sd116) too_big = 1'b1;
                    else if (e_ea >= 16'sd53) ip_base = {12'd0, e_ma} << (e_ea - 16'sd53);
                    else if (e_ea >= 16'sd0) begin

                        fg = e_ma[52 - e_ea];
                        fst = (e_ea >= 52) ? 1'b0 : |(e_ma & ((54'd1 << (52 - e_ea)) - 54'd1));
                        ip_base = {12'd0, e_ma} >> ({1'b0, (16'sd53 - e_ea)});
                    end else begin
                        fg = (e_ea == -16'sd1) ? e_ma[52] : 1'b0;
                        fst = 1'b1;
                    end
                    if (!too_big) begin
                        if (e_rdir == 2'd0) begin
                            case (e_rm)
                                2'b00: fup = fg & (|ip_base[0 +: 1] | fst);
                                2'b01: fup = 1'b0;
                                2'b10: fup = (~e_sa) & (fg | fst);
                                2'b11: fup =  e_sa  & (fg | fst);
                                default: fup = 1'b0;
                            endcase
                        end else
                            fup = 1'b0;
                    end
                end
            end else begin

                if (e_clsa == CLS_SNAN) d_cause[4] = 1'b1;
                else if (e_clsa == CLS_QNAN || e_clsa == CLS_DENORM) d_cause[5] = 1'b1;
                else if (e_clsa != CLS_INF && e_clsa != CLS_ZERO) begin
                    n_mag = {10'd0, e_ma}; n_stick = 1'b0; n_ebase = e_ea - 16'sd53;
                    n_sgn = e_sa; n_p = e_pdst; n_round = 1'b1;
                end
            end
        end

        OP_RINT: begin
            if (e_clsa == CLS_SNAN || e_clsa == CLS_INF) d_cause[4] = 1'b1;
            else if (e_clsa == CLS_QNAN || e_clsa == CLS_DENORM) d_cause[5] = 1'b1;
            else begin
                is_f2i = 1'b1;
                too_big = 1'b0;
                if (e_ea >= 16'sd116) too_big = 1'b1;
                else if (e_ea >= 16'sd53) ip_base = {12'd0, e_ma} << (e_ea - 16'sd53);
                else if (e_ea >= 16'sd0) begin

                    fg = e_ma[52 - e_ea];
                    fst = (e_ea >= 52) ? 1'b0 : |(e_ma & ((54'd1 << (52 - e_ea)) - 54'd1));
                    ip_base = {12'd0, e_ma} >> ({1'b0, (16'sd53 - e_ea)});
                end else begin
                    fg = (e_ea == -16'sd1) ? e_ma[52] : 1'b0;
                    fst = 1'b1;
                end
                if (!too_big) begin

                    case (e_rdir)
                        2'd2: fup = 1'b0;
                        2'd1: fup = (~e_sa) & (fg | fst);
                        2'd0: fup =  e_sa  & (fg | fst);
                        default: fup = fg & (|ip_base[0 +: 1] | fst);
                    endcase
                end
            end
        end

        default: d_cause[5] = 1'b1;
        endcase

        if (is_f2i) begin
            intpart = fup ? ip_p1 : ip_base;
            if (too_big || (fup ? over_p1 : over_p0))
                d_cause[4] = 1'b1;
            else if (fg || fst)
                d_cause[0] = 1'b1;
        end
    end
end

reg  [63:0] dc_res;
reg  [5:0]  dc_cause;
reg         dc_c_we, dc_c;
reg         c_less, c_equal, c_unord;
always @(*) begin
    dc_res   = 64'd0;
    dc_cause = sn_cause;
    dc_c_we  = 1'b0;
    dc_c     = 1'b0;
    c_unord  = 1'b0; c_less = 1'b0; c_equal = 1'b0;
    intval   = 66'sd0;

    if (un_op == OP_CMP) begin
        c_unord = (un_clsa == CLS_SNAN || un_clsa == CLS_QNAN ||
                   un_clsb == CLS_SNAN || un_clsb == CLS_QNAN);

        if ((un_clsa == CLS_ZERO) && (un_clsb == CLS_ZERO)) begin
            c_less  = 1'b0;
            c_equal = 1'b1;
        end else if (un_sa != un_sb) begin
            c_less  = un_sa;
            c_equal = 1'b0;
        end else begin
            c_equal = (un_ea == un_eb) && (un_ma == un_mb);
            c_less  = (un_ea < un_eb) || ((un_ea == un_eb) && (un_ma < un_mb));
            if (un_sa) c_less = ~c_less && ~c_equal;
        end

        if (c_unord) begin
            c_less  = 1'b0;
            c_equal = 1'b0;
        end
        dc_c = (un_ccond[2] && c_less) || (un_ccond[1] && c_equal) ||
               (un_ccond[0] && c_unord);
        dc_c_we = 1'b1;
        if (un_ccond[3] && c_unord) dc_cause[4] = 1'b1;
    end else if (un_op == OP_MOV) begin

        dc_cause = 6'd0;
        dc_res   = (un_sfmt[0] == 1'b0) ? {32'b0, un_a[31:0]} : un_a;
    end else if (un_op == OP_ABS || un_op == OP_NEG) begin

        if (dc_cause == 6'd0) begin
            dc_res = un_a;
            dc_res[un_sfmt[0] ? 63 : 31] = (un_op == OP_NEG) ? ~un_sa : 1'b0;
            if (un_sfmt[0] == 1'b0) dc_res[63:32] = 32'd0;
        end else if (dc_cause[4]) begin

            dc_res = un_sfmt[0] ? 64'h7FF0_0000_0000_0001 : {32'b0, 32'h7F80_0001};
        end
    end else if (sn_round) begin
        dc_res   = pk_box;
        dc_cause = pk_cause;
    end else if (sn_zero) begin
        dc_res[un_sfmt[0] ? 63 : 31] = sn_zero_sign;
    end else if (un_op == OP_ADD || un_op == OP_SUB) begin
        if (un_clsa == CLS_SNAN || un_clsb == CLS_SNAN) begin
            dc_res = un_sfmt[0] ? 64'h7FF8_0000_0000_0000 : {32'b0, 32'h7FC0_0001};
        end else if (un_clsa == CLS_QNAN || un_clsb == CLS_QNAN ||
                     un_clsa == CLS_DENORM || un_clsb == CLS_DENORM) begin

        end else if (un_clsa == CLS_INF && un_clsb == CLS_INF) begin

            if (un_sa != (un_sb ^ (un_op == OP_SUB))) begin
                dc_res = un_sfmt[0] ? 64'h7FF8_0000_0000_0000 : {32'b0, 32'h7FC0_0001};
            end else begin
                dc_res = un_sfmt[0] ? (un_sa ? 64'hFFF0_0000_0000_0000 : 64'h7FF0_0000_0000_0000)
                                   : (un_sa ? {32'b0,32'hFF80_0000} : {32'b0,32'h7F80_0000});
            end
        end else if (un_clsa == CLS_INF || un_clsb == CLS_INF) begin
            dc_res = un_sfmt[0] ? (un_sa ? 64'hFFF0_0000_0000_0000 : 64'h7FF0_0000_0000_0000)
                               : (un_sa ? {32'b0,32'hFF80_0000} : {32'b0,32'h7F80_0000});
            if (un_clsb == CLS_INF)
                dc_res[un_sfmt[0] ? 63 : 31] = un_sb ^ (un_op == OP_SUB);
        end else if (un_clsa == CLS_ZERO && un_clsb == CLS_ZERO) begin
            if ((un_sb ^ (un_op == OP_SUB)) != un_sa)
                dc_res[un_sfmt[0] ? 63 : 31] = (un_rm == 2'b11);
            else
                dc_res[un_sfmt[0] ? 63 : 31] = un_sa;
        end

    end else if (un_op == OP_CVT) begin
        if (un_dfmt[1] && !un_sfmt[1]) begin

            if (dc_cause[4]) begin

                if (un_rdir == 2'd2)
                    dc_res = un_dfmt[0] ? 64'h8000_0000_0000_0000 : 64'hFFFF_FFFF_8000_0000;
                else
                    dc_res = un_dfmt[0] ? 64'h7FFF_FFFF_FFFF_FFFF : 64'h0000_0000_7FFF_FFFF;
            end else if (!dc_cause[4]) begin

                intval = un_sa ? (~sn_intpart + 66'sd1) : sn_intpart;
                dc_res = un_dfmt[0] ? intval[63:0] : {32'b0, intval[31:0]};
            end
        end else if (!un_sfmt[1] && !un_dfmt[1]) begin

            if (un_clsa == CLS_SNAN) begin
                dc_res = un_dfmt[0] ? 64'h7FF8_0000_0000_0000 : {32'b0, 32'h7FC0_0001};
            end else if (un_clsa == CLS_INF || un_clsa == CLS_ZERO) begin
                if (un_dfmt[0]) begin
                    if (un_clsa == CLS_INF)
                        dc_res = un_a[31] ? 64'hFFF0_0000_0000_0000
                                         : 64'h7FF0_0000_0000_0000;
                    else
                        dc_res = un_a[31] ? 64'h8000_0000_0000_0000
                                         : 64'h0000_0000_0000_0000;
                end else begin
                    dc_res = {32'b0, un_a[63:32]};
                end
            end
        end
    end else if (un_op == OP_RINT) begin
        if (dc_cause[4]) begin

            if (un_dfmt[0])
                dc_res = 64'h7FFF_FFFF_FFFF_FFFF;
            else if (un_rdir == 2'd2)
                dc_res = 64'hFFFF_FFFF_8000_0000;
            else
                dc_res = 64'h0000_0000_7FFF_FFFF;
        end else if (!dc_cause[4]) begin
            intval = un_sa ? (~sn_intpart + 66'sd1) : sn_intpart;
            dc_res = un_dfmt[0] ? intval[63:0] : {32'b0, intval[31:0]};
        end
    end
end

wire short0 = s0_v && (s0_lat <= 9'd2) &&
              ((s0_op == OP_ABS) || (s0_op == OP_NEG) ||
               (s0_op == OP_CVT && !s0_sfmt[1] && !s0_dfmt[1] && !s0_sfmt[0]));
wire short1 = s1_v && (s1_lat <= 9'd2) &&
              ((s1_op == OP_ABS) || (s1_op == OP_NEG) ||
               (s1_op == OP_CVT && !s1_sfmt[1] && !s1_dfmt[1] && !s1_sfmt[0]));
wire is_short = short0 || short1;
reg  [63:0] short_res;
reg  [5:0]  short_cause;
always @(*) begin
    short_res = 64'd0; short_cause = 6'd0;
    if (is_short) begin

        if (d_op == OP_ABS || d_op == OP_NEG) begin
            if (clsa == CLS_SNAN) begin
                short_cause[4] = 1'b1;
                short_res = d_sfmt[0] ? 64'h7FF0_0000_0000_0001
                                      : {32'b0, 32'h7F80_0001};
            end else if (clsa == CLS_QNAN || clsa == CLS_DENORM) begin
                short_cause[5] = 1'b1;
            end else begin
                short_res = d_a;
                short_res[d_sfmt[0] ? 63 : 31] = (d_op == OP_NEG) ? ~sa : 1'b0;
                if (d_sfmt[0] == 1'b0) short_res[63:32] = 32'd0;
            end
        end else begin

            if (clsa == CLS_SNAN) begin
                short_cause[4] = 1'b1;
                short_res = 64'h7FF8_0000_0000_0000;
            end else if (clsa == CLS_QNAN || clsa == CLS_DENORM) begin
                short_cause[5] = 1'b1;
            end else if (clsa == CLS_INF) begin
                short_res = sa ? 64'hFFF0_0000_0000_0000
                               : 64'h7FF0_0000_0000_0000;
            end else if (clsa == CLS_ZERO) begin
                short_res = sa ? 64'h8000_0000_0000_0000
                               : 64'h0000_0000_0000_0000;
            end else begin
                short_res[63] = sa;

                short_res[62:52] = (ea[9:0] + 11'd1023);
                short_res[51:0] = {ma[52:30], 29'd0};
            end
        end
    end
end

wire        m_unord = (e_clsa == CLS_SNAN || e_clsa == CLS_QNAN ||
                       e_clsb == CLS_SNAN || e_clsb == CLS_QNAN);

wire        m_equal_t = (e_sa != e_sb) ? 1'b0 :
                        ((e_ea == e_eb) && (e_ma == e_mb));
wire        m_less_t  = (e_sa != e_sb) ? e_sa :
                       (((e_ea < e_eb) || ((e_ea == e_eb) && (e_ma < e_mb))) ^
                        (e_sa ? 1'b1 : 1'b0));
wire        m_equal = m_unord ? 1'b0 :
                     (e_clsa == CLS_ZERO && e_clsb == CLS_ZERO) ? 1'b1 :
                     m_equal_t;
wire        m_less  = m_unord ? 1'b0 :
                     (e_clsa == CLS_ZERO && e_clsb == CLS_ZERO) ? 1'b0 :
                     m_less_t;
wire        m_c     = (e_ccond[2] && m_less) || (e_ccond[1] && m_equal) ||
                      (e_ccond[0] && m_unord);
wire [5:0]  m_cause = (e_ccond[3] && m_unord) ? 6'h10 : 6'd0;

function automatic [2:0] fadd_pace_of(input [4:0] op,
                                      input [1:0] sfmt, input [1:0] dfmt);
    begin
        case (op)
            OP_MOV, OP_ABS, OP_NEG:  fadd_pace_of = 3'd0;
            OP_CMP:                  fadd_pace_of = 3'd1;
            OP_ADD, OP_SUB, OP_RINT: fadd_pace_of = 3'd2;
            OP_CVT: begin
                if (sfmt[1]) begin
                    if (dfmt[0]) fadd_pace_of = sfmt[0] ? 3'd2 : 3'd3;
                    else         fadd_pace_of = sfmt[0] ? 3'd5 : 3'd4;
                end else begin
                    if (dfmt[1])      fadd_pace_of = 3'd2;
                    else if (dfmt[0]) fadd_pace_of = 3'd0;
                    else              fadd_pace_of = 3'd2;
                end
            end
            default:                 fadd_pace_of = 3'd2;
        endcase
    end
endfunction

reg        p_v;
reg [8:0]  p_lat;
reg [4:0]  p_op;
reg [1:0]  p_sfmt, p_dfmt, p_rdir, p_rm;
reg [4:0]  p_ccond;
reg        p_fs, p_u_en, p_i_en, p_op_valid, p_freg_bad;
reg [63:0] p_a, p_b;
reg [2:0]  pace;

wire disp_slot = issue_valid && (pace == 3'd0);
wire migr_slot = p_v && (pace == 3'd0);
wire load_s0 = !s0_v && (disp_slot || migr_slot);
wire load_s1 =  s0_v && (disp_slot || (migr_slot && !s1_v));
assign slot_load0 = load_s0;
assign slot_load1 = load_s1;

wire [4:0]  l_op  = disp_slot ? i_op  : p_op;
wire [1:0]  l_sfmt= disp_slot ? i_sfmt: p_sfmt;
wire [1:0]  l_dfmt= disp_slot ? i_dfmt: p_dfmt;
wire [4:0]  l_ccond=disp_slot ? i_ccond: p_ccond;
wire [1:0]  l_rdir= disp_slot ? i_rdir : p_rdir;
wire [1:0]  l_rm  = disp_slot ? i_rm   : p_rm;
wire        l_fs  = disp_slot ? i_fs   : p_fs;
wire        l_u_en= disp_slot ? i_u_en : p_u_en;
wire        l_i_en= disp_slot ? i_i_en : p_i_en;
wire        l_op_valid = disp_slot ? i_op_valid : p_op_valid;
wire        l_freg_bad = disp_slot ? i_freg_bad : p_freg_bad;
wire [63:0] l_a   = disp_slot ? i_a   : p_a;
wire [63:0] l_b   = disp_slot ? i_b   : p_b;

wire [2:0]  i_clsa, i_clsb, p_clsa, p_clsb;
wire        i_sa, i_sb, p_sa, p_sb;
wire signed [15:0] i_ea, i_eb, p_ea, p_eb;
wire [53:0] i_ma, i_mb, p_ma, p_mb;
wire        ld_sel = disp_slot;
fpu_float_unpack u_un_ia (.is_d(i_sfmt[0]), .q(i_a), .cls(i_clsa), .sign(i_sa),
                          .e(i_ea), .m(i_ma));
fpu_float_unpack u_un_ib (.is_d(i_sfmt[0]), .q(i_b), .cls(i_clsb), .sign(i_sb),
                          .e(i_eb), .m(i_mb));
fpu_float_unpack u_un_pa (.is_d(p_sfmt[0]), .q(p_a), .cls(p_clsa), .sign(p_sa),
                          .e(p_ea), .m(p_ma));
fpu_float_unpack u_un_pb (.is_d(p_sfmt[0]), .q(p_b), .cls(p_clsb), .sign(p_sb),
                          .e(p_eb), .m(p_mb));
wire [2:0]  l_clsa = ld_sel ? i_clsa : p_clsa;
wire [2:0]  l_clsb = ld_sel ? i_clsb : p_clsb;
wire        l_sa   = ld_sel ? i_sa   : p_sa;
wire        l_sb   = ld_sel ? i_sb   : p_sb;
wire signed [15:0] l_ea = ld_sel ? i_ea : p_ea;
wire signed [15:0] l_eb = ld_sel ? i_eb : p_eb;
wire [53:0] l_ma = ld_sel ? i_ma : p_ma;
wire [53:0] l_mb = ld_sel ? i_mb : p_mb;

always @(posedge clk) begin
    if (!rst_n) begin
        s0_v <= 1'b0;       s1_v <= 1'b0;
        s0_rem <= 9'd0;     s1_rem <= 9'd0;
        s0_lat <= 9'd0;     s1_lat <= 9'd0;
        p_v <= 1'b0;        pace <= 3'd0;
        lat_res0 <= 64'd0;  lat_res1 <= 64'd0;
        lat_cause0 <= 6'd0; lat_cause1 <= 6'd0;
        lat_c_we0 <= 1'b0;  lat_c_we1 <= 1'b0;
        lat_c0 <= 1'b0;     lat_c1 <= 1'b0;
        ph0 <= 3'd0;        ph1 <= 3'd0;
        rr_m0 <= 54'd0;     rr_m1 <= 54'd0;
        rr_e0 <= 16'sd0;    rr_e1 <= 16'sd0;
        rr_inex0 <= 1'b0;   rr_inex1 <= 1'b0;
        rr_sgn0 <= 1'b0;    rr_sgn1 <= 1'b0;
        rr_p0 <= 6'd0;      rr_p1 <= 6'd0;
        u_op0 <= 5'd0;      u_op1 <= 5'd0;
        u_a0 <= 64'd0;      u_a1 <= 64'd0;      u_b0 <= 64'd0;  u_b1 <= 64'd0;
        u_clsa0 <= 3'd0;    u_clsa1 <= 3'd0;
        u_clsb0 <= 3'd0;    u_clsb1 <= 3'd0;
        u_sa0 <= 1'b0;      u_sa1 <= 1'b0;
        u_sb0 <= 1'b0;      u_sb1 <= 1'b0;
        u_ea0 <= 16'sd0;    u_ea1 <= 16'sd0;
        u_eb0 <= 16'sd0;    u_eb1 <= 16'sd0;
        u_ma0 <= 54'd0;     u_ma1 <= 54'd0;
        u_mb0 <= 54'd0;     u_mb1 <= 54'd0;
        sn_mag0 <= 64'd0;   sn_mag1 <= 64'd0;
        sn_stick0 <= 1'b0;  sn_stick1 <= 1'b0;
        sn_ebase0 <= 16'sd0; sn_ebase1 <= 16'sd0;
        sn_sgn0 <= 1'b0;    sn_sgn1 <= 1'b0;
        sn_p0 <= 6'd53;     sn_p1 <= 6'd53;
        sn_round0 <= 1'b0;  sn_round1 <= 1'b0;
        sn_zero0 <= 1'b0;   sn_zero1 <= 1'b0;
        sn_zero_sign0 <= 1'b0; sn_zero_sign1 <= 1'b0;
        sn_cause0 <= 6'd0;  sn_cause1 <= 6'd0;
        sn_intpart0 <= 66'sd0; sn_intpart1 <= 66'sd0;
    end else begin

        if (load_s0) begin
            u_op0 <= l_op; u_sfmt0 <= l_sfmt; u_dfmt0 <= l_dfmt;
            u_ccond0 <= l_ccond; u_rdir0 <= l_rdir; u_rm0 <= l_rm;
            u_fs0 <= l_fs; u_u_en0 <= l_u_en; u_i_en0 <= l_i_en;
            u_op_valid0 <= l_op_valid; u_freg_bad0 <= l_freg_bad;
            u_a0 <= l_a; u_b0 <= l_b;
            u_clsa0 <= l_clsa; u_clsb0 <= l_clsb;
            u_sa0 <= l_sa; u_sb0 <= l_sb;
            u_ea0 <= l_ea; u_eb0 <= l_eb; u_ma0 <= l_ma; u_mb0 <= l_mb;
        end
        if (load_s1) begin
            u_op1 <= l_op; u_sfmt1 <= l_sfmt; u_dfmt1 <= l_dfmt;
            u_ccond1 <= l_ccond; u_rdir1 <= l_rdir; u_rm1 <= l_rm;
            u_fs1 <= l_fs; u_u_en1 <= l_u_en; u_i_en1 <= l_i_en;
            u_op_valid1 <= l_op_valid; u_freg_bad1 <= l_freg_bad;
            u_a1 <= l_a; u_b1 <= l_b;
            u_clsa1 <= l_clsa; u_clsb1 <= l_clsb;
            u_sa1 <= l_sa; u_sb1 <= l_sb;
            u_ea1 <= l_ea; u_eb1 <= l_eb; u_ma1 <= l_ma; u_mb1 <= l_mb;
        end

        if (ph0 == 3'd1) begin
            if (short0) begin
                lat_res0 <= short_res; lat_cause0 <= short_cause;
                lat_c_we0 <= 1'b0; lat_c0 <= 1'b0;
            end
        end
        if (ph1 == 3'd1) begin
            if (short1) begin
                lat_res1 <= short_res; lat_cause1 <= short_cause;
                lat_c_we1 <= 1'b0; lat_c1 <= 1'b0;
            end
        end
        if (ph0 == 3'd1) begin
            sn_mag0 <= n_mag; sn_stick0 <= n_stick;
            sn_ebase0 <= n_ebase; sn_sgn0 <= n_sgn;
            sn_p0 <= n_p; sn_round0 <= n_round;
            sn_zero0 <= n_zero; sn_zero_sign0 <= n_zero_sign;
            sn_cause0 <= d_cause; sn_intpart0 <= intpart;
        end
        if (ph1 == 3'd1) begin
            sn_mag1 <= n_mag; sn_stick1 <= n_stick;
            sn_ebase1 <= n_ebase; sn_sgn1 <= n_sgn;
            sn_p1 <= n_p; sn_round1 <= n_round;
            sn_zero1 <= n_zero; sn_zero_sign1 <= n_zero_sign;
            sn_cause1 <= d_cause; sn_intpart1 <= intpart;
        end

        if (ph0 == 3'd2) begin

            r1_kept_q <= r1_kept_w; r1_ew_q <= r1_ew_w;
            r1_inex_q <= r1_inex_w; r1_nz_q <= r1_nz_w;
            rr_m0 <= rd_m; rr_e0 <= rd_e; rr_inex0 <= rd_inex;
            rr_sgn0 <= n_sgn; rr_p0 <= n_p;
            if (s0_op == OP_CMP) begin
                lat_res0 <= 64'd0; lat_cause0 <= m_cause;
                lat_c_we0 <= 1'b1; lat_c0 <= m_c;
            end
        end
        if (ph1 == 3'd2) begin
            r1_kept_q <= r1_kept_w; r1_ew_q <= r1_ew_w;
            r1_inex_q <= r1_inex_w; r1_nz_q <= r1_nz_w;
            rr_m1 <= rd_m; rr_e1 <= rd_e; rr_inex1 <= rd_inex;
            rr_sgn1 <= n_sgn; rr_p1 <= n_p;
            if (s1_op == OP_CMP) begin
                lat_res1 <= 64'd0; lat_cause1 <= m_cause;
                lat_c_we1 <= 1'b1; lat_c1 <= m_c;
            end
        end

        if (ph0 == 3'd3) begin
            lat_res0   <= dc_res;
            lat_cause0 <= dc_cause;
            lat_c_we0  <= dc_c_we;
            lat_c0     <= dc_c;
        end
        if (ph1 == 3'd3) begin
            lat_res1   <= dc_res;
            lat_cause1 <= dc_cause;
            lat_c_we1  <= dc_c_we;
            lat_c1     <= dc_c;
        end

        if (load_s0) ph0 <= 3'd1;
        else if (!s0_v && ph0 != 3'd0) ph0 <= 3'd0;
        else if (ph0 != 3'd0) ph0 <= ph0 + 3'd1;
        if (load_s1) ph1 <= 3'd1;
        else if (!s1_v && ph1 != 3'd0) ph1 <= 3'd0;
        else if (ph1 != 3'd0) ph1 <= ph1 + 3'd1;

        if (p_v && pace == 3'd0) begin
            p_v <= 1'b0;
            pace <= fadd_pace_of(p_op, p_sfmt, p_dfmt);
            if (!s0_v) begin
                s0_v <= 1'b1; s0_rem <= p_lat; s0_lat <= p_lat;
                s0_op <= p_op; s0_sfmt <= p_sfmt; s0_dfmt <= p_dfmt;
                s0_ccond <= p_ccond; s0_rdir <= p_rdir; s0_rm <= p_rm;
                s0_fs <= p_fs; s0_u_en <= p_u_en; s0_i_en <= p_i_en;
                s0_op_valid <= p_op_valid; s0_freg_bad <= p_freg_bad;
                s0_a <= p_a; s0_b <= p_b;
                lat_cause0 <= 6'd0; lat_c_we0 <= 1'b0; lat_c0 <= 1'b0;
                if (p_op == OP_MOV)
                    lat_res0 <= (p_sfmt[0] == 1'b0) ? {32'b0, p_a[31:0]} : p_a;
            end else begin

                s1_v <= 1'b1; s1_rem <= p_lat; s1_lat <= p_lat;
                s1_op <= p_op; s1_sfmt <= p_sfmt; s1_dfmt <= p_dfmt;
                s1_ccond <= p_ccond; s1_rdir <= p_rdir; s1_rm <= p_rm;
                s1_fs <= p_fs; s1_u_en <= p_u_en; s1_i_en <= p_i_en;
                s1_op_valid <= p_op_valid; s1_freg_bad <= p_freg_bad;
                s1_a <= p_a; s1_b <= p_b;
                lat_cause1 <= 6'd0; lat_c_we1 <= 1'b0; lat_c1 <= 1'b0;
                if (p_op == OP_MOV)
                    lat_res1 <= (p_sfmt[0] == 1'b0) ? {32'b0, p_a[31:0]} : p_a;
            end
        end

        if (issue_valid) begin
            if (pace == 3'd0) begin
                pace <= fadd_pace_of(i_op, i_sfmt, i_dfmt);

                if (!s0_v) begin
                    s0_v <= 1'b1; s0_rem <= fadd_lat_w; s0_lat <= fadd_lat_w;
                    s0_op <= i_op; s0_sfmt <= i_sfmt; s0_dfmt <= i_dfmt;
                    s0_ccond <= i_ccond; s0_rdir <= i_rdir; s0_rm <= i_rm;
                    s0_fs <= i_fs; s0_u_en <= i_u_en; s0_i_en <= i_i_en;
                    s0_op_valid <= i_op_valid; s0_freg_bad <= i_freg_bad;
                    s0_a <= i_a; s0_b <= i_b;

                    lat_cause0 <= 6'd0; lat_c_we0 <= 1'b0; lat_c0 <= 1'b0;
                    if (i_op == OP_MOV)
                        lat_res0 <= (i_sfmt[0] == 1'b0) ? {32'b0, i_a[31:0]} : i_a;
                end else begin

                    s1_v <= 1'b1; s1_rem <= fadd_lat_w; s1_lat <= fadd_lat_w;
                    s1_op <= i_op; s1_sfmt <= i_sfmt; s1_dfmt <= i_dfmt;
                    s1_ccond <= i_ccond; s1_rdir <= i_rdir; s1_rm <= i_rm;
                    s1_fs <= i_fs; s1_u_en <= i_u_en; s1_i_en <= i_i_en;
                    s1_op_valid <= i_op_valid; s1_freg_bad <= i_freg_bad;
                    s1_a <= i_a; s1_b <= i_b;
                    lat_cause1 <= 6'd0; lat_c_we1 <= 1'b0; lat_c1 <= 1'b0;
                    if (i_op == OP_MOV)
                        lat_res1 <= (i_sfmt[0] == 1'b0) ? {32'b0, i_a[31:0]} : i_a;
                end
            end else begin
                p_v <= 1'b1; p_lat <= fadd_lat_w;
                p_op <= i_op; p_sfmt <= i_sfmt; p_dfmt <= i_dfmt;
                p_ccond <= i_ccond; p_rdir <= i_rdir; p_rm <= i_rm;
                p_fs <= i_fs; p_u_en <= i_u_en; p_i_en <= i_i_en;
                p_op_valid <= i_op_valid; p_freg_bad <= i_freg_bad;
                p_a <= i_a; p_b <= i_b;
            end
        end

        if (!(load_s0 || load_s1)) begin
            if (pace != 3'd0)
                pace <= pace - 3'd1;
        end

        if (s0_v && !load_s0) s0_rem <= s0_rem - 9'd1;
        if (s1_v && !load_s1) s1_rem <= s1_rem - 9'd1;

        if (s0_v && s0_rem == 9'd1) s0_v <= 1'b0;
        if (s1_v && s1_rem == 9'd1) s1_v <= 1'b0;
    end
end

assign busy0         = s0_v;
assign busy1         = s1_v;

assign fadd_full     = p_v || (s0_v && s1_v);
assign commit_valid0 = s0_v && (s0_rem == 9'd1);
assign commit_valid1 = s1_v && (s1_rem == 9'd1);
assign commit_res0   = lat_res0;
assign commit_res1   = lat_res1;
assign commit_cause0 = lat_cause0;
assign commit_cause1 = lat_cause1;
assign commit_c_we0  = lat_c_we0;
assign commit_c_we1  = lat_c_we1;
assign commit_c0     = lat_c0;
assign commit_c1     = lat_c1;

assign sch_fadd_idle2l = (!s0_v || s0_rem <= 9'd2) && (!s1_v || s1_rem <= 9'd2);

assign sch_fadd_cvt_sl_ex0 =
    (s0_v && s0_op == OP_CVT && !s0_sfmt[0] && s0_dfmt[1] && s0_rem == s0_lat) ||
    (s1_v && s1_op == OP_CVT && !s1_sfmt[0] && s1_dfmt[1] && s1_rem == s1_lat);

endmodule
