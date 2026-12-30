// ============================================================================
// RICK-III 4k Processor Release
// RELEASE   : 0.1 (Pre-release)
// SOURCE    : rtl/core/rickiii_top.v
// ============================================================================
`timescale 1ns / 1ps

`include "rickiii_defines.vh"

module rickiii_top (
    input  wire                     clk,
    input  wire                     rst_n,

    input  wire [5:0]               int_hw,
    input  wire                     endian,

    output wire [3:0]               m_axi_awid,
    output wire [63:0]              m_axi_awaddr,
    output wire [7:0]               m_axi_awlen,
    output wire [2:0]               m_axi_awsize,
    output wire [1:0]               m_axi_awburst,
    output wire                     m_axi_awlock,
    output wire [3:0]               m_axi_awcache,
    output wire [2:0]               m_axi_awprot,
    output wire [3:0]               m_axi_awqos,
    output wire [3:0]               m_axi_awuser,
    output wire                     m_axi_awvalid,
    input  wire                     m_axi_awready,

    output wire [63:0]              m_axi_wdata,
    output wire [7:0]               m_axi_wstrb,
    output wire                     m_axi_wlast,
    output wire [3:0]               m_axi_wuser,
    output wire                     m_axi_wvalid,
    input  wire                     m_axi_wready,

    input  wire [3:0]               m_axi_bid,
    input  wire [1:0]               m_axi_bresp,
    input  wire                     m_axi_bvalid,
    output wire                     m_axi_bready,

    output wire [3:0]               m_axi_arid,
    output wire [63:0]              m_axi_araddr,
    output wire [7:0]               m_axi_arlen,
    output wire [2:0]               m_axi_arsize,
    output wire [1:0]               m_axi_arburst,
    output wire                     m_axi_arlock,
    output wire [3:0]               m_axi_arcache,
    output wire [2:0]               m_axi_arprot,
    output wire [3:0]               m_axi_arqos,
    output wire [3:0]               m_axi_aruser,
    output wire                     m_axi_arvalid,
    input  wire                     m_axi_arready,

    input  wire [3:0]               m_axi_rid,
    input  wire [63:0]              m_axi_rdata,
    input  wire [1:0]               m_axi_rresp,
    input  wire                     m_axi_rlast,
    input  wire                     m_axi_rvalid,
    output wire                     m_axi_rready
);

wire [63:0] icache_addr_if;
wire        icache_req_if;
wire [63:0] ifu_pc_if;
wire [31:0] ifu_instr_is;
wire        ifu_addr_misaligned_if;
wire        ifu_watch_raw_if;
wire        ifu_vcei_raw_if;
wire        ifu_ibe_raw_if;
    wire        ifu_tlbl_raw_if;
    wire        ifu_tlbl_invalid_raw_if;
wire        ifu_icache_bypass_if;
wire        ifu_tlb_bypass_if;
wire        ifu_stallreq_if;
wire        ifu_flushreq_is;
wire        ifu_is_capture_en;
wire        ifu_is_new_fetch;

wire [31:0] icache_data_is;
wire        icache_hit_is;
wire        icache_miss_is;
wire        icache_refill_done_is;
wire        icache_vcei_err_is;
wire        icache_bypass_mode_is;
wire [31:0] icache_bypass_data_is;
wire        icache_bypass_valid_is;
wire        icache_miss_req_is;
wire [63:0] icache_miss_addr_is;

wire [4:0]  pipe_rs1addr_rf, pipe_rs2addr_rf;

wire [31:0] pipe_instr_rf;
wire [6:0]  pipe_opcode_rf;
wire [4:0]  pipe_rs_rf, pipe_rt_rf, pipe_rd_rf;
wire [15:0] pipe_imm_rf;
wire [25:0] pipe_target_rf;
wire [5:0]  pipe_funct_rf;
wire [4:0]  pipe_shamt_rf;
wire        pipe_is_branch_rf, pipe_is_load_rf, pipe_is_store_rf;
wire        pipe_is_alu_rf, pipe_is_mdu_rf, pipe_is_cp0_rf;
wire [1:0]  pipe_mem_size_rf;
wire        pipe_mem_signed_rf;

wire [63:0] pipe_rs1data_rf, pipe_rs2data_rf;

wire        pipe_exc_rf;
wire        pipe_bd_rf;
wire [1:0]  pipe_cop_num_rf;
wire [4:0]  pipe_exc_code_rf;
wire [63:0] pipe_badvaddr_rf, pipe_epc_rf;
wire        pipe_badvaddr_we_rf;
wire        pipe_cp0_wr_tc;
wire        pipe_cp0_rd_rf;

wire        dec_dmfc0_rf = pipe_cp0_rd_rf && (pipe_instr_rf[25:21] == 5'd1);
wire [4:0]  pipe_cp0_addr_rf;
wire [4:0]  pipe_cp0_waddr_tc;
wire [63:0] pipe_cp0_wdata_tc;

wire        pipe_cp0_fwd_wr_ex;
wire [4:0]  pipe_cp0_fwd_addr_ex;
wire [63:0] pipe_cp0_fwd_data_ex;
wire        pipe_cp0_fwd_wr_df;
wire [4:0]  pipe_cp0_fwd_addr_df;
wire [63:0] pipe_cp0_fwd_data_df;
wire        pipe_cp0_fwd_wr_ds;
wire [4:0]  pipe_cp0_fwd_addr_ds;
wire [63:0] pipe_cp0_fwd_data_ds;
wire        pipe_cp0_fwd_wr_tc;
wire [4:0]  pipe_cp0_fwd_addr_tc;
wire [63:0] pipe_cp0_fwd_data_tc;

wire [63:0] pipe_pc_if;

wire        pipe_icache_bypass_rf, pipe_dcache_bypass_rf, pipe_tlb_bypass_rf;
wire        pipe_dcache_bypass_df, pipe_tlb_bypass_df;
wire        pipe_endian_be_rf, pipe_endian_swap_en_rf;
wire [63:0] pipe_watchlo_rf;
wire [31:0] pipe_watchhi_rf;

wire        pipe_flush_if, pipe_flush_is, pipe_flush_rf;
wire        pipe_flush_ex, pipe_flush_df, pipe_flush_ds, pipe_flush_tc;

wire        pipe_stall_if, pipe_stall_is, pipe_stall_rf;
wire        pipe_stall_ex, pipe_stall_df, pipe_stall_ds, pipe_stall_tc;
wire        pipe_adel_hold_ex;
wire        pipe_mdu_oper_rdy_rf;

wire        bus_icache_refill_en, bus_dcache_refill_en, bus_dcache_wb_ack;
wire        bus_icache_refill_full;
wire [63:0] bus_icache_refill_addr, bus_dcache_refill_addr;
wire [255:0] bus_icache_refill_data, bus_dcache_refill_data;
wire [7:0]  bus_icache_refill_vidx;
wire [7:0]  icache_ar_vidx;

wire [63:0] bus_rdata_ds;
wire [63:0] bus_rdata_addr_ds;
wire [2:0]  bus_rdata_size_ds;
wire        bus_rvalid_ds;

wire        bus_err_i_is, bus_err_d_tc;
wire        bus_wack_tc;
wire        bus_lsu_store_stall_ds;
wire        bus_store_done_tc;
wire        bus_store_pending;
wire        bus_store_in_flight;
wire [63:0] bus_store_addr;
wire [63:0] bus_store_data;
wire [7:0]  bus_store_wstrb;

wire [63:0] tlb_paddr_if, tlb_paddr_bypass_if;
wire        tlb_hit_if, tlb_hit_bypass_if;
wire        tlb_miss_if, tlb_dirty_if;

wire [63:0] tlb_paddr_df, tlb_paddr_bypass_df;
    wire        tlb_hit_df, tlb_hit_bypass_df;

    wire [63:0] tlb_paddr_df_raw;
    wire        tlb_hit_df_raw;

    wire        cacheop_tlb_bypass;
    wire        tlb_invalid_if, tlb_invalid_df;
wire        tlb_miss_df, tlb_dirty_df;

wire [63:0] alu_result_ex, alu_addr_ex, alu_branch_target_ex, alu_branch_pc_ex;
wire [63:0] alu_pc_rf;
wire        alu_branch_taken_ex;
wire        alu_addr_misaligned_ex, alu_overflow_ex, alu_trap_ex;
wire        alu_overflow_d_out, alu_trap_d_out;
wire [4:0]  alu_rd_ex;
wire        alu_regwrite_ex;

wire        alu_flushreq_ex;

wire        mdu_start_ex, mdu_read_lohi_ex;
wire [63:0] mdu_lo_ex, mdu_hi_ex;
wire [4:0]  mdu_rd_ex;
wire        mdu_regwrite_ex, mdu_stallreq_ex;
wire        mdu_slipreq_rf, mdu_prod_pending;

wire [63:0] mdu_wb_result_ex;
wire [4:0]  mdu_wb_rd_ex;
wire        mdu_wb_regwrite_ex;

wire [63:0] dcache_data_ds, dcache_miss_addr_ds, dcache_victim_addr_ds;
wire        dcache_hit_tc, dcache_refill_done_tc;
wire        dcache_tagerr_tc, dcache_dirty_tc, dcache_busy_ds;
wire        dcache_miss_ds, dcache_miss_req_ds, dcache_miss_settle, dcache_victim_req_ds;

wire [255:0] dcache_victim_data_ds, dcache_victim_wstrb_ds;
wire        dcache_victim_aw_done;
wire        dcache_victim_is_miss;
wire        dcache_victim_is_cacheop;

wire [63:0] dcache_bypass_rdata_ds;
wire        dcache_bypass_rvalid_ds, dcache_bypass_wack_tc, dcache_bypass_exc_tc;
wire [63:0] dcache_refill_paddr_ds;

wire        dcache_vced_err_tc;

wire [63:0] dcache_addr_df, dcache_wdata_df;
wire [7:0]  dcache_wstrb_df;
wire        dcache_req_df, dcache_we_df;
wire        dcache_ds_store_allow;

wire        lsu_axireq_ds, lsu_axiwe_ds;
wire        lsu_store_seq_ds;
wire        lsu_tc_load_pending;
wire [63:0] lsu_tc_load_addr;
wire [2:0]  lsu_tc_load_size;
wire [1:0]  lsu_axiburst_ds;
wire [7:0]  lsu_axilen_ds, lsu_axiwstrb_ds;
wire [3:0]  lsu_axiid_ds;
wire [2:0]  lsu_axisize_ds;
wire [63:0] lsu_axiaddr_ds, lsu_axiwdata_ds;

wire [63:0] lsu_load_data_tc;
wire [4:0]  lsu_rt_tc;
wire        lsu_load_tc;

wire        lsu_load_ds;
wire        lsu_load_ds_unalign;
wire [4:0]  lsu_load_rt_ds;
wire [63:0] lsu_load_data_ds;
wire [4:0]  lsu_load_rt_ds_unalign;
wire [63:0] lsu_load_data_ds_unalign;

wire        lsu_addr_misaligned_tc, lsu_addr_xkbad_tc, lsu_tc_reexec, lsu_mod_raw_tc, lsu_watch_raw_tc;
    wire        lsu_vced_raw_tc, lsu_dbe_raw_tc, lsu_tlb_raw_tc;
    wire        lsu_tlb_invalid_raw_tc;
wire        lsu_store_tc;
wire        lsu_store_req_tc;
wire [63:0] lsu_badvaddr_tc, lsu_pc_tc, lsu_pc_ds, lsu_df_pc_q;

wire        lsu_dcache_bypass_df, lsu_tlb_bypass_df, lsu_tlb_bypass_tc;
wire        lsu_dcache_port_busy;
wire [63:0] lsu_dcache_addr_ds;
wire        lsu_ds_tlb_hit_out;
wire [63:0] lsu_ds_paddr_out;
wire [63:0] lsu_lladdr_tc;
wire [63:0] lsu_tc_store_wdata;
wire [7:0]  lsu_tc_store_wstrb;
wire        lsu_tc_store_valid;

wire        lsu_stallreq_df, lsu_stallreq_tc, lsu_flushreq_df;

wire [63:0]               lsu_alu_result_tc;
wire [4:0]                lsu_alu_rd_tc;
wire                      lsu_alu_regwrite_tc;

wire [63:0]               lsu_mdu_lo_tc;
wire [63:0]               lsu_mdu_hi_tc;
wire [4:0]                lsu_mdu_rd_tc;
wire                      lsu_mdu_regwrite_tc;

wire [63:0] cp0_epc_rf;
wire [63:0] cp0_error_epc_rf;
wire [31:0] cp0_status_rf;
wire [31:0] cp0_cause_rf;
wire [63:0] cp0_badvaddr_rf;
wire [31:0] cp0_config_rf;
wire [2:0]  cp0_config_k0_rf;
wire        cp0_config_be_rf;
wire [31:0] cp0_prid_rf;
wire [63:0] cp0_entryhi_rf;
wire [63:0] cp0_entrylo0_rf;
wire [63:0] cp0_entrylo1_rf;
wire [31:0]  cp0_index_rf;
wire [5:0]   cp0_random_rf;
wire [63:0] cp0_entryhi_wr, cp0_entrylo0_wr, cp0_entrylo1_wr;

    wire        pipe_tlbr_tc, pipe_tlbp_tc, pipe_tlbwr_tc, pipe_tlbwi_tc;

wire [63:0] tlb_read_entryhi;
wire [11:0] tlb_read_pagemask;
wire [11:0] cp0_pagemask_out;
wire [63:0] tlb_read_entrylo0;
wire [63:0] tlb_read_entrylo1;

wire        tlb_probe_hit;
wire [5:0]  tlb_probe_index;

wire [2:0]  tlb_c_df;

wire [2:0]  tlb_c_if;

wire        pipe_is_load_ex, pipe_is_store_ex;
wire        pipe_is_fpu_ld_ex;
wire        pipe_fpu_family_rf;

wire        fpu_stallreq_rf, fpu_exc_req, fpu_c_bit;
wire [63:0] fpu_exc_epc;
wire        fpu_exc_bd;
wire        fpu_fpe_req, fpu_fpe_bd, fpu_inflight;
wire [63:0] fpu_fpe_epc;
wire        in_delay_slot;
wire        fpu_mov_we_rf;
wire [63:0] fpu_mov_data_rf;
wire        fpu_store_sel_rf;
wire [63:0] fpu_store_data_rf;
wire        lsu_fpu_load_tc, lsu_fpu_load_dbl_tc;
wire        pipe_sc_store_ok_ds;
wire [63:0] cp0_watchlo_rf;
wire [31:0] cp0_watchhi_rf;
wire [63:0] cp0_rdata_rf;
wire        cp0_int_pending;
wire        cp0_ll_bit;
wire [63:0] cp0_taglo_rf;
wire        pipe_eret_tc;
wire        pipe_eret_ex;
wire        pipe_ll_tc;
wire        pipe_sc_tc;

wire        ctrl_cache_req_df;
wire        ctrl_cache_probe_df;
wire        ctrl_cache_tlb_lookup_df;
wire        cacheop_refill_block;
wire        ctrl_is_cache_ex;
wire [2:0]  ctrl_cache_op_df;
wire        ctrl_cache_is_d_df;
wire        ctrl_cache_idx_inv;
wire        ctrl_cache_idx_sttag;
wire        ctrl_cache_idx_ldtag;
wire        ctrl_cache_hit_inv;
wire        ctrl_cache_stall;
wire [63:0] ctrl_cache_taglo_wr;
wire [63:0] icache_cacheop_taglo_rd;
wire        icache_cacheop_done;
wire        icache_fill_req;
wire        icache_fill_busy;
wire        dcache_refill_busy;
wire [63:0] dcache_cacheop_taglo_rd;
wire        dcache_cacheop_done;
wire        dcache_cacheop_wb_busy;

wire [63:0] cacheop_addr_df;

wire [63:0] cacheop_paddr_df;

wire [63:0] regfile_rs1data_rf;
wire [63:0] regfile_rs2data_rf;

wire [63:0]              pipe_wb_data_tc;
wire [4:0]               pipe_wb_waddr_tc;
wire                     pipe_wb_we_tc;

wire        pipe_is_ldl_ex, pipe_is_ldr_ex, pipe_is_sdl_ex, pipe_is_sdr_ex;
wire        pipe_is_lwl_ex, pipe_is_lwr_ex, pipe_is_swl_ex, pipe_is_swr_ex;
wire [4:0]  pipe_rt_ex;
wire [1:0]  pipe_mem_size_ex;
wire        pipe_mem_signed_ex;
wire        pipe_endian_be_ex, pipe_endian_swap_en_ex;
wire [63:0] pipe_watchlo_ex;
wire [31:0] pipe_watchhi_ex;
wire        pipe_dcache_bypass_ex, pipe_tlb_bypass_ex;
wire [63:0] pipe_rs2data_ex;
wire        pipe_reexec_ex;
wire        pipe_reexec_rf;
wire        pipe_memop_rep_ex;
wire [7:0]  pipe_inst_tag_rf;
wire [7:0]  alu_inst_tag_ex;
wire        pipe_br_likely_nullify;

ifu u_ifu (
    .clk                        (clk),
    .rst_n                      (rst_n),
    .pipe_stall_if              (pipe_stall_if),
    .pipe_flush_if              (pipe_flush_if),
    .pipe_stall_rf              (pipe_stall_rf),
    .pipe_flush_rf              (pipe_flush_rf),
    .pipe_pc_if                 (pipe_pc_if),
    .pipe_icache_bypass_rf      (pipe_icache_bypass_rf),
    .pipe_tlb_bypass_rf         (pipe_tlb_bypass_rf),
    .tlb_invalid_if             (tlb_invalid_if),
    .tlb_hit_if                 (tlb_hit_if),
    .pipe_watchlo_rf            (pipe_watchlo_rf),
    .pipe_watchhi_rf            (pipe_watchhi_rf),
    .icache_addr_if             (icache_addr_if),
    .icache_req_if              (icache_req_if),
    .icache_data_is             (icache_data_is),
    .icache_hit_is              (icache_hit_is),
    .icache_miss_is             (icache_miss_is),
    .icache_refill_done_is      (icache_refill_done_is),
    .icache_vcei_err_is         (icache_vcei_err_is),
    .icache_bypass_data_is      (icache_bypass_data_is),
    .icache_bypass_valid_is     (icache_bypass_valid_is),
    .bus_err_i_is               (bus_err_i_is),
    .ifu_pc_if                  (ifu_pc_if),
    .ifu_instr_is               (ifu_instr_is),
    .ifu_addr_misaligned_if     (ifu_addr_misaligned_if),
    .ifu_watch_raw_if           (ifu_watch_raw_if),
    .ifu_vcei_raw_if            (ifu_vcei_raw_if),
    .ifu_ibe_raw_if             (ifu_ibe_raw_if),
    .ifu_tlbl_raw_if            (ifu_tlbl_raw_if),
    .ifu_tlbl_invalid_raw_if    (ifu_tlbl_invalid_raw_if),
    .ifu_icache_bypass_if       (ifu_icache_bypass_if),
    .ifu_tlb_bypass_if          (ifu_tlb_bypass_if),
    .ifu_stallreq_if            (ifu_stallreq_if),
    .ifu_flushreq_is            (ifu_flushreq_is),
    .ifu_is_capture_en          (ifu_is_capture_en),
    .ifu_is_new_fetch           (ifu_is_new_fetch)
);

icache u_icache (
    .clk                        (clk),
    .rst_n                      (rst_n),
    .ifu_icache_addr_if         (icache_addr_if),
    .ifu_icache_req_if          (icache_req_if),
    .ifu_icache_bypass_if       (ifu_icache_bypass_if),
    .tlb_paddr_if               (tlb_paddr_if),
    .tlb_hit_if                 (tlb_hit_if),
    .endian_be                  (pipe_endian_be_rf),
    .bus_icache_refill_en       (bus_icache_refill_en),
    .bus_icache_refill_addr     (bus_icache_refill_addr),
    .bus_icache_refill_data     (bus_icache_refill_data),
    .bus_icache_refill_full     (bus_icache_refill_full),
    .bus_icache_refill_vidx     (bus_icache_refill_vidx),
    .cacheop_req_i              (ctrl_cache_req_df),
    .cacheop_df_lookup          (ctrl_cache_tlb_lookup_df),
    .cacheop_abort              (pipe_flush_df),
    .cacheop_is_d               (ctrl_cache_is_d_df),
    .cacheop_op                 (ctrl_cache_op_df),
    .cacheop_addr               (cacheop_addr_df),
    .cacheop_paddr              (cacheop_paddr_df),
    .cacheop_taglo              (ctrl_cache_taglo_wr),
    .cacheop_taglo_rd           (icache_cacheop_taglo_rd),
    .cacheop_done               (icache_cacheop_done),
    .icache_fill_req            (icache_fill_req),
    .icache_fill_busy           (icache_fill_busy),
    .icache_data_is             (icache_data_is),
    .icache_hit_is              (icache_hit_is),
    .icache_miss_is             (icache_miss_is),
    .icache_refill_done_is      (icache_refill_done_is),
    .icache_vcei_err_is         (icache_vcei_err_is),
    .icache_bypass_mode_is     (icache_bypass_mode_is),
    .icache_bypass_data_is      (icache_bypass_data_is),
    .icache_bypass_valid_is     (icache_bypass_valid_is),
    .icache_miss_req_is         (icache_miss_req_is),
    .icache_miss_addr_is        (icache_miss_addr_is),
    .icache_ar_vidx             (icache_ar_vidx)
);

tlb u_tlb (
    .clk                        (clk),
    .rst_n                      (rst_n),
    .ifu_pc_if                  (pipe_pc_if),
    .tlb_asid_if                (cp0_entryhi_rf[7:0]),
    .ifu_tlb_bypass_if          (ifu_tlb_bypass_if),
    .alu_addr_ex                (dcache_addr_df),
    .cacheop_lookup_df          (ctrl_cache_tlb_lookup_df),
    .cacheop_va_df              (cacheop_addr_df),
    .cacheop_bypass_df          (cacheop_tlb_bypass),
    .tlb_asid_df                (cp0_entryhi_rf[7:0]),
    .lsu_tlb_bypass_df          (lsu_tlb_bypass_df),
    .cp0_entryhi_wr             (cp0_entryhi_wr),
    .cp0_entrylo0_wr            (cp0_entrylo0_wr),
    .cp0_entrylo1_wr            (cp0_entrylo1_wr),
    .cp0_entryhi_rf             (cp0_entryhi_rf),
    .cp0_entrylo0_rf            (cp0_entrylo0_rf),
    .cp0_entrylo1_rf            (cp0_entrylo1_rf),
    .cp0_index_rf               (cp0_index_rf[5:0]),
    .tlbwr_en                   (pipe_tlbwr_tc),
    .tlbwi_en                   (pipe_tlbwi_tc),
    .tlbwr_index                (cp0_random_rf),
    .tlb_read_en                (pipe_tlbr_tc),
    .tlb_read_index             (cp0_index_rf[5:0]),
    .tlb_probe_en               (pipe_tlbp_tc),
    .tlb_probe_vaddr            ({cp0_entryhi_rf[63:13], 13'b0}),
    .tlb_probe_asid             (cp0_entryhi_rf[7:0]),
    .tlb_paddr_if               (tlb_paddr_if),
    .tlb_hit_if                 (tlb_hit_if),
    .tlb_miss_if                (tlb_miss_if),
    .tlb_invalid_if             (tlb_invalid_if),
    .tlb_paddr_bypass_if        (tlb_paddr_bypass_if),
    .tlb_hit_bypass_if          (tlb_hit_bypass_if),
    .tlb_dirty_if               (tlb_dirty_if),
    .tlb_paddr_df               (tlb_paddr_df),
    .tlb_hit_df                 (tlb_hit_df),
    .tlb_miss_df                (tlb_miss_df),
    .tlb_invalid_df             (tlb_invalid_df),
    .tlb_paddr_bypass_df        (tlb_paddr_bypass_df),
    .tlb_hit_bypass_df          (tlb_hit_bypass_df),
    .tlb_paddr_df_raw_o         (tlb_paddr_df_raw),
    .tlb_hit_df_raw_o           (tlb_hit_df_raw),
    .tlb_dirty_df               (tlb_dirty_df),
    .tlb_c_df                   (tlb_c_df),
    .tlb_c_if                   (tlb_c_if),
    .tlb_read_entryhi           (tlb_read_entryhi),
    .tlb_read_entrylo0          (tlb_read_entrylo0),
    .tlb_read_entrylo1          (tlb_read_entrylo1),
    .tlb_read_pagemask          (tlb_read_pagemask),
    .tlb_probe_hit              (tlb_probe_hit),
    .tlb_probe_index            (tlb_probe_index),
    .tlb_pagemask               (cp0_pagemask_out)
);

pipe u_pipe (
    .clk                        (clk),
    .rst_n                      (rst_n),
    .ifu_instr_is               (ifu_instr_is),
    .ifu_pc_if                  (ifu_pc_if),
    .ifu_addr_misaligned_if     (ifu_addr_misaligned_if),
    .ifu_watch_raw_if           (ifu_watch_raw_if),
    .ifu_vcei_raw_if            (ifu_vcei_raw_if),
    .ifu_ibe_raw_if             (ifu_ibe_raw_if),
    .ifu_tlbl_raw_if            (ifu_tlbl_raw_if),
    .ifu_tlbl_invalid_raw_if    (ifu_tlbl_invalid_raw_if),
    .ifu_tlb_bypass_if          (ifu_tlb_bypass_if),
    .alu_branch_taken_ex  (alu_branch_taken_ex),
    .alu_branch_target_ex (alu_branch_target_ex),
    .alu_branch_pc_ex     (alu_branch_pc_ex),
    .alu_pc_rf             (alu_pc_rf),
    .alu_addr_misaligned_ex     (alu_addr_misaligned_ex),
    .alu_overflow_ex            (alu_overflow_ex),
    .alu_overflow_d_out         (alu_overflow_d_out),
    .alu_trap_ex                (alu_trap_ex),
    .alu_trap_d_out             (alu_trap_d_out),
    .alu_result_ex              (alu_result_ex),
    .alu_rd_ex                  (alu_rd_ex),
    .alu_regwrite_ex            (alu_regwrite_ex),
    .mdu_lo_ex                  (mdu_lo_ex),
    .mdu_hi_ex                  (mdu_hi_ex),
    .mdu_rd_ex                  (mdu_rd_ex),
    .mdu_regwrite_ex            (mdu_regwrite_ex),
    .mdu_wb_result_ex           (mdu_wb_result_ex),
    .mdu_wb_rd_ex               (mdu_wb_rd_ex),
    .mdu_wb_regwrite_ex         (mdu_wb_regwrite_ex),
    .lsu_alu_result_tc          (lsu_alu_result_tc),
    .lsu_alu_rd_tc              (lsu_alu_rd_tc),
    .lsu_alu_regwrite_tc        (lsu_alu_regwrite_tc),
    .lsu_mdu_lo_tc              (lsu_mdu_lo_tc),
    .lsu_mdu_hi_tc              (lsu_mdu_hi_tc),
    .lsu_mdu_rd_tc              (lsu_mdu_rd_tc),
    .lsu_mdu_regwrite_tc        (lsu_mdu_regwrite_tc),
    .lsu_load_data_tc           (lsu_load_data_tc),
    .lsu_rt_tc                  (lsu_rt_tc),
    .lsu_load_tc                (lsu_load_tc),
    .lsu_load_ds                (lsu_load_ds),
    .lsu_load_ds_unalign        (lsu_load_ds_unalign),
    .lsu_load_rt_ds             (lsu_load_rt_ds_unalign),
    .lsu_load_data_ds           (lsu_load_data_ds_unalign),
    .lsu_fpu_load_tc            (lsu_fpu_load_tc),
    .fpu_stallreq_rf            (fpu_stallreq_rf),
    .fpu_exc_req                (fpu_exc_req),
    .fpu_exc_epc                (fpu_exc_epc),
    .fpu_exc_bd                 (fpu_exc_bd),
    .fpu_fpe_req                (fpu_fpe_req),
    .fpu_fpe_epc                (fpu_fpe_epc),
    .fpu_fpe_bd                 (fpu_fpe_bd),
    .fpu_inflight               (fpu_inflight),
    .in_delay_slot              (in_delay_slot),
    .fpu_store_sel_rf           (fpu_store_sel_rf),
    .fpu_store_data_rf          (fpu_store_data_rf),
    .lsu_addr_misaligned_tc     (lsu_addr_misaligned_tc),
    .lsu_addr_xkbad_tc          (lsu_addr_xkbad_tc),
    .lsu_tc_reexec              (lsu_tc_reexec),
    .lsu_mod_raw_tc             (lsu_mod_raw_tc),
    .lsu_watch_raw_tc           (lsu_watch_raw_tc),
    .lsu_vced_raw_tc            (lsu_vced_raw_tc),
    .lsu_dbe_raw_tc             (lsu_dbe_raw_tc),
    .lsu_tlb_raw_tc             (lsu_tlb_raw_tc),
    .lsu_tlb_invalid_raw_tc     (lsu_tlb_invalid_raw_tc),
    .lsu_store_tc               (lsu_store_tc),
    .lsu_store_req_tc           (lsu_store_req_tc),
    .lsu_badvaddr_tc            (lsu_badvaddr_tc),
    .lsu_pc_tc                  (lsu_pc_tc),
    .lsu_pc_ds                  (lsu_pc_ds),
    .lsu_df_pc_q                (lsu_df_pc_q),
    .bus_err_d_tc               (bus_err_d_tc),
    .bus_store_in_flight        (bus_store_in_flight),
    .alu_addr_ex                (alu_addr_ex),
    .ifu_stallreq_if            (ifu_stallreq_if),
    .ifu_flushreq_is            (ifu_flushreq_is),
    .ifu_is_capture_en          (ifu_is_capture_en),
    .ifu_is_new_fetch           (ifu_is_new_fetch),
    .lsu_stallreq_df            (lsu_stallreq_df),
    .lsu_dcache_req_df          (lsu_dcache_port_busy),
    .lsu_stallreq_tc            (lsu_stallreq_tc),
    .lsu_flushreq_df            (lsu_flushreq_df),
    .lsu_tlb_bypass_df          (lsu_tlb_bypass_df),
    .lsu_tlb_bypass_tc          (lsu_tlb_bypass_tc),
    .alu_flushreq_ex            (alu_flushreq_ex),
    .mdu_stallreq_ex            (mdu_stallreq_ex),
    .mdu_slipreq_rf             (mdu_slipreq_rf),
    .mdu_prod_pending           (mdu_prod_pending),
    .cp0_epc_rf                 (cp0_epc_rf),
    .cp0_error_epc_rf           (cp0_error_epc_rf),
    .cp0_status_rf              (cp0_status_rf),
    .cp0_ll_bit                 (cp0_ll_bit),
    .cp0_taglo_rf               (cp0_taglo_rf),
    .cp0_cause_rf               (cp0_cause_rf),
    .cp0_config_k0_rf           (cp0_config_k0_rf),
    .cp0_config_be_rf           (cp0_config_be_rf),
    .tlb_c_if                   (tlb_c_if),
    .cp0_watchlo_rf             (cp0_watchlo_rf),
    .cp0_watchhi_rf             (cp0_watchhi_rf),
    .cp0_int_pending            (cp0_int_pending),

    .tlb_hit_df                 (tlb_hit_df),
    .tlb_paddr_df_raw           (tlb_paddr_df_raw),
    .cacheop_tlb_bypass_o       (cacheop_tlb_bypass),
    .regfile_rs1data_rf         (regfile_rs1data_rf),
    .regfile_rs2data_rf         (regfile_rs2data_rf),
    .pipe_rs1addr_rf            (pipe_rs1addr_rf),
    .pipe_rs2addr_rf            (pipe_rs2addr_rf),
    .pipe_instr_rf              (pipe_instr_rf),
    .pipe_opcode_rf             (pipe_opcode_rf),
    .pipe_rs_rf                 (pipe_rs_rf),
    .pipe_rt_rf                 (pipe_rt_rf),
    .pipe_rd_rf                 (pipe_rd_rf),
    .pipe_imm_rf                (pipe_imm_rf),
    .pipe_target_rf             (pipe_target_rf),
    .pipe_funct_rf              (pipe_funct_rf),
    .pipe_shamt_rf              (pipe_shamt_rf),
    .pipe_is_branch_rf          (pipe_is_branch_rf),
    .pipe_is_load_rf            (pipe_is_load_rf),
    .pipe_is_store_rf           (pipe_is_store_rf),
    .pipe_is_alu_rf             (pipe_is_alu_rf),
    .pipe_is_mdu_rf             (pipe_is_mdu_rf),
    .pipe_is_cp0_rf             (pipe_is_cp0_rf),
    .pipe_mem_size_rf           (pipe_mem_size_rf),
    .pipe_mem_signed_rf         (pipe_mem_signed_rf),
    .pipe_rs1data_rf            (pipe_rs1data_rf),
    .pipe_rs2data_rf            (pipe_rs2data_rf),
    .pipe_exc_rf                (pipe_exc_rf),
    .pipe_exc_code_rf           (pipe_exc_code_rf),
    .pipe_badvaddr_rf           (pipe_badvaddr_rf),
    .pipe_badvaddr_we_rf        (pipe_badvaddr_we_rf),
    .pipe_epc_rf                (pipe_epc_rf),
    .pipe_bd_rf                 (pipe_bd_rf),
    .pipe_cop_num_rf            (pipe_cop_num_rf),
    .pipe_cp0_wr_tc             (pipe_cp0_wr_tc),
    .pipe_cp0_rd_rf             (pipe_cp0_rd_rf),
    .pipe_cp0_addr_rf           (pipe_cp0_addr_rf),
    .pipe_cp0_waddr_tc          (pipe_cp0_waddr_tc),
    .pipe_cp0_wdata_tc          (pipe_cp0_wdata_tc),
    .pipe_cp0_fwd_wr_ex         (pipe_cp0_fwd_wr_ex),
    .pipe_cp0_fwd_addr_ex       (pipe_cp0_fwd_addr_ex),
    .pipe_cp0_fwd_data_ex       (pipe_cp0_fwd_data_ex),
    .pipe_cp0_fwd_wr_df         (pipe_cp0_fwd_wr_df),
    .pipe_cp0_fwd_addr_df       (pipe_cp0_fwd_addr_df),
    .pipe_cp0_fwd_data_df       (pipe_cp0_fwd_data_df),
    .pipe_cp0_fwd_wr_ds         (pipe_cp0_fwd_wr_ds),
    .pipe_cp0_fwd_addr_ds       (pipe_cp0_fwd_addr_ds),
    .pipe_cp0_fwd_data_ds       (pipe_cp0_fwd_data_ds),
    .pipe_cp0_fwd_wr_tc         (pipe_cp0_fwd_wr_tc),
    .pipe_cp0_fwd_addr_tc       (pipe_cp0_fwd_addr_tc),
    .pipe_cp0_fwd_data_tc       (pipe_cp0_fwd_data_tc),
    .pipe_eret_tc               (pipe_eret_tc),
    .pipe_eret_ex               (pipe_eret_ex),
    .pipe_tlbr_tc               (pipe_tlbr_tc),
    .pipe_tlbp_tc               (pipe_tlbp_tc),
    .pipe_tlbwr_tc              (pipe_tlbwr_tc),
    .pipe_tlbwi_tc              (pipe_tlbwi_tc),
    .pipe_ll_tc                 (pipe_ll_tc),
    .pipe_sc_tc                 (pipe_sc_tc),
    .ctrl_cache_req_df          (ctrl_cache_req_df),
    .ctrl_cache_probe_df        (ctrl_cache_probe_df),
    .ctrl_cache_tlb_lookup_df   (ctrl_cache_tlb_lookup_df),
    .ctrl_is_cache_ex           (ctrl_is_cache_ex),
    .ctrl_cache_op_df           (ctrl_cache_op_df),
    .ctrl_cache_is_d_df         (ctrl_cache_is_d_df),
    .ctrl_cache_idx_inv         (ctrl_cache_idx_inv),
    .ctrl_cache_idx_sttag       (ctrl_cache_idx_sttag),
    .ctrl_cache_idx_ldtag       (ctrl_cache_idx_ldtag),
    .ctrl_cache_hit_inv         (ctrl_cache_hit_inv),
    .ctrl_cache_stall           (ctrl_cache_stall),
    .cacheop_wb_busy            (dcache_cacheop_wb_busy),
    .cacheop_refill_block       (cacheop_refill_block),
    .icache_fill_busy           (icache_fill_busy),
    .dcache_refill_busy         (dcache_refill_busy),
    .ctrl_cache_taglo_wr        (ctrl_cache_taglo_wr),
    .cacheop_addr_df            (cacheop_addr_df),
    .cacheop_paddr_df           (cacheop_paddr_df),
    .pipe_pc_if                 (pipe_pc_if),
    .pipe_icache_bypass_rf      (pipe_icache_bypass_rf),
    .pipe_dcache_bypass_rf      (pipe_dcache_bypass_rf),
    .pipe_tlb_bypass_rf         (pipe_tlb_bypass_rf),
    .pipe_dcache_bypass_df      (pipe_dcache_bypass_df),
    .pipe_tlb_bypass_df         (pipe_tlb_bypass_df),
    .pipe_endian_be_rf          (pipe_endian_be_rf),
    .pipe_endian_swap_en_rf     (pipe_endian_swap_en_rf),
    .pipe_watchlo_rf            (pipe_watchlo_rf),
    .pipe_watchhi_rf            (pipe_watchhi_rf),
    .pipe_flush_if              (pipe_flush_if),
    .pipe_flush_is              (pipe_flush_is),
    .pipe_flush_rf              (pipe_flush_rf),
    .pipe_flush_ex              (pipe_flush_ex),
    .pipe_flush_df              (pipe_flush_df),
    .pipe_flush_ds              (pipe_flush_ds),
    .pipe_flush_tc              (pipe_flush_tc),
    .pipe_stall_if              (pipe_stall_if),
    .pipe_stall_is              (pipe_stall_is),
    .pipe_stall_rf              (pipe_stall_rf),
    .pipe_stall_ex              (pipe_stall_ex),
    .pipe_stall_df              (pipe_stall_df),
    .pipe_stall_ds              (pipe_stall_ds),
    .pipe_stall_tc              (pipe_stall_tc),
    .pipe_mdu_oper_rdy_rf       (pipe_mdu_oper_rdy_rf),
    .pipe_wb_data_tc            (pipe_wb_data_tc),
    .pipe_wb_waddr_tc           (pipe_wb_waddr_tc),
    .pipe_wb_we_tc              (pipe_wb_we_tc),
    .pipe_is_load_ex            (pipe_is_load_ex),
    .pipe_is_store_ex           (pipe_is_store_ex),
    .pipe_is_fpu_ld_ex          (pipe_is_fpu_ld_ex),
    .pipe_fpu_family_rf         (pipe_fpu_family_rf),
    .pipe_sc_store_ok_ds        (pipe_sc_store_ok_ds),
    .pipe_is_ldl_ex             (pipe_is_ldl_ex),
    .pipe_is_ldr_ex             (pipe_is_ldr_ex),
    .pipe_is_sdl_ex             (pipe_is_sdl_ex),
    .pipe_is_sdr_ex             (pipe_is_sdr_ex),
    .pipe_is_lwl_ex             (pipe_is_lwl_ex),
    .pipe_is_lwr_ex             (pipe_is_lwr_ex),
    .pipe_is_swl_ex             (pipe_is_swl_ex),
    .pipe_is_swr_ex             (pipe_is_swr_ex),
    .pipe_rt_ex                 (pipe_rt_ex),
    .pipe_mem_size_ex           (pipe_mem_size_ex),
    .pipe_mem_signed_ex         (pipe_mem_signed_ex),
    .pipe_endian_be_ex          (pipe_endian_be_ex),
    .pipe_endian_swap_en_ex     (pipe_endian_swap_en_ex),
    .pipe_watchlo_ex            (pipe_watchlo_ex),
    .pipe_watchhi_ex            (pipe_watchhi_ex),
    .pipe_dcache_bypass_ex      (pipe_dcache_bypass_ex),
    .pipe_tlb_bypass_ex         (pipe_tlb_bypass_ex),
    .pipe_rs2data_ex            (pipe_rs2data_ex),
    .pipe_reexec_ex             (pipe_reexec_ex),
    .pipe_reexec_rf             (pipe_reexec_rf),
    .pipe_memop_rep_ex          (pipe_memop_rep_ex),
    .pipe_alu_inst_tag_ex       (alu_inst_tag_ex),
    .pipe_br_likely_nullify     (pipe_br_likely_nullify),
    .pipe_adel_hold_ex          (pipe_adel_hold_ex),
    .pipe_inst_tag_rf           (pipe_inst_tag_rf)
);

alu u_alu (
    .clk                        (clk),
    .rst_n                      (rst_n),
    .ifu_pc_if                  (ifu_pc_if),
    .pipe_pc_if                 (pipe_pc_if),
    .pipe_rs1data_rf            (pipe_rs1data_rf),
    .pipe_rs2data_rf            (pipe_rs2data_rf),
    .pipe_target_rf             (pipe_target_rf),
    .pipe_imm_rf                (pipe_imm_rf),
    .pipe_opcode_rf             (pipe_opcode_rf),
    .pipe_funct_rf              (pipe_funct_rf),
 	.pipe_rs_rf					(pipe_rs_rf),
	.pipe_rt_rf					(pipe_rt_rf),
    .pipe_rd_rf                 (pipe_rd_rf),
    .pipe_is_alu_rf             (pipe_is_alu_rf),
    .pipe_is_branch_rf          (pipe_is_branch_rf),
    .pipe_stall_ex              (pipe_stall_ex),
    .pipe_flush_ex              (pipe_flush_ex),
    .pipe_reexec_ex             (pipe_reexec_ex),
    .pipe_reexec_rf             (pipe_reexec_rf),
    .pipe_br_likely_nullify     (pipe_br_likely_nullify),
    .pipe_stall_rf              (pipe_stall_rf),
    .pipe_inst_tag_rf           (pipe_inst_tag_rf),
    .pipe_flush_rf              (pipe_flush_rf),
    .pipe_stall_is              (pipe_stall_is),
    .pipe_flush_is              (pipe_flush_is),
    .pipe_cp0_rd_rf             (pipe_cp0_rd_rf),
    .pipe_cp0_dmfc0_rf          (dec_dmfc0_rf),
    .cp0_rdata_rf               (cp0_rdata_rf),
    .fpu_mov_data_rf            (fpu_mov_data_rf),
    .fpu_c_bit                  (fpu_c_bit),
    .alu_result_ex              (alu_result_ex),
    .alu_addr_ex                (alu_addr_ex),
    .alu_branch_taken_ex        (alu_branch_taken_ex),
    .alu_branch_target_ex       (alu_branch_target_ex),
    .alu_branch_pc_ex         (alu_branch_pc_ex),
    .alu_pc_rf                (alu_pc_rf),
    .alu_addr_misaligned_ex     (alu_addr_misaligned_ex),
    .alu_overflow_ex            (alu_overflow_ex),
    .alu_overflow_d_out         (alu_overflow_d_out),
    .alu_trap_ex                (alu_trap_ex),
    .alu_trap_d_out             (alu_trap_d_out),
     .alu_rd_ex                  (alu_rd_ex),
     .alu_regwrite_ex            (alu_regwrite_ex),
     .alu_inst_tag_ex            (alu_inst_tag_ex),
     .alu_flushreq_ex            (alu_flushreq_ex)
);

mdu u_mdu (
    .clk                        (clk),
    .rst_n                      (rst_n),
    .pipe_rs1data_rf            (pipe_rs1data_rf),
    .pipe_rs2data_rf            (pipe_rs2data_rf),
    .pipe_rd_rf                 (pipe_rd_rf),
    .pipe_is_mdu_rf             (pipe_is_mdu_rf),
    .pipe_funct_rf              (pipe_funct_rf),
    .pipe_stall_rf              (pipe_stall_rf),
    .mdu_oper_rdy_rf            (pipe_mdu_oper_rdy_rf),
    .alu_pc_rf                  (alu_pc_rf),
    .pipe_flush_ex              (pipe_flush_ex),
    .pipe_br_likely_nullify     (pipe_br_likely_nullify),
    .mdu_start_ex               (),
    .mdu_read_lohi_ex           (),
    .mdu_lo_ex                  (mdu_lo_ex),
    .mdu_hi_ex                  (mdu_hi_ex),
    .mdu_rd_ex                  (mdu_rd_ex),
    .mdu_regwrite_ex            (mdu_regwrite_ex),
    .mdu_stallreq_ex            (mdu_stallreq_ex),
    .mdu_slipreq_rf             (mdu_slipreq_rf),
    .mdu_prod_pending           (mdu_prod_pending)
);

lsu u_lsu (
    .clk                        (clk),
    .rst_n                      (rst_n),
    .alu_addr_ex                (alu_addr_ex),
    .alu_pc_ex                  (alu_branch_pc_ex),
    .alu_result_ex              (alu_result_ex),
    .alu_rd_ex                  (alu_rd_ex),
    .alu_regwrite_ex            (alu_regwrite_ex),
    .alu_inst_tag_ex            (alu_inst_tag_ex),
    .alu_reexec_ex              (pipe_reexec_ex),
    .ctrl_memop_rep_ex          (pipe_memop_rep_ex),
    .pipe_reexec_rf             (pipe_reexec_rf),
    .mdu_wb_result_ex           (mdu_wb_result_ex),
    .mdu_wb_rd_ex               (mdu_wb_rd_ex),
    .mdu_wb_regwrite_ex         (mdu_wb_regwrite_ex),
    .alu_rs2data_ex             (pipe_rs2data_ex),
    .alu_is_load_ex             (pipe_is_load_ex),
    .alu_is_fpu_ld_ex           (pipe_is_fpu_ld_ex),
    .alu_is_store_ex            (pipe_is_store_ex),
     .alu_is_ldl_ex              (pipe_is_ldl_ex),
     .alu_is_ldr_ex              (pipe_is_ldr_ex),
     .alu_is_sdl_ex              (pipe_is_sdl_ex),
     .alu_is_sdr_ex              (pipe_is_sdr_ex),
     .sc_store_ok_ds             (pipe_sc_store_ok_ds),
    .alu_is_lwl_ex              (pipe_is_lwl_ex),
    .alu_is_lwr_ex              (pipe_is_lwr_ex),
    .alu_is_swl_ex              (pipe_is_swl_ex),
    .alu_is_swr_ex              (pipe_is_swr_ex),
    .alu_rt_ex                  (pipe_rt_ex),
    .alu_mem_size_ex            (pipe_mem_size_ex),
    .alu_mem_signed_ex          (pipe_mem_signed_ex),
    .alu_endian_be_ex           (pipe_endian_be_ex),
    .alu_endian_swap_en_ex      (pipe_endian_swap_en_ex),
    .alu_watchlo_ex             (pipe_watchlo_ex),
    .alu_watchhi_ex             (pipe_watchhi_ex),
    .alu_dcache_bypass_ex       (pipe_dcache_bypass_ex),
    .tlb_dirty_df               (tlb_dirty_df),
    .tlb_c_df                   (tlb_c_df),
    .tlb_hit_df                 (tlb_hit_df),
    .tlb_invalid_df             (tlb_invalid_df),
    .tlb_paddr_df               (tlb_paddr_df),
    .cp0_config_k0_rf           (cp0_config_k0_rf),
    .cp0_status_rf              (cp0_status_rf),
    .pipe_stall_df              (pipe_stall_df),
    .pipe_adel_hold_ex          (pipe_adel_hold_ex),
    .pipe_flush_df              (pipe_flush_df),
    .pipe_stall_ds              (pipe_stall_ds),
    .pipe_flush_ds              (pipe_flush_ds),
    .pipe_stall_tc              (pipe_stall_tc),
    .pipe_flush_tc              (pipe_flush_tc),
    .dcache_data_ds             (dcache_data_ds),
    .dcache_hit_tc              (dcache_hit_tc),
    .dcache_refill_done_tc      (dcache_refill_done_tc),
    .dcache_bypass_rdata_ds     (dcache_bypass_rdata_ds),
    .dcache_bypass_rvalid_ds    (dcache_bypass_rvalid_ds),
    .dcache_refill_paddr_ds     (dcache_refill_paddr_ds),
    .dcache_refill_inst_en      (bus_dcache_refill_en),
    .dcache_refill_data         (bus_dcache_refill_data),
    .dcache_bypass_wack_tc      (dcache_bypass_wack_tc),
    .dcache_bypass_exc_tc       (dcache_bypass_exc_tc),
    .dcache_vced_err_tc         (dcache_vced_err_tc),
    .bus_err_d_tc               (bus_err_d_tc),
    .bus_rdata_ds               (bus_rdata_ds),
    .bus_rdata_addr_ds          (bus_rdata_addr_ds),
    .bus_rdata_size_ds          (bus_rdata_size_ds),
    .bus_rvalid_ds              (bus_rvalid_ds),
    .bus_wack_tc                (bus_wack_tc),
    .bus_store_done_tc          (bus_store_done_tc),
    .bus_store_pending          (bus_store_pending),
    .bus_store_addr             (bus_store_addr),
    .bus_store_data             (bus_store_data),
    .bus_store_wstrb            (bus_store_wstrb),
    .bus_lsu_store_stall_ds     (bus_lsu_store_stall_ds),
    .dcache_addr_df             (dcache_addr_df),
    .dcache_wdata_df            (dcache_wdata_df),
    .dcache_wstrb_df            (dcache_wstrb_df),
    .dcache_req_df              (dcache_req_df),
    .dcache_we_df               (dcache_we_df),
    .lsu_axireq_ds              (lsu_axireq_ds),
    .lsu_axiburst_ds            (lsu_axiburst_ds),
    .lsu_axilen_ds              (lsu_axilen_ds),
    .lsu_axiid_ds               (lsu_axiid_ds),
    .lsu_axiaddr_ds             (lsu_axiaddr_ds),
    .lsu_axisize_ds             (lsu_axisize_ds),
    .lsu_axiwdata_ds            (lsu_axiwdata_ds),
    .lsu_axiwstrb_ds            (lsu_axiwstrb_ds),
    .lsu_axiwe_ds               (lsu_axiwe_ds),
    .lsu_store_seq_ds           (lsu_store_seq_ds),
    .lsu_tc_load_pending        (lsu_tc_load_pending),
    .lsu_tc_load_addr           (lsu_tc_load_addr),
    .lsu_tc_load_size           (lsu_tc_load_size),
    .lsu_load_data_tc           (lsu_load_data_tc),
    .lsu_rt_tc                  (lsu_rt_tc),
    .lsu_load_tc                (lsu_load_tc),
    .lsu_fpu_load_tc            (lsu_fpu_load_tc),
    .lsu_fpu_load_dbl_tc        (lsu_fpu_load_dbl_tc),
    .lsu_addr_misaligned_tc     (lsu_addr_misaligned_tc),
    .lsu_addr_xkbad_tc          (lsu_addr_xkbad_tc),
    .lsu_tc_reexec              (lsu_tc_reexec),
    .lsu_mod_raw_tc             (lsu_mod_raw_tc),
    .lsu_watch_raw_tc           (lsu_watch_raw_tc),
    .lsu_vced_raw_tc            (lsu_vced_raw_tc),
    .lsu_dbe_raw_tc             (lsu_dbe_raw_tc),
    .lsu_tlb_raw_tc             (lsu_tlb_raw_tc),
    .lsu_tlb_invalid_raw_tc     (lsu_tlb_invalid_raw_tc),
    .lsu_store_tc               (lsu_store_tc),
    .lsu_store_req_tc           (lsu_store_req_tc),
    .lsu_badvaddr_tc            (lsu_badvaddr_tc),
    .lsu_pc_tc                  (lsu_pc_tc),
    .lsu_pc_ds                  (lsu_pc_ds),
    .lsu_df_pc_q                (lsu_df_pc_q),
    .lsu_dcache_bypass_df       (lsu_dcache_bypass_df),
    .lsu_dcache_addr_ds         (lsu_dcache_addr_ds),
    .lsu_ds_tlb_hit_out         (lsu_ds_tlb_hit_out),
    .lsu_ds_paddr_out           (lsu_ds_paddr_out),
    .lsu_ds_store_allow         (dcache_ds_store_allow),
    .lsu_load_ds                (lsu_load_ds),
    .lsu_load_ds_unalign        (lsu_load_ds_unalign),
    .lsu_load_rt_ds             (lsu_load_rt_ds),
    .lsu_load_data_ds           (lsu_load_data_ds),
    .lsu_load_rt_ds_unalign     (lsu_load_rt_ds_unalign),
    .lsu_load_data_ds_unalign   (lsu_load_data_ds_unalign),
    .lsu_lladdr_tc              (lsu_lladdr_tc),
    .lsu_tc_store_wdata         (lsu_tc_store_wdata),
    .lsu_tc_store_wstrb         (lsu_tc_store_wstrb),
    .lsu_tc_store_valid         (lsu_tc_store_valid),
    .lsu_tlb_bypass_df          (lsu_tlb_bypass_df),
    .lsu_tlb_bypass_tc          (lsu_tlb_bypass_tc),
    .lsu_stallreq_df            (lsu_stallreq_df),
    .lsu_stallreq_tc            (lsu_stallreq_tc),
    .lsu_flushreq_df            (lsu_flushreq_df),
    .lsu_dcache_port_busy       (lsu_dcache_port_busy),
    .lsu_alu_result_tc          (lsu_alu_result_tc),
    .lsu_alu_rd_tc              (lsu_alu_rd_tc),
    .lsu_alu_regwrite_tc        (lsu_alu_regwrite_tc),
    .lsu_mdu_lo_tc              (lsu_mdu_lo_tc),
    .lsu_mdu_hi_tc              (lsu_mdu_hi_tc),
    .lsu_mdu_rd_tc              (lsu_mdu_rd_tc),
    .lsu_mdu_regwrite_tc        (lsu_mdu_regwrite_tc)
);

`RICKIII_FPU_MODULE u_fpu (
    .clk                   (clk),
    .rst_n                 (rst_n),
    .cp0_status_rf         (cp0_status_rf),
    .pipe_stall_rf         (pipe_stall_rf),
    .pipe_flush_rf         (pipe_flush_rf),
    .pipe_br_likely_nullify(pipe_br_likely_nullify),
    .fpu_oper_rdy_rf       (1'b1),
    .dec_fpu_family_rf     (pipe_fpu_family_rf),
    .pipe_opcode_rf        (pipe_opcode_rf[5:0]),
    .pipe_rs_rf            (pipe_rs_rf),
    .pipe_rt_rf            (pipe_rt_rf),
    .pipe_rd_rf            (pipe_rd_rf),
    .pipe_sa_rf            (pipe_shamt_rf),
    .pipe_funct_rf         (pipe_funct_rf),
    .pipe_rs2data_rf       (pipe_rs2data_rf),
    .alu_pc_rf             (alu_pc_rf),
    .in_delay_slot         (in_delay_slot),
    .lsu_load_wen_tc       (lsu_fpu_load_tc),
    .lsu_load_waddr_tc     (lsu_rt_tc),
    .lsu_load_wdata_tc     (lsu_load_data_tc),
    .lsu_load_double_tc    (lsu_fpu_load_dbl_tc),
    .fpu_stallreq_rf       (fpu_stallreq_rf),
    .fpu_exc_req           (fpu_exc_req),
    .fpu_exc_epc           (fpu_exc_epc),
    .fpu_exc_bd            (fpu_exc_bd),
    .fpu_fpe_req           (fpu_fpe_req),
    .fpu_fpe_epc           (fpu_fpe_epc),
    .fpu_fpe_bd            (fpu_fpe_bd),
    .fpu_inflight          (fpu_inflight),
    .fpu_c_bit             (fpu_c_bit),
    .fpu_mov_we_rf         (fpu_mov_we_rf),
    .fpu_mov_data_rf       (fpu_mov_data_rf),
    .fpu_store_sel_rf      (fpu_store_sel_rf),
    .fpu_store_data_rf     (fpu_store_data_rf)
);

dcache u_dcache (
    .clk                        (clk),
    .rst_n                      (rst_n),
    .lsu_dcache_addr_df         (dcache_addr_df),
    .lsu_dcache_wdata_df        (dcache_wdata_df),
    .lsu_dcache_wstrb_df        (dcache_wstrb_df),
    .lsu_dcache_req_df          (dcache_req_df),
    .lsu_dcache_port_busy       (lsu_dcache_port_busy),
    .lsu_dcache_we_df           (dcache_we_df),
    .lsu_dcache_bypass_df       (lsu_dcache_bypass_df),
    .lsu_dcache_addr_ds         (lsu_dcache_addr_ds),
    .lsu_ds_tlb_hit             (lsu_ds_tlb_hit_out),
    .lsu_ds_store_allow         (dcache_ds_store_allow),
    .lsu_ds_paddr               (lsu_ds_paddr_out),
    .dcache_miss_cancel         (pipe_flush_ds),
    .pipe_stall_ds              (pipe_stall_ds),
    .lsu_tc_store_wdata         (lsu_tc_store_wdata),
    .lsu_tc_store_wstrb         (lsu_tc_store_wstrb),
    .lsu_tc_store_valid         (lsu_tc_store_valid),
    .lsu_tlb_bypass_df          (lsu_tlb_bypass_df),
    .tlb_paddr_df               (tlb_paddr_df),
    .tlb_hit_df                 (tlb_hit_df),
    .tlb_dirty_df                (tlb_dirty_df),
    .bus_dcache_refill_en       (bus_dcache_refill_en),
    .bus_dcache_refill_addr     (bus_dcache_refill_addr),
    .bus_dcache_refill_data     (bus_dcache_refill_data),
    .bus_dcache_wb_ack          (bus_dcache_wb_ack),
    .cacheop_req_i              (ctrl_cache_req_df),
    .cacheop_probe              (ctrl_cache_probe_df),
    .cacheop_advance            (ctrl_cache_req_df && !pipe_stall_df && !pipe_flush_df),
    .cacheop_flush              (pipe_flush_df),
    .cacheop_is_d               (ctrl_cache_is_d_df),
    .cacheop_op                 (ctrl_cache_op_df),
    .cacheop_addr               (cacheop_addr_df),
    .cacheop_paddr              (cacheop_paddr_df),
    .cacheop_taglo              (ctrl_cache_taglo_wr),
    .cacheop_taglo_rd           (dcache_cacheop_taglo_rd),
    .cacheop_done               (dcache_cacheop_done),
    .cacheop_wb_busy            (dcache_cacheop_wb_busy),
    .cacheop_refill_block       (cacheop_refill_block),
    .dcache_refill_busy         (dcache_refill_busy),
    .dcache_data_ds             (dcache_data_ds),
    .dcache_hit_tc              (dcache_hit_tc),
    .dcache_refill_done_tc      (dcache_refill_done_tc),
    .dcache_tagerr_tc           (dcache_tagerr_tc),
    .dcache_dirty_tc            (dcache_dirty_tc),
    .dcache_busy_ds             (),
    .dcache_miss_ds             (dcache_miss_ds),
    .dcache_miss_addr_ds        (dcache_miss_addr_ds),
    .dcache_miss_req_ds         (dcache_miss_req_ds),
    .dcache_miss_settle         (dcache_miss_settle),
    .dcache_victim_req_ds       (dcache_victim_req_ds),
    .dcache_victim_addr_ds      (dcache_victim_addr_ds),
    .dcache_victim_data_ds      (dcache_victim_data_ds),
    .dcache_victim_wstrb_ds     (dcache_victim_wstrb_ds),
    .dcache_victim_aw_done      (dcache_victim_aw_done),
    .dcache_victim_is_miss      (dcache_victim_is_miss),
    .dcache_victim_is_cacheop   (dcache_victim_is_cacheop),
    .dcache_bypass_rdata_ds     (dcache_bypass_rdata_ds),
    .dcache_bypass_rvalid_ds    (dcache_bypass_rvalid_ds),
    .dcache_refill_paddr_ds     (dcache_refill_paddr_ds),
    .dcache_bypass_wack_tc      (dcache_bypass_wack_tc),
    .dcache_bypass_exc_tc       (),
    .dcache_vced_err_tc         (dcache_vced_err_tc)
);

cp0 u_cp0 (
    .clk                        (clk),
    .rst_n                      (rst_n),
    .int_hw                     (int_hw),
    .endian                     (endian),
    .pipe_eret_tc               (pipe_eret_tc),
    .pipe_eret_ex               (pipe_eret_ex),
     .pipe_tlbr_tc               (pipe_tlbr_tc),
     .pipe_tlbp_tc               (pipe_tlbp_tc),
     .pipe_ll_tc                 (pipe_ll_tc),
     .pipe_lladdr_tc             (lsu_lladdr_tc),
     .pipe_sc_tc                 (pipe_sc_tc),
     .pipe_cp0_wr_tc             (pipe_cp0_wr_tc),
    .pipe_cp0_addr_rf           (pipe_cp0_addr_rf),
    .pipe_cp0_waddr_tc          (pipe_cp0_waddr_tc),
    .pipe_cp0_wdata_tc          (pipe_cp0_wdata_tc),
    .pipe_cp0_fwd_wr_tc         (pipe_cp0_fwd_wr_tc),
    .pipe_cp0_fwd_wr_ds         (pipe_cp0_fwd_wr_ds),
    .pipe_cp0_fwd_wr_df         (pipe_cp0_fwd_wr_df),
    .pipe_cp0_fwd_wr_ex         (pipe_cp0_fwd_wr_ex),
    .pipe_cp0_fwd_addr_tc       (pipe_cp0_fwd_addr_tc),
    .pipe_cp0_fwd_addr_ds       (pipe_cp0_fwd_addr_ds),
    .pipe_cp0_fwd_addr_df       (pipe_cp0_fwd_addr_df),
    .pipe_cp0_fwd_addr_ex       (pipe_cp0_fwd_addr_ex),
    .pipe_cp0_fwd_data_tc       (pipe_cp0_fwd_data_tc),
    .pipe_cp0_fwd_data_ds       (pipe_cp0_fwd_data_ds),
    .pipe_cp0_fwd_data_df       (pipe_cp0_fwd_data_df),
    .pipe_cp0_fwd_data_ex       (pipe_cp0_fwd_data_ex),
    .pipe_exc_rf                (pipe_exc_rf),
    .pipe_exc_code_rf           (pipe_exc_code_rf),
    .pipe_badvaddr_rf           (pipe_badvaddr_rf),
    .pipe_badvaddr_we_rf        (pipe_badvaddr_we_rf),
    .pipe_epc_rf                (pipe_epc_rf),
    .pipe_bd_rf                 (pipe_bd_rf),
    .pipe_cop_num_rf            (pipe_cop_num_rf),
    .pipe_instr_rf              (pipe_instr_rf),
    .pipe_cp0_rd_rf             (pipe_cp0_rd_rf),    .tlb_read_entryhi           (tlb_read_entryhi),
    .tlb_read_pagemask          (tlb_read_pagemask),
    .tlb_read_entrylo0          (tlb_read_entrylo0),
    .tlb_read_entrylo1          (tlb_read_entrylo1),
    .tlb_probe_hit              (tlb_probe_hit),
    .tlb_probe_index            (tlb_probe_index),
    .cp0_pagemask_out           (cp0_pagemask_out),
    .cp0_epc_rf                 (cp0_epc_rf),
    .cp0_error_epc_rf           (cp0_error_epc_rf),
    .cp0_status_rf              (cp0_status_rf),
    .cp0_cause_rf               (cp0_cause_rf),
    .cp0_badvaddr_rf            (cp0_badvaddr_rf),
    .cp0_config_rf              (cp0_config_rf),
    .cp0_config_k0_rf           (cp0_config_k0_rf),
    .cp0_config_be_rf           (cp0_config_be_rf),
    .cp0_prid_rf                (cp0_prid_rf),
    .cp0_entryhi_rf             (cp0_entryhi_rf),
    .cp0_entrylo0_rf            (cp0_entrylo0_rf),
    .cp0_entrylo1_rf            (cp0_entrylo1_rf),
    .cp0_index_rf               (cp0_index_rf),
    .cp0_random_rf              (cp0_random_rf),
    .cp0_entryhi_wr             (cp0_entryhi_wr),
    .cp0_entrylo0_wr            (cp0_entrylo0_wr),
    .cp0_entrylo1_wr            (cp0_entrylo1_wr),
    .cp0_watchlo_rf             (cp0_watchlo_rf),
    .cp0_watchhi_rf             (cp0_watchhi_rf),
    .cp0_rdata_rf               (cp0_rdata_rf),
    .cp0_ll_bit                 (cp0_ll_bit),
    .cp0_taglo_rf               (cp0_taglo_rf),
    .cp0_cacheop_ldtag          (ctrl_cache_idx_ldtag),
    .ctrl_cache_is_d_df         (ctrl_cache_is_d_df),
    .icache_cacheop_taglo_rd    (icache_cacheop_taglo_rd),
    .dcache_cacheop_taglo_rd    (dcache_cacheop_taglo_rd),
    .cp0_int_pending            (cp0_int_pending)
);

rf u_rf (
    .clk                        (clk),
    .rst_n                      (rst_n),
    .regfile_rs1addr_rf         (pipe_rs1addr_rf),
    .regfile_rs2addr_rf         (pipe_rs2addr_rf),
    .regfile_wdata_wb           (pipe_wb_data_tc),
    .regfile_waddr_wb           (pipe_wb_waddr_tc),
    .regfile_we_wb              (pipe_wb_we_tc),
    .regfile_rs1data_rf         (regfile_rs1data_rf),
    .regfile_rs2data_rf         (regfile_rs2data_rf)
);

bus u_bus (
    .clk                        (clk),
    .rst_n                      (rst_n),
    .pipe_flush_if              (pipe_flush_if),
    .pipe_flush_ds              (pipe_flush_ds),
    .pipe_stall_ds              (pipe_stall_ds),
    .icache_bypass_mode_is     (icache_bypass_mode_is),
    .icache_miss_req_is         (icache_miss_req_is),
    .icache_miss_addr_is        (icache_miss_addr_is),
    .icache_ar_vidx             (icache_ar_vidx),
    .icache_fill_req            (icache_fill_req),
    .dcache_miss_ds             (dcache_miss_ds),
    .dcache_miss_addr_ds        (dcache_miss_addr_ds),
    .dcache_miss_req_ds         (dcache_miss_req_ds),
    .dcache_miss_settle         (dcache_miss_settle),
    .dcache_victim_req_ds       (dcache_victim_req_ds),
    .dcache_victim_addr_ds      (dcache_victim_addr_ds),
    .dcache_victim_data_ds      (dcache_victim_data_ds),
    .dcache_victim_wstrb_ds     (dcache_victim_wstrb_ds),
    .dcache_victim_aw_done      (dcache_victim_aw_done),
    .dcache_victim_is_miss      (dcache_victim_is_miss),
    .dcache_victim_is_cacheop   (dcache_victim_is_cacheop),
    .lsu_axireq_ds              (lsu_axireq_ds),
    .lsu_axiburst_ds            (lsu_axiburst_ds),
    .lsu_axilen_ds              (lsu_axilen_ds),

    .lsu_axiaddr_ds             (lsu_axiaddr_ds),
    .lsu_axisize_ds             (lsu_axisize_ds),
    .lsu_axiwdata_ds            (lsu_axiwdata_ds),
    .lsu_axiwstrb_ds            (lsu_axiwstrb_ds),
    .lsu_axiwe_ds               (lsu_axiwe_ds),
    .lsu_store_seq_ds           (lsu_store_seq_ds),
    .lsu_tc_load_pending        (lsu_tc_load_pending),
    .lsu_tc_load_addr           (lsu_tc_load_addr),
    .lsu_tc_load_size           (lsu_tc_load_size),
    .lsu_store_tc               (lsu_store_tc),
    .pipe_endian_be_rf          (pipe_endian_be_rf),
    .m_axi_awid                 (m_axi_awid),
    .m_axi_awaddr               (m_axi_awaddr),
    .m_axi_awlen                (m_axi_awlen),
    .m_axi_awsize               (m_axi_awsize),
    .m_axi_awburst              (m_axi_awburst),
    .m_axi_awlock               (m_axi_awlock),
    .m_axi_awcache              (m_axi_awcache),
    .m_axi_awprot               (m_axi_awprot),
    .m_axi_awqos                (m_axi_awqos),
    .m_axi_awuser               (m_axi_awuser),
    .m_axi_awvalid              (m_axi_awvalid),
    .m_axi_awready              (m_axi_awready),
    .m_axi_wdata                (m_axi_wdata),
    .m_axi_wstrb                (m_axi_wstrb),
    .m_axi_wlast                (m_axi_wlast),
    .m_axi_wuser                (m_axi_wuser),
    .m_axi_wvalid               (m_axi_wvalid),
    .m_axi_wready               (m_axi_wready),
    .m_axi_bid                  (m_axi_bid),
    .m_axi_bresp                (m_axi_bresp),
    .m_axi_bvalid               (m_axi_bvalid),
    .m_axi_bready               (m_axi_bready),
    .m_axi_arid                 (m_axi_arid),
    .m_axi_araddr               (m_axi_araddr),
    .m_axi_arlen                (m_axi_arlen),
    .m_axi_arsize               (m_axi_arsize),
    .m_axi_arburst              (m_axi_arburst),
    .m_axi_arlock               (m_axi_arlock),
    .m_axi_arcache              (m_axi_arcache),
    .m_axi_arprot               (m_axi_arprot),
    .m_axi_arqos                (m_axi_arqos),
    .m_axi_aruser               (m_axi_aruser),
    .m_axi_arvalid              (m_axi_arvalid),
    .m_axi_arready              (m_axi_arready),
    .m_axi_rid                  (m_axi_rid),
    .m_axi_rdata                (m_axi_rdata),
    .m_axi_rresp                (m_axi_rresp),
    .m_axi_rlast                (m_axi_rlast),
    .m_axi_rvalid               (m_axi_rvalid),
    .m_axi_rready               (m_axi_rready),
    .bus_icache_refill_en       (bus_icache_refill_en),
    .bus_icache_refill_addr     (bus_icache_refill_addr),
    .bus_icache_refill_data     (bus_icache_refill_data),
    .bus_icache_refill_full     (bus_icache_refill_full),
    .bus_icache_refill_vidx     (bus_icache_refill_vidx),
    .bus_dcache_refill_en       (bus_dcache_refill_en),
    .bus_dcache_refill_addr     (bus_dcache_refill_addr),
    .bus_dcache_refill_data     (bus_dcache_refill_data),
    .bus_dcache_wb_ack          (bus_dcache_wb_ack),
    .bus_rdata_ds               (bus_rdata_ds),
    .bus_rdata_addr_ds          (bus_rdata_addr_ds),
    .bus_rdata_size_ds          (bus_rdata_size_ds),
    .bus_rvalid_ds              (bus_rvalid_ds),
    .bus_err_i_is               (bus_err_i_is),
    .bus_err_d_tc               (bus_err_d_tc),
    .bus_wack_tc                (bus_wack_tc),
    .bus_store_done_tc          (bus_store_done_tc),
    .bus_store_pending          (bus_store_pending),
    .bus_store_in_flight        (bus_store_in_flight),
    .bus_store_addr             (bus_store_addr),
    .bus_store_data             (bus_store_data),
    .bus_store_wstrb            (bus_store_wstrb),
    .bus_lsu_store_stall_ds     (bus_lsu_store_stall_ds)
);

endmodule
