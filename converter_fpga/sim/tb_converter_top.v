`timescale 1ns/1ps

module tb_converter_top;
    // Two groups per line and two lines per half make an 8 x 4 test image.
    localparam integer GROUPS_PER_LINE = 2;
    localparam integer LINES_PER_HALF = 2;
    localparam integer IMAGE_WIDTH = 8;
    localparam integer IMAGE_HEIGHT = 4;
    localparam integer IMAGE_LEFT = 2;
    localparam integer IMAGE_TOP = 1;
    localparam integer LCD_WIDTH = 12;
    localparam integer LCD_HEIGHT = 6;
    localparam integer LCD_LINE_CLOCKS = LCD_WIDTH + 3;
    localparam integer LCD_FRAME_LINES = LCD_HEIGHT + 3;
    localparam integer SOURCE_HOLD_CYCLES = 5;

    localparam [1:0] BLANK_FRAME = 0;
    localparam [1:0] PATTERN_FRAME = 1;
    localparam [1:0] WHITE_FRAME = 2;

    reg board_clk = 0;
    reg reset_n = 0;
    reg source_lp = 0;
    reg source_clk = 0;
    reg source_flm = 0;
    reg [7:0] source_data = 0;

    wire lcd_clk;
    wire lcd_de;
    wire lcd_backlight;
    wire [4:0] lcd_red;
    wire [5:0] lcd_green;
    wire [4:0] lcd_blue;

    // The test uses a faster simulation clock and preserves the source hold times in cycles.
    always #5 board_clk = ~board_clk;

    converter_top #(
        .GROUPS(GROUPS_PER_LINE),
        .ROWS(LINES_PER_HALF),
        .H_ACTIVE(LCD_WIDTH),
        .H_FRONT(1),
        .H_SYNC(1),
        .H_BACK(1),
        .V_ACTIVE(LCD_HEIGHT),
        .V_FRONT(1),
        .V_SYNC(1),
        .V_BACK(1),
        .X_OFFSET(IMAGE_LEFT),
        .Y_OFFSET(IMAGE_TOP)
    ) dut (
        .clk_27m(board_clk),
        .reset_n(reset_n),
        .src_data(source_data),
        .src_lp(source_lp),
        .src_clk(source_clk),
        .src_flm(source_flm),
        .lcd_clk(lcd_clk),
        .lcd_de(lcd_de),
        .lcd_hsync(),
        .lcd_vsync(),
        .lcd_bl(lcd_backlight),
        .lcd_r(lcd_red),
        .lcd_g(lcd_green),
        .lcd_b(lcd_blue)
    );

    // Drive source signals on falling edges, away from the FPGA sampling edge.
    task automatic wait_board_cycles(input integer cycles);
        repeat (cycles) @(negedge board_clk);
    endtask

    task automatic pulse_frame_marker;
        source_flm = 1;
        wait_board_cycles(SOURCE_HOLD_CYCLES);
        source_flm = 0;
        wait_board_cycles(SOURCE_HOLD_CYCLES);
    endtask

    task automatic pulse_line_marker;
        source_lp = 1;
        wait_board_cycles(SOURCE_HOLD_CYCLES);
        source_lp = 0;
        wait_board_cycles(SOURCE_HOLD_CYCLES);
    endtask

    task automatic send_pixel_group(input [7:0] pixels);
        source_data = pixels;
        wait_board_cycles(SOURCE_HOLD_CYCLES);
        source_clk = 1;
        wait_board_cycles(SOURCE_HOLD_CYCLES);
        source_clk = 0;
        wait_board_cycles(SOURCE_HOLD_CYCLES);
    endtask

    task automatic send_source_frame(
        input [7:0] line0_left,
        input [7:0] line0_right,
        input [7:0] line1_left,
        input [7:0] line1_right
    );
        pulse_frame_marker();
        send_pixel_group(line0_left);
        send_pixel_group(line0_right);
        pulse_line_marker();
        send_pixel_group(line1_left);
        send_pixel_group(line1_right);
    endtask

    // Golden LCD rows, left to right, for the 91 62 / 34 c8 source bytes.
    function automatic [7:0] expected_pattern_row(input integer image_y);
        case (image_y)
            0: expected_pattern_row = 8'b1000_0100; // Upper half, line 0
            1: expected_pattern_row = 8'b0010_0001; // Upper half, line 1
            2: expected_pattern_row = 8'b1001_0110; // Lower half, line 0
            3: expected_pattern_row = 8'b1100_0011; // Lower half, line 1
            default: expected_pattern_row = 8'b0;
        endcase
    endfunction

    task automatic check_next_lcd_frame(input [1:0] expected_frame);
        integer x, y;
        integer read_count;
        integer expected_reads;
        reg [7:0] pattern_row;
        reg expected_de;
        reg expected_pixel;

        // Align to the next raster origin. Check the pins on the LCD sampling edge
        // after the board clock has launched the pixel for that coordinate.
        @(negedge board_clk);
        while (dut.h != 0 || dut.v != 0)
            @(negedge board_clk);

        read_count = 0;
        expected_reads = expected_frame == BLANK_FRAME ? 0 : GROUPS_PER_LINE * IMAGE_HEIGHT;
        for (y = 0; y < LCD_FRAME_LINES; y = y + 1) begin
            pattern_row = expected_pattern_row(y - IMAGE_TOP);
            for (x = 0; x < LCD_LINE_CLOCKS; x = x + 1) begin
                expected_de = x < LCD_WIDTH && y < LCD_HEIGHT;
                expected_pixel = 0;
                if (x >= IMAGE_LEFT && x < IMAGE_LEFT + IMAGE_WIDTH &&
                    y >= IMAGE_TOP && y < IMAGE_TOP + IMAGE_HEIGHT) begin
                    if (expected_frame == WHITE_FRAME)
                        expected_pixel = 1;
                    else if (expected_frame == PATTERN_FRAME)
                        expected_pixel = pattern_row[7 - (x - IMAGE_LEFT)];
                end

                @(posedge board_clk);
                if (dut.read_bank0 || dut.read_bank1)
                    read_count = read_count + 1;
                @(posedge lcd_clk);
                if (lcd_de !== expected_de)
                    $fatal(1, "LCD DE at (%0d,%0d): expected %b, got %b",
                           x, y, expected_de, lcd_de);
                if ({lcd_red, lcd_green, lcd_blue} !== {16{expected_pixel}})
                    $fatal(1, "Frame %0d pixel (%0d,%0d): expected %b, got RGB %h/%h/%h",
                           expected_frame, x, y, expected_pixel, lcd_red, lcd_green, lcd_blue);
                if (lcd_backlight !== (expected_frame != BLANK_FRAME))
                    $fatal(1, "Frame %0d: unexpected backlight level at (%0d,%0d)",
                           expected_frame, x, y);
            end
        end
        if (read_count != expected_reads)
            $fatal(1, "Frame %0d: expected %0d RAM reads, got %0d",
                   expected_frame, expected_reads, read_count);
    endtask

    // A completed source frame can become visible only at the LCD frame boundary.
    reg previous_bank;
    reg previous_valid;
    reg at_frame_boundary;
    always @(posedge board_clk) begin
        if (reset_n && dut.read_bank0 && dut.read_bank1)
            $fatal(1, "Both framebuffers were read on the same clock");
        if (reset_n && ((dut.read_bank0 && dut.write_bank0) ||
                        (dut.read_bank1 && dut.write_bank1)))
            $fatal(1, "A framebuffer was read and written on the same clock");

        previous_bank = dut.display_bank;
        previous_valid = dut.display_valid;
        at_frame_boundary = dut.h == LCD_LINE_CLOCKS - 1 && dut.v == LCD_FRAME_LINES - 1;
        #1; // Wait for the framebuffer state to update.
        if (reset_n && !at_frame_boundary &&
            (dut.display_bank !== previous_bank || dut.display_valid !== previous_valid))
            $fatal(1, "Displayed framebuffer changed mid-frame at (%0d,%0d)", dut.h, dut.v);
    end

    initial begin
        wait_board_cycles(4);
        reset_n = 1;
        check_next_lcd_frame(BLANK_FRAME);
        $display("PASS: LCD stays black before the first complete frame");

        pulse_frame_marker();
        send_pixel_group(8'hff);
        pulse_line_marker(); // Only one of the required two groups was sent.
        check_next_lcd_frame(BLANK_FRAME);
        if (dut.pending !== 1'b0 || dut.display_valid !== 1'b0)
            $fatal(1, "Incomplete source line was accepted");
        $display("PASS: incomplete source line is rejected");

        send_source_frame(8'h91, 8'h62, 8'h34, 8'hc8);
        check_next_lcd_frame(PATTERN_FRAME);
        $display("PASS: expected pixels appear in both halves, with black borders");

        send_source_frame(8'hff, 8'hff, 8'hff, 8'hff);
        check_next_lcd_frame(WHITE_FRAME);
        if (dut.display_bank !== 1'b1)
            $fatal(1, "Expected the second frame in framebuffer bank 1");
        $display("PASS: the second frame replaces the first at an LCD frame boundary");

        $display("PASS: all converter top-level checks");
        $finish;
    end

    initial begin
        #100_000;
        $fatal(1, "Test timed out waiting for the source or LCD raster");
    end
endmodule
