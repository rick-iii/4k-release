`timescale 1ns / 1ps

// ===================================================================
// Instruction/event tracer — shared by the arch-test and SoC flows.
//
// CORE is the CPU hierarchy, set by the BUILD (compile-time) define:
//   - arch tests:  +define+CORE=testbench_top.u_soc.u_rickiii_top
//   - SoC (VCS):   +define+CORE=soc_tb.u_soc.u_rickiii_top
//   - SoC (Vl):    +define+CORE=soc_tb_vl.u_soc.u_rickiii_top
// The default below matches the arch-test hierarchy so arch builds
// need no explicit define.
//
// TRACE_DISABLE is an optional compile-time define that skips opening
// mips.trace entirely (fast pass/fail runs — no trace I/O).
// ===================================================================
`ifndef CORE
`define CORE testbench_top.u_soc.u_rickiii_top
`endif

module rickiii_tracer (
    input wire clk,
    input wire rst_n
);

`ifdef TRACE_DISABLE
localparam TRACE_EN = 1'b0;
`else
localparam TRACE_EN = 1'b1;
`endif

integer trace_fd;
string trace_path;
reg [31:0] cycle_count;
reg        init_done;

// Event signals are combinational outputs that change at posedge clk.
// Reading them directly in always @(posedge clk) reads the OLD (pre-edge)
// value, not the new (post-edge) value.  Register them first so the
// logging block sees the correct post-edge values.
wire gpr_wr_raw    = `CORE.u_pipe.pipe_wb_we_tc;
wire [4:0]  gpr_waddr_raw = `CORE.u_pipe.pipe_wb_waddr_tc;
wire [63:0] gpr_wdata_raw = `CORE.u_pipe.pipe_wb_data_tc;
wire cp0_wr_raw     = `CORE.u_cp0.pipe_cp0_wr_tc;
wire [4:0]  cp0_waddr_raw = `CORE.u_cp0.pipe_cp0_waddr_tc;
wire [63:0] cp0_wdata_raw = `CORE.u_cp0.pipe_cp0_wdata_tc;
wire tlb_wr_raw     = `CORE.u_tlb.tlb_write_en_combined; // TLBWI/TLBWR only (R4000)
wire [5:0]  tlb_idx_raw   = `CORE.u_cp0.cp0_index_rf[5:0];   // Index[5:0] = entry#
wire [63:0] entryhi_raw   = `CORE.u_cp0.cp0_entryhi_rf;
wire [63:0] entrylo0_raw  = `CORE.u_cp0.cp0_entrylo0_rf;
wire [63:0] entrylo1_raw  = `CORE.u_cp0.cp0_entrylo1_rf;

reg        gpr_wr;
reg [4:0]  gpr_waddr;
reg [63:0] gpr_wdata;
reg        cp0_wr;
reg [4:0]  cp0_waddr;
reg [63:0] cp0_wdata;
reg        tlb_wr;
reg [5:0]  tlb_idx;
reg [63:0] entryhi;
reg [63:0] entrylo0;
reg [63:0] entrylo1;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        gpr_wr <= 1'b0; gpr_waddr <= 5'd0; gpr_wdata <= 64'd0;
        cp0_wr <= 1'b0; cp0_waddr <= 5'd0; cp0_wdata <= 64'd0;
        tlb_wr <= 1'b0; tlb_idx <= 6'd0;
        entryhi <= 64'd0; entrylo0 <= 64'd0; entrylo1 <= 64'd0;
    end else begin
        gpr_wr    <= gpr_wr_raw;
        gpr_waddr <= gpr_waddr_raw;
        gpr_wdata <= gpr_wdata_raw;
        cp0_wr    <= cp0_wr_raw;
        cp0_waddr <= cp0_waddr_raw;
        cp0_wdata <= cp0_wdata_raw;
        tlb_wr    <= tlb_wr_raw;
        tlb_idx   <= tlb_idx_raw;
        entryhi   <= entryhi_raw;
        entrylo0  <= entrylo0_raw;
        entrylo1  <= entrylo1_raw;
    end
end

wire [4:0] cp0_addr = `CORE.u_cp0.pipe_cp0_addr_rf;

wire global_stall =
    `CORE.u_pipe.pipe_stall_if ||
    `CORE.u_pipe.pipe_stall_is ||
    `CORE.u_pipe.pipe_stall_rf ||
    `CORE.u_pipe.pipe_stall_ex ||
    `CORE.u_pipe.pipe_stall_df ||
    `CORE.u_pipe.pipe_stall_ds ||
    `CORE.u_pipe.pipe_stall_tc;

initial begin
    if (TRACE_EN) begin
        // Output-path control: +TRACE_FILE=<path> overrides the default
        // "mips.trace" (e.g. a tmpfs/ramdisk dir for faster I/O than the
        // project disk, or a shared scratch dir).  runSoC's -traceout /
        // -tracetmp pass this plusarg.
        trace_fd = 0;
        if ($value$plusargs("TRACE_FILE=%s", trace_path))
            trace_fd = $fopen(trace_path, "w");
        else
            trace_fd = $fopen("mips.trace", "w");
        if (trace_fd == 0) begin
            $display("ERROR: Failed to open mips.trace (%0s)", trace_path);
            $finish;
        end
    end else begin
        trace_fd = 0;
    end
end

final begin
    if (trace_fd != 0) $fclose(trace_fd);
end

wire flush_if = `CORE.u_pipe.pipe_flush_if;
wire stall_if = `CORE.u_pipe.pipe_stall_if;
wire flush_is = `CORE.u_pipe.pipe_flush_is;
wire stall_is = `CORE.u_pipe.pipe_stall_is;
wire flush_rf = `CORE.u_pipe.pipe_flush_rf;
wire stall_rf = `CORE.u_pipe.pipe_stall_rf;
wire flush_ex = `CORE.u_pipe.pipe_flush_ex;
wire stall_ex = `CORE.u_pipe.pipe_stall_ex;
wire flush_df = `CORE.u_pipe.pipe_flush_df;
wire stall_df = `CORE.u_pipe.pipe_stall_df;
wire flush_ds = `CORE.u_pipe.pipe_flush_ds;
wire stall_ds = `CORE.u_pipe.pipe_stall_ds;
wire flush_tc = `CORE.u_pipe.pipe_flush_tc;
wire stall_tc = `CORE.u_pipe.pipe_stall_tc;

wire icache_hit_or_bypass_valid =
    `CORE.u_icache.icache_hit_is ||
    `CORE.u_icache.icache_bypass_valid_is;

// TLB PA outputs (combinational with IF/DF stage address)
wire [63:0] tlb_paddr_if = `CORE.u_tlb.tlb_paddr_if;
wire [63:0] tlb_paddr_df = `CORE.u_tlb.tlb_paddr_df;

// ===================================================================
// MIPS R4000 virtual-to-physical address translation.
// For unmapped segments (KSEG0/KSEG1), PA = VA & 0x1FFF_FFFF.
// For mapped segments (KUSEG/KSSEG/KSEG3), PA comes from TLB 
// (we use the pipeline-tracked PA from TLB output).
// ===================================================================
function [31:0] r4000_va_to_pa(input [31:0] va, input [31:0] tlb_pa);
    reg [2:0] seg;
    begin
        seg = va[31:29];
        if (seg == 3'b100 || seg == 3'b101)
            r4000_va_to_pa = va & 32'h1FFF_FFFF;
        else
            r4000_va_to_pa = tlb_pa;
    end
endfunction

// Pipeline registers — PC, PA, instruction
// PC, PA: IS→RF→EX→DF→DS→TC  (6-stage chain from IS entry)
// INSTR:      RF→EX→DF→DS→TC  (5-stage chain from RF entry, same as original)
// The 1-stage difference matches the I-cache latency between IF PC and IS instr.
reg [31:0] pc_is_r, pc_rf_r, pc_ex_r, pc_df_r, pc_ds_r, pc_tc_r;
reg [31:0] pa_is_r, pa_rf_r, pa_ex_r, pa_df_r, pa_ds_r, pa_tc_r;
reg [31:0]           instr_rf_r, instr_ex_r, instr_df_r, instr_ds_r, instr_tc_r;

reg icache_hit_prev, icache_miss_prev, icache_refill_prev;
reg dcache_hit_prev, dcache_miss_prev, dcache_refill_prev;

reg [3:0] init_counter;
reg [31:0] trace_start_cycle;
initial trace_start_cycle = 32'd0;
initial $value$plusargs("TRACE_START_CYCLE=%0d", trace_start_cycle);
// Optional late-start: with +TRACE_START_CYCLE=N the tracer skips the first
// N cycles (debugging post-cap boot regions: the trace line cap ~13M lines
// otherwise hides everything past ~380us of the K0=3 Linux boot).
wire print_enable = TRACE_EN && (init_counter >= 4'd6) &&
                    (cycle_count >= trace_start_cycle);

// Mode tracking (declared before the pipeline-register update block so VCS
// sees the identifiers prior to use): 00=Kernel, 01=Supervisor, 10=User.
wire [1:0] ksu_is = `CORE.cp0_status_rf[4:3];
wire       exl_is = `CORE.cp0_status_rf[1];
wire       erl_is = `CORE.cp0_status_rf[2];
wire [1:0] mode_is = (exl_is || erl_is) ? 2'b00 : ksu_is;  // 00 K, 01 S, 10 U
reg [1:0]  mode_is_r, mode_rf_r, mode_ex_r, mode_df_r, mode_ds_r, mode_tc_r;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        {pc_is_r, pc_rf_r, pc_ex_r, pc_df_r, pc_ds_r, pc_tc_r} <= {6{32'b0}};
        {pa_is_r, pa_rf_r, pa_ex_r, pa_df_r, pa_ds_r, pa_tc_r} <= {6{32'b0}};
        {          instr_rf_r, instr_ex_r, instr_df_r, instr_ds_r, instr_tc_r} <= {5{32'b0}};
        {mode_is_r, mode_rf_r, mode_ex_r, mode_df_r, mode_ds_r, mode_tc_r} <= {6{2'b00}};
        init_counter <= 4'd0;
    end else begin
        if (init_counter < 4'd6)
            init_counter <= init_counter + 1'd1;

        // Pipeline tracking — advance every cycle (like the real pipeline).
        // IS stage: capture PC/instr when icache is valid and not stalled.
        //           insert bubble (0) when icache miss or flush.
        if (!stall_is) begin
            pc_is_r <= (flush_is || !icache_hit_or_bypass_valid) ? 32'b0 : `CORE.u_pipe.u_pipe_ctrl.ctrl_pc_if[31:0];
            pa_is_r <= (flush_is || !icache_hit_or_bypass_valid) ? 32'b0 : tlb_paddr_if[31:0];
            mode_is_r <= (flush_is || !icache_hit_or_bypass_valid) ? 2'b00 : mode_is;
        end
        // RF stage
        if (!stall_rf) begin
            pc_rf_r    <= flush_rf ? 32'b0 : pc_is_r;
            pa_rf_r    <= flush_rf ? 32'b0 : pa_is_r;
            instr_rf_r <= flush_rf ? 32'b0 : `CORE.u_pipe.ifu_instr_is;
            mode_rf_r  <= flush_rf ? 2'b00 : mode_is_r;
        end
        // EX stage
        if (!stall_ex) begin
            pc_ex_r    <= flush_ex ? 32'b0 : pc_rf_r;
            pa_ex_r    <= flush_ex ? 32'b0 : pa_rf_r;
            instr_ex_r <= flush_ex ? 32'b0 : instr_rf_r;
            mode_ex_r  <= flush_ex ? 2'b00 : mode_rf_r;
        end
        // DF stage
        if (!stall_df) begin
            pc_df_r    <= flush_df ? 32'b0 : pc_ex_r;
            pa_df_r    <= flush_df ? 32'b0 : pa_ex_r;
            instr_df_r <= flush_df ? 32'b0 : instr_ex_r;
            mode_df_r  <= flush_df ? 2'b00 : mode_ex_r;
        end
        // DS stage
        if (!stall_ds) begin
            pc_ds_r    <= flush_ds ? 32'b0 : pc_df_r;
            pa_ds_r    <= flush_ds ? 32'b0 : pa_df_r;
            instr_ds_r <= flush_ds ? 32'b0 : instr_df_r;
            mode_ds_r  <= flush_ds ? 2'b00 : mode_df_r;
        end
        // TC stage
        if (!stall_tc) begin
            pc_tc_r    <= flush_tc ? 32'b0 : pc_ds_r;
            pa_tc_r    <= flush_tc ? 32'b0 : pa_ds_r;
            instr_tc_r <= flush_tc ? 32'b0 : instr_ds_r;
            mode_tc_r  <= flush_tc ? 2'b00 : mode_ds_r;
        end
    end
end

wire [31:0] virt_pc = pc_tc_r;
wire [31:0] instr   = instr_tc_r;

// Privilege mode tracking: latch the effective CPU mode (kernel/super/user)
// in parallel with the PC/instr pipeline so each retired instruction is
// annotated with the privilege it executed under.  The mode is sampled from
// CP0 Status at the IS stage (same point the PC/instr enter the pipeline) and
// carried down to TC beside pc_tc_r / instr_tc_r.  R4000: KSU = Status[4:3]
// (00 kernel, 01 supervisor, 10 user); an in-progress exception (EXL=Status[1]
// or ERL=Status[2]) forces kernel mode for that instruction.

// Map the 2-bit mode to a 1-char tag for the trace line.
function [15:0] f_mode_tag(input [1:0] m);
    begin
        case (m)
            2'b00: f_mode_tag = "K";
            2'b01: f_mode_tag = "S";
            2'b10: f_mode_tag = "U";
            2'b11: f_mode_tag = "U";
        endcase
    end
endfunction
wire [15:0] mode_tag = f_mode_tag(mode_tc_r);

// Physical address: use R4000 translation from VA (correct for unmapped
// KSEG0/KSEG1), falling back to pipeline-tracked TLB PA for mapped segments.
wire [31:0] phys_pc = r4000_va_to_pa(virt_pc, pa_tc_r);

wire [6:0]  opcode = {1'b0, instr[31:26]};
wire [4:0]  rs     = instr[25:21];
wire [4:0]  rt     = instr[20:16];
wire [4:0]  rd     = instr[15:11];
wire [15:0] imm    = instr[15:0];
wire [25:0] target = instr[25:0];
wire [5:0]  funct  = instr[5:0];
wire [19:0] code   = instr[25:6];

// Cycle counter
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        cycle_count <= 32'd1;
        init_done   <= 1'b0;
    end else begin
        cycle_count <= cycle_count + 32'd1;
        init_done   <= 1'b1;
    end
end

// ===================================================================
// Print CP0 reset state once (after reset)
// ===================================================================
always @(posedge clk) begin
    if (TRACE_EN && !init_done && rst_n) begin

        $fdisplay(trace_fd, "cycle #1 C0CONFIG   INIT %08x(%08x)", 32'h2, 32'hffffffff);
        $fdisplay(trace_fd, "cycle #1 C0PRID     INIT %08x(%08x)", 32'h00000400, 32'hffffffff);
        $fdisplay(trace_fd, "cycle #1 C0STATUS   INIT %08x(%08x)", 32'h10000000, 32'hffffffff);
        $fdisplay(trace_fd, "cycle #1 C0CAUSE    INIT %08x(%08x)", 32'h0, 32'h3c000000);
        $fdisplay(trace_fd, "cycle #1 C0EPC      INIT %08x%08x(%08x%08x)", 32'h0, 32'h0, 32'h0, 32'h0);
        $fdisplay(trace_fd, "cycle #1 C0BADVADDR INIT %08x%08x(%08x%08x)", 32'h0, 32'h0, 32'h0, 32'h0);
        $fdisplay(trace_fd, "cycle #1 C0ENTRYHI  INIT %08x%08x(%08x%08x)", 32'h0, 32'h0, 32'hffffff00, 8'hff);
        $fdisplay(trace_fd, "cycle #1 C0ENTRYLO0 INIT %08x%08x(%08x%08x)", 32'h0, 32'h0, 32'hffffffff, 32'hffffffff);
        $fdisplay(trace_fd, "cycle #1 C0ENTRYLO1 INIT %08x%08x(%08x%08x)", 32'h0, 32'h0, 32'hffffffff, 32'hffffffff);
        $fdisplay(trace_fd, "cycle #1 C0INDEX    INIT %08x(%08x)", 32'h0, 32'hffffffff);
        $fdisplay(trace_fd, "cycle #1 C0WATCHLO  INIT %08x%08x(%08x%08x)", 32'h0, 32'h0, 32'h0, 32'h7);
        $fdisplay(trace_fd, "cycle #1 C0WATCHHI  INIT %08x(%08x)", 32'h0, 32'hbf00f000);
    end
end


// ===================================================================
// Runtime tracing
// ===================================================================
reg [63:0] last_printed_pc;
reg [4:0]  gpr_wr_prev_addr;
reg [63:0] gpr_wr_prev_data;
reg [4:0]  cp0_wr_prev_addr;
reg [63:0] cp0_wr_prev_data;

always @(posedge clk) begin
    if (rst_n) begin
        if (print_enable && virt_pc != 32'd0 && last_printed_pc != {32'b0, virt_pc}) begin
            last_printed_pc <= {32'b0, virt_pc};
            case (opcode)
                // SPECIAL
                7'd0: begin
                    case (funct)
                6'd0:  $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s SLL $%0d, $%0d, %0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rd, rt, instr[10:6]);
                6'd2:  $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s SRL $%0d, $%0d, %0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rd, rt, instr[10:6]);
                6'd3:  $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s SRA $%0d, $%0d, %0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rd, rt, instr[10:6]);
                6'd4:  $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s SLLV $%0d, $%0d, $%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rd, rt, rs);
                6'd6:  $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s SRLV $%0d, $%0d, $%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rd, rt, rs);
                6'd7:  $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s SRAV $%0d, $%0d, $%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rd, rt, rs);
                6'd8:  $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s JR $%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rs);
                6'd9:  $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s JALR $%0d, $%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rd, rs);
                6'd12: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s SYSCALL 0x%05x", cycle_count, virt_pc, phys_pc, instr, mode_tag, code);
                6'd13: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s BREAK 0x%05x", cycle_count, virt_pc, phys_pc, instr, mode_tag, code);
                6'd15: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x SYNC %s", cycle_count, virt_pc, phys_pc, instr, mode_tag);
                6'd16: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s MFHI $%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rd);
                6'd17: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s MTHI $%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rs);
                6'd18: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s MFLO $%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rd);
                6'd19: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s MTLO $%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rs);
                6'd20: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s DSLLV $%0d, $%0d, $%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rd, rt, rs);
                6'd22: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s DSRLV $%0d, $%0d, $%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rd, rt, rs);
                6'd23: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s DSRAV $%0d, $%0d, $%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rd, rt, rs);
                6'd24: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s MULT $%0d, $%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rs, rt);
                6'd25: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s MULTU $%0d, $%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rs, rt);
                6'd26: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s DIV $%0d, $%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rs, rt);
                6'd27: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s DIVU $%0d, $%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rs, rt);
                6'd28: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s DMULT $%0d, $%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rs, rt);
                6'd29: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s DMULTU $%0d, $%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rs, rt);
                6'd30: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s DDIV $%0d, $%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rs, rt);
                6'd31: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s DDIVU $%0d, $%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rs, rt);
                6'd32: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s ADD $%0d, $%0d, $%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rd, rs, rt);
                6'd33: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s ADDU $%0d, $%0d, $%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rd, rs, rt);
                6'd34: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s SUB $%0d, $%0d, $%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rd, rs, rt);
                6'd35: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s SUBU $%0d, $%0d, $%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rd, rs, rt);
                6'd36: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s AND $%0d, $%0d, $%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rd, rs, rt);
                6'd37: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s OR $%0d, $%0d, $%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rd, rs, rt);
                6'd38: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s XOR $%0d, $%0d, $%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rd, rs, rt);
                6'd39: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s NOR $%0d, $%0d, $%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rd, rs, rt);
                6'd40: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s SPECIAL_0x%02x", cycle_count, virt_pc, phys_pc, instr, mode_tag, funct);
                6'd41: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s SPECIAL_0x%02x", cycle_count, virt_pc, phys_pc, instr, mode_tag, funct);
                6'd42: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s SLT $%0d, $%0d, $%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rd, rs, rt);
                6'd43: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s SLTU $%0d, $%0d, $%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rd, rs, rt);
                6'd48: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s TGE $%0d, $%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rs, rt);
                6'd49: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s TGEU $%0d, $%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rs, rt);
                6'd50: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s TLT $%0d, $%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rs, rt);
                6'd51: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s TLTU $%0d, $%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rs, rt);
                6'd52: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s TEQ $%0d, $%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rs, rt);
                6'd53: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s SPECIAL_0x%02x", cycle_count, virt_pc, phys_pc, instr, mode_tag, funct);
                6'd54: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s TNE $%0d, $%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rs, rt);
                6'd56: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s DSLL $%0d, $%0d, %0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rd, rt, instr[10:6]);
                6'd58: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s DSRL $%0d, $%0d, %0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rd, rt, instr[10:6]);
                6'd59: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s DSRA $%0d, $%0d, %0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rd, rt, instr[10:6]);
                6'd60: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s DSLL32 $%0d, $%0d, %0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rd, rt, instr[10:6]);
                6'd62: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s DSRL32 $%0d, $%0d, %0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rd, rt, instr[10:6]);
                6'd63: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s DSRA32 $%0d, $%0d, %0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rd, rt, instr[10:6]);
                default: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s SPECIAL_0x%02x", cycle_count, virt_pc, phys_pc, instr, mode_tag, funct);
                    endcase
                end

                // REGIMM
                7'd1: begin
                    case (rt)
                        5'd0:  $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s BLTZ $%0d, %0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rs, {{14{imm[15]}}, imm, 2'd0});
                        5'd1:  $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s BGEZ $%0d, %0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rs, {{14{imm[15]}}, imm, 2'd0});
                        5'd2:  $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s BLTZL $%0d, %0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rs, {{14{imm[15]}}, imm, 2'd0});
                        5'd3:  $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s BGEZL $%0d, %0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rs, {{14{imm[15]}}, imm, 2'd0});
                        5'd8:  $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s TGEI $%0d, %0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rs, $signed(imm));
                        5'd9:  $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s TGEIU $%0d, %0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rs, imm);
                        5'd10: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s TLTI $%0d, %0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rs, $signed(imm));
                        5'd11: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s TLTIU $%0d, %0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rs, imm);
                        5'd12: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s TEQI $%0d, %0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rs, imm);
                        5'd13: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s TNEI $%0d, %0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rs, imm);
                        5'd16: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s BLTZAL $%0d, %0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rs, {{14{imm[15]}}, imm, 2'd0});
                        5'd17: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s BGEZAL $%0d, %0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rs, {{14{imm[15]}}, imm, 2'd0});
                        5'd18: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s BLTZALL $%0d, %0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rs, {{14{imm[15]}}, imm, 2'd0});
                        5'd19: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s BGEZALL $%0d, %0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rs, {{14{imm[15]}}, imm, 2'd0});
                        default: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s REGIMM_%02d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rt);
                    endcase
                end

                7'd2:  $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s J 0x%08x", cycle_count, virt_pc, phys_pc, instr, mode_tag, {virt_pc[31:28], target, 2'd0});
                7'd3:  $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s JAL 0x%08x", cycle_count, virt_pc, phys_pc, instr, mode_tag, {virt_pc[31:28], target, 2'd0});
                7'd4:  $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s BEQ $%0d, $%0d, %0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rs, rt, {{14{imm[15]}}, imm, 2'd0});
                7'd5:  $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s BNE $%0d, $%0d, %0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rs, rt, {{14{imm[15]}}, imm, 2'd0});
                7'd6:  $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s BLEZ $%0d, %0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rs, {{14{imm[15]}}, imm, 2'd0});
                7'd7:  $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s BGTZ $%0d, %0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rs, {{14{imm[15]}}, imm, 2'd0});

                7'd32: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s LB $%0d, %0d($%0d)", cycle_count, virt_pc, phys_pc, instr, mode_tag, rt, $signed(imm), rs);
                7'd33: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s LH $%0d, %0d($%0d)", cycle_count, virt_pc, phys_pc, instr, mode_tag, rt, $signed(imm), rs);
                7'd35: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s LW $%0d, %0d($%0d)", cycle_count, virt_pc, phys_pc, instr, mode_tag, rt, $signed(imm), rs);
                7'd36: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s LBU $%0d, %0d($%0d)", cycle_count, virt_pc, phys_pc, instr, mode_tag, rt, $signed(imm), rs);
                7'd37: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s LHU $%0d, %0d($%0d)", cycle_count, virt_pc, phys_pc, instr, mode_tag, rt, $signed(imm), rs);
                7'd39: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s LWU $%0d, %0d($%0d)", cycle_count, virt_pc, phys_pc, instr, mode_tag, rt, $signed(imm), rs);
                7'd55: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s LD $%0d, %0d($%0d)", cycle_count, virt_pc, phys_pc, instr, mode_tag, rt, $signed(imm), rs);

                7'd40: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s SB $%0d, %0d($%0d)", cycle_count, virt_pc, phys_pc, instr, mode_tag, rt, $signed(imm), rs);
                7'd41: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s SH $%0d, %0d($%0d)", cycle_count, virt_pc, phys_pc, instr, mode_tag, rt, $signed(imm), rs);
                7'd43: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s SW $%0d, %0d($%0d)", cycle_count, virt_pc, phys_pc, instr, mode_tag, rt, $signed(imm), rs);
                7'd63: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s SD $%0d, %0d($%0d)", cycle_count, virt_pc, phys_pc, instr, mode_tag, rt, $signed(imm), rs);

                7'd8:  $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s ADDI $%0d, $%0d, %0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rt, rs, $signed(imm));
                7'd9:  $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s ADDIU $%0d, $%0d, %0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rt, rs, imm);
                7'd10: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s SLTI $%0d, $%0d, %0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rt, rs, $signed(imm));
                7'd11: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s SLTIU $%0d, $%0d, %0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rt, rs, imm);
                7'd12: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s ANDI $%0d, $%0d, 0x%04x", cycle_count, virt_pc, phys_pc, instr, mode_tag, rt, rs, imm);
                7'd13: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s ORI $%0d, $%0d, 0x%04x", cycle_count, virt_pc, phys_pc, instr, mode_tag, rt, rs, imm);
                7'd14: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s XORI $%0d, $%0d, 0x%04x", cycle_count, virt_pc, phys_pc, instr, mode_tag, rt, rs, imm);
                7'd15: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s LUI $%0d, 0x%04x", cycle_count, virt_pc, phys_pc, instr, mode_tag, rt, imm);

                7'd24: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s DADDI $%0d, $%0d, %0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rt, rs, $signed(imm));
                7'd25: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s DADDIU $%0d, $%0d, %0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rt, rs, imm);

                7'd20: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s BEQL $%0d, $%0d, %0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rs, rt, {{14{imm[15]}}, imm, 2'd0});
                7'd21: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s BNEL $%0d, $%0d, %0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rs, rt, {{14{imm[15]}}, imm, 2'd0});
                7'd22: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s BLEZL $%0d, %0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rs, {{14{imm[15]}}, imm, 2'd0});
                7'd23: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s BGTZL $%0d, %0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rs, {{14{imm[15]}}, imm, 2'd0});

                7'd26: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s LDL $%0d, %0d($%0d)", cycle_count, virt_pc, phys_pc, instr, mode_tag, rt, $signed(imm), rs);
                7'd27: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s LDR $%0d, %0d($%0d)", cycle_count, virt_pc, phys_pc, instr, mode_tag, rt, $signed(imm), rs);

                7'd34: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s LWL $%0d, %0d($%0d)", cycle_count, virt_pc, phys_pc, instr, mode_tag, rt, $signed(imm), rs);
                7'd38: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s LWR $%0d, %0d($%0d)", cycle_count, virt_pc, phys_pc, instr, mode_tag, rt, $signed(imm), rs);
                7'd42: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s SWL $%0d, %0d($%0d)", cycle_count, virt_pc, phys_pc, instr, mode_tag, rt, $signed(imm), rs);
                7'd46: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s SWR $%0d, %0d($%0d)", cycle_count, virt_pc, phys_pc, instr, mode_tag, rt, $signed(imm), rs);
                7'd44: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s SDL $%0d, %0d($%0d)", cycle_count, virt_pc, phys_pc, instr, mode_tag, rt, $signed(imm), rs);
                7'd45: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s SDR $%0d, %0d($%0d)", cycle_count, virt_pc, phys_pc, instr, mode_tag, rt, $signed(imm), rs);

                7'd47: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s CACHE op=%02x %0d($%0d)", cycle_count, virt_pc, phys_pc, instr, mode_tag, rt, $signed(imm), rs);
                7'd48: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s LL $%0d, %0d($%0d)", cycle_count, virt_pc, phys_pc, instr, mode_tag, rt, $signed(imm), rs);
                7'd51: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s PREF 0x%02x, %0d($%0d)", cycle_count, virt_pc, phys_pc, instr, mode_tag, rt, $signed(imm), rs);
                7'd52: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s LLD $%0d, %0d($%0d)", cycle_count, virt_pc, phys_pc, instr, mode_tag, rt, $signed(imm), rs);
                7'd56: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s SC $%0d, %0d($%0d)", cycle_count, virt_pc, phys_pc, instr, mode_tag, rt, $signed(imm), rs);
                7'd60: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s SCD $%0d, %0d($%0d)", cycle_count, virt_pc, phys_pc, instr, mode_tag, rt, $signed(imm), rs);

                7'd16: begin
                    // COP0: rs distinguishes MFC0(0)/DMFC0(1)/MTC0(4)/DMTC0(5)
                    // and CO ops (rs=16, funct distinguishes: TLBR=1, TLBWI=2,
                    // TLBWR=6, TLBP=8, ERET=24 — R4000 App. A).
                    if (rs == 5'd16 && funct == 6'd8)  $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x TLBP %s", cycle_count, virt_pc, phys_pc, instr, mode_tag);
                    else if (rs == 5'd16 && funct == 6'd1) $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x TLBR %s", cycle_count, virt_pc, phys_pc, instr, mode_tag);
                    else if (rs == 5'd16 && funct == 6'd2) $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x TLBWI %s", cycle_count, virt_pc, phys_pc, instr, mode_tag);
                    else if (rs == 5'd16 && funct == 6'd6) $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x TLBWR %s", cycle_count, virt_pc, phys_pc, instr, mode_tag);
                    else if (rs == 5'd16 && funct == 6'd24) $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x ERET %s", cycle_count, virt_pc, phys_pc, instr, mode_tag);
                    else if (rs == 5'd16) $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s COP0_CO_%02x", cycle_count, virt_pc, phys_pc, instr, mode_tag, funct);
                    else if (rs == 5'd0) $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s MFC0 $%0d, C0REG%02d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rt, rd);
                    else if (rs == 5'd1) $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s DMFC0 $%0d, C0REG%02d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rt, rd);
                    else if (rs == 5'd4) $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s MTC0 $%0d, C0REG%02d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rt, rd);
                    else if (rs == 5'd5) $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s DMTC0 $%0d, C0REG%02d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rt, rd);
                    else $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s COP0_%02d_%02d_%02d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rs, rt, rd);
                end

                7'd17: begin
                    if (rs == 5'd0 && rt == 5'd0) $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s MFC1 $%0d, $f%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rt, rd);
                    else if (rs == 5'd0 && rt == 5'd2) $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s CFC1 $%0d, $f%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rt, rd);
                    else if (rs == 5'd4 && rt == 5'd0) $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s MTC1 $%0d, $f%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rt, rd);
                    else if (rs == 5'd4 && rt == 5'd2) $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s CTC1 $%0d, $f%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rt, rd);
                    else if (rs == 5'd0 && rt == 5'd8) $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s BC1F %0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, {{14{imm[15]}}, imm, 2'd0});
                    else if (rs == 5'd0 && rt == 5'd9) $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s BC1T %0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, {{14{imm[15]}}, imm, 2'd0});
                    else if (rs == 5'd0 && rt == 5'd10) $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s BC1FL %0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, {{14{imm[15]}}, imm, 2'd0});
                    else if (rs == 5'd0 && rt == 5'd11) $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s BC1TL %0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, {{14{imm[15]}}, imm, 2'd0});
                    else if (rs == 5'd1) begin
                        case (funct)
                            6'd0:  $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s ADD.S $f%0d, $f%0d, $f%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rd, rs, rt);
                            6'd1:  $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s SUB.S $f%0d, $f%0d, $f%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rd, rs, rt);
                            6'd2:  $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s MUL.S $f%0d, $f%0d, $f%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rd, rs, rt);
                            6'd3:  $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s DIV.S $f%0d, $f%0d, $f%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rd, rs, rt);
                            6'd4:  $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s SQRT.S $f%0d, $f%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rd, rs);
                            6'd5:  $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s ABS.S $f%0d, $f%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rd, rs);
                            6'd6:  $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s MOV.S $f%0d, $f%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rd, rs);
                            6'd7:  $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s NEG.S $f%0d, $f%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rd, rs);
                            6'd8:  $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s ROUND.L.S $f%0d, $f%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rd, rs);
                            6'd12: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s CVT.D.S $f%0d, $f%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rd, rs);
                            6'd16: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s CVT.W.S $f%0d, $f%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rd, rs);
                            6'd32: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s C.F.S $f%0d, $f%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rs, rt);
                            6'd33: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s C.UN.S $f%0d, $f%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rs, rt);
                            6'd34: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s C.EQ.S $f%0d, $f%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rs, rt);
                            6'd35: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s C.UEQ.S $f%0d, $f%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rs, rt);
                            6'd36: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s C.OLT.S $f%0d, $f%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rs, rt);
                            6'd37: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s C.ULT.S $f%0d, $f%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rs, rt);
                            6'd38: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s C.OLE.S $f%0d, $f%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rs, rt);
                            6'd39: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s C.ULE.S $f%0d, $f%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rs, rt);
                            6'd40: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s C.SF.S $f%0d, $f%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rs, rt);
                            6'd41: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s C.NGLE.S $f%0d, $f%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rs, rt);
                            6'd42: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s C.SEQ.S $f%0d, $f%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rs, rt);
                            6'd43: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s C.NGL.S $f%0d, $f%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rs, rt);
                            6'd44: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s C.LT.S $f%0d, $f%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rs, rt);
                            6'd45: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s C.NGE.S $f%0d, $f%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rs, rt);
                            6'd46: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s C.LE.S $f%0d, $f%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rs, rt);
                            6'd47: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s C.NGT.S $f%0d, $f%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rs, rt);
                            default: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s FPU_S_%02x", cycle_count, virt_pc, phys_pc, instr, mode_tag, funct);
                        endcase
                    end else if (rs == 5'd5) begin
                        case (funct)
                            6'd0:  $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s ADD.D $f%0d, $f%0d, $f%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rd, rs, rt);
                            6'd1:  $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s SUB.D $f%0d, $f%0d, $f%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rd, rs, rt);
                            6'd2:  $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s MUL.D $f%0d, $f%0d, $f%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rd, rs, rt);
                            6'd3:  $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s DIV.D $f%0d, $f%0d, $f%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rd, rs, rt);
                            6'd34: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s C.EQ.D $f%0d, $f%0d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rs, rt);
                            default: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s FPU_D_%02x", cycle_count, virt_pc, phys_pc, instr, mode_tag, funct);
                        endcase
                    end else if (rs == 5'd3) begin
                        case (funct)
                            6'd0: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s LWC1 $f%0d, %0d($%0d)", cycle_count, virt_pc, phys_pc, instr, mode_tag, rt, $signed(imm), rs);
                            6'd1: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s LDC1 $f%0d, %0d($%0d)", cycle_count, virt_pc, phys_pc, instr, mode_tag, rt, $signed(imm), rs);
                            default: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s LWC1_DUAL_%02x", cycle_count, virt_pc, phys_pc, instr, mode_tag, funct);
                        endcase
                    end else if (rs == 5'd7) begin
                        case (funct)
                            6'd0: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s SWC1 $f%0d, %0d($%0d)", cycle_count, virt_pc, phys_pc, instr, mode_tag, rt, $signed(imm), rs);
                            6'd1: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s SDC1 $f%0d, %0d($%0d)", cycle_count, virt_pc, phys_pc, instr, mode_tag, rt, $signed(imm), rs);
                            default: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s SWC1_DUAL_%02x", cycle_count, virt_pc, phys_pc, instr, mode_tag, funct);
                        endcase
                    end else $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s COP1_%02d_%02d_%02d", cycle_count, virt_pc, phys_pc, instr, mode_tag, rs, rt, rd);
                end

                default: $fdisplay(trace_fd, "cycle #%0d VA %08x PA %08x %08x %s OP_0x%02x", cycle_count, virt_pc, phys_pc, instr, mode_tag, opcode);
            endcase
        end // end of instruction disassembly (gated by last_printed_pc != virt_pc)

        // ===================================================================
        // Event logging — logged every cycle, regardless of PC change.
        // This ensures GPR/CP0/TLB writes and cache events are not missed
        // during pipeline stalls (when the same PC stays in TC for
        // multiple cycles).
        // ===================================================================

            // CP0 Write — dedup by address AND data
            if (print_enable && cp0_wr &&
                (cp0_waddr != cp0_wr_prev_addr || cp0_wdata != cp0_wr_prev_data)) begin
                cp0_wr_prev_addr <= cp0_waddr;
                cp0_wr_prev_data <= cp0_wdata;
                case (cp0_waddr)
                    5'd0:  $fdisplay(trace_fd, "cycle #%0d C0INDEX     WR %08x(%08x)", cycle_count, cp0_wdata[31:0], 32'hffffffff);
                    5'd2:  $fdisplay(trace_fd, "cycle #%0d C0ENTRYLO0  WR %08x%08x(%08x%08x)", cycle_count, cp0_wdata[63:32], cp0_wdata[31:0], 32'hffffffff, 32'hffffffff);
                    5'd3:  $fdisplay(trace_fd, "cycle #%0d C0ENTRYLO1  WR %08x%08x(%08x%08x)", cycle_count, cp0_wdata[63:32], cp0_wdata[31:0], 32'hffffffff, 32'hffffffff);
                    5'd8:  $fdisplay(trace_fd, "cycle #%0d C0BADVADDR  WR %08x%08x(%08x%08x)", cycle_count, cp0_wdata[63:32], cp0_wdata[31:0], 32'h0, 32'h0);
                    5'd10: $fdisplay(trace_fd, "cycle #%0d C0ENTRYHI   WR %08x%08x(%08x%08x)", cycle_count, cp0_wdata[63:32], cp0_wdata[31:0], 32'hffffff00, 8'hff);
                    5'd12: $fdisplay(trace_fd, "cycle #%0d C0STATUS    WR %08x(%08x)", cycle_count, cp0_wdata[31:0], 32'hffffffff);
                    5'd13: $fdisplay(trace_fd, "cycle #%0d C0CAUSE     WR %08x(%08x)", cycle_count, cp0_wdata[31:0], 32'h3c000000);
                    5'd14: $fdisplay(trace_fd, "cycle #%0d C0EPC       WR %08x%08x(%08x%08x)", cycle_count, cp0_wdata[63:32], cp0_wdata[31:0], 32'h0, 32'h0);
                    5'd15: $fdisplay(trace_fd, "cycle #%0d C0PRID      WR %08x(%08x)", cycle_count, cp0_wdata[31:0], 32'hffffffff);
                    5'd16: $fdisplay(trace_fd, "cycle #%0d C0CONFIG    WR %08x(%08x)", cycle_count, cp0_wdata[31:0], 32'hffffffff);
                    5'd18: $fdisplay(trace_fd, "cycle #%0d C0WATCHLO   WR %08x%08x(%08x%08x)", cycle_count, cp0_wdata[63:32], cp0_wdata[31:0], 32'h0, 32'h7);
                    5'd19: $fdisplay(trace_fd, "cycle #%0d C0WATCHHI   WR %08x(%08x)", cycle_count, cp0_wdata[31:0], 32'hbf00f000);
                    default: $fdisplay(trace_fd, "cycle #%0d C0UNKN%02d  WR %08x(%08x)", cycle_count, cp0_waddr, cp0_wdata[31:0], 32'hffffffff);
                endcase
            end
            // Note: no reset of prev when cp0_wr goes low — the prev values
            // persist so that if the same write re-appears (TC stall toggling),
            // it is still suppressed.

            // TLB Write
            if (print_enable && tlb_wr && tlb_idx < 6'd48) begin
                $fdisplay(trace_fd, "cycle #%0d TLB Entry[%0d]  WR %08x%08x(%08x%08x) %08x%08x(%08x%08x) %08x%08x(%08x%08x) %08x%08x(%08x%08x)",
                    cycle_count, tlb_idx,
                    entryhi[63:32], entryhi[31:0], 32'hffffff00, 8'hff,
                    entrylo0[63:32], entrylo0[31:0], 32'hffffffff, 32'hffffffff,
                    entrylo1[63:32], entrylo1[31:0], 32'hffffffff, 32'hffffffff,
                    32'h0, 32'h0, 32'h0, 32'h0);
            end

            // GPR Write — only log when value changes (avoids duplicate
            // entries from the same instruction being held in TC during
            // pipeline stalls)
            if (print_enable && gpr_wr && gpr_waddr != 5'd0 &&
                (gpr_waddr != gpr_wr_prev_addr || gpr_wdata != gpr_wr_prev_data)) begin
                gpr_wr_prev_addr <= gpr_waddr;
                gpr_wr_prev_data <= gpr_wdata;
                $fdisplay(trace_fd, "cycle #%0d GPR[%0d]     WR %08x%08x(%08x%08x)",
                    cycle_count, gpr_waddr, gpr_wdata[63:32], gpr_wdata[31:0], 32'hffffffff, 32'hffffffff);
            end
            // Note: no reset of prev when gpr_wr goes low — the prev values
            // persist so that if the same write re-appears (TC stall toggling),
            // it is still suppressed.

            // I-Cache events — only log in real cache mode (not bypass).
            // Use the IS-stage PC for the VA, since the miss/hit occurs
            // at the IS stage, not the TC stage.
            if (print_enable && !`CORE.u_icache.icache_bypass_mode_is && `CORE.u_icache.icache_hit_is && !icache_hit_prev) begin
                $fdisplay(trace_fd, "cycle #%0d ICACHE HIT  VA %08x", cycle_count, pc_is_r);
            end
            if (print_enable && !`CORE.u_icache.icache_bypass_mode_is && `CORE.u_icache.icache_miss_is && !icache_miss_prev) begin
                $fdisplay(trace_fd, "cycle #%0d ICACHE MISS VA %08x", cycle_count, pc_is_r);
            end
            if (print_enable && `CORE.bus_icache_refill_full && !icache_refill_prev) begin
                $fdisplay(trace_fd, "cycle #%0d ICACHE REFILL PA %08x%08x", cycle_count,
                    `CORE.u_bus.bus_icache_refill_addr[63:32], `CORE.u_bus.bus_icache_refill_addr[31:0]);
            end
            icache_hit_prev    <= `CORE.u_icache.icache_hit_is;
            icache_miss_prev   <= `CORE.u_icache.icache_miss_is;
            icache_refill_prev <= `CORE.bus_icache_refill_full;

            // D-Cache events
            // The hit/miss lookup happens at the DS stage and compares the
            // DS-registered physical address (lsu_ds_paddr_out -> the dcache's
            // lsu_ds_paddr input).  tlb_paddr_df is the DF-stage combinational
            // PA of the NEXT instruction, so logging it here prints a bogus
            // address (often 0x0 for a following non-memory op) whenever DF
            // and DS hold different instructions.
            if (print_enable && `CORE.u_dcache.dcache_hit_tc && !dcache_hit_prev) begin
                $fdisplay(trace_fd, "cycle #%0d DCACHE HIT  PA %08x%08x", cycle_count,
                    `CORE.u_lsu.lsu_ds_paddr_out[63:32], `CORE.u_lsu.lsu_ds_paddr_out[31:0]);
            end
            if (print_enable && `CORE.u_dcache.dcache_miss_ds && !dcache_miss_prev) begin
                $fdisplay(trace_fd, "cycle #%0d DCACHE MISS PA %08x%08x", cycle_count,
                    `CORE.u_lsu.lsu_ds_paddr_out[63:32], `CORE.u_lsu.lsu_ds_paddr_out[31:0]);
            end
            if (print_enable && `CORE.u_dcache.dcache_refill_done_tc && !dcache_refill_prev) begin
                $fdisplay(trace_fd, "cycle #%0d DCACHE REFILL PA %08x%08x", cycle_count,
                    `CORE.u_bus.bus_dcache_refill_addr[63:32], `CORE.u_bus.bus_dcache_refill_addr[31:0]);
            end
            dcache_hit_prev    <= `CORE.u_dcache.dcache_hit_tc;
            dcache_miss_prev   <= `CORE.u_dcache.dcache_miss_ds;
            dcache_refill_prev <= `CORE.u_dcache.dcache_refill_done_tc;
        end
    end

endmodule
