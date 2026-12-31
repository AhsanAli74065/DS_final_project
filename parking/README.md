# Smart Parking System (SystemVerilog — Nexys A7-100T)

Digital Systems Lab Project targeting the **Digilent Nexys A7-100T** (`xc7a100tcsg324-1`, 100 MHz clock).

## Group Members
- **Fakhar Abbas** — AI-148
- **Moiez Asghar** — AI-172
- **Ahsan Ali** — AI-163

## Folder Structure
```text
parking/
├── src/
│   ├── sync_debounce.sv      # 2-FF synchronizer + debouncer + rising-edge pulse
│   ├── slot_encoder.sv       # Combinational priority encoder & free-slot counter
│   ├── parking_fsm.sv        # Moore FSM (IDLE, OPEN_ENTRY, OPEN_EXIT, FULL)
│   ├── gate_timer.sv         # Cycle counter for gate auto-close
│   ├── seven_seg_driver.sv   # Multiplexed active-low 7-segment display driver
│   └── parking_top.sv        # Top-level module connecting all blocks
├── tb/
│   └── parking_top_tb.sv     # Self-checking testbench (8 tests with timeouts)
├── sim/
│   └── run_questa.do         # QuestaSim compile, wave grouping, and run script
├── vivado/
│   └── create_project.tcl    # Vivado project creation & elaborated schematic script
├── constraints/
│   └── nexys_a7_100t.xdc     # Pin and 100 MHz clock constraints (LVCMOS33)
├── diagrams/
│   ├── block_diagram.drawio  # Top-level block diagram (draw.io XML)
│   └── fsm_diagram.drawio    # Moore FSM state diagram (draw.io XML)
├── README.md
├── viva_qa.md
└── Parking_System_Presentation.pptx
```

## Module Explanations

| Module | Type | Responsibility |
|---|---|---|
| `sync_debounce` | Sequential | Synchronizes all 6 external inputs (`{btn_exit, btn_entry, sw_slot[3:0]}`) with a 2-FF chain (`ASYNC_REG = "TRUE"`), debounces each channel for `DEBOUNCE_LIMIT` stable cycles, and outputs clean levels plus 1-cycle rising-edge pulses. |
| `slot_encoder` | Combinational | Reads `sw_clean[3:0]` (`1` = occupied, `0` = free). Outputs `first_free` (lowest free slot `1`–`4`, or `0` when full), `free_count` (`0`–`4`), and `full` (`&sw_clean`). |
| `parking_fsm` | Sequential + Comb | Moore FSM with states `IDLE` (`2'b00`), `OPEN_ENTRY` (`2'b01`), `OPEN_EXIT` (`2'b10`), `FULL` (`2'b11`). Priority in `IDLE`: `exit_pulse > full > entry_pulse`. In `FULL`: `exit_pulse > !full` (entry ignored). In `OPEN_*`: holds `gate_open = 1` until `timer_done` (button presses ignored). |
| `gate_timer` | Sequential + Comb | Counts clock cycles only while `enable` (`gate_open`) is high. Asserts `done` on the final cycle of `GATE_OPEN_CYCLES` and resets to `0` when disabled or complete. |
| `seven_seg_driver` | Sequential + Comb | Time-multiplexes only two active-low digits every `REFRESH_CYCLES` cycles: `AN4` shows `free_count` (`0`–`4`), `AN0` shows `first_free` (`1`–`4`) or `-` when `full`. All other digits stay off. Segment order is `{g,f,e,d,c,b,a}`. |
| `parking_top` | Structural | Connects all 5 submodules in a single 100 MHz clock domain with synchronous active-high reset (`rst`), and maps `led_slot = sw_clean`, `led_gate = gate_open`, `led_full = full`. |

## Parameters

| Parameter | Hardware Default (100 MHz) | Real Duration | Simulation Value |
|---|---|---|---|
| `DEBOUNCE_LIMIT` | `1_000_000` | 10 ms | `3` |
| `GATE_OPEN_CYCLES` | `300_000_000` | 3 s | `40` |
| `REFRESH_CYCLES` | `100_000` | 1 ms / digit (500 Hz scan) | `4` |

## 7-Segment Active-Low Encoding (`seg = {g,f,e,d,c,b,a}`)

| Character | Binary `seg[6:0]` | Displayed On |
|---|---|---|
| `0` | `1000000` | `AN4` (lot full) |
| `1` | `1111001` | `AN4` / `AN0` |
| `2` | `0100100` | `AN4` / `AN0` |
| `3` | `0110000` | `AN4` / `AN0` |
| `4` | `0011001` | `AN4` / `AN0` |
| `-` (dash) | `0111111` | `AN0` (lot full) |
| OFF | `1111111` | Unused digits (`AN1`–`AN3`, `AN5`–`AN7`) |

## How to Run Simulation in QuestaSim
1. Open **QuestaSim** (or Questa Altera Starter FPGA Edition).
2. In the Transcript window, change directory to `parking/sim/`:
   ```tcl
   cd C:/Users/Moiz/Desktop/final_projec/parking/sim
   ```
3. Run the provided DO script:
   ```tcl
   do run_questa.do
   ```
4. The script creates `work`, compiles all 6 RTL files + `parking_top_tb.sv`, adds grouped waves (`INPUTS`, `SLOTS (ENCODER)`, `FSM`, `TIMER`, `OUTPUTS`), sets `onfinish stop`, runs all 8 tests, and zooms the waveform to fit.
5. **CLI compile check (no GUI):**
   ```powershell
   cd parking\sim
   vlib work
   vlog -sv -work work ..\src\*.sv ..\tb\parking_top_tb.sv
   vsim -c work.parking_top_tb -do "run -all; quit -f"
   ```

## How to Run in Vivado (Elaborated Schematic, Synthesis, Bitstream)
1. Open a terminal in `parking/vivado/` (or use Vivado's Tcl Console and `cd` to `parking/vivado/`):
   ```powershell
   cd parking\vivado
   vivado -source create_project.tcl
   ```
2. `create_project.tcl` creates the `smart_parking` project for `xc7a100tcsg324-1`, adds all RTL files, the testbench, and `constraints/nexys_a7_100t.xdc`, sets `parking_top` as top, and opens the elaborated RTL schematic.
3. To program the Nexys A7-100T board:
   - Run **Synthesis** → **Implementation** → **Generate Bitstream**.
   - Open **Hardware Manager** → **Open Target** → **Auto Connect**.
   - Select **Program Device** and program `smart_parking.bit`.

### Alternate Command-Line Simulation with Vivado `xsim`
```powershell
xvlog -sv ..\src\sync_debounce.sv ..\src\slot_encoder.sv ..\src\parking_fsm.sv ..\src\gate_timer.sv ..\src\seven_seg_driver.sv ..\src\parking_top.sv ..\tb\parking_top_tb.sv
xelab parking_top_tb -debug typical -s parking_sim
xsim parking_sim -runall
```

## Pin Mapping (Digilent Nexys A7-100T, all `LVCMOS33`)

Verified against Digilent's official `Nexys-A7-100T-Master.xdc`.

| Port | Direction | Width | Board Label | FPGA Pin | Notes |
|---|---|---|---|---|---|
| `clk` | Input | 1 | CLK100MHZ | `E3` | 100 MHz clock (10 ns period) |
| `rst` | Input | 1 | BTNC | `N17` | Active-high synchronous reset |
| `btn_entry` | Input | 1 | BTNL | `P17` | Entry gate request |
| `btn_exit` | Input | 1 | BTNR | `M17` | Exit gate request |
| `sw_slot[0]` | Input | 1 | SW0 | `J15` | Slot 1 (`1` = occupied) |
| `sw_slot[1]` | Input | 1 | SW1 | `L16` | Slot 2 (`1` = occupied) |
| `sw_slot[2]` | Input | 1 | SW2 | `M13` | Slot 3 (`1` = occupied) |
| `sw_slot[3]` | Input | 1 | SW3 | `R15` | Slot 4 (`1` = occupied) |
| `led_slot[0]` | Output | 1 | LD0 | `H17` | Mirrors `sw_clean[0]` |
| `led_slot[1]` | Output | 1 | LD1 | `K15` | Mirrors `sw_clean[1]` |
| `led_slot[2]` | Output | 1 | LD2 | `J13` | Mirrors `sw_clean[2]` |
| `led_slot[3]` | Output | 1 | LD3 | `N14` | Mirrors `sw_clean[3]` |
| `led_gate` | Output | 1 | LD4 | `R18` | `1` = gate open |
| `led_full` | Output | 1 | LD5 | `V17` | `1` = all 4 slots occupied |
| `seg[6:0]` | Output | 7 | CG..CA | `L18, T11, P15, K13, K16, R10, T10` | Active-low `{g,f,e,d,c,b,a}` (`seg[0]=CA=T10` ... `seg[6]=CG=L18`) |
| `an[7:0]` | Output | 8 | AN7..AN0 | `U13, K2, T14, P14, J14, T9, J18, J17` | Active-low (`AN4=P14` free count, `AN0=J17` first free / `-`) |

## Self-Checking Testbench Cases
1. **Reset** — gate closed, `4` free on `AN4`, first free `1` on `AN0`, state `IDLE`.
2. **Entry with empty lot** — bounces `btn_entry`, gate enters `OPEN_ENTRY`, stays open exactly `40` cycles, returns to `IDLE`.
3. **Occupy slot 1** (`sw_slot = 4'b0001`) — `free_count = 3`, `first_free = 2`.
4. **Occupy slots 1 and 3** (`sw_slot = 4'b0101`) — `free_count = 2`, `first_free = 2`.
5. **Occupy all** (`sw_slot = 4'b1111`) — `led_full = 1`, `AN4 = 0`, `AN0 = -`, `btn_entry` does not open gate.
6. **Exit while full, then free slot 1** — gate enters `OPEN_EXIT` and closes; setting `sw_slot = 4'b1110` clears `led_full` and returns display to `1` / `1`.
7. **Entry pressed while gate is open** — second `entry_pulse` fires during `OPEN_ENTRY`, gate still closes after exactly `40` total cycles (timer does not restart).
8. **Entry and exit pressed together** — FSM transitions to `OPEN_EXIT` (exit has highest priority).
