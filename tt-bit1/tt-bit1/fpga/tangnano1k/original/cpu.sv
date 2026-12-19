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
*/

module cpu_1bit (
    input  logic       clk,
    input  logic       rst_n,
    input  logic [4:0] Inst,
    input  logic [9:0] Data,
    input  logic [9:0] inp,
    output logic [9:0] out
);

logic A [0:9]; // 10 A registers, acting as a series shift-register
logic B [0:9];
logic F;       // Conditional

logic PC [0:9];

logic C;

logic RA [0:2]; // RAM addressing


logic R1 [0:9];
logic R2 [0:9];
logic R3 [0:9];
logic R4 [0:9];
logic R5 [0:9];
logic R6 [0:9];
logic R7 [0:9];
logic R8 [0:9];

logic [9:0] Rom; // ROM addressing
// ROM returns 2 things, a 5-bit "Inst" and a 10 bit "Data"


logic cycle [0:11]; // cycle loop

logic [9:0] d; // save data from ROM
logic [4:0] i; // save instruction from ROM


logic [9:0] inpd; // Shifted synchronized input wires
logic [9:0] dout;

logic noInc;

assign out = dout;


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
        cycle[0] <= 1'b1;
        for (int k = 1; k < 12; k++) cycle[k] <= 1'b0;
    end else if (Rom ^ 10'b1111111111) begin
        cycle <= '{cycle[1:11], cycle[0]};

        d <= {10{cycle[1]}} & Data;

        if (cycle[0]) begin
            if (noInc) begin
                noInc <= 0;
            end else Rom <= Rom + 1;
            C <= 1'b0;
        end else if (cycle[1]) begin
            d <= Data;
            if (Inst == 5'b10100) begin
                RA[0] <= Inst[0];
                RA[1] <= Inst[1];
                RA[2] <= Inst[2];
            end
            if (Inst == 5'b01100) begin
                F <= 0;
            end
            if (Inst == 5'b11100) begin
                F <= 0;
            end
            if (Inst == 5'b10001) begin
                C <= 1;
            end
            i <= Inst;
            inpd <= inp2;
        end else begin
            d <= {d[8:0], d[9]};
            inpd <= {inpd[8:0], inpd[9]};
            dout <= {dout[8:0], dout[9]};

            if (i == 5'b10000) begin
                // Set A    
                A <= '{A[1:9], d[0]};    
            end

            if (i == 5'b01000) begin
                // Set B    
                B <= '{B[1:9], d[0]};
            end

            if (i == 5'b11000) begin 
                // Add B to A
                C <= (A[0] & B[0]) | (A[0] ^ B[0]) & C;
                A <= '{A[1:9], (A[0] ^ B[0]) ^ C};

                B <= '{B[1:9], B[0]};
            end

            if (i == 5'b00100) begin
                // Save to RAM
                A  <= '{A[1:9], A[0]};

                if (!RA[0] & !RA[1] & !RA[2]) begin
                    R1 <= '{R1[1:9], A[0]};
                end else if (RA[0] & !RA[1] & !RA[2]) begin
                    R2 <= '{R2[1:9], A[0]};
                end else if (!RA[0] & RA[1] & !RA[2]) begin
                    R3 <= '{R3[1:9], A[0]};
                end else if (RA[0] & RA[1] & !RA[2]) begin
                    R4 <= '{R4[1:9], A[0]};
                end else if (!RA[0] & !RA[1] & RA[2]) begin
                    R5 <= '{R5[1:9], A[0]};
                end else if (RA[0] & !RA[1] & RA[2]) begin
                    R6 <= '{R6[1:9], A[0]};
                end else if (!RA[0] & RA[1] & RA[2]) begin
                    R7 <= '{R7[1:9], A[0]};
                end else if (RA[0] & RA[1] & RA[2]) begin
                    R8 <= '{R8[1:9], A[0]};
                end
            end

            if (i == 5'b10100) begin
                // Load from RAM
                if (!RA[0] & !RA[1] & !RA[2]) begin
                    A  <= '{A[1:9], R1[0]};
                    R1 <= '{R1[1:9], R1[0]};
                end else if (RA[0] & !RA[1] & !RA[2]) begin
                    A  <= '{A[1:9], R2[0]};
                    R2 <= '{R2[1:9], R2[0]};
                end else if (!RA[0] & RA[1] & !RA[2]) begin
                    A  <= '{A[1:9], R3[0]};
                    R3 <= '{R3[1:9], R3[0]};
                end else if (RA[0] & RA[1] & !RA[2]) begin
                    A  <= '{A[1:9], R4[0]};
                    R4 <= '{R4[1:9], R4[0]};
                end else if (!RA[0] & !RA[1] & RA[2]) begin
                    A  <= '{A[1:9], R5[0]};
                    R5 <= '{R5[1:9], R5[0]};
                end else if (RA[0] & !RA[1] & RA[2]) begin
                    A  <= '{A[1:9], R6[0]};
                    R6 <= '{R6[1:9], R6[0]};
                end else if (!RA[0] & RA[1] & RA[2]) begin
                    A  <= '{A[1:9], R7[0]};
                    R7 <= '{R7[1:9], R7[0]};
                end else if (RA[0] & RA[1] & RA[2]) begin
                    A  <= '{A[1:9], R8[0]};
                    R8 <= '{R8[1:9], R8[0]};
                end
            end

            if (i == 5'b01100) begin
                // Swap A and B
                A  <= '{A[1:9], B[0]};
                B  <= '{B[1:9], A[0]};
            end

            if (i == 5'b11100) begin
                // Compare A == B
                if (A[0] ^ B[0]) F <= 0;
            end

            if (i == 5'b00010) begin
                // Compare A > B
                A  <= '{A[1:9], A[0]};
                B  <= '{B[1:9], B[0]};
                if (A[0] & !B[0]) F <= 1;
                if (B[0] & !A[0]) F <= 0;
            end

            if (i == 5'b10010) begin
                // Invert F
                if (cycle[7]) F <= !F;
            end

            if (i == 5'b01010) begin
                // Jump to Data
                Rom <= {Rom[8:0], d[0]};
                noInc <= 1;
            end

            if ((i == 5'b11010) & F) begin
                // Jump to Data if F
                Rom <= {Rom[8:0], d[0]};
                noInc <= 1;
            end

            if (i == 5'b00110) begin
                // Set A to F
                A <= '{A[1:9], F};
            end

            if (i == 5'b10110) begin
                // Set A to A or B
                A <= '{A[1:9], A[0] | B[0]};
                B <= '{B[1:9], B[0]};
            end

            if (i == 5'b01110) begin
                // Set A to A and B
                A <= '{A[1:9], A[0] & B[0]};
                B <= '{B[1:9], B[0]};
            end

            if (i == 5'b11110) begin
                // Set A to A xor B
                A <= '{A[1:9], A[0] ^ B[0]};
                B <= '{B[1:9], B[0]};
            end

            if (i == 5'b00001) begin
                // Set A to not A
                A <= '{A[1:9], ~A[0]};
            end

            if (i == 5'b10001) begin
                // Set A to 2's compliment of A
                C <= ~A[0] & C;
                A <= '{A[1:9], A[0] ^ C};
            end

            if (i == 5'b01001) begin
                // Input
                A <= '{A[1:9], (inpd[0] & d[0])};
            end

            if (i == 5'b11001) begin
                // Output
                if (d[0]) dout[0] <= F;
            end

        end
    end

end


// Double buffer thing for metastability

logic [9:0] inp1;
logic [9:0] inp2;

always_ff @(posedge clk) begin
    inp2 <= inp1;
    inp1 <= inp;
end

endmodule
