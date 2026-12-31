# ============================================================================
# QuestaSim script: run_questa.do
# Usage (from parking/sim/):  do run_questa.do
# ============================================================================

# Recreate work library cleanly
if {[file exists work]} {
    vdel -lib work -all
}
vlib work
vmap work work

# Compile SystemVerilog source files and testbench
vlog -sv -work work \
    ../src/sync_debounce.sv \
    ../src/slot_encoder.sv \
    ../src/parking_fsm.sv \
    ../src/gate_timer.sv \
    ../src/seven_seg_driver.sv \
    ../src/parking_top.sv \
    ../tb/parking_top_tb.sv

# Launch simulation with full visibility for waveform inspection
vsim -voptargs=+acc work.parking_top_tb

# Keep simulation open after $finish so waveforms can be inspected
onfinish stop

# ---- Grouped Waveforms ----
add wave -divider "INPUTS"
add wave -radix binary /parking_top_tb/clk
add wave -radix binary /parking_top_tb/rst
add wave -radix binary /parking_top_tb/btn_entry
add wave -radix binary /parking_top_tb/btn_exit
add wave -radix binary /parking_top_tb/sw_slot

add wave -divider "SLOTS (ENCODER)"
add wave -radix binary   /parking_top_tb/dut/sw_clean
add wave -radix unsigned /parking_top_tb/dut/free_count
add wave -radix unsigned /parking_top_tb/dut/first_free
add wave -radix binary   /parking_top_tb/dut/full

add wave -divider "FSM"
add wave -radix binary   /parking_top_tb/dut/entry_pulse
add wave -radix binary   /parking_top_tb/dut/exit_pulse
add wave                 /parking_top_tb/dut/u_parking_fsm/state
add wave                 /parking_top_tb/dut/u_parking_fsm/next_state
add wave -radix binary   /parking_top_tb/dut/gate_open
add wave -radix binary   /parking_top_tb/dut/state_is_full

add wave -divider "TIMER"
add wave -radix binary   /parking_top_tb/dut/u_gate_timer/enable
add wave -radix unsigned /parking_top_tb/dut/u_gate_timer/cnt
add wave -radix binary   /parking_top_tb/dut/timer_done

add wave -divider "OUTPUTS"
add wave -radix binary /parking_top_tb/led_slot
add wave -radix binary /parking_top_tb/led_gate
add wave -radix binary /parking_top_tb/led_full
add wave -radix binary /parking_top_tb/an
add wave -radix binary /parking_top_tb/seg

# Run testbench to completion and zoom waveform to fit
run -all
wave zoom full
