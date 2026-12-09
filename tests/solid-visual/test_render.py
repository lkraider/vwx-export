#!/usr/bin/env python3
"""Tests for tools/lib/solid-visual/render.py on synthetic DXF files.

Usage: test_render.py SCRATCH_DIR

SCRATCH_DIR must be an empty directory that the caller made for this run. run.sh makes it
with mktemp -d under $TMPDIR and hands it to discard afterwards. This file writes only there.
"""
import importlib.util
import math
import os
import random
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
RENDER = os.path.join(HERE, "..", "..", "tools", "lib", "solid-visual", "render.py")
sys.path.insert(0, HERE)
import sab  # noqa: E402

LO, HI = (5.0, 3.0, 0.0), (7.0, 4.0, 0.75)
CENTRE = tuple((a + b) / 2 for a, b in zip(LO, HI))


def run(scratch, name, ours, ref=None, extra=()):
    prefix = os.path.join(scratch, name)
    cmd = [sys.executable, RENDER, ours, prefix] + (["--ref", ref] if ref else []) + list(extra)
    p = subprocess.run(cmd, capture_output=True, text=True)
    counts = {}
    for scope in ("scene", "solids"):
        m = re.search(r"^%s silhouette-only-ours (\d+)  silhouette-only-ref (\d+)  "
                      r"depth-differs (\d+)  same (\d+)" % scope, p.stdout, re.M)
        if m:
            counts[scope] = tuple(int(x) for x in m.groups())
    return p, counts


def rotate_z(verts, deg, c):
    a = math.radians(deg)
    ca, sa = math.cos(a), math.sin(a)
    return [(c[0] + (x - c[0]) * ca - (y - c[1]) * sa, c[1] + (x - c[0]) * sa + (y - c[1]) * ca, z)
            for x, y, z in verts]


def write(scratch, name, solids, **kw):
    path = os.path.join(scratch, name + ".dxf")
    sab.dxf(path, solids, **kw)
    return path


FAILS = []


def check(label, cond, detail):
    print("%s %s: %s" % ("ok  " if cond else "FAIL", label, detail))
    if not cond:
        FAILS.append(label)


def main(scratch):
    v, f = sab.box(LO, HI)
    ref = write(scratch, "ref", [("A1", "L", sab.body(v, f))])

    # Positive: the same body renders with no difference, in both encodings.
    p, c = run(scratch, "same", write(scratch, "same", [("B1", "L", sab.body(v, f))]), ref)
    check("identity plane/plane", p.returncode == 0 and c["scene"][:3] == (0, 0, 0) and c["scene"][3] > 0,
          "exit %d scene %s" % (p.returncode, c.get("scene")))
    p, c = run(scratch, "spline", write(scratch, "spline", [("B1", "L", sab.body(v, f, style="spline"))]), ref)
    check("identity spline/plane", p.returncode == 0 and c["scene"][:3] == (0, 0, 0) and c["scene"][3] > 0,
          "exit %d scene %s" % (p.returncode, c.get("scene")))

    # Body transform record: vertices at the origin, translation in the transform.
    v0, _ = sab.box((0, 0, 0), tuple(h - l for h, l in zip(HI, LO)))
    tr = (((1, 0, 0), (0, 1, 0), (0, 0, 1)), LO, 1.0)
    p, c = run(scratch, "xform", write(scratch, "xform", [("B1", "L", sab.body(v0, f, transform=tr))]), ref)
    check("body transform applied", p.returncode == 0 and c["scene"][:3] == (0, 0, 0),
          "exit %d scene %s" % (p.returncode, c.get("scene")))

    # INSERT: a block holding the box at its base point, inserted at LO, and rotated by 90
    # degrees against the same box rotated directly.
    blk = [("BLK", (0.0, 0.0, 0.0), [("C1", "L", sab.body(v0, f))])]
    p, c = run(scratch, "insert", write(scratch, "insert", [], blocks=blk,
                                         inserts=[("BLK", LO, 0.0, "L")]), ref)
    check("INSERT translation applied", p.returncode == 0 and c["scene"][:3] == (0, 0, 0),
          "exit %d scene %s" % (p.returncode, c.get("scene")))
    vr = rotate_z(v0, 90, (0, 0, 0))
    vr = [(x + LO[0], y + LO[1], z + LO[2]) for x, y, z in vr]
    ref90 = write(scratch, "ref90", [("A1", "L", sab.body(vr, f))])
    p, c = run(scratch, "insert90", write(scratch, "insert90", [], blocks=blk,
                                           inserts=[("BLK", LO, 90.0, "L")]), ref90)
    check("INSERT rotation applied", p.returncode == 0 and c["scene"][:3] == (0, 0, 0),
          "exit %d scene %s" % (p.returncode, c.get("scene")))

    # Negative mutations. Each must give ink or depth differences in the scene comparison.
    mutations = [
        ("translation 0.1", [(x + 0.1, y, z) for x, y, z in v], f),
        ("rotation 5 deg", rotate_z(v, 5, CENTRE), f),
        ("size x1.05", [tuple(c0 + 1.05 * (q - c0) for q, c0 in zip(pt, CENTRE)) for pt in v], f),
        ("top face removed", v, [x for k, x in enumerate(f) if k != 1]),
    ]
    for label, mv, mf in mutations:
        name = re.sub(r"\W+", "_", label)
        p, c = run(scratch, name, write(scratch, name, [("B1", "L", sab.body(mv, mf))]), ref)
        s = c.get("scene", (0, 0, 0, 0))
        check("mutation detected: " + label, p.returncode == 0 and sum(s[:3]) > 0,
              "scene only_ours %d only_ref %d depth_differs %d same %d" % s)
        if "solids" in c:
            print("     solids (centred) only_ours %d only_ref %d depth_differs %d same %d" % c["solids"])

    # A pair tile moves both solids by the reference centre, so a translation inside the box
    # tolerance shows in the tile.
    p, c = run(scratch, "tile_translation",
               write(scratch, "tile_translation", [("B1", "L", sab.body([(x + 0.1, y, z) for x, y, z in v], f))]), ref)
    check("pair tile sees a translation", "paired 1 of 1" in p.stdout and sum(c["solids"][:3]) > 0,
          "solids %s" % (c.get("solids"),))

    # Pairing is by world box over all layers. A box farther than the tolerance stays unpaired.
    v2, _ = sab.box((20.0, 3.0, 0.0), (21.0, 4.0, 1.0))
    two = write(scratch, "two", [("A1", "M", sab.body(v, f)), ("A2", "M", sab.body(v2, f))])
    p, c = run(scratch, "pair", write(scratch, "pair", [("B1", "L", sab.body(v, f)),
                                                         ("B2", "L", sab.body([(x + 3, y, z) for x, y, z in v2], f))]), two)
    check("world-box pairing across layers", re.search(r"^solids paired 1 of 2 reference, only ref 1, only ours 1", p.stdout, re.M)
          and re.search(r"^only ref A2 ", p.stdout, re.M) and re.search(r"^only ours B2 ", p.stdout, re.M)
          and c["solids"][:3] == (0, 0, 0),
          [l for l in p.stdout.splitlines() if l.startswith(("solids paired", "only"))])

    # A layer written through a rotated frame, as Vectorworks writes some documents: q = M^T p + t.
    a, b = math.radians(30), math.radians(10)
    rz = [[math.cos(a), -math.sin(a), 0], [math.sin(a), math.cos(a), 0], [0, 0, 1]]
    rx = [[1, 0, 0], [0, math.cos(b), -math.sin(b)], [0, math.sin(b), math.cos(b)]]
    mt = [[sum(rz[i][k] * rx[k][j] for k in range(3)) for j in range(3)] for i in range(3)]
    t = (-812.5, 40.25, -2690.0)
    def to_ref(vs):
        return [tuple(sum(mt[i][j] * p[j] for j in range(3)) + t[i] for i in range(3)) for p in vs]
    boxes = [sab.box((0, 0, 0), (40, 20, 10)), sab.box((300, 50, 0), (330, 90, 25)),
             sab.box((-200, 400, 0), (-150, 410, 60)), sab.box((100, -300, 5), (180, -260, 15))]
    o = write(scratch, "frame-ours", [("F%d" % k, "Furn", sab.body(vs, fs)) for k, (vs, fs) in enumerate(boxes)])
    r = write(scratch, "frame-ref", [("R%d" % k, "0", sab.body(to_ref(vs), fs)) for k, (vs, fs) in enumerate(boxes)])
    frames = os.path.join(scratch, "frames.tsv")
    m = [mt[j][i] for i in range(3) for j in range(3)]
    with open(frames, "w", encoding="utf-8") as fh:
        fh.write("Furn\tm=%s\tt=%s\n" % (",".join(repr(x) for x in m), ",".join(repr(x) for x in t)))
    p, c = run(scratch, "frame", o, r, ["--frames", frames])
    check("layer frame fitted and matching the frame file",
          re.search(r"^frame 'Furn' fitted from 4 of 4 matched solids, .* agrees$", p.stdout, re.M)
          and re.search(r"^frames differ 0  not fitted 0$", p.stdout, re.M)
          and re.search(r"^solids paired 4 of 4 reference", p.stdout, re.M)
          and re.search(r"^layer 'Furn' paired 4 of 4 ours$", p.stdout, re.M),
          [l for l in p.stdout.splitlines() if l.startswith(("frame", "solids paired", "layer"))])
    p, c = run(scratch, "frame-none", o, r)
    check("layer frame fitted against no frame file differs",
          re.search(r"^frame 'Furn' fitted from 4 of 4 .* identity .* differs$", p.stdout, re.M)
          and re.search(r"^frames differ 1  not fitted 0$", p.stdout, re.M),
          [l for l in p.stdout.splitlines() if l.startswith("frame")])

    # Rejections: exit 1 and the handle on stdout.
    p, c = run(scratch, "missing", write(scratch, "missing", [("B1", "L", sab.body(v, f))],
                                         missing=[("DEAD", "L")]))
    check("missing body rejected", p.returncode == 1 and re.search(r"unsupported DEAD .*no ACDSRECORD", p.stdout),
          "exit %d: %s" % (p.returncode, [l for l in p.stdout.splitlines() if "DEAD" in l]))
    p, c = run(scratch, "cone", write(scratch, "cone", [("C0", "L", sab.body(v, f, surface_override={2: "cone-surface"}))]))
    check("unsupported surface rejected", p.returncode == 1 and re.search(r"unsupported C0 .*surface cone-surface", p.stdout),
          "exit %d: %s" % (p.returncode, [l for l in p.stdout.splitlines() if "C0" in l]))
    p, c = run(scratch, "twist", write(scratch, "twist", [("C7", "L", sab.body(v, f, style="spline", twist=3))]), ref)
    # The twisted net leaves the face's straight edges off its surface, so the loop cannot be
    # put in uv.
    check("face with its edges off its surface drawn from the 3D loop",
          p.returncode == 0 and re.search(r"^ours methods edge-loop 1  planar 5$", p.stdout, re.M)
          and c["scene"][:3] == (0, 0, 0),
          "exit %d: %s scene %s" % (p.returncode, [l for l in p.stdout.splitlines() if "methods" in l], c.get("scene")))

    # A curved sheet trimmed to a triangle of its uv square, against the same triangle as
    # 2048 plane facets. The surface is the parabolic cylinder z = 2u(1 - u), x = 2u, y = v.
    def S(u, w):
        return (2 * u, w, 2 * u * (1 - u))
    surf = (2, 1, [(0.0, 2), (1.0, 2)], [(0.0, 1), (1.0, 1)],
            [[(0, 0, 0), (1, 0, 1), (2, 0, 0)], [(0, 1, 0), (1, 1, 1), (2, 1, 0)]])
    lin = [(0.0, 1), (1.0, 1)]
    quad = [(0.0, 2), (1.0, 2)]
    tri = [(2, quad, [(0, 0, 0), (1, 0, 1), (2, 0, 0)], [(0, 0), (1, 0)]),
           (1, lin, [(2, 0, 0), (2, 1, 0)], [(1, 0), (1, 1)]),
           (2, quad, [(2, 1, 0), (1, 0.5, 1), (0, 0, 0)], [(1, 1), (0, 0)])]
    square = [(2, quad, [(0, 0, 0), (1, 0, 1), (2, 0, 0)], [(0, 0), (1, 0)]),
              (1, lin, [(2, 0, 0), (2, 1, 0)], [(1, 0), (1, 1)]),
              (2, quad, [(2, 1, 0), (1, 1, 1), (0, 1, 0)], [(1, 1), (0, 1)]),
              (1, lin, [(0, 1, 0), (0, 0, 0)], [(0, 1), (0, 0)])]
    N = 32
    fv, ff = [], []
    key = {}
    for i in range(N + 1):
        for j in range(i + 1):
            key[(i, j)] = len(fv)
            fv.append(S(i / N, j / N))
    for i in range(N):
        for j in range(i + 1):
            ff.append([key[(i, j)], key[(i + 1, j)], key[(i + 1, j + 1)]])
            if j < i:
                ff.append([key[(i, j)], key[(i + 1, j + 1)], key[(i, j + 1)]])
    facets = write(scratch, "facets", [("F1", "L", sab.body(fv, ff))])
    p, c = run(scratch, "trim", write(scratch, "trim", [("T1", "L", sab.sheet(surf, tri))]), facets)
    s_ = c.get("scene", (0, 0, 0, 1))
    check("curved face trimmed by its pcurves", p.returncode == 0
          and re.search(r"^ours methods uv-pcurve 1$", p.stdout, re.M) and sum(s_[:3]) <= 0.02 * s_[3],
          "exit %d methods %s scene %s" % (p.returncode, re.findall(r"^ours methods .*", p.stdout, re.M), s_))
    p, c = run(scratch, "trim_proj", write(scratch, "trim_proj", [("T1", "L", sab.sheet(surf, tri, pcurves=False))]), facets)
    s_ = c.get("scene", (0, 0, 0, 1))
    check("curved face trimmed by projected loop points", p.returncode == 0
          and re.search(r"^ours methods uv-projected 1$", p.stdout, re.M) and sum(s_[:3]) <= 0.02 * s_[3],
          "exit %d methods %s scene %s" % (p.returncode, re.findall(r"^ours methods .*", p.stdout, re.M), s_))
    p, c = run(scratch, "untrimmed", write(scratch, "untrimmed", [("T1", "L", sab.sheet(surf, square))]), facets)
    s_ = c.get("scene", (0, 0, 0, 1))
    check("mutation detected: the untrimmed square against the triangle", p.returncode == 0 and s_[0] >= 0.3 * s_[3],
          "scene %s" % (s_,))

    # A closed surface whose trim loop crosses its periodic seam and a singular pole:
    # 1) A bilinear cone sheet (u in [0, 1] closed, v = 0 collapsed to the apex (0, 0, 1)):
    #    its two seam coedges meet at v = 0 with u = 0 and u = 1.
    cone_row1 = [(1, 0, 0), (0, 1, 0), (-1, 0, 0), (0, -1, 0), (1, 0, 0)]
    cone_surf = (1, 1, [(0.0, 1), (0.25, 1), (0.5, 1), (0.75, 1), (1.0, 1)], lin,
                 [[(0, 0, 1)] * 5, cone_row1])
    cone_loop = [
        (1, lin, [(0, 0, 1), (1, 0, 0)], [(0.0, 0.0), (0.0, 1.0)]),
        (1, [(0.0, 1), (0.25, 1), (0.5, 1), (0.75, 1), (1.0, 1)], cone_row1, [(0.0, 1.0), (1.0, 1.0)]),
        (1, lin, [(1, 0, 0), (0, 0, 1)], [(1.0, 1.0), (1.0, 0.0)]),
    ]
    cone_ref = write(scratch, "cone_ref", [("C1", "L", sab.body(
        [(0, 0, 1)] + cone_row1[:-1], [[0, 1, 2], [0, 2, 3], [0, 3, 4], [0, 4, 1]]))])
    p, c = run(scratch, "seam_pole", write(scratch, "seam_pole", [("T1", "L", sab.sheet(cone_surf, cone_loop, closed=(2, 0)))]), cone_ref)
    s_ = c.get("scene", (0, 0, 0, 1))
    check("curved face trimmed across a singular pole", p.returncode == 0
          and re.search(r"^ours methods uv-pcurve 1$", p.stdout, re.M) and sum(s_[:3]) <= 0.02 * s_[3],
          "exit %d methods %s scene %s" % (p.returncode, re.findall(r"^ours methods .*", p.stdout, re.M), s_))

    # 2) A prism sheet closed in u whose loop wraps across the u = 0 / u = 1 seam (u in [0.75, 1.25],
    #    the two quarters adjacent to the seam), with pcurves split at the seam and by projection.
    prism_row0 = [(1, 0, 0), (0, 1, 0), (-1, 0, 0), (0, -1, 0), (1, 0, 0)]
    prism_row1 = [(x, y, 1) for x, y, _ in prism_row0]
    prism_surf = (1, 1, [(0.0, 1), (0.25, 1), (0.5, 1), (0.75, 1), (1.0, 1)], lin,
                  [prism_row0, prism_row1])
    seam_win = [
        (1, [(0.0, 1), (0.5, 1), (1.0, 1)], [(0, -1, 0), (1, 0, 0), (0, 1, 0)], [(0.75, 0.0), (1.25, 0.0)]),
        (1, lin, [(0, 1, 0), (0, 1, 1)], [(0.25, 0.0), (0.25, 1.0)]),
        (1, [(0.0, 1), (0.5, 1), (1.0, 1)], [(0, 1, 1), (1, 0, 1), (0, -1, 1)], [(0.25, 1.0), (-0.25, 1.0)]),
        (1, lin, [(0, -1, 1), (0, -1, 0)], [(0.75, 1.0), (0.75, 0.0)]),
    ]
    win_ref = write(scratch, "win_ref", [("W1", "L", sab.body(
        [(0, -1, 0), (1, 0, 0), (0, 1, 0), (0, -1, 1), (1, 0, 1), (0, 1, 1)],
        [[0, 1, 4, 3], [1, 2, 5, 4]]))])
    p, c = run(scratch, "seam_wrap", write(scratch, "seam_wrap", [("T1", "L", sab.sheet(prism_surf, seam_win, closed=(2, 0)))]), win_ref)
    s_ = c.get("scene", (0, 0, 0, 1))
    check("curved face trimmed across a periodic seam", p.returncode == 0
          and re.search(r"^ours methods uv-pcurve 1$", p.stdout, re.M) and sum(s_[:3]) <= 0.02 * s_[3],
          "exit %d methods %s scene %s" % (p.returncode, re.findall(r"^ours methods .*", p.stdout, re.M), s_))
    p, c = run(scratch, "seam_wrap_proj", write(scratch, "seam_wrap_proj", [("T1", "L", sab.sheet(prism_surf, seam_win, pcurves=False, closed=(2, 0)))]), win_ref)
    s_ = c.get("scene", (0, 0, 0, 1))
    check("curved face trimmed across a periodic seam by projection", p.returncode == 0
          and re.search(r"^ours methods uv-projected 1$", p.stdout, re.M) and sum(s_[:3]) <= 0.02 * s_[3],
          "exit %d methods %s scene %s" % (p.returncode, re.findall(r"^ours methods .*", p.stdout, re.M), s_))
    # The raster.zig library against the Python Raster.face, draw and diff_counts. The faces
    # include holes, half-pixel corners, edge-on faces, faces outside the canvas and a shift.
    spec = importlib.util.spec_from_file_location("solid_render", RENDER)
    rm = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(rm)
    lib = rm.raster_lib()
    rnd = random.Random(7)
    def tri():
        return [[tuple(rnd.uniform(-4, 4) for _ in range(3)) for _ in range(3)]]
    def half(p):
        return tuple(round(x * 4) / 4 for x in p)
    sq = [[(0, 0, 0), (2, 0, 0), (2, 2, 0), (0, 2, 0)], [(0.5, 0.5, 0), (0.5, 1.5, 0), (1.5, 1.5, 0), (1.5, 0.5, 0)]]
    edge_on = [[(0, 0, 0), (1, 1, 0), (1, 1, 1)]]
    far = [[(90, 0, 0), (91, 0, 0), (91, 1, 0)]]
    solids_a = [("A", "L", [tri() for _ in range(40)] + [sq, edge_on, far])]
    solids_b = [("B", "L", [[[half(p) for p in r] for r in tri()] for _ in range(40)] + [sq])]
    bad = []
    for name, solids, size, shift in (("random", solids_a, (61, 47), None), ("quarter", solids_b, (64, 64), None),
                                      ("shift", solids_a, (50, 70), (0.25, -0.5, 0.125))):
        window = rm.proj_box(solids)
        got = rm.draw(solids, size[0], size[1], window, shift)
        rm._lib[:] = [None]
        want = rm.draw(solids, size[0], size[1], window, shift)
        rm._lib[:] = [lib]
        if got.shade != want.shade or got.depth.tobytes() != want.depth.tobytes():
            bad.append(name + " draw")
        if not want.shade.count(0) < len(want.shade):
            bad.append(name + " empty")
    window = rm.proj_box(solids_b)
    a = rm.draw(solids_a, 61, 47, window)
    b = rm.draw(solids_b, 61, 47, window, (0.05, 0.0, 0.0))
    W_ = 70
    out_lib, out_py = bytearray(W_ * 50 * 3), bytearray(W_ * 50 * 3)
    c_lib = rm.diff_counts(a, b, out_lib, 3, 2, W_)
    rm._lib[:] = [None]
    c_py = rm.diff_counts(a, b, out_py, 3, 2, W_)
    rm._lib[:] = [lib]
    if c_lib != c_py or out_lib != out_py or len(c_py) < 4:
        bad.append("diff %s %s" % (dict(c_lib), dict(c_py)))
    check("raster library gives the Python pixels", lib is not None and not bad,
          "no raster library (zig or VWX_TMP_DEFAULT missing)" if lib is None else "differs: %s" % (bad or "none"))

    for png in ("same-scene-ours.png", "same-scene-ref.png", "same-scene-diff.png",
                "same-solids-diff.png"):
        path = os.path.join(scratch, png)
        check("png written " + png, os.path.isfile(path) and open(path, "rb").read(8) == b"\x89PNG\r\n\x1a\n",
              path)
    print("%d failed" % len(FAILS))
    return 1 if FAILS else 0


if __name__ == "__main__":
    if len(sys.argv) != 2 or not os.path.isdir(sys.argv[1]) or os.listdir(sys.argv[1]):
        print(__doc__, file=sys.stderr)
        sys.exit(2)
    sys.exit(main(sys.argv[1]))
