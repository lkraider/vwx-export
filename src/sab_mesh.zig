// SPDX-License-Identifier: Apache-2.0
//! Triangles for the faces of a `SabBody`, for the export with `--vw-acis=0`.
//!
//! That export writes 3D faces where the default writes a 3DSOLID. A CSG solid with a curved
//! face that is not a B-surface, a sphere for example, has no faces from the CSG reader. The
//! XT reader still reads it exactly as a `SabBody` (`readXtSab`), and this module meshes that
//! body face by face:
//! - Each loop is the chain of its coedges. A line edge gives its two vertices. A spline edge
//!   is sampled until each chord lies within `tol` of the curve, and until the image of each
//!   chord's (u, v) midpoint on each spline face of the edge lies within `tol` of the curve:
//!   the trim mesher joins loop points straight in (u, v), and on a sphere such a segment
//!   leaves the edge. An edge is sampled once for every face that uses it.
//! - A spline face meshes on its own surface. A plane face meshes on a degree-1 patch that
//!   covers its loops in the plane's frame.
//! - Each face goes through `bspline.faceDomainIn` and `Surface.meshDomain`, the trim mesher
//!   of the B-surface faces, at the same tolerance.
//! A triangle edge is drawn when it runs along a loop, and hidden otherwise, as the planar
//! faces of a solid are written (`solidFaces`).

const std = @import("std");
const bspline = @import("bspline.zig");
const bspline_trim = @import("bspline_trim.zig");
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

/// The samples of one edge: `fine` meets the (u, v) test of `edgePoints`, `chord` the chord
/// test alone.
const Samples = struct { fine: []const V3, chord: []const V3 };

/// The loop budget of `bspline_trim`: a loop of more points, or loops of more points in all,
/// refuse with `TrimLoopPoints`.
pub const Budget = struct { loop: usize = bspline_trim.max_loop, total: usize = bspline_trim.max_total };

/// The triangles of every face of `body`, or null with `decline` set when a face cannot be
/// meshed. `tol` is the largest distance in export units of a triangle or a loop chord from
/// the body. The caller frees the slice.
pub fn faces(gpa: Allocator, body: SabBody, tol: f64, decline: *?Decline) !?[]Tri {
    return facesIn(gpa, body, tol, decline, .{});
}

/// `faces` with the loop budget `budget`. A face whose `fine` loops go over it, or are refused
/// by the trim or the mesher, takes the `chord` samples of its edges instead, so it meshes, or
/// declines with the same reason, wherever the chord test alone did.
pub fn facesIn(gpa: Allocator, body: SabBody, tol: f64, decline: *?Decline, budget: Budget) !?[]Tri {
    var out: std.ArrayList(Tri) = .empty;
    // A decline returns null after earlier faces have added triangles; `toOwnedSlice` leaves
    // the list empty, so this frees nothing on success.
    defer out.deinit(gpa);
    var arena_state = std.heap.ArenaAllocator.init(gpa);
    defer arena_state.deinit();
    const a = arena_state.allocator();
    // The spline surfaces and the edge samples live for the whole body.
    var body_state = std.heap.ArenaAllocator.init(gpa);
    defer body_state.deinit();
    const ba = body_state.allocator();
    const spl = try ba.alloc(?bspline.Surface, body.faces.len);
    for (body.faces, spl, 0..) |f, *sf, fi| sf.* = switch (f.surface) {
        .plane => null,
        .spline => |sp| splineSurface(ba, sp.sf) catch |e| {
            if (e == error.OutOfMemory) return e;
            decline.* = .{ .face = fi, .why = bspline.reason(e) };
            return null;
        },
    };
    const samples = try ba.alloc(?Samples, body.edges.len);
    @memset(samples, null);
    for (body.faces, 0..) |f, fi| {
        _ = arena_state.reset(.retain_capacity);
        const n_loops = f.loops[1] - f.loops[0];
        if (n_loops == 0) {
            decline.* = .{ .face = fi, .why = "no_loop" };
            return null;
        }
        const loops = try a.alloc([]const V3, n_loops);
        // The fine samples first. A face whose fine loops go over the budget, or that the
        // trim or the mesher refuses on them, takes the chord samples of its edges and their
        // result, refusal included, as before the (u, v) test.
        var m: bspline.Mesh = undefined;
        attempt: for ([_]bool{ true, false }) |fine| {
            var total: usize = 0;
            var over = false;
            for (loops, f.loops[0]..) |*l, li| {
                l.* = loopPoints(a, ba, body, body.loops[li], tol, spl, samples, fine) catch |e| {
                    if (e == error.OutOfMemory) return e;
                    if (fine) continue :attempt;
                    decline.* = .{ .face = fi, .why = bspline.reason(e) };
                    return null;
                };
                total += l.len;
                over = over or l.len > budget.loop;
            }
            if (fine and (over or total > budget.total)) continue;
            const s = surfaceOf(a, f.surface, loops) catch |e| {
                if (e == error.OutOfMemory) return e;
                if (fine) continue;
                decline.* = .{ .face = fi, .why = bspline.reason(e) };
                return null;
            };
            var why: bspline.Refusal = .{};
            const d = bspline.faceDomainIn(a, s, .{}, loops, null, tol, &why) catch |e| {
                if (e == error.OutOfMemory) return e;
                if (fine) continue;
                decline.* = .{ .face = fi, .why = bspline.reason(e) };
                return null;
            };
            m = s.meshDomain(a, .{}, d, .{ .tol = tol, .flip = f.reversed }) catch |e| {
                if (e == error.OutOfMemory) return e;
                if (fine) continue;
                decline.* = .{ .face = fi, .why = bspline.reason(e) };
                return null;
            };
            break;
        }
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
fn loopPoints(a: Allocator, ba: Allocator, body: SabBody, l: SabBody.Loop, tol: f64, spl: []const ?bspline.Surface, samples: []?Samples, fine: bool) ![]V3 {
    const cs = body.coedges[l.first..l.end];
    const pieces = try a.alloc([]V3, cs.len);
    for (cs, pieces) |c, *piece| {
        if (samples[c.edge] == null) samples[c.edge] = try edgePoints(ba, body, c.edge, tol, spl);
        const sm = samples[c.edge].?;
        piece.* = try a.dupe(V3, if (fine) sm.fine else sm.chord);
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

/// The points of edge `ei` from its first vertex to its second. A spline edge gives samples of
/// its curve, its own end points included, and `loopPoints` joins the edges within `tol`. Each
/// chord lies within `tol` of the curve, and so does the image of its (u, v) midpoint on each
/// spline surface of the faces that use the edge (`spl`). Where the (u, v) test is not met
/// by `max_samples` points, as near a pole where u is undefined, the first sampling that meets
/// the chord test is kept. `chord` is that first sampling.
fn edgePoints(a: Allocator, body: SabBody, ei: usize, tol: f64, spl: []const ?bspline.Surface) !Samples {
    const e = body.edges[ei];
    var surfs: [4]bspline.Surface = undefined;
    var n_surfs: usize = 0;
    for (body.coedges) |c| {
        if (c.edge != ei or n_surfs == surfs.len) continue;
        if (spl[body.loops[c.loop].face]) |sf| {
            surfs[n_surfs] = sf;
            n_surfs += 1;
        }
    }
    switch (e.curve) {
        .line => {
            const out = try a.alloc(V3, 2);
            out[0] = body.points[e.v[0]];
            out[1] = body.points[e.v[1]];
            return .{ .fine = out, .chord = out };
        },
        .spline => |sp| {
            const c = try curveOf(a, sp);
            var chord_ok: ?[]V3 = null;
            // The (u, v) of each sample on each surface, found once: a sample of one pass is
            // sample 2i of the next.
            var prev: [4][]?Uv = .{ &.{}, &.{}, &.{}, &.{} };
            var n: usize = 8;
            while (n <= max_samples) : (n *= 2) {
                const out = try a.alloc(V3, n + 1);
                var ok = true;
                var on_surface = true;
                for (out, 0..) |*p, i| p.* = try c.eval(param(e.t, i, n));
                var uv: [4][]?Uv = undefined;
                for (uv[0..n_surfs], prev[0..n_surfs]) |*u, pv| {
                    u.* = try a.alloc(?Uv, n + 1);
                    @memset(u.*, null);
                    for (pv, 0..) |x, i| u.*[2 * i] = x;
                }
                for (0..n) |i| {
                    const mid = try c.eval(param(e.t, 2 * i + 1, 2 * n));
                    if (segDist(mid, out[i], out[i + 1]) > tol) {
                        ok = false;
                        break;
                    }
                    if (on_surface) for (surfs[0..n_surfs], uv[0..n_surfs]) |sf, u| {
                        if (!uvChordOn(sf, uvAt(sf, u, out, i), uvAt(sf, u, out, i + 1), mid, tol)) {
                            on_surface = false;
                            break;
                        }
                    };
                }
                prev = uv;
                if (ok and chord_ok == null) chord_ok = out;
                if (ok and on_surface) return .{ .fine = out, .chord = chord_ok.? };
            }
            const chord = chord_ok orelse return error.EdgeSamples;
            return .{ .fine = chord, .chord = chord };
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

/// Points of the untrimmed surface `sf` on a grid over its whole domain: `per_span` steps in
/// each knot span of each direction, the span ends included. A direction with more spans takes
/// fewer steps per span, so that it has at most `max_side` + 1 points; past `max_side` spans it
/// takes the knots alone, one point per span and the end.
/// The points lie on the surface, so they bound its faces from outside, where the control net
/// can reach past the surface. Errors when the surface does not read. `a` owns the result.
pub fn surfaceSamples(a: Allocator, sf: SabSurface, per_span: usize, max_side: usize) ![]V3 {
    const s = try splineSurface(a, sf);
    var ts: [2]std.ArrayList(f64) = .{ .empty, .empty };
    for ([2]bspline.Basis{ s.bu, s.bv }, &ts) |b, *t| {
        var spans: usize = 0;
        for (b.degree..b.n) |k| spans += @intFromBool(b.u[k + 1] > b.u[k]);
        const per = @max(1, @min(per_span, max_side / @max(spans, 1)));
        for (b.degree..b.n) |k| {
            if (!(b.u[k + 1] > b.u[k])) continue;
            for (0..per) |i| try t.append(a, b.u[k] + (b.u[k + 1] - b.u[k]) * @as(f64, @floatFromInt(i)) / @as(f64, @floatFromInt(per)));
        }
        try t.append(a, b.hi());
    }
    const out = try a.alloc(V3, ts[0].items.len * ts[1].items.len);
    for (ts[0].items, 0..) |u, i| for (ts[1].items, 0..) |v, j| {
        out[i * ts[1].items.len + j] = try s.eval(u, v);
    };
    return out;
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

/// The (u, v) of a sample on a surface, or none when it does not invert.
const Uv = struct { u: f64, v: f64, ok: bool };

/// The (u, v) of sample `i` of `pts` on `s`, inverted on first use and kept in `cache`.
fn uvAt(s: bspline.Surface, cache: []?Uv, pts: []const V3, i: usize) Uv {
    if (cache[i]) |x| return x;
    const got: Uv = if (bspline.invert(s, .{}, pts[i])) |x| .{ .u = x.u, .v = x.v, .ok = true } else |_| .{ .u = 0, .v = 0, .ok = false };
    cache[i] = got;
    return got;
}

/// True when the point of `s` at the (u, v) midpoint of samples `a0` and `a1` lies within
/// `tol` of `mid`, the curve point between them. The midpoint runs the shorter way across the
/// seam of a closed direction. A sample that does not invert passes: the trim mesher refuses
/// it itself.
fn uvChordOn(s: bspline.Surface, a0: Uv, a1: Uv, mid: V3, tol: f64) bool {
    if (!a0.ok or !a1.ok) return true;
    const r = s.domain();
    const um = seamMid(a0.u, a1.u, r.u0, r.u1, s.closed_u);
    const vm = seamMid(a0.v, a1.v, r.v0, r.v1, s.closed_v);
    const q = s.eval(um, vm) catch return true;
    return dist(q, mid) <= tol;
}

/// The midpoint of `x0` and `x1` in [lo, hi], the shorter way around when `closed`.
fn seamMid(x0: f64, x1: f64, lo: f64, hi: f64, closed: bool) f64 {
    var d = x1 - x0;
    const w = hi - lo;
    if (closed and @abs(d) > 0.5 * w) d -= std.math.sign(d) * w;
    var m = x0 + 0.5 * d;
    if (closed) {
        if (m < lo) m += w;
        if (m > hi) m -= w;
    }
    return m;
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

test "surfaceSamples: a direction of many knot spans keeps to max_side + 1 points, and past max_side spans takes its knots" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    // Degree 1 in both directions: `spans` spans in u, 1 in v. The points lie on the plane
    // z = 0 at (i, j).
    for ([_][3]usize{ .{ 1, 65, 65 }, .{ 4, 257, 65 }, .{ 40, 241, 65 }, .{ 256, 257, 65 }, .{ 300, 301, 65 } }) |c| {
        const spans = c[0];
        const knots = try a.alloc(f64, spans + 3);
        knots[0] = 0;
        for (0..spans + 1) |i| knots[i + 1] = @floatFromInt(i);
        knots[spans + 2] = @floatFromInt(spans);
        const pts = try a.alloc(V3, 2 * (spans + 1));
        for (0..spans + 1) |i| for (0..2) |j| {
            pts[i * 2 + j] = .{ @floatFromInt(i), @floatFromInt(j), 0 };
        };
        const sf = SabSurface{ .n = .{ spans + 1, 2 }, .degree = .{ 1, 1 }, .knots = .{ knots, &.{ 0, 0, 1, 1 } }, .points = pts, .weights = null };
        const got = try surfaceSamples(a, sf, 64, 256);
        try std.testing.expectEqual(c[1] * c[2], got.len);
        // The first and last points are the corners of the domain.
        try std.testing.expectEqual(V3{ 0, 0, 0 }, got[0]);
        try std.testing.expectEqual(V3{ @floatFromInt(spans), 1, 0 }, got[got.len - 1]);
    }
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

test "faces: a body that declines on a later face frees the triangles of the faces before it" {
    // std.testing.allocator fails the test on any block left allocated.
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
    const plane = SabBody.Surface{ .plane = .{ .p = .{ 0, 0, 0 }, .n = .{ 0, 0, 1 }, .x = .{ 1, 0, 0 } } };
    // Face 0 is the unit square, which meshes; face 1 has no loop, so the body declines there.
    const body = SabBody{
        .faces = &.{ .{ .surface = plane, .reversed = false, .loops = .{ 0, 1 } }, .{ .surface = plane, .reversed = false, .loops = .{ 1, 1 } } },
        .loops = &.{.{ .face = 0, .first = 0, .end = 4 }},
        .coedges = &coedges,
        .edges = &edges,
        .points = &pts,
    };
    var decline: ?Decline = null;
    try std.testing.expect(try faces(std.testing.allocator, body, 1e-3, &decline) == null);
    try std.testing.expectEqual(@as(usize, 1), decline.?.face);
    try std.testing.expectEqualStrings("no_loop", decline.?.why);
}
