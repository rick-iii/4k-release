// ============================================================================
// RICK-III 4k Processor Release
// RELEASE   : 0.1 (Pre-release)
// SOURCE    : rtl/core/pipe.v
// ============================================================================
`timescale 1ns / 1ps

module pipe (
    input  wire                     clk,
    input  wire                     rst_n,

    input  wire [31:0]              ifu_instr_is,
    input  wire [63:0]              ifu_pc_if,
    input  wire                     ifu_addr_misaligned_if,
    input  wire                     ifu_watch_raw_if,
    input  wire                     ifu_vcei_raw_if,
    input  wire                     ifu_ibe_raw_if,
    input  wire                     ifu_tlbl_raw_if,
    input  wire                     ifu_tlbl_invalid_raw_if,
    input  wire                     ifu_tlb_bypass_if,

    input  wire                     alu_branch_taken_ex,
    input  wire [63:0]              alu_branch_target_ex,
    input  wire [63:0]              alu_branch_pc_ex,
    input  wire [63:0]              alu_pc_rf,
    input  wire                     alu_addr_misaligned_ex,
    input  wire                     alu_overflow_ex,
    input  wire                     alu_overflow_d_out,
    input  wire                     alu_trap_ex,
    input  wire                     alu_trap_d_out,

    input  wire                     lsu_addr_misaligned_tc,
    input  wire                     lsu_addr_xkbad_tc,
    input  wire                     lsu_tc_reexec,
    input  wire                     lsu_mod_raw_tc,
    input  wire                     lsu_watch_raw_tc,
    input  wire                     lsu_vced_raw_tc,
    input  wire                     lsu_dbe_raw_tc,
    input  wire                     lsu_tlb_raw_tc,
    input  wire                     lsu_tlb_invalid_raw_tc,
    input  wire                     lsu_store_tc,
    input  wire                     lsu_store_req_tc,
    input  wire [63:0]              lsu_badvaddr_tc,
    input  wire [63:0]              lsu_pc_tc,
    input  wire [63:0]              lsu_pc_ds,
    input  wire [63:0]              lsu_df_pc_q,
    input  wire                     lsu_tlb_bypass_df,
    input  wire                     lsu_tlb_bypass_tc,

    input wire [63:0]               lsu_alu_result_tc,
    input wire [4:0]                lsu_alu_rd_tc,
    input wire                      lsu_alu_regwrite_tc,

    input wire [63:0]               lsu_mdu_lo_tc,
    input wire [63:0]               lsu_mdu_hi_tc,
    input wire [4:0]                lsu_mdu_rd_tc,
    input wire                      lsu_mdu_regwrite_tc,

    input  wire                     bus_err_d_tc,
    input  wire                     bus_store_in_flight,

    input  wire [63:0]              alu_addr_ex,

	input  wire                     ifu_stallreq_if,
    input  wire                     ifu_flushreq_is,
    input  wire                     ifu_is_capture_en,
    input  wire                     ifu_is_new_fetch,
    input  wire                     lsu_stallreq_df,
    input  wire                     lsu_dcache_req_df,
    input  wire                     lsu_stallreq_tc,
    input  wire                     cacheop_wb_busy,
    input  wire                     cacheop_refill_block,
    input  wire                     icache_fill_busy,
    input  wire                     dcache_refill_busy,
    input  wire                     lsu_flushreq_df,
    input  wire                     alu_flushreq_ex,

    input  wire                     mdu_stallreq_ex,
    input  wire                     mdu_slipreq_rf,
    input  wire                     mdu_prod_pending,
    input  wire [63:0]              mdu_lo_ex,
    input  wire [63:0]              mdu_hi_ex,
    input  wire [4:0]               mdu_rd_ex,
    input  wire                     mdu_regwrite_ex,
    input  wire [7:0]               pipe_alu_inst_tag_ex,

    output wire [63:0]              mdu_wb_result_ex,
    output wire [4:0]               mdu_wb_rd_ex,
    output wire                     mdu_wb_regwrite_ex,

    input  wire [63:0]              cp0_epc_rf,
    input  wire [63:0]              cp0_error_epc_rf,
    input  wire [31:0]              cp0_status_rf,
    input  wire                     cp0_ll_bit,
    input  wire [63:0]              cp0_taglo_rf,
    input  wire [31:0]              cp0_cause_rf,
    input  wire [2:0]               cp0_config_k0_rf,
    input  wire                     cp0_config_be_rf,
    input  wire [2:0]               tlb_c_if,
    input  wire [63:0]              cp0_watchlo_rf,
    input  wire [31:0]              cp0_watchhi_rf,
    input  wire                     cp0_int_pending,

    input  wire                     tlb_hit_df,

    input  wire [63:0]              tlb_paddr_df_raw,

    input  wire [63:0]              regfile_rs1data_rf,
    input  wire [63:0]              regfile_rs2data_rf,
    input  wire [63:0]              alu_result_ex,
    input  wire [4:0]               alu_rd_ex,
    input  wire                     alu_regwrite_ex,
    input  wire [63:0]              lsu_load_data_tc,
    input  wire [4:0]               lsu_rt_tc,
    input  wire                     lsu_load_tc,

    input  wire                     lsu_load_ds,
    input  wire                     lsu_load_ds_unalign,
    input  wire [4:0]               lsu_load_rt_ds,
    input  wire [63:0]              lsu_load_data_ds,
    input  wire                     lsu_fpu_load_tc,
    input  wire                     fpu_stallreq_rf,
    input  wire                     fpu_exc_req,
    input  wire [63:0]              fpu_exc_epc,
    input  wire                     fpu_exc_bd,
    input  wire                     fpu_fpe_req,
    input  wire [63:0]              fpu_fpe_epc,
    input  wire                     fpu_fpe_bd,
    input  wire                     fpu_inflight,
    input  wire                     fpu_store_sel_rf,
    input  wire [63:0]              fpu_store_data_rf,

    output wire [4:0]               pipe_rs1addr_rf,
    output wire [4:0]               pipe_rs2addr_rf,

    output wire [63:0]              pipe_pc_if,
    output wire [31:0]              pipe_instr_rf,
    output wire [6:0]               pipe_opcode_rf,
    output wire [4:0]               pipe_rs_rf, pipe_rt_rf, pipe_rd_rf,
    output wire [15:0]              pipe_imm_rf,
    output wire [25:0]              pipe_target_rf,
    output wire [5:0]               pipe_funct_rf,
    output wire [4:0]               pipe_shamt_rf,
    output wire                     pipe_is_branch_rf,
    output wire                     pipe_is_load_rf,
    output wire                     pipe_is_store_rf,
    output wire                     pipe_is_fpu_ld_ex,
    output wire                     pipe_fpu_family_rf,
    output wire                     in_delay_slot,
    output wire                     pipe_is_alu_rf,
    output wire                     pipe_is_mdu_rf,
    output wire                     pipe_is_cp0_rf,
    output wire [1:0]               pipe_mem_size_rf,
    output wire                     pipe_mem_signed_rf,

    output wire [63:0]              pipe_rs1data_rf,
    output wire [63:0]              pipe_rs2data_rf,

    output wire                     pipe_exc_rf,
    output wire [4:0]               pipe_exc_code_rf,
    output wire [63:0]              pipe_badvaddr_rf,
    output wire                     pipe_badvaddr_we_rf,
    output wire [63:0]              pipe_epc_rf,
    output wire                     pipe_bd_rf,
    output wire [1:0]               pipe_cop_num_rf,
    output wire                     pipe_cp0_rd_rf,
    output wire [4:0]               pipe_cp0_addr_rf,
    output wire                     pipe_cp0_wr_tc,
    output wire [4:0]               pipe_cp0_waddr_tc,
    output wire [63:0]              pipe_cp0_wdata_tc,

    output wire                     pipe_cp0_fwd_wr_ex,
    output wire [4:0]               pipe_cp0_fwd_addr_ex,
    output wire [63:0]              pipe_cp0_fwd_data_ex,
    output wire                     pipe_cp0_fwd_wr_df,
    output wire [4:0]               pipe_cp0_fwd_addr_df,
    output wire [63:0]              pipe_cp0_fwd_data_df,
    output wire                     pipe_cp0_fwd_wr_ds,
    output wire [4:0]               pipe_cp0_fwd_addr_ds,
    output wire [63:0]              pipe_cp0_fwd_data_ds,
    output wire                     pipe_cp0_fwd_wr_tc,
    output wire [4:0]               pipe_cp0_fwd_addr_tc,
    output wire [63:0]              pipe_cp0_fwd_data_tc,
    output wire                     pipe_eret_tc,
    output wire                     pipe_eret_ex,
    output wire                     pipe_tlbr_tc,
    output wire                     pipe_tlbp_tc,
    output wire                     pipe_tlbwr_tc,
    output wire                     pipe_tlbwi_tc,
    output wire                     pipe_ll_tc,
    output wire                     pipe_sc_tc,

    output wire                     ctrl_cache_req_df,
    output wire                     ctrl_cache_probe_df,
    output wire                     ctrl_cache_tlb_lookup_df,    output wire                     ctrl_is_cache_ex,
    output wire [2:0]               ctrl_cache_op_df,
    output wire                     ctrl_cache_is_d_df,
    output wire                     ctrl_cache_idx_inv,
    output wire                     ctrl_cache_idx_sttag,
    output wire                     ctrl_cache_idx_ldtag,
    output wire                     ctrl_cache_hit_inv,
    output wire                     ctrl_cache_stall,
    output wire [63:0]              ctrl_cache_taglo_wr,
    output reg  [63:0]              cacheop_addr_df,
    output wire [63:0]              cacheop_paddr_df,

    output wire                     cacheop_tlb_bypass_o,

    output wire                     pipe_icache_bypass_rf,
    output wire                     pipe_dcache_bypass_rf,
    output wire                     pipe_tlb_bypass_rf,
    output wire                     pipe_dcache_bypass_df,
    output wire                     pipe_tlb_bypass_df,
    output wire                     pipe_endian_be_rf,
    output wire                     pipe_endian_swap_en_rf,
    output wire [63:0]              pipe_watchlo_rf,
    output wire [31:0]              pipe_watchhi_rf,

    output wire                     pipe_flush_if,
    output wire                     pipe_flush_is,
    output wire                     pipe_flush_rf,
    output wire                     pipe_flush_ex,
    output wire                     pipe_flush_df,
    output wire                     pipe_flush_ds,
    output wire                     pipe_flush_tc,

    output wire                     pipe_br_likely_nullify,

    output wire                     pipe_adel_hold_ex,

    output wire                     pipe_stall_if,
    output wire                     pipe_stall_is,
    output wire                     pipe_stall_rf,
    output wire                     pipe_stall_ex,
    output wire                     pipe_stall_df,
    output wire                     pipe_stall_ds,
    output wire                     pipe_stall_tc,

    output wire                     pipe_mdu_oper_rdy_rf,
    output wire [63:0]              pipe_wb_data_tc,
    output wire [4:0]               pipe_wb_waddr_tc,
    output wire                     pipe_wb_we_tc,

    output wire                     pipe_is_load_ex,
    output wire                     pipe_is_store_ex,
    output wire                     pipe_sc_store_ok_ds,
    output wire                     pipe_is_ldl_ex,
    output wire                     pipe_is_ldr_ex,
    output wire                     pipe_is_sdl_ex,
    output wire                     pipe_is_sdr_ex,
    output wire                     pipe_is_lwl_ex,
    output wire                     pipe_is_lwr_ex,
    output wire                     pipe_is_swl_ex,
    output wire                     pipe_is_swr_ex,
    output wire [4:0]               pipe_rt_ex,
    output wire [1:0]               pipe_mem_size_ex,
    output wire                     pipe_mem_signed_ex,
    output wire                     pipe_endian_be_ex,
    output wire                     pipe_endian_swap_en_ex,
    output wire [63:0]              pipe_watchlo_ex,
    output wire [31:0]              pipe_watchhi_ex,
    output wire                     pipe_dcache_bypass_ex,
    output wire                     pipe_tlb_bypass_ex,
    output wire [63:0]              pipe_rs2data_ex,
    output wire                     pipe_reexec_ex,
    output wire                     pipe_reexec_rf,
    output wire                     pipe_memop_rep_ex,
    output wire [7:0]               pipe_inst_tag_rf
);

wire [6:0]   dec_opcode_rf;
wire [4:0]   dec_rs_rf, dec_rt_rf, dec_rd_rf;
wire         pipe_tail_busy;
wire         pipe_tail_older_busy;

wire         pipe_tail_vld_tc;
wire         pipe_front_caught_up;
wire         pipe_rf_capt_target;
wire         pipe_rf_unissued;
wire         pipe_br_redirect_pending;
wire [63:0]  pipe_br_pending_target;
wire         pipe_br_defer_pending;
wire [63:0]  pipe_br_defer_pc;
wire         pipe_mdu_oper_rdy_ctrl;
wire         pipe_ll_sc_in_window;
wire         pipe_int_pend_hold;
wire         pipe_if_exc_ready;
wire         pipe_cp0_status_wr_inflight;
wire         ctrl_cache_req_raw_df;
wire         cacheop_conflict_df;
reg          cacheop_ready_q;
reg          cacheop_grant_q;
reg          cacheop_probe_done_q;
reg          cacheop_probe_q;
wire         cacheop_exec_ready;
wire         cacheop_probe_cond;
reg  [63:0]  cacheop_paddr_q;
wire [63:0]  cacheop_paddr_comb;
wire [15:0]  dec_imm_rf;
wire [25:0]  dec_target_rf;
wire [5:0]   dec_funct_rf;
wire [4:0]   dec_shamt_rf;
wire         dec_is_branch_rf, dec_is_load_rf, dec_is_store_rf;
wire         dec_is_fpu_ld_rf, dec_fpu_family_rf;
wire         dec_is_ldl_ldr_rf, dec_is_sdl_sdr_rf;

wire [31:0]  pipe_cp0_status_eff;
wire         pipe_cp0_status_wr_pend =
    ((pipe_cp0_fwd_wr_tc == 1'b1) && (pipe_cp0_fwd_addr_tc == 5'd12)) ||
    ((pipe_cp0_fwd_wr_ds == 1'b1) && (pipe_cp0_fwd_addr_ds == 5'd12)) ||
    ((pipe_cp0_fwd_wr_df == 1'b1) && (pipe_cp0_fwd_addr_df == 5'd12)) ||
    ((pipe_cp0_fwd_wr_ex == 1'b1) && (pipe_cp0_fwd_addr_ex == 5'd12));
wire [63:0]  pipe_cp0_status_wr_data =
    ((pipe_cp0_fwd_wr_tc == 1'b1) && (pipe_cp0_fwd_addr_tc == 5'd12)) ? pipe_cp0_fwd_data_tc :
    ((pipe_cp0_fwd_wr_ds == 1'b1) && (pipe_cp0_fwd_addr_ds == 5'd12)) ? pipe_cp0_fwd_data_ds :
    ((pipe_cp0_fwd_wr_df == 1'b1) && (pipe_cp0_fwd_addr_df == 5'd12)) ? pipe_cp0_fwd_data_df :
    ((pipe_cp0_fwd_wr_ex == 1'b1) && (pipe_cp0_fwd_addr_ex == 5'd12)) ? pipe_cp0_fwd_data_ex :
                                                                         64'd0;
assign pipe_cp0_status_eff = pipe_cp0_status_wr_pend ? pipe_cp0_status_wr_data[31:0]
                                                     : cp0_status_rf;
wire         dec_is_ldl_rf, dec_is_ldr_rf, dec_is_sdl_rf, dec_is_sdr_rf;
wire         dec_is_lwl_rf, dec_is_lwr_rf, dec_is_swl_rf, dec_is_swr_rf;
wire         dec_is_ll_rf, dec_is_sc_rf;
wire         dec_is_cache_rf;
wire [2:0]   dec_cache_op_rf;
wire         dec_cache_is_d_rf;
wire         dec_cache_is_sec_rf;
wire         dec_is_alu_rf, dec_is_mdu_rf, dec_is_cp0_rf;
wire         dec_is_cp0_rd_rf, dec_is_cp0_wr_rf;
         wire         dec_is_eret_rf, dec_is_tlbr_rf, dec_is_tlbp_rf, dec_is_tlbwr_rf, dec_is_tlbwi_rf;
wire         dec_is_sync_rf;
wire         dec_is_branch_likely_rf;
wire [1:0]   dec_mem_size_rf;
wire         dec_mem_signed_rf;
wire         dec_syscall_exc_rf, dec_break_exc_rf, dec_reserved_exc_rf;
wire         dec_cop_unusable_exc_rf, dec_trap_exc_rf;
wire         dec_is_64bit_rf, dec_cop0_exc_rf, dec_is_cache_exc_rf;
wire         dec_is_64bit_comb_rf, dec_is_cop0_comb_rf, dec_is_cop_comb_rf;

wire         dec_syscall_exc_comb, dec_break_exc_comb, dec_reserved_exc_comb;
wire         dec_ovtrap_capable_comb;
wire         pipe_dec_exc_drain;
wire         pipe_dec_exc_hold2;
wire [1:0]   dec_cop_num_rf;
wire         dec_cop_rf_stage_rf;
wire [31:0]  dec_instr_rf;

wire         exc_exc_rf;
wire         pipe_reexec_same_rf;
wire         exc_bd_rf;
wire         exc_tlb_invalid_rf;
wire [1:0]   exc_cop_num_rf;
wire [4:0]   exc_exc_code_rf;
wire [63:0]  exc_badvaddr_rf;
wire         exc_badvaddr_we_rf;
wire [63:0]  exc_epc_rf;

wire ctrl_icache_bypass;
wire ctrl_dcache_bypass;
wire ctrl_tlb_bypass;
wire ctrl_endian_be;
wire ctrl_endian_swap_en;
wire ctrl_watchlo_en;
wire ctrl_watchhi_en;

wire [63:0] ctrl_rs1data_rf, ctrl_rs2data_rf;

pipe_dec u_pipe_dec (
    .clk                    (clk),
    .rst_n                  (rst_n),
    .ifu_instr_is           (ifu_instr_is),
    .ifu_stallreq_if        (ifu_stallreq_if),
    .pipe_flush_rf          (pipe_flush_rf),
    .pipe_flush_ex          (pipe_flush_ex),
    .pipe_stall_rf          (pipe_stall_rf),

    .dec_opcode_rf          (dec_opcode_rf),
    .dec_rs_rf              (dec_rs_rf),
    .dec_rt_rf              (dec_rt_rf),
    .dec_rd_rf              (dec_rd_rf),
    .dec_imm_rf             (dec_imm_rf),
    .dec_target_rf          (dec_target_rf),
    .dec_funct_rf           (dec_funct_rf),
    .dec_shamt_rf           (dec_shamt_rf),

    .dec_is_branch_rf       (dec_is_branch_rf),
    .dec_is_load_rf         (dec_is_load_rf),
    .dec_is_store_rf        (dec_is_store_rf),
    .dec_fpu_family_rf      (dec_fpu_family_rf),
    .dec_is_fpu_ld_rf       (dec_is_fpu_ld_rf),
    .dec_is_alu_rf          (dec_is_alu_rf),
    .dec_is_mdu_rf          (dec_is_mdu_rf),
    .dec_is_cp0_rf          (dec_is_cp0_rf),
    .dec_is_cp0_rd_rf       (dec_is_cp0_rd_rf),
    .dec_is_cp0_wr_rf       (dec_is_cp0_wr_rf),
    .dec_is_eret_rf         (dec_is_eret_rf),
    .dec_is_branch_likely_rf(dec_is_branch_likely_rf),
    .dec_is_tlbr_rf         (dec_is_tlbr_rf),
    .dec_is_tlbp_rf         (dec_is_tlbp_rf),
    .dec_is_tlbwr_rf        (dec_is_tlbwr_rf),
    .dec_is_tlbwi_rf        (dec_is_tlbwi_rf),
    .dec_is_sync_rf         (dec_is_sync_rf),
    .dec_is_ldl_ldr_rf      (dec_is_ldl_ldr_rf),
    .dec_is_sdl_sdr_rf      (dec_is_sdl_sdr_rf),
    .dec_is_ldl_rf          (dec_is_ldl_rf),
    .dec_is_ldr_rf          (dec_is_ldr_rf),
    .dec_is_sdl_rf          (dec_is_sdl_rf),
    .dec_is_sdr_rf          (dec_is_sdr_rf),
    .dec_is_lwl_rf          (dec_is_lwl_rf),
    .dec_is_lwr_rf          (dec_is_lwr_rf),
    .dec_is_swl_rf          (dec_is_swl_rf),
    .dec_is_swr_rf          (dec_is_swr_rf),
    .dec_is_ll_rf           (dec_is_ll_rf),
    .dec_is_sc_rf           (dec_is_sc_rf),
    .dec_is_cache_rf        (dec_is_cache_rf),
    .dec_cache_op_rf        (dec_cache_op_rf),
    .dec_cache_is_d_rf      (dec_cache_is_d_rf),
    .dec_cache_is_sec_rf    (dec_cache_is_sec_rf),

    .dec_mem_size_rf        (dec_mem_size_rf),
    .dec_mem_signed_rf      (dec_mem_signed_rf),

    .dec_syscall_exc_rf     (dec_syscall_exc_rf),
    .dec_break_exc_rf       (dec_break_exc_rf),
    .dec_reserved_exc_rf    (dec_reserved_exc_rf),
    .dec_cop_unusable_exc_rf (dec_cop_unusable_exc_rf),
    .dec_cop_num_rf         (dec_cop_num_rf),
    .dec_cop_rf_stage_rf    (dec_cop_rf_stage_rf),
    .dec_trap_exc_rf        (dec_trap_exc_rf),
    .dec_is_64bit_rf        (dec_is_64bit_rf),
    .dec_cop0_exc_rf        (dec_cop0_exc_rf),
    .dec_is_cache_exc_rf    (dec_is_cache_exc_rf),
    .dec_is_64bit_comb_rf   (dec_is_64bit_comb_rf),
    .dec_is_cop0_comb_rf    (dec_is_cop0_comb_rf),
    .dec_is_cop_comb_rf     (dec_is_cop_comb_rf),
    .dec_syscall_exc_comb_out (dec_syscall_exc_comb),
    .dec_break_exc_comb_out   (dec_break_exc_comb),
    .dec_reserved_exc_comb_out(dec_reserved_exc_comb),
    .dec_ovtrap_capable_comb_out(dec_ovtrap_capable_comb),
    .dec_instr_rf           (dec_instr_rf)
);

pipe_exc u_pipe_exc (
    .clk                    (clk),
    .rst_n                  (rst_n),
    .ifu_addr_misaligned_if (ifu_addr_misaligned_if),
    .ifu_is_capture_en      (ifu_is_capture_en),
    .ifu_is_new_fetch       (ifu_is_new_fetch),
    .ifu_watch_raw_if       (ifu_watch_raw_if),
    .ifu_vcei_raw_if        (ifu_vcei_raw_if),
    .ifu_ibe_raw_if         (ifu_ibe_raw_if),
    .ctrl_pc_if             (pipe_pc_if),
    .ifu_tlbl_raw_if        (ifu_tlbl_raw_if),
    .ifu_tlbl_invalid_raw_if (ifu_tlbl_invalid_raw_if),
    .ifu_tlb_bypass_if      (ifu_tlb_bypass_if),
    .ifu_pc_if              (ifu_pc_if),
    .ifu_instr_is           (ifu_instr_is),

    .alu_addr_misaligned_ex (alu_addr_misaligned_ex),
    .alu_overflow_ex        (alu_overflow_ex),
    .alu_overflow_d_out     (alu_overflow_d_out),
    .alu_trap_ex            (alu_trap_ex),
    .alu_trap_d_out         (alu_trap_d_out),
    .alu_addr_ex            (alu_addr_ex),
    .alu_branch_target_ex   (alu_branch_target_ex),
    .alu_flushreq_ex        (alu_flushreq_ex),

    .dec_syscall_exc_rf     (dec_syscall_exc_rf),
    .dec_break_exc_rf       (dec_break_exc_rf),
    .dec_reserved_exc_rf    (dec_reserved_exc_rf),
    .dec_cop_unusable_exc_rf (dec_cop_unusable_exc_rf),
    .dec_cop_num_rf         (dec_cop_num_rf),
    .dec_cop_rf_stage_rf    (dec_cop_rf_stage_rf),
    .dec_syscall_exc_comb_out (dec_syscall_exc_comb),
    .dec_break_exc_comb_out   (dec_break_exc_comb),
    .dec_reserved_exc_comb_out(dec_reserved_exc_comb),
    .dec_ovtrap_capable_comb_out(dec_ovtrap_capable_comb),
    .dec_opcode_rf          (dec_opcode_rf),
    .dec_is_64bit_rf        (dec_is_64bit_rf),
    .dec_is_64bit_comb_rf   (dec_is_64bit_comb_rf),
    .dec_cop0_exc_rf        (dec_cop0_exc_rf),
    .dec_is_cp0_wr_rf       (dec_is_cp0_wr_rf),
    .dec_is_cache_exc_rf    (dec_is_cache_exc_rf),
    .fpu_exc_req            (fpu_exc_req),
    .fpu_exc_epc            (fpu_exc_epc),
    .fpu_exc_bd             (fpu_exc_bd),
    .fpu_fpe_req            (fpu_fpe_req),
    .fpu_fpe_epc            (fpu_fpe_epc),
    .fpu_fpe_bd             (fpu_fpe_bd),
    .fpu_inflight           (fpu_inflight),
    .in_delay_slot          (in_delay_slot),
    .pipe_instr_rf          (pipe_instr_rf),

    .lsu_tlb_raw_tc        (lsu_tlb_raw_tc),
    .lsu_tlb_invalid_raw_tc (lsu_tlb_invalid_raw_tc),
    .lsu_store_tc          (lsu_store_tc),
    .lsu_store_req_tc      (lsu_store_req_tc),
    .lsu_load_tc          (lsu_load_tc),
    .lsu_addr_misaligned_tc (lsu_addr_misaligned_tc),
    .lsu_addr_xkbad_tc      (lsu_addr_xkbad_tc),
    .lsu_tc_reexec          (lsu_tc_reexec),
    .lsu_mod_raw_tc         (lsu_mod_raw_tc),
    .lsu_watch_raw_tc       (lsu_watch_raw_tc),
    .lsu_vced_raw_tc        (lsu_vced_raw_tc),
    .lsu_dbe_raw_tc         (lsu_dbe_raw_tc),
    .lsu_tlb_bypass_df      (lsu_tlb_bypass_df),
    .lsu_tlb_bypass_tc      (lsu_tlb_bypass_tc),
    .lsu_badvaddr_tc        (lsu_badvaddr_tc),
    .lsu_pc_tc              (lsu_pc_tc),
    .lsu_pc_ds              (lsu_pc_ds),
    .lsu_df_pc_q            (lsu_df_pc_q),

    .ctrl_flush_tc          (pipe_flush_tc),
    .pipe_is_branch_rf      (pipe_is_branch_rf),
    .pipe_br_likely_nullify (pipe_br_likely_nullify),
    .pipe_is_load_rf        (pipe_is_load_rf),
    .pipe_stall_rf          (pipe_stall_rf),
    .pipe_stall_is          (pipe_stall_is),
    .pipe_stall_ex          (pipe_stall_ex),
    .pipe_flush_rf          (pipe_flush_rf),
    .pipe_flush_ex          (pipe_flush_ex),
    .pipe_flush_is          (pipe_flush_is),
    .pipe_flush_df          (pipe_flush_df),
    .pipe_flush_ds          (pipe_flush_ds),
    .pipe_stall_df          (pipe_stall_df),
    .pipe_stall_ds          (pipe_stall_ds),
    .pipe_stall_tc          (pipe_stall_tc),

    .cp0_status_rf          (cp0_status_rf),
    .cp0_status_eff_rf      (pipe_cp0_status_eff),
    .cp0_watchlo_rf         (cp0_watchlo_rf),
    .cp0_watchhi_rf         (cp0_watchhi_rf),
    .cp0_int_pending        (cp0_int_pending),
    .mdu_prod_pending       (mdu_prod_pending),
    .ctrl_tail_busy         (pipe_tail_busy),
    .ctrl_tail_older_busy   (pipe_tail_older_busy),
    .ctrl_tail_vld_tc       (pipe_tail_vld_tc),
    .ctrl_eret_tc           (pipe_eret_tc),
    .cp0_status_wr_inflight (pipe_cp0_status_wr_inflight),
    .ctrl_int_pend_hold     (pipe_int_pend_hold),
    .ctrl_rf_capt_target    (pipe_rf_capt_target),
    .ctrl_rf_unissued       (pipe_rf_unissued),
    .br_redirect_pending_q  (pipe_br_redirect_pending),
    .br_pending_target_q    (pipe_br_pending_target),
    .ctrl_br_defer_pending  (pipe_br_defer_pending),
    .ctrl_br_defer_pc       (pipe_br_defer_pc),
    .ctrl_ll_sc_in_window   (pipe_ll_sc_in_window),
    .ctrl_if_exc_ready      (pipe_if_exc_ready),
    .ctrl_dec_exc_drain     (pipe_dec_exc_drain),
    .ctrl_dec_exc_hold2     (pipe_dec_exc_hold2),
    .ctrl_adel_hold_ex      (pipe_adel_hold_ex),

    .tlb_hit_df             (tlb_hit_df),

    .exc_exc_rf             (exc_exc_rf),
    .exc_exc_code_rf        (exc_exc_code_rf),
    .exc_tlb_invalid_rf     (exc_tlb_invalid_rf),
    .exc_badvaddr_rf        (exc_badvaddr_rf),
    .exc_badvaddr_we_rf     (exc_badvaddr_we_rf),
    .exc_epc_rf             (exc_epc_rf),
    .exc_bd_rf              (exc_bd_rf),
    .exc_cop_num_rf         (exc_cop_num_rf),
    .pipe_reexec_rf         (pipe_reexec_rf),
    .pipe_reexec_same_rf    (pipe_reexec_same_rf),
    .alu_pc_rf              (alu_pc_rf),
    .alu_branch_pc_ex       (alu_branch_pc_ex),
    .pipe_rt_rf             (pipe_rt_rf)
);

pipe_ctrl u_pipe_ctrl (

    .clk                    (clk),
    .rst_n                  (rst_n),

    .alu_branch_taken_ex    (alu_branch_taken_ex),
    .alu_branch_target_ex   (alu_branch_target_ex),
    .alu_branch_pc_ex       (alu_branch_pc_ex),
    .ifu_pc_if              (ifu_pc_if),
    .alu_pc_rf              (alu_pc_rf),
    .pipe_rs1addr_rf        (dec_rs_rf),
    .pipe_rs2addr_rf        (dec_rt_rf),
    .regfile_rs1data_rf     (regfile_rs1data_rf),
    .regfile_rs2data_rf     (regfile_rs2data_rf),
    .alu_result_ex          (alu_result_ex),
    .alu_rd_ex              (alu_rd_ex),
    .alu_regwrite_ex        (alu_regwrite_ex),
    .mdu_lo_ex              (mdu_lo_ex),
    .mdu_hi_ex              (mdu_hi_ex),
    .mdu_rd_ex              (mdu_rd_ex),
    .mdu_regwrite_ex        (mdu_regwrite_ex),
    .mdu_wb_result_ex       (mdu_wb_result_ex),
    .mdu_wb_rd_ex           (mdu_wb_rd_ex),
    .mdu_wb_regwrite_ex     (mdu_wb_regwrite_ex),
    .lsu_alu_result_tc      (lsu_alu_result_tc),
    .lsu_alu_rd_tc          (lsu_alu_rd_tc),
    .lsu_alu_regwrite_tc    (lsu_alu_regwrite_tc),
    .lsu_mdu_lo_tc          (lsu_mdu_lo_tc),
    .lsu_mdu_hi_tc          (lsu_mdu_hi_tc),
    .lsu_mdu_rd_tc          (lsu_mdu_rd_tc),
    .lsu_mdu_regwrite_tc    (lsu_mdu_regwrite_tc),
    .lsu_load_data_tc       (lsu_load_data_tc),
    .lsu_rt_tc              (lsu_rt_tc),
    .lsu_load_tc            (lsu_load_tc),
    .lsu_load_ds            (lsu_load_ds),
    .lsu_load_ds_unalign    (lsu_load_ds_unalign),
    .lsu_load_rt_ds         (lsu_load_rt_ds),
    .lsu_load_data_ds       (lsu_load_data_ds),
    .lsu_pc_tc              (lsu_pc_tc),
    .lsu_fpu_load_tc        (lsu_fpu_load_tc),
    .fpu_stallreq_rf        (fpu_stallreq_rf),
    .fpu_store_sel_rf       (fpu_store_sel_rf),
    .fpu_store_data_rf      (fpu_store_data_rf),

    .exc_exc_rf             (exc_exc_rf),
    .exc_exc_code_rf        (exc_exc_code_rf),
    .exc_tlb_invalid_rf     (exc_tlb_invalid_rf),

    .dec_is_cp0_wr_rf       (dec_is_cp0_wr_rf),
    .dec_is_cp0_rd_rf       (dec_is_cp0_rd_rf),
    .dec_is_eret_rf         (dec_is_eret_rf),
    .dec_is_64bit_comb_rf   (dec_is_64bit_comb_rf),
    .dec_is_cop0_comb_rf    (dec_is_cop0_comb_rf),
    .dec_is_cop_comb_rf     (dec_is_cop_comb_rf),
    .dec_is_branch_likely_rf(dec_is_branch_likely_rf),
    .dec_is_tlbr_rf         (dec_is_tlbr_rf),
    .dec_is_tlbp_rf         (dec_is_tlbp_rf),
    .dec_is_tlbwr_rf        (dec_is_tlbwr_rf),
    .dec_is_tlbwi_rf        (dec_is_tlbwi_rf),
    .dec_is_sync_rf         (dec_is_sync_rf),
    .dec_rd_rf              (dec_rd_rf),
    .dec_is_load_rf         (dec_is_load_rf),
    .dec_is_store_rf        (dec_is_store_rf),
    .dec_is_fpu_ld_rf       (dec_is_fpu_ld_rf),
    .dec_is_ldl_rf          (dec_is_ldl_rf),
    .dec_is_ldr_rf          (dec_is_ldr_rf),
    .dec_is_sdl_rf          (dec_is_sdl_rf),
    .dec_is_sdr_rf          (dec_is_sdr_rf),
    .dec_is_lwl_rf          (dec_is_lwl_rf),
    .dec_is_lwr_rf          (dec_is_lwr_rf),
    .dec_is_swl_rf          (dec_is_swl_rf),
    .dec_is_swr_rf          (dec_is_swr_rf),
    .dec_is_ll_rf           (dec_is_ll_rf),
    .dec_is_sc_rf           (dec_is_sc_rf),
    .dec_is_cache_rf        (dec_is_cache_rf),
    .dec_cache_op_rf        (dec_cache_op_rf),
    .dec_cache_is_d_rf      (dec_cache_is_d_rf),
    .dec_cache_is_sec_rf    (dec_cache_is_sec_rf),
    .dec_rt_rf              (dec_rt_rf),
    .dec_mem_size_rf        (dec_mem_size_rf),
    .dec_mem_signed_rf      (dec_mem_signed_rf),
    .dec_instr_rf           (dec_instr_rf),

    .cp0_config_k0_rf       (cp0_config_k0_rf),
    .cp0_config_be_rf       (cp0_config_be_rf),
    .tlb_c_if               (tlb_c_if),
    .cp0_watchlo_rf         (cp0_watchlo_rf),
    .cp0_watchhi_rf         (cp0_watchhi_rf),
    .cp0_epc_rf             (cp0_epc_rf),
    .cp0_error_epc_rf       (cp0_error_epc_rf),
    .cp0_status_rf          (cp0_status_rf),
    .cp0_status_eff_rf      (pipe_cp0_status_eff),
    .cp0_ll_bit             (cp0_ll_bit),
    .cp0_taglo_rf           (cp0_taglo_rf),

    .ifu_stallreq_if        (ifu_stallreq_if),
    .ifu_flushreq_is        (ifu_flushreq_is),
    .ctrl_if_exc_ready      (pipe_if_exc_ready),
    .ifu_is_capture_en      (ifu_is_capture_en),
    .lsu_stallreq_df        (lsu_stallreq_df),
    .lsu_dcache_req_df      (lsu_dcache_req_df),
    .lsu_stallreq_tc        (lsu_stallreq_tc),
    .lsu_flushreq_df        (lsu_flushreq_df),
    .alu_flushreq_ex        (alu_flushreq_ex),
    .mdu_stallreq_ex        (mdu_stallreq_ex),
    .mdu_slipreq_rf         (mdu_slipreq_rf),
    .mdu_prod_pending       (mdu_prod_pending),
    .bus_store_in_flight    (bus_store_in_flight),
    .cp0_int_pending        (cp0_int_pending),
    .ctrl_int_pend_hold     (pipe_int_pend_hold),
    .ctrl_tail_busy         (pipe_tail_busy),
    .ctrl_tail_older_busy   (pipe_tail_older_busy),
    .ctrl_front_caught_up   (pipe_front_caught_up),
    .ctrl_rf_capt_target    (pipe_rf_capt_target),
    .ctrl_rf_unissued       (pipe_rf_unissued),
    .ctrl_br_redirect_pending (pipe_br_redirect_pending),
    .ctrl_br_pending_target (pipe_br_pending_target),
    .ctrl_br_defer_pending  (pipe_br_defer_pending),
    .ctrl_br_defer_pc       (pipe_br_defer_pc),
    .ctrl_ll_sc_in_window   (pipe_ll_sc_in_window),
    .ctrl_dec_exc_drain     (pipe_dec_exc_drain),
    .ctrl_dec_exc_hold2     (pipe_dec_exc_hold2),
    .ctrl_adel_hold_ex      (pipe_adel_hold_ex),

    .ctrl_stall_if          (pipe_stall_if),
    .ctrl_stall_is          (pipe_stall_is),
    .ctrl_stall_rf          (pipe_stall_rf),
    .ctrl_stall_ex          (pipe_stall_ex),
    .ctrl_stall_df          (pipe_stall_df),
    .ctrl_stall_ds          (pipe_stall_ds),
    .ctrl_stall_tc          (pipe_stall_tc),
    .mdu_oper_rdy_rf        (pipe_mdu_oper_rdy_ctrl),

    .ctrl_flush_if          (pipe_flush_if),
    .ctrl_flush_is          (pipe_flush_is),
    .ctrl_flush_rf          (pipe_flush_rf),
    .ctrl_flush_ex          (pipe_flush_ex),
    .ctrl_flush_df          (pipe_flush_df),
    .ctrl_flush_ds          (pipe_flush_ds),
    .ctrl_flush_tc          (pipe_flush_tc),

    .ctrl_pc_if             (pipe_pc_if),
    .ctrl_icache_bypass_rf  (pipe_icache_bypass_rf),
    .ctrl_dcache_bypass_rf  (pipe_dcache_bypass_rf),
    .ctrl_tlb_bypass_rf     (pipe_tlb_bypass_rf),
    .ctrl_endian_be_rf      (pipe_endian_be_rf),
    .ctrl_endian_swap_en_rf (pipe_endian_swap_en_rf),
    .ctrl_watchlo_rf        (pipe_watchlo_rf),
    .ctrl_watchhi_rf        (pipe_watchhi_rf),
    .ctrl_rs1data_rf        (ctrl_rs1data_rf),
    .ctrl_rs2data_rf        (ctrl_rs2data_rf),
    .ctrl_wb_data_tc        (pipe_wb_data_tc),
    .ctrl_wb_waddr_tc       (pipe_wb_waddr_tc),
    .ctrl_wb_we_tc          (pipe_wb_we_tc),
    .ctrl_cp0_wr_tc         (pipe_cp0_wr_tc),
    .ctrl_cp0_waddr_tc      (pipe_cp0_waddr_tc),
    .ctrl_cp0_wdata_tc      (pipe_cp0_wdata_tc),
    .ctrl_cp0_status_wr_inflight (pipe_cp0_status_wr_inflight),
    .ctrl_cp0_fwd_wr_ex     (pipe_cp0_fwd_wr_ex),
    .ctrl_cp0_fwd_addr_ex   (pipe_cp0_fwd_addr_ex),
    .ctrl_cp0_fwd_data_ex   (pipe_cp0_fwd_data_ex),
    .ctrl_cp0_fwd_wr_df     (pipe_cp0_fwd_wr_df),
    .ctrl_cp0_fwd_addr_df   (pipe_cp0_fwd_addr_df),
    .ctrl_cp0_fwd_data_df   (pipe_cp0_fwd_data_df),
    .ctrl_cp0_fwd_wr_ds     (pipe_cp0_fwd_wr_ds),
    .ctrl_cp0_fwd_addr_ds   (pipe_cp0_fwd_addr_ds),
    .ctrl_cp0_fwd_data_ds   (pipe_cp0_fwd_data_ds),
    .ctrl_cp0_fwd_wr_tc     (pipe_cp0_fwd_wr_tc),
    .ctrl_cp0_fwd_addr_tc   (pipe_cp0_fwd_addr_tc),
    .ctrl_cp0_fwd_data_tc   (pipe_cp0_fwd_data_tc),
    .ctrl_eret_tc           (pipe_eret_tc),
    .ctrl_eret_ex           (pipe_eret_ex),
    .ctrl_tail_vld_tc       (pipe_tail_vld_tc),
    .ctrl_tlbr_tc           (pipe_tlbr_tc),
    .ctrl_tlbp_tc           (pipe_tlbp_tc),
    .ctrl_tlbwr_tc          (pipe_tlbwr_tc),
    .ctrl_tlbwi_tc          (pipe_tlbwi_tc),
    .ctrl_pipe_ll_tc        (pipe_ll_tc),
    .ctrl_pipe_sc_tc        (pipe_sc_tc),
    .ctrl_cache_req_df      (ctrl_cache_req_raw_df),
    .ctrl_cache_tlb_lookup_df (ctrl_cache_tlb_lookup_df),
    .ctrl_cache_conflict_df (cacheop_conflict_df),
    .cacheop_ready          (cacheop_exec_ready),
    .ctrl_is_cache_ex       (ctrl_is_cache_ex),
    .ctrl_cache_op_df       (ctrl_cache_op_df),
    .ctrl_cache_is_d_df     (ctrl_cache_is_d_df),
    .ctrl_cache_idx_inv     (ctrl_cache_idx_inv),
    .ctrl_cache_idx_sttag   (ctrl_cache_idx_sttag),
    .ctrl_cache_idx_ldtag   (ctrl_cache_idx_ldtag),
    .ctrl_cache_hit_inv     (ctrl_cache_hit_inv),
    .ctrl_cache_stall       (ctrl_cache_stall),
    .cacheop_wb_busy        (cacheop_wb_busy),
    .icache_fill_busy       (icache_fill_busy),
    .dcache_refill_busy     (dcache_refill_busy),
    .ctrl_cache_taglo_wr    (ctrl_cache_taglo_wr),
    .ctrl_is_load_ex        (pipe_is_load_ex),
    .ctrl_is_store_ex       (pipe_is_store_ex),
    .ctrl_is_fpu_ld_ex      (pipe_is_fpu_ld_ex),
    .ctrl_sc_store_ok_ds    (pipe_sc_store_ok_ds),
    .ctrl_is_ldl_ex         (pipe_is_ldl_ex),
    .ctrl_is_ldr_ex         (pipe_is_ldr_ex),
    .ctrl_is_sdl_ex         (pipe_is_sdl_ex),
    .ctrl_is_sdr_ex         (pipe_is_sdr_ex),
    .ctrl_is_lwl_ex         (pipe_is_lwl_ex),
    .ctrl_is_lwr_ex         (pipe_is_lwr_ex),
    .ctrl_is_swl_ex         (pipe_is_swl_ex),
    .ctrl_is_swr_ex         (pipe_is_swr_ex),
    .ctrl_rt_ex             (pipe_rt_ex),
    .ctrl_mem_size_ex       (pipe_mem_size_ex),
    .ctrl_mem_signed_ex     (pipe_mem_signed_ex),
    .ctrl_endian_be_ex      (pipe_endian_be_ex),
    .ctrl_endian_swap_en_ex (pipe_endian_swap_en_ex),
    .ctrl_watchlo_ex        (pipe_watchlo_ex),
    .ctrl_watchhi_ex        (pipe_watchhi_ex),
    .ctrl_dcache_bypass_ex  (pipe_dcache_bypass_ex),
    .ctrl_tlb_bypass_ex     (pipe_tlb_bypass_ex),
    .ctrl_rs2data_ex        (pipe_rs2data_ex),
    .ctrl_reexec_ex         (pipe_reexec_ex),
    .ctrl_reexec_rf         (pipe_reexec_rf),
    .ctrl_reexec_same_rf    (pipe_reexec_same_rf),
    .ctrl_memop_rep_ex      (pipe_memop_rep_ex),
    .alu_inst_tag_ex        (pipe_alu_inst_tag_ex),
    .ctrl_rf_inst_tag       (pipe_inst_tag_rf),
    .ctrl_br_likely_nullify (pipe_br_likely_nullify)
);

assign pipe_instr_rf            = dec_instr_rf;
assign pipe_opcode_rf           = dec_opcode_rf;
assign pipe_rs_rf               = dec_rs_rf;
assign pipe_rt_rf               = dec_rt_rf;
assign pipe_rd_rf               = dec_rd_rf;
assign pipe_imm_rf              = dec_imm_rf;
assign pipe_target_rf           = dec_target_rf;
assign pipe_funct_rf            = dec_funct_rf;
assign pipe_shamt_rf            = dec_shamt_rf;
assign pipe_is_branch_rf        = dec_is_branch_rf;
assign pipe_is_load_rf          = dec_is_load_rf;
assign pipe_is_store_rf         = dec_is_store_rf;
assign pipe_fpu_family_rf       = dec_fpu_family_rf;
assign pipe_is_alu_rf           = dec_is_alu_rf;
assign pipe_is_mdu_rf           = dec_is_mdu_rf;
assign pipe_is_cp0_rf           = dec_is_cp0_rf;

wire mdu_mode_user_eff  = (pipe_cp0_status_eff[4:3] == 2'b10) &&
                          !pipe_cp0_status_eff[1] && !pipe_cp0_status_eff[2];
wire mdu_mode_super_eff = (pipe_cp0_status_eff[4:3] == 2'b01) &&
                          !pipe_cp0_status_eff[1] && !pipe_cp0_status_eff[2];
wire mdu_64_bit_ok_eff  = mdu_mode_user_eff  ? pipe_cp0_status_eff[5] :
                          mdu_mode_super_eff ? pipe_cp0_status_eff[6] : 1'b1;
wire mdu_ri64_block     = dec_is_64bit_comb_rf && !mdu_64_bit_ok_eff;
assign pipe_mdu_oper_rdy_rf = pipe_mdu_oper_rdy_ctrl && !mdu_ri64_block;
assign pipe_mem_size_rf         = dec_mem_size_rf;
assign pipe_mem_signed_rf       = dec_mem_signed_rf;

assign pipe_rs1addr_rf          = dec_rs_rf;
assign pipe_rs2addr_rf          = dec_rt_rf;

assign pipe_exc_rf              = exc_exc_rf;
assign pipe_bd_rf               = exc_bd_rf;
assign pipe_cop_num_rf          = exc_cop_num_rf;
assign pipe_exc_code_rf         = exc_exc_code_rf;
assign pipe_badvaddr_rf         = exc_badvaddr_rf;
assign pipe_badvaddr_we_rf      = exc_badvaddr_we_rf;

assign pipe_epc_rf = exc_epc_rf;

assign pipe_cp0_rd_rf           = dec_is_cp0_rd_rf;

assign pipe_cp0_addr_rf         = dec_rd_rf;

assign pipe_dcache_bypass_df    = pipe_dcache_bypass_rf;
assign pipe_tlb_bypass_df       = pipe_tlb_bypass_rf;

wire        cacheop_kernel_mode = cp0_status_rf[1] || cp0_status_rf[2] ||
                                  (cp0_status_rf[4:3] == 2'b00);
wire        cacheop_up32_ok = (cacheop_addr_df[63:32] == 32'hFFFF_FFFF) ||
                              (cacheop_addr_df[63:32] == 32'h0000_0000 && cacheop_kernel_mode);
wire        cacheop_is_kseg0  = (cacheop_addr_df[31:29] == 3'd4) && cacheop_up32_ok;
wire        cacheop_is_kseg1  = (cacheop_addr_df[31:29] == 3'd5) && cacheop_up32_ok;
wire        cacheop_is_xkphys = (cacheop_addr_df[63:62] == 2'b10);
wire        cacheop_tlb_bypass_df = cacheop_is_kseg0 || cacheop_is_kseg1 || cacheop_is_xkphys;
wire [63:0] cacheop_paddr_bypass_df = cacheop_is_xkphys ?
    (cacheop_addr_df & 64'h0000_000F_FFFF_FFFF) : (cacheop_addr_df & 64'h1fff_ffff);
assign cacheop_paddr_comb = cacheop_tlb_bypass_df ? cacheop_paddr_bypass_df
                                                  : tlb_paddr_df_raw;
assign cacheop_tlb_bypass_o = cacheop_tlb_bypass_df;

assign cacheop_exec_ready = cacheop_grant_q && cacheop_probe_done_q;

assign cacheop_probe_cond = ctrl_cache_tlb_lookup_df && ctrl_cache_is_d_df &&
                            !cacheop_conflict_df &&
                            !lsu_dcache_req_df && !cacheop_refill_block;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        cacheop_ready_q <= 1'b0;
        cacheop_grant_q <= 1'b0;
        cacheop_probe_done_q <= 1'b0;
        cacheop_probe_q <= 1'b0;
        cacheop_paddr_q <= 64'd0;
    end else if (pipe_flush_df || !ctrl_cache_tlb_lookup_df) begin
        cacheop_ready_q <= 1'b0;
        cacheop_grant_q <= 1'b0;
        cacheop_probe_done_q <= 1'b0;
        cacheop_probe_q <= 1'b0;
        cacheop_paddr_q <= 64'd0;
    end else if (!cacheop_ready_q) begin
        cacheop_ready_q <= 1'b1;
        cacheop_paddr_q <= cacheop_paddr_comb;
        cacheop_grant_q <= !cacheop_conflict_df;
        cacheop_probe_done_q <= !cacheop_conflict_df && !ctrl_cache_is_d_df;
        cacheop_probe_q <= cacheop_probe_cond;
    end else if (!cacheop_grant_q) begin
        if (!cacheop_conflict_df) begin
            cacheop_grant_q <= 1'b1;
            cacheop_probe_done_q <= !ctrl_cache_is_d_df;
            cacheop_probe_q <= cacheop_probe_cond;
        end
    end else if (cacheop_probe_q) begin
        cacheop_probe_q <= 1'b0;
        cacheop_probe_done_q <= 1'b1;
    end else if (!cacheop_probe_done_q) begin
        if (cacheop_probe_cond) cacheop_probe_q <= 1'b1;
    end else if (!pipe_stall_df) begin
        cacheop_ready_q <= 1'b0;
        cacheop_grant_q <= 1'b0;
        cacheop_probe_done_q <= 1'b0;
        cacheop_probe_q <= 1'b0;
    end
end
assign cacheop_paddr_df  = cacheop_paddr_q;
assign ctrl_cache_probe_df = cacheop_probe_q;

assign ctrl_cache_req_df = ctrl_cache_tlb_lookup_df && cacheop_exec_ready;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) cacheop_addr_df <= 64'd0;
    else if (!pipe_flush_df && !pipe_stall_df && ctrl_is_cache_ex)
        cacheop_addr_df <= alu_addr_ex;
end

assign pipe_rs1data_rf = ctrl_rs1data_rf;
assign pipe_rs2data_rf = ctrl_rs2data_rf;

endmodule
