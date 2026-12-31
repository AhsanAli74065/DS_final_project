# ============================================================================
# Vivado project creation script: create_project.tcl
# Usage (from parking/vivado/):  vivado -source create_project.tcl
# Target: Digilent Nexys A7-100T (xc7a100tcsg324-1)
# ============================================================================

set proj_name "smart_parking"
set proj_dir  "./proj"
set part_name "xc7a100tcsg324-1"

# Create project (overwrite if it already exists)
create_project -force $proj_name $proj_dir -part $part_name

# Add SystemVerilog RTL source files
add_files -fileset sources_1 [list \
    ../src/sync_debounce.sv \
    ../src/slot_encoder.sv \
    ../src/parking_fsm.sv \
    ../src/gate_timer.sv \
    ../src/seven_seg_driver.sv \
    ../src/parking_top.sv \
]

# Add simulation testbench to sim_1 fileset
add_files -fileset sim_1 [list \
    ../tb/parking_top_tb.sv \
]

# Add XDC constraints
add_files -fileset constrs_1 [list \
    ../constraints/nexys_a7_100t.xdc \
]

# Set top modules and update compile order
set_property top parking_top [current_fileset]
set_property top parking_top_tb [get_filesets sim_1]
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1

# Open elaborated RTL schematic for inspection
synth_design -rtl -rtl_skip_mlo -name rtl_1
show_schematic [get_cells -hier -filter {IS_PRIMITIVE == 0 || PARENT == ""}]

puts "INFO: Project '$proj_name' created for $part_name and elaborated schematic opened."
