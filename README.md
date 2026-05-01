![](../../workflows/gds/badge.svg) ![](../../workflows/docs/badge.svg) ![](../../workflows/test/badge.svg) ![](../../workflows/fpga/badge.svg)

# tt_um_umitanik_matmul3x3 — 3×3 Serial Matrix Multiplier (4-bit)

A Tiny Tapeout project that computes `C = A · B` for two 3×3 matrices of
unsigned **4-bit** integers. Both matrices are loaded as a stream of nibbles
(lower 4 bits of each byte), the result is computed on-chip, and each
10-bit element of `C` is read back as 2 bytes.

- [Read the project datasheet](docs/info.md)

## Pinout

| Group  | Pin          | Function                                         |
|--------|--------------|--------------------------------------------------|
| input  | `ui[3:0]`    | `DATA_IN` — nibble to load (A then B)            |
| input  | `ui[7:4]`    | unused                                           |
| output | `uo[7:0]`    | `DATA_OUT` — current result byte                 |
| uio    | `uio[0]`     | `BUSY` (out)                                     |
| uio    | `uio[1]`     | `DONE` (out)                                     |
| uio    | `uio[2]`     | `OUT_VALID` (out)                                |
| uio    | `uio[3]`     | `LOAD_EN` (in) — rising edge latches a nibble    |
| uio    | `uio[4]`     | `START`   (in) — begin compute                   |
| uio    | `uio[5]`     | `READ_EN` (in) — advance to next result byte     |

`uio_oe = 0b00000111` (bits 0–2 are outputs, the rest are inputs).

## Quick start

1. Reset (`rst_n` low for a few clocks).
2. Pulse `LOAD_EN` for each of the 9 nibbles of `A` (row-major, `ui[3:0]`).
3. Pulse `LOAD_EN` for each of the 9 nibbles of `B`.
4. Pulse `START`.
5. For each of the 9 result elements: wait for `OUT_VALID`, read **2 bytes**
   (MSB → LSB) on `uo[7:0]`, pulsing `READ_EN` between them.
6. `DONE` goes high after the 18th byte is read.

Result width is 10 bits per element (no overflow:
`3 · 15 · 15 = 675 < 2^10`). First byte carries bits `[9:8]`, second byte
carries bits `[7:0]`.

## Local simulation

```sh
cd test
make -B            # RTL simulation (icarus + cocotb)
make -B GATES=yes  # gate-level simulation (after GDS run)
```

The cocotb testbench covers identity, a small hand-computed case, the
maximum-value case, and a randomized case.

## What is Tiny Tapeout?

Tiny Tapeout is an educational project that aims to make it easier and
cheaper than ever to get your digital and analog designs manufactured on
a real chip. Visit https://tinytapeout.com.

## Resources

- [FAQ](https://tinytapeout.com/faq/)
- [Digital design lessons](https://tinytapeout.com/digital_design/)
- [Learn how semiconductors work](https://tinytapeout.com/siliwiz/)
- [Join the community](https://tinytapeout.com/discord)
- [Build your design locally](https://www.tinytapeout.com/guides/local-hardening/)
