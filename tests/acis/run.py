#!/usr/bin/env python3
"""Cases for tools/acis.py's placement of body points by the SAB transform record.

Each case builds SAB bytes by hand: position tokens (0C FFFFFFFF 13 and three doubles), as
scan_points reads them, and a transform record holding the text token vwx-export writes
(tag 0x12, u32 length, "a b c d e f g h i tx ty tz scale ..."). Exit status 0 when every
case passes. Prints "ok <case>" per passing case and "N failed" at the end.
"""
import importlib.util
import os
import struct
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location('acis', os.path.join(HERE, '..', '..', 'tools', 'acis.py'))
acis = importlib.util.module_from_spec(spec)
spec.loader.exec_module(acis)


def point(x, y, z):
    return b'\x0c\xff\xff\xff\xff\x13' + struct.pack('<3d', x, y, z)


def transform(t, scale=1):
    text = ('1 0 0 0 1 0 0 0 1 %r %r %r %r no_rotate no_reflect no_shear ' % (t[0], t[1], t[2], scale)).encode()
    return b'transform\x12' + struct.pack('<I', len(text)) + text


failed = 0


def case(name, got, want):
    global failed
    if all(abs(g - w) <= 1e-12 for gp, wp in zip(got, want) for g, w in zip(gp, wp)) and len(got) == len(want):
        print('ok', name)
    else:
        failed += 1
        print('FAIL', name, 'got', got, 'want', want)


# A body centred at (10, 20, 30): its local point (1, 2, 3) is (11, 22, 33) in the drawing.
blob = point(1, 2, 3) + transform((10, 20, 30))
tr = acis.sab_transform(blob)
case('a body point is placed by its transform', acis.apply_transform(acis.scan_points(blob, 1e6), tr), [(11, 22, 33)])

# No transform record: the point stays as stored, and sab_transform says so.
blob = point(1, 2, 3)
case('a body without a transform keeps its local point', acis.apply_transform(acis.scan_points(blob, 1e6), acis.sab_transform(blob)), [(1, 2, 3)])
if acis.sab_transform(blob) is not None:
    failed += 1
    print('FAIL a body without a transform: sab_transform is not None')

# Two bodies with the same local box at two centres: the placed points span both, where the
# local points of both lie in one box about the origin (the bug this fixes).
a = point(-1, -1, 0) + point(1, 1, 0) + transform((100, 0, 0))
b = point(-1, -1, 0) + point(1, 1, 0) + transform((0, 200, 0))
pts = acis.apply_transform(acis.scan_points(a, 1e6), acis.sab_transform(a)) + acis.apply_transform(acis.scan_points(b, 1e6), acis.sab_transform(b))
case('two bodies keep their own places', pts, [(99, -1, 0), (101, 1, 0), (-1, 199, 0), (1, 201, 0)])

print(f'{failed} failed')
sys.exit(1 if failed else 0)
