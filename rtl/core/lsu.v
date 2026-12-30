// ============================================================================
// RICK-III 4k Processor Release
// RELEASE   : 0.1 (Pre-release)
// SOURCE    : rtl/core/lsu.v
// ============================================================================
`timescale 1ns / 1ps

module lsu (
    input  wire                     clk,
    input  wire                     rst_n,

    input  wire [63:0]              alu_addr_ex,
    input  wire [63:0]              alu_pc_ex,

    input  wire [63:0]              alu_result_ex,
    input  wire [4:0]               alu_rd_ex,
    input  wire                     alu_regwrite_ex,
    input  wire                     alu_reexec_ex,
    input  wire [7:0]               alu_inst_tag_ex,
    input  wire                     ctrl_memop_rep_ex,
    input  wire                     pipe_reexec_rf,

    input  wire [63:0]              mdu_wb_result_ex,
    input  wire [4:0]               mdu_wb_rd_ex,
    input  wire                     mdu_wb_regwrite_ex,

    input  wire [63:0]              alu_rs2data_ex,
    input  wire                     alu_is_load_ex,
    input  wire                     alu_is_fpu_ld_ex,
    input  wire                     alu_is_store_ex,
    input  wire [4:0]               alu_rt_ex,
    input  wire [1:0]               alu_mem_size_ex,
    input  wire                     alu_mem_signed_ex,
    input  wire                     alu_endian_be_ex,
    input  wire                     alu_endian_swap_en_ex,
    input  wire [63:0]              alu_watchlo_ex,
    input  wire [31:0]              alu_watchhi_ex,
    input  wire                     alu_dcache_bypass_ex,

    input  wire                     alu_is_ldl_ex,
    input  wire                     alu_is_ldr_ex,
    input  wire                     alu_is_sdl_ex,
    input  wire                     alu_is_sdr_ex,

    input  wire                     alu_is_lwl_ex,
    input  wire                     alu_is_lwr_ex,
    input  wire                     alu_is_swl_ex,
    input  wire                     alu_is_swr_ex,

    input  wire                     sc_store_ok_ds,

    input  wire                     tlb_dirty_df,
    input  wire                     tlb_hit_df,
    input  wire                     tlb_invalid_df,
    input  wire [63:0]              tlb_paddr_df,
    input  wire [2:0]               tlb_c_df,

    input  wire [2:0]               cp0_config_k0_rf,

    input  wire [31:0]              cp0_status_rf,

    input  wire                     pipe_stall_df,
    input  wire                     pipe_adel_hold_ex,
    input  wire                     pipe_flush_df,
    input  wire                     pipe_stall_ds,
    input  wire                     pipe_flush_ds,
    input  wire                     pipe_stall_tc,
    input  wire                     pipe_flush_tc,

    input  wire [63:0]              dcache_data_ds,
    input  wire                     dcache_hit_tc,
    input  wire                     dcache_refill_done_tc,
    input  wire [63:0]              dcache_bypass_rdata_ds,
    input  wire                     dcache_bypass_rvalid_ds,
    input  wire [63:0]              dcache_refill_paddr_ds,
    input  wire                     dcache_refill_inst_en,
    input  wire [255:0]             dcache_refill_data,
    input  wire                     dcache_bypass_wack_tc,
    input  wire                     dcache_bypass_exc_tc,
    input  wire                     dcache_vced_err_tc,
    input  wire                     bus_err_d_tc,
    input  wire [63:0]              bus_rdata_ds,
    input  wire [63:0]              bus_rdata_addr_ds,
    input  wire [2:0]               bus_rdata_size_ds,
    input  wire                     bus_rvalid_ds,
    input  wire                     bus_wack_tc,
    input  wire                     bus_store_done_tc,
    input  wire                     bus_store_pending,
    input  wire [63:0]              bus_store_addr,
    input  wire [63:0]              bus_store_data,
    input  wire [7:0]               bus_store_wstrb,
    input  wire                     bus_lsu_store_stall_ds,

	output wire [63:0]              lsu_alu_result_tc,
	output wire [4:0]               lsu_alu_rd_tc,
	output wire                     lsu_alu_regwrite_tc,

	output wire [63:0]              lsu_mdu_lo_tc,
	output wire [63:0]              lsu_mdu_hi_tc,
	output wire [4:0]               lsu_mdu_rd_tc,
	output wire                     lsu_mdu_regwrite_tc,

    output wire [63:0]              dcache_addr_df,
    output wire [63:0]              dcache_wdata_df,
    output wire [7:0]               dcache_wstrb_df,
    output wire                     dcache_req_df,
    output wire                     dcache_we_df,

    output wire                     lsu_axireq_ds,
    output wire [1:0]               lsu_axiburst_ds,
    output wire [7:0]               lsu_axilen_ds,
    output wire [3:0]               lsu_axiid_ds,
    output wire [63:0]              lsu_axiaddr_ds,
    output wire [2:0]               lsu_axisize_ds,
    output wire [63:0]              lsu_axiwdata_ds,
    output wire [7:0]               lsu_axiwstrb_ds,
    output wire                     lsu_axiwe_ds,
    output wire                     lsu_store_seq_ds,
output wire                     lsu_tc_load_pending,
    output wire [63:0]              lsu_tc_load_addr,
    output wire [2:0]               lsu_tc_load_size,

    output wire [63:0]              lsu_load_data_tc,
    output wire [4:0]               lsu_rt_tc,
    output wire                     lsu_load_tc,

    output wire                     lsu_fpu_load_tc,
    output wire                     lsu_fpu_load_dbl_tc,

    output wire                     lsu_addr_misaligned_tc,
    output wire                     lsu_addr_xkbad_tc,
    output wire                     lsu_tc_reexec,
    output wire                     lsu_mod_raw_tc,
    output wire                     lsu_watch_raw_tc,
    output wire                     lsu_vced_raw_tc,
    output wire                     lsu_dbe_raw_tc,
    output wire                     lsu_tlb_raw_tc,
    output wire                     lsu_tlb_invalid_raw_tc,
    output wire                     lsu_store_tc,
    output wire                     lsu_store_req_tc,
    output wire [63:0]              lsu_badvaddr_tc,
    output wire [63:0]              lsu_pc_tc,
    output wire [63:0]              lsu_pc_ds,
    output reg  [63:0]              lsu_df_pc_q,

    output wire                     lsu_dcache_bypass_df,
    output wire [63:0]              lsu_dcache_addr_ds,
 output wire                     lsu_ds_tlb_hit_out,
 output wire [63:0]              lsu_ds_paddr_out,
 output wire                     lsu_ds_store_allow,

    output wire                     lsu_load_ds,
    output wire [4:0]               lsu_load_rt_ds,
    output wire [63:0]              lsu_load_data_ds,
    output wire                     lsu_load_ds_unalign,
    output wire [4:0]               lsu_load_rt_ds_unalign,
    output wire [63:0]              lsu_load_data_ds_unalign,
output wire [63:0]              lsu_lladdr_tc,
 output wire [63:0]              lsu_tc_store_wdata,
output wire [7:0]               lsu_tc_store_wstrb,
output wire                     lsu_tc_store_valid,
    output wire                     lsu_tlb_bypass_df,
    output wire                     lsu_tlb_bypass_tc,

    output wire                     lsu_stallreq_df,
    output wire                     lsu_stallreq_tc,
    output wire                     lsu_flushreq_df,

    output wire                     lsu_dcache_port_busy
);

reg [63:0] lsu_df_vaddr_q;
reg [63:0] lsu_df_rdata_q;
reg        lsu_df_is_load_q;
reg        lsu_df_is_fpu_ld_q;
reg        lsu_df_is_store_q;

reg        lsu_df_addr_misaligned_q;
reg [4:0]  lsu_df_rt_q;
reg [1:0]  lsu_df_size_q;
reg        lsu_df_signed_q;
reg        lsu_df_endian_be_q;
reg        lsu_df_swap_en_q;
reg [63:0] lsu_df_watchlo_q;
reg [31:0] lsu_df_watchhi_q;
reg        lsu_df_tlb_dirty_q;
reg        lsu_df_dcache_bypass_q;
reg        lsu_df_tlb_bypass_q;

reg        lsu_df_is_ldl_q;
reg        lsu_df_is_ldr_q;
reg        lsu_df_is_sdl_q;
reg        lsu_df_is_sdr_q;

reg        lsu_df_is_lwl_q;
reg        lsu_df_is_lwr_q;
reg        lsu_df_is_swl_q;
reg        lsu_df_is_swr_q;

reg [63:0] lsu_df_tlb_paddr_q;

reg [63:0] lsu_ds_paddr_q;
reg [63:0] lsu_ds_wdata_q;
reg [7:0]  lsu_ds_wstrb_q;
reg        lsu_ds_we_q;
reg        lsu_ds_is_load_q;
reg        lsu_dcache_port_busy_q;
reg        lsu_ds_is_fpu_ld_q;
reg [4:0]  lsu_ds_rt_q;
        reg        lsu_ds_tlb_bypass_q;
        reg        lsu_ds_tlb_hit_q;
        reg        lsu_ds_tlb_invalid_q;
reg [63:0] lsu_ds_tlb_paddr_q;

reg [63:0] lsu_ds_vaddr_q;
reg [63:0] lsu_ds_pc_q;
reg [1:0]  lsu_ds_size_q;
reg        lsu_ds_signed_q;
reg        lsu_ds_endian_be_q;
reg        lsu_ds_swap_en_q;
reg [63:0] lsu_ds_watchlo_q;
reg [31:0] lsu_ds_watchhi_q;
reg        lsu_ds_tlb_dirty_q;
reg        lsu_ds_dcache_bypass_q;
reg        lsu_ds_addr_misaligned_q;
reg        lsu_ds_mod_raw_q;

reg        lsu_ds_xkphys_lowbad_q;
reg        lsu_ds_vaddr_hi22_nz_q;
reg        lsu_ds_vaddr_hi32_ff_q;

reg        lsu_ds_super_sx_q;
reg        lsu_ds_super_norm_q;

reg        lsu_ds_is_ldl_q;
reg        lsu_ds_is_ldr_q;
reg        lsu_ds_is_sdl_q;
reg        lsu_ds_is_sdr_q;
reg        lsu_ds_is_lwl_q;
reg        lsu_ds_is_lwr_q;
reg        lsu_ds_is_swl_q;
reg        lsu_ds_is_swr_q;

reg [63:0] lsu_ds_rtdata_q;

reg [63:0] lsu_tc_rdata_q;
reg [63:0] lsu_tc_vaddr_q;
reg [63:0] lsu_tc_pc_q;
reg [63:0] lsu_tc_paddr_q;
reg [4:0]  lsu_tc_rt_q;
reg        lsu_tc_is_load_q;
reg        lsu_tc_is_fpu_ld_q;
reg        lsu_tc_is_store_q;

reg        lsu_tc_is_store_req_q;
reg [1:0]  lsu_tc_size_q;

reg        lsu_load_data_captured_q;
reg [63:0] lsu_load_data_captured_vaddr_q;
reg [63:0] lsu_tc_rdata_raw_captured_q;

reg        lsu_tc_hit_data_vld_q;
reg [63:0] lsu_tc_hit_line_q;
reg [63:0] lsu_tc_hit_data_q;
reg        lsu_tc_signed_q;
reg        lsu_tc_endian_be_q;
reg        lsu_tc_swap_en_q;
reg [63:0] lsu_tc_watchlo_q;
reg [31:0] lsu_tc_watchhi_q;
        reg        lsu_tc_tlb_dirty_q;
        reg        lsu_tc_tlb_hit_q;
        reg        lsu_tc_tlb_invalid_q;
reg        lsu_tc_tlb_bypass_q;
reg        lsu_tc_dcache_bypass_q;
reg        lsu_tc_dcache_hit_q;
reg        lsu_ds_dcache_hit_q;
reg        lsu_tc_dcache_refill_done_q;
reg        lsu_tc_dcache_bypass_rvalid_q;
reg        lsu_tc_dcache_bypass_wack_q;
reg        lsu_tc_dcache_vced_err_q;
reg        lsu_tc_bus_err_q;
reg        lsu_tc_addr_misaligned_q;
reg        lsu_tc_xkbad_q;
reg        lsu_tc_mod_raw_q;
reg        lsu_tc_watch_raw_q;

reg        lsu_tc_is_ldl_q;
reg        lsu_tc_is_ldr_q;
reg        lsu_tc_is_sdl_q;
reg        lsu_tc_is_sdr_q;
reg        lsu_tc_is_lwl_q;
reg        lsu_tc_is_lwr_q;
reg        lsu_tc_is_swl_q;
reg        lsu_tc_is_swr_q;

reg [63:0] lsu_tc_rtdata_q;

reg [7:0]  lsu_tc_wstrb_q;

wire [63:0] lsu_df_vaddr = alu_addr_ex;
wire [63:0] lsu_df_rdata = alu_rs2data_ex;

wire lsu_df_word_aligned   = (lsu_df_vaddr[1:0] == 2'd0);
wire lsu_df_double_aligned = (lsu_df_vaddr[2:0] == 3'd0);
wire lsu_df_half_aligned   = (lsu_df_vaddr[0]    == 1'd0);
wire lsu_df_is_unaligned_mem = alu_is_ldl_ex || alu_is_ldr_ex ||
                                alu_is_sdl_ex || alu_is_sdr_ex ||
                                alu_is_lwl_ex || alu_is_lwr_ex ||
                                alu_is_swl_ex || alu_is_swr_ex;

wire lsu_df_addr_misaligned =
    (alu_is_load_ex || alu_is_store_ex) &&
    !lsu_df_is_unaligned_mem &&
    ((alu_mem_size_ex == 2'd2 && !lsu_df_word_aligned) ||
     (alu_mem_size_ex == 2'd3 && !lsu_df_double_aligned) ||
     (alu_mem_size_ex == 2'd1 && !lsu_df_half_aligned));

wire lsu_df_mod_raw = lsu_df_is_store_q && !tlb_dirty_df;

wire [35:0] lsu_watch_paddr = {alu_watchhi_ex[3:0], alu_watchlo_ex[31:3], 3'd0};
wire        lsu_watch_r     = alu_watchlo_ex[2];
wire        lsu_watch_w     = alu_watchlo_ex[1];

wire [63:0] lsu_watch_addr = {alu_watchhi_ex[27:0], alu_watchlo_ex[35:0]};
wire lsu_df_watch_raw = (lsu_df_vaddr_q == lsu_watch_addr);

wire lsu_df_addr_misaligned_d, lsu_df_mod_raw_d, lsu_df_watch_raw_d;
assign lsu_df_addr_misaligned_d = lsu_df_addr_misaligned && !ctrl_memop_rep_ex;
assign lsu_df_mod_raw_d         = lsu_df_mod_raw;
assign lsu_df_watch_raw_d       = lsu_df_watch_raw;

wire [63:0] lsu_df_vaddr_d           = lsu_df_vaddr;
wire [63:0] lsu_df_pc_d              = alu_pc_ex;
wire [63:0] lsu_df_rdata_d           = lsu_df_rdata;

wire        lsu_df_is_load_d         = alu_is_load_ex && !ctrl_memop_rep_ex;
wire        lsu_df_is_fpu_ld_d      = alu_is_fpu_ld_ex && !ctrl_memop_rep_ex;
wire        lsu_df_is_store_d        = alu_is_store_ex && !ctrl_memop_rep_ex;
wire [4:0]  lsu_df_rt_d             = alu_rt_ex;
wire [1:0]  lsu_df_size_d            = alu_mem_size_ex;
wire        lsu_df_signed_d          = alu_mem_signed_ex;
wire        lsu_df_endian_be_d       = alu_endian_be_ex;
wire        lsu_df_swap_en_d         = alu_endian_swap_en_ex;
wire [63:0] lsu_df_watchlo_d         = alu_watchlo_ex;
wire [31:0] lsu_df_watchhi_d         = alu_watchhi_ex;
wire        lsu_df_tlb_dirty_d       = tlb_dirty_df;

wire [2:0]  dside_seg           = alu_addr_ex[31:29];

wire        dside_kernel_mode  = cp0_status_rf[1] || cp0_status_rf[2] ||
                                 (cp0_status_rf[4:3] == 2'b00);
wire        dside_up32_ok       = (alu_addr_ex[63:32] == 32'hFFFF_FFFF) ||
                                  (alu_addr_ex[63:32] == 32'h0000_0000 && dside_kernel_mode);
wire        dside_is_kseg0      = (dside_seg == 3'd4) && dside_up32_ok;
wire        dside_is_kseg1      = (dside_seg == 3'd5) && dside_up32_ok;

wire        dside_is_xkphys       = (alu_addr_ex[63:62] == 2'b10);
wire        dside_tlb_bypass_ex   = dside_is_kseg0 || dside_is_kseg1 || dside_is_xkphys;

wire [2:0]  dside_xkphys_cca           = alu_addr_ex[61:59];
wire        dside_xkphys_dcache_bypass = dside_is_xkphys && (dside_xkphys_cca != 3'd3);

wire        dside_dcache_bypass_ex = dside_is_kseg1 ||
                                    (dside_is_kseg0 && (cp0_config_k0_rf == 3'd2)) ||
                                    dside_xkphys_dcache_bypass ||
                                    (!dside_tlb_bypass_ex && (tlb_c_df == 3'd2));
wire        dside_mem_op = alu_is_load_ex || alu_is_store_ex;
wire        dside_tlb_bypass    = dside_mem_op ? dside_tlb_bypass_ex : 1'b1;
wire        dside_dcache_bypass = dside_mem_op ? dside_dcache_bypass_ex : 1'b1;

wire        lsu_df_dcache_bypass_d   = dside_dcache_bypass;

wire        lsu_df_dcache_bypass_eff = lsu_df_dcache_bypass_q ||
                                      (!lsu_df_tlb_bypass_q && (tlb_c_df == 3'd2));
wire        lsu_df_tlb_bypass_d      = dside_tlb_bypass;
wire [63:0] lsu_df_tlb_paddr_d       = tlb_paddr_df;

wire        lsu_df_is_ldl_d          = alu_is_ldl_ex;
wire        lsu_df_is_ldr_d          = alu_is_ldr_ex;
wire        lsu_df_is_sdl_d          = alu_is_sdl_ex;
wire        lsu_df_is_sdr_d          = alu_is_sdr_ex;
wire        lsu_df_is_lwl_d          = alu_is_lwl_ex;
wire        lsu_df_is_lwr_d          = alu_is_lwr_ex;
wire        lsu_df_is_swl_d          = alu_is_swl_ex;
wire        lsu_df_is_swr_d          = alu_is_swr_ex;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        lsu_df_vaddr_q <= 64'd0;
        lsu_df_pc_q <= 64'd0;
        lsu_df_rdata_q <= 64'd0;
        lsu_df_is_load_q <= 1'b0;
        lsu_df_is_fpu_ld_q <= 1'b0;
        lsu_df_is_store_q <= 1'b0;
        lsu_df_addr_misaligned_q <= 1'b0;
        lsu_df_rt_q <= 5'd0;
        lsu_df_size_q <= 2'd0;
        lsu_df_signed_q <= 1'b0;
        lsu_df_endian_be_q <= 1'b0;
        lsu_df_swap_en_q <= 1'b0;
        lsu_df_watchlo_q <= 64'd0;
        lsu_df_watchhi_q <= 32'd0;
        lsu_df_tlb_dirty_q <= 1'b0;
        lsu_df_dcache_bypass_q <= 1'b0;
        lsu_df_tlb_bypass_q <= 1'b0;
        lsu_df_tlb_paddr_q <= 64'd0;
        lsu_df_is_ldl_q          <= 1'b0;
        lsu_df_is_ldr_q          <= 1'b0;
        lsu_df_is_sdl_q          <= 1'b0;
        lsu_df_is_sdr_q          <= 1'b0;
        lsu_df_is_lwl_q          <= 1'b0;
        lsu_df_is_lwr_q          <= 1'b0;
        lsu_df_is_swl_q          <= 1'b0;
        lsu_df_is_swr_q <= 1'b0;
    end else if (pipe_flush_df) begin

        lsu_df_is_load_q       <= 1'b0;
        lsu_df_is_fpu_ld_q     <= 1'b0;
        lsu_df_is_store_q      <= 1'b0;
        lsu_df_addr_misaligned_q <= 1'b0;
        lsu_df_tlb_bypass_q    <= 1'b1;
        lsu_df_dcache_bypass_q <= 1'b1;
    end else if (!pipe_flush_df && !pipe_stall_df) begin
        lsu_df_vaddr_q <= lsu_df_vaddr_d;
        lsu_df_pc_q <= lsu_df_pc_d;
        lsu_df_rdata_q <= lsu_df_rdata_d;
        lsu_df_is_load_q <= lsu_df_is_load_d;
        lsu_df_is_fpu_ld_q <= lsu_df_is_fpu_ld_d;
        lsu_df_is_store_q <= lsu_df_is_store_d;
        lsu_df_addr_misaligned_q <= lsu_df_addr_misaligned_d;
        lsu_df_rt_q <= lsu_df_rt_d;
        lsu_df_size_q <= lsu_df_size_d;
        lsu_df_signed_q <= lsu_df_signed_d;
        lsu_df_endian_be_q <= lsu_df_endian_be_d;
        lsu_df_swap_en_q <= lsu_df_swap_en_d;
        lsu_df_watchlo_q <= lsu_df_watchlo_d;
        lsu_df_watchhi_q <= lsu_df_watchhi_d;
        lsu_df_tlb_dirty_q <= lsu_df_tlb_dirty_d;
        lsu_df_dcache_bypass_q <= lsu_df_dcache_bypass_d;
        lsu_df_tlb_bypass_q <= lsu_df_tlb_bypass_d;
        lsu_df_tlb_paddr_q <= lsu_df_tlb_paddr_d;
        lsu_df_is_ldl_q          <= lsu_df_is_ldl_d;
        lsu_df_is_ldr_q          <= lsu_df_is_ldr_d;
        lsu_df_is_sdl_q          <= lsu_df_is_sdl_d;
        lsu_df_is_sdr_q          <= lsu_df_is_sdr_d;
        lsu_df_is_lwl_q          <= lsu_df_is_lwl_d;
        lsu_df_is_lwr_q          <= lsu_df_is_lwr_d;
        lsu_df_is_swl_q          <= lsu_df_is_swl_d;
        lsu_df_is_swr_q          <= lsu_df_is_swr_d;
    end
end

wire ds_is_unaligned_dw = lsu_df_is_ldl_q  || lsu_df_is_ldr_q ||
                           lsu_df_is_sdl_q || lsu_df_is_sdr_q;

wire ds_is_unaligned_w  = lsu_df_is_lwl_q  || lsu_df_is_lwr_q ||
                           lsu_df_is_swl_q || lsu_df_is_swr_q;

wire [63:0] lsu_ds_vaddr_raw    = lsu_df_vaddr_q;
wire [63:0] lsu_ds_vaddr_aligned = ds_is_unaligned_dw ? (lsu_df_vaddr_q & ~64'd7) :
                                    ds_is_unaligned_w  ? (lsu_df_vaddr_q & ~64'd3) :
                                                         lsu_df_vaddr_q;
wire [63:0] lsu_ds_vaddr = (ds_is_unaligned_dw || ds_is_unaligned_w) ? lsu_ds_vaddr_aligned : lsu_ds_vaddr_raw;

wire lsu_ds_is_xkphys = (lsu_df_vaddr_q[63:62] == 2'b10);
wire [63:0] lsu_ds_paddr_bypass_raw = lsu_ds_is_xkphys ?
    (lsu_df_vaddr_q & 64'h0000_000F_FFFF_FFFF) :
    (lsu_df_vaddr_q & 64'h1fff_ffff);
wire [63:0] lsu_ds_paddr_bypass_aligned = ds_is_unaligned_dw ? (lsu_ds_paddr_bypass_raw & ~64'd7) :
                                          ds_is_unaligned_w  ? (lsu_ds_paddr_bypass_raw & ~64'd3) :
                                                               lsu_ds_paddr_bypass_raw;
wire [63:0] lsu_ds_paddr_bypass = (ds_is_unaligned_dw || ds_is_unaligned_w) ?
    lsu_ds_paddr_bypass_aligned : lsu_ds_paddr_bypass_raw;

wire [63:0] lsu_ds_tlb_paddr_aligned = ds_is_unaligned_dw ? (tlb_paddr_df & ~64'd7) :
                                       ds_is_unaligned_w  ? (tlb_paddr_df & ~64'd3) :
                                                            tlb_paddr_df;

wire [63:0] lsu_ds_paddr = lsu_df_tlb_bypass_q ?
    lsu_ds_paddr_bypass : lsu_ds_tlb_paddr_aligned;
wire lsu_df_translation_valid = lsu_df_tlb_bypass_q || tlb_hit_df;
wire lsu_ds_translation_valid = lsu_ds_tlb_bypass_q || lsu_ds_tlb_hit_q;

wire [35:0] lsu_ds_watch_paddr_q = {lsu_ds_watchhi_q[3:0], lsu_ds_watchlo_q[31:3], 3'd0};
wire        lsu_watch_type_hit_q = (lsu_ds_is_load_q  && lsu_ds_watchlo_q[2]) ||
                                   (lsu_ds_we_q       && lsu_ds_watchlo_q[1]);
wire        lsu_ds_watch_match   = (lsu_ds_paddr_q[35:0] == lsu_ds_watch_paddr_q) &&
                                   lsu_watch_type_hit_q;

wire [7:0]  sd_b0 = lsu_df_rdata_q[7:0];
wire [7:0]  sd_b1 = lsu_df_rdata_q[15:8];
wire [7:0]  sd_b2 = lsu_df_rdata_q[23:16];
wire [7:0]  sd_b3 = lsu_df_rdata_q[31:24];
wire [7:0]  sd_b4 = lsu_df_rdata_q[39:32];
wire [7:0]  sd_b5 = lsu_df_rdata_q[47:40];
wire [7:0]  sd_b6 = lsu_df_rdata_q[55:48];
wire [7:0]  sd_b7 = lsu_df_rdata_q[63:56];

wire [5:0] lsu_ds_store_shift =
    (lsu_df_size_q == 2'd0) ? {lsu_ds_paddr[2:0], 3'd0} :
    (lsu_df_size_q == 2'd1) ? {lsu_ds_paddr[2:1], 4'd0} :
    (lsu_df_size_q == 2'd2) ? {lsu_ds_paddr[2], 5'd0} :
                              6'd0;
wire [63:0] lsu_ds_wdata_le = lsu_df_rdata_q << lsu_ds_store_shift;
wire [63:0] lsu_ds_wdata_be =
    ((lsu_df_size_q == 2'd0) ? {56'd0, sd_b0} :
     (lsu_df_size_q == 2'd1) ? {48'd0, sd_b0, sd_b1} :
     (lsu_df_size_q == 2'd2) ? {32'd0, sd_b0, sd_b1, sd_b2, sd_b3} :
                              {sd_b0, sd_b1, sd_b2, sd_b3,
                               sd_b4, sd_b5, sd_b6, sd_b7})
    << lsu_ds_store_shift;
wire [63:0] lsu_ds_wdata_normal = lsu_df_endian_be_q ? lsu_ds_wdata_be : lsu_ds_wdata_le;

wire [2:0] ds_byte_off = lsu_df_vaddr_q[2:0];
wire [1:0] ds_word_off  = lsu_df_vaddr_q[1:0];

reg [63:0] lsu_ds_wdata_sdl;
always @(*) begin
    if (lsu_df_endian_be_q) begin

        case (ds_byte_off)
            3'd0: lsu_ds_wdata_sdl = {sd_b0, sd_b1, sd_b2, sd_b3, sd_b4, sd_b5, sd_b6, sd_b7};
            3'd1: lsu_ds_wdata_sdl = {sd_b1, sd_b2, sd_b3, sd_b4, sd_b5, sd_b6, sd_b7, 8'h00};
            3'd2: lsu_ds_wdata_sdl = {sd_b2, sd_b3, sd_b4, sd_b5, sd_b6, sd_b7, 8'h00, 8'h00};
            3'd3: lsu_ds_wdata_sdl = {sd_b3, sd_b4, sd_b5, sd_b6, sd_b7, 8'h00, 8'h00, 8'h00};
            3'd4: lsu_ds_wdata_sdl = {sd_b4, sd_b5, sd_b6, sd_b7, 8'h00, 8'h00, 8'h00, 8'h00};
            3'd5: lsu_ds_wdata_sdl = {sd_b5, sd_b6, sd_b7, 8'h00, 8'h00, 8'h00, 8'h00, 8'h00};
            3'd6: lsu_ds_wdata_sdl = {sd_b6, sd_b7, 8'h00, 8'h00, 8'h00, 8'h00, 8'h00, 8'h00};
            3'd7: lsu_ds_wdata_sdl = {sd_b7, 8'h00, 8'h00, 8'h00, 8'h00, 8'h00, 8'h00, 8'h00};
        endcase
    end else begin

        case (ds_byte_off)
            3'd0: lsu_ds_wdata_sdl = {8'h00, 8'h00, 8'h00, 8'h00, 8'h00, 8'h00, 8'h00, sd_b7};
            3'd1: lsu_ds_wdata_sdl = {8'h00, 8'h00, 8'h00, 8'h00, 8'h00, 8'h00, sd_b7, sd_b6};
            3'd2: lsu_ds_wdata_sdl = {8'h00, 8'h00, 8'h00, 8'h00, 8'h00, sd_b7, sd_b6, sd_b5};
            3'd3: lsu_ds_wdata_sdl = {8'h00, 8'h00, 8'h00, 8'h00, sd_b7, sd_b6, sd_b5, sd_b4};
            3'd4: lsu_ds_wdata_sdl = {8'h00, 8'h00, 8'h00, sd_b7, sd_b6, sd_b5, sd_b4, sd_b3};
            3'd5: lsu_ds_wdata_sdl = {8'h00, 8'h00, sd_b7, sd_b6, sd_b5, sd_b4, sd_b3, sd_b2};
            3'd6: lsu_ds_wdata_sdl = {8'h00, sd_b7, sd_b6, sd_b5, sd_b4, sd_b3, sd_b2, sd_b1};
            3'd7: lsu_ds_wdata_sdl = {sd_b7, sd_b6, sd_b5, sd_b4, sd_b3, sd_b2, sd_b1, sd_b0};
        endcase
    end
end

reg [63:0] lsu_ds_wdata_sdr;
always @(*) begin
    if (lsu_df_endian_be_q) begin

        case (ds_byte_off)
            3'd0: lsu_ds_wdata_sdr = {8'h00, 8'h00, 8'h00, 8'h00, 8'h00, 8'h00, 8'h00, sd_b0};
            3'd1: lsu_ds_wdata_sdr = {8'h00, 8'h00, 8'h00, 8'h00, 8'h00, 8'h00, sd_b0, sd_b1};
            3'd2: lsu_ds_wdata_sdr = {8'h00, 8'h00, 8'h00, 8'h00, 8'h00, sd_b0, sd_b1, sd_b2};
            3'd3: lsu_ds_wdata_sdr = {8'h00, 8'h00, 8'h00, 8'h00, sd_b0, sd_b1, sd_b2, sd_b3};
            3'd4: lsu_ds_wdata_sdr = {8'h00, 8'h00, 8'h00, sd_b0, sd_b1, sd_b2, sd_b3, sd_b4};
            3'd5: lsu_ds_wdata_sdr = {8'h00, 8'h00, sd_b0, sd_b1, sd_b2, sd_b3, sd_b4, sd_b5};
            3'd6: lsu_ds_wdata_sdr = {8'h00, sd_b0, sd_b1, sd_b2, sd_b3, sd_b4, sd_b5, sd_b6};
            3'd7: lsu_ds_wdata_sdr = {sd_b0, sd_b1, sd_b2, sd_b3, sd_b4, sd_b5, sd_b6, sd_b7};
        endcase
    end else begin

        case (ds_byte_off)
            3'd0: lsu_ds_wdata_sdr = {sd_b7, sd_b6, sd_b5, sd_b4, sd_b3, sd_b2, sd_b1, sd_b0};
            3'd1: lsu_ds_wdata_sdr = {sd_b6, sd_b5, sd_b4, sd_b3, sd_b2, sd_b1, sd_b0, 8'h00};
            3'd2: lsu_ds_wdata_sdr = {sd_b5, sd_b4, sd_b3, sd_b2, sd_b1, sd_b0, 8'h00, 8'h00};
            3'd3: lsu_ds_wdata_sdr = {sd_b4, sd_b3, sd_b2, sd_b1, sd_b0, 8'h00, 8'h00, 8'h00};
            3'd4: lsu_ds_wdata_sdr = {sd_b3, sd_b2, sd_b1, sd_b0, 8'h00, 8'h00, 8'h00, 8'h00};
            3'd5: lsu_ds_wdata_sdr = {sd_b2, sd_b1, sd_b0, 8'h00, 8'h00, 8'h00, 8'h00, 8'h00};
            3'd6: lsu_ds_wdata_sdr = {sd_b1, sd_b0, 8'h00, 8'h00, 8'h00, 8'h00, 8'h00, 8'h00};
            3'd7: lsu_ds_wdata_sdr = {sd_b0, 8'h00, 8'h00, 8'h00, 8'h00, 8'h00, 8'h00, 8'h00};
        endcase
    end
end

reg [7:0] lsu_ds_wstrb_sdl;
always @(*) begin
    if (lsu_df_endian_be_q) begin

        case (ds_byte_off)
            3'd0: lsu_ds_wstrb_sdl = 8'b11111111;
            3'd1: lsu_ds_wstrb_sdl = 8'b11111110;
            3'd2: lsu_ds_wstrb_sdl = 8'b11111100;
            3'd3: lsu_ds_wstrb_sdl = 8'b11111000;
            3'd4: lsu_ds_wstrb_sdl = 8'b11110000;
            3'd5: lsu_ds_wstrb_sdl = 8'b11100000;
            3'd6: lsu_ds_wstrb_sdl = 8'b11000000;
            3'd7: lsu_ds_wstrb_sdl = 8'b10000000;
        endcase
    end else begin

        case (ds_byte_off)
            3'd0: lsu_ds_wstrb_sdl = 8'b00000001;
            3'd1: lsu_ds_wstrb_sdl = 8'b00000011;
            3'd2: lsu_ds_wstrb_sdl = 8'b00000111;
            3'd3: lsu_ds_wstrb_sdl = 8'b00001111;
            3'd4: lsu_ds_wstrb_sdl = 8'b00011111;
            3'd5: lsu_ds_wstrb_sdl = 8'b00111111;
            3'd6: lsu_ds_wstrb_sdl = 8'b01111111;
            3'd7: lsu_ds_wstrb_sdl = 8'b11111111;
        endcase
    end
end

reg [7:0] lsu_ds_wstrb_sdr;
always @(*) begin
    if (lsu_df_endian_be_q) begin

        case (ds_byte_off)
            3'd0: lsu_ds_wstrb_sdr = 8'b00000001;
            3'd1: lsu_ds_wstrb_sdr = 8'b00000011;
            3'd2: lsu_ds_wstrb_sdr = 8'b00000111;
            3'd3: lsu_ds_wstrb_sdr = 8'b00001111;
            3'd4: lsu_ds_wstrb_sdr = 8'b00011111;
            3'd5: lsu_ds_wstrb_sdr = 8'b00111111;
            3'd6: lsu_ds_wstrb_sdr = 8'b01111111;
            3'd7: lsu_ds_wstrb_sdr = 8'b11111111;
        endcase
    end else begin

        case (ds_byte_off)
            3'd0: lsu_ds_wstrb_sdr = 8'b11111111;
            3'd1: lsu_ds_wstrb_sdr = 8'b11111110;
            3'd2: lsu_ds_wstrb_sdr = 8'b11111100;
            3'd3: lsu_ds_wstrb_sdr = 8'b11111000;
            3'd4: lsu_ds_wstrb_sdr = 8'b11110000;
            3'd5: lsu_ds_wstrb_sdr = 8'b11100000;
            3'd6: lsu_ds_wstrb_sdr = 8'b11000000;
            3'd7: lsu_ds_wstrb_sdr = 8'b10000000;
        endcase
    end
end

wire [7:0] sw_b0 = sd_b0;
wire [7:0] sw_b1 = sd_b1;
wire [7:0] sw_b2 = sd_b2;
wire [7:0] sw_b3 = sd_b3;

reg [63:0] lsu_ds_wdata_swl;
always @(*) begin
    if (lsu_df_endian_be_q) begin

        case (ds_word_off)
            2'd0: lsu_ds_wdata_swl = lsu_df_vaddr_q[2] ?
                {sw_b0, sw_b1, sw_b2, sw_b3, 32'd0} : {32'd0, sw_b0, sw_b1, sw_b2, sw_b3};
            2'd1: lsu_ds_wdata_swl = lsu_df_vaddr_q[2] ?
                {sw_b1, sw_b2, sw_b3, 8'd0, 32'd0} : {32'd0, sw_b1, sw_b2, sw_b3, 8'd0};
            2'd2: lsu_ds_wdata_swl = lsu_df_vaddr_q[2] ?
                {sw_b2, sw_b3, 16'd0, 32'd0} : {32'd0, sw_b2, sw_b3, 16'd0};
            2'd3: lsu_ds_wdata_swl = lsu_df_vaddr_q[2] ?
                {sw_b3, 24'd0, 32'd0} : {32'd0, sw_b3, 24'd0};
            default: lsu_ds_wdata_swl = 64'd0;
        endcase
    end else begin

        case (ds_word_off)
            2'd0: lsu_ds_wdata_swl = lsu_df_vaddr_q[2] ?
                {24'd0, sw_b3, 32'd0} : {32'd0, 24'd0, sw_b3};
            2'd1: lsu_ds_wdata_swl = lsu_df_vaddr_q[2] ?
                {16'd0, sw_b3, sw_b2, 32'd0} : {32'd0, 16'd0, sw_b3, sw_b2};
            2'd2: lsu_ds_wdata_swl = lsu_df_vaddr_q[2] ?
                {8'd0, sw_b3, sw_b2, sw_b1, 32'd0} : {32'd0, 8'd0, sw_b3, sw_b2, sw_b1};
            2'd3: lsu_ds_wdata_swl = lsu_df_vaddr_q[2] ?
                {sw_b3, sw_b2, sw_b1, sw_b0, 32'd0} : {32'd0, sw_b3, sw_b2, sw_b1, sw_b0};
            default: lsu_ds_wdata_swl = 64'd0;
        endcase
    end
end

reg [63:0] lsu_ds_wdata_swr;
always @(*) begin
    if (lsu_df_endian_be_q) begin

        case (ds_word_off)
            2'd0: lsu_ds_wdata_swr = lsu_df_vaddr_q[2] ?
                {24'd0, sw_b0, 32'd0} : {32'd0, 24'd0, sw_b0};
            2'd1: lsu_ds_wdata_swr = lsu_df_vaddr_q[2] ?
                {16'd0, sw_b0, sw_b1, 32'd0} : {32'd0, 16'd0, sw_b0, sw_b1};
            2'd2: lsu_ds_wdata_swr = lsu_df_vaddr_q[2] ?
                {8'd0, sw_b0, sw_b1, sw_b2, 32'd0} : {32'd0, 8'd0, sw_b0, sw_b1, sw_b2};
            2'd3: lsu_ds_wdata_swr = lsu_df_vaddr_q[2] ?
                {sw_b0, sw_b1, sw_b2, sw_b3, 32'd0} : {32'd0, sw_b0, sw_b1, sw_b2, sw_b3};
            default: lsu_ds_wdata_swr = 64'd0;
        endcase
    end else begin

        case (ds_word_off)
            2'd0: lsu_ds_wdata_swr = lsu_df_vaddr_q[2] ?
                {sw_b3, sw_b2, sw_b1, sw_b0, 32'd0} : {32'd0, sw_b3, sw_b2, sw_b1, sw_b0};
            2'd1: lsu_ds_wdata_swr = lsu_df_vaddr_q[2] ?
                {sw_b2, sw_b1, sw_b0, 8'd0, 32'd0} : {32'd0, sw_b2, sw_b1, sw_b0, 8'd0};
            2'd2: lsu_ds_wdata_swr = lsu_df_vaddr_q[2] ?
                {sw_b1, sw_b0, 16'd0, 32'd0} : {32'd0, sw_b1, sw_b0, 16'd0};
            2'd3: lsu_ds_wdata_swr = lsu_df_vaddr_q[2] ?
                {sw_b0, 24'd0, 32'd0} : {32'd0, sw_b0, 24'd0};
            default: lsu_ds_wdata_swr = 64'd0;
        endcase
    end
end

wire [2:0] sw_word_base = {lsu_df_vaddr_q[2], 2'b00};
reg [7:0] lsu_ds_wstrb_swl;
always @(*) begin
    if (lsu_df_endian_be_q) begin

        case (ds_word_off)
            2'd0: lsu_ds_wstrb_swl = (8'b00001111 << sw_word_base);
            2'd1: lsu_ds_wstrb_swl = (8'b00001110 << sw_word_base);
            2'd2: lsu_ds_wstrb_swl = (8'b00001100 << sw_word_base);
            2'd3: lsu_ds_wstrb_swl = (8'b00001000 << sw_word_base);
        endcase
    end else begin

        case (ds_word_off)
            2'd0: lsu_ds_wstrb_swl = (8'b00000001 << sw_word_base);
            2'd1: lsu_ds_wstrb_swl = (8'b00000011 << sw_word_base);
            2'd2: lsu_ds_wstrb_swl = (8'b00000111 << sw_word_base);
            2'd3: lsu_ds_wstrb_swl = (8'b00001111 << sw_word_base);
        endcase
    end
end

reg [7:0] lsu_ds_wstrb_swr;
always @(*) begin
    if (lsu_df_endian_be_q) begin

        case (ds_word_off)
            2'd0: lsu_ds_wstrb_swr = (8'b00000001 << sw_word_base);
            2'd1: lsu_ds_wstrb_swr = (8'b00000011 << sw_word_base);
            2'd2: lsu_ds_wstrb_swr = (8'b00000111 << sw_word_base);
            2'd3: lsu_ds_wstrb_swr = (8'b00001111 << sw_word_base);
        endcase
    end else begin

        case (ds_word_off)
            2'd0: lsu_ds_wstrb_swr = (8'b00001111 << sw_word_base);
            2'd1: lsu_ds_wstrb_swr = (8'b00001110 << sw_word_base);
            2'd2: lsu_ds_wstrb_swr = (8'b00001100 << sw_word_base);
            2'd3: lsu_ds_wstrb_swr = (8'b00001000 << sw_word_base);
        endcase
    end
end

wire [63:0] lsu_ds_wdata = lsu_df_is_sdl_q ? lsu_ds_wdata_sdl :
                           lsu_df_is_sdr_q ? lsu_ds_wdata_sdr :
                           lsu_df_is_swl_q ? lsu_ds_wdata_swl :
                           lsu_df_is_swr_q ? lsu_ds_wdata_swr :
                           lsu_ds_wdata_normal;
wire        lsu_ds_we    = lsu_df_is_store_q;

function [7:0] lsu_gen_wstrb;
    input [1:0] size;
    input [2:0] addr_lo;
    begin
        case (size)
            2'd0: lsu_gen_wstrb = 8'b00000001 << addr_lo[2:0];
            2'd1: lsu_gen_wstrb = 8'b00000011 << (addr_lo[2:1]*2);
            2'd2: lsu_gen_wstrb = 8'b00001111 << (addr_lo[2]*4);
            2'd3: lsu_gen_wstrb = 8'b11111111;
            default: lsu_gen_wstrb = 8'b00000000;
        endcase
    end
endfunction

wire [2:0] ds_paddr_lo = lsu_ds_paddr[2:0];

wire [7:0] lsu_ds_wstrb_normal = lsu_gen_wstrb(lsu_df_size_q, ds_paddr_lo);

wire [7:0] lsu_ds_wstrb = lsu_df_is_sdl_q ? lsu_ds_wstrb_sdl :
                          lsu_df_is_sdr_q ? lsu_ds_wstrb_sdr :
                          lsu_df_is_swl_q ? lsu_ds_wstrb_swl :
                          lsu_df_is_swr_q ? lsu_ds_wstrb_swr :
                          lsu_ds_wstrb_normal;

wire lsu_ds_xkphys_lowbad = lsu_ds_xkphys_lowbad_q;
wire lsu_tc_xkbad_d;
assign lsu_tc_xkbad_d = lsu_ds_xkphys_lowbad;

 assign lsu_axireq_ds    = (lsu_ds_is_load_q || (lsu_ds_we_q && sc_store_ok_ds)) && lsu_ds_translation_valid &&
                           lsu_ds_dcache_bypass_q && !lsu_ds_xkphys_lowbad &&
                           !lsu_ds_addr_misaligned_q;
 assign lsu_axiburst_ds  = 2'd0;

 assign lsu_axilen_ds    = 8'd0;
 assign lsu_axiid_ds     = 4'd2;

 assign lsu_axiaddr_ds   = lsu_ds_paddr_q;
 assign lsu_axisize_ds   = {1'b0, lsu_ds_size_q};
 assign lsu_axiwdata_ds  = lsu_ds_wdata_q;
 assign lsu_axiwstrb_ds  = lsu_ds_wstrb_q;

 wire lsu_ds_super_kernel_ref =
     cp0_status_rf[6] ? lsu_ds_super_sx_q : lsu_ds_super_norm_q;

 wire lsu_ds_ade_addr =
     (!cp0_status_rf[1] && !cp0_status_rf[2] && cp0_status_rf[4:3] == 2'b10) ?
         (cp0_status_rf[5] ? lsu_ds_vaddr_hi22_nz_q
                           : lsu_ds_vaddr_q[31])
     : (!cp0_status_rf[1] && !cp0_status_rf[2] && cp0_status_rf[4:3] == 2'b01) ?
         lsu_ds_super_kernel_ref
     : 1'b0;
 wire lsu_ds_ade_store = lsu_ds_ade_addr;
 wire lsu_ds_ade_load  = lsu_ds_ade_addr;
 assign lsu_axiwe_ds     = lsu_ds_we_q && lsu_ds_dcache_bypass_q && lsu_ds_translation_valid &&
                           sc_store_ok_ds && !lsu_ds_ade_store &&
                           !lsu_ds_addr_misaligned_q && !lsu_ds_xkphys_lowbad;

 reg lsu_store_seq;
 always @(posedge clk or negedge rst_n) begin
     if (!rst_n)
         lsu_store_seq <= 1'b0;
     else if (!pipe_stall_ds && !pipe_flush_ds && lsu_df_is_store_q && lsu_df_translation_valid)
         lsu_store_seq <= ~lsu_store_seq;
 end
 assign lsu_store_seq_ds = lsu_store_seq;

 assign dcache_addr_df   = lsu_ds_vaddr;
 assign dcache_wdata_df  = lsu_ds_wdata_q;
 assign dcache_wstrb_df  = lsu_ds_wstrb_q;
 assign dcache_req_df    = rst_n && (lsu_ds_is_load_q || (lsu_ds_we_q && sc_store_ok_ds)) &&
                           lsu_ds_translation_valid && ~lsu_ds_dcache_bypass_q && sc_store_ok_ds &&
                           !lsu_ds_addr_misaligned_q && !lsu_ds_xkphys_lowbad &&
                           !(lsu_ds_we_q && lsu_ds_ade_store);
 assign dcache_we_df     = rst_n && lsu_ds_we_q && lsu_ds_translation_valid &&
                           ~lsu_ds_dcache_bypass_q && sc_store_ok_ds &&
                           !lsu_ds_addr_misaligned_q && !lsu_ds_xkphys_lowbad &&
                           !lsu_ds_ade_store;

wire [63:0] lsu_ds_paddr_d      = lsu_ds_paddr;
wire [63:0] lsu_ds_wdata_d      = lsu_ds_wdata;
wire [7:0]  lsu_ds_wstrb_d      = lsu_ds_wstrb;
wire        lsu_ds_we_d         = lsu_ds_we;
wire        lsu_ds_is_load_d    = lsu_df_is_load_q;
wire        lsu_ds_is_fpu_ld_d  = lsu_df_is_fpu_ld_q;
        wire        lsu_ds_tlb_bypass_d = lsu_df_tlb_bypass_q;
        wire        lsu_ds_tlb_hit_d    = tlb_hit_df;
        wire        lsu_ds_tlb_invalid_d = tlb_invalid_df;
wire [63:0] lsu_ds_tlb_paddr_d  = lsu_df_tlb_paddr_q;
wire        lsu_ds_is_ldl_d     = lsu_df_is_ldl_q;
wire        lsu_ds_is_ldr_d     = lsu_df_is_ldr_q;
wire        lsu_ds_is_sdl_d     = lsu_df_is_sdl_q;
wire        lsu_ds_is_sdr_d     = lsu_df_is_sdr_q;
wire        lsu_ds_is_lwl_d     = lsu_df_is_lwl_q;
wire        lsu_ds_is_lwr_d     = lsu_df_is_lwr_q;
wire        lsu_ds_is_swl_d     = lsu_df_is_swl_q;
wire        lsu_ds_is_swr_d     = lsu_df_is_swr_q;
wire [63:0] lsu_ds_rtdata_d     = lsu_df_rdata_q;

wire lsu_ds_xkphys_lowbad_d = (lsu_df_is_load_q || lsu_df_is_store_q) &&
                              (lsu_df_vaddr_q[63:62] == 2'b10) &&
                              (|lsu_df_vaddr_q[58:36]);
wire lsu_ds_vaddr_hi22_nz_d = |lsu_df_vaddr_q[63:42];
wire lsu_ds_vaddr_hi32_ff_d = (lsu_df_vaddr_q[63:32] == 32'hFFFF_FFFF);
wire lsu_ds_super_sx_d =
    !((lsu_df_vaddr_q[63:62] == 2'b00) ||
      (lsu_df_vaddr_q[63:62] == 2'b01) ||
      ((lsu_df_vaddr_q[63:62] == 2'b11) &&
       lsu_ds_vaddr_hi32_ff_d &&
       (lsu_df_vaddr_q[31:29] == 3'b110)));
wire lsu_ds_super_norm_d =
    (lsu_df_vaddr_q[31:29] == 3'b100) ||
    (lsu_df_vaddr_q[31:29] == 3'b101) ||
    (lsu_df_vaddr_q[31:29] == 3'b111);

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        lsu_ds_paddr_q      <= 64'd0;
        lsu_ds_wdata_q      <= 64'd0;
        lsu_ds_wstrb_q      <= 8'd0;
        lsu_ds_we_q         <= 1'b0;
        lsu_ds_is_load_q    <= 1'b0;
        lsu_dcache_port_busy_q <= 1'b0;
        lsu_ds_is_fpu_ld_q  <= 1'b0;
        lsu_ds_rt_q         <= 5'd0;
        lsu_ds_tlb_bypass_q <= 1'b0;
        lsu_ds_tlb_hit_q    <= 1'b0;
        lsu_ds_tlb_invalid_q <= 1'b0;
        lsu_ds_tlb_paddr_q  <= 64'd0;
        lsu_ds_vaddr_q      <= 64'd0;
        lsu_ds_pc_q         <= 64'd0;
        lsu_ds_size_q       <= 2'd0;
        lsu_ds_signed_q     <= 1'b0;
        lsu_ds_endian_be_q  <= 1'b0;
        lsu_ds_swap_en_q    <= 1'b0;
        lsu_ds_watchlo_q    <= 64'd0;
        lsu_ds_watchhi_q    <= 32'd0;
        lsu_ds_tlb_dirty_q  <= 1'b0;
        lsu_ds_dcache_bypass_q <= 1'b0;
        lsu_ds_addr_misaligned_q <= 1'b0;
        lsu_ds_mod_raw_q    <= 1'b0;
        lsu_ds_is_ldl_q     <= 1'b0;
        lsu_ds_is_ldr_q     <= 1'b0;
        lsu_ds_is_sdl_q     <= 1'b0;
        lsu_ds_is_sdr_q     <= 1'b0;
        lsu_ds_is_lwl_q     <= 1'b0;
        lsu_ds_is_lwr_q     <= 1'b0;
        lsu_ds_is_swl_q     <= 1'b0;
        lsu_ds_is_swr_q     <= 1'b0;
        lsu_ds_rtdata_q     <= 64'd0;
        lsu_ds_xkphys_lowbad_q <= 1'b0;
        lsu_ds_vaddr_hi22_nz_q <= 1'b0;
        lsu_ds_vaddr_hi32_ff_q <= 1'b0;
        lsu_ds_super_sx_q   <= 1'b0;
        lsu_ds_super_norm_q <= 1'b0;
    end else if (pipe_flush_ds) begin

        lsu_ds_is_load_q    <= 1'b0;
        lsu_ds_is_fpu_ld_q  <= 1'b0;
        lsu_ds_we_q         <= 1'b0;
        lsu_dcache_port_busy_q <= 1'b0;
        lsu_ds_tlb_bypass_q <= 1'b1;
        lsu_ds_tlb_invalid_q <= 1'b0;
        lsu_ds_dcache_bypass_q <= 1'b1;
        lsu_ds_xkphys_lowbad_q <= 1'b0;
        lsu_ds_vaddr_hi22_nz_q <= 1'b0;
        lsu_ds_vaddr_hi32_ff_q <= 1'b0;
        lsu_ds_super_sx_q   <= 1'b0;
        lsu_ds_super_norm_q <= 1'b0;
    end else if (!pipe_stall_ds) begin
        lsu_ds_paddr_q      <= lsu_ds_paddr_d;
        lsu_ds_wdata_q      <= lsu_ds_wdata_d;
        lsu_ds_wstrb_q      <= lsu_ds_wstrb_d;
        lsu_ds_we_q         <= lsu_ds_we_d;
        lsu_ds_is_load_q    <= lsu_ds_is_load_d;
        lsu_dcache_port_busy_q <= lsu_ds_is_load_d || lsu_ds_we_d;
        lsu_ds_is_fpu_ld_q  <= lsu_ds_is_fpu_ld_d;
        lsu_ds_rt_q         <= lsu_df_rt_q;
        lsu_ds_tlb_bypass_q <= lsu_ds_tlb_bypass_d;
        lsu_ds_tlb_hit_q    <= lsu_ds_tlb_hit_d;
        lsu_ds_tlb_invalid_q <= lsu_ds_tlb_invalid_d;
        lsu_ds_tlb_paddr_q  <= lsu_ds_tlb_paddr_d;

        lsu_ds_vaddr_q      <= lsu_df_vaddr_q;
        lsu_ds_pc_q         <= lsu_df_pc_q;
        lsu_ds_size_q       <= lsu_df_size_q;
        lsu_ds_signed_q     <= lsu_df_signed_q;
        lsu_ds_endian_be_q  <= lsu_df_endian_be_q;
        lsu_ds_swap_en_q    <= lsu_df_swap_en_q;
        lsu_ds_watchlo_q    <= lsu_df_watchlo_q;
        lsu_ds_watchhi_q    <= lsu_df_watchhi_q;
        lsu_ds_tlb_dirty_q  <= lsu_df_tlb_dirty_q;
        lsu_ds_dcache_bypass_q <= lsu_df_dcache_bypass_eff;

        lsu_ds_addr_misaligned_q <= lsu_df_addr_misaligned_q;
        lsu_ds_mod_raw_q    <= lsu_df_mod_raw_d;
        lsu_ds_xkphys_lowbad_q <= lsu_ds_xkphys_lowbad_d;
        lsu_ds_vaddr_hi22_nz_q <= lsu_ds_vaddr_hi22_nz_d;
        lsu_ds_vaddr_hi32_ff_q <= lsu_ds_vaddr_hi32_ff_d;
        lsu_ds_super_sx_q   <= lsu_ds_super_sx_d;
        lsu_ds_super_norm_q <= lsu_ds_super_norm_d;

        lsu_ds_is_ldl_q     <= lsu_ds_is_ldl_d;
        lsu_ds_is_ldr_q     <= lsu_ds_is_ldr_d;
        lsu_ds_is_sdl_q     <= lsu_ds_is_sdl_d;
        lsu_ds_is_sdr_q     <= lsu_ds_is_sdr_d;
        lsu_ds_is_lwl_q     <= lsu_ds_is_lwl_d;
        lsu_ds_is_lwr_q     <= lsu_ds_is_lwr_d;
        lsu_ds_is_swl_q     <= lsu_ds_is_swl_d;
        lsu_ds_is_swr_q     <= lsu_ds_is_swr_d;
        lsu_ds_rtdata_q     <= lsu_ds_rtdata_d;
    end
end

wire lsu_tc_addr_misaligned_d, lsu_tc_mod_raw_d, lsu_tc_watch_raw_d;
assign lsu_tc_addr_misaligned_d = lsu_ds_addr_misaligned_q;
assign lsu_tc_mod_raw_d         = lsu_ds_mod_raw_q;

assign lsu_tc_watch_raw_d       = lsu_ds_watch_match;

reg [63:0] lsu_tc_bus_rdata_q;
reg [63:0] lsu_tc_bus_rdata_addr_q;
reg [2:0]  lsu_tc_bus_rdata_size_q;
reg        lsu_tc_bus_rvalid_q;
wire lsu_ds_bus_rdata_hit =
    lsu_ds_is_load_q && lsu_ds_dcache_bypass_q &&
    (lsu_ds_paddr_q == bus_rdata_addr_ds) &&
    ({1'b0, lsu_ds_size_q} == bus_rdata_size_ds);
wire lsu_tc_bus_rdata_live_match =
    lsu_tc_is_load_q &&
    (lsu_tc_paddr_q == bus_rdata_addr_ds) &&
    ({1'b0, lsu_tc_size_q} == bus_rdata_size_ds);
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        lsu_tc_bus_rdata_q <= 64'd0;
        lsu_tc_bus_rdata_addr_q <= 64'd0;
        lsu_tc_bus_rdata_size_q <= 3'd0;
        lsu_tc_bus_rvalid_q <= 1'b0;
    end else if (bus_rvalid_ds && (lsu_ds_bus_rdata_hit || lsu_tc_bus_rdata_live_match)) begin

        lsu_tc_bus_rdata_q <= bus_rdata_ds;
        lsu_tc_bus_rdata_addr_q <= bus_rdata_addr_ds;
        lsu_tc_bus_rdata_size_q <= bus_rdata_size_ds;
        lsu_tc_bus_rvalid_q <= 1'b1;
    end else if (!lsu_tc_is_load_q || pipe_flush_tc) begin

        lsu_tc_bus_rvalid_q <= 1'b0;
    end
end

wire lsu_tc_still_waiting;
wire lsu_tc_sticky_rdata_match =
    lsu_tc_bus_rvalid_q &&
    (lsu_tc_paddr_q == lsu_tc_bus_rdata_addr_q) &&
    ({1'b0, lsu_tc_size_q} == lsu_tc_bus_rdata_size_q);

wire lsu_tc_bus_rdata_ok =
    lsu_tc_bus_rvalid_q &&
    (((lsu_tc_is_load_q) && (lsu_tc_paddr_q == lsu_tc_bus_rdata_addr_q) &&
      ({1'b0, lsu_tc_size_q} == lsu_tc_bus_rdata_size_q)) ||
     ((lsu_ds_is_load_q) && (lsu_ds_paddr_q == lsu_tc_bus_rdata_addr_q) &&
      ({1'b0, lsu_ds_size_q} == lsu_tc_bus_rdata_size_q) &&
      !lsu_tc_still_waiting));

wire lsu_tc_bus_rdata_match =
    (bus_rvalid_ds && lsu_tc_bus_rdata_live_match) ||
    lsu_tc_sticky_rdata_match;

reg lsu_tc_bus_wack_q;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n)
        lsu_tc_bus_wack_q <= 1'b0;
    else if (bus_store_done_tc || bus_wack_tc)
        lsu_tc_bus_wack_q <= 1'b1;
    else if (!lsu_tc_is_store_q || pipe_flush_tc)
        lsu_tc_bus_wack_q <= 1'b0;
end

wire lsu_tc_bus_rdata_live_sel = bus_rvalid_ds && lsu_tc_bus_rdata_live_match;
wire [63:0] lsu_tc_bus_rdata_eff =
    lsu_tc_bus_rdata_live_sel ? bus_rdata_ds : lsu_tc_bus_rdata_q;

reg [63:0] sbuf_addr_q;
reg [63:0] sbuf_data_q;
reg [7:0]  sbuf_wstrb_q;
reg        sbuf_valid_q;

wire [7:0]  tc_sd_b0 = lsu_tc_rtdata_q[7:0];
wire [7:0]  tc_sd_b1 = lsu_tc_rtdata_q[15:8];
wire [7:0]  tc_sd_b2 = lsu_tc_rtdata_q[23:16];
wire [7:0]  tc_sd_b3 = lsu_tc_rtdata_q[31:24];
wire [7:0]  tc_sd_b4 = lsu_tc_rtdata_q[39:32];
wire [7:0]  tc_sd_b5 = lsu_tc_rtdata_q[47:40];
wire [7:0]  tc_sd_b6 = lsu_tc_rtdata_q[55:48];
wire [7:0]  tc_sd_b7 = lsu_tc_rtdata_q[63:56];
wire [63:0] lsu_tc_wdata_be =
    (lsu_tc_size_q == 2'd0) ? {56'd0, tc_sd_b0} :
    (lsu_tc_size_q == 2'd1) ? {48'd0, tc_sd_b0, tc_sd_b1} :
    (lsu_tc_size_q == 2'd2) ? {32'd0, tc_sd_b0, tc_sd_b1, tc_sd_b2, tc_sd_b3} :
                              {tc_sd_b0, tc_sd_b1, tc_sd_b2, tc_sd_b3,
                               tc_sd_b4, tc_sd_b5, tc_sd_b6, tc_sd_b7};

wire [5:0] lsu_tc_store_shift =
    (lsu_tc_size_q == 2'd0) ? {lsu_tc_paddr_q[2:0], 3'd0} :
    (lsu_tc_size_q == 2'd1) ? {lsu_tc_paddr_q[2:1], 4'd0} :
    (lsu_tc_size_q == 2'd2) ? {lsu_tc_paddr_q[2], 5'd0} :
                              6'd0;
wire [63:0] lsu_tc_wdata_normal =
    (lsu_tc_endian_be_q ? lsu_tc_wdata_be : lsu_tc_rtdata_q)
    << lsu_tc_store_shift;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        sbuf_addr_q  <= 64'd0;
        sbuf_data_q  <= 64'd0;
        sbuf_wstrb_q <= 8'd0;
        sbuf_valid_q <= 1'b0;
    end else if (pipe_flush_tc) begin
        sbuf_valid_q <= 1'b0;
    end else if (lsu_tc_is_store_q && lsu_tc_bus_wack_q) begin
        sbuf_valid_q <= 1'b0;
    end else if (lsu_tc_is_store_q && (lsu_tc_tlb_bypass_q || lsu_tc_tlb_hit_q) &&
                 !pipe_stall_tc) begin
        sbuf_addr_q  <= bus_store_pending ? bus_store_addr : lsu_tc_paddr_q;
        sbuf_data_q  <= bus_store_pending ? bus_store_data : lsu_tc_wdata_normal;

        sbuf_wstrb_q <= bus_store_pending ? bus_store_wstrb : lsu_tc_wstrb_q;
        sbuf_valid_q <= 1'b1;
    end else if (lsu_tc_bus_wack_q || bus_store_done_tc || !lsu_tc_is_store_q) begin

        sbuf_valid_q <= 1'b0;
    end
end

wire sbuf_match = sbuf_valid_q &&
    (lsu_tc_paddr_q[63:3] == sbuf_addr_q[63:3]);

reg        lsu_tc_fwd_older_valid_q;
reg [63:0] lsu_tc_fwd_older_addr_q;
reg [63:0] lsu_tc_fwd_older_data_q;
reg [7:0]  lsu_tc_fwd_older_strb_q;
reg        lsu_tc_still_waiting_d1_q;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        lsu_tc_fwd_older_valid_q  <= 1'b0;
        lsu_tc_fwd_older_addr_q   <= 64'd0;
        lsu_tc_fwd_older_data_q   <= 64'd0;
        lsu_tc_fwd_older_strb_q   <= 8'd0;
        lsu_tc_still_waiting_d1_q <= 1'b0;
    end else if (pipe_flush_tc || !lsu_tc_is_load_q) begin
        lsu_tc_fwd_older_valid_q  <= 1'b0;
        lsu_tc_still_waiting_d1_q <= 1'b0;
    end else begin
        lsu_tc_still_waiting_d1_q <= lsu_tc_still_waiting;
        if (lsu_tc_still_waiting && !lsu_tc_still_waiting_d1_q) begin

            if (bus_store_pending &&
                (lsu_tc_paddr_q[63:3] == bus_store_addr[63:3])) begin
                lsu_tc_fwd_older_valid_q <= 1'b1;
                lsu_tc_fwd_older_addr_q  <= bus_store_addr;
                lsu_tc_fwd_older_data_q  <= bus_store_data;
                lsu_tc_fwd_older_strb_q  <= bus_store_wstrb;
            end else begin
                lsu_tc_fwd_older_valid_q <= 1'b0;
            end
        end
    end
end

wire lsu_tc_fwd_older_match =
    lsu_tc_fwd_older_valid_q &&
    (lsu_tc_paddr_q[63:3] == lsu_tc_fwd_older_addr_q[63:3]);

wire [63:0] lsu_tc_fwd_older_byte_mask = {{8{lsu_tc_fwd_older_strb_q[7]}},
                                          {8{lsu_tc_fwd_older_strb_q[6]}},
                                          {8{lsu_tc_fwd_older_strb_q[5]}},
                                          {8{lsu_tc_fwd_older_strb_q[4]}},
                                          {8{lsu_tc_fwd_older_strb_q[3]}},
                                          {8{lsu_tc_fwd_older_strb_q[2]}},
                                          {8{lsu_tc_fwd_older_strb_q[1]}},
                                          {8{lsu_tc_fwd_older_strb_q[0]}}};
wire [63:0] lsu_tc_fwd_older_data =
    lsu_tc_fwd_older_byte_mask & lsu_tc_fwd_older_data_q;

wire [63:0] sbuf_byte_mask = {{8{sbuf_wstrb_q[7]}}, {8{sbuf_wstrb_q[6]}},
                               {8{sbuf_wstrb_q[5]}}, {8{sbuf_wstrb_q[4]}},
                               {8{sbuf_wstrb_q[3]}}, {8{sbuf_wstrb_q[2]}},
                               {8{sbuf_wstrb_q[1]}}, {8{sbuf_wstrb_q[0]}}};
wire [63:0] sbuf_fwd_data = (sbuf_byte_mask & sbuf_data_q);
wire [63:0] store_fwd_merged_data =
    lsu_tc_fwd_older_match ? (lsu_tc_fwd_older_data | (sbuf_match ? (sbuf_byte_mask & ~lsu_tc_fwd_older_byte_mask & sbuf_data_q) : 64'd0)) :
    sbuf_match ? sbuf_fwd_data : 64'd0;

wire store_fwd_match = sbuf_match || lsu_tc_fwd_older_match;
wire [63:0] lsu_tc_store_fwd_data = store_fwd_merged_data;

function [63:0] lsu_field_extract;
    input [63:0] dword;
    input [2:0]  byte_sel;
    input [1:0]  size;
    input        signed_sel;
    input        endian_be;
    reg   [63:0] field;
    begin

        field = (size == 2'd0) ? {56'd0, dword[byte_sel*8 +: 8]} :
                (size == 2'd1) ? {48'd0, dword[byte_sel[2:1]*16 +: 16]} :
                (size == 2'd2) ? {32'd0, dword[byte_sel[2]*32 +: 32]} :
                                 dword;

        if (endian_be)
            field = (size == 2'd0) ? field :
                    (size == 2'd1) ? {field[7:0],  field[15:8]} :
                    (size == 2'd2) ? {field[7:0],  field[15:8],
                                      field[23:16], field[31:24]} :
                                     {field[7:0],   field[15:8],
                                      field[23:16], field[31:24],
                                      field[39:32], field[47:40],
                                      field[55:48], field[63:56]};

        if (signed_sel)
            field = (size == 2'd0) ? {{56{field[7]}},  field[7:0]} :
                    (size == 2'd1) ? {{48{field[15]}}, field[15:0]} :
                    (size == 2'd2) ? {{32{field[31]}}, field[31:0]} : field;
        lsu_field_extract = field;
    end
endfunction

function [63:0] lsu_unalign_merge;
    input [63:0] dword;
    input [2:0]  byte_off;
    input [63:0] rtdata;
    input [1:0]  op;
    input        endian_be;
    reg [7:0] ld_b0, ld_b1, ld_b2, ld_b3, ld_b4, ld_b5, ld_b6, ld_b7;
    reg [7:0] rt_b0, rt_b1, rt_b2, rt_b3, rt_b4, rt_b5, rt_b6, rt_b7;
    reg [7:0] lw_b0, lw_b1, lw_b2, lw_b3;
    reg [7:0] rtw_b0, rtw_b1, rtw_b2, rtw_b3;
    reg [31:0] word;
    reg [63:0] m;
    begin
        ld_b0 = dword[7:0];   ld_b1 = dword[15:8];
        ld_b2 = dword[23:16]; ld_b3 = dword[31:24];
        ld_b4 = dword[39:32]; ld_b5 = dword[47:40];
        ld_b6 = dword[55:48]; ld_b7 = dword[63:56];
        rt_b0 = rtdata[7:0];   rt_b1 = rtdata[15:8];
        rt_b2 = rtdata[23:16]; rt_b3 = rtdata[31:24];
        rt_b4 = rtdata[39:32]; rt_b5 = rtdata[47:40];
        rt_b6 = rtdata[55:48]; rt_b7 = rtdata[63:56];

        lw_b0 = byte_off[2] ? ld_b4 : ld_b0;
        lw_b1 = byte_off[2] ? ld_b5 : ld_b1;
        lw_b2 = byte_off[2] ? ld_b6 : ld_b2;
        lw_b3 = byte_off[2] ? ld_b7 : ld_b3;
        rtw_b0 = rt_b0; rtw_b1 = rt_b1; rtw_b2 = rt_b2; rtw_b3 = rt_b3;
        word = 32'd0;
        m    = 64'd0;
        case (op)
        2'd0: begin
            if (endian_be) begin
                case (byte_off)
                    3'd0: m = {ld_b0, ld_b1, ld_b2, ld_b3, ld_b4, ld_b5, ld_b6, ld_b7};
                    3'd1: m = {ld_b1, ld_b2, ld_b3, ld_b4, ld_b5, ld_b6, ld_b7, rt_b0};
                    3'd2: m = {ld_b2, ld_b3, ld_b4, ld_b5, ld_b6, ld_b7, rt_b1, rt_b0};
                    3'd3: m = {ld_b3, ld_b4, ld_b5, ld_b6, ld_b7, rt_b2, rt_b1, rt_b0};
                    3'd4: m = {ld_b4, ld_b5, ld_b6, ld_b7, rt_b3, rt_b2, rt_b1, rt_b0};
                    3'd5: m = {ld_b5, ld_b6, ld_b7, rt_b4, rt_b3, rt_b2, rt_b1, rt_b0};
                    3'd6: m = {ld_b6, ld_b7, rt_b5, rt_b4, rt_b3, rt_b2, rt_b1, rt_b0};
                    3'd7: m = {ld_b7, rt_b6, rt_b5, rt_b4, rt_b3, rt_b2, rt_b1, rt_b0};
                endcase
            end else begin
                case (byte_off)
                    3'd0: m = {ld_b0, rt_b6, rt_b5, rt_b4, rt_b3, rt_b2, rt_b1, rt_b0};
                    3'd1: m = {ld_b1, ld_b0, rt_b5, rt_b4, rt_b3, rt_b2, rt_b1, rt_b0};
                    3'd2: m = {ld_b2, ld_b1, ld_b0, rt_b4, rt_b3, rt_b2, rt_b1, rt_b0};
                    3'd3: m = {ld_b3, ld_b2, ld_b1, ld_b0, rt_b3, rt_b2, rt_b1, rt_b0};
                    3'd4: m = {ld_b4, ld_b3, ld_b2, ld_b1, ld_b0, rt_b2, rt_b1, rt_b0};
                    3'd5: m = {ld_b5, ld_b4, ld_b3, ld_b2, ld_b1, ld_b0, rt_b1, rt_b0};
                    3'd6: m = {ld_b6, ld_b5, ld_b4, ld_b3, ld_b2, ld_b1, ld_b0, rt_b0};
                    3'd7: m = {ld_b7, ld_b6, ld_b5, ld_b4, ld_b3, ld_b2, ld_b1, ld_b0};
                endcase
            end
        end
        2'd1: begin
            if (endian_be) begin
                case (byte_off)
                    3'd0: m = {rt_b7, rt_b6, rt_b5, rt_b4, rt_b3, rt_b2, rt_b1, ld_b0};
                    3'd1: m = {rt_b7, rt_b6, rt_b5, rt_b4, rt_b3, rt_b2, ld_b0, ld_b1};
                    3'd2: m = {rt_b7, rt_b6, rt_b5, rt_b4, rt_b3, ld_b0, ld_b1, ld_b2};
                    3'd3: m = {rt_b7, rt_b6, rt_b5, rt_b4, ld_b0, ld_b1, ld_b2, ld_b3};
                    3'd4: m = {rt_b7, rt_b6, rt_b5, ld_b0, ld_b1, ld_b2, ld_b3, ld_b4};
                    3'd5: m = {rt_b7, rt_b6, ld_b0, ld_b1, ld_b2, ld_b3, ld_b4, ld_b5};
                    3'd6: m = {rt_b7, ld_b0, ld_b1, ld_b2, ld_b3, ld_b4, ld_b5, ld_b6};
                    3'd7: m = {ld_b0, ld_b1, ld_b2, ld_b3, ld_b4, ld_b5, ld_b6, ld_b7};
                endcase
            end else begin
                case (byte_off)
                    3'd0: m = {ld_b7, ld_b6, ld_b5, ld_b4, ld_b3, ld_b2, ld_b1, ld_b0};
                    3'd1: m = {rt_b7, ld_b7, ld_b6, ld_b5, ld_b4, ld_b3, ld_b2, ld_b1};
                    3'd2: m = {rt_b7, rt_b6, ld_b7, ld_b6, ld_b5, ld_b4, ld_b3, ld_b2};
                    3'd3: m = {rt_b7, rt_b6, rt_b5, ld_b7, ld_b6, ld_b5, ld_b4, ld_b3};
                    3'd4: m = {rt_b7, rt_b6, rt_b5, rt_b4, ld_b7, ld_b6, ld_b5, ld_b4};
                    3'd5: m = {rt_b7, rt_b6, rt_b5, rt_b4, rt_b3, ld_b7, ld_b6, ld_b5};
                    3'd6: m = {rt_b7, rt_b6, rt_b5, rt_b4, rt_b3, rt_b2, ld_b7, ld_b6};
                    3'd7: m = {rt_b7, rt_b6, rt_b5, rt_b4, rt_b3, rt_b2, rt_b1, ld_b7};
                endcase
            end
        end
        2'd2: begin
            if (endian_be) begin
                case (byte_off[1:0])
                    2'd0: word = {lw_b0, lw_b1, lw_b2, lw_b3};
                    2'd1: word = {lw_b1, lw_b2, lw_b3, rtw_b0};
                    2'd2: word = {lw_b2, lw_b3, rtw_b1, rtw_b0};
                    2'd3: word = {lw_b3, rtw_b2, rtw_b1, rtw_b0};
                endcase
            end else begin
                case (byte_off[1:0])
                    2'd0: word = {lw_b0, rtw_b2, rtw_b1, rtw_b0};
                    2'd1: word = {lw_b1, lw_b0, rtw_b1, rtw_b0};
                    2'd2: word = {lw_b2, lw_b1, lw_b0, rtw_b0};
                    2'd3: word = {lw_b3, lw_b2, lw_b1, lw_b0};
                endcase
            end
            m = {{32{word[31]}}, word};
        end
        2'd3: begin
            if (endian_be) begin
                case (byte_off[1:0])
                    2'd0: word = {rtw_b3, rtw_b2, rtw_b1, lw_b0};
                    2'd1: word = {rtw_b3, rtw_b2, lw_b0, lw_b1};
                    2'd2: word = {rtw_b3, lw_b0, lw_b1, lw_b2};
                    2'd3: word = {lw_b0, lw_b1, lw_b2, lw_b3};
                endcase
            end else begin
                case (byte_off[1:0])
                    2'd0: word = {lw_b3, lw_b2, lw_b1, lw_b0};
                    2'd1: word = {rtw_b3, lw_b3, lw_b2, lw_b1};
                    2'd2: word = {rtw_b3, rtw_b2, lw_b3, lw_b2};
                    2'd3: word = {rtw_b3, rtw_b2, rtw_b1, lw_b3};
                endcase
            end
            m = {{32{word[31]}}, word};
        end
        endcase
        lsu_unalign_merge = m;
    end
endfunction

wire lsu_ds_is_unalign_q =
    lsu_ds_is_ldl_q || lsu_ds_is_ldr_q || lsu_ds_is_lwl_q || lsu_ds_is_lwr_q;

wire lsu_ds_load_fwd_ok =
    lsu_ds_is_load_q && !lsu_ds_is_fpu_ld_q &&
    dcache_hit_tc && !lsu_ds_dcache_bypass_q &&
    (lsu_ds_is_unalign_q || !lsu_ds_addr_misaligned_q) &&
    !lsu_ds_xkphys_lowbad && !lsu_ds_ade_load && !lsu_ds_watch_match;

wire lsu_ds_store_overlap =
    lsu_tc_is_store_q && (lsu_tc_paddr_q[63:3] == lsu_ds_paddr_q[63:3]);

assign lsu_load_ds      = lsu_ds_load_fwd_ok && !lsu_ds_store_overlap;

wire lsu_ds_load_fwd_unalign_ok =
    lsu_ds_is_load_q && !lsu_ds_is_fpu_ld_q &&
    lsu_ds_is_unalign_q && !lsu_ds_dcache_bypass_q &&
    lsu_ds_translation_valid && !lsu_ds_ade_load &&
    !lsu_ds_xkphys_lowbad && !lsu_ds_watch_match;
assign lsu_load_ds_unalign = lsu_ds_load_fwd_unalign_ok && !lsu_ds_store_overlap;

assign lsu_load_rt_ds   = lsu_load_ds ? lsu_ds_rt_q : 5'd0;

wire [63:0] lsu_ds_ldl_merged =
    lsu_unalign_merge(dcache_data_ds, lsu_ds_vaddr_q[2:0], lsu_ds_rtdata_q, 2'd0,
                      lsu_ds_endian_be_q);
wire [63:0] lsu_ds_ldr_merged =
    lsu_unalign_merge(dcache_data_ds, lsu_ds_vaddr_q[2:0], lsu_ds_rtdata_q, 2'd1,
                      lsu_ds_endian_be_q);
wire [63:0] lsu_ds_lwl_merged =
    lsu_unalign_merge(dcache_data_ds, lsu_ds_vaddr_q[2:0], lsu_ds_rtdata_q, 2'd2,
                      lsu_ds_endian_be_q);
wire [63:0] lsu_ds_lwr_merged =
    lsu_unalign_merge(dcache_data_ds, lsu_ds_vaddr_q[2:0], lsu_ds_rtdata_q, 2'd3,
                      lsu_ds_endian_be_q);

wire [63:0] lsu_ds_load_data_final =
    lsu_ds_is_ldl_q ? lsu_ds_ldl_merged :
    lsu_ds_is_ldr_q ? lsu_ds_ldr_merged :
    lsu_ds_is_lwl_q ? lsu_ds_lwl_merged :
    lsu_ds_is_lwr_q ? lsu_ds_lwr_merged :
    lsu_field_extract(dcache_data_ds, lsu_ds_vaddr_q[2:0],
                      lsu_ds_size_q, lsu_ds_signed_q, lsu_ds_endian_be_q);

assign lsu_load_data_ds = lsu_load_ds ? lsu_ds_load_data_final : 64'd0;
assign lsu_load_rt_ds_unalign = lsu_load_ds_unalign ? lsu_ds_rt_q : 5'd0;
assign lsu_load_data_ds_unalign = lsu_load_ds_unalign ? lsu_ds_load_data_final : 64'd0;

reg [63:0] lsu_dcache_bypass_data_q;
reg        lsu_dcache_bypass_hit_q;

reg [63:0] lsu_dcache_hit_data_q;

reg        lsu_dcache_hit_resolved_q;

reg        lsu_dcache_hit_own_q;

reg [63:0] lsu_dcache_hit_own_line_q;

wire [63:0] store_fwd_merge_mask =
    lsu_tc_fwd_older_match ? lsu_tc_fwd_older_byte_mask :
    sbuf_match          ? sbuf_byte_mask : 64'd0;
wire [63:0] store_fwd_merge_data =
    lsu_tc_fwd_older_match ? lsu_tc_fwd_older_data :
    sbuf_match          ? sbuf_fwd_data : 64'd0;

wire [63:0] dcache_hit_data_with_fwd =
    store_fwd_match ?
        (store_fwd_merge_mask & store_fwd_merge_data) |
        (~store_fwd_merge_mask & lsu_dcache_hit_data_q) :
        lsu_dcache_hit_data_q;

wire lsu_tc_refill_own =
    lsu_tc_dcache_bypass_q == 1'b0 &&
    (lsu_tc_paddr_q[63:5] == dcache_refill_paddr_ds[63:5]);

wire [63:0] lsu_tc_rdata_raw =

    (lsu_load_data_captured_q && lsu_tc_is_load_q &&
     (lsu_tc_vaddr_q == lsu_load_data_captured_vaddr_q)) ? lsu_tc_rdata_raw_captured_q :

    (lsu_tc_hit_data_vld_q && lsu_tc_is_load_q &&
     !lsu_tc_dcache_bypass_q &&
     (lsu_tc_paddr_q[63:3] == lsu_tc_hit_line_q[63:3])) ? lsu_tc_hit_data_q :
    (lsu_tc_dcache_bypass_q && lsu_tc_bus_rdata_match) ?
        (store_fwd_match ?
            (store_fwd_merge_mask & store_fwd_merge_data) |
            (~store_fwd_merge_mask & lsu_tc_bus_rdata_eff) :
            lsu_tc_bus_rdata_eff) :
    (dcache_bypass_rvalid_ds && lsu_tc_refill_own) ? dcache_bypass_rdata_ds :
    (lsu_dcache_bypass_hit_q && lsu_tc_refill_own) ? lsu_dcache_bypass_data_q :
    lsu_dcache_hit_resolved_q ? dcache_hit_data_with_fwd :
    lsu_ds_dcache_hit_q       ? dcache_hit_data_with_fwd :
                              64'd0;

reg [63:0] lsu_tc_refill_data_line_q;
reg [63:0] lsu_tc_refill_data_q;
reg        lsu_tc_refill_data_vld_q;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        lsu_tc_refill_data_line_q <= 64'd0;
        lsu_tc_refill_data_q      <= 64'd0;
        lsu_tc_refill_data_vld_q  <= 1'b0;
    end else if (lsu_tc_refill_own && dcache_refill_inst_en) begin
        lsu_tc_refill_data_line_q <= {5'd0, lsu_tc_paddr_q[63:5]};
        lsu_tc_refill_data_q      <= dcache_refill_data[{lsu_tc_paddr_q[4:3], 6'd0} +: 64];
        lsu_tc_refill_data_vld_q  <= 1'b1;
    end else if (lsu_load_data_captured_q || !lsu_tc_is_load_q) begin
        lsu_tc_refill_data_vld_q  <= 1'b0;
    end
end

wire [63:0] lsu_tc_capture_data =
    (lsu_tc_refill_data_vld_q &&
     (lsu_tc_paddr_q[63:5] == lsu_tc_refill_data_line_q[63:5])) ? lsu_tc_refill_data_q :
    (dcache_bypass_rvalid_ds && lsu_tc_refill_own &&
     (dcache_bypass_rdata_ds != 64'd0)) ? dcache_bypass_rdata_ds :
    (lsu_dcache_bypass_hit_q && lsu_tc_refill_own &&
     (lsu_dcache_bypass_data_q != 64'd0)) ? lsu_dcache_bypass_data_q :
    (lsu_dcache_hit_own_q &&
     (lsu_tc_paddr_q[63:5] == lsu_dcache_hit_own_line_q[63:5])) ? dcache_hit_data_with_fwd :
    64'd0;

wire lsu_tc_capture_own_event =
    (lsu_tc_refill_data_vld_q &&
     (lsu_tc_paddr_q[63:5] == lsu_tc_refill_data_line_q[63:5])) ||
    (dcache_bypass_rvalid_ds && lsu_tc_refill_own &&
     (dcache_bypass_rdata_ds != 64'd0)) ||
    (lsu_dcache_bypass_hit_q && lsu_tc_refill_own &&
     (lsu_dcache_bypass_data_q != 64'd0)) ||
    (lsu_dcache_hit_own_q &&
     (lsu_tc_paddr_q[63:5] == lsu_dcache_hit_own_line_q[63:5]));

wire [63:0] lsu_tc_dword = lsu_tc_rdata_raw;

wire [2:0]  lsu_tc_byte_sel = lsu_tc_vaddr_q[2:0];

wire [63:0] lsu_tc_sign_extended =
    lsu_field_extract(lsu_tc_dword, lsu_tc_byte_sel, lsu_tc_size_q,
                      lsu_tc_signed_q, lsu_tc_endian_be_q);

wire [63:0] ldl_merged =
    lsu_unalign_merge(lsu_tc_dword, lsu_tc_vaddr_q[2:0], lsu_tc_rtdata_q,
                      2'd0, lsu_tc_endian_be_q);
wire [63:0] ldr_merged =
    lsu_unalign_merge(lsu_tc_dword, lsu_tc_vaddr_q[2:0], lsu_tc_rtdata_q,
                      2'd1, lsu_tc_endian_be_q);
wire [63:0] lwl_merged =
    lsu_unalign_merge(lsu_tc_dword, lsu_tc_vaddr_q[2:0], lsu_tc_rtdata_q,
                      2'd2, lsu_tc_endian_be_q);
wire [63:0] lwr_merged =
    lsu_unalign_merge(lsu_tc_dword, lsu_tc_vaddr_q[2:0], lsu_tc_rtdata_q,
                      2'd3, lsu_tc_endian_be_q);

wire [63:0] lsu_tc_load_data_final = lsu_tc_is_ldl_q ? ldl_merged :
                                      lsu_tc_is_ldr_q ? ldr_merged :
                                      lsu_tc_is_lwl_q ? lwl_merged :
                                      lsu_tc_is_lwr_q ? lwr_merged :
                                      lsu_tc_sign_extended;

wire [63:0] lsu_tc_rdata_d               = lsu_tc_is_load_q ? lsu_tc_load_data_final : 64'd0;
wire [63:0] lsu_tc_vaddr_d               = lsu_ds_vaddr_q;
wire [63:0] lsu_tc_pc_d                  = lsu_ds_pc_q;
wire [63:0] lsu_tc_paddr_d               = lsu_ds_paddr_q;
wire [4:0]  lsu_tc_rt_d                 = lsu_ds_rt_q;

wire        lsu_tc_is_load_d             = lsu_ds_is_load_q;
wire        lsu_tc_is_fpu_ld_d           = lsu_ds_is_fpu_ld_q;
wire        lsu_tc_is_store_d            = lsu_ds_we_q && sc_store_ok_ds;
wire        lsu_tc_is_store_req_d        = lsu_ds_we_q;
wire [1:0]  lsu_tc_size_d                = lsu_ds_size_q;
wire        lsu_tc_signed_d              = lsu_ds_signed_q;
wire        lsu_tc_endian_be_d           = lsu_ds_endian_be_q;
wire        lsu_tc_swap_en_d             = lsu_ds_swap_en_q;
wire [63:0] lsu_tc_watchlo_d             = lsu_ds_watchlo_q;
wire [31:0] lsu_tc_watchhi_d             = lsu_ds_watchhi_q;
wire        lsu_tc_tlb_dirty_d           = lsu_ds_tlb_dirty_q;
        wire        lsu_tc_tlb_hit_d             = lsu_ds_tlb_hit_q;
        wire        lsu_tc_tlb_invalid_d          = lsu_ds_tlb_invalid_q;
wire        lsu_tc_tlb_bypass_d           = lsu_ds_tlb_bypass_q;
wire        lsu_tc_dcache_bypass_d       = lsu_ds_dcache_bypass_q;
wire        lsu_tc_dcache_hit_d          = dcache_hit_tc;
wire        lsu_tc_dcache_refill_done_d  = dcache_refill_done_tc;
wire        lsu_tc_dcache_bypass_rvalid_d= dcache_bypass_rvalid_ds;
wire        lsu_tc_dcache_bypass_wack_d  = dcache_bypass_wack_tc;
wire        lsu_tc_dcache_vced_err_d     = dcache_vced_err_tc;
wire        lsu_tc_bus_err_d             = bus_err_d_tc;
wire        lsu_tc_is_ldl_d              = lsu_ds_is_ldl_q;
wire        lsu_tc_is_ldr_d              = lsu_ds_is_ldr_q;
wire        lsu_tc_is_sdl_d              = lsu_ds_is_sdl_q;
wire        lsu_tc_is_sdr_d              = lsu_ds_is_sdr_q;
wire        lsu_tc_is_lwl_d              = lsu_ds_is_lwl_q;
wire        lsu_tc_is_lwr_d              = lsu_ds_is_lwr_q;
wire        lsu_tc_is_swl_d              = lsu_ds_is_swl_q;
wire        lsu_tc_is_swr_d              = lsu_ds_is_swr_q;
wire [63:0] lsu_tc_rtdata_d              = lsu_ds_rtdata_q;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        lsu_tc_rdata_q <= 64'd0;
        lsu_tc_vaddr_q <= 64'd0;
        lsu_tc_pc_q <= 64'd0;
        lsu_tc_paddr_q <= 64'd0;
        lsu_tc_rt_q <= 5'd0;
        lsu_tc_is_load_q <= 1'b0;
        lsu_tc_is_fpu_ld_q <= 1'b0;
        lsu_tc_is_store_q <= 1'b0;
        lsu_tc_is_store_req_q <= 1'b0;
        lsu_tc_size_q <= 2'd0;
        lsu_load_data_captured_q       <= 1'b0;
        lsu_load_data_captured_vaddr_q <= 64'd0;
        lsu_tc_rdata_raw_captured_q    <= 64'd0;
        lsu_tc_signed_q <= 1'b0;
        lsu_tc_endian_be_q <= 1'b0;
        lsu_tc_swap_en_q <= 1'b0;
        lsu_tc_watchlo_q <= 64'd0;
        lsu_tc_watchhi_q <= 32'd0;
        lsu_tc_tlb_dirty_q <= 1'b0;
        lsu_tc_tlb_hit_q <= 1'b0;
        lsu_tc_tlb_invalid_q <= 1'b0;
        lsu_tc_tlb_bypass_q <= 1'b1;
        lsu_tc_dcache_bypass_q <= 1'b0;
        lsu_tc_dcache_hit_q <= 1'b0;
        lsu_tc_dcache_refill_done_q <= 1'b0;
        lsu_tc_dcache_bypass_rvalid_q <= 1'b0;
        lsu_tc_dcache_bypass_wack_q <= 1'b0;
        lsu_tc_dcache_vced_err_q <= 1'b0;
        lsu_tc_bus_err_q <= 1'b0;
        lsu_tc_addr_misaligned_q <= 1'b0;
        lsu_tc_xkbad_q           <= 1'b0;
        lsu_tc_mod_raw_q         <= 1'b0;
        lsu_tc_watch_raw_q       <= 1'b0;
        lsu_tc_is_ldl_q          <= 1'b0;
        lsu_tc_is_ldr_q          <= 1'b0;
        lsu_tc_is_sdl_q          <= 1'b0;
        lsu_tc_is_sdr_q          <= 1'b0;
        lsu_tc_is_lwl_q          <= 1'b0;
        lsu_tc_is_lwr_q          <= 1'b0;
        lsu_tc_is_swl_q          <= 1'b0;
        lsu_tc_is_swr_q          <= 1'b0;
        lsu_tc_rtdata_q          <= 64'd0;
        lsu_tc_wstrb_q           <= 8'd0;
    end else if (pipe_flush_tc) begin

        lsu_tc_tlb_bypass_q    <= 1'b1;
        lsu_tc_tlb_hit_q       <= 1'b0;
        lsu_tc_tlb_invalid_q   <= 1'b0;
        lsu_tc_is_load_q       <= 1'b0;
        lsu_tc_is_fpu_ld_q     <= 1'b0;
        lsu_tc_is_store_q      <= 1'b0;
        lsu_tc_is_store_req_q  <= 1'b0;
        lsu_tc_dcache_bypass_q <= 1'b1;
        lsu_load_data_captured_q       <= 1'b0;
        lsu_load_data_captured_vaddr_q <= 64'd0;
        lsu_tc_rdata_raw_captured_q    <= 64'd0;

        lsu_tc_rdata_q <= 64'd0;

        lsu_tc_addr_misaligned_q <= 1'b0;
        lsu_tc_xkbad_q           <= 1'b0;
        lsu_tc_mod_raw_q         <= 1'b0;
        lsu_tc_watch_raw_q       <= 1'b0;
    end else if ((bus_rvalid_ds || dcache_bypass_rvalid_ds) && pipe_stall_tc) begin

        lsu_tc_rdata_q <= lsu_tc_is_load_q ? lsu_tc_load_data_final : 64'd0;
        lsu_load_data_captured_q       <= 1'b0;
        lsu_load_data_captured_vaddr_q <= 64'd0;
        lsu_tc_rdata_raw_captured_q    <= 64'd0;
    end else if (!pipe_flush_tc && !pipe_stall_tc && !pipe_stall_ds) begin

        if (lsu_load_data_captured_q && lsu_tc_is_load_q &&
            (lsu_tc_vaddr_q == lsu_load_data_captured_vaddr_q))
            lsu_tc_rdata_raw_captured_q <= lsu_tc_rdata_raw_captured_q;
        else if (lsu_tc_is_load_q &&
                 (lsu_tc_refill_own || lsu_dcache_hit_own_q) &&
                 lsu_tc_capture_own_event) begin

            lsu_tc_rdata_raw_captured_q    <= lsu_tc_capture_data;
            lsu_load_data_captured_q       <= 1'b1;
            lsu_load_data_captured_vaddr_q <= lsu_tc_vaddr_q;
        end else begin
            lsu_tc_rdata_raw_captured_q    <= 64'd0;
            lsu_load_data_captured_q       <= 1'b0;
            lsu_load_data_captured_vaddr_q <= 64'd0;
        end
        lsu_tc_rdata_q <= lsu_tc_rdata_d;
        lsu_tc_vaddr_q <= lsu_tc_vaddr_d;
        lsu_tc_pc_q <= lsu_tc_pc_d;
        lsu_tc_paddr_q <= lsu_tc_paddr_d;
        lsu_tc_rt_q <= lsu_tc_rt_d;
        lsu_tc_is_load_q <= lsu_tc_is_load_d;
        lsu_tc_is_fpu_ld_q <= lsu_tc_is_fpu_ld_d;
        lsu_tc_is_store_q <= lsu_tc_is_store_d;
        lsu_tc_is_store_req_q <= lsu_tc_is_store_req_d;
        lsu_tc_size_q <= lsu_tc_size_d;
        lsu_tc_signed_q <= lsu_tc_signed_d;
        lsu_tc_endian_be_q <= lsu_tc_endian_be_d;
        lsu_tc_swap_en_q <= lsu_tc_swap_en_d;
        lsu_tc_watchlo_q <= lsu_tc_watchlo_d;
        lsu_tc_watchhi_q <= lsu_tc_watchhi_d;
        lsu_tc_tlb_dirty_q <= lsu_tc_tlb_dirty_d;
        lsu_tc_tlb_hit_q <= lsu_tc_tlb_hit_d;
        lsu_tc_tlb_invalid_q <= lsu_tc_tlb_invalid_d;
        lsu_tc_tlb_bypass_q <= lsu_tc_tlb_bypass_d;
        lsu_tc_dcache_bypass_q <= lsu_tc_dcache_bypass_d;
        lsu_tc_dcache_hit_q <= lsu_tc_dcache_hit_d;
        lsu_tc_dcache_refill_done_q <= lsu_tc_dcache_refill_done_d;
        lsu_tc_dcache_bypass_rvalid_q <= lsu_tc_dcache_bypass_rvalid_d;
        lsu_tc_dcache_bypass_wack_q <= lsu_tc_dcache_bypass_wack_d;
        lsu_tc_dcache_vced_err_q <= lsu_tc_dcache_vced_err_d;
        lsu_tc_bus_err_q <= lsu_tc_bus_err_d;
        lsu_tc_addr_misaligned_q <= !pipe_stall_tc ? lsu_tc_addr_misaligned_d : lsu_tc_addr_misaligned_q;
        lsu_tc_xkbad_q           <= !pipe_stall_tc ? lsu_tc_xkbad_d           : lsu_tc_xkbad_q;
        lsu_tc_mod_raw_q         <= !pipe_stall_tc ? lsu_tc_mod_raw_d         : lsu_tc_mod_raw_q;
        lsu_tc_watch_raw_q       <= !pipe_stall_tc ? lsu_tc_watch_raw_d       : lsu_tc_watch_raw_q;
        lsu_tc_is_ldl_q          <= !pipe_flush_tc && !pipe_stall_tc ? lsu_tc_is_ldl_d          : lsu_tc_is_ldl_q;
        lsu_tc_is_ldr_q          <= !pipe_flush_tc && !pipe_stall_tc ? lsu_tc_is_ldr_d          : lsu_tc_is_ldr_q;
        lsu_tc_is_sdl_q          <= !pipe_flush_tc && !pipe_stall_tc ? lsu_tc_is_sdl_d          : lsu_tc_is_sdl_q;
        lsu_tc_is_sdr_q          <= !pipe_flush_tc && !pipe_stall_tc ? lsu_tc_is_sdr_d          : lsu_tc_is_sdr_q;
        lsu_tc_is_lwl_q          <= !pipe_flush_tc && !pipe_stall_tc ? lsu_tc_is_lwl_d          : lsu_tc_is_lwl_q;
        lsu_tc_is_lwr_q          <= !pipe_flush_tc && !pipe_stall_tc ? lsu_tc_is_lwr_d          : lsu_tc_is_lwr_q;
        lsu_tc_is_swl_q          <= !pipe_flush_tc && !pipe_stall_tc ? lsu_tc_is_swl_d          : lsu_tc_is_swl_q;
        lsu_tc_is_swr_q          <= !pipe_flush_tc && !pipe_stall_tc ? lsu_tc_is_swr_d          : lsu_tc_is_swr_q;
        lsu_tc_rtdata_q          <= !pipe_flush_tc && !pipe_stall_tc ? lsu_tc_rtdata_d          : lsu_tc_rtdata_q;
        lsu_tc_wstrb_q           <= !pipe_flush_tc && !pipe_stall_tc ? lsu_ds_wstrb_q           : lsu_tc_wstrb_q;
    end else if (!pipe_flush_tc && !pipe_stall_tc) begin

        lsu_tc_rdata_q <= 64'd0;
        lsu_tc_vaddr_q <= 64'd0;
        lsu_tc_pc_q <= 64'd0;
        lsu_tc_paddr_q <= 64'd0;
        lsu_tc_rt_q <= 5'd0;
        lsu_tc_is_load_q <= 1'b0;
        lsu_tc_is_fpu_ld_q <= 1'b0;
        lsu_tc_is_store_q <= 1'b0;
        lsu_tc_is_store_req_q <= 1'b0;
        lsu_tc_size_q <= 2'd0;
        lsu_load_data_captured_q <= 1'b0;
        lsu_load_data_captured_vaddr_q <= 64'd0;
        lsu_tc_rdata_raw_captured_q <= 64'd0;
        lsu_tc_signed_q <= 1'b0;
        lsu_tc_endian_be_q <= 1'b0;
        lsu_tc_swap_en_q <= 1'b0;
        lsu_tc_watchlo_q <= 64'd0;
        lsu_tc_watchhi_q <= 32'd0;
        lsu_tc_tlb_dirty_q <= 1'b0;
        lsu_tc_tlb_hit_q <= 1'b0;
        lsu_tc_tlb_invalid_q <= 1'b0;
        lsu_tc_tlb_bypass_q <= 1'b1;
        lsu_tc_dcache_bypass_q <= 1'b1;
        lsu_tc_dcache_hit_q <= 1'b0;
        lsu_tc_dcache_refill_done_q <= 1'b0;
        lsu_tc_dcache_bypass_rvalid_q <= 1'b0;
        lsu_tc_dcache_bypass_wack_q <= 1'b0;
        lsu_tc_dcache_vced_err_q <= 1'b0;
        lsu_tc_bus_err_q <= 1'b0;
        lsu_tc_addr_misaligned_q <= 1'b0;
        lsu_tc_xkbad_q <= 1'b0;
        lsu_tc_mod_raw_q <= 1'b0;
        lsu_tc_watch_raw_q <= 1'b0;
        lsu_tc_is_ldl_q <= 1'b0;
        lsu_tc_is_ldr_q <= 1'b0;
        lsu_tc_is_sdl_q <= 1'b0;
        lsu_tc_is_sdr_q <= 1'b0;
        lsu_tc_is_lwl_q <= 1'b0;
        lsu_tc_is_lwr_q <= 1'b0;
        lsu_tc_is_swl_q <= 1'b0;
        lsu_tc_is_swr_q <= 1'b0;
        lsu_tc_rtdata_q <= 64'd0;
        lsu_tc_wstrb_q <= 8'd0;
    end
end

wire [63:0] lsu_tc_watch_addr = {lsu_tc_watchhi_q[27:0], lsu_tc_watchlo_q[35:0]};
wire lsu_tc_watch_match = (lsu_tc_vaddr_q == lsu_tc_watch_addr);

assign lsu_addr_misaligned_tc = lsu_tc_addr_misaligned_q;
assign lsu_addr_xkbad_tc      = lsu_tc_xkbad_q;
assign lsu_mod_raw_tc         = lsu_tc_mod_raw_q;
assign lsu_watch_raw_tc       = lsu_tc_watch_raw_q;
assign lsu_vced_raw_tc        = dcache_vced_err_tc;
assign lsu_dbe_raw_tc         = bus_err_d_tc;

assign lsu_tlb_raw_tc = !lsu_tc_tlb_bypass_q &&
    !lsu_tc_tlb_hit_q &&
    (lsu_tc_is_load_q || lsu_tc_is_store_req_q);

assign lsu_tlb_invalid_raw_tc = !lsu_tc_tlb_bypass_q &&
    lsu_tc_tlb_invalid_q &&
    (lsu_tc_is_load_q || lsu_tc_is_store_req_q);
assign lsu_store_tc    = lsu_tc_is_store_q;
assign lsu_store_req_tc = lsu_tc_is_store_req_q;
assign lsu_badvaddr_tc = lsu_tc_vaddr_q;
assign lsu_pc_tc       = lsu_tc_pc_q;
assign lsu_pc_ds       = lsu_ds_pc_q;

wire lsu_store_no_error = !(lsu_tc_bus_err_q || lsu_tc_dcache_vced_err_q);

assign lsu_load_data_tc     = (lsu_tc_is_load_q && !pipe_stall_tc) ?
                              lsu_tc_load_data_final : lsu_tc_rdata_q;
assign lsu_rt_tc           = lsu_tc_rt_q;
assign lsu_load_tc         = lsu_tc_is_load_q;
assign lsu_fpu_load_tc     = lsu_tc_is_load_q && lsu_tc_is_fpu_ld_q;
assign lsu_fpu_load_dbl_tc = lsu_tc_is_fpu_ld_q && (lsu_tc_size_q == 2'd3);
wire lsu_store_done_tc;
assign lsu_store_done_tc   =
    lsu_tc_is_store_q &&
    ((lsu_tc_dcache_hit_q && lsu_store_no_error) ||
     (lsu_tc_dcache_bypass_wack_q && lsu_store_no_error));

assign lsu_dcache_bypass_df = lsu_ds_dcache_bypass_q;
assign lsu_dcache_addr_ds   = lsu_ds_vaddr_q;
assign lsu_ds_tlb_hit_out   = lsu_ds_tlb_hit_q;
assign lsu_ds_paddr_out     = lsu_ds_paddr_q;
assign lsu_dcache_port_busy = lsu_dcache_port_busy_q;

assign lsu_ds_store_allow   = !(lsu_ds_mod_raw_q && !lsu_ds_tlb_bypass_q);

assign lsu_lladdr_tc        = lsu_tc_paddr_q;
assign lsu_tlb_bypass_df    = lsu_df_tlb_bypass_q;
assign lsu_tlb_bypass_tc    = lsu_tc_tlb_bypass_q;

assign lsu_tc_store_wdata  = lsu_tc_wdata_normal;
assign lsu_tc_store_wstrb  = lsu_tc_wstrb_q;
assign lsu_tc_store_valid  = lsu_tc_is_store_q &&
                             (lsu_tc_tlb_bypass_q || lsu_tc_tlb_hit_q) &&
                             !lsu_tc_dcache_bypass_q;

assign lsu_flushreq_df = 1'b0;

assign lsu_stallreq_df = lsu_df_is_store_q && bus_lsu_store_stall_ds;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        lsu_dcache_hit_resolved_q <= 1'b0;
        lsu_dcache_bypass_data_q  <= 64'd0;
        lsu_dcache_bypass_hit_q   <= 1'b0;
        lsu_dcache_hit_data_q     <= 64'd0;
        lsu_dcache_hit_own_q      <= 1'b0;
        lsu_dcache_hit_own_line_q <= 64'd0;
    end else if (dcache_hit_tc || dcache_refill_done_tc || dcache_bypass_rvalid_ds || dcache_bypass_wack_tc) begin

        if (dcache_hit_tc) begin
            lsu_dcache_hit_data_q <= dcache_data_ds;
        end

        if (dcache_hit_tc && lsu_tc_refill_own) begin
            lsu_dcache_hit_own_q      <= 1'b1;
            lsu_dcache_hit_own_line_q <= {5'd0, lsu_tc_paddr_q[63:5]};
        end

        else if (dcache_hit_tc && lsu_tc_is_load_q &&
                 !lsu_tc_dcache_bypass_q &&
                 (lsu_tc_paddr_q[63:5] == lsu_ds_paddr_q[63:5])) begin
            lsu_dcache_hit_own_q      <= 1'b1;
            lsu_dcache_hit_own_line_q <= {5'd0, lsu_tc_paddr_q[63:5]};
        end

        if (!pipe_flush_tc && !pipe_stall_tc) begin
            lsu_dcache_bypass_hit_q   <= 1'b0;
        end
        if (dcache_bypass_rvalid_ds && lsu_tc_refill_own) begin
            lsu_dcache_bypass_data_q <= dcache_bypass_rdata_ds;
            lsu_dcache_bypass_hit_q  <= 1'b1;
        end

        if (((dcache_refill_done_tc && lsu_tc_refill_own) ||
             (dcache_bypass_rvalid_ds && lsu_tc_refill_own) ||
             (dcache_hit_tc && (lsu_tc_paddr_q[63:5] == lsu_ds_paddr_q[63:5])) ||
             dcache_bypass_wack_tc))
            lsu_dcache_hit_resolved_q <= 1'b1;
    end else if (!pipe_flush_tc && !pipe_stall_tc) begin
        lsu_dcache_hit_resolved_q <= 1'b0;
        lsu_dcache_bypass_hit_q   <= 1'b0;

    end
end

wire [63:0] dcache_fresh_hit_fwd =
    store_fwd_match ?
        ((store_fwd_merge_mask & store_fwd_merge_data) |
         (~store_fwd_merge_mask & dcache_data_ds)) :
        dcache_data_ds;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        lsu_tc_hit_data_vld_q <= 1'b0;
        lsu_tc_hit_line_q     <= 64'd0;
        lsu_tc_hit_data_q     <= 64'd0;
    end else if (dcache_hit_tc && lsu_tc_is_load_q &&
                 !lsu_tc_dcache_bypass_q &&
                 (lsu_tc_paddr_q[63:5] == lsu_ds_paddr_q[63:5])) begin
        lsu_tc_hit_data_vld_q <= 1'b1;
        lsu_tc_hit_line_q     <= {3'd0, lsu_tc_paddr_q[63:3]};
        lsu_tc_hit_data_q     <= dcache_fresh_hit_fwd;
    end else if (lsu_load_data_captured_q || !lsu_tc_is_load_q) begin
        lsu_tc_hit_data_vld_q <= 1'b0;
    end
end

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        lsu_ds_dcache_hit_q <= 1'b0;
    end else if (pipe_flush_ds) begin
        lsu_ds_dcache_hit_q <= 1'b0;
    end else if (!pipe_stall_ds) begin
        lsu_ds_dcache_hit_q <= dcache_hit_tc;
    end
end

 assign lsu_stallreq_tc =
     rst_n &&
     (bus_lsu_store_stall_ds ||
      ((lsu_tc_is_load_q || lsu_tc_is_store_q) &&
       ~lsu_tc_xkbad_q &&

       (lsu_tc_tlb_bypass_q || lsu_tc_tlb_hit_q) &&
       (~lsu_tc_dcache_bypass_q ?
           (~lsu_ds_dcache_hit_q && ~lsu_dcache_hit_resolved_q) :
           ((lsu_tc_is_load_q  && ~lsu_tc_bus_rdata_ok && ~lsu_dcache_hit_resolved_q) ||
            (lsu_tc_is_store_q && ~lsu_tc_bus_wack_q && ~lsu_dcache_hit_resolved_q)))));

reg [63:0] alu_result_df;
reg [4:0]  alu_rd_df;
reg        alu_regwrite_df;
reg        alu_reexec_df;
reg [7:0]  alu_inst_tag_df;

reg [7:0]  alu_inst_tag_ex_prev_q;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) alu_inst_tag_ex_prev_q <= 8'd0;
    else        alu_inst_tag_ex_prev_q <= alu_inst_tag_ex;
end

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        alu_result_df   <= 64'd0;
        alu_rd_df      <= 5'd0;
        alu_regwrite_df <= 1'b0;
        alu_reexec_df   <= 1'b0;
        alu_inst_tag_df <= 8'd0;

    end else if (pipe_flush_df) begin
        alu_result_df   <= 64'd0;
        alu_rd_df      <= 5'd0;
        alu_regwrite_df <= 1'b0;
        alu_reexec_df   <= 1'b0;
        alu_inst_tag_df <= 8'd0;
    end else if (!pipe_stall_df && pipe_adel_hold_ex) begin

        alu_result_df   <= 64'd0;
        alu_rd_df      <= 5'd0;
        alu_regwrite_df <= 1'b0;
        alu_reexec_df   <= 1'b0;
        alu_inst_tag_df <= 8'd0;
    end else if (!pipe_stall_df &&
                 (!alu_reexec_ex || (alu_inst_tag_ex != alu_inst_tag_ex_prev_q))) begin
        alu_result_df   <= alu_result_ex;
        alu_rd_df      <= alu_rd_ex;
        alu_regwrite_df <= alu_regwrite_ex;
        alu_reexec_df   <= alu_reexec_ex;
        alu_inst_tag_df <= alu_inst_tag_ex;
    end
end

reg [63:0] mdu_lo_df;
reg [63:0] mdu_hi_df;
reg [4:0]  mdu_rd_df;
reg        mdu_regwrite_df;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        mdu_lo_df      <= 64'd0;
        mdu_hi_df      <= 64'd0;
        mdu_rd_df      <= 5'd0;
        mdu_regwrite_df <= 1'b0;

    end else if (pipe_flush_df) begin
        mdu_lo_df      <= 64'd0;
        mdu_hi_df      <= 64'd0;
        mdu_rd_df      <= 5'd0;
        mdu_regwrite_df <= 1'b0;
    end else if (!pipe_flush_df && !pipe_stall_df && pipe_adel_hold_ex) begin

        mdu_lo_df      <= 64'd0;
        mdu_hi_df      <= 64'd0;
        mdu_rd_df      <= 5'd0;
        mdu_regwrite_df <= 1'b0;
    end else if (!pipe_flush_df && !pipe_stall_df && !alu_reexec_ex) begin
        mdu_lo_df      <= mdu_wb_result_ex;
        mdu_hi_df      <= 64'd0;
        mdu_rd_df      <= mdu_wb_rd_ex;
        mdu_regwrite_df <= mdu_wb_regwrite_ex;
    end
end

reg [63:0] alu_result_ds;
reg [4:0]  alu_rd_ds;
reg        alu_regwrite_ds;
reg        alu_reexec_ds;
reg [7:0]  alu_inst_tag_ds;

reg [7:0]  alu_inst_tag_df_prev_q;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) alu_inst_tag_df_prev_q <= 8'd0;
    else        alu_inst_tag_df_prev_q <= alu_inst_tag_df;
end

reg [63:0] mdu_lo_ds;
reg [63:0] mdu_hi_ds;
reg [4:0]  mdu_rd_ds;
reg        mdu_regwrite_ds;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        alu_result_ds   <= 64'd0;
        alu_rd_ds       <= 5'd0;
        alu_regwrite_ds <= 1'b0;
        alu_reexec_ds   <= 1'b0;
        alu_inst_tag_ds <= 8'd0;
        mdu_lo_ds       <= 64'd0;
        mdu_hi_ds       <= 64'd0;
        mdu_rd_ds       <= 5'd0;
        mdu_regwrite_ds <= 1'b0;

    end else if (pipe_flush_ds) begin
        alu_result_ds   <= 64'd0;
        alu_rd_ds       <= 5'd0;
        alu_regwrite_ds <= 1'b0;
        alu_reexec_ds   <= 1'b0;
        alu_inst_tag_ds <= 8'd0;
        mdu_lo_ds       <= 64'd0;
        mdu_hi_ds       <= 64'd0;
        mdu_rd_ds       <= 5'd0;
        mdu_regwrite_ds <= 1'b0;
    end else if (!pipe_stall_ds && !pipe_flush_ds &&
                 (!alu_reexec_df || (alu_inst_tag_df != alu_inst_tag_df_prev_q))) begin
        alu_result_ds   <= alu_result_df;
        alu_rd_ds       <= alu_rd_df;
        alu_regwrite_ds <= alu_regwrite_df;
        alu_reexec_ds   <= alu_reexec_df;
        alu_inst_tag_ds <= alu_inst_tag_df;
        mdu_lo_ds       <= mdu_lo_df;
        mdu_hi_ds       <= mdu_hi_df;
        mdu_rd_ds       <= mdu_rd_df;
        mdu_regwrite_ds <= mdu_regwrite_df;
    end
end

reg [63:0] alu_result_tc;
reg [4:0]  alu_rd_tc;
reg        alu_regwrite_tc;
reg        alu_reexec_tc;
reg [7:0]  alu_inst_tag_tc;
reg [7:0]  alu_inst_tag_tc_prev_q;

reg [63:0] mdu_lo_tc;
reg [63:0] mdu_hi_tc;
reg [4:0]  mdu_rd_tc;
reg        mdu_regwrite_tc;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        alu_result_tc   <= 64'd0;
        alu_rd_tc       <= 5'd0;
        alu_regwrite_tc <= 1'b0;
        alu_reexec_tc   <= 1'b0;
        alu_inst_tag_tc <= 8'd0;
        alu_inst_tag_tc_prev_q <= 8'd0;
        mdu_lo_tc       <= 64'd0;
        mdu_hi_tc       <= 64'd0;
        mdu_rd_tc       <= 5'd0;
        mdu_regwrite_tc <= 1'b0;

    end else if (pipe_flush_tc) begin
        alu_result_tc   <= 64'd0;
        alu_rd_tc       <= 5'd0;
        alu_regwrite_tc <= 1'b0;
        alu_reexec_tc   <= 1'b0;
        alu_inst_tag_tc <= 8'd0;
        alu_inst_tag_tc_prev_q <= 8'd0;
        mdu_lo_tc       <= 64'd0;
        mdu_hi_tc       <= 64'd0;
        mdu_rd_tc       <= 5'd0;
        mdu_regwrite_tc <= 1'b0;
    end else begin
        alu_inst_tag_tc_prev_q <= alu_inst_tag_tc;
        if (!pipe_stall_tc && !pipe_flush_tc && !pipe_stall_ds) begin
            alu_result_tc   <= alu_result_ds;
            alu_rd_tc       <= alu_rd_ds;
            alu_regwrite_tc <= alu_regwrite_ds;
            alu_reexec_tc   <= alu_reexec_ds;
            alu_inst_tag_tc <= alu_inst_tag_ds;
            mdu_lo_tc       <= mdu_lo_ds;
            mdu_hi_tc       <= mdu_hi_ds;
            mdu_rd_tc       <= mdu_rd_ds;
            mdu_regwrite_tc <= mdu_regwrite_ds;
        end else if (!pipe_stall_tc && !pipe_flush_tc) begin

            alu_regwrite_tc <= 1'b0;
            alu_reexec_tc   <= 1'b0;
            mdu_regwrite_tc <= 1'b0;
        end
    end
end

assign lsu_alu_result_tc   = alu_result_tc;
assign lsu_alu_rd_tc       = alu_rd_tc;
assign lsu_tc_reexec       = alu_reexec_tc;
assign lsu_alu_regwrite_tc = alu_regwrite_tc &&
    !lsu_tc_is_load_q && !lsu_tc_is_store_q &&
    (!alu_reexec_tc || (alu_inst_tag_tc != alu_inst_tag_tc_prev_q));

assign lsu_mdu_lo_tc       = mdu_lo_tc;
assign lsu_mdu_hi_tc       = mdu_hi_tc;
assign lsu_mdu_rd_tc       = mdu_rd_tc;
assign lsu_mdu_regwrite_tc = mdu_regwrite_tc && !lsu_tc_is_load_q && !lsu_tc_is_store_q;

assign lsu_tc_still_waiting =
    lsu_tc_is_load_q &&
    (lsu_tc_tlb_bypass_q || lsu_tc_tlb_hit_q) &&
    !lsu_tc_bus_rdata_match;

assign lsu_tc_load_pending =
    lsu_tc_still_waiting &&
    lsu_tc_dcache_bypass_q &&
    !lsu_dcache_hit_resolved_q;

assign lsu_tc_load_addr = lsu_tc_paddr_q;

assign lsu_tc_load_size = {1'b0, lsu_tc_size_q};

endmodule
