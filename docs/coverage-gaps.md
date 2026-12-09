<!-- SPDX-License-Identifier: CC-BY-4.0 -->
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
