// ============================================================================
// RICK-III 4k Processor Release
// RELEASE   : 0.1 (Pre-release)
// SOURCE    : rtl/core/icache_tagram_wrapper_generic.v
// ============================================================================
module icache_tagram_wrapper_generic #(
    parameter ADDR_WIDTH = 10,
    parameter TAG_WIDTH  = 51,
    parameter ENTRY_WIDTH = 1 + TAG_WIDTH
)(
    input  wire                     clk,
    input  wire                     rst_n,

    input  wire                     a_ren,
    input  wire [ADDR_WIDTH-1:0]   a_addr,
    output wire [ENTRY_WIDTH-1:0]  a_rdata,

    input  wire                     a_wen,
    input  wire [ENTRY_WIDTH-1:0]  a_wdata
);

reg [ENTRY_WIDTH-1:0] mem [0:(1<<ADDR_WIDTH)-1];

integer i;
initial begin
    for (i = 0; i < (1<<ADDR_WIDTH); i = i + 1) begin
        mem[i] = {ENTRY_WIDTH{1'b0}};
    end
end

assign a_rdata = mem[a_addr];

always @(posedge clk) begin
    if (rst_n && a_wen)
        mem[a_addr] <= a_wdata;
end

endmodule
