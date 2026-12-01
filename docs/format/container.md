<!-- SPDX-License-Identifier: CC-BY-4.0 -->
# The container

A `.vwx` file is a preamble, a first record, and then the document body: a chain of raw
[Snappy](https://github.com/google/snappy) blocks (Google's fast compression format) that decompresses to the node
stream (nodes.md). There is no directory of offsets; the body is read in order.

```
0          preamble            preamble + record 1                                   end
+----------+-------------------+------------------------------------------------------+
| preamble | record 1          | u32 LE length, raw Snappy block, u32 LE length, ...   |
+----------+-------------------+------------------------------------------------------+
```

## The preamble

Big-endian. Its length is the [u32](../FORMAT.md#words-these-pages-use) at `0x08`: 148 bytes in every modern document,
84 in one VectorWorks 12.5 variant (see versions.md). The offsets below are those of the 148-byte preamble.

| offset | type | meaning |
| --- | --- | --- |
| `0x00` | u32 BE | the size of record 1, which follows the preamble |
| `0x04` | u32 BE | 0 |
| `0x08` | u32 BE | the preamble's length, which is also the offset of record 1 |
| `0x0C` | 2 bytes | `00 20`, a NUL and a space before the version token: in every document measured |
| `0x0E` | ASCII | the format version token, `VW<n>.<n>.<n>`, then the writing application's token; or `VectorWorks <n>` (versions.md) |
| `0x20` | ASCII | a licence token, 13 characters with a dash (it identifies a licence: a reader should not print or publish it) |
| `0x3A` | ASCII | `VectorWorks`, NUL-terminated |
| `0x50` | u32 BE | the writing application's build number |
| `0x54` | u32 BE | the file's size in bytes, exact |
| `0x62` | ASCII | `BUILD: <digits>` where present; its digits equal the u32 at `0x50` |

Three checks follow from the preamble, and `vwx-export sections` prints each: the size at `0x54` equals the file's
length; the u32 at `0x00` equals record 1's own size field; the build digits equal the u32 at `0x50` where the string
exists. In the [rosetta](https://github.com/lkraider/vwx-rosetta) corpus of Vectorworks test documents (all files
written by Vectorworks 2027, build 885363) the first check holds in every document.

The 84-byte variant locates record 1 correctly, because readers take the preamble length from `0x08`. The fields
read at fixed offsets (`0x20`, `0x50`, `0x54`) assume 148 bytes; no 84-byte document is in the corpus, so that layout
is untested rather than known to differ.

## Record 1

Size-prefixed, and the size includes its own four bytes: `[u32 LE size][size - 4 bytes]`. Its size is not a
version marker: 2216, 2496 and 2528 bytes occur, and two documents of the same format version differ in it. It
holds the document's unit block (units.md).

## The body: a chain of raw Snappy blocks

From `preamble + record 1` to the end of the file, the body is a sequence of

```
u32 LE   compressed length of the block
...      one raw Snappy block: a varint of the uncompressed length, then literal and copy elements
```

Raw Snappy has no magic bytes, so a search for the framed Snappy signature finds nothing. Each block
decompresses on its own; the decompressed blocks, concatenated, are the node stream. Measured on a large
document: 109 blocks, 97 of them exactly 1,048,576 bytes uncompressed, and the chain ends exactly at the file
size. The decode is self-checking: every copy offset points inside bytes already produced, every block yields
exactly its declared length, and the chain consumes exactly the bytes up to the end of the file. The node
chain of the decompressed stream must then end exactly at its end; where it does not, `vwx-export decode`
reports `NodeChainBroken` and the output is partial.

When the 4 bytes at `preamble + record 1 + 8` are `a4 2c 79 05`, the marker at `+8` of a node (nodes.md), the body is
stored uncompressed and is read as it is.

Source: `decodeChain` and `snappyBlock` in `src/vwx_container.zig`.

## Embedded data

Some content is stored as whole files inside the stream and can be found by their own signatures:
- images: a 72-byte header (constant words, the pixel width and height at `+18` and `+20`, the header size 72 at `+24`
  and `+28`, the payload length at `+30`, a type name such as `PNG` at `+37`), then the image bytes. An image node
  (type 119) also names its type in four reversed ASCII bytes at `+0x98`: ` gnp` in 462 and `gepj` in 235 of the 697
  rosetta image nodes. **Open:** vectorworks-dll reads the type at `+0xa4`
  (https://github.com/OpenAEC-Foundation/vectorworks-dll, as of 2026-11-27), where every rosetta image node holds
  `01 00 01 00`. An image used in another way, such as in a texture, which rosetta does not hold, would show whether
  `+0xa4` holds a type there;
- Parasolid transmit data for solids (XT, the format of Siemens' Parasolid modeller), whose text header names
  `TRANSMIT FILE` (3d-geometry.md);
- strings are UTF-16LE (nodes.md).
