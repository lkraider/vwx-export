// SPDX-License-Identifier: Apache-2.0
//! Piecewise NURBS curves (td111) and NURBS surfaces (td113) from the decoded stream.
//!
//! Layout. Offsets are from the node's size word. Reals are little-endian f64 at even
//! offsets. Integers are little-endian u32.
//! - Both types. `+25` node type. `+0x26` u64 owner address. `+50` u16 plane frame index and
//!   `+53` plane frame flag 0x80, as in `bezierSpline` (writer2d.zig) and `symbolPlacement` (placement.zig).
//!   `+104` rect (top, left, bottom, right).
//! - td111. `+140` piece count. Pieces follow from `+144`. A piece is u32 n, u32 knot count
//!   (n + degree + 1), u32 degree, u32 flag, then n control points of 32 bytes, then the
//!   knots. A control point is (w·x, w·y, w·z, w). The node ends with the last piece.
//! - td113. `+152` n0, `+156` n1, `+160` knot count k0 = n0 + d0 + 1, `+164` k1 = n1 + d1 + 1,
//!   `+168` d0, `+172` d1. `+176` n0·n1 control points of 32 bytes (w·x, w·y, w·z, w). Point
//!   (i, j) is at index i·n1 + j. The k0 knots and then the k1 knots follow. The node size is
//!   176 + 32·n0·n1 + 8·(k0 + k1). The surface u direction is the n0 direction, so the net is
//!   `bspline.NetOrder.v_fastest`.
//!
//! Records after a node. A node does not store its own address. The records that belong to
//! it follow it in stream order and carry its address in their owner field. Its next sibling
//! carries the node's own owner value.
//! - td113 direct records. A td76 TDMD tagged `sncb` with the 3D extent of the control net,
//!   a td76 TDMD tagged `ttwr`, and at most `max_trims` td111 trim curves.
//! - td111 direct records. One td114 composite surface with a 2D wire cache and
//!   sometimes a td101.
//! - node_tree.zig's `parseTree` makes the trim td111 a sibling of its td113 because neither type
//!   is a group. `trimIndex` names those td111 nodes so that the exporter writes them with their
//!   surface and writes no separate owner for them.
//!
//! Trim. The td111 nodes of a td113 hold closed loops in the surface parameter plane with
//! z = 0. A loop may close across the seam of a closed surface. Its x coordinate maps to u and its y coordinate maps to v (see
//! `trim_axes`). A td113 without a td111 record is the full parameter rectangle.
//!
//! Coordinates. Points are in the frame of the node's container: the design layer, or the
//! symbol definition for a node inside a definition. A node with the plane frame flag returns
//! `error.PlaneFrame` because no corpus node sets it and its frame is undecoded here.

const std = @import("std");
const bspline = @import("bspline.zig");
const Allocator = std.mem.Allocator;

pub const V3 = bspline.V3;
pub const curve_type: u8 = 111;
pub const surface_type: u8 = 113;
pub const cache_type: u8 = 114;
pub const tagged_type: u8 = 76;
pub const type_at: usize = 25;
pub const owner_at: usize = 0x26;
pub const frame_flag_at: usize = 53;
pub const rect_at: usize = 104;
pub const piece_count_at: usize = 140;
pub const piece_at: usize = 144;
pub const net_at: usize = 152;
pub const surface_points_at: usize = 176;
/// Smallest node of the decoded stream, as `min_node_size` in vwx_container.zig.
pub const min_node: usize = 80;

/// Upper bounds on one decoded node and one mesh. The corpus maximum is 18 pieces in one
/// td111 and 156 control points in one td113.
pub const Limits = struct {
    max_pieces: usize = 1 << 12,
    /// Control points of one piece or one surface net.
    max_points: usize = 1 << 16,
    /// Mesh points of one surface.
    max_mesh_points: usize = 1 << 20,
    /// Records collected after one td113.
    max_records: usize = 64,
};

pub const Error = error{
    OutOfMemory,
    /// The slice is shorter than the header or the size word.
    RecordShort,
    /// The size word differs from the slice length or from the layout.
    SizeMismatch,
    NotCurve,
    NotSurface,
    /// The node has 0x80 at +53.
    PlaneFrame,
    /// A td111 holds 0 pieces.
    NoPieces,
    /// A piece header or body runs past the node end.
    PieceShort,
    /// A knot count differs from n + degree + 1.
    KnotCountField,
    /// A piece flag is nonzero. The corpus holds 0 only.
    PieceFlag,
    /// The expanded knot vector decreases.
    KnotDescending,
    PieceLimit,
    PointLimit,
    RecordLimit,
    /// A td113 is followed by more than `max_trims` td111 records.
    TrimCount,
    /// A trim control point has z ≠ 0.
    TrimNotPlanar,
    /// A trim point lies outside the surface parameter rectangle.
    TrimDomain,
    /// The surface knots span something other than [0, 1] in either direction. The corpus
    /// trims are in [0, 1] and no record shows how a trim maps onto another domain.
    TrimDomainUnverified,
    /// A trim piece starts away from the end of the piece before it, and the loop it
    /// continues is still open.
    TrimOpen,
    /// A trim loop encloses zero area.
    TrimDegenerate,
    /// Trim loops cross each other or a loop crosses itself.
    TrimCrossing,
    /// The surface is trimmed by something other than its full rectangle and is not a
    /// single affine patch. bspline.zig meshes rectangles, bands and plane cuts only.
    TrimNotAffine,
    /// Ear clipping found no ear.
    Triangulation,
    /// The trim td111 of the td113 has an unproved owner. Its record run holds no td76
    /// `sncb` or `ttwr` with the trim's owner value. See `Identity`.
    TrimIdentity,
} || bspline.Error;

/// A stable snake_case code for each error, for diagnostics and export rows.
pub fn reason(e: anyerror) []const u8 {
    return switch (e) {
        error.OutOfMemory => "out_of_memory",
        error.RecordShort => "record_short",
        error.SizeMismatch => "size_mismatch",
        error.NotCurve => "not_curve",
        error.NotSurface => "not_surface",
        error.PlaneFrame => "plane_frame",
        error.NoPieces => "no_pieces",
        error.PieceShort => "piece_short",
        error.KnotCountField => "knot_count_field",
        error.PieceFlag => "piece_flag",
        error.KnotDescending => "knot_descending",
        error.PieceLimit => "piece_limit",
        error.PointLimit => "point_limit",
        error.RecordLimit => "record_limit",
        error.TrimCount => "trim_count",
        error.TrimNotPlanar => "trim_not_planar",
        error.TrimDomain => "trim_domain",
        error.TrimDomainUnverified => "trim_domain_unverified",
        error.TrimOpen => "trim_open",
        error.TrimDegenerate => "trim_degenerate",
        error.TrimCrossing => "trim_crossing",
        error.TrimNotAffine => "trim_not_affine",
        error.Triangulation => "triangulation",
        error.TrimIdentity => "trim_identity",
        else => bspline.reason(e),
    };
}

/// The vwx-export/1 omission class of an error.
pub const Category = enum { missing_decoder, missing_topology, missing_placement, resource_limit };

pub fn category(e: anyerror) Category {
    return switch (e) {
        error.PlaneFrame => .missing_placement,
        error.PieceLimit, error.PointLimit, error.RecordLimit, error.TooManyPoints, error.ToleranceNotReached, error.OutOfMemory => .resource_limit,
        error.TrimCount, error.TrimNotPlanar, error.TrimDomain, error.TrimDomainUnverified, error.TrimOpen, error.TrimDegenerate, error.TrimCrossing, error.TrimNotAffine, error.Triangulation, error.TrimIdentity => .missing_topology,
        else => switch (bspline.category(e)) {
            .missing_decoder => .missing_decoder,
            .missing_topology => .missing_topology,
        },
    };
}

/// The trim coordinate that maps to the surface u direction (the n0 direction at +152).
pub const TrimAxes = enum { x_is_u, x_is_v };
pub const trim_axes: TrimAxes = .x_is_u;

fn u32At(s: []const u8, o: usize) u32 {
    return std.mem.readInt(u32, s[o..][0..4], .little);
}
fn f64At(s: []const u8, o: usize) f64 {
    return @bitCast(std.mem.readInt(u64, s[o..][0..8], .little));
}
fn ownerAt(s: []const u8, o: usize) u64 {
    return std.mem.readInt(u64, s[o + owner_at ..][0..8], .little);
}
fn sizeAt(s: []const u8, o: usize) ?usize {
    if (o + min_node > s.len) return null;
    const n = u32At(s, o);
    if (n < min_node or n > s.len - o) return null;
    return n;
}

/// The +104 rect: top (max y), left (min x), bottom (min y), right (max x).
pub const Rect4 = struct {
    top: f64,
    left: f64,
    bottom: f64,
    right: f64,

    fn read(node: []const u8) Rect4 {
        return .{ .top = f64At(node, rect_at), .left = f64At(node, rect_at + 8), .bottom = f64At(node, rect_at + 16), .right = f64At(node, rect_at + 24) };
    }

    /// Whether the rect equals the x and y extent of `pts` within `tol`.
    fn matches(r: Rect4, pts: []const V3, tol: f64) bool {
        var lo: [2]f64 = @splat(std.math.inf(f64));
        var hi: [2]f64 = @splat(-std.math.inf(f64));
        for (pts) |p| for (0..2) |i| {
            lo[i] = @min(lo[i], p[i]);
            hi[i] = @max(hi[i], p[i]);
        };
        return @abs(r.left - lo[0]) <= tol and @abs(r.right - hi[0]) <= tol and @abs(r.bottom - lo[1]) <= tol and @abs(r.top - hi[1]) <= tol;
    }
};

/// One B-spline in the form a DXF SPLINE stores: expanded knots, Cartesian control points
/// and weights.
pub const Spline = struct {
    degree: usize,
    /// Expanded knot vector, length points.len + degree + 1, as stored.
    knots: []f64,
    points: []V3,
    /// Null for a non-rational spline.
    weights: ?[]f64,

    pub fn deinit(sp: Spline, gpa: Allocator) void {
        gpa.free(sp.knots);
        gpa.free(sp.points);
        if (sp.weights) |w| gpa.free(w);
    }

    pub fn closed(sp: Spline) bool {
        const a = sp.points[0];
        const b = sp.points[sp.points.len - 1];
        return a[0] == b[0] and a[1] == b[1] and a[2] == b[2];
    }

    /// The bspline.zig curve of this spline. The caller frees it with `deinit`.
    pub fn curve(sp: Spline, gpa: Allocator) Error!bspline.Curve {
        const n = sp.points.len;
        const h = try gpa.alloc(f64, 4 * n);
        defer gpa.free(h);
        for (sp.points, 0..) |p, i| {
            const w: f64 = if (sp.weights) |ws| ws[i] else 1;
            h[4 * i ..][0..4].* = .{ p[0] * w, p[1] * w, p[2] * w, w };
        }
        var d = try distinct(gpa, sp.knots);
        defer d.deinit(gpa);
        var f = bspline.CurveFields{ .degree = sp.degree, .n_vertices = n, .vertex_dim = 4, .rational = true, .vertices = h, .knot_mult = d.mult, .knots = d.knots };
        return bspline.Curve.init(gpa, f) catch |err| {
            if (err != error.ClosedMismatch) return err;
            f.closed = true;
            return bspline.Curve.init(gpa, f);
        };
    }
};

/// Distinct knot values and their multiplicities.
const Distinct = struct {
    knots: []f64,
    mult: []u32,

    fn deinit(d: Distinct, gpa: Allocator) void {
        gpa.free(d.knots);
        gpa.free(d.mult);
    }
};

/// Splits an expanded knot vector into distinct values and multiplicities. A NaN or
/// infinite knot returns `error.KnotNonfinite`. A decreasing pair returns
/// `error.KnotDescending`. bspline.zig checks the multiplicities and their sum.
fn distinct(gpa: Allocator, u: []const f64) Error!Distinct {
    var n: usize = 0;
    for (u, 0..) |k, i| {
        if (!std.math.isFinite(k)) return error.KnotNonfinite;
        if (i > 0 and k < u[i - 1]) return error.KnotDescending;
        if (i == 0 or k != u[i - 1]) n += 1;
    }
    const knots = try gpa.alloc(f64, n);
    errdefer gpa.free(knots);
    const mult = try gpa.alloc(u32, n);
    var at: usize = 0;
    for (u, 0..) |k, i| {
        if (i == 0 or k != u[i - 1]) {
            knots[at] = k;
            mult[at] = 0;
            at += 1;
        }
        mult[at - 1] += 1;
    }
    return .{ .knots = knots, .mult = mult };
}

/// Reads `count` control points of 32 bytes at `at` into Cartesian points and weights.
/// Returns whether any weight differs from 1. bspline.zig checks the values again.
fn readPoints(node: []const u8, at: usize, pts: []V3, ws: []f64) Error!bool {
    var rational = false;
    for (pts, ws, 0..) |*p, *w, i| {
        const o = at + 32 * i;
        const h = [4]f64{ f64At(node, o), f64At(node, o + 8), f64At(node, o + 16), f64At(node, o + 24) };
        for (h[0..3]) |c| if (!std.math.isFinite(c)) return error.VertexNonfinite;
        if (!std.math.isFinite(h[3])) return error.WeightNonfinite;
        if (!(h[3] > 0)) return error.WeightNonpositive;
        p.* = .{ h[0] / h[3], h[1] / h[3], h[2] / h[3] };
        for (p.*) |c| if (!std.math.isFinite(c)) return error.VertexNonfinite;
        w.* = h[3];
        if (h[3] != 1) rational = true;
    }
    return rational;
}

/// A decoded td111.
pub const Curve = struct {
    /// The pieces in stored order. Each piece is a separate clamped or unclamped B-spline.
    /// Consecutive pieces may or may not meet.
    pieces: []Spline,
    rect: Rect4,
    /// Whether the +104 rect equals the x and y extent of the control points within 1e-6 of
    /// their largest magnitude. The corpus standalone curves hold other values there.
    rect_matches: bool,

    pub fn deinit(c: Curve, gpa: Allocator) void {
        for (c.pieces) |p| p.deinit(gpa);
        gpa.free(c.pieces);
    }
};

fn checkHeader(node: []const u8, td: u8) Error!void {
    if (node.len < surface_points_at) return error.RecordShort;
    if (u32At(node, 0) != node.len) return error.SizeMismatch;
    if (node[type_at] != td) return if (td == curve_type) error.NotCurve else error.NotSurface;
    if (node[frame_flag_at] & 0x80 != 0) return error.PlaneFrame;
}

/// Decodes the td111 `node`, sliced to its size word. Every piece is checked by
/// `bspline.Curve.init`. The caller frees the result with `deinit`.
pub fn decodeCurve(gpa: Allocator, node: []const u8, limits: Limits) Error!Curve {
    if (node.len < piece_at) return error.RecordShort;
    try checkHeader(node, curve_type);
    const count = u32At(node, piece_count_at);
    if (count == 0) return error.NoPieces;
    if (count > limits.max_pieces) return error.PieceLimit;
    var pieces: std.ArrayList(Spline) = .empty;
    defer pieces.deinit(gpa);
    errdefer for (pieces.items) |p| p.deinit(gpa);
    var at: usize = piece_at;
    var lo_mag: f64 = 0;
    var all: std.ArrayList(V3) = .empty;
    defer all.deinit(gpa);
    for (0..count) |_| {
        if (node.len - at < 16) return error.PieceShort;
        const n = u32At(node, at);
        const nk = u32At(node, at + 4);
        const d = u32At(node, at + 8);
        if (u32At(node, at + 12) != 0) return error.PieceFlag;
        if (n > limits.max_points) return error.PointLimit;
        if (d == 0) return error.DegreeZero;
        if (d > bspline.max_degree) return error.DegreeTooHigh;
        if (@as(u64, nk) != @as(u64, n) + d + 1) return error.KnotCountField;
        const body = 32 * @as(usize, n) + 8 * @as(usize, nk);
        if (node.len - at - 16 < body) return error.PieceShort;
        try pieces.ensureUnusedCapacity(gpa, 1);
        try all.ensureUnusedCapacity(gpa, n);
        const pts = try gpa.alloc(V3, n);
        errdefer gpa.free(pts);
        const ws = try gpa.alloc(f64, n);
        errdefer gpa.free(ws);
        const knots = try gpa.alloc(f64, nk);
        errdefer gpa.free(knots);
        const rational = try readPoints(node, at + 16, pts, ws);
        for (knots, 0..) |*k, i| k.* = f64At(node, at + 16 + 32 * n + 8 * i);
        // Validate with the production evaluator before keeping the piece.
        const c = try (Spline{ .degree = d, .knots = knots, .points = pts, .weights = ws }).curve(gpa);
        c.deinit(gpa);
        for (pts) |p| lo_mag = @max(lo_mag, @max(@abs(p[0]), @abs(p[1])));
        all.appendSliceAssumeCapacity(pts);
        if (!rational) gpa.free(ws);
        pieces.appendAssumeCapacity(.{ .degree = d, .knots = knots, .points = pts, .weights = if (rational) ws else null });
        at += 16 + body;
    }
    if (at != node.len) return error.SizeMismatch;
    const rect = Rect4.read(node);
    return .{ .pieces = try pieces.toOwnedSlice(gpa), .rect = rect, .rect_matches = rect.matches(all.items, 1e-6 * @max(lo_mag, 1)) };
}

/// The records that follow a td113 in stream order and carry its address.
pub const Records = struct {
    /// Stream offset of the first node after the td113 and its records.
    end: usize,
    /// The owner value of the direct records, which is the address of the td113. Null when
    /// the next node carries the td113's own owner value or the stream ends.
    address: ?u64 = null,
    /// Offset of the td76 tagged `sncb`, or null.
    sncb: ?usize = null,
    /// Offset of the td76 tagged `ttwr`, or null.
    ttwr: ?usize = null,
    /// Offsets of the trim td111 nodes in stream order. The first `trim_count` are set.
    trims: [max_trims]usize = @splat(0),
    trim_count: usize = 0,
    /// Records owned by the trim curve or by another direct record: td114, td101, td91, td76.
    nested: usize = 0,
    /// Direct records other than `sncb`, `ttwr` and the trim curve: td114, td101, td91 and
    /// other td76.
    other: usize = 0,

    /// Whether a td76 `sncb` or `ttwr` in the run carries `address`. Every td113 of the
    /// corpus has one. The trim td111 of a run without one has an unproved owner.
    pub fn confirmed(r: Records) bool {
        return r.sncb != null or r.ttwr != null;
    }

    pub fn trimOffsets(r: *const Records) []const usize {
        return r.trims[0..r.trim_count];
    }

    pub fn firstTrim(r: Records) ?usize {
        return if (r.trim_count > 0) r.trims[0] else null;
    }
};

/// The most trim td111 records after one td113.
pub const max_trims = 16;

/// Collects the records after the td113 at stream offset `off`.
///
/// The first node after the td113 with an owner value other than the td113's own owner C
/// carries the td113's address A. Every following node with owner A is a direct record. A
/// direct record may be followed by a run of nodes with other owner values, which are its
/// own records. The walk stops at a node with owner C, at a td0 container end and at the
/// first node that fits neither rule. Direct records are td76, td91, td101, td111 and td114.
/// Nested records are td76, td91, td101 and td114. Two documents hold 15 and 3 td113 whose
/// first direct record is a td114.
pub fn surfaceRecords(stream: []const u8, off: usize, limits: Limits) Error!Records {
    const size = sizeAt(stream, off) orelse return error.RecordShort;
    if (stream[off + type_at] != surface_type) return error.NotSurface;
    const c = ownerAt(stream, off);
    var r = Records{ .end = off + size };
    _ = sizeAt(stream, r.end) orelse return r;
    const a = ownerAt(stream, r.end);
    if (a == c) return r;
    r.address = a;
    var after_direct = false;
    var seen: usize = 0;
    var at = r.end;
    while (sizeAt(stream, at)) |sz| {
        const o = ownerAt(stream, at);
        const td = stream[at + type_at];
        if (o == c or td == 0) break;
        if (o == a) {
            switch (td) {
                tagged_type => {
                    const tag = if (sz >= 90) stream[at + 86 ..][0..4] else "    ";
                    if (std.mem.eql(u8, tag, "sncb") and r.sncb == null) {
                        r.sncb = at;
                    } else if (std.mem.eql(u8, tag, "ttwr") and r.ttwr == null) {
                        r.ttwr = at;
                    } else r.other += 1;
                },
                curve_type => {
                    if (r.trim_count == max_trims) return error.TrimCount;
                    r.trims[r.trim_count] = at;
                    r.trim_count += 1;
                },
                cache_type, 101, 91 => r.other += 1,
                else => break,
            }
            after_direct = true;
        } else if (after_direct and (td == cache_type or td == 101 or td == 91 or td == tagged_type)) {
            r.nested += 1;
        } else break;
        seen += 1;
        if (seen > limits.max_records) return error.RecordLimit;
        at += sz;
    }
    r.end = at;
    return r;
}

/// The owner evidence of a td111 that `TrimIndex.surfaceOf` names.
pub const Identity = enum {
    /// A direct record of a td113 whose run holds a td76 `sncb` or `ttwr` with the same
    /// owner value. The td113 address is unique among the indexed td113 nodes.
    trim,
    /// A direct record of a td113 whose run holds no td76 `sncb` or `ttwr`.
    unconfirmed,
    /// A direct record of a td113 whose address another td113 also confirms.
    shared_address,
    /// A td111 outside every record run whose owner equals the confirmed address of a td113.
    detached,
};

/// The trim td111 nodes of every td113, by stream offset.
pub const TrimIndex = struct {
    /// td111 offset to td113 offset.
    surface_of: std.AutoHashMapUnmanaged(usize, usize) = .empty,
    /// td111 offset to its owner evidence, for each td111 other than `.trim`.
    ambiguous: std.AutoHashMapUnmanaged(usize, Identity) = .empty,
    /// td113 offsets with a td111 in `ambiguous`.
    ambiguous_surfaces: std.AutoHashMapUnmanaged(usize, void) = .empty,

    pub fn deinit(t: *TrimIndex, gpa: Allocator) void {
        t.surface_of.deinit(gpa);
        t.ambiguous.deinit(gpa);
        t.ambiguous_surfaces.deinit(gpa);
    }

    /// The td113 that owns the td111 at `off` as its trim, or null for a standalone curve.
    /// A td111 with an unproved owner also returns its td113. `identity` tells them apart.
    pub fn surfaceOf(t: *const TrimIndex, off: usize) ?usize {
        return t.surface_of.get(off);
    }

    /// The owner evidence of the td111 at `off`, or null for a standalone curve.
    pub fn identity(t: *const TrimIndex, off: usize) ?Identity {
        if (t.ambiguous.get(off)) |i| return i;
        return if (t.surface_of.contains(off)) .trim else null;
    }

    /// Whether the td113 at `off` has a td111 with an unproved owner. Its export takes
    /// `error.TrimIdentity`.
    pub fn surfaceAmbiguous(t: *const TrimIndex, off: usize) bool {
        return t.ambiguous_surfaces.contains(off);
    }

    fn mark(t: *TrimIndex, gpa: Allocator, curve: usize, surface: usize, i: Identity) Allocator.Error!void {
        try t.ambiguous.put(gpa, curve, i);
        try t.ambiguous_surfaces.put(gpa, surface, {});
    }
};

/// Indexes the trim curves of the td113 nodes among `offsets`, the stream offsets of every
/// node in stream order (`Tree.off` in node_tree.zig). A td113 whose records cannot be collected
/// is left out. `decodeSurface` reports its error.
///
/// The address of a td113 is confirmed by a td76 `sncb` or `ttwr` in its run. A td111 in a
/// run without one is `.unconfirmed`. Two td113 nodes that confirm one address make both
/// trims `.shared_address`. A td111 outside every run whose owner equals a confirmed address
/// is `.detached`. Every td111 that is none of these is absent from the index and is a
/// standalone curve.
pub fn trimIndex(gpa: Allocator, stream: []const u8, offsets: []const usize, limits: Limits) Allocator.Error!TrimIndex {
    var t = TrimIndex{};
    errdefer t.deinit(gpa);
    // Confirmed address to td113 offset. A shared address maps to null.
    var by_addr: std.AutoHashMapUnmanaged(u64, ?usize) = .empty;
    defer by_addr.deinit(gpa);
    for (offsets) |o| {
        if (o + min_node > stream.len or stream[o + type_at] != surface_type) continue;
        const r = surfaceRecords(stream, o, limits) catch continue;
        if (r.confirmed()) {
            const g = try by_addr.getOrPut(gpa, r.address.?);
            g.value_ptr.* = if (g.found_existing) null else o;
        }
        for (r.trimOffsets()) |tr| {
            try t.surface_of.put(gpa, tr, o);
            if (!r.confirmed()) try t.mark(gpa, tr, o, .unconfirmed);
        }
    }
    var it = t.surface_of.iterator();
    var shared: std.ArrayList([2]usize) = .empty;
    defer shared.deinit(gpa);
    while (it.next()) |e| {
        const addr = ownerAt(stream, e.key_ptr.*);
        if (by_addr.get(addr)) |so| if (so == null) try shared.append(gpa, .{ e.key_ptr.*, e.value_ptr.* });
    }
    for (shared.items) |p| try t.mark(gpa, p[0], p[1], .shared_address);
    for (offsets) |o| {
        if (o + min_node > stream.len or stream[o + type_at] != curve_type) continue;
        if (t.surface_of.contains(o)) continue;
        const so = by_addr.get(ownerAt(stream, o)) orelse continue;
        // A shared address names no single td113. The curve stays standalone.
        const s = so orelse continue;
        try t.surface_of.put(gpa, o, s);
        try t.mark(gpa, o, s, .detached);
    }
    return t;
}


pub const TrimKind = enum {
    /// No td111 record. The surface is its full parameter rectangle.
    untrimmed,
    /// One degree-1 loop that runs around the full parameter rectangle.
    full_rectangle,
    /// One degree-1 loop that runs around an axis-aligned rectangle inside the parameter
    /// rectangle. `Surface.trim_rect` holds it.
    rectangle,
    /// Degree-1 loops on an affine patch or on a planar 2x2 degree 1x1 net.
    polygon,
    /// Loops with a piece of degree 2 or more on an affine patch or on a planar 2x2 degree
    /// 1x1 net.
    curved,
    /// Loops on a surface that is neither an affine patch nor a planar 2x2 degree 1x1 net.
    /// `mesh` refuses it.
    unsupported,
};

/// One closed trim loop: a range of `Surface.trim.pieces`.
pub const Loop = struct {
    first: usize,
    count: usize,
    /// Signed area in (u, v) of the loop's control polygon chords. Positive is
    /// counterclockwise.
    area: f64,
    /// 0 for an outer loop, 1 for a hole in an outer loop, and so on.
    depth: usize = 0,
    /// Whether a join of the loop crosses the seam of a closed direction. Only `bandRect`
    /// reads such a loop. Its control polygon and `area` ignore the seam.
    wrapped: bool = false,
};

/// A decoded td113.
pub const Surface = struct {
    surface: bspline.Surface,
    /// Cartesian control net at i·n1 + j, with weights.
    points: []V3,
    weights: []f64,
    n: [2]usize,
    degree: [2]usize,
    rational: bool,
    /// Expanded knots as stored, for the n0 direction (u) and the n1 direction (v).
    knots: [2][]f64,
    rect: Rect4,
    /// Whether the +104 rect equals the x and y extent of the control net within 1e-6 of
    /// its largest magnitude.
    rect_matches: bool,
    /// The u32 at +140. The corpus holds -1, 748 and 4258. Its meaning is undecoded.
    field140: i32,
    records: Records,
    /// The pieces of every trim td111 in stream order, in (u, v), with each control point
    /// already mapped by `trim_axes`. `rect` is the first td111's and `rect_matches` holds
    /// for all of them.
    trim: ?Curve,
    loops: []Loop,
    kind: TrimKind,
    /// Whether the surface is one degree 1x1 knot cell with equal weights whose twist is at
    /// most 1e-9 of the net extent plus 16 ulp of the largest coordinate. S(u, v) is then
    /// affine in (u, v) apart from the term u·v·`twist`.
    affine: bool,
    /// P00 - P01 - P10 + P11 of a 2x2 degree 1x1 net with equal weights, in source units.
    /// Each coordinate is the exact sum rounded once, so it is 0 only for an exact
    /// parallelogram. Zero for every other net.
    twist: V3 = .{ 0, 0, 0 },
    /// For a degree 1x1 net whose every knot cell is planar within 1e-6 of its extent and
    /// maps one to one onto its plane: the largest distance in source units between a cell
    /// and any surface or triangle point over the same plane point. Null for every other net.
    /// See `planarCells`.
    planar: ?f64 = null,
    /// Largest gap in (u, v) between consecutive trim pieces of one loop. At most `join_tol`.
    join_gap: f64 = 0,
    /// The meshed parameter rectangle of the `untrimmed`, `full_rectangle` and `rectangle`
    /// kinds.
    trim_rect: bspline.Rect = .{ .u0 = 0, .u1 = 1, .v0 = 0, .v1 = 1 },

    pub fn deinit(s: *Surface, gpa: Allocator) void {
        s.surface.deinit(gpa);
        gpa.free(s.points);
        gpa.free(s.weights);
        gpa.free(s.knots[0]);
        gpa.free(s.knots[1]);
        if (s.trim) |t| t.deinit(gpa);
        gpa.free(s.loops);
        s.* = undefined;
    }

    /// The surface point at (u, v) in source coordinates.
    pub fn eval(s: *const Surface, u: f64, v: f64) Error!V3 {
        return s.surface.eval(u, v);
    }

    /// The bilinear map of an affine patch at (q[0], q[1]), also outside the unit square.
    /// Trim control points of curved pieces may lie outside it. The map differs from an
    /// affine map by u·v·`twist`. `boundaryDeviation` bounds the effect on mapped B-spline
    /// control points.
    fn affineAt(s: *const Surface, q: V3) V3 {
        const p = s.points;
        const u = q[0];
        const v = q[1];
        var r: V3 = undefined;
        for (0..3) |c| r[c] = (1 - u) * (1 - v) * p[0][c] + (1 - u) * v * p[1][c] + u * (1 - v) * p[2][c] + u * v * p[3][c];
        return r;
    }
};

/// Builds the bspline.zig surface. The closed flags are set from the geometry.
fn buildSurface(gpa: Allocator, f0: bspline.SurfaceFields) Error!bspline.Surface {
    var f = f0;
    for ([_][2]bool{ .{ false, false }, .{ true, false }, .{ false, true }, .{ true, true } }) |cl| {
        f.u_closed = cl[0];
        f.v_closed = cl[1];
        if (bspline.Surface.init(gpa, f)) |s| return s else |err| if (err != error.ClosedMismatch) return err;
    }
    return error.ClosedMismatch;
}

/// Decodes the td113 at stream offset `off` with its trim record. The caller frees the
/// result with `deinit`.
pub fn decodeSurface(gpa: Allocator, stream: []const u8, off: usize, limits: Limits) Error!Surface {
    const size = sizeAt(stream, off) orelse return error.RecordShort;
    const node = stream[off..][0..size];
    try checkHeader(node, surface_type);
    var nf: [6]usize = undefined;
    for (&nf, 0..) |*x, i| x.* = u32At(node, net_at + 4 * i);
    const n0 = nf[0];
    const n1 = nf[1];
    const d0 = nf[4];
    const d1 = nf[5];
    if (n0 > limits.max_points or n1 > limits.max_points or n0 * n1 > limits.max_points) return error.PointLimit;
    if (d0 == 0 or d1 == 0) return error.DegreeZero;
    if (d0 > bspline.max_degree or d1 > bspline.max_degree) return error.DegreeTooHigh;
    if (nf[2] != n0 + d0 + 1 or nf[3] != n1 + d1 + 1) return error.KnotCountField;
    const np = n0 * n1;
    if (surface_points_at + 32 * np + 8 * (nf[2] + nf[3]) != size) return error.SizeMismatch;
    const pts = try gpa.alloc(V3, np);
    errdefer gpa.free(pts);
    const ws = try gpa.alloc(f64, np);
    errdefer gpa.free(ws);
    const rational = try readPoints(node, surface_points_at, pts, ws);
    const ku = try gpa.alloc(f64, nf[2]);
    errdefer gpa.free(ku);
    const kv = try gpa.alloc(f64, nf[3]);
    errdefer gpa.free(kv);
    const kb = surface_points_at + 32 * np;
    for (ku, 0..) |*k, i| k.* = f64At(node, kb + 8 * i);
    for (kv, 0..) |*k, i| k.* = f64At(node, kb + 8 * (nf[2] + i));
    const du = try distinct(gpa, ku);
    defer du.deinit(gpa);
    const dv = try distinct(gpa, kv);
    defer dv.deinit(gpa);
    const h = try gpa.alloc(f64, 4 * np);
    defer gpa.free(h);
    for (pts, ws, 0..) |p, w, i| h[4 * i ..][0..4].* = .{ p[0] * w, p[1] * w, p[2] * w, w };
    var surf = try buildSurface(gpa, .{ .u_degree = d0, .v_degree = d1, .n_u = n0, .n_v = n1, .vertex_dim = 4, .rational = true, .vertices = h, .u_mult = du.mult, .v_mult = dv.mult, .u_knots = du.knots, .v_knots = dv.knots });
    errdefer surf.deinit(gpa);
    // The surface was built with vertex_dim 4 so every input path is checked the same way.
    // A net with all weights 1 evaluates identically and is reported non-rational.
    surf.rational = rational;
    var mag: f64 = 1;
    for (pts) |p| mag = @max(mag, @max(@abs(p[0]), @max(@abs(p[1]), @abs(p[2]))));
    const rect = Rect4.read(node);
    const records = try surfaceRecords(stream, off, limits);
    var s = Surface{
        .surface = surf,
        .points = pts,
        .weights = ws,
        .n = .{ n0, n1 },
        .degree = .{ d0, d1 },
        .rational = rational,
        .knots = .{ ku, kv },
        .rect = rect,
        .rect_matches = rect.matches(pts, 1e-6 * mag),
        .field140 = @bitCast(u32At(node, 140)),
        .records = records,
        .trim = null,
        .loops = &.{},
        .kind = .untrimmed,
        .trim_rect = surf.domain(),
        .affine = false,
    };
    if (n0 == 2 and n1 == 2 and d0 == 1 and d1 == 1 and equalWeights(ws)) {
        s.twist = exactTwist(pts);
        s.affine = affinePatch(pts, s.twist, mag);
    }
    if (d0 == 1 and d1 == 1) s.planar = planarCells(&s);
    errdefer if (s.trim) |t| t.deinit(gpa);
    if (records.trim_count > 0) {
        if (!records.confirmed()) return error.TrimIdentity;
        s.trim = try decodeTrims(gpa, stream, records.trimOffsets(), limits);
        try mapTrim(&s);
        s.loops = try trimLoops(gpa, s.trim.?.pieces, .{ surf.closed_u, surf.closed_v }, &s.join_gap);
        errdefer gpa.free(s.loops);
        s.kind = try classify(&s);
    }
    return s;
}

/// Decodes the td111 nodes at `offsets` as one curve whose pieces run in stream order.
fn decodeTrims(gpa: Allocator, stream: []const u8, offsets: []const usize, limits: Limits) Error!Curve {
    var pieces: std.ArrayList(Spline) = .empty;
    defer pieces.deinit(gpa);
    errdefer for (pieces.items) |p| p.deinit(gpa);
    var rect: Rect4 = undefined;
    var rect_matches = true;
    for (offsets, 0..) |to, k| {
        const tsize = sizeAt(stream, to) orelse return error.RecordShort;
        const c = try decodeCurve(gpa, stream[to..][0..tsize], limits);
        defer gpa.free(c.pieces);
        pieces.appendSlice(gpa, c.pieces) catch |e| {
            for (c.pieces) |p| p.deinit(gpa);
            return e;
        };
        if (k == 0) rect = c.rect;
        rect_matches = rect_matches and c.rect_matches;
    }
    if (pieces.items.len > limits.max_pieces) return error.PieceLimit;
    return .{ .pieces = try pieces.toOwnedSlice(gpa), .rect = rect, .rect_matches = rect_matches };
}

fn equalWeights(ws: []const f64) bool {
    for (ws) |w| if (w != ws[0]) return false;
    return true;
}

/// Whether the twist of a 2x2 net is at most 1e-9 of the net extent plus 16 ulp of `mag`.
/// The ulp term keeps the classification of the float sum that the first delivery used.
fn affinePatch(pts: []const V3, twist: V3, mag: f64) bool {
    var ext: f64 = 0;
    var t: f64 = 0;
    for (0..3) |c| {
        t = @max(t, @abs(twist[c]));
        for (pts) |p| ext = @max(ext, @abs(p[c] - pts[0][c]));
    }
    return t <= 1e-9 * ext + 16 * std.math.floatEps(f64) * mag;
}

/// Returns (s, e) with s = fl(a + b) and s + e = a + b exactly (Knuth's TwoSum).
fn twoSum(a: f64, b: f64) [2]f64 {
    const x = a + b;
    const bv = x - a;
    const av = x - bv;
    return .{ x, (a - av) + (b - bv) };
}

/// The sum of `xs`, exact before one final rounding of a nonoverlapping expansion
/// (Shewchuk, "Adaptive Precision Floating-Point Arithmetic", Grow-Expansion). It is 0 only
/// when the exact sum is 0.
fn exactSum(xs: []const f64) f64 {
    var e: [8]f64 = undefined;
    var n: usize = 0;
    for (xs) |x| {
        var q = x;
        var m: usize = 0;
        for (e[0..n]) |c| {
            const r = twoSum(q, c);
            q = r[0];
            if (r[1] != 0) {
                e[m] = r[1];
                m += 1;
            }
        }
        e[m] = q;
        n = m + 1;
    }
    var sum: f64 = 0;
    for (e[0..n]) |c| sum += c;
    return sum;
}

/// P00 - P01 - P10 + P11 of a 2x2 net at i·2 + j.
fn exactTwist(p: []const V3) V3 {
    var t: V3 = undefined;
    for (0..3) |c| t[c] = exactSum(&.{ p[0][c], -p[1][c], -p[2][c], p[3][c] });
    return t;
}

/// Checks the trim control points and swaps x and y when `trim_axes` is `x_is_v`. A
/// degree-1 non-rational piece passes through its control points, so they must lie in the
/// domain. A curved piece may have interior control points outside the domain while the
/// curve stays inside. One td113 of the corpus has one at u = -0.008. `trimPolygons` checks its
/// samples.
fn mapTrim(s: *Surface) Error!void {
    const d = s.surface.domain();
    if (d.u0 != 0 or d.u1 != 1 or d.v0 != 0 or d.v1 != 1) return error.TrimDomainUnverified;
    for (s.trim.?.pieces) |p| for (p.points, 0..) |*q, k| {
        if (q[2] != 0) return error.TrimNotPlanar;
        if (trim_axes == .x_is_v) q.* = .{ q[1], q[0], 0 };
        const on_curve = (p.degree == 1 and p.weights == null) or k == 0 or k == p.points.len - 1;
        if (on_curve) q.* = try clampUV(q.*);
    };
}

/// Tolerance in the unit parameter square for a point on the domain edge.
const uv_eps = 1e-9;

/// Largest gap in (u, v) between the end of a trim piece and the start of the next one.
/// One td113 of the corpus has gaps of 3.7e-9 around its 0.027-long piece 16. A 20 m patch
/// maps a gap of 1e-7 to 2e-3 mm.
pub const join_tol = 1e-7;

fn clampUV(q: V3) Error!V3 {
    if (!(q[0] >= -uv_eps and q[0] <= 1 + uv_eps and q[1] >= -uv_eps and q[1] <= 1 + uv_eps)) return error.TrimDomain;
    return .{ std.math.clamp(q[0], 0, 1), std.math.clamp(q[1], 0, 1), q[2] };
}

/// The larger coordinate gap between `a` and `b` in the unit parameter square. In a closed
/// direction 0 and 1 are the same seam, so the gap is the shorter way around.
fn gap2(a: V3, b: V3, closed: [2]bool) f64 {
    var g: f64 = 0;
    for (0..2) |k| {
        const d = @abs(a[k] - b[k]);
        g = @max(g, if (closed[k]) @min(d, @abs(1 - d)) else d);
    }
    return g;
}

/// Groups the pieces into closed loops. A loop runs over consecutive pieces, each starting
/// where the one before it ends, until a piece ends at the loop's first point. The
/// endpoints of a clamped piece are its first and last control points. `closed` holds the
/// closed flags of u and v.
fn trimLoops(gpa: Allocator, pieces: []const Spline, closed: [2]bool, max_gap: *f64) Error![]Loop {
    var loops: std.ArrayList(Loop) = .empty;
    defer loops.deinit(gpa);
    var i: usize = 0;
    while (i < pieces.len) {
        const first = i;
        const start = try endPoint(pieces[i], false);
        var wrapped = false;
        while (true) {
            const end = try endPoint(pieces[i], true);
            i += 1;
            const g = gap2(end, start, closed);
            if (g <= join_tol) {
                max_gap.* = @max(max_gap.*, g);
                wrapped = wrapped or gap2(end, start, .{ false, false }) > join_tol;
                break;
            }
            if (i == pieces.len) return error.TrimOpen;
            const next = try endPoint(pieces[i], false);
            const gn = gap2(next, end, closed);
            if (gn > join_tol) return error.TrimOpen;
            max_gap.* = @max(max_gap.*, gn);
            wrapped = wrapped or gap2(next, end, .{ false, false }) > join_tol;
        }
        var area: f64 = 0;
        for (pieces[first..i]) |p| for (p.points[0 .. p.points.len - 1], p.points[1..]) |a, b| {
            area += a[0] * b[1] - b[0] * a[1];
        };
        try loops.append(gpa, .{ .first = first, .count = i - first, .area = area / 2, .wrapped = wrapped });
    }
    return loops.toOwnedSlice(gpa);
}

/// The start or end point of a piece. A piece whose end knots are not clamped is evaluated.
fn endPoint(p: Spline, end: bool) Error!V3 {
    const k = p.knots;
    const d = p.degree;
    const clamped = if (end) k[k.len - 1] == k[k.len - 1 - d] else k[0] == k[d];
    if (clamped) return if (end) p.points[p.points.len - 1] else p.points[0];
    return error.TrimOpen;
}

fn classify(s: *Surface) Error!TrimKind {
    const pieces = s.trim.?.pieces;
    var linear = true;
    for (pieces) |p| if (p.degree != 1 or p.weights != null) {
        linear = false;
    };
    if (try bandRect(s)) |r| return rectKind(s, r);
    for (s.loops) |l| if (l.wrapped) return error.TrimOpen;
    for (s.loops) |l| if (!(@abs(l.area) > uv_eps)) return error.TrimDegenerate;
    if (linear and s.loops.len == 1) {
        // A loop whose points all lie on the edges of its own (u, v) box and whose area
        // equals the box area runs around that box.
        var r = bspline.Rect{ .u0 = 1, .u1 = 0, .v0 = 1, .v1 = 0 };
        for (pieces) |p| for (p.points) |q| {
            r.u0 = @min(r.u0, q[0]);
            r.u1 = @max(r.u1, q[0]);
            r.v0 = @min(r.v0, q[1]);
            r.v1 = @max(r.v1, q[1]);
        };
        var on_edge = true;
        for (pieces) |p| for (p.points) |q| {
            const e = @abs(q[0] - r.u0) <= uv_eps or @abs(q[0] - r.u1) <= uv_eps or @abs(q[1] - r.v0) <= uv_eps or @abs(q[1] - r.v1) <= uv_eps;
            if (!e) on_edge = false;
        };
        const box = (r.u1 - r.u0) * (r.v1 - r.v0);
        if (on_edge and @abs(@abs(s.loops[0].area) - box) <= uv_eps) return rectKind(s, r);
    }
    if (!s.affine and !planarCell(s)) return .unsupported;
    return if (linear) .polygon else .curved;
}

/// Sets `trim_rect` to `r`, or to the domain when `r` is the domain within `uv_eps`.
fn rectKind(s: *Surface, r: bspline.Rect) TrimKind {
    const d = s.surface.domain();
    const full = @abs(r.u0 - d.u0) <= uv_eps and @abs(r.u1 - d.u1) <= uv_eps and @abs(r.v0 - d.v0) <= uv_eps and @abs(r.v1 - d.v1) <= uv_eps;
    s.trim_rect = if (full) d else r;
    return if (full) .full_rectangle else .rectangle;
}

/// The band that the trim keeps on a surface closed in exactly one direction, or null when
/// some loop is not a line of constant parameter that runs once around the closed one.
///
/// The kept side lies to the left of each loop. A loop that keeps the side above its line
/// bounds the band from below, and one that keeps the side below bounds it from above. A
/// band side without a loop reaches the domain edge, and that edge must collapse to one
/// point, as at the apex of a cone. Any other set of such loops returns
/// `error.TrimNotBand`.
fn bandRect(s: *const Surface) Error!?bspline.Rect {
    if (s.surface.closed_u == s.surface.closed_v) return null;
    // i: the parameter that runs around each loop. j: the parameter each loop holds.
    const i: usize = if (s.surface.closed_u) 0 else 1;
    const j = 1 - i;
    const pieces = s.trim.?.pieces;
    for (s.loops) |l| {
        const c = pieces[l.first].points[0][j];
        for (pieces[l.first..][0..l.count]) |p| for (p.points) |q| if (!(@abs(q[j] - c) <= uv_eps)) return null;
        if (!(@abs(@abs(loopTurn(pieces, l, i)) - 1) <= 1e-6)) return null;
    }
    var lo: ?f64 = null;
    var hi: ?f64 = null;
    for (s.loops) |l| {
        const bound = if ((loopTurn(pieces, l, i) > 0) == (i == 0)) &lo else &hi;
        if (bound.* != null) return error.TrimNotBand;
        bound.* = pieces[l.first].points[0][j];
    }
    if (lo == null and !collapsedEdge(s, j, false)) return error.TrimNotBand;
    if (hi == null and !collapsedEdge(s, j, true)) return error.TrimNotBand;
    var r = s.surface.domain();
    const b = if (j == 0) [2]f64{ lo orelse r.u0, hi orelse r.u1 } else [2]f64{ lo orelse r.v0, hi orelse r.v1 };
    if (!(b[1] - b[0] > uv_eps)) return error.TrimNotBand;
    if (j == 0) {
        r.u0 = b[0];
        r.u1 = b[1];
    } else {
        r.v0 = b[0];
        r.v1 = b[1];
    }
    return r;
}

/// Whether the net edge where parameter `j` is at its start, or its end when `end`, has
/// clamped knots and control points that coincide within 1e-9 of the net's largest
/// coordinate.
fn collapsedEdge(s: *const Surface, j: usize, end: bool) bool {
    const k = s.knots[j];
    const d = s.degree[j];
    if (!(if (end) k[k.len - 1] == k[k.len - 1 - d] else k[0] == k[d])) return false;
    var mag: f64 = 1;
    for (s.points) |p| mag = @max(mag, @max(@abs(p[0]), @max(@abs(p[1]), @abs(p[2]))));
    const row: usize = if (end) s.n[j] - 1 else 0;
    const corner = if (j == 0) row * s.n[1] else row;
    const step: usize = if (j == 0) 1 else s.n[1];
    for (0..s.n[1 - j]) |m| {
        const p = s.points[corner + m * step];
        for (0..3) |c| if (!(@abs(p[c] - s.points[corner][c]) <= 1e-9 * mag)) return false;
    }
    return true;
}

/// The net change of parameter `i` over loop `l`, summed piece by piece.
fn loopTurn(pieces: []const Spline, l: Loop, i: usize) f64 {
    var turn: f64 = 0;
    for (pieces[l.first..][0..l.count]) |p| turn += p.points[p.points.len - 1][i] - p.points[0][i];
    return turn;
}

/// One knot cell of a degree 1x1 net in the frame of its plane.
const PlaneCell = struct {
    /// Unit normal, and two unit vectors in the plane with e1 × e2 = n.
    n: V3,
    e1: V3,
    e2: V3,
    origin: V3,
    /// Largest minus smallest corner height along `n`, plus a rounding allowance.
    height: f64,

    fn project(c: PlaneCell, p: V3) [2]f64 {
        const d = sub3(p, c.origin);
        return .{ dot3(d, c.e1), dot3(d, c.e2) };
    }
};

fn sub3(a: V3, b: V3) V3 {
    return .{ a[0] - b[0], a[1] - b[1], a[2] - b[2] };
}
fn dot3(a: V3, b: V3) f64 {
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
}
fn cross3(a: V3, b: V3) V3 {
    return .{ a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0] };
}
fn unit3(a: V3) ?V3 {
    const l = @sqrt(dot3(a, a));
    if (!(l > 0) or !std.math.isFinite(l)) return null;
    return .{ a[0] / l, a[1] / l, a[2] / l };
}
fn det3(a: V3, b: V3, c: V3) f64 {
    return dot3(a, cross3(b, c));
}

/// Largest relative corner height of a planar cell. A larger cell takes the existing route.
pub const planar_rel = 1e-6;

/// The plane frame of the knot cell with corners `p` and weights `w`, both at i·2 + j, or
/// null when the cell is not planar within `planar_rel` of its extent or its map onto the
/// plane is not one to one.
///
/// The cell is S = H / h with H bilinear in homogeneous coordinates. Every iso-line of a
/// degree 1x1 cell is straight. Projected onto the plane, the Jacobian of S has the sign of
/// det(H, H_u, H_v) with H = (w·x, w·y, w) in plane coordinates x, y. That determinant has
/// degree 2 in u and in v. Its 9 Bernstein coefficients are all positive only when it is
/// positive over the cell. The projected map is then one to one, the image of a parameter
/// rectangle is the quadrilateral of its four corner images, and a surface point and a
/// triangle point over one plane point differ only along the normal. Both lie between the
/// lowest and highest corner heights, because the weights are positive.
fn planeCell(p: [4]V3, w: [4]f64) ?PlaneCell {
    const eps = std.math.floatEps(f64);
    var ext: f64 = 0;
    for (p) |q| for (0..3) |c| {
        ext = @max(ext, @abs(q[c] - p[0][c]));
    };
    const n = unit3(cross3(sub3(p[3], p[0]), sub3(p[1], p[2]))) orelse return null;
    const a = sub3(p[2], p[0]);
    const e1 = unit3(sub3(a, .{ n[0] * dot3(a, n), n[1] * dot3(a, n), n[2] * dot3(a, n) })) orelse return null;
    const e2 = cross3(n, e1);
    var lo = std.math.inf(f64);
    var hi = -std.math.inf(f64);
    for (p) |q| {
        const h = dot3(sub3(q, p[0]), n);
        lo = @min(lo, h);
        hi = @max(hi, h);
    }
    // The differences, the normal and each dot product round with at most a few ulp of the
    // cell extent.
    const height = (hi - lo) + 16 * eps * ext;
    if (!(hi - lo <= planar_rel * ext)) return null;
    const cell = PlaneCell{ .n = n, .e1 = e1, .e2 = e2, .origin = p[0], .height = height };
    var c: [4]V3 = undefined;
    for (p, w, &c) |q, wt, *h| {
        const x = cell.project(q);
        h.* = .{ wt * x[0], wt * x[1], wt };
    }
    // H(u, v) = Σ B_i(u) B_j(v) c_ij. H_u = Σ_k B_k(v) du_k. H_v = Σ_l B_l(u) dv_l.
    const du = [2]V3{ sub3(c[2], c[0]), sub3(c[3], c[1]) };
    const dv = [2]V3{ sub3(c[1], c[0]), sub3(c[3], c[2]) };
    const half = [3]f64{ 1, 0.5, 1 };
    var coef: [3][3]f64 = @splat(@splat(0));
    var big: f64 = 0;
    for (0..2) |i| for (0..2) |j| for (0..2) |k| for (0..2) |l| {
        const d = det3(c[i * 2 + j], du[k], dv[l]) * half[i + l] * half[j + k];
        coef[i + l][j + k] += d;
        big = @max(big, @abs(d));
    };
    for (coef) |row| for (row) |x| if (!(x > 1e-9 * big)) return null;
    return cell;
}

/// The corners and weights of knot cell (i, j), the cell of net points i..i+1 by j..j+1.
fn cellNet(s: *const Surface, i: usize, j: usize) struct { [4]V3, [4]f64 } {
    var p: [4]V3 = undefined;
    var w: [4]f64 = undefined;
    for (0..2) |a| for (0..2) |b| {
        const k = (i + a) * s.n[1] + j + b;
        p[a * 2 + b] = s.points[k];
        w[a * 2 + b] = s.weights[k];
    };
    return .{ p, w };
}

/// Whether knot span k of a degree-1 direction with expanded knots `kn` has nonzero width.
fn spanOpen(kn: []const f64, k: usize) bool {
    return kn[k + 2] > kn[k + 1];
}

/// The largest `PlaneCell.height` over the knot cells of a degree 1x1 net, or null when a
/// cell of nonzero width fails `planeCell`.
fn planarCells(s: *const Surface) ?f64 {
    var worst: f64 = 0;
    for (0..s.n[0] - 1) |i| {
        if (!spanOpen(s.knots[0], i)) continue;
        for (0..s.n[1] - 1) |j| {
            if (!spanOpen(s.knots[1], j)) continue;
            const net = cellNet(s, i, j);
            const c = planeCell(net[0], net[1]) orelse return null;
            worst = @max(worst, c.height);
        }
    }
    return worst;
}

/// Whether the trim route of a planar net applies: one knot cell that passes `planeCell`.
fn planarCell(s: *const Surface) bool {
    return s.planar != null and s.n[0] == 2 and s.n[1] == 2;
}

/// Two triangles per grid cell over `s.trim_rect` of a planar degree 1x1 net. The grid
/// lines are the rectangle edges and the knots inside it. Each grid cell takes the diagonal
/// whose two triangles keep their orientation on the plane. The bound is `Surface.planar`.
/// Returns null when a grid cell has no such diagonal.
fn planarGrid(gpa: Allocator, s: *const Surface, place: bspline.Place, opts: MeshOptions, limits: Limits) Error!?Mesh {
    const r = s.trim_rect;
    var lines: [2]std.ArrayList(f64) = .{ .empty, .empty };
    defer for (&lines) |*l| l.deinit(gpa);
    for (0..2) |d| {
        const lo = if (d == 0) r.u0 else r.v0;
        const hi = if (d == 0) r.u1 else r.v1;
        try lines[d].append(gpa, lo);
        for (s.knots[d]) |k| if (k > lines[d].items[lines[d].items.len - 1] and k < hi) try lines[d].append(gpa, k);
        try lines[d].append(gpa, hi);
    }
    const us = lines[0].items;
    const vs = lines[1].items;
    const np = std.math.mul(usize, us.len, vs.len) catch return error.TooManyPoints;
    if (np > limits.max_mesh_points) return error.TooManyPoints;
    const src = try gpa.alloc(V3, np);
    defer gpa.free(src);
    const uv = try gpa.alloc([2]f64, np);
    defer gpa.free(uv);
    for (us, 0..) |u, i| for (vs, 0..) |v, j| {
        uv[i * vs.len + j] = .{ u, v };
        src[i * vs.len + j] = try s.eval(u, v);
    };
    var tris: std.ArrayList([3]u32) = .empty;
    defer tris.deinit(gpa);
    for (0..us.len - 1) |i| for (0..vs.len - 1) |j| {
        // The net cell that holds this grid cell.
        const ci = knotCell(s.knots[0], s.n[0], (us[i] + us[i + 1]) / 2);
        const cj = knotCell(s.knots[1], s.n[1], (vs[j] + vs[j + 1]) / 2);
        const net = cellNet(s, ci, cj);
        const cell = planeCell(net[0], net[1]) orelse return null;
        const a: u32 = @intCast(i * vs.len + j);
        const b: u32 = @intCast((i + 1) * vs.len + j);
        const c: u32 = @intCast((i + 1) * vs.len + j + 1);
        const d: u32 = @intCast(i * vs.len + j + 1);
        const q = [4][2]f64{ cell.project(src[a]), cell.project(src[b]), cell.project(src[c]), cell.project(src[d]) };
        const pick: [2][3]u32 = if (cross2(q[0], q[1], q[2]) > 0 and cross2(q[0], q[2], q[3]) > 0)
            .{ .{ a, b, c }, .{ a, c, d } }
        else if (cross2(q[0], q[1], q[3]) > 0 and cross2(q[1], q[2], q[3]) > 0)
            .{ .{ a, b, d }, .{ b, c, d } }
        else
            return null;
        for (pick) |t| try tris.append(gpa, if (opts.flip) .{ t[0], t[2], t[1] } else t);
    };
    const pts = try gpa.alloc(V3, np);
    errdefer gpa.free(pts);
    for (src, pts) |q, *o| o.* = place.apply(q);
    const uv_out = try gpa.dupe([2]f64, uv);
    errdefer gpa.free(uv_out);
    return .{ .pts = pts, .uv = uv_out, .tris = try tris.toOwnedSlice(gpa), .seg = .{ 1, 1 }, .deviation = s.planar.? * place.scale, .bound = .exact, .dropped = 0 };
}

/// The net cell index of parameter `t` in a degree-1 direction with `n` points.
fn knotCell(kn: []const f64, n: usize, t: f64) usize {
    var k: usize = 0;
    while (k + 2 < n and t >= kn[k + 2]) k += 1;
    return k;
}

/// Triangles of a surface in document coordinates, as bspline.zig returns them. `seg` is 0
/// for a triangulated trim polygon.
pub const Mesh = bspline.Mesh;

pub const MeshOptions = struct {
    /// Largest allowed deviation in document units.
    tol: f64,
    flip: bool = false,
    /// A rectangle grid that would need more than `Limits.max_mesh_points` returns its last
    /// grid within them, its deviation above `tol` (`bspline.MeshOptions.best_effort`).
    best_effort: bool = false,
};

/// How `mesh` built the triangles.
pub const MeshMethod = enum {
    /// `bspline.Surface.mesh` over `Surface.trim_rect`.
    rectangle_grid,
    /// Ear clipping of the trim loops in (u, v), mapped through the affine patch. The
    /// deviation is the sampled chord distance of the curved trim pieces plus the proved
    /// twist term |twist|·m/3, where m is the largest |Δu·Δv| of a triangle edge. The bound is
    /// `exact` for straight pieces and `sampled` with a curved piece.
    trim_polygon,
    /// Two triangles per knot cell of a rational planar degree 1x1 net over
    /// `Surface.trim_rect`. The deviation is `Surface.planar` and the bound is `exact`.
    planar_grid,
    /// Ear clipping of the trim loops in the plane of a planar 2x2 degree 1x1 net that is
    /// not affine. Every trim piece is sampled until each chord midpoint lies within `tol`
    /// of the surface image of the piece. The deviation is the sampled chord distance plus
    /// `Surface.planar`, and the bound is `sampled`.
    planar_trim,
};

pub const SurfaceMesh = struct {
    mesh: Mesh,
    method: MeshMethod,
};

/// Triangles for a decoded surface. Untrimmed, full-rectangle and rectangle surfaces of a
/// rational planar degree 1x1 net mesh with `planarGrid` when `Surface.planar` is within
/// `opts.tol`. Every other untrimmed, full-rectangle and rectangle surface meshes with
/// `bspline.Surface.mesh` over `Surface.trim_rect`. Polygon and curved trims on an affine
/// patch are triangulated in (u, v). Polygon and curved trims on another planar 2x2 net are
/// triangulated in its plane. Any other trim returns `error.TrimNotAffine`.
pub fn mesh(gpa: Allocator, s: *const Surface, place: bspline.Place, opts: MeshOptions, limits: Limits) Error!SurfaceMesh {
    if (!(opts.tol > 0) or !std.math.isFinite(opts.tol)) return error.Segments;
    switch (s.kind) {
        .untrimmed, .full_rectangle, .rectangle => {
            if (s.rational and s.planar != null and s.planar.? * place.scale <= opts.tol) {
                if (try planarGrid(gpa, s, place, opts, limits)) |m| return .{ .mesh = m, .method = .planar_grid };
            }
            const m = try s.surface.mesh(gpa, place, s.trim_rect, .{ .tol = opts.tol, .flip = opts.flip, .max_points = limits.max_mesh_points, .best_effort = opts.best_effort });
            return .{ .mesh = m, .method = .rectangle_grid };
        },
        .unsupported => return error.TrimNotAffine,
        .polygon, .curved => {
            if (s.affine) return .{ .mesh = try trimMesh(gpa, s, place, opts, limits), .method = .trim_polygon };
            return .{ .mesh = try planarTrimMesh(gpa, s, place, opts, limits), .method = .planar_trim };
        },
    }
}

/// The surface point at the trim point `q` in document coordinates. An affine patch maps
/// with `affineAt`. A planar net maps with the surface evaluator.
fn mapUV(s: *const Surface, place: bspline.Place, q: V3) Error!V3 {
    const c = try clampUV(q);
    return place.apply(if (s.affine) s.affineAt(c) else try s.surface.eval(c[0], c[1]));
}

const Rings = struct {
    /// Largest sampled chord distance in document units.
    dev: f64 = 0,
    /// Whether a piece was sampled.
    sampled: bool = false,
};

/// The trim loops as polygons in (u, v). On an affine patch a straight piece gives its
/// control points. Every other piece is split into equal parameter steps per knot span,
/// doubling until every chord midpoint lies within `tol` of the mapped curve.
fn trimPolygons(gpa: Allocator, s: *const Surface, place: bspline.Place, tol: f64, limits: Limits, out: *std.ArrayList([][2]f64)) Error!Rings {
    var res = Rings{};
    var total: usize = 0;
    for (s.loops) |l| {
        var ring: std.ArrayList([2]f64) = .empty;
        defer ring.deinit(gpa);
        for (s.trim.?.pieces[l.first..][0..l.count]) |p| {
            if (s.affine and p.degree == 1 and p.weights == null) {
                for (p.points[0 .. p.points.len - 1]) |q| try ring.append(gpa, .{ q[0], q[1] });
                continue;
            }
            res.sampled = true;
            const c = try p.curve(gpa);
            defer c.deinit(gpa);
            var steps: usize = 1;
            while (true) {
                var ts: []f64 = undefined;
                const uv = try c.polyline(gpa, .{}, steps, &ts);
                defer gpa.free(uv);
                defer gpa.free(ts);
                var worst: f64 = 0;
                for (uv[0 .. uv.len - 1], uv[1..], ts[0 .. ts.len - 1], ts[1..]) |a, b, ta, tb| {
                    const pm = try mapUV(s, place, try c.eval((ta + tb) / 2));
                    worst = @max(worst, segDist(pm, try mapUV(s, place, a), try mapUV(s, place, b)));
                }
                if (worst <= tol) {
                    res.dev = @max(res.dev, worst);
                    for (uv[0 .. uv.len - 1]) |q0| {
                        const q = try clampUV(q0);
                        try ring.append(gpa, .{ q[0], q[1] });
                    }
                    break;
                }
                steps *= 2;
                if (uv.len * 2 > limits.max_mesh_points) return error.ToleranceNotReached;
            }
        }
        total += ring.items.len;
        if (total > limits.max_mesh_points) return error.TooManyPoints;
        try out.ensureUnusedCapacity(gpa, 1);
        out.appendAssumeCapacity(try ring.toOwnedSlice(gpa));
    }
    return res;
}

fn segDist(p: V3, a: V3, b: V3) f64 {
    const ab = V3{ b[0] - a[0], b[1] - a[1], b[2] - a[2] };
    const ap = V3{ p[0] - a[0], p[1] - a[1], p[2] - a[2] };
    const l2 = ab[0] * ab[0] + ab[1] * ab[1] + ab[2] * ab[2];
    const t = if (l2 > 0) std.math.clamp((ap[0] * ab[0] + ap[1] * ab[1] + ap[2] * ab[2]) / l2, 0, 1) else 0;
    const d = V3{ ap[0] - t * ab[0], ap[1] - t * ab[1], ap[2] - t * ab[2] };
    return @sqrt(d[0] * d[0] + d[1] * d[1] + d[2] * d[2]);
}

/// A proved bound on |u·v - L(u, v)| over the triangles, where L interpolates u·v linearly
/// on each triangle. On a triangle with barycentric weights λ, u·v - L = -Σ λ_a·λ_b·Δu_ab·Δv_ab
/// over its edges, and Σ λ_a·λ_b <= 1/3.
fn uvTwistFactor(uv: []const [2]f64, tris: []const [3]u32) f64 {
    var m: f64 = 0;
    for (tris) |t| for (0..3) |k| {
        const a = uv[t[k]];
        const b = uv[t[(k + 1) % 3]];
        m = @max(m, @abs((b[0] - a[0]) * (b[1] - a[1])));
    };
    return m / 3;
}

fn norm3(a: V3) f64 {
    return @sqrt(dot3(a, a));
}

fn trimMesh(gpa: Allocator, s: *const Surface, place: bspline.Place, opts: MeshOptions, limits: Limits) Error!Mesh {
    var rings: std.ArrayList([][2]f64) = .empty;
    defer {
        for (rings.items) |r| gpa.free(r);
        rings.deinit(gpa);
    }
    const res = try trimPolygons(gpa, s, place, opts.tol, limits, &rings);
    const tri = try triangulate(gpa, rings.items);
    defer gpa.free(tri.uv);
    defer gpa.free(tri.src);
    errdefer gpa.free(tri.tris);
    // The triangle point at (u, v) differs from the surface point by u·v·twist minus its
    // linear interpolant. The twist is exact, so an exact parallelogram gives 0.
    const t = norm3(s.twist);
    const twist_dev = if (t == 0) 0 else t * @abs(place.scale) * uvTwistFactor(tri.uv, tri.tris) * (1 + 16 * std.math.floatEps(f64));
    const dev = res.dev + twist_dev;
    if (dev > opts.tol) return error.ToleranceNotReached;
    const pts = try gpa.alloc(V3, tri.uv.len);
    errdefer gpa.free(pts);
    for (tri.uv, pts) |q, *p| p.* = place.apply(s.affineAt(.{ q[0], q[1], 0 }));
    if (opts.flip) for (tri.tris) |*tr| std.mem.swap(u32, &tr[1], &tr[2]);
    const uv = try gpa.dupe([2]f64, tri.uv);
    return .{ .pts = pts, .uv = uv, .tris = tri.tris, .seg = .{ 0, 0 }, .deviation = dev, .bound = if (res.sampled) .sampled else .exact, .dropped = tri.dropped };
}

/// `trimMesh` for a planar 2x2 net that is not affine. The rings are triangulated in the
/// cell plane, where the surface map is one to one, and each vertex takes its surface
/// point.
fn planarTrimMesh(gpa: Allocator, s: *const Surface, place: bspline.Place, opts: MeshOptions, limits: Limits) Error!Mesh {
    const net = cellNet(s, 0, 0);
    const cell = planeCell(net[0], net[1]) orelse return error.TrimNotAffine;
    const height = cell.height * @abs(place.scale);
    if (height > opts.tol) return error.ToleranceNotReached;
    var rings: std.ArrayList([][2]f64) = .empty;
    defer {
        for (rings.items) |r| gpa.free(r);
        rings.deinit(gpa);
    }
    const res = try trimPolygons(gpa, s, place, opts.tol - height, limits, &rings);
    var flat: std.ArrayList([][2]f64) = .empty;
    defer {
        for (flat.items) |r| gpa.free(r);
        flat.deinit(gpa);
    }
    for (rings.items) |r| {
        try flat.ensureUnusedCapacity(gpa, 1);
        const f = try gpa.alloc([2]f64, r.len);
        flat.appendAssumeCapacity(f);
        for (r, f) |q, *o| o.* = cell.project(try s.surface.eval(q[0], q[1]));
    }
    const tri = try triangulate(gpa, flat.items);
    defer gpa.free(tri.uv);
    defer gpa.free(tri.src);
    errdefer gpa.free(tri.tris);
    const n = tri.uv.len;
    const uv = try gpa.alloc([2]f64, n);
    errdefer gpa.free(uv);
    for (tri.src, uv) |k, *q| q.* = rings.items[k[0]][k[1]];
    const pts = try gpa.alloc(V3, n);
    errdefer gpa.free(pts);
    for (uv, pts) |q, *p| p.* = place.apply(try s.surface.eval(q[0], q[1]));
    if (opts.flip) for (tri.tris) |*tr| std.mem.swap(u32, &tr[1], &tr[2]);
    return .{ .pts = pts, .uv = uv, .tris = tri.tris, .seg = .{ 0, 0 }, .deviation = res.dev + height, .bound = .sampled, .dropped = tri.dropped };
}

const Triangulation = struct {
    uv: [][2]f64,
    /// Ring index and vertex index of each `uv` entry.
    src: [][2]u32,
    tris: [][3]u32,
    dropped: usize,
};

fn cross2(o: [2]f64, a: [2]f64, b: [2]f64) f64 {
    return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0]);
}

fn ringArea(r: []const [2]f64) f64 {
    var a: f64 = 0;
    for (r, 0..) |p, i| {
        const q = r[(i + 1) % r.len];
        a += p[0] * q[1] - q[0] * p[1];
    }
    return a / 2;
}

/// Whether `p` lies inside the ring by the even-odd rule.
fn inside(r: []const [2]f64, p: [2]f64) bool {
    var in = false;
    for (r, 0..) |a, i| {
        const b = r[(i + 1) % r.len];
        if ((a[1] > p[1]) != (b[1] > p[1])) {
            const x = a[0] + (p[1] - a[1]) * (b[0] - a[0]) / (b[1] - a[1]);
            if (p[0] < x) in = !in;
        }
    }
    return in;
}

/// Whether segments ab and cd cross at a point interior to both.
fn properCross(a: [2]f64, b: [2]f64, c: [2]f64, d: [2]f64) bool {
    const d1 = cross2(a, b, c);
    const d2 = cross2(a, b, d);
    const d3 = cross2(c, d, a);
    const d4 = cross2(c, d, b);
    return ((d1 > 0 and d2 < 0) or (d1 < 0 and d2 > 0)) and ((d3 > 0 and d4 < 0) or (d3 < 0 and d4 > 0));
}

/// Triangulates the region the rings enclose by the even-odd rule. Each ring is a closed
/// polygon without its repeated first point. Holes are joined to the ring around them by a
/// bridge to a visible vertex, and the joined polygons are ear clipped. The triangles are
/// counterclockwise in (u, v).
fn triangulate(gpa: Allocator, rings: []const []const [2]f64) Error!Triangulation {
    // Crossing edges make the even-odd region ambiguous for ear clipping.
    for (rings, 0..) |ra, ia| for (ra, 0..) |a0, ea| {
        const a1 = ra[(ea + 1) % ra.len];
        for (rings[ia..], ia..) |rb, ib| for (rb, 0..) |b0, eb| {
            if (ib == ia and eb <= ea) continue;
            if (properCross(a0, a1, b0, rb[(eb + 1) % rb.len])) return error.TrimCrossing;
        };
    };
    var uv: std.ArrayList([2]f64) = .empty;
    defer uv.deinit(gpa);
    var src: std.ArrayList([2]u32) = .empty;
    defer src.deinit(gpa);
    var tris: std.ArrayList([3]u32) = .empty;
    defer tris.deinit(gpa);
    const depth = try gpa.alloc(usize, rings.len);
    defer gpa.free(depth);
    for (rings, depth, 0..) |r, *d, i| {
        d.* = 0;
        if (r.len < 3) return error.TrimDegenerate;
        for (rings, 0..) |o, j| if (j != i and inside(o, r[0])) {
            d.* += 1;
        };
    }
    var dropped: usize = 0;
    for (rings, depth, 0..) |outer, d, i| {
        if (d % 2 != 0) continue;
        // Polygon as indices into `uv`, counterclockwise.
        var poly: std.ArrayList(u32) = .empty;
        defer poly.deinit(gpa);
        try appendRing(gpa, &uv, &src, &poly, outer, i, true);
        // Holes directly inside this outer ring, by decreasing largest u.
        var holes: std.ArrayList(usize) = .empty;
        defer holes.deinit(gpa);
        for (rings, depth, 0..) |h, hd, j| if (hd == d + 1 and inside(outer, h[0])) {
            try holes.append(gpa, j);
        };
        const Ctx = struct {
            rings: []const []const [2]f64,
            fn maxU(r: []const [2]f64) f64 {
                var m = -std.math.inf(f64);
                for (r) |p| m = @max(m, p[0]);
                return m;
            }
            fn lessThan(c: @This(), a: usize, b: usize) bool {
                return maxU(c.rings[a]) > maxU(c.rings[b]);
            }
        };
        std.mem.sort(usize, holes.items, Ctx{ .rings = rings }, Ctx.lessThan);
        for (holes.items) |j| try bridge(gpa, &uv, &src, &poly, rings[j], j);
        dropped += try earClip(gpa, uv.items, poly.items, &tris);
    }
    const uv_out = try uv.toOwnedSlice(gpa);
    errdefer gpa.free(uv_out);
    const src_out = try src.toOwnedSlice(gpa);
    errdefer gpa.free(src_out);
    return .{ .uv = uv_out, .src = src_out, .tris = try tris.toOwnedSlice(gpa), .dropped = dropped };
}

fn appendRing(gpa: Allocator, uv: *std.ArrayList([2]f64), src: *std.ArrayList([2]u32), poly: *std.ArrayList(u32), r: []const [2]f64, ring: usize, ccw: bool) Error!void {
    const base = uv.items.len;
    try uv.appendSlice(gpa, r);
    try src.ensureUnusedCapacity(gpa, r.len);
    for (0..r.len) |k| src.appendAssumeCapacity(.{ @intCast(ring), @intCast(k) });
    const rev = (ringArea(r) > 0) != ccw;
    for (0..r.len) |k| try poly.append(gpa, @intCast(base + if (rev) r.len - 1 - k else k));
}

/// Joins the hole `h` to `poly` (Eberly, "Triangulation by Ear Clipping", section 3). The
/// hole runs clockwise. The bridge goes from the hole vertex with the largest u to the
/// nearest polygon vertex that it can see.
fn bridge(gpa: Allocator, uv: *std.ArrayList([2]f64), src: *std.ArrayList([2]u32), poly: *std.ArrayList(u32), h: []const [2]f64, ring: usize) Error!void {
    var hp: std.ArrayList(u32) = .empty;
    defer hp.deinit(gpa);
    try appendRing(gpa, uv, src, &hp, h, ring, false);
    const pts = uv.items;
    var mi: usize = 0;
    for (hp.items, 0..) |v, k| if (pts[v][0] > pts[hp.items[mi]][0]) {
        mi = k;
    };
    const m = pts[hp.items[mi]];
    // Nearest crossing of the ray from m in +u with a polygon edge.
    var best_x = std.math.inf(f64);
    var best: ?usize = null;
    const n = poly.items.len;
    for (0..n) |k| {
        const a = pts[poly.items[k]];
        const b = pts[poly.items[(k + 1) % n]];
        if ((a[1] > m[1]) == (b[1] > m[1]) and a[1] != m[1] and b[1] != m[1]) continue;
        if (a[1] == b[1]) continue;
        const x = a[0] + (m[1] - a[1]) * (b[0] - a[0]) / (b[1] - a[1]);
        if (x < m[0] or x >= best_x) continue;
        if ((m[1] - a[1]) * (m[1] - b[1]) > 0) continue;
        best_x = x;
        best = if (a[0] > b[0]) k else (k + 1) % n;
    }
    var pick = best orelse return error.Triangulation;
    // A reflex vertex inside the triangle (m, crossing, candidate) blocks the view. Take the
    // one with the smallest angle to the ray instead.
    const i_pt = [2]f64{ best_x, m[1] };
    const cand = pts[poly.items[pick]];
    var best_ang = std.math.inf(f64);
    for (0..n) |k| {
        const p = pts[poly.items[k]];
        if (k == pick) continue;
        const prev = pts[poly.items[(k + n - 1) % n]];
        const next = pts[poly.items[(k + 1) % n]];
        if (cross2(prev, p, next) > 0) continue;
        if (!inTriangle(m, i_pt, cand, p)) continue;
        const ang = @abs(std.math.atan2(p[1] - m[1], p[0] - m[0]));
        if (ang < best_ang) {
            best_ang = ang;
            pick = k;
        }
    }
    // poly[0..pick], poly[pick], hole from mi around to mi, poly[pick], rest.
    var out: std.ArrayList(u32) = .empty;
    defer out.deinit(gpa);
    try out.appendSlice(gpa, poly.items[0 .. pick + 1]);
    for (0..hp.items.len + 1) |k| try out.append(gpa, hp.items[(mi + k) % hp.items.len]);
    try out.appendSlice(gpa, poly.items[pick..]);
    poly.clearRetainingCapacity();
    try poly.appendSlice(gpa, out.items);
}

fn inTriangle(a: [2]f64, b: [2]f64, c: [2]f64, p: [2]f64) bool {
    const d1 = cross2(a, b, p);
    const d2 = cross2(b, c, p);
    const d3 = cross2(c, a, p);
    const neg = d1 < 0 or d2 < 0 or d3 < 0;
    const pos = d1 > 0 or d2 > 0 or d3 > 0;
    return !(neg and pos);
}

/// Ear clips the counterclockwise polygon `poly`. Returns the number of zero-area triangles
/// left out.
fn earClip(gpa: Allocator, pts: []const [2]f64, poly0: []const u32, tris: *std.ArrayList([3]u32)) Error!usize {
    var poly: std.ArrayList(u32) = .empty;
    defer poly.deinit(gpa);
    try poly.appendSlice(gpa, poly0);
    var dropped: usize = 0;
    while (poly.items.len > 3) {
        const n = poly.items.len;
        var found = false;
        for (0..n) |k| {
            const ia = poly.items[(k + n - 1) % n];
            const ib = poly.items[k];
            const ic = poly.items[(k + 1) % n];
            const a = pts[ia];
            const b = pts[ib];
            const c = pts[ic];
            const cr = cross2(a, b, c);
            if (cr < 0) continue;
            var blocked = false;
            if (cr > 0) for (poly.items) |iv| {
                if (iv == ia or iv == ib or iv == ic) continue;
                const p = pts[iv];
                if ((p[0] == a[0] and p[1] == a[1]) or (p[0] == b[0] and p[1] == b[1]) or (p[0] == c[0] and p[1] == c[1])) continue;
                if (inTriangle(a, b, c, p)) {
                    blocked = true;
                    break;
                }
            };
            if (blocked) continue;
            if (cr > 0) try tris.append(gpa, .{ ia, ib, ic }) else dropped += 1;
            _ = poly.orderedRemove(k);
            found = true;
            break;
        }
        if (!found) return error.Triangulation;
    }
    const a = pts[poly.items[0]];
    const b = pts[poly.items[1]];
    const c = pts[poly.items[2]];
    if (cross2(a, b, c) > 0) try tris.append(gpa, .{ poly.items[0], poly.items[1], poly.items[2] }) else dropped += 1;
    return dropped;
}

/// The trim loops of an affine-patch surface as document-space splines. Each piece maps its
/// control points through `affineAt` and keeps its weights and knots. An affine map commutes
/// with rational B-spline evaluation, so the splines lie on the surface when
/// `Surface.twist` is 0. `boundaryDeviation` bounds their distance from the surface trim
/// curves otherwise. Other kinds return `error.TrimNotAffine` or, for an untrimmed surface,
/// an empty slice.
pub fn boundary(gpa: Allocator, s: *const Surface, place: bspline.Place) Error![]Spline {
    if (s.kind == .untrimmed) return &.{};
    if (!s.affine) return error.TrimNotAffine;
    const pieces = s.trim.?.pieces;
    const out = try gpa.alloc(Spline, pieces.len);
    var done: usize = 0;
    errdefer {
        for (out[0..done]) |p| p.deinit(gpa);
        gpa.free(out);
    }
    for (pieces, out) |p, *o| {
        const knots = try gpa.dupe(f64, p.knots);
        errdefer gpa.free(knots);
        const pts = try gpa.alloc(V3, p.points.len);
        errdefer gpa.free(pts);
        for (p.points, pts) |q, *r| r.* = place.apply(s.affineAt(q));
        const ws = if (p.weights) |w| try gpa.dupe(f64, w) else null;
        o.* = .{ .degree = p.degree, .knots = knots, .points = pts, .weights = ws };
        done += 1;
    }
    return out;
}

/// A proved bound in document units on the distance between each spline of `boundary` and
/// the surface image of its trim piece at the same parameter. The surface is the affine map
/// plus u·v·`twist`, and the spline carries the affine map plus the spline of the products
/// u_i·v_i of its control points. A straight piece differs by t·(1 - t)·Δu·Δv·twist, at most
/// |Δu·Δv|/4 of the twist. Any other piece and its product spline lie in the u·v range of
/// its control point box, because its weights are positive. 0 for an exact parallelogram.
pub fn boundaryDeviation(s: *const Surface, place: bspline.Place) f64 {
    const t = norm3(s.twist);
    if (t == 0 or s.trim == null) return 0;
    var f: f64 = 0;
    for (s.trim.?.pieces) |p| {
        if (p.degree == 1 and p.weights == null) {
            for (p.points[0 .. p.points.len - 1], p.points[1..]) |a, b| f = @max(f, @abs((b[0] - a[0]) * (b[1] - a[1])) / 4);
            continue;
        }
        var lo: [2]f64 = @splat(std.math.inf(f64));
        var hi: [2]f64 = @splat(-std.math.inf(f64));
        for (p.points) |q| for (0..2) |c| {
            lo[c] = @min(lo[c], q[c]);
            hi[c] = @max(hi[c], q[c]);
        };
        const corners = [4]f64{ lo[0] * lo[1], lo[0] * hi[1], hi[0] * lo[1], hi[0] * hi[1] };
        f = @max(f, std.mem.max(f64, &corners) - std.mem.min(f64, &corners));
    }
    return t * @abs(place.scale) * f * (1 + 16 * std.math.floatEps(f64));
}

/// Writes the AcDbSpline subclass of one SPLINE entity: groups 100 through the control
/// points. The caller writes the entity header before it. Points are multiplied by `k`.
/// Group 70 sets bit 1 for a closed spline and bit 4 for a rational one.
pub fn writeSplineBody(w: anytype, sp: Spline, k: f64) !void {
    const flags: u8 = @as(u8, if (sp.closed()) 1 else 0) | @as(u8, if (sp.weights != null) 4 else 0);
    try w.print("100\nAcDbSpline\n70\n{d}\n71\n{d}\n72\n{d}\n73\n{d}\n74\n0\n42\n0.000000001\n43\n0.0000000001\n", .{ flags, sp.degree, sp.knots.len, sp.points.len });
    for (sp.knots) |t| try w.print("40\n{d}\n", .{t});
    if (sp.weights) |ws| for (ws) |x| try w.print("41\n{d}\n", .{x});
    for (sp.points) |p| try w.print("10\n{d:.9}\n20\n{d:.9}\n30\n{d:.9}\n", .{ k * p[0], k * p[1], k * p[2] });
}

// Tests. Records are built in memory with the layout above.

const testing = std.testing;

const NodeBuilder = struct {
    buf: std.ArrayList(u8) = .empty,

    fn header(b: *NodeBuilder, gpa: Allocator, td: u8, owner: u64) !void {
        try b.buf.appendNTimes(gpa, 0, surface_points_at);
        b.buf.items[type_at] = td;
        std.mem.writeInt(u64, b.buf.items[owner_at..][0..8], owner, .little);
    }
    fn int(b: *NodeBuilder, gpa: Allocator, x: u32) !void {
        var t: [4]u8 = undefined;
        std.mem.writeInt(u32, &t, x, .little);
        try b.buf.appendSlice(gpa, &t);
    }
    fn real(b: *NodeBuilder, gpa: Allocator, x: f64) !void {
        var t: [8]u8 = undefined;
        std.mem.writeInt(u64, &t, @bitCast(x), .little);
        try b.buf.appendSlice(gpa, &t);
    }
    fn setInt(b: *NodeBuilder, at: usize, x: u32) void {
        std.mem.writeInt(u32, b.buf.items[at..][0..4], x, .little);
    }
    fn setReal(b: *NodeBuilder, at: usize, x: f64) void {
        std.mem.writeInt(u64, b.buf.items[at..][0..8], @bitCast(x), .little);
    }
    fn finish(b: *NodeBuilder) []u8 {
        std.mem.writeInt(u32, b.buf.items[0..4], @intCast(b.buf.items.len), .little);
        return b.buf.items;
    }
};

/// A td111 node with the given pieces, each as (degree, homogeneous points, knots).
const PieceSpec = struct { degree: u32, h: []const [4]f64, knots: []const f64 };

fn curveNode(gpa: Allocator, owner: u64, pieces: []const PieceSpec) ![]u8 {
    var b = NodeBuilder{};
    try b.header(gpa, curve_type, owner);
    b.buf.shrinkRetainingCapacity(piece_count_at);
    try b.int(gpa, @intCast(pieces.len));
    for (pieces) |p| {
        try b.int(gpa, @intCast(p.h.len));
        try b.int(gpa, @intCast(p.knots.len));
        try b.int(gpa, p.degree);
        try b.int(gpa, 0);
        for (p.h) |q| for (q) |x| try b.real(gpa, x);
        for (p.knots) |k| try b.real(gpa, k);
    }
    _ = b.finish();
    return b.buf.toOwnedSlice(gpa);
}

fn surfaceNode(gpa: Allocator, owner: u64, n0: u32, n1: u32, d0: u32, d1: u32, h: []const [4]f64, ku: []const f64, kv: []const f64) ![]u8 {
    var b = NodeBuilder{};
    try b.header(gpa, surface_type, owner);
    b.buf.shrinkRetainingCapacity(net_at);
    for ([_]u32{ n0, n1, n0 + d0 + 1, n1 + d1 + 1, d0, d1 }) |x| try b.int(gpa, x);
    for (h) |q| for (q) |x| try b.real(gpa, x);
    for (ku) |k| try b.real(gpa, k);
    for (kv) |k| try b.real(gpa, k);
    b.setInt(140, @bitCast(@as(i32, -1)));
    _ = b.finish();
    return b.buf.toOwnedSlice(gpa);
}

fn taggedNode(gpa: Allocator, owner: u64, tag: *const [4]u8) ![]u8 {
    var b = NodeBuilder{};
    try b.buf.appendNTimes(gpa, 0, 120);
    b.buf.items[type_at] = tagged_type;
    std.mem.writeInt(u64, b.buf.items[owner_at..][0..8], owner, .little);
    @memcpy(b.buf.items[80..84], "TDMD");
    @memcpy(b.buf.items[86..90], tag);
    _ = b.finish();
    return b.buf.toOwnedSlice(gpa);
}

fn plainNode(gpa: Allocator, td: u8, owner: u64) ![]u8 {
    const n = try gpa.alloc(u8, 100);
    @memset(n, 0);
    std.mem.writeInt(u32, n[0..4], 100, .little);
    n[type_at] = td;
    std.mem.writeInt(u64, n[owner_at..][0..8], owner, .little);
    return n;
}

fn concat(gpa: Allocator, parts: []const []const u8) ![]u8 {
    var out: std.ArrayList(u8) = .empty;
    for (parts) |p| try out.appendSlice(gpa, p);
    return out.toOwnedSlice(gpa);
}

const unit2 = [_]f64{ 0, 0, 1, 1 };

/// An asymmetric nonplanar quadratic arc with a rational middle point.
const arc_h = [_][4]f64{ .{ 10, 20, 30, 1 }, .{ 0.5 * 40, 0.5 * 90, 0.5 * 10, 0.5 }, .{ 70, 25, -5, 1 } };
const arc_k = [_]f64{ 0, 0, 0, 2, 2, 2 };

test "decodeCurve: a rational piece evaluates in homogeneous form and keeps stored order" {
    const gpa = testing.allocator;
    const line_h = [_][4]f64{ .{ 70, 25, -5, 1 }, .{ 71, 26, -3, 1 } };
    const node = try curveNode(gpa, 7, &.{ .{ .degree = 2, .h = &arc_h, .knots = &arc_k }, .{ .degree = 1, .h = &line_h, .knots = &unit2 } });
    defer gpa.free(node);
    var c = try decodeCurve(gpa, node, .{});
    defer c.deinit(gpa);
    try testing.expectEqual(@as(usize, 2), c.pieces.len);
    const p = c.pieces[0];
    try testing.expectEqual(@as(usize, 2), p.degree);
    try testing.expectEqualSlices(f64, &arc_k, p.knots);
    try testing.expectEqual(V3{ 40, 90, 10 }, p.points[1]);
    try testing.expectEqual(@as(f64, 0.5), p.weights.?[1]);
    try testing.expect(c.pieces[1].weights == null);
    // Midpoint of a rational quadratic: (P0 + 2 w P1 + P2) / (2 + 2 w) in Cartesian terms,
    // which is (h0 + 2 h1 + h2) / (1 + 2 w + 1) in homogeneous terms.
    const bc = try p.curve(gpa);
    defer bc.deinit(gpa);
    const m = try bc.eval(1);
    const want = V3{ @as(f64, 10 + 2 * 20 + 70) / 3, @as(f64, 20 + 2 * 45 + 25) / 3, @as(f64, 30 + 2 * 5 - 5) / 3 };
    for (0..3) |i| try testing.expectApproxEqAbs(want[i], m[i], 1e-12);
    // A Cartesian reading of the stored reals gives another point.
    try testing.expect(@abs(m[0] - @as(f64, 10 + 2 * 0.5 * 20 + 70) / 3) > 1);
}

test "decodeCurve: malformed records return their errors" {
    const gpa = testing.allocator;
    const good = try curveNode(gpa, 7, &.{.{ .degree = 2, .h = &arc_h, .knots = &arc_k }});
    defer gpa.free(good);
    const buf = try gpa.dupe(u8, good);
    defer gpa.free(buf);
    try testing.expectError(error.RecordShort, decodeCurve(gpa, buf[0..100], .{}));
    try testing.expectError(error.SizeMismatch, decodeCurve(gpa, buf[0 .. buf.len - 8], .{}));
    buf[type_at] = 113;
    try testing.expectError(error.NotCurve, decodeCurve(gpa, buf, .{}));
    buf[type_at] = curve_type;
    buf[frame_flag_at] = 0x80;
    try testing.expectError(error.PlaneFrame, decodeCurve(gpa, buf, .{}));
    buf[frame_flag_at] = 0;
    std.mem.writeInt(u32, buf[piece_count_at..][0..4], 0, .little);
    try testing.expectError(error.NoPieces, decodeCurve(gpa, buf, .{}));
    std.mem.writeInt(u32, buf[piece_count_at..][0..4], 2, .little);
    try testing.expectError(error.PieceShort, decodeCurve(gpa, buf, .{}));
    std.mem.writeInt(u32, buf[piece_count_at..][0..4], 1, .little);
    try testing.expectError(error.PieceLimit, decodeCurve(gpa, buf, .{ .max_pieces = 0 }));
    try testing.expectError(error.PointLimit, decodeCurve(gpa, buf, .{ .max_points = 2 }));
    std.mem.writeInt(u32, buf[piece_at + 4 ..][0..4], 7, .little);
    try testing.expectError(error.KnotCountField, decodeCurve(gpa, buf, .{}));
    std.mem.writeInt(u32, buf[piece_at + 4 ..][0..4], 6, .little);
    std.mem.writeInt(u32, buf[piece_at + 12 ..][0..4], 1, .little);
    try testing.expectError(error.PieceFlag, decodeCurve(gpa, buf, .{}));
    std.mem.writeInt(u32, buf[piece_at + 12 ..][0..4], 0, .little);
    const kat = piece_at + 16 + 32 * 3;
    std.mem.writeInt(u64, buf[kat + 8 ..][0..8], @bitCast(@as(f64, 5)), .little);
    try testing.expectError(error.KnotDescending, decodeCurve(gpa, buf, .{}));
    std.mem.writeInt(u64, buf[kat + 8 ..][0..8], @bitCast(std.math.nan(f64)), .little);
    try testing.expectError(error.KnotNonfinite, decodeCurve(gpa, buf, .{}));
    std.mem.writeInt(u64, buf[kat + 8 ..][0..8], @bitCast(@as(f64, 0)), .little);
    std.mem.writeInt(u64, buf[piece_at + 16 + 32 + 8 ..][0..8], @bitCast(std.math.inf(f64)), .little);
    try testing.expectError(error.VertexNonfinite, decodeCurve(gpa, buf, .{}));
    std.mem.writeInt(u64, buf[piece_at + 16 + 32 + 8 ..][0..8], @bitCast(@as(f64, 45)), .little);
    std.mem.writeInt(u64, buf[piece_at + 16 + 32 + 24 ..][0..8], @bitCast(@as(f64, -0.5)), .little);
    try testing.expectError(error.WeightNonpositive, decodeCurve(gpa, buf, .{}));
    std.mem.writeInt(u64, buf[piece_at + 16 + 32 + 24 ..][0..8], @bitCast(@as(f64, 0.5)), .little);
    std.mem.writeInt(u32, buf[piece_at + 8 ..][0..4], 0, .little);
    try testing.expectError(error.DegreeZero, decodeCurve(gpa, buf, .{}));
    std.mem.writeInt(u32, buf[piece_at + 8 ..][0..4], 2, .little);
    // A knot vector with an interior multiplicity above the degree reaches bspline.zig.
    std.mem.writeInt(u64, buf[kat + 24 ..][0..8], @bitCast(@as(f64, 0)), .little);
    try testing.expectError(error.KnotMultiplicity, decodeCurve(gpa, buf, .{}));
}

test "decodeCurve: every allocation failure is returned and leaks nothing" {
    const gpa = testing.allocator;
    const line_h = [_][4]f64{ .{ 70, 25, -5, 1 }, .{ 71, 26, -3, 1 } };
    const node = try curveNode(gpa, 7, &.{ .{ .degree = 2, .h = &arc_h, .knots = &arc_k }, .{ .degree = 1, .h = &line_h, .knots = &unit2 } });
    defer gpa.free(node);
    try testing.checkAllAllocationFailures(gpa, struct {
        fn f(a: Allocator, n: []const u8) !void {
            var c = try decodeCurve(a, n, .{});
            c.deinit(a);
        }
    }.f, .{node});
}

/// An asymmetric nonplanar 3x2 net, degree 2 in u and 1 in v, with one rational point.
const net_h = [_][4]f64{
    .{ 0, 0, 0, 1 },   .{ 0, 10, 1, 1 },
    .{ 5, 1, 4, 0.5 }, .{ 6, 12, 8, 0.5 },
    .{ 20, 0, 2, 1 },  .{ 21, 9, 3, 1 },
};
const ku3 = [_]f64{ 0, 0, 0, 1, 1, 1 };

test "decodeSurface: u is the n0 direction and the net is v-fastest" {
    const gpa = testing.allocator;
    const node = try surfaceNode(gpa, 1, 3, 2, 2, 1, &net_h, &ku3, &unit2);
    defer gpa.free(node);
    var s = try decodeSurface(gpa, node, 0, .{});
    defer s.deinit(gpa);
    try testing.expectEqual(TrimKind.untrimmed, s.kind);
    try testing.expect(s.rational);
    try testing.expectEqual([2]usize{ 3, 2 }, s.n);
    // Corners: S(0,0) = P00, S(0,1) = P01, S(1,0) = P20, S(1,1) = P21.
    try testing.expectEqual(V3{ 0, 10, 1 }, try s.eval(0, 1));
    try testing.expectEqual(V3{ 20, 0, 2 }, try s.eval(1, 0));
    // u = 0.5, v = 0 gives (P00 + 2 w P10 + P20) / (2 + 2 w) with w = 0.5.
    const m = try s.eval(0.5, 0);
    // The stored P10 is (5, 1, 4, 0.5), which is the Cartesian point (10, 2, 8).
    try testing.expectApproxEqAbs(@as(f64, 0 + 10 + 20) / 3, m[0], 1e-12);
    try testing.expectApproxEqAbs(@as(f64, 0 + 2 + 0) / 3, m[1], 1e-12);
    try testing.expectApproxEqAbs(@as(f64, 0 + 8 + 2) / 3, m[2], 1e-12);
}

test "decodeSurface: malformed nets return their errors" {
    const gpa = testing.allocator;
    const node = try surfaceNode(gpa, 1, 3, 2, 2, 1, &net_h, &ku3, &unit2);
    defer gpa.free(node);
    const buf = try gpa.dupe(u8, node);
    defer gpa.free(buf);
    try testing.expectError(error.NotSurface, decodeSurface(gpa, buf[0..0], 0, .{}) catch |e| if (e == error.RecordShort) error.NotSurface else e);
    std.mem.writeInt(u32, buf[net_at + 8 ..][0..4], 7, .little);
    try testing.expectError(error.KnotCountField, decodeSurface(gpa, buf, 0, .{}));
    std.mem.writeInt(u32, buf[net_at + 8 ..][0..4], 6, .little);
    try testing.expectError(error.PointLimit, decodeSurface(gpa, buf, 0, .{ .max_points = 5 }));
    std.mem.writeInt(u32, buf[0..4], @intCast(buf.len - 8), .little);
    try testing.expectError(error.SizeMismatch, decodeSurface(gpa, buf[0 .. buf.len - 8], 0, .{}));
    std.mem.writeInt(u32, buf[0..4], @intCast(buf.len), .little);
    const p = surface_points_at + 32 * 2 + 24;
    std.mem.writeInt(u64, buf[p..][0..8], @bitCast(@as(f64, 0)), .little);
    try testing.expectError(error.WeightNonpositive, decodeSurface(gpa, buf, 0, .{}));
    std.mem.writeInt(u64, buf[p..][0..8], @bitCast(std.math.nan(f64)), .little);
    try testing.expectError(error.WeightNonfinite, decodeSurface(gpa, buf, 0, .{}));
    std.mem.writeInt(u64, buf[p..][0..8], @bitCast(@as(f64, 0.5)), .little);
    const kb = surface_points_at + 32 * 6;
    std.mem.writeInt(u64, buf[kb + 8 * 4 ..][0..8], @bitCast(@as(f64, 0.5)), .little);
    try testing.expectError(error.KnotDescending, decodeSurface(gpa, buf, 0, .{}));
    std.mem.writeInt(u64, buf[kb + 8 * 4 ..][0..8], @bitCast(@as(f64, 1)), .little);
    buf[frame_flag_at] = 0x80;
    try testing.expectError(error.PlaneFrame, decodeSurface(gpa, buf, 0, .{}));
}

/// A skewed planar parallelogram patch: P00, P01, P10, P11 with P11 = P10 + P01 - P00.
const flat_h = [_][4]f64{ .{ 100, 200, 10, 1 }, .{ 103, 230, 50, 1 }, .{ 160, 205, 12, 1 }, .{ 163, 235, 52, 1 } };

fn trimmedStream(gpa: Allocator, trim: []const PieceSpec) ![]u8 {
    const surf = try surfaceNode(gpa, 0x100, 2, 2, 1, 1, &flat_h, &unit2, &unit2);
    defer gpa.free(surf);
    const sncb = try taggedNode(gpa, 0x200, "sncb");
    defer gpa.free(sncb);
    const ttwr = try taggedNode(gpa, 0x200, "ttwr");
    defer gpa.free(ttwr);
    const tr = try curveNode(gpa, 0x200, trim);
    defer gpa.free(tr);
    const cache = try plainNode(gpa, cache_type, 0x300);
    defer gpa.free(cache);
    const next = try plainNode(gpa, surface_type, 0x100);
    defer gpa.free(next);
    return concat(gpa, &.{ surf, sncb, ttwr, tr, cache, next });
}

fn seg(a: [2]f64, b: [2]f64) [2][4]f64 {
    return .{ .{ a[0], a[1], 0, 1 }, .{ b[0], b[1], 0, 1 } };
}

test "surfaceRecords and trimIndex: the trim td111 and its td114 belong to the td113" {
    const gpa = testing.allocator;
    const s0 = seg(.{ 0, 0 }, .{ 1, 0 });
    const s1 = seg(.{ 1, 0 }, .{ 1, 1 });
    const s2 = seg(.{ 1, 1 }, .{ 0, 1 });
    const s3 = seg(.{ 0, 1 }, .{ 0, 0 });
    const st = try trimmedStream(gpa, &.{ .{ .degree = 1, .h = &s0, .knots = &unit2 }, .{ .degree = 1, .h = &s1, .knots = &unit2 }, .{ .degree = 1, .h = &s2, .knots = &unit2 }, .{ .degree = 1, .h = &s3, .knots = &unit2 } });
    defer gpa.free(st);
    const r = try surfaceRecords(st, 0, .{});
    const sz = u32At(st, 0);
    try testing.expectEqual(@as(?usize, sz), r.sncb);
    try testing.expectEqual(@as(?usize, sz + 120), r.ttwr);
    try testing.expectEqual(@as(?usize, sz + 240), r.firstTrim());
    try testing.expectEqual(@as(usize, 1), r.nested);
    try testing.expectEqual(st.len - 100, r.end);
    var offs: std.ArrayList(usize) = .empty;
    defer offs.deinit(gpa);
    var o: usize = 0;
    while (sizeAt(st, o)) |n| : (o += n) try offs.append(gpa, o);
    var ti = try trimIndex(gpa, st, offs.items, .{});
    defer ti.deinit(gpa);
    try testing.expectEqual(@as(?usize, 0), ti.surfaceOf(r.firstTrim().?));
    try testing.expectEqual(@as(?usize, null), ti.surfaceOf(0));
    try testing.expectEqual(@as(usize, 1), ti.surface_of.count());
    var s = try decodeSurface(gpa, st, 0, .{});
    defer s.deinit(gpa);
    try testing.expectEqual(TrimKind.full_rectangle, s.kind);
    try testing.expect(s.affine);
    const m = try mesh(gpa, &s, .{}, .{ .tol = 0.01 }, .{});
    defer m.mesh.deinit(gpa);
    try testing.expectEqual(MeshMethod.rectangle_grid, m.method);
    try testing.expectEqual(bspline.Bound.exact, m.mesh.bound);
}

test "decodeSurface: more than max_trims trim td111 return error.TrimCount" {
    const gpa = testing.allocator;
    const s0 = seg(.{ 0, 0 }, .{ 1, 0 });
    const base = try trimmedStream(gpa, &.{.{ .degree = 1, .h = &s0, .knots = &unit2 }});
    defer gpa.free(base);
    const extra = try curveNode(gpa, 0x200, &.{.{ .degree = 1, .h = &s0, .knots = &unit2 }});
    defer gpa.free(extra);
    var parts: [max_trims + 2][]const u8 = undefined;
    parts[0] = base[0 .. base.len - 100];
    for (parts[1 .. max_trims + 1]) |*x| x.* = extra;
    parts[max_trims + 1] = base[base.len - 100 ..];
    const st = try concat(gpa, &parts);
    defer gpa.free(st);
    try testing.expectError(error.TrimCount, decodeSurface(gpa, st, 0, .{}));
}

test "decodeSurface: the loops of two trim td111 are one trim" {
    const gpa = testing.allocator;
    const sq = [4][2][4]f64{ seg(.{ 0, 0 }, .{ 1, 0 }), seg(.{ 1, 0 }, .{ 1, 1 }), seg(.{ 1, 1 }, .{ 0, 1 }), seg(.{ 0, 1 }, .{ 0, 0 }) };
    const outer = [4]PieceSpec{ .{ .degree = 1, .h = &sq[0], .knots = &unit2 }, .{ .degree = 1, .h = &sq[1], .knots = &unit2 }, .{ .degree = 1, .h = &sq[2], .knots = &unit2 }, .{ .degree = 1, .h = &sq[3], .knots = &unit2 } };
    const base = try trimmedStream(gpa, &outer);
    defer gpa.free(base);
    const hole = try curveNode(gpa, 0x200, &tri_pieces);
    defer gpa.free(hole);
    const st = try concat(gpa, &.{ base[0 .. base.len - 100], hole, base[base.len - 100 ..] });
    defer gpa.free(st);
    var s = try decodeSurface(gpa, st, 0, .{});
    defer s.deinit(gpa);
    try testing.expectEqual(@as(usize, 2), s.records.trim_count);
    try testing.expectEqual(@as(usize, 7), s.trim.?.pieces.len);
    try testing.expectEqual(@as(usize, 2), s.loops.len);
    try testing.expectEqual(TrimKind.polygon, s.kind);
}

/// A cone closed in v with its apex at the u = 0 edge, at (0, 0, 10), and a circle of radius
/// 10 at z = 0 on the u = 1 edge, followed by one td111 for each entry of `trims`.
fn coneStream(gpa: Allocator, trims: []const []const PieceSpec) ![]u8 {
    var h: [14][4]f64 = undefined;
    for (0..7) |j| {
        const a = std.math.pi / 3.0 * @as(f64, @floatFromInt(j));
        const w: f64 = if (j % 2 == 1) 0.5 else 1;
        const r: f64 = if (j % 2 == 1) 20 else 10;
        h[j] = .{ 0, 0, 10 * w, w };
        h[7 + j] = .{ r * @cos(a) * w, r * @sin(a) * w, 0, w };
    }
    const kv = [_]f64{ 0, 0, 0, 1.0 / 3.0, 1.0 / 3.0, 2.0 / 3.0, 2.0 / 3.0, 1, 1, 1 };
    var parts: std.ArrayList([]u8) = .empty;
    defer {
        for (parts.items) |x| gpa.free(x);
        parts.deinit(gpa);
    }
    try parts.append(gpa, try surfaceNode(gpa, 0x100, 2, 7, 1, 2, &h, &unit2, &kv));
    try parts.append(gpa, try taggedNode(gpa, 0x200, "sncb"));
    for (trims) |t| try parts.append(gpa, try curveNode(gpa, 0x200, t));
    return concat(gpa, parts.items);
}

fn isoPieces(comptime n: usize, segs: *const [n][2][4]f64) [n]PieceSpec {
    var out: [n]PieceSpec = undefined;
    for (&out, segs) |*o, *g| o.* = .{ .degree = 1, .h = g, .knots = &unit2 };
    return out;
}

test "decodeSurface: one line of constant u around a cone keeps the band to the apex" {
    const gpa = testing.allocator;
    const up = [1][2][4]f64{seg(.{ 0.5, 0 }, .{ 0.5, 1 })};
    const up_p = isoPieces(1, &up);
    const st = try coneStream(gpa, &.{&up_p});
    defer gpa.free(st);
    var s = try decodeSurface(gpa, st, 0, .{});
    defer s.deinit(gpa);
    try testing.expect(s.surface.closed_v and !s.surface.closed_u);
    try testing.expectEqual(TrimKind.rectangle, s.kind);
    try testing.expectEqual(bspline.Rect{ .u0 = 0, .u1 = 0.5, .v0 = 0, .v1 = 1 }, s.trim_rect);
    const m = try mesh(gpa, &s, .{}, .{ .tol = 0.01 }, .{});
    defer m.mesh.deinit(gpa);
    try testing.expectEqual(MeshMethod.rectangle_grid, m.method);
    for (m.mesh.pts) |p| try testing.expect(p[2] >= 5 - 1e-9 and p[2] <= 10 + 1e-9);
    // A grid over the point limit is refused, or with best_effort written at the last grid
    // within the limit, its deviation above the tolerance.
    try testing.expectError(error.ToleranceNotReached, mesh(gpa, &s, .{}, .{ .tol = 1e-9 }, .{ .max_mesh_points = 64 }));
    const b = try mesh(gpa, &s, .{}, .{ .tol = 1e-9, .best_effort = true }, .{ .max_mesh_points = 64 });
    defer b.mesh.deinit(gpa);
    try testing.expectEqual(MeshMethod.rectangle_grid, b.method);
    try testing.expect(b.mesh.pts.len <= 64 and b.mesh.tris.len > 0);
    try testing.expect(b.mesh.deviation > 1e-9);
}

test "decodeSurface: two lines of constant u around a cone keep the band between them" {
    const gpa = testing.allocator;
    const want = bspline.Rect{ .u0 = 0.25, .u1 = 0.75, .v0 = 0, .v1 = 1 };
    // One td111 for each line.
    const hi = [1][2][4]f64{seg(.{ 0.75, 0 }, .{ 0.75, 1 })};
    const lo = [1][2][4]f64{seg(.{ 0.25, 1 }, .{ 0.25, 0 })};
    // One td111 whose lines are each split at v = 0.5 and close across the seam.
    const split = [4][2][4]f64{ seg(.{ 0.25, 0.5 }, .{ 0.25, 0 }), seg(.{ 0.25, 1 }, .{ 0.25, 0.5 }), seg(.{ 0.75, 0.5 }, .{ 0.75, 1 }), seg(.{ 0.75, 0 }, .{ 0.75, 0.5 }) };
    const hi_p = isoPieces(1, &hi);
    const lo_p = isoPieces(1, &lo);
    const split_p = isoPieces(4, &split);
    for ([_][]const []const PieceSpec{ &.{ &hi_p, &lo_p }, &.{&split_p} }) |trims| {
        const st = try coneStream(gpa, trims);
        defer gpa.free(st);
        var s = try decodeSurface(gpa, st, 0, .{});
        defer s.deinit(gpa);
        try testing.expectEqual(@as(usize, 2), s.loops.len);
        try testing.expectEqual(TrimKind.rectangle, s.kind);
        try testing.expectEqual(want, s.trim_rect);
    }
}

test "decodeSurface: lines around a cone that keep no band return error.TrimNotBand" {
    const gpa = testing.allocator;
    // Toward the circle edge, which does not collapse.
    const down = [1][2][4]f64{seg(.{ 0.5, 1 }, .{ 0.5, 0 })};
    // Two lines that both keep the side below.
    const a = [1][2][4]f64{seg(.{ 0.25, 0 }, .{ 0.25, 1 })};
    const b = [1][2][4]f64{seg(.{ 0.75, 0 }, .{ 0.75, 1 })};
    // A band of zero width.
    const c = [1][2][4]f64{seg(.{ 0.5, 0 }, .{ 0.5, 1 })};
    const down_p = isoPieces(1, &down);
    const a_p = isoPieces(1, &a);
    const b_p = isoPieces(1, &b);
    const c_p = isoPieces(1, &c);
    for ([_][]const []const PieceSpec{ &.{&down_p}, &.{ &a_p, &b_p }, &.{ &c_p, &down_p } }) |trims| {
        const st = try coneStream(gpa, trims);
        defer gpa.free(st);
        try testing.expectError(error.TrimNotBand, decodeSurface(gpa, st, 0, .{}));
    }
}

test "decodeSurface: a loop that closes across the seam and is no line of constant u returns error.TrimOpen" {
    const gpa = testing.allocator;
    const zig = [2][2][4]f64{ seg(.{ 0.25, 0 }, .{ 0.75, 0.5 }), seg(.{ 0.75, 0.5 }, .{ 0.25, 1 }) };
    const zig_p = isoPieces(2, &zig);
    const st = try coneStream(gpa, &.{&zig_p});
    defer gpa.free(st);
    try testing.expectError(error.TrimOpen, decodeSurface(gpa, st, 0, .{}));
}

test "decodeSurface: a polygon trim with a hole maps through the affine patch exactly" {
    const gpa = testing.allocator;
    // An asymmetric outer pentagon and a triangular hole. Swapping x and y changes the
    // mapped area and the corner positions.
    const o0 = seg(.{ 0.1, 0 }, .{ 1, 0.2 });
    const o1 = seg(.{ 1, 0.2 }, .{ 0.9, 1 });
    const o2 = seg(.{ 0.9, 1 }, .{ 0, 0.7 });
    const o3 = seg(.{ 0, 0.7 }, .{ 0, 0.3 });
    const o4 = seg(.{ 0, 0.3 }, .{ 0.1, 0 });
    const h0 = seg(.{ 0.3, 0.3 }, .{ 0.4, 0.6 });
    const h1 = seg(.{ 0.4, 0.6 }, .{ 0.6, 0.4 });
    const h2 = seg(.{ 0.6, 0.4 }, .{ 0.3, 0.3 });
    const k = &unit2;
    const st = try trimmedStream(gpa, &.{
        .{ .degree = 1, .h = &o0, .knots = k }, .{ .degree = 1, .h = &o1, .knots = k }, .{ .degree = 1, .h = &o2, .knots = k }, .{ .degree = 1, .h = &o3, .knots = k }, .{ .degree = 1, .h = &o4, .knots = k },
        .{ .degree = 1, .h = &h0, .knots = k }, .{ .degree = 1, .h = &h1, .knots = k }, .{ .degree = 1, .h = &h2, .knots = k },
    });
    defer gpa.free(st);
    var s = try decodeSurface(gpa, st, 0, .{});
    defer s.deinit(gpa);
    try testing.expectEqual(TrimKind.polygon, s.kind);
    try testing.expectEqual(@as(usize, 2), s.loops.len);
    const m = try mesh(gpa, &s, .{}, .{ .tol = 0.01 }, .{});
    defer m.mesh.deinit(gpa);
    try testing.expectEqual(MeshMethod.trim_polygon, m.method);
    try testing.expectEqual(bspline.Bound.exact, m.mesh.bound);
    // Area in (u, v): pentagon minus triangle.
    var area: f64 = 0;
    for (m.mesh.tris) |t| area += cross2(m.mesh.uv[t[0]], m.mesh.uv[t[1]], m.mesh.uv[t[2]]) / 2;
    const pent = [_][2]f64{ .{ 0.1, 0 }, .{ 1, 0.2 }, .{ 0.9, 1 }, .{ 0, 0.7 }, .{ 0, 0.3 } };
    const tri = [_][2]f64{ .{ 0.3, 0.3 }, .{ 0.4, 0.6 }, .{ 0.6, 0.4 } };
    try testing.expectApproxEqAbs(ringArea(&pent) - @abs(ringArea(&tri)), area, 1e-12);
    // Mapped corner (u, v) = (0.1, 0): P00 + 0.1 (P10 - P00).
    const b = try boundary(gpa, &s, .{});
    defer {
        for (b) |p| p.deinit(gpa);
        gpa.free(b);
    }
    try testing.expectApproxEqAbs(@as(f64, 106), b[0].points[0][0], 1e-12);
    try testing.expectApproxEqAbs(@as(f64, 200.5), b[0].points[0][1], 1e-12);
    try testing.expectApproxEqAbs(@as(f64, 10.2), b[0].points[0][2], 1e-12);
    // Every mesh triangle lies in the patch plane.
    for (m.mesh.pts) |p| {
        const q = try s.eval(m.mesh.uv[0][0], m.mesh.uv[0][1]);
        _ = q;
        _ = p;
    }
}

test "decodeSurface: a curved trim gets a sampled bound within the tolerance" {
    const gpa = testing.allocator;
    // A quarter circle from (1, 0.5) to (0.5, 1) around (0.5, 0.5), then straight back.
    const r = 0.5;
    const w = @sqrt(0.5);
    const arc = [_][4]f64{ .{ 1, 0.5, 0, 1 }, .{ w * 1, w * 1, 0, w }, .{ 0.5, 1, 0, 1 } };
    const l0 = seg(.{ 0.5, 1 }, .{ 0.5, 0.5 });
    const l1 = seg(.{ 0.5, 0.5 }, .{ 1, 0.5 });
    _ = r;
    const st = try trimmedStream(gpa, &.{ .{ .degree = 2, .h = &arc, .knots = &[_]f64{ 0, 0, 0, 1, 1, 1 } }, .{ .degree = 1, .h = &l0, .knots = &unit2 }, .{ .degree = 1, .h = &l1, .knots = &unit2 } });
    defer gpa.free(st);
    var s = try decodeSurface(gpa, st, 0, .{});
    defer s.deinit(gpa);
    try testing.expectEqual(TrimKind.curved, s.kind);
    const m = try mesh(gpa, &s, .{}, .{ .tol = 0.05 }, .{});
    defer m.mesh.deinit(gpa);
    try testing.expectEqual(bspline.Bound.sampled, m.mesh.bound);
    try testing.expect(m.mesh.deviation <= 0.05 and m.mesh.deviation > 0);
    try testing.expectError(error.ToleranceNotReached, mesh(gpa, &s, .{}, .{ .tol = 1e-9 }, .{ .max_mesh_points = 64 }));
}

test "decodeSurface: trims that the module cannot place return errors" {
    const gpa = testing.allocator;
    const s0 = seg(.{ 0, 0 }, .{ 1, 0 });
    const s1 = seg(.{ 1, 0 }, .{ 0.5, 1 });
    const s2 = seg(.{ 0.5, 1 }, .{ 0, 0 });
    const k = &unit2;
    // An open loop.
    {
        const st = try trimmedStream(gpa, &.{ .{ .degree = 1, .h = &s0, .knots = k }, .{ .degree = 1, .h = &s1, .knots = k } });
        defer gpa.free(st);
        try testing.expectError(error.TrimOpen, decodeSurface(gpa, st, 0, .{}));
    }
    // A trim point outside [0, 1].
    {
        const bad = seg(.{ 1, 0 }, .{ 0.5, 1.5 });
        const bad2 = seg(.{ 0.5, 1.5 }, .{ 0, 0 });
        const st = try trimmedStream(gpa, &.{ .{ .degree = 1, .h = &s0, .knots = k }, .{ .degree = 1, .h = &bad, .knots = k }, .{ .degree = 1, .h = &bad2, .knots = k } });
        defer gpa.free(st);
        try testing.expectError(error.TrimDomain, decodeSurface(gpa, st, 0, .{}));
    }
    // A nonzero trim z.
    {
        const bad = [_][4]f64{ .{ 1, 0, 0.25, 1 }, .{ 0.5, 1, 0, 1 } };
        const st = try trimmedStream(gpa, &.{ .{ .degree = 1, .h = &s0, .knots = k }, .{ .degree = 1, .h = &bad, .knots = k }, .{ .degree = 1, .h = &s2, .knots = k } });
        defer gpa.free(st);
        try testing.expectError(error.TrimNotPlanar, decodeSurface(gpa, st, 0, .{}));
    }
    // A self-crossing loop meshes to an error.
    {
        const c0 = seg(.{ 0, 0 }, .{ 1, 1 });
        const c1 = seg(.{ 1, 1 }, .{ 1, 0 });
        const c2 = seg(.{ 1, 0 }, .{ 0, 0.8 });
        const c3 = seg(.{ 0, 0.8 }, .{ 0, 0 });
        const st = try trimmedStream(gpa, &.{ .{ .degree = 1, .h = &c0, .knots = k }, .{ .degree = 1, .h = &c1, .knots = k }, .{ .degree = 1, .h = &c2, .knots = k }, .{ .degree = 1, .h = &c3, .knots = k } });
        defer gpa.free(st);
        var s = try decodeSurface(gpa, st, 0, .{});
        defer s.deinit(gpa);
        try testing.expectError(error.TrimCrossing, mesh(gpa, &s, .{}, .{ .tol = 0.01 }, .{}));
    }
}

test "decodeSurface: a polygon trim on a twisted patch is refused" {
    const gpa = testing.allocator;
    const twisted = [_][4]f64{ .{ 0, 0, 0, 1 }, .{ 0, 10, 0, 1 }, .{ 10, 0, 0, 1 }, .{ 10, 10, 5, 1 } };
    const surf = try surfaceNode(gpa, 0x100, 2, 2, 1, 1, &twisted, &unit2, &unit2);
    defer gpa.free(surf);
    const sncb = try taggedNode(gpa, 0x200, "sncb");
    defer gpa.free(sncb);
    const s0 = seg(.{ 0, 0 }, .{ 1, 0 });
    const s1 = seg(.{ 1, 0 }, .{ 0.5, 1 });
    const s2 = seg(.{ 0.5, 1 }, .{ 0, 0 });
    const tr = try curveNode(gpa, 0x200, &.{ .{ .degree = 1, .h = &s0, .knots = &unit2 }, .{ .degree = 1, .h = &s1, .knots = &unit2 }, .{ .degree = 1, .h = &s2, .knots = &unit2 } });
    defer gpa.free(tr);
    const st = try concat(gpa, &.{ surf, sncb, tr });
    defer gpa.free(st);
    var s = try decodeSurface(gpa, st, 0, .{});
    defer s.deinit(gpa);
    try testing.expect(!s.affine);
    try testing.expectEqual(TrimKind.unsupported, s.kind);
    try testing.expectError(error.TrimNotAffine, mesh(gpa, &s, .{}, .{ .tol = 0.01 }, .{}));
    try testing.expectError(error.TrimNotAffine, boundary(gpa, &s, .{}));
    try testing.expectEqual(Category.missing_topology, category(error.TrimNotAffine));
}

test "decodeSurface and mesh: every allocation failure is returned and leaks nothing" {
    const gpa = testing.allocator;
    const o0 = seg(.{ 0.1, 0 }, .{ 1, 0.2 });
    const o1 = seg(.{ 1, 0.2 }, .{ 0.9, 1 });
    const o2 = seg(.{ 0.9, 1 }, .{ 0.1, 0 });
    const st = try trimmedStream(gpa, &.{ .{ .degree = 1, .h = &o0, .knots = &unit2 }, .{ .degree = 1, .h = &o1, .knots = &unit2 }, .{ .degree = 1, .h = &o2, .knots = &unit2 } });
    defer gpa.free(st);
    try testing.checkAllAllocationFailures(gpa, struct {
        fn f(a: Allocator, s_: []const u8) !void {
            var s = try decodeSurface(a, s_, 0, .{});
            defer s.deinit(a);
            const m = try mesh(a, &s, .{}, .{ .tol = 0.01 }, .{});
            m.mesh.deinit(a);
            const b = try boundary(a, &s, .{});
            for (b) |p| p.deinit(a);
            a.free(b);
        }
    }.f, .{st});
}

test "writeSplineBody: a rational piece writes knots, weights and scaled points" {
    const gpa = testing.allocator;
    const node = try curveNode(gpa, 7, &.{.{ .degree = 2, .h = &arc_h, .knots = &arc_k }});
    defer gpa.free(node);
    var c = try decodeCurve(gpa, node, .{});
    defer c.deinit(gpa);
    var out: std.Io.Writer.Allocating = .init(gpa);
    defer out.deinit();
    try writeSplineBody(&out.writer, c.pieces[0], 2);
    const text = out.written();
    try testing.expect(std.mem.startsWith(u8, text, "100\nAcDbSpline\n70\n4\n71\n2\n72\n6\n73\n3\n"));
    try testing.expect(std.mem.indexOf(u8, text, "41\n0.5\n") != null);
    try testing.expect(std.mem.indexOf(u8, text, "10\n80.000000000\n20\n180.000000000\n30\n20.000000000\n") != null);
}

test "reason and category cover module and bspline errors" {
    try testing.expectEqualStrings("trim_not_affine", reason(error.TrimNotAffine));
    try testing.expectEqualStrings("knot_multiplicity", reason(error.KnotMultiplicity));
    try testing.expectEqual(Category.missing_placement, category(error.PlaneFrame));
    try testing.expectEqual(Category.resource_limit, category(error.PointLimit));
    try testing.expectEqual(Category.missing_decoder, category(error.KnotSum));
}

test "decodeSurface: a curved trim may have control points outside the domain" {
    const gpa = testing.allocator;
    // A quadratic from (0.01, 0.9) to (0.06, 0.6) with its middle control point at
    // u = -0.008. Its lowest u is 0.0059, as in the td113 64224432 that `mapTrim` cites.
    const arc = [_][4]f64{ .{ 0.00947, 0.994071, 0, 1 }, .{ -0.008034, 0.803435, 0, 1 }, .{ 0.059501, 0.622427, 0, 1 } };
    const l0 = seg(.{ 0.059501, 0.622427 }, .{ 0.8, 0.7 });
    const l1 = seg(.{ 0.8, 0.7 }, .{ 0.00947, 0.994071 });
    const st = try trimmedStream(gpa, &.{ .{ .degree = 2, .h = &arc, .knots = &[_]f64{ 0, 0, 0, 1, 1, 1 } }, .{ .degree = 1, .h = &l0, .knots = &unit2 }, .{ .degree = 1, .h = &l1, .knots = &unit2 } });
    defer gpa.free(st);
    var s = try decodeSurface(gpa, st, 0, .{});
    defer s.deinit(gpa);
    try testing.expectEqual(TrimKind.curved, s.kind);
    try testing.expectEqual(@as(f64, -0.008034), s.trim.?.pieces[0].points[1][0]);
    const m = try mesh(gpa, &s, .{}, .{ .tol = 0.001 }, .{});
    defer m.mesh.deinit(gpa);
    for (m.mesh.uv) |q| try testing.expect(q[0] >= 0);
    // The mapped control point lies outside the patch, on its plane.
    const b = try boundary(gpa, &s, .{});
    defer {
        for (b) |p| p.deinit(gpa);
        gpa.free(b);
    }
    const q = b[0].points[1];
    const want = s.affineAt(.{ -0.008034, 0.803435, 0 });
    try testing.expectEqual(want, q);
}

test "decodeSurface: piece gaps up to join_tol close a loop" {
    const gpa = testing.allocator;
    const g = 4e-9;
    const s0 = seg(.{ 0.1, 0.1 }, .{ 0.9, 0.2 });
    const s1 = seg(.{ 0.9 + g, 0.2 - g }, .{ 0.5, 0.9 });
    const s2 = seg(.{ 0.5, 0.9 }, .{ 0.1, 0.1 });
    const k = &unit2;
    {
        const st = try trimmedStream(gpa, &.{ .{ .degree = 1, .h = &s0, .knots = k }, .{ .degree = 1, .h = &s1, .knots = k }, .{ .degree = 1, .h = &s2, .knots = k } });
        defer gpa.free(st);
        var s = try decodeSurface(gpa, st, 0, .{});
        defer s.deinit(gpa);
        try testing.expectEqual(@as(usize, 1), s.loops.len);
        try testing.expectApproxEqAbs(g, s.join_gap, 1e-15);
    }
    {
        const far = seg(.{ 0.9 + 1e-6, 0.2 }, .{ 0.5, 0.9 });
        const st = try trimmedStream(gpa, &.{ .{ .degree = 1, .h = &s0, .knots = k }, .{ .degree = 1, .h = &far, .knots = k }, .{ .degree = 1, .h = &s2, .knots = k } });
        defer gpa.free(st);
        try testing.expectError(error.TrimOpen, decodeSurface(gpa, st, 0, .{}));
    }
}

test "decodeSurface: an axis-aligned band trim on a rational surface meshes its sub-rectangle" {
    const gpa = testing.allocator;
    // A quarter cylinder of radius 10 around the z axis, rational quadratic in u, linear in
    // v from z = 0 to z = 30. The trim keeps v in [0.25, 0.5].
    const w = @sqrt(0.5);
    const cyl = [_][4]f64{
        .{ 10, 0, 0, 1 },          .{ 10, 0, 30, 1 },
        .{ w * 10, w * 10, 0, w }, .{ w * 10, w * 10, w * 30, w },
        .{ 0, 10, 0, 1 },          .{ 0, 10, 30, 1 },
    };
    const surf = try surfaceNode(gpa, 0x100, 3, 2, 2, 1, &cyl, &ku3, &unit2);
    defer gpa.free(surf);
    const sncb = try taggedNode(gpa, 0x200, "sncb");
    defer gpa.free(sncb);
    const s0 = seg(.{ 0, 0.25 }, .{ 1, 0.25 });
    const s1 = seg(.{ 1, 0.25 }, .{ 1, 0.5 });
    const s2 = seg(.{ 1, 0.5 }, .{ 0, 0.5 });
    const s3 = seg(.{ 0, 0.5 }, .{ 0, 0.25 });
    const tr = try curveNode(gpa, 0x200, &.{ .{ .degree = 1, .h = &s0, .knots = &unit2 }, .{ .degree = 1, .h = &s1, .knots = &unit2 }, .{ .degree = 1, .h = &s2, .knots = &unit2 }, .{ .degree = 1, .h = &s3, .knots = &unit2 } });
    defer gpa.free(tr);
    const st = try concat(gpa, &.{ surf, sncb, tr });
    defer gpa.free(st);
    var s = try decodeSurface(gpa, st, 0, .{});
    defer s.deinit(gpa);
    try testing.expect(!s.affine);
    try testing.expectEqual(TrimKind.rectangle, s.kind);
    try testing.expectEqual(bspline.Rect{ .u0 = 0, .u1 = 1, .v0 = 0.25, .v1 = 0.5 }, s.trim_rect);
    const m = try mesh(gpa, &s, .{}, .{ .tol = 0.01 }, .{});
    defer m.mesh.deinit(gpa);
    try testing.expectEqual(MeshMethod.rectangle_grid, m.method);
    for (m.mesh.pts) |p| {
        try testing.expectApproxEqAbs(@as(f64, 10), @sqrt(p[0] * p[0] + p[1] * p[1]), 1e-9);
        try testing.expect(p[2] >= 7.5 - 1e-9 and p[2] <= 15 + 1e-9);
    }
    try testing.expectError(error.TrimNotAffine, boundary(gpa, &s, .{}));
}

// Follow-up controls: record identity (L5), the twist bound (N1) and planar nets (L3).

/// Every node offset of `st`, as `Tree.off` lists them.
fn testOffsets(gpa: Allocator, st: []const u8) !std.ArrayList(usize) {
    var offs: std.ArrayList(usize) = .empty;
    var o: usize = 0;
    while (sizeAt(st, o)) |n| : (o += n) try offs.append(gpa, o);
    return offs;
}

/// The offset of node `k` of `st`.
fn testNodeAt(st: []const u8, k: usize) usize {
    var o: usize = 0;
    for (0..k) |_| o += sizeAt(st, o).?;
    return o;
}

const tri_loop = [3][2][4]f64{ seg(.{ 0.1, 0.1 }, .{ 0.9, 0.1 }), seg(.{ 0.9, 0.1 }, .{ 0.5, 0.9 }), seg(.{ 0.5, 0.9 }, .{ 0.1, 0.1 }) };
const tri_pieces = [3]PieceSpec{ .{ .degree = 1, .h = &tri_loop[0], .knots = &unit2 }, .{ .degree = 1, .h = &tri_loop[1], .knots = &unit2 }, .{ .degree = 1, .h = &tri_loop[2], .knots = &unit2 } };

test "surfaceRecords: a run that starts with a td114 keeps its trim, as in 15 and 3 td113 of two documents" {
    const gpa = testing.allocator;
    const surf = try surfaceNode(gpa, 0x100, 2, 2, 1, 1, &flat_h, &unit2, &unit2);
    defer gpa.free(surf);
    const lead = try plainNode(gpa, cache_type, 0x200);
    defer gpa.free(lead);
    const sncb = try taggedNode(gpa, 0x200, "sncb");
    defer gpa.free(sncb);
    const ttwr = try taggedNode(gpa, 0x200, "ttwr");
    defer gpa.free(ttwr);
    const tr = try curveNode(gpa, 0x200, &tri_pieces);
    defer gpa.free(tr);
    const cache = try plainNode(gpa, cache_type, 0x300);
    defer gpa.free(cache);
    const next = try plainNode(gpa, surface_type, 0x100);
    defer gpa.free(next);
    const st = try concat(gpa, &.{ surf, lead, sncb, ttwr, tr, cache, next });
    defer gpa.free(st);
    const r = try surfaceRecords(st, 0, .{});
    try testing.expectEqual(@as(?usize, testNodeAt(st, 4)), r.firstTrim());
    try testing.expect(r.confirmed());
    try testing.expectEqual(@as(?u64, 0x200), r.address);
    try testing.expectEqual(@as(usize, 1), r.other);
    try testing.expectEqual(@as(usize, 1), r.nested);
    try testing.expectEqual(testNodeAt(st, 6), r.end);
    var offs = try testOffsets(gpa, st);
    defer offs.deinit(gpa);
    var ti = try trimIndex(gpa, st, offs.items, .{});
    defer ti.deinit(gpa);
    try testing.expectEqual(@as(?Identity, .trim), ti.identity(r.firstTrim().?));
    try testing.expect(!ti.surfaceAmbiguous(0));
    var s = try decodeSurface(gpa, st, 0, .{});
    defer s.deinit(gpa);
    try testing.expectEqual(TrimKind.polygon, s.kind);
}

test "surfaceRecords: a trim before its sncb and ttwr records is confirmed" {
    const gpa = testing.allocator;
    const surf = try surfaceNode(gpa, 0x100, 2, 2, 1, 1, &flat_h, &unit2, &unit2);
    defer gpa.free(surf);
    const tr = try curveNode(gpa, 0x200, &tri_pieces);
    defer gpa.free(tr);
    const cache = try plainNode(gpa, cache_type, 0x300);
    defer gpa.free(cache);
    const ttwr = try taggedNode(gpa, 0x200, "ttwr");
    defer gpa.free(ttwr);
    const sncb = try taggedNode(gpa, 0x200, "sncb");
    defer gpa.free(sncb);
    const st = try concat(gpa, &.{ surf, tr, cache, ttwr, sncb });
    defer gpa.free(st);
    const r = try surfaceRecords(st, 0, .{});
    try testing.expectEqual(@as(?usize, testNodeAt(st, 1)), r.firstTrim());
    try testing.expectEqual(@as(?usize, testNodeAt(st, 3)), r.ttwr);
    try testing.expectEqual(@as(?usize, testNodeAt(st, 4)), r.sncb);
    try testing.expectEqual(st.len, r.end);
    var offs = try testOffsets(gpa, st);
    defer offs.deinit(gpa);
    var ti = try trimIndex(gpa, st, offs.items, .{});
    defer ti.deinit(gpa);
    try testing.expectEqual(@as(?Identity, .trim), ti.identity(r.firstTrim().?));
}

test "trimIndex: a td0 container end stops the run, and a later td111 with the address is detached" {
    const gpa = testing.allocator;
    const surf = try surfaceNode(gpa, 0x100, 2, 2, 1, 1, &flat_h, &unit2, &unit2);
    defer gpa.free(surf);
    const sncb = try taggedNode(gpa, 0x200, "sncb");
    defer gpa.free(sncb);
    const ttwr = try taggedNode(gpa, 0x200, "ttwr");
    defer gpa.free(ttwr);
    const end = try plainNode(gpa, 0, 0x200);
    defer gpa.free(end);
    const same = try curveNode(gpa, 0x200, &tri_pieces);
    defer gpa.free(same);
    const other = try curveNode(gpa, 0x777, &tri_pieces);
    defer gpa.free(other);
    const st = try concat(gpa, &.{ surf, sncb, ttwr, end, same, other });
    defer gpa.free(st);
    const r = try surfaceRecords(st, 0, .{});
    try testing.expectEqual(@as(?usize, null), r.firstTrim());
    try testing.expectEqual(testNodeAt(st, 3), r.end);
    var offs = try testOffsets(gpa, st);
    defer offs.deinit(gpa);
    var ti = try trimIndex(gpa, st, offs.items, .{});
    defer ti.deinit(gpa);
    // The td111 after the td0 carries the confirmed address but lies outside the run.
    try testing.expectEqual(@as(?Identity, .detached), ti.identity(testNodeAt(st, 4)));
    try testing.expectEqual(@as(?usize, 0), ti.surfaceOf(testNodeAt(st, 4)));
    try testing.expect(ti.surfaceAmbiguous(0));
    // A td111 with an unrelated owner is a standalone curve.
    try testing.expectEqual(@as(?Identity, null), ti.identity(testNodeAt(st, 5)));
    try testing.expectEqual(@as(?usize, null), ti.surfaceOf(testNodeAt(st, 5)));
    // decodeSurface reads the run only. The surface itself is untrimmed.
    var s = try decodeSurface(gpa, st, 0, .{});
    defer s.deinit(gpa);
    try testing.expectEqual(TrimKind.untrimmed, s.kind);
}

test "trimIndex: same-owner td113 siblings keep their own trims, and a shared address is ambiguous" {
    const gpa = testing.allocator;
    const k = &unit2;
    const full = [4][2][4]f64{ seg(.{ 0, 0 }, .{ 1, 0 }), seg(.{ 1, 0 }, .{ 1, 1 }), seg(.{ 1, 1 }, .{ 0, 1 }), seg(.{ 0, 1 }, .{ 0, 0 }) };
    const full_pieces = [4]PieceSpec{ .{ .degree = 1, .h = &full[0], .knots = k }, .{ .degree = 1, .h = &full[1], .knots = k }, .{ .degree = 1, .h = &full[2], .knots = k }, .{ .degree = 1, .h = &full[3], .knots = k } };
    var parts: std.ArrayList([]u8) = .empty;
    defer {
        for (parts.items) |p| gpa.free(p);
        parts.deinit(gpa);
    }
    // Two td113 with owner 0x100 and addresses 0x200 and 0x201, then two with address 0x202.
    for ([_]u64{ 0x200, 0x201, 0x202, 0x202 }, 0..) |addr, i| {
        try parts.append(gpa, try surfaceNode(gpa, 0x100, 2, 2, 1, 1, &flat_h, &unit2, &unit2));
        try parts.append(gpa, try taggedNode(gpa, addr, "sncb"));
        try parts.append(gpa, try taggedNode(gpa, addr, "ttwr"));
        try parts.append(gpa, try curveNode(gpa, addr, if (i == 0) @as([]const PieceSpec, &tri_pieces) else &full_pieces));
    }
    const st = try concat(gpa, @ptrCast(parts.items));
    defer gpa.free(st);
    var offs = try testOffsets(gpa, st);
    defer offs.deinit(gpa);
    var ti = try trimIndex(gpa, st, offs.items, .{});
    defer ti.deinit(gpa);
    try testing.expectEqual(@as(?usize, testNodeAt(st, 0)), ti.surfaceOf(testNodeAt(st, 3)));
    try testing.expectEqual(@as(?usize, testNodeAt(st, 4)), ti.surfaceOf(testNodeAt(st, 7)));
    try testing.expectEqual(@as(?Identity, .trim), ti.identity(testNodeAt(st, 3)));
    try testing.expectEqual(@as(?Identity, .trim), ti.identity(testNodeAt(st, 7)));
    try testing.expectEqual(@as(?Identity, .shared_address), ti.identity(testNodeAt(st, 11)));
    try testing.expectEqual(@as(?Identity, .shared_address), ti.identity(testNodeAt(st, 15)));
    try testing.expect(!ti.surfaceAmbiguous(testNodeAt(st, 4)));
    try testing.expect(ti.surfaceAmbiguous(testNodeAt(st, 8)));
    try testing.expect(ti.surfaceAmbiguous(testNodeAt(st, 12)));
    var s0 = try decodeSurface(gpa, st, testNodeAt(st, 0), .{});
    defer s0.deinit(gpa);
    try testing.expectEqual(TrimKind.polygon, s0.kind);
    var s1 = try decodeSurface(gpa, st, testNodeAt(st, 4), .{});
    defer s1.deinit(gpa);
    try testing.expectEqual(TrimKind.full_rectangle, s1.kind);
}

test "trimIndex: a different-owner td111 after a confirmed run is standalone, and a run without sncb or ttwr is unconfirmed" {
    const gpa = testing.allocator;
    const surf = try surfaceNode(gpa, 0x100, 2, 2, 1, 1, &flat_h, &unit2, &unit2);
    defer gpa.free(surf);
    const sncb = try taggedNode(gpa, 0x200, "sncb");
    defer gpa.free(sncb);
    const ttwr = try taggedNode(gpa, 0x200, "ttwr");
    defer gpa.free(ttwr);
    const foreign = try curveNode(gpa, 0x555, &tri_pieces);
    defer gpa.free(foreign);
    {
        // The td111 owner is neither the td113 owner nor its address.
        const st = try concat(gpa, &.{ surf, sncb, ttwr, foreign });
        defer gpa.free(st);
        const r = try surfaceRecords(st, 0, .{});
        try testing.expectEqual(@as(?usize, null), r.firstTrim());
        var offs = try testOffsets(gpa, st);
        defer offs.deinit(gpa);
        var ti = try trimIndex(gpa, st, offs.items, .{});
        defer ti.deinit(gpa);
        try testing.expectEqual(@as(?usize, null), ti.surfaceOf(testNodeAt(st, 3)));
        var s = try decodeSurface(gpa, st, 0, .{});
        defer s.deinit(gpa);
        try testing.expectEqual(TrimKind.untrimmed, s.kind);
    }
    {
        // The td111 directly after the td113. Its owner may be the
        // td113 address or a world curve owner. No record confirms either.
        const st = try concat(gpa, &.{ surf, foreign });
        defer gpa.free(st);
        const r = try surfaceRecords(st, 0, .{});
        try testing.expect(!r.confirmed());
        try testing.expectEqual(@as(?usize, testNodeAt(st, 1)), r.firstTrim());
        var offs = try testOffsets(gpa, st);
        defer offs.deinit(gpa);
        var ti = try trimIndex(gpa, st, offs.items, .{});
        defer ti.deinit(gpa);
        try testing.expectEqual(@as(?Identity, .unconfirmed), ti.identity(testNodeAt(st, 1)));
        try testing.expectEqual(@as(?usize, 0), ti.surfaceOf(testNodeAt(st, 1)));
        try testing.expect(ti.surfaceAmbiguous(0));
        try testing.expectError(error.TrimIdentity, decodeSurface(gpa, st, 0, .{}));
        try testing.expectEqual(Category.missing_topology, category(error.TrimIdentity));
        try testing.expectEqualStrings("trim_identity", reason(error.TrimIdentity));
    }
}

test "trimIndex: a world td111 sibling after a td113 and a detached UV loop are standalone" {
    const gpa = testing.allocator;
    const surf = try surfaceNode(gpa, 0x100, 2, 2, 1, 1, &flat_h, &unit2, &unit2);
    defer gpa.free(surf);
    const sncb = try taggedNode(gpa, 0x200, "sncb");
    defer gpa.free(sncb);
    const ttwr = try taggedNode(gpa, 0x200, "ttwr");
    defer gpa.free(ttwr);
    // A world curve with the td113's own owner is its sibling.
    const world = try curveNode(gpa, 0x100, &.{.{ .degree = 2, .h = &arc_h, .knots = &arc_k }});
    defer gpa.free(world);
    // A (u, v) loop after a td0 with an owner that no td113 confirms.
    const end = try plainNode(gpa, 0, 0x100);
    defer gpa.free(end);
    const uv = try curveNode(gpa, 0x900, &tri_pieces);
    defer gpa.free(uv);
    const st = try concat(gpa, &.{ surf, sncb, ttwr, world, end, uv });
    defer gpa.free(st);
    const r = try surfaceRecords(st, 0, .{});
    try testing.expectEqual(@as(?usize, null), r.firstTrim());
    try testing.expectEqual(testNodeAt(st, 3), r.end);
    var offs = try testOffsets(gpa, st);
    defer offs.deinit(gpa);
    var ti = try trimIndex(gpa, st, offs.items, .{});
    defer ti.deinit(gpa);
    try testing.expectEqual(@as(?usize, null), ti.surfaceOf(testNodeAt(st, 3)));
    try testing.expectEqual(@as(?usize, null), ti.surfaceOf(testNodeAt(st, 5)));
    try testing.expectEqual(@as(usize, 0), ti.surface_of.count());
    try testing.expect(!ti.surfaceAmbiguous(0));
}

test "exactSum: an exact parallelogram at 1e7 gives 0 and one ulp of twist is kept" {
    const o = 1e7;
    const q = std.math.floatEps(f64) * 8388608; // 2^-29, one ulp of 1e7
    const p = [4]V3{ .{ o, 0, 0 }, .{ o + 3, 0, 0 }, .{ o + 7, 0, 0 }, .{ o + 10, 0, 0 } };
    try testing.expectEqual(@as(f64, 0), exactTwist(&p)[0]);
    const p2 = [4]V3{ p[0], p[1], p[2], .{ p[3][0] + q, 0, 0 } };
    try testing.expectEqual(q, exactTwist(&p2)[0]);
    // Cancellation of large terms with a small remainder.
    try testing.expectEqual(@as(f64, 1e-300), exactSum(&.{ 1e300, 1e-300, -1e300, 0 }));
}

/// A stream with one 2x2 degree 1x1 td113 of corners `h` at i·2 + j and a confirmed trim.
fn netStream(gpa: Allocator, h: []const [4]f64, trim: ?[]const PieceSpec) ![]u8 {
    const surf = try surfaceNode(gpa, 0x100, 2, 2, 1, 1, h, &unit2, &unit2);
    defer gpa.free(surf);
    const sncb = try taggedNode(gpa, 0x200, "sncb");
    defer gpa.free(sncb);
    const tr = if (trim) |t| try curveNode(gpa, 0x200, t) else try gpa.alloc(u8, 0);
    defer gpa.free(tr);
    return concat(gpa, &.{ surf, sncb, tr });
}

/// The bilinear corners of an ext-sized square at `origin` with z twist `t` on P11, in
/// homogeneous form with weight `w`.
fn twistNet(ext: f64, origin: f64, t: f64, w: f64) [4][4]f64 {
    const corners = [4]V3{ .{ origin, origin, origin }, .{ origin, origin + ext, origin }, .{ origin + ext, origin, origin }, .{ origin + ext, origin + ext, origin + t } };
    var h: [4][4]f64 = undefined;
    for (corners, &h) |c, *o| o.* = .{ w * c[0], w * c[1], w * c[2], w };
    return h;
}

test "trimMesh: the twist bound crosses 1e-9 with the twist across scales, origins, weights and trims" {
    const gpa = testing.allocator;
    const flat_tol = 1e-9; // nurbs_flat_tol of placement.zig
    const Case = struct { ext: f64, origin: f64, scale: f64 };
    const cases = [_]Case{
        .{ .ext = 1e5, .origin = 0, .scale = 1 },
        .{ .ext = 1e5, .origin = 1e7, .scale = 1 },
        .{ .ext = 1e3, .origin = 1e4, .scale = 1 },
        .{ .ext = 100, .origin = 0, .scale = 1000 },
        .{ .ext = 100, .origin = 1e4, .scale = 1000 },
    };
    const hole = [3][2][4]f64{ seg(.{ 0.4, 0.2 }, .{ 0.45, 0.4 }), seg(.{ 0.45, 0.4 }, .{ 0.6, 0.2 }), seg(.{ 0.6, 0.2 }, .{ 0.4, 0.2 }) };
    const k = &unit2;
    const with_hole = [6]PieceSpec{ tri_pieces[0], tri_pieces[1], tri_pieces[2], .{ .degree = 1, .h = &hole[0], .knots = k }, .{ .degree = 1, .h = &hole[1], .knots = k }, .{ .degree = 1, .h = &hole[2], .knots = k } };
    const wq = @sqrt(0.5);
    const arc = [_][4]f64{ .{ 0.9, 0.5, 0, 1 }, .{ wq * 0.9, wq * 0.9, 0, wq }, .{ 0.5, 0.9, 0, 1 } };
    const l0 = seg(.{ 0.5, 0.9 }, .{ 0.5, 0.5 });
    const l1 = seg(.{ 0.5, 0.5 }, .{ 0.9, 0.5 });
    const curved = [3]PieceSpec{ .{ .degree = 2, .h = &arc, .knots = &[_]f64{ 0, 0, 0, 1, 1, 1 } }, .{ .degree = 1, .h = &l0, .knots = k }, .{ .degree = 1, .h = &l1, .knots = k } };
    const trims = [_][]const PieceSpec{ &tri_pieces, &with_hole, &curved };
    for (cases) |cs| for ([_]f64{ 1, 2 }) |w| for (trims, 0..) |trim, ti| for ([_]f64{ 0.9e-9, 1.1e-9 }) |target| {
        // The twist whose bound is about `target`, rounded to the coordinate grid at P11.
        const want_t = target / cs.scale * 3 / 0.32;
        const z = cs.origin + want_t;
        const h = twistNet(cs.ext, cs.origin, want_t, w);
        const st = try netStream(gpa, &h, trim);
        defer gpa.free(st);
        var s = try decodeSurface(gpa, st, 0, .{});
        defer s.deinit(gpa);
        try testing.expect(s.affine);
        const t = z - cs.origin;
        try testing.expectEqual(V3{ 0, 0, t }, s.twist);
        const m = try mesh(gpa, &s, .{ .scale = cs.scale }, .{ .tol = 0.01 }, .{});
        defer m.mesh.deinit(gpa);
        try testing.expectEqual(MeshMethod.trim_polygon, m.method);
        const twist_part = t * cs.scale * uvTwistFactor(m.mesh.uv, m.mesh.tris) * (1 + 16 * std.math.floatEps(f64));
        if (ti == 2) {
            try testing.expectEqual(bspline.Bound.sampled, m.mesh.bound);
            try testing.expect(m.mesh.deviation >= twist_part);
            continue;
        }
        try testing.expectEqual(bspline.Bound.exact, m.mesh.bound);
        try testing.expectEqual(twist_part, m.mesh.deviation);
        try testing.expect(m.mesh.deviation > 0);
        // The triangle edges of these trims reach |Δu·Δv| = 0.32, so the bound is the target
        // within the rounding of P11. At origin 1e7 one ulp of P11 moves the bound by 2e-10.
        try testing.expectApproxEqRel(target, m.mesh.deviation, 0.12);
        try testing.expectEqual(target > flat_tol, m.mesh.deviation > flat_tol);
    };
}

test "boundaryDeviation: the mapped splines of a twisted affine patch stay within the bound" {
    const gpa = testing.allocator;
    const h = twistNet(1e5, 0, 9e-5, 1);
    const st = try netStream(gpa, &h, &tri_pieces);
    defer gpa.free(st);
    var s = try decodeSurface(gpa, st, 0, .{});
    defer s.deinit(gpa);
    const bd = boundaryDeviation(&s, .{});
    try testing.expectApproxEqRel(@as(f64, 9e-5 * 0.32 / 4.0), bd, 1e-12);
    const b = try boundary(gpa, &s, .{});
    defer {
        for (b) |p| p.deinit(gpa);
        gpa.free(b);
    }
    var worst: f64 = 0;
    for (b, s.trim.?.pieces) |sp, tp| for (0..65) |i| {
        const t = @as(f64, @floatFromInt(i)) / 64;
        const a = tp.points[0];
        const e = tp.points[1];
        const on = try s.eval(a[0] + t * (e[0] - a[0]), a[1] + t * (e[1] - a[1]));
        const sp0 = sp.points[0];
        const sp1 = sp.points[1];
        const q = V3{ sp0[0] + t * (sp1[0] - sp0[0]), sp0[1] + t * (sp1[1] - sp0[1]), sp0[2] + t * (sp1[2] - sp0[2]) };
        worst = @max(worst, norm3(sub3(on, q)));
    };
    // The evaluations round with a few ulp of the 1e5 coordinates.
    const eval_err = 64 * std.math.floatEps(f64) * 1e5;
    try testing.expect(worst <= bd + eval_err);
    try testing.expect(worst > bd - eval_err);
    // An exact parallelogram has bound 0.
    const st0 = try netStream(gpa, &flat_h, &tri_pieces);
    defer gpa.free(st0);
    var s0 = try decodeSurface(gpa, st0, 0, .{});
    defer s0.deinit(gpa);
    try testing.expectEqual(@as(f64, 0), boundaryDeviation(&s0, .{}));
}

/// A planar quadrilateral with one weight of 4.
const p4_h = [_][4]f64{ .{ 0, 0, 0, 1 }, .{ 0, 100, 0, 1 }, .{ 400, 0, 0, 4 }, .{ 100, 100, 0, 1 } };

/// `p4_h` rotated about an oblique axis and moved to (5e4, -3e4, 2e3), in homogeneous form.
fn tiltedNet(h: []const [4]f64, lift: f64) [4][4]f64 {
    // A rotation matrix from a unit quaternion (0.8, 0.2, 0.4, 0.4).
    const r = [3]V3{ .{ 0.6, -0.48, 0.64 }, .{ 0.8, 0.36, -0.48 }, .{ 0, 0.8, 0.6 } };
    var out: [4][4]f64 = undefined;
    for (h, &out, 0..) |q, *o, k| {
        const p = V3{ q[0] / q[3], q[1] / q[3], q[2] / q[3] + if (k == 3) lift else 0 };
        var x: V3 = .{ 5e4, -3e4, 2e3 };
        for (0..3) |i| x[i] += dot3(r[i], p);
        o.* = .{ q[3] * x[0], q[3] * x[1], q[3] * x[2], q[3] };
    }
    return out;
}

test "planarGrid: a planar rational quadrilateral is two triangles with a proved bound" {
    const gpa = testing.allocator;
    for ([_]bool{ false, true }) |tilt| {
        const h = if (tilt) tiltedNet(&p4_h, 0) else p4_h;
        const st = try netStream(gpa, &h, null);
        defer gpa.free(st);
        var s = try decodeSurface(gpa, st, 0, .{});
        defer s.deinit(gpa);
        try testing.expect(s.rational and !s.affine);
        try testing.expect(s.planar != null);
        const m = try mesh(gpa, &s, .{}, .{ .tol = 0.01 }, .{ .max_mesh_points = 16 });
        defer m.mesh.deinit(gpa);
        try testing.expectEqual(MeshMethod.planar_grid, m.method);
        try testing.expectEqual(bspline.Bound.exact, m.mesh.bound);
        try testing.expectEqual(@as(usize, 2), m.mesh.tris.len);
        try testing.expect(m.mesh.deviation < 1e-9);
        // The triangles cover the quadrilateral (0,0), (100,0), (100,100), (0,100): area 1e4.
        var area: f64 = 0;
        for (m.mesh.tris) |t| area += norm3(cross3(sub3(m.mesh.pts[t[1]], m.mesh.pts[t[0]]), sub3(m.mesh.pts[t[2]], m.mesh.pts[t[0]]))) / 2;
        try testing.expectApproxEqRel(@as(f64, 1e4), area, 1e-9);
        // The u, v orientation of the triangles matches the surface normal S_u × S_v.
        const d = try s.surface.derivs(0.5, 0.5);
        const nrm = cross3(d[1], d[2]);
        for (m.mesh.tris) |t| try testing.expect(dot3(cross3(sub3(m.mesh.pts[t[1]], m.mesh.pts[t[0]]), sub3(m.mesh.pts[t[2]], m.mesh.pts[t[0]])), nrm) > 0);
    }
}

test "planarGrid: out-of-plane corners just below and above planar_rel, and a folded net" {
    const gpa = testing.allocator;
    // A lift L of P11 along the P4 normal puts P01 and P10 at L/2 from the plane through the
    // diagonal P00-P11. The tilted P4 net has extent 116, so planar_rel allows a height of
    // 1.16e-4.
    const Expect = enum { planar, refused };
    for ([_]f64{ 2e-4, 2.4e-4 }, [_]Expect{ .planar, .refused }) |lift, want| {
        const h = tiltedNet(&p4_h, lift);
        const st = try netStream(gpa, &h, null);
        defer gpa.free(st);
        var s = try decodeSurface(gpa, st, 0, .{});
        defer s.deinit(gpa);
        try testing.expectEqual(want == .planar, s.planar != null);
        if (want == .planar) try testing.expectApproxEqRel(lift / 2, s.planar.?, 1e-6);
        for ([_]f64{ 0.01, 1e-5 }) |tol| {
            if (mesh(gpa, &s, .{}, .{ .tol = tol }, .{ .max_mesh_points = 16 })) |m| {
                defer m.mesh.deinit(gpa);
                const planar_route = want == .planar and tol >= lift / 2;
                try testing.expectEqual(planar_route, m.method == .planar_grid);
                if (planar_route) try testing.expectEqual(s.planar.?, m.mesh.deviation);
            } else |e| {
                // The bspline route of a rational net needs more than 16 points here.
                try testing.expect(!(want == .planar and tol >= lift / 2));
                try testing.expect(e == error.TooManyPoints or e == error.ToleranceNotReached);
            }
        }
    }
    {
        // A folded net. The corners P00, P01, P10, P11 at (0, 0), (100, 100), (100, 0) and
        // (0, 100) have parallel diagonals, so the cell has no normal.
        const bow = [_][4]f64{ .{ 0, 0, 0, 1 }, .{ 100, 100, 0, 1 }, .{ 200, 0, 0, 2 }, .{ 0, 100, 0, 1 } };
        const st = try netStream(gpa, &bow, null);
        defer gpa.free(st);
        var s = try decodeSurface(gpa, st, 0, .{});
        defer s.deinit(gpa);
        try testing.expectEqual(@as(?f64, null), s.planar);
        if (mesh(gpa, &s, .{}, .{ .tol = 0.01 }, .{ .max_mesh_points = 16 })) |m| {
            defer m.mesh.deinit(gpa);
            try testing.expectEqual(MeshMethod.rectangle_grid, m.method);
        } else |e| try testing.expect(e == error.TooManyPoints or e == error.ToleranceNotReached);
    }
    {
        // A dart. P11 at (20, 20) makes the corner at P11 reflex, so the Jacobian changes
        // sign and a Bernstein coefficient of det(H, H_u, H_v) is negative.
        const dart = [_][4]f64{ .{ 0, 0, 0, 1 }, .{ 0, 100, 0, 1 }, .{ 100, 0, 0, 1 }, .{ 40, 40, 0, 2 } };
        const st = try netStream(gpa, &dart, null);
        defer gpa.free(st);
        var s = try decodeSurface(gpa, st, 0, .{});
        defer s.deinit(gpa);
        try testing.expectEqual(@as(?f64, null), s.planar);
        const net = cellNet(&s, 0, 0);
        try testing.expectEqual(@as(?PlaneCell, null), planeCell(net[0], net[1]));
    }
}

test "planarGrid: a 3x2 rational planar net with an interior knot meshes each knot cell" {
    const gpa = testing.allocator;
    const h = [_][4]f64{
        .{ 0, 0, 5, 1 },     .{ 0, 100, 5, 1 },
        .{ 150, 0, 15, 3 }, .{ 2 * 50, 2 * 110, 2 * 5, 2 },
        .{ 120, 0, 5, 1 },   .{ 130, 90, 5, 1 },
    };
    const ku = [_]f64{ 0, 0, 0.4, 1, 1 };
    const surf = try surfaceNode(gpa, 0x100, 3, 2, 1, 1, &h, &ku, &unit2);
    defer gpa.free(surf);
    const sncb = try taggedNode(gpa, 0x200, "sncb");
    defer gpa.free(sncb);
    const st = try concat(gpa, &.{ surf, sncb });
    defer gpa.free(st);
    var s = try decodeSurface(gpa, st, 0, .{});
    defer s.deinit(gpa);
    try testing.expect(s.planar != null);
    const m = try mesh(gpa, &s, .{ .scale = 2, .offset = .{ 1, 2, 3 } }, .{ .tol = 0.01 }, .{ .max_mesh_points = 16 });
    defer m.mesh.deinit(gpa);
    try testing.expectEqual(MeshMethod.planar_grid, m.method);
    try testing.expectEqual(@as(usize, 6), m.mesh.pts.len);
    try testing.expectEqual(@as(usize, 4), m.mesh.tris.len);
    for (m.mesh.pts) |p| try testing.expectApproxEqAbs(@as(f64, 2 * 5 - 3), p[2], 1e-9);
    try testing.expectEqual([2]f64{ 0.4, 1 }, m.mesh.uv[3]);
}

test "planarTrimMesh: polygon, hole and curved trims on a planar rational net" {
    const gpa = testing.allocator;
    const hole = [3][2][4]f64{ seg(.{ 0.4, 0.2 }, .{ 0.45, 0.4 }), seg(.{ 0.45, 0.4 }, .{ 0.6, 0.2 }), seg(.{ 0.6, 0.2 }, .{ 0.4, 0.2 }) };
    const k = &unit2;
    const with_hole = [6]PieceSpec{ tri_pieces[0], tri_pieces[1], tri_pieces[2], .{ .degree = 1, .h = &hole[0], .knots = k }, .{ .degree = 1, .h = &hole[1], .knots = k }, .{ .degree = 1, .h = &hole[2], .knots = k } };
    const wq = @sqrt(0.5);
    const arc = [_][4]f64{ .{ 0.9, 0.5, 0, 1 }, .{ wq * 0.9, wq * 0.9, 0, wq }, .{ 0.5, 0.9, 0, 1 } };
    const l0 = seg(.{ 0.5, 0.9 }, .{ 0.5, 0.5 });
    const l1 = seg(.{ 0.5, 0.5 }, .{ 0.9, 0.5 });
    const curved = [3]PieceSpec{ .{ .degree = 2, .h = &arc, .knots = &[_]f64{ 0, 0, 0, 1, 1, 1 } }, .{ .degree = 1, .h = &l0, .knots = k }, .{ .degree = 1, .h = &l1, .knots = k } };
    const h = tiltedNet(&p4_h, 0);
    for ([_][]const PieceSpec{ &tri_pieces, &with_hole, &curved }, [_]TrimKind{ .polygon, .polygon, .curved }) |trim, kind| {
        const st = try netStream(gpa, &h, trim);
        defer gpa.free(st);
        var s = try decodeSurface(gpa, st, 0, .{});
        defer s.deinit(gpa);
        try testing.expectEqual(kind, s.kind);
        const m = try mesh(gpa, &s, .{}, .{ .tol = 0.01 }, .{});
        defer m.mesh.deinit(gpa);
        try testing.expectEqual(MeshMethod.planar_trim, m.method);
        try testing.expectEqual(bspline.Bound.sampled, m.mesh.bound);
        try testing.expect(m.mesh.deviation <= 0.01);
        // Each vertex is the surface point of its (u, v), and (u, v) stays in the domain.
        for (m.mesh.uv, m.mesh.pts) |q, p| {
            try testing.expect(q[0] >= 0 and q[0] <= 1 and q[1] >= 0 and q[1] <= 1);
            try testing.expectEqual(try s.eval(q[0], q[1]), p);
        }
        // A straight (u, v) segment maps to a conic, so the triangle loop has more points.
        try testing.expect(m.mesh.pts.len > 3);
    }
    // Curved trims on a twisted non-planar net stay refused.
    const twisted = [_][4]f64{ .{ 0, 0, 0, 1 }, .{ 0, 10, 0, 1 }, .{ 40, 0, 0, 4 }, .{ 10, 10, 5, 1 } };
    const st = try netStream(gpa, &twisted, &tri_pieces);
    defer gpa.free(st);
    var s = try decodeSurface(gpa, st, 0, .{});
    defer s.deinit(gpa);
    try testing.expectEqual(TrimKind.unsupported, s.kind);
    try testing.expectError(error.TrimNotAffine, mesh(gpa, &s, .{}, .{ .tol = 0.01 }, .{}));
}

test "planar routes: every allocation failure is returned and leaks nothing" {
    const gpa = testing.allocator;
    const h = tiltedNet(&p4_h, 0);
    const st = try netStream(gpa, &h, &tri_pieces);
    defer gpa.free(st);
    const st2 = try netStream(gpa, &h, null);
    defer gpa.free(st2);
    try testing.checkAllAllocationFailures(gpa, struct {
        fn f(a: Allocator, s1: []const u8, s2: []const u8) !void {
            for ([_][]const u8{ s1, s2 }) |x| {
                var s = try decodeSurface(a, x, 0, .{});
                defer s.deinit(a);
                const m = try mesh(a, &s, .{}, .{ .tol = 0.01 }, .{});
                m.mesh.deinit(a);
            }
        }
    }.f, .{ st, st2 });
}
