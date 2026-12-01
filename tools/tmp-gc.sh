#!/bin/sh
# Deletes work data under $VWX_TMP_DEFAULT by the classes in tools/vwx-tmp.sh.
#
#     sh tools/tmp-gc.sh           delete what the classes allow
#     sh tools/tmp-gc.sh --list    print what it would delete, with sizes, and delete nothing
#
#   run/<pid>/           deleted 1 day after its last change, while no process has that pid
#   task/<name>/         deleted 3 days after the last change of any file in it
#   cache/<kind>/<key>/  deleted unless it is one of the 2 newest keys of its kind, a file in it was
#                        read or changed in the last day, or a running command names it
#
# Any other path under the root is listed as unsorted and kept. Task folders beside the root (the
# root's name with a `-<task>` suffix) and worktrees belong to whoever made them; this script does
# not touch them.
set -u
export LC_ALL=C
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
. "$here/vwx-tmp.sh"
. "$here/discard.sh"
list=no
case "${1:-}" in
    --list) list=yes ;;
    '') ;;
    *) printf 'usage: %s [--list]\n' "$0" >&2; exit 2 ;;
esac
root=$VWX_TMP_DEFAULT
total_kb=0

gone() {
    _kb=$(du -sk -- "$2" 2>/dev/null | awk '{ print $1 }')
    total_kb=$((total_kb + ${_kb:-0}))
    printf '%s\t%s\t%s\n' "$(awk -v k="${_kb:-0}" 'BEGIN { printf "%.1f GB", k / 1048576 }')" "$1" "$2"
    [ "$list" = yes ] || discard "$2"
}

alive() {
    case "$1" in ''|*[!0-9]*) return 1 ;; esac
    ps -p "$1" > /dev/null 2>&1
}

# Whether any file in $1 changed less than $2 minutes ago.
recent() {
    [ -n "$(find "$1" -mmin -"$2" -print 2>/dev/null | head -n 1)" ]
}

# Whether a file in cache key $1 was read or changed in the last day, or a running command names it.
in_use() {
    [ -n "$(find "$1" \( -mmin -1440 -o -amin -1440 \) -print 2>/dev/null | head -n 1)" ] ||
        ps -A -o args= | grep -F -q -- "$1"
}

for d in "$root"/run/*; do
    [ -d "$d" ] || continue
    alive "${d##*/}" && continue
    recent "$d" 1440 && continue
    gone 'run, 1 day old, pid exited' "$d"
done

for d in "$root"/task/*; do
    [ -d "$d" ] || continue
    recent "$d" 4320 || gone 'task, unchanged for 3 days' "$d"
done

for k in "$root"/cache/*; do
    [ -d "$k" ] || continue
    i=0
    while IFS= read -r n; do
        [ -n "$n" ] && [ -d "$k/$n" ] || continue
        i=$((i + 1))
        [ "$i" -le 2 ] || in_use "$k/$n" || gone 'cache, older than the 2 newest' "$k/$n"
    done <<KEYS
$(ls -1t "$k")
KEYS
done

for d in "$root"/*; do
    [ -e "$d" ] || continue
    case "${d##*/}" in run|task|cache) continue ;; esac
    printf 'kept\tunsorted\t%s\n' "$d"
done

free=$(df -BG --output=avail "$root" | awk 'NR == 2 { print $1 + 0 }')
printf '%s %.1f GB. Free on the disk: %s GB.\n' "$([ "$list" = yes ] && echo 'Would delete' || echo 'Deleted')" \
    "$(awk -v k="$total_kb" 'BEGIN { print k / 1048576 }')" "$free"
