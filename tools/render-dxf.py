#!/usr/bin/env python3
"""Draw a DXF as a PNG in plan view, and account for every entity record in the file.

Usage:
  tools/render-dxf.py IN.dxf OUT.png [--size N] [--window X0,Y0,X1,Y1] [--compare REF.dxf|REF.dwg]
  tools/render-dxf.py IN.dxf --tally-only
  tools/render-dxf.py IN.dxf --extent-why

Every entity record in ENTITIES and BLOCKS gets exactly one verdict:

  drawn        it produced at least one primitive in the image
  part         VERTEX, SEQEND, ATTRIB after an INSERT: drawn or not with the record that owns it
  not drawn    a reason this file states, printed with its count

The tally goes to stdout. The exit status is 1 when a record has no verdict, which happens for
an entity type this file does not know. It is 2 for a usage or read error. Walk.attempt sets
"drawn" when the display list grew while the record's handler ran, and only then. A handler that
emits nothing sets a reason. A handler that does neither leaves the record unaccounted.

Paint order is file order. A SORTENTSTABLE in OBJECTS changes the order in a CAD viewer. This
file does not read it, and the tally and the legend print the count when there is one.

The image is the drawing area, `--size` pixels on its longest side, with a legend band below it.
The band lists every type that is not drawn, with its count, so a family that is missing from
the picture is printed in the picture.

Plan view means every coordinate is projected to world XY after the OCS and INSERT transforms.
3DSOLID, BODY and REGION carry an ACIS body and no outline in the record, so they are listed as
not drawn. tools/acis.py scans points from that body, and they are body-local, so a box drawn
from them would sit in the wrong place.

--compare renders REF into the same window, writes OUT-ref.png and OUT-diff.png (red: ink only
in ours, blue: ink only in the reference, black: both), and prints the bounding boxes, the ink
pixel counts and the primitive counts per family. A .dwg reference is converted with the
vendored ODA File Converter first.

Only the Python standard library is used. The PNG is written with zlib. When zig is on PATH or
in $ZIG, bbox() and draw() run in tools/lib/raster/raster.zig, which gives the same pixels. It is
built on first use under $VWX_TMP_DEFAULT/cache/render-raster. RENDER_DXF_PYTHON=1, or an unset
VWX_TMP_DEFAULT, keeps both in Python.
"""
import math
import os
import shutil
import struct
import subprocess
import sys
import tempfile
import zlib
from array import array
from collections import Counter, OrderedDict

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "lib"))
import oda  # noqa: E402

ODA = oda.converter()

# Entity types that carry an ACIS body. The record holds a handle into ACDSDATA and no geometry.
ACIS = {"3DSOLID", "BODY", "REGION", "SURFACE", "PLANESURFACE", "EXTRUDEDSURFACE",
        "LOFTEDSURFACE", "REVOLVEDSURFACE", "SWEPTSURFACE"}
# Records that only close or continue another record.
PART = {"VERTEX", "SEQEND"}


# ------------------------------------------------------------------------------------- reading

class Pairs:
    """The (code, value) pairs of one record, held as one flat tuple. A tuple per pair takes 56
    bytes, and the largest test document's render input holds 7.6 million pairs."""
    __slots__ = ("flat",)

    def __init__(self, flat):
        self.flat = tuple(flat)

    def __len__(self):
        return len(self.flat) >> 1

    def __getitem__(self, k):
        if k < 0:
            k += len(self)
        if not 0 <= k < len(self):
            raise IndexError(k)
        return self.flat[2 * k], self.flat[2 * k + 1]

    def __iter__(self):
        it = iter(self.flat)
        return zip(it, it)


class Rec:
    __slots__ = ("idx", "type", "codes", "where", "verts", "attribs", "verdict")

    def __init__(self, idx, typ, codes, where):
        self.idx = idx
        self.type = typ
        self.codes = codes          # Pairs of (int code, str value)
        self.where = where          # "entities" or the block name
        self.verts = []             # VERTEX records of a POLYLINE
        self.attribs = []           # ATTRIB records of an INSERT
        self.verdict = None         # "drawn", "part", or a not-drawn reason

    def get(self, code, default=None):
        for c, v in self.codes:
            if c == code:
                return v
        return default

    def f(self, code, default=0.0):
        v = self.get(code)
        if v is None:
            return default
        try:
            return float(v)
        except ValueError:
            return default

    def i(self, code, default=0):
        v = self.get(code)
        if v is None:
            return default
        try:
            return int(v)
        except ValueError:
            return default

    def pt(self, cx, default=(0.0, 0.0, 0.0)):
        """The point whose x is group cx, y is cx+10 and z is cx+20."""
        x = self.get(cx)
        if x is None:
            return default
        return (float(x), self.f(cx + 10), self.f(cx + 20))


class Dxf:
    """The records of one DXF, walked positionally as (code, value) pairs.

    A value line can hold a bare integer, so a code is only ever read at an even line index.
    """

    def __init__(self, path):
        self.path = path
        self.header = {}
        self.layers = {}             # name -> (aci, visible)
        self.blocks = OrderedDict()  # name -> {"base": pt, "ents": [Rec], "flags": int}
        self.entities = []           # top-level records of ENTITIES
        self.records = []            # every entity record, in file order
        self.sortents = 0            # SORTENTSTABLE objects, which this file does not read
        # $ATTMODE: 0 hides every attribute, 1 obeys each one's flag, 2 shows every one.
        self.attmode = 1
        block = None
        for section, v, codes in self._records(path):
            if v == "SECTION":
                for k in range(len(codes) - 1):
                    if codes[k] == (9, "$ATTMODE"):
                        try:
                            self.attmode = int(codes[k + 1][1])
                        except ValueError:
                            pass
                        break
                continue
            if section == "OBJECTS":
                self.sortents += v == "SORTENTSTABLE"
                continue
            if section == "TABLES":
                if v == "LAYER":
                    d = {}
                    for cc, vv in codes:
                        d.setdefault(cc, vv)
                    if 2 in d:
                        aci = int(d.get(62, "7"))
                        flags = int(d.get(70, "0"))
                        self.layers[d[2]] = (abs(aci) or 7, aci >= 0 and not flags & 1)
                continue
            if section == "BLOCKS":
                if v == "BLOCK":
                    d = dict(codes)
                    block = d.get(2, "")
                    base = (float(d.get(10, 0)), float(d.get(20, 0)), float(d.get(30, 0)))
                    self.blocks[block] = {"base": base, "ents": [], "flags": int(d.get(70, "0"))}
                    continue
                if v == "ENDBLK":
                    block = None
                    continue
                if block is None:
                    continue
                self._add(v, codes, block, self.blocks[block]["ents"])
                continue
            if section == "ENTITIES":
                self._add(v, codes, "entities", self.entities)

    @staticmethod
    def _records(path):
        """Yield (section, type, codes) per record, reading one line pair at a time. OBJECTS
        records and the ACIS data groups (1, 3, 310) of ACIS entities are not kept. The
        largest test document's export is about 20 million pairs, and holding them all took 9 GB."""
        section = None
        typ, codes, keep = None, [], True
        with open(path, encoding="utf-8", errors="replace") as fh:
            line_no = 0
            for c in fh:
                v = fh.readline()
                line_no += 2
                if not v:
                    break
                c = c.strip()
                try:
                    code = int(c)
                except ValueError:
                    raise SystemExit("render-dxf: %s: line %d holds %r where a group code belongs"
                                     % (path, line_no - 1, c[:40]))
                v = v.strip()
                if code == 0:
                    if typ == "SECTION":
                        section = dict(Pairs(codes)).get(2)
                    if typ is not None:
                        yield section, typ, Pairs(codes)
                    if v == "ENDSEC":
                        section = None
                    typ, codes = v, []
                    keep = section != "OBJECTS" or v == "SECTION"
                    acis = v in ACIS
                    continue
                if keep and not (acis and code in (1, 3, 310)):
                    codes.append(code)
                    codes.append(v)
        if typ is not None:
            yield section, typ, Pairs(codes)

    def _add(self, typ, codes, where, into):
        r = Rec(len(self.records), typ, codes, where)
        self.records.append(r)
        owner = into[-1] if into else None
        if typ == "VERTEX" and owner is not None and owner.type == "POLYLINE":
            owner.verts.append(r)
            r.verdict = "part"
            return
        if typ == "ATTRIB" and owner is not None and owner.type == "INSERT":
            owner.attribs.append(r)
            return
        if typ == "SEQEND" and owner is not None and owner.type in ("POLYLINE", "INSERT"):
            r.verdict = "part"
            owner.verts.append(r) if owner.type == "POLYLINE" else owner.attribs.append(r)
            return
        into.append(r)


# ------------------------------------------------------------------------------------ geometry

IDENT = ((1.0, 0.0, 0.0, 0.0), (0.0, 1.0, 0.0, 0.0), (0.0, 0.0, 1.0, 0.0))


def mul(a, b):
    """a * b for 3x4 affine matrices."""
    out = []
    for r in range(3):
        row = []
        for c in range(4):
            s = a[r][0] * b[0][c] + a[r][1] * b[1][c] + a[r][2] * b[2][c]
            if c == 3:
                s += a[r][3]
            row.append(s)
        out.append(tuple(row))
    return tuple(out)


def apply(m, p):
    x, y, z = p
    return (m[0][0] * x + m[0][1] * y + m[0][2] * z + m[0][3],
            m[1][0] * x + m[1][1] * y + m[1][2] * z + m[1][3],
            m[2][0] * x + m[2][1] * y + m[2][2] * z + m[2][3])


def turn(m, v):
    """The direction v through the linear part of m."""
    x, y, z = v
    return (m[0][0] * x + m[0][1] * y + m[0][2] * z,
            m[1][0] * x + m[1][1] * y + m[1][2] * z,
            m[2][0] * x + m[2][1] * y + m[2][2] * z)


def translate(x, y, z):
    return ((1.0, 0.0, 0.0, x), (0.0, 1.0, 0.0, y), (0.0, 0.0, 1.0, z))


def rotz(deg):
    a = math.radians(deg)
    c, s = math.cos(a), math.sin(a)
    return ((c, -s, 0.0, 0.0), (s, c, 0.0, 0.0), (0.0, 0.0, 1.0, 0.0))


def scale(sx, sy, sz):
    return ((sx, 0.0, 0.0, 0.0), (0.0, sy, 0.0, 0.0), (0.0, 0.0, sz, 0.0))


def bad_normal(rec):
    """The reason the extrusion in groups 210/220/230 has no OCS, or None. `entity` draws
    nothing for such a record."""
    n = (rec.f(210, 0.0), rec.f(220, 0.0), rec.f(230, 1.0))
    if not all(map(math.isfinite, n)):
        return "extrusion normal 210/220/230 is not finite"
    if n[0] * n[0] + n[1] * n[1] + n[2] * n[2] < 1e-24:
        return "extrusion normal 210/220/230 has zero length"
    return None


def ocs(rec):
    """The OCS-to-WCS matrix of the extrusion in groups 210/220/230 (the arbitrary axis rule).
    `entity` refused the normals `bad_normal` names."""
    nx, ny, nz = rec.f(210, 0.0), rec.f(220, 0.0), rec.f(230, 1.0)
    ln = math.sqrt(nx * nx + ny * ny + nz * nz)
    if abs(nx) < 1e-12 and abs(ny) < 1e-12 and nz > 0:
        return IDENT
    nx, ny, nz = nx / ln, ny / ln, nz / ln
    if abs(nx) < 1 / 64 and abs(ny) < 1 / 64:
        ax = (nz, 0.0, -nx)            # (0,1,0) x N
    else:
        ax = (-ny, nx, 0.0)            # (0,0,1) x N
    la = math.sqrt(sum(t * t for t in ax))
    ax = tuple(t / la for t in ax)
    ay = (ny * ax[2] - nz * ax[1], nz * ax[0] - nx * ax[2], nx * ax[1] - ny * ax[0])
    return ((ax[0], ay[0], nx, 0.0), (ax[1], ay[1], ny, 0.0), (ax[2], ay[2], nz, 0.0))


def arc_pts(cx, cy, r, a0, a1, z=0.0):
    """Points of a CCW arc from a0 to a1 degrees, 5 degrees a step at most."""
    while a1 <= a0:
        a1 += 360.0
    n = max(2, int(math.ceil((a1 - a0) / 5.0)) + 1)
    return [(cx + r * math.cos(math.radians(a0 + (a1 - a0) * t / (n - 1))),
             cy + r * math.sin(math.radians(a0 + (a1 - a0) * t / (n - 1))), z) for t in range(n)]


def bulge_pts(p, q, b):
    """The arc from p to q with DXF bulge b, as points after p and up to q."""
    if abs(b) < 1e-12:
        return [q]
    dx, dy = q[0] - p[0], q[1] - p[1]
    chord = math.hypot(dx, dy)
    if chord == 0:
        return [q]
    theta = 4 * math.atan(b)
    r = chord / (2 * math.sin(theta / 2))
    mx, my = (p[0] + q[0]) / 2, (p[1] + q[1]) / 2
    h = r * math.cos(theta / 2)
    nx, ny = -dy / chord, dx / chord
    cx, cy = mx + nx * h, my + ny * h
    a0 = math.atan2(p[1] - cy, p[0] - cx)
    n = max(2, int(math.ceil(abs(math.degrees(theta)) / 5.0)) + 1)
    rr = abs(r)
    out = []
    for t in range(1, n):
        a = a0 + theta * t / (n - 1)
        out.append((cx + rr * math.cos(a), cy + rr * math.sin(a), p[2]))
    out[-1] = q
    return out


def deboor(degree, knots, ctrl, weights, samples_per_span=8):
    """Points along a (rational) B-spline."""
    n = len(ctrl)
    if n < 2 or len(knots) != n + degree + 1:
        return list(ctrl)
    w = weights if weights and len(weights) == n else [1.0] * n
    lo, hi = knots[degree], knots[n]
    out = []
    spans = max(1, n - degree)
    steps = spans * samples_per_span
    for s in range(steps + 1):
        u = lo + (hi - lo) * s / steps
        k = degree
        while k < n - 1 and u >= knots[k + 1]:
            k += 1
        d = [(ctrl[j][0] * w[j], ctrl[j][1] * w[j], ctrl[j][2] * w[j], w[j])
             for j in range(k - degree, k + 1)]
        for r in range(1, degree + 1):
            for j in range(degree, r - 1, -1):
                i = j + k - degree
                den = knots[i + degree - r + 1] - knots[i]
                a = 0.0 if den == 0 else (u - knots[i]) / den
                d[j] = tuple((1 - a) * d[j - 1][t] + a * d[j][t] for t in range(4))
        x, y, z, ww = d[degree]
        if ww == 0:
            continue
        out.append((x / ww, y / ww, z / ww))
    return out


def ellipse_pts(c, major, ratio, t0, t1, ccw=True, normal=(0.0, 0.0, 1.0)):
    """Points of an ellipse arc, parameters in radians. The minor axis is ratio x (normal x major),
    so an extrusion of (0,0,-1) puts the arc on the other side of the major axis."""
    if not ccw:
        t0, t1 = -t1, -t0
    while t1 <= t0:
        t1 += 2 * math.pi
    mx, my, mz = (tuple(major) + (0.0,))[:3]
    ln = math.sqrt(sum(v * v for v in normal)) or 1.0
    ax, ay, az = (v / ln for v in normal)
    nx, ny, nz = ((ay * mz - az * my) * ratio, (az * mx - ax * mz) * ratio,
                  (ax * my - ay * mx) * ratio)
    n = max(2, int(math.ceil(math.degrees(t1 - t0) / 5.0)) + 1)
    out = []
    for s in range(n):
        t = t0 + (t1 - t0) * s / (n - 1)
        ct, st = math.cos(t), math.sin(t)
        out.append((c[0] + mx * ct + nx * st, c[1] + my * ct + ny * st, c[2] + mz * ct + nz * st))
    return out


# --------------------------------------------------------------------------------------- colour

def aci_rgb(i):
    base = {1: (255, 0, 0), 2: (255, 255, 0), 3: (0, 255, 0), 4: (0, 255, 255), 5: (0, 0, 255),
            6: (255, 0, 255), 7: (0, 0, 0), 8: (128, 128, 128), 9: (192, 192, 192)}
    if i in base:
        return base[i]
    if 250 <= i <= 255:
        g = int(51 + (i - 250) * 40.8)
        return (g, g, g)
    if 10 <= i <= 249:
        hue = ((i // 10) - 1) * 15.0
        level = [1.0, 0.65, 0.5, 0.3, 0.15][(i % 10) // 2]
        pastel = i % 2 == 1
        h = hue / 60.0
        x = 1 - abs(h % 2 - 1)
        rgb = [(1, x, 0), (x, 1, 0), (0, 1, x), (0, x, 1), (x, 0, 1), (1, 0, x)][int(h) % 6]
        if pastel:
            rgb = tuple(0.5 + t / 2 for t in rgb)
        return tuple(int(255 * t * level) for t in rgb)
    return (0, 0, 0)


def near_white(rgb):
    """ACI 7 and true-colour white are drawn black, as a viewer with a white page draws them."""
    return (0, 0, 0) if rgb == (255, 255, 255) else rgb


# ----------------------------------------------------------------------------------- the walk

class Walk:
    """Expand model space into a display list in paint order and set each record's verdict."""

    MAX_DEPTH = 32
    # A block is walked once per colour that BYBLOCK takes in it. Each INSERT of it adds one
    # ("ref", block items, matrix) item. The largest test document's reference places its 4.13M-pair
    # Group-652 block 93 times, and one copy of the points per placement filled 16.5 GB.
    # attribute.py turns this off because it tags the items of each entity.
    share_blocks = True

    def __init__(self, dxf):
        self.d = dxf
        self.items = []      # ("line", pts, rgb) ("fill", rings, rgb) ("mask", rings) ("text", ...)
                             # ("ref", items, matrix, n). expand() replaces each ref with its n
                             # primitives.
        self.drawn_blocks = {}    # (block name, BYBLOCK rgb) -> (items, Counter of primitives)
        self.family = Counter()   # primitives per DXF type, counting every INSERT expansion
        self.hidden_refs = {}     # block name -> the reason the first hidden INSERT of it is hidden

    def run(self):
        ms = [r for r in self.d.entities if r.get(67) != "1"]
        for r in self.d.entities:
            if r.get(67) == "1":
                self.verdict(r, "paper space (group 67 = 1): not in the model view")
        for name in self.d.blocks:
            if name.lower() == "*model_space":
                ms.extend(self.d.blocks[name]["ents"])
        for r in ms:
            self.entity(r, IDENT, None, 0, ())
        for name, b in self.d.blocks.items():
            for r in b["ents"]:
                if r.verdict is None:
                    if name.lower().startswith("*paper_space"):
                        self.verdict(r, "paper space block: not in the model view")
                    elif name in self.hidden_refs:
                        self.verdict(r, "in a block whose INSERT is not drawn: "
                                        + self.hidden_refs[name])
                    else:
                        self.verdict(r, "in a block that no model-space INSERT reaches")
            # ATTRIBs and SEQENDs of an INSERT follow the INSERT's verdict.
        for r in self.d.records:
            if r.type == "INSERT":
                for a in r.attribs:
                    if a.verdict is None:
                        a.verdict = r.verdict if r.verdict != "drawn" else "part"
            if r.type == "POLYLINE":
                for v in r.verts:
                    if v.verdict == "part" and r.verdict not in ("drawn", None):
                        v.verdict = r.verdict

    def verdict(self, r, why):
        if r.verdict != "drawn":
            r.verdict = why

    def colour(self, r, byblock):
        tc = r.get(420)
        if tc is not None:
            v = int(tc)
            return near_white(((v >> 16) & 255, (v >> 8) & 255, v & 255))
        aci = r.i(62, 256)
        layer = r.get(8, "0")
        if aci == 0:
            return byblock or (0, 0, 0)
        if aci == 256:
            if layer == "0" and byblock:
                return byblock
            return near_white(aci_rgb(self.d.layers.get(layer, (7, True))[0]))
        return near_white(aci_rgb(abs(aci)))

    def hidden(self, r, in_block):
        if r.get(60) == "1":
            return "invisible (group 60 = 1)"
        layer = r.get(8, "0")
        if layer == "0" and in_block:
            return None
        info = self.d.layers.get(layer)
        if info is not None and not info[1]:
            return "on a layer that is off or frozen"
        return None

    def line(self, pts, rgb, m):
        self.items.append(("line", [apply(m, p) for p in pts], rgb))

    def fill(self, rings, rgb, m):
        self.items.append(("fill", [[apply(m, p) for p in ring] for ring in rings], rgb))

    def entity(self, r, m, byblock, depth, stack):
        why = self.hidden(r, depth > 0)
        if why:
            self.verdict(r, why)
            if r.type in ("INSERT", "DIMENSION"):
                self.hidden_refs.setdefault(r.get(2, ""), why)
            return
        t = r.type
        why = bad_normal(r)
        if why:
            self.verdict(r, why)
            return
        rgb = self.colour(r, byblock)
        h = getattr(self, "e_" + t.replace("3D", "x3d"), None)
        if h is None:
            if t in ACIS:
                self.verdict(r, "ACIS body: the record holds no outline, and tools/acis.py "
                                "points are body-local")
            elif t == "VIEWPORT":
                self.verdict(r, "VIEWPORT: a window onto model space, no geometry of its own")
            return
        self.attempt(r, h, m, rgb, byblock, depth, stack)
        if t == "INSERT":
            self.attribs(r, m, byblock, depth)

    def attempt(self, r, h, *args):
        """Run handler h on record r. r is drawn when the display list grew, and only then.
        A handler that emits nothing sets a reason. When it sets none, r stays UNACCOUNTED."""
        before = len(self.items)
        h(r, *args)
        if len(self.items) > before:
            r.verdict = "drawn"
            self.family[r.type] += 1

    # One handler per entity type. A handler emits primitives, or sets a not-drawn reason.

    def e_LINE(self, r, m, rgb, *_):
        self.line([r.pt(10), r.pt(11)], rgb, m)

    def e_POINT(self, r, m, rgb, *_):
        p = r.pt(10)
        self.line([p, p], rgb, m)

    def e_CIRCLE(self, r, m, rgb, *_):
        c = r.pt(10)
        self.line(arc_pts(c[0], c[1], r.f(40), 0, 360, c[2]), rgb, mul(m, ocs(r)))

    def e_ARC(self, r, m, rgb, *_):
        c = r.pt(10)
        self.line(arc_pts(c[0], c[1], r.f(40), r.f(50), r.f(51), c[2]), rgb, mul(m, ocs(r)))

    def e_ELLIPSE(self, r, m, rgb, *_):
        pts = ellipse_pts(r.pt(10), r.pt(11), r.f(40, 1.0), r.f(41, 0.0), r.f(42, 2 * math.pi),
                          normal=(r.f(210), r.f(220), r.f(230, 1.0)))
        self.line(pts, rgb, m)

    def e_SPLINE(self, r, m, rgb, *_):
        deg = r.i(71, 3)
        knots = [float(v) for c, v in r.codes if c == 40]
        weights = [float(v) for c, v in r.codes if c == 41]
        ctrl = self._points(r, 10)
        fit = self._points(r, 11)
        pts = deboor(deg, knots, ctrl, weights) if ctrl else fit
        if len(pts) < 2:
            self.verdict(r, "SPLINE with fewer than 2 control or fit points")
            return
        if r.i(70) & 1:
            pts = pts + [pts[0]]
        self.line(pts, rgb, m)

    @staticmethod
    def _points(r, cx):
        out = []
        for c, v in r.codes:
            if c == cx:
                out.append([float(v), 0.0, 0.0])
            elif c == cx + 10 and out:
                out[-1][1] = float(v)
            elif c == cx + 20 and out:
                out[-1][2] = float(v)
        return [tuple(p) for p in out]

    def e_LWPOLYLINE(self, r, m, rgb, *_):
        elev = r.f(38)
        verts = []
        for c, v in r.codes:
            if c == 10:
                verts.append([float(v), 0.0, 0.0])
            elif c == 20 and verts:
                verts[-1][1] = float(v)
            elif c == 42 and verts:
                verts[-1][2] = float(v)
        if not verts:
            self.verdict(r, "LWPOLYLINE with no vertex")
            return
        closed = bool(r.i(70) & 1)
        pts = self._bulged([(x, y, elev) for x, y, _ in verts], [b for _, _, b in verts], closed)
        self.line(pts, rgb, mul(m, ocs(r)))

    @staticmethod
    def _bulged(pts, bulges, closed):
        out = [pts[0]]
        n = len(pts)
        last = n if closed else n - 1
        for k in range(last):
            out.extend(bulge_pts(pts[k], pts[(k + 1) % n], bulges[k]))
        return out

    def e_POLYLINE(self, r, m, rgb, *_):
        flags = r.i(70)
        verts = [v for v in r.verts if v.type == "VERTEX"]
        if flags & 64:                                   # polyface mesh: draw every face edge
            pos = [v.pt(10) for v in verts if (v.i(70) & 192) == 192]
            faces = runs = 0
            for v in verts:
                if (v.i(70) & 192) == 128:
                    # A negative index hides the edge that starts at that vertex.
                    idx = [v.i(c) for c in (71, 72, 73, 74) if v.i(c) != 0]
                    idx = [k for k in idx if 0 < abs(k) <= len(pos)]
                    if len(idx) >= 2:
                        faces += 1
                        for run in edge_runs([pos[abs(k) - 1] for k in idx], [k > 0 for k in idx]):
                            self.line(run, rgb, m)
                            runs += 1
            if faces == 0:
                self.verdict(r, "polyface mesh with no face record")
            elif runs == 0:
                self.verdict(r, "polyface mesh whose face edges are all invisible "
                                "(negative vertex indices)")
            return
        if flags & 16:                                   # M x N polygon mesh
            mc, nc = r.i(71), r.i(72)
            pos = [v.pt(10) for v in verts]
            if mc * nc != len(pos) or mc < 1 or nc < 1:
                self.line(pos, rgb, m)
            else:
                for a in range(mc):
                    self.line(pos[a * nc:(a + 1) * nc], rgb, m)
                for b in range(nc):
                    self.line(pos[b::nc], rgb, m)
            return
        # Spline-fit polylines carry frame points (flag 16) that are not drawn.
        verts = [v for v in verts if not v.i(70) & 16]
        if not verts:
            self.verdict(r, "POLYLINE with no VERTEX")
            return
        closed = bool(flags & 1)
        if flags & 8:                                    # 3D polyline, WCS
            pts = [v.pt(10) for v in verts]
            if closed:
                pts.append(pts[0])
            self.line(pts, rgb, m)
        else:
            elev = r.f(30)
            pts = [(v.f(10), v.f(20), elev) for v in verts]
            self.line(self._bulged(pts, [v.f(42) for v in verts], closed), rgb, mul(m, ocs(r)))

    def e_MESH(self, r, m, rgb, *_):
        """Every face edge, as for a polyface mesh. Group 92 counts the vertices, given as
        10/20/30. Group 93 counts the 90 values that follow it: per face a vertex count, then
        that many 0-based vertex indices."""
        pos, face_list, part = [], [], None
        for c, v in r.codes:
            if c == 92:
                part = "v"
            elif c == 93:
                part = "f"
            elif c in (94, 95):
                part = None
            elif part == "v" and c == 10:
                pos.append([float(v), 0.0, 0.0])
            elif part == "v" and c in (20, 30) and pos:
                pos[-1][c // 10 - 1] = float(v)
            elif part == "f" and c == 90:
                face_list.append(int(v))
        k = faces = 0
        while k < len(face_list):
            n = face_list[k]
            idx = [i for i in face_list[k + 1:k + 1 + n] if 0 <= i < len(pos)]
            k += 1 + n
            if len(idx) >= 2:
                ring = [tuple(pos[i]) for i in idx]
                self.line(ring + [ring[0]], rgb, m)
                faces += 1
        if faces == 0:
            self.verdict(r, "MESH with no face of 2 or more vertices")

    def e_SOLID(self, r, m, rgb, *_):
        p = [r.pt(10), r.pt(11), r.pt(12), r.pt(13, None)]
        if p[3] is None:
            p[3] = p[2]
        self.fill([[p[0], p[1], p[3], p[2]]], rgb, mul(m, ocs(r)))

    e_TRACE = e_SOLID

    def e_x3dFACE(self, r, m, rgb, *_):
        p = [r.pt(10), r.pt(11), r.pt(12), r.pt(13, None)]
        if p[3] is None:
            p[3] = p[2]
        flags = r.i(70)
        runs = edge_runs(p, [not flags & bit for bit in (1, 2, 4, 8)])
        if not runs:
            self.verdict(r, "3DFACE with all four edges invisible (group 70 = %d)" % flags)
        for run in runs:
            self.line(run, rgb, m)

    def e_WIPEOUT(self, r, m, rgb, *_):
        ins, u, v = r.pt(10), r.pt(11), r.pt(12)
        h = r.f(23, 1.0)
        bnd = [(float(x), 0.0) for c, x in r.codes if c == 14]
        ys = [float(y) for c, y in r.codes if c == 24]
        bnd = [(bnd[k][0], ys[k]) for k in range(min(len(bnd), len(ys)))]
        w = r.f(13, 1.0)
        if r.i(280, 1) == 0 or len(bnd) < 2:
            bnd = [(-0.5, -0.5), (w - 0.5, -0.5), (w - 0.5, h - 0.5), (-0.5, h - 0.5)]
        elif r.i(71, 2) == 1 or len(bnd) == 2:
            (x0, y0), (x1, y1) = bnd[0], bnd[1]
            bnd = [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]
        ring = []
        for px, py in bnd:
            a, b = px + 0.5, h - py - 0.5
            ring.append((ins[0] + u[0] * a + v[0] * b, ins[1] + u[1] * a + v[1] * b,
                         ins[2] + u[2] * a + v[2] * b))
        self.items.append(("mask", [[apply(m, p) for p in ring]]))

    def e_HATCH(self, r, m, rgb, *_):
        rings = hatch_rings(r)
        if not rings:
            self.verdict(r, "HATCH whose boundary did not parse")
            return
        mm = mul(m, ocs(r))
        elev = r.f(30)
        rings = [[(x, y, elev) for x, y in ring] for ring in rings]
        if r.i(70) == 1 or r.get(450) is not None:
            self.fill(rings, rgb, mm)
        else:
            for ring in rings:
                self.line(ring + [ring[0]], rgb, mm)

    def e_TEXT(self, r, m, rgb, *_):
        s = r.get(2 if r.type == "ATTDEF" else 1, "")
        if not s.strip():
            self.verdict(r, "%s with no visible character" % r.type)
            return
        hgt = r.f(40, 1.0)
        rot = r.f(50)
        wf = r.f(41, 1.0) or 1.0
        hj = r.i(72)
        vj = r.i(74 if r.type in ("ATTRIB", "ATTDEF") else 73)
        p = r.pt(11) if (hj or vj) and r.get(11) is not None else r.pt(10)
        width = len(s) * hgt * 6 / 7 * wf
        if hj in (3, 5) and r.get(11) is not None:
            # Aligned (3) and fit (5) text runs from group 10 to group 11. Aligned scales the
            # height with the width. Fit keeps the height and scales the width only.
            p, q = r.pt(10), r.pt(11)
            span = math.hypot(q[0] - p[0], q[1] - p[1])
            if span > 0:
                rot = math.degrees(math.atan2(q[1] - p[1], q[0] - p[0]))
                k = span / width
                if hj == 3:
                    hgt *= k
                else:
                    wf *= k
                width = span
            vj = 0
        dx = {0: 0.0, 1: -width / 2, 2: -width, 3: 0.0, 4: -width / 2, 5: 0.0}.get(hj, 0.0)
        dy = {0: 0.0, 1: 0.0, 2: -hgt / 2, 3: -hgt}.get(vj, 0.0)
        mm = mul(mul(m, ocs(r)), mul(translate(*p), rotz(rot)))
        self._text(s, dx, dy, hgt, wf, rgb, mm)

    def e_ATTRIB(self, r, m, rgb, *_):
        if self.d.attmode == 0 or (self.d.attmode == 1 and r.i(70) & 1):
            self.verdict(r, "attribute hidden by its flag (group 70 bit 1) or by $ATTMODE")
            return
        self.e_TEXT(r, m, rgb)

    def e_ATTDEF(self, r, m, rgb, byblock, depth, stack):
        """Outside a block an ATTDEF shows its tag (group 2). Inside a block each INSERT draws
        its own ATTRIB in its place."""
        if depth > 0:
            self.verdict(r, "ATTDEF in a block: each INSERT draws its own ATTRIB")
            return
        self.e_TEXT(r, m, rgb)

    def e_MTEXT(self, r, m, rgb, *_):
        raw = "".join(v for c, v in r.codes if c == 3) + (r.get(1, "") or "")
        lines = mtext_plain(raw).split("\n")
        if not "".join(lines).strip():
            self.verdict(r, "MTEXT with no visible character")
            return
        hgt = r.f(40, 1.0)
        att = r.i(71, 1)
        width = max(len(t) for t in lines) * hgt * 6 / 7
        total = hgt * (1 + 1.667 * (len(lines) - 1))
        dx = {0: 0.0, 1: -width / 2, 2: -width}[(att - 1) % 3]
        top = {0: 0.0, 1: total / 2, 2: total}[(att - 1) // 3]
        if r.get(11) is not None:
            ang = math.degrees(math.atan2(r.f(21), r.f(11)))
        else:
            ang = r.f(50)
        mm = mul(m, mul(translate(*r.pt(10)), rotz(ang)))
        for k, t in enumerate(lines):
            self._text(t, dx, top - hgt - k * hgt * 1.667, hgt, 1.0, rgb, mm)

    def _text(self, s, dx, dy, hgt, wf, rgb, mm):
        if not s.strip():
            return
        o = apply(mm, (dx, dy, 0))
        xa = apply(mm, (dx + hgt * 6 / 7 * wf, dy, 0))
        ya = apply(mm, (dx, dy + hgt, 0))
        self.items.append(("text", s, o, (xa[0] - o[0], xa[1] - o[1], xa[2] - o[2]),
                           (ya[0] - o[0], ya[1] - o[1], ya[2] - o[2]), rgb))

    def e_INSERT(self, r, m, rgb, byblock, depth, stack):
        name = r.get(2, "")
        b = self.d.blocks.get(name)
        if b is None:
            self.verdict(r, "INSERT of a block that is not defined")
            return
        if depth >= self.MAX_DEPTH or name in stack:
            self.verdict(r, "INSERT nested deeper than %d or inside itself" % self.MAX_DEPTH)
            return
        base = b["base"]
        sx, sy, sz = r.f(41, 1.0), r.f(42, 1.0), r.f(43, 1.0)
        cols, rows = max(1, r.i(70, 1)), max(1, r.i(71, 1))
        cs, rs = r.f(44), r.f(45)
        o = mul(m, ocs(r))
        inner = mul(scale(sx, sy, sz), translate(-base[0], -base[1], -base[2]))
        before = len(self.items)
        drawn = self.drawn_blocks.get((name, rgb)) if self.share_blocks else None
        if self.share_blocks and drawn is None:
            outer, self.items, family = self.items, [], Counter(self.family)
            for e in b["ents"]:
                self.entity(e, IDENT, rgb, depth + 1, stack + (name,))
            drawn = (self.items, self.family - family, count(self.items))
            self.items, self.family = outer, family
            self.drawn_blocks[(name, rgb)] = drawn
        for row in range(rows):
            for col in range(cols):
                mm = mul(o, mul(translate(*r.pt(10)),
                                mul(rotz(r.f(50)), mul(translate(col * cs, row * rs, 0), inner))))
                if drawn is None:
                    for e in b["ents"]:
                        self.entity(e, mm, rgb, depth + 1, stack + (name,))
                elif drawn[0]:
                    self.items.append(("ref", drawn[0], mm, drawn[2]))
                    self.family.update(drawn[1])
        if len(self.items) == before:
            self.verdict(r, "INSERT of a block that draws nothing (%d entities in it)"
                         % len(b["ents"]))

    def attribs(self, r, m, byblock, depth):
        """The ATTRIBs of INSERT r. They are drawn after the INSERT's own verdict is set, so
        an ATTRIB's text cannot make an INSERT of an empty block count as drawn."""
        for a in r.attribs:
            if a.type == "ATTRIB":
                why = self.hidden(a, depth > 0)
                if why:
                    self.verdict(a, why)
                else:
                    self.attempt(a, self.e_ATTRIB, m, self.colour(a, byblock))

    def e_DIMENSION(self, r, m, rgb, byblock, depth, stack):
        if r.get(2) not in self.d.blocks:
            self.verdict(r, "DIMENSION whose block (group 2) is not defined")
            return
        fake = Rec(-1, "INSERT", [(2, r.get(2))], r.where)
        self.attempt(fake, self.e_INSERT, m, rgb, byblock, depth, stack)
        if fake.verdict != "drawn":
            self.verdict(r, "DIMENSION: " + fake.verdict)


def edge_runs(ring, visible):
    """The visible edges of the closed polygon ring as open polylines. Edge k runs from
    ring[k] to ring[k + 1], and visible[k] says whether it is drawn."""
    n = len(ring)
    if all(visible):
        return [list(ring) + [ring[0]]]
    if not any(visible):
        return []
    start = visible.index(False) + 1
    runs, cur = [], None
    for j in range(n):
        k = (start + j) % n
        if visible[k]:
            if cur is None:
                cur = [ring[k]]
            cur.append(ring[(k + 1) % n])
        elif cur is not None:
            runs.append(cur)
            cur = None
    if cur is not None:
        runs.append(cur)
    return runs


def mtext_plain(s):
    """MTEXT with its inline codes removed and \\P as a line break."""
    out = []
    k = 0
    while k < len(s):
        ch = s[k]
        if ch == "\\" and k + 1 < len(s):
            nx = s[k + 1]
            if nx in "Pp":
                out.append("\n")
                k += 2
                continue
            if nx in "~":
                out.append(" ")
                k += 2
                continue
            if nx in "\\{}":
                out.append(nx)
                k += 2
                continue
            if nx in "LlOoKk":
                k += 2
                continue
            end = s.find(";", k)
            k = end + 1 if end >= 0 else len(s)
            continue
        if ch in "{}":
            k += 1
            continue
        out.append(ch)
        k += 1
    return "".join(out)


def hatch_rings(r):
    """The boundary paths of a HATCH as lists of OCS (x, y)."""
    codes = r.codes
    k = 0
    n = len(codes)
    while k < n and codes[k][0] != 91:
        k += 1
    if k == n:
        return []
    npaths = int(codes[k][1])
    k += 1
    rings = []

    def take(code):
        nonlocal k
        while k < n and codes[k][0] != code:
            k += 1
        if k == n:
            raise ValueError("group %d missing" % code)
        v = codes[k][1]
        k += 1
        return v

    try:
        for _ in range(npaths):
            flags = int(take(92))
            ring = []
            if flags & 2:
                has_bulge = int(take(72))
                closed = int(take(73))
                nv = int(take(93))
                pts, bul = [], []
                for _ in range(nv):
                    x = float(take(10))
                    y = float(take(20))
                    b = 0.0
                    if has_bulge and k < n and codes[k][0] == 42:
                        b = float(codes[k][1])
                        k += 1
                    pts.append((x, y, 0.0))
                    bul.append(b)
                ring = [(p[0], p[1]) for p in Walk._bulged(pts, bul, True)]
            else:
                ne = int(take(93))
                for _ in range(ne):
                    et = int(take(72))
                    if et == 1:
                        a = (float(take(10)), float(take(20)))
                        b = (float(take(11)), float(take(21)))
                        if not ring:
                            ring.append(a)
                        ring.append(b)
                    elif et == 2:
                        cx, cy, rad = float(take(10)), float(take(20)), float(take(40))
                        a0, a1, ccw = float(take(50)), float(take(51)), int(take(73))
                        if ccw:
                            pts = arc_pts(cx, cy, rad, a0, a1)
                        else:
                            pts = list(reversed(arc_pts(cx, cy, rad, 360 - a1, 360 - a0)))
                        ring.extend((p[0], p[1]) for p in pts)
                    elif et == 3:
                        c = (float(take(10)), float(take(20)), 0.0)
                        mj = (float(take(11)), float(take(21)), 0.0)
                        ratio = float(take(40))
                        a0, a1, ccw = float(take(50)), float(take(51)), int(take(73))
                        pts = ellipse_pts(c, mj, ratio, math.radians(a0), math.radians(a1),
                                          bool(ccw))
                        ring.extend((p[0], p[1]) for p in pts)
                    elif et == 4:
                        deg = int(take(94))
                        rational = int(take(73))
                        take(74)
                        nk = int(take(95))
                        nc = int(take(96))
                        knots = [float(take(40)) for _ in range(nk)]
                        ctrl, w = [], []
                        for _ in range(nc):
                            x = float(take(10))
                            y = float(take(20))
                            ctrl.append((x, y, 0.0))
                            if rational and k < n and codes[k][0] == 42:
                                w.append(float(codes[k][1]))
                                k += 1
                        if k < n and codes[k][0] == 97:      # fit data of this spline edge
                            nf = int(codes[k][1])
                            k += 1
                            for _ in range(nf):
                                take(11)
                                take(21)
                            for code in (12, 22, 13, 23):
                                if k < n and codes[k][0] == code:
                                    k += 1
                        ring.extend((p[0], p[1]) for p in deboor(deg, knots, ctrl, w))
                    else:
                        return []
            nsrc = int(take(97))
            for _ in range(nsrc):
                take(330)
            if len(ring) >= 2:
                rings.append(ring)
    except (ValueError, IndexError):
        return []
    return rings


# ---------------------------------------------------------------------------------- rasterising

# 5x7 glyphs, one string of 35 bits per character, row by row from the top.
FONT_ROWS = {
    "A": "01110 10001 10001 11111 10001 10001 10001", "B": "11110 10001 10001 11110 10001 10001 11110",
    "C": "01110 10001 10000 10000 10000 10001 01110", "D": "11110 10001 10001 10001 10001 10001 11110",
    "E": "11111 10000 10000 11110 10000 10000 11111", "F": "11111 10000 10000 11110 10000 10000 10000",
    "G": "01110 10001 10000 10111 10001 10001 01111", "H": "10001 10001 10001 11111 10001 10001 10001",
    "I": "01110 00100 00100 00100 00100 00100 01110", "J": "00111 00010 00010 00010 00010 10010 01100",
    "K": "10001 10010 10100 11000 10100 10010 10001", "L": "10000 10000 10000 10000 10000 10000 11111",
    "M": "10001 11011 10101 10101 10001 10001 10001", "N": "10001 10001 11001 10101 10011 10001 10001",
    "O": "01110 10001 10001 10001 10001 10001 01110", "P": "11110 10001 10001 11110 10000 10000 10000",
    "Q": "01110 10001 10001 10001 10101 10010 01101", "R": "11110 10001 10001 11110 10100 10010 10001",
    "S": "01111 10000 10000 01110 00001 00001 11110", "T": "11111 00100 00100 00100 00100 00100 00100",
    "U": "10001 10001 10001 10001 10001 10001 01110", "V": "10001 10001 10001 10001 10001 01010 00100",
    "W": "10001 10001 10001 10101 10101 10101 01010", "X": "10001 10001 01010 00100 01010 10001 10001",
    "Y": "10001 10001 01010 00100 00100 00100 00100", "Z": "11111 00001 00010 00100 01000 10000 11111",
    "0": "01110 10001 10011 10101 11001 10001 01110", "1": "00100 01100 00100 00100 00100 00100 01110",
    "2": "01110 10001 00001 00010 00100 01000 11111", "3": "11111 00010 00100 00010 00001 10001 01110",
    "4": "00010 00110 01010 10010 11111 00010 00010", "5": "11111 10000 11110 00001 00001 10001 01110",
    "6": "00110 01000 10000 11110 10001 10001 01110", "7": "11111 00001 00010 00100 01000 01000 01000",
    "8": "01110 10001 10001 01110 10001 10001 01110", "9": "01110 10001 10001 01111 00001 00010 01100",
    ":": "00000 01100 01100 00000 01100 01100 00000", ".": "00000 00000 00000 00000 00000 01100 01100",
    ",": "00000 00000 00000 00000 01100 00100 01000", "-": "00000 00000 00000 11111 00000 00000 00000",
    "(": "00010 00100 01000 01000 01000 00100 00010", ")": "01000 00100 00010 00010 00010 00100 01000",
    "/": "00001 00010 00010 00100 01000 01000 10000", "_": "00000 00000 00000 00000 00000 00000 11111",
    "=": "00000 00000 11111 00000 11111 00000 00000", "+": "00000 00100 00100 11111 00100 00100 00000",
    "%": "11000 11001 00010 00100 01000 10011 00011", "#": "01010 01010 11111 01010 11111 01010 01010",
    ";": "00000 01100 01100 00000 01100 00100 01000",
    "*": "00000 10101 01110 11111 01110 10101 00000", "'": "00100 00100 01000 00000 00000 00000 00000",
    " ": "00000 00000 00000 00000 00000 00000 00000", "?": "11111 10001 10001 10001 10001 10001 11111",
}
FONT = {ch: [[b == "1" for b in row] for row in rows.split()] for ch, rows in FONT_ROWS.items()}


def glyph(ch):
    return FONT.get(ch.upper(), FONT["?"])


class Canvas:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.px = bytearray(b"\xff" * (w * h * 3))

    def dot(self, x, y, rgb):
        if 0 <= x < self.w and 0 <= y < self.h:
            o = (y * self.w + x) * 3
            self.px[o:o + 3] = bytes(rgb)

    def seg(self, x0, y0, x1, y1, rgb):
        # Reversing a segment preserves its pixels. Choose its direction before clipping.
        if (y1, x1) < (y0, x0):
            x0, y0, x1, y1 = x1, y1, x0, y0
        # Liang-Barsky clip to the canvas, then Bresenham.
        dx, dy = x1 - x0, y1 - y0
        t0, t1 = 0.0, 1.0
        for p, q in ((-dx, x0), (dx, self.w - 1 - x0), (-dy, y0), (dy, self.h - 1 - y0)):
            if p == 0:
                if q < 0:
                    return
            else:
                t = q / p
                if p < 0:
                    if t > t1:
                        return
                    t0 = max(t0, t)
                else:
                    if t < t0:
                        return
                    t1 = min(t1, t)
        ax, ay = int(round(x0 + t0 * dx)), int(round(y0 + t0 * dy))
        bx, by = int(round(x0 + t1 * dx)), int(round(y0 + t1 * dy))
        ddx, ddy = abs(bx - ax), -abs(by - ay)
        sx, sy = (1 if ax < bx else -1), (1 if ay < by else -1)
        err = ddx + ddy
        c = bytes(rgb)
        w = self.w
        px = self.px
        while True:
            o = (ay * w + ax) * 3
            px[o:o + 3] = c
            if ax == bx and ay == by:
                break
            e2 = 2 * err
            if e2 >= ddy:
                err += ddy
                ax += sx
            if e2 <= ddx:
                err += ddx
                ay += sy

    def poly(self, rings, rgb):
        """Even-odd fill of rings given in pixel coordinates."""
        edges = []
        ymin, ymax = self.h, -1
        for ring in rings:
            for k in range(len(ring)):
                (xa, ya), (xb, yb) = ring[k], ring[(k + 1) % len(ring)]
                if ya == yb:
                    continue
                edges.append((xa, ya, xb, yb))
                ymin = min(ymin, ya, yb)
                ymax = max(ymax, ya, yb)
        if not edges:
            return
        c = bytes(rgb)
        y0 = max(0, int(math.floor(ymin)))
        y1 = min(self.h - 1, int(math.ceil(ymax)))
        for y in range(y0, y1 + 1):
            yc = y + 0.5
            xs = []
            for xa, ya, xb, yb in edges:
                if (ya <= yc < yb) or (yb <= yc < ya):
                    xs.append(xa + (yc - ya) * (xb - xa) / (yb - ya))
            xs.sort()
            for k in range(0, len(xs) - 1, 2):
                a = max(0, int(math.ceil(xs[k] - 0.5)))
                b = min(self.w - 1, int(math.floor(xs[k + 1] - 0.5)))
                if b >= a:
                    o = (y * self.w + a) * 3
                    self.px[o:o + 3 * (b - a + 1)] = c * (b - a + 1)

    def label(self, x, y, s, rgb=(0, 0, 0), k=1):
        """Legend text in the 5x7 font, k pixels a font cell."""
        for ch in s:
            g = glyph(ch)
            for ry in range(7):
                for rx in range(5):
                    if g[ry][rx]:
                        for a in range(k):
                            for b in range(k):
                                self.dot(x + rx * k + a, y + ry * k + b, rgb)
            x += 6 * k

    def ink(self, y0=0, y1=None):
        y1 = self.h if y1 is None else y1
        white = b"\xff\xff\xff"
        n = 0
        px = self.px
        for o in range(y0 * self.w * 3, y1 * self.w * 3, 3):
            if px[o:o + 3] != white:
                n += 1
        return n

    def png(self, path):
        raw = bytearray()
        row = self.w * 3
        for y in range(self.h):
            raw.append(0)
            raw.extend(self.px[y * row:(y + 1) * row])

        def chunk(tag, data):
            return (struct.pack(">I", len(data)) + tag + data +
                    struct.pack(">I", zlib.crc32(tag + data) & 0xffffffff))
        with open(path, "wb") as fh:
            fh.write(b"\x89PNG\r\n\x1a\n")
            fh.write(chunk(b"IHDR", struct.pack(">IIBBBBB", self.w, self.h, 8, 2, 0, 0, 0)))
            fh.write(chunk(b"IDAT", zlib.compress(bytes(raw), 6)))
            fh.write(chunk(b"IEND", b""))


def count(items):
    """The number of primitives in the display list, counting each ref's items."""
    return sum(it[3] if it[0] == "ref" else 1 for it in items)


def expand(items, m=None):
    """The display list with each ("ref", items, matrix) replaced by its items through matrix."""
    for it in items:
        kind = it[0]
        if kind == "ref":
            yield from expand(it[1], it[2] if m is None else mul(m, it[2]))
        elif m is None:
            yield it
        elif kind == "line":
            yield ("line", [apply(m, p) for p in it[1]], it[2])
        elif kind == "fill":
            yield ("fill", [[apply(m, p) for p in ring] for ring in it[1]], it[2])
        elif kind == "mask":
            yield ("mask", [[apply(m, p) for p in ring] for ring in it[1]])
        elif kind == "text":
            _, s, o, xa, ya, rgb = it
            yield ("text", s, apply(m, o), turn(m, xa), turn(m, ya), rgb)


def bbox(items):
    lo, hi = [math.inf, math.inf], [-math.inf, -math.inf]

    def add(x, y):
        if math.isfinite(x) and math.isfinite(y):
            lo[0], lo[1] = min(lo[0], x), min(lo[1], y)
            hi[0], hi[1] = max(hi[0], x), max(hi[1], y)

    for it in expand(items):
        if it[0] == "line":
            for p in it[1]:
                add(p[0], p[1])
        elif it[0] == "fill":
            for ring in it[1]:
                for p in ring:
                    add(p[0], p[1])
        elif it[0] == "text":
            _, s, o, xa, ya, _ = it
            n = max(1, len(s))
            for a, b in ((0, 0), (n, 0), (0, 1), (n, 1)):
                add(o[0] + xa[0] * a + ya[0] * b, o[1] + xa[1] * a + ya[1] * b)
    if lo[0] == math.inf:
        return None
    return (lo[0], lo[1], hi[0], hi[1])


def fit(window, size):
    x0, y0, x1, y1 = window
    span = max(x1 - x0, y1 - y0) or 1.0
    margin = 8
    s = (size - 2 * margin) / span
    w = max(16, int(math.ceil((x1 - x0) * s)) + 2 * margin)
    h = max(16, int(math.ceil((y1 - y0) * s)) + 2 * margin)
    return x0, y0, s, margin, w, h


def draw(items, window, size):
    """Rasterise the display list into a size-pixel canvas fitted to window."""
    x0, y0, s, margin, w, h = fit(window, size)
    cv = Canvas(w, h)

    def tp(p):
        return ((p[0] - x0) * s + margin, h - ((p[1] - y0) * s + margin))

    for it in expand(items):
        kind = it[0]
        if kind == "line":
            pts = [tp(p) for p in it[1]]
            if len(pts) == 1:
                pts = pts * 2
            for k in range(len(pts) - 1):
                cv.seg(pts[k][0], pts[k][1], pts[k + 1][0], pts[k + 1][1], it[2])
        elif kind in ("fill", "mask"):
            rings = [[tp(p) for p in ring] for ring in it[1]]
            rgb = it[2] if kind == "fill" else (255, 255, 255)
            cv.poly(rings, rgb)
            if kind == "fill":                       # a fill thinner than a pixel stays visible
                for ring in rings:
                    for k in range(len(ring)):
                        a, b = ring[k], ring[(k + 1) % len(ring)]
                        cv.seg(a[0], a[1], b[0], b[1], rgb)
        elif kind == "text":
            _, txt, o, xa, ya, rgb = it
            o = tp(o)
            xa = (xa[0] * s, -xa[1] * s)
            ya = (ya[0] * s, -ya[1] * s)
            hpx = math.hypot(*ya)
            if hpx < 4:
                n = max(1, len(txt.rstrip()))
                cv.seg(o[0], o[1], o[0] + xa[0] * n * 5 / 6, o[1] + xa[1] * n * 5 / 6, rgb)
                continue
            for ci, ch in enumerate(txt):
                g = glyph(ch)
                for ry in range(7):
                    for rx in range(5):
                        if not g[ry][rx]:
                            continue
                        # cell (rx, ry) of 6 x 7 per character, row 0 at the top of the height
                        fx, fy = (ci + rx / 6.0), (6 - ry) / 7.0
                        cx = o[0] + xa[0] * fx + ya[0] * fy
                        cy = o[1] + xa[1] * fx + ya[1] * fy
                        dxv = (xa[0] / 6.0, xa[1] / 6.0)
                        dyv = (ya[0] / 7.0, ya[1] / 7.0)
                        cv.poly([[(cx, cy), (cx + dxv[0], cy + dxv[1]),
                                  (cx + dxv[0] + dyv[0], cy + dxv[1] + dyv[1]),
                                  (cx + dyv[0], cy + dyv[1])]], rgb)
    return cv


sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "lib", "raster"))
import raster_build  # noqa: E402


def raster_tool():
    """The built raster helper, or None."""
    if os.environ.get("RENDER_DXF_PYTHON"):
        return None
    return raster_build.build("exe")


def _ring(buf, pts):
    flat = array("d", [c for p in pts for c in p])
    if len(flat) != 3 * len(pts):
        raise ValueError("a point without 3 coordinates")
    buf += struct.pack("<I", len(pts))
    buf += flat.tobytes()


def _rgb(rgb):
    if len(rgb) != 3:
        raise ValueError("a colour without 3 components")
    return bytes(rgb)


def raster_list(items, path):
    """Write the display list in the format that tools/lib/raster/raster.zig reads."""
    blocks, index = [items], {id(items): 0}
    for b in blocks:
        for it in b:
            if it[0] == "ref" and id(it[1]) not in index:
                index[id(it[1])] = len(blocks)
                blocks.append(it[1])
    glyphs = {}
    offsets = []
    with open(path, "wb") as fh:
        fh.write(b"RST1" + struct.pack("<I", len(blocks)) + bytes(8 * len(blocks)))
        buf = bytearray()
        for b in blocks:
            offsets.append(fh.tell() + len(buf))
            buf += struct.pack("<I", len(b))
            for it in b:
                kind = it[0]
                if kind == "line":
                    buf += b"\x01" + _rgb(it[2])
                    _ring(buf, it[1])
                elif kind in ("fill", "mask"):
                    buf += b"\x02" + _rgb(it[2]) if kind == "fill" else b"\x03"
                    buf += struct.pack("<I", len(it[1]))
                    for ring in it[1]:
                        _ring(buf, ring)
                elif kind == "text":
                    _, txt, o, xa, ya, rgb = it
                    buf += b"\x04" + _rgb(rgb)
                    buf += struct.pack("<II9d", len(txt), len(txt.rstrip()), *o, *xa, *ya)
                    for ch in txt:
                        g = glyphs.get(ch)
                        if g is None:
                            rows = glyph(ch)
                            g = glyphs[ch] = bytes(sum(16 >> rx for rx in range(5) if rows[ry][rx])
                                                   for ry in range(7))
                        buf += g
                elif kind == "ref":
                    m = it[2]
                    buf += b"\x05" + struct.pack("<I12d", index[id(it[1])], *m[0], *m[1], *m[2])
                else:
                    raise ValueError("display list item %r" % (kind,))
                if len(buf) > 1 << 22:
                    fh.write(buf)
                    buf.clear()
        fh.write(buf)
        fh.seek(8)
        fh.write(struct.pack("<%dQ" % len(offsets), *offsets))


class Raster:
    """bbox() and draw() of one display list through the raster helper. After the helper refuses
    the list, exe is None and both methods run the Python function."""

    def __init__(self, exe, items, scratch, name):
        self.exe, self.items = exe, items
        if not exe:
            return
        self.path = os.path.join(scratch, name)
        self.out = self.path + ".out"
        try:
            raster_list(items, self.path)
        except (ValueError, TypeError, OverflowError, struct.error) as e:
            print("render-dxf: the raster helper cannot take this list (%s), drawing in Python" % e,
                  file=sys.stderr)
            self.exe = None

    def run(self, *args):
        if not self.exe:
            return None
        r = subprocess.run([self.exe, args[0], self.path, self.out] + [str(a) for a in args[1:]],
                           stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, check=False)
        if r.returncode != 0:
            print("render-dxf: the raster helper exit %d (%s), drawing in Python"
                  % (r.returncode, r.stderr.decode(errors="replace").strip()), file=sys.stderr)
            self.exe = None
            return None
        with open(self.out, "rb") as fh:
            data = fh.read()
        os.remove(self.out)
        return data

    def bbox(self):
        data = self.run("bbox")
        if data is None or len(data) != 33:
            return bbox(self.items)
        if data[0] == 0:
            return None
        return struct.unpack("<4d", data[1:])

    def draw(self, window, size):
        x0, y0, s, margin, w, h = fit(window, size)
        bits = struct.unpack("<3Q", struct.pack("<3d", x0, y0, s))
        data = self.run("draw", *bits, w, h, margin)
        if data is None or len(data) != w * h * 3:
            return draw(self.items, window, size)
        cv = Canvas(0, 0)
        cv.w, cv.h, cv.px = w, h, bytearray(data)
        return cv


# -------------------------------------------------------------------------------- accounting

def tally(dxf):
    """-> (rows, unaccounted). rows: type -> [records, drawn, part, Counter(reason)]."""
    rows = OrderedDict()
    unaccounted = 0
    for r in dxf.records:
        row = rows.setdefault(r.type, [0, 0, 0, Counter()])
        row[0] += 1
        if r.verdict == "drawn":
            row[1] += 1
        elif r.verdict == "part":
            row[2] += 1
        elif r.verdict is None:
            row[3]["UNACCOUNTED: no handler for this type"] += 1
            unaccounted += 1
        else:
            row[3][r.verdict] += 1
    return rows, unaccounted


def print_tally(dxf, walk, rows, unaccounted, out=None):
    out = out or sys.stdout
    print("render: %s" % dxf.path, file=out)
    print("  records %d   blocks %d   primitives %d" % (
        len(dxf.records), len(dxf.blocks), count(walk.items)), file=out)
    for t, (n, dr, pa, why) in sorted(rows.items()):
        print("  type %-12s records %6d  drawn %6d  part %6d  not-drawn %6d" % (
            t, n, dr, pa, sum(why.values())), file=out)
    for t, (n, dr, pa, why) in sorted(rows.items()):
        for reason, c in sorted(why.items()):
            print("  not-drawn %-12s %6d  %s" % (t, c, reason), file=out)
    if dxf.sortents:
        print("  sortentstable %d: not read, so overlaps are painted in file order"
              % dxf.sortents, file=out)
    print("  unaccounted %d" % unaccounted, file=out)


def colour_difference(a, b):
    """Return an RGB difference image and pixel count for equal-sized canvases."""
    if (a.w, a.h) != (b.w, b.h):
        raise ValueError("RGB comparison needs equal canvas dimensions")
    out = Canvas(a.w, a.h)
    out.px[:] = a.px
    count = 0
    for i in range(0, len(a.px), 3):
        if a.px[i:i + 3] != b.px[i:i + 3]:
            out.px[i:i + 3] = b"\xff\x00\xff"
            count += 1
    return out, count

def legend_lines(dxf, rows, unaccounted):
    out = ["%s  records %d  drawn %d" % (os.path.basename(dxf.path), len(dxf.records),
                                         sum(v[1] for v in rows.values()))]
    for t, (n, dr, pa, why) in sorted(rows.items()):
        if why:
            out.append("NOT DRAWN %s %d: %s" % (t, sum(why.values()),
                                                "; ".join(sorted(why))[:150]))
    if dxf.sortents:
        out.append("SORTENTSTABLE %d not read: overlaps painted in file order" % dxf.sortents)
    if unaccounted:
        out.append("UNACCOUNTED %d" % unaccounted)
    return out


def with_legend(cv, lines):
    """A copy of the canvas with the legend band below it."""
    lh = 10
    w = max(cv.w, 6 * max(len(t) for t in lines) + 8)
    band = 4 + lh * len(lines)
    out = Canvas(w, cv.h + band)
    for y in range(cv.h):
        out.px[y * w * 3:y * w * 3 + cv.w * 3] = cv.px[y * cv.w * 3:(y + 1) * cv.w * 3]
    for x in range(w):
        out.dot(x, cv.h, (0, 0, 0))
    for k, t in enumerate(lines):
        rgb = (180, 0, 0) if t.startswith(("NOT", "UNACC")) else (0, 0, 0)
        out.label(4, cv.h + 3 + k * lh, t, rgb)
    return out


# --------------------------------------------------------------------------------------- main

def load(path):
    if path.lower().endswith(".dwg"):
        return Dxf(dwg_to_dxf(path))
    return Dxf(path)


def dwg_to_dxf(path):
    """Convert with ODA into a scratch directory this function makes. ODA skips a symlinked
    input, so the DWG is copied in. The DXF is kept beside the scratch file for the caller."""
    if not os.path.exists(ODA):
        raise SystemExit("render-dxf: %s is a DWG and ODA is not at %s" % (path, ODA))
    src = tempfile.mkdtemp(prefix="render-dwg-in-")
    dst = tempfile.mkdtemp(prefix="render-dwg-out-")
    shutil.copyfile(path, os.path.join(src, "ref.dwg"))
    oda.run([src, dst, "ACAD2018", "DXF", "0", "1", "ref.dwg"],
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=False)
    os.remove(os.path.join(src, "ref.dwg"))
    os.rmdir(src)
    out = os.path.join(dst, "ref.dxf")
    if not os.path.exists(out):
        raise SystemExit("render-dxf: ODA wrote no DXF for %s" % path)
    return out


def header_extent(path):
    """$EXTMIN and $EXTMAX x and y of a DXF header, or None."""
    lines = []
    with open(path, encoding="utf-8", errors="replace") as f:
        for line in f:
            lines.append(line.strip())
            # The header is the first section.
            if lines[-1] == "ENDSEC":
                break
    got = {}
    for k in range(len(lines) - 5):
        if lines[k] == "9" and lines[k + 1] in ("$EXTMIN", "$EXTMAX") and lines[k + 2] == "10" and lines[k + 4] == "20":
            got[lines[k + 1]] = (float(lines[k + 3]), float(lines[k + 5]))
    if len(got) != 2:
        return None
    return got["$EXTMIN"] + got["$EXTMAX"]


def extent_why(path):
    """Which top-level model-space record reaches each edge of the drawing, layer state included.

    Each record is walked on its own with the layer filter off, because the header extent can count records
    on a layer that is off. Text boxes are this file's estimate (characters times height), and an ACIS body
    has no outline here, so neither sets an edge exactly; both are flagged."""
    dxf = load(path)
    ms = [r for r in dxf.entities if r.get(67) != "1"]
    for name in dxf.blocks:
        if name.lower() == "*model_space":
            ms.extend(dxf.blocks[name]["ents"])
    boxes, acis, blank = [], 0, Counter()
    for r in ms:
        if r.type in ACIS:
            acis += 1
            continue
        w = Walk(dxf)
        w.hidden = lambda rec, in_block: "invisible" if rec.get(60) == "1" else None
        w.entity(r, IDENT, None, 0, ())
        b = bbox(w.items)
        if b is None:
            blank[r.type] += 1
            continue
        texts = any(it[0] == "text" for it in expand(w.items))
        layer = r.get(8, "0")
        info = dxf.layers.get(layer)
        state = "on" if info is None or info[1] else "off or frozen"
        boxes.append((b, r, layer, state, texts))
    head = header_extent(path)
    print("extent-why %s" % os.path.basename(path))
    print("  header   %s" % (",".join("%.3f" % v for v in head) if head else "-"))
    print("  model-space records %d" % len(ms))
    if blank:
        print("  no outline here: %s" % ", ".join("%s %d" % kv for kv in sorted(blank.items())))
    if not boxes:
        print("  no record with an outline (%d ACIS bodies)" % acis)
        return 0
    on = [x for x in boxes if x[3] == "on"]
    for label, src in (("all", boxes), ("on", on)):
        if src:
            u = (min(x[0][0] for x in src), min(x[0][1] for x in src), max(x[0][2] for x in src), max(x[0][3] for x in src))
            print("  records  %-3s %s" % (label, ",".join("%.3f" % v for v in u)))
    for i, edge in enumerate(("xmin", "ymin", "xmax", "ymax")):
        pick = (min if i < 2 else max)(boxes, key=lambda x: x[0][i])
        b, r, layer, state, texts = pick
        delta = "" if head is None else " (header %.3f, %+.3f)" % (head[i], b[i] - head[i])
        flag = ", text box estimated" if texts else ""
        print("  %s %.3f%s  %s handle %s layer %s (%s%s)" % (edge, b[i], delta, r.type, r.get(5, "-"), layer, state, flag))
    if acis:
        print("  %d ACIS bodies not measured (no outline in the record)" % acis)
    return 0


def render_one(path):
    dxf = load(path)
    walk = Walk(dxf)
    walk.run()
    rows, unaccounted = tally(dxf)
    return dxf, walk, rows, unaccounted


def parse_window(s):
    v = [float(t) for t in s.split(",")]
    if len(v) != 4 or v[2] <= v[0] or v[3] <= v[1]:
        raise SystemExit("render-dxf: --window wants X0,Y0,X1,Y1 with X1 > X0 and Y1 > Y0")
    return tuple(v)


def fmt_box(b):
    if b is None:
        return "none"
    return "x %.6g..%.6g  y %.6g..%.6g  (%.6g x %.6g)" % (b[0], b[2], b[1], b[3],
                                                          b[2] - b[0], b[3] - b[1])


def main(argv):
    args = list(argv)
    size, window, ref, tally_only = 1024, None, None, False
    pos = []
    k = 0
    while k < len(args):
        a = args[k]
        if a == "--size" and k + 1 < len(args):
            size = int(args[k + 1])
            k += 2
        elif a == "--window" and k + 1 < len(args):
            window = parse_window(args[k + 1])
            k += 2
        elif a == "--compare" and k + 1 < len(args):
            ref = args[k + 1]
            k += 2
        elif a == "--tally-only":
            tally_only = True
            k += 1
        elif a == "--extent-why":
            if len(args) != 2 or k != 1 or not os.path.isfile(args[0]):
                print(__doc__, file=sys.stderr)
                return 2
            return extent_why(args[0])
        elif a.startswith("-"):
            print("render-dxf: unknown option %s" % a, file=sys.stderr)
            return 2
        else:
            pos.append(a)
            k += 1
    if len(pos) != (1 if tally_only else 2) or size < 64:
        print(__doc__, file=sys.stderr)
        return 2
    if not os.path.isfile(pos[0]):
        print("render-dxf: no file %s" % pos[0], file=sys.stderr)
        return 2

    dxf, walk, rows, unaccounted = render_one(pos[0])
    print_tally(dxf, walk, rows, unaccounted)
    if tally_only:
        return 1 if unaccounted else 0

    rdxf = rwalk = None
    if ref:
        rdxf, rwalk, rrows, runacc = render_one(ref)
        print()
        print_tally(rdxf, rwalk, rrows, runacc)
    exe = raster_tool()
    scratch = tempfile.mkdtemp(prefix="render-raster-", dir=os.path.dirname(exe)) if exe else None
    try:
        fast = Raster(exe, walk.items, scratch, "ours")
        rfast = Raster(exe, rwalk.items, scratch, "ref") if rwalk else None
        box = fast.bbox()
        rbox = rfast.bbox() if rwalk else None
        if window is None:
            boxes = [b for b in (box, rbox) if b]
            if boxes:
                window = (min(b[0] for b in boxes), min(b[1] for b in boxes),
                          max(b[2] for b in boxes), max(b[3] for b in boxes))
            else:
                window = (0.0, 0.0, 1.0, 1.0)
        cv = fast.draw(window, size)
        ink = cv.ink()
        with_legend(cv, legend_lines(dxf, rows, unaccounted)).png(pos[1])
        print()
        print("image %s  %dx%d drawing area, window %s" % (pos[1], cv.w, cv.h, fmt_box(window)))
        print("  ours  bbox %s" % fmt_box(box))
        print("  ours  ink %d px  (%.4f of %d)" % (ink, ink / (cv.w * cv.h), cv.w * cv.h))
        if rwalk:
            rcv = rfast.draw(window, size)
            rink = rcv.ink()
            stem = pos[1][:-4] if pos[1].lower().endswith(".png") else pos[1]
            with_legend(rcv, legend_lines(rdxf, rrows, runacc)).png(stem + "-ref.png")
            diff = Canvas(cv.w, cv.h)
            only_o = only_r = both = 0
            white = b"\xff\xff\xff"
            for o in range(0, cv.w * cv.h * 3, 3):
                a = cv.px[o:o + 3] != white
                b = rcv.px[o:o + 3] != white
                if a and b:
                    diff.px[o:o + 3] = b"\x00\x00\x00"
                    both += 1
                elif a:
                    diff.px[o:o + 3] = b"\xdd\x00\x00"
                    only_o += 1
                elif b:
                    diff.px[o:o + 3] = b"\x00\x00\xdd"
                    only_r += 1
            diff.png(stem + "-diff.png")
            print("  ref   bbox %s" % fmt_box(rbox))
            print("  ref   ink %d px  (%.4f of %d)" % (rink, rink / (cv.w * cv.h), cv.w * cv.h))
            print("  ink in both %d px, only ours %d px, only ref %d px" % (both, only_o, only_r))
            rgb_diff, rgb_count = colour_difference(cv, rcv)
            rgb_diff.png(stem + "-rgb-diff.png")
            print("  RGB differing pixels %d" % rgb_count)
            print("  primitives drawn per type, counting every INSERT expansion (ours / ref):")
            for t in sorted(set(walk.family) | set(rwalk.family)):
                a, b = walk.family.get(t, 0), rwalk.family.get(t, 0)
                print("    %-12s %7d %7d%s" % (t, a, b, "" if a == b else "   differs by %+d" % (a - b)))
            print("  images %s  %s-ref.png  %s-diff.png" % (pos[1], stem, stem))
            if runacc:
                print("render-dxf: the reference has %d unaccounted records" % runacc, file=sys.stderr)
    finally:
        if scratch:
            for name in os.listdir(scratch):
                os.remove(os.path.join(scratch, name))
            os.rmdir(scratch)
    return 1 if unaccounted else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
