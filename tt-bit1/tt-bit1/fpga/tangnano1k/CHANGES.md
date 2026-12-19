# Review of Bit.1 (1-bit serial CPU on Tang Nano 1K)

Method: I wrote a small assembler + golden model (`tools/asm.py`) and a self-checking
testbench (`sim/tb_cpu.sv`) that runs a 48-instruction program touching all 19 opcodes
and compares A, B, F and out after every instruction. I also synthesized, placed and
packed the design for the GW1NZ-LV1QN48C6/I5 with the open-source flow
(21 % LUTs, 17 % FFs, 1 of 4 BSRAM, ~92 MHz on the divided clock, 27 MHz target passes).
Your originals are untouched in `original/`.

## What was wrong (all fixed in `cpu.sv` / `top.sv`, each marked `FIX:` or `PORT:`)

Compile problems (strict tools reject the file; I could not test Gowin EDA itself)
1. `inp2` used before it was declared -> declaration moved up.
2. `A`, `B`, `R1..R8`, `RA`, `cycle` are assigned with `'{A[1:9], x}`, which is not legal
   SystemVerilog (Verilator, Yosys, slang, Icarus all reject it). They are STILL lists of
   1-bit registers (`logic A [0:9]`); the shift is now a `for` loop (`A[k] <= A[k+1]`, new
   bit into `A[9]`). Same 10 flip-flops, same direction (A[0] out, new bit in at [9]).
3. `top.sv` read `u_cpu.Rom` by hierarchical name, which is not synthesizable in most flows.
   `Rom` is now an output port of `cpu_1bit`.

Logic bugs (found by simulation)
4. The cycle token rotated 0,11,10,...,1 instead of 0,1,2,...,11, so the instruction was
   latched *before* the step that clears `d` and `C`. Every instruction saw Data = 0.
5. `d`, `inpd`, `dout` rotated left while everything else is LSB-first / shift-right
   (data bits arrived in the order 0,9,8,...,1). Now rotate right.
6. SAVE never set the RAM slot, and LOAD set it from `Inst` (a constant) instead of `Data`.
   Both now use `Data[2:0]`.
7. CMP_EQ started with F=0 (so F could never become 1) and did not rotate A/B (only bit 0
   was compared). F now starts at 1 and A/B rotate. The `F<=0` that was attached to
   SWAP's opcode actually belongs to CMP_GT (5'b00010), so SWAP no longer clears F.
8. NEG (2's complement) produced `A ^ C` instead of `~A ^ C`: -1 came out as 0.
9. JMP / JMP_F shifted the address in at the LSB, reversing it, and `noInc` made the jump
   target execute twice (ROM read is registered). Fixed both.
10. `out` was the raw rotating register, so LED pins changed every clock inside an
    instruction (flicker at 12 Hz). `out` is now latched once per round.
11. A, B, R1..R8, RA were never reset (X in simulation). Now reset to 0.

12. `cpu_clk` (the divided clock) was routed on ordinary fabric wires and reached the ROM block
    RAM ~1.5 ns before the CPU flip-flops: nextpnr reported hold violations. It now goes
    through a Gowin `BUFG` (`top.sv`, one line; `sim/gowin_sim.v` is a pass-through model
    for simulators). Zero hold violations after.

## Things I did not change, but you should know
* Your demo program in `top.sv` runs correctly but only lights the red LED for one loop:
  `A==B` is true only on the first pass (A=1, B=1), then A keeps counting. See
  `asm/blink.asm` for an actual blink.
* Reaching ROM address 1023 halts the CPU, and because the ROM read is registered the
  instruction at 1022 never executes. Keep programs below ~1020.
* `cpu_clk` is still a divided clock (a clock-enable would be cleaner). Reset button is
  not synchronized (fine at 12 Hz).
* LED colors: I did not verify which Tang Nano 1K pin is physically R/G/B. If a colour is
  swapped, change the names in `pins.cst`.

## Added (boilerplate)
`Makefile`, `timing.sdc`, `gowin/Bit1.gprj` (untested), `tools/asm.py`, `asm/*.asm`,
`sim/` testbenches, optional `PROGRAM_DEFAULT` hook in `top.sv` to load a `.hex`,
prebuilt `bitstreams/{demo,blink,button}.fs`.
