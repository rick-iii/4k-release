// ============================================================================
// RICK-III 4k Processor Release
// RELEASE   : 0.1 (Pre-release)
// SOURCE    : rtl/core/bus.v
// ============================================================================
`timescale 1ns / 1ps

module bus (
    input  wire                     clk,
    input  wire                     rst_n,

    input  wire                     icache_bypass_mode_is,
    input  wire                     icache_miss_req_is,
    input  wire [63:0]              icache_miss_addr_is,
    input  wire [7:0]               icache_ar_vidx,
    input  wire                     icache_fill_req,
    input  wire                     dcache_miss_ds,
    input  wire                     dcache_miss_req_ds,
    input  wire                     dcache_miss_settle,
    input  wire [63:0]              dcache_miss_addr_ds,
    input  wire                     dcache_victim_req_ds,
    input  wire [63:0]              dcache_victim_addr_ds,
    input  wire [255:0]             dcache_victim_data_ds,
    input  wire [255:0]             dcache_victim_wstrb_ds,
    input  wire                     dcache_victim_is_miss,
    input  wire                     dcache_victim_is_cacheop,
    output wire                     dcache_victim_aw_done,
    input  wire                     pipe_flush_if,
    input  wire                     pipe_flush_ds,
    input  wire                     pipe_stall_ds,
    input  wire                     lsu_axireq_ds,
    input  wire [1:0]               lsu_axiburst_ds,
    input  wire [7:0]               lsu_axilen_ds,
    input  wire [63:0]              lsu_axiaddr_ds,
    input  wire [2:0]               lsu_axisize_ds,
    input  wire [63:0]              lsu_axiwdata_ds,
    input  wire [7:0]               lsu_axiwstrb_ds,
    input  wire                     lsu_axiwe_ds,
    input  wire                     lsu_store_seq_ds,
    input  wire                     lsu_tc_load_pending,
    input  wire [63:0]              lsu_tc_load_addr,
    input  wire [2:0]               lsu_tc_load_size,
    input  wire                     lsu_store_tc,

    input  wire                     pipe_endian_be_rf,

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
    output wire                     m_axi_rready,

    output reg                      bus_icache_refill_en,
    output wire [63:0]              bus_icache_refill_addr,
    output wire [255:0]             bus_icache_refill_data,
    output reg                      bus_icache_refill_full,
    output wire [7:0]               bus_icache_refill_vidx,
    output reg                      bus_dcache_refill_en,
    output wire [63:0]              bus_dcache_refill_addr,
    output wire [255:0]             bus_dcache_refill_data,
    output wire                     bus_dcache_wb_ack,

    output wire [63:0]              bus_rdata_ds,
    output wire [63:0]              bus_rdata_addr_ds,
    output wire [2:0]               bus_rdata_size_ds,
    output wire                     bus_rvalid_ds,
    output wire                     bus_wack_tc,
    output wire                     bus_store_done_tc,

    output wire                     bus_store_pending,
    output wire [63:0]              bus_store_addr,
    output wire [63:0]              bus_store_data,
    output wire [7:0]               bus_store_wstrb,

    output wire                     bus_store_in_flight,

    output wire                     bus_lsu_store_stall_ds,

    output wire                     bus_err_i_is,
    output wire                     bus_err_d_tc
);

localparam AXI_ID_WIDTH = 4;
localparam AXI_USER_WIDTH = 4;
localparam AXI_CACHE = 4'b0011;
localparam AXI_PROT = 3'b010;
localparam CACHE_LINE_BYTES = 32;
localparam CACHE_LINE_BITS  = 256;
localparam BEATS_PER_LINE   = 4;

reg victim_wb_pending_q;

reg victim_aw_valid_q;

reg dcache_miss_serviced_q;

reg resp_pending_valid_q;
wire bus_aw_req_dcache_victim = dcache_victim_req_ds;

wire bus_aw_req_lsu = lsu_axiwe_ds;

wire bus_ar_req_icache = icache_miss_req_is;

reg        dcache_miss_ar_pending_q;
reg [63:0] dcache_miss_ar_addr_q;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        dcache_miss_ar_pending_q <= 1'b0;
        dcache_miss_ar_addr_q    <= 64'd0;
    end else if (m_axi_arvalid && m_axi_arready && (m_axi_arid == 4'd1)) begin
        dcache_miss_ar_pending_q <= 1'b0;
    end else if (dcache_miss_req_ds && !dcache_miss_serviced_q && !dcache_miss_ar_pending_q &&
                 !pipe_flush_ds) begin

        dcache_miss_ar_pending_q <= 1'b1;
        dcache_miss_ar_addr_q    <= dcache_miss_addr_ds;
    end
end

wire bus_ar_req_dcache = dcache_miss_ar_pending_q ||
                         (dcache_miss_req_ds && !pipe_flush_ds);

reg lsu_store_pending_q;

wire bus_ar_req_lsu_raw = lsu_axireq_ds && !lsu_axiwe_ds && !pipe_flush_ds;
reg        ar_lsu_pending_q;
reg [63:0] ar_lsu_addr_shadow;
reg [2:0]  ar_lsu_size_shadow;
reg [7:0]  ar_lsu_len_shadow;
reg [1:0]  ar_lsu_burst_shadow;

reg        lsu_ar_resp_q;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        ar_lsu_pending_q  <= 1'b0;
        ar_lsu_addr_shadow <= 64'd0;
        ar_lsu_size_shadow <= 3'd0;
        ar_lsu_len_shadow  <= 8'd0;
        ar_lsu_burst_shadow <= 2'd0;
        lsu_ar_resp_q     <= 1'b0;
    end else begin

        if (m_axi_rvalid && m_axi_rready && (m_axi_rid == 4'd2))
            lsu_ar_resp_q <= 1'b1;

        if (bus_ar_req_lsu_raw && !ar_lsu_pending_q) begin
            ar_lsu_pending_q   <= 1'b1;
            ar_lsu_addr_shadow <= lsu_axiaddr_ds;
            ar_lsu_size_shadow <= lsu_axisize_ds;
            ar_lsu_len_shadow  <= lsu_axilen_ds;
            ar_lsu_burst_shadow <= lsu_axiburst_ds;
            lsu_ar_resp_q      <= 1'b0;
        end

        else if (bus_ar_req_lsu_raw && ar_lsu_pending_q &&
                 ((lsu_axiaddr_ds != ar_lsu_addr_shadow) ||
                  (lsu_axisize_ds != ar_lsu_size_shadow)) &&
                 (lsu_ar_resp_q || !lsu_tc_load_pending) &&
                 !(lsu_tc_load_pending &&
                   (lsu_tc_load_addr == ar_lsu_addr_shadow) &&
                   (lsu_tc_load_size == ar_lsu_size_shadow))) begin
            ar_lsu_addr_shadow <= lsu_axiaddr_ds;
            ar_lsu_size_shadow <= lsu_axisize_ds;
            ar_lsu_len_shadow  <= lsu_axilen_ds;
            ar_lsu_burst_shadow <= lsu_axiburst_ds;
            lsu_ar_resp_q      <= 1'b0;
        end

        else if (!bus_ar_req_lsu_raw && lsu_tc_load_pending &&
                 ((lsu_tc_load_addr != ar_lsu_addr_shadow) ||
                  (lsu_tc_load_size != ar_lsu_size_shadow))) begin
            ar_lsu_pending_q   <= 1'b1;
            ar_lsu_addr_shadow <= lsu_tc_load_addr;
            ar_lsu_size_shadow <= lsu_tc_load_size;
            lsu_ar_resp_q      <= 1'b0;
        end

    end
end

wire bus_ar_req_lsu =
    ar_lsu_pending_q && !lsu_store_pending_q && !lsu_store_tc && !victim_wb_pending_q &&
    (((bus_ar_req_lsu_raw) &&
      (lsu_axiaddr_ds == ar_lsu_addr_shadow) &&
      (lsu_axisize_ds == ar_lsu_size_shadow)) ||
     ((lsu_tc_load_pending) &&
      (lsu_tc_load_addr == ar_lsu_addr_shadow) &&
      (lsu_tc_load_size == ar_lsu_size_shadow)));

wire [1:0] bus_aw_sel =
    (bus_aw_req_lsu           == 1'b1) ? 2'd2 :
    (bus_aw_req_dcache_victim == 1'b1) ? 2'd3 : 2'd0;

reg [1:0] rr_flag;

wire [1:0] bus_ar_sel =
    (rr_flag == 2'd0) ?

        ((bus_ar_req_icache == 1'b1) ? 2'd0 :
         (bus_ar_req_dcache == 1'b1) ? 2'd1 :
         (bus_ar_req_lsu    == 1'b1) ? 2'd2 : 2'd0) :
    (rr_flag == 2'd1) ?

        ((bus_ar_req_dcache == 1'b1) ? 2'd1 :
         (bus_ar_req_lsu    == 1'b1) ? 2'd2 :
         (bus_ar_req_icache == 1'b1) ? 2'd0 : 2'd0) :

        ((bus_ar_req_lsu    == 1'b1) ? 2'd2 :
         (bus_ar_req_icache == 1'b1) ? 2'd0 :
         (bus_ar_req_dcache == 1'b1) ? 2'd1 : 2'd0);

wire [63:0] bus_aw_addr_raw =
    (bus_aw_sel == 2'd2) ? lsu_axiaddr_ds :
                            dcache_victim_addr_ds;

wire [63:0] bus_ar_addr_raw =
    (bus_ar_sel == 2'd0) ? icache_miss_addr_is :
    (bus_ar_sel == 2'd1) ? (dcache_miss_ar_pending_q ? dcache_miss_ar_addr_q
                                                      : dcache_miss_addr_ds) :
                            ar_lsu_addr_shadow;

wire [63:0] bus_aw_addr = (bus_aw_sel == 2'd3) ? (bus_aw_addr_raw & ~31) :
                          (bus_aw_sel == 2'd2) ? (bus_aw_addr_raw & ~7)  :
                          bus_aw_addr_raw;
wire [63:0] bus_ar_addr = ((bus_ar_sel == 2'd0) && icache_bypass_mode_is && !icache_fill_req) ? (bus_ar_addr_raw & ~7)  :
                          ((bus_ar_sel == 2'd0) || (bus_ar_sel == 2'd1)) ? (bus_ar_addr_raw & ~31) :
                          bus_ar_addr_raw;

wire [3:0] bus_aw_id =
    (bus_aw_sel == 2'd2) ? 4'd2 :
                            4'd3;

wire [3:0] bus_ar_id =
    (bus_ar_sel == 2'd0) ? 4'd0 :
    (bus_ar_sel == 2'd1) ? 4'd1 :
                            4'd2;

wire [7:0] bus_aw_len = (bus_aw_sel == 2'd3) ? 8'd3 : 8'd0;
wire [7:0] bus_ar_len = ((icache_bypass_mode_is == 1'b1) && (bus_ar_sel == 2'd0) && !icache_fill_req) ? 8'd0 :
    ((bus_ar_sel == 2'd0 || bus_ar_sel == 2'd1) ? 8'd3 :
                                                    ar_lsu_len_shadow);

wire aw_lsu_req = lsu_axiwe_ds;
reg  aw_lsu_req_r;
reg  aw_lsu_done_q;
reg  aw_lsu_issued_q;

reg        aw_lsu_valid_q, w_lsu_valid_q;
reg [63:0] w_lsu_data_q;
reg [7:0]  w_lsu_strb_q;
reg [3:0]  m_axi_awid_lsu_q;
reg [63:0] m_axi_awaddr_lsu_q;
reg [7:0]  m_axi_awlen_lsu_q;

reg [63:0] aw_lsu_data_shadow;
reg [7:0]  aw_lsu_strb_shadow;
reg [3:0]  aw_lsu_id_shadow;
reg [63:0] aw_lsu_addr_shadow;
reg [7:0]  aw_lsu_len_shadow;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        aw_lsu_data_shadow  <= 64'd0;
        aw_lsu_strb_shadow  <= 8'd0;
        aw_lsu_id_shadow    <= 4'd0;
        aw_lsu_addr_shadow  <= 64'd0;
        aw_lsu_len_shadow   <= 8'd0;
    end else if (aw_lsu_req && !pipe_flush_ds) begin
        aw_lsu_data_shadow  <= lsu_axiwdata_ds;
        aw_lsu_strb_shadow  <= lsu_axiwstrb_ds;
        aw_lsu_id_shadow    <= bus_aw_id;
        aw_lsu_addr_shadow  <= bus_aw_addr;
        aw_lsu_len_shadow   <= bus_aw_len;
    end
end

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        aw_lsu_req_r        <= 1'b0;
        aw_lsu_done_q       <= 1'b0;
        aw_lsu_issued_q     <= 1'b0;
        aw_lsu_valid_q      <= 1'b0;
        w_lsu_valid_q       <= 1'b0;
        m_axi_awid_lsu_q    <= 4'd0;
        m_axi_awaddr_lsu_q  <= 64'd0;
        m_axi_awlen_lsu_q   <= 8'd0;
        w_lsu_data_q        <= 64'd0;
        w_lsu_strb_q        <= 8'd0;
    end else begin
        aw_lsu_req_r <= aw_lsu_req && !pipe_flush_ds;

        if (!aw_lsu_req || !pipe_stall_ds)
            aw_lsu_done_q <= 1'b0;

        if (!aw_lsu_req)
            aw_lsu_issued_q <= 1'b0;
        else if (aw_lsu_issued_q && aw_lsu_req &&
                 ((lsu_axiaddr_ds[63:3] != m_axi_awaddr_lsu_q[63:3]) ||
                  (lsu_axiwstrb_ds != w_lsu_strb_q) ||
                  (lsu_axiwdata_ds != w_lsu_data_q)))
            aw_lsu_issued_q <= 1'b0;

        if (aw_lsu_req_r && !aw_lsu_valid_q && !aw_lsu_issued_q &&
            !lsu_tc_load_pending && !victim_wb_pending_q && !victim_aw_valid_q &&
            !pipe_flush_ds) begin
            aw_lsu_valid_q     <= 1'b1;
            w_lsu_valid_q      <= 1'b1;
            aw_lsu_issued_q    <= 1'b1;
            w_lsu_data_q       <= aw_lsu_data_shadow;
            w_lsu_strb_q       <= aw_lsu_strb_shadow;
            m_axi_awid_lsu_q   <= aw_lsu_id_shadow;
            m_axi_awaddr_lsu_q <= aw_lsu_addr_shadow;
            m_axi_awlen_lsu_q  <= aw_lsu_len_shadow;
        end

        if (aw_lsu_valid_q && m_axi_awready) begin
            aw_lsu_valid_q <= 1'b0;
            if (!w_lsu_valid_q) aw_lsu_done_q <= 1'b1;
        end
        if (w_lsu_valid_q && m_axi_wready) begin
            w_lsu_valid_q <= 1'b0;
            if (!aw_lsu_valid_q) aw_lsu_done_q <= 1'b1;
        end
        if (aw_lsu_valid_q && m_axi_awready && w_lsu_valid_q && m_axi_wready)
            aw_lsu_done_q <= 1'b1;
    end
end

wire lsu_wr_inflight = aw_lsu_valid_q || w_lsu_valid_q;
reg victim_aw_issued_q;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n)
        victim_aw_issued_q <= 1'b0;
    else if (victim_wb_pending_q && bus_dcache_wb_ack)
        victim_aw_issued_q <= 1'b0;
    else if (m_axi_awvalid && m_axi_awready && (m_axi_awid == 4'd3) &&
             !lsu_wr_inflight)
        victim_aw_issued_q <= 1'b1;
end

reg victim_installed_q;
wire victim_miss_pending = dcache_victim_req_ds && dcache_victim_is_miss;
wire victim_wb_ready = !victim_miss_pending || victim_installed_q;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) victim_installed_q <= 1'b0;

    else if (!victim_miss_pending)  victim_installed_q <= 1'b0;
    else if (bus_dcache_refill_en)  victim_installed_q <= 1'b1;
end

reg [3:0]  victim_aw_id_q;
reg [63:0] victim_aw_addr_q;
reg [7:0]  victim_aw_len_q;
reg [255:0] victim_aw_data_shadow;
reg [31:0]  victim_aw_strb_shadow;

wire victim_aw_set =
    (bus_aw_sel == 2'd3) && dcache_victim_req_ds && !victim_aw_valid_q &&
    !lsu_wr_inflight && victim_wb_ready;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        victim_aw_valid_q <= 1'b0;
        victim_aw_id_q    <= 4'd0;
        victim_aw_addr_q  <= 64'd0;
        victim_aw_len_q   <= 8'd0;
        victim_aw_data_shadow  <= 256'd0;
        victim_aw_strb_shadow  <= 32'd0;
    end else if (victim_aw_issued_q || !dcache_victim_req_ds) begin
        victim_aw_valid_q <= 1'b0;
    end else if (victim_aw_set) begin
        victim_aw_valid_q <= 1'b1;
        victim_aw_id_q    <= 4'd3;
        victim_aw_addr_q  <= bus_aw_addr;
        victim_aw_len_q   <= 8'd3;

        victim_aw_data_shadow <= dcache_victim_data_ds;
        victim_aw_strb_shadow <= dcache_victim_wstrb_ds;
    end
end

wire victim_aw_present = victim_aw_valid_q && !victim_aw_issued_q;

reg victim_aw_cacheop_q;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n)
        victim_aw_cacheop_q <= 1'b0;
    else if (victim_aw_set)
        victim_aw_cacheop_q <= dcache_victim_is_cacheop;
end
assign m_axi_awvalid = aw_lsu_valid_q ? 1'b1 : victim_aw_present;
assign m_axi_awid    = lsu_wr_inflight ? m_axi_awid_lsu_q :
                       victim_aw_present ? victim_aw_id_q   : m_axi_awid_lsu_q;
assign m_axi_awaddr  = lsu_wr_inflight ? m_axi_awaddr_lsu_q :
                       victim_aw_present ? victim_aw_addr_q : m_axi_awaddr_lsu_q;
assign m_axi_awlen   = lsu_wr_inflight ? m_axi_awlen_lsu_q :
                       victim_aw_present ? victim_aw_len_q  : m_axi_awlen_lsu_q;

assign m_axi_awsize  = (bus_aw_sel == 2'd3) ? 3'd3 : 3'd3;
assign m_axi_awburst = 2'd1;
assign m_axi_awlock  = 1'b0;
assign m_axi_awcache = AXI_CACHE;
assign m_axi_awprot  = AXI_PROT;
assign m_axi_awqos   = 4'd0;
assign m_axi_awuser  = 4'd0;

wire [2:0] bus_ar_size  = (bus_ar_sel == 2'd2) ? ar_lsu_size_shadow : 3'd3;
wire [1:0] bus_ar_burst = (bus_ar_sel == 2'd2) ? ar_lsu_burst_shadow : 2'd1;
assign m_axi_arlock  = 1'b0;
assign m_axi_arcache = AXI_CACHE;
assign m_axi_arprot  = AXI_PROT;
assign m_axi_arqos   = 4'd0;
assign m_axi_aruser  = 4'd0;

reg icache_refill_in_progress;
reg dcache_refill_in_progress;
reg [63:0] dcache_refill_addr_q;

wire ar_handshake = m_axi_arvalid & m_axi_arready;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n)
        rr_flag <= 2'd0;
    else if (ar_handshake)
        rr_flag <= (rr_flag == 2'd2) ? 2'd0 : rr_flag + 2'd1;
end

always @(posedge clk or negedge rst_n) begin
    if (!rst_n)
        dcache_miss_serviced_q <= 1'b0;

    else if (ar_handshake && m_axi_arid == 4'd1)
        dcache_miss_serviced_q <= 1'b1;

    else if (dcache_miss_settle)
        dcache_miss_serviced_q <= 1'b0;
end

always @(posedge clk or negedge rst_n) begin
    if (!rst_n)
        victim_wb_pending_q <= 1'b0;
    else if (m_axi_awvalid && m_axi_awready && (m_axi_awid == 4'd3) &&
             !lsu_wr_inflight)
        victim_wb_pending_q <= 1'b1;
    else if (bus_dcache_wb_ack)
        victim_wb_pending_q <= 1'b0;
end

assign dcache_victim_aw_done = m_axi_awvalid && m_axi_awready && (m_axi_awid == 4'd3) && !victim_wb_pending_q && !lsu_wr_inflight && victim_aw_cacheop_q;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n)
        lsu_store_pending_q <= 1'b0;
    else if (m_axi_bvalid && m_axi_bready && (m_axi_bid == 4'd2))
        lsu_store_pending_q <= 1'b0;
    else if (aw_lsu_valid_q || w_lsu_valid_q)
        lsu_store_pending_q <= 1'b1;
end

wire bus_write_in_flight = lsu_store_pending_q || victim_wb_pending_q;

wire dcache_ar_write_conflict =
    bus_write_in_flight ||
    victim_aw_valid_q;

wire ar_req_raw =

    (bus_ar_sel == 2'd0) ? (icache_miss_req_is && !bus_write_in_flight) :
    (bus_ar_sel == 2'd1) ? (bus_ar_req_dcache && !dcache_miss_serviced_q &&
                             !dcache_ar_write_conflict) :
                             (bus_ar_req_lsu && !pipe_flush_ds);

reg [3:0] resp_pending_id_q;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        resp_pending_valid_q <= 1'b0;
        resp_pending_id_q    <= 4'd0;
    end else if (ar_handshake) begin
        resp_pending_valid_q <= 1'b1;
        resp_pending_id_q    <= bus_ar_id;
    end else if (m_axi_rvalid && m_axi_rready && m_axi_rlast) begin
        resp_pending_valid_q <= 1'b0;
    end
end

wire ar_id_conflict = resp_pending_valid_q;

reg m_axi_arvalid_q;
reg [3:0]  m_axi_arid_q;
reg [63:0] m_axi_araddr_q;

reg [7:0]  icache_refill_vidx_q;
reg [7:0]  icache_refill_done_vidx_q;

reg [7:0]  m_axi_arlen_q;
reg [2:0]  m_axi_arsize_q;
reg [1:0]  m_axi_arburst_q;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        m_axi_arvalid_q <= 1'b0;
        m_axi_arid_q    <= 4'd0;
        m_axi_araddr_q  <= 64'd0;
        m_axi_arlen_q   <= 8'd0;
        m_axi_arsize_q  <= 3'd0;
        m_axi_arburst_q <= 2'd0;
        icache_refill_vidx_q <= 8'd0;

    end else if (ar_handshake) begin
        m_axi_arvalid_q <= 1'b0;
    end else if (ar_req_raw && !ar_id_conflict && !m_axi_arvalid_q) begin
        m_axi_arvalid_q <= 1'b1;
        m_axi_arid_q    <= bus_ar_id;
        m_axi_araddr_q  <= bus_ar_addr;
        m_axi_arlen_q   <= bus_ar_len;
        m_axi_arsize_q  <= bus_ar_size;
        m_axi_arburst_q <= bus_ar_burst;

        if (bus_ar_id == 4'd0)
            icache_refill_vidx_q <= icache_ar_vidx;
    end
end

assign m_axi_arvalid = m_axi_arvalid_q;
assign m_axi_arid    = m_axi_arvalid_q ? m_axi_arid_q   : bus_ar_id;
assign m_axi_araddr  = m_axi_arvalid_q ? m_axi_araddr_q : bus_ar_addr;
assign m_axi_arlen   = m_axi_arvalid_q ? m_axi_arlen_q  : bus_ar_len;
assign m_axi_arsize  = m_axi_arvalid_q ? m_axi_arsize_q  : bus_ar_size;
assign m_axi_arburst = m_axi_arvalid_q ? m_axi_arburst_q : bus_ar_burst;

reg [1:0]  w_beat_q;
reg [3:0]  w_id_q;
reg        w_valid_q;
reg [7:0]  w_len_q;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        w_beat_q  <= 2'd0;
        w_id_q    <= 4'd0;
        w_valid_q <= 1'b0;
        w_len_q   <= 8'd0;
    end else begin
        if (victim_aw_valid_q && m_axi_awvalid && m_axi_awready && !w_valid_q &&
            !lsu_wr_inflight) begin
            w_beat_q  <= 2'd0;
            w_id_q    <= 4'd3;
            w_valid_q <= 1'b1;
            w_len_q   <= 8'd3;
        end else if (m_axi_wready && w_valid_q) begin
            if ({6'b0, w_beat_q} == w_len_q)
                w_valid_q <= 1'b0;
            else
                w_beat_q <= w_beat_q + 1'd1;
        end
    end
end

reg [63:0] w_data_mux;
reg [7:0]  w_strb_mux;
always @* begin

    if (lsu_wr_inflight) begin
        w_data_mux = w_lsu_data_q;
        w_strb_mux = w_lsu_strb_q;
    end else if (w_valid_q) begin
        case (w_beat_q)
            2'd0: w_data_mux = victim_aw_data_shadow[63:0];
            2'd1: w_data_mux = victim_aw_data_shadow[127:64];
            2'd2: w_data_mux = victim_aw_data_shadow[191:128];
            2'd3: w_data_mux = victim_aw_data_shadow[255:192];
            default: w_data_mux = 64'd0;
        endcase
        case (w_beat_q)
            2'd0: w_strb_mux = victim_aw_strb_shadow[7:0];
            2'd1: w_strb_mux = victim_aw_strb_shadow[15:8];
            2'd2: w_strb_mux = victim_aw_strb_shadow[23:16];
            2'd3: w_strb_mux = victim_aw_strb_shadow[31:24];
            default: w_strb_mux = 8'd0;
        endcase
    end else begin
        w_data_mux = 64'd0;
        w_strb_mux = 8'd0;
    end
end

assign m_axi_wdata      = w_data_mux;
assign m_axi_wstrb      = w_strb_mux;

assign m_axi_wlast      = lsu_wr_inflight ? 1'b1 :
                          (w_valid_q && ({6'b0, w_beat_q} == w_len_q));
assign m_axi_wuser      = 4'd0;

assign m_axi_wvalid     = w_lsu_valid_q ? 1'b1 :
                          (w_valid_q && !lsu_wr_inflight);

reg [3:0]  b_id_q;
reg        b_valid_q;
reg [1:0]  b_resp_q;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        b_id_q <= 4'd0; b_valid_q <= 1'b0; b_resp_q <= 2'd0;
    end else if (m_axi_bvalid && m_axi_bready) begin
        b_id_q <= m_axi_bid;
        b_valid_q <= 1'b1;
        b_resp_q <= m_axi_bresp;
    end else if ((b_id_q == 4'd2) || (b_id_q == 4'd3 && bus_dcache_wb_ack)) begin
        b_valid_q <= 1'b0;
    end
end

assign m_axi_bready = ~b_valid_q ||
                      (b_id_q == 4'd2) || (b_id_q == 4'd3 && bus_dcache_wb_ack);

reg        icache_stale_read_q;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        icache_stale_read_q <= 1'b0;
    end else if (ar_handshake && m_axi_arid == 4'd0) begin
        icache_stale_read_q <= 1'b0;
    end else if (pipe_flush_if) begin

        icache_stale_read_q <= 1'b1;
    end
end

reg [1:0]  icache_refill_beat;
reg        icache_refill_beat_rx;
reg [255:0] icache_data_q;
reg        icache_bypass_refill_q;
reg [63:0] icache_refill_addr_q;

reg [63:0] icache_refill_done_addr_q;

reg [1:0]  dcache_refill_beat;
reg [255:0] dcache_data_q;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin

        icache_refill_beat <= 2'd0;
        icache_refill_beat_rx <= 1'b0;
        icache_refill_in_progress <= 1'b0;
        icache_data_q <= 256'd0;
        icache_bypass_refill_q <= 1'b0;

        dcache_refill_beat <= 2'd0;
        dcache_refill_in_progress <= 1'b0;
        dcache_data_q <= 256'd0;
    end else begin

        if (ar_req_raw && !ar_id_conflict && !m_axi_arvalid_q &&
            bus_ar_id == 4'd0 && (!icache_bypass_mode_is || icache_fill_req) &&
            !icache_refill_in_progress) begin
            icache_refill_in_progress <= 1'b1;
            icache_refill_beat       <= 2'd0;
            icache_refill_beat_rx    <= 1'b0;
            icache_bypass_refill_q  <= icache_bypass_mode_is && !icache_fill_req;
            icache_refill_addr_q    <= bus_ar_addr;
        end

        if (ar_handshake && m_axi_arid == 4'd0 &&
            !(icache_refill_in_progress && icache_refill_beat_rx)) begin
            icache_refill_in_progress <= 1'b1;
            icache_refill_beat       <= 2'd0;
            icache_refill_beat_rx    <= 1'b0;
            icache_bypass_refill_q  <= icache_bypass_mode_is && !icache_fill_req;

            icache_refill_addr_q    <= m_axi_araddr_q;
        end
        if (ar_handshake && m_axi_arid == 4'd1) begin
            dcache_refill_in_progress <= 1'b1;
            dcache_refill_beat       <= 2'd0;
            dcache_refill_addr_q     <= m_axi_araddr_q;
        end

        if (icache_refill_in_progress && m_axi_rvalid && m_axi_rready && m_axi_rid == 4'd0) begin
            icache_refill_beat_rx <= 1'b1;
            case (icache_refill_beat)
                2'd0: icache_data_q[63:0]   <= m_axi_rdata;
                2'd1: icache_data_q[127:64] <= m_axi_rdata;
                2'd2: icache_data_q[191:128]<= m_axi_rdata;
                2'd3: icache_data_q[255:192]<= m_axi_rdata;
            endcase
            if (m_axi_rlast) begin
                icache_refill_in_progress <= 1'b0;

                icache_refill_done_addr_q <= icache_refill_addr_q;
                icache_refill_done_vidx_q <= icache_refill_vidx_q;
            end
            else icache_refill_beat <= icache_refill_beat + 1'd1;
        end

        if (dcache_refill_in_progress && m_axi_rvalid && m_axi_rready && m_axi_rid == 4'd1) begin
            case (dcache_refill_beat)
                2'd0: dcache_data_q[63:0]   <= m_axi_rdata;
                2'd1: dcache_data_q[127:64] <= m_axi_rdata;
                2'd2: dcache_data_q[191:128]<= m_axi_rdata;
                2'd3: dcache_data_q[255:192]<= m_axi_rdata;
            endcase
            if (m_axi_rlast) dcache_refill_in_progress <= 1'b0;
            else dcache_refill_beat <= dcache_refill_beat + 1'd1;
        end
    end
end

assign m_axi_rready = 1'b1;

assign bus_rdata_ds = m_axi_rdata;
assign bus_rvalid_ds = (m_axi_rid == 4'd2 && m_axi_rvalid && m_axi_rready);

assign bus_rdata_addr_ds = m_axi_araddr_q;

assign bus_rdata_size_ds = m_axi_arsize_q;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        bus_icache_refill_en <= 1'b0;
        bus_icache_refill_full <= 1'b0;
    end else begin
        bus_icache_refill_en <=
            icache_refill_in_progress &&
            (m_axi_rvalid == 1'b1) &&
            (m_axi_rready == 1'b1) &&
            (m_axi_rid == 4'd0) &&
            (m_axi_rlast == 1'b1);
        bus_icache_refill_full <=
            icache_refill_in_progress &&
            (m_axi_rvalid == 1'b1) &&
            (m_axi_rready == 1'b1) &&
            (m_axi_rid == 4'd0) &&
            (m_axi_rlast == 1'b1) &&
            (icache_bypass_refill_q == 1'b0);
    end
end
assign bus_icache_refill_addr = icache_refill_done_addr_q;
assign bus_icache_refill_vidx = icache_refill_done_vidx_q;
assign bus_icache_refill_data = icache_data_q;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        bus_dcache_refill_en <= 1'b0;
    end else begin
        bus_dcache_refill_en <=
            dcache_refill_in_progress &&
            m_axi_rvalid &&
            m_axi_rready &&
            m_axi_rid == 4'd1 &&
            m_axi_rlast;
    end
end

assign bus_dcache_refill_addr = dcache_refill_addr_q;
assign bus_dcache_refill_data = dcache_data_q;

assign bus_dcache_wb_ack = (b_id_q == 4'd3) && b_valid_q;

assign bus_store_done_tc = aw_lsu_done_q;
assign bus_wack_tc = (b_id_q == 4'd2) && b_valid_q;

wire store_b_done = (b_id_q == 4'd2) && b_valid_q;
assign bus_store_pending = aw_lsu_done_q && !store_b_done && !aw_lsu_valid_q && !w_lsu_valid_q;
assign bus_store_addr    = aw_lsu_addr_shadow;
assign bus_store_data    = aw_lsu_data_shadow;
assign bus_store_wstrb   = aw_lsu_strb_shadow;

assign bus_store_in_flight = aw_lsu_valid_q || w_lsu_valid_q || lsu_store_pending_q;

assign bus_err_i_is = (m_axi_rid == 4'd0) && m_axi_rvalid && m_axi_rready && (m_axi_rresp != 2'd0);
assign bus_err_d_tc = ((m_axi_rid == 4'd1) || (m_axi_rid == 4'd2)) && m_axi_rvalid && m_axi_rready && (m_axi_rresp != 2'd0);

assign bus_lsu_store_stall_ds = aw_lsu_req && (
    !aw_lsu_issued_q ||
    (lsu_axiaddr_ds[63:3] != m_axi_awaddr_lsu_q[63:3]) ||
    (lsu_axiwstrb_ds      != w_lsu_strb_q) ||
    (lsu_axiwdata_ds      != w_lsu_data_q));

endmodule
