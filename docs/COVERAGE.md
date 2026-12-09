<!-- SPDX-License-Identifier: CC-BY-4.0 -->
# Coverage

<!-- tools/coverage.py writes this page from tests/rosetta/ and docs/coverage-gaps.md. Edit those and run
     `python3 tools/coverage.py --write`. -->

What `vwx-export dxf` gets right, measured against the DXF (AutoCAD's drawing exchange format) that Vectorworks 2027 writes from the same document.

- **The test set** is the rosetta corpus (https://github.com/lkraider/vwx-rosetta), a public set of 180 small Vectorworks documents, each with the DXF files that Vectorworks itself exported from it. Corpus commit `2ed31f0ec838c689a0c6832294eaedc7c799870a`, manifest SHA-256 `d8098c3dca8ceb647d9a07077f35519a6f896b2e4974521c20bf19d9c3ff096e`.
- **A comparison** is one document exported with one of Vectorworks' DXF export settings (a profile, below): 568 comparisons in all. `tools/rosetta-check.sh` exports each document with vwx-export, reads both DXF files, and writes one row per comparison to the scoreboard, `tests/rosetta/scoreboard.tsv`.
- The comparison reads structure and content, not bytes: Vectorworks writes dates, GUIDs and save times that differ on every export.

## Summary

- **The same drawing as Vectorworks** (`same` in the tables): **437 of 568 comparisons.** Every compared measure is equal, or neither side writes anything.
- **More than Vectorworks, nothing less** (`more` in the tables): **72 of 568 comparisons.** Everything Vectorworks writes is there, and more: what vwx-export writes on switched-off layers (the content of hidden layers and classes, and the 3D form of an object next to its plan), a layer Vectorworks writes frozen, a solid's edges beside its faces, or the objects of a document where Vectorworks writes none.
- **Real gaps** (`gap` in the tables): **45 of 568 comparisons.** Vectorworks writes something that vwx-export does not.
- **Vectorworks' own difference** (`theirs` in the tables): **14 of 568 comparisons.** The drawings differ because of how Vectorworks writes its DXF, for the reason given with each one; vwx-export's drawing is not the one that is off.

Every comparison has a class, and each one gives its reason in the list of every comparison below.

A difference is not always missing support, so this page gives no single percentage: the classes say what a user gets.

| Profile | What Vectorworks exports | vwx-export flags | Comparisons | `same` | `more` | `gap` | `theirs` | `unclassified` |
|---|---|---|---:|---:|---:|---:|---:|---:|
| `dxf.top-plan` | 2D: the Top/Plan view of the visible design layers, hidden content as saved | `--omit-hidden-classes` | 133 | 108 | 17 | 6 | 2 | 0 |
| `dxf.all-content` | every object, 3D included, hidden content shown, classes as layers | `--classes-as-layers` | 178 | 121 | 24 | 26 | 7 | 0 |
| `dxf.all-content.design-layers` | the visible design layers in the saved view, hidden content as saved | `--omit-hidden-classes` | 129 | 105 | 16 | 6 | 2 | 0 |
| `dxf.visible-only` | every object, hidden content as saved, classes as layers | `--omit-hidden-classes --classes-as-layers` | 110 | 88 | 13 | 6 | 3 | 0 |
| `dxf.all-content.acis-off` | as dxf.all-content, with solids as 3D faces | `--classes-as-layers --vw-acis=0` | 18 | 15 | 2 | 1 | 0 | 0 |

## How a comparison is classified

The class comes from the scoreboards and the measurements recorded beside them, by the first of these rules that applies:

1. Every compared measure is equal: the same drawing.
2. Vectorworks writes no entity, and neither does vwx-export: the same drawing.
3. Vectorworks writes no entity, and vwx-export writes the document's objects: more than Vectorworks.
4. The comparison is equal when vwx-export runs with `--match-vectorworks`, and the default export differs only in columns that content on switched-off layers can change (types, layers, extent, blocks, inserts, hidden_layers): more than Vectorworks. That flag leaves out what the default export writes on switched-off layers: the content of hidden layers and classes, and the 3D form of an object next to its plan (docs/DXF.md). It also writes text positions and attributes as Vectorworks does, so a difference in geometry or attributes is not explained by it.
5. A measurement on the two DXF files, recorded with its evidence in `tests/rosetta/classes.tsv`: the class that row gives. Its evidence ends in "(measured)". A row whose comparison has changed since it was measured stops this page from being written.
6. Only the geometry and the header's extent box differ, and the board's own reading says the drawn rows match: the same drawing. `geom_tol` reads `exact`, `same-renamed` (a block named differently), `same-reordered` (a polygon from another start vertex or direction) or `within D` (no point more than 0.01 mm apart). An extent that alone differs is the box the DXF header states; every other column, the drawn objects included, is equal.
7. With `--match-vectorworks`, Vectorworks writes an entity type, or more entities of a type, than vwx-export, and vwx-export writes nothing in their place, or writes something other than a 3DSOLID where Vectorworks writes a 3DSOLID: a real gap.
8. An exporter defect named in `tests/rosetta/open-rows.tsv`: a real gap.
9. Anything else: not yet classified, with the columns that differ.

The columns compared:

- `types`: entity counts by type in model space.
- `layers`: entity counts by layer.
- `geom`: a digest of the drawn geometry.
- `solid`: a digest of the 2D SOLID entities.
- `extent`: the drawing extent.
- `blocks`: block definitions, and how many hold entities.
- `inserts`: INSERT entities.
- `attrib`: ATTRIB entities, visible and invisible.
- `solids`: the topology and box of each ACIS body.
- `hidden_layers`: vwx-export has an off layer the reference does not.

A 3DSOLID is DXF's solid entity. It stores its shape as an ACIS body, the solid-modelling format AutoCAD reads.

## Real gaps

What a user would notice, with the comparisons that show it. Each is something Vectorworks draws and vwx-export does not, or draws differently. The list of every comparison below gives the measured detail.

| What is missing or different | Comparisons | Documents |
|---|---:|---|
| In mechanical plug-in objects, some parts are drawn as their edges or left out: solids the exporter cannot read yet | 12 | `plugin.combined.01`, `plugin.combined.02`, `plugin.combined.03`, `plugin.combined.04`, `plugin.combined.05a`, `plugin.combined.05ba`, `plugin.combined.06`, `plugin.combined.09`, `plugin.combined.10`, `plugin.combined.12`, `plugin.combined.13`, `plugin.combined.14` |
| A worksheet's cell text is missing | 5 | `annotation.worksheet.database`, `annotation.worksheet.formula` |
| A callout's text is missing | 4 | `annotation.callout.single` |
| A radius dimension's text and leader are placed differently | 4 | `annotation.dimension.radial` |
| A viewport's contents are missing: Vectorworks draws the model that the viewport shows, and vwx-export writes nothing there or a 3D solid instead | 4 | `ix.mech.viewport-crop-annotation-visibility` |
| An angle dimension's number is written another way | 4 | `annotation.dimension.angular` |
| A rounded end marker on a line points about a quarter of a degree off | 3 | `option.markers` |
| Default export only: a sheet's viewports are left out, as the default export writes design layers rather than the active sheet; with --match-vectorworks the drawings are equal | 2 | `annotation.sheet.multiple` |
| In mechanical plug-in objects, some parts are drawn as their edges: solids the exporter cannot write as solids yet | 2 | `plugin.combined.07`, `plugin.combined.08` |
| A complex line type is drawn as a plain line; its repeating pattern is missing | 1 | `option.linetype.complex` |
| A solid is drawn as its edges, not as a solid | 1 | `solid.cylinder.subtract_sphere` |
| Default export only: a sheet's title block is left out, as the default export writes design layers rather than the active sheet; with --match-vectorworks the drawings are equal, the title block's fields included | 1 | `annotation.title_block.single` |
| Default export only: a sheet's two viewports are left out, as the default export writes design layers rather than the active sheet | 1 | `annotation.viewport.hidden_line` |
| With the no-solids setting, a solid's 3D faces are missing and only its edges are drawn | 1 | `solid.cylinder.subtract_sphere` |

## By kind of object

A kind is the first two parts of the case name. The 2D column is profile `dxf.top-plan`, the all-content column `dxf.all-content`. The other profiles are in the summary and in the list of every comparison below. A `-` means the corpus has no comparison of that profile for the kind.

| Kind | Cases | 2D (Top/Plan) | All content, 3D included |
|---|---:|---|---|
| `annotation.bitmap` | 2 | 2 same | 2 same |
| `annotation.callout` | 1 | 1 gap | 1 gap |
| `annotation.dimension` | 10 | 2 same, 2 gap | 8 same, 2 gap |
| `annotation.sheet` | 1 | 1 same | 1 gap |
| `annotation.text` | 2 | 2 same | 2 same |
| `annotation.title_block` | 1 | - | 1 gap |
| `annotation.viewport` | 3 | 1 same, 2 more | 2 more, 1 gap |
| `annotation.worksheet` | 2 | 1 gap | 2 gap |
| `building.column` | 1 | 1 more | 1 more |
| `building.curtain_wall` | 1 | 1 same | 1 same |
| `building.door` | 1 | 1 more | 1 same |
| `building.roof` | 2 | 1 same | 2 same |
| `building.roof_face` | 1 | - | 1 same |
| `building.site_model` | 1 | 1 more | 1 same |
| `building.slab` | 1 | 1 more | 1 more |
| `building.space` | 1 | 1 more | 1 same |
| `building.stair` | 1 | 1 more | 1 more |
| `building.wall` | 5 | 3 same | 4 same, 1 more |
| `building.window` | 1 | 1 more | 1 same |
| `container.group` | 2 | 2 same | 2 same |
| `container.layer` | 5 | 2 same | 2 same, 1 theirs |
| `container.layer_link` | 1 | 1 same | 1 same |
| `container.symbol` | 7 | 5 same, 2 more | 5 same, 2 more |
| `control.blank` | 2 | 2 same | 2 same |
| `document.georeference` | 1 | 1 same | 1 same |
| `document.layer_scale` | 3 | 3 same | 3 same |
| `document.origin` | 1 | 1 same | 1 same |
| `document.polybreak` | 1 | - | 1 same |
| `document.units` | 5 | 5 same | 5 same |
| `document.working_plane` | 1 | 1 same | 1 same |
| `entertainment.lighting_device` | 1 | 1 more | 1 more |
| `entertainment.seating_section` | 1 | - | 1 same |
| `entertainment.soft_goods` | 1 | - | 1 same |
| `ix.mech` | 5 | 3 same, 1 more, 1 gap | 1 same, 3 more, 1 gap |
| `ix.planar` | 11 | 11 same | 5 same, 4 more, 2 theirs |
| `ix.spatial` | 10 | 10 same | 10 same |
| `landscape.hardscape` | 1 | - | 1 more |
| `landscape.plant` | 1 | 1 more | 1 more |
| `nurbs.curve` | 2 | 2 same | 2 same |
| `nurbs.from_conversion` | 1 | 1 same | 1 same |
| `nurbs.loft` | 1 | 1 same | 1 same |
| `nurbs.surface` | 2 | 2 same | 2 same |
| `option.class` | 1 | - | 1 same |
| `option.drop_shadow` | 1 | 1 same | 1 same |
| `option.fill` | 4 | 3 same, 1 theirs | 3 same, 1 theirs |
| `option.hatch` | 1 | - | 1 same |
| `option.linetype` | 1 | - | 1 gap |
| `option.markers` | 1 | 1 gap | 1 gap |
| `option.opacity` | 1 | 1 same | 1 same |
| `option.pen_fill_colour` | 1 | 1 same | 1 same |
| `planar.arc` | 2 | 2 same | 2 same |
| `planar.circle` | 1 | 1 same | 1 same |
| `planar.line` | 1 | 1 same | 1 same |
| `planar.locus` | 1 | 1 same | 1 same |
| `planar.oval` | 1 | 1 same | 1 same |
| `planar.polygon` | 2 | 2 same | 2 same |
| `planar.polyline` | 1 | 1 same | 1 same |
| `planar.rect` | 1 | 1 same | 1 same |
| `planar.rrect` | 1 | 1 same | 1 same |
| `plugin.combined` | 15 | - | 1 more, 14 gap |
| `plugin.hidden_class` | 1 | 1 same | 1 more |
| `resource.class` | 2 | 2 same | 1 same, 1 more |
| `resource.folder` | 1 | 1 same | 1 same |
| `resource.gradient` | 1 | 1 same | 1 same |
| `resource.hatch` | 2 | 2 same | 2 same |
| `resource.linetype` | 1 | 1 same | 1 same |
| `resource.material` | 1 | 1 more | 1 more |
| `resource.record` | 1 | 1 more | 1 more |
| `resource.slab_style` | 1 | 1 more | 1 more |
| `resource.text_style` | 1 | 1 same | 1 same |
| `resource.wall_style` | 1 | 1 same | 1 same |
| `solid.cone` | 1 | 1 same | 1 same |
| `solid.csg` | 3 | 2 same, 1 theirs | 2 same, 1 theirs |
| `solid.cylinder` | 1 | - | 1 gap |
| `solid.extrude` | 1 | - | 1 same |
| `solid.generic` | 1 | 1 same | 1 same |
| `solid.hemisphere` | 1 | 1 same | 1 same |
| `solid.shell` | 2 | 1 same | 2 same |
| `solid.sphere` | 2 | 1 same | 1 same, 1 theirs |
| `solid.sweep` | 1 | - | 1 theirs |
| `solid.tapered_extrude` | 1 | - | 1 same |
| `spatial.extrude` | 1 | 1 same | 1 same |
| `spatial.extrude_along_path` | 1 | - | 1 same |
| `spatial.floor` | 1 | - | 1 same |
| `spatial.light` | 1 | 1 same | 1 same |
| `spatial.locus3d` | 1 | 1 same | 1 same |
| `spatial.mesh` | 2 | 2 same | 2 same |
| `spatial.mxtrd` | 1 | 1 same | 1 same |
| `spatial.poly3d` | 1 | 1 same | 1 same |
| `spatial.sweep` | 2 | 1 same | 2 same |
| `spatial.tapered_extrude` | 1 | - | 1 same |

## What the export reports it left out

`vwx-export dxf` writes one `vwx-export/1` JSON row on stderr for each 3D object it writes as an approximation, writes nothing for or does not reach, and for each 2D graphic node that writes no entity (docs/DXF.md, "The report"). These are the rows of status `omitted` (nothing written) and `fallback` (an approximation written) from the exports of profile `dxf.all-content`, counted over the corpus. In the detail, `N` stands for a number of four or more digits, such as a source offset or a size limit. CSG (constructive solid geometry) is a solid built as a tree of unions, subtractions and intersections; NURBS (non-uniform rational B-splines) are the curves and surfaces of free-form objects.

| Node type | Kind | Status | Reason | Detail | Rows | Cases | First case |
|---:|---|---|---|---|---:|---:|---|
| 81 | graphic | omitted | missing_dxf_mapping | td81 light: no LIGHT writer | 1 | 1 | `spatial.light.point` |
| 24 | object | omitted | missing_decoder | uneven_levels; wire no_result | 1 | 1 | `plugin.combined.11` |
| 24 | object | omitted | missing_topology | degenerate; wire no_result | 15 | 1 | `plugin.combined.14` |
| 34 | object | fallback | missing_topology | no_result; lattice cells as 144 3DFACE | 1 | 1 | `plugin.combined.13` |
| 34 | object | fallback | missing_topology | no_result; lattice cells as 15 3DFACE | 1 | 1 | `plugin.combined.10` |
| 34 | object | fallback | missing_topology | no_result; lattice cells as 150 3DFACE | 4 | 1 | `plugin.combined.12` |
| 34 | object | fallback | missing_topology | no_result; lattice cells as 27 3DFACE | 5 | 1 | `plugin.combined.12` |
| 34 | object | fallback | missing_topology | no_result; lattice cells as N 3DFACE | 1 | 1 | `plugin.combined.02` |
| 38 | object | omitted | missing_topology | no_result; wire no_result | 16 | 3 | `plugin.combined.10` |
| 84 | object | fallback | missing_decoder | curved_face; spline_solid declined: pcurve_foot; b_surface faces 2 of 7 meshed with N points, deviation 8.532e-3 mm sampled. 2 faces over the point budget and 8 other faces as wire. proved bound 4.746e0 mm, loop distance 1.875e-12 mm, dropped 0 zero-area triangles | 1 | 1 | `plugin.combined.08` |
| 84 | object | fallback | missing_decoder | curved_face; spline_solid declined: wire_only chart_closed | 2 | 2 | `plugin.combined.04` |
| 84 | object | fallback | missing_decoder | curved_face; spline_solid declined: wire_only edge_ends | 1 | 1 | `plugin.combined.02` |
| 84 | object | fallback | missing_decoder | curved_face; spline_solid declined: wire_only fit_nodes | 3 | 2 | `plugin.combined.02` |
| 84 | object | fallback | missing_decoder | curved_face; spline_solid declined: wire_only fit_normal | 1 | 1 | `plugin.combined.05a` |
| 84 | object | fallback | missing_decoder | curved_face; spline_solid declined: wire_only intersection_edge | 1 | 1 | `solid.cylinder.subtract_sphere` |
| 84 | object | fallback | missing_decoder | curved_face; spline_solid declined: wire_only lump_ring | 1 | 1 | `plugin.combined.01` |
| 84 | object | fallback | missing_decoder | curved_face; spline_solid declined: wire_only pcurve_foot | 2 | 2 | `plugin.combined.05a` |
| 84 | object | fallback | missing_decoder | curved_face; spline_solid declined: wire_only ring_cone | 2 | 1 | `plugin.combined.04` |
| 84 | object | fallback | missing_decoder | curved_face; spline_solid declined: wire_only ring_edge | 1 | 1 | `plugin.combined.12` |
| 85 | object | fallback | missing_decoder | td85 cached_mesh points=65 faces=65 triangles=126; spline_solid declined: td95_solid_no_result | 4 | 4 | `ix.spatial.156868e1946a` |
| 111 | object | fallback | missing_dxf_mapping | trim of td113 N: td113 curved spline_solid net=2x2 degree=1x1 rational=false edges=1 singular=0,0 | 7 | 4 | `plugin.combined.07` |
| 111 | object | fallback | missing_dxf_mapping | trim of td113 N: td113 curved trim_polygon sampled deviation=3.357e-3 mm points=34 triangles=32 dropped=0; spline_solid declined: curved_loops | 2 | 1 | `plugin.combined.05a` |
| 111 | object | fallback | missing_dxf_mapping | trim of td113 N: td113 curved trim_polygon sampled deviation=7.822e-3 mm points=32 triangles=30 dropped=0; spline_solid declined: curved_twist | 1 | 1 | `plugin.combined.07` |
| 111 | object | fallback | missing_dxf_mapping | trim of td113 N: td113 full_rectangle spline_solid net=2x2 degree=1x1 rational=false edges=4 singular=0,0 | 8 | 2 | `nurbs.from_conversion.extrude` |
| 111 | object | fallback | missing_dxf_mapping | trim of td113 N: td113 polygon spline_solid net=2x2 degree=1x1 rational=false edges=4 singular=0,0 | 4 | 1 | `spatial.tapered_extrude.single` |
| 111 | object | fallback | missing_dxf_mapping | trim of td113 N: td113 rectangle spline_solid net=2x7 degree=1x3 rational=true edges=2 singular=1,0 | 1 | 1 | `nurbs.surface.revolved` |
| 111 | object | fallback | missing_dxf_mapping | trim of td113 N: td113 rectangle spline_solid net=2x7 degree=1x3 rational=true edges=3 singular=0,0 | 6 | 2 | `nurbs.surface.revolved` |
| 111 | object | omitted | missing_topology | trim of td113 N: target omitted. td113 trim_domain; spline_solid declined: trim_domain | 2 | 1 | `ix.mech.rational-surface-trim-hole-units` |
| 113 | object | fallback | missing_dxf_mapping | td113 curved trim_polygon sampled deviation=3.357e-3 mm points=34 triangles=32 dropped=0; spline_solid declined: curved_loops | 2 | 1 | `plugin.combined.05a` |
| 113 | object | fallback | missing_dxf_mapping | td113 curved trim_polygon sampled deviation=7.822e-3 mm points=32 triangles=30 dropped=0; spline_solid declined: curved_twist | 1 | 1 | `plugin.combined.07` |
| 113 | object | fallback | missing_dxf_mapping | td113 untrimmed rectangle_grid sampled deviation=1.297e-1 mm points=N triangles=N dropped=0; spline_solid declined: closed_singular | 1 | 1 | `plugin.combined.10` |
| 113 | object | omitted | missing_topology | td113 trim_domain; spline_solid declined: trim_domain | 1 | 1 | `ix.mech.rational-surface-trim-hole-units` |

## Known gaps

The tables above show what the corpus measures. These are the known gaps it does not show: rules with no direct
proof, differences the scoreboard reads as equal or does not read, and the limits of the approximations.

### Open points

- **Vectorworks 2008 documents.** vwx-export writes the layers, the class definitions, the symbols, groups, plug-in
  objects and records, and the lines, 2D loci, rectangles, polygons, polylines, rounded rectangles, arcs, end markers,
  texts and extrudes of a Vectorworks 2008 document (format tokens `VW12.5` and `VW13.0`), and leaves out the other
  record types and what sits inside unmapped containers. Its nodes have a 40-byte header and shorter records
  (docs/format/nodes.md). Layer name, scale, kind (`1` design, `2` sheet at body `+518`), visibility (`0` visible, `-1`
  hidden at body `+172`) and the active-layer bit (header `+19`) are read, and the report names each record type that is
  not read, with its count. Those kind, visibility and active values separate the 9 sheet layers and 2 hidden design
  layers from the other layers across the 47 layers of the 15 published documents with no exception, and Vectorworks
  2027 Viewer's layer list shows the same kind, visibility and active layer on two of them (`kludgebuttons.vwx` and
  `Icon drawing.vwx`); no Vectorworks 2008 DXF export of these documents is available, and one that disagrees would
  change these offsets in `appendLayer2008` (`src/vwx_container.zig`).
  `solid` and `visible` exit 2 on it. `info` and `sections` read its header, and `decode` reads its node chain, and all
  15 documents published in https://github.com/brudgers/VectorScriptTools (Unlicense)
  decode to the end of the file. Six of them hold empty header-only nodes of type 128 after rectangles, whose
  purpose is not read; `decode` leaves them out and counts them. The documents measured against Vectorworks'
  own DXF span format tokens `VW20.0.2` to `VW24.0.0`, and two published `VW20.0.1` documents decode; other
  versions are untested.
- **Marker scale of Pascal-layout layers.** Dimension and end markers take their size from the layer's scale. In the
  Pascal-layout layer record of a Vectorworks 2008 document and of the `VW20`/`VW21` documents that use it, that scale
  is read at `+248` (`src/complete_export.zig`), where `tests/public/vw2008-kludgemacor.vwx` holds 0.0 and
  `tests/public/vw2016-marionette-circle.vwx` holds 5.3e-315, a value next to 0. With 0, dimension markers are left out
  (`dimensionEnds` in `src/record_attrs.zig` needs a scale above 0); with the second value, markers would be drawn at
  about 0 size. Neither file draws a dimension or an end marker, so no output shows it. Both records hold 1.0 at `+300`,
  where the Vectorworks 2008 scale for `$LTSCALE` is read (`findLayerName` in `src/vwx_container.zig`). A document of
  either layout with dimensions or arrows would show which offset holds the marker scale (attach it to a GitHub issue).
- **Hidden content.** With `--match-vectorworks`, design layers saved hidden are left out, as Vectorworks' DXF
  export does with Export set to All Visible Design Layers (`container.layer.hidden_design`). With
  `--match-vectorworks --vw-export=all-design`, saved-hidden design layers are written as visible DXF layers, with no
  `(hidden)` suffix (`exportDxf` in `src/complete_export.zig`). Whether Vectorworks' All Design Layers dialog setting
  leaves those layers on or turns them off (`flag 70`) in the DXF table is unmeasured against a rosetta All Design
  Layers reference: a document with a hidden design layer holding an object, with its DXF exported under each Export
  choice, would settle it (attach them to a GitHub issue). Without `--match-vectorworks`, hidden
  layers are written, with `(hidden)` in the layer name. Their 3D form goes on `<layer> (3D) (hidden)`. A hidden
  class's objects are written on those switched-off layers too, and a viewer shows them only after turning the
  layers on. When Vectorworks exports classes as layers with hidden classes shown, it writes a hidden class's
  objects on its class layer, frozen (`container.symbol.hidden_class_2d`); with hidden classes as saved, it leaves
  them out. `--match-vectorworks --classes-as-layers` writes them on the frozen class layer in the same way, and
  `--match-vectorworks` alone leaves them out.
- **Text ascent.** A text's insertion point depends on its font's ascent, which the file does not store. The
  default, 0.900, fits the texts of the rosetta corpus. Some documents fit 0.905, and their texts land 0.5 % of the
  text height off; `--text-ascent=0.905` places them.
- **Turned layers with an offset.** A design layer can store a view of its own and an offset. With
  `--match-vectorworks`, when the document was saved with a sheet layer active, a design layer whose view turns it
  out of plan and has an offset is written in 3D on layer `0`, each point at `p M + t`, as the one rosetta reference
  that holds such layers writes them. When a design layer was active at save, or without `--match-vectorworks`, each
  design layer stays on its own layer in layer coordinates. A turned layer saved with a design layer active and
  exported by Vectorworks with its turn applied is not measured.
- **Viewports inside a group or plug-in on a sheet.** With `--match-vectorworks --vw-export=current-layer` and a
  sheet layer active at save, the export writes in model space only the design layers that the sheet's viewports
  show. Both the paper-space viewport writer and the design-layer filter (`sheetShownLayers` in
  `src/complete_export.zig`) read viewports (type 122) placed directly on the sheet layer. A plug-in object (type
  86) on a sheet, such as a graphic legend, holds viewports of its own, which show the plug-in's own layers
  rather than design layers, so the export does not read them. Whether Vectorworks exports a design layer shown only
  by a viewport inside a plain group (type 11) on a sheet is unmeasured (none of the rosetta sources groups a sheet
  viewport); the direct-child rule is kept with high confidence, and walking type 11 children in `sheetShownLayers`
  (`src/complete_export.zig:584`) and `PlanWriter.emitLayer` (`:4764`) flips it if a grouped sheet viewport is
  reported.
- **Closed 3D polygons.** A 3D polygon is written closed only when bit 0 of its closed byte is set. Vectorworks
  draws `plugin.combined.13`'s path polygon and `spatial.poly3d.asym` that way. The same rule writes the 5 Bezier
  polygons of the Roadway object in `plugin.combined.13` open. Vectorworks draws those as filled faces, so no
  reference shows their outline directly.
- **Weight-0 objects directly on a design layer.** A filled 2D object of line weight 0 writes its fill without an
  outline. An unfilled one keeps its outline in the default export, and `--match-vectorworks` writes nothing for it.
  The rule covers objects placed directly on a design layer too, but no case in the corpus has one, so that part is
  untested.
- **Arrows longer than an arc's diameter.** An end marker on such an arc turns atan(1/2), about 26.6 degrees, off the
  arc's tangent towards its centre. One arc in the corpus (`option.markers`) measures this case, and a turn of 26.625
  degrees fits it as well.
- **Plug-in record fields computed at export.** Vectorworks fills some fields of a plug-in's record from the
  plug-in's parameters when it exports. vwx-export writes the values the file stores, so such a field can be
  empty or hold a value from an earlier state of the plug-in. A title block's 'File Name' is the exception: it
  takes the name of the file being exported, as Vectorworks writes it.

### Approximations

- A curved solid that the solid reader and the spline writer both decline, and none of whose B-surface faces
  meshes, is written as the cached wire Vectorworks stores: its edges, with no faces. Its `fallback` row says
  `spline_solid declined: wire_only` and the cause.
- A curved solid written from the cached facets Vectorworks stores has a `fallback` row that says
  `deviation=unknown`.
- A NURBS surface that the spline writer declines is written as a polyface mesh. Its deviation is sampled, not
  proved, and a size limit can leave a surface out.
- A CSG face with a trim the decoder does not read, or one that needs more mesh points than its budget, is left
  out. The solid's cached wire draws its edges.

### A document's own gaps

`vwx-export dxf input.vwx output.dxf 2> report.jsonl` keeps the stderr rows. A row of status `omitted` names
an object the export reached and wrote nothing for, a `fallback` row an approximation, and an `unreached` row
an object that no design layer places. Each row gives the source offset, the node type, `reason` and `detail`.
`src/export_report.zig` defines the fields.

## Every comparison

<details><summary>568 comparisons</summary>

| Case | Profile | Class | Evidence |
|---|---|---|---|
| `annotation.bitmap.asym` | `dxf.all-content` | `same` | every column equal |
| `annotation.bitmap.asym` | `dxf.all-content.design-layers` | `same` | every column equal |
| `annotation.bitmap.asym` | `dxf.top-plan` | `same` | every column equal |
| `annotation.bitmap.asym` | `dxf.visible-only` | `same` | every column equal |
| `annotation.bitmap.rotated_cropped` | `dxf.all-content` | `same` | every column equal |
| `annotation.bitmap.rotated_cropped` | `dxf.all-content.design-layers` | `same` | every column equal |
| `annotation.bitmap.rotated_cropped` | `dxf.top-plan` | `same` | every column equal |
| `annotation.callout.single` | `dxf.all-content` | `gap` | a callout's text is missing (the file holds the text but not where Vectorworks sets it or at what size: Vectorworks lays the text out when it exports) (measured) |
| `annotation.callout.single` | `dxf.all-content.design-layers` | `gap` | a callout's text is missing (the file holds the text but not where Vectorworks sets it or at what size: Vectorworks lays the text out when it exports) (measured) |
| `annotation.callout.single` | `dxf.top-plan` | `gap` | a callout's text is missing (the file holds the text but not where Vectorworks sets it or at what size: Vectorworks lays the text out when it exports) (measured) |
| `annotation.callout.single` | `dxf.visible-only` | `gap` | a callout's text is missing (the file holds the text but not where Vectorworks sets it or at what size: Vectorworks lays the text out when it exports) (measured) |
| `annotation.dimension.angular` | `dxf.all-content` | `gap` | an angle dimension's number is written another way ('270°' where Vectorworks writes '270,00°'); the text is in the same place (measured) |
| `annotation.dimension.angular` | `dxf.all-content.design-layers` | `gap` | an angle dimension's number is written another way ('270°' where Vectorworks writes '270,00°'); the text is in the same place (measured) |
| `annotation.dimension.angular` | `dxf.top-plan` | `gap` | an angle dimension's number is written another way ('270°' where Vectorworks writes '270,00°'); the text is in the same place (measured) |
| `annotation.dimension.angular` | `dxf.visible-only` | `gap` | an angle dimension's number is written another way ('270°' where Vectorworks writes '270,00°'); the text is in the same place (measured) |
| `annotation.dimension.associative` | `dxf.all-content` | `same` | every column equal |
| `annotation.dimension.associative` | `dxf.all-content.design-layers` | `same` | every column equal |
| `annotation.dimension.associative` | `dxf.top-plan` | `same` | every column equal |
| `annotation.dimension.associative` | `dxf.visible-only` | `same` | every column equal |
| `annotation.dimension.linear` | `dxf.all-content` | `same` | every column equal |
| `annotation.dimension.linear` | `dxf.all-content.design-layers` | `same` | every column equal |
| `annotation.dimension.linear` | `dxf.top-plan` | `same` | every column equal |
| `annotation.dimension.linear` | `dxf.visible-only` | `same` | every column equal |
| `annotation.dimension.radial` | `dxf.all-content` | `gap` | a radius dimension's text and leader are placed differently (measured) |
| `annotation.dimension.radial` | `dxf.all-content.design-layers` | `gap` | a radius dimension's text and leader are placed differently (measured) |
| `annotation.dimension.radial` | `dxf.top-plan` | `gap` | a radius dimension's text and leader are placed differently (measured) |
| `annotation.dimension.radial` | `dxf.visible-only` | `gap` | a radius dimension's text and leader are placed differently (measured) |
| `annotation.dimension.standard` | `dxf.all-content` | `same` | every column equal |
| `annotation.dimension.units_1_1.cm` | `dxf.all-content` | `same` | every column equal |
| `annotation.dimension.units_1_1.feet_inch` | `dxf.all-content` | `same` | every column equal |
| `annotation.dimension.units_1_1.inch` | `dxf.all-content` | `same` | every column equal |
| `annotation.dimension.units_1_1.m` | `dxf.all-content` | `same` | every column equal |
| `annotation.dimension.units_1_1.mm` | `dxf.all-content` | `same` | every column equal |
| `annotation.sheet.multiple` | `dxf.all-content` | `gap` | default export only: a sheet's viewports are left out, as the default export writes design layers rather than the active sheet; with --match-vectorworks the drawings are equal (measured) |
| `annotation.sheet.multiple` | `dxf.all-content.design-layers` | `same` | the same drawing: the viewports' content is on its own layers, where Vectorworks puts it on layer 0 (measured) |
| `annotation.sheet.multiple` | `dxf.top-plan` | `same` | the same drawing: the viewports' content is on its own layers, where Vectorworks puts it on layer 0 (measured) |
| `annotation.sheet.multiple` | `dxf.visible-only` | `gap` | default export only: a sheet's viewports are left out, as the default export writes design layers rather than the active sheet; with --match-vectorworks the drawings are equal (measured) |
| `annotation.text.asym` | `dxf.all-content` | `same` | every column equal |
| `annotation.text.asym` | `dxf.all-content.design-layers` | `same` | every column equal |
| `annotation.text.asym` | `dxf.top-plan` | `same` | every column equal |
| `annotation.text.asym` | `dxf.visible-only` | `same` | every column equal |
| `annotation.text.multiline_styled` | `dxf.all-content` | `same` | every column equal |
| `annotation.text.multiline_styled` | `dxf.all-content.design-layers` | `same` | every column equal |
| `annotation.text.multiline_styled` | `dxf.top-plan` | `same` | every column equal |
| `annotation.title_block.single` | `dxf.all-content` | `gap` | default export only: a sheet's title block is left out, as the default export writes design layers rather than the active sheet; with --match-vectorworks the drawings are equal, the title block's fields included (measured) |
| `annotation.viewport.elevation` | `dxf.all-content` | `more` | equal with `--match-vectorworks`; differs in types, layers, extent |
| `annotation.viewport.elevation` | `dxf.all-content.design-layers` | `same` | the same drawing: the viewport's 3D solids are on their own layer, where Vectorworks puts them on layer 0 (measured) |
| `annotation.viewport.elevation` | `dxf.top-plan` | `same` | the same drawing: the viewport's 3D solids are on their own layer, where Vectorworks puts them on layer 0 (measured) |
| `annotation.viewport.elevation` | `dxf.visible-only` | `more` | equal with `--match-vectorworks`; differs in types, layers, extent |
| `annotation.viewport.hidden_line` | `dxf.all-content` | `gap` | default export only: a sheet's two viewports are left out, as the default export writes design layers rather than the active sheet (the two 3DSOLIDs, 0, 0, 0 to 3000, 1000, 1200 mm and 0, 0, 1200 to 1000, 1000, 2000 mm, are on layer None, where Vectorworks places them through block Rosetta-Model (3D); with --match-vectorworks the two viewports and their borders are written) (measured) |
| `annotation.viewport.hidden_line` | `dxf.all-content.design-layers` | `more` | vwx-export draws the model layer that the viewport shows, which Vectorworks writes frozen in this setting (measured) |
| `annotation.viewport.hidden_line` | `dxf.top-plan` | `more` | vwx-export draws the model layer that the viewport shows, which Vectorworks writes frozen in this setting (measured) |
| `annotation.viewport.sheet` | `dxf.all-content` | `more` | equal with `--match-vectorworks`; differs in types, layers, extent |
| `annotation.viewport.sheet` | `dxf.all-content.design-layers` | `more` | vwx-export draws the model layer that the viewport shows, which Vectorworks writes frozen in this setting (measured) |
| `annotation.viewport.sheet` | `dxf.top-plan` | `more` | vwx-export draws the model layer that the viewport shows, which Vectorworks writes frozen in this setting (measured) |
| `annotation.viewport.sheet` | `dxf.visible-only` | `more` | equal with `--match-vectorworks`; differs in types, layers, extent |
| `annotation.worksheet.database` | `dxf.all-content` | `gap` | a worksheet's cell text is missing (Vectorworks writes each cell as it computes it when it exports, in its own number format; the file keeps a formula's last result but not the values of a database row) (measured) |
| `annotation.worksheet.formula` | `dxf.all-content` | `gap` | a worksheet's cell text is missing (Vectorworks writes each cell as it computes it when it exports, in its own number format; the file keeps a formula's last result but not the values of a database row) (measured) |
| `annotation.worksheet.formula` | `dxf.all-content.design-layers` | `gap` | a worksheet's cell text is missing (Vectorworks writes each cell as it computes it when it exports, in its own number format; the file keeps a formula's last result but not the values of a database row) (measured) |
| `annotation.worksheet.formula` | `dxf.top-plan` | `gap` | a worksheet's cell text is missing (Vectorworks writes each cell as it computes it when it exports, in its own number format; the file keeps a formula's last result but not the values of a database row) (measured) |
| `annotation.worksheet.formula` | `dxf.visible-only` | `gap` | a worksheet's cell text is missing (Vectorworks writes each cell as it computes it when it exports, in its own number format; the file keeps a formula's last result but not the values of a database row) (measured) |
| `building.column.free` | `dxf.all-content` | `more` | equal with `--match-vectorworks`; differs in blocks |
| `building.column.free` | `dxf.all-content.design-layers` | `more` | equal with `--match-vectorworks`; differs in blocks |
| `building.column.free` | `dxf.top-plan` | `more` | equal with `--match-vectorworks`; differs in blocks |
| `building.column.free` | `dxf.visible-only` | `more` | equal with `--match-vectorworks`; differs in blocks |
| `building.curtain_wall.straight` | `dxf.all-content` | `same` | every column equal |
| `building.curtain_wall.straight` | `dxf.all-content.design-layers` | `same` | every column equal |
| `building.curtain_wall.straight` | `dxf.top-plan` | `same` | every column equal |
| `building.curtain_wall.straight` | `dxf.visible-only` | `same` | every column equal |
| `building.door.free` | `dxf.all-content` | `same` | the same drawing: Vectorworks gives the content nested in a block no layer where vwx-export uses layer 0, and names some blocks without the ' (2D)' that vwx-export adds (measured) |
| `building.door.free` | `dxf.all-content.design-layers` | `more` | the same drawing, with a polygon starting at another vertex or running the other way; and the default export also writes the content of switched-off layers (blocks) |
| `building.door.free` | `dxf.top-plan` | `more` | the same drawing, with a polygon starting at another vertex or running the other way; and the default export also writes the content of switched-off layers (blocks) |
| `building.door.free` | `dxf.visible-only` | `same` | the same drawing: Vectorworks gives the content nested in a block no layer where vwx-export uses layer 0, and names some blocks without the ' (2D)' that vwx-export adds (measured) |
| `building.roof.hip` | `dxf.all-content` | `same` | every column equal |
| `building.roof.two_edges` | `dxf.all-content` | `same` | every column equal |
| `building.roof.two_edges` | `dxf.all-content.design-layers` | `same` | every column equal |
| `building.roof.two_edges` | `dxf.top-plan` | `same` | every column equal |
| `building.roof.two_edges` | `dxf.visible-only` | `same` | every column equal |
| `building.roof_face.single` | `dxf.all-content` | `same` | every column equal |
| `building.site_model.points` | `dxf.all-content` | `same` | the same drawing: Vectorworks gives the content nested in a block no layer where vwx-export uses layer 0, and names some blocks without the ' (2D)' that vwx-export adds; with --match-vectorworks the drawings are equal (measured) |
| `building.site_model.points` | `dxf.all-content.design-layers` | `more` | the default export also writes the 3D form of a hybrid object, on a switched-off layer; with --match-vectorworks the drawings are equal (measured) |
| `building.site_model.points` | `dxf.top-plan` | `more` | the default export also writes the 3D form of a hybrid object, on a switched-off layer; with --match-vectorworks the drawings are equal (measured) |
| `building.site_model.points` | `dxf.visible-only` | `same` | the same drawing: Vectorworks gives the content nested in a block no layer where vwx-export uses layer 0, and names some blocks without the ' (2D)' that vwx-export adds; with --match-vectorworks the drawings are equal (measured) |
| `building.slab.profile` | `dxf.all-content` | `more` | the same drawing, with a block named differently; and the default export also writes the content of switched-off layers (blocks) |
| `building.slab.profile` | `dxf.all-content.design-layers` | `more` | equal with `--match-vectorworks`; differs in blocks |
| `building.slab.profile` | `dxf.top-plan` | `more` | equal with `--match-vectorworks`; differs in blocks |
| `building.slab.profile` | `dxf.visible-only` | `more` | equal with `--match-vectorworks`; differs in blocks |
| `building.space.rect` | `dxf.all-content` | `same` | the same drawing: Vectorworks gives the content nested in a block no layer where vwx-export uses layer 0, and names some blocks without the ' (2D)' that vwx-export adds; with --match-vectorworks the drawings are equal (measured) |
| `building.space.rect` | `dxf.all-content.design-layers` | `more` | the default export also writes the 3D form of a hybrid object, on a switched-off layer; with --match-vectorworks the drawings are equal (measured) |
| `building.space.rect` | `dxf.top-plan` | `more` | the default export also writes the 3D form of a hybrid object, on a switched-off layer; with --match-vectorworks the drawings are equal (measured) |
| `building.space.rect` | `dxf.visible-only` | `same` | the same drawing: Vectorworks gives the content nested in a block no layer where vwx-export uses layer 0, and names some blocks without the ' (2D)' that vwx-export adds; with --match-vectorworks the drawings are equal (measured) |
| `building.stair.simple` | `dxf.all-content` | `more` | equal with `--match-vectorworks`; differs in blocks |
| `building.stair.simple` | `dxf.all-content.design-layers` | `more` | equal with `--match-vectorworks`; differs in blocks |
| `building.stair.simple` | `dxf.top-plan` | `more` | equal with `--match-vectorworks`; differs in blocks |
| `building.stair.simple` | `dxf.visible-only` | `more` | equal with `--match-vectorworks`; differs in blocks |
| `building.wall.curved` | `dxf.all-content` | `same` | every column equal |
| `building.wall.curved` | `dxf.all-content.design-layers` | `same` | every column equal |
| `building.wall.curved` | `dxf.top-plan` | `same` | every column equal |
| `building.wall.joined_l_t` | `dxf.all-content` | `same` | every column equal |
| `building.wall.joined_l_t` | `dxf.all-content.design-layers` | `same` | every column equal |
| `building.wall.joined_l_t` | `dxf.top-plan` | `same` | every column equal |
| `building.wall.straight` | `dxf.all-content` | `same` | every column equal |
| `building.wall.straight` | `dxf.all-content.design-layers` | `same` | every column equal |
| `building.wall.straight` | `dxf.top-plan` | `same` | every column equal |
| `building.wall.straight` | `dxf.visible-only` | `same` | every column equal |
| `building.wall.with_door_window` | `dxf.all-content` | `same` | the same drawing: Vectorworks gives the content nested in a block no layer where vwx-export uses layer 0, and names some blocks without the ' (2D)' that vwx-export adds (measured) |
| `building.wall.with_door_window_plugins` | `dxf.all-content` | `more` | the default export puts the content of a hidden class or layer on a switched-off layer, where Vectorworks shows it in this setting; with --match-vectorworks the drawings are equal (measured) |
| `building.window.free` | `dxf.all-content` | `same` | the same drawing: Vectorworks gives the content nested in a block no layer where vwx-export uses layer 0, and names some blocks without the ' (2D)' that vwx-export adds (measured) |
| `building.window.free` | `dxf.all-content.design-layers` | `more` | the same drawing, with a polygon starting at another vertex or running the other way; and the default export also writes the content of switched-off layers (blocks) |
| `building.window.free` | `dxf.top-plan` | `more` | the same drawing, with a polygon starting at another vertex or running the other way; and the default export also writes the content of switched-off layers (blocks) |
| `building.window.free` | `dxf.visible-only` | `same` | the same drawing: Vectorworks gives the content nested in a block no layer where vwx-export uses layer 0, and names some blocks without the ' (2D)' that vwx-export adds (measured) |
| `container.group.asym` | `dxf.all-content` | `same` | every column equal |
| `container.group.asym` | `dxf.all-content.design-layers` | `same` | every column equal |
| `container.group.asym` | `dxf.top-plan` | `same` | every column equal |
| `container.group.asym` | `dxf.visible-only` | `same` | every column equal |
| `container.group.hidden_class_member_visible` | `dxf.all-content` | `same` | only the DXF header's extent box differs (the box includes content on a switched-off layer) |
| `container.group.hidden_class_member_visible` | `dxf.top-plan` | `same` | every column equal |
| `container.layer.design_elevated` | `dxf.all-content` | `same` | every column equal |
| `container.layer.design_elevated` | `dxf.all-content.design-layers` | `same` | every column equal |
| `container.layer.design_elevated` | `dxf.top-plan` | `same` | every column equal |
| `container.layer.design_elevated` | `dxf.visible-only` | `same` | every column equal |
| `container.layer.frames_base` | `dxf.all-content.design-layers` | `same` | every column equal |
| `container.layer.frames_iso` | `dxf.all-content.design-layers` | `same` | every column equal |
| `container.layer.hidden_design` | `dxf.all-content` | `same` | every column equal |
| `container.layer.hidden_design` | `dxf.top-plan` | `same` | every column equal |
| `container.layer.sheet_hidden_class` | `dxf.all-content` | `theirs` | in the settings that show hidden content, Vectorworks writes hidden content at 25.4x (millimetre numbers under an inch header); a visible copy of the same polygon is written at the right size by both (ix.planar.939badf6bd41) (measured) |
| `container.layer_link.design` | `dxf.all-content` | `same` | every column equal |
| `container.layer_link.design` | `dxf.all-content.design-layers` | `same` | every column equal |
| `container.layer_link.design` | `dxf.top-plan` | `same` | every column equal |
| `container.layer_link.design` | `dxf.visible-only` | `same` | every column equal |
| `container.symbol.def_instance` | `dxf.all-content` | `more` | equal with `--match-vectorworks`; differs in blocks |
| `container.symbol.def_instance` | `dxf.all-content.design-layers` | `more` | equal with `--match-vectorworks`; differs in blocks |
| `container.symbol.def_instance` | `dxf.top-plan` | `more` | equal with `--match-vectorworks`; differs in blocks |
| `container.symbol.def_instance` | `dxf.visible-only` | `more` | equal with `--match-vectorworks`; differs in blocks |
| `container.symbol.hidden_class_2d` | `dxf.all-content` | `same` | every column equal |
| `container.symbol.hidden_class_2d` | `dxf.top-plan` | `same` | every column equal |
| `container.symbol.hidden_class_3d` | `dxf.all-content` | `same` | every column equal |
| `container.symbol.hidden_class_3d` | `dxf.top-plan` | `same` | every column equal |
| `container.symbol.hybrid_hidden_2d` | `dxf.all-content` | `more` | equal with `--match-vectorworks`; differs in blocks |
| `container.symbol.hybrid_hidden_2d` | `dxf.top-plan` | `more` | equal with `--match-vectorworks`; differs in blocks |
| `container.symbol.mirror_3d` | `dxf.all-content` | `same` | every column equal |
| `container.symbol.mirror_3d` | `dxf.all-content.design-layers` | `same` | every column equal |
| `container.symbol.mirror_3d` | `dxf.top-plan` | `same` | every column equal |
| `container.symbol.mirror_3d` | `dxf.visible-only` | `same` | every column equal |
| `container.symbol.nested` | `dxf.all-content` | `same` | every column equal |
| `container.symbol.nested` | `dxf.all-content.design-layers` | `same` | every column equal |
| `container.symbol.nested` | `dxf.top-plan` | `same` | every column equal |
| `container.symbol.nested` | `dxf.visible-only` | `same` | every column equal |
| `container.symbol.nested_3d` | `dxf.all-content` | `same` | every column equal |
| `container.symbol.nested_3d` | `dxf.all-content.design-layers` | `same` | every column equal |
| `container.symbol.nested_3d` | `dxf.top-plan` | `same` | every column equal |
| `container.symbol.nested_3d` | `dxf.visible-only` | `same` | every column equal |
| `control.blank.imperial` | `dxf.all-content` | `same` | every column equal |
| `control.blank.imperial` | `dxf.all-content.design-layers` | `same` | every column equal |
| `control.blank.imperial` | `dxf.top-plan` | `same` | every column equal |
| `control.blank.imperial` | `dxf.visible-only` | `same` | every column equal |
| `control.blank.mm` | `dxf.all-content` | `same` | every column equal |
| `control.blank.mm` | `dxf.all-content.design-layers` | `same` | every column equal |
| `control.blank.mm` | `dxf.top-plan` | `same` | every column equal |
| `control.blank.mm` | `dxf.visible-only` | `same` | every column equal |
| `document.georeference.epsg` | `dxf.all-content` | `same` | only the DXF header's extent box differs (no drawn object sets that edge) |
| `document.georeference.epsg` | `dxf.all-content.design-layers` | `same` | only the DXF header's extent box differs (no drawn object sets that edge) |
| `document.georeference.epsg` | `dxf.top-plan` | `same` | only the DXF header's extent box differs (no drawn object sets that edge) |
| `document.georeference.epsg` | `dxf.visible-only` | `same` | only the DXF header's extent box differs (no drawn object sets that edge) |
| `document.layer_scale.1_1` | `dxf.all-content` | `same` | every column equal |
| `document.layer_scale.1_1` | `dxf.all-content.design-layers` | `same` | every column equal |
| `document.layer_scale.1_1` | `dxf.top-plan` | `same` | every column equal |
| `document.layer_scale.1_1` | `dxf.visible-only` | `same` | every column equal |
| `document.layer_scale.1_100` | `dxf.all-content` | `same` | every column equal |
| `document.layer_scale.1_100` | `dxf.all-content.design-layers` | `same` | every column equal |
| `document.layer_scale.1_100` | `dxf.top-plan` | `same` | every column equal |
| `document.layer_scale.1_100` | `dxf.visible-only` | `same` | every column equal |
| `document.layer_scale.1_50` | `dxf.all-content` | `same` | every column equal |
| `document.layer_scale.1_50` | `dxf.all-content.design-layers` | `same` | every column equal |
| `document.layer_scale.1_50` | `dxf.top-plan` | `same` | every column equal |
| `document.layer_scale.1_50` | `dxf.visible-only` | `same` | every column equal |
| `document.origin.offset` | `dxf.all-content` | `same` | every column equal |
| `document.origin.offset` | `dxf.all-content.design-layers` | `same` | every column equal |
| `document.origin.offset` | `dxf.top-plan` | `same` | every column equal |
| `document.origin.offset` | `dxf.visible-only` | `same` | every column equal |
| `document.polybreak` | `dxf.all-content` | `same` | every column equal |
| `document.units.cm` | `dxf.all-content` | `same` | every column equal |
| `document.units.cm` | `dxf.all-content.design-layers` | `same` | every column equal |
| `document.units.cm` | `dxf.top-plan` | `same` | every column equal |
| `document.units.cm` | `dxf.visible-only` | `same` | every column equal |
| `document.units.feet_inch` | `dxf.all-content` | `same` | every column equal |
| `document.units.feet_inch` | `dxf.all-content.design-layers` | `same` | every column equal |
| `document.units.feet_inch` | `dxf.top-plan` | `same` | every column equal |
| `document.units.feet_inch` | `dxf.visible-only` | `same` | every column equal |
| `document.units.inch` | `dxf.all-content` | `same` | every column equal |
| `document.units.inch` | `dxf.all-content.design-layers` | `same` | every column equal |
| `document.units.inch` | `dxf.top-plan` | `same` | every column equal |
| `document.units.inch` | `dxf.visible-only` | `same` | every column equal |
| `document.units.m` | `dxf.all-content` | `same` | every column equal |
| `document.units.m` | `dxf.all-content.design-layers` | `same` | every column equal |
| `document.units.m` | `dxf.top-plan` | `same` | every column equal |
| `document.units.m` | `dxf.visible-only` | `same` | every column equal |
| `document.units.mm` | `dxf.all-content` | `same` | every column equal |
| `document.units.mm` | `dxf.all-content.design-layers` | `same` | every column equal |
| `document.units.mm` | `dxf.top-plan` | `same` | every column equal |
| `document.units.mm` | `dxf.visible-only` | `same` | every column equal |
| `document.working_plane.tilted` | `dxf.all-content` | `same` | every column equal |
| `document.working_plane.tilted` | `dxf.all-content.design-layers` | `same` | every column equal |
| `document.working_plane.tilted` | `dxf.top-plan` | `same` | every column equal |
| `document.working_plane.tilted` | `dxf.visible-only` | `same` | every column equal |
| `entertainment.lighting_device.single` | `dxf.all-content` | `more` | only the DXF header's extent box differs (a drawn object sets that edge; the drawn objects compare equal); and the default export also writes the content of switched-off layers (blocks) |
| `entertainment.lighting_device.single` | `dxf.all-content.design-layers` | `more` | only the DXF header's extent box differs (a drawn object sets that edge; the drawn objects compare equal); and the default export also writes the content of switched-off layers (blocks) |
| `entertainment.lighting_device.single` | `dxf.top-plan` | `more` | only the DXF header's extent box differs (a drawn object sets that edge; the drawn objects compare equal); and the default export also writes the content of switched-off layers (blocks) |
| `entertainment.lighting_device.single` | `dxf.visible-only` | `more` | only the DXF header's extent box differs (a drawn object sets that edge; the drawn objects compare equal); and the default export also writes the content of switched-off layers (blocks) |
| `entertainment.seating_section.single` | `dxf.all-content` | `same` | only the DXF header's extent box differs (a drawn object sets that edge; the drawn objects compare equal) |
| `entertainment.soft_goods.single` | `dxf.all-content` | `same` | every column equal |
| `ix.mech.hybrid-2d-3d-class-override` | `dxf.all-content` | `more` | equal with `--match-vectorworks`; differs in blocks |
| `ix.mech.hybrid-2d-3d-class-override` | `dxf.all-content.design-layers` | `same` | every column equal |
| `ix.mech.hybrid-2d-3d-class-override` | `dxf.top-plan` | `same` | every column equal |
| `ix.mech.hybrid-2d-3d-class-override` | `dxf.visible-only` | `same` | every column equal |
| `ix.mech.nested-reflected-elevated-hidden` | `dxf.all-content` | `more` | the default export puts the content of a hidden class or layer on a switched-off layer, where Vectorworks writes its layer frozen in this setting (measured) |
| `ix.mech.nested-reflected-elevated-hidden` | `dxf.all-content.design-layers` | `same` | every column equal |
| `ix.mech.nested-reflected-elevated-hidden` | `dxf.top-plan` | `same` | every column equal |
| `ix.mech.nested-reflected-elevated-hidden` | `dxf.visible-only` | `same` | every column equal |
| `ix.mech.rational-surface-trim-hole-units` | `dxf.all-content` | `same` | neither side writes an entity |
| `ix.mech.rational-surface-trim-hole-units` | `dxf.all-content.design-layers` | `same` | neither side writes an entity |
| `ix.mech.rational-surface-trim-hole-units` | `dxf.top-plan` | `same` | neither side writes an entity |
| `ix.mech.rational-surface-trim-hole-units` | `dxf.visible-only` | `same` | neither side writes an entity |
| `ix.mech.repeated-shared-distinct-metadata` | `dxf.all-content` | `more` | equal with `--match-vectorworks`; differs in blocks |
| `ix.mech.repeated-shared-distinct-metadata` | `dxf.all-content.design-layers` | `more` | equal with `--match-vectorworks`; differs in blocks |
| `ix.mech.repeated-shared-distinct-metadata` | `dxf.top-plan` | `more` | equal with `--match-vectorworks`; differs in blocks |
| `ix.mech.repeated-shared-distinct-metadata` | `dxf.visible-only` | `more` | equal with `--match-vectorworks`; differs in blocks |
| `ix.mech.viewport-crop-annotation-visibility` | `dxf.all-content` | `gap` | a viewport's contents are missing: Vectorworks draws the model that the viewport shows, and vwx-export writes nothing there or a 3D solid instead (measured) |
| `ix.mech.viewport-crop-annotation-visibility` | `dxf.all-content.design-layers` | `gap` | a viewport's contents are missing: Vectorworks draws the model that the viewport shows, and vwx-export writes nothing there or a 3D solid instead (measured) |
| `ix.mech.viewport-crop-annotation-visibility` | `dxf.top-plan` | `gap` | a viewport's contents are missing: Vectorworks draws the model that the viewport shows, and vwx-export writes nothing there or a 3D solid instead (measured) |
| `ix.mech.viewport-crop-annotation-visibility` | `dxf.visible-only` | `gap` | a viewport's contents are missing: Vectorworks draws the model that the viewport shows, and vwx-export writes nothing there or a 3D solid instead (measured) |
| `ix.planar.08a344dc9f96` | `dxf.all-content` | `more` | equal with `--match-vectorworks`; differs in extent |
| `ix.planar.08a344dc9f96` | `dxf.all-content.design-layers` | `same` | every column equal |
| `ix.planar.08a344dc9f96` | `dxf.top-plan` | `same` | every column equal |
| `ix.planar.08a344dc9f96` | `dxf.visible-only` | `same` | every column equal |
| `ix.planar.18e402f11398` | `dxf.all-content` | `same` | every column equal |
| `ix.planar.18e402f11398` | `dxf.all-content.design-layers` | `same` | every column equal |
| `ix.planar.18e402f11398` | `dxf.top-plan` | `same` | every column equal |
| `ix.planar.18e402f11398` | `dxf.visible-only` | `same` | every column equal |
| `ix.planar.4c9fe9c05a47` | `dxf.all-content` | `same` | every column equal |
| `ix.planar.4c9fe9c05a47` | `dxf.all-content.design-layers` | `same` | every column equal |
| `ix.planar.4c9fe9c05a47` | `dxf.top-plan` | `same` | every column equal |
| `ix.planar.4c9fe9c05a47` | `dxf.visible-only` | `same` | every column equal |
| `ix.planar.7108ea3f547f` | `dxf.all-content` | `more` | equal with `--match-vectorworks`; differs in extent |
| `ix.planar.7108ea3f547f` | `dxf.all-content.design-layers` | `same` | every column equal |
| `ix.planar.7108ea3f547f` | `dxf.top-plan` | `same` | every column equal |
| `ix.planar.7108ea3f547f` | `dxf.visible-only` | `same` | every column equal |
| `ix.planar.76a55dfa0e99` | `dxf.all-content` | `same` | every column equal |
| `ix.planar.76a55dfa0e99` | `dxf.all-content.design-layers` | `same` | every column equal |
| `ix.planar.76a55dfa0e99` | `dxf.top-plan` | `same` | every column equal |
| `ix.planar.76a55dfa0e99` | `dxf.visible-only` | `same` | every column equal |
| `ix.planar.939badf6bd41` | `dxf.all-content` | `same` | every column equal |
| `ix.planar.939badf6bd41` | `dxf.all-content.design-layers` | `same` | every column equal |
| `ix.planar.939badf6bd41` | `dxf.top-plan` | `same` | every column equal |
| `ix.planar.939badf6bd41` | `dxf.visible-only` | `same` | every column equal |
| `ix.planar.acdd57e27bec` | `dxf.all-content` | `more` | the default export puts the content of a hidden class or layer on a switched-off layer, where Vectorworks shows it in this setting; with --match-vectorworks the drawings are equal (measured) |
| `ix.planar.acdd57e27bec` | `dxf.all-content.design-layers` | `same` | neither side writes an entity |
| `ix.planar.acdd57e27bec` | `dxf.top-plan` | `same` | neither side writes an entity |
| `ix.planar.acdd57e27bec` | `dxf.visible-only` | `more` | the default export puts the content of a hidden class or layer on a switched-off layer, where Vectorworks shows it in this setting; with --match-vectorworks the drawings are equal (measured) |
| `ix.planar.b592862becd2` | `dxf.all-content` | `theirs` | in the settings that show hidden content, Vectorworks writes hidden content at 25.4x (millimetre numbers under an inch header); a visible copy of the same polygon is written at the right size by both (ix.planar.939badf6bd41) (measured) |
| `ix.planar.b592862becd2` | `dxf.all-content.design-layers` | `same` | neither side writes an entity |
| `ix.planar.b592862becd2` | `dxf.top-plan` | `same` | neither side writes an entity |
| `ix.planar.b592862becd2` | `dxf.visible-only` | `theirs` | in the settings that show hidden content, Vectorworks writes hidden content at 25.4x (millimetre numbers under an inch header); a visible copy of the same polygon is written at the right size by both (ix.planar.939badf6bd41) (measured) |
| `ix.planar.b88144920570` | `dxf.all-content` | `same` | every column equal |
| `ix.planar.b88144920570` | `dxf.all-content.design-layers` | `same` | every column equal |
| `ix.planar.b88144920570` | `dxf.top-plan` | `same` | every column equal |
| `ix.planar.b88144920570` | `dxf.visible-only` | `same` | every column equal |
| `ix.planar.c16429abac1c` | `dxf.all-content` | `theirs` | in the settings that show hidden content, Vectorworks writes hidden content at 25.4x (millimetre numbers under an inch header); a visible copy of the same polygon is written at the right size by both (ix.planar.939badf6bd41) (measured) |
| `ix.planar.c16429abac1c` | `dxf.all-content.design-layers` | `same` | neither side writes an entity |
| `ix.planar.c16429abac1c` | `dxf.top-plan` | `same` | neither side writes an entity |
| `ix.planar.c16429abac1c` | `dxf.visible-only` | `theirs` | in the settings that show hidden content, Vectorworks writes hidden content at 25.4x (millimetre numbers under an inch header); a visible copy of the same polygon is written at the right size by both (ix.planar.939badf6bd41) (measured) |
| `ix.planar.d064e8d18eb2` | `dxf.all-content` | `more` | equal with `--match-vectorworks`; differs in extent |
| `ix.planar.d064e8d18eb2` | `dxf.all-content.design-layers` | `same` | every column equal |
| `ix.planar.d064e8d18eb2` | `dxf.top-plan` | `same` | every column equal |
| `ix.planar.d064e8d18eb2` | `dxf.visible-only` | `same` | every column equal |
| `ix.spatial.156868e1946a` | `dxf.all-content` | `same` | only the DXF header's extent box differs (no drawn object sets that edge) |
| `ix.spatial.156868e1946a` | `dxf.all-content.design-layers` | `same` | every column equal |
| `ix.spatial.156868e1946a` | `dxf.top-plan` | `same` | every column equal |
| `ix.spatial.156868e1946a` | `dxf.visible-only` | `same` | every column equal |
| `ix.spatial.162f3d3ad09e` | `dxf.all-content` | `same` | every column equal |
| `ix.spatial.162f3d3ad09e` | `dxf.all-content.design-layers` | `same` | every column equal |
| `ix.spatial.162f3d3ad09e` | `dxf.top-plan` | `same` | every column equal |
| `ix.spatial.162f3d3ad09e` | `dxf.visible-only` | `same` | every column equal |
| `ix.spatial.1a3ba3f36c82` | `dxf.all-content` | `same` | every column equal |
| `ix.spatial.1a3ba3f36c82` | `dxf.all-content.design-layers` | `same` | every column equal |
| `ix.spatial.1a3ba3f36c82` | `dxf.top-plan` | `same` | every column equal |
| `ix.spatial.1a3ba3f36c82` | `dxf.visible-only` | `same` | every column equal |
| `ix.spatial.479efd6c5e84` | `dxf.all-content` | `same` | every column equal |
| `ix.spatial.479efd6c5e84` | `dxf.all-content.design-layers` | `same` | every column equal |
| `ix.spatial.479efd6c5e84` | `dxf.top-plan` | `same` | every column equal |
| `ix.spatial.479efd6c5e84` | `dxf.visible-only` | `same` | every column equal |
| `ix.spatial.6a273393b8fa` | `dxf.all-content` | `same` | only the DXF header's extent box differs (no drawn object sets that edge) |
| `ix.spatial.6a273393b8fa` | `dxf.all-content.design-layers` | `same` | every column equal |
| `ix.spatial.6a273393b8fa` | `dxf.top-plan` | `same` | every column equal |
| `ix.spatial.6a273393b8fa` | `dxf.visible-only` | `same` | every column equal |
| `ix.spatial.6f0844765639` | `dxf.all-content` | `same` | only the DXF header's extent box differs (no drawn object sets that edge) |
| `ix.spatial.6f0844765639` | `dxf.all-content.design-layers` | `same` | every column equal |
| `ix.spatial.6f0844765639` | `dxf.top-plan` | `same` | every column equal |
| `ix.spatial.6f0844765639` | `dxf.visible-only` | `same` | every column equal |
| `ix.spatial.7f9b5bd253be` | `dxf.all-content` | `same` | every column equal |
| `ix.spatial.7f9b5bd253be` | `dxf.all-content.design-layers` | `same` | every column equal |
| `ix.spatial.7f9b5bd253be` | `dxf.top-plan` | `same` | every column equal |
| `ix.spatial.7f9b5bd253be` | `dxf.visible-only` | `same` | every column equal |
| `ix.spatial.9f0fd0f5c94a` | `dxf.all-content` | `same` | every column equal |
| `ix.spatial.9f0fd0f5c94a` | `dxf.all-content.design-layers` | `same` | every column equal |
| `ix.spatial.9f0fd0f5c94a` | `dxf.top-plan` | `same` | every column equal |
| `ix.spatial.9f0fd0f5c94a` | `dxf.visible-only` | `same` | every column equal |
| `ix.spatial.ac39b9ac7ebb` | `dxf.all-content` | `same` | only the DXF header's extent box differs (no drawn object sets that edge) |
| `ix.spatial.ac39b9ac7ebb` | `dxf.all-content.design-layers` | `same` | every column equal |
| `ix.spatial.ac39b9ac7ebb` | `dxf.top-plan` | `same` | every column equal |
| `ix.spatial.ac39b9ac7ebb` | `dxf.visible-only` | `same` | every column equal |
| `ix.spatial.d26473bbb730` | `dxf.all-content` | `same` | every column equal |
| `ix.spatial.d26473bbb730` | `dxf.all-content.design-layers` | `same` | every column equal |
| `ix.spatial.d26473bbb730` | `dxf.top-plan` | `same` | every column equal |
| `ix.spatial.d26473bbb730` | `dxf.visible-only` | `same` | every column equal |
| `landscape.hardscape.single` | `dxf.all-content` | `more` | the same drawing, with a block named differently; and the default export also writes the content of switched-off layers (blocks) |
| `landscape.plant.single` | `dxf.all-content` | `more` | equal with `--match-vectorworks`; differs in blocks |
| `landscape.plant.single` | `dxf.all-content.design-layers` | `more` | equal with `--match-vectorworks`; differs in blocks |
| `landscape.plant.single` | `dxf.top-plan` | `more` | equal with `--match-vectorworks`; differs in blocks |
| `landscape.plant.single` | `dxf.visible-only` | `more` | equal with `--match-vectorworks`; differs in blocks |
| `nurbs.curve.closed_rational` | `dxf.all-content` | `same` | only the DXF header's extent box differs (a drawn object sets that edge; the drawn objects compare equal) |
| `nurbs.curve.closed_rational` | `dxf.all-content.design-layers` | `same` | only the DXF header's extent box differs (a drawn object sets that edge; the drawn objects compare equal) |
| `nurbs.curve.closed_rational` | `dxf.top-plan` | `same` | only the DXF header's extent box differs (a drawn object sets that edge; the drawn objects compare equal) |
| `nurbs.curve.cubic` | `dxf.all-content` | `same` | only the DXF header's extent box differs (a drawn object sets that edge; the drawn objects compare equal) |
| `nurbs.curve.cubic` | `dxf.all-content.acis-off` | `same` | only the DXF header's extent box differs (a drawn object sets that edge; the drawn objects compare equal) |
| `nurbs.curve.cubic` | `dxf.all-content.design-layers` | `same` | only the DXF header's extent box differs (a drawn object sets that edge; the drawn objects compare equal) |
| `nurbs.curve.cubic` | `dxf.top-plan` | `same` | only the DXF header's extent box differs (a drawn object sets that edge; the drawn objects compare equal) |
| `nurbs.curve.cubic` | `dxf.visible-only` | `same` | only the DXF header's extent box differs (a drawn object sets that edge; the drawn objects compare equal) |
| `nurbs.from_conversion.extrude` | `dxf.all-content` | `same` | every column equal |
| `nurbs.from_conversion.extrude` | `dxf.all-content.acis-off` | `same` | every column equal |
| `nurbs.from_conversion.extrude` | `dxf.all-content.design-layers` | `same` | every column equal |
| `nurbs.from_conversion.extrude` | `dxf.top-plan` | `same` | every column equal |
| `nurbs.from_conversion.extrude` | `dxf.visible-only` | `same` | every column equal |
| `nurbs.loft.closed` | `dxf.all-content` | `same` | every column equal |
| `nurbs.loft.closed` | `dxf.all-content.acis-off` | `same` | the same surface as 3D faces, meshed finer (19,920 faces where Vectorworks writes 288): all 182 of Vectorworks' vertices lie within 0.073 mm of vwx-export's mesh. Vectorworks' own facets sag up to 3.0 mm from the surface, and its header box is the box of the cached edges, which the faces pass by up to 0.18 mm (measured) |
| `nurbs.loft.closed` | `dxf.all-content.design-layers` | `same` | every column equal |
| `nurbs.loft.closed` | `dxf.top-plan` | `same` | every column equal |
| `nurbs.loft.closed` | `dxf.visible-only` | `same` | every column equal |
| `nurbs.surface.rational` | `dxf.all-content` | `same` | only the DXF header's extent box differs (no drawn object sets that edge) |
| `nurbs.surface.rational` | `dxf.all-content.acis-off` | `same` | the same surface as 3D faces, meshed finer (512 faces where Vectorworks writes 128): every vertex of Vectorworks' mesh lies on vwx-export's within 0.0001 mm (measured) |
| `nurbs.surface.rational` | `dxf.all-content.design-layers` | `same` | only the DXF header's extent box differs (no drawn object sets that edge) |
| `nurbs.surface.rational` | `dxf.top-plan` | `same` | only the DXF header's extent box differs (no drawn object sets that edge) |
| `nurbs.surface.rational` | `dxf.visible-only` | `same` | only the DXF header's extent box differs (no drawn object sets that edge) |
| `nurbs.surface.revolved` | `dxf.all-content` | `same` | A full revolution in both, with the seam turned 90° about the revolve axis: the seam ends are at the same height and radius, and the turn maps the surface onto itself (measured) |
| `nurbs.surface.revolved` | `dxf.all-content.design-layers` | `same` | A full revolution in both, with the seam turned 90° about the revolve axis: the seam ends are at the same height and radius, and the turn maps the surface onto itself (measured) |
| `nurbs.surface.revolved` | `dxf.top-plan` | `same` | A full revolution in both, with the seam turned 90° about the revolve axis: the seam ends are at the same height and radius, and the turn maps the surface onto itself (measured) |
| `option.class.fill_texture` | `dxf.all-content` | `same` | every column equal |
| `option.drop_shadow` | `dxf.all-content` | `same` | every column equal |
| `option.drop_shadow` | `dxf.all-content.design-layers` | `same` | every column equal |
| `option.drop_shadow` | `dxf.top-plan` | `same` | every column equal |
| `option.fill.gradient_applied` | `dxf.all-content` | `same` | every column equal |
| `option.fill.gradient_applied` | `dxf.all-content.design-layers` | `same` | every column equal |
| `option.fill.gradient_applied` | `dxf.top-plan` | `same` | every column equal |
| `option.fill.image_applied` | `dxf.all-content` | `same` | every column equal |
| `option.fill.image_applied` | `dxf.all-content.design-layers` | `same` | every column equal |
| `option.fill.image_applied` | `dxf.top-plan` | `same` | every column equal |
| `option.fill.texture_on_extrude` | `dxf.all-content` | `theirs` | the same body: the same sphere and planes, volume and area within 1 part in 10,000; Vectorworks writes it as 7 lumps of one face each, with no shared edge, where vwx-export writes one closed solid, and Vectorworks' intersection edges lie 0.048 mm off its own surfaces, where vwx-export's lie on them (measured) |
| `option.fill.texture_on_extrude` | `dxf.all-content.design-layers` | `theirs` | the same body: the same sphere and planes, volume and area within 1 part in 10,000; Vectorworks writes it as 7 lumps of one face each, with no shared edge, where vwx-export writes one closed solid, and Vectorworks' intersection edges lie 0.048 mm off its own surfaces, where vwx-export's lie on them (measured) |
| `option.fill.texture_on_extrude` | `dxf.top-plan` | `theirs` | the same body: the same sphere and planes, volume and area within 1 part in 10,000; Vectorworks writes it as 7 lumps of one face each, with no shared edge, where vwx-export writes one closed solid, and Vectorworks' intersection edges lie 0.048 mm off its own surfaces, where vwx-export's lie on them (measured) |
| `option.fill.tile_applied` | `dxf.all-content` | `same` | every column equal |
| `option.fill.tile_applied` | `dxf.all-content.design-layers` | `same` | every column equal |
| `option.fill.tile_applied` | `dxf.top-plan` | `same` | every column equal |
| `option.hatch.class_fill` | `dxf.all-content` | `same` | every column equal |
| `option.linetype.complex` | `dxf.all-content` | `gap` | a complex line type is drawn as a plain line; its repeating pattern is missing (Hot Water: Vectorworks writes a line type with a text element, whose dash lengths the file holds only as the style's drawn lines, one style to fit a rule on; Sine Wave: Vectorworks writes the line as a curve in a block, and the one example, a line exactly one wave long, cannot show whether the wave stretches or repeats) (measured) |
| `option.markers` | `dxf.all-content` | `gap` | a rounded end marker on a line points about a quarter of a degree off (19.67 degrees where Vectorworks has 19.90); the arrows on an arc are equal (measured) |
| `option.markers` | `dxf.all-content.design-layers` | `gap` | a rounded end marker on a line points about a quarter of a degree off (19.67 degrees where Vectorworks has 19.90); the arrows on an arc are equal (measured) |
| `option.markers` | `dxf.top-plan` | `gap` | a rounded end marker on a line points about a quarter of a degree off (19.67 degrees where Vectorworks has 19.90); the arrows on an arc are equal (measured) |
| `option.opacity` | `dxf.all-content` | `same` | every column equal |
| `option.opacity` | `dxf.all-content.design-layers` | `same` | every column equal |
| `option.opacity` | `dxf.top-plan` | `same` | every column equal |
| `option.pen_fill_colour` | `dxf.all-content` | `same` | every column equal |
| `option.pen_fill_colour` | `dxf.all-content.design-layers` | `same` | every column equal |
| `option.pen_fill_colour` | `dxf.top-plan` | `same` | every column equal |
| `planar.arc.asym` | `dxf.all-content` | `same` | every column equal |
| `planar.arc.asym` | `dxf.all-content.design-layers` | `same` | every column equal |
| `planar.arc.asym` | `dxf.top-plan` | `same` | every column equal |
| `planar.arc.asym` | `dxf.visible-only` | `same` | every column equal |
| `planar.arc.true` | `dxf.all-content` | `same` | every column equal |
| `planar.arc.true` | `dxf.all-content.design-layers` | `same` | every column equal |
| `planar.arc.true` | `dxf.top-plan` | `same` | every column equal |
| `planar.circle.asym` | `dxf.all-content` | `same` | every column equal |
| `planar.circle.asym` | `dxf.all-content.design-layers` | `same` | every column equal |
| `planar.circle.asym` | `dxf.top-plan` | `same` | every column equal |
| `planar.line.asym` | `dxf.all-content` | `same` | every column equal |
| `planar.line.asym` | `dxf.all-content.design-layers` | `same` | every column equal |
| `planar.line.asym` | `dxf.top-plan` | `same` | every column equal |
| `planar.line.asym` | `dxf.visible-only` | `same` | every column equal |
| `planar.locus.asym` | `dxf.all-content` | `same` | every column equal |
| `planar.locus.asym` | `dxf.all-content.design-layers` | `same` | every column equal |
| `planar.locus.asym` | `dxf.top-plan` | `same` | every column equal |
| `planar.locus.asym` | `dxf.visible-only` | `same` | every column equal |
| `planar.oval.asym` | `dxf.all-content` | `same` | every column equal |
| `planar.oval.asym` | `dxf.all-content.design-layers` | `same` | every column equal |
| `planar.oval.asym` | `dxf.top-plan` | `same` | every column equal |
| `planar.oval.asym` | `dxf.visible-only` | `same` | every column equal |
| `planar.polygon.asym` | `dxf.all-content` | `same` | every column equal |
| `planar.polygon.asym` | `dxf.all-content.design-layers` | `same` | every column equal |
| `planar.polygon.asym` | `dxf.top-plan` | `same` | every column equal |
| `planar.polygon.asym` | `dxf.visible-only` | `same` | every column equal |
| `planar.polygon.from_polyline` | `dxf.all-content` | `same` | every column equal |
| `planar.polygon.from_polyline` | `dxf.all-content.design-layers` | `same` | every column equal |
| `planar.polygon.from_polyline` | `dxf.top-plan` | `same` | every column equal |
| `planar.polygon.from_polyline` | `dxf.visible-only` | `same` | every column equal |
| `planar.polyline.asym` | `dxf.all-content` | `same` | every column equal |
| `planar.polyline.asym` | `dxf.all-content.design-layers` | `same` | every column equal |
| `planar.polyline.asym` | `dxf.top-plan` | `same` | every column equal |
| `planar.polyline.asym` | `dxf.visible-only` | `same` | every column equal |
| `planar.rect.asym` | `dxf.all-content` | `same` | every column equal |
| `planar.rect.asym` | `dxf.all-content.design-layers` | `same` | every column equal |
| `planar.rect.asym` | `dxf.top-plan` | `same` | every column equal |
| `planar.rect.asym` | `dxf.visible-only` | `same` | every column equal |
| `planar.rrect.asym` | `dxf.all-content` | `same` | every column equal |
| `planar.rrect.asym` | `dxf.all-content.design-layers` | `same` | every column equal |
| `planar.rrect.asym` | `dxf.top-plan` | `same` | every column equal |
| `planar.rrect.asym` | `dxf.visible-only` | `same` | every column equal |
| `plugin.combined.01` | `dxf.all-content` | `gap` | in mechanical plug-in objects, some parts are drawn as their edges or left out: solids the exporter cannot read yet (the report rows below list them) (measured) |
| `plugin.combined.02` | `dxf.all-content` | `gap` | in mechanical plug-in objects, some parts are drawn as their edges or left out: solids the exporter cannot read yet (the report rows below list them) (measured) |
| `plugin.combined.03` | `dxf.all-content` | `gap` | in mechanical plug-in objects, some parts are drawn as their edges or left out: solids the exporter cannot read yet (the report rows below list them) (measured) |
| `plugin.combined.04` | `dxf.all-content` | `gap` | in mechanical plug-in objects, some parts are drawn as their edges or left out: solids the exporter cannot read yet (the report rows below list them) (measured) |
| `plugin.combined.05a` | `dxf.all-content` | `gap` | in mechanical plug-in objects, some parts are drawn as their edges or left out: solids the exporter cannot read yet (the report rows below list them) (measured) |
| `plugin.combined.05ba` | `dxf.all-content` | `gap` | in mechanical plug-in objects, some parts are drawn as their edges or left out: solids the exporter cannot read yet (the report rows below list them) (measured) |
| `plugin.combined.06` | `dxf.all-content` | `gap` | in mechanical plug-in objects, some parts are drawn as their edges or left out: solids the exporter cannot read yet (the report rows below list them) (measured) |
| `plugin.combined.07` | `dxf.all-content` | `gap` | in mechanical plug-in objects, some parts are drawn as their edges: solids the exporter cannot write as solids yet (the report rows below list them) (measured) |
| `plugin.combined.08` | `dxf.all-content` | `gap` | in mechanical plug-in objects, some parts are drawn as their edges: solids the exporter cannot write as solids yet (the report rows below list them) (measured) |
| `plugin.combined.09` | `dxf.all-content` | `gap` | in mechanical plug-in objects, some parts are drawn as their edges or left out: solids the exporter cannot read yet (the report rows below list them) (measured) |
| `plugin.combined.10` | `dxf.all-content` | `gap` | in mechanical plug-in objects, some parts are drawn as their edges or left out: solids the exporter cannot read yet (the report rows below list them) (measured) |
| `plugin.combined.11` | `dxf.all-content` | `more` | the default export also writes the 3D form of a hybrid object, on a switched-off layer; with --match-vectorworks the drawings are equal (measured) |
| `plugin.combined.12` | `dxf.all-content` | `gap` | in mechanical plug-in objects, some parts are drawn as their edges or left out: solids the exporter cannot read yet (the report rows below list them) (measured) |
| `plugin.combined.13` | `dxf.all-content` | `gap` | in mechanical plug-in objects, some parts are drawn as their edges or left out: solids the exporter cannot read yet (the report rows below list them) (measured) |
| `plugin.combined.14` | `dxf.all-content` | `gap` | in mechanical plug-in objects, some parts are drawn as their edges or left out: solids the exporter cannot read yet (the report rows below list them) (measured) |
| `plugin.hidden_class` | `dxf.all-content` | `more` | the default export puts the content of a hidden class or layer on a switched-off layer, where Vectorworks shows it in this setting; with --match-vectorworks the drawings are equal (measured) |
| `plugin.hidden_class` | `dxf.top-plan` | `same` | the same drawing: Vectorworks gives the content nested in a block no layer where vwx-export uses layer 0, and names some blocks without the ' (2D)' that vwx-export adds (measured) |
| `resource.class.attributes` | `dxf.all-content` | `same` | every column equal |
| `resource.class.attributes` | `dxf.all-content.design-layers` | `same` | every column equal |
| `resource.class.attributes` | `dxf.top-plan` | `same` | every column equal |
| `resource.class.attributes` | `dxf.visible-only` | `same` | every column equal |
| `resource.class.visibility` | `dxf.all-content` | `more` | equal with `--match-vectorworks`; differs in extent |
| `resource.class.visibility` | `dxf.all-content.design-layers` | `same` | every column equal |
| `resource.class.visibility` | `dxf.top-plan` | `same` | every column equal |
| `resource.class.visibility` | `dxf.visible-only` | `same` | every column equal |
| `resource.folder.symbol` | `dxf.all-content` | `same` | neither side writes an entity |
| `resource.folder.symbol` | `dxf.all-content.design-layers` | `same` | neither side writes an entity |
| `resource.folder.symbol` | `dxf.top-plan` | `same` | neither side writes an entity |
| `resource.folder.symbol` | `dxf.visible-only` | `same` | neither side writes an entity |
| `resource.gradient.three_stop` | `dxf.all-content` | `same` | neither side writes an entity |
| `resource.gradient.three_stop` | `dxf.all-content.design-layers` | `same` | neither side writes an entity |
| `resource.gradient.three_stop` | `dxf.top-plan` | `same` | neither side writes an entity |
| `resource.gradient.three_stop` | `dxf.visible-only` | `same` | neither side writes an entity |
| `resource.hatch.placed` | `dxf.all-content` | `same` | every column equal |
| `resource.hatch.placed` | `dxf.all-content.design-layers` | `same` | every column equal |
| `resource.hatch.placed` | `dxf.top-plan` | `same` | every column equal |
| `resource.hatch.placed` | `dxf.visible-only` | `same` | every column equal |
| `resource.hatch.two_layer` | `dxf.all-content` | `same` | neither side writes an entity |
| `resource.hatch.two_layer` | `dxf.all-content.design-layers` | `same` | neither side writes an entity |
| `resource.hatch.two_layer` | `dxf.top-plan` | `same` | neither side writes an entity |
| `resource.hatch.two_layer` | `dxf.visible-only` | `same` | neither side writes an entity |
| `resource.linetype.dashed` | `dxf.all-content` | `same` | every column equal |
| `resource.linetype.dashed` | `dxf.all-content.design-layers` | `same` | every column equal |
| `resource.linetype.dashed` | `dxf.top-plan` | `same` | every column equal |
| `resource.linetype.dashed` | `dxf.visible-only` | `same` | every column equal |
| `resource.material.simple` | `dxf.all-content` | `more` | Vectorworks writes no entity; vwx-export writes the case's objects |
| `resource.material.simple` | `dxf.all-content.design-layers` | `more` | Vectorworks writes no entity; vwx-export writes the case's objects |
| `resource.material.simple` | `dxf.top-plan` | `more` | Vectorworks writes no entity; vwx-export writes the case's objects |
| `resource.material.simple` | `dxf.visible-only` | `more` | Vectorworks writes no entity; vwx-export writes the case's objects |
| `resource.record.attached` | `dxf.all-content` | `more` | Vectorworks writes no entity; vwx-export writes the case's objects |
| `resource.record.attached` | `dxf.all-content.design-layers` | `more` | Vectorworks writes no entity; vwx-export writes the case's objects |
| `resource.record.attached` | `dxf.top-plan` | `more` | Vectorworks writes no entity; vwx-export writes the case's objects |
| `resource.record.attached` | `dxf.visible-only` | `more` | Vectorworks writes no entity; vwx-export writes the case's objects |
| `resource.slab_style.named` | `dxf.all-content` | `more` | equal with `--match-vectorworks`; differs in blocks |
| `resource.slab_style.named` | `dxf.all-content.design-layers` | `more` | equal with `--match-vectorworks`; differs in blocks |
| `resource.slab_style.named` | `dxf.top-plan` | `more` | equal with `--match-vectorworks`; differs in blocks |
| `resource.slab_style.named` | `dxf.visible-only` | `more` | equal with `--match-vectorworks`; differs in blocks |
| `resource.text_style.applied` | `dxf.all-content` | `same` | every column equal |
| `resource.text_style.applied` | `dxf.all-content.design-layers` | `same` | every column equal |
| `resource.text_style.applied` | `dxf.top-plan` | `same` | every column equal |
| `resource.text_style.applied` | `dxf.visible-only` | `same` | every column equal |
| `resource.wall_style.named` | `dxf.all-content` | `same` | every column equal |
| `resource.wall_style.named` | `dxf.all-content.design-layers` | `same` | every column equal |
| `resource.wall_style.named` | `dxf.top-plan` | `same` | every column equal |
| `resource.wall_style.named` | `dxf.visible-only` | `same` | every column equal |
| `solid.cone.asym` | `dxf.all-content` | `same` | every column equal |
| `solid.cone.asym` | `dxf.all-content.acis-off` | `same` | every column equal |
| `solid.cone.asym` | `dxf.all-content.design-layers` | `same` | every column equal |
| `solid.cone.asym` | `dxf.top-plan` | `same` | every column equal |
| `solid.cone.asym` | `dxf.visible-only` | `same` | every column equal |
| `solid.csg.add` | `dxf.all-content` | `same` | the same planes and sphere; edges within 0.0041 mm (Vectorworks places the sphere's seam elsewhere, so it has one edge and one vertex more) (measured) |
| `solid.csg.add` | `dxf.all-content.acis-off` | `same` | the same solid as 3D faces, meshed finer (873 faces where Vectorworks writes 364): all 303 of Vectorworks' vertices lie within 0.091 mm of vwx-export's mesh, inside the 0.1 mm both meshes keep to the sphere (Vectorworks' own facets sag 0.04 to 0.1 mm). vwx-export writes no edge beside the faces (measured) |
| `solid.csg.add` | `dxf.all-content.design-layers` | `same` | the same planes and sphere; edges within 0.0041 mm (Vectorworks places the sphere's seam elsewhere, so it has one edge and one vertex more) (measured) |
| `solid.csg.add` | `dxf.top-plan` | `same` | the same planes and sphere; edges within 0.0041 mm (Vectorworks places the sphere's seam elsewhere, so it has one edge and one vertex more) (measured) |
| `solid.csg.add` | `dxf.visible-only` | `same` | the same planes and sphere; edges within 0.0041 mm (Vectorworks places the sphere's seam elsewhere, so it has one edge and one vertex more) (measured) |
| `solid.csg.intersect` | `dxf.all-content` | `theirs` | the same faces; Vectorworks' intersection edge lies 0.044 mm off its own plane and sphere, vwx-export's lies on both (edges 0.057 mm apart) (measured) |
| `solid.csg.intersect` | `dxf.all-content.acis-off` | `same` | the same solid as 3D faces, meshed finer (693 faces where Vectorworks writes 506): all 426 of Vectorworks' vertices lie within 0.053 mm of vwx-export's mesh, inside the 0.1 mm both meshes keep to the sphere (Vectorworks' own facets sag 0.04 to 0.1 mm). vwx-export writes no edge beside the faces (measured) |
| `solid.csg.intersect` | `dxf.all-content.design-layers` | `theirs` | the same faces; Vectorworks' intersection edge lies 0.044 mm off its own plane and sphere, vwx-export's lies on both (edges 0.057 mm apart) (measured) |
| `solid.csg.intersect` | `dxf.top-plan` | `theirs` | the same faces; Vectorworks' intersection edge lies 0.044 mm off its own plane and sphere, vwx-export's lies on both (edges 0.057 mm apart) (measured) |
| `solid.csg.intersect` | `dxf.visible-only` | `theirs` | the same faces; Vectorworks' intersection edge lies 0.044 mm off its own plane and sphere, vwx-export's lies on both (edges 0.057 mm apart) (measured) |
| `solid.csg.subtract` | `dxf.all-content` | `same` | the same planes and sphere; edges within 0.0041 mm (Vectorworks places the sphere's seam elsewhere, so it has one edge and one vertex more) (measured) |
| `solid.csg.subtract` | `dxf.all-content.acis-off` | `same` | the same solid as 3D faces, meshed finer (705 faces where Vectorworks writes 258): all 202 of Vectorworks' vertices lie within 0.090 mm of vwx-export's mesh, inside the 0.1 mm both meshes keep to the sphere (Vectorworks' own facets sag 0.04 to 0.1 mm). vwx-export writes no edge beside the faces (measured) |
| `solid.csg.subtract` | `dxf.all-content.design-layers` | `same` | the same planes and sphere; edges within 0.0041 mm (Vectorworks places the sphere's seam elsewhere, so it has one edge and one vertex more) (measured) |
| `solid.csg.subtract` | `dxf.top-plan` | `same` | the same planes and sphere; edges within 0.0041 mm (Vectorworks places the sphere's seam elsewhere, so it has one edge and one vertex more) (measured) |
| `solid.csg.subtract` | `dxf.visible-only` | `same` | the same planes and sphere; edges within 0.0041 mm (Vectorworks places the sphere's seam elsewhere, so it has one edge and one vertex more) (measured) |
| `solid.cylinder.subtract_sphere` | `dxf.all-content` | `gap` | a solid is drawn as its edges, not as a solid (Vectorworks writes 1 3DSOLID more than vwx-export; vwx-export writes 10 POLYLINE in its place; vwx-export does not read a cylinder that is stored as an ellipse swept along a line) (measured) |
| `solid.cylinder.subtract_sphere` | `dxf.all-content.acis-off` | `gap` | with the no-solids setting, a solid's 3D faces are missing and only its edges are drawn (Vectorworks writes 388 3DFACE; vwx-export writes 10 3D polylines, POLYLINE flag 8, and no face; with this setting vwx-export meshes a solid whose curved faces are B-splines or spheres, and this one also has a cylinder stored as an ellipse swept along a line, which vwx-export does not read) (measured) |
| `solid.extrude.circle` | `dxf.all-content` | `same` | every column equal |
| `solid.extrude.circle` | `dxf.all-content.acis-off` | `same` | the same solid as 3D faces: both caps are the same 32-sided polygon with the same vertices, triangulated another way, and the sides are equal. Vectorworks adds 2 zero-area 3DFACE along the seam line, which are the 2 extra faces (measured) |
| `solid.generic.from_csg` | `dxf.all-content` | `same` | the same planes and sphere; edges within 0.0041 mm (Vectorworks places the sphere's seam elsewhere, so it has one edge and one vertex more) (measured) |
| `solid.generic.from_csg` | `dxf.all-content.acis-off` | `same` | the same solid as 3D faces, meshed finer (705 faces where Vectorworks writes 258): all 202 of Vectorworks' vertices lie within 0.090 mm of vwx-export's mesh, inside the 0.1 mm both meshes keep to the sphere (Vectorworks' own facets sag 0.04 to 0.1 mm). vwx-export writes no edge beside the faces (measured) |
| `solid.generic.from_csg` | `dxf.all-content.design-layers` | `same` | the same planes and sphere; edges within 0.0041 mm (Vectorworks places the sphere's seam elsewhere, so it has one edge and one vertex more) (measured) |
| `solid.generic.from_csg` | `dxf.top-plan` | `same` | the same planes and sphere; edges within 0.0041 mm (Vectorworks places the sphere's seam elsewhere, so it has one edge and one vertex more) (measured) |
| `solid.generic.from_csg` | `dxf.visible-only` | `same` | the same planes and sphere; edges within 0.0041 mm (Vectorworks places the sphere's seam elsewhere, so it has one edge and one vertex more) (measured) |
| `solid.hemisphere.tilted` | `dxf.all-content` | `same` | every column equal |
| `solid.hemisphere.tilted` | `dxf.all-content.acis-off` | `same` | every column equal |
| `solid.hemisphere.tilted` | `dxf.all-content.design-layers` | `same` | every column equal |
| `solid.hemisphere.tilted` | `dxf.top-plan` | `same` | every column equal |
| `solid.hemisphere.tilted` | `dxf.visible-only` | `same` | every column equal |
| `solid.shell.dome` | `dxf.all-content` | `same` | every column equal |
| `solid.shell.dome` | `dxf.all-content.acis-off` | `more` | the same surface as 3D faces, and vwx-export also writes its 22 edges as 3D polylines (measured) |
| `solid.shell.surface` | `dxf.all-content` | `same` | every column equal |
| `solid.shell.surface` | `dxf.all-content.acis-off` | `more` | the same surface as 3D faces, meshed finer, and vwx-export also writes its 22 edges as 3D polylines (measured) |
| `solid.shell.surface` | `dxf.all-content.design-layers` | `same` | every column equal |
| `solid.shell.surface` | `dxf.top-plan` | `same` | every column equal |
| `solid.shell.surface` | `dxf.visible-only` | `same` | every column equal |
| `solid.sphere.offset` | `dxf.all-content` | `same` | every column equal |
| `solid.sphere.offset` | `dxf.all-content.acis-off` | `same` | every column equal |
| `solid.sphere.offset` | `dxf.all-content.design-layers` | `same` | every column equal |
| `solid.sphere.offset` | `dxf.top-plan` | `same` | every column equal |
| `solid.sphere.offset` | `dxf.visible-only` | `same` | every column equal |
| `solid.sphere.union_offset` | `dxf.all-content` | `theirs` | the same two spheres, centres and radii equal; Vectorworks' intersection edge lies 0.033 mm off its own spheres, vwx-export's lies on both (edges 0.035 mm apart). The boxes differ because the box is taken over the vertices, and the two files split that circular edge at different points (vwx-export 3 vertices, Vectorworks 4) (measured) |
| `solid.sphere.union_offset` | `dxf.all-content.acis-off` | `same` | the same solid as 3D faces, meshed finer (1,984 faces where Vectorworks writes 1,057): all 906 of Vectorworks' vertices lie within 0.055 mm of vwx-export's mesh, inside the 0.1 mm both meshes keep to the spheres (Vectorworks' own facets sag 0.04 to 0.1 mm). vwx-export writes no edge beside the faces (measured) |
| `solid.sweep.circle` | `dxf.all-content` | `theirs` | the same solid, written as an exact spline 3DSOLID where Vectorworks writes 1664 3DFACE even with solids on: its one curved face is a spun surface (XT type 68), a circle turned about an axis as far from its centre as its radius, a horn torus. The solid's box, x 5.5..22.5, y -2.0..6.5, z -8.5..8.5, equals the box of Vectorworks' faces, and so does the header extent (measured) |
| `solid.sweep.circle` | `dxf.all-content.acis-off` | `same` | the same solid as 3D faces, meshed finer (1856 faces where Vectorworks writes 1664): all 1489 of Vectorworks' vertices lie within 0.075 mm of vwx-export's mesh, whose facets sag at most 0.075 mm from the horn torus (Vectorworks' own facets sag 0.039 mm). vwx-export writes no edge beside the faces (measured) |
| `solid.tapered_extrude.circle` | `dxf.all-content` | `same` | the same three solids: every surface point lies within 0.0012 mm of the other file's, and the volumes agree to 1 part in 11,000. The cone's seam is on the opposite side of its axis, which moves its vertices 8.9 mm. Vectorworks' header extent reaches 6.971 mm beyond every entity it draws in y; in x the two headers are equal (measured) |
| `solid.tapered_extrude.circle` | `dxf.all-content.acis-off` | `same` | the same solid as 3D faces, meshed finer (556 faces where Vectorworks writes 132): every vertex of Vectorworks' mesh lies on vwx-export's within 0.020 mm (measured) |
| `spatial.extrude.asym` | `dxf.all-content` | `same` | every column equal |
| `spatial.extrude.asym` | `dxf.all-content.design-layers` | `same` | every column equal |
| `spatial.extrude.asym` | `dxf.top-plan` | `same` | every column equal |
| `spatial.extrude.asym` | `dxf.visible-only` | `same` | every column equal |
| `spatial.extrude_along_path.single` | `dxf.all-content` | `same` | only the DXF header's extent box differs (a drawn object sets that edge; the drawn objects compare equal) |
| `spatial.floor.legacy` | `dxf.all-content` | `same` | every column equal |
| `spatial.light.point` | `dxf.all-content` | `same` | every column equal |
| `spatial.light.point` | `dxf.all-content.design-layers` | `same` | every column equal |
| `spatial.light.point` | `dxf.top-plan` | `same` | every column equal |
| `spatial.light.point` | `dxf.visible-only` | `same` | every column equal |
| `spatial.locus3d.asym` | `dxf.all-content` | `same` | every column equal |
| `spatial.locus3d.asym` | `dxf.all-content.design-layers` | `same` | every column equal |
| `spatial.locus3d.asym` | `dxf.top-plan` | `same` | every column equal |
| `spatial.locus3d.asym` | `dxf.visible-only` | `same` | every column equal |
| `spatial.mesh.from_group` | `dxf.all-content` | `same` | every column equal |
| `spatial.mesh.from_group` | `dxf.all-content.design-layers` | `same` | every column equal |
| `spatial.mesh.from_group` | `dxf.top-plan` | `same` | every column equal |
| `spatial.mesh.from_group` | `dxf.visible-only` | `same` | every column equal |
| `spatial.mesh.tetra` | `dxf.all-content` | `same` | every column equal |
| `spatial.mesh.tetra` | `dxf.all-content.design-layers` | `same` | every column equal |
| `spatial.mesh.tetra` | `dxf.top-plan` | `same` | every column equal |
| `spatial.mesh.tetra` | `dxf.visible-only` | `same` | every column equal |
| `spatial.mxtrd.asym` | `dxf.all-content` | `same` | every column equal |
| `spatial.mxtrd.asym` | `dxf.all-content.design-layers` | `same` | every column equal |
| `spatial.mxtrd.asym` | `dxf.top-plan` | `same` | every column equal |
| `spatial.mxtrd.asym` | `dxf.visible-only` | `same` | every column equal |
| `spatial.poly3d.asym` | `dxf.all-content` | `same` | every column equal |
| `spatial.poly3d.asym` | `dxf.all-content.design-layers` | `same` | every column equal |
| `spatial.poly3d.asym` | `dxf.top-plan` | `same` | every column equal |
| `spatial.poly3d.asym` | `dxf.visible-only` | `same` | every column equal |
| `spatial.sweep.asym` | `dxf.all-content` | `same` | only the DXF header's extent box differs (no drawn object sets that edge) |
| `spatial.sweep.asym` | `dxf.all-content.design-layers` | `same` | only the DXF header's extent box differs (no drawn object sets that edge) |
| `spatial.sweep.asym` | `dxf.top-plan` | `same` | only the DXF header's extent box differs (no drawn object sets that edge) |
| `spatial.sweep.asym` | `dxf.visible-only` | `same` | only the DXF header's extent box differs (no drawn object sets that edge) |
| `spatial.sweep.pitch` | `dxf.all-content` | `same` | only the DXF header's extent box differs (no drawn object sets that edge) |
| `spatial.tapered_extrude.single` | `dxf.all-content` | `same` | every column equal |

</details>
