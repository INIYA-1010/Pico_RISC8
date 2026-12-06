`timescale 1ns / 1ps

module tb_pico_risc8_postlay;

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

    initial begin
        $sdf_annotate("/labroot/OpenLane/Pico_RISC8/8_signoff_timing_spef/pico_risc8_rt.sdf", uut, , , "TYPICAL");
    end

    // 33.33 MHz clock (30 ns period)
    initial clk = 1'b0;
    always #15 clk = ~clk;

    reg [11:0] ext_rom [0:63];
    always @(*) begin
        inst_in = ext_rom[pc_addr];
    end

    integer errors = 0;
    integer i;

    task check_eq(input [255:0] label, input [31:0] got, input [31:0] exp);
        begin
            if (got !== exp) begin
                $display("[SDF-FAIL] %0s at %0t: got=0x%0h exp=0x%0h", label, $time, got, exp);
                errors = errors + 1;
            end else begin
                $display("[SDF-PASS] %0s = 0x%0h", label, got);
            end
        end
    endtask

    initial begin
        for (i = 0; i < 64; i = i + 1)
            ext_rom[i] = 12'h000;

        rst_n      = 1'b0;
        mode_slow  = 1'b0;
        step_btn   = 1'b0;
        ext_rom_en = 1'b0;
        gpio_in    = 4'h0;

        #100;
        @(negedge clk);
        rst_n = 1'b1;

        // Test 1: Built-in Demo ROM (Fibonacci + Switch offset)
        repeat (6) @(posedge clk); #5.0;
        check_eq("SDF Demo init gpio_out", gpio_out, 8'd1);
        check_eq("SDF Demo seg_out(1)", seg_out, 7'b0000110);

        repeat (14) @(posedge clk); #5.0;
        check_eq("SDF Demo Fib step 1", gpio_out, 8'd1);

        repeat (16) @(posedge clk); #5.0;
        check_eq("SDF Demo Fib step 2", gpio_out, 8'd2);

        repeat (16) @(posedge clk); #5.0;
        check_eq("SDF Demo Fib step 3", gpio_out, 8'd3);

        @(posedge clk); #2.5;
        gpio_in = 4'd5;
        repeat (15) @(posedge clk); #5.0;
        check_eq("SDF Demo Fib(5)+Switch(5)", gpio_out, 8'd10);
        check_eq("SDF Demo seg_out(A)", seg_out, 7'b1110111);

        // Test 2: External Program (All 16 Instructions)
        ext_rom[0]  = 12'b0000_00_00_0000;
        ext_rom[1]  = 12'b0001_00_00_0101;
        ext_rom[2]  = 12'b0010_00_00_1010;
        ext_rom[3]  = 12'b1101_00_00_0000;
        ext_rom[4]  = 12'b0001_01_00_0011;
        ext_rom[5]  = 12'b0011_10_00_0000;
        ext_rom[6]  = 12'b0100_10_01_0000;
        ext_rom[7]  = 12'b0101_10_01_0000;
        ext_rom[8]  = 12'b0110_10_01_0000;
        ext_rom[9]  = 12'b0111_10_01_0000;
        ext_rom[10] = 12'b1000_10_01_0000;
        ext_rom[11] = 12'b1111_00_001101;
        ext_rom[12] = 12'b0001_10_00_1111;
        ext_rom[13] = 12'b1100_11_00_0000;
        ext_rom[14] = 12'b1001_11_00_0000;
        ext_rom[15] = 12'b1010_11_00_0000;
        ext_rom[16] = 12'b0001_01_00_1100;
        ext_rom[17] = 12'b1011_11_01_0000;
        ext_rom[18] = 12'b1101_00_11_0000;
        ext_rom[19] = 12'b1110_00_010011;

        rst_n = 1'b0;
        ext_rom_en = 1'b1;
        gpio_in = 4'hC;
        #100;
        @(negedge clk);
        rst_n = 1'b1;

        repeat (8) @(posedge clk); #5.0;
        check_eq("SDF Ext LDI+LDIH gpio_out", gpio_out, 8'hA5);

        repeat (28) @(posedge clk); #5.0;
        check_eq("SDF Ext ALU+JZ+SHL+SHR+IN+CMP", gpio_out, 8'h0C);
        check_eq("SDF Ext flag_z", flag_z, 1'b1);
        check_eq("SDF Ext flag_c", flag_c, 1'b0);
        check_eq("SDF Ext seg_out(C)", seg_out, 7'b0111001);

        // Test 3: Slow Mode + Single Step
        rst_n = 1'b0;
        mode_slow = 1'b1;
        ext_rom_en = 1'b0;
        gpio_in = 4'h0;
        #100;
        @(negedge clk);
        rst_n = 1'b1;
        repeat (4) @(posedge clk); #5.0;
        check_eq("SDF Slow idle pc=0", pc_addr, 6'd0);

        for (i = 0; i < 6; i = i + 1) begin
            @(negedge clk); step_btn = 1'b1;
            repeat (3) @(posedge clk);
            @(negedge clk); step_btn = 1'b0;
            repeat (2) @(posedge clk);
        end
        #5.0;
        check_eq("SDF Step Demo OUT=1", gpio_out, 8'd1);
        check_eq("SDF Step PC=3", pc_addr, 6'd3);

        if (errors == 0)
            $display("PICO_RISC8_SDF_PASS: ALL TESTS PASSED (errors=0)");
        else
            $display("PICO_RISC8_SDF_FAIL: errors=%0d", errors);
        $finish;
    end

endmodule
