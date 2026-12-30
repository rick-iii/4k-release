// ============================================================================
// RICK-III 4k Processor Release
// RELEASE   : 0.1 (Pre-release)
// SOURCE    : rtl/fpu/fpu_fcsr.v
// ============================================================================
`timescale 1ns / 1ps

module fpu_fcsr (
    input  wire        clk,
    input  wire        rst_n,

    input  wire        ctc1_we,
    input  wire [31:0] ctc1_wdata,

    input  wire        commit_we,
    input  wire [5:0]  commit_cause,
    input  wire        commit_c_we,
    input  wire        commit_c,
    input  wire        commit_flags_we,

    input  wire        fpu_trap_we,
    input  wire [5:0]  fpu_trap_cause,

    output wire [31:0] fcr31_out,
    output wire [31:0] fcr0_out,
    output wire [1:0]  rm_out,
    output wire        fs_out,
    output wire        c_out,
    output wire [4:0]  enables_out,
    output wire [4:0]  flags_out,
    output wire [5:0]  cause_out
);

reg [31:0] fcr31;

wire [1:0]  rm      = fcr31[1:0];
wire        fs      = fcr31[24];
wire        c       = fcr31[23];
wire [5:0]  cause   = fcr31[17:12];
wire [4:0]  enables = fcr31[11:7];
wire [4:0]  flags   = fcr31[6:2];

localparam [31:0] FCR31_MASK = 32'h0183_FFFF;

wire [4:0] trap_cause = { commit_cause[4] && enables[4],
                          commit_cause[3] && enables[3],
                          commit_cause[2] && enables[2],
                          commit_cause[1] && enables[1],
                          commit_cause[0] && enables[0] };
wire [4:0] flag_set = { commit_cause[4], commit_cause[3], commit_cause[2],
                        commit_cause[1], commit_cause[0] } & ~trap_cause;

always @(posedge clk) begin
    if (!rst_n)
        fcr31 <= 32'd0;
    else if (ctc1_we)
        fcr31 <= ctc1_wdata & FCR31_MASK;
    else begin

        if (fpu_trap_we) fcr31[17:12] <= fpu_trap_cause;
        else if (commit_we) fcr31[17:12] <= commit_cause;
        if (commit_c_we) fcr31[23] <= commit_c;

        if (commit_we && commit_flags_we && (|flag_set))
            fcr31[6:2] <= flags | flag_set;
    end
end

assign fcr31_out   = fcr31;
assign fcr0_out    = 32'h0000_0550;
assign rm_out      = rm;
assign fs_out      = fs;
assign c_out       = c;
assign enables_out = enables;
assign flags_out   = flags;
assign cause_out   = cause;

endmodule
