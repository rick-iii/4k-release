// ============================================================================
// RICK-III 4k Processor Release
// RELEASE   : 0.1 (Pre-release)
// SOURCE    : rtl/fpu/fpu_top_dummy.v
// ============================================================================
`timescale 1ns / 1ps

module fpu_top_dummy (
    input  wire        clk,
    input  wire        rst_n,
    input  wire [31:0] cp0_status_rf,
    input  wire        pipe_stall_rf,
    input  wire        pipe_flush_rf,
    input  wire        pipe_br_likely_nullify,
    input  wire        fpu_oper_rdy_rf,

    input  wire        dec_fpu_family_rf,
    input  wire [5:0]  pipe_opcode_rf,
    input  wire [4:0]  pipe_rs_rf, pipe_rt_rf, pipe_rd_rf, pipe_sa_rf,
    input  wire [5:0]  pipe_funct_rf,

    input  wire [63:0] pipe_rs2data_rf,

    input  wire [63:0] alu_pc_rf,
    input  wire        in_delay_slot,

    input  wire        lsu_load_wen_tc,
    input  wire [4:0]  lsu_load_waddr_tc,
    input  wire [63:0] lsu_load_wdata_tc,
    input  wire        lsu_load_double_tc,

    output wire        fpu_stallreq_rf,
    output wire        fpu_exc_req,
    output wire [63:0] fpu_exc_epc,
    output wire        fpu_exc_bd,
    output wire        fpu_fpe_req,
    output wire [63:0] fpu_fpe_epc,
    output wire        fpu_fpe_bd,
    output wire        fpu_inflight,
    output wire        fpu_c_bit,
    output wire        fpu_mov_we_rf,
    output wire [63:0] fpu_mov_data_rf,
    output wire        fpu_store_sel_rf,
    output wire [63:0] fpu_store_data_rf
);

assign fpu_stallreq_rf  = 1'b0;
assign fpu_exc_req      = 1'b0;
assign fpu_exc_epc      = 64'd0;
assign fpu_exc_bd       = 1'b0;
assign fpu_fpe_req      = 1'b0;
assign fpu_fpe_epc      = 64'd0;
assign fpu_fpe_bd       = 1'b0;
assign fpu_inflight     = 1'b0;
assign fpu_c_bit        = 1'b0;
assign fpu_mov_we_rf    = 1'b0;
assign fpu_mov_data_rf  = 64'd0;
assign fpu_store_sel_rf = 1'b0;
assign fpu_store_data_rf = 64'd0;

endmodule
