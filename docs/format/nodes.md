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
the bounding box; with 4 zero bytes put back, their sizes follow the current layout.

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

A layer (type 31) is 588 bytes after the header and holds its name as a Pascal string: a u8 length at `+108`, then the
characters. Its design or sheet kind and its visibility are not read, so `widen2008` rewrites each layer as the
VW20/VW21 layer record with that name, a design layer, visible at elevation 0. The header byte at `+19` lands on the
active-layer byte (`+31`), where one layer per document has bit 0 set, but the export does not read it for this
layout, so `$CLAYER` is `0`.

Every other record whose payload is not mapped gets one of two node types that belong to vwx-export, not to
Vectorworks: 126 for a record and 117 for a record that opens a child list, so the lists still balance. Header `+4`,
zero in every node of the other layouts, keeps the document's own type, so `decode --dump` shows it, and `decode`'s
type census counts it. No reader handles 126 or 117, so these payloads are never read at 80-byte offsets: `dxf`
writes the layers, nothing drawn yet, and one `vw2008_unread` report row per document type that names the type and
the count. `solid` and `visible` exit 2 on this layout.

Six of the 15 documents also hold header-only nodes of type 128, 214 in all, which no other layout has. Each is 40
bytes, all zero apart from its size, its type and `0x40` at `+19`, and each follows a rectangle (type 3) directly. The
rectangle before it, and only such a rectangle, holds a u32 at `+8` that looks like an address, though no reference or
owner in the document names it. Across successive saves of one document the count grows with editing, and a later
save holds none. The node's purpose is not read. `decode` leaves exactly this node out and counts it in its layout
line; a node of any other type above 127 stops the walk with exit 2.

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
