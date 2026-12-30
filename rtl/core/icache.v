// ============================================================================
// RICK-III 4k Processor Release
// RELEASE   : 0.1 (Pre-release)
// SOURCE    : rtl/core/icache.v
// ============================================================================
`timescale 1ns / 1ps

`include "rickiii_defines.vh"

`timescale 1ns / 1ps

module icache #(
    parameter ICACHE_SETS     = 256,
    parameter ICACHE_LINE_SZ  = 32
)(
    input  wire                     clk,
    input  wire                     rst_n,

    input  wire [63:0]              ifu_icache_addr_if,
    input  wire                     ifu_icache_req_if,
    input  wire                     ifu_icache_bypass_if,
    input  wire [63:0]              tlb_paddr_if,
    input  wire                     tlb_hit_if,
    input  wire                     endian_be,

    input  wire                     bus_icache_refill_en,
    input  wire [63:0]              bus_icache_refill_addr,
    input  wire [255:0]             bus_icache_refill_data,
    input  wire                     bus_icache_refill_full,
    input  wire [7:0]               bus_icache_refill_vidx,

    input  wire                     cacheop_req_i,
    input  wire                     cacheop_df_lookup,
    input  wire                     cacheop_abort,
    input  wire                     cacheop_is_d,
    input  wire [2:0]               cacheop_op,
    input  wire [63:0]              cacheop_addr,
    input  wire [63:0]              cacheop_paddr,
    input  wire [63:0]              cacheop_taglo,
    output reg  [63:0]              cacheop_taglo_rd,
    output reg                      cacheop_done,
    output wire                     icache_fill_req,
    output wire                     icache_fill_busy,

    output wire [31:0]              icache_data_is,
    output wire                     icache_hit_is,
    output wire                     icache_miss_is,
    output wire                     icache_refill_done_is,
    output wire                     icache_vcei_err_is,

    output wire                     icache_bypass_mode_is,
    output wire [31:0]              icache_bypass_data_is,
    output wire                     icache_bypass_valid_is,

    output wire                     icache_miss_req_is,
    output wire [63:0]              icache_miss_addr_is,
    output wire [7:0]               icache_ar_vidx
);

localparam IC_IDX_BITS    = $clog2(ICACHE_SETS);
localparam IC_OFFSET_BITS = $clog2(ICACHE_LINE_SZ);
localparam IC_TAG_BITS    = 24;
localparam TAG_ENTRY_WIDTH = 1 + IC_TAG_BITS;

wire [IC_IDX_BITS-1:0]   icache_virt_idx = ifu_icache_addr_if[IC_IDX_BITS+IC_OFFSET_BITS-1 : IC_OFFSET_BITS];
wire [IC_OFFSET_BITS-1:0]icache_byte_offset = ifu_icache_addr_if[IC_OFFSET_BITS-1:0];
wire [IC_TAG_BITS-1:0]   icache_phys_tag = tlb_paddr_if[35:12];

wire [IC_TAG_BITS-1:0]   icache_refill_phys_tag = bus_icache_refill_addr[35:12];

wire [IC_IDX_BITS-1:0]   icache_refill_idx = bus_icache_refill_vidx;

wire [63:0] icache_miss_paddr = tlb_paddr_if;
wire [63:0] icache_miss_addr_aligned = {icache_miss_paddr[63:IC_OFFSET_BITS], {IC_OFFSET_BITS{1'b0}}};

wire [TAG_ENTRY_WIDTH-1:0] icache_tag_rdata;
wire icache_tag_valid = icache_tag_rdata[TAG_ENTRY_WIDTH-1];
wire [IC_TAG_BITS-1:0] icache_tag_stored = icache_tag_rdata[IC_TAG_BITS-1:0];

wire icache_tag_match = icache_tag_valid && (icache_tag_stored == icache_phys_tag);

reg icache_bypass_was_1_q;
reg [2:0] icache_invalidate_cnt;
wire icache_bypass_falling = icache_bypass_was_1_q && !ifu_icache_bypass_if;

wire icache_tag_invalidate = (icache_invalidate_cnt != 3'd0) ||
                               icache_bypass_falling;

wire icache_disabled = ifu_icache_bypass_if;

wire [IC_IDX_BITS-1:0] cacheop_idx = cacheop_addr[IC_IDX_BITS+IC_OFFSET_BITS-1 : IC_OFFSET_BITS];
wire [IC_TAG_BITS-1:0] cacheop_tag = cacheop_paddr[35:12];
wire [TAG_ENTRY_WIDTH-1:0] cacheop_tag_rdata;

wire cacheop_req = cacheop_req_i && !cacheop_is_d;

wire cacheop_tag_rdonly = cacheop_req && (cacheop_op == 3'd1);

wire cacheop_uses_tag_port = cacheop_tag_rdonly ||
    (cacheop_req && ((cacheop_op == 3'd0) || (cacheop_op == 3'd2) || (cacheop_op == 3'd4)));

wire cacheop_tag_valid_rd = cacheop_tag_rdata[TAG_ENTRY_WIDTH-1];
wire [IC_TAG_BITS-1:0] cacheop_tag_stored_rd = cacheop_tag_rdata[IC_TAG_BITS-1:0];
wire cacheop_tag_hit = cacheop_tag_valid_rd && (cacheop_tag_stored_rd == cacheop_tag);
wire cacheop_tag_wr = cacheop_req && ((cacheop_op == 3'd0) || (cacheop_op == 3'd2) || (cacheop_op == 3'd4 && cacheop_tag_hit)) &&
    !cacheop_abort;

wire [1:0] icacheop_pstate_in = cacheop_taglo[7:6];
wire icacheop_tag_valid_wr = (icacheop_pstate_in != 2'b00);
wire [IC_TAG_BITS-1:0] icacheop_tag_tag_wr = cacheop_taglo[31:8];
wire [TAG_ENTRY_WIDTH-1:0] cacheop_tag_wdata = (cacheop_op == 3'd2) ? {icacheop_tag_valid_wr, icacheop_tag_tag_wr} : {TAG_ENTRY_WIDTH{1'b0}};

assign icache_hit_is = tlb_hit_if && icache_tag_match && ~icache_disabled &&
                       ~icache_tag_invalidate && ~bus_icache_refill_en &&
                       ~cacheop_uses_tag_port;

wire icache_tag_wen =
    (bus_icache_refill_en && bus_icache_refill_full) || icache_tag_invalidate || cacheop_tag_wr;
wire [TAG_ENTRY_WIDTH-1:0] icache_tag_wdata =
    cacheop_tag_wr ? cacheop_tag_wdata :
    icache_tag_invalidate ? {TAG_ENTRY_WIDTH{1'b0}} : {1'b1, icache_refill_phys_tag};

wire [IC_IDX_BITS-1:0] icache_tag_addr =
    (bus_icache_refill_en && bus_icache_refill_full) ? icache_refill_idx :
    cacheop_uses_tag_port ? cacheop_idx :
    icache_tag_invalidate ? icache_virt_idx :
    icache_virt_idx;

`RICKIII_ICACHE_TAGRAM_WRAPPER #(
    .ADDR_WIDTH(IC_IDX_BITS),
    .TAG_WIDTH(IC_TAG_BITS),
    .ENTRY_WIDTH(TAG_ENTRY_WIDTH)
) u_icache_tag_mem (
    .clk       (clk),
    .rst_n     (rst_n),
    .a_ren     (ifu_icache_req_if && !ifu_icache_bypass_if),
    .a_addr    (icache_tag_addr),
    .a_rdata   (icache_tag_rdata),
    .a_wen     (icache_tag_wen),
    .a_wdata   (icache_tag_wdata)
);

assign cacheop_tag_rdata = icache_tag_rdata;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        icache_bypass_was_1_q <= 1'b1;
        icache_invalidate_cnt <= 3'd0;
    end else begin
        icache_bypass_was_1_q <= ifu_icache_bypass_if;
        if (icache_bypass_falling)
            icache_invalidate_cnt <= 3'd7;
        else if (icache_invalidate_cnt != 3'd0)
            icache_invalidate_cnt <= icache_invalidate_cnt - 1'b1;
    end
end

wire [255:0] icache_data_out;

wire [IC_IDX_BITS-1:0] icache_data_rd_addr = icache_virt_idx;
wire [IC_IDX_BITS-1:0] icache_data_wr_addr = icache_refill_idx;
wire                   icache_data_wen = bus_icache_refill_en && bus_icache_refill_full;

wire [IC_IDX_BITS-1:0] icache_data_addr = icache_data_wen ? icache_data_wr_addr
                                                          : icache_data_rd_addr;

`RICKIII_ICACHE_DATARAM_WRAPPER #(
    .ADDR_WIDTH(IC_IDX_BITS),
    .DATA_WIDTH(256)
) u_icache_data_mem (
    .clk       (clk),
    .rst_n     (rst_n),
    .a_ren     (ifu_icache_req_if && !ifu_icache_bypass_if),
    .a_addr    (icache_data_addr),
    .a_rdata   (icache_data_out),
    .a_wen     (icache_data_wen),
    .a_wdata   (bus_icache_refill_data)
);

wire [1:0]  icache_dword_sel = icache_byte_offset[4:3];
wire [7:0] dword_bit_start = {icache_byte_offset[4:3], 3'd0} << 3;
wire [63:0] icache_dword_out = icache_data_out[dword_bit_start +: 64];

wire [31:0] icache_word_out = icache_hit_is ?
    (icache_byte_offset[2] ? icache_dword_out[63:32] : icache_dword_out[31:0]) :
    32'd0;

wire [31:0] icache_data_raw =
    icache_bypass_valid_is ? icache_bypass_data_is :
    icache_hit_is          ? icache_word_out :
                             32'd0;
wire [31:0] icache_data_be_swap = {icache_data_raw[7:0], icache_data_raw[15:8],
                                    icache_data_raw[23:16], icache_data_raw[31:24]};
assign icache_data_is = endian_be ? icache_data_be_swap : icache_data_raw;

assign icache_bypass_mode_is = ifu_icache_bypass_if;

wire [63:0] bypass_paddr_aligned = {tlb_paddr_if[63:3], 3'b000};
wire        bypass_addr_match    = ({bus_icache_refill_addr[63:3], 3'b000} == bypass_paddr_aligned);

reg [63:0] icache_bypass_dw_q;
reg [63:0] icache_bypass_dw_addr_q;
reg        icache_bypass_dw_valid_q;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        icache_bypass_dw_q      <= 64'd0;
        icache_bypass_dw_addr_q <= 64'd0;
        icache_bypass_dw_valid_q <= 1'b0;
    end else if (bus_icache_refill_en && icache_bypass_mode_is) begin

        icache_bypass_dw_q       <= bus_icache_refill_data[63:0];
        icache_bypass_dw_addr_q  <= {bus_icache_refill_addr[63:3], 3'b000};
        icache_bypass_dw_valid_q <= 1'b1;
    end
end
wire icache_bypass_dw_match =
    icache_bypass_dw_valid_q &&
    (icache_bypass_dw_addr_q == bypass_paddr_aligned);

wire [30:0] refill_line_addr =
    bus_icache_refill_addr[35:5];
wire [30:0] ifu_line_addr =
    tlb_paddr_if[35:5];
wire icache_refill_for_ifu = (refill_line_addr == ifu_line_addr);
assign icache_bypass_valid_is = ifu_icache_bypass_if
                                ? (icache_bypass_dw_match || (bus_icache_refill_en && bypass_addr_match))
                                : (bus_icache_refill_en && icache_refill_for_ifu);

wire [2:0] refill_word_idx = icache_byte_offset[4:2];
reg [31:0] icache_bypass_data_raw;
always @(*) begin
    if (ifu_icache_bypass_if) begin

        icache_bypass_data_raw = (bus_icache_refill_en && bypass_addr_match) ?
            (tlb_paddr_if[2] ? bus_icache_refill_data[63:32] : bus_icache_refill_data[31:0]) :
            (tlb_paddr_if[2] ? icache_bypass_dw_q[63:32] : icache_bypass_dw_q[31:0]);
    end else begin

        case (refill_word_idx)
            3'd0: icache_bypass_data_raw = bus_icache_refill_data[31:0];
            3'd1: icache_bypass_data_raw = bus_icache_refill_data[63:32];
            3'd2: icache_bypass_data_raw = bus_icache_refill_data[95:64];
            3'd3: icache_bypass_data_raw = bus_icache_refill_data[127:96];
            3'd4: icache_bypass_data_raw = bus_icache_refill_data[159:128];
            3'd5: icache_bypass_data_raw = bus_icache_refill_data[191:160];
            3'd6: icache_bypass_data_raw = bus_icache_refill_data[223:192];
            3'd7: icache_bypass_data_raw = bus_icache_refill_data[255:224];
            default: icache_bypass_data_raw = 32'd0;
        endcase
    end
end

wire [31:0] icache_bypass_data_swapped = {icache_bypass_data_raw[7:0], icache_bypass_data_raw[15:8],
                                          icache_bypass_data_raw[23:16], icache_bypass_data_raw[31:24]};
assign icache_bypass_data_is = endian_be ? icache_bypass_data_swapped : icache_bypass_data_raw;

assign icache_vcei_err_is = 1'b0;

assign icache_miss_is = !icache_hit_is && (icache_bypass_valid_is == 1'b0);

reg icache_refill_done_q;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) icache_refill_done_q <= 1'b0;
    else        icache_refill_done_q <= bus_icache_refill_en;
end
assign icache_refill_done_is = icache_refill_done_q;

wire [30:0] fill_line_addr =
    cacheop_paddr[35:5];
wire icache_refill_for_fill = (refill_line_addr == fill_line_addr);

reg cacheop_fill_done_q;

reg cacheop_fill_pending_q;

reg icache_bypass_q;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) icache_bypass_q <= 1'b0;
    else        icache_bypass_q <= ifu_icache_bypass_if;
end

wire cacheop_req_raw = (cacheop_req_i || cacheop_df_lookup) && !cacheop_is_d;
wire cacheop_fill_df = cacheop_req_raw && (cacheop_op == 3'd5);
wire cacheop_fill_done_eff = cacheop_fill_done_q && cacheop_req_i;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        cacheop_fill_pending_q <= 1'b0;
    end else if (cacheop_fill_pending_q && bus_icache_refill_en && icache_refill_for_fill) begin
        cacheop_fill_pending_q <= 1'b0;
    end else if (cacheop_fill_pending_q && (!cacheop_req || ifu_icache_bypass_if)) begin
        cacheop_fill_pending_q <= 1'b0;
    end else if (cacheop_fill_df && !cacheop_fill_pending_q &&
                 !cacheop_fill_done_eff && !ifu_icache_bypass_if && !cacheop_abort) begin
        cacheop_fill_pending_q <= 1'b1;
    end
end

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        cacheop_fill_done_q <= 1'b0;
    end else if (cacheop_fill_pending_q && bus_icache_refill_en && icache_refill_for_fill) begin
        cacheop_fill_done_q <= 1'b1;
    end else if (!cacheop_req) begin
        cacheop_fill_done_q <= 1'b0;
    end
end

wire cacheop_fill_active = cacheop_req && (cacheop_op == 3'd5);
assign icache_fill_req  = cacheop_fill_active && !ifu_icache_bypass_if && !cacheop_abort;

assign icache_ar_vidx = (cacheop_fill_active && !ifu_icache_bypass_if) ?
                        cacheop_idx : icache_virt_idx;

assign icache_fill_busy = ((cacheop_fill_active && !icache_bypass_q) || cacheop_fill_pending_q) &&
                          !cacheop_fill_done_q;
wire [63:0] cacheop_fill_addr = {cacheop_paddr[63:IC_OFFSET_BITS], {IC_OFFSET_BITS{1'b0}}};

assign icache_miss_req_is = (cacheop_fill_active && !ifu_icache_bypass_if) ?
    (cacheop_fill_active && !cacheop_fill_done_q && !bus_icache_refill_en && !cacheop_abort) :

    (icache_miss_is && !icache_refill_done_q && !bus_icache_refill_en && (tlb_hit_if == 1'b1));
assign icache_miss_addr_is = (cacheop_fill_active && !cacheop_fill_done_q) ? cacheop_fill_addr : icache_miss_paddr;

wire [1:0] icacheop_pstate_rd = cacheop_tag_valid_rd ? 2'b10 : 2'b00;
always @(*) begin
    cacheop_taglo_rd = 64'd0;
    if (cacheop_req && cacheop_op == 3'd1)
        cacheop_taglo_rd = {32'd0, cacheop_tag_stored_rd, icacheop_pstate_rd, 5'd0, 1'b0};
end
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) cacheop_done <= 1'b0;
    else cacheop_done <= cacheop_req;
end

endmodule
