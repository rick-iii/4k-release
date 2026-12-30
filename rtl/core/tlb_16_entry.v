// ============================================================================
// RICK-III 4k Processor Release
// RELEASE   : 0.1 (Pre-release)
// SOURCE    : rtl/core/tlb_16_entry.v
// ============================================================================
`timescale 1ns / 1ps

module tlb_16_entry (
    input  wire                     clk,
    input  wire                     tlb_write_en,
    input  wire [3:0]               tlb_index,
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
    input  wire [3:0]               tlb_read_index,

    output wire                     tlb_hit,
    output wire                     tlb_invalid,
    output wire [63:0]              tlb_paddr,
    output wire                     tlb_dirty,
    output wire                     tlb_global,
    output wire [2:0]               tlb_c,
    output wire [15:0]              tlb_hit_vec,

    output wire [3:0]               tlb_hit_inner_index,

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
wire [3:0] hit_vec0, hit_vec1, hit_vec2, hit_vec3;
wire [63:0] read_hi0, read_hi1, read_hi2, read_hi3;
wire [63:0] read_lo0_0, read_lo0_1, read_lo0_2, read_lo0_3;
wire [63:0] read_lo1_0, read_lo1_1, read_lo1_2, read_lo1_3;
wire [11:0] read_pm_0, read_pm_1, read_pm_2, read_pm_3;

wire [1:0] quad_sel = tlb_index[3:2];
wire [1:0] inner_idx = tlb_index[1:0];

wire [1:0] read_quad_sel = tlb_read_index[3:2];
wire [1:0] read_inner_idx = tlb_read_index[1:0];

tlb_quad_entry u_quad0 (
    .clk           (clk),
    .tlb_write_en  (tlb_write_en && (quad_sel == 2'd0)),
    .tlb_index     (inner_idx),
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
    .tlb_read_en   (tlb_read_en && (read_quad_sel == 2'd0)),
    .tlb_read_index(read_inner_idx),
    .tlb_hit       (hit0),
    .tlb_invalid   (invalid0),
    .tlb_paddr     (paddr0),
    .tlb_dirty     (dirty0),
    .tlb_global    (global0),
    .tlb_c         (c0),
    .tlb_hit_vec   (hit_vec0),
    .tlb_read_entryhi (read_hi0),
    .tlb_read_entrylo0(read_lo0_0),
    .tlb_read_entrylo1(read_lo1_0),
    .tlb_read_pagemask(read_pm_0)
);

tlb_quad_entry u_quad1 (
    .clk           (clk),
    .tlb_write_en  (tlb_write_en && (quad_sel == 2'd1)),
    .tlb_index     (inner_idx),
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
    .tlb_read_en   (tlb_read_en && (read_quad_sel == 2'd1)),
    .tlb_read_index(read_inner_idx),
    .tlb_hit       (hit1),
    .tlb_invalid   (invalid1),
    .tlb_paddr     (paddr1),
    .tlb_dirty     (dirty1),
    .tlb_global    (global1),
    .tlb_c         (c1),
    .tlb_hit_vec   (hit_vec1),
    .tlb_read_entryhi (read_hi1),
    .tlb_read_entrylo0(read_lo0_1),
    .tlb_read_entrylo1(read_lo1_1),
    .tlb_read_pagemask(read_pm_1)
);

tlb_quad_entry u_quad2 (
    .clk           (clk),
    .tlb_write_en  (tlb_write_en && (quad_sel == 2'd2)),
    .tlb_index     (inner_idx),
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
    .tlb_read_en   (tlb_read_en && (read_quad_sel == 2'd2)),
    .tlb_read_index(read_inner_idx),
    .tlb_hit       (hit2),
    .tlb_invalid   (invalid2),
    .tlb_paddr     (paddr2),
    .tlb_dirty     (dirty2),
    .tlb_global    (global2),
    .tlb_c         (c2),
    .tlb_hit_vec   (hit_vec2),
    .tlb_read_entryhi (read_hi2),
    .tlb_read_entrylo0(read_lo0_2),
    .tlb_read_entrylo1(read_lo1_2),
    .tlb_read_pagemask(read_pm_2)
);

tlb_quad_entry u_quad3 (
    .clk           (clk),
    .tlb_write_en  (tlb_write_en && (quad_sel == 2'd3)),
    .tlb_index     (inner_idx),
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
    .tlb_read_en   (tlb_read_en && (read_quad_sel == 2'd3)),
    .tlb_read_index(read_inner_idx),
    .tlb_hit       (hit3),
    .tlb_invalid   (invalid3),
    .tlb_paddr     (paddr3),
    .tlb_dirty     (dirty3),
    .tlb_global    (global3),
    .tlb_c         (c3),
    .tlb_hit_vec   (hit_vec3),
    .tlb_read_entryhi (read_hi3),
    .tlb_read_entrylo0(read_lo0_3),
    .tlb_read_entrylo1(read_lo1_3),
    .tlb_read_pagemask(read_pm_3)
);

wire [1:0] hit_priority =
    hit0 ? 2'd0 :
    hit1 ? 2'd1 :
    hit2 ? 2'd2 :
    hit3 ? 2'd3 : 2'd0;

assign tlb_hit_vec = {hit_vec3, hit_vec2, hit_vec1, hit_vec0};
assign tlb_hit     = hit0 || hit1 || hit2 || hit3;
assign tlb_invalid = invalid0 || invalid1 || invalid2 || invalid3;

assign tlb_paddr   = hit0 ? paddr0 :
                     hit1 ? paddr1 :
                     hit2 ? paddr2 :
                     hit3 ? paddr3 : paddr0;

assign tlb_dirty   = hit_priority == 2'd0 ? dirty0 :
                     hit_priority == 2'd1 ? dirty1 :
                     hit_priority == 2'd2 ? dirty2 : dirty3;

assign tlb_global  = hit_priority == 2'd0 ? global0 :
                     hit_priority == 2'd1 ? global1 :
                     hit_priority == 2'd2 ? global2 : global3;

assign tlb_c       = hit_priority == 2'd0 ? c0 :
                     hit_priority == 2'd1 ? c1 :
                     hit_priority == 2'd2 ? c2 : c3;

reg [3:0] hit_inner_idx;
always @(*) begin

    if      (tlb_hit_vec[0])  hit_inner_idx = 4'd0;
    else if (tlb_hit_vec[1]) hit_inner_idx = 4'd1;
    else if (tlb_hit_vec[2]) hit_inner_idx = 4'd2;
    else if (tlb_hit_vec[3]) hit_inner_idx = 4'd3;
    else if (tlb_hit_vec[4]) hit_inner_idx = 4'd4;
    else if (tlb_hit_vec[5]) hit_inner_idx = 4'd5;
    else if (tlb_hit_vec[6]) hit_inner_idx = 4'd6;
    else if (tlb_hit_vec[7]) hit_inner_idx = 4'd7;
    else if (tlb_hit_vec[8]) hit_inner_idx = 4'd8;
    else if (tlb_hit_vec[9]) hit_inner_idx = 4'd9;
    else if (tlb_hit_vec[10]) hit_inner_idx = 4'd10;
    else if (tlb_hit_vec[11]) hit_inner_idx = 4'd11;
    else if (tlb_hit_vec[12]) hit_inner_idx = 4'd12;
    else if (tlb_hit_vec[13]) hit_inner_idx = 4'd13;
    else if (tlb_hit_vec[14]) hit_inner_idx = 4'd14;
    else if (tlb_hit_vec[15]) hit_inner_idx = 4'd15;
    else                       hit_inner_idx = 4'd0;
end
assign tlb_hit_inner_index = hit_inner_idx;

assign tlb_read_entryhi  = tlb_read_en ? (
                           (read_quad_sel == 2'd0) ? read_hi0  :
                           (read_quad_sel == 2'd1) ? read_hi1  :
                           (read_quad_sel == 2'd2) ? read_hi2  : read_hi3) : 64'd0;

assign tlb_read_entrylo0 = tlb_read_en ? (
                           (read_quad_sel == 2'd0) ? read_lo0_0 :
                           (read_quad_sel == 2'd1) ? read_lo0_1 :
                           (read_quad_sel == 2'd2) ? read_lo0_2 : read_lo0_3) : 64'd0;

assign tlb_read_entrylo1 = tlb_read_en ? (
                           (read_quad_sel == 2'd0) ? read_lo1_0 :
                           (read_quad_sel == 2'd1) ? read_lo1_1 :
                           (read_quad_sel == 2'd2) ? read_lo1_2 : read_lo1_3) : 64'd0;

assign tlb_read_pagemask = tlb_read_en ? (
                           (read_quad_sel == 2'd0) ? read_pm_0 :
                           (read_quad_sel == 2'd1) ? read_pm_1 :
                           (read_quad_sel == 2'd2) ? read_pm_2 : read_pm_3) : 12'd0;

endmodule
