; Red LED blinks: F toggles, OUT copies F to out[0].
; (At SLOW_CLOCK=1 one instruction takes ~0.9 s, so a toggle every ~2.8 s.)
loop:   INVF
        OUT 0x001
        JMP loop
