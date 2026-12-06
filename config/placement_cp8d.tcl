# =============================================================================
# Timing-Driven Placement Script — PicoRISC-8 — SCL 0.8um CMOS
# =============================================================================

set proj_dir "/labroot/OpenLane/Pico_RISC8"
set pdk_dir "$::env(PDK_ROOT)/$::env(PDK)"

read_liberty "$proj_dir/config/cp8d_core_typ.lib"
read_lef "$pdk_dir/libs.tech/openlane/digital_cp8d/lef/tech_cp8d.lef"
read_lef "$pdk_dir/libs.ref/digital_cp8d/lef/core_cp8d.lef"
read_lef "$pdk_dir/libs.ref/digital_cp8d/lef/pads_cp8d.lef"
read_lef "$pdk_dir/libs.ref/digital_cp8d/lef/corner_cp8d.lef"

read_def "$proj_dir/4_floorplan/pico_risc8_pdn.def"

set_thread_count 4
set_cmd_units -time ns -capacitance pF -resistance kOhm -voltage V -current mA
read_sdc "$proj_dir/config/pico_risc8.sdc"

set_wire_rc -signal -resistance 3.5e-5 -capacitance 6.2e-5
set_wire_rc -clock  -resistance 3.5e-5 -capacitance 6.2e-5

set_placement_padding -global -left 1 -right 1

global_placement \
    -density 0.08 \
    -pad_left 1 \
    -pad_right 1 \
    -timing_driven \
    -routability_driven \
    -keep_resize_below_overflow 0.0

detailed_placement
optimize_mirroring
detailed_placement
check_placement -verbose

write_def "$proj_dir/5_placement/pico_risc8_pl.def"
write_db  "$proj_dir/5_placement/pico_risc8_pl.odb"
puts "\[STAGE 4 DONE\]: Placement -> $proj_dir/5_placement/pico_risc8_pl.def"
