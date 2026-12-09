#!/usr/bin/env python3
"""Compare a `vwx-export dxf` export against a reference DXF, entity by entity.

Usage: compare.py [--div N] [--arc-tol T] OURS.dxf REF.dwg|REF.json|REF.dxf

The comparison is on geometry, not on counts. Two drawings can hold the same
number of polylines and share none of them, so a count is not evidence. A match
is an exact vertex set with the same closed flag, at `--div` on our side, in
either direction and from any start vertex of a closed polyline. A DXF
polyline's direction and start carry no meaning.

Coordinates are compared after rounding to 6 decimals of the unit in use. The
stream stores millimetres; the reference ships metres, but the divisor is
derived rather than demanded - see `main`.

**Model space and block contents are counted separately, and that separation is
the point of this file.** A block definition's contents are not drawing
entities: DXF convention puts them on layer 0 so they inherit the layer of
whoever INSERTs them. Reading the whole file as one list of entities therefore
reports a drawing layer called "0" that does not exist, holding every block in
the document, and compares it against the reference's block contents plus
whatever the reference genuinely drew on a layer named 0. That comparison is
meaningless in both directions, and it misleads in a specific way: the "0" row
dominates the per-layer table, so a real surplus on a real layer hides behind a
phantom layer made of other people's symbol geometry.
"""

import argparse
import collections
import functools
import math
import os
import re
import sys

@functools.cache
def pairs(path):
    lines = open(path, errors="replace", encoding="utf-8").read().split("\n")
    out = []
    i = 0
    while i + 1 < len(lines):
        try:
            code = int(lines[i].strip())
        except ValueError:
            i += 1
            continue
        out.append((code, lines[i + 1].rstrip("\r")))
        i += 2
    return out


@functools.cache
def entities(path, where="model"):
    """Every DXF record in one scope, as `{"t": name, "g": {code: [values]}}`.

    `where` is "model" for the ENTITIES section or "blocks" for the BLOCKS
    section. It defaults to "model" because that is the scope that means "the
    drawing"; callers that want block contents have to say so.
    """
    want = "ENTITIES" if where == "model" else "BLOCKS"
    out = []
    cur = None
    section = None
    p = pairs(path)
    for i, (code, val) in enumerate(p):
        if code == 0 and val == "SECTION":
            section = p[i + 1][1] if i + 1 < len(p) else None
            continue
        if code == 0 and val == "ENDSEC":
            section = None
            continue
        if code == 0:
            if cur is not None:
                out.append(cur)
            cur = {"t": val, "g": {}, "s": section, "pairs": []}
        elif cur is not None:
            cur["g"].setdefault(code, []).append(val)
            cur["pairs"].append((code, val))
    if cur is not None:
        out.append(cur)
    return [e for e in out if e["s"] == want]


def header(path):
    hdr = {}
    inside = False
    p = pairs(path)
    for i, (code, val) in enumerate(p):
        if code == 0 and val == "SECTION":
            inside = i + 1 < len(p) and p[i + 1][1] == "HEADER"
            continue
        if code == 0 and val == "ENDSEC":
            inside = False
        if inside and code == 9 and i + 1 < len(p):
            hdr[val] = p[i + 1][1]
    return hdr


def fl(g, code, default="0"):
    return float(g.get(code, [default])[0])


def lwpolyline_bulges(pairs, n):
    """The bulge of each LWPOLYLINE vertex, 0 where the record omits group 42.

    Group 42 is optional per vertex, so it is placed by the group 10 it follows.
    Reading the 42 values as a list of their own shifts every bulge after the
    first omitted one onto the wrong segment.
    """
    bs, i = [0.0] * n, -1
    for code, val in pairs:
        if code == 10:
            i += 1
        elif code == 42 and 0 <= i < n:
            bs[i] = float(val)
    return bs


def polylines(path, where="model"):
    """`{"layer", "closed", "vs", "bs", "ocs", "elev", "n"}` for every POLYLINE and LWPOLYLINE.

    `ocs` holds the vertices as the record stores them, in the object
    coordinate system of the extrusion `n` at elevation `elev`. `vs` holds
    them in world coordinates, which is what a match compares. `bs[i]` is the
    bulge of the segment that starts at vertex i. A 3D POLYLINE or a mesh
    (group 70 bit 8, 16 or 64) stores world coordinates and is read in XY.
    """
    out = []
    pend = None
    for e in entities(path, where):
        t, g = e["t"], e["g"]
        if t == "POLYLINE":
            flag = int(g.get(70, ["0"])[0] or 0)
            flat = not flag & (8 | 16 | 64)
            pend = {
                "layer": g.get(8, ["0"])[0],
                "closed": bool(flag & 1),
                "ocs": [],
                "bs": [],
                "elev": fl(g, 30) if flat else 0.0,
                "n": extrusion(g) if flat else (0.0, 0.0, 1.0),
            }
        elif t == "VERTEX" and pend is not None:
            pend["ocs"].append((fl(g, 10), fl(g, 20)))
            pend["bs"].append(fl(g, 42))
        elif t == "SEQEND" and pend is not None:
            out.append(pend)
            pend = None
        elif t == "LWPOLYLINE":
            vs = list(zip([float(v) for v in g.get(10, [])],
                          [float(v) for v in g.get(20, [])]))
            out.append(
                {
                    "layer": g.get(8, ["0"])[0],
                    "closed": bool(int(g.get(70, ["0"])[0] or 0) & 1),
                    "ocs": vs,
                    "bs": lwpolyline_bulges(e["pairs"], len(vs)),
                    "elev": fl(g, 38),
                    "n": extrusion(g),
                }
            )
    if pend and pend["ocs"]:
        out.append(pend)
    return [with_wcs(p) for p in out if len(p["ocs"]) >= 2]


def extrusion(g):
    return (fl(g, 210), fl(g, 220), fl(g, 230, "1"))


def with_wcs(p):
    """`p` with `vs`, its vertices in world coordinates."""
    return dict(p, vs=[wcs((x, y, p["elev"]), p["n"]) for x, y in p["ocs"]])


def _cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def _unit(a):
    n = math.sqrt(sum(c * c for c in a)) or 1.0
    return tuple(c / n for c in a)


@functools.cache
def ocs_axes(n):
    """The world directions of an extrusion's OCS X and Y axes, by DXF's arbitrary-axis rule.

    The rule takes Wy x N as the X axis when N lies within 1/64 of the world Z
    axis, and Wz x N otherwise. Y is N x X. For N = (0, 0, -1) this gives
    X = (-1, 0, 0) and Y = (0, 1, 0), so the OCS is the world mirrored in X.
    """
    n = _unit(n)
    if abs(n[0]) < 1.0 / 64 and abs(n[1]) < 1.0 / 64:
        ax = _unit(_cross((0.0, 1.0, 0.0), n))
    else:
        ax = _unit(_cross((0.0, 0.0, 1.0), n))
    return ax, _unit(_cross(n, ax)), n


def wcs(p, n):
    """An OCS point `(x, y, z)` in world coordinates.

    An entity whose extrusion is the world Z axis, either way up, lies in a
    plane parallel to XY. It comes back as `(x, y)`, and its elevation is
    dropped. The polyline match has always compared XY alone. Any other
    extrusion gives `(x, y, z)`, and a 2D point never equals a 3D one.

    With N = (0, 0, 1) the stored (x, y) is returned as it is. The sum
    x + 0 y + 0 z turns -0.0 into 0.0, and the geometry digest prints the
    sign of zero.
    """
    if tuple(n) == (0.0, 0.0, 1.0):
        return (p[0], p[1])
    ax, ay, nz = ocs_axes(tuple(float(c) for c in n))
    w = tuple(p[0] * ax[i] + p[1] * ay[i] + p[2] * nz[i] for i in range(3))
    if abs(nz[0]) < 1e-12 and abs(nz[1]) < 1e-12:
        return (w[0], w[1])
    return w


def scale_pts(pts, div):
    return [tuple(c / div for c in q) for q in pts]


def lines(path, where="model"):
    out = []
    for e in entities(path, where):
        if e["t"] != "LINE":
            continue
        g = e["g"]
        out.append(
            (
                g.get(8, ["0"])[0],
                (fl(g, 10), fl(g, 20)),
                (fl(g, 11), fl(g, 21)),
            )
        )
    return out


def texts(path, where="model"):
    """`{"layer", "text", "at", "h", "rect_w", "rot"}` per MTEXT and TEXT."""
    out = []
    for e in entities(path, where):
        if e["t"] not in ("MTEXT", "TEXT"):
            continue
        g = e["g"]
        # Group 50 is the angle a reader expects, but LibreDWG's `dxf2dwg` refuses a
        # file that carries it on MTEXT, so the exporter writes the direction vector
        # in 11/21 instead - which is how the reference DWG stores the angle too.
        # Both readings are accepted here so a reference converted to DXF still works.
        rot = fl(g, 50)
        if 11 in g and 21 in g and (fl(g, 11) or fl(g, 21)):
            rot = math.degrees(math.atan2(fl(g, 21), fl(g, 11)))
        out.append({"layer": g.get(8, ["0"])[0],
                    "text": g.get(1, [""])[0],
                    "at": (fl(g, 10), fl(g, 20), fl(g, 30)),
                    "h": fl(g, 40),
                    # The reference rectangle width, exposed because LibreDWG's
                    # `dxf2dwg` stores group 40 in that field instead of the text
                    # height and hands it back as group 41.
                    "rect_w": fl(g, 41),
                    "rot": rot})
    return out


def inserts(path, where="model"):
    out = []
    for e in entities(path, where):
        if e["t"] != "INSERT":
            continue
        g = e["g"]
        out.append(
            (
                g.get(8, ["0"])[0],
                g.get(2, [""])[0],
                (fl(g, 10), fl(g, 20)),
                fl(g, 50),
                fl(g, 41, "1"),
                fl(g, 42, "1"),
            )
        )
    return out


def attrib_groups(path, where="model", places=3):
    """The `ATTRIB`s of one scope, grouped by the instance that carries them.

    Grouped and in order, not flattened. An instance's attributes are a sequence:
    its first record's fields first, and an override takes the place of the
    record it overrides. Flattening to a set of (tag, value) pairs loses exactly
    that, and it is the mistake this reader exists to be able to see - reading
    the overriding records in stream order instead of substituting them into the
    definition's order reproduces every pair and only moves them between
    instances, so a set comparison cannot tell the two apart.

    The insertion point is rounded to `places` decimals. A reference is read at 6,
    as dwgref reads a DWG, because `attrib_key` scales it by the divisor before
    it rounds to 3.
    """
    out = []
    owner, acc = None, []
    for e in entities(path, where):
        t, g = e["t"], e["g"]
        if t in ("INSERT", "BLOCK"):
            if acc:
                out.append((owner, acc))
            acc = []
            # What the instance is, which layer draws it and where it sits, as a key
            # the reference side can also produce. The placement alone collides: a document
            # can draw the same block at one point on two layers, and their
            # attributes then merged into a single 128-attribute list that matched
            # nothing and read as an exporter writing half the attributes.
            owner = (g.get(2, [""])[0], g.get(8, ["0"])[0],
                     round(fl(g, 10), places), round(fl(g, 20), places))
        elif t == "ATTRIB" and owner is not None:
            acc.append((g.get(2, [""])[0], g.get(1, [""])[0]))
    if acc:
        out.append((owner, acc))
    return out


def blocks(path):
    """The block names defined in the file, in order, including `*Model_Space`."""
    return [g.get(2, [""])[0] for t, g in
            ((e["t"], e["g"]) for e in entities(path, "blocks"))
            if t == "BLOCK"]


def bulge_arc(p0, p1, b):
    """The arc a bulge draws from `p0` to `p1`, as (start, midpoint, end).

    A bulge is tan(sweep / 4), positive counter-clockwise. The midpoint sits
    `b * chord / 2` from the chord's centre, to the right of the direction of
    travel, and it is what tells an arc from its complement through the same
    two endpoints.
    """
    dx, dy = p1[0] - p0[0], p1[1] - p0[1]
    s = b / 2.0
    return (p0, ((p0[0] + p1[0]) / 2.0 + s * dy, (p0[1] + p1[1]) / 2.0 - s * dx), p1)


def circle_halves(c, r, n):
    """A circle as two arcs, from OCS angle 0 to pi and from pi to 2 pi.

    A pair of arcs or of bulges that splits the circle at those angles matches
    it. A circle split at any other angle does not.
    """
    return [centre_arc(c, r, 0.0, math.pi, n), centre_arc(c, r, math.pi, 2 * math.pi, n)]


def centre_arc(c, r, a0, a1, n=(0.0, 0.0, 1.0)):
    """(start, midpoint, end) in world coordinates of a counter-clockwise arc.

    `c` is the centre in the OCS of extrusion `n`, with its elevation as the
    third coordinate. The angles are in radians, counter-clockwise about `n`.
    """
    if a1 < a0:
        a1 += 2 * math.pi
    am = (a0 + a1) / 2.0
    z = c[2] if len(c) > 2 else 0.0
    return tuple(wcs((c[0] + r * math.cos(a), c[1] + r * math.sin(a), z), n)
                 for a in (a0, am, a1))


def polyline_arcs(p):
    """The arcs of one polyline's bulged segments, as `bulge_arc` triples."""
    vs, bs = p["ocs"], p.get("bs") or []
    n = len(vs)
    segs = n if p.get("closed") else n - 1
    # The bulge is a sweep in the OCS, so the arc is built there and then moved.
    # Moving the vertices first loses the sense of a (0, 0, -1) arc, which the
    # mirror reverses.
    lift = lambda q: wcs((q[0], q[1], p["elev"]), p["n"])
    return [tuple(lift(q) for q in bulge_arc(vs[i], vs[(i + 1) % n], bs[i]))
            for i in range(min(segs, len(bs))) if bs[i]]


def arcs(path, where="model"):
    """`{"layer", "form", "pts"}` for every arc in one scope of a DXF.

    An arc is an ARC entity (`form` "ARC"), one bulged polyline segment
    (`form` "bulge") or one half of a CIRCLE (`form` "CIRCLE"). All reduce to
    the same (start, midpoint, end) triple, so a comparison can accept any form
    on either side.
    """
    out = []
    for e in entities(path, where):
        g = e["g"]
        c = (fl(g, 10), fl(g, 20), fl(g, 30))
        if e["t"] == "ARC":
            out.append({"layer": g.get(8, ["0"])[0], "form": "ARC",
                        "pts": centre_arc(c, fl(g, 40), math.radians(fl(g, 50)),
                                          math.radians(fl(g, 51)), extrusion(g))})
        elif e["t"] == "CIRCLE":
            out += [{"layer": g.get(8, ["0"])[0], "form": "CIRCLE", "pts": h}
                    for h in circle_halves(c, fl(g, 40), extrusion(g))]
    for p in polylines(path, where):
        for a in polyline_arcs(p):
            out.append({"layer": p["layer"], "form": "bulge", "pts": a})
    return out


def dimension(kind, layer, pt, param, value, user_text, text_at):
    """One dimension as `{"kind", "layer", "m", "param", "place", "text_at", "value", ...}`.

    `pt(role)` returns the (x, y) of a point by its DXF group number, so the DXF
    and the DWG reader share the choice of points. `m` holds what the dimension
    measures and is what a match compares. `place` is where the dimension line
    or leader sits. It is reported as an offset and does not decide a match.
    The groups per type follow the DXF reference. Each DWG field was checked
    against them on a DXF that went to DWG and back through dwgread.
    """
    if kind in ("LINEAR", "ALIGNED"):
        m, place = [("pair", pt(13), pt(14))], pt(10)
    elif kind == "ANG3PT":
        m, place = [("pair", pt(13), pt(14)), ("pt", pt(15))], pt(10)
    elif kind == "ANG2LN":
        m, place = [("lines", (pt(13), pt(14)), (pt(15), pt(10)))], pt(16)
    elif kind == "DIAMETER":
        m, place = [("pair", pt(10), pt(15))], None
    elif kind == "RADIUS":
        m, place = [("pt", pt(10)), ("pt", pt(15))], None
    elif kind == "ORDINATE":
        m, place = [("pt", pt(10)), ("pt", pt(13))], pt(14)
    else:
        m, place = [], pt(10)
    return {"layer": layer, "kind": kind, "m": m, "param": param, "place": place,
            "text_at": text_at, "value": value, "user_text": user_text}


def dimensions(path, where="model"):
    """`dimension` records for every DIMENSION in one scope of a DXF.

    `kind` is group 70 masked to its low three bits, which DXF uses for the
    dimension type. `value` is group 42, the measurement the writer stored.
    `param` is the rotation of a LINEAR dimension in degrees (group 50), and
    the axis of an ORDINATE dimension (group 70 bit 64 set for X).
    """
    out = []
    for e in entities(path, where):
        if e["t"] != "DIMENSION":
            continue
        g = e["g"]
        flag = int(g.get(70, ["0"])[0] or 0)
        kind = DIM_KINDS.get(flag & 7, "?")
        param = None
        if kind == "LINEAR":
            param = fl(g, 50)
        elif kind == "ORDINATE":
            param = "X" if flag & 64 else "Y"
        out.append(dimension(kind, g.get(8, ["0"])[0],
                             lambda c: (fl(g, c), fl(g, c + 10)), param,
                             float(g[42][0]) if 42 in g else None,
                             g.get(1, [""])[0], (fl(g, 11), fl(g, 21))))
    return out


DIM_KINDS = {0: "LINEAR", 1: "ALIGNED", 2: "ANG2LN", 3: "DIAMETER", 4: "RADIUS",
             5: "ANG3PT", 6: "ORDINATE"}

# The dwgread field that holds each DXF point group, per dimension type. The
# struct members are in LibreDWG's dwg.h. dwgprobe.txt shows which group each
# one holds: DXF 10 of an ANG2LN is xline2end_pt and not def_pt.
DWG_DIM_POINTS = {
    "LINEAR": {10: "def_pt", 13: "xline1_pt", 14: "xline2_pt"},
    "ALIGNED": {10: "def_pt", 13: "xline1_pt", 14: "xline2_pt"},
    "ANG3PT": {10: "def_pt", 13: "xline1_pt", 14: "xline2_pt", 15: "center_pt"},
    "ANG2LN": {13: "xline1start_pt", 14: "xline1end_pt", 15: "xline2start_pt",
               10: "xline2end_pt", 16: "def_pt"},
    "DIAMETER": {10: "def_pt", 15: "first_arc_pt"},
    "RADIUS": {10: "def_pt", 15: "first_arc_pt"},
    "ORDINATE": {10: "def_pt", 13: "feature_location_pt", 14: "leader_endpt"},
}


def dwg_polylines(dwg, scope):
    """The polylines of `dwgref.Dwg.polylines(scope)`, in the same order, as `polylines` reads them.

    `dwgref` keeps only the stored (x, y) of each vertex, and it is outside
    this file, so the bulges, the extrusion and the elevation are read here
    from the same objects under the same filter. dwgread writes `extrusion`
    only when it differs from (0, 0, 1). LibreDWG marks a closed LWPOLYLINE
    with flag bit 512, and bit 1 with a POLYLINE_2D.
    """
    out = []
    for o in dwg.entities(scope):
        t = o["entity"]
        n = tuple(o.get("extrusion") or (0.0, 0.0, 1.0))
        if t == "POLYLINE_2D":
            vs = [dwg.by_handle.get(dwgref_handle(r)) for r in o.get("vertex", [])]
            vs = [v for v in vs if v is not None and "point" in v]
            if len(vs) >= 2:
                out.append({"layer": dwg.layer_of(o), "closed": bool(o.get("flag", 0) & 1),
                            "ocs": [tuple(v["point"][:2]) for v in vs],
                            "bs": [v.get("bulge", 0.0) for v in vs],
                            "elev": o.get("elevation", 0.0), "n": n})
        elif t == "LWPOLYLINE":
            pts = o.get("points", [])
            if len(pts) >= 2:
                bs = list(o.get("bulges") or [])
                out.append({"layer": dwg.layer_of(o), "closed": bool(o.get("flag", 0) & 512),
                            "ocs": [tuple(q[:2]) for q in pts],
                            "bs": (bs + [0.0] * len(pts))[:len(pts)],
                            "elev": o.get("elevation", 0.0), "n": n})
    return [with_wcs(p) for p in out]


def dwgref_handle(h):
    import dwgref
    return dwgref.handle(h)


def dwg_arcs(dwg, scope, polys):
    out = []
    for o in dwg.entities(scope):
        c = o.get("center", [0.0, 0.0, 0.0])
        n = tuple(o.get("extrusion") or (0.0, 0.0, 1.0))
        if o["entity"] == "ARC":
            out.append({"layer": dwg.layer_of(o), "form": "ARC",
                        "pts": centre_arc(c, o.get("radius", 0.0), o.get("start_angle", 0.0),
                                          o.get("end_angle", 0.0), n)})
        elif o["entity"] == "CIRCLE":
            out += [{"layer": dwg.layer_of(o), "form": "CIRCLE", "pts": h}
                    for h in circle_halves(c, o.get("radius", 0.0), n)]
    for p in polys:
        for a in polyline_arcs(p):
            out.append({"layer": p["layer"], "form": "bulge", "pts": a})
    return out


def dwg_dimensions(dwg, scope):
    """The DIMENSION_* entities of one scope, as `dimension` records.

    `act_measurement` is the value LibreDWG exposes as the measured length or
    angle. A LINEAR's `dim_rotation` is in radians. An ORDINATE's axis is bit 0
    of `flag2`. LibreDWG's `flag` leaves bit 64 clear on an X-type ordinate.
    """
    out = []
    for o in dwg.entities(scope):
        t = o["entity"]
        if not t.startswith("DIMENSION"):
            continue
        kind = t.split("_", 1)[-1]
        fields = DWG_DIM_POINTS.get(kind, {10: "def_pt"})
        pt = lambda c: tuple((o.get(fields.get(c, "")) or [0.0, 0.0])[:2])
        param = None
        if kind == "LINEAR":
            param = math.degrees(o.get("dim_rotation", 0.0))
        elif kind == "ORDINATE":
            param = "X" if o.get("flag2", 0) & 1 else "Y"
        out.append(dimension(kind, dwg.layer_of(o), pt, param, o.get("act_measurement"),
                             o.get("user_text", ""), tuple((o.get("text_midpt") or [0, 0])[:2])))
    return out


class Reference:
    """Geometry readers for a reference file, whichever format it is in.

    A DWG is read directly and a DXF is parsed here. Both are needed because
    they answer different questions: the DWG is the unconverted baseline for what
    the drawing contains, and the DXF is what LibreDWG's writer can represent, which
    is lossy for blocks and is the reason `dwgref` exists.
    """

    def __init__(self, path):
        self.path = path
        self.dwg = None
        if path.lower().endswith((".dwg", ".json")):
            sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
            import dwgref
            if path.lower().endswith(".json"):
                # dwgref runs dwgread on whatever path it gets. A .json is dwgread's
                # output already, so the conversion step is skipped for it.
                convert = dwgref._dwg_to_json
                dwgref._dwg_to_json = lambda p: p
                try:
                    self.dwg = dwgref.Dwg(path)
                finally:
                    dwgref._dwg_to_json = convert
            else:
                self.dwg = dwgref.load(path)

    @property
    def kind(self):
        return "dwg" if self.dwg else "dxf"

    def polylines(self, scope):
        if not self.dwg:
            return polylines(self.path, scope)
        ps = dwg_polylines(self.dwg, scope)
        assert [p["ocs"] for p in ps] == [[tuple(v) for v in q["vs"]]
                                          for q in self.dwg.polylines(scope)], \
            "dwg_polylines no longer follows dwgref's filter"
        return ps

    def arcs(self, scope):
        if not self.dwg:
            return arcs(self.path, scope)
        return dwg_arcs(self.dwg, scope, self.polylines(scope))

    def dimensions(self, scope):
        return dwg_dimensions(self.dwg, scope) if self.dwg else dimensions(self.path, scope)

    def lines(self, scope):
        return self.dwg.lines(scope) if self.dwg else lines(self.path, scope)

    def attrib_groups(self, scope):
        if self.dwg:
            return self.dwg.attrib_groups(scope)
        return attrib_groups(self.path, scope, places=6)

    def inserts(self, scope):
        return self.dwg.inserts(scope) if self.dwg else inserts(self.path, scope)

    def texts(self, scope):
        return self.dwg.texts(scope) if self.dwg else texts(self.path, scope)

    def blocks(self):
        if self.dwg:
            return sorted(self.dwg.block_names.values())
        return blocks(self.path)

    def layers(self):
        if self.dwg:
            return sorted(self.dwg.layer_names.values())
        return []


def ring(p):
    """`p` as a closed ring when it is open and its last vertex repeats its first.

    Such a polyline draws the same edges as the closed one without the repeat.
    The result carries `repeat` so the report can count the matches that
    needed it.
    """
    vs = p["vs"]
    if p["closed"] or len(vs) < 4 or key_pts(vs[:1]) != key_pts(vs[-1:]):
        return p
    return dict(p, closed=True, repeat=True, vs=vs[:-1], ocs=p["ocs"][:-1], bs=p["bs"][:-1])


def key_pts(vs, r=6):
    return tuple(tuple(round(c, r) for c in q) for q in vs)


def key(p, div=1.0):
    """The vertex set of `p` in the reference's unit, with its start and direction removed.

    Vertex order carries no meaning, so an open polyline keys on the lesser of
    its two directions. A closed one keys on the least of every rotation in
    both directions. The closed flag is part of the key: an open polyline
    lacks the closing edge.
    """
    vs = key_pts(scale_pts(p["vs"], div))
    if not p["closed"]:
        return ("open", min(vs, tuple(reversed(vs))))
    n = len(vs)
    back = tuple(reversed(vs))
    return ("closed", min(min(vs[i:] + vs[:i], back[i:] + back[:i]) for i in range(n)))


DIVISORS = (1.0, 10.0, 1000.0, 0.001, 0.01, 0.1, 25.4, 304.8)


def ref_index(ref):
    """Reference polylines by `key`."""
    index = collections.defaultdict(list)
    for p in ref:
        index[key(ring(p))].append(ring(p))
    return index


def score(ours, index, div):
    return sum(1 for p in ours if key(ring(p), div) in index)


def _ours_keyset(ours, div):
    s = set()
    for p in ours:
        s.add(key(ring(p), div))
    return s


ARC_TOL = 1e-6


def scale_poly(p, div):
    return dict(p, vs=scale_pts(p["vs"], div), ocs=scale_pts(p["ocs"], div),
                elev=p["elev"] / div)


def near(a, b, tol):
    """Equal within `tol` in every coordinate. A 2D and a 3D point are never equal."""
    return len(a) == len(b) and all(abs(x - y) <= tol for x, y in zip(a, b))


def sagitta(a):
    """The distance from the midpoint of an arc's chord to the arc's midpoint."""
    if len(a[0]) != len(a[1]):
        return 0.0
    return math.dist(a[1], [(x + y) / 2.0 for x, y in zip(a[0], a[2])])


def same_arc(a, b, tol):
    """Two (start, midpoint, end) triples draw the same arc, in either direction.

    The endpoints are compared within `tol`. The midpoints are compared within
    `tol` or half the lesser sagitta, whichever is smaller. The mirror of an
    arc across its chord has the same endpoints and a midpoint two sagittas
    away. An absolute `tol` above that distance accepted the mirror: a 0.001
    chord with bulge 0.05 has its mirror midpoint 5e-5 away.
    """
    if not near(a[1], b[1], min(tol, sagitta(a) / 2.0, sagitta(b) / 2.0)):
        return False
    return ((near(a[0], b[0], tol) and near(a[2], b[2], tol))
            or (near(a[0], b[2], tol) and near(a[2], b[0], tol)))


def same_arcs(xs, ys, tol):
    """Two lists of arcs are the same multiset under `same_arc`."""
    if len(xs) != len(ys):
        return False
    left = list(ys)
    for a in xs:
        k = next((i for i, b in enumerate(left) if same_arc(a, b, tol)), None)
        if k is None:
            return False
        left.pop(k)
    return True


def report(scope, ours_path, ref, div, layers=True):
    """Match one scope, and print what matched and what did not."""
    ours = polylines(ours_path, scope)
    theirs = ref.polylines(scope)
    index = ref_index(theirs)

    matched = same_layer = 0
    bulges_differ = repeat_one_side = 0
    misses = []
    per_layer_hit = collections.Counter()
    per_layer_total = collections.Counter()
    for p in ours:
        per_layer_total[p["layer"]] += 1
        p = ring(p)
        hit = index.get(key(p, div))
        if hit:
            matched += 1
            if all(q.get("repeat", False) != p.get("repeat", False) for q in hit):
                repeat_one_side += 1
            # The vertex set ignores bulges, so a straight segment of ours and an
            # arc of the reference through the same two vertices land on one key.
            mine = polyline_arcs(scale_poly(p, div))
            if not any(same_arcs(mine, polyline_arcs(q), ARC_TOL) for q in hit):
                bulges_differ += 1
            per_layer_hit[p["layer"]] += 1
            if any(q["layer"] == p["layer"] for q in hit):
                same_layer += 1
            else:
                misses.append((p["layer"], hit[0]["layer"], "layer differs"))
        else:
            misses.append((p["layer"], "-", "no vertex-set match"))

    # Both directions are already in the reference's unit: `ours_keys` holds our
    # coordinates divided by the divisor, which is exactly what a reference
    # polyline's are. Converting the reference a second time compared metres
    # against millimetres and reported every reference polyline as unaccounted
    # for, in the same output that reported a match.
    ours_keys = _ours_keyset(ours, div)
    unaccounted = 0
    for p in theirs:
        if key(ring(p)) not in ours_keys:
            unaccounted += 1

    print(f"polylines  ours {len(ours)}  ref {len(theirs)}")
    print(f"  matched  {matched}/{len(ours)} ({100.0 * matched / max(1, len(ours)):.1f}%)"
          f"   same layer {same_layer}")
    print(f"  of the matched, a bulge differs from every candidate: {bulges_differ}")
    print(f"  of the matched, closed by a repeated vertex on one side only: {repeat_one_side}")
    print(f"  reference polylines with no counterpart in ours: {unaccounted}/{len(theirs)}")
    if layers:
        print("  per layer (matched / ours):")
        for layer in sorted(per_layer_total, key=lambda k: -per_layer_total[k]):
            print(f"    {layer:<28} {per_layer_hit[layer]:>4} / {per_layer_total[layer]:<4}")
    else:
        # Block contents are all on layer 0 by convention, so a per-layer table
        # here would be one row of everything.
        print("  (not broken down by layer: block contents are on layer 0 by"
              " convention and carry no attribution)")
    if misses:
        kinds = collections.Counter(m[2] for m in misses)
        print("  unresolved:", dict(kinds))
        if layers:
            for m in misses[:10]:
                print(f"    {m[0]:<28} vs {m[1]:<20} {m[2]}")

    return matched, len(ours), len(theirs)


def arc_report(scope, ours_path, ref, div):
    """Match the arcs of one scope, whether each side drew an ARC or a bulge.

    A reference writer may store an arc as an ARC entity or as a bulged
    polyline segment, and so may the exporter. Both reduce to one
    (start, midpoint, end) triple here. A match is printed with the form each
    side used, so a change of form stays visible without reading as a miss.
    """
    ours = [dict(a, pts=tuple(scale_pts(a["pts"], div)))
            for a in arcs(ours_path, scope)]
    theirs = ref.arcs(scope)
    forms = lambda xs: " ".join(f"{f} {n}" for f, n in
                                sorted(collections.Counter(a["form"] for a in xs).items()))
    print(f"arcs  ours {len(ours)} ({forms(ours) or '-'})"
          f"  ref {len(theirs)} ({forms(theirs) or '-'})")
    if not ours and not theirs:
        return
    left = list(range(len(theirs)))
    pairs = collections.Counter()
    unmatched = 0
    for a in ours:
        k = next((i for i in left if same_arc(a["pts"], theirs[i]["pts"], ARC_TOL)), None)
        if k is None:
            unmatched += 1
            continue
        left.remove(k)
        pairs[f"{a['form']}->{theirs[k]['form']}"] += 1
    print(f"  matched  {len(ours) - unmatched}/{len(ours)} within {ARC_TOL:g} reference units"
          f"   by form (ours->ref): {dict(sorted(pairs.items())) or '-'}")
    print(f"  reference arcs with no counterpart in ours: {len(left)}/{len(theirs)}"
          f" ({forms([theirs[i] for i in left]) or '-'})")


def near_pair(a, b, tol):
    """Two point pairs are the same pair, in either order."""
    return ((near(a[0], b[0], tol) and near(a[1], b[1], tol))
            or (near(a[0], b[1], tol) and near(a[1], b[0], tol)))


def same_measure(x, y, tol):
    """One item of `dimension`'s `m` against another of the same position."""
    if x[0] != y[0]:
        return False
    if x[0] == "pt":
        return near(x[1], y[1], tol)
    if x[0] == "pair":
        return near_pair(x[1:], y[1:], tol)
    # Two lines, each with no direction, in either order.
    return ((near_pair(x[1], y[1], tol) and near_pair(x[2], y[2], tol))
            or (near_pair(x[1], y[2], tol) and near_pair(x[2], y[1], tol)))


def same_dimension(a, b, tol):
    """Same type, same parameter and the same measured points.

    A LINEAR dimension at 0 degrees and one at 180 degrees measure the same
    distance, so the rotation is compared modulo 180.
    """
    if a["kind"] != b["kind"] or len(a["m"]) != len(b["m"]):
        return False
    if a["kind"] == "LINEAR":
        d = (a["param"] - b["param"]) % 180.0
        if min(d, 180.0 - d) > 1e-6:
            return False
    elif a["param"] != b["param"]:
        return False
    return all(same_measure(x, y, tol) for x, y in zip(a["m"], b["m"]))


def scale_dimension(d, div):
    sc = lambda p: None if p is None else (p[0] / div, p[1] / div)
    m = []
    for item in d["m"]:
        if item[0] == "lines":
            m.append(("lines",) + tuple((sc(p), sc(q)) for p, q in item[1:]))
        else:
            m.append((item[0],) + tuple(sc(p) for p in item[1:]))
    return dict(d, m=m, place=sc(d["place"]), text_at=sc(d["text_at"]))


def show_measure(m):
    f = lambda p: f"({p[0]:.3f}, {p[1]:.3f})"
    parts = []
    for item in m:
        if item[0] == "lines":
            parts.append(" ".join(f"{f(p)}-{f(q)}" for p, q in item[1:]))
        else:
            parts.append("-".join(f(p) for p in item[1:]))
    return " ".join(parts)


def dim_report(scope, ours_path, ref, div):
    """Match the DIMENSION entities of one scope, and measure what differs.

    A match needs the same type and the same measured points: the two
    extension-line origins of a LINEAR or ALIGNED dimension, those plus the
    vertex of an ANG3PT, the two lines of an ANG2LN, the centre and arc point of
    a RADIUS, the two ends of a DIAMETER, the origin and feature of an
    ORDINATE. A LINEAR also needs the same rotation and an ORDINATE the same
    axis. Among the candidates, the one whose dimension line sits nearest wins.
    """
    ours = [scale_dimension(d, div) for d in dimensions(ours_path, scope)]
    theirs = ref.dimensions(scope)
    kinds = lambda xs: " ".join(f"{k} {n}" for k, n in
                                sorted(collections.Counter(d["kind"] for d in xs).items()))
    print(f"dimensions  ours {len(ours)} ({kinds(ours) or '-'})"
          f"  ref {len(theirs)} ({kinds(theirs) or '-'})")
    if not ours and not theirs:
        return
    d2 = lambda a, b: 0.0 if a is None or b is None else math.hypot(a[0] - b[0], a[1] - b[1])
    left = list(range(len(theirs)))
    matched = 0
    worst = [0.0, 0.0, 0.0]  # dimension line, text position, value
    for d in ours:
        cands = [i for i in left if same_dimension(d, theirs[i], ARC_TOL)]
        if not cands:
            continue
        k = min(cands, key=lambda i: d2(d["place"], theirs[i]["place"]))
        left.remove(k)
        matched += 1
        t = theirs[k]
        worst[0] = max(worst[0], d2(d["place"], t["place"]))
        worst[1] = max(worst[1], d2(d["text_at"], t["text_at"]))
        if d["value"] is not None and t["value"] is not None:
            # A linear value is a length and scales with the divisor. An angle does not.
            v = d["value"] if t["kind"].startswith("ANG") else d["value"] / div
            worst[2] = max(worst[2], abs(v - t["value"]))
    print(f"  matched  {matched}/{len(ours)} by type and measured points"
          f"   reference dimensions with no counterpart in ours: {len(left)}/{len(theirs)}")
    if matched:
        print(f"  worst offset in reference units: dimension line {worst[0]:.4f}"
              f"  text {worst[1]:.4f}  value {worst[2]:.4f}")
    for i in left[:6]:
        t = theirs[i]
        v = "-" if t["value"] is None else f"{t['value']:.4f}"
        print(f"    ref {t['kind']:<9} {t['layer'][:24]:<24} measures {show_measure(t['m'])}"
              f"  value {v}  text {t['user_text'] or '<measured>'}")


def text_report(scope, ours_path, ref, div):
    """Match the drawn text of one scope, by string, and measure where it sits."""
    ours = texts(ours_path, scope)
    theirs = ref.texts(scope)
    if not ours and not theirs:
        return

    # Matched on the string, because a label is identified by what it says and not
    # by where it sits: a text that moved is the same label in the wrong place,
    # which is a different failure from a label that is missing, and a
    # position-keyed match reports both as one thing.
    index = collections.defaultdict(list)
    for t in theirs:
        index[t["text"]].append(t)

    matched = 0
    worst = [0.0, 0.0, 0.0, 0.0, 0.0]  # dx, dy, dz, dh, drot
    moved = []
    same_layer = 0
    for t in ours:
        cands = index.get(t["text"])
        if not cands:
            moved.append((t["layer"], t["text"], "no reference text has this string"))
            continue
        # Nearest by XY, so a repeated string matches the instance it was drawn at
        # rather than whichever happened to be written first.
        p = min(cands, key=lambda q: (q["at"][0] - t["at"][0] / div) ** 2
                                      + (q["at"][1] - t["at"][1] / div) ** 2)
        matched += 1
        if p["layer"] == t["layer"]:
            same_layer += 1
        d = [t["at"][0] / div - p["at"][0], t["at"][1] / div - p["at"][1],
             t["at"][2] / div - p["at"][2], t["h"] / div - p["h"],
             t["rot"] - p["rot"]]
        for i, v in enumerate(d):
            worst[i] = max(worst[i], abs(v))
        if abs(d[1]) > 1e-6 and scope == "model":
            moved.append((t["layer"], t["text"], f"dy {d[1]:.4f}"))

    print(f"text  ours {len(ours)}  ref {len(theirs)}")
    print(f"  matched  {matched}/{len(ours)} by string   same layer {same_layer}")
    print(f"  worst offset in reference units: dx {worst[0]:.4f}  dy {worst[1]:.4f}"
          f"  dz {worst[2]:.4f}  dh {worst[3]:.4f}  drot {worst[4]:.4f}")
    if moved and scope == "model":
        for m in moved[:10]:
            print(f"    {m[0]:<28} {m[1][:28]:<28} {m[2]}")


TWO_D = re.compile(r" \(2D\)$")


def attrib_key(owner, scale):
    """An instance key, `(block, layer, x, y)`, in our unit and rounded to 3 decimals.

    Both sides and both reference formats go through this one function. The
    reference is in its own unit, and `scale` is the divisor that turns it into
    ours. The exporter that wrote the reference suffixes a 2D symbol's block
    name with ` (2D)` and Vectorworks does not, so the suffix is dropped on both
    sides. When this ran for DWG references only, a DXF reference of one document
    scored 5/16 model instances where the DWG scored 16/16.
    """
    name, layer, x, y = owner
    return (TWO_D.sub("", name), layer, round(x * scale, 3), round(y * scale, 3))


def attrib_report(scope, ours_path, ref, div):
    """Match one scope's attributes instance by instance, and compare the sequences.

    This is the only check that can tell a substituted record from an appended one.
    The count cannot - an override that replaces a record keeps the total - and
    neither can a set of (tag, value) pairs, because reading the overriding records
    in stream order reproduces every pair and only moves them between instances.
    """
    ours, theirs = attrib_groups(ours_path, scope), ref.attrib_groups(scope)
    if not ours and not theirs:
        return
    print(f"attributes  ours {sum(len(a) for _, a in ours)} in {len(ours)} instances"
          f"   ref {sum(len(a) for _, a in theirs)} in {len(theirs)}")

    rt = {attrib_key(k, div): v for k, v in theirs}
    ot = {attrib_key(k, 1.0): v for k, v in ours}

    exact = 0
    differing = []
    for k, v in rt.items():
        o = ot.get(k)
        if o == v:
            exact += 1
        else:
            differing.append((k, o, v))
    print(f"  instances whose attribute sequence is identical: {exact}/{len(rt)}")
    missing = [k for k in ot if k not in rt and ot[k]]
    if missing:
        print(f"  our instances with attributes the reference has none for: {len(missing)}")
    for k, o, v in differing[:6]:
        if o is None:
            print(f"    {k} no INSERT of ours sits there (ref has {len(v)})")
            continue
        # Which position first disagrees, and whether the difference is the record
        # choice (many fields at once) or a single misread field.
        first = next((n for n, (a, b) in enumerate(zip(o, v)) if a != b), min(len(o), len(v)))
        print(f"    {k}  ours {len(o)} ref {len(v)}  first difference at {first}")
        for n in range(first, min(first + 2, len(o), len(v))):
            print(f"      {n:>3} ours {o[n][0]:<14} {o[n][1][:34]:<34} ref {v[n][1][:34]}")


def main():
    global ARC_TOL
    ap = argparse.ArgumentParser(description="Compare a `vwx-export dxf` export against a reference.")
    ap.add_argument("ours", help="the export, a DXF")
    ap.add_argument("ref", help="the reference: a .dwg, dwgread's .json of one, or a .dxf")
    ap.add_argument("--div", type=float, help="our unit per reference unit; derived if absent")
    ap.add_argument("--arc-tol", type=float, default=ARC_TOL,
                    help="distance at which two arc endpoints or dimension points are equal."
                         " An arc midpoint uses the lesser of this and half the sagitta")
    a = ap.parse_args()
    ours_path, ref_path = a.ours, a.ref
    ARC_TOL = a.arc_tol
    ref = Reference(ref_path)
    ho = header(ours_path)
    print(f"ours {ho.get('$ACADVER')} insunits {ho.get('$INSUNITS')}")
    if ref.dwg:
        print(f"   ref {ref_path} is a DWG read directly: "
              f"{len(ref.layers())} layers, {len(ref.blocks())} blocks")
    else:
        print(f"   ref {ref_path} is a DXF")
        print("     (LibreDWG's DXF writer drops most block definitions. When LibreDWG"
              " wrote this DXF, pass the .dwg as the reference)")

    ours, refp = polylines(ours_path, "model"), ref.polylines("model")
    index = ref_index(refp)

    # The divisor is derived rather than demanded. A caller who already knows the units
    # can still pass one, but having to know it first is what made this harness awkward
    # to use, and a wrong guess reads as "nothing matches" instead of as an error.
    # Derived on model space, which is the scope that decides it.
    if a.div is not None:
        div = a.div
    else:
        div = max(DIVISORS, key=lambda d: score(ours, index, d))
        tried = "  ".join(f"{d:g}:{score(ours, index, d)}" for d in DIVISORS)
        print(f"scale detected: divisor {div:g} agrees on {score(ours, index, div)} polylines;"
              f" tried {tried}")
        if score(ours, index, div) == 0:
            print("  no candidate divisor matches a single polyline, so the counts below"
                  " are not comparable and are printed only to show what was tried")

    print(f"tolerance {ARC_TOL:g} reference units for arc endpoints and dimension points,"
          " and the lesser of that and half the sagitta for arc midpoints")

    print(f"\n== model space ==")
    report("model", ours_path, ref, div)
    print()
    arc_report("model", ours_path, ref, div)
    dim_report("model", ours_path, ref, div)
    print(f"\n== block contents ==")
    report("blocks", ours_path, ref, div, layers=False)
    print()
    arc_report("blocks", ours_path, ref, div)
    dim_report("blocks", ours_path, ref, div)

    print(f"\nlines  ours {len(lines(ours_path))}  ref {len(ref.lines('model'))}")
    print(f"inserts  ours {len(inserts(ours_path))}  ref {len(ref.inserts('model'))}")
    print(f"blocks defined  ours {len(blocks(ours_path))}  ref {len(ref.blocks())}")
    print()
    text_report("model", ours_path, ref, div)
    text_report("blocks", ours_path, ref, div)
    print()
    attrib_report("model", ours_path, ref, div)
    attrib_report("blocks", ours_path, ref, div)


if __name__ == "__main__":
    main()
