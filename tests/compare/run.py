#!/usr/bin/env python3
"""Regression cases for tools/compare.py, built from synthetic files with known answers.

Usage: tests/compare/run.py [--compare PATH] [--only NAME ...] [-v]

Each case writes an "ours" DXF and a reference, as a DXF or as a dwgread-shaped
JSON, into a temporary directory. It runs compare.py on the pair as a command
and checks the figures it prints. The answer of each case is worked out by
hand in its comment. No case reads a file outside this repository, so all
of them run on a fresh checkout.

fixtures/dwgread-probe.{dxf,json} are a real pair: the DXF entities went through
the ODA File Converter to DWG and back through `dwgread -O JSON`. They check
that compare.py reads dwgread's field names for each entity type.

`--compare` runs another copy of compare.py, so a copy with a fix reverted can
be shown to fail its case. The copy needs tools/dwgref.py beside it.

Exit status 0 when every case passes, 1 otherwise.
"""
import argparse
import json
import math
import os
import re
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
FIXTURES = os.path.join(HERE, "fixtures")


# ------------------------------------------------------------------ DXF writer

def _num(v):
    return repr(float(v)) if isinstance(v, (int, float)) and not isinstance(v, bool) else str(v)


def ent(t, *groups):
    out = ["0", t]
    for code, v in groups:
        out += [str(code), _num(v) if code not in (8, 2, 1, 70, 90) else str(v)]
    return out


def pt(code, p):
    z = p[2] if len(p) > 2 else 0.0
    return [(code, p[0]), (code + 10, p[1]), (code + 20, z)]


def extr(n):
    return [(210, n[0]), (220, n[1]), (230, n[2])] if n else []


def lw(vs, bs=None, closed=False, layer="0", n=None, elev=None):
    g = [(8, layer), (90, len(vs)), (70, 1 if closed else 0)]
    if elev is not None:
        g.append((38, elev))
    for i, (x, y) in enumerate(vs):
        g += [(10, x), (20, y)]
        if bs and bs[i]:
            g.append((42, bs[i]))
    return ent("LWPOLYLINE", *g, *extr(n))


def heavy(vs, flag=0, layer="0"):
    """A POLYLINE with VERTEX records and SEQEND, group 70 as given."""
    out = ent("POLYLINE", (8, layer), (66, 1), (70, flag), *pt(10, (0, 0, 0)))
    for x, y in vs:
        out += ent("VERTEX", (8, layer), *pt(10, (x, y, 0)))
    return out + ent("SEQEND", (8, layer))


def arc(c, r, a0, a1, layer="0", n=None):
    c = tuple(c) + (0.0,) * (3 - len(c))
    return ent("ARC", (8, layer), *pt(10, c), (40, r), (50, a0), (51, a1), *extr(n))


def circle(c, r, layer="0", n=None):
    c = tuple(c) + (0.0,) * (3 - len(c))
    return ent("CIRCLE", (8, layer), *pt(10, c), (40, r), *extr(n))


def dim(kind, pts, value=None, rot=None, layer="0"):
    """A DIMENSION whose group 70 is `kind` and whose points are {code: (x, y)}."""
    g = [(8, layer), (70, kind)]
    pts = dict(pts)
    pts.setdefault(10, (0, 0))
    pts.setdefault(11, (0, 0))
    for code in sorted(pts):
        g += pt(code, pts[code])
    if value is not None:
        g.append((42, value))
    if rot is not None:
        g.append((50, rot))
    return ent("DIMENSION", *g)


def insert(name, at, attribs, layer="0"):
    out = ent("INSERT", (8, layer), (66, 1), (2, name), *pt(10, at))
    for tag, value in attribs:
        out += ent("ATTRIB", (8, layer), *pt(10, at), (1, value), (2, tag))
    return out + ent("SEQEND", (8, layer))


def write_dxf(path, ents, insunits=None):
    hdr = ["9", "$INSUNITS", "70", str(insunits)] if insunits is not None else []
    body = ["0", "SECTION", "2", "HEADER", *hdr, "0", "ENDSEC",
            "0", "SECTION", "2", "ENTITIES", *[x for e in ents for x in e],
            "0", "ENDSEC", "0", "EOF"]
    with open(path, "w", encoding="utf-8") as f:
        f.write("\n".join(body) + "\n")


# ------------------------------------------------------------ dwgread JSON writer

class Doc:
    """A dwgread-shaped document: `{"OBJECTS": [...]}` with handles and owners.

    Only the fields dwgref.py and compare.py read are present. The field names
    are the ones dwgread 0.14 writes, as fixtures/dwgread-probe.json shows.
    """

    def __init__(self):
        self.objs = []
        self.model = self._add({"object": "BLOCK_HEADER", "name": "*Model_Space"})
        self.layers = {}
        self.blocks = {}

    def _add(self, o):
        h = len(self.objs) + 1
        o = dict(o, handle=[0, 1, h], index=len(self.objs))
        self.objs.append(o)
        return h

    def layer(self, name):
        if name not in self.layers:
            self.layers[name] = self._add({"object": "LAYER", "name": name})
        return self.layers[name]

    def entity(self, t, layer="0", owner=None, **fields):
        return self._add(dict(fields, entity=t, layer=[5, 1, self.layer(layer)],
                              ownerhandle=[4, 1, owner or self.model]))

    def block(self, name):
        if name not in self.blocks:
            self.blocks[name] = self._add({"object": "BLOCK_HEADER", "name": name})
        return self.blocks[name]

    def lw(self, vs, bs=None, closed=False, layer="0", n=None, elev=None):
        f = {"points": [list(v) for v in vs], "bulges": list(bs or [0.0] * len(vs)),
             "flag": 512 if closed else 0}
        if n:
            f["extrusion"] = list(n)
            f["flag"] |= 1
        if elev is not None:
            f["elevation"] = elev
        return self.entity("LWPOLYLINE", layer, **f)

    def arc(self, c, r, a0, a1, layer="0", n=(0, 0, 1)):
        c = list(c) + [0.0] * (3 - len(c))
        return self.entity("ARC", layer, center=c, radius=r, start_angle=math.radians(a0),
                           end_angle=math.radians(a1), extrusion=list(n))

    def circle(self, c, r, layer="0", n=(0, 0, 1)):
        c = list(c) + [0.0] * (3 - len(c))
        return self.entity("CIRCLE", layer, center=c, radius=r, extrusion=list(n))

    def dim(self, kind, layer="0", **pts):
        f = {k: (list(v) + [0.0] * (3 - len(v)) if isinstance(v, tuple) else v)
             for k, v in pts.items()}
        f.setdefault("def_pt", [0.0, 0.0, 0.0])
        f.setdefault("text_midpt", [0.0, 0.0])
        return self.entity("DIMENSION_" + kind, layer, **f)

    def insert(self, name, at, attribs, layer="0"):
        i = self.entity("INSERT", layer, ins_pt=list(at) + [0.0] * (3 - len(at)),
                        block_header=[5, 1, self.block(name)], scale=[1.0, 1.0, 1.0],
                        rotation=0.0)
        for tag, value in attribs:
            self.entity("ATTRIB", layer, owner=i, tag=tag, text_value=value)
        return i

    def write(self, path):
        with open(path, "w", encoding="utf-8") as f:
            json.dump({"OBJECTS": self.objs}, f, indent=1)


# ------------------------------------------------------------------ the cases

CASES = []


def case(name, fix, why):
    """Register a case. `fix` is the defect number from the brief it covers."""
    def wrap(fn):
        CASES.append((name, fix, why, fn))
        return fn
    return wrap


def figure(out, section, scope="model"):
    """`(matched, total)` from the first `matched  M/N` line after `section` in `scope`."""
    head = "== model space ==" if scope == "model" else "== block contents =="
    lines = out.splitlines()
    try:
        i = lines.index(head)
    except ValueError:
        return None
    for j in range(i + 1, len(lines)):
        if lines[j].startswith("== "):
            return None
        if lines[j].startswith(section + " "):
            for k in range(j + 1, len(lines)):
                m = re.match(r"\s+matched\s+(\d+)/(\d+)", lines[k])
                if m:
                    return int(m.group(1)), int(m.group(2))
                if not lines[k].startswith(" "):
                    return None
    return None


def attributes(out, scope="model"):
    """`(identical, total)` for the attribute block of one scope."""
    blocks = re.findall(r"^attributes .*\n\s+instances whose attribute sequence is identical:"
                        r" (\d+)/(\d+)", out, re.M)
    if not blocks:
        return None
    b = blocks[0] if scope == "model" else blocks[-1]
    return int(b[0]), int(b[1])


class Run:
    def __init__(self, compare, work):
        self.compare, self.work, self.n = compare, work, 0

    def pair(self, ours, ref, args=(), ref_json=False, order=None):
        """Write the pair, run compare.py, return (exit status, stdout + stderr)."""
        self.n += 1
        o = os.path.join(self.work, f"c{self.n}-ours.dxf")
        write_dxf(o, ours)
        if ref_json:
            r = os.path.join(self.work, f"c{self.n}-ref.json")
            ref.write(r)
        else:
            r = os.path.join(self.work, f"c{self.n}-ref.dxf")
            write_dxf(r, ref)
        argv = list(order(o, r)) if order else [o, r, *args]
        p = subprocess.run([sys.executable, self.compare, *argv], capture_output=True,
                           text=True)
        return p.returncode, p.stdout + p.stderr

    def files(self, ours, ref, args=()):
        p = subprocess.run([sys.executable, self.compare, ours, ref, *args],
                           capture_output=True, text=True)
        return p.returncode, p.stdout + p.stderr


def expect(got, want):
    if got != want:
        raise AssertionError(f"got {got}, want {want}")


SQ = [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]
SQ_MM = [(x * 1000, y * 1000) for x, y in SQ]


# -- 1. one normalisation for the reference, whatever its format

@case("attrib-dxf-ref-2d-name-and-unit", 1,
      "ours in mm names the block Chair; the reference DXF is in metres and names it"
      " 'Chair (2D)'. The divisor is 1000 from the square. The sequences are equal: 1/1.")
def _(run):
    ours = [lw(SQ_MM, closed=True), insert("Chair", (2000, 3000), [("A", "1"), ("B", "2")], "L1")]
    ref = [lw(SQ, closed=True), insert("Chair (2D)", (2, 3), [("A", "1"), ("B", "2")], "L1")]
    rc, out = run.pair(ours, ref)
    expect(rc, 0)
    expect(attributes(out), (1, 1))


@case("attrib-dwg-ref-2d-name-and-unit", 1,
      "the same pair with the reference as dwgread JSON: 1/1, as on the DXF path.")
def _(run):
    ours = [lw(SQ_MM, closed=True), insert("Chair", (2000, 3000), [("A", "1"), ("B", "2")], "L1")]
    d = Doc()
    d.lw(SQ, closed=True)
    d.insert("Chair (2D)", (2, 3), [("A", "1"), ("B", "2")], "L1")
    rc, out = run.pair(ours, d, ref_json=True)
    expect(rc, 0)
    expect(attributes(out), (1, 1))


@case("attrib-dxf-ref-value-differs", 1,
      "control: the reference value of B is 3, so the sequences differ: 0/1.")
def _(run):
    ours = [lw(SQ_MM, closed=True), insert("Chair", (2000, 3000), [("A", "1"), ("B", "2")], "L1")]
    ref = [lw(SQ, closed=True), insert("Chair (2D)", (2, 3), [("A", "1"), ("B", "3")], "L1")]
    rc, out = run.pair(ours, ref)
    expect(attributes(out), (0, 1))


@case("attrib-dxf-ref-position-sub-mm", 1,
      "the reference instance sits at (2.0004, 3) m, which is 0.4 mm off: after scaling and"
      " rounding to 3 decimals of a mm the keys differ, so 0/1.")
def _(run):
    ours = [lw(SQ_MM, closed=True), insert("Chair", (2000, 3000), [("A", "1")], "L1")]
    ref = [lw(SQ, closed=True), insert("Chair (2D)", (2.0004, 3), [("A", "1")], "L1")]
    rc, out = run.pair(ours, ref)
    expect(attributes(out), (0, 1))


# -- 2. RADIUS, DIAMETER, ANG2LN and ORDINATE read their own points

@case("dim-radius-different", 2,
      "RADIUS of a circle at (0,0) r1 against one at (50,50) r7: 0/1.")
def _(run):
    rc, out = run.pair([dim(4, {10: (0, 0), 15: (1, 0)}, 1.0)],
                       [dim(4, {10: (50, 50), 15: (57, 50)}, 7.0)], ["--div", "1"])
    expect(figure(out, "dimensions"), (0, 1))


@case("dim-radius-same", 2, "the same RADIUS on both sides: 1/1.")
def _(run):
    rc, out = run.pair([dim(4, {10: (50, 50), 15: (57, 50)}, 7.0)],
                       [dim(4, {10: (50, 50), 15: (57, 50)}, 7.0)], ["--div", "1"])
    expect(figure(out, "dimensions"), (1, 1))


@case("dim-radius-dwg", 2,
      "RADIUS against dwgread JSON: def_pt is group 10, first_arc_pt is group 15. Same: 1/1,"
      " and a reference radius 7 at (50,50) against ours r1 at (0,0): 0/1.")
def _(run):
    d = Doc()
    d.dim("RADIUS", def_pt=(50, 50), first_arc_pt=(57, 50), act_measurement=7.0)
    rc, out = run.pair([dim(4, {10: (50, 50), 15: (57, 50)}, 7.0)], d, ["--div", "1"],
                       ref_json=True)
    expect(figure(out, "dimensions"), (1, 1))
    rc, out = run.pair([dim(4, {10: (0, 0), 15: (1, 0)}, 1.0)], d, ["--div", "1"],
                       ref_json=True)
    expect(figure(out, "dimensions"), (0, 1))


@case("dim-diameter", 2,
      "DIAMETER (-1,0)-(1,0) against (-9,0)-(9,0): 0/1. Against itself with the two points"
      " swapped: 1/1, since a diameter has no direction.")
def _(run):
    rc, out = run.pair([dim(3, {10: (1, 0), 15: (-1, 0)}, 2.0)],
                       [dim(3, {10: (9, 0), 15: (-9, 0)}, 18.0)], ["--div", "1"])
    expect(figure(out, "dimensions"), (0, 1))
    rc, out = run.pair([dim(3, {10: (1, 0), 15: (-1, 0)}, 2.0)],
                       [dim(3, {10: (-1, 0), 15: (1, 0)}, 2.0)], ["--div", "1"])
    expect(figure(out, "dimensions"), (1, 1))


@case("dim-ordinate", 2,
      "ORDINATE: feature (3,4) against (5,4): 0/1. Same feature and origin, X-type against"
      " Y-type (group 70 bit 64): 0/1. Same feature and leader, origin (0,0) against (1,0):"
      " 0/1. Same everything against dwgread's flag2 1: 1/1.")
def _(run):
    rc, out = run.pair([dim(6 | 64, {10: (0, 0), 13: (3, 4), 14: (3, 9)}, 3.0)],
                       [dim(6 | 64, {10: (0, 0), 13: (5, 4), 14: (5, 9)}, 5.0)], ["--div", "1"])
    expect(figure(out, "dimensions"), (0, 1))
    rc, out = run.pair([dim(6 | 64, {10: (0, 0), 13: (3, 4), 14: (3, 9)}, 3.0)],
                       [dim(6 | 64, {10: (1, 0), 13: (3, 4), 14: (3, 9)}, 2.0)], ["--div", "1"])
    expect(figure(out, "dimensions"), (0, 1))
    rc, out = run.pair([dim(6 | 64, {10: (0, 0), 13: (3, 4), 14: (3, 9)}, 3.0)],
                       [dim(6, {10: (0, 0), 13: (3, 4), 14: (3, 9)}, 4.0)], ["--div", "1"])
    expect(figure(out, "dimensions"), (0, 1))
    d = Doc()
    d.dim("ORDINATE", def_pt=(0, 0), feature_location_pt=(3, 4), leader_endpt=(3, 9),
          flag2=1, act_measurement=3.0)
    rc, out = run.pair([dim(6 | 64, {10: (0, 0), 13: (3, 4), 14: (3, 9)}, 3.0)], d,
                       ["--div", "1"], ref_json=True)
    expect(figure(out, "dimensions"), (1, 1))


@case("dim-ang2ln", 2,
      "ANG2LN: lines (0,0)-(1,0) and (0,0)-(0,1) against (0,0)-(1,0) and (0,0)-(1,1): 0/1."
      " Against dwgread's xline1start/end and xline2start/end with the same lines: 1/1.")
def _(run):
    ours = [dim(2, {13: (0, 0), 14: (1, 0), 15: (0, 0), 10: (0, 1), 16: (0.5, 0.5)}, math.pi / 2)]
    rc, out = run.pair(ours, [dim(2, {13: (0, 0), 14: (1, 0), 15: (0, 0), 10: (1, 1),
                                      16: (0.5, 0.2)}, math.pi / 4)], ["--div", "1"])
    expect(figure(out, "dimensions"), (0, 1))
    d = Doc()
    d.dim("ANG2LN", xline1start_pt=(0, 0), xline1end_pt=(1, 0), xline2start_pt=(0, 0),
          xline2end_pt=(0, 1), def_pt=(0.5, 0.5), act_measurement=math.pi / 2)
    rc, out = run.pair(ours, d, ["--div", "1"], ref_json=True)
    expect(figure(out, "dimensions"), (1, 1))


# -- 3. the dimension type is part of the match

@case("dim-linear-vs-aligned", 3,
      "LINEAR at 0 deg against ALIGNED on the same points (3,0),(0,4): they measure 3 and 5,"
      " so 0/1.")
def _(run):
    rc, out = run.pair([dim(0, {10: (0, 5), 13: (3, 0), 14: (0, 4)}, 3.0, rot=0.0)],
                       [dim(1, {10: (0, 5), 13: (3, 0), 14: (0, 4)}, 5.0)], ["--div", "1"])
    expect(figure(out, "dimensions"), (0, 1))


@case("dim-linear-rotation", 3,
      "LINEAR at 0 deg against LINEAR at 90 deg on the same points: 0/1. At 0 against 180,"
      " which measures the same distance: 1/1. At 30 deg against dwgread's dim_rotation"
      " pi/6: 1/1.")
def _(run):
    p = {10: (0, 5), 13: (3, 0), 14: (0, 4)}
    rc, out = run.pair([dim(0, p, 3.0, rot=0.0)], [dim(0, p, 4.0, rot=90.0)], ["--div", "1"])
    expect(figure(out, "dimensions"), (0, 1))
    rc, out = run.pair([dim(0, p, 3.0, rot=0.0)], [dim(0, p, 3.0, rot=180.0)], ["--div", "1"])
    expect(figure(out, "dimensions"), (1, 1))
    d = Doc()
    d.dim("LINEAR", def_pt=(0, 5), xline1_pt=(3, 0), xline2_pt=(0, 4),
          dim_rotation=math.pi / 6, act_measurement=0.6)
    rc, out = run.pair([dim(0, p, 0.6, rot=30.0)], d, ["--div", "1"], ref_json=True)
    expect(figure(out, "dimensions"), (1, 1))


@case("dim-aligned-same", 3, "control: ALIGNED against the same ALIGNED: 1/1.")
def _(run):
    p = {10: (0, 5), 13: (3, 0), 14: (0, 4)}
    rc, out = run.pair([dim(1, p, 5.0)], [dim(1, p, 5.0)], ["--div", "1"])
    expect(figure(out, "dimensions"), (1, 1))


# -- 4. the ANG3PT vertex is part of the match

@case("dim-ang3pt-vertex", 4,
      "ANG3PT with the same group 13 and 14 points and vertices (0,0) and (1,1): 0/1. With the"
      " same vertex: 1/1. Against dwgread's center_pt: 1/1.")
def _(run):
    a = {10: (2, 2), 13: (1, 0), 14: (0, 1), 15: (0, 0)}
    b = {10: (2, 2), 13: (1, 0), 14: (0, 1), 15: (1, 1)}
    rc, out = run.pair([dim(5, a, 90.0)], [dim(5, b, 90.0)], ["--div", "1"])
    expect(figure(out, "dimensions"), (0, 1))
    rc, out = run.pair([dim(5, a, 90.0)], [dim(5, a, 90.0)], ["--div", "1"])
    expect(figure(out, "dimensions"), (1, 1))
    d = Doc()
    d.dim("ANG3PT", def_pt=(2, 2), xline1_pt=(1, 0), xline2_pt=(0, 1), center_pt=(0, 0),
          act_measurement=math.pi / 2)
    rc, out = run.pair([dim(5, a, math.pi / 2)], d, ["--div", "1"], ref_json=True)
    expect(figure(out, "dimensions"), (1, 1))


# -- 5. an ARC on a tilted plane

# Arbitrary-axis rule, by hand. N = (1,0,0): Ax = Wz x N = (0,1,0), Ay = N x Ax = (0,0,1),
# so OCS (x, y, z) is WCS (z, x, y). ARC centre (0,0) at OCS z 5, r 1, 0..90 deg runs
# from WCS (5,1,0) through (5,.7071,.7071) to (5,0,1).
# N = (-1,0,0): Ax = (0,-1,0), Ay = (0,0,1), so OCS (x, y, z) is WCS (-z, -x, y). The
# same WCS arc is OCS z -5, from (-1,0) through (-.7071,.7071) to (0,1): 90..180 deg.

@case("arc-tilted-vs-flat", 5,
      "ARC r1 0..90 in the XY plane against the same OCS numbers with extrusion (1,0,0) at"
      " z 5, which stands in the plane x = 5: 0/1.")
def _(run):
    rc, out = run.pair([arc((0, 0), 1, 0, 90)], [arc((0, 0, 5), 1, 0, 90, n=(1, 0, 0))],
                       ["--div", "1"])
    expect(figure(out, "arcs"), (0, 1))


@case("arc-tilted-two-spellings", 5,
      "the plane-x=5 arc written with extrusion (1,0,0) and with (-1,0,0): the same curve, 1/1."
      " Against dwgread JSON with the (-1,0,0) spelling: 1/1.")
def _(run):
    ours = [arc((0, 0, 5), 1, 0, 90, n=(1, 0, 0))]
    rc, out = run.pair(ours, [arc((0, 0, -5), 1, 90, 180, n=(-1, 0, 0))], ["--div", "1"])
    expect(figure(out, "arcs"), (1, 1))
    d = Doc()
    d.arc((0, 0, -5), 1, 90, 180, n=(-1, 0, 0))
    rc, out = run.pair(ours, d, ["--div", "1"], ref_json=True)
    expect(figure(out, "arcs"), (1, 1))


@case("arc-tilted-wrong-side", 5,
      "the (-1,0,0) spelling at OCS z +5 lies in the plane x = -5: 0/1.")
def _(run):
    rc, out = run.pair([arc((0, 0, 5), 1, 0, 90, n=(1, 0, 0))],
                       [arc((0, 0, 5), 1, 90, 180, n=(-1, 0, 0))], ["--div", "1"])
    expect(figure(out, "arcs"), (0, 1))


# -- 6. an LWPOLYLINE with extrusion (0,0,-1)

# N = (0,0,-1): Ax = Wy x N = (-1,0,0), Ay = N x Ax = (0,1,0), so OCS (x, y) is WCS
# (-x, y). compare.py puts a bulge's midpoint at the chord centre plus (b/2)(dy, -dx).
# OCS (0,0)->(-2,0) with bulge 1 has its midpoint at OCS (-1,1), which is WCS (1,1).
# WCS (0,0)->(2,0) reaches (1,1) with bulge -1: the mirror reverses the sense of travel.
# Reading the OCS numbers as WCS gives (0,0)->(-2,0) bulge 1, the mirror image.

@case("lwpolyline-minus-z-arc", 6,
      "LWPOLYLINE extrusion (0,0,-1), OCS (0,0)->(-2,0) bulge 1, against its WCS twin"
      " (0,0)->(2,0) bulge -1: arcs 1/1. Against its mirror (0,0)->(-2,0) bulge 1: 0/1.")
def _(run):
    ours = [lw([(0, 0), (-2, 0)], [1, 0], n=(0, 0, -1))]
    rc, out = run.pair(ours, [lw([(0, 0), (2, 0)], [-1, 0])], ["--div", "1"])
    expect(figure(out, "arcs"), (1, 1))
    rc, out = run.pair(ours, [lw([(0, 0), (-2, 0)], [1, 0])], ["--div", "1"])
    expect(figure(out, "arcs"), (0, 1))


@case("lwpolyline-minus-z-vertices", 6,
      "the same LWPOLYLINE against its WCS twin by vertex set: polylines 1/1, and no bulge"
      " difference. Against its mirror: 0/1.")
def _(run):
    ours = [lw([(0, 0), (-2, 0), (-2, 3)], [1, 0, 0], n=(0, 0, -1))]
    rc, out = run.pair(ours, [lw([(0, 0), (2, 0), (2, 3)], [-1, 0, 0])], ["--div", "1"])
    expect(figure(out, "polylines"), (1, 1))
    if "a bulge differs from every candidate: 0" not in out:
        raise AssertionError("bulge difference reported for the WCS twin")
    rc, out = run.pair(ours, [lw([(0, 0), (-2, 0), (-2, 3)], [1, 0, 0])], ["--div", "1"])
    expect(figure(out, "polylines"), (0, 1))


@case("lwpolyline-minus-z-dwg", 6,
      "the reference as dwgread JSON with extrusion [0,0,-1], ours in WCS: polylines 1/1 and"
      " arcs 1/1.")
def _(run):
    d = Doc()
    d.lw([(0, 0), (-2, 0), (-2, 3)], [1, 0, 0], n=(0, 0, -1))
    rc, out = run.pair([lw([(0, 0), (2, 0), (2, 3)], [-1, 0, 0])], d, ["--div", "1"],
                       ref_json=True)
    expect(figure(out, "polylines"), (1, 1))
    expect(figure(out, "arcs"), (1, 1))


# -- 7. open against closed

@case("polyline-open-vs-closed", 7,
      "an open square against the closed square on the same four vertices: the closing edge"
      " is missing from ours, so 0/1.")
def _(run):
    rc, out = run.pair([lw(SQ, closed=False)], [lw(SQ, closed=True)], ["--div", "1"])
    expect(figure(out, "polylines"), (0, 1))


@case("polyline-repeat-closes", 7,
      "an open polyline whose fifth vertex repeats the first against the closed square: the"
      " same four edges, 1/1, and counted on the repeated-vertex line.")
def _(run):
    rc, out = run.pair([lw(SQ + SQ[:1], closed=False)], [lw(SQ, closed=True)], ["--div", "1"])
    expect(figure(out, "polylines"), (1, 1))
    m = re.search(r"closed by a repeated vertex on one side only: (\d+)", out)
    expect(m and int(m.group(1)), 1)


@case("polyline-closed-rotated", 7,
      "a closed square started at its third vertex against the square started at its first:"
      " the same ring, 1/1.")
def _(run):
    rc, out = run.pair([lw(SQ[2:] + SQ[:2], closed=True)], [lw(SQ, closed=True)],
                       ["--div", "1"])
    expect(figure(out, "polylines"), (1, 1))


@case("polyline-heavy-flag-bits", 7,
      "a POLYLINE with group 70 = 128 (linetype generation, bit 1 clear) is open. Against an"
      " open LWPOLYLINE on the same vertices: 1/1. Against a closed one: 0/1.")
def _(run):
    rc, out = run.pair([heavy(SQ, 128)], [lw(SQ, closed=False)], ["--div", "1"])
    expect(figure(out, "polylines"), (1, 1))
    rc, out = run.pair([heavy(SQ, 128)], [lw(SQ, closed=True)], ["--div", "1"])
    expect(figure(out, "polylines"), (0, 1))


# -- 8. the arc tolerance cannot accept a mirror

@case("arc-tol-mirror", 8,
      "chord 0.001 with bulge 0.05 against bulge -0.05: the midpoints are 5e-5 apart. 0/1 at"
      " --arc-tol 1e-6, 1e-4 and 1e-2.")
def _(run):
    for tol in ("1e-6", "1e-4", "1e-2"):
        rc, out = run.pair([lw([(0, 0), (0.001, 0)], [0.05, 0])],
                           [lw([(0, 0), (0.001, 0)], [-0.05, 0])], ["--div", "1", "--arc-tol", tol])
        expect((tol, figure(out, "arcs")), (tol, (0, 1)))


@case("arc-tol-same", 8,
      "control: the same small arc on both sides, the reference end moved by 5e-7: 1/1 at"
      " --arc-tol 1e-6.")
def _(run):
    rc, out = run.pair([lw([(0, 0), (0.001, 0)], [0.05, 0])],
                       [lw([(0, 0), (0.0010005, 0)], [0.05, 0])], ["--div", "1", "--arc-tol", "1e-6"])
    expect(figure(out, "arcs"), (1, 1))


# -- 9. options anywhere on the command line

@case("argv-options-first", 9,
      "`--arc-tol 1e-3 --div 1 OURS REF` runs, exits 0 and reports the 1e-3 tolerance.")
def _(run):
    rc, out = run.pair([lw(SQ, closed=True)], [lw(SQ, closed=True)],
                       order=lambda o, r: ["--arc-tol", "1e-3", "--div", "1", o, r])
    expect(rc, 0)
    expect(figure(out, "polylines"), (1, 1))
    if "within 0.001" not in out and "tolerance 0.001" not in out:
        raise AssertionError("the tolerance given before the files was not applied")


@case("argv-unknown-option", 9, "an unknown option exits with status 2.")
def _(run):
    rc, out = run.pair([lw(SQ, closed=True)], [lw(SQ, closed=True)],
                       order=lambda o, r: ["--no-such-option", o, r])
    expect(rc, 2)


# -- 10. a CIRCLE takes part in the arc match

@case("circle-vs-two-arcs", 10,
      "CIRCLE c(0,0) r1 against ARCs 0..180 and 180..360: the circle counts as two half"
      " arcs, 2/2, paired CIRCLE->ARC.")
def _(run):
    rc, out = run.pair([circle((0, 0), 1)], [arc((0, 0), 1, 0, 180), arc((0, 0), 1, 180, 360)],
                       ["--div", "1"])
    expect(figure(out, "arcs"), (2, 2))
    if "'CIRCLE->ARC': 2" not in out:
        raise AssertionError("the pairing is not labelled CIRCLE->ARC")


@case("circle-vs-bulges", 10,
      "closed polyline (1,0),(-1,0) with bulges 1,1 against CIRCLE c(0,0) r1: 2/2,"
      " paired bulge->CIRCLE. Against dwgread JSON CIRCLE: the same.")
def _(run):
    ours = [lw([(1, 0), (-1, 0)], [1, 1], closed=True)]
    rc, out = run.pair(ours, [circle((0, 0), 1)], ["--div", "1"])
    expect(figure(out, "arcs"), (2, 2))
    if "'bulge->CIRCLE': 2" not in out:
        raise AssertionError("the pairing is not labelled bulge->CIRCLE")
    d = Doc()
    d.circle((0, 0), 1)
    rc, out = run.pair(ours, d, ["--div", "1"], ref_json=True)
    expect(figure(out, "arcs"), (2, 2))


@case("circle-radius-differs", 10, "CIRCLE r1 against CIRCLE r2 at the same centre: 0/2.")
def _(run):
    rc, out = run.pair([circle((0, 0), 1)], [circle((0, 0), 2)], ["--div", "1"])
    expect(figure(out, "arcs"), (0, 2))


# -- the real dwgread pair

@case("dwgread-probe", 0,
      "fixtures/dwgread-probe: the DXF entities against dwgread's reading of ODA's DWG of them."
      " Every entity is the same one: polylines 2/2, arcs 5/5 (tilted ARC, CIRCLE as two"
      " halves, one bulge on each LWPOLYLINE), dimensions 8/8.")
def _(run):
    rc, out = run.files(os.path.join(FIXTURES, "dwgread-probe.dxf"),
                        os.path.join(FIXTURES, "dwgread-probe.json"), ["--div", "1"])
    expect(rc, 0)
    expect(figure(out, "polylines"), (2, 2))
    expect(figure(out, "arcs"), (5, 5))
    expect(figure(out, "dimensions"), (8, 8))


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--compare", default=os.path.join(ROOT, "tools", "compare.py"))
    ap.add_argument("--only", nargs="*", default=None)
    ap.add_argument("-v", action="store_true", help="print the reason of each case")
    a = ap.parse_args()
    failed = 0
    with tempfile.TemporaryDirectory(prefix="vwx-compare-") as work:
        run = Run(a.compare, work)
        for name, fix, why, fn in CASES:
            if a.only and name not in a.only:
                continue
            try:
                fn(run)
                print(f"  ok    fix {fix:>2}  {name}")
            except Exception as e:  # noqa: BLE001 - a case's failure is its report
                failed += 1
                print(f"  FAIL  fix {fix:>2}  {name}: {type(e).__name__}: {e}")
            if a.v:
                print(f"                {why}")
    total = len(CASES) if not a.only else len(a.only)
    print(f"compare cases: {total - failed} ok, {failed} failed")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
