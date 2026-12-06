# PicoRISC-8 (`OS0356`) — Tape-Out-Ready 8-Bit Custom Harvard RISC Microcontroller

[![RTL Simulation CI](https://github.com/INIYA-1010/Pico_RISC8/actions/workflows/rtl-sim.yml/badge.svg)](https://github.com/INIYA-1010/Pico_RISC8/actions/workflows/rtl-sim.yml)
![Process](https://img.shields.io/badge/Process-SCL%200.8%C2%B5m%20CP8D%20(5V)-blue)
![Silicon ID](https://img.shields.io/badge/Silicon%20ID-OS0356-informational)
![Package](https://img.shields.io/badge/Die-5mm%20%C3%97%205mm%2052--Pad%20COB-lightgrey)
![Signoff](https://img.shields.io/badge/Signoff%20Clock-33.33%20MHz%20(Fmax%2035.57%20MHz)-brightgreen)
![DRC](https://img.shields.io/badge/KLayout%20DRC-0%20%2F%2071%20Violations-brightgreen)
![LVS](https://img.shields.io/badge/KLayout%20LVS-Clean%20Match-brightgreen)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

**PicoRISC-8 (`pico_risc8`)** is a complete **RTL-to-GDSII silicon-ready 8-bit custom Harvard RISC microcontroller** designed for fabrication on the **Semi-Conductor Laboratory (SCL) 0.8 µm CP8D CMOS** process (`5.0 V`, 2-metal `metal1`/`metal2`) inside the standard 52-pad `frame5mmx5mm` (`5 mm × 5 mm`) Chip-On-Board (COB) die.

Every stage — from behavioral RTL and verification through synthesis, floorplanning, CTS, routing, parasitic extraction, static timing analysis, SDF post-layout gate simulation, full-chip padframe assembly, DRC, and deep-mode LVS — is automated and signoff-clean for Multi-Project Wafer (MPW) tape-out.

> **PDK & NDA Notice**: Proprietary SCL `0.8 µm` PDK files (`.lib`, `.cdl`, `.gds`, DRC rule decks, extracted SPICE/LVS databases) and large simulation binaries/waveforms (`.vcd`, `.vvp`) are excluded via [`.gitignore`](.gitignore) per SCL NDA terms. All original RTL, testbenches, automation scripts, SDC constraints, visual previews, and signoff reports are open-source under the [MIT License](LICENSE).

**Quick Links**: [Reports Hub](reports/README.md) · [Theory Report](reports/TECHNICAL_REPORT.md) · [Signoff Report](reports/SIGNOFF_REPORT.md) · [Architecture](#microarchitecture) · [ISA](#instruction-set-architecture-isa) · [Waveform & Silicon Gallery](#rtl-waveform--silicon-gallery) · [52-Pad Pinout](#52-pad-chip-pinout-frame5mmx5mm) · [Run Simulation (No PDK)](#try-it-yourself-rtl-simulation-no-pdk-required)

---

## Microarchitecture

```mermaid
flowchart LR
    EXT_EN["ext_rom_en"] --> MUX{"Instruction MUX"}
    ROM["Built-in Demo ROM\n16 x 12-bit Fibonacci"] --> MUX
    INST_IN["inst_in[11:0]\nExternal Bus"] --> MUX

    CLK["clk / rst_n\nmode_slow / step_btn"] --> CE["Clock Enable &\n2-FF Step Edge Detect"]
    CE --> FSM["2-Cycle FSM\nFETCH / EXECUTE"]
    MUX --> IR["IR [11:0] &\nPC [5:0]"]
    IR -->|"pc_addr[5:0]"| PC_OUT["pc_addr[5:0]"]
    FSM --> IR
    FSM --> RF["4 x 8-bit Register File\nR0 .. R3"]

    GPIO_IN["gpio_in[3:0]"] --> ALU["8-bit ALU\nADD SUB AND OR XOR SHL SHR CMP"]
    RF <--> ALU
    ALU --> FLAGS["flag_z / flag_c"]
    RF --> OUTREG["gpio_out[7:0]"]
    OUTREG --> SEG["7-Seg Hex Decoder\nseg_out[6:0]"]
```

### Key Design Highlights
- **Custom 12-Bit ISA (16 Instructions)**: Compact fixed-width decoding (`op[11:8]`, `rd[7:6]`, `rs[5:4]`, `imm4`/`addr6`) synthesizing to just **`598` standard cells** (`84` `DFCL11` FFs).
- **Hazard-Free 2-Cycle Execution**: Alternating `FETCH` / `EXECUTE` FSM (`exec_phase`) eliminates pipeline forwarding complexity and routes cleanly on 2 metal layers (`metal1` + `metal2`).
- **Dual Program Execution**:
  - `ext_rom_en = 0`: Boots stand-alone from the built-in `16 × 12-bit` Demo ROM (Fibonacci sequence + live `gpio_in[3:0]` switch offset).
  - `ext_rom_en = 1`: Executes external 12-bit programs via `pc_addr[5:0]` → `inst_in[11:0]`.
- **Lab Bring-Up Ready**: Includes a 20-bit slow clock divider (`mode_slow = 1`), 2-FF synchronized single-step (`step_btn`), 8-bit `gpio_out`, and direct Common-Cathode 7-segment output (`seg_out[6:0]`).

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

## RTL Waveform & Silicon Gallery

### RTL Simulation Waveform (Reset & Built-in Fibonacci Execution)
![PicoRISC-8 Simulation Waveform](2_tb/pico_risc8_waveform.png)

### Physical Layout & Synthesized Logic
| Full-Chip `OS0356` (`5 mm × 5 mm` COB) | Core Macro `pico_risc8` (`3840 × 3828 µm`) |
| :---: | :---: |
| ![OS0356 Full Chip](9_gds_cdl/OS0356_chip.png) | ![PicoRISC-8 Core Zoom](9_gds_cdl/pico_risc8_core_zoom.png) |

| Silicon ID Block (`OS0356_SN`) | Synthesized ALU & Flag Logic | Synthesized Gate Netlist View |
| :---: | :---: | :---: |
| ![OS0356 Silicon ID](9_gds_cdl/OS0356_sn_zoom.png) | ![ALU and Flags](3_synthesis/pico_risc8_alu_flags.png) | ![Gate Zoom](3_synthesis/pico_risc8_gates_zoom.png) |

---

## 12-Stage Automated RTL-to-GDSII Flow

```mermaid
flowchart LR
    S1["1. Yosys\nSynthesis"] --> S2["2-3. OpenROAD\nFloorplan & PDN"]
    S2 --> S3["4-6. OpenROAD\nPlace, CTS & Route"]
    S3 --> S4["7-8. OpenRCX & STA\nSPEF + SDF Signoff"]
    S4 --> S5["9-10. KLayout\nGDS + frame5mmx5mm"]
    S5 --> S6["11-12. KLayout & Icarus\nDRC, LVS & SDF Sim"]
```

---

## Verification & Tape-Out Signoff Metrics

Full breakdown available in [`reports/SIGNOFF_REPORT.md`](reports/SIGNOFF_REPORT.md) and the [`reports/`](reports/README.md) hub.

| Stage / Check | Tool | Verified Signoff Result |
|---|---|---|
| **RTL Simulation** | Icarus Verilog `11.0` | **`PICO_RISC8_RTL_PASS: ALL TESTS PASSED (errors=0)`** ([`rtl_sim.log`](2_tb/rtl_sim.log)) |
| **Logic Synthesis** | Yosys `0.9` | **`598` `core_cp8d` cells** (`84` `DFCL11` FFs, area `1669.15`) |
| **Physical Design** | OpenROAD `26Q4` | Floorplan (`3840 × 3828 µm`), PDN, Placement, CTS, Routing (`0` DRT errors) |
| **Static Timing (SPEF)** | OpenSTA + OpenRCX | `30.00 ns` (`33.33 MHz`): **`WNS = 0.0000 ns`**, **`TNS = 0.0000 ns`**, Setup **`+1.8882 ns`**, Hold **`+0.3755 ns`**, **`Fmax = 35.57 MHz`** |
| **Design Rule Check (DRV)** | OpenSTA | **`0` violators** (`max_slew`, `max_fanout`, `max_capacitance` all met) |
| **Power (`33.33 MHz`, `5.0 V`)** | OpenSTA | **`117.42 mW`** (`54.42 mW` internal, `63.00 mW` switching, `168.1 nW` leakage) |
| **Physical DRC (Core & Chip)** | KLayout `0.30.5` | **`0 / 71` rules violated** (`cp8d_drc.drc` v1.1) |
| **Physical LVS (Core & Chip)** | KLayout `0.30.5` | **`Congratulations! Netlists match.`** (Deep mode, `0` mismatches) |
| **Post-Layout SDF Sim** | Icarus Verilog `11.0` | **`PICO_RISC8_SDF_PASS: ALL TESTS PASSED (errors=0)`** ([`sdf_postlay.log`](2_tb/sdf_postlay.log)) |

---

## 52-Pad Chip Pinout (`frame5mmx5mm`)

- **Power & Ground (`8` pads)**: `4 × VDD` (`PVDD01`, `5.0 V`) + `4 × VSS` (`PVSS01`, `0 V`) — one pair on each die edge.
- **Signal I/Os (`44` pads)**: `inst_in[11:0]` (12), `gpio_in[3:0]` (4), `gpio_out[7:0]` (8), `seg_out[6:0]` (7), `pc_addr[5:0]` (6), `flag_z`, `flag_c`, `clk`, `rst_n`, `mode_slow`, `step_btn`, `ext_rom_en`.

<details>
<summary><b>Click to expand complete 52-pad COB bonding table</b></summary>

| Side | Pad | Cell | Signal | Direction / Supply |
|---|---|---|---|---|
| South | `PAD1`–`PAD6` | `ASPAD00`/`SPAD00` | `inst_in[6..11]` | Input (External Instruction Bus Upper) |
| South | `Pwr` | `PVSS01` | `VSS` | Ground (`0 V`) |
| South | `PAD7`–`PAD10` | `ASPAD00`/`SPAD00` | `gpio_in[0..3]` | Input (4-bit User Switch Port) |
| South | `Pwr` | `PVDD01` | `VDD` | Power (`5.0 V`) |
| South | `PAD11` | `ASPAD00` | `flag_z` | Output (ALU Zero Flag) |
| East | `PAD12`–`PAD15` | `SPAD00`/`ASPAD00` | `gpio_out[0..3]` | Output (GPIO Lower Nibble) |
| East | `Pwr` | `PVSS01` | `VSS` | Ground (`0 V`) |
| East | `PAD16`–`PAD22` | `SPAD00`/`ASPAD00` | `seg_out[0..6]` | Output (7-Segment `a`..`g`) |
| East | `Pwr` | `PVDD01` | `VDD` | Power (`5.0 V`) |
| North | `PAD23`–`PAD26` | `ASPAD00`/`SPAD00` | `gpio_out[7..4]` | Output (GPIO Upper Nibble) |
| North | `Pwr` | `PVSS01` | `VSS` | Ground (`0 V`) |
| North | `PAD27` | `ASPAD00` | `flag_c` | Output (ALU Carry Flag) |
| North | `PAD28`–`PAD33` | `SPAD00`/`ASPAD00` | `pc_addr[5..0]` | Output (6-bit Program Counter) |
| North | `Pwr` | `PVDD01` | `VDD` | Power (`5.0 V`) |
| West | `PAD34` | `SPAD00` | `clk` | Input (System Clock) |
| West | `PAD35` | `ASPAD00` | `rst_n` | Input (Active-Low Reset) |
| West | `PAD36` | `SPAD00` | `mode_slow` | Input (`0`=Full Speed, `1`=Slow/Step) |
| West | `PAD37` | `ASPAD00` | `step_btn` | Input (Manual Single-Step Button) |
| West | `Pwr` | `PVSS01` | `VSS` | Ground (`0 V`) |
| West | `PAD38` | `SPAD00` | `ext_rom_en` | Input (`0`=Demo ROM, `1`=External ROM) |
| West | `PAD39`–`PAD44` | `ASPAD00`/`SPAD00` | `inst_in[0..5]` | Input (External Instruction Bus Lower) |
| West | `Pwr` | `PVDD01` | `VDD` | Power (`5.0 V`) |

</details>

---

## Try It Yourself: RTL Simulation (No PDK Required)

You can compile and run the full RTL self-checking testbench right after cloning using only **Icarus Verilog** (verified automatically via GitHub Actions on every push):

```bash
git clone https://github.com/INIYA-1010/Pico_RISC8.git
cd Pico_RISC8
iverilog -g2005 -Wall -o sim_rtl.vvp 1_rtl/pico_risc8.v 2_tb/tb_pico_risc8.v
vvp sim_rtl.vvp
# Optional waveform viewer:
gtkwave pico_risc8_rtl.vcd
```

### Full Physical Flow (Requires SCL `0.8 µm` CP8D PDK + OpenROAD / Yosys / KLayout)
```bash
./run_openlane.sh              # Run full automated Stages 1–12 flow
./run_openlane.sh --only 1     # Run Yosys synthesis only
./run_openlane.sh --gui        # Run flow and open final OS0356 chip GDS in KLayout
./run_openlane.sh --netlist    # Open synthesized gate netlist interactively in XDot
```

---

## Repository Structure

```text
Pico_RISC8/
├── .github/workflows/        # Automated Icarus Verilog RTL CI workflow
├── 1_rtl/                    # Synthesizable Verilog RTL (pico_risc8.v)
├── 2_tb/                     # RTL & SDF testbenches, GTKWave config, waveform PNG & logs
├── 3_synthesis/              # Yosys log and synthesized gate visualization PNGs
├── 7_routing/                # OpenROAD detailed routing DRC report
├── 8_signoff_timing_spef/    # OpenSTA setup/hold/skew/DRV/power signoff reports
├── 9_gds_cdl/                # Python/KLayout DEF->GDS, CDL->SPICE, chip assembly, MD5 & previews
├── 10_physical_verification/ # KLayout DRC & LVS verification logs
├── config/                   # Yosys, SDC, floorplan, PDN, placement, CTS, routing, RCX & STA scripts
├── reports/                  # Technical theory report, signoff summary & indexed report hub
├── LICENSE                   # MIT License
└── run_openlane.sh           # End-to-end 12-stage RTL-to-GDSII flow script
```
