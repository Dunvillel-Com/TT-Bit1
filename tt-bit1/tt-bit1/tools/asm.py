#!/usr/bin/env python3
"""
Tiny assembler + golden model for the 1-bit serial CPU (cpu_1bit).

  python tools/asm.py asm/selftest.asm -o build/selftest.hex            # assemble
  python tools/asm.py asm/selftest.asm -o build/selftest.hex --trace build/selftest.exp --inp 0x155

Output .hex: one 15-bit word per line ({Inst[4:0], Data[9:0]}) as 4 hex digits, 1024 lines,
usable with $readmemh.  --trace writes the expected A,B,F,out after every executed
instruction (used by sim/tb_cpu.sv).

Syntax:  [label:] MNEMONIC [operand]   ; comment      .org N
Mnemonics: NOP SETA SETB ADD SAVE LOAD SWAP CMPEQ CMPGT INVF JMP JMPF
           AEQF OR AND XOR NOT NEG IN OUT
Operands are numbers (decimal/0x/0b) or labels (for JMP/JMPF).
SAVE/LOAD operand = RAM slot 0..7 (R1..R8).
"""
import argparse, re, sys

MASK = 0x3FF
# opcode number n (1..19) -> 5-bit field written LSB-first
def lsbfirst(n): return int(format(n, '05b')[::-1], 2)
OPS = ["SETA","SETB","ADD","SAVE","LOAD","SWAP","CMPEQ","CMPGT","INVF","JMP",
       "JMPF","AEQF","OR","AND","XOR","NOT","NEG","IN","OUT"]
OPNUM = {m: i+1 for i, m in enumerate(OPS)}; OPNUM["NOP"] = 0
HALT_ADDR = 1023

def num(tok, labels):
    if tok in labels: return labels[tok]
    return int(tok, 0)

def assemble(text):
    prog, labels, pc, lines = {}, {}, 0, []
    for ln, raw in enumerate(text.splitlines(), 1):
        s = raw.split(';')[0].strip()
        if not s: continue
        while True:
            m = re.match(r'^(\w+):\s*(.*)$', s)
            if not m: break
            labels[m.group(1)] = pc; s = m.group(2)
        if not s: continue
        parts = s.split()
        if parts[0].lower() == '.org':
            pc = int(parts[1], 0); continue
        lines.append((pc, ln, parts)); pc += 1
    for pc, ln, parts in lines:
        mn = parts[0].upper()
        if mn not in OPNUM: sys.exit(f"line {ln}: unknown mnemonic {parts[0]}")
        val = num(parts[1], labels) if len(parts) > 1 else 0
        if not 0 <= val <= MASK: sys.exit(f"line {ln}: operand out of range")
        if pc >= 1024: sys.exit(f"line {ln}: address {pc} out of ROM")
        prog[pc] = (OPNUM[mn], val)
    return prog

def words(prog):
    return [(lsbfirst(prog.get(a, (0, 0))[0]) << 10) | prog.get(a, (0, 0))[1] for a in range(1024)]

def run(prog, inp=0, max_steps=100000):
    """Golden model; mirrors the RTL (Rom is one ahead; halts when Rom reaches 1023)."""
    A=B=F=out=0; R=[0]*8; rom=0; trace=[]
    for _ in range(max_steps):
        if rom == HALT_ADDR: break
        fetch = rom; rom += 1
        if rom == HALT_ADDR: break           # RTL freezes before executing
        op, d = prog.get(fetch, (0, 0))
        name = "NOP" if op == 0 else OPS[op-1]
        if   name=="SETA": A=d
        elif name=="SETB": B=d
        elif name=="ADD":  A=(A+B)&MASK
        elif name=="SAVE": R[d&7]=A
        elif name=="LOAD": A=R[d&7]
        elif name=="SWAP": A,B=B,A
        elif name=="CMPEQ":F=int(A==B)
        elif name=="CMPGT":F=int(A>B)
        elif name=="INVF": F^=1
        elif name=="JMP":  rom=d
        elif name=="JMPF":
            if F: rom=d
        elif name=="AEQF": A=MASK if F else 0
        elif name=="OR":   A|=B
        elif name=="AND":  A&=B
        elif name=="XOR":  A^=B
        elif name=="NOT":  A=(~A)&MASK
        elif name=="NEG":  A=(-A)&MASK
        elif name=="IN":   A=inp&d&MASK
        elif name=="OUT":
            out=(out&~d&MASK)|(F*d)
        trace.append((A,B,F,out))
    return trace

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("src"); ap.add_argument("-o", "--out", required=True)
    ap.add_argument("--trace"); ap.add_argument("--inp", default="0")
    a = ap.parse_args()
    prog = assemble(open(a.src).read())
    with open(a.out, "w") as f:
        for w in words(prog): f.write(f"{w:04x}\n")
    if a.trace:
        with open(a.trace, "w") as f:
            for A,B,F,o in run(prog, int(a.inp, 0)):
                f.write(f"{A:03x} {B:03x} {F:x} {o:03x}\n")
    print(f"assembled {len(prog)} instructions -> {a.out}")

if __name__ == "__main__": main()
