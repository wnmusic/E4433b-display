# E4433B display replacement: project plan

## Goal

Replace the faulty original LCD with an affordable 7-inch colour TFT and a converter, fitted behind the instrument's existing bezel. Preserve legibility and alignment between screen menu labels and the physical softkeys. Prefer off-the-shelf hardware; the current Tang Nano 9K candidate requires custom converter firmware and input conditioning, so it is not a ready-made converter.

## Current decisions and evidence

- The user confirmed that the picture reconstructed from the recorded LCD signals matches the instrument screen. This makes a panel or panel-driver fault a strong possibility; the exact fault is not established.
- The four data-pair acquisitions indicate a dual-scan format: D0–D3 for the upper half and D4–D7 for the lower half, with 160 clock pulses per line period and 163 line periods per frame. This produces a provisional 640 × 326 sampled raster at about 80.3 frames/s. Actual visible boundaries, pixel sampling edge and temporal greyscale need further verification.
- The candidate display is BX203V114C-40P, 7-inch 800 × 480 RGB, 40-pin FPC. Its datasheet gives a 165 × 100 × 3.5 mm module and 153.84 × 85.63 mm active area. The user's maximum overall screen height is 122 mm. The original visible area was measured at approximately 190 × 93 mm.
- The user proposes retaining the existing bezel and fitting a new smaller insert inside it. A PETG insert with removable rear clips and thin protective pads is the initial mechanical concept. See `bezel_concept.svg`.
- The Tang Nano 9K is the candidate converter board. Its suitability for simultaneous capture and display remains to be proven, especially pin allocation, panel compatibility, memory operation and firmware.
- The user reports that the 5.2 V power rail is on J1 pin 5. The service-guide reference elsewhere uses A14 J21 pin 5; reconcile the connector labels and physical numbering before wiring. 5.2 V is within the Tang Nano 9K's 5 V ±10% USB-C specification; available current, ground, wiring, protection and electrical noise must still be verified.

## Proposed system

```text
E4433B motherboard J5
  │  D0–D7, FLM, LP, shift clock
  ▼
Level-shifter board: 5 V signals → 3.3 V signals
  │
  ▼
Tang Nano 9K: capture → frame buffer → RGB output
  │  40-pin LCD connection, subject to pinout and power verification
  ▼
BX203V114C-40P 7-inch screen
```

**Power:** the motherboard's 5.2 V rail is the intended source for the Tang Nano 9K. Its onboard backlight driver is the initial candidate for the screen LEDs; verify the driver and screen current, power wiring and USB isolation before connection.

Verify J5's physical location, pin numbering and relationship to the earlier J1 and service-guide A14 J21 references before wiring. The TFT and original LCD use different interfaces. No connection should be made based solely on connector pin count. Isolate the original negative contrast supply from all converter and TFT logic.

### Daughterboard input allocation: 3.3 V proposal

The daughterboard may connect to **both** Tang Nano header rows, so a single-row allocation and a separate 1.8 V regulator are no longer required. The screen is intended to use the onboard 40-pin FFC connector. Tang J5 and J6 below are board header designators; they are not the E4433B's connector labels.

| Tang header position | FPGA package pin | Proposed signal | Shared function |
| --- | --- | --- | --- |
| J5-1 | 38 | D0 | SD card |
| J5-2 | 37 | D1 | SD card |
| J5-3 | 36 | D2 | SD card |
| J6-11 | 76 | D3 | SPI LCD clock; leave SPI LCD unused |
| J5-5 | 25 | D4 | GPIO |
| J5-6 | 26 | D5 | GPIO |
| J5-7 | 27 | D6 | GPIO |
| J5-8 | 28 | D7 | GPIO |
| J5-9 | 29 | LP | GPIO |
| J5-10 | 30 | Shift clock | GPIO; verify clock routing and timing |
| J6-10 | 77 | FLM | SPI LCD data; leave SPI LCD socket unused |
| Unassigned | — | ENABLE, optional | Not used by the converter |

These are proposed **3.3 V-bank** inputs. The first three require the SD card to remain unused and the SD socket's pull-ups and connections to be checked. The user selected two MC14504B level shifters, with the 5.2 V input supply and Tang 3.3 V output supply. Their speed for the approximately 2.46 MHz source clock at these voltages is not yet established: the datasheet does not guarantee switching times for this voltage combination, and slower specified operating examples warrant a scope test before committing to PCB fabrication. See `Daughterboard_pinout.md`. Verify the actual board revision, electrical loading, clock constraints, screen FFC pinout and synthesis/place-and-route before treating this as a final pinout.

The user specifies **5.2 V from the motherboard via the daughterboard to power the Tang**, and **3.3 V from the Tang to power the level shifter**. On the cited schematic, Tang J6-18 is +5 V, J6-23 is ground and J6-24 is +3.3 V. Verify those contacts and the suitability of supplying 5.2 V via J6-18 on the actual board, available current, startup behaviour and USB backfeed protection before connection. Do not connect 5.2 V to any FPGA GPIO. The daughterboard must not obstruct the LCD ribbon, USB, mounting holes or other required hardware.

References: https://iot-kmutnb.github.io/blogs/fpga/tang_nano_boards/tang_nano_9k_schematic.pdf and https://learn.lushaylabs.com/getting-setup-with-the-tang-nano-9k/ .

## Stage 1 — Verify components and interfaces

1. Obtain or confirm the exact Tang Nano 9K board revision and BX203V114C-40P screen model. Check the screen's complete 40-pin signal assignment, FPC pitch, contact side and orientation against the board schematic. Verify screen timing and whether HSYNC and VSYNC are needed; do not assume settings from the unrelated 50-pin AT080TN64.
2. Resolve the screen datasheet's 2.8 V VCC and 3.3 V VDD figures against the screen supplier's documentation and the board's output. The datasheet lists internal gate voltages but does not expose VGH/VGL in its 40-pin table; do not connect external gate rails without confirmation.
3. Check the Tang backlight driver against the screen's nominal approximately 21 V / 40 mA LED backlight. The board schematic and a preliminary driver datasheet suggest around 19 mA; confirm the actual board and driver. Evaluate brightness before considering an appropriate separate driver. Avoid modifying component values without reviewing driver limits.
4. Produce a specific FPGA pin allocation for 8 data inputs, FLM, LP, clock and optional ENABLE, plus the selected screen signals. Check 3.3 V versus 1.8 V banks and conflicts with screen, HDMI, SD, configuration and other onboard circuits. Resolve this before ordering interface hardware.

**Exit:** a documented pin and power compatibility table, or a clearly identified adapter or alternative board if the allocation does not fit.

## Stage 2 — Power and input interface

1. Physically verify J5's connector pitch, orientation, ground and pin numbering against the service guide, including the relationship to the J1 pin 5 power reference. Confirm voltage levels and overshoot with the scope; isolate the negative contrast-voltage contact.
2. Design or select a breakout with suitable 5 V-tolerant input buffers to translate the instrument signals to the actual FPGA input-bank voltage. Confirm power-off behaviour, startup and signal integrity.
3. Power the prototype independently for early development and measure complete converter plus backlight current, including startup. Check the motherboard rail's capacity and noise before adopting it. Design the 5.2 V supply connection to prevent unintended current flow between motherboard and USB during programming.

**Exit:** verified connector and level-shifted waveforms, and a documented power arrangement with measured current.

## Stage 3 — Display and input prototypes

1. Bring up the screen using the exact screen's specified timing and a safe, verified power source. Display static patterns and check brightness, colour and viewing angle.
2. Capture source data on the FPGA using the measured shift clock and frame/line markers. Reconstruct a frame and compare it with the existing decoded scope capture and the live instrument. Verify sampling edge, bit order, active boundaries and any frame modulation.
3. Demonstrate stable output from stored captured frames before combining live capture with screen refresh.

**Exit:** readable test image on the screen and correctly decoded live or recorded source frames.

## Stage 4 — Complete converter firmware

1. Implement the dual-scan capture and pixel mapping, safe clock-domain crossing and frame-buffer ownership. One packed source frame is approximately 26,080 bytes; two are 52,160 bytes before overhead.
2. Implement TFT scanout, position and scaling with adjustable active area for alignment. Coordinate the approximately 80 Hz source with the panel refresh rate, dropping frames when appropriate and avoiding writes to the frame being displayed.
3. Validate PSRAM bandwidth, timing closure, frame integrity and behaviour during startup and missing input. Start with monochrome; investigate greyscale averaging and selectable colours only after the basic image is stable.
4. If the screen uses the board's 40-pin socket, use its actual pinout and output wiring. The earlier idea of tying six RGB input bits together applies to a custom adapter for the 50-pin panel and must not be applied by shorting independently driven Tang outputs or assumed necessary for this screen.

**Exit:** stable, readable display with no missing frames, tearing or corruption during normal instrument operation.

## Stage 5 — Bezel insert and installation

1. Measure the original bezel opening, available depth, mounting locations and softkey positions. Measure the delivered screen, active-area offsets, flexible cable and any protrusions; the datasheet dimensions are preliminary design inputs.
2. Design a removable insert fitting inside the existing bezel, positioning the display to optimise softkey alignment. Use the screen frame for support, not the active glass; leave space for the cable and avoid stressing the module.
3. Prototype fit, check key alignment across menus, then make the final PETG insert or an equivalent sheet-material bezel with rear clips. Keep the original fixture intact where practical.
4. Mount the converter and wiring securely. Connect the verified 5.2 V rail and ground through the chosen protection/isolation arrangement; leave the negative contrast contact isolated.

**Exit:** secure fit, accessible controls, readable labels beside their keys and serviceable wiring.

## Stage 6 — Final verification

- Exercise multiple menus, frequency and amplitude changes, graphics and self-test/error screens. Check text edges, stability, brightness, startup and power cycles.
- Measure supply voltage and current under normal and worst observed operation; check temperature and backlight behaviour.
- Compare instrument RF/noise performance before and after converter installation, including backlight operation; address any interference.
- Record the final wiring, pinout, firmware version, measured settings and mechanical files in this directory.

## Immediate next actions

1. Confirm or obtain the exact 7-inch screen and Tang Nano board; inspect their FPC specifications and board revision.
2. Create the pin-allocation and panel-power compatibility table. This determines whether the Tang Nano and screen can be used together while retaining the required source inputs.
3. Once the screen arrives, measure the existing bezel opening and actual module, then revise the insert drawing.

## Project files

- `Project_handoff.md` — observations and source signal context.
- `Display_signal_format.md` — captured data and provisional mapping.
- `Daughterboard_pinout.md` — proposed 3.3 V input mapping and physical connector checks.
- `bezel_concept.svg` — initial, non-manufacturing insert illustration.
- `reconstruct_trace.js` and `Trace/` — source captures and picture reconstruction.
