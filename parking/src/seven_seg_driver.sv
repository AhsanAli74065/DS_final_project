// ============================================================================
// Module: seven_seg_driver
// Description: Time-multiplexed 7-segment display driver (active-low).
//              AN4 shows free_count (0-4).
//              AN0 shows first_free slot (1-4), or '-' when full.
//              All other digits (AN1-AN3, AN5-AN7) stay off.
//              seg bit order is {g, f, e, d, c, b, a}.
// ============================================================================

`timescale 1ns / 1ps

module seven_seg_driver #(
    parameter int REFRESH_CYCLES = 100_000  // 1 ms per digit at 100 MHz
) (
    input  logic       clk,
    input  logic       rst,
    input  logic [2:0] free_count,
    input  logic [2:0] first_free,
    input  logic       full,
    output logic [6:0] seg,
    output logic [7:0] an
);

    // Segment patterns (active low): {g, f, e, d, c, b, a}
    localparam logic [6:0] SEG_0    = 7'b100_0000;
    localparam logic [6:0] SEG_1    = 7'b111_1001;
    localparam logic [6:0] SEG_2    = 7'b010_0100;
    localparam logic [6:0] SEG_3    = 7'b011_0000;
    localparam logic [6:0] SEG_4    = 7'b001_1001;
    localparam logic [6:0] SEG_DASH = 7'b011_1111;
    localparam logic [6:0] SEG_OFF  = 7'b111_1111;

    // Refresh counter width for 0 .. REFRESH_CYCLES - 1
    localparam int CNT_W = (REFRESH_CYCLES <= 1) ? 1 : $clog2(REFRESH_CYCLES);

    logic [CNT_W-1:0] refresh_cnt;
    logic             digit_sel;   // 0 -> AN0 (first free / dash), 1 -> AN4 (free count)

    // Alternate between AN0 and AN4 every REFRESH_CYCLES clock cycles
    always_ff @(posedge clk) begin
        if (rst) begin
            refresh_cnt <= '0;
            digit_sel   <= 1'b0;
        end else if (refresh_cnt == CNT_W'(REFRESH_CYCLES - 1)) begin
            refresh_cnt <= '0;
            digit_sel   <= ~digit_sel;
        end else begin
            refresh_cnt <= refresh_cnt + 1'b1;
        end
    end

    // Active-low anode selection and digit-to-segment decoding
    logic [2:0] digit_val;
    logic       show_dash;

    always_comb begin
        // Default values to avoid latches
        an        = 8'b1111_1111;
        digit_val = 3'd0;
        show_dash = 1'b0;
        seg       = SEG_OFF;

        if (!digit_sel) begin
            // Enable AN0: lowest free slot (1-4) or dash when full
            an        = 8'b1111_1110;
            digit_val = first_free;
            show_dash = full;
        end else begin
            // Enable AN4: total free slot count (0-4)
            an        = 8'b1110_1111;
            digit_val = free_count;
            show_dash = 1'b0;
        end

        if (show_dash) begin
            seg = SEG_DASH;
        end else begin
            case (digit_val)
                3'd0:    seg = SEG_0;
                3'd1:    seg = SEG_1;
                3'd2:    seg = SEG_2;
                3'd3:    seg = SEG_3;
                3'd4:    seg = SEG_4;
                default: seg = SEG_OFF;
            endcase
        end
    end

endmodule
