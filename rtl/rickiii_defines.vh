// ============================================================================
// RICK-III 4k Processor Release
// RELEASE   : 0.1 (Pre-release)
// SOURCE    : rtl/rickiii_defines.vh
// ============================================================================
`ifdef RICKIII_FPU_ENABLED
`define RICKIII_FPU_MODULE fpu_top
`else
`define RICKIII_FPU_MODULE fpu_top_dummy
`endif

`define RICKIII_ICACHE_DATARAM_WRAPPER icache_dataram_wrapper_generic
`define RICKIII_ICACHE_TAGRAM_WRAPPER  icache_tagram_wrapper_generic
`define RICKIII_DCACHE_DATARAM_WRAPPER dcache_dataram_wrapper_generic
`define RICKIII_DCACHE_TAGRAM_WRAPPER  dcache_tagram_wrapper_generic
