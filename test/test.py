# SPDX-FileCopyrightText: © 2026 Umit Anik
# SPDX-License-Identifier: Apache-2.0

import random

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import ClockCycles, RisingEdge

LOAD_EN_BIT = 3
START_BIT   = 4
READ_EN_BIT = 5

BUSY_BIT      = 0
DONE_BIT      = 1
OUT_VALID_BIT = 2


def matmul(a, b):
    n = len(a)
    return [
        [sum(a[i][k] * b[k][j] for k in range(n)) for j in range(n)]
        for i in range(n)
    ]


async def setup_clock_and_reset(dut):
    cocotb.start_soon(Clock(dut.clk, 20, unit="ns").start())
    dut.ena.value = 1
    dut.ui_in.value = 0
    dut.uio_in.value = 0
    dut.rst_n.value = 0
    await ClockCycles(dut.clk, 5)
    dut.rst_n.value = 1
    await ClockCycles(dut.clk, 2)


async def pulse_bit(dut, bit, data=None):
    if data is not None:
        dut.ui_in.value = data
    dut.uio_in.value = 1 << bit
    await ClockCycles(dut.clk, 1)
    dut.uio_in.value = 0
    await ClockCycles(dut.clk, 1)


async def load_matrix(dut, m):
    for row in m:
        for v in row:
            await pulse_bit(dut, LOAD_EN_BIT, data=v)


async def trigger_start(dut):
    await pulse_bit(dut, START_BIT)


async def read_one_result(dut, timeout=200):
    cycles = 0
    while not (int(dut.uio_out.value) & (1 << OUT_VALID_BIT)):
        await ClockCycles(dut.clk, 1)
        cycles += 1
        assert cycles < timeout, "out_valid never asserted"
    bytes_out = []
    for _ in range(3):
        bytes_out.append(int(dut.uo_out.value))
        await pulse_bit(dut, READ_EN_BIT)
    return (bytes_out[0] << 16) | (bytes_out[1] << 8) | bytes_out[2]


async def run_matmul(dut, A, B):
    await load_matrix(dut, A)
    await load_matrix(dut, B)
    await trigger_start(dut)
    results = []
    for _ in range(9):
        results.append(await read_one_result(dut))
    return [results[i*3:(i+1)*3] for i in range(3)]


@cocotb.test()
async def test_reset_state(dut):
    """After reset: busy=1 (LOAD_A), done=0, out_valid=0."""
    await setup_clock_and_reset(dut)
    status = int(dut.uio_out.value)
    assert status & (1 << BUSY_BIT),     "busy should be high in LOAD_A"
    assert not (status & (1 << DONE_BIT)),     "done must be low after reset"
    assert not (status & (1 << OUT_VALID_BIT)), "out_valid must be low after reset"
    # uio_oe must be 0b00000111
    assert int(dut.uio_oe.value) == 0b00000111, \
        f"uio_oe expected 0x07, got {int(dut.uio_oe.value):#x}"


@cocotb.test()
async def test_identity_times_b(dut):
    """A = I_3, B arbitrary -> C == B."""
    await setup_clock_and_reset(dut)
    A = [[1 if i == j else 0 for j in range(3)] for i in range(3)]
    B = [[(i * 3 + j + 1) * 3 for j in range(3)] for i in range(3)]
    C = await run_matmul(dut, A, B)
    expected = matmul(A, B)
    assert C == expected, f"got {C}, expected {expected}"
    assert int(dut.uio_out.value) & (1 << DONE_BIT), "done should be high after last byte"


@cocotb.test()
async def test_known_small(dut):
    """Small hand-computable case."""
    await setup_clock_and_reset(dut)
    A = [
        [1, 2, 3],
        [4, 5, 6],
        [7, 8, 9],
    ]
    B = [
        [9, 8, 7],
        [6, 5, 4],
        [3, 2, 1],
    ]
    expected = matmul(A, B)
    C = await run_matmul(dut, A, B)
    assert C == expected, f"got {C}, expected {expected}"


@cocotb.test()
async def test_max_values(dut):
    """All 255s -> each C[i][j] = 3 * 255 * 255 = 195075 = 0x02F903, no overflow."""
    await setup_clock_and_reset(dut)
    A = [[255] * 3 for _ in range(3)]
    B = [[255] * 3 for _ in range(3)]
    C = await run_matmul(dut, A, B)
    for i in range(3):
        for j in range(3):
            assert C[i][j] == 195075, \
                f"C[{i}][{j}] = {C[i][j]:#x}, expected 0x02F903"


@cocotb.test()
async def test_random(dut):
    """Random 3x3 matmul end-to-end."""
    random.seed(0xC0FFEE)
    await setup_clock_and_reset(dut)
    A = [[random.randint(0, 255) for _ in range(3)] for _ in range(3)]
    B = [[random.randint(0, 255) for _ in range(3)] for _ in range(3)]
    expected = matmul(A, B)
    C = await run_matmul(dut, A, B)
    assert C == expected, f"got {C}, expected {expected}"
