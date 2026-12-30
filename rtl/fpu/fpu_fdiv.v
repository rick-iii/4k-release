// ============================================================================
// RICK-III 4k Processor Release
// RELEASE   : 0.1 (Pre-release)
// SOURCE    : rtl/fpu/fpu_fdiv.v
// ============================================================================
`timescale 1ns / 1ps

module fpu_fdiv (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        fpu_active,
    input  wire        issue_valid,
    input  wire [4:0]  i_op,
    input  wire [1:0]  i_sfmt,
    input  wire [1:0]  i_rm,
    input  wire        i_fs,
    input  wire        i_u_en, i_i_en,
    input  wire        i_op_valid,
    input  wire        i_freg_bad,
    input  wire [63:0] i_a,
    input  wire [63:0] i_b,
    output wire        busy,
    output wire        commit_valid,
    output wire [63:0] commit_res,
    output wire [5:0]  commit_cause,
    output wire        commit_c_we,
    output wire        commit_c,
    output wire [5:0]  trap_calc,

    output wire [8:0]  sch_fdiv_rem,
    output wire        sch_fdiv_is_div,
    output wire        sch_fdiv_is_sqrt,
    output wire        sch_fdiv_dbl
);

localparam [2:0] CLS_ZERO = 3'd0, CLS_DENORM = 3'd1, CLS_NORM = 3'd2,
               CLS_INF = 3'd3, CLS_SNAN = 3'd4, CLS_QNAN = 3'd5;

localparam [4:0] OP_DIV  = 5'd1,
                 OP_SQRT = 5'd2;

reg [4:0]    f_op;
reg [1:0]    f_sfmt, f_rm;
reg          f_fs, f_uen, f_ien, f_opv, f_fregb;
reg          f_start;
reg          f_special;
reg          f_is_sqrt;

wire [5:0] psrc = f_sfmt[0] ? 6'd53 : 6'd24;

wire [2:0]  clsa_l, clsb_l;
wire        sa_l, sb_l;
wire signed [15:0] ea_l, eb_l;
wire [53:0] ma_l, mb_l;
fpu_float_unpack u_un_al (.is_d(i_sfmt[0]), .q(i_a), .cls(clsa_l),
                          .sign(sa_l), .e(ea_l), .m(ma_l));
fpu_float_unpack u_un_bl (.is_d(i_sfmt[0]), .q(i_b), .cls(clsb_l),
                          .sign(sb_l), .e(eb_l), .m(mb_l));

reg [2:0]  a_clsa, a_clsb;
reg        a_sa, a_sb;
reg signed [15:0] a_ea, a_eb;
reg [53:0] a_ma, a_mb;

reg  [63:0] n_mag;
reg         n_stick;
reg  signed [15:0] n_ebase;
reg         n_sgn;
reg         n_round;

reg  [63:0]  pk_mag;
reg          pk_stick, pk_sgn, pk_round;
reg  signed [15:0] pk_ebase;
reg  [5:0]   pk_p;
reg  [1:0]   pk_rm;
reg  [5:0]   a_p;
reg  [1:0]   a_rm;
reg          a_i_en, a_fs, a_u_en;
reg  [1:0]   pk_stage;
reg  [63:0]  f_kept_q;
reg  signed [15:0] f_ew_q;
reg         f_inex_q, f_nz_q;
reg  [63:0]  pk_box_q;
reg  [5:0]   pk_cause_q;

wire [63:0]        pk_mag_w   = pk_mag;
wire               pk_stick_w = pk_stick;
wire signed [15:0] pk_ebase_w = pk_ebase;
wire               pk_sgn_w   = pk_sgn;
wire               pk_round_w = pk_round;

wire [53:0] rd_m;
wire signed [15:0] rd_e;
wire        rd_inex;
wire [63:0] r1_kept_w;
wire signed [15:0] r1_ew_w;
wire        r1_inex_w, r1_nz_w;
wire [63:0] pk_box;
wire [5:0]  pk_cause;

reg         sqrt_run;
reg  [6:0]  sq_cnt;
reg  [162:0] sq_rad;
reg         sqrt_fin;
reg  signed [15:0] sq_e;
reg         sq_s;
reg  [1:0]  sq_rm;

reg         div_run;
reg         div_fin;
reg  [63:0] div_q;
reg  [53:0] div_rem;
reg signed [15:0] div_ebase;
reg         div_s;
reg         div_sgn;
reg  [1:0]  div_rm;

wire sqrt_active      = sqrt_run | sqrt_fin;
wire div_active       = div_run  | div_fin;

wire [5:0]  p_eff   = sqrt_active ? (sq_s ? 6'd53 : 6'd24) :
                      div_active  ? (div_s ? 6'd53 : 6'd24) : psrc;
wire [1:0]  rmc_eff = sqrt_active ? sq_rm : div_active ? div_rm : f_rm;
wire [5:0]  p_eff_w   = (pk_stage == 2'd1) ? pk_p  :
                       (pk_stage == 2'd2) ? pk_p  : a_p;
wire [1:0]  rmc_eff_w = (pk_stage != 2'd0) ? pk_rm : a_rm;
wire        f_i_en_w  = (pk_stage != 2'd0) ? a_i_en : a_i_en;
wire        f_fs_w    = (pk_stage != 2'd0) ? a_fs   : a_fs;

fpu_round_st1 u_r1 (.mag_in(pk_mag_w), .stick_in(pk_stick_w),
                     .e_base(pk_ebase_w), .sgn(pk_sgn_w), .p(p_eff_w),
                     .rmc(rmc_eff_w), .p_in_val(1'b0), .p_in(7'd0),
                     .kept_inc(r1_kept_w), .ew(r1_ew_w),
                     .inex(r1_inex_w), .nz(r1_nz_w));
fpu_round_st2 u_r2 (.kept_inc(f_kept_q), .ew(f_ew_q),
                    .inex(f_inex_q), .nz(f_nz_q), .p(p_eff_w),
                    .o_m(rd_m), .o_e(rd_e), .o_inex(rd_inex));
fpu_pack_float u_pk (.sgn(pk_sgn_w),
                     .m_in(rd_m),
                     .e_in(rd_e),
                     .p_in(p_eff_w),
                     .in_inex(rd_inex), .f_fs(a_fs), .f_u_en(a_u_en),
                     .f_i_en(a_i_en), .f_rm(rmc_eff_w),
                     .o_box(pk_box), .o_cause(pk_cause));

reg  [162:0] radicand;
reg  [80:0]  sqroot;
reg  [82:0]  sqrem;
reg  [63:0]  sq_scaled;
reg         ea_is_even;
reg  [5:0]   d_cause;

always @(*) begin
    n_mag = 64'd0; n_stick = 1'b0; n_ebase = 16'sd0; n_sgn = 1'b0;
    n_round = 1'b0;
    radicand = 163'd0;
    sq_scaled = 64'd0;
    d_cause = 6'd0;
    ea_is_even = 1'b0;

    if (sqrt_active) begin

        sq_scaled = sqroot[80:17];
        n_mag    = sq_scaled;
        n_stick  = (|sqroot[16:0]) | (sqrem != 0);
        if (sq_e[0] == 1'b0)
            n_ebase = (sq_e >>> 1) - 16'sd63;
        else
            n_ebase = ((sq_e - 16'sd1) >>> 1) - 16'sd63;
        n_sgn   = 1'b0;
        n_round = 1'b1;
    end else if (div_active) begin

        n_mag   = div_s ? {div_q[63:9],  9'd0}
                        : {div_q[63:38], 38'd0};
        n_stick = (div_rem != 0) | (div_s & div_q[8]);
        n_ebase = div_ebase;
        n_sgn   = div_sgn;
        n_round = 1'b1;
    end else if (!f_opv || f_fregb) begin
        d_cause[5] = 1'b1;
    end else if (a_clsa == CLS_SNAN || a_clsb == CLS_SNAN) begin
        d_cause[4] = 1'b1;
    end else if (a_clsa == CLS_QNAN || a_clsb == CLS_QNAN ||
                 a_clsa == CLS_DENORM || a_clsb == CLS_DENORM) begin
        d_cause[5] = 1'b1;
    end else if (f_op == OP_SQRT) begin
        if (a_clsa == CLS_INF) begin

            if (a_sa) d_cause[4] = 1'b1;
        end else if (a_clsa == CLS_ZERO) begin

        end else if (a_sa) begin
            d_cause[4] = 1'b1;
        end else begin
            ea_is_even = (a_ea[0] == 1'b0);
            if (ea_is_even)
                radicand = {109'd0, a_ma} << 107;
            else
                radicand = {109'd0, a_ma} << 108;
            sq_scaled = sqroot[80:17];
            n_mag = sq_scaled;
            n_stick = (|sqroot[16:0]) | (sqrem != 0);
            if (ea_is_even)
                n_ebase = (a_ea >>> 1) - 16'sd63;
            else
                n_ebase = ((a_ea - 16'sd1) >>> 1) - 16'sd63;
            n_sgn = 1'b0;
            n_round = 1'b1;
        end
    end else begin
        if (a_clsa == CLS_INF && a_clsb == CLS_INF) begin
            d_cause[4] = 1'b1;
        end else if (a_clsa == CLS_INF) begin

        end else if (a_clsb == CLS_INF) begin

        end else if (a_clsa == CLS_ZERO && a_clsb == CLS_ZERO) begin
            d_cause[4] = 1'b1;
        end else if (a_clsa == CLS_ZERO) begin

        end else if (a_clsb == CLS_ZERO) begin
            d_cause[3] = 1'b1;
        end else begin

            if (f_sfmt[0]) begin
                if ((a_ea - a_eb) < -16'sd1023)
                    d_cause[5] = (!f_fs) || f_uen || f_ien;
                if ((a_ea - a_eb) > 16'sd1023)
                    d_cause[2] = 1'b1;
            end else begin
                if ((a_ea - a_eb) < -16'sd127)
                    d_cause[5] = (!f_fs) || f_uen || f_ien;
                if ((a_ea - a_eb) > 16'sd127)
                    d_cause[2] = 1'b1;
            end
        end
    end
end

reg  [63:0] dc_res;
reg  [5:0]  dc_cause;

always @(*) begin
    dc_res   = 64'd0;
    dc_cause = d_cause;
    if (a_clsa == CLS_SNAN || a_clsb == CLS_SNAN) begin
        dc_res = f_sfmt[0] ? 64'h7FF8_0000_0000_0000 : {32'b0, 32'h7FC0_0001};
    end else if (a_clsa == CLS_QNAN || a_clsb == CLS_QNAN ||
                 a_clsa == CLS_DENORM || a_clsb == CLS_DENORM) begin

    end else if (f_op == OP_SQRT) begin
        if (a_clsa == CLS_INF && !a_sa) begin
            dc_res = f_sfmt[0] ? 64'h7FF0_0000_0000_0000 : {32'b0,32'h7F80_0000};
        end else if (a_clsa == CLS_ZERO) begin
            dc_res = f_sfmt[0] ? (a_sa ? 64'h8000_0000_0000_0000 : 64'd0)
                               : (a_sa ? {32'b0,32'h8000_0000} : 64'd0);
        end

        else if (a_sa) begin
            dc_res = f_sfmt[0] ? 64'h7FF8_0000_0000_0000 : {32'b0, 32'h7FC0_0001};
        end
    end else begin
        if (a_clsa == CLS_INF && a_clsb == CLS_INF) begin
            dc_res = f_sfmt[0] ? 64'h7FF8_0000_0000_0000 : {32'b0, 32'h7FC0_0001};
        end else if (a_clsa == CLS_INF) begin
            dc_res = f_sfmt[0] ? ((a_sa^a_sb) ? 64'hFFF0_0000_0000_0000 : 64'h7FF0_0000_0000_0000)
                               : ((a_sa^a_sb) ? {32'b0,32'hFF80_0000} : {32'b0,32'h7F80_0000});
        end else if (a_clsb == CLS_INF) begin
            dc_res = f_sfmt[0] ? ((a_sa^a_sb) ? 64'h8000_0000_0000_0000 : 64'd0)
                               : ((a_sa^a_sb) ? {32'b0,32'h8000_0000} : 64'd0);
        end else if (a_clsa == CLS_ZERO && a_clsb == CLS_ZERO) begin
            dc_res = f_sfmt[0] ? 64'h7FF8_0000_0000_0000 : {32'b0, 32'h7FC0_0001};
        end else if (a_clsa == CLS_ZERO) begin
            dc_res = f_sfmt[0] ? ((a_sa^a_sb) ? 64'h8000_0000_0000_0000 : 64'd0)
                               : ((a_sa^a_sb) ? {32'b0,32'h8000_0000} : 64'd0);
        end else if (a_clsb == CLS_ZERO) begin
            dc_res = f_sfmt[0] ? ((a_sa^a_sb) ? 64'hFFF0_0000_0000_0000 : 64'h7FF0_0000_0000_0000)
                               : ((a_sa^a_sb) ? {32'b0,32'hFF80_0000} : {32'b0,32'h7F80_0000});
        end
    end
end

assign trap_calc = dc_cause;

reg [8:0] fdiv_lat_w;
always @(*) begin
    if (i_op == OP_SQRT)
        fdiv_lat_w = i_sfmt[0] ? 9'd112 : 9'd54;
    else
        fdiv_lat_w = i_sfmt[0] ? 9'd36 : 9'd23;
end

wire sqrt_eng_needed = (i_op == OP_SQRT) && (clsa_l == CLS_NORM) && !sa_l;
wire sqrt_start      = issue_valid && !busy && sqrt_eng_needed;

wire [1:0] sl_a = sq_rad[(161 - 4*sq_cnt) -: 2];
wire [1:0] sl_b = (sq_cnt != 7'd40) ? sq_rad[(159 - 4*sq_cnt) -: 2] : 2'b00;

wire [80:0] sq_qa, sq_qb;
wire [82:0] sq_ra, sq_rb;
fpu_sqrt_iter u_si_a (.q_in(sqroot), .r_in(sqrem), .sli(sl_a),
                      .q_out(sq_qa), .r_out(sq_ra));
fpu_sqrt_iter u_si_b (.q_in(sq_qa),  .r_in(sq_ra), .sli(sl_b),
                      .q_out(sq_qb), .r_out(sq_rb));

always @(posedge clk) begin
    if (!rst_n) begin
        sqrt_run <= 1'b0;
        sqrt_fin <= 1'b0;
        sq_cnt   <= 7'd0;
    end else if (f_start && f_is_sqrt && !f_special) begin

        sqrt_run <= 1'b1;
        sqrt_fin <= 1'b0;
        sq_cnt   <= 7'd0;
        sqroot   <= 81'd0;
        sqrem    <= 83'd0;
        sq_rad   <= radicand;
        sq_e     <= a_ea;
        sq_s     <= f_sfmt[0];
        sq_rm    <= f_rm;
    end else if (sqrt_run) begin
        if (sq_cnt == 7'd40) begin
            sqroot   <= sq_qa;
            sqrem    <= sq_ra;
            sqrt_run <= 1'b0;
            sqrt_fin <= 1'b1;
        end else begin
            sqroot <= sq_qb;
            sqrem  <= sq_rb;
            sq_cnt <= sq_cnt + 7'd1;
        end
    end else if (sqrt_fin) begin
        sqrt_fin <= 1'b0;
    end
end

reg  [5:0]  div_cnt;
reg  [117:0] div_nm;
reg  [53:0]  div_mb;
reg  [5:0]  div_steps;

wire div_eng_needed = (i_op == OP_DIV) && (clsa_l == CLS_NORM) && (clsb_l == CLS_NORM);
wire div_start      = issue_valid && !busy && div_eng_needed;

wire [1:0]   dv_sli = div_nm[(63 - 2*div_cnt) -: 2];
wire [53:0]  dv_ra;  wire dv_qa;
wire [53:0]  dv_rb;  wire dv_qb;
fpu_div_iter u_div_a (.r_in(div_rem), .b_in(div_mb), .x_in(dv_sli[1]),
                      .r_out(dv_ra),  .q_out(dv_qa));
fpu_div_iter u_div_b (.r_in(dv_ra),   .b_in(div_mb), .x_in(dv_sli[0]),
                      .r_out(dv_rb),  .q_out(dv_qb));
wire [63:0] div_q_acc = {div_q[61:0], dv_qa, dv_qb};

always @(posedge clk) begin
    if (!rst_n) begin
        div_run <= 1'b0;
        div_fin <= 1'b0;
        div_cnt <= 6'd0;
    end else if (f_start && !f_special) begin

        div_run   <= 1'b1;
        div_fin   <= 1'b0;
        div_cnt   <= 6'd0;
        div_q     <= 64'd0;
        div_rem   <= a_ma >> 1;
        div_nm    <= {64'd0, a_ma} << 63;
        div_mb    <= a_mb;
        div_ebase <= a_ea - a_eb - 16'sd63;
        div_s     <= f_sfmt[0];
        div_sgn   <= a_sa ^ a_sb;
        div_rm    <= f_rm;
        div_steps <= f_sfmt[0] ? 6'd28 : 6'd13;
    end else if (div_run) begin
        if (div_cnt == (div_steps - 6'd1)) begin
            div_q   <= div_q_acc << (div_s ? 8'd8 : 8'd38);
            div_rem <= dv_rb;
            div_run <= 1'b0;
            div_fin <= 1'b1;
        end else begin
            div_q   <= div_q_acc;
            div_rem <= dv_rb;
            div_cnt <= div_cnt + 6'd1;
        end
    end else if (div_fin) begin
        div_fin <= 1'b0;
    end
end

always @(posedge clk) begin
    if (sqrt_fin || div_fin) begin
        pk_mag   <= n_mag;   pk_stick <= n_stick;
        pk_ebase <= n_ebase; pk_sgn   <= n_sgn;   pk_round <= 1'b1;
        pk_p     <= p_eff;   pk_rm    <= rmc_eff;
    end
end

reg [8:0]  rem;
reg [63:0] lat_res;
reg [5:0]  lat_cause;

reg f_is_div;
reg f_dbl;

always @(posedge clk) begin
    if (!rst_n) begin
        rem <= 9'd0;
        f_is_div <= 1'b0;
        f_dbl    <= 1'b0;
        pk_stage <= 2'd0;
        f_kept_q <= 64'd0; f_ew_q <= 16'sd0;
        f_inex_q <= 1'b0; f_nz_q <= 1'b0;
        pk_box_q <= 64'd0; pk_cause_q <= 6'd0;
    end else if (issue_valid && !busy) begin

        a_clsa   <= clsa_l;  a_clsb <= clsb_l;
        a_sa     <= sa_l;    a_sb   <= sb_l;
        a_ea     <= ea_l;    a_eb   <= eb_l;
        a_ma     <= ma_l;    a_mb   <= mb_l;
        f_op     <= i_op;  f_sfmt <= i_sfmt; f_rm <= i_rm;
        f_fs     <= i_fs;  f_uen <= i_u_en;  f_ien <= i_i_en;
        f_opv    <= i_op_valid; f_fregb <= i_freg_bad;
        f_is_div <= (i_op == OP_DIV);
        f_dbl    <= i_sfmt[0];
        f_is_sqrt<= (i_op == OP_SQRT);
        f_special<= !sqrt_eng_needed && !div_eng_needed;
        f_start  <= 1'b1;
        a_p      <= p_eff; a_rm <= rmc_eff;
        a_i_en   <= i_i_en; a_fs <= i_fs; a_u_en <= i_u_en;

        rem <= fdiv_lat_w;
    end else if (f_start && f_special) begin
        f_start  <= 1'b0;
        lat_res   <= dc_res;
        lat_cause <= dc_cause;
        if (busy) rem <= rem - 9'd1;
    end else if (f_start) begin

        f_start  <= 1'b0;
        if (busy) rem <= rem - 9'd1;
    end else if (sqrt_fin || div_fin) begin

        pk_stage <= 2'd1;
        if (busy) rem <= rem - 9'd1;
    end else if (pk_stage == 2'd1) begin

        f_kept_q <= r1_kept_w; f_ew_q <= r1_ew_w;
        f_inex_q <= r1_inex_w; f_nz_q <= r1_nz_w;
        pk_stage <= 2'd2;
        if (busy) rem <= rem - 9'd1;
    end else if (pk_stage == 2'd2) begin

        pk_box_q   <= pk_box;
        pk_cause_q <= pk_cause;
        pk_stage <= 2'd3;
        if (busy) rem <= rem - 9'd1;
    end else if (pk_stage == 2'd3) begin

        lat_res   <= pk_box_q;
        lat_cause <= pk_cause_q;
        pk_stage <= 2'd0;
        if (busy) rem <= rem - 9'd1;
    end else if (busy) begin
        rem <= rem - 9'd1;
    end
end

assign busy         = (rem != 9'd0);
assign commit_valid = busy && (rem == 9'd1);
assign sch_fdiv_rem     = rem;
assign sch_fdiv_is_div  = busy &&  f_is_div;
assign sch_fdiv_is_sqrt = busy && !f_is_div;
assign sch_fdiv_dbl     = f_dbl;
assign commit_res   = lat_res;
assign commit_cause = lat_cause;
assign commit_c_we  = 1'b0;
assign commit_c     = 1'b0;

endmodule
