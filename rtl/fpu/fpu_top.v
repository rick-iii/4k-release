// ============================================================================
// RICK-III 4k Processor Release
// RELEASE   : 0.1 (Pre-release)
// SOURCE    : rtl/fpu/fpu_top.v
// ============================================================================
`timescale 1ns / 1ps

module fpu_top (
    input  wire        clk,
    input  wire        rst_n,
    input  wire [31:0] cp0_status_rf,
    input  wire        pipe_stall_rf,
    input  wire        pipe_flush_rf,
    input  wire        pipe_br_likely_nullify,
    input  wire        fpu_oper_rdy_rf,

    input  wire        dec_fpu_family_rf,
    input  wire [5:0]  pipe_opcode_rf,
    input  wire [4:0]  pipe_rs_rf, pipe_rt_rf, pipe_rd_rf, pipe_sa_rf,
    input  wire [5:0]  pipe_funct_rf,

    input  wire [63:0] pipe_rs2data_rf,

    input  wire [63:0] alu_pc_rf,
    input  wire        in_delay_slot,

    input  wire        lsu_load_wen_tc,
    input  wire [4:0]  lsu_load_waddr_tc,
    input  wire [63:0] lsu_load_wdata_tc,
    input  wire        lsu_load_double_tc,

    output wire        fpu_stallreq_rf,
    output wire        fpu_exc_req,
    output wire [63:0] fpu_exc_epc,
    output wire        fpu_exc_bd,
    output wire        fpu_fpe_req,
    output wire [63:0] fpu_fpe_epc,
    output wire        fpu_fpe_bd,
    output wire        fpu_inflight,
    output wire        fpu_c_bit,
    output wire        fpu_mov_we_rf,
    output wire [63:0] fpu_mov_data_rf,
    output wire        fpu_store_sel_rf,
    output wire [63:0] fpu_store_data_rf
);

wire fpu_active = cp0_status_rf[29];

wire [31:0] fcr31_out, fcr0_out;
wire [1:0]  rm_out;
wire        fs_out, c_out;
wire [4:0]  enables_out, flags_out;
wire [5:0]  cause_out;

(* keep = "true" *) wire        fadd_iv, fadd_busy0, fadd_busy1, fadd_full;
wire        fadd_sl0, fadd_sl1;
wire        fadd_cmt_v0, fadd_cmt_v1, fadd_cmt_cwe0, fadd_cmt_cwe1;
wire        fadd_cmt_c0, fadd_cmt_c1;
wire [63:0] fadd_cmt_res0, fadd_cmt_res1;
wire [5:0]  fadd_cmt_cause0, fadd_cmt_cause1;
wire [4:0]  fadd_op;
wire [1:0]  fadd_sfmt, fadd_dfmt, fadd_rdir, fadd_rm;
wire [4:0]  fadd_ccond;
wire        fadd_opv, fadd_freg_bad, fadd_fs, fadd_u_en, fadd_i_en;
wire [63:0] fadd_a, fadd_b;

wire        fmul_iv, fmul_busy0, fmul_busy1, fmul_full;
wire        fmul_sl0, fmul_sl1;
wire        fmul_cmt_v0, fmul_cmt_v1, fmul_cmt_cwe, fmul_cmt_c;
wire [63:0] fmul_cmt_res0, fmul_cmt_res1;
wire [5:0]  fmul_cmt_cause0, fmul_cmt_cause1, fmul_trap;
wire [1:0]  fmul_sfmt, fmul_rm;
wire        fmul_opv, fmul_freg_bad, fmul_fs, fmul_u_en_w, fmul_i_en_w;
wire [63:0] fmul_a, fmul_b;

wire        fdiv_iv, fdiv_busy, fdiv_cmt_v, fdiv_cmt_cwe, fdiv_cmt_c;
wire [63:0] fdiv_cmt_res;
wire [5:0]  fdiv_cmt_cause, fdiv_trap;
wire [4:0]  fdiv_op;
wire [1:0]  fdiv_sfmt, fdiv_rm;
wire        fdiv_opv, fdiv_freg_bad, fdiv_fs, fdiv_u_en_w2, fdiv_i_en_w2;
wire [63:0] fdiv_a, fdiv_b;

wire        sch_fadd_idle2l, sch_fadd_cvt_sl_ex0;
wire        sch_fmul_idle2l, sch_fmul_newest_v, sch_fmul_newest_d;
wire [8:0]  sch_fmul_newest_rem;
wire [8:0]  sch_fdiv_rem;
wire        sch_fdiv_is_div, sch_fdiv_is_sqrt, sch_fdiv_dbl;

wire [63:0] op_a, op_b, mov_data_f, store_data_rf;
wire [4:0]  rd_a_raw, rd_b_raw, rd_m_raw, rd_s_raw;
wire [1:0]  rd_a_lanes, rd_b_lanes, rd_m_lanes, rd_s_lanes;

wire        rf_read_a, rf_read_b, rf_a_double, rf_b_double;
wire        rf_read_mov, rf_mov_double, rf_read_store, rf_store_double;
wire        pa_wen, pa_double, mtc_wen, mtc_double;
wire [4:0]  pa_fd, mtc_fd;
wire [63:0] pa_wdata, mtc_wdata;
wire        ctc1_we, fcsr_commit_we, fcsr_commit_c_we, fcsr_commit_c, fcsr_commit_flags_we;
wire        fcsr_trap_we; wire [5:0] fcsr_trap_cause;
wire        ctrl_fpu_exc;
wire        ctrl_trap_we; wire [5:0] ctrl_trap_cause;
wire [5:0]  fcsr_commit_cause;
wire [63:0] ctc1_wdata;
wire        mov_we_rf, mov_is_cfc1, store_sel_rf;

fpu_ctrl u_ctrl (
    .clk                (clk),
    .rst_n              (rst_n),
    .fpu_active         (fpu_active),
    .pipe_stall_rf      (pipe_stall_rf),
    .pipe_br_likely_nullify (pipe_br_likely_nullify),
    .fpu_oper_rdy_rf    (fpu_oper_rdy_rf),
    .rf_opcode          (pipe_opcode_rf),
    .rf_rs              (pipe_rs_rf),
    .rf_rt              (pipe_rt_rf),
    .rf_rd              (pipe_rd_rf),
    .rf_sa              (pipe_sa_rf),
    .rf_funct           (pipe_funct_rf),
    .dec_fpu_family_rf  (dec_fpu_family_rf),
    .cp0_status_rf      (cp0_status_rf),
    .fcsr_enables       (enables_out),
    .fcsr_rm            (rm_out),
    .fcsr_fs            (fs_out),
    .busy_fadd          (fadd_busy0 || fadd_busy1),
    .busy_fmul          (fmul_busy0 || fmul_busy1),
    .busy_fdiv          (fdiv_busy),
    .fadd_full          (fadd_full),
    .fmul_full          (fmul_full),
    .slot_load_fadd0    (fadd_sl0),
    .slot_load_fadd1    (fadd_sl1),
    .slot_load_fmul0    (fmul_sl0),
    .slot_load_fmul1    (fmul_sl1),
    .cmt_valid_fadd0    (fadd_cmt_v0),
    .cmt_valid_fadd1    (fadd_cmt_v1),
    .cmt_valid_fmul0    (fmul_cmt_v0),
    .cmt_valid_fmul1    (fmul_cmt_v1),
    .cmt_valid_fdiv     (fdiv_cmt_v),
    .cmt_res_fadd0      (fadd_cmt_res0),
    .cmt_res_fadd1      (fadd_cmt_res1),
    .cmt_res_fmul0      (fmul_cmt_res0),
    .cmt_res_fmul1      (fmul_cmt_res1),
    .cmt_res_fdiv       (fdiv_cmt_res),
    .cmt_cause_fadd0    (fadd_cmt_cause0),
    .cmt_cause_fadd1    (fadd_cmt_cause1),
    .cmt_cause_fmul0    (fmul_cmt_cause0),
    .cmt_cause_fmul1    (fmul_cmt_cause1),
    .cmt_cause_fdiv     (fdiv_cmt_cause),
    .cmt_c_we_fadd0     (fadd_cmt_cwe0),
    .cmt_c_we_fadd1     (fadd_cmt_cwe1),
    .cmt_c_fadd0        (fadd_cmt_c0),
    .cmt_c_fadd1        (fadd_cmt_c1),
    .sch_fadd_idle2l    (sch_fadd_idle2l),
    .sch_fadd_cvt_sl_ex0(sch_fadd_cvt_sl_ex0),
    .sch_fmul_idle2l    (sch_fmul_idle2l),
    .sch_fmul_newest_v  (sch_fmul_newest_v),
    .sch_fmul_newest_rem(sch_fmul_newest_rem),
    .sch_fmul_newest_d  (sch_fmul_newest_d),
    .sch_fdiv_rem       (sch_fdiv_rem),
    .sch_fdiv_is_div    (sch_fdiv_is_div),
    .sch_fdiv_is_sqrt   (sch_fdiv_is_sqrt),
    .sch_fdiv_dbl       (sch_fdiv_dbl),
    .op_a_f             (op_a),
    .op_b_f             (op_b),
    .rd_a_raw           (rd_a_raw),
    .rd_b_raw           (rd_b_raw),
    .rd_m_raw           (rd_m_raw),
    .rd_s_raw           (rd_s_raw),
    .rd_a_lanes         (rd_a_lanes),
    .rd_b_lanes         (rd_b_lanes),
    .rd_m_lanes         (rd_m_lanes),
    .rd_s_lanes         (rd_s_lanes),
    .lsu_load_wen_tc    (lsu_load_wen_tc),
    .lsu_load_waddr_tc  (lsu_load_waddr_tc),
    .lsu_load_double_tc (lsu_load_double_tc),
    .pipe_rs2data_rf    (pipe_rs2data_rf),
    .alu_pc_rf          (alu_pc_rf),
    .in_delay_slot      (in_delay_slot),
    .pipe_flush_rf      (pipe_flush_rf),
    .fpu_stallreq_rf    (fpu_stallreq_rf),
    .fpu_exc_req        (ctrl_fpu_exc),
    .fpu_exc_epc        (fpu_exc_epc),
    .fpu_exc_bd         (fpu_exc_bd),
    .fpu_fpe_req        (fpu_fpe_req),
    .fpu_fpe_epc        (fpu_fpe_epc),
    .fpu_fpe_bd         (fpu_fpe_bd),
    .fpu_inflight       (fpu_inflight),
    .fadd_issue_valid   (fadd_iv),
    .fadd_op            (fadd_op),
    .fadd_sfmt          (fadd_sfmt),
    .fadd_dfmt          (fadd_dfmt),
    .fadd_ccond         (fadd_ccond),
    .fadd_rdir          (fadd_rdir),
    .fadd_op_valid      (fadd_opv),
    .fadd_freg_bad      (fadd_freg_bad),
    .fadd_rm            (fadd_rm),
    .fadd_fs            (fadd_fs),
    .fadd_u_en          (fadd_u_en),
    .fadd_i_en          (fadd_i_en),
    .fadd_a             (fadd_a),
    .fadd_b             (fadd_b),
    .fmul_issue_valid   (fmul_iv),
    .fmul_sfmt          (fmul_sfmt),
    .fmul_op_valid      (fmul_opv),
    .fmul_freg_bad      (fmul_freg_bad),
    .fmul_rm            (fmul_rm),
    .fmul_fs            (fmul_fs),
    .fmul_u_en          (fmul_u_en_w),
    .fmul_i_en          (fmul_i_en_w),
    .fmul_a             (fmul_a),
    .fmul_b             (fmul_b),
    .fdiv_issue_valid   (fdiv_iv),
    .fdiv_op            (fdiv_op),
    .fdiv_sfmt          (fdiv_sfmt),
    .fdiv_op_valid      (fdiv_opv),
    .fdiv_freg_bad      (fdiv_freg_bad),
    .fdiv_rm            (fdiv_rm),
    .fdiv_fs            (fdiv_fs),
    .fdiv_u_en          (fdiv_u_en_w2),
    .fdiv_i_en          (fdiv_i_en_w2),
    .fdiv_a             (fdiv_a),
    .fdiv_b             (fdiv_b),
    .rf_read_a          (rf_read_a),
    .rf_read_b          (rf_read_b),
    .rf_a_double        (rf_a_double),
    .rf_b_double        (rf_b_double),
    .rf_read_mov        (rf_read_mov),
    .rf_mov_double      (rf_mov_double),
    .rf_read_store      (rf_read_store),
    .rf_store_double    (rf_store_double),
    .pa_wen             (pa_wen),
    .pa_fd              (pa_fd),
    .pa_double          (pa_double),
    .pa_wdata           (pa_wdata),
    .mtc_wen            (mtc_wen),
    .mtc_fd             (mtc_fd),
    .mtc_double         (mtc_double),
    .mtc_wdata          (mtc_wdata),
    .ctc1_we            (ctc1_we),
    .ctc1_wdata         (ctc1_wdata),
    .fcsr_commit_we     (fcsr_commit_we),
    .fcsr_commit_cause  (fcsr_commit_cause),
    .fcsr_commit_c_we   (fcsr_commit_c_we),
    .fcsr_commit_c      (fcsr_commit_c),
    .fcsr_commit_flags_we (fcsr_commit_flags_we),
    .fcsr_trap_we       (ctrl_trap_we),
    .fcsr_trap_cause    (ctrl_trap_cause),
    .mov_we_rf          (mov_we_rf),
    .mov_is_cfc1        (mov_is_cfc1),
    .store_sel_rf       (store_sel_rf)
);

fpu_dwf u_dwf (
    .clk                (clk),
    .rst_n              (rst_n),
    .fpu_active         (fpu_active),
    .fr_mode            (cp0_status_rf[26]),
    .rf_read_a          (rf_read_a),
    .rf_read_b          (rf_read_b),
    .rf_a_double        (rf_a_double),
    .rf_b_double        (rf_b_double),
    .rf_fs              (pipe_rd_rf),
    .rf_ft              (pipe_rt_rf),
    .rf_read_mov        (rf_read_mov),
    .rf_mov_double      (rf_mov_double),
    .rf_read_store      (rf_read_store),
    .rf_store_double    (rf_store_double),
    .pa_wen             (pa_wen),
    .pa_fd              (pa_fd),
    .pa_double          (pa_double),
    .pa_wdata           (pa_wdata),
    .mtc_wen            (mtc_wen),
    .mtc_fd             (mtc_fd),
    .mtc_double         (mtc_double),
    .mtc_wdata          (mtc_wdata),
    .load_wen           (lsu_load_wen_tc),
    .load_fs            (lsu_load_waddr_tc),
    .load_double        (lsu_load_double_tc),
    .load_wdata         (lsu_load_wdata_tc),
    .op_a               (op_a),
    .op_b               (op_b),
    .mov_data           (mov_data_f),
    .store_data_rf      (store_data_rf),
    .rd_a_raw           (rd_a_raw),
    .rd_a_lanes         (rd_a_lanes),
    .rd_b_raw           (rd_b_raw),
    .rd_b_lanes         (rd_b_lanes),
    .rd_m_raw           (rd_m_raw),
    .rd_m_lanes         (rd_m_lanes),
    .rd_s_raw           (rd_s_raw),
    .rd_s_lanes         (rd_s_lanes)
);

wire reserved_fmt =
    (pipe_rs_rf == 5'd3)  || (pipe_rs_rf == 5'd7)  ||
    (pipe_rs_rf >= 5'd9   && pipe_rs_rf <= 5'd15) ||
    (pipe_rs_rf == 5'd18) || (pipe_rs_rf == 5'd19) ||
    (pipe_rs_rf >= 5'd22);
wire reserved_fmt_exc = fpu_active && dec_fpu_family_rf &&
                        (pipe_opcode_rf == 6'd17) && reserved_fmt &&
                        !pipe_stall_rf && fpu_oper_rdy_rf &&
                        !pipe_br_likely_nullify;

assign fpu_exc_req     = ctrl_fpu_exc;
assign fcsr_trap_we    = ctrl_trap_we | reserved_fmt_exc;
assign fcsr_trap_cause = reserved_fmt_exc ? 6'h20 : ctrl_trap_cause;

fpu_fcsr u_fcsr (
    .clk                (clk),
    .rst_n              (rst_n),
    .ctc1_we            (ctc1_we),
    .ctc1_wdata         (ctc1_wdata[31:0]),
    .commit_we          (fcsr_commit_we),
    .commit_cause       (fcsr_commit_cause),
    .commit_c_we        (fcsr_commit_c_we),
    .commit_c           (fcsr_commit_c),
    .commit_flags_we    (fcsr_commit_flags_we),
    .fpu_trap_we        (fcsr_trap_we),
    .fpu_trap_cause     (fcsr_trap_cause),
    .fcr31_out          (fcr31_out),
    .fcr0_out           (fcr0_out),
    .rm_out             (rm_out),
    .fs_out             (fs_out),
    .c_out              (c_out),
    .enables_out        (enables_out),
    .flags_out          (flags_out),
    .cause_out          (cause_out)
);

fpu_fadd u_fadd (
    .clk           (clk),
    .rst_n         (rst_n),
    .fpu_active    (fpu_active),
    .issue_valid   (fadd_iv),
    .i_op          (fadd_op),
    .i_sfmt        (fadd_sfmt),
    .i_dfmt        (fadd_dfmt),
    .i_ccond       (fadd_ccond),
    .i_rdir        (fadd_rdir),
    .i_rm          (fadd_rm),
    .i_fs          (fadd_fs),
    .i_u_en        (fadd_u_en),
    .i_i_en        (fadd_i_en),
    .i_op_valid    (fadd_opv),
    .i_freg_bad    (fadd_freg_bad),
    .i_a           (fadd_a),
    .i_b           (fadd_b),
    .busy0         (fadd_busy0),
    .busy1         (fadd_busy1),
    .fadd_full     (fadd_full),
    .slot_load0    (fadd_sl0),
    .slot_load1    (fadd_sl1),
    .commit_valid0 (fadd_cmt_v0),
    .commit_valid1 (fadd_cmt_v1),
    .commit_res0   (fadd_cmt_res0),
    .commit_res1   (fadd_cmt_res1),
    .commit_cause0 (fadd_cmt_cause0),
    .commit_cause1 (fadd_cmt_cause1),
    .commit_c_we0  (fadd_cmt_cwe0),
    .commit_c_we1  (fadd_cmt_cwe1),
    .commit_c0     (fadd_cmt_c0),
    .commit_c1     (fadd_cmt_c1),
    .sch_fadd_idle2l     (sch_fadd_idle2l),
    .sch_fadd_cvt_sl_ex0 (sch_fadd_cvt_sl_ex0)
);

fpu_fmul u_fmul (
    .clk           (clk),
    .rst_n         (rst_n),
    .fpu_active    (fpu_active),
    .issue_valid   (fmul_iv),
    .i_sfmt        (fmul_sfmt),
    .i_rm          (fmul_rm),
    .i_fs          (fmul_fs),
    .i_u_en        (fmul_u_en_w),
    .i_i_en        (fmul_i_en_w),
    .i_op_valid    (fmul_opv),
    .i_freg_bad    (fmul_freg_bad),
    .i_a           (fmul_a),
    .i_b           (fmul_b),
    .busy0         (fmul_busy0),
    .busy1         (fmul_busy1),
    .fmul_full     (fmul_full),
    .slot_load0    (fmul_sl0),
    .slot_load1    (fmul_sl1),
    .commit_valid0 (fmul_cmt_v0),
    .commit_valid1 (fmul_cmt_v1),
    .commit_res0   (fmul_cmt_res0),
    .commit_res1   (fmul_cmt_res1),
    .commit_cause0 (fmul_cmt_cause0),
    .commit_cause1 (fmul_cmt_cause1),
    .commit_c_we   (fmul_cmt_cwe),
    .commit_c      (fmul_cmt_c),
    .trap_calc     (fmul_trap),
    .sch_fmul_idle2l     (sch_fmul_idle2l),
    .sch_fmul_newest_v   (sch_fmul_newest_v),
    .sch_fmul_newest_rem (sch_fmul_newest_rem),
    .sch_fmul_newest_d   (sch_fmul_newest_d)
);

fpu_fdiv u_fdiv (
    .clk           (clk),
    .rst_n         (rst_n),
    .fpu_active    (fpu_active),
    .issue_valid   (fdiv_iv),
    .i_op          (fdiv_op),
    .i_sfmt        (fdiv_sfmt),
    .i_rm          (fdiv_rm),
    .i_fs          (fdiv_fs),
    .i_u_en        (fdiv_u_en_w2),
    .i_i_en        (fdiv_i_en_w2),
    .i_op_valid    (fdiv_opv),
    .i_freg_bad    (fdiv_freg_bad),
    .i_a           (fdiv_a),
    .i_b           (fdiv_b),
    .busy          (fdiv_busy),
    .commit_valid  (fdiv_cmt_v),
    .commit_res    (fdiv_cmt_res),
    .commit_cause  (fdiv_cmt_cause),
    .commit_c_we   (fdiv_cmt_cwe),
    .commit_c      (fdiv_cmt_c),
    .trap_calc     (fdiv_trap),
    .sch_fdiv_rem       (sch_fdiv_rem),
    .sch_fdiv_is_div    (sch_fdiv_is_div),
    .sch_fdiv_is_sqrt   (sch_fdiv_is_sqrt),
    .sch_fdiv_dbl       (sch_fdiv_dbl)
);

assign fpu_c_bit = c_out;

assign fpu_mov_data_rf = mov_is_cfc1 ?
                         (pipe_rd_rf == 5'd31 ? {32'b0, fcr31_out} :
                          pipe_rd_rf == 5'd0  ? {32'b0, fcr0_out } : 64'd0) :
                         mov_data_f;
assign fpu_mov_we_rf    = mov_we_rf;
assign fpu_store_sel_rf = store_sel_rf;
assign fpu_store_data_rf = store_data_rf;

endmodule
