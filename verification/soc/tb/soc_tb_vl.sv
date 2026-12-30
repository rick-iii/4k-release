// soc_tb_vl.sv — Verilator testbench for the Rick-III SoC.
//
// The VCS testbench (soc_tb.sv) generates its own clock/reset with $delays,
// which needs Verilator's --timing mode (C++20 coroutines — unavailable
// with the system g++ 8.5).  This variant takes clk/rst_n/endian as INPUTS
// driven by soc_harness.cpp: no #delays anywhere, so it compiles with the
// plain Verilator flow.  Everything else mirrors soc_tb.sv: memory load via
// +MEM_INIT_FILE, the magic-address pass/fail monitor, and a configurable
// timeout (cycle-counted: TIMEOUT_NS/20 ns per cycle).
//
// Compiled only by the Verilator backend (guarded by the VERILATOR macro,
// which Verilator defines automatically).

`ifdef VERILATOR
`timescale 1ns / 1ps

module soc_tb_vl (
    input wire clk,
    input wire rst_n,
    input wire endian,
);
    wire uart_baud;   // soc_top output (baud enable pulse)
    wire uart_txd;    // soc_top output (UART serial TX)
    // Selective VCD dump for waveform-MCP debugging (built with
    // +define+VCD_SEL, NO verilator --trace): dump only the LSU, bus,
    // pipe and top-level SoC nets (1 level, no submodule ram/cache trees)
    // so the file stays small even over a long boot.
`ifdef VCD_SEL
    initial begin
        $dumpfile("output.vcd");
        $dumpvars(1, u_soc.u_rickiii_top.u_lsu);
        $dumpvars(1, u_soc.u_rickiii_top.u_bus);
        $dumpvars(1, u_soc.u_rickiii_top.u_pipe);
        $dumpvars(1, u_soc);
    end
`endif

    // 4096 bits: +MEM_INIT_FILE/2 paths can exceed 128 chars (deep -dir
    // prefixes); a [1023:0] buffer truncated the leading characters and
    // $readmemh failed with the memory left zero-filled.
    reg [4095:0] memInitFile;
    reg [4095:0] mainMemInitFile;
    reg [63:0]   timeout_cycles;
    reg [63:0]   cycle_count;
    reg          mem_loaded;

    // ---- Memory loads (+MEM_INIT_FILE boot RAM, +MEM_INIT_FILE2 main RAM) ----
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
                $readmemh(memInitFile, u_soc.u_axi_ram_boot.mem);
                $display("Memory Loaded");
            end
            if ($value$plusargs("MEM_INIT_FILE2=%s", mainMemInitFile)) begin
                $display("Loading Main Memory from %s", mainMemInitFile);
                $readmemh(mainMemInitFile, u_soc.u_axi_ram_main.mem);
                $display("Main Memory Loaded");
            end
        end
    end

    // ---- Timeout (cycle counter; 1 cycle = 20 ns) ----
    // 64-bit: +TIMEOUT_NS up to 2^63-1 ns is accepted (a 32-bit integer
    // would overflow past ~2.1 s, silently truncating the timeout).
    // NOTE: use "%d" (NOT "%0d"): Verilator's $value$plusargs does not
    // match the "0" width flag, so "%0d" silently fell back to the 200us
    // default and every long boot died at 200us.
    initial begin
        timeout_cycles = 200_000 / 20;          // default 200 us
        if ($value$plusargs("TIMEOUT_NS=%d", timeout_cycles))
            timeout_cycles = timeout_cycles / 20;
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) cycle_count <= 64'd0;
        else        cycle_count <= cycle_count + 64'd1;
    end

    // ---- SoC + tracer ----
    soc_top u_soc(
        .clk      (clk),
        .rst_n    (rst_n),
        .endian   (endian),
        .uart_txd (uart_txd),
        .uart_baud(uart_baud)
    );

    rickiii_tracer u_tracer(
        .clk   (clk),
        .rst_n (rst_n)
    );

    soc_uart_parser u_uart_parser(
        .clk      (clk),
        .rst_n    (rst_n),
        .uart_txd (u_soc.uart_txd),
        .uart_baud(u_soc.uart_baud)
    );

    // ---- Magic-address pass/fail monitor (mirrors soc_tb.sv) ----
    reg aw_match_pending;
    reg detected;

    wire aw_magic = u_soc.axi_awvalid && (u_soc.axi_awaddr[31:0] == 32'h1000_0000);

    // The magic write may be any width: cases signal with `sd 1` as well as
    // `sw 1`.  bus.v dword-aligns LSU writes and drives wstrb for the
    // addressed bytes, so the value's LSB byte sits at the endian-correct end
    // of the strobed span -- highest-addressed byte for big-endian, lowest-
    // addressed for little-endian.  Deriving the payload from wstrb keeps the
    // monitor correct for every store width instead of assuming a 32-bit sw
    // (a big-endian `sd 1` lands in bits[63:56], not bits[31:0]).
    function [2:0] magic_lane_end(input [7:0] s);
        integer i;
        begin
            magic_lane_end = 3'd0;
            if (endian) begin
                for (i = 0; i < 8; i = i + 1)
                    if (s[i]) magic_lane_end = i[2:0];
            end else begin
                for (i = 7; i >= 0; i = i - 1)
                    if (s[i]) magic_lane_end = i[2:0];
            end
        end
    endfunction

    wire [2:0]  magic_lane;
    wire [63:0] magic_shifted;
    wire [7:0]  magic_val;
    assign magic_lane    = magic_lane_end(u_soc.axi_wstrb);
    assign magic_shifted = u_soc.axi_wdata >> {magic_lane, 3'b000};
    assign magic_val     = magic_shifted[7:0];
    reg         magic_val_ok;
    integer     magic_bi;
    always @* begin
        magic_val_ok = (magic_val[7:1] == 7'd0);
        for (magic_bi = 0; magic_bi < 8; magic_bi = magic_bi + 1)
            if (u_soc.axi_wstrb[magic_bi] && (magic_bi != magic_lane) &&
                (u_soc.axi_wdata[8*magic_bi +: 8] != 8'd0))
                magic_val_ok = 1'b0;
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            aw_match_pending <= 0;
            detected <= 0;
        end else if (!detected) begin
            if (cycle_count > timeout_cycles) begin
                detected <= 1;
                $display("[TB] TIMEOUT: No pass/fail signal received.");
                $finish(1);
            end
            if (aw_magic)
                aw_match_pending <= 1;
            if (u_soc.axi_wvalid && (aw_match_pending || aw_magic)) begin
                if (magic_val_ok) begin
                    detected <= 1;
                    if (magic_val[0] == 1'b1) begin
                        $display("[TB] Test PASSED at time %0t ns", $time);
                        $finish;
                    end else begin
                        $display("[TB] Test FAILED at time %0t ns", $time);
                        $finish;
                    end
                end else begin
                    detected <= 1;
                    $display("[TB] Non-zero upper bits in write to PA 0x1000_0000: wdata=0x%0h wstrb=0x%0h",
                             u_soc.axi_wdata, u_soc.axi_wstrb);
                    $finish;
                end
            end
        end
    end

endmodule
`endif
