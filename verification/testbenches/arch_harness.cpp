// arch_harness.cpp — Verilator C++ harness for the Rick-III arch tests.
//
// Drives the synthesizable testbench top testbench_top_vl (clock, reset,
// endian) in the standard non-timing Verilator flow (no --timing, so no
// C++20 coroutine requirement).  The SV testbench does the real work:
// $readmemh via +MEM_INIT_FILE, the magic-address pass/fail monitor, and a
// cycle-counted timeout — all ending in $finish, which this loop watches.
// Optional VCD dumping (buildSim -sim verilator -dump vcd) is enabled by
// the VL_TRACE compile flag.
//
// Mirrors soc_harness.cpp (the SoC flow): same tick/cycle scaling (20 ns
// per cycle), same +VCD_START_TICK/+VCD_STOP_TICK window, plus the arch
// +ENDIAN plusarg (default 0 = little-endian) and +TIMEOUT_US.

#include "Vtestbench_top_vl.h"
#include "verilated.h"
#include <cstdlib>
#include <cstring>
#ifdef VL_TRACE
#include "verilated_vcd_c.h"
#endif

int main(int argc, char **argv) {
    // Parse +TIMEOUT_US / +ENDIAN / +VCD window BEFORE Verilated::commandArgs
    // — that call removes plusargs from argv (they go into Verilator's
    // internal storage), so scanning argv afterwards would miss them.
    uint64_t timeout_us = 200000ull;    // default 200 us (mirrors VCS TB)
    uint64_t vcd_start = 0ull, vcd_stop = ~0ull;  // VCD window (harness ticks)
    int      endian = 0;
    for (int i = 1; i < argc; i++) {
        if (strncmp(argv[i], "+TIMEOUT_US=", 12) == 0) {
            timeout_us = strtoull(argv[i] + 12, NULL, 10);
        } else if (strncmp(argv[i], "+ENDIAN=", 8) == 0) {
            endian = atoi(argv[i] + 8);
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

    Vtestbench_top_vl *top = new Vtestbench_top_vl("testbench_top_vl");

#ifdef VL_TRACE
    VerilatedVcdC *tfp = new VerilatedVcdC;
    top->trace(tfp, 99);
    tfp->open("output.vcd");
#endif

    // ---- reset: mirror testbench_top.sv exactly ----
    // VCS TB: rst_n=1 at t=0, 0 at t=10, 1 at t=60 (low for 50ns = 2.5 cyc).
    // tick 0 is t=0 with clk=0; each timeInc(10) advances 10ns (half cycle).
    top->clk    = 0;
    top->rst_n  = 1;
    top->endian = (endian != 0);
    top->eval();
    Verilated::timeInc(10);
#ifdef VL_TRACE
    if (Verilated::time() >= vcd_start && Verilated::time() <= vcd_stop)
        tfp->dump(Verilated::time());
#endif
    top->clk = 1;

    top->rst_n = 0;                  // t=10: assert reset
    for (int i = 0; i < 5; i++) {    // t=20..t=60 (5 more half-cycles)
        top->eval();
        Verilated::timeInc(10);
#ifdef VL_TRACE
        if (Verilated::time() >= vcd_start && Verilated::time() <= vcd_stop)
            tfp->dump(Verilated::time());
#endif
        top->clk = !top->clk;
    }
    top->rst_n = 1;                  // t=60: deassert reset

    // ---- run until the TB $finish'es, with a hard cycle cap ----
    // The SV TB is cycle-counted (1 cycle = 20 ns), so scale the cap
    // from +TIMEOUT_US like the TB does; default 200 us like the TB.
    uint64_t timeout_ns = timeout_us * 1000;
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
