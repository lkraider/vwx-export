#!/usr/bin/env python3
"""Write a copy of a Snappy-bodied .vwx whose body is the decoded node stream.

usage: unpack.py <in.vwx> <stream.bin> <out.vwx>
The body start is preamble u32 at 0x08 + u32 at 0x00 (as in cmdDecode). The
u32 at 0x54, the file length, is rewritten. `vwx-export decode` then takes the raw-node
path, so byte flips land in the node walker and the DXF writer and not in the
Snappy decoder, which rejects almost every flip.
"""
import struct, sys

d = bytearray(open(sys.argv[1], "rb").read())
s = open(sys.argv[2], "rb").read()
start = struct.unpack_from(">I", d, 8)[0] + struct.unpack_from(">I", d, 0)[0]
out = d[:start] + s
struct.pack_into(">I", out, 0x54, len(out))
open(sys.argv[3], "wb").write(out)
