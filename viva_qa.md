# Smart Parking System — Viva Questions & Answers

Short, direct answers based strictly on our SystemVerilog implementation in `parking/src/`.

### 1. What FPGA board and clock frequency does this project target?
Digilent **Nexys A7-100T** (`xc7a100tcsg324-1`) with a **100 MHz** onboard clock on pin `E3` (10 ns period).

### 2. Why do we use a single clock domain instead of creating slower divided clocks?
Using one 100 MHz clock with counter enables keeps timing analysis simple, avoids clock skew and CDC (clock domain crossing) bugs, and uses dedicated FPGA global clock routing properly.

### 3. Why does `sync_debounce` have a 2-FF synchronizer before the debouncer?
Switches and push buttons are asynchronous to `clk`. The 2-FF chain (`sync_ff1`, `sync_ff2`, marked `ASYNC_REG = "TRUE"`) greatly reduces the chance of metastability propagating into the debouncer and FSM.

### 4. What does `DEBOUNCE_LIMIT = 1_000_000` represent on hardware?
At 100 MHz (10 ns/cycle), `1_000_000` cycles equals **10 ms**. Mechanical contacts bounce for a few milliseconds, so requiring 10 ms of stability filters out glitches.

### 5. How is the 1-cycle rising-edge pulse generated?
We store the previous debounced level in `prev_level` (a flip-flop) and compute `rise_pulse = clean_level & ~prev_level;` combinationally. It is `1` for exactly one clock cycle on a `0 → 1` transition.

### 6. Why are `entry_pulse` and `exit_pulse` pulses instead of raw button levels?
If someone holds the button down for a second, a level input would look like a continuous press. A 1-cycle pulse triggers the FSM only once per press.

### 7. Is `slot_encoder` sequential or combinational? Why?
Purely combinational (`always_comb`). It has no memory: `first_free`, `free_count`, and `full` depend only on the current `sw_clean[3:0]` value.

### 8. How does `slot_encoder` avoid inferring latches?
It assigns default values (`first_free = 3'd0; free_count = 3'd0; full = 1'b0;`) at the top of `always_comb`, and its `if / else if / else` chain covers every case.

### 9. If slots 1 and 3 are occupied (`sw_clean = 4'b0101`), what are `first_free`, `free_count`, and `full`?
`sw_clean[0]` is `1` (slot 1 occupied) and `sw_clean[1]` is `0` (slot 2 free), so `first_free = 2`, `free_count = 2`, and `full = 0`.

### 10. How is `full` computed in `slot_encoder`?
Using the reduction AND operator: `full = &sw_clean;`. It is `1` only when all four switches are `1`.

### 11. Is `parking_fsm` a Moore or Mealy machine?
A **Moore** machine. Its outputs (`gate_open` and `state_is_full`) depend only on the current `state`, making them glitch-free and easy to explain.

### 12. Name all four states of `parking_fsm` and their encodings.
Defined with `typedef enum logic [1:0]`: `IDLE` (`2'b00`), `OPEN_ENTRY` (`2'b01`), `OPEN_EXIT` (`2'b10`), and `FULL` (`2'b11`).

### 13. What happens if `btn_entry` and `btn_exit` are pressed at the exact same time in `IDLE`?
The FSM goes to `OPEN_EXIT` because `exit_pulse` is checked first in the `if / else if` chain (highest priority). Letting a car leave takes priority over letting another enter.

### 14. What happens if `btn_entry` is pressed while the parking lot is `FULL`?
It is ignored. The `FULL` case only checks `exit_pulse` (→ `OPEN_EXIT`) and `!full` (→ `IDLE`).

### 15. What happens if someone presses `btn_entry` again while the gate is already open?
In `OPEN_ENTRY` and `OPEN_EXIT`, the FSM ignores new button presses and waits only for `timer_done`. Because `gate_open` stays `1`, `gate_timer` keeps counting and does **not** restart.

### 16. How long does the gate stay open on the FPGA board, and what counter width is needed?
`GATE_OPEN_CYCLES = 300_000_000` at 100 MHz equals **3 seconds**. `CNT_W = $clog2(300_000_000) = 29` bits (`2^29 = 536,870,912`).

### 17. Why does `gate_timer` assert `done` on `cnt == GATE_OPEN_CYCLES - 1` instead of `GATE_OPEN_CYCLES`?
Because counting starts at `0`, reaching `GATE_OPEN_CYCLES - 1` is the final active cycle. Asserting `done` combinationally there makes the FSM transition to `IDLE` on the next clock edge, so the gate stays open for **exactly** `GATE_OPEN_CYCLES` cycles (e.g., exactly 40 cycles in simulation).

### 18. Why are the 7-segment display `seg` and `an` signals active-low?
The Nexys A7-100T uses **common-anode** 7-segment displays: driving an anode pin `0` enables that digit, and driving a cathode segment pin `0` lights that segment.

### 19. Which digits are turned on in `seven_seg_driver`, and how fast do they refresh?
Only `AN4` (`free_count`, `0`–`4`) and `AN0` (`first_free`, `1`–`4` or `-` when full) are active; the other 6 digits remain off (`1`). With `REFRESH_CYCLES = 100_000`, each digit is on for 1 ms, giving a 2 ms full scan (**500 Hz**) with no visible flicker.

### 20. What does the bit order `seg = {g,f,e,d,c,b,a}` mean for the dash (`-`) and `0`?
For dash (`-`), only segment `g` (MSB `seg[6]`) is `0`, so `7'b0111111`. For `0`, only segment `g` is `1` (off), so `7'b1000000`.

### 21. Why do we use `always_ff` with `<=` and `always_comb` with `=`?
Non-blocking (`<=`) in `always_ff` models simultaneous flip-flop updates without race conditions. Blocking (`=`) in `always_comb` evaluates combinational equations in order and automatically infers the full sensitivity list.

### 22. Why do simulation and hardware use different parameter values?
Waiting `300_000_000` cycles (3 s) for a single gate open in simulation would take far too long. Overriding `DEBOUNCE_LIMIT=3`, `GATE_OPEN_CYCLES=40`, and `REFRESH_CYCLES=4` tests the exact same RTL logic in under 3 microseconds (`2936 ns` total).

### 23. How does the testbench prevent a failing test from hanging forever?
Every wait helper (`wait_for_sw_clean`, `wait_for_gate`, `sample_digit`) uses a bounded `for` loop with `max_cycles` and returns a `timed_out` flag so failures report `FAIL` cleanly instead of looping infinitely.

### 24. Why is `led_full` driven by `slot_encoder.full` instead of `parking_fsm.state_is_full`?
`slot_encoder.full` directly reflects whether all 4 physical slots are occupied, matching the `-` shown on `AN0`. So even during `OPEN_EXIT`, `led_full` accurately clears the moment a slot is freed.
