#!/bin/sh
# Fetch the rosetta corpus at the commit the committed scoreboards are pinned to.
#
#   sh tools/ci/fetch-rosetta.sh DEST     prints DEST, to be used as ROSETTA_DIR
#
# The commit is read from tests/rosetta/scoreboard.corpus, so moving the pin there moves it here.
# Only that commit is fetched (depth 1). DEST is created; a DEST already at that commit is reused.
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
dest=${1:?usage: sh tools/ci/fetch-rosetta.sh DEST}
. "$ROOT/tools/rosetta-corpus.sh"
commit=$(awk -F'\t' '$1 == "rosetta" { print $2 }' "$ROOT/tests/rosetta/scoreboard.corpus")
case $commit in
    *[!0-9a-f]* | "") echo "fetch-rosetta: no commit in scoreboard.corpus" >&2; exit 2 ;;
esac
[ ${#commit} -eq 40 ] || { echo "fetch-rosetta: no commit in scoreboard.corpus" >&2; exit 2; }
if [ "$(git -C "$dest" rev-parse HEAD 2>/dev/null)" != "$commit" ]; then
    mkdir -p "$dest"
    git -C "$dest" init -q
    git -C "$dest" fetch -q --depth 1 "$ROSETTA_URL" "$commit"
    git -C "$dest" checkout -q --detach FETCH_HEAD
fi
[ "$(git -C "$dest" rev-parse HEAD)" = "$commit" ] || { echo "fetch-rosetta: $dest is not at $commit" >&2; exit 1; }
echo "$dest"
