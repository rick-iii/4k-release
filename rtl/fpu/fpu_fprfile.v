// ============================================================================
// RICK-III 4k Processor Release
// RELEASE   : 0.1 (Pre-release)
// SOURCE    : rtl/fpu/fpu_fprfile.v
// ============================================================================
`timescale 1ns / 1ps

module fpu_fprfile (
    input  wire        clk,
    input  wire        rst_n,

    input  wire [4:0]  ra1,
    input  wire [4:0]  ra2,
    input  wire [4:0]  ra3,
    output reg  [63:0] rd1,
    output reg  [63:0] rd2,
    output reg  [63:0] rd3,

    input  wire        pa_wen,
    input  wire [1:0]  pa_wbe,
    input  wire [4:0]  pa_waddr,
    input  wire [63:0] pa_wdata,

    input  wire        pb_wen,
    input  wire [1:0]  pb_wbe,
    input  wire [4:0]  pb_waddr,
    input  wire [63:0] pb_wdata,

    input  wire        pc_wen,
    input  wire [1:0]  pc_wbe,
    input  wire [4:0]  pc_waddr,
    input  wire [63:0] pc_wdata
);

(* ram_style = "registers" *) reg [63:0] fgr [0:31];

always @(*) begin
    rd1 = fgr[ra1];
    rd2 = fgr[ra2];
    rd3 = fgr[ra3];
end

always @(posedge clk) begin
    if (pa_wen) begin
        if (pa_wbe[1]) fgr[pa_waddr][63:32] <= pa_wdata[63:32];
        if (pa_wbe[0]) fgr[pa_waddr][31:0]  <= pa_wdata[31:0];
    end
    if (pb_wen) begin
        if (pb_wbe[1]) fgr[pb_waddr][63:32] <= pb_wdata[63:32];
        if (pb_wbe[0]) fgr[pb_waddr][31:0]  <= pb_wdata[31:0];
    end
    if (pc_wen) begin
        if (pc_wbe[1]) fgr[pc_waddr][63:32] <= pc_wdata[63:32];
        if (pc_wbe[0]) fgr[pc_waddr][31:0]  <= pc_wdata[31:0];
    end
end

endmodule
