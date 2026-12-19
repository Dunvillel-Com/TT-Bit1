; Exercises every instruction; checked against the golden model by sim/tb_cpu.sv
        SETA 5
        SETB 3
        ADD              ; A=8
        SWAP             ; A=3 B=8
        CMPGT            ; F=0
        SWAP
        CMPGT            ; F=1
        CMPEQ            ; F=0
        SETB 8
        CMPEQ            ; F=1
        INVF             ; F=0
        INVF             ; F=1
        SETA 0x2A5
        SAVE 3
        SETA 0
        LOAD 3           ; A=0x2A5
        SAVE 7
        SETA 0x155
        SAVE 0
        LOAD 7
        LOAD 0
        NOT
        NEG
        SETA 1
        NEG              ; -1
        SETA 0
        NEG              ; 0
        SETA 0x0F0
        SETB 0x03C
        OR
        SETA 0x0F0
        AND
        SETA 0x0F0
        XOR
        AEQF             ; F=1 -> A=0x3FF
        OUT 0x005
        INVF
        OUT 0x001
        IN 0x00F
        SETA 0x3FF
        SETB 0x001
        ADD              ; wraps to 0
        JMP skip
        SETA 999         ; must be skipped
skip:   JMPF never       ; F=0: not taken
        INVF
        JMPF target
        SETA 888         ; must be skipped
target: SETA 1
        JMP 1023         ; halt
never:  SETA 777
