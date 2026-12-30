// soc_uart_parser.sv — displays the SoC UART's serial TX output.
//
// The UART_BAUD output is the 16x baud-rate clock enable (one pulse every
// clk/divisor cycles; a UART bit is 16 such pulses).  The parser:
//   - measures the enable interval from consecutive UART_BAUD pulses and
//     derives the bit time (16 x interval),
//   - on the start-bit falling edge counts 16 enables (the start bit),
//   - then samples the 8 data bits at their centers (every bit time).
// Using the baud clock instead of measuring the TX line avoids the classic
// trap where a character with low early data bits (e.g. 0x48 = 'H') keeps
// the line low past the start bit.  Received bytes are line-buffered;
// every byte is appended to soc_uart.log ($fwrite), and each completed
// line is printed to stdout with $display using a [UART] prefix.

`timescale 1ns / 1ps

module soc_uart_parser (
    input wire clk,
    input wire rst_n,
    input wire uart_txd,
    input wire uart_baud          // 16x baud enable (one pulse per clk/divisor)
);

    // States
    localparam ST_IDLE  = 2'd0,
               ST_START = 2'd1,   // counting the start bit (16 baud pulses)
               ST_DATA  = 2'd2,   // sampling 8 data bits
               ST_STOP  = 2'd3;

    reg [1:0]  st;
    reg [19:0] cnt;        // sample counter (bit time = 432 cycles @ div 27)
    reg [19:0] bit_time;   // clk cycles per bit (16 x baud interval)
    reg [4:0]  baud_tick;  // baud-pulse counter (16 per bit)
    reg [7:0]  rx_byte;    // assembled byte (LSB first)
    reg [2:0]  bit_idx;

    // Line buffer: a true SystemVerilog string so $display("%s") prints
    // exactly the received line (a packed vector would pad with the NUL
    // bytes VCS renders as spaces).
    string     line_s;
    integer    line_len;

    // Optional UART-output-matching pass/fail detection:
    //   +UART_MATCH_PATTERN=<substring>  (+UART_MATCH_IS_FAIL=1)
    // When set, each completed UART line is compared against the pattern
    // and, on the first match, the sim prints a [TB] result line and
    // $finish'es immediately (no need to wait out the timeout budget).
    // This gives the SoC case runner a console-output-based detector
    // (e.g. "VFS: Unable to mount root" = the Linux kernel reached a real
    // root-mount failure) on top of the existing mailbox magic-address
    // detection, which stays untouched when no pattern is given.
    string     uart_match_pattern;
    string     uart_match_is_fail_s;
    integer    uart_match_n;

    integer uart_file;

    // Portable substring match (Verilator does not support the SV
    // string .find() method): returns 1 when ned occurs in hay.
    function automatic integer uart_contains(input string hay, input string ned);
        begin
            uart_contains = 0;
            if (ned.len() == 0) begin
                uart_contains = 1;
            end else begin
                for (int i = 0; i + ned.len() <= hay.len(); i = i + 1) begin
                    if (hay.substr(i, i + ned.len() - 1) == ned) begin
                        uart_contains = 1;
                        break;
                    end
                end
            end
        end
    endfunction

    // ---- bit-time measurement from the baud pulses (16x clock) ----
    reg        prev_baud_q;
    reg [15:0] baud_cnt;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            prev_baud_q <= 1'b0;
            baud_cnt    <= 16'd0;
            bit_time    <= 20'd0;
        end else if (uart_baud) begin
            // The enable pulses are 27 clk cycles apart (divisor 27); the
            // counter accumulates 26 non-pulse cycles, so add 1 to get the
            // true interval, then x16 for the bit time.
            if (prev_baud_q)
                bit_time <= {baud_cnt + 16'd1, 4'b0};   // (interval) x16
            prev_baud_q <= 1'b1;
            baud_cnt    <= 16'd0;
        end else begin
            if (prev_baud_q)
                baud_cnt <= baud_cnt + 16'd1;
        end
    end

    // ---- receiver FSM ----
    initial begin
        st        = ST_IDLE;
        cnt       = 20'd0;
        baud_tick = 5'd0;
        rx_byte   = 8'd0;
        bit_idx   = 3'd0;
        line_s    = "";
        line_len  = 0;
        uart_file = $fopen("soc_uart.log", "w");
        // UART-output-matching detection (optional): +UART_MATCH_PATTERN
        // (runSoC encodes spaces as underscores, decode them back here) and
        // +UART_MATCH_IS_FAIL=1 to invert the polarity.
        uart_match_pattern = "";
        uart_match_is_fail_s = "";
        uart_match_n = 0;
        if (! $value$plusargs("UART_MATCH_PATTERN=%s", uart_match_pattern))
            uart_match_pattern = "";
        else
            begin
                // decode '_' -> ' ' (plusargs cannot contain spaces; each
                // substitution is length-preserving so a forward pass is
                // correct even for consecutive underscores)
                if (uart_match_pattern.len() > 0) begin
                    for (int i = 0; i < uart_match_pattern.len(); i = i + 1)
                        if (uart_match_pattern.substr(i, i) == "_") begin
                            if (i == 0)
                                uart_match_pattern = {" ",
                                                     uart_match_pattern.substr(i+1, uart_match_pattern.len()-1)};
                            else
                                uart_match_pattern = {uart_match_pattern.substr(0, i-1),
                                                     " ",
                                                     uart_match_pattern.substr(i+1, uart_match_pattern.len()-1)};
                        end
                end
            end
        if (! $value$plusargs("UART_MATCH_IS_FAIL=%0d", uart_match_n))
            uart_match_n = 0;
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            st  <= ST_IDLE;
            cnt <= 20'd0;
        end else begin
            case (st)
                ST_IDLE: begin
                    if (!uart_txd) begin        // start bit falling edge
                        st        <= ST_START;
                        baud_tick <= 5'd0;
                    end
                end
                ST_START: begin
                    if (uart_baud) begin
                        baud_tick <= baud_tick + 5'd1;
                        if (baud_tick == 5'd16) begin  // start bit done -> bit 0
                            bit_idx <= 3'd0;
                            cnt     <= {1'b0, bit_time[19:1]};  // to bit-0 center
                            st      <= ST_DATA;
                        end
                    end
                end
                ST_DATA: begin
                    cnt <= cnt + 20'd1;
                    if (cnt == bit_time) begin  // sample at the bit center
                        rx_byte <= {uart_txd, rx_byte[7:1]};  // LSB first
                        bit_idx <= bit_idx + 3'd1;
                        cnt     <= 20'd0;
                        if (bit_idx == 3'd7)
                            st <= ST_STOP;
                    end
                end
                ST_STOP: begin
                    cnt <= cnt + 20'd1;
                    if (cnt == bit_time) begin
                        print_byte(rx_byte);
                        st <= ST_IDLE;
                    end
                end
                default: st <= ST_IDLE;
            endcase
        end
    end

    // Every received byte is appended to soc_uart.log ($fwrite); a completed
    // line (terminated by '\n' or '\r') is echoed to the console with
    // $display using a [UART] prefix (like the testbench's [TB] messages).
    task print_byte(input [7:0] c);
        begin
            $fwrite(uart_file, "%c", c);       // raw byte stream -> soc_uart.log
            $fflush(uart_file);
            if (c == 8'h0A || c == 8'h0D) begin   // '\n' or '\r'
                if (line_len > 0) begin
                    $display("[UART] %s", line_s);
                    // UART-output-matching detection: on the first completed
                    // console line containing the pass pattern, report and
                    // stop the sim immediately (kernel case: "VFS: Unable
                    // to mount root" = the milestone).  +UART_MATCH_IS_FAIL=1
                    // inverts to report FAIL on the pattern (optional).
                    if (uart_match_pattern.len() > 0 &&
                        uart_contains(line_s, uart_match_pattern)) begin
                        if (uart_match_n) begin
                            $display("[TB] Test FAILED (uart-match)");
                            $finish;
                        end else begin
                            $display("[TB] Test PASSED (uart-match)");
                            $finish;
                        end
                    end
                    line_s   = "";
                    line_len = 0;
                end
            end else if (line_len < 256) begin
                line_s   = {line_s, string'(c)};
                line_len = line_len + 1;
            end
        end
    endtask

    final begin
        if (uart_file != 0 && uart_file != 1)
            $fclose(uart_file);
    end

endmodule
