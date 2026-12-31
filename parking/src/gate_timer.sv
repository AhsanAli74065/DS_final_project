// ============================================================================
// Module: gate_timer
// Description: Counts clock cycles only while the gate is open (enable = 1).
//              Asserts done on the final cycle of GATE_OPEN_CYCLES and resets
//              whenever the gate closes or done completes.
// ============================================================================

`timescale 1ns / 1ps

module gate_timer #(
    parameter int GATE_OPEN_CYCLES = 300_000_000  // 3 s at 100 MHz
) (
    input  logic clk,
    input  logic rst,
    input  logic enable,
    output logic done
);

    // Minimum counter width for 0 .. GATE_OPEN_CYCLES - 1
    localparam int CNT_W = (GATE_OPEN_CYCLES <= 1) ? 1 : $clog2(GATE_OPEN_CYCLES);

    logic [CNT_W-1:0] cnt;

    // Counter runs only while gate is open
    always_ff @(posedge clk) begin
        if (rst) begin
            cnt <= '0;
        end else if (!enable) begin
            cnt <= '0;
        end else if (cnt == CNT_W'(GATE_OPEN_CYCLES - 1)) begin
            cnt <= '0;
        end else begin
            cnt <= cnt + 1'b1;
        end
    end

    // Assert done during the last active cycle so total open time is exact
    always_comb begin
        done = enable && (cnt == CNT_W'(GATE_OPEN_CYCLES - 1));
    end

endmodule
