// SPDX-License-Identifier: Apache-2.0
//! General trim domains for `bspline.faceDomain` and their triangulation.
//!
//! `loopTrim` accepts the loops of one face as a region in the parameters of a surface. The
//! region is the set of parameters with an odd number of loop crossings on a ray. Loops may
//! hold holes, concave corners, disconnected islands and, on a surface closed in one
//! direction, rings around the closed direction and loops across the seam.
//!
//! Parameter plane. The mesher works in (a, b). On a surface closed in v only, a = v and
//! b = u. Otherwise a = u and b = v. Loop points are inverted onto the surface. A parameter
//! within 1e-9 of the parameter range from a knot or a domain end is set to that knot.
//! Consecutive points are joined by straight parameter segments. On a closed surface each
//! segment runs the shorter way around a. A segment that crosses the seam is split there;
//! an end on the seam lies on the side the segment reaches. The pieces lie in the domain
//! strip. A piece on the seam lies on the seam side where the region is.
//!
//! Poles. A boundary b = const of a closed surface that lies within `tol` of one point is a
//! pole: one point of the surface and a whole line of parameters. A loop through a pole that
//! runs once around a, as on a face cut open along its seam from the pole, closes along the
//! pole line once around a. Its region lies on the pole's side, so such a loop that has the
//! region on its right is walked backwards at once.
//!
//! Checks, in order. Every refusal is a `bspline.Error`.
//! - `Segments`: `tol` is not a positive finite number.
//! - `TrimLoops`: no loop, a loop of fewer than 3 points, or fewer than 3 nonzero pieces.
//! - `TrimLoopPoints`: a loop above `max_loop` points or all loops above `max_total` points.
//! - `ParameterNonfinite` and `TrimOffSurface`: a point is not finite or lies farther than
//!   `tol` from the surface.
//! - `TrimWinding`: a surface closed in both directions, a loop that runs around a more than
//!   once, or an odd number of loops that run around a. A loop closed along a pole line runs
//!   around a no times.
//! - `TrimOrientation`: one loop has the region on its left and another on its right.
//! - `TrimCrossing`: two pieces touch anywhere except the shared end of consecutive pieces,
//!   or consecutive pieces run back over each other.
//!
//! Mesh. `meshLoops` cuts a tensor grid over the region bounding box along the region
//! boundary. The grid starts with the knot lines. Each cell keeps the part of the region
//! inside it. That part is traced along the boundary pieces and the cell sides, then split
//! into triangles by ear clipping in (a, b). Vertices on a grid line are shared by the cells
//! on both sides. A cell whose triangles deviate more than `bspline.stop_share` of the
//! tolerance (a margin, as points between the samples can deviate more) at 7 sample points
//! each (the centroid, the edge midpoints and three points between) splits its column, its
//! row or both by edge sag. A cell with a closed boundary inside it, or a trace or ear
//! clipping that fails, splits both. Only marked columns and rows split. The deviation is
//! `Bound.sampled`. It excludes `Domain.max_dist`, the distance of the source loop points
//! from the surface. `Mesh.proved` is the largest Hessian bound of
//! `bspline.Curvature` over the triangles. It is null when a triangle crosses a knot where
//! the surface is C0.
//!
//! Storage. `loopTrim` keeps the loop data on the stack. `loopTrimIn` and `meshLoops` keep it
//! in an allocator, sized to the loops.

const std = @import("std");
const bspline = @import("bspline.zig");
const Allocator = std.mem.Allocator;
const V3 = bspline.V3;
const Surface = bspline.Surface;
const Place = bspline.Place;
const Domain = bspline.Domain;
const Mesh = bspline.Mesh;
const MeshOptions = bspline.MeshOptions;
const Error = bspline.Error;
const Rect = bspline.Rect;

/// The most points of one loop.
pub const max_loop = 1024;
/// The most points of all loops of one face.
pub const max_total = 2048;
/// A seam crossing adds one piece per segment. A pole run adds two pieces per loop, which
/// `Prep.alloc` makes room for; in this store a loop set that needs them all refuses with
/// `TrimLoopPoints`.
const max_pieces = 2 * max_total;
/// The most refinement passes of `meshLoops`.
const max_pass = 40;

const P2 = [2]f64;

const Piece = struct { p: P2, q: P2, loop: u32 };

/// Loop points in (a, b) and the pieces between them. The slices come from `Store` or from
/// `Prep.alloc`.
const Prep = struct {
    ab: []P2,
    /// First point of each loop in `ab`. `first[loops.len]` is the total.
    first: []u32,
    nloops: usize = 0,
    pieces: []Piece,
    /// First piece of each loop. `pfirst[nloops]` is the piece count.
    pfirst: []u32,
    n: usize = 0,
    swap: bool = false,
    closed: bool = false,
    /// The surface domain in (a, b).
    lo: P2 = .{ 0, 0 },
    hi: P2 = .{ 0, 0 },
    max_dist: f64 = 0,
    /// Some loop runs around a.
    winds: bool = false,
    /// The surface boundary at b = lo[1] and at b = hi[1] is one point, a pole.
    pole: [2]bool = .{ false, false },
    /// Some loop through a pole has the region on its right (see `build`).
    pole_right: bool = false,

    /// Checks the loop and point counts. Returns the point total.
    fn countPoints(loops: []const []const V3) Error!usize {
        if (loops.len == 0) return error.TrimLoops;
        var total: usize = 0;
        for (loops) |l| {
            if (l.len < 3) return error.TrimLoops;
            if (l.len > max_loop) return error.TrimLoopPoints;
            total += l.len;
        }
        if (total > max_total) return error.TrimLoopPoints;
        return total;
    }

    /// Slices sized to `loops` in `gpa`. A segment adds at most two pieces. A loop set that
    /// `countPoints` refuses gets empty slices, and `init` returns the refusal.
    fn alloc(gpa: Allocator, loops: []const []const V3) Allocator.Error!Prep {
        const total = countPoints(loops) catch 0;
        const nl = if (total == 0) 0 else loops.len + 1;
        const ab = try gpa.alloc(P2, total);
        errdefer gpa.free(ab);
        const first = try gpa.alloc(u32, nl);
        errdefer gpa.free(first);
        const pieces = try gpa.alloc(Piece, 2 * total + 2 * nl);
        errdefer gpa.free(pieces);
        const pfirst = try gpa.alloc(u32, nl);
        return .{ .ab = ab, .first = first, .pieces = pieces, .pfirst = pfirst };
    }

    fn free(prep: Prep, gpa: Allocator) void {
        gpa.free(prep.ab);
        gpa.free(prep.first);
        gpa.free(prep.pieces);
        gpa.free(prep.pfirst);
    }

    fn init(prep: *Prep, s: Surface, place: Place, loops: []const []const V3, tol: f64) Error!void {
        if (!(tol > 0) or !std.math.isFinite(tol)) return error.Segments;
        if (loops.len == 0) return error.TrimLoops;
        if (s.closed_u and s.closed_v) return error.TrimWinding;
        const total = try countPoints(loops);
        if (total > prep.ab.len or loops.len + 1 > prep.first.len or loops.len + 1 > prep.pfirst.len) return error.TrimLoopPoints;
        prep.swap = s.closed_v and !s.closed_u;
        prep.closed = s.closed_u or s.closed_v;
        const d = s.domain();
        prep.lo = if (prep.swap) .{ d.v0, d.u0 } else .{ d.u0, d.v0 };
        prep.hi = if (prep.swap) .{ d.v1, d.u1 } else .{ d.u1, d.v1 };
        prep.nloops = loops.len;
        prep.max_dist = 0;
        var at: usize = 0;
        for (loops, 0..) |l, li| {
            prep.first[li] = @intCast(at);
            for (l) |p| {
                if (!finite3(p)) return error.ParameterNonfinite;
                const iv = try bspline.invert(s, place, p);
                if (!(iv.dist <= tol)) return error.TrimOffSurface;
                prep.max_dist = @max(prep.max_dist, iv.dist);
                const u = snapKnot(s.bu, iv.u);
                const v = snapKnot(s.bv, iv.v);
                prep.ab[at] = if (prep.swap) .{ v, u } else .{ u, v };
                at += 1;
            }
        }
        prep.first[loops.len] = @intCast(at);
        if (prep.closed) for (0..2) |e| {
            // A pole: the boundary at this b lies within `tol` of one point at 8 values of a.
            const b = if (e == 0) prep.lo[1] else prep.hi[1];
            var q: [8]V3 = undefined;
            for (&q, 0..) |*x, k| {
                const a = prep.lo[0] + (prep.hi[0] - prep.lo[0]) * @as(f64, @floatFromInt(k)) / 8;
                x.* = place.apply(try if (prep.swap) s.eval(b, a) else s.eval(a, b));
            }
            prep.pole[e] = for (q[1..]) |x| {
                if (!(dist3(x, q[0]) <= tol)) break false;
            } else true;
        };
        // On a whole horn torus both pole lines are the one point on the axis, so a loop point
        // there inverts to either. It takes the pole line nearer its neighbours in the loop.
        if (prep.pole[0] and prep.pole[1]) {
            const p0 = place.apply(try if (prep.swap) s.eval(prep.lo[1], prep.lo[0]) else s.eval(prep.lo[0], prep.lo[1]));
            const p1 = place.apply(try if (prep.swap) s.eval(prep.hi[1], prep.lo[0]) else s.eval(prep.lo[0], prep.hi[1]));
            if (dist3(p0, p1) <= tol) for (0..loops.len) |li| {
                const st = prep.first[li];
                const len = prep.first[li + 1] - st;
                for (0..len) |k| {
                    const p = &prep.ab[st + k];
                    if (p[1] != prep.lo[1] and p[1] != prep.hi[1]) continue;
                    const nb = (prep.ab[st + (k + len - 1) % len][1] + prep.ab[st + (k + 1) % len][1]) / 2;
                    p[1] = if (nb - prep.lo[1] <= prep.hi[1] - nb) prep.lo[1] else prep.hi[1];
                }
            };
        }
    }

    /// The a step of the segment from p to q the shorter way around a closed a, or null for a
    /// segment along the seam. `segment` adds the same step to the turn.
    fn aStep(prep: *const Prep, p: P2, q: P2) ?f64 {
        const lo = prep.lo[0];
        const hi = prep.hi[0];
        const period = hi - lo;
        if ((p[0] == lo or p[0] == hi) and (q[0] == lo or q[0] == hi)) return null;
        var d = q[0] - p[0];
        if (d > period / 2) d -= period else if (d <= -period / 2) d += period;
        return d;
    }

    /// Whether loop point `p` lies on a pole.
    fn onPole(prep: *const Prep, p: P2) bool {
        return prep.pole[0] and p[1] == prep.lo[1] or prep.pole[1] and p[1] == prep.hi[1];
    }

    /// Adds the run of `turns` periods along the pole line from the end of the last piece.
    /// It crosses the seam once, so it adds at most two pieces.
    fn poleRun(prep: *Prep, li: u32, turns: f64) Error!void {
        const lo = prep.lo[0];
        const hi = prep.hi[0];
        const e = prep.pieces[prep.n - 1].q;
        if (turns > 0) {
            try prep.push(e, .{ hi, e[1] }, li);
            return prep.push(.{ lo, e[1] }, e, li);
        }
        try prep.push(e, .{ lo, e[1] }, li);
        return prep.push(.{ hi, e[1] }, e, li);
    }

    /// Builds the pieces. `reverse` walks every loop backwards.
    fn build(prep: *Prep, reverse: bool) Error!void {
        prep.n = 0;
        prep.pole_right = false;
        var winding: usize = 0;
        const period = prep.hi[0] - prep.lo[0];
        for (0..prep.nloops) |li| {
            prep.pfirst[li] = @intCast(prep.n);
            const st = prep.first[li];
            const len = prep.first[li + 1] - st;
            var turn: f64 = 0;
            // A loop through a pole that runs once around a, as on a face cut open along its
            // seam from the pole, closes along the pole line: the pole is one point of the
            // surface and a whole line of parameters. The run goes once around a against the
            // loop's turn, after the first segment that ends on the pole.
            var pole_turns: f64 = 0;
            if (prep.closed and (prep.pole[0] or prep.pole[1])) {
                var pre: f64 = 0;
                var at_lo: ?bool = null;
                for (0..len) |k| {
                    const p = prep.ab[st + k];
                    pre += prep.aStep(p, prep.ab[st + (k + 1) % len]) orelse 0;
                    if (at_lo == null and prep.onPole(p)) at_lo = prep.pole[0] and p[1] == prep.lo[1];
                }
                const r = @round(pre / period);
                if (at_lo != null and @abs(pre / period - r) <= 1e-6 and @abs(r) == 1) {
                    pole_turns = if (reverse) r else -r;
                    // Walked forwards, the loop has the region on its left when it runs
                    // against a (r = -1) above a pole at lo[1], or along a below a pole at
                    // hi[1]. The seam pieces assume the region on the left.
                    if (!reverse and (at_lo.? != (r < 0))) prep.pole_right = true;
                }
            }
            // A loop that only runs along the seam, up from one pole to the other and back down,
            // as on a whole horn torus, bounds the whole domain: each pole line closes it where
            // the walk reaches that pole.
            const seam_only = prep.closed and prep.pole[0] and prep.pole[1] and for (0..len) |k| {
                if (prep.aStep(prep.ab[st + k], prep.ab[st + (k + 1) % len]) != null) break false;
            } else true;
            for (0..len) |k| {
                const k0 = if (reverse) len - 1 - k else k;
                const k1 = if (reverse) (2 * len - 2 - k) % len else (k + 1) % len;
                const n0 = prep.n;
                try prep.segment(prep.ab[st + k0], prep.ab[st + k1], @intCast(li), &turn);
                if (seam_only and prep.n > n0 and prep.onPole(prep.ab[st + k1])) {
                    const e = prep.pieces[prep.n - 1].q;
                    try prep.push(e, .{ if (e[0] == prep.hi[0]) prep.lo[0] else prep.hi[0], e[1] }, @intCast(li));
                }
                if (pole_turns != 0 and prep.onPole(prep.ab[st + k1]) and prep.n > prep.pfirst[li]) {
                    try prep.poleRun(@intCast(li), pole_turns);
                    turn += pole_turns * period;
                    pole_turns = 0;
                }
            }
            if (prep.n - prep.pfirst[li] < 3) return error.TrimLoops;
            if (prep.closed) {
                const t = turn / period;
                const r = @round(t);
                if (!(@abs(t - r) <= 1e-6) or @abs(r) > 1) return error.TrimWinding;
                if (r != 0) winding += 1;
            }
        }
        prep.pfirst[prep.nloops] = @intCast(prep.n);
        if (winding % 2 == 1) return error.TrimWinding;
        prep.winds = winding > 0;
    }

    fn push(prep: *Prep, p: P2, q: P2, li: u32) Error!void {
        if (p[0] == q[0] and p[1] == q[1]) return;
        if (prep.n >= prep.pieces.len) return error.TrimLoopPoints;
        prep.pieces[prep.n] = .{ .p = p, .q = q, .loop = li };
        prep.n += 1;
    }

    /// Adds the pieces of the parameter segment from p to q. `turn` sums the a steps.
    fn segment(prep: *Prep, p: P2, q: P2, li: u32, turn: *f64) Error!void {
        if (!prep.closed) return prep.push(p, q, li);
        const lo = prep.lo[0];
        const hi = prep.hi[0];
        const period = hi - lo;
        const ps = p[0] == lo or p[0] == hi;
        const qs = q[0] == lo or q[0] == hi;
        if (ps and qs) {
            // Along the seam. The region lies left of the walk: +a for -b, -a for +b.
            if (p[1] == q[1]) return;
            const x = if (q[1] < p[1]) lo else hi;
            return prep.push(.{ x, p[1] }, .{ x, q[1] }, li);
        }
        const raw = q[0] - p[0];
        var d = raw;
        if (d > period / 2) d -= period else if (d <= -period / 2) d += period;
        turn.* += d;
        if (d == raw) return prep.push(p, q, li);
        // An end on the seam lies on the side the segment reaches: no split there.
        if (qs) return prep.push(p, .{ if (d > 0) hi else lo, q[1] }, li);
        if (ps) return prep.push(.{ if (d > 0) lo else hi, p[1] }, q, li);
        if (d > 0) {
            const t = (hi - p[0]) / (q[0] + period - p[0]);
            const b = p[1] + t * (q[1] - p[1]);
            try prep.push(p, .{ hi, b }, li);
            return prep.push(.{ lo, b }, q, li);
        }
        const t = (p[0] - lo) / (p[0] - (q[0] - period));
        const b = p[1] + t * (q[1] - p[1]);
        try prep.push(p, .{ lo, b }, li);
        return prep.push(.{ hi, b }, q, li);
    }

    /// Whether the region lies left of every loop. Each loop is tested at the midpoint of its
    /// piece with the largest a step: the point beside it on its left is inside when a
    /// downward ray from it crosses an odd number of pieces.
    fn regionLeft(prep: *const Prep) Error!bool {
        var res: ?bool = null;
        for (0..prep.nloops) |li| {
            var m: ?usize = null;
            var best: f64 = 0;
            for (prep.pfirst[li]..prep.pfirst[li + 1]) |k| {
                const da = @abs(prep.pieces[k].q[0] - prep.pieces[k].p[0]);
                if (da > best) {
                    best = da;
                    m = k;
                }
            }
            const mi = m orelse return error.TrimLoops;
            const pc = prep.pieces[mi];
            const x = (pc.p[0] + pc.q[0]) / 2;
            const y = (pc.p[1] + pc.q[1]) / 2;
            var count: usize = if (pc.q[0] > pc.p[0]) 1 else 0;
            for (prep.pieces[0..prep.n], 0..) |o, k| {
                if (k == mi) continue;
                if ((o.p[0] <= x) == (o.q[0] <= x)) continue;
                const bx = o.p[1] + (x - o.p[0]) / (o.q[0] - o.p[0]) * (o.q[1] - o.p[1]);
                if (bx < y) count += 1;
            }
            const inside = count % 2 == 1;
            if (res) |r| {
                if (r != inside) return error.TrimOrientation;
            } else res = inside;
        }
        return res.?;
    }

    fn loopOf(prep: *const Prep, k: usize) usize {
        return prep.pieces[k].loop;
    }

    fn checkCrossing(prep: *const Prep) Error!void {
        const ps = prep.pieces[0..prep.n];
        for (ps, 0..) |x, i| {
            const li = x.loop;
            const lf = prep.pfirst[li];
            const ll = prep.pfirst[li + 1] - 1;
            for (ps[i + 1 ..], i + 1..) |y, j| {
                if (@max(x.p[0], x.q[0]) < @min(y.p[0], y.q[0]) or @max(y.p[0], y.q[0]) < @min(x.p[0], x.q[0])) continue;
                if (@max(x.p[1], x.q[1]) < @min(y.p[1], y.q[1]) or @max(y.p[1], y.q[1]) < @min(x.p[1], x.q[1])) continue;
                if (y.loop == li) {
                    if (j == i + 1 and eq(x.q, y.p)) {
                        if (backOver(x.p, x.q, y.q)) return error.TrimCrossing;
                        continue;
                    }
                    if (i == lf and j == ll and eq(y.q, x.p)) {
                        if (backOver(y.p, y.q, x.q)) return error.TrimCrossing;
                        continue;
                    }
                }
                if (touch(x.p, x.q, y.p, y.q)) return error.TrimCrossing;
            }
        }
    }

    /// The bounding box of the pieces in (a, b). A region around a takes the full a range.
    fn box(prep: *const Prep) [2]P2 {
        var lo: P2 = @splat(std.math.inf(f64));
        var hi: P2 = @splat(-std.math.inf(f64));
        for (prep.pieces[0..prep.n]) |pc| for ([_]P2{ pc.p, pc.q }) |p| for (0..2) |c| {
            lo[c] = @min(lo[c], p[c]);
            hi[c] = @max(hi[c], p[c]);
        };
        if (prep.winds) {
            lo[0] = prep.lo[0];
            hi[0] = prep.hi[0];
        }
        return .{ lo, hi };
    }

    /// Inverts, orients and checks the loops. The pieces end with the region on their left.
    fn run(prep: *Prep, s: Surface, place: Place, loops: []const []const V3, tol: f64) Error!bool {
        try prep.init(s, place, loops, tol);
        try prep.build(false);
        if (prep.pole_right) {
            // A loop through a pole has the region on its right: walk every loop backwards.
            try prep.build(true);
            try prep.checkCrossing();
            if (!try prep.regionLeft()) return error.TrimOrientation;
            return false;
        }
        // Ray parity is defined only for loops that do not cross.
        try prep.checkCrossing();
        const left = try prep.regionLeft();
        if (!left) try prep.build(true);
        return left;
    }
};

/// Storage for the largest loop set that `Prep.countPoints` accepts.
const Store = struct {
    ab: [max_total]P2,
    first: [max_total + 1]u32,
    pieces: [max_pieces]Piece,
    pfirst: [max_total + 1]u32,

    fn prep(st: *Store) Prep {
        return .{ .ab = &st.ab, .first = &st.first, .pieces = &st.pieces, .pfirst = &st.pfirst };
    }
};

fn dist3(a: V3, b: V3) f64 {
    return @sqrt((a[0] - b[0]) * (a[0] - b[0]) + (a[1] - b[1]) * (a[1] - b[1]) + (a[2] - b[2]) * (a[2] - b[2]));
}

fn finite3(a: V3) bool {
    return std.math.isFinite(a[0]) and std.math.isFinite(a[1]) and std.math.isFinite(a[2]);
}

fn snapKnot(b: bspline.Basis, x: f64) f64 {
    const eps = 1e-9 * (b.hi() - b.lo());
    var k = b.degree;
    while (k <= b.n) : (k += 1) if (@abs(x - b.u[k]) <= eps) return b.u[k];
    return x;
}

fn eq(p: P2, q: P2) bool {
    return p[0] == q[0] and p[1] == q[1];
}

fn orient(a: P2, b: P2, c: P2) f64 {
    return (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0]);
}

/// The orientation of a, b, c, set to 0 within 1e-12 of |b - a| |c - a|. Inverted loop
/// parameters carry rounding error, so exact collinear tests miss collinear points.
fn orientEps(a: P2, b: P2, c: P2) f64 {
    const o = orient(a, b, c);
    const scale = @sqrt(((b[0] - a[0]) * (b[0] - a[0]) + (b[1] - a[1]) * (b[1] - a[1])) * ((c[0] - a[0]) * (c[0] - a[0]) + (c[1] - a[1]) * (c[1] - a[1])));
    return if (@abs(o) <= 1e-12 * scale) 0 else o;
}

/// Whether c lies on the closed segment a-b, given that the three are collinear.
fn onSeg(a: P2, b: P2, c: P2) bool {
    const e = 1e-12 * (@abs(b[0] - a[0]) + @abs(b[1] - a[1]));
    return @min(a[0], b[0]) - e <= c[0] and c[0] <= @max(a[0], b[0]) + e and @min(a[1], b[1]) - e <= c[1] and c[1] <= @max(a[1], b[1]) + e;
}

/// Whether the closed segments p1-q1 and p2-q2 share a point.
fn touch(p1: P2, q1: P2, p2: P2, q2: P2) bool {
    const d1 = orientEps(p1, q1, p2);
    const d2 = orientEps(p1, q1, q2);
    const d3 = orientEps(p2, q2, p1);
    const d4 = orientEps(p2, q2, q1);
    if ((d1 > 0 and d2 < 0 or d1 < 0 and d2 > 0) and (d3 > 0 and d4 < 0 or d3 < 0 and d4 > 0)) return true;
    if (d1 == 0 and onSeg(p1, q1, p2)) return true;
    if (d2 == 0 and onSeg(p1, q1, q2)) return true;
    if (d3 == 0 and onSeg(p2, q2, p1)) return true;
    if (d4 == 0 and onSeg(p2, q2, q1)) return true;
    return false;
}

/// Whether the step s -> r runs back over the step p -> s.
fn backOver(p: P2, s: P2, r: P2) bool {
    if (orientEps(s, p, r) != 0) return false;
    return (p[0] - s[0]) * (r[0] - s[0]) + (p[1] - s[1]) * (r[1] - s[1]) > 0;
}

/// Checks the loops of one face as a general region of `s`. See the file comment.
/// `tol` is the largest allowed distance in document units from a loop point to the surface.
/// The domain borrows `loops`. They must stay valid until `meshLoops` returns. The loop data
/// takes about 210 KB of stack. `loopTrimIn` keeps it in an allocator.
pub fn loopTrim(s: Surface, place: Place, loops: []const []const V3, tol: f64) Error!Domain {
    var store: Store = undefined;
    var prep = store.prep();
    return domainOf(&prep, s, place, loops, tol);
}

/// `loopTrim` with the loop data in `gpa`, sized to `loops`.
pub fn loopTrimIn(gpa: Allocator, s: Surface, place: Place, loops: []const []const V3, tol: f64) (Error || Allocator.Error)!Domain {
    var prep = try Prep.alloc(gpa, loops);
    defer prep.free(gpa);
    return domainOf(&prep, s, place, loops, tol);
}

fn domainOf(prep: *Prep, s: Surface, place: Place, loops: []const []const V3, tol: f64) Error!Domain {
    const left = try prep.run(s, place, loops, tol);
    const bx = prep.box();
    const r: Rect = if (prep.swap)
        .{ .u0 = bx[0][1], .u1 = bx[1][1], .v0 = bx[0][0], .v1 = bx[1][0] }
    else
        .{ .u0 = bx[0][0], .u1 = bx[1][0], .v0 = bx[0][1], .v1 = bx[1][1] };
    // A swap mirrors the loop orientation between (a, b) and (u, v).
    return .{ .kind = .loops, .rect = r, .clockwise = left == prep.swap, .max_dist = prep.max_dist, .loops = loops, .tol = tol };
}

/// Triangles over a `.loops` domain from `loopTrim`. `place` must be the placement that
/// built `d`. The default winding has normal du x dv. `error.ToleranceNotReached` means the
/// mesh needs more than `opts.max_points` points or a grid above 16·`opts.max_points` cells.
/// `error.TrimMesh` means a cell trace failed after `max_pass` passes or at a cell width of
/// 1e-12 of the range.
pub fn meshLoops(s: Surface, gpa: Allocator, place: Place, d: Domain, opts: MeshOptions) (Error || Allocator.Error)!Mesh {
    if (d.kind != .loops) return error.TrimLoops;
    if (!(opts.tol > 0) or !std.math.isFinite(opts.tol)) return error.Segments;
    var prep_store = try Prep.alloc(gpa, d.loops);
    defer prep_store.free(gpa);
    const prep = &prep_store;
    _ = try prep.run(s, place, d.loops, d.tol);
    const curv = try bspline.Curvature.init(gpa, s, place);
    defer curv.deinit(gpa);
    const bx = prep.box();
    const ba = if (prep.swap) s.bv else s.bu;
    const bb = if (prep.swap) s.bu else s.bv;
    var as = try knotLines(gpa, ba, bx[0][0], bx[1][0]);
    defer as.deinit(gpa);
    var bs = try knotLines(gpa, bb, bx[0][1], bx[1][1]);
    defer bs.deinit(gpa);
    const range = P2{ bx[1][0] - bx[0][0], bx[1][1] - bx[0][1] };
    if (!(range[0] > 0) or !(range[1] > 0)) return error.TrimLoops;
    var pass: usize = 0;
    while (true) : (pass += 1) {
        var arena = std.heap.ArenaAllocator.init(gpa);
        defer arena.deinit();
        var b = Build{
            .a = arena.allocator(),
            .s = s,
            .place = place,
            .prep = prep,
            .as = as.items,
            .bs = bs.items,
            .range = range,
            .tol = opts.tol,
            .flip = prep.swap != opts.flip,
            .max_points = opts.max_points,
            .curv = &curv,
        };
        try b.run();
        if (b.marked == 0) {
            return b.finish(gpa, .{ seg(ba, as.items), seg(bb, bs.items) }, prep.swap);
        }
        if (pass + 1 >= max_pass or b.tiny) return if (b.complex > 0) error.TrimMesh else error.ToleranceNotReached;
        try refine(gpa, &as, b.col);
        try refine(gpa, &bs, b.row);
        const cells = std.math.mul(usize, as.items.len - 1, bs.items.len - 1) catch return error.ToleranceNotReached;
        if (cells / 16 > opts.max_points) return error.ToleranceNotReached;
    }
}

/// The domain ends lo and hi and every knot strictly between them.
fn knotLines(gpa: Allocator, b: bspline.Basis, lo: f64, hi: f64) Allocator.Error!std.ArrayList(f64) {
    var out = std.ArrayList(f64).empty;
    errdefer out.deinit(gpa);
    try out.append(gpa, lo);
    var k = b.degree;
    while (k <= b.n) : (k += 1) {
        const t = b.u[k];
        if (t > lo and t < hi and t > out.items[out.items.len - 1]) try out.append(gpa, t);
    }
    try out.append(gpa, hi);
    return out;
}

fn refine(gpa: Allocator, lines: *std.ArrayList(f64), mark: []const bool) Allocator.Error!void {
    var out = std.ArrayList(f64).empty;
    errdefer out.deinit(gpa);
    for (lines.items[0 .. lines.items.len - 1], 0..) |t, i| {
        try out.append(gpa, t);
        if (mark[i]) try out.append(gpa, (t + lines.items[i + 1]) / 2);
    }
    try out.append(gpa, lines.items[lines.items.len - 1]);
    lines.deinit(gpa);
    lines.* = out;
}

/// The largest number of grid intervals inside one knot span.
fn seg(b: bspline.Basis, lines: []const f64) usize {
    var best: usize = 0;
    var k = b.degree;
    while (k < b.n) : (k += 1) {
        const k0 = b.u[k];
        const k1 = b.u[k + 1];
        if (!(k1 > k0)) continue;
        var c: usize = 0;
        for (lines[0 .. lines.len - 1], lines[1..]) |x, y| {
            if (x >= k0 and y <= k1) c += 1;
        }
        best = @max(best, c);
    }
    return best;
}

/// The index i with lines[i] <= x < lines[i + 1], clamped to the intervals.
fn interval(lines: []const f64, x: f64) usize {
    var lo: usize = 0;
    var hi: usize = lines.len - 1;
    while (hi - lo > 1) {
        const mid = (lo + hi) / 2;
        if (x < lines[mid]) hi = mid else lo = mid;
    }
    return lo;
}

/// The index of x in lines, or null.
fn lineAt(lines: []const f64, x: f64) ?usize {
    const i = interval(lines, x);
    if (lines[i] == x) return i;
    if (lines[i + 1] == x) return i + 1;
    return null;
}

/// A piece split at the grid lines. It lies in the closed cell `cell`.
const Sub = struct { p: P2, q: P2, cell: u32, loop: u32 };

const Chain = struct {
    first: u32,
    last: u32,
    ts: f64,
    te: f64,
    used: bool = false,
};

const Item = struct { d: f64, p: P2 };

/// A boundary point on a grid line, for the cells on both sides.
const Extra = struct { cell: u32, t: f64, p: P2 };

const Build = struct {
    a: Allocator,
    s: Surface,
    place: Place,
    prep: *const Prep,
    as: []const f64,
    bs: []const f64,
    range: P2,
    tol: f64,
    flip: bool,
    max_points: usize,
    pts: std.ArrayList(V3) = .empty,
    ab: std.ArrayList(P2) = .empty,
    tris: std.ArrayList([3]u32) = .empty,
    vmap: std.AutoHashMapUnmanaged([2]u64, u32) = .empty,
    subs: std.ArrayList(Sub) = .empty,
    /// First sub of each loop. The last entry is the sub count.
    sfirst: std.ArrayList(u32) = .empty,
    dropped: usize = 0,
    deviation: f64 = 0,
    col: []bool = &.{},
    row: []bool = &.{},
    marked: usize = 0,
    complex: usize = 0,
    /// A cell to split is already 1e-12 of the range wide.
    tiny: bool = false,
    curv: *const bspline.Curvature,
    /// The largest `Curvature.triangle` bound of the emitted triangles. Null once a
    /// triangle has none.
    proved: ?f64 = 0,

    fn ncols(b: *const Build) usize {
        return b.as.len - 1;
    }
    fn nrows(b: *const Build) usize {
        return b.bs.len - 1;
    }

    fn cellBox(b: *const Build, c: usize) [4]f64 {
        const i = c / b.nrows();
        const j = c % b.nrows();
        return .{ b.as[i], b.as[i + 1], b.bs[j], b.bs[j + 1] };
    }

    fn vertex(b: *Build, p: P2) (Error || Allocator.Error)!u32 {
        const key = [2]u64{ @bitCast(p[0] + 0.0), @bitCast(p[1] + 0.0) };
        const gop = try b.vmap.getOrPut(b.a, key);
        if (gop.found_existing) return gop.value_ptr.*;
        errdefer _ = b.vmap.remove(key);
        if (b.pts.items.len >= b.max_points) return error.ToleranceNotReached;
        const q = b.place.apply(try b.eval(p));
        if (!finite3(q)) return error.ResultNonfinite;
        try b.pts.append(b.a, q);
        try b.ab.append(b.a, p);
        gop.value_ptr.* = @intCast(b.pts.items.len - 1);
        return gop.value_ptr.*;
    }

    fn eval(b: *const Build, p: P2) Error!V3 {
        return if (b.prep.swap) b.s.eval(p[1], p[0]) else b.s.eval(p[0], p[1]);
    }

    fn snapLine(lines: []const f64, x: f64, eps: f64) f64 {
        const i = interval(lines, x);
        if (@abs(x - lines[i]) <= eps) return lines[i];
        if (@abs(x - lines[i + 1]) <= eps) return lines[i + 1];
        return x;
    }

    fn snap(b: *const Build, p: P2) P2 {
        return .{ snapLine(b.as, p[0], 1e-12 * b.range[0]), snapLine(b.bs, p[1], 1e-12 * b.range[1]) };
    }

    /// Splits every piece at the grid lines and assigns each part to a cell.
    fn split(b: *Build) (Error || Allocator.Error)!void {
        const prep = b.prep;
        var cut = std.ArrayList(struct { t: f64, p: P2 }).empty;
        for (0..prep.nloops) |li| {
            try b.sfirst.append(b.a, @intCast(b.subs.items.len));
            for (prep.pieces[prep.pfirst[li]..prep.pfirst[li + 1]]) |pc| {
                const p = b.snap(pc.p);
                const q = b.snap(pc.q);
                cut.clearRetainingCapacity();
                try cut.append(b.a, .{ .t = 0, .p = p });
                for (0..2) |c| {
                    const lines = if (c == 0) b.as else b.bs;
                    const lo = @min(p[c], q[c]);
                    const hi = @max(p[c], q[c]);
                    var i = interval(lines, lo);
                    while (i < lines.len and lines[i] < hi) : (i += 1) {
                        const g = lines[i];
                        if (!(g > lo)) continue;
                        const t = (g - p[c]) / (q[c] - p[c]);
                        var x: P2 = undefined;
                        x[c] = g;
                        x[1 - c] = p[1 - c] + t * (q[1 - c] - p[1 - c]);
                        try cut.append(b.a, .{ .t = t, .p = b.snap(x) });
                    }
                }
                try cut.append(b.a, .{ .t = 1, .p = q });
                std.mem.sort(@TypeOf(cut.items[0]), cut.items, {}, struct {
                    fn lt(_: void, x: @TypeOf(cut.items[0]), y: @TypeOf(cut.items[0])) bool {
                        return x.t < y.t;
                    }
                }.lt);
                var prev = cut.items[0].p;
                for (cut.items[1..]) |e| {
                    if (eq(prev, e.p)) continue;
                    try b.subs.append(b.a, .{ .p = prev, .q = e.p, .cell = try b.cellOf(prev, e.p), .loop = @intCast(li) });
                    prev = e.p;
                }
            }
        }
        try b.sfirst.append(b.a, @intCast(b.subs.items.len));
    }

    /// The cell of a sub from p to q. A sub on a grid line belongs to the cell on its left.
    fn cellOf(b: *const Build, p: P2, q: P2) Error!u32 {
        const nc = b.ncols();
        const nr = b.nrows();
        var i = interval(b.as, (p[0] + q[0]) / 2);
        var j = interval(b.bs, (p[1] + q[1]) / 2);
        if (p[0] == q[0]) if (lineAt(b.as, p[0])) |l| {
            if (q[1] < p[1]) {
                if (l >= nc) return error.TrimMesh;
                i = l;
            } else {
                if (l == 0) return error.TrimMesh;
                i = l - 1;
            }
        };
        if (p[1] == q[1]) if (lineAt(b.bs, p[1])) |l| {
            if (q[0] > p[0]) {
                if (l >= nr) return error.TrimMesh;
                j = l;
            } else {
                if (l == 0) return error.TrimMesh;
                j = l - 1;
            }
        };
        return @intCast(i * nr + j);
    }

    fn next(b: *const Build, k: usize) usize {
        const li = b.subs.items[k].loop;
        return if (k + 1 < b.sfirst.items[li + 1]) k + 1 else b.sfirst.items[li];
    }

    /// Perimeter position of a point on the boundary of a cell, counter-clockwise from
    /// (a0, b0), in [0, 4). Null for an inner point.
    fn perim(bx: [4]f64, p: P2) ?f64 {
        if (p[1] == bx[2] and p[0] < bx[1]) return (p[0] - bx[0]) / (bx[1] - bx[0]);
        if (p[0] == bx[1] and p[1] < bx[3]) return 1 + (p[1] - bx[2]) / (bx[3] - bx[2]);
        if (p[1] == bx[3] and p[0] > bx[0]) return 2 + (bx[1] - p[0]) / (bx[1] - bx[0]);
        if (p[0] == bx[0] and p[1] > bx[2]) return 3 + (bx[3] - p[1]) / (bx[3] - bx[2]);
        return null;
    }

    fn run(b: *Build) (Error || Allocator.Error)!void {
        const nc = b.ncols();
        const nr = b.nrows();
        const ncell = nc * nr;
        b.col = try b.a.alloc(bool, nc);
        @memset(b.col, false);
        b.row = try b.a.alloc(bool, nr);
        @memset(b.row, false);
        try b.split();
        const subs = b.subs.items;
        // Subs grouped by cell.
        const start = try b.a.alloc(u32, ncell + 1);
        @memset(start, 0);
        for (subs) |sb| start[sb.cell + 1] += 1;
        for (1..ncell + 1) |c| start[c] += start[c - 1];
        const order = try b.a.alloc(u32, subs.len);
        {
            const fill = try b.a.dupe(u32, start[0..ncell]);
            for (subs, 0..) |sb, k| {
                order[fill[sb.cell]] = @intCast(k);
                fill[sb.cell] += 1;
            }
        }
        // Boundary points on grid lines, for both neighbor cells.
        var extras = std.ArrayList(Extra).empty;
        for (subs) |sb| for ([_]P2{ sb.p, sb.q }) |p| {
            const li = lineAt(b.as, p[0]);
            const lj = lineAt(b.bs, p[1]);
            if (li != null and lj != null) continue;
            if (li) |i| {
                const j = interval(b.bs, p[1]);
                if (i > 0) try b.addExtra(&extras, (i - 1) * nr + j, p);
                if (i < nc) try b.addExtra(&extras, i * nr + j, p);
            } else if (lj) |j| {
                const i = interval(b.as, p[0]);
                if (j > 0) try b.addExtra(&extras, i * nr + j - 1, p);
                if (j < nr) try b.addExtra(&extras, i * nr + j, p);
            }
        };
        std.mem.sort(Extra, extras.items, {}, struct {
            fn lt(_: void, x: Extra, y: Extra) bool {
                return x.cell < y.cell or x.cell == y.cell and x.t < y.t;
            }
        }.lt);
        const estart = try b.a.alloc(u32, ncell + 1);
        @memset(estart, 0);
        for (extras.items) |e| estart[e.cell + 1] += 1;
        for (1..ncell + 1) |c| estart[c] += estart[c - 1];

        const used = try b.a.alloc(bool, subs.len);
        @memset(used, false);
        const cell_dev = try b.a.alloc(f64, ncell);
        @memset(cell_dev, 0);
        const cell_bad = try b.a.alloc(bool, ncell);
        @memset(cell_bad, false);
        var cross = std.ArrayList(f64).empty;
        var chains = std.ArrayList(Chain).empty;
        var poly = std.ArrayList(u32).empty;
        for (0..nc) |i| {
            // Downward-ray crossings at the column centre, for cells without subs.
            cross.clearRetainingCapacity();
            const x = (b.as[i] + b.as[i + 1]) / 2;
            for (b.prep.pieces[0..b.prep.n]) |pc| {
                if ((pc.p[0] <= x) == (pc.q[0] <= x)) continue;
                try cross.append(b.a, pc.p[1] + (x - pc.p[0]) / (pc.q[0] - pc.p[0]) * (pc.q[1] - pc.p[1]));
            }
            std.mem.sort(f64, cross.items, {}, std.sort.asc(f64));
            for (0..nr) |j| {
                const c = i * nr + j;
                const bx = b.cellBox(c);
                const ex = extras.items[estart[c]..estart[c + 1]];
                const cs = order[start[c]..start[c + 1]];
                var ok = true;
                if (cs.len == 0) {
                    const y = (bx[2] + bx[3]) / 2;
                    var below: usize = 0;
                    while (below < cross.items.len and cross.items[below] < y) below += 1;
                    if (below % 2 == 0) continue;
                    poly.clearRetainingCapacity();
                    var e: usize = 0;
                    for (0..4) |k| {
                        const kt: f64 = @floatFromInt(k);
                        while (e < ex.len and ex[e].t < kt) : (e += 1) try poly.append(b.a, try b.vertex(ex[e].p));
                        try poly.append(b.a, try b.vertex(corner(bx, k)));
                    }
                    while (e < ex.len) : (e += 1) try poly.append(b.a, try b.vertex(ex[e].p));
                    ok = try b.clip(poly.items, c, cell_dev);
                } else {
                    ok = try b.trace(c, bx, cs, ex, used, &chains, &poly, cell_dev);
                }
                if (!ok) {
                    cell_bad[c] = true;
                    b.complex += 1;
                }
            }
        }
        // Marks.
        for (0..ncell) |c| {
            if (!cell_bad[c] and !(cell_dev[c] > bspline.stop_share * b.tol)) continue;
            const bx = b.cellBox(c);
            if ((bx[1] - bx[0]) <= 1e-12 * b.range[0] or (bx[3] - bx[2]) <= 1e-12 * b.range[1]) b.tiny = true;
            const i = c / nr;
            const j = c % nr;
            var mu = cell_bad[c];
            var mv = cell_bad[c];
            if (!cell_bad[c]) {
                const sg = try b.sag(bx);
                mu = sg[0] > b.tol / 4;
                mv = sg[1] > b.tol / 4;
                if (!mu and !mv) {
                    mu = true;
                    mv = true;
                }
            }
            if (mu and !b.col[i]) {
                b.col[i] = true;
                b.marked += 1;
            }
            if (mv and !b.row[j]) {
                b.row[j] = true;
                b.marked += 1;
            }
        }
    }

    fn addExtra(b: *Build, extras: *std.ArrayList(Extra), c: usize, p: P2) Allocator.Error!void {
        const t = perim(b.cellBox(c), p) orelse return;
        try extras.append(b.a, .{ .cell = @intCast(c), .t = t, .p = p });
    }

    /// Traces the region part of cell c and triangulates it. Returns false when the trace
    /// fails.
    fn trace(b: *Build, c: usize, bx: [4]f64, cs: []const u32, ex: []const Extra, used: []bool, chains: *std.ArrayList(Chain), poly: *std.ArrayList(u32), cell_dev: []f64) (Error || Allocator.Error)!bool {
        const subs = b.subs.items;
        chains.clearRetainingCapacity();
        for (cs) |k| {
            const ts = perim(bx, subs[k].p) orelse continue;
            var cur: usize = k;
            var steps: usize = 0;
            while (true) {
                used[cur] = true;
                if (perim(bx, subs[cur].q) != null) break;
                const nx = b.next(cur);
                if (subs[nx].cell != c or !eq(subs[nx].p, subs[cur].q)) return false;
                cur = nx;
                steps += 1;
                if (steps > cs.len) return false;
            }
            try chains.append(b.a, .{ .first = k, .last = @intCast(cur), .ts = ts, .te = perim(bx, subs[cur].q).? });
        }
        for (cs) |k| if (!used[k]) return false;
        const ch = chains.items;
        for (ch, 0..) |*c0, ci| {
            if (c0.used) continue;
            poly.clearRetainingCapacity();
            var cur = ci;
            var guard: usize = 0;
            while (true) : (guard += 1) {
                if (guard > ch.len) return false;
                ch[cur].used = true;
                var k: usize = ch[cur].first;
                while (true) {
                    try poly.append(b.a, try b.vertex(subs[k].p));
                    if (k == ch[cur].last) break;
                    k = b.next(k);
                }
                const last = subs[ch[cur].last];
                const e = last.q;
                try poly.append(b.a, try b.vertex(e));
                const te = ch[cur].te;
                const din = P2{ last.q[0] - last.p[0], last.q[1] - last.p[1] };
                var best: ?usize = null;
                var bestd = std.math.inf(f64);
                for (ch, 0..) |o, oi| {
                    const sp = subs[o.first];
                    var d = o.ts - te;
                    if (d < 0) d += 4;
                    if (eq(sp.p, e)) {
                        const dir = P2{ sp.q[0] - sp.p[0], sp.q[1] - sp.p[1] };
                        d = if (cwFirst(.{ -din[0], -din[1] }, dir, sideDir(te))) 0 else 4;
                    }
                    if (d < bestd) {
                        bestd = d;
                        best = oi;
                    }
                }
                const nx = best orelse return false;
                const sp = subs[ch[nx].first].p;
                var items = std.ArrayList(Item).empty;
                for (0..4) |kk| {
                    const p = corner(bx, kk);
                    var d = @as(f64, @floatFromInt(kk)) - te;
                    if (d < 0) d += 4;
                    if (d > 0 and d < bestd and !eq(p, e) and !eq(p, sp)) try items.append(b.a, .{ .d = d, .p = p });
                }
                for (ex) |x| {
                    var d = x.t - te;
                    if (d < 0) d += 4;
                    if (d > 0 and d < bestd and !eq(x.p, e) and !eq(x.p, sp)) try items.append(b.a, .{ .d = d, .p = x.p });
                }
                std.mem.sort(Item, items.items, {}, struct {
                    fn lt(_: void, x: Item, y: Item) bool {
                        return x.d < y.d;
                    }
                }.lt);
                for (items.items) |it| try poly.append(b.a, try b.vertex(it.p));
                if (nx == ci) break;
                if (ch[nx].used) return false;
                cur = nx;
            }
            if (!try b.clip(poly.items, c, cell_dev)) return false;
        }
        return true;
    }

    /// Ear clipping in (a, b). The polygon runs counter-clockwise. Returns false on failure.
    fn clip(b: *Build, poly_in: []const u32, c: usize, cell_dev: []f64) (Error || Allocator.Error)!bool {
        var ring = std.ArrayList(u32).empty;
        // Consecutive repeats come from a trace that meets itself.
        for (poly_in) |v| if (ring.items.len == 0 or ring.items[ring.items.len - 1] != v) try ring.append(b.a, v);
        while (ring.items.len > 1 and ring.items[0] == ring.items[ring.items.len - 1]) _ = ring.pop();
        const ab = b.ab.items;
        var area: f64 = 0;
        for (ring.items, 0..) |v, k| {
            const w = ring.items[(k + 1) % ring.items.len];
            area += ab[v][0] * ab[w][1] - ab[w][0] * ab[v][1];
        }
        const bx = b.cellBox(c);
        const cell_area = (bx[1] - bx[0]) * (bx[3] - bx[2]);
        if (ring.items.len < 3 or @abs(area) <= 1e-14 * cell_area) {
            b.dropped += @max(ring.items.len, 2) - 2;
            return true;
        }
        if (area < 0) return false;
        while (ring.items.len > 3) {
            const n = ring.items.len;
            var found = false;
            for (0..n) |i| {
                const v0 = ring.items[(i + n - 1) % n];
                const v1 = ring.items[i];
                const v2 = ring.items[(i + 1) % n];
                const A = ab[v0];
                const B = ab[v1];
                const C = ab[v2];
                if (!(orient(A, B, C) > 0)) continue;
                var blocked = false;
                for (ring.items) |w| {
                    const P = ab[w];
                    if (eq(P, A) or eq(P, B) or eq(P, C)) continue;
                    if (orient(A, B, P) >= 0 and orient(B, C, P) >= 0 and orient(C, A, P) >= 0) {
                        blocked = true;
                        break;
                    }
                }
                if (blocked) continue;
                try b.emit(.{ v0, v1, v2 }, c, cell_dev);
                _ = ring.orderedRemove(i);
                found = true;
                break;
            }
            if (!found) {
                var rest: f64 = 0;
                for (ring.items, 0..) |v, k| {
                    const w = ring.items[(k + 1) % ring.items.len];
                    rest += ab[v][0] * ab[w][1] - ab[w][0] * ab[v][1];
                }
                if (@abs(rest) <= 1e-14 * cell_area) {
                    b.dropped += ring.items.len - 2;
                    return true;
                }
                return false;
            }
        }
        const t = [3]u32{ ring.items[0], ring.items[1], ring.items[2] };
        const o = orient(ab[t[0]], ab[t[1]], ab[t[2]]);
        if (o > 0) try b.emit(t, c, cell_dev) else if (o == 0) b.dropped += 1 else return false;
        return true;
    }

    /// Adds a triangle and samples its deviation at the centroid, the edge midpoints and
    /// the midpoints between the centroid and each corner.
    fn emit(b: *Build, t: [3]u32, c: usize, cell_dev: []f64) (Error || Allocator.Error)!void {
        const pts = b.pts.items;
        const nrm = cross3(sub3(pts[t[1]], pts[t[0]]), sub3(pts[t[2]], pts[t[0]]));
        if (nrm[0] == 0 and nrm[1] == 0 and nrm[2] == 0) {
            b.dropped += 1;
            return;
        }
        const w = [7][3]f64{
            .{ 1.0 / 3.0, 1.0 / 3.0, 1.0 / 3.0 },
            .{ 0.5, 0.5, 0 },
            .{ 0, 0.5, 0.5 },
            .{ 0.5, 0, 0.5 },
            .{ 2.0 / 3.0, 1.0 / 6.0, 1.0 / 6.0 },
            .{ 1.0 / 6.0, 2.0 / 3.0, 1.0 / 6.0 },
            .{ 1.0 / 6.0, 1.0 / 6.0, 2.0 / 3.0 },
        };
        var dev: f64 = 0;
        for (w) |l| {
            var q: P2 = .{ 0, 0 };
            var lin: V3 = .{ 0, 0, 0 };
            for (0..3) |k| {
                for (0..2) |e| q[e] += l[k] * b.ab.items[t[k]][e];
                for (0..3) |e| lin[e] += l[k] * pts[t[k]][e];
            }
            const on = b.place.apply(try b.eval(q));
            dev = @max(dev, norm3(sub3(on, lin)));
        }
        if (!std.math.isFinite(dev)) return error.ResultNonfinite;
        if (b.proved) |pv| {
            var uvt: [3][2]f64 = undefined;
            for (t, &uvt) |k, *q| {
                const x = b.ab.items[k];
                q.* = if (b.prep.swap) .{ x[1], x[0] } else x;
            }
            b.proved = if (b.curv.triangle(uvt)) |tb| @max(pv, tb) else null;
        }
        cell_dev[c] = @max(cell_dev[c], dev);
        b.deviation = @max(b.deviation, dev);
        try b.tris.append(b.a, if (b.flip) .{ t[0], t[2], t[1] } else t);
    }

    /// The largest chord midpoint sag of the cell sides along a, then along b.
    fn sag(b: *const Build, bx: [4]f64) Error![2]f64 {
        var out: [2]f64 = .{ 0, 0 };
        for ([_]f64{ bx[2], bx[3] }) |y| {
            const p0 = b.place.apply(try b.eval(.{ bx[0], y }));
            const p1 = b.place.apply(try b.eval(.{ bx[1], y }));
            const m = b.place.apply(try b.eval(.{ (bx[0] + bx[1]) / 2, y }));
            out[0] = @max(out[0], norm3(sub3(m, mid3(p0, p1))));
        }
        for ([_]f64{ bx[0], bx[1] }) |x| {
            const p0 = b.place.apply(try b.eval(.{ x, bx[2] }));
            const p1 = b.place.apply(try b.eval(.{ x, bx[3] }));
            const m = b.place.apply(try b.eval(.{ x, (bx[2] + bx[3]) / 2 }));
            out[1] = @max(out[1], norm3(sub3(m, mid3(p0, p1))));
        }
        return out;
    }

    fn finish(b: *Build, gpa: Allocator, sg: [2]usize, swap: bool) Allocator.Error!Mesh {
        const pts = try gpa.dupe(V3, b.pts.items);
        errdefer gpa.free(pts);
        const uv = try gpa.alloc([2]f64, b.ab.items.len);
        errdefer gpa.free(uv);
        for (b.ab.items, uv) |p, *q| q.* = if (swap) .{ p[1], p[0] } else p;
        const tris = try gpa.dupe([3]u32, b.tris.items);
        return .{
            .pts = pts,
            .uv = uv,
            .tris = tris,
            .seg = if (swap) .{ sg[1], sg[0] } else sg,
            .deviation = b.deviation,
            .bound = .sampled,
            .dropped = b.dropped,
            .proved = b.proved,
        };
    }
};

fn corner(bx: [4]f64, k: usize) P2 {
    return switch (k) {
        0 => .{ bx[0], bx[2] },
        1 => .{ bx[1], bx[2] },
        2 => .{ bx[1], bx[3] },
        else => .{ bx[0], bx[3] },
    };
}

/// The counter-clockwise direction of the cell side at perimeter position t.
fn sideDir(t: f64) P2 {
    if (t < 1) return .{ 1, 0 };
    if (t < 2) return .{ 0, 1 };
    if (t < 3) return .{ -1, 0 };
    return .{ 0, -1 };
}

/// Whether x comes no later than y when turning clockwise from `ref`.
fn cwFirst(ref: P2, x: P2, y: P2) bool {
    const r = std.math.atan2(ref[1], ref[0]);
    const tau = 2 * std.math.pi;
    const ax = @mod(r - std.math.atan2(x[1], x[0]), tau);
    const ay = @mod(r - std.math.atan2(y[1], y[0]), tau);
    return ax <= ay;
}

fn sub3(a: V3, b: V3) V3 {
    return .{ a[0] - b[0], a[1] - b[1], a[2] - b[2] };
}
fn mid3(a: V3, b: V3) V3 {
    return .{ (a[0] + b[0]) / 2, (a[1] + b[1]) / 2, (a[2] + b[2]) / 2 };
}
fn cross3(a: V3, b: V3) V3 {
    return .{ a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0] };
}
fn norm3(a: V3) f64 {
    return @sqrt(a[0] * a[0] + a[1] * a[1] + a[2] * a[2]);
}

// Tests. Expected areas come from the shoelace formula over the loop parameters.

const testing = std.testing;

/// S(u, v) = (u, v, uv) over [0, 1]². Loop points (u, v, uv) map to parameters (u, v).
fn twisted() bspline.SurfaceFields {
    return .{
        .u_degree = 1,
        .v_degree = 1,
        .n_u = 2,
        .n_v = 2,
        .vertex_dim = 3,
        .rational = false,
        .vertices = &[12]f64{ 0, 0, 0, 0, 1, 0, 1, 0, 0, 1, 1, 1 },
        .u_mult = &.{ 2, 2 },
        .v_mult = &.{ 2, 2 },
        .u_knots = &.{ 0, 1 },
        .v_knots = &.{ 0, 1 },
    };
}

/// A full unit circle along the closed direction, swept along z from 0 to 2. With `closed_v`
/// the circle runs in v.
fn cylinder(net: *[72]f64, closed_v: bool) bspline.SurfaceFields {
    const w = @sqrt(0.5);
    const xy = [9][3]f64{ .{ 1, 0, 1 }, .{ 1, 1, w }, .{ 0, 1, 1 }, .{ -1, 1, w }, .{ -1, 0, 1 }, .{ -1, -1, w }, .{ 0, -1, 1 }, .{ 1, -1, w }, .{ 1, 0, 1 } };
    for (xy, 0..) |c, i| for (0..2) |j| {
        const z: f64 = @floatFromInt(2 * j);
        net[(i * 2 + j) * 4 ..][0..4].* = .{ c[2] * c[0], c[2] * c[1], c[2] * z, c[2] };
    };
    const ring = [_]u32{ 3, 2, 2, 2, 3 };
    const rk = [_]f64{ 0, 0.25, 0.5, 0.75, 1 };
    return .{
        .u_degree = if (closed_v) 1 else 2,
        .v_degree = if (closed_v) 2 else 1,
        .n_u = if (closed_v) 2 else 9,
        .n_v = if (closed_v) 9 else 2,
        .vertex_dim = 4,
        .rational = true,
        .u_closed = !closed_v,
        .v_closed = closed_v,
        .vertices = net,
        .u_mult = if (closed_v) &.{ 2, 2 } else &ring,
        .v_mult = if (closed_v) &ring else &.{ 2, 2 },
        .u_knots = if (closed_v) &.{ 0, 1 } else &rk,
        .v_knots = if (closed_v) &rk else &.{ 0, 1 },
        .order = if (closed_v) .u_fastest else .v_fastest,
    };
}

fn onTwisted(comptime n: usize, uv: [n]P2) [n]V3 {
    var out: [n]V3 = undefined;
    for (uv, &out) |p, *q| q.* = .{ p[0], p[1], p[0] * p[1] };
    return out;
}

/// Points of the cylinder at angles `deg` (degrees) and heights `z`.
fn onCylinder(comptime n: usize, deg: [n]f64, z: [n]f64) [n]V3 {
    var out: [n]V3 = undefined;
    for (deg, z, &out) |d, h, *q| {
        const t = d * std.math.pi / 180;
        q.* = .{ @cos(t), @sin(t), h };
    }
    return out;
}

/// The signed parameter area of the mesh. Positive when the normal is du x dv.
fn meshArea(m: Mesh) f64 {
    var area: f64 = 0;
    for (m.tris) |t| {
        const p = m.uv[t[0]];
        const q = m.uv[t[1]];
        const r = m.uv[t[2]];
        area += ((q[0] - p[0]) * (r[1] - p[1]) - (r[0] - p[0]) * (q[1] - p[1])) / 2;
    }
    return area;
}

fn shoelace(uv: []const P2) f64 {
    var area: f64 = 0;
    for (uv, 0..) |p, k| {
        const q = uv[(k + 1) % uv.len];
        area += (p[0] * q[1] - q[0] * p[1]) / 2;
    }
    return area;
}

fn inTriangle(p: P2, a: P2, b: P2, c: P2) bool {
    const d1 = orient(a, b, p);
    const d2 = orient(b, c, p);
    const d3 = orient(c, a, p);
    return (d1 > 0 and d2 > 0 and d3 > 0) or (d1 < 0 and d2 < 0 and d3 < 0);
}

/// Every triangle centroid lies outside the triangle hole a-b-c.
fn missesHole(m: Mesh, a: P2, b: P2, c: P2) bool {
    for (m.tris) |t| {
        var g: P2 = .{ 0, 0 };
        for (t) |v| for (0..2) |e| {
            g[e] += m.uv[v][e] / 3;
        };
        if (inTriangle(g, a, b, c)) return false;
    }
    return true;
}

// A nonconvex L with an asymmetric triangular hole on the curved patch z = uv.
const l_uv = [6]P2{ .{ 0.1, 0.05 }, .{ 0.9, 0.05 }, .{ 0.9, 0.35 }, .{ 0.4, 0.35 }, .{ 0.4, 0.95 }, .{ 0.1, 0.95 } };
const hole_uv = [3]P2{ .{ 0.2, 0.15 }, .{ 0.27, 0.6 }, .{ 0.33, 0.2 } };

test "loops: an L with a hole keeps the hole and the concave corner in either loop order" {
    const a = testing.allocator;
    const s = try Surface.init(a, twisted());
    defer s.deinit(a);
    const outer = onTwisted(6, l_uv);
    const hole = onTwisted(3, hole_uv);
    const want = shoelace(&l_uv) + shoelace(&hole_uv);
    try testing.expect(shoelace(&hole_uv) < 0);
    for ([_][2][]const V3{ .{ &outer, &hole }, .{ &hole, &outer } }) |ls| {
        const d = try bspline.faceDomain(s, .{}, &ls, null, 1e-9);
        try testing.expectEqual(bspline.DomainKind.loops, d.kind);
        try testing.expect(!d.clockwise);
        try testing.expectApproxEqAbs(0.1, d.rect.u0, 1e-12);
        try testing.expectApproxEqAbs(0.95, d.rect.v1, 1e-12);
        const m = try s.meshDomain(a, .{}, d, .{ .tol = 1e-4 });
        defer m.deinit(a);
        try testing.expectEqual(bspline.Bound.sampled, m.bound);
        try testing.expect(m.deviation <= 1e-4);
        try testing.expectApproxEqAbs(want, meshArea(m), 1e-12);
        try testing.expect(missesHole(m, hole_uv[0], hole_uv[1], hole_uv[2]));
        // The concave corner region u > 0.4, v > 0.35 stays empty.
        for (m.tris) |t| {
            const g = P2{ (m.uv[t[0]][0] + m.uv[t[1]][0] + m.uv[t[2]][0]) / 3, (m.uv[t[0]][1] + m.uv[t[1]][1] + m.uv[t[2]][1]) / 3 };
            try testing.expect(!(g[0] > 0.4 and g[1] > 0.35));
        }
        for (m.pts, m.uv) |p, q| {
            try testing.expectApproxEqAbs(q[0] * q[1], p[2], 1e-15);
            try testing.expect(q[0] >= 0.1 and q[0] <= 0.9 and q[1] >= 0.05 and q[1] <= 0.95);
        }
    }
}

test "loops: clockwise loops, flipped faces and disconnected islands" {
    const a = testing.allocator;
    const s = try Surface.init(a, twisted());
    defer s.deinit(a);
    var outer_r = onTwisted(6, l_uv);
    std.mem.reverse(V3, &outer_r);
    var hole_r = onTwisted(3, hole_uv);
    std.mem.reverse(V3, &hole_r);
    const d = try bspline.faceDomain(s, .{}, &.{ &outer_r, &hole_r }, null, 1e-9);
    try testing.expect(d.clockwise);
    const m = try s.meshDomain(a, .{}, d, .{ .tol = 1e-4, .flip = true });
    defer m.deinit(a);
    try testing.expectApproxEqAbs(-(shoelace(&l_uv) + shoelace(&hole_uv)), meshArea(m), 1e-12);
    // Two islands, one of them a thin sliver 1e-4 wide.
    const isl = [4]P2{ .{ 0.6, 0.5 }, .{ 0.95, 0.55 }, .{ 0.9, 0.9 }, .{ 0.62, 0.8 } };
    const sliver = [4]P2{ .{ 0.05, 0.1 }, .{ 0.5, 0.1 }, .{ 0.5, 0.1001 }, .{ 0.05, 0.1001 } };
    const l1 = onTwisted(4, isl);
    const l2 = onTwisted(4, sliver);
    const d2 = try bspline.faceDomain(s, .{}, &.{ &l1, &l2 }, null, 1e-9);
    const m2 = try s.meshDomain(a, .{}, d2, .{ .tol = 1e-4 });
    defer m2.deinit(a);
    try testing.expectApproxEqAbs(shoelace(&isl) + shoelace(&sliver), meshArea(m2), 1e-12);
    // Nothing between the islands.
    for (m2.tris) |t| for (t) |v| {
        try testing.expect(m2.uv[v][1] <= 0.1001 + 1e-12 or m2.uv[v][0] >= 0.6 - 1e-12);
    };
}

test "loops: crossing, nested same-direction, off-surface, wrong-unit and nonfinite loops are refused" {
    const a = testing.allocator;
    const s = try Surface.init(a, twisted());
    defer s.deinit(a);
    const bow = onTwisted(4, .{ .{ 0.1, 0.1 }, .{ 0.8, 0.7 }, .{ 0.8, 0.1 }, .{ 0.1, 0.7 } });
    try testing.expectError(error.TrimCrossing, loopTrim(s, .{}, &.{&bow}, 1e-9));
    // faceDomain keeps the first refusal of rectTrim.
    try testing.expectError(error.TrimNotRectangle, bspline.faceDomain(s, .{}, &.{&bow}, null, 1e-9));
    const outer = onTwisted(6, l_uv);
    var hole_ccw = onTwisted(3, hole_uv);
    std.mem.reverse(V3, &hole_ccw);
    try testing.expectError(error.TrimOrientation, loopTrim(s, .{}, &.{ &outer, &hole_ccw }, 1e-9));
    // Two loops that overlap.
    const shifted = onTwisted(6, .{ .{ 0.15, 0.05 }, .{ 0.95, 0.05 }, .{ 0.95, 0.35 }, .{ 0.45, 0.35 }, .{ 0.45, 0.95 }, .{ 0.15, 0.95 } });
    try testing.expectError(error.TrimCrossing, loopTrim(s, .{}, &.{ &outer, &shifted }, 1e-9));
    // A hole that touches the outer loop at one vertex.
    const touching = onTwisted(3, .{ .{ 0.1, 0.5 }, .{ 0.3, 0.6 }, .{ 0.3, 0.4 } });
    try testing.expectError(error.TrimCrossing, loopTrim(s, .{}, &.{ &outer, &touching }, 1e-9));
    // A spike that runs back over itself.
    const spike = onTwisted(4, .{ .{ 0.1, 0.1 }, .{ 0.5, 0.1 }, .{ 0.3, 0.1 }, .{ 0.3, 0.6 } });
    try testing.expectError(error.TrimCrossing, loopTrim(s, .{}, &.{&spike}, 1e-9));
    // One point lifted 1e-3 off the surface.
    var off = outer;
    off[3][2] += 1e-3;
    try testing.expectError(error.TrimOffSurface, loopTrim(s, .{}, &.{&off}, 1e-4));
    // The distance is 1e-3 / sqrt(1 + u² + v²) at (0.4, 0.35) to first order.
    try testing.expectApproxEqAbs(1e-3 / @sqrt(1 + 0.16 + 0.1225), (try loopTrim(s, .{}, &.{&off}, 2e-3)).max_dist, 1e-6);
    // Loop points in a unit 1000 times smaller than the document unit.
    var milli = outer;
    for (&milli) |*p| p.* = .{ p[0] * 1000, p[1] * 1000, p[2] * 1000 };
    try testing.expectError(error.TrimOffSurface, loopTrim(s, .{}, &.{&milli}, 1e-9));
    var nan = outer;
    nan[2][0] = std.math.nan(f64);
    try testing.expectError(error.ParameterNonfinite, loopTrim(s, .{}, &.{&nan}, 1e-9));
    try testing.expectError(error.Segments, loopTrim(s, .{}, &.{&outer}, std.math.nan(f64)));
    try testing.expectError(error.TrimLoops, loopTrim(s, .{}, &.{outer[0..2]}, 1e-9));
    try testing.expectError(error.TrimLoops, loopTrim(s, .{}, &.{}, 1e-9));
    const d = try loopTrim(s, .{}, &.{&outer}, 1e-9);
    try testing.expectError(error.Segments, s.meshDomain(a, .{}, d, .{ .tol = std.math.inf(f64) }));
    try testing.expectEqualStrings("trim_crossing", bspline.reason(error.TrimCrossing));
    try testing.expectEqual(bspline.Category.missing_topology, bspline.category(error.TrimMesh));
}

test "loops: loop point limits stay distinct from mesh point limits" {
    const a = testing.allocator;
    const s = try Surface.init(a, twisted());
    defer s.deinit(a);
    // A 600-point circle is above the 256 points of rectTrim and inside max_loop.
    var big: [max_loop + 1]V3 = undefined;
    for (&big, 0..) |*p, k| {
        const t = 2 * std.math.pi * @as(f64, @floatFromInt(k)) / @as(f64, @floatFromInt(big.len));
        const u = 0.5 + 0.3 * @cos(t);
        const v = 0.45 + 0.4 * @sin(t);
        p.* = .{ u, v, u * v };
    }
    try testing.expectError(error.TrimLoopPoints, bspline.faceDomain(s, .{}, &.{&big}, null, 1e-9));
    var mid: [600]V3 = undefined;
    for (&mid, 0..) |*p, k| {
        const t = 2 * std.math.pi * @as(f64, @floatFromInt(k)) / 600;
        const u = 0.5 + 0.3 * @cos(t);
        const v = 0.45 + 0.4 * @sin(t);
        p.* = .{ u, v, u * v };
    }
    const d = try bspline.faceDomain(s, .{}, &.{&mid}, null, 1e-9);
    try testing.expectEqual(bspline.DomainKind.loops, d.kind);
    try testing.expectError(error.ToleranceNotReached, s.meshDomain(a, .{}, d, .{ .tol = 1e-4, .max_points = 100 }));
    const m = try s.meshDomain(a, .{}, d, .{ .tol = 1e-4 });
    defer m.deinit(a);
    try testing.expect(m.pts.len >= 600);
    try testing.expect(m.deviation <= 1e-4);
}

test "loops: a window across the seam of a closed cylinder in u and in v" {
    const a = testing.allocator;
    for ([_]bool{ false, true }) |cv| {
        var net: [72]f64 = undefined;
        const s = try Surface.init(a, cylinder(&net, cv));
        defer s.deinit(a);
        // From -50 to 70 degrees, an asymmetric pentagon with a notch.
        const w = onCylinder(5, .{ -50, 70, 70, 10, -50 }, .{ 0.3, 0.3, 1.5, 0.9, 1.7 });
        const d = try loopTrim(s, .{}, &.{&w}, 1e-9);
        const m = try s.meshDomain(a, .{}, d, .{ .tol = 1e-3, .flip = d.clockwise });
        defer m.deinit(a);
        try testing.expect(m.deviation <= 1e-3);
        for (m.pts) |p| {
            try testing.expectApproxEqAbs(1, @sqrt(p[0] * p[0] + p[1] * p[1]), 1e-14);
            const deg = std.math.atan2(p[1], p[0]) * 180 / std.math.pi;
            try testing.expect(deg >= -50 - 1e-9 and deg <= 70 + 1e-9);
        }
        // Each triangle spans less than half the circle in the closed parameter.
        const c: usize = if (cv) 1 else 0;
        for (m.tris) |t| for (t) |i| for (t) |j| {
            try testing.expect(@abs(m.uv[i][c] - m.uv[j][c]) < 0.5);
        };
        try testing.expect(@abs(meshArea(m)) > 0);
    }
}

test "loops: the refinement stops at stop_share of the tolerance" {
    const a = testing.allocator;
    var net: [72]f64 = undefined;
    const s = try Surface.init(a, cylinder(&net, false));
    defer s.deinit(a);
    const w = onCylinder(5, .{ -50, 70, 70, 10, -50 }, .{ 0.3, 0.3, 1.5, 0.9, 1.7 });
    const d = try loopTrim(s, .{}, &.{&w}, 1e-9);
    // Over 120 tolerances the 7-point figure of the last pass falls between 0.97 tol and
    // tol for some of them, where a stop at the tolerance itself would accept the mesh.
    for (0..120) |k| {
        const tol = 1e-3 * (1 + @as(f64, @floatFromInt(k)) / 60);
        const m = try s.meshDomain(a, .{}, d, .{ .tol = tol, .flip = d.clockwise });
        defer m.deinit(a);
        try testing.expect(m.deviation <= bspline.stop_share * tol);
    }
}

/// A whole rational unit sphere: u runs once around z from the +x seam, v from the south
/// pole (v = 0) to the north pole (v = 1). Closed in u, with a pole at each end of v.
fn sphere(net: *[180]f64) bspline.SurfaceFields {
    const h = @sqrt(0.5);
    const cu = [9][3]f64{ .{ 1, 0, 1 }, .{ 1, 1, h }, .{ 0, 1, 1 }, .{ -1, 1, h }, .{ -1, 0, 1 }, .{ -1, -1, h }, .{ 0, -1, 1 }, .{ 1, -1, h }, .{ 1, 0, 1 } };
    const cv = [5][3]f64{ .{ 0, -1, 1 }, .{ 1, -1, h }, .{ 1, 0, 1 }, .{ 1, 1, h }, .{ 0, 1, 1 } };
    for (cu, 0..) |pu, i| for (cv, 0..) |pv, j| {
        const w = pu[2] * pv[2];
        net[(i * 5 + j) * 4 ..][0..4].* = .{ w * pv[0] * pu[0], w * pv[0] * pu[1], w * pv[1], w };
    };
    return .{
        .u_degree = 2,
        .v_degree = 2,
        .n_u = 9,
        .n_v = 5,
        .vertex_dim = 4,
        .rational = true,
        .u_closed = true,
        .vertices = net,
        .u_mult = &.{ 3, 2, 2, 2, 3 },
        .v_mult = &.{ 3, 2, 3 },
        .u_knots = &.{ 0, 0.25, 0.5, 0.75, 1 },
        .v_knots = &.{ 0, 0.5, 1 },
    };
}

/// A whole rational torus about z of major radius `big` and minor radius 1: u runs once around
/// z from the +x seam, v once around the profile circle from its point nearest the axis. With
/// `big` 1 it is a horn torus: both v ends are the one point on the axis.
fn torus(net: *[324]f64, big: f64, v_closed: bool) bspline.SurfaceFields {
    const h = @sqrt(0.5);
    const cu = [9][3]f64{ .{ 1, 0, 1 }, .{ 1, 1, h }, .{ 0, 1, 1 }, .{ -1, 1, h }, .{ -1, 0, 1 }, .{ -1, -1, h }, .{ 0, -1, 1 }, .{ 1, -1, h }, .{ 1, 0, 1 } };
    const cv = [9][3]f64{ .{ -1, 0, 1 }, .{ -1, -1, h }, .{ 0, -1, 1 }, .{ 1, -1, h }, .{ 1, 0, 1 }, .{ 1, 1, h }, .{ 0, 1, 1 }, .{ -1, 1, h }, .{ -1, 0, 1 } };
    for (cu, 0..) |pu, i| for (cv, 0..) |pv, j| {
        const w = pu[2] * pv[2];
        const rho = big + pv[0];
        net[(i * 9 + j) * 4 ..][0..4].* = .{ w * rho * pu[0], w * rho * pu[1], w * pv[1], w };
    };
    return .{
        .u_degree = 2,
        .v_degree = 2,
        .n_u = 9,
        .n_v = 9,
        .vertex_dim = 4,
        .rational = true,
        .u_closed = true,
        .v_closed = v_closed,
        .vertices = net,
        .u_mult = &.{ 3, 2, 2, 2, 3 },
        .v_mult = &.{ 3, 2, 2, 2, 3 },
        .u_knots = &.{ 0, 0.25, 0.5, 0.75, 1 },
        .v_knots = &.{ 0, 0.25, 0.5, 0.75, 1 },
    };
}

test "loops: a sphere face cut open along its seam from a pole closes along the pole line" {
    const a = testing.allocator;
    var net: [180]f64 = undefined;
    const s = try Surface.init(a, sphere(&net));
    defer s.deinit(a);
    // From the south pole up the seam to v = 0.3, once around, back down the seam: the cap
    // below v = 0.3, which is the parameter rectangle [0, 1] x [0, 0.3]. The 3D loop visits
    // the seam points twice and the pole once.
    var uv: [8 + 16 + 7 + 1]P2 = undefined;
    var n: usize = 0;
    uv[n] = .{ 0, 0 };
    n += 1;
    for (1..9) |k| {
        uv[n] = .{ 0, 0.3 * @as(f64, @floatFromInt(k)) / 8 };
        n += 1;
    }
    for (1..17) |k| {
        uv[n] = .{ @as(f64, @floatFromInt(k)) / 16, 0.3 };
        n += 1;
    }
    for (1..8) |k| {
        uv[n] = .{ 0, 0.3 - 0.3 * @as(f64, @floatFromInt(k)) / 8 };
        n += 1;
    }
    var fwd: [uv.len - 1]V3 = undefined;
    for (uv[0 .. uv.len - 1], &fwd) |q, *p| p.* = try s.eval(q[0], q[1]);
    var back = fwd;
    std.mem.reverse(V3, &back);
    for ([_][]const V3{ &fwd, &back }, [_]bool{ true, false }) |l, cw| {
        const d = try loopTrim(s, .{}, &.{l}, 1e-9);
        try testing.expectEqual(cw, d.clockwise);
        const m = try s.meshDomain(a, .{}, d, .{ .tol = 1e-3, .flip = d.clockwise });
        defer m.deinit(a);
        try testing.expect(m.deviation <= 1e-3);
        // The 3D area is the cap area 2·pi·(1 + z) below the circle at height z, less the
        // chord sag. The triangles at the pole have no area and are dropped.
        const z = (try s.eval(0, 0.3))[2];
        var area: f64 = 0;
        for (m.tris) |t| {
            const e1 = sub3(m.pts[t[1]], m.pts[t[0]]);
            const e2 = sub3(m.pts[t[2]], m.pts[t[0]]);
            const c = V3{ e1[1] * e2[2] - e1[2] * e2[1], e1[2] * e2[0] - e1[0] * e2[2], e1[0] * e2[1] - e1[1] * e2[0] };
            area += @sqrt(c[0] * c[0] + c[1] * c[1] + c[2] * c[2]) / 2;
        }
        try testing.expectApproxEqRel(2 * std.math.pi * (1 + z), area, 1e-2);
        try testing.expect(area <= 2 * std.math.pi * (1 + z));
        try testing.expect(m.dropped > 0);
        for (m.pts, m.uv) |p, q| {
            try testing.expectApproxEqAbs(1, @sqrt(p[0] * p[0] + p[1] * p[1] + p[2] * p[2]), 1e-12);
            try testing.expect(q[1] <= 0.3 + 1e-12);
        }
    }
}

test "loops: a loop up the seam of a whole horn torus and back down bounds the whole surface" {
    const a = testing.allocator;
    var net: [324]f64 = undefined;
    const s = try Surface.init(a, torus(&net, 1, false));
    defer s.deinit(a);
    try testing.expect(s.closed_u and !s.closed_v);
    // The profile circle at u = 0 from the axis point around and back to it, then the same
    // points back down: the loop has no a step and touches both poles.
    var uv: [16 + 15]P2 = undefined;
    for (0..17) |k| uv[k] = .{ 0, @as(f64, @floatFromInt(k)) / 16 };
    for (1..15) |k| uv[16 + k] = .{ 0, 1 - @as(f64, @floatFromInt(k)) / 16 };
    var l: [uv.len]V3 = undefined;
    for (uv, &l) |q, *p| p.* = try s.eval(q[0], q[1]);
    const dr = loopTrim(s, .{}, &.{&l}, 1e-9);
    try testing.expect(if (dr) |_| true else |_| false);
    const d = dr catch unreachable;
    const m = try s.meshDomain(a, .{}, d, .{ .tol = 2e-2, .flip = d.clockwise });
    defer m.deinit(a);
    try testing.expect(m.deviation <= 2e-2);
    // The area of a horn torus of radii 1 is 4·pi², less the chord sag.
    var area: f64 = 0;
    for (m.tris) |t| {
        const e1 = sub3(m.pts[t[1]], m.pts[t[0]]);
        const e2 = sub3(m.pts[t[2]], m.pts[t[0]]);
        const c = V3{ e1[1] * e2[2] - e1[2] * e2[1], e1[2] * e2[0] - e1[0] * e2[2], e1[0] * e2[1] - e1[1] * e2[0] };
        area += @sqrt(c[0] * c[0] + c[1] * c[1] + c[2] * c[2]) / 2;
    }
    try testing.expectApproxEqRel(4 * std.math.pi * std.math.pi, area, 1e-2);
    try testing.expect(area <= 4 * std.math.pi * std.math.pi);
}

test "loops: a segment the short way across the seam that ends on the seam ends on the side it reaches" {
    var store: Store = undefined;
    var prep = store.prep();
    prep.closed = true;
    // The domain and a segment of a sphere face of solid.csg.add, where splitting at the seam
    // left a piece 3e-16 long on the far side, which touched the seam run.
    const lo = 0.305878871404852;
    const hi = 6.589064178584438;
    prep.lo = .{ lo, -std.math.pi / 2.0 };
    prep.hi = .{ hi, 1.3694384060045661 };
    const p = P2{ 0.3393174622008093, 0.9083144228726896 };
    // q on the seam reached going down in u, and p on the seam left going up: one piece each.
    for ([_][2]P2{ .{ p, .{ hi, 0.8356207541270901 } }, .{ .{ hi, 0.8356207541270901 }, p } }, [_][2]P2{ .{ p, .{ lo, 0.8356207541270901 } }, .{ .{ lo, 0.8356207541270901 }, p } }) |sg, want| {
        prep.n = 0;
        var turn: f64 = 0;
        try prep.segment(sg[0], sg[1], 0, &turn);
        try testing.expectEqual(@as(usize, 1), prep.n);
        try testing.expectEqual(want, [2]P2{ prep.pieces[0].p, prep.pieces[0].q });
    }
}

test "loops: two rings with a window bound a band with a hole" {
    const a = testing.allocator;
    var net: [72]f64 = undefined;
    const s = try Surface.init(a, cylinder(&net, false));
    defer s.deinit(a);
    var lo_deg: [24]f64 = undefined;
    var hi_deg: [24]f64 = undefined;
    for (&lo_deg, &hi_deg, 0..) |*x, *y, k| {
        x.* = 15 * @as(f64, @floatFromInt(k));
        y.* = 360 - 15 * @as(f64, @floatFromInt(k));
    }
    const bottom = onCylinder(24, lo_deg, @splat(0.2));
    const top = onCylinder(24, hi_deg, @splat(1.8));
    // A clockwise window across the seam.
    const win = onCylinder(4, .{ -20, -20, 30, 30 }, .{ 0.6, 1.2, 1.2, 0.6 });
    const d = try loopTrim(s, .{}, &.{ &bottom, &win, &top }, 1e-9);
    try testing.expectEqual(@as(f64, 0), d.rect.u0);
    try testing.expectEqual(@as(f64, 1), d.rect.u1);
    const m = try s.meshDomain(a, .{}, d, .{ .tol = 1e-3, .flip = d.clockwise });
    defer m.deinit(a);
    try testing.expect(m.deviation <= 1e-3);
    // No triangle inside the window.
    for (m.tris) |t| {
        var g: V3 = .{ 0, 0, 0 };
        for (t) |i| for (0..3) |e| {
            g[e] += m.pts[i][e] / 3;
        };
        const deg = std.math.atan2(g[1], g[0]) * 180 / std.math.pi;
        try testing.expect(!(deg > -19 and deg < 29 and g[2] > 0.61 and g[2] < 1.19));
        try testing.expect(g[2] > 0.2 - 1e-9 and g[2] < 1.8 + 1e-9);
    }
    // The band area in (u, v) is 0.8 minus the window area.
    var wuv: [4]P2 = undefined;
    for (win, &wuv) |p, *q| {
        const iv = try bspline.invert(s, .{}, p);
        q.* = .{ if (iv.u > 0.5) iv.u - 1 else iv.u, iv.v };
    }
    try testing.expectApproxEqAbs(0.8 - @abs(shoelace(&wuv)), @abs(meshArea(m)), 1e-9);
    // One ring alone runs around once.
    try testing.expectError(error.TrimWinding, loopTrim(s, .{}, &.{&bottom}, 1e-9));
    // A ring that runs around twice.
    var twice: [48]V3 = undefined;
    for (&twice, 0..) |*p, k| {
        const t = 2 * std.math.pi * @as(f64, @floatFromInt(k)) / 24;
        p.* = .{ @cos(t), @sin(t), 0.2 + 0.01 * @as(f64, @floatFromInt(k)) };
    }
    try testing.expectError(error.TrimWinding, loopTrim(s, .{}, &.{ &twice, &top }, 1e-9));
}

test "loops: every allocation failure frees what was taken" {
    const S = struct {
        fn run(a: Allocator) !void {
            const s = try Surface.init(a, twisted());
            defer s.deinit(a);
            const outer = onTwisted(6, l_uv);
            const hole = onTwisted(3, hole_uv);
            const d = try loopTrim(s, .{}, &.{ &outer, &hole }, 1e-9);
            const m = try s.meshDomain(a, .{}, d, .{ .tol = 1e-2 });
            m.deinit(a);
        }
    };
    try testing.checkAllAllocationFailures(testing.allocator, S.run, .{});
}

test "loops: faceDomainIn reports the loop refusal and keeps the shape refusal" {
    const a = testing.allocator;
    const s = try Surface.init(a, twisted());
    defer s.deinit(a);
    const bow = onTwisted(4, .{ .{ 0.1, 0.1 }, .{ 0.8, 0.7 }, .{ 0.8, 0.1 }, .{ 0.1, 0.7 } });
    var why: bspline.Refusal = .{};
    try testing.expectError(error.TrimCrossing, bspline.faceDomainIn(a, s, .{}, &.{&bow}, null, 1e-9, &why));
    try testing.expectEqual(@as(?bspline.Error, error.TrimNotRectangle), why.shape);
    try testing.expectEqual(@as(?bspline.Error, error.TrimCrossing), why.loops);
    // An L with a hole: loopTrimIn and loopTrim give the same domain and the same mesh.
    const outer = onTwisted(6, l_uv);
    const hole = onTwisted(3, hole_uv);
    const loops: []const []const V3 = &.{ &outer, &hole };
    why = .{};
    const d1 = try bspline.faceDomainIn(a, s, .{}, loops, null, 1e-9, &why);
    const d0 = try loopTrim(s, .{}, loops, 1e-9);
    try testing.expectEqual(@as(?bspline.Error, null), why.loops);
    try testing.expectEqual(d0.rect, d1.rect);
    try testing.expectEqual(d0.clockwise, d1.clockwise);
    try testing.expectEqual(d0.max_dist, d1.max_dist);
    const m0 = try s.meshDomain(a, .{}, d0, .{ .tol = 1e-2 });
    defer m0.deinit(a);
    const m1 = try s.meshDomain(a, .{}, d1, .{ .tol = 1e-2 });
    defer m1.deinit(a);
    try testing.expectEqual(m0.pts.len, m1.pts.len);
    try testing.expectEqual(m0.deviation, m1.deviation);
    try testing.expectEqual(m0.proved, m1.proved);
    try testing.expect(m1.proved.? >= m1.deviation);
    // A rectangle loop takes the rectTrim route and leaves `why` empty.
    const rect = onTwisted(4, .{ .{ 0.1, 0.1 }, .{ 0.9, 0.1 }, .{ 0.9, 0.8 }, .{ 0.1, 0.8 } });
    why = .{};
    _ = try bspline.faceDomainIn(a, s, .{}, &.{&rect}, null, 1e-9, &why);
    try testing.expectEqual(bspline.Refusal{}, why);
}

test "loops: loopTrimIn frees its loop data on every allocation failure" {
    const S = struct {
        fn run(a: Allocator) !void {
            const s = try Surface.init(a, twisted());
            defer s.deinit(a);
            const outer = onTwisted(6, l_uv);
            const hole = onTwisted(3, hole_uv);
            const d = try loopTrimIn(a, s, .{}, &.{ &outer, &hole }, 1e-9);
            const m = try s.meshDomain(a, .{}, d, .{ .tol = 1e-2 });
            m.deinit(a);
        }
    };
    try testing.checkAllAllocationFailures(testing.allocator, S.run, .{});
}
