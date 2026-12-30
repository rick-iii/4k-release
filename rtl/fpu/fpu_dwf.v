// ============================================================================
// RICK-III 4k Processor Release
// RELEASE   : 0.1 (Pre-release)
// SOURCE    : rtl/fpu/fpu_dwf.v
// ============================================================================
`timescale 1ns / 1ps

module fpu_dwf (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        fpu_active,
    input  wire        fr_mode,

    input  wire        rf_read_a,
    input  wire        rf_read_b,
    input  wire        rf_a_double, rf_b_double,
    input  wire [4:0]  rf_fs, rf_ft,
    input  wire        rf_read_mov, rf_mov_double,
    input  wire        rf_read_store, rf_store_double,

    input  wire        pa_wen,
    input  wire [4:0]  pa_fd, input wire pa_double, input wire [63:0] pa_wdata,
    input  wire        mtc_wen,
    input  wire [4:0]  mtc_fd, input wire mtc_double, input wire [63:0] mtc_wdata,
    input  wire        load_wen,
    input  wire [4:0]  load_fs, input wire load_double,
    input  wire [63:0] load_wdata,

    output wire [63:0] op_a, op_b,
    output wire [63:0] mov_data,
    output wire [63:0] store_data_rf,

    output wire [4:0]  rd_a_raw, output wire [1:0] rd_a_lanes,
    output wire [4:0]  rd_b_raw, output wire [1:0] rd_b_lanes,
    output wire [4:0]  rd_m_raw, output wire [1:0] rd_m_lanes,
    output wire [4:0]  rd_s_raw, output wire [1:0] rd_s_lanes
);

wire [6:0] ma = fr_mode   ? (rf_a_double  ? {2'b11, rf_fs} : {2'b01, rf_fs})
              : rf_a_double ? {2'b11, rf_fs}
              : rf_fs[0]    ? {2'b10, rf_fs[4:1], 1'b0}
              :               {2'b01, rf_fs};
wire [6:0] mb = fr_mode   ? (rf_b_double  ? {2'b11, rf_ft} : {2'b01, rf_ft})
              : rf_b_double ? {2'b11, rf_ft}
              : rf_ft[0]    ? {2'b10, rf_ft[4:1], 1'b0}
              :               {2'b01, rf_ft};
wire [6:0] mm = fr_mode   ? (rf_mov_double ? {2'b11, rf_fs} : {2'b01, rf_fs})
              : rf_mov_double ? {2'b11, rf_fs}
              : rf_fs[0]      ? {2'b10, rf_fs[4:1], 1'b0}
              :                 {2'b01, rf_fs};

wire [6:0] ms = fr_mode   ? (rf_store_double ? {2'b11, rf_ft} : {2'b01, rf_ft})
              : rf_store_double ? {2'b11, rf_ft}
              : rf_ft[0]        ? {2'b10, rf_ft[4:1], 1'b0}
              :                   {2'b01, rf_ft};

wire [6:0] pa_map = fr_mode ? (pa_double ? {2'b11, pa_fd} : {2'b01, pa_fd})
                    : pa_double ? {2'b11, pa_fd}
                    : pa_fd[0]  ? {2'b10, pa_fd[4:1], 1'b0}
                    :             {2'b01, pa_fd};
wire [6:0] pb_map = fr_mode ? (mtc_double ? {2'b11, mtc_fd} : {2'b01, mtc_fd})
                    : mtc_double ? {2'b11, mtc_fd}
                    : mtc_fd[0]  ? {2'b10, mtc_fd[4:1], 1'b0}
                    :             {2'b01, mtc_fd};
wire [6:0] pc_map = fr_mode ? (load_double ? {2'b11, load_fs} : {2'b01, load_fs})
                    : load_double ? {2'b11, load_fs}
                    : load_fs[0]  ? {2'b10, load_fs[4:1], 1'b0}
                    :             {2'b01, load_fs};

assign rd_a_raw   = ma[4:0];    assign rd_a_lanes = ma[6:5];
assign rd_b_raw   = mb[4:0];    assign rd_b_lanes = mb[6:5];
assign rd_m_raw   = mm[4:0];    assign rd_m_lanes = mm[6:5];
assign rd_s_raw   = ms[4:0];    assign rd_s_lanes = ms[6:5];

wire [63:0] r1, r2, r3;

wire [4:0] a_raddr = fr_mode ? rf_fs : {rf_fs[4:1], 1'b0};
wire [4:0] b_raddr = fr_mode ? rf_ft : {rf_ft[4:1], 1'b0};
wire [4:0] m_raddr = fr_mode ? rf_fs : {rf_fs[4:1], 1'b0};
wire [4:0] s_raddr = fr_mode ? rf_ft : {rf_ft[4:1], 1'b0};

wire [4:0] ra1_sel = rf_read_store ? s_raddr : a_raddr;

wire [1:0] pa_lane = pa_map[6:5];
wire [1:0] pb_lane = pb_map[6:5];
wire [1:0] pc_lane = pc_map[6:5];
wire [63:0] pa_wdata_r = (pa_lane == 2'b10) ? {pa_wdata[31:0], pa_wdata[63:32]} : pa_wdata;
wire [63:0] pb_wdata_r = (pb_lane == 2'b10) ? {mtc_wdata[31:0], mtc_wdata[63:32]} : mtc_wdata;
wire [63:0] pc_wdata_r = (pc_lane == 2'b10) ? {load_wdata[31:0], load_wdata[63:32]} : load_wdata;

fpu_fprfile u_fprfile (
    .clk       (clk),
    .rst_n     (rst_n),
    .ra1       (ra1_sel),
    .ra2       (b_raddr),
    .ra3       (m_raddr),
    .rd1       (r1),
    .rd2       (r2),
    .rd3       (r3),
    .pa_wen    (pa_wen),
    .pa_wbe    (pa_lane),
    .pa_waddr  (pa_map[4:0]),
    .pa_wdata  (pa_wdata_r),
    .pb_wen    (mtc_wen),
    .pb_wbe    (pb_lane),
    .pb_waddr  (pb_map[4:0]),
    .pb_wdata  (pb_wdata_r),
    .pc_wen    (load_wen),
    .pc_wbe    (pc_lane),
    .pc_waddr  (pc_map[4:0]),
    .pc_wdata  (pc_wdata_r)
);

wire [63:0] val_a = rf_a_double ? r1
                    : (ma[6] ? {32'h0, r1[63:32]} : {32'h0, r1[31:0]});
wire [63:0] val_b = rf_b_double ? r2
                    : (mb[6] ? {32'h0, r2[63:32]} : {32'h0, r2[31:0]});
wire [63:0] val_m = rf_mov_double ? r3
                    : (mm[6] ? {{32{r3[63]}}, r3[63:32]} : {{32{r3[31]}}, r3[31:0]});

assign op_a     = rf_read_a ? val_a : 64'd0;
assign op_b     = rf_read_b ? val_b : 64'd0;
assign mov_data = rf_read_mov ? val_m : 64'd0;
assign store_data_rf = rf_read_store ? rf_store_double ? r1
                       : (ms[6] ? {32'h0, r1[63:32]} : {32'h0, r1[31:0]}) : 64'd0;

endmodule
