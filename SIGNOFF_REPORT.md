# PicoRISC-8 (`OS0356`) Complete Signoff Report

- **Project Directory**: `/labroot/OpenLane/Pico_RISC8`
- **Design / Top Cell**: `pico_risc8` (core) / `OS0356` (full chip)
- **Process / PDK**: SCL `0.8 µm` CP8D (`cp8d_core_typ`, `5.0 V`, `25 °C`, `metal1` + `metal2`)
- **Padframe**: `frame5mmx5mm.gds` (`5000.0 × 5000.0 µm`, 44 signal I/O + 4 `PVDD01` + 4 `PVSS01`)
- **Target Clock**: **`30.00 ns` (`33.33 MHz`)**
- **Final Chip GDS MD5**: `b9cdb387c38f06c76cd1fdee4dac3061` ([OS0356_chip.gds](file:///labroot/OpenLane/Pico_RISC8/9_gds_cdl/OS0356_chip.gds))

---

## 1. Physical Geometry & Routing Summary

| Metric | Value | Source |
|---|---|---|
| Full-Chip Die Area | `5000.0 × 5000.0 µm` (origin `(0, 0)`) | [OS0356_chip.gds](file:///labroot/OpenLane/Pico_RISC8/9_gds_cdl/OS0356_chip.gds) |
| Core Macro Die Area | `3840.0 × 3828.0 µm` (centered at `(580.0, 586.0) µm`) | [floorplan_cp8d.tcl](file:///labroot/OpenLane/Pico_RISC8/config/floorplan_cp8d.tcl) |
| Core Placement Area | `3744.0 × 3726.45 µm` (`960 × 147` `CORE` sites, `74` kept rows, `13.95 mm²`) | [floorplan_cp8d.tcl](file:///labroot/OpenLane/Pico_RISC8/config/floorplan_cp8d.tcl) |
| Silicon ID Block (`OS0356_SN`) | `270.0 × 60.0 µm` placed at `(520.0, 330.0) µm` | [OS0356.gds](file:///labroot/OpenLane/Pico_RISC8/9_gds_cdl/OS0356.gds), [assemble_chip_gds.py](file:///labroot/OpenLane/Pico_RISC8/9_gds_cdl/assemble_chip_gds.py) |
| Stage 6 GRT Congestion | `metal1`: `16.95%`, `metal2`: `11.72%`, Total: `13.80%`, Wirelength: `1,024,745 µm`, Vias: `4,772` | [pico_risc8_rt.def](file:///labroot/OpenLane/Pico_RISC8/7_routing/pico_risc8_rt.def) |
| Stage 6 DRT Violations | `0` | [pico_risc8_rt.def](file:///labroot/OpenLane/Pico_RISC8/7_routing/pico_risc8_rt.def) |
| Off-Grid Shapes (`OS0356` top cell) | `0` on `0.005 µm` manufacturing grid | [OS0356_chip.gds](file:///labroot/OpenLane/Pico_RISC8/9_gds_cdl/OS0356_chip.gds) |

---

## 2. Signoff Static Timing Analysis (OpenSTA + OpenRCX SPEF)

Clock: `CLK`, `period = 30.00 ns` (`33.33 MHz`), propagated clock tree, uncertainty `-0.25 ns` (setup) / `+0.30 ns` (hold).

### Overall WNS / TNS & Clock Skew

| Check | Result | Source |
|---|---|---|
| `wns max` (Setup) | **`0.0000 ns`** | [wns_report.txt](file:///labroot/OpenLane/Pico_RISC8/8_signoff_timing_spef/wns_report.txt) |
| `wns min` (Hold) | **`0.0000 ns`** | [wns_report.txt](file:///labroot/OpenLane/Pico_RISC8/8_signoff_timing_spef/wns_report.txt) |
| `tns max` (Setup) | **`0.0000 ns`** | [tns_report.txt](file:///labroot/OpenLane/Pico_RISC8/8_signoff_timing_spef/tns_report.txt) |
| `tns min` (Hold) | **`0.0000 ns`** | [tns_report.txt](file:///labroot/OpenLane/Pico_RISC8/8_signoff_timing_spef/tns_report.txt) |
| Setup Skew | **`+1.5069 ns`** (`3.9445` src `_1106_/C` - `2.6877` dst `_1067_/C` + `0.2500` unc.) | [clock_skew.txt](file:///labroot/OpenLane/Pico_RISC8/8_signoff_timing_spef/clock_skew.txt) |
| Hold Skew | **`-1.4502 ns`** (`2.6877` src `_1067_/C` - `3.8378` dst `_1093_/C` - `0.3000` unc.) | [clock_skew.txt](file:///labroot/OpenLane/Pico_RISC8/8_signoff_timing_spef/clock_skew.txt) |
| Typical-Corner `Fmax` | **`35.57 MHz`** (`T_min = 30.00 - 1.8882 = 28.1118 ns`) | [setup_endpoints_all.rpt](file:///labroot/OpenLane/Pico_RISC8/8_signoff_timing_spef/setup_endpoints_all.rpt) |

### Worst Setup Endpoints ([setup_endpoints_all.rpt](file:///labroot/OpenLane/Pico_RISC8/8_signoff_timing_spef/setup_endpoints_all.rpt), [setup_timing_report.txt](file:///labroot/OpenLane/Pico_RISC8/8_signoff_timing_spef/setup_timing_report.txt))

| Rank | Endpoint | Startpoint | Required (ns) | Actual (ns) | Slack (ns) |
|---|---|---|---|---|---|
| 1 | `_1036_/D` (`DFCL11`) | `_1096_` (`DFCL11`) | `32.1268` | `30.2386` | **`+1.8882` (MET)** |
| 2 | `_1067_/D` (`DFCL11`) | `_1096_` (`DFCL11`) | `31.9881` | `30.0473` | **`+1.9407` (MET)** |
| 3 | `_1069_/D` (`DFCL11`) | — | `32.0189` | `29.9895` | **`+2.0294` (MET)** |
| 4 | `_1083_/D` (`DFCL11`) | — | `32.0291` | `29.9983` | **`+2.0307` (MET)** |
| 5 | `_1035_/D` (`DFCL11`) | — | `32.2990` | `30.2129` | **`+2.0860` (MET)** |
| Worst Output | `seg_out[5]` (output) | — | `27.2500` | `12.6599` | **`+14.5901` (MET)** |

### Worst Hold Endpoints ([hold_endpoints_all.rpt](file:///labroot/OpenLane/Pico_RISC8/8_signoff_timing_spef/hold_endpoints_all.rpt), [hold_timing_report.txt](file:///labroot/OpenLane/Pico_RISC8/8_signoff_timing_spef/hold_timing_report.txt))

| Rank | Endpoint | Startpoint | Required (ns) | Actual (ns) | Slack (ns) |
|---|---|---|---|---|---|
| 1 | `_1055_/D` (`DFCL11`) | `ext_rom_en` (input) | `4.4790` | `4.8545` | **`+0.3755` (MET)** |
| 2 | `_1115_/D` (`DFCL11`) | `mode_slow` (input) | `4.7881` | `5.2203` | **`+0.4322` (MET)** |
| 3 | `_1054_/D` (`DFCL11`) | — | `4.1656` | `4.6544` | **`+0.4887` (MET)** |
| 4 | `_1063_/D` (`DFCL11`) | — | `4.1632` | `4.8435` | **`+0.6803` (MET)** |
| 5 | `_1059_/D` (`DFCL11`) | — | `4.5452` | `5.3707` | **`+0.8255` (MET)** |
| Worst Output | `gpio_out[2]` (output) | — | `0.3000` | `7.1120` | **`+6.8120` (MET)** |

---

## 3. Design Rule Violations (DRV) & Power ([drv_summary.txt](file:///labroot/OpenLane/Pico_RISC8/8_signoff_timing_spef/drv_summary.txt), [power_report.txt](file:///labroot/OpenLane/Pico_RISC8/8_signoff_timing_spef/power_report.txt))

### DRV Summary (`0` Violators; [drv_violators.txt](file:///labroot/OpenLane/Pico_RISC8/8_signoff_timing_spef/drv_violators.txt) = 0 bytes)

| Check | Worst Pin | Limit | Measured | Slack |
|---|---|---|---|---|
| `max_slew` | `opt_drv_61_s1_0/IN1` | `1.5000 ns` | `1.1183 ns` | **`+0.3817 ns` (MET)** |
| `max_fanout` | `_0744_/OUT1` | `4` | `4` | **`0` (MET)** |
| `max_capacitance` | `_0909_/OUT1` | `0.0804 pF` | `0.0747 pF` | **`+0.0057 pF` (MET)** |

### Power Summary (`33.33 MHz` / `5.0 V`)

| Group | Internal (W) | Switching (W) | Leakage (W) | Total (W) | Share |
|---|---|---|---|---|---|
| Sequential | `1.3051e-02` | `1.9086e-03` | `4.9451e-08` | `1.4960e-02` | `12.7%` |
| Combinational | `3.8313e-02` | `5.4737e-02` | `1.1495e-07` | `9.3050e-02` | `79.2%` |
| Clock | `3.0513e-03` | `6.3568e-03` | `3.6892e-09` | `9.4081e-03` | `8.0%` |
| **Total** | **`5.4416e-02`** | **`6.3002e-02`** | **`1.6809e-07`** | **`1.1742e-01` (`117.42 mW`)** | **`100.0%`** |

---

## 4. KLayout Physical Verification (DRC & LVS)

| Check | Scope / Top Cell | Result | Details & File |
|---|---|---|---|
| **Core DRC** | `pico_risc8` ([pico_risc8.gds](file:///labroot/OpenLane/Pico_RISC8/9_gds_cdl/pico_risc8.gds)) | **`0 / 71` rules violated** | `cp8d_drc.drc` (`5.38 s`): [scl_core_drc.txt](file:///labroot/OpenLane/Pico_RISC8/10_physical_verification/scl_core_drc.txt) |
| **Chip DRC** | `OS0356` ([OS0356_chip.gds](file:///labroot/OpenLane/Pico_RISC8/9_gds_cdl/OS0356_chip.gds)) | **`0 / 71` rules violated** | `cp8d_drc.drc` (`19.14 s`): [scl_chip_drc.txt](file:///labroot/OpenLane/Pico_RISC8/10_physical_verification/scl_chip_drc.txt) |
| **Core LVS** | `pico_risc8` vs [pico_risc8.cdl](file:///labroot/OpenLane/Pico_RISC8/9_gds_cdl/pico_risc8.cdl) | **`Congratulations! Netlists match.`** | Deep mode (`3.40 s`), `30` subckts / `1,928` extracted instances: [scl_core_lvs.log](file:///labroot/OpenLane/Pico_RISC8/10_physical_verification/scl_core_lvs.log), [pico_risc8.lvsdb](file:///labroot/OpenLane/Pico_RISC8/10_physical_verification/pico_risc8.lvsdb) |
| **Chip LVS** | `OS0356` vs [OS0356_chip.cdl](file:///labroot/OpenLane/Pico_RISC8/9_gds_cdl/OS0356_chip.cdl) | **`Congratulations! Netlists match.`** | Deep mode (`7.10 s`), `0` mismatches, `6` subckts / `7,749` extracted instances: [scl_chip_lvs.log](file:///labroot/OpenLane/Pico_RISC8/10_physical_verification/scl_chip_lvs.log), [OS0356_chip.lvsdb](file:///labroot/OpenLane/Pico_RISC8/10_physical_verification/OS0356_chip.lvsdb) |

---

## 5. Functional Simulation (`30.00 ns` / `33.33 MHz`)

- **RTL Simulation** ([tb_pico_risc8.v](file:///labroot/OpenLane/Pico_RISC8/2_tb/tb_pico_risc8.v)): **`PICO_RISC8_RTL_PASS: ALL TESTS PASSED (errors=0)`** ([rtl_sim.log](file:///labroot/OpenLane/Pico_RISC8/2_tb/rtl_sim.log))
- **SDF Post-Layout Gate Simulation** ([tb_pico_risc8_postlay.v](file:///labroot/OpenLane/Pico_RISC8/2_tb/tb_pico_risc8_postlay.v) + [pico_risc8_rt.sdf](file:///labroot/OpenLane/Pico_RISC8/8_signoff_timing_spef/pico_risc8_rt.sdf)): **`PICO_RISC8_SDF_PASS: ALL TESTS PASSED (errors=0)`** ([sdf_postlay.log](file:///labroot/OpenLane/Pico_RISC8/2_tb/sdf_postlay.log))
  - Demo ROM init, Fibonacci (`1, 2, 3, +switch(5)=0xA`) + 7-seg decode
  - External ROM all-16 instructions (`LDI/LDIH 0xA5`, `ALU/JZ/SHL/SHR/IN/CMP 0x0C`, `flag_z=1`, `flag_c=0`, 7-seg `0x39`)
  - Slow mode (`mode_slow=1`) idle hold & `step_btn` single-step (`OUT=1`, `PC=3`)
