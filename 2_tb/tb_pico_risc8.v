`timescale 1ns / 1ps

module tb_pico_risc8;

    reg         clk;
    reg         rst_n;
    reg         mode_slow;
    reg         step_btn;
    reg         ext_rom_en;
    wire [5:0]  pc_addr;
    reg  [11:0] inst_in;
    reg  [3:0]  gpio_in;
    wire [7:0]  gpio_out;
    wire [6:0]  seg_out;
    wire        flag_z;
    wire        flag_c;

    pico_risc8 uut (
        .clk        (clk),
        .rst_n      (rst_n),
        .mode_slow  (mode_slow),
        .step_btn   (step_btn),
        .ext_rom_en (ext_rom_en),
        .pc_addr    (pc_addr),
        .inst_in    (inst_in),
        .gpio_in    (gpio_in),
        .gpio_out   (gpio_out),
        .seg_out    (seg_out),
        .flag_z     (flag_z),
        .flag_c     (flag_c)
    );

    // 33.33 MHz clock (30 ns period)
    initial clk = 1'b0;
    always #15 clk = ~clk;

    // External 64-word program memory for Test 2
    reg [11:0] ext_rom [0:63];
    always @(*) begin
        inst_in = ext_rom[pc_addr];
    end

    integer errors = 0;
    integer i;

    // Human-readable ASCII annotations for GTKWave clarity
    reg [8*12-1:0] tb_test_phase;
    reg [8*8-1:0]  tb_exec_str;
    reg [8*6-1:0]  tb_op_name;

    always @(*) begin
        tb_exec_str = uut.exec_phase ? "EXECUTE " : "FETCH   ";
        case (uut.op)
            4'b0000: tb_op_name = "NOP   ";
            4'b0001: tb_op_name = "LDI   ";
            4'b0010: tb_op_name = "LDIH  ";
            4'b0011: tb_op_name = "MOV   ";
            4'b0100: tb_op_name = "ADD   ";
            4'b0101: tb_op_name = "SUB   ";
            4'b0110: tb_op_name = "AND   ";
            4'b0111: tb_op_name = "OR    ";
            4'b1000: tb_op_name = "XOR   ";
            4'b1001: tb_op_name = "SHL   ";
            4'b1010: tb_op_name = "SHR   ";
            4'b1011: tb_op_name = "CMP   ";
            4'b1100: tb_op_name = "IN    ";
            4'b1101: tb_op_name = "OUT   ";
            4'b1110: tb_op_name = "JMP   ";
            4'b1111: tb_op_name = "JZ    ";
            default: tb_op_name = "???   ";
        endcase
    end

    initial begin
        $dumpfile("/labroot/OpenLane/Pico_RISC8/2_tb/pico_risc8_rtl.vcd");
        $dumpvars(0, tb_pico_risc8);
    end

    task check_eq(input [255:0] label, input [31:0] got, input [31:0] exp);
        begin
            if (got !== exp) begin
                $display("[FAIL] %0s at %0t: got=0x%0h exp=0x%0h", label, $time, got, exp);
                errors = errors + 1;
            end else begin
                $display("[PASS] %0s = 0x%0h", label, got);
            end
        end
    endtask

    initial begin
        for (i = 0; i < 64; i = i + 1)
            ext_rom[i] = 12'h000; // NOP

        rst_n         = 1'b0;
        mode_slow     = 1'b0;
        step_btn      = 1'b0;
        ext_rom_en    = 1'b0;
        gpio_in       = 4'h0;
        tb_test_phase = "RESET       ";

        #100;
        @(negedge clk);
        rst_n = 1'b1;
        tb_test_phase = "1_DEMO_ROM  ";

        // -----------------------------------------------------------------
        // Test 1: Built-in Standalone Demo ROM (ext_rom_en = 0)
        //   Fibonacci: 1, 1, 2, 3, 5, 8 ...
        //   First OUT (pc=2) finishes at cycle 6 (3 instr * 2 clks)
        // -----------------------------------------------------------------
        $display("=== Test 1: Built-in Standalone Demo ROM ===");
        repeat (6) @(posedge clk); #1;
        check_eq("Demo init gpio_out", gpio_out, 8'd1);
        check_eq("Demo seg_out for 1", seg_out, 7'b0000110);

        // Next OUT (pc=9) finishes 7 more instructions = 14 clks -> 1+0 = 1
        repeat (14) @(posedge clk); #1;
        check_eq("Demo Fib step 1", gpio_out, 8'd1);

        // Next loop iteration (8 instr = 16 clks): 1+1 = 2
        repeat (16) @(posedge clk); #1;
        check_eq("Demo Fib step 2", gpio_out, 8'd2);
        check_eq("Demo seg_out for 2", seg_out, 7'b1011011);

        // Next iteration: 1+2 = 3
        repeat (16) @(posedge clk); #1;
        check_eq("Demo Fib step 3", gpio_out, 8'd3);

        // Switch offset test: set gpio_in = 4'd5 -> next Fib = 2+3=5, +5 = 10 (0xA)
        gpio_in = 4'd5;
        repeat (16) @(posedge clk); #1;
        check_eq("Demo Fib(5)+Switch(5)", gpio_out, 8'd10);
        check_eq("Demo seg_out for A", seg_out, 7'b1110111);

        // -----------------------------------------------------------------
        // Test 2: External Program Execution (All 16 Opcodes)
        // -----------------------------------------------------------------
        $display("=== Test 2: External Program (All 16 Instructions) ===");
        ext_rom[0]  = 12'b0000_00_00_0000; // 0: NOP
        ext_rom[1]  = 12'b0001_00_00_0101; // 1: LDI  R0, 5        (R0=0x05)
        ext_rom[2]  = 12'b0010_00_00_1010; // 2: LDIH R0, 0xA      (R0=0xA5)
        ext_rom[3]  = 12'b1101_00_00_0000; // 3: OUT  R0           (OUT=0xA5)
        ext_rom[4]  = 12'b0001_01_00_0011; // 4: LDI  R1, 3        (R1=0x03)
        ext_rom[5]  = 12'b0011_10_00_0000; // 5: MOV  R2, R0       (R2=0xA5)
        ext_rom[6]  = 12'b0100_10_01_0000; // 6: ADD  R2, R1       (R2=0xA8, C=0)
        ext_rom[7]  = 12'b0101_10_01_0000; // 7: SUB  R2, R1       (R2=0xA5, C=0)
        ext_rom[8]  = 12'b0110_10_01_0000; // 8: AND  R2, R1       (R2=0x01)
        ext_rom[9]  = 12'b0111_10_01_0000; // 9: OR   R2, R1       (R2=0x03)
        ext_rom[10] = 12'b1000_10_01_0000; // 10: XOR R2, R1       (R2=0x00, Z=1)
        ext_rom[11] = 12'b1111_00_001101;   // 11: JZ  13           (taken -> 13!)
        ext_rom[12] = 12'b0001_10_00_1111; // 12: LDI R2, 0xF      (SKIPPED!)
        ext_rom[13] = 12'b1100_11_00_0000; // 13: IN  R3           (gpio_in=0xC -> R3=0x0C)
        ext_rom[14] = 12'b1001_11_00_0000; // 14: SHL R3           (R3=0x18)
        ext_rom[15] = 12'b1010_11_00_0000; // 15: SHR R3           (R3=0x0C, C=0)
        ext_rom[16] = 12'b0001_01_00_1100; // 16: LDI R1, 0xC      (R1=0x0C)
        ext_rom[17] = 12'b1011_11_01_0000; // 17: CMP R3, R1       (Z=1, C=0)
        ext_rom[18] = 12'b1101_00_11_0000; // 18: OUT R3           (OUT=0x0C)
        ext_rom[19] = 12'b1110_00_010011;   // 19: JMP 19           (halt loop)

        rst_n         = 1'b0;
        ext_rom_en    = 1'b1;
        gpio_in       = 4'hC;
        tb_test_phase = "RESET       ";
        #80;
        @(negedge clk);
        rst_n = 1'b1;
        tb_test_phase = "2_EXT_16OPS ";

        // Check LDI/LDIH/OUT at instr 3 (4 instr * 2 = 8 clks)
        repeat (8) @(posedge clk); #1;
        check_eq("Ext LDI+LDIH gpio_out", gpio_out, 8'hA5);

        // Execute through instr 18 (14 more instr because pc=12 skipped -> 28 clks)
        repeat (28) @(posedge clk); #1;
        check_eq("Ext ALU+JZ+SHL+SHR+IN+CMP OUT", gpio_out, 8'h0C);
        check_eq("Ext flag_z (from CMP eq)", flag_z, 1'b1);
        check_eq("Ext flag_c", flag_c, 1'b0);
        check_eq("Ext seg_out for C", seg_out, 7'b0111001);

        // -----------------------------------------------------------------
        // Test 3: Slow Mode + Single-Step Button Execution
        // -----------------------------------------------------------------
        $display("=== Test 3: mode_slow=1 + step_btn Single-Step ===");
        rst_n         = 1'b0;
        mode_slow     = 1'b1;
        ext_rom_en    = 1'b0;
        gpio_in       = 4'h0;
        tb_test_phase = "RESET       ";
        #80;
        @(negedge clk);
        rst_n = 1'b1;
        tb_test_phase = "3_STEP_MODE ";
        repeat (4) @(posedge clk); #1;
        check_eq("Slow idle pc stays 0", pc_addr, 6'd0);

        // 6 step pulses execute pc=0, 1, 2 (FETCH+EXEC each)
        for (i = 0; i < 6; i = i + 1) begin
            @(negedge clk); step_btn = 1'b1;
            repeat (3) @(posedge clk);
            @(negedge clk); step_btn = 1'b0;
            repeat (2) @(posedge clk);
        end
        #1;
        check_eq("Single-step Demo OUT", gpio_out, 8'd1);
        check_eq("Single-step PC advanced to 3", pc_addr, 6'd3);

        if (errors == 0)
            $display("PICO_RISC8_RTL_PASS: ALL TESTS PASSED (errors=0)");
        else
            $display("PICO_RISC8_RTL_FAIL: errors=%0d", errors);
        $finish;
    end

endmodule
