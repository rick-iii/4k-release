// ============================================================================
// RICK-III 4k Processor Release
// RELEASE   : 0.1 (Pre-release)
// SOURCE    : rtl/core/tlb.v
// ============================================================================
`timescale 1ns / 1ps

module tlb (
    input  wire                     clk,
    input  wire                     rst_n,

    input  wire [63:0]              ifu_pc_if,
    input  wire [7:0]               tlb_asid_if,
    input  wire                     ifu_tlb_bypass_if,

    input  wire [63:0]              alu_addr_ex,
    input  wire [7:0]               tlb_asid_df,
    input  wire                     lsu_tlb_bypass_df,

    input  wire                     cacheop_lookup_df,
    input  wire [63:0]              cacheop_va_df,

    input  wire                     cacheop_bypass_df,

    input  wire [63:0]              cp0_entryhi_wr,
    input  wire [63:0]              cp0_entrylo0_wr,
    input  wire [63:0]              cp0_entrylo1_wr,
    input  wire [63:0]              cp0_entryhi_rf,
    input  wire [63:0]              cp0_entrylo0_rf,
    input  wire [63:0]              cp0_entrylo1_rf,
    input  wire [5:0]               cp0_index_rf,
    input  wire                     tlbwr_en,
    input  wire                     tlbwi_en,
    input  wire [5:0]               tlbwr_index,

    input  wire                     tlb_read_en,
    input  wire [5:0]               tlb_read_index,

    input  wire                     tlb_probe_en,
    input  wire [63:0]              tlb_probe_vaddr,
    input  wire [7:0]               tlb_probe_asid,

    input  wire [11:0]              tlb_pagemask,

    output wire [63:0]              tlb_paddr_if,
    output wire                     tlb_hit_if,
    output wire                     tlb_miss_if,
    output wire                     tlb_invalid_if,
    output wire [63:0]              tlb_paddr_bypass_if,
    output wire                     tlb_hit_bypass_if,
    output wire                     tlb_dirty_if,
    output wire [2:0]               tlb_c_if,

    output wire [63:0]              tlb_paddr_df,
    output wire                     tlb_hit_df,
    output wire                     tlb_miss_df,
    output wire                     tlb_invalid_df,
    output wire [63:0]              tlb_paddr_bypass_df,
    output wire                     tlb_hit_bypass_df,

    output wire [63:0]              tlb_paddr_df_raw_o,
    output wire                     tlb_hit_df_raw_o,
    output wire                     tlb_dirty_df,
    output wire [2:0]               tlb_c_df,

    output wire [63:0]              tlb_read_entryhi,
    output wire [63:0]              tlb_read_entrylo0,
    output wire [63:0]              tlb_read_entrylo1,
    output wire [11:0]              tlb_read_pagemask,

    output wire                     tlb_probe_hit,
    output wire [5:0]               tlb_probe_index
);

wire        tlb_write_en_combined = tlbwr_en | tlbwi_en;
wire [5:0]  tlb_write_index_mux   = tlbwr_en ? tlbwr_index : cp0_index_rf;

wire tlb_hit_if_raw, tlb_hit_df_raw;
wire tlb_invalid_if_raw, tlb_invalid_df_raw;
wire [63:0] tlb_paddr_if_raw, tlb_paddr_df_raw;
wire tlb_dirty_if_raw, tlb_dirty_df_raw;
wire [2:0] tlb_c_if_raw, tlb_c_df_raw;

tlb_48_entry u_tlb_if (
    .clk           (clk),
    .tlb_write_en  (tlb_write_en_combined),
    .tlb_index     (tlb_write_index_mux),
    .tlb_entryhi   (cp0_entryhi_wr),
    .tlb_entrylo0  (cp0_entrylo0_wr),
    .tlb_entrylo1  (cp0_entrylo1_wr),
    .tlb_vaddr     (ifu_pc_if),
    .tlb_asid      (tlb_asid_if),
    .tlb_bypass    (ifu_tlb_bypass_if),
    .tlb_probe_mode(1'b0),
    .tlb_pagemask   (tlb_pagemask),
    .tlb_read_en   (tlb_read_en),
    .tlb_read_index(tlb_read_index),
    .tlb_hit       (tlb_hit_if_raw),
    .tlb_invalid   (tlb_invalid_if_raw),
    .tlb_paddr     (tlb_paddr_if_raw),
    .tlb_dirty     (tlb_dirty_if_raw),
    .tlb_global    (),
    .tlb_c         (tlb_c_if_raw),
    .tlb_hit_vec   (),
    .tlb_hit_index (),
    .tlb_read_entryhi (tlb_read_entryhi),
    .tlb_read_entrylo0(tlb_read_entrylo0),
    .tlb_read_entrylo1(tlb_read_entrylo1),
    .tlb_read_pagemask(tlb_read_pagemask)
);

wire [63:0] tlb_df_vaddr = cacheop_lookup_df ? cacheop_va_df : alu_addr_ex;
wire        tlb_df_bypass = cacheop_lookup_df ? cacheop_bypass_df : lsu_tlb_bypass_df;
tlb_48_entry u_tlb_df (
    .clk           (clk),
    .tlb_write_en  (tlb_write_en_combined),
    .tlb_index     (tlb_write_index_mux),
    .tlb_entryhi   (cp0_entryhi_wr),
    .tlb_entrylo0  (cp0_entrylo0_wr),
    .tlb_entrylo1  (cp0_entrylo1_wr),
    .tlb_vaddr     (tlb_df_vaddr),
    .tlb_asid      (tlb_asid_df),
    .tlb_bypass    (tlb_df_bypass),
    .tlb_probe_mode(1'b0),
    .tlb_pagemask   (tlb_pagemask),
    .tlb_read_en   (1'b0),
    .tlb_read_index(6'd0),
    .tlb_hit       (tlb_hit_df_raw),
    .tlb_invalid   (tlb_invalid_df_raw),
    .tlb_paddr     (tlb_paddr_df_raw),
    .tlb_dirty     (tlb_dirty_df_raw),
    .tlb_global    (),
    .tlb_c         (tlb_c_df_raw),
    .tlb_hit_vec   (),
    .tlb_hit_index (),
    .tlb_read_entryhi (),
    .tlb_read_entrylo0(),
    .tlb_read_entrylo1(),
    .tlb_read_pagemask()
);

wire tlb_probe_hit_raw;
wire [5:0] tlb_probe_index_raw;
wire [47:0] tlb_probe_hit_vec;

tlb_48_entry u_tlb_probe (
    .clk           (clk),
    .tlb_write_en  (tlb_write_en_combined),
    .tlb_index     (tlb_write_index_mux),
    .tlb_entryhi   (cp0_entryhi_wr),
    .tlb_entrylo0  (cp0_entrylo0_wr),
    .tlb_entrylo1  (cp0_entrylo1_wr),
    .tlb_vaddr     (tlb_probe_vaddr),
    .tlb_asid      (tlb_probe_asid),
    .tlb_bypass    (1'b0),
    .tlb_probe_mode(1'b1),
    .tlb_pagemask   (tlb_pagemask),
    .tlb_read_en   (1'b0),
    .tlb_read_index(6'd0),
    .tlb_hit       (tlb_probe_hit_raw),
    .tlb_invalid   (),
    .tlb_paddr     (),
    .tlb_dirty     (),
    .tlb_global    (),
    .tlb_c         (),
    .tlb_hit_vec   (tlb_probe_hit_vec),
    .tlb_hit_index (tlb_probe_index_raw),
    .tlb_read_entryhi (),
    .tlb_read_entrylo0(),
    .tlb_read_entrylo1(),
    .tlb_read_pagemask()
);

assign tlb_probe_hit   = tlb_probe_en ? tlb_probe_hit_raw   : 1'b0;
assign tlb_probe_index = tlb_probe_en ? tlb_probe_index_raw : 6'd0;

assign tlb_paddr_bypass_if = (ifu_pc_if[63:62] == 2'b10) ?
    (ifu_pc_if & 64'h0000_000F_FFFF_FFFF) :
    (ifu_pc_if & 64'h1fff_ffff);
assign tlb_hit_bypass_if   = ifu_tlb_bypass_if;

assign tlb_paddr_bypass_df = (alu_addr_ex[63:62] == 2'b10) ?
    (alu_addr_ex & 64'h0000_000F_FFFF_FFFF) :
    (alu_addr_ex & 64'h1fff_ffff);
assign tlb_hit_bypass_df   = lsu_tlb_bypass_df;

assign tlb_hit_if   = ifu_tlb_bypass_if ? tlb_hit_bypass_if   : tlb_hit_if_raw;
assign tlb_paddr_if = ifu_tlb_bypass_if ? tlb_paddr_bypass_if : tlb_paddr_if_raw;
assign tlb_dirty_if = ifu_tlb_bypass_if ? 1'b1 : tlb_dirty_if_raw;
assign tlb_miss_if  = ~tlb_hit_if;

assign tlb_invalid_if = ifu_tlb_bypass_if ? 1'b0 : tlb_invalid_if_raw;
assign tlb_invalid_df = lsu_tlb_bypass_df ? 1'b0 : tlb_invalid_df_raw;

assign tlb_hit_df   = lsu_tlb_bypass_df ? tlb_hit_bypass_df   : tlb_hit_df_raw;
assign tlb_paddr_df = lsu_tlb_bypass_df ? tlb_paddr_bypass_df : tlb_paddr_df_raw;
assign tlb_dirty_df = lsu_tlb_bypass_df ? 1'b1 : tlb_dirty_df_raw;
assign tlb_paddr_df_raw_o = tlb_paddr_df_raw;
assign tlb_hit_df_raw_o   = tlb_hit_df_raw;

assign tlb_c_df     = tlb_c_df_raw;
assign tlb_c_if     = tlb_c_if_raw;
assign tlb_miss_df  = ~tlb_hit_df;

endmodule
