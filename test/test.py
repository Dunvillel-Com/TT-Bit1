# SPDX-License-Identifier: Apache-2.0
import cocotb
from cocotb.clock import Clock
from cocotb.triggers import ClockCycles

ROUND = 12           # clocks per CPU instruction
PASS_CLOCKS = 40 * ROUND   # tt_echo.asm is 33 instructions per pass; wait a bit over one pass


async def reset(dut):
    cocotb.start_soon(Clock(dut.clk, 10, unit="us").start())
    dut.ena.value = 1
    dut.ui_in.value = 0
    dut.uio_in.value = 0
    dut.rst_n.value = 0
    await ClockCycles(dut.clk, 10)
    dut.rst_n.value = 1


@cocotb.test()
async def test_echo(dut):
    """tt_echo.asm copies ui_in[7:0] to uo_out[7:0] one bit at a time."""
    await reset(dut)
    assert dut.uo_out.value == 0

    for pattern in (0xA5, 0x3C, 0xFF, 0x00, 0x81):
        dut.ui_in.value = pattern
        await ClockCycles(dut.clk, 2 * PASS_CLOCKS)   # input is sampled mid-pass, so allow two passes
        assert dut.uo_out.value == pattern, f"uo_out={dut.uo_out.value} expected {pattern:#04x}"


@cocotb.test()
async def test_pc_pins(dut):
    """uio[7:2] shows the program counter; it must advance by one every 12 clocks."""
    await reset(dut)
    seen = set()
    for _ in range(8):
        await ClockCycles(dut.clk, ROUND)
        seen.add(int(dut.uio_out.value) >> 2)
    assert len(seen) >= 6, f"program counter not advancing: {sorted(seen)}"
    assert dut.uio_oe.value == 0xFF


@cocotb.test()
async def test_reset_restarts(dut):
    """Reset returns the CPU to address 0 and clears the outputs."""
    await reset(dut)
    dut.ui_in.value = 0xFF
    await ClockCycles(dut.clk, 2 * PASS_CLOCKS)
    assert dut.uo_out.value == 0xFF
    dut.rst_n.value = 0
    await ClockCycles(dut.clk, 3)
    assert dut.uo_out.value == 0
    assert (int(dut.uio_out.value) >> 2) == 0
