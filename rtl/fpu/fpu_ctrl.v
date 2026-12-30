// ============================================================================
// RICK-III 4k Processor Release
// RELEASE   : 0.1 (Pre-release)
// SOURCE    : rtl/fpu/fpu_ctrl.v
// ============================================================================
`timescale 1ns / 1ps

module fpu_ctrl (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        fpu_active,
    input  wire        pipe_stall_rf,
    input  wire        pipe_br_likely_nullify,
    input  wire        fpu_oper_rdy_rf,

    input  wire [5:0]  rf_opcode,
    input  wire [4:0]  rf_rs,
    input  wire [4:0]  rf_rt,
    input  wire [4:0]  rf_rd,
    input  wire [4:0]  rf_sa,
    input  wire [5:0]  rf_funct,
    input  wire        dec_fpu_family_rf,
    input  wire [31:0] cp0_status_rf,

    input  wire [4:0]  fcsr_enables,
    input  wire [1:0]  fcsr_rm,
    input  wire        fcsr_fs,

    input  wire        busy_fadd, busy_fmul, busy_fdiv,
    input  wire        fadd_full, fmul_full,
    input  wire        slot_load_fadd0, slot_load_fadd1,
    input  wire        slot_load_fmul0, slot_load_fmul1,
    input  wire        cmt_valid_fadd0, cmt_valid_fadd1, cmt_valid_fdiv,
    input  wire        cmt_valid_fmul0, cmt_valid_fmul1,
    input  wire [63:0] cmt_res_fadd0, cmt_res_fadd1, cmt_res_fdiv,
    input  wire [63:0] cmt_res_fmul0, cmt_res_fmul1,
    input  wire [5:0]  cmt_cause_fadd0, cmt_cause_fadd1, cmt_cause_fdiv,
    input  wire [5:0]  cmt_cause_fmul0, cmt_cause_fmul1,
    input  wire        cmt_c_we_fadd0, cmt_c_we_fadd1, cmt_c_fadd0, cmt_c_fadd1,

    input  wire        sch_fadd_idle2l,
    input  wire        sch_fadd_cvt_sl_ex0,
    input  wire        sch_fmul_idle2l,
    input  wire        sch_fmul_newest_v,
    input  wire [8:0]  sch_fmul_newest_rem,
    input  wire        sch_fmul_newest_d,
    input  wire [8:0]  sch_fdiv_rem,
    input  wire        sch_fdiv_is_div,
    input  wire        sch_fdiv_is_sqrt,
    input  wire        sch_fdiv_dbl,

    input  wire [63:0] op_a_f, op_b_f,
    input  wire [4:0]  rd_a_raw, rd_b_raw, rd_m_raw, rd_s_raw,
    input  wire [1:0]  rd_a_lanes, rd_b_lanes, rd_m_lanes, rd_s_lanes,

    input  wire        lsu_load_wen_tc,
    input  wire [4:0]  lsu_load_waddr_tc,
    input  wire        lsu_load_double_tc,

    input  wire [63:0] pipe_rs2data_rf,

    input  wire [63:0] alu_pc_rf,
    input  wire        in_delay_slot,

    output wire        fpu_stallreq_rf,
    output wire        fpu_exc_req,
    output wire [63:0] fpu_exc_epc,
    output wire        fpu_exc_bd,
    output wire        fpu_fpe_req,
    output wire [63:0] fpu_fpe_epc,
    output wire        fpu_fpe_bd,
    output wire        fpu_inflight,

    output wire        fadd_issue_valid,
    output wire [4:0]  fadd_op,
    output wire [1:0]  fadd_sfmt, fadd_dfmt,
    output wire [4:0]  fadd_ccond,
    output wire [1:0]  fadd_rdir,
    output wire        fadd_op_valid, fadd_freg_bad,
    output wire [1:0]  fadd_rm,
    output wire        fadd_fs, fadd_u_en, fadd_i_en,
    output wire [63:0] fadd_a, fadd_b,
    output wire        fmul_issue_valid,
    output wire [1:0]  fmul_sfmt,
    output wire        fmul_op_valid, fmul_freg_bad,
    output wire [1:0]  fmul_rm,
    output wire        fmul_fs, fmul_u_en, fmul_i_en,
    output wire [63:0] fmul_a, fmul_b,
    output wire        fdiv_issue_valid,
    output wire [4:0]  fdiv_op,
    output wire [1:0]  fdiv_sfmt,
    output wire        fdiv_op_valid, fdiv_freg_bad,
    output wire [1:0]  fdiv_rm,
    output wire        fdiv_fs, fdiv_u_en, fdiv_i_en,
    output wire [63:0] fdiv_a, fdiv_b,

    output wire        rf_read_a, rf_read_b,
    output wire        rf_a_double, rf_b_double,
    output wire        rf_read_mov, rf_mov_double,
    output wire        rf_read_store, rf_store_double,

    output wire        pa_wen,
    output wire [4:0]  pa_fd,
    output wire        pa_double,
    output wire [63:0] pa_wdata,
    output wire        mtc_wen,
    output wire [4:0]  mtc_fd,
    output wire        mtc_double,
    output wire [63:0] mtc_wdata,

    output wire        ctc1_we,
    output wire [63:0] ctc1_wdata,
    output wire        fcsr_commit_we,
    output wire [5:0]  fcsr_commit_cause,
    output wire        fcsr_commit_c_we,
    output wire        fcsr_commit_c,
    output wire        fcsr_commit_flags_we,
    output wire        fcsr_trap_we,
    output wire [5:0]  fcsr_trap_cause,

    output wire        mov_we_rf,
    output wire        mov_is_cfc1,
    output wire        store_sel_rf,
    input  wire        pipe_flush_rf
);

wire fr_mode = cp0_status_rf[26];

wire rf_cop1    = (rf_opcode == 6'd17);

wire rf_special = rf_cop1 && (rf_rs == 5'd16 || rf_rs == 5'd17 ||
                              rf_rs == 5'd20 || rf_rs == 5'd21);
wire rf_movsel  = rf_cop1 && (rf_rs <= 5'd6);
wire rf_bc      = rf_cop1 && (rf_rs == 5'd8);
wire rf_ld      = (rf_opcode == 6'd49 || rf_opcode == 6'd53);
wire rf_st      = (rf_opcode == 6'd57 || rf_opcode == 6'd61);
wire rf_mtc     = rf_movsel && (rf_rs == 5'd4 || rf_rs == 5'd5);
wire rf_dmtc    = rf_movsel && (rf_rs == 5'd5);
wire rf_ctc     = rf_movsel && (rf_rs == 5'd6);
wire rf_cfc     = rf_movsel && (rf_rs == 5'd2);
wire rf_mfc     = rf_movsel && (rf_rs == 5'd0 || rf_rs == 5'd1);
wire rf_dmfc    = rf_movsel && (rf_rs == 5'd1);

wire [1:0] fmt = (rf_rs == 5'd17) ? 2'd1 :
                 (rf_rs == 5'd20) ? 2'd2 :
                 (rf_rs == 5'd21) ? 2'd3 : 2'd0;

reg  [1:0]  d_unit;
reg  [4:0]  d_op;
reg  [1:0]  d_dfmt;
reg  [1:0]  d_rdir;
reg  [4:0]  d_ccond;
reg         d_uses_b;
reg         d_wr_dbl;
reg         d_read_a, d_read_b;
reg         d_op_valid;
reg         d_eta;

always @(*) begin
    d_unit = 2'd0; d_op = 5'd0; d_dfmt = 2'd0; d_rdir = 2'd0;
    d_ccond = 5'd0; d_uses_b = 1'b0; d_wr_dbl = 1'b0;
    d_read_a = 1'b0; d_read_b = 1'b0; d_op_valid = 1'b0; d_eta = 1'b0;
    if (rf_special) begin
        case (rf_funct)

        6'h00, 6'h01: begin
            d_unit = 2'd1; d_op = rf_funct[0] ? 5'd2 : 5'd1;
            d_uses_b = 1'b1; d_read_a = 1'b1; d_read_b = 1'b1; d_wr_dbl = (fmt == 2'd1);
            d_op_valid = (fmt == 2'd0 || fmt == 2'd1);
        end
        6'h02: begin
            d_unit = 2'd2; d_read_a = 1'b1; d_read_b = 1'b1; d_wr_dbl = (fmt == 2'd1);
            d_op_valid = (fmt == 2'd0 || fmt == 2'd1);
        end
        6'h03: begin
            d_unit = 2'd3; d_op = 5'd1; d_read_a = 1'b1; d_read_b = 1'b1; d_wr_dbl = (fmt == 2'd1);
            d_op_valid = (fmt == 2'd0 || fmt == 2'd1);
        end
        6'h04: begin
            d_unit = 2'd3; d_op = 5'd2; d_read_a = 1'b1; d_wr_dbl = (fmt == 2'd1);
            d_op_valid = (fmt == 2'd0 || fmt == 2'd1);
        end
        6'h05: begin
            d_unit = 2'd1; d_op = 5'd3; d_read_a = 1'b1; d_wr_dbl = (fmt == 2'd1);
            d_op_valid = (fmt == 2'd0 || fmt == 2'd1);
        end
        6'h06: begin
            d_unit = 2'd1; d_op = 5'd5; d_read_a = 1'b1; d_wr_dbl = (fmt == 2'd1);
            d_op_valid = (fmt == 2'd0 || fmt == 2'd1);
        end
        6'h07: begin
            d_unit = 2'd1; d_op = 5'd4; d_read_a = 1'b1; d_wr_dbl = (fmt == 2'd1);
            d_op_valid = (fmt == 2'd0 || fmt == 2'd1);
        end

        6'h08, 6'h09, 6'h0A, 6'h0B, 6'h0C, 6'h0D, 6'h0E, 6'h0F: begin
            d_unit = 2'd1; d_op = 5'd8; d_read_a = 1'b1;

            d_dfmt = rf_funct[2] ? 2'd2 : 2'd3;
            d_rdir = 2'd3 - rf_funct[1:0];
            d_wr_dbl = rf_funct[2] ? 1'b0 : 1'b1;
            d_eta = !rf_funct[2];
            d_op_valid = (fmt == 2'd0 || fmt == 2'd1);
        end

        6'h20, 6'h21: begin
            d_unit = 2'd1; d_op = 5'd7; d_read_a = 1'b1;
            d_dfmt = rf_funct[0] ? 2'd1 : 2'd0;
            d_wr_dbl = rf_funct[0];
            d_op_valid = (fmt == 2'd0 || fmt == 2'd1 || fmt == 2'd2 || fmt == 2'd3) &&
                         !((rf_funct[0] && fmt == 2'd1) || (!rf_funct[0] && fmt == 2'd0));
        end
        6'h24, 6'h25: begin
            d_unit = 2'd1; d_op = 5'd7; d_read_a = 1'b1;
            d_dfmt = rf_funct[0] ? 2'd3 : 2'd2;
            d_wr_dbl = rf_funct[0];
            d_eta = rf_funct[0];
            d_op_valid = (fmt == 2'd0 || fmt == 2'd1);
        end

        6'h30, 6'h31, 6'h32, 6'h33, 6'h34, 6'h35, 6'h36, 6'h37,
        6'h38, 6'h39, 6'h3A, 6'h3B, 6'h3C, 6'h3D, 6'h3E, 6'h3F: begin
            d_unit = 2'd1; d_op = 5'd6; d_ccond = {1'b0, rf_funct[3:0]};
            d_read_a = 1'b1; d_read_b = 1'b1; d_uses_b = 1'b1;
            d_op_valid = (fmt == 2'd0 || fmt == 2'd1);
        end
        default: ;
        endcase
    end
end

wire special_uses_a = rf_special && d_read_a;
wire special_uses_b = rf_special && d_read_b;
wire dest_float = (d_op == 5'd7) && (d_dfmt == 2'd0 || d_dfmt == 2'd1);
wire a_double = special_uses_a &&
                ((fmt == 2'd1) || ((fmt == 2'd3) && dest_float));
wire b_double = special_uses_b && (fmt == 2'd1);
wire wr_dbl   = (rf_special && d_wr_dbl) || rf_dmtc ||
                (rf_ld && rf_opcode == 6'd53) || (rf_st && rf_opcode == 6'd61);

wire [6:0] fd_map =
    fr_mode   ? (wr_dbl && rf_special ? {2'b11, rf_sa} : {2'b01, rf_sa})
    : (wr_dbl && rf_special) ? {2'b11, rf_sa}
    : rf_sa[0] ? {2'b10, rf_sa[4:1], 1'b0}
    :            {2'b01, rf_sa};
wire [6:0] ld_map =
    fr_mode   ? (rf_opcode == 6'd53 ? {2'b11, rf_rt} : {2'b01, rf_rt})
    : (rf_opcode == 6'd53) ? {2'b11, rf_rt}
    : rf_rt[0] ? {2'b10, rf_rt[4:1], 1'b0}
    :            {2'b01, rf_rt};

wire [4:0] fd_raw  = fd_map[4:0];
wire [1:0] fd_lanes = fd_map[6:5];
wire [4:0] ld_raw  = ld_map[4:0];
wire [1:0] ld_lanes = ld_map[6:5];

wire mode_kernel = (cp0_status_rf[4:3] == 2'd0);
wire eta_ok = mode_kernel || cp0_status_rf[5];
wire eta_bad = (rf_special && d_eta) && !eta_ok;

wire freg_bad = !fr_mode && rf_special &&
                ((d_wr_dbl && rf_sa[0]) ||
                 (special_uses_a && a_double && rf_rd[0]) ||
                 (special_uses_b && b_double && rf_rt[0]));

wire [1:0] unit_sel = rf_special ? d_unit : 2'd0;
wire unit_busy = (unit_sel == 2'd1) ? busy_fadd :
                 (unit_sel == 2'd2) ? busy_fmul :
                 (unit_sel == 2'd3) ? busy_fdiv : 1'b0;
wire any_busy = busy_fadd || busy_fmul || busy_fdiv;

reg        wf_add0_v; reg [4:0] wf_add0_raw; reg [1:0] wf_add0_lanes;
reg [8:0]  wf_add0_rem; reg wf_add0_cmp; reg wf_add0_dbl;
reg        wf_add1_v; reg [4:0] wf_add1_raw; reg [1:0] wf_add1_lanes;
reg [8:0]  wf_add1_rem; reg wf_add1_cmp; reg wf_add1_dbl;
reg        wf_mul0_v; reg [4:0] wf_mul0_raw; reg [1:0] wf_mul0_lanes;
reg [8:0]  wf_mul0_rem; reg wf_mul0_dbl;
reg        wf_mul1_v; reg [4:0] wf_mul1_raw; reg [1:0] wf_mul1_lanes;
reg [8:0]  wf_mul1_rem; reg wf_mul1_dbl;
reg        wf_div_v; reg [4:0] wf_div_raw; reg [1:0] wf_div_lanes;
reg [8:0]  wf_div_rem; reg wf_div_dbl;
reg        lsu_load_wen_tc_d;
reg [4:0]  lsu_load_waddr_d;

reg [2:0] lq_cnt;
reg        lq0_v, lq1_v, lq2_v, lq3_v;
reg [4:0]  lq0_raw, lq1_raw, lq2_raw, lq3_raw;
reg [1:0]  lq0_lanes, lq1_lanes, lq2_lanes, lq3_lanes;
reg [31:0] lq_last_ident;

reg        po_v; reg [4:0] po_raw; reg [1:0] po_lanes;
reg [8:0]  po_lat; reg po_cmp; reg po_dbl;
reg        po_mul_v; reg [4:0] po_mul_raw; reg [1:0] po_mul_lanes;
reg [8:0]  po_mul_rem; reg po_mul_dbl;

wire pw_fdiv = wf_div_v && (wf_div_rem >= 9'd1);

reg pend_a, pend_b, pend_mov, pend_st, pend_fd;

wire pw_add0 = wf_add0_v && (wf_add0_rem >= 9'd1);
wire pw_add1 = wf_add1_v && (wf_add1_rem >= 9'd1);
wire pw_mul0 = wf_mul0_v && (wf_mul0_rem >= 9'd1);
wire pw_mul1 = wf_mul1_v && (wf_mul1_rem >= 9'd1);
always @(*) begin
    pend_a = 1'b0; pend_b = 1'b0; pend_mov = 1'b0; pend_st = 1'b0; pend_fd = 1'b0;
    if (pw_add0 && wf_add0_raw == rd_a_raw && (wf_add0_lanes & rd_a_lanes) != 2'b00)
        pend_a = 1'b1;
    if (pw_add0 && wf_add0_raw == rd_b_raw && (wf_add0_lanes & rd_b_lanes) != 2'b00)
        pend_b = 1'b1;
    if (pw_add0 && wf_add0_raw == rd_m_raw && (wf_add0_lanes & rd_m_lanes) != 2'b00)
        pend_mov = 1'b1;
    if (pw_add0 && wf_add0_raw == rd_s_raw && (wf_add0_lanes & rd_s_lanes) != 2'b00)
        pend_st = 1'b1;
    if (pw_add0 && wf_add0_raw == fd_raw   && (wf_add0_lanes & fd_lanes)   != 2'b00)
        pend_fd = 1'b1;
    if (pw_add1 && wf_add1_raw == rd_a_raw && (wf_add1_lanes & rd_a_lanes) != 2'b00)
        pend_a = 1'b1;
    if (pw_add1 && wf_add1_raw == rd_b_raw && (wf_add1_lanes & rd_b_lanes) != 2'b00)
        pend_b = 1'b1;
    if (pw_add1 && wf_add1_raw == rd_m_raw && (wf_add1_lanes & rd_m_lanes) != 2'b00)
        pend_mov = 1'b1;
    if (pw_add1 && wf_add1_raw == rd_s_raw && (wf_add1_lanes & rd_s_lanes) != 2'b00)
        pend_st = 1'b1;
    if (pw_add1 && wf_add1_raw == fd_raw   && (wf_add1_lanes & fd_lanes)   != 2'b00)
        pend_fd = 1'b1;

    if (po_v && po_raw == rd_a_raw && (po_lanes & rd_a_lanes) != 2'b00)
        pend_a = 1'b1;
    if (po_v && po_raw == rd_b_raw && (po_lanes & rd_b_lanes) != 2'b00)
        pend_b = 1'b1;
    if (po_v && po_raw == rd_m_raw && (po_lanes & rd_m_lanes) != 2'b00)
        pend_mov = 1'b1;
    if (po_v && po_raw == rd_s_raw && (po_lanes & rd_s_lanes) != 2'b00)
        pend_st = 1'b1;
    if (po_v && po_raw == fd_raw   && (po_lanes & fd_lanes)   != 2'b00)
        pend_fd = 1'b1;

    if (pw_mul0 && wf_mul0_raw == rd_a_raw && (wf_mul0_lanes & rd_a_lanes) != 2'b00)
        pend_a = 1'b1;
    if (pw_mul0 && wf_mul0_raw == rd_b_raw && (wf_mul0_lanes & rd_b_lanes) != 2'b00)
        pend_b = 1'b1;
    if (pw_mul0 && wf_mul0_raw == rd_m_raw && (wf_mul0_lanes & rd_m_lanes) != 2'b00)
        pend_mov = 1'b1;
    if (pw_mul0 && wf_mul0_raw == rd_s_raw && (wf_mul0_lanes & rd_s_lanes) != 2'b00)
        pend_st = 1'b1;
    if (pw_mul0 && wf_mul0_raw == fd_raw   && (wf_mul0_lanes & fd_lanes)   != 2'b00)
        pend_fd = 1'b1;
    if (pw_mul1 && wf_mul1_raw == rd_a_raw && (wf_mul1_lanes & rd_a_lanes) != 2'b00)
        pend_a = 1'b1;
    if (pw_mul1 && wf_mul1_raw == rd_b_raw && (wf_mul1_lanes & rd_b_lanes) != 2'b00)
        pend_b = 1'b1;
    if (pw_mul1 && wf_mul1_raw == rd_m_raw && (wf_mul1_lanes & rd_m_lanes) != 2'b00)
        pend_mov = 1'b1;
    if (pw_mul1 && wf_mul1_raw == rd_s_raw && (wf_mul1_lanes & rd_s_lanes) != 2'b00)
        pend_st = 1'b1;
    if (pw_mul1 && wf_mul1_raw == fd_raw   && (wf_mul1_lanes & fd_lanes)   != 2'b00)
        pend_fd = 1'b1;
    if (po_mul_v && po_mul_raw == rd_a_raw && (po_mul_lanes & rd_a_lanes) != 2'b00)
        pend_a = 1'b1;
    if (po_mul_v && po_mul_raw == rd_b_raw && (po_mul_lanes & rd_b_lanes) != 2'b00)
        pend_b = 1'b1;
    if (po_mul_v && po_mul_raw == rd_m_raw && (po_mul_lanes & rd_m_lanes) != 2'b00)
        pend_mov = 1'b1;
    if (po_mul_v && po_mul_raw == rd_s_raw && (po_mul_lanes & rd_s_lanes) != 2'b00)
        pend_st = 1'b1;
    if (po_mul_v && po_mul_raw == fd_raw   && (po_mul_lanes & fd_lanes)   != 2'b00)
        pend_fd = 1'b1;
    if (pw_fdiv && wf_div_raw == rd_a_raw && (wf_div_lanes & rd_a_lanes) != 2'b00)
        pend_a = 1'b1;
    if (pw_fdiv && wf_div_raw == rd_b_raw && (wf_div_lanes & rd_b_lanes) != 2'b00)
        pend_b = 1'b1;
    if (pw_fdiv && wf_div_raw == rd_m_raw && (wf_div_lanes & rd_m_lanes) != 2'b00)
        pend_mov = 1'b1;
    if (pw_fdiv && wf_div_raw == rd_s_raw && (wf_div_lanes & rd_s_lanes) != 2'b00)
        pend_st = 1'b1;
    if (pw_fdiv && wf_div_raw == fd_raw   && (wf_div_lanes & fd_lanes)   != 2'b00)
        pend_fd = 1'b1;

    if (lq0_v && lq0_raw == rd_a_raw && (lq0_lanes & rd_a_lanes) != 2'b00)
        pend_a = 1'b1;
    if (lq0_v && lq0_raw == rd_b_raw && (lq0_lanes & rd_b_lanes) != 2'b00)
        pend_b = 1'b1;
    if (lq0_v && lq0_raw == rd_m_raw && (lq0_lanes & rd_m_lanes) != 2'b00)
        pend_mov = 1'b1;
    if (lq0_v && lq0_raw == rd_s_raw && (lq0_lanes & rd_s_lanes) != 2'b00)
        pend_st = 1'b1;
    if (lq0_v && lq0_raw == fd_raw   && (lq0_lanes & fd_lanes)   != 2'b00)
        pend_fd = 1'b1;
    if (lq1_v && lq1_raw == rd_a_raw && (lq1_lanes & rd_a_lanes) != 2'b00)
        pend_a = 1'b1;
    if (lq1_v && lq1_raw == rd_b_raw && (lq1_lanes & rd_b_lanes) != 2'b00)
        pend_b = 1'b1;
    if (lq1_v && lq1_raw == rd_m_raw && (lq1_lanes & rd_m_lanes) != 2'b00)
        pend_mov = 1'b1;
    if (lq1_v && lq1_raw == rd_s_raw && (lq1_lanes & rd_s_lanes) != 2'b00)
        pend_st = 1'b1;
    if (lq1_v && lq1_raw == fd_raw   && (lq1_lanes & fd_lanes)   != 2'b00)
        pend_fd = 1'b1;
    if (lq2_v && lq2_raw == rd_a_raw && (lq2_lanes & rd_a_lanes) != 2'b00)
        pend_a = 1'b1;
    if (lq2_v && lq2_raw == rd_b_raw && (lq2_lanes & rd_b_lanes) != 2'b00)
        pend_b = 1'b1;
    if (lq2_v && lq2_raw == rd_m_raw && (lq2_lanes & rd_m_lanes) != 2'b00)
        pend_mov = 1'b1;
    if (lq2_v && lq2_raw == rd_s_raw && (lq2_lanes & rd_s_lanes) != 2'b00)
        pend_st = 1'b1;
    if (lq2_v && lq2_raw == fd_raw   && (lq2_lanes & fd_lanes)   != 2'b00)
        pend_fd = 1'b1;
    if (lq3_v && lq3_raw == rd_a_raw && (lq3_lanes & rd_a_lanes) != 2'b00)
        pend_a = 1'b1;
    if (lq3_v && lq3_raw == rd_b_raw && (lq3_lanes & rd_b_lanes) != 2'b00)
        pend_b = 1'b1;
    if (lq3_v && lq3_raw == rd_m_raw && (lq3_lanes & rd_m_lanes) != 2'b00)
        pend_mov = 1'b1;
    if (lq3_v && lq3_raw == rd_s_raw && (lq3_lanes & rd_s_lanes) != 2'b00)
        pend_st = 1'b1;
    if (lq3_v && lq3_raw == fd_raw   && (lq3_lanes & fd_lanes)   != 2'b00)
        pend_fd = 1'b1;
end

wire raw_a  = special_uses_a && pend_a;
wire raw_b  = special_uses_b && pend_b;
wire raw_mov= rf_mfc         && pend_mov;
wire raw_st = rf_st          && pend_st;
wire raw_conf = raw_a || raw_b || raw_mov || raw_st;
wire waw_fd = (rf_special || rf_mtc) && pend_fd;

wire c_pend = (wf_add0_v && wf_add0_cmp) || (wf_add1_v && wf_add1_cmp) ||
              (po_v && po_cmp);
wire drain  = wf_add0_v || wf_add1_v || wf_mul0_v || wf_mul1_v || wf_div_v || po_v || po_mul_v;

wire rf_adv = !pipe_stall_rf;
reg  disp_ident_valid;
reg  [31:0] disp_ident;
reg         stall_d1;
wire [31:0] rf_ident = { rf_opcode, rf_rs, rf_rt, rf_rd, rf_sa, rf_funct };
wire disp_ok = !disp_ident_valid || (rf_ident != disp_ident);

wire fpu_apply = rf_special || rf_movsel || rf_bc || rf_ld || rf_st;
wire iss_nostall = fpu_active && fpu_oper_rdy_rf && fpu_apply &&
                   !pipe_br_likely_nullify;
wire iss = iss_nostall && !pipe_stall_rf;

wire trap_issue_w = eta_bad || (d_op_valid == 1'b0) || freg_bad;

wire operand_s = (fmt == 2'd0);
wire fsrc_fmt  = (fmt == 2'd0) || (fmt == 2'd1);
wire [10:0] ea_rf = operand_s ? {3'b0, op_a_f[30:23]} : op_a_f[62:52];
wire [10:0] eb_rf = operand_s ? {3'b0, op_b_f[30:23]} : op_b_f[62:52];
wire [51:0] ma_rf = operand_s ? {29'b0, op_a_f[22:0]}  : op_a_f[51:0];
wire [51:0] mb_rf = operand_s ? {29'b0, op_b_f[22:0]}  : op_b_f[51:0];
wire a_inf  = (ea_rf == 11'h7FF) && (ma_rf == 52'd0);
wire a_qnan = (ea_rf == 11'h7FF) && (ma_rf != 52'd0) && ma_rf[51];
wire a_snan = (ea_rf == 11'h7FF) && (ma_rf != 52'd0) && !ma_rf[51];
wire a_den  = (ea_rf == 11'd0)   && (ma_rf != 52'd0);
wire b_inf  = (eb_rf == 11'h7FF) && (mb_rf == 52'd0);
wire b_qnan = (eb_rf == 11'h7FF) && (mb_rf != 52'd0) && mb_rf[51];
wire b_snan = (eb_rf == 11'h7FF) && (mb_rf != 52'd0) && !mb_rf[51];
wire b_den  = (eb_rf == 11'd0)   && (mb_rf != 52'd0);

wire a_spec = fsrc_fmt && (a_inf || a_qnan || a_snan || a_den);
wire b_spec = fsrc_fmt && (b_inf || b_qnan || b_snan || b_den);

wire [10:0] uf_add_min = operand_s ? 11'd60 : 11'd1080;
wire [10:0] uf_mul_sum = operand_s ? 11'd133 : 11'd1029;
wire fadd_nound = fsrc_fmt && ((ea_rf >= uf_add_min) && (eb_rf >= uf_add_min));
wire fmul_nound = fsrc_fmt && ((ea_rf + eb_rf) >= uf_mul_sum);
wire fdiv_nound = fsrc_fmt && (ea_rf >= (eb_rf + 11'd6));

wire may_trap_calc =
    rf_special && !trap_issue_w && (

        ((d_unit == 2'd1 || d_unit == 2'd2) && (d_op != 5'd5 && d_op != 5'd6)
             && (a_den || b_den || a_qnan || b_qnan || a_snan || b_snan)) ||
        (d_unit == 2'd3 && (a_den || a_qnan || b_den || b_qnan || a_snan || b_snan)) ||

        ((!fcsr_fs || fcsr_enables[1] || fcsr_enables[0]) &&
             ((d_unit == 2'd1 && !fadd_nound) || (d_unit == 2'd2 && !fmul_nound) ||
              (d_unit == 2'd3 && !fdiv_nound))) ||

        (fcsr_enables != 5'd0 && (d_unit == 2'd1 || d_unit == 2'd2 || d_unit == 2'd3)));
wire may_trap_now = may_trap_calc;

reg  may_trap_inflight_q;
reg  mayt_class_q;
reg  fpe_pending;
wire mt_or_pending = may_trap_inflight_q || fpe_pending;
wire fpu_mayt = mayt_class_q;

wire fadd_res = rf_special && (d_unit == 2'd1);
wire fmul_res = rf_special && (d_unit == 2'd2);
wire fdiv_res = rf_special && (d_unit == 2'd3);

wire div_idle2l  = (sch_fdiv_rem <= 9'd2);
wire div_ok_mul  = div_idle2l ||
    (sch_fdiv_is_div &&
     (sch_fdiv_dbl ? (sch_fdiv_rem == 9'd36 ||
                      (sch_fdiv_rem >= 9'd16 && sch_fdiv_rem <= 9'd34))
                   : (sch_fdiv_rem >= 9'd16 && sch_fdiv_rem <= 9'd23)));
wire div_ok_add  = div_idle2l ||
    (sch_fdiv_is_div &&
     (sch_fdiv_dbl ? (sch_fdiv_rem >= 9'd16 && sch_fdiv_rem <= 9'd34)
                   : (sch_fdiv_rem >= 9'd16 && sch_fdiv_rem <= 9'd21)));

wire mul_idle2l  = sch_fmul_idle2l;
wire mul_mid     = sch_fmul_newest_v &&
                   (sch_fmul_newest_rem == 9'd5 || sch_fmul_newest_rem == 9'd4);

wire mul_ok_adder = !(sch_fadd_cvt_sl_ex0 || sch_fdiv_is_sqrt);

wire sched_is_add = (d_op == 5'd1) || (d_op == 5'd2) || (d_op == 5'd6);
wire fadd_sched_ok =
    div_ok_add && (sched_is_add ? (mul_idle2l || !mul_mid) : mul_idle2l);
wire fmul_sched_ok = div_ok_mul && mul_ok_adder;
wire fdiv_sched_ok = (sch_fdiv_rem == 9'd0) &&
                     sch_fadd_idle2l && sch_fmul_idle2l;

(* keep = "true" *) wire do_fadd_ns = fpu_active && fpu_oper_rdy_rf && fpu_apply &&
                  !pipe_br_likely_nullify && fadd_res && !trap_issue_w &&
                  !raw_conf && !waw_fd && disp_ok &&
                  (fpu_mayt ? (!any_busy && !fadd_full && !fmul_full && !mt_or_pending)
                            : (!fadd_full && !mt_or_pending && fadd_sched_ok));
(* keep = "true" *) wire do_fadd = do_fadd_ns && !pipe_stall_rf;

(* keep = "true" *) wire do_fmul_ns = fpu_active && fpu_oper_rdy_rf && fpu_apply &&
                  !pipe_br_likely_nullify && fmul_res && !trap_issue_w &&
                  !raw_conf && !waw_fd && disp_ok &&
                  (fpu_mayt ? (!any_busy && !fadd_full && !fmul_full && !mt_or_pending)
                            : (!fmul_full && !mt_or_pending && fmul_sched_ok));
(* keep = "true" *) wire do_fmul = do_fmul_ns && !pipe_stall_rf;
(* keep = "true" *) wire do_fdiv_ns = fpu_active && fpu_oper_rdy_rf && fpu_apply &&
                  !pipe_br_likely_nullify && fdiv_res && !trap_issue_w &&
                  !raw_conf && !waw_fd && disp_ok &&
                  (fpu_mayt ? (!any_busy && !fadd_full && !fmul_full && !mt_or_pending)
                            : (fdiv_sched_ok && !mt_or_pending));
(* keep = "true" *) wire do_fdiv = do_fdiv_ns && !pipe_stall_rf;

reg d_dsp_q;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) d_dsp_q <= 1'b0;
    else        d_dsp_q <= (do_fadd || do_fmul || do_fdiv);
end
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        may_trap_inflight_q <= 1'b0;
        mayt_class_q <= 1'b0;
    end else begin
        mayt_class_q <= may_trap_now;
        if (d_dsp_q)
            may_trap_inflight_q <= mayt_class_q;
        else if (!any_busy && !fpe_pending) begin

            may_trap_inflight_q <= 1'b0;
        end
    end
end

wire compute_wait =
    rf_special && !trap_issue_w &&
    ((raw_conf || waw_fd) ||
     (fpu_mayt ? (any_busy || fadd_full || fmul_full || mt_or_pending)
                   : ((d_unit == 2'd1) ? (fadd_full || mt_or_pending || !fadd_sched_ok)
                       : (d_unit == 2'd2) ? (fmul_full || mt_or_pending || !fmul_sched_ok)
                                          : ((sch_fdiv_rem != 9'd0) ||
                                             !sch_fadd_idle2l || !sch_fmul_idle2l ||
                                             mt_or_pending))));
wire mov_wait     = (rf_mfc && raw_mov) || (rf_cfc && drain) || (rf_mtc && waw_fd);
wire ctc_wait     = rf_ctc && drain;
wire st_wait      = rf_st && raw_st;
wire bc_wait      = rf_bc && c_pend;

wire fpu_barrier  = mt_or_pending;
wire fpu_stallreq = fpu_active && !pipe_br_likely_nullify && (fpu_barrier ||
                    (fpu_apply && (compute_wait || mov_wait ||
                     ctc_wait || st_wait || bc_wait)));

// synopsys translate_off
wire dbg_pstall2 = pipe_stall_rf && !fpu_stallreq;
wire dbg_orig = (rf_special && !any_busy && !raw_conf && !waw_fd);
// synopsys translate_on

wire ctc_applied = iss && rf_ctc && !drain;
wire [5:0] ctcl_cause = ctc1_wdata[17:12];

wire ctcl_trap =
    ctcl_cause[5] ||
    (ctcl_cause[4] && ctc1_wdata[11]) ||
    (ctcl_cause[3] && ctc1_wdata[10]) ||
    (ctcl_cause[2] && ctc1_wdata[9])  ||
    (ctcl_cause[1] && ctc1_wdata[8])  ||
    (ctcl_cause[0] && ctc1_wdata[7]);

wire fpu_trap_issue = (iss && rf_special && (eta_bad ||
                                            (d_op_valid == 1'b0) || freg_bad));

reg [63:0] fpe_epc_q; reg fpe_bd_q;
reg [63:0] fpu_epc_q; reg fpu_bd_q;
reg  [1:0] fpu_seq_q;
reg  [1:0] fpe_seq_q;
wire trap_at_commit;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        fpe_pending <= 1'b0; fpe_epc_q <= 64'd0; fpe_bd_q <= 1'b0;
        fpu_epc_q <= 64'd0; fpu_bd_q <= 1'b0;
        fpu_seq_q <= 2'd0; fpe_seq_q <= 2'd0;
    end else begin

        if (do_fadd || do_fmul || do_fdiv) begin
            fpu_epc_q     <= alu_pc_rf;
            fpu_bd_q      <= in_delay_slot;
            fpu_seq_q     <= fpu_seq_q + 2'd1;
        end

        if (pipe_flush_rf) begin
            fpe_pending <= 1'b0;
        end else if (trap_at_commit) begin
            fpe_pending <= 1'b1;
            fpe_epc_q   <= fpu_epc_q;
            fpe_bd_q    <= fpu_bd_q;
            fpe_seq_q   <= fpu_seq_q;
        end
    end
end

wire reserved_fmt =
    (rf_rs == 5'd3)  || (rf_rs == 5'd7)  ||
    (rf_rs >= 5'd9   && rf_rs <= 5'd15) ||
    (rf_rs == 5'd18) || (rf_rs == 5'd19) ||
    (rf_rs >= 5'd22);
wire reserved_fmt_req = fpu_active && dec_fpu_family_rf &&
                        (rf_opcode == 6'd17) && reserved_fmt &&
                        !pipe_stall_rf && fpu_oper_rdy_rf &&
                        !pipe_br_likely_nullify;
reg        fpu_exc_issue_q;
reg [63:0] fpu_exc_epc_q;
reg        fpu_exc_bd_q;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        fpu_exc_issue_q <= 1'b0;
        fpu_exc_epc_q   <= 64'd0;
        fpu_exc_bd_q    <= 1'b0;
    end else begin
        fpu_exc_issue_q <= fpu_trap_issue || (ctc_applied && ctcl_trap) ||
                          reserved_fmt_req;
        fpu_exc_epc_q   <= alu_pc_rf;
        fpu_exc_bd_q    <= in_delay_slot;
    end
end
assign fpu_exc_req = fpu_exc_issue_q;
assign fpu_exc_epc = fpu_exc_epc_q;
assign fpu_exc_bd  = fpu_exc_bd_q;
assign fpu_fpe_req = fpe_pending;
assign fpu_fpe_epc = fpe_epc_q;
assign fpu_fpe_bd  = fpe_bd_q;
assign fpu_inflight = any_busy;

reg        mul_def_v, div_def_v;
reg [63:0] mul_def_res; reg [5:0] mul_def_cause; reg [4:0] mul_def_raw; reg mul_def_dbl;
reg        mul_def0;
reg [63:0] div_def_res; reg [5:0] div_def_cause; reg [4:0] div_def_raw; reg div_def_dbl;

wire add_req  = cmt_valid_fadd0 || cmt_valid_fadd1;
wire add0_sel = cmt_valid_fadd0;
wire mul_req  = cmt_valid_fmul0 || cmt_valid_fmul1 || mul_def_v;
wire mul0_sel = cmt_valid_fmul0;
wire div_req  = cmt_valid_fdiv || div_def_v;
wire mul_grant = mul_req && !add_req;
wire div_grant = div_req && !add_req && !mul_req;

wire [63:0] pa_wdata_add, pa_wdata_mul, pa_wdata_div;
wire [5:0]  pa_cause_add;
wire [4:0]  pa_raw_mul   = mul_def_v ? mul_def_raw :
                           (mul0_sel ? wf_mul0_raw : wf_mul1_raw);
wire [4:0]  pa_raw_div   = div_def_v ? div_def_raw : wf_div_raw;
wire        pa_dbl_mul   = mul_def_v ? mul_def_dbl :
                           (mul0_sel ? wf_mul0_dbl : wf_mul1_dbl);
wire        pa_dbl_div   = div_def_v ? div_def_dbl : wf_div_dbl;
wire [5:0]  pa_cause_mul = mul_def_v ? mul_def_cause :
                           (mul0_sel ? cmt_cause_fmul0 : cmt_cause_fmul1);
wire [5:0]  pa_cause_div = div_def_v ? div_def_cause : cmt_cause_fdiv;

wire add_cmp    = add0_sel ? wf_add0_cmp : wf_add1_cmp;
wire fadd_writes = add_req && !add_cmp;
wire pa_commit  = fadd_writes || mul_grant || div_grant;

wire [5:0] win_cause =
    add_req ? pa_cause_add :
    (mul_grant ? pa_cause_mul :
     (div_grant ? pa_cause_div : 6'd0));
assign trap_at_commit = (pa_commit || add_req) &&
    (win_cause[5] ||
     (win_cause[4] && fcsr_enables[4]) ||
     (win_cause[3] && fcsr_enables[3]) ||
     (win_cause[2] && fcsr_enables[2]) ||
     (win_cause[1] && fcsr_enables[1]) ||
     (win_cause[0] && fcsr_enables[0]));

always @(posedge clk or negedge rst_n) begin
    if (!rst_n)
        disp_ident_valid <= 1'b0;
    else if (pipe_flush_rf)
        disp_ident_valid <= 1'b0;
    else if (do_fadd || do_fmul || do_fdiv) begin
        disp_ident_valid <= 1'b1;
        disp_ident       <= rf_ident;
    end else if (rf_adv && !stall_d1) begin
        disp_ident_valid <= 1'b0;
    end
end
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) stall_d1 <= 1'b1;
    else        stall_d1 <= pipe_stall_rf;
end

wire lq_push = iss && rf_ld && (rf_ident != lq_last_ident);
wire lq_pop  = (lq_cnt != 3'd0) &&
               ( (lsu_load_wen_tc_d && lsu_load_wen_tc &&
                  (lsu_load_waddr_tc != lsu_load_waddr_d)) ||
                 (lsu_load_wen_tc_d && !lsu_load_wen_tc) );

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        lq_cnt <= 3'd0;
        lq0_v <= 1'b0; lq1_v <= 1'b0; lq2_v <= 1'b0; lq3_v <= 1'b0;
        lq0_raw <= 5'd0; lq1_raw <= 5'd0; lq2_raw <= 5'd0; lq3_raw <= 5'd0;
        lq0_lanes <= 2'b00; lq1_lanes <= 2'b00; lq2_lanes <= 2'b00; lq3_lanes <= 2'b00;
        lq_last_ident <= 32'd0;
        lsu_load_wen_tc_d <= 1'b0;
        lsu_load_waddr_d  <= 5'd0;
    end else begin

        if (lq_push) lq_last_ident <= rf_ident;
        else if (!rf_ld) lq_last_ident <= 32'd0;
        lsu_load_wen_tc_d <= lsu_load_wen_tc;
        lsu_load_waddr_d  <= lsu_load_waddr_tc;
        if (pipe_flush_rf) begin

            lq_cnt <= 3'd0;
            lq0_v <= 1'b0; lq1_v <= 1'b0; lq2_v <= 1'b0; lq3_v <= 1'b0;
            lq_last_ident <= 32'd0;
        end else begin

            if (lq_pop) begin
                lq0_v <= lq1_v;     lq0_raw <= lq1_raw;     lq0_lanes <= lq1_lanes;
                lq1_v <= lq2_v;     lq1_raw <= lq2_raw;     lq1_lanes <= lq2_lanes;
                lq2_v <= lq3_v;     lq2_raw <= lq3_raw;     lq2_lanes <= lq3_lanes;
                lq3_v <= 1'b0;
            end

            if (lq_push) begin
                case (lq_cnt - (lq_pop ? 3'd1 : 3'd0))
                    3'd0: begin lq0_v <= 1'b1; lq0_raw <= ld_raw; lq0_lanes <= ld_lanes; end
                    3'd1: begin lq1_v <= 1'b1; lq1_raw <= ld_raw; lq1_lanes <= ld_lanes; end
                    3'd2: begin lq2_v <= 1'b1; lq2_raw <= ld_raw; lq2_lanes <= ld_lanes; end
                    default: begin lq3_v <= 1'b1; lq3_raw <= ld_raw; lq3_lanes <= ld_lanes; end
                endcase
            end

            case ({lq_push, lq_pop})
                2'b10: lq_cnt <= lq_cnt + 3'd1;
                2'b01: lq_cnt <= lq_cnt - 3'd1;
                2'b11: lq_cnt <= lq_cnt;
                default: lq_cnt <= lq_cnt;
            endcase
        end
    end
end

reg [8:0] fadd_lat_w;
always @(*) begin
    case (d_op)
        5'd5:  fadd_lat_w = 9'd1;
        5'd3, 5'd4: fadd_lat_w = 9'd2;
        5'd6:  fadd_lat_w = 9'd3;
        5'd1, 5'd2, 5'd8: fadd_lat_w = 9'd4;
        5'd7: begin
            if (fmt[1]) fadd_lat_w = d_dfmt[0] ? (fmt[0] ? 9'd4 : 9'd5)
                                               : (fmt[0] ? 9'd7 : 9'd6);
            else if (d_dfmt[1]) fadd_lat_w = 9'd4;

            else fadd_lat_w = fmt[0] ? 9'd4 : 9'd2;
        end
        default: fadd_lat_w = 9'd4;
    endcase
end

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        wf_add0_v <= 1'b0; wf_add1_v <= 1'b0; wf_mul0_v <= 1'b0; wf_mul1_v <= 1'b0; wf_div_v <= 1'b0;
        wf_add0_rem <= 9'd0; wf_add1_rem <= 9'd0; wf_mul0_rem <= 9'd0; wf_mul1_rem <= 9'd0; wf_div_rem <= 9'd0;
        mul_def_v <= 1'b0; div_def_v <= 1'b0; mul_def0 <= 1'b0;
        po_v <= 1'b0; po_mul_v <= 1'b0;
    end else begin

        if (wf_add0_v) begin
            if (wf_add0_rem == 9'd1) begin
                if (add_req && add0_sel) wf_add0_v <= 1'b0;
            end else
                wf_add0_rem <= wf_add0_rem - 9'd1;
        end
        if (wf_add1_v) begin
            if (wf_add1_rem == 9'd1) begin
                if (add_req && !add0_sel) wf_add1_v <= 1'b0;
            end else
                wf_add1_rem <= wf_add1_rem - 9'd1;
        end
        if (wf_mul0_v) begin
            if (wf_mul0_rem == 9'd1) begin

                if (mul_grant && (mul0_sel || (mul_def_v && !mul_def0)))
                    wf_mul0_v <= 1'b0;
                else if (cmt_valid_fmul0) begin
                    mul_def_v <= 1'b1; mul_def0 <= 1'b0;
                    mul_def_res <= cmt_res_fmul0;
                    mul_def_cause <= cmt_cause_fmul0;
                    mul_def_raw <= wf_mul0_raw;
                    mul_def_dbl <= wf_mul0_dbl;
                end
            end else
                wf_mul0_rem <= wf_mul0_rem - 9'd1;
        end
        if (wf_mul1_v) begin
            if (wf_mul1_rem == 9'd1) begin
                if (mul_grant && (!mul0_sel || (mul_def_v && mul_def0)))
                    wf_mul1_v <= 1'b0;
                else if (cmt_valid_fmul1) begin
                    mul_def_v <= 1'b1; mul_def0 <= 1'b1;
                    mul_def_res <= cmt_res_fmul1;
                    mul_def_cause <= cmt_cause_fmul1;
                    mul_def_raw <= wf_mul1_raw;
                    mul_def_dbl <= wf_mul1_dbl;
                end
            end else
                wf_mul1_rem <= wf_mul1_rem - 9'd1;
        end
        if (wf_div_v) begin
            if (wf_div_rem == 9'd1) begin
                if (div_grant) wf_div_v <= 1'b0;
                else if (cmt_valid_fdiv) begin
                    div_def_v <= 1'b1;
                    div_def_res <= cmt_res_fdiv;
                    div_def_cause <= cmt_cause_fdiv;
                    div_def_raw <= wf_div_raw;
                    div_def_dbl <= wf_div_dbl;
                end
            end else
                wf_div_rem <= wf_div_rem - 9'd1;
        end

        if (mul_def_v && mul_grant) mul_def_v <= 1'b0;
        if (div_def_v && div_grant) div_def_v <= 1'b0;

        if (pipe_flush_rf) begin
            mul_def_v <= 1'b0;
            div_def_v <= 1'b0;
        end

        if (do_fadd) begin
            po_v <= 1'b1; po_raw <= fd_raw; po_lanes <= fd_lanes;
            po_cmp <= (d_op == 5'd6); po_dbl <= wr_dbl; po_lat <= fadd_lat_w;
        end
        if (slot_load_fadd0) begin
            wf_add0_v <= 1'b1;
            if (do_fadd) begin
                wf_add0_raw <= fd_raw; wf_add0_lanes <= fd_lanes;
                wf_add0_cmp <= (d_op == 5'd6); wf_add0_dbl <= wr_dbl;
                wf_add0_rem <= fadd_lat_w;
            end else begin
                wf_add0_raw <= po_raw; wf_add0_lanes <= po_lanes;
                wf_add0_cmp <= po_cmp; wf_add0_dbl <= po_dbl;
                wf_add0_rem <= po_lat;
            end
            po_v <= 1'b0;
        end
        if (slot_load_fadd1) begin
            wf_add1_v <= 1'b1;
            if (do_fadd) begin
                wf_add1_raw <= fd_raw; wf_add1_lanes <= fd_lanes;
                wf_add1_cmp <= (d_op == 5'd6); wf_add1_dbl <= wr_dbl;
                wf_add1_rem <= fadd_lat_w;
            end else begin
                wf_add1_raw <= po_raw; wf_add1_lanes <= po_lanes;
                wf_add1_cmp <= po_cmp; wf_add1_dbl <= po_dbl;
                wf_add1_rem <= po_lat;
            end
            po_v <= 1'b0;
        end
        if (do_fmul) begin
            po_mul_v <= 1'b1; po_mul_raw <= fd_raw; po_mul_lanes <= fd_lanes;
            po_mul_dbl <= wr_dbl;
            po_mul_rem <= fmt[0] ? 9'd8 : 9'd7;
        end

        if (slot_load_fmul0) begin
            wf_mul0_v <= 1'b1;
            if (do_fmul) begin
                wf_mul0_raw <= fd_raw; wf_mul0_lanes <= fd_lanes;
                wf_mul0_dbl <= wr_dbl;
                wf_mul0_rem <= fmt[0] ? 9'd8 : 9'd7;
            end else begin
                wf_mul0_raw <= po_mul_raw; wf_mul0_lanes <= po_mul_lanes;
                wf_mul0_dbl <= po_mul_dbl;
                wf_mul0_rem <= po_mul_rem;
            end
            po_mul_v <= 1'b0;
        end
        if (slot_load_fmul1) begin
            wf_mul1_v <= 1'b1;
            if (do_fmul) begin
                wf_mul1_raw <= fd_raw; wf_mul1_lanes <= fd_lanes;
                wf_mul1_dbl <= wr_dbl;
                wf_mul1_rem <= fmt[0] ? 9'd8 : 9'd7;
            end else begin
                wf_mul1_raw <= po_mul_raw; wf_mul1_lanes <= po_mul_lanes;
                wf_mul1_dbl <= po_mul_dbl;
                wf_mul1_rem <= po_mul_rem;
            end
            po_mul_v <= 1'b0;
        end
        if (do_fdiv) begin
            wf_div_v <= 1'b1; wf_div_raw <= fd_raw; wf_div_lanes <= fd_lanes;
            wf_div_dbl <= wr_dbl;
            wf_div_rem <= (d_op == 5'd2) ? (fmt[0] ? 9'd112 : 9'd54)
                                         : (fmt[0] ? 9'd36 : 9'd23);
        end
    end
end

assign fpu_stallreq_rf = fpu_stallreq;

assign pa_wdata_add = add0_sel ? cmt_res_fadd0  : cmt_res_fadd1;
assign pa_wdata_mul = mul_def_v ? mul_def_res :
                      (mul0_sel ? cmt_res_fmul0 : cmt_res_fmul1);
assign pa_wdata_div = div_def_v ? div_def_res : cmt_res_fdiv;
assign pa_cause_add = add0_sel ? cmt_cause_fadd0 : cmt_cause_fadd1;

assign fadd_issue_valid = do_fadd;
assign fadd_op       = d_op;
assign fadd_sfmt     = fmt;
assign fadd_dfmt     = d_dfmt;
assign fadd_ccond    = d_ccond;
assign fadd_rdir     = d_rdir;
assign fadd_op_valid = d_op_valid;
assign fadd_freg_bad = freg_bad;
assign fadd_rm       = fcsr_rm;
assign fadd_fs       = fcsr_fs;
assign fadd_u_en     = fcsr_enables[1];
assign fadd_i_en     = fcsr_enables[0];
assign fadd_a        = op_a_f;
assign fadd_b        = op_b_f;

assign fmul_issue_valid = do_fmul;
assign fmul_sfmt     = fmt;
assign fmul_op_valid = d_op_valid;
assign fmul_freg_bad = freg_bad;
assign fmul_rm       = fcsr_rm;
assign fmul_fs       = fcsr_fs;
assign fmul_u_en     = fcsr_enables[1];
assign fmul_i_en     = fcsr_enables[0];
assign fmul_a        = op_a_f;
assign fmul_b        = op_b_f;

assign fdiv_issue_valid = do_fdiv;
assign fdiv_op       = d_op;
assign fdiv_sfmt     = fmt;
assign fdiv_op_valid = d_op_valid;
assign fdiv_freg_bad = freg_bad;
assign fdiv_rm       = fcsr_rm;
assign fdiv_fs       = fcsr_fs;
assign fdiv_u_en     = fcsr_enables[1];
assign fdiv_i_en     = fcsr_enables[0];
assign fdiv_a        = op_a_f;
assign fdiv_b        = op_b_f;

assign rf_read_a     = special_uses_a;
assign rf_read_b     = special_uses_b;
assign rf_a_double   = a_double;
assign rf_b_double   = b_double;
assign rf_read_mov   = rf_mfc;
assign rf_mov_double = rf_dmfc;
assign rf_read_store = rf_st;
assign rf_store_double = rf_st && (rf_opcode == 6'd61);

assign pa_wen    = pa_commit && !trap_at_commit;

wire [4:0] pa_raw_add  = add0_sel ? wf_add0_raw : wf_add1_raw;
wire       pa_dbl_add  = add0_sel ? wf_add0_dbl : wf_add1_dbl;
assign pa_fd     = mul_grant ? pa_raw_mul : (div_grant ? pa_raw_div : pa_raw_add);
assign pa_double = mul_grant ? pa_dbl_mul : (div_grant ? pa_dbl_div : pa_dbl_add);
assign pa_wdata  = mul_grant ? pa_wdata_mul : (div_grant ? pa_wdata_div : pa_wdata_add);

assign mtc_wen    = iss && rf_mtc && !waw_fd;
assign mtc_fd     = rf_rd;
assign mtc_double = rf_dmtc;
assign mtc_wdata  = pipe_rs2data_rf;

assign ctc1_we    = ctc_applied;
assign ctc1_wdata = pipe_rs2data_rf;

assign fcsr_commit_we       = (pa_commit || add_req) && !trap_at_commit;
assign fcsr_commit_cause    = win_cause;
assign fcsr_commit_c_we     = add_req && (add0_sel ? cmt_c_we_fadd0 : cmt_c_we_fadd1) && !trap_at_commit;
assign fcsr_commit_c        = add0_sel ? cmt_c_fadd0 : cmt_c_fadd1;
assign fcsr_commit_flags_we = 1'b1;

wire [5:0] issue_cause_w = { eta_bad || (d_op_valid == 1'b0) || freg_bad,
                             5'd0 };
assign fcsr_trap_we    = fpu_trap_issue || trap_at_commit;
assign fcsr_trap_cause = trap_at_commit ? win_cause : issue_cause_w;

assign mov_we_rf    = iss && rf_mfc;
assign mov_is_cfc1  = iss && rf_cfc;
assign store_sel_rf = iss && rf_st;

endmodule
