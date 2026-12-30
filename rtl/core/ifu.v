// ============================================================================
// RICK-III 4k Processor Release
// RELEASE   : 0.1 (Pre-release)
// SOURCE    : rtl/core/ifu.v
// ============================================================================
`timescale 1ns / 1ps

module ifu (
    input  wire                     clk,
    input  wire                     rst_n,

    input  wire                     pipe_stall_if,
    input  wire                     pipe_flush_if,
    input  wire                     pipe_stall_rf,
    input  wire                     pipe_flush_rf,

    input  wire [63:0]              pipe_pc_if,

    input  wire                     pipe_icache_bypass_rf,
    input  wire                     pipe_tlb_bypass_rf,
    input  wire                     tlb_invalid_if,
    input  wire                     tlb_hit_if,

    input  wire [63:0]              pipe_watchlo_rf,
    input  wire [31:0]              pipe_watchhi_rf,

    output wire [63:0]              icache_addr_if,
    output wire                     icache_req_if,

    input  wire [31:0]              icache_data_is,
    input  wire                     icache_hit_is,
    input  wire                     icache_miss_is,
    input  wire                     icache_refill_done_is,
    input  wire                     icache_vcei_err_is,
    input  wire [31:0]              icache_bypass_data_is,
    input  wire                     icache_bypass_valid_is,
    input  wire                     bus_err_i_is,

    output wire [63:0]              ifu_pc_if,
    output wire [31:0]              ifu_instr_is,

    output wire                     ifu_addr_misaligned_if,
    output wire                     ifu_watch_raw_if,
    output wire                     ifu_vcei_raw_if,
    output wire                     ifu_ibe_raw_if,
    output wire                     ifu_tlbl_raw_if,
    output wire                     ifu_tlbl_invalid_raw_if,

    output wire                     ifu_icache_bypass_if,
    output wire                     ifu_tlb_bypass_if,

    output wire                     ifu_stallreq_if,
    output wire                     ifu_flushreq_is,

    output wire                     ifu_is_capture_en,

    output wire                     ifu_is_new_fetch
);

wire ifu_stallreq_is;

reg [63:0] ifu_if_pc_q;
wire [31:0] ifu_is_instr_d;         reg [31:0] ifu_is_instr_q;
reg         ifu_is_captured_q;
reg         ifu_is_exc_d, ifu_is_exc_q;
wire        ifu_is_addr_misaligned_d; reg     ifu_is_addr_misaligned_q;
reg         ifu_is_watch_match_d, ifu_is_watch_match_q;
reg         ifu_is_vcei_err_d, ifu_is_vcei_err_q;
reg         ifu_is_ibe_err_d, ifu_is_ibe_err_q;
reg         ifu_is_icache_bypass_d, ifu_is_icache_bypass_q;
reg         ifu_is_tlb_bypass_d, ifu_is_tlb_bypass_q;
wire        ifu_is_watch_raw_d;     reg        ifu_is_watch_raw_q;
wire        ifu_is_vcei_raw_d;      reg        ifu_is_vcei_raw_q;
wire        ifu_is_ibe_raw_d;       reg        ifu_is_ibe_raw_q;
wire        ifu_is_tlbl_raw_d;      reg        ifu_is_tlbl_raw_q;
wire        ifu_is_tlbl_invalid_d;  reg        ifu_is_tlbl_invalid_q;

assign icache_addr_if = pipe_pc_if;
assign icache_req_if  = rst_n && !pipe_stall_if;

wire [31:0] ifu_is_instr_raw =
    icache_bypass_valid_is ? icache_bypass_data_is :
    icache_hit_is          ? icache_data_is :
    32'd0;

wire [31:0] ifu_is_instr_selected = ifu_is_instr_raw;

wire ifu_xkphys_canonical_kseg = (pipe_pc_if[63:40] == 40'hFFFFFFFFFF) &&
                                 pipe_pc_if[31];
wire ifu_xkphys_lowbad = (pipe_pc_if[63:62] == 2'b10) && !ifu_xkphys_canonical_kseg &&
                         (pipe_pc_if[58:36] != 23'd0);
wire ifu_is_addr_misaligned = (pipe_pc_if[1:0] != 2'd0) || ifu_xkphys_lowbad;

wire [63:0] ifu_watch_addr = {pipe_watchhi_rf[27:0], pipe_watchlo_rf[35:0]};
wire ifu_is_watch_raw = (pipe_pc_if == ifu_watch_addr);

wire ifu_is_tlbl_raw = (tlb_hit_if == 1'b0);

wire ifu_is_tlbl_invalid_raw = tlb_invalid_if;

wire ifu_tlb_fault_capture = ifu_is_tlbl_raw && ifu_stallreq_is &&
                             !pipe_stall_rf && !pipe_flush_rf;

assign ifu_is_instr_d            = ifu_stallreq_is ? 32'b0 : icache_bypass_valid_is ? icache_bypass_data_is[31:0] : icache_data_is[31:0];
assign ifu_is_addr_misaligned_d  = ifu_is_addr_misaligned;
assign ifu_is_watch_raw_d        = ifu_is_watch_raw;
assign ifu_is_vcei_raw_d         = icache_vcei_err_is;
assign ifu_is_ibe_raw_d          = bus_err_i_is;
assign ifu_is_tlbl_raw_d         = ifu_is_tlbl_raw;
assign ifu_is_tlbl_invalid_d      = ifu_is_tlbl_invalid_raw;

localparam [63:0] RESET_VECTOR = 64'hBFC0_0000;

reg flush_pending_q;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) flush_pending_q <= 1'b0;
    else        flush_pending_q <= pipe_flush_if;
end
always @(posedge clk or negedge rst_n) begin
    if (!rst_n)
        ifu_if_pc_q <= RESET_VECTOR;
    else if (flush_pending_q || (!ifu_stallreq_is && !pipe_stall_if))
        ifu_if_pc_q <= pipe_pc_if;

end

assign ifu_is_new_fetch =
    !ifu_is_captured_q || (pipe_pc_if != ifu_if_pc_q);
assign ifu_is_capture_en =
    !pipe_flush_if && !pipe_stall_if && ifu_is_new_fetch;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        ifu_is_instr_q            <= 32'd0;
        ifu_is_addr_misaligned_q  <= 1'b0;
        ifu_is_watch_raw_q        <= 1'b0;
        ifu_is_vcei_raw_q         <= 1'b0;
        ifu_is_ibe_raw_q          <= 1'b0;
        ifu_is_tlbl_raw_q         <= 1'b0;
        ifu_is_tlbl_invalid_q      <= 1'b0;
        ifu_is_captured_q         <= 1'b0;
    end else if (pipe_flush_if) begin

        ifu_is_instr_q            <= 32'd0;
        ifu_is_addr_misaligned_q  <= 1'b0;
        ifu_is_watch_raw_q        <= 1'b0;
        ifu_is_vcei_raw_q         <= 1'b0;
        ifu_is_ibe_raw_q          <= 1'b0;
        ifu_is_tlbl_raw_q         <= 1'b0;
        ifu_is_tlbl_invalid_q      <= 1'b0;
        ifu_is_captured_q         <= 1'b0;
    end else if (ifu_is_capture_en || ifu_tlb_fault_capture) begin
        ifu_is_instr_q            <= ifu_is_instr_d;
        ifu_is_addr_misaligned_q  <= ifu_is_addr_misaligned_d;
        ifu_is_watch_raw_q        <= ifu_is_watch_raw_d;
        ifu_is_vcei_raw_q         <= ifu_is_vcei_raw_d;
        ifu_is_ibe_raw_q          <= ifu_is_ibe_raw_d;
        ifu_is_tlbl_raw_q         <= ifu_is_tlbl_raw_d;
        ifu_is_tlbl_invalid_q      <= ifu_is_tlbl_invalid_d;
        ifu_is_captured_q         <= 1'b1;
    end
end

assign ifu_pc_if              = ifu_if_pc_q;
assign ifu_instr_is           = ifu_is_instr_q;
assign ifu_addr_misaligned_if = ifu_is_addr_misaligned_q;
assign ifu_watch_raw_if       = ifu_is_watch_raw_q;
assign ifu_vcei_raw_if        = ifu_is_vcei_raw_q;
assign ifu_ibe_raw_if         = ifu_is_ibe_raw_q;
assign ifu_tlbl_raw_if        = ifu_is_tlbl_raw_q;
assign ifu_tlbl_invalid_raw_if = ifu_is_tlbl_invalid_q;

assign ifu_icache_bypass_if   = pipe_icache_bypass_rf;
assign ifu_tlb_bypass_if      = pipe_tlb_bypass_rf;

assign ifu_stallreq_if = rst_n && icache_miss_is;
assign ifu_stallreq_is = ifu_stallreq_if;
assign ifu_flushreq_is = rst_n && ifu_tlbl_raw_if && (ifu_tlb_bypass_if == 1'b0);

endmodule
