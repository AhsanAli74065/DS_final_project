// ============================================================================
// Module: parking_fsm
// Description: Moore FSM controlling the parking barrier gate.
//              States: IDLE, OPEN_ENTRY, OPEN_EXIT, FULL.
//              Priority in IDLE: exit_pulse > full > entry_pulse.
//              In FULL: exit_pulse > !full; entry_pulse is ignored.
//              In OPEN_ENTRY/OPEN_EXIT: hold gate open until timer_done.
// ============================================================================

`timescale 1ns / 1ps

module parking_fsm (
    input  logic clk,
    input  logic rst,
    input  logic entry_pulse,
    input  logic exit_pulse,
    input  logic full,
    input  logic timer_done,
    output logic gate_open,
    output logic state_is_full
);

    typedef enum logic [1:0] {
        IDLE       = 2'b00,
        OPEN_ENTRY = 2'b01,
        OPEN_EXIT  = 2'b10,
        FULL       = 2'b11
    } state_t;

    state_t state, next_state;

    // State register (synchronous active-high reset)
    always_ff @(posedge clk) begin
        if (rst) begin
            state <= IDLE;
        end else begin
            state <= next_state;
        end
    end

    // Next-state combinational logic
    always_comb begin
        next_state = state;  // Default: stay in current state

        case (state)
            IDLE: begin
                if (exit_pulse) begin
                    next_state = OPEN_EXIT;   // Highest priority
                end else if (full) begin
                    next_state = FULL;
                end else if (entry_pulse) begin
                    next_state = OPEN_ENTRY;
                end
            end

            FULL: begin
                if (exit_pulse) begin
                    next_state = OPEN_EXIT;   // Allow cars to leave when full
                end else if (!full) begin
                    next_state = IDLE;        // Return when a slot opens up
                end
                // Entry pulse is intentionally ignored in FULL state
            end

            OPEN_ENTRY: begin
                if (timer_done) begin
                    next_state = IDLE;
                end
                // New button presses are ignored while gate is open
            end

            OPEN_EXIT: begin
                if (timer_done) begin
                    next_state = IDLE;
                end
                // New button presses are ignored while gate is open
            end

            default: begin
                next_state = IDLE;
            end
        endcase
    end

    // Moore outputs depend only on the current state
    always_comb begin
        gate_open     = (state == OPEN_ENTRY) || (state == OPEN_EXIT);
        state_is_full = (state == FULL);
    end

endmodule
