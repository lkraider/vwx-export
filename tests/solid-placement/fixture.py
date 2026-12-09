"""Write synthetic inputs for tools/solid-placement-check.py: an app capture, a reference DXF,
our DXF and a baseline. The bodies come from tests/solid-visual/sab.py.

A scene is a list of owners. Each owner has a layer, a type, and one or more reference bodies
as (lo, hi) boxes in reference coordinates, and a translation that moves them to world
coordinates. The capture holds the app box of the moved bodies. Our DXF holds the moved bodies.

An owner may instead hold one polyhedron in its local frame and Get3DOrientation angles. Its
world vertices are R local + t with R = Rz Ry Rx. Its app box is the box of R times the 8 corners
of the local box, plus t, as the app reports it. Its reference body is R local.
"""
import hashlib
import itertools
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "solid-visual"))
import sab  # noqa: E402

COLUMNS = ["id", "layer", "layer_elev", "ord", "tdtype", "class", "name", "bbox", "cntr3d",
           "info3d", "orient3d", "entity_matrix", "children"]
FILE = "synthetic.vwx"


def fmt(v):
    """The value format of owners.py."""
    if isinstance(v, float):
        return repr(v)
    if isinstance(v, (tuple, list)):
        return "(" + ", ".join(fmt(x) for x in v) + ")"
    return str(v)


def moved(box, t):
    return (tuple(box[0][k] + t[k] for k in range(3)), tuple(box[1][k] + t[k] for k in range(3)))


def union(boxes):
    return (tuple(min(b[0][k] for b in boxes) for k in range(3)),
            tuple(max(b[1][k] for b in boxes) for k in range(3)))


def rotation(angles):
    """R = Rz Ry Rx, built by multiplying the three axis matrices."""
    x, y, z = (math.radians(a) for a in angles)
    rx = ((1, 0, 0), (0, math.cos(x), -math.sin(x)), (0, math.sin(x), math.cos(x)))
    ry = ((math.cos(y), 0, math.sin(y)), (0, 1, 0), (-math.sin(y), 0, math.cos(y)))
    rz = ((math.cos(z), -math.sin(z), 0), (math.sin(z), math.cos(z), 0), (0, 0, 1))

    def mm(a, b):
        return tuple(tuple(sum(a[i][k] * b[k][j] for k in range(3)) for j in range(3))
                     for i in range(3))
    return mm(rz, mm(ry, rx))


def apply(r, p):
    return tuple(sum(r[i][k] * p[k] for k in range(3)) for i in range(3))


def bound(pts):
    return (tuple(min(p[k] for p in pts) for k in range(3)),
            tuple(max(p[k] for p in pts) for k in range(3)))


def wedge():
    """A prism whose quadrilateral profile leaves the local box corner (0, 2) empty, like the
    profile of a measured owner. Local box (0, 0, 0)..(1.5, 2.55, 0.15)."""
    prof = [(0.0, 0.0), (1.5, 0.0), (1.5, 2.55), (0.0, 2.0)]
    v = [(x, y, 0.0) for x, y in prof] + [(x, y, 0.15) for x, y in prof]
    f = [[0, 3, 2, 1], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]]
    return v, f


class Scene:
    def __init__(self, layers):
        """layers: [(name, base elevation in metres)] in capture order."""
        self.layers = list(layers)
        self.owners = []

    def owner(self, layer, td, boxes, t, local=None, angles=(0.0, -0.0, 0.0)):
        """local: (verts, faces) of one polyhedron in the owner frame, in place of boxes."""
        self.owners.append({"layer": layer, "td": td, "boxes": boxes, "t": t, "local": local,
                            "angles": angles})

    def parts(self, o):
        """(verts, faces) of each reference body of owner o, in reference coordinates."""
        if o["local"] is None:
            return [sab.box(*b) for b in o["boxes"]]
        r = rotation(o["angles"])
        v, f = o["local"]
        return [([apply(r, p) for p in v], f)]

    def app_box(self, o):
        if o["local"] is None:
            return union([moved(b, o["t"]) for b in o["boxes"]])
        r = rotation(o["angles"])
        lo, hi = bound(o["local"][0])
        return moved(bound([apply(r, c) for c in itertools.product(*zip(lo, hi))]), o["t"])

    def cube_gap(self, o):
        """Largest corner distance between the app box and the box of the world vertices."""
        a = self.app_box(o)
        g = moved(bound(self.parts(o)[0][0]), o["t"])
        return max(abs(a[i][k] - g[i][k]) for i in range(2) for k in range(3))

    def elev(self, layer):
        return dict(self.layers)[layer]

    def rows(self):
        """Capture rows as field lists, in the capture order of owners.py."""
        out = []
        for li, (ln, e) in enumerate(self.layers, 1):
            k = 0
            for o in self.owners:
                if o["layer"] != ln:
                    continue
                lo, hi = self.app_box(o)
                c = tuple((lo[i] + hi[i]) / 2 for i in range(3))
                bbox = ((lo[0], hi[1]), (hi[0], lo[1]))       # top left, bottom right
                cntr = ((c[0], c[1]), c[2] - e)
                info = (hi[1] - lo[1], hi[0] - lo[0], hi[2] - lo[2])
                out.append(["%d.%d" % (li, k + 1), ln, fmt((e * 1000.0, 0.0)), str(k), str(o["td"]),
                            "none", "", fmt(bbox), fmt(cntr), fmt(info),
                            "(True, %r, %r, %r, False)" % tuple(float(a) for a in o["angles"]),
                            fmt((True, (0.0, 0.0, 0.0), 0.0, -0.0, 0.0)), "1"])
                k += 1
        return out

    def capture_text(self, rows=None, head=None):
        h = {"file": FILE, "path": "ERR AttributeError module 'vs' has no attribute 'GetFPathName'",
             "units": "(1000, 3, 0, 0.0254, m,  sq m)", "origin": "(0.0, 0.0)",
             "origin_doc_units": "(0.0, 0.0)", "active_layer": self.layers[0][0],
             "view": "(0.0, -0.0, 0.0, (0.0, 0.0, 0.0))"}
        if head:
            h.update(head)
        lines = ["#%s\t%s" % (k, v) for k, v in h.items() if v is not None]
        lines.append("\t".join(COLUMNS))
        rows = self.rows() if rows is None else rows
        for ln, e in self.layers:
            lines.append("#layer\t%s\tGetLayerElevation\t%s\tGetLayerElevationN\t%s\tGetProjection\t6"
                         % (ln, fmt((e * 1000.0, 0.0)), fmt((e, 0.0))))
            lines += ["\t".join(r) for r in rows if r[1] == ln]
        return "\n".join(lines) + "\n"

    def ref_solids(self):
        out, n = [], 0
        for ln, _ in self.layers:
            for o in self.owners:
                if o["layer"] == ln:
                    for v, f in self.parts(o):
                        out.append(("%X" % (0x1000 + n), ln, sab.body(v, f, style="spline")))
                        n += 1
        return out

    def our_parts(self):
        """[handle, layer, world verts, faces] of our bodies, for a test to change."""
        out, n = [], 0
        for ln, _ in self.layers:
            for o in self.owners:
                if o["layer"] == ln:
                    for v, f in self.parts(o):
                        out.append(["%X" % (0x3000 + n), ln, [moved((p, p), o["t"])[0] for p in v],
                                    [list(x) for x in f]])
                        n += 1
        return out

    def our_solids(self, nudge=None, drop=None):
        """nudge: (index, (dx, dy, dz)) moves one body. drop: index of a body to leave out."""
        out = []
        for n, (h, ln, v, f) in enumerate(self.our_parts()):
            if nudge and nudge[0] == n:
                v = [moved((p, p), nudge[1])[0] for p in v]
            if drop != n:
                out.append((h, ln, sab.body(v, f)))
        return out

    def baseline_text(self, capture_sha, ref_sha, scene, extra=(), layers=None):
        lines = ["capture sha256=%s file=%s : synthetic" % (capture_sha, FILE),
                 "reference sha256=%s : synthetic" % ref_sha,
                 "tol pos=1e-6 ext_rel=1e-6 vertex=1e-6",
                 "views px=32 : synthetic"]
        for ln, e in (layers or self.layers):
            mine = [o for o in self.owners if o["layer"] == ln]
            lines.append("layer %s owners=%d td24=%d td84=%d elev=%r bodies=%d : synthetic" % (
                ln, len(mine), sum(o["td"] == 24 for o in mine), sum(o["td"] == 84 for o in mine),
                e, sum(len(self.parts(o)) for o in mine)))
            for k, o in enumerate(mine):
                if len(self.parts(o)) > 1:
                    lines.append("group %s ord=%d bodies=%d : synthetic" % (ln, k, len(self.parts(o))))
        # Owners that share a translation, by the capture id of owners.py.
        ids = {}
        for li, (ln, _) in enumerate(self.layers, 1):
            for k, o in enumerate(o for o in self.owners if o["layer"] == ln):
                ids.setdefault(tuple(o["t"]), []).append("%d.%d" % (li, k + 1))
        lines.append("translations distinct=%d : synthetic" % len(ids))
        lines += ["shared %s : synthetic" % " ".join(v) for v in ids.values() if len(v) > 1]
        lines += list(extra)
        lines.append("scene px=200 w=%d h=%d only_ours=%d only_ref=%d depth_differs=%d same=%d tol=0"
                     " : synthetic" % scene)
        return "\n".join(lines) + "\n"


def sha(path):
    return hashlib.sha256(open(path, "rb").read()).hexdigest()


def write(path, text):
    with open(path, "w", encoding="utf-8") as f:
        f.write(text)
    return path
