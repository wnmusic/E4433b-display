# Tang Nano 9K level-shifter daughterboard: proposed pinout

**Status: proposed allocation, not a final PCB or verified wiring diagram.** The physical 15-pin instrument FFC pinout, Tang board revision, 40-pin screen compatibility, supply wiring and clearances must be verified before assembly.

## Assembly

The Tang Nano 9K sits above the level-shifter daughterboard and connects to it through the Tang's two side-header rows. The daughterboard accepts the E4433B's **15-pin FFC** through a correctly matched socket. The new screen connects to the Tang's own **40-pin RGB LCD FFC socket**. The 40-pin socket, its latch and the screen ribbon's insertion path must remain unobstructed; check its actual location and cable direction on the received board. Leave the USB-C connector, mounting points and any needed components accessible.

```text
E4433B J5 -- 15-pin FFC --> daughterboard --> Tang Nano 9K --> 40-pin FFC --> 7-inch LCD
                               |                  |
                               +-- 5.2 V supply ->+  [power path still to verify]
                               <-- 3.3 V supply --+
```

Connector contact side, pitch, pin-1 end and numbering must be determined physically. The generated illustration's D-sub connector and placement of the screen socket are not design references.

## Proposed signal allocation

`J5` and `J6` in this table are **Tang Nano header names**, not the E4433B's connector names. The Tang 3.3 V pins listed here avoid the RGB LCD output pins used by Sipeed's display example. Confirm on the exact board and against the screen's FFC pinout.

| Source signal | Shifter channel | Tang header | FPGA package pin | Shared connection |
| --- | --- | --- | --- | --- |
| D0 | U1 A, 3 → 2 | J5-1 | 38 | microSD |
| D1 | U1 B, 5 → 4 | J5-2 | 37 | microSD |
| D2 | U1 C, 7 → 6 | J5-3 | 36 | microSD |
| D3 | U1 D, 9 → 10 | J6-11 | 76 | SPI LCD clock; leave SPI LCD unused |
| D4 | U1 E, 11 → 12 | J5-5 | 25 | — |
| D5 | U1 F, 14 → 15 | J5-6 | 26 | — |
| D6 | U2 A, 3 → 2 | J5-7 | 27 | — |
| D7 | U2 B, 5 → 4 | J5-8 | 28 | — |
| LP | U2 C, 7 → 6 | J5-9 | 29 | — |
| Shift clock | U2 D, 9 → 10 | J5-10 | 30 | Check clock routing and timing |
| FLM | U2 E, 11 → 12 | J6-10 | 77 | SPI LCD socket |
| ENABLE, if needed | U2 F, 14 → 15 | unassigned | — | Optional; firmware does not use it |

This is a signal mapping, not a verified physical instrument FFC pin numbering. Leave the microSD socket empty and the small SPI LCD socket unused. The remaining SD signals have onboard connections and pull-ups; check the actual schematic and ensure the level-shifter outputs can drive the attached load. The FPGA will not require an SD card to load the converter design when its nonvolatile configuration memory has been programmed.

## Level-shifter concept

The user selected **MC14504B**: two non-inverting six-channel level shifters cover D0–D7, LP, shift clock, FLM and optional ENABLE. For each device VCC (pin 1) sets the input side and VDD (pin 16) the output side; the proposed CMOS-mode connection is VCC to the verified 5.2 V source rail, VDD to the Tang 3.3 V rail, VSS pin 8 and MODE pin 13 to ground. Confirm actual input levels, ground and supply operating limits. The current onsemi datasheet lists down-translation but does not provide switching limits for this exact 5.2 V → 3.3 V condition. Its 10 V → 5 V example has high-to-low delay up to 370 ns and low-to-high up to 550 ns with 50 pF at 25 °C; those are not predictions for 5.2 V → 3.3 V. The captured shift clock has roughly 406 ns period and 200 ns high time, so this device is **not yet demonstrated suitable**, and propagation delay mismatch may destroy setup/hold margin. Prototype and scope all relevant timing, or obtain guaranteed timing from the manufacturer before committing to PCB fabrication.

Connect supply decoupling near each IC. If ENABLE is unused, tie its input to a defined permitted level and leave its output open according to the chosen datasheet. Confirm startup and unpowered behaviour with both rails, FPGA input limits and transient voltage before hookup. The table includes MC14504B package input/output numbers; confirm them and the package against the actual selected manufacturer's datasheet before layout. See https://www.onsemi.com/download/data-sheet/pdf/mc14504b-d.pdf.

## Power and ground — proposed, not verified

| Connection | Proposed role |
| --- | --- |
| Motherboard 5.2 V | Feed the Tang Nano through the daughterboard's power path |
| Tang J6-18 | +5 V board rail, candidate power input; verify actual board and current path |
| Tang J6-23 | Common ground, candidate; verify actual board |
| Tang J6-24 | 3.3 V output to power both level-shifter ICs, candidate; verify actual board and current capability |

The user identifies motherboard 5.2 V at **J1 pin 5**. The service-guide reference uses **A14 J21 pin 5**, and the user calls the instrument-facing connector **J5**. These references may refer to different points or numbering systems: do not equate them until continuity and physical connector details have been checked. Determine the correct instrument ground and 15-pin FFC pinout. The original negative LCD contrast voltage is not a logic or power connection to the daughterboard and must remain isolated.

Check power sequencing and ensure a USB connection during programming cannot backfeed another 5 V source. Include appropriate protection or isolation after reviewing the board schematic. Measure complete system current and verify motherboard supply capacity.

## Checks before layout and fabrication

1. Confirm the instrument's 15 FFC contacts and pin-1 orientation, including D0–D7, FLM, LP, shift clock, optional ENABLE, ground, 5.2 V and contrast voltage; compare with the actual instrument.
2. Confirm Tang header numbering and bank voltages on the actual revision; verify pin 30 is suitable for shift-clock capture and placement/timing.
3. Compare every 40-pin FFC contact and voltage for the BX203V114C-40P against the Tang socket. Verify insertion direction, 3.3 V supply and backlight-driver compatibility; do not assume the LCD cable is directly compatible based on contact count.
4. Measure Tang and daughterboard dimensions, underside component height, header length, socket latch and ribbon bend/exit path, USB-C and mechanical mounting clearance.
5. Test the powered shifter's output logic, current and signal integrity, including loss of either 5 V or 3.3 V, before connecting to FPGA inputs.

## References

- Tang Nano 9K schematic: https://iot-kmutnb.github.io/blogs/fpga/tang_nano_boards/tang_nano_9k_schematic.pdf
- Sipeed RGB output pin example: https://wiki.sipeed.com/hardware/en/tang/Tang-Nano-9K/examples/rgb_screen
- MC14504B datasheet: https://www.onsemi.com/download/data-sheet/pdf/mc14504b-d.pdf
