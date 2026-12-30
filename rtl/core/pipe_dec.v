// ============================================================================
// RICK-III 4k Processor Release
// RELEASE   : 0.1 (Pre-release)
// SOURCE    : rtl/core/pipe_dec.v
// ============================================================================
`timescale 1ns / 1ps

module pipe_dec (

    input  wire                     clk,
    input  wire                     rst_n,
    input  wire [31:0]              ifu_instr_is,
    input  wire                     ifu_stallreq_if,
    input  wire                     pipe_flush_rf,
    input  wire                     pipe_flush_ex,
    input  wire                     pipe_stall_rf,

    output wire [6:0]               dec_opcode_rf,
    output wire [4:0]               dec_rs_rf,
    output wire [4:0]               dec_rt_rf,
    output wire [4:0]               dec_rd_rf,
    output wire [15:0]              dec_imm_rf,
    output wire [25:0]              dec_target_rf,
    output wire [5:0]               dec_funct_rf,
    output wire [4:0]               dec_shamt_rf,

    output wire                     dec_is_branch_rf,
    output wire                     dec_is_load_rf,
    output wire                     dec_is_store_rf,
    output wire                     dec_is_alu_rf,
    output wire                     dec_is_mdu_rf,
    output wire                     dec_is_cp0_rf,
    output wire                     dec_is_cp0_rd_rf,
    output wire                     dec_is_cp0_wr_rf,
    output wire                     dec_is_eret_rf,
    output wire                     dec_is_tlbr_rf,
    output wire                     dec_is_tlbp_rf,
    output wire                     dec_is_tlbwr_rf,
    output wire                     dec_is_tlbwi_rf,
    output wire                     dec_is_sync_rf,

    output wire                     dec_is_ldl_ldr_rf,
    output wire                     dec_is_sdl_sdr_rf,

    output wire                     dec_fpu_family_rf,
    output wire                     dec_is_fpu_ld_rf,

    output wire                     dec_is_ll_rf,
    output wire                     dec_is_sc_rf,

    output wire                     dec_is_cache_rf,
    output wire                     dec_is_cache_exc_rf,
    output wire [2:0]               dec_cache_op_rf,
    output wire                     dec_cache_is_d_rf,
    output wire                     dec_cache_is_sec_rf,

    output wire                     dec_is_ldl_rf,
    output wire                     dec_is_ldr_rf,
    output wire                     dec_is_sdl_rf,
    output wire                     dec_is_sdr_rf,

    output wire                     dec_is_lwl_rf,
    output wire                     dec_is_lwr_rf,
    output wire                     dec_is_swl_rf,
    output wire                     dec_is_swr_rf,

    output wire                     dec_is_branch_likely_rf,

    output wire [1:0]               dec_mem_size_rf,
    output wire                     dec_mem_signed_rf,

    output wire                     dec_syscall_exc_rf,
    output wire                     dec_break_exc_rf,
    output wire                     dec_reserved_exc_rf,
    output wire                     dec_cop_unusable_exc_rf,
    output wire [1:0]               dec_cop_num_rf,
    output wire                     dec_cop_rf_stage_rf,
    output wire                     dec_trap_exc_rf,
    output wire                     dec_is_64bit_rf,
    output wire                     dec_cop0_exc_rf,
    output wire                     dec_is_64bit_comb_rf,
    output wire                     dec_is_cop0_comb_rf,
    output wire                     dec_is_cop_comb_rf,

    output wire                     dec_syscall_exc_comb_out,
    output wire                     dec_break_exc_comb_out,
    output wire                     dec_reserved_exc_comb_out,
    output wire                     dec_ovtrap_capable_comb_out,

	output reg [31:0]              dec_instr_rf

);

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) dec_instr_rf <= 32'd0;
    else if (pipe_flush_rf) dec_instr_rf <= 32'd0;
    else if (!pipe_stall_rf) dec_instr_rf <= ifu_instr_is;
end

assign dec_opcode_rf   = {1'b0, dec_instr_rf[31:26]};
assign dec_rs_rf       = dec_instr_rf[25:21];
assign dec_rt_rf       = dec_instr_rf[20:16];
assign dec_rd_rf       = dec_instr_rf[15:11];
assign dec_shamt_rf    = dec_instr_rf[10:6];
assign dec_funct_rf    = dec_instr_rf[5:0];
assign dec_imm_rf      = dec_instr_rf[15:0];
assign dec_target_rf   = dec_instr_rf[25:0];

wire dec_is_trap_imm_rf = (dec_opcode_rf == 7'd1) &&
                          ((dec_rt_rf == 5'd8)  || (dec_rt_rf == 5'd9)  ||
                           (dec_rt_rf == 5'd10) || (dec_rt_rf == 5'd11) ||
                           (dec_rt_rf == 5'd12) || (dec_rt_rf == 5'd14));

wire dec_is_trap_reg_rf = (dec_opcode_rf == 7'd0) &&
    (dec_funct_rf == 6'd48 ||
     dec_funct_rf == 6'd49 ||
     dec_funct_rf == 6'd50 ||
     dec_funct_rf == 6'd51 ||
     dec_funct_rf == 6'd52 ||
     dec_funct_rf == 6'd54);

wire dec_trap_exc_comb = dec_is_trap_imm_rf || dec_is_trap_reg_rf;

wire dec_is_beq_bne_rf     = (dec_opcode_rf == 7'd4) || (dec_opcode_rf == 7'd5);
wire dec_is_blez_bgtz_rf    = (dec_opcode_rf == 7'd6) || (dec_opcode_rf == 7'd7);
wire dec_is_j_jal_rf        = (dec_opcode_rf == 7'd2) || (dec_opcode_rf == 7'd3);
wire dec_is_jr_rf           = (dec_opcode_rf == 7'd0) && (dec_funct_rf == 6'd8);
wire dec_is_jalr_rf         = (dec_opcode_rf == 7'd0) && (dec_funct_rf == 6'd9);

wire dec_is_beql_bnel_blezl_bgtzl_rf =
    (dec_opcode_rf == 7'd20) ||
    (dec_opcode_rf == 7'd21) ||
    (dec_opcode_rf == 7'd22) ||
    (dec_opcode_rf == 7'd23);

wire dec_is_bltz_bgez_rf    = (dec_opcode_rf == 7'd1) &&
                              ((dec_rt_rf == 5'd0)  || (dec_rt_rf == 5'd1)  ||
                               (dec_rt_rf == 5'd2)  || (dec_rt_rf == 5'd3)  ||
                               (dec_rt_rf == 5'd16) || (dec_rt_rf == 5'd17) ||
                               (dec_rt_rf == 5'd18) || (dec_rt_rf == 5'd19));

wire dec_fpu_bc1x_comb = (dec_opcode_rf == 7'd17) && (dec_rs_rf == 5'd8);

wire dec_is_cop0_bc_rf = (dec_opcode_rf == 7'd16) && (dec_rs_rf == 5'd8);

assign dec_is_branch_rf = dec_is_beq_bne_rf   ||
                          dec_is_blez_bgtz_rf  ||
                          dec_is_j_jal_rf      ||
                          dec_is_jr_rf         ||
                          dec_is_jalr_rf       ||
                          dec_is_bltz_bgez_rf  ||
                          dec_is_beql_bnel_blezl_bgtzl_rf ||
                          dec_is_cop0_bc_rf ||
                          dec_fpu_bc1x_comb;

assign dec_is_branch_likely_rf =
    dec_is_beql_bnel_blezl_bgtzl_rf ||
    ((dec_opcode_rf == 7'd1) && ((dec_rt_rf == 5'd2)  ||
                                 (dec_rt_rf == 5'd3)  ||
                                 (dec_rt_rf == 5'd18) ||
                                 (dec_rt_rf == 5'd19))) ||
    dec_is_cop0_bc_rf && dec_rt_rf[1] ||
    (dec_fpu_bc1x_comb && dec_rt_rf[1]);

wire dec_is_known_regimm_rf;
assign dec_is_known_regimm_rf = (dec_opcode_rf == 7'd1) && (
    dec_is_bltz_bgez_rf  ||
    dec_is_trap_imm_rf);

wire dec_is_lb_rf   = (dec_opcode_rf == 7'd32);
wire dec_is_lh_rf   = (dec_opcode_rf == 7'd33);
wire dec_is_lw_rf   = (dec_opcode_rf == 7'd35);
wire dec_is_lbu_rf  = (dec_opcode_rf == 7'd36);
wire dec_is_lhu_rf  = (dec_opcode_rf == 7'd37);
wire dec_is_lwu_rf  = (dec_opcode_rf == 7'd39);
wire dec_is_ld_rf   = (dec_opcode_rf == 7'd55);

assign dec_is_lwl_rf  = (dec_opcode_rf == 7'd34);
assign dec_is_lwr_rf  = (dec_opcode_rf == 7'd38);

assign dec_is_ldl_rf  = (dec_opcode_rf == 7'd26);
assign dec_is_ldr_rf  = (dec_opcode_rf == 7'd27);

assign dec_is_ldl_ldr_rf = dec_is_ldl_rf || dec_is_ldr_rf;

wire dec_is_lld_rf;
assign dec_is_ll_rf  = (dec_opcode_rf == 7'd48) || (dec_opcode_rf == 7'd52);
assign dec_is_lld_rf = (dec_opcode_rf == 7'd52);

wire dec_is_lwc1_rf     = (dec_opcode_rf == 7'd49);
wire dec_is_ldc1_rf     = (dec_opcode_rf == 7'd53);
wire dec_is_swc1_rf     = (dec_opcode_rf == 7'd57);
wire dec_is_sdc1_rf     = (dec_opcode_rf == 7'd61);
wire fpu_ldst_en        = (dec_is_lwc1_rf || dec_is_ldc1_rf ||
                           dec_is_swc1_rf || dec_is_sdc1_rf);
assign dec_is_fpu_ld_rf     = fpu_ldst_en && (dec_is_lwc1_rf || dec_is_ldc1_rf);
wire dec_is_fpu_st_rf     = fpu_ldst_en && (dec_is_swc1_rf || dec_is_sdc1_rf);
assign dec_fpu_family_rf    = (dec_opcode_rf == 7'd17) || fpu_ldst_en;

assign dec_is_load_rf = dec_is_lb_rf  || dec_is_lh_rf  || dec_is_lw_rf  ||
                        dec_is_lbu_rf || dec_is_lhu_rf || dec_is_lwu_rf ||
                        dec_is_ld_rf  || dec_is_ll_rf  ||
                        dec_is_lwl_rf || dec_is_lwr_rf ||
                        dec_is_ldl_ldr_rf ||
                        dec_is_fpu_ld_rf;

wire dec_is_sb_rf   = (dec_opcode_rf == 7'd40);
wire dec_is_sh_rf   = (dec_opcode_rf == 7'd41);
wire dec_is_sw_rf   = (dec_opcode_rf == 7'd43);
wire dec_is_sd_rf   = (dec_opcode_rf == 7'd63);

assign dec_is_swl_rf  = (dec_opcode_rf == 7'd42);
assign dec_is_swr_rf  = (dec_opcode_rf == 7'd46);

assign dec_is_sdl_rf  = (dec_opcode_rf == 7'd44);
assign dec_is_sdr_rf  = (dec_opcode_rf == 7'd45);

assign dec_is_sdl_sdr_rf = dec_is_sdl_rf || dec_is_sdr_rf;

wire dec_is_scd_rf;
assign dec_is_sc_rf  = (dec_opcode_rf == 7'd56) || (dec_opcode_rf == 7'd60);
assign dec_is_scd_rf = (dec_opcode_rf == 7'd60);

assign dec_is_store_rf = dec_is_sb_rf  || dec_is_sh_rf  || dec_is_sw_rf  || dec_is_sd_rf  ||
                         dec_is_swl_rf || dec_is_swr_rf ||
                         dec_is_sdl_sdr_rf || dec_is_sc_rf ||
                         dec_is_fpu_st_rf;

assign dec_mem_size_rf =
    dec_is_load_rf ? (
        (dec_is_ld_rf || dec_is_ldl_ldr_rf || dec_is_lld_rf) ? 2'd3 :
        dec_is_ldc1_rf ? 2'd3 :
        (dec_is_lw_rf || dec_is_lwu_rf || dec_is_lwl_rf || dec_is_lwr_rf || dec_is_ll_rf) ? 2'd2 :
        dec_is_lwc1_rf ? 2'd2 :
        (dec_is_lh_rf || dec_is_lhu_rf)      ? 2'd1 :
        2'd0
    ) : (
        dec_is_store_rf ? (
            (dec_is_sd_rf || dec_is_scd_rf) ? 2'd3 :
            dec_is_sdc1_rf ? 2'd3 :
            (dec_is_sw_rf || dec_is_sc_rf) ? 2'd2 :
            dec_is_swc1_rf ? 2'd2 :
            dec_is_sh_rf   ? 2'd1 :
            2'd0
        ) : 2'd0
    );

assign dec_mem_signed_rf = dec_is_load_rf && (
    dec_is_ld_rf   ||
    dec_is_lw_rf   ||
    dec_is_lh_rf   ||
    dec_is_lb_rf   ||
    dec_is_lwl_rf  ||
    dec_is_lwr_rf  ||
    dec_is_ll_rf
);

wire dec_is_alu_rr_32_rf = (dec_opcode_rf == 7'd0) &&
    ( (dec_funct_rf == 6'd32) ||
      (dec_funct_rf == 6'd33) ||
      (dec_funct_rf == 6'd34) ||
      (dec_funct_rf == 6'd35) ||
      (dec_funct_rf == 6'd36) ||
      (dec_funct_rf == 6'd37) ||
      (dec_funct_rf == 6'd38) ||
      (dec_funct_rf == 6'd39) ||
      (dec_funct_rf == 6'd42) ||
      (dec_funct_rf == 6'd43) );

wire dec_is_alu_rr_64_rf = (dec_opcode_rf == 7'd0) &&
    ( (dec_funct_rf == 6'd44) ||
      (dec_funct_rf == 6'd45) ||
      (dec_funct_rf == 6'd46) ||
      (dec_funct_rf == 6'd47) );

wire dec_is_alu_ri_rf = (dec_opcode_rf >= 7'd8  && dec_opcode_rf <= 7'd14) ||
                        (dec_opcode_rf == 7'd24 || dec_opcode_rf == 7'd25);

wire dec_is_lui_rf = (dec_opcode_rf == 7'd15);

wire dec_is_shift_32_rf = (dec_opcode_rf == 7'd0) &&
    ( ((dec_funct_rf == 6'd0) && (dec_rs_rf == 5'd0)) ||
      ((dec_funct_rf == 6'd2) && (dec_rs_rf == 5'd0))  ||
      ((dec_funct_rf == 6'd3) && (dec_rs_rf == 5'd0))  ||
      (dec_funct_rf == 6'd4)  ||
      (dec_funct_rf == 6'd6)  ||
      (dec_funct_rf == 6'd7) );

wire dec_is_shift_64_rf = (dec_opcode_rf == 7'd0) &&
    ( (dec_funct_rf == 6'd20) ||
      (dec_funct_rf == 6'd22) ||
      (dec_funct_rf == 6'd23) ||
      ((dec_funct_rf == 6'd56) && (dec_rs_rf == 5'd0)) ||
      ((dec_funct_rf == 6'd58) && (dec_rs_rf == 5'd0)) ||
      ((dec_funct_rf == 6'd59) && (dec_rs_rf == 5'd0)) ||
      ((dec_funct_rf == 6'd60) && (dec_rs_rf == 5'd0)) ||
      ((dec_funct_rf == 6'd62) && (dec_rs_rf == 5'd0)) ||
      ((dec_funct_rf == 6'd63) && (dec_rs_rf == 5'd0)) );

assign dec_is_alu_rf = dec_is_alu_rr_32_rf || dec_is_alu_rr_64_rf ||
                       dec_is_shift_32_rf  || dec_is_shift_64_rf  ||
                       dec_is_alu_ri_rf    || dec_is_lui_rf;

wire dec_is_mult_div_rf = (dec_opcode_rf == 7'd0) &&
    ( (dec_funct_rf == 6'd24) ||
      (dec_funct_rf == 6'd25) ||
      (dec_funct_rf == 6'd26) ||
      (dec_funct_rf == 6'd27) ||
      (dec_funct_rf == 6'd28) ||
      (dec_funct_rf == 6'd29) ||
      (dec_funct_rf == 6'd30) ||
      (dec_funct_rf == 6'd31) );

wire dec_is_mfxx_rf = (dec_opcode_rf == 7'd0) &&
    ( (dec_funct_rf == 6'd16) ||
      (dec_funct_rf == 6'd18) );

wire dec_is_mtxx_rf = (dec_opcode_rf == 7'd0) &&
    ( (dec_funct_rf == 6'd17) ||
      (dec_funct_rf == 6'd19) );

assign dec_is_mdu_rf = dec_is_mult_div_rf || dec_is_mfxx_rf || dec_is_mtxx_rf;

wire dec_is_cop0_rf = (dec_opcode_rf == 7'd16);

wire dec_is_mfc0_rf = (dec_opcode_rf == 7'd16) && (dec_rs_rf == 5'd0);
wire dec_is_mtc0_rf = (dec_opcode_rf == 7'd16) && (dec_rs_rf == 5'd4);

wire dec_is_dmfc0_rf = (dec_opcode_rf == 7'd16) && (dec_rs_rf == 5'd1);
wire dec_is_dmtc0_rf = (dec_opcode_rf == 7'd16) && (dec_rs_rf == 5'd5);

wire dec_is_co_op_rf = (dec_opcode_rf == 7'd16) && (dec_rs_rf == 5'd16);
wire dec_is_tlbp_w   = dec_is_co_op_rf && (dec_funct_rf == 6'd8);
wire dec_is_tlbr_w   = dec_is_co_op_rf && (dec_funct_rf == 6'd1);
wire dec_is_tlbwi_w  = dec_is_co_op_rf && (dec_funct_rf == 6'd2);
wire dec_is_tlbwr_w  = dec_is_co_op_rf && (dec_funct_rf == 6'd6);
wire dec_is_eret_w   = dec_is_co_op_rf && (dec_funct_rf == 6'd24);

wire dec_is_known_cop0_rf = dec_is_cop0_rf &&
    (dec_is_mfc0_rf || dec_is_dmfc0_rf || dec_is_mtc0_rf ||
     dec_is_dmtc0_rf || dec_is_co_op_rf ||
     (dec_is_cop0_bc_rf && (dec_rt_rf[4:2] == 3'b000))) &&

    !(dec_is_co_op_rf && (dec_funct_rf == 6'd16));

assign dec_is_cache_rf   = (dec_opcode_rf == 7'd47);
assign dec_cache_op_rf   = dec_rt_rf[4:2];
assign dec_cache_is_d_rf  = dec_rt_rf[0];
assign dec_cache_is_sec_rf = dec_rt_rf[1];

assign dec_is_cp0_rf = dec_is_cop0_rf;
assign dec_is_cp0_rd_rf = dec_is_mfc0_rf || dec_is_dmfc0_rf;
assign dec_is_cp0_wr_rf = dec_is_mtc0_rf || dec_is_dmtc0_rf;
assign dec_is_eret_rf = dec_is_eret_w;
assign dec_is_tlbr_rf = dec_is_tlbr_w;
assign dec_is_tlbp_rf = dec_is_tlbp_w;
assign dec_is_tlbwr_rf = dec_is_tlbwr_w;
assign dec_is_tlbwi_rf = dec_is_tlbwi_w;

wire dec_syscall_exc_comb = (dec_opcode_rf == 7'd0) && (dec_funct_rf == 6'd12);
wire dec_break_exc_comb   = (dec_opcode_rf == 7'd0) && (dec_funct_rf == 6'd13);

assign dec_is_sync_rf = (dec_opcode_rf == 7'd0) && (dec_funct_rf == 6'd15);
wire dec_is_known_opcode0_rf =
    dec_is_alu_rr_32_rf   ||
    dec_is_alu_rr_64_rf   ||
    dec_is_shift_32_rf    ||
    dec_is_shift_64_rf    ||
    dec_is_mult_div_rf    ||
    dec_is_mfxx_rf        ||
    dec_is_mtxx_rf        ||
    dec_is_jr_rf          ||
    dec_is_jalr_rf        ||
    dec_syscall_exc_comb  ||
    dec_break_exc_comb    ||
    dec_is_trap_reg_rf    ||
    dec_is_sync_rf;

wire dec_is_known_major_rf;
assign dec_is_known_major_rf =
    (dec_opcode_rf == 7'd0)  ||
    (dec_opcode_rf == 7'd1)  ||
    dec_is_j_jal_rf           ||
    dec_is_beq_bne_rf         ||
    dec_is_blez_bgtz_rf       ||
    dec_is_alu_ri_rf          ||
    dec_is_lui_rf             ||
    dec_is_known_cop0_rf      ||
    (dec_opcode_rf == 7'd17)  ||
    (dec_opcode_rf == 7'd18)  ||

    (dec_opcode_rf == 7'd50) || (dec_opcode_rf == 7'd54) ||
    (dec_opcode_rf == 7'd58) || (dec_opcode_rf == 7'd62) ||
    dec_is_beql_bnel_blezl_bgtzl_rf ||
    dec_is_load_rf            ||
    dec_is_store_rf           ||
    (dec_opcode_rf == 7'd47);

wire dec_reserved_exc_comb =
    ((dec_opcode_rf == 7'd0) && !dec_is_known_opcode0_rf) ||
    ((dec_opcode_rf == 7'd1) && !dec_is_known_regimm_rf) ||
    (!dec_is_known_major_rf) ||

    ((dec_opcode_rf == 7'd17) && (dec_rs_rf == 5'd8) &&
     (dec_rt_rf[4:2] != 3'b000)) ||

    ((dec_opcode_rf == 7'd18) &&
     ((dec_rs_rf == 5'd3) || (dec_rs_rf == 5'd7) ||
      ((dec_rs_rf >= 5'd9) && (dec_rs_rf <= 5'd15)) ||
      ((dec_rs_rf == 5'd8) && (dec_rt_rf[4:2] != 3'b000)))) ||

    (dec_is_cop0_bc_rf && (dec_rt_rf[4:2] != 3'b000));

wire dec_ovtrap_capable_comb =
    (dec_opcode_rf == 7'd0 && (dec_funct_rf == 6'd32 ||
                               dec_funct_rf == 6'd34 ||
                               dec_funct_rf == 6'd44 ||
                               dec_funct_rf == 6'd46)) ||
    (dec_opcode_rf == 7'd8)  ||
    (dec_opcode_rf == 7'd24) ||
    dec_is_trap_imm_rf       || dec_is_trap_reg_rf;

wire dec_is_cop1_rf = (dec_opcode_rf == 7'd17) || (dec_opcode_rf == 7'd49) ||
                      (dec_opcode_rf == 7'd53) || (dec_opcode_rf == 7'd57) ||
                      (dec_opcode_rf == 7'd61);

wire dec_is_cop2_rf = (dec_opcode_rf == 7'd18) || (dec_opcode_rf == 7'd50) ||
                      (dec_opcode_rf == 7'd54) || (dec_opcode_rf == 7'd58) ||
                      (dec_opcode_rf == 7'd62);
wire dec_cop_unusable_exc_comb = dec_is_cop1_rf || dec_is_cop2_rf;

wire dec_is_64bit_comb =
    dec_is_alu_rr_64_rf   ||
    dec_is_shift_64_rf    ||
    ((dec_opcode_rf == 7'd24) || (dec_opcode_rf == 7'd25)) ||
    ((dec_opcode_rf == 7'd0) && (dec_funct_rf >= 6'd28) && (dec_funct_rf <= 6'd31)) ||
    dec_is_lwu_rf ||
    dec_is_ld_rf  || dec_is_sd_rf  ||
    dec_is_ldl_rf || dec_is_ldr_rf || dec_is_sdl_rf || dec_is_sdr_rf ||
    dec_is_lld_rf || dec_is_scd_rf ||
    dec_is_dmfc0_rf || dec_is_dmtc0_rf;

reg dec_syscall_exc_rf_reg;
reg dec_break_exc_rf_reg;
reg dec_reserved_exc_rf_reg;
reg dec_trap_exc_rf_reg;
reg dec_cop_unusable_exc_rf_reg;
reg dec_is_64bit_rf_reg;
reg dec_cop0_exc_rf_reg;
reg dec_is_cache_exc_rf_reg;

reg [1:0] dec_cop_num_rf_reg;

reg dec_cop_rf_stage_rf_reg;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        dec_syscall_exc_rf_reg        <= 1'b0;
        dec_break_exc_rf_reg          <= 1'b0;
        dec_reserved_exc_rf_reg       <= 1'b0;
        dec_trap_exc_rf_reg           <= 1'b0;
        dec_cop_unusable_exc_rf_reg   <= 1'b0;
        dec_cop_num_rf_reg            <= 2'd0;
        dec_cop_rf_stage_rf_reg       <= 1'b0;
        dec_is_64bit_rf_reg           <= 1'b0;
        dec_cop0_exc_rf_reg           <= 1'b0;
        dec_is_cache_exc_rf_reg       <= 1'b0;
    end else if (pipe_flush_ex) begin

        dec_syscall_exc_rf_reg        <= 1'b0;
        dec_break_exc_rf_reg          <= 1'b0;
        dec_reserved_exc_rf_reg       <= 1'b0;
        dec_trap_exc_rf_reg           <= 1'b0;
        dec_cop_unusable_exc_rf_reg   <= 1'b0;
        dec_cop_num_rf_reg            <= 2'd0;
        dec_cop_rf_stage_rf_reg       <= 1'b0;
        dec_is_64bit_rf_reg           <= 1'b0;
        dec_cop0_exc_rf_reg           <= 1'b0;
        dec_is_cache_exc_rf_reg       <= 1'b0;
    end else if (pipe_stall_rf) begin

        if (!dec_is_cop0_rf)  dec_cop0_exc_rf_reg     <= 1'b0;
        if (!dec_is_cache_rf) dec_is_cache_exc_rf_reg <= 1'b0;

        if (dec_is_cop1_rf && !dec_reserved_exc_comb) begin
            dec_cop_unusable_exc_rf_reg <= 1'b1;
            dec_cop_num_rf_reg          <= 2'd1;
            dec_cop_rf_stage_rf_reg     <= 1'b1;
        end else if (dec_is_cop2_rf && !dec_reserved_exc_comb) begin
            dec_cop_unusable_exc_rf_reg <= 1'b1;
            dec_cop_num_rf_reg          <= 2'd2;
            dec_cop_rf_stage_rf_reg     <= 1'b1;
        end
    end else begin

        dec_syscall_exc_rf_reg        <= dec_syscall_exc_comb;
        dec_break_exc_rf_reg          <= dec_break_exc_comb;
        dec_reserved_exc_rf_reg       <= dec_reserved_exc_comb;
        dec_trap_exc_rf_reg           <= dec_trap_exc_comb;
        dec_cop_unusable_exc_rf_reg   <= dec_cop_unusable_exc_comb;
        dec_cop_num_rf_reg            <= dec_is_cop1_rf ? 2'd1 :
                                         dec_is_cop2_rf ? 2'd2 : 2'd0;

        dec_cop_rf_stage_rf_reg       <= 1'b0;
        dec_is_64bit_rf_reg           <= dec_is_64bit_comb;
        dec_cop0_exc_rf_reg           <= dec_is_cop0_rf;
        dec_is_cache_exc_rf_reg       <= dec_is_cache_rf;
    end
end

assign dec_syscall_exc_rf       = dec_syscall_exc_rf_reg;
assign dec_break_exc_rf         = dec_break_exc_rf_reg;
assign dec_reserved_exc_rf      = dec_reserved_exc_rf_reg;
assign dec_trap_exc_rf          = dec_trap_exc_rf_reg;
assign dec_cop_unusable_exc_rf  = dec_cop_unusable_exc_rf_reg;
assign dec_cop_num_rf           = dec_cop_num_rf_reg;
assign dec_cop_rf_stage_rf      = dec_cop_rf_stage_rf_reg;
assign dec_is_64bit_rf          = dec_is_64bit_rf_reg;
assign dec_cop0_exc_rf          = dec_cop0_exc_rf_reg;
assign dec_is_cache_exc_rf      = dec_is_cache_exc_rf_reg;

assign dec_is_64bit_comb_rf     = dec_is_64bit_comb;
assign dec_is_cop0_comb_rf      = dec_is_cop0_rf;
assign dec_is_cop_comb_rf       = dec_cop_unusable_exc_comb;

assign dec_syscall_exc_comb_out    = dec_syscall_exc_comb;
assign dec_break_exc_comb_out      = dec_break_exc_comb;
assign dec_reserved_exc_comb_out   = dec_reserved_exc_comb;
assign dec_ovtrap_capable_comb_out = dec_ovtrap_capable_comb;

endmodule
