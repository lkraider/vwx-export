# vwx-export

Convert Vectorworks `.vwx` documents to DXF, 2D and 3D, without Vectorworks.

`vwx-export` reads Vectorworks documents directly and exports them. No Vectorworks
installation, no proprietary libraries in the build. The file-format facts it
relies on are in [docs/format/](docs/format/), one file per topic.

- **The output:** an AC1032 DXF, the DXF version of AutoCAD 2018. It holds every design layer, symbol and plug-in object
  the document reaches:
  - 2D entities;
  - 3D solids as 3DSOLIDs (DXF's solid entity) with ACIS bodies, the solid-modelling format AutoCAD reads, on exact
    spline faces where the export can write them;
  - meshes;
  - blocks with INSERTs that carry the full 3D transform.
- **The measure:** the [rosetta corpus](https://github.com/lkraider/vwx-rosetta) is the public test set: 180
  small documents that Vectorworks 2027 generated, each with Vectorworks' own DXF exports. `vwx-export` is
  compared with them in 568 comparisons, one per document and export setting: [What it covers](#what-it-covers).
- **The build:** [Zig](https://ziglang.org) 0.16, the language and its build tool, with no other dependency.

## Install

Each release of this repository has one archive per platform: Linux on x86_64 and aarch64 (static
builds), macOS on x86_64 and aarch64, and Windows on x86_64. The Windows build is untested: it compiles,
but no test has run on Windows yet, and reports of what works or fails there are welcome as issues or pull
requests. Each `vwx-export-<version>-<arch>-<os>.tar.gz` holds the binary (`vwx-export.exe` on Windows),
README.md, LICENSE, LICENSE-docs and NOTICE. The archives are not signed; `SHA256SUMS`, attached to the
same release, lists the SHA-256 of each one.

```sh
grep vwx-export-<version>-<arch>-<os>.tar.gz SHA256SUMS | sha256sum -c   # on macOS: shasum -a 256 -c
tar -xzf vwx-export-<version>-<arch>-<os>.tar.gz
```

On Windows 10 and later, `tar` opens the archive in the same way. PowerShell prints its SHA-256, to
compare with its line in `SHA256SUMS`:

```powershell
Get-FileHash vwx-export-<version>-x86_64-windows.tar.gz   # SHA256 is the default
tar -xzf vwx-export-<version>-x86_64-windows.tar.gz
```

## Build

```sh
zig build                  # the binary is zig-out/bin/vwx-export
```

Zig 0.16.0 is the only requirement. The default build is ReleaseFast, Zig's optimised build mode.
`zig build -Doptimize=Debug` builds for a debugger.

## Use

```sh
vwx-export dxf in.vwx out.dxf
```

writes the DXF, prints one line on stdout that counts what it wrote, and writes a report on stderr: one
JSON row for each object it left out or approximated, then a summary row. [docs/DXF.md](docs/DXF.md)
describes the output:
- the layers, including the off layers for hidden content;
- the blocks;
- each entity type;
- the modes, such as `--match-vectorworks`, which leaves out what Vectorworks' own export leaves out, and
  `--vw-acis=0`, which writes curved faces as 3DFACEs within 0.1 mm of the surface, as Vectorworks' facets are
  (the default export meshes within 0.01 mm);
- the report.

`vwx-export help` lists every command and option. The other commands read a document without converting it:

| Command | What it prints or writes |
|---|---|
| `vwx-export info in.vwx` | the header fields (format version, document unit) and a content inventory |
| `vwx-export sections in.vwx [--list]` | the container: its records, fields and the bytes it could not classify |
| `vwx-export decode in.vwx [--list] [--dump=out]` | the decoded body; `--dump` writes the node stream that every report offset refers to |
| `vwx-export strings in.vwx` | the document's strings |
| `vwx-export media in.vwx outdir` | the embedded PNG resources |
| `vwx-export points in.vwx out.obj` | the embedded 3D point arrays, as OBJ |
| `vwx-export visible in.vwx` | the drawable nodes on design layers |
| `vwx-export solid in.vwx ...` | the solid owners the export reads, as JSON Lines |
| `vwx-export audit`, `vwx-export diff`, `vwx-export digests` | read a DXF: counts and digests, and one DXF against another |

Every command prints a `timings` block on stderr.

To get a DWG (AutoCAD's native format), convert the DXF with [LibreDWG](https://www.gnu.org/software/libredwg/),
the GNU library for DWG files:

```sh
dxf2dwg -y -o out.dwg out.dxf
```

## What it covers

vwx-export is checked against the DXF that Vectorworks 2027 itself writes, over the rosetta corpus: 180 test
documents, each exported with up to 5 of Vectorworks' DXF export settings. One document in one setting is a
comparison, 568 in all, and each one has a class with its reason.

- **The same drawing as Vectorworks: 435 of 568.** Every compared measure is equal, or the drawn objects match
  and only naming, polygon start points, the DXF header's extent box, a mesh's fineness or where a solid's seam
  lies differs.
- **More than Vectorworks, nothing less: 71 of 568.** vwx-export also writes what Vectorworks leaves out or
  hides: hidden layers and classes on switched-off layers, the 3D form of an object next to its plan, a layer
  Vectorworks writes frozen, or a solid's edges beside its faces. `--match-vectorworks` leaves out what goes on
  switched-off layers.
- **Real gaps: 48 of 568.** Vectorworks draws something that vwx-export does not, or draws differently:
  - parts of mechanical plug-in objects, and some curved or combined solids, drawn as edges or left out;
  - the contents of viewports;
  - the text of callouts and worksheet cells;
  - the text of angle and radius dimensions, the angle of a rounded line end marker and a complex line type;
  - in the default export only, the contents of a sheet: its viewports and title block.
- **Vectorworks' own difference: 14 of 568.** In the settings that show hidden content, Vectorworks writes that
  content 25.4 times too large in a document whose unit is set as 1 per inch; a visible copy of the same shape
  is written at the right size by both. And in three solids, where a plane or a second sphere cuts a sphere,
  Vectorworks' edge lies up to 0.048 mm off both surfaces; vwx-export's lies on them. One of them Vectorworks
  also writes as separate one-face lumps. And Vectorworks writes a solid swept from a circle about an axis that
  touches the circle as 3D faces, even with solids on, where vwx-export writes the solid.

[docs/COVERAGE.md](docs/COVERAGE.md) lists every gap in plain words, every comparison with its class and
evidence, what the exports report they left out, and the known gaps that the corpus does not show
([docs/coverage-gaps.md](docs/coverage-gaps.md)).

## How it works

[docs/DESIGN.md](docs/DESIGN.md) follows a document through the exporter, in four stages:
- the container;
- the node tree;
- the walk that places every object;
- the DXF writers.

It names the module in `src/` for each stage. [docs/FORMAT.md](docs/FORMAT.md) indexes the pages that
describe the `.vwx` format as far as it is decoded: container, versions, units, nodes, 2D and 3D geometry,
pens and colours, layers and classes, text and attributes, symbols and plug-ins.
[docs/PRIOR-ART.md](docs/PRIOR-ART.md) lists other published work on the format.

## Tests

```sh
sh tools/check.sh
```

builds the binary and runs every check: the unit tests, the goldens (committed expected outputs in
tests/golden that each run must reproduce byte for byte), the command-line behaviour, the tool self-tests, the
coverage page and the rosetta scoreboards (tests/rosetta: one row per source and reference pair, with its
verdict). It ends with `check: N ok, M failed`.
It needs:
- Zig 0.16 and Python 3.10 or later;
- the rosetta corpus at the commit that `tests/rosetta/scoreboard.corpus` pins.

```sh
git clone https://github.com/lkraider/vwx-rosetta ../vwx-rosetta
git -C ../vwx-rosetta checkout 2ed31f0ec838c689a0c6832294eaedc7c799870a
```

[CONTRIBUTING.md](CONTRIBUTING.md) describes each part, how to report a file that `vwx-export` converts wrong,
and how to send a change.

## Licence

Code, tests and tools: Apache License 2.0 ([LICENSE](LICENSE)), except the three test files in tests/stubs
from [DROID](https://github.com/digital-preservation/droid), the National Archives' file-format identification
tool: BSD 3-Clause ([tests/stubs/LICENSE](tests/stubs/LICENSE)). Documentation under docs/: CC BY 4.0
([LICENSE-docs](LICENSE-docs)). [NOTICE](NOTICE) gives the split and the trademarks.
