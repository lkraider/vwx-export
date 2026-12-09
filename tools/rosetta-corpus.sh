#!/bin/sh
# Find the rosetta corpus and name the one it is. Sourced, not executed.
#
# The corpus is published at https://github.com/lkraider/vwx-rosetta. ROSETTA_DIR names a local copy.
# The default is vwx-rosetta/ in the directory that holds the main checkout, which is where
# `git clone` run in that directory puts it. No tool fetches the corpus: a copy is read-only input,
# and the checks run without network.
#
# Each scoreboard has a .corpus file beside it, written by rosetta_corpus, two tab-separated lines:
#   rosetta          the commit of the corpus, `<commit> with uncommitted changes`, or
#                    `not a git checkout`
#   manifest_sha256  the SHA-256 of ledger/manifest.json
# The .corpus files of the committed scoreboards name the corpus the boards are pinned to.

ROSETTA_URL=https://github.com/lkraider/vwx-rosetta

rosetta_dir() { # project
    if [ -n "${ROSETTA_DIR:-}" ]; then
        printf '%s\n' "$ROSETTA_DIR"
        return
    fi
    _rc=$(git -C "$1" rev-parse --path-format=absolute --git-common-dir 2>/dev/null) || _rc=$1/.git
    printf '%s/vwx-rosetta\n' "$(dirname -- "$(dirname -- "$_rc")")"
}

rosetta_head() { # dir
    # rev-parse inside a plain directory would name the HEAD of an enclosing repository, so the
    # directory must be the top of its own: its prefix in the work tree is empty. Comparing paths
    # instead fails on Windows, where git prints D:/a/... and the shell /d/a/....
    if [ "$(git -C "$1" rev-parse --is-inside-work-tree 2>/dev/null)" = true ] &&
        [ -z "$(git -C "$1" rev-parse --show-prefix)" ]; then
        _rh=$(git -C "$1" rev-parse HEAD)
        # --no-optional-locks: status does not refresh the index of the read-only corpus.
        [ -z "$(git -C "$1" --no-optional-locks status --porcelain --untracked-files=no)" ] ||
            _rh="$_rh with uncommitted changes"
        printf '%s\n' "$_rh"
    else
        echo "not a git checkout"
    fi
}

rosetta_corpus() { # dir
    _rm=$(sha256sum < "$1/ledger/manifest.json") || return
    printf 'rosetta\t%s\nmanifest_sha256\t%s\n' "$(rosetta_head "$1")" "${_rm%% *}"
}
