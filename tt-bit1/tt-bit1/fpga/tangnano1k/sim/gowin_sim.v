// Simulation-only stand-ins for Gowin primitives (synthesis uses the real ones).
module BUFG (input I, output O);
    assign O = I;
endmodule
