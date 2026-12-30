// ============================================================================
// RICK-III 4k Processor Release
// RELEASE   : 0.1 (Pre-release)
// SOURCE    : rtl/core/tlb_quad_entry.v
// ============================================================================
`timescale 1ns / 1ps

module tlb_quad_entry (
    input  wire                     clk,

    input  wire                     tlb_write_en,
    input  wire [1:0]               tlb_index,
    input  wire [63:0]              tlb_entryhi,
    input  wire [63:0]              tlb_entrylo0,
    input  wire [63:0]              tlb_entrylo1,

    input  wire [63:0]              tlb_vaddr,
    input  wire [7:0]               tlb_asid,
    input  wire                     tlb_bypass,

    input  wire                     tlb_probe_mode,

    input  wire [11:0]              tlb_pagemask,
    input  wire [4:0]               tlb_wr_sel_bit,
    input  wire [11:0]              tlb_wr_off_mask,

    input  wire                     tlb_read_en,
    input  wire [1:0]               tlb_read_index,

    output wire                     tlb_hit,
    output wire                     tlb_invalid,
    output wire [63:0]              tlb_paddr,
    output wire                     tlb_dirty,
    output wire                     tlb_global,
    output wire [2:0]               tlb_c,

    output wire [3:0]               tlb_hit_vec,

    output wire [63:0]              tlb_read_entryhi,
    output wire [63:0]              tlb_read_entrylo0,
    output wire [63:0]              tlb_read_entrylo1,
    output wire [11:0]              tlb_read_pagemask
);

wire hit0, hit1, hit2, hit3;
wire invalid0, invalid1, invalid2, invalid3;
wire [63:0] paddr0, paddr1, paddr2, paddr3;
wire dirty0, dirty1, dirty2, dirty3;
wire global0, global1, global2, global3;
wire [2:0] c0, c1, c2, c3;
wire [63:0] read_hi0, read_hi1, read_hi2, read_hi3;
wire [63:0] read_lo0_0, read_lo0_1, read_lo0_2, read_lo0_3;
wire [63:0] read_lo1_0, read_lo1_1, read_lo1_2, read_lo1_3;
wire [11:0] read_pm_0, read_pm_1, read_pm_2, read_pm_3;

tlb_single_entry u_entry0 (
    .clk           (clk),
    .tlb_write_en  (tlb_write_en && (tlb_index[1:0] == 2'd0)),
    .tlb_index     ({4'd0, tlb_index}),
    .tlb_entryhi   (tlb_entryhi),
    .tlb_entrylo0  (tlb_entrylo0),
    .tlb_entrylo1  (tlb_entrylo1),
    .tlb_vaddr     (tlb_vaddr),
    .tlb_asid      (tlb_asid),
    .tlb_bypass    (tlb_bypass),
    .tlb_probe_mode(tlb_probe_mode),
    .tlb_pagemask(tlb_pagemask),
    .tlb_wr_sel_bit(tlb_wr_sel_bit),
    .tlb_wr_off_mask(tlb_wr_off_mask),
    .tlb_hit       (hit0),
    .tlb_invalid   (invalid0),
    .tlb_paddr     (paddr0),
    .tlb_dirty     (dirty0),
    .tlb_global    (global0),
    .tlb_c         (c0),
    .tlb_read_entryhi (read_hi0),
    .tlb_read_entrylo0(read_lo0_0),
    .tlb_read_entrylo1(read_lo1_0),
    .tlb_read_pagemask(read_pm_0)
);

tlb_single_entry u_entry1 (
    .clk           (clk),
    .tlb_write_en  (tlb_write_en && (tlb_index[1:0] == 2'd1)),
    .tlb_index     ({4'd0, tlb_index}),
    .tlb_entryhi   (tlb_entryhi),
    .tlb_entrylo0  (tlb_entrylo0),
    .tlb_entrylo1  (tlb_entrylo1),
    .tlb_vaddr     (tlb_vaddr),
    .tlb_asid      (tlb_asid),
    .tlb_bypass    (tlb_bypass),
    .tlb_probe_mode(tlb_probe_mode),
    .tlb_pagemask(tlb_pagemask),
    .tlb_wr_sel_bit(tlb_wr_sel_bit),
    .tlb_wr_off_mask(tlb_wr_off_mask),
    .tlb_hit       (hit1),
    .tlb_invalid   (invalid1),
    .tlb_paddr     (paddr1),
    .tlb_dirty     (dirty1),
    .tlb_global    (global1),
    .tlb_c         (c1),
    .tlb_read_entryhi (read_hi1),
    .tlb_read_entrylo0(read_lo0_1),
    .tlb_read_entrylo1(read_lo1_1),
    .tlb_read_pagemask(read_pm_1)
);

tlb_single_entry u_entry2 (
    .clk           (clk),
    .tlb_write_en  (tlb_write_en && (tlb_index[1:0] == 2'd2)),
    .tlb_index     ({4'd0, tlb_index}),
    .tlb_entryhi   (tlb_entryhi),
    .tlb_entrylo0  (tlb_entrylo0),
    .tlb_entrylo1  (tlb_entrylo1),
    .tlb_vaddr     (tlb_vaddr),
    .tlb_asid      (tlb_asid),
    .tlb_bypass    (tlb_bypass),
    .tlb_probe_mode(tlb_probe_mode),
    .tlb_pagemask(tlb_pagemask),
    .tlb_wr_sel_bit(tlb_wr_sel_bit),
    .tlb_wr_off_mask(tlb_wr_off_mask),
    .tlb_hit       (hit2),
    .tlb_invalid   (invalid2),
    .tlb_paddr     (paddr2),
    .tlb_dirty     (dirty2),
    .tlb_global    (global2),
    .tlb_c         (c2),
    .tlb_read_entryhi (read_hi2),
    .tlb_read_entrylo0(read_lo0_2),
    .tlb_read_entrylo1(read_lo1_2),
    .tlb_read_pagemask(read_pm_2)
);

tlb_single_entry u_entry3 (
    .clk           (clk),
    .tlb_write_en  (tlb_write_en && (tlb_index[1:0] == 2'd3)),
    .tlb_index     ({4'd0, tlb_index}),
    .tlb_entryhi   (tlb_entryhi),
    .tlb_entrylo0  (tlb_entrylo0),
    .tlb_entrylo1  (tlb_entrylo1),
    .tlb_vaddr     (tlb_vaddr),
    .tlb_asid      (tlb_asid),
    .tlb_bypass    (tlb_bypass),
    .tlb_probe_mode(tlb_probe_mode),
    .tlb_pagemask(tlb_pagemask),
    .tlb_wr_sel_bit(tlb_wr_sel_bit),
    .tlb_wr_off_mask(tlb_wr_off_mask),
    .tlb_hit       (hit3),
    .tlb_invalid   (invalid3),
    .tlb_paddr     (paddr3),
    .tlb_dirty     (dirty3),
    .tlb_global    (global3),
    .tlb_c         (c3),
    .tlb_read_entryhi (read_hi3),
    .tlb_read_entrylo0(read_lo0_3),
    .tlb_read_entrylo1(read_lo1_3),
    .tlb_read_pagemask(read_pm_3)
);

wire [1:0] hit_sel = hit0 ? 2'd0 :
                     hit1 ? 2'd1 :
                     hit2 ? 2'd2 :
                     hit3 ? 2'd3 : 2'd0;

assign tlb_hit_vec = {hit3, hit2, hit1, hit0};
assign tlb_hit     = |tlb_hit_vec;
assign tlb_invalid = invalid0 || invalid1 || invalid2 || invalid3;

assign tlb_paddr   = hit0 ? paddr0 :
                     hit1 ? paddr1 :
                     hit2 ? paddr2 :
                     hit3 ? paddr3 : paddr0;

assign tlb_dirty   = hit_sel == 2'd0 ? dirty0 :
                     hit_sel == 2'd1 ? dirty1 :
                     hit_sel == 2'd2 ? dirty2 : dirty3;

assign tlb_global  = hit_sel == 2'd0 ? global0 :
                     hit_sel == 2'd1 ? global1 :
                     hit_sel == 2'd2 ? global2 : global3;

assign tlb_c       = hit_sel == 2'd0 ? c0 :
                     hit_sel == 2'd1 ? c1 :
                     hit_sel == 2'd2 ? c2 : c3;

assign tlb_read_entryhi  = tlb_read_en ? (
                           (tlb_read_index == 2'd0) ? read_hi0  :
                           (tlb_read_index == 2'd1) ? read_hi1  :
                           (tlb_read_index == 2'd2) ? read_hi2  : read_hi3) : 64'd0;

assign tlb_read_entrylo0 = tlb_read_en ? (
                           (tlb_read_index == 2'd0) ? read_lo0_0 :
                           (tlb_read_index == 2'd1) ? read_lo0_1 :
                           (tlb_read_index == 2'd2) ? read_lo0_2 : read_lo0_3) : 64'd0;

assign tlb_read_entrylo1 = tlb_read_en ? (
                           (tlb_read_index == 2'd0) ? read_lo1_0 :
                           (tlb_read_index == 2'd1) ? read_lo1_1 :
                           (tlb_read_index == 2'd2) ? read_lo1_2 : read_lo1_3) : 64'd0;

assign tlb_read_pagemask = tlb_read_en ? (
                           (tlb_read_index == 2'd0) ? read_pm_0 :
                           (tlb_read_index == 2'd1) ? read_pm_1 :
                           (tlb_read_index == 2'd2) ? read_pm_2 : read_pm_3) : 12'd0;

endmodule
