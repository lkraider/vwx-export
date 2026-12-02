<!-- SPDX-License-Identifier: CC-BY-4.0 -->
# 3D geometry

This page gives the 3D node types as the exporter reads them: extrudes, multi-extrudes and sweeps, the vertex lattice
they cache, 3D polygons, meshes, CSG trees (constructive solid geometry: unions, subtractions and intersections) with
their cached bodies in the format of Siemens' Parasolid modeller, boundary reps (a solid given as its faces, edges and
vertices), and NURBS (non-uniform rational B-spline) curves and surfaces with their trims. The node header, child lists
and owner field are in nodes.md; 2D profile layouts are in 2d-geometry.md.

Offsets are from the node's start, for the 80-byte header. Reals are [f64 LE](../FORMAT.md#words-these-pages-use) in
millimetres (units.md). Unlike 2D points, every 3D point on this page is stored **(x, y, z)**, x first.

## Owners and parts

These types are 3D owners: 24 (extrude), 25 (3D polygon), 34 (sweep), 38 (multi-extrude), 40 (mesh), 84 (CSG tree),
85 (boundary rep), 95 (generic solid), 111 (NURBS curve) and 113 (NURBS surface) (`census3d`, `complete3d`). A 3D
node inside another is a part of its outermost 3D ancestor, not an object of its own: a profile, a path or a CSG
operand. Types 24, 34, 38, 40 and 84 open child lists (nodes.md); their 2D children are in the body's own frame
(2d-geometry.md, "Where a node sits"). Types 25, 85, 95, 111 and 113 are not groups: the records that belong to them
follow them in the chain (below).

## The body frame

Types 24, 34 and 84 share one placement block (`readPrism`, `sweepFrame`):

| offset | type | meaning |
| --- | --- | --- |
| `+204` | 9 × f64 | a row-major 3×3 matrix M |
| `+276` | 3 × f64 | a translation t `(x, y, z)`; t.z is the elevation |

A point p of the body's own frame is at Mᵀ·p + t. Applied as M·p + t the profile turns the other way: the one
extrude of `building.stair.simple` then spans y 0 to 900 mm, where its reference DXF's extent spans y −900 to 0, as
Mᵀ·p + t gives. The sweep takes M only when it is a
rotation (determinant 1 within 1e-9); a mirrored sweep is left unplaced.

## Extrudes (24) and the lattice (42)

An extrude holds one or more **profile** children, of type 3, 4, 5, 6, 13 or 21 (`isProfileNode`), and after each
profile the **lattices** that tessellate it. The exporter takes the height from the lattice; it reads no height field.
In the [rosetta](https://github.com/lkraider/vwx-rosetta) sources (the public corpus of Vectorworks test documents) the
522 extrudes hold 2D profiles of types 3, 4, 5, 6, 13 and 21, and 460 of them one lattice, 62 several.

Type 42, the lattice, size `114 + 24n`:

| offset | type | meaning |
| --- | --- | --- |
| `+107` | u8 | not read; 0, 4, 8 or 12 in the rosetta sources |
| `+108` | u16 | column count c |
| `+110` | u16 | row count r |
| `+112` | u16 | point count n = c·r |
| `+114` | n × 24 bytes | the points `(x, y, z)`, column-major: point (col, row) at col·r + row |

All 724 lattices of the rosetta sources keep the size rule. They hang under types 24 (608), 34 (98) and 38 (18).
Under an extrude every lattice has two rows: row 0 is the bottom of the column, row 1 the top. The exporter reads a
lattice only under an extrude (`prismFromLattice`):
- **One lattice.** The columns are the profile outline; every top point is its bottom point moved by one vector.
  Coincident consecutive columns, and a closing column equal to the first, add nothing.
- **Several lattices** (`readMultiPrism`). Each lattice belongs to the nearest profile before it. The lattices of
  one profile are **detail levels** of one or more pieces: a level starts at each lattice whose first bottom point
  lies within 0.05 mm of the first bottom point of the profile's first lattice. The exporter reads the level with
  the most columns. Edges that two pieces hold in opposite directions are cuts between them; the remaining edges close
  into loops, counter-clockwise for an outer boundary and clockwise for a hole. A profile with no lattice after it is
  a hole. The exporter refuses an extrude where the two counts differ, and none of the 62 multi-lattice extrudes of
  the rosetta sources is refused for that (the one refusal is for uneven levels): 61 hold 29 such profiles and 29
  hole loops (`building.window.free` 2).

Under a sweep, a lattice has 7 to 335 rows (a grid over the swept surface) and the exporter does not read it.

## Sweeps (34) and multi-extrudes (38)

The exporter reads neither from its profile. It reads the body that each caches in its first type-114 child, as
a CSG tree does (below). A sweep's cached body is in the sweep's own axes, the revolve axis along y, and is placed by
the body frame above; a multi-extrude's body is already in drawing axes. In the rosetta sources 56 of 93 sweeps and
2 of 18 multi-extrudes hold such a child; for the others the exporter writes nothing.

## 3D polygons (25)

Size `210 + 24n`: the count n as a u16 at `+208`, then n points `(x, y, z)` from `+210` (145 of 145 in the rosetta
sources; 127 of them hold 4 points).

Bit 0 of the byte at `+141` closes the polygon, as for a 2D polygon. The rosetta sources hold 0 (9 polygons), 1 (109),
46 (1), 68 (6) and 121 (20). Vectorworks draws two of them open:
- `plugin.combined.13`, the Piping Run path, holds 0. Its OBJ export has three of the square's four edges, and its
  DXF writes an open polyline;
- `spatial.poly3d.asym` holds 46. Every DXF profile writes its 3DFACE with the fourth edge hidden.

Values 1 and 121 have bit 0 set and are read as closed. No rosetta export shows their outline, because Vectorworks
draws those polygons as filled faces. The six polygons that hold 68 repeat their first point at the end, so they draw
closed with the bit clear. vectorworks-dll reads any nonzero value as closed
(https://github.com/OpenAEC-Foundation/vectorworks-dll, as of 2026-11-27); `spatial.poly3d.asym` contradicts that.

The exporter drops consecutive equal points. A closed polygon of three or more points closes and drops a last point
equal to its first; an open one keeps it (`qpolyClosed`, `projectQPoly`, `emitFullQPoly`).

## Meshes (40, 41)

Type 40 holds the vertices and its type-41 children the faces (`src/mesh.zig`):

| type | offset | content |
| --- | --- | --- |
| 40 | `+104` | the header box (2d-geometry.md) |
| 40 | `+156` | the 3D extent: max x, max y, max z, min x, min y, min z |
| 40 | `+208` | u32 vertex count n |
| 40 | `+212` | n vertices of 28 bytes: `(x, y, z)`, then 4 bytes not read; size `212 + 28n` |
| 41 | `+156` | the face's extent, as above, or ±max double when empty |
| 41 | `+204` | u16 index count m (at least 3) |
| 41 | `+206` | m u32 vertex indices, **1-based**; size `206 + 4m` |

The size rules hold on 21,193 meshes of four documents, and the extent at `+156` equals the vertex extent on
all of them; a 0-based reading of the face indices matches none of the face extents. A mesh stores each position once
per face that uses it. The vertices are in the frame of the mesh's container; the mesh holds no transform. Other
children are types 0, 48, 76, 91 and 121. A type-76 child with `TDMD` at `+80` and the bytes `hsmc` at `+86` (121
bytes, value byte at `+114`) marks a closed mesh; another with a 3×4 matrix is not decoded and not applied. The
exporter declines a mesh with 0x80 at `+53` (a plane frame, 2d-geometry.md) or whose extent misses its vertices.
It writes a mesh as one polyface, with faces of more than four vertices split when they are planar (`polyface`).

## CSG trees (84) and the cached result (114)

A CSG tree's children are its operands (types 24, 34, 84, 95/85, 113 in the rosetta sources) and, after one to
three type-76 or type-91 records, the **result**: its first type-114 child (`csgResult`). A tree's own matrix is not
applied: the result is already in drawing axes. The exporter writes the result, never the operands.

### The section directory

A type-114 node starts with a 186-byte head. At `+90` sit 15 entries of (u16 id, u32 offset), each offset counted
from `+96`; id 0xFFFF marks an unused entry (`csgDirectory`). Entry 0 points at the node's last 6 bytes, a trailer
the exporter does not read (837 of 837 rosetta nodes; its id is 14 on 835). Entries 1 to 14 name the sections; a
section runs to the next section start or to the trailer. The exporter refuses a node whose sections start inside the
head or past the trailer, or repeat an id.

| section | content |
| --- | --- |
| 0 | the result's wireframe: points `(x, y, z)` f64 LE in mm, 24 bytes each, ending where section 13 starts |
| 13 | one polyline per XT edge: 6-byte records (u16 point count, u32 first point in section 0) |
| 14 | further polylines, same records; rings at the extremes of curved faces |
| 18 | optional: a translation t `(x, y, z)` and the value 1.0, four f64 |
| 19 | the Parasolid body, to the end of the node |

Records may share points and leave points unused; each holds at least two points inside section 0
(`readWireSections`). The first type-114 child of all 193 rosetta CSG trees holds sections 0, 13 and 19, and 82 of
them also 14; section 0 ends exactly at section 13 on all 498 nodes with both. Section 18 appears on none of the
rosetta nodes: on other documents it appears only on results with a coordinate beyond 1e6 mm, and t is 0 when it is
absent. Other type-114 nodes hold sections 0, 1 and 13 (the 2D cache of a NURBS curve) or section 17 only; the
exporter does not read those.

### The Parasolid body

Section 19 is a Parasolid transmit stream in the **neutral binary** form of the public XT format specification, not
the text form. It starts with `PS` and two zero bytes, a big-endian i16 length and a modeller string (`: TRANSMIT
FILE created by modeller version ...`), a big-endian i32 length and the schema name, which ends in `_13006`
(`SCH_3801180_38101_13006` on all 491 rosetta bodies). The exporter reads it with the schema 13006 layouts of the
specification, applies the per-type schema edits the stream carries on the first node of each type, and stops at the
terminator (`Xt.parse`, `xt_base`). One field differs from the specification's table: ELLIPSE (type 32) has a sense
field where CIRCLE has it. 13 rosetta bodies hold 42 ELLIPSE nodes (`solid.extrude.circle` 2); without the field
each of them stops parsing at its first ellipse.

A vertex point p of the body is at **p·10⁴ − t** mm (`readXtShells`). The exporter checks this on every result
(`wireAgrees`): extents equal within 1e-3 mm and every vertex on a wireframe point. All 108 rosetta CSG results
read as planar solids pass it, with t = 0 on each, since no rosetta result holds section 18: the corpus does not
show t. On one measured document, placed this way, every vertex lies on a section 0 point within 1e-3 mm on 351 of
358 results, and on all results of three others.

What the exporter takes from the body (`readXtShells`, `readXtCurvedShells`, `readXtSab`):
- solid regions only: a shell whose region type is `V` (void) is skipped;
- faces on PLANE, CYLINDER, CONE, SPHERE, TORUS, B_SURFACE and OFFSET_SURF surfaces, edges on LINE, CIRCLE, ELLIPSE,
  B_CURVE or INTERSECTION curves, directly or as the basis of a TRIMMED_CURVE, or with no curve (a tolerant edge);
- a SPUN_SURF (type 68: profile curve, a point on the spin axis, the axis direction) whose profile is a CIRCLE, or an
  ELLIPSE of equal radii, in a plane through the axis: it is the TORUS that circle turns out. In
  `solid.sweep.circle` the circle touches the axis, a horn torus, and its one face has no loop: the whole torus, with
  a seam from the axis point around the profile and back to that point;
- a fin runs from the vertex of its other fin to its own vertex; a face's loops follow the fins' forward pointers;
- the face normal is the surface normal, negated once by a `-` face sense and once by a `-` surface sense.

### Section 13 and curved faces

Section 13 has one record per XT edge, so its record count equals the body's EDGE count, which ties the wireframe to
the result rather than to an operand (`readCsgWire`). A record holds no edge reference and no direction, and the
records follow neither the stream order of the edges nor the edge chain. The exporter matches each edge to the
record whose end points lie within 1e-3 mm of its vertices (or which closes, for a ring) and whose points all lie
within 1e-3 mm of its curve; a circle or ellipse takes a record of three points or more (`readXtCurvedShells`,
`src/bspline_assoc.zig`). A record's direction comes from its points; a fin runs in the curve's direction when its
sense equals the curve's sense. Curved faces are built from those points: a cylinder face is triangulated between its
two rails (`src/csg_curves.zig`).

### B-surface faces and their trims

A B_SURFACE face points to a NURBS_SURF with BSPLINE_VERTICES, KNOT_MULT and KNOT_SET records, as the specification lays
them out (`xt_b`, `src/bspline.zig`). Rational vertices are homogeneous (w·x, w·y, w·z, w), and the net is stored v
fastest: vertex (i, j) at i·n_v + j. On one measured document the cached edge points lie within 5e-14 mm of that
reading and 8 to 25 mm off the other two. The trim of such a face is its XT loops, with the points of each edge
taken from its section 13 record; loops may hold holes, concave corners, islands, and on a surface closed in one
direction rings and seam crossings (`src/bspline_trim.zig`).

## Generic solids (95) and boundary reps (85)

Type 95 is 388 bytes (332 in some rosetta sources, with the same fields up to `+292`):

| offset | type | meaning |
| --- | --- | --- |
| `+148` | 9 × f64 | a row-major rotation R |
| `+220` | 3 × f64 | origin o |
| `+244` | 3 × f64 | world max `(x, y, z)` |
| `+268` | 3 × f64 | world min |

Its result is the first following node whose owner differs from the solid's own owner: a type-114 node with the
directory above, carrying the solid's address. Its section 0 points are local; a point p is at Rᵀ·p + o, which
matches the world box to 1e-9 mm on five solids of one measured document (`decodeSolid` in
`src/unsupported_nodes.zig`).

Type 85 caches a solid's polygon mesh. u32 counts at `+140`: points P, indices I, faces F, edges E; then P points
`(x, y, z)` from `+156`, I u32 1-based point indices, F pairs (u32 count, u32 0-based start in the indices) and 16
bytes per edge; size `156 + 24P + 4I + 8F + 16E` (20 of 20 rosetta nodes) (`boundaryRep`). A type 85 that follows a
type 95 among its siblings, with only type-76 and type-114 nodes between them, is that solid's mesh; the exporter
writes the solid through it.

## NURBS curves (111) and surfaces (113)

Both share the header; 0x80 at `+53` would name a plane frame, which no rosetta node sets and the exporter refuses.
Control points are four f64, homogeneous: (w·x, w·y, w·z, w) with w > 0 (`src/nurbs_nodes.zig`).

**Type 111.** A u32 piece count at `+140`, pieces from `+144`, the node ending with the last piece. A piece is u32
point count n, u32 knot count (n + degree + 1), u32 degree, u32 flag (0 on all 35 rosetta curves), then n control
points of 32 bytes, then the expanded knots. Each piece is its own B-spline; consecutive pieces may or may not meet.

**Type 113.** At `+152` six u32: n0, n1, knot counts k0 = n0 + d0 + 1 and k1 = n1 + d1 + 1, degrees d0 and d1. From
`+176` the n0·n1 control points, point (i, j) at i·n1 + j, then k0 u knots and k1 v knots; size
`176 + 32·n0·n1 + 8·(k0 + k1)` (248 of 248 rosetta surfaces). The u direction is the n0 direction.

**Records after a surface.** A surface does not store its own address. The first node after it whose owner differs
from the surface's owner carries the surface's address; every following node with that owner is a direct record, and
a direct record can be followed by its own records (`surfaceRecords`). The direct records are a type 76 with the
bytes `sncb` at `+86` (the control net's 3D extent), a type 76 with `ttwr`, type-114, 101 and 91 nodes and the
**trim curves**: type-111 nodes. Every rosetta surface's run holds `sncb` or `ttwr`; 23 have one trim curve and 4
two. A type 111 outside every run is a standalone curve in the container's frame (`trimIndex`).

**Trims.** A trim curve's points lie in the surface's parameter plane with z = 0: x is u, y is v. The pieces of a
surface's trim curves, in stream order, close into loops; a loop may close across the seam of a closed surface. A
surface with no trim curve is its whole parameter rectangle. Every rosetta trim lies in [0, 1] in both directions,
and the exporter refuses a trimmed surface whose knots span another domain.

## What the exporter declines

- Type 81 (a light) and type 122 (a viewport): their fields are not verified (`decodeAt` in
  `src/unsupported_nodes.zig`).
- Type 95 alone: written only through its type 85.
- A sweep, multi-extrude or CSG tree without a readable first type-114 child, and a mesh, curve or surface in a plane
  frame.
- Lattices under sweeps and multi-extrudes, the type-42 byte `+107`, the 4 trailing bytes of a mesh vertex, the
  type-114 trailer and sections 1 and 17, and the u32 at `+140` of a type 113.

Where a cached body does not convert, the exporter falls back to the section 0 and 13 wireframe.

Sources: `readPrism`, `prismFromLattice`, `isProfileNode`, `multiLattice`, `readMultiPrism`, `sweepFrame`,
`csgResult`, `csgDirectory`, `readCsg`, `readWireSections`, `readCsgWire`, `wireAgrees`, `xt_base` and `Xt.parse` in
`src/writer2d.zig`; `projectQPoly`, `emitFullQPoly`, `boundaryRep`, `td95Of`, `td85Of` and `owner3d` in
`src/complete_export.zig`; `census3d`, `complete3d`, `readXtShells`, `readXtCurvedShells`, `readXtSab` and `xt_b` in
`src/placement.zig`; `solidGroup` in `src/node_tree.zig`; `src/mesh.zig`; `src/csg_curves.zig`;
`src/nurbs_nodes.zig`; `src/bspline.zig`; `src/bspline_trim.zig`; `src/bspline_assoc.zig`;
`src/unsupported_nodes.zig`; rosetta measurements on 2026-11-08 (the 186 sources).
