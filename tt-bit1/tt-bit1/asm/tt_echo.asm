; Tiny Tapeout bring-up program: copies ui_in[7:0] to uo_out[7:0], one bit at a time.
; Per bit k:  B = 1<<k ; A = inp & (1<<k) ; F = (A == B) ; out[k] = F
; (33 instructions, ~400 clocks per pass.)
loop:   SETB 0x001
        IN   0x001
        CMPEQ
        OUT  0x001
        SETB 0x002
        IN   0x002
        CMPEQ
        OUT  0x002
        SETB 0x004
        IN   0x004
        CMPEQ
        OUT  0x004
        SETB 0x008
        IN   0x008
        CMPEQ
        OUT  0x008
        SETB 0x010
        IN   0x010
        CMPEQ
        OUT  0x010
        SETB 0x020
        IN   0x020
        CMPEQ
        OUT  0x020
        SETB 0x040
        IN   0x040
        CMPEQ
        OUT  0x040
        SETB 0x080
        IN   0x080
        CMPEQ
        OUT  0x080
        JMP loop
