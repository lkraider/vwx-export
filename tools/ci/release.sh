#!/bin/sh
# Build the release binaries and their SHA-256 sums.
#
#   sh tools/ci/release.sh VERSION OUT
#
# One stripped ReleaseFast build per target below, cross-compiled from this host; the Linux builds
# are static (musl). Each binary goes into OUT/<name>-<VERSION>-<arch>-<os>.tar.gz with LICENSE,
# LICENSE-docs, NOTICE and README.md, and OUT/SHA256SUMS lists every archive. <name> is the binary
# that `zig build` installs, without .exe. The Windows archive is a tar.gz too: the tar that ships
# with Windows 10 and later opens it, and one format keeps one reproducible packing step. OUT must
# not exist. Needs zig on PATH (tools/ci/install-zig.sh) and GNU tar: the release workflow runs it
# on Linux.
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
version=${1:?usage: sh tools/ci/release.sh VERSION OUT}
out=${2:?usage: sh tools/ci/release.sh VERSION OUT}
[ ! -e "$out" ] || { echo "release: $out exists" >&2; exit 2; }
case $version in
    *[!A-Za-z0-9.+-]*) echo "release: VERSION holds a character a file name should not: $version" >&2; exit 2 ;;
esac
# The tag names the version the binaries report (`--version` prints build.zig.zon's .version).
zon=$(sed -n 's/^ *\.version = "\(.*\)",$/\1/p' "$ROOT/build.zig.zon")
[ "$version" = "$zon" ] ||
    { echo "release: VERSION $version is not build.zig.zon's .version ${zon:-(none)}" >&2; exit 2; }
for f in LICENSE LICENSE-docs NOTICE README.md; do
    [ -f "$ROOT/$f" ] || { echo "release: no $f to ship" >&2; exit 1; }
done
mkdir -p "$out"
. "$ROOT/tools/discard.sh"
work=$(mktemp -d "${TMPDIR:-/tmp}/vwx-release.XXXXXX")
trap 'discard "$work"' EXIT

for t in x86_64-linux-musl aarch64-linux-musl x86_64-macos aarch64-macos x86_64-windows; do
    arch=${t%%-*}
    os=${t#*-}
    os=${os%%-*}
    (cd "$ROOT" && zig build -Doptimize=ReleaseFast -Dstrip=true -Dtarget="$t" -p "$work/$t") > "$work/$t.log" 2>&1 ||
        { cat "$work/$t.log" >&2; echo "release: the $t build failed" >&2; exit 1; }
    set -- "$work/$t/bin"/*
    [ $# -eq 1 ] && [ -f "$1" ] || { echo "release: expected one binary in $work/$t/bin" >&2; exit 1; }
    name=$(basename "$1" .exe)
    stem=$name-$version-$arch-$os
    mkdir -p "$work/pkg/$stem"
    cp "$1" "$ROOT/LICENSE" "$ROOT/LICENSE-docs" "$ROOT/NOTICE" "$ROOT/README.md" "$work/pkg/$stem/"
    # A fixed order, owner and time, so the same binaries give the same archive bytes.
    (cd "$work/pkg" && find "$stem" -print | LC_ALL=C sort |
        tar --no-recursion --owner=0 --group=0 --numeric-owner --mtime=@0 -cf - -T - |
        gzip -n -9 > "$out/$stem.tar.gz")
    echo "release: $stem.tar.gz"
done
(cd "$out" && if command -v sha256sum > /dev/null 2>&1; then sha256sum -- *.tar.gz; else shasum -a 256 -- *.tar.gz; fi) > "$work/SHA256SUMS"
mv "$work/SHA256SUMS" "$out/SHA256SUMS"
cat "$out/SHA256SUMS"
