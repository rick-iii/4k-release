// ============================================================================
// RICK-III 4k Processor Release
// RELEASE   : 0.1 (Pre-release)
// SOURCE    : rtl/core/icache_dataram_wrapper_generic.v
// ============================================================================
module icache_dataram_wrapper_generic #(
    parameter ADDR_WIDTH = 10,
    parameter DATA_WIDTH = 512
)(
    input  wire                   clk,
    input  wire                   rst_n,

    input  wire                   a_ren,
    input  wire [ADDR_WIDTH-1:0] a_addr,
    output wire [DATA_WIDTH-1:0] a_rdata,

    input  wire                   a_wen,
    input  wire [DATA_WIDTH-1:0] a_wdata
);

reg [DATA_WIDTH-1:0] mem [0:(1<<ADDR_WIDTH)-1];

integer j;
initial begin
    for (j = 0; j < (1<<ADDR_WIDTH); j = j + 1) begin
        mem[j] = {DATA_WIDTH{1'b0}};
    end
end

assign a_rdata = mem[a_addr];

always @(posedge clk) begin
    if (rst_n && a_wen)
        mem[a_addr] <= a_wdata;
end

endmodule
