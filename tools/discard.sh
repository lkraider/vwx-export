#!/bin/sh
# The one recursive delete of the scripts in this repository.
#
#     . tools/discard.sh
#     discard <path>...      delete each path, a file or a tree
#     sh tools/discard.sh selftest
#
# A caller passes only paths that it made itself: a `mktemp -d` folder or a folder under $VWX_TMP.
# `discard` refuses an empty path, `/`, `.`, `..`, `$HOME` and each folder above `$HOME`, and leaves
# those where they are. It compares the path with its folders resolved, so `$HOME/../me` is refused
# as `$HOME` is. A last component that is a symlink is not resolved: `discard link` deletes the link,
# and `discard link/` too, because trailing slashes are stripped before rm. An error from rm is
# printed and the next path is deleted.
#
# It deletes in place, with no trash folder: use it where the work data sits apart from the user's own
# files.

# $1 without trailing slashes.
_vwx_strip() {
    _vwx_s=${1:-}
    while :; do
        case "$_vwx_s" in ?*/) _vwx_s=${_vwx_s%/} ;; *) break ;; esac
    done
    printf '%s\n' "$_vwx_s"
}

# Whether discard refuses $1. It only decides, so the selftest can call it on any path.
refused_path() {
    _vwx_a=$(_vwx_strip "${1:-}")
    case "$_vwx_a" in ''|/|.|..|*/.|*/..) return 0 ;; esac
    # The folder that holds the last component, resolved, and the last component as written.
    _vwx_d=$(realpath -m -- "$(dirname -- "$_vwx_a")") || return 0
    _vwx_a=${_vwx_d%/}/${_vwx_a##*/}
    _vwx_h=$(realpath -m -- "${HOME:-/}") || return 0
    while :; do
        [ "$_vwx_a" = "$_vwx_h" ] && return 0
        [ "$_vwx_h" = / ] && break
        _vwx_h=$(dirname -- "$_vwx_h")
    done
    return 1
}

discard() {
    for _vwx_arg in "$@"; do
        if refused_path "$_vwx_arg"; then
            printf 'discard: refusing to delete %s\n' "${_vwx_arg:-an empty path}" >&2
            continue
        fi
        rm -rf -- "$(_vwx_strip "$_vwx_arg")"
    done
    return 0
}

# Checks the refusals on literals, and the delete on folders this test made with mktemp.
selftest() {
    _st_fail=0
    _st_case() {    # name, wanted (0 refuse / 1 allow), path
        refused_path "$3"
        _st_got=$?
        if [ "$_st_got" = "$2" ]; then
            printf 'discard selftest: ok   %-24s %s\n' "$1" "$3"
        else
            printf 'discard selftest: FAIL %-24s %s gave %s, wanted %s\n' "$1" "$3" "$_st_got" "$2"
            _st_fail=1
        fi
    }
    _st_case 'refuse nothing'    0 ''
    _st_case 'refuse /'          0 /
    _st_case 'refuse .'          0 .
    _st_case 'refuse ..'         0 ..
    _st_case 'refuse HOME'       0 "${HOME:-}"
    _st_case 'refuse HOME/'      0 "${HOME:-}/"
    _st_case 'refuse above HOME' 0 "$(dirname -- "${HOME:-/x}")"
    _st_case 'allow a /tmp path' 1 /tmp/some-scratch
    _st_case 'allow in HOME'     1 "${HOME:-}/work/run/1"
    _st_case 'allow a relative'  1 some/relative/name
    _st_case 'refuse HOME/../me' 0 "${HOME:-}/../${HOME##*/}"
    _st_case 'refuse HOME/.'     0 "${HOME:-}/."

    _st_dir=$(mktemp -d "${TMPDIR:-/tmp}/vwx-selftest.XXXXXX")
    mkdir -p "$_st_dir/tree/inner" && : > "$_st_dir/tree/inner/f" && : > "$_st_dir/file"
    mkdir -p "$_st_dir/target" && : > "$_st_dir/target/keep" && ln -s "$_st_dir/target" "$_st_dir/link"
    ln -s "$_st_dir/target" "$_st_dir/link2"
    discard "$_st_dir/tree" "$_st_dir/file" "$_st_dir/link" "$_st_dir/link2/"
    if [ ! -e "$_st_dir/tree" ] && [ ! -e "$_st_dir/file" ] && [ ! -L "$_st_dir/link" ] &&
        [ ! -L "$_st_dir/link2" ] && [ -f "$_st_dir/target/keep" ]; then
        printf 'discard selftest: ok   %-24s %s\n' 'deletes a tree, a file, links' "$_st_dir"
    else
        printf 'discard selftest: FAIL a path was left, or the target of a link went: %s\n' "$_st_dir"
        _st_fail=1
    fi

    # A HOME this test made, reached through `..` and through a link with a trailing slash. Both are
    # refused and the HOME keeps its file. The real HOME is never an argument to discard.
    _st_home=$(mktemp -d "${TMPDIR:-/tmp}/vwx-selftest-home.XXXXXX")
    : > "$_st_home/keep"
    ln -s "$_st_home" "$_st_dir/homelink"
    ( HOME=$_st_home; discard "$_st_home/../${_st_home##*/}" "$_st_home/." ) 2>/dev/null
    if [ -f "$_st_home/keep" ]; then
        printf 'discard selftest: ok   %-24s %s\n' 'refuses HOME by .. and .' "$_st_home"
    else
        printf 'discard selftest: FAIL a HOME reached by .. or . was deleted: %s\n' "$_st_home"
        _st_fail=1
    fi
    ( HOME=$_st_home; discard "$_st_dir/homelink/" ) 2>/dev/null
    if [ -f "$_st_home/keep" ] && [ ! -L "$_st_dir/homelink" ]; then
        printf 'discard selftest: ok   %-24s %s\n' 'link/ to HOME: link only' "$_st_dir/homelink/"
    else
        printf 'discard selftest: FAIL link/ to HOME emptied HOME or left the link\n'
        _st_fail=1
    fi
    discard "$_st_home"
    discard "$_st_dir"
    if [ -e "$_st_dir" ]; then
        printf 'discard selftest: FAIL %s is still there\n' "$_st_dir"
        _st_fail=1
    fi

    if [ "$_st_fail" = 0 ]; then printf 'discard selftest: PASS\n'; else printf 'discard selftest: FAIL\n'; fi
    return "$_st_fail"
}

# Executed as a program, the file runs its selftest. Sourcing it runs nothing: then `$0` is the
# caller's name.
case "${0##*/}" in
    discard.sh)
        case "${1:-}" in
            selftest) selftest; exit $? ;;
            '') ;;
            *) printf 'usage: %s selftest\n' "$0" >&2; exit 2 ;;
        esac
        ;;
esac
