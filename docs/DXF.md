<!-- SPDX-License-Identifier: CC-BY-4.0 -->
# The DXF output

What `vwx-export dxf in.vwx out.dxf` writes. Each statement names the function that does it or the case of the
[rosetta corpus](https://github.com/lkraider/vwx-rosetta) (small Vectorworks documents, each with Vectorworks' DXF
export) that shows it. docs/COVERAGE.md measures the output against Vectorworks' own exports, and docs/format
describes the source records.

## The file

- **Dialect:** AC1032, the DXF version of AutoCAD 2018. Every record carries its handle, a unique id (group code
  5), and its owner (group 330), in the order AutoCAD writes them (`HandleGen` in `src/writer2d.zig`).
- **Unit:** the document's own unit. The header stores `unitsPerInch` and a unit name, and `$INSUNITS`, the header
  variable that names the drawing unit, is written from that unit. `vwx-export info` prints the unit name, its
  `unitsPerInch` and the `$INSUNITS` written; for a header with no unit block it prints that the export writes
  millimetres.
  `--unit=mm|cm|m|in|ft` writes in another unit, and `$INSUNITS` follows the coordinates.
- **Extent:** `$EXTMIN` and `$EXTMAX` bound the entities on layers that are on. Entities on the off
  layers below, end markers and worksheet images do not count. As in Vectorworks' own DXF, the plan INSERT of
  a symbol or plug-in that also draws 3D does not count, and its 3D does; when that 3D writes nothing, the
  plan counts. With `--match-vectorworks
  --vw-export=current-layer` and a sheet layer active at save, the extent is that sheet's page
  (`pageExtent` in `src/complete_export.zig`).
- **No entity is invisible:** no entity has group 60 = 1. A viewer shows or hides content by its layer.

## Layers

An entity goes on the layer of its design layer, with these exceptions, in the order `LayerRule.target`
(`src/writer2d.zig`) applies them.

- **Class-derived layers.** When an entity's class is named `<design layer>-X`, compared without case,
  the entity goes on layer `X`.
  - A class `<design layer>-None` does not apply, because `None` is the class of an unclassed object.
  - With `--classes-as-layers`, every entity goes on the layer named by its whole class, `None`
    included. Block content goes on its class layer, and content of class `None` inside a plug-in goes
    on the plug-in's class layer (`LayerRule.blockTarget`; `plugin.combined.01`).
  - A class layer takes its class's pen colour, as Vectorworks writes it (`resource.class.attributes`:
    `Rosetta-Red` and `Rosetta-Blue`). Every other layer is colour 7.
- **Off layers for hidden content.** A design layer with -1 at node `+216` is hidden, and a class can be
  hidden (`src/class_visibility.zig`). Their content goes on layers that are off: the layer table gives
  them a negative colour, so a viewer does not show them.

  | Content | Layer |
  |---|---|
  | visible, plan form | `<layer>` |
  | visible, the 3D form of a symbol or plug-in that draws 2D and 3D | `<layer> (3D)`, off |
  | hidden, plan form | `<layer> (hidden)`, off |
  | hidden, 3D form | `<layer> (3D) (hidden)`, off |
  | hidden, inside a block | `0 (hidden)`, off |

  `<layer>` is the design layer or the class-derived layer that the entity goes on otherwise. The test
  `LayerRule.target: hidden content goes on '<layer> (hidden)', and its 3D on '<layer> (3D) (hidden)'`
  in `src/writer2d.zig` shows the names.
- **The layer table.** It lists every visible design layer, every derived layer in use and the off
  layers in use. A hidden design layer is listed only when an entity of a visible design layer goes on
  it by its class.
- **Frozen class layers.** With `--match-vectorworks --classes-as-layers`, the objects of a hidden
  class go on that class's layer, which is frozen (`LayerRule.frozenLayer`).
- **Names.** A layer name keeps 64 characters. A derived name keeps its suffix, such as ` (hidden)`,
  and shortens the stem (`LayerRule.offLayer`). DXF layer names match without case, so two names that
  differ only in case are one layer.

## Blocks and inserts

- A symbol definition or plug-in object that a placed instance reaches is one BLOCK. Each instance is an
  INSERT with the full 3D transform: position, rotation, scale and extrusion direction.
- A definition that no reached instance places writes no BLOCK and no INSERT. Its objects appear on
  stderr as `unreached` rows with `placements` 0 (see "The report").
- A symbol or plug-in that draws 2D and 3D writes two blocks. The plan block is named `<name> (2D)`, the
  way Vectorworks names it, and a plug-in type takes its number after the suffix, as `Slab (2D)-1`
  (`planBlockName` in `src/record_attrs.zig`). The 3D form goes on the off layer `<layer> (3D)`. When the 3D
  form writes nothing, neither its block nor its INSERT is written, as in Vectorworks' DXF (`plugin.combined.10`).
- A symbol or plug-in that draws 3D only, with no 2D in a hidden class, writes one block, under its plain name,
  as Vectorworks does. A symbol whose 2D is all in hidden classes keeps its plan block.
- Two definitions with the same name get a numeric suffix taken from the definition's address, so the
  name stays the same from run to run (`blockName`).
- Record fields attached to an object are ATTRIBs on its INSERT, closed by a SEQEND. A group whose own
  record comes before its members, in a layer or in a plug-in object, carries it the same way: the
  Marker and WhichOne of each Section-Elevation Marker group (`container.layer.frames_base`).
  With `--match-vectorworks`, `--vw-records=0` writes no ATTRIB.

## Entities

Over the corpus (`tests/rosetta/scoreboard.tsv`, the scoreboard of one verdict per source and reference pair; column
`types`, model space), the default export writes these entity types: 3DFACE, 3DSOLID, ARC, ATTRIB, CIRCLE, DIMENSION,
ELLIPSE, HATCH, IMAGE, INSERT, LINE, LWPOLYLINE, MTEXT, POINT, POLYLINE (with VERTEX and SEQEND), SOLID, SPLINE,
VIEWPORT and WIPEOUT. Inside blocks it also writes MESH.

- **2D geometry.** LINE, ARC, CIRCLE, ELLIPSE, LWPOLYLINE, POLYLINE, SPLINE, POINT and SOLID.
  docs/format/2d-geometry.md describes the source records they come from.
- **Fills.** The rules are in docs/format/pens-colours.md:
  - a white fill is a polygonal WIPEOUT, a mask with no image (`emitWipeout`); a white polyline with one hole is
    masked by 2 WIPEOUTs, one on each side of the hole;
  - a solid colour fill is a solid HATCH (`emitHatch`);
  - a gradient fill is a gradient HATCH (`emitGradientHatch`);
  - an image fill is an IMAGE;
  - a hatch pattern on a plug-in object is LINEs clipped to the outline.

  With `--match-vectorworks`, `--vw-fills=0` writes no WIPEOUT and no HATCH.
- **Line types.** An outline drawn with a dash style takes it as an LTYPE named as the style, its elements in mm,
  and `$LTSCALE` is the layer scale in the drawing unit, as Vectorworks writes both (`resource.linetype.dashed`).
  A dash style taken from the class goes on the class layer with `--classes-as-layers`, and the entity is ByLayer
  (`resource.class.attributes`). A complex line type, with shapes, is drawn as a plain line.
- **Line end markers.** Each arrow or other end marker is a POLYLINE outline and a HATCH fill beside its
  line, left out of the extent (`src/writer2d.zig`).
- **Text.** MTEXT (`src/writer2d.zig`; docs/format/text-attributes.md). A text that a plug-in object
  generates, middle-centre and turned by more than 90 and at most 270 degrees, is written turned by 180
  degrees less, about its centre, so it reads upright, as Vectorworks writes a Section-Elevation Marker's
  number. Text you place yourself keeps its angle, upside down included.
- **Dimensions.** A dimension object is a DIMENSION entity drawn by its own block (`writeDimension` in
  `src/record_attrs.zig`; `annotation.dimension.linear`). Everything in that block, and in its arrow and slash
  marker blocks, is ByBlock (62 0), as Vectorworks writes it, so it takes the dimension's colour.
- **Images.** A bitmap is an IMAGE with its definition. A cropped bitmap carries its clip polygon
  (`emitImage`; `annotation.bitmap.asym`, `annotation.bitmap.rotated_cropped`).
- **Viewports.** Each file has one VIEWPORT. Vectorworks writes one in 527 of the 536 corpus pairs with a
  reference DXF, and 2 or 3 where a sheet layer holds viewports (`annotation.viewport.sheet`).
- **Solids.** docs/format/3d-geometry.md describes the source records.
  - A solid with curved faces (extrudes, CSG bodies, which combine solids by union, subtraction and intersection, and
    NURBS (non-uniform rational B-spline) surfaces untrimmed or trimmed to their full rectangle) is one 3DSOLID with an
    ACIS body, the solid-modelling format AutoCAD reads, on exact spline faces. Its stderr row has the representation
    `spline_solid`.
  - A solid with only planar faces is a 3DSOLID of planar faces.
  - A body the spline writer declines takes a faceted path, and its stderr row gives the reason:
    - a faceted 3DSOLID through the cached facets Vectorworks stores;
    - the cached wire (its edges only);
    - polyface meshes of its B-surface faces, within 0.01 mm of the surface (0.1 mm with `--vw-acis=0`) and
      under a point budget.
  - A NURBS surface on this path is a polyface mesh within the same tolerance. One that needs more grid points than
    its budget to reach it is written at the last grid within the budget, and its stderr `mesh_budget` row gives the
    points written and the deviation they reach.
  - `--no-spline-solids` sends every curved body to the faceted path. `--vw-acis=0` writes each face of
    a faceted solid as a 3DFACE, with three cases for a body with no cached facets. A CSG body whose curved
    faces are not B-surfaces, a solid of planes and spheres (`solid.csg.add`), a CSG body whose B-surface
    faces the B-surface mesher all refuses (`nurbs.loft.closed`, a lofted surface), and a sweep with no
    cached wire whose one curved face is a whole horn torus, a circle turned about an axis that touches it
    (`solid.sweep.circle`), are meshed from their XT body within 0.1 mm and written as 3DFACEs with their loops drawn,
    in place of their edges; the stderr row has the representation `xt_faces` (`src/sab_mesh.zig`). The default export
    keeps the horn torus sweep an exact 3DSOLID. When a face of the second kind does not mesh, the row adds
    `xt faces declined: <reason>` and the body stays an exact 3DSOLID if the spline writer reads it, and else its edges.
    Each edge is sampled until the straight (u, v) segment between two of its points stays within 0.1 mm of the edge on
    every curved face that uses it, so the triangles of a sphere face cut by a plane stay within 0.1 mm of the cut.
- **Meshes.** A mesh object (type 40) is one MESH with its stored vertices and faces in stored order
  (`src/mesh.zig`).

## Modes

| Flag | Effect |
|---|---|
| (none) | Every design layer, symbol and plug-in the walk reaches, hidden content included, on the off layers above. |
| `--match-vectorworks` | Leaves out the content that goes on off layers, as Vectorworks' export does. Their objects get `unreached` rows with the cause `hidden_layer` or `hidden_class`. |
| `--vw-export=all-design` | With `--match-vectorworks`, writes design layers saved hidden as visible DXF layers, without `(hidden)` in the layer name (`exportDxf` in `src/complete_export.zig`). It cannot be combined with `--vw-export=current-layer`. |
| `--omit-hidden-classes` | Leaves out the objects of each class the document saves as hidden. rosetta-check scores the Top/Plan profile `dxf.top-plan` with it. |
| `--hide-class=NAME`, `--hide-class-ref=N` | Leave out the objects of one class, by name or by class number. They repeat, and work with or without `--match-vectorworks`. |
| `--classes-as-layers` | Every entity on the layer named by its class (see Layers). |
| `--no-spline-solids` | Every curved solid faceted. |
| `--vw-<option>=<value>` | One option of the Vectorworks DWG/DXF export dialog, with `--match-vectorworks`. Each option takes the value the export writes. `vwx-export dxf --help` lists them and the other values that work. |
| `--unit=U` | Write in unit U (mm, cm, m, in, ft) instead of the document's own. |

## The report

stdout gets a line that counts what the export wrote: the DXF's path, size and version, `complete` or `partial`,
`layers`; `entities`, the model-space records apart from INSERTs and their VERTEX, SEQEND and ATTRIB records;
`blocks`, the BLOCK records apart from `*Model_Space` and `*Paper_Space`; `inserts`, the model-space INSERTs; and
`solids`, the ACIS solids. The counts are read off the written DXF. Then come:
- `unread`, the records of a Vectorworks 2008 file that the export does not read, and the export is `partial`;
  or `empty` when nothing was written;
- `extents`, the x and y range of the drawing in the DXF's unit;
- `spline solids`, the spline solids written and declined by node type, in the default export (not with
  `--vw-acis=0` or `--no-spline-solids`).

stderr starts with the warnings about the input as plain lines, such as a format version that has not been
measured or a header with no unit block. Then it gets one `vwx-export/1` JSON row for:
- each 3D object the export wrote as an approximation (`fallback`), wrote nothing for (`omitted`) or did
  not reach (`unreached`);
- each 2D graphic node that wrote no DXF entity: its type has no writer, or the writer does not take
  that node (`missing_dxf_mapping`, with the reason in `detail`);
- each diagnostic.

An object row names the place, the source offset, the node type, the reason and a detail. An `unreached`
row names its cause, for example `definition 2774: unplaced_definition`.

Then come the parts rows (`"kind":"parts"`), one for each graphic source node in each scope where the walk
reaches it: a design layer, a sheet layer, a symbol definition, a plug-in, or the block of a group or a
dimension. A parts row gives the source offset, the node type, the scope's offset and kind, and
`emitted_part_count`, the number of entities written for that node there: 0 when nothing is written for it.
Each of those entities carries `VWX_SOURCE` xdata: the source offset, the node type, the node's tree index,
its part number (0 to `emitted_part_count` - 1) and the scope offset (`writeSourceXdata` and `Complete.tagged`
in `src/complete_export.zig`).

A summary row (`"kind":"summary"`) comes last. It counts every outer 3D object as `exact`, `fallback`,
`omitted`, `alternate` or `unreached`, and gives the number of parts rows in `parts_rows`. Its `entities`,
`inserts` and `blocks` fields count what the complete walk (`Complete`) wrote in model space and inside its
blocks, `INSERT`s included, so they differ from the stdout line's model-space counts.
`src/export_report.zig` defines the fields. stderr ends with two `timings` blocks: the export's phases, then the
command's.

```sh
vwx-export dxf in.vwx out.dxf 2> report.jsonl
```
