# =============================================================================
# Yosys Synthesis Script — PicoRISC-8 (pico_risc8) on SCL 0.8um CMOS
# Target Clock: 33.33 MHz (30.00 ns)
# =============================================================================

set lib_file "/labroot/OpenLane/Pico_RISC8/config/cp8d_core_typ.lib"
set proj_dir "/labroot/OpenLane/Pico_RISC8"

yosys read_liberty -lib $lib_file
yosys read_verilog  "$proj_dir/1_rtl/pico_risc8.v"
yosys hierarchy -top pico_risc8
yosys proc
yosys opt_expr; yosys opt_muxtree; yosys opt_reduce; yosys opt_rmdff; yosys opt_clean
yosys fsm
yosys opt_expr; yosys opt_muxtree; yosys opt_reduce; yosys opt_rmdff; yosys opt_clean
yosys memory
yosys opt_expr; yosys opt_muxtree; yosys opt_reduce; yosys opt_rmdff; yosys opt_clean
yosys techmap
yosys opt_expr; yosys opt_muxtree; yosys opt_reduce; yosys opt_rmdff; yosys opt_clean
yosys dfflibmap -liberty $lib_file
yosys abc -D 15000 -liberty $lib_file
yosys opt_expr; yosys opt_clean

yosys setundef -zero
yosys hilomap -hicell VDDCON TIEHI -locell VSSCON TIELO
yosys opt_clean

yosys stat -liberty $lib_file
yosys write_verilog "$proj_dir/3_synthesis/pico_risc8_sys.v"
puts "\[STAGE 1 DONE\]: Synthesis -> $proj_dir/3_synthesis/pico_risc8_sys.v"
