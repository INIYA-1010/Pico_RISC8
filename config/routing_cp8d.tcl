# =============================================================================
# Routing Script — PicoRISC-8 — SCL 0.8um CMOS (metal1 + metal2)
# =============================================================================

set proj_dir "/labroot/OpenLane/Pico_RISC8"
set pdk_dir "$::env(PDK_ROOT)/$::env(PDK)"

read_liberty "$proj_dir/config/cp8d_core_typ.lib"
read_lef "$pdk_dir/libs.tech/openlane/digital_cp8d/lef/tech_cp8d.lef"
read_lef "$pdk_dir/libs.ref/digital_cp8d/lef/core_cp8d.lef"
read_lef "$pdk_dir/libs.ref/digital_cp8d/lef/pads_cp8d.lef"
read_lef "$pdk_dir/libs.ref/digital_cp8d/lef/corner_cp8d.lef"

read_def "$proj_dir/6_cts/pico_risc8_plcts.def"

# Block M2_M1 via placement over exact SCL 9.4.1 poly-gap hazard zones (populated per floorplan if needed)
set block [ord::get_db_block]
set via_lyr [[ord::get_db_tech] findLayer "via"]
if {$via_lyr ne "NULL"} {
    foreach vbox {
        {1736200 1629900 1739400 1633500}
        {3027100  109200 3030300  112800}
        { 921100 3202400  924300 3206000}
        {1435900  819600 1439100  823200}
        {1981900 1681700 1985100 1685300}
        {2820300 1629900 2823200 1633500}
        {3300100  109200 3303300  112800}
        {3678400 1885200 3681600 1888800}
        {2087100  260900 2090000  264500}
    } {
        odb::dbObstruction_create $block $via_lyr [lindex $vbox 0] [lindex $vbox 1] [lindex $vbox 2] [lindex $vbox 3]
    }
}

make_tracks metal1 -x_offset 0    -x_pitch 3.7 -y_offset 0 -y_pitch 3.7
make_tracks metal2 -x_offset 1.95 -x_pitch 3.9 -y_offset 0 -y_pitch 3.9

set_thread_count 4
set_global_routing_layer_adjustment metal1 0
set_global_routing_layer_adjustment metal2 0
set_routing_layers -signal metal1-metal2 -clock metal1-metal2

global_route -allow_congestion -congestion_iterations 0 -verbose
detailed_route -output_drc "$proj_dir/7_routing/drc_detailed.rpt" -verbose 1

write_def "$proj_dir/7_routing/pico_risc8_rt.def"
write_verilog -include_pwr_gnd "$proj_dir/7_routing/pico_risc8_rt_pwr.v"
write_verilog "$proj_dir/7_routing/pico_risc8_rt_sim.v"

puts "\[STAGE 6 DONE\]: Routing -> $proj_dir/7_routing/pico_risc8_rt.def"
