<!-- SPDX-License-Identifier: CC-BY-4.0 -->
# How the exporter works

`vwx-export dxf in.vwx out.dxf` reads the document in four stages: the container, the node tree, the walk with
its placements, and the DXF writers. Each stage is one or more modules in `src/`. docs/format describes
the bytes each stage reads, and docs/DXF.md describes what the last stage writes.

```
.vwx file
  -> container        vwx_container.zig   header, records, the decoded node stream
  -> node tree        node_tree.zig       parent and child lists, layers, classes, definitions
  -> walk and place   complete_export.zig every design layer, symbol and plug-in the document reaches
                      placement.zig       3D owners, transforms, the solid reader
  -> write            writer2d.zig        2D entities, fills, layers, the DXF sections
                      complete_export.zig blocks, INSERTs, 3D solids and meshes
                      export_report.zig   the stderr rows
  -> out.dxf, and the report on stderr
```

Each stage after the container reads the decoded stream by offset.

## 1. The container (`src/vwx_container.zig`)

- **What it reads:** the file header (the preamble, the format version and the document unit) and the
  body.
- **How the body is stored:**
  - in most documents, a chain of u32-prefixed raw [Snappy](https://github.com/google/snappy) blocks, Google's
    fast compression format;
  - in older and smaller documents, uncompressed, marked by `a4 2c 79 05` at body + 8.
- **What it gives the next stage:** `decodeChain` decodes the blocks, and `decodeBody`
  (`src/writer2d.zig`) returns the decoded stream, a sequence of nodes. Each
  node starts with a u32 size that covers the node, and carries its node type at +25.
- **A damaged document:** a Snappy fault ends the chain. The export goes on with the blocks that decoded
  before it and reports the fault.
- **Format docs:** docs/format/container.md and docs/format/versions.md.

`vwx-export decode <file.vwx> --dump=<out>` writes the decoded stream to a file. Every offset in the stderr report
and in docs/format is an offset into that stream.

## 2. The node tree (`src/node_tree.zig`)

- **How it builds the tree:** `parseTree` builds `Tree` from the stream: each node's children and the
  graphic owners. The walk keeps the definitions of symbols and plug-ins by their own address, so an
  instance's reference finds its definition.
- **Two graphs:** the owner address a node stores and its place in the container tree are different
  graphs. Attributes and layers are read from the tree.
- **Layers and classes:**
  - a design layer is a type 31 node;
  - a class is a type 94 node, and its visibility is read by `src/class_visibility.zig`;
  - the name table gives each class ref its name.
- **Format docs:** docs/format/nodes.md and docs/format/layers-classes.md.

## 3. The walk and the placements (`src/complete_export.zig`, `src/placement.zig`)

- **The walk** (`exportDxf`) starts at every design layer and follows each object to what it holds:
  - groups;
  - symbol instances to their definitions;
  - plug-in objects to their parts.
- **What it records for each object:**
  - the layer and class it goes on (`LayerRule` in `src/writer2d.zig`);
  - whether its content is hidden;
  - the transform that places it.
- **What one definition writes:** one block, whatever the number of instances that place it.
- **Placement** (`src/placement.zig`) reads the 3D owners and their frames:
  - extrudes;
  - CSG (constructive solid geometry) bodies, trees of unions, subtractions and intersections;
  - the bodies Vectorworks stores in XT, the transmit format of Siemens'
    [Parasolid](https://www.siemens.com/en-us/products/plm-components/parasolid/) solid modeller, read without the
    Parasolid library;
  - the symbol and plug-in blocks.

  `vwx-export solid` runs the same readers on chosen nodes and writes nothing.
- **Geometry readers** that placement calls:
  - `nurbs_nodes.zig` for NURBS (non-uniform rational B-spline) curves (type 111) and surfaces (type 113);
  - `bspline.zig`, `bspline_trim.zig` and `bspline_assoc.zig` for B-spline curves and surfaces, their trim
    domains and the association of cached edge points to edges;
  - `csg_curves.zig` for CSG faces of planes and cylinders;
  - `mesh.zig` for meshes (types 40 and 41);
  - `sab_mesh.zig` for the 3D faces of an XT body with `--vw-acis=0`, when its curved faces are not
    B-surfaces (a CSG solid of planes and spheres), when the B-surface mesher refuses its B-surface faces, or
    when it is a sweep whose curved face is a whole horn torus.
- **Other node readers:**
  - `record_attrs.zig` reads record formats and records, which become ATTRIBs and dimension blocks;
  - `unsupported_nodes.zig` decodes node types that have no writer yet, so the report can say what they
    hold.
- **Format docs:** docs/format/2d-geometry.md, docs/format/3d-geometry.md and
  docs/format/symbols-plugins.md.

## 4. The writers

- **`src/writer2d.zig`:**
  - the DXF sections, tables and handles;
  - the 2D entities;
  - pens, colours and line weights;
  - fills (WIPEOUT, HATCH, IMAGE);
  - text and end markers;
  - the layer rule.
- **`src/complete_export.zig`:**
  - the BLOCK and INSERT pairs;
  - the plan and 3D forms of objects that draw both;
  - 3DSOLIDs with their ACIS bodies, the solid-modelling format AutoCAD reads;
  - MESHes and polyface meshes;
  - the faceted paths for a body the spline writer declines.
- **`src/export_report.zig`:** one `vwx-export/1` row for each object left out or approximated, each
  2D graphic node that wrote no DXF entity and each diagnostic, then a summary row.
- **The stdout count line** is read back off the written DXF, so it counts what the file holds.
- **Format docs:** docs/format/pens-colours.md and docs/format/text-attributes.md.

## The other commands

- **Container and stream** (`src/commands.zig`): `sections`, `info`, `strings`, `media` and `points`.
- **Diagnostic commands:**
  - `decode` reports what the container stage proves about the body;
  - `visible` lists the drawable nodes of the design layers;

  both are in `src/vwx_container.zig`. `solid` reports the solid owners: the command is `cmdSolid` in
  `src/placement.zig`, and its query and report are in `src/solid_inspect.zig`.
- **DXF readers** (`src/dxf_read.zig`): `audit`, `diff` and `digests`. `tools/rosetta-check.sh` uses
  `audit --ref=<ref.dxf>` to score an export against Vectorworks' own, for each pair of the
  [rosetta corpus](https://github.com/lkraider/vwx-rosetta) (small Vectorworks documents, each with Vectorworks'
  DXF export).

## Tests

- **Unit tests:** each module holds the tests of its functions. `zig build test` runs those of `src/`.
- **The complete-export checker** (`tests/m3d-complete-export/check.zig`) reads an export, its stream
  dump and its stderr, and checks that they agree. `zig build test-check` runs its tests on synthetic
  fixtures.
- **`sh tools/check.sh`** runs these with the goldens (committed expected outputs) and the rosetta
  scoreboards (one verdict per source and reference pair). CONTRIBUTING.md
  describes it.
