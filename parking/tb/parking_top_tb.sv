// ============================================================================
// Testbench: parking_top_tb
// Description: Self-checking testbench for the Smart Parking System.
//              Uses simulation parameters:
//                DEBOUNCE_LIMIT   = 3
//                GATE_OPEN_CYCLES = 40
//                REFRESH_CYCLES   = 4
//              Verifies all 8 required scenarios with timeouts and checks
//              7-segment patterns only when the matching anode is active.
// ============================================================================

`timescale 1ns / 1ps

module parking_top_tb;

    // Simulation parameters (scaled down for fast verification)
    localparam int DEBOUNCE_LIMIT   = 3;
    localparam int GATE_OPEN_CYCLES = 40;
    localparam int REFRESH_CYCLES   = 4;
    localparam int CLK_PERIOD_NS    = 10;  // 100 MHz

    // Active-low 7-segment patterns: {g, f, e, d, c, b, a}
    localparam logic [6:0] SEG_0    = 7'b100_0000;
    localparam logic [6:0] SEG_1    = 7'b111_1001;
    localparam logic [6:0] SEG_2    = 7'b010_0100;
    localparam logic [6:0] SEG_3    = 7'b011_0000;
    localparam logic [6:0] SEG_4    = 7'b001_1001;
    localparam logic [6:0] SEG_DASH = 7'b011_1111;

    // Active-low anode masks
    localparam logic [7:0] AN0_ACTIVE = 8'b1111_1110;
    localparam logic [7:0] AN4_ACTIVE = 8'b1110_1111;

    // FSM state encodings (match parking_fsm.sv)
    localparam logic [1:0] ST_IDLE       = 2'b00;
    localparam logic [1:0] ST_OPEN_ENTRY = 2'b01;
    localparam logic [1:0] ST_OPEN_EXIT  = 2'b10;
    localparam logic [1:0] ST_FULL       = 2'b11;

    // DUT signals
    logic       clk;
    logic       rst;
    logic       btn_entry;
    logic       btn_exit;
    logic [3:0] sw_slot;
    logic [3:0] led_slot;
    logic       led_gate;
    logic       led_full;
    logic [6:0] seg;
    logic [7:0] an;

    // Pass/Fail counters
    int pass_count = 0;
    int fail_count = 0;
    int invalid_an_count = 0;

    // Instantiate DUT with simulation parameters
    parking_top #(
        .DEBOUNCE_LIMIT   (DEBOUNCE_LIMIT),
        .GATE_OPEN_CYCLES (GATE_OPEN_CYCLES),
        .REFRESH_CYCLES   (REFRESH_CYCLES)
    ) dut (
        .clk       (clk),
        .rst       (rst),
        .btn_entry (btn_entry),
        .btn_exit  (btn_exit),
        .sw_slot   (sw_slot),
        .led_slot  (led_slot),
        .led_gate  (led_gate),
        .led_full  (led_full),
        .seg       (seg),
        .an        (an)
    );

    // 100 MHz clock generation
    initial clk = 1'b0;
    always #(CLK_PERIOD_NS / 2) clk = ~clk;

    // Safety check: only AN0 or AN4 should ever be active after reset
    always @(posedge clk) begin
        if (!rst) begin
            if (an !== AN0_ACTIVE && an !== AN4_ACTIVE) begin
                invalid_an_count++;
                $display("ERROR [%0t]: Unexpected anode mask an=%b", $time, an);
            end
        end
    end

    // Helper: record test result
    task automatic report_test(input int num, input string name, input logic ok, input string detail);
        if (ok) begin
            pass_count++;
            $display("PASS Test %0d: %s (%s)", num, name, detail);
        end else begin
            fail_count++;
            $display("FAIL Test %0d: %s (%s)", num, name, detail);
        end
    endtask

    // Helper: wait N rising clock edges
    task automatic wait_cycles(input int n);
        repeat (n) @(posedge clk);
    endtask

    // Helper: wait for a condition (via polling) or timeout
    task automatic wait_for_sw_clean(input logic [3:0] expected, input int max_cycles, output logic timed_out);
        int c;
        timed_out = 1'b1;
        for (c = 0; c < max_cycles; c++) begin
            @(posedge clk);
            #1;
            if (led_slot === expected) begin
                timed_out = 1'b0;
                break;
            end
        end
    endtask

    // Helper: wait for gate signal to match target level with timeout
    task automatic wait_for_gate(input logic target, input int max_cycles, output int cycles_waited, output logic timed_out);
        int c;
        timed_out     = 1'b1;
        cycles_waited = 0;
        for (c = 1; c <= max_cycles; c++) begin
            @(posedge clk);
            #1;
            cycles_waited = c;
            if (led_gate === target) begin
                timed_out = 1'b0;
                break;
            end
        end
    endtask

    // Helper: wait until a specific anode (AN0 or AN4) is active, then sample seg
    task automatic sample_digit(
        input  logic [7:0] target_an,
        input  int         max_cycles,
        output logic [6:0] captured_seg,
        output logic       timed_out
    );
        int c;
        timed_out    = 1'b1;
        captured_seg = 7'b111_1111;
        for (c = 0; c < max_cycles; c++) begin
            @(posedge clk);
            #1;
            if (an === target_an) begin
                captured_seg = seg;
                timed_out    = 1'b0;
                break;
            end
        end
    endtask

    // Helper: check both AN4 (free_count) and AN0 (first_free / dash)
    task automatic check_display(
        input  logic [6:0] exp_an4_seg,
        input  logic [6:0] exp_an0_seg,
        output logic       ok,
        output string      info
    );
        logic [6:0] got_an4, got_an0;
        logic       to4, to0;
        int         max_wait;
        max_wait = (REFRESH_CYCLES * 4) + 2;

        sample_digit(AN4_ACTIVE, max_wait, got_an4, to4);
        sample_digit(AN0_ACTIVE, max_wait, got_an0, to0);

        ok = (!to4 && !to0 && (got_an4 === exp_an4_seg) && (got_an0 === exp_an0_seg));
        info = $sformatf("AN4=%b (exp %b), AN0=%b (exp %b)", got_an4, exp_an4_seg, got_an0, exp_an0_seg);
    endtask

    // Main test sequence
    initial begin
        logic       ok, to, to_open, to_close;
        logic       disp_ok, pulse_seen_while_open;
        logic [1:0] observed_state;
        int         c_open, c_close, total_open_cycles, i;
        string      disp_info;

        // Initialize inputs
        rst       = 1'b1;
        btn_entry = 1'b0;
        btn_exit  = 1'b0;
        sw_slot   = 4'b0000;

        $display("============================================================");
        $display("  Smart Parking System - Self-Checking Testbench");
        $display("  DEBOUNCE=%0d, GATE_OPEN=%0d, REFRESH=%0d",
                 DEBOUNCE_LIMIT, GATE_OPEN_CYCLES, REFRESH_CYCLES);
        $display("============================================================");

        // --------------------------------------------------------------------
        // Test 1: Reset - gate closed, 4 free, first free = 1
        // --------------------------------------------------------------------
        wait_cycles(5);
        @(negedge clk);
        rst = 1'b0;
        #1;

        check_display(SEG_4, SEG_1, disp_ok, disp_info);
        ok = (led_gate === 1'b0) &&
             (led_full === 1'b0) &&
             (led_slot === 4'b0000) &&
             (dut.u_parking_fsm.state === ST_IDLE) &&
             disp_ok;
        report_test(1, "Reset (gate closed, 4 free, first free = 1)", ok,
                    $sformatf("gate=%b, full=%b, state=%b, %s",
                              led_gate, led_full, dut.u_parking_fsm.state, disp_info));

        // --------------------------------------------------------------------
        // Test 2: Entry with empty lot - gate opens, then closes by itself
        // --------------------------------------------------------------------
        // Drive entry button with short bounce before settling high
        @(negedge clk); btn_entry = 1'b1;
        wait_cycles(1);
        @(negedge clk); btn_entry = 1'b0;
        wait_cycles(1);
        @(negedge clk); btn_entry = 1'b1;

        wait_for_gate(1'b1, 20, c_open, to_open);
        observed_state = dut.u_parking_fsm.state;

        // Release button after gate opens
        @(negedge clk); btn_entry = 1'b0;

        // Count how many cycles gate stays open until it closes automatically
        wait_for_gate(1'b0, GATE_OPEN_CYCLES + 20, c_close, to_close);

        ok = (!to_open) && (!to_close) &&
             (observed_state === ST_OPEN_ENTRY) &&
             (dut.u_parking_fsm.state === ST_IDLE) &&
             (c_close == GATE_OPEN_CYCLES);
        report_test(2, "Entry with empty lot (auto-close)", ok,
                    $sformatf("open_state=%b, open_cycles=%0d (exp %0d), final_state=%b",
                              observed_state, c_close, GATE_OPEN_CYCLES, dut.u_parking_fsm.state));

        // Wait for button debounce back to 0
        wait_cycles(DEBOUNCE_LIMIT + 4);

        // --------------------------------------------------------------------
        // Test 3: Occupy slot 1 - free = 3, first free = 2
        // --------------------------------------------------------------------
        @(negedge clk); sw_slot = 4'b0001;
        wait_for_sw_clean(4'b0001, 20, to);
        check_display(SEG_3, SEG_2, disp_ok, disp_info);
        ok = (!to) && (led_full === 1'b0) && (led_gate === 1'b0) && disp_ok;
        report_test(3, "Occupy slot 1 (free=3, first_free=2)", ok,
                    $sformatf("led_slot=%b, full=%b, %s", led_slot, led_full, disp_info));

        // --------------------------------------------------------------------
        // Test 4: Occupy slots 1 and 3 - free = 2, first free = 2
        // --------------------------------------------------------------------
        @(negedge clk); sw_slot = 4'b0101;
        wait_for_sw_clean(4'b0101, 20, to);
        check_display(SEG_2, SEG_2, disp_ok, disp_info);
        ok = (!to) && (led_full === 1'b0) && (led_gate === 1'b0) && disp_ok;
        report_test(4, "Occupy slots 1 and 3 (free=2, first_free=2)", ok,
                    $sformatf("led_slot=%b, full=%b, %s", led_slot, led_full, disp_info));

        // --------------------------------------------------------------------
        // Test 5: Occupy all - led_full=1, dash shown, entry ignored
        // --------------------------------------------------------------------
        @(negedge clk); sw_slot = 4'b1111;
        wait_for_sw_clean(4'b1111, 20, to);
        wait_cycles(2);  // allow FSM to move IDLE -> FULL
        #1;
        check_display(SEG_0, SEG_DASH, disp_ok, disp_info);

        // Attempt entry while full
        @(negedge clk); btn_entry = 1'b1;
        wait_for_gate(1'b1, DEBOUNCE_LIMIT + 15, c_open, to_open);  // should time out (stay 0)
        @(negedge clk); btn_entry = 1'b0;

        ok = (!to) &&
             (led_full === 1'b1) &&
             (dut.u_parking_fsm.state === ST_FULL) &&
             (to_open === 1'b1) &&  // gate stayed closed
             (led_gate === 1'b0) &&
             disp_ok;
        report_test(5, "Occupy all (full=1, dash, entry blocked)", ok,
                    $sformatf("full=%b, state=%b, gate=%b, %s",
                              led_full, dut.u_parking_fsm.state, led_gate, disp_info));

        wait_cycles(DEBOUNCE_LIMIT + 4);

        // --------------------------------------------------------------------
        // Test 6: Exit while full (gate opens), then free one slot (full clears)
        // --------------------------------------------------------------------
        @(negedge clk); btn_exit = 1'b1;
        wait_for_gate(1'b1, 20, c_open, to_open);
        observed_state = dut.u_parking_fsm.state;
        @(negedge clk); btn_exit = 1'b0;

        wait_for_gate(1'b0, GATE_OPEN_CYCLES + 20, c_close, to_close);

        // Free slot 1
        @(negedge clk); sw_slot = 4'b1110;
        wait_for_sw_clean(4'b1110, 20, to);
        wait_cycles(2);
        #1;
        check_display(SEG_1, SEG_1, disp_ok, disp_info);

        ok = (!to_open) && (!to_close) && (!to) &&
             (observed_state === ST_OPEN_EXIT) &&
             (led_full === 1'b0) &&
             (dut.u_parking_fsm.state === ST_IDLE) &&
             disp_ok;
        report_test(6, "Exit while full then free one slot", ok,
                    $sformatf("exit_state=%b, full_after=%b, final_state=%b, %s",
                              observed_state, led_full, dut.u_parking_fsm.state, disp_info));

        wait_cycles(DEBOUNCE_LIMIT + 4);

        // --------------------------------------------------------------------
        // Test 7: Entry pressed while gate is open - timer does not restart
        // --------------------------------------------------------------------
        // Clear all slots first for a clean IDLE state
        @(negedge clk); sw_slot = 4'b0000;
        wait_for_sw_clean(4'b0000, 20, to);
        wait_cycles(2);

        // Open gate via entry
        @(negedge clk); btn_entry = 1'b1;
        wait_for_gate(1'b1, 20, c_open, to_open);
        // Right now led_gate has been 1 for 1 clock cycle (#1 after first posedge)
        total_open_cycles     = 1;
        pulse_seen_while_open = 1'b0;

        // Release entry button so it debounces back to 0
        @(negedge clk); btn_entry = 1'b0;
        for (i = 0; i < (DEBOUNCE_LIMIT + 4); i++) begin
            @(posedge clk);
            #1;
            if (led_gate) total_open_cycles++;
        end

        // Press entry again while gate is STILL open
        @(negedge clk); btn_entry = 1'b1;
        for (i = 0; i < (DEBOUNCE_LIMIT + 5); i++) begin
            @(posedge clk);
            #1;
            if (dut.entry_pulse && led_gate) pulse_seen_while_open = 1'b1;
            if (led_gate) total_open_cycles++;
        end
        @(negedge clk); btn_entry = 1'b0;

        // Wait for remaining open time until gate closes (timeout generous enough to detect restart)
        wait_for_gate(1'b0, GATE_OPEN_CYCLES + 20, c_close, to_close);
        total_open_cycles = total_open_cycles + (c_close - 1);

        ok = (!to_open) && (!to_close) &&
             pulse_seen_while_open &&
             (total_open_cycles == GATE_OPEN_CYCLES);
        report_test(7, "Entry while gate open (timer does not restart)", ok,
                    $sformatf("pulse_during_open=%b, total_open=%0d (exp %0d)",
                              pulse_seen_while_open, total_open_cycles, GATE_OPEN_CYCLES));

        wait_cycles(DEBOUNCE_LIMIT + 4);

        // --------------------------------------------------------------------
        // Test 8: Entry and exit pressed together -> FSM goes to OPEN_EXIT
        // --------------------------------------------------------------------
        @(negedge clk);
        btn_entry = 1'b1;
        btn_exit  = 1'b1;

        wait_for_gate(1'b1, 20, c_open, to_open);
        observed_state = dut.u_parking_fsm.state;

        @(negedge clk);
        btn_entry = 1'b0;
        btn_exit  = 1'b0;

        wait_for_gate(1'b0, GATE_OPEN_CYCLES + 20, c_close, to_close);

        ok = (!to_open) && (!to_close) && (observed_state === ST_OPEN_EXIT);
        report_test(8, "Simultaneous entry and exit -> OPEN_EXIT", ok,
                    $sformatf("state=%b (exp %b OPEN_EXIT)", observed_state, ST_OPEN_EXIT));

        // --------------------------------------------------------------------
        // Summary
        // --------------------------------------------------------------------
        $display("============================================================");
        $display("  SUMMARY: %0d PASSED, %0d FAILED, %0d INVALID_AN",
                 pass_count, fail_count, invalid_an_count);
        $display("============================================================");

        if (fail_count == 0 && invalid_an_count == 0) begin
            $display("ALL TESTS PASSED!");
        end else begin
            $display("SOME TESTS FAILED!");
        end

        $finish;
    end

endmodule
