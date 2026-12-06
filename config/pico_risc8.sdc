# =============================================================================
# PicoRISC-8 Signoff SDC Constraints — SCL 0.8um CMOS (cp8d_core_typ)
# Target Clock: clk = 30.00 ns (33.33 MHz)
# =============================================================================

create_clock [get_ports clk] -name CLK -period 30.00 -waveform {0.0 15.0}

set_clock_uncertainty -setup 0.25 [get_clocks CLK]
set_clock_uncertainty -hold  0.30 [get_clocks CLK]
set_clock_transition  0.50 [get_clocks CLK]

# Async reset false-path (matches hardware async reset + 2-FF step sync)
set_false_path -from [get_ports rst_n]

# Input timing budgets (all non-clock/reset inputs)
set in_ports [get_ports {mode_slow step_btn ext_rom_en inst_in[*] gpio_in[*]}]
set_input_transition 0.50 $in_ports
set_input_delay -clock [get_clocks CLK] -max 2.50 $in_ports
set_input_delay -clock [get_clocks CLK] -min 0.25 $in_ports

# Output timing & capacitive pad loads
set_load 0.12 [all_outputs]
set_output_delay -clock [get_clocks CLK] -max 2.50 [all_outputs]
set_output_delay -clock [get_clocks CLK] -min 0.00 [all_outputs]

# Per-cell Liberty max_fanout (4..24) & max_capacitance govern internal nets; cap primary inputs
set_max_fanout 8 $in_ports
