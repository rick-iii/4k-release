// ============================================================================
// RICK-III 4k Processor Release
// RELEASE   : 0.1 (Pre-release)
// SOURCE    : rtl/core/tlb_single_entry.v
// ============================================================================
`timescale 1ns / 1ps

module tlb_single_entry (

	input  wire						clk,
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

    input  wire [4:0]               tlb_wr_sel_bit,
    input  wire [11:0]              tlb_wr_off_mask,

    output wire                     tlb_hit,
    output wire                     tlb_invalid,
    output wire [63:0]              tlb_paddr,
    output wire                     tlb_dirty,
    output wire                     tlb_global,
    output wire [2:0]               tlb_c,

    output wire [63:0]              tlb_read_entryhi,
    output wire [63:0]              tlb_read_entrylo0,
    output wire [63:0]              tlb_read_entrylo1,
    output wire [11:0]              tlb_read_pagemask
);

reg [63:0] entryhi_reg;
reg [63:0] entrylo0_reg;
reg [63:0] entrylo1_reg;
reg [11:0] mask_reg;

reg [4:0]  sel_bit_q;
reg [11:0] off_mask_q;
reg        g_reg;

initial begin
    entryhi_reg  = 64'd0;
    entrylo0_reg = 64'd0;
    entrylo1_reg = 64'd0;
    mask_reg     = 12'd0;
    sel_bit_q    = 5'd12;
    off_mask_q   = 12'd0;
    g_reg        = 1'b0;
end

always @(posedge clk) begin
    if (tlb_write_en) begin
        entryhi_reg  <= tlb_entryhi & ~{39'd0, tlb_pagemask, 13'd0};
        entrylo0_reg <= tlb_entrylo0;
        entrylo1_reg <= tlb_entrylo1;
        mask_reg     <= tlb_pagemask;
        sel_bit_q    <= tlb_wr_sel_bit;
        off_mask_q   <= tlb_wr_off_mask;

        g_reg        <= tlb_entrylo0[0] & tlb_entrylo1[0];
    end
end

wire [28:0] stored_vpn2 = entryhi_reg[41:13];
wire [7:0]  stored_asid = entryhi_reg[7:0];

wire [28:0] query_vpn2 = tlb_vaddr[41:13];
wire [7:0]  query_asid = tlb_asid;

wire vpn0 = tlb_vaddr[sel_bit_q];

wire [57:0] pfn = vpn0 ? entrylo1_reg[63:6] : entrylo0_reg[63:6];
wire dirty = vpn0 ? entrylo1_reg[2] : entrylo0_reg[2];
wire [2:0] c_attr = vpn0 ? entrylo1_reg[5:3] : entrylo0_reg[5:3];
wire valid_page = vpn0 ? entrylo1_reg[1] : entrylo0_reg[1];

wire global_bit = g_reg;

wire tlb_asid_match = (stored_asid == query_asid) || global_bit;
wire match_region  = (entryhi_reg[63:62] == tlb_vaddr[63:62]);

wire [16:0] stored_vpn2_hi = stored_vpn2[28:12];
wire [11:0] stored_vpn2_lo = stored_vpn2[11:0];
wire match_vpn_hi = (stored_vpn2_hi == query_vpn2[28:12]);
wire [11:0] vpn_lo_diff = (stored_vpn2_lo ^ query_vpn2[11:0]) & ~mask_reg;
wire match_vpn_lo = (vpn_lo_diff == 12'd0);
wire match_vpn_plus = match_vpn_hi && match_vpn_lo;
wire match_vpn = match_vpn_plus;
wire tlb_any_match = match_region && match_vpn && tlb_asid_match && !tlb_bypass;

assign tlb_hit      = tlb_probe_mode ? (match_vpn && tlb_asid_match && !tlb_bypass)
                                     : (tlb_any_match && valid_page);
assign tlb_invalid  = !tlb_probe_mode && tlb_any_match && !valid_page;

wire [63:0] pfn_shift = {pfn[51:0], 12'b0};
wire [11:0] paddr_mid = (pfn_shift[23:12] & ~off_mask_q) |
                        (tlb_vaddr[23:12] & off_mask_q);
assign tlb_paddr = tlb_any_match ?
                   {pfn_shift[63:24], paddr_mid, tlb_vaddr[11:0]} : 64'd0;
assign tlb_dirty = tlb_any_match ? dirty : 1'b1;

assign tlb_global = tlb_any_match ? global_bit : 1'b0;
assign tlb_c = tlb_any_match ? c_attr : 3'd0;

assign tlb_read_entryhi  = entryhi_reg;
assign tlb_read_entrylo0 = {entrylo0_reg[63:1], g_reg};
assign tlb_read_entrylo1 = {entrylo1_reg[63:1], g_reg};
assign tlb_read_pagemask = mask_reg;

endmodule
