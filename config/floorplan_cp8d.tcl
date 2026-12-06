# =============================================================================
# Floorplan Script — PicoRISC-8 (5x5 mm PadFrame Compatible) — SCL 0.8um CMOS
# =============================================================================

set proj_dir "/labroot/OpenLane/Pico_RISC8"
set pdk_dir "$::env(PDK_ROOT)/$::env(PDK)"

read_liberty "$proj_dir/config/cp8d_core_typ.lib"
read_lef "$pdk_dir/libs.tech/openlane/digital_cp8d/lef/tech_cp8d.lef"
read_lef "$pdk_dir/libs.ref/digital_cp8d/lef/core_cp8d.lef"
read_lef "$pdk_dir/libs.ref/digital_cp8d/lef/pads_cp8d.lef"
read_lef "$pdk_dir/libs.ref/digital_cp8d/lef/corner_cp8d.lef"

read_verilog "$proj_dir/3_synthesis/pico_risc8_sys.v"
link_design pico_risc8

# 3840.0 x 3828.0 um core die centered inside 5000 x 5000 um frame5mmx5mm (dx=580.0, dy=586.0)
# Core 3744.0 x 3726.45 um (960 x 147 CORE sites = 13.95 mm^2 -> ~74 kept alternating rows, fills padframe cavity)
initialize_floorplan \
    -site CORE \
    -die_area  "0 0 3840.0 3828.0" \
    -core_area "46.8 50.7 3790.8 3777.15"

# Remove alternating rows for 2-metal routing channels
set rows [[ord::get_db_block] getRows]
set count 0
foreach row $rows {
    if { [expr {$count % 2}] != 0 } {
        odb::dbRow_destroy $row
    }
    incr count
}
puts "Floorplan: Alternating rows removed."

make_tracks metal1 -x_offset 0    -x_pitch 3.7 -y_offset 0 -y_pitch 3.7
make_tracks metal2 -x_offset 1.95 -x_pitch 3.9 -y_offset 0 -y_pitch 3.9

set_io_pin_constraint \
    -pin_names {clk rst_n mode_slow step_btn ext_rom_en inst_in[0] inst_in[1] inst_in[2] inst_in[3] inst_in[4] inst_in[5]} \
    -region left:*
set_io_pin_constraint \
    -pin_names {inst_in[6] inst_in[7] inst_in[8] inst_in[9] inst_in[10] inst_in[11] gpio_in[0] gpio_in[1] gpio_in[2] gpio_in[3] flag_z} \
    -region bottom:*
set_io_pin_constraint \
    -pin_names {pc_addr[0] pc_addr[1] pc_addr[2] pc_addr[3] pc_addr[4] pc_addr[5] flag_c gpio_out[4] gpio_out[5] gpio_out[6] gpio_out[7]} \
    -region top:*
set_io_pin_constraint \
    -pin_names {gpio_out[0] gpio_out[1] gpio_out[2] gpio_out[3] seg_out[0] seg_out[1] seg_out[2] seg_out[3] seg_out[4] seg_out[5] seg_out[6]} \
    -region right:*

place_pins \
    -hor_layers {metal1} \
    -ver_layers {metal2} \
    -corner_avoidance 450 \
    -min_distance 180

write_def "$proj_dir/4_floorplan/pico_risc8.def"
puts "\[STAGE 2 DONE\]: Floorplan -> $proj_dir/4_floorplan/pico_risc8.def"
