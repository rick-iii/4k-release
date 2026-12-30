// ============================================================================
// RICK-III 4k Processor Release
// RELEASE   : 0.1 (Pre-release)
// SOURCE    : rtl/fpu/fpu_float_unpack.v
// ============================================================================
`timescale 1ns / 1ps

module fpu_float_unpack (
    input  wire        is_d,
    input  wire [63:0] q,
    output reg  [2:0]  cls,
    output reg        sign,
    output reg  signed [15:0] e,
    output reg  [53:0] m
);

reg  [7:0]  e8;
reg  [10:0] e11;
reg  [6:0]  k;
wire [6:0]  k_msb;
wire [63:0] fr64;

assign fr64 = is_d ? {12'd0, q[51:0]} : {41'd0, q[22:0]};
fpu_msb u_msb (.v(fr64), .idx(k_msb));

always @(*) begin

    cls = 3'd0; e = 16'sd0; m = 54'd0; k = 7'd0;
    e8 = 8'd0; e11 = 11'd0;
    sign = is_d ? q[63] : q[31];
    if (!is_d) begin
        e8 = q[30:23];
        if (e8 == 8'd0) begin
            if (q[22:0] == 23'd0) begin
                cls = 3'd0; e = 16'sd0; m = 54'd0;
            end else begin
                cls = 3'd1;
                k = k_msb;
                e = {9'd0, k} - 16'sd149;
                m = {31'd0, q[22:0]} << (53 - k);
            end
        end else if (e8 == 8'd255) begin
            cls = (q[22:0] == 23'd0) ? 3'd3 : (q[22] ? 3'd4 : 3'd5);
            e = 16'sd0; m = 54'd0;
        end else begin
            cls = 3'd2;
            e   = {8'd0, e8} - 16'sd127;
            m   = {1'b1, q[22:0], 30'd0};
        end
    end else begin
        e11 = q[62:52];
        if (e11 == 11'd0) begin
            if (q[51:0] == 52'd0) begin
                cls = 3'd0; e = 16'sd0; m = 54'd0;
            end else begin
                cls = 3'd1;
                k = k_msb;
                e = {9'd0, k} - 16'sd1074;
                m = {2'd0, q[51:0]} << (53 - k);
            end
        end else if (e11 == 11'h7ff) begin
            cls = (q[51:0] == 52'd0) ? 3'd3 : (q[51] ? 3'd4 : 3'd5);
            e = 16'sd0; m = 54'd0;
        end else begin
            cls = 3'd2;
            e   = {5'd0, e11} - 16'sd1023;
            m   = {1'b1, q[51:0], 1'b0};
        end
    end
end

endmodule
