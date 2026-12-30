`timescale 1ns / 1ps
module testbench_top();

	// ------------------------------------------------------------------
	// Waveform dump: VCD, FSDB, or none (controlled by buildSim -dump flag)
	// ------------------------------------------------------------------
`ifdef DUMP_vcd
	initial begin
		$dumpfile("output.vcd");
		$dumpvars(0, testbench_top);
	end
`elsif DUMP_fsdb
	initial begin
		$fsdbDumpfile("output.fsdb");
		$fsdbDumpvars(0, testbench_top, "+all", "+struct", "+parameter");
	end
`else
	// DUMP_NONE: no waveform dumping
`endif

	reg 		clk;
	reg 		rst_n;
	reg [4095:0]	memInitFile;	// 4096 bits: long +MEM_INIT_FILE paths
	integer		endian;
	reg [31:0]	toHostAddr;
	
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

	rickiii_wrapper u_soc(
		.clk(clk),
		.rst_n(rst_n),
		.endian(endian[0])
	);

	rickiii_tracer u_tracer(
		.clk(clk),
		.rst_n(rst_n)
	);

	initial if ($value$plusargs ("MEM_INIT_FILE=%s",memInitFile)) begin
		$display("Loading Memory from %s", memInitFile);
		$readmemh(memInitFile, u_soc.u_axi_ram.mem);
        $display("Memory Loaded");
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

// timeout (configurable via +TIMEOUT_US=<us>, default 200 us)
// 200 us only covers boot + short tests (~10000 cycles).  The uncached-b2b
// load race test deliberately runs hundreds of iterations of slow uncached
// bus round-trips (each ~3 us), so doTests can extend this with +TIMEOUT_US.
initial begin
    integer timeout_us;
    if (!$value$plusargs("TIMEOUT_US=%d", timeout_us))
        timeout_us = 200;               // default 200 us
    #(timeout_us * 1000);               // us -> ns
    $display("[TB] TIMEOUT: No pass/fail signal received.");
    $finish(1);
end

endmodule

