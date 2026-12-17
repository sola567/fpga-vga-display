# FPGA VGA Pattern Generator (640×480 @ 60 Hz)

A VGA display controller written in SystemVerilog for the Digilent Basys 3 board (Xilinx Artix-7). It generates the full 640×480 @ 60 Hz VGA timing in hardware and draws four selectable test patterns in 12-bit colour, with no external memory.

Built by Clarence Blay, Electrical Engineering, University of Calgary (November 2025).

[Four test patterns captured from simulation]
<img width="1328" height="1088" alt="simulated_patterns" src="https://github.com/user-attachments/assets/336ff387-d3d3-439b-8a71-9b3ac60c8293" />


*Frames captured from an Icarus Verilog simulation of `SIMPLE_VGA.sv`. Photos of the hardware output will be added after the next hardware test.*

## Test patterns

Select a pattern with switches SW1 and SW0:

| SW1 SW0 | Pattern |
|---|---|
| 0 0 | Colour bars (white, yellow, cyan, green, magenta, red, blue, black) |
| 0 1 | Checkerboard (32 pixel squares) |
| 1 0 | RGB gradient (red increases left to right, green top to bottom, blue fixed) |
| 1 1 | White circle (radius 200 pixels) on a black background |

## How it works

```
100 MHz board clock ──> Clocking Wizard (PLL) ──> ~25.175 MHz pixel clock
                                                        │
                                   ┌────────────────────┴───────────────────┐
                                   │  Horizontal counter (0 to 799)          │
                                   │  Vertical counter   (0 to 524)          │
                                   └──────┬───────────────────────┬──────────┘
                                          │                       │
                              Sync generator               Pattern generator
                              (hsync, vsync)          (12-bit RGB, selected by SW)
                                          │                       │
                                          └──────> VGA port <─────┘
```

The sync and colour outputs are both registered on the pixel clock, so they stay aligned. The logic is held in reset until the PLL reports lock.

**VGA timing used (640×480 @ 60 Hz):**

| | Visible | Front porch | Sync | Back porch | Total |
|---|---|---|---|---|---|
| Horizontal (pixels) | 640 | 16 | 96 | 48 | 800 |
| Vertical (lines) | 480 | 10 | 2 | 33 | 525 |

Both sync pulses are active low. In simulation, hsync repeats every 800 pixel clocks with a 96-clock pulse, and vsync repeats every 525 lines with a 2-line pulse.

## The timing problem I solved

My first version made the pixel clock with a counter on the 100 MHz board clock, intended to divide by 4 and give 25 MHz. The monitor would not display the image.

Working back through the code, the counter cycled through four values and the clock toggled only once per cycle. One full clock period takes two toggles, so the counter actually divided by 8 and produced 12.5 MHz, half the required pixel clock. That put the horizontal rate at about 15.6 kHz and the frame rate at about 30 Hz, half of what a 640×480 @ 60 Hz monitor expects, so it could not lock on.

I replaced the counter with a Clocking Wizard PLL generating the pixel clock directly. This fixed the frequency, and it also routes the clock through the FPGA's dedicated clock network instead of driving it from a logic flip-flop.

## Hardware

- Digilent Basys 3 (Xilinx Artix-7 XC7A35T)
- VGA monitor and cable (12-bit colour through the board's resistor ladder DAC)

## Files

- `SIMPLE_VGA.sv`: top module (pixel clock, timing counters, sync generation, pattern generation)
- `vga_constraint.xdc`: Basys 3 pin assignments and the 100 MHz clock constraint
- `simulated_patterns.png`: one simulated frame of each pattern

## Build and run (Vivado)

1. Create a new RTL project for part `xc7a35tcpg236-1` (Basys 3).
2. Add `SIMPLE_VGA.sv` as a design source and `vga_constraint.xdc` as a constraint.
3. Open the IP Catalog, add **Clocking Wizard**, and name the instance `clk_wiz_0`. Set the input clock to 100 MHz and `clk_out1` to 25.175 MHz (Vivado shows the closest frequency it can make). Keep the `reset` and `locked` ports.
4. Run synthesis and implementation, then generate the bitstream.
5. Program the board, connect a VGA monitor, and use SW0 and SW1 to switch patterns. The centre button (BTNC) is reset.

## Future work

- Display an image stored in Block RAM
- Basic image filters

