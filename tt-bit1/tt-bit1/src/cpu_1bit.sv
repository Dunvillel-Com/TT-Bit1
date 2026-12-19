/*
1 bit CPU

I tried to not use simple collections of parallel registers to get larger bit sizes

Two 10-part shift registers, A and B

conditional flag, F


1: set A
2: set B
3: add B to A
4: save A to RAM
5: load A from RAM
6: swap A and B
7: compare if A == B
8: compare if A > B
9: invert F
10: jump to Data
11: jump to Data if F
12: set A to F (all bits)
13: set A to A | B
14: set A to A & B
15: set A to A ^ B
16: set A to !A
17: 2's compliment A
18: Set A to input wire Data
19: Set output wire Data to F

-------------------------------------------------------------------------
Review notes (see CHANGES.md for the full list). Every line that differs
from the original is marked with "FIX:" or "PORT:" so you can find it.

Conventions used by the design (all bit-serial, LSB first):
  * A 12-clock "round" per instruction. Token cycle[0] -> cycle[1] -> ... -> cycle[11].
      cycle[0]    : advance PC, clear carry
      cycle[1]    : latch Inst/Data/input
      cycle[2..11]: ten serial steps (step s handles bit s)
  * Shift registers (A, B, R1..R8) shift toward index 0; new bit enters at [9].
    After 10 steps every register is back in its original alignment.
  * Opcodes are the instruction number written LSB-first
    (1 = 5'b10000, 2 = 5'b01000, 3 = 5'b11000 ... 19 = 5'b11001).
  * Reaching ROM address 1023 halts the CPU (jump there to stop).
-------------------------------------------------------------------------
*/

module cpu_1bit (
    input  logic       clk,
    input  logic       rst_n,
    input  logic [4:0] Inst,
    input  logic [9:0] Data,
    input  logic [9:0] inp,
    output logic [9:0] out,
    output logic [9:0] Rom   // PORT: was an internal signal read via u_cpu.Rom from top.sv
);

// NOTE: A, B, R1..R8, RA and cycle are still lists of single-bit registers.
// FIX:  the original shifted them with '{A[1:9], x}, which is not legal
//       SystemVerilog (an array slice is not an element) and is rejected by
//       most tools (Yosys, slang, Icarus, Verilator). The same shift is now
//       written as a for loop: A[k] <= A[k+1], new bit into A[9]. Same 10 flip-flops.
logic A [0:9]; // 10 A registers, acting as a series shift-register
logic B [0:9];
logic F;       // Conditional

logic       C;

logic RA [0:2]; // RAM addressing

logic R1 [0:9];
logic R2 [0:9];
logic R3 [0:9];
logic R4 [0:9];
logic R5 [0:9];
logic R6 [0:9];
logic R7 [0:9];
logic R8 [0:9];

// logic [9:0] Rom; // ROM addressing  (PORT: now an output, see port list)
// ROM returns 2 things, a 5-bit "Inst" and a 10 bit "Data"


logic cycle [0:11]; // cycle loop

logic [9:0] d; // save data from ROM
logic [4:0] i; // save instruction from ROM


logic [9:0] inpd; // Shifted synchronized input wires
logic [9:0] dout;

logic noInc;

// Double buffer thing for metastability
// FIX: moved up from the bottom of the file; it was used (line "inpd <= inp2")
//      before being declared, which strict tools reject.
logic [9:0] inp1;
logic [9:0] inp2;

// FIX: dout is a rotating shift register, so as a raw output the pins changed
//      every clock during an instruction (LEDs flicker at the slow clock).
//      outq copies dout once per round, when it is back in alignment.
logic [9:0] outq;
always_ff @(posedge clk) begin
    if (!rst_n)        outq <= 10'b0;
    else if (cycle[0]) outq <= dout;
end
assign out = outq;


// -------------------------------------------
// Main logic
// -------------------------------------------
always_ff @(posedge clk) begin
    if (!rst_n) begin
        Rom   <= 10'b0;
        noInc <= 1'b0;
        C     <= 1'b0;
        F     <= 1'b0;
        i     <= 5'b0;
        d     <= 10'b0;
        inpd  <= 10'b0;
        dout  <= 10'b0;
        // FIX: registers that were never reset (X in simulation, power-up
        //      value on hardware). Reset so behaviour is deterministic.
        cycle[0] <= 1'b1;
        for (int k = 1; k < 12; k++) cycle[k] <= 1'b0;
        for (int k = 0; k < 3; k++) RA[k] <= 1'b0;
        for (int k = 0; k < 10; k++) begin
            A[k]  <= 1'b0;  B[k]  <= 1'b0;
            R1[k] <= 1'b0;  R2[k] <= 1'b0;  R3[k] <= 1'b0;  R4[k] <= 1'b0;
            R5[k] <= 1'b0;  R6[k] <= 1'b0;  R7[k] <= 1'b0;  R8[k] <= 1'b0;
        end
    end else if (Rom ^ 10'b1111111111) begin
        // FIX: the token was rotating 0 -> 11 -> 10 -> ... -> 1 (backwards),
        //      so the latch step ran just before the PC step, which cleared d
        //      and C right after they were loaded. Now 0 -> 1 -> 2 -> ... -> 11.
        for (int k = 0; k < 11; k++) cycle[k+1] <= cycle[k];
        cycle[0] <= cycle[11];

        d <= {10{cycle[1]}} & Data;

        if (cycle[0]) begin
            if (noInc) begin
                noInc <= 0;
            end else Rom <= Rom + 1;
            C <= 1'b0;
        end else if (cycle[1]) begin
            d <= Data;
            // FIX: RA was loaded from Inst[2:0] (a constant for opcode 5) and
            //      only for LOAD, so SAVE used an undefined address. The RAM
            //      slot number is the low 3 bits of Data, for both SAVE and LOAD.
            if (Inst == 5'b00100 || Inst == 5'b10100) begin
                RA[0] <= Data[0];
                RA[1] <= Data[1];
                RA[2] <= Data[2];
            end
            // FIX: this cleared F for Inst 5'b01100 (SWAP). The compare-greater
            //      opcode is 5'b00010; F must start at 0 there.
            if (Inst == 5'b00010) begin
                F <= 0;
            end
            // FIX: compare-equal must START with F = 1 and clear it on the first
            //      mismatching bit. It was starting at 0, so F could never be 1.
            if (Inst == 5'b11100) begin
                F <= 1;
            end
            if (Inst == 5'b10001) begin
                C <= 1;
            end
            i <= Inst;
            inpd <= inp2;
        end else begin
            // FIX: d, inpd and dout rotated LEFT, which presents the bits in the
            //      order 0,9,8,...,1. Everything else is LSB-first (shift right),
            //      so they now rotate right: d[0] = Data[step].
            d <= {d[0], d[9:1]};
            inpd <= {inpd[0], inpd[9:1]};
            dout <= {dout[0], dout[9:1]};

            if (i == 5'b10000) begin
                // Set A
                begin for (int k = 0; k < 9; k++) A[k] <= A[k+1]; A[9] <= d[0]; end
            end

            if (i == 5'b01000) begin
                // Set B
                begin for (int k = 0; k < 9; k++) B[k] <= B[k+1]; B[9] <= d[0]; end
            end

            if (i == 5'b11000) begin
                // Add B to A
                C <= (A[0] & B[0]) | (A[0] ^ B[0]) & C;
                begin for (int k = 0; k < 9; k++) A[k] <= A[k+1]; A[9] <= (A[0] ^ B[0]) ^ C; end

                begin for (int k = 0; k < 9; k++) B[k] <= B[k+1]; B[9] <= B[0]; end
            end

            if (i == 5'b00100) begin
                // Save to RAM
                begin for (int k = 0; k < 9; k++) A[k] <= A[k+1]; A[9] <= A[0]; end

                if (!RA[0] & !RA[1] & !RA[2]) begin
                    begin for (int k = 0; k < 9; k++) R1[k] <= R1[k+1]; R1[9] <= A[0]; end
                end else if (RA[0] & !RA[1] & !RA[2]) begin
                    begin for (int k = 0; k < 9; k++) R2[k] <= R2[k+1]; R2[9] <= A[0]; end
                end else if (!RA[0] & RA[1] & !RA[2]) begin
                    begin for (int k = 0; k < 9; k++) R3[k] <= R3[k+1]; R3[9] <= A[0]; end
                end else if (RA[0] & RA[1] & !RA[2]) begin
                    begin for (int k = 0; k < 9; k++) R4[k] <= R4[k+1]; R4[9] <= A[0]; end
                end else if (!RA[0] & !RA[1] & RA[2]) begin
                    begin for (int k = 0; k < 9; k++) R5[k] <= R5[k+1]; R5[9] <= A[0]; end
                end else if (RA[0] & !RA[1] & RA[2]) begin
                    begin for (int k = 0; k < 9; k++) R6[k] <= R6[k+1]; R6[9] <= A[0]; end
                end else if (!RA[0] & RA[1] & RA[2]) begin
                    begin for (int k = 0; k < 9; k++) R7[k] <= R7[k+1]; R7[9] <= A[0]; end
                end else if (RA[0] & RA[1] & RA[2]) begin
                    begin for (int k = 0; k < 9; k++) R8[k] <= R8[k+1]; R8[9] <= A[0]; end
                end
            end

            if (i == 5'b10100) begin
                // Load from RAM
                if (!RA[0] & !RA[1] & !RA[2]) begin
                    begin for (int k = 0; k < 9; k++) A[k] <= A[k+1]; A[9] <= R1[0]; end
                    begin for (int k = 0; k < 9; k++) R1[k] <= R1[k+1]; R1[9] <= R1[0]; end
                end else if (RA[0] & !RA[1] & !RA[2]) begin
                    begin for (int k = 0; k < 9; k++) A[k] <= A[k+1]; A[9] <= R2[0]; end
                    begin for (int k = 0; k < 9; k++) R2[k] <= R2[k+1]; R2[9] <= R2[0]; end
                end else if (!RA[0] & RA[1] & !RA[2]) begin
                    begin for (int k = 0; k < 9; k++) A[k] <= A[k+1]; A[9] <= R3[0]; end
                    begin for (int k = 0; k < 9; k++) R3[k] <= R3[k+1]; R3[9] <= R3[0]; end
                end else if (RA[0] & RA[1] & !RA[2]) begin
                    begin for (int k = 0; k < 9; k++) A[k] <= A[k+1]; A[9] <= R4[0]; end
                    begin for (int k = 0; k < 9; k++) R4[k] <= R4[k+1]; R4[9] <= R4[0]; end
                end else if (!RA[0] & !RA[1] & RA[2]) begin
                    begin for (int k = 0; k < 9; k++) A[k] <= A[k+1]; A[9] <= R5[0]; end
                    begin for (int k = 0; k < 9; k++) R5[k] <= R5[k+1]; R5[9] <= R5[0]; end
                end else if (RA[0] & !RA[1] & RA[2]) begin
                    begin for (int k = 0; k < 9; k++) A[k] <= A[k+1]; A[9] <= R6[0]; end
                    begin for (int k = 0; k < 9; k++) R6[k] <= R6[k+1]; R6[9] <= R6[0]; end
                end else if (!RA[0] & RA[1] & RA[2]) begin
                    begin for (int k = 0; k < 9; k++) A[k] <= A[k+1]; A[9] <= R7[0]; end
                    begin for (int k = 0; k < 9; k++) R7[k] <= R7[k+1]; R7[9] <= R7[0]; end
                end else if (RA[0] & RA[1] & RA[2]) begin
                    begin for (int k = 0; k < 9; k++) A[k] <= A[k+1]; A[9] <= R8[0]; end
                    begin for (int k = 0; k < 9; k++) R8[k] <= R8[k+1]; R8[9] <= R8[0]; end
                end
            end

            if (i == 5'b01100) begin
                // Swap A and B
                begin for (int k = 0; k < 9; k++) A[k] <= A[k+1]; A[9] <= B[0]; end
                begin for (int k = 0; k < 9; k++) B[k] <= B[k+1]; B[9] <= A[0]; end
            end

            if (i == 5'b11100) begin
                // Compare A == B
                // FIX: A and B were not rotated, so only bit 0 was ever compared.
                begin for (int k = 0; k < 9; k++) A[k] <= A[k+1]; A[9] <= A[0]; end
                begin for (int k = 0; k < 9; k++) B[k] <= B[k+1]; B[9] <= B[0]; end
                if (A[0] ^ B[0]) F <= 0;
            end

            if (i == 5'b00010) begin
                // Compare A > B
                begin for (int k = 0; k < 9; k++) A[k] <= A[k+1]; A[9] <= A[0]; end
                begin for (int k = 0; k < 9; k++) B[k] <= B[k+1]; B[9] <= B[0]; end
                if (A[0] & !B[0]) F <= 1;
                if (B[0] & !A[0]) F <= 0;
            end

            if (i == 5'b10010) begin
                // Invert F
                if (cycle[7]) F <= !F;
            end

            if (i == 5'b01010) begin
                // Jump to Data
                // FIX: shifted in at the LSB (left shift), which put the first
                //      (least significant) bit of the target in the MSB and
                //      reversed the address. LSB-first needs a right shift.
                Rom <= {d[0], Rom[9:1]};
                // FIX: "noInc <= 1" removed. The ROM read is registered, so the
                //      instruction fetched in cycle[1] is mem[Rom] from *before*
                //      the cycle[0] increment. Skipping the increment after a
                //      jump made the target run twice. (noInc is now never set.)
            end

            if ((i == 5'b11010) & F) begin
                // Jump to Data if F
                Rom <= {d[0], Rom[9:1]};   // FIX: same as Jump above (no noInc)
            end

            if (i == 5'b00110) begin
                // Set A to F
                begin for (int k = 0; k < 9; k++) A[k] <= A[k+1]; A[9] <= F; end
            end

            if (i == 5'b10110) begin
                // Set A to A or B
                begin for (int k = 0; k < 9; k++) A[k] <= A[k+1]; A[9] <= A[0] | B[0]; end
                begin for (int k = 0; k < 9; k++) B[k] <= B[k+1]; B[9] <= B[0]; end
            end

            if (i == 5'b01110) begin
                // Set A to A and B
                begin for (int k = 0; k < 9; k++) A[k] <= A[k+1]; A[9] <= A[0] & B[0]; end
                begin for (int k = 0; k < 9; k++) B[k] <= B[k+1]; B[9] <= B[0]; end
            end

            if (i == 5'b11110) begin
                // Set A to A xor B
                begin for (int k = 0; k < 9; k++) A[k] <= A[k+1]; A[9] <= A[0] ^ B[0]; end
                begin for (int k = 0; k < 9; k++) B[k] <= B[k+1]; B[9] <= B[0]; end
            end

            if (i == 5'b00001) begin
                // Set A to not A
                begin for (int k = 0; k < 9; k++) A[k] <= A[k+1]; A[9] <= ~A[0]; end
            end

            if (i == 5'b10001) begin
                // Set A to 2's compliment of A
                // FIX: output bit was A ^ C, which is the opposite of ~A ^ C
                //      (C = carry of ~A + 1, starts at 1). e.g. -1 gave 0.
                C <= ~A[0] & C;
                begin for (int k = 0; k < 9; k++) A[k] <= A[k+1]; A[9] <= ~(A[0] ^ C); end
            end

            if (i == 5'b01001) begin
                // Input
                begin for (int k = 0; k < 9; k++) A[k] <= A[k+1]; A[9] <= (inpd[0] & d[0]); end
            end

            if (i == 5'b11001) begin
                // Output
                // FIX: dout now rotates right (see above); the bit re-enters at
                //      [9], so the write goes there too. Data bit s -> out[s].
                if (d[0]) dout[9] <= F;
            end

        end
    end

end


always_ff @(posedge clk) begin
    inp2 <= inp1;
    inp1 <= inp;
end

endmodule
