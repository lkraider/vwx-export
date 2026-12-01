#!/bin/sh
# Find the zig toolchain. Sourced, not executed.
#
#   . tools/zig.sh
#   zig_find            -> prints the zig binary, 1 if there is none
#   zig_on_path         -> exports PATH with its directory first, 0 if found
#
# Every tool here that builds sources this file instead of trusting the caller's PATH. A process
# started detached has no interactive PATH, so a bare `zig` can be missing there although it works
# from a shell, and a failed build would then read as broken code. The search lives in one place.
#
# $ZIG is honoured first, then PATH. $HOME/bin/zig is the last resort, so a zig linked there is
# found from a shell whose PATH lacks $HOME/bin.

zig_find() {
    if [ -n "${ZIG:-}" ] && [ -x "$ZIG" ]; then
        printf '%s\n' "$ZIG"
        return 0
    fi
    if command -v zig >/dev/null 2>&1; then
        command -v zig
        return 0
    fi
    for c in \
        "$HOME/bin/zig"
    do
        [ -x "$c" ] && { printf '%s\n' "$c"; return 0; }
    done
    return 1
}

zig_on_path() {
    _z=$(zig_find) || return 1
    ZIG=$_z
    export ZIG
    PATH="$(dirname "$_z"):$PATH"
    export PATH
    return 0
}
