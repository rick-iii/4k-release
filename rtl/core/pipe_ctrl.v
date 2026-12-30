// ============================================================================
// RICK-III 4k Processor Release
// RELEASE   : 0.1 (Pre-release)
// SOURCE    : rtl/core/pipe_ctrl.v
// ============================================================================
module pipe_ctrl (
    input  wire                     clk,
    input  wire                     rst_n,

    input  wire                     alu_branch_taken_ex,
    input  wire [63:0]              alu_branch_target_ex,
    input  wire [63:0]              alu_branch_pc_ex,
    input  wire [63:0]              ifu_pc_if,
    input  wire [63:0]              alu_pc_rf,

    input  wire [4:0]               pipe_rs1addr_rf,
    input  wire [4:0]               pipe_rs2addr_rf,
    input  wire [63:0]              regfile_rs1data_rf,
    input  wire [63:0]              regfile_rs2data_rf,

    input  wire [63:0]              alu_result_ex,
    input  wire [4:0]               alu_rd_ex,
    input  wire                     alu_regwrite_ex,
    input  wire [63:0]              mdu_lo_ex,
    input  wire [63:0]              mdu_hi_ex,
    input  wire [4:0]               mdu_rd_ex,
    input  wire                     mdu_regwrite_ex,

    output wire [63:0]              mdu_wb_result_ex,
    output wire [4:0]               mdu_wb_rd_ex,
    output wire                     mdu_wb_regwrite_ex,

    input  wire [63:0]              lsu_load_data_tc,
    input  wire [4:0]               lsu_rt_tc,
    input  wire                     lsu_load_tc,

    input  wire                     lsu_load_ds,
    input  wire                     lsu_load_ds_unalign,
    input  wire [4:0]               lsu_load_rt_ds,
    input  wire [63:0]              lsu_load_data_ds,

    input  wire [63:0]              lsu_pc_tc,

    input  wire                     lsu_fpu_load_tc,

    input  wire                     fpu_stallreq_rf,
    input  wire                     fpu_store_sel_rf,
    input  wire [63:0]              fpu_store_data_rf,

    input  wire                     exc_exc_rf,
    input  wire [4:0]               exc_exc_code_rf,
    input  wire                     exc_tlb_invalid_rf,

    input  wire [2:0]               tlb_c_if,

    input wire                      dec_is_cp0_wr_rf,
    input wire                      dec_is_cp0_rd_rf,
    input wire                      dec_is_eret_rf,
    input wire                      dec_is_64bit_comb_rf,
    input wire                      dec_is_cop0_comb_rf,
    input wire                      dec_is_cop_comb_rf,
    input wire                      dec_is_branch_likely_rf,
    input wire                      dec_is_fpu_ld_rf,
 input wire                      dec_is_tlbr_rf,
 input wire                      dec_is_tlbp_rf,
 input wire                      dec_is_tlbwr_rf,
 input wire                      dec_is_tlbwi_rf,
    input wire                      dec_is_sync_rf,
    input wire [4:0]                dec_rd_rf,

    input wire                      dec_is_load_rf,
    input wire                      dec_is_store_rf,
    input wire                      dec_is_ldl_rf,
    input wire                      dec_is_ldr_rf,
    input wire                      dec_is_sdl_rf,
    input wire                      dec_is_sdr_rf,
    input wire                      dec_is_lwl_rf,
    input wire                      dec_is_lwr_rf,
    input wire                      dec_is_swl_rf,
    input wire                      dec_is_swr_rf,
    input wire                      dec_is_ll_rf,
    input wire                      dec_is_sc_rf,
    input wire                      dec_is_cache_rf,
    input wire [2:0]                dec_cache_op_rf,
    input wire                      dec_cache_is_d_rf,
    input wire                      dec_cache_is_sec_rf,
    input wire [4:0]                dec_rt_rf,
    input wire [1:0]                dec_mem_size_rf,
    input wire                      dec_mem_signed_rf,
    input wire [31:0]               dec_instr_rf,

    input  wire [2:0]               cp0_config_k0_rf,
    input  wire                     cp0_config_be_rf,
    input  wire [63:0]              cp0_watchlo_rf,
    input  wire [31:0]              cp0_watchhi_rf,
    input  wire [63:0]              cp0_epc_rf,
    input  wire [63:0]              cp0_error_epc_rf,
    input  wire [31:0]              cp0_status_rf,
    input  wire [31:0]              cp0_status_eff_rf,
    input  wire                     cp0_ll_bit,
    input  wire [63:0]              cp0_taglo_rf,
    output wire [63:0]              ctrl_cache_taglo_wr,

    input wire [63:0]               lsu_alu_result_tc,
    input wire [4:0]                lsu_alu_rd_tc,
    input wire                      lsu_alu_regwrite_tc,

    input wire [63:0]               lsu_mdu_lo_tc,
    input wire [63:0]               lsu_mdu_hi_tc,
    input wire [4:0]                lsu_mdu_rd_tc,
    input wire                      lsu_mdu_regwrite_tc,

    input  wire                     ifu_stallreq_if,

    input  wire                     ifu_is_capture_en,
    input  wire [7:0]               alu_inst_tag_ex,
    input  wire                     ifu_flushreq_is,

    input  wire                     ctrl_if_exc_ready,

    input  wire                     ctrl_dec_exc_drain,

    input  wire                     ctrl_dec_exc_hold2,

    input  wire                     ctrl_adel_hold_ex,
    input  wire                     lsu_stallreq_df,
    input  wire                     lsu_dcache_req_df,
    input  wire                     cacheop_ready,
    input  wire                     lsu_stallreq_tc,
    input  wire                     lsu_flushreq_df,
    input  wire                     alu_flushreq_ex,
    input  wire                     mdu_stallreq_ex,
    input  wire                     mdu_slipreq_rf,
    input  wire                     mdu_prod_pending,

    input  wire                     bus_store_in_flight,

    input  wire                     cp0_int_pending,

    input  wire                     ctrl_int_pend_hold,

    output wire                     ctrl_tail_busy,

    output wire                     ctrl_tail_older_busy,

    output wire                     ctrl_front_caught_up,

    output wire                     ctrl_rf_capt_target,
    output wire                     ctrl_rf_unissued,
    output wire                     ctrl_br_redirect_pending,
    output wire [63:0]              ctrl_br_pending_target,
    output wire                     ctrl_br_defer_pending,
    output wire [63:0]              ctrl_br_defer_pc,

    output wire                     ctrl_ll_sc_in_window,

    output wire                     ctrl_stall_if,
    output wire                     ctrl_stall_is,
    output wire                     ctrl_stall_rf,
    output wire                     ctrl_stall_ex,
    output wire                     ctrl_stall_df,
    output wire                     ctrl_stall_ds,
    output wire                     ctrl_stall_tc,

    output wire                     mdu_oper_rdy_rf,

    output wire                     ctrl_flush_if,
    output wire                     ctrl_flush_is,
    output wire                     ctrl_flush_rf,
    output wire                     ctrl_flush_ex,
    output wire                     ctrl_flush_df,
    output wire                     ctrl_flush_ds,
    output wire                     ctrl_flush_tc,

    output reg  [63:0]              ctrl_pc_if,
    output wire                     ctrl_br_likely_nullify,
    output wire                     ctrl_icache_bypass_rf,
    output wire                     ctrl_dcache_bypass_rf,
    output wire                     ctrl_tlb_bypass_rf,
    output wire                     ctrl_endian_be_rf,
    output wire                     ctrl_endian_swap_en_rf,
    output wire [63:0]              ctrl_watchlo_rf,
    output wire [31:0]              ctrl_watchhi_rf,

    output wire [63:0]              ctrl_rs1data_rf,
    output wire [63:0]              ctrl_rs2data_rf,

    output wire    [63:0]              ctrl_wb_data_tc,
    output wire [4:0]               ctrl_wb_waddr_tc,
    output wire                     ctrl_wb_we_tc,
    output wire                     ctrl_cp0_wr_tc,
    output wire [4:0]               ctrl_cp0_waddr_tc,
    output wire [63:0]              ctrl_cp0_wdata_tc,

    output wire                     ctrl_cp0_status_wr_inflight,

    output wire                     ctrl_cp0_fwd_wr_ex,
    output wire [4:0]               ctrl_cp0_fwd_addr_ex,
    output wire [63:0]              ctrl_cp0_fwd_data_ex,
    output wire                     ctrl_cp0_fwd_wr_df,
    output wire [4:0]               ctrl_cp0_fwd_addr_df,
    output wire [63:0]              ctrl_cp0_fwd_data_df,
    output wire                     ctrl_cp0_fwd_wr_ds,
    output wire [4:0]               ctrl_cp0_fwd_addr_ds,
    output wire [63:0]              ctrl_cp0_fwd_data_ds,
    output wire                     ctrl_cp0_fwd_wr_tc,
    output wire [4:0]               ctrl_cp0_fwd_addr_tc,
    output wire [63:0]              ctrl_cp0_fwd_data_tc,
    output wire                     ctrl_eret_tc,
    output wire                     ctrl_eret_ex,
    output wire                     ctrl_tail_vld_tc,
    output wire                     ctrl_tlbr_tc,
    output wire                     ctrl_tlbp_tc,
    output wire                     ctrl_tlbwr_tc,
    output wire                     ctrl_tlbwi_tc,
    output wire                     ctrl_pipe_ll_tc,
    output wire                     ctrl_pipe_sc_tc,

    output wire                     ctrl_cache_req_df,
    output wire                     ctrl_cache_tlb_lookup_df,
    output wire                     ctrl_cache_conflict_df,
    output wire                     ctrl_is_cache_ex,
    output wire [2:0]               ctrl_cache_op_df,
    output wire                     ctrl_cache_is_d_df,
    output wire                     ctrl_cache_idx_inv,
    output wire                     ctrl_cache_idx_sttag,
    output wire                     ctrl_cache_idx_ldtag,
    output wire                     ctrl_cache_hit_inv,
    output wire                     ctrl_cache_stall,
    input  wire                     cacheop_wb_busy,
    input  wire                     icache_fill_busy,
    input  wire                     dcache_refill_busy,

    output wire                     ctrl_is_load_ex,
    output wire                     ctrl_is_store_ex,
    output wire                     ctrl_is_fpu_ld_ex,

    output wire                     ctrl_sc_store_ok_ds,
    output wire                     ctrl_is_ldl_ex,
    output wire                     ctrl_is_ldr_ex,
    output wire                     ctrl_is_sdl_ex,
    output wire                     ctrl_is_sdr_ex,
    output wire                     ctrl_is_lwl_ex,
    output wire                     ctrl_is_lwr_ex,
    output wire                     ctrl_is_swl_ex,
    output wire                     ctrl_is_swr_ex,
    output wire [4:0]               ctrl_rt_ex,
    output wire [1:0]               ctrl_mem_size_ex,
    output wire                     ctrl_mem_signed_ex,
    output wire                     ctrl_endian_be_ex,
    output wire                     ctrl_endian_swap_en_ex,
    output wire [63:0]              ctrl_watchlo_ex,
    output wire [31:0]              ctrl_watchhi_ex,
    output wire                     ctrl_dcache_bypass_ex,
    output wire                     ctrl_tlb_bypass_ex,
    output wire [63:0]              ctrl_rs2data_ex,
    output wire                     ctrl_reexec_ex,
    output wire                     ctrl_reexec_rf,
    output wire                     ctrl_reexec_same_rf,
    output wire                     ctrl_memop_rep_ex,
    output wire [7:0]               ctrl_rf_inst_tag
);

reg eret_ex_q;
reg ctrl_br_likely_ex_q;

reg        is_ll_df_q,  is_sc_df_q;
reg [4:0]  sc_rt_df_q;
reg        is_ll_ds_q,  is_sc_ds_q;
reg [4:0]  sc_rt_ds_q;
reg        is_ll_tc_q,  is_sc_tc_q;
reg [4:0]  sc_rt_tc_q;

reg        ctrl_is_cache_df_q;
reg [2:0]  ctrl_cache_op_df_q;
reg        ctrl_cache_is_d_df_q;
reg        ctrl_cache_is_sec_df_q;
reg        ctrl_cache_done_q;
wire       ctrl_cache_dcache_conflict;

reg tlbr_ex_q, tlbr_df_q, tlbr_ds_q, tlbr_tc_q;
reg tlbp_ex_q, tlbp_df_q, tlbp_ds_q, tlbp_tc_q;
reg tlbwr_ex_q, tlbwr_df_q, tlbwr_ds_q;
reg tlbwi_ex_q, tlbwi_df_q, tlbwi_ds_q;

wire tlbw_barrier_rq;

reg sync_ex_q, sync_df_q, sync_ds_q, sync_tc_q;

reg        ctrl_is_load_ex_q;
reg        ctrl_is_fpu_ld_ex_q;
reg        ctrl_is_ll_ex_q;
reg        ctrl_is_sc_ex_q;
reg [4:0]  ctrl_rt_ex_q;

reg ctrl_reexec_ex_q;

reg [31:0] ex_track_instr;
reg [31:0] prev_instr_rf;

reg [31:0] ctrl_instr_ex_q;
wire is_reexec_rf;
reg  [7:0] rf_tag_q;

reg        load_use_df_q;
reg [4:0]  load_use_rt_df_q;
reg [7:0]  load_use_tag_df_q;
reg        load_use_ds_q;
reg [4:0]  load_use_rt_ds_q;
reg [7:0]  load_use_tag_ds_q;
reg        load_use_tc_q;
reg [4:0]  load_use_rt_tc_q;
reg [7:0]  load_use_tag_tc_q;

wire ex_writer_rs1, ex_writer_rs2;
wire df_writer_rs1, df_writer_rs2, ds_writer_rs1, ds_writer_rs2;

reg        br_likely_pending_q;
reg [63:0] br_likely_target_q;

reg [63:0] br_defer_pc_q;

 reg        br_likely_taken_sticky_q;
 wire       br_likely_taken = alu_branch_taken_ex && ctrl_br_likely_ex_q;

  wire branch_delay_in_is  = (ifu_pc_if == (alu_branch_pc_ex + 64'd4)) &&
                             (alu_pc_rf != (alu_branch_pc_ex + 64'd4));
  wire branch_delay_in_pipe = branch_delay_in_is ||
                              (alu_pc_rf == (alu_branch_pc_ex + 64'd4));
  wire       branch_need_defer = alu_branch_taken_ex && !ctrl_adel_hold_ex &&
      !branch_delay_in_pipe &&
      (ctrl_pc_if <= (alu_branch_pc_ex + 64'd4));
  wire       br_likely_delay_slot_fetched = br_likely_pending_q &&
      !ctrl_stall_is && !ctrl_flush_is;

wire delay_slot_hold_rf;
wire dslot_pc_match;
wire delay_slot_haz_other;
wire flush_branch_base;
(* keep = "true" *) wire flush_rf_x;

wire flush_exception_tc = exc_exc_rf;

assign flush_branch_base = alu_branch_taken_ex && !(branch_need_defer || br_likely_pending_q) &&
    !branch_delay_in_is && !ctrl_adel_hold_ex;
assign flush_branch_ex   = flush_branch_base && !delay_slot_hold_rf;
wire flush_eret_ex      = eret_ex_q;
wire flush_dtlb_df      = lsu_flushreq_df;
wire flush_itlb_is      = ifu_flushreq_is && ctrl_if_exc_ready;

wire flush_start_tc = flush_exception_tc;
wire flush_start_ex = flush_eret_ex;
wire flush_start_df = flush_dtlb_df;
wire flush_start_is = flush_itlb_is || flush_branch_ex;

assign ctrl_flush_tc = (flush_start_tc == 1'b1);
assign ctrl_flush_ds = ctrl_flush_tc;
assign ctrl_flush_df = (ctrl_flush_ds == 1'b1) || (flush_start_df == 1'b1);
assign ctrl_flush_ex = (ctrl_flush_df == 1'b1) || (flush_start_ex == 1'b1);

assign ctrl_br_likely_nullify =
    ctrl_br_likely_ex_q && !alu_branch_taken_ex && !br_likely_pending_q &&
    !br_likely_taken && !br_likely_taken_sticky_q;

assign flush_rf_x = (flush_exception_tc == 1'b1) || (flush_dtlb_df == 1'b1) ||
                    (flush_eret_ex == 1'b1) || (ctrl_br_likely_nullify == 1'b1);
assign ctrl_flush_rf = (flush_rf_x == 1'b1) || (flush_branch_ex == 1'b1);
assign ctrl_flush_is = (ctrl_flush_rf == 1'b1) || (flush_start_is == 1'b1);
assign ctrl_flush_if = ctrl_flush_is;

wire flush_rf_nx = (flush_start_df == 1'b1) || (flush_start_ex == 1'b1) ||
                   (flush_branch_ex == 1'b1) || (ctrl_br_likely_nullify == 1'b1);

wire sync_drain_stall_tc = sync_tc_q && bus_store_in_flight;

assign ctrl_stall_tc = (lsu_stallreq_tc == 1'b1) || (sync_drain_stall_tc == 1'b1);

assign ctrl_stall_ds = ((ctrl_stall_tc == 1'b1) || (dcache_refill_busy == 1'b1)) && (ctrl_flush_ds == 1'b0);

assign ctrl_cache_dcache_conflict = ctrl_is_cache_df_q && !ctrl_cache_is_sec_df_q &&
                                    ctrl_cache_is_d_df_q && lsu_dcache_req_df;

wire cacheop_setup_wait = ctrl_is_cache_df_q && !ctrl_cache_is_sec_df_q && !cacheop_ready;
assign ctrl_stall_df = ((ctrl_stall_ds == 1'b1) || (lsu_stallreq_df == 1'b1) || (cacheop_wb_busy == 1'b1) || (icache_fill_busy == 1'b1) || (dcache_refill_busy == 1'b1) || ctrl_cache_dcache_conflict || cacheop_setup_wait) && (ctrl_flush_df == 1'b0);
assign ctrl_stall_ex = ((ctrl_stall_df == 1'b1) || (mdu_stallreq_ex == 1'b1) || (ctrl_adel_hold_ex == 1'b1)) && (ctrl_flush_ex == 1'b0);
assign ctrl_stall_is = ((ctrl_stall_rf == 1'b1) || (ifu_stallreq_if == 1'b1) || (tlbw_barrier_rq == 1'b1)) && (ctrl_flush_is == 1'b0);

assign ctrl_stall_if = ctrl_stall_is;

wire stall_tc_nx = (lsu_stallreq_tc == 1'b1) || (sync_drain_stall_tc == 1'b1);
wire stall_ds_nx = (stall_tc_nx == 1'b1) || (dcache_refill_busy == 1'b1);

wire stall_df_nx = (stall_tc_nx == 1'b1) || (lsu_stallreq_df == 1'b1) ||
                   (cacheop_wb_busy == 1'b1) || (icache_fill_busy == 1'b1) ||
                   (dcache_refill_busy == 1'b1) || ctrl_cache_dcache_conflict ||
                   cacheop_setup_wait;
wire stall_ex_nx = (stall_tc_nx == 1'b1) || (lsu_stallreq_df == 1'b1) ||
                   (cacheop_wb_busy == 1'b1) || (icache_fill_busy == 1'b1) ||
                   (dcache_refill_busy == 1'b1) || ctrl_cache_dcache_conflict ||
                   cacheop_setup_wait || (mdu_stallreq_ex == 1'b1);

wire load_dep_rs1 = (pipe_rs1addr_rf != 5'd0);

wire is_unaligned_load_merge_rf =
    dec_is_ldl_rf || dec_is_ldr_rf || dec_is_lwl_rf || dec_is_lwr_rf;
wire load_dep_rs2 =
    is_unaligned_load_merge_rf ? (pipe_rs2addr_rf != 5'd0) :
    (!dec_is_load_rf && !dec_is_cp0_rd_rf && (pipe_rs2addr_rf != 5'd0));

reg        mfc0_ex_q, mfc0_df_q, mfc0_ds_q;
reg [4:0]  mfc0_rt_q;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        mfc0_ex_q <= 1'b0; mfc0_df_q <= 1'b0; mfc0_ds_q <= 1'b0; mfc0_rt_q <= 5'd0;
    end else begin
        if (!ctrl_flush_ex && !ctrl_stall_ex) begin
            mfc0_ex_q <= dec_is_cp0_rd_rf;
            if (dec_is_cp0_rd_rf) mfc0_rt_q <= dec_rt_rf;
        end else if (ctrl_flush_ex) begin
            mfc0_ex_q <= 1'b0;
        end
        if (!ctrl_flush_df && !ctrl_stall_df) mfc0_df_q <= mfc0_ex_q;
        else if (ctrl_flush_df) mfc0_df_q <= 1'b0;
        if (!ctrl_flush_ds && !ctrl_stall_ds) mfc0_ds_q <= mfc0_df_q;
        else if (ctrl_flush_ds) mfc0_ds_q <= 1'b0;
    end
end
wire mfc0_dep_hazard =
    ((mfc0_ex_q || mfc0_df_q || mfc0_ds_q) && (mfc0_rt_q != 5'd0) &&
     ((load_dep_rs1 && pipe_rs1addr_rf == mfc0_rt_q) ||
      (load_dep_rs2 && pipe_rs2addr_rf == mfc0_rt_q)));

wire rs1_younger_writer;
wire rs2_younger_writer;
wire ds_load_hit_rs1 = lsu_load_ds_unalign && (lsu_load_rt_ds != 5'd0) &&
                       (pipe_rs1addr_rf == lsu_load_rt_ds);
wire ds_load_hit_rs2 = lsu_load_ds_unalign && (lsu_load_rt_ds != 5'd0) &&
                       (pipe_rs2addr_rf == lsu_load_rt_ds);

wire load_use_hazard =

    ((((ctrl_is_load_ex_q && !ctrl_is_fpu_ld_ex_q) || (ctrl_is_sc_ex_q && !ctrl_memop_rep_ex)) &&
      !is_reexec_rf &&
      (ctrl_rt_ex_q != 5'd0) &&
      ((load_dep_rs1 && pipe_rs1addr_rf == ctrl_rt_ex_q) ||
       (load_dep_rs2 && pipe_rs2addr_rf == ctrl_rt_ex_q)))) ||

    (load_use_df_q && (load_use_rt_df_q != 5'd0) && (rf_tag_q != load_use_tag_df_q) &&
     ((!ex_writer_rs1 && load_dep_rs1 && pipe_rs1addr_rf == load_use_rt_df_q) ||
      (!ex_writer_rs2 && load_dep_rs2 && pipe_rs2addr_rf == load_use_rt_df_q))) ||

    (load_use_ds_q && (load_use_rt_ds_q != 5'd0) && (rf_tag_q != load_use_tag_ds_q) &&
     ((!ex_writer_rs1 && !df_writer_rs1 && load_dep_rs1 && pipe_rs1addr_rf == load_use_rt_ds_q && !ds_load_hit_rs1) ||
      (!ex_writer_rs2 && !df_writer_rs2 && load_dep_rs2 && pipe_rs2addr_rf == load_use_rt_ds_q && !ds_load_hit_rs2))) ||

    (lsu_load_tc && !lsu_fpu_load_tc && (lsu_rt_tc != 5'd0) &&
     (rf_tag_q != load_use_tag_tc_q) &&
     ((!rs1_younger_writer && load_dep_rs1 && pipe_rs1addr_rf == lsu_rt_tc) ||
      (!rs2_younger_writer && load_dep_rs2 && pipe_rs2addr_rf == lsu_rt_tc)));

assign mdu_oper_rdy_rf = !(load_use_hazard || mfc0_dep_hazard);

wire cp0_status_wr_inflight =
    ((ctrl_cp0_fwd_wr_ex == 1'b1) && (ctrl_cp0_fwd_addr_ex == 5'd12)) ||
    ((ctrl_cp0_fwd_wr_df == 1'b1) && (ctrl_cp0_fwd_addr_df == 5'd12)) ||
    ((ctrl_cp0_fwd_wr_ds == 1'b1) && (ctrl_cp0_fwd_addr_ds == 5'd12)) ||
    ((ctrl_cp0_fwd_wr_tc == 1'b1) && (ctrl_cp0_fwd_addr_tc == 5'd12));
assign ctrl_cp0_status_wr_inflight = cp0_status_wr_inflight;

wire cp0_hazard_stall =
    ((dec_is_cp0_rd_rf || dec_is_eret_rf) &&
     ((ctrl_cp0_fwd_wr_ex == 1'b1) ||
      (ctrl_cp0_fwd_wr_df == 1'b1) ||
      (ctrl_cp0_fwd_wr_ds == 1'b1) ||
      (ctrl_cp0_fwd_wr_tc == 1'b1))) ||

    (dec_is_cp0_rd_rf &&
     (tlbr_ex_q || tlbr_df_q || tlbr_ds_q || tlbr_tc_q ||
      tlbp_ex_q || tlbp_df_q || tlbp_ds_q || tlbp_tc_q)) ||

    (dec_is_cp0_rd_rf && (dec_rd_rf == 5'd17) &&
     (ctrl_is_ll_ex_q || is_ll_df_q || is_ll_ds_q || is_ll_tc_q)) ||
    ((dec_is_64bit_comb_rf || dec_is_cop0_comb_rf || dec_is_cop_comb_rf) &&
     cp0_status_wr_inflight);

reg tail_vld_ex_q, tail_vld_df_q, tail_vld_ds_q, tail_vld_tc_q;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        tail_vld_ex_q <= 1'b0;
        tail_vld_df_q <= 1'b0;
        tail_vld_ds_q <= 1'b0;
        tail_vld_tc_q <= 1'b0;
    end else begin

        if (ctrl_flush_ex)
            tail_vld_ex_q <= 1'b0;
        else if (!ctrl_stall_ex) begin
            if (!ctrl_stall_rf)
                tail_vld_ex_q <= (dec_instr_rf != 32'd0);
            else
                tail_vld_ex_q <= 1'b0;
        end
        if (ctrl_flush_df)
            tail_vld_df_q <= 1'b0;
        else if (!ctrl_stall_df) begin

            if (ctrl_stall_ex)
                tail_vld_df_q <= 1'b0;
            else
                tail_vld_df_q <= tail_vld_ex_q;
        end
        if (ctrl_flush_ds)
            tail_vld_ds_q <= 1'b0;
        else if (!ctrl_stall_ds)
            tail_vld_ds_q <= tail_vld_df_q;
        if (ctrl_flush_tc)
            tail_vld_tc_q <= 1'b0;
        else if (!ctrl_stall_tc) begin
            if (!ctrl_stall_ds)
                tail_vld_tc_q <= tail_vld_ds_q;
            else
                tail_vld_tc_q <= 1'b0;
        end
    end
end
assign ctrl_tail_busy = tail_vld_ex_q | tail_vld_df_q | tail_vld_ds_q | tail_vld_tc_q;
assign ctrl_tail_older_busy = tail_vld_df_q | tail_vld_ds_q | tail_vld_tc_q;

assign ctrl_tail_vld_tc = tail_vld_tc_q;

reg rf_caught_up_q;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n)
        rf_caught_up_q <= 1'b0;
    else if (ctrl_flush_rf == 1'b1)
        rf_caught_up_q <= 1'b0;
    else if ((ctrl_stall_rf == 1'b0) && (ctrl_stall_is == 1'b0))
        rf_caught_up_q <= 1'b1;
end

reg        br_redirect_pending_q;
reg [63:0] br_pending_target_q;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        br_redirect_pending_q <= 1'b0;
        br_pending_target_q   <= 64'd0;
    end else if (alu_branch_taken_ex && !ctrl_adel_hold_ex && !exc_exc_rf) begin

        br_redirect_pending_q <= 1'b1;
        br_pending_target_q   <= alu_branch_target_ex;

    end else if (br_likely_pending_q) begin
        br_redirect_pending_q <= 1'b1;
        br_pending_target_q   <= br_likely_target_q;

    end else if (ctrl_br_likely_nullify) begin
        br_redirect_pending_q <= 1'b1;
        br_pending_target_q   <= alu_branch_pc_ex + 64'd8;
    end else if (br_redirect_pending_q &&
                 (ctrl_stall_rf == 1'b0) && (ctrl_stall_is == 1'b0) &&
                 (alu_pc_rf == br_pending_target_q)) begin
        br_redirect_pending_q <= 1'b0;
    end else if (flush_exception_tc || eret_ex_q) begin
        br_redirect_pending_q <= 1'b0;
    end
end

assign ctrl_ll_sc_in_window =
    dec_is_ll_rf || dec_is_sc_rf ||
    ctrl_is_ll_ex_q || ctrl_is_sc_ex_q ||
    is_ll_df_q  || is_sc_df_q  ||
    is_ll_ds_q  || is_sc_ds_q  ||
    is_ll_tc_q  || is_sc_tc_q;

wire int_drain_stall_rf =
    ctrl_int_pend_hold && ((|ctrl_tail_busy) || mdu_prod_pending) && (ctrl_flush_rf == 1'b0);

wire eret_drain_stall_rf =
    dec_is_eret_rf && ((|ctrl_tail_busy) || mdu_prod_pending) && (ctrl_flush_rf == 1'b0);

wire stall_rf_other = (ctrl_adel_hold_ex == 1'b1) ||
                      (load_use_hazard == 1'b1) ||
                      (cp0_hazard_stall == 1'b1) ||
                      (mfc0_dep_hazard == 1'b1) ||
                      (int_drain_stall_rf == 1'b1) ||
                      (eret_drain_stall_rf == 1'b1) ||
                      (fpu_stallreq_rf == 1'b1) ||
                      (mdu_slipreq_rf == 1'b1) ||
                      (ctrl_dec_exc_drain == 1'b1) ||
                      (ctrl_dec_exc_hold2 == 1'b1);
(* keep = "true" *) wire stall_rf_e_ok =
                    (stall_ex_nx == 1'b1) &&
                    ((flush_branch_base == 1'b0) || (dslot_pc_match == 1'b1));
(* keep = "true" *) wire stall_rf_o_ok =
                    (stall_rf_other == 1'b1) &&
                    ((flush_branch_base == 1'b0) ||
                     ((dslot_pc_match == 1'b1) && (delay_slot_haz_other == 1'b1)));
assign ctrl_stall_rf = (flush_rf_x == 1'b0) &&
                       ((stall_rf_e_ok == 1'b1) || (stall_rf_o_ok == 1'b1));

assign dslot_pc_match = (alu_pc_rf == (alu_branch_pc_ex + 64'd4));
assign delay_slot_haz_other = (load_use_hazard == 1'b1) ||
                              (cp0_hazard_stall == 1'b1) ||
                              (mfc0_dep_hazard == 1'b1);
assign delay_slot_hold_rf =
    (dslot_pc_match == 1'b1) &&
    ((stall_ex_nx == 1'b1) || (delay_slot_haz_other == 1'b1));

reg cp0_hold_q;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) cp0_hold_q <= 1'b0;
    else        cp0_hold_q <= cp0_hazard_stall;
end
wire cp0_hold_release = cp0_hold_q && !cp0_hazard_stall;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n)
        ex_track_instr <= 32'd0;
    else if (!ctrl_flush_ex && !ctrl_stall_ex && !ctrl_reexec_rf)
        ex_track_instr <= dec_instr_rf;
end

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) prev_instr_rf <= 32'd0;
    else        prev_instr_rf <= dec_instr_rf;
end

reg [7:0] is_tag_counter_q;
reg [7:0] prev_rf_tag_q;

wire rf_capture_now = (dec_instr_rf != 32'd0) && (rf_tag_q != prev_rf_tag_q) &&
                      (ctrl_stall_rf == 1'b0) && (ctrl_stall_is == 1'b0);

assign ctrl_front_caught_up = (rf_caught_up_q || rf_capture_now) &&
                              (!br_redirect_pending_q ||
                               (alu_pc_rf == br_pending_target_q));

wire rf_capt_tag = (dec_instr_rf != 32'd0) && (rf_tag_q != prev_rf_tag_q);
assign ctrl_rf_capt_target = rf_capt_tag && br_redirect_pending_q &&
                             (alu_pc_rf == br_pending_target_q);

reg [7:0] ex_track_tag_q;
assign ctrl_rf_unissued = (rf_tag_q != ex_track_tag_q);

assign ctrl_br_redirect_pending = br_redirect_pending_q;
assign ctrl_br_pending_target   = br_pending_target_q;
assign ctrl_br_defer_pending    = br_likely_pending_q;
assign ctrl_br_defer_pc         = br_defer_pc_q;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        is_tag_counter_q <= 8'd0;
        rf_tag_q        <= 8'd0;
        prev_rf_tag_q   <= 8'd0;
    end else begin
        prev_rf_tag_q   <= rf_tag_q;
        if (ctrl_flush_rf)
            rf_tag_q    <= 8'd0;
        else if (!ctrl_stall_rf)
            rf_tag_q    <= is_tag_counter_q;

        if (ifu_is_capture_en)
            is_tag_counter_q <= is_tag_counter_q + 1'b1;
    end
end

wire memop_ghost_rf;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n)
        ex_track_tag_q <= 8'd0;
    else if (!ctrl_flush_ex && !ctrl_stall_ex && !ctrl_reexec_rf && !memop_ghost_rf)

        ex_track_tag_q <= rf_tag_q;
end

assign ctrl_rf_inst_tag = rf_tag_q;

assign is_reexec_rf = (dec_instr_rf == prev_instr_rf) && (dec_instr_rf != 32'd0) && (dec_instr_rf == ex_track_instr) && !cp0_hold_release && (rf_tag_q == prev_rf_tag_q) && (rf_tag_q == ex_track_tag_q);

assign ctrl_reexec_rf = is_reexec_rf || load_use_hazard || mfc0_dep_hazard ||
                        fpu_stallreq_rf || mdu_slipreq_rf ||
                        ((ctrl_dec_exc_hold2 || ctrl_dec_exc_drain) && !flush_rf_nx);

reg [63:0] prev_alu_result;
reg [4:0]  prev_alu_rd;
reg        prev_alu_regwrite;

reg [63:0] prev_alu2_result;
reg [4:0]  prev_alu2_rd;
reg        prev_alu2_regwrite;

reg [63:0] prev_alu_pc;
reg [63:0] prev_alu2_pc;

reg [63:0] mdu_result_ex_q;
reg [4:0]  mdu_rd_ex_q;
reg        mdu_regwrite_ex_q;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        mdu_result_ex_q   <= 64'd0;
        mdu_rd_ex_q       <= 5'd0;
        mdu_regwrite_ex_q <= 1'b0;
    end else if (ctrl_flush_ex || ctrl_br_likely_nullify) begin

        mdu_result_ex_q   <= 64'd0;
        mdu_rd_ex_q       <= 5'd0;
        mdu_regwrite_ex_q <= 1'b0;
    end else if (!ctrl_stall_ex && !ctrl_reexec_rf) begin

        mdu_result_ex_q   <= mdu_lo_ex;
        mdu_rd_ex_q       <= mdu_rd_ex;
        mdu_regwrite_ex_q <= mdu_regwrite_ex;
    end
end

assign mdu_wb_result_ex   = mdu_result_ex_q;
assign mdu_wb_rd_ex       = mdu_rd_ex_q;
assign mdu_wb_regwrite_ex = mdu_regwrite_ex_q;
wire [63:0] ex_fwd_result    = alu_regwrite_ex ? alu_result_ex : mdu_result_ex_q;
wire [4:0]  ex_fwd_rd        = alu_regwrite_ex ? alu_rd_ex     : mdu_rd_ex_q;
wire        ex_fwd_regwrite  = alu_regwrite_ex || mdu_regwrite_ex_q;

assign ex_writer_rs1 =
    !ctrl_reexec_ex_q && ex_fwd_regwrite && load_dep_rs1 &&
    (pipe_rs1addr_rf == ex_fwd_rd) && (pipe_rs1addr_rf != 5'd0);
assign ex_writer_rs2 =
    !ctrl_reexec_ex_q && ex_fwd_regwrite && load_dep_rs2 &&
    (pipe_rs2addr_rf == ex_fwd_rd) && (pipe_rs2addr_rf != 5'd0);

assign df_writer_rs1 =
    prev_alu_regwrite && load_dep_rs1 &&
    (pipe_rs1addr_rf == prev_alu_rd) && (pipe_rs1addr_rf != 5'd0);
assign df_writer_rs2 =
    prev_alu_regwrite && load_dep_rs2 &&
    (pipe_rs2addr_rf == prev_alu_rd) && (pipe_rs2addr_rf != 5'd0);
assign ds_writer_rs1 =
    prev_alu2_regwrite && load_dep_rs1 &&
    (pipe_rs1addr_rf == prev_alu2_rd) && (pipe_rs1addr_rf != 5'd0);
assign ds_writer_rs2 =
    prev_alu2_regwrite && load_dep_rs2 &&
    (pipe_rs2addr_rf == prev_alu2_rd) && (pipe_rs2addr_rf != 5'd0);

assign rs1_younger_writer =
    (df_writer_rs1 && (prev_alu_pc  > lsu_pc_tc)) ||
    (ds_writer_rs1 && (prev_alu2_pc > lsu_pc_tc));
assign rs2_younger_writer =
    (df_writer_rs2 && (prev_alu_pc  > lsu_pc_tc)) ||
    (ds_writer_rs2 && (prev_alu2_pc > lsu_pc_tc));

wire wb_waddr_younger_writer =
    (prev_alu_regwrite  && (prev_alu_rd  == ctrl_wb_waddr_tc) && (prev_alu_pc  > lsu_pc_tc)) ||
    (prev_alu2_regwrite && (prev_alu2_rd == ctrl_wb_waddr_tc) && (prev_alu2_pc > lsu_pc_tc));

reg is_sc_tc_prev_q;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) is_sc_tc_prev_q <= 1'b0;

    else if (is_sc_tc_q && ctrl_stall_tc) is_sc_tc_prev_q <= is_sc_tc_prev_q;
    else                                   is_sc_tc_prev_q <= is_sc_tc_q;
end
wire sc_first_tc = is_sc_tc_q && !is_sc_tc_prev_q;
wire sc_regwrite_tc = sc_first_tc && !ctrl_flush_tc && !ctrl_stall_tc;

wire [63:0] sc_result_tc;
wire [63:0] wb_data_mux_tc;
wire [4:0]  wb_waddr_mux_tc;
wire        wb_we_raw_tc;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        prev_alu_result <= 64'd0;
        prev_alu_rd <= 5'd0;
        prev_alu_regwrite <= 1'b0;
        prev_alu2_result <= 64'd0;
        prev_alu2_rd <= 5'd0;
        prev_alu2_regwrite <= 1'b0;
        prev_alu_pc <= 64'd0;
        prev_alu2_pc <= 64'd0;
    end else begin

        if (sc_regwrite_tc) begin
            if (prev_alu_rd == sc_rt_tc_q)  prev_alu_regwrite  <= 1'b0;
            if (prev_alu2_rd == sc_rt_tc_q) prev_alu2_regwrite <= 1'b0;
        end

        if (ctrl_wb_we_tc && lsu_load_tc && !wb_waddr_younger_writer &&
            (prev_alu_rd   == ctrl_wb_waddr_tc))
            prev_alu_regwrite  <= 1'b0;
        if (ctrl_wb_we_tc && lsu_load_tc && !wb_waddr_younger_writer &&
            (prev_alu2_rd  == ctrl_wb_waddr_tc))
            prev_alu2_regwrite <= 1'b0;

        if (!ctrl_reexec_ex_q && !ctrl_stall_ex) begin
            prev_alu2_result <= prev_alu_result;
            prev_alu2_rd <= prev_alu_rd;
            prev_alu2_regwrite <= prev_alu_regwrite;
            prev_alu2_pc <= prev_alu_pc;
            prev_alu_result <= ex_fwd_result;
            prev_alu_rd <= ex_fwd_rd;
            prev_alu_regwrite <= ex_fwd_regwrite;
            prev_alu_pc <= alu_branch_pc_ex;
        end
    end
end

wire rs1_load_tc_match = lsu_load_tc && !lsu_fpu_load_tc && (lsu_rt_tc != 5'd0) && (pipe_rs1addr_rf == lsu_rt_tc) && !rs1_younger_writer;

wire rs1_sc_tc_match = sc_first_tc && (sc_rt_tc_q != 5'd0) && (pipe_rs1addr_rf == sc_rt_tc_q);
wire rs1_fwd_ex_cur = !ctrl_reexec_ex_q && ex_fwd_regwrite && (pipe_rs1addr_rf == ex_fwd_rd);
wire rs1_fwd_ex_prev = prev_alu_regwrite && (pipe_rs1addr_rf == prev_alu_rd) && !rs1_load_tc_match && !rs1_sc_tc_match;
wire rs1_fwd_ex_prev2 = prev_alu2_regwrite && (pipe_rs1addr_rf == prev_alu2_rd) && !rs1_load_tc_match && !rs1_sc_tc_match && !ds_load_hit_rs1;
wire rs1_fwd_ex = (rs1_fwd_ex_cur || rs1_fwd_ex_prev || rs1_fwd_ex_prev2) && (pipe_rs1addr_rf != 5'd0);
wire rs1_fwd_ds = ds_load_hit_rs1;

wire rs1_fwd_tc = 1'b0;
wire rs1_fwd_wb = wb_we_raw_tc && !lsu_load_tc && (pipe_rs1addr_rf == wb_waddr_mux_tc) && (pipe_rs1addr_rf != 5'd0);

wire [63:0] wb_fwd_data_tc =
    sc_first_tc          ? sc_result_tc :
    lsu_alu_regwrite_tc  ? lsu_alu_result_tc :
    lsu_mdu_regwrite_tc  ? lsu_mdu_lo_tc :
                           64'd0;

wire [63:0] rs1_fwd_data =
    rs1_fwd_ex ?
        (rs1_fwd_ex_cur ? ex_fwd_result :
         rs1_fwd_ex_prev ? prev_alu_result : prev_alu2_result) :
    rs1_fwd_ds ? lsu_load_data_ds :
    rs1_fwd_tc ? lsu_load_data_tc :
    rs1_fwd_wb ? wb_fwd_data_tc :
                 regfile_rs1data_rf;

assign ctrl_rs1data_rf = rst_n ? rs1_fwd_data : 64'd0;

wire rs2_load_tc_match = lsu_load_tc && !lsu_fpu_load_tc && (lsu_rt_tc != 5'd0) && (pipe_rs2addr_rf == lsu_rt_tc) && !rs2_younger_writer;

wire rs2_sc_tc_match = sc_first_tc && (sc_rt_tc_q != 5'd0) && (pipe_rs2addr_rf == sc_rt_tc_q);
wire rs2_fwd_ex_cur = !ctrl_reexec_ex_q && ex_fwd_regwrite && (pipe_rs2addr_rf == ex_fwd_rd);
wire rs2_fwd_ex_prev = prev_alu_regwrite && (pipe_rs2addr_rf == prev_alu_rd) && !rs2_load_tc_match && !rs2_sc_tc_match;
wire rs2_fwd_ex_prev2 = prev_alu2_regwrite && (pipe_rs2addr_rf == prev_alu2_rd) && !rs2_load_tc_match && !rs2_sc_tc_match && !ds_load_hit_rs2;
wire rs2_fwd_ex = (rs2_fwd_ex_cur || rs2_fwd_ex_prev || rs2_fwd_ex_prev2) && (pipe_rs2addr_rf != 5'd0);
wire rs2_fwd_ds = ds_load_hit_rs2;
wire rs2_fwd_tc = 1'b0;
wire rs2_fwd_wb = wb_we_raw_tc && !lsu_load_tc && (pipe_rs2addr_rf == wb_waddr_mux_tc) && (pipe_rs2addr_rf != 5'd0);

wire [63:0] rs2_fwd_data =
    rs2_fwd_ex ?
        (rs2_fwd_ex_cur ? ex_fwd_result :
         rs2_fwd_ex_prev ? prev_alu_result : prev_alu2_result) :
    rs2_fwd_ds ? lsu_load_data_ds :
    rs2_fwd_tc ? lsu_load_data_tc :
    rs2_fwd_wb ? wb_fwd_data_tc :
                 regfile_rs2data_rf;

wire [63:0] rs2data_store_rf = fpu_store_sel_rf ? fpu_store_data_rf : rs2_fwd_data;

assign ctrl_rs2data_rf = rst_n ? rs2_fwd_data : 64'd0;

wire [63:0] va_canonical = {{24{ctrl_pc_if[39]}}, ctrl_pc_if[39:0]};

wire [31:0] va32 = va_canonical[31:0];
wire [2:0] seg_bits = va32[31:29];

wire is_kuseg = (seg_bits < 3'd4);
wire is_kseg0 = (seg_bits == 3'd4);
wire is_kseg1 = (seg_bits == 3'd5);
wire is_kseg2 = (seg_bits == 3'd6);
wire is_kseg3 = (seg_bits == 3'd7);

wire       up32_ok = (va_canonical[63:32] == 32'h0000_0000) ||
                     (va_canonical[63:32] == 32'hFFFF_FFFF);
wire       ifu_kernel_mode = cp0_status_rf[1] || cp0_status_rf[2] ||
                             (cp0_status_rf[4:3] == 2'b00);

wire is_kseg0_c = is_kseg0 && up32_ok;
wire is_kseg1_c = is_kseg1 && up32_ok && ifu_kernel_mode;

wire is_xkphys_c   = (ctrl_pc_if[63:62] == 2'b10) && ifu_kernel_mode;

wire bypass_tlb   = is_kseg0_c || is_kseg1_c || is_xkphys_c;

wire bypass_icache= is_kseg1_c || (is_kseg0_c && (cp0_config_k0_rf == 3'd2)) || (tlb_c_if == 3'd2);
wire bypass_dcache= is_kseg1_c || (is_kseg0_c && (cp0_config_k0_rf == 3'd2));

assign ctrl_tlb_bypass_rf    = bypass_tlb;
assign ctrl_icache_bypass_rf = bypass_icache;
assign ctrl_dcache_bypass_rf = bypass_dcache;

wire ctrl_reverse_endian_rf =
    cp0_status_eff_rf[25] &&
    (cp0_status_eff_rf[4:3] == 2'b10) &&
    !cp0_status_eff_rf[1] && !cp0_status_eff_rf[2];
assign ctrl_endian_be_rf     = cp0_config_be_rf;
assign ctrl_endian_swap_en_rf = ctrl_reverse_endian_rf;
assign ctrl_watchlo_rf        = cp0_watchlo_rf;
assign ctrl_watchhi_rf        = cp0_watchhi_rf[31:0];

localparam [63:0] RESET_VECTOR    = 64'hBFC0_0000;

wire [63:0] exc_base = cp0_status_rf[22] ? 64'hFFFF_FFFF_BFC0_0200
                                         : 64'hFFFF_FFFF_8000_0000;
wire        is_tlb_refill_exc = (exc_exc_code_rf == 5'd2) || (exc_exc_code_rf == 5'd3);

wire exc_exl_local = cp0_status_rf[1];
wire exc_erl_local = cp0_status_rf[2];
wire [1:0] exc_ksu = cp0_status_rf[4:3];
wire exc_kernel_mode = exc_exl_local || exc_erl_local || (exc_ksu == 2'b00);
wire exc_user_mode_local = !exc_exl_local && !exc_erl_local && (exc_ksu == 2'b10);

wire is_xtlb_refill = is_tlb_refill_exc &&
    ((exc_kernel_mode && cp0_status_rf[7]) ||
     (exc_user_mode_local && cp0_status_rf[5]));

wire [63:0] exception_vector =
    (is_tlb_refill_exc && !exc_tlb_invalid_rf && !exc_exl_local) ?
        (is_xtlb_refill ? exc_base + 64'h080 : exc_base + 64'h000) :
        exc_base + 64'h180;

wire [63:0] ctrl_pcnext =
    (~rst_n == 1'b1)              ? RESET_VECTOR :
    (exc_exc_rf == 1'b1)          ? exception_vector :

    (eret_ex_q  == 1'b1)          ? (cp0_status_rf[2] ? cp0_error_epc_rf : cp0_epc_rf) :

    (ctrl_adel_hold_ex == 1'b1)   ? ctrl_pc_if :
    (branch_need_defer == 1'b1) ? (alu_branch_pc_ex + 64'd4) :
    (br_likely_delay_slot_fetched == 1'b1) ? br_likely_target_q :
    (alu_branch_taken_ex == 1'b1) ? alu_branch_target_ex :

    (ctrl_br_likely_nullify == 1'b1) ? (alu_branch_pc_ex + 64'd8) :
    (ctrl_stall_if == 1'b1)       ? ctrl_pc_if : ctrl_pc_if + 64'd4;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n)
        ctrl_pc_if <= 64'h00000000_BFC00000;
    else
        ctrl_pc_if <= ctrl_pcnext;
end

reg sc_result_latch_q;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n)
        sc_result_latch_q <= 1'b0;
    else if (is_sc_ds_q && !ctrl_stall_ds && !ctrl_flush_ds)
        sc_result_latch_q <= cp0_ll_bit;
    else if (!is_sc_ds_q && !is_sc_tc_q)
        sc_result_latch_q <= 1'b0;
end
assign sc_result_tc = sc_result_latch_q ? 64'd1 : 64'd0;

assign wb_data_mux_tc =
    lsu_load_tc      ?  lsu_load_data_tc :
    sc_first_tc      ?  sc_result_tc :
    lsu_alu_regwrite_tc  ? lsu_alu_result_tc :
    lsu_mdu_regwrite_tc  ? lsu_mdu_lo_tc :
                           64'd0;

assign wb_waddr_mux_tc =
    lsu_load_tc      ? lsu_rt_tc :
    sc_first_tc      ? sc_rt_tc_q :
    lsu_alu_regwrite_tc  ? lsu_alu_rd_tc :
    lsu_mdu_regwrite_tc  ? lsu_mdu_rd_tc :
                           5'd0;

assign wb_we_raw_tc =
    (lsu_load_tc && !lsu_fpu_load_tc) || sc_first_tc || lsu_alu_regwrite_tc || lsu_mdu_regwrite_tc;

assign ctrl_wb_we_tc    = wb_we_raw_tc && !ctrl_flush_tc && !ctrl_stall_tc;
assign ctrl_wb_data_tc  = ctrl_wb_we_tc ? wb_data_mux_tc : 64'd0;
assign ctrl_wb_waddr_tc = ctrl_wb_we_tc ? wb_waddr_mux_tc : 5'd0;

reg        cp0_wr_ex_q;
reg [4:0]  cp0_waddr_ex_q;
reg [63:0] cp0_wdata_ex_q;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        cp0_wr_ex_q <= 1'b0;
        cp0_waddr_ex_q <= 5'd0;
        cp0_wdata_ex_q <= 64'd0;
    end else if (ctrl_flush_ex) begin

        cp0_wr_ex_q <= 1'b0;
        cp0_waddr_ex_q <= 5'd0;
        cp0_wdata_ex_q <= 64'd0;
    end else if (!ctrl_stall_ex) begin

        cp0_wr_ex_q <= dec_is_cp0_wr_rf && !ctrl_reexec_rf;
        cp0_waddr_ex_q <= dec_rd_rf;
        cp0_wdata_ex_q <= ctrl_rs2data_rf;
    end
end

reg        cp0_wr_df_q;
reg [4:0]  cp0_waddr_df_q;
reg [63:0] cp0_wdata_df_q;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        cp0_wr_df_q <= 1'b0;
        cp0_waddr_df_q <= 5'd0;
        cp0_wdata_df_q <= 64'd0;
    end else if (ctrl_flush_ex) begin

        cp0_wr_df_q <= 1'b0;
        cp0_waddr_df_q <= 5'd0;
        cp0_wdata_df_q <= 64'd0;
    end else if (!ctrl_stall_ex) begin
        cp0_wr_df_q <= cp0_wr_ex_q;
        cp0_waddr_df_q <= cp0_waddr_ex_q;
        cp0_wdata_df_q <= cp0_wdata_ex_q;
    end
end

reg        cp0_wr_ds_q;
reg [4:0]  cp0_waddr_ds_q;
reg [63:0] cp0_wdata_ds_q;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        cp0_wr_ds_q <= 1'b0;
        cp0_waddr_ds_q <= 5'd0;
        cp0_wdata_ds_q <= 64'd0;
    end else if (ctrl_flush_ex) begin

        cp0_wr_ds_q <= 1'b0;
        cp0_waddr_ds_q <= 5'd0;
        cp0_wdata_ds_q <= 64'd0;
    end else if (!ctrl_flush_df && !ctrl_stall_df) begin
        cp0_wr_ds_q <= cp0_wr_df_q;
        cp0_waddr_ds_q <= cp0_waddr_df_q;
        cp0_wdata_ds_q <= cp0_wdata_df_q;
    end
end

reg        cp0_wr_tc_q;
reg [4:0]  cp0_waddr_tc_q;
reg [63:0] cp0_wdata_tc_q;

 always @(posedge clk or negedge rst_n) begin
     if (!rst_n) begin
         cp0_wr_tc_q <= 1'b0;
         cp0_waddr_tc_q <= 5'd0;
         cp0_wdata_tc_q <= 64'd0;
     end else if (ctrl_flush_ds) begin

         cp0_wr_tc_q <= 1'b0;
         cp0_waddr_tc_q <= 5'd0;
         cp0_wdata_tc_q <= 64'd0;
     end else if (cp0_wr_tc_q && !ctrl_stall_tc && !ctrl_stall_ds) begin

         cp0_wr_tc_q     <= cp0_wr_ds_q;
         cp0_waddr_tc_q  <= cp0_waddr_ds_q;
         cp0_wdata_tc_q  <= cp0_wdata_ds_q;
     end else if (cp0_wr_tc_q && !ctrl_stall_tc) begin

         cp0_wr_tc_q <= 1'b0;
         cp0_waddr_tc_q <= 5'd0;
         cp0_wdata_tc_q <= 64'd0;
     end else if (!ctrl_stall_ds) begin
         cp0_wr_tc_q <= cp0_wr_ds_q;
         cp0_waddr_tc_q <= cp0_waddr_ds_q;
         cp0_wdata_tc_q <= cp0_wdata_ds_q;
     end
 end

assign ctrl_cp0_wr_tc   = cp0_wr_tc_q && !ctrl_flush_tc && !ctrl_stall_tc;
assign ctrl_cp0_waddr_tc = cp0_waddr_tc_q;
assign ctrl_cp0_wdata_tc = cp0_wdata_tc_q;

assign ctrl_cp0_fwd_wr_ex   = cp0_wr_ex_q;
assign ctrl_cp0_fwd_addr_ex = cp0_waddr_ex_q;
assign ctrl_cp0_fwd_data_ex = cp0_wdata_ex_q;
assign ctrl_cp0_fwd_wr_df   = cp0_wr_df_q;
assign ctrl_cp0_fwd_addr_df = cp0_waddr_df_q;
assign ctrl_cp0_fwd_data_df = cp0_wdata_df_q;
assign ctrl_cp0_fwd_wr_ds   = cp0_wr_ds_q;
assign ctrl_cp0_fwd_addr_ds = cp0_waddr_ds_q;
assign ctrl_cp0_fwd_data_ds = cp0_wdata_ds_q;
assign ctrl_cp0_fwd_wr_tc   = cp0_wr_tc_q;
assign ctrl_cp0_fwd_addr_tc = cp0_waddr_tc_q;
assign ctrl_cp0_fwd_data_tc = cp0_wdata_tc_q;

reg eret_df_q;
reg eret_ds_q;
reg eret_tc_q;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        eret_ex_q <= 1'b0;
        eret_df_q <= 1'b0;
        eret_ds_q <= 1'b0;
        eret_tc_q <= 1'b0;
    end else begin
        if (!ctrl_flush_rf && !ctrl_stall_rf) eret_ex_q <= dec_is_eret_rf;
        else if (ctrl_flush_rf) eret_ex_q <= 1'b0;

        if (!ctrl_stall_ex && !ctrl_flush_df)
            eret_df_q <= eret_ex_q;
        else if (ctrl_flush_df)
            eret_df_q <= 1'b0;
        if (!ctrl_flush_df && !ctrl_stall_df) eret_ds_q <= eret_df_q;
        else if (ctrl_flush_df) eret_ds_q <= 1'b0;
        if (!ctrl_flush_ds && !ctrl_stall_ds) eret_tc_q <= eret_ds_q;
        else if (ctrl_flush_ds || !ctrl_stall_tc) eret_tc_q <= 1'b0;
    end
end

assign ctrl_eret_tc = eret_tc_q && !ctrl_flush_tc && !ctrl_stall_tc;

assign ctrl_eret_ex = eret_ex_q;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        tlbr_ex_q <= 1'b0;
        tlbr_df_q <= 1'b0;
        tlbr_ds_q <= 1'b0;
        tlbr_tc_q <= 1'b0;
    end else begin

        if (!ctrl_stall_ex) begin
            if (ctrl_flush_ex || ctrl_br_likely_nullify) tlbr_ex_q <= 1'b0;
            else                                        tlbr_ex_q <= dec_is_tlbr_rf;
        end
        if (!ctrl_flush_ex && !ctrl_stall_ex) tlbr_df_q <= tlbr_ex_q;
        else if (ctrl_flush_ex) tlbr_df_q <= 1'b0;
        if (!ctrl_flush_df && !ctrl_stall_df) tlbr_ds_q <= tlbr_df_q;
        else if (ctrl_flush_df) tlbr_ds_q <= 1'b0;
        if (!ctrl_flush_ds && !ctrl_stall_ds) tlbr_tc_q <= tlbr_ds_q;
        else if (ctrl_flush_ds || !ctrl_stall_tc) tlbr_tc_q <= 1'b0;
    end
end

assign ctrl_tlbr_tc = tlbr_tc_q && !ctrl_flush_tc && !ctrl_stall_tc;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        tlbp_ex_q <= 1'b0;
        tlbp_df_q <= 1'b0;
        tlbp_ds_q <= 1'b0;
        tlbp_tc_q <= 1'b0;
    end else begin

        if (!ctrl_stall_ex) begin
            if (ctrl_flush_ex || ctrl_br_likely_nullify) tlbp_ex_q <= 1'b0;
            else                                        tlbp_ex_q <= dec_is_tlbp_rf;
        end
        if (!ctrl_flush_ex && !ctrl_stall_ex) tlbp_df_q <= tlbp_ex_q;
        else if (ctrl_flush_ex) tlbp_df_q <= 1'b0;
        if (!ctrl_flush_df && !ctrl_stall_df) tlbp_ds_q <= tlbp_df_q;
        else if (ctrl_flush_df) tlbp_ds_q <= 1'b0;
        if (!ctrl_flush_ds && !ctrl_stall_ds) tlbp_tc_q <= tlbp_ds_q;
        else if (ctrl_flush_ds || !ctrl_stall_tc) tlbp_tc_q <= 1'b0;
    end
end

assign ctrl_tlbp_tc = tlbp_tc_q && !ctrl_flush_tc && !ctrl_stall_tc;

reg tlbwr_tc_q;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        tlbwr_ex_q <= 1'b0;
        tlbwr_df_q <= 1'b0;
        tlbwr_ds_q <= 1'b0;
        tlbwr_tc_q <= 1'b0;
    end else begin

        if (!ctrl_stall_ex) begin
            if (ctrl_flush_ex || ctrl_br_likely_nullify) tlbwr_ex_q <= 1'b0;
            else                                        tlbwr_ex_q <= dec_is_tlbwr_rf;
        end
        if (!ctrl_flush_ex && !ctrl_stall_ex) tlbwr_df_q <= tlbwr_ex_q;
        else if (ctrl_flush_ex) tlbwr_df_q <= 1'b0;
        if (!ctrl_flush_df && !ctrl_stall_df) tlbwr_ds_q <= tlbwr_df_q;
        else if (ctrl_flush_df) tlbwr_ds_q <= 1'b0;
        if (!ctrl_flush_ds && !ctrl_stall_ds) tlbwr_tc_q <= tlbwr_ds_q;
        else if (ctrl_flush_ds || !ctrl_stall_tc) tlbwr_tc_q <= 1'b0;
    end
end

assign ctrl_tlbwr_tc = tlbwr_tc_q && !ctrl_flush_tc && !ctrl_stall_tc;

reg tlbwi_tc_q;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        tlbwi_ex_q <= 1'b0;
        tlbwi_df_q <= 1'b0;
        tlbwi_ds_q <= 1'b0;
        tlbwi_tc_q <= 1'b0;
    end else begin

        if (!ctrl_stall_ex) begin
            if (ctrl_flush_ex || ctrl_br_likely_nullify) tlbwi_ex_q <= 1'b0;
            else                                        tlbwi_ex_q <= dec_is_tlbwi_rf;
        end
        if (!ctrl_flush_ex && !ctrl_stall_ex) tlbwi_df_q <= tlbwi_ex_q;
        else if (ctrl_flush_ex) tlbwi_df_q <= 1'b0;
        if (!ctrl_flush_df && !ctrl_stall_df) tlbwi_ds_q <= tlbwi_df_q;
        else if (ctrl_flush_df) tlbwi_ds_q <= 1'b0;
        if (!ctrl_flush_ds && !ctrl_stall_ds) tlbwi_tc_q <= tlbwi_ds_q;
        else if (ctrl_flush_ds || !ctrl_stall_tc) tlbwi_tc_q <= 1'b0;
    end
end

assign ctrl_tlbwi_tc = tlbwi_tc_q && !ctrl_flush_tc && !ctrl_stall_tc;

assign tlbw_barrier_rq =
    (dec_is_tlbwi_rf || dec_is_tlbwr_rf ||
     tlbwi_ex_q   || tlbwr_ex_q   ||
     tlbwi_df_q   || tlbwr_df_q   ||
     tlbwi_ds_q   || tlbwr_ds_q   ||
     tlbwi_tc_q   || tlbwr_tc_q) &&
    !(ctrl_tlbwi_tc || ctrl_tlbwr_tc);

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        sync_ex_q <= 1'b0;
        sync_df_q <= 1'b0;
        sync_ds_q <= 1'b0;
        sync_tc_q <= 1'b0;
    end else begin

        if (!ctrl_stall_ex) begin
            if (ctrl_flush_ex || ctrl_br_likely_nullify) sync_ex_q <= 1'b0;
            else                                        sync_ex_q <= dec_is_sync_rf;
        end
        if (!ctrl_flush_ex && !ctrl_stall_ex) sync_df_q <= sync_ex_q;
        else if (ctrl_flush_ex) sync_df_q <= 1'b0;
        if (!ctrl_flush_df && !ctrl_stall_df) sync_ds_q <= sync_df_q;
        else if (ctrl_flush_df) sync_ds_q <= 1'b0;
        if (!ctrl_flush_ds && !ctrl_stall_ds) sync_tc_q <= sync_ds_q;
        else if (ctrl_flush_ds || !ctrl_stall_tc) sync_tc_q <= 1'b0;
    end
end

reg        ctrl_is_store_ex_q;
reg        ctrl_is_ldl_ex_q, ctrl_is_ldr_ex_q, ctrl_is_sdl_ex_q, ctrl_is_sdr_ex_q;
reg        ctrl_is_lwl_ex_q, ctrl_is_lwr_ex_q, ctrl_is_swl_ex_q, ctrl_is_swr_ex_q;

reg [4:0]  ctrl_sc_rt_ex_q;
reg ctrl_is_cache_ex_q;

reg [7:0] memop_iss_tag_q;
reg       memop_iss_vld_q;
wire ctrl_memop_ex_active =
    ctrl_is_load_ex_q || ctrl_is_store_ex_q ||
    ctrl_is_ldl_ex_q  || ctrl_is_ldr_ex_q ||
    ctrl_is_sdl_ex_q  || ctrl_is_sdr_ex_q ||
    ctrl_is_lwl_ex_q  || ctrl_is_lwr_ex_q ||
    ctrl_is_swl_ex_q  || ctrl_is_swr_ex_q ||
    ctrl_is_ll_ex_q   || ctrl_is_sc_ex_q   ||
    ctrl_is_cache_ex_q;
assign ctrl_memop_rep_ex =
    ctrl_memop_ex_active && memop_iss_vld_q &&
    (alu_inst_tag_ex == memop_iss_tag_q);
wire ctrl_memop_iss_admit =
    ctrl_memop_ex_active && !ctrl_memop_rep_ex &&
    (ctrl_stall_df == 1'b0) && (ctrl_flush_df == 1'b0);

wire dec_is_memop_rf = dec_is_load_rf || dec_is_store_rf ||
                       dec_is_ldl_rf || dec_is_ldr_rf || dec_is_sdl_rf || dec_is_sdr_rf ||
                       dec_is_lwl_rf || dec_is_lwr_rf || dec_is_swl_rf || dec_is_swr_rf ||
                       dec_is_ll_rf  || dec_is_sc_rf  || dec_is_cache_rf;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        memop_iss_tag_q <= 8'd0;
        memop_iss_vld_q <= 1'b0;
    end else if (ctrl_flush_rf ||
                 (!ctrl_memop_ex_active &&
                  !(dec_is_memop_rf && (rf_tag_q == memop_iss_tag_q)))) begin
        memop_iss_vld_q <= 1'b0;
    end else if (ctrl_memop_iss_admit) begin
        memop_iss_tag_q <= alu_inst_tag_ex;
        memop_iss_vld_q <= 1'b1;
    end
end
reg [2:0]  ctrl_cache_op_ex_q;
reg        ctrl_cache_is_d_ex_q;
reg        ctrl_cache_is_sec_ex_q;
reg [1:0]  ctrl_mem_size_ex_q;
reg        ctrl_mem_signed_ex_q;
reg        ctrl_endian_be_ex_q, ctrl_endian_swap_en_ex_q;
reg [63:0] ctrl_watchlo_ex_q;
reg [31:0] ctrl_watchhi_ex_q;
reg        ctrl_dcache_bypass_ex_q, ctrl_tlb_bypass_ex_q;
reg [63:0] ctrl_rs2data_ex_q;

assign memop_ghost_rf =
    ctrl_stall_rf &&
    (dec_is_load_rf  || dec_is_store_rf || dec_is_ldl_rf  || dec_is_ldr_rf ||
     dec_is_sdl_rf   || dec_is_sdr_rf    || dec_is_lwl_rf  || dec_is_lwr_rf ||
     dec_is_swl_rf   || dec_is_swr_rf    || dec_is_ll_rf   || dec_is_sc_rf  ||
     dec_is_cache_rf);

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        ctrl_is_load_ex_q        <= 1'b0;
        ctrl_is_fpu_ld_ex_q      <= 1'b0;
        ctrl_is_store_ex_q       <= 1'b0;
        ctrl_is_ldl_ex_q         <= 1'b0;
        ctrl_is_ldr_ex_q         <= 1'b0;
        ctrl_is_sdl_ex_q         <= 1'b0;
        ctrl_is_sdr_ex_q         <= 1'b0;
        ctrl_is_lwl_ex_q         <= 1'b0;
        ctrl_is_lwr_ex_q         <= 1'b0;
        ctrl_is_swl_ex_q         <= 1'b0;
        ctrl_is_swr_ex_q         <= 1'b0;
        ctrl_is_ll_ex_q          <= 1'b0;
        ctrl_is_sc_ex_q          <= 1'b0;
        ctrl_sc_rt_ex_q          <= 5'd0;
        ctrl_is_cache_ex_q       <= 1'b0;
        ctrl_cache_op_ex_q       <= 3'd0;
        ctrl_cache_is_d_ex_q     <= 1'b0;
        ctrl_cache_is_sec_ex_q   <= 1'b0;
        ctrl_rt_ex_q             <= 5'd0;
        ctrl_mem_size_ex_q       <= 2'd0;
        ctrl_mem_signed_ex_q     <= 1'b0;
        ctrl_endian_be_ex_q      <= 1'b0;
        ctrl_endian_swap_en_ex_q <= 1'b0;
        ctrl_watchlo_ex_q        <= 64'd0;
        ctrl_watchhi_ex_q        <= 32'd0;
        ctrl_dcache_bypass_ex_q  <= 1'b0;
        ctrl_tlb_bypass_ex_q     <= 1'b0;
        ctrl_rs2data_ex_q        <= 64'd0;
        ctrl_reexec_ex_q         <= 1'b0;
        ctrl_br_likely_ex_q      <= 1'b0;
        ctrl_instr_ex_q          <= 32'd0;
    end else if (ctrl_flush_ex) begin
        ctrl_is_load_ex_q  <= 1'b0;
        ctrl_is_fpu_ld_ex_q <= 1'b0;
        ctrl_is_store_ex_q <= 1'b0;

        ctrl_is_ldl_ex_q   <= 1'b0;
        ctrl_is_ldr_ex_q   <= 1'b0;
        ctrl_is_sdl_ex_q   <= 1'b0;
        ctrl_is_sdr_ex_q   <= 1'b0;
        ctrl_is_lwl_ex_q   <= 1'b0;
        ctrl_is_lwr_ex_q   <= 1'b0;
        ctrl_is_swl_ex_q   <= 1'b0;
        ctrl_is_swr_ex_q   <= 1'b0;
        ctrl_is_ll_ex_q    <= 1'b0;
        ctrl_is_sc_ex_q    <= 1'b0;
        ctrl_is_cache_ex_q <= 1'b0;
        ctrl_instr_ex_q    <= 32'd0;

        ctrl_br_likely_ex_q <= 1'b0;
    end else if (!ctrl_stall_ex) begin

        ctrl_is_load_ex_q        <= (ctrl_br_likely_nullify || memop_ghost_rf) ? 1'b0 : dec_is_load_rf;
        ctrl_is_fpu_ld_ex_q      <= (ctrl_br_likely_nullify || memop_ghost_rf) ? 1'b0 : dec_is_fpu_ld_rf;
        ctrl_is_store_ex_q       <= (ctrl_br_likely_nullify || memop_ghost_rf) ? 1'b0 : dec_is_store_rf;
        ctrl_is_ldl_ex_q         <= (ctrl_br_likely_nullify || memop_ghost_rf) ? 1'b0 : dec_is_ldl_rf;
        ctrl_is_ldr_ex_q         <= (ctrl_br_likely_nullify || memop_ghost_rf) ? 1'b0 : dec_is_ldr_rf;
        ctrl_is_sdl_ex_q         <= (ctrl_br_likely_nullify || memop_ghost_rf) ? 1'b0 : dec_is_sdl_rf;
        ctrl_is_sdr_ex_q         <= (ctrl_br_likely_nullify || memop_ghost_rf) ? 1'b0 : dec_is_sdr_rf;
        ctrl_is_lwl_ex_q         <= (ctrl_br_likely_nullify || memop_ghost_rf) ? 1'b0 : dec_is_lwl_rf;
        ctrl_is_lwr_ex_q         <= (ctrl_br_likely_nullify || memop_ghost_rf) ? 1'b0 : dec_is_lwr_rf;
        ctrl_is_swl_ex_q         <= (ctrl_br_likely_nullify || memop_ghost_rf) ? 1'b0 : dec_is_swl_rf;
        ctrl_is_swr_ex_q         <= (ctrl_br_likely_nullify || memop_ghost_rf) ? 1'b0 : dec_is_swr_rf;
         ctrl_is_ll_ex_q          <= (ctrl_br_likely_nullify || memop_ghost_rf) ? 1'b0 : dec_is_ll_rf;
         ctrl_is_sc_ex_q          <= (ctrl_br_likely_nullify || memop_ghost_rf) ? 1'b0 : dec_is_sc_rf;
         ctrl_is_cache_ex_q       <= (ctrl_br_likely_nullify || memop_ghost_rf) ? 1'b0 : dec_is_cache_rf;
         ctrl_sc_rt_ex_q          <= dec_rt_rf;
         ctrl_cache_op_ex_q       <= dec_cache_op_rf;
        ctrl_cache_is_d_ex_q     <= dec_cache_is_d_rf;
        ctrl_cache_is_sec_ex_q   <= dec_cache_is_sec_rf;
         ctrl_rt_ex_q             <= dec_rt_rf;
         ctrl_instr_ex_q          <= dec_instr_rf;
        ctrl_mem_size_ex_q       <= dec_mem_size_rf;
        ctrl_mem_signed_ex_q     <= dec_mem_signed_rf;
        ctrl_endian_be_ex_q      <= cp0_config_be_rf ^ ctrl_reverse_endian_rf;
        ctrl_endian_swap_en_ex_q <= ctrl_reverse_endian_rf;
        ctrl_watchlo_ex_q        <= ctrl_watchlo_rf;
        ctrl_watchhi_ex_q        <= ctrl_watchhi_rf;
        ctrl_dcache_bypass_ex_q  <= ctrl_dcache_bypass_rf;
        ctrl_tlb_bypass_ex_q     <= ctrl_tlb_bypass_rf;
        ctrl_rs2data_ex_q        <= rs2data_store_rf;

         ctrl_reexec_ex_q         <= (is_reexec_rf && (dec_is_ll_rf || dec_is_sc_rf)) ||
                                     (is_reexec_rf && !dec_is_load_rf && !dec_is_store_rf) ||

                                     (ctrl_stall_rf && is_reexec_rf &&
                                      dec_is_load_rf &&
                                      (pipe_rs1addr_rf == ctrl_rt_ex_q)) ||

                                     (ctrl_stall_rf &&
                                      (load_use_hazard || cp0_hazard_stall || mfc0_dep_hazard));

        ctrl_br_likely_ex_q      <= ctrl_reexec_rf ? ctrl_br_likely_ex_q : dec_is_branch_likely_rf;
    end
end

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        ctrl_is_cache_df_q    <= 1'b0;
        ctrl_cache_op_df_q    <= 3'd0;
        ctrl_cache_is_d_df_q  <= 1'b0;
        ctrl_cache_is_sec_df_q <= 1'b0;
        ctrl_cache_done_q     <= 1'b0;
    end else if (ctrl_flush_df) begin

        ctrl_is_cache_df_q    <= 1'b0;
        ctrl_cache_done_q     <= 1'b0;
    end else if (!ctrl_stall_df) begin
        ctrl_is_cache_df_q    <= ctrl_is_cache_ex_q;
        ctrl_cache_op_df_q    <= ctrl_cache_op_ex_q;
        ctrl_cache_is_d_df_q  <= ctrl_cache_is_d_ex_q;
        ctrl_cache_is_sec_df_q <= ctrl_cache_is_sec_ex_q;

        ctrl_cache_done_q     <= ctrl_is_cache_ex_q;
    end else begin
        ctrl_cache_done_q     <= 1'b0;
    end
end

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        load_use_df_q    <= 1'b0;
        load_use_rt_df_q <= 5'd0;
        load_use_tag_df_q <= 8'd0;
        load_use_ds_q    <= 1'b0;
        load_use_rt_ds_q <= 5'd0;
        load_use_tag_ds_q <= 8'd0;
        load_use_tc_q    <= 1'b0;
        load_use_rt_tc_q <= 5'd0;
        load_use_tag_tc_q <= 8'd0;
    end else begin

        if (!ctrl_flush_df && !ctrl_stall_df) begin
            load_use_df_q    <= (ctrl_is_load_ex_q || ctrl_is_sc_ex_q) && !ctrl_memop_rep_ex;
            load_use_rt_df_q <= ctrl_rt_ex_q;
            load_use_tag_df_q <= alu_inst_tag_ex;
        end

        if (!ctrl_stall_ds) begin
            load_use_ds_q    <= load_use_df_q;
            load_use_rt_ds_q <= load_use_rt_df_q;
            load_use_tag_ds_q <= load_use_tag_df_q;
        end

        if (ctrl_flush_tc) begin
            load_use_tc_q    <= 1'b0;
            load_use_rt_tc_q <= 5'd0;
            load_use_tag_tc_q <= 8'd0;
        end else if (!ctrl_stall_tc) begin
            if (!ctrl_stall_ds) begin
                load_use_tc_q    <= load_use_ds_q;
                load_use_rt_tc_q <= load_use_rt_ds_q;
                load_use_tag_tc_q <= load_use_tag_ds_q;
            end else begin
                load_use_tc_q    <= 1'b0;
                load_use_rt_tc_q <= 5'd0;
                load_use_tag_tc_q <= 8'd0;
            end
        end
    end
end

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        is_ll_df_q  <= 1'b0;  is_sc_df_q  <= 1'b0;  sc_rt_df_q  <= 5'd0;
        is_ll_ds_q  <= 1'b0;  is_sc_ds_q  <= 1'b0;  sc_rt_ds_q  <= 5'd0;
        is_ll_tc_q  <= 1'b0;  is_sc_tc_q  <= 1'b0;  sc_rt_tc_q  <= 5'd0;
    end else begin

        if (ctrl_flush_df) begin

            is_ll_df_q  <= 1'b0;
            is_sc_df_q  <= 1'b0;
            sc_rt_df_q  <= 5'd0;
        end else if (!ctrl_stall_df) begin

            is_ll_df_q  <= ctrl_is_ll_ex_q && !ctrl_memop_rep_ex;
            is_sc_df_q  <= ctrl_is_sc_ex_q && !ctrl_memop_rep_ex;
            sc_rt_df_q  <= ctrl_sc_rt_ex_q;
        end

        if (ctrl_flush_ds) begin
            is_ll_ds_q  <= 1'b0;
            is_sc_ds_q  <= 1'b0;
            sc_rt_ds_q  <= 5'd0;
        end else if (!ctrl_stall_ds) begin
            is_ll_ds_q  <= is_ll_df_q;
            is_sc_ds_q  <= is_sc_df_q;
            sc_rt_ds_q  <= sc_rt_df_q;
        end

        if (ctrl_flush_tc) begin
            is_ll_tc_q  <= 1'b0;
            is_sc_tc_q  <= 1'b0;
            sc_rt_tc_q  <= 5'd0;
        end else if (!ctrl_stall_tc) begin
            if (!ctrl_stall_ds) begin
                is_ll_tc_q  <= is_ll_ds_q;
                is_sc_tc_q  <= is_sc_ds_q;
                sc_rt_tc_q  <= sc_rt_ds_q;
            end else begin
                is_ll_tc_q  <= 1'b0;
                is_sc_tc_q  <= 1'b0;
                sc_rt_tc_q  <= 5'd0;
            end
        end
    end
end

assign ctrl_pipe_ll_tc = is_ll_tc_q && lsu_load_tc && !ctrl_flush_tc;

assign ctrl_pipe_sc_tc = is_sc_tc_q && !ctrl_flush_tc && !ctrl_stall_tc;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        br_likely_pending_q <= 1'b0;
        br_likely_target_q  <= 64'd0;
        br_defer_pc_q       <= 64'd0;
    end else if (flush_exception_tc || eret_ex_q) begin

        br_likely_pending_q <= 1'b0;
        br_likely_target_q  <= 64'd0;
        br_defer_pc_q       <= 64'd0;
    end else begin
        if (branch_need_defer) begin

            br_likely_pending_q <= 1'b1;
            br_likely_target_q  <= alu_branch_target_ex;
            br_defer_pc_q       <= alu_branch_pc_ex;
        end else if (br_likely_delay_slot_fetched) begin

            br_likely_pending_q <= 1'b0;
        end

        if (br_likely_taken)
            br_likely_taken_sticky_q <= 1'b1;
        else if (!ctrl_flush_ex && !ctrl_stall_ex)
            br_likely_taken_sticky_q <= 1'b0;
    end
end

assign ctrl_is_load_ex        = ctrl_is_load_ex_q;
assign ctrl_is_store_ex       = ctrl_is_store_ex_q;
assign ctrl_is_fpu_ld_ex      = ctrl_is_fpu_ld_ex_q;

assign ctrl_sc_store_ok_ds = !is_sc_ds_q || cp0_ll_bit;
assign ctrl_is_ldl_ex         = ctrl_is_ldl_ex_q;
assign ctrl_is_ldr_ex         = ctrl_is_ldr_ex_q;
assign ctrl_is_sdl_ex         = ctrl_is_sdl_ex_q;
assign ctrl_is_sdr_ex         = ctrl_is_sdr_ex_q;
assign ctrl_is_lwl_ex         = ctrl_is_lwl_ex_q;
assign ctrl_is_lwr_ex         = ctrl_is_lwr_ex_q;
assign ctrl_is_swl_ex         = ctrl_is_swl_ex_q;
assign ctrl_is_swr_ex         = ctrl_is_swr_ex_q;
assign ctrl_rt_ex             = ctrl_rt_ex_q;
assign ctrl_mem_size_ex       = ctrl_mem_size_ex_q;
assign ctrl_mem_signed_ex     = ctrl_mem_signed_ex_q;
assign ctrl_endian_be_ex      = ctrl_endian_be_ex_q;
assign ctrl_endian_swap_en_ex = ctrl_endian_swap_en_ex_q;
assign ctrl_watchlo_ex        = ctrl_watchlo_ex_q;
assign ctrl_watchhi_ex        = ctrl_watchhi_ex_q;
assign ctrl_dcache_bypass_ex  = ctrl_dcache_bypass_ex_q;
assign ctrl_tlb_bypass_ex     = ctrl_tlb_bypass_ex_q;
assign ctrl_rs2data_ex        = ctrl_rs2data_ex_q;
assign ctrl_reexec_ex         = ctrl_reexec_ex_q;
assign ctrl_reexec_same_rf    = is_reexec_rf;

assign ctrl_cache_tlb_lookup_df = ctrl_is_cache_df_q && !ctrl_cache_is_sec_df_q;
assign ctrl_cache_conflict_df   = ctrl_cache_dcache_conflict;
assign ctrl_cache_req_df    = ctrl_cache_tlb_lookup_df &&
                              !ctrl_cache_dcache_conflict;
assign ctrl_is_cache_ex     = ctrl_is_cache_ex_q;
assign ctrl_cache_op_df     = ctrl_cache_op_df_q;
assign ctrl_cache_is_d_df   = ctrl_cache_is_d_df_q;

wire ctrl_cache_is_sec_df = ctrl_cache_is_sec_df_q;
wire ctrl_cache_op_active = ctrl_is_cache_df_q && !ctrl_cache_is_sec_df &&
                            cacheop_ready &&
                            !ctrl_cache_dcache_conflict && !ctrl_flush_df;

wire ctrl_cache_idx_wbinv, ctrl_cache_hit_wbinv, ctrl_cache_hit_wb;
assign ctrl_cache_idx_inv   = ctrl_cache_op_active && (ctrl_cache_op_df_q == 3'd0) && !ctrl_cache_is_d_df_q;
assign ctrl_cache_idx_wbinv = ctrl_cache_op_active && (ctrl_cache_op_df_q == 3'd0) &&  ctrl_cache_is_d_df_q;
assign ctrl_cache_idx_sttag = ctrl_cache_op_active && (ctrl_cache_op_df_q == 3'd2);
assign ctrl_cache_idx_ldtag = ctrl_cache_op_active && (ctrl_cache_op_df_q == 3'd1);
assign ctrl_cache_hit_inv   = ctrl_cache_op_active && (ctrl_cache_op_df_q == 3'd4);
assign ctrl_cache_hit_wbinv = ctrl_cache_op_active && (ctrl_cache_op_df_q == 3'd5) && ctrl_cache_is_d_df_q;
assign ctrl_cache_hit_wb    = ctrl_cache_op_active && (ctrl_cache_op_df_q == 3'd6) && ctrl_cache_is_d_df_q;

assign ctrl_cache_stall     = cacheop_wb_busy || icache_fill_busy;

assign ctrl_cache_taglo_wr  = cp0_taglo_rf;

endmodule
