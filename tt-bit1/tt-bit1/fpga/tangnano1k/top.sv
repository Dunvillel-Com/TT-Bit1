// Optional: define PROGRAM_DEFAULT="path/to/prog.hex" (e.g. via the Makefile's PROGRAM=) to load an assembled program
`ifndef PROGRAM_DEFAULT
`define PROGRAM_DEFAULT "none"
`endif

module top #(
    parameter bit SLOW_CLOCK = 1,  // 1 = ~12 Hz (visible on LEDs), 0 = full 27 MHz
    parameter PROGRAM_FILE = `PROGRAM_DEFAULT  // optional: .hex from tools/asm.py; "none" keeps the demo below
)(
    input  logic clk_27m,
    input  logic btn_a_n,   // Pin 13: Reset (active low)
    input  logic btn_b_n,   // Pin 44: User input bit 0 (active low)
    output logic led_r_n,   // Pin 9:  out[0] (active low)
    output logic led_b_n,   // Pin 10: out[1] (active low)
    output logic led_g_n    // Pin 11: out[2] (active low)
);

    // ---------------------------------------------------------
    // 1. Optional Clock Divider (27 MHz -> ~12 Hz)
    // ---------------------------------------------------------
    logic cpu_clk;
    logic [20:0] clk_div = 21'd0;

    always_ff @(posedge clk_27m) begin
        clk_div <= clk_div + 21'd1;
    end

    // PORT: the divided clock was routed on ordinary fabric wires and reached the
    //       ROM block RAM ~1.5 ns before the CPU flip-flops (hold violation).
    //       A Gowin BUFG puts it on the low-skew global clock network.
    //       (sim/gowin_sim.v provides a pass-through model for simulators.)
    logic cpu_clk_raw;
    assign cpu_clk_raw = SLOW_CLOCK ? clk_div[20] : clk_27m;
    BUFG u_cpu_clk_buf (.I(cpu_clk_raw), .O(cpu_clk));

    // ---------------------------------------------------------
    // 2. Instruction ROM (1024 x 15-bit -> Block SRAM)
    // ---------------------------------------------------------
    // Format: {Inst[4:0], Data[9:0]}
    // Note: Your CPU compares Inst LSB-first (e.g. 5'b10000 = Set A)
    localparam logic [4:0]
        OP_SET_A   = 5'b10000,
        OP_SET_B   = 5'b01000,
        OP_ADD     = 5'b11000,
        OP_SAVE    = 5'b00100,
        OP_LOAD    = 5'b10100,
        OP_SWAP    = 5'b01100,
        OP_CMP_EQ  = 5'b11100,
        OP_CMP_GT  = 5'b00010,
        OP_INV_F   = 5'b10010,
        OP_JMP     = 5'b01010,
        OP_JMP_F   = 5'b11010,
        OP_A_EQ_F  = 5'b00110,
        OP_OR      = 5'b10110,
        OP_AND     = 5'b01110,
        OP_XOR     = 5'b11110,
        OP_NOT     = 5'b00001,
        OP_NEG     = 5'b10001,
        OP_IN      = 5'b01001,
        OP_OUT     = 5'b11001;

    logic [14:0] rom_mem [0:1023];
    logic [14:0] rom_q;
    logic [9:0]  rom_addr;   // PORT: driven by cpu_1bit.Rom (was read as u_cpu.Rom)

    // Demo program: Increments A by 1 each loop and outputs bit 0 to Red LED
    if (PROGRAM_FILE == "none") begin : g_demo_rom
        initial begin
            for (int addr = 0; addr < 1024; addr++)
                rom_mem[addr] = {5'b00000, 10'd0}; // NOP

            rom_mem[0] = {OP_SET_A,  10'b0000000000}; // A = 0
            rom_mem[1] = {OP_SET_B,  10'b0000000001}; // B = 1
            // Loop start (Address 2):
            rom_mem[2] = {OP_ADD,    10'b0000000000}; // A = A + B
            rom_mem[3] = {OP_CMP_EQ, 10'b0000000000}; // F = (A == B) -> toggles F
            rom_mem[4] = {OP_OUT,    10'b0000000001}; // Output F to out[0] (Red LED)
            rom_mem[5] = {OP_JMP,    10'd2};          // Jump back to Address 2
        end
    end else begin : g_file_rom
        // Program assembled with tools/asm.py (selected via PROGRAM_FILE / the Makefile)
        initial $readmemh(PROGRAM_FILE, rom_mem);
    end

    // Synchronous ROM read (infers Gowin BSRAM cleanly)
    always_ff @(posedge cpu_clk) begin
        rom_q <= rom_mem[rom_addr];
    end

    // ---------------------------------------------------------
    // 3. CPU Instance & Board I/O Mapping
    // ---------------------------------------------------------
    logic [9:0] cpu_inp;
    logic [9:0] cpu_out;

    assign cpu_inp = {9'b0, ~btn_b_n}; // Active-high button signal on inp[0]

    // Onboard RGB LED is active-low (0 = ON, 1 = OFF)
    assign led_r_n = ~cpu_out[0];
    assign led_b_n = ~cpu_out[1];
    assign led_g_n = ~cpu_out[2];

    cpu_1bit u_cpu (
        .clk   (cpu_clk),
        .rst_n (btn_a_n),
        .Inst  (rom_q[14:10]),
        .Data  (rom_q[9:0]),
        .inp   (cpu_inp),
        .out   (cpu_out),
        .Rom   (rom_addr)
    );

endmodule
