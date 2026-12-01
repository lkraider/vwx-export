# Contributing

## Build

vwx-export needs [Zig](https://ziglang.org) 0.16, the language and its build tool, and nothing else.

```sh
zig build                  # ReleaseFast (optimised); the binary is zig-out/bin/vwx-export
zig build -Doptimize=Debug # a debug build
```

## Test

```sh
sh tools/check.sh
```

`tools/check.sh` builds the binary and runs every check that needs only this repository and the public
[rosetta corpus](https://github.com/lkraider/vwx-rosetta) (small Vectorworks documents, each with Vectorworks'
DXF export):
- the unit tests (`zig build test`, `test-check`, `test-raster`);
- the goldens (committed expected outputs in tests/golden) of the generated fixtures;
- the command-line behaviour;
- the tool self-tests;
- the rosetta scoreboards (one verdict per source and reference pair, below) in the default and match modes.

The header of `tools/check.sh` lists each part. The script prints one line per check, `ok` or `FAIL` with
the reason, then `check: N ok, M failed`. It exits 0 only when nothing failed. A check whose input is
missing (zig, python3, the corpus, a fixture) is a FAIL that names the input, never a skip.

It needs:
- `zig` 0.16 and `python3` 3.10 or later on `PATH`;
- the rosetta corpus at the commit the scoreboards are pinned to.

  `tests/rosetta/scoreboard.corpus` names that commit. Clone the corpus beside this repository, or point
  `ROSETTA_DIR` at a clone:

  ```sh
  git clone https://github.com/lkraider/vwx-rosetta ../vwx-rosetta
  git -C ../vwx-rosetta checkout "$(awk -F'\t' '$1 == "rosetta" { print $2 }' tests/rosetta/scoreboard.corpus)"
  ```

Options:
- `sh tools/check.sh --only build,tests` runs the parts named.
- `sh tools/check.sh --update` rewrites the goldens from the current build. A golden changes only in the
  commit whose code change explains it, and the commit message says what changed in it.

### The rosetta scoreboards

`tools/rosetta-check.sh` exports every DXF pair of the corpus with `vwx-export dxf` and compares each export
with the DXF that Vectorworks wrote from the same source. It writes one row per pair:
- `tests/rosetta/scoreboard.tsv` for the default export;
- `tests/rosetta/match/scoreboard.tsv` for `--match-vectorworks`.

`check.sh` fails when a row is worse than the committed one. A change that improves rows updates the
scoreboard in the same commit:

```sh
sh tools/rosetta-check.sh                       # writes tests/rosetta/scoreboard.tsv
sh tools/rosetta-check.sh --match-vectorworks   # writes tests/rosetta/match/scoreboard.tsv
```

A row that gets worse for a reason the change accepts goes in `tests/rosetta/open-rows.tsv`, with the old
value, the new value and the reason. The header of `tools/rosetta-check.sh` describes every column.

## Reporting a file it converts wrong

Open an issue with:
- the output of `vwx-export info file.vwx`;
- the command line, the line `vwx-export dxf` printed on stdout, and its summary row on stderr (the JSON row
  with `"kind":"summary"`);
- what a DXF viewer shows, against what Vectorworks shows for the same view;
- the Vectorworks version that saved the file.

Attach the file only if its owner allows it to be public. A small document that shows the same problem is
the most useful report. The rows on stderr name each object the export left out or approximated, with its
source offset, node type and reason:

```sh
vwx-export dxf file.vwx out.dxf 2> report.jsonl
```

docs/COVERAGE.md lists the known gaps, so check there first.

## How a case reaches rosetta

The rosetta corpus (https://github.com/lkraider/vwx-rosetta) holds small documents that Vectorworks 2027
generated, each with Vectorworks' own exports. A new case needs a licensed Vectorworks 2027 and the
corpus's driver: its README, under "How to contribute a new case", shows how a case is made.

A pair that rosetta already holds but whose manifest has no `dxf` entry for it can be scored here: add a
line to `tests/rosetta/extra-pairs.tsv` (case, profile, source path, export path).

## Pull requests

- One change per pull request, with the reason in its description.
- `sh tools/check.sh` passes.
- A changed scoreboard row or golden is explained in the description.
- New behaviour comes with a test: a unit test in the module, a case in `tools/make_synthetic.py` or
  `tools/make_unit_fixtures.py`, or a rosetta pair.

## Writing

The same rules hold for documentation, code comments, messages the program prints and commit messages:
- Say what is true now, in the present tense. A change's history belongs in its commit message.
- Put the meaning first, then the detail.
- Make every claim checkable: name the function, the test, the field offset or the rosetta case that
  shows it.
- Use words with one meaning. Avoid "some", "various", "properly" and "should work".
- Name documents by their rosetta case, such as `building.wall.with_door_window`. Do not name documents a
  reader cannot open.

## Licences

Code, tests and tools are under the Apache License 2.0 (LICENSE). The documentation under docs/ is under
CC BY 4.0 (LICENSE-docs). A contribution is under the licence of the files it changes. NOTICE gives the
split.
