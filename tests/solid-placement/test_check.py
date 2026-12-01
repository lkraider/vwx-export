#!/usr/bin/env python3
"""Tests for tools/solid-placement-check.py on synthetic inputs.

Usage: test_check.py SCRATCH_DIR

SCRATCH_DIR must be an empty directory that the caller made for this run. run.sh makes it with
mktemp -d under $TMPDIR and hands it to discard afterwards. This file writes only there.

Each case prints `ok <name>` or `FAIL <name>` and the last line is `<n> failed`.
"""
import os
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
CHECK = os.path.join(HERE, "..", "..", "tools", "solid-placement-check.py")
sys.path.insert(0, HERE)
import fixture  # noqa: E402
from fixture import Scene  # noqa: E402

FAILS = []
SCENE_RE = re.compile(r"^scene (\d+)x(\d+) px.*\nscene silhouette-only-ours (\d+)  "
                      r"silhouette-only-ref (\d+)  depth-differs (\d+)  same (\d+)$", re.M)


def base_scene():
    s = Scene([("LA", 2.5), ("LB", 0.0)])
    # Asymmetric boxes: every extent differs from the others on the same body.
    s.owner("LA", 24, [((0.0, 0.0, 0.0), (1.0, 2.0, 3.0))], (100.25, -200.5, 0.75))
    s.owner("LA", 84, [((0.0, 0.0, 0.0), (0.5, 0.25, 1.5))], (103.0, -198.0, 0.0))
    s.owner("LB", 84, [((0.0, 0.0, 0.0), (1.0, 1.0, 0.5)), ((1.0, 0.0, 0.0), (1.5, 0.4, 2.0))],
            (98.0, -202.0, 1.25))
    s.owner("LB", 24, [((-1.0, -1.0, 0.0), (0.3, 0.7, 0.2))], (101.0, -203.5, 0.0))
    return s


def check(label, cond, detail=""):
    print("%s %s%s" % ("ok  " if cond else "FAIL", label, ": " + detail if detail else ""))
    if not cond:
        FAILS.append(label)


class Case:
    """One directory of inputs. Fields may be replaced before run()."""

    def __init__(self, scratch, name, scene):
        self.d = os.path.join(scratch, name)
        os.mkdir(self.d)
        self.scene = scene
        self.capture = scene.capture_text()
        self.ref = scene.ref_solids()
        self.ours = scene.our_solids()
        self.extra = []
        self.counts = None
        self.layers = None
        self.capture_sha = None

    def run(self):
        cap = fixture.write(os.path.join(self.d, "capture.tsv"), self.capture)
        ref = os.path.join(self.d, "ref.dxf")
        fixture.sab.dxf(ref, self.ref)
        ours = os.path.join(self.d, "ours.dxf")
        fixture.sab.dxf(ours, self.ours)
        base = os.path.join(self.d, "baseline.txt")
        fixture.write(base, self.scene.baseline_text(self.capture_sha or fixture.sha(cap),
                                                     fixture.sha(ref), self.counts or POSITIVE,
                                                     self.extra, self.layers))
        p = subprocess.run([sys.executable, CHECK, cap, ref, ours, base],
                           capture_output=True, text=True)
        self.out = p.stdout + p.stderr
        fixture.write(os.path.join(self.d, "check.out"), self.out)
        return p.returncode


def expect(case, label, rc, pattern=None):
    got = case.run()
    detail = "exit %d" % got
    good = got == rc
    if pattern:
        m = re.search(pattern, case.out, re.M)
        good = good and m is not None
        detail += ", output %s /%s/" % ("matches" if m else "lacks", pattern)
    if not good:
        detail += "\n" + "\n".join("      " + l for l in case.out.splitlines()[-6:])
    check(label, good, detail)


POSITIVE = None


def main(scratch):
    global POSITIVE
    # The positive case. The scene counts come from a first run with a placeholder baseline.
    # The test then requires zero only-ours, only-ref and depth-differs pixels, because our
    # bodies are the reference bodies moved by the app translations.
    c = Case(scratch, "measure", base_scene())
    c.counts = (200, 200, 0, 0, 0, 0)
    rc = c.run()
    m = SCENE_RE.search(c.out)
    if not m:
        check("positive scene measured", False, c.out[-400:])
        return 1
    w, h, oo, orf, dd, same = map(int, m.groups())
    check("positive scene: our bodies cover the placed reference bodies",
          rc == 1 and (oo, orf, dd) == (0, 0, 0) and same > 1000,
          "exit %d, only ours %d, only ref %d, depth %d, same %d" % (rc, oo, orf, dd, same))
    POSITIVE = (w, h, 0, 0, 0, same)

    c = Case(scratch, "positive", base_scene())
    expect(c, "positive: asymmetric boxes, layer elevation 2.5 m, nonzero translations, "
              "a two-body group, spline reference and plane ours", 0,
           r"^solid-placement: every measurement equals ")
    check("positive: placement is fixed before our DXF is read",
          0 <= c.out.find("placement fixed for 4 owners") < c.out.find("ref\tours\tlayer"))
    check("positive: four distinct translations", "distinct translations 4" in c.out)

    # Mutations of the measured inputs. Each must fail.
    c = Case(scratch, "move-our-body", base_scene())
    c.ours = c.scene.our_solids(nudge=(0, (0.05, 0.0, 0.0)))
    expect(c, "mutation: one of our bodies moved 0.05 m in x", 1, r"^FAIL  body 1000: our body 3000")

    c = Case(scratch, "move-our-body-z", base_scene())
    c.ours = c.scene.our_solids(nudge=(3, (0.0, 0.0, 0.01)))
    expect(c, "mutation: one body of the two-body group moved 0.01 m in z", 1,
           r"^FAIL  body 1003")

    c = Case(scratch, "drop-our-body", base_scene())
    c.ours = c.scene.our_solids(drop=2)
    expect(c, "mutation: one of our bodies dropped", 1, r"^FAIL  layer [0-9a-f]{8}: ours has 2 bodies, the reference 3 ")

    rows = base_scene().rows()
    c = Case(scratch, "remove-owner", base_scene())
    c.capture = c.scene.capture_text(rows=rows[1:])
    expect(c, "mutation: placement removed, owner row deleted", 2, r"^INVALID  LA: capture has owners=1")

    r = [list(x) for x in rows]
    r[0][7] = "ERR AttributeError module 'vs' has no attribute 'GetBBox'"
    c = Case(scratch, "remove-bbox", base_scene())
    c.capture = c.scene.capture_text(rows=r)
    expect(c, "mutation: placement removed, GetBBox is an app error", 2, r"bbox is an app error")

    r = [list(x) for x in rows]
    (x1, y1), (x2, y2) = ((100.25, -198.5), (101.25, -200.5))
    r[0][7] = fixture.fmt(((x1 + 0.05, y1), (x2 + 0.05, y2)))
    c = Case(scratch, "alter-app-centre", base_scene())
    c.capture = c.scene.capture_text(rows=r)
    expect(c, "mutation: app centre of owner 1.1 moved 0.05 m in x", 1, r"^FAIL  body 1000")

    c = Case(scratch, "alter-pixels", base_scene())
    c.counts = POSITIVE[:5] + (POSITIVE[5] + 1,)
    expect(c, "mutation: expected same pixel count plus one", 1, r"^FAIL  scene same: measured")

    c = Case(scratch, "alter-only-ours", base_scene())
    c.counts = POSITIVE[:2] + (1,) + POSITIVE[3:]
    expect(c, "mutation: expected only-ours pixel count 1", 1, r"^FAIL  scene only_ours")

    # Layer elevation. The rows stay; the #layer lines say 3.0 m in place of 2.5 m. The check
    # adds the elevation to Get3DCntr z, so every LA body moves 0.5 m in z.
    s = Scene([("LA", 3.0), ("LB", 0.0)])
    s.owners = base_scene().owners
    c = Case(scratch, "layer-elevation", base_scene())
    c.capture = s.capture_text(rows=rows)
    c.layers = s.layers
    expect(c, "layer elevation: a 0.5 m change in GetLayerElevationN moves the LA bodies", 1,
           r"^FAIL  body 1000: our body 3000 is 0\.5 m")

    c = Case(scratch, "elevation-units", base_scene())
    c.capture = c.capture.replace("GetLayerElevation\t(2500.0, 0.0)", "GetLayerElevation\t(2.5, 0.0)")
    expect(c, "malformed: GetLayerElevation (mm) disagrees with GetLayerElevationN (m)", 2,
           r"GetLayerElevation .* disagree")

    # An asymmetric box rotated 90 degrees about z has its x and y extents exchanged.
    r = [list(x) for x in rows]
    r[0][7] = fixture.fmt(((99.75, -199.0), (101.75, -200.0)))
    c = Case(scratch, "swapped-extent", base_scene())
    c.capture = c.scene.capture_text(rows=r)
    expect(c, "asymmetric box: app x and y extents exchanged", 1, r"^FAIL  extent 1\.1")

    # Malformed captures and inputs: exit 2.
    def malformed(name, label, text, pattern):
        c = Case(scratch, name, base_scene())
        c.capture = text(c.capture)
        expect(c, "malformed: " + label, 2, pattern)

    malformed("view", "the view is not the top view",
              lambda t: t.replace("#view\t(0.0, -0.0, 0.0,", "#view\t(-90.0, 0.0, 0.0,"),
              r"not.*top view|GetBBox gives world x and y only in the top view")
    malformed("no-view", "no #view line", lambda t: re.sub(r"#view\t[^\n]*\n", "", t),
              r"has no #view line")
    malformed("units", "document units are millimetres",
              lambda t: t.replace("0.0254, m,  sq m", "25.4, mm,  sq mm"), r"needs metres")
    malformed("origin", "user origin is not (0, 0)",
              lambda t: t.replace("#origin\t(0.0, 0.0)", "#origin\t(10.0, 0.0)"), r"#origin is")
    malformed("nan", "a nan coordinate",
              lambda t: t.replace("100.25, -198.5", "nan, -198.5", 1), r"non-finite")
    malformed("inf", "an inf extent", lambda t: t.replace("(2.0, 1.0, 3.0)", "(2.0, inf, 3.0)", 1),
              r"non-finite")
    malformed("short-row", "a row with a field missing",
              lambda t: t.replace("\tnone\t\t(", "\tnone\t(", 1), r"fields, expected")
    malformed("text-bbox", "a bbox that is not a number tuple",
              lambda t: t.replace("((100.25, -198.5)", "((east, -198.5)", 1), r"does not parse")
    malformed("bad-columns", "the column line is renamed",
              lambda t: t.replace("\tbbox\t", "\tbox\t"), r"the column line is")
    malformed("dup-id", "two owners with one id",
              lambda t: t.replace("\n1.2\t", "\n1.1\t"), r"owner id 1\.1 appears twice")
    malformed("dup-ord", "two owners with one ordinal",
              lambda t: re.sub(r"\n(1\.2\tLA\t[^\t]*\t)1\t", r"\n\g<1>0\t", t),
              r"ordinal 0 appears twice")
    malformed("error-head", "an #ERROR line", lambda t: t + "#ERROR\tTraceback | NameError\n",
              r"holds an error")
    malformed("tdtype", "a type other than 24 or 84",
              lambda t: re.sub(r"\n(1\.1\tLA\t[^\t]*\t0\t)24\t", r"\n\g<1>71\t", t), r"tdtype 71")
    malformed("orient", "Get3DOrientation failed",
              lambda t: t.replace("(True, 0.0, -0.0, 0.0, False)", "(False, 0.0, 0.0, 0.0, False)", 1),
              r"orient3d did not succeed")
    malformed("no-layer-line", "a layer the baseline names has no #layer line",
              lambda t: re.sub(r"#layer\tLB\t[^\n]*\n", "", t), r"no #layer line for LB")
    malformed("wrong-file", "the capture comes from another document",
              lambda t: t.replace("#file\tsynthetic.vwx", "#file\tother.vwx"), r"capture file is")

    c = Case(scratch, "capture-hash", base_scene())
    c.capture_sha = "0" * 64
    expect(c, "malformed: the capture hash differs from the baseline", 2, r"capture .* has sha256")

    c = Case(scratch, "missing-ref-record", base_scene())
    c.ref = c.ref[:-1]
    expect(c, "malformed: the reference holds one body fewer than the baseline", 2,
           r"LB: the reference has 2 bodies, the baseline has 3")

    c = Case(scratch, "renderer-problem", base_scene())
    c.ours = c.ours[:-1]
    # A 3DSOLID with no ACDSRECORD is a renderer problem in our DXF.
    cap = fixture.write(os.path.join(c.d, "capture.tsv"), c.capture)
    ref = os.path.join(c.d, "ref.dxf")
    fixture.sab.dxf(ref, c.ref)
    ours = os.path.join(c.d, "ours.dxf")
    fixture.sab.dxf(ours, c.ours, missing=[("3FFF", "LB")])
    base = fixture.write(os.path.join(c.d, "baseline.txt"),
                         c.scene.baseline_text(fixture.sha(cap), fixture.sha(ref), POSITIVE))
    p = subprocess.run([sys.executable, CHECK, cap, ref, ours, base], capture_output=True, text=True)
    check("malformed: our DXF holds a 3DSOLID that render.py cannot read",
          p.returncode == 2 and "render.collect reported problems" in p.stdout
          and p.stdout.find("placement fixed") < p.stdout.find("INVALID"),
          "exit %d %s" % (p.returncode, p.stdout.strip().splitlines()[-1:]))

    p = subprocess.run([sys.executable, CHECK, cap, ref, os.path.join(c.d, "absent.dxf"), base],
                       capture_output=True, text=True)
    check("malformed: our DXF is absent", p.returncode == 2, "exit %d" % p.returncode)
    p = subprocess.run([sys.executable, CHECK, cap, ref], capture_output=True, text=True)
    check("usage: two arguments", p.returncode == 2, "exit %d" % p.returncode)

    # Ambiguous groups: two LB owners with equal extents.
    def twins():
        s = base_scene()
        s.owner("LB", 24, [((0.0, 0.0, 0.0), (0.6, 0.6, 0.6))], (105.0, -205.0, 0.0))
        s.owner("LB", 24, [((0.0, 0.0, 0.0), (0.6, 0.6, 0.6))], (107.0, -205.0, 0.0))
        return s
    line = "ambiguous 2.3 2.4 distinct_swapped=6 same_faces=yes : synthetic"
    c = Case(scratch, "ambiguous-measure", twins())
    c.counts = (200, 200, 0, 0, 0, 0)
    c.extra = [line]
    c.run()
    m = SCENE_RE.search(c.out)
    twin_counts = tuple(map(int, m.groups())) if m else (0,) * 6
    c = Case(scratch, "ambiguous-listed", twins())
    c.counts, c.extra = twin_counts, [line]
    expect(c, "ambiguous: equal-extent owners listed in the baseline", 0,
           r"^ambiguous 2\.3 2\.4: both assignments pass the box test; swapped, 6 distinct "
           r"translations; same faces after centring: yes")
    c = Case(scratch, "ambiguous-unlisted", twins())
    c.counts = twin_counts
    expect(c, "ambiguous: equal-extent owners with no baseline line", 1,
           r"^FAIL  ambiguous 2\.3 2\.4 has no ambiguous line")
    c = Case(scratch, "ambiguous-stale", base_scene())
    c.extra = ["ambiguous 1.1 1.2 distinct_swapped=4 same_faces=no : synthetic"]
    expect(c, "ambiguous: a listed pair that the box test tells apart", 1,
           r"^FAIL  baseline ambiguous 1\.1 1\.2")

    # An accepted extent difference must be measured at its value, and fails when it goes away.
    c = Case(scratch, "accepted-extent-gone", base_scene())
    c.extra = ["extent 1.1 diff=0.000471 tol=2e-6 : synthetic"]
    expect(c, "accepted extent: the line fails when the difference is absent", 1,
           r"^FAIL  extent 1\.1: measured 0")

    # same_faces on two equal boxes whose shared x values differ by 1e-12 m. A sorted vertex
    # list orders these two boxes differently.
    import importlib.util
    spec = importlib.util.spec_from_file_location("spc", CHECK)
    spc = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(spc)

    def group(verts):
        faces = [[[verts[i] for i in f]] for f in fixture.sab.box((0, 0, 0), (1, 1, 1))[1]]
        b = spc.render.box3(faces)
        return {"ref": b, "bodies": [("X", "L", faces)]}
    v = fixture.sab.box((0.0, 0.0, 0.0), (1.0, 2.0, 3.0))[0]
    # x = 0 becomes -1e-12 at z = 0 and +1e-12 at z = 3. Sorted, (0, 2, 0) then comes before
    # (0, 0, 3) in the noisy box and after it in the exact box.
    noisy = [(x + (1e-12 if z > 0 else -1e-12) if x == 0.0 else x, y, z) for x, y, z in v]
    other = fixture.sab.box((0.0, 0.0, 0.0), (1.0, 2.0, 3.001))[0]
    check("same_faces: equal boxes with 1e-12 m noise are the same, a 1 mm change is not",
          spc.same_faces(group(v), group(noisy), 1e-6) and not spc.same_faces(group(v), group(other), 1e-6))

    hardening(scratch)

    print("%d failed" % len(FAILS))
    return 1 if FAILS else 0


ANGLES = (90.05398450606478, 4.543335523124649e-08, -66.31512844773985)   # a measured owner


def hidden_scene():
    """base_scene plus, on LB, a large box (2.3) that encloses a rotated wedge (2.4). The wedge
    profile leaves a local cube corner empty, and the angles are those of a measured owner.
    The scene render cannot see the wedge."""
    s = base_scene()
    s.owner("LB", 84, [((-3.0, -3.0, -3.0), (3.0, 3.0, 3.0))], (110.0, -210.0, 3.0))
    s.owner("LB", 24, None, (110.0, -210.0, 3.0), local=fixture.wedge(), angles=ANGLES)
    return s


def measure(scratch, name, scene, extra=()):
    """The scene counts of scene, from a run with a placeholder baseline."""
    c = Case(scratch, name, scene)
    c.counts = (200, 200, 0, 0, 0, 0)
    c.extra = list(extra)
    c.run()
    m = SCENE_RE.search(c.out)
    return tuple(map(int, m.groups())) if m else (0,) * 6


def hardening(scratch):
    s = hidden_scene()
    wedge = s.owners[-1]
    gap = s.cube_gap(wedge)
    cube = "cube 2.4 corner=%.12g tol=1e-9 : synthetic" % gap
    counts = measure(scratch, "hidden-measure", hidden_scene(), [cube])
    check("cube: the 9.2 angles leave the wedge cube box %.6g m beyond its geometry box" % gap,
          1e-4 < gap < 1e-3, "gap %g" % gap)

    def case(name, scene=None):
        c = Case(scratch, name, scene or hidden_scene())
        c.counts, c.extra = counts, [cube]
        return c

    c = case("hidden-positive")
    expect(c, "cube: rotated wedge centred on the app cube box, with its cube line", 0,
           r"^        cube 2\.4 .* accepted")
    check("cube: the wedge body corner is within tol pos after cube centring",
          re.search(r"^1006\t3006\tLB\t(\S+)\t", c.out, re.M) is not None and
          float(re.search(r"^1006\t3006\tLB\t(\S+)\t", c.out, re.M).group(1)) < 1e-6)
    check("hidden: the scene render sees no wedge pixel",
          re.search(r"^shape\t1006\t3006\t2\.4\t8/8\t", c.out, re.M) is not None
          and counts[2:5] == (0, 0, 0))

    c = case("cube-line-missing")
    c.extra = []
    expect(c, "cube: the omitted cube corner without a cube line fails", 1, r"^FAIL  cube 2\.4")

    c = case("cube-line-dup")
    c.extra = [cube, cube]
    expect(c, "baseline: a repeated cube line is refused", 2, r"two cube lines for 2\.4")
    c = case("extent-line-dup")
    c.extra = [cube, "extent 1.1 diff=0 tol=1 : synthetic", "extent 1.1 diff=0 tol=1 : synthetic"]
    expect(c, "baseline: a repeated extent line is refused", 2, r"two extent lines for 1\.1")
    c = case("group-line-dup")
    c.extra = [cube, "group LB ord=1 bodies=1 : synthetic", "group LB ord=1 bodies=1 : synthetic"]
    expect(c, "baseline: a repeated group line is refused", 2, r"second group line for LB ord=1")

    ours = hidden_scene().our_parts()

    def encode(parts):
        return [(h, ln, fixture.sab.body(v, f)) for h, ln, v, f in parts]

    def changed(name, label, change, pattern, rc=1):
        c = case(name)
        parts = [[h, ln, list(v), [list(x) for x in f]] for h, ln, v, f in ours]
        change(parts)
        c.ours = encode(parts)
        expect(c, label, rc, pattern)
        return c

    # The wedge's app box comes from its cube. Centring on the geometry box instead moves
    # the reference by half the gap. Our body emitted at that position must fail.
    def emit_shift(parts):
        parts[6][2] = [(p[0] + gap / 2, p[1], p[2]) for p in parts[6][2]]
    changed("emitted-translation", "translation: our wedge emitted gap/2 off in x fails",
            emit_shift, r"^FAIL  body 1006")

    def about_centre(parts, k, fn):
        v = parts[k][2]
        c = tuple((min(p[i] for p in v) + max(p[i] for p in v)) / 2 for i in range(3))
        parts[k][2] = [fn(p, c) for p in v]

    def rot180(parts):
        about_centre(parts, 6, lambda p, c: (2 * c[0] - p[0], 2 * c[1] - p[1], p[2]))
    c = changed("hidden-rot180", "hidden: our wedge turned 180 degrees inside its box fails",
                rot180, r"^FAIL  shape 1006: our body 3006 has .*vertex")
    check("hidden: the rot180 wedge leaves the scene counts unchanged",
          "scene silhouette-only-ours 0  silhouette-only-ref 0  depth-differs 0  same %d" % counts[5]
          in c.out)

    def mirror(parts):
        about_centre(parts, 6, lambda p, c: (2 * c[0] - p[0], p[1], p[2]))
    changed("hidden-mirror", "hidden: our wedge mirrored in x inside its box fails", mirror,
            r"^FAIL  shape 1006: our body 3006 has .*vertex")

    def one_vertex(parts):
        v = parts[6][2]
        v[3] = (v[3][0], v[3][1], v[3][2] + 2e-6)
    changed("hidden-vertex", "hidden: one wedge vertex moved 2e-6 m in z fails", one_vertex,
            r"^FAIL  shape 1006: our body 3006 has a vertex 2e-06 m")

    def drop_face(parts):
        parts[6][3] = parts[6][3][1:]
    changed("drop-face", "faces: one wedge face dropped fails", drop_face,
            r"^FAIL  shape 1006: .*5 faces, the reference has 6")

    def split_face(parts):
        a, b, c_, d = parts[0][3][1]
        parts[0][3][1:2] = [[a, b, c_], [a, c_, d]]
    changed("split-face", "faces: a box face split in two over the same vertices fails",
            split_face, r"^FAIL  shape 1000: .*7 faces, the reference has 6; 3 faces without")

    def reverse_loop(parts):
        parts[0][3][0] = parts[0][3][0][::-1]
    changed("reverse-loop", "faces: one loop reversed over the same vertices fails",
            reverse_loop, r"^FAIL  shape 1000: our body 3000 has 2 faces without an equal face")

    c = case("accepted-reverse-loop")
    parts = [[h, ln, list(v), [list(x) for x in f]] for h, ln, v, f in ours]
    reverse_loop(parts)
    c.ours = encode(parts)
    c.extra.append("shape 1000 ours_vertices=8 ours_faces=6 unmatched_faces=2 "
                   "view_differ=0 vertex=0 tol=1e-9 : synthetic reversed loop")
    expect(c, "faces: an accepted shape count still rejects a reversed loop", 1,
           r"^FAIL  shape 1000: our body 3000 has .*inconsistent directed edge uses")

    def off_plane(parts):
        parts[0][3][2] = [0, 1, 6, 4]
    changed("malformed-loop", "faces: a loop whose points leave its plane is refused",
            off_plane, r"render.collect reported problems.*off its", rc=2)

    c = case("unsupported-ours")
    c.ours = [(h, ln, fixture.sab.body(v, f, surface_override={0: "cone-surface"}) if h == "3006"
               else fixture.sab.body(v, f)) for h, ln, v, f in ours]
    expect(c, "unsupported: a cone surface in our wedge is refused", 2,
           r"render.collect reported problems.*cone-surface")
    c = case("unsupported-ref")
    c.ref = [(h, ln, fixture.sab.body(v, f, style="spline", twist=1) if h == "1006" else b)
             for (h, ln, b), (v, f) in zip(c.ref, [p for o in hidden_scene().owners
                                                    for p in hidden_scene().parts(o)])]
    expect(c, "unsupported: a non-planar spline face in the reference is refused", 2,
           r"render.collect reported problems.*not planar")

    def swap_order(parts):
        parts[5], parts[6] = parts[6], parts[5]
    # Our bodies pair with the reference by position, so our file order does not matter.
    changed("assignment-order", "assignment: our file order of owners 2.3 and 2.4 exchanged passes",
            swap_order, r"^solid-placement: every measurement equals", rc=0)

    # Capture evidence about the wedge orientation.
    rows = hidden_scene().rows()

    def capture_case(name, label, field, rc, pattern):
        c = case(name)
        r = [list(x) for x in rows]
        r[-1][10] = field
        c.capture = c.scene.capture_text(rows=r)
        expect(c, label, rc, pattern)
    capture_case("orient-zero", "capture: wedge angles replaced by 0 fail the cube extent",
                 "(True, 0.0, -0.0, 0.0, False)", 1, r"^FAIL  extent 2\.4")
    capture_case("orient-mirror", "capture: a mirrored owner is refused",
                 "(True, %r, %r, %r, True)" % ANGLES, 2, r"owner 2\.4 is mirrored")
    capture_case("orient-nan", "capture: a nan orientation angle is refused",
                 "(True, nan, 0.0, 0.0, False)", 2, r"non-finite")
    capture_case("orient-short", "capture: an orientation with 4 fields is refused",
                 "(True, 0.0, 0.0, False)", 2, r"orient3d did not succeed")

    # Reference vertices closer than twice tol vertex make the vertex map ambiguous.
    c = case("ref-close-vertices")
    v, f = fixture.sab.box((0.0, 0.0, 0.0), (1.0, 2.0, 3.0))
    v = v + [(0.5, 0.0, 0.0), (0.5 + 1e-6, 0.0, 0.0)]
    f = [[0, 3, 2, 1], [4, 5, 6, 7], [0, 8, 9, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]]
    c.ref = [(h, ln, fixture.sab.body(v, f, style="spline")) if h == "1000" else (h, ln, b)
             for h, ln, b in c.ref]
    expect(c, "reference: two vertices 1e-6 m apart are refused", 2, r"vertex map is ambiguous")



if __name__ == "__main__":
    if len(sys.argv) != 2 or not os.path.isdir(sys.argv[1]) or os.listdir(sys.argv[1]):
        print(__doc__, file=sys.stderr)
        sys.exit(2)
    sys.exit(main(sys.argv[1]))
