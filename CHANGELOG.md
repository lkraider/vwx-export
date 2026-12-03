# Changelog

All notable changes to vwx-export are listed here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow
[Semantic Versioning](https://semver.org/spec/v2.0.0.html).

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

[0.3.0]: https://github.com/lkraider/vwx-export/releases/tag/v0.3.0
[0.2.0]: https://github.com/lkraider/vwx-export/releases/tag/v0.2.0
[0.1.0]: https://github.com/lkraider/vwx-export/releases/tag/v0.1.0
