# =============================================================================
# Parasitic Extraction (SPEF) Script — PicoRISC-8 — SCL 0.8um CMOS
# =============================================================================

set proj_dir "/labroot/OpenLane/Pico_RISC8"
set pdk_dir "$::env(PDK_ROOT)/$::env(PDK)"

read_lef "$pdk_dir/libs.tech/openlane/digital_cp8d/lef/tech_cp8d.lef"
read_lef "$pdk_dir/libs.ref/digital_cp8d/lef/core_cp8d.lef"
read_lef "$pdk_dir/libs.ref/digital_cp8d/lef/corner_cp8d.lef"

read_def "$proj_dir/7_routing/pico_risc8_rt.def"

define_process_corner -ext_model_index 0 "$proj_dir/config/scl800_cal.rcx.lib"
extract_parasitics -ext_model_file "$proj_dir/config/scl800_cal.rcx.lib" -lef_res

write_spef "$proj_dir/8_signoff_timing_spef/pico_risc8_rt.spef"
puts "\[STAGE 7 DONE\]: SPEF -> $proj_dir/8_signoff_timing_spef/pico_risc8_rt.spef"
