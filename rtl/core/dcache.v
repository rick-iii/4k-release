// ============================================================================
// RICK-III 4k Processor Release
// RELEASE   : 0.1 (Pre-release)
// SOURCE    : rtl/core/dcache.v
// ============================================================================
`timescale 1ns / 1ps

`include "rickiii_defines.vh"

`timescale 1ns / 1ps

module dcache #(
    parameter DCACHE_SETS     = 256,
    parameter DCACHE_LINE_SZ  = 32
)(
    input  wire                     clk,
    input  wire                     rst_n,

    input  wire [63:0]              lsu_dcache_addr_df,
    input  wire [63:0]              lsu_dcache_wdata_df,
    input  wire [7:0]               lsu_dcache_wstrb_df,
    input  wire                     lsu_dcache_req_df,
    input  wire                     lsu_dcache_port_busy,
    input  wire                     lsu_dcache_we_df,
    input  wire                     lsu_dcache_bypass_df,
    input  wire [63:0]              lsu_dcache_addr_ds,
    input  wire                     lsu_ds_tlb_hit,
    input  wire                     lsu_ds_store_allow,
    input  wire [63:0]              lsu_ds_paddr,
    input  wire                     dcache_miss_cancel,
    input  wire                     pipe_stall_ds,
    input  wire                     lsu_tlb_bypass_df,
    input  wire [63:0]              tlb_paddr_df,
    input  wire                     tlb_hit_df,
    input  wire                     tlb_dirty_df,

    input  wire [63:0]              lsu_tc_store_wdata,
    input  wire [7:0]               lsu_tc_store_wstrb,
    input  wire                     lsu_tc_store_valid,

    input  wire                     bus_dcache_refill_en,
    input  wire [63:0]              bus_dcache_refill_addr,
    input  wire [255:0]             bus_dcache_refill_data,
    input  wire                     bus_dcache_wb_ack,
    input  wire                     dcache_victim_aw_done,

    input  wire                     cacheop_req_i,
    input  wire                     cacheop_probe,
    input  wire                     cacheop_advance,
    input  wire                     cacheop_flush,
    input  wire                     cacheop_is_d,
    input  wire [2:0]               cacheop_op,
    input  wire [63:0]              cacheop_addr,
    input  wire [63:0]              cacheop_paddr,
    input  wire [63:0]              cacheop_taglo,
    output reg  [63:0]              cacheop_taglo_rd,
    output reg                      cacheop_done,
    output wire                     cacheop_wb_busy,
    output wire                     cacheop_refill_block,

    output wire [63:0]              dcache_data_ds,
    output wire                     dcache_hit_tc,
    output wire                     dcache_refill_done_tc,
    output wire                     dcache_tagerr_tc,
    output wire                     dcache_dirty_tc,
    output wire                     dcache_busy_ds,
    output wire                     dcache_refill_busy,

    output wire                     dcache_miss_ds,
    output wire [63:0]              dcache_miss_addr_ds,
    output wire                     dcache_miss_req_ds,
    output wire                     dcache_miss_settle,
    output wire                     dcache_victim_req_ds,
    output wire [63:0]              dcache_victim_addr_ds,
    output wire [255:0]             dcache_victim_data_ds,
    output wire [255:0]             dcache_victim_wstrb_ds,
    output wire                     dcache_victim_is_miss,
    output wire                     dcache_victim_is_cacheop,

    output wire [63:0]              dcache_bypass_rdata_ds,
    output wire                     dcache_bypass_rvalid_ds,
    output wire [63:0]              dcache_refill_paddr_ds,
    output wire                     dcache_bypass_wack_tc,
    output wire                     dcache_bypass_exc_tc,

    output wire                     dcache_vced_err_tc
);

localparam DC_IDX_BITS    = $clog2(DCACHE_SETS);
localparam DC_OFFSET_BITS = $clog2(DCACHE_LINE_SZ);
localparam DC_TAG_BITS    = 23;
localparam TAG_ENTRY_WIDTH = 2 + DC_TAG_BITS;

wire [DC_IDX_BITS-1:0]   dcache_virt_idx = lsu_ds_paddr[DC_OFFSET_BITS +: DC_IDX_BITS];
wire [DC_OFFSET_BITS-1:0]dcache_byte_offset = lsu_dcache_addr_ds[DC_OFFSET_BITS-1:0];
wire [DC_TAG_BITS-1:0]   dcache_phys_tag = lsu_ds_paddr[DC_TAG_BITS+DC_IDX_BITS+DC_OFFSET_BITS-1 : DC_IDX_BITS+DC_OFFSET_BITS];

wire [63:0] dcache_miss_paddr = lsu_ds_paddr;
wire [63:0] dcache_miss_addr_aligned = {dcache_miss_paddr[63:DC_OFFSET_BITS], {DC_OFFSET_BITS{1'b0}}};

reg [63:0] dcache_miss_paddr_q;

reg [DC_IDX_BITS-1:0] dcache_miss_vidx_q;

wire [DC_IDX_BITS-1:0] dcache_refill_inst_idx = bus_dcache_refill_addr[DC_OFFSET_BITS +: DC_IDX_BITS];
wire [DC_TAG_BITS-1:0] dcache_refill_inst_tag =
    bus_dcache_refill_addr[DC_TAG_BITS+DC_IDX_BITS+DC_OFFSET_BITS-1 : DC_IDX_BITS+DC_OFFSET_BITS];

reg        dcache_miss_serviced_q;

reg [DC_OFFSET_BITS-1:0] dcache_miss_offset_q;

reg        dcache_miss_is_store_q;

reg dcache_refill_done_q;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) dcache_refill_done_q <= 1'b0;
    else dcache_refill_done_q <= bus_dcache_refill_en;
end
assign dcache_refill_done_tc = dcache_refill_done_q;

reg        dcache_refill_settle_q;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) dcache_refill_settle_q <= 1'b0;
    else        dcache_refill_settle_q <= dcache_refill_done_q;
end

reg        dcache_refill_settle2_q;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) dcache_refill_settle2_q <= 1'b0;
    else        dcache_refill_settle2_q <= dcache_refill_settle_q;
end

assign dcache_miss_settle = dcache_refill_settle2_q;

wire       dcache_miss_accept_d;
always @(posedge clk) begin
    if (!rst_n) begin
        dcache_miss_serviced_q <= 1'b0;
        dcache_miss_offset_q <= {DC_OFFSET_BITS{1'b0}};
        dcache_miss_is_store_q <= 1'b0;
    end else begin

        if (dcache_refill_settle_q)
            dcache_miss_serviced_q <= 1'b0;

        if (dcache_miss_cancel)
            dcache_miss_is_store_q <= 1'b0;

        if (!dcache_refill_settle_q && !dcache_miss_cancel &&
            dcache_miss_req_ds && !dcache_miss_serviced_q) begin
            dcache_miss_serviced_q <= 1'b1;
            dcache_miss_offset_q <= dcache_byte_offset;

            dcache_miss_is_store_q <= lsu_dcache_we_df && lsu_ds_store_allow;
        end
    end
end
assign dcache_miss_accept_d = dcache_miss_req_ds && !dcache_miss_serviced_q;
always @(posedge clk) begin
    if (!rst_n) begin

        dcache_miss_paddr_q <= 64'd0;
        dcache_miss_vidx_q  <= {DC_IDX_BITS{1'b0}};
    end else if (dcache_miss_accept_d) begin
        dcache_miss_paddr_q <= dcache_miss_paddr;
        dcache_miss_vidx_q   <= dcache_virt_idx;
    end
end

wire [TAG_ENTRY_WIDTH-1:0] dcache_tag_rdata;
wire dcache_tag_valid = dcache_tag_rdata[TAG_ENTRY_WIDTH-1];
wire dcache_tag_dirty = dcache_tag_rdata[TAG_ENTRY_WIDTH-2];
wire [DC_TAG_BITS-1:0] dcache_tag_stored = dcache_tag_rdata[DC_TAG_BITS-1:0];

wire dcache_tag_match = dcache_tag_valid && (dcache_tag_stored == dcache_phys_tag);

assign dcache_hit_tc = lsu_dcache_req_df && lsu_ds_tlb_hit && dcache_tag_match;

wire [DC_IDX_BITS-1:0] cacheop_idx = cacheop_paddr[DC_IDX_BITS+DC_OFFSET_BITS-1 : DC_OFFSET_BITS];
wire [DC_TAG_BITS-1:0] cacheop_tag = cacheop_paddr[DC_TAG_BITS+DC_IDX_BITS+DC_OFFSET_BITS-1 : DC_IDX_BITS+DC_OFFSET_BITS];
wire [TAG_ENTRY_WIDTH-1:0] cacheop_tag_rdata;
wire cacheop_tag_valid_live = cacheop_tag_rdata[TAG_ENTRY_WIDTH-1];
wire cacheop_tag_dirty_live = cacheop_tag_rdata[TAG_ENTRY_WIDTH-2];
wire [DC_TAG_BITS-1:0] cacheop_tag_stored_live = cacheop_tag_rdata[DC_TAG_BITS-1:0];
wire cacheop_tag_hit_live = cacheop_tag_valid_live && (cacheop_tag_stored_live == cacheop_tag);

reg cacheop_probe_valid_q;
reg cacheop_probe_dirty_q;
reg cacheop_probe_hit_q;
reg [DC_TAG_BITS-1:0] cacheop_probe_stored_q;
reg [255:0] cacheop_probe_data_q;
wire cacheop_tag_valid_rd = cacheop_probe_valid_q;
wire cacheop_tag_dirty_rd = cacheop_probe_dirty_q;
wire [DC_TAG_BITS-1:0] cacheop_tag_stored_rd = cacheop_probe_stored_q;
wire cacheop_tag_hit = cacheop_probe_hit_q;

wire cacheop_wb_needed;

wire cacheop_req = cacheop_req_i && cacheop_is_d;

wire cacheop_probe_d = cacheop_probe && cacheop_is_d;
wire cacheop_port_en = cacheop_req || cacheop_probe_d;

wire cacheop_tag_wr = cacheop_req &&
    ((cacheop_op == 3'd0 && !cacheop_wb_needed) ||
     (cacheop_op == 3'd2) ||
     (cacheop_op == 3'd3 && !cacheop_wb_needed &&
      ((dcache_miss_ds == 1'b1) || (dcache_miss_serviced_q == 1'b1) ||
       (bus_dcache_refill_en == 1'b1)) == 1'b0) ||
     (cacheop_op == 3'd4 && cacheop_tag_hit) ||
     (cacheop_op == 3'd5 && !cacheop_wb_needed && cacheop_tag_hit));

wire [1:0] cacheop_pstate_in = cacheop_taglo[7:6];
wire cacheop_tag_valid_wr = (cacheop_pstate_in != 2'b00);

wire cacheop_tag_dirty_wr = (cacheop_pstate_in == 2'b11);
wire [DC_TAG_BITS-1:0] cacheop_tag_tag_wr = cacheop_taglo[31:9];

wire [TAG_ENTRY_WIDTH-1:0] cacheop_tag_wdata =
    (cacheop_op == 3'd2) ? {cacheop_tag_valid_wr, cacheop_tag_dirty_wr, cacheop_tag_tag_wr} :
    (cacheop_op == 3'd3) ? {1'b1, 1'b1, cacheop_tag} :
    {TAG_ENTRY_WIDTH{1'b0}};

wire [TAG_ENTRY_WIDTH-1:0] cacheop_wb_tag_wdata;
wire                       dcache_cacheop_wb_tag_wr;
reg                        cacheop_wb_pending_q;
reg  [DC_IDX_BITS-1:0]     cacheop_wb_idx_q;

wire dcache_write_hit = dcache_hit_tc && lsu_dcache_we_df && lsu_ds_store_allow &&
                        !dcache_miss_cancel && !pipe_stall_ds;
wire dcache_refill_hit = bus_dcache_refill_en;

wire dcache_cacheop_tag_wr = cacheop_req && cacheop_tag_wr &&
    !dcache_miss_serviced_q && !bus_dcache_refill_en && !dcache_refill_settle2_q &&
    !dcache_miss_cancel;

wire [TAG_ENTRY_WIDTH-1:0] dcache_tag_next =
    dcache_cacheop_wb_tag_wr ? cacheop_wb_tag_wdata :
    dcache_cacheop_tag_wr ? cacheop_tag_wdata :
    dcache_write_hit ? {dcache_tag_valid, 1'b1, dcache_tag_stored} :

    dcache_refill_hit ? {1'b1, 1'b0, dcache_refill_inst_tag} :
    dcache_tag_rdata;

 `RICKIII_DCACHE_TAGRAM_WRAPPER #(
    .ADDR_WIDTH(DC_IDX_BITS),
    .TAG_WIDTH(DC_TAG_BITS),
    .ENTRY_WIDTH(TAG_ENTRY_WIDTH)
) u_dcache_tag_mem (
    .clk       (clk),
    .rst_n     (rst_n),
    .a_ren     (lsu_dcache_req_df && !lsu_dcache_bypass_df),

    .a_addr    (dcache_cacheop_wb_tag_wr ? cacheop_wb_idx_q :
                dcache_refill_hit ? dcache_refill_inst_idx :
                lsu_dcache_port_busy ? dcache_virt_idx : cacheop_idx),
    .a_rdata   (dcache_tag_rdata),
    .a_wen     (dcache_write_hit || dcache_refill_hit || dcache_cacheop_tag_wr || dcache_cacheop_wb_tag_wr),
    .a_wdata   (dcache_tag_next)
);

assign cacheop_tag_rdata = dcache_tag_rdata;

wire [255:0] dcache_data_out;

wire [1:0] dcache_dword_sel = dcache_byte_offset[4:3];

wire [63:0] wh_byte_mask = {{8{lsu_dcache_wstrb_df[7]}}, {8{lsu_dcache_wstrb_df[6]}},
                            {8{lsu_dcache_wstrb_df[5]}}, {8{lsu_dcache_wstrb_df[4]}},
                            {8{lsu_dcache_wstrb_df[3]}}, {8{lsu_dcache_wstrb_df[2]}},
                            {8{lsu_dcache_wstrb_df[1]}}, {8{lsu_dcache_wstrb_df[0]}}};

wire [63:0] wh_merged_dword = (lsu_dcache_wdata_df & wh_byte_mask) |
                               (dcache_data_out[dcache_dword_sel*64 +: 64] & ~wh_byte_mask);

wire [255:0] dcache_merged_final;
assign dcache_merged_final[63:0]    = (dcache_dword_sel == 2'd0) ? wh_merged_dword : dcache_data_out[63:0];
assign dcache_merged_final[127:64]  = (dcache_dword_sel == 2'd1) ? wh_merged_dword : dcache_data_out[127:64];
assign dcache_merged_final[191:128] = (dcache_dword_sel == 2'd2) ? wh_merged_dword : dcache_data_out[191:128];
assign dcache_merged_final[255:192] = (dcache_dword_sel == 2'd3) ? wh_merged_dword : dcache_data_out[255:192];

wire [255:0] dcache_refill_with_store = bus_dcache_refill_data;

wire dcache_refill_write = bus_dcache_refill_en;

 `RICKIII_DCACHE_DATARAM_WRAPPER #(
    .ADDR_WIDTH(DC_IDX_BITS),
    .DATA_WIDTH(256)
) u_dcache_data_mem (
    .clk       (clk),
    .rst_n     (rst_n),
    .a_ren     (lsu_dcache_req_df && !lsu_dcache_bypass_df),

    .a_addr    (dcache_refill_write ? dcache_refill_inst_idx :
                lsu_dcache_port_busy ? dcache_virt_idx : cacheop_idx),
    .a_rdata   (dcache_data_out),
    .a_wen     (dcache_write_hit || dcache_refill_write),
    .a_wdata   (dcache_refill_write ? dcache_refill_with_store : dcache_merged_final)
);

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        cacheop_probe_valid_q  <= 1'b0;
        cacheop_probe_dirty_q  <= 1'b0;
        cacheop_probe_hit_q    <= 1'b0;
        cacheop_probe_stored_q <= {DC_TAG_BITS{1'b0}};
        cacheop_probe_data_q   <= 256'd0;
    end else if (dcache_cacheop_tag_wr || dcache_cacheop_wb_tag_wr) begin

        cacheop_probe_valid_q  <= 1'b0;
        cacheop_probe_dirty_q  <= 1'b0;
        cacheop_probe_hit_q    <= 1'b0;
        cacheop_probe_stored_q <= {DC_TAG_BITS{1'b0}};
        cacheop_probe_data_q   <= 256'd0;
    end else if (cacheop_probe_d) begin
        cacheop_probe_valid_q  <= cacheop_tag_valid_live;
        cacheop_probe_dirty_q  <= cacheop_tag_dirty_live;
        cacheop_probe_hit_q    <= cacheop_tag_hit_live;
        cacheop_probe_stored_q <= cacheop_tag_stored_live;
        cacheop_probe_data_q   <= dcache_data_out;
    end
end

wire [63:0] dcache_dword_out = dcache_data_out[{dcache_dword_sel, 6'd0} +: 64];
assign dcache_data_ds = dcache_dword_out;

wire dcache_refill_bypass_match =
    bus_dcache_refill_en &&
    (bus_dcache_refill_addr[63:DC_OFFSET_BITS] == dcache_miss_paddr_q[63:DC_OFFSET_BITS]);

wire [63:0] dcache_refill_bypass_dword =
    bus_dcache_refill_data[{dcache_miss_offset_q[4:3], 6'd0} +: 64];

reg [63:0] dcache_refill_paddr_q;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) dcache_refill_paddr_q <= 64'd0;
    else if (bus_dcache_refill_en) dcache_refill_paddr_q <= bus_dcache_refill_addr;
end
assign dcache_refill_paddr_ds =
    bus_dcache_refill_en ? bus_dcache_refill_addr : dcache_refill_paddr_q;

assign dcache_bypass_rdata_ds = dcache_refill_bypass_dword;

assign dcache_bypass_rvalid_ds = dcache_refill_bypass_match && !lsu_dcache_we_df && !dcache_miss_is_store_q;
assign dcache_bypass_wack_tc = lsu_dcache_bypass_df && lsu_dcache_we_df;
assign dcache_bypass_exc_tc = 1'b0;

assign dcache_miss_ds = !dcache_hit_tc && !dcache_bypass_rvalid_ds && !dcache_bypass_wack_tc &&
                        lsu_dcache_req_df && !bus_dcache_refill_en;
assign dcache_miss_addr_ds = dcache_miss_addr_aligned;

reg  cacheop_wb_inval_q;
reg  cacheop_wb_setdirty_q;
reg  cacheop_hit_wb_done_q;
wire cacheop_wb_tag_finish;
reg  cacheop_wb_finish_aw_q;

assign cacheop_wb_needed = cacheop_req && !cacheop_hit_wb_done_q && cacheop_tag_dirty_rd &&
    ((cacheop_op == 3'd0) ||
     ((cacheop_op == 3'd5 || cacheop_op == 3'd6) && cacheop_tag_hit) ||
     (cacheop_op == 3'd3 && cacheop_tag_hit == 1'b0));
reg  [255:0] cacheop_wb_data_q;
reg  [DC_TAG_BITS-1:0] cacheop_wb_tag_q;
reg  [DC_TAG_BITS-1:0] cacheop_wb_newtag_q;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        cacheop_wb_pending_q <= 1'b0;
        cacheop_wb_inval_q   <= 1'b0;
        cacheop_wb_setdirty_q <= 1'b0;
        cacheop_wb_finish_aw_q <= 1'b0;
        cacheop_wb_idx_q     <= {DC_IDX_BITS{1'b0}};
        cacheop_wb_data_q    <= 256'd0;
        cacheop_wb_tag_q     <= {DC_TAG_BITS{1'b0}};
        cacheop_wb_newtag_q  <= {DC_TAG_BITS{1'b0}};
    end else if (cacheop_wb_finish_aw_q && bus_dcache_wb_ack) begin

        cacheop_wb_finish_aw_q <= 1'b0;
        cacheop_wb_inval_q     <= 1'b0;
        cacheop_wb_setdirty_q  <= 1'b0;
    end else if (cacheop_wb_pending_q && dcache_victim_aw_done) begin

        cacheop_wb_pending_q  <= 1'b0;
        cacheop_wb_finish_aw_q <= 1'b1;
    end else if (cacheop_wb_needed && !cacheop_wb_pending_q &&
                 !cacheop_wb_finish_aw_q &&
                 !dcache_miss_ds && !dcache_miss_serviced_q && !bus_dcache_refill_en &&
                 !dcache_miss_cancel) begin
        cacheop_wb_pending_q <= 1'b1;
        cacheop_wb_inval_q   <= (cacheop_op == 3'd0) || (cacheop_op == 3'd5);
        cacheop_wb_setdirty_q <= (cacheop_op == 3'd3);
        cacheop_wb_idx_q     <= cacheop_idx;

        cacheop_wb_data_q    <= cacheop_probe_data_q;
        cacheop_wb_tag_q     <= cacheop_tag_stored_rd;
        cacheop_wb_newtag_q  <= cacheop_tag;
    end
end

always @(posedge clk or negedge rst_n) begin
    if (!rst_n)
        cacheop_hit_wb_done_q <= 1'b0;
    else if (cacheop_advance || cacheop_flush)
        cacheop_hit_wb_done_q <= 1'b0;
    else if (cacheop_wb_tag_finish && (cacheop_op == 3'd6))
        cacheop_hit_wb_done_q <= 1'b1;
end

assign cacheop_wb_busy = cacheop_wb_needed || cacheop_wb_pending_q ||
    cacheop_wb_finish_aw_q ||
    ((cacheop_req &&
      ((dcache_miss_serviced_q == 1'b1) ||
       (bus_dcache_refill_en == 1'b1) ||
       (dcache_refill_settle2_q == 1'b1))) == 1'b1);

wire dcache_miss_victim = dcache_miss_ds && dcache_tag_dirty && dcache_tag_valid;

reg                     dcache_miss_victim_probe_q;
reg [DC_TAG_BITS-1:0]   dcache_miss_victim_tag_probe_q;
reg [DC_IDX_BITS-1:0]   dcache_miss_victim_idx_probe_q;
reg [255:0]             dcache_miss_victim_data_probe_q;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        dcache_miss_victim_probe_q      <= 1'b0;
        dcache_miss_victim_tag_probe_q  <= {DC_TAG_BITS{1'b0}};
        dcache_miss_victim_idx_probe_q  <= {DC_IDX_BITS{1'b0}};
        dcache_miss_victim_data_probe_q <= 256'd0;
    end else if (dcache_miss_accept_d && dcache_tag_valid && dcache_tag_dirty) begin

        dcache_miss_victim_probe_q      <= 1'b1;
        dcache_miss_victim_tag_probe_q  <= dcache_tag_stored;
        dcache_miss_victim_idx_probe_q  <= dcache_virt_idx;
        dcache_miss_victim_data_probe_q <= dcache_data_out;
    end
end

wire dcache_miss_victim_src_probe = dcache_miss_victim && dcache_miss_serviced_q;

wire dcache_miss_victim_arm = dcache_miss_victim && !dcache_miss_cancel &&
    (!dcache_miss_serviced_q || dcache_miss_victim_probe_q);
wire [DC_TAG_BITS-1:0] dcache_victim_src_tag  =
    dcache_miss_victim_src_probe ? dcache_miss_victim_tag_probe_q  : dcache_tag_stored;
wire [DC_IDX_BITS-1:0] dcache_victim_src_idx  =
    dcache_miss_victim_src_probe ? dcache_miss_victim_idx_probe_q  : dcache_virt_idx;
wire [255:0]           dcache_victim_src_data =
    dcache_miss_victim_src_probe ? dcache_miss_victim_data_probe_q : dcache_data_out;

reg dcache_miss_victim_q;
reg [DC_TAG_BITS-1:0]   dcache_miss_victim_tag_q;
reg [DC_IDX_BITS-1:0]   dcache_miss_victim_idx_q;
reg [255:0]             dcache_miss_victim_data_q;
reg        dcache_miss_victim1_q;
reg [DC_TAG_BITS-1:0]   dcache_miss_victim1_tag_q;
reg [DC_IDX_BITS-1:0]   dcache_miss_victim1_idx_q;
reg [255:0]             dcache_miss_victim1_data_q;
reg        dcache_miss_victim2_q;
reg [DC_TAG_BITS-1:0]   dcache_miss_victim2_tag_q;
reg [DC_IDX_BITS-1:0]   dcache_miss_victim2_idx_q;
reg [255:0]             dcache_miss_victim2_data_q;
reg                     dcache_miss_victim_queued_q;
wire dcache_victim_queue_full =
    dcache_miss_victim_q && dcache_miss_victim1_q && dcache_miss_victim2_q;

wire dcache_miss_evicts_dirty =
    dcache_miss_ds && dcache_tag_valid && dcache_tag_dirty;
assign dcache_miss_req_ds = dcache_miss_ds &&
    !(dcache_miss_evicts_dirty && dcache_victim_queue_full);

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        dcache_miss_victim_q       <= 1'b0;
        dcache_miss_victim_tag_q   <= {DC_TAG_BITS{1'b0}};
        dcache_miss_victim_idx_q   <= {DC_IDX_BITS{1'b0}};
        dcache_miss_victim_data_q  <= 256'd0;
        dcache_miss_victim1_q      <= 1'b0;
        dcache_miss_victim1_tag_q  <= {DC_TAG_BITS{1'b0}};
        dcache_miss_victim1_idx_q  <= {DC_IDX_BITS{1'b0}};
        dcache_miss_victim1_data_q <= 256'd0;
        dcache_miss_victim2_q      <= 1'b0;
        dcache_miss_victim2_tag_q  <= {DC_TAG_BITS{1'b0}};
        dcache_miss_victim2_idx_q  <= {DC_IDX_BITS{1'b0}};
        dcache_miss_victim2_data_q <= 256'd0;
        dcache_miss_victim_queued_q <= 1'b0;
    end else begin

        if (dcache_refill_settle_q || !dcache_miss_serviced_q)
            dcache_miss_victim_queued_q <= 1'b0;

        if (dcache_miss_victim_q && bus_dcache_wb_ack && !cacheop_wb_finish_aw_q) begin

            dcache_miss_victim_q       <= dcache_miss_victim1_q;
            dcache_miss_victim_tag_q   <= dcache_miss_victim1_tag_q;
            dcache_miss_victim_idx_q   <= dcache_miss_victim1_idx_q;
            dcache_miss_victim_data_q  <= dcache_miss_victim1_data_q;
            dcache_miss_victim1_q      <= dcache_miss_victim2_q;
            dcache_miss_victim1_tag_q  <= dcache_miss_victim2_tag_q;
            dcache_miss_victim1_idx_q  <= dcache_miss_victim2_idx_q;
            dcache_miss_victim1_data_q <= dcache_miss_victim2_data_q;
            dcache_miss_victim2_q      <= 1'b0;
            dcache_miss_victim2_tag_q  <= {DC_TAG_BITS{1'b0}};
            dcache_miss_victim2_idx_q  <= {DC_IDX_BITS{1'b0}};
            dcache_miss_victim2_data_q <= 256'd0;

            if (dcache_miss_victim_arm && !dcache_miss_victim_queued_q &&
                !dcache_victim_queue_full) begin
                if (!dcache_miss_victim1_q) begin
                    dcache_miss_victim_q       <= 1'b1;
                    dcache_miss_victim_tag_q   <= dcache_victim_src_tag;
                    dcache_miss_victim_idx_q   <= dcache_victim_src_idx;
                    dcache_miss_victim_data_q  <= dcache_victim_src_data;
                end else if (!dcache_miss_victim2_q) begin
                    dcache_miss_victim1_q      <= 1'b1;
                    dcache_miss_victim1_tag_q  <= dcache_victim_src_tag;
                    dcache_miss_victim1_idx_q  <= dcache_victim_src_idx;
                    dcache_miss_victim1_data_q <= dcache_victim_src_data;
                end
                dcache_miss_victim_queued_q <= 1'b1;
            end
        end else if (dcache_miss_victim_arm && !dcache_miss_victim_queued_q &&
                     !dcache_victim_queue_full) begin
            if (!dcache_miss_victim_q) begin
                dcache_miss_victim_q       <= 1'b1;
                dcache_miss_victim_tag_q   <= dcache_victim_src_tag;
                dcache_miss_victim_idx_q   <= dcache_victim_src_idx;
                dcache_miss_victim_data_q  <= dcache_victim_src_data;
            end else if (!dcache_miss_victim1_q) begin
                dcache_miss_victim1_q      <= 1'b1;
                dcache_miss_victim1_tag_q  <= dcache_victim_src_tag;
                dcache_miss_victim1_idx_q  <= dcache_victim_src_idx;
                dcache_miss_victim1_data_q <= dcache_victim_src_data;
            end else begin
                dcache_miss_victim2_q      <= 1'b1;
                dcache_miss_victim2_tag_q  <= dcache_victim_src_tag;
                dcache_miss_victim2_idx_q  <= dcache_victim_src_idx;
                dcache_miss_victim2_data_q <= dcache_victim_src_data;
            end
            dcache_miss_victim_queued_q <= 1'b1;
        end
    end
end
assign dcache_victim_req_ds = cacheop_wb_pending_q || dcache_miss_victim_q ||
                              dcache_miss_victim1_q || dcache_miss_victim2_q;
assign dcache_victim_is_miss = dcache_miss_victim_q || dcache_miss_victim1_q ||
                               dcache_miss_victim2_q;

assign dcache_victim_is_cacheop = cacheop_wb_pending_q;

wire dcache_victim_queue_block = dcache_victim_queue_full;

wire [63:0] dcache_victim_paddr = {28'd0, dcache_miss_victim_tag_q, dcache_miss_victim_idx_q, {DC_OFFSET_BITS{1'b0}}};
wire [63:0] cacheop_victim_paddr = {28'd0, cacheop_wb_tag_q, cacheop_wb_idx_q, {DC_OFFSET_BITS{1'b0}}};
assign dcache_victim_addr_ds = cacheop_wb_pending_q ? cacheop_victim_paddr : dcache_victim_paddr;
assign dcache_victim_data_ds = cacheop_wb_pending_q ? cacheop_wb_data_q : dcache_miss_victim_data_q;
assign dcache_victim_wstrb_ds = {32{8'hFF}};

assign cacheop_wb_tag_finish = cacheop_wb_finish_aw_q && bus_dcache_wb_ack;
assign cacheop_wb_tag_wdata =
    cacheop_wb_inval_q    ? {TAG_ENTRY_WIDTH{1'b0}} :
    cacheop_wb_setdirty_q ? {1'b1, 1'b1, cacheop_wb_newtag_q} :
                            {1'b1, 1'b1, cacheop_wb_tag_q};
assign dcache_cacheop_wb_tag_wr = cacheop_wb_tag_finish;

assign dcache_busy_ds = dcache_miss_ds;

assign dcache_refill_busy =
    dcache_miss_ds || dcache_miss_serviced_q || bus_dcache_refill_en ||
    dcache_victim_queue_full;
assign dcache_dirty_tc = dcache_tag_dirty && dcache_hit_tc;

assign dcache_tagerr_tc = !lsu_tlb_bypass_df && tlb_hit_df && !dcache_tag_valid;
assign dcache_vced_err_tc = 1'b0;

wire [1:0] cacheop_pstate_rd = cacheop_tag_valid_rd ?
    (cacheop_tag_dirty_rd ? 2'b11 : 2'b10) : 2'b00;
always @(*) begin
    cacheop_taglo_rd = 64'd0;
    if (cacheop_req && cacheop_op == 3'd1)
        cacheop_taglo_rd = {32'd0, cacheop_tag_stored_rd, cacheop_paddr[12], cacheop_pstate_rd, 5'd0, 1'b0};
end
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) cacheop_done <= 1'b0;
    else cacheop_done <= cacheop_req;
end

assign cacheop_refill_block = dcache_miss_serviced_q || bus_dcache_refill_en ||
                              dcache_refill_settle2_q || dcache_victim_queue_full;

endmodule
