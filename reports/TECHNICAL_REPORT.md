# PicoRISC-8 (`OS0356`) — Theory & Technical Architecture Report

A concise, theory-grounded technical reference explaining the architecture, digital design principles, physical implementation, and verification methodology of the **PicoRISC-8** 8-bit custom Harvard RISC microcontroller (`Silicon ID: OS0356`).

---

## 1. Design Motivation & System Concept

**PicoRISC-8** is a deterministic, minimal-footprint 8-bit microcontroller engineered specifically for **5.0 V, 2-metal (`0.8 µm` CMOS)** multi-project wafer (MPW) silicon inside a standard **`5 mm × 5 mm` 52-pad COB die**.

Designing a general-purpose 32-bit processor (such as `RV32I`) in a 2-metal process without compiled SRAM macros introduces severe flip-flop area overhead (`>1,000` register bits alone), routing congestion across two metal layers, and pin-count bottlenecks on a 44-signal I/O frame. **PicoRISC-8** solves these constraints by using:
- **8-bit register/ALU datapath** (`4 × 8-bit` general-purpose registers),
- **12-bit fixed-width instruction word** (compact decode, low cell count),
- **Harvard bus separation** with both an internal combinational Demo ROM and an external instruction bus, and
- **Single-clock synchronous control** eliminating clock-gating glitches and multi-cycle pipeline hazards.

---

## 2. Processor Architecture Theory

### 2.1 Harvard Architecture
PicoRISC-8 decouples **instruction fetch** from **data manipulation**:
- **Instruction Domain**: Driven by a 6-bit Program Counter (`pc[5:0]`, addressing up to `64` instructions) feeding a 12-bit instruction mux (`ext_rom_en` selects internal Demo ROM or external `inst_in[11:0]`).
- **Data Domain**: Operates independently over 4 general-purpose 8-bit registers (`rf0`–`rf3`), an 8-bit combinational ALU, 1-bit status flags (`flag_z`, `flag_c`), and dedicated GPIO / 7-segment registers.

**Theoretical Benefit**: Separating instruction fetch from ALU execution avoids memory-port structural hazards and allows every instruction to complete predictably without caches or bus arbiters.

### 2.2 Non-Pipelined 2-Cycle FSM (`FETCH` / `EXECUTE`)
Rather than a deeper pipeline requiring forwarding muxes and branch-flush logic, PicoRISC-8 executes each instruction cleanly in **two clock phases** controlled by a 1-bit state register `exec_phase`:

1. **`FETCH` Phase (`exec_phase = 0`)**:
   - Samples `fetched_inst` (`demo_rom_inst` or `inst_in`) into the 12-bit Instruction Register (`ir <= fetched_inst`) on `posedge clk` (when `cpu_ce = 1`).
   - Transitions `exec_phase <= 1`. Architectural registers (`rf0`–`rf3`, `pc`, `gpio_out`, flags) hold steady.
2. **`EXECUTE` Phase (`exec_phase = 1`)**:
   - Combinational decode and ALU evaluate the latched instruction `ir[11:0]`, updating:
     - `pc <= next_pc` (`pc + 1`, `addr6` for `JMP`, or conditional `JZ`)
     - `rf[rd] <= alu_res` (if `wr_rf = 1`)
     - `gpio_out <= rs_val` (if `wr_out = 1`)
     - `flag_z`, `flag_c` (if `upd_z` / `upd_c = 1`)
   - Returns `exec_phase <= 0` for the next fetch.

**Theoretical Benefit**: Holding `ir` stable during the entire `EXECUTE` cycle removes the external instruction bus from critical setup/hold paths once latched and guarantees zero Read-After-Write (RAW) hazards.

---

## 3. Instruction Set & Encoding Theory

### 3.1 Fixed 12-Bit Format
```text
  [11:8]   [7:6]   [5:4]      [3:0]
 +-------+-------+-------+------------+
 |  op   |  rd   |  rs   |    imm4    |   Register / Immediate ops
 +-------+-------+-------+------------+
 |  op   |  00   |       addr6 [5:0]  |   Jump ops (JMP / JZ)
 +-------+-------+--------------------+
```

- **Why `LDI` + `LDIH`?**: With 4 bits allocated to the opcode (`16` operations) and 2 bits to the destination register `rd` (`4` registers), 6 bits remain. Using `imm4` (`4` bits) allows loading any 8-bit constant cleanly in two instructions without increasing instruction word width:
  1. `LDI Rd, low_nibble` loads `{4'b0000, imm4}`.
  2. `LDIH Rd, high_nibble` writes `{imm4, Rd[3:0]}` while preserving the lower nibble.

### 3.2 Instruction Classes (`16` Total Opcodes)
| Category | Opcodes | Architectural Mechanism |
|---|---|---|
| **Immediate & Move** | `NOP`, `LDI`, `LDIH`, `MOV` | Direct register initialization/transfer; updates `flag_z` (except `NOP`). |
| **Arithmetic & Compare** | `ADD`, `SUB`, `CMP` | 9-bit unsigned extension (`{1'b0, Rd} ± {1'b0, Rs}`) produces 8-bit result + carry/borrow `flag_c` and zero `flag_z`. `CMP` updates flags without writing `rf`. |
| **Bitwise & Shift** | `AND`, `OR`, `XOR`, `SHL`, `SHR` | Logical operations update `flag_z`; 1-bit logical shifts capture the shifted-out MSB/LSB into `flag_c`. |
| **Memory-Free I/O** | `IN`, `OUT` | `IN Rd` samples `{4'b0, gpio_in[3:0]}`; `OUT Rs` latches `gpio_out[7:0]`, updating `seg_out[6:0]`. |
| **Control Flow** | `JMP`, `JZ` | Direct 6-bit absolute addressing (`0..63`); `JZ` tests stored `flag_z`. |

---

## 4. Key Datapath & Clocking Subsystems

### 4.1 Synchronous Clock-Enable & Metastability-Safe Single-Step
Dividing a physical clock with flip-flop logic (`gated clock`) complicates Clock Tree Synthesis (CTS) and risks hold violations from inter-clock skew. PicoRISC-8 avoids this by keeping **one continuous global clock (`clk`)** and deriving a **synchronous Clock Enable (`cpu_ce`)**:
```text
cpu_ce = (~mode_slow) | (slow_cnt == 20'hFFFFF) | (step_sync2 & ~step_prev)
```
- **Full-Speed (`mode_slow = 0`)**: `cpu_ce = 1` every clock cycle (`2` clocks/instruction).
- **Auto-Slow (`mode_slow = 1`)**: A 20-bit counter pulses `slow_tick` once every `2^20 = 1,048,576` clocks (~20–30 Hz human-visible rate at tens of MHz).
- **Manual Single-Step (`step_btn`)**: Because an external push-button is asynchronous to `clk`, it passes through a **2-flip-flop synchronizer (`step_sync1 → step_sync2`)** to suppress metastability, followed by a 1-cycle **positive-edge detector (`step_sync2 & ~step_prev`)**.

### 4.2 Standalone Demo ROM & 7-Segment Decoder
- **Demo ROM (`ext_rom_en = 0`)**: A combinational `case (pc[3:0])` table executes an 11-instruction loop computing the Fibonacci sequence (`0, 1, 1, 2, 3, ...`), reading `gpio_in[3:0]` on every iteration (`IN R3`), adding it (`ADD R2, R3`), outputting to `gpio_out` (`OUT R2`), and looping (`JMP 3`). This enables zero-external-memory board self-testing immediately after fabrication.
- **7-Segment Hex Decoder**: A combinational 16-entry LUT converts `gpio_out[3:0]` (`0x0`–`0xF`) into active-HIGH `{g, f, e, d, c, b, a}` drive signals (`seg_out[6:0]`) for Common-Cathode displays.

---

## 5. Physical Implementation & Signoff Theory

### 5.1 RTL-to-GDSII Implementation Summary
| Stage | Theoretical Purpose | PicoRISC-8 Measured Result |
|---|---|---|
| **Logic Synthesis (`Yosys`)** | Boolean optimization & technology mapping to standard cells | `598` standard cells (`84` `DFCL11` FFs, area `1669.15`), zero inferred latches |
| **Floorplan & PDN (`OpenROAD`)** | Define macro dimensions, pad pin rings, and alternating row channels for 2-layer routing | Core `3840 × 3828 µm` centered inside `5000 × 5000 µm` padframe |
| **Placement & CTS (`OpenROAD`)** | Wirelength optimization & balanced H-tree clock distribution + hold buffering | Balanced clock tree (`+1.5069 ns` setup skew, `-1.4502 ns` hold skew) |
| **Detailed Routing (`OpenROAD`)** | Conflict-free `metal1`/`metal2` interconnection | `1,024,745 µm` wirelength, `4,772` vias, `0` detailed-route violations |
| **RC Extraction & STA (`OpenRCX`/`OpenSTA`)** | Extract 2D/3D interconnect R/C (`SPEF`) & verify setup/hold under propagated clocks | Target `30.00 ns` (`33.33 MHz`): **`WNS = 0.0000 ns`**, **`TNS = 0.0000 ns`**, setup slack `+1.8882 ns` (`Fmax = 35.57 MHz`), hold slack `+0.3755 ns`, `0` DRVs, `117.42 mW` |
| **Physical Verification (`KLayout`)** | Foundry geometry compliance (DRC) & GDS-vs-CDL schematic equivalence (LVS) | Core & Chip DRC: **`0 / 71`** clean; Deep-Mode LVS: **Netlists match (`0` mismatches)** |
| **Functional Verification (`Icarus Verilog`)** | Verify RTL logic and back-annotated post-layout timing (`SDF`) | Both RTL and SDF post-layout suites **`ALL TESTS PASSED (errors = 0)`** |

---

## 6. Post-Silicon Board Integration Guidelines

1. **Output Buffering**: Because the padframe uses passive ESD I/O pads without high-current output drivers, route `gpio_out`, `seg_out`, and `pc_addr` through external `5 V` CMOS buffers (e.g., `74HC541`) before driving LEDs or 7-segment displays.
2. **External Program Execution (`ext_rom_en = 1`)**: Connect `pc_addr[5:0]` and `inst_in[11:0]` to parallel 5 V EEPROMs or a microcontroller/FPGA ROM emulator to run custom instruction sequences.
3. **Multi-Chip Expansion**: `gpio_out[7:0]` aligns directly with 8-bit peripherals (such as an external dual-clock Asynchronous FIFO bridging to a UART IC), using `gpio_in[0]` to poll backpressure (`wfull`) and external edge-triggered glue logic for strobe pulses.
