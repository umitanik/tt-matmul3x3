<!---

This file is used to generate your project datasheet. Please fill in the information below and delete any unused
sections.

You can also include images in this folder and reference them in the markdown. Each image must be less than
512 kb in size, and the combined size of all images must be less than 1 MB.
-->

## How it works

This design is a **5×5 unsigned 8-bit matrix multiplier**. It computes
`C = A · B` where `A` and `B` are 5×5 matrices of 8-bit unsigned
integers. Each element of `C` is the sum of five 16-bit products, so the
result is 24 bits wide and cannot overflow:
`5 · 255 · 255 = 325 125 < 2^24`.

Because the chip only has 24 user I/O bits, the matrices cannot be
loaded in parallel. Instead the design exposes a simple **byte-stream
protocol** driven by a small finite-state machine:

```
S_LOAD_A → S_LOAD_B → S_WAIT → ┌── S_COMPUTE ── S_READ ──┐ ...  → S_DONE
                               └─────────── 25× ─────────┘
```

* **S_LOAD_A / S_LOAD_B:** every rising edge of `LOAD_EN` latches the
  byte on `DATA_IN[7:0]` into the next slot of the on-chip A or B
  memory (row-major, 25 bytes each).
* **S_COMPUTE:** when `START` rises after both matrices are loaded, the
  multiplier accumulates one product per clock for five cycles,
  producing a 24-bit element of `C`.
* **S_READ:** `OUT_VALID` is asserted; the user reads three bytes of the
  result (MSB first) by pulsing `READ_EN`. After the third pulse the FSM
  automatically advances to the next `(i, j)` and computes again.
* **S_DONE:** after the 25th element has been read, `DONE` is asserted
  and stays high until reset.

Status pins (`BUSY`, `DONE`, `OUT_VALID`) are exposed on the
bidirectional bus so a host MCU can poll progress without bit-banging.

Reset (`rst_n` low) clears all state and returns to `S_LOAD_A`.

## How to test

The host (MCU, FPGA, USB-GPIO, etc.) drives the chip in this order:

1. Hold `rst_n` low for a few clocks, then release.
2. **Load A:** for each of the 25 elements (row-major) put the byte on
   `ui_in[7:0]`, pulse `LOAD_EN` high for one clock, low for one clock.
3. **Load B:** same as A; the FSM auto-switches after the 25th byte.
4. **Start:** pulse `START` high for one clock. `BUSY` stays high.
5. **Read 25 results:** for each element, wait for `OUT_VALID = 1`,
   then read three bytes (MSB, MID, LSB) on `uo_out[7:0]`, pulsing
   `READ_EN` between bytes. The FSM transparently computes the next
   element while the user reads.
6. After the 75th byte, `DONE` goes high.

Sanity-check vectors:
* `A = I_5`, any `B` → `C == B`.
* `A = B = [[255]*5]*5` → every `C[i][j] = 0x04F605` (= 325 125).

The cocotb testbench in `test/test.py` covers identity, a small
hand-computed case, the maximum-value case, and a randomized case.

## External hardware

None. A microcontroller, FPGA, or USB-GPIO interface is enough to drive
the byte-stream protocol. No buffers, level shifters, or analog parts
are required.
