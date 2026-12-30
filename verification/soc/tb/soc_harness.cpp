// soc_harness.cpp — Verilator C++ harness for the Rick-III SoC.
//
// Drives the synthesizable testbench top soc_tb_vl (clock, reset, endian)
// in the standard non-timing Verilator flow (no --timing, so no C++20
// coroutine requirement).  The SV testbench does the real work: $readmemh
// via +MEM_INIT_FILE, the magic-address pass/fail monitor, and a
// cycle-counted timeout — all ending in $finish, which this loop watches.
// Optional VCD dumping (buildSoC -sim verilator -dump vcd) is enabled by
// the VL_TRACE compile flag.

#include "Vsoc_tb_vl.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#ifdef VL_TRACE
#include "verilated_vcd_c.h"
#endif

int main(int argc, char **argv) {
    // Line-buffer stdout: runSoC redirects sim stdout to a log file, and the
    // default 4 KiB block buffering hides boot progress for minutes at a
    // time (long kernel boots print slowly).  Line buffering keeps the log
    // live at no measurable cost.
    setvbuf(stdout, NULL, _IOLBF, 0);
    // Parse +TIMEOUT_NS BEFORE Verilated::commandArgs — that call removes
    // plusargs from argv (they go into Verilator's internal storage), so
    // scanning argv afterwards would miss them and default to 200 us.
    uint64_t timeout_ns = 200000ull;
    uint64_t vcd_start = 0ull, vcd_stop = ~0ull;  // VCD window (harness ticks)
    // +ENDIAN=<0|1> mirrors the VCS testbench (soc_tb.sv) plusarg: the core's
    // endian mode is a TB input (soc_top .endian), so it must come from here
    // rather than from the synthesizable TB.
    int endian = 0;
    for (int i = 1; i < argc; i++) {
        if (strncmp(argv[i], "+ENDIAN=", 8) == 0) {
            endian = (int)strtol(argv[i] + 8, NULL, 10) & 1;
        } else if (strncmp(argv[i], "+TIMEOUT_NS=", 12) == 0) {
            timeout_ns = strtoull(argv[i] + 12, NULL, 10);
        } else if (strncmp(argv[i], "+VCD_START_TICK=", 16) == 0) {
            vcd_start = strtoull(argv[i] + 16, NULL, 10);
        } else if (strncmp(argv[i], "+VCD_STOP_TICK=", 15) == 0) {
            vcd_stop = strtoull(argv[i] + 15, NULL, 10);
        }
    }
    Verilated::commandArgs(argc, argv);
#ifdef VL_TRACE
    Verilated::traceEverOn(true);
#endif

    Vsoc_tb_vl *top = new Vsoc_tb_vl("soc_tb_vl");

#ifdef VL_TRACE
    VerilatedVcdC *tfp = new VerilatedVcdC;
    top->trace(tfp, 99);
    tfp->open("output.vcd");
#endif

    // ---- reset: hold rst_n low for 8 half-cycles ----
    top->clk   = 0;
    top->rst_n = 0;
    top->endian = endian;
    for (int i = 0; i < 16; i++) {
        top->eval();
        Verilated::timeInc(10);   // 1 half-cycle = 10 ns -> 20 ns/cycle = 50 MHz (matches VCS)
#ifdef VL_TRACE
        if (Verilated::time() >= vcd_start && Verilated::time() <= vcd_stop)
            tfp->dump(Verilated::time());
#endif
        top->clk = !top->clk;
    }
    top->rst_n = 1;
    printf("[harness] endian mode: %d (0=little, 1=big)\n", endian);

    // ---- run until the TB $finish'es, with a hard cycle cap ----
    // The SV TB is cycle-counted (1 cycle = 20 ns), so scale the cap
    // from +TIMEOUT_NS like the TB does; default 200 us like the TB.
    // Each loop iteration is one HALF cycle (clk toggles per tick);
    // timeInc(10) makes a half-cycle 10 ns -> 20 ns/cycle = 50 MHz,
    // identical to the VCS testbench's "#10 clk = ~clk" clock.
    uint64_t timeout_cycles = timeout_ns / 20;
    const uint64_t MAX_TICKS = timeout_cycles * 2 + 16;  // half-cycles + margin
    uint64_t ticks = 0;
    while (!Verilated::gotFinish() && ticks < MAX_TICKS) {
        top->eval();
        Verilated::timeInc(10);
#ifdef VL_TRACE
        if (Verilated::time() >= vcd_start && Verilated::time() <= vcd_stop)
            tfp->dump(Verilated::time());
#endif
        top->clk = !top->clk;
        ticks++;
    }

#ifdef VL_TRACE
    tfp->close();
#endif
    top->final();
    delete top;
    return 0;
}
