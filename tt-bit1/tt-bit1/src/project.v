/*
 * Copyright (c) 2026
 * SPDX-License-Identifier: Apache-2.0
 *
 * Tiny Tapeout wrapper for the 1-bit serial CPU (cpu_1bit) + a small constant ROM.
 */

`default_nettype none

module tt_um_bit1_serial_cpu (
    input  wire [7:0] ui_in,    // Dedicated inputs
    output wire [7:0] uo_out,   // Dedicated outputs
    input  wire [7:0] uio_in,   // IOs: Input path
    output wire [7:0] uio_out,  // IOs: Output path
    output wire [7:0] uio_oe,   // IOs: Enable path (active high: 0=input, 1=output)
    input  wire       ena,      // always 1 when the design is powered, so you can ignore it
    input  wire       clk,      // clock
    input  wire       rst_n     // reset_n - low to reset
);

  wire [9:0]  rom_addr;         // CPU program counter (10 bit)
  wire [9:0]  cpu_out;
  reg  [14:0] rom_q;            // registered ROM read, same timing as the FPGA version
  wire [14:0] rom_d;

  // The ROM only has 64 words: the upper PC bits are ignored (the program wraps),
  // except that PC = 1023 still halts the CPU.
  bit1_rom u_rom (.addr(rom_addr[5:0]), .q(rom_d));

  always @(posedge clk) rom_q <= rom_d;   // CPU expects the instruction one clock after the address

  cpu_1bit u_cpu (
      .clk  (clk),
      .rst_n(rst_n),
      .Inst (rom_q[14:10]),
      .Data (rom_q[9:0]),
      .inp  ({2'b00, ui_in}),   // inp[7:0] = ui_in, inp[9:8] tied low
      .out  (cpu_out),
      .Rom  (rom_addr)
  );

  assign uo_out  = cpu_out[7:0];
  assign uio_out = {rom_addr[5:0], cpu_out[9:8]};  // uio[1:0] = out[9:8], uio[7:2] = PC[5:0]
  assign uio_oe  = 8'hFF;                           // all bidirectional pins are outputs

  // List all unused inputs to prevent warnings
  wire _unused = &{ena, uio_in, rom_addr[9:6], 1'b0};

endmodule
