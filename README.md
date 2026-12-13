# Agilent E4433B display converter

The original LCD on the Agilent E4433B RF signal generator started to malfunction. It initially showed some content, but eventually went blank apart from a few straight horizontal lines.

This project uses a Sipeed Tang Nano 9K to drive an 800 × 480 RGB TFT from the E4433B's original monochrome LCD signals. A daughterboard shifts the instrument signals to 3.3 V before they reach the FPGA. The converter reconstructs the captured 640 × 326 dual-scan image and centers it on the replacement display. It switches between two frame buffers at the LCD frame boundary.

## Run the simulation

Install Icarus Verilog and run these commands from the repository root:

```sh
iverilog -u -g2012 -s tb_converter_top -o converter_test.vvp converter_fpga/rtl/converter_top.v converter_fpga/sim/tb_converter_top.v
vvp converter_test.vvp
```

The testbench checks startup blanking, rejection of incomplete source lines, pixel order in both halves of the image, and buffer access and swapping. The last check prints `PASS: all converter top-level checks`.

## FPGA build and hardware

- Open [converter.gprj](converter_fpga/converter.gprj) in Gowin EDA and select `converter_top` as the top module. See the [FPGA build notes](converter_fpga/README.md) for device, pin constraints, and memory sizing.
- See the [daughterboard pinout](Daughterboard_pinout.md) for the proposed level shifter connections and the [display signal format](Display_signal_format.md) for the timing measured from the original LCD interface.
- See the [project plan](Project_plan.md) for panel selection and hardware bring-up.

RTL simulation has passed. Gowin synthesis, place and route, and testing on the instrument are pending. Confirm the level shifter timing and TFT pinout before connecting the hardware.

## License

GNU General Public License version 3.0. See [LICENSE](LICENSE).
