// ============================================================================
// RICK-III 4k Processor Release
// RELEASE   : 0.1 (Pre-release)
// SOURCE    : rtl/fpu/fpu_msb.v
// ============================================================================
`timescale 1ns / 1ps

module fpu_msb (
    input  wire [63:0] v,
    output wire [6:0]  idx
);

wire [15:0] h = {|v[63:60], |v[59:56], |v[55:52], |v[51:48],
                 |v[47:44], |v[43:40], |v[39:36], |v[35:32],
                 |v[31:28], |v[27:24], |v[23:20], |v[19:16],
                 |v[15:12], |v[11: 8], |v[ 7: 4], |v[ 3: 0]};

reg [3:0] hn;
always @(*) begin
    if      (h[15]) hn = 4'd15;
    else if (h[14]) hn = 4'd14;
    else if (h[13]) hn = 4'd13;
    else if (h[12]) hn = 4'd12;
    else if (h[11]) hn = 4'd11;
    else if (h[10]) hn = 4'd10;
    else if (h[9])  hn = 4'd9;
    else if (h[8])  hn = 4'd8;
    else if (h[7])  hn = 4'd7;
    else if (h[6])  hn = 4'd6;
    else if (h[5])  hn = 4'd5;
    else if (h[4])  hn = 4'd4;
    else if (h[3])  hn = 4'd3;
    else if (h[2])  hn = 4'd2;
    else if (h[1])  hn = 4'd1;
    else            hn = 4'd0;
end

wire [3:0] nb = v[hn*4 +: 4];
reg [1:0] nl;
always @(*) begin
    if      (nb[3]) nl = 2'd3;
    else if (nb[2]) nl = 2'd2;
    else if (nb[1]) nl = 2'd1;
    else            nl = 2'd0;
end

assign idx = |v ? {1'b0, hn, nl} : 7'd64;

endmodule
