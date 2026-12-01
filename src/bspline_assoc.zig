// SPDX-License-Identifier: Apache-2.0
//! Section 13 record association for the loops of a B-surface face.
//!
//! An XT body holds FACE -> LOOP -> FIN -> EDGE -> curve. Section 13 holds one point record
//! per EDGE: a point count and a first index into the section 0 points. A record holds no
//! EDGE reference, no node id and no direction. The caller reads the records and the XT nodes
//! and passes them in document units (mm). This module gives each EDGE its record and each
//! fin its point order.
//!
//! Record identity, in `Body.init`.
//! - Candidates. An open EDGE takes the records of 2 or more points whose end points lie
//!   within `tol` of its two vertices in either order. A ring EDGE takes the closed records of
//!   4 or more points. A record is closed when its end points lie within `tol`.
//! - Fit. Every point of the record lies within `tol` of a LINE, conic or B_CURVE. For an
//!   INTERSECTION every point lies within the chart chordal error plus `tol` of the chart
//!   polyline and within `tol` of each intersection surface that evaluates. Each distance
//!   function returns an upper bound, so a fit holds for the exact curve.
//! - Usable records. An EDGE with an evaluable curve uses its fitting candidates. Its basis is
//!   `.curve`. An open EDGE without one uses every candidate. Its basis is `.ends`. A ring
//!   EDGE without one has no identity. Its status is `null_curve` or `unsupported_curve`.
//! - Forced assignment. An EDGE whose usable records without an owner hold one record takes
//!   it, unless another EDGE holds that record alone too. The record leaves the other EDGEs.
//!   This repeats until no EDGE takes a record. The rule assumes that each EDGE's own record
//!   is among its usable records. A rule that removed every record two EDGEs fit would
//!   refuse the LINE EDGE of a half circle, because the 2-point diameter record also fits
//!   the circle.
//! - Left over. Two or more usable records without an owner give `ambiguous`. Usable records
//!   that other EDGEs own or hold alone give `shared`. No usable record gives `no_record`, or
//!   `edge_tolerance` when a candidate fits within the EDGE tolerance plus `tol`.
//! - Distance to the face surface is never part of identity.
//!
//! Point order, in `Body.face`.
//! - `recordDir` is +1 when the record runs in the curve parameter direction and -1 against
//!   it. A conic uses `Conic.turn`. Other curves take the majority of the steps from point 1,
//!   by curve parameter, line position or chart arc position. A 2-point LINE record uses its
//!   one step. Other 2-point records give 0.
//! - `keep(record_dir, curve_sense, fin_sense)` is true when the fin runs in record order.
//!   The fin runs in the curve direction when its sense equals the curve sense. This is the
//!   rule of `CurvedBuild.finPath` in placement.zig.
//! - A ring fin contributes its record without the closing point. When `keep` is false,
//!   points 1 and onward are reversed. A record direction of 0 refuses with `no_direction`.
//! - An open fin contributes its record from the `from` vertex to the `to` vertex without the
//!   first point. When `keep` gives an order that differs from the vertex order, the fin
//!   refuses with `sense_conflict`. When `from` and `to` coincide, `keep` gives the order.
//! - A loop whose last point lies within 1e-9 of its first drops the last point.
//!
//! Surface checks, in `Body.face` when the caller passes the face surface. They run after
//! identity and order. A fin point farther than `tol` from the surface refuses the face. The
//! status is `edge_tolerance` when the EDGE has a tolerance and every fin point lies within
//! that tolerance plus `tol`. Otherwise it is `off_surface`. `bspline_trim.loopTrim` repeats
//! the `tol` check with the same `bspline.invert`.
//!
//! The EDGE tolerance unit has no native evidence. A fit or a surface distance within the EDGE
//! tolerance and beyond `tol` refuses with `edge_tolerance`. No tolerance is widened.

const std = @import("std");
const bspline = @import("bspline.zig");
const cc = @import("csg_curves.zig");
const Allocator = std.mem.Allocator;
const V3 = bspline.V3;
const Place = bspline.Place;
const Error = bspline.Error;

/// A surface of an INTERSECTION edge, in document coordinates.
pub const Surf = union(enum) {
    /// A surface type that this module does not evaluate. The fit skips it.
    other,
    plane: struct { p: V3, n: V3 },
    /// A source surface in source coordinates. `Body.place` maps it.
    b_surface: bspline.Surface,
};

/// The geometry of one EDGE curve in document coordinates, after a TRIMMED_CURVE is replaced
/// by its basis.
pub const Geom = union(enum) {
    /// The EDGE curve pointer is null.
    none,
    /// A curve this module does not evaluate, with its XT node type. The caller also uses it
    /// for a B_CURVE that `bspline.Curve.init` refuses and an INTERSECTION without a chart.
    unsupported: u16,
    line: struct { p: V3, d: V3 },
    conic: cc.Conic,
    /// A source curve in source coordinates. `Body.place` maps it.
    b_curve: bspline.Curve,
    intersection: struct {
        /// The chart points in chart order.
        chart: []const V3,
        /// The chart chordal error in document units.
        chordal: f64,
        surfaces: [2]Surf,
    },
};

pub const Edge = struct {
    geom: Geom,
    /// '+' or '-': the curve sense, flipped once by a '-' TRIMMED_CURVE sense.
    sense: u8 = '+',
    /// The EDGE tolerance in document units. Null when the XT field is null.
    tol: ?f64 = null,
    /// The two vertex points. Null for a ring EDGE.
    ends: ?[2]V3 = null,
};

/// One fin of a loop in loop order.
pub const Fin = struct {
    /// Index into the `edges` of `Body.init`.
    edge: u32,
    /// '+' or '-'.
    sense: u8,
    /// The vertex of the previous fin and the vertex of this fin. Null for a ring fin.
    from: ?V3 = null,
    to: ?V3 = null,
};

pub const Status = enum {
    ok,
    null_curve,
    unsupported_curve,
    no_record,
    ambiguous,
    shared,
    no_direction,
    sense_conflict,
    off_surface,
    edge_tolerance,
};

/// The refusal error of `s`. Null for `ok`.
pub fn statusError(s: Status) ?Error {
    return switch (s) {
        .ok => null,
        .null_curve => error.TrimNullCurve,
        .unsupported_curve => error.TrimUnsupportedCurve,
        .no_record => error.TrimNoRecord,
        .ambiguous => error.TrimAmbiguous,
        .shared => error.TrimShared,
        .no_direction => error.TrimNoDirection,
        .sense_conflict => error.TrimSenseConflict,
        .off_surface => error.TrimOffSurface,
        .edge_tolerance => error.TrimEdgeTolerance,
    };
}

/// The source fact that fixes a record's identity.
pub const Basis = enum {
    none,
    /// The record fits the EDGE curve.
    curve,
    /// The record end points match the EDGE vertices. The EDGE has no evaluable curve.
    ends,
};

/// The record of one EDGE.
pub const Pick = struct {
    status: Status,
    basis: Basis = .none,
    record: ?u32 = null,
    /// End-point or closed candidates.
    candidates: u32 = 0,
    /// Candidates that fit the EDGE curve, claimed or not.
    fits: u32 = 0,
    /// The largest distance from the record points to the curve or chart polyline.
    curve_dist: ?f64 = null,
    /// The largest distance from the record points to the evaluated intersection surfaces.
    isect_dist: ?f64 = null,
};

/// One fin of `Face`, in walk order.
pub const FinNote = struct {
    loop: u32,
    edge: u32,
    status: Status,
    basis: Basis,
    record: ?u32,
    record_dir: i2 = 0,
    /// The fin runs against record order.
    reversed: bool = false,
    /// The largest distance from the fin points to the face surface.
    surface_dist: ?f64 = null,
};

pub const Face = struct {
    loops: [][]V3,
    notes: []FinNote,
    /// The first identity or order refusal in walk order. Without one, the first surface
    /// refusal. Null when every fin is `ok`.
    refusal: ?Error = null,
    /// The largest `surface_dist` of the fins. 0 without a surface.
    max_dist: f64 = 0,

    pub fn deinit(f: Face, gpa: Allocator) void {
        for (f.loops) |l| gpa.free(l);
        gpa.free(f.loops);
        gpa.free(f.notes);
    }
};

/// B_CURVE samples in document coordinates for the nearest-parameter search.
const Samples = struct {
    ts: []f64 = &.{},
    pts: []V3 = &.{},
};

/// 256 samples per nonzero knot span locate the nearest span part. 60 golden-section steps
/// refine the parameter inside the two neighbouring sample intervals.
const span_samples = 256;
const golden_steps = 60;

/// The records and EDGEs of one XT body with the record of each EDGE.
pub const Body = struct {
    place: Place,
    tol: f64,
    recs: []const []const V3,
    edges: []const Edge,
    picks: []Pick,
    samples: []Samples,

    /// `recs` and `edges` stay borrowed until `deinit`. `tol` is `curved_tol` in placement.zig.
    pub fn init(gpa: Allocator, place: Place, recs: []const []const V3, edges: []const Edge, tol: f64) (Error || Allocator.Error)!Body {
        if (!(tol > 0) or !std.math.isFinite(tol)) return error.Segments;
        var b = Body{ .place = place, .tol = tol, .recs = recs, .edges = edges, .picks = &.{}, .samples = &.{} };
        b.samples = try gpa.alloc(Samples, edges.len);
        @memset(b.samples, .{});
        errdefer b.deinit(gpa);
        b.picks = try gpa.alloc(Pick, edges.len);
        @memset(b.picks, .{ .status = .no_record });
        for (edges, b.samples) |e, *sm| if (e.geom == .b_curve) {
            sm.* = try sampleCurve(gpa, e.geom.b_curve, place);
        };

        // Candidates and fits, flat over the EDGEs.
        var at = try gpa.alloc(usize, edges.len + 1);
        defer gpa.free(at);
        var cands: std.ArrayList(u32) = .empty;
        defer cands.deinit(gpa);
        var fit: std.ArrayList(bool) = .empty;
        defer fit.deinit(gpa);
        for (edges, 0..) |e, ei| {
            at[ei] = cands.items.len;
            const has = b.evaluable(@intCast(ei));
            for (recs, 0..) |r, ri| {
                if (!b.candidate(e, r)) continue;
                try cands.append(gpa, @intCast(ri));
                try fit.append(gpa, has and try b.fits(@intCast(ei), r, 0));
            }
        }
        at[edges.len] = cands.items.len;
        // An open EDGE without an evaluable curve uses every end-point candidate.
        const use = try gpa.alloc(bool, cands.items.len);
        defer gpa.free(use);
        for (edges, 0..) |e, ei| {
            const ends = e.ends != null and !b.evaluable(@intCast(ei));
            for (at[ei]..at[ei + 1]) |i| use[i] = fit.items[i] or ends;
        }
        // Forced assignment. An EDGE whose usable records hold one record that no other EDGE
        // holds alone takes it. The record leaves the other EDGEs. This repeats until no EDGE
        // takes a record.
        const owner = try gpa.alloc(?u32, recs.len);
        defer gpa.free(owner);
        @memset(owner, null);
        const alone = try gpa.alloc(u32, recs.len);
        defer gpa.free(alone);
        const taken = try gpa.alloc(?u32, edges.len);
        defer gpa.free(taken);
        @memset(taken, null);
        while (true) {
            @memset(alone, 0);
            for (0..edges.len) |ei| if (taken[ei] == null) {
                if (live(use, cands.items, owner, at[ei], at[ei + 1])) |r| alone[r] += 1;
            };
            var changed = false;
            for (0..edges.len) |ei| if (taken[ei] == null) {
                const r = live(use, cands.items, owner, at[ei], at[ei + 1]) orelse continue;
                if (alone[r] != 1 or owner[r] != null) continue;
                owner[r] = @intCast(ei);
                taken[ei] = r;
                changed = true;
            };
            if (!changed) break;
        }

        for (edges, b.picks, 0..) |e, *pk, ei| {
            const cs = cands.items[at[ei]..at[ei + 1]];
            pk.candidates = @intCast(cs.len);
            pk.fits = @intCast(std.mem.count(bool, fit.items[at[ei]..at[ei + 1]], &.{true}));
            const has = b.evaluable(@intCast(ei));
            if (!has and e.ends == null) {
                pk.status = if (e.geom == .none) .null_curve else .unsupported_curve;
                continue;
            }
            if (taken[ei]) |r| {
                pk.status = .ok;
                pk.record = r;
                pk.basis = if (has) .curve else .ends;
                if (has) {
                    const d = try b.recordDist(@intCast(ei), recs[r]);
                    pk.curve_dist = d[0];
                    pk.isect_dist = d[1];
                }
                continue;
            }
            var usable: usize = 0;
            var free: usize = 0;
            for (at[ei]..at[ei + 1]) |i| if (use[i]) {
                usable += 1;
                free += @intFromBool(owner[cands.items[i]] == null);
            };
            pk.status = if (free > 1) .ambiguous else if (usable > 0) .shared else .no_record;
            // A candidate within the EDGE tolerance of the curve and beyond `tol`.
            if (pk.status == .no_record and has) if (e.tol) |et| if (et > 0) for (cs) |r| {
                if (try b.fits(@intCast(ei), recs[r], et)) {
                    pk.status = .edge_tolerance;
                    break;
                }
            };
        }
        return b;
    }

    pub fn deinit(b: Body, gpa: Allocator) void {
        for (b.samples) |sm| {
            gpa.free(sm.ts);
            gpa.free(sm.pts);
        }
        gpa.free(b.samples);
        gpa.free(b.picks);
    }

    /// The loops of one face as `bspline.faceDomainIn` takes them, with one note per fin.
    /// `surface` is the face surface for the surface checks, or null to skip them.
    pub fn face(b: *const Body, gpa: Allocator, loops: []const []const Fin, surface: ?bspline.Surface) (Error || Allocator.Error)!Face {
        var nfins: usize = 0;
        for (loops) |l| nfins += l.len;
        const notes = try gpa.alloc(FinNote, nfins);
        errdefer gpa.free(notes);
        const out = try gpa.alloc([]V3, loops.len);
        var made: usize = 0;
        errdefer {
            for (out[0..made]) |l| gpa.free(l);
            gpa.free(out);
        }
        var f = Face{ .loops = out, .notes = notes };
        var surface_refusal: ?Error = null;
        var k: usize = 0;
        for (loops, 0..) |l, li| {
            var pts: std.ArrayList(V3) = .empty;
            defer pts.deinit(gpa);
            for (l) |fin| {
                const note = &notes[k];
                k += 1;
                if (fin.edge >= b.edges.len) return error.TrimLoops;
                const e = b.edges[fin.edge];
                const pk = b.picks[fin.edge];
                note.* = .{ .loop = @intCast(li), .edge = fin.edge, .status = pk.status, .basis = pk.basis, .record = pk.record };
                if (pk.status != .ok) {
                    if (f.refusal == null) f.refusal = statusError(pk.status);
                    continue;
                }
                const rec = b.recs[pk.record.?];
                const start = pts.items.len;
                try b.order(e, pk, fin, rec, note, &pts, gpa);
                if (note.status != .ok) {
                    if (f.refusal == null) f.refusal = statusError(note.status);
                    continue;
                }
                const s = surface orelse continue;
                // The ring and open points of this fin, with the first point of an open fin.
                var worst: f64 = 0;
                if (fin.to != null) worst = (try bspline.invert(s, b.place, if (note.reversed) rec[rec.len - 1] else rec[0])).dist;
                for (pts.items[start..]) |p| worst = @max(worst, (try bspline.invert(s, b.place, p)).dist);
                note.surface_dist = worst;
                f.max_dist = @max(f.max_dist, worst);
                if (worst <= b.tol) continue;
                note.status = if (e.tol) |et| (if (worst <= et + b.tol) .edge_tolerance else .off_surface) else .off_surface;
                if (surface_refusal == null) surface_refusal = statusError(note.status);
            }
            if (pts.items.len > 1 and cc.dist(pts.items[0], pts.items[pts.items.len - 1]) <= 1e-9) _ = pts.pop();
            out[li] = try pts.toOwnedSlice(gpa);
            made += 1;
        }
        if (f.refusal == null) f.refusal = surface_refusal;
        return f;
    }

    /// Appends the points of `fin` in fin order and sets the order fields of `note`.
    fn order(b: *const Body, e: Edge, pk: Pick, fin: Fin, rec: []const V3, note: *FinNote, pts: *std.ArrayList(V3), gpa: Allocator) (Error || Allocator.Error)!void {
        const rd: i2 = if (pk.basis == .curve) try b.recordDir(fin.edge, rec) else 0;
        note.record_dir = rd;
        const kp = keep(rd, e.sense, fin.sense);
        if (fin.to == null) {
            const ring = rec[0 .. rec.len - 1];
            const kr = kp orelse {
                note.status = .no_direction;
                return;
            };
            note.reversed = !kr;
            try pts.ensureUnusedCapacity(gpa, ring.len);
            pts.appendAssumeCapacity(ring[0]);
            if (kr) {
                pts.appendSliceAssumeCapacity(ring[1..]);
            } else {
                var i = ring.len;
                while (i > 1) {
                    i -= 1;
                    pts.appendAssumeCapacity(ring[i]);
                }
            }
            return;
        }
        const from = fin.from orelse return error.TrimLoops;
        const to = fin.to.?;
        const p0 = rec[0];
        const p1 = rec[rec.len - 1];
        const fwd = cc.dist(p0, from) <= b.tol and cc.dist(p1, to) <= b.tol;
        const bwd = cc.dist(p0, to) <= b.tol and cc.dist(p1, from) <= b.tol;
        var with: bool = undefined;
        if (fwd and bwd) {
            with = kp orelse {
                note.status = .no_direction;
                return;
            };
        } else if (fwd or bwd) {
            with = fwd;
            if (kp) |kv| if (kv != with) {
                note.status = .sense_conflict;
                return;
            };
        } else {
            // The fin vertices differ from the EDGE vertices that chose the record.
            note.status = .no_record;
            return;
        }
        note.reversed = !with;
        try pts.ensureUnusedCapacity(gpa, rec.len - 1);
        if (with) {
            pts.appendSliceAssumeCapacity(rec[1..]);
        } else {
            var i = rec.len - 1;
            while (i > 0) {
                i -= 1;
                pts.appendAssumeCapacity(rec[i]);
            }
        }
    }

    fn evaluable(b: *const Body, ei: u32) bool {
        return switch (b.edges[ei].geom) {
            .none, .unsupported => false,
            .line => |l| cc.finite(l.p) and cc.finite(l.d) and cc.norm(l.d) > 0,
            .conic => |c| c.valid(),
            .b_curve => b.samples[ei].pts.len > 1,
            .intersection => |x| x.chart.len >= 2 and std.math.isFinite(x.chordal) and x.chordal >= 0,
        };
    }

    fn candidate(b: *const Body, e: Edge, r: []const V3) bool {
        if (r.len < 2) return false;
        const p0 = r[0];
        const p1 = r[r.len - 1];
        const ends = e.ends orelse return r.len >= 4 and cc.dist(p0, p1) <= b.tol;
        const fwd = cc.dist(p0, ends[0]) <= b.tol and cc.dist(p1, ends[1]) <= b.tol;
        const bwd = cc.dist(p0, ends[1]) <= b.tol and cc.dist(p1, ends[0]) <= b.tol;
        return fwd or bwd;
    }

    /// Whether every point of `r` lies on the curve of EDGE `ei`, with `slack` added to each
    /// threshold.
    fn fits(b: *const Body, ei: u32, r: []const V3, slack: f64) Error!bool {
        const g = b.edges[ei].geom;
        const t = b.tol + slack;
        for (r) |p| {
            const d = try b.curveDist(ei, p);
            if (g == .intersection) {
                if (!(d[0] <= g.intersection.chordal + t)) return false;
                for (g.intersection.surfaces) |s| if (try b.surfDist(s, p)) |sd| if (!(sd <= t)) return false;
            } else if (!(d[0] <= t)) return false;
        }
        return true;
    }

    /// The largest curve distance and the largest intersection surface distance of `r`, in
    /// document units. The curve distance of an INTERSECTION is the distance to the chart
    /// polyline. EDGE `ei` must have an evaluable curve.
    pub fn recordDist(b: *const Body, ei: u32, r: []const V3) Error![2]?f64 {
        var dc: f64 = 0;
        var ds: ?f64 = null;
        const g = b.edges[ei].geom;
        for (r) |p| {
            dc = @max(dc, (try b.curveDist(ei, p))[0]);
            if (g == .intersection) for (g.intersection.surfaces) |s| if (try b.surfDist(s, p)) |sd| {
                ds = @max(ds orelse 0, sd);
            };
        }
        return .{ dc, ds };
    }

    /// An upper bound on the distance from `p` to the curve of EDGE `ei`, and the position of
    /// the curve point along the curve.
    fn curveDist(b: *const Body, ei: u32, p: V3) Error![2]f64 {
        return switch (b.edges[ei].geom) {
            .line => |l| blk: {
                const d = scl(l.d, 1 / cc.norm(l.d));
                const q = cc.sub(p, l.p);
                break :blk .{ cc.norm(cc.cross(q, d)), cc.dot(q, d) };
            },
            .conic => |c| blk: {
                const q = cc.sub(p, c.c);
                const y = cc.cross(c.n, c.x);
                break :blk .{ c.distance(p), std.math.atan2(cc.dot(q, y), cc.dot(q, c.x)) };
            },
            .b_curve => |c| b.nearest(c, b.samples[ei], p),
            .intersection => |x| polyDist(x.chart, p),
            .none, .unsupported => unreachable,
        };
    }

    fn surfDist(b: *const Body, s: Surf, p: V3) Error!?f64 {
        return switch (s) {
            .other => null,
            .plane => |pl| @abs(cc.dot(cc.sub(p, pl.p), pl.n)) / cc.norm(pl.n),
            .b_surface => |bs| (try bspline.invert(bs, b.place, p)).dist,
        };
    }

    /// The distance from `p` to the curve point at the refined nearest parameter, and that
    /// parameter.
    fn nearest(b: *const Body, c: bspline.Curve, sm: Samples, p: V3) Error![2]f64 {
        var bi: usize = 0;
        var best = std.math.inf(f64);
        for (sm.pts, 0..) |q, i| {
            const d = cc.dist(q, p);
            if (d < best) {
                best = d;
                bi = i;
            }
        }
        var bt = sm.ts[bi];
        var lo = sm.ts[if (bi > 0) bi - 1 else 0];
        var hi = sm.ts[@min(bi + 1, sm.ts.len - 1)];
        const g: f64 = (@sqrt(5.0) - 1) / 2.0;
        var x1 = hi - g * (hi - lo);
        var x2 = lo + g * (hi - lo);
        var f1 = cc.dist(b.place.apply(try c.eval(x1)), p);
        var f2 = cc.dist(b.place.apply(try c.eval(x2)), p);
        for (0..golden_steps) |_| {
            if (f1 < f2) {
                hi = x2;
                x2 = x1;
                f2 = f1;
                x1 = hi - g * (hi - lo);
                f1 = cc.dist(b.place.apply(try c.eval(x1)), p);
            } else {
                lo = x1;
                x1 = x2;
                f1 = f2;
                x2 = lo + g * (hi - lo);
                f2 = cc.dist(b.place.apply(try c.eval(x2)), p);
            }
        }
        if (f1 < best) {
            best = f1;
            bt = x1;
        }
        if (f2 < best) {
            best = f2;
            bt = x2;
        }
        return .{ best, bt };
    }

    /// +1 when record `r` runs in the curve parameter direction of EDGE `ei`, -1 against it
    /// and 0 when it gives no direction. See the file comment.
    pub fn recordDir(b: *const Body, ei: u32, r: []const V3) Error!i2 {
        const g = b.edges[ei].geom;
        if (r.len < 2) return 0;
        if (r.len == 2) {
            if (g != .line) return 0;
            const d = (try b.curveDist(ei, r[1]))[1] - (try b.curveDist(ei, r[0]))[1];
            return if (d > 0) 1 else if (d < 0) -1 else 0;
        }
        if (g == .conic) return g.conic.turn(r);
        var votes: i64 = 0;
        var prev = (try b.curveDist(ei, r[1]))[1];
        for (r[2..]) |p| {
            const at = (try b.curveDist(ei, p))[1];
            if (at > prev) votes += 1 else if (at < prev) votes -= 1;
            prev = at;
        }
        return if (votes > 0) 1 else if (votes < 0) -1 else 0;
    }
};

/// The one usable record without an owner in entries `lo..hi`, or null for none or several.
fn live(use: []const bool, cands: []const u32, owner: []const ?u32, lo: usize, hi: usize) ?u32 {
    var one: ?u32 = null;
    for (lo..hi) |i| if (use[i] and owner[cands[i]] == null) {
        if (one != null and one.? != cands[i]) return null;
        one = cands[i];
    };
    return one;
}

/// Whether a fin keeps the record order. `record_dir` is +1 when the record runs in the curve
/// direction, -1 against it and 0 when the record gives no direction. Null for 0.
pub fn keep(record_dir: i2, curve_sense: u8, fin_sense: u8) ?bool {
    if (record_dir == 0) return null;
    return (record_dir > 0) == ((curve_sense == '+') == (fin_sense == '+'));
}

fn sampleCurve(gpa: Allocator, c: bspline.Curve, place: Place) (Error || Allocator.Error)!Samples {
    const u = c.basis.u;
    const p = c.basis.degree;
    var spans: usize = 0;
    for (p..c.basis.n) |k| spans += @intFromBool(u[k + 1] > u[k]);
    const n = spans * span_samples + 1;
    const ts = try gpa.alloc(f64, n);
    errdefer gpa.free(ts);
    const pts = try gpa.alloc(V3, n);
    errdefer gpa.free(pts);
    var i: usize = 0;
    for (p..c.basis.n) |k| {
        if (!(u[k + 1] > u[k])) continue;
        for (0..span_samples) |j| {
            ts[i] = u[k] + (u[k + 1] - u[k]) * @as(f64, @floatFromInt(j)) / span_samples;
            i += 1;
        }
    }
    ts[i] = u[c.basis.n];
    for (ts, pts) |t, *q| {
        q.* = place.apply(try c.eval(t));
        if (!cc.finite(q.*)) return error.ResultNonfinite;
    }
    return .{ .ts = ts, .pts = pts };
}

/// The distance from `p` to polyline `l`, and the arc position of the nearest point.
fn polyDist(l: []const V3, p: V3) [2]f64 {
    var best: [2]f64 = .{ std.math.inf(f64), 0 };
    var s: f64 = 0;
    for (l[0 .. l.len - 1], l[1..]) |a, b| {
        const d = cc.sub(b, a);
        const len2 = cc.dot(d, d);
        const t = if (len2 > 0) std.math.clamp(cc.dot(cc.sub(p, a), d) / len2, 0, 1) else 0;
        const e = cc.dist(.{ a[0] + d[0] * t, a[1] + d[1] * t, a[2] + d[2] * t }, p);
        if (e < best[0]) best = .{ e, s + t * @sqrt(len2) };
        s += @sqrt(len2);
    }
    return best;
}

fn scl(a: V3, s: f64) V3 {
    return .{ a[0] * s, a[1] * s, a[2] * s };
}

const testing = std.testing;

/// The plane z = 0 over x and y in [-10, 10], with u along x and v along y.
fn flatNet() [12]f64 {
    return .{ -10, -10, 0, -10, 10, 0, 10, -10, 0, 10, 10, 0 };
}

fn flat(net: *const [12]f64) bspline.SurfaceFields {
    return .{ .u_degree = 1, .v_degree = 1, .n_u = 2, .n_v = 2, .vertex_dim = 3, .rational = false, .vertices = net, .u_mult = &.{ 2, 2 }, .v_mult = &.{ 2, 2 }, .u_knots = &.{ 0, 1 }, .v_knots = &.{ 0, 1 } };
}

/// `n` + 1 points of a circle of radius `r` about (cx, 0, z), counter-clockwise about +z
/// when `ccw`, from angle `a0` over `sweep` radians.
fn arc(comptime n: usize, cx: f64, r: f64, z: f64, a0: f64, sweep: f64, ccw: bool) [n + 1]V3 {
    var out: [n + 1]V3 = undefined;
    for (&out, 0..) |*p, i| {
        const t = a0 + (if (ccw) sweep else -sweep) * @as(f64, @floatFromInt(i)) / n;
        p.* = .{ cx + r * @cos(t), r * @sin(t), z };
    }
    return out;
}

fn circleGeom(cx: f64, r: f64, z: f64) Geom {
    return .{ .conic = .{ .c = .{ cx, 0, z }, .n = .{ 0, 0, 1 }, .x = .{ 1, 0, 0 }, .a = r, .b = r } };
}

const sq = [4]V3{ .{ -8, -8, 0 }, .{ 8, -8, 0 }, .{ 8, 8, 0 }, .{ -8, 8, 0 } };
const sq_rec = [4][2]V3{ .{ sq[0], sq[1] }, .{ sq[1], sq[2] }, .{ sq[3], sq[2] }, .{ sq[0], sq[3] } };

/// The LINE edges of the outer square. Records 0 to 3 run along +x or +y. The loop runs
/// counter-clockwise, so the top and left fins run against their records with sense '-'.
fn squareEdges() [4]Edge {
    var out: [4]Edge = undefined;
    for (&out, sq_rec) |*e, r| e.* = .{ .geom = .{ .line = .{ .p = r[0], .d = cc.sub(r[1], r[0]) } }, .ends = r };
    return out;
}

fn squareFins() [4]Fin {
    return .{
        .{ .edge = 0, .sense = '+', .from = sq[0], .to = sq[1] },
        .{ .edge = 1, .sense = '+', .from = sq[1], .to = sq[2] },
        .{ .edge = 2, .sense = '-', .from = sq[2], .to = sq[3] },
        .{ .edge = 3, .sense = '-', .from = sq[3], .to = sq[0] },
    };
}

test "ring: fin sense '-' reverses a counter-clockwise hole record and loopTrim accepts the face" {
    const a = testing.allocator;
    const net = flatNet();
    const s = try bspline.Surface.init(a, flat(&net));
    defer s.deinit(a);
    const hole = arc(32, 0, 3, 0, 0, 2 * std.math.pi, true);
    const recs = [_][]const V3{ &sq_rec[0], &sq_rec[1], &sq_rec[2], &sq_rec[3], &hole };
    var edges: [5]Edge = undefined;
    edges[0..4].* = squareEdges();
    edges[4] = .{ .geom = circleGeom(0, 3, 0) };
    const body = try Body.init(a, .{}, &recs, &edges, 1e-3);
    defer body.deinit(a);
    for (body.picks, 0..) |pk, i| {
        try testing.expectEqual(Status.ok, pk.status);
        try testing.expectEqual(Basis.curve, pk.basis);
        try testing.expectEqual(@as(?u32, @intCast(i)), pk.record);
    }
    const outer = squareFins();
    for ([_]u8{ '-', '+' }, [_]?Error{ null, error.TrimOrientation }) |fs, want| {
        const ring = [_]Fin{.{ .edge = 4, .sense = fs }};
        const f = try body.face(a, &.{ &outer, &ring }, s);
        defer f.deinit(a);
        try testing.expectEqual(@as(?Error, null), f.refusal);
        try testing.expectEqual(@as(i2, 1), f.notes[4].record_dir);
        try testing.expectEqual(fs == '-', f.notes[4].reversed);
        try testing.expectEqual(@as(usize, 4), f.loops[0].len);
        try testing.expectEqual(@as(usize, 32), f.loops[1].len);
        try testing.expectEqual(hole[0], f.loops[1][0]);
        try testing.expect(f.max_dist <= 1e-12);
        var why: bspline.Refusal = .{};
        const loops: []const []const V3 = &.{ f.loops[0], f.loops[1] };
        if (want) |e| {
            try testing.expectError(e, bspline.faceDomainIn(a, s, .{}, loops, null, 1e-3, &why));
        } else {
            const d = try bspline.faceDomainIn(a, s, .{}, loops, null, 1e-3, &why);
            const m = try s.meshDomain(a, .{}, d, .{ .tol = 1e-2 });
            defer m.deinit(a);
            // The square minus the 32-gon of radius 3.
            var area: f64 = 0;
            for (m.tris) |t| {
                const p = m.pts[t[0]];
                area += cc.cross(cc.sub(m.pts[t[1]], p), cc.sub(m.pts[t[2]], p))[2] / 2;
            }
            try testing.expectApproxEqRel(256 - 16 * 9 * @sin(std.math.pi / 16.0), area, 1e-9);
        }
    }
}

test "ring: the record that fits the curve wins over earlier and later closed records" {
    const a = testing.allocator;
    const unrelated = arc(40, 50, 3, 0, 0, 2 * std.math.pi, true);
    const near = arc(32, 0, 3.01, 0, 0, 2 * std.math.pi, true);
    const own = arc(32, 0, 3, 0, 0, 2 * std.math.pi, false);
    const open = arc(8, 0, 3, 0, 0, 1, true);
    const recs = [_][]const V3{ &unrelated, &open, &own, &near };
    const edges = [_]Edge{.{ .geom = circleGeom(0, 3, 0), .sense = '-' }};
    const body = try Body.init(a, .{}, &recs, &edges, 1e-3);
    defer body.deinit(a);
    // The open record is no ring candidate. The 3.01 circle lies 1e-2 off the curve.
    try testing.expectEqual(Pick{ .status = .ok, .basis = .curve, .record = 2, .candidates = 3, .fits = 1, .curve_dist = body.picks[0].curve_dist }, body.picks[0]);
    try testing.expect(body.picks[0].curve_dist.? <= 1e-12);
    // The record runs clockwise, against the curve. Curve sense '-' and fin sense '+'
    // give keep(-1, '-', '+') = true.
    const f = try body.face(a, &.{&.{.{ .edge = 0, .sense = '+' }}}, null);
    defer f.deinit(a);
    try testing.expectEqual(@as(?Error, null), f.refusal);
    try testing.expectEqual(@as(i2, -1), f.notes[0].record_dir);
    try testing.expect(!f.notes[0].reversed);
    try testing.expectEqualSlices(V3, own[0..32], f.loops[0]);
}

test "ring: drop, dup, shared, null, unsupported, tolerant and undirected rings refuse" {
    const a = testing.allocator;
    const own = arc(32, 0, 3, 0, 0, 2 * std.math.pi, true);
    const other = arc(32, 20, 3, 0, 0, 2 * std.math.pi, true);
    const off = arc(32, 0, 3.02, 0, 0, 2 * std.math.pi, true);
    // Angles 0, 90, 0, 90, 0 degrees: closed and on the circle with zero turn.
    const back = [_]V3{ .{ 3, 0, 0 }, .{ 0, 3, 0 }, .{ 3, 0, 0 }, .{ 0, 3, 0 }, .{ 3, 0, 0 } };
    const C = struct {
        fn status(recs: []const []const V3, edges: []const Edge, ei: usize) !Status {
            const body = try Body.init(testing.allocator, .{}, recs, edges, 1e-3);
            defer body.deinit(testing.allocator);
            return body.picks[ei].status;
        }
    };
    const circ = Edge{ .geom = circleGeom(0, 3, 0) };
    // Positive control.
    try testing.expectEqual(Status.ok, try C.status(&.{ &other, &own }, &.{circ}, 0));
    // Drop: only off-curve candidates remain.
    try testing.expectEqual(Status.no_record, try C.status(&.{&other}, &.{circ}, 0));
    // Dup: two equal records fit.
    try testing.expectEqual(Status.ambiguous, try C.status(&.{ &own, &own }, &.{circ}, 0));
    // Two EDGEs on the same circle claim the one record.
    try testing.expectEqual(Status.shared, try C.status(&.{&own}, &.{ circ, circ }, 1));
    try testing.expectEqual(Status.null_curve, try C.status(&.{&own}, &.{.{ .geom = .none, .tol = 0.06 }}, 0));
    try testing.expectEqual(Status.unsupported_curve, try C.status(&.{&own}, &.{.{ .geom = .{ .unsupported = 137 } }}, 0));
    // A record 0.02 off the curve fits an EDGE tolerance of 0.05 and no EDGE without one.
    try testing.expectEqual(Status.edge_tolerance, try C.status(&.{&off}, &.{.{ .geom = circleGeom(0, 3, 0), .tol = 0.05 }}, 0));
    try testing.expectEqual(Status.no_record, try C.status(&.{&off}, &.{.{ .geom = circleGeom(0, 3, 0), .tol = 0.01 }}, 0));
    try testing.expectEqual(Status.no_record, try C.status(&.{&off}, &.{circ}, 0));
    // An invalid conic has no evaluable curve.
    var bad = circleGeom(0, 3, 0);
    bad.conic.n = .{ 0, 0, 2 };
    try testing.expectEqual(Status.unsupported_curve, try C.status(&.{&own}, &.{.{ .geom = bad }}, 0));
    // Each refusal maps to its error.
    const body = try Body.init(a, .{}, &.{&back}, &.{circ}, 1e-3);
    defer body.deinit(a);
    try testing.expectEqual(Status.ok, body.picks[0].status);
    const f = try body.face(a, &.{&.{.{ .edge = 0, .sense = '+' }}}, null);
    defer f.deinit(a);
    try testing.expectEqual(@as(?Error, error.TrimNoDirection), f.refusal);
    try testing.expectEqual(Status.no_direction, f.notes[0].status);
    const nb = try Body.init(a, .{}, &.{&own}, &.{.{ .geom = .none }}, 1e-3);
    defer nb.deinit(a);
    const nf = try nb.face(a, &.{&.{.{ .edge = 0, .sense = '-' }}}, null);
    defer nf.deinit(a);
    try testing.expectEqual(@as(?Error, error.TrimNullCurve), nf.refusal);
    try testing.expectEqual(@as(usize, 0), nf.loops[0].len);
    try testing.expectEqualStrings("trim_null_curve", bspline.reason(nf.refusal.?));
}

test "open: fin sense and vertex order agree on a circle arc and a conflict refuses" {
    const a = testing.allocator;
    // A counter-clockwise half circle from (3, 0) to (-3, 0) and its closing diameter.
    const half = arc(16, 0, 3, 0, 0, std.math.pi, true);
    const dia = [_]V3{ .{ -3, 0, 0 }, .{ 3, 0, 0 } };
    const ends = [2]V3{ .{ 3, 0, 0 }, .{ -3, 0, 0 } };
    const edges = [_]Edge{
        .{ .geom = circleGeom(0, 3, 0), .ends = ends },
        .{ .geom = .{ .line = .{ .p = dia[0], .d = .{ 1, 0, 0 } } }, .ends = .{ ends[1], ends[0] } },
    };
    const body = try Body.init(a, .{}, &.{ &half, &dia }, &edges, 1e-3);
    defer body.deinit(a);
    // Counter-clockwise loop: the arc runs with the curve and the record.
    const good = [_]Fin{ .{ .edge = 0, .sense = '+', .from = ends[0], .to = ends[1] }, .{ .edge = 1, .sense = '+', .from = ends[1], .to = ends[0] } };
    const f = try body.face(a, &.{&good}, null);
    defer f.deinit(a);
    try testing.expectEqual(@as(?Error, null), f.refusal);
    try testing.expectEqual(@as(usize, 17), f.loops[0].len);
    try testing.expectEqual([2]i2{ 1, 1 }, [2]i2{ f.notes[0].record_dir, f.notes[1].record_dir });
    // Clockwise loop with the same senses: the vertices run against keep.
    const flipped = [_]Fin{ .{ .edge = 1, .sense = '+', .from = ends[0], .to = ends[1] }, .{ .edge = 0, .sense = '+', .from = ends[1], .to = ends[0] } };
    const g = try body.face(a, &.{&flipped}, null);
    defer g.deinit(a);
    try testing.expectEqual(@as(?Error, error.TrimSenseConflict), g.refusal);
    try testing.expectEqual(Status.sense_conflict, g.notes[0].status);
    // The clockwise loop with fin senses '-' is consistent.
    const rev = [_]Fin{ .{ .edge = 1, .sense = '-', .from = ends[0], .to = ends[1] }, .{ .edge = 0, .sense = '-', .from = ends[1], .to = ends[0] } };
    const h = try body.face(a, &.{&rev}, null);
    defer h.deinit(a);
    try testing.expectEqual(@as(?Error, null), h.refusal);
    try testing.expect(h.notes[0].reversed and h.notes[1].reversed);
    try testing.expectEqual(half[15], h.loops[0][1]);
}

test "open: an EDGE without a curve takes its vertex record only when no other EDGE can" {
    const a = testing.allocator;
    const p = [2]V3{ .{ 0, 0, 0 }, .{ 4, 0, 0 } };
    const r0 = [_]V3{ p[0], .{ 2, 1, 0 }, p[1] };
    const r1 = [_]V3{ p[1], .{ 2, -1, 0 }, p[0] };
    const line = [_]V3{ p[0], p[1] };
    const none = Edge{ .geom = .none, .ends = p };
    const ln = Edge{ .geom = .{ .line = .{ .p = p[0], .d = .{ 1, 0, 0 } } }, .ends = p };
    {
        // The line claims its own record. The null EDGE takes the one record left.
        const body = try Body.init(a, .{}, &.{ &r0, &line }, &.{ none, ln }, 1e-3);
        defer body.deinit(a);
        try testing.expectEqual(Pick{ .status = .ok, .basis = .ends, .record = 0, .candidates = 2 }, body.picks[0]);
        try testing.expectEqual(@as(?u32, 1), body.picks[1].record);
        const f = try body.face(a, &.{&.{ .{ .edge = 0, .sense = '+', .from = p[1], .to = p[0] }, .{ .edge = 1, .sense = '+', .from = p[0], .to = p[1] } }}, null);
        defer f.deinit(a);
        try testing.expectEqual(@as(?Error, null), f.refusal);
        try testing.expectEqualSlices(V3, &.{ r0[1], p[0], p[1] }, f.loops[0]);
    }
    {
        // Two null EDGEs on the same vertices have no identity.
        const body = try Body.init(a, .{}, &.{ &r0, &r1 }, &.{ none, none }, 1e-3);
        defer body.deinit(a);
        try testing.expectEqual(Status.ambiguous, body.picks[0].status);
        try testing.expectEqual(Status.ambiguous, body.picks[1].status);
    }
    {
        // One record for two EDGEs: one of them has no record and the source names neither.
        const body = try Body.init(a, .{}, &.{&r0}, &.{ none, none }, 1e-3);
        defer body.deinit(a);
        try testing.expectEqual(Status.shared, body.picks[0].status);
        const lb = try Body.init(a, .{}, &.{&line}, &.{ none, ln }, 1e-3);
        defer lb.deinit(a);
        try testing.expectEqual(Status.shared, lb.picks[0].status);
        try testing.expectEqual(Status.shared, lb.picks[1].status);
    }
}

test "intersection: the chart and both surfaces fix the ring record" {
    const a = testing.allocator;
    // The circle x² + y² = 9 in the plane z = 0 as the intersection of that plane and the
    // cylinder of radius 3. The cylinder is "other". The chart is a 24-gon with chordal error
    // 3·(1 - cos(π/24)).
    var chart: [25]V3 = arc(24, 0, 3, 0, 0, 2 * std.math.pi, true);
    const chordal = 3 * (1 - @cos(std.math.pi / 24.0));
    const own = arc(40, 0, 3, 0, 0.1, 2 * std.math.pi, true);
    const lifted = arc(40, 0, 3, 0.005, 0.1, 2 * std.math.pi, true);
    const surfaces = [2]Surf{ .{ .plane = .{ .p = .{ 0, 0, 0 }, .n = .{ 0, 0, 1 } } }, .other };
    const edges = [_]Edge{.{ .geom = .{ .intersection = .{ .chart = &chart, .chordal = chordal, .surfaces = surfaces } } }};
    {
        const body = try Body.init(a, .{}, &.{ &lifted, &own }, &edges, 1e-3);
        defer body.deinit(a);
        try testing.expectEqual(@as(?u32, 1), body.picks[0].record);
        try testing.expect(body.picks[0].curve_dist.? <= chordal);
        try testing.expect(body.picks[0].isect_dist.? <= 1e-12);
        try testing.expectEqual(@as(i2, 1), try body.recordDir(0, &own));
        try testing.expectEqual(@as(i2, -1), try body.recordDir(0, &arc(40, 0, 3, 0, 0.1, 2 * std.math.pi, false)));
    }
    {
        // The lifted record lies 0.005 above the plane and inside the chart error.
        const body = try Body.init(a, .{}, &.{&lifted}, &edges, 1e-3);
        defer body.deinit(a);
        try testing.expectEqual(Status.no_record, body.picks[0].status);
        // Without a surface that evaluates, the chart alone takes it.
        var loose = edges;
        loose[0].geom.intersection.surfaces = .{ .other, .other };
        const lb = try Body.init(a, .{}, &.{&lifted}, &loose, 1e-3);
        defer lb.deinit(a);
        try testing.expectEqual(Status.ok, lb.picks[0].status);
    }
}

test "b_curve: a rational circle fixes its ring record and its parameter direction" {
    const a = testing.allocator;
    const w = @sqrt(0.5);
    const xy = [9][3]f64{ .{ 1, 0, 1 }, .{ 1, 1, w }, .{ 0, 1, 1 }, .{ -1, 1, w }, .{ -1, 0, 1 }, .{ -1, -1, w }, .{ 0, -1, 1 }, .{ 1, -1, w }, .{ 1, 0, 1 } };
    var net: [36]f64 = undefined;
    for (xy, 0..) |c, i| net[4 * i ..][0..4].* = .{ c[2] * c[0], c[2] * c[1], 0, c[2] };
    const c = try bspline.Curve.init(a, .{ .degree = 2, .n_vertices = 9, .vertex_dim = 4, .rational = true, .closed = true, .vertices = &net, .knot_mult = &.{ 3, 2, 2, 2, 3 }, .knots = &.{ 0, 0.25, 0.5, 0.75, 1 } });
    defer c.deinit(a);
    // Place scale 3 maps the unit circle to radius 3.
    const place = Place{ .scale = 3 };
    const own = arc(32, 0, 3, 0, 0.3, 2 * std.math.pi, false);
    const wrong = arc(32, 0, 3.005, 0, 0.3, 2 * std.math.pi, false);
    const edges = [_]Edge{.{ .geom = .{ .b_curve = c }, .sense = '+' }};
    const body = try Body.init(a, place, &.{ &wrong, &own }, &edges, 1e-3);
    defer body.deinit(a);
    try testing.expectEqual(@as(?u32, 1), body.picks[0].record);
    try testing.expect(body.picks[0].curve_dist.? <= 1e-9);
    try testing.expectEqual(@as(i2, -1), try body.recordDir(0, &own));
    // keep(-1, '+', '+') is false: the fin reverses the clockwise record.
    const f = try body.face(a, &.{&.{.{ .edge = 0, .sense = '+' }}}, null);
    defer f.deinit(a);
    try testing.expect(f.notes[0].reversed);
    try testing.expectEqual(own[31], f.loops[0][1]);
}

test "surface: a ring on its curve and off the face surface refuses with the EDGE tolerance or off_surface" {
    const a = testing.allocator;
    const net = flatNet();
    const s = try bspline.Surface.init(a, flat(&net));
    defer s.deinit(a);
    // The curve and the record lie 0.03 above the face surface.
    const hole = arc(32, 0, 3, 0.03, 0, 2 * std.math.pi, true);
    const recs = [_][]const V3{ &sq_rec[0], &sq_rec[1], &sq_rec[2], &sq_rec[3], &hole };
    var edges: [5]Edge = undefined;
    edges[0..4].* = squareEdges();
    const outer = squareFins();
    const ring = [_]Fin{.{ .edge = 4, .sense = '-' }};
    for ([_]?f64{ null, 0.01, 0.05 }, [_]Error{ error.TrimOffSurface, error.TrimOffSurface, error.TrimEdgeTolerance }) |tol, want| {
        edges[4] = .{ .geom = circleGeom(0, 3, 0.03), .tol = tol };
        const body = try Body.init(a, .{}, &recs, &edges, 1e-3);
        defer body.deinit(a);
        try testing.expectEqual(Status.ok, body.picks[4].status);
        const f = try body.face(a, &.{ &outer, &ring }, s);
        defer f.deinit(a);
        try testing.expectEqual(@as(?Error, want), f.refusal);
        try testing.expectApproxEqAbs(0.03, f.notes[4].surface_dist.?, 1e-12);
        try testing.expectApproxEqAbs(0.03, f.max_dist, 1e-12);
        try testing.expectEqual(Status.ok, f.notes[0].status);
    }
    // An identity refusal in a later loop outranks the surface refusal of an earlier one.
    edges[4] = .{ .geom = circleGeom(0, 3, 0.03) };
    edges[0].geom.line.p[2] = 0.5;
    const body = try Body.init(a, .{}, &recs, &edges, 1e-3);
    defer body.deinit(a);
    edges[0].geom.line.p[2] = 0;
    const f = try body.face(a, &.{ &ring, &outer }, s);
    defer f.deinit(a);
    try testing.expectEqual(@as(?Error, error.TrimNoRecord), f.refusal);
}

test "assoc: every allocation failure frees what was taken" {
    const S = struct {
        fn run(a: Allocator) !void {
            const net = flatNet();
            const s = try bspline.Surface.init(a, flat(&net));
            defer s.deinit(a);
            const hole = arc(32, 0, 3, 0, 0, 2 * std.math.pi, true);
            const recs = [_][]const V3{ &sq_rec[0], &sq_rec[1], &sq_rec[2], &sq_rec[3], &hole };
            var edges: [5]Edge = undefined;
            edges[0..4].* = squareEdges();
            edges[4] = .{ .geom = circleGeom(0, 3, 0) };
            const body = try Body.init(a, .{}, &recs, &edges, 1e-3);
            defer body.deinit(a);
            const outer = squareFins();
            const f = try body.face(a, &.{ &outer, &.{.{ .edge = 4, .sense = '-' }} }, s);
            f.deinit(a);
        }
    };
    try testing.checkAllAllocationFailures(testing.allocator, S.run, .{});
}

test "keep: fin sense and curve sense" {
    try testing.expectEqual(@as(?bool, true), keep(1, '+', '+'));
    try testing.expectEqual(@as(?bool, true), keep(1, '-', '-'));
    try testing.expectEqual(@as(?bool, false), keep(1, '+', '-'));
    try testing.expectEqual(@as(?bool, false), keep(-1, '+', '+'));
    try testing.expectEqual(@as(?bool, true), keep(-1, '-', '+'));
    try testing.expectEqual(@as(?bool, null), keep(0, '+', '-'));
}
