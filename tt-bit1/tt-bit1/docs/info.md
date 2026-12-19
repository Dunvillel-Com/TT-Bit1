<!---
This file is used to generate your project datasheet.
-->

## How it works

A CPU where **every register is a chain of single-bit flip-flops**. Numbers are 10 bits wide
and processed **one bit per clock, least-significant bit first**, so the whole ALU is one
full adder's worth of logic.

* Registers `A`, `B` and eight RAM slots `R1..R8` are each ten 1-bit registers wired as a
  shift register (bit 0 is the serial output, new bits enter at bit 9).
* One instruction takes a **12-clock round**: clock 0 advances the program counter, clock 1
  latches the instruction, clocks 2-11 are the ten serial steps. After ten steps every shift
  register has rotated back into alignment.
* One flag bit `F` holds compare results; `OUT` copies `F` into chosen output pins.
* The program lives in a small constant ROM (64 words x 15 bits: 5-bit opcode + 10-bit operand)
  built from logic gates. The Tiny Tapeout version ships with `asm/tt_echo.asm`, a bring-up
  program that copies `ui_in` to `uo_out`.
* The program counter is exposed on `uio[7:2]`. Reaching address 1023 halts the CPU.

Instruction set (opcode is the number written LSB-first):

| # | Mnemonic | Effect |
|---|----------|--------|
| 1 | SETA n | A = n |
| 2 | SETB n | B = n |
| 3 | ADD | A = A + B |
| 4 | SAVE n | R[n] = A (n = 0..7) |
| 5 | LOAD n | A = R[n] |
| 6 | SWAP | swap A and B |
| 7 | CMPEQ | F = (A == B) |
| 8 | CMPGT | F = (A > B) |
| 9 | INVF | F = !F |
| 10 | JMP n | PC = n |
| 11 | JMPF n | PC = n if F |
| 12 | AEQF | every bit of A = F |
| 13-15 | OR / AND / XOR | A = A op B |
| 16 | NOT | A = ~A |
| 17 | NEG | A = -A |
| 18 | IN n | A = inp & n |
| 19 | OUT n | for each set bit k of n: out[k] = F |

## How to test

1. Hold `rst_n` low for a few clocks, then release it. Use any clock (the testbench uses
   100 kHz; the design is tiny and fast, so up to the board's maximum is fine).
2. Drive `ui_in`. About 400 clocks later (one pass of the 33-instruction program) `uo_out`
   shows the same value. It is a slow copy: each bit takes 4 instructions = 48 clocks.
3. Watch `uio[7:2]`: the program counter stepping once every 12 clocks.

To run your own program, write assembly (see `asm/`), then

    python3 tools/gen_rom.py asm/yourprog.asm -o src/bit1_rom.v --addr-bits 6

and rebuild. Input bits 8-9 are tied low; output bits 8-9 are on `uio[1:0]`.

## External hardware

None required. Switches on `ui_in` and LEDs on `uo_out` / `uio` make the demo visible.
