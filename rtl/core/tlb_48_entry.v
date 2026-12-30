// ============================================================================
// RICK-III 4k Processor Release
// RELEASE   : 0.1 (Pre-release)
// SOURCE    : rtl/core/tlb_48_entry.v
// ============================================================================
`timescale 1ns / 1ps

module tlb_48_entry (
    input  wire                     clk,
    input  wire                     tlb_write_en,
    input  wire [5:0]               tlb_index,
    input  wire [63:0]              tlb_entryhi,
    input  wire [63:0]              tlb_entrylo0,
    input  wire [63:0]              tlb_entrylo1,
    input  wire [63:0]              tlb_vaddr,
    input  wire [7:0]               tlb_asid,
    input  wire                     tlb_bypass,

    input  wire                     tlb_probe_mode,

    input  wire [11:0]              tlb_pagemask,

    input  wire                     tlb_read_en,
    input  wire [5:0]               tlb_read_index,

    output wire                     tlb_hit,
    output wire                     tlb_invalid,
    output wire [63:0]              tlb_paddr,
    output wire                     tlb_dirty,
    output wire                     tlb_global,
    output wire [2:0]               tlb_c,
    output wire [47:0]              tlb_hit_vec,

    output wire [5:0]               tlb_hit_index,

    output wire [63:0]              tlb_read_entryhi,
    output wire [63:0]              tlb_read_entrylo0,
    output wire [63:0]              tlb_read_entrylo1,
    output wire [11:0]              tlb_read_pagemask
);

wire [1:0] bank_sel = tlb_index[5:4];
wire [3:0] inner_idx = tlb_index[3:0];

wire [1:0] read_bank_sel = tlb_read_index[5:4];
wire [3:0] read_inner_idx = tlb_read_index[3:0];

wire hit0, hit1, hit2;
wire invalid0, invalid1, invalid2;
wire [63:0] paddr0, paddr1, paddr2;
wire dirty0, dirty1, dirty2;
wire global0, global1, global2;
wire [2:0] c0, c1, c2;
wire [15:0] hit_vec0, hit_vec1, hit_vec2;
wire [3:0]  hit_inner_idx0, hit_inner_idx1, hit_inner_idx2;
wire [63:0] read_hi0, read_hi1, read_hi2;
wire [63:0] read_lo0_0, read_lo0_1, read_lo0_2;
wire [63:0] read_lo1_0, read_lo1_1, read_lo1_2;
wire [11:0] read_pm_0, read_pm_1, read_pm_2;

wire [3:0] wr_page_shift =
    {3'd0, tlb_pagemask[0]}  + {3'd0, tlb_pagemask[1]}  +
    {3'd0, tlb_pagemask[2]}  + {3'd0, tlb_pagemask[3]}  +
    {3'd0, tlb_pagemask[4]}  + {3'd0, tlb_pagemask[5]}  +
    {3'd0, tlb_pagemask[6]}  + {3'd0, tlb_pagemask[7]}  +
    {3'd0, tlb_pagemask[8]}  + {3'd0, tlb_pagemask[9]}  +
    {3'd0, tlb_pagemask[10]} + {3'd0, tlb_pagemask[11]};
wire [4:0]  wr_sel_bit = 5'd12 + {1'b0, wr_page_shift};
wire [12:0] wr_off_mask13 = (13'h1 << wr_page_shift) - 13'h1;
wire [11:0] wr_off_mask = wr_off_mask13[11:0];

tlb_16_entry u_bank0 (
    .clk                (clk),
    .tlb_write_en       (tlb_write_en && (bank_sel == 2'd0)),
    .tlb_index          (inner_idx),
    .tlb_entryhi        (tlb_entryhi),
    .tlb_entrylo0       (tlb_entrylo0),
    .tlb_entrylo1       (tlb_entrylo1),
    .tlb_vaddr          (tlb_vaddr),
    .tlb_asid           (tlb_asid),
    .tlb_bypass         (tlb_bypass),
    .tlb_probe_mode     (tlb_probe_mode),
    .tlb_pagemask       (tlb_pagemask),
    .tlb_wr_sel_bit     (wr_sel_bit),
    .tlb_wr_off_mask    (wr_off_mask),
    .tlb_read_en        (tlb_read_en && (read_bank_sel == 2'd0)),
    .tlb_read_index     (read_inner_idx),
    .tlb_hit            (hit0),
    .tlb_invalid        (invalid0),
    .tlb_paddr          (paddr0),
    .tlb_dirty          (dirty0),
    .tlb_global         (global0),
    .tlb_c              (c0),
    .tlb_hit_vec        (hit_vec0),
    .tlb_hit_inner_index(hit_inner_idx0),
    .tlb_read_entryhi   (read_hi0),
    .tlb_read_entrylo0  (read_lo0_0),
    .tlb_read_entrylo1  (read_lo1_0),
    .tlb_read_pagemask  (read_pm_0)
);

tlb_16_entry u_bank1 (
    .clk                (clk),
    .tlb_write_en       (tlb_write_en && (bank_sel == 2'd1)),
    .tlb_index          (inner_idx),
    .tlb_entryhi        (tlb_entryhi),
    .tlb_entrylo0       (tlb_entrylo0),
    .tlb_entrylo1       (tlb_entrylo1),
    .tlb_vaddr          (tlb_vaddr),
    .tlb_asid           (tlb_asid),
    .tlb_bypass         (tlb_bypass),
    .tlb_probe_mode     (tlb_probe_mode),
    .tlb_pagemask       (tlb_pagemask),
    .tlb_wr_sel_bit     (wr_sel_bit),
    .tlb_wr_off_mask    (wr_off_mask),
    .tlb_read_en        (tlb_read_en && (read_bank_sel == 2'd1)),
    .tlb_read_index     (read_inner_idx),
    .tlb_hit            (hit1),
    .tlb_invalid        (invalid1),
    .tlb_paddr          (paddr1),
    .tlb_dirty          (dirty1),
    .tlb_global         (global1),
    .tlb_c              (c1),
    .tlb_hit_vec        (hit_vec1),
    .tlb_hit_inner_index(hit_inner_idx1),
    .tlb_read_entryhi   (read_hi1),
    .tlb_read_entrylo0  (read_lo0_1),
    .tlb_read_entrylo1  (read_lo1_1),
    .tlb_read_pagemask  (read_pm_1)
);

tlb_16_entry u_bank2 (
    .clk                (clk),
    .tlb_write_en       (tlb_write_en && (bank_sel == 2'd2)),
    .tlb_index          (inner_idx),
    .tlb_entryhi        (tlb_entryhi),
    .tlb_entrylo0       (tlb_entrylo0),
    .tlb_entrylo1       (tlb_entrylo1),
    .tlb_vaddr          (tlb_vaddr),
    .tlb_asid           (tlb_asid),
    .tlb_bypass         (tlb_bypass),
    .tlb_probe_mode     (tlb_probe_mode),
    .tlb_pagemask       (tlb_pagemask),
    .tlb_wr_sel_bit     (wr_sel_bit),
    .tlb_wr_off_mask    (wr_off_mask),
    .tlb_read_en        (tlb_read_en && (read_bank_sel == 2'd2)),
    .tlb_read_index     (read_inner_idx),
    .tlb_hit            (hit2),
    .tlb_invalid        (invalid2),
    .tlb_paddr          (paddr2),
    .tlb_dirty          (dirty2),
    .tlb_global         (global2),
    .tlb_c              (c2),
    .tlb_hit_vec        (hit_vec2),
    .tlb_hit_inner_index(hit_inner_idx2),
    .tlb_read_entryhi   (read_hi2),
    .tlb_read_entrylo0  (read_lo0_2),
    .tlb_read_entrylo1  (read_lo1_2),
    .tlb_read_pagemask  (read_pm_2)
);

wire [1:0] hit_priority =
    hit0 ? 2'd0 :
    hit1 ? 2'd1 :
    hit2 ? 2'd2 : 2'd0;

assign tlb_hit_vec = {hit_vec2, hit_vec1, hit_vec0};

assign tlb_hit     = hit0 || hit1 || hit2;
assign tlb_invalid = invalid0 || invalid1 || invalid2;

assign tlb_paddr   = hit0 ? paddr0 :
                     hit1 ? paddr1 :
                     hit2 ? paddr2 : paddr0;

assign tlb_dirty   = hit_priority == 2'd0 ? dirty0 :
                     hit_priority == 2'd1 ? dirty1 : dirty2;

assign tlb_global  = hit_priority == 2'd0 ? global0 :
                     hit_priority == 2'd1 ? global1 : global2;

assign tlb_c       = hit_priority == 2'd0 ? c0 :
                     hit_priority == 2'd1 ? c1 : c2;

assign tlb_hit_index = hit0 ? {2'd0, hit_inner_idx0} :
                       hit1 ? {2'd1, hit_inner_idx1} :
                              {2'd2, hit_inner_idx2};

assign tlb_read_entryhi  = tlb_read_en ? (
                           (read_bank_sel == 2'd0) ? read_hi0  :
                           (read_bank_sel == 2'd1) ? read_hi1  : read_hi2) : 64'd0;

assign tlb_read_entrylo0 = tlb_read_en ? (
                           (read_bank_sel == 2'd0) ? read_lo0_0 :
                           (read_bank_sel == 2'd1) ? read_lo0_1 : read_lo0_2) : 64'd0;

assign tlb_read_entrylo1 = tlb_read_en ? (
                           (read_bank_sel == 2'd0) ? read_lo1_0 :
                           (read_bank_sel == 2'd1) ? read_lo1_1 : read_lo1_2) : 64'd0;

assign tlb_read_pagemask = tlb_read_en ? (
                           (read_bank_sel == 2'd0) ? read_pm_0 :
                           (read_bank_sel == 2'd1) ? read_pm_1 : read_pm_2) : 12'd0;

endmodule
