// testbench_top_vl.sv — Verilator testbench for the Rick-III arch tests.
//
// The VCS testbench (testbench_top.sv) generates its own clock/reset with
// $delays, which needs Verilator's --timing mode (C++20 coroutines —
// unavailable with the system g++ 8.5).  This variant takes clk/rst_n/endian
// as INPUTS driven by arch_harness.cpp: no #delays anywhere, so it compiles
// with the plain Verilator flow.  Everything else mirrors testbench_top.sv:
// memory load via +MEM_INIT_FILE, the magic-address pass/fail monitor, and a
// configurable timeout (cycle-counted: TIMEOUT_US * 1000 ns / 20 ns per
// cycle).  The instruction tracer is instantiated as in the VCS build.
//
// Compiled only by the Verilator backend (guarded by the VERILATOR macro,
// which Verilator defines automatically).

`ifdef VERILATOR
`timescale 1ns / 1ps

module testbench_top_vl (
    input wire clk,
    input wire rst_n,
    input wire endian
);

    // Waveform dump: VCD (via verilator --trace + VL_TRACE), FSDB, or none
    // (controlled by buildSim -dump flag).  VCD uses the harness's
    // +VCD_START_TICK/+VCD_STOP_TICK window (arch_harness.cpp), same as the
    // SoC Verilator flow.
`ifdef DUMP_vcd
    initial begin
        $dumpfile("output.vcd");
        $dumpvars(0, testbench_top_vl);
    end
`elsif DUMP_fsdb
    initial begin
        $fsdbDumpfile("output.fsdb");
        $fsdbDumpvars(0, testbench_top_vl, "+all", "+struct", "+parameter");
    end
`else
    // DUMP_NONE: no waveform dumping
`endif

    // 4096 bits: the +MEM_INIT_FILE path can exceed 128 chars (long test
    // names + deep -dir prefixes); a [1023:0] buffer truncated the leading
    // "/project..." characters, $readmemh then "file not found", and the
    // memory stayed zero-filled -> NOP-execution TIMEOUTs (false regression).
    reg [4095:0] memInitFile;
    reg [63:0]   timeout_cycles;
    reg [63:0]   cycle_count;
    reg          mem_loaded;
    reg          timeout_fired;

    // ---- Memory load (+MEM_INIT_FILE boot RAM) ----
    // Triggered by the first rst_n release (posedge), NOT a time-0 initial:
    // axi_ram.v zero-initializes mem[] in a time-0 initial block, and
    // cross-module initial ordering is simulator-dependent (Verilator runs
    // it after a time-0 $readmemh, wiping the image).  An always @(posedge)
    // is a native Verilator construct and runs after every time-0 init.
    initial mem_loaded = 1'b0;
    always @(posedge rst_n) begin
        if (!mem_loaded) begin
            mem_loaded <= 1'b1;
            if ($value$plusargs("MEM_INIT_FILE=%s", memInitFile)) begin
                $display("Loading Memory from %s", memInitFile);
                $readmemh(memInitFile, u_soc.u_axi_ram.mem);
                $display("Memory Loaded");
            end
        end
    end

    // ---- Timeout (cycle counter; 1 cycle = 20 ns) ----
    // Mirrors the VCS testbench: +TIMEOUT_US=<us> (default 200 us).
    // 64-bit so large values don't overflow a 32-bit integer.
    initial begin
        timeout_cycles = 200_000 / 20;          // default 200 us
        if ($value$plusargs("TIMEOUT_US=%0d", timeout_cycles))
            timeout_cycles = timeout_cycles * 1000 / 20;  // us -> cycles
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) cycle_count <= 64'd0;
        else        cycle_count <= cycle_count + 64'd1;
    end

    // ---- CPU + tracer (same hierarchy names as the VCS build) ----
    rickiii_wrapper u_soc(
        .clk   (clk),
        .rst_n (rst_n),
        .endian(endian)
    );

    rickiii_tracer u_tracer(
        .clk   (clk),
        .rst_n (rst_n)
    );

    // ---- Magic-address pass/fail monitor (mirrors testbench_top.sv) ----
    // Monitor AXI write channel for writes to PA 0x1000_0000 (magic address).
    // PA 0x10000000 is not mapped by the crossbar, so awready/wready never
    // assert; we detect on awvalid+addr and wvalid+data alone.
    reg aw_match_pending;
    reg detected;

    wire aw_magic = u_soc.axi_awvalid && (u_soc.axi_awaddr[31:0] == 32'h1000_0000);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            aw_match_pending <= 0;
            detected <= 0;
        end else if (!detected) begin
            // AW phase: latch when CPU asserts write to magic PA
            if (aw_magic)
                aw_match_pending <= 1;

            // W phase: check data when available.  The LSU asserts AW and W
            // in the same cycle, but the crossbar may accept (wready) and drop
            // the unmapped write before the pending flag latches — so also
            // accept the W when the magic AW is present in the SAME cycle.
            if (u_soc.axi_wvalid && (aw_match_pending || aw_magic)) begin
                if (u_soc.axi_wdata[31:1] == 31'b0) begin
                    detected <= 1;
                    if (u_soc.axi_wdata[0] == 1'b1) begin
                        $display("[TB] Test PASSED at time %0t ns", $time);
                        $finish;
                    end else if (u_soc.axi_wdata[0] == 1'b0) begin
                        $display("[TB] Test FAILED at time %0t ns", $time);
                        $finish;
                    end
                end else if (endian && u_soc.axi_wdata[31:25] == 7'b0) begin
                    // BE mode: value byte is at WDATA[31:24] (byte lane 3)
                    detected <= 1;
                    if (u_soc.axi_wdata[24] == 1'b1) begin
                        $display("[TB] Test PASSED at time %0t ns", $time);
                        $finish;
                    end else if (u_soc.axi_wdata[24] == 1'b0) begin
                        $display("[TB] Test FAILED at time %0t ns", $time);
                        $finish;
                    end
                end else begin
                    detected <= 1;
                    $display("[TB] Non-zero upper bits in write to PA 0x1000_0000: wdata=0x%0h", u_soc.axi_wdata);
                    $finish;
                end
            end
        end
    end

    // Timeout: stop when cycle_count reaches the limit (mirrors the VCS
    // `#(timeout_us * 1000)` — cycle-counted so it needs no #delays).
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            timeout_fired <= 1'b0;
        else if (!timeout_fired && (cycle_count >= timeout_cycles)) begin
            timeout_fired <= 1'b1;
            $display("[TB] TIMEOUT: No pass/fail signal received.");
            $finish(1);
        end
    end

endmodule
`endif
