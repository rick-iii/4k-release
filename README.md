# RICK-III 4k Processor Release

**Release:** `0.1 (Pre-release)`

RICK-III 4k is a 64-bit MIPS III processor core inspired by an 8-stage
RISC CPU of the 1990s.  It has been verified to boot little-endian Linux in
both 32-bit and 64-bit modes.

| 32-bit little-endian Linux | 64-bit little-endian Linux |
|:---:|:---:|
| ![32-bit little-endian Linux on the RICK-III Blues FPGA SoC](rick-iii-blues-fpga-mips32.png) | ![64-bit little-endian Linux on the RICK-III Blues FPGA SoC](rick-iii-blues-fpga-mips64.png) |

*Screenshots taken from the RICK-III Blues FPGA SoC: left, 32-bit
little-endian Linux; right, 64-bit little-endian Linux.*

## Quick start

```bash
source source_env.bash
buildSim -d bd_release
doTests -list verification/rick-arch-tests/release_test_list.txt -sim bd_release -dir results
```

## Arch tests

The test list has one case per line.  Each `arch/<case>/` folder is
self-contained and pre-configured: the case source `arch/<case>/<case>.S`
and its case-local `kernel/` encode the whole configuration (caches, TLB,
endian mode, FPU; see the header of each `<case>.S`).  `doTests` runs every
case locally and appends the result to `<dir>/doTest.log`; per-case details
are in `<dir>/<case>/doTest_<case>.result`.

## SoC cases

```bash
buildSoC -d bd_soc
runSoC <case> -simdir bd_soc -out soc_results
```

Supported cases: `buildroot`, `coremark`, `dhrystone`, `hello`, `linux`,
`linux+32`, `memstress`.

## Requirements

- RTL simulation: VCS or Verilator
- Test builds: the `mips-mti-elf-` toolchain (binutils + gcc)
- The simulation tools (VCS, Verilator) and the MIPS toolchain are assumed to be available on `PATH`.

## License

RICK-III 4k is released under the Apache License 2.0.  See `LICENSE`.
Third-party components retain their own licenses; see `NOTICE` and the
license files under `verification/third_party/`.

## Credits

Third-party projects:

- [CoreMark](https://github.com/eembc/coremark) — EEMBC CoreMark benchmark suite.
- [Verilog AXI Components](https://github.com/alexforencich/verilog-axi) by Alex Forencich, modified by Rick Liu ([fork](https://github.com/rickliu2000/verilog-axi)).
- [ahb_lite_uart16550](https://github.com/zhelnio/ahb_lite_uart16550) by Stanislav Zhelnio, modified by Rick Liu ([fork](https://github.com/rickliu2000/ahb_lite_uart16550)).

Models used:

- GLM-5.2
- DeepSeek-V4-Flash-0731
- GLM-5.3-Flash
- DeepSeek-V4.1-Flash-1017
- DeepSeek-V4.1-Flash-1214
