// SPDX-License-Identifier: Apache-2.0
//! Decoders for node types that the complete export reaches without a writer: td9
//! (3D locus), td13 (rounded rectangle), td95 (generic solid), td14 (image), td81 (light), td63
//! (dimension) and td122 (viewport).
//!
//! `decodeAt` reads one node of the decoded stream. It returns a decoded representation or a
//! refusal with a specific `Category`. It reads only the stream and allocates nothing.
//!
//! Common layout. Offsets are from the node's size word. Reals are little-endian f64.
//! - `+0` u32 size. `+25` node type. `+0x1a` u16 ref. `+0x26` u64 owner address.
//! - `+50` u16 plane frame index. `+53` plane frame flag. The exporter applies a plane frame only
//!   when `+53` is 0x80 (`bezierSpline`, `symbolPlacement`). The corpus also holds 0x00 and
//!   0xff there. This module refuses 0x80 with `plane_frame` and reads the other values as
//!   unframed. A td14 with 0x80 is placed in its frame when `Options.plane_table` is given.
//! - `+104` rect (top, left, bottom, right) = (ymax, xmin, ymin, xmax) in document mm.
//!
//! Coordinates are document mm in the frame of the node's container. The caller applies the
//! container placement and the drawing scale `k`, as for every other graphic of the exporter.
//!
//! td9. 126 bytes. `+102`, `+110`, `+118` hold (x, y, z). In the 14-document corpus 120 td9
//! nodes lie inside their parent's rect only when read as (x, y), and 0 lie inside it only when
//! read as (y, x). Two td11 groups whose only 3D child is one td9 store the td9 point as their
//! cube at +156 in mesh.zig's (x, y, z) order, and the (y, x) reading misses both. Two loci of
//! one document store z = 2650 in the td9 and in the parent cube.
//!
//! td13. 204 bytes. The td3 box layout of writer2d.zig's `boxCorners`: corner (y, x) at `+140`,
//! direction (dy, dx) at `+156`, side lengths l1 at `+172` and l2 at `+180`. Then `+188` holds
//! the corner diameter along y and `+196` the corner diameter along x. Every corpus td13 has
//! direction (0, 1). Three SPLINEs of a reference DXF written by Vectorworks are built from
//! rx = f196 / 2 and ry = f188 / 2 by the construction of `RoundedRect.nativeNet` to 3.2e-16 m.
//! One measured oval stores f196 = l1 and f188 = l2.
//!
//! td95. 388 bytes. `+148` a row-major 3x3 rotation R. `+220` origin o. `+244` world max and
//! `+268` world min, each (x, y, z). The node is not a group. The first following node with
//! an owner other than the td95's owner is its result td114 and carries the td95's address.
//! The td114 holds the CSG section directory that `readCsg` (writer2d.zig) reads. Section 0 holds wire points in local
//! coordinates. A local point p is at Rᵀp + o in the world (`SolidResult.toWorld`). On the
//! five td95 nodes of one document the wire extent placed that way equals the world box to 1e-9 mm,
//! and the R·p + o reading misses it.
//!
//! td14. The node embeds a PNG or JPEG file at +400, +680, +888 or +2456 in the corpus.
//! `paintRaster` finds and validates it. `paintPlacement` reads the 3x3 matrix at +140, the
//! origin at +212 and the image box at +236 and +244. The references of annotation.bitmap.asym
//! (0°) and annotation.bitmap.rotated_cropped (30°) place pixel row 0 at the box top. `decodeAt`
//! decodes a td14 whose matrix is a rotation about z and whose placed box spans the header
//! rect. It refuses a mirror and a tilt with `image_orientation_unverified`. A td14 in a plane
//! frame is placed in the frame and projected to the plan, as Vectorworks writes it; its own
//! matrix may then be a mirror, and the projected one may not. In 51 corpus nodes
//! the header rect differs from the placed box. 50 of them hold a header rect inside the box,
//! which matches a crop (`PaintPlacement.rect_inside`). `decodeAt` decodes them with
//! `Image.cropped` and refuses the other one with `image_cropped`.
//!
//! td81, td63, td122. `decodeAt` refuses them with the category that names the missing
//! evidence or the deferred writer. The exporter writes the descendants of td63 itself.

const std = @import("std");

pub const type_at: usize = 25;
pub const ref_at: usize = 0x1a;
pub const owner_at: usize = 0x26;
pub const frame_index_at: usize = 50;
pub const frame_flag_at: usize = 53;
pub const rect_at: usize = 104;
pub const min_node: usize = 80;

pub const locus_type: u8 = 9;
pub const rbox_type: u8 = 13;
pub const paint_type: u8 = 14;
/// Node type 119, an image fill resource. It holds its raster file after +136, as a td14 does.
pub const image_fill_type: u8 = 119;
pub const dim_type: u8 = 63;
pub const light_type: u8 = 81;
pub const solid_type: u8 = 95;
pub const cache_type: u8 = 114;
pub const viewport_type: u8 = 122;

pub const locus_size: usize = 126;
pub const locus_xyz_at: usize = 102;
pub const rbox_size: usize = 204;
pub const rbox_corner_at: usize = 140;
pub const rbox_dir_at: usize = 156;
pub const rbox_l1_at: usize = 172;
pub const rbox_l2_at: usize = 180;
pub const rbox_dy_at: usize = 188;
pub const rbox_dx_at: usize = 196;
pub const solid_size: usize = 388;
/// The td95 size in rosetta's solid.cone.asym and ix.spatial documents. Its fields up to
/// `solid_min_at` + 24 match those of `solid_size`.
pub const solid_short_size: usize = 332;
pub const solid_rot_at: usize = 148;
pub const solid_origin_at: usize = 220;
pub const solid_max_at: usize = 244;
pub const solid_min_at: usize = 268;
pub const light_size: usize = 396;
pub const csg_head: usize = 186;

pub const Limits = struct {
    /// Nodes scanned after a td95 for its result td114. The corpus result is the next node.
    max_solid_scan: usize = 16,
    /// Wire points of one td95 result. The corpus maximum is 518.
    max_wire_points: usize = 1 << 20,
    /// Bytes of one embedded PNG. The corpus maximum is about 507 KB.
    max_image_bytes: usize = 64 << 20,
    /// Wire points times td85 mesh indices in the frame check against the mesh. The rosetta
    /// maximum is 774 × 864.
    max_mesh_pairs: u64 = 1 << 24,
    /// Pixels of one embedded PNG. The corpus maximum is 2339 × 1654.
    max_image_pixels: u64 = 1 << 28,
    /// Chunks of one embedded PNG.
    max_png_chunks: usize = 1 << 16,
    /// Bytes searched after `+136` for the PNG signature. The corpus offset is 888.
    max_png_search: usize = 1 << 16,
};

pub const Options = struct {
    limits: Limits = .{},
    /// The offset of the td85 whose cached mesh the td95 result replaces. When the placed wire
    /// extent misses the td95 world box, the frame check measures the wire against this mesh.
    mesh: ?usize = null,
    /// The offset of the plane-frame table (`writer2d.isPlaneTable`). A td14 with 0x80 at +53
    /// is placed in frame `+50` of it. Without it such a td14 refuses with `plane_frame`.
    plane_table: ?usize = null,
};

pub const Category = enum {
    /// The node runs past the stream or is shorter than its layout.
    truncated,
    /// The size word differs from the fixed size of the type.
    size_mismatch,
    /// The node has 0x80 at +53.
    plane_frame,
    /// A coordinate is NaN or infinite.
    nonfinite,
    /// The td13 direction is other than (0, 1).
    box_rotated,
    /// A td13 side length is zero or negative.
    box_side,
    /// The td13 header rect differs from the rebuilt box.
    box_rect_mismatch,
    /// A td13 corner diameter is negative or exceeds its side.
    box_diameter_range,
    /// A td13 corner diameter is 0 or equals its side. No native reference shows the
    /// construction there.
    box_corner_unverified,
    /// No td114 follows the td95 within `max_solid_scan` nodes.
    solid_no_result,
    /// The td114 section directory is malformed or lacks section 0 or 19.
    solid_sections,
    /// The wire holds more points than `max_wire_points`.
    solid_limit,
    /// The td95 rotation is not orthonormal with determinant 1.
    solid_rotation,
    /// The placed wire extent differs from the td95 world box, and the placed wire lies off the
    /// td85 mesh, or no mesh was given.
    solid_frame_mismatch,
    /// Section 18 is short or holds a nonfinite value.
    solid_translation,
    /// The td14 matrix is other than a rotation about z. No reference shows a mirrored or
    /// tilted image.
    image_orientation_unverified,
    /// The td14 header rect lies outside the placed image box, so it is no crop of the box.
    image_cropped,
    /// The td14 image box has a side of 0 or less.
    image_box,
    /// `paintRaster` finds no valid PNG or JPEG in the td14.
    image_raster,
    /// td81 placement and semantics are unverified.
    light_semantics_unverified,
    /// td63 has no DIMENSION writer. The exporter writes its descendants.
    dimension_deferred,
    /// td122 needs its view and projection selectors.
    view_selector_deferred,
    /// The node type has no decoder here.
    not_handled,
};

pub const Refusal = struct {
    category: Category,
    /// Offset of the field that caused the refusal, from the node's size word.
    field: usize = 0,
    detail: []const u8,
};

pub const Identity = struct {
    offset: usize,
    td: u8,
    size: u32,
    ref: u16,
    owner: u64,
};

/// A td9 point. `xyz` is in document mm.
///
/// Writer contract: one DXF POINT at `xyz · k` with the container placement.
pub const Point = struct {
    id: Identity,
    xyz: [3]f64,
};

/// A td13 rounded rectangle, axis aligned. Coordinates and radii are in document mm.
///
/// Writer contract: one closed planar DXF SPLINE (group 70 = 11), degree 2, at z = 0 of the
/// container. Its knots are `native_knots`. Its 18 control points are `nativeNet()` · k,
/// without weights. That is the entity Vectorworks writes for three rounded rectangles in a
/// reference DXF.
pub const RoundedRect = struct {
    id: Identity,
    x0: f64,
    y0: f64,
    x1: f64,
    y1: f64,
    rx: f64,
    ry: f64,

    pub const net_len = 18;

    /// The 18 control points of the native construction. It starts at the top tangent point
    /// (x1 - rx, y1) and runs clockwise. Each corner holds the points at rx(√3 - 1) and
    /// ry(√3 - 1) from the corner along its edges and the point (rx(2 - √3), ry(2 - √3)) in
    /// from the corner. The right, bottom and left edges hold their midpoints. Point 16 lies
    /// on the top edge at fraction 1/2 + a/(4e) from point 15 to point 17. a and e are the
    /// corner and edge spans of `native_knots`.
    pub fn nativeNet(r: RoundedRect) [net_len][2]f64 {
        const u = @sqrt(3.0) - 1;
        const v = 2 - @sqrt(3.0);
        const cx = (r.x0 + r.x1) / 2;
        const cy = (r.y0 + r.y1) / 2;
        var n = [net_len][2]f64{
            .{ r.x1 - r.rx, r.y1 },              .{ r.x1 - r.rx * u, r.y1 },
            .{ r.x1 - r.rx * v, r.y1 - r.ry * v }, .{ r.x1, r.y1 - r.ry * u },
            .{ r.x1, cy },                       .{ r.x1, r.y0 + r.ry * u },
            .{ r.x1 - r.rx * v, r.y0 + r.ry * v }, .{ r.x1 - r.rx * u, r.y0 },
            .{ cx, r.y0 },                       .{ r.x0 + r.rx * u, r.y0 },
            .{ r.x0 + r.rx * v, r.y0 + r.ry * v }, .{ r.x0, r.y0 + r.ry * u },
            .{ r.x0, cy },                       .{ r.x0, r.y1 - r.ry * u },
            .{ r.x0 + r.rx * v, r.y1 - r.ry * v }, .{ r.x0 + r.rx * u, r.y1 },
            .{ 0, r.y1 },                        .{ r.x1 - r.rx, r.y1 },
        };
        n[16][0] = n[15][0] + native_close * (n[17][0] - n[15][0]);
        return n;
    }
};

/// Corner span a and edge span e of `native_knots`. Each corner has three spans of a and
/// each edge one span of e = (9 + 4√3)a. The last edge span is e - a/2. The spans sum to 1.
pub const native_span_a: f64 = 1.0 / (47.5 + 16.0 * @sqrt(3.0));
pub const native_span_e: f64 = (9.0 + 4.0 * @sqrt(3.0)) * native_span_a;
pub const native_close: f64 = 0.5 + native_span_a / (4.0 * native_span_e);
pub const native_knots: [21]f64 = blk: {
    var k: [21]f64 = undefined;
    k[0] = 0;
    k[1] = 0;
    k[2] = 0;
    var t: f64 = 0;
    var i: usize = 3;
    for (0..4) |c| {
        for (0..3) |_| {
            t += native_span_a;
            k[i] = t;
            i += 1;
        }
        if (c < 3) {
            t += native_span_e;
            k[i] = t;
            i += 1;
        }
    }
    k[18] = 1;
    k[19] = 1;
    k[20] = 1;
    break :blk k;
};

/// A td95 result: the td114 cache and the frame that places its local coordinates.
///
/// Writer contract: writer2d.zig reads the solid from the td114 at `cache_offset` as `readCsg`
/// reads a CSG result, with section 18 translation `translation`. Each local vertex p then
/// goes to `toWorld(p)` and is multiplied by k. The writer checks its shells against the wire
/// with `wireAgrees` in local coordinates.
pub const SolidResult = struct {
    id: Identity,
    rot: [9]f64,
    origin: [3]f64,
    world_min: [3]f64,
    world_max: [3]f64,
    cache_offset: usize,
    cache_size: u32,
    /// Absolute stream offsets of sections 0, 13, 19 and the cache node end.
    wire_at: usize,
    wire_end: usize,
    xt_at: usize,
    xt_end: usize,
    translation: [3]f64,
    wire_points: usize,
    /// The largest difference between the placed wire extent and the world box.
    frame_dev: f64,
    /// The largest distance from a placed wire point to the td85 mesh. Null when `frame_dev`
    /// passes.
    mesh_dev: ?f64 = null,

    /// Rᵀp + o.
    pub fn toWorld(s: SolidResult, p: [3]f64) [3]f64 {
        var w: [3]f64 = undefined;
        for (0..3) |c| w[c] = s.rot[c] * p[0] + s.rot[3 + c] * p[1] + s.rot[6 + c] * p[2] + s.origin[c];
        return w;
    }
};

pub const Result = union(enum) {
    point: Point,
    rounded_rect: RoundedRect,
    solid: SolidResult,
    image: Image,
    refused: Refusal,

    pub fn describe(r: Result, w: *std.Io.Writer) std.Io.Writer.Error!void {
        switch (r) {
            .point => |p| try w.print("point ref={d} xyz=({d},{d},{d})", .{ p.id.ref, p.xyz[0], p.xyz[1], p.xyz[2] }),
            .rounded_rect => |b| try w.print("rounded_rect ref={d} x={d}..{d} y={d}..{d} rx={d} ry={d}", .{ b.id.ref, b.x0, b.x1, b.y0, b.y1, b.rx, b.ry }),
            .solid => |s| try w.print("solid ref={d} cache={d} size={d} wire_points={d} xt_bytes={d} frame_dev={e:.3} mesh_dev={?e:.3} t=({d},{d},{d})", .{ s.id.ref, s.cache_offset, s.cache_size, s.wire_points, s.xt_end - s.xt_at, s.frame_dev, s.mesh_dev, s.translation[0], s.translation[1], s.translation[2] }),
            .image => |m| try w.print("image ref={d} {s} {d}x{d} bytes={d} box={d}x{d}", .{ m.id.ref, @tagName(m.raster.format), m.raster.width, m.raster.height, m.raster.len, m.place.width, m.place.height }),
            .refused => |f| try w.print("refused {s} field=+{d} {s}", .{ @tagName(f.category), f.field, f.detail }),
        }
    }
};

fn f64At(s: []const u8, o: usize) f64 {
    return @bitCast(std.mem.readInt(u64, s[o..][0..8], .little));
}

fn u32At(s: []const u8, o: usize) u32 {
    return std.mem.readInt(u32, s[o..][0..4], .little);
}

fn refuse(c: Category, field: usize, detail: []const u8) Result {
    return .{ .refused = .{ .category = c, .field = field, .detail = detail } };
}

/// The identity of the node at `off`, or null when its header runs past the stream.
pub fn identity(stream: []const u8, off: usize) ?Identity {
    if (off > stream.len or stream.len - off < min_node) return null;
    const size = u32At(stream, off);
    if (size < min_node or size > stream.len - off) return null;
    return .{
        .offset = off,
        .td = stream[off + type_at],
        .size = size,
        .ref = std.mem.readInt(u16, stream[off + ref_at ..][0..2], .little),
        .owner = std.mem.readInt(u64, stream[off + owner_at ..][0..8], .little),
    };
}

/// Decode the node at `off`.
pub fn decodeAt(stream: []const u8, off: usize, opt: Options) Result {
    const id = identity(stream, off) orelse return refuse(.truncated, 0, "node header past the stream");
    return switch (id.td) {
        locus_type => decodeLocus(stream, id),
        rbox_type => decodeRbox(stream, id),
        solid_type => decodeSolid(stream, id, opt),
        paint_type => decodePaint(stream, id, opt),
        light_type => refuse(.light_semantics_unverified, 140, "td81 light: position, direction and light kind are unverified"),
        dim_type => refuse(.dimension_deferred, 0, "td63 dimension: no DIMENSION writer, complete_export.zig writes the descendants"),
        viewport_type => refuse(.view_selector_deferred, 0, "td122: view and projection selectors are deferred"),
        else => refuse(.not_handled, type_at, "node type has no decoder in unsupported_nodes.zig"),
    };
}

fn fixedSize(id: Identity, want: usize) ?Result {
    if (id.size < want) return refuse(.truncated, 0, "node shorter than its layout");
    if (id.size != want) return refuse(.size_mismatch, 0, "size word differs from the layout");
    return null;
}

fn decodeLocus(s: []const u8, id: Identity) Result {
    if (fixedSize(id, locus_size)) |r| return r;
    if (s[id.offset + frame_flag_at] == 0x80) return refuse(.plane_frame, frame_flag_at, "td9 in a plane frame");
    var p: [3]f64 = undefined;
    for (&p, 0..) |*c, i| {
        c.* = f64At(s, id.offset + locus_xyz_at + 8 * i);
        if (!std.math.isFinite(c.*)) return refuse(.nonfinite, locus_xyz_at + 8 * i, "td9 coordinate");
    }
    return .{ .point = .{ .id = id, .xyz = p } };
}

fn near(a: f64, b: f64, scale: f64) bool {
    return @abs(a - b) <= 1e-9 * @max(1.0, scale);
}

fn decodeRbox(s: []const u8, id: Identity) Result {
    if (fixedSize(id, rbox_size)) |r| return r;
    const o = id.offset;
    if (s[o + frame_flag_at] == 0x80) return refuse(.plane_frame, frame_flag_at, "td13 in a plane frame");
    var v: [12]f64 = undefined;
    const at = [12]usize{ 104, 112, 120, 128, rbox_corner_at, rbox_corner_at + 8, rbox_dir_at, rbox_dir_at + 8, rbox_l1_at, rbox_l2_at, rbox_dy_at, rbox_dx_at };
    for (&v, at) |*x, a| {
        x.* = f64At(s, o + a);
        if (!std.math.isFinite(x.*)) return refuse(.nonfinite, a, "td13 field");
    }
    const top, const left, const bottom, const right, const cy, const cx, const dy, const dx, const l1, const l2, const d_y, const d_x = v;
    if (dy != 0 or !(dx > 0)) return refuse(.box_rotated, rbox_dir_at, "td13 direction other than (0, 1)");
    if (!(l1 > 0)) return refuse(.box_side, rbox_l1_at, "td13 side l1 not positive");
    if (!(l2 > 0)) return refuse(.box_side, rbox_l2_at, "td13 side l2 not positive");
    const x0 = cx;
    const y0 = cy;
    const x1 = cx + l1;
    const y1 = cy + l2;
    const scale = @max(@abs(x0), @abs(x1), @abs(y0), @abs(y1));
    if (!near(left, x0, scale) or !near(right, x1, scale) or !near(bottom, y0, scale) or !near(top, y1, scale))
        return refuse(.box_rect_mismatch, rect_at, "td13 header rect differs from the rebuilt box");
    if (d_y < 0 or d_y > l2 * (1 + 1e-12)) return refuse(.box_diameter_range, rbox_dy_at, "td13 y diameter outside [0, l2]");
    if (d_x < 0 or d_x > l1 * (1 + 1e-12)) return refuse(.box_diameter_range, rbox_dx_at, "td13 x diameter outside [0, l1]");
    if (d_y == 0 or near(d_y, l2, l2)) return refuse(.box_corner_unverified, rbox_dy_at, "td13 y diameter 0 or equal to l2 has no native sample");
    if (d_x == 0 or near(d_x, l1, l1)) return refuse(.box_corner_unverified, rbox_dx_at, "td13 x diameter 0 or equal to l1 has no native sample");
    return .{ .rounded_rect = .{ .id = id, .x0 = x0, .y0 = y0, .x1 = x1, .y1 = y1, .rx = d_x / 2, .ry = d_y / 2 } };
}

/// The section directory of the td114 at `ro`, as writer2d.zig's `csgDirectory` reads it.
const Dir = struct {
    at: [20]?usize = @splat(null),
    starts: [14]usize = undefined,
    n: usize = 0,
    trailer: usize,
    node_end: usize,

    fn next(d: *const Dir, a: usize) usize {
        var z = d.trailer;
        for (d.starts[0..d.n]) |x| if (x > a and x < z) {
            z = x;
        };
        return z;
    }
};

fn csgDir(s: []const u8, ro: usize, size: usize) ?Dir {
    if (size < csg_head) return null;
    var d = Dir{ .trailer = ro + size - 6, .node_end = ro + size };
    if (ro + 96 + @as(usize, u32At(s, ro + 92)) != d.trailer) return null;
    var ids: [14]u16 = undefined;
    for (1..15) |i| {
        const idv = std.mem.readInt(u16, s[ro + 90 + 6 * i ..][0..2], .little);
        if (idv == 0xFFFF) continue;
        const a = ro + 96 + @as(usize, u32At(s, ro + 92 + 6 * i));
        if (a < ro + csg_head or a > d.trailer) return null;
        for (ids[0..d.n]) |x| if (x == idv) return null;
        ids[d.n] = idv;
        d.starts[d.n] = a;
        d.n += 1;
        if (idv < d.at.len) d.at[idv] = a;
    }
    return d;
}

fn decodeSolid(s: []const u8, id: Identity, opt: Options) Result {
    const lim = opt.limits;
    if (id.size != solid_short_size) if (fixedSize(id, solid_size)) |r| return r;
    const o = id.offset;
    if (s[o + frame_flag_at] == 0x80) return refuse(.plane_frame, frame_flag_at, "td95 in a plane frame");
    var res = SolidResult{
        .id = id,
        .rot = undefined,
        .origin = undefined,
        .world_min = undefined,
        .world_max = undefined,
        .cache_offset = 0,
        .cache_size = 0,
        .wire_at = 0,
        .wire_end = 0,
        .xt_at = 0,
        .xt_end = 0,
        .translation = .{ 0, 0, 0 },
        .wire_points = 0,
        .frame_dev = 0,
    };
    for (&res.rot, 0..) |*x, i| x.* = f64At(s, o + solid_rot_at + 8 * i);
    for (0..3) |c| {
        res.origin[c] = f64At(s, o + solid_origin_at + 8 * c);
        res.world_max[c] = f64At(s, o + solid_max_at + 8 * c);
        res.world_min[c] = f64At(s, o + solid_min_at + 8 * c);
    }
    for (res.rot) |x| if (!std.math.isFinite(x)) return refuse(.nonfinite, solid_rot_at, "td95 rotation");
    for (0..3) |c| if (!std.math.isFinite(res.origin[c]) or !std.math.isFinite(res.world_max[c]) or !std.math.isFinite(res.world_min[c]))
        return refuse(.nonfinite, solid_origin_at, "td95 origin or world box");
    // R·Rᵀ = I and det R = 1.
    const m = res.rot;
    for (0..3) |i| for (0..3) |j| {
        const d = m[3 * i] * m[3 * j] + m[3 * i + 1] * m[3 * j + 1] + m[3 * i + 2] * m[3 * j + 2];
        if (@abs(d - @as(f64, if (i == j) 1 else 0)) > 1e-9) return refuse(.solid_rotation, solid_rot_at, "td95 rotation not orthonormal");
    };
    const det = m[0] * (m[4] * m[8] - m[5] * m[7]) - m[1] * (m[3] * m[8] - m[5] * m[6]) + m[2] * (m[3] * m[7] - m[4] * m[6]);
    if (@abs(det - 1) > 1e-9) return refuse(.solid_rotation, solid_rot_at, "td95 rotation determinant other than 1");

    // The result td114 carries the td95's address. The first node after the td95 with another
    // owner holds that address.
    var at = o + id.size;
    var scanned: usize = 0;
    const ro = while (scanned < lim.max_solid_scan) : (scanned += 1) {
        const n = identity(s, at) orelse return refuse(.solid_no_result, 0, "stream ends before the td95 result");
        if (n.owner != id.owner) {
            if (n.td != cache_type) return refuse(.solid_no_result, 0, "first node owned by the td95 is not a td114");
            break n;
        }
        at += n.size;
    } else return refuse(.solid_no_result, 0, "no td114 owned by the td95 within max_solid_scan nodes");
    res.cache_offset = ro.offset;
    res.cache_size = ro.size;
    const d = csgDir(s, ro.offset, ro.size) orelse return refuse(.solid_sections, 0, "td114 section directory malformed");
    const w0 = d.at[0] orelse return refuse(.solid_sections, 0, "td114 without section 0");
    // A body with no edge, such as solid.sphere.offset, has no section 13. Section 14 or 19
    // then follows the wire.
    const w1 = d.at[13] orelse d.next(w0);
    const xt = d.at[19] orelse return refuse(.solid_sections, 0, "td114 without section 19");
    if (d.next(w0) != w1 or w1 <= w0 or (w1 - w0) % 24 != 0) return refuse(.solid_sections, 0, "td114 section 0 does not end at section 13 or the next section on a point boundary");
    res.wire_at = w0;
    res.wire_end = w1;
    res.xt_at = xt;
    res.xt_end = d.node_end;
    res.wire_points = (w1 - w0) / 24;
    if (res.wire_points > lim.max_wire_points) return refuse(.solid_limit, 0, "td114 wire exceeds max_wire_points");
    if (d.at[18]) |t| {
        if (d.next(t) < t + 32) return refuse(.solid_translation, 0, "td114 section 18 short");
        for (0..3) |c| {
            res.translation[c] = f64At(s, t + 8 * c);
            if (!std.math.isFinite(res.translation[c])) return refuse(.solid_translation, 0, "td114 section 18 nonfinite");
        }
        if (f64At(s, t + 24) != 1.0) return refuse(.solid_translation, 0, "td114 section 18 fourth value other than 1");
    }

    var lo = [3]f64{ std.math.inf(f64), std.math.inf(f64), std.math.inf(f64) };
    var hi = [3]f64{ -std.math.inf(f64), -std.math.inf(f64), -std.math.inf(f64) };
    var p = w0;
    while (p < w1) : (p += 24) {
        const q = res.toWorld(.{ f64At(s, p), f64At(s, p + 8), f64At(s, p + 16) });
        for (0..3) |c| {
            if (!std.math.isFinite(q[c])) return refuse(.nonfinite, 0, "td114 wire point");
            lo[c] = @min(lo[c], q[c]);
            hi[c] = @max(hi[c], q[c]);
        }
    }
    for (0..3) |c| res.frame_dev = @max(res.frame_dev, @abs(lo[c] - res.world_min[c]), @abs(hi[c] - res.world_max[c]));
    if (res.frame_dev <= 1e-3) return .{ .solid = res };
    // The world box is the extent of the td85 mesh. The wire is another tessellation of the
    // same body, so on a curved body its extent misses the box by up to 0.13 mm in rosetta.
    const mesh = opt.mesh orelse return refuse(.solid_frame_mismatch, solid_max_at, "td95 placed wire extent differs from the world box by more than 1e-3 mm");
    var side: f64 = 0;
    for (0..3) |c| side = @max(side, res.world_max[c] - res.world_min[c]);
    res.mesh_dev = meshDistance(s, mesh, res, lim) orelse return refuse(.solid_frame_mismatch, 0, "td85 mesh malformed or over max_mesh_pairs");
    if (res.mesh_dev.? > 0.01 * side) return refuse(.solid_frame_mismatch, solid_max_at, "td95 placed wire lies off the td85 mesh by more than 1% of the world box");
    return .{ .solid = res };
}

/// The largest distance from a placed wire point of `res` to the triangle fans of the cached
/// mesh of the td85 at `off`, as complete_export.zig's `boundaryRep` reads it. Null when the mesh is
/// malformed or the work exceeds `max_mesh_pairs`.
fn meshDistance(s: []const u8, off: usize, res: SolidResult, lim: Limits) ?f64 {
    const id = identity(s, off) orelse return null;
    if (id.size < 156) return null;
    const np: u64 = u32At(s, off + 140);
    const ni: u64 = u32At(s, off + 144);
    const nf: u64 = u32At(s, off + 148);
    const ne: u64 = u32At(s, off + 152);
    const ix_at = off + 156 + 24 * np;
    const f_at = ix_at + 4 * ni;
    if (f_at + 8 * nf + 16 * ne != off + id.size) return null;
    if (ni > lim.max_mesh_pairs or res.wire_points * ni > lim.max_mesh_pairs) return null;
    const pt = struct {
        fn at(b: []const u8, o: usize, k: u64) [3]f64 {
            return .{ f64At(b, o + 156 + 24 * k), f64At(b, o + 164 + 24 * k), f64At(b, o + 172 + 24 * k) };
        }
    }.at;
    var worst: f64 = 0;
    var p = res.wire_at;
    while (p < res.wire_end) : (p += 24) {
        const q = res.toWorld(.{ f64At(s, p), f64At(s, p + 8), f64At(s, p + 16) });
        var best = std.math.inf(f64);
        for (0..nf) |f| {
            const n = u32At(s, f_at + 8 * f);
            const start: u64 = u32At(s, f_at + 8 * f + 4);
            if (n < 3 or start + n > ni) return null;
            var v: [3][3]f64 = undefined;
            for (0..n) |j| {
                const k = u32At(s, ix_at + 4 * (start + j));
                if (k == 0 or k > np) return null;
                const x = pt(s, off, k - 1);
                if (j == 0) {
                    v[0] = x;
                } else if (j == 1) {
                    v[2] = x;
                } else {
                    v[1] = v[2];
                    v[2] = x;
                    best = @min(best, triangleDistance(q, v));
                }
            }
        }
        if (!std.math.isFinite(best)) return null;
        worst = @max(worst, best);
    }
    return worst;
}

/// The distance from `p` to the triangle `t`, after Ericson's closest point on a triangle.
fn triangleDistance(p: [3]f64, t: [3][3]f64) f64 {
    const V = @Vector(3, f64);
    const a: V = t[0];
    const b: V = t[1];
    const c: V = t[2];
    const x: V = p;
    const dot = struct {
        fn f(u: V, w: V) f64 {
            return @reduce(.Add, u * w);
        }
    }.f;
    const ab = b - a;
    const ac = c - a;
    const d1 = dot(ab, x - a);
    const d2 = dot(ac, x - a);
    const d3 = dot(ab, x - b);
    const d4 = dot(ac, x - b);
    const d5 = dot(ab, x - c);
    const d6 = dot(ac, x - c);
    const va = d3 * d6 - d5 * d4;
    const vb = d5 * d2 - d1 * d6;
    const vc = d1 * d4 - d3 * d2;
    const q: V = if (d1 <= 0 and d2 <= 0)
        a
    else if (d3 >= 0 and d4 <= d3)
        b
    else if (d6 >= 0 and d5 <= d6)
        c
    else if (vc <= 0 and d1 >= 0 and d3 <= 0)
        a + ab * @as(V, @splat(d1 / (d1 - d3)))
    else if (vb <= 0 and d2 >= 0 and d6 <= 0)
        a + ac * @as(V, @splat(d2 / (d2 - d6)))
    else if (va <= 0 and d4 - d3 >= 0 and d5 - d6 >= 0)
        b + (c - b) * @as(V, @splat((d4 - d3) / ((d4 - d3) + (d5 - d6))))
    else blk: {
        const den = va + vb + vc;
        if (den == 0) break :blk a;
        break :blk a + ab * @as(V, @splat(vb / den)) + ac * @as(V, @splat(vc / den));
    };
    return @sqrt(dot(x - q, x - q));
}

pub const paint_rot_at: usize = 140;
pub const paint_origin_at: usize = 212;
pub const paint_width_at: usize = 236;
pub const paint_height_at: usize = 244;

/// The td14 placement. A local point (u, v) of the image box u in [0, width], v in
/// [-height, 0] is at Rᵀ(u, v, 0) + (ox, oy) in the container. On the corpus nodes the four
/// placed corners span the header rect at +104. The two annotation.bitmap references put pixel
/// row 0 at v = 0. No reference shows a mirrored matrix.
/// In 50 nodes of three documents, the header rect is a strict subset of the placed box. The
/// node bytes hold no crop value in pixels, fractions or offsets. In
/// annotation.bitmap.rotated_cropped the crop object follows the td14 as a td11 group after a td76
/// `niap` record. Its coordinates are local (u, v) of the image box.
pub const PaintPlacement = struct {
    rot: [9]f64,
    origin: [2]f64,
    width: f64,
    height: f64,
    /// The largest difference between the placed box extent and the header rect.
    rect_dev: f64,
    /// The header rect lies within the placed box extent, with a tolerance of 1e-6 of the
    /// larger box side.
    rect_inside: bool,
    /// The header rect at +104 as top, left, bottom, right.
    rect: [4]f64 = .{ 0, 0, 0, 0 },

    pub fn toWorld(p: PaintPlacement, u: f64, v: f64) [2]f64 {
        return .{ p.rot[0] * u + p.rot[3] * v + p.origin[0], p.rot[1] * u + p.rot[4] * v + p.origin[1] };
    }
};

/// The placement of the td14 at `off`, or null when the node is short or a field is
/// nonfinite.
pub fn paintPlacement(stream: []const u8, off: usize) ?PaintPlacement {
    const id = identity(stream, off) orelse return null;
    if (id.td != paint_type or id.size < paint_height_at + 8) return null;
    var p = PaintPlacement{ .rot = undefined, .origin = undefined, .width = f64At(stream, off + paint_width_at), .height = f64At(stream, off + paint_height_at), .rect_dev = 0, .rect_inside = false };
    for (&p.rot, 0..) |*x, i| x.* = f64At(stream, off + paint_rot_at + 8 * i);
    p.origin = .{ f64At(stream, off + paint_origin_at), f64At(stream, off + paint_origin_at + 8) };
    for (p.rot) |x| if (!std.math.isFinite(x)) return null;
    if (!std.math.isFinite(p.origin[0]) or !std.math.isFinite(p.origin[1]) or !std.math.isFinite(p.width) or !std.math.isFinite(p.height)) return null;
    p.rect = .{ f64At(stream, off + 104), f64At(stream, off + 112), f64At(stream, off + 120), f64At(stream, off + 128) };
    fitRect(&p);
    return p;
}

/// Set `rect_dev` and `rect_inside` from the placed box and the header rect.
fn fitRect(p: *PaintPlacement) void {
    var lo = [2]f64{ std.math.inf(f64), std.math.inf(f64) };
    var hi = [2]f64{ -std.math.inf(f64), -std.math.inf(f64) };
    for ([_][2]f64{ .{ 0, 0 }, .{ p.width, 0 }, .{ 0, -p.height }, .{ p.width, -p.height } }) |c| {
        const w = p.toWorld(c[0], c[1]);
        for (0..2) |k| {
            lo[k] = @min(lo[k], w[k]);
            hi[k] = @max(hi[k], w[k]);
        }
    }
    const top, const left, const bottom, const right = p.rect;
    p.rect_dev = @max(@abs(lo[0] - left), @abs(hi[0] - right), @abs(lo[1] - bottom), @abs(hi[1] - top));
    const e = 1e-6 * @max(@abs(p.width), @abs(p.height));
    p.rect_inside = left >= lo[0] - e and right <= hi[0] + e and bottom >= lo[1] - e and top <= hi[1] + e;
}

/// A td14 bitmap with a rotation about z, or a td14 in a plane frame projected to the plan. An
/// image in a vertical frame has a zero pixel vector, as in the Vectorworks DXF.
///
/// Writer contract: one DXF IMAGE of `raster.width` × `raster.height` pixels. Its insertion
/// point is `place.toWorld(0, -height)` · k. Its pixel vectors are `place.rot[0..2]` ·
/// k·width/px_w along a row and `place.rot[3..5]` · k·height/px_h up a column. Pixel row 0 lies
/// at the box top. The IMAGE of each annotation.bitmap reference holds these values to 6e-14 mm.
pub const Image = struct {
    id: Identity,
    place: PaintPlacement,
    raster: Raster,
    /// The header rect is a strict subset of the placed box. The crop object is outside the
    /// node, and the writer must find it.
    cropped: bool = false,
};

/// The frame of the node at `o` (a td14 image, or a box that `writer2d.tiltedFrameAt` takes) in
/// the plane table at `table`: a row-major 3x3 matrix F and a translation f, or null when the
/// index at +50 is past the table, a value is nonfinite or F is not orthonormal.
pub fn planeFrame(s: []const u8, table: usize, o: usize) ?[12]f64 {
    if (table + 124 > s.len) return null;
    const i: usize = std.mem.readInt(u16, s[o + frame_index_at ..][0..2], .little);
    if (i >= u32At(s, table + 120)) return null;
    const at = table + 130 + 96 * i;
    if (at + 96 > s.len) return null;
    var f: [12]f64 = undefined;
    for (&f, 0..) |*x, j| {
        x.* = f64At(s, at + 8 * j);
        if (!std.math.isFinite(x.*)) return null;
    }
    for (0..3) |a| for (0..3) |b| {
        const d = f[3 * a] * f[3 * b] + f[3 * a + 1] * f[3 * b + 1] + f[3 * a + 2] * f[3 * b + 2];
        if (!near(d, if (a == b) 1 else 0, 1)) return null;
    };
    return f;
}

fn decodePaint(s: []const u8, id: Identity, opt: Options) Result {
    const o = id.offset;
    if (id.size < paint_height_at + 8) return refuse(.truncated, 0, "node shorter than its layout");
    const frame: ?[12]f64 = if (s[o + frame_flag_at] != 0x80) null else if (opt.plane_table) |t|
        planeFrame(s, t, o) orelse return refuse(.plane_frame, frame_index_at, "td14 plane frame: no orthonormal frame at +50")
    else
        return refuse(.plane_frame, frame_flag_at, "td14 in a plane frame");
    var p = paintPlacement(s, o) orelse return refuse(.nonfinite, paint_rot_at, "td14 placement");
    const r = p.rot;
    const tilt = r[2] != 0 or r[5] != 0 or r[6] != 0 or r[7] != 0 or r[8] != 1;
    if (tilt or !near(r[0] * r[0] + r[1] * r[1], 1, 1) or !near(r[3] * r[3] + r[4] * r[4], 1, 1) or !near(r[0] * r[3] + r[1] * r[4], 0, 1))
        return refuse(.image_orientation_unverified, paint_rot_at, "td14 image: the matrix is other than a rotation about z");
    if (!(p.width > 0 and p.height > 0)) return refuse(.image_box, paint_width_at, "td14 image box");
    // A framed image lies in the plane of its frame: a point q of its placement is at
    // Fᵀ(q, 0) + f. The plan keeps x and y of that point, so an image in a vertical frame has a
    // zero vector along the axis that the frame turns into z. The three plan scans of one
    // plan, in frames 0 and 1 (identity, f.z = -100) and 4 (a vertical plane, whose td14 matrix
    // alone is a mirror), give the three Vectorworks IMAGE insertions and pixel vectors to the
    // last printed digit this way.
    if (frame) |f| {
        var q = p;
        for (0..2) |c| {
            q.rot[c] = r[0] * f[c] + r[1] * f[3 + c];
            q.rot[3 + c] = r[3] * f[c] + r[4] * f[3 + c];
            q.origin[c] = p.origin[0] * f[c] + p.origin[1] * f[3 + c] + f[9 + c];
        }
        fitRect(&q);
        p = q;
    }
    // A mirror in the plan is unverified: no reference holds one.
    if (p.rot[0] * p.rot[4] - p.rot[1] * p.rot[3] < -1e-9)
        return refuse(.image_orientation_unverified, paint_rot_at, "td14 image: the plan matrix is a mirror");
    const cropped = p.rect_dev > 1e-6 * @max(p.width, p.height);
    if (cropped and !p.rect_inside) return refuse(.image_cropped, rect_at, "td14 image: the header rect lies outside the placed box");
    const raster = paintRaster(s, o, opt.limits) catch return refuse(.image_raster, 136, "td14 image: no valid PNG or JPEG");
    return .{ .image = .{ .id = id, .place = p, .raster = raster, .cropped = cropped } };
}

pub const RasterError = error{
    /// The node runs past the stream or has no PNG or JPEG signature in the searched range.
    NoRaster,
    /// A PNG chunk or JPEG segment runs past the node, a PNG CRC is wrong, IHDR is not the
    /// first PNG chunk, the JPEG has no frame header, or the end marker is missing.
    Malformed,
    /// The raster exceeds `max_image_bytes`, `max_image_pixels` or `max_png_chunks`.
    Limit,
};

pub const RasterFormat = enum { png, jpeg };

/// An embedded raster file. `at` and `len` are absolute stream offsets of the whole file.
///
/// Writer contract for a later IMAGE writer: copy `stream[at..][0..len]` to a separate file
/// beside the DXF with the extension of `format`, and reference it from IMAGEDEF with a
/// relative path.
pub const Raster = struct {
    format: RasterFormat,
    at: usize,
    len: usize,
    width: u32,
    height: u32,
    /// PNG bit depth or JPEG sample precision.
    bit_depth: u8,
    /// PNG colour type, or the JPEG component count.
    color: u8,
    /// PNG chunks or JPEG marker segments.
    parts: usize,
};

const png_sig = "\x89PNG\r\n\x1a\n";
const jpeg_sig = "\xff\xd8\xff";

/// Find and validate the raster file of the td14 or td119 at `off`. The earliest PNG or JPEG
/// signature after `+136` is taken. Every PNG chunk CRC is checked. A JPEG is walked marker
/// by marker to its EOI.
pub fn paintRaster(stream: []const u8, off: usize, lim: Limits) RasterError!Raster {
    const id = identity(stream, off) orelse return error.NoRaster;
    if ((id.td != paint_type and id.td != image_fill_type) or id.size < 136 + png_sig.len) return error.NoRaster;
    const end = off + id.size;
    const area = stream[off + 136 .. @min(end, off + 136 + lim.max_png_search)];
    const p = std.mem.indexOf(u8, area, png_sig);
    const j = std.mem.indexOf(u8, area, jpeg_sig);
    if (p) |pi| if (j == null or pi < j.?) return png(stream, off + 136 + pi, end, lim);
    if (j) |ji| return jpeg(stream, off + 136 + ji, end, lim);
    return error.NoRaster;
}

fn png(stream: []const u8, at: usize, end: usize, lim: Limits) RasterError!Raster {
    var c = at + png_sig.len;
    var r = Raster{ .format = .png, .at = at, .len = 0, .width = 0, .height = 0, .bit_depth = 0, .color = 0, .parts = 0 };
    while (true) {
        if (end - c < 12) return error.Malformed;
        const n: usize = std.mem.readInt(u32, stream[c..][0..4], .big);
        if (n > end - c - 12) return error.Malformed;
        const kind = stream[c + 4 ..][0..4];
        const crc = std.mem.readInt(u32, stream[c + 8 + n ..][0..4], .big);
        if (std.hash.Crc32.hash(stream[c + 4 .. c + 8 + n]) != crc) return error.Malformed;
        if (r.parts == 0) {
            if (!std.mem.eql(u8, kind, "IHDR") or n != 13) return error.Malformed;
            r.width = std.mem.readInt(u32, stream[c + 8 ..][0..4], .big);
            r.height = std.mem.readInt(u32, stream[c + 12 ..][0..4], .big);
            r.bit_depth = stream[c + 16];
            r.color = stream[c + 17];
            if (r.width == 0 or r.height == 0) return error.Malformed;
            if (@as(u64, r.width) * r.height > lim.max_image_pixels) return error.Limit;
        }
        r.parts += 1;
        if (r.parts > lim.max_png_chunks) return error.Limit;
        c += 12 + n;
        if (c - at > lim.max_image_bytes) return error.Limit;
        if (std.mem.eql(u8, kind, "IEND")) break;
    }
    r.len = c - at;
    return r;
}

/// A JPEG from SOI to EOI. Segments with a length word are skipped by it. After each SOS the
/// entropy-coded data runs to the next marker other than a stuffed 0xFF00 or RST0 to RST7.
fn jpeg(stream: []const u8, at: usize, end: usize, lim: Limits) RasterError!Raster {
    var r = Raster{ .format = .jpeg, .at = at, .len = 0, .width = 0, .height = 0, .bit_depth = 0, .color = 0, .parts = 0 };
    var c = at + 2;
    while (true) {
        if (c - at > lim.max_image_bytes) return error.Limit;
        if (end - c < 2 or stream[c] != 0xff) return error.Malformed;
        const m = stream[c + 1];
        if (m == 0xff) {
            c += 1;
            continue;
        }
        r.parts += 1;
        if (r.parts > lim.max_png_chunks) return error.Limit;
        if (m == 0xd9) {
            c += 2;
            break;
        }
        if (m == 0x01 or (m >= 0xd0 and m <= 0xd7)) {
            c += 2;
            continue;
        }
        if (end - c < 4) return error.Malformed;
        const n: usize = std.mem.readInt(u16, stream[c + 2 ..][0..2], .big);
        if (n < 2 or n > end - c - 2) return error.Malformed;
        // SOF0 to SOF15 except DHT (C4), JPG (C8) and DAC (CC).
        if (m >= 0xc0 and m <= 0xcf and m != 0xc4 and m != 0xc8 and m != 0xcc) {
            if (n < 8) return error.Malformed;
            r.bit_depth = stream[c + 4];
            r.height = std.mem.readInt(u16, stream[c + 5 ..][0..2], .big);
            r.width = std.mem.readInt(u16, stream[c + 7 ..][0..2], .big);
            r.color = stream[c + 9];
            if (r.width == 0 or r.height == 0) return error.Malformed;
            if (@as(u64, r.width) * r.height > lim.max_image_pixels) return error.Limit;
        }
        c += 2 + n;
        if (m == 0xda) {
            while (true) {
                if (end - c < 2) return error.Malformed;
                if (stream[c] == 0xff) {
                    const b = stream[c + 1];
                    if (b != 0x00 and !(b >= 0xd0 and b <= 0xd7)) break;
                }
                c += 1;
            }
        }
    }
    if (r.width == 0) return error.Malformed;
    r.len = c - at;
    return r;
}

// ---- Tests ----

const testing = std.testing;

const Builder = struct {
    buf: [4096]u8 = @splat(0),
    len: usize = 0,

    fn node(b: *Builder, td: u8, size: usize, owner: u64) usize {
        const o = b.len;
        @memset(b.buf[o .. o + size], 0);
        std.mem.writeInt(u32, b.buf[o..][0..4], @intCast(size), .little);
        b.buf[o + type_at] = td;
        std.mem.writeInt(u16, b.buf[o + ref_at ..][0..2], 7, .little);
        std.mem.writeInt(u64, b.buf[o + owner_at ..][0..8], owner, .little);
        b.len += size;
        return o;
    }

    fn f(b: *Builder, at: usize, v: f64) void {
        std.mem.writeInt(u64, b.buf[at..][0..8], @bitCast(v), .little);
    }

    fn s(b: *Builder) []const u8 {
        return b.buf[0..b.len];
    }
};

test "td9: (x, y, z) at +102 with an asymmetric point" {
    var b = Builder{};
    const o = b.node(locus_type, locus_size, 1);
    b.f(o + 102, 7907.7);
    b.f(o + 110, 12297.5);
    b.f(o + 118, 2650);
    const r = decodeAt(b.s(), o, .{});
    try testing.expectEqual([3]f64{ 7907.7, 12297.5, 2650 }, r.point.xyz);
    try testing.expectEqual(@as(u16, 7), r.point.id.ref);
}

test "td9: plane frame, nonfinite, truncated and size controls" {
    var b = Builder{};
    const o = b.node(locus_type, locus_size, 1);
    b.buf[o + frame_flag_at] = 0x80;
    try testing.expectEqual(Category.plane_frame, decodeAt(b.s(), o, .{}).refused.category);
    b.buf[o + frame_flag_at] = 0xff;
    try testing.expect(decodeAt(b.s(), o, .{}) == .point);
    b.f(o + 110, std.math.nan(f64));
    try testing.expectEqual(Category.nonfinite, decodeAt(b.s(), o, .{}).refused.category);
    try testing.expectEqual(Category.truncated, decodeAt(b.s()[0 .. b.len - 1], o, .{}).refused.category);
    var c = Builder{};
    const p = c.node(locus_type, 120, 1);
    try testing.expectEqual(Category.truncated, decodeAt(c.s(), p, .{}).refused.category);
    var e = Builder{};
    const q = e.node(locus_type, 134, 1);
    try testing.expectEqual(Category.size_mismatch, decodeAt(e.s(), q, .{}).refused.category);
}

fn rbox(b: *Builder, x0: f64, y0: f64, l1: f64, l2: f64, dy: f64, dx: f64) usize {
    const o = b.node(rbox_type, rbox_size, 1);
    b.f(o + 104, y0 + l2);
    b.f(o + 112, x0);
    b.f(o + 120, y0);
    b.f(o + 128, x0 + l1);
    b.f(o + 140, y0);
    b.f(o + 148, x0);
    b.f(o + 156, 0);
    b.f(o + 164, 1);
    b.f(o + 172, l1);
    b.f(o + 180, l2);
    b.f(o + 188, dy);
    b.f(o + 196, dx);
    return o;
}

// A SPLINE of a reference DXF written by Vectorworks. The source node is a td13 of the same
// document.
// The fields below are its census values.
const f96_net = [18][2]f64{
    .{ 0.7364233388968521, -0.0894289347574049 }, .{ 0.7743828078245945, -0.0894289347574049 },
    .{ 0.8401305366357764, -0.110857564136176 },  .{ 0.8780900055635187, -0.1479730389567705 },
    .{ 0.8780900055635187, -0.3293471354918142 }, .{ 0.8780900055635187, -0.5107212320268579 },
    .{ 0.8401305366357764, -0.5478367068474526 }, .{ 0.7743828078245945, -0.5692653362262236 },
    .{ 0.4530900055635189, -0.5692653362262236 }, .{ 0.131797203302443, -0.5692653362262236 },
    .{ 0.0660494744912612, -0.5478367068474526 }, .{ 0.0280900055635188, -0.510721232026858 },
    .{ 0.0280900055635187, -0.3293471354918143 }, .{ 0.0280900055635187, -0.1479730389567706 },
    .{ 0.066049474491261, -0.110857564136176 },   .{ 0.1317972033024429, -0.0894289347574049 },
    .{ 0.4436001383315831, -0.0894289347574049 }, .{ 0.7364233388968521, -0.0894289347574049 },
};
const f96_knots = [21]f64{ 0, 0, 0, 0.0132956069738943, 0.0265912139477886, 0.0398868209216829, 0.2516619508717397, 0.2649575578456339, 0.278253164819528, 0.291548771793422, 0.5033239017434747, 0.5166195087173688, 0.5299151156912629, 0.543210722665157, 0.7549858526152111, 0.7682814595891053, 0.7815770665629995, 0.7948726735368936, 1, 1, 1 };

test "td13: the native construction reproduces a reference DXF's SPLINE" {
    var b = Builder{};
    const o = rbox(&b, 28.09000556351873, -569.2653362262236, 850, 479.8364014688186, 159.94546715627317, 283.3333333333333);
    const r = decodeAt(b.s(), o, .{}).rounded_rect;
    try testing.expectApproxEqAbs(283.3333333333333 / 2.0, r.rx, 1e-12);
    try testing.expectApproxEqAbs(159.94546715627317 / 2.0, r.ry, 1e-12);
    const net = r.nativeNet();
    for (net, f96_net) |p, q| {
        try testing.expectApproxEqAbs(q[0], p[0] * 0.001, 1e-15);
        try testing.expectApproxEqAbs(q[1], p[1] * 0.001, 1e-15);
    }
    // The three native SPLINEs differ from each other by up to 1.1e-15 in a knot.
    for (native_knots, f96_knots) |k, q| try testing.expectApproxEqAbs(q, k, 5e-15);
}

test "td13: swapping the diameters moves the native net off the reference SPLINE" {
    var b = Builder{};
    const o = rbox(&b, 28.09000556351873, -569.2653362262236, 850, 479.8364014688186, 283.3333333333333, 159.94546715627317);
    const r = decodeAt(b.s(), o, .{}).rounded_rect;
    const net = r.nativeNet();
    var worst: f64 = 0;
    for (net, f96_net) |p, q| worst = @max(worst, @abs(q[0] - p[0] * 0.001), @abs(q[1] - p[1] * 0.001));
    try testing.expect(worst > 1e-2);
}

test "td13: refusal controls" {
    const cases = [_]struct { dy: f64, dx: f64, cat: Category }{
        .{ .dy = 20, .dx = 0, .cat = .box_corner_unverified },
        .{ .dy = 40, .dx = 30, .cat = .box_corner_unverified },
        .{ .dy = 41, .dx = 30, .cat = .box_diameter_range },
        .{ .dy = 20, .dx = -1, .cat = .box_diameter_range },
        .{ .dy = 20, .dx = 101, .cat = .box_diameter_range },
    };
    for (cases) |c| {
        var b = Builder{};
        const o = rbox(&b, -50, -20, 100, 40, c.dy, c.dx);
        try testing.expectEqual(c.cat, decodeAt(b.s(), o, .{}).refused.category);
    }
    var b = Builder{};
    const o = rbox(&b, -50, -20, 100, 40, 10, 30);
    try testing.expect(decodeAt(b.s(), o, .{}) == .rounded_rect);
    b.f(o + 156, 0.5);
    try testing.expectEqual(Category.box_rotated, decodeAt(b.s(), o, .{}).refused.category);
    b.f(o + 156, 0);
    b.f(o + 104, 21);
    try testing.expectEqual(Category.box_rect_mismatch, decodeAt(b.s(), o, .{}).refused.category);
    b.f(o + 104, 20);
    b.f(o + 172, -100);
    try testing.expectEqual(Category.box_side, decodeAt(b.s(), o, .{}).refused.category);
    b.f(o + 172, 100);
    b.buf[o + frame_flag_at] = 0x80;
    try testing.expectEqual(Category.plane_frame, decodeAt(b.s(), o, .{}).refused.category);
    b.buf[o + frame_flag_at] = 0;
    try testing.expectEqual(Category.truncated, decodeAt(b.s()[0 .. b.len - 8], o, .{}).refused.category);
}

/// A td95 followed by a td76 with the td95's owner and a td114 with the td95 address 0xA.
/// The wire is a box of half sizes (1, 2, 3) in local coordinates.
fn solidFixture(b: *Builder, rot: [9]f64, origin: [3]f64, wmin: [3]f64, wmax: [3]f64) usize {
    return solidFixtureSized(b, solid_size, rot, origin, wmin, wmax);
}

fn solidFixtureSized(b: *Builder, td95_size: usize, rot: [9]f64, origin: [3]f64, wmin: [3]f64, wmax: [3]f64) usize {
    const o = b.node(solid_type, td95_size, 5);
    for (rot, 0..) |x, i| b.f(o + solid_rot_at + 8 * i, x);
    for (0..3) |c| {
        b.f(o + solid_origin_at + 8 * c, origin[c]);
        b.f(o + solid_min_at + 8 * c, wmin[c]);
        b.f(o + solid_max_at + 8 * c, wmax[c]);
    }
    _ = b.node(76, 84, 5);
    const pts = [_][3]f64{ .{ -1, -2, -3 }, .{ 1, 2, 3 }, .{ 1, -2, 0 } };
    const xt_len = 16;
    const size = csg_head + 24 * pts.len + 6 + xt_len + 6;
    const ro = b.node(cache_type, size, 0xA);
    @memset(b.buf[ro + 90 .. ro + 96 + 6 * 15], 0xff);
    const sec0 = csg_head;
    const sec13 = sec0 + 24 * pts.len;
    const sec19 = sec13 + 6;
    std.mem.writeInt(u16, b.buf[ro + 90 ..][0..2], 1, .little);
    std.mem.writeInt(u32, b.buf[ro + 92 ..][0..4], @intCast(size - 6 - 96), .little);
    const ent = [_][2]u32{ .{ 0, sec0 }, .{ 13, sec13 }, .{ 19, sec19 } };
    for (ent, 1..) |e, i| {
        std.mem.writeInt(u16, b.buf[ro + 90 + 6 * i ..][0..2], @intCast(e[0]), .little);
        std.mem.writeInt(u32, b.buf[ro + 92 + 6 * i ..][0..4], e[1] - 96, .little);
    }
    for (pts, 0..) |p, i| for (0..3) |c| b.f(ro + sec0 + 24 * i + 8 * c, p[c]);
    return o;
}

// A td95 of the corpus stores this rotation and origin.
const cy_rot = [9]f64{ 0, 0, 1, -1, 0, 0, 0, -1, 0 };

test "td95: the result td114 by owner and the Rᵀp + o frame" {
    var b = Builder{};
    const org = [3]f64{ 10, 20, 30 };
    // Rᵀ(x, y, z) = (-y, -z, x).
    const o = solidFixture(&b, cy_rot, org, .{ 8, 17, 29 }, .{ 12, 23, 31 });
    const r = decodeAt(b.s(), o, .{});
    try testing.expect(r == .solid);
    try testing.expectEqual(@as(usize, 3), r.solid.wire_points);
    try testing.expectEqual(o + solid_size + 84, r.solid.cache_offset);
    try testing.expect(r.solid.frame_dev < 1e-12);
    try testing.expectEqual([3]f64{ 8, 17, 29 }, r.solid.toWorld(.{ -1, 2, 3 }));
}

test "td95: the R·p + o reading fails the frame check" {
    var b = Builder{};
    // R(x, y, z) = (z, -x, -y) gives x in [-3, 3], y in [-1, 1], z in [-2, 2].
    const o = solidFixture(&b, cy_rot, .{ 10, 20, 30 }, .{ 7, 19, 28 }, .{ 13, 21, 32 });
    try testing.expectEqual(Category.solid_frame_mismatch, decodeAt(b.s(), o, .{}).refused.category);
}

test "td95: rotation, result, section and limit controls" {
    {
        var b = Builder{};
        const o = solidFixture(&b, .{ 1, 0, 0, 0, 1, 0, 0, 0, -1 }, .{ 0, 0, 0 }, .{ -1, -2, -3 }, .{ 1, 2, 3 });
        try testing.expectEqual(Category.solid_rotation, decodeAt(b.s(), o, .{}).refused.category);
    }
    {
        var b = Builder{};
        const o = solidFixture(&b, .{ 1, 0, 0, 0, 1, 0, 0, 0, 1 }, .{ 0, 0, 0 }, .{ -1, -2, -3 }, .{ 1, 2, 3 });
        try testing.expect(decodeAt(b.s(), o, .{}) == .solid);
        try testing.expectEqual(Category.solid_limit, decodeAt(b.s(), o, .{ .limits = .{ .max_wire_points = 2 } }).refused.category);
        try testing.expectEqual(Category.solid_no_result, decodeAt(b.s(), o, .{ .limits = .{ .max_solid_scan = 1 } }).refused.category);
        try testing.expectEqual(Category.solid_no_result, decodeAt(b.s()[0 .. o + solid_size + 84], o, .{}).refused.category);
        const ro = o + solid_size + 84;
        // Section 13 moved off a point boundary.
        std.mem.writeInt(u32, b.buf[ro + 92 + 12 ..][0..4], csg_head + 24 * 3 - 8 - 96, .little);
        try testing.expectEqual(Category.solid_sections, decodeAt(b.s(), o, .{}).refused.category);
        std.mem.writeInt(u32, b.buf[ro + 92 + 12 ..][0..4], csg_head + 24 * 3 - 96, .little);
        // Section 14 in place of 13, as on a body with no edge.
        std.mem.writeInt(u16, b.buf[ro + 90 + 12 ..][0..2], 14, .little);
        try testing.expectEqual(@as(usize, 3), decodeAt(b.s(), o, .{}).solid.wire_points);
        std.mem.writeInt(u16, b.buf[ro + 90 + 12 ..][0..2], 13, .little);
        // Entry 0 off the trailer.
        std.mem.writeInt(u32, b.buf[ro + 92 ..][0..4], 0, .little);
        try testing.expectEqual(Category.solid_sections, decodeAt(b.s(), o, .{}).refused.category);
        std.mem.writeInt(u32, b.buf[ro + 92 ..][0..4], @intCast(b.len - ro - 6 - 96), .little);
        b.buf[ro + type_at] = 85;
        try testing.expectEqual(Category.solid_no_result, decodeAt(b.s(), o, .{}).refused.category);
    }
}

/// A td85 whose cached mesh is one triangle at `v`. Returns its offset.
fn meshFixture(b: *Builder, v: [3][3]f64) usize {
    const o = b.node(85, 156 + 24 * 3 + 4 * 3 + 8, 0xA);
    std.mem.writeInt(u32, b.buf[o + 140 ..][0..4], 3, .little);
    std.mem.writeInt(u32, b.buf[o + 144 ..][0..4], 3, .little);
    std.mem.writeInt(u32, b.buf[o + 148 ..][0..4], 1, .little);
    for (v, 0..) |p, i| for (0..3) |c| b.f(o + 156 + 24 * i + 8 * c, p[c]);
    for (0..3) |i| std.mem.writeInt(u32, b.buf[o + 228 + 4 * i ..][0..4], @intCast(i + 1), .little);
    std.mem.writeInt(u32, b.buf[o + 240 ..][0..4], 3, .little);
    return o;
}

test "td95: a wire extent off the world box passes when the placed wire lies on the td85 mesh" {
    // The placed wire points of `solidFixture` under cy_rot and (10, 20, 30).
    const tri = [3][3]f64{ .{ 12, 23, 29 }, .{ 8, 17, 31 }, .{ 12, 20, 31 } };
    // A box 0.02 mm wider than the wire, as the mesh of a curved body makes it.
    const wmin = [3]f64{ 7.98, 17, 29 };
    const wmax = [3]f64{ 12, 23, 31.02 };
    for ([_]usize{ solid_size, solid_short_size }) |size| {
        var b = Builder{};
        const o = solidFixtureSized(&b, size, cy_rot, .{ 10, 20, 30 }, wmin, wmax);
        const m = meshFixture(&b, tri);
        try testing.expectEqual(Category.solid_frame_mismatch, decodeAt(b.s(), o, .{}).refused.category);
        const r = decodeAt(b.s(), o, .{ .mesh = m });
        try testing.expect(r == .solid);
        try testing.expectEqual(o + size + 84, r.solid.cache_offset);
        try testing.expect(r.solid.mesh_dev.? < 1e-12);
        try testing.expectEqual(Category.solid_frame_mismatch, decodeAt(b.s(), o, .{ .mesh = m, .limits = .{ .max_mesh_pairs = 2 } }).refused.category);
        // The mesh moved 0.1 mm along its normal (-6, 8, 12) lies more than 1% of the 6 mm box
        // side off the wire.
        var off = tri;
        const n = [3]f64{ -6, 8, 12 };
        for (&off) |*p| for (p, n) |*x, d| {
            x.* += 0.1 * d / @sqrt(244.0);
        };
        var b2 = Builder{};
        const o2 = solidFixtureSized(&b2, size, cy_rot, .{ 10, 20, 30 }, wmin, wmax);
        const m2 = meshFixture(&b2, off);
        try testing.expectEqual(Category.solid_frame_mismatch, decodeAt(b2.s(), o2, .{ .mesh = m2 }).refused.category);
    }
}

test "td95: triangleDistance in each Ericson region" {
    const t = [3][3]f64{ .{ 0, 0, 0 }, .{ 4, 0, 0 }, .{ 0, 4, 0 } };
    const cases = [_]struct { p: [3]f64, d: f64 }{
        .{ .p = .{ -1, -1, 3 }, .d = @sqrt(11.0) },
        .{ .p = .{ 5, -1, 3 }, .d = @sqrt(11.0) },
        .{ .p = .{ -1, 5, 3 }, .d = @sqrt(11.0) },
        .{ .p = .{ 2, -1, 3 }, .d = @sqrt(10.0) },
        .{ .p = .{ -1, 2, 3 }, .d = @sqrt(10.0) },
        .{ .p = .{ 3, 3, 3 }, .d = @sqrt(11.0) },
        .{ .p = .{ 1, 2, 3 }, .d = 3 },
    };
    for (cases) |c| try testing.expectApproxEqAbs(c.d, triangleDistance(c.p, t), 1e-12);
}

test "td95: a transposed rotation refuses against the td85 mesh, at either td95 size" {
    const tri = [3][3]f64{ .{ 12, 23, 29 }, .{ 8, 17, 31 }, .{ 12, 20, 31 } };
    const transposed = [9]f64{ 0, -1, 0, 0, 0, -1, 1, 0, 0 };
    for ([_]usize{ solid_size, solid_short_size }) |size| {
        var b = Builder{};
        const o = solidFixtureSized(&b, size, transposed, .{ 10, 20, 30 }, .{ 7.98, 17, 29 }, .{ 12, 23, 31.02 });
        const m = meshFixture(&b, tri);
        try testing.expectEqual(Category.solid_frame_mismatch, decodeAt(b.s(), o, .{ .mesh = m }).refused.category);
    }
    var b = Builder{};
    const o = solidFixtureSized(&b, solid_short_size - 8, cy_rot, .{ 10, 20, 30 }, .{ 8, 17, 29 }, .{ 12, 23, 31 });
    try testing.expectEqual(Category.truncated, decodeAt(b.s(), o, .{}).refused.category);
}

fn pngChunk(out: []u8, kind: *const [4]u8, data: []const u8) usize {
    std.mem.writeInt(u32, out[0..4], @intCast(data.len), .big);
    @memcpy(out[4..8], kind);
    @memcpy(out[8 .. 8 + data.len], data);
    std.mem.writeInt(u32, out[8 + data.len ..][0..4], std.hash.Crc32.hash(out[4 .. 8 + data.len]), .big);
    return 12 + data.len;
}

/// The size of a `paintTestNode`.
pub const paint_test_size = 900 + 8 + 25 + 12 + 12 + 4;

/// Test fixture for other modules: write over `node`, a zeroed td14 of `paint_test_size`
/// bytes, the placement of the annotation.bitmap.asym td14 at 174989 and a `w` x `h` PNG,
/// so that `decodeAt` gives an image.
pub fn paintTestNode(node: []u8, w: u32, h: u32) void {
    const put = struct {
        fn f(b: []u8, at: usize, v: f64) void {
            std.mem.writeInt(u64, b[at..][0..8], @bitCast(v), .little);
        }
    }.f;
    put(node, 104, 140.73732193732195);
    put(node, 112, -191.1059829059829);
    put(node, 120, -159.12378917378913);
    put(node, 128, 214.58846153846156);
    put(node, 140, 1);
    put(node, 172, 1);
    put(node, 204, 1);
    put(node, 212, -191.1059829059829);
    put(node, 220, 140.73732193732195);
    put(node, 236, 405.69444444444446);
    put(node, 244, 299.8611111111111);
    const p = 888;
    @memcpy(node[p..][0..8], png_sig);
    var ihdr: [13]u8 = @splat(0);
    std.mem.writeInt(u32, ihdr[0..4], w, .big);
    std.mem.writeInt(u32, ihdr[4..8], h, .big);
    ihdr[8] = 8;
    ihdr[9] = 3;
    var c: usize = p + 8;
    c += pngChunk(node[c..], "IHDR", &ihdr);
    c += pngChunk(node[c..], "IDAT", "");
    _ = pngChunk(node[c..], "IEND", "");
}

test "paintTestNode decodes as the image of paintFixture" {
    var buf: [paint_test_size + 64]u8 = @splat(0);
    std.mem.writeInt(u32, buf[0..4], paint_test_size, .little);
    buf[type_at] = paint_type;
    paintTestNode(buf[0..paint_test_size], 23, 17);
    const m = decodeAt(&buf, 0, .{}).image;
    try testing.expectEqual(@as(u32, 23), m.raster.width);
    try testing.expectEqual(@as(usize, 888), m.raster.at);
}

fn paintFixture(b: *Builder, w: u32, h: u32) struct { off: usize, png: usize, len: usize } {
    const size = 900 + 8 + 25 + 12 + 12 + 4;
    const o = b.node(paint_type, size, 1);
    const p = o + 888;
    @memcpy(b.buf[p..][0..8], png_sig);
    var ihdr: [13]u8 = @splat(0);
    std.mem.writeInt(u32, ihdr[0..4], w, .big);
    std.mem.writeInt(u32, ihdr[4..8], h, .big);
    ihdr[8] = 8;
    ihdr[9] = 3;
    var c = p + 8;
    c += pngChunk(b.buf[c..], "IHDR", &ihdr);
    c += pngChunk(b.buf[c..], "IDAT", "");
    c += pngChunk(b.buf[c..], "IEND", "");
    return .{ .off = o, .png = p, .len = c - p };
}

test "paintRaster reads the raster of a td119 image fill as of a td14" {
    var b = Builder{};
    const fx = paintFixture(&b, 23, 17);
    b.buf[fx.off + 25] = image_fill_type;
    const r = try paintRaster(b.s(), fx.off, .{});
    try testing.expectEqual(fx.png, r.at);
    try testing.expectEqual(@as(u32, 23), r.width);
    b.buf[fx.off + 25] = 120;
    try testing.expectError(error.NoRaster, paintRaster(b.s(), fx.off, .{}));
}

test "td14: PNG found, validated and refused for orientation" {
    var b = Builder{};
    const fx = paintFixture(&b, 2339, 1654);
    const r = try paintRaster(b.s(), fx.off, .{});
    try testing.expectEqual(RasterFormat.png, r.format);
    try testing.expectEqual(fx.png, r.at);
    try testing.expectEqual(fx.len, r.len);
    try testing.expectEqual(@as(u32, 2339), r.width);
    try testing.expectEqual(@as(u32, 1654), r.height);
    try testing.expectEqual(@as(usize, 3), r.parts);
    try testing.expectEqual(Category.image_orientation_unverified, decodeAt(b.s(), fx.off, .{}).refused.category);
    try testing.expectError(error.Limit, paintRaster(b.s(), fx.off, .{ .max_image_pixels = 1000 }));
    try testing.expectError(error.Limit, paintRaster(b.s(), fx.off, .{ .max_png_chunks = 2 }));
    try testing.expectError(error.Limit, paintRaster(b.s(), fx.off, .{ .max_image_bytes = 40 }));
    try testing.expectError(error.NoRaster, paintRaster(b.s(), fx.off, .{ .max_png_search = 100 }));
    b.buf[fx.png + 8 + 12] ^= 1;
    try testing.expectError(error.Malformed, paintRaster(b.s(), fx.off, .{}));
    b.buf[fx.png + 8 + 12] ^= 1;
    // IEND cut off by a shorter node.
    std.mem.writeInt(u32, b.buf[fx.off..][0..4], @intCast(fx.png - fx.off + fx.len - 4), .little);
    try testing.expectError(error.Malformed, paintRaster(b.s(), fx.off, .{}));
}

test "td14: a rotation about z decodes, a crop decodes as cropped, and a mirror, a tilt, a rect outside the box and a plane frame refuse" {
    var b = Builder{};
    const fx = paintFixture(&b, 23, 17);
    const o = fx.off;
    // annotation.bitmap.asym td14 at 174989.
    b.f(o + 104, 140.73732193732195);
    b.f(o + 112, -191.1059829059829);
    b.f(o + 120, -159.12378917378913);
    b.f(o + 128, 214.58846153846156);
    b.f(o + 140, 1);
    b.f(o + 172, 1);
    b.f(o + 204, 1);
    b.f(o + 212, -191.1059829059829);
    b.f(o + 220, 140.73732193732195);
    b.f(o + 236, 405.69444444444446);
    b.f(o + 244, 299.8611111111111);
    const m = decodeAt(b.s(), o, .{}).image;
    try testing.expectEqual(@as(u32, 23), m.raster.width);
    try testing.expectEqual(@as(u32, 17), m.raster.height);
    try testing.expectEqual(fx.png, m.raster.at);
    try testing.expectEqual(@as(f64, -159.12378917378913), m.place.toWorld(0, -m.place.height)[1]);
    b.f(o + 140, -1);
    try testing.expectEqual(Category.image_orientation_unverified, decodeAt(b.s(), o, .{}).refused.category);
    b.f(o + 140, 1);
    b.f(o + 204, 0.5);
    try testing.expectEqual(Category.image_orientation_unverified, decodeAt(b.s(), o, .{}).refused.category);
    b.f(o + 204, 1);
    try testing.expect(!m.cropped);
    b.f(o + 112, -181.1059829059829);
    try testing.expect(decodeAt(b.s(), o, .{}).image.cropped);
    b.f(o + 112, -201.1059829059829);
    try testing.expectEqual(Category.image_cropped, decodeAt(b.s(), o, .{}).refused.category);
    b.f(o + 112, -191.1059829059829);
    b.buf[o + frame_flag_at] = 0x80;
    try testing.expectEqual(Category.plane_frame, decodeAt(b.s(), o, .{}).refused.category);
    b.buf[o + frame_flag_at] = 0;
    try testing.expect(decodeAt(b.s(), o, .{}) == .image);
}

test "td14: an image in a plane frame is placed in the frame and projected to the plan, as Vectorworks writes it" {
    var b = Builder{};
    // A plane table of 5 frames: frame 0 the identity 100 mm down, frame 4 a vertical plane,
    // frame 2 all zero (not orthonormal), as in one plan.
    const t = b.node(76, 130 + 96 * 5, 1);
    std.mem.writeInt(u32, b.buf[t + 120 ..][0..4], 5, .little);
    for ([_]f64{ 1, 0, 0, 0, 1, 0, 0, 0, 1, 3.637978807091713e-12, 0, -100 }, 0..) |v, j| b.f(t + 130 + 8 * j, v);
    for ([_]f64{ 0, 0, 1, 0, 1, 0, -1, 0, 0, -14696.166297264315, -29312.288008102867, -8024.038734444002 }, 0..) |v, j| b.f(t + 130 + 96 * 4 + 8 * j, v);
    const fx = paintFixture(&b, 2339, 1653);
    const o = fx.off;
    b.buf[o + frame_flag_at] = 0x80;
    std.mem.writeInt(u16, b.buf[o + frame_index_at ..][0..2], 4, .little);
    // The td14 of that plan in frame 4. Its own matrix is a mirror.
    for ([_]f64{ 12815.656213957005, -14696.166297264315, -45964.53903274519, -14696.166297264315 }, 0..) |v, j| b.f(o + 104 + 8 * j, v);
    b.f(o + 148, 1);
    b.f(o + 164, 1);
    b.f(o + 204, 1);
    b.f(o + 212, 30652.934961126026);
    b.f(o + 220, -16652.251024642323);
    b.f(o + 236, 58780.1952467022);
    b.f(o + 244, 41540.68522565145);
    try testing.expectEqual(Category.plane_frame, decodeAt(b.s(), o, .{}).refused.category);
    const tol = 1e-9;
    // The Vectorworks IMAGE: insertion (-1469.616629726432, -4596.453903274519) at k 0.1, the
    // row vector along +y and a zero column vector.
    const m = decodeAt(b.s(), o, .{ .plane_table = t }).image;
    const ins = m.place.toWorld(0, -m.place.height);
    try testing.expectApproxEqAbs(@as(f64, -14696.16629726432), ins[0], tol * 1e4);
    try testing.expectApproxEqAbs(@as(f64, -45964.53903274519), ins[1], tol * 1e4);
    try testing.expectEqualSlices(f64, &.{ 0, 1 }, m.place.rot[0..2]);
    try testing.expectEqualSlices(f64, &.{ 0, 0 }, m.place.rot[3..5]);
    try testing.expect(!m.cropped);
    // Frame 0 holds a mirror in the plan: refused. The plan scan in frame 0 decodes.
    std.mem.writeInt(u16, b.buf[o + frame_index_at ..][0..2], 0, .little);
    try testing.expectEqual(Category.image_orientation_unverified, decodeAt(b.s(), o, .{ .plane_table = t }).refused.category);
    for ([_]f64{ 22033.35171907574, -17528.649925915, -25965.55672415987, 16413.2887509177 }, 0..) |v, j| b.f(o + 104 + 8 * j, v);
    b.f(o + 164, -1);
    b.f(o + 212, -17528.649925915004);
    b.f(o + 220, -25965.55672415987);
    b.f(o + 236, 47998.90844323561);
    b.f(o + 244, 33941.9386768327);
    const m0 = decodeAt(b.s(), o, .{ .plane_table = t }).image;
    // The Vectorworks IMAGE: insertion (1641.32887509177, -2596.555672415987) at k 0.1.
    const ins0 = m0.place.toWorld(0, -m0.place.height);
    try testing.expectApproxEqAbs(@as(f64, 16413.2887509177), ins0[0], tol * 1e4);
    try testing.expectApproxEqAbs(@as(f64, -25965.55672415987), ins0[1], tol * 1e4);
    try testing.expectEqualSlices(f64, &.{ 0, 1, 0, -1, 0 }, m0.place.rot[0..5]);
    try testing.expect(!m0.cropped);
    // A frame that is not orthonormal and an index past the table refuse.
    std.mem.writeInt(u16, b.buf[o + frame_index_at ..][0..2], 2, .little);
    try testing.expectEqual(Category.plane_frame, decodeAt(b.s(), o, .{ .plane_table = t }).refused.category);
    std.mem.writeInt(u16, b.buf[o + frame_index_at ..][0..2], 5, .little);
    try testing.expectEqual(Category.plane_frame, decodeAt(b.s(), o, .{ .plane_table = t }).refused.category);
}

test "td14: placement Rᵀ(u, v) + o spans the header rect of a plan scan" {
    var b = Builder{};
    const o = b.node(paint_type, 260, 1);
    // A td14 of a plan scan in the corpus.
    b.f(o + 104, 22033.35171907574);
    b.f(o + 112, -17528.649925915);
    b.f(o + 120, -25965.55672415987);
    b.f(o + 128, 16413.2887509177);
    b.f(o + 148, 1);
    b.f(o + 164, -1);
    b.f(o + 204, 1);
    b.f(o + 212, -17528.649925915004);
    b.f(o + 220, -25965.55672415987);
    b.f(o + 236, 47998.90844323561);
    b.f(o + 244, 33941.9386768327);
    const p = paintPlacement(b.s(), o).?;
    try testing.expect(p.rect_dev < 1e-6);
    // R(u, v) instead: x = v + ox runs left of the rect.
    b.f(o + 148, -1);
    b.f(o + 164, 1);
    try testing.expect(paintPlacement(b.s(), o).?.rect_dev > 1e4);
    b.f(o + 244, std.math.inf(f64));
    try testing.expect(paintPlacement(b.s(), o) == null);
    try testing.expect(paintPlacement(b.s()[0 .. o + 200], o) == null);
}

test "td14: header rect inside the placed box of a cropped reference image" {
    var b = Builder{};
    const o = b.node(paint_type, 260, 1);
    // A td14 that holds a cropped reference image in the corpus.
    b.f(o + 104, 182.49676099474607);
    b.f(o + 112, 199.5745274406404);
    b.f(o + 120, -5.684341886080802e-14);
    b.f(o + 128, 420.49999999999983);
    b.f(o + 140, 1);
    b.f(o + 172, 1);
    b.f(o + 204, 1);
    b.f(o + 212, 78.34666840636646);
    b.f(o + 220, 182.49676099474613);
    b.f(o + 236, 513.5913824057453);
    b.f(o + 244, 382.88536130270256);
    const p = paintPlacement(b.s(), o).?;
    try testing.expect(p.rect_inside);
    try testing.expect(p.rect_dev > 200 and p.rect_dev < 201);
    // The building reference's td14 at 1553845 has a rect of the box size moved by (-210.5, 148.5).
    b.f(o + 112, 199.5745274406404 - 300);
    try testing.expect(!paintPlacement(b.s(), o).?.rect_inside);
}

test "td14: JPEG walked to EOI with stuffed and restart bytes in the scan" {
    var b = Builder{};
    const o = b.node(paint_type, 520, 1);
    const seg = [_]u8{
        0xff, 0xd8, // SOI
        0xff, 0xe0, 0x00, 0x04, 0x4a, 0x46, // APP0
        0xff, 0xc0, 0x00, 0x0b, 0x08, 0x02, 0x3b, 0x01, 0x90, 0x01, 0x01, 0x11, 0x00, // SOF0 400 × 571
        0xff, 0xda, 0x00, 0x08, 0x01, 0x01, 0x00, 0x00, 0x3f, 0x00, // SOS
        0x12, 0xff, 0x00, 0x34, 0xff, 0xd3, 0x56, // scan data
        0xff, 0xd9, // EOI
    };
    @memcpy(b.buf[o + 400 ..][0..seg.len], &seg);
    const r = try paintRaster(b.s(), o, .{});
    try testing.expectEqual(RasterFormat.jpeg, r.format);
    try testing.expectEqual(o + 400, r.at);
    try testing.expectEqual(seg.len, r.len);
    try testing.expectEqual(@as(u32, 400), r.width);
    try testing.expectEqual(@as(u32, 571), r.height);
    try testing.expectEqual(@as(u8, 1), r.color);
    try testing.expectError(error.Limit, paintRaster(b.s(), o, .{ .max_image_pixels = 1000 }));
    // EOI removed: the scan runs to the node end.
    b.buf[o + 400 + seg.len - 1] = 0;
    try testing.expectError(error.Malformed, paintRaster(b.s(), o, .{}));
    b.buf[o + 400 + seg.len - 1] = 0xd9;
    // SOF length past the node.
    b.buf[o + 400 + 10] = 0xff;
    try testing.expectError(error.Malformed, paintRaster(b.s(), o, .{}));
}

test "other types: specific refusals" {
    const cases = [_]struct { td: u8, size: usize, cat: Category }{
        .{ .td = light_type, .size = light_size, .cat = .light_semantics_unverified },
        .{ .td = dim_type, .size = 848, .cat = .dimension_deferred },
        .{ .td = viewport_type, .size = 200, .cat = .view_selector_deferred },
        .{ .td = 3, .size = 188, .cat = .not_handled },
    };
    for (cases) |c| {
        var b = Builder{};
        const o = b.node(c.td, c.size, 1);
        try testing.expectEqual(c.cat, decodeAt(b.s(), o, .{}).refused.category);
    }
    try testing.expectEqual(Category.truncated, decodeAt(&.{ 1, 2, 3 }, 0, .{}).refused.category);
}
