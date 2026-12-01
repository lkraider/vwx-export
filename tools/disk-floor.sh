#!/bin/sh
# The free-space floor of the scripts that write run outputs: tools/rosetta-check.sh, for one,
# checks it before it writes anything.
#
#     . tools/disk-floor.sh
#     disk_floor DIR GB VAR     return 0 when the filesystem of DIR has at least GB GiB free;
#                               else print why on stdout and return 1
#
# DIR must exist. VAR is the name of the variable that sets GB, for the message. GB is a whole
# number; 0 turns the floor off. Any other value returns 2 with a message, so a typo in the variable
# fails the run instead of turning the floor off.
disk_floor() {
    case ${2:-} in
        ''|*[!0-9]*) printf '%s=%s is not a whole number of GiB\n' "$3" "${2:-}"; return 2 ;;
    esac
    _df_kb=$(df -Pk -- "$1" 2>/dev/null | awk 'NR == 2 { print $4 }')
    case $_df_kb in
        ''|*[!0-9]*) printf 'cannot read the free space of %s\n' "$1"; return 2 ;;
    esac
    [ "$_df_kb" -lt $(( $2 * 1048576 )) ] || return 0
    printf '%s GiB free on the filesystem of %s, under the floor of %s GiB (%s)\n' \
        "$(awk -v k="$_df_kb" 'BEGIN { printf "%.1f", k / 1048576 }')" "$1" "$2" "$3"
    return 1
}
