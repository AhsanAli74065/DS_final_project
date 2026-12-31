// ============================================================================
// Module: parking_top
// Description: Top-level module for the Smart Parking System on the Digilent
//              Nexys A7-100T (xc7a100tcsg324-1, 100 MHz).
//              Connects sync_debounce, slot_encoder, parking_fsm, gate_timer,
//              and seven_seg_driver.
// ============================================================================

`timescale 1ns / 1ps

module parking_top #(
    parameter int DEBOUNCE_LIMIT   = 1_000_000,    // 10 ms at 100 MHz
    parameter int GATE_OPEN_CYCLES = 300_000_000,  // 3 s at 100 MHz
    parameter int REFRESH_CYCLES   = 100_000       // 1 ms per digit at 100 MHz
) (
    input  logic       clk,        // 100 MHz system clock (E3)
    input  logic       rst,        // BTNC, active high synchronous (N17)
    input  logic       btn_entry,  // BTNL, entry button (P17)
    input  logic       btn_exit,   // BTNR, exit button (M17)
    input  logic [3:0] sw_slot,    // SW0-SW3, 1 = occupied (J15, L16, M13, R15)
    output logic [3:0] led_slot,   // LD0-LD3, mirrors clean slot status
    output logic       led_gate,   // LD4, 1 = gate open (R18)
    output logic       led_full,   // LD5, 1 = lot full (V17)
    output logic [6:0] seg,        // CA-CG, active low {g,f,e,d,c,b,a}
    output logic [7:0] an          // AN0-AN7, active low
);

    // Synchronized and debounced signals
    logic [5:0] raw_inputs;
    logic [5:0] clean_levels;
    logic [5:0] rise_pulses;

    logic [3:0] sw_clean;
    logic       entry_pulse;
    logic       exit_pulse;

    // Encoder signals
    logic [2:0] first_free;
    logic [2:0] free_count;
    logic       full;

    // FSM and timer signals
    logic       gate_open;
    logic       state_is_full;
    logic       timer_done;

    // Pack all 6 external inputs: {btn_exit, btn_entry, sw_slot[3:0]}
    assign raw_inputs  = {btn_exit, btn_entry, sw_slot};
    assign sw_clean    = clean_levels[3:0];
    assign entry_pulse = rise_pulses[4];
    assign exit_pulse  = rise_pulses[5];

    // 1. Input synchronizer and debouncer (4 switches + 2 buttons)
    sync_debounce #(
        .WIDTH          (6),
        .DEBOUNCE_LIMIT (DEBOUNCE_LIMIT)
    ) u_sync_debounce (
        .clk         (clk),
        .rst         (rst),
        .raw_in      (raw_inputs),
        .clean_level (clean_levels),
        .rise_pulse  (rise_pulses)
    );

    // 2. Combinational slot priority encoder
    slot_encoder u_slot_encoder (
        .sw_clean   (sw_clean),
        .first_free (first_free),
        .free_count (free_count),
        .full       (full)
    );

    // 3. Gate control FSM
    parking_fsm u_parking_fsm (
        .clk           (clk),
        .rst           (rst),
        .entry_pulse   (entry_pulse),
        .exit_pulse    (exit_pulse),
        .full          (full),
        .timer_done    (timer_done),
        .gate_open     (gate_open),
        .state_is_full (state_is_full)
    );

    // 4. Gate auto-close timer
    gate_timer #(
        .GATE_OPEN_CYCLES (GATE_OPEN_CYCLES)
    ) u_gate_timer (
        .clk    (clk),
        .rst    (rst),
        .enable (gate_open),
        .done   (timer_done)
    );

    // 5. Multiplexed 7-segment display driver
    seven_seg_driver #(
        .REFRESH_CYCLES (REFRESH_CYCLES)
    ) u_seven_seg (
        .clk        (clk),
        .rst        (rst),
        .free_count (free_count),
        .first_free (first_free),
        .full       (full),
        .seg        (seg),
        .an         (an)
    );

    // Status LEDs
    assign led_slot = sw_clean;
    assign led_gate = gate_open;
    assign led_full = full;

endmodule
