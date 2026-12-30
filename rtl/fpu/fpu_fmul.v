// ============================================================================
// RICK-III 4k Processor Release
// RELEASE   : 0.1 (Pre-release)
// SOURCE    : rtl/fpu/fpu_fmul.v
// ============================================================================
`timescale 1ns / 1ps

module fpu_fmul (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        fpu_active,
    input  wire        issue_valid,
    input  wire [1:0]  i_sfmt,
    input  wire [1:0]  i_rm,
    input  wire        i_fs,
    input  wire        i_u_en, i_i_en,
    input  wire        i_op_valid,
    input  wire        i_freg_bad,
    input  wire [63:0] i_a,
    input  wire [63:0] i_b,
    output wire        busy0, busy1,
    output wire        fmul_full,
    output wire        slot_load0, slot_load1,
    output wire        commit_valid0, commit_valid1,
    output wire [63:0] commit_res0, commit_res1,
    output wire [5:0]  commit_cause0, commit_cause1,
    output wire        commit_c_we,
    output wire        commit_c,
    output reg  [5:0]  trap_calc,

    output wire        sch_fmul_idle2l,
    output wire        sch_fmul_newest_v,
    output wire [8:0]  sch_fmul_newest_rem,
    output wire        sch_fmul_newest_d
);

localparam [2:0] CLS_ZERO = 3'd0, CLS_DENORM = 3'd1, CLS_NORM = 3'd2,
               CLS_INF = 3'd3, CLS_SNAN = 3'd4, CLS_QNAN = 3'd5;

wire [2:0]  clsa, clsb;
wire        sa, sb;
wire signed [15:0] ea, eb;
wire [53:0] ma, mb;

fpu_float_unpack u_un_a (.is_d(i_sfmt[0]), .q(i_a), .cls(clsa), .sign(sa),
                         .e(ea), .m(ma));
fpu_float_unpack u_un_b (.is_d(i_sfmt[0]), .q(i_b), .cls(clsb), .sign(sb),
                         .e(eb), .m(mb));

wire [107:0] prod = ma * mb;

wire        p_ph   = prod[107];
wire [63:0] p_mag  = p_ph ? prod[107:44] : prod[106:43];

wire        p_allones = i_sfmt[0] ? (&p_mag[63:11]) : (&p_mag[63:40]);
wire        p_guard = i_sfmt[0] ? p_mag[10] : p_mag[39];
wire        p_st_lo = i_sfmt[0] ? (|p_mag[9:0]) : (|p_mag[38:0]);
wire        p_stk   = p_st_lo | |prod[43:0];
wire        p_inex  = p_guard | p_stk;
wire        p_kept0 = i_sfmt[0] ? p_mag[11] : p_mag[40];
wire        p_sgn   = sa ^ sb;
wire        p_ru    = (i_rm == 2'b00) ? (p_guard & (p_kept0 | p_stk)) :
                      (i_rm == 2'b01) ? 1'b0 :
                      (i_rm == 2'b10) ? (~p_sgn & p_inex) :
                                        (p_sgn & p_inex);
wire        p_ovf_pk = p_allones & p_ru;
wire signed [15:0] p_ebase = p_ph ? (ea + eb - 16'sd62) : (ea + eb - 16'sd63);
wire signed [15:0] p_Ew    = p_ebase + (i_sfmt[0] ? 16'sd11 : 16'sd40);
wire signed [16:0] p_Ew17  = {{1{p_Ew[15]}}, p_Ew};
wire signed [16:0] p_bexp = p_Ew17
    + (i_sfmt[0] ? (p_ovf_pk ? 17'sd53 : 17'sd52) : (p_ovf_pk ? 17'sd24 : 17'sd23))
    + (i_sfmt[0] ? 17'sd1023 : 17'sd127);
wire p_ovf = (p_bexp > (i_sfmt[0] ? 17'sd2046 : 17'sd254));
wire p_und = (p_bexp < 17'sd1);

reg [5:0] d_cause;
always @(*) begin
    d_cause = 6'd0;
    if (!i_op_valid || i_freg_bad) begin
        d_cause[5] = 1'b1;
    end else if (clsa == CLS_SNAN || clsb == CLS_SNAN) begin
        d_cause[4] = 1'b1;
    end else if (clsa == CLS_QNAN || clsb == CLS_QNAN ||
                 clsa == CLS_DENORM || clsb == CLS_DENORM) begin
        d_cause[5] = 1'b1;
    end else if (clsa == CLS_INF || clsb == CLS_INF) begin
        if (clsa == CLS_ZERO || clsb == CLS_ZERO) d_cause[4] = 1'b1;

    end
end

always @(*) begin
    trap_calc = d_cause;
    if (clsa == CLS_NORM && clsb == CLS_NORM) begin

        if (p_ovf)      trap_calc = 6'b000101;
        else if (p_und) trap_calc = (!i_fs || i_u_en || i_i_en) ? 6'b100000
                                                                : 6'b000011;
        else            trap_calc = p_inex ? 6'b000001 : 6'd0;
    end
end

reg        m0_v, m1_v;
reg [8:0]  m0_rem, m1_rem;
reg [107:0] m0_prod, m1_prod;
reg [53:0]  m0_ma, m0_mb, m1_ma, m1_mb;

reg [63:0]  m0_ra, m0_rb, m1_ra, m1_rb;
reg signed [15:0] m0_ea, m0_eb, m1_ea, m1_eb;
reg [2:0]  m0_clsa, m0_clsb, m1_clsa, m1_clsb;
reg        m0_sa, m0_sb, m1_sa, m1_sb;
reg [1:0]  m0_sfmt, m0_rm, m1_sfmt, m1_rm;
reg        m0_fs, m0_uen, m0_ien, m1_fs, m1_uen, m1_ien;
reg        m0_op_valid, m0_freg_bad, m1_op_valid, m1_freg_bad;
reg [1:0]  cph;
reg [1:0]  cph_q;
reg [1:0]  pace;
reg        mx_new;

reg        p_v;
reg [63:0] p_ra, p_rb;
reg [1:0]  p_sfmt, p_rm;
reg        p_fs, p_uen, p_ien, p_op_valid, p_freg_bad;

wire [2:0]  wc0_clsa, wc0_clsb, wc1_clsa, wc1_clsb;
wire        wc0_sa, wc0_sb, wc1_sa, wc1_sb;
wire signed [15:0] wc0_ea, wc0_eb, wc1_ea, wc1_eb;
wire [53:0] wc0_ma, wc0_mb, wc1_ma, wc1_mb;
fpu_float_unpack u_un_m0a (.is_d(m0_sfmt[0]), .q(m0_ra), .cls(wc0_clsa),
                           .sign(wc0_sa), .e(wc0_ea), .m(wc0_ma));
fpu_float_unpack u_un_m0b (.is_d(m0_sfmt[0]), .q(m0_rb), .cls(wc0_clsb),
                           .sign(wc0_sb), .e(wc0_eb), .m(wc0_mb));
fpu_float_unpack u_un_m1a (.is_d(m1_sfmt[0]), .q(m1_ra), .cls(wc1_clsa),
                           .sign(wc1_sa), .e(wc1_ea), .m(wc1_ma));
fpu_float_unpack u_un_m1b (.is_d(m1_sfmt[0]), .q(m1_rb), .cls(wc1_clsb),
                           .sign(wc1_sb), .e(wc1_eb), .m(wc1_mb));

reg [63:0] lat_res0, lat_res1;
reg [5:0]  lat_cause0, lat_cause1;

wire [53:0] rd_m;
wire signed [15:0] rd_e;
wire        rd_inex;
wire [63:0] pk_box;
wire [5:0]  pk_cause;

reg [63:0] dc_res;
reg [5:0]  dc_cause;

wire disp_slot = issue_valid && (pace == 2'd0);
wire migr_slot = p_v && (pace == 2'd0);
wire load_s0 = !m0_v && (disp_slot || migr_slot);
wire load_s1 =  m0_v && (disp_slot || (migr_slot && !m1_v));
assign slot_load0 = load_s0;
assign slot_load1 = load_s1;

reg [63:0]  ld_a, ld_b;
reg [1:0]   ld_sfmt;
reg [53:0]  ld_ma, ld_mb;
reg signed [15:0] ld_ea, ld_eb;
reg [2:0]   ld_clsa, ld_clsb;
reg         ld_sa, ld_sb;
reg [107:0] ld_prod;
wire [53:0]  wc_ma, wc_mb;
wire signed [15:0] wc_ea, wc_eb;
wire [2:0]   wc_clsa, wc_clsb;
wire         wc_sa, wc_sb;
fpu_float_unpack u_un_la (.is_d(ld_sfmt[0]), .q(ld_a), .cls(wc_clsa),
                          .sign(wc_sa), .e(wc_ea), .m(wc_ma));
fpu_float_unpack u_un_lb (.is_d(ld_sfmt[0]), .q(ld_b), .cls(wc_clsb),
                          .sign(wc_sb), .e(wc_eb), .m(wc_mb));
wire [107:0] lprod = ld_ma * ld_mb;
always @(posedge clk) begin
    if (!rst_n) begin
        ld_a <= 64'd0; ld_b <= 64'd0; ld_sfmt <= 2'd0;
        ld_ma <= 54'd0; ld_mb <= 54'd0;
        ld_ea <= 16'sd0; ld_eb <= 16'sd0;
        ld_clsa <= 3'd0; ld_clsb <= 3'd0;
        ld_sa <= 1'b0; ld_sb <= 1'b0;
        ld_prod <= 108'd0;
    end else begin

        if (load_s0 || load_s1 ||
            (issue_valid && (pace != 2'd0))) begin
            ld_a <= i_a; ld_b <= i_b; ld_sfmt <= i_sfmt;
        end

        ld_ma <= wc_ma; ld_mb <= wc_mb;
        ld_ea <= wc_ea; ld_eb <= wc_eb;
        ld_clsa <= wc_clsa; ld_clsb <= wc_clsb;
        ld_sa <= wc_sa; ld_sb <= wc_sb;
        ld_prod <= lprod;
    end
end

wire [1:0] pace_new = disp_slot ?
                      (i_sfmt[0] ? 2'd3 : 2'd2) : (p_sfmt[0] ? 2'd3 : 2'd2);

always @(posedge clk) begin
    if (!rst_n) begin
        m0_v <= 1'b0;       m1_v <= 1'b0;
        m0_rem <= 9'd0;     m1_rem <= 9'd0;
        cph <= 2'b00;        mx_new <= 1'b0;
        cph_q <= 2'b00;
        p_v <= 1'b0;        pace <= 2'd0;
        lat_res0 <= 64'd0;  lat_res1 <= 64'd0;
        lat_cause0 <= 6'd0; lat_cause1 <= 6'd0;
    end else begin

        cph_q <= cph;

        m0_ma <= wc0_ma; m0_mb <= wc0_mb;
        m0_ea <= wc0_ea; m0_eb <= wc0_eb;
        m0_clsa <= wc0_clsa; m0_clsb <= wc0_clsb;
        m0_sa <= wc0_sa; m0_sb <= wc0_sb;
        m1_ma <= wc1_ma; m1_mb <= wc1_mb;
        m1_ea <= wc1_ea; m1_eb <= wc1_eb;
        m1_clsa <= wc1_clsa; m1_clsb <= wc1_clsb;
        m1_sa <= wc1_sa; m1_sb <= wc1_sb;
        if (cph_q[0]) begin
            lat_res0   <= dc_res;
            lat_cause0 <= dc_cause;
        end else if (cph_q[1]) begin
            lat_res1   <= dc_res;
            lat_cause1 <= dc_cause;
        end

        if (load_s0 || load_s1)
            pace <= pace_new;
        else if (pace != 2'd0)
            pace <= pace - 2'd1;

        if (issue_valid) begin
            if (pace == 2'd0) begin

                if (!m0_v) begin
                    cph <= 2'b01;
                    m0_v <= 1'b1; m0_rem <= i_sfmt[0] ? 9'd8 : 9'd7;
                    m0_ra <= i_a; m0_rb <= i_b;
                    m0_sfmt <= i_sfmt; m0_rm <= i_rm;
                    m0_fs <= i_fs; m0_uen <= i_u_en; m0_ien <= i_i_en;
                    m0_op_valid <= i_op_valid; m0_freg_bad <= i_freg_bad;
                end else begin
                    cph <= 2'b10;
                    m1_v <= 1'b1; m1_rem <= i_sfmt[0] ? 9'd8 : 9'd7;
                    m1_ra <= i_a; m1_rb <= i_b;
                    m1_sfmt <= i_sfmt; m1_rm <= i_rm;
                    m1_fs <= i_fs; m1_uen <= i_u_en; m1_ien <= i_i_en;
                    m1_op_valid <= i_op_valid; m1_freg_bad <= i_freg_bad;
                end
            end else begin
                p_v <= 1'b1;
                p_ra <= i_a; p_rb <= i_b;
                p_sfmt <= i_sfmt; p_rm <= i_rm;
                p_fs <= i_fs; p_uen <= i_u_en; p_ien <= i_i_en;
                p_op_valid <= i_op_valid; p_freg_bad <= i_freg_bad;
            end
        end

        if (p_v && pace == 2'd0) begin
            p_v <= 1'b0;
            if (!m0_v) begin
                cph <= 2'b01;
                m0_v <= 1'b1; m0_rem <= p_sfmt[0] ? 9'd8 : 9'd7;
                m0_ra <= p_ra; m0_rb <= p_rb;
                m0_sfmt <= p_sfmt; m0_rm <= p_rm;
                m0_fs <= p_fs; m0_uen <= p_uen; m0_ien <= p_ien;
                m0_op_valid <= p_op_valid; m0_freg_bad <= p_freg_bad;
            end else begin
                cph <= 2'b10;
                m1_v <= 1'b1; m1_rem <= p_sfmt[0] ? 9'd8 : 9'd7;
                m1_ra <= p_ra; m1_rb <= p_rb;
                m1_sfmt <= p_sfmt; m1_rm <= p_rm;
                m1_fs <= p_fs; m1_uen <= p_uen; m1_ien <= p_ien;
                m1_op_valid <= p_op_valid; m1_freg_bad <= p_freg_bad;
            end
        end

        if (m0_v && !load_s0) m0_rem <= m0_rem - 9'd1;
        if (m1_v && !load_s1) m1_rem <= m1_rem - 9'd1;

        if (m0_v && m0_rem == 9'd1) m0_v <= 1'b0;
        if (m1_v && m1_rem == 9'd1) m1_v <= 1'b0;

        if (load_s0)      mx_new <= 1'b0;
        else if (load_s1) mx_new <= 1'b1;
    end
end

wire [107:0] m0_comb = m0_ma * m0_mb;
wire [107:0] m1_comb = m1_ma * m1_mb;
reg  [6:0]  m0_pidx, m1_pidx;

always @(posedge clk) begin
    if (!rst_n) begin
        m0_prod <= 108'd0; m1_prod <= 108'd0;
        m0_pidx <= 7'd0;  m1_pidx <= 7'd0;
    end else begin
        m0_prod <= m0_comb;
        m1_prod <= m1_comb;

        m0_pidx <= msb64(m0_comb[107] ? m0_comb[107:44] : m0_comb[106:43]);
        m1_pidx <= msb64(m1_comb[107] ? m1_comb[107:44] : m1_comb[106:43]);
    end
end
function [6:0] msb64;
    input [63:0] v;
    begin
        msb64 = 7'd0;
        if (v[63]) msb64 = 7'd63; else if (v[62]) msb64 = 7'd62;
        else if (v[61]) msb64 = 7'd61; else if (v[60]) msb64 = 7'd60;
        else if (v[59]) msb64 = 7'd59; else if (v[58]) msb64 = 7'd58;
        else if (v[57]) msb64 = 7'd57; else if (v[56]) msb64 = 7'd56;
        else if (v[55]) msb64 = 7'd55; else if (v[54]) msb64 = 7'd54;
        else if (v[53]) msb64 = 7'd53; else if (v[52]) msb64 = 7'd52;
        else if (v[51]) msb64 = 7'd51; else if (v[50]) msb64 = 7'd50;
        else if (v[49]) msb64 = 7'd49; else if (v[48]) msb64 = 7'd48;
        else if (v[47]) msb64 = 7'd47; else if (v[46]) msb64 = 7'd46;
        else if (v[45]) msb64 = 7'd45; else if (v[44]) msb64 = 7'd44;
        else if (v[43]) msb64 = 7'd43; else if (v[42]) msb64 = 7'd42;
        else if (v[41]) msb64 = 7'd41; else if (v[40]) msb64 = 7'd40;
        else if (v[39]) msb64 = 7'd39; else if (v[38]) msb64 = 7'd38;
        else if (v[37]) msb64 = 7'd37; else if (v[36]) msb64 = 7'd36;
        else if (v[35]) msb64 = 7'd35; else if (v[34]) msb64 = 7'd34;
        else if (v[33]) msb64 = 7'd33; else if (v[32]) msb64 = 7'd32;
        else if (v[31]) msb64 = 7'd31; else if (v[30]) msb64 = 7'd30;
        else if (v[29]) msb64 = 7'd29; else if (v[28]) msb64 = 7'd28;
        else if (v[27]) msb64 = 7'd27; else if (v[26]) msb64 = 7'd26;
        else if (v[25]) msb64 = 7'd25; else if (v[24]) msb64 = 7'd24;
        else if (v[23]) msb64 = 7'd23; else if (v[22]) msb64 = 7'd22;
        else if (v[21]) msb64 = 7'd21; else if (v[20]) msb64 = 7'd20;
        else if (v[19]) msb64 = 7'd19; else if (v[18]) msb64 = 7'd18;
        else if (v[17]) msb64 = 7'd17; else if (v[16]) msb64 = 7'd16;
        else if (v[15]) msb64 = 7'd15; else if (v[14]) msb64 = 7'd14;
        else if (v[13]) msb64 = 7'd13; else if (v[12]) msb64 = 7'd12;
        else if (v[11]) msb64 = 7'd11; else if (v[10]) msb64 = 7'd10;
        else if (v[9]) msb64 = 7'd9;  else if (v[8]) msb64 = 7'd8;
        else if (v[7]) msb64 = 7'd7;  else if (v[6]) msb64 = 7'd6;
        else if (v[5]) msb64 = 7'd5;  else if (v[4]) msb64 = 7'd4;
        else if (v[3]) msb64 = 7'd3;  else if (v[2]) msb64 = 7'd2;
        else if (v[1]) msb64 = 7'd1;  else if (v[0]) msb64 = 7'd0;
    end
endfunction
wire [107:0]  d_prod  = cph[0] ? m0_prod  : m1_prod;
wire signed [15:0] d_ea = cph[0] ? m0_ea : m1_ea;
wire [6:0] d_pidx = cph[0] ? m0_pidx : m1_pidx;
wire signed [15:0] d_eb = cph[0] ? m0_eb : m1_eb;
wire [2:0]  d_clsa = cph[0] ? m0_clsa : m1_clsa;
wire [2:0]  d_clsb = cph[0] ? m0_clsb : m1_clsb;
wire        d_sa   = cph[0] ? m0_sa   : m1_sa;
wire        d_sb   = cph[0] ? m0_sb   : m1_sb;
wire [1:0]  d_sfmt = cph[0] ? m0_sfmt : m1_sfmt;
wire [1:0]  d_rm   = cph[0] ? m0_rm   : m1_rm;
wire        d_fs   = cph[0] ? m0_fs   : m1_fs;
wire        d_uen  = cph[0] ? m0_uen  : m1_uen;
wire        d_ien  = cph[0] ? m0_ien  : m1_ien;
wire        d_op_valid = cph[0] ? m0_op_valid : m1_op_valid;
wire        d_freg_bad = cph[0] ? m0_freg_bad : m1_freg_bad;

wire [5:0]  psrc = cph[0] ? (m0_sfmt[0] ? 6'd53 : 6'd24)
                          : (m1_sfmt[0] ? 6'd53 : 6'd24);

wire        n_round  = (d_clsa == CLS_NORM && d_clsb == CLS_NORM);
wire [63:0] n_mag    = n_round ? (d_prod[107] ? d_prod[107:44]
                                              : d_prod[106:43]) : 64'd0;
wire        n_stick  = |d_prod[43:0];
wire signed [15:0] n_ebase = d_prod[107] ? (d_ea + d_eb - 16'sd62)
                                         : (d_ea + d_eb - 16'sd63);
wire        n_sgn    = d_sa ^ d_sb;

wire [63:0] f_inc;
wire signed [15:0] f_ew;
wire        f_inex, f_nz;
fpu_round_st1 u_r1 (.mag_in(n_mag), .stick_in(n_stick), .e_base(n_ebase),
                    .sgn(n_sgn), .p(psrc), .rmc(d_rm),
                    .p_in_val(1'b1), .p_in(d_pidx),
                    .kept_inc(f_inc), .ew(f_ew), .inex(f_inex), .nz(f_nz));
reg [63:0]  f_inc_q;
reg signed [15:0] f_ew_q;
reg         f_inex_q, f_nz_q, f_sgn_q, f_round_q, f_fs_q, f_uen_q, f_ien_q;
reg [5:0]   f_p_q;
reg [1:0]   f_rm_q;
always @(posedge clk) begin
    if (!rst_n) begin
        f_inc_q <= 64'd0; f_ew_q <= 16'sd0; f_inex_q <= 1'b0; f_nz_q <= 1'b0;
        f_sgn_q <= 1'b0; f_p_q <= 6'd0; f_rm_q <= 2'd0;
        f_fs_q <= 1'b0; f_uen_q <= 1'b0; f_ien_q <= 1'b0; f_round_q <= 1'b0;
    end else begin
        f_inc_q <= f_inc; f_ew_q <= f_ew; f_inex_q <= f_inex; f_nz_q <= f_nz;
        f_sgn_q <= n_sgn; f_p_q <= psrc; f_rm_q <= d_rm;
        f_fs_q <= d_fs; f_uen_q <= d_uen; f_ien_q <= d_ien; f_round_q <= n_round;
    end
end
fpu_round_st2 u_r2 (.kept_inc(f_inc_q), .ew(f_ew_q), .inex(f_inex_q),
                    .nz(f_nz_q), .p(f_p_q),
                    .o_m(rd_m), .o_e(rd_e), .o_inex(rd_inex));

fpu_pack_float u_pk (.sgn(f_sgn_q), .m_in(rd_m), .e_in(rd_e), .p_in(f_p_q),
                     .in_inex(rd_inex), .f_fs(f_fs_q), .f_u_en(f_uen_q),
                     .f_i_en(f_ien_q), .f_rm(f_rm_q),
                     .o_box(pk_box), .o_cause(pk_cause));

always @(*) begin
    dc_res   = 64'd0;
    dc_cause = 6'd0;
    if (f_round_q) begin
        dc_res   = pk_box;
        dc_cause = pk_cause;
    end else if (!d_op_valid || d_freg_bad) begin
        dc_cause = 6'b100000;
    end else if (d_clsa == CLS_SNAN || d_clsb == CLS_SNAN) begin
        dc_res = d_sfmt[0] ? 64'h7FF8_0000_0000_0000 : {32'b0, 32'h7FC0_0001};
        dc_cause = 6'b010000;
    end else if (d_clsa == CLS_QNAN || d_clsb == CLS_QNAN ||
                 d_clsa == CLS_DENORM || d_clsb == CLS_DENORM) begin
        dc_cause = 6'b100000;
    end else if (d_clsa == CLS_INF || d_clsb == CLS_INF) begin
        dc_res = d_sfmt[0] ? ((d_sa^d_sb) ? 64'hFFF0_0000_0000_0000
                                          : 64'h7FF0_0000_0000_0000)
                           : ((d_sa^d_sb) ? {32'b0,32'hFF80_0000}
                                          : {32'b0,32'h7F80_0000});
        if (d_clsa == CLS_ZERO || d_clsb == CLS_ZERO) dc_cause = 6'b010000;
    end else if (d_clsa == CLS_ZERO || d_clsb == CLS_ZERO) begin
        dc_res = d_sfmt[0] ? ((d_sa^d_sb) ? 64'h8000_0000_0000_0000
                                          : 64'd0)
                           : ((d_sa^d_sb) ? {32'b0,32'h8000_0000}
                                          : 64'd0);
    end
end

assign busy0         = m0_v;
assign busy1         = m1_v;

assign fmul_full     = p_v || (m0_v && m1_v);
assign commit_valid0 = m0_v && (m0_rem == 9'd1);
assign commit_valid1 = m1_v && (m1_rem == 9'd1);
assign commit_res0   = lat_res0;
assign commit_res1   = lat_res1;
assign commit_cause0 = lat_cause0;
assign commit_cause1 = lat_cause1;
assign commit_c_we   = 1'b0;
assign commit_c      = 1'b0;

assign sch_fmul_idle2l = (!m0_v || m0_rem <= 9'd2) && (!m1_v || m1_rem <= 9'd2);

assign sch_fmul_newest_v   = mx_new ? m1_v : m0_v;
assign sch_fmul_newest_rem = mx_new ? m1_rem : m0_rem;
assign sch_fmul_newest_d   = mx_new ? m1_sfmt[0] : m0_sfmt[0];

endmodule
