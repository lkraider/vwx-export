#!/usr/bin/env python3
"""Write docs/COVERAGE.md from the committed rosetta scoreboards.

    python3 tools/coverage.py            print the page
    python3 tools/coverage.py --write    write docs/COVERAGE.md
    python3 tools/coverage.py --check    exit 1, with a diff, when docs/COVERAGE.md differs, and when README.md's
                                         "What it covers" does not give the same four counts

Inputs, all in this repository: tests/rosetta/scoreboard.tsv and its .corpus and .report.tsv
(tools/rosetta-check.sh writes them), tests/rosetta/match/scoreboard.tsv, tests/rosetta/open-rows.tsv,
tests/rosetta/classes.tsv,
docs/coverage-gaps.md
and the corpus URL in tools/rosetta-corpus.sh. It runs no export.
"""
import collections, difflib, os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BOARD = os.path.join(ROOT, "tests", "rosetta", "scoreboard.tsv")
MATCH = os.path.join(ROOT, "tests", "rosetta", "match", "scoreboard.tsv")
GAPS = os.path.join(ROOT, "docs", "coverage-gaps.md")
PAGE = os.path.join(ROOT, "docs", "COVERAGE.md")
README = os.path.join(ROOT, "README.md")
# The licence line every docs/ page opens with (NOTICE).
SPDX = "<!-- SPDX-License-Identifier: CC-BY-4.0 -->"

# Profile, what Vectorworks exports in it, and the vwx-export flags rosetta-check gives the export.
PROFILES = [
    ("dxf.top-plan", "2D: the Top/Plan view of the visible design layers, hidden content as saved", "--omit-hidden-classes"),
    ("dxf.all-content", "every object, 3D included, hidden content shown, classes as layers", "--classes-as-layers"),
    ("dxf.all-content.design-layers", "the visible design layers in the saved view, hidden content as saved", "--omit-hidden-classes"),
    ("dxf.visible-only", "every object, hidden content as saved, classes as layers", "--omit-hidden-classes --classes-as-layers"),
    ("dxf.all-content.acis-off", "as dxf.all-content, with solids as 3D faces", "--classes-as-layers --vw-acis=0"),
]
OPEN_ROWS = os.path.join(ROOT, "tests", "rosetta", "open-rows.tsv")
# Comparisons classed by a measurement on the two DXF files, one row each with its evidence. `columns` is the
# --match-vectorworks board's note when it was measured: a row whose note has changed since is stale, and the
# page is not written.
MEASURED = os.path.join(ROOT, "tests", "rosetta", "classes.tsv")
# The four classes, in page order: key (the short word the tables use), heading, what it means for a user.
CLASSES = [
    ("same", "The same drawing as Vectorworks",
     "Every compared measure is equal, or neither side writes anything."),
    ("more", "More than Vectorworks, nothing less",
     "Everything Vectorworks writes is there, and more: what vwx-export writes on switched-off layers (the content "
     "of hidden layers and classes, and the 3D form of an object next to its plan), a layer Vectorworks writes "
     "frozen, a solid's edges beside its faces, or the objects of a document where Vectorworks writes none."),
    ("gap", "Real gaps",
     "Vectorworks writes something that vwx-export does not."),
    ("theirs", "Vectorworks' own difference",
     "The drawings differ because of how Vectorworks writes its DXF, for the reason given with each one; "
     "vwx-export's drawing is not the one that is off."),
    ("unclassified", "Not yet classified",
     "The two drawings differ, and we have not yet measured which side is right. This is not a promise either way: "
     "the difference can be ours to fix, a difference that loses nothing, or Vectorworks' own."),
]
COLUMNS = [
    ("types", "entity counts by type in model space"),
    ("layers", "entity counts by layer"),
    ("geom", "a digest of the drawn geometry"),
    ("solid", "a digest of the 2D SOLID entities"),
    ("extent", "the drawing extent"),
    ("blocks", "block definitions, and how many hold entities"),
    ("inserts", "INSERT entities"),
    ("attrib", "ATTRIB entities, visible and invisible"),
    ("solids", "the topology and box of each ACIS body"),
    ("hidden_layers", "vwx-export has an off layer the reference does not"),
]


def load(path):
    lines = open(path, encoding="utf-8").read().splitlines()
    head = lines[0].split("\t")
    return [dict(zip(head, line.split("\t"))) for line in lines[1:]]


def notes(r):
    return [c for c in r["note"].split(",") if c and c != "-"]


def counts(s):
    """'LINE=2,ARC=1' -> {'LINE': 2, 'ARC': 1}; '-' -> {}."""
    out = {}
    for kv in s.split(","):
        if kv and kv != "-":
            k, _, v = kv.rpartition("=")
            out[k] = int(v)
    return out


# The columns that content on switched-off layers can change. A default-board difference outside them (geom,
# solid, attrib, solids) is not explained by that content: --match-vectorworks also writes text positions and
# attributes as Vectorworks does.
OFF_LAYER_COLUMNS = {"types", "layers", "extent", "blocks", "inserts", "hidden_layers"}
# geom_tol values (tools/rosetta-check.sh) that mean the same drawing, and what they say. `within D` is
# handled apart: it reads its distance.
SAME_GEOM = {
    "exact": "every drawn row matches exactly",
    "same-renamed": "the same drawing, with a block named differently",
    "same-reordered": "the same drawing, with a polygon starting at another vertex or running the other way",
}
# extent_why: what sets the header extent edges that differ. The drawn objects themselves compare equal.
EXTENT_WHY = {
    "nothing-drawn": "no drawn object sets that edge",
    "geometry": "a drawn object sets that edge; the drawn objects compare equal",
    "off-layer": "the box includes content on a switched-off layer",
    "text": "the box includes an estimated text box",
}
# Sub-records of a POLYLINE, not entities of their own.
SUB_RECORDS = {"SEQEND", "VERTEX"}


def classify(r, m, defects, measured):
    """(class, evidence) for one pair: r its row of the default board, m of the --match-vectorworks board,
    defects the pairs an open row names as an exporter defect, measured the rows of classes.tsv by pair. The
    first rule that applies decides."""
    sv = (r["state"], r["verdict"])
    if sv == ("artifact", "match"):
        return "same", "every column equal"
    if sv == ("negative", "empty"):
        return "same", "neither side writes an entity"
    if sv == ("negative", "beyond-reference"):
        return "more", "Vectorworks writes no entity; vwx-export writes the case's objects"
    if sv not in (("artifact", "partial"), ("artifact", "mismatch")):
        return "unclassified", "not scored (%s)" % r["verdict"]
    if (m["state"], m["verdict"]) == ("artifact", "match") and set(notes(r)) <= OFF_LAYER_COLUMNS:
        return "more", "equal with `--match-vectorworks`; differs in " + ", ".join(notes(r))
    x = measured.get((r["case"], r["profile"]))
    if x:
        if x["columns"] != m["note"]:
            raise ValueError("tests/rosetta/classes.tsv: %s %s was measured when the columns were %s; they are now %s"
                             % (r["case"], r["profile"], x["columns"], m["note"]))
        return x["class"], x["evidence"] + " (measured)"
    # The board that differs: the default one when --match-vectorworks is equal, else the match one.
    b = r if (m["state"], m["verdict"]) == ("artifact", "match") else m
    cols = set(notes(b))
    tol = b.get("geom_tol", "-")
    if cols <= {"extent", "geom"} and ("geom" not in cols or tol in SAME_GEOM or tol.startswith("within ")):
        said = []
        if "geom" in cols:
            said.append(SAME_GEOM[tol] if tol in SAME_GEOM else "every drawn row matches within " + tol.split(" ", 1)[1]
                        + " mm")
        if "extent" in cols:
            said.append("only the DXF header's extent box differs (" + EXTENT_WHY.get(b.get("extent_why", "-"), "-") + ")")
        # The default board can differ in more than the match board: the definitions it writes for its
        # switched-off layers. Those make the comparison "more", as rule 4 has it.
        extra = set(notes(r)) - cols
        if b is m and extra and extra <= OFF_LAYER_COLUMNS:
            return "more", "; ".join(said) + "; and the default export also writes the content of switched-off " \
                "layers (" + ", ".join(sorted(extra)) + ")"
        if b is m and extra:
            return "unclassified", "the default export also differs in " + ", ".join(sorted(extra))
        return "same", "; ".join(said)
    ours, ref = counts(m["types"]), counts(m["ref_types"])
    missing = ["%d %s" % (ref[t] - ours.get(t, 0), t) for t in sorted(ref) if ref[t] > ours.get(t, 0)]
    instead = ["%d %s" % (ours[t], t) for t in sorted(ours) if t not in ref and t not in SUB_RECORDS]
    if "types" in notes(m) and missing:
        said = "Vectorworks writes " + ", ".join(missing) + " more than vwx-export"
        if not instead:
            return "gap", "some of a solid's 3D faces are missing (" + said + ")"
        if ref.get("3DSOLID", 0) > ours.get("3DSOLID", 0):
            return "gap", "a solid is drawn as its edges, not as a solid (" + said + "; vwx-export writes " \
                + ", ".join(instead) + " in their place)"
        return "unclassified", said + "; vwx-export writes " + ", ".join(instead) + " in their place"
    if (r["case"], r["profile"]) in defects:
        return "gap", "a plug-in object is left out (an exporter defect, tests/rosetta/open-rows.tsv)"
    if (m["state"], m["verdict"]) == ("artifact", "match"):
        return "unclassified", "equal with `--match-vectorworks`; the default export differs in " + ", ".join(notes(r))
    return "unclassified", ", ".join(notes(m) or notes(r))


def tally(classes):
    n = collections.Counter(classes)
    return ", ".join("%d %s" % (n[k], k) for k, _, _ in CLASSES if n[k]) or "-"


def page():
    rows = load(BOARD)
    corpus_lines = open(BOARD[:-4] + ".corpus", encoding="utf-8").read().splitlines()
    corpus = dict(line.split("\t", 1) for line in corpus_lines if "\t" in line)
    corpus_sh = open(os.path.join(ROOT, "tools", "rosetta-corpus.sh"), encoding="utf-8").read()
    url = re.search(r"^ROSETTA_URL=(\S+)", corpus_sh, re.M).group(1)
    report = load(BOARD[:-4] + ".report.tsv")
    match = {(r["case"], r["profile"]): r for r in load(MATCH)}
    defects = {(r["case"], r["profile"]) for r in load(OPEN_ROWS) if r["fix_row"].startswith("exporter-defect")}
    measured = {(x["case"], x["profile"]): x for x in load(MEASURED)}
    for x in measured.values():
        if x["class"] not in [k for k, _, _ in CLASSES]:
            raise ValueError("tests/rosetta/classes.tsv: %s %s has no class %r" % (x["case"], x["profile"], x["class"]))
    got = [(r,) + classify(r, match[(r["case"], r["profile"])], defects, measured) for r in rows]
    used = {(r["case"], r["profile"]) for r, _, e in got if e.endswith(" (measured)")}
    for k in sorted(set(measured) - used):
        raise ValueError("tests/rosetta/classes.tsv: %s %s is not used: no such comparison, or an earlier rule "
                         "classes it" % k)
    total = len(got)
    cases = sorted({r["case"] for r in rows})
    n = collections.Counter(c for _, c, _ in got)
    L = []
    a = L.append
    a(SPDX)
    a("# Coverage")
    a("")
    a("<!-- tools/coverage.py writes this page from tests/rosetta/ and docs/coverage-gaps.md. Edit those and run")
    a("     `python3 tools/coverage.py --write`. -->")
    a("")
    a("What `vwx-export dxf` gets right, measured against the DXF (AutoCAD's drawing exchange format) that "
      "Vectorworks 2027 writes from the same document.")
    a("")
    a("- **The test set** is the rosetta corpus (%s), a public set of %d small Vectorworks documents, each with the "
      "DXF files that Vectorworks itself exported from it. Corpus commit `%s`, manifest SHA-256 `%s`." %
      (url, len(cases), corpus.get("rosetta", "-"), corpus.get("manifest_sha256", "-")))
    a("- **A comparison** is one document exported with one of Vectorworks' DXF export settings (a profile, below): "
      "%d comparisons in all. `tools/rosetta-check.sh` exports each document with vwx-export, reads both DXF files, "
      "and writes one row per comparison to the scoreboard, `tests/rosetta/scoreboard.tsv`." % total)
    a("- The comparison reads structure and content, not bytes: Vectorworks writes dates, GUIDs and save times that "
      "differ on every export.")
    a("")
    a("## Summary")
    a("")
    for k, head, text in CLASSES:
        if n[k]:
            a("- **%s** (`%s` in the tables): **%d of %d comparisons.** %s" % (head, k, n[k], total, text))
    if not n["unclassified"]:
        a("")
        a("Every comparison has a class, and each one gives its reason in the list of every comparison below.")
    a("")
    a("A difference is not always missing support, so this page gives no single percentage: the classes say what a user gets.")
    a("")
    a("| Profile | What Vectorworks exports | vwx-export flags | Comparisons | " +
      " | ".join("`%s`" % k for k, _, _ in CLASSES) + " |")
    a("|---|---|---|---:|" + "---:|" * len(CLASSES))
    for p, what, flags in PROFILES:
        pc = collections.Counter(c for r, c, _ in got if r["profile"] == p)
        a("| `%s` | %s | `%s` | %d | %s |" % (p, what, flags, sum(pc.values()), " | ".join(str(pc[k]) for k, _, _ in CLASSES)))
    a("")
    a("## How a comparison is classified")
    a("")
    a("The class comes from the scoreboards and the measurements recorded beside them, by the first of these rules "
      "that applies:")
    a("")
    a("1. Every compared measure is equal: the same drawing.")
    a("2. Vectorworks writes no entity, and neither does vwx-export: the same drawing.")
    a("3. Vectorworks writes no entity, and vwx-export writes the document's objects: more than Vectorworks.")
    a("4. The comparison is equal when vwx-export runs with `--match-vectorworks`, and the default export differs "
      "only in columns that content on switched-off layers can change (types, layers, extent, blocks, inserts, "
      "hidden_layers): more than Vectorworks. That flag leaves out what the default export writes on switched-off "
      "layers: the content of hidden layers and classes, and the 3D form of an object next to its plan "
      "(docs/DXF.md). It also writes text positions and attributes as Vectorworks does, so a difference in geometry "
      "or attributes is not explained by it.")
    a("5. A measurement on the two DXF files, recorded with its evidence in `tests/rosetta/classes.tsv`: the class "
      "that row gives. Its evidence ends in \"(measured)\". A row whose comparison has changed since it was measured "
      "stops this page from being written.")
    a("6. Only the geometry and the header's extent box differ, and the board's own reading says the drawn rows "
      "match: the same drawing. `geom_tol` reads `exact`, `same-renamed` (a block named differently), "
      "`same-reordered` (a polygon from another start vertex or direction) or `within D` (no point more than "
      "0.01 mm apart). An extent that alone differs is the box the DXF header states; every other column, the drawn "
      "objects included, is equal.")
    a("7. With `--match-vectorworks`, Vectorworks writes an entity type, or more entities of a type, than vwx-export, "
      "and vwx-export writes nothing in their place, or writes something other than a 3DSOLID where Vectorworks "
      "writes a 3DSOLID: a real gap.")
    a("8. An exporter defect named in `tests/rosetta/open-rows.tsv`: a real gap.")
    a("9. Anything else: not yet classified, with the columns that differ.")
    a("")
    a("The columns compared:")
    a("")
    for c, text in COLUMNS:
        a("- `%s`: %s." % (c, text))
    a("")
    a("A 3DSOLID is DXF's solid entity. It stores its shape as an ACIS body, the solid-modelling format AutoCAD reads.")
    a("")
    a("## Real gaps")
    a("")
    a("What a user would notice, with the comparisons that show it. Each is something Vectorworks draws and "
      "vwx-export does not, or draws differently. The list of every comparison below gives the measured detail.")
    a("")
    a("| What is missing or different | Comparisons | Documents |")
    a("|---|---:|---|")
    gaps = collections.OrderedDict()
    for r, c, why in got:
        if c == "gap":
            gaps.setdefault(why.replace(" (measured)", "").split(" (", 1)[0], []).append(r["case"])
    for why, cs in sorted(gaps.items(), key=lambda x: (-len(x[1]), x[0])):
        a("| %s | %d | %s |" % (why[0].upper() + why[1:], len(cs), ", ".join("`%s`" % c for c in sorted(set(cs)))))
    a("")
    if n["unclassified"]:
        a("## Not yet classified, by what differs")
        a("")
        a("| What differs | Comparisons |")
        a("|---|---:|")
        for w, k in sorted(collections.Counter(e for _, c, e in got if c == "unclassified").items(),
                           key=lambda x: (-x[1], x[0])):
            a("| %s | %d |" % (w, k))
        a("")
    a("## By kind of object")
    a("")
    a("A kind is the first two parts of the case name. The 2D column is profile `dxf.top-plan`, the all-content "
      "column `dxf.all-content`. The other profiles are in the summary and in the list of every comparison below. "
      "A `-` means the corpus has no comparison of that profile for the kind.")
    a("")
    a("| Kind | Cases | 2D (Top/Plan) | All content, 3D included |")
    a("|---|---:|---|---|")
    kinds = collections.OrderedDict()
    for c in cases:
        kinds.setdefault(".".join(c.split(".")[:2]), []).append(c)
    for k, cs in kinds.items():
        kg = [g for g in got if g[0]["case"] in cs]
        a("| `%s` | %d | %s | %s |" % (k, len(cs), tally([c for r, c, _ in kg if r["profile"] == "dxf.top-plan"]),
                                       tally([c for r, c, _ in kg if r["profile"] == "dxf.all-content"])))
    a("")
    a("## What the export reports it left out")
    a("")
    a("`vwx-export dxf` writes one `vwx-export/1` JSON row on stderr for each 3D object it writes as an approximation, "
      "writes nothing for or does not reach, and for each 2D graphic node that writes no entity (docs/DXF.md, \"The "
      "report\"). These are the rows of status `omitted` (nothing written) and `fallback` (an "
      "approximation written) from the exports of profile `dxf.all-content`, counted over the corpus. In the detail, "
      "`N` stands for a number of four or more digits, such as a source offset or a size limit. CSG (constructive "
      "solid geometry) is a solid built as a tree of unions, subtractions and intersections; NURBS (non-uniform "
      "rational B-splines) are the curves and surfaces of free-form objects.")
    a("")
    if report:
        a("| Node type | Kind | Status | Reason | Detail | Rows | Cases | First case |")
        a("|---:|---|---|---|---|---:|---:|---|")
        for r in report:
            a("| %s | %s | %s | %s | %s | %s | %s | `%s` |" % (r["node_type"], r["kind"], r["status"], r["reason"],
              r["detail"].replace("|", "\\|"), r["rows"], r["cases"], r["first_case"]))
    else:
        a("No export of the corpus reports an omitted or approximated object.")
    a("")
    # The gaps file opens with its own SPDX line, which the page already has.
    L.extend(l for l in open(GAPS, encoding="utf-8").read().rstrip("\n").splitlines() if l != SPDX)
    a("")
    a("## Every comparison")
    a("")
    a("<details><summary>%d comparisons</summary>" % total)
    a("")
    a("| Case | Profile | Class | Evidence |")
    a("|---|---|---|---|")
    for r, c, why in got:
        a("| `%s` | `%s` | `%s` | %s |" % (r["case"], r["profile"], c, why))
    a("")
    a("</details>")
    return "\n".join(L) + "\n", ["**%s: %d of %d.**" % (head, n[k], total) for k, head, _ in CLASSES if n[k]]


def main(argv):
    try:
        text, lines = page()
    except OSError as e:
        print("coverage: cannot read %s (%s)" % (os.path.relpath(e.filename or "?", ROOT), e.strerror), file=sys.stderr)
        return 2
    except Exception as e:  # a malformed input: exit 2, so check.sh reports a failed run, not a stale page
        print("coverage: cannot read the inputs (%s: %s)" % (type(e).__name__, e), file=sys.stderr)
        return 2
    if argv == ["--write"]:
        open(PAGE, "w", encoding="utf-8").write(text)
    elif argv == ["--check"]:
        try:
            old = open(PAGE, encoding="utf-8").read()
        except OSError:
            old = ""
        if old != text:
            sys.stdout.writelines(difflib.unified_diff(old.splitlines(True), text.splitlines(True), "docs/COVERAGE.md",
                                                       "tools/coverage.py"))
            print("coverage: docs/COVERAGE.md differs from what tools/coverage.py writes; run it with --write")
            return 1
        # README's "What it covers" repeats the four counts; they must be the page's.
        readme = " ".join(open(README, encoding="utf-8").read().split())
        stale = [l for l in lines if l not in readme]
        if stale:
            print("coverage: README.md does not say " + "; ".join(stale))
            return 1
        print("coverage: docs/COVERAGE.md is current")
    elif argv:
        print(__doc__.strip(), file=sys.stderr)
        return 2
    else:
        sys.stdout.write(text)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
