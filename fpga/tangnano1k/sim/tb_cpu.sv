// Self-checking testbench: runs sim/selftest.hex and compares A,B,F,out after
// every instruction with the golden model's trace (sim/selftest.exp).
`timescale 1ns/1ps
module tb_cpu;
    logic clk = 0, rst_n = 0;
    always #5 clk = ~clk;

    logic [14:0] mem [0:1023];
    logic [14:0] rom_q;
    logic [9:0]  rom_addr, out;
    logic [9:0]  inp = 10'h155;          // must match --inp used to build the .exp

    always_ff @(posedge clk) rom_q <= mem[rom_addr];   // same registered read as top.sv

    cpu_1bit dut (.clk, .rst_n, .Inst(rom_q[14:10]), .Data(rom_q[9:0]),
                  .inp, .out, .Rom(rom_addr));

    logic [11:0] exp [0:4095];   // packed: A[9:0] etc handled below
    logic [9:0] eA [0:4095], eB [0:4095], eOut [0:4095];
    logic       eF [0:4095];
    integer n = 0, total = 0, errors = 0, fd, r;
    logic [9:0] a_, b_, o_; logic f_;
    logic prev11 = 0;
    function automatic logic [9:0] packA(); for (int k=0;k<10;k++) packA[k]=dut.A[k]; endfunction
    function automatic logic [9:0] packB(); for (int k=0;k<10;k++) packB[k]=dut.B[k]; endfunction

    initial begin
        $readmemh("sim/selftest.hex", mem);
        fd = $fopen("sim/selftest.exp", "r");
        while (!$feof(fd)) begin
            r = $fscanf(fd, "%h %h %h %h\n", a_, b_, f_, o_);
            if (r == 4) begin eA[total]=a_; eB[total]=b_; eF[total]=f_; eOut[total]=o_; total++; end
        end
        repeat (3) @(posedge clk);
        rst_n = 1;
        repeat (12*(total+4)) @(posedge clk);
        // out pins are latched once per round: after the CPU halts they show the final value
        if (out !== eOut[total-1]) begin $display("FAIL: latched out=%h expected %h", out, eOut[total-1]); errors++; end
        if (n != total) begin $display("FAIL: executed %0d instructions, expected %0d", n, total); errors++; end
        if (errors == 0) $display("PASS: %0d instructions match the golden model", n);
        else             $display("FAIL: %0d errors", errors);
        $finish;
    end

    // end of each 12-clock round: cycle token wrapped 11 -> 0
    always @(posedge clk) begin
        if (rst_n && dut.cycle[0] && prev11) begin
            if (n < total) begin
                if (packA() !== eA[n] || packB() !== eB[n] || dut.F !== eF[n] || dut.dout !== eOut[n]) begin
                    $display("MISMATCH after instr #%0d: A=%h B=%h F=%b out=%h  expected A=%h B=%h F=%b out=%h",
                             n, packA(), packB(), dut.F, dut.dout, eA[n], eB[n], eF[n], eOut[n]);
                    errors++;
                end
            end
            n++;
        end
        prev11 <= dut.cycle[11];
    end
endmodule
