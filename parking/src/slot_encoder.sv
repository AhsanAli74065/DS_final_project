// ============================================================================
// Module: slot_encoder
// Description: Combinational priority encoder for the 4 parking slot switches.
//              sw_clean[k] = 1 means slot (k+1) is occupied; 0 means free.
//              Outputs lowest free slot (1-4, or 0 when full), free_count
//              (0-4), and full flag.
// ============================================================================

`timescale 1ns / 1ps

module slot_encoder (
    input  logic [3:0] sw_clean,
    output logic [2:0] first_free,
    output logic [2:0] free_count,
    output logic       full
);

    always_comb begin
        // Default values to prevent latches
        first_free = 3'd0;
        free_count = 3'd0;
        full       = 1'b0;

        // Priority encoder: choose the lowest-numbered free slot
        if (!sw_clean[0]) begin
            first_free = 3'd1;
        end else if (!sw_clean[1]) begin
            first_free = 3'd2;
        end else if (!sw_clean[2]) begin
            first_free = 3'd3;
        end else if (!sw_clean[3]) begin
            first_free = 3'd4;
        end else begin
            first_free = 3'd0;
        end

        // Count how many slots are free (switch = 0)
        free_count = {2'b00, ~sw_clean[0]} +
                     {2'b00, ~sw_clean[1]} +
                     {2'b00, ~sw_clean[2]} +
                     {2'b00, ~sw_clean[3]};

        // Full when all 4 switches are high
        full = &sw_clean;
    end

endmodule
