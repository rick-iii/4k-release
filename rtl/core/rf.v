// ============================================================================
// RICK-III 4k Processor Release
// RELEASE   : 0.1 (Pre-release)
// SOURCE    : rtl/core/rf.v
// ============================================================================
`timescale 1ns / 1ps

module rf (
    input  wire                     clk,
    input  wire                     rst_n,

    input  wire [4:0]               regfile_rs1addr_rf,
    input  wire [4:0]               regfile_rs2addr_rf,

    input  wire [63:0]              regfile_wdata_wb,
    input  wire [4:0]               regfile_waddr_wb,
    input  wire                     regfile_we_wb,

    output wire [63:0]              regfile_rs1data_rf,
    output wire [63:0]              regfile_rs2data_rf
);

(* ram_style = "registers" *) reg [63:0] regfile_array [0:31];

integer rf_init_i;
initial begin
    for (rf_init_i = 0; rf_init_i < 32; rf_init_i = rf_init_i + 1)
        regfile_array[rf_init_i] = 64'd0;
end

always @(posedge clk) begin
    if (regfile_we_wb && regfile_waddr_wb != 5'd0) begin
        regfile_array[regfile_waddr_wb] <= regfile_wdata_wb;
    end
end

wire [63:0] regfile_rs1data_raw = regfile_array[regfile_rs1addr_rf];
wire [63:0] regfile_rs2data_raw = regfile_array[regfile_rs2addr_rf];

assign regfile_rs1data_rf = (regfile_rs1addr_rf == 5'd0) ? 64'd0 : regfile_rs1data_raw;
assign regfile_rs2data_rf = (regfile_rs2addr_rf == 5'd0) ? 64'd0 : regfile_rs2data_raw;

endmodule
