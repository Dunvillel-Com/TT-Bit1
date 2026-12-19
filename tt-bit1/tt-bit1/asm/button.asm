; Blue LED (out[1]) follows button B (inp[0]).
        SETB 1
loop:   IN 0x001      ; A = inp & 1
        CMPEQ         ; F = (A == B) = button pressed
        OUT 0x002
        JMP loop
