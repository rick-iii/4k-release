`timescale 1ns / 1ps

// soc_top.sv — Rick-III SoC (Linux-ready).
//
// Memory map (physical):
//   0x0000_0000  main RAM   64 MB   (kernel / DTB / user space — Linux)
//   0x1FC0_0000  boot RAM    1 MB   (reset vector @0xBFC00000; test images)
//   0x1FD0_0000  UART      4 KB    (AHB-Lite 16550 via an AXI->AHB bridge)
//
// Interrupts: IP2 = CP0 Count/Compare (internal), plus the SoC's wired
// lines: IP3 = UART interrupt (int_hw[1]); the timer generator below drives
// IP2 (int_hw[0]).

module soc_top (
    input  logic clk,
    input  logic rst_n,
    input  logic endian,
    output logic uart_txd,         // UART serial TX — for the TB's parser
    output logic uart_baud         // UART baud-rate enable pulse (one per bit time)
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

// Interrupt wires: hw[0]=IP2 timer, hw[1]=IP3 UART.  (int_sw removed with
// the rickiii_top port: the R4000 has no external IP[1:0] pins — Cause.IP[1:0]
// are software-writable only.)
wire        uart_int;
wire [5:0] int_hw = {4'b0000, uart_int, timer_irq};

// ---------- AXI Parameters ----------
localparam AXI_DATA_WIDTH = 64;
localparam AXI_ADDR_WIDTH = 64;
localparam AXI_ID_WIDTH   = 4;
localparam AXI_STRB_WIDTH = AXI_DATA_WIDTH / 8;  // 8
localparam AXI_USER_WIDTH = 4;
localparam SRAM_ADDR_WIDTH  = 26;   // main RAM 64 MB  @ 0x0000_0000
localparam BOOT_ADDR_WIDTH  = 20;   // boot RAM  1 MB   @ 0x1FC0_0000
localparam UART_ADDR_WIDTH  = 12;   // UART      4 KB   @ 0x1FD0_0000

// ---------- AXI Signals (Unified Bus, from the CPU) ----------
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
wire [AXI_USER_WIDTH-1:0] axi_ruser;
wire                      axi_rlast;
wire                      axi_rvalid;
wire                      axi_rready;

// The core has no AXI user ports — tie them low (the crossbar expects
// AWUSER/WUSER/BUSER/ARUSER/RUSER inputs).
assign axi_awuser = '0;
assign axi_wuser  = '0;
assign axi_buser  = '0;
assign axi_aruser = '0;
assign axi_ruser  = '0;

// ---------- Crossbar slave 0: main RAM ----------
wire [AXI_ID_WIDTH-1:0]   main_axi_awid;
wire [AXI_ADDR_WIDTH-1:0] main_axi_awaddr;
wire [7:0]                main_axi_awlen;
wire [2:0]                main_axi_awsize;
wire [1:0]                main_axi_awburst;
wire                      main_axi_awlock;
wire [3:0]                main_axi_awcache;
wire [2:0]                main_axi_awprot;
wire [3:0]                main_axi_awqos;
wire [AXI_USER_WIDTH-1:0] main_axi_awuser;
wire                      main_axi_awvalid;
wire                      main_axi_awready;
wire [AXI_DATA_WIDTH-1:0] main_axi_wdata;
wire [AXI_STRB_WIDTH-1:0] main_axi_wstrb;
wire                      main_axi_wlast;
wire [AXI_USER_WIDTH-1:0] main_axi_wuser;
wire                      main_axi_wvalid;
wire                      main_axi_wready;
wire [AXI_ID_WIDTH-1:0]   main_axi_bid;
wire [1:0]                main_axi_bresp;
wire [AXI_USER_WIDTH-1:0] main_axi_buser;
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
wire [3:0]                main_axi_arqos;
wire [AXI_USER_WIDTH-1:0] main_axi_aruser;
wire                      main_axi_arvalid;
wire                      main_axi_arready;
wire [AXI_ID_WIDTH-1:0]   main_axi_rid;
wire [AXI_DATA_WIDTH-1:0] main_axi_rdata;
wire [1:0]                main_axi_rresp;
wire [AXI_USER_WIDTH-1:0] main_axi_ruser;
wire                      main_axi_rlast;
wire                      main_axi_rvalid;
wire                      main_axi_rready;

// ---------- Crossbar slave 1: boot RAM ----------
wire [AXI_ID_WIDTH-1:0]   boot_axi_awid;
wire [AXI_ADDR_WIDTH-1:0] boot_axi_awaddr;
wire [7:0]                boot_axi_awlen;
wire [2:0]                boot_axi_awsize;
wire [1:0]                boot_axi_awburst;
wire                      boot_axi_awlock;
wire [3:0]                boot_axi_awcache;
wire [2:0]                boot_axi_awprot;
wire [3:0]                boot_axi_awqos;
wire [AXI_USER_WIDTH-1:0] boot_axi_awuser;
wire                      boot_axi_awvalid;
wire                      boot_axi_awready;
wire [AXI_DATA_WIDTH-1:0] boot_axi_wdata;
wire [AXI_STRB_WIDTH-1:0] boot_axi_wstrb;
wire                      boot_axi_wlast;
wire [AXI_USER_WIDTH-1:0] boot_axi_wuser;
wire                      boot_axi_wvalid;
wire                      boot_axi_wready;
wire [AXI_ID_WIDTH-1:0]   boot_axi_bid;
wire [1:0]                boot_axi_bresp;
wire [AXI_USER_WIDTH-1:0] boot_axi_buser;
wire                      boot_axi_bvalid;
wire                      boot_axi_bready;
wire [AXI_ID_WIDTH-1:0]   boot_axi_arid;
wire [AXI_ADDR_WIDTH-1:0] boot_axi_araddr;
wire [7:0]                boot_axi_arlen;
wire [2:0]                boot_axi_arsize;
wire [1:0]                boot_axi_arburst;
wire                      boot_axi_arlock;
wire [3:0]                boot_axi_arcache;
wire [2:0]                boot_axi_arprot;
wire [3:0]                boot_axi_arqos;
wire [AXI_USER_WIDTH-1:0] boot_axi_aruser;
wire                      boot_axi_arvalid;
wire                      boot_axi_arready;
wire [AXI_ID_WIDTH-1:0]   boot_axi_rid;
wire [AXI_DATA_WIDTH-1:0] boot_axi_rdata;
wire [1:0]                boot_axi_rresp;
wire [AXI_USER_WIDTH-1:0] boot_axi_ruser;
wire                      boot_axi_rlast;
wire                      boot_axi_rvalid;
wire                      boot_axi_rready;

// ---------- Crossbar slave 2: UART (via AXI->AHB bridge) ----------
wire [AXI_ID_WIDTH-1:0]   uart_axi_awid;
wire [AXI_ADDR_WIDTH-1:0] uart_axi_awaddr;
wire [7:0]                uart_axi_awlen;
wire [2:0]                uart_axi_awsize;
wire [1:0]                uart_axi_awburst;
wire                      uart_axi_awlock;
wire [3:0]                uart_axi_awcache;
wire [2:0]                uart_axi_awprot;
wire [3:0]                uart_axi_awqos;
wire [AXI_USER_WIDTH-1:0] uart_axi_awuser;
wire                      uart_axi_awvalid;
wire                      uart_axi_awready;
wire [AXI_DATA_WIDTH-1:0] uart_axi_wdata;
wire [AXI_STRB_WIDTH-1:0] uart_axi_wstrb;
wire                      uart_axi_wlast;
wire [AXI_USER_WIDTH-1:0] uart_axi_wuser;
wire                      uart_axi_wvalid;
wire                      uart_axi_wready;
wire [AXI_ID_WIDTH-1:0]   uart_axi_bid;
wire [1:0]                uart_axi_bresp;
wire [AXI_USER_WIDTH-1:0] uart_axi_buser;
wire                      uart_axi_bvalid;
wire                      uart_axi_bready;
wire [AXI_ID_WIDTH-1:0]   uart_axi_arid;
wire [AXI_ADDR_WIDTH-1:0] uart_axi_araddr;
wire [7:0]                uart_axi_arlen;
wire [2:0]                uart_axi_arsize;
wire [1:0]                uart_axi_arburst;
wire                      uart_axi_arlock;
wire [3:0]                uart_axi_arcache;
wire [2:0]                uart_axi_arprot;
wire [3:0]                uart_axi_arqos;
wire [AXI_USER_WIDTH-1:0] uart_axi_aruser;
wire                      uart_axi_arvalid;
wire                      uart_axi_arready;
wire [AXI_ID_WIDTH-1:0]   uart_axi_rid;
wire [AXI_DATA_WIDTH-1:0] uart_axi_rdata;
wire [1:0]                uart_axi_rresp;
wire [AXI_USER_WIDTH-1:0] uart_axi_ruser;
wire                      uart_axi_rlast;
wire                      uart_axi_rvalid;
wire                      uart_axi_rready;

// ---------- AHB-Lite bus (bridge master -> UART slave) ----------
wire [31:0] ahb_haddr;
wire [2:0]  ahb_hburst;
wire        ahb_hsel;
wire [2:0]  ahb_hsize;
wire [1:0]  ahb_htrans;
wire [31:0] ahb_hwdata;
wire        ahb_hwrite;
wire [31:0] ahb_hrdata;
wire        ahb_hready;
wire        ahb_hresp;

// ---------- Rick-III Core ----------
rickiii_top u_rickiii_top (
    .clk           (clk),
    .rst_n         (rst_n),
    .int_hw        (int_hw),
    .endian        (endian),

    .m_axi_awid    (axi_awid),
    .m_axi_awaddr  (axi_awaddr),
    .m_axi_awlen   (axi_awlen),
    .m_axi_awsize  (axi_awsize),
    .m_axi_awburst (axi_awburst),
    .m_axi_awlock  (axi_awlock),
    .m_axi_awcache (axi_awcache),
    .m_axi_awprot  (axi_awprot),
    .m_axi_awqos   (axi_awqos),
    .m_axi_awvalid (axi_awvalid),
    .m_axi_awready (axi_awready),
    .m_axi_wdata   (axi_wdata),
    .m_axi_wstrb   (axi_wstrb),
    .m_axi_wlast   (axi_wlast),
    .m_axi_wvalid  (axi_wvalid),
    .m_axi_wready  (axi_wready),
    .m_axi_bid     (axi_bid),
    .m_axi_bresp   (axi_bresp),
    .m_axi_bvalid  (axi_bvalid),
    .m_axi_bready  (axi_bready),
    .m_axi_arid    (axi_arid),
    .m_axi_araddr  (axi_araddr),
    .m_axi_arlen   (axi_arlen),
    .m_axi_arsize  (axi_arsize),
    .m_axi_arburst (axi_arburst),
    .m_axi_arlock  (axi_arlock),
    .m_axi_arcache (axi_arcache),
    .m_axi_arprot  (axi_arprot),
    .m_axi_arqos   (axi_arqos),
    .m_axi_arvalid (axi_arvalid),
    .m_axi_arready (axi_arready),
    .m_axi_rid     (axi_rid),
    .m_axi_rdata   (axi_rdata),
    .m_axi_rresp   (axi_rresp),
    .m_axi_rlast   (axi_rlast),
    .m_axi_rvalid  (axi_rvalid),
    .m_axi_rready  (axi_rready)
);

// ---------- Crossbar (1 CPU -> 3 slaves) ----------
// Slave 0 = main RAM @0x0000_0000 (26-bit, 64 MB), slave 1 = boot RAM
// @0x1FC0_0000 (20-bit), slave 2 = UART @0x1FD0_0000 (12-bit).
// M_ID_WIDTH = S_ID_WIDTH + clog2(S_COUNT) = 4 — ids pass through.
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
    .M_BASE_ADDR({64'h0000_0000_1fd0_0000,   // slave 2: UART
                  64'h0000_0000_1fc0_0000,   // slave 1: boot RAM
                  64'h0000_0000_0000_0000}), // slave 0: main RAM
    .M_ADDR_WIDTH({32'd12, 32'd20, 32'd26}),
    .S_AR_REG_TYPE({1{2'd0}}),
    .S_R_REG_TYPE({1{2'd0}}),
    .M_AR_REG_TYPE({3{2'd0}}),
    .M_R_REG_TYPE({3{2'd0}}),
    // Forwarded by axi_crossbar.v to axi_crossbar_wr.  Use a SIMPLE W
    // buffer (not the skid) on the boot and MAIN RAM ports.  axi_ram is a
    // single-slot write FSM: the skid (REG_TYPE=2) can hold a second W
    // beat while the AW arbiter has already advanced to the NEXT
    // transaction, so a later store's W beat can be presented into the
    // PREVIOUS transaction's armed slot (K0=3 workqueue cpu_pwq slot-store
    // corruption -> reload 0 -> NULL-deref TLB loop).  A simple buffer
    // (REG_TYPE=1) keeps one registered W beat and never accepts a new W
    // until the current one drains (s_axi_wready_ewly = !m_axi_wvalid_next),
    // so at most ONE W beat can be outstanding per port and W can never
    // run ahead of its own AW.  Bypass (REG_TYPE=0) also caps it at one
    // beat but removes the register stage entirely and stalls early boot.
    // The UART port keeps the skid: the AXI-AHB bridge requires AW and W
    // in the same cycle.
    .M_W_REG_TYPE({2'd2, 2'd1, 2'd1})         // uart: skid; boot, main: simple
) u_axi_crossbar (
    .clk (clk),
    .rst (~rst_n),

    // Slave (CPU) side — S_COUNT=1, direct connection
    .s_axi_awid     (axi_awid),
    .s_axi_awaddr   (axi_awaddr),
    .s_axi_awlen    (axi_awlen),
    .s_axi_awsize   (axi_awsize),
    .s_axi_awburst  (axi_awburst),
    .s_axi_awlock   (axi_awlock),
    .s_axi_awcache  (axi_awcache),
    .s_axi_awprot   (axi_awprot),
    .s_axi_awqos    (axi_awqos),
    .s_axi_awuser   (axi_awuser),
    .s_axi_awvalid  (axi_awvalid),
    .s_axi_awready  (axi_awready),
    .s_axi_wdata    (axi_wdata),
    .s_axi_wstrb    (axi_wstrb),
    .s_axi_wlast    (axi_wlast),
    .s_axi_wuser    (axi_wuser),
    .s_axi_wvalid   (axi_wvalid),
    .s_axi_wready   (axi_wready),
    .s_axi_bid      (axi_bid),
    .s_axi_bresp    (axi_bresp),
    .s_axi_buser    (axi_buser),
    .s_axi_bvalid   (axi_bvalid),
    .s_axi_bready   (axi_bready),
    .s_axi_arid     (axi_arid),
    .s_axi_araddr   (axi_araddr),
    .s_axi_arlen    (axi_arlen),
    .s_axi_arsize   (axi_arsize),
    .s_axi_arburst  (axi_arburst),
    .s_axi_arlock   (axi_arlock),
    .s_axi_arcache  (axi_arcache),
    .s_axi_arprot   (axi_arprot),
    .s_axi_arqos    (axi_arqos),
    .s_axi_aruser   (axi_aruser),
    .s_axi_arvalid  (axi_arvalid),
    .s_axi_arready  (axi_arready),
    .s_axi_rid      (axi_rid),
    .s_axi_rdata    (axi_rdata),
    .s_axi_rresp    (axi_rresp),
    .s_axi_rlast    (axi_rlast),
    .s_axi_ruser    (axi_ruser),
    .s_axi_rvalid   (axi_rvalid),
    .s_axi_rready   (axi_rready),

    // Master (slave-device) side — M_COUNT=3, packed {uart, boot, main}
    .m_axi_awid     ({uart_axi_awid, boot_axi_awid, main_axi_awid}),
    .m_axi_awaddr   ({uart_axi_awaddr, boot_axi_awaddr, main_axi_awaddr}),
    .m_axi_awlen    ({uart_axi_awlen, boot_axi_awlen, main_axi_awlen}),
    .m_axi_awsize   ({uart_axi_awsize, boot_axi_awsize, main_axi_awsize}),
    .m_axi_awburst  ({uart_axi_awburst, boot_axi_awburst, main_axi_awburst}),
    .m_axi_awlock   ({uart_axi_awlock, boot_axi_awlock, main_axi_awlock}),
    .m_axi_awcache  ({uart_axi_awcache, boot_axi_awcache, main_axi_awcache}),
    .m_axi_awprot   ({uart_axi_awprot, boot_axi_awprot, main_axi_awprot}),
    .m_axi_awqos    ({uart_axi_awqos, boot_axi_awqos, main_axi_awqos}),
    .m_axi_awregion (),
    .m_axi_awuser   ({uart_axi_awuser, boot_axi_awuser, main_axi_awuser}),
    .m_axi_awvalid  ({uart_axi_awvalid, boot_axi_awvalid, main_axi_awvalid}),
    .m_axi_awready  ({uart_axi_awready, boot_axi_awready, main_axi_awready}),
    .m_axi_wdata    ({uart_axi_wdata, boot_axi_wdata, main_axi_wdata}),
    .m_axi_wstrb    ({uart_axi_wstrb, boot_axi_wstrb, main_axi_wstrb}),
    .m_axi_wlast    ({uart_axi_wlast, boot_axi_wlast, main_axi_wlast}),
    .m_axi_wuser    ({uart_axi_wuser, boot_axi_wuser, main_axi_wuser}),
    .m_axi_wvalid   ({uart_axi_wvalid, boot_axi_wvalid, main_axi_wvalid}),
    .m_axi_wready   ({uart_axi_wready, boot_axi_wready, main_axi_wready}),
    .m_axi_bid      ({uart_axi_bid, boot_axi_bid, main_axi_bid}),
    .m_axi_bresp    ({uart_axi_bresp, boot_axi_bresp, main_axi_bresp}),
    .m_axi_buser    ({uart_axi_buser, boot_axi_buser, main_axi_buser}),
    .m_axi_bvalid   ({uart_axi_bvalid, boot_axi_bvalid, main_axi_bvalid}),
    .m_axi_bready   ({uart_axi_bready, boot_axi_bready, main_axi_bready}),
    .m_axi_arid     ({uart_axi_arid, boot_axi_arid, main_axi_arid}),
    .m_axi_araddr   ({uart_axi_araddr, boot_axi_araddr, main_axi_araddr}),
    .m_axi_arlen    ({uart_axi_arlen, boot_axi_arlen, main_axi_arlen}),
    .m_axi_arsize   ({uart_axi_arsize, boot_axi_arsize, main_axi_arsize}),
    .m_axi_arburst  ({uart_axi_arburst, boot_axi_arburst, main_axi_arburst}),
    .m_axi_arlock   ({uart_axi_arlock, boot_axi_arlock, main_axi_arlock}),
    .m_axi_arcache  ({uart_axi_arcache, boot_axi_arcache, main_axi_arcache}),
    .m_axi_arprot   ({uart_axi_arprot, boot_axi_arprot, main_axi_arprot}),
    .m_axi_arqos    ({uart_axi_arqos, boot_axi_arqos, main_axi_arqos}),
    .m_axi_arregion (),
    .m_axi_aruser   ({uart_axi_aruser, boot_axi_aruser, main_axi_aruser}),
    .m_axi_arvalid  ({uart_axi_arvalid, boot_axi_arvalid, main_axi_arvalid}),
    .m_axi_arready  ({uart_axi_arready, boot_axi_arready, main_axi_arready}),
    .m_axi_rid      ({uart_axi_rid, boot_axi_rid, main_axi_rid}),
    .m_axi_rdata    ({uart_axi_rdata, boot_axi_rdata, main_axi_rdata}),
    .m_axi_rresp    ({uart_axi_rresp, boot_axi_rresp, main_axi_rresp}),
    .m_axi_rlast    ({uart_axi_rlast, boot_axi_rlast, main_axi_rlast}),
    .m_axi_ruser    ({uart_axi_ruser, boot_axi_ruser, main_axi_ruser}),
    .m_axi_rvalid   ({uart_axi_rvalid, boot_axi_rvalid, main_axi_rvalid}),
    .m_axi_rready   ({uart_axi_rready, boot_axi_rready, main_axi_rready})
);

// ---------- Main RAM (slave 0, PA 0x0000_0000, 64 MB) ----------
axi_ram #(
    .DATA_WIDTH(AXI_DATA_WIDTH),
    .ADDR_WIDTH(SRAM_ADDR_WIDTH),
    .ID_WIDTH(AXI_ID_WIDTH)
) u_axi_ram_main (
    .clk (clk),
    .rst (~rst_n),

    .s_axi_awid     (main_axi_awid),
    .s_axi_awaddr   (main_axi_awaddr[SRAM_ADDR_WIDTH-1:0]),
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
    .s_axi_araddr   (main_axi_araddr[SRAM_ADDR_WIDTH-1:0]),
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

// ---------- Boot RAM (slave 1, PA 0x1FC0_0000, 1 MB) ----------
axi_ram #(
    .DATA_WIDTH(AXI_DATA_WIDTH),
    .ADDR_WIDTH(BOOT_ADDR_WIDTH),
    .ID_WIDTH(AXI_ID_WIDTH)
) u_axi_ram_boot (
    .clk (clk),
    .rst (~rst_n),

    .s_axi_awid     (boot_axi_awid),
    .s_axi_awaddr   (boot_axi_awaddr[BOOT_ADDR_WIDTH-1:0]),
    .s_axi_awlen    (boot_axi_awlen),
    .s_axi_awsize   (boot_axi_awsize),
    .s_axi_awburst  (boot_axi_awburst),
    .s_axi_awlock   (boot_axi_awlock),
    .s_axi_awcache  (boot_axi_awcache),
    .s_axi_awprot   (boot_axi_awprot),
    .s_axi_awvalid  (boot_axi_awvalid),
    .s_axi_awready  (boot_axi_awready),
    .s_axi_wdata    (boot_axi_wdata),
    .s_axi_wstrb    (boot_axi_wstrb),
    .s_axi_wlast    (boot_axi_wlast),
    .s_axi_wvalid   (boot_axi_wvalid),
    .s_axi_wready   (boot_axi_wready),
    .s_axi_bid      (boot_axi_bid),
    .s_axi_bresp    (boot_axi_bresp),
    .s_axi_bvalid   (boot_axi_bvalid),
    .s_axi_bready   (boot_axi_bready),
    .s_axi_arid     (boot_axi_arid),
    .s_axi_araddr   (boot_axi_araddr[BOOT_ADDR_WIDTH-1:0]),
    .s_axi_arlen    (boot_axi_arlen),
    .s_axi_arsize   (boot_axi_arsize),
    .s_axi_arburst  (boot_axi_arburst),
    .s_axi_arlock   (boot_axi_arlock),
    .s_axi_arcache  (boot_axi_arcache),
    .s_axi_arprot   (boot_axi_arprot),
    .s_axi_arvalid  (boot_axi_arvalid),
    .s_axi_arready  (boot_axi_arready),
    .s_axi_rid      (boot_axi_rid),
    .s_axi_rdata    (boot_axi_rdata),
    .s_axi_rresp    (boot_axi_rresp),
    .s_axi_rlast    (boot_axi_rlast),
    .s_axi_rvalid   (boot_axi_rvalid),
    .s_axi_rready   (boot_axi_rready)
);

// ---------- AXI4 -> AHB-Lite bridge + UART 16550 (slave 2) ----------
axi_ahb_bridge #(
    .AXI_DATA_WIDTH(AXI_DATA_WIDTH),
    .AXI_ADDR_WIDTH(AXI_ADDR_WIDTH),
    .AXI_ID_WIDTH(AXI_ID_WIDTH),
    .AXI_STRB_WIDTH(AXI_STRB_WIDTH)
) u_axi_ahb_bridge (
    .clk (clk),
    .rst_n (rst_n),

    .s_axi_awid     (uart_axi_awid),
    .s_axi_awaddr   (uart_axi_awaddr),
    .s_axi_awlen    (uart_axi_awlen),
    .s_axi_awsize   (uart_axi_awsize),
    .s_axi_awburst  (uart_axi_awburst),
    .s_axi_awvalid  (uart_axi_awvalid),
    .s_axi_awready  (uart_axi_awready),
    .s_axi_wdata    (uart_axi_wdata),
    .s_axi_wstrb    (uart_axi_wstrb),
    .s_axi_wlast    (uart_axi_wlast),
    .s_axi_wvalid   (uart_axi_wvalid),
    .s_axi_wready   (uart_axi_wready),
    .s_axi_bid      (uart_axi_bid),
    .s_axi_bresp    (uart_axi_bresp),
    .s_axi_bvalid   (uart_axi_bvalid),
    .s_axi_bready   (uart_axi_bready),
    .s_axi_arid     (uart_axi_arid),
    .s_axi_araddr   (uart_axi_araddr),
    .s_axi_arlen    (uart_axi_arlen),
    .s_axi_arsize   (uart_axi_arsize),
    .s_axi_arburst  (uart_axi_arburst),
    .s_axi_arvalid  (uart_axi_arvalid),
    .s_axi_arready  (uart_axi_arready),
    .s_axi_rdata    (uart_axi_rdata),
    .s_axi_rid      (uart_axi_rid),
    .s_axi_rresp    (uart_axi_rresp),
    .s_axi_rvalid   (uart_axi_rvalid),
    .s_axi_rlast    (uart_axi_rlast),
    .s_axi_rready   (uart_axi_rready),

    .m_ahb_haddr    (ahb_haddr),
    .m_ahb_hburst   (ahb_hburst),
    .m_ahb_hsel     (ahb_hsel),
    .m_ahb_hsize    (ahb_hsize),
    .m_ahb_htrans   (ahb_htrans),
    .m_ahb_hwdata   (ahb_hwdata),
    .m_ahb_hwrite   (ahb_hwrite),
    .m_ahb_hrdata   (ahb_hrdata),
    .m_ahb_hready   (ahb_hready),
    .m_ahb_hresp    (ahb_hresp)
);

ahb_lite_uart16550 u_uart (
    .HCLK      (clk),
    .HRESETn   (rst_n),
    .HADDR     (ahb_haddr),
    .HBURST    (ahb_hburst),
    .HMASTLOCK (1'b0),
    .HPROT     (4'b0010),
    .HSEL      (ahb_hsel),
    .HSIZE     (ahb_hsize),
    .HTRANS    (ahb_htrans),
    .HWDATA    (ahb_hwdata),
    .HWRITE    (ahb_hwrite),
    .HRDATA    (ahb_hrdata),
    .HREADY    (ahb_hready),
    .HRESP     (ahb_hresp),
    .SI_Endian (1'b0),
    .UART_SRX  (1'b1),      // RX unused (idles high)
    .UART_STX  (uart_txd),
    .UART_RTS  (),
    .UART_CTS  (1'b0),
    .UART_DTR  (),
    .UART_DSR  (1'b0),
    .UART_RI   (1'b0),
    .UART_DCD  (1'b0),
    .UART_BAUD (uart_baud),
    .UART_INT  (uart_int)
);

endmodule
