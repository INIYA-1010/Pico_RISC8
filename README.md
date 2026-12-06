# PicoRISC-8 (`OS0356`) — Tape-Out-Ready 8-Bit Custom Harvard RISC Microcontroller

![SCL 0.8um](https://img.shields.io/badge/Process-SCL%200.8%C2%B5m%20CP8D%20(5V)-blue)
![Silicon ID](https://img.shields.io/badge/Silicon%20ID-OS0356-informational)
![Die](https://img.shields.io/badge/Package-5mm%20%C3%97%205mm%2052--Pad%20COB-lightgrey)
![Clock](https://img.shields.io/badge/Signoff%20Clock-33.33%20MHz%20(Fmax%2035.57%20MHz)-brightgreen)
![DRC](https://img.shields.io/badge/KLayout%20DRC-0%20%2F%2071%20Violations-brightgreen)
![LVS](https://img.shields.io/badge/KLayout%20LVS-Clean%20Match-brightgreen)

**PicoRISC-8 (`pico_risc8`)** is a complete **RTL-to-GDSII silicon-ready 8-bit custom Harvard RISC microcontroller** designed for fabrication on the **Semi-Conductor Laboratory (SCL) 0.8 µm CP8D CMOS** process (`5.0 V`, 2-metal `metal1`/`metal2`) inside the standard 52-pad `frame5mmx5mm` (`5 mm × 5 mm`) Chip-On-Board (COB) die.

Every stage — from behavioral RTL and simulation through synthesis, floorplanning, CTS, routing, parasitic extraction, static timing analysis, SDF post-layout verification, full-chip padframe assembly, DRC, and deep-mode LVS — is automated and signoff-clean for Multi-Project Wafer (MPW) tape-out.

> **PDK & NDA Notice**: Proprietary SCL `0.8 µm` PDK files (`.lib`, `.cdl`, `.gds`, DRC rule decks, extracted SPICE/LVS databases) and large simulation waveforms (`.vcd`, `.vvp`) are excluded via [`.gitignore`](.gitignore) in accordance with SCL NDA terms. All RTL, testbenches, flow scripts, SDC constraints, layout visuals, and signoff reports are included.

---

## Architecture at a Glance

```text
                +-------------------+         mode_slow, step_btn, clk, rst_n
ext_rom_en=0 -> | Built-in Demo ROM |                     |
                | (16x12 Fibonacci) |                     v
                +---------+---------+         +-----------------------+
                          |                   | Single-Clock Enable & |
                          +--> [MUX] -------->| 2-FF Step Debounce    |
                          |      |            +-----------+-----------+
ext_rom_en=1 -> inst_in[11:0]    |                        | cpu_ce
                                 v                        v
   pc_addr[5:0] <---- [ 6-bit PC ] <--- next_pc --- [ 2-Cycle FSM ]
                                                    (FETCH / EXEC)
                                                          |
   gpio_in[3:0] ----> [ 8-bit ALU + Z/C Flags ] <---> [ 4 x 8-bit RF (R0..R3) ]
                                 |
                                 +---> flag_z, flag_c
                                 +---> gpio_out[7:0] ---> [ 7-Seg Hex Decoder ] ---> seg_out[6:0]
```

### Key Design Highlights
- **Custom 12-Bit ISA (16 Instructions)**: Fixed-width instruction decoding (`op[11:8]`, `rd[7:6]`, `rs[5:4]`, `imm4`/`addr6`) for compact hardware (`598` standard cells).
- **Hazard-Free 2-Cycle Execution**: Alternating `FETCH` / `EXECUTE` FSM (`exec_phase`) eliminates pipeline hazards and fits comfortably inside a 2-metal `0.8 µm` routing budget.
- **Standalone & Programmable Modes**:
  - `ext_rom_en = 0`: Boots immediately from an on-chip `16 × 12-bit` Demo ROM computing a live Fibonacci sequence plus `gpio_in[3:0]` switch offset.
  - `ext_rom_en = 1`: Fetches external instructions via `pc_addr[5:0]` → `inst_in[11:0]`.
- **Lab Bring-Up Friendly**: Built-in 20-bit slow clock divider (`mode_slow = 1`), synchronized manual single-step edge detector (`step_btn`), 8-bit `gpio_out`, and direct Common-Cathode 7-segment display driver (`seg_out[6:0]`).

---

## Instruction Set Architecture (ISA)

| Opcode | Mnemonic | Encoding (`[11:0]`) | Operation | Flags |
|---|---|---|---|---|
| `0000` | `NOP` | `0000_00_00_0000` | No operation (`PC ← PC + 1`) | — |
| `0001` | `LDI Rd, imm4` | `0001_Rd_00_imm4` | `Rd ← {4'b0000, imm4}` | `Z` |
| `0010` | `LDIH Rd, imm4` | `0010_Rd_00_imm4` | `Rd[7:4] ← imm4` (keeps `Rd[3:0]`) | `Z` |
| `0011` | `MOV Rd, Rs` | `0011_Rd_Rs_0000` | `Rd ← Rs` | `Z` |
| `0100` | `ADD Rd, Rs` | `0100_Rd_Rs_0000` | `Rd ← Rd + Rs` | `Z, C` |
| `0101` | `SUB Rd, Rs` | `0101_Rd_Rs_0000` | `Rd ← Rd - Rs` | `Z, C` |
| `0110` | `AND Rd, Rs` | `0110_Rd_Rs_0000` | `Rd ← Rd & Rs` | `Z` |
| `0111` | `OR Rd, Rs` | `0111_Rd_Rs_0000` | `Rd ← Rd \| Rs` | `Z` |
| `1000` | `XOR Rd, Rs` | `1000_Rd_Rs_0000` | `Rd ← Rd ^ Rs` | `Z` |
| `1001` | `SHL Rd` | `1001_Rd_00_0000` | Logical shift left (`C ← Rd[7]`) | `Z, C` |
| `1010` | `SHR Rd` | `1010_Rd_00_0000` | Logical shift right (`C ← Rd[0]`) | `Z, C` |
| `1011` | `CMP Rd, Rs` | `1011_Rd_Rs_0000` | Compare `Rd - Rs` (non-destructive) | `Z, C` |
| `1100` | `IN Rd` | `1100_Rd_00_0000` | `Rd ← {4'b0000, gpio_in[3:0]}` | `Z` |
| `1101` | `OUT Rs` | `1101_00_Rs_0000` | `gpio_out ← Rs` (updates `seg_out`) | — |
| `1110` | `JMP addr6` | `1110_00_addr6` | Unconditional jump (`PC ← addr6`) | — |
| `1111` | `JZ addr6` | `1111_00_addr6` | Conditional jump if `flag_z == 1` | — |

---

## Silicon Layout & Synthesized Gate Previews

| Full-Chip `OS0356` (`5 mm × 5 mm` COB) | Core Macro `pico_risc8` (`3840 × 3828 µm`) |
| :---: | :---: |
| ![OS0356 Full Chip](9_gds_cdl/OS0356_chip.png) | ![PicoRISC-8 Core Zoom](9_gds_cdl/pico_risc8_core_zoom.png) |

| Silicon ID Block (`OS0356_SN`) | Synthesized ALU & Flag Logic | Synthesized Gate View |
| :---: | :---: | :---: |
| ![OS0356 Silicon ID](9_gds_cdl/OS0356_sn_zoom.png) | ![ALU and Flags](3_synthesis/pico_risc8_alu_flags.png) | ![Gate Zoom](3_synthesis/pico_risc8_gates_zoom.png) |

---

## Verification & Tape-Out Signoff Metrics ([`SIGNOFF_REPORT.md`](SIGNOFF_REPORT.md))

| Stage / Check | Tool | Verified Signoff Result |
|---|---|---|
| **RTL Simulation** | Icarus Verilog `11.0` | **`PICO_RISC8_RTL_PASS: ALL TESTS PASSED (errors=0)`** ([`rtl_sim.log`](2_tb/rtl_sim.log)) |
| **Logic Synthesis** | Yosys `0.9` | **`598` `core_cp8d` cells** (`84` `DFCL11` FFs, area `1669.15`) |
| **Physical Design** | OpenROAD `26Q4` | Floorplan, PDN, Placement, CTS, Routing (`0` DRT violations) |
| **Static Timing (SPEF)** | OpenSTA + OpenRCX | `30.00 ns` (`33.33 MHz`): **`WNS = 0.0000 ns`**, **`TNS = 0.0000 ns`**, Setup **`+1.8882 ns`**, Hold **`+0.3755 ns`**, **`Fmax = 35.57 MHz`** |
| **Design Rule Check (DRV)** | OpenSTA | **`0` violators** (`max_slew`, `max_fanout`, `max_capacitance` all met) |
| **Power (`33.33 MHz`, `5 V`)** | OpenSTA | **`117.42 mW`** (`54.42 mW` internal, `63.00 mW` switching, `168.1 nW` leakage) |
| **Physical DRC (Core & Chip)** | KLayout `0.30.5` | **`0 / 71` rules violated** (`cp8d_drc.drc` v1.1) |
| **Physical LVS (Core & Chip)** | KLayout `0.30.5` | **`Congratulations! Netlists match.`** (Deep mode, `0` mismatches) |
| **Post-Layout SDF Sim** | Icarus Verilog `11.0` | **`PICO_RISC8_SDF_PASS: ALL TESTS PASSED (errors=0)`** ([`sdf_postlay.log`](2_tb/sdf_postlay.log)) |

---

## 52-Pad Chip Pinout (`frame5mmx5mm`)

- **Supply (`8` pads)**: `4 × VDD` (`PVDD01` at `5.0 V`) + `4 × VSS` (`PVSS01` at `0 V`) — one pair per side.
- **Signal I/Os (`44` pads)**:
  - **South (`PAD1`–`PAD11`)**: `inst_in[6..11]` (in), `gpio_in[0..3]` (in), `flag_z` (out)
  - **East (`PAD12`–`PAD22`)**: `gpio_out[0..3]` (out), `seg_out[0..6]` (out)
  - **North (`PAD23`–`PAD33`)**: `gpio_out[7..4]` (out), `flag_c` (out), `pc_addr[5..0]` (out)
  - **West (`PAD34`–`PAD44`)**: `clk` (in), `rst_n` (in), `mode_slow` (in), `step_btn` (in), `ext_rom_en` (in), `inst_in[0..5]` (in)

---

## Repository Structure & Flow Automation

```text
Pico_RISC8/
├── 1_rtl/                    # Synthesizable Verilog RTL (pico_risc8.v)
├── 2_tb/                     # RTL & post-layout SDF testbenches, GTKWave session, pass logs
├── 3_synthesis/              # Yosys synthesis log and gate-level schematic PNGs
├── 7_routing/                # OpenROAD detailed routing DRC report
├── 8_signoff_timing_spef/    # OpenSTA setup/hold/skew/DRV/power signoff reports
├── 9_gds_cdl/                # Python/KLayout DEF->GDS, CDL->SPICE, full-chip assembly, MD5 & layout PNGs
├── 10_physical_verification/ # KLayout DRC & LVS verification logs
├── config/                   # Yosys, SDC, floorplan, PDN, placement, CTS, routing, RCX & STA Tcl scripts
├── SIGNOFF_REPORT.md         # Full tape-out signoff summary
└── run_openlane.sh           # End-to-end 12-stage RTL-to-GDSII flow script
```

### Running the Flow Locally (Requires SCL `0.8 µm` CP8D PDK + OpenROAD/Yosys/KLayout)
```bash
./run_openlane.sh              # Run full automated Stages 1–12 flow
./run_openlane.sh --only 1     # Run Yosys synthesis only
./run_openlane.sh --gui        # Run flow and open final OS0356 chip GDS in KLayout
./run_openlane.sh --netlist    # Open synthesized gate netlist interactively in XDot
```
