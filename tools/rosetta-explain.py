#!/usr/bin/env python3
"""Explain the geom, solids and extent columns of a rosetta scoreboard, pair by pair.

Usage: rosetta-explain.py WORK BOARD.tsv [--out EVIDENCE.tsv] [--pair CASE/PROFILE]...

WORK is the directory a `KEEP=1 tools/rosetta-check.sh` run kept, and BOARD.tsv the scoreboard that run
wrote. For each pair whose `geom`, `solids` or `extent` column differs (or each --pair), it writes one row per
column: case, profile, column, tol, finding.

geom. `vwx-export digests --geom --rows=ours|ref` prints, for each side, the rows that `audit` digests
for the board's `geom` column, and the digest. The digest printed must equal the side's `geomdigest`
in the pair's audit.json, or the row reads `not the board's digest`. Coordinates are converted to
millimetres with each side's $INSUNITS. The rows are then matched in three passes:
  1. exact: the same text, when both sides are in the same unit;
  2. within tolerance: the same scope, kind and layer, and no point that moves more than TOL_MM. A closed
     POLY matches from any start vertex in either direction, an open POLY and a LINE in either direction.
     An angle or scale difference counts by the distance it moves points: for an INSERT, the farthest
     point of its block at its scale (the block's reach from its base point); for a TXT, the end of a
     line of its height times its character count (an estimate of its width). Text heights are within
     TOL_MM. An INSERT may name another block; each such pair is listed. TXT and ATT strings must be
     equal;
  3. the rest: rows only in ours and only in the reference, counted by scope, kind and layer, with the
     distance from each to the nearest row of the same kind on the other side.
tol is `exact`; `same-renamed` (every row matches at 0 mm, and some name another block); `same-reordered`
(every row matches at 0 mm, some from another start vertex or in the other direction); `within D` (D the
largest deviation found, in mm); or `differs`.

solids. Each side's `solids` item is `lumps/faces/edges/vertices surfaces box`. Bodies are paired by the
nearest box centre (in mm). tol is `within D` when every body pairs with the same topology and every
box corner is within TOL_MM (D the largest corner difference), else `differs`; the finding lists each
pair that differs and each unpaired body.

extent. tools/render-dxf.py --extent-why runs on each side: the header extent, the box of the top-level
records (all of them, and those on layers that are on), and for each edge the record that reaches it with
its layer state. The finding gives, for each edge where the headers differ, the setter on each side. tol is
`same` when the two headers are equal to 3 decimals in mm, else the first of these that applies:
`nothing-drawn` (no top-level record with an outline on either side), `off-layer` (a differing edge is set by
a record on an off or frozen layer), `text` (by a text, whose box is estimated), `geometry`.

Environment: VWX, the binary (default zig-out/bin/vwx-export).
"""
import collections
import json
import math
import os
import subprocess
import sys

TOL_MM = 0.01
# $INSUNITS to millimetres. 0 (unitless) reads as millimetres, the stream's own unit.
MM = {0: 1.0, 1: 25.4, 2: 304.8, 4: 1.0, 5: 10.0, 6: 1000.0}
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
VWX = os.environ.get("VWX", os.path.join(ROOT, "zig-out", "bin", "vwx-export"))


def insunits(path):
    """$INSUNITS of a DXF header, from its first 4000 lines; 0 when absent."""
    with open(path, "rb") as f:
        lines = [f.readline().strip() for _ in range(4000)]
    for i in range(len(lines) - 3):
        if lines[i] == b"$INSUNITS" and lines[i + 1] == b"70":
            return int(lines[i + 2])
    return 0


_render = None


def render_dxf():
    """tools/render-dxf.py as a module: its walker expands every entity type, nested INSERTs included."""
    global _render
    if _render is None:
        import importlib.util
        spec = importlib.util.spec_from_file_location("render_dxf", os.path.join(ROOT, "tools", "render-dxf.py"))
        _render = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(_render)
    return _render


def block_reach(path, k):
    """{block name: the largest distance in mm from its base point to any point it draws}, read with
    render-dxf.py's walker: every vertex, arcs and circles as their outline, nested INSERTs through their
    blocks, a text by its estimated box. Records on off layers count, as an INSERT's angle turns them too."""
    rd = render_dxf()
    dxf = rd.load(path)
    reach = {}
    for name, b in dxf.blocks.items():
        w = rd.Walk(dxf)
        w.hidden = lambda rec, in_block: None
        for r in b["ents"]:
            w.entity(r, rd.IDENT, None, 1, (name,))
        bx, by = b["base"][0], b["base"][1]
        far = 0.0
        for it in rd.expand(w.items):
            if it[0] in ("line", "fill", "mask"):
                rings = [it[1]] if it[0] == "line" else it[1]
                pts = [p for ring in rings for p in ring]
            elif it[0] == "text":
                _, txt, o, xa, ya, _ = it
                n = max(1, len(txt))
                pts = [(o[0] + xa[0] * u + ya[0] * v, o[1] + xa[1] * u + ya[1] * v) for u, v in ((0, 0), (n, 0), (0, 1), (n, 1))]
            else:
                continue
            for p in pts:
                if math.isfinite(p[0]) and math.isfinite(p[1]):
                    far = max(far, math.hypot(p[0] - bx, p[1] - by))
        reach[name] = far * k
    return reach


def rows(path, side):
    out = subprocess.run([VWX, "digests", path, "--geom", "--rows=" + side], capture_output=True, text=True,
                         errors="replace")
    if out.returncode != 0:
        raise RuntimeError("digests --rows=%s failed on %s: %s" % (side, path, out.stderr.strip()[:200]))
    got, sha = [], None
    for line in out.stdout.splitlines():
        if line.startswith("sha256 "):
            sha = line[7:]
        elif "\t" in line:
            got.append(tuple(line.split("\t", 1)))
    return got, sha


def nums(s):
    return [float(v) for v in s.split(",")]


class Row:
    """One digest row in millimetres: scope, kind, a key that must be equal, points, and the other numbers."""

    def __init__(self, scope, text, k, reach):
        self.scope, self.text = scope, text
        f = text.split("|")
        self.kind = f[0]
        self.block = None
        self.reach = 0.0
        self.angles, self.scales, self.lengths = [], [], []
        if self.kind == "POLY":
            self.key = (f[1], f[2])
            self.pts = [tuple(v * k for v in nums(p)) for p in f[3].split(";")]
            self.closed = f[2] == "1"
        elif self.kind == "LINE":
            self.key = (f[1],)
            self.pts = [tuple(v * k for v in nums(f[2])), tuple(v * k for v in nums(f[3]))]
            self.closed = False
        elif self.kind == "INS":
            self.key = (f[1],)
            self.block = f[2]
            self.pts = [tuple(v * k for v in nums(f[3])[:2])]
            self.angles = [float(f[4])]
            self.scales = nums(f[5])
            self.reach = reach.get(self.block, 0.0)
        elif self.kind == "TXT":
            # The string can hold `|`: the three numeric fields are read from the end.
            self.key = (f[1], "|".join(f[2:-3]))
            self.pts = [tuple(v * k for v in nums(f[-3])[:2])]
            self.lengths = [float(f[-2]) * k]
            self.angles = [float(f[-1])]
            self.reach = self.lengths[0] * max(1, len(self.key[1]))
        else:
            # ATT|(block, layer, x, y)|tag=value;... : the owner tuple's coordinates are the only numbers.
            owner, items = f[1], "|".join(f[2:])
            try:
                b, layer, x, y = eval(owner, {"__builtins__": {}})
            except Exception:
                b, layer, x, y = owner, "", 0.0, 0.0
            self.key = (layer, items)
            self.block = b
            self.pts = [(x * k, y * k)]
        self.cx = sum(p[0] for p in self.pts) / len(self.pts)
        self.cy = sum(p[1] for p in self.pts) / len(self.pts)


def pdev(a, b):
    return max(math.dist(p, q) for p, q in zip(a, b))


def turn(a, b):
    """(mm moved by the angle difference, mm moved by the scale difference) at the row's reach."""
    r = max(a.reach, b.reach)
    s = max([abs(v) for v in a.scales + b.scales] or [1.0])
    rot = 0.0
    for x, y in zip(a.angles, b.angles):
        d = math.radians(abs((x - y + 180.0) % 360.0 - 180.0))
        rot = max(rot, 2 * r * s * math.sin(d / 2))
    sc = max([abs(x - y) * r for x, y in zip(a.scales, b.scales)] or [0.0])
    return rot, sc


def deviation(a, b):
    """The farthest any point of row a sits from its place in row b, in mm, or None when they cannot be the
    same (another point count)."""
    if len(a.pts) != len(b.pts):
        return None
    rot, sc = turn(a, b)
    lens = max([abs(x - y) for x, y in zip(a.lengths, b.lengths)] + [rot + sc])
    p, q = a.pts, b.pts
    if a.kind in ("POLY", "LINE"):
        n = len(p)
        cands = [q, q[::-1]]
        if a.kind == "POLY" and a.closed:
            cands = [r[i:] + r[:i] for r in (q, q[::-1]) for i in range(n)]
        best = min(pdev(p, c) for c in cands)
    else:
        best = pdev(p, q)
    return max(best, lens)


def match(ours, ref, same_unit):
    """(exact, [(deviation, ours row, ref row)], ours left, ref left)."""
    exact = 0
    if same_unit:
        left = collections.Counter((r.scope, r.text) for r in ref)
        o2 = []
        for r in ours:
            if left[(r.scope, r.text)] > 0:
                left[(r.scope, r.text)] -= 1
                exact += 1
            else:
                o2.append(r)
        r2 = []
        for r in ref:
            if left[(r.scope, r.text)] > 0:
                left[(r.scope, r.text)] -= 1
                r2.append(r)
        ours, ref = o2, r2
    # Grid buckets on the centre: rows within TOL_MM have centres within TOL_MM.
    cell = 4 * TOL_MM
    grid = collections.defaultdict(list)
    for i, r in enumerate(ref):
        grid[(r.scope, r.kind, r.key, round(r.cx / cell), round(r.cy / cell))].append(i)
    cands = []
    for i, o in enumerate(ours):
        gx, gy = round(o.cx / cell), round(o.cy / cell)
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                for j in grid.get((o.scope, o.kind, o.key, gx + dx, gy + dy), ()):
                    d = deviation(o, ref[j])
                    if d is not None and d <= TOL_MM:
                        cands.append((d, i, j))
    cands.sort()
    used_o, used_r, tol = set(), set(), []
    for d, i, j in cands:
        if i in used_o or j in used_r:
            continue
        used_o.add(i)
        used_r.add(j)
        tol.append((d, ours[i], ref[j]))
    return (exact, tol, [o for i, o in enumerate(ours) if i not in used_o],
            [r for j, r in enumerate(ref) if j not in used_r])


def why(r, o):
    """What separates row r from row o of the same kind: the first measure past its tolerance."""
    d = math.dist((r.cx, r.cy), (o.cx, o.cy))
    if r.key[0] != o.key[0]:
        return "layer %s vs %s" % (r.key[0], o.key[0])
    if r.kind in ("TXT", "ATT") and r.key[1] != o.key[1]:
        return "text %r vs %r, %.3g mm apart" % (r.key[1][:40], o.key[1][:40], d)
    if r.kind == "POLY" and (r.closed != o.closed or len(r.pts) != len(o.pts)):
        return "%d%s vs %d%s vertices, %.3g mm apart" % (len(r.pts), " closed" if r.closed else "", len(o.pts),
                                                        " closed" if o.closed else "", d)
    rot, sc = turn(r, o)
    if rot > TOL_MM:
        return "angle %.6g vs %.6g moves points %.3g mm, %.3g mm apart" % (r.angles[0], o.angles[0], rot, d)
    if sc > TOL_MM:
        return "scale %.6g vs %.6g moves points %.3g mm, %.3g mm apart" % (r.scales[0], o.scales[0], sc, d)
    for x, y in zip(r.lengths, o.lengths):
        if abs(x - y) > TOL_MM:
            return "height %.4g vs %.4g mm, %.3g mm apart" % (x, y, d)
    dv = deviation(r, o)
    return "points up to %.3g mm apart" % dv if dv is not None else "%.3g mm apart" % d


def nearest(rs, others):
    """{(scope, kind, layer): [why each row differs from the nearest row of its kind on the other side]}."""
    by_kind = collections.defaultdict(list)
    for o in others:
        by_kind[(o.scope, o.kind)].append(o)
    out = collections.defaultdict(list)
    for r in rs:
        cand = by_kind[(r.scope, r.kind)]
        o = min(cand, key=lambda o: (o.key[0] != r.key[0], math.dist((r.cx, r.cy), (o.cx, o.cy))), default=None)
        out[(r.scope, r.kind, r.key[0])].append(why(r, o) if o else "none of its kind")
    return out


def fmt_left(groups):
    parts = []
    for (scope, kind, layer), ws in sorted(groups.items()):
        c = collections.Counter(ws)
        shown = ", ".join(("%s x%d" % (w, n)) if n > 1 else w for w, n in c.most_common(2))
        more = " (+%d more kinds)" % (len(c) - 2) if len(c) > 2 else ""
        parts.append("%s %s %s %d: %s%s" % (scope, kind, layer, len(ws), shown, more))
    return "; ".join(parts)


def explain_geom(d, refpath, audit):
    ours_rows, ours_sha = rows(os.path.join(d, "ours.dxf"), "ours")
    ref_rows, ref_sha = rows(refpath, "ref")
    if audit is not None and (ours_sha != audit.get("geomdigest") or ref_sha != (audit.get("ref") or {}).get("geomdigest")):
        return "differs", "not the board's digest: the rows printed here hash to another value than audit.json"
    ko, kr = insunits(os.path.join(d, "ours.dxf")), insunits(refpath)
    so, sr = MM.get(ko, 1.0), MM.get(kr, 1.0)
    ro, rr = block_reach(os.path.join(d, "ours.dxf"), so), block_reach(refpath, sr)
    ours = [Row(s, t, so, ro) for s, t in ours_rows]
    ref = [Row(s, t, sr, rr) for s, t in ref_rows]
    exact, tol, lo, lr = match(ours, ref, so == sr)
    dmax = max((t[0] for t in tol), default=0.0)
    renamed = collections.Counter((o.block, r.block) for _, o, r in tol if o.block != r.block)
    finding = "rows ours %d ref %d; exact %d; within tolerance %d (max %.3g mm)" % (len(ours), len(ref), exact, len(tol), dmax)
    if ko != kr:
        finding += "; $INSUNITS ours %d ref %d" % (ko, kr)
    if renamed:
        finding += "; block names ours->ref " + ", ".join("%s->%s x%d" % (a, b, n) for (a, b), n in sorted(renamed.items()))
    if lo:
        finding += "; only ours: " + fmt_left(nearest(lo, lr or ref))
    if lr:
        finding += "; only ref: " + fmt_left(nearest(lr, lo or ours))
    if lo or lr:
        return "differs", finding
    if not tol:
        return "exact", finding
    if dmax == 0:
        # Every row has a counterpart at 0 mm whose text differs: an INSERT or attribute owner naming another
        # block, or a polyline starting at another vertex or running the other way.
        return ("same-renamed" if renamed else "same-reordered"), finding
    return "within %.3g" % dmax, finding


def solid_items(col, k):
    out = []
    if col in ("", "-"):
        return out
    for it in col.split(";"):
        w = it.split(" ")
        if len(w) < 3 or w[2] == "-":
            out.append((w[0], None))
            continue
        out.append((w[0], [v * k for v in nums(w[2])]))
    return out


def explain_solids(row, ko, kr):
    ours = solid_items(row["solids"], MM.get(ko, 1.0))
    ref = solid_items(row["ref_solids"], MM.get(kr, 1.0))
    cands = []
    for i, (_, bo) in enumerate(ours):
        for j, (_, br) in enumerate(ref):
            if bo and br:
                c = math.dist([(bo[a] + bo[a + 3]) / 2 for a in range(3)], [(br[a] + br[a + 3]) / 2 for a in range(3)])
                cands.append((c, i, j))
    cands.sort()
    used_o, used_r, pairs = set(), set(), []
    for c, i, j in cands:
        if i not in used_o and j not in used_r:
            used_o.add(i)
            used_r.add(j)
            pairs.append((i, j))
    bad, dmax = [], 0.0
    for i, j in pairs:
        (to, bo), (tr, br) = ours[i], ref[j]
        d = max(abs(x - y) for x, y in zip(bo, br))
        dmax = max(dmax, d)
        if to != tr or d > TOL_MM:
            bad.append("ours %s vs ref %s, box corners up to %.3g mm" % (to, tr, d))
    lo = [ours[i][0] for i in range(len(ours)) if i not in used_o]
    lr = [ref[j][0] for j in range(len(ref)) if j not in used_r]
    finding = "bodies ours %d ref %d; paired %d (box max %.3g mm)" % (len(ours), len(ref), len(pairs), dmax)
    if bad:
        finding += "; differ: " + "; ".join(bad)
    if lo:
        finding += "; only ours: " + ", ".join(lo)
    if lr:
        finding += "; only ref: " + ", ".join(lr)
    return ("differs" if bad or lo or lr else "within %.3g" % dmax), finding


def extent_side(path):
    out = subprocess.run([sys.executable, os.path.join(ROOT, "tools", "render-dxf.py"), path, "--extent-why"],
                         capture_output=True, text=True, errors="replace")
    if out.returncode != 0:
        raise RuntimeError("render-dxf.py --extent-why failed on %s" % path)
    head, edges, boxes, notes = None, {}, {}, []
    for line in out.stdout.splitlines()[1:]:
        w = line.split()
        if w[0] == "header":
            head = None if w[1] == "-" else nums(w[1])
        elif w[0] == "records":
            boxes[w[1]] = w[2]
        elif w[0] in ("xmin", "ymin", "xmax", "ymax"):
            edges[w[0]] = line.strip()
        else:
            notes.append(line.strip())
    return head, edges, boxes, notes


def explain_extent(d, refpath):
    ko, kr = insunits(os.path.join(d, "ours.dxf")), insunits(refpath)
    ho, eo, bo, no = extent_side(os.path.join(d, "ours.dxf"))
    hr, er, br, nr = extent_side(refpath)
    so, sr = MM.get(ko, 1.0), MM.get(kr, 1.0)
    if ho and hr and all(abs(a * so - b * sr) < 0.0005 for a, b in zip(ho, hr)):
        return "same", "headers equal"
    parts, setters = [], []
    for i, edge in enumerate(("xmin", "ymin", "xmax", "ymax")):
        if ho and hr and abs(ho[i] * so - hr[i] * sr) < 0.0005:
            continue
        parts.append("%s: ours %s | ref %s" % (edge, eo.get(edge, "no setter"), er.get(edge, "no setter")))
        setters += [eo.get(edge, ""), er.get(edge, "")]
    side = lambda b, n: ("on %s, all %s" % (b.get("on", "-"), b.get("all", "-"))) + ("; " + "; ".join(n) if n else "")
    # One word for the board's extent_why column, the first that applies.
    if "all" not in bo and "all" not in br:
        why = "nothing-drawn"
    elif any("off or frozen" in s for s in setters):
        why = "off-layer"
    elif any("text box estimated" in s for s in setters):
        why = "text"
    else:
        why = "geometry"
    return why, "records ours %s; ref %s; %s" % (side(bo, no), side(br, nr), " ; ".join(parts))


def main(argv):
    if len(argv) < 3:
        sys.exit(__doc__)
    work, board = argv[1], argv[2]
    out_path, only = None, set()
    i = 3
    while i < len(argv):
        if argv[i] == "--out" and i + 1 < len(argv):
            out_path, i = argv[i + 1], i + 2
        elif argv[i] == "--pair" and i + 1 < len(argv):
            only.add(tuple(argv[i + 1].split("/", 1)))
            i += 2
        else:
            sys.exit("rosetta-explain: unknown argument %s\n%s" % (argv[i], __doc__))
    refs = {}
    for line in open(os.path.join(work, "pairs.tsv"), encoding="utf-8"):
        f = line.rstrip("\n").split("\t")
        refs[(f[0], f[1])] = f[4]
    lines = open(board, encoding="utf-8").read().splitlines()
    head = lines[0].split("\t")
    out = open(out_path, "w", encoding="utf-8") if out_path else sys.stdout
    out.write("case\tprofile\tcolumn\ttol\tfinding\n")
    for line in lines[1:]:
        r = dict(zip(head, line.split("\t")))
        key = (r["case"], r["profile"])
        if only and key not in only:
            continue
        cols = [c for c in r["note"].split(",") if c in ("geom", "solids", "extent")]
        if not cols:
            continue
        d = os.path.join(work, *key)
        refpath = refs.get(key)
        if not refpath or not os.path.isfile(os.path.join(d, "ours.dxf")) or not os.path.isfile(refpath):
            for c in cols:
                out.write("%s\t%s\t%s\tdiffers\tno ours.dxf or reference in WORK\n" % (key + (c,)))
            continue
        try:
            audit = json.load(open(os.path.join(d, "audit.json"), encoding="utf-8"))
        except (OSError, ValueError):
            audit = None
        for c in cols:
            try:
                if c == "geom":
                    tol, finding = explain_geom(d, refpath, audit)
                elif c == "extent":
                    tol, finding = explain_extent(d, refpath)
                else:
                    tol, finding = explain_solids(r, insunits(os.path.join(d, "ours.dxf")), insunits(refpath))
            except (RuntimeError, ValueError) as e:
                tol, finding = "differs", "not read: %s" % e
            out.write("%s\t%s\t%s\t%s\t%s\n" % (key + (c, tol, finding)))
        out.flush()


if __name__ == "__main__":
    main(sys.argv)
