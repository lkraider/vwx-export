#!/usr/bin/env python3
"""Render the faces of the ACIS bodies in a DXF in one fixed axonometric view.

Usage:
  render.py OURS.dxf OUT_PREFIX [--ref REF.dxf] [--size N] [--tile N] [--census]
            [--rotate-ours DEG] [--tol MM] [--frames FRAMES.tsv] [--frame-tol MM]

Each 3DSOLID, BODY and REGION record is resolved to its ACDSDATA record by entity handle
(group 320 of the ACDSRECORD). The SAB stream is parsed record by record. Each face is read
from its loops, coedges, edges, vertices and curves, and its surface is checked:

  plane-surface     planar by definition
  spline-surface    planar when every control point lies on one plane, within TOL
  any other         unsupported

Edges are sampled from their curve. straight-curve gives its two end points. intcurve-curve
with an exact_int_cur B-spline (nubs or nurbs) is evaluated with de Boor's algorithm. Every
sampled edge has to start and end on its vertices within TOL. Every loop point has to lie
on the face plane within TOL. A face or curve that fails these checks is reported with the
entity handle and the record index, and the exit status is 1. A 3DSOLID with no ACDSRECORD is
reported the same way. Nothing is drawn from a bounding box.

The body transform record is applied as p' = (x*r0 + y*r1 + z*r2) * scale + t. The INSERT
chain of a block solid is applied after it. A block solid is named HANDLE@INSERT@INSERT..., with
the outermost INSERT first.

The view looks from (1, -1, 1) towards the origin. Faces are filled by scanline with a depth
buffer and shaded by |n . L|. Three PNGs are written per comparison:

  OUT_PREFIX-scene-ours.png, -scene-ref.png, -scene-diff.png
      every drawn solid at its world position, in the window of the reference solids
  OUT_PREFIX-solids-ours.png, -solids-ref.png, -solids-diff.png   (with --ref)
      one tile per reference solid. Ours and the reference are each moved so that the
      centre of their 3D box is the origin, and the tile window is the reference solid's
      projected box. Pairing is per layer, by the nearest axis extents.

Diff colours: red = ink only in ours, blue = ink only in the reference, orange = ink in
both at depths that differ by more than two pixels, grey = ink in both at the same depth.
Without --ref only OUT_PREFIX-scene-ours.png is written.

With --ref, each layer of ours is moved into the reference by a rigid frame before pairing.
The frame is fitted from solids whose vertex signatures match a reference solid. FRAMES.tsv
gives the expected frame per layer, one line `LAYER<tab>m=9 numbers<tab>t=3 numbers` with
q = M^T p + t. A layer that cannot be fitted gets its FRAMES.tsv frame, or the identity. A
fitted frame more than --frame-tol mm (default 0.001) from the expected frame at any matched
solid is reported as differing. --tol is the pairing tolerance on each box extent, in mm
(default 1).

--rotate-ours DEG rotates each of our solids about the vertical through its box centre
before drawing. It measures how the comparison responds to a known error on real bodies.

The face raster and the diff run in tools/lib/raster/raster.zig through ctypes when zig is on
PATH or in $ZIG and VWX_TMP_DEFAULT is set. They give the same pixels. SOLID_VISUAL_PYTHON=1
keeps them in Python.

Exit status: 0 when every body is drawn, 1 when a body is missing or unsupported, 2 for
a usage or read error.
"""
import bisect
import ctypes
import itertools
import math
import os
import random
import struct
import sys
import zlib
from array import array
from collections import Counter, OrderedDict

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "raster"))
import raster_build  # noqa: E402

TOL = 1e-6          # relative to max(1, |p|): the output quantum of the exporter in metres
ACIS_TYPES = {"3DSOLID", "BODY", "REGION"}


class Unsupported(Exception):
    """A record this file cannot turn into planar faces. args: (record index, text)."""


# ------------------------------------------------------------------------------------ DXF

def read_dxf(path, header=None):
    """Return (entities, blocks, layers, asm).

    entities: list of dicts with type, handle, layer, paper, and group values. Only INSERT and
              the ACIS types are kept.
    blocks:   name -> {"base": (x, y, z), "ents": [dict]}
    layers:   name -> (flags, colour)
    asm:      handle -> bytes of the ASM_Data stream
    header:   when a dict is given, $INSUNITS is stored in it as "INSUNITS".

    The file is read one group at a time. A value line may be empty, so lines are taken two at
    a time. A code line that is not an integer is skipped and the next line is read as a code.
    """
    section = None
    ents, blocks, layers, asm = [], OrderedDict(), {}, {}
    cur = None
    block = None
    table_rec = None
    rec = None
    var = None
    keep = ACIS_TYPES | {"INSERT"}

    def close():
        nonlocal cur
        if cur is None:
            return
        if section == "ENTITIES":
            ents.append(cur)
        elif section == "BLOCKS" and block is not None and cur["type"] != "BLOCK":
            block["ents"].append(cur)
        cur = None

    with open(path, "rb") as f:
        it = iter(f)
        for line in it:
            try:
                code = int(line)
            except ValueError:
                continue
            v = next(it, b"").strip()
            if code == 0:
                close()
                if table_rec is not None:
                    layers[table_rec.get(2, "")] = (int(table_rec.get(70, "0")), int(table_rec.get(62, "7")))
                    table_rec = None
                if rec is not None:
                    if rec["name"] == "ASM_Data" and rec["handle"]:
                        asm[rec["handle"]] = bytes.fromhex(b"".join(rec["data"]).decode("latin-1"))
                    rec = None
                if v == b"SECTION":
                    next(it, b"")
                    section = next(it, b"").strip().decode("latin-1")
                elif v == b"ENDSEC":
                    section = None
                elif section == "TABLES" and v == b"LAYER":
                    table_rec = {}
                elif section == "ACDSDATA" and v == b"ACDSRECORD":
                    rec = {"name": None, "handle": None, "data": []}
                elif section in ("ENTITIES", "BLOCKS"):
                    t = v.decode("latin-1")
                    if t == "BLOCK":
                        block = {"base": (0.0, 0.0, 0.0), "ents": [], "name": None}
                        cur = {"type": t, "g": {}}
                    elif t == "ENDBLK":
                        block = None
                    elif t in keep:
                        cur = {"type": t, "g": {}}
                continue
            if rec is not None:
                if code == 310:
                    rec["data"].append(v)
                elif code == 2:
                    rec["name"] = v.decode("latin-1")
                elif code == 320:
                    rec["handle"] = v.decode("latin-1").upper()
            elif cur is not None:
                if code not in cur["g"]:
                    cur["g"][code] = v.decode("latin-1")
                if cur["type"] == "BLOCK" and block is not None:
                    if code == 2:
                        block["name"] = cur["g"][2]
                        blocks[block["name"]] = block
                    elif code in (10, 20, 30):
                        b = list(block["base"])
                        b[(code // 10) - 1] = float(v)
                        block["base"] = tuple(b)
            elif table_rec is not None:
                if code not in table_rec:
                    table_rec[code] = v.decode("latin-1")
            elif section == "HEADER" and header is not None:
                if code == 9:
                    var = v
                elif var == b"$INSUNITS" and code == 70:
                    header["INSUNITS"] = int(v)
    close()
    for e in ents + [x for b in blocks.values() for x in b["ents"]]:
        g = e["g"]
        e["handle"] = g.get(5, "").upper()
        e["layer"] = g.get(8, "0")
        e["paper"] = g.get(67, "0") == "1"
    return ents, blocks, layers, asm


# ------------------------------------------------------------------------------------ SAB

def sab_tokens(b):
    """Return the token list of a SAB stream, from the first tagged token after the header.

    The header is the 15-byte magic ("ACIS BinaryFile" or "ASM BinaryFile4") and four raw
    int32: version, record count, body count, flags. Tags are those of ACIS binary files.
    """
    if not (b.startswith(b"ACIS BinaryFile") or b.startswith(b"ASM BinaryFile")):
        raise Unsupported(-1, "not a SAB stream: %r" % b[:16])
    pos = 15 + 16
    out = []
    n = len(b)
    while pos < n:
        t = b[pos]
        pos += 1
        if t == 0x02:
            v = b[pos]; pos += 1
        elif t == 0x03:
            v = struct.unpack_from("<h", b, pos)[0]; pos += 2
        elif t in (0x04, 0x0C, 0x15):
            v = struct.unpack_from("<i", b, pos)[0]; pos += 4
        elif t == 0x05:
            v = struct.unpack_from("<f", b, pos)[0]; pos += 4
        elif t == 0x06:
            v = struct.unpack_from("<d", b, pos)[0]; pos += 8
        elif t in (0x07, 0x0D, 0x0E):
            k = b[pos]; v = b[pos + 1:pos + 1 + k].decode("latin-1"); pos += 1 + k
        elif t == 0x08:
            k = struct.unpack_from("<H", b, pos)[0]; v = b[pos + 2:pos + 2 + k].decode("latin-1"); pos += 2 + k
        elif t in (0x09, 0x12):
            k = struct.unpack_from("<I", b, pos)[0]; v = b[pos + 4:pos + 4 + k].decode("latin-1"); pos += 4 + k
        elif t in (0x0A, 0x0B, 0x0F, 0x10, 0x11):
            v = None
        elif t in (0x13, 0x14, 0x16):
            v = struct.unpack_from("<3d", b, pos); pos += 24
        else:
            raise Unsupported(-1, "SAB tag 0x%02x at byte %d" % (t, pos - 1))
        out.append((t, v))
    return out


class Rec:
    """One SAB record: its type name and the fields after the three-token entity header."""
    __slots__ = ("idx", "name", "f")

    def __init__(self, idx, name, f):
        self.idx, self.name, self.f = idx, name, f


def sab_records(b):
    """Split a SAB stream into records, and number the subtype objects for `{ ref N }`.

    Record 0 is the asmheader. A record is its type name tokens (0x0E sub-identifiers, then
    one 0x0D identifier), then the fields, then 0x11. Records after the header open with an
    attribute pointer and an integer id. Every record except transform then has one more
    pointer. These header fields are dropped.
    Subtype objects are numbered in the order their `{ name` opens, over the whole stream.
    Records named "End-of-ACIS-data" or "End-of-ASM-data" end the stream.
    """
    toks = sab_tokens(b)
    recs = []
    subtypes = []
    cur = []
    for t, v in toks:
        if t == 0x11:
            recs.append(cur)
            cur = []
        else:
            cur.append((t, v))
    out = []
    for idx, r in enumerate(recs):
        j = 0
        if idx == 0:
            while j < len(r) and r[j][0] != 0x0D:
                j += 1
        parts = []
        while j < len(r) and r[j][0] in (0x0D, 0x0E):
            parts.append(r[j][1])
            j += 1
            if r[j - 1][0] == 0x0D:
                break
        name = "-".join(parts)
        if name.startswith("End-of"):
            break
        skip = 0 if idx == 0 else 2 if name == "transform" else 3
        fields = r[j + skip:]
        for k, (t, v) in enumerate(fields):
            if t == 0x0F and k + 1 < len(fields) and fields[k + 1][1] != "ref":
                subtypes.append((idx, fields, k))
        out.append(Rec(idx, name, fields))
    return out, subtypes


def subtype_body(fields, k):
    """Return the tokens of the subtype that opens at fields[k], braces excluded."""
    depth = 0
    for e in range(k, len(fields)):
        if fields[e][0] == 0x0F:
            depth += 1
        elif fields[e][0] == 0x10:
            depth -= 1
            if depth == 0:
                return fields[k + 1:e]
    raise Unsupported(-1, "subtype opened and not closed")


def ptrs(rec):
    return [v for t, v in rec.f if t == 0x0C]


def nums(rec):
    return [v for t, v in rec.f if t in (0x04, 0x06, 0x15, 0x03, 0x02)]


def vecs(rec):
    return [v for t, v in rec.f if t in (0x13, 0x14, 0x16)]


def logicals(rec):
    return [t == 0x0A for t, v in rec.f if t in (0x0A, 0x0B)]


# ------------------------------------------------------------------------------------ geometry

def sub(a, b): return (a[0] - b[0], a[1] - b[1], a[2] - b[2])
def add(a, b): return (a[0] + b[0], a[1] + b[1], a[2] + b[2])
def mul(a, s): return (a[0] * s, a[1] * s, a[2] * s)
def dot(a, b): return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
def cross(a, b): return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])
def norm(a): return math.sqrt(dot(a, a))
def dist(a, b): return norm(sub(a, b))


def unit(a):
    n = norm(a)
    return (a[0] / n, a[1] / n, a[2] / n) if n > 0 else (0.0, 0.0, 0.0)


def newell(rings):
    n = (0.0, 0.0, 0.0)
    for ring in rings:
        for i, p in enumerate(ring):
            q = ring[(i + 1) % len(ring)]
            n = add(n, ((p[1] - q[1]) * (p[2] + q[2]), (p[2] - q[2]) * (p[0] + q[0]),
                        (p[0] - q[0]) * (p[1] + q[1])))
    return n


def plane_of(points):
    """Return (point, unit normal) of the best plane through points, by Newell over the
    polygon and, when the points are not a polygon (a control net), by the widest triangle."""
    c = mul(sum_pts(points), 1.0 / len(points))
    best = (0.0, None)
    far = max(points, key=lambda p: dist(p, c))
    for p in points:
        nrm = cross(sub(far, c), sub(p, c))
        if norm(nrm) > best[0]:
            best = (norm(nrm), nrm)
    if best[1] is None:
        return c, None
    return c, unit(best[1])


def sum_pts(points):
    s = (0.0, 0.0, 0.0)
    for p in points:
        s = add(s, p)
    return s


# --- B-splines

def expand_knots(kn, nk):
    """(value, multiplicity) pairs to a knot vector. The end multiplicity is the degree, so one
    more knot is added at each end."""
    knots = []
    for k in range(nk):
        knots += [float(kn[2 * k])] * int(kn[2 * k + 1])
    return [knots[0]] + knots + [knots[-1]]


def parse_bs(toks, surface, closed_ok=False, space=3):
    """Read a nubs or nurbs block: degree(s), closure, knots with multiplicities, control
    points. toks starts at the "nubs"/"nurbs" token. space is 3 for a curve or surface in
    model space and 2 for a pcurve in the uv space of its surface.

    A curve gives deg, knots, cps (as stored) and h (homogeneous points). A surface gives du,
    dv, U, V, nu, nv (control point counts), cps (Cartesian) and h, with u varying fastest:
    point (i, j) is h[j * nu + i]. A closed or periodic direction is evaluated on its clamped
    knots. It raises Unsupported unless closed_ok."""
    kind = toks[0][1]
    if kind not in ("nubs", "nurbs"):
        raise Unsupported(-1, "spline kind %r" % kind)
    vals = [v for t, v in toks[1:] if t in (0x02, 0x03, 0x04, 0x06, 0x15)]
    rational = kind == "nurbs"
    dim = space + 1 if rational else space
    i = 0
    if surface:
        du, dv, cu, cv, su, sv, nu, nv = vals[0:8]
        i = 8
        if (cu or cv) and not closed_ok:
            raise Unsupported(-1, "closed or periodic spline surface")
        U = expand_knots(vals[i:i + 2 * nu], nu); i += 2 * nu
        V = expand_knots(vals[i:i + 2 * nv], nv); i += 2 * nv
        ncu, ncv = len(U) - du - 1, len(V) - dv - 1
        raw = [tuple(vals[i + dim * k:i + dim * k + dim]) for k in range(ncu * ncv)]
        if len(raw[-1]) != dim:
            raise Unsupported(-1, "spline surface net is short")
        cps = [p[:3] for p in raw]
        h = [(p[0] * p[3], p[1] * p[3], p[2] * p[3], p[3]) if rational else (p[0], p[1], p[2], 1.0)
             for p in raw]
        return {"du": du, "dv": dv, "U": U, "V": V, "nu": ncu, "nv": ncv, "cps": cps, "h": h,
                "closed": (cu, cv)}
    d, c, nk = vals[0:3]
    i = 3
    if c and not closed_ok:
        raise Unsupported(-1, "closed or periodic spline curve")
    knots = expand_knots(vals[i:i + 2 * nk], nk); i += 2 * nk
    ncp = len(knots) - d - 1
    cps = [tuple(vals[i + dim * k:i + dim * k + dim]) for k in range(ncp)]
    if len(cps[-1]) != dim:
        raise Unsupported(-1, "spline curve has too few control points")
    w = (lambda p: p[space]) if rational else (lambda p: 1.0)
    h = [tuple(p[m] * w(p) for m in range(space)) + (w(p),) for p in cps]
    return {"deg": d, "knots": knots, "cps": cps, "h": h, "rational": rational, "space": space}


def span(U, d, n, t):
    """Index k with U[k] <= t < U[k + 1], clamped to the d..n-1 spans of n control points."""
    if t <= U[d]:
        return d
    if t >= U[n]:
        return n - 1
    return bisect.bisect_right(U, t, d, n) - 1


def deboor(d, U, k, pts, t):
    """de Boor on the d + 1 homogeneous points of span k."""
    pts = list(pts)
    for r in range(1, d + 1):
        for j in range(d, r - 1, -1):
            i = k - d + j
            den = U[i + d - r + 1] - U[i]
            a = 0.0 if den == 0 else (t - U[i]) / den
            p, q = pts[j - 1], pts[j]
            pts[j] = tuple((1 - a) * x + a * y for x, y in zip(p, q))
    return pts[d]


def bs_eval(bs, t):
    d, U, H = bs["deg"], bs["knots"], bs["h"]
    k = span(U, d, len(H), t)
    p = deboor(d, U, k, H[k - d:k + 1], t)
    w = p[-1]
    return tuple(x / w for x in p[:-1])


def bs_params(bs, lo, hi):
    """Sample parameters in [lo, hi]: the knots for degree 1 or collinear control points, else
    16 steps per knot span."""
    spans = sorted(set([lo, hi] + [k for k in bs["knots"] if lo < k < hi]))
    if bs["deg"] == 1 or (bs["space"] == 3 and collinear(bs["cps"])):
        return spans
    ts = []
    for s0, s1 in zip(spans, spans[1:]):
        ts += [s0 + (s1 - s0) * j / 16.0 for j in range(16)]
    ts.append(spans[-1])
    return ts


def surf_domain(s):
    return s["U"][s["du"]], s["U"][s["nu"]], s["V"][s["dv"]], s["V"][s["nv"]]


def surf_eval(s, u, v):
    du, dv, U, V, nu, nv, H = s["du"], s["dv"], s["U"], s["V"], s["nu"], s["nv"], s["h"]
    if s["closed"][0]:
        u0, u1 = U[du], U[nu]
        if u < u0 or u > u1:
            u = u0 + (u - u0) % (u1 - u0)
    if s["closed"][1]:
        v0, v1 = V[dv], V[nv]
        if v < v0 or v > v1:
            v = v0 + (v - v0) % (v1 - v0)
    ku = span(U, du, nu, u)
    kv = span(V, dv, nv, v)
    rows = [deboor(du, U, ku, H[j * nu + ku - du:j * nu + ku + 1], u) for j in range(kv - dv, kv + 1)]
    x, y, z, w = deboor(dv, V, kv, rows, v)
    return (x / w, y / w, z / w)


def breaks(U, d, n):
    """Starting grid lines in one direction: each knot span cut into 4 for degree 2 and up,
    into 2 for degree 1, with at most 24 cells. More than 24 spans give 24 equal cells.
    refine then halves the bent cells."""
    ks = sorted(set(U[d:n + 1]))
    spans = len(ks) - 1
    if spans > 24:
        lo, hi = ks[0], ks[-1]
        return [lo + (hi - lo) * m / 24.0 for m in range(24)] + [hi]
    sub_ = max(1, min(4 if d > 1 else 2, 24 // spans))
    out = []
    for a, b in zip(ks, ks[1:]):
        out += [a + (b - a) * m / sub_ for m in range(sub_)]
    out.append(ks[-1])
    return out


def refine(s, lines, other, sag, axis):
    """Halve each interval of lines while the surface at its middle lies more than sag from
    the chord, measured along 5 lines of the other direction. At most 64 intervals."""
    across = [other[round(k * (len(other) - 1) / 4)] for k in range(5)]

    def at(t, w):
        return surf_eval(s, t, w) if axis == 0 else surf_eval(s, w, t)

    def bent(a, b):
        m = 0.5 * (a + b)
        return any(dist(at(m, w), mul(add(at(a, w), at(b, w)), 0.5)) > sag for w in across)
    out = list(lines)
    while len(out) - 1 < 64:
        nxt = [out[0]]
        for a, b in zip(out, out[1:]):
            if bent(a, b):
                nxt.append(0.5 * (a + b))
            nxt.append(b)
        if len(nxt) == len(out):
            break
        out = nxt
    return out


def clip_rect(ring, u0, v0, u1, v1):
    """Sutherland-Hodgman: the part of a uv polygon inside the rectangle."""
    def cut(pts, inside, at):
        out = []
        for k, p in enumerate(pts):
            q = pts[k - 1]
            if inside(p):
                if not inside(q):
                    out.append(at(q, p))
                out.append(p)
            elif inside(q):
                out.append(at(q, p))
        return out

    def at_u(c):
        return lambda q, p: (c, q[1] + (p[1] - q[1]) * (c - q[0]) / (p[0] - q[0]))

    def at_v(c):
        return lambda q, p: (q[0] + (p[0] - q[0]) * (c - q[1]) / (p[1] - q[1]), c)
    pts = ring
    for inside, at in ((lambda p: p[0] >= u0, at_u(u0)), (lambda p: p[0] <= u1, at_u(u1)),
                       (lambda p: p[1] >= v0, at_v(v0)), (lambda p: p[1] <= v1, at_v(v1))):
        pts = cut(pts, inside, at)
        if not pts:
            break
    return pts


def collinear(points):
    if len(points) < 3:
        return True
    a, b = points[0], points[-1]
    ab = sub(b, a)
    L = norm(ab)
    if L == 0:
        return all(dist(p, a) <= TOL for p in points)
    return all(norm(cross(sub(p, a), ab)) / L <= TOL for p in points)


# ------------------------------------------------------------------------------------ body

class Body:
    """Faces of one SAB stream, in body coordinates after the body transform.

    faces: list of (rings, record index). A curved face gives one entry per grid cell.
    methods: faces counted by how they were drawn.
      planar        plane-surface, or a spline surface whose control net lies on one plane
      uv-pcurve     a curved spline face trimmed by the uv loop of its pcurves
      uv-projected  the same, with loop points projected onto the surface (no usable pcurve)
      uv-open       a uv loop does not close, so the whole surface is drawn
      edge-loop     the loop could not be put in uv, so triangles fan from the 3D loop centroid
    warnings: (record index, text) for faces drawn with a defect.

    With curved=False every face has to be planar. Any other face raises Unsupported, as do
    closed or periodic splines and a loop point off its plane.
    """

    def __init__(self, blob, curved=False):
        self.curved = curved
        self.recs, self.subtypes = sab_records(blob)
        self.faces = []
        self.methods = Counter()
        self.warnings = []
        self.walk()
        self.points = [self.apply(self.point_of(r.idx)) for r in self.recs if r.name == "vertex"]
        self.recs = self.subtypes = None

    def rec(self, i, *names):
        if i < 0 or i >= len(self.recs):
            raise Unsupported(i, "pointer $%d outside the stream" % i)
        r = self.recs[i]
        if names and r.name not in names:
            raise Unsupported(i, "record %s where %s was expected" % (r.name, "/".join(names)))
        return r

    def walk(self):
        body = next((r for r in self.recs if r.name == "body"), None)
        if body is None:
            raise Unsupported(-1, "no body record")
        lump, wire, xform = ptrs(body)[0:3]
        if wire >= 0:
            raise Unsupported(body.idx, "body holds a wire")
        self.xform = self.read_transform(xform) if xform >= 0 else None
        while lump >= 0:
            lr = self.rec(lump, "lump")
            nxt, shell = ptrs(lr)[0:2]
            while shell >= 0:
                sr = self.rec(shell, "shell")
                s_next, subshell, face, swire = ptrs(sr)[0:4]
                if subshell >= 0 or swire >= 0:
                    raise Unsupported(shell, "shell holds a subshell or a wire")
                while face >= 0:
                    face = self.read_face(face)
                shell = s_next
            lump = nxt

    def read_transform(self, i):
        r = self.rec(i, "transform")
        s = [v for t, v in r.f if t in (0x09, 0x12, 0x08, 0x07)]
        if s:
            v = s[0].split()
            m = [float(x) for x in v[:13]]
            rows = (m[0:3], m[3:6], m[6:9])
            t, scale = tuple(m[9:12]), m[12]
        else:
            vs = vecs(r)
            d = [v for tt, v in r.f if tt == 0x06]
            if len(vs) < 4 or not d:
                raise Unsupported(i, "transform layout")
            rows, t, scale = vs[0:3], vs[3], d[0]
        return (tuple(tuple(x) for x in rows), tuple(t), scale)

    def apply(self, p):
        if self.xform is None:
            return p
        (r0, r1, r2), t, s = self.xform
        q = add(add(mul(r0, p[0]), mul(r1, p[1])), mul(r2, p[2]))
        return add(mul(q, s), t)

    def read_face(self, i):
        fr = self.rec(i, "face")
        nxt, loop, _shell, subshell, surf = ptrs(fr)[0:5]
        if subshell >= 0:
            raise Unsupported(i, "face in a subshell")
        loops = []
        while loop >= 0:
            lr = self.rec(loop, "loop")
            l_next, coedge = ptrs(lr)[0:2]
            loops.append(self.read_loop(coedge))
            loop = l_next
        rings = [ring for ring, _ in loops]
        sr = self.rec(surf)
        spline = None
        if sr.name == "spline-surface":
            spline = self.spline_of(sr, "exact_spl_sur")
        plane = self.surface_plane(surf, spline)
        if plane is not None:
            origin, normal = plane
            worst = 0.0
            for ring in rings:
                for p in ring:
                    off = abs(dot(sub(p, origin), normal))
                    if off > TOL * max(1.0, norm(p)):
                        if not self.curved:
                            raise Unsupported(i, "loop point %s is %.3g off its %s plane" % (
                                fmt(p), off, sr.name))
                        worst = max(worst, off)
            if worst:
                self.warnings.append((i, "drawn with a loop point %.3g off its %s plane" % (worst, sr.name)))
            self.methods["planar"] += 1
            self.faces.append(([[self.apply(p) for p in ring] for ring in rings], i))
            return nxt
        method, cells = self.curved_face(spline, loops)
        self.methods[method] += 1
        for rings3 in cells:
            self.faces.append(([[self.apply(p) for p in ring] for ring in rings3], i))
        return nxt

    def read_loop(self, first):
        """Return (ring, segments). ring is the 3D polygon of the loop. segments holds one
        (points, pcurve record index or -1) per coedge, in loop order and coedge sense."""
        ring = []
        segs = []
        c = first
        seen = set()
        while True:
            if c in seen:
                raise Unsupported(c, "coedge ring revisits a coedge before it closes")
            seen.add(c)
            cr = self.rec(c, "coedge")
            p = ptrs(cr)
            nxt, edge = p[0], p[3]
            reversed_ = logicals(cr)[0]
            pts = self.read_edge(edge)
            if reversed_:
                pts = pts[::-1]
            segs.append((pts, p[5] if len(p) > 5 else -1))
            if ring and dist(ring[-1], pts[0]) <= TOL * max(1.0, norm(pts[0])):
                ring.extend(pts[1:])
            else:
                ring.extend(pts)
            c = nxt
            if c == first:
                break
        if len(ring) > 1 and dist(ring[0], ring[-1]) <= TOL * max(1.0, norm(ring[0])):
            ring.pop()
        return ring, segs

    def point_of(self, vtx):
        vr = self.rec(vtx, "vertex")
        pr = self.rec(ptrs(vr)[-1], "point")
        return vecs(pr)[0]

    def read_edge(self, i):
        er = self.rec(i, "edge")
        p = ptrs(er)
        v0, v1, curve = p[0], p[1], p[3]
        d = [v for t, v in er.f if t == 0x06]
        t0, t1 = d[0], d[1]
        rev = logicals(er)[0]
        a, b = self.point_of(v0), self.point_of(v1)
        cr = self.rec(curve)
        if cr.name == "straight-curve":
            pts = [a, b]
        elif cr.name == "intcurve-curve":
            bs = self.spline_of(cr, "exact_int_cur")
            lo, hi = (-t1, -t0) if rev else (t0, t1)
            pts = [bs_eval(bs, t) for t in bs_params(bs, lo, hi)]
            if rev:
                pts = pts[::-1]
        else:
            raise Unsupported(curve, "curve %s" % cr.name)
        tol = TOL * max(1.0, norm(a), norm(b))
        if dist(pts[0], a) > tol or dist(pts[-1], b) > tol:
            raise Unsupported(i, "edge curve ends %s..%s do not meet vertices %s..%s" % (
                fmt(pts[0]), fmt(pts[-1]), fmt(a), fmt(b)))
        pts[0], pts[-1] = a, b
        return pts

    def spline_of(self, r, want):
        """Resolve the subtype of an intcurve, spline or pcurve record to its B-spline data."""
        k = next(k for k, (t, v) in enumerate(r.f) if t == 0x0F)
        toks = subtype_body(r.f, k)
        if toks[0][1] == "ref":
            n = toks[1][1]
            if n >= len(self.subtypes):
                raise Unsupported(r.idx, "subtype ref %d of %d" % (n, len(self.subtypes)))
            idx, fields, kk = self.subtypes[n]
            toks = subtype_body(fields, kk)
        if toks[0][1] != want:
            raise Unsupported(r.idx, "subtype %s" % toks[0][1])
        j = next((j for j, (t, v) in enumerate(toks) if v in ("nubs", "nurbs")), None)
        if j is None:
            raise Unsupported(r.idx, "%s with no nubs or nurbs data" % want)
        try:
            return parse_bs(toks[j:], want == "exact_spl_sur", self.curved,
                            2 if want == "exp_par_cur" else 3)
        except Unsupported as e:
            raise Unsupported(r.idx, e.args[1])

    def surface_plane(self, i, spline):
        """(point, unit normal) of a planar surface. None for a curved spline surface when
        curved is set."""
        sr = self.rec(i)
        if sr.name == "plane-surface":
            root, normal = vecs(sr)[0:2]
            return root, unit(normal)
        if sr.name == "spline-surface":
            cps = spline["cps"]
            o, n = plane_of(cps)
            if n is None:
                if self.curved:
                    return None
                raise Unsupported(i, "spline surface with a degenerate control net")
            off = max(abs(dot(sub(p, o), n)) for p in cps)
            if off > TOL * max(1.0, max(norm(p) for p in cps)):
                if self.curved:
                    return None
                raise Unsupported(i, "spline surface is not planar: a control point is %.3g "
                                  "off the plane" % off)
            return o, n
        raise Unsupported(i, "surface %s" % sr.name)

    # --- curved faces

    def curved_face(self, s, loops):
        """Return (method, cells). Each cell is a list of 3D rings in body coordinates, before
        the body transform."""
        pts = [p for ring, _ in loops for p in ring]
        lo = [min(p[k] for p in pts) for k in range(3)]
        hi = [max(p[k] for p in pts) for k in range(3)]
        tol = max(TOL * max(1.0, norm(lo), norm(hi)), 1e-4 * dist(lo, hi))
        u0, u1, v0, v1 = surf_domain(s)
        us, vs = breaks(s["U"], s["du"], s["nu"]), breaks(s["V"], s["dv"], s["nv"])
        sag = 1e-3 * dist(lo, hi)
        us, vs = refine(s, us, vs, sag, 0), refine(s, vs, us, sag, 1)
        grid = [[surf_eval(s, u, v) for u in us] for v in vs]
        method = "uv-pcurve"
        uvrings = []
        for ring, segs in loops:
            uvsegs = []
            for spts, pc in segs:
                uv = self.pcurve_uv(s, spts, pc, tol) if pc >= 0 else None
                if uv is None:
                    method = "uv-projected"
                    uv = [self.invert(s, p, us, vs, grid, tol) for p in spts]
                    if any(q is None for q in uv):
                        return "edge-loop", self.fan(loops)
                    uv = (uv, False)
                uvsegs.append(uv)
            uvrings.append(self.chain(uvsegs, (u1 - u0, v1 - v0), s, tol))
        if any(r is None for r in uvrings):
            nU, nV = len(us) - 1, len(vs) - 1
            return "uv-open", [[[grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]]]
                               for j in range(nV) for i in range(nU)]
        return method, self.trim(s, us, vs, grid, uvrings)

    def pcurve_uv(self, s, spts, pc, tol):
        """uv points of a pcurve over its own domain, as (points, ambiguous). They run in the
        coedge's direction, which is found from the 3D end points. ambiguous is set when both
        ends map to one point, as on a closed edge. None when the ends do not meet the edge."""
        bs = self.spline_of(self.rec(pc, "pcurve"), "exp_par_cur")
        K = bs["knots"]
        uv = [bs_eval(bs, t) for t in bs_params(bs, K[bs["deg"]], K[len(bs["h"])])]
        a, b = surf_eval(s, *uv[0]), surf_eval(s, *uv[-1])
        fwd = dist(a, spts[0]) + dist(b, spts[-1])
        rev = dist(a, spts[-1]) + dist(b, spts[0])
        if min(fwd, rev) > 2 * tol:
            return None
        if rev < fwd:
            uv.reverse()
        return uv, dist(spts[0], spts[-1]) <= tol

    def invert(self, s, p, us, vs, grid, tol):
        """The uv point of the surface nearest p: the nearest grid point, then Gauss-Newton.
        None when it ends farther than tol from p."""
        best = None
        for j, row in enumerate(grid):
            for i, q in enumerate(row):
                d = dist(p, q)
                if best is None or d < best[0]:
                    best = (d, us[i], vs[j])
        _, u, v = best
        u0, u1, v0, v1 = surf_domain(s)
        hu, hv = 1e-7 * (u1 - u0), 1e-7 * (v1 - v0)
        for _ in range(20):
            S = surf_eval(s, u, v)
            r = sub(p, S)
            if norm(r) <= tol * 1e-3:
                break
            uh = u + hu if u + hu <= u1 else u - hu
            vh = v + hv if v + hv <= v1 else v - hv
            Su = mul(sub(surf_eval(s, uh, v), S), 1.0 / (uh - u))
            Sv = mul(sub(surf_eval(s, u, vh), S), 1.0 / (vh - v))
            a, b, c = dot(Su, Su), dot(Su, Sv), dot(Sv, Sv)
            det = a * c - b * b
            if det == 0:
                break
            gu, gv = dot(Su, r), dot(Sv, r)
            u = min(u1, max(u0, u + (c * gu - b * gv) / det))
            v = min(v1, max(v0, v + (a * gv - b * gu) / det))
        return (u, v) if dist(p, surf_eval(s, u, v)) <= tol else None

    def chain(self, uvsegs, size, s=None, tol=0.0):
        """Join the uv segments of one loop into a ring. A segment whose ends map to one 3D point
        is turned to continue from the segment before it. On a closed or singular surface,
        projected segments unwrap across the seam, consecutive segments shift by a period when
        they cross a seam, and two seam ends at a pole join along the pole boundary. None when
        the ring does not close."""
        su, sv = (size[0] or 1.0), (size[1] or 1.0)
        u0, u1, v0, v1 = surf_domain(s) if s is not None else (0.0, su, 0.0, sv)
        pu = su if s is not None and s["closed"][0] else None
        pv = sv if s is not None and s["closed"][1] else None
        poles = ((False, False), (False, False))
        if s is not None:
            p_u0, p_u1 = surf_eval(s, u0, v0), surf_eval(s, u1, v0)
            p_v0, p_v1 = surf_eval(s, u0, v0), surf_eval(s, u0, v1)
            poles = (
                (all(dist(p_u0, surf_eval(s, u0, v0 + sv * k / 8)) <= tol for k in range(1, 9)),
                 all(dist(p_u1, surf_eval(s, u1, v0 + sv * k / 8)) <= tol for k in range(1, 9))),
                (all(dist(p_v0, surf_eval(s, u0 + su * k / 8, v0)) <= tol for k in range(1, 9)),
                 all(dist(p_v1, surf_eval(s, u0 + su * k / 8, v1)) <= tol for k in range(1, 9))),
            )

        def gap(a, b):
            return max(abs(a[0] - b[0]) / su, abs(a[1] - b[1]) / sv)

        def unwrap(seg):
            if len(seg) < 3 or (not pu and not pv):
                return seg
            out = [seg[0]]
            for u, v in seg[1:]:
                prev = out[-1]
                if pu:
                    while u - prev[0] > 0.5 * pu:
                        u -= pu
                    while prev[0] - u > 0.5 * pu:
                        u += pu
                if pv:
                    while v - prev[1] > 0.5 * pv:
                        v -= pv
                    while prev[1] - v > 0.5 * pv:
                        v += pv
                out.append((u, v))
            return out

        def shift_to(seg, target):
            du = round((target[0] - seg[0][0]) / pu) * pu if pu else 0.0
            dv = round((target[1] - seg[0][1]) / pv) * pv if pv else 0.0
            return [(p[0] + du, p[1] + dv) for p in seg] if (du or dv) else seg

        def pole_join(a, b):
            return (
                (poles[0][0] and abs(a[0] - u0) / su <= 1e-3 and abs(b[0] - u0) / su <= 1e-3) or
                (poles[0][1] and abs(a[0] - u1) / su <= 1e-3 and abs(b[0] - u1) / su <= 1e-3) or
                (poles[1][0] and abs(a[1] - v0) / sv <= 1e-3 and abs(b[1] - v0) / sv <= 1e-3) or
                (poles[1][1] and abs(a[1] - v1) / sv <= 1e-3 and abs(b[1] - v1) / sv <= 1e-3)
            )

        def conn(a, b):
            if gap(a, b) <= 1e-3 or pole_join(a, b):
                return gap(a, b)
            du = abs((a[0] - b[0]) - (round((a[0] - b[0]) / pu) * pu if pu else 0.0)) / su
            dv = abs((a[1] - b[1]) - (round((a[1] - b[1]) / pv) * pv if pv else 0.0)) / sv
            return 1.0 + max(du, dv)

        ring = []
        for k, (seg, ambiguous) in enumerate(uvsegs):
            seg = unwrap(seg)
            if ambiguous and len(uvsegs) > 1:
                if ring:
                    if conn(seg[-1], ring[-1]) < conn(seg[0], ring[-1]):
                        seg = seg[::-1]
                else:
                    nxt = unwrap(uvsegs[1][0])
                    if min(conn(seg[0], e) for e in (nxt[0], nxt[-1])) < min(conn(seg[-1], e) for e in (nxt[0], nxt[-1])):
                        seg = seg[::-1]
            if ring:
                if gap(ring[-1], seg[0]) <= 1e-3:
                    ring.extend(seg[1:])
                elif pole_join(ring[-1], seg[0]):
                    ring.extend(seg)
                else:
                    shifted = shift_to(seg, ring[-1])
                    if gap(ring[-1], shifted[0]) <= 1e-3:
                        ring.extend(shifted[1:])
                    elif pole_join(ring[-1], shifted[0]):
                        ring.extend(shifted)
                    else:
                        return None
            else:
                ring.extend(seg)
        if len(ring) > 1 and gap(ring[0], ring[-1]) <= 1e-3:
            ring.pop()
        elif len(ring) > 1 and pole_join(ring[-1], ring[0]):
            pass
        elif len(uvsegs) > 1 or len(ring) > 1:
            return None
        return ring

    def trim(self, s, us, vs, grid, uvrings):
        """Cells of the uv grid inside the loops, by the even-odd rule. A cell no loop edge
        touches is inside when the row crossings left of its centre are odd, and is drawn as
        the quad of its grid points. A cell a loop edge touches is drawn as each loop clipped
        to the cell, mapped to 3D. A loop that extends past a periodic boundary is tested at
        each period shift that overlaps the domain."""
        u0, u1, v0, v1 = surf_domain(s)
        su, sv = (u1 - u0 or 1.0), (v1 - v0 or 1.0)
        pu = su if s["closed"][0] else None
        pv = sv if s["closed"][1] else None
        shifted = []
        for r in uvrings:
            bx = (min(p[0] for p in r), min(p[1] for p in r), max(p[0] for p in r), max(p[1] for p in r))
            wrap_u = pu is not None and (bx[0] < u0 - 1e-6 * su or bx[2] > u1 + 1e-6 * su)
            wrap_v = pv is not None and (bx[1] < v0 - 1e-6 * sv or bx[3] > v1 + 1e-6 * sv)
            ku0 = math.floor((u0 - bx[2]) / pu) if wrap_u else 0
            ku1 = math.ceil((u1 - bx[0]) / pu) if wrap_u else 0
            kv0 = math.floor((v0 - bx[3]) / pv) if wrap_v else 0
            kv1 = math.ceil((v1 - bx[1]) / pv) if wrap_v else 0
            for ku in range(ku0, ku1 + 1):
                for kv in range(kv0, kv1 + 1):
                    du, dv = (ku * pu if pu else 0.0), (kv * pv if pv else 0.0)
                    sbx = (bx[0] + du, bx[1] + dv, bx[2] + du, bx[3] + dv)
                    if sbx[2] <= u0 + 1e-6 * su or sbx[0] >= u1 - 1e-6 * su or sbx[3] <= v0 + 1e-6 * sv or sbx[1] >= v1 - 1e-6 * sv:
                        continue
                    sr = [(p[0] + du, p[1] + dv) for p in r] if (du or dv) else r
                    shifted.append((sr, sbx))
        nU, nV = len(us) - 1, len(vs) - 1

        def cell(x, lines, n):
            return min(n - 1, max(0, bisect.bisect_right(lines, x) - 1))
        edges = [(r[k - 1], r[k]) for r, _ in shifted for k in range(len(r))]
        touched = set()
        for a, b in edges:
            if max(a[0], b[0]) <= u0 or min(a[0], b[0]) >= u1 or max(a[1], b[1]) <= v0 or min(a[1], b[1]) >= v1:
                continue
            for j in range(cell(min(a[1], b[1]), vs, nV), cell(max(a[1], b[1]), vs, nV) + 1):
                for i in range(cell(min(a[0], b[0]), us, nU), cell(max(a[0], b[0]), us, nU) + 1):
                    touched.add((i, j))
        cells = []
        for j in range(nV):
            vc = 0.5 * (vs[j] + vs[j + 1])
            xs = sorted(a[0] + (vc - a[1]) * (b[0] - a[0]) / (b[1] - a[1])
                        for a, b in edges if (a[1] <= vc) != (b[1] <= vc))
            for i in range(nU):
                if (i, j) in touched:
                    continue
                if bisect.bisect_left(xs, 0.5 * (us[i] + us[i + 1])) % 2:
                    cells.append([[grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]]])
        for i, j in sorted(touched):
            ua, ub, va, vb = us[i], us[i + 1], vs[j], vs[j + 1]
            rings = []
            for r, bx in shifted:
                if bx[0] > ub or bx[2] < ua or bx[1] > vb or bx[3] < va:
                    continue
                c = clip_rect(r, ua, va, ub, vb)
                if len(c) >= 3:
                    rings.append([surf_eval(s, u, v) for u, v in c])
            if rings:
                cells.append(rings)
        return cells

    def fan(self, loops):
        cells = []
        for ring, _ in loops:
            c = mul(sum_pts(ring), 1.0 / len(ring))
            cells += [[[c, ring[k - 1], ring[k]]] for k in range(len(ring))]
        return cells


def fmt(p):
    return "(%.6g, %.6g, %.6g)" % p


# ------------------------------------------------------------------------------------ scene

def insert_matrix(g, base):
    """4x3 affine of an INSERT: block base, scale, rotation about the OCS z, then the OCS
    of extrusion (210/220/230) by the arbitrary axis algorithm."""
    sx, sy, sz = (float(g.get(41, 1)), float(g.get(42, 1)), float(g.get(43, 1)))
    rot = math.radians(float(g.get(50, 0)))
    ins = (float(g.get(10, 0)), float(g.get(20, 0)), float(g.get(30, 0)))
    nz = unit((float(g.get(210, 0)), float(g.get(220, 0)), float(g.get(230, 1))))
    if abs(nz[0]) < 1 / 64 and abs(nz[1]) < 1 / 64:
        ax = unit(cross((0, 1, 0), nz))
    else:
        ax = unit(cross((0, 0, 1), nz))
    ay = unit(cross(nz, ax))
    c, s = math.cos(rot), math.sin(rot)

    def f(p):
        q = sub(p, base)
        q = (q[0] * sx, q[1] * sy, q[2] * sz)
        q = (q[0] * c - q[1] * s, q[0] * s + q[1] * c, q[2])
        q = add(ins, q)
        return add(add(mul(ax, q[0]), mul(ay, q[1])), mul(nz, q[2]))
    return f


def collect(path, curved=False, stats=None, all_layers=False):
    """Return (solids, verdicts, problems). A solid is (handle, layer, faces) with faces as
    world rings. verdicts counts every ACIS record once.

    all_layers: draw the solids of layers that are off or frozen too.
    curved: draw curved spline faces (see Body). stats: when a dict is given, it receives
    "methods" (faces by Body method, summed over the streams read), "warnings" (handle, text)
    and "header" ($INSUNITS)."""
    header = {}
    ents, blocks, layers, asm = read_dxf(path, header)
    if stats is not None:
        stats.update({"methods": Counter(), "warnings": [], "header": header, "points": []})
    solids, verdicts, problems = [], Counter(), []
    cache = {}

    def layer_hidden(name):
        flags, colour = layers.get(name, (0, 7))
        return bool(flags & 1) or colour < 0

    def body_of(h):
        if h not in cache:
            if h not in asm:
                cache[h] = ("missing", "no ACDSRECORD holds handle %s" % h)
            else:
                try:
                    b = Body(asm.pop(h), curved)
                    cache[h] = ("ok", b)
                    if stats is not None:
                        stats["methods"].update(b.methods)
                        stats["warnings"] += [(h, "record %d: %s" % w) for w in b.warnings]
                except Unsupported as e:
                    cache[h] = ("unsupported", "record %d: %s" % (e.args[0], e.args[1]))
                except (struct.error, IndexError, ValueError, StopIteration) as e:
                    cache[h] = ("unsupported", "stream could not be read: %r" % (e,))
        return cache[h]

    def visit(e, chain, layer_override, depth, path=()):
        t = e["type"]
        layer = e["layer"]
        if layer == "0" and layer_override:
            layer = layer_override
        if t == "INSERT":
            name = e["g"].get(2)
            if depth > 16 or name not in blocks:
                return
            if int(e["g"].get(70, 1)) > 1 or int(e["g"].get(71, 1)) > 1:
                for x in blocks[name]["ents"]:
                    if x["type"] in ACIS_TYPES:
                        verdicts["unsupported"] += 1
                        problems.append((x["handle"], layer, "MINSERT array"))
                return
            m = insert_matrix(e["g"], blocks[name]["base"])
            for x in blocks[name]["ents"]:
                visit(x, chain + [m], layer, depth + 1, path + (e["handle"],))
            return
        if t not in ACIS_TYPES:
            return
        if not all_layers and layer_hidden(layer):
            verdicts["not drawn: layer off or frozen"] += 1
            return
        status, b = body_of(e["handle"])
        if status != "ok":
            verdicts[status] += 1
            problems.append((e["handle"], layer, b))
            return
        verdicts["drawn"] += 1
        if chain:
            verdicts["drawn through INSERT"] += 1
            reached.add(id(e))
        faces = []
        for rings, ri in b.faces:
            out = []
            for ring in rings:
                q = ring
                for m in reversed(chain):
                    q = [m(p) for p in q]
                out.append(q)
            faces.append(out)
        # A block solid is named by its handle and the handles of the INSERTs that place it.
        solids.append(("@".join((e["handle"],) + path), layer, faces))
        if stats is not None:
            pts = b.points
            for m in reversed(chain):
                pts = [m(p) for p in pts]
            stats["points"].append(pts)

    reached = set()
    for e in ents:
        if e["paper"]:
            if e["type"] in ACIS_TYPES:
                verdicts["not drawn: paper space"] += 1
            continue
        visit(e, [], None, 0)
    for b in blocks.values():
        for x in b["ents"]:
            if x["type"] in ACIS_TYPES and id(x) not in reached:
                verdicts["not drawn: no model-space INSERT reaches its block"] += 1
    return solids, verdicts, problems


# ------------------------------------------------------------------------------------ raster

W = unit((1.0, -1.0, 1.0))            # towards the eye
U = unit(cross((0.0, 0.0, 1.0), W))   # screen right
V = cross(W, U)                       # screen up
LIGHT = unit((0.3, -0.5, 0.8))
AXES = array("d", U + V + W + LIGHT)
_lib = []
_refused = []


def raster_lib():
    """The raster.zig shared library, or None. It is built and loaded once per process."""
    if not _lib:
        path = None if os.environ.get("SOLID_VISUAL_PYTHON") else raster_build.build("lib")
        lib = ctypes.CDLL(path) if path else None
        if lib:
            P = ctypes.c_void_p
            lib.raster_solid_draw.argtypes = [ctypes.c_int64, ctypes.c_int64, ctypes.c_double,
                                              ctypes.c_double, ctypes.c_double] + [P] * 5 + [
                                              ctypes.c_size_t, P, P]
            lib.raster_solid_draw.restype = ctypes.c_int
            lib.raster_solid_diff.argtypes = [ctypes.c_size_t, ctypes.c_size_t, P, P, P, P,
                                              ctypes.c_double, P, P, ctypes.c_size_t,
                                              ctypes.c_size_t, ctypes.c_size_t]
            lib.raster_solid_diff.restype = None
        _lib.append(lib)
    return _lib[0]


def _addr(buf):
    n = memoryview(buf).nbytes
    return ctypes.addressof((ctypes.c_char * n).from_buffer(buf)) if n else None


def project(p):
    return (dot(p, U), dot(p, V), dot(p, W))


def proj_box(solids):
    us, vs = [], []
    for _, _, faces in solids:
        for rings in faces:
            for ring in rings:
                for p in ring:
                    q = project(p)
                    us.append(q[0]); vs.append(q[1])
    if not us:
        return None
    return min(us), min(vs), max(us), max(vs)


class Raster:
    def __init__(self, w, h, window):
        self.w, self.h = w, h
        u0, v0, u1, v1 = window
        self.u0, self.v1 = u0, v1
        self.s = max((u1 - u0) / w, (v1 - v0) / h) or 1.0   # model units per pixel
        self.depth = array("d", bytes(8 * w * h))
        self.shade = bytearray(w * h)   # 0 where the pixel holds no depth

    def face(self, rings3):
        n = newell(rings3)
        if norm(n) == 0:
            return
        n = unit(n)
        nu, nv, nw = dot(n, U), dot(n, V), dot(n, W)
        if abs(nw) < 1e-9:
            return
        shade = int(70 + 160 * abs(dot(n, LIGHT)))
        p0 = project(rings3[0][0])
        rings = [[((q[0] - self.u0) / self.s, (self.v1 - q[1]) / self.s)
                  for q in map(project, ring)] for ring in rings3]
        ys = [p[1] for r in rings for p in r]
        y0 = max(0, int(math.floor(min(ys))))
        y1 = min(self.h - 1, int(math.ceil(max(ys))))
        edges = []
        for r in rings:
            for i, a in enumerate(r):
                b = r[(i + 1) % len(r)]
                if a[1] != b[1]:
                    edges.append((a, b))
        for y in range(y0, y1 + 1):
            yc = y + 0.5
            xs = []
            for a, b in edges:
                if (a[1] <= yc) != (b[1] <= yc):
                    xs.append(a[0] + (yc - a[1]) * (b[0] - a[0]) / (b[1] - a[1]))
            xs.sort()
            vm = self.v1 - yc * self.s
            for k in range(0, len(xs) - 1, 2):
                xa = max(0, int(math.ceil(xs[k] - 0.5)))
                xb = min(self.w - 1, int(math.ceil(xs[k + 1] - 0.5)) - 1)
                for x in range(xa, xb + 1):
                    um = self.u0 + (x + 0.5) * self.s
                    d = p0[2] - (nu * (um - p0[0]) + nv * (vm - p0[1])) / nw
                    i = y * self.w + x
                    if self.shade[i] == 0 or d > self.depth[i]:
                        self.depth[i] = d
                        self.shade[i] = shade


def draw(solids, w, h, window, shift=None):
    lib = raster_lib()
    if lib:
        pts, ring_n, face_rings = array("d"), array("I"), array("I")
        for _, _, faces in solids:
            for rings in faces:
                face_rings.append(len(rings))
                for ring in rings:
                    ring_n.append(len(ring))
                    for p in ring:
                        pts.extend(p)
        if len(pts) == 3 * sum(ring_n):
            r = Raster(w, h, window)
            sh = array("d", shift) if shift is not None else None
            rc = lib.raster_solid_draw(w, h, r.u0, r.v1, r.s, _addr(AXES), sh and _addr(sh),
                                       _addr(pts), _addr(ring_n), _addr(face_rings),
                                       len(face_rings), _addr(r.depth), _addr(r.shade))
            if rc == 0:
                return r
        if not _refused:
            print("render: the raster library refused a draw, drawing it and later refused draws "
                  "in Python", file=sys.stderr)
            _refused.append(True)
    r = Raster(w, h, window)
    for _, _, faces in solids:
        for rings in faces:
            if shift is not None:
                rings = [[sub(p, shift) for p in ring] for ring in rings]
            r.face(rings)
    return r


def diff_counts(a, b, out=None, ox=0, oy=0, W_=None):
    """Count ink only in a, only in b, both at another depth, both at the same depth.
    Write the diff colours into out (an RGB bytearray of width W_) at (ox, oy)."""
    tol = 2 * b.s
    lib = raster_lib()
    if lib and len(a.shade):
        n = (ctypes.c_uint64 * 4)()
        lib.raster_solid_diff(a.w, a.w * a.h, _addr(a.depth), _addr(a.shade), _addr(b.depth),
                              _addr(b.shade), tol, ctypes.addressof(n),
                              _addr(out) if out is not None else None, ox, oy, W_ or 0)
        return Counter({k: v for k, v in zip(("only_ours", "only_ref", "depth_differs", "same"), n) if v})
    c = Counter()
    for y in range(a.h):
        for x in range(a.w):
            i = y * a.w + x
            da, db = a.depth[i], b.depth[i]
            if a.shade[i] == 0 and b.shade[i] == 0:
                k, col = None, (255, 255, 255)
            elif b.shade[i] == 0:
                k, col = "only_ours", (220, 30, 30)
            elif a.shade[i] == 0:
                k, col = "only_ref", (30, 60, 220)
            elif abs(da - db) > tol:
                k, col = "depth_differs", (240, 150, 0)
            else:
                k, col = "same", (150, 150, 150)
            if k:
                c[k] += 1
            if out is not None:
                j = ((oy + y) * W_ + ox + x) * 3
                out[j:j + 3] = bytes(col)
    return c


def blit_shade(r, out, ox, oy, W_):
    for y in range(r.h):
        for x in range(r.w):
            i = y * r.w + x
            g = r.shade[i]
            if g:
                j = ((oy + y) * W_ + ox + x) * 3
                out[j:j + 3] = bytes((g, g, g))


def write_png(path, w, h, rgb):
    raw = b"".join(b"\x00" + bytes(rgb[y * w * 3:(y + 1) * w * 3]) for y in range(h))

    def chunk(tag, data):
        return (struct.pack(">I", len(data)) + tag + data +
                struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF))
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0))
                + chunk(b"IDAT", zlib.compress(raw, 6)) + chunk(b"IEND", b""))


def fit(window, size):
    u0, v0, u1, v1 = window
    du, dv = (u1 - u0) or 1e-9, (v1 - v0) or 1e-9
    m = 0.03 * max(du, dv)
    window = (u0 - m, v0 - m, u1 + m, v1 + m)
    du, dv = du + 2 * m, dv + 2 * m
    if du >= dv:
        return window, size, max(1, int(round(size * dv / du)))
    return window, max(1, int(round(size * du / dv))), size


# ------------------------------------------------------------------------------------ compare

def box3(faces):
    pts = [p for rings in faces for ring in rings for p in ring]
    lo = tuple(min(p[k] for p in pts) for k in range(3))
    hi = tuple(max(p[k] for p in pts) for k in range(3))
    return lo, hi


def pair(ours, ref, tol):
    """Pair solids by world box. The cost of a pair is the largest coordinate difference of
    the two lower and the two upper box corners. Candidates with cost <= tol are taken in
    order of cost, each solid at most once. Returns (pairs as (ref index, our index, cost),
    ref indices left, our indices left)."""
    bo = [box3(s[2]) for s in ours]
    br = [box3(s[2]) for s in ref]
    cell = tol if tol > 0 else 1e-9
    grid = {}
    for k, (lo, hi) in enumerate(bo):
        key = tuple(int(math.floor((a + b) / 2 / cell)) for a, b in zip(lo, hi))
        grid.setdefault(key, []).append(k)
    cands = []
    for r, (lo, hi) in enumerate(br):
        key = tuple(int(math.floor((a + b) / 2 / cell)) for a, b in zip(lo, hi))
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                for dz in (-1, 0, 1):
                    for k in grid.get((key[0] + dx, key[1] + dy, key[2] + dz), ()):
                        olo, ohi = bo[k]
                        c = max(max(abs(a - b) for a, b in zip(lo, olo)),
                                max(abs(a - b) for a, b in zip(hi, ohi)))
                        if c <= tol:
                            cands.append((c, r, k))
    cands.sort()
    used_r, used_o, pairs = set(), set(), []
    for c, r, k in cands:
        if r in used_r or k in used_o:
            continue
        used_r.add(r)
        used_o.add(k)
        pairs.append((r, k, c))
    pairs.sort()
    return (pairs, [r for r in range(len(ref)) if r not in used_r],
            [k for k in range(len(ours)) if k not in used_o])


def read_frames(path):
    """Per-layer frames from a file of lines `LAYER<TAB>m=9 numbers<TAB>t=3 numbers`. A
    reference written through a frame holds q = M^T p + t for a point p of ours on that layer,
    with M row-major."""
    frames = {}
    for line in open(path, encoding="utf-8"):
        if not line.strip() or line.startswith("#"):
            continue
        name, m, t = line.rstrip("\n").split("\t")
        m = [float(x) for x in m[2:].split(",")]
        t = tuple(float(x) for x in t[2:].split(","))
        frames[name] = ([m[0:3], m[3:6], m[6:9]], t)
    return frames


def apply_rt(rt, p):
    r, t = rt
    return tuple(r[i][0] * p[0] + r[i][1] * p[1] + r[i][2] * p[2] + t[i] for i in range(3))


def frame_rt(frame, f):
    """(R, t) with q = R p + t of a frame (M, t in mm) for points in units of 1/f mm."""
    m, t = frame
    return [[m[j][i] for j in range(3)] for i in range(3)], mul(t, f)


IDENTITY_RT = ([[1.0, 0.0, 0.0], [0.0, 1.0, 0.0], [0.0, 0.0, 1.0]], (0.0, 0.0, 0.0))


def horn(src, dst):
    """Least-squares rotation and offset with dst = R src + t (Horn 1987, unit quaternions).
    The quaternion is the top eigenvector of a symmetric 4x4 matrix, found by Jacobi rotations.
    Power iteration needs a shift to make the matrix positive, and with that shift the top two
    eigenvalues are close, so 200 steps left the fits of one test document 0.1 to 300 mm off."""
    n = len(src)
    cs = mul(sum_pts(src), 1.0 / n)
    cd = mul(sum_pts(dst), 1.0 / n)
    S = [[0.0] * 3 for _ in range(3)]
    for a, b in zip(src, dst):
        a, b = sub(a, cs), sub(b, cd)
        for i in range(3):
            for j in range(3):
                S[i][j] += a[i] * b[j]
    (xx, xy, xz), (yx, yy, yz), (zx, zy, zz) = S
    N = [[xx + yy + zz, yz - zy, zx - xz, xy - yx],
         [yz - zy, xx - yy - zz, xy + yx, zx + xz],
         [zx - xz, xy + yx, -xx + yy - zz, yz + zy],
         [xy - yx, zx + xz, yz + zy, -xx - yy + zz]]
    V = [[float(i == j) for j in range(4)] for i in range(4)]
    for _ in range(50):
        off = sum(N[i][j] ** 2 for i in range(4) for j in range(4) if i != j)
        if off < 1e-30 * (1.0 + sum(N[i][i] ** 2 for i in range(4))):
            break
        for p in range(3):
            for r in range(p + 1, 4):
                if N[p][r] == 0.0:
                    continue
                th = (N[r][r] - N[p][p]) / (2.0 * N[p][r])
                tn = math.copysign(1.0, th) / (abs(th) + math.sqrt(th * th + 1.0))
                c = 1.0 / math.sqrt(tn * tn + 1.0)
                sn = tn * c
                for k in range(4):
                    a, b = N[k][p], N[k][r]
                    N[k][p], N[k][r] = c * a - sn * b, sn * a + c * b
                for k in range(4):
                    a, b = N[p][k], N[r][k]
                    N[p][k], N[r][k] = c * a - sn * b, sn * a + c * b
                for k in range(4):
                    a, b = V[k][p], V[k][r]
                    V[k][p], V[k][r] = c * a - sn * b, sn * a + c * b
    top = max(range(4), key=lambda i: N[i][i])
    q = [V[k][top] for k in range(4)]
    w, x, y, z = q
    R = [[w * w + x * x - y * y - z * z, 2 * (x * y - w * z), 2 * (x * z + w * y)],
         [2 * (x * y + w * z), w * w - x * x + y * y - z * z, 2 * (y * z - w * x)],
         [2 * (x * z - w * y), 2 * (y * z + w * x), w * w - x * x - y * y + z * z]]
    t = sub(cd, apply_rt((R, (0.0, 0.0, 0.0)), cs))
    return R, t


def signature(pts, cell):
    """Vertex count and sorted vertex distances from the vertex centroid, in cells. A rotation
    and an offset keep it."""
    u = list({tuple(round(x / (cell / 64)) for x in p): p for p in pts}.values())
    if len(u) < 4:
        return None, None
    c = mul(sum_pts(u), 1.0 / len(u))
    return (len(u), tuple(sorted(round(dist(p, c) / cell) for p in u))), c


def fit_layers(ours, pts_o, ref, pts_r, tol, tries=400, most=200):
    """Fit q = R p + t per layer of ours from our solids to the reference solids. Solids are
    matched by signature(). A try takes 3 of our solids and every triangle of reference solids
    with the same signatures and the same side lengths within tol. The fit is the rotation and
    offset of the vertex centroids that the most solids agree on within tol, refined over
    those solids. A signature with more than `most` reference solids is not used. Returns
    ({layer: (R, t, solids with a match, agreeing solids, [(our centroid, ref centroid)])},
    {layer: reason}) with a reason for each layer that has no fit."""
    rng = random.Random(0)
    by_sig, grid = {}, {}
    for pts in pts_r:
        sig, c = signature(pts, tol)
        if sig is not None:
            by_sig.setdefault(sig, []).append(c)
            grid.setdefault((sig,) + tuple(math.floor(x / tol) for x in c), []).append(c)

    def near(sig, q):
        cell = [math.floor(x / tol) for x in q]
        best = None
        for d in itertools.product((-1, 0, 1), repeat=3):
            for c in grid.get((sig, cell[0] + d[0], cell[1] + d[1], cell[2] + d[2]), ()):
                g = dist(q, c)
                if g <= tol and (best is None or g < best[0]):
                    best = (g, c)
        return best and best[1]

    layers, total = {}, Counter()
    for k, (h, layer, _) in enumerate(ours):
        total[layer] += 1
        sig, c = signature(pts_o[k], tol)
        if sig is not None and 0 < len(by_sig.get(sig, ())) <= most:
            layers.setdefault(layer, []).append((sig, c))
    out, why = {}, {}
    for layer in sorted(total):
        cs = layers.get(layer, [])
        if len(cs) < 3:
            why[layer] = "%d solids, %d with a reference signature, a fit needs 3" % (
                total[layer], len(cs))
            continue
        best = []
        for _ in range(tries):
            a, b, c = rng.sample(cs, 3)
            if norm(cross(sub(b[1], a[1]), sub(c[1], a[1]))) < tol * tol:
                continue
            ab, ac, bc = dist(a[1], b[1]), dist(a[1], c[1]), dist(b[1], c[1])
            tris = []
            for ra in by_sig[a[0]]:
                for rb in by_sig[b[0]]:
                    if abs(dist(ra, rb) - ab) > tol:
                        continue
                    for rc in by_sig[c[0]]:
                        if abs(dist(ra, rc) - ac) <= tol and abs(dist(rb, rc) - bc) <= tol:
                            tris.append((ra, rb, rc))
            for tri in tris[:16]:
                rt = horn([a[1], b[1], c[1]], list(tri))
                agree = [(oc, rc) for sig, oc in cs for rc in [near(sig, apply_rt(rt, oc))] if rc]
                if len(agree) > len(best):
                    best = agree
        if len(best) < 3:
            why[layer] = "%d solids, %d with a reference signature, at most %d agree on one " \
                         "frame, a fit needs 3" % (total[layer], len(cs), len(best))
            continue
        R, t = horn([p[0] for p in best], [p[1] for p in best])
        out[layer] = (R, t, len(cs), len(best), best)
    return out, why


def framed(solids, rts):
    out = []
    for h, layer, faces in solids:
        rt = rts.get(layer)
        if rt is None:
            out.append((h, layer, faces))
            continue
        out.append((h, layer, [[[apply_rt(rt, p) for p in ring] for ring in rings]
                               for rings in faces]))
    return out


def choose_frames(ours, pts_o, ref, pts_r, tol, frame_tol, frames, f):
    """Fit each layer's frame with matches within tol and check it against the frame file. A
    fitted frame that moves a matched centroid more than frame_tol from where the file's frame
    puts it differs. Prints one line per layer and returns ({layer: (R, t)} to apply, layers
    that differ, layers not fitted)."""
    fits, why = fit_layers(ours, pts_o, ref, pts_r, tol)
    layers = sorted({layer for _, layer, _ in ours})
    rts, differ, unfitted = {}, [], []
    for layer in layers:
        expect = frame_rt(frames[layer], f) if layer in frames else IDENTITY_RT
        if layer not in fits:
            unfitted.append(layer)
            rts[layer] = expect
            print("frame %r not fitted (%s), applied the %s" % (
                layer, why[layer], "frame file" if layer in frames else "identity"))
            continue
        R, t, n, k, pairs = fits[layer]
        gap = max(dist(apply_rt((R, t), oc), apply_rt(expect, oc)) for oc, _ in pairs)
        res = sorted(dist(apply_rt((R, t), oc), rc) for oc, rc in pairs)
        res_f = sorted(dist(apply_rt(expect, oc), rc) for oc, rc in pairs)
        print("frame %r residual to the reference centroids, median and largest: fit %.3g %.3g,"
              " %s %.3g %.3g" % (layer, res[len(res) // 2], res[-1],
                                 "frame file" if layer in frames else "identity",
                                 res_f[len(res_f) // 2], res_f[-1]))
        verdict = "agrees" if gap <= frame_tol else "differs"
        if gap > frame_tol:
            differ.append(layer)
        rts[layer] = (R, t)
        print("frame %r fitted from %d of %d matched solids, largest gap to the %s %.3g, %s"
              % (layer, k, n, "frame file" if layer in frames else "identity", gap, verdict))
    return rts, differ, unfitted


def centre(faces):
    lo, hi = box3(faces)
    return mul(add(lo, hi), 0.5)


def scene(ours, ref, prefix, size):
    window = proj_box(ref if ref is not None else ours)
    if window is None:
        window = proj_box(ours)
    if window is None:
        print("scene: no faces to draw")
        return None
    window, w, h = fit(window, size)
    ro = draw(ours, w, h, window)
    img = bytearray(b"\xff" * (w * h * 3))
    blit_shade(ro, img, 0, 0, w)
    write_png(prefix + "-scene-ours.png", w, h, img)
    print("scene window (u0 v0 u1 v1, drawing units): %.6f %.6f %.6f %.6f  %dx%d px, %.6g units/px" % (
        window[0], window[1], window[2], window[3], w, h, ro.s))
    if ref is None:
        ink = len(ro.shade) - ro.shade.count(0)
        print("scene ink ours %d" % ink)
        return None
    rr = draw(ref, w, h, window)
    img = bytearray(b"\xff" * (w * h * 3))
    blit_shade(rr, img, 0, 0, w)
    write_png(prefix + "-scene-ref.png", w, h, img)
    img = bytearray(b"\xff" * (w * h * 3))
    c = diff_counts(ro, rr, img, 0, 0, w)
    write_png(prefix + "-scene-diff.png", w, h, img)
    print("scene silhouette-only-ours %d  silhouette-only-ref %d  depth-differs %d  same %d" % (
        c["only_ours"], c["only_ref"], c["depth_differs"], c["same"]))
    return c


def solids_compare(ours, ref, prefix, tile, tol, sheet, cols=8):
    """Pair the solids by world box and draw each pair in a tile. Both solids are moved by the
    centre of the reference solid's box, so a placement error inside tol shows in the tile.
    The tile window is the reference solid's projected box. The sheet PNGs hold the sheet pairs
    with the most differing pixels."""
    pairs, ref_left, ours_left = pair(ours, ref, tol)
    total = Counter()
    rows = []
    print("solid\tlayer\tours\tour_layer\tbox_delta\tonly_ours\tonly_ref\tdepth_differs\tsame")
    for r, k, cost in pairs:
        rs, os_ = ref[r], ours[k]
        rc = centre(rs[2])
        win = proj_box([(None, None, [[[sub(p, rc) for p in ring] for ring in rings] for rings in rs[2]])])
        win, w, h = fit(win, tile)
        rr = draw([rs], w, h, win, rc)
        ro = draw([os_], w, h, win, rc)
        c = diff_counts(ro, rr)
        total.update(c)
        rows.append((c["only_ours"] + c["only_ref"] + c["depth_differs"], r, k, w, h, win, rc))
        print("%s\t%s\t%s\t%s\t%.3g\t%d\t%d\t%d\t%d" % (
            rs[0], rs[1], os_[0], os_[1], cost, c["only_ours"], c["only_ref"], c["depth_differs"], c["same"]))
    rows.sort(key=lambda x: (-x[0], x[1]))
    rows = rows[:sheet]
    n_rows = max(1, (len(rows) + cols - 1) // cols)
    Wd, Hd = cols * (tile + 4), n_rows * (tile + 4)
    imgs = [bytearray(b"\xff" * (Wd * Hd * 3)) for _ in range(3)]
    for n, (_, r, k, w, h, win, rc) in enumerate(rows):
        ox, oy = (n % cols) * (tile + 4) + 2, (n // cols) * (tile + 4) + 2
        rr = draw([ref[r]], w, h, win, rc)
        ro = draw([ours[k]], w, h, win, rc)
        blit_shade(ro, imgs[0], ox, oy, Wd)
        blit_shade(rr, imgs[1], ox, oy, Wd)
        diff_counts(ro, rr, imgs[2], ox, oy, Wd)
    for name, img in zip(("ours", "ref", "diff"), imgs):
        write_png("%s-solids-%s.png" % (prefix, name), Wd, Hd, img)
    print("sheet: the %d pairs with the most differing pixels, in order: %s" % (
        len(rows), " ".join(ref[r][0] for _, r, _, _, _, _, _ in rows) or "-"))
    for r in ref_left:
        print("only ref %s layer %s box %s" % (ref[r][0], ref[r][1], fmt_box(box3(ref[r][2]))))
    for k in ours_left:
        print("only ours %s layer %s box %s" % (ours[k][0], ours[k][1], fmt_box(box3(ours[k][2]))))
    per = Counter(ours[k][1] for _, k, _ in pairs)
    for layer, n in sorted(Counter(s[1] for s in ours).items()):
        print("layer '%s' paired %d of %d ours" % (layer, per[layer], n))
    print("solids paired %d of %d reference, only ref %d, only ours %d, box tolerance %g" % (
        len(pairs), len(ref), len(ref_left), len(ours_left), tol))
    print("solids silhouette-only-ours %d  silhouette-only-ref %d  depth-differs %d  same %d" % (
        total["only_ours"], total["only_ref"], total["depth_differs"], total["same"]))
    return total


def fmt_box(b):
    return "%s..%s" % (fmt(b[0]), fmt(b[1]))


def rotate_about_centre(faces, deg):
    """A sensitivity probe: rotate one solid about the vertical through its box centre."""
    c = centre(faces)
    a = math.radians(deg)
    ca, sa = math.cos(a), math.sin(a)

    def r(p):
        x, y = p[0] - c[0], p[1] - c[1]
        return (c[0] + x * ca - y * sa, c[1] + x * sa + y * ca, p[2])
    return [[[r(p) for p in ring] for ring in rings] for rings in faces]


def census(path):
    """Print the record type names of every ACIS stream in the file, summed."""
    _, _, _, asm = read_dxf(path)
    c = Counter()
    sub_c = Counter()
    for h, blob in asm.items():
        recs, subs = sab_records(blob)
        c.update(r.name for r in recs)
        for idx, fields, k in subs:
            sub_c[subtype_body(fields, k)[0][1]] += 1
    print("census %s: %d streams" % (path, len(asm)))
    for k, v in sorted(c.items()):
        print("  record  %-24s %d" % (k, v))
    for k, v in sorted(sub_c.items()):
        print("  subtype %-24s %d" % (k, v))


# INSUNITS code to millimetres.
MM_PER_UNIT = {1: 25.4, 2: 304.8, 3: 1609344.0, 4: 1.0, 5: 10.0, 6: 1000.0, 7: 1e6, 8: 2.54e-5,
               9: 0.0254, 10: 914.4, 11: 1e-7, 12: 1e-6, 13: 1e-3, 14: 100.0, 15: 1e4, 16: 1e5}


def report(label, path, verdicts, problems, solids, stats=None):
    nf = sum(len(f) for _, _, f in solids)
    print("%s %s: %s  faces %d" % (label, path, "  ".join(
        "%s %d" % kv for kv in sorted(verdicts.items())), nf))
    if stats is not None:
        print("%s methods %s" % (label, "  ".join("%s %d" % kv for kv in sorted(stats["methods"].items())) or "-"))
        for h, why in stats["warnings"]:
            print("%s warning %s: %s" % (label, h, why))
    for h, layer, why in problems:
        print("%s unsupported %s layer %s: %s" % (label, h, layer, why))


def scaled(solids, f):
    return [(h, layer, [[[mul(p, f) for p in ring] for ring in rings] for rings in faces])
            for h, layer, faces in solids]


def main(argv):
    args = list(argv)
    opts = {"--ref": None, "--size": "1000", "--tile": "96", "--rotate-ours": None, "--tol": "1",
            "--sheet": "48", "--frames": None, "--frame-tol": "0.001"}
    flags = set()
    pos = []
    i = 0
    while i < len(args):
        if args[i] in opts:
            if i + 1 >= len(args):
                print(__doc__, file=sys.stderr)
                return 2
            opts[args[i]] = args[i + 1]
            i += 2
        elif args[i] == "--census":
            flags.add("census")
            i += 1
        else:
            pos.append(args[i])
            i += 1
    if len(pos) != 2:
        print(__doc__, file=sys.stderr)
        return 2
    ours_path, prefix = pos
    ref_path = opts["--ref"]
    for p in [ours_path] + ([ref_path] if ref_path else []):
        if not os.path.isfile(p):
            print("render.py: %s is not a file" % p, file=sys.stderr)
            return 2
    if "census" in flags:
        census(ours_path)
        if ref_path:
            census(ref_path)
    st_o = {}
    ours, v_o, p_o = collect(ours_path, True, st_o)
    if opts["--rotate-ours"]:
        ours = [(h, layer, rotate_about_centre(faces, float(opts["--rotate-ours"])))
                for h, layer, faces in ours]
        print("ours rotated by %s degrees about z through the centre of each solid's box"
              % opts["--rotate-ours"])
    report("ours", ours_path, v_o, p_o, ours, st_o)
    mm_o = MM_PER_UNIT.get(st_o["header"].get("INSUNITS"), 1.0)
    ref = None
    bad = bool(p_o)
    if ref_path:
        st_r = {}
        ref, v_r, p_r = collect(ref_path, True, st_r)
        report("ref", ref_path, v_r, p_r, ref, st_r)
        mm_r = MM_PER_UNIT.get(st_r["header"].get("INSUNITS"), 1.0)
        if mm_r != mm_o:
            ref = scaled(ref, mm_r / mm_o)
            st_r["points"] = [[mul(p, mm_r / mm_o) for p in pts] for pts in st_r["points"]]
            print("ref scaled by %g to the units of ours" % (mm_r / mm_o))
        bad = bad or bool(p_r)
        frames = read_frames(opts["--frames"]) if opts["--frames"] else {}
        rts, differ, unfitted = choose_frames(ours, st_o["points"], ref, st_r["points"],
                                              float(opts["--tol"]) / mm_o,
                                              float(opts["--frame-tol"]) / mm_o, frames, 1.0 / mm_o)
        print("frames differ %d  not fitted %d" % (len(differ), len(unfitted)))
        ours = framed(ours, rts)
    scene(ours, ref, prefix, int(opts["--size"]))
    if ref is not None:
        solids_compare(ours, ref, prefix, int(opts["--tile"]), float(opts["--tol"]) / mm_o,
                       int(opts["--sheet"]))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
