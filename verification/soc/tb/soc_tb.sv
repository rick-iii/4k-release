`timescale 1ns / 1ps
module soc_tb();

	string vcd_path;   // +VCD_FILE=<path> override for the waveform output

	// ------------------------------------------------------------------
	// Waveform dump: VCD, FSDB, or none (controlled by buildSim -dump flag)
	// ------------------------------------------------------------------
`ifdef DUMP_vcd
	initial begin
		// Output-path control: +VCD_FILE=<path> overrides the default
		// "output.vcd" (runSoC -traceout / -tracetmp use it to put the
		// waveform on a fast tmpfs instead of the project disk).
		if ($value$plusargs("VCD_FILE=%s", vcd_path))
			$dumpfile(vcd_path);
		else
			$dumpfile("output.vcd");
		$dumpvars(0, soc_tb);
	end
`elsif DUMP_fsdb
	initial begin
		$fsdbDumpfile("output.fsdb");
		$fsdbDumpvars(0, soc_tb, "+all", "+struct", "+parameter");
	end
`else
	// DUMP_NONE: no waveform dumping
`endif

	reg 		clk;
	reg 		rst_n;
	reg [4095:0]	memInitFile;	// 4096 bits: long +MEM_INIT_FILE paths
	reg [4095:0]	mainMemInitFile;
	integer		endian;
	reg [31:0]	toHostAddr;
	wire		uart_baud;	// soc_top output (baud enable pulse)
	
	wire [31:0]	memRdAddr;
	wire [31:0]	memRdData;


	initial begin
	    	clk = 0;
		forever begin
		    #10 clk = ~clk;
		end
	end

	initial begin
		rst_n = 1;
		#10 rst_n = 0;
		#50 rst_n = 1;
	end

	initial begin
		endian = 0;
		if ($value$plusargs("ENDIAN=%d", endian)) begin
			$display("[TB] Endian mode: %0d (0=Little, 1=Big)", endian);
		end
	end

	soc_top u_soc(
		.clk(clk),
		.rst_n(rst_n),
		.endian(endian[0]),
		.uart_baud(uart_baud)
	);

	rickiii_tracer u_tracer(
		.clk(clk),
		.rst_n(rst_n)
	);

	soc_uart_parser u_uart_parser(
		.clk(clk),
		.rst_n(rst_n),
		.uart_txd(u_soc.uart_txd),
		.uart_baud(u_soc.uart_baud)
	);

	// Boot image (test cases) -> boot RAM @PA 0x1FC00000
	// The axi_ram instances zero-init mem[] in time-0 initial blocks; with
	// multiple RAMs the cross-module initial order became load-then-wipe,
	// so defer this load with #0 (later delta) — deterministic.
	initial if ($value$plusargs ("MEM_INIT_FILE=%s",memInitFile)) begin
		#0;
		$display("Loading Memory from %s", memInitFile);
		$readmemh(memInitFile, u_soc.u_axi_ram_boot.mem);
        $display("Memory Loaded");
	end

	// Optional second image (e.g. Linux kernel) -> main RAM @PA 0x0
	initial if ($value$plusargs("MEM_INIT_FILE2=%s", mainMemInitFile)) begin
		#0;
		$display("Loading Main Memory from %s", mainMemInitFile);
		$readmemh(mainMemInitFile, u_soc.u_axi_ram_main.mem);
        $display("Main Memory Loaded");
	end

// Monitor AXI write channel for writes to PA 0x1000_0000 (magic address).
// PA 0x10000000 is not mapped by the crossbar (only 0x1FC00000-0x1FC0FFFF
// is routed to the axi_ram), so awready/wready will never assert for this
// address.  We detect based on awvalid + addr and wvalid + data alone,
// without requiring the crossbar to accept the transaction.
reg aw_match_pending;
reg detected;

// Magic-address write request (AW phase)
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
        // AW phase: latch when CPU asserts write to magic PA
        if (aw_magic)
            aw_match_pending <= 1;

        // W phase: check data when available.  The LSU asserts AW and W
        // in the same cycle, but the crossbar may accept (wready) and drop
        // the unmapped write before the pending flag latches — so also
        // accept the W when the magic AW is present in the SAME cycle.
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

// timeout — configurable via +TIMEOUT_NS (default 200000 ns = 200 us).
// Linux boot simulations run far longer than arch tests, so runSoC passes
// +TIMEOUT_NS=<ns> for long cases.
// 64-bit: a 32-bit integer would overflow past ~2.1 s, silently truncating
// the timeout (observed: +TIMEOUT_NS=4000000000 wrapped to 705032704).
reg [63:0] timeout_ns;
initial begin
    timeout_ns = 200_000;
    if ($value$plusargs("TIMEOUT_NS=%0d", timeout_ns)) begin
        $display("[TB] Timeout: %0d ns", timeout_ns);
    end
    #timeout_ns;
    $display("[TB] TIMEOUT: No pass/fail signal received.");
    $finish(1);
end

endmodule

