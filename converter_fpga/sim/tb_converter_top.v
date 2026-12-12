`timescale 1ns/1ps
module tb_converter_top;
  reg clk=0, reset_n=0, src_lp=0, src_clk=0, src_flm=0;
  reg [7:0] src_data=0;
  wire lcd_clk, lcd_de, lcd_hsync, lcd_vsync;
  wire [4:0] lcd_r, lcd_b;
  wire [5:0] lcd_g;
  always #5 clk=~clk;
  converter_top #(.GROUPS(2), .ROWS(2), .H_ACTIVE(12), .H_FRONT(1),
    .H_SYNC(1), .H_BACK(1), .V_ACTIVE(6), .V_FRONT(1), .V_SYNC(1),
    .V_BACK(1), .X_OFFSET(2), .Y_OFFSET(1)) dut (
    .clk_27m(clk), .reset_n(reset_n), .src_data(src_data), .src_lp(src_lp),
    .src_clk(src_clk), .src_flm(src_flm), .lcd_clk(lcd_clk), .lcd_de(lcd_de),
    .lcd_hsync(lcd_hsync), .lcd_vsync(lcd_vsync), .lcd_r(lcd_r), .lcd_g(lcd_g), .lcd_b(lcd_b));
  task delay_cycles(input integer n); begin repeat(n) @(negedge clk); end endtask
  task frame_marker; begin src_flm=1; delay_cycles(5); src_flm=0; delay_cycles(5); end endtask
  task line_marker; begin src_lp=1; delay_cycles(5); src_lp=0; delay_cycles(5); end endtask
  task send_group(input [7:0] value); begin
    src_data=value; delay_cycles(5); src_clk=1; delay_cycles(5); src_clk=0; delay_cycles(5);
  end endtask
  task send_frame(input [7:0] a, input [7:0] b, input [7:0] c, input [7:0] d); begin
    frame_marker; send_group(a); send_group(b); line_marker; send_group(c); send_group(d);
  end endtask
  integer expected, x, y, bit_index, observed=0;
  reg [7:0] byte_value;
  // Values written for the first frame exercise both halves and all four bits.
  always @(posedge clk) begin
    x=dut.h-2; y=dut.v-1;
    expected=0;
    if (reset_n && dut.display_valid && !dut.display_bank && x>=0 && x<8 && y>=0 && y<4) begin
      if ((y%2)==0) byte_value=(x<4) ? 8'h91 : 8'h62;
      else byte_value=(x<4) ? 8'h34 : 8'hc8;
      bit_index=(x%4) + ((y>=2) ? 4 : 0);
      expected=(byte_value >> bit_index) & 1;
      observed=observed+1;
    end
    #1;
    if (reset_n && dut.display_valid && !dut.display_bank && lcd_de &&
        ((lcd_r !== {5{expected[0]}}) || (lcd_g !== {6{expected[0]}}) || (lcd_b !== {5{expected[0]}}))) begin
      $display("FAIL pixel x=%0d y=%0d expected=%0d rgb=%h",x,y,expected,lcd_r); $fatal;
    end
  end
  initial begin
    delay_cycles(4); reset_n=1; delay_cycles(8);
    if (dut.display_valid || lcd_r !== 0) begin $display("FAIL startup"); $fatal; end
    // Incomplete line must not be displayed.
    frame_marker; send_group(8'hff); line_marker; delay_cycles(150);
    if (dut.display_valid || dut.pending) begin $display("FAIL incomplete frame accepted"); $fatal; end
    send_frame(8'h91,8'h62,8'h34,8'hc8);
    wait(dut.display_valid); delay_cycles(160);
    if (observed < 32) begin $display("FAIL image not scanned"); $fatal; end
    // A later complete frame swaps to the other buffer at a display boundary.
    send_frame(8'hff,8'hff,8'hff,8'hff);
    wait(dut.display_bank == 1); delay_cycles(10);
    if (!dut.display_valid) begin $display("FAIL swap"); $fatal; end
    $display("PASS: startup, incomplete line, pixel mapping and frame swap"); $finish;
  end
  initial begin #1000000; $display("FAIL timeout"); $fatal; end
endmodule
