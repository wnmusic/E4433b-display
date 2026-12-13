# E4433B display signal format

This document describes the format inferred from the scope captures in `Trace` and the recognizable image reconstructed from them. It is an observed input format for this instrument, not yet a complete electrical specification for a replacement display.

## Signals and acquisition

| Signal | Observed role |
| --- | --- |
| FLM | Frame marker, active high in the capture |
| LP | Line pulse, active high in the capture |
| Shift clock | Clocks groups of pixel data |
| D0–D3 | Four parallel pixel bits for the upper display half |
| D4–D7 | Four parallel pixel bits for the lower display half |

The data pairs were recorded in four separate acquisitions: `d7d6`, `d5d4`, `d3d2`, and `d1d0`. For each pair, C1 is FLM, C2 is the higher-numbered data bit, C3 is the shift clock, and C4 is the lower-numbered bit. The original `lp-d7` acquisition has FLM on C1, LP on C2 and clock on C3; its C4 data-bit label is uncertain and may be D6.

The captures are 20 ms long at 25 MS/s (40 ns per sample). The signals appear to swing approximately 0–5 V, subject to probe configuration and signal integrity. Verify voltage levels and input protection before connecting any logic; do not connect unknown or 5 V signals directly to a 3.3 V FPGA.

## Timing observed

| Measurement | Approximate value |
| --- | --- |
| Frame-marker period | 12.452 ms, or 80.3 Hz |
| FLM high time | 76.4 µs, approximately one line period |
| LP period | 76.4 µs |
| LP high time | 0.4 µs |
| Line periods per frame | 163 |
| Shift-clock rising edges per line period | 160 |
| Shift clock during burst | 2.46 MHz |

FLM rises about 8.1 µs after an LP rising edge and falls about 8.1 µs after the next LP rising edge. A representative line's first clock rising edge is about 10.9 µs after LP rises; its last is about 75.6 µs after LP rises. Timing is approximate and affected by the 40 ns sample interval and threshold selection.

The earlier manual count was 156 active clocks, but the captured data shows 160 rising clock edges per line period. It remains to be established whether every clock represents a physically visible pixel group.

## Provisional pixel mapping

The following mapping produces a recognizable screen in `reconstruction_r0_s0.bmp`:

```text
For each of 163 line periods after the FLM rising edge:
    For each of 160 clock pulses, from left to right:
        upper-half pixels: D0, D1, D2, D3
        lower-half pixels: D4, D5, D6, D7
```

The upper and lower groups are transmitted at the same time. The first line period in this reconstruction is the clock burst following FLM's rising edge; successive bursts form successive rows of each half. The displayed bitmap places all 163 upper rows above all 163 lower rows. For this rendering, a high data bit is shown as white and a low bit as black.

This gives **640 sampled pixel positions per row** (160 clocks × 4 bits) and **326 sampled rows** (163 line periods × 2 halves). These numbers describe the reconstructed signal raster. They do not yet establish the actual physical display resolution or the active image boundaries: the right side of the reconstruction is largely blank, and line/frame blanking and edge pixels need further investigation.

## Reconstruction and limitations

Run `node reconstruct_trace.js` in the project directory to recreate the bit-order and half-order candidate BMP files. The recognizable result is `reconstruction_r0_s0.bmp`. The script aligns the four captures by FLM and samples each data bit about 80 ns after the detected clock rising edge, using a 2.5 V threshold. This is a useful initial sampling point, not a verified setup/hold specification or proof of the required receiving clock edge.

The source captures were recorded separately, so a changing display or temporal greyscale modulation can introduce inconsistencies when their bits are combined. Some parts of the data differ between successive frames. The one-bit rendering also shows dither patterns as distinct black and white pixels; the physical LCD and the eye may make those patterns look smoother. Multiple complete, synchronized frames and a timing-focused capture would help establish greyscale behavior and improve the rendering.

The reconstructed screen confirms the bit arrangement is plausible, but does not by itself explain the original black bands or prove the cause of the display fault. FLM and LP timing, clock polarity and sampling edge, active boundaries, and the actual physical panel format still need confirmation for a robust converter.
