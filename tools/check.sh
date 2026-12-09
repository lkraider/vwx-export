#!/bin/sh
# Every check that needs only this repository and the public rosetta corpus, with one verdict.
#
#   sh tools/check.sh                 every check
#   sh tools/check.sh --only PARTS    the parts named, comma-separated (the list below)
#   sh tools/check.sh --update        rewrite the goldens of the `goldens` part from this build, and
#                                     docs/COVERAGE.md from the committed scoreboards
#
# Exit 0 only when every check passed. A check whose input is missing (zig, python3, the corpus,
# a fixture, a golden) is a FAIL with the reason, never a skip: a check that cannot run has
# measured nothing, and a pass would say it had.
#
# Parts, in the order they run:
#   tools      zig 0.16 and python3 3.10 or later on PATH
#   build      `zig build`, the binary every later part runs
#   tests      `zig build test`, `test-check` and `test-raster`
#   fixtures   `zig build fixtures` rebuilds the .stream and .census files of
#              tests/m3d-complete-export/fixtures/, and each equals the committed file byte for byte
#   goldens    `sections --list` and `decode` of the synthetic document, of each header stub in
#              tests/stubs and of each document in tests/public, and the document unit of each unit
#              fixture, against tests/golden.
#              tools/make_synthetic.py and tools/make_unit_fixtures.py write the fixtures for each run.
#   cli        --version prints build.zig.zon's version; an unrecognised flag writes no file and exits
#              non-zero; a valid export writes one; an output path whose parent is missing is refused
#              before the export runs. It exports a rosetta source (ROSETTA_DIR)
#   exitcodes  the exit status of every command on malformed inputs made from a rosetta source
#              (tools/lib/corpus/fuzz.py --check): truncations, byte flips, node header flips. It needs
#              the rosetta corpus (ROSETTA_DIR)
#   selftests  the cases of tests/compare, tests/render, tests/solid-visual, tests/solid-placement and tests/acis
#   coverage   docs/COVERAGE.md is what tools/coverage.py writes from the committed scoreboards
#   rosetta    tools/rosetta-check.sh in the default and match modes, each against its committed
#              scoreboard; a worse row fails. The corpus must be the one the scoreboards are pinned
#              to (tests/rosetta/scoreboard.corpus).
#
# Environment:
#   VWX          the binary, default zig-out/bin/$BIN
#   ROSETTA_DIR  the rosetta corpus, a clone of https://github.com/lkraider/vwx-rosetta. The default
#                is vwx-rosetta/ beside this repository's checkout (tools/rosetta-corpus.sh).
#   CHECK_OUT    keep the rosetta scoreboards and their comparison under this directory
#
# Output: one line per check, `  ok    <check>` or `  FAIL  <check>` with indented detail, then
# `check: N ok, M failed`. A larger test script can run some parts with --only and count these
# lines with its own.
set -u

BIN=vwx-export
# Zig names the Windows binary vwx-export.exe.
case $(uname -s) in MINGW* | MSYS* | CYGWIN*) BIN=vwx-export.exe ;; esac
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
VWX=${VWX:-$ROOT/zig-out/bin/$BIN}
GOLD=$ROOT/tests/golden
. "$ROOT/tools/discard.sh"
# Work data (TMPDIR, the raster build cache) goes under VWX_TMP_DEFAULT, as for every tool here.
. "$ROOT/tools/vwx-tmp.sh"
. "$ROOT/tools/zig.sh"
. "$ROOT/tools/rosetta-corpus.sh"

all=tools,build,tests,fixtures,goldens,cli,exitcodes,selftests,coverage,rosetta
parts=$all
update=no
while [ $# -gt 0 ]; do
    case $1 in
        --only) [ $# -ge 2 ] || { echo "check: --only needs a list of parts ($all)" >&2; exit 2; }
            parts=$2; shift 2 ;;
        --update) update=yes; shift ;;
        *) echo "check: unknown argument $1; usage: sh tools/check.sh [--only PARTS] [--update]" >&2; exit 2 ;;
    esac
done
# An empty list would run nothing and pass, and a pass that measured nothing is what this script rules out.
[ -n "$(echo "$parts" | tr -d ', ')" ] || { echo "check: --only needs at least one part ($all)" >&2; exit 2; }
for p in $(echo "$parts" | tr ',' ' '); do
    case ",$all," in *",$p,"*) ;; *) echo "check: unknown part $p (parts: $all)" >&2; exit 2 ;; esac
done
want() { case ",$parts," in *",$1,"*) return 0 ;; *) return 1 ;; esac; }

WORK=$(mktemp -d "$TMPDIR/vwx-check.XXXXXX")
trap 'discard "$WORK"; vwx_tmp_done' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

pass=0
fail=0
ok() { echo "  ok    $1"; pass=$((pass + 1)); }
bad() { echo "  FAIL  $1"; fail=$((fail + 1)); }
# detail FILE [N]: the first N (12) lines of FILE, indented under the FAIL line.
detail() { sed -n "1,${2:-12}p" "$1" | grep -v '^$' | sed 's/^/        /'; }

zig_on_path || true
have_python=no
if command -v python3 > /dev/null 2>&1 &&
    python3 -c 'import sys; sys.exit(sys.version_info < (3, 10))' 2> /dev/null; then
    have_python=yes
fi

if want tools; then
    if [ -z "${ZIG:-}" ]; then
        bad "zig (not on PATH; install Zig 0.16 from https://ziglang.org/download/)"
    else
        zv=$("$ZIG" version 2>&1)
        case $zv in
            0.16.*) ok "zig $zv" ;;
            *) bad "zig $zv (this repository builds with Zig 0.16)" ;;
        esac
    fi
    if [ "$have_python" = yes ]; then
        ok "python3 $(python3 -c 'import platform; print(platform.python_version())')"
    else
        bad "python3 (3.10 or later is not on PATH; the goldens, cli and selftests parts need it)"
    fi
fi

if want build; then
    if [ -z "${ZIG:-}" ]; then
        bad "zig build (zig is not on PATH)"
    elif (cd "$ROOT" && "$ZIG" build) > "$WORK/build.out" 2>&1; then
        ok "zig build ($VWX)"
    else
        bad "zig build"
        detail "$WORK/build.out" 20
    fi
fi

# test: src/main.zig and every module it imports. Some rules have no instance in any document
# here (a layer name that dxfName changes), and these tests are the only thing that runs them.
# test-check: the complete-export checker and its synthetic fixtures. test-raster: the raster that
# the render and solid-visual selftests load; it imports nothing from src/. A test that writes to
# stderr fails the step: zig prints it as a failed command even when every test passes.
if want tests; then
    for t in test test-check test-raster; do
        if [ -z "${ZIG:-}" ]; then
            bad "zig build $t (zig is not on PATH)"
        elif (cd "$ROOT" && "$ZIG" build "$t" --summary all) > "$WORK/$t.out" 2>&1 &&
            ! grep -q '^failed command' "$WORK/$t.out"; then
            ok "zig build $t ($(grep -o '[0-9]*/[0-9]* tests passed' "$WORK/$t.out" | tail -1))"
        else
            bad "zig build $t"
            grep -v 'OK$' "$WORK/$t.out" | sed -n '1,12p' | sed 's/^/        /'
        fi
    done
fi

# fixtures: tests/m3d-complete-export/fixture_gen.zig writes the synthetic streams that test-check
# embeds, and their census rows. The committed copies must be what it writes, so they rebuild from
# this repository alone. The .stderr and .dxf beside them are recorded exporter output and are not
# rebuilt (tests/m3d-complete-export/fixtures/README.md).
if want fixtures; then
    fx=$ROOT/tests/m3d-complete-export/fixtures
    mkdir -p "$WORK/fixtures"
    if [ -z "${ZIG:-}" ]; then
        bad "zig build fixtures (zig is not on PATH)"
    elif ! (cd "$ROOT" && "$ZIG" build fixtures -Dfixtures-out="$WORK/fixtures") > "$WORK/fixtures.out" 2>&1; then
        bad "zig build fixtures"
        detail "$WORK/fixtures.out" 20
    else
        n=0
        : > "$WORK/fixtures.diff"
        for f in "$fx"/*.stream "$fx"/*.census; do
            n=$((n + 1))
            cmp -s "$f" "$WORK/fixtures/${f##*/}" || echo "${f##*/} differs or was not written" >> "$WORK/fixtures.diff"
        done
        for f in "$WORK"/fixtures/*; do
            [ -f "$fx/${f##*/}" ] || echo "${f##*/} is written but not committed" >> "$WORK/fixtures.diff"
        done
        if [ -s "$WORK/fixtures.diff" ]; then
            bad "fixtures ($(wc -l < "$WORK/fixtures.diff" | tr -d ' ') of $n files differ)"
            detail "$WORK/fixtures.diff"
        else
            ok "fixtures ($n files rebuilt byte for byte)"
        fi
    fi
fi

# The parts below run the binary. One that is missing fails each of their checks by name.
binary() {
    [ -x "$VWX" ] && return 0
    bad "$1 (no binary at $VWX; run the build part or zig build)"
    return 1
}
python() {
    [ "$have_python" = yes ] && return 0
    bad "$1 (python3 3.10 or later is not on PATH)"
    return 1
}

# golden LABEL NAME GOT: GOT against the golden NAME in tests/golden, or written there with --update.
golden() {
    if [ "$update" = yes ]; then
        cp "$3" "$GOLD/$2"
        ok "$1 (wrote tests/golden/$2)"
    elif [ ! -f "$GOLD/$2" ]; then
        bad "$1 (no tests/golden/$2; run with --update)"
    elif cmp -s "$GOLD/$2" "$3"; then
        ok "$1"
    else
        bad "$1"
        diff -u "$GOLD/$2" "$3" | sed -n '3,40p' | sed 's/^/        /'
    fi
}

# The fixtures are built rather than committed: they are deterministic, so building them per run
# costs nothing and leaves no committed copy to drift. The document unit rescales every coordinate
# in the export, and both the offset it sits at and the encoding of its name change between
# versions - 0x190 with a length-prefixed ASCII name in VW20 to VW23.0.3, 0x1a0 with UTF-16LE in
# VW23.0.6, 0x1ac with UTF-16LE in VW23.0.2 and VW24. Each variant gets its own golden, so a
# regression names the version it broke.
if want goldens; then
    fx=$WORK/fixtures
    mkdir -p "$fx"
    made=no
    if [ "$have_python" = yes ] &&
        python3 "$ROOT/tools/make_synthetic.py" "$fx/synthetic-layers.vwx" > "$WORK/make.out" 2>&1 &&
        python3 "$ROOT/tools/make_unit_fixtures.py" "$fx" >> "$WORK/make.out" 2>&1; then
        made=yes
    fi
    if [ "$made" = no ]; then
        [ "$have_python" = yes ] || echo "python3 3.10 or later is not on PATH" > "$WORK/make.out"
        bad "goldens (the fixture makers did not run)"
        detail "$WORK/make.out"
    elif binary "goldens"; then
        # Non-zero is expected for the malformed decode fixture; its report is golden data.
        "$VWX" sections "$fx/synthetic-layers.vwx" --list > "$WORK/synthetic.list" 2>/dev/null || true
        golden "synthetic sections --list" synthetic.list.txt "$WORK/synthetic.list"
        "$VWX" decode "$fx/synthetic-layers.vwx" > "$WORK/synthetic.decode" 2>/dev/null || true
        golden "synthetic decode" synthetic.decode.txt "$WORK/synthetic.decode"
        # Each unit fixture and each unit golden must have the other, so a fixture the maker
        # stops writing fails instead of dropping its check.
        nu=0
        for f in "$fx"/unit-*.vwx; do
            [ -e "$f" ] || continue
            nu=$((nu + 1))
            n=$(basename "$f" .vwx)
            { "$VWX" info "$f" 2>/dev/null || true; } | sed -n 's/^document unit   //p' > "$WORK/$n.unit"
            golden "$n unit" "$n.unit.txt" "$WORK/$n.unit"
        done
        [ "$nu" -gt 0 ] || bad "unit (tools/make_unit_fixtures.py wrote no unit-*.vwx)"
        if [ "$update" = no ]; then
            for g in "$GOLD"/unit-*.unit.txt; do
                [ -e "$g" ] || continue
                n=$(basename "$g" .unit.txt)
                [ -e "$fx/$n.vwx" ] || bad "$n unit (tools/make_unit_fixtures.py wrote no $n.vwx)"
            done
        fi
        # The header stubs of tests/stubs (DROID test files, see its README): a header and no body.
        ns=0
        for f in "$ROOT"/tests/stubs/*.vwx; do
            [ -e "$f" ] || continue
            ns=$((ns + 1))
            n=stub-$(basename "$f" .vwx)
            "$VWX" sections "$f" --list > "$WORK/$n.list" 2>/dev/null || true
            golden "$n sections --list" "$n.list.txt" "$WORK/$n.list"
            "$VWX" decode "$f" > "$WORK/$n.decode" 2>/dev/null || true
            golden "$n decode" "$n.decode.txt" "$WORK/$n.decode"
        done
        [ "$ns" -gt 0 ] || bad "stubs (no tests/stubs/*.vwx)"
        # The public documents of tests/public (see its README): one per node header layout.
        np=0
        for f in "$ROOT"/tests/public/*.vwx; do
            [ -e "$f" ] || continue
            np=$((np + 1))
            n=public-$(basename "$f" .vwx)
            "$VWX" sections "$f" --list > "$WORK/$n.list" 2>/dev/null || true
            golden "$n sections --list" "$n.list.txt" "$WORK/$n.list"
            "$VWX" decode "$f" > "$WORK/$n.decode" 2>/dev/null || true
            golden "$n decode" "$n.decode.txt" "$WORK/$n.decode"
            if [ -e "$GOLD/$n.dxf.txt" ]; then
                mkdir -p "$WORK/$n-dxf"
                (cd "$WORK/$n-dxf" && "$VWX" dxf "$f" out.dxf) > "$WORK/$n.dxf" 2>/dev/null || true
                golden "$n dxf" "$n.dxf.txt" "$WORK/$n.dxf"
            fi
        done
        [ "$np" -gt 0 ] || bad "public documents (no tests/public/*.vwx)"
    fi
fi

# A source of the corpus that exports: the cli part needs a whole document, and the synthetic one
# is not (its `dxf` exits 2).
ros=$(rosetta_dir "$ROOT")
ros_case=annotation.dimension.linear

if want cli; then
    # --version prints the version that build.zig.zon declares.
    label="--version"
    if binary "$label"; then
        zon=$(sed -n 's/^ *\.version = "\(.*\)",$/\1/p' "$ROOT/build.zig.zon")
        got=$("$VWX" --version 2> /dev/null) && st=0 || st=$?
        if [ "$st" -eq 0 ] && [ -n "$zon" ] && [ "$got" = "vwx-export $zon" ]; then
            ok "$label (vwx-export $zon)"
        else
            bad "$label (printed '$got', exit $st; build.zig.zon says '$zon')"
        fi
    fi
    label="unrecognised arguments"
    src=$ros/sources/$ros_case.vwx
    d=$WORK/bad-args
    if ! binary "$label"; then
        :
    elif [ ! -f "$src" ]; then
        bad "$label (no $src; set ROSETTA_DIR to a clone of $ROSETTA_URL)"
    else
        mkdir -p "$d"
        # The binary's own output goes to bad-args.log; bad-args.got holds only what this check
        # finds, so a usage text with "wrote" or "failed" in it cannot fail the check.
        got=$WORK/bad-args.got log=$WORK/bad-args.log
        : > "$got"
        # The argument loop's failure mode is not a crash: an unrecognised flag was ignored, the
        # argument meant as its value became the output path, and `vwx-export dxf in.vwx -o out.dxf` exited
        # 0 leaving a file called `-o`. So the check is whether a file appears and the status.
        st=0
        (cd "$d" && "$VWX" dxf "$src" -o "$d/out.dxf") >> "$log" 2>&1 || st=$?
        [ "$st" -ne 0 ] || echo "-o accepted (exit 0)" >> "$got"
        [ ! -e "$d/-o" ] || echo "wrote a file named -o" >> "$got"
        [ ! -e "$d/out.dxf" ] || echo "wrote out.dxf although the path was rejected" >> "$got"
        st=0
        (cd "$d" && "$VWX" dxf "$src" "$d/ok.dxf" --bogus) >> "$log" 2>&1 || st=$?
        [ "$st" -ne 0 ] || echo "--bogus accepted (exit 0)" >> "$got"
        [ ! -e "$d/ok.dxf" ] || echo "wrote ok.dxf although the flag was rejected" >> "$got"
        # The valid form still writes a file, or the two cases above pass on a binary that
        # refuses everything.
        st=0
        (cd "$d" && "$VWX" dxf "$src" "$d/good.dxf") > /dev/null 2>&1 || st=$?
        [ "$st" -eq 0 ] || echo "a valid export failed (exit $st)" >> "$got"
        [ -s "$d/good.dxf" ] || echo "a valid export wrote no file" >> "$got"
        # A flag may stand before, between or after the paths, and the export is the same. After `--`
        # every argument is a path, so a file whose name starts with `-` is named there; without `--`
        # that name is a flag, and nothing is written.
        mkdir -p "$d/last" "$d/first" "$d/mid"
        st=0
        (cd "$d" && "$VWX" dxf "$src" "$d/last/o.dxf" --match-vectorworks) > /dev/null 2>&1 || st=$?
        (cd "$d" && "$VWX" dxf --match-vectorworks "$src" "$d/first/o.dxf") > /dev/null 2>&1 || st=$?
        (cd "$d" && "$VWX" dxf "$src" --match-vectorworks "$d/mid/o.dxf") > /dev/null 2>&1 || st=$?
        [ "$st" -eq 0 ] || echo "an export with the flag first or between the paths failed (exit $st)" >> "$got"
        cmp -s "$d/last/o.dxf" "$d/first/o.dxf" || echo "the flag first gave another DXF than the flag last" >> "$got"
        cmp -s "$d/last/o.dxf" "$d/mid/o.dxf" || echo "the flag between the paths gave another DXF than the flag last" >> "$got"
        cp "$src" "$d/-lead.vwx"
        st=0
        (cd "$d" && "$VWX" dxf -- -lead.vwx dash.dxf) > /dev/null 2>&1 || st=$?
        [ "$st" -eq 0 ] && [ -s "$d/dash.dxf" ] || echo "a file named -lead.vwx after -- did not export (exit $st)" >> "$got"
        st=0
        (cd "$d" && "$VWX" dxf -lead.vwx nodash.dxf) > /dev/null 2>&1 || st=$?
        [ "$st" -ne 0 ] || echo "-lead.vwx without -- was read as a path (exit 0)" >> "$got"
        [ ! -e "$d/nodash.dxf" ] || echo "-lead.vwx without -- wrote nodash.dxf" >> "$got"
        # `diff` takes its two paths around its flags too: the first is ours, the second the reference.
        st=0
        out=$("$VWX" diff "$d/good.dxf" "$d/last/o.dxf" 2> /dev/null) || st=$?
        [ "$st" -eq 0 ] || echo "diff <ours> <ref> exited $st" >> "$got"
        printf '%s\n' "$out" | grep -q '^ours .*good\.dxf: ' || echo "diff <ours> <ref> did not name good.dxf as ours" >> "$got"
        printf '%s\n' "$out" | grep -q '^ref  .*last/o\.dxf: ' || echo "diff <ours> <ref> did not name last/o.dxf as the reference" >> "$got"
        st=0
        out=$("$VWX" diff "$d/good.dxf" "$d/last/o.dxf" --check 2> /dev/null) || st=$?
        st2=0
        out2=$("$VWX" diff "$d/good.dxf" --check "$d/last/o.dxf" 2> /dev/null) || st2=$?
        [ "$st" -eq "$st2" ] && [ "$out" = "$out2" ] || echo "diff <ours> --check <ref> gave another output or exit than diff <ours> <ref> --check" >> "$got"
        # Subcommand help exits 0 and prints usage; each wrong input or flag names the path or flag
        # and the reason. A path is matched by its last components: on Windows the binary gets the
        # shell's /c/... path as C:/... and prints that.
        for hcmd in info dxf sections decode visible solid strings media points audit diff digests; do
            st=0
            out=$("$VWX" "$hcmd" --help 2>&1) || st=$?
            [ "$st" -eq 0 ] || echo "$hcmd --help exited $st" >> "$got"
            printf '%s\n' "$out" | grep -q '^usage: vwx-export' || echo "$hcmd --help printed no usage" >> "$got"
        done
        # `--help` prints the short usage on stdout and exits 0; a usage error prints its error line
        # and the same short usage on stderr, and exits 1. Neither scrolls off a screen.
        st=0
        out=$("$VWX" --help 2> /dev/null) || st=$?
        [ "$st" -eq 0 ] || echo "--help exited $st" >> "$got"
        n=$(printf '%s\n' "$out" | wc -l)
        [ "$n" -le 30 ] || echo "--help printed $n lines on stdout, more than 30" >> "$got"
        printf '%s\n' "$out" | grep -q 'vwx-export <command> --help' || echo "--help does not name <command> --help" >> "$got"
        out=$("$VWX" dxf --help 2> /dev/null) || st=$?
        printf '%s\n' "$out" | grep -q -- '--match-vectorworks' || echo "dxf --help printed no --match-vectorworks on stdout" >> "$got"
        # `--help` anywhere among the flags, after the paths too, prints the command's help and writes nothing.
        st=0
        out=$(cd "$d" && "$VWX" dxf "$src" helped.dxf --match-vectorworks --help 2> /dev/null) || st=$?
        [ "$st" -eq 0 ] || echo "dxf <in> <out> --match-vectorworks --help exited $st" >> "$got"
        printf '%s\n' "$out" | grep -q '^usage: vwx-export dxf' || echo "dxf <in> <out> --help printed no dxf usage on stdout" >> "$got"
        [ ! -e "$d/helped.dxf" ] || echo "dxf <in> <out> --help wrote helped.dxf" >> "$got"
        st=0
        out=$("$VWX" bogus 2>&1 > /dev/null) || st=$?
        n=$(printf '%s\n' "$out" | wc -l)
        [ "$st" -eq 1 ] && [ "$n" -le 31 ] || echo "a usage error exited $st with $n lines on stderr" >> "$got"
        mkdir -p "$d/dir"
        st=0; out=$("$VWX" info "$d/no-such.vwx" 2>&1) || st=$?
        [ "$st" -eq 1 ] || echo "missing input exited $st" >> "$got"
        printf '%s\n' "$out" | grep -q "no-such.vwx: no such file or directory" || echo "missing input did not name path and reason: $out" >> "$got"
        st=0; out=$("$VWX" info "$d/dir" 2>&1) || st=$?
        [ "$st" -eq 1 ] || echo "directory input exited $st" >> "$got"
        printf '%s\n' "$out" | grep -q "bad-args/dir: is a directory" || echo "directory input did not name path and reason: $out" >> "$got"
        st=0; out=$("$VWX" dxf "$src" "$d/dir" 2>&1) || st=$?
        [ "$st" -eq 1 ] || echo "directory output exited $st" >> "$got"
        printf '%s\n' "$out" | grep -q "bad-args/dir: is a directory" || echo "directory output did not name path and reason: $out" >> "$got"
        # The output path is checked before the export runs: the error names the missing parent,
        # and no export phase appears in the timings.
        st=0; out=$("$VWX" dxf "$src" "$d/no-dir/out.dxf" 2>&1) || st=$?
        [ "$st" -eq 1 ] || echo "missing output parent exited $st" >> "$got"
        printf '%s\n' "$out" | grep -q "bad-args/no-dir: no such file or directory" || echo "missing output parent did not name the parent and reason: $out" >> "$got"
        ! printf '%s\n' "$out" | grep -q '^ *decode ' || echo "missing output parent: the export ran before the path was refused" >> "$got"
        [ ! -e "$d/no-dir" ] || echo "missing output parent: no-dir was created" >> "$got"
        st=0; out=$("$VWX" info "$d/good.dxf" 2>&1) || st=$?
        [ "$st" -eq 1 ] || echo "info on non-.vwx exited $st" >> "$got"
        printf '%s\n' "$out" | grep -q "not a .vwx document" || echo "info on non-.vwx did not name reason: $out" >> "$got"
        st=0; out=$("$VWX" strings "$d/good.dxf" 2>&1) || st=$?
        [ "$st" -eq 1 ] || echo "strings on non-.vwx exited $st" >> "$got"
        printf '%s\n' "$out" | grep -q "not a .vwx document" || echo "strings on non-.vwx did not name reason: $out" >> "$got"
        # "<arguments>|<error text>": a Windows path such as D:\a\... holds a colon, so the
        # separator is |.
        for bad_arg in \
            "bogus|unknown command bogus" \
            "info|info needs an input path" \
            "dxf $src|dxf needs an output path" \
            "media $src|media needs an output directory" \
            "dxf $src $d/u.dxf --unit=furlong|--unit takes mm, cm, m, in or ft, not furlong" \
            "dxf $src $d/u.dxf --text-ascent=abc|--text-ascent takes a number, not abc" \
            "dxf $src $d/u.dxf --hide-class-ref=abc|--hide-class-ref takes a reference number, not abc" \
            "points $src $d/u.obj --min-run=abc|--min-run takes an integer, not abc" \
            "points $src $d/u.obj --max-extent=abc|--max-extent takes a number, not abc" \
            "points $src $d/u.obj --max-step=abc|--max-step takes a number, not abc" \
            "info $src --bogus|info does not take --bogus" \
            "sections $src --bogus|sections takes --list, not --bogus" \
            "decode $src --bogus|decode takes --list and --dump=, not --bogus" \
            "decode $src --dump=|--dump takes a path" \
            "strings $src --bogus|strings does not take --bogus" \
            "media $src -o|media needs an output directory" \
            "dxf -o $d/fo.dxf $src|unrecognised argument -o" \
            "dxf --unit mm $src $d/fu.dxf|--unit takes =mm, =cm, =m, =in or =ft" \
            "media $src $d/dir --bogus|media does not take --bogus" \
            "dxf $src $d/u.dxf --vw-export=all-design|--vw-export=all-design applies with --match-vectorworks" \
            "dxf $src $d/u.dxf --match-vectorworks --vw-export=current-layer --vw-export=all-design|--vw-export=current-layer and --vw-export=all-design cannot be used together" \
            "dxf $src $d/u.dxf --match-vectorworks --vw-export=all-design --vw-export=current-layer|--vw-export=current-layer and --vw-export=all-design cannot be used together"; do
            cmd_part=${bad_arg%%|*}
            want_err=${bad_arg#*|}
            st=0
            # shellcheck disable=SC2086
            out=$("$VWX" $cmd_part 2>&1) || st=$?
            [ "$st" -eq 1 ] || echo "'$cmd_part' exited $st" >> "$got"
            printf '%s\n' "$out" | grep -Fq "vwx-export: error: $want_err" || echo "'$cmd_part' missing 'vwx-export: error: $want_err'" >> "$got"
        done
        # A bad flag before the paths is named before the input is opened, and nothing is written.
        [ ! -e "$d/fo.dxf" ] && [ ! -e "$d/fu.dxf" ] || echo "a bad flag before the paths wrote a file" >> "$got"
        if [ -s "$got" ]; then
            bad "$label"
            sed 's/^/        /' "$got"
            tail -n 5 "$log" | sed 's/^/        binary: /'
        else
            ok "$label (no file from a bad flag, file from a good one)"
        fi
    fi
fi

# fuzz.py's seeds: the Snappy source $ros_case, a raw-node copy of it (unpack.py), and two more
# sources that must export cleanly. Byte 44908 of $ros_case at the pinned corpus is one whose
# bit 5 gives a node an address its own owner chain holds; dxf must exit 2 on it, fast. That
# byte holds only for that file, so the part first checks the file's SHA-256. The corpus holds
# no document with the 72- or 56-byte node header, so those layouts are not here.
# The SHA-256 of stdin: sha256sum, or shasum -a 256 where it is missing (macOS).
sha256() {
    if command -v sha256sum > /dev/null 2>&1; then sha256sum | cut -c1-64; else shasum -a 256 | cut -c1-64; fi
}
ros_case_sha256=f4ba105279a3bec91d31896e0ce6952136beaa956922257f5167d72b511b215d
if want exitcodes; then
    label="exit codes"
    src=$ros/sources/$ros_case.vwx
    if ! binary "$label" || ! python "$label"; then
        :
    elif [ ! -f "$src" ]; then
        bad "$label (no $src; set ROSETTA_DIR to a clone of $ROSETTA_URL)"
    elif [ "$(sha256 < "$src")" != "$ros_case_sha256" ]; then
        bad "$label ($ros_case.vwx is not the pinned corpus's file, tests/rosetta/scoreboard.corpus)"
    elif "$VWX" decode "$src" --dump="$WORK/seed.bin" > /dev/null 2>&1 &&
        python3 "$ROOT/tools/lib/corpus/unpack.py" "$src" "$WORK/seed.bin" "$WORK/seed-unpacked.vwx" &&
        python3 "$ROOT/tools/lib/corpus/fuzz.py" "$VWX" check --raw "$WORK/seed-unpacked.vwx" --snappy "$src" \
            --unpacked "$WORK/seed-unpacked.vwx" --intact "$ros/sources/control.blank.mm.vwx" \
            --intact "$ros/sources/building.stair.simple.vwx" --owner-cycle 44908 --flips 10 --check \
            --out "$WORK/fuzz" > "$WORK/fuzz.got" 2>&1; then
        ok "$label ($(tail -1 "$WORK/fuzz.got" | sed 's/^fuzz: //'))"
    else
        bad "$label"
        grep -E '^(MISMATCH|fuzz|crash)' "$WORK/fuzz.got" | sed -n '1,12p' | sed 's/^/        /'
    fi
fi

# tests/compare/run.py builds its DXF and dwgread JSON inputs in a temporary directory, so it needs
# neither reference DWGs nor dwgread; each case names the compare.py defect it guards.
# tests/solid-placement/run.sh runs tools/solid-placement-check.py on synthetic captures and DXFs.
if want selftests; then
    if python "compare.py cases"; then
        if python3 "$ROOT/tests/compare/run.py" > "$WORK/compare.got" 2>&1; then
            ok "compare.py cases"
        else
            bad "compare.py cases"
            grep -v '^  ok' "$WORK/compare.got" | sed -n '1,12p' | sed 's/^/        /'
        fi
    fi
    # Each case count is exact, so a case that stops running fails.
    for s in "solid visual:tests/solid-visual/run.sh:27" "solid placement:tests/solid-placement/run.sh:67" "acis placement:tests/acis/run.py:3"; do
        name=${s%%:*}
        rest=${s#*:}
        run=${rest%%:*}
        want_n=${rest#*:}
        python "$name selftest" || continue
        rc=0
        "$ROOT/$run" > "$WORK/selftest.got" 2>&1 || rc=$?
        n=$(grep -c '^ok ' "$WORK/selftest.got" || true)
        if [ "$rc" = 0 ] && [ "$n" = "$want_n" ] && grep -qx '0 failed' "$WORK/selftest.got"; then
            ok "$name selftest ($n cases)"
        else
            bad "$name selftest (exit $rc, $n of $want_n cases)"
            grep -v '^ok ' "$WORK/selftest.got" | sed -n '1,24p' | sed 's/^/        /'
        fi
    done
    if python "render selftest"; then
        if python3 "$ROOT/tests/render/selftest.py" > "$WORK/render.got" 2>&1; then
            ok "render selftest ($(grep -c '^  ok' "$WORK/render.got") cases)"
        else
            bad "render selftest"
            # A case that fails prints a FAIL line; a script that stops before its cases (an
            # exception) prints none, and then its last lines say why.
            if grep -q '^  FAIL' "$WORK/render.got"; then
                grep '^  FAIL' "$WORK/render.got" | sed 's/^/        /'
            else
                tail -n 12 "$WORK/render.got" | sed 's/^/        /'
            fi
        fi
    fi
fi

# The page is generated from committed files, so it runs no export and needs no corpus.
if want coverage && python "coverage page"; then
    if [ "$update" = yes ]; then
        if python3 "$ROOT/tools/coverage.py" --write > "$WORK/coverage.got" 2>&1; then
            ok "coverage page (wrote docs/COVERAGE.md)"
        else
            bad "coverage page (tools/coverage.py --write failed)"
            detail "$WORK/coverage.got"
        fi
    else
        rc=0
        python3 "$ROOT/tools/coverage.py" --check > "$WORK/coverage.got" 2>&1 || rc=$?
        case $rc in
            0) ok "coverage page (docs/COVERAGE.md is current)" ;;
            1) bad "coverage page (docs/COVERAGE.md differs from what tools/coverage.py writes; run with --update)"
               detail "$WORK/coverage.got" 40 ;;
            *) bad "coverage page (tools/coverage.py --check did not run, exit $rc)"
               detail "$WORK/coverage.got" ;;
        esac
    fi
fi

corpus_commit() { awk -F'\t' '$1 == "rosetta" { print $2 }' "$1"; }

if want rosetta; then
    out=${CHECK_OUT:-$WORK/rosetta}
    mkdir -p "$out"
    pinned=$(corpus_commit "$ROOT/tests/rosetta/scoreboard.corpus")
    corpus=
    if [ ! -r "$ros/ledger/manifest.json" ]; then
        corpus="no corpus at $ros; git clone $ROSETTA_URL there and check out $pinned, or set ROSETTA_DIR"
    elif ! rosetta_corpus "$ros" > "$out/corpus" 2>&1; then
        corpus="cannot read the corpus at $ros"
    fi
    for m in default match; do
        case $m in
            match) flag=--match-vectorworks board=tests/rosetta/match/scoreboard.tsv ;;
            *) flag= board=tests/rosetta/scoreboard.tsv ;;
        esac
        pin=$corpus
        # Each scoreboard's .corpus names the commit and manifest SHA-256 it was written from.
        if [ -z "$pin" ] && ! cmp -s "$out/corpus" "$ROOT/${board%.tsv}.corpus"; then
            pf=${board%.tsv}.corpus
            pin="the corpus at $ros is $(corpus_commit "$out/corpus"); $board is pinned to"
            pin="$pin $(corpus_commit "$ROOT/$pf") ($pf)"
        fi
        if [ -n "$pin" ]; then
            bad "rosetta $m ($pin)"
            continue
        fi
        binary "rosetta $m" || continue
        mkdir -p "$out/$m"
        # shellcheck disable=SC2086 # flag is empty or one word.
        if ! ROSETTA_DIR=$ros VWX=$VWX VWX_TMP=$out/$m \
                sh "$ROOT/tools/rosetta-check.sh" $flag "$out/$m/scoreboard.tsv" > "$out/$m/run.out" 2>&1; then
            bad "rosetta $m (rosetta-check.sh wrote no scoreboard)"
            detail "$out/$m/run.out"
            continue
        fi
        rc=0
        sh "$ROOT/tools/rosetta-check.sh" compare "$ROOT/$board" "$out/$m/scoreboard.tsv" \
            > "$out/$m/compare.out" 2>&1 || rc=$?
        case $rc in
            0) ok "rosetta $m (no row worse than $board)"
               detail "$out/$m/compare.out" 40 ;;
            1) bad "rosetta $m (a row is worse than $board, or missing from the run)"
               detail "$out/$m/compare.out" 40 ;;
            *) bad "rosetta $m (the comparison did not run, exit $rc)"
               detail "$out/$m/compare.out" ;;
        esac
    done
fi

echo
echo "check: $pass ok, $fail failed"
[ "$fail" -eq 0 ]
