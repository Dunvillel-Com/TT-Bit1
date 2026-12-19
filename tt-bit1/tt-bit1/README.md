![](../../workflows/gds/badge.svg) ![](../../workflows/docs/badge.svg) ![](../../workflows/test/badge.svg) ![](../../workflows/fpga/badge.svg)

# 1-bit serial CPU (Tiny Tapeout + Tang Nano 1K)

A bit-serial CPU whose 10-bit registers are lists of single-bit flip-flops.
Datasheet / how it works: [docs/info.md](docs/info.md).

| Path | What |
|---|---|
| `src/cpu_1bit.sv` | the CPU (single source for both targets) |
| `src/project.v`, `src/bit1_rom.v` | Tiny Tapeout wrapper + generated constant ROM |
| `test/` | cocotb tests (`cd test && make`) |
| `asm/`, `tools/asm.py`, `tools/gen_rom.py` | assembler, golden model, ROM generator |
| `fpga/tangnano1k/` | Sipeed Tang Nano 1K project (see its CHANGES.md for the code review) |

## Getting it onto Tiny Tapeout

1. Fill in `author` (and `discord`) in `info.yaml`. Optionally rename the module
   `tt_um_bit1_serial_cpu` to include your GitHub user name (change it in `info.yaml`,
   `src/project.v` and `test/tb.v`).
2. Push this folder to a new GitHub repository.
3. Settings -> Pages -> Source: **GitHub Actions**. Enable Actions.
4. The `gds` workflow hardens the design with LibreLane and reports area/timing; `test`
   runs the cocotb tests (RTL, then gate level); `docs` builds the datasheet.
5. If `gds` fails for lack of space, set `tiles: "1x2"` in `info.yaml`
   (my estimate says 1x1 should fit, but only the real flow can tell).
