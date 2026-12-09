#!/usr/bin/env python3
"""Selftest of tools/render-dxf.py on DXFs this script writes into a directory it made.

Each case states what the renderer must do and fails when it does not:

  known-types     every type in a file of all handled types is in the tally, exit 0
  unknown-type    a HELIX record is UNACCOUNTED and the exit status is 1
  dropped-hatch   the same renderer with its HATCH handler removed reports the HATCH
                  as UNACCOUNTED and exits 1: a renderer that drops a family is caught
  wipeout-order   a WIPEOUT after a LINE hides it; a WIPEOUT before the LINE does not
  insert          a block drawn through INSERT with rotation 90 and scale 2 lands where
                  the transform puts it, and nested INSERTs reach the inner block
  bulge           an LWPOLYLINE with bulge 1 between (0,0) and (2,0) reaches y = -1
  unreached       an entity in a block that no INSERT names is listed as not drawn
  empty-insert    an INSERT of a block with no entities is listed as not drawn
  empty-dimension a DIMENSION whose block has no entities is listed as not drawn
  ink-per-type    each record of the known-types file that is counted as drawn puts ink on
                  a canvas when it is rendered alone (WIPEOUT is a mask: wipeout-order)
  hollow-handler  a HATCH handler that emits nothing and sets no reason leaves the HATCH
                  UNACCOUNTED, and a LINE handler that emits a blank text item fails
                  ink-per-type: a handler cannot count a record as drawn by itself
  3dface-edges    a 3DFACE with group 70 = 15 is not drawn, and 70 = 1 drops edge 1 only
  polyface-edges  a polyface face with every index negative is not drawn, and one negative
                  index drops the edge that starts at that vertex only
  hidden          group 60 = 1, a layer that is off and a frozen layer each give their
                  reason, and so does an ATTRIB with flag 1
  hidden-insert   a LINE in a block whose only INSERT is on a layer that is off is listed
                  with that reason
  attdef-model    an ATTDEF in model space draws its tag
  sortents        a SORTENTSTABLE is counted in the tally
  tilt-insert     a 3D POLYLINE in a block placed by an INSERT with an extrusion normal,
                  rotation, scales and a nonzero insertion point lands where the DXF rules put
                  each point, and a point's z moves its plan position (tilt-z-moves-plan)
  near-z          the same with a normal inside the arbitrary-axis 1/64 branch, pointing down
  reflection      the same with negative 41 and 43
  nested-tilt     a tilted INSERT inside a mirrored and tilted INSERT composes both
  default-normal  an INSERT without 210/220/230 and one with (0, 0, 1) give the same points
  bad-normal      a zero-length or nonfinite normal draws nothing and names the reason
  segment-order   reversing endpoints preserves every pixel in all octants
  segment-clip    fractional and clipped endpoints preserve reversal equality
  raster-helper   tools/lib/raster/raster.zig gives the bbox() and the draw() pixels of the
                  Python functions, for the known-types file and for a list with nested refs,
                  half-pixel ends, clipped lines, masks and both text paths. It fails when zig
                  is missing or when the helper refuses a list
  segment-move    a translated segment changes the rendered pixels
  rgb-colour      equal ink with different colours has a positive RGB difference
  rgb-identical   equal colours and positions have zero RGB difference
  rgb-size        unequal canvas dimensions are rejected

Usage: tests/render/selftest.py   (prints one line per case, exits 1 on a failure)
"""
import importlib.util
import io
import math
import os
import shutil
import subprocess
import sys
import tempfile
from contextlib import redirect_stderr, redirect_stdout

HERE = os.path.dirname(os.path.abspath(__file__))
TOOL = os.path.join(HERE, "..", "..", "tools", "render-dxf.py")


def load():
    spec = importlib.util.spec_from_file_location("render_dxf", TOOL)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def dxf(entities, blocks=(), layers=(), objects=()):
    """A DXF with a LAYER table, the given blocks and the given ENTITIES records.
    Each record is (type, [(code, value), ...]). Each layer is (name, colour, flags): a negative
    colour turns the layer off, and flag 1 freezes it. Each object is an OBJECTS type name."""
    out = ["0", "SECTION", "2", "HEADER", "0", "ENDSEC",
           "0", "SECTION", "2", "TABLES", "0", "TABLE", "2", "LAYER",
           "0", "LAYER", "2", "0", "70", "0", "62", "7"]
    for name, aci, flags in layers:
        out += ["0", "LAYER", "2", name, "70", str(flags), "62", str(aci)]
    out += ["0", "ENDTAB", "0", "ENDSEC", "0", "SECTION", "2", "BLOCKS"]
    for name, base, ents in blocks:
        out += ["0", "BLOCK", "8", "0", "2", name, "70", "0",
                "10", str(base[0]), "20", str(base[1]), "30", "0"]
        for t, codes in ents:
            out += ["0", t]
            for c, v in codes:
                out += [str(c), str(v)]
        out += ["0", "ENDBLK", "8", "0"]
    out += ["0", "ENDSEC", "0", "SECTION", "2", "ENTITIES"]
    for t, codes in entities:
        out += ["0", t]
        for c, v in codes:
            out += [str(c), str(v)]
    out += ["0", "ENDSEC"]
    if objects:
        out += ["0", "SECTION", "2", "OBJECTS"]
        for t in objects:
            out += ["0", t, "5", "1F"]
        out += ["0", "ENDSEC"]
    out += ["0", "EOF"]
    return "\n".join(out) + "\n"


def line(x0, y0, x1, y1):
    return ("LINE", [(8, "0"), (10, x0), (20, y0), (30, 0), (11, x1), (21, y1), (31, 0)])


def wipeout(x, y, size):
    return ("WIPEOUT", [(8, "0"), (10, x), (20, y), (30, 0), (11, size), (21, 0), (31, 0),
                        (12, 0), (22, size), (32, 0), (13, 1), (23, 1), (280, 1), (71, 1),
                        (91, 2), (14, -0.5), (24, -0.5), (14, 0.5), (24, 0.5)])


ALL = [
    line(0, 0, 10, 0),
    ("POINT", [(8, "0"), (10, 1), (20, 1), (30, 0)]),
    ("CIRCLE", [(8, "0"), (10, 5), (20, 5), (30, 0), (40, 1)]),
    ("ARC", [(8, "0"), (10, 5), (20, 5), (30, 0), (40, 2), (50, 0), (51, 90)]),
    ("ELLIPSE", [(8, "0"), (10, 3), (20, 3), (30, 0), (11, 1), (21, 0), (31, 0), (40, 0.5),
                 (41, 0), (42, 6.283185307)]),
    ("LWPOLYLINE", [(8, "0"), (90, 2), (70, 0), (10, 0), (20, 0), (42, 1), (10, 2), (20, 0)]),
    ("POLYLINE", [(8, "0"), (66, 1), (10, 0), (20, 0), (30, 0), (70, 1)]),
    ("VERTEX", [(8, "0"), (10, 0), (20, 0), (30, 0)]),
    ("VERTEX", [(8, "0"), (10, 1), (20, 0), (30, 0)]),
    ("VERTEX", [(8, "0"), (10, 1), (20, 1), (30, 0)]),
    ("SEQEND", [(8, "0")]),
    ("SOLID", [(8, "0"), (10, 0), (20, 0), (30, 0), (11, 1), (21, 0), (31, 0),
               (12, 0), (22, 1), (32, 0), (13, 1), (23, 1), (33, 0)]),
    ("3DFACE", [(8, "0"), (10, 0), (20, 0), (30, 0), (11, 1), (21, 0), (31, 1),
                (12, 1), (22, 1), (32, 1), (13, 0), (23, 1), (33, 0)]),
    ("MESH", [(8, "0"), (100, "AcDbSubDMesh"), (71, 2), (72, 0), (91, 0), (92, 3),
              (10, 0), (20, 0), (30, 0), (10, 2), (20, 0), (30, 0), (10, 0), (20, 2), (30, 1),
              (93, 4), (90, 3), (90, 0), (90, 1), (90, 2), (94, 0), (95, 0), (90, 0)]),
    ("HATCH", [(8, "0"), (10, 0), (20, 0), (30, 0), (2, "SOLID"), (70, 1), (71, 0), (91, 1),
               (92, 2), (72, 0), (73, 1), (93, 3), (10, 0), (20, 0), (10, 4), (20, 0),
               (10, 4), (20, 4), (97, 0), (75, 0), (76, 1), (98, 0)]),
    ("TEXT", [(8, "0"), (10, 0), (20, 8), (30, 0), (40, 1), (1, "AB")]),
    ("MTEXT", [(8, "0"), (10, 0), (20, 9), (30, 0), (40, 1), (71, 1), (1, "X\\PY")]),
    ("SPLINE", [(8, "0"), (70, 8), (71, 2), (72, 6), (73, 3), (40, 0), (40, 0), (40, 0),
                (40, 1), (40, 1), (40, 1), (10, 0), (20, 0), (30, 0), (10, 1), (20, 2), (30, 0),
                (10, 2), (20, 0), (30, 0)]),
    wipeout(8, 8, 1),
    ("3DSOLID", [(8, "0"), (100, "AcDbModelerGeometry"), (70, 1)]),
    ("VIEWPORT", [(8, "0"), (67, 1), (10, 0), (20, 0), (30, 0)]),
    ("INSERT", [(8, "0"), (2, "B"), (10, 20), (20, 0), (30, 0)]),
    ("INSERT", [(8, "0"), (66, 1), (2, "B"), (10, 30), (20, 0), (30, 0)]),
    ("ATTRIB", [(8, "0"), (10, 30), (20, 0), (30, 0), (40, 1), (1, "val"), (2, "TAG"), (70, 0)]),
    ("SEQEND", [(8, "0")]),
    ("DIMENSION", [(8, "0"), (2, "*D1"), (10, 0), (20, 0), (30, 0)]),
    ("ATTDEF", [(8, "0"), (10, 0), (20, 12), (30, 0), (40, 1), (1, "v"), (2, "MTAG"), (70, 0)]),
]
ALL_BLOCKS = [("B", (0, 0), [line(0, 0, 1, 1),
                             ("ATTDEF", [(8, "0"), (10, 0), (20, 0), (30, 0), (40, 1),
                                         (1, "v"), (2, "TAG"), (70, 0)])]),
              ("*D1", (0, 0), [line(0, 14, 6, 14)])]


def units(records):
    """The records split into one list per top-level record, with each VERTEX, ATTRIB and
    SEQEND kept with the POLYLINE or INSERT before it."""
    out = []
    for rec in records:
        if rec[0] in ("VERTEX", "ATTRIB", "SEQEND") and out:
            out[-1].append(rec)
        else:
            out.append([rec])
    return out


def run(mod, path, out=None):
    buf = io.StringIO()
    with redirect_stdout(buf):
        rc = mod.main([path, out] if out else [path, "--tally-only"])
    return rc, buf.getvalue()


def main():
    mod = load()
    tmp = tempfile.mkdtemp(prefix="render-selftest-")
    made = []
    fails = 0

    def write(name, text):
        p = os.path.join(tmp, name)
        with open(p, "w", encoding="utf-8") as fh:
            fh.write(text)
        made.append(p)
        return p

    def case(name, ok, detail=""):
        nonlocal fails
        print("  %s  %s%s" % ("ok  " if ok else "FAIL", name, ("  " + detail) if detail else ""))
        if not ok:
            fails += 1

    def pixels(a, b):
        cv = mod.Canvas(7, 7)
        cv.seg(*a, *b, (0, 0, 0))
        return cv.px

    def reversals(values):
        points = [(x, y) for x in values for y in values]
        for a in points:
            for b in points:
                if pixels(a, b) != pixels(b, a):
                    return False, repr((a, b))
        return True, str(len(points) ** 2) + " segments"

    ok, detail = reversals(range(7))
    case("segment-order", ok, detail)
    ok, detail = reversals((-3, -0.5, 0, 1.5, 3.25, 6, 8.5))
    case("segment-clip", ok, detail)
    original = pixels((0, 0), (6, 3))
    case("segment-move", original != pixels((0, 1), (6, 4)) and any(c != 255 for c in original))

    black = mod.Canvas(7, 7)
    green = mod.Canvas(7, 7)
    black.seg(0, 0, 6, 3, (0, 0, 0))
    green.seg(0, 0, 6, 3, (190, 219, 120))
    rgb_image, rgb_count = mod.colour_difference(black, green)
    case("rgb-colour", black.ink() == green.ink() == rgb_count == 7 and
         rgb_image.px[:3] == b"\xff\x00\xff")
    _, rgb_count = mod.colour_difference(black, black)
    case("rgb-identical", rgb_count == 0)
    try:
        mod.colour_difference(black, mod.Canvas(8, 7))
        rejected = False
    except ValueError:
        rejected = True
    case("rgb-size", rejected)

    # known-types
    p = write("all.dxf", dxf(ALL, ALL_BLOCKS))
    png = os.path.join(tmp, "all.png")
    made.append(png)
    rc, out = run(mod, p, png)
    types = {t for t, _ in ALL} | {"ATTDEF"}
    missing = [t for t in sorted(types) if ("type %-12s" % t) not in out]
    # The file has no hidden layer, no flag and no empty block. These records are the ones that
    # the tool does not draw by design. A handler that gives any other record a reason fails.
    want = sorted([
        "not-drawn 3DSOLID           1  ACIS body: the record holds no outline, and tools/acis.py "
        "points are body-local",
        "not-drawn ATTDEF            1  ATTDEF in a block: each INSERT draws its own ATTRIB",
        "not-drawn VIEWPORT          1  paper space (group 67 = 1): not in the model view"])
    reasons = sorted(ln.strip() for ln in out.splitlines() if ln.strip().startswith("not-drawn"))
    extra = [ln for ln in reasons if ln not in want]
    case("known-types", rc == 0 and not missing and "unaccounted 0" in out and reasons == want and
         os.path.getsize(png) > 0,
         "exit %d, missing from the tally: %s, other not-drawn: %s" % (
             rc, missing or "none", extra or "none"))

    # raster-helper
    exe = mod.raster_tool()
    d = mod.Dxf(p)
    w = mod.Walk(d)
    w.run()
    rot = ((0.0, -2.0, 0.0, 1.25), (2.0, 0.0, 0.0, -0.5), (0.0, 0.0, 1.0, 0.0))
    shear = ((1.0, 0.5, 0.0, 3.0), (0.0, 1.0, 0.2, 0.0), (0.0, 0.0, 1.0, 0.0))
    inner = [("line", [(0, 0, 0), (2.5, 0.5, 0)], (10, 20, 30)),
             ("fill", [[(0, 0, 0), (1, 0, 0), (1, 1, 0)], [(0.2, 0.2, 0), (0.4, 0.2, 0), (0.3, 0.6, 0)]],
              (200, 0, 0)),
             ("text", "Ab 1 ", (0.0, 0.0, 0.0), (0.4, 0.0, 0.0), (0.0, 0.6, 0.0), (0, 90, 0))]
    mid = [("ref", inner, shear, 3), ("mask", [[(0, 0, 0), (0.5, 0, 0), (0.5, 0.5, 0)]])]
    items = [("line", [(-50.0, 0.5, 0.0), (50.0, 4.5, 0.0)], (0, 0, 0)), ("line", [(1.5, 2.5, 0.0)], (0, 0, 9)),
             ("ref", mid, rot, 4), ("ref", inner, rot, 3),
             ("text", "tiny", (0.0, 9.0, 0.0), (0.01, 0.0, 0.0), (0.0, 0.01, 0.0), (5, 5, 5)),
             ("line", [(0.03125, 0.09375, 0.0), (2.15625, 1.03125, 0.0), (0.15625, 3.21875, 0.0)], (1, 2, 3))]
    bad = []
    scratch = tempfile.mkdtemp(prefix="render-raster-selftest-")
    for nm, lst in (("known-types", w.items), ("list", items)):
        r = mod.Raster(exe, lst, scratch, nm)
        box = mod.bbox(lst)
        if r.bbox() != box:
            bad.append("%s bbox" % nm)
        # In the 80-pixel window, s is 16 and the 1/32 ends of the last line fall on half pixels.
        for win, size in ((box, 64), (box, 200), ((0.0, 0.0, 3.0, 2.0), 97), ((0.0, 0.0, 4.0, 4.0), 80)):
            if r.draw(win, size).px != mod.draw(lst, win, size).px:
                bad.append("%s draw %s %d" % (nm, win, size))
        if not r.exe:
            bad.append("%s refused" % nm)
    for name in os.listdir(scratch):
        os.remove(os.path.join(scratch, name))
    os.rmdir(scratch)
    case("raster-helper", exe is not None and not bad,
         "not built: %s" % mod.raster_build.reason if exe is None else "differs: %s" % (bad or "none"))

    # raster-reason: a failed build names the compiler's first line, not a missing zig
    saved = {k: os.environ.get(k) for k in ("ZIG", "VWX_TMP_DEFAULT")}
    base = tempfile.mkdtemp(prefix="render-raster-reason-")
    # Python stands in for a zig whose build fails: it cannot open "build-exe" and exits 2.
    os.environ.update(ZIG=sys.executable, VWX_TMP_DEFAULT=base)
    try:
        with redirect_stderr(io.StringIO()):
            got = mod.raster_build.build("exe")
        why = mod.raster_build.reason
    finally:
        for k, v in saved.items():
            if v is None:
                os.environ.pop(k, None)
            else:
                os.environ[k] = v
        shutil.rmtree(base)
    case("raster-reason", got is None and why.startswith("zig build-exe of raster.zig failed: ") and
         "build-exe" in why.split(": ", 1)[1], "reason %r" % why)

    # unknown-type, through the command line so the exit status is the process's own
    p = write("unknown.dxf", dxf([line(0, 0, 1, 1), ("HELIX", [(8, "0"), (10, 0), (20, 0)])]))
    pr = subprocess.run([sys.executable, TOOL, p, "--tally-only"], capture_output=True, text=True)
    case("unknown-type", pr.returncode == 1 and "UNACCOUNTED" in pr.stdout and
         "type HELIX" in pr.stdout, "exit %d" % pr.returncode)

    # dropped-hatch: a renderer with no HATCH handler
    hatch_only = [e for e in ALL if e[0] in ("HATCH", "LINE")]
    p = write("hatch.dxf", dxf(hatch_only))
    saved = mod.Walk.e_HATCH
    del mod.Walk.e_HATCH
    try:
        rc, out = run(mod, p)
    finally:
        mod.Walk.e_HATCH = saved
    case("dropped-hatch", rc == 1 and "not-drawn HATCH" in out and "UNACCOUNTED" in out,
         "exit %d" % rc)

    # wipeout-order: the mask hides what was drawn before it, and only that
    def ink(ents):
        d = mod.Dxf(write("w%d.dxf" % len(made), dxf(ents)))
        w = mod.Walk(d)
        w.run()
        return mod.draw(w.items, (0.0, 0.0, 10.0, 10.0), 200).ink()
    frame = [line(0, 0, 0, 10), line(10, 0, 10, 10)]
    across = line(0, 5, 10, 5)
    mask = wipeout(3, 3, 4)          # insert is the lower-left corner: covers 3..7
    before = ink(frame + [across, mask])
    after = ink(frame + [mask, across])
    bare = ink(frame + [across])
    case("wipeout-order", before < after == bare,
         "line then mask %d px, mask then line %d px, no mask %d px" % (before, after, bare))

    # insert: block line (0,0)-(1,0), inserted at (5,5) rotated 90 scaled 2 -> (5,5)-(5,7);
    # the same block nested in C at (1,0) and C inserted at (0,0) -> (1,0)-(2,0)
    blocks = [("B", (0, 0), [line(0, 0, 1, 0)]),
              ("C", (0, 0), [("INSERT", [(8, "0"), (2, "B"), (10, 1), (20, 0), (30, 0)])])]
    d = mod.Dxf(write("ins.dxf", dxf([
        ("INSERT", [(8, "0"), (2, "B"), (10, 5), (20, 5), (30, 0), (41, 2), (42, 2), (50, 90)]),
        ("INSERT", [(8, "0"), (2, "C"), (10, 0), (20, 0), (30, 0)])], blocks)))
    w = mod.Walk(d)
    w.run()
    segs = sorted(tuple(round(c, 9) + 0.0 for p in it[1] for c in p[:2])
                  for it in mod.expand(w.items))
    want = [(1.0, 0.0, 2.0, 0.0), (5.0, 5.0, 5.0, 7.0)]
    case("insert", segs == want, "got %s" % segs)

    # bulge
    d = mod.Dxf(write("bulge.dxf", dxf([ALL[5]])))
    w = mod.Walk(d)
    w.run()
    b = mod.bbox(w.items)
    case("bulge", abs(b[1] + 1) < 1e-6 and abs(b[3]) < 1e-6 and abs(b[2] - 2) < 1e-6,
         "bbox %s" % (b,))

    # unreached
    d = mod.Dxf(write("unreached.dxf", dxf([line(0, 0, 1, 1)], [("U", (0, 0), [line(0, 0, 2, 2)])])))
    w = mod.Walk(d)
    w.run()
    rows, un = mod.tally(d)
    case("unreached", un == 0 and rows["LINE"][1] == 1 and
         rows["LINE"][3].get("in a block that no model-space INSERT reaches") == 1)

    # empty-insert: an INSERT whose block draws nothing is not counted as drawn
    d = mod.Dxf(write("empty.dxf", dxf([("INSERT", [(8, "0"), (2, "E"), (10, 0), (20, 0)])],
                                       [("E", (0, 0), [])])))
    w = mod.Walk(d)
    w.run()
    rows, un = mod.tally(d)
    case("empty-insert", un == 0 and rows["INSERT"][1] == 0 and sum(rows["INSERT"][3].values()) == 1,
         "%s" % dict(rows["INSERT"][3]))

    # empty-dimension
    d = mod.Dxf(write("dim.dxf", dxf([("DIMENSION", [(8, "0"), (2, "*E"), (10, 0), (20, 0)])],
                                     [("*E", (0, 0), [])])))
    w = mod.Walk(d)
    w.run()
    rows, un = mod.tally(d)
    case("empty-dimension", un == 0 and rows["DIMENSION"][1] == 0 and not w.items,
         "%s" % dict(rows["DIMENSION"][3]))

    # ink-per-type
    def ink_alone():
        """{type: ink pixels} of each drawn record of ALL, rendered alone in its own bbox."""
        got = {}
        for k, unit in enumerate(units(ALL)):
            t = unit[0][0]
            if t == "WIPEOUT":
                continue
            d = mod.Dxf(write("u%d-%d.dxf" % (len(made), k), dxf(unit, ALL_BLOCKS)))
            w = mod.Walk(d)
            w.run()
            if d.entities[0].verdict != "drawn":
                continue
            b = mod.bbox(w.items)
            px = mod.draw(w.items, b, 64).ink() if b else 0
            got[t] = min(got.get(t, px), px)
        return got
    got = ink_alone()
    blank = sorted(t for t, px in got.items() if px == 0)
    case("ink-per-type", len(got) >= 15 and not blank,
         "%d types drawn alone, no ink: %s" % (len(got), blank or "none"))

    # hollow-handler
    p = write("hollow.dxf", dxf(hatch_only))
    saved = mod.Walk.e_HATCH
    mod.Walk.e_HATCH = lambda self, r, *a: None
    try:
        rc, out = run(mod, p)
    finally:
        mod.Walk.e_HATCH = saved
    saved = mod.Walk.e_LINE
    mod.Walk.e_LINE = lambda self, r, m, rgb, *a: self.items.append(
        ("text", " ", (0.0, 0.0, 0.0), (1.0, 0.0, 0.0), (0.0, 1.0, 0.0), rgb))
    try:
        blank = [t for t, px in ink_alone().items() if px == 0]
    finally:
        mod.Walk.e_LINE = saved
    # INSERT and DIMENSION are blank as well: their blocks hold LINEs only.
    case("hollow-handler", rc == 1 and "UNACCOUNTED" in out and
         sorted(blank) == ["DIMENSION", "INSERT", "LINE"],
         "no-op HATCH exit %d, blank-text LINE no ink: %s" % (rc, blank))

    # 3dface-edges: a 10 x 10 square; bit 1 hides the edge (0,0)-(10,0)
    def face(flags):
        return ("3DFACE", [(8, "0"), (70, flags), (10, 0), (20, 0), (30, 0), (11, 10), (21, 0),
                           (31, 0), (12, 10), (22, 10), (32, 0), (13, 0), (23, 10), (33, 0)])
    d = mod.Dxf(write("f15.dxf", dxf([face(15)])))
    w = mod.Walk(d)
    w.run()
    rows, un = mod.tally(d)
    hidden15 = un == 0 and rows["3DFACE"][1] == 0 and not w.items
    d = mod.Dxf(write("f1.dxf", dxf([face(1)])))
    w = mod.Walk(d)
    w.run()
    pts = [tuple(round(c, 9) + 0.0 for c in p[:2]) for it in w.items for p in it[1]]
    case("3dface-edges", hidden15 and pts == [(10.0, 0.0), (10.0, 10.0), (0.0, 10.0), (0.0, 0.0)],
         "70 = 15 hidden: %s, 70 = 1 drew %s" % (hidden15, pts))

    # polyface-edges: one face over the square's four vertices
    def polyface(idx):
        recs = [("POLYLINE", [(8, "0"), (66, 1), (10, 0), (20, 0), (30, 0), (70, 64), (71, 4),
                              (72, 1)])]
        for x, y in ((0, 0), (10, 0), (10, 10), (0, 10)):
            recs.append(("VERTEX", [(8, "0"), (10, x), (20, y), (30, 0), (70, 192)]))
        recs.append(("VERTEX", [(8, "0"), (10, 0), (20, 0), (30, 0), (70, 128)] +
                     list(zip((71, 72, 73, 74), idx))))
        return recs + [("SEQEND", [(8, "0")])]
    d = mod.Dxf(write("pf-all.dxf", dxf(polyface((-1, -2, -3, -4)))))
    w = mod.Walk(d)
    w.run()
    rows, un = mod.tally(d)
    hidden_all = un == 0 and rows["POLYLINE"][1] == 0 and not w.items
    d = mod.Dxf(write("pf-one.dxf", dxf(polyface((-1, 2, 3, 4)))))
    w = mod.Walk(d)
    w.run()
    pts = [tuple(round(c, 9) + 0.0 for c in p[:2]) for it in w.items for p in it[1]]
    case("polyface-edges", hidden_all and pts == [(10.0, 0.0), (10.0, 10.0), (0.0, 10.0), (0.0, 0.0)],
         "all negative hidden: %s, index 1 negative drew %s" % (hidden_all, pts))

    # hidden
    ents = [("LINE", [(8, "0"), (60, 1), (10, 0), (20, 0), (11, 1), (21, 1)]),
            ("LINE", [(8, "OFF"), (10, 0), (20, 0), (11, 1), (21, 1)]),
            ("LINE", [(8, "FROZEN"), (10, 0), (20, 0), (11, 1), (21, 1)]),
            ("INSERT", [(8, "0"), (66, 1), (2, "B"), (10, 0), (20, 0)]),
            ("ATTRIB", [(8, "0"), (10, 0), (20, 0), (40, 1), (1, "x"), (2, "T"), (70, 1)]),
            ("SEQEND", [(8, "0")])]
    d = mod.Dxf(write("hidden.dxf", dxf(ents, ALL_BLOCKS[:1], [("OFF", -7, 0), ("FROZEN", 7, 1)])))
    w = mod.Walk(d)
    w.run()
    rows, un = mod.tally(d)
    want = {"invisible (group 60 = 1)": 1, "on a layer that is off or frozen": 2}
    attrib = rows["ATTRIB"][3].get(
        "attribute hidden by its flag (group 70 bit 1) or by $ATTMODE") == 1
    case("hidden", un == 0 and rows["LINE"][1] == 1 and dict(rows["LINE"][3]) == want and attrib,
         "LINE %s, ATTRIB %s" % (dict(rows["LINE"][3]), dict(rows["ATTRIB"][3])))

    # hidden-insert
    d = mod.Dxf(write("hidden-insert.dxf", dxf(
        [("INSERT", [(8, "OFF"), (2, "H"), (10, 0), (20, 0)])],
        [("H", (0, 0), [("LINE", [(8, "V"), (10, 0), (20, 0), (11, 1), (21, 1)])])],
        [("OFF", -7, 0), ("V", 7, 0)])))
    w = mod.Walk(d)
    w.run()
    rows, un = mod.tally(d)
    case("hidden-insert", un == 0 and dict(rows["LINE"][3]) == {
        "in a block whose INSERT is not drawn: on a layer that is off or frozen": 1},
        "%s" % dict(rows["LINE"][3]))

    # attdef-model
    d = mod.Dxf(write("attdef.dxf", dxf([ALL[-1]])))
    w = mod.Walk(d)
    w.run()
    rows, un = mod.tally(d)
    texts = [it[1] for it in w.items if it[0] == "text"]
    case("attdef-model", un == 0 and rows["ATTDEF"][1] == 1 and texts == ["MTAG"],
         "texts %s" % texts)

    # text-span: aligned (72 = 3) and fit (72 = 5) text runs from group 10 to group 11
    spans = {}
    for hj in (3, 5):
        d = mod.Dxf(write("span%d.dxf" % hj, dxf([("TEXT", [
            (8, "0"), (10, 0), (20, 0), (30, 0), (40, 1), (1, "ABCD"), (72, hj),
            (11, 10), (21, 0), (31, 0)])])))
        w = mod.Walk(d)
        w.run()
        spans[hj] = tuple(round(c, 6) + 0.0 for c in mod.bbox(w.items))
    case("text-span", spans[3][0] == 0 and spans[3][2] == 10 and spans[5] == (0, 0, 10, 1),
         "72 = 3 bbox %s, 72 = 5 bbox %s" % (spans[3], spans[5]))

    # ellipse-extrusion: with 230 = -1 the minor axis is (0,0,-1) x major, so the arc is below y 0
    def quarter(nz):
        d = mod.Dxf(write("ell%d.dxf" % nz, dxf([("ELLIPSE", [
            (8, "0"), (10, 0), (20, 0), (30, 0), (11, 10), (21, 0), (31, 0), (210, 0), (220, 0),
            (230, nz), (40, 0.5), (41, 0), (42, math.pi / 2)])])))
        w = mod.Walk(d)
        w.run()
        return tuple(round(c, 6) + 0.0 for c in mod.bbox(w.items))
    up, down = quarter(1), quarter(-1)
    case("ellipse-extrusion", up == (0, 0, 10, 5) and down == (0, -5, 10, 0),
         "230 = 1 bbox %s, 230 = -1 bbox %s" % (up, down))

    # tilt-insert, near-z, reflection, nested-tilt, default-normal: a block holds a 3D
    # POLYLINE whose points have z. Each case compares the rendered xy of every point with
    # the place the DXF INSERT rules put it, computed here by `place`.
    pts3 = [(0, 0, 0), (2, 0, 0), (2, 1, 3), (0, 1, -4)]
    poly3 = [("POLYLINE", [(8, "0"), (66, 1), (10, 0), (20, 0), (30, 0), (70, 8)])]
    poly3 += [("VERTEX", [(8, "0"), (10, x), (20, y), (30, z), (70, 32)]) for x, y, z in pts3]
    poly3 += [("SEQEND", [(8, "0")])]

    def place(p, ins, rot, sc, n):
        """Scale, rotate about z, add the OCS insertion point, then map OCS to WCS by the
        arbitrary-axis rule."""
        ln = math.sqrt(sum(c * c for c in n))
        n = [c / ln for c in n]
        if abs(n[0]) < 1 / 64 and abs(n[1]) < 1 / 64:
            ax = [n[2], 0, -n[0]]
        else:
            ax = [-n[1], n[0], 0]
        la = math.sqrt(sum(c * c for c in ax))
        ax = [c / la for c in ax]
        ay = [n[1] * ax[2] - n[2] * ax[1], n[2] * ax[0] - n[0] * ax[2], n[0] * ax[1] - n[1] * ax[0]]
        x, y, z = (p[i] * sc[i] for i in range(3))
        c, s_ = math.cos(math.radians(rot)), math.sin(math.radians(rot))
        o = (c * x - s_ * y + ins[0], s_ * x + c * y + ins[1], z + ins[2])
        return tuple(ax[i] * o[0] + ay[i] * o[1] + n[i] * o[2] for i in range(3))

    def ins_rec(name, ins, rot, sc, n):
        rec = [(8, "0"), (2, name), (10, ins[0]), (20, ins[1]), (30, ins[2]),
               (41, sc[0]), (42, sc[1]), (43, sc[2]), (50, rot)]
        if n is not None:
            rec += [(210, n[0]), (220, n[1]), (230, n[2])]
        return ("INSERT", rec)

    def drawn(name, ents, blocks):
        d = mod.Dxf(write(name, dxf(ents, blocks)))
        w = mod.Walk(d)
        w.run()
        return [p for it in mod.expand(w.items) for p in it[1]], mod.tally(d)

    def close(got, want):
        return len(got) == len(want) and all(
            abs(g[0] - e[0]) < 1e-9 and abs(g[1] - e[1]) < 1e-9 for g, e in zip(got, want))

    tilts = {
        "tilt-insert": ((5, -3, 7), 30, (1.5, 2, 0.5), (0.3, -0.6, 0.74)),
        "near-z": ((1, 2, 3), -20, (1, 1, 1), (0.01, 0.005, -1)),
        "reflection": ((4, 0, 1), 45, (-1, 1, -2), (0, -0.8, 0.6)),
    }
    for nm, (ins, rot, sc, n) in tilts.items():
        got, _ = drawn(nm + ".dxf", [ins_rec("P", ins, rot, sc, n)], [("P", (0, 0), poly3)])
        want = [place(p, ins, rot, sc, n) for p in pts3]
        case(nm, close(got, want), "got %s want %s" % (got, want))
    # The z of a point moves its plan position under a tilt.
    a, b = place((0, 0, 0), *tilts["tilt-insert"]), place((0, 0, 5), *tilts["tilt-insert"])
    case("tilt-z-moves-plan", abs(a[0] - b[0]) + abs(a[1] - b[1]) > 1, "%s %s" % (a, b))

    inner = ((5, -3, 7), 30, (1.5, 2, -0.5), (0.3, -0.6, 0.74))
    outer = ((100, 50, 20), 90, (-2, 1, 1), (0, 1, 1))
    got, _ = drawn("nested-tilt.dxf", [ins_rec("Q", *outer)],
                   [("P", (0, 0), poly3), ("Q", (0, 0), [ins_rec("P", *inner)])])
    want = [place(place(p, *inner), *outer) for p in pts3]
    case("nested-tilt", close(got, want), "got %s want %s" % (got, want))

    plain, _ = drawn("normal-none.dxf", [ins_rec("P", (5, 6, 7), 30, (2, -1, 1), None)], [("P", (0, 0), poly3)])
    explicit, _ = drawn("normal-z.dxf", [ins_rec("P", (5, 6, 7), 30, (2, -1, 1), (0, 0, 1))], [("P", (0, 0), poly3)])
    want = [place(p, (5, 6, 7), 30, (2, -1, 1), (0, 0, 1)) for p in pts3]
    case("default-normal", close(plain, want) and close(explicit, want), "got %s want %s" % (plain, want))

    # bad-normal: a zero or nonfinite extrusion draws nothing and names its reason
    reasons = {}
    for nm, n in (("zero", (0, 0, 0)), ("nan", ("nan", 0, 1))):
        got, (rows, un) = drawn("normal-%s.dxf" % nm, [ins_rec("P", (0, 0, 0), 0, (1, 1, 1), n),
                                                       ("LINE", [(8, "0"), (10, 0), (20, 0), (11, 1), (21, 0), (210, n[0]), (220, n[1]), (230, n[2])])],
                                [("P", (0, 0), poly3)])
        reasons[nm] = (got, un, dict(rows["INSERT"][3]), dict(rows["LINE"][3]))
    case("bad-normal", reasons["zero"][:2] == ([], 0) and reasons["nan"][:2] == ([], 0) and
         reasons["zero"][2] == reasons["zero"][3] == {"extrusion normal 210/220/230 has zero length": 1} and
         reasons["nan"][2] == reasons["nan"][3] == {"extrusion normal 210/220/230 is not finite": 1},
         "%s" % reasons)

    # sortents
    p = write("sortents.dxf", dxf([line(0, 0, 1, 1)], objects=["SORTENTSTABLE"]))
    rc, out = run(mod, p)
    case("sortents", rc == 0 and "sortentstable 1:" in out, "exit %d" % rc)

    for p in made:
        if os.path.exists(p):
            os.remove(p)
    os.rmdir(tmp)
    print("render selftest: %s" % ("FAIL" if fails else "ok"))
    return 1 if fails else 0


if __name__ == "__main__":
    sys.exit(main())
