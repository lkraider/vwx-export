<!-- SPDX-License-Identifier: CC-BY-4.0 -->
# Layers and classes

Every drawn object sits on one layer and belongs to one class. A layer is a node of type 31 that holds its
objects as its children; a class is a node of type 94 that objects name by ref number. This page says what
the two records hold, how an object is placed on a layer, and how links and viewports name layers. The class
attributes that pens and fills take from a class are in pens-colours.md.

## The layer record (type 31)

A layer node opens a child list (nodes.md). Its own fields sit at two kinds of offset: some are fixed, and some
move with the name, which moves with the writer's version (below). Offsets for a current document, whose name
length is at `+674`:

| offset | from the name | type | meaning |
| --- | --- | --- | --- |
| `+0x1a` | | u16 | the layer's ref number; layer links and viewports name the layer by it |
| `+31` | | u8 | bit `0x01`: the layer was active when the document was saved |
| `+216` | | i16 | `-1` on a hidden layer, `0` on a visible one |
| `+248` | | [f64](../FORMAT.md#words-these-pages-use) | the layer scale (below) |
| `+360` | | 12 f64 | the layer view: a row-major 3x3 matrix M, then a translation t in millimetres |
| `+526` | depends on the layout (below) | f64 | the elevation, in millimetres like coordinates (units.md) |
| `+588` (`0x24c`) | name - 86 | u8 | the kind: `1` a design layer, `2` a sheet layer |
| `+674` | name | u32 + UTF-16LE | the name, in the plain string form (nodes.md) |
| after the name | | u32 + UTF-16LE | the sheet title; length 0 when there is none |

The record's size grows with the name: in the [rosetta](https://github.com/lkraider/vwx-rosetta) sources (the public
corpus of Vectorworks test documents) it is 690 to 748 bytes.

### The name moves between versions

The offset of the name's length is not fixed, and it is not ordered by version:

| writer | name length at |
| --- | --- |
| saved for Vectorworks 2026, and by 2027 | `+674` |
| saved for Vectorworks 2025 | `+676` |
| saved for Vectorworks 2022 to 2024 | `+658` |
| VW23 documents (after widening their headers, nodes.md) | `+654` |

The rosetta sources (2027) hold all 594 layer names at `+674`; their copies saved for 2025 hold them at `+676`
(5 of 5), and those saved for 2022, 2023 and 2024 at `+658` (543 of 543). A reader tries the four offsets in
the order `+674`, `+676`, `+658`, `+654` and takes the first at which the length is even, 2 to 128 bytes, and
followed by characters that are not control characters (any other UTF-16 unit, so accented
names read). A wrong offset reads an implausible length (over a million), so exactly one
candidate decodes on every record measured.

The kind byte sits 86 bytes before the name in every version measured. At the fixed `+0x24c` it reads 0 on
the 543 layers of the copies saved for 2022 to 2024 and 31 on the 5 saved for 2025, where 86 bytes before the
name reads 1 or 2 on every one.

The elevation does not keep one distance to the name, so a reader takes its offset from the name's offset:

| name length at | elevation at | evidence |
| --- | --- | --- |
| `+674` | `+526` | the rosetta sources |
| `+676` | `+526` | a record saved for 2025 matches the 2027 record byte for byte up to `+542`; no rosetta copy saved for 2025 has an elevated layer |
| `+658` | `+508` | the copies saved for 2023 hold the same 9 elevations as the sources (1250.5, 975.25, 640.75) there and 0.0 on their other 524 layers; 148 bytes before the name reads a meaningless value |
| `+654` | `+506` | 148 bytes before the name, placed by aligning the VW23 record with the VW20/VW21 one; no elevated VW23 layer exists to check it |

The active flag, the scale and the layer view stay at fixed offsets: in the copies saved for 2022 to 2026 the
scale reads the same values as in the sources, and bit `0x01` at `+31` is set on one layer per document in 150
of 155 of them. On two documents saved by 2024 and 2025 builds, one drawing is byte-equal up to `+508`
and reads the same scale. The hidden flag is measured on 2027 and 2026 documents only.

The layer name is in the layer record only; the name table (below) does not hold it.

### VW20 and VW21

The layer record of a VW20 or VW21 document is 788 bytes (812 after widening). It holds the name as an 8-bit
length and 8-bit characters at `+204` of the widened record (`+204..+268`). Right after that 64-byte name slot,
bytes `+268..+300` match the 32-byte visibility and flags block at `+216..+248` of the 80-byte layout (and at
`body + 172..+204` of a Vectorworks 2008 layer): the i16 at `+268` is `0` on the four VW20/VW21 records measured
(`layerHidden` reads `+268` on every Pascal layer record; inferred from alignment and the public VW21 scale at
`+300`, not verified against a real hidden layer; any value other than `0` and `-1` is treated as visible and
reported in a `layer_visibility_unknown` diagnostic row). Its kind byte maps to `+614`; the four records measured, each the only layer of its
document, hold 1 there, and a sheet value has not been seen. The elevation's place is not known: the exporter
accepts the record only when bytes `+560` to `+575` are all zero, so the elevation is 0 wherever it is. The places
of the scale, the active flag and the view are not read.

## Design and sheet layers

The kind byte is `1` on a design layer (model space) and `2` on a sheet layer (a printed sheet). Any other
value is neither. In the rosetta sources: 581 design layers and 13 sheet layers.

The sheet title after the name was an older test for a sheet. It is not reliable: all 13 rosetta sheet layers
have an empty title.

The active flag is set on one layer of each document: in the 186 rosetta sources, 176 design layers and 10
sheet layers. The exporter reads it at `+31` in every layout.

## Hidden layers

The i16 at `+216` is `-1` on a hidden layer and `0` on a visible one. In the rosetta source
`container.layer.hidden_design` the layer is -1; every other rosetta layer is 0. On one measured document, the 25
layers' states shown by the application match it, and no other byte pair separates the hidden from the shown.
Vectorworks writes no object of a hidden design layer to its own DXF.

## Elevation

The elevation is the z of the layer's plane. A text stores no z of its own; it takes the layer's elevation.
`container.layer.design_elevated` reads 1250.5, and the `ix.spatial` cases 640.75.

## Layer scale

The layer scale is the f64 at `+248`. In the rosetta sources design layers read 50 (574 layers), 1 or 100
(`document.layer_scale.1_1`, `document.layer_scale.1_100`), and every sheet layer reads 1.

Coordinates are not scaled by it: model space is real size. It scales what is sized on paper: hatch spacing in
page units (pens-colours.md), dimension arrowheads, and the page of a sheet layer.

## The layer view

The 12 f64 at `+360` turn the layer out of plan. A reference export that applies the view writes a point p of
the layer at `p M + t`. M the identity with t = 0 is the plan view. In `container.layer.frames_iso`, M is a
right isometric with t = 0, and yet the reference DXF writes the layer's plan.

With `--match-vectorworks` and a sheet layer active at save, the exporter writes a design layer whose M is not the
identity and whose t is not 0 in 3D on layer `0`, at `p M + t`, and writes no plan for it (`turnedView`,
`topPlanLayer`). With a design layer active at save, or without `--match-vectorworks`, each design layer stays on its
own layer in layer coordinates: one measured document saved that way keeps its two turned layers' solids on their
own layer names in its reference.

## Which objects are on a layer

An object is on the layer whose child list holds it: the containment tree (nodes.md), from the layer node down.
An object nested in a group or a plug-in is on the layer above it in the tree. A symbol definition's objects
are written into its block, and each instance of the symbol is placed on the layer that holds it.

The owner field at `+0x26` does not say this. It names a node's direct owner only, so it finds a layer's
direct children and nothing below them. A layer record does not hold its own address: it is found through the
layer's ref number in the reference list (nodes.md), and a layer with ref 0 has no address at all.

A design layer can sit inside another layer, a symbol definition or a plug-in. Such a layer is that object's
own drawing, not a layer of the document. On one measured document 9 design layers are nested so, 5 of them
in a plug-in on a sheet layer. A reader that walks every design layer it finds draws their content a second
time. The rosetta sources hold no nested layer.

Stories are not decoded.

## Viewports (type 122)

A viewport is a node of type 122, a child of its sheet layer. It ends with its layer and class lists:

| offset | type | meaning |
| --- | --- | --- |
| `+0x356` | u16 | the number of layer entries |
| `+0x358` | u16 | the number of class entries |
| `+0x35a` | 8 bytes each | the entries, layers first |

An entry is a u32 ref number, an i16 visibility (`0` shown, `-1` hidden) and a u16 `1`. The lists end the
node: `0x35a + 8 * (layers + classes)` is the node's size in all 7 rosetta viewports. A layer entry's ref is
the `+0x1a` of a type 31 node; a class entry's is that of a type 94 node.

In `annotation.sheet.multiple`, one viewport holds layers 9 and 11 at `0` and `-1`, the other at `-1` and `0`,
and each reference DXF draws the shown layer only. A sheet without a viewport shows no design layer. The class
entries are not read by the exporter.

## Layer links (type 29)

A layer link shows another layer inside the layer that holds it. The u32 at `+0xEC` of the type 29 node is the
ref number of the linked layer. In `container.layer_link.design` and `ix.mech.viewport-crop-annotation-visibility`
it is 9, the ref of the linked design layer.

## The class record (type 94)

A class is a node of type 94, 188 bytes long in every document measured (823 records in the rosetta sources,
702 in their copies saved for 2023). An object names its class by the u16 at `+0x20`, which equals the class
record's ref number at `+0x1a`; 0 there is no class.

| offset | type | meaning |
| --- | --- | --- |
| `+0x1a` | u16 | the class's ref number |
| `+80` to `+99` | | the class attributes (pens-colours.md) |
| `+182` | i16 | the visibility |

### Class names

A class record holds no name. Its name is in the name table, the one node of type 55, under the class's ref
number. The table holds a u32 count at `+88`, one more than its entries, and from `+92` the entries:

```
u32  ref number
u32  byte length
     the name, UTF-16LE, no terminator
```

Runs of zero words can sit between entries; a reader skips them and stops at the count. The table names
classes and symbols. In the rosetta sources class 2 is `None`, the default class. Layers are not in it.

### Class visibility

The i16 at `+182` is the class's visibility in the document:

| value | bytes | meaning |
| --- | --- | --- |
| `0` | `00 00` | visible |
| `-1` | `ff ff` | hidden |
| `255` | `ff 00` | hidden, as Vectorworks 2027 writes it |

`resource.class.visibility` holds 255 for its hidden class; its copy saved for 2023 holds -1 for the same class. In
the rosetta sources 19 classes hold 255, 4 hold -1 (all in cases with plug-in objects), and 800 hold 0; no other value
occurs. Read as a byte, `+182` is 0 for visible and `0xff` for hidden in all three forms. vectorworks-dll reads that
byte and takes 2 as greyed (https://github.com/OpenAEC-Foundation/vectorworks-dll, as of 2026-11-27); no rosetta class
holds 2, so that value is unconfirmed here. Any other value, or a record of another size, leaves the class's
visibility unknown.

This is the document state. A saved view and a viewport each keep their own class visibility, and the value
at `+182` says nothing about them.

### The active class

The u32 at `+0x146` of the first node of type 43 is the ref number of the active class. In the rosetta
sources it is always the ref of a class record.

Sources: `layer_name_offsets`, `findLayerName`, `LayerName`, `layer_kind_before_name`, `layer_active_at`,
`layerZAt`, `layer_active_before_name`, `layer_hidden_at`, `layer_z_before_name`, `layer_scale_at`, `layer_view_at`,
`pascal_layer_name_at`, `pascal_layer_hidden_at`, `pascal_layer_scale_at`, `pascal_layer_kind_at`,
`pascal_layer_zero_run`, `findPascalLayerName`, `pascalLayerUnknownVisibility` and `walkNodes` in
`src/vwx_container.zig`; `DxfLayer` and `addrOf` in `src/writer2d.zig`; `layerNested` and `Tree` in
`src/node_tree.zig`; `turnedView`, `sheetShownLayers`, `Complete.layerLink`, `Complete.unknownLayers`,
`classRecordVisibility`, `classRecordHidden`, `activeClass` and `pageExtent` in `src/complete_export.zig`;
`linkedLayer`, `radialEnds` and `dimensionEnds` in `src/record_attrs.zig`; `NameTable` and `parseNameTable` in
`src/placement.zig`; `decode` in `src/class_visibility.zig`; rosetta measurements on 2026-11-08 (the 186 sources,
and the copies saved for 2022 to 2026 under `files/`).
