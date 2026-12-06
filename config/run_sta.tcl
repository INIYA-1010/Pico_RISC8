# =============================================================================
# Signoff STA & Verification Report Script — PicoRISC-8 (33.33 MHz / 30.00 ns)
# =============================================================================

set proj_dir "/labroot/OpenLane/Pico_RISC8"
set pdk_dir  "$::env(PDK_ROOT)/$::env(PDK)"
set rpt_dir  "$proj_dir/8_signoff_timing_spef"

read_lef "$pdk_dir/libs.tech/openlane/digital_cp8d/lef/tech_cp8d.lef"
read_lef "$pdk_dir/libs.ref/digital_cp8d/lef/core_cp8d.lef"
read_lef "$pdk_dir/libs.ref/digital_cp8d/lef/pads_cp8d.lef"
read_lef "$pdk_dir/libs.ref/digital_cp8d/lef/corner_cp8d.lef"

read_liberty "$proj_dir/config/cp8d_core_typ.lib"
read_liberty "$pdk_dir/libs.ref/digital_cp8d/lib/cp8d_pads_typ.lib"

read_verilog "$proj_dir/7_routing/pico_risc8_rt_sim.v"
link_design pico_risc8

read_sdc  "$proj_dir/config/pico_risc8.sdc"
set_propagated_clock [all_clocks]
read_spef "$rpt_dir/pico_risc8_rt.spef"

report_checks -path_delay min_max -fields {capacitance slew input_pins} -format full_clock_expanded -digits 4 > "$rpt_dir/timing_report.txt"
report_checks -path_delay max -group_path_count 20 -fields {capacitance slew input_pins} -format full_clock_expanded -digits 4 > "$rpt_dir/setup_timing_report.txt"
report_checks -path_delay min -group_path_count 20 -fields {capacitance slew input_pins} -format full_clock_expanded -digits 4 > "$rpt_dir/hold_timing_report.txt"
report_checks -path_delay max -group_path_count 200 -format end -digits 4 > "$rpt_dir/setup_endpoints_all.rpt"
report_checks -path_delay min -group_path_count 200 -format end -digits 4 > "$rpt_dir/hold_endpoints_all.rpt"

report_wns -max -digits 4 >  "$rpt_dir/wns_report.txt"
report_wns -min -digits 4 >> "$rpt_dir/wns_report.txt"
report_tns -max -digits 4 >  "$rpt_dir/tns_report.txt"
report_tns -min -digits 4 >> "$rpt_dir/tns_report.txt"

report_clock_skew -setup -digits 4 >  "$rpt_dir/clock_skew.txt"
report_clock_skew -hold  -digits 4 >> "$rpt_dir/clock_skew.txt"

report_check_types -max_slew -max_capacitance -max_fanout -digits 4 > "$rpt_dir/drv_summary.txt"
report_check_types -max_slew -max_capacitance -max_fanout -violators -verbose -digits 4 > "$rpt_dir/drv_violators.txt"

report_design_area > "$rpt_dir/area_report.txt"
report_power -digits 4 > "$rpt_dir/power_report.txt"

write_sdf "$rpt_dir/pico_risc8_rt.sdf"
puts "\[STAGE 8 DONE\]: STA + Reports -> $rpt_dir/"
exit 0
