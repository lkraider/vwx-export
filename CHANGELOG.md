# Changelog

All notable changes to vwx-export are listed here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow
[Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.4.0] - 2026-12-09

### Added

- The stderr report of `vwx-export dxf` writes an `unreached` `graphic` row (`"node_type":14`) for each image node
  (type 14) on an exported layer or in an exported container that no walk reaches, with the same
  `<place> <offset>: <cause>` detail as an `unreached` 3D object (`src/complete_export.zig`, `src/export_report.zig`).
- `vwx-export dxf --match-vectorworks --vw-export=all-design` writes design layers saved hidden as visible DXF layers,
  without `(hidden)` in the layer name (`src/complete_export.zig`). `--match-vectorworks` alone keeps the default
  `--vw-export=visible-design` and leaves saved-hidden design layers out. Passing both `--vw-export=current-layer` and
  `--vw-export=all-design` prints a usage error naming both values and exits 1.
- The stderr report of `vwx-export dxf` names a 2D object written in a reduced form with an `approximated_2d`
  diagnostic, and the summary counts them. Its first form is `curve_as_corners`: a polyline with bezier or cubic
  vertices that no SPLINE form takes, drawn with each vertex as a corner (`src/export_report.zig`). The diagnostic
  changes no DXF output.

### Changed

- `vwx-export --help` prints a 22-line usage on stdout and exits 0: one line per command and a pointer to
  `vwx-export <command> --help` (`src/main.zig`). `vwx-export <command> --help` prints that command's arguments,
  options, output and exit status on stdout; `vwx-export dxf --help` holds the `dxf` options, the `--vw-<option>`
  values and `--spline-solids`. A usage error prints its error line and the 22-line usage on stderr and exits 1.

- Every command reads its flags before, between or after the paths (`commandArgs`, `src/main.zig`): `vwx-export dxf
  --match-vectorworks in.vwx out.dxf` writes the same DXF as `vwx-export dxf in.vwx out.dxf --match-vectorworks`. An
  argument that starts with `-` is a flag and never takes a path's place, and the flags are checked before the input
  is opened: `vwx-export dxf -o out.dxf in.vwx` and `vwx-export dxf in.vwx -o out.dxf` fail on `-o` and write nothing,
  `vwx-export dxf --unit mm in.vwx out.dxf` names `--unit` and its values, and `vwx-export media in.vwx -o` reports
  the missing output directory. After `--` every argument is a path, so a file whose name starts with `-` is named as
  `vwx-export dxf -- -plan.vwx out.dxf`. `--help` anywhere among a command's flags prints that command's help. The
  exports with the flags in any position are byte-identical.

- `vwx-export dxf` writes the white, class-filled polygons of a wall as Vectorworks does when the wall holds a group of
  polygons (`src/node_tree.zig`, `src/complete_export.zig`). A wall stores each component polygon twice: an outline
  copy, which draws nothing, and a fill copy. In such a wall (the group holds, for example, the door gaps of its
  openings), the fill copy is written, and a white pattern fill gives a `SOLID` of colour 255. A polygon in a group of a
  wall takes the wall's fill rule, as the wall's own components do: a `WIPEOUT`, a `SOLID` of colour 255 or a white
  `HATCH`. A polygon in such a group with no fill keeps the rules of the group's block. Of the exports of the rosetta
  files, the public files and the other test documents in default, `--match-vectorworks` and `--vw-acis=0`, those of 1
  floor plan change, in all 3 modes: 3 `SOLID`s of colour 255 are added in model space, and 2 `HATCH`es of a group block
  become 2 `SOLID`s of colour 255. The other test documents are not part of this repository. In its
  `--match-vectorworks --omit-hidden-classes` export, the scope of its Vectorworks reference, the 87 model-space
  `SOLID`s of colour 255 and the 2 `SOLID`s of that group block match the reference's count and corners. The rosetta
  boards don't change.
- `vwx-export dxf` streams the empty-`(3D)`-block filter in a single pass over the entity and block buffers and
  releases each section buffer (`HEADER`/`TABLES`, `BLOCKS` and `ENTITIES`) as soon as it is written to the output DXF
  (`src/complete_export.zig`). On the largest test document, peak memory (`cgroup` peak / `VmHWM`) goes from
  `2,181 -> 1,590 MiB` / `2,230 -> 1,946 MiB` in default mode, `2,971 -> 2,005 MiB` / `2,820 -> 2,355 MiB` with
  `--vw-acis=0`, and `1,698 -> 1,410 MiB` / `1,880 -> 1,758 MiB` with `--match-vectorworks`. None of the exports of the
  rosetta files, the public files or the other test documents in default, `--match-vectorworks` and `--vw-acis=0`
  changes a byte, and the rosetta boards don't change.
- `vwx-export dxf --match-vectorworks` writes the 2D of a group's block at the elevation of the design layer that holds
  the group through groups only, as Vectorworks does: its lines, polylines, WIPEOUTs, HATCHes and SOLIDs take the
  layer's z, and the group's INSERT stays at z 0 (`src/complete_export.zig`, `src/placement.zig`). A group in a wall, a
  roof face, a symbol definition or a plug-in keeps z 0, and so does an object on a working plane. The default and
  `--vw-acis=0` exports don't change. Of the exports of the rosetta files, the public files and the other test documents
  in default, `--match-vectorworks` and `--vw-acis=0`, 1 changes, in z alone: the `--match-vectorworks` export of a 3D
  model, where 15 WIPEOUTs and 15 POLYLINEs in group blocks move from z 0 to the layer elevation. In its
  `--match-vectorworks --vw-export=all-design` export, the scope of its Vectorworks reference, 185 entities in 4 group
  blocks move to the reference's z, so that 227 carry it, and none moves away from it. The other Vectorworks references
  hold no group entity whose z changes. The rosetta boards don't change.
- `vwx-export dxf --match-vectorworks` writes no block for a group in a symbol definition whose 2D objects all lie on
  working planes, and no `INSERT` of it in the symbol's 2D block, as in Vectorworks' DXF: Vectorworks draws such
  objects with the symbol's 3D part (`src/node_tree.zig`). The default and `--vw-acis=0` exports, which write a symbol
  as one block, keep the group. Of the exports of the rosetta files, the public files and the other test documents in
  default, `--match-vectorworks` and `--vw-acis=0`, 2 change: the `--match-vectorworks` exports of two versions of
  one measured document. Each writes one block fewer, with its WIPEOUT, its POLYLINE (4 vertices) and 2 LINEs, and one
  INSERT fewer; the Vectorworks reference of that document has no such group. The rosetta boards don't change.
- `vwx-export dxf` writes the outline of each polygon (type 21) that a polygon in a symbol definition owns, its hole,
  right after the owning polygon's outline, in every mode (`src/complete_export.zig`). The symbol walk follows owner
  addresses from the definition, and a hole's owner is its polygon, through the address the polygon's records carry;
  group blocks follow the stream and write such holes in place. A polygon written as a SPLINE or as a rounded rectangle
  writes no hole outline; no such case is measured. Of the exports of the rosetta files, the public files and the
  other test documents in default, `--match-vectorworks` and `--vw-acis=0`, 2 change by this: a 3D model in default
  and `--vw-acis=0`, where one symbol block gains 1 LWPOLYLINE. In its `--match-vectorworks --vw-export=all-design`
  export, the scope of its Vectorworks reference, the symbol's 8 placements put that outline at 8 places, each equal to
  an outline of the reference.
- `vwx-export dxf` writes the mask of a white-filled polygon (type 21) that owns exactly one hole as 2 WIPEOUTs, the
  right and then the left part of the outline without the hole, split by a vertical line at 50.083% of the outline's box
  width (`src/placement.zig`). A WIPEOUT has one boundary, so one WIPEOUT over the outline would cover the hole. The
  50.083% is a fit to the 3 such polygons measured in one Vectorworks reference (cuts at 50.0825%, 50.0825% and 50.0834%
  of the width), not a derived rule. A polygon with more than one hole, a hole the line does not cross, a hole that
  reaches outside the outline, or a hole whose outline does not read keeps one WIPEOUT over the whole outline; none of
  these is measured. A non-white fill writes its HATCH whether or not it has a hole. Of the exports of the rosetta
  files, the public files and the other test documents in default, `--match-vectorworks` and `--vw-acis=0`, 6 change,
  all in default and `--vw-acis=0`:
  - the 3D model: 3 polygons, 1 more WIPEOUT each. In its `--match-vectorworks --vw-export=all-design` export,
    all 28 placed halves equal a WIPEOUT of the Vectorworks reference in world space, and the reference has no WIPEOUT
    over a whole outline of these polygons;
  - a large commercial plan, in its original and in the Vectorworks 2027 conversion its references were made
    from: 2 polygons in 2 group blocks, 1 more WIPEOUT each. These splits are not measured: none of the plan's 5
    Vectorworks exports has a WIPEOUT at the place of these polygons, split or whole, and its `--match-vectorworks
    --vw-export=all-design` export does not change.
- `vwx-export dxf` numbers a group block in a symbol definition (`Group`, `Group-1`, ...) where the symbol is first
  placed outside a definition, as Vectorworks does, and a layer group where it ends (`src/complete_export.zig`).
  Group blocks change name only; their content is unchanged. Of the exports of the rosetta files, the public files and
  the other test documents in default, `--match-vectorworks` and `--vw-acis=0`, 15 change in group names alone: one
  rosetta file and four test documents, in all three modes. Against the Vectorworks references
  (`--match-vectorworks`), group names equal to Vectorworks':
  - the rosetta wall with a door and a window: every placed block carries Vectorworks' name, and its match board row
    reads `same-reordered`;
  - a 3D model: 51 of the 51 groups that pair by content;
  - a floor plan: 297 of the 297 groups that pair by content, 10 of them by this change;
  - a second floor plan: 69 of 69 (no group there lies in a symbol definition, so these names do not change);
  - a large commercial plan: 638 of the 1,103 groups that pair by content, 382 of them by this change;
  - two other references write no group block.
- `vwx-export dxf` leaves out a group directly in a plug-in that holds another plug-in in the default and
  `--vw-acis=0` exports, as `--match-vectorworks` does: Vectorworks writes the inner plug-in and none of the groups
  (`src/complete_export.zig`). Of the exports of the rosetta files, the public files and the other test documents in
  default, `--match-vectorworks` and `--vw-acis=0`, 8 change: 4 default and 4 `--vw-acis=0`; `--match-vectorworks`
  exports and the rosetta boards don't change. In each of two copies of a large document, a default export
  writes 24 fewer 3DFACE, 3 fewer 3DSOLID, 4 fewer INSERT and 17 fewer POLYLINE, and a `--vw-acis=0` export 399 fewer
  3DFACE, 4 fewer INSERT and 17 fewer POLYLINE. Compared with Vectorworks' export of that document: the 3D site model
  block holds the 2 polylines Vectorworks writes, 4 symbol 3D blocks hold the 1 insert Vectorworks writes, 2 terrain
  snapshot blocks and 4 image prop blocks that Vectorworks doesn't write are gone, and 4 image prop blocks remain, as
  many as Vectorworks writes, numbered as Vectorworks numbers them; their faces differ from Vectorworks' with or
  without this change. No block whose content
  equals a block of Vectorworks' export is lost. In the rosetta `building.site_model.points` file and its source, the
  3D site model block loses its 3DSOLID (default) or 6 3DFACE (`--vw-acis=0`); the Vectorworks reference writes no
  such block.
- `vwx-export dxf` keeps the trailing spaces of a symbol's name in the names of its plan block (` (2D)`) and its 3D
  block (` (3D)`), as Vectorworks names both (`src/record_attrs.zig`). No block name ends in a space. On a large
  document, the 8 symbol plan blocks whose names end in spaces carry Vectorworks' names, in the default and
  `--match-vectorworks --vw-export=all-design` exports. An ODA audit of the latter keeps all 8 names. Of the exports of
  the rosetta files, the public files and the other test documents in default, `--match-vectorworks` and `--vw-acis=0`,
  6 change, by block names alone: that document's 8 names and 1 name in each of two copies of a plan, in default and
  `--vw-acis=0`. No other block name changes, no two blocks share a name, and the rosetta boards don't change.
- `vwx-export dxf` names the block of a plug-in that has no name of its own after its type in the default export,
  as `--match-vectorworks` does: the name of its parameter format, or the name Vectorworks uses for a few types
  (`Site Model Opacity Container`), with `-1`, `-2` and on for a repeated name, and ` (2D)` or ` (3D)` after it by the
  plan block name rule (`src/complete_export.zig`). A plug-in with no readable parameter format keeps
  `VW_BLOCK_<address>`. Of the exports of the rosetta files, the public files and the other test documents, 14 default
  exports change, by block names alone: 1,220 blocks take a type name, 1,099 of them with a number, and 21 keep
  `VW_BLOCK_<address>`; the same 14 change under `--vw-acis=0`. No other block name changes, and no two blocks share
  a name. `--match-vectorworks` exports don't change, and the rosetta boards don't change. In
  `building.site_model.points` and `building.space.rect` the new names are the ones Vectorworks writes (`Site Model
  Opacity Container`, `Data Tag`).
- `vwx-export dxf` fills an object of fill pattern 1 whose background colour is black, as Vectorworks does
  (`src/writer2d.zig`). Pattern 1 fills in the background colour, as pattern 2 fills in the foreground colour. The
  rosetta references fill every black or coloured pattern-1 object that they draw, 6 of 6. In a sheet's title-block
  `Group` block on a plan, a black box of pattern 1 is a `SOLID` (ACI 7) in the all-content and visible-only
  `--match-vectorworks --vw-export=current-layer` exports, as Vectorworks writes it: +1 `SOLID`, -1 `POLYLINE` in each.
  That block holds the same entities as Vectorworks'. In the default and `--vw-acis=0` exports of the same plan, 16
  black polygons of pattern 1 are solid `HATCH`es (+16 `HATCH` in each). These follow from the same rule; there is no
  Vectorworks export of them to compare. A curved polyline of pattern 1 in a plug-in block of plugin.combined.10 gets no
  `HATCH` where Vectorworks writes a black one: it is written as an open `SPLINE` (flag 8) where Vectorworks writes a
  closed, periodic one (flag 11), and an open curve gets no fill. No other export of the rosetta files, the public files
  or the other test documents changes, no `HATCH` or `SOLID` is lost, and the rosetta boards don't change.
- `vwx-export dxf` writes a node in a block whose fill names a gradient resource (type 120) as a gradient `HATCH` in the
  block, as for such a node on a layer: in symbol and group blocks and in plug-in blocks (`src/placement.zig`,
  `src/complete_export.zig`). A node whose gradient colours, axis or outline do not read gets no gradient `HATCH`: it
  takes the plain fill or mask that applies to it, or none, and keeps its outline. In a plug-in, such a node is written
  with the plug-in's other fills, in stream order, and gets no white `WIPEOUT`. In a sheet's title-block `Group` block
  on a plan, the gradient box is a `HATCH` with Vectorworks' gradient (`CYLINDER`, 2 colours) and boundary to
  the third decimal, in the all-content and visible-only `--match-vectorworks --vw-export=current-layer` exports, the 2
  where Vectorworks writes it. The box has no line weight, so its outline `POLYLINE` goes, as Vectorworks writes no
  outline: +1 `HATCH`, -1 `POLYLINE` in each of those 2 exports. The `HATCH` is on the plug-in's class layer where
  Vectorworks writes it on `'None'`, the known difference of the 2 title-block boxes of class `'None'` in the
  class-layer entry below. No default, `--match-vectorworks` or `--vw-acis=0` export of the rosetta files, the public
  files or the other test documents changes, and the rosetta boards don't change. Across the 5 test documents with
  Vectorworks exports, in 4 profiles and 2 modes, no other block entity moves and no `WIPEOUT` is lost.
- `vwx-export dxf` writes no HATCH for a filled object whose fill pattern is 0, no fill (`src/writer2d.zig`). The
  pattern is the object's own, or its class's when the class gives the fill. On a plan, a closed curve in a
  symbol group of pattern 0 is its SPLINE alone in the `--match-vectorworks --vw-export=all-design` export, as
  Vectorworks writes it, and the curve beside it, of pattern 1, keeps its HATCH. Of the exports of the rosetta files,
  the public files and the other test documents in default, `--match-vectorworks` and `--vw-acis=0`, 6 change, each by 1
  HATCH, on 3 test documents in default and `--vw-acis=0`: that curve, and one polygon of pattern 0 in two versions
  of another plan. No `--match-vectorworks` export changes; the curve's plan changes with `--vw-export=all-design`.
- `vwx-export dxf --match-vectorworks` leaves out the 2D of a component group of a plug-in (a group whose low nibble at
  +0x2f is 2), as for a `gtap` or `gorp` group (`src/complete_export.zig`). On a plan, a section-elevation line
  holds two such groups with 20 2D objects; its block loses 22 entities (6 ARC, 2 CIRCLE, 10 LINE, 2 SOLID, 2 WIPEOUT)
  and holds the same entities as Vectorworks' design-layer and top-plan exports. Of the exports of the rosetta files,
  the public files and the other test documents in three modes, 2 change, that plan saved in two versions, in
  `--match-vectorworks`, by those 22 entities and nothing else; the POINT count stays 18. The rosetta boards don't
  change. Only this one plug-in type holds a component group whose 2D reaches the match export in the files measured, so
  the effect on other plug-in types is not measured.
- `vwx-export dxf` writes an image (type 14) that lies in a plane frame as an IMAGE (`src/unsupported_nodes.zig`). The
  image is placed in its frame and projected to the plan, at z 0: on a plan, three IMAGEs, one in a vertical
  frame and two in level frames, match Vectorworks' insertion, pixel vectors, size and clip to the printed digit, on the
  same layers. Of the exports of the rosetta files, the public files and the other test documents in three modes, 4
  change, all on 2 test documents, each by 3 added IMAGEs in default and `--vw-acis=0`, on a layer of a hidden class.
  With `--match-vectorworks`, the visible-only, design-layer and top-plan exports write none, as Vectorworks writes
  none; the all-content export writes the 3. The rosetta sheet-layer exports don't change. One known difference: images
  with the same pixels share one IMAGEDEF and one file, so that plan has 2 IMAGEDEFs where Vectorworks writes 3.
- `vwx-export dxf` writes a white fill with a bitmap pattern (fill pattern 3 to 71, its own or its class's) as a white
  solid HATCH (`62 255`), as Vectorworks writes it (`src/writer2d.zig`). A white solid fill and a white fill with a
  hatch, gradient or image resource stay a WIPEOUT. Of the exports of the rosetta files, the public files and the
  other test documents in three modes, 6 change, all in the other test documents. Measured against Vectorworks' exports:
  - On two plans, 4 WIPEOUTs that Vectorworks lacks (3 on one plan, 1 on the other) are HATCHes at Vectorworks'
    HATCH boxes. Every WIPEOUT that Vectorworks also writes stays.
  - A later-version copy of one plan swaps 2 more (80 x 70 boxes) from WIPEOUT to HATCH. Vectorworks writes neither a
    WIPEOUT nor a HATCH there, so both forms are extra.
- `vwx-export dxf` writes a white HATCH with no true colour (group 420), as it writes white lines. The line-end
  triangles of a white pen lose `420 0`, which a reader that honours true colour drew black, and keep `62 255`. On one
  plan, 10 triangles change, 60 bytes, in default and `--vw-acis=0` (`--match-vectorworks` doesn't write them).
  Vectorworks' exports hold no reference for them. To draw them black again, give the line a black pen in the drawing,
  or set those HATCHes to colour 7 (`62 7`) in the DXF.
- `vwx-export dxf` writes a white wall component whose fill is a bitmap pattern as a white solid HATCH (`62 255`) when
  it is not a 4-corner polygon, as Vectorworks writes it (`src/node_tree.zig`). A 4-corner one stays a white SOLID. A
  component with rounded corners keeps them as arc edges in the HATCH boundary, the same centres, radii, angles and
  direction flags (group 73) that Vectorworks writes. Of the exports of the rosetta files, the public files and the
  other test documents in three modes, 4 change, all in the other test documents, each by added HATCHes only. Measured
  against Vectorworks' exports of two plans, 3 Vectorworks HATCHes have a counterpart: a 5-corner component on one plan
  and two quarter rings on the other. Every WIPEOUT stays.
- `vwx-export dxf` writes a closed 3D polygon inside a symbol definition as faces, as Vectorworks writes it: four points
  as one 3DFACE, as on a design layer, and more points as triangle 3DFACEs whose edges inside the polygon are hidden (an
  image prop's two crossed 5-point planes are 6 triangles). An open 3D polygon in a definition, and a closed one off its
  plane by more than 0.01 mm, stay a 3D POLYLINE (`src/complete_export.zig`). Of the exports of the rosetta files and
  the other test documents in three modes, 28 change (13 default, 2 `--match-vectorworks`, 13 `--vw-acis=0`), and each
  `POLYLINE` they lose becomes `3DFACE`s; no other entity count drops. On a plan Vectorworks' 32 `3DFACE`s (24
  in image props, 8 single 4-point faces) each have a counterpart. The differences from Vectorworks: the triangles'
  diagonals can differ from Vectorworks' where it writes triangles; a large polygon is triangles where Vectorworks
  writes it inside one polyface of the whole object (a 768-point cap: 766 triangles, Vectorworks 615 quads); a sloped
  722-point polygon has no counterpart in Vectorworks' file. That plan's `3DFACE` count goes 0 -> 1,642 (Vectorworks:
  32), a surface in place of an outline, so a consumer that counts `POLYLINE`s in those blocks sees different counts.
- With `--vw-acis=0`, `vwx-export dxf` writes a curved solid whose B-surface faces the B-surface mesher all refuses as
  3DFACEs, meshed from the solid's XT faces within 0.1 mm, as Vectorworks writes its facets (the default export keeps
  the exact 3DSOLID). The faces' density is the same as every other `--vw-acis=0` mesh: the
  closed loft (`nurbs.loft.closed`) is 19,920 3DFACEs where Vectorworks writes 288, and all 182 of Vectorworks'
  vertices lie within 0.073 mm of them; its DXF grows from 26 KB to 6.6 MB and its export from 0.03 to 1.2 s. This
  also changes `spatial.sweep.pitch` and four plug-in objects in `plugin.combined.02` (2), `.04` (the Wing Nut
  (Type A)) and `.08` (1). A solid whose XT faces do not mesh keeps its 3DSOLID, or its edges, and its stderr row
  names the reason (`xt faces declined: <reason>`).

- The README states what the CI measures on Windows x86_64: the same `tools/check.sh` as on Linux and macOS passes
  there, with the unit tests, the exit statuses and the 568 rosetta comparisons (`README.md`).

### Fixed

- `vwx-export <command> --help` says that a command that runs to its end prints a `timings` block on stderr, and
  that `--help`, a usage error and an error that stops the command before its end print none, as the commands do
  (`src/main.zig`).

- `vwx-export dxf` reads a layer's scale and view matrix 4 bytes earlier, at +244 and +356, in documents written by
  Vectorworks 2018 and 2019, whose 72-byte node header puts the layer name at +654 (`src/vwx_container.zig`
  `layerScaleAt`, `layerViewAt`, `layerScale`). The layer scale sets `$LTSCALE`, the size of page-unit hatches and of
  dimension and end markers, and the view decides whether `--match-vectorworks` writes a design layer's plan when a
  sheet layer is active at save. Of the exports of the rosetta files, the public files and the other test documents
  in default, `--match-vectorworks` and `--vw-acis=0`, 12 change: the 3 exports of each of the 4 documents in this
  layout, `tests/public/vw2019-sqlite3-module.vwx` and 3 others, each in `$LTSCALE` alone, which reads the layer
  scale: 50, 1, 1 and 1/25.4 (an inch document). No entity of these exports uses a dashed line type, so the drawings
  look the same. The 4 documents are saved on a design layer, so the view does not change
  their exports.

- Every command that reads a .vwx checks the file's length against the size its header declares at `0x54` on
  documents saved for Vectorworks 2022 to 2026, whose header names `VectorWorks <n>`, a number of 3 digits or more,
  214 to 228 for 2022 to 2026, where other versions hold a `VW` token (`src/main.zig` `lengthFault`). A truncated or
  extended copy of such a document exits 2 with "the file is not the length its header declares". On 180 copies of 20
  rosetta documents cut at 10% to 90% of their length, `info`, `sections` and `strings` exit 2 with that message, and
  `decode` and `dxf` print it beside their decode error. The pre-2008 `VectorWorks 9` to `11` header is not checked.
  The exports of the rosetta files, the public files and the other test documents in three modes don't change.

- `vwx-export dxf` and `vwx-export points` check the output path before the export runs (`src/main.zig`
  `checkOutputPath`). A directory, a path whose parent directory does not exist, a path whose parent is a file, a new
  path that ends in `/`, an existing file that is not writable and a new file in a directory that is not writable each
  exit 1 with the path that failed named, such as `/nonexistent: no such file or directory` or `/tmp: is a directory`.
  The check reads the file system and creates nothing; an existing writable file such as `/dev/null` passes. An empty
  output path is a usage error. The exports of the rosetta files, the public files and the other test documents in
  default, `--match-vectorworks` and `--vw-acis=0` are byte-identical, with the same exit codes.

- `vwx-export` reads to the end of a body that holds header-only nodes of type 128: 80-byte nodes with no node marker
  that Vectorworks 2022 to 2025 save between objects (`src/vwx_container.zig` `skipNode`, `normaliseLayout`). Every
  command leaves them out of the decoded stream, and `decode` prints how many it left out. Any other node type above 127
  stops the walk, and the export exits 2. Of the rosetta files, 69 hold such nodes, 103 in all: 63 of the Vectorworks
  2023 copies and the Vectorworks 2022, 2024 and 2025 copies of `annotation.viewport.sheet` and `planar.rect.asym`. The
  public files and the other test documents hold none. In default, `--match-vectorworks` and `--vw-acis=0`, the 207
  exports of these 69 files exit 0. In 67 of the 69 files the objects after these nodes are written either way and the
  exit code is what changes: in 33 the DXF is byte-identical; in 34 the `VWX_SOURCE` source offset and tree index of
  each object after a node left out are lower by 80 bytes and by 1 per such node, as in `decode --dump`. In the other 2,
  the objects after the node are written: `building.wall.with_door_window` v2023 gains the wall's 10 door and window
  blocks with their `INSERT`s, 34 `LINE`, 5 `POLYLINE`, 6 `WIPEOUT` and 2 `POINT`, and
  `ix.mech.repeated-shared-distinct-metadata` v2023 gains 2 `INSERT`s. The entities of all 36 changed exports equal
  those of the Vectorworks 2027 copy of the same case, except for the dimension text of the 2 feet-and-inch unit copies,
  which this change leaves as it is. In the stderr summary, `metadata` drops by the number of nodes left out, and in 13
  of the files `entities` drops by 1 or 2 to the count of the Vectorworks 2027 copy. No other export of the rosetta
  files, the public files or the other test documents changes, and the rosetta boards don't change.

- `vwx-export dxf` writes a NURBS surface object (type 113) whose mesh needs more grid points than its own budget to
  reach the mesh tolerance as a polyface mesh at the last grid within the budget (`src/bspline.zig`,
  `src/nurbs_nodes.zig`, `src/complete_export.zig`). Its stderr row is a `fallback`, and its `mesh_budget` row gives the
  points written and the deviation they reach, so the object is present with a declared sag above the tolerance. With
  `--vw-acis=0` this writes 5 objects of 4 rosetta documents: an extension spring at 0.20 mm, an ellipsoid at 0.13 mm, a
  swept body at 0.13 mm and 2 hidden site objects at 1.12 and 1.18 mm; and 1 object of one measured document, in 2
  of its files, at 0.51 mm. That object is the only content of its plug-in's 3D block, so the export also writes that
  block's `INSERT`, as the default export does. The Vectorworks DXF of that document writes the plug-in's 2D block and
  no 3D block or `INSERT` for it. In the default and `--match-vectorworks` exports it writes 1 object, the ellipsoid of
  `plugin.combined.10`: 1 POLYLINE polyface mesh of 4,225 points and 8,192 faces at 0.13 mm, where the default tolerance
  is 0.01 mm. The `plugin.combined.10` row of both rosetta boards changes with it. No other export of the rosetta files,
  the public files or the other test documents changes.

- `vwx-export dxf` names the blocks of a Survey Point plug-in `Survey Point (2D)` and `Survey Point (3D)`, the name
  Vectorworks writes in all 12 Vectorworks DXFs of the 3 test documents that hold one
  (`src/record_attrs.zig`). Of the exports of the rosetta files, the public files and the other test documents in
  default, `--match-vectorworks` and `--vw-acis=0`, 9 change, in these block names alone: those 3 documents in each
  mode. The rosetta boards don't change.

- `vwx-export dxf --omit-hidden-classes` writes the 2D block of a symbol whose 2D objects lie in a group with no
  reference-list entry, and its `INSERT`, as Vectorworks does (`src/complete_export.zig`). The group is found through
  the owner address its children carry; objects in hidden classes stay out. In the 3 test documents that hold
  a Survey Point, the 2D block of its marker symbol, that block's group block (1 WIPEOUT, 1 CIRCLE, 2 LINE) and the 2
  `INSERT`s are written in the top-plan, design-layers and visible-only profiles, and the group blocks are numbered as
  in Vectorworks' DXFs. In 7 of those 9 exports the marker's blocks equal the Vectorworks reference; in the other 2, of
  one document, Vectorworks writes the marker's 3D form. Of the exports of the rosetta files, the public files and the
  other test documents in default, `--match-vectorworks`, `--vw-acis=0` and `--omit-hidden-classes --match-vectorworks`,
  4 change, all with `--omit-hidden-classes`: the 3 documents above, and one document whose export equals its
  `--match-vectorworks` export byte for byte (the same entities, in another block order). The rosetta boards don't
  change, and `container.symbol.hybrid_hidden_2d`, whose 2D is in hidden classes, keeps no plan block.

- `vwx-export dxf --match-vectorworks` writes a box drawn on a tilted working plane in that plane: its POLYLINE and its
  solid HATCH carry the plane's extrusion (210/220/230) and elevation, with vertices in the plane's object coordinates,
  as Vectorworks writes them (`src/writer2d.zig`, `src/placement.zig`). In each of two copies of a large document,
  16 boxes on a vertical plane are written in that plane: 16 POLYLINE and 16 HATCH, with extrusion (0, -1, 0) and
  elevation 508.1285, and all 32 equal the Vectorworks DXF in vertices, extrusion and elevation. Boxes on flat working
  planes don't change. Of the exports of the rosetta files, the public files and the other test documents in default,
  `--match-vectorworks` and `--vw-acis=0`, 2 change, both `--match-vectorworks` (+2,224 bytes each); the default and
  `--vw-acis=0` exports and the rosetta boards don't change.

- `vwx-export dxf --vw-acis=0` writes a horn torus (a circle turned about an axis as far from its centre as its
  radius) as 1,856 3DFACE; Vectorworks writes 1,664. The 192 extra faces come from a finer mesh: vwx-export's facets
  sag at most 0.075 mm from the torus and Vectorworks' 0.039 mm, and each of Vectorworks' 1,489 vertices lies within
  0.075 mm of vwx-export's mesh. The trimmer reads the two one-point sides of the surface as poles, not a seam
  (`src/bspline.zig`, `src/bspline_trim.zig`). Only a body with a horn torus face takes this path; the default and
  `--match-vectorworks` exports keep the exact 3DSOLID and don't change (`src/complete_export.zig`). Of the exports of
  the rosetta files, the public files and the other test documents in default, `--match-vectorworks` and `--vw-acis=0`,
  2 change: the `--vw-acis=0` exports of the two horn torus files.

- With `--match-vectorworks`, the export treats a design layer whose view matrix has a non-identity rotation and a
  non-zero translation as a turned 3D layer on layer `'0'` only when the document was saved with a sheet layer active
  (`src/complete_export.zig`). When a design layer is active at save, each design layer stays on its own layer name in
  layer coordinates. Two documents hold such a view matrix at `+360`: one saved on a sheet layer (whose design-layer
  reference turns 12 layers onto layer `'0'` in world coordinates, unchanged) and a large document saved on a
  design layer (whose reference keeps the 18 `3DSOLID`s of its two non-Top/Plan layers, 10 and 8, plus 1 `POLYLINE` and
  1 `WIPEOUT`, on their own layer names in layer coordinates, matching Vectorworks' positions and bounding boxes to
  3.1e-8 m). Of the 1,218 exports of the rosetta files, the public files and the other test documents in default,
  `--match-vectorworks` and `--vw-acis=0`, 3 change: three public `VW23` clock documents in `--match-vectorworks`, which
  write their plan on `'Design Layer-1'` as their default exports do (+45, +28 and +64 2D entities). Their widened
  72-byte layer records hold other fields at `+360`, which this rule reads as a view matrix, and their one design layer
  is active at save, so it stays on its own layer name. The rosetta boards don't change.
- With `--match-vectorworks`, the export writes the `ATTDEF`s of a symbol plan block whose definition has attribute
  records (`src/complete_export.zig`), matching the `ATTRIB`s on its `INSERT`s, as the default export does. On a large
  document exported with `--match-vectorworks --vw-export=all-design`, the 18 symbol blocks with attribute records
  write their 1,056 `ATTDEF`s, with equal count and tags in each of the 18 blocks; on the visible design layer alone
  (`--match-vectorworks` without `--vw-export=all-design`, which has no separate Vectorworks reference), the 3 symbol
  blocks on that layer write their 198 `ATTDEF`s (64 + 67 + 67) by the same rule. Of the 1,218 exports of the rosetta
  files, the public files and the other test documents in default, `--match-vectorworks` and `--vw-acis=0`, only that 1
  export changes, and the rosetta boards don't change.
- With `--classes-as-layers`, `vwx-export dxf` places a block's `ATTDEF`s on its container's class layer (in both
  default and `--match-vectorworks` exports), puts a hidden-class 2D object in a plan block on its frozen class layer
  when `--match-vectorworks` is given without `--omit-hidden-classes`, and keeps an image (type 14) of class `'None'` in
  a plug-in block on `'None'` (`src/complete_export.zig`, `src/record_attrs.zig`), as Vectorworks writes them. Across
  three plans exported with `--match-vectorworks --classes-as-layers`, 617 block entities move to Vectorworks'
  layers (539 `ATTDEF`s across the three plans, 38 `MTEXT`s and 38 `WIPEOUT`s on one plan's frozen class layer, and 2
  title-block `IMAGE`s on `'None'` on a sheet); in default `--classes-as-layers` exports of those three plans, 1,719,
  570 and 65 `ATTDEF`s move to their container's class layer. On the rosetta boards, 417 `ATTDEF`s across 35 default
  pairs and 463 entities across 38 `--match-vectorworks` pairs (437 `ATTDEF`s and 26 hidden-class 2D entities) move to
  Vectorworks' class layers, and `building.wall.with_door_window_plugins` `dxf.all-content` counts its 2 hidden-class
  `INSERT`s on `'Ceiling-Main'` as hidden, as Vectorworks does (`inserts` `20 -> 18`). Two known differences remain: on
  one layer of a plan, `ATTDEF` is 4 against Vectorworks' 6 (the extra 2 are on the `'Survey Point'`
  georeference marker block), and in the title-block `Group` block on the sheet, the 2 boxes of class `'None'` stay on
  the plug-in's class layer where Vectorworks writes them on `'None'` (no structural rule separates them from 616
  design-layer entities in groups of the plug-in's class that have no Vectorworks reference). Exports without
  `--classes-as-layers` are unchanged.
- With `--match-vectorworks --vw-export=current-layer` on a document saved with a sheet layer active, `vwx-export dxf`
  names the paper-space `LAYOUT` record and its `ACAD_LAYOUT` dictionary entry after the active sheet layer, with the
  two `ACAD_LAYOUT` entries in name order, as Vectorworks writes them (`writeLayouts`, `src/placement.zig`,
  `src/complete_export.zig`). Across the 188 rosetta sources exported with `--vw-export=current-layer`, the 10
  sheet-active cases change to match Vectorworks' layout names (`Rosetta-Sheet`, `Rosetta-Sheet-2`, `Rosetta-Sheet-F`),
  and a plan's sheet export writes `Sht-1` as Vectorworks does; every other export keeps `Layout1`. A sheet
  whose DXF name is `Model` (case-insensitively) keeps `Layout1` so the two layouts do not share a name (an exporter
  choice; no Vectorworks reference covers a sheet named `Model`).
- `vwx-export dxf` writes an image (type 14) that a plug-in's block reaches, such as the image in a sheet's title
  block, as an IMAGE of that block with its crop (`emitPluginDefinition`, `src/complete_export.zig`). The images in the
  plug-in's other groups stay out, as in Vectorworks. On one
  plan's sheet, 2 IMAGEs that equal Vectorworks' in block, insertion, size and clip; no other export changes
  (188 sheet-profile + 1,218).
- `vwx-export dxf` exits 1 when a file shorter than `0x58` bytes has a declared body start at or before its end, as
  `vwx-export help` and `vwx-export decode` specify, and its stderr error line ends `the file is shorter than the
  88-byte .vwx header, so it is not a .vwx document` (`src/complete_export.zig`, `src/main.zig`). A file of `0x58`
  bytes or more whose body does not decode to its end exits 2.
- `vwx-export dxf` writes the WIPEOUT of a white rounded rectangle (type 13) inside a symbol or group block before its
  SPLINE (`src/placement.zig`), as the other block content and a design layer do, so the rectangle masks what
  lies under it. Across 1,218 exports (406 files in 3 modes), 3 change: one
  plan in each mode gains 3 WIPEOUTs, each the 261-vertex clip equal to the one Vectorworks writes. No other
  export changes.
- `vwx-export dxf` writes an image (type 14) placed directly on a sheet layer as an IMAGE in paper space, with its
  raster file beside the DXF, as on a design layer (`src/complete_export.zig`), and reports a declined sheet image on
  stderr.
- `vwx-export dxf` writes an image (type 14) cropped by a box as an IMAGE clipped to the box, a 5-vertex clip polygon
  in pixels (`cropBox`, `src/writer2d.zig`), as Vectorworks writes it, beside a crop circle (any other crop declines
  with `image_cropped`).
  With the sheet image above: on one plan's sheet export, its sheet image is 1 IMAGE equal to Vectorworks' in
  layer, insertion, scale, size and its 5-point clip. No other export changes: 188 rosetta files exported with a sheet
  active and 1,218 exports (406 files in 3 modes) are byte-identical.
- `vwx-export dxf` writes the plan of every roof face from its own children, as Vectorworks draws it: its outline (its
  polyline, or its box or polygon when it has no polyline), its texts and its groups (`src/complete_export.zig`). This
  holds for faces with or without an entry in the document's address list and for faces whose outline is a box or a
  polygon. Roofs whose faces have an address keep the lines of their own outline. Of the exports of the rosetta files
  and the other test documents in three modes, 6 change: one plan (two copies) in each mode. There 19 more `WIPEOUT`s
  lie at a Vectorworks `WIPEOUT`, 113 of Vectorworks' 120 with the other entries, and the plan gains 1 `MTEXT`
  (Vectorworks: 3), 15 `INSERT`s, 15 `LWPOLYLINE`s and 4 `POLYLINE`s. The `MTEXT`'s background `WIPEOUT` lies at
  Vectorworks' within 0.5 drawing units, so an exact box comparison counts it as an extra. No other export and no board
  row changes.
- With `--match-vectorworks`, `vwx-export dxf` writes the 45 `'Plant Record'` tags on plug-in objects (type 86) only,
  and omits an unpopulated template `'Plant Record'` on a symbol definition (type 16) and its instances (type 15;
  `attributeRecords`, `src/record_attrs.zig`), as Vectorworks writes it: on one plan's design-layer export, the
  only tested document that holds the case, `ATTDEF` is 4,456 of Vectorworks' 4,456 (45 fewer) and `ATTRIB` is 8,021 of
  Vectorworks' 8,021 (7,514 in model space and 507 in blocks, 405 fewer). No other tested document changes.
- `vwx-export dxf` reads the `i16` visibility flag of a widened `VW20`/`VW21` Pascal layer record at `+268` (inferred
  from alignment and the public `VW21` scale at `+300`; not verified against a real hidden layer), after the Pascal
  layer name at `+204..+268` (`layerHidden`). `0` is visible, `-1` is hidden, and any other value is treated as visible
  and reported in a `layer_visibility_unknown` diagnostic row. A Vectorworks 2008 layer record takes the same offsets,
  `+268` for the hidden flag and `+300` for the scale (`appendLayer2008`, `src/vwx_container.zig`), so the stderr
  `stream_sha256` of a 2008 file changes and its DXF does not.
- `vwx-export dxf` places and sizes `Helvetica Neue` texts by that font's cap-height ratio (`1094/1536`) and ascent
  ratio (`0.950`, `src/writer2d.zig`), placing the three Welding Symbol - Misc (AWS) texts of `plugin.combined.11` at
  Vectorworks' height (11.1 mm below where `Arial`'s ratios `183/256` and `0.900` place them). `--text-ascent` sets
  Arial's ascent ratio; `Helvetica Neue` keeps `0.950`.
- `vwx-export dxf` writes the background `WIPEOUT` of a white-filled polyline with radius vertices (arcs through a
  point), as Vectorworks writes it, each arc as chords in pieces of at most 90 degrees (`src/writer2d.zig`), so the
  shape hides what lies under it. On two plans in `--match-vectorworks`, 13 and 7 `WIPEOUT`s are added, each at
  a Vectorworks `WIPEOUT`; on the second plan 41 of Vectorworks' 47 `WIPEOUT`s have one at their place. On a large
  document 47 `WIPEOUT`s are added in blocks, each of which holds as many as the matching Vectorworks block. 48 of
  the 55 Vectorworks clips of such polylines in that document hold the same points. On one plan 13 such shapes
  that are drawn as their fill alone lose their outline, which Vectorworks does not draw for any of the 13.
- `vwx-export dxf` writes the background `WIPEOUT` of a shape whose fill colour the document's colour table makes white
  (`FFFFFF`), in every mode and in every block, as Vectorworks writes it (`src/writer2d.zig`). On a large document
  one block goes from 4 to 9 `WIPEOUT`s (Vectorworks: 9). With the radius-vertex masks above, the plug-in documents
  `plugin.combined.02`, `.03`, `.05ba`, `.08`, `.09` and `.12` gain 1 to 3 `WIPEOUT`s each, for which there is no
  verified reference: their reference DXFs hold no `WIPEOUT` at all.
- `vwx-export dxf --match-vectorworks` writes the 2D objects of a group that also holds 3D objects inside a symbol with
  both a 2D and a 3D view, in the group's block beside the 3D objects, as Vectorworks writes them
  (`src/complete_export.zig`). On a plan 22 such objects in 2 groups are written, and 6 more `WIPEOUT`s lie at a
  Vectorworks `WIPEOUT`: 20 of Vectorworks' 20, none missing.
- `vwx-export dxf` writes the background `WIPEOUT` of a white-filled box, polygon or polyline whose line style comes
  from its class while its own line style is 0, outside walls too, as Vectorworks writes it, so the shape hides what
  lies under it. On two plans in `--match-vectorworks`, 71 and 32 `WIPEOUT`s are added, each at a Vectorworks
  fill. `tests/public/vw2016-marionette-circle.vwx` gains 6 `WIPEOUT`s, which no Vectorworks reference covers.
- `vwx-export dxf` writes a polyline of corners and bezier vertices that closes, and an open polyline of cubic vertices
  between two corners, as a SPLINE that follows the curve Vectorworks draws, on layers and in symbol, plug-in and group
  blocks, as Vectorworks writes them (`src/writer2d.zig`, `src/placement.zig`).
  On two plans the SPLINE count goes 0 -> 10 (Vectorworks: 10) and 0 -> 3 (Vectorworks: 3). An open cubic
  polyline lies within 3.2e-4 drawing units of the curve Vectorworks draws. Across the test documents, 22 exports
  change, and each one drops one `LWPOLYLINE` for each SPLINE it adds. Two outputs have no verified reference: a
  commercial plan adds 88 SPLINEs in the default export (hidden content, which `--match-vectorworks` leaves
  out), and `tests/public/vw2008-kludgemacor.vwx` writes its 2 `LWPOLYLINE`s as SPLINEs.
- `vwx-export dxf` meshes B-surface faces closer to their tolerance of the surface (0.01 mm by default, 0.1 mm with
  `--vw-acis=0`). The mesher measures each grid cell at 49 points, the cell's half-lines and the middle of its diagonal
  (where a chord's sag peaks, up to 5.5 % past the 16-point grid) included, and refines until they lie within 97 % of
  the tolerance. The stop is sampled: dense sampling of every mesh across the tested documents finds no face past its
  tolerance. Meshes that sat near the tolerance get finer, and their files slightly larger. Export time grows by up to 8
  % on some large documents with `--match-vectorworks` or `--vw-acis=0`. A solid's B-surface faces share one point
  budget: when earlier faces of the solid take more points, a face past that budget is drawn by the solid's wire alone.
- `vwx-export dxf` reads the XT body of a solid that holds a helical surface or curve form (node types 163 and 184,
  which schema 13006 writes with no field description). In `plugin.combined.07` the two Compression Springs are written
  as 3DSOLID in the default and
  `--match-vectorworks` exports, as Vectorworks does, and the Worm as its wireframe; `--vw-acis=0` writes the
  springs as surface meshes, and the Worm as a mesh of its 2 B-surfaces with its 12 other faces as edges. The Die
  Spring of `plugin.combined.08` is written as a mesh of 2 of its 7 B-surface faces and its other faces as edges,
  in every mode. An XT stream that cannot be parsed reports the node type it stopped at,
  `xt_unreadable at node type N`; a body that parses but whose faces cannot be read reports `xt_unreadable`.
- `vwx-export dxf` and `vwx-export decode` read the layer kind (`1` design, `2` sheet at body `+518`), the layer
  visibility (`0` visible, `-1` hidden at body `+172`) and the active-layer bit (header `+19`) of a Vectorworks 2008
  layer record (`VW12.5` and `VW13.0`, 40-byte node header; docs/format/nodes.md). Sheet layers are left out of
  model space, hidden design layers go on `<layer> (hidden)` (or are left out with `--match-vectorworks`), and the
  `vw2008_layers` diagnostic row is removed.
- `vwx-export dxf` writes a solid whose face is a whole ring torus, one with no edges in the document, as a 3DSOLID
  in the default and `--match-vectorworks` exports, as Vectorworks does: the face is cut along its two seams, which
  meet at one vertex. This changes the output of three plug-in objects in the
  corpus, the Ball Bearing, Thrust Bearing and Torus Object (`plugin.combined.06`, `.07`, `.09`). `--vw-acis=0`
  leaves them out.
- `vwx-export dxf` writes a solid with a cylinder face that holds one whole circle at one end and one loop of
  edges at the other as a 3DSOLID in the default and `--match-vectorworks` exports, as Vectorworks does, with
  Vectorworks' face count. This changes four plug-in objects in the
  corpus: the Sheet Metal Screw, Wing Nut (Type A), Eye Bolt and Pillow Block (`plugin.combined.03`, `.04`, `.08`,
  `.10`). With `--vw-acis=0` the screw and the wing nut are written as 3DFACEs. The Swing Eye Bolt has
  the same face; it is in the entry on closed spline seams below.
- `vwx-export dxf` fits an intersection curve that starts on the seam of a spline surface closed in u or v: the
  point search on that surface may cross the seam to the side where the curve runs, without stopping at the seam with
  `fit_tangent`. This changes one plug-in object in the corpus, the Swing Eye Bolt (`plugin.combined.08`): its 3D
  block holds one 3DSOLID, with Vectorworks' 7 faces, in the default, `--match-vectorworks` and `--vw-acis=0` exports.
- `vwx-export dxf` writes a sweep that stores no solid of its own, such as the Rivet (DIN) plug-in object, as 3DFACEs,
  one for each cell of 3 or 4 distinct points of the ring meshes it stores, as Vectorworks does, in every mode. On
  `plugin.combined.02` the rivet is 1,332 3DFACEs on the 649 points of
  Vectorworks' block.
- `vwx-export dxf` counts a spline solid that stores no wireframe of its own in `$EXTMIN`/`$EXTMAX` and the initial
  view, bounded by points of the surface of each spline face (a surface of revolution's control net can reach past its
  surface). On a document with four such solids, each one closed surface of revolution, the extents reach the
  solids' top at the height Vectorworks writes in its header.
- `tools/check.sh` in Git for Windows bash, as the Windows CI job runs it:
  - the rosetta parts read the corpus as a git checkout, where git prints its path as `D:/...` and the shell as
    `/d/...`;
  - the argument checks accept a corpus path with a drive colon, and the binary's `C:/...` form of a path in its
    error text;
  - `tools/render-dxf.py` and its selftest load on a Python without `fcntl`, which only ODA File Converter runs need;
  - the raster helper of the renderer is built as `raster.exe`, the name Windows runs;
  - a render selftest that stops early shows its last lines under the FAIL line;
  - the Python that check.sh runs reads and writes its text files as UTF-8, so the rosetta parts read the corpus'
    non-ASCII text as committed where Python's default is another character set, as on Windows;
  - the match board of `tools/rosetta-check.sh` passes `--vw-export=current-layer` to every profile without a layer
    scope, so the sheet and viewport cases export the active sheet layer, as Vectorworks does: the list of pairs
    the script reads ends its lines in `\n` where Python ends a text line in `\r\n`, as on Windows.
- `tools/ci/release.sh VERSION OUT` exits 2 and writes nothing when VERSION is not the `.version` of
  `build.zig.zon`, the version `vwx-export --version` prints, and names both versions. The archives of a release tag
  `v0.4.0` are named by the version their binary reports.

## [0.3.0] - 2026-12-03

### Changed

- With `--vw-acis=0`, the meshes of curved faces (B-surface and NURBS faces, and the faces of a solid of planes and
  spheres) lie within 0.1 mm of the surface, not 0.01 mm, as Vectorworks' own facets do: they sag 0.04 to 0.1 mm.
  On `solid.shell.dome`, `nurbs.surface.revolved`, `solid.sphere.union_offset` and `solid.csg.add` the DXF is 7.7 to
  13.5 times smaller, the largest facet angle (p99) is 4.5 to 14.2 degrees against Vectorworks' 6.1 to 20.9, the
  triangles lie within 0.084 mm of the 0.01 mm mesh, and the volume is within 1.1 % of it. The default export and
  `--match-vectorworks` keep 0.01 mm.
- With `--vw-acis=0`, a solid whose curved faces now fit the mesh budget is written as those faces, with its other
  faces as edges, where at 0.01 mm the faces did not fit and the solid was written as an exact 3DSOLID. An example is
  the torsion spring in `plugin.combined.06` (12,432 3DFACEs and 27 3D polylines). `--vw-acis=0` is for programs that
  cannot read ACIS, and Vectorworks writes every solid in that mode as 3DFACEs only.

### Fixed

- With `--vw-acis=0`, the triangles of a sphere face cut by a plane stay within the mesh tolerance of the cut. Before,
  the straight (u, v) segment between two points of the face's loop left the cut on the sphere, and the triangles
  reached up to 0.034 mm past it at the 0.01 mm tolerance (`solid.csg.intersect`, `solid.csg.subtract`); now
  0.0023 mm. Such faces get more loop points (8,933 to 9,117 3DFACEs on `solid.csg.intersect`), and exports with
  these solids take longer: `plugin.combined.04` 462 to 663 ms, `plugin.combined.06` (Vectorworks 2023) 1.7 to 2.1 s,
  `plugin.combined.08` (Vectorworks 2023) 3.60 to 3.69 s.
- `vwx-export dxf` writes a curved solid as a 3DSOLID when its vertices lie a little off its faces, by up to the gap an
  edge allows (0.01 mm, or the edge's own tolerance when larger), as where a hex nut's flats meet its chamfer cone. A
  cone's ring edge with no curve of its own is read from the curve its face holds. Before, these solids were drawn
  as their edges.
- `tools/ci/install-zig.sh`, which installs Zig in the Windows CI job, hashes the archive from standard input, so an
  archive path with backslashes no longer fails its hash check.

## [0.2.0] - 2026-12-02

### Added

- Vectorworks 2008 documents (`VW12.5` and `VW13.0`, 40-byte node header; docs/format/nodes.md):
  - `vwx-export dxf` reads the name table (type 55), class definitions (type 94) and font table (type 74), so class
    names, class visibility (`--omit-hidden-classes`, `--hide-class`), `--classes-as-layers`, and by-class line styles,
    line weights and fills work on that layout;
  - `vwx-export dxf` writes the lines (type 2), rectangles (type 3), polygons (type 5), arcs (type 6), texts (type 10),
    groups (type 11), rounded rectangles (type 13), symbol definitions and instances (types 16 and 15, including those
    inside resource folders 54 and 92), 2D loci (type 17), polylines (type 21), extrudes and vertex lattices (types 24
    and 42, synthesizing the 4×2 lattice from a rectangle profile and stored `z0, z1` heights when the file omits the
    cached lattice child), records and record formats (types 47 and 48), plug-in objects (type 86), and end markers
    (type 125, scaled by the layer scale read from the layer record at `+204`).
- `vwx-export dxf` writes a dash style (type 96) as a DXF line type, an `LTYPE` named after the style, on every outline
  drawn with it, and sets `$LTSCALE` to the layer scale in the drawing unit. With `--classes-as-layers` a class's dash
  style goes on its class layer. Before, dashed outlines were drawn solid.
- `vwx-export --version` (or `version`) prints the version.
- The CI workflow (`.github/workflows/ci.yml`) adds a Windows x64 job running `sh tools/check.sh` in Git for Windows
  bash; `tools/ci/install-zig.sh` installs the pinned Zig archive on Windows, and `tools/check.sh` and
  `tools/rosetta-check.sh` run `vwx-export.exe`.
- With `--vw-acis=0`, `vwx-export dxf` writes a CSG solid whose curved faces are planes and spheres as 3DFACEs, as
  Vectorworks writes its facets: every face is meshed from the exact solid, its triangles within 0.01 mm of the face's
  surface, and the edges of each face are drawn. Where a sphere face is cut by a plane, its triangles reached up to
  0.034 mm past the cut in the measured cases (`solid.csg.intersect`, `solid.csg.subtract`). Before, only the solid's
  edges were written. The faces are finer than Vectorworks' (about 0.1 mm), so there are more of them.

### Changed

- `vwx-export dxf` writes no `<name> (3D)` block and no `INSERT` of it for a symbol or plug-in whose 3D form writes
  nothing, as in Vectorworks' DXF.
- `sh tools/check.sh` fails the test step when a test writes to stderr; `zig build test` reports such output as a
  failed command even when every test passes.

### Fixed

- `vwx-export dxf` reads a sphere face whose edge passes over a pole of the sphere's axis, so the solid that holds it
  is written as a `3DSOLID`: the face is read about another axis of the sphere, whose poles its edges clear
  (`option.fill.texture_on_extrude`).
- `vwx-export dxf` writes a sheet body of open `B_SURFACE` faces as a `3DSOLID` when the cached XT topology gives its
  boundary `B_CURVE` edges one misplaced vertex: each face takes the loop of its parameter rectangle's boundary sides
  and shares any side that meets another face (`spatial.sweep.pitch`).
- A B-surface face of a CSG solid whose edge passes near a pole or along the seam of its surface is meshed. Before,
  points of such an edge could be found up to about a millimetre off the surface, and the face was refused
  (`b_surface_refused`, `trim_off_surface`). With `--vw-acis=0`, a solid that stayed an exact 3DSOLID because every
  one of its B-surface faces was refused is now written, once one of them meshes, as polyface meshes beside its edges.
- `vwx-export dxf` places the plug-in objects (type 86) of a document with the 56-byte node header where they sit,
  measured on `tests/public/vw2016-marionette-circle.vwx` (`VW21`): their record is 4 bytes shorter at `+136`, before
  the matrix, so without those 4 bytes the `INSERT`s read their scale and position 4 bytes late and `$EXTMIN`/`$EXTMAX`
  held values near `1e307` (docs/format/nodes.md).
- `vwx-export dxf` masks an open polyline of corner vertices that has a white fill, as Vectorworks does: the
  `WIPEOUT` covers the area closed back to its first vertex. Before, only closed ones were masked.
- `vwx-export dxf` draws the black fill of a box, polygon or arc filled in its foreground colour (fill pattern 2), as
  Vectorworks does: a box as a `SOLID`, a polygon and an arc as a solid `HATCH` under their outlines. Before, they were
  drawn as outlines alone, such as a north arrow's shaft and letter.
- `vwx-export dxf` writes both lines of a plug-in that draws one line over another with the same ends in a different
  dash style or weight, as Vectorworks does. Before, the second was taken for a duplicate and left out.
- `vwx-export dxf` cuts a polyline with arc vertices at its hidden segments, as Vectorworks does: each drawn run is
  its own `LWPOLYLINE`, with the arcs as bulges, or a `LINE`. Before, only polylines of corner vertices were cut, and
  one with arcs was drawn closed with its hidden segments included.
- With `--match-vectorworks --classes-as-layers`, the `INSERT` of a group inside a block goes on the group's class
  layer, as Vectorworks puts it. Before, it stayed on layer `0`, so switching that class layer off left the group drawn.
- `vwx-export dxf` writes a solid swept from a circle about an axis that touches the circle, a horn torus, as a
  3DSOLID, and its box sets the header extent. Before, the solid was left out: the DXF held no entity, and its header
  extent was not the drawing's. Vectorworks writes this solid as 3D faces, even with solids on. With `--vw-acis=0`,
  vwx-export still writes nothing for it (`solid.sweep.circle`).
- `vwx-export dxf` bounds a curved CSG solid written as a spline `3DSOLID` by the points of its cached wire, so
  `$EXTMIN` and `$EXTMAX` equal Vectorworks' in x and y for `solid.shell.dome` and `solid.shell.surface`, and are
  closer for `spatial.sweep.asym`. Before, the points of its B-surface face meshes widened them by up to 0.035 mm. The
  export no longer meshes the B-surface faces of a solid it writes, which takes the default export of
  `plugin.combined.06` from 7.9 s to 2.2 s.

### Known issues

- A document whose curved B-surface faces are written as polyface meshes can give a large DXF file. In one
  measured document the default export is 124 MB, and ezdxf 1.4.5 takes 72 s and 1.36 GB of memory to read it.
  The meshes stay within 0.01 mm of the surface. These are faces of curved solids the spline-solid writer
  declines; in that document they are 3D content on hidden layers, which Vectorworks' own export leaves out.
- With `--vw-acis=0`, curved solids are written with more faces than Vectorworks writes: 6 to 64 times its 3DFACEs
  on the measured rosetta cases, whose facets sag 0.04 to 0.1 mm where ours stay within 0.01 mm. The faces of solids
  that 0.1.0 wrote as edges only add to it: `plugin.combined.08` grows from 4.5 MB with 0.1.0 to 34.8 MB.
- With `--match-vectorworks`, design layers saved hidden are left out, as Vectorworks' DXF export does with Export set
  to All Visible Design Layers (`container.layer.hidden_design`). Vectorworks can also export with All Design Layers;
  how it writes hidden layers then is not verifiable here, because no reference made with that setting is in the
  corpus. A document with a hidden design layer holding an object, with its DXF exported under each Export choice,
  would settle it: attach them to a GitHub issue. Without `--match-vectorworks`, hidden layers are written, with
  `(hidden)` in the layer name.

## [0.1.0] - 2026-12-01

### Added

- `vwx-export dxf` converts a Vectorworks `.vwx` document to an AC1032 DXF (the DXF version of AutoCAD 2018), 2D and 3D,
  without Vectorworks. It writes every design layer, symbol and plug-in object it reaches: 2D entities, 3DSOLIDs (DXF's
  solid entity, with an ACIS body, the solid-modelling format AutoCAD reads, on exact spline faces where it can), meshes
  and polyface meshes, and blocks with INSERTs that carry the full 3D transform. It writes each entity's pen and fill
  colour from the document's colour table and class records, and with `--classes-as-layers` a class layer takes its
  class's pen colour. docs/DXF.md describes the output.
- Export modes: the default export, `--match-vectorworks` (the content Vectorworks' own DXF export writes),
  `--omit-hidden-classes`, `--hide-class` and `--hide-class-ref`, `--classes-as-layers`,
  `--no-spline-solids`, and the `--vw-<option>=<value>` options of the Vectorworks export dialog.
- Vectorworks 2008 documents (format tokens `VW12.5` and `VW13.0`, 40-byte node header; docs/format/nodes.md):
  `sections` and `decode` read the container and the node chain; `dxf` writes the layers as visible design layers,
  reports each record type it does not read (`vw2008_unread` in the summary row), prints `partial`, and exits 0.
  `solid` and `visible` exit 2 with a message naming the layout and write no file.
- A report on stderr: one `vwx-export/1` JSON row for each object the export left out or approximated,
  each 2D graphic node that wrote no DXF entity and each diagnostic, then a summary row.
- Commands that read a document without converting it: `info`, `strings`, `media`, `points`, `sections`,
  `decode`, `visible` and `solid`; and commands that read a DXF: `audit`, `diff` and `digests`. Every command
  accepts `--help` (`-h`), and a missing file or an unknown flag is named in the error.
- docs/format: the `.vwx` format as far as it is decoded, one file per topic.
- docs/COVERAGE.md: the default export against Vectorworks' own DXF exports of the public
  [rosetta corpus](https://github.com/lkraider/vwx-rosetta) (small Vectorworks documents, each with
  Vectorworks' DXF export), pair by pair.
- `sh tools/check.sh`: the build, the tests, the goldens (committed expected outputs), the tool self-tests
  and the rosetta scoreboards (one verdict per source and reference pair) in one command.
- Release archives for Linux (x86_64 and aarch64, static), macOS (x86_64 and aarch64) and Windows
  (x86_64), with their SHA-256 sums. The Windows build is untested: it compiles, but no test has run on
  Windows yet.

[0.4.0]: https://github.com/lkraider/vwx-export/releases/tag/v0.4.0
[0.3.0]: https://github.com/lkraider/vwx-export/releases/tag/v0.3.0
[0.2.0]: https://github.com/lkraider/vwx-export/releases/tag/v0.2.0
[0.1.0]: https://github.com/lkraider/vwx-export/releases/tag/v0.1.0
