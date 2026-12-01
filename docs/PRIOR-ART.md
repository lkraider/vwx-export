<!-- SPDX-License-Identifier: CC-BY-4.0 -->
# What other people have published

What others have published about the `.vwx` format, what each source is good for,
and where it is wrong or incomplete. Most of it *identifies* a file. Two public
projects also *read* one (see "Public readers"). The identification signatures of
[PRONOM](https://www.nationalarchives.gov.uk/PRONOM/), the UK National Archives' registry of
file formats, do not hold up on real documents (see "Where it misleads").

## PRONOM / DROID (The National Archives)

[DROID](https://github.com/digital-preservation/droid), the National Archives' file-format
identification tool, identifies a file by the byte signatures in PRONOM. They are the only
published byte-level description: ten format entries, each with a PUID (PRONOM's format id,
`fmt/N`), and eleven byte signatures, all anchored at BOF (the beginning of the file).

| PUID | entry | signature bytes (from BOF) | decoded |
| --- | --- | --- | --- |
| fmt/1136 | MiniCAD 6 | `0000081C00000000` | u32 BE 2076, u32 0 |
| fmt/1137 | MiniCAD 7 | `0000082200000000` | u32 BE 2082, u32 0 |
| fmt/1138 | MiniCAD/VectorWorks 8 | `0000094E00000000` | u32 BE 2382, u32 0 |
| fmt/1139 | VectorWorks 9 | `VectorWorks 9` at offset 14 | ASCII |
| fmt/1140 | VectorWorks 10 | `VectorWorks 10` at offset 14 | ASCII |
| fmt/1141 | VectorWorks 11 | `VectorWorks 11` at offset 14 | ASCII |
| fmt/450 | VectorWorks 12.5 | `000007F200000000000000540020` + `VW12.5{0-3}VW12.5{0-29}VectorWorks` | u32 BE 2034, u32 0, **u32 84**, u16 32 |
| fmt/450 | VectorWorks 12.5 (second) | `0000085800000000000000940020` + same tail | u32 BE 2136, u32 0, u32 148, u16 32 |
| fmt/451 | VectorWorks 2009 | `00000858…00940020` + `VW14.0…` | as above, token `VW14.0` |
| fmt/686 | Vectorworks 2010 | `00000858…00940020` + `VW15.0…` | token `VW15.0` |
| fmt/684 | Vectorworks 2015 | `000008A8…00940020` + `VW20.0…` | u32 BE 2216, token `VW20.0` |

### What it confirms, independently

It agrees with the header layout in `format/container.md` on every field: a u32 BE at 0, a zero u32 at 4, a u32 BE
holding the preamble length at 8, a u16 BE 32 at 12, a version token at 14, a
second version token a few bytes later, and the ASCII string `VectorWorks` inside
the preamble. It also adds two facts:

- **An 84-byte preamble**, not 148, in one early VectorWorks 12.5 variant
  (`fmt/450`, signature 1009). Any reader that assumes 148 is wrong for those
  files, and this is the only public evidence that the preamble ever changed size.
- **The pre-2008 shape.** `fmt/1136`-`fmt/1138` show the MiniCAD-era container
  beginning with the same `[u32 BE][u32 0]` pair, and `fmt/1139`-`fmt/1141` show
  the product name and version occupying offset 14 — exactly where the new format
  later puts `VW<version>`. The `.vwx` container is a continuation of the MiniCAD
  container, not a new one.

### Where it misleads

The signatures pin the u32 at offset 0 to a specific value, treating it as
identifying the format version. It is not a version marker, and measurement
falsifies it:

| file | version token at 14 | u32 at 0 |
| --- | --- | --- |
| `clock-ClocKit_standard_shafts.vwx` | `VW21.0.6` | 2216 |
| `clock-kit-shafts.vwx` | `VW21.0.6` | 2496 |

Two documents in the same format version, from the same source, 280 bytes apart
in that field. It is record 1's size (see `format/container.md`), which varies with what
record 1 contains, not with the version. The consequence is measurable: matching
PRONOM's literal byte sequences against twelve public documents (see "Public
documents") identifies **two of twelve** — both `VW20.0.2` files, and only because their
record-1 size happens to be the 2216 that `fmt/684` requires. A structure-only
rule, requiring the self-consistent layout rather than particular bytes, matches
**twelve of twelve**.

A second, smaller trap: the signatures spell the token as two components
(`VW20.0`) while real files carry three (`VW20.0.2`), so the literal match leans on
the `{0-3}` wildcard to swallow the patch number. Read as a specification this is
wrong; read as evidence about the layout it is right.

The absence of any entry after 2015 is consistent with this design failing: as
record 1 grew, the pinned value could no longer be guessed.

**How to use it:** as a cross-check on the header layout, and as the source of the
84-byte variant and the MiniCAD lineage. Not as a dispatcher — the dispatcher has
to key on the version token at 14 plus the self-consistency checks, which is what
`vwx-export sections` reports.

## Wikidata

Four items of [Wikidata](https://www.wikidata.org/), the open knowledge base, carry a file format
identification pattern (P4152):

| item | version | PRONOM ID | P4152 pattern |
| --- | --- | --- | --- |
| Q47524785 | 2015 | fmt/684 | `000008A8…0020` + `VW20.0{0-3}VW20.0{0-29}VectorWorks` |
| Q59616000 | 2010 | fmt/686 | (no pattern recorded) |
| Q49800136 | 12.5 | fmt/450 | (no pattern recorded) |
| Q49812221 | 2009 | fmt/451 | (no pattern recorded) |

The single recorded pattern is byte-identical to PRONOM's, so Wikidata is a copy
rather than an independent source: an error in one is duplicated in the other, not
caught by it. It also stops at 2015.

## Detectors built on the above

Three file-identification projects carry the same knowledge, none of them add any:

- **`richardlehane/siegfried`** (Apache-2.0, 270★) — embeds the PRONOM signatures
  as Go code and ships DROID's eight skeleton files verbatim under
  `cmd/sf/testdata/skeleton-suite/fmt/`.
- **`theseus-rs/file-type`** (Apache-2.0) — Rust, imports the four Wikidata items
  as `SourceType::Wikidata`, and holds five `.vwx` paths under
  `test_data/wikidata/` of which **four are zero bytes**: the file paths survived,
  the contents did not.
- **`digital-preservation/droid`** (BSD-3-Clause) — the implementation these
  signatures were written for, and the source of the skeletons.

All three answer "is this a `.vwx`, and which release wrote it". None parses a
record, a field or a coordinate.

## Minimal sample files, and what they can and cannot test

The only public VWX samples attached to published work are header stubs, not
documents. Eight of them, one per signature, in `droid` and again in `siegfried`:

| PRONOM id | signature | size | content |
| --- | --- | --- | --- |
| fmt/1139 | 1521 | 27 B | `VectorWorks 9` at offset 14, nothing else |
| fmt/1140 | 1522 | 28 B | `VectorWorks 10` |
| fmt/1141 | 1523 | 28 B | `VectorWorks 11` |
| fmt/450 | 1009 | 52 B | the **84-byte-preamble** variant, `VW12.5` |
| fmt/450 | 704 | 52 B | `VW12.5`, 148-byte preamble |
| fmt/451 | 705 | 52 B | `VW14.0` |
| fmt/686 | 1013 | 52 B | `VW15.0` |
| fmt/684 | 1010 | 52 B | `VW20.0` |

These are ideal for testing a **version dispatcher** and worthless for testing
extraction: they contain the header bytes and nothing else. They exercise a preamble
reader across seven format versions and two preamble sizes. `vwx-export sections` reads each
of them and reports its version tokens, or the pre-2008 product string at offset 14.

Plus one 37-byte stub for Wikidata id 47524785 (signature 0) from
`theseus-rs/file-type`, whose companion samples are empty.

## Public readers (checked 2026-11-27)

Two public projects read `.vwx` documents themselves. Both started in November 2026, and both
work from reverse engineering. What follows comes from each repository's README and docs and from the
GitHub API on 2026-11-27. Anything those did not show is marked as not checked.

### Rodeo: https://github.com/rodeobuild/rodeo

- **Licence and language:** AGPL-3.0. The app, the format library and the CLI are TypeScript.
  `openvwx/` is a Python reader with no dependencies, kept as a second implementation of the
  format. openvwx was the project's earlier name.
- **Reads:** documents saved by Vectorworks 2018 and later. The project checked Vectorworks 2022
  and the 2023 to 2026 releases of a public demo project. It also reads the 2013, 2016 and 2017
  formats, from 5 files in all. It covers:
  - the header, units, layers and classes;
  - 2D geometry, symbols and attributes;
  - textures, records and worksheets;
  - a textured 3D model.

  Its roadmap lists Parasolid solids (Vectorworks stores solids in the format of Siemens'
  Parasolid modeller) as open: free-form surfaces show only their edges.
- **Writes:**
  - `.vwx`, which by its own note has not yet been opened in Vectorworks;
  - DXF R12 (AC1009) with 2D entities only;
  - SVG, PDF and other 2D formats;
  - 3D formats such as IFC4, glTF, STEP and STL.

  The Python reader writes SVG and edited `.vwx`.
- **Status, by its own account:** v0.2, early. Its format notes mark each fact as confirmed or
  likely. Its test samples are not published. A pair-by-pair score against Vectorworks' own DXF
  exports: none found (not checked in depth).
- **How it learned the format:** from documents, plus the public Vectorworks scripting reference.
  It says it uses no Vectorworks program code or libraries.

### vectorworks-dll: https://github.com/OpenAEC-Foundation/vectorworks-dll

- **Licence and language:** LGPL-3.0-or-later, per its LICENSE.md and Cargo.toml; GitHub's API
  reports NOASSERTION.
  - It is Rust, in six crates, with a C ABI and a wasm build.
  - None of it is on crates.io.
  - Its command-line tool is named `vwx`.
- **Reads:** `.vwx` documents saved by Vectorworks 2023 and later. Older headers are only
  recognised. Its architecture notes mark these as done:
  - the container, layers and classes;
  - 2D primitives;
  - 3D primitives and NURBS (non-uniform rational B-spline) surfaces;
  - symbols;
  - Parasolid solids, triangulated;
  - records and IFC data;
  - resources and worksheets.

  Slabs, roofs, columns, doors, windows and stairs are not started.
- **Writes:** a JSON model and triangle meshes. No DXF and no SVG.
- **Status, by its own account:** pre-alpha.
  - All 787 files of a Vectorworks 2027 installation open, and 419 of them give meshes.
  - An STL comparison has 48 matches and 0 differences.
  - Its corpus of reference exports is not published.
- **How it learned the format:** stated clean-room, black-box work, with Vectorworks as the oracle
  that makes sample files and reference exports. It says it consulted no third-party parser and no
  headers from the vendor's developer kit.

### Beside this project

| | this project | Rodeo | vectorworks-dll |
| --- | --- | --- | --- |
| DXF | AC1032 (AutoCAD 2018), 2D and 3D: solids as 3DSOLID with an ACIS body, the solid-modelling format AutoCAD reads, and meshes | R12 (AC1009), 2D only | none |
| Score against Vectorworks' own DXF exports | 568 comparisons over the public rosetta corpus, each classified as the same drawing, more than Vectorworks, a real gap or Vectorworks' own difference ([COVERAGE.md](COVERAGE.md)) | none found | none for DXF; 48 of 48 STL comparisons match |
| Writes `.vwx` | no | yes | no |

The scores are `tests/rosetta/scoreboard.tsv` on 2026-11-29.

## Public documents

Ten clock designs from `ITPNYU/clock-club` (133 KB to 386 KB, no licence) and two
20.7 MB architectural documents from `dcy0577/Text2BIM` (MIT), written by six
different application versions. The header layout in `format/container.md` fits
all twelve.
