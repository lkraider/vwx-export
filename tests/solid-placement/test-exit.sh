#!/bin/sh
# Regression test: run.sh exits 1 when test_check.py cannot measure the positive scene.
#
# Usage: test-exit.sh [REV]
#
# The files listed in $files are copied into a tree made with mktemp -d under $TMPDIR. The copy
# omits tools/lib/solid-visual/render.py. tools/solid-placement-check.py then stops at
# `import render` and prints no scene line. The copied run.sh must print
# `FAIL positive scene measured` and exit 1.
# With REV the files come from `git show REV:<path>`. Without REV they come from this checkout.
# Exit 0 when every check passes, 1 when one fails, 2 when the failure cannot be injected.
set -u
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../.." && pwd)
rev=${1:-}
files="tests/solid-placement/run.sh tests/solid-placement/test_check.py
tests/solid-placement/fixture.py tests/solid-visual/sab.py tools/solid-placement-check.py
tools/discard.sh"

. "$root/tools/vwx-tmp.sh"
T=$(mktemp -d "$TMPDIR/solid-test-exit.XXXXXX") || exit 2
for f in $files; do
    mkdir -p "$T/vwx/$(dirname "$f")" || exit 2
    if [ -n "$rev" ]; then
        git -C "$root" show "$rev:./$f" > "$T/vwx/$f" || exit 2
    else
        cp "$root/$f" "$T/vwx/$f" || exit 2
    fi
done

unset PYTHONPATH
export PYTHONNOUSERSITE=1 PYTHONDONTWRITEBYTECODE=1
fails=0
if [ -e "$T/vwx/tools/lib/solid-visual/render.py" ] || (cd "$T" && python3 -c 'import render') 2>/dev/null; then
    echo "INVALID render is importable in $T, the failure is not injected"
    . "$root/tools/discard.sh"
    discard "$T"
    exit 2
fi

(cd "$T" && sh vwx/tests/solid-placement/run.sh) > "$T/run.out" 2>&1
status=$?
echo "source ${rev:-working tree}"
echo "run.sh exit $status"
sed 's/^/    /' "$T/run.out"

check() {
    if [ "$2" = 0 ]; then echo "ok   $1"; else echo "FAIL $1"; fails=$((fails + 1)); fi
}
grep -q "No module named 'render'" "$T/run.out"
check "the check fails at import render" $?
grep -q '^FAIL positive scene measured' "$T/run.out"
check "the output has FAIL positive scene measured" $?
[ "$status" = 1 ]
check "run.sh exits 1" $?

. "$root/tools/discard.sh"
discard "$T"
echo "$fails failed"
[ "$fails" = 0 ]
