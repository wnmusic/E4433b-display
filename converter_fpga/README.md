# E4433B converter FPGA prototype

Open `converter.gprj` in Gowin EDA and select `converter_top` as the top module. The target is the Tang Nano 9K, GW1NR-LV9QN88PC6/I5. The source, pin constraints, 27 MHz clock constraint and a self-checking top-level testbench are included. The reduced-size Icarus Verilog test passed. Gowin license verification blocked synthesis and place and route, so resource fit and timing remain unverified. Hardware bring-up is pending.

## Operation

The 27 MHz oscillator samples the level-shifted source clock, LP, FLM and data. The design starts a frame on an FLM rising edge, stores 160 groups per line for 163 lines, and maps D0 through D3 left-to-right in the top half and D4 through D7 in the bottom half. LP rising edges advance the line. The result is a provisional 640 × 326 monochrome image, centered at (80, 77) within an 800 × 480 raster. The two 26,080-byte frame buffers alternate on an output frame boundary. A pending frame blocks acquisition until the display accepts it. The last valid frame remains visible if the source stops.

Scanout reads only the display bank and fetches each byte once per four output pixels. Capture writes to the other bank. Each bank has a single address port, so a read and a write to that bank cannot occur on the same edge. Scanout does not issue reads before the first complete frame or outside the source image area.

The clock and data inputs are oversampled, not captured directly by the source clock. Their actual timing and phase after the level shifters must be tested; this method does not guarantee data coherence without an adequate setup and hold window. Captures use the synchronized clock's rising edge, whereas the earlier scope reconstruction sampled about 80 ns later. Test against the recorded image. A line that ends before 160 groups is rejected; the final line is considered complete immediately on its 160th group. Additional trailing clocks on that last line are not checked.

The pixel clock is 27 MHz and the initial timing is 800 active + 40 front + 48 sync + 88 back clocks and 480 active + 13 front + 3 sync + 29 back lines, giving approximately 48.7 Hz. HSYNC and VSYNC are active low; display data is enabled high. The TFT receives the inverted 27 MHz clock, with data launched on the FPGA clock rising edge. These settings are placeholders and must be checked against the actual BX203V114C-40P specification and the board-to-panel wiring. The backlight control uses pin 86 and turns on after the first complete frame; check its polarity and driver behavior on the actual board.

Press and release the onboard S2 button to reset during bring-up. Pin 4 is also the JTAG-select button; avoid pressing it during programming. ENABLE is not used by this design.

## Input pin allocation

| Signal | Tang header | FPGA pin | Shared function |
| --- | --- | --- | --- |
| D0, D1, D2 | J5-1, J5-2, J5-3 | 38, 37, 36 | microSD; leave card out |
| D3 | J6-11 | 76 | small SPI LCD clock; leave socket unused |
| D4–D7 | J5-5 through J5-8 | 25–28 | GPIO |
| LP, shift clock | J5-9, J5-10 | 29, 30 | GPIO |
| FLM | J6-10 | 77 | small SPI LCD data; leave socket unused |

These are Tang header names, not the E4433B connector labels. LCD RGB565 and control pins follow [Sipeed's example](https://wiki.sipeed.com/hardware/en/tang/Tang-Nano-9K/examples/rgb_screen). The pin 76 allocation replaces the previous pin 39 allocation, and optional ENABLE has no pin. Confirm board revision, header numbering, LCD touch connections, bank voltages, the input level-shifter timing, and the panel's complete FFC pinout before connecting power. Never connect the instrument's 5 V signals or contrast voltage directly to FPGA GPIO.

## Build and verification

1. In Gowin EDA, synthesize and run place and route. Enable the required dual-purpose configuration pins as GPIO where the tool requires it. At 2,048 × 8 bits per block, each 26,080-byte frame takes 13 block RAMs. Two frames would use all 26 of the Tang Nano 9K's block RAMs. Check synthesis to confirm this mapping and check the timing report after routing. The current design uses block RAM. PSRAM is an option if the inferred buffers do not fit or a larger pixel format is needed. [Tang Nano 9K specifications](https://wiki.sipeed.com/hardware/en/tang/Tang-Nano-9K/Nano-9K) · [GW1NR block RAM configurations](https://www.mouser.com/datasheet/2/1033/DS117E-2820893.pdf#page=36)
2. Check the SDC timing report and constrain asynchronous input and output timing appropriately after measuring the interface; `timing.sdc` declares only the oscillator and is not complete sign-off.
3. With Icarus Verilog installed, run from this directory:

   ```text
   iverilog -u -g2012 -s tb_converter_top -o sim/converter_test.vvp rtl/converter_top.v sim/tb_converter_top.v
   vvp sim/converter_test.vvp
   ```

   `-u` compiles each source file as a separate unit. It also avoids an intermittent Windows access violation observed with the installed Icarus 12 development build when using its default preprocessor pipeline.

   The reduced-size test covers startup blanking, rejection of an incomplete line, both source halves and bit order, and a frame-buffer swap. It also checks the number of RAM reads per frame and verifies that a RAM bank never receives a read and a write together. It is a functional test and does not prove timing, resource fit or behavior of the level shifters.
4. Start with independent verified power and check LCD timing and safe signal levels. Compare the live image to the recorded reconstruction; refine the sampling edge, source active boundaries, panel timing, image placement and softkey alignment.
