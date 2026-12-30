`timescale 1ns / 1ps

module rickiii_wrapper (
    input  logic clk,
    input  logic rst_n,
    input  logic endian
);

// ---------- Timer interrupt generator ----------
// Generates a periodic hardware interrupt on int_hw[0] (IP[2])
// every TIMER_PERIOD cycles, controllable via plusarg.
localparam int DEFAULT_TIMER_PERIOD = 50; // 50 cycles = 1000ns = 1us
int timer_period;
int timer_count;
logic timer_irq;

initial begin
    timer_period = DEFAULT_TIMER_PERIOD;
    if ($value$plusargs("TIMER_PERIOD=%d", timer_period)) begin
        $display("[TB] Timer period set to %0d cycles", timer_period);
    end
    timer_count = 0;
    timer_irq = 1'b0;
end

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        timer_count <= 0;
        timer_irq <= 1'b0;
    end else begin
        if (timer_count >= timer_period) begin
            timer_count <= 0;
            timer_irq <= 1'b1; // assert for one cycle
        end else begin
            timer_count <= timer_count + 1;
            timer_irq <= 1'b0;
        end
    end
end

// Interrupt wires: hw[5:0] = {0, 0, 0, 0, 0, timer_irq}.  (The SW-interrupt
// input int_sw was dropped from rickiii_top with the dead-port cleanup; the
// wrapper was missed and then failed to elaborate.)
wire [5:0] int_hw = {5'b00000, timer_irq};

// ---------- AXI Parameters ----------
localparam AXI_DATA_WIDTH = 64;
localparam AXI_ADDR_WIDTH = 64;
localparam AXI_ID_WIDTH   = 4;
localparam AXI_STRB_WIDTH = AXI_DATA_WIDTH / 8;  // 8
localparam AXI_USER_WIDTH = 4;
localparam SRAM_ADDR_WIDTH = 16;

// ---------- AXI Signals (Unified Bus) ----------
// All signals are driven directly by Rick-III; no bus merging needed.
wire [AXI_ID_WIDTH-1:0]   axi_awid;
wire [AXI_ADDR_WIDTH-1:0] axi_awaddr;
wire [7:0]                axi_awlen;
wire [2:0]                axi_awsize;
wire [1:0]                axi_awburst;
wire                      axi_awlock;
wire [3:0]                axi_awcache;
wire [2:0]                axi_awprot;
wire [3:0]                axi_awqos;
wire [AXI_USER_WIDTH-1:0] axi_awuser;
wire                      axi_awvalid;
wire                      axi_awready;

wire [AXI_DATA_WIDTH-1:0] axi_wdata;
wire [AXI_STRB_WIDTH-1:0] axi_wstrb;
wire                      axi_wlast;
wire [AXI_USER_WIDTH-1:0] axi_wuser;
wire                      axi_wvalid;
wire                      axi_wready;

wire [AXI_ID_WIDTH-1:0]   axi_bid;
wire [1:0]                axi_bresp;
wire [AXI_USER_WIDTH-1:0] axi_buser;
wire                      axi_bvalid;
wire                      axi_bready;

// Crossbar slave-side B nets (driven by the crossbar's B mux).  The optional
// B-latency block sits between these and the CPU-facing axi_b* (see below).
wire [AXI_ID_WIDTH-1:0]   xb_axi_bid;
wire [1:0]                xb_axi_bresp;
wire                      xb_axi_bvalid;
wire                      xb_axi_bready;

wire [AXI_ID_WIDTH-1:0]   axi_arid;
wire [AXI_ADDR_WIDTH-1:0] axi_araddr;
wire [7:0]                axi_arlen;
wire [2:0]                axi_arsize;
wire [1:0]                axi_arburst;
wire                      axi_arlock;
wire [3:0]                axi_arcache;
wire [2:0]                axi_arprot;
wire [3:0]                axi_arqos;
wire [AXI_USER_WIDTH-1:0] axi_aruser;
wire                      axi_arvalid;
wire                      axi_arready;

wire [AXI_ID_WIDTH-1:0]   axi_rid;
wire [AXI_DATA_WIDTH-1:0] axi_rdata;
wire [1:0]                axi_rresp;
wire                      axi_rlast;
wire                      axi_rvalid;
wire                      axi_rready;
wire [AXI_USER_WIDTH-1:0] axi_ruser;


wire [AXI_ID_WIDTH-1:0]   sram_axi_awid;
wire [AXI_ADDR_WIDTH-1:0] sram_axi_awaddr;
wire [7:0]                sram_axi_awlen;
wire [2:0]                sram_axi_awsize;
wire [1:0]                sram_axi_awburst;
wire                      sram_axi_awlock;
wire [3:0]                sram_axi_awcache;
wire [2:0]                sram_axi_awprot;
wire                      sram_axi_awvalid;
wire                      sram_axi_awready;
wire [AXI_DATA_WIDTH-1:0] sram_axi_wdata;
wire [AXI_STRB_WIDTH-1:0] sram_axi_wstrb;
wire                      sram_axi_wlast;
wire                      sram_axi_wvalid;
wire                      sram_axi_wready;
wire [AXI_ID_WIDTH-1:0]   sram_axi_bid;
wire [1:0]                sram_axi_bresp;
wire                      sram_axi_bvalid;
wire                      sram_axi_bready;
wire [AXI_ID_WIDTH-1:0]   sram_axi_arid;
wire [AXI_ADDR_WIDTH-1:0] sram_axi_araddr;
wire [7:0]                sram_axi_arlen;
wire [2:0]                sram_axi_arsize;
wire [1:0]                sram_axi_arburst;
wire                      sram_axi_arlock;
wire [3:0]                sram_axi_arcache;
wire [2:0]                sram_axi_arprot;
wire                      sram_axi_arvalid;
wire                      sram_axi_arready;
wire [AXI_ID_WIDTH-1:0]   sram_axi_rid;
wire [AXI_DATA_WIDTH-1:0] sram_axi_rdata;
wire [1:0]                sram_axi_rresp;
wire                      sram_axi_rlast;
wire                      sram_axi_rvalid;
wire                      sram_axi_rready;
wire [3:0]                sram_axi_awqos;
wire [AXI_USER_WIDTH-1:0] sram_axi_awuser;
wire [AXI_USER_WIDTH-1:0] sram_axi_wuser;
wire [AXI_USER_WIDTH-1:0] sram_axi_buser;
wire [3:0]                sram_axi_arqos;
wire [AXI_USER_WIDTH-1:0] sram_axi_aruser;
wire [AXI_USER_WIDTH-1:0] sram_axi_ruser;

// Master 1 (base PA 0x0, main RAM, 26-bit): crossbar packed slice [127:64].
wire [AXI_ID_WIDTH-1:0]   main_axi_awid;
wire [AXI_ADDR_WIDTH-1:0] main_axi_awaddr;
wire [7:0]                main_axi_awlen;
wire [2:0]                main_axi_awsize;
wire [1:0]                main_axi_awburst;
wire                      main_axi_awlock;
wire [3:0]                main_axi_awcache;
wire [2:0]                main_axi_awprot;
wire                      main_axi_awvalid;
wire                      main_axi_awready;
wire [AXI_DATA_WIDTH-1:0] main_axi_wdata;
wire [AXI_STRB_WIDTH-1:0] main_axi_wstrb;
wire                      main_axi_wlast;
wire                      main_axi_wvalid;
wire                      main_axi_wready;
wire [AXI_ID_WIDTH-1:0]   main_axi_bid;
wire [1:0]                main_axi_bresp;
wire                      main_axi_bvalid;
wire                      main_axi_bready;
wire [AXI_ID_WIDTH-1:0]   main_axi_arid;
wire [AXI_ADDR_WIDTH-1:0] main_axi_araddr;
wire [7:0]                main_axi_arlen;
wire [2:0]                main_axi_arsize;
wire [1:0]                main_axi_arburst;
wire                      main_axi_arlock;
wire [3:0]                main_axi_arcache;
wire [2:0]                main_axi_arprot;
wire                      main_axi_arvalid;
wire                      main_axi_arready;
wire [AXI_ID_WIDTH-1:0]   main_axi_rid;
wire [AXI_DATA_WIDTH-1:0] main_axi_rdata;
wire [1:0]                main_axi_rresp;
wire                      main_axi_rlast;
wire                      main_axi_rvalid;
wire                      main_axi_rready;

// Master 2 (base PA 0x80000000, fpga IO space as RAM, 20-bit): slice [191:128].
wire [AXI_ID_WIDTH-1:0]   io_axi_awid;
wire [AXI_ADDR_WIDTH-1:0] io_axi_awaddr;
wire [7:0]                io_axi_awlen;
wire [2:0]                io_axi_awsize;
wire [1:0]                io_axi_awburst;
wire                      io_axi_awlock;
wire [3:0]                io_axi_awcache;
wire [2:0]                io_axi_awprot;
wire                      io_axi_awvalid;
wire                      io_axi_awready;
wire [AXI_DATA_WIDTH-1:0] io_axi_wdata;
wire [AXI_STRB_WIDTH-1:0] io_axi_wstrb;
wire                      io_axi_wlast;
wire                      io_axi_wvalid;
wire                      io_axi_wready;
wire [AXI_ID_WIDTH-1:0]   io_axi_bid;
wire [1:0]                io_axi_bresp;
wire                      io_axi_bvalid;
wire                      io_axi_bready;
wire [AXI_ID_WIDTH-1:0]   io_axi_arid;
wire [AXI_ADDR_WIDTH-1:0] io_axi_araddr;
wire [7:0]                io_axi_arlen;
wire [2:0]                io_axi_arsize;
wire [1:0]                io_axi_arburst;
wire                      io_axi_arlock;
wire [3:0]                io_axi_arcache;
wire [2:0]                io_axi_arprot;
wire                      io_axi_arvalid;
wire                      io_axi_arready;
wire [AXI_ID_WIDTH-1:0]   io_axi_rid;
wire [AXI_DATA_WIDTH-1:0] io_axi_rdata;
wire [1:0]                io_axi_rresp;
wire                      io_axi_rlast;
wire                      io_axi_rvalid;
wire                      io_axi_rready;

// Per-master qos/user side-channel wires (crossbar packs into [3*W-1:0]).
wire [3:0]                main_axi_awqos;
wire [3:0]                main_axi_arqos;
wire [AXI_USER_WIDTH-1:0] main_axi_awuser;
wire [AXI_USER_WIDTH-1:0] main_axi_wuser;
wire [AXI_USER_WIDTH-1:0] main_axi_aruser;
wire [3:0]                io_axi_awqos;
wire [3:0]                io_axi_arqos;
wire [AXI_USER_WIDTH-1:0] io_axi_awuser;
wire [AXI_USER_WIDTH-1:0] io_axi_wuser;
wire [AXI_USER_WIDTH-1:0] io_axi_aruser;

assign main_axi_awqos  = 4'd0;
assign main_axi_arqos  = 4'd0;
assign main_axi_awuser = '0;
assign main_axi_wuser  = '0;
assign main_axi_aruser = '0;
assign io_axi_awqos    = 4'd0;
assign io_axi_arqos    = 4'd0;
assign io_axi_awuser   = '0;
assign io_axi_wuser    = '0;
assign io_axi_aruser   = '0;

assign axi_awlock = 1'b0;
//assign axi_awcache = 4'b1010;
assign axi_arlock = 1'b0;
//assign axi_arcache = 4'b1010;
//assign axi_awprot = 3'b001;
//assign axi_arprot = 3'b001;

// ---------- Rick-III Instantiation ----------
rickiii_top u_rickiii_top (
    .clk           (clk),
    .rst_n         (rst_n),
    .int_hw        (int_hw),
    .endian        (endian),

    // AW
    .m_axi_awid    (axi_awid),
    .m_axi_awaddr  (axi_awaddr),
    .m_axi_awlen   (axi_awlen),
    .m_axi_awsize  (axi_awsize),
    .m_axi_awburst (axi_awburst),
    .m_axi_awlock  (axi_awlock),
    .m_axi_awcache (axi_awcache),
    .m_axi_awprot  (axi_awprot),
    .m_axi_awqos   (axi_awqos),
    .m_axi_awuser  (axi_awuser),
    .m_axi_awvalid (axi_awvalid),
    .m_axi_awready (axi_awready),

    // W
    .m_axi_wdata   (axi_wdata),
    .m_axi_wstrb   (axi_wstrb),
    .m_axi_wlast   (axi_wlast),
    .m_axi_wuser   (axi_wuser),
    .m_axi_wvalid  (axi_wvalid),
    .m_axi_wready  (axi_wready),

    // B
    .m_axi_bid     (axi_bid),
    .m_axi_bresp   (axi_bresp),
    .m_axi_bvalid  (axi_bvalid),
    .m_axi_bready  (axi_bready),

    // AR
    .m_axi_arid    (axi_arid),
    .m_axi_araddr  (axi_araddr),
    .m_axi_arlen   (axi_arlen),
    .m_axi_arsize  (axi_arsize),
    .m_axi_arburst (axi_arburst),
    .m_axi_arlock  (axi_arlock),
    .m_axi_arcache (axi_arcache),
    .m_axi_arprot  (axi_arprot),
    .m_axi_arqos   (axi_arqos),
    .m_axi_aruser  (axi_aruser),
    .m_axi_arvalid (axi_arvalid),
    .m_axi_arready (axi_arready),

    // R
    .m_axi_rid     (axi_rid),
    .m_axi_rdata   (axi_rdata),
    .m_axi_rresp   (axi_rresp),
    .m_axi_rlast   (axi_rlast),
    .m_axi_rvalid  (axi_rvalid),
    .m_axi_rready  (axi_rready)
);

// ---------- Crossbar (1:1, no concat, no {}) ----------
// All crossbar slave ports directly wired to Rick-III signals.
axi_crossbar #(
    .S_COUNT(1),
    .M_COUNT(3),
    .DATA_WIDTH(AXI_DATA_WIDTH),
    .ADDR_WIDTH(AXI_ADDR_WIDTH),
    .S_ID_WIDTH(AXI_ID_WIDTH),
    .AWUSER_WIDTH(AXI_USER_WIDTH),
    .WUSER_WIDTH(AXI_USER_WIDTH),
    .BUSER_WIDTH(AXI_USER_WIDTH),
    .ARUSER_WIDTH(AXI_USER_WIDTH),
    .RUSER_WIDTH(AXI_USER_WIDTH),
    .M_REGIONS(1),
    // Three routed windows: master 0 = 0x1fc0_0000 (boot RAM, low slice
    // [63:0]), master 1 = 0x0000_0000 (main RAM, slice [127:64]), master 2 =
    // 0x8000_0000 (fpga IO space modeled as RAM, slice [191:128]).
    .M_BASE_ADDR({64'h0000_0000_8000_0000, 64'h0000_0000_0000_0000, 64'h0000_0000_1fc0_0000}),
    .M_ADDR_WIDTH({32'd20, 32'd26, 32'd16}),
    .S_AR_REG_TYPE({1{2'd0}}),
    .S_R_REG_TYPE({1{2'd0}}),
    .M_AR_REG_TYPE({3{2'd0}}),
    .M_R_REG_TYPE({3{2'd0}}) 
) u_axi_crossbar (
    .clk (clk),
    .rst (~rst_n),

    // Slave (CPU) side ? direct connection, NO { }
    .s_axi_awid     (axi_awid),
    .s_axi_awaddr   (axi_awaddr),
    .s_axi_awlen    (axi_awlen),
    .s_axi_awsize   (axi_awsize),
    .s_axi_awburst  (axi_awburst),
    .s_axi_awlock   (axi_awlock),
    .s_axi_awcache  (axi_awcache),
    .s_axi_awprot   (axi_awprot),
    .s_axi_awvalid  (axi_awvalid),
    .s_axi_awready  (axi_awready),
    .s_axi_wdata    (axi_wdata),
    .s_axi_wstrb    (axi_wstrb),
    .s_axi_wlast    (axi_wlast),
    .s_axi_wvalid   (axi_wvalid),
    .s_axi_wready   (axi_wready),
    .s_axi_bid      (xb_axi_bid),
    .s_axi_bresp    (xb_axi_bresp),
    .s_axi_bvalid   (xb_axi_bvalid),
    .s_axi_bready   (xb_axi_bready),
    .s_axi_arid     (axi_arid),
    .s_axi_araddr   (axi_araddr),
    .s_axi_arlen    (axi_arlen),
    .s_axi_arsize   (axi_arsize),
    .s_axi_arburst  (axi_arburst),
    .s_axi_arlock   (axi_arlock),
    .s_axi_arcache  (axi_arcache),
    .s_axi_arprot   (axi_arprot),
    .s_axi_arvalid  (axi_arvalid),
    .s_axi_arready  (axi_arready),
    .s_axi_rid      (axi_rid),
    .s_axi_rdata    (axi_rdata),
    .s_axi_rresp    (axi_rresp),
    .s_axi_rlast    (axi_rlast),
    .s_axi_rvalid   (axi_rvalid),
    .s_axi_rready   (axi_rready),
    .s_axi_awqos    (axi_awqos),
    .s_axi_awuser   (axi_awuser),
    .s_axi_wuser    (axi_wuser),
    .s_axi_buser    (axi_buser),
    .s_axi_arqos    (axi_arqos),
    .s_axi_aruser   (axi_aruser),
    .s_axi_ruser    (axi_ruser),

    // Master side: packed [M*WIDTH-1:0], master 0 = low (sram/boot),
    // master 1 = middle (main RAM PA 0x0), master 2 = high (io PA 0x80000000).
    .m_axi_awid     ({io_axi_awid, main_axi_awid, sram_axi_awid}),
    .m_axi_awaddr   ({io_axi_awaddr, main_axi_awaddr, sram_axi_awaddr}),
    .m_axi_awlen    ({io_axi_awlen, main_axi_awlen, sram_axi_awlen}),
    .m_axi_awsize   ({io_axi_awsize, main_axi_awsize, sram_axi_awsize}),
    .m_axi_awburst  ({io_axi_awburst, main_axi_awburst, sram_axi_awburst}),
    .m_axi_awlock   ({io_axi_awlock, main_axi_awlock, sram_axi_awlock}),
    .m_axi_awcache  ({io_axi_awcache, main_axi_awcache, sram_axi_awcache}),
    .m_axi_awprot   ({io_axi_awprot, main_axi_awprot, sram_axi_awprot}),
    .m_axi_awvalid  ({io_axi_awvalid, main_axi_awvalid, sram_axi_awvalid}),
    .m_axi_awready  ({io_axi_awready, main_axi_awready, sram_axi_awready}),
    .m_axi_wdata    ({io_axi_wdata, main_axi_wdata, sram_axi_wdata}),
    .m_axi_wstrb    ({io_axi_wstrb, main_axi_wstrb, sram_axi_wstrb}),
    .m_axi_wlast    ({io_axi_wlast, main_axi_wlast, sram_axi_wlast}),
    .m_axi_wvalid   ({io_axi_wvalid, main_axi_wvalid, sram_axi_wvalid}),
    .m_axi_wready   ({io_axi_wready, main_axi_wready, sram_axi_wready}),
    .m_axi_bid      ({io_axi_bid, main_axi_bid, sram_axi_bid}),
    .m_axi_bresp    ({io_axi_bresp, main_axi_bresp, sram_axi_bresp}),
    .m_axi_bvalid   ({io_axi_bvalid, main_axi_bvalid, sram_axi_bvalid}),
    .m_axi_bready   ({io_axi_bready, main_axi_bready, sram_axi_bready}),
    .m_axi_arid     ({io_axi_arid, main_axi_arid, sram_axi_arid}),
    .m_axi_araddr   ({io_axi_araddr, main_axi_araddr, sram_axi_araddr}),
    .m_axi_arlen    ({io_axi_arlen, main_axi_arlen, sram_axi_arlen}),
    .m_axi_arsize   ({io_axi_arsize, main_axi_arsize, sram_axi_arsize}),
    .m_axi_arburst  ({io_axi_arburst, main_axi_arburst, sram_axi_arburst}),
    .m_axi_arlock   ({io_axi_arlock, main_axi_arlock, sram_axi_arlock}),
    .m_axi_arcache  ({io_axi_arcache, main_axi_arcache, sram_axi_arcache}),
    .m_axi_arprot   ({io_axi_arprot, main_axi_arprot, sram_axi_arprot}),
    .m_axi_arvalid  ({io_axi_arvalid, main_axi_arvalid, sram_axi_arvalid}),
    .m_axi_arready  ({io_axi_arready, main_axi_arready, sram_axi_arready}),
    .m_axi_rid      ({io_axi_rid, main_axi_rid, sram_axi_rid}),
    .m_axi_rdata    ({io_axi_rdata, main_axi_rdata, sram_axi_rdata}),
    .m_axi_rresp    ({io_axi_rresp, main_axi_rresp, sram_axi_rresp}),
    .m_axi_rlast    ({io_axi_rlast, main_axi_rlast, sram_axi_rlast}),
    .m_axi_rvalid   ({io_axi_rvalid, main_axi_rvalid, sram_axi_rvalid}),
    .m_axi_rready   ({io_axi_rready, main_axi_rready, sram_axi_rready}),
    .m_axi_awqos    ({io_axi_awqos, main_axi_awqos, sram_axi_awqos}),
    .m_axi_awregion (),
    .m_axi_awuser   ({io_axi_awuser, main_axi_awuser, sram_axi_awuser}),
    .m_axi_wuser    ({io_axi_wuser, main_axi_wuser, sram_axi_wuser}),
    .m_axi_arqos    ({io_axi_arqos, main_axi_arqos, sram_axi_arqos}),
    .m_axi_arregion (),
    .m_axi_aruser   ({io_axi_aruser, main_axi_aruser, sram_axi_aruser}),
    .m_axi_buser    ('0),
    .m_axi_ruser    ('0)
);

axi_ram #(
    .DATA_WIDTH(AXI_DATA_WIDTH),
    .ADDR_WIDTH(SRAM_ADDR_WIDTH),
    .ID_WIDTH(AXI_ID_WIDTH),
    // One pipeline stage on the read path so refills take several cycles —
    // reproduces the Linux/SoC timing where a refill-stalled cached load
    // lingers in TC with the collapsing-WB clobber (ld_refill_wb2).
    .PIPELINE_OUTPUT(1)
) u_axi_ram (
    .clk (clk),
    .rst (~rst_n),

    .s_axi_awid     (sram_axi_awid),
    .s_axi_awaddr   (sram_axi_awaddr[SRAM_ADDR_WIDTH-1:0]),  // Truncate
    .s_axi_awlen    (sram_axi_awlen),
    .s_axi_awsize   (sram_axi_awsize),
    .s_axi_awburst  (sram_axi_awburst),
    .s_axi_awlock   (sram_axi_awlock),
    .s_axi_awcache  (sram_axi_awcache),
    .s_axi_awprot   (sram_axi_awprot),
    .s_axi_awvalid  (sram_axi_awvalid),
    .s_axi_awready  (sram_axi_awready),
    .s_axi_wdata    (sram_axi_wdata),
    .s_axi_wstrb    (sram_axi_wstrb),
    .s_axi_wlast    (sram_axi_wlast),
    .s_axi_wvalid   (sram_axi_wvalid),
    .s_axi_wready   (sram_axi_wready),
    .s_axi_bid      (sram_axi_bid),
    .s_axi_bresp    (sram_axi_bresp),
    .s_axi_bvalid   (sram_axi_bvalid),
    .s_axi_bready   (sram_axi_bready),
    .s_axi_arid     (sram_axi_arid),
    .s_axi_araddr   (sram_axi_araddr[SRAM_ADDR_WIDTH-1:0]),  // Truncate
    .s_axi_arlen    (sram_axi_arlen),
    .s_axi_arsize   (sram_axi_arsize),
    .s_axi_arburst  (sram_axi_arburst),
    .s_axi_arlock   (sram_axi_arlock),
    .s_axi_arcache  (sram_axi_arcache),
    .s_axi_arprot   (sram_axi_arprot),
    .s_axi_arvalid  (sram_axi_arvalid),
    .s_axi_arready  (sram_axi_arready),
    .s_axi_rid      (sram_axi_rid),
    .s_axi_rdata    (sram_axi_rdata),
    .s_axi_rresp    (sram_axi_rresp),
    .s_axi_rlast    (sram_axi_rlast),
    .s_axi_rvalid   (sram_axi_rvalid),
    .s_axi_rready   (sram_axi_rready)
);

// Master 1 -> main RAM at PA 0x0 (SoC main-memory window, 26-bit).
axi_ram #(
    .DATA_WIDTH(AXI_DATA_WIDTH),
    .ADDR_WIDTH(26),
    .ID_WIDTH(AXI_ID_WIDTH),
    .PIPELINE_OUTPUT(1)
) u_main_axi_ram (
    .clk (clk),
    .rst (~rst_n),

    .s_axi_awid     (main_axi_awid),
    .s_axi_awaddr   (main_axi_awaddr[25:0]),
    .s_axi_awlen    (main_axi_awlen),
    .s_axi_awsize   (main_axi_awsize),
    .s_axi_awburst  (main_axi_awburst),
    .s_axi_awlock   (main_axi_awlock),
    .s_axi_awcache  (main_axi_awcache),
    .s_axi_awprot   (main_axi_awprot),
    .s_axi_awvalid  (main_axi_awvalid),
    .s_axi_awready  (main_axi_awready),
    .s_axi_wdata    (main_axi_wdata),
    .s_axi_wstrb    (main_axi_wstrb),
    .s_axi_wlast    (main_axi_wlast),
    .s_axi_wvalid   (main_axi_wvalid),
    .s_axi_wready   (main_axi_wready),
    .s_axi_bid      (main_axi_bid),
    .s_axi_bresp    (main_axi_bresp),
    .s_axi_bvalid   (main_axi_bvalid),
    .s_axi_bready   (main_axi_bready),
    .s_axi_arid     (main_axi_arid),
    .s_axi_araddr   (main_axi_araddr[25:0]),
    .s_axi_arlen    (main_axi_arlen),
    .s_axi_arsize   (main_axi_arsize),
    .s_axi_arburst  (main_axi_arburst),
    .s_axi_arlock   (main_axi_arlock),
    .s_axi_arcache  (main_axi_arcache),
    .s_axi_arprot   (main_axi_arprot),
    .s_axi_arvalid  (main_axi_arvalid),
    .s_axi_arready  (main_axi_arready),
    .s_axi_rid      (main_axi_rid),
    .s_axi_rdata    (main_axi_rdata),
    .s_axi_rresp    (main_axi_rresp),
    .s_axi_rlast    (main_axi_rlast),
    .s_axi_rvalid   (main_axi_rvalid),
    .s_axi_rready   (main_axi_rready)
);

// Master 2 -> fpga IO space modeled as plain RAM at PA 0x80000000 (20-bit),
// covering the RC4030 /0x8000_0000 register window.  The failing SoC load
// reads +0x58 here; as RAM it echoes whatever was stored, so the
// store->load RAW must return the freshly-stored data (no one-shot).
axi_ram #(
    .DATA_WIDTH(AXI_DATA_WIDTH),
    .ADDR_WIDTH(20),
    .ID_WIDTH(AXI_ID_WIDTH),
    .PIPELINE_OUTPUT(1)
) u_io_axi_ram (
    .clk (clk),
    .rst (~rst_n),

    .s_axi_awid     (io_axi_awid),
    .s_axi_awaddr   (io_axi_awaddr[19:0]),
    .s_axi_awlen    (io_axi_awlen),
    .s_axi_awsize   (io_axi_awsize),
    .s_axi_awburst  (io_axi_awburst),
    .s_axi_awlock   (io_axi_awlock),
    .s_axi_awcache  (io_axi_awcache),
    .s_axi_awprot   (io_axi_awprot),
    .s_axi_awvalid  (io_axi_awvalid),
    .s_axi_awready  (io_axi_awready),
    .s_axi_wdata    (io_axi_wdata),
    .s_axi_wstrb    (io_axi_wstrb),
    .s_axi_wlast    (io_axi_wlast),
    .s_axi_wvalid   (io_axi_wvalid),
    .s_axi_wready   (io_axi_wready),
    .s_axi_bid      (io_axi_bid),
    .s_axi_bresp    (io_axi_bresp),
    .s_axi_bvalid   (io_axi_bvalid),
    .s_axi_bready   (io_axi_bready),
    .s_axi_arid     (io_axi_arid),
    .s_axi_araddr   (io_axi_araddr[19:0]),
    .s_axi_arlen    (io_axi_arlen),
    .s_axi_arsize   (io_axi_arsize),
    .s_axi_arburst  (io_axi_arburst),
    .s_axi_arlock   (io_axi_arlock),
    .s_axi_arcache  (io_axi_arcache),
    .s_axi_arprot   (io_axi_arprot),
    .s_axi_arvalid  (io_axi_arvalid),
    .s_axi_arready  (io_axi_arready),
    .s_axi_rid      (io_axi_rid),
    .s_axi_rdata    (io_axi_rdata),
    .s_axi_rresp    (io_axi_rresp),
    .s_axi_rlast    (io_axi_rlast),
    .s_axi_rvalid   (io_axi_rvalid),
    .s_axi_rready   (io_axi_rready)
);

// -------------------------------------------------------------------------
// OPEN#17: optional write-response (B) latency — models the SoC write path.
//
// The RICK-III SoC returns B ~8-15 cycles after W (crossbar W simple buffer
// + B register stages + arbitration/victim contention), keeping the LSU's
// bus_store_pending high while an older load is parked in TC and exposing
// the younger-store-into-older-load forwarding bug.  The 1:1 arch wrapper's
// combinational crossbar + fast axi_ram returns B in ~2 cycles and hides it.
// This optional B delay (default 0 = passthrough, no behavior change for any
// existing test) makes the arch harness faithful to the SoC write path so
// the race is arch-reproducible.  Driven by +ARCH_B_DELAY_CYC=<n> (per-case,
// see the lsu_fwd_younger_hold conf in bin/doTests).  Pure instantiation —
// all behavior lives in the axi_b_delay model module.
// -------------------------------------------------------------------------
axi_b_delay #(
    .ID_WIDTH(AXI_ID_WIDTH)
) u_axi_b_delay (
    .clk            (clk),
    .rst_n          (rst_n),
    .xb_axi_bid     (xb_axi_bid),
    .xb_axi_bresp   (xb_axi_bresp),
    .xb_axi_bvalid  (xb_axi_bvalid),
    .xb_axi_bready  (xb_axi_bready),
    .axi_bid        (axi_bid),
    .axi_bresp      (axi_bresp),
    .axi_bvalid     (axi_bvalid),
    .axi_bready     (axi_bready)
);

endmodule
