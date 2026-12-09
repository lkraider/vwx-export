<!-- SPDX-License-Identifier: CC-BY-4.0 -->
# Pens, colours and fills

A drawable node carries its own attributes: pen colour, fill colour, line weight, line style and fill
pattern. Each one can instead come from the node's class. This page says where those fields are, how a
class overrides them, how a colour index becomes RGB, and what fills, hatches and masks are in the file.

## The attribute fields of a node

Offsets from the node's start (nodes.md), on the drawable types the exporter reads: 2 (line), 3 (box),
4 (oval), 5 (polygon), 6 (arc), 10 (text), 13 (rounded rectangle), 21 (polyline).

| offset | type | meaning |
| --- | --- | --- |
| `+0x20` | u16 | the class ref: the ref number (`+0x1a`) of a type 94 class record |
| `+0x24` | u16 | the by-class flags, below |
| `+0x50` | i32 | line style |
| `+0x54` | u16 | line weight, in mils (thousandths of an inch) |
| `+0x56` | u16 | a colour index; its role is open (below) |
| `+0x58` | u16 | fill colour, a colour index: a solid fill draws in it |
| `+0x5a` | u16 | pen colour, a colour index |
| `+0x64` | i32 | fill pattern |

**Open:** what `+0x56` holds. It is 257 (black) on 19,214 of the 19,372 nodes of these types. In
`option.pen_fill_colour` a box holds 1237 there and 1238 at `+0x58`, and its reference DXF fills it in 1238's colour, so
nothing in the [rosetta](https://github.com/lkraider/vwx-rosetta) corpus of Vectorworks test documents shows what draws
in the `+0x56` colour. A case that sets the fill's second colour, with its reference DXF, would settle it.

Each flag at `+0x24` makes the class supply one field:

| bit | field taken from the class |
| --- | --- |
| `0x08` | line weight |
| `0x10` | pen colour |
| `0x20` | line style |
| `0x40` | fill colour |
| `0x80` | fill pattern |

With the bit clear, the node's own field holds the value. A by-class field also holds a value of
its own, which a reader ignores.

## The class record

A class is a node of type 94, 188 bytes long (all 823 class records of the 186 rosetta sources). Its
attributes sit at fixed offsets:

| offset | type | meaning |
| --- | --- | --- |
| `+0x1a` | u16 | the class's ref number, which nodes name at their `+0x20` |
| `+80` | u8 | class flags: `0x40` in 819 of the 823 rosetta class records, `0xc0` in 4 |
| `+84` | u16 | fill colour |
| `+86` | u16 | pen colour |
| `+90` | i32 | line style |
| `+94` | u16 | line weight, in mils |
| `+96` | i32 | fill pattern |

`+90` is the line style and `+96` the fill pattern. Matched against the application, the class line
style read at `+90` equals what it reports for 12 of 12 and 218 of 218 objects with flag `0x20` on two
documents, and `+96` equals the class fill pattern on 4 of 4 classes measured.

Bit `0x80` of the class flags at `+80` is set on 4 of the 823 rosetta classes, all made by plug-in objects
(`building.space.rect`, `landscape.hardscape.single`, `plugin.combined.13`). The exporter
reads it as forcing the class fill colour (below), not in its fill pattern lookup. vectorworks-dll reads it as a
setting that gives new objects the class's attributes (https://github.com/OpenAEC-Foundation/vectorworks-dll, as of
2026-11-27). **Open:** a pair of cases that differ only in that class setting, each with an object whose own fill bit
is clear, compared with their reference DXFs, would settle it.

A node whose class ref names no class record has no resolvable by-class field; the exporter then
writes the default line weight and a ByLayer colour.

In the rosetta source `resource.class.attributes`, two boxes hold flags `0x38` (weight, pen and line
style by class), own line style 0 and own weight 0, and their classes give pen 1236 and 1237, line
style 2 and -9, weights 50 and 10.

## Line style, line weight and unstroked objects

The line style is an i32:
- `0`: no line. The object has no outline;
- `2`: a solid line;
- negative: a dash style, the negated ref of the style's resource node. In the rosetta sources
  `resource.class.attributes` and `resource.linetype.dashed`, style -9 names ref 9, a type 96 node.
  That node holds a u8 segment count at `+97`, then from `+98` f64 lengths in inches: the pattern length, then
  the end of each segment from the pattern start, dash and gap in turn. Ref 9 holds 4 segments, 0.22, then 0.1,
  0.15, 0.17 and 0.22. The differences, 0.1, 0.05, 0.02 and 0.05 in, are the 2.54, -1.27, 0.508 and -1.27 mm
  elements of the LTYPE that Vectorworks writes for it, `Rosetta-Dash`. The node holds no name: the name table
  gives it by the node's ref. The exporter writes that LTYPE and names it on the object (`decodeDashStyle`,
  `lineTypeOf` in `src/writer2d.zig`).

A line (type 2) with line style 0 draws nothing, and the exporter writes nothing for it. A box,
oval, polygon or polyline (types 3, 4, 5, 21) with line style 0 is a fill without an outline: the
exporter writes its fill and no outline.

A box, oval, polygon or polyline whose line style is not 0 and whose line weight is 0 (its own `+0x54`, or its
class's `+94` under flag `0x08`) has no outline in Vectorworks' DXF either:
- filled (fill pattern not 0): Vectorworks writes the fill alone. In `plugin.combined.10` to `.13`, the outlines of
  9 such objects are absent from Vectorworks' blocks: 10 entities, as one object in `plugin.combined.12`'s `obj-24`
  has an LWPOLYLINE and a LINE. Both export modes write the fill and no outline. When the exporter writes no fill
  for such an object, it keeps the outline;
- unfilled: Vectorworks writes nothing for it. In `building.door.free`, `building.window.free`,
  `building.wall.with_door_window`, `building.wall.with_door_window_plugins` and `plugin.hidden_class`, 7 such
  outlines are absent from Vectorworks' blocks. `--match-vectorworks` writes nothing; the default export keeps the
  outline.

Every public case is inside a plug-in or symbol block; none sits directly on a design layer (`weightless`).

The line weight is in mils. Every weight the application reports on two documents is 0 to 28 mils. On one measured
document some nodes hold larger values at `+0x54` (for example `0x6005`, `0x4000`); their meaning is not known, and
the exporter treats anything above 83 mils (2.11 mm, the heaviest DXF weight) as "default". A weight converts to
1/100 mm as `mils * 2.54`, then to the nearest standard DXF weight.

## Colour indices

Pen and fill colours are u16 indices into two tables:
- **0 to 255**: the palette, the single node of type 80. It is 1,616 bytes in every rosetta source: the header, then
  256 entries of three u16 (red, green, blue, 0 to 65535) from `+80`. Entry 0 is white and 255 black. The exporter
  does not read it. **Open:** vectorworks-dll resolves indices below 256 through the colour table below instead
  (https://github.com/OpenAEC-Foundation/vectorworks-dll, as of 2026-11-27). In all 186 rosetta sources the two give
  the same 16-bit red, green and blue for each of the 256 indices, and no line, box, oval, polygon, arc, text, rounded
  rectangle or polyline uses an index from 1 to 255, so rosetta cannot tell them apart. A case whose objects use such
  an index, with its reference DXF, would settle it;
- **256 and up**: the document colour table, a type 76 node, below. Index 256 (`0x0100`) is white and
  257 (`0x0101`) black in every rosetta source.

### The document colour table

The type 76 node holding the bytes `TDMD` at `+80` and `NDCD` at `+86` is the colour table. One is
in each of the 186 rosetta sources.

From `+96` it holds a directory of 6-byte entries, ended by an entry whose section number is 0:

| bytes | meaning |
| --- | --- |
| u16 | section number |
| [u32](../FORMAT.md#words-these-pages-use) | the section's offset, counted from `+96` |

A section starts with a u16 type and a u32 count, then its data. Sections 2, 3, 4 and 5 hold one f32
per colour index for cyan, magenta, yellow and black, from 0 to 1; the array starts at index 0, and
the count is the table's capacity. In all 186 rosetta sources the directory holds sections 1 to 10,
sections 2 to 5 are type 8 with count 1,250, the capacity of a new document.

An index's RGB, per channel X of C, M, Y:

```
c16 = round(65535 * (1 - X) * (1 - K))
c8  = round(c16 / 257)
```

In `option.pen_fill_colour`, a box with fill 1238 and pen 1236 and a polygon with fill 1240 and pen
1239 give `22bb66`, `12569a`, `4433dd` and `cc1177`, and the reference DXF writes exactly these as true
colours (420 groups 2276198, 1201818, 4469725 and 13373815). The second rounding matters: in
`option.class.fill_texture` the reference DXF writes index 1236 as `008000` (420 group 32768), where truncating
gives `007F00`.

Every export writes an object's pen colour from this table, as group 62 (the nearest index) and group
420, black as `62 7` and white as `62 255`. With `--classes-as-layers`, a class layer takes its class's
pen colour the same way.

## Fill pattern

The fill pattern is an i32 (node `+0x64`, class `+96`):
- `0`: no fill;
- `1`: a solid fill in the fill colour, the background fill colour at `+0x58`. When that colour is black (257, or a
  table colour of RGB `000000`) and the node has neither flag `0x40` nor `0x80`, the exporter fills it black as for
  pattern 2 below: a box as a `SOLID`, a polygon as a `HATCH` and an arc as a pie `HATCH` (`ownFill`,
  `blackForeground`);
- `2`: a solid fill in the foreground fill colour, the u16 at `+0x56`. The 6 such nodes of the rosetta corpus, in
  plug-in objects, hold foreground 257 (black) and background 256 (white), and each reference fills them black: a box
  as a `SOLID` with no outline, a polygon as a `HATCH` under its outline, and an arc as a pie `HATCH` under the arc.
  None is masked. The exporter writes these black fills; a class-held pattern 2 and other foreground colours are not
  measured;
- negative: the negated ref of a fill resource. The resource's type says which kind:
  - type 66, a hatch (below);
  - type 120, a gradient: u16 stop count at `+0x52`, then 24-byte stops from `+0x54`, each an f64
    position, an f64 midpoint, and u16 red, green, blue (0 to 255) and opacity;
  - type 119, an image fill;
  - type 108, a tile: `option.fill.tile_applied` fills a box with one. Rodeo's FORMAT.md also reads 108 as a
    tile (https://github.com/rodeobuild/rodeo, as of 2026-11-27).

A gradient or image fill places itself with a type 121 node that follows the filled node in the
stream: the gradient axis start at `+0x50` and end at `+0x60`, or the image origin at `+0x50` and its
two edge ends at `+0x60` and `+0x70`, each as a (y, x) pair of f64 in millimetres.

In `option.hatch.class_fill`, one box holds own pattern -9 and another flag `0x80` with its class
holding -9 at `+96`; ref 9 is a type 66 node in both cases.

## Hatch definitions

A hatch is a node of type 66. Its ref number is what a fill pattern names (negated).

| offset | type | meaning |
| --- | --- | --- |
| `+0x51` | u8 | bit `0x01`: the levels are in page units |
| `+0x56` | u16 | the level count |
| `+0x58` | 60 bytes each | the levels |

A level is one family of parallel lines: seven f64 in inches, then 4 bytes the exporter does not read.

| level offset | meaning |
| --- | --- |
| `+0`, `+8` | start point, y then x |
| `+16`, `+24` | repeat vector, y then x: the line direction, and the length of one dash period |
| `+32`, `+40` | offset vector, y then x: from one line of the family to the next |
| `+48` | dash factor: the drawn share of each period, 1 for a continuous line |

Line `i` of a family passes through `start + i * offset` along `repeat`. Each period of length
`|repeat|` draws a dash of `dash * |repeat|` from its start.

Lengths in world units are inches; converted to millimetres they are ×25.4. With bit `0x01` of
`+0x51` set, they are page lengths, scaled by the layer scale (the f64 at `+248` of the type 31 layer node):
on a document, a 0.172 in spacing at layer scale 100 matches the 436.9 mm the application draws.

`resource.hatch.placed` holds one hatch, ref 9, of 2 levels in 208 bytes (`0x58 + 2 × 60`).
Its levels are start (0, 0), repeat (y 2.25, x 1.5), dash 1, and start (y 0.5, x 0), repeat
(y 3, x -1.25), dash 0.4. The pattern files of the reference DXFs give the same families: angles 56.3099 and
112.6199 degrees, origin (0, 12.7) mm, and dash 33.02 with gap -49.53 mm (0.4 and 0.6 of 3.25 in).
The 3 hatches in the rosetta sources all have 2 levels.

## Contour holes

A polyline (type 21) whose `+0x2f` low nibble is 2 and whose `+0x1f` bit `0x01` is set is a hole
contour of the filled polyline before it in the stream (skipping type 76 records). It is not an
object of its own: its outline cuts a hole in that fill.

In a symbol definition the exporter writes the outline of each hole after its polyline's outline
(`emitHoleOutlines`). A `WIPEOUT` has one boundary, so the mask of a white polyline with exactly one hole is
written as 2 `WIPEOUT`s: the outline without the hole, cut by a vertical line at 0.50083 of the outline's box width,
right part first (`emitHoleMask`, `hole_mask_cut`). The 0.50083 is a fit to the 3 polygons measured, not a derived
rule. A polyline with more than one hole keeps one `WIPEOUT` over its whole outline.

## Masks (wipeouts)

An object with a white fill hides what lies under it. The exporter writes such an object as a
polygonal `WIPEOUT`: no image definition (group 340 = 0) and a polygonal clip (group 71 = 2), the way
the reference exports encode it. These masks are not images.

The source of a mask is a box, oval, polygon or text (types 3, 4, 5, 10), and in some exports an
arc, polyline or rounded rectangle (types 6, 21, 13). The rosetta references of `planar.circle.asym`
and `planar.rrect.asym` mask a white circle and a white rounded rectangle. The exporter's rule:
- the fill colour, resolved through flag `0x40` or class flag bit `0x80`, is 256 (white), or an index
  whose table RGB is `FFFFFF`;
- the fill pattern (`+0x64`, or class `+96` under flag `0x80`) is not 0;
- a line style test, kept from measurement against reference exports: the line style must be 2 or a
  dash style. It is the own line style at `+0x50`, or the class's at `+90` when node flag `0x80` or
  class bit `0x80` is set; the own line style is then not tested, in walls (type 68) and outside them.
  A text is masked by its text frame with no line style test.

A white solid fill (pattern 1) whose line style, resolved through flag `0x20`, is 0 makes a mask
without an outline.

A white fill whose pattern is a bitmap pattern, 3 to 71, is not masked: the exporter writes it as a solid `HATCH` of
colour 255 under the outline, as the references do (`bitmapPattern`).

## Solid fills the exporter writes as hatches

A box or polygon, or a polyline or arc with fill pattern 1, whose fill colour is neither 256 (white) nor 257 (black)
and that passes the same line style test with value 2, is written as a solid `HATCH` in that colour. The export takes
the colour's RGB from the document colour table. A hatch fill pattern (type 66) on a plug-in object is written as
`LINE` segments clipped to the outline, in the node's pen and line weight.

Sources: `nodeLineStyle`, `unstroked`, `unstrokedLine`, `nodeLineweight`, `dxfLineweight`, `nodePen`, `penIndex`,
`nodeFill`, `foregroundFill`, `foregroundBox`, `foregroundArc`, `emitPieHatch`, `ColourTable`, `findColourTable`, `colourSections`, `tablePen`, `fillResource`, `gradientColours`,
`gradientAxis`, `imageFillFrame`, `maskOutline`, `emitWipeout`, `hatchOutline`, `hatchColour` and `class_def_node`
in `src/writer2d.zig`; `fillPattern`, `solidFill`, `hatchPageUnits`, `hatchLevelCount`, `hatchLevel`, `hatchDef`,
`patternFill` and `holeContour` in `src/complete_export.zig`; `emitPatternHatch` in `src/placement.zig`.
