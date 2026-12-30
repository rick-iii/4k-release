// ============================================================================
// RICK-III 4k Processor Release
// RELEASE   : 0.1 (Pre-release)
// SOURCE    : rtl/core/cp0.v
// ============================================================================
`timescale 1ns / 1ps

module cp0 (
    input  wire                     clk,
    input  wire                     rst_n,

    input  wire [5:0]               int_hw,
    input  wire                     endian,

    input  wire                     pipe_eret_tc,
    input  wire                     pipe_eret_ex,

    input  wire                     pipe_ll_tc,

    input  wire [63:0]              pipe_lladdr_tc,

    input  wire                     pipe_sc_tc,

    input  wire                     pipe_tlbr_tc,
    input  wire                     pipe_tlbp_tc,

    input  wire [63:0]              tlb_read_entryhi,
    input  wire [63:0]              tlb_read_entrylo0,
    input  wire [63:0]              tlb_read_entrylo1,
    input  wire [11:0]              tlb_read_pagemask,

    input  wire                     tlb_probe_hit,
    input  wire [5:0]               tlb_probe_index,

    input  wire                     pipe_cp0_wr_tc,
    input  wire                     pipe_cp0_rd_rf,
    input  wire [4:0]               pipe_cp0_addr_rf,
    input  wire [4:0]               pipe_cp0_waddr_tc,
    input  wire [63:0]              pipe_cp0_wdata_tc,

    input  wire                     pipe_cp0_fwd_wr_tc,
    input  wire                     pipe_cp0_fwd_wr_ds,
    input  wire                     pipe_cp0_fwd_wr_df,
    input  wire                     pipe_cp0_fwd_wr_ex,
    input  wire [4:0]               pipe_cp0_fwd_addr_tc,
    input  wire [4:0]               pipe_cp0_fwd_addr_ds,
    input  wire [4:0]               pipe_cp0_fwd_addr_df,
    input  wire [4:0]               pipe_cp0_fwd_addr_ex,
    input  wire [63:0]              pipe_cp0_fwd_data_tc,
    input  wire [63:0]              pipe_cp0_fwd_data_ds,
    input  wire [63:0]              pipe_cp0_fwd_data_df,
    input  wire [63:0]              pipe_cp0_fwd_data_ex,
    input  wire                     pipe_exc_rf,
    input  wire [4:0]               pipe_exc_code_rf,
    input  wire [63:0]              pipe_badvaddr_rf,
    input  wire                     pipe_badvaddr_we_rf,
    input  wire [63:0]              pipe_epc_rf,
    input  wire [31:0]              pipe_instr_rf,
    input  wire                     pipe_bd_rf,
    input  wire [1:0]               pipe_cop_num_rf,

    output wire [63:0]              cp0_epc_rf,
    output wire [63:0]              cp0_error_epc_rf,
    output wire [31:0]              cp0_status_rf,
    output wire [31:0]              cp0_cause_rf,
    output wire [63:0]              cp0_badvaddr_rf,
    output wire [31:0]              cp0_config_rf,
    output wire [2:0]               cp0_config_k0_rf,
    output wire                     cp0_config_be_rf,
    output wire [31:0]              cp0_prid_rf,
    output wire [11:0]              cp0_pagemask_out,

    output wire [63:0]              cp0_entryhi_rf,
    output wire [63:0]              cp0_entrylo0_rf,
    output wire [63:0]              cp0_entrylo1_rf,
    output wire [31:0]              cp0_index_rf,
    output wire [5:0]               cp0_random_rf,
    output wire [63:0]              cp0_entryhi_wr,
    output wire [63:0]              cp0_entrylo0_wr,
    output wire [63:0]              cp0_entrylo1_wr,

    output wire [63:0]              cp0_watchlo_rf,
    output wire [31:0]              cp0_watchhi_rf,
    output wire [63:0]              cp0_rdata_rf,

    output wire                     cp0_ll_bit,

    output wire [63:0]              cp0_taglo_rf,

    input  wire                     cp0_cacheop_ldtag,
    input  wire                     ctrl_cache_is_d_df,
    input  wire [63:0]              icache_cacheop_taglo_rd,
    input  wire [63:0]              dcache_cacheop_taglo_rd,

    output wire                     cp0_int_pending
);

reg [63:0] cp0_epc_reg;
reg [63:0] cp0_badvaddr_reg;
reg [63:0] cp0_entryhi_reg;
reg [63:0] cp0_entrylo0_reg;
reg [63:0] cp0_entrylo1_reg;
reg [31:0] cp0_index_reg;
reg [63:0] cp0_watchlo_reg;
reg [31:0] cp0_watchhi_reg;

reg [31:0] cp0_status_reg;
reg [31:0] cp0_cause_reg;
reg [1:0]  cp0_cause_sw_reg;
reg [31:0] cp0_config_reg;

reg [5:0]  cp0_random_reg;

reg [5:0]  cp0_wired_reg;

reg [63:0] cp0_context_reg;

reg [63:0] cp0_xcontext_reg;

reg [63:0] cp0_pagemask_reg;

reg [31:0] cp0_count_reg;
reg        cp0_count_phase;

reg [31:0] cp0_compare_reg;

reg        cp0_timer_int_q;

reg [63:0] cp0_lladdr_reg;

reg        cp0_ll_bit_reg;

reg [63:0] cp0_taglo_reg;

reg [63:0] cp0_taghi_reg;

reg [31:0] cp0_ecc_reg;

reg [63:0] cp0_errorepc_reg;

wire [1:0] cp0_cause_ce;
wire cp0_we_status     = pipe_cp0_wr_tc && (pipe_cp0_waddr_tc == 5'd12);
wire cp0_we_cause      = pipe_cp0_wr_tc && (pipe_cp0_waddr_tc == 5'd13);
wire cp0_we_config     = pipe_cp0_wr_tc && (pipe_cp0_waddr_tc == 5'd16);
wire cp0_we_entryhi    = pipe_cp0_wr_tc && (pipe_cp0_waddr_tc == 5'd10);
wire cp0_we_entrylo0   = pipe_cp0_wr_tc && (pipe_cp0_waddr_tc == 5'd2);
wire cp0_we_entrylo1   = pipe_cp0_wr_tc && (pipe_cp0_waddr_tc == 5'd3);
wire cp0_we_index      = pipe_cp0_wr_tc && (pipe_cp0_waddr_tc == 5'd0);
wire cp0_we_watchlo    = pipe_cp0_wr_tc && (pipe_cp0_waddr_tc == 5'd18);
wire cp0_we_watchhi    = pipe_cp0_wr_tc && (pipe_cp0_waddr_tc == 5'd19);
wire cp0_we_wired      = pipe_cp0_wr_tc && (pipe_cp0_waddr_tc == 5'd6);
wire cp0_we_context    = pipe_cp0_wr_tc && (pipe_cp0_waddr_tc == 5'd4);
wire cp0_we_xcontext  = pipe_cp0_wr_tc && (pipe_cp0_waddr_tc == 5'd20);
wire cp0_we_pagemask   = pipe_cp0_wr_tc && (pipe_cp0_waddr_tc == 5'd5);
wire cp0_we_count      = pipe_cp0_wr_tc && (pipe_cp0_waddr_tc == 5'd9);
wire cp0_we_compare   = pipe_cp0_wr_tc && (pipe_cp0_waddr_tc == 5'd11);
wire cp0_we_lladdr     = pipe_cp0_wr_tc && (pipe_cp0_waddr_tc == 5'd17);
wire cp0_we_epc        = pipe_cp0_wr_tc && (pipe_cp0_waddr_tc == 5'd14);
wire cp0_we_taglo      = pipe_cp0_wr_tc && (pipe_cp0_waddr_tc == 5'd28);
wire cp0_we_taghi      = pipe_cp0_wr_tc && (pipe_cp0_waddr_tc == 5'd29);
wire cp0_we_ecc        = pipe_cp0_wr_tc && (pipe_cp0_waddr_tc == 5'd26);
wire cp0_we_errorepc   = pipe_cp0_wr_tc && (pipe_cp0_waddr_tc == 5'd30);

wire cp0_context_tlb_exc = pipe_exc_rf &&
                           ((pipe_exc_code_rf == 5'd1) || (pipe_exc_code_rf == 5'd2) ||
                            (pipe_exc_code_rf == 5'd3));

wire [63:0] cp0_cacheop_ldtag_data =
    ctrl_cache_is_d_df ? dcache_cacheop_taglo_rd : icache_cacheop_taglo_rd;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        cp0_epc_reg        <= 64'd0;
        cp0_badvaddr_reg   <= 64'd0;
        cp0_status_reg     <= 32'h0040_0004;
        cp0_cause_reg      <= 32'd0;
        cp0_cause_sw_reg   <= 2'd0;

        cp0_entryhi_reg    <= 64'd0;
        cp0_entrylo0_reg   <= 64'd0;
        cp0_entrylo1_reg   <= 64'd0;
        cp0_index_reg      <= 32'd0;
        cp0_watchlo_reg    <= 64'd0;
        cp0_watchhi_reg    <= 32'd0;
        cp0_random_reg     <= 6'd47;
        cp0_wired_reg      <= 6'd0;
        cp0_context_reg    <= 64'd0;
        cp0_xcontext_reg   <= 64'd0;
        cp0_pagemask_reg   <= 64'd0;
        cp0_count_reg      <= 32'd0;
        cp0_count_phase    <= 1'b0;
        cp0_compare_reg    <= 32'hFFFFFFFF;
        cp0_timer_int_q    <= 1'b0;
        cp0_lladdr_reg     <= 64'd0;
        cp0_ll_bit_reg     <= 1'b0;
        cp0_taglo_reg      <= 64'd0;
        cp0_taghi_reg      <= 64'd0;
        cp0_ecc_reg        <= 32'd0;
        cp0_errorepc_reg   <= 64'd0;
    end else begin

        if (pipe_tlbr_tc) begin
            cp0_entryhi_reg  <= tlb_read_entryhi;
            cp0_entrylo0_reg <= tlb_read_entrylo0;
            cp0_entrylo1_reg <= tlb_read_entrylo1;

            cp0_pagemask_reg <= {39'd0, tlb_read_pagemask, 13'd0};
        end

        if (pipe_tlbp_tc) begin
            if (tlb_probe_hit)
                cp0_index_reg <= {25'd0, 1'b0, tlb_probe_index};
            else
                cp0_index_reg <= {1'b1, 31'd0};
        end else if (cp0_we_index) begin

            cp0_index_reg    <= pipe_cp0_wdata_tc[31:0] & 32'h8000_003F;
        end

        if (pipe_exc_rf && pipe_badvaddr_we_rf)
                                    cp0_badvaddr_reg <= pipe_badvaddr_rf;

        if (cp0_we_status)     cp0_status_reg   <= pipe_cp0_wdata_tc[31:0] & 32'hFE57_FFFF;
        if (pipe_exc_rf)       cp0_status_reg[1] <= 1'b1;
        else if (pipe_eret_ex) begin

            if (cp0_status_reg[2]) cp0_status_reg[2] <= 1'b0;
            else                   cp0_status_reg[1] <= 1'b0;
        end

        if (pipe_exc_rf) begin

            if (cp0_status_reg[1])
                cp0_cause_reg <=
                    {cp0_cause_reg[31], 1'b0, cp0_cause_ce, 12'd0, {int_hw, cp0_cause_sw_reg}, 1'b0, pipe_exc_code_rf, 2'b00};
            else
                cp0_cause_reg <=
                    {pipe_bd_rf, 1'b0, cp0_cause_ce, 12'd0, {int_hw, cp0_cause_sw_reg}, 1'b0, pipe_exc_code_rf, 2'b00};
        end
        if (cp0_we_cause)      cp0_cause_sw_reg <= pipe_cp0_wdata_tc[9:8];

        if (pipe_exc_rf && !cp0_status_reg[1])
                                   cp0_epc_reg <= pipe_epc_rf;
        else if (cp0_we_epc)       cp0_epc_reg <= pipe_cp0_wdata_tc;

        if (pipe_exc_rf && (pipe_exc_code_rf == 5'd1 || pipe_exc_code_rf == 5'd2 ||
                            pipe_exc_code_rf == 5'd3))

            cp0_entryhi_reg <= {pipe_badvaddr_rf[63:62], pipe_badvaddr_rf[61:13],
                                cp0_entryhi_reg[12:0]} & 64'hC000_03FF_FFFF_E0FF;
        else if (cp0_we_entryhi)    cp0_entryhi_reg  <= pipe_cp0_wdata_tc & 64'hC000_03FF_FFFF_E0FF;

        if (cp0_we_entrylo0)   cp0_entrylo0_reg <= pipe_cp0_wdata_tc & 64'h0000_0000_3FFF_FFFF;
        if (cp0_we_entrylo1)   cp0_entrylo1_reg <= pipe_cp0_wdata_tc & 64'h0000_0000_3FFF_FFFF;
        if (cp0_we_watchlo)    cp0_watchlo_reg  <= pipe_cp0_wdata_tc;
        if (cp0_we_watchhi)    cp0_watchhi_reg  <= pipe_cp0_wdata_tc[31:0];

        if (cp0_we_wired)
            cp0_random_reg <= 6'd47;
        else if (cp0_random_reg <= cp0_wired_reg)
            cp0_random_reg <= 6'd47;
        else
            cp0_random_reg <= cp0_random_reg - 1'b1;

        if (cp0_we_wired)      cp0_wired_reg    <= pipe_cp0_wdata_tc[5:0];

        if (cp0_we_context)    cp0_context_reg[63:23] <= pipe_cp0_wdata_tc[63:23];
        if (cp0_context_tlb_exc) cp0_context_reg[22:4] <= pipe_badvaddr_rf[31:13];

        if (cp0_we_xcontext)   cp0_xcontext_reg[63:33] <= pipe_cp0_wdata_tc[63:33];
        if (cp0_context_tlb_exc) begin
            cp0_xcontext_reg[32:31] <= pipe_badvaddr_rf[63:62];
            cp0_xcontext_reg[30:4]  <= pipe_badvaddr_rf[39:13];
        end

        if (cp0_we_pagemask)   cp0_pagemask_reg <= pipe_cp0_wdata_tc;

        cp0_count_phase <= ~cp0_count_phase;
        if (cp0_we_count)      cp0_count_reg    <= pipe_cp0_wdata_tc[31:0];
        else if (cp0_count_phase)
                               cp0_count_reg    <= cp0_count_reg + 1'b1;

        if (cp0_we_compare) begin
            cp0_compare_reg <= pipe_cp0_wdata_tc[31:0];
            cp0_timer_int_q <= 1'b0;
        end else if (cp0_count_reg == cp0_compare_reg) begin
            cp0_timer_int_q <= 1'b1;
        end

        if (cp0_we_lladdr)     cp0_lladdr_reg   <= pipe_cp0_wdata_tc;
        else if (pipe_ll_tc)   cp0_lladdr_reg   <= {32'd0, pipe_lladdr_tc[35:4]};

        if (pipe_ll_tc)         cp0_ll_bit_reg  <= 1'b1;

        else if (pipe_eret_ex || pipe_eret_tc || pipe_sc_tc) cp0_ll_bit_reg <= 1'b0;

        if (cp0_cacheop_ldtag)   cp0_taglo_reg <= cp0_cacheop_ldtag_data & 64'h0000_0000_FFFF_FFC1;
        else if (cp0_we_taglo)   cp0_taglo_reg    <= pipe_cp0_wdata_tc & 64'h0000_0000_FFFF_FFC1;

        if (cp0_we_taghi)      cp0_taghi_reg    <= pipe_cp0_wdata_tc & 64'h0000_0000_FFFF_FFFF;

        if (cp0_cacheop_ldtag) cp0_ecc_reg      <= 8'd0;
        else if (cp0_we_ecc)   cp0_ecc_reg      <= pipe_cp0_wdata_tc[31:0] & 32'h0000_00FF;

        if (cp0_we_errorepc)   cp0_errorepc_reg <= pipe_cp0_wdata_tc;
    end
end

always @(posedge clk) begin
    if (!rst_n)
        cp0_config_reg <= {14'd0, 1'b1, 1'b0, endian, 1'b0, 1'b0, 1'b0, 3'd1, 3'd1, 1'b1, 1'b1, 1'b0, 3'd2};
    else if (cp0_we_config)

        cp0_config_reg <= {cp0_config_reg[31:6], pipe_cp0_wdata_tc[5:0]};
end

wire [4:0] cp0_exc_code = pipe_exc_code_rf;

wire [7:0] cp0_cause_ip = {cp0_timer_int_q | int_hw[5], int_hw[4:0], cp0_cause_sw_reg};
assign cp0_cause_ce =
    (pipe_exc_code_rf == 5'd11) ? pipe_cop_num_rf : 2'd0;

wire [7:0] cp0_im = cp0_status_reg[15:8];
assign cp0_int_pending = |(cp0_cause_ip & cp0_im) &
                         cp0_status_reg[0] &
                         ~cp0_status_reg[1] &
                         ~cp0_status_reg[2];

assign cp0_epc_rf        = cp0_epc_reg;

assign cp0_error_epc_rf  = cp0_errorepc_reg;

assign cp0_status_rf     = cp0_status_reg;

assign cp0_cause_rf      = {cp0_cause_reg[31:16], cp0_cause_ip, cp0_cause_reg[7:0]};

assign cp0_badvaddr_rf   = cp0_badvaddr_reg;

assign cp0_config_rf     = cp0_config_reg;
assign cp0_config_k0_rf  = cp0_config_reg[2:0];
assign cp0_config_be_rf  = cp0_config_reg[15];

assign cp0_prid_rf       = 32'h00000430;

assign cp0_entryhi_rf    = cp0_entryhi_reg;
assign cp0_entrylo0_rf   = cp0_entrylo0_reg;
assign cp0_entrylo1_rf   = cp0_entrylo1_reg;
assign cp0_index_rf      = cp0_index_reg;
assign cp0_random_rf     = cp0_random_reg;

assign cp0_entryhi_wr  = (pipe_cp0_wr_tc && (pipe_cp0_waddr_tc == 5'd10)) ?
                         (pipe_cp0_wdata_tc & 64'hC000_03FF_FFFF_E0FF) :
                         (cp0_entryhi_reg & 64'hC000_03FF_FFFF_E0FF);

assign cp0_entrylo0_wr = (pipe_cp0_wr_tc && (pipe_cp0_waddr_tc == 5'd2))  ?
                         (pipe_cp0_wdata_tc & 64'h0000_0000_3FFF_FFFF) :
                         (cp0_entrylo0_reg & 64'h0000_0000_3FFF_FFFF);
assign cp0_entrylo1_wr = (pipe_cp0_wr_tc && (pipe_cp0_waddr_tc == 5'd3))  ?
                         (pipe_cp0_wdata_tc & 64'h0000_0000_3FFF_FFFF) :
                         (cp0_entrylo1_reg & 64'h0000_0000_3FFF_FFFF);

assign cp0_watchlo_rf    = cp0_watchlo_reg;
assign cp0_watchhi_rf    = cp0_watchhi_reg;

assign cp0_ll_bit    = cp0_ll_bit_reg;

assign cp0_taglo_rf  = cp0_taglo_reg;

wire [63:0] cp0_rdata_raw =
    (pipe_cp0_rd_rf && (pipe_cp0_addr_rf == 5'd0))  ? {{32{cp0_index_reg[31]}}, cp0_index_reg}     :
    (pipe_cp0_rd_rf && (pipe_cp0_addr_rf == 5'd1))  ? {58'd0, cp0_random_reg} :
    (pipe_cp0_rd_rf && (pipe_cp0_addr_rf == 5'd2))  ? cp0_entrylo0_reg  :
    (pipe_cp0_rd_rf && (pipe_cp0_addr_rf == 5'd3))  ? cp0_entrylo1_reg  :
    (pipe_cp0_rd_rf && (pipe_cp0_addr_rf == 5'd4))  ? cp0_context_reg   :
    (pipe_cp0_rd_rf && (pipe_cp0_addr_rf == 5'd5))  ? {39'd0, cp0_pagemask_reg[24:13], 13'd0} :
    (pipe_cp0_rd_rf && (pipe_cp0_addr_rf == 5'd6))  ? {58'd0, cp0_wired_reg} :
    (pipe_cp0_rd_rf && (pipe_cp0_addr_rf == 5'd8))  ? cp0_badvaddr_reg  :
    (pipe_cp0_rd_rf && (pipe_cp0_addr_rf == 5'd9))  ? {{32{cp0_count_reg[31]}}, cp0_count_reg} :
    (pipe_cp0_rd_rf && (pipe_cp0_addr_rf == 5'd10)) ? cp0_entryhi_reg   :
    (pipe_cp0_rd_rf && (pipe_cp0_addr_rf == 5'd11)) ? {{32{cp0_compare_reg[31]}}, cp0_compare_reg} :
    (pipe_cp0_rd_rf && (pipe_cp0_addr_rf == 5'd12)) ? {{32{cp0_status_reg[31]}}, cp0_status_reg} :
    (pipe_cp0_rd_rf && (pipe_cp0_addr_rf == 5'd13)) ? {{32{cp0_cause_rf[31]}}, cp0_cause_rf}  :
    (pipe_cp0_rd_rf && (pipe_cp0_addr_rf == 5'd14)) ? cp0_epc_reg       :
    (pipe_cp0_rd_rf && (pipe_cp0_addr_rf == 5'd15)) ? {{32{cp0_prid_rf[31]}}, cp0_prid_rf}   :
    (pipe_cp0_rd_rf && (pipe_cp0_addr_rf == 5'd16)) ? {{32{cp0_config_reg[31]}}, cp0_config_reg} :
    (pipe_cp0_rd_rf && (pipe_cp0_addr_rf == 5'd17)) ? cp0_lladdr_reg    :
    (pipe_cp0_rd_rf && (pipe_cp0_addr_rf == 5'd18)) ? cp0_watchlo_reg   :
    (pipe_cp0_rd_rf && (pipe_cp0_addr_rf == 5'd19)) ? {{32{cp0_watchhi_reg[31]}}, cp0_watchhi_reg} :
    (pipe_cp0_rd_rf && (pipe_cp0_addr_rf == 5'd20)) ? cp0_xcontext_reg  :
    (pipe_cp0_rd_rf && (pipe_cp0_addr_rf == 5'd26)) ? {{32{cp0_ecc_reg[31]}}, cp0_ecc_reg} :
    (pipe_cp0_rd_rf && (pipe_cp0_addr_rf == 5'd27)) ? 64'd0 :
    (pipe_cp0_rd_rf && (pipe_cp0_addr_rf == 5'd28)) ? cp0_taglo_reg     :
    (pipe_cp0_rd_rf && (pipe_cp0_addr_rf == 5'd29)) ? cp0_taghi_reg     :
    (pipe_cp0_rd_rf && (pipe_cp0_addr_rf == 5'd30)) ? cp0_errorepc_reg  :
    64'd0;

wire cp0_fwd_match_tc = pipe_cp0_fwd_wr_tc && (pipe_cp0_fwd_addr_tc == pipe_cp0_addr_rf);
wire cp0_fwd_match_ds = pipe_cp0_fwd_wr_ds && (pipe_cp0_fwd_addr_ds == pipe_cp0_addr_rf);
wire cp0_fwd_match_df = pipe_cp0_fwd_wr_df && (pipe_cp0_fwd_addr_df == pipe_cp0_addr_rf);
wire cp0_fwd_match_ex = pipe_cp0_fwd_wr_ex && (pipe_cp0_fwd_addr_ex == pipe_cp0_addr_rf);

assign cp0_rdata_rf =
    (pipe_cp0_rd_rf && cp0_fwd_match_tc) ? pipe_cp0_fwd_data_tc :
    (pipe_cp0_rd_rf && cp0_fwd_match_ds) ? pipe_cp0_fwd_data_ds :
    (pipe_cp0_rd_rf && cp0_fwd_match_df) ? pipe_cp0_fwd_data_df :
    (pipe_cp0_rd_rf && cp0_fwd_match_ex) ? pipe_cp0_fwd_data_ex :
    cp0_rdata_raw;

assign cp0_pagemask_out = cp0_pagemask_reg[24:13];

endmodule
