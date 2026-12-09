<!-- SPDX-License-Identifier: CC-BY-4.0 -->
# 2D geometry

This page gives the payload layouts of the 2D geometry nodes: lines, boxes, ovals, rounded rectangles, arcs,
polygons, polylines and loci, and how a polyline's vertex kinds make arcs and splines. Text is in
text-attributes.md; fills and hatches are in pens-colours.md.

Offsets are from the node's start, for the 80-byte header (nodes.md). Points are
[f64 LE](../FORMAT.md#words-these-pages-use) `(y, x)` in millimetres (nodes.md, units.md) unless a row says otherwise.

## The header box

Most 2D nodes hold their extent at `+104` as four f64: top y, left x, bottom y, right x, that is
(y max, x min, y min, x max). A reader can use it to check the payload: the exporter declines a polygon or
polyline with a vertex outside it, beyond a tolerance of 1e-6 of the box size plus 1e-3 (`verticesInHeaderBox`).
The line (type 2) and the locus (type 17) put their points where other nodes keep this box.

## Lines and points

| type | size | layout |
| --- | --- | --- |
| 2, a line | 140 | `+104` start `(y, x)`, `+120` end `(y, x)` |
| 17, a 2D locus (a point) | 120 | `+104` the point `(y, x)` |
| 9, a 3D locus | 126 | `+102`, `+110`, `+118` the point as **(x, y, z)**, x first |

All 16,256 lines and all 152 type-17 loci of the [rosetta](https://github.com/lkraider/vwx-rosetta) sources (the public
corpus of Vectorworks test documents) have these sizes, and all 90 type-9 loci are 126 bytes. A type-9 point read as (x,
y) lies inside its parent's box in every case measured, and read as (y, x) in none. A type-17 locus with a nonzero u64
at `+16` has attached nodes (nodes.md, "Attached runs"): all 61 such loci of the rosetta sources are followed by a type
76 node. For the 59 of them with ref number 0, Vectorworks writes no point in its own DXF export (`objectLocus`). A line
whose ends differ by less than 5e-7 output units in x and in y draws a dot (`zeroLine`).

## Boxes and ovals

Type 3 (a rectangle) and type 4 (an oval) share one 188-byte layout. The box can be rotated; it stores one corner,
a direction and two lengths, and the other three corners are rebuilt:

| offset | type | meaning |
| --- | --- | --- |
| `+104` | 4 × f64 | header box |
| `+140` | f64 × 2 | corner c, `(y, x)` |
| `+156` | f64 × 2 | direction `(dy, dx)`, y first like the points |
| `+172` | f64 | length l1, along the direction |
| `+180` | f64 | length l2, along the perpendicular |

With u the direction divided by its length, and u⊥ = (−dy, dx) as (x, y), the corners in order are c,
c + l1·u, c + l1·u + l2·u⊥ and c + l2·u⊥ (`boxCorners`). Notes for a reader:
- the direction is not always a unit vector: 54 of the 570 type-3 and type-4 nodes of the rosetta sources store
  (0, 90). Divide it by its length. A zero vector describes nothing;
- the direction is a ratio, so it takes no unit factor; the corner and the lengths do;
- the lengths are signed: (+, +) on 516 of those 570 nodes, (+, −) on 36, (−, −) on 18;
- 524 of the 570 are axis-aligned, 46 turned;
- the corners above run counter-clockwise when l1 and l2 have the same sign. Vectorworks' own export writes a box
  clockwise, so the exporter reverses that ring (`boxOutline`);
- on one measured document some rebuilt boxes are a pure translation away from their header box, and the exporter
  moves them onto it (`boxShift`). Those translations are the translations of the boxes' plane frames (below).

An oval is inscribed in its box: its centre is the box centre, and its two half axes are half of the two edges from
c (`ovalGeom`). Equal half axes make a circle.

## Rounded rectangles

Type 13, 204 bytes. The first 188 bytes are the box layout above. Then:

| offset | type | meaning |
| --- | --- | --- |
| `+188` | f64 | the corner diameter along y |
| `+196` | f64 | the corner diameter along x |

The corner radii are half of these. All 12 type-13 nodes of the rosetta sources store direction (0, 1) and two
positive diameters, and their header box is the box from c to c + (l1, l2) (`decodeRbox` in
`src/unsupported_nodes.zig`). Vectorworks exports one as a closed degree-2 spline of 18 control points
(`RoundedRect.nativeNet`).

## Arcs

Type 6, an arc or a circle, is 210 bytes; documents of format versions 0x8A8 and 0x9C0 write 206 bytes, with no
4-byte field at `+136`, so every later field sits 4 bytes earlier (`arcGeom`). For 210 bytes:

| offset | type | meaning |
| --- | --- | --- |
| `+104` | 4 × f64 | header box; it also takes in the centre on some nodes |
| `+136` | f64 | not read; usually zero |
| `+144` | f64 × 2 | point P1 `(y, x)` |
| `+160` | f64 × 2 | point P2 `(y, x)` |
| `+176` | f64 × 2 | centre C `(y, x)` |
| `+192` | f64 | angle of P2 about C, degrees, measured from +y **towards +x** (clockwise) |
| `+200` | f64 | sweep from P2 to P1 in the same sense, degrees, 0 < sweep ≤ 360 |
| `+208` | u16 | flags |

The radius is not stored: it is |P2 − C|, and |P1 − C| equals it. A sweep of 360 is a full circle, and then
P1 = P2. In counter-clockwise terms from +x, the arc runs from P1 to P2: end = (90 − angle) mod 360 and
start = (end − sweep) mod 360. Each field holds on 921 of 921 arcs in 10 documents. The flags are 0xC002 on
the 1,131 full circles of the rosetta sources, 0x8003 on the 29 arcs of sweep ≤ 180 and 0x8002 on the one larger
arc; the exporter reads the sweep, not the flags.

## Polygons

Type 5, size `144 + 16n`:

| offset | type | meaning |
| --- | --- | --- |
| `+104` | 4 × f64 | header box |
| `+141` | u8 | bit 0: closed |
| `+142` | u16 | vertex count n |
| `+144` | n × 16 bytes | the vertices, `(y, x)` |

The count agrees with the size on all 690 polygons of the rosetta sources; 591 are closed, 99 open. The exporter
takes the count from the size and refuses a node where the two differ (`emitNode`).

## Polylines

Type 21, size `144 + 36n`, with the header box at `+104`, the count n as a u16 at `+142` (518 of 518 agree with
the size in the rosetta sources) and n vertices of 36 bytes from `+144`:

| offset in the vertex | type | meaning |
| --- | --- | --- |
| `+0` | f64 × 2 | the point `(y, x)` |
| `+16` | u8 | bit 7: the segment from this vertex to the next is drawn |
| `+17` | u8 | the vertex kind, below |
| `+20` | f64 | a radius, in millimetres, for kinds 3 and 4 |

The other bytes are not read. Byte `+16` is 0x80 or 0 on every vertex of the rosetta sources.

- **Closed or open.** The polyline is closed when the last vertex's segment is drawn (`polylineClosed`). The 11
  rosetta cases whose geometry digest, which includes the closed flag, equals their reference DXF's hold 37 closed
  and 9 open polylines; `building.curtain_wall.straight` holds 19 and 2.
- **Hidden segments.** A clear bit 7 before the last vertex hides that segment. Vectorworks then exports the
  polyline as one open piece per run of drawn segments (`polylineBreaks`; rosetta `document.polybreak` and
  `building.curtain_wall.straight`).
- **An elliptical arc** is an open polyline whose vertex 0 is the ellipse centre with its segment hidden; the curve
  is the rest (`bezierSpline`; rosetta `planar.arc.asym`).

### Vertex kinds

| kind | name here | rosetta vertices (sources) | meaning |
| --- | --- | --- | --- |
| 0 | corner | 2,740 (39) | a plain vertex |
| 1 | bezier | 150 (11) | the control point of a quadratic span |
| 2 | cubic | 210 (10) | a point on a smooth curve; its control point at `+20` |
| 3 | arc | 2,003 (16) | a fillet between its two edges, of the radius at `+20` |
| 4 | radius | 51 (10) | a point on an arc through its two neighbours |

**Radius vertex (4).** The arc runs from the vertex before through this one to the vertex after it; both must be
corners. The radius at `+20` is redundant: the circle through the three points gives it to 1e-6 in 1,548 of the
1,629 such vertices of other documents, and in 37 of the 51 of the rosetta sources. The exporter writes the
arc as one bulge on the vertex before and drops this vertex (`polylineArcs`, `arcBulge`).

**Arc vertex (3).** A circular fillet tangent to both edges at the vertex (`arcFillet`). Each edge can be used up to
its whole length when the neighbour on it is a corner, and up to half when the neighbour is a bezier, cubic or arc
vertex. With θ half the angle between the edges, a radius r puts both tangent points at r / tan θ from the vertex,
capped at the shorter usable length; radius 0 means the cap itself, the largest fillet. A straight or folded vertex,
or one at an end of an open polyline, is a corner. 72 of the 2,003 rosetta arc vertices store radius 0.

**Bezier vertex (1).** The control point of a quadratic from the vertex before to the vertex after it. Each end is
the neighbour when that is a corner and the midpoint to it when it is a bezier vertex. A run of bezier vertices is
therefore a uniform quadratic B-spline, clamped at the corners (`bezierSpline`). The exporter writes it as a
degree-2 spline in two forms: closed with exactly one corner (the corner is repeated at the end), and open with a
corner at each end and none between. On one measured document the 11-vertex closed form matches the reference
DXF spline's 12 control points to 5.7e-9 m, with knots 0, 0, 0, 0.1 … 0.9, 1, 1, 1. A polyline of corner, arc and
bezier vertices in any other form is a chain of quadratic spans: arc vertices give rational spans of weight
cos(sweep / 2), and straight spans join them (`polylineSpanSpline`; rosetta `planar.polyline.asym`). A closed
one starts and ends its chain at its first corner, and the reference writes it as a closed, periodic degree-2
spline; byte +53 of such a node may be 0xff, which stores world points as 0 does.

**Cubic vertex (2).** A closed polyline of only cubic vertices is a periodic uniform quadratic B-spline whose span
j has vertex j at its middle: v_j = (D_{j−1} + 6·D_j + D_{j+1}) / 8, indices mod n. The control points D are solved
from the vertices; the curve passes through the vertices, not the control points (`cubicSpline`,
`periodicQuadratic`). On one measured document two such curves match their reference DXF splines' control points to
7.5e-5 m. Each cubic vertex also stores its control point D at `+20` (y) and `+28` (x). An open polyline with a corner at
each end and only cubic vertices between is the clamped uniform quadratic B-spline over the first corner, those
stored points and the last corner (`openCubicSpline`). The reference DXF writes the same curve with knots inserted:
15 control points for a 13-vertex node and 109 for a 61-vertex one; the curves agree to 3.2e-4 mm.

Bezier and cubic vertices outside these forms are written as corners.

## Plane frames

A node can store its points in a local plane instead of the world. The planes are in one **plane-frame table**: a
type-76 node tagged `TDMD` at `+80` and `NDPD` at `+86` (`isPlaneTable`):

| offset | type | meaning |
| --- | --- | --- |
| `+120` | u32 | frame count |
| `+130` | count × 96 bytes | the frames |

A frame is a row-major 3×3 f64 matrix M, then a translation t = (x, y, z) f64 in millimetres. A node uses frame i
when its byte `+53` is 0x80; i is the u16 at `+50` (`planeFrameAt`). Its world point is Mᵀ·(x, y, 0) + t
(`framePoint`). Byte `+53` is 0, 0x80 or 0xFF in the rosetta sources; only 0x80 names a frame.

The table node is longer than its frames: in the 6 rosetta sources that hold one it is 3,208 bytes with 1 or 2
frames. Four documents hold 4 to 36 frames, many of them vertical planes. For polygons and bezier polylines the
exporter takes only frames whose third row is (0, 0, 1), so the curve lies in a horizontal plane at height t.z
(`planeFrameAt`).

Which nodes the exporter reads through a frame: polygons (all their vertices), polylines in the bezier forms above,
symbol instances (`symbolPlacement`), boxes and images. A box (type 3) in an orthonormal frame that is not
horizontal (`tiltedFrameAt`) is written with `--match-vectorworks` in the frame's plane: its outline and fill carry
the plane's extrusion and elevation, with corners in the plane's object coordinates (`boxPlane`). An image (type 14)
in a frame is placed in the frame and projected to the plan at z 0 (`planeFrame`). The header box of a framed polygon is
in frame coordinates (rosetta `ix.planar.76a55dfa0e99`); for a framed bezier polyline the exporter checks the placed
vertices against the header box as world coordinates, which holds on one measured document. Framed nodes in the rosetta
sources: a polygon in `ix.planar.76a55dfa0e99`, a box and an oval in `resource.class.visibility`, a locus in
`document.origin.offset`.

## Where a node sits changes what it is

- A 2D child of an extrude (24), sweep (34), multi-extrude (38), mesh (40) or CSG tree (84, constructive solid geometry)
  is a profile, path or operand of that body, in the body's frame, not plan geometry (`solidGroup`).
- A two-vertex polyline directly under a wall (68) is the wall's centreline; Vectorworks does not draw it.

Sources: `emitNode`, `arcGeom`, `boxCorners`, `boxOutline`, `boxShift`, `ovalGeom`, `zeroLine`,
`verticesInHeaderBox`, `polylineClosed`, `polylineBreaks`, `polylineArcs`, `arcFillet`, `arcBulge`, `bezierSpline`,
`cubicSpline`, `periodicQuadratic`, `openCubicSpline`, `polylineSpanSpline`, `isPlaneTable`, `planeFrameAt` and `framePoint` in
`src/writer2d.zig`; `objectLocus` in `src/dxf_read.zig`; `symbolPlacement` in `src/placement.zig`; `solidGroup` in
`src/node_tree.zig`; `decodeLocus`, `decodeRbox` and `RoundedRect` in `src/unsupported_nodes.zig`; rosetta
measurements on 2026-11-08 (the 186 sources).
