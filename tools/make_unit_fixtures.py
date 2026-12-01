#!/usr/bin/env python3
"""Write one small .vwx per document-unit encoding the exporter has to read.

The unit block is the one field that rescales every coordinate in the export, it moves
between versions, and its name changes encoding on the way: VW20 to VW23.0.3 write a
length-prefixed ASCII string at 0x190, VW23.0.6 writes UTF-16LE at 0x1a0, and VW23.0.2
and VW24 write UTF-16LE at 0x1ac. The only documents that exercise four of those cases
are the clock samples, which live outside the repository, so a regression in the decoder
would go unnoticed on a fresh checkout.

These fixtures put one variant each in a ~1 KB file, so `vwx-export info` and the `$INSUNITS`
the exporter writes are pinned per version without depending on any external sample.
Two of them are negative: a file with no block at all, and a file with a plausible
`unitsPerInch` but no readable name, which must still read as "no block" rather than
picking up the double.

    python3 tools/make_unit_fixtures.py OUT
"""

import os
import struct
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_synthetic import node, layer_node  # noqa: E402

PREAMBLE_LEN = 148
# Large enough that the unit block sits inside record 1 rather than in the body, since
# the body start is preamble length + record 1 size, both read from the header.
REC1_SIZE = 0x200

UNITS_PER_INCH = {
    "mm": 25.4,
    "cm": 2.54,
    "m": 0.0254,
    "in": 1.0,
    "ft": 1.0 / 12.0,
}

# version token, offset, encoding, unitsPerInch, document unit name
CASES = [
    ("unit-vw24-mm", "VW24.0.0", 0x1AC, "utf16", UNITS_PER_INCH["mm"], "Millimeters"),
    ("unit-vw23.0.2-m", "VW23.0.2", 0x1AC, "utf16", UNITS_PER_INCH["m"], "Meters"),
    ("unit-vw23.0.6-feet-inches", "VW23.0.6", 0x1A0, "utf16", UNITS_PER_INCH["in"], "Feet & Inches"),
    ("unit-vw21-pascal-cm", "VW21.0.6", 0x190, "pascal", UNITS_PER_INCH["cm"], "Centimeters"),
    ("unit-vw20-pascal-inches", "VW20.0.2", 0x190, "pascal", UNITS_PER_INCH["in"], "Inches"),
    # A unit this exporter cannot write. The document still says something, and that
    # has to read differently from a document that says nothing.
    ("unit-unknown", "VW24.0.0", 0x1AC, "utf16", 3.0, "Furlongs"),
    # A plausible unitsPerInch with no readable name must not be taken as a unit block.
    ("unit-noname", "VW24.0.0", 0x1AC, "none", UNITS_PER_INCH["mm"], ""),
    # No block anywhere: the header is all zeros where one would be.
    ("unit-none", "VW24.0.0", None, "none", 0.0, ""),
]

# The area and volume factors real documents carry. They are the *display* unit's
# factors, not the base unit's, so nothing validates them - but the fixture should hold
# the same shape as a real block rather than zeros, or it would not be the same code path.
AREA_PER_SQ_INCH = 0.00064516
VOLUME_PER_CU_INCH = 16.387064


def unit_block(offset, upi, unit_name, encoding):
    """A 0x40-byte unit block: three f64, a u16 display enum, then the name."""
    b = bytearray(0x40)
    struct.pack_into("<d", b, 0, upi)
    struct.pack_into("<d", b, 8, AREA_PER_SQ_INCH)
    struct.pack_into("<d", b, 16, VOLUME_PER_CU_INCH)
    struct.pack_into("<H", b, 0x18, 0)
    if encoding == "utf16":
        raw = unit_name.encode("utf-16-le") + b"\x00\x00"
    elif encoding == "pascal":
        raw = bytes([len(unit_name)]) + unit_name.encode("ascii")
    else:
        raw = b"\x00\x00\x00\x00"
    b[0x1A:0x1A + len(raw)] = raw
    return offset, bytes(b)


def body():
    """The same node chain the layers fixture uses, so `dxf` has a body to walk."""
    b = bytearray()
    b += layer_node("Synthetic Layer", "")
    b += node(2, b"\x00" * 32)
    b += (-len(b)) % 8 * b"\x00"
    return bytes(b)


def build(version, off, encoding, upi, unit_name):
    pre = bytearray(PREAMBLE_LEN)
    struct.pack_into(">I", pre, 0, REC1_SIZE)       # what `sections` cross-checks
    struct.pack_into(">I", pre, 8, PREAMBLE_LEN)
    token = version.encode("ascii")
    pre[14:14 + len(token)] = token
    pre[0x20:0x20 + 8] = b"TESTLIC\x00"
    struct.pack_into(">I", pre, 0x50, 872399)
    pre[0x58:0x58 + 16] = b"BUILD: 872399\x00\x00\x00"

    out = bytearray(pre) + bytearray(REC1_SIZE)
    assert len(out) == PREAMBLE_LEN + REC1_SIZE
    if off is not None:
        at, blk = unit_block(off, upi, unit_name, encoding)
        assert at + len(blk) <= len(out), "unit block must land inside record 1"
        out[at:at + len(blk)] = blk
    out += body()
    out += struct.pack("<I", 0)
    # Record 1's first field is the size the preamble states big endian at offset 0.
    struct.pack_into("<I", out, PREAMBLE_LEN, REC1_SIZE)
    struct.pack_into(">I", out, 0x54, len(out))
    return bytes(out)


def main():
    if len(sys.argv) != 2:
        print(__doc__.strip().splitlines()[-1], file=sys.stderr)
        return 2
    outdir = sys.argv[1]
    os.makedirs(outdir, exist_ok=True)
    for name, version, off, enc, upi, unit_name in CASES:
        path = os.path.join(outdir, name + ".vwx")
        data = build(version, off, enc, upi, unit_name)
        with open(path, "wb") as fh:
            fh.write(data)
        where = "no block" if off is None else f"0x{off:x} {enc}"
        print(f"wrote {path}: {len(data)} bytes, {where}, {unit_name or '-'}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
