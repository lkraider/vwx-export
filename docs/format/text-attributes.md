<!-- SPDX-License-Identifier: CC-BY-4.0 -->
# Text and attributes

A document holds words in two places. A **text** node (type 10) is a label or text block drawn on the page. A **record**
(type 48) holds one row of named fields, laid out by a **record format** (type 47), and attached to an object; the
exporter writes its fields as DXF `ATTRIB`s on that object's `INSERT`. The two are stored separately, and the exporter
takes attributes from records only. A value can still appear in both: a plug-in's label text can show one of its
parameters, and 161 of the 7,642 non-empty text values of the records in the
[rosetta](https://github.com/lkraider/vwx-rosetta) sources (the public corpus of Vectorworks test documents) equal a
text string of the same source (`plugin.combined.11`, Room Name). This page gives both layouts, the rule that decides
which text is drawn, the font metrics the file does not hold, and which records become attributes, in what order.

Offsets are from the node's start, for the 80-byte header (nodes.md). Points are
[f64 LE](../FORMAT.md#words-these-pages-use) `(y, x)` in millimetres (nodes.md, units.md). The string forms are in
nodes.md, "Strings".

## The text node (type 10)

A text node has a fixed part of 262 bytes, then six variable arrays. Fixed part:

| offset | type | meaning |
| --- | --- | --- |
| `+104` | 4 × f64 | header box (2d-geometry.md): the axis-aligned extent of the text frame |
| `+164` | u16 | T, the number of tab stops |
| `+166` | u16 | n, the number of UTF-16 units of the string |
| `+168` | 2 × f64 | the alignment point `(y, x)` |
| `+184` | f64 | sine of the baseline direction |
| `+192` | f64 | cosine of the baseline direction |
| `+232` | u8 | vertical alignment, below |
| `+233` | u8 | horizontal alignment: 1 left, 2 centre, 3 right, 4 justified |
| `+256` | u16 | L, the number of line starts |
| `+258` | u16 | S, the number of style records |
| `+260` | u16 | R, the number of style runs |

The arrays follow in this order from `+262`:

| bytes | what |
| --- | --- |
| 2L | line starts |
| 38S | style records, below |
| 4R | style runs: u16 first character, u16 style index |
| 10T | tab stops |
| 8n | one advance width per character (the exporter does not read them) |
| 2n | the string: n UTF-16LE units, no count, no `FF FE` marker, no terminator |

So the node's size is `262 + 2L + 38S + 4R + 10T + 10n`, and the string is the last `2n` bytes. The rule holds on
all 165 text nodes of the rosetta sources and on 1,385 of 1,385 in five documents. A reader must check it
before trusting the string: the string is found only by counting back from the end of the node, so a wrong size
reads text out of the advance widths. The exporter declines a text node that fails it, or has n = 0, or n above
4,096.

The rotation is `atan2(sin, cos)` of the two f64 at `+184` and `+192`; they form a unit vector on all 165 rosetta
text nodes. A string can hold line breaks: in the rosetta sources `annotation.text.multiline_styled` and
`annotation.text.asym`, CR and LF both occur, and Vectorworks writes them differently in DXF (`\P` and `^J`).

### Style records and fonts

A style record is 38 bytes:

| offset | type | meaning |
| --- | --- | --- |
| `+16` | u16 | font: an entry index into the font table |
| `+18` | u16 | face bits: `1` bold, `2` italic, `4` underline |
| `+22` | f64 | the text size, a world size in millimetres |

Style 0 is the text's own style; a run names the style its characters use from its first character to the next
run's first character. Among the 165 rosetta text nodes, 164 have one style record and one has three; 157 have
face 0.

The font table is the one type 74 node: a u16 count at `+80`, then that many entries of 518 bytes from `+82`.
Entry i starts with a u16 0 at `+82 + 518i` (all 187 entries of the rosetta sources), then holds a u16 id at
`+84 + 518i` and the font name, UTF-16LE up to the first zero unit, at `+86 + 518i`. Its
size is `82 + 518 × count` in all 186 rosetta sources, and every one of them has exactly one. The file holds the
font name only, not the font file; the exporter names a DXF text style for Arial (regular, bold, italic) and
Helvetica Neue, the fonts the reference DXFs use.

## Alignment

The point at `+168` is the alignment point the two bytes at `+232` and `+233` name, so it is the top-left corner
only for top-left text. The exporter maps them to the DXF `MTEXT` attachment (group 71) and to a shift of the
insertion point along the text's up direction, in units of the text size (em):

| `+232` | vertical alignment | attachment row | shift up |
| --- | --- | --- | --- |
| 1 | top of the text box | top (1-3) | cap height − ascent |
| 2 | not seen in any document measured | kept at attachment 1 | — |
| 3 | centre of the box | middle (4-6) | 0 |
| 4 | baseline of the bottom line | bottom (7-9) | −0.21 |
| 5 | bottom of the box | bottom (7-9) | 0.03 |

The column within the row is the horizontal alignment, 1 to 3. A justified text (4) keeps attachment 1. In the
165 rosetta text nodes, `+232` holds 1 (80 nodes), 3 (60), 5 (18) and 4 (7), and `+233` holds 1 to 3 only. The
rule fits all 116 drawn texts of the rosetta reference DXFs to 1e-3 em.

## The baseline is a font metric

DXF wants the insertion point and the height measured at the cap height. The file stores neither: the cap height
and the ascent are properties of the font, and the exporter supplies both per font style (`TextStyle` in
`src/writer2d.zig`).

- **Cap height**: 183/256 = 0.71484375 of the text size for Arial, and 1094/1536 = 0.7122395833333334 for
  Helvetica Neue. DXF group 40 is that times the size at `+22`. It is exact on every drawn text measured (10 of 10 on
  two documents, and the 3 Helvetica Neue texts of `plugin.combined.11`).
- **Ascent**: the distance from the top of the text box to the baseline, as a fraction of the size. It is the one
  value the exporter guesses. One measured document fits 0.905 for Arial, another 0.900 (2.1 mm out at 0.905);
  21 of the 22 drawn layer texts of the rosetta reference DXFs fit 0.900 for Arial, and the 3 Helvetica Neue plug-in
  texts of `plugin.combined.11` fit 0.950. Neither value occurs as a double in the documents.
  The default is 0.900 for Arial (`--text-ascent=0.905` overrides Arial's ascent for documents that fit 0.905) and
  0.950 for Helvetica Neue.

A wrong ascent shifts each label by a fixed fraction of its own height along its up direction and changes nothing
else: layer, size and angle stay right. The header box gives the box height, `(top − bottom) / size`, 1.14875 and
1.12 on the two documents, but that is ascent plus descent and does not split.

## The drawn-text rule

Not every text node is drawn text. Most define a label rather than draw one: a title-block field, or a plug-in
object's display string. On a
design layer, the exporter writes a text node as `MTEXT` only when every node between it and its layer is a group
(type 11) or a dimension (type 63). In the rosetta sources that selects 25 of the 165 text nodes: 19 sit in a
dimension, which is written as a `DIMENSION`, and the other 6 are exactly the 6 `MTEXT` of the reference DXFs, in the
same cases (`annotation.text.asym`, `resource.text_style.applied` and four others). Inside a plug-in object (type
86), text is written when
every node between it and the plug-in is a group, and none of them is a data group of the plug-in: a group whose
`+0x2f` low nibble is 2, or a group with an 84-byte type 76 child tagged `gtap` or `gorp`. The application draws
no text of such a group.

## Record formats (type 47)

A record format is the schema of one kind of record. It is named, through the name table below, by its own ref
number at `+0x1a`. Layout:

| offset | type | meaning |
| --- | --- | --- |
| `+80` | u32 | N, the number of fields |
| `+88` | u16 | nonzero for the parameter format of a plug-in object |
| `+96 + 136k` | 136 bytes | field k |

Each field:

| offset in the field | type | meaning |
| --- | --- | --- |
| `+0` | u16 | the field's value type, below |
| `+2` | u16 | the field's byte offset in the record body |
| `+6` | 2 × u8 | number format and decimal places, for a real |
| `+8` | 128 bytes | the name: UTF-16LE up to the first zero unit; the bytes after it are stale |

The size is `96 + 136N` on 1,062 of the 1,064 formats of the rosetta sources; the other two hold one field slot and
N = 0 in 232 bytes. The width of a value is not in the format. Each value type has one width in the corpus,
measured as the gap to the next field's offset:

| value types | width | value |
| --- | --- | --- |
| 1, 12, 13, 16, 17, 23-26, 29, 30 | 4 | i32 |
| 2, 28 | 2 | u16 |
| 27 | 1 | u8 |
| 3, 7, 10, 11, 20, 21, 22 | 10 | f64 at the offset (a real; 20 is an angle) |
| 4, 8, 9, 14, 18, 19 | 8 | text: u32 byte length, u32 byte offset from the body start |

Other types are not printed.

## Records (type 48)

| offset | type | meaning |
| --- | --- | --- |
| `+80` | u32 | the format's ref number |
| `+82` | u16 | 0 in all 1,963 rosetta records |
| `+84` | u16 | n |
| `+86` | n bytes | one byte per field (n = N on 1,591 records) or none (n = 0 on 372) |
| `+86 + n` | | the body: a field at body offset `off` is at `+86 + n + off` |

A text value is UTF-16LE with no count and no terminator: its field holds its byte length and its byte offset from the
body start, and the strings lie end to end after the fixed-width fields. So a record is `86 + n + F + H` bytes, F the
end of the last field and H the sum of the string lengths: 1,926 of the 1,963 rosetta records, the other 37 having 2 to
176 bytes more (all in the `building.*` and `plugin.*` sources). A reader bounds each string by the node's end instead.

## The name table (type 55)

Format names, and class and symbol names, come from the name table, a type 55 node. A layer name is in
its layer record only ([layers-classes.md](layers-classes.md)).

The table:

- a u32 at `+88` gives the number of rows, counting a header row, so the table holds that number minus one names;
- entries start at `+92`: u32 ref, u32 byte length (even, nonzero), then the name in UTF-16LE, ending at the
  length or at a zero unit;
- two zero u32 between entries are padding, 8 bytes to step over. Stopping at the first zero length reads one
  entry of hundreds on some documents.

A node's name is the entry whose ref equals the node's own ref number at `+0x1a`. All 186 rosetta tables read in
full with this walk.

## Which records become attributes

A format's records become `ATTRIB`s when the format has fields and either its first field is named `IFC_UUID`
or its name does not start with `NNA`. The other `NNA` formats are the application's own data. In the rosetta
sources: 606 named formats kept, 74 `NNA` formats kept by their `IFC_UUID` field, 382 `NNA` formats and 2 empty
formats dropped. Without the filter, output grows by an order of magnitude on one measured document.

Each kept field becomes one `ATTRIB`. Its tag is the field name with trailing spaces removed and the other spaces
turned into `_`. The attribute height (0.18 mm) is the choice of Vectorworks' DXF export and not in the file.

## Where records are found, and their order

A record belongs to the object it follows in its parent's child list (nodes.md, "The tree"): in the rosetta source
`resource.record.attached`, a box on the layer is followed by its record. A record that opens its parent's list
belongs to the parent. Its owner at `+0x26` says the same where the object has a ref number: of the 1,963 records of
the rosetta sources, 1,138 follow an object with a ref and 157 open the list of a parent with a ref, and for all 1,295
the owner is that object's address in the reference list (symbols-plugins.md). The other 668 belong to an object with
ref 0, which has no such address, so the exporter reads records from the tree. vectorworks-dll reads records by owner
address (https://github.com/OpenAEC-Foundation/vectorworks-dll, as of 2026-11-27).

For a symbol instance (type 15), the attributes are read in this order:

1. **The definition's records**: the first run of record children of the definition. The definition's children
   need not open with records, so the reader skips ahead to the first record; once the run has started, the first
   child that is not a record ends it. For a plug-in object, the run must start at its first child.
2. **The instance's attached records**: the nodes after the instance in its parent's list, up to the next drawn
   object or the list's terminator; type 76 nodes in between are skipped. An attached record whose format the
   definition already used **replaces** that record in place; any other is appended.

The order is easy to get wrong unnoticed: appending the attached records in stream order instead gives the same
attributes, the same count and the same tags, and on one measured document puts only 518 of 1,004 values on the
right attribute. With this rule all 1,004 match the application's DXF export, in order.

Sources: `emitNode` (type 10), `textAnchor`, `textFrame`, `text_ascent_default`,
`text_cap_ratio`, `findFontTable`, `textStyle` and `utf16ToMTextStyled` in `src/writer2d.zig`; `underGroupsOnly` and
`pluginDataGroup` in `src/complete_export.zig`; `parseRecordFormats`, `fieldName`, `fieldWidth`, `isTextLike`,
`fieldValue`, `recordBody`, `keepsAttributes`, `attributeTag`, `attributeRecords` and `attrib_height_mm` in
`src/record_attrs.zig`; `NameTable`, `parseNameTable` and `readNameEntries` in `src/placement.zig`;
rosetta measurements on 2026-11-08 (the 186 sources).
