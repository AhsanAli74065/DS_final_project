// ============================================================================
// Module: sync_debounce
// Description: 2-FF synchronizer and counter-based debouncer for all inputs
//              (4 slot switches + entry/exit buttons). Outputs debounced
//              levels and 1-cycle rising-edge pulses.
// ============================================================================

`timescale 1ns / 1ps

module sync_debounce #(
    parameter int WIDTH          = 6,
    parameter int DEBOUNCE_LIMIT = 1_000_000  // 10 ms at 100 MHz
) (
    input  logic             clk,
    input  logic             rst,
    input  logic [WIDTH-1:0] raw_in,
    output logic [WIDTH-1:0] clean_level,
    output logic [WIDTH-1:0] rise_pulse
);

    // Minimum counter width to count 0 .. DEBOUNCE_LIMIT - 1
    localparam int CNT_W = (DEBOUNCE_LIMIT <= 1) ? 1 : $clog2(DEBOUNCE_LIMIT);

    // 2-FF synchronizer registers to prevent metastability
    (* ASYNC_REG = "TRUE" *) logic [WIDTH-1:0] sync_ff1;
    (* ASYNC_REG = "TRUE" *) logic [WIDTH-1:0] sync_ff2;

    logic [WIDTH-1:0] prev_level;

    // 2-stage synchronizer for all inputs
    always_ff @(posedge clk) begin
        if (rst) begin
            sync_ff1 <= '0;
            sync_ff2 <= '0;
        end else begin
            sync_ff1 <= raw_in;
            sync_ff2 <= sync_ff1;
        end
    end

    // Independent debounce counter for each input channel
    genvar i;
    generate
        for (i = 0; i < WIDTH; i++) begin : gen_debounce
            logic [CNT_W-1:0] cnt;

            always_ff @(posedge clk) begin
                if (rst) begin
                    cnt            <= '0;
                    clean_level[i] <= 1'b0;
                end else if (sync_ff2[i] == clean_level[i]) begin
                    // Input matches current stable level; clear counter
                    cnt <= '0;
                end else if (cnt == CNT_W'(DEBOUNCE_LIMIT - 1)) begin
                    // Input stayed stable long enough; accept new level
                    cnt            <= '0;
                    clean_level[i] <= sync_ff2[i];
                end else begin
                    cnt <= cnt + 1'b1;
                end
            end
        end
    endgenerate

    // Track previous debounced level for rising-edge pulse detection
    always_ff @(posedge clk) begin
        if (rst) begin
            prev_level <= '0;
        end else begin
            prev_level <= clean_level;
        end
    end

    // 1-cycle pulse on 0 -> 1 transition of each debounced signal
    always_comb begin
        rise_pulse = clean_level & ~prev_level;
    end

endmodule
