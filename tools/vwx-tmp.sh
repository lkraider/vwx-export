# Sourced by the scripts that write work data: logs, exports, scratch trees and caches.
#
#     . tools/vwx-tmp.sh
#
# VWX_TMP_DEFAULT is the work data root, $HOME/cache/vwx-export. /tmp is often a small tmpfs, so work
# data does not go there. Every path under the root is in one of these classes, and the class
# says when tools/tmp-gc.sh deletes it:
#
#   run/<pid>/          scratch of one command        when the command exits; a leftover after 1 day
#   task/<name>/        data of one task              3 days after the last change in it
#   cache/<kind>/<key>/ data that can be built again  all but the 2 newest keys of a kind
#
# VWX_TMP is the task folder of a run. A task may set it to a folder of its own beside the root,
# $VWX_TMP_DEFAULT-<task>, and delete that folder itself. When VWX_TMP is unset, it is
# $VWX_TMP_DEFAULT/task/adhoc.
#
# TMPDIR is $VWX_TMP_DEFAULT/run/<pid of the shell that sources this file>, so mktemp, Python tempfile
# and every child process write there. An EXIT trap deletes the folder. A script that sets its own
# EXIT trap replaces this one, and calls `vwx_tmp_done` from it unless KEEP=1 keeps its work folder
# there. A subshell that sources this file again keeps the folder and the trap of its parent, because
# `$$` is the same in both.
#
# Do not set TMPDIR=$VWX_TMP after sourcing this file: the task folder outlives the command.
VWX_TMP_DEFAULT=${HOME:?vwx-tmp: HOME is not set}/cache/vwx-export
VWX_TMP=${VWX_TMP:-$VWX_TMP_DEFAULT/task/adhoc}
if [ "${_vwx_tmp_owner:-}" != "$$" ]; then
    _vwx_tmp_owner=$$
    mkdir -p "$VWX_TMP_DEFAULT/run/$$" "$VWX_TMP" || {
        printf 'vwx-tmp: cannot create %s/run/%s or %s\n' "$VWX_TMP_DEFAULT" "$$" "$VWX_TMP" >&2
        exit 2
    }
    trap vwx_tmp_done EXIT
fi
TMPDIR=$VWX_TMP_DEFAULT/run/$$
export VWX_TMP VWX_TMP_DEFAULT TMPDIR

# Deletes the run folder of the shell that made it. A child shell that inherited the variables has
# another pid and deletes nothing.
vwx_tmp_done() {
    [ "${_vwx_tmp_owner:-}" = "$$" ] || return 0
    rm -rf -- "$VWX_TMP_DEFAULT/run/$$"
    return 0
}
