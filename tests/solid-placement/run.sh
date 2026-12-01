#!/bin/sh
# Run the synthetic tests of tools/solid-placement-check.py in a scratch directory.
# The scratch directory is made here with mktemp under $TMPDIR and handed to discard after the run.
# Pass --keep to leave it in place and print its path.
set -u
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../.." && pwd)
# test-exit.sh runs a copy of this file in a tree that may lack tools/vwx-tmp.sh.
[ ! -f "$root/tools/vwx-tmp.sh" ] || . "$root/tools/vwx-tmp.sh"
T=$(mktemp -d "${TMPDIR:-/tmp}/solid-placement-test.XXXXXX") || exit 2
PYTHONDONTWRITEBYTECODE=1 python3 "$here/test_check.py" "$T"
status=$?
if [ "${1:-}" = "--keep" ]; then
    echo "scratch kept: $T"
else
    . "$root/tools/discard.sh"
    discard "$T"
fi
exit $status
