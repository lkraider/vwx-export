#!/usr/bin/env python3
"""Write a synthetic .vwx that exercises the decoder without a real document.

A real document is the better test, but the one with 11 such layer names is 102 MB
and minutes per run, which makes it a bad thing to depend on for a regression check
of the layer scan. This builds a ~2 KB document that contains the parts the code must
get right:

  * the 148-byte preamble, with the fields `sections` cross-checks
  * a body that is a plain node chain rather than Snappy (the `a4 2c 79 05` marker)
  * a layer node (type 31) with a name and a title, so the layer table prints
  * 11 layer names in the vendor's string form, to pin the behaviour
    of the single-pass layer finder at 11/11 instead of 0/11

The output is deterministic: same bytes every run. From the repository root:

    python3 tools/make_synthetic.py OUT/synthetic-layers.vwx
"""

import struct
import sys

LAYER_NAMES = [
    "plot_L01", "plot_L02", "plot_Upper", "plot_Storage",
    "D_L1", "D_L2", "D_Top1", "D_Outside",
    "D_Annex1", "D_Gardening", "D_Shrub",
]

NODE_MAGIC = bytes.fromhex("a42c7905")
PREAMBLE_LEN = 148
REC1_SIZE = 200
REC2_SIZE = 64


def utf16_field(text):
    """The vendor's string form: u32 byte length, then UTF-16LE, no terminator."""
    raw = text.encode("utf-16-le")
    return struct.pack("<I", len(raw)) + raw


def node(td_type, payload):
    """One 84-byte header plus payload. Size at 0 covers the whole node."""
    size = 84 + len(payload)
    h = bytearray(84)
    struct.pack_into("<I", h, 0, size)
    h[8:12] = NODE_MAGIC
    h[25] = td_type
    h[31] = 0x40
    h[47] = 0x12
    h[80:84] = b"TEST"
    return bytes(h) + payload


def layer_node(name, title):
    """Type 31: the name field begins at +674, exactly as the real layout has it."""
    payload = bytearray(700 - 84)
    fields = utf16_field(name) + utf16_field(title)
    payload[674 - 84:674 - 84 + len(fields)] = fields
    return node(31, bytes(payload))


def build():
    pre = bytearray(PREAMBLE_LEN)
    struct.pack_into(">I", pre, 0, REC1_SIZE)      # record 1 size, as `sections` reads it
    struct.pack_into(">I", pre, 8, PREAMBLE_LEN)   # preamble length
    pre[14:23] = b"VW24.0.0\x00"                   # format version token
    pre[23:31] = b"VW31.6.0"                       # writer version token
    pre[0x20:0x20 + 8] = b"TESTLIC\x00"            # licence
    struct.pack_into(">I", pre, 0x50, 872399)      # build digits, must match BUILD:
    pre[0x58:0x58 + 16] = b"BUILD: 872399\x00\x00\x00"

    body = bytearray()
    body += layer_node("Synthetic Layer", "")
    body += layer_node("A1.1", "Synthetic Sheet")
    # Other node types, so the walk is not a layer-only special case, plus a layer
    # node too short to hold the name field, which must be skipped rather than read.
    body += node(2, b"\x00" * 32)
    body += node(76, b"\x00" * 16)
    body += node(31, b"\x00" * 596)
    # A run of names that is not node-framed, so the walk stops here and has to say
    # why instead of reading past it.
    body += b"".join(utf16_field(name) for name in LAYER_NAMES)

    # +4 so the body length is padded to a multiple of 8, mirroring the real layout.
    pad = (-len(body)) % 8
    body += b"\x00" * pad

    stream = bytes(body)
    out = bytearray()
    out += bytes(pre)                       # 0x0000 preamble
    out += bytes(REC1_SIZE)                 # 0x0094 record 1, zero filled
    # `decode` takes the body start as preamble length + record 1 size, both read
    # big endian, so the first node must begin exactly here. The two fields are the
    # same number written in the two byte orders the format uses.
    assert len(out) == PREAMBLE_LEN + REC1_SIZE
    out += stream
    out += struct.pack("<I", 0)             # the trailing u32 the format always ends with
    # Record 1's own first field is its size, little endian - the same number the
    # preamble states big endian at offset 0. `sections` cross-checks the two.
    struct.pack_into("<I", out, PREAMBLE_LEN, REC1_SIZE)
    struct.pack_into(">I", out, 0x54, len(out))  # declared file size
    return bytes(out)


def main():
    if len(sys.argv) != 2:
        print(__doc__.strip().splitlines()[-1], file=sys.stderr)
        return 2
    data = build()
    with open(sys.argv[1], "wb") as fh:
        fh.write(data)
    print(f"wrote {sys.argv[1]}: {len(data)} bytes")
    return 0


if __name__ == "__main__":
    sys.exit(main())
