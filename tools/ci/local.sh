#!/bin/sh
# Run the CI and release workflows' steps here, in order, as the hosted runner would.
#
#   sh tools/ci/local.sh WORK [--no-release]
#
# WORK is a scratch directory (created). The steps run in an empty environment with only PATH,
# HOME=WORK/home and TMPDIR. Checks, each printed `ok` or `FAIL`:
#   install    tools/ci/install-zig.sh: a download checked against its pin; a tampered pin fails
#   rosetta    tools/ci/fetch-rosetta.sh at the pinned commit
#   check      `sh tools/check.sh` with that zig and corpus: the ci workflow's last step
#   release    tools/ci/release.sh twice: the same SHA256SUMS both times, `sha256sum -c` passes,
#              each binary is the file type of its target and holds no build path, and this
#              host's binary runs
#   workflows  actionlint on .github/workflows, if ACTIONLINT names it
# Ends with `local: N ok, M failed`.
set -u
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
work=${1:?usage: sh tools/ci/local.sh WORK [--no-release]}
release=yes
[ "${2:-}" != --no-release ] || release=no
mkdir -p "$work/home" "$work/tmp"
work=$(CDPATH= cd -- "$work" && pwd)
pass=0
fail=0
ok() { echo "  ok    $1"; pass=$((pass + 1)); }
bad() { echo "  FAIL  $1"; fail=$((fail + 1)); }
clean() { env -i PATH="$1" HOME="$work/home" TMPDIR="$work/tmp" ${2:+ROSETTA_DIR="$2"} sh -c "cd '$ROOT' && $3"; }
base=/usr/bin:/bin

# install: the real download, then the same script with one pin changed must refuse.
if zig_dir=$(clean "$base" "" "sh tools/ci/install-zig.sh '$work/zig'" 2> "$work/install.err"); then
    ok "install: $("$zig_dir/zig" version) at $zig_dir"
else
    bad "install: $(tail -1 "$work/install.err")"
    zig_dir=
fi
sed 's/^\(    x86_64-linux) sum=\)[0-9a-f]/\10/; s/^\(    aarch64-linux) sum=\)[0-9a-f]/\10/' \
    "$ROOT/tools/ci/install-zig.sh" > "$work/tampered.sh"
if env -i PATH="$base" HOME="$work/home" sh "$work/tampered.sh" "$work/zig-tampered" > /dev/null 2> "$work/tampered.err"; then
    bad "install: a changed pin was accepted"
elif grep -q 'not the pinned' "$work/tampered.err" && [ ! -e "$work/zig-tampered/zig-"*/zig ]; then
    ok "install: a changed pin is refused and nothing is unpacked"
else
    bad "install: a changed pin failed for another reason ($(tail -1 "$work/tampered.err"))"
fi

if ros=$(clean "$base" "" "sh tools/ci/fetch-rosetta.sh '$work/vwx-rosetta'" 2> "$work/rosetta.err"); then
    ok "rosetta: $(git -C "$ros" rev-parse --short HEAD) at $ros"
else
    bad "rosetta: $(tail -1 "$work/rosetta.err")"
    ros=
fi

py=$(dirname "$(command -v python3)")
if [ -z "$zig_dir" ] || [ -z "$ros" ]; then
    bad "check: not run (install or rosetta failed)"
else
    clean "$zig_dir:$py:$base" "$ros" "sh tools/check.sh" > "$work/check.out" 2>&1
    s=$(grep -E '^check: [0-9]+ ok, [0-9]+ failed$' "$work/check.out" | tail -1)
    case $s in
        "check: "*" ok, 0 failed") ok "check: ${s#check: }" ;;
        *) bad "check: ${s:-no summary} (check.out)" ;;
    esac
fi

if [ "$release" = no ]; then
    echo "  --    release not run (--no-release)"
elif [ -z "$zig_dir" ]; then
    bad "release: not run (install failed)"
else
    r=0
    for n in 1 2; do
        clean "$zig_dir:$base" "" "sh tools/ci/release.sh 0.0.0-local '$work/dist$n'" > "$work/release$n.out" 2>&1 || r=1
    done
    if [ "$r" -ne 0 ]; then
        bad "release: release.sh failed (release1.out, release2.out)"
    else
        if cmp -s "$work/dist1/SHA256SUMS" "$work/dist2/SHA256SUMS"; then
            ok "release: two builds give the same SHA256SUMS ($(wc -l < "$work/dist1/SHA256SUMS") archives)"
        else
            bad "release: two builds differ (dist1, dist2 SHA256SUMS)"
        fi
        (cd "$work/dist1" && sha256sum -c --quiet SHA256SUMS) > "$work/sumcheck.out" 2>&1 &&
            ok "release: sha256sum -c SHA256SUMS" || bad "release: sha256sum -c (sumcheck.out)"
        mkdir -p "$work/unpacked"
        types=0
        for a in "$work/dist1"/*.tar.gz; do
            tar -xzf "$a" -C "$work/unpacked"
            stem=$(basename "$a" .tar.gz)
            bin=$(find "$work/unpacked/$stem" -type f ! -name LICENSE ! -name LICENSE-docs ! -name NOTICE ! -name README.md)
            t=$(file -b "$bin")
            case $stem in
                *-x86_64-linux) want='ELF 64-bit LSB executable, x86-64.*statically linked' ;;
                *-aarch64-linux) want='ELF 64-bit LSB executable, ARM aarch64.*statically linked' ;;
                *-x86_64-macos) want='Mach-O 64-bit x86_64 executable' ;;
                *-aarch64-macos) want='Mach-O 64-bit arm64 executable' ;;
                *-x86_64-windows) want='PE32\+ executable.*x86-64' ;;
                *) want='^$' ;;
            esac
            if echo "$t" | grep -Eq "$want"; then types=$((types + 1)); else echo "        $stem: $t"; fi
            case $stem in
                *-x86_64-linux) host_bin=$bin ;;
            esac
        done
        [ "$types" -eq 5 ] && ok "release: each binary is the file type of its target" ||
            bad "release: $types of 5 binaries have their target's file type"
        # A stripped binary keeps no path of the machine that built it.
        paths=0
        for b in "$work"/unpacked/*/*; do
            case $b in */LICENSE | */LICENSE-docs | */NOTICE | */README.md) continue ;; esac
            n=$(grep -c -a -F -e "$ROOT" -e "$work" "$b" || true)
            paths=$((paths + n))
        done
        [ "$paths" -eq 0 ] && ok "release: no binary holds a path of the build machine" ||
            bad "release: the binaries hold $paths lines with a build path"
        src=$ros/sources/annotation.dimension.linear.vwx
        if [ -n "${host_bin:-}" ] && "$host_bin" help > /dev/null 2>&1 && [ -n "$ros" ] &&
            "$host_bin" dxf "$src" "$work/one.dxf" > /dev/null 2>&1 && [ -s "$work/one.dxf" ]; then
            ok "release: the x86_64 Linux binary runs help and one export"
        else
            bad "release: the x86_64 Linux binary did not run help and one export"
        fi
    fi
fi

if [ -n "${ACTIONLINT:-}" ]; then
    if (cd "$ROOT" && "$ACTIONLINT" -shellcheck= .github/workflows/*.yml) > "$work/actionlint.out" 2>&1; then
        ok "workflows: actionlint, no finding"
    else
        bad "workflows: actionlint ($(grep -c . "$work/actionlint.out") lines, actionlint.out)"
    fi
else
    echo "  --    workflows not linted (ACTIONLINT is not set)"
fi

echo
echo "local: $pass ok, $fail failed"
[ "$fail" -eq 0 ]
