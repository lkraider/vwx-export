# Changelog

All notable changes to vwx-export are listed here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow
[Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.1.0] - unreleased

### Added

- `vwx-export dxf` converts a Vectorworks `.vwx` document to an AC1032 DXF (the DXF version of AutoCAD 2018), 2D and 3D,
  without Vectorworks. It writes every design layer, symbol and plug-in object it reaches: 2D entities, 3DSOLIDs (DXF's
  solid entity, with an ACIS body, the solid-modelling format AutoCAD reads, on exact spline faces where it can), meshes
  and polyface meshes, and blocks with INSERTs that carry the full 3D transform. It writes each entity's pen and fill
  colour from the document's colour table and class records, and with `--classes-as-layers` a class layer takes its
  class's pen colour. docs/DXF.md describes the output.
- Export modes: the default export, `--match-vectorworks` (the content Vectorworks' own DXF export writes),
  `--omit-hidden-classes`, `--hide-class` and `--hide-class-ref`, `--classes-as-layers`,
  `--no-spline-solids`, and the `--vw-<option>=<value>` options of the Vectorworks export dialog.
- Vectorworks 2008 documents (format tokens `VW12.5` and `VW13.0`, 40-byte node header; docs/format/nodes.md):
  `sections` and `decode` read the container and the node chain; `dxf` writes the layers as visible design layers,
  reports each record type it does not read (`vw2008_unread` in the summary row), prints `partial`, and exits 0.
  `solid` and `visible` exit 2 with a message naming the layout and write no file.
- A report on stderr: one `vwx-export/1` JSON row for each object the export left out or approximated,
  each 2D graphic node that wrote no DXF entity and each diagnostic, then a summary row.
- Commands that read a document without converting it: `info`, `strings`, `media`, `points`, `sections`,
  `decode`, `visible` and `solid`; and commands that read a DXF: `audit`, `diff` and `digests`. Every command
  accepts `--help` (`-h`), and a missing file or an unknown flag is named in the error.
- docs/format: the `.vwx` format as far as it is decoded, one file per topic.
- docs/COVERAGE.md: the default export against Vectorworks' own DXF exports of the public
  [rosetta corpus](https://github.com/lkraider/vwx-rosetta) (small Vectorworks documents, each with
  Vectorworks' DXF export), pair by pair.
- `sh tools/check.sh`: the build, the tests, the goldens (committed expected outputs), the tool self-tests
  and the rosetta scoreboards (one verdict per source and reference pair) in one command.
- Release archives for Linux (x86_64 and aarch64, static), macOS (x86_64 and aarch64) and Windows
  (x86_64), with their SHA-256 sums. The Windows build is untested: it compiles, but no test has run on
  Windows yet.

[0.1.0]: https://github.com/lkraider/vwx-export/releases/tag/v0.1.0
