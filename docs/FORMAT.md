<!-- SPDX-License-Identifier: CC-BY-4.0 -->
# The .vwx format

What a Vectorworks `.vwx` file holds, as far as this exporter decodes it. There is one page per topic in
[format/](format/). Each fact names the function in `src/` that reads it, and most name the case of the
[rosetta corpus](https://github.com/lkraider/vwx-rosetta) that shows it: small Vectorworks documents, each with
Vectorworks' own DXF export.

## Reading order

1. [container.md](format/container.md): the preamble, the first record, and the body, a chain of raw
   [Snappy](https://github.com/google/snappy) blocks (Google's fast compression format) that decompresses to the node
   stream.
2. [versions.md](format/versions.md): the two version tokens in the preamble, and the older containers.
3. [units.md](format/units.md): the node stream is in millimetres; the document's display unit is stored in
   the header.
4. [nodes.md](format/nodes.md): how to walk the node chain, what every node header holds, and how the chain
   forms a tree.
5. [layers-classes.md](format/layers-classes.md): layers (type 31) and classes (type 94), how an object is
   placed on a layer, and how links and viewports name layers.
6. [2d-geometry.md](format/2d-geometry.md): lines, boxes, ovals, rounded rectangles, arcs, polygons,
   polylines and loci, and how a polyline's vertex kinds make arcs and splines.
7. [3d-geometry.md](format/3d-geometry.md): extrudes and sweeps, 3D polygons, meshes, CSG trees (constructive
   solid geometry: unions, subtractions and intersections) with their Parasolid bodies, boundary reps (a solid
   given as its faces, edges and vertices), and NURBS (non-uniform rational B-spline) curves and surfaces with their
   trims.
8. [pens-colours.md](format/pens-colours.md): pen and fill colours, line weights and styles, how a class
   overrides them, and fills, hatches and masks.
9. [text-attributes.md](format/text-attributes.md): text nodes (type 10), and records (type 48) with their
   formats (type 47), which become DXF ATTRIBs.
10. [symbols-plugins.md](format/symbols-plugins.md): symbol definitions (type 16) and instances (type 15),
    plug-in objects (type 86), and walls.

## Words these pages use

- **f64, u32, LE, UTF-16LE:** an 8-byte IEEE 754 double, a 4-byte unsigned integer, little-endian (least
  significant byte first), and UTF-16 text stored little-endian.
- **type N:** a node's type, the byte at `+0x19` of its header (nodes.md). The export's messages and the
  `detail` of its stderr rows write it as `tdN`.
- **reference DXF** (or reference export): the DXF that Vectorworks itself wrote from the same document. In
  the rosetta corpus each case holds its reference DXFs.
- **reference list:** the one type 33 node of a document, which maps a ref number to a node's address
  (nodes.md, symbols-plugins.md).
- **XT specification:** the published description of the transmit format of
  [Parasolid](https://www.siemens.com/en-us/products/plm-components/parasolid/), Siemens' solid modeller, which
  3d-geometry.md follows for the solid bodies.
- **one measured document:** a count from a single document that is not a rosetta case. It backs the rule
  beside it, and no rosetta case repeats it.

## The measurements

Unless a page says otherwise, a count comes from the rosetta corpus at commit
`2ed31f0ec838c689a0c6832294eaedc7c799870a`, which `tests/rosetta/scoreboard.corpus` pins. Its 186 source
documents are all read. 180 of them have a paired reference DXF, and those are the cases that
[COVERAGE.md](COVERAGE.md) scores. Of the other 6, five have no Vectorworks export in the corpus, and one
(`document.saved_view.named`) has only PDF and PNG exports.
