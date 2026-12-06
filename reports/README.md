# PicoRISC-8 (`OS0356`) — Project Reports & Signoff Hub

Central directory for all architecture, signoff, timing, power, synthesis, routing, physical verification, and functional test reports for **PicoRISC-8 (`OS0356`)**.

---

## Core Project Reports

| Report | Description |
|---|---|
| [**Technical & Architecture Report**](TECHNICAL_REPORT.md) | Theory-based explanation of Harvard architecture, 2-cycle FSM, 12-bit ISA, clock-enable/synchronizer logic, Demo ROM, physical design methodology, and PCB interfacing |
| [**Complete Tape-Out Signoff Report**](SIGNOFF_REPORT.md) | Consolidated physical geometry, OpenSTA/SPEF timing (`33.33 MHz`, `Fmax 35.57 MHz`), DRV, power (`117.42 mW`), KLayout DRC/LVS (`0/71`, netlists match), and RTL/SDF simulation metrics |

---

## Stage-by-Stage Verification & Signoff Logs

All raw flow scripts remain in their standard stage folders so `./run_openlane.sh` runs unchanged; every NDA-safe output report is indexed here for direct review:

### 1. Simulation & Synthesis
- **RTL Testbench Log (`Icarus Verilog`)**: [`2_tb/rtl_sim.log`](../2_tb/rtl_sim.log) — `ALL TESTS PASSED (errors=0)`
- **SDF Post-Layout Gate Sim Log**: [`2_tb/sdf_postlay.log`](../2_tb/sdf_postlay.log) — `ALL TESTS PASSED (errors=0)`
- **Yosys Synthesis Report & Cell Stats**: [`3_synthesis/yosys.log`](../3_synthesis/yosys.log) — `598` standard cells (`84` `DFCL11` FFs)

### 2. Routing & Parasitic Signoff (`OpenROAD` + `OpenRCX` + `OpenSTA`)
- **Detailed Routing DRC Report**: [`7_routing/drc_detailed.rpt`](../7_routing/drc_detailed.rpt) — `0` violations
- **WNS / TNS Summary**: [`wns_report.txt`](../8_signoff_timing_spef/wns_report.txt) · [`tns_report.txt`](../8_signoff_timing_spef/tns_report.txt) (`0.0000 ns`)
- **Clock Skew Report**: [`clock_skew.txt`](../8_signoff_timing_spef/clock_skew.txt) (`+1.5069 ns` setup, `-1.4502 ns` hold)
- **Setup Endpoints & Full Paths**: [`setup_endpoints_all.rpt`](../8_signoff_timing_spef/setup_endpoints_all.rpt) · [`setup_timing_report.txt`](../8_signoff_timing_spef/setup_timing_report.txt)
- **Hold Endpoints & Full Paths**: [`hold_endpoints_all.rpt`](../8_signoff_timing_spef/hold_endpoints_all.rpt) · [`hold_timing_report.txt`](../8_signoff_timing_spef/hold_timing_report.txt)
- **Overall STA Summary**: [`timing_report.txt`](../8_signoff_timing_spef/timing_report.txt)
- **DRV Check (`max_slew` / `max_fanout` / `max_cap`)**: [`drv_summary.txt`](../8_signoff_timing_spef/drv_summary.txt) · [`drv_violators.txt`](../8_signoff_timing_spef/drv_violators.txt) (`0` violators)
- **Power Analysis (`33.33 MHz`, `5.0 V`)**: [`power_report.txt`](../8_signoff_timing_spef/power_report.txt) (`117.42 mW`)

### 3. Physical Verification & GDS Assembly (`KLayout`)
- **GDS Build Logs & Checksum**: [`core_gds.log`](../9_gds_cdl/core_gds.log) · [`core_cdl.log`](../9_gds_cdl/core_cdl.log) · [`OS0356_chip.gds.md5`](../9_gds_cdl/OS0356_chip.gds.md5) (`b9cdb387c38f06c76cd1fdee4dac3061`)
- **DRC Run Logs (Core & Full Chip)**: [`core_drc.log`](../10_physical_verification/core_drc.log) · [`chip_drc.log`](../10_physical_verification/chip_drc.log)
- **Deep-Mode LVS Logs (Core & Full Chip)**: [`scl_core_lvs.log`](../10_physical_verification/scl_core_lvs.log) · [`scl_chip_lvs.log`](../10_physical_verification/scl_chip_lvs.log) — `Congratulations! Netlists match.`
