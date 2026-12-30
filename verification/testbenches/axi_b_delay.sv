// axi_b_delay.sv — testbench model: optional AXI B-channel (write response)
// latency for the reduced 1:1 arch SoC harness.
//
// The real RICK-III SoC returns B ~8-15 cycles after W (crossbar W simple
// buffer + B register stages + arbitration/victim contention), keeping the
// LSU's bus_store_pending high while an older load is parked in TC and
// exposing the younger-store-into-older-load forwarding bug.  The 1:1 arch
// wrapper's combinational crossbar + fast axi_ram returns B in ~2 cycles
// and hides it.  This optional B delay (default 0 = pure passthrough, no
// behavior change for any existing test) makes the arch harness faithful to
// the SoC write path so the race is arch-reproducible.
//
// Implementation: N-deep registered pipeline on the CPU-facing B response
// (bid/bresp/bvalid).  The slave-side bready passes straight through (the
// crossbar absorbs the slave response immediately, exactly like the real
// SoC), so the RAM write FSM never blocks.  Only the CPU-visible response is
// delayed by the pipeline.  The CPU's m_axi_bready is level (b_valid_q gated
// with ~overflow), so the re-presented valid is accepted promptly.
//
// NON-SYNTHESIZABLE TB model.  Must live in the testbench, never in RTL.

`timescale 1ns / 1ps

module axi_b_delay #(
    parameter int ID_WIDTH = 4,
    parameter int MAX_DEPTH = 16
)(
    input  wire                  clk,
    input  wire                  rst_n,
    // slave side (crossbar)
    input  wire [ID_WIDTH-1:0]   xb_axi_bid,
    input  wire [1:0]            xb_axi_bresp,
    input  wire                  xb_axi_bvalid,
    output wire                  xb_axi_bready,
    // CPU side
    output wire [ID_WIDTH-1:0]   axi_bid,
    output wire [1:0]            axi_bresp,
    output wire                  axi_bvalid,
    input  wire                  axi_bready
);

    localparam int DMAX = 16;              // fixed max depth of the pipeline
    int delay_cyc;
    initial begin
        delay_cyc = 0;
        if (!$value$plusargs("ARCH_B_DELAY_CYC=%0d", delay_cyc)) delay_cyc = 0;
        if (delay_cyc > DMAX) delay_cyc = DMAX;
    end

    // Registered pipeline of depth DMAX (tap taken at delay_cyc).
    logic [ID_WIDTH-1:0] bid_q   [0:DMAX-1];
    logic [1:0]          bresp_q [0:DMAX-1];
    logic                bvalid_q[0:DMAX-1];

    integer i;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            for (i = 0; i < DMAX; i++) begin
                bid_q[i]   <= '0;
                bresp_q[i] <= 2'b00;
                bvalid_q[i] <= 1'b0;
            end
        end else if (delay_cyc > 0) begin
            bid_q[0]   <= xb_axi_bid;
            bresp_q[0] <= xb_axi_bresp;
            bvalid_q[0] <= xb_axi_bvalid;
            for (i = 1; i < DMAX; i++) begin
                bid_q[i]   <= bid_q[i-1];
                bresp_q[i] <= bresp_q[i-1];
                bvalid_q[i] <= bvalid_q[i-1];
            end
        end
    end

    assign axi_bid      = (delay_cyc == 0) ? xb_axi_bid    : bid_q[delay_cyc-1];
    assign axi_bresp    = (delay_cyc == 0) ? xb_axi_bresp  : bresp_q[delay_cyc-1];
    assign axi_bvalid   = (delay_cyc == 0) ? xb_axi_bvalid : bvalid_q[delay_cyc-1];
    assign xb_axi_bready = axi_bready;

endmodule
