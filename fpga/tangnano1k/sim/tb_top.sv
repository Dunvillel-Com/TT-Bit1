// Top-level smoke test: loads PROGRAM_FILE, prints LED state once per instruction round.
`timescale 1ns/1ps
module tb_top;
  logic clk=0, a=0, b=1; wire r,bl,g;
  always #5 clk=~clk;
  top #(.SLOW_CLOCK(0), .PROGRAM_FILE(`PROG)) t(.clk_27m(clk),.btn_a_n(a),.btn_b_n(b),.led_r_n(r),.led_b_n(bl),.led_g_n(g));
  integer k;
  initial begin
    #50 a=1;
    for (k=0;k<20;k++) begin
      if (k==12) b=0;                    // press button B at round 12
      repeat (12) @(posedge clk);
      $display("round %2d  btnB=%b  red=%b blue=%b green=%b", k, ~b, ~r, ~bl, ~g);
    end
    $finish;
  end
endmodule
