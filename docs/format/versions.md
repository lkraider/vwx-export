<!-- SPDX-License-Identifier: CC-BY-4.0 -->
# Versions

## Two tokens, two meanings

The preamble (container.md) holds two version tokens from offset `0x0E`: the **format version** and then the **writing
application's** version. They are independent: a `VW21.0.6` document was written by a `VW23.0.3` application, and
`VW24.0.0` documents were written by applications from VW29 to VW32. Every source of the
[rosetta](https://github.com/lkraider/vwx-rosetta) corpus of Vectorworks test documents declares `VW24.0.0` and was
written by `VW32.1.0` (Vectorworks 2027, build 885363). **Open:** what the format version records. It may be a
compatibility level chosen when saving, or the release the document was first made in, as Rodeo's FORMAT.md reads it
(https://github.com/rodeobuild/rodeo, as of 2026-11-27). The rosetta sources cannot tell, since they all share one
format version and one writer. A document made in one release and saved by a later one, next to one made new in the
later release, would settle it.

Measured on twelve documents and the rosetta corpus:

| format token | writer tokens seen with it |
| --- | --- |
| `VW20.0.2` | `VW20.0.2` |
| `VW21.0.6` | `VW21.0.6`, `VW23.0.3` |
| `VW23.0.2` | `VW31.6.0` |
| `VW23.0.3` | `VW23.0.3` |
| `VW23.0.6` | `VW23.0.6` |
| `VW24.0.0` | `VW29.0.4`, `VW30.5.0`, `VW31.1.0`, `VW31.5.0`, `VW32.1.0` |

A reader keys on the layout, not on a token: the [u32](../FORMAT.md#words-these-pages-use) at 0, a zero at 4, the
preamble length at 8, the bytes `00 20` at `0x0C`, a version string at `0x0E`, and `VectorWorks` in the preamble. Both
tokens are reported separately (`vwx-export sections`).

`vwx-export dxf` prints one warning when the format token is not in the table above or among the `VectorWorks
<n>` values below, and exports anyway (`knownFormat` in `src/vwx_container.zig`). A Vectorworks 2008 document
(`VW12.5`, `VW13.0`) has the 40-byte header ([nodes.md](nodes.md)): `dxf` writes what it reads, reports each record
type it does not read, prints `partial` in place of `complete` with the count of records not read, and exits 0, as
for any export that leaves objects out. `solid` and `visible` exit 2 on it without writing a file.

## `VectorWorks <n>` at offset 14

Two kinds of document hold `VectorWorks <n>` at `0x0E` instead of two `VW` tokens:
- the pre-2008 layout (PRONOM `fmt/1139` to `fmt/1141`: `VectorWorks 9`, `10`, `11`);
- documents that Vectorworks 2027 saved for an earlier version. In the rosetta corpus
  (`files/<case>/<case>.v<year>.vwx`) `<n>` is 214 for 2022, 217 for 2023, 220 for 2024, 223 for 2025 and 228 for 2026.
  These documents hold no `BUILD:` string; the u32 at `0x50` holds the writing application's build (885363).

So `VectorWorks <n>` alone does not mean a pre-2008 file: `vwx-export sections` labels it the pre-2008 layout,
which is wrong for the second kind.

## Earlier containers (PRONOM signatures)

| PRONOM | version | signature |
| --- | --- | --- |
| `fmt/1136` | MiniCAD 6 | u32 BE 2076, u32 0 |
| `fmt/1137` | MiniCAD 7 | u32 BE 2082, u32 0 |
| `fmt/1138` | MiniCAD/VectorWorks 8 | u32 BE 2382, u32 0 |
| `fmt/1139`-`1141` | VectorWorks 9-11 | `VectorWorks <n>` at offset 14 |
| `fmt/450` | VectorWorks 12.5 | u32 BE 2034, u32 0, **u32 84**, u16 32, then `VW12.5` tokens: the 84-byte preamble |
| `fmt/450` | VectorWorks 12.5 (second) | u32 BE 2136, u32 0, u32 148, u16 32 |
| `fmt/451`, `fmt/686` | 2009, 2010 | preamble 148, tokens `VW14.0`, `VW15.0` |
| `fmt/684` | 2015 | u32 BE 2216, tokens `VW20.0` |

The `[u32 BE][u32 0]` pair at the start runs from MiniCAD to today: the container continues the MiniCAD one.

## What changes with the version, inside the file

- The unit block moves: `0x190` (VW20 to VW23.0.3), `0x1a0` (VW23.0.6), `0x1ac` (VW23.0.2, VW24.0.0). Its unit name is
  length-prefixed ASCII up to VW23.0.3 and UTF-16LE from VW23.0.6 (units.md).
- The node header is 80 bytes in current documents and shorter in older ones (nodes.md).
- Record 1's size (2216, 2496, 2528) does not follow the version.

Sources: `findVersionToken` and `findUnitBlock` in `src/vwx_container.zig`; `cmdSections` in `src/commands.zig`;
`docs/PRIOR-ART.md`.
