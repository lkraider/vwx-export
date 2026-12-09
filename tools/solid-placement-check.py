#!/usr/bin/env python3
"""Compare our solids with the reference solids placed by the world boxes that the app reports.

Usage: solid-placement-check.py CAPTURE.tsv REF.dxf OURS.dxf BASELINE.txt

CAPTURE.tsv is a fixture captured from the running app: each owner with its world box, read as
described below. This check never runs the app.
REF.dxf is the ODA conversion of the DWG that Vectorworks wrote.
OURS.dxf is our export of the same document.
BASELINE.txt holds every accepted number for one document.

Phase 1 reads only CAPTURE.tsv and REF.dxf. It pairs each app owner with its reference bodies
per layer in file order, with the group sizes from BASELINE.txt. The translation of a group is
the centre of the app box minus the centre of the cube box of its reference bodies. Phase 1 also
fixes the per-body view windows. Phase 2 reads OURS.dxf after every translation and window is
fixed. For each moved reference body and our body of the same owner it compares the box
corners, the topological vertices, the face loops, and 8 single-body views. Then it draws both
scenes with tools/lib/solid-visual/render.py.

Our solids are read on their design layers, whether the exported layer is on or off: the export
puts the solids of a hidden design layer on a switched-off layer, and the reference shows them.
Each moved reference body takes the unpaired body of ours on its layer whose box corners are
nearest. A layer of ours may hold more bodies than the reference only as an `extra` line of
BASELINE.txt accepts, keyed by `layer_key`, and the scene draws the paired bodies.

The app box of an owner:
  x, y   GetBBox, valid only in the top view (GetView angles 0, 0, 0)
  z      Get3DCntr z -/+ Get3DInfo depth / 2, plus the GetLayerElevationN base elevation

The app box is the owner's local bounding cube, rotated into the world and boxed again. The
rotation is R = Rz Ry Rx from the Get3DOrientation angles in orient3d. The cube box of a group
rotates its reference vertices by R transposed, takes their box, rotates the 8 corners of that
box by R, and boxes them. Where the profile leaves a cube corner empty, the cube box exceeds the
geometry box; one measured owner does this by 0.000471 m on x min. A cube line in BASELINE.txt
records each such owner. A mirrored owner (orient3d field 5 True) is refused with exit 2.

Each face of a body is the list of its loops. A loop is the cyclic list of its points. The
reference exports linear intcurves, ours straight curves, so the loop points of both are the
topological vertices. Our points are mapped to the nearest reference vertex within tol vertex.
A face matches when one face of the other body has the same loops in the same direction.

Exit status: 0 when every measurement equals BASELINE.txt, 1 when a measurement differs,
2 when an input is missing or malformed. The body assignment is an
inference from file order. The face test supports planar faces with straight or linear edges.
render.py refuses any other face, and the check then exits 2.
"""
import ast
import collections
import hashlib
import itertools
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "lib", "solid-visual"))
import render  # noqa: E402

COLUMNS = ["id", "layer", "layer_elev", "ord", "tdtype", "class", "name", "bbox", "cntr3d",
           "info3d", "orient3d", "entity_matrix", "children"]
PARSED = ("layer_elev", "bbox", "cntr3d", "info3d", "orient3d", "entity_matrix")
# GetUnits field 3 is units per inch. A metre document gives 0.0254.
UPI_METRE = 0.0254


class Invalid(Exception):
    """An input is missing or malformed. Exit status 2."""


def finite(v, what):
    if isinstance(v, bool):
        return
    if isinstance(v, (int, float)):
        if not math.isfinite(v):
            raise Invalid("%s holds a non-finite number: %r" % (what, v))
        return
    if isinstance(v, (tuple, list)):
        for x in v:
            finite(x, what)
        return
    raise Invalid("%s holds a value that is not a number: %r" % (what, v))


def lit(text, what):
    """Parse a repr() of numbers and tuples. repr() writes inf and nan as bare names, which
    literal_eval refuses, so they are read here and then refused by finite()."""
    if text.startswith("ERR"):
        raise Invalid("%s is an app error: %s" % (what, text))
    names = {"nan": float("nan"), "inf": float("inf"), "True": True, "False": False}

    def val(n):
        if isinstance(n, ast.Constant) and isinstance(n.value, (int, float, bool)):
            return n.value
        if isinstance(n, ast.Name) and n.id in names:
            return names[n.id]
        if isinstance(n, (ast.Tuple, ast.List)):
            return tuple(val(x) for x in n.elts)
        if isinstance(n, ast.UnaryOp) and isinstance(n.op, (ast.USub, ast.UAdd)):
            v = val(n.operand)
            if isinstance(v, (int, float)) and not isinstance(v, bool):
                return -v if isinstance(n.op, ast.USub) else v
        raise ValueError(ast.dump(n))
    try:
        v = val(ast.parse(text.strip(), mode="eval").body)
    except (ValueError, SyntaxError):
        raise Invalid("%s does not parse: %r" % (what, text))
    finite(v, what)
    return v


def shape(v, dims, what):
    """dims is a nested tuple of lengths, e.g. (2, 2) for ((x, y), (x, y))."""
    def ok(x, d):
        if d is None:
            return isinstance(x, (int, float)) and not isinstance(x, bool)
        if not isinstance(x, tuple) or len(x) != d[0]:
            return False
        return all(ok(y, d[1]) for y in x)
    if not ok(v, dims):
        raise Invalid("%s has the wrong structure: %r" % (what, v))


# ------------------------------------------------------------------------------ capture


def read_capture(path):
    try:
        lines = open(path, encoding="utf-8").read().split("\n")
    except OSError as e:
        raise Invalid("capture %s: %s" % (path, e))
    head, layers, rows, cols = {}, {}, [], None
    for n, line in enumerate(lines, 1):
        if not line:
            continue
        where = "%s:%d" % (path, n)
        if line.startswith("#"):
            k, _, v = line[1:].partition("\t")
            if k == "layer":
                f = v.split("\t")
                if len(f) % 2 != 1 or f[0] in layers:
                    raise Invalid("%s: a #layer line must name a new layer and key/value pairs" % where)
                layers[f[0]] = dict(zip(f[1::2], f[2::2]))
            elif k in head:
                raise Invalid("%s: header #%s appears twice" % (where, k))
            else:
                head[k] = v
            continue
        f = line.split("\t")
        if cols is None:
            if f != COLUMNS:
                raise Invalid("%s: the column line is %r, expected %r" % (where, f, COLUMNS))
            cols = f
            continue
        if len(f) != len(cols):
            raise Invalid("%s: %d fields, expected %d" % (where, len(f), len(cols)))
        r = dict(zip(cols, f))
        for k in PARSED:
            r[k] = lit(r[k], "%s %s %s" % (where, r["id"], k))
        shape(r["bbox"], (2, (2, None)), "%s bbox" % where)
        if not (isinstance(r["cntr3d"], tuple) and len(r["cntr3d"]) == 2):
            raise Invalid("%s cntr3d has the wrong structure: %r" % (where, r["cntr3d"]))
        shape(r["cntr3d"][0], (2, None), "%s cntr3d point" % where)
        shape((r["cntr3d"][1],), (1, None), "%s cntr3d z" % where)
        shape(r["info3d"], (3, None), "%s info3d" % where)
        o = r["orient3d"]
        if not (isinstance(o, tuple) and len(o) == 5 and o[0] is True):
            raise Invalid("%s orient3d did not succeed: %r" % (where, o))
        shape(o[1:4], (3, None), "%s orient3d angles" % where)
        if not isinstance(o[4], bool):
            raise Invalid("%s orient3d mirror flag is not a boolean: %r" % (where, o))
        r["orientation"] = o
        try:
            r["ord"] = int(r["ord"])
            r["tdtype"] = int(r["tdtype"])
        except ValueError:
            raise Invalid("%s: ord or tdtype is not an integer" % where)
        if r["tdtype"] not in (24, 84):
            raise Invalid("%s: tdtype %d is neither 24 nor 84" % (where, r["tdtype"]))
        if min(r["info3d"]) < 0:
            raise Invalid("%s: info3d has a negative extent: %r" % (where, r["info3d"]))
        rows.append(r)
    if cols is None:
        raise Invalid("capture %s has no column line" % path)
    if "ERROR" in head:
        raise Invalid("capture %s holds an error: %s" % (path, head["ERROR"]))
    for k in ("file", "units", "origin", "origin_doc_units", "view"):
        if k not in head:
            raise Invalid("capture %s has no #%s line" % (path, k))
    return head, layers, rows


def check_header(head, layers, rows, base):
    want = base.one("capture")
    if head["file"] != want["file"]:
        raise Invalid("capture file is %r, the baseline names %r" % (head["file"], want["file"]))
    u = [x.strip() for x in head["units"].strip("()").split(",")]
    try:
        upi = float(u[3])
    except (IndexError, ValueError):
        raise Invalid("capture units do not parse: %r" % head["units"])
    if len(u) != 6 or u[4] != "m" or upi != UPI_METRE:
        raise Invalid("capture units are %r, the check needs metres (name m, %g per inch)"
                      % (head["units"], UPI_METRE))
    for k in ("origin", "origin_doc_units"):
        o = lit(head[k], "#" + k)
        shape(o, (2, None), "#" + k)
        if o != (0.0, 0.0):
            raise Invalid("capture #%s is %r; the transform assumes the origin at (0, 0)" % (k, o))
    v = lit(head["view"], "#view")
    if not (isinstance(v, tuple) and len(v) == 4) or v[:3] != (0.0, 0.0, 0.0):
        raise Invalid("capture view is %r; GetBBox gives world x and y only in the top view"
                      % (head["view"],))
    ids, keys = set(), set()
    for r in rows:
        if r["id"] in ids:
            raise Invalid("owner id %s appears twice" % r["id"])
        ids.add(r["id"])
        if (r["layer"], r["ord"]) in keys:
            raise Invalid("layer %s ordinal %d appears twice" % (r["layer"], r["ord"]))
        keys.add((r["layer"], r["ord"]))
    elev = {}
    blayers = base.all("layer")
    if not blayers:
        raise Invalid("the baseline names no layer")
    for b in blayers:
        ln = b["_"][0]
        if ln not in layers:
            raise Invalid("capture has no #layer line for %s" % ln)
        e = lit(layers[ln].get("GetLayerElevationN", "ERR missing"), "%s GetLayerElevationN" % ln)
        mm = lit(layers[ln].get("GetLayerElevation", "ERR missing"), "%s GetLayerElevation" % ln)
        shape(e, (2, None), "%s GetLayerElevationN" % ln)
        shape(mm, (2, None), "%s GetLayerElevation" % ln)
        # GetLayerElevation is in millimetres, GetLayerElevationN in document units (metres).
        if abs(mm[0] / 1000.0 - e[0]) > 1e-9 * max(1.0, abs(e[0])):
            raise Invalid("%s: GetLayerElevation %r and GetLayerElevationN %r disagree"
                          % (ln, mm, e))
        elev[ln] = e[0]
        mine = [r for r in rows if r["layer"] == ln]
        got = {"owners": len(mine), "td24": sum(r["tdtype"] == 24 for r in mine),
               "td84": sum(r["tdtype"] == 84 for r in mine), "elev": e[0]}
        for k, g in got.items():
            if float(b[k]) != g:
                raise Invalid("%s: capture has %s=%s, the baseline has %s" % (ln, k, g, b[k]))
        if sorted(r["ord"] for r in mine) != list(range(len(mine))):
            raise Invalid("%s: owner ordinals are not 0..%d" % (ln, len(mine) - 1))
    extra = sorted({r["layer"] for r in rows} - set(elev))
    if extra:
        raise Invalid("capture has owners on layers the baseline does not name: %s" % extra)
    return elev


# ------------------------------------------------------------------------------ baseline


class Baseline:
    """Lines of `kind word... key=value... : reason`. '#' starts a comment line."""

    def __init__(self, path):
        self.rows = []
        try:
            text = open(path, encoding="utf-8").read()
        except OSError as e:
            raise Invalid("baseline %s: %s" % (path, e))
        for n, line in enumerate(text.split("\n"), 1):
            line = line.strip()
            if not line or line.startswith("#"):
                continue
            head, _, reason = line.partition(" : ")
            words = head.split()
            row = {"kind": words[0], "_": [], "reason": reason.strip(), "line": n}
            for w in words[1:]:
                if "=" in w:
                    k, _, v = w.partition("=")
                    row[k] = v
                else:
                    row["_"].append(w)
            self.rows.append(row)

    def all(self, kind):
        return [r for r in self.rows if r["kind"] == kind]

    def one(self, kind):
        rs = self.all(kind)
        if len(rs) != 1:
            raise Invalid("the baseline needs exactly one %s line, it has %d" % (kind, len(rs)))
        return rs[0]

    def keyed(self, kind):
        """kind lines by their first word. A key that appears twice is refused."""
        out = {}
        for r in self.all(kind):
            if not r["_"]:
                raise Invalid("baseline line %d: a %s line names nothing" % (r["line"], kind))
            k = r["_"][0]
            if k in out:
                raise Invalid("baseline lines %d and %d: two %s lines for %s"
                              % (out[k]["line"], r["line"], kind, k))
            out[k] = r
        return out

    def num(self, kind, key):
        r = self.one(kind)
        try:
            return float(r[key])
        except (KeyError, ValueError):
            raise Invalid("baseline %s line has no number %s" % (kind, key))


# ------------------------------------------------------------------------------ geometry


def app_box(r, elev):
    (x1, y1), (x2, y2) = r["bbox"]
    zc = r["cntr3d"][1]
    d = r["info3d"][2]
    return ((min(x1, x2), min(y1, y2), zc - d / 2.0 + elev),
            (max(x1, x2), max(y1, y2), zc + d / 2.0 + elev))


def rotation(o):
    """R = Rz Ry Rx from Get3DOrientation (ok, x, y, z, mirrored) in degrees. World = R local."""
    x, y, z = (math.radians(a) for a in o[1:4])
    cx, sx, cy, sy, cz, sz = math.cos(x), math.sin(x), math.cos(y), math.sin(y), math.cos(z), math.sin(z)
    return ((cz * cy, cz * sy * sx - sz * cx, cz * sy * cx + sz * sx),
            (sz * cy, sz * sy * sx + cz * cx, sz * sy * cx - cz * sx),
            (-sy, cy * sx, cy * cx))


def rot(R, p):
    return tuple(R[i][0] * p[0] + R[i][1] * p[1] + R[i][2] * p[2] for i in range(3))


def unrot(R, p):
    return tuple(R[0][i] * p[0] + R[1][i] * p[1] + R[2][i] * p[2] for i in range(3))


def points(bodies):
    return [p for b in bodies for rings in b[2] for ring in rings for p in ring]


def cube_box(pts, R):
    loc = [unrot(R, p) for p in pts]
    lo = [min(q[k] for q in loc) for k in range(3)]
    hi = [max(q[k] for q in loc) for k in range(3)]
    cs = [rot(R, c) for c in itertools.product(*zip(lo, hi))]
    return (tuple(min(c[k] for c in cs) for k in range(3)),
            tuple(max(c[k] for c in cs) for k in range(3)))


def union(boxes):
    return (tuple(min(b[0][k] for b in boxes) for k in range(3)),
            tuple(max(b[1][k] for b in boxes) for k in range(3)))


def centre(b):
    return tuple((b[0][k] + b[1][k]) / 2.0 for k in range(3))


def ext(b):
    return tuple(b[1][k] - b[0][k] for k in range(3))


def shift(b, t):
    return tuple(b[0][k] + t[k] for k in range(3)), tuple(b[1][k] + t[k] for k in range(3))


def maxabs(a, b):
    return max(abs(a[k] - b[k]) for k in range(3))


def corner(a, b):
    return max(maxabs(a[0], b[0]), maxabs(a[1], b[1]))


def f3(p):
    return "%.6f %.6f %.6f" % p


# The suffixes the export adds to a design layer's name: its 3D form and its hidden content.
LAYER_SUFFIXES = (" (3D) (hidden)", " (hidden)", " (3D)")


def design_layer(name):
    """The design layer an exported layer belongs to."""
    for suffix in LAYER_SUFFIXES:
        if name.endswith(suffix):
            return name[:-len(suffix)]
    return name


def layer_key(name):
    """The key of an extra line: the first 8 hex digits of the SHA-256 of the design layer's
    UTF-8 name, so the baseline names no layer."""
    return hashlib.sha256(name.encode("utf-8")).hexdigest()[:8]


# The exported layer of each of our solids, by handle, as load_ours read it.
exported_layer = {}


def load_ours(path):
    """Our solids, each on its design layer, whether its layer is on or off. The export puts
    a hidden design layer's solids on switched-off layers, and the reference shows them."""
    solids, verdicts, problems = render.collect(path, all_layers=True)
    exported_layer.clear()
    exported_layer.update((h, ln) for h, ln, _ in solids)
    return [(h, design_layer(ln), faces) for h, ln, faces in solids], verdicts, problems


def by_layer(solids):
    out = {}
    for h, layer, faces in solids:
        out.setdefault(layer, []).append((h, render.box3(faces), faces))
    return out


def solids_ok(label, solids, verdicts, problems):
    if problems:
        raise Invalid("%s: render.collect reported problems: %r" % (label, problems[:5]))
    if verdicts.get("drawn", 0) != len(solids) or set(verdicts) - {"drawn", "drawn through INSERT"}:
        raise Invalid("%s: render.collect verdicts %r; every ACIS record must be drawn"
                      % (label, dict(verdicts)))
    for h, layer, faces in solids:
        for rings in faces:
            for ring in rings:
                for p in ring:
                    finite(p, "%s body %s" % (label, h))


# ------------------------------------------------------------------------------ the check


class Result:
    def __init__(self, out):
        self.out = out
        self.fails = []

    def say(self, s):
        print(s, file=self.out)

    def fail(self, s):
        self.fails.append(s)
        self.say("FAIL  " + s)

    def near(self, label, got, want, tol):
        if abs(got - want) > tol:
            self.fail("%s: measured %.9g, baseline %.9g, tolerance %g" % (label, got, want, tol))


def place(capture, ref, base, res):
    """Phase 1. Returns the groups with their translations. Reads no file of ours."""
    head, layers, rows = capture
    elev = check_header(head, layers, rows, base)
    solids, verdicts, problems = ref
    solids_ok("reference", solids, verdicts, problems)
    refl = by_layer(solids)
    tol_pos = base.num("tol", "pos")
    tol_ext = base.num("tol", "ext_rel")
    sizes = {}
    for g in base.all("group"):
        k = (g["_"][0], int(g["ord"]))
        if k in sizes:
            raise Invalid("baseline line %d: a second group line for %s ord=%d" % ((g["line"],) + k))
        sizes[k] = int(g["bodies"])
    groups = []
    for b in base.all("layer"):
        ln = b["_"][0]
        bodies = refl.get(ln, [])
        if len(bodies) != int(b["bodies"]):
            raise Invalid("%s: the reference has %d bodies, the baseline has %s"
                          % (ln, len(bodies), b["bodies"]))
        i = 0
        for r in sorted((r for r in rows if r["layer"] == ln), key=lambda r: r["ord"]):
            n = sizes.pop((ln, r["ord"]), 1)
            mine = bodies[i:i + n]
            i += n
            if len(mine) != n:
                raise Invalid("%s: owner %s takes %d bodies, %d are left" % (ln, r["id"], n, len(mine)))
            if r["orientation"][4] is not False:
                raise Invalid("owner %s is mirrored (orient3d %r). The cube box is not measured on a "
                              "mirrored owner" % (r["id"], r["orientation"]))
            R = rotation(r["orientation"])
            ab = app_box(r, elev[ln])
            rb = union([m[1] for m in mine])
            cb = cube_box(points(mine), R)
            t = tuple(centre(ab)[k] - centre(cb)[k] for k in range(3))
            groups.append({"owner": r, "layer": ln, "bodies": mine, "app": ab, "ref": rb,
                           "cube": cb, "R": R, "t": t})
        if i != len(bodies):
            raise Invalid("%s: %d owners take %d bodies, the reference has %d"
                          % (ln, len([r for r in rows if r["layer"] == ln]), i, len(bodies)))
    if sizes:
        raise Invalid("baseline group lines name owners that do not exist: %r" % sorted(sizes))
    extra = sorted(set(refl) - {b["_"][0] for b in base.all("layer")})
    if extra:
        raise Invalid("the reference has bodies on layers the baseline does not name: %s" % extra)

    def ext_diff(a, b):
        ea, eb = ext(a), ext(b)
        return max(abs(ea[k] - eb[k]) - tol_ext * max(abs(ea[k]), 1.0) for k in range(3))

    # Extents. A group whose app extent differs from its cube extent needs an extent line.
    # A group whose cube box differs from its geometry box needs a cube line.
    accepted = base.keyed("extent")
    cubes = base.keyed("cube")
    res.say("id\tlayer\ttd\tref\tapp_min\tapp_max\text_maxdiff\tcube_gap\ttranslation")
    for g in groups:
        r = g["owner"]
        d = maxabs(ext(g["app"]), ext(g["cube"]))
        gap = corner(g["cube"], g["ref"])
        g["ext_diff"] = d
        res.say("%s\t%s\t%d\t%s\t%s\t%s\t%.3g\t%.3g\t%s" % (
            r["id"], g["layer"], r["tdtype"], ",".join(m[0] for m in g["bodies"]),
            f3(g["app"][0]), f3(g["app"][1]), d, gap, f3(g["t"])))
        a = accepted.pop(r["id"], None)
        if a is not None:
            res.near("extent %s" % r["id"], d, float(a["diff"]), float(a["tol"]))
            res.say("        extent %s %.9g m accepted: %s" % (r["id"], d, a["reason"]))
        elif ext_diff(g["app"], g["cube"]) > 1e-9:
            res.fail("extent %s: the app extent %s differs from the cube extent %s by %.3g m"
                     % (r["id"], f3(ext(g["app"])), f3(ext(g["cube"])), d))
        a = cubes.pop(r["id"], None)
        if a is not None:
            res.near("cube %s" % r["id"], gap, float(a["corner"]), float(a["tol"]))
            res.say("        cube %s %.9g m accepted: %s" % (r["id"], gap, a["reason"]))
        elif gap > tol_pos:
            res.fail("cube %s: the cube box is %.3g m from the geometry box of %s"
                     % (r["id"], gap, ",".join(m[0] for m in g["bodies"])))
    for oid, a in sorted(accepted.items()):
        res.fail("baseline extent line %s names no owner" % oid)
    for oid, a in sorted(cubes.items()):
        res.fail("baseline cube line %s names no owner" % oid)

    # Owners whose groups pass the box test either way round. Order in the file decides.
    found = {}
    for g, h in itertools.combinations(groups, 2):
        if g["layer"] != h["layer"] or len(g["bodies"]) != len(h["bodies"]):
            continue
        hc = cube_box(points(h["bodies"]), g["R"])
        gc = cube_box(points(g["bodies"]), h["R"])
        if ext_diff(g["app"], hc) <= 1e-9 and ext_diff(h["app"], gc) <= 1e-9:
            swapped = [dict(x) for x in groups]
            for x in swapped:
                if x["owner"] is g["owner"]:
                    x["t"] = tuple(centre(g["app"])[k] - centre(hc)[k] for k in range(3))
                elif x["owner"] is h["owner"]:
                    x["t"] = tuple(centre(h["app"])[k] - centre(gc)[k] for k in range(3))
            found[(g["owner"]["id"], h["owner"]["id"])] = (len(distinct(swapped, tol_pos)),
                                                           same_faces(g, h, tol_pos))
    want = {}
    for a in base.all("ambiguous"):
        if tuple(a["_"][:2]) in want:
            raise Invalid("baseline line %d: a second ambiguous line for %s %s" % ((a["line"],) + tuple(a["_"][:2])))
        want[tuple(a["_"][:2])] = a
    for k, (n, same) in sorted(found.items()):
        same = "yes" if same else "no"
        res.say("ambiguous %s %s: both assignments pass the box test; swapped, %d distinct "
                "translations; same faces after centring: %s" % (k[0], k[1], n, same))
        if k not in want:
            res.fail("ambiguous %s %s has no ambiguous line in the baseline" % k)
            continue
        if want[k].get("distinct_swapped") != str(n):
            res.fail("ambiguous %s %s: %d distinct translations swapped, baseline %s"
                     % (k[0], k[1], n, want[k].get("distinct_swapped")))
        if want[k].get("same_faces") != same:
            res.fail("ambiguous %s %s: same faces %s, baseline %s"
                     % (k[0], k[1], same, want[k].get("same_faces")))
    for k in sorted(set(want) - set(found)):
        res.fail("baseline ambiguous %s %s: the box test now tells them apart" % k)

    sets = distinct(groups, tol_pos)
    shared = sorted(tuple(ids) for _, ids in sets if len(ids) > 1)
    res.say("distinct translations %d" % len(sets))
    for ids in shared:
        res.say("  shared translation: %s" % " ".join(ids))
    res.near("distinct translations", len(sets), base.num("translations", "distinct"), 0)
    want = sorted(tuple(s["_"]) for s in base.all("shared"))
    if shared != want:
        res.fail("owners that share a translation: measured %r, baseline %r" % (shared, want))

    # Per-body views, fixed here from the placed reference body alone. View k reflects the body
    # through its box centre on the axes whose bit is set in k, so that each of the 8 octants
    # faces the render.py eye direction once.
    px = int(base.num("views", "px"))
    for g in groups:
        g["placed"] = []
        for h, box, faces in g["bodies"]:
            moved = [[[render.add(p, g["t"]) for p in ring] for ring in rings] for rings in faces]
            c = centre(shift(box, g["t"]))
            views = []
            for k in range(8):
                s = tuple(-1.0 if k >> i & 1 else 1.0 for i in range(3))
                mf = reflect(moved, c, s)
                window, w, hh = render.fit(render.proj_box([(h, g["layer"], mf)]), px)
                views.append((s, c, window, w, hh, render.draw([(h, g["layer"], mf)], w, hh, window)))
            g["placed"].append((h, moved, views))
    return groups


def reflect(faces, c, s):
    return [[[tuple(c[i] + s[i] * (p[i] - c[i]) for i in range(3)) for p in ring] for ring in rings]
            for rings in faces]

def inconsistent_edges(faces):
    """Count edge uses whose reverse occurs other than once in the body."""
    edges = collections.Counter(
        (a, b) for rings in faces for ring in rings
        for a, b in zip(ring, ring[1:] + ring[:1]))
    return sum(n for (a, b), n in edges.items()
               if a == b or n != 1 or edges[(b, a)] != 1)


def shape_diff(ref_faces, our_faces, views, tol):
    """Vertices, face loops and views of one placed reference body against one of ours."""
    rv = sorted({p for rings in ref_faces for ring in rings for p in ring})
    ov = sorted({p for rings in our_faces for ring in rings for p in ring})
    m = {"ref_vertices": len(rv), "ours_vertices": len(ov), "ref_faces": len(ref_faces),
         "ours_faces": len(our_faces), "inconsistent_edges": inconsistent_edges(our_faces)}
    for i, p in enumerate(rv):
        for q in rv[i + 1:]:
            if q[0] - p[0] > 2 * tol:
                break
            if maxabs(p, q) <= 2 * tol:
                raise Invalid("reference vertices %s and %s are %.3g m apart, within twice tol vertex; "
                              "the vertex map is ambiguous" % (f3(p), f3(q), maxabs(p, q)))
    rid = {p: i for i, p in enumerate(rv)}

    def nearest(p, pts):
        return min((maxabs(p, q), j) for j, q in enumerate(pts))
    oid = {}
    worst = 0.0
    for p in ov:
        d, j = nearest(p, rv)
        worst = max(worst, d)
        oid[p] = j if d <= tol else -1 - len(oid)
    for p in rv:
        worst = max(worst, nearest(p, ov)[0])
    m["vertex"] = worst

    def key(faces, ids):
        out = collections.Counter()
        for rings in faces:
            loops = []
            for ring in rings:
                r = [ids[p] for p in ring]
                k = r.index(min(r))
                loops.append(tuple(r[k:] + r[:k]))
            out[tuple(sorted(loops))] += 1
        return out
    a, b = key(ref_faces, rid), key(our_faces, oid)
    m["unmatched_faces"] = sum(((a - b) + (b - a)).values())
    differ = same = 0
    for s, c, window, w, h, rr in views:
        ro = render.draw([("", "", reflect(our_faces, c, s))], w, h, window)
        n = render.diff_counts(ro, rr)
        differ += n["only_ours"] + n["only_ref"] + n["depth_differs"]
        same += n["same"]
    m["view_differ"], m["view_same"] = differ, same
    return m


def same_faces(g, h, tol):
    """True when every vertex of the reference group g lies within tol of a vertex of h, and the
    reverse, after each group is moved so that its box centre is the origin. Then a swap of g and
    h moves the same faces. Sorted vertex lists are unsafe here: a 1e-12 m difference in x
    reorders two vertices that share x."""
    def pts(x):
        c = centre(x["ref"])
        return {tuple(p[k] - c[k] for k in range(3))
                for _, _, faces in x["bodies"] for rings in faces for ring in rings for p in ring}

    def within(a, b):
        return all(any(maxabs(p, q) <= tol for q in b) for p in a)
    a, b = pts(g), pts(h)
    return within(a, b) and within(b, a)


def distinct(groups, tol):
    out = []
    for g in groups:
        for c in out:
            if maxabs(c[0], g["t"]) <= tol:
                c[1].append(g["owner"]["id"])
                break
        else:
            out.append((g["t"], [g["owner"]["id"]]))
    return out


def compare(groups, ours, base, res):
    """Phase 2. Our bodies against the placed reference bodies, then the scene render."""
    solids, verdicts, problems = ours
    solids_ok("ours", solids, verdicts, problems)
    oursl = by_layer(solids)
    tol_pos = base.num("tol", "pos")
    extras = base.keyed("extra")
    want = {ln: 0 for ln in oursl}
    for b in base.all("layer"):
        want[b["_"][0]] = int(b["bodies"])
    for ln in sorted(want):
        a = extras.pop(layer_key(ln), None)
        more = int(a["bodies"]) if a is not None else 0
        got = len(oursl.get(ln, []))
        if got != want[ln] + more:
            res.fail("layer %s: ours has %d bodies, the reference %d and the baseline accepts %d more"
                     % (layer_key(ln), got, want[ln], more))
            return
        if a is not None:
            res.say("        layer %s: %d bodies the reference does not have, accepted: %s"
                    % (layer_key(ln), more, a["reason"]))
    for k in sorted(extras):
        res.fail("baseline extra line %s names no layer of ours" % k)
    accepted_body = base.keyed("body")
    accepted_owner = base.keyed("ownerbox")
    accepted_shape = base.keyed("shape")
    tol_vertex = base.num("tol", "vertex")
    shapes = []
    k = {}
    moved = []
    res.say("ref\tours\tlayer\tcorner_maxdiff\tours_exported_layer")
    paired = []
    for g in groups:
        ln = g["layer"]
        free = k.setdefault(ln, list(oursl[ln]))
        mvd = [shift(b[1], g["t"]) for b in g["bodies"]]
        mine = []
        for box in mvd:
            j = min(range(len(free)), key=lambda j: corner(box, free[j][1]))
            mine.append(free.pop(j))
        paired += [(h, ln, faces) for h, _, faces in mine]
        best = min(itertools.permutations(range(len(mine))),
                   key=lambda p: max(corner(mvd[i], mine[j][1]) for i, j in enumerate(p)))
        for i, j in enumerate(best):
            rh, oh = g["bodies"][i][0], mine[j][0]
            d = corner(mvd[i], mine[j][1])
            res.say("%s\t%s\t%s\t%.3g\t%s" % (rh, oh, ln, d, exported_layer.get(oh, ln)))
            a = accepted_body.pop(rh, None)
            if a is not None:
                res.near("body %s" % rh, d, float(a["corner"]), float(a["tol"]))
                res.say("        body %s %.9g m accepted: %s" % (rh, d, a["reason"]))
            elif d > tol_pos:
                res.fail("body %s: our body %s is %.3g m from the placed reference body" % (rh, oh, d))
            shapes.append((rh, oh, g["owner"]["id"],
                           shape_diff(g["placed"][i][1], mine[j][2], g["placed"][i][2], tol_vertex)))
        d = corner(g["app"], cube_box(points(mine), g["R"]))
        oid = g["owner"]["id"]
        a = accepted_owner.pop(oid, None)
        if a is not None:
            res.near("ownerbox %s" % oid, d, float(a["corner"]), float(a["tol"]))
            res.say("        ownerbox %s %.9g m accepted: %s" % (oid, d, a["reason"]))
        elif d > tol_pos:
            res.fail("ownerbox %s: the app box is %.3g m from the box of our bodies" % (oid, d))
        for h, box, faces in g["bodies"]:
            moved.append((h, ln, [[[render.add(p, g["t"]) for p in ring] for ring in rings]
                                  for rings in faces]))
    res.say("shape\tref\tours\towner\tvertices\tvertex_maxdiff\tfaces\tunmatched_faces"
            "\tview_px_same\tview_px_differ")
    for rh, oh, oid, m in shapes:
        res.say("shape\t%s\t%s\t%s\t%d/%d\t%.3g\t%d/%d\t%d\t%d\t%d" % (
            rh, oh, oid, m["ref_vertices"], m["ours_vertices"], m["vertex"], m["ref_faces"],
            m["ours_faces"], m["unmatched_faces"], m["view_same"], m["view_differ"]))
        if m["inconsistent_edges"]:
            res.fail("shape %s: our body %s has %d inconsistent directed edge uses"
                     % (rh, oh, m["inconsistent_edges"]))
        a = accepted_shape.pop(rh, None)
        if a is not None:
            for k in ("ours_vertices", "ours_faces", "unmatched_faces", "view_differ"):
                if k not in a:
                    raise Invalid("baseline shape line %s has no %s" % (rh, k))
                res.near("shape %s %s" % (rh, k), m[k], float(a[k]), 0)
            res.near("shape %s vertex" % rh, m["vertex"], float(a["vertex"]), float(a["tol"]))
            res.say("        shape %s accepted: %s" % (rh, a["reason"]))
            continue
        bad = []
        if m["ours_vertices"] != m["ref_vertices"]:
            bad.append("%d vertices, the reference has %d" % (m["ours_vertices"], m["ref_vertices"]))
        if m["vertex"] > tol_vertex:
            bad.append("a vertex %.3g m from the nearest vertex of the other body" % m["vertex"])
        if m["ours_faces"] != m["ref_faces"]:
            bad.append("%d faces, the reference has %d" % (m["ours_faces"], m["ref_faces"]))
        if m["unmatched_faces"]:
            bad.append("%d faces without an equal face in the other body" % m["unmatched_faces"])
        if m["view_differ"]:
            bad.append("%d of %d view pixels differ" % (m["view_differ"],
                                                        m["view_differ"] + m["view_same"]))
        if bad:
            res.fail("shape %s: our body %s has %s" % (rh, oh, "; ".join(bad)))
    for h in sorted(accepted_shape):
        res.fail("baseline shape line %s names no reference body" % h)
    for h in sorted(accepted_body):
        res.fail("baseline body line %s names no reference body" % h)
    for h in sorted(accepted_owner):
        res.fail("baseline ownerbox line %s names no owner" % h)

    s = base.one("scene")
    window = render.proj_box(moved)
    window, w, h = render.fit(window, int(s["px"]))
    ro = render.draw(paired, w, h, window)
    rr = render.draw(moved, w, h, window)
    c = render.diff_counts(ro, rr)
    got = {"w": w, "h": h, "only_ours": c["only_ours"], "only_ref": c["only_ref"],
           "depth_differs": c["depth_differs"], "same": c["same"]}
    res.say("scene %dx%d px, %.6g m/px, window %.6f %.6f %.6f %.6f" % ((w, h, rr.s) + window))
    res.say("scene silhouette-only-ours %d  silhouette-only-ref %d  depth-differs %d  same %d"
            % (got["only_ours"], got["only_ref"], got["depth_differs"], got["same"]))
    for key, v in got.items():
        if key not in s:
            raise Invalid("baseline scene line has no %s" % key)
        res.near("scene %s" % key, v, float(s[key]), float(s["tol"]))


def sha256(path):
    h = hashlib.sha256()
    try:
        with open(path, "rb") as f:
            for chunk in iter(lambda: f.read(1 << 20), b""):
                h.update(chunk)
    except OSError as e:
        raise Invalid("%s: %s" % (path, e))
    return h.hexdigest()


def run(capture_path, ref_path, ours_load, base_path, out=sys.stdout, ref_solids=None):
    """Return 0, 1 or 2. ours_load is called after phase 1. ref_solids, when given, replaces
    reading REF.dxf (the mutation tests load it once)."""
    res = Result(out)
    try:
        base = Baseline(base_path)
        for kind, path in (("capture", capture_path), ("reference", ref_path)):
            want = base.one(kind).get("sha256")
            if not want:
                raise Invalid("the baseline %s line has no sha256" % kind)
            got = sha256(path)
            if got != want:
                raise Invalid("%s %s has sha256 %s, the baseline has %s" % (kind, path, got, want))
        capture = read_capture(capture_path)
        ref = ref_solids if ref_solids is not None else render.collect(ref_path)
        groups = place(capture, ref, base, res)
        res.say("placement fixed for %d owners from the app capture and the reference only"
                % len(groups))
        compare(groups, ours_load(), base, res)
    except Invalid as e:
        res.say("INVALID  %s" % e)
        return 2
    for r in base.all("note"):
        res.say("note: %s" % r["reason"])
    if res.fails:
        res.say("solid-placement: %d measurement(s) differ from %s" % (len(res.fails), base_path))
        return 1
    res.say("solid-placement: every measurement equals %s." % base_path)
    return 0


def main(argv):
    if len(argv) != 5:
        print(__doc__, file=sys.stderr)
        return 2
    cap, ref, ours, base = argv[1:]
    if not os.path.isfile(ours):
        print("INVALID  our DXF %s is not a file" % ours)
        return 2
    return run(cap, ref, lambda: load_ours(ours), base)


if __name__ == "__main__":
    sys.exit(main(sys.argv))
