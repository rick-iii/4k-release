// ============================================================================
// RICK-III 4k Processor Release
// RELEASE   : 0.1 (Pre-release)
// SOURCE    : rtl/core/pipe_exc.v
// ============================================================================
`timescale 1ns / 1ps

module pipe_exc (

    input  wire                     clk,
    input  wire                     rst_n,

    input  wire                     ifu_addr_misaligned_if,
    input  wire                     ifu_is_capture_en,
    input  wire                     ifu_is_new_fetch,
    input  wire                     ifu_watch_raw_if,
    input  wire                     ifu_vcei_raw_if,
    input  wire                     ifu_ibe_raw_if,
    input  wire                     ifu_tlbl_raw_if,
    input  wire                     ifu_tlbl_invalid_raw_if,
    input  wire [63:0]              ifu_pc_if,
    input  wire [63:0]              ctrl_pc_if,

    input  wire                     alu_addr_misaligned_ex,
    input  wire                     alu_overflow_ex,
    input  wire                     alu_overflow_d_out,
    input  wire                     alu_trap_ex,
    input  wire                     alu_trap_d_out,
	input  wire [63:0]              alu_addr_ex,
    input  wire                     alu_flushreq_ex,

    input  wire                     dec_syscall_exc_rf,
    input  wire                     dec_break_exc_rf,
    input  wire                     dec_reserved_exc_rf,
    input  wire                     dec_cop_unusable_exc_rf,
    input  wire [1:0]               dec_cop_num_rf,
    input  wire                     dec_cop_rf_stage_rf,

    input  wire                     dec_syscall_exc_comb_out,
    input  wire                     dec_break_exc_comb_out,
    input  wire                     dec_reserved_exc_comb_out,
    input  wire                     dec_ovtrap_capable_comb_out,
    input  wire [6:0]               dec_opcode_rf,
    input  wire                     dec_is_64bit_rf,
    input  wire                     dec_is_64bit_comb_rf,
    input  wire                     dec_cop0_exc_rf,
    input  wire                     dec_is_cp0_wr_rf,
    input  wire                     dec_is_cache_exc_rf,
    input  wire                     fpu_exc_req,
    input  wire [63:0]              fpu_exc_epc,
    input  wire                     fpu_exc_bd,
    input  wire                     fpu_fpe_req,
    input  wire [63:0]              fpu_fpe_epc,
    input  wire                     fpu_fpe_bd,
    input  wire                     fpu_inflight,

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
    input  wire                     lsu_load_tc,
    input  wire [63:0]              lsu_badvaddr_tc,
    input  wire [63:0]              lsu_pc_tc,

    input  wire                     ctrl_flush_tc,
    input  wire                     pipe_is_branch_rf,

    input  wire                     pipe_br_likely_nullify,

    input  wire                     pipe_stall_rf,
    input  wire                     pipe_stall_is,
    input  wire                     pipe_stall_ex,
    input  wire                     pipe_stall_df,
    input  wire                     pipe_stall_ds,
    input  wire                     pipe_stall_tc,
    input  wire                     pipe_flush_rf,
    input  wire                     pipe_flush_ex,
    input  wire                     pipe_flush_is,
    input  wire                     pipe_flush_df,
    input  wire                     pipe_flush_ds,
    input  wire [4:0]               pipe_rt_rf,
    input  wire                     pipe_is_load_rf,

    input  wire [31:0]              cp0_status_rf,
    input  wire [31:0]              cp0_status_eff_rf,

    input  wire [31:0]              pipe_instr_rf,
    input  wire [63:0]              cp0_watchlo_rf,
    input  wire [31:0]              cp0_watchhi_rf,
    input  wire                     ifu_tlb_bypass_if,
    input  wire                     lsu_tlb_bypass_df,
    input  wire                     lsu_tlb_bypass_tc,
    input  wire                     cp0_int_pending,
    input  wire                     mdu_prod_pending,
    input  wire                     ctrl_tail_busy,
    input  wire                     ctrl_tail_older_busy,
    input  wire                     ctrl_tail_vld_tc,
    input  wire                     ctrl_eret_tc,
    input  wire                     ctrl_rf_capt_target,
    input  wire                     ctrl_rf_unissued,
    input  wire                     br_redirect_pending_q,
    input  wire [63:0]              br_pending_target_q,
    input  wire                     ctrl_br_defer_pending,
    input  wire [63:0]              ctrl_br_defer_pc,
    input  wire                     ctrl_ll_sc_in_window,
    input  wire                     cp0_status_wr_inflight,
    input  wire                     pipe_reexec_rf,
    input  wire                     pipe_reexec_same_rf,
    input  wire [63:0]              alu_pc_rf,
    input  wire [63:0]              alu_branch_pc_ex,
    input  wire [63:0]              alu_branch_target_ex,
    input  wire [63:0]              lsu_df_pc_q,
    input  wire [63:0]              lsu_pc_ds,
    input  wire [31:0]              ifu_instr_is,

      input  wire                     tlb_hit_df,

    output wire                     exc_exc_rf,
    output wire [4:0]               exc_exc_code_rf,
    output wire                     exc_tlb_invalid_rf,
    output wire [63:0]              exc_badvaddr_rf,
    output wire                     exc_badvaddr_we_rf,
    output wire [63:0]              exc_epc_rf,
    output wire                     exc_bd_rf,
    output wire [1:0]               exc_cop_num_rf,
    output wire                     ctrl_int_pend_hold,
    output wire                     in_delay_slot,
    output wire                     ctrl_if_exc_ready,
    output wire                     ctrl_dec_exc_drain,
    output wire                     ctrl_dec_exc_hold2,
    output wire                     ctrl_adel_hold_ex
);

reg  pipe_br_likely_nullify_q;
always @(posedge clk or negedge rst_n)
    if (!rst_n) pipe_br_likely_nullify_q <= 1'b0;
    else        pipe_br_likely_nullify_q <= pipe_br_likely_nullify;

wire exc_exl_rf       = cp0_status_rf[1];
wire exc_erl_rf       = cp0_status_rf[2];

wire exc_user_mode_rf = (cp0_status_rf[4:3] == 2'b10) && !exc_exl_rf && !exc_erl_rf;
wire exc_boot_mode_rf = cp0_status_rf[22];

reg exc_priv_ex_q;
reg exc_cu0_ex_q;

reg [63:0] exc_priv_tag_pc_q;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        exc_priv_ex_q <= 1'b0;
        exc_cu0_ex_q  <= 1'b0;
        exc_priv_tag_pc_q <= 64'd0;
    end
    else if (pipe_flush_ex) begin
        exc_priv_ex_q <= 1'b0;
        exc_cu0_ex_q  <= 1'b0;
        exc_priv_tag_pc_q <= 64'd0;
    end
    else if (!pipe_stall_ex && !pipe_reexec_rf) begin
        if (dec_is_cp0_wr_rf && (alu_pc_rf == exc_priv_tag_pc_q)) begin
            exc_priv_ex_q <= exc_priv_ex_q;
            exc_cu0_ex_q  <= exc_cu0_ex_q;
        end else begin
            exc_priv_ex_q <=
                (cp0_status_eff_rf[4:3] == 2'b01 || cp0_status_eff_rf[4:3] == 2'b10) &&
                !cp0_status_eff_rf[1] && !cp0_status_eff_rf[2];

            exc_cu0_ex_q <= cp0_status_eff_rf[28];
        end
        exc_priv_tag_pc_q <= alu_pc_rf;
    end
    else if (!pipe_stall_ex) begin

        exc_priv_tag_pc_q <= alu_pc_rf;
    end
end

wire exc_watch_enable_rf = 1'b1;

wire delay_slot_in_flight;

reg int_pend_latch_q;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n)
        int_pend_latch_q <= 1'b0;
    else if (exc_exc_rf || cp0_status_wr_inflight)
        int_pend_latch_q <= 1'b0;
    else if (cp0_int_pending)
        int_pend_latch_q <= 1'b1;
end
wire int_pending_hold = cp0_int_pending | int_pend_latch_q;
assign ctrl_int_pend_hold = int_pending_hold;

wire exc_int_rf;
localparam INT_PROG_COUNT = 4;
localparam INT_PROG_CAP    = 8;

reg        occ_ex_q, occ_df_q, occ_ds_q, occ_tc_q;
reg [63:0] pc_ex_q, pc_df_q, pc_ds_q, pc_tc_q;
reg [63:0] pc_is_q;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        occ_ex_q <= 1'b0; occ_df_q <= 1'b0; occ_ds_q <= 1'b0; occ_tc_q <= 1'b0;
        pc_ex_q <= 64'd0; pc_df_q <= 64'd0; pc_ds_q <= 64'd0; pc_tc_q <= 64'd0;
        pc_is_q <= 64'd0;
    end else begin
        if (pipe_flush_ex || pipe_br_likely_nullify) begin
            occ_ex_q <= 1'b0;
            pc_ex_q  <= 64'd0;
        end else if (!pipe_stall_df) begin

            occ_ex_q <= (!pipe_stall_ex && !pipe_reexec_rf && ctrl_rf_unissued &&
                         (pipe_instr_rf != 32'd0));
            pc_ex_q  <= alu_pc_rf;
        end
        if (pipe_flush_df) begin
            occ_df_q <= 1'b0;
            pc_df_q  <= 64'd0;
        end else if (!pipe_stall_df && !pipe_flush_ex && !pipe_br_likely_nullify) begin
            occ_df_q <= occ_ex_q;
            pc_df_q  <= pc_ex_q;
        end
        if (pipe_flush_ds) begin
            occ_ds_q <= 1'b0;
            pc_ds_q  <= 64'd0;
        end else if (!pipe_stall_ds && !pipe_flush_df) begin
            occ_ds_q <= occ_df_q;
            pc_ds_q  <= pc_df_q;
        end
        if (ctrl_flush_tc) begin
            occ_tc_q <= 1'b0;
            pc_tc_q  <= 64'd0;
        end else if (!pipe_stall_tc) begin
            if (pipe_stall_ds) begin

                occ_tc_q <= 1'b0;
                pc_tc_q  <= 64'd0;
            end else begin
                occ_tc_q <= occ_ds_q;
                pc_tc_q  <= pc_ds_q;
            end
        end
        if (!pipe_stall_is) begin
            if (pipe_flush_is)
                pc_is_q <= 64'd0;

            else if (ifu_is_new_fetch)
                pc_is_q <= ctrl_pc_if;
        end
    end
end

reg ds_ex_q, ds_df_q, ds_ds_q, ds_tc_q;
wire        int_sel_tail = occ_tc_q || occ_ds_q || occ_df_q || occ_ex_q;
wire [63:0] int_pc_tail  = occ_tc_q ? pc_tc_q :
                           occ_ds_q ? pc_ds_q :
                           occ_df_q ? pc_df_q : pc_ex_q;
wire        int_bd_tail  = occ_tc_q ? ds_tc_q :
                           occ_ds_q ? ds_ds_q :
                           occ_df_q ? ds_df_q : ds_ex_q;
wire        int_rf_right = !br_redirect_pending_q || ctrl_rf_capt_target || in_delay_slot;
wire        int_sel_rf   = !int_sel_tail && (pipe_instr_rf != 32'd0) && ctrl_rf_unissued && int_rf_right;
wire        int_bd_rf    = in_delay_slot && !ctrl_rf_capt_target;
wire        int_is_right = !br_redirect_pending_q || (pc_is_q == br_pending_target_q);
wire        int_sel_is   = !int_sel_tail && !int_sel_rf &&
                           (ifu_instr_is != 32'd0) && (ifu_instr_is != pipe_instr_rf) && int_is_right;
wire        int_bd_is    = pipe_is_branch_rf && ctrl_rf_unissued && (pc_is_q == (alu_pc_rf + 64'd4));

wire [63:0] int_fb_rf_next = alu_pc_rf + 64'd4;
wire [63:0] int_fb_pc    = br_redirect_pending_q ? br_pending_target_q :
                           ((pipe_instr_rf != 32'd0) ? int_fb_rf_next : ctrl_pc_if);
wire        int_sel_fb   = !int_sel_tail && !int_sel_rf && !int_sel_is;

wire        int_bd_fb    = pipe_is_branch_rf && ctrl_rf_unissued && (int_fb_pc == (alu_pc_rf + 64'd4));
wire [63:0] int_epc_sel  = int_sel_tail ? int_pc_tail :
                           int_sel_rf  ? alu_pc_rf :
                           int_sel_is  ? pc_is_q :
                           int_fb_pc;

wire        int_bd_sel   = int_sel_tail ? int_bd_tail :
                           int_sel_rf  ? int_bd_rf  :
                           int_sel_is  ? int_bd_is  : int_bd_fb;
wire [63:0] int_epc_adj  = int_bd_sel ? (int_epc_sel - 64'd4) : int_epc_sel;
reg [1:0] int_prog_state_q;
reg [3:0] int_prog_cnt_q;
reg [63:0] int_prog_epc_q;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        int_prog_state_q <= 2'b00;
        int_prog_cnt_q   <= 4'd0;
        int_prog_epc_q   <= 64'd0;
    end else if (exc_exc_rf && (exc_exc_code_rf == 5'd0)) begin

        int_prog_state_q <= 2'b01;
        int_prog_cnt_q   <= 4'd0;
        int_prog_epc_q   <= int_epc_sel;
    end else case (int_prog_state_q)
        2'b00: ;
        2'b01: if (ctrl_eret_tc) int_prog_state_q <= 2'b10;
        2'b10: if (ctrl_tail_vld_tc && !pipe_stall_tc && !ctrl_flush_tc) begin
            if (int_prog_cnt_q >= (INT_PROG_CAP[3:0] - 4'd1))
                int_prog_state_q <= 2'b00;
            else
                int_prog_cnt_q <= int_prog_cnt_q + 4'd1;
        end
        default: int_prog_state_q <= 2'b00;
    endcase
end

wire int_prog_pc_moved = int_sel_tail ? (int_pc_tail != int_prog_epc_q) :
                         int_sel_rf   ? (alu_pc_rf   != int_prog_epc_q) :
                         int_sel_is   ? (pc_is_q     != int_prog_epc_q) :
                                        (int_fb_pc   != int_prog_epc_q);
wire int_gate_open = (int_prog_state_q == 2'b00) ||
                     (int_prog_state_q == 2'b10 &&
                      (int_prog_cnt_q >= (INT_PROG_COUNT[3:0] - 4'd1)) &&
                      (int_prog_pc_moved ||
                       (int_prog_cnt_q >= (INT_PROG_CAP[3:0] - 4'd1))));
wire int_holdoff_active = !int_gate_open;

wire        int_redir_defer = br_redirect_pending_q;
assign exc_int_rf = int_pending_hold && !int_holdoff_active && !ctrl_ll_sc_in_window && !mdu_prod_pending && !fpu_inflight && !fpu_fpe_req &&

                    !lsu_store_tc && !int_redir_defer;

wire exc_mod_rf = lsu_mod_raw_tc && !lsu_tlb_raw_tc && !lsu_tlb_bypass_tc;

wire exc_if_tlb_rf_live = (pipe_instr_rf != 32'd0) && ctrl_rf_unissued;
wire exc_if_tlb_boundary_ok =
    !ctrl_tail_busy && !delay_slot_in_flight && !pipe_reexec_same_rf &&
    !exc_if_tlb_rf_live &&
    !mdu_prod_pending && !fpu_inflight && !fpu_fpe_req;
assign ctrl_if_exc_ready = exc_if_tlb_boundary_ok;

wire exc_tlbl_if = ifu_tlbl_raw_if && !ifu_tlb_bypass_if && !lsu_tlb_raw_tc &&
                   exc_if_tlb_boundary_ok;
wire exc_tlbl_data_tc = lsu_tlb_raw_tc && !lsu_store_req_tc;

wire exc_tlbl_invalid_if       = ifu_tlbl_invalid_raw_if && !ifu_tlb_bypass_if && !lsu_tlb_raw_tc &&
                                 exc_if_tlb_boundary_ok;
wire exc_tlbl_invalid_data_tc  = lsu_tlb_invalid_raw_tc && !lsu_store_req_tc;
wire exc_tlbl_rf = exc_tlbl_if || exc_tlbl_data_tc || exc_tlbl_invalid_if;

wire exc_tlbs_rf = lsu_tlb_raw_tc && lsu_store_req_tc;
wire exc_tlbs_invalid_rf = lsu_tlb_invalid_raw_tc && lsu_store_req_tc;

wire exc_adel_if = ifu_addr_misaligned_if;

wire exc_adel_ex_raw = alu_addr_misaligned_ex;
wire adel_ex_boundary_ok =
    !ctrl_tail_older_busy && !mdu_prod_pending && !fpu_inflight && !fpu_fpe_req;
wire exc_adel_ex = exc_adel_ex_raw && adel_ex_boundary_ok;
assign ctrl_adel_hold_ex = exc_adel_ex_raw && !adel_ex_boundary_ok;
wire exc_adel_rf = exc_adel_if || exc_adel_ex;

wire exc_super_mode_rf = (cp0_status_eff_rf[4:3] == 2'b01) && !exc_exl_rf && !exc_erl_rf;
wire [2:0] exc_sup_lo_seg  = lsu_badvaddr_tc[31:29];
wire       exc_sup_kernel_ref =
    cp0_status_rf[6] ?
        !((lsu_badvaddr_tc[63:62] == 2'b00) ||
          (lsu_badvaddr_tc[63:62] == 2'b01) ||
          ((lsu_badvaddr_tc[63:62] == 2'b11) &&
           (lsu_badvaddr_tc[63:32] == 32'hFFFF_FFFF) &&
           (exc_sup_lo_seg == 3'b110)))
      : ((exc_sup_lo_seg == 3'b100) ||
         (exc_sup_lo_seg == 3'b101) ||
         (exc_sup_lo_seg == 3'b111));
wire lsu_addr_kseg_rf =
    exc_user_mode_rf ?
        (cp0_status_rf[5] ? (lsu_badvaddr_tc[63:42] != 22'd0)
                          : (lsu_badvaddr_tc[31]   == 1'b1))
    : exc_super_mode_rf ?
        exc_sup_kernel_ref
        : 1'b0;

wire exc_adel_tc =
    (lsu_addr_misaligned_tc && lsu_load_tc) ||
    (lsu_addr_kseg_rf && lsu_load_tc);
wire exc_ades_tc =
    (lsu_addr_misaligned_tc && lsu_store_req_tc) ||
    (lsu_addr_kseg_rf && lsu_store_req_tc) ||
    (lsu_addr_xkbad_tc && (lsu_load_tc || lsu_store_req_tc));

wire exc_ibe_rf = ifu_ibe_raw_if;

wire exc_dbe_rf = lsu_dbe_raw_tc;

wire exc_sys_rf = dec_syscall_exc_rf && !pipe_br_likely_nullify_q;

wire exc_bp_rf = dec_break_exc_rf && !pipe_br_likely_nullify_q;

wire dec_is_cop0_instr = (dec_opcode_rf == 7'd16);
wire dec_is_eret_instr = (dec_opcode_rf == 7'd16) &&
                         (pipe_instr_rf[25:21] == 5'd0) &&
                         (pipe_instr_rf[20:16] == 5'b01000) &&
                         (pipe_instr_rf[15:11] == 5'd0);

wire exc_user_cop0_rf = dec_cop0_exc_rf && exc_priv_ex_q;
wire exc_cpu_user_cop0_rf = exc_user_cop0_rf && !exc_cu0_ex_q;
wire exc_ri_user_rf      = 1'b0;

wire exc_64bit_gate_ok = exc_user_mode_rf  ? cp0_status_rf[5] :
                         exc_super_mode_rf ? cp0_status_rf[6] : 1'b1;
wire exc_ri_64_rf = dec_is_64bit_rf && !exc_64bit_gate_ok;

wire exc_user_cache_rf = dec_is_cache_exc_rf &&
                         exc_priv_ex_q && !exc_cu0_ex_q;

wire exc_ri_rf = (dec_reserved_exc_rf || exc_ri_user_rf || exc_ri_64_rf) && !pipe_br_likely_nullify_q;

wire cu1_enable_bit = cp0_status_eff_rf[29];

wire cu2_enable_bit = cp0_status_eff_rf[30];
wire cu3_enable_bit = cp0_status_eff_rf[31];
wire exc_cpu_cp1_rf = dec_cop_unusable_exc_rf && (dec_cop_num_rf == 2'd1) && !cu1_enable_bit;
wire exc_cpu_cp2_rf = dec_cop_unusable_exc_rf && (dec_cop_num_rf == 2'd2) && !cu2_enable_bit;
wire exc_cpu_cp3_rf = dec_cop_unusable_exc_rf && (dec_cop_num_rf == 2'd3) && !cu3_enable_bit;
wire exc_cpu_rf = (exc_cpu_user_cop0_rf || exc_user_cache_rf || exc_cpu_cp1_rf || exc_cpu_cp2_rf || exc_cpu_cp3_rf) && !pipe_br_likely_nullify_q;

assign exc_cop_num_rf =
    (exc_cpu_user_cop0_rf == 1'b1 || exc_user_cache_rf == 1'b1) ? 2'd0 : dec_cop_num_rf;

wire exc_ov_rf = alu_overflow_ex;

wire exc_tr_rf = alu_trap_ex;

wire dec_is_cache_op_rf = (dec_opcode_rf == 7'd47);
wire dec_is_copx_op_rf  = (dec_opcode_rf == 7'd17) || (dec_opcode_rf == 7'd18) ||
                          (dec_opcode_rf == 7'd19);
wire [1:0] dec_copx_num_comb_rf = pipe_instr_rf[27:26];

wire exc_user_mode_eff_rf  = (cp0_status_eff_rf[4:3] == 2'b10) &&
                             !cp0_status_eff_rf[1] && !cp0_status_eff_rf[2];
wire exc_super_mode_eff_rf = (cp0_status_eff_rf[4:3] == 2'b01) &&
                             !cp0_status_eff_rf[1] && !cp0_status_eff_rf[2];
wire exc_64bit_gate_ok_eff = exc_user_mode_eff_rf  ? cp0_status_eff_rf[5] :
                             exc_super_mode_eff_rf ? cp0_status_eff_rf[6] : 1'b1;
wire exc_ri_64_comb_rf = dec_is_64bit_comb_rf && !exc_64bit_gate_ok_eff;
wire exc_dec_uncond_comb_rf =
    dec_syscall_exc_comb_out || dec_break_exc_comb_out ||
    dec_reserved_exc_comb_out || exc_ri_64_comb_rf ||

    ((dec_is_cop0_instr || dec_is_cache_op_rf) ? exc_user_mode_rf :
     dec_is_copx_op_rf ?
         !((dec_copx_num_comb_rf == 2'd1) ? cu1_enable_bit :
           (dec_copx_num_comb_rf == 2'd2) ? cu2_enable_bit :
           (dec_copx_num_comb_rf == 2'd3) ? cu3_enable_bit : 1'b1) :
     1'b0);
wire exc_dec_boundary_ok =
    !ctrl_tail_busy && !mdu_prod_pending && !fpu_inflight && !fpu_fpe_req;

reg  exc_ovtrap_phase_q;
reg  exc_ovtrap_armed_q;
wire exc_rf_adv = !pipe_stall_rf && !pipe_flush_rf;
always @(posedge clk) begin
    if (!rst_n) begin
        exc_ovtrap_phase_q <= 1'b0;
        exc_ovtrap_armed_q <= 1'b0;
    end else if (pipe_flush_rf) begin
        exc_ovtrap_phase_q <= 1'b0;
        exc_ovtrap_armed_q <= 1'b0;
    end else if (exc_rf_adv) begin

        exc_ovtrap_phase_q <= 1'b0;
        exc_ovtrap_armed_q <= 1'b0;
    end else if (dec_ovtrap_capable_comb_out && !exc_ovtrap_phase_q) begin

        exc_ovtrap_phase_q <= 1'b1;
        exc_ovtrap_armed_q <= (alu_overflow_d_out || alu_trap_d_out);
    end

end

wire exc_ovtrap_hold2 =
    dec_ovtrap_capable_comb_out && !exc_ovtrap_phase_q;

wire exc_ovtrap_drain =
    dec_ovtrap_capable_comb_out && exc_ovtrap_phase_q && exc_ovtrap_armed_q;
assign ctrl_dec_exc_drain =
    (exc_dec_uncond_comb_rf || exc_ovtrap_drain) && !exc_dec_boundary_ok;
assign ctrl_dec_exc_hold2 = exc_ovtrap_hold2;

wire exc_vcei_rf = ifu_vcei_raw_if;

wire exc_fpe_issue  = fpu_exc_req;

wire exc_fpe_retire = fpu_fpe_req &&
    (ctrl_adel_hold_ex ? !ctrl_tail_older_busy : !ctrl_tail_busy);
wire exc_fpe_rf = exc_fpe_issue || exc_fpe_retire;

wire exc_watch_if = 1'b0;
wire exc_watch_tc = lsu_watch_raw_tc && exc_watch_enable_rf;
wire exc_watch_rf = exc_watch_if || exc_watch_tc;

wire exc_vced_rf = lsu_vced_raw_tc;

wire exc_tlbl_if_only = exc_tlbl_if || exc_tlbl_invalid_if;

wire exc_non_fetch_exc =
    exc_adel_tc | exc_ades_tc | exc_tlbl_data_tc |
    exc_tlbs_rf | exc_mod_rf  | exc_watch_tc | exc_vced_rf | exc_dbe_rf |
    exc_sys_rf  | exc_bp_rf   | exc_ri_rf    | exc_cpu_rf  |
    exc_ov_rf   | exc_tr_rf   | exc_fpe_rf;

wire fetch_none = !(exc_non_fetch_exc || ctrl_adel_hold_ex);
wire [5:0] exc_code_pri0_rf =

    (fpu_fpe_req) ? (exc_fpe_rf ? 6'd15 : 6'd0) :
    (exc_adel_rf      && fetch_none) ? 6'd4 :
    (exc_tlbl_if_only && fetch_none) ? 6'd2 :
    (exc_vcei_rf      && fetch_none) ? 6'd14 :
    (exc_ibe_rf       && fetch_none) ? 6'd6  :
    exc_sys_rf       ? 6'd8  :
    exc_bp_rf        ? 6'd9  :
    exc_ri_rf        ? 6'd10 :
    exc_cpu_rf       ? 6'd11 :
    exc_ov_rf        ? 6'd12 :
    exc_tr_rf        ? 6'd13 :
    exc_fpe_rf       ? 6'd15 :
    exc_adel_tc      ? 6'd4  :
    exc_ades_tc      ? 6'd5  :
    exc_tlbl_data_tc ? 6'd2  :
    exc_tlbs_rf      ? 6'd3  :
    exc_mod_rf       ? 6'd1  :
    exc_watch_rf     ? 6'd23 :
    exc_vced_rf      ? 6'd31 :
    exc_dbe_rf       ? 6'd7  :
    exc_int_rf       ? 6'd0  : 6'd0;

assign exc_exc_code_rf = exc_code_pri0_rf[4:0];

assign exc_tlb_invalid_rf =
    exc_exc_rf &&
    (exc_code_pri0_rf == 6'd2 || exc_code_pri0_rf == 6'd3) &&
    ((exc_tlbl_invalid_if      == 1'b1) ||
     (exc_tlbl_invalid_data_tc == 1'b1) ||
     (exc_tlbs_invalid_rf      == 1'b1));
wire is_tlb_fixup;
assign is_tlb_fixup = exc_tlbl_rf || exc_tlbs_rf;

wire is_precise_tc_fault = is_tlb_fixup || lsu_addr_xkbad_tc ||
    (lsu_tc_reexec ? 1'b0 :
     (exc_adel_tc || exc_ades_tc || exc_mod_rf || exc_watch_tc ||
      exc_dbe_rf || exc_vced_rf));

wire exc_non_int = (exc_code_pri0_rf != 6'd0) || (|exc_code_pri0_rf);

assign exc_exc_rf = (exc_non_int || exc_int_rf) &&

                    ~((pipe_reexec_same_rf) &&
                      !(exc_int_rf && !exc_non_int) &&
                      !exc_fpe_retire && !is_precise_tc_fault && !exc_adel_ex &&

                      !((pipe_reexec_same_rf &&
                         (exc_dec_uncond_comb_rf || dec_ovtrap_capable_comb_out)))) &&

                    ~(fpu_fpe_req && !exc_fpe_rf) &&
                    rst_n;

wire [63:0] epc_adel_if;
wire [63:0] epc_adel_ex;
wire [63:0] epc_tlbl_if;
wire [63:0] epc_tlbs_df;
wire [63:0] epc_addr_misaligned_tc;
wire [63:0] epc_sys_break_rf;

assign epc_adel_if = ctrl_pc_if;
assign epc_adel_ex = ctrl_pc_if;
assign epc_tlbl_if = ctrl_pc_if;
assign epc_tlbs_df = ctrl_pc_if;
assign epc_addr_misaligned_tc = ctrl_pc_if;
assign epc_sys_break_rf = alu_pc_rf;

reg prev_rf_is_branch_q;
reg [63:0] prev_branch_pc_q;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        prev_rf_is_branch_q <= 1'b0;
        prev_branch_pc_q    <= 64'd0;
    end else if (exc_exc_rf) begin

        prev_rf_is_branch_q <= 1'b0;
        prev_branch_pc_q    <= 64'd0;
    end else if (pipe_stall_rf) begin
        prev_rf_is_branch_q <= prev_rf_is_branch_q;
        prev_branch_pc_q    <= prev_branch_pc_q;
    end else begin
        prev_rf_is_branch_q <= pipe_is_branch_rf;
        if (pipe_is_branch_rf)

            prev_branch_pc_q <= alu_pc_rf;
    end
end

assign in_delay_slot = prev_rf_is_branch_q && (alu_pc_rf != prev_branch_pc_q);

wire deferred_dslot_fetch = ctrl_br_defer_pending &&
                            (ctrl_pc_if == (ctrl_br_defer_pc + 64'd4));

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        ds_ex_q <= 1'b0; ds_df_q <= 1'b0; ds_ds_q <= 1'b0; ds_tc_q <= 1'b0;
    end else if (exc_exc_rf) begin

        ds_ex_q <= ds_ex_q;
        ds_df_q <= ds_df_q;
        ds_ds_q <= ds_ds_q;
        ds_tc_q <= ds_tc_q;
    end else begin
        ds_ex_q <= pipe_stall_ex ? ds_ex_q : in_delay_slot;
        ds_df_q <= pipe_stall_df ? ds_df_q : ds_ex_q;
        ds_ds_q <= pipe_stall_ds ? ds_ds_q : ds_df_q;
        ds_tc_q <= pipe_stall_tc ? ds_tc_q : ds_ds_q;
    end
end

assign delay_slot_in_flight = (in_delay_slot && !ctrl_rf_capt_target) ||
                              ds_ex_q || ds_df_q || ds_ds_q || ds_tc_q;

assign exc_bd_rf =
    (exc_adel_ex   == 1'b1) ? 1'b0 :
    (exc_adel_tc   == 1'b1) ? ds_tc_q :
    (exc_ades_tc   == 1'b1) ? ds_tc_q :
    (exc_mod_rf    == 1'b1) ? ds_tc_q :
    (exc_tlbl_data_tc == 1'b1) ? ds_tc_q :
    (exc_tlbl_invalid_if == 1'b1) ? (in_delay_slot || deferred_dslot_fetch) :
    (exc_tlbl_rf   == 1'b1) ? (in_delay_slot || deferred_dslot_fetch) :
    (exc_tlbs_rf   == 1'b1) ? ds_tc_q :
    (exc_watch_if  == 1'b1) ? in_delay_slot :
    (exc_watch_tc  == 1'b1) ? ds_tc_q :
    (exc_vcei_rf   == 1'b1) ? in_delay_slot :
    (exc_vced_rf   == 1'b1) ? ds_tc_q :
    (exc_dbe_rf    == 1'b1) ? ds_tc_q :

    (exc_sys_rf    == 1'b1 && !fpu_fpe_req) ? ds_ex_q :
    (exc_bp_rf     == 1'b1 && !fpu_fpe_req) ? ds_ex_q :
    (exc_ri_rf     == 1'b1 && !fpu_fpe_req) ? ds_ex_q :

    (exc_cpu_rf    == 1'b1 && !fpu_fpe_req) ? (dec_cop_rf_stage_rf ? in_delay_slot : ds_ex_q) :

    (exc_ov_rf     == 1'b1 && !fpu_fpe_req) ? ds_ex_q :
    (exc_tr_rf     == 1'b1 && !fpu_fpe_req) ? ds_ex_q :
    (exc_fpe_rf    == 1'b1) ? (exc_fpe_retire ? fpu_fpe_bd : fpu_exc_bd) :
    (exc_int_rf    == 1'b1) ? int_bd_sel :
    1'b0;

wire in_delay_slot_epc = pipe_is_branch_rf && (ctrl_pc_if[1:0] == 2'b00);
wire if_dslot_fault = in_delay_slot_epc || deferred_dslot_fetch;
wire [63:0] epc_adel_ex_adj = in_delay_slot_epc ? (ctrl_pc_if - 64'd4) : ctrl_pc_if;
wire [63:0] epc_tlbl_if_adj = if_dslot_fault ? (ctrl_pc_if - 64'd4) : ctrl_pc_if;

wire [63:0] epc_tlbl_invalid_if_adj = if_dslot_fault ? (ctrl_pc_if - 64'd4) : ctrl_pc_if;
wire [63:0] epc_tlbs_df_adj = in_delay_slot_epc ? (ctrl_pc_if - 64'd4) : ctrl_pc_if;
wire [63:0] epc_addr_misaligned_tc_adj = in_delay_slot_epc ? (ctrl_pc_if - 64'd4) : ctrl_pc_if;
wire [63:0] epc_sys_break_rf_adj = in_delay_slot_epc ? (alu_pc_rf - 64'd4) : alu_pc_rf;

wire [63:0] epc_rf_exc_adj =
    ds_df_q ? (alu_branch_pc_ex - 64'd8) :
    ds_ex_q ? (alu_branch_pc_ex - 64'd4) :
    alu_branch_pc_ex;

reg [63:0] epc_ex_exc_q;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) epc_ex_exc_q <= 64'd0;

    else if (dec_ovtrap_capable_comb_out && !pipe_reexec_rf)

        epc_ex_exc_q <= in_delay_slot ? (alu_pc_rf - 64'd4) : alu_pc_rf;end
wire [63:0] epc_ex_exc_adj = epc_ex_exc_q;

wire [63:0] epc_tc_adj = ds_tc_q ? (lsu_pc_tc - 64'd4) : lsu_pc_tc;

wire [63:0] exc_epc_candidate =
    (exc_adel_if && fetch_none) ? epc_tlbl_if_adj :
    exc_adel_ex   ? epc_adel_ex_adj :
    exc_adel_tc   ? epc_tc_adj :
    exc_ades_tc   ? epc_tc_adj :
    exc_mod_rf    ? epc_tc_adj :
    exc_tlbl_data_tc ? epc_tc_adj :
    ((exc_tlbl_invalid_if || exc_tlbl_rf) && fetch_none)
              ? (exc_tlbl_invalid_if ? epc_tlbl_invalid_if_adj : epc_tlbl_if_adj) :
    exc_tlbs_rf   ? epc_tc_adj :
    (exc_watch_if && fetch_none) ? epc_tlbl_if_adj :
    exc_watch_tc  ? epc_tc_adj :
    (exc_vcei_rf && fetch_none) ? epc_tlbl_if_adj :
    exc_vced_rf   ? epc_tc_adj :
    exc_dbe_rf    ? epc_tc_adj :

    (exc_sys_rf    && !fpu_fpe_req) ? epc_rf_exc_adj :
    (exc_bp_rf     && !fpu_fpe_req) ? epc_rf_exc_adj :
    (exc_ri_rf     && !fpu_fpe_req) ? epc_rf_exc_adj :
    (exc_cpu_rf    && !fpu_fpe_req) ? (dec_cop_rf_stage_rf ? (in_delay_slot ? (alu_pc_rf - 64'd4) : alu_pc_rf)
                                         : epc_rf_exc_adj) :
    (exc_ov_rf     && !fpu_fpe_req) ? epc_ex_exc_adj :
    (exc_tr_rf     && !fpu_fpe_req) ? epc_ex_exc_adj :
    exc_fpe_rf    ? (exc_fpe_retire ? (fpu_fpe_bd ? (fpu_fpe_epc - 64'd4) : fpu_fpe_epc)
                                    : (fpu_exc_bd ? (fpu_exc_epc - 64'd4) : fpu_exc_epc))
                                    :
    exc_int_rf    ? int_epc_adj :
    64'd0;

reg [63:0] epc_tc_q;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) epc_tc_q <= 64'd0;

    else if (exc_exc_rf)
        epc_tc_q <= exc_epc_candidate;
end

assign exc_epc_rf =
    (exc_exc_code_rf == 5'd4 && exc_adel_ex) ? alu_branch_pc_ex :
    exc_exc_rf ? exc_epc_candidate :
    epc_tc_q;

wire [63:0] exc_badvaddr_candidate_rf =
    (exc_adel_if && fetch_none) ? ctrl_pc_if :
    exc_adel_ex   ? alu_branch_target_ex :
    exc_adel_tc   ? lsu_badvaddr_tc :
    exc_ades_tc   ? lsu_badvaddr_tc :
    exc_mod_rf    ? lsu_badvaddr_tc :
    exc_tlbl_data_tc ? lsu_badvaddr_tc :
    ((exc_tlbl_invalid_if || exc_tlbl_rf) && fetch_none) ? (exc_tlbl_invalid_if ? ifu_pc_if : ctrl_pc_if) :
    exc_tlbs_rf   ? lsu_badvaddr_tc :
    (exc_watch_if && fetch_none) ? ctrl_pc_if :
    exc_watch_tc  ? lsu_badvaddr_tc :
    (exc_vcei_rf && fetch_none) ? ctrl_pc_if :
    exc_vced_rf   ? lsu_badvaddr_tc :
    64'd0;

assign exc_badvaddr_rf = exc_exc_rf ? exc_badvaddr_candidate_rf : 64'd0;

assign exc_badvaddr_we_rf =
    (exc_adel_if && fetch_none) ||
    exc_adel_ex   ||
    exc_adel_tc   ||
    exc_ades_tc   ||
    exc_mod_rf    ||
    exc_tlbl_data_tc ||
    ((exc_tlbl_invalid_if || exc_tlbl_rf) && fetch_none) ||
    exc_tlbs_rf   ||
    (exc_watch_if && fetch_none) ||
    exc_watch_tc  ||
    (exc_vcei_rf && fetch_none) ||
    exc_vced_rf;

endmodule
