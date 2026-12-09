<!-- SPDX-License-Identifier: CC-BY-4.0 -->
# Nodes

The decompressed body (container.md) is a chain of nodes. A node is one record: an object, a part of one, a
resource, or a piece of document structure. This page says how to walk the chain, what every node header holds,
and how the chain forms a tree.

## The chain

Each node starts with a [u32 LE](../FORMAT.md#words-these-pages-use) size that covers the whole node, so the next node
starts at `offset + size`. The chain must end exactly at the end of the stream; where a size does not fit, a reader
stops rather than guesses (`walkNodes`, `chainBreak` in `src/vwx_container.zig`). A node is at least as long as its
header, 80 bytes in current documents.

## The header

Offsets from the node's start, for the 80-byte header:

| offset | type | meaning |
| --- | --- | --- |
| `+0` | u32 LE | the node's size in bytes |
| `+8` | 4 bytes | `a4 2c 79 05`, or 4 zero bytes on a terminator, on the last node of an attached run (below) and on the palette node (type 80) |
| `+16` | u64 LE | nonzero when attached nodes follow the node (below) |
| `+0x19` (25) | u8 | the node type, 0 to 127 in every document measured |
| `+0x1a` | u16 LE | the node's own ref number; 0 when nothing refers to it |
| `+0x1f` | u8 | flag bits; bit 0 set on a polyline inside a component group marks a hole contour |
| `+0x26` | u64 LE | the address of the node's owner |
| `+0x2f` | u8 | low four bits: 2 on a group that the application does not list as an object of its own (a component group); 1 on listed objects in the documents measured |
| `+56` | 16 bytes | a UUID |

These pages write the byte at `+0x19` as "type N", for example type 31 for a layer. The export's own messages and the
`detail` of its stderr rows write the same number as `tdN` (`td31`).

The payload follows at `+80`. One node type (76, a record attached to an object) puts a 4-byte printable tag right
after the header, such as `NCVS` or `NCLS`.

### Attached runs

A node with a nonzero u64 at `+16` is followed in the stream by the nodes attached to it, such as its records (type 48)
and type 76 data. The run ends at its first node without the `+8` mark, so the mark says that another node of the same
run, or a next sibling, follows. In the [rosetta](https://github.com/lkraider/vwx-rosetta) sources (the public corpus of
Vectorworks test documents) 30,793 of 81,835 nodes lack the mark: the 3,689 terminators, 26,918 nodes that end an
attached run, and the palette node (type 80), once in each of the 186 sources. No terminator carries it. Rodeo's
FORMAT.md reads the mark the same way (https://github.com/rodeobuild/rodeo, as of 2026-11-27).

### Shorter headers in older documents

Documents written before VW24 can have a 72-byte header (no 8 zero bytes at `+72`; seen when a VW23 writer saved
them) or a 56-byte header (also no UUID at `+56`; VW20 and VW21). Everything after the header is the same, so a node
is 8 or 24 bytes shorter. The chain alone cannot tell the header length apart, because every size link holds under
all three; the tag of type 76 can: the header length is the largest candidate at which every type-76 node has a
printable tag right after it (`detectLayout`). In those documents, types 3 and 21 also lack 4 bytes at `+136`, after
the bounding box; with 4 zero bytes put back, their sizes follow the current layout. Under the 56-byte header a plug-in
object (type 86) lacks them too: with them put back, its matrix and translation sit at `+240` and `+312`, in all 8
plug-ins of a VW21 document. No 72-byte header document measured holds a plug-in, so type 86 keeps its bytes there.

### The 40-byte header of Vectorworks 2008

Vectorworks 2008 (`VW13.0`) writes a 40-byte header with the same fields in another order, measured on the 15
documents published in https://github.com/brudgers/VectorScriptTools. Its body is an uncompressed node chain whose
first node has the marker at `+4`.

| field | 40-byte header | 80-byte header |
|---|---|---|
| size, u32 | `+0` | `+0` |
| marker or other 4 bytes | `+4` | `+8` |
| attached-node link, u32 | `+8` | `+16`, u64 |
| not decoded | `+12`, 1 byte | `+24`, 1 byte |
| type | `+13` | `+25` |
| reference number, u16, then 10 bytes | `+14` | `+26` |
| owner address | `+26`, u32 | `+38`, u64 |
| not decoded | `+30`, 10 bytes | `+46`, 10 bytes |
| UUID and 8 zero bytes | none | `+56` |

The layout is chosen when the first node has the marker at `+4` and every type-76 node, its type read at `+13`, has a
printable tag at `+40` (`detect2008`). The reference list (type 33) holds a u32 count n, then n + 1 u32 addresses
from reference 0; the owner addresses match them. `decode` moves each header's fields to their 80-byte offsets and
widens the reference list to the 80-byte form (`widen2008`). The records after the header are shorter than in the
80-byte layout: a rectangle (type 3) is 96 bytes against 108 in VW24 and an arc (type 6) 118 against 130.

A layer (type 31) is 588 bytes after the header:
- its name as a Pascal string (a u8 length at `+108`, then up to 63 characters in the 64-byte slot `+108..+172`);
- its visibility as an i16 at `+172` (`0` on a visible layer, `-1` on a hidden one, at the start of the 32-byte block
  `+172..+204` that matches `+216..+248` of the 80-byte layout; `0` on 45 of the 47 layers across the 15 documents and
  `-1` on the 2 hidden icon layers of `Icon drawing.vwx`);
- its drawing scale as an f64 at `+204` (1, 8, 16, 48, 64 and 360 across the 47 layers);
- its kind as a u8 at `+518` (`1` on a design layer, `2` on a sheet layer, inside the 108-byte tail `+480..+588` that
  equals `+496..+604` of a VW20/VW21 layer body, where `pascal_layer_kind_at` is at `+534`; `1` on 38 design layers and
  `2` on the 9 sheet layers `'A200-FIRST FLOOR PLAN'`, `'Letter Size'` and `'Legal Size'`, which also hold the sheet DPI
  72 as a u16 at `+520`);
- the active-layer bit (bit `0x01`) at header `+19` (`+31` after widening; set on one layer in each of the 15
  documents).

`widen2008` rewrites each layer as the VW20/VW21 layer record with its name at `+204`, its hidden i16 at `+268`
(`layerHidden`), its scale at `+300`, its kind at `+614`, its active bit at `+31`, and elevation 0 (`appendLayer2008`,
`findPascalLayerName`). The kind (`+518`), visibility (`+172`) and active (`+19`) values separate the 9 sheet layers
and 2 hidden design layers from the other layers across the 47 layers of the 15 documents with no exception, and
Vectorworks 2027 Viewer's layer list shows the same kind, visibility, active layer and scale on `kludgebuttons.vwx` (3
sheet layers and 5 design layers, `Mod-Floor-1` active at `1-1/2"=1'`) and `Icon drawing.vwx` (5 design layers, `ICONS - S`
and `ICONS - K times roman` invisible, `ICONS - S-2` active at `1:1`). No Vectorworks 2008 DXF export of these documents
is available; a Vectorworks 2008 export that disagrees would change these offsets in `appendLayer2008`
(`src/vwx_container.zig`).

Lines (type 2), 2D loci (type 17), rectangles (type 3) and arcs (type 6) have a 16-byte attribute prefix after the
header instead of the 24-byte one of the 80-byte layout (`widenPrefix2008`):
- line style as a signed byte at `+0` (`+0x50` i32 in the 80-byte layout);
- line weight in mils as a u8 at `+1` (`+0x54` u16);
- colours and pen bytes at `+2..+12` (`+0x56..+0x60`);
- fill pattern as an i16 at `+12` (`+0x64` i32);
- two zero bytes at `+14` (`+0x60` 4 bytes).

After widening the prefix to 24 bytes, a line (52 + 8 = 60 payload bytes) and a locus (32 + 8 = 40) match the
80-byte layout, and a rectangle (96 + 8 = 104) and an arc (118 + 8 = 126) match the VW20..VW23 layout, so a
rectangle also gets the 4 zero bytes at `+136`. Over all 1,719 records of those four types in the 15 documents,
every rectangle's rebuilt corners match its bounding box at `+104..+136`, and every arc's endpoints lie on one circle
about its centre.

The name table (type 55) is `4 + 68(n + 1)` bytes after the header, where `n` is the u32 entry count at `+0`: one
68-byte zero slot at `+4`, then `n` 68-byte slots from `+72`, each holding a u32 ref at `+0` and a Pascal string of up
to 63 bytes at `+4`. `widen2008` rewrites it as the UTF-16LE name table that `parseNameTable` reads (`appendNameTable2008`).

A class definition (type 94) is 68 bytes after the header across all 226 class records in the 15 documents:
- use-at-creation byte (`0x80` bit) at `+0` (`+80` in the 188-byte node);
- fill foreground and background u16 indices at `+2..+6` (`+82..+86`);
- pen foreground and background u16 indices at `+6..+10` (`+86..+90`);
- line style as a signed byte at `+10` (`+90` i32);
- line weight in mils as a u8 at `+11` (`+94` u16);
- fill pattern as an i16 at `+12` (`+96` i32);
- visibility as an i16 at `+66` (0 visible, -1 hidden; `+182` i16).

`widen2008` rewrites each 68-byte class body as the 188-byte class record (`appendClass2008`), so class names, class
visibility (`--omit-hidden-classes`, `--hide-class`), `--classes-as-layers`, and by-class line styles, line weights and
fills work as in the 80-byte layout.

The font table (type 74) is `2 + 262 × count` bytes after the header across all 15 documents: a u16 entry count at
`+0`, then `count` 262-byte entries from `+2`, each holding a u16 zero at `+0`, a u16 font id at `+2`, and a Pascal
font name at `+4`. `widen2008` rewrites it as the `82 + 518 × count` UTF-16LE font table (`appendFontTable2008`).

A text record (type 10) is `166 + 2L + 18S + 4R + 10T + 10n` bytes after the header across all 422 text records in the
15 documents:
- the 16-byte attribute prefix at `+0..+16` (`widenPrefix2008`);
- the 4×f64 header box at `+16..+48` (`+104..+136`), followed by the 4-byte gap at `+136`;
- the u16 tab-stop count `T` at `+72` (`+164`) and u16 UTF-16LE unit count `n` at `+74` (`+166`);
- the alignment point `(y, x)` at `+76..+92` (`+168..+184`) and baseline `(sin, cos)` unit vector at `+92..+108` (`+184..+200`);
- the vertical and horizontal alignment bytes at `+140` and `+141` (`+232` and `+233`);
- the u16 counts `L`, `S`, `R` at `+160..+166` (`+256..+262`), after a 4-byte gap before `L`;
- from `+166`: `2L` line starts, `18S` style records (each holding the u16 font index at `+4`, face bits at `+6`, and
  f64 world text size at `+10`, widened to 38 bytes with font at `+16`, face at `+18`, and size at `+22`), `4R` style
  runs, `10T` tab stops, `8n` advance widths, and `2n` UTF-16LE units (`appendText2008`).

An extrude record (type 24) is 224 bytes after the header across all 241 extrude records in the 15 documents:
- the 16-byte attribute prefix at `+0..+16` (`widenPrefix2008`);
- the 4×f64 header box at `+16..+48` (`+104..+136`), followed by the 4-byte gap at `+136`;
- the 8-byte link and 6×f64 3D box at `+48..+104` (`+140..+196`), followed by an 8-byte gap at `+196..+204`;
- the 9×f64 rotation matrix `M` at `+104..+176` (`+204..+276`) and 3×f64 translation `t` at `+176..+200` (`+276..+300`);
- `u32 0`, `f64 z0`, `f64 z1` and `i32 -1` at `+200..+224` (`+300..+324`; `appendExtrude2008`).

A vertex lattice (type 42) is `24 + 24 × c × r` bytes after the header across all 107 lattice records in the 15
documents: the 16-byte attribute prefix at `+0..+16`, 4 flag bytes at `+16..+20` (`+104..+108`), the u16 column count
`c` at `+20` (`+108`), the u16 row count `r` at `+22` (`+110`), and `c × r` 3D points `(x, y, z)` from `+24`.
`widen2008` inserts the u16 point count `n = c × r` at `+112` (`appendLattice2008`). In 156 of the 241 extrudes the
file omits the cached lattice child after a rectangle profile; `widen2008` synthesizes the 4×2 lattice from the
rectangle's corners and `z0, z1` (`appendSyntheticLattice2008`), matching the 107 stored lattices to 1e-9 mm.

Polygons (type 5, `52 + 16n` bytes after the header), polylines (type 21, `52 + 36n`), groups (type 11, 104) and
rounded rectangles (type 13, 112) widen their 16-byte attribute prefix to 24 bytes and take the 4 zero bytes at `+136`
after the bounding box (`validPoly2008`).

Symbol instances (type 15, 162 bytes after the header) widen their prefix, take the 4-byte gap at `+136`, and append
unit scale type 1 at `+254..+280` (`appendSymbolInstance2008`). Symbol definitions (type 16, 242 bytes) widen to 372
bytes (`appendSymbolDef2008`), and resource folders (types 54 and 92, 56 bytes) keep their child lists open so symbol
definitions inside them are reached.

Plug-in objects (type 86, 252 bytes after the header) widen their prefix, take the 4-byte gap at `+136` and an 8-byte
gap at `+232..+240` before the 9×f64 matrix and 3×f64 translation (`appendPlugin2008`). An attached tag node (type 76)
of 4 bytes holding `gtap` or `gorp` widens to 84 bytes so `pluginDataGroup` recognises plug-in data groups.

Record formats (type 47, `12 + 28N` bytes after the header) hold the u32 field count `N` at `+0`, the u16 parameter
flag at `+8`, and `N` 28-byte fields from `+12`, each with u16 style at `+0`, u16 2008 offset at `+2`, 2 number-format
bytes at `+4`, and a Pascal field name of up to 20 bytes at `+6` (`appendRecordFormat2008`). Records (type 48) hold the
u32 format ref at `+0`, `u16 0` at `+4`, and the field body from `+6`, where a text-like field holds a `(u16 len, u16
off)` slice into the ASCII string tail; `appendRecord2008` widens each text-like field to `(u32 byte_len, u32 byte_off)`
into UTF-16LE strings and shifts the format offsets accordingly.

End-marker records (type 125, 20 bytes after the header) have the same two 10-byte start and end marker groups as the
80-byte layout (`+80..+100`, with no attribute prefix), so widening the header to 80 bytes gives the 100-byte record
that `endMarkers` reads.

Type 58 (6 bytes after the header, `u32` format ref and `u16` 1-based field index) is link-text-to-record metadata
after a title-block text (`td10`, which already holds the text string), and the remaining type 76 records are tagged
metadata (`mgpl`, `FNIP`, `LTSF`, `TDMD`); neither draws, so both stay unread.

Every other record whose payload is not mapped, or that sits inside an unmapped child list, gets one of two node types
that belong to vwx-export, not to Vectorworks: 126 for a record and 117 for a record that opens a child list, so the
lists still balance. Header `+4`, zero in every node of the other layouts, keeps the document's own type, so
`decode --dump` shows it, and `decode`'s type census counts it. No reader handles 126 or 117, so these payloads are
never read at 80-byte offsets: `dxf` writes the layers, the classes, the symbols, groups, plug-ins and records, and the
mapped 2D and 3D objects, and one `vw2008_unread` report row per unmapped document type that names the type and the
count. `solid` and `visible` exit 2 on this layout.

Six of the 15 documents also hold header-only nodes of type 128, 214 in all. Each is 40 bytes, all zero apart from its
size, its type and `0x40` at `+19`, and each follows a rectangle (type 3) directly. The rectangle before it, and only
such a rectangle, holds a u32 at `+8` that looks like an address, though no reference or owner in the document names
it. Across successive saves of one document the count grows with editing, and a later save holds none. The node's
purpose is not read. `decode` leaves exactly this node out and counts it in its layout line; a node of any other type
above 127 stops the walk with exit 2.

The 80-byte layout holds a header-only node of type 128 too. It is 80 bytes with no node marker at `+8`; apart from its
size, its type and `0x40` at `+31`, only `+56` to `+71` are set, and no reference or owner names it. 69 rosetta copies
saved by Vectorworks 2022 to 2025 hold 103 of them, between objects; the Vectorworks 2027 saves of the same cases hold
none. Its purpose is not read. Every command leaves it out of the stream as the body is decoded (`skipNode`,
`normaliseLayout` in `src/vwx_container.zig`) and `decode` counts it in a layout line, so the offsets that `decode`,
the stderr report and `VWX_SOURCE` give are in the stream without it. A node of type 128 with the marker or of another
size, and a node of any other type above 127, still stops the walk with exit 2.

## The tree

Sizes never nest: a node's size covers that node only. The tree comes from **child lists**:
- a node of one of these types opens a child list: 11, 16, 24, 31, 32, 34, 38, 40, 51, 54, 57, 63, 65, 68, 71, 78, 83,
  84, 86, 89, 92, 118 (`isPrGroup`), and 117, vwx-export's own type for a Vectorworks 2008 list it does not read;
- a **terminator**, node type 0, closes the innermost open list. A terminator is 88 bytes: the header without the
  `+8` marker, then an 8-byte number.

So the chain is a depth-first walk of the tree, and the check is that the lists balance. In all 186 rosetta sources
every list closes, nothing closes early, and one extra terminator, the last node of the stream, closes the document
root; the deepest nesting is 8. On a large document: 1,129 lists, all closed, depth 21.

`vwx-export dxf` and `vwx-export audit` hold a document to this. A stream whose lists do not balance is
damaged: the export exits 2 and its output is partial. A stream nested deeper than 1,000 lists is refused
(`max_depth` in `src/node_tree.zig`).

### Owners and refs

The owner address at `+0x26` names a node's direct owner only; a node deeper in a subtree carries its parent
object's address. So a subtree is read from the child lists, not from the owner field: matching owners finds an
object's direct children, and nothing below them.

A node's own address is found through its ref number: the document's reference list maps a ref number to an
address, and a child matches its owner by that address. Ref 0 means "not referred to": it is not an index, and a
node with ref 0 has no children to find. Treating 0 as a slot of the list resolves a node to another record's
subtree, and turns a symbol definition of about 290 nodes into a block of 31,524 entities.

## Strings

Text is UTF-16LE, behind a u32 LE **byte** count, in two forms:
- **marked**: the count, then `FF FE`, the characters and a two-byte zero; the count covers all of them, so `Metric`
  has the count 16. Most document text uses it (`scanVwStrings`): 112 of the 127 strings found in the rosetta source
  `annotation.dimension.angular`;
- **plain**: the count, then the characters, with no marker and no terminator. Object and layer names use it in
  places: `dim-angular` (11 characters) has the count 22 (15 of those 127).
A reader accepts both at the same position: a count followed by `FF FE` is the marked form.

## Serialized groups

Some node payloads hold data as nested groups:

```
u16  group id
u32  group size, counting these 6 bytes
     then values, each:  u32 byte count, then that many bytes
     u32 0               ends the values
     then subgroups, each laid out the same way
```

An empty value is written as a byte count of 1 and one zero byte, which is why single zero bytes appear
between values. Most groups are little-endian; a few read correctly only big-endian, so a reader tries both
when a count is implausible. `vwx-export decode` reports the groups it validates (`trees LE ... BE ...`).

## Coordinates

Points are f64 LE in millimetres (units.md), stored as `(y, x)`: the first value is y. They sit at an even offset
from the node's start. A reader that takes `(x, y)` matches nothing.

## Node types named in these docs

The exporter treats these types as follows (from the code that reads them; the other pages give their layouts):

| type | what it is |
| --- | --- |
| 0 | terminator |
| 11 | group |
| 21 | polyline |
| 24 | extrude |
| 31 | layer |
| 47 | record format (text-attributes.md) |
| 48 | record (text-attributes.md) |
| 55 | name table: ref number to name |
| 76 | a record attached to an object, with a 4-byte tag |
| 84 | CSG tree (constructive solid geometry) |
| 94 | class |

Sources: `walkNodes`, `chainBreak`, `detectLayout`, `widenNodes` and `decodeChain` in `src/vwx_container.zig`;
`isPrGroup` in `src/node_tree.zig`; rosetta measurements on 2026-11-08 (the 186
sources).
