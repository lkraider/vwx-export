#!/bin/sh
# Install the Zig this repository builds with, checked against a pinned SHA-256.
#
#   sh tools/ci/install-zig.sh DEST      prints the directory that holds the zig binary
#
# The host's OS and architecture pick the archive (Linux or macOS, x86_64 or aarch64, or Windows
# x86_64 under Git for Windows' bash). The archive comes from ziglang.org and must match its pin
# below, or nothing is unpacked. Zig ships a .tar.xz for Linux and macOS and a .zip for Windows,
# unpacked with unzip, or 7z where unzip is missing. DEST is created; an earlier install of the same
# version there is reused after its binary reports the version.
set -eu
ZIG_VERSION=0.16.0
dest=${1:?usage: sh tools/ci/install-zig.sh DEST}

case $(uname -s) in
    Linux) os=linux ;;
    Darwin) os=macos ;;
    MINGW* | MSYS* | CYGWIN*) os=windows ;;
    *) echo "install-zig: no pinned Zig for $(uname -s)" >&2; exit 2 ;;
esac
case $(uname -m) in
    x86_64 | amd64) arch=x86_64 ;;
    aarch64 | arm64) arch=aarch64 ;;
    *) echo "install-zig: no pinned Zig for $(uname -m)" >&2; exit 2 ;;
esac
# The SHA-256 of each tarball, from https://ziglang.org/download/index.json.
case $arch-$os in
    x86_64-linux) sum=70e49664a74374b48b51e6f3fdfbf437f6395d42509050588bd49abe52ba3d00 ;;
    aarch64-linux) sum=ea4b09bfb22ec6f6c6ceac57ab63efb6b46e17ab08d21f69f3a48b38e1534f17 ;;
    x86_64-macos) sum=0387557ed1877bc6a2e1802c8391953baddba76081876301c522f52977b52ba7 ;;
    aarch64-macos) sum=b23d70deaa879b5c2d486ed3316f7eaa53e84acf6fc9cc747de152450d401489 ;;
    x86_64-windows) sum=68659eb5f1e4eb1437a722f1dd889c5a322c9954607f5edcf337bc3684a75a7e ;;
    *) echo "install-zig: no pinned Zig for $arch-$os" >&2; exit 2 ;;
esac
ext=tar.xz
[ "$os" = windows ] && ext=zip
name=zig-$arch-$os-$ZIG_VERSION
dir=$dest/$name
if [ -x "$dir/zig" ] && [ "$("$dir/zig" version)" = "$ZIG_VERSION" ]; then
    echo "$dir"
    exit 0
fi
mkdir -p "$dest"
tarball=$dest/$name.$ext
curl -fsSL --retry 3 -o "$tarball" "https://ziglang.org/download/$ZIG_VERSION/$name.$ext"
# The archive is hashed from stdin: given a file name with a backslash, as under Windows' $RUNNER_TEMP,
# sha256sum escapes the name and starts its line with '\'.
if command -v sha256sum > /dev/null 2>&1; then
    got=$(sha256sum < "$tarball" | cut -d' ' -f1)
else
    got=$(shasum -a 256 < "$tarball" | cut -d' ' -f1)
fi
if [ "$got" != "$sum" ]; then
    echo "install-zig: $name.$ext has SHA-256 $got, not the pinned $sum" >&2
    rm -f "$tarball"
    exit 1
fi
if [ "$ext" = zip ]; then
    if command -v unzip > /dev/null 2>&1; then unzip -q "$tarball" -d "$dest"; else 7z x -y -o"$dest" "$tarball" > /dev/null; fi
else
    tar -xJf "$tarball" -C "$dest"
fi
rm -f "$tarball"
[ "$("$dir/zig" version)" = "$ZIG_VERSION" ] || { echo "install-zig: $dir/zig is not $ZIG_VERSION" >&2; exit 1; }
echo "$dir"
