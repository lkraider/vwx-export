<!-- SPDX-License-Identifier: CC-BY-4.0 -->
# Symbols, plug-ins and walls

A **symbol** is a drawing stored once and placed many times: one **definition** (type 16) holds the drawing, and
each **instance** (type 15) names it and places it with a transform. A **plug-in object** (type 86) is a parametric
object: it holds its parameters as a record and the drawing the application generated from them, in its own frame.
A **wall** (type 68) holds its plan as ready-made 2D children. The exporter writes each definition and each plug-in
as a DXF block and each placement as an `INSERT`. This page gives the layouts, how an instance finds its definition,
how the transforms apply, and which of the stored copies of a drawing is drawn.

Offsets are from the node's start, for the 80-byte header (nodes.md). Unless a row says otherwise, points are
[f64 LE](../FORMAT.md#words-these-pages-use) `(y, x)` in millimetres (nodes.md, units.md). Records, record formats and
the name table are in text-attributes.md.

## Definitions (type 16)

A definition is 372 bytes in all 29 of the [rosetta](https://github.com/lkraider/vwx-rosetta) sources (the public corpus
of Vectorworks test documents). It opens a child list (nodes.md, "The tree"): its drawing is its subtree, in the
definition's own frame, whose origin is the insertion point. A definition holds no transform of its own.

A definition holds no name either. Its name is the name-table entry under its own ref number at `+0x1a`
(text-attributes.md, "The name table"); all 29 rosetta definitions have one. A name can end in spaces, and the
spaces are part of it (`blockName` keeps their count). No stored name carries a `(2D)` or `(3D)` suffix: those are
added on export (below).

Definitions sit wherever the document keeps its resources, not on a layer, so walking the layers does not reach
them. A definition is reached through its instances, and an instance can sit inside another definition or inside
a plug-in. A definition placed only from inside another definition is a block too: in the rosetta sources 3
definitions are placed that way only (`container.symbol.nested`, `container.symbol.nested_3d`,
`ix.mech.nested-reflected-elevated-hidden`), and 18 only from layers. A reader collects definitions from the
instances it finds inside blocks as well as on layers, and must guard against a definition that places itself
through a chain of instances: the exporter finds such chains and drops the `INSERT` that closes one
(`treeClassify`, `insertCloses`).

## Instances (type 15)

An instance is 280 bytes (430 of 430 in the rosetta sources):

| offset | type | meaning |
| --- | --- | --- |
| `+50` | u16 | plane-frame index, when `+53` is 0x80 (2d-geometry.md, "Plane frames") |
| `+142` | u32 | the definition's ref number |
| `+150` | 9 × f64 | the matrix M, row-major |
| `+222` | 3 × f64 | the translation t, **(x, y, z)**, x first, in millimetres |
| `+254` | u16 | scale type: 1 none, 2 symmetric, 3 asymmetric |
| `+256` | 3 × f64 | the x, y and z scale factors |

Unlike points, the translation is stored x first: in `building.wall.with_door_window` both instances' first value
runs along the wall's x extent and the second inside its y extent.

### Finding the definition

The u32 at `+142` is a ref number. Two routes resolve it, and they agree on all 430 rosetta instances:
- the node whose own ref at `+0x1a` equals it (`instanceTarget`);
- the reference list, the one type 33 node, which holds the address of ref r as a u64 at `+84 + 12r`; the
  definition is the type 16 node at that address (`symbolDefAddr`).

All 430 resolve to a type 16 node. The value is not an index from 0: ref 0 names nothing (nodes.md, "Owners and
refs").

### The transform

Row i of M is the image of local axis i. A local point p, as a row vector (x, y, z), lands at

```
world = p M + t        (the same as Mᵀ p + t with p as a column)
```

so `world = t + x·row0 + y·row1 + z·row2` (`placementOf`, `decomposeFull`). The matrix is applied transposed
relative to the usual column convention: a reader that computes `M p` turns every rotated instance the wrong way.
In the rosetta reference DXFs the DXF rotation is `atan2(m1, m0)`, from row 0, on 4 of 4 rotated layer-level instances
(`container.symbol.def_instance` 23.5°, `ix.mech.repeated-shared-distinct-metadata` 41.25° and 197.5°,
`entertainment.lighting_device.single` 212.5°); the column reading gives the opposite angle on all 4.

A negative determinant of the plan 2×2 is a mirror (2 rosetta instances, in `container.symbol.mirror_3d` and
`ix.mech.nested-reflected-elevated-hidden`). The exporter writes it as a negative y scale. In the rosetta sources
153 instances are rotated, and all 430 keep plan: entries m2, m5, m6 and m7 are 0 and m8 is not (`keepsPlan`). A
tilted instance, whose matrix moves z into the plan, occurs in other documents and is written with an extrusion
direction (`decomposeFull`, `writeInsertFull`); a matrix with a sheared or near-zero axis has no `INSERT` form and is
declined.

**Scale.** The scale is stored beside the matrix, not in it. With scale type 2 or 3, row i of M is multiplied by
factor i before use, so the scale acts in the definition's frame (`instanceScale`, `instancePlacement`). A factor
that is not finite and above 0 leaves the matrix as stored. Every rosetta instance has type 1; on one
document instances store type 2 or 3 with factors of 0.7.

**Plane frame.** An instance whose `+53` is 0x80 stores M and t in that plane: the world transform is M·F and
Fᵀt + f for the frame's matrix F and translation f (`symbolPlacement`, `framePlacement`).

**Nesting.** An instance inside a definition is in that definition's frame; the transforms compose, inner first.
An instance inside a plug-in is in the plug-in's frame (below): 409 of the 430 rosetta instances sit in plug-ins.

## Hybrid symbols: 2D and 3D

A definition can hold 2D nodes, 3D nodes, or both. The exporter classifies it from its drawn list: its children,
entering every group except component groups (below), where an instance adds its definition's kind and a plug-in its
own (`treeClassify`):
- 2D: types 2, 3, 4, 5, 6, 8, 10, 13, 14, 17, 21, 22;
- 3D: types 24, 25, 34, 38, 40, 84, 95, 111, 113.

Of the 29 rosetta definitions, 12 hold 2D only, 5 3D only, 7 both and 5 neither of their own. A definition that
draws 3D only (`definitionDraws3dOnly`, by its own nodes or through instances alone) appears in a plan all the same: the
application draws its top projection there (3d-geometry.md).

A hybrid's two parts share one definition. Nothing in the file splits them into a plan block and a 3D block, and no
stored name holds a suffix. The application's own DXF export does split them, and the exporter follows it:
- the plan block of a definition or plug-in that holds 3D is named `<name> (2D)` (`planBlockName`). "Holds 3D"
  counts 3D of a hidden class too: the reference DXFs of `container.symbol.hybrid_hidden_2d` and
  `ix.mech.hybrid-2d-3d-class-override` use the suffix; `container.symbol.def_instance` writes `Rosetta-Sym-A (2D)`;
- the 3D block of an object that draws both 2D and 3D is named `<name> (3D)` (`hybridName`); one that draws 3D only
  keeps its plain name, as `Rosetta-Sym-3D` in `container.symbol.mirror_3d`. The `(3D)` symbol blocks are seen in
  the reference DXF of one measured document only;
- the trailing spaces of the name stay before the suffix, and a repeated name takes `-1`, `-2` after it.

## Groups inside definitions

A group (type 11) has no name: 639 of the 860 rosetta groups have ref 0, and the name table holds none. The
exporter writes a drawn group as an anonymous block named `Group`, `Group-1` and on, as the application's export
does, numbered across the document (`groupPlaceholder`, `assignGroupNames`). A group on a layer takes its place where
its content ends in the stream. A group in a symbol definition takes its place where the symbol is first placed
outside definitions (`firstUse`), and the groups of one definition follow the order their content ends.

A **component group** is a group whose `+0x2f` low nibble is 2 (nodes.md, "The header"). It is not drawing of its
own: it holds an alternative representation, such as a wrapped copy of the 2D drawing or another view. Every one
of the 29 rosetta definitions holds exactly one, each with a 156-byte type 76 child tagged `TDMD` at `+80` and `paws`
at `+86`; on four documents the nibble and that child agree on 413 of 413 groups under definitions. The
nibble is also 2 on many nodes of other types, so a reader tests it on groups only (`componentGroup`).

A group directly under a definition is drawn as its own block, placed at the origin, when it holds a 2D node, or an
instance or plug-in that draws 2D; a component group, or a group that holds 3D only, is not (`drawnDefinitionGroup`).
With `--match-vectorworks`, a 2D node on a working plane (byte `+53` 0x80) counts as 3D there: the application draws
it with the symbol's 3D part, in its own plane, so a group whose 2D nodes all lie on working planes is not drawn in
the plan block.

## Plug-in objects (type 86)

A plug-in is 433 bytes in all 404 rosetta plug-ins. It opens a child list, and its children are its generated
drawing and its data, in its own frame.

| offset | type | meaning |
| --- | --- | --- |
| `+104` | 4 × f64 | header box (2d-geometry.md), in the frame of the plug-in's parent |
| `+240` | 9 × f64 | the matrix M, row-major, as at `+150` of an instance |
| `+312` | 3 × f64 | the translation t, (x, y, z), as at `+222` of an instance |

The placement is the instance's, 90 bytes later, and applies the same way: a child point p lands at `p M + t`
(`placementOf`, `writePluginInsert`). All 404 rosetta plug-ins store a matrix of unit rows, 402 of them the
identity; 17 store t = 0. A plug-in inside another plug-in is placed in its parent's frame. Bytes `+142` and `+222`
are not a definition ref and a translation here: read as an instance, `+222` gives NaN on other documents.

### What one contains

- **The parameter record.** Its first record child whose format is a parameter format, a type 47 node with `+88`
  nonzero (text-attributes.md, "Record formats"). Every rosetta plug-in has one. The format's name is the plug-in's
  type, such as `Callout`.
- **The drawing.** 2D nodes, 3D bodies, symbol instances and nested plug-ins, as direct children and inside groups.
- **Data groups.** Component groups (nibble 2), and groups with an 84-byte type 76 child tagged `gtap` or `gorp`.
  The application draws no text of such a group (text-attributes.md, "The drawn-text rule").

### The drawing stored twice

A plug-in can store its drawing more than once: as direct children, and again inside one or more groups. Of the
404 rosetta plug-ins, 151 hold 2D geometry or instances only directly, 87 only in groups, 33 both, and 133 neither;
in 6 of the 33 a grouped node repeats a direct node byte for byte. On larger documents the repeats run to hundreds
per document, and a door hosted in a wall can keep its drawing in groups only. So neither copy alone is the
drawing. The exporter walks the direct children first, then every group, and writes a node only when no earlier
node of the plug-in has the same **plug-in key** (`emitPluginDefinition`):

- `pluginKey`: the node type and its geometry bytes, `+104` to the end for types 2, 3, 5 and 21; for an instance,
  `+142` to `+238` (the ref, the matrix and the x and y of the translation, leaving out z) and the scale at `+254`
  to `+280`. Other types have no key and are always written;
- `pluginNestedKey`, for a nested plug-in: its header box, `+240` to `+328` (matrix, x and y), and the sum of the
  keys of the nodes under it. Two nested plug-ins that differ only in ref and owner are one.

The exporter leaves out data groups. In every mode it also leaves out the groups of a plug-in that holds another
plug-in as a direct child: the application writes the inner plug-in and none of the groups (`holdsPlugin`; rosetta
`building.site_model.points`).

### Block names

A plug-in's block takes, in order (`blockName`, `typeNameBlock`, `pluginTypeName`):
1. the name-table entry under the plug-in's own ref at `+0x1a`, when the object is named: 401 of the 404 rosetta
   plug-ins are, and the reference DXFs' blocks carry those names (`callout-a` in `annotation.callout.single`, `door-a`
   in `building.door.free`);
2. else the name of its parameter format. For a few types the application's export uses another name, and the
   exporter keeps a short table of them (`Site Model Opacity Container` in `building.site_model.points`);
3. else `VW_BLOCK_<address>`, which is the exporter's, not the file's.

## Walls (type 68)

A wall opens a child list, and its plan is its children: the exporter reads the wall's children, not a geometry of the
wall node itself. A wall in the rosetta sources (9 walls) holds, in this order: a group of lines, a type 69 node, an
empty group, the wall's polygons, a CSG tree (type 84, the 3D body in constructive solid geometry), a two-vertex
polyline, direct lines, and last a group that wraps a group of lines.

- **The centreline.** The two-vertex type 21 directly under the wall, one per rosetta wall. The application does not
  draw it (2d-geometry.md).
- **The outline.** A type 5 or 21 directly in the wall with bit 0x02 of byte `+0x63` set is the wall's whole
  outline; each component polygon has `+0x63` = 1, the outline 6 (`wallOutline`). Every rosetta wall but the
  curtain wall holds an outline and one polygon per component; the two walls with a door and a window hold two of
  each.
- **The line wrapper.** A group directly in the wall that holds a group wraps the wall's line representation; the
  reference DXFs place it as one `INSERT` (`wallLineWrapper`).
- **Group products.** Some walls also hold a group of polygons (type 5) directly in the wall: the wall's 2D
  products, which the application's export keeps as anonymous blocks (`wallHasGroupProducts`). Such a wall stores
  its polygons and face lines twice, inline and in the product groups, and the exporter skips the inline repeat
  and lines on the centreline (`wallInlineRepeat`). None of the rosetta walls has them; on one measured document
  every wall does. A wall can also store a component twice inline: an outline copy, marked by `wallOutline`, which
  draws nothing, and then a fill copy. The outline copy does not make the fill copy a repeat, so the fill copy is
  written.
- **Component fills.** A white component's fill is a `WIPEOUT` under fill pattern 1, a `SOLID` of colour 255 for a
  4-corner polygon with a pattern fill, and a solid `HATCH` of colour 255 for another outline with a bitmap pattern
  (3 to 71) (`wallComponent`, `wallPatternSolid`, `wallPatternHatch`). A filled polygon in a group of the wall takes
  the same rule; one with no fill keeps the rules of the group's block.
- **Under a wall.** A node is in a wall when a type 68 is among its ancestors in the tree (`underWall`).

**Doors and windows.** A door or window placed in a wall is a direct child of the wall: an instance in
`building.wall.with_door_window`, a plug-in in `building.wall.with_door_window_plugins`, two each. The wall adds no
frame: their translations are in the layer's coordinates, inside the wall's header box.

Sources: `instanceTarget`, `keepsPlan`, `treeClassify`, `insertCloses`, `definitionThreeDOnly`,
`definitionDraws3dOnly`, `componentGroup`, `topViewGroup`, `pluginDataGroup`, `emitPluginDefinition`, `pluginKey`,
`pluginNestedKey`, `holdsPlugin`, `Complete.hybridName`, `groupPlaceholder`, `firstUse` and `assignGroupNames` in
`src/complete_export.zig`;
`symbolDefAddr`, `placementOf`, `instanceScale`, `instancePlacement`, `symbolPlacement`, `framePlacement`,
`decomposeFull` and `planBlockKeepsName` in `src/placement.zig`; `findRefList` in `src/vwx_container.zig`;
`writeInsertFull`, `writePluginInsert`, `blockName`, `typeNameBlock`, `pluginTypeName`, `planBlockName` and
`threeDName` in `src/record_attrs.zig`; `drawnDefinitionGroup`, `underWall`, `wallHasGroupProducts`,
`wallLineWrapper`, `wallOutline`, `wallInlineRepeat`, `wallComponent`, `wallPatternSolid` and `wallPatternHatch` in
`src/node_tree.zig`;
rosetta measurements on 2026-11-08 (the 186 sources and their reference DXF files).
