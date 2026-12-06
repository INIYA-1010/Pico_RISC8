`timescale 1ns / 1ps

// =============================================================================
// PicoRISC-8 (pico_risc8) — 8-Bit Custom Harvard RISC Pico-Controller
// Target Process : SCL 0.8um CMOS (scl_cp8d), 5.0 V, frame5mmx5mm (44 I/O pads)
// Silicon ID     : OS0356
//
// Features:
//   - 4 x 8-bit general-purpose registers (R0..R3)
//   - 6-bit Program Counter (pc_addr[5:0], 0..63)
//   - 8-bit ALU (ADD, SUB, AND, OR, XOR, SHL, SHR, CMP) with Zero (Z) & Carry (C)
//   - 2-cycle Fetch/Execute FSM (clean single-clock, zero complex hazards)
//   - Dual program source:
//       * ext_rom_en = 0 : Built-in standalone Demo ROM (Fibonacci + Switch offset)
//       * ext_rom_en = 1 : External 12-bit instruction bus (inst_in[11:0])
//   - Lab-demo friendly clocking:
//       * mode_slow = 0 : Full-speed 1-phase/clk execution (25 MHz signoff)
//       * mode_slow = 1 : 20-bit divider auto-tick (~Hz/kHz visible) OR
//                         rising-edge manual step_btn single-stepping
//   - Direct 7-segment display decoder (Common-Cathode active-HIGH, {g..a})
// =============================================================================

module pico_risc8 (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        mode_slow,
    input  wire        step_btn,
    input  wire        ext_rom_en,
    output wire [5:0]  pc_addr,
    input  wire [11:0] inst_in,
    input  wire [3:0]  gpio_in,
    output reg  [7:0]  gpio_out,
    output wire [6:0]  seg_out,
    output reg         flag_z,
    output reg         flag_c
);

    // -------------------------------------------------------------------------
    // 1. Single-Clock Enable & Synchronized Manual Step Edge Detector
    // -------------------------------------------------------------------------
    reg [19:0] slow_cnt;
    reg        step_sync1;
    reg        step_sync2;
    reg        step_prev;

    wire step_rise = step_sync2 & ~step_prev;
    wire slow_tick = (slow_cnt == 20'hFFFFF);
    wire cpu_ce    = (~mode_slow) | slow_tick | step_rise;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            slow_cnt   <= 20'd0;
            step_sync1 <= 1'b0;
            step_sync2 <= 1'b0;
            step_prev  <= 1'b0;
        end else begin
            slow_cnt   <= mode_slow ? (slow_cnt + 20'd1) : 20'd0;
            step_sync1 <= step_btn;
            step_sync2 <= step_sync1;
            step_prev  <= step_sync2;
        end
    end

    // -------------------------------------------------------------------------
    // 2. Built-In Standalone Demo ROM (16 x 12-bit, Combinational Logic)
    //    Runs live Fibonacci sequence + live gpio_in[3:0] switch offset:
    //      0: LDI  R0, 0         (prev = 0)
    //      1: LDI  R1, 1         (curr = 1)
    //      2: OUT  R1            (display initial 1)
    //      3: MOV  R2, R1        (loop: R2 = curr)
    //      4: ADD  R2, R0        (R2 = curr + prev)
    //      5: MOV  R0, R1        (prev = curr)
    //      6: MOV  R1, R2        (curr = next)
    //      7: IN   R3            (R3 = {4'b0, gpio_in[3:0]})
    //      8: ADD  R2, R3        (display value = Fib + switch offset)
    //      9: OUT  R2            (update gpio_out[7:0] & seg_out[6:0])
    //     10: JMP  3             (repeat endlessly)
    // -------------------------------------------------------------------------
    reg  [5:0]  pc;
    reg  [11:0] demo_rom_inst;

    assign pc_addr = pc;

    always @(*) begin
        case (pc[3:0])
            4'd0:    demo_rom_inst = 12'b0001_00_00_0000; // LDI  R0, 0
            4'd1:    demo_rom_inst = 12'b0001_01_00_0001; // LDI  R1, 1
            4'd2:    demo_rom_inst = 12'b1101_00_01_0000; // OUT  R1
            4'd3:    demo_rom_inst = 12'b0011_10_01_0000; // MOV  R2, R1
            4'd4:    demo_rom_inst = 12'b0100_10_00_0000; // ADD  R2, R0
            4'd5:    demo_rom_inst = 12'b0011_00_01_0000; // MOV  R0, R1
            4'd6:    demo_rom_inst = 12'b0011_01_10_0000; // MOV  R1, R2
            4'd7:    demo_rom_inst = 12'b1100_11_00_0000; // IN   R3
            4'd8:    demo_rom_inst = 12'b0100_10_11_0000; // ADD  R2, R3
            4'd9:    demo_rom_inst = 12'b1101_00_10_0000; // OUT  R2
            4'd10:   demo_rom_inst = 12'b1110_00_001010 & 12'hF03; // placeholder cleared below
            default: demo_rom_inst = 12'b1110_00_000011; // JMP  3
        endcase
        // Clean explicit instruction 10 = JMP 3
        if (pc[3:0] == 4'd10)
            demo_rom_inst = 12'b1110_00_000011; // JMP 3
    end

    wire [11:0] fetched_inst = ext_rom_en ? inst_in : demo_rom_inst;

    // -------------------------------------------------------------------------
    // 3. Architectural State: IR, 2-Cycle Phase, 4 x 8-bit Register File
    // -------------------------------------------------------------------------
    reg        exec_phase; // 0 = FETCH, 1 = EXECUTE
    reg [11:0] ir;
    reg [7:0]  rf0;
    reg [7:0]  rf1;
    reg [7:0]  rf2;
    reg [7:0]  rf3;

    wire [3:0] op    = ir[11:8];
    wire [1:0] rd    = ir[7:6];
    wire [1:0] rs    = ir[5:4];
    wire [3:0] imm4  = ir[3:0];
    wire [5:0] addr6 = ir[5:0];

    reg [7:0] rd_val;
    reg [7:0] rs_val;

    always @(*) begin
        case (rd)
            2'd0: rd_val = rf0;
            2'd1: rd_val = rf1;
            2'd2: rd_val = rf2;
            2'd3: rd_val = rf3;
        endcase
        case (rs)
            2'd0: rs_val = rf0;
            2'd1: rs_val = rf1;
            2'd2: rs_val = rf2;
            2'd3: rs_val = rf3;
        endcase
    end

    // -------------------------------------------------------------------------
    // 4. Combinational 8-bit ALU & Control Decode
    // -------------------------------------------------------------------------
    reg [7:0] alu_res;
    reg       alu_c;
    reg       upd_z;
    reg       upd_c;
    reg       wr_rf;
    reg       wr_out;
    reg [5:0] next_pc;

    wire [8:0] add_full = {1'b0, rd_val} + {1'b0, rs_val};
    wire [8:0] sub_full = {1'b0, rd_val} - {1'b0, rs_val};

    always @(*) begin
        alu_res = rd_val;
        alu_c   = flag_c;
        upd_z   = 1'b0;
        upd_c   = 1'b0;
        wr_rf   = 1'b0;
        wr_out  = 1'b0;
        next_pc = pc + 6'd1;

        case (op)
            4'b0000: begin // NOP
                next_pc = pc + 6'd1;
            end
            4'b0001: begin // LDI Rd, imm4
                alu_res = {4'b0000, imm4};
                wr_rf   = 1'b1;
                upd_z   = 1'b1;
            end
            4'b0010: begin // LDIH Rd, imm4
                alu_res = {imm4, rd_val[3:0]};
                wr_rf   = 1'b1;
                upd_z   = 1'b1;
            end
            4'b0011: begin // MOV Rd, Rs
                alu_res = rs_val;
                wr_rf   = 1'b1;
                upd_z   = 1'b1;
            end
            4'b0100: begin // ADD Rd, Rs
                alu_res = add_full[7:0];
                alu_c   = add_full[8];
                wr_rf   = 1'b1;
                upd_z   = 1'b1;
                upd_c   = 1'b1;
            end
            4'b0101: begin // SUB Rd, Rs
                alu_res = sub_full[7:0];
                alu_c   = sub_full[8];
                wr_rf   = 1'b1;
                upd_z   = 1'b1;
                upd_c   = 1'b1;
            end
            4'b0110: begin // AND Rd, Rs
                alu_res = rd_val & rs_val;
                wr_rf   = 1'b1;
                upd_z   = 1'b1;
            end
            4'b0111: begin // OR Rd, Rs
                alu_res = rd_val | rs_val;
                wr_rf   = 1'b1;
                upd_z   = 1'b1;
            end
            4'b1000: begin // XOR Rd, Rs
                alu_res = rd_val ^ rs_val;
                wr_rf   = 1'b1;
                upd_z   = 1'b1;
            end
            4'b1001: begin // SHL Rd
                alu_res = {rd_val[6:0], 1'b0};
                alu_c   = rd_val[7];
                wr_rf   = 1'b1;
                upd_z   = 1'b1;
                upd_c   = 1'b1;
            end
            4'b1010: begin // SHR Rd
                alu_res = {1'b0, rd_val[7:1]};
                alu_c   = rd_val[0];
                wr_rf   = 1'b1;
                upd_z   = 1'b1;
                upd_c   = 1'b1;
            end
            4'b1011: begin // CMP Rd, Rs
                alu_res = sub_full[7:0];
                alu_c   = sub_full[8];
                upd_z   = 1'b1;
                upd_c   = 1'b1;
            end
            4'b1100: begin // IN Rd
                alu_res = {4'b0000, gpio_in};
                wr_rf   = 1'b1;
                upd_z   = 1'b1;
            end
            4'b1101: begin // OUT Rs
                wr_out  = 1'b1;
            end
            4'b1110: begin // JMP addr6
                next_pc = addr6;
            end
            4'b1111: begin // JZ addr6
                next_pc = flag_z ? addr6 : (pc + 6'd1);
            end
        endcase
    end

    wire next_z = (alu_res == 8'h00);

    // -------------------------------------------------------------------------
    // 5. Sequential State & Register Update
    // -------------------------------------------------------------------------
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            exec_phase <= 1'b0;
            pc         <= 6'd0;
            ir         <= 12'd0;
            rf0        <= 8'd0;
            rf1        <= 8'd0;
            rf2        <= 8'd0;
            rf3        <= 8'd0;
            gpio_out   <= 8'd0;
            flag_z     <= 1'b0;
            flag_c     <= 1'b0;
        end else if (cpu_ce) begin
            if (!exec_phase) begin
                ir         <= fetched_inst;
                exec_phase <= 1'b1;
            end else begin
                pc         <= next_pc;
                exec_phase <= 1'b0;
                if (wr_rf) begin
                    case (rd)
                        2'd0: rf0 <= alu_res;
                        2'd1: rf1 <= alu_res;
                        2'd2: rf2 <= alu_res;
                        2'd3: rf3 <= alu_res;
                    endcase
                end
                if (wr_out)
                    gpio_out <= rs_val;
                if (upd_z)
                    flag_z <= next_z;
                if (upd_c)
                    flag_c <= alu_c;
            end
        end
    end

    // -------------------------------------------------------------------------
    // 6. Common-Cathode 7-Segment Hex Decoder ({g, f, e, d, c, b, a})
    // -------------------------------------------------------------------------
    reg [6:0] seg_dec;
    assign seg_out = seg_dec;

    always @(*) begin
        case (gpio_out[3:0])
            4'h0: seg_dec = 7'b0111111; // 0
            4'h1: seg_dec = 7'b0000110; // 1
            4'h2: seg_dec = 7'b1011011; // 2
            4'h3: seg_dec = 7'b1001111; // 3
            4'h4: seg_dec = 7'b1100110; // 4
            4'h5: seg_dec = 7'b1101101; // 5
            4'h6: seg_dec = 7'b1111101; // 6
            4'h7: seg_dec = 7'b0000111; // 7
            4'h8: seg_dec = 7'b1111111; // 8
            4'h9: seg_dec = 7'b1101111; // 9
            4'hA: seg_dec = 7'b1110111; // A
            4'hB: seg_dec = 7'b1111100; // b
            4'hC: seg_dec = 7'b0111001; // C
            4'hD: seg_dec = 7'b1011110; // d
            4'hE: seg_dec = 7'b1111001; // E
            4'hF: seg_dec = 7'b1110001; // F
        endcase
    end

endmodule
