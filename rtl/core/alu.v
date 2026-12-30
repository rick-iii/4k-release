// ============================================================================
// RICK-III 4k Processor Release
// RELEASE   : 0.1 (Pre-release)
// SOURCE    : rtl/core/alu.v
// ============================================================================
`timescale 1ns / 1ps

module alu (
    input  wire                     clk,
    input  wire                     rst_n,

    input  wire [63:0]              ifu_pc_if,
    input  wire [63:0]              pipe_rs1data_rf,
    input  wire [63:0]              pipe_rs2data_rf,
	input  wire [25:0]              pipe_target_rf,
    input  wire [15:0]              pipe_imm_rf,
    input  wire [6:0]               pipe_opcode_rf,
    input  wire [5:0]               pipe_funct_rf,
	input  wire [4:0]               pipe_rs_rf,
	input  wire [4:0]               pipe_rt_rf,
	input  wire [4:0]               pipe_rd_rf,
    input  wire                     pipe_is_alu_rf,
    input  wire                     pipe_is_branch_rf,
    input  wire                     pipe_cp0_rd_rf,
    input  wire                     pipe_cp0_dmfc0_rf,
    input  wire [63:0]              cp0_rdata_rf,

    input  wire [63:0]              fpu_mov_data_rf,
    input  wire                     fpu_c_bit,

    input  wire                     pipe_stall_ex,
    input  wire                     pipe_flush_ex,
    input  wire                     pipe_reexec_ex,
    input  wire                     pipe_reexec_rf,
    input  wire                     pipe_br_likely_nullify,
    input  wire                     pipe_stall_rf,
    input  wire                     pipe_flush_rf,
    input  wire                     pipe_stall_is,
    input  wire                     pipe_flush_is,
    input  wire [63:0]              pipe_pc_if,

    output wire [63:0]              alu_result_ex,
    output wire [63:0]              alu_addr_ex,
    output wire                     alu_branch_taken_ex,
    output wire [63:0]              alu_branch_target_ex,
    output wire [63:0]              alu_branch_pc_ex,
    output wire [63:0]              alu_pc_rf,
    output wire                     alu_addr_misaligned_ex,
    output wire                     alu_overflow_ex,
    output wire                     alu_overflow_d_out,
    output wire                     alu_trap_ex,
    output wire                     alu_trap_d_out,
    output wire [4:0]               alu_rd_ex,
    output wire                     alu_regwrite_ex,

    input  wire [7:0]               pipe_inst_tag_rf,
    output wire [7:0]               alu_inst_tag_ex,

    output wire                     alu_flushreq_ex
);

wire [63:0] alu_ex_result_d;        reg [63:0] alu_ex_result_q;
wire [63:0] alu_ex_addr_d;          reg [63:0] alu_ex_addr_q;
wire        alu_ex_branch_taken_d;  reg        alu_ex_branch_taken_q;
wire [63:0] alu_ex_branch_target_d; reg [63:0] alu_ex_branch_target_q;
reg         alu_ex_branch_exc_d, alu_ex_branch_exc_q;
wire        alu_ex_addr_misaligned_d; reg      alu_ex_addr_misaligned_q;
wire        alu_ex_overflow_d;      reg        alu_ex_overflow_q;
wire        alu_ex_trap_d;          reg        alu_ex_trap_q;
reg         alu_ex_syscall_d, alu_ex_syscall_q;
reg         alu_ex_break_d, alu_ex_break_q;
reg         alu_ex_reserved_d, alu_ex_reserved_q;
reg         alu_ex_cop_unusable_d, alu_ex_cop_unusable_q;
wire [4:0]  alu_ex_rd_d;            reg [4:0]  alu_ex_rd_q;
wire        alu_ex_regwrite_d;      reg        alu_ex_regwrite_q;
reg [7:0]  alu_inst_tag_ex_q;

reg [63:0] alu_pc_rf_latch;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n)
        alu_pc_rf_latch <= 64'd0;
    else if (!pipe_flush_rf && !pipe_stall_rf)

        alu_pc_rf_latch <= ifu_pc_if;
end

reg [63:0] alu_pc_rf_q;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n)
        alu_pc_rf_q <= 64'd0;
    else if (!pipe_flush_ex && !pipe_stall_ex && !pipe_reexec_rf) begin

        alu_pc_rf_q <= alu_pc_rf_latch;
    end
end

wire [63:0] alu_op_a = pipe_rs1data_rf;
wire [63:0] alu_op_b_imm = {{48{pipe_imm_rf[15]}}, pipe_imm_rf};
wire [63:0] alu_op_b =
    (pipe_opcode_rf == 7'd8)  ? alu_op_b_imm :
    (pipe_opcode_rf == 7'd9)  ? {{48{pipe_imm_rf[15]}}, pipe_imm_rf} :
    (pipe_opcode_rf == 7'd10) ? alu_op_b_imm :
    (pipe_opcode_rf == 7'd11) ? {{48{pipe_imm_rf[15]}}, pipe_imm_rf} :
    (pipe_opcode_rf == 7'd12) ? {{48{1'b0}}, pipe_imm_rf} :
    (pipe_opcode_rf == 7'd13) ? {{48{1'b0}}, pipe_imm_rf} :
    (pipe_opcode_rf == 7'd14) ? {{48{1'b0}}, pipe_imm_rf} :
    (pipe_opcode_rf == 7'd15) ? {{32{pipe_imm_rf[15]}}, pipe_imm_rf, 16'd0} :
    (pipe_opcode_rf == 7'd24) ? alu_op_b_imm :
    (pipe_opcode_rf == 7'd25) ? {{48{pipe_imm_rf[15]}}, pipe_imm_rf} :
    (pipe_opcode_rf >= 7'd32 && pipe_opcode_rf <= 7'd46) ||
    (pipe_opcode_rf == 7'd26) || (pipe_opcode_rf == 7'd27) ||
    (pipe_opcode_rf == 7'd48) || (pipe_opcode_rf == 7'd52) ||
    (pipe_opcode_rf == 7'd55) || (pipe_opcode_rf == 7'd63) ||
    (pipe_opcode_rf == 7'd56) || (pipe_opcode_rf == 7'd60) ||

    (pipe_opcode_rf == 7'd49) || (pipe_opcode_rf == 7'd53) ||
    (pipe_opcode_rf == 7'd57) || (pipe_opcode_rf == 7'd61) ||
    (pipe_opcode_rf == 7'd47) ?
    {{48{pipe_imm_rf[15]}}, pipe_imm_rf} : pipe_rs2data_rf;

wire [63:0] alu_add_result   = alu_op_a + alu_op_b;
wire [63:0] alu_sub_result   = alu_op_a - alu_op_b;
wire [63:0] alu_and_result   = alu_op_a & alu_op_b;
wire [63:0] alu_or_result    = alu_op_a | alu_op_b;
wire [63:0] alu_xor_result   = alu_op_a ^ alu_op_b;
wire [63:0] alu_nor_result   = ~(alu_op_a | alu_op_b);
wire        alu_slt_result   = $signed(alu_op_a) < $signed(alu_op_b);
wire        alu_sltu_result  = alu_op_a < alu_op_b;

wire [31:0] alu_add32 = alu_op_a[31:0] + alu_op_b[31:0];
wire [31:0] alu_sub32 = alu_op_a[31:0] - alu_op_b[31:0];
wire [63:0] alu_add32_se = {{32{alu_add32[31]}}, alu_add32};
wire [63:0] alu_sub32_se = {{32{alu_sub32[31]}}, alu_sub32};

wire [63:0] shift_src   = pipe_rs2data_rf;
wire [31:0] shift_src32 = shift_src[31:0];

wire [4:0] shamt_imm   = pipe_imm_rf[10:6];
wire [4:0] shamt_v32   = pipe_rs1data_rf[4:0];
wire [5:0] shamt_v64   = pipe_rs1data_rf[5:0];
wire [5:0] shamt_imm32 = {1'b1, pipe_imm_rf[10:6]};

wire [31:0] sll32  = shift_src32 << shamt_imm;
wire [31:0] srl32  = shift_src32 >> shamt_imm;
wire [31:0] sra32  = $signed(shift_src32) >>> shamt_imm;
wire [31:0] sllv32 = shift_src32 << shamt_v32;
wire [31:0] srlv32 = shift_src32 >> shamt_v32;
wire [31:0] srav32 = $signed(shift_src32) >>> shamt_v32;

wire [63:0] alu_sll32_se_result  = {{32{sll32[31]}}, sll32};
wire [63:0] alu_srl32_se_result  = {{32{srl32[31]}}, srl32};
wire [63:0] alu_sra32_se_result  = {{32{sra32[31]}}, sra32};
wire [63:0] alu_sllv32_se_result = {{32{sllv32[31]}}, sllv32};
wire [63:0] alu_srlv32_se_result = {{32{srlv32[31]}}, srlv32};
wire [63:0] alu_srav32_se_result = {{32{srav32[31]}}, srav32};

wire [63:0] alu_dsll_result   = shift_src << shamt_imm;
wire [63:0] alu_dsrl_result   = shift_src >> shamt_imm;
wire [63:0] alu_dsra_result   = $signed(shift_src) >>> shamt_imm;
wire [63:0] alu_dsllv_result  = shift_src << shamt_v64;
wire [63:0] alu_dsrlv_result  = shift_src >> shamt_v64;
wire [63:0] alu_dsrav_result  = $signed(shift_src) >>> shamt_v64;
wire [63:0] alu_dsll32_result = shift_src << shamt_imm32;
wire [63:0] alu_dsrl32_result = shift_src >> shamt_imm32;
wire [63:0] alu_dsra32_result = $signed(shift_src) >>> shamt_imm32;

wire fpu_cop1_mov_rf = (pipe_opcode_rf == 7'd17) &&
                       ((pipe_rs_rf == 5'd0) || (pipe_rs_rf == 5'd1) ||
                        (pipe_rs_rf == 5'd2));

wire [63:0] alu_link_addr = alu_pc_rf_latch + 64'd8;

wire [63:0] alu_alu_result =

    pipe_cp0_rd_rf ? (pipe_cp0_dmfc0_rf ? cp0_rdata_rf
                                        : {{32{cp0_rdata_rf[31]}}, cp0_rdata_rf[31:0]}) :

    (fpu_cop1_mov_rf) ? fpu_mov_data_rf :
    (pipe_opcode_rf == 7'd3) ? alu_link_addr :
    (pipe_opcode_rf == 7'd0 && pipe_funct_rf == 6'd9) ? alu_link_addr :

    (pipe_opcode_rf == 7'd1 && (pipe_rt_rf == 5'd16 || pipe_rt_rf == 5'd17 ||
                                pipe_rt_rf == 5'd18 || pipe_rt_rf == 5'd19)) ? alu_link_addr :
    (pipe_opcode_rf >= 7'd32 && pipe_opcode_rf <= 7'd46) ||
    (pipe_opcode_rf == 7'd26) || (pipe_opcode_rf == 7'd27) ||
    (pipe_opcode_rf == 7'd48) || (pipe_opcode_rf == 7'd52) ||
    (pipe_opcode_rf == 7'd55) || (pipe_opcode_rf == 7'd63) ||
    (pipe_opcode_rf == 7'd56) || (pipe_opcode_rf == 7'd60) ||

    (pipe_opcode_rf == 7'd49) || (pipe_opcode_rf == 7'd53) ||
    (pipe_opcode_rf == 7'd57) || (pipe_opcode_rf == 7'd61) ||
    (pipe_opcode_rf == 7'd47) ?
     alu_add_result :
    (pipe_opcode_rf == 7'd8) ? alu_add32_se :
    (pipe_opcode_rf == 7'd9) ? alu_add32_se :
    (pipe_opcode_rf == 7'd24)? alu_add_result :
    (pipe_opcode_rf == 7'd25)? alu_add_result :
    (pipe_opcode_rf == 7'd10)? {63'd0, alu_slt_result} :
    (pipe_opcode_rf == 7'd11)? {63'd0, alu_sltu_result} :
    (pipe_opcode_rf == 7'd12)? alu_and_result :
    (pipe_opcode_rf == 7'd13)? alu_or_result :
    (pipe_opcode_rf == 7'd14)? alu_xor_result :
    (pipe_opcode_rf == 7'd15)? {{32{pipe_imm_rf[15]}}, pipe_imm_rf, 16'd0} :
    (pipe_funct_rf == 6'd32) ? alu_add32_se :
    (pipe_funct_rf == 6'd33) ? alu_add32_se :
    (pipe_funct_rf == 6'd34) ? alu_sub32_se :
    (pipe_funct_rf == 6'd35) ? alu_sub32_se :
    (pipe_funct_rf == 6'd36) ? alu_and_result :
    (pipe_funct_rf == 6'd37) ? alu_or_result :
    (pipe_funct_rf == 6'd38) ? alu_xor_result :
    (pipe_funct_rf == 6'd39) ? alu_nor_result :
    (pipe_funct_rf == 6'd42) ? {63'd0, alu_slt_result} :
    (pipe_funct_rf == 6'd43) ? {63'd0, alu_sltu_result} :

    (pipe_funct_rf == 6'd44) ? alu_add_result :
    (pipe_funct_rf == 6'd45) ? alu_add_result :
    (pipe_funct_rf == 6'd46) ? alu_sub_result :
    (pipe_funct_rf == 6'd47) ? alu_sub_result :

    (pipe_funct_rf == 6'd0)  ? alu_sll32_se_result   :
    (pipe_funct_rf == 6'd2)  ? alu_srl32_se_result   :
    (pipe_funct_rf == 6'd3)  ? alu_sra32_se_result   :
    (pipe_funct_rf == 6'd4)  ? alu_sllv32_se_result  :
    (pipe_funct_rf == 6'd6)  ? alu_srlv32_se_result  :
    (pipe_funct_rf == 6'd7)  ? alu_srav32_se_result  :

    (pipe_funct_rf == 6'd56) ? alu_dsll_result   :
    (pipe_funct_rf == 6'd58) ? alu_dsrl_result   :
    (pipe_funct_rf == 6'd59) ? alu_dsra_result   :
    (pipe_funct_rf == 6'd20) ? alu_dsllv_result  :
    (pipe_funct_rf == 6'd22) ? alu_dsrlv_result  :
    (pipe_funct_rf == 6'd23) ? alu_dsrav_result  :
    (pipe_funct_rf == 6'd60) ? alu_dsll32_result :
    (pipe_funct_rf == 6'd62) ? alu_dsrl32_result :
    (pipe_funct_rf == 6'd63) ? alu_dsra32_result :
    64'd0;

wire alu_add_overflow =
    ((pipe_opcode_rf == 7'd0 && pipe_funct_rf == 6'd32) || pipe_opcode_rf == 7'd8) && (
    ((~alu_op_a[31] && ~alu_op_b[31]) && alu_add32[31]) ||
    (( alu_op_a[31] &&  alu_op_b[31]) && ~alu_add32[31]));

wire alu_sub_overflow =
    (pipe_opcode_rf == 7'd0 && pipe_funct_rf == 6'd34) && (
    ((~alu_op_a[31] &&  alu_op_b[31]) && alu_sub32[31]) ||
    (( alu_op_a[31] && ~alu_op_b[31]) && ~alu_sub32[31]));

wire alu_dadd_overflow =
     ((pipe_opcode_rf == 7'd0 && pipe_funct_rf == 6'd44) || (pipe_opcode_rf == 7'd24)) && (
     (($signed(alu_op_a) >= 0) && ($signed(alu_op_b) >= 0) && ($signed(alu_add_result) < 0)) ||
     (($signed(alu_op_a) < 0)  && ($signed(alu_op_b) < 0)  && ($signed(alu_add_result) >= 0)));

wire alu_dsub_overflow =
     (pipe_opcode_rf == 7'd0 && pipe_funct_rf == 6'd46) && (
     (($signed(alu_op_a) >= 0) && ($signed(alu_op_b) < 0)  && ($signed(alu_sub_result) < 0)) ||
     (($signed(alu_op_a) < 0)  && ($signed(alu_op_b) >= 0) && ($signed(alu_sub_result) >= 0)));

wire is_trap_imm = (pipe_opcode_rf == 7'd1) && (pipe_rt_rf >= 5'd8) && (pipe_rt_rf <= 5'd15);
wire is_trap_reg = (pipe_opcode_rf == 7'd0) &&
    (pipe_funct_rf == 6'd48 || pipe_funct_rf == 6'd49 ||
     pipe_funct_rf == 6'd50 || pipe_funct_rf == 6'd51 ||
     pipe_funct_rf == 6'd52 || pipe_funct_rf == 6'd54);

wire alu_trap_tgei  = is_trap_imm && (pipe_rt_rf == 5'd8) &&
                      ($signed(alu_op_a) >= $signed(alu_op_b_imm));
wire alu_trap_tgeiu = is_trap_imm && (pipe_rt_rf == 5'd9) &&
                      (alu_op_a >= alu_op_b_imm);
wire alu_trap_tlti  = is_trap_imm && (pipe_rt_rf == 5'd10) &&
                      ($signed(alu_op_a) < $signed(alu_op_b_imm));
wire alu_trap_tltiu = is_trap_imm && (pipe_rt_rf == 5'd11) &&
                      (alu_op_a < alu_op_b_imm);
wire alu_trap_teqi  = is_trap_imm && (pipe_rt_rf == 5'd12) &&
                      (alu_op_a == alu_op_b_imm);
wire alu_trap_tnei  = is_trap_imm && (pipe_rt_rf == 5'd14) &&
                     (alu_op_a != alu_op_b_imm);

wire alu_trap_tge   = is_trap_reg && (pipe_funct_rf == 6'd48) &&
                      ($signed(alu_op_a) >= $signed(pipe_rs2data_rf));
wire alu_trap_tgeu  = is_trap_reg && (pipe_funct_rf == 6'd49) &&
                      (alu_op_a >= pipe_rs2data_rf);
wire alu_trap_tlt   = is_trap_reg && (pipe_funct_rf == 6'd50) &&
                      ($signed(alu_op_a) < $signed(pipe_rs2data_rf));
wire alu_trap_tltu  = is_trap_reg && (pipe_funct_rf == 6'd51) &&
                      (alu_op_a < pipe_rs2data_rf);
wire alu_trap_teq   = is_trap_reg && (pipe_funct_rf == 6'd52) &&
                      (alu_op_a == pipe_rs2data_rf);
wire alu_trap_tne   = is_trap_reg && (pipe_funct_rf == 6'd54) &&
                      (alu_op_a != pipe_rs2data_rf);

wire alu_trap_cond =
    alu_trap_tgei  || alu_trap_tgeiu || alu_trap_tlti  ||
    alu_trap_tltiu || alu_trap_teqi  || alu_trap_tnei  ||
    alu_trap_tge   || alu_trap_tgeu  || alu_trap_tlt   ||
    alu_trap_tltu  || alu_trap_teq   || alu_trap_tne;

wire is_conditional_branch, is_jump;

wire fpu_bc1x_rf = (pipe_opcode_rf == 7'd17) && (pipe_rs_rf == 5'd8);

wire cop0_bc0x_rf = (pipe_opcode_rf == 7'd16) && (pipe_rs_rf == 5'd8);

wire [63:0] branch_target_conditional =
    (alu_pc_rf_latch + 64'd4) + {{46{pipe_imm_rf[15]}}, pipe_imm_rf, 2'd0};

wire [63:0] branch_j_top = (alu_pc_rf_latch + 64'd4);
wire [63:0] branch_target_j = {branch_j_top[63:28], pipe_target_rf, 2'd0};

wire [63:0] alu_branch_target =
    is_conditional_branch ? branch_target_conditional :
    (pipe_opcode_rf == 7'd2 || pipe_opcode_rf == 7'd3) ? branch_target_j :
    (pipe_opcode_rf == 7'd0 && (pipe_funct_rf == 6'd8 || pipe_funct_rf == 6'd9)) ? pipe_rs1data_rf :
    64'd0;

wire alu_branch_taken =

    (fpu_bc1x_rf && pipe_rt_rf[0] &&  fpu_c_bit) ||
    (fpu_bc1x_rf && !pipe_rt_rf[0] && !fpu_c_bit) ||

    (cop0_bc0x_rf && !pipe_rt_rf[0]) ||

    (pipe_opcode_rf == 7'd4 && pipe_rs1data_rf == pipe_rs2data_rf) ||
    (pipe_opcode_rf == 7'd5 && pipe_rs1data_rf != pipe_rs2data_rf) ||
    (pipe_opcode_rf == 7'd6 && $signed(pipe_rs1data_rf) <= 0) ||
    (pipe_opcode_rf == 7'd7 && $signed(pipe_rs1data_rf) > 0)  ||

    (pipe_opcode_rf == 7'd20 && pipe_rs1data_rf == pipe_rs2data_rf) ||
    (pipe_opcode_rf == 7'd21 && pipe_rs1data_rf != pipe_rs2data_rf) ||
    (pipe_opcode_rf == 7'd22 && $signed(pipe_rs1data_rf) <= 0) ||
    (pipe_opcode_rf == 7'd23 && $signed(pipe_rs1data_rf) > 0)  ||

    (pipe_opcode_rf == 7'd1 && pipe_rt_rf == 5'd0  && $signed(pipe_rs1data_rf) < 0)  ||
    (pipe_opcode_rf == 7'd1 && pipe_rt_rf == 5'd1  && $signed(pipe_rs1data_rf) >= 0) ||
    (pipe_opcode_rf == 7'd1 && pipe_rt_rf == 5'd2  && $signed(pipe_rs1data_rf) < 0)  ||
    (pipe_opcode_rf == 7'd1 && pipe_rt_rf == 5'd3  && $signed(pipe_rs1data_rf) >= 0) ||
    (pipe_opcode_rf == 7'd1 && pipe_rt_rf == 5'd16 && $signed(pipe_rs1data_rf) < 0)  ||
    (pipe_opcode_rf == 7'd1 && pipe_rt_rf == 5'd17 && $signed(pipe_rs1data_rf) >= 0) ||
    (pipe_opcode_rf == 7'd1 && pipe_rt_rf == 5'd18 && $signed(pipe_rs1data_rf) < 0)  ||
    (pipe_opcode_rf == 7'd1 && pipe_rt_rf == 5'd19 && $signed(pipe_rs1data_rf) >= 0) ||

    (pipe_opcode_rf == 7'd2) ||
    (pipe_opcode_rf == 7'd3) ||
    (pipe_opcode_rf == 7'd0 && pipe_funct_rf == 6'd8) ||
    (pipe_opcode_rf == 7'd0 && pipe_funct_rf == 6'd9);

assign is_conditional_branch =
    (pipe_opcode_rf == 7'd4)  ||
    (pipe_opcode_rf == 7'd5)  ||
    (pipe_opcode_rf == 7'd6)  ||
    (pipe_opcode_rf == 7'd7)  ||
    (pipe_opcode_rf == 7'd20) ||
    (pipe_opcode_rf == 7'd21) ||
    (pipe_opcode_rf == 7'd22) ||
    (pipe_opcode_rf == 7'd23) ||
    (pipe_opcode_rf == 7'd1)  ||
    cop0_bc0x_rf ||
    fpu_bc1x_rf;

assign is_jump =
    is_conditional_branch ||
    (pipe_opcode_rf == 7'd2)  ||
    (pipe_opcode_rf == 7'd3)  ||
    (pipe_opcode_rf == 7'd0 && pipe_funct_rf == 6'd8)  ||
    (pipe_opcode_rf == 7'd0 && pipe_funct_rf == 6'd9);

wire branch_target_misaligned =

    (is_jump && alu_branch_target[1:0] != 2'd0) ||

    (is_conditional_branch && alu_branch_taken && alu_branch_target[1:0] != 2'd0);

assign alu_ex_result_d            = alu_alu_result;
assign alu_ex_addr_d              = alu_alu_result;
assign alu_ex_branch_taken_d      = alu_branch_taken;
assign alu_ex_branch_target_d     = alu_branch_target;
assign alu_ex_addr_misaligned_d   = branch_target_misaligned;
assign alu_ex_overflow_d          = alu_add_overflow || alu_sub_overflow || alu_dadd_overflow || alu_dsub_overflow;
assign alu_ex_trap_d              = alu_trap_cond;

assign alu_ex_rd_d =

       (pipe_opcode_rf == 7'd0) ? pipe_rd_rf :

       fpu_cop1_mov_rf ? pipe_rt_rf :

       ((pipe_opcode_rf >= 7'd8  && pipe_opcode_rf <= 7'd15) ||
       (pipe_opcode_rf >= 7'd24 && pipe_opcode_rf <= 7'd25) ||
       pipe_cp0_rd_rf) ? pipe_rt_rf :

       (pipe_opcode_rf == 7'd3) ? 5'd31 :

       ((pipe_opcode_rf == 7'd1) && (pipe_rt_rf == 5'd16 || pipe_rt_rf == 5'd17 ||
                                     pipe_rt_rf == 5'd18 || pipe_rt_rf == 5'd19)) ? 5'd31 :

       5'd0;

assign alu_ex_regwrite_d = pipe_cp0_rd_rf ||

       fpu_cop1_mov_rf ||

       ((pipe_opcode_rf == 7'd0) && (pipe_rd_rf != 5'd0) &&
       (pipe_funct_rf == 6'd0  || pipe_funct_rf == 6'd2  || pipe_funct_rf == 6'd3  ||
        pipe_funct_rf == 6'd4  || pipe_funct_rf == 6'd6  || pipe_funct_rf == 6'd7  ||
        pipe_funct_rf == 6'd20 || pipe_funct_rf == 6'd22 || pipe_funct_rf == 6'd23 ||
        pipe_funct_rf == 6'd32 || pipe_funct_rf == 6'd33 || pipe_funct_rf == 6'd34 ||
        pipe_funct_rf == 6'd35 || pipe_funct_rf == 6'd36 || pipe_funct_rf == 6'd37 ||
        pipe_funct_rf == 6'd38 || pipe_funct_rf == 6'd39 || pipe_funct_rf == 6'd42 ||
         pipe_funct_rf == 6'd43 ||
         pipe_funct_rf == 6'd44 || pipe_funct_rf == 6'd45 ||
         pipe_funct_rf == 6'd46 || pipe_funct_rf == 6'd47 ||
         pipe_funct_rf == 6'd56 || pipe_funct_rf == 6'd58 || pipe_funct_rf == 6'd59 ||
        pipe_funct_rf == 6'd60 || pipe_funct_rf == 6'd62 || pipe_funct_rf == 6'd63))||

       ((pipe_opcode_rf >= 7'd8 && pipe_opcode_rf <= 7'd15) && (pipe_rt_rf != 5'd0)) ||

       ((pipe_opcode_rf == 7'd24 || pipe_opcode_rf == 7'd25) && (pipe_rt_rf != 5'd0)) ||

       (pipe_opcode_rf == 7'd3) ||
       ((pipe_opcode_rf == 7'd0) && (pipe_funct_rf == 6'd9)) ||

       ((pipe_opcode_rf == 7'd1) && (pipe_rt_rf == 5'd16 || pipe_rt_rf == 5'd17 ||
                                     pipe_rt_rf == 5'd18 || pipe_rt_rf == 5'd19));

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        alu_ex_result_q            <= 64'd0;
        alu_ex_addr_q              <= 64'd0;
        alu_ex_branch_taken_q      <= 1'b0;
        alu_ex_branch_target_q     <= 64'd0;
        alu_ex_addr_misaligned_q   <= 1'b0;
        alu_ex_overflow_q          <= 1'b0;
        alu_ex_trap_q              <= 1'b0;

        alu_ex_rd_q               <= 5'd0;
        alu_ex_regwrite_q          <= 1'b0;
        alu_inst_tag_ex_q          <= 8'd0;
    end else if (pipe_flush_ex || pipe_br_likely_nullify) begin

        alu_ex_result_q            <= 64'd0;
        alu_ex_addr_q              <= 64'd0;
        alu_ex_branch_taken_q      <= 1'b0;
        alu_ex_branch_target_q     <= 64'd0;
        alu_ex_addr_misaligned_q   <= 1'b0;
        alu_ex_overflow_q          <= 1'b0;
        alu_ex_trap_q              <= 1'b0;
        alu_ex_rd_q                <= 5'd0;
        alu_ex_regwrite_q          <= 1'b0;
        alu_inst_tag_ex_q          <= 8'd0;
    end else if (!pipe_flush_ex && !pipe_stall_ex && !pipe_reexec_rf) begin

        alu_ex_result_q            <= alu_ex_result_d;

        alu_ex_addr_q              <= pipe_reexec_rf ? alu_ex_addr_q : alu_ex_addr_d;

        alu_ex_addr_misaligned_q   <= pipe_reexec_rf ? alu_ex_addr_misaligned_q : alu_ex_addr_misaligned_d;

        alu_ex_branch_taken_q      <= pipe_reexec_rf ? alu_ex_branch_taken_q : alu_ex_branch_taken_d;
        alu_ex_branch_target_q     <= pipe_reexec_rf ? alu_ex_branch_target_q : alu_ex_branch_target_d;

        alu_ex_overflow_q          <= pipe_reexec_rf ? alu_ex_overflow_q : alu_ex_overflow_d;
        alu_ex_trap_q              <= pipe_reexec_rf ? alu_ex_trap_q : alu_ex_trap_d;
        alu_ex_rd_q               <= alu_ex_rd_d;
        alu_ex_regwrite_q          <= alu_ex_regwrite_d;
        alu_inst_tag_ex_q          <= pipe_inst_tag_rf;
    end
end

assign alu_inst_tag_ex           = alu_inst_tag_ex_q;
assign alu_result_ex            = alu_ex_result_q;
assign alu_addr_ex              = alu_ex_addr_q;
assign alu_branch_taken_ex      = alu_ex_branch_taken_q;
assign alu_branch_target_ex     = alu_ex_branch_target_q;
assign alu_branch_pc_ex         = alu_pc_rf_q;
assign alu_pc_rf                = alu_pc_rf_latch;
assign alu_addr_misaligned_ex   = alu_ex_addr_misaligned_q;
assign alu_overflow_ex          = alu_ex_overflow_q;
assign alu_trap_ex              = alu_ex_trap_q;
assign alu_overflow_d_out       = alu_ex_overflow_d;
assign alu_trap_d_out           = alu_ex_trap_d;
assign alu_rd_ex               = alu_ex_rd_q;
assign alu_regwrite_ex          = alu_ex_regwrite_q;

assign alu_flushreq_ex = alu_addr_misaligned_ex;

endmodule
