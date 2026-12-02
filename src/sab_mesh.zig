// SPDX-License-Identifier: Apache-2.0
//! Triangles for the faces of a `SabBody`, for the export with `--vw-acis=0`.
//!
//! That export writes 3D faces where the default writes a 3DSOLID. A CSG solid with a curved
//! face that is not a B-surface, a sphere for example, has no faces from the CSG reader. The
//! XT reader still reads it exactly as a `SabBody` (`readXtSab`), and this module meshes that
//! body face by face:
//! - Each loop is the chain of its coedges. A line edge gives its two vertices. A spline edge
//!   is sampled until each chord lies within `tol` of the curve.
//! - A spline face meshes on its own surface. A plane face meshes on a degree-1 patch that
//!   covers its loops in the plane's frame.
//! - Each face goes through `bspline.faceDomainIn` and `Surface.meshDomain`, the trim mesher
//!   of the B-surface faces, at the same tolerance.
//! A triangle edge is drawn when it runs along a loop, and hidden otherwise, as the planar
//! faces of a solid are written (`solidFaces`).

const std = @import("std");
const bspline = @import("bspline.zig");
const writer2d = @import("writer2d.zig");

const Allocator = std.mem.Allocator;
const SabBody = writer2d.SabBody;
const SabSurface = writer2d.SabSurface;
const V3 = [3]f64;

/// One triangle and which of its edges (v0-v1, v1-v2, v2-v0) lie along a loop.
pub const Tri = struct { v: [3]V3, drawn: [3]bool };

/// The face that refused and the step that refused it.
pub const Decline = struct { face: usize, why: []const u8 };

/// Loop points closer than this fraction of `tol` are one point.
const merge_tol = 1e-3;

/// The most points a spline edge is sampled with.
const max_samples = 4096;

/// The triangles of every face of `body`, or null with `decline` set when a face cannot be
/// meshed. `tol` is the largest distance in export units of a triangle or a loop chord from
/// the body. The caller frees the slice.
pub fn faces(gpa: Allocator, body: SabBody, tol: f64, decline: *?Decline) !?[]Tri {
    var out: std.ArrayList(Tri) = .empty;
    errdefer out.deinit(gpa);
    var arena_state = std.heap.ArenaAllocator.init(gpa);
    defer arena_state.deinit();
    const a = arena_state.allocator();
    for (body.faces, 0..) |f, fi| {
        _ = arena_state.reset(.retain_capacity);
        const n_loops = f.loops[1] - f.loops[0];
        if (n_loops == 0) {
            decline.* = .{ .face = fi, .why = "no_loop" };
            return null;
        }
        const loops = try a.alloc([]const V3, n_loops);
        for (loops, f.loops[0]..) |*l, li| {
            l.* = loopPoints(a, body, body.loops[li], tol) catch |e| {
                if (e == error.OutOfMemory) return e;
                decline.* = .{ .face = fi, .why = bspline.reason(e) };
                return null;
            };
        }
        const s = surfaceOf(a, f.surface, loops) catch |e| {
            if (e == error.OutOfMemory) return e;
            decline.* = .{ .face = fi, .why = bspline.reason(e) };
            return null;
        };
        var why: bspline.Refusal = .{};
        const d = bspline.faceDomainIn(a, s, .{}, loops, null, tol, &why) catch |e| {
            if (e == error.OutOfMemory) return e;
            decline.* = .{ .face = fi, .why = bspline.reason(e) };
            return null;
        };
        const m = s.meshDomain(a, .{}, d, .{ .tol = tol, .flip = f.reversed }) catch |e| {
            if (e == error.OutOfMemory) return e;
            decline.* = .{ .face = fi, .why = bspline.reason(e) };
            return null;
        };
        for (m.tris) |t| {
            const v = [3]V3{ m.pts[t[0]], m.pts[t[1]], m.pts[t[2]] };
            // A triangle with two corners on one point, as at a sphere's pole, has no area: two
            // corners closer than the loop merge distance are one point.
            if (@min(@min(dist(v[0], v[1]), dist(v[1], v[2])), dist(v[2], v[0])) <= merge_tol * tol) continue;
            var drawn: [3]bool = undefined;
            for (0..3) |j| drawn[j] = alongLoop(loops, v[j], v[(j + 1) % 3], 2 * tol);
            try out.append(gpa, .{ .v = v, .drawn = drawn });
        }
    }
    return try out.toOwnedSlice(gpa);
}

/// The points of loop `l` in coedge order, each joint once, the first point not repeated at
/// the end.
fn loopPoints(a: Allocator, body: SabBody, l: SabBody.Loop, tol: f64) ![]V3 {
    const cs = body.coedges[l.first..l.end];
    const pieces = try a.alloc([]V3, cs.len);
    for (cs, pieces) |c, *piece| {
        piece.* = try edgePoints(a, body, body.edges[c.edge], tol);
        if (c.reversed) std.mem.reverse(V3, piece.*);
    }
    // The chain is checked by geometry as well: each piece runs on from the end of the one
    // before it. A piece that meets it at its far end is turned. The first piece is turned
    // when only its first point meets the second piece.
    if (pieces.len > 1) {
        const p0 = pieces[0];
        const p1 = pieces[1];
        const end_meets = @min(dist(p0[p0.len - 1], p1[0]), dist(p0[p0.len - 1], p1[p1.len - 1]));
        const start_meets = @min(dist(p0[0], p1[0]), dist(p0[0], p1[p1.len - 1]));
        if (start_meets < end_meets) std.mem.reverse(V3, p0);
    }
    var pts: std.ArrayList(V3) = .empty;
    for (pieces) |piece| {
        if (pts.items.len != 0) {
            const last = pts.items[pts.items.len - 1];
            if (dist(piece[piece.len - 1], last) < dist(piece[0], last)) std.mem.reverse(V3, piece);
            if (dist(piece[0], last) > tol) return error.LoopGap;
        }
        const from: usize = if (pts.items.len != 0) 1 else 0;
        for (piece[from..]) |q| {
            // A point within rounding of the one before it adds a zero-length segment.
            if (pts.items.len != 0 and dist(q, pts.items[pts.items.len - 1]) <= merge_tol * tol) continue;
            try pts.append(a, q);
        }
    }
    // The loop closes where it began. Its last point can differ from the first by rounding
    // (7e-15 mm on solid.csg.add), and a near-zero closing segment then touches the first one.
    while (pts.items.len > 1 and dist(pts.items[0], pts.items[pts.items.len - 1]) <= merge_tol * tol) _ = pts.pop();
    if (pts.items.len < 3) return error.LoopTooShort;
    return pts.items;
}

/// The points of edge `e` from its first vertex to its second. A spline edge gives samples of
/// its curve, its own end points included, and `loopPoints` joins the edges within `tol`.
fn edgePoints(a: Allocator, body: SabBody, e: SabBody.Bedge, tol: f64) ![]V3 {
    switch (e.curve) {
        .line => {
            const out = try a.alloc(V3, 2);
            out[0] = body.points[e.v[0]];
            out[1] = body.points[e.v[1]];
            return out;
        },
        .spline => |sp| {
            const c = try curveOf(a, sp);
            var n: usize = 8;
            while (n <= max_samples) : (n *= 2) {
                const out = try a.alloc(V3, n + 1);
                var ok = true;
                for (out, 0..) |*p, i| p.* = try c.eval(param(e.t, i, n));
                for (0..n) |i| {
                    const mid = try c.eval(param(e.t, 2 * i + 1, 2 * n));
                    if (segDist(mid, out[i], out[i + 1]) > tol) {
                        ok = false;
                        break;
                    }
                }
                if (ok) return out;
            }
            return error.EdgeSamples;
        },
    }
}

fn param(t: [2]f64, i: usize, n: usize) f64 {
    return t[0] + (t[1] - t[0]) * @as(f64, @floatFromInt(i)) / @as(f64, @floatFromInt(n));
}

/// A `bspline.Curve` of a SabBody spline edge: expanded knots become knots and
/// multiplicities, and the weights go with Cartesian points.
fn curveOf(a: Allocator, sp: anytype) !bspline.Curve {
    // The closed flag can disagree with the closure test of `Curve.init` (1e-9 of the net
    // extent), as on solid.sphere.union_offset. The geometry decides.
    return curveClosed(a, sp, sp.closed) catch |e| switch (e) {
        error.ClosedMismatch => curveClosed(a, sp, !sp.closed),
        else => e,
    };
}

fn curveClosed(a: Allocator, sp: anytype, closed: bool) !bspline.Curve {
    const kn = try distinct(a, sp.knots);
    const rational = sp.weights.len != 0;
    const dim: usize = if (rational) 4 else 3;
    const verts = try a.alloc(f64, sp.points.len * dim);
    for (sp.points, 0..) |p, i| {
        @memcpy(verts[i * dim ..][0..3], &p);
        if (rational) verts[i * dim + 3] = sp.weights[i];
    }
    return bspline.Curve.init(a, .{
        .degree = sp.degree,
        .n_vertices = sp.points.len,
        .vertex_dim = dim,
        .rational = rational,
        .closed = closed,
        .vertices = verts,
        .knot_mult = kn.mult,
        .knots = kn.knots,
        .weights = .cartesian,
    });
}

const Knots = struct { knots: []f64, mult: []u32 };

/// The distinct values of an expanded knot vector and the multiplicity of each.
fn distinct(a: Allocator, expanded: []const f64) !Knots {
    var knots: std.ArrayList(f64) = .empty;
    var mult: std.ArrayList(u32) = .empty;
    for (expanded) |k| {
        if (knots.items.len != 0 and k == knots.items[knots.items.len - 1]) {
            mult.items[mult.items.len - 1] += 1;
        } else {
            try knots.append(a, k);
            try mult.append(a, 1);
        }
    }
    return .{ .knots = knots.items, .mult = mult.items };
}

/// The surface a face meshes on: its spline surface, or for a plane a degree-1 patch
/// spanning its loops 1% past their box, with u along the plane's x and v along n x x, so
/// that du x dv is the plane normal.
fn surfaceOf(a: Allocator, surface: SabBody.Surface, loops: []const []const V3) !bspline.Surface {
    switch (surface) {
        .spline => |sp| return splineSurface(a, sp.sf),
        .plane => |pl| {
            const x = pl.x;
            const y = cross(pl.n, x);
            var lo = [2]f64{ std.math.inf(f64), std.math.inf(f64) };
            var hi = [2]f64{ -std.math.inf(f64), -std.math.inf(f64) };
            for (loops) |l| for (l) |p| {
                const d = sub(p, pl.p);
                const q = [2]f64{ dot(d, x), dot(d, y) };
                for (0..2) |i| {
                    lo[i] = @min(lo[i], q[i]);
                    hi[i] = @max(hi[i], q[i]);
                }
            };
            for (0..2) |i| {
                const pad = 0.01 * (hi[i] - lo[i]) + 1e-9;
                lo[i] -= pad;
                hi[i] += pad;
            }
            var net: [12]f64 = undefined;
            // v fastest: (u0, v0), (u0, v1), (u1, v0), (u1, v1).
            for ([4][2]f64{ .{ lo[0], lo[1] }, .{ lo[0], hi[1] }, .{ hi[0], lo[1] }, .{ hi[0], hi[1] } }, 0..) |uv, i| {
                for (0..3) |j| net[3 * i + j] = pl.p[j] + uv[0] * x[j] + uv[1] * y[j];
            }
            const owned = try a.dupe(f64, &net);
            return bspline.Surface.init(a, .{ .u_degree = 1, .v_degree = 1, .n_u = 2, .n_v = 2, .vertex_dim = 3, .rational = false, .vertices = owned, .u_mult = &.{ 2, 2 }, .v_mult = &.{ 2, 2 }, .u_knots = &.{ 0, 1 }, .v_knots = &.{ 0, 1 } });
        },
    }
}

fn splineSurface(a: Allocator, sf: SabSurface) !bspline.Surface {
    const ku = try distinct(a, sf.knots[0]);
    const kv = try distinct(a, sf.knots[1]);
    const rational = sf.weights != null;
    const dim: usize = if (rational) 4 else 3;
    const verts = try a.alloc(f64, sf.points.len * dim);
    for (sf.points, 0..) |p, i| {
        @memcpy(verts[i * dim ..][0..3], &p);
        if (rational) verts[i * dim + 3] = sf.weight(i);
    }
    return bspline.Surface.init(a, .{
        .u_degree = sf.degree[0],
        .v_degree = sf.degree[1],
        .n_u = sf.n[0],
        .n_v = sf.n[1],
        .vertex_dim = dim,
        .rational = rational,
        .u_closed = sf.closed[0],
        .v_closed = sf.closed[1],
        .vertices = verts,
        .u_mult = ku.mult,
        .v_mult = kv.mult,
        .u_knots = ku.knots,
        .v_knots = kv.knots,
        .weights = .cartesian,
        .order = .v_fastest,
    });
}

/// Whether segment p-q lies along a loop: both ends and its midpoint within `tol` of one loop
/// segment.
fn alongLoop(loops: []const []const V3, p: V3, q: V3, tol: f64) bool {
    const m = V3{ (p[0] + q[0]) / 2, (p[1] + q[1]) / 2, (p[2] + q[2]) / 2 };
    for (loops) |l| for (l, 0..) |s0, i| {
        const s1 = l[(i + 1) % l.len];
        if (segDist(p, s0, s1) <= tol and segDist(q, s0, s1) <= tol and segDist(m, s0, s1) <= tol) return true;
    };
    return false;
}

fn dist(p: V3, q: V3) f64 {
    const r = sub(p, q);
    return @sqrt(dot(r, r));
}

fn sub(p: V3, q: V3) V3 {
    return .{ p[0] - q[0], p[1] - q[1], p[2] - q[2] };
}

fn dot(p: V3, q: V3) f64 {
    return p[0] * q[0] + p[1] * q[1] + p[2] * q[2];
}

fn cross(p: V3, q: V3) V3 {
    return .{ p[1] * q[2] - p[2] * q[1], p[2] * q[0] - p[0] * q[2], p[0] * q[1] - p[1] * q[0] };
}

/// The distance from `p` to segment s0-s1.
fn segDist(p: V3, s0: V3, s1: V3) f64 {
    const d = sub(s1, s0);
    const len2 = dot(d, d);
    const t = if (len2 > 0) std.math.clamp(dot(sub(p, s0), d) / len2, 0, 1) else 0;
    const c = V3{ s0[0] + t * d[0], s0[1] + t * d[1], s0[2] + t * d[2] };
    const r = sub(p, c);
    return @sqrt(dot(r, r));
}

test "faces: a unit square face meshes to 2 triangles whose outer edges are drawn and whose diagonal is hidden" {
    const gpa = std.testing.allocator;
    const pts = [_]V3{ .{ 0, 0, 0 }, .{ 1, 0, 0 }, .{ 1, 1, 0 }, .{ 0, 1, 0 } };
    const line = SabBody.Curve{ .line = .{ .p = .{ 0, 0, 0 }, .d = .{ 1, 0, 0 } } };
    const edges = [_]SabBody.Bedge{
        .{ .v = .{ 0, 1 }, .t = .{ 0, 1 }, .coedge = 0, .curve = line },
        .{ .v = .{ 1, 2 }, .t = .{ 0, 1 }, .coedge = 1, .curve = line },
        .{ .v = .{ 2, 3 }, .t = .{ 0, 1 }, .coedge = 2, .curve = line },
        .{ .v = .{ 3, 0 }, .t = .{ 0, 1 }, .coedge = 3, .curve = line },
    };
    var coedges: [4]SabBody.Coedge = undefined;
    for (&coedges, 0..) |*c, i| c.* = .{ .partner = null, .edge = i, .reversed = false, .loop = 0 };
    const body = SabBody{
        .faces = &.{.{ .surface = .{ .plane = .{ .p = .{ 0, 0, 0 }, .n = .{ 0, 0, 1 }, .x = .{ 1, 0, 0 } } }, .reversed = false, .loops = .{ 0, 1 } }},
        .loops = &.{.{ .face = 0, .first = 0, .end = 4 }},
        .coedges = &coedges,
        .edges = &edges,
        .points = &pts,
    };
    var decline: ?Decline = null;
    const tris = (try faces(gpa, body, 1e-3, &decline)) orelse return error.TestUnexpectedResult;
    defer gpa.free(tris);
    try std.testing.expect(tris.len >= 2);
    var area: f64 = 0;
    var drawn: usize = 0;
    var hidden: usize = 0;
    for (tris) |t| {
        const n = cross(sub(t.v[1], t.v[0]), sub(t.v[2], t.v[0]));
        area += n[2] / 2;
        for (t.drawn) |dr| {
            if (dr) drawn += 1 else hidden += 1;
        }
        for (t.v) |p| try std.testing.expect(@abs(p[2]) < 1e-12);
    }
    // The square's area, counter-clockwise about +z, and the outline drawn.
    try std.testing.expectApproxEqAbs(@as(f64, 1), area, 1e-9);
    try std.testing.expect(drawn >= 4);
    try std.testing.expect(hidden >= 2);
}
