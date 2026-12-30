// axi_ahb_bridge.v — AXI4 (single-beat) to AHB-Lite bridge.
//
// Adapts the core's AXI4 master to the AHB-Lite slave interface of the
// ahb_lite_uart16550.
//
// Data conventions on the AXI side (standard AXI4 narrow transfers):
//  - WRITES: the LSU presents the 8-byte-aligned address (awaddr & ~7) with
//    the data byte-lane-shifted (WDATA[8*lane +: 8]) and WSTRB selecting the
//    byte lanes.  The bridge derives the real byte address from the lowest
//    set WSTRB bit (HADDR = awaddr + byte_offset) and the byte value from
//    that lane (HWDATA[7:0] = WDATA[8*byte_offset +: 8]).
//  - READS: the LSU issues a single-beat narrow read (ARSIZE=0/1/2/3 for
//    byte/half/word/dword) with the exact byte address in ARADDR.  AXI
//    places the requested bytes on the byte lanes selected by ARADDR[2:0]
//    within the 8-byte beat: lanes [31:0] when ARADDR[2]=0, lanes [63:32]
//    when ARADDR[2]=1, and both slots for an 8-byte (ARSIZE=3) read.  The
//    bridge does one AHB word read per covered 32-bit slot (two only for an
//    8-byte read) and replicates the UART's byte value across the four byte
//    lanes of that slot (the UART registers are byte-wide and ignore
//    HADDR[1:0], so all four bytes of a slot return the same register).
//
// AHB protocol: the UART's HREADY asserts in S_IDLE, drops during the
// S_WRITE/S_READ action cycle, and re-asserts on completion.  The bridge
// holds the DATA phase (HTRANS=IDLE, HSEL=0 — the address phase already
// latched) until HREADY returns, then completes the AXI transaction.
//
// Single-beat only (AWLEN/ARLEN must be 0 — nothing bursts to the UART).

module axi_ahb_bridge #(
    parameter AXI_DATA_WIDTH = 64,
    parameter AXI_ADDR_WIDTH = 64,
    parameter AXI_ID_WIDTH   = 4,
    parameter AXI_STRB_WIDTH = 8
) (
    input  wire                            clk,
    input  wire                            rst_n,

    // ---- AXI4 slave (from the crossbar master port) ----
    input  wire [AXI_ID_WIDTH-1:0]         s_axi_awid,
    input  wire [AXI_ADDR_WIDTH-1:0]       s_axi_awaddr,
    input  wire [7:0]                      s_axi_awlen,
    input  wire [2:0]                      s_axi_awsize,
    input  wire [1:0]                      s_axi_awburst,
    input  wire                            s_axi_awvalid,
    output wire                            s_axi_awready,
    input  wire [AXI_DATA_WIDTH-1:0]       s_axi_wdata,
    input  wire [AXI_STRB_WIDTH-1:0]       s_axi_wstrb,
    input  wire                            s_axi_wlast,
    input  wire                            s_axi_wvalid,
    output wire                            s_axi_wready,
    output wire [AXI_ID_WIDTH-1:0]         s_axi_bid,
    output wire [1:0]                      s_axi_bresp,
    output wire                            s_axi_bvalid,
    input  wire                            s_axi_bready,
    input  wire [AXI_ID_WIDTH-1:0]         s_axi_arid,
    input  wire [AXI_ADDR_WIDTH-1:0]       s_axi_araddr,
    input  wire [7:0]                      s_axi_arlen,
    input  wire [2:0]                      s_axi_arsize,
    input  wire [1:0]                      s_axi_arburst,
    input  wire                            s_axi_arvalid,
    output wire                            s_axi_arready,
    output wire [AXI_DATA_WIDTH-1:0]       s_axi_rdata,
    output wire [AXI_ID_WIDTH-1:0]         s_axi_rid,
    output wire [1:0]                      s_axi_rresp,
    output wire                            s_axi_rvalid,
    output wire                            s_axi_rlast,
    input  wire                            s_axi_rready,

    // ---- AHB-Lite master (to the UART) ----
    output wire [31:0]                     m_ahb_haddr,
    output wire [2:0]                      m_ahb_hburst,
    output wire                            m_ahb_hsel,
    output wire [2:0]                      m_ahb_hsize,
    output wire [1:0]                      m_ahb_htrans,
    output wire [31:0]                     m_ahb_hwdata,
    output wire                            m_ahb_hwrite,
    input  wire [31:0]                     m_ahb_hrdata,
    input  wire                            m_ahb_hready,
    input  wire                            m_ahb_hresp
);

    // ------------------------------------------------------------------
    // FSM
    // ------------------------------------------------------------------
    localparam [2:0] S_IDLE    = 3'd0,
                     S_WR_ADDR = 3'd1,
                     S_WR_DATA = 3'd2,
                     S_RD_ADDR = 3'd3,
                     S_RD_DATA = 3'd4;

    reg [2:0]  state_q;
    reg        is_write_q;          // 1 = write in flight
    reg        rd_hi_q;             // 1 = second (high-word) AHB read pending
    reg        rd_hi_done_q;        // 1 = high-word read completed
    reg [2:0]  rd_size_q;           // ARSIZE of the in-flight read (AHB HSIZE)
    reg [AXI_ID_WIDTH-1:0]   id_q;
    reg [AXI_ADDR_WIDTH-1:0] addr_q;
    reg [AXI_DATA_WIDTH-1:0] wdata_q;
    reg [AXI_DATA_WIDTH-1:0] rdata_q;
    reg [2:0]  wr_byte_off_q;

    // ------------------------------------------------------------------
    // AXI accept (single-beat only, AW+W presented together)
    // ------------------------------------------------------------------
    wire accept_aw = (state_q == S_IDLE) && s_axi_awvalid && s_axi_wvalid && (s_axi_awlen == 8'd0);
    wire accept_ar = (state_q == S_IDLE) && s_axi_arvalid && (s_axi_arlen == 8'd0) && !accept_aw;

    assign s_axi_awready = accept_aw;
    assign s_axi_wready  = accept_aw;
    assign s_axi_arready = accept_ar;

    // ------------------------------------------------------------------
    // AXI -> byte-address/data decoding (see header comment)
    // ------------------------------------------------------------------
    // Write byte offset = lowest set WSTRB bit
    wire [2:0] wr_byte_off =
        s_axi_wstrb[0] ? 3'd0 : s_axi_wstrb[1] ? 3'd1 : s_axi_wstrb[2] ? 3'd2 :
        s_axi_wstrb[3] ? 3'd3 : s_axi_wstrb[4] ? 3'd4 : s_axi_wstrb[5] ? 3'd5 :
        s_axi_wstrb[6] ? 3'd6 : 3'd7;
    // Write byte value = WDATA[8*byte_off +: 8]
    wire [7:0] wr_byte = wdata_q[8*wr_byte_off_q +: 8];

    // Read slot placement: ARADDR[2] selects the low/high 32-bit half of the
    // 8-byte AXI beat; an 8-byte read (ARSIZE=3, address 8B-aligned) covers
    // both halves, low first then high (rd_hi_done_q selects the second).
    wire rd_slot_hi = rd_hi_q ? rd_hi_done_q : addr_q[2];

    // ------------------------------------------------------------------
    // AHB master outputs
    // ------------------------------------------------------------------
    // Address phase only during the *_ADDR states; HTRANS=IDLE / HSEL=0 in
    // the data phase so the UART does not re-latch and start a duplicate
    // transfer when HREADY returns (its NeedAction = HTRANS!=IDLE && HSEL).
    localparam [1:0] AHB_TRANS_IDLE   = 2'b00,
                     AHB_TRANS_NONSEQ = 2'b10;
    localparam [2:0] AHB_BURST_INCR   = 3'b011;

    wire in_addr_phase = (state_q == S_WR_ADDR) || (state_q == S_RD_ADDR);

    // AHB address: writes use the decoded byte address; reads use the exact
    // AXI byte address (+4 for the high slot of an 8-byte read, selected by
    // rd_hi_done_q: 0 = low slot first, 1 = high slot).  The UART wrapper
    // selects its word-spaced registers by HADDR[4:2] and ignores HADDR[1:0],
    // so a narrow byte/half read hits the same register as its word slot.
    wire [31:0] wr_haddr = {addr_q[31:3], 3'b000} + {29'd0, wr_byte_off_q};
    wire [31:0] rd_haddr = addr_q[31:0] + (rd_hi_done_q ? 32'd4 : 32'd0);
    // AHB transfer size for reads follows ARSIZE (0=byte, 1=half, 2/3=word;
    // an 8-byte AXI read is two word-slot AHB reads).
    wire [2:0]  rd_hsize = (rd_size_q == 3'd0) ? 3'b000 :
                           (rd_size_q == 3'd1) ? 3'b001 : 3'b010;

    assign m_ahb_haddr  = is_write_q ? wr_haddr : rd_haddr;
    assign m_ahb_hburst = AHB_BURST_INCR;
    assign m_ahb_hsel   = in_addr_phase;
    assign m_ahb_hsize  = is_write_q ? 3'b010 : rd_hsize;  // writes: word-spaced UART regs
    assign m_ahb_htrans = in_addr_phase ? AHB_TRANS_NONSEQ : AHB_TRANS_IDLE;
    assign m_ahb_hwdata = {24'b0, wr_byte};
    assign m_ahb_hwrite = (state_q == S_WR_ADDR) || (state_q == S_WR_DATA);

    // ------------------------------------------------------------------
    // FSM
    // ------------------------------------------------------------------
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state_q      <= S_IDLE;
            is_write_q   <= 1'b0;
            rd_hi_q      <= 1'b0;
            rd_hi_done_q <= 1'b0;
            rd_size_q    <= 3'd0;
            id_q         <= {AXI_ID_WIDTH{1'b0}};
            addr_q       <= {AXI_ADDR_WIDTH{1'b0}};
            wdata_q      <= {AXI_DATA_WIDTH{1'b0}};
            wr_byte_off_q<= 3'd0;
            rdata_q      <= {AXI_DATA_WIDTH{1'b0}};
        end else begin
            case (state_q)
                S_IDLE: begin
                    if (accept_aw) begin
                        is_write_q   <= 1'b1;
                        id_q         <= s_axi_awid;
                        addr_q       <= s_axi_awaddr;
                        wdata_q      <= s_axi_wdata;
                        wr_byte_off_q<= wr_byte_off;
                        state_q      <= S_WR_ADDR;
                    end else if (accept_ar) begin
                        is_write_q   <= 1'b0;
                        id_q         <= s_axi_arid;
                        addr_q       <= s_axi_araddr;
                        // Only an 8-byte (dword) read spans both 32-bit slots;
                        // narrower reads stay within the ARADDR[2] half.
                        rd_hi_q      <= (s_axi_arsize == 3'd3);
                        rd_size_q    <= s_axi_arsize;
                        rd_hi_done_q <= 1'b0;
                        rdata_q      <= {AXI_DATA_WIDTH{1'b0}};
                        state_q      <= S_RD_ADDR;
                    end
                end
                S_WR_ADDR: state_q <= S_WR_DATA;      // 1-cycle address phase
                S_WR_DATA: if (m_ahb_hready) state_q <= S_IDLE;   // completed
                S_RD_ADDR: state_q <= S_RD_DATA;
                S_RD_DATA: begin
                    if (m_ahb_hready) begin
                        // Latch HRDATA[7:0] into the current 32-bit slot's
                        // byte lanes (replicated — the UART returns the same
                        // register for all four bytes of a word slot).
                        if (rd_slot_hi) begin
                            rdata_q[39:32]  <= m_ahb_hrdata[7:0];
                            rdata_q[47:40]  <= m_ahb_hrdata[7:0];
                            rdata_q[55:48]  <= m_ahb_hrdata[7:0];
                            rdata_q[63:56]  <= m_ahb_hrdata[7:0];
                        end else begin
                            rdata_q[7:0]    <= m_ahb_hrdata[7:0];
                            rdata_q[15:8]   <= m_ahb_hrdata[7:0];
                            rdata_q[23:16]  <= m_ahb_hrdata[7:0];
                            rdata_q[31:24]  <= m_ahb_hrdata[7:0];
                        end
                        if (rd_hi_q && !rd_hi_done_q) begin
                            rd_hi_done_q <= 1'b1;     // read the high slot next
                            state_q      <= S_RD_ADDR;
                        end else begin
                            state_q      <= S_IDLE;
                        end
                    end
                end
                default: state_q <= S_IDLE;
            endcase
        end
    end

    // ------------------------------------------------------------------
    // AXI responses
    // ------------------------------------------------------------------
    // Write response: pulse BVALID after the AHB write completes, held until
    // BREADY.
    reg bvalid_q;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)                        bvalid_q <= 1'b0;
        else if (bvalid_q && s_axi_bready) bvalid_q <= 1'b0;
        else if (is_write_q && (state_q == S_WR_DATA) && m_ahb_hready)
                                           bvalid_q <= 1'b1;
    end
    assign s_axi_bvalid = bvalid_q;
    assign s_axi_bid    = id_q;
    assign s_axi_bresp  = 2'b00;

    // Read response: RVALID after the last AHB read completes, held until
    // RREADY.
    reg rvalid_q;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)                          rvalid_q <= 1'b0;
        else if (rvalid_q && s_axi_rready)   rvalid_q <= 1'b0;
        else if (!is_write_q && (state_q == S_RD_DATA) && m_ahb_hready &&
                 (!rd_hi_q || rd_hi_done_q)) rvalid_q <= 1'b1;
    end
    assign s_axi_rvalid = rvalid_q;
    assign s_axi_rlast  = rvalid_q;               // single beat
    assign s_axi_rid    = id_q;
    assign s_axi_rresp  = 2'b00;
    assign s_axi_rdata  = rdata_q;

endmodule
