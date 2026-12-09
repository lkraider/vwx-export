#!/bin/sh
# The rosetta DXF scoreboard, and `compare`, which reports each row that got worse against a baseline.
#
#   tools/rosetta-check.sh [<out.tsv>]       out defaults to tests/rosetta/scoreboard.tsv
#   tools/rosetta-check.sh --match-vectorworks [<out.tsv>]
#                                            out defaults to tests/rosetta/match/scoreboard.tsv
#   tools/rosetta-check.sh compare <baseline.tsv> <run.tsv>
#
# For each pair of format `dxf` in $ROSETTA_DIR/ledger/manifest.json and in
# tests/rosetta/extra-pairs.tsv, it exports the source with
# `vwx-export dxf` and reads ours and the Vectorworks 2027 reference with `vwx-export audit --ref --json`. It
# writes one row per pair, sorted by case and then profile. The comparison is structure and content. Rosetta
# exports differ between runs in dates, GUIDs and the ACIS save time
# ($ROSETTA_DIR/driver/EXPORT-VARIANCE.md), so no column compares bytes.
# --match-vectorworks passes the flag to each `vwx-export dxf`. That export leaves out the content that
# the default export writes on off layers.
#
# Environment:
#   ROSETTA_DIR  the corpus, default vwx-rosetta/ beside the main checkout
#                (tools/rosetta-corpus.sh). Without a corpus there, a run exits 2 and names the
#                published corpus and the commit that the committed scoreboards are pinned to.
#   VWX          the binary, default zig-out/bin/vwx-export
#   VWX_TMP      work data root, see tools/vwx-tmp.sh. Each run writes
#                its exports, stderr and audit JSON to a new directory under $VWX_TMP/rosetta-check/.
#                A run that writes its scoreboard deletes that directory; one that fails keeps it,
#                and names it on stderr.
#   KEEP         1 keeps the directory of a run that wrote its scoreboard too, to read its exports.
#   VWX_ROSETTA_FLOOR_GB
#                the free GiB a run needs on the filesystem of $VWX_TMP, default 1.
#                Below it the run writes nothing and exits 2 with `rosetta-check: FAIL (disk)`.
#
# A run writes <out>.corpus beside <out>.tsv: the commit of the corpus and the SHA-256 of its
# manifest (tools/rosetta-corpus.sh).
#
# A run without --match-vectorworks also writes <out>.report.tsv: what the exports of profile
# `dxf.all-content` report they left out or approximated. It reads the `vwx-export/1` object and
# graphic rows of status `omitted` or `fallback` on each run's stderr (src/export_report.zig), and
# writes one row per kind, node_type, status, reason and detail, with each run of 4 or more digits
# in the detail (source offsets) read as `N`. Columns: kind, node_type, status, reason, detail,
# rows, cases, first_case (the first case in name order). Sorted by kind, node_type, status,
# reason, detail.
#
# Columns, tab-separated, one header row. `compare` diffs against them. Add a column only at the end.
#   case          the rosetta case
#   profile       the rosetta profile, for example `dxf.all-content`
#   state         `artifact` or `negative`, from the manifest
#   verdict       see below
#   exit          the `vwx-export dxf` exit code
#   types         record counts by type in the ENTITIES section, `TYPE=n` sorted and joined by
#                 `,`: ours. Every record counts, so VERTEX, SEQEND, ATTRIB and the paper-space
#                 VIEWPORT are included. Block contents are excluded.
#   ref_types     the same for the reference
#   layers        the same records counted by group 8 layer, `LAYER=n`: ours
#   ref_layers    the same for the reference
#   geom          the `vwx-export digests --geom` SHA-256 of both sides: `empty` when both digest no row,
#                 `match` when they are equal, else `differ`. `empty` counts as equal for the verdict.
#   solid         the same for `vwx-export digests --solid`, which digests 2D SOLID entities only. It reads
#                 `empty` for a pair with no 2D SOLID on either side, a 3DSOLID pair included.
#   extent        $EXTMIN and $EXTMAX x and y, `xmin,ymin,xmax,ymax` to 3 decimals: ours
#   ref_extent    the same for the reference. When ours holds a `<layer> (hidden)` layer, it is the
#                 extent of the reference of the same case whose hidden column reads `omit`.
#                 Vectorworks counts the shown hidden content in its extents. Ours leaves out the
#                 export's off layers.
#   blocks        `defined/filled`: BLOCK definitions without `*`, and those holding entities: ours
#   ref_blocks    the same for the reference
#   inserts       INSERT entities in model space and blocks: ours
#   ref_inserts   the same for the reference
#   attrib        `n/visible/invisible` ATTRIB counts: ours
#   ref_attrib    the same for the reference
#   note          for `partial` and `mismatch`, the columns that differ, joined by `,`. For another
#                 verdict, why the row is not scored. Else `-`. `hidden_layers` means that ours has
#                 an off layer that is not one of the export's off layers, or one of those that is on.
#   hidden        the records left out because their layer is off or frozen, `TYPE=n`: ours
#   ref_hidden    the same for the reference
#   solids        one item per ACIS body in the ACDSDATA section, sorted and joined by `;`:
#                 `lumps/faces/edges/vertices`, the surface record counts such as `plane=2+spline=2`,
#                 and the box of the vertex points after the body transform, `xmin,ymin,zmin,xmax,
#                 ymax,zmax` to 3 decimals. `unreadable` for a stream tools/acis.py cannot read. A
#                 3DSOLID counts when it is in ENTITIES or in a block that INSERTs reach from
#                 ENTITIES, and the audit rule below keeps each record on the way. The verdict
#                 compares the items without their surface counts. Vectorworks writes every face as
#                 spline-surface, the 6 planar faces of a box included, and ours writes plane-surface.
#   ref_solids    the same for the reference
#   geom_tol      for a pair whose geom differs, tools/rosetta-explain.py's reading of the digest rows:
#                 `exact`; `same-renamed` or `same-reordered` (every row matches at 0 mm, some naming
#                 another block, or some from another start vertex or direction); `within D` (every row
#                 matches with no point moved more than 0.01 mm; D the largest, in mm); or `differs`.
#                 Else `-`.
#   solids_tol    for a pair whose solids differ: `within D` (every body pairs with the same topology and
#                 box corners within 0.01 mm) or `differs`. Else `-`.
#   extent_why    for a pair whose extent differs, what sets the edges that differ: `nothing-drawn`,
#                 `off-layer`, `text` (an estimated text box) or `geometry`. Else `-`.
#                 `unread` in any of the three when the reading failed.
#
# `vwx-export audit` leaves out the ENTITIES and BLOCKS records on a layer that is off (group 62
# negative) or frozen (group 70 bit 1) before it fills the columns above. On the reference side
# that is every off or frozen layer. On our side it is one of the export's off layers, a name that ends in
# ` (hidden)`, ` (detail)`, ` (component)` or ` (3D)`, and a frozen layer. A layer-0 record in a block stays, because it takes
# the layer of its INSERT. extent and
# ref_extent are the header values as written, and a header extent can include records on an
# off layer.
# A field with no value reads `-`. A negative row fills only the ours columns.
#
# Verdicts:
#   match          every column pair above is equal
#   partial        types equal, another column pair differs
#   mismatch       types differ
#   export-failed  `vwx-export dxf` exited non-zero or wrote no DXF, or `vwx-export audit` failed (note
#                  `audit failed`)
#   unscored       a pair with a `working_copy` change, or a negative pair with an entity type that
#                  no mapped intent object explains while another intent object type has no `dxf`
#                  row in `entity_kinds`
#   missing-input  the source or the reference file is absent, or the intent record of a negative
#                  pair is absent or its SHA-256 differs from the manifest `intent_sha256`
#
# A negative pair has no reference. Its verdict reads ours against the case record and `entity_kinds`
# in $ROSETTA_DIR/ledger/intent.json ($ROSETTA_DIR/driver/MANIFEST.md). The entity types of each
# object type are those of every `dxf` row for it. VIEWPORT is left out, as in `entity_kinds`.
# The verdicts read entity types only. Counts are not compared, so five 3DSOLID for one extrude read
# like one.
#   empty             ours holds no entity
#   beyond-reference  every entity type of ours is one that the intent objects map to. An object type
#                     with no `dxf` row maps to nothing.
#   invented          ours holds an entity type that no intent object maps to, and every intent object
#                     type has a `dxf` row. This is a failure. It applies when ours draws an intent
#                     object as another entity type, for example a polyline as POLYLINE where
#                     `entity_kinds` maps polyline to SPLINE.
#
# Exit 0 when the scoreboard is written, 2 on a usage or setup error.
#
# compare reads two scoreboards by their header names, so a column added at the end is ignored. It
# pairs rows by case and profile, and prints one line per row that is not the same:
#   improved  the run row is better. Update the baseline in the same commit.
#   worse     the run row is worse. The line says what got worse.
#   new       the row is in the run only, for example a profile rosetta added, or the baseline row
#             reads missing-input and the run row has an input
#   missing   the row is in the baseline only
# A row is worse when one of these holds:
#   - its verdict ranks lower. For an artifact: match > partial > mismatch > export-failed. For a
#     negative: empty = beyond-reference > unscored > invented > export-failed.
#   - its verdict stays partial or mismatch, and `note` names a column that the baseline note does not
#   - both notes name extent, and one coordinate of extent lies farther from ref_extent than in the
#     baseline row
#   - it reads missing-input, and the baseline row did not
#   - its state differs from the baseline state, or one of its verdicts has no rank for its state.
#     The baseline needs a decision.
# A row is improved when its verdict ranks higher, or when its verdict stays partial or mismatch and
# `note` names fewer columns.
#
# compare prints the corpus of both scoreboards, from their .corpus files, and says when they differ.
# A different corpus prints only. It does not change the exit code.
#
# compare also reads open-rows.tsv beside the baseline when it exists. Each of its rows names a
# baseline column that took a worse value, and why: case, profile, column, old, new, fix_row
# (the reason the row stays open). compare prints one line per open row:
#   open      the run value differs from the reference value, ref_<column> in the run
#   FIXED     the run value equals the reference value. Remove the open row and update the
#             baseline in the same commit.
# An open row prints only. It does not change the exit code.
#
# compare also reads <baseline>.report.tsv when it exists, and <run>.report.tsv. Every line that
# differs prints, with `-` for the baseline and `+` for the run. A difference fails: the report has
# no better or worse, so the baseline's report is updated in the same commit.
# Exit 0 when no row is worse or missing and the reports are equal, 1 when one is or they differ,
# 2 on a usage error, an unreadable file or a row whose field count differs from its header.

set -u

if [ "${1:-}" = compare ]; then
    [ $# -eq 3 ] || { echo "usage: tools/rosetta-check.sh compare <baseline.tsv> <run.tsv>" >&2; exit 2; }
    exec python3 -I - "$2" "$3" <<'EOF'
import os, sys
RANK = {
    "artifact": {"match": 4, "partial": 3, "mismatch": 2, "export-failed": 1},
    "negative": {"empty": 4, "beyond-reference": 4, "unscored": 3, "invented": 2, "export-failed": 1},
}
NEED = ("case", "profile", "state", "verdict", "note")
def load(path):
    try:
        lines = open(path, encoding="utf-8").read().splitlines()
    except OSError as e:
        print("rosetta-check: %s" % e, file=sys.stderr)
        sys.exit(2)
    head = lines[0].split("\t") if lines else []
    if any(c not in head for c in NEED):
        print("rosetta-check: %s has no %s column" % (path, ",".join(c for c in NEED if c not in head)), file=sys.stderr)
        sys.exit(2)
    rows = {}
    for n, line in enumerate(lines[1:], 2):
        f = line.split("\t")
        if len(f) != len(head):
            print("rosetta-check: %s line %d (%s) has %d fields, the header %d" % (path, n, f[0], len(f), len(head)), file=sys.stderr)
            sys.exit(2)
        r = dict(zip(head, f))
        rows[(r["case"], r["profile"])] = r
    return rows
def cols(note):
    return set(note.split(",")) - {"-"}
def extent_away(b, r):
    try:
        bx, rx, ref = ([float(v) for v in row.get(c, "-").split(",")] for row, c in ((b, "extent"), (r, "extent"), (r, "ref_extent")))
    except ValueError:
        return []
    return [n for n, x, y, z in zip(("xmin", "ymin", "xmax", "ymax"), bx, rx, ref) if abs(y - z) > abs(x - z) + 1e-9]
def judge(b, r):
    """Return ("worse" | "improved" | "new" | None, what changed)."""
    bv, rv = b["verdict"], r["verdict"]
    if r["state"] != b["state"]:
        return "worse", "state %s -> %s" % (b["state"], r["state"])
    if rv == "missing-input" or bv == "missing-input":
        if rv == bv:
            return None, ""
        if rv == "missing-input":
            return "worse", "%s -> missing-input (%s)" % (bv, r["note"])
        return "new", "missing-input -> %s" % rv
    rank = RANK.get(b["state"], {})
    if bv not in rank or rv not in rank:
        return (None, "") if bv == rv else ("worse", "verdict %s -> %s has no rank" % (bv, rv))
    if rank[rv] != rank[bv]:
        return ("worse" if rank[rv] < rank[bv] else "improved"), "%s -> %s" % (bv, rv)
    if rv == bv and rv in ("partial", "mismatch"):
        gained, lost = cols(r["note"]) - cols(b["note"]), cols(b["note"]) - cols(r["note"])
        if gained:
            return "worse", "%s, differs now in %s" % (rv, ",".join(sorted(gained)))
        if "extent" in cols(b["note"]) & cols(r["note"]):
            away = extent_away(b, r)
            if away:
                return "worse", "%s, extent farther from ref_extent in %s" % (rv, ",".join(away))
        if lost:
            return "improved", "%s, equal now in %s" % (rv, ",".join(sorted(lost)))
    return None, ""
base, run = load(sys.argv[1]), load(sys.argv[2])
def corpus(path):
    path = (path[:-4] if path.endswith(".tsv") else path) + ".corpus"
    try:
        kv = dict(line.split("\t", 1) for line in open(path, encoding="utf-8").read().splitlines() if "\t" in line)
    except OSError:
        return "not recorded"
    return "rosetta %s, manifest %s" % (kv.get("rosetta", "-"), kv.get("manifest_sha256", "-"))
cb, cr = corpus(sys.argv[1]), corpus(sys.argv[2])
if cb == cr:
    print("corpus    %s" % cb)
else:
    print("corpus    differs: baseline %s; run %s" % (cb, cr))
n = dict.fromkeys(("same", "improved", "new", "worse", "missing"), 0)
for key in sorted(set(base) | set(run)):
    if key not in run:
        kind, what = "missing", "baseline %s, not in the run" % base[key]["verdict"]
    elif key not in base:
        kind, what = "new", run[key]["verdict"]
    else:
        kind, what = judge(base[key], run[key])
        kind = kind or "same"
    n[kind] += 1
    if kind != "same":
        print("%-8s  %s  %s  %s" % (kind, key[0], key[1], what))
print("rosetta-check: " + ", ".join("%s %d" % (k, v) for k, v in n.items()))
openpath = os.path.join(os.path.dirname(sys.argv[1]), "open-rows.tsv")
if os.path.isfile(openpath):
    lines = open(openpath, encoding="utf-8").read().splitlines()
    head = lines[0].split("\t")
    for line in lines[1:]:
        o = dict(zip(head, line.split("\t")))
        r = run.get((o["case"], o["profile"]))
        now = r[o["column"]] if r else "not in the run"
        kind = "FIXED" if r and now == r["ref_" + o["column"]] else "open"
        print("%-8s  %s  %s  %s %s -> %s, now %s, fix %s" % (kind, o["case"], o["profile"], o["column"],
              o["old"], o["new"], now, o["fix_row"]))
def report(path):
    path = (path[:-4] if path.endswith(".tsv") else path) + ".report.tsv"
    try:
        return open(path, encoding="utf-8").read().splitlines()
    except OSError:
        return None
rb, rr = report(sys.argv[1]), report(sys.argv[2])
moved = 0
if rb is not None:
    if rr is None:
        print("report    the run has no report")
        moved = 1
    else:
        lost = [l for l in rb if l not in set(rr)]
        got = [l for l in rr if l not in set(rb)]
        for l in lost:
            print("report  - %s" % l.replace("\t", "  "))
        for l in got:
            print("report  + %s" % l.replace("\t", "  "))
        moved = 1 if lost or got or rb != rr else 0
        print("rosetta-check: report %s" % ("differs; update the baseline report" if moved else "equal"))
sys.exit(1 if n["worse"] or n["missing"] or moved else 0)
EOF
fi

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
MATCH=
case ${1:-} in
    --match-vectorworks) MATCH=$1; shift ;;
esac
if [ -n "$MATCH" ] && [ "${1:-}" = compare ]; then
    echo "rosetta-check: $MATCH is for a run. compare takes no flag." >&2
    exit 2
fi
. "$ROOT/tools/rosetta-corpus.sh"
ROSETTA_DIR=$(rosetta_dir "$ROOT")
# Zig names the Windows binary vwx-export.exe.
case $(uname -s) in MINGW* | MSYS* | CYGWIN*) VWX=${VWX:-$ROOT/zig-out/bin/vwx-export.exe} ;; esac
VWX=${VWX:-$ROOT/zig-out/bin/vwx-export}
. "$ROOT/tools/vwx-tmp.sh"
OUT=${1:-$ROOT/tests/rosetta/${MATCH:+match/}scoreboard.tsv}
MANIFEST=$ROSETTA_DIR/ledger/manifest.json

if [ ! -f "$MANIFEST" ]; then
    _pin=$(awk -F'\t' '$1 == "rosetta" { print $2 }' "$ROOT/tests/rosetta/scoreboard.corpus" 2>/dev/null)
    echo "rosetta-check: no corpus at $ROSETTA_DIR (no ledger/manifest.json)" >&2
    echo "rosetta-check: the scoreboards are pinned to $ROSETTA_URL at ${_pin:-an unrecorded commit}." >&2
    echo "rosetta-check: clone it there, or set ROSETTA_DIR to a copy:" >&2
    echo "    git clone $ROSETTA_URL '$ROSETTA_DIR' && git -C '$ROSETTA_DIR' checkout ${_pin:-<commit>}" >&2
    exit 2
fi
[ -x "$VWX" ] || { echo "rosetta-check: no binary at $VWX" >&2; exit 2; }
mkdir -p "$VWX_TMP/rosetta-check" "$(dirname -- "$OUT")" || exit 2
. "$ROOT/tools/disk-floor.sh"
if ! _floor=$(disk_floor "$VWX_TMP/rosetta-check" "${VWX_ROSETTA_FLOOR_GB-1}" VWX_ROSETTA_FLOOR_GB); then
    echo "rosetta-check: FAIL (disk) - $_floor; nothing was written to $VWX_TMP/rosetta-check" >&2
    exit 2
fi
WORK=$(mktemp -d "$VWX_TMP/rosetta-check/run.XXXXXX") || exit 2
echo "rosetta-check: work in $WORK" >&2

# pairs.tsv: case, profile, state, source, reference, working_copy (`yes` or `-`), hidden, classes,
# acis, scope.
# Paths are absolute. hidden is `omit` when the profile's `state_overrides.hidden_content` is
# `as_saved`, else `-`. Vectorworks then leaves out the objects of a hidden class, and `vwx-export dxf` gets
# --omit-hidden-classes. classes is `classes` when the profile's `options.classes_as_layers` is
# true, else `-`. Vectorworks then writes each entity on its class name, and `vwx-export dxf` gets
# --classes-as-layers. acis is `off` when the profile's `options.acis_solids` is false, else `-`.
# Vectorworks then writes each solid as 3DFACEs, and `vwx-export dxf` gets --vw-acis=0 in both modes.
# scope is `current` when the profile has no `options.layer_scope`, else `-`.
# Vectorworks then exports the active layer, and `vwx-export dxf --match-vectorworks` gets
# --vw-export=current-layer.
python3 -I - "$MANIFEST" "$ROSETTA_DIR" "$ROOT/tests/rosetta/extra-pairs.tsv" > "$WORK/pairs.tsv" <<'EOF' || exit 2
import csv, json, os, sys
manifest, root, extra = sys.argv[1], sys.argv[2], sys.argv[3]
# The loop below splits each line into fields, the last one scope, so each line ends in \n alone. Python on Windows
# ends a text line in \r\n, and scope would read `current\r`.
sys.stdout.reconfigure(newline="\n")
def resolve(p):
    if not p:
        return "-"
    return p if os.path.isabs(p) else os.path.join(root, p)
m = json.load(open(manifest, encoding="utf-8"))
if m.get("schema") != "rosetta-manifest/1":
    sys.exit("rosetta-check: unknown manifest schema %r" % m.get("schema"))
profiles = {}
def profile_json(profile):
    if profile not in profiles:
        path = os.path.join(root, "driver/inventory/pack-skeleton/profiles", profile + ".json")
        profiles[profile] = json.load(open(path, encoding="utf-8"))
    return profiles[profile]
def hidden(profile):
    return "omit" if profile_json(profile).get("state_overrides", {}).get("hidden_content") == "as_saved" else "-"
def acis(profile):
    return "off" if profile_json(profile).get("options", {}).get("acis_solids") is False else "-"
def scope(profile):
    return "-" if profile_json(profile).get("options", {}).get("layer_scope") else "current"
def classes(profile):
    return "classes" if profile_json(profile).get("options", {}).get("classes_as_layers") else "-"
pairs = [p for p in m["pairs"] if p["format"] == "dxf"]
for r in csv.DictReader(open(extra, encoding="utf-8"), delimiter="\t"):
    pairs.append(dict(r, state="artifact"))
for p in sorted(pairs, key=lambda p: (p["case"], p["profile"])):
    print("\t".join([p["case"], p["profile"], p["state"], resolve(p.get("source_path")), resolve(p.get("artifact_path")),
                     "yes" if p.get("working_copy") else "-", hidden(p["profile"]), classes(p["profile"]), acis(p["profile"]), scope(p["profile"])]))
EOF

while IFS='	' read -r case profile state src ref wc hidden classes acis scope; do
    d=$WORK/$case/$profile
    mkdir -p "$d"
    printf '%s\n' "$state" > "$d/state"
    printf '%s\n' "$wc" > "$d/working_copy"
    if [ ! -f "$src" ]; then
        echo missing > "$d/exit"
        continue
    fi
    set --
    [ "$hidden" = omit ] && set -- --omit-hidden-classes
    [ "$classes" = classes ] && set -- "$@" --classes-as-layers
    [ "$acis" = off ] && set -- "$@" --vw-acis=0
    [ "$scope" = current ] && [ -n "$MATCH" ] && set -- "$@" --vw-export=current-layer
    "$VWX" dxf "$src" "$d/ours.dxf" $MATCH "$@" > "$d/dxf.out" 2> "$d/dxf.err"
    echo $? > "$d/exit"
    [ -f "$d/ours.dxf" ] || continue
    if [ "$state" = artifact ] && [ -f "$ref" ]; then
        "$VWX" audit "$d/ours.dxf" --ref="$ref" --json > "$d/audit.json" 2> "$d/audit.err"
    else
        "$VWX" audit "$d/ours.dxf" --json > "$d/audit.json" 2> "$d/audit.err"
    fi
    [ "$state" = artifact ] && [ ! -f "$ref" ] && echo missing > "$d/ref_missing"
done < "$WORK/pairs.tsv"

python3 -I - "$WORK" "$MANIFEST" "$ROSETTA_DIR" "$ROOT/tools" "$VWX" > "$WORK/scoreboard.tsv" <<'EOF' || exit 2
import collections, hashlib, importlib.util, json, os, sys
work, manifest, root, tools, vwx = sys.argv[1:6]
sys.path.insert(0, tools)
import acis
os.environ["VWX"] = vwx
_spec = importlib.util.spec_from_file_location("rosetta_explain", os.path.join(tools, "rosetta-explain.py"))
explain = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(explain)
pairs = json.load(open(manifest, encoding="utf-8"))["pairs"]
entries = {(p["case"], p["profile"]): p for p in pairs if p["format"] == "dxf"}
cols = ["case", "profile", "state", "verdict", "exit", "types", "ref_types", "layers", "ref_layers", "geom", "solid",
        "extent", "ref_extent", "blocks", "ref_blocks", "inserts", "ref_inserts", "attrib", "ref_attrib", "note",
        "hidden", "ref_hidden", "solids", "ref_solids", "geom_tol", "solids_tol", "extent_why"]
def clean(s):
    return s.replace("\t", " ").replace("\n", " ")
def counts(c):
    return ",".join("%s=%d" % (clean(k), c[k]) for k in sorted(c)) if c else "-"
def side(j):
    return {
        "extent": ",".join("0.000" if v == "-0.000" else v for v in j["extent"]) if j.get("extent") else "-",
        "blocks": "%d/%d" % (j["blocks"]["defined"], j["blocks"]["filled"]),
        "inserts": str(j["inserts"]),
        "attrib": "%d/%d/%d" % (j["attrib"]["n"], j["attrib"]["visible"], j["attrib"]["invisible"]),
        "hidden": counts(j["hidden"]["types"]),
    }
# The SHA-256 of no input: the digest of a side with no row of that kind.
EMPTY = "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
def digest(ours, ref):
    if ours == ref:
        return "empty" if ours == EMPTY else "match"
    return "differ"
intents = {}
def intent(path):
    if path not in intents:
        try:
            i = json.load(open(os.path.join(root, path), encoding="utf-8"))
        except (OSError, ValueError):
            i = None
        intents[path] = i if i and i.get("schema") == "rosetta-intent/1" else None
    return intents[path]
def negative(entry, types):
    i = intent(entry["intent_path"]) if entry.get("intent_path") else None
    rec = i["cases"].get(entry["case"]) if i else None
    if rec is None:
        return "missing-input", "intent absent"
    # The digest rule of the corpus's driver/MANIFEST.md, section ledger/intent.json.
    text = json.dumps(rec, sort_keys=True, ensure_ascii=False, separators=(",", ":"))
    if hashlib.sha256(text.encode()).hexdigest() != entry.get("intent_sha256"):
        return "missing-input", "intent_sha256 differs"
    drawn = set(types) - {"VIEWPORT"}
    if not drawn:
        return "empty", "no entity"
    kinds, unmapped = set(), set()
    for o in rec.get("objects", []):
        key = (o["type"], o.get("plugin"))
        rows = [k for k in i["entity_kinds"] if k["format"] == "dxf" and (k["type"], k.get("plugin")) == key]
        for k in rows:
            kinds.update(k["entities"])
        if not rows:
            unmapped.add(" ".join(filter(None, key)))
    if not drawn - kinds:
        return "beyond-reference", "in intent: " + ",".join(sorted(drawn))
    # A type with no dxf row might explain the rest.
    if unmapped:
        return "unscored", "no dxf entity_kinds row for " + ",".join(sorted(unmapped))
    return "invented", "not in intent: " + ",".join(sorted(drawn - kinds))
ARCHIVE = (" (hidden)", " (detail)", " (component)", " (3D)")
def shown(path, ref):
    # The handles of the 3DSOLIDs reached from ENTITIES through INSERTs, past the layers that
    # `vwx-export audit` leaves out for this side.
    off, blocks, top = set(), {}, []
    section = block = rec = None
    with open(path, "rb") as f:
        for code, value in acis.parse_groups(acis.file_lines(f)):
            v = value.strip()
            if code == 0:
                if rec and rec[0] == "LAYER" and section == "TABLES":
                    if (rec[3] < 0 or rec[4] & 1) and (ref or rec[4] & 1 or rec[1].endswith(ARCHIVE)):
                        off.add(rec[1])
                elif rec and section in ("ENTITIES", "BLOCKS") and rec[0] not in ("BLOCK", "ENDBLK"):
                    (top if section == "ENTITIES" else blocks.setdefault(block, [])).append(rec)
                rec = [v, "0", None, 0, 0]
                if v == "ENDSEC":
                    section = None
            elif rec is None:
                continue
            elif code == 2 and rec[0] == "SECTION":
                section = v
            elif code == 2 and rec[0] == "BLOCK":
                block = v
            elif code == 2 and rec[0] in ("LAYER", "INSERT"):
                rec[1 if rec[0] == "LAYER" else 2] = v
            elif code == 8 and rec[0] != "LAYER":
                rec[1] = v
            elif code == 5 and rec[0] not in ("LAYER", "INSERT"):
                rec[2] = v
            elif code == 62 and rec[0] == "LAYER":
                rec[3] = int(v)
            elif code == 70 and rec[0] == "LAYER":
                rec[4] = int(v)
    keep, path_ = set(), []
    def walk(recs, nested):
        for t, lay, x, _, _ in recs:
            if lay in off and not (nested and lay == "0"):
                continue
            if t == "3DSOLID":
                keep.add(x)
            elif t == "INSERT" and x not in path_:
                path_.append(x)
                walk(blocks.get(x, []), True)
                path_.pop()
    walk(top, False)
    return keep
def solids(path, ref):
    items = []
    keep = shown(path, ref)
    with open(path, "rb") as f:
        for rec in acis.collect_asm_records(acis.parse_groups(acis.file_lines(f))):
            if rec["handle"] not in keep:
                continue
            try:
                records = acis.read_sab(rec["data"])[1]
            except acis.SabError:
                items.append("unreadable")
                continue
            n = collections.Counter(r.name for r in records)
            surfaces = "+".join("%s=%d" % (k[:-len("-surface")], v) for k, v in sorted(n.items()) if k.endswith("-surface"))
            # A body transform is 9 matrix entries by rows, a translation and a scale. Points are row vectors.
            m, t, k = [1.0, 0, 0, 0, 1, 0, 0, 0, 1], [0.0, 0, 0], 1.0
            for r in records:
                if r.name == "transform":
                    w = [float(x) for x in next(v for _, tag, v in r.fields if tag == 0x12).split()[:13]]
                    m, t, k = w[:9], w[9:12], w[12]
            pts = [[k * sum(p[i] * m[3 * i + j] for i in range(3)) + t[j] for j in range(3)]
                   for p in (next(v for _, tag, v in r.fields if tag == 0x13) for r in records if r.name == "point")]
            box = ",".join("%.3f" % (round(v, 3) + 0.0) for v in [min(q[i] for q in pts) for i in range(3)] +
                           [max(q[i] for q in pts) for i in range(3)]) if pts else "-"
            items.append("%d/%d/%d/%d %s %s" % (n["lump"], n["face"], n["edge"], n["vertex"], surfaces or "-", box))
    return ";".join(sorted(items, key=solidkey)) or "-"
def solidkey(item):
    w = item.split(" ")
    return " ".join(w[:1] + w[2:])
def solidskey(col):
    return sorted(solidkey(i) for i in col.split(";"))
def read(path):
    try:
        return open(path, encoding="utf-8").read().strip()
    except OSError:
        return None
def audit(case, profile):
    raw = read(os.path.join(work, case, profile, "audit.json"))
    # extent keeps its 3-decimal text: the numbers are compared as written.
    try:
        return json.loads(raw, parse_float=str) if raw else None
    except ValueError:
        return None
# The profile per case whose hidden column is `omit`: Vectorworks leaves the hidden classes out.
omit = {}
for line in open(os.path.join(work, "pairs.tsv"), encoding="utf-8"):
    f = line.rstrip("\n").split("\t")
    if f[6] == "omit":
        omit[f[0]] = f[1]
print("\t".join(cols))
for line in open(os.path.join(work, "pairs.tsv"), encoding="utf-8"):
    case, profile, _, _, refpath = line.split("\t")[:5]
    d = os.path.join(work, case, profile)
    state, wc, ex = read(d + "/state"), read(d + "/working_copy"), read(d + "/exit")
    r = dict.fromkeys(cols, "-")
    r.update(case=case, profile=profile, state=state, exit=ex if ex != "missing" else "-")
    j = audit(case, profile)
    if ex == "missing":
        r.update(verdict="missing-input", note="source absent")
    elif ex != "0" or not os.path.isfile(d + "/ours.dxf"):
        r.update(verdict="export-failed")
    elif j is None:
        r.update(verdict="export-failed", note="audit failed")
    if j is not None:
        o = side(j)
        r.update(types=counts(j["types"]), layers=counts(j["layers"]), solids=solids(d + "/ours.dxf", False), **o)
        ref = j.get("ref")
        if ref is not None:
            r["ref_solids"] = solids(refpath, True)
            f = side(ref)
            r.update(ref_types=counts(j["ref_types"]), ref_layers=counts(j["ref_layers"]),
                     geom=digest(j["geomdigest"], ref["geomdigest"]),
                     solid=digest(j["soliddigest"], ref["soliddigest"]),
                     **{"ref_" + k: v for k, v in f.items()})
            # Vectorworks counts hidden content in the extents of a profile that shows it. Ours
            # leaves out the entities of the off `<layer> (hidden)` layers, so ref_extent comes from
            # the reference of the case's `omit` profile.
            s = audit(case, omit[case]) if case in omit and profile != omit[case] else None
            if any(k.endswith(" (hidden)") for k in j["layers"]) and s and s.get("ref"):
                r["ref_extent"] = side(s["ref"])["extent"]
    if r["verdict"] == "-":
        if state == "negative":
            verdict, note = negative(entries[(case, profile)], j["types"])
            r.update(verdict=verdict, note=clean(note))
        elif wc == "yes":
            r.update(verdict="unscored", note="working_copy")
        elif read(d + "/ref_missing"):
            r.update(verdict="missing-input", note="reference absent")
        else:
            differ = [k for k in ("types", "layers") if r[k] != r["ref_" + k]]
            differ += [k for k in ("geom", "solid") if r[k] == "differ"]
            differ += [k for k in ("extent", "blocks", "inserts", "attrib") if r[k] != r["ref_" + k]]
            differ += ["solids"] if solidskey(r["solids"]) != solidskey(r["ref_solids"]) else []
            differ += [] if j["checks"]["hidden_layers"] else ["hidden_layers"]
            verdict = "match" if not differ else "mismatch" if "types" in differ else "partial"
            r.update(verdict=verdict, note=",".join(differ) or "-")
            for c, k, f in (("geom", "geom_tol", lambda: explain.explain_geom(d, refpath, j)),
                            ("solids", "solids_tol", lambda: explain.explain_solids(
                                r, explain.insunits(d + "/ours.dxf"), explain.insunits(refpath))),
                            ("extent", "extent_why", lambda: explain.explain_extent(d, refpath))):
                if c in differ:
                    try:
                        r[k] = f()[0]
                    except Exception:
                        # An explanatory column never stops the board.
                        r[k] = "unread"
    print("\t".join(r[c] for c in cols))
EOF

cp "$WORK/scoreboard.tsv" "$OUT" || exit 2
rosetta_corpus "$ROSETTA_DIR" > "${OUT%.tsv}.corpus" || exit 2
if [ -z "$MATCH" ]; then
    python3 -I - "$WORK" > "${OUT%.tsv}.report.tsv" <<'EOF' || exit 2
import collections, json, os, re, sys
work = sys.argv[1]
rows, cases = collections.Counter(), collections.defaultdict(set)
for case in sorted(os.listdir(work)):
    err = os.path.join(work, case, "dxf.all-content", "dxf.err")
    if not os.path.isfile(err):
        continue
    for line in open(err, errors="replace", encoding="utf-8"):
        if not line.startswith('{"schema":"vwx-export/1"'):
            continue
        try:
            r = json.loads(line)
        except ValueError:
            continue
        if r.get("kind") not in ("object", "graphic") or r.get("status") not in ("omitted", "fallback"):
            continue
        detail = re.sub(r"[0-9]{4,}", "N", str(r.get("detail") or "-")).replace("\t", " ")
        k = (r["kind"], "%d" % r.get("node_type", 0), r["status"], str(r.get("reason") or "-"), detail)
        rows[k] += 1
        cases[k].add(case)
print("kind\tnode_type\tstatus\treason\tdetail\trows\tcases\tfirst_case")
for k in sorted(rows, key=lambda k: (k[0], int(k[1])) + k[2:]):
    print("\t".join(k + (str(rows[k]), str(len(cases[k])), min(cases[k]))))
EOF
fi
awk -F'\t' 'NR > 1 { n[$4]++ } END { for (v in n) printf "rosetta-check: %s %d\n", v, n[v] }' "$OUT" | sort >&2
if [ "${KEEP:-0}" = 1 ]; then
    echo "rosetta-check: KEEP=1 keeps $WORK" >&2
else
    . "$ROOT/tools/discard.sh"
    discard "$WORK"
    echo "rosetta-check: the scoreboard is $OUT; deleted $WORK (KEEP=1 keeps it)" >&2
fi
exit 0
