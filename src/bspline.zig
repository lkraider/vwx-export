// SPDX-License-Identifier: Apache-2.0
//! B-spline and NURBS curves and tensor-product surfaces built from validated field arrays.
//!
//! The inputs are the fields of an XT NURBS_CURVE or NURBS_SURF record and the arrays its
//! BSPLINE_VERTICES, KNOT_MULT and KNOT_SET records hold. This file reads no XT stream.
//! The exporter reads the records and passes the arrays in the order below.
//!
//! Knots. `knots` holds the distinct knot values in increasing order. `mult[i]` is the
//! multiplicity of `knots[i]`. The expanded knot vector repeats each value `mult[i]` times.
//! Its length must equal `n_vertices + degree + 1`. Interior multiplicities are at most
//! `degree`. End multiplicities are at most `degree + 1`.
//!
//! Domain. With expanded knots U and n vertices, the valid parameter range is
//! [U[degree], U[n]]. Every evaluator returns `error.OutsideDomain` for a parameter outside
//! that range. Nothing here extrapolates.
//!
//! Vertices. Each vertex holds `vertex_dim` reals. A non-rational vertex is (x, y, z) or
//! (x, y). A rational vertex adds the weight w as its last real. `WeightForm.homogeneous`
//! reads (w·x, w·y, w·z, w): the first reals are already multiplied by the weight.
//! `WeightForm.cartesian` reads (x, y, z, w): the first reals are the point itself.
//! XT stores homogeneous vertices. On four rational B_CURVEs measured, the section 13 points
//! lie within 4.6e-14 mm of the homogeneous reading and 8.4 to 10.8 mm off the Cartesian
//! reading.
//!
//! Surface net. Vertex (i, j) has u index i in 0..n_u and v index j in 0..n_v.
//! `NetOrder.v_fastest` stores it at position i·n_v + j. `NetOrder.u_fastest` stores it at
//! j·n_u + i. XT stores `v_fastest`. The edge points of one B-surface face measured lie within
//! 4.3e-14 mm of the `v_fastest` surface and 24.6 mm off the `u_fastest` surface.
//!
//! Periodic input. A periodic record is accepted when the spline at the two domain ends
//! coincides. A record whose knot vector has no multiplicity degree + 1 at an end gets
//! knots inserted at that domain end until it has, and the knots and vertices outside the
//! domain are dropped. The spline on the domain is unchanged, and `Basis.u` is clamped.
//!
//! Outputs. Every refusal is an `Error` value. `reason` names it and `category` classes it.
//! - `Curve.eval` and `Surface.eval` return points on the exact spline.
//! - `Curve.polyline` returns curve points at parameters it reports. The chords between them
//!   carry no error bound.
//! - `Surface.grid` returns surface samples on a parameter grid that contains every interior
//!   knot line.
//! - `Surface.mesh` and `Surface.meshDomain` return triangles with a deviation figure.
//!   `Bound.exact` is a proved bound for degree 1x1 non-rational surfaces over a rectangle.
//!   `Bound.sampled` is a sampled figure for every other surface and for plane cuts.
//!   `Mesh.proved` holds a second-derivative bound for grid and loop meshes. It is null for
//!   plane cuts and when a triangle crosses a knot line where the surface is only C0.
//! - `faceDomain` returns a supported trim domain for the loops of one face or an error.
//!   The supported domains are an iso-parametric rectangle, a band between two iso lines of
//!   a closed surface, and one bilinear knot cell cut by one plane. A full control-net
//!   rectangle is returned only when the face loop runs around it.
//!
//! A mesh is a set of surface triangles. It is no ACIS solid. Nothing here closes a shell.

const std = @import("std");
const Allocator = std.mem.Allocator;
const trim = @import("bspline_trim.zig");

pub const V3 = [3]f64;

/// The highest degree any evaluator here takes. Basis arrays live on the stack.
pub const max_degree = 15;

/// Why an input was refused or a request could not be met. `reason` gives the snake_case
/// name the exporter writes in a diagnostic. `category` gives the vwx-export/1 reason class.
pub const Error = error{
    DegreeZero,
    DegreeTooHigh,
    TooFewVertices,
    VertexDim,
    VertexCount,
    KnotCount,
    KnotNonfinite,
    KnotOrder,
    KnotMultiplicity,
    KnotSum,
    EmptyDomain,
    VertexNonfinite,
    WeightNonfinite,
    WeightNonpositive,
    PeriodicNotClosed,
    ClosedMismatch,
    Degenerate,
    ParameterNonfinite,
    OutsideDomain,
    ResultNonfinite,
    Segments,
    TooManyPoints,
    ToleranceNotReached,
    TrimLoops,
    TrimOffSurface,
    TrimNotRectangle,
    TrimNotBand,
    TrimNotPlaneCut,
    TrimCutSurface,
    TrimLoopPoints,
    TrimCrossing,
    TrimOrientation,
    TrimWinding,
    TrimMesh,
    TrimNullCurve,
    TrimUnsupportedCurve,
    TrimNoRecord,
    TrimAmbiguous,
    TrimShared,
    TrimEdgeTolerance,
    TrimNoDirection,
    TrimSenseConflict,
};

/// The vwx-export/1 omission class of a refusal.
/// `missing_decoder` marks a source representation this module does not evaluate.
/// `missing_topology` marks a face whose trim domain this module does not support.
pub const Category = enum { missing_decoder, missing_topology };

/// Errors outside `Error`, such as `error.OutOfMemory`, return their Zig error name.
pub fn reason(e: anyerror) []const u8 {
    return switch (e) {
        error.DegreeZero => "degree_zero",
        error.DegreeTooHigh => "degree_too_high",
        error.TooFewVertices => "too_few_vertices",
        error.VertexDim => "vertex_dim",
        error.VertexCount => "vertex_count",
        error.KnotCount => "knot_count",
        error.KnotNonfinite => "knot_nonfinite",
        error.KnotOrder => "knot_order",
        error.KnotMultiplicity => "knot_multiplicity",
        error.KnotSum => "knot_sum",
        error.EmptyDomain => "empty_domain",
        error.VertexNonfinite => "vertex_nonfinite",
        error.WeightNonfinite => "weight_nonfinite",
        error.WeightNonpositive => "weight_nonpositive",
        error.PeriodicNotClosed => "periodic_not_closed",
        error.ClosedMismatch => "closed_mismatch",
        error.Degenerate => "degenerate",
        error.ParameterNonfinite => "parameter_nonfinite",
        error.OutsideDomain => "outside_domain",
        error.ResultNonfinite => "result_nonfinite",
        error.Segments => "segments",
        error.TooManyPoints => "too_many_points",
        error.ToleranceNotReached => "tolerance_not_reached",
        error.TrimLoops => "trim_loops",
        error.TrimOffSurface => "trim_off_surface",
        error.TrimNotRectangle => "trim_not_rectangle",
        error.TrimNotBand => "trim_not_band",
        error.TrimNotPlaneCut => "trim_not_plane_cut",
        error.TrimCutSurface => "trim_cut_surface",
        error.TrimLoopPoints => "trim_loop_points",
        error.TrimCrossing => "trim_crossing",
        error.TrimOrientation => "trim_orientation",
        error.TrimWinding => "trim_winding",
        error.TrimMesh => "trim_mesh",
        error.TrimNullCurve => "trim_null_curve",
        error.TrimUnsupportedCurve => "trim_unsupported_curve",
        error.TrimNoRecord => "trim_no_record",
        error.TrimAmbiguous => "trim_ambiguous",
        error.TrimShared => "trim_shared",
        error.TrimEdgeTolerance => "trim_edge_tolerance",
        error.TrimNoDirection => "trim_no_direction",
        error.TrimSenseConflict => "trim_sense_conflict",
        else => @errorName(e),
    };
}

pub fn category(e: anyerror) Category {
    return switch (e) {
        error.TrimLoops, error.TrimOffSurface, error.TrimNotRectangle, error.TrimNotBand, error.TrimNotPlaneCut, error.TrimCutSurface, error.TrimLoopPoints, error.TrimCrossing, error.TrimOrientation, error.TrimWinding, error.TrimMesh => .missing_topology,
        error.TrimNullCurve, error.TrimUnsupportedCurve, error.TrimNoRecord, error.TrimAmbiguous, error.TrimShared, error.TrimEdgeTolerance, error.TrimNoDirection, error.TrimSenseConflict => .missing_topology,
        else => .missing_decoder,
    };
}

pub const WeightForm = enum { homogeneous, cartesian };
pub const NetOrder = enum { v_fastest, u_fastest };

/// The map from source coordinates to document coordinates: `p·scale - offset`.
/// The exporter places an XT point at `p·1e4 - t` mm, where t is the section 18 translation.
pub const Place = struct {
    scale: f64 = 1,
    offset: V3 = .{ 0, 0, 0 },

    pub fn xt(t: V3) Place {
        return .{ .scale = 1e4, .offset = t };
    }
    pub fn apply(pl: Place, p: V3) V3 {
        return .{ p[0] * pl.scale - pl.offset[0], p[1] * pl.scale - pl.offset[1], p[2] * pl.scale - pl.offset[2] };
    }
};

fn sub(a: V3, b: V3) V3 {
    return .{ a[0] - b[0], a[1] - b[1], a[2] - b[2] };
}
fn add(a: V3, b: V3) V3 {
    return .{ a[0] + b[0], a[1] + b[1], a[2] + b[2] };
}
fn scl(a: V3, s: f64) V3 {
    return .{ a[0] * s, a[1] * s, a[2] * s };
}
fn dot(a: V3, b: V3) f64 {
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
}
fn cross(a: V3, b: V3) V3 {
    return .{ a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0] };
}
fn norm(a: V3) f64 {
    return @sqrt(dot(a, a));
}
fn finite3(a: V3) bool {
    return std.math.isFinite(a[0]) and std.math.isFinite(a[1]) and std.math.isFinite(a[2]);
}

/// One parametric direction: degree and expanded knot vector.
pub const Basis = struct {
    degree: usize,
    /// Number of control points in this direction.
    n: usize,
    /// Expanded knot vector, length n + degree + 1.
    u: []f64,

    /// Expands and checks distinct knots and multiplicities. `u` is allocated in `gpa`.
    fn init(gpa: Allocator, degree: usize, n: usize, knots: []const f64, mult: []const u32) (Error || Allocator.Error)!Basis {
        if (degree == 0) return error.DegreeZero;
        if (degree > max_degree) return error.DegreeTooHigh;
        if (n < degree + 1) return error.TooFewVertices;
        if (knots.len != mult.len or knots.len < 2) return error.KnotCount;
        var sum: usize = 0;
        for (knots, mult, 0..) |k, m, i| {
            if (!std.math.isFinite(k)) return error.KnotNonfinite;
            if (i > 0 and !(k > knots[i - 1])) return error.KnotOrder;
            const end = i == 0 or i == knots.len - 1;
            if (m == 0 or m > degree + 1 or (!end and m > degree)) return error.KnotMultiplicity;
            sum += m;
        }
        if (sum != n + degree + 1) return error.KnotSum;
        const u = try gpa.alloc(f64, sum);
        var at: usize = 0;
        for (knots, mult) |k, m| {
            @memset(u[at..][0..m], k);
            at += m;
        }
        const b = Basis{ .degree = degree, .n = n, .u = u };
        if (!(b.lo() < b.hi())) {
            gpa.free(u);
            return error.EmptyDomain;
        }
        return b;
    }

    fn deinit(b: Basis, gpa: Allocator) void {
        gpa.free(b.u);
    }

    pub fn lo(b: Basis) f64 {
        return b.u[b.degree];
    }
    pub fn hi(b: Basis) f64 {
        return b.u[b.n];
    }
    fn clamped(b: Basis) bool {
        return b.u[0] == b.lo() and b.u[b.u.len - 1] == b.hi();
    }

    /// Index of vertex `i` in this direction and `o` in the other one. The net stores the
    /// u direction outer.
    fn netIndex(along_u: bool, n: usize, n_other: usize, i: usize, o: usize) usize {
        return if (along_u) i * n_other + o else o * n + i;
    }

    /// Clamps both domain ends of `h`, the net with `n_other` vertices in the other
    /// direction (The NURBS Book, section 12.2).
    fn clamp(b: *Basis, gpa: Allocator, h: *[][4]f64, n_other: usize, along_u: bool) Allocator.Error!void {
        const p = b.degree;
        for ([2]f64{ b.lo(), b.hi() }) |t| while (true) {
            var s: usize = 0;
            var k: usize = 0;
            for (b.u, 0..) |x, i| {
                if (x == t) s += 1;
                if (x <= t) k = i;
            }
            if (s >= p) break;
            try b.insert(gpa, h, n_other, along_u, t, k, s);
        };
        var below: usize = 0;
        var above: usize = 0;
        for (b.u) |x| {
            if (x < b.lo()) below += 1;
            if (x > b.hi()) above += 1;
        }
        const d0 = below -| 1;
        const d1 = above -| 1;
        const n = b.n - d0 - d1;
        const u = try gpa.alloc(f64, n + p + 1);
        errdefer gpa.free(u);
        @memcpy(u, b.u[d0..][0..u.len]);
        u[0] = b.lo();
        u[u.len - 1] = b.hi();
        const q = try gpa.alloc([4]f64, n * n_other);
        for (0..n) |i| for (0..n_other) |o| {
            q[netIndex(along_u, n, n_other, i, o)] = h.*[netIndex(along_u, b.n, n_other, i + d0, o)];
        };
        gpa.free(b.u);
        gpa.free(h.*);
        b.u = u;
        b.n = n;
        h.* = q;
    }

    /// Inserts `t` once into span k, where t has multiplicity s (The NURBS Book, A5.1).
    fn insert(b: *Basis, gpa: Allocator, h: *[][4]f64, n_other: usize, along_u: bool, t: f64, k: usize, s: usize) Allocator.Error!void {
        const p = b.degree;
        const u = try gpa.alloc(f64, b.u.len + 1);
        errdefer gpa.free(u);
        @memcpy(u[0 .. k + 1], b.u[0 .. k + 1]);
        u[k + 1] = t;
        @memcpy(u[k + 2 ..], b.u[k + 1 ..]);
        const q = try gpa.alloc([4]f64, (b.n + 1) * n_other);
        for (0..b.n + 1) |i| for (0..n_other) |o| {
            const pi = if (i > 0) h.*[netIndex(along_u, b.n, n_other, i - 1, o)] else undefined;
            q[netIndex(along_u, b.n + 1, n_other, i, o)] = if (i + p <= k)
                h.*[netIndex(along_u, b.n, n_other, i, o)]
            else if (i + s > k)
                pi
            else blk: {
                const a = (t - b.u[i]) / (b.u[i + p] - b.u[i]);
                const qi = h.*[netIndex(along_u, b.n, n_other, i, o)];
                var r: [4]f64 = undefined;
                for (0..4) |c| r[c] = a * qi[c] + (1 - a) * pi[c];
                break :blk r;
            };
        };
        gpa.free(b.u);
        gpa.free(h.*);
        b.u = u;
        b.n += 1;
        h.* = q;
    }

    fn check(b: Basis, t: f64) Error!void {
        if (!std.math.isFinite(t)) return error.ParameterNonfinite;
        if (t < b.lo() or t > b.hi()) return error.OutsideDomain;
    }

    /// The span k with u[k] <= t < u[k+1], degree <= k < n. The domain end takes the
    /// last non-empty span.
    fn span(b: Basis, t: f64) usize {
        if (t >= b.hi()) {
            var k = b.n - 1;
            while (b.u[k] == b.u[k + 1]) k -= 1;
            return k;
        }
        var lo_i = b.degree;
        var hi_i = b.n;
        while (hi_i - lo_i > 1) {
            const mid = (lo_i + hi_i) / 2;
            if (t < b.u[mid]) hi_i = mid else lo_i = mid;
        }
        return lo_i;
    }

    /// The span of `t` and the basis values and first derivatives on it. `sampledDeviation`
    /// computes one row per sample parameter and reuses it for every sample on that parameter.
    const Row = struct { k: usize, n: [2][max_degree + 1]f64 };

    fn row(b: Basis, t: f64) Error!Row {
        try b.check(t);
        var r: Row = .{ .k = b.span(t), .n = undefined };
        b.ders(r.k, t, &r.n);
        return r;
    }

    /// Basis values `ders[0]` and first derivatives `ders[1]` of the degree + 1 functions
    /// that are nonzero on span k (The NURBS Book, algorithm A2.3 with n = 1).
    fn ders(b: Basis, k: usize, t: f64, out: *[2][max_degree + 1]f64) void {
        const p = b.degree;
        var ndu: [max_degree + 1][max_degree + 1]f64 = undefined;
        var left: [max_degree + 1]f64 = undefined;
        var right: [max_degree + 1]f64 = undefined;
        ndu[0][0] = 1;
        for (1..p + 1) |j| {
            left[j] = t - b.u[k + 1 - j];
            right[j] = b.u[k + j] - t;
            var saved: f64 = 0;
            for (0..j) |r| {
                ndu[j][r] = right[r + 1] + left[j - r];
                const tmp = ndu[r][j - 1] / ndu[j][r];
                ndu[r][j] = saved + right[r + 1] * tmp;
                saved = left[j - r] * tmp;
            }
            ndu[j][j] = saved;
        }
        for (0..p + 1) |j| {
            out[0][j] = ndu[j][p];
            // dN_{k-p+j,p}/dt = p (N_{.,p-1}/(u[k+j]-u[k+j-p]) - N_{.+1,p-1}/(u[k+j+1]-u[k+j+1-p])).
            var d: f64 = 0;
            if (j >= 1) d += ndu[j - 1][p - 1] / ndu[p][j - 1];
            if (j <= p - 1) d -= ndu[j][p - 1] / ndu[p][j];
            out[1][j] = @as(f64, @floatFromInt(p)) * d;
        }
    }

    /// Parameters that split every non-empty span inside [a, b] into `seg` equal parts.
    fn params(bs: Basis, gpa: Allocator, a: f64, z: f64, seg: usize) (Error || Allocator.Error)![]f64 {
        if (seg == 0) return error.Segments;
        var out = std.ArrayList(f64).empty;
        errdefer out.deinit(gpa);
        try out.append(gpa, a);
        var k = bs.degree;
        while (k < bs.n) : (k += 1) {
            const s0 = @max(bs.u[k], a);
            const s1 = @min(bs.u[k + 1], z);
            if (!(s1 > s0)) continue;
            for (1..seg + 1) |i| {
                const t = if (i == seg) s1 else s0 + (s1 - s0) * @as(f64, @floatFromInt(i)) / @as(f64, @floatFromInt(seg));
                try out.append(gpa, t);
            }
        }
        return out.toOwnedSlice(gpa);
    }
};

/// Reads `vertices` into homogeneous (w·x, w·y, w·z, w) form and checks values.
/// `space` is 2 or 3. A 2D vertex gets z = 0.
fn homogeneous(gpa: Allocator, vertices: []const f64, count: usize, dim: usize, rational: bool, form: WeightForm) (Error || Allocator.Error)![][4]f64 {
    const space = if (rational) dim -% 1 else dim;
    if (space != 2 and space != 3) return error.VertexDim;
    if (vertices.len != count * dim) return error.VertexCount;
    const h = try gpa.alloc([4]f64, count);
    errdefer gpa.free(h);
    for (h, 0..) |*q, i| {
        const v = vertices[i * dim ..][0..dim];
        for (v) |c| if (!std.math.isFinite(c)) return error.VertexNonfinite;
        const w: f64 = if (rational) v[dim - 1] else 1;
        if (!std.math.isFinite(w)) return error.WeightNonfinite;
        if (!(w > 0)) return error.WeightNonpositive;
        const k: f64 = if (rational and form == .cartesian) w else 1;
        q.* = .{ v[0] * k, v[1] * k, if (space == 3) v[2] * k else 0, w };
        for (q.*) |c| if (!std.math.isFinite(c)) return error.VertexNonfinite;
    }
    return h;
}

/// The largest coordinate span of the Cartesian control points.
fn extent(h: []const [4]f64) f64 {
    var lo_p: V3 = @splat(std.math.inf(f64));
    var hi_p: V3 = @splat(-std.math.inf(f64));
    for (h) |q| for (0..3) |i| {
        lo_p[i] = @min(lo_p[i], q[i] / q[3]);
        hi_p[i] = @max(hi_p[i], q[i] / q[3]);
    };
    return @max(hi_p[0] - lo_p[0], @max(hi_p[1] - lo_p[1], hi_p[2] - lo_p[2]));
}

/// Relative tolerance for the closure checks: 1e-9 of the control net extent.
const closure_rel = 1e-9;

pub const CurveFields = struct {
    degree: usize,
    n_vertices: usize,
    vertex_dim: usize,
    rational: bool,
    periodic: bool = false,
    closed: bool = false,
    vertices: []const f64,
    knot_mult: []const u32,
    knots: []const f64,
    weights: WeightForm = .homogeneous,
};

pub const Curve = struct {
    basis: Basis,
    /// Homogeneous control points.
    h: [][4]f64,
    rational: bool,
    /// 2 for a parameter-space curve, 3 for a model-space curve.
    space: usize,

    pub fn init(gpa: Allocator, f: CurveFields) (Error || Allocator.Error)!Curve {
        var b = try Basis.init(gpa, f.degree, f.n_vertices, f.knots, f.knot_mult);
        errdefer b.deinit(gpa);
        var h = try homogeneous(gpa, f.vertices, f.n_vertices, f.vertex_dim, f.rational, f.weights);
        errdefer gpa.free(h);
        if (f.periodic and !b.clamped()) try b.clamp(gpa, &h, 1, true);
        const c = Curve{ .basis = b, .h = h, .rational = f.rational, .space = if (f.rational) f.vertex_dim - 1 else f.vertex_dim };
        const ext = extent(h);
        if (!std.math.isFinite(ext)) return error.VertexNonfinite;
        if (!(ext > 0)) return error.Degenerate;
        const gap = norm(sub(try c.eval(b.lo()), try c.eval(b.hi())));
        if (f.periodic) {
            if (!(gap <= closure_rel * ext)) return error.PeriodicNotClosed;
        } else if (f.closed != (gap <= closure_rel * ext)) return error.ClosedMismatch;
        return c;
    }

    pub fn deinit(c: Curve, gpa: Allocator) void {
        c.basis.deinit(gpa);
        gpa.free(c.h);
    }

    pub fn domain(c: Curve) [2]f64 {
        return .{ c.basis.lo(), c.basis.hi() };
    }

    /// The point at `t` in source coordinates.
    pub fn eval(c: Curve, t: f64) Error!V3 {
        const a = try c.evalH(t);
        if (!(a[3] > 0)) return error.ResultNonfinite;
        const p = V3{ a[0] / a[3], a[1] / a[3], a[2] / a[3] };
        if (!finite3(p)) return error.ResultNonfinite;
        return p;
    }

    /// The homogeneous point at `t`: the basis sum of `h`, before the division by the weight.
    pub fn evalH(c: Curve, t: f64) Error![4]f64 {
        try c.basis.check(t);
        const k = c.basis.span(t);
        var n: [2][max_degree + 1]f64 = undefined;
        c.basis.ders(k, t, &n);
        var a: [4]f64 = @splat(0);
        for (0..c.basis.degree + 1) |j| {
            const q = c.h[k - c.basis.degree + j];
            for (0..4) |i| a[i] += n[0][j] * q[i];
        }
        return a;
    }

    /// Curve points in document coordinates at the ends of `seg` equal parameter steps in
    /// every knot span. `t` receives the parameters when non-null. The caller frees both.
    pub fn polyline(c: Curve, gpa: Allocator, place: Place, seg: usize, t: ?*[]f64) (Error || Allocator.Error)![]V3 {
        const ts = try c.basis.params(gpa, c.basis.lo(), c.basis.hi(), seg);
        defer if (t == null) gpa.free(ts);
        errdefer if (t != null) gpa.free(ts);
        const pts = try gpa.alloc(V3, ts.len);
        errdefer gpa.free(pts);
        for (ts, pts) |s, *p| p.* = place.apply(try c.eval(s));
        if (t) |out| out.* = ts;
        return pts;
    }
};

pub const SurfaceFields = struct {
    u_degree: usize,
    v_degree: usize,
    n_u: usize,
    n_v: usize,
    vertex_dim: usize,
    rational: bool,
    u_periodic: bool = false,
    v_periodic: bool = false,
    u_closed: bool = false,
    v_closed: bool = false,
    vertices: []const f64,
    u_mult: []const u32,
    v_mult: []const u32,
    u_knots: []const f64,
    v_knots: []const f64,
    weights: WeightForm = .homogeneous,
    order: NetOrder = .v_fastest,
};

/// A parameter rectangle [u0, u1] x [v0, v1].
pub const Rect = struct { u0: f64, u1: f64, v0: f64, v1: f64 };

pub const Surface = struct {
    bu: Basis,
    bv: Basis,
    /// Homogeneous control points at i·n_v + j whatever the input order.
    h: [][4]f64,
    rational: bool,
    /// The u = u0 and u = u1 boundary curves coincide within `closure_rel` of the net extent.
    closed_u: bool = false,
    /// The v = v0 and v = v1 boundary curves coincide.
    closed_v: bool = false,

    pub fn init(gpa: Allocator, f: SurfaceFields) (Error || Allocator.Error)!Surface {
        var bu = try Basis.init(gpa, f.u_degree, f.n_u, f.u_knots, f.u_mult);
        errdefer bu.deinit(gpa);
        var bv = try Basis.init(gpa, f.v_degree, f.n_v, f.v_knots, f.v_mult);
        errdefer bv.deinit(gpa);
        if (f.rational and f.vertex_dim != 4 or !f.rational and f.vertex_dim != 3) return error.VertexDim;
        var raw = try homogeneous(gpa, f.vertices, f.n_u * f.n_v, f.vertex_dim, f.rational, f.weights);
        errdefer gpa.free(raw);
        if (f.order == .u_fastest) {
            const tmp = try gpa.alloc([4]f64, raw.len);
            defer gpa.free(tmp);
            for (0..f.n_u) |i| for (0..f.n_v) |j| {
                tmp[i * f.n_v + j] = raw[j * f.n_u + i];
            };
            @memcpy(raw, tmp);
        }
        if (f.u_periodic and !bu.clamped()) try bu.clamp(gpa, &raw, bv.n, true);
        if (f.v_periodic and !bv.clamped()) try bv.clamp(gpa, &raw, bu.n, false);
        var s = Surface{ .bu = bu, .bv = bv, .h = raw, .rational = f.rational };
        const ext = extent(raw);
        if (!std.math.isFinite(ext)) return error.VertexNonfinite;
        if (!(ext > 0)) return error.Degenerate;
        const r = s.domain();
        // Largest distance between matching points of the two opposite boundary curves,
        // sampled at every knot and span midpoint.
        const gu = try s.seamGap(true, r);
        const gv = try s.seamGap(false, r);
        const tol = closure_rel * ext;
        // Two opposite sides that are each one point, as on a horn torus whose profile runs
        // from the axis point and back, are two poles, not a seam.
        const cu = gu <= tol and !(try s.sideSpan(true, r.u0) <= tol and try s.sideSpan(true, r.u1) <= tol);
        const cv = gv <= tol and !(try s.sideSpan(false, r.v0) <= tol and try s.sideSpan(false, r.v1) <= tol);
        if (f.u_periodic) {
            if (!(gu <= tol)) return error.PeriodicNotClosed;
        } else if (f.u_closed != cu) return error.ClosedMismatch;
        if (f.v_periodic) {
            if (!(gv <= tol)) return error.PeriodicNotClosed;
        } else if (f.v_closed != cv) return error.ClosedMismatch;
        s.closed_u = cu;
        s.closed_v = cv;
        return s;
    }

    pub fn deinit(s: Surface, gpa: Allocator) void {
        s.bu.deinit(gpa);
        s.bv.deinit(gpa);
        gpa.free(s.h);
    }

    pub fn domain(s: Surface) Rect {
        return .{ .u0 = s.bu.lo(), .u1 = s.bu.hi(), .v0 = s.bv.lo(), .v1 = s.bv.hi() };
    }

    /// The homogeneous control points of the curve S(t, ·) when `at_u`, else S(·, t), into
    /// `out`. The curve has the knots of the other direction, whose control point count is
    /// `out.len`.
    pub fn isoNet(s: Surface, at_u: bool, t: f64, out: [][4]f64) Error!void {
        const b = if (at_u) s.bu else s.bv;
        std.debug.assert(out.len == (if (at_u) s.bv.n else s.bu.n));
        const r = try b.row(t);
        for (out, 0..) |*q, o| {
            q.* = .{ 0, 0, 0, 0 };
            for (0..b.degree + 1) |i| {
                const k = r.k - b.degree + i;
                const h = if (at_u) s.h[k * s.bv.n + o] else s.h[o * s.bv.n + k];
                for (0..4) |c| q[c] += r.n[0][i] * h[c];
            }
        }
    }

    /// The largest distance from its start of the side curve at `at`: the curve at u = `at`
    /// when `along_u`, else at v = `at`, sampled as `seamGap` samples it. 0 on a pole.
    fn sideSpan(s: Surface, along_u: bool, at: f64) Error!f64 {
        const b = if (along_u) s.bv else s.bu;
        const p0 = if (along_u) try s.eval(at, b.u[b.degree]) else try s.eval(b.u[b.degree], at);
        var g: f64 = 0;
        var k = b.degree;
        while (k < b.n) : (k += 1) {
            if (!(b.u[k + 1] > b.u[k])) continue;
            for ([_]f64{ b.u[k], (b.u[k] + b.u[k + 1]) / 2, b.u[k + 1] }) |t| {
                const q = if (along_u) try s.eval(at, t) else try s.eval(t, at);
                g = @max(g, norm(sub(q, p0)));
            }
        }
        return g;
    }

    fn seamGap(s: Surface, along_u: bool, r: Rect) Error!f64 {
        const b = if (along_u) s.bv else s.bu;
        var g: f64 = 0;
        var k = b.degree;
        while (k < b.n) : (k += 1) {
            if (!(b.u[k + 1] > b.u[k])) continue;
            for ([_]f64{ b.u[k], (b.u[k] + b.u[k + 1]) / 2, b.u[k + 1] }) |t| {
                const d = if (along_u)
                    norm(sub(try s.eval(r.u0, t), try s.eval(r.u1, t)))
                else
                    norm(sub(try s.eval(t, r.v0), try s.eval(t, r.v1)));
                g = @max(g, d);
            }
        }
        return g;
    }

    /// The point at (u, v) in source coordinates.
    pub fn eval(s: Surface, u: f64, v: f64) Error!V3 {
        return (try s.derivs(u, v))[0];
    }

    /// The point, d/du and d/dv at (u, v) in source coordinates.
    pub fn derivs(s: Surface, u: f64, v: f64) Error![3]V3 {
        const ru = try s.bu.row(u);
        const rv = try s.bv.row(v);
        return s.derivsAt(&ru, &rv);
    }

    fn derivsAt(s: Surface, ru: *const Basis.Row, rv: *const Basis.Row) Error![3]V3 {
        const ku = ru.k;
        const kv = rv.k;
        const nu = &ru.n;
        const nv = &rv.n;
        const F4 = @Vector(4, f64);
        var a: F4 = @splat(0);
        var au: F4 = @splat(0);
        var av: F4 = @splat(0);
        const nvv = s.bv.n;
        for (0..s.bu.degree + 1) |i| {
            const row = (ku - s.bu.degree + i) * nvv + kv - s.bv.degree;
            for (0..s.bv.degree + 1) |j| {
                const q: F4 = s.h[row + j];
                a += @as(F4, @splat(nu[0][i] * nv[0][j])) * q;
                au += @as(F4, @splat(nu[1][i] * nv[0][j])) * q;
                av += @as(F4, @splat(nu[0][i] * nv[1][j])) * q;
            }
        }
        if (!(a[3] > 0)) return error.ResultNonfinite;
        const p = V3{ a[0] / a[3], a[1] / a[3], a[2] / a[3] };
        const pu = scl(sub(.{ au[0], au[1], au[2] }, scl(p, au[3])), 1 / a[3]);
        const pv = scl(sub(.{ av[0], av[1], av[2] }, scl(p, av[3])), 1 / a[3]);
        if (!finite3(p) or !finite3(pu) or !finite3(pv)) return error.ResultNonfinite;
        return .{ p, pu, pv };
    }

    /// The 9x9 samples of knot cell (`ki`, `kj`) at eighths of each span, in document
    /// coordinates. A sample nearer to `p` than `best` replaces `best`, `bu` and `bv`.
    fn cellSamples(s: Surface, place: Place, ki: usize, kj: usize, p: V3, best: *f64, bu: *f64, bv: *f64) Error!void {
        // u0 + (u1 - u0) can round past u1, which may be the end of the domain.
        for (0..9) |a| for (0..9) |b| {
            const u = @min(s.bu.u[ki + 1], s.bu.u[ki] + (s.bu.u[ki + 1] - s.bu.u[ki]) * @as(f64, @floatFromInt(a)) / 8);
            const v = @min(s.bv.u[kj + 1], s.bv.u[kj] + (s.bv.u[kj + 1] - s.bv.u[kj]) * @as(f64, @floatFromInt(b)) / 8);
            const d = norm(sub(place.apply(try s.eval(u, v)), p));
            if (d < best.*) {
                best.* = d;
                bu.* = u;
                bv.* = v;
            }
        };
    }

    /// A lower bound of the document distance from `p` to knot cell (`ki`, `kj`): the distance
    /// to the box of the cell's control points, less a rounding margin. The cell lies in the
    /// convex hull of these points when every weight is positive. Null otherwise.
    fn cellBound(s: Surface, place: Place, ki: usize, kj: usize, p: V3) ?f64 {
        var lo: V3 = @splat(std.math.inf(f64));
        var hi: V3 = @splat(-std.math.inf(f64));
        for (ki - s.bu.degree..ki + 1) |i| for (kj - s.bv.degree..kj + 1) |j| {
            const h = s.h[i * s.bv.n + j];
            if (!(h[3] > 0)) return null;
            const q = place.apply(.{ h[0] / h[3], h[1] / h[3], h[2] / h[3] });
            for (0..3) |c| {
                lo[c] = @min(lo[c], q[c]);
                hi[c] = @max(hi[c], q[c]);
            }
        };
        var gap: V3 = undefined;
        var mag: f64 = 0;
        for (0..3) |c| {
            gap[c] = @max(0, @max(lo[c] - p[c], p[c] - hi[c]));
            mag = @max(mag, @max(@abs(lo[c]), @max(@abs(hi[c]), @abs(p[c]))));
        }
        const d = norm(gap);
        if (!std.math.isFinite(d) or !std.math.isFinite(mag)) return null;
        return d - 1e-9 * (mag + d);
    }

    /// Whether the surface is degree 1x1 and non-rational. Each knot cell of such a surface
    /// is a bilinear patch.
    pub fn bilinear(s: Surface) bool {
        return s.bu.degree == 1 and s.bv.degree == 1 and !s.rational;
    }

    fn checkRect(s: Surface, r: Rect) Error!void {
        for ([_]f64{ r.u0, r.u1, r.v0, r.v1 }) |t| if (!std.math.isFinite(t)) return error.ParameterNonfinite;
        const d = s.domain();
        if (r.u0 < d.u0 or r.u1 > d.u1 or r.v0 < d.v0 or r.v1 > d.v1) return error.OutsideDomain;
        if (!(r.u1 > r.u0) or !(r.v1 > r.v0)) return error.EmptyDomain;
    }

    /// Surface samples in document coordinates on the grid that splits each knot span
    /// inside `r` into `su` by `sv` equal parts.
    pub fn grid(s: Surface, gpa: Allocator, place: Place, r: Rect, su: usize, sv: usize, max_points: usize) (Error || Allocator.Error)!Grid {
        try s.checkRect(r);
        const us = try s.bu.params(gpa, r.u0, r.u1, su);
        errdefer gpa.free(us);
        const vs = try s.bv.params(gpa, r.v0, r.v1, sv);
        errdefer gpa.free(vs);
        const count = std.math.mul(usize, us.len, vs.len) catch return error.TooManyPoints;
        if (count > max_points) return error.TooManyPoints;
        const pts = try gpa.alloc(V3, count);
        errdefer gpa.free(pts);
        for (us, 0..) |u, i| {
            const ru = try s.bu.row(u);
            for (vs, 0..) |v, j| {
                const rv = try s.bv.row(v);
                const p = place.apply((try s.derivsAt(&ru, &rv))[0]);
                if (!finite3(p)) return error.ResultNonfinite;
                pts[i * vs.len + j] = p;
            }
        }
        return .{ .us = us, .vs = vs, .pts = pts };
    }

    /// Triangles over `r` in document coordinates.
    ///
    /// A bilinear surface gets the grid split from its proved bound and `Bound.exact`.
    /// Any other surface starts with one part per knot span. While the sampled deviation
    /// exceeds `opts.tol`, the split doubles in each direction whose grid edge midpoints sag
    /// more than `opts.tol / 4`, or in both directions when neither does. The result has
    /// `Bound.sampled` and `Mesh.proved` from `Curvature.grid`. The refinement stops when the
    /// sampled figure is at most `stop_share` of `opts.tol`. `error.ToleranceNotReached`
    /// means the next grid exceeds `opts.max_points`; with `opts.best_effort` the last grid
    /// within `opts.max_points` is returned instead, its sampled deviation above `opts.tol`.
    pub fn mesh(s: Surface, gpa: Allocator, place: Place, r: Rect, opts: MeshOptions) (Error || Allocator.Error)!Mesh {
        try s.checkRect(r);
        if (!(opts.tol > 0) or !std.math.isFinite(opts.tol)) return error.Segments;
        if (s.bilinear()) {
            // Each grid cell of a bilinear knot cell is a bilinear patch with twist
            // D / (seg·seg), where D = P00 - P10 - P01 + P11 of the knot cell in document
            // units. Its two triangles differ from it by at most |D| / (4·seg·seg).
            const worst = s.worstTwist(place);
            const seg = try segments(worst / (4 * opts.tol));
            const g = try s.grid(gpa, place, r, seg, seg, opts.max_points);
            defer g.deinit(gpa);
            const fl = @as(f64, @floatFromInt(seg));
            var m = try gridMesh(gpa, g, .{ seg, seg }, opts.flip, worst / (4 * fl * fl), .exact);
            m.proved = m.deviation;
            return m;
        }
        const curv = try Curvature.init(gpa, s, place);
        defer curv.deinit(gpa);
        var su: usize = 1;
        var sv: usize = 1;
        while (true) {
            const g = try s.grid(gpa, place, r, su, sv, opts.max_points);
            defer g.deinit(gpa);
            const dev = try s.sampledDeviation(place, g);
            if (dev <= stop_share * opts.tol) {
                var m = try gridMesh(gpa, g, .{ su, sv }, opts.flip, dev, .sampled);
                m.proved = curv.grid(g);
                return m;
            }
            const sag = try s.edgeSag(place, g);
            var du = sag[0] > opts.tol / 4;
            var dv = sag[1] > opts.tol / 4;
            if (!du and !dv) {
                du = true;
                dv = true;
            }
            const nu = if (du) (g.us.len - 1) * 2 + 1 else g.us.len;
            const nv = if (dv) (g.vs.len - 1) * 2 + 1 else g.vs.len;
            const next = std.math.mul(usize, nu, nv) catch std.math.maxInt(usize);
            if (next > opts.max_points) {
                if (!opts.best_effort) return error.ToleranceNotReached;
                var m = try gridMesh(gpa, g, .{ su, sv }, opts.flip, dev, .sampled);
                m.proved = curv.grid(g);
                return m;
            }
            if (du) su *= 2;
            if (dv) sv *= 2;
        }
    }

    /// Triangles over a face domain from `rectTrim`, `bandTrim`, `planeTrim` or
    /// `faceDomain`. `place` must be the placement that built `d`.
    ///
    /// A rectangle or band domain meshes `d.rect` with `mesh`. A plane-cut domain meshes
    /// the part of the knot cell on the kept side of the cut. Its grid split starts at
    /// ceil(sqrt(|D| / tol)) and doubles until the cut boundary sags at most `opts.tol`.
    /// Each clipped grid cell is cut along the straight chord between its two boundary
    /// roots. The result has `Bound.sampled`. Its deviation is the larger of |D| / seg²,
    /// which bounds every triangle inside a grid cell, and the largest sampled distance from
    /// the cut curve to the chords.
    pub fn meshDomain(s: Surface, gpa: Allocator, place: Place, d: Domain, opts: MeshOptions) (Error || Allocator.Error)!Mesh {
        var m = try switch (d.kind) {
            .rectangle, .band => s.mesh(gpa, place, d.rect, opts),
            .plane_cut => s.cutMesh(gpa, place, d, opts),
            .loops => trim.meshLoops(s, gpa, place, d, opts),
        };
        m.max_dist = d.max_dist;
        return m;
    }

    /// Whether the surface is one bilinear knot cell: degree 1x1, non-rational, 2x2 net.
    pub fn singleCell(s: Surface) bool {
        return s.bilinear() and s.bu.n == 2 and s.bv.n == 2;
    }

    fn worstTwist(s: Surface, place: Place) f64 {
        var worst: f64 = 0;
        var i = s.bu.degree;
        while (i < s.bu.n) : (i += 1) {
            var j = s.bv.degree;
            while (j < s.bv.n) : (j += 1) worst = @max(worst, norm(s.twist(place, i, j)));
        }
        return worst;
    }

    /// The largest distance between the surface and the chord midpoint over all grid edges
    /// along u, then along v.
    fn edgeSag(s: Surface, place: Place, g: Grid) Error![2]f64 {
        var e: [2]f64 = .{ 0, 0 };
        const nv = g.vs.len;
        for (0..g.us.len) |i| {
            const ru = try s.bu.row(g.us[i]);
            const ru_mid = if (i + 1 < g.us.len) try s.bu.row((g.us[i] + g.us[i + 1]) / 2) else undefined;
            for (0..nv) |j| {
                if (i + 1 < g.us.len) {
                    const rv = try s.bv.row(g.vs[j]);
                    const p = place.apply((try s.derivsAt(&ru_mid, &rv))[0]);
                    e[0] = @max(e[0], norm(sub(p, scl(add(g.pts[i * nv + j], g.pts[(i + 1) * nv + j]), 0.5))));
                }
                if (j + 1 < nv) {
                    const rv = try s.bv.row((g.vs[j] + g.vs[j + 1]) / 2);
                    const p = place.apply((try s.derivsAt(&ru, &rv))[0]);
                    e[1] = @max(e[1], norm(sub(p, scl(add(g.pts[i * nv + j], g.pts[i * nv + j + 1]), 0.5))));
                }
            }
        }
        if (!std.math.isFinite(e[0]) or !std.math.isFinite(e[1])) return error.ResultNonfinite;
        return e;
    }

    fn cutMesh(s: Surface, gpa: Allocator, place: Place, d: Domain, opts: MeshOptions) (Error || Allocator.Error)!Mesh {
        const cut = d.cut orelse return error.TrimNotPlaneCut;
        if (!s.singleCell()) return error.TrimCutSurface;
        if (!std.meta.eql(d.rect, s.domain())) return error.TrimNotPlaneCut;
        if (!(opts.tol > 0) or !std.math.isFinite(opts.tol)) return error.Segments;
        const worst = norm(s.twist(place, 1, 1));
        var seg = try segments(worst / opts.tol);
        while (true) {
            const g = try s.grid(gpa, place, d.rect, seg, seg, opts.max_points);
            defer g.deinit(gpa);
            var b = try CutBuild.init(gpa, s, place, g, cut, opts.flip);
            defer b.deinit();
            const fl = @as(f64, @floatFromInt(seg));
            if (try b.run()) {
                const dev = @max(worst / (fl * fl), b.sag);
                if (dev <= opts.tol) return b.finish(.{ seg, seg }, dev);
            }
            const n = (seg * 2 + 1);
            const next = std.math.mul(usize, n, n) catch return error.ToleranceNotReached;
            if (next > opts.max_points) return error.ToleranceNotReached;
            seg *= 2;
        }
    }

    /// P00 - P10 - P01 + P11 of knot cell (i, j) in document units. Only meaningful for a
    /// bilinear surface, where the cell's control points are i-1..i by j-1..j.
    fn twist(s: Surface, place: Place, i: usize, j: usize) V3 {
        const nv = s.bv.n;
        const c = struct {
            fn at(h: [][4]f64, k: usize) V3 {
                return .{ h[k][0], h[k][1], h[k][2] };
            }
        };
        const d = add(sub(sub(c.at(s.h, (i - 1) * nv + j - 1), c.at(s.h, i * nv + j - 1)), c.at(s.h, (i - 1) * nv + j)), c.at(s.h, i * nv + j));
        return scl(d, place.scale);
    }

    /// The largest distance between the surface and the triangle interpolant at the 7x7
    /// interior parameters k/8 of every grid cell. They take in the half-lines of the cell and
    /// the midpoint of its diagonal, where the sag of a chord along u, along v or across the
    /// diagonal peaks.
    fn sampledDeviation(s: Surface, place: Place, g: Grid) Error!f64 {
        var dev: f64 = 0;
        const nv = g.vs.len;
        const at = [_]f64{ 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875 };
        for (0..g.us.len - 1) |i| {
            var ru: [at.len]Basis.Row = undefined;
            for (at, &ru) |a, *r| r.* = try s.bu.row(g.us[i] + (g.us[i + 1] - g.us[i]) * a);
            for (0..nv - 1) |j| {
                var rv: [at.len]Basis.Row = undefined;
                for (at, &rv) |b, *r| r.* = try s.bv.row(g.vs[j] + (g.vs[j + 1] - g.vs[j]) * b);
                const p00 = g.pts[i * nv + j];
                const p10 = g.pts[(i + 1) * nv + j];
                const p01 = g.pts[i * nv + j + 1];
                const p11 = g.pts[(i + 1) * nv + j + 1];
                for (at, &ru) |a, *rua| for (at, &rv) |b, *rvb| {
                    const p = place.apply((try s.derivsAt(rua, rvb))[0]);
                    // Triangles (p00, p10, p11) for a >= b and (p00, p11, p01) for a < b.
                    const l = if (a >= b)
                        add(add(p00, scl(sub(p10, p00), a)), scl(sub(p11, p10), b))
                    else
                        add(add(p00, scl(sub(p01, p00), b)), scl(sub(p11, p01), a));
                    dev = @max(dev, norm(sub(p, l)));
                };
            }
        }
        if (!std.math.isFinite(dev)) return error.ResultNonfinite;
        return dev;
    }
};

/// Surface samples. `pts[i·vs.len + j]` is the point at (us[i], vs[j]).
pub const Grid = struct {
    us: []f64,
    vs: []f64,
    pts: []V3,

    pub fn deinit(g: Grid, gpa: Allocator) void {
        gpa.free(g.us);
        gpa.free(g.vs);
        gpa.free(g.pts);
    }
};

pub const MeshOptions = struct {
    /// Largest allowed deviation in document units.
    tol: f64,
    /// Reverse every triangle. The default winding has normal du x dv.
    flip: bool = false,
    max_points: usize = 1 << 20,
    /// When the next grid of `Surface.mesh` would pass `max_points`, return the current grid,
    /// whose `deviation` is then above `tol`, instead of `error.ToleranceNotReached`.
    best_effort: bool = false,
};

pub const Bound = enum {
    /// A proved upper bound on the distance from every surface point in the rectangle to
    /// the triangles. Only degree 1x1 non-rational surfaces get it.
    exact,
    /// The largest difference at sample parameters of each grid cell or triangle: 49 per
    /// grid cell in `Surface.mesh`, 7 per triangle in `bspline_trim.meshLoops`, the edge
    /// and diagonal midpoints among them. Points between the samples can deviate more on
    /// curved surfaces, so the refinement stops at `stop_share` of the tolerance, a margin
    /// that dense sampling checks.
    /// `Mesh.proved` gives the bound.
    sampled,
};

/// Triangles in document coordinates. `tris` index `pts`. `uv[k]` holds the surface
/// parameters of `pts[k]`. Triangles with zero area are left out and counted in `dropped`.
pub const Mesh = struct {
    pts: []V3,
    uv: [][2]f64,
    tris: [][3]u32,
    /// The grid parts per knot span in u and v.
    seg: [2]usize,
    deviation: f64,
    bound: Bound,
    dropped: usize,
    /// An upper bound in document units on the distance from S(x) to the triangle point at
    /// the same parameter x, for every x in every triangle, from `Curvature`. Null when no
    /// bound exists. It excludes `max_dist` and the gap between a trim curve and its chords.
    proved: ?f64 = null,
    /// `Domain.max_dist` of the domain that `Surface.meshDomain` meshed. 0 for `Surface.mesh`.
    max_dist: f64 = 0,

    pub fn deinit(m: Mesh, gpa: Allocator) void {
        gpa.free(m.pts);
        gpa.free(m.uv);
        gpa.free(m.tris);
    }
};

/// Bounds on the second derivatives of a surface per knot span pair, and the triangle
/// interpolation bound they give.
///
/// Triangle bound. Let L be the linear interpolant of S on a parameter triangle with
/// vertices x_i, and x = Σ λ_i x_i. Taylor expansion of S(x_i) about x gives
/// |S(x) - L(x)| <= ½ Σ λ_i |D²S[x_i - x, x_i - x]|. With |S_uu| <= Muu, |S_uv| <= Muv and
/// |S_vv| <= Mvv, |D²S[d, d]| <= α·du² + β·dv² for α = Muu + Muv and β = Mvv + Muv. In the
/// coordinates (√α·u, √β·v) the sum is at most R², where R is the radius of the smallest
/// circle around the three vertices. The bound is R² / 2. The remainder needs S to be C1 on
/// the triangle, so a triangle that crosses a knot of multiplicity at least the degree gets
/// no bound.
///
/// Span bounds. On span (ku, kv) the surface is w·S = P over the (p+1)(q+1) local
/// homogeneous control points. The derivative control nets of P - w·c and of w, with c the
/// centroid of the local Cartesian points, bound the derivatives of the numerator and of w
/// by the convex hull property. D is the largest distance from c to a local Cartesian
/// point and w_min the smallest local weight. Then |S - c| <= D, w >= w_min and
/// - |S_u| <= G_u = (|Pc_u| + |w_u|·D) / w_min
/// - |S_uu| <= (|Pc_uu| + 2|w_u|·G_u + |w_uu|·D) / w_min
/// - |S_uv| <= (|Pc_uv| + |w_u|·G_v + |w_v|·G_u + |w_uv|·D) / w_min
/// A non-rational surface has w = 1, so the weight terms are 0.
pub const Curvature = struct {
    bu: Basis,
    bv: Basis,
    /// Muu, Muv, Mvv in document units at ku·n_v + kv. Empty spans hold zeros.
    m: [][3]f64,

    pub fn init(gpa: Allocator, s: Surface, place: Place) (Error || Allocator.Error)!Curvature {
        const m = try gpa.alloc([3]f64, s.bu.n * s.bv.n);
        errdefer gpa.free(m);
        @memset(m, .{ 0, 0, 0 });
        var ku = s.bu.degree;
        while (ku < s.bu.n) : (ku += 1) {
            if (!(s.bu.u[ku + 1] > s.bu.u[ku])) continue;
            var kv = s.bv.degree;
            while (kv < s.bv.n) : (kv += 1) {
                if (!(s.bv.u[kv + 1] > s.bv.u[kv])) continue;
                const b = spanBound(s, ku, kv);
                for (b) |x| if (!std.math.isFinite(x)) return error.ResultNonfinite;
                m[ku * s.bv.n + kv] = .{ b[0] * place.scale, b[1] * place.scale, b[2] * place.scale };
            }
        }
        return .{ .bu = s.bu, .bv = s.bv, .m = m };
    }

    pub fn deinit(c: Curvature, gpa: Allocator) void {
        gpa.free(c.m);
    }

    /// The span range [k0, k1] that holds [lo, hi], and whether the surface is C1 across
    /// every knot inside it.
    fn spans(b: Basis, lo: f64, hi: f64) struct { k0: usize, k1: usize, c1: bool } {
        const k0 = b.span(lo);
        var k1 = b.span(hi);
        // A triangle that ends on a knot belongs to the span below it.
        while (k1 > k0 and hi == b.u[k1]) {
            k1 -= 1;
            while (k1 > k0 and !(b.u[k1 + 1] > b.u[k1])) k1 -= 1;
        }
        var c1 = true;
        var k = k0 + 1;
        while (k <= k1) : (k += 1) {
            if (!(b.u[k] > b.u[k - 1])) continue;
            var mult: usize = 1;
            while (k + mult < b.u.len and b.u[k + mult] == b.u[k]) mult += 1;
            if (mult >= b.degree) c1 = false;
        }
        return .{ .k0 = k0, .k1 = k1, .c1 = c1 };
    }

    /// The bound for one parameter triangle in (u, v), or null when a triangle crosses a
    /// knot line where the surface is only C0.
    pub fn triangle(c: Curvature, t: [3][2]f64) ?f64 {
        const su = spans(c.bu, @min(t[0][0], @min(t[1][0], t[2][0])), @max(t[0][0], @max(t[1][0], t[2][0])));
        const sv = spans(c.bv, @min(t[0][1], @min(t[1][1], t[2][1])), @max(t[0][1], @max(t[1][1], t[2][1])));
        if (!su.c1 or !sv.c1) return null;
        var mm: [3]f64 = .{ 0, 0, 0 };
        for (su.k0..su.k1 + 1) |ku| for (sv.k0..sv.k1 + 1) |kv| {
            const x = c.m[ku * c.bv.n + kv];
            for (0..3) |i| mm[i] = @max(mm[i], x[i]);
        };
        const sa = @sqrt(mm[0] + mm[1]);
        const sb = @sqrt(mm[2] + mm[1]);
        var p: [3][2]f64 = undefined;
        for (t, &p) |q, *r| r.* = .{ q[0] * sa, q[1] * sb };
        return enclosing2(p) / 2;
    }

    /// The largest triangle bound of the two triangles per cell of `g`.
    pub fn grid(c: Curvature, g: Grid) ?f64 {
        var worst: f64 = 0;
        for (0..g.us.len - 1) |i| for (0..g.vs.len - 1) |j| {
            const p00 = [2]f64{ g.us[i], g.vs[j] };
            const p10 = [2]f64{ g.us[i + 1], g.vs[j] };
            const p11 = [2]f64{ g.us[i + 1], g.vs[j + 1] };
            const p01 = [2]f64{ g.us[i], g.vs[j + 1] };
            worst = @max(worst, c.triangle(.{ p00, p10, p11 }) orelse return null);
            worst = @max(worst, c.triangle(.{ p00, p11, p01 }) orelse return null);
        };
        return worst;
    }
};

/// The squared radius of the smallest circle around three points.
fn enclosing2(p: [3][2]f64) f64 {
    var l2: [3]f64 = undefined;
    for (0..3) |i| {
        const a = p[(i + 1) % 3];
        const b = p[(i + 2) % 3];
        l2[i] = (a[0] - b[0]) * (a[0] - b[0]) + (a[1] - b[1]) * (a[1] - b[1]);
    }
    const longest = @max(l2[0], @max(l2[1], l2[2]));
    // An obtuse or right triangle: the longest side is the diameter.
    if (2 * longest >= l2[0] + l2[1] + l2[2]) return longest / 4;
    const den = 2 * (l2[0] * l2[1] + l2[1] * l2[2] + l2[2] * l2[0]) - (l2[0] * l2[0] + l2[1] * l2[1] + l2[2] * l2[2]);
    if (!(den > 0)) return longest / 4;
    return @max(longest / 4, l2[0] * l2[1] * l2[2] / den);
}

/// Muu, Muv, Mvv in source units on span (ku, kv). See `Curvature`.
fn spanBound(s: Surface, ku: usize, kv: usize) [3]f64 {
    const p = s.bu.degree;
    const q = s.bv.degree;
    const n1 = max_degree + 1;
    // Local net: xyz of P - w·c and w.
    var a: [n1][n1][4]f64 = undefined;
    var c: V3 = .{ 0, 0, 0 };
    var w_min = std.math.inf(f64);
    for (0..p + 1) |i| for (0..q + 1) |j| {
        const h = s.h[(ku - p + i) * s.bv.n + kv - q + j];
        c = add(c, scl(.{ h[0], h[1], h[2] }, 1 / h[3]));
        w_min = @min(w_min, h[3]);
    };
    c = scl(c, 1 / @as(f64, @floatFromInt((p + 1) * (q + 1))));
    var dd: f64 = 0;
    for (0..p + 1) |i| for (0..q + 1) |j| {
        const h = s.h[(ku - p + i) * s.bv.n + kv - q + j];
        dd = @max(dd, norm(sub(scl(.{ h[0], h[1], h[2] }, 1 / h[3]), c)));
        a[i][j] = .{ h[0] - h[3] * c[0], h[1] - h[3] * c[1], h[2] - h[3] * c[2], h[3] };
    };
    const U = s.bu.u;
    const Vk = s.bv.u;
    // First derivative nets: du has p x (q+1) points, dv has (p+1) x q.
    var du: [n1][n1][4]f64 = undefined;
    var dv: [n1][n1][4]f64 = undefined;
    for (0..p) |i| for (0..q + 1) |j| {
        const g = ku - p + i;
        du[i][j] = diff4(a[i + 1][j], a[i][j], @as(f64, @floatFromInt(p)) / (U[g + p + 1] - U[g + 1]));
    };
    for (0..p + 1) |i| for (0..q) |j| {
        const g = kv - q + j;
        dv[i][j] = diff4(a[i][j + 1], a[i][j], @as(f64, @floatFromInt(q)) / (Vk[g + q + 1] - Vk[g + 1]));
    };
    var huu: [2]f64 = .{ 0, 0 };
    var huv: [2]f64 = .{ 0, 0 };
    var hvv: [2]f64 = .{ 0, 0 };
    const hu = netMax(du[0..p], q + 1);
    const hv = netMax(dv[0 .. p + 1], q);
    if (p >= 2) for (0..p - 1) |i| for (0..q + 1) |j| {
        const g = ku - p + i;
        acc(&huu, diff4(du[i + 1][j], du[i][j], @as(f64, @floatFromInt(p - 1)) / (U[g + p + 1] - U[g + 2])));
    };
    if (q >= 2) for (0..p + 1) |i| for (0..q - 1) |j| {
        const g = kv - q + j;
        acc(&hvv, diff4(dv[i][j + 1], dv[i][j], @as(f64, @floatFromInt(q - 1)) / (Vk[g + q + 1] - Vk[g + 2])));
    };
    for (0..p) |i| for (0..q) |j| {
        const g = kv - q + j;
        acc(&huv, diff4(du[i][j + 1], du[i][j], @as(f64, @floatFromInt(q)) / (Vk[g + q + 1] - Vk[g + 1])));
    };
    const gu = (hu[0] + hu[1] * dd) / w_min;
    const gv = (hv[0] + hv[1] * dd) / w_min;
    return .{
        (huu[0] + 2 * hu[1] * gu + huu[1] * dd) / w_min,
        (huv[0] + hu[1] * gv + hv[1] * gu + huv[1] * dd) / w_min,
        (hvv[0] + 2 * hv[1] * gv + hvv[1] * dd) / w_min,
    };
}

fn diff4(x: [4]f64, y: [4]f64, k: f64) [4]f64 {
    return .{ (x[0] - y[0]) * k, (x[1] - y[1]) * k, (x[2] - y[2]) * k, (x[3] - y[3]) * k };
}

/// Grows the largest xyz norm and the largest |w| of a net point.
fn acc(m: *[2]f64, x: [4]f64) void {
    m[0] = @max(m[0], norm(.{ x[0], x[1], x[2] }));
    m[1] = @max(m[1], @abs(x[3]));
}

fn netMax(rows: []const [max_degree + 1][4]f64, cols: usize) [2]f64 {
    var m: [2]f64 = .{ 0, 0 };
    for (rows) |r| for (r[0..cols]) |x| acc(&m, x);
    return m;
}

/// The share of the tolerance at which the sampled refinement of `Surface.mesh` and
/// `bspline_trim.meshLoops` stops. The samples include the points where the sag of a chord
/// peaks, but a peak can still fall between them, so the stop keeps a margin below the
/// tolerance. 0.97 is a chosen margin, not a derived bound: it is checked by sampling every
/// triangle densely against the surface on the corpus, where no face lies past its tolerance.
pub const stop_share = 0.97;

/// The grid split per span for a bound of the form x / seg².
fn segments(x: f64) Error!usize {
    const need = @sqrt(x);
    if (!std.math.isFinite(need) or need > 1e6) return error.TooManyPoints;
    return @max(1, @as(usize, @intFromFloat(@ceil(need))));
}

/// Two triangles per grid cell, (00, 10, 11) and (00, 11, 01). The caller keeps `g`.
fn gridMesh(gpa: Allocator, g: Grid, seg: [2]usize, flip: bool, dev: f64, bound: Bound) (Error || Allocator.Error)!Mesh {
    const nv = g.vs.len;
    if (g.pts.len > std.math.maxInt(u32)) return error.TooManyPoints;
    const pts = try gpa.dupe(V3, g.pts);
    errdefer gpa.free(pts);
    const uv = try gpa.alloc([2]f64, g.pts.len);
    errdefer gpa.free(uv);
    for (g.us, 0..) |u, i| for (g.vs, 0..) |v, j| {
        uv[i * nv + j] = .{ u, v };
    };
    var tris = std.ArrayList([3]u32).empty;
    errdefer tris.deinit(gpa);
    var dropped: usize = 0;
    for (0..g.us.len - 1) |i| for (0..nv - 1) |j| {
        const a: u32 = @intCast(i * nv + j);
        const b: u32 = @intCast((i + 1) * nv + j);
        const c: u32 = @intCast((i + 1) * nv + j + 1);
        const d: u32 = @intCast(i * nv + j + 1);
        for ([_][3]u32{ .{ a, b, c }, .{ a, c, d } }) |t| {
            if (zeroArea(pts, t)) {
                dropped += 1;
                continue;
            }
            try tris.append(gpa, if (flip) .{ t[0], t[2], t[1] } else t);
        }
    };
    return .{ .pts = pts, .uv = uv, .tris = try tris.toOwnedSlice(gpa), .seg = seg, .deviation = dev, .bound = bound, .dropped = dropped };
}

fn zeroArea(pts: []const V3, t: [3]u32) bool {
    return norm(cross(sub(pts[t[1]], pts[t[0]]), sub(pts[t[2]], pts[t[0]]))) == 0;
}

/// Clips a grid over one bilinear knot cell to the kept side of a plane cut.
///
/// The cut function is the bilinear interpolant of `cut.corner`: f(x, y) = a + b·x + c·y +
/// e·x·y in cell coordinates x, y in [0, 1]. On a bilinear cell the plane distance of the
/// surface point is exactly this function, apart from the corner values that `planeTrim`
/// set to 0. Grid points with keep·f >= 0 are kept. A grid edge whose ends have opposite
/// strict signs gets one root vertex, shared by both cells on the edge.
const CutBuild = struct {
    gpa: Allocator,
    s: Surface,
    place: Place,
    g: Grid,
    cut: Cut,
    flip: bool,
    /// keep·f at each grid point.
    val: []f64,
    /// Mesh vertex of each grid point, of the root on the u edge from it and of the root on
    /// the v edge from it. `none` marks an unused slot.
    gidx: []u32,
    eu: []u32,
    ev: []u32,
    pts: std.ArrayList(V3) = .empty,
    uv: std.ArrayList([2]f64) = .empty,
    tris: std.ArrayList([3]u32) = .empty,
    dropped: usize = 0,
    sag: f64 = 0,

    const none = std.math.maxInt(u32);

    fn init(gpa: Allocator, s: Surface, place: Place, g: Grid, cut: Cut, flip: bool) Allocator.Error!CutBuild {
        const n = g.pts.len;
        const val = try gpa.alloc(f64, n);
        errdefer gpa.free(val);
        const gidx = try gpa.alloc(u32, n);
        errdefer gpa.free(gidx);
        const eu = try gpa.alloc(u32, n);
        errdefer gpa.free(eu);
        const ev = try gpa.alloc(u32, n);
        @memset(gidx, none);
        @memset(eu, none);
        @memset(ev, none);
        var b = CutBuild{ .gpa = gpa, .s = s, .place = place, .g = g, .cut = cut, .flip = flip, .val = val, .gidx = gidx, .eu = eu, .ev = ev };
        for (g.us, 0..) |u, i| for (g.vs, 0..) |v, j| {
            val[i * g.vs.len + j] = cut.keep * b.f(b.cellX(u, v));
        };
        return b;
    }

    fn deinit(b: *CutBuild) void {
        b.gpa.free(b.val);
        b.gpa.free(b.gidx);
        b.gpa.free(b.eu);
        b.gpa.free(b.ev);
        b.pts.deinit(b.gpa);
        b.uv.deinit(b.gpa);
        b.tris.deinit(b.gpa);
    }

    fn cellX(b: CutBuild, u: f64, v: f64) [2]f64 {
        const r = b.s.domain();
        return .{ (u - r.u0) / (r.u1 - r.u0), (v - r.v0) / (r.v1 - r.v0) };
    }

    fn fromX(b: CutBuild, x: [2]f64) [2]f64 {
        const r = b.s.domain();
        return .{ r.u0 + (r.u1 - r.u0) * x[0], r.v0 + (r.v1 - r.v0) * x[1] };
    }

    /// Coefficients a, b, c, e of f(x, y) = a + b·x + c·y + e·x·y.
    fn coef(b: CutBuild) [4]f64 {
        const k = b.cut.corner;
        return .{ k[0], k[1] - k[0], k[3] - k[0], k[0] - k[1] - k[3] + k[2] };
    }

    fn f(b: CutBuild, x: [2]f64) f64 {
        const c = b.coef();
        return c[0] + c[1] * x[0] + c[2] * x[1] + c[3] * x[0] * x[1];
    }

    fn push(b: *CutBuild, uv: [2]f64, p: V3) (Error || Allocator.Error)!u32 {
        if (b.pts.items.len >= none) return error.TooManyPoints;
        try b.pts.append(b.gpa, p);
        try b.uv.append(b.gpa, uv);
        return @intCast(b.pts.items.len - 1);
    }

    fn vertex(b: *CutBuild, k: usize) (Error || Allocator.Error)!u32 {
        if (b.gidx[k] == none) {
            const nv = b.g.vs.len;
            b.gidx[k] = try b.push(.{ b.g.us[k / nv], b.g.vs[k % nv] }, b.g.pts[k]);
        }
        return b.gidx[k];
    }

    /// The root on the edge from grid point k to grid point k2. `along_u` selects the u edge.
    fn root(b: *CutBuild, k: usize, k2: usize, along_u: bool) (Error || Allocator.Error)!u32 {
        const slot = if (along_u) &b.eu[k] else &b.ev[k];
        if (slot.* == none) {
            const nv = b.g.vs.len;
            const t = b.val[k] / (b.val[k] - b.val[k2]);
            const ua = b.g.us[k / nv];
            const va = b.g.vs[k % nv];
            const uv: [2]f64 = if (along_u)
                .{ ua + (b.g.us[k2 / nv] - ua) * t, va }
            else
                .{ ua, va + (b.g.vs[k2 % nv] - va) * t };
            const p = b.place.apply(try b.s.eval(uv[0], uv[1]));
            if (!finite3(p)) return error.ResultNonfinite;
            slot.* = try b.push(uv, p);
        }
        return slot.*;
    }

    /// Clips every grid cell. Returns false when a cell has four boundary roots. Such a
    /// cell holds two cut branches and needs a finer grid.
    fn run(b: *CutBuild) (Error || Allocator.Error)!bool {
        const nv = b.g.vs.len;
        for (0..b.g.us.len - 1) |i| for (0..nv - 1) |j| {
            // Corners counter-clockwise in (u, v) and the edge from each to the next.
            const ks = [4]usize{ i * nv + j, (i + 1) * nv + j, (i + 1) * nv + j + 1, i * nv + j + 1 };
            var poly: [8]u32 = undefined;
            var zero: [8]bool = undefined;
            var n: usize = 0;
            var roots: usize = 0;
            for (0..4) |c| {
                const k = ks[c];
                const k2 = ks[(c + 1) % 4];
                const g0 = b.val[k];
                const g1 = b.val[k2];
                if (g0 >= 0) {
                    poly[n] = try b.vertex(k);
                    zero[n] = g0 == 0;
                    n += 1;
                }
                if (g0 > 0 and g1 < 0 or g0 < 0 and g1 > 0) {
                    // Edges 0 and 2 run along u. Roots are computed from the lower index.
                    const lo = @min(k, k2);
                    const hi = @max(k, k2);
                    poly[n] = try b.root(lo, hi, c % 2 == 0);
                    zero[n] = true;
                    n += 1;
                    roots += 1;
                }
            }
            if (roots == 4) return false;
            if (n < 3) continue;
            for (0..n) |c| {
                if (zero[c] and zero[(c + 1) % n]) b.sag = @max(b.sag, try b.chordSag(poly[c], poly[(c + 1) % n]));
            }
            for (1..n - 1) |c| {
                const t = [3]u32{ poly[0], poly[c], poly[c + 1] };
                if (zeroArea(b.pts.items, t)) {
                    b.dropped += 1;
                    continue;
                }
                try b.tris.append(b.gpa, if (b.flip) .{ t[0], t[2], t[1] } else t);
            }
        };
        return true;
    }

    /// The largest distance from the cut curve to the chord between mesh vertices p and q,
    /// both on the cut. At chord fractions 1/4, 1/2 and 3/4 the cut point is the nearest
    /// root of f on the line through the chord point perpendicular to the chord in cell
    /// coordinates. Returns infinity when that line misses the cut inside the cell.
    fn chordSag(b: *CutBuild, p: u32, q: u32) Error!f64 {
        const x1 = b.cellX(b.uv.items[p][0], b.uv.items[p][1]);
        const x2 = b.cellX(b.uv.items[q][0], b.uv.items[q][1]);
        const w0 = -(x2[1] - x1[1]);
        const w1 = x2[0] - x1[0];
        const len = @sqrt(w0 * w0 + w1 * w1);
        if (!(len > 0)) return 0;
        const w = [2]f64{ w0 / len, w1 / len };
        const c = b.coef();
        const inf = std.math.inf(f64);
        var worst: f64 = 0;
        for ([_]f64{ 0.25, 0.5, 0.75 }) |t| {
            const m = [2]f64{ x1[0] + (x2[0] - x1[0]) * t, x1[1] + (x2[1] - x1[1]) * t };
            // f(m + s·w) = qa·s² + qb·s + qc.
            const qa = c[3] * w[0] * w[1];
            const qb = c[1] * w[0] + c[2] * w[1] + c[3] * (m[0] * w[1] + m[1] * w[0]);
            const qc = b.f(m);
            const sr = nearestRoot(qa, qb, qc) orelse return inf;
            const x = [2]f64{ m[0] + sr * w[0], m[1] + sr * w[1] };
            if (x[0] < 0 or x[0] > 1 or x[1] < 0 or x[1] > 1) return inf;
            const uv = b.fromX(x);
            const on = b.place.apply(try b.s.eval(uv[0], uv[1]));
            const chord = add(b.pts.items[p], scl(sub(b.pts.items[q], b.pts.items[p]), t));
            worst = @max(worst, norm(sub(on, chord)));
        }
        return worst;
    }

    fn finish(b: *CutBuild, seg: [2]usize, dev: f64) Allocator.Error!Mesh {
        const pts = try b.pts.toOwnedSlice(b.gpa);
        errdefer b.gpa.free(pts);
        const uv = try b.uv.toOwnedSlice(b.gpa);
        errdefer b.gpa.free(uv);
        const tris = try b.tris.toOwnedSlice(b.gpa);
        return .{ .pts = pts, .uv = uv, .tris = tris, .seg = seg, .deviation = dev, .bound = .sampled, .dropped = b.dropped };
    }
};

/// The root of qa·s² + qb·s + qc nearest to 0, or null when there is none.
fn nearestRoot(qa: f64, qb: f64, qc: f64) ?f64 {
    if (qa == 0) {
        if (qb == 0) return if (qc == 0) 0 else null;
        return -qc / qb;
    }
    const disc = qb * qb - 4 * qa * qc;
    if (disc < 0) return null;
    const h = -0.5 * (qb + (if (qb >= 0) @as(f64, 1) else -1) * @sqrt(disc));
    const r1 = h / qa;
    if (h == 0) return r1;
    const r2 = qc / h;
    return if (@abs(r1) <= @abs(r2)) r1 else r2;
}

/// The parameters of the surface point closest to `p` (document coordinates), found by
/// Newton steps from the nearest of 9x9 samples per knot cell, clamped to the domain.
/// `dist` is the document distance at the result.
pub fn invert(s: Surface, place: Place, p: V3) Error!Inverted {
    const n = try nearestSample(s, place, p);
    return refine(s, place, p, n.u, n.v, n.dist);
}

/// The first sample in cell order with the least distance to `p`.
fn nearestSample(s: Surface, place: Place, p: V3) Error!Inverted {
    const r = s.domain();
    // A first scan of the cell nearest by `cellBound` gives `upper`. The sample scan then
    // skips each cell that lies farther than `upper` from `p`. The nearest sample lies in a
    // kept cell, so the scan finds the same first nearest sample as a scan of every cell.
    var upper = std.math.inf(f64);
    {
        var near = std.math.inf(f64);
        var nk: [2]usize = undefined;
        var ki = s.bu.degree;
        while (ki < s.bu.n) : (ki += 1) {
            if (!(s.bu.u[ki + 1] > s.bu.u[ki])) continue;
            var kj = s.bv.degree;
            while (kj < s.bv.n) : (kj += 1) {
                if (!(s.bv.u[kj + 1] > s.bv.u[kj])) continue;
                const lb = s.cellBound(place, ki, kj, p) orelse continue;
                if (lb < near) {
                    near = lb;
                    nk = .{ ki, kj };
                }
            }
        }
        if (near < std.math.inf(f64)) {
            var nu: f64 = undefined;
            var nv: f64 = undefined;
            try s.cellSamples(place, nk[0], nk[1], p, &upper, &nu, &nv);
        }
    }
    var best_u = r.u0;
    var best_v = r.v0;
    var best = std.math.inf(f64);
    var ki = s.bu.degree;
    while (ki < s.bu.n) : (ki += 1) {
        if (!(s.bu.u[ki + 1] > s.bu.u[ki])) continue;
        var kj = s.bv.degree;
        while (kj < s.bv.n) : (kj += 1) {
            if (!(s.bv.u[kj + 1] > s.bv.u[kj])) continue;
            if (s.cellBound(place, ki, kj, p)) |lb| if (lb > upper) continue;
            try s.cellSamples(place, ki, kj, p, &best, &best_u, &best_v);
        }
    }
    return .{ .u = best_u, .v = best_v, .dist = best };
}

const Inverted = struct { u: f64, v: f64, dist: f64 };

/// The Gauss-Newton result from the sample (`best_u`, `best_v`) at distance `best`. When
/// Gauss-Newton got stuck (see `gaussNewton`), the damped result replaces it if that lies
/// clearly closer to `p`: under half the distance and more than 1e-12·(1 + |p|) closer.
/// Where plain Gauss-Newton converges its result keeps, and the damped steps do not run.
fn refine(s: Surface, place: Place, p: V3, best_u: f64, best_v: f64, best: f64) Error!Inverted {
    var stuck = false;
    const g = try gaussNewton(s, place, p, best_u, best_v, best, &stuck);
    if (!stuck or g.dist <= 1e-12 * (1 + norm(p))) return g;
    const m = try damped(s, place, p, best_u, best_v, best);
    if (m.dist < 0.5 * g.dist and g.dist - m.dist > 1e-12 * (1 + norm(p))) return m;
    return g;
}

/// Gauss-Newton steps from the sample (`best_u`, `best_v`) at distance `best`. The sample
/// returns when the steps end farther from `p`. The steps stop at a singular system and at
/// the domain edges, so a sample at a pole or on a seam can stay far from the nearest point.
/// `stuck` is set when the steps stopped at a singular system, when the last step was cut at
/// the seam of a closed direction, or after the last step without converging.
fn gaussNewton(s: Surface, place: Place, p: V3, best_u: f64, best_v: f64, best: f64, stuck: *bool) Error!Inverted {
    const r = s.domain();
    var u = best_u;
    var v = best_v;
    stuck.* = true;
    for (0..50) |_| {
        const dv = try s.derivs(u, v);
        const q = place.apply(dv[0]);
        const su = scl(dv[1], place.scale);
        const sv = scl(dv[2], place.scale);
        const e = sub(p, q);
        // Gauss-Newton on |S(u,v) - p|^2.
        const a11 = dot(su, su);
        const a12 = dot(su, sv);
        const a22 = dot(sv, sv);
        const b1 = dot(su, e);
        const b2 = dot(sv, e);
        const det = a11 * a22 - a12 * a12;
        if (!(@abs(det) > 0)) {
            stuck.* = true;
            break;
        }
        const du = (b1 * a22 - b2 * a12) / det;
        const dvv = (a11 * b2 - a12 * b1) / det;
        const nu = std.math.clamp(u + du, r.u0, r.u1);
        const nv = std.math.clamp(v + dvv, r.v0, r.v1);
        const done = @abs(nu - u) <= 1e-15 * @max(1, @abs(u)) and @abs(nv - v) <= 1e-15 * @max(1, @abs(v));
        stuck.* = s.closed_u and u + du != nu or s.closed_v and v + dvv != nv;
        u = nu;
        v = nv;
        if (done) break;
    } else stuck.* = true;
    const d = norm(sub(place.apply(try s.eval(u, v)), p));
    if (d < best) return .{ .u = u, .v = v, .dist = d };
    return .{ .u = best_u, .v = best_v, .dist = best };
}

/// Damped Gauss-Newton (Levenberg-Marquardt) steps from the sample (`best_u`, `best_v`) at
/// distance `best`. A step is kept only when it brings the surface point closer to `p`; a
/// refused step, or a singular system such as at a sphere pole where one derivative
/// vanishes, raises the damping. On a surface closed in u or v a step across the seam
/// continues on the other side of the domain; elsewhere a step stops at the domain edge.
/// The sample returns when the steps end no closer to `p`.
fn damped(s: Surface, place: Place, p: V3, best_u: f64, best_v: f64, best: f64) Error!Inverted {
    const r = s.domain();
    var u = best_u;
    var v = best_v;
    var d = best;
    var lam: f64 = 0;
    var dv = try s.derivs(u, v);
    // At a pole, where one derivative vanishes, every value of that parameter gives the
    // same point and the steps cannot choose it. The nearest of 64 points on a small ring
    // just inside the pole chooses it, and the steps start there.
    {
        const a11 = dot(dv[1], dv[1]);
        const a22 = dot(dv[2], dv[2]);
        const pole_u = a11 <= 1e-20 * a22; // u collapses: the ring runs along u
        const pole_v = a22 <= 1e-20 * a11;
        if (pole_u != pole_v) {
            const lo = if (pole_u) r.v0 else r.u0;
            const hi = if (pole_u) r.v1 else r.u1;
            const at = if (pole_u) v else u;
            const in = std.math.clamp(at + (if (at - lo < hi - at) @as(f64, 1e-4) else -1e-4) * (hi - lo), lo, hi);
            const rlo = if (pole_u) r.u0 else r.v0;
            const rhi = if (pole_u) r.u1 else r.v1;
            var bt: f64 = 0;
            var bd = std.math.inf(f64);
            for (0..64) |k| {
                const t = rlo + (rhi - rlo) * @as(f64, @floatFromInt(k)) / 64;
                const x = if (pole_u) try s.eval(t, in) else try s.eval(in, t);
                const dd = norm(sub(place.apply(x), p));
                if (dd < bd) {
                    bd = dd;
                    bt = t;
                }
            }
            // The steps start from the ring even when it lies farther than the pole: the
            // result still returns the sample unless the steps end closer.
            if (pole_u) {
                u = bt;
                v = in;
            } else {
                u = in;
                v = bt;
            }
            d = bd;
            dv = try s.derivs(u, v);
        }
    }
    for (0..100) |_| {
        const q = place.apply(dv[0]);
        const su = scl(dv[1], place.scale);
        const sv = scl(dv[2], place.scale);
        const e = sub(p, q);
        // Gauss-Newton on |S(u,v) - p|^2, with lam·max(a11, a22) added to the diagonal.
        const a11 = dot(su, su);
        const a12 = dot(su, sv);
        const a22 = dot(sv, sv);
        const b1 = dot(su, e);
        const b2 = dot(sv, e);
        const mu = lam * @max(a11, a22);
        const det = (a11 + mu) * (a22 + mu) - a12 * a12;
        if (!(@abs(det) > 0) or !std.math.isFinite(det)) {
            if (lam > 0 or !(@max(a11, a22) > 0)) break;
            lam = 1e-3;
            continue;
        }
        const du = (b1 * (a22 + mu) - b2 * a12) / det;
        const dvv = ((a11 + mu) * b2 - a12 * b1) / det;
        if (!std.math.isFinite(du) or !std.math.isFinite(dvv)) break;
        if (@abs(du) <= 1e-15 * @max(1, @abs(u)) and @abs(dvv) <= 1e-15 * @max(1, @abs(v))) break;
        const nu = stepIn(u + du, r.u0, r.u1, s.closed_u);
        const nv = stepIn(v + dvv, r.v0, r.v1, s.closed_v);
        if (nu == u and nv == v) break;
        const ndv = try s.derivs(nu, nv);
        const nd = norm(sub(place.apply(ndv[0]), p));
        if (nd < d) {
            u = nu;
            v = nv;
            d = nd;
            dv = ndv;
            lam = if (lam > 1e-12) lam / 10 else 0;
        } else {
            lam = if (lam > 0) lam * 10 else 1e-3;
            if (lam > 1e12) break;
        }
    }
    if (d < best) return .{ .u = u, .v = v, .dist = d };
    return .{ .u = best_u, .v = best_v, .dist = best };
}

/// The parameter `x` in [lo, hi]: wrapped by the period on a closed direction, clamped
/// otherwise. `x` is finite.
fn stepIn(x: f64, lo: f64, hi: f64, closed: bool) f64 {
    if (closed and (x < lo or x > hi)) return std.math.clamp(lo + @mod(x - lo, hi - lo), lo, hi);
    return std.math.clamp(x, lo, hi);
}

/// A plane in document coordinates through `p` with normal `n`.
pub const Plane = struct { p: V3, n: V3 };

/// The plane cut of a `Domain.plane_cut`.
pub const Cut = struct {
    /// The cutting plane with a unit normal.
    plane: Plane,
    /// 1 keeps the side the normal points to. -1 keeps the other side.
    keep: f64,
    /// Signed plane distances of the knot cell corners (u0, v0) (u1, v0) (u1, v1) (u0, v1)
    /// in document units. A corner within the trim tolerance of the plane holds 0.
    corner: [4]f64,
};

pub const DomainKind = enum {
    /// One loop around an iso-parametric rectangle.
    rectangle,
    /// Two loops around a surface closed in one direction, each on one iso-parameter line.
    band,
    /// One loop around the part of a single bilinear knot cell on one side of a plane.
    plane_cut,
    /// Any loops that `bspline_trim.loopTrim` accepts.
    loops,
};

/// A supported face trim domain in the parameters of one surface.
pub const Domain = struct {
    kind: DomainKind,
    /// The parameter rectangle. A plane-cut domain holds the knot cell.
    rect: Rect,
    cut: ?Cut = null,
    /// True when the face loops run clockwise in (u, v).
    clockwise: bool,
    /// The largest distance from a loop point to the surface, in document units.
    max_dist: f64,
    /// The face loops of a `.loops` domain. The domain borrows them.
    loops: []const []const V3 = &.{},
    /// The loop tolerance of a `.loops` domain.
    tol: f64 = 0,
};

/// Classifies the loops of one face on `s`.
///
/// - One loop and no cut plane: `rectTrim`.
/// - One loop and a cut plane: `planeTrim`.
/// - Two loops and no cut plane: `bandTrim`.
/// - Without a cut plane, a loop set that the steps above refuse goes to
///   `bspline_trim.loopTrim`. When that refuses as well, the first refusal returns. A
///   `TooManyPoints` first refusal returns the `loopTrim` refusal. `faceDomainIn` returns
///   the `loopTrim` refusal in every case.
/// - Anything else returns `error.TrimLoops`.
///
/// `loops` holds every loop of the face. Each loop is its boundary points in document
/// coordinates and loop order, without repeating the first point. `rectTrim`, `bandTrim`
/// and `planeTrim` take loops of at most 256 points and return `error.TooManyPoints` above
/// that. `loopTrim` takes loops of at most 1024 points and 2048 points in all loops, and
/// returns `error.TrimLoopPoints` above that. `tol` is the largest allowed distance in
/// document units from a loop point to the surface and to the curve the point must lie on.
///
/// `loopTrim` keeps about 210 KB of loop data on the stack here. `faceDomainIn` keeps it in
/// an allocator.
pub fn faceDomain(s: Surface, place: Place, loops: []const []const V3, cut: ?Plane, tol: f64) Error!Domain {
    if (cut) |c| {
        if (loops.len == 1) return planeTrim(s, place, loops[0], c, tol);
        return error.TrimLoops;
    }
    const first: Error!Domain = switch (loops.len) {
        1 => rectTrim(s, place, loops, tol),
        2 => bandTrim(s, place, loops, tol),
        else => error.TrimLoops,
    };
    const e = if (first) |d| return d else |e| e;
    switch (e) {
        error.TrimLoops, error.TrimNotRectangle, error.TrimNotBand, error.TooManyPoints => {},
        else => return e,
    }
    return trim.loopTrim(s, place, loops, tol) catch |e2| if (e == error.TooManyPoints) e2 else e;
}

/// The refusals that `faceDomainIn` met. A null field marks a step that did not run or
/// that accepted.
pub const Refusal = struct {
    /// The `rectTrim`, `bandTrim` or `planeTrim` refusal.
    shape: ?Error = null,
    /// The `bspline_trim.loopTrim` refusal.
    loops: ?Error = null,
};

/// Classifies the loops of one face on `s` with the steps of `faceDomain`. When
/// `bspline_trim.loopTrim` runs and refuses, its refusal returns. `why.shape` keeps the
/// refusal of the step before it. The loop data of `loopTrim` lives in `gpa`, sized to
/// `loops`.
pub fn faceDomainIn(gpa: Allocator, s: Surface, place: Place, loops: []const []const V3, cut: ?Plane, tol: f64, why: *Refusal) (Error || Allocator.Error)!Domain {
    why.* = .{};
    if (cut) |c| {
        if (loops.len != 1) return error.TrimLoops;
        return planeTrim(s, place, loops[0], c, tol) catch |e| {
            why.shape = e;
            return e;
        };
    }
    const first: Error!Domain = switch (loops.len) {
        1 => rectTrim(s, place, loops, tol),
        2 => bandTrim(s, place, loops, tol),
        else => error.TrimLoops,
    };
    const e = if (first) |d| return d else |e| e;
    if (loops.len <= 2) why.shape = e;
    switch (e) {
        error.TrimLoops, error.TrimNotRectangle, error.TrimNotBand, error.TooManyPoints => {},
        else => return e,
    }
    return trim.loopTrimIn(gpa, s, place, loops, tol) catch |e2| {
        if (e2 != error.OutOfMemory) why.loops = @errorCast(e2);
        return e2;
    };
}

const max_loop = 256;
/// Parameter steps along a loop at most this long count as zero in the direction check.
const walk_eps = 1e-6;

fn checkTol(tol: f64) Error!void {
    if (!(tol > 0) or !std.math.isFinite(tol)) return error.Segments;
}

/// Inverts every point of a loop onto `s`. Returns the largest distance.
fn invertLoop(s: Surface, place: Place, pts: []const V3, uv: [][2]f64, tol: f64) Error!f64 {
    var max_dist: f64 = 0;
    for (pts, uv) |p, *q| {
        if (!finite3(p)) return error.ParameterNonfinite;
        const iv = try invert(s, place, p);
        if (!(iv.dist <= tol)) return error.TrimOffSurface;
        max_dist = @max(max_dist, iv.dist);
        q.* = .{ iv.u, iv.v };
    }
    return max_dist;
}

/// Side bits of a point: 1 v = v0, 2 u = u1, 4 v = v1, 8 u = u0. A point is on a side when
/// the surface point on that side at its other parameter lies within `tol`.
fn sideBits(s: Surface, place: Place, r: Rect, p: V3, q: [2]f64, tol: f64) Error!u4 {
    var m: u4 = 0;
    if (norm(sub(place.apply(try s.eval(q[0], r.v0)), p)) <= tol) m |= 1;
    if (norm(sub(place.apply(try s.eval(r.u1, q[1])), p)) <= tol) m |= 2;
    if (norm(sub(place.apply(try s.eval(q[0], r.v1)), p)) <= tol) m |= 4;
    if (norm(sub(place.apply(try s.eval(r.u0, q[1])), p)) <= tol) m |= 8;
    return m;
}

/// Checks that one face loop runs once around an iso-parametric rectangle of `s`.
///
/// Every point must lie within `tol` of the surface and within `tol` of a rectangle side.
/// Consecutive points must share a side. The perimeter walk must advance in one direction
/// by exactly one turn.
///
/// The result covers the boundary between samples only as densely as the caller samples
/// it. For a degree 1x1 non-rational surface every iso-parameter line is a straight
/// segment, so a LINE edge or degree 1 B_CURVE edge whose two end points lie on one side
/// lies on that side everywhere.
pub fn rectTrim(s: Surface, place: Place, loops: []const []const V3, tol: f64) Error!Domain {
    if (loops.len != 1) return error.TrimLoops;
    const pts = loops[0];
    if (pts.len < 4) return error.TrimNotRectangle;
    try checkTol(tol);
    var buf: [max_loop][2]f64 = undefined;
    if (pts.len > buf.len) return error.TooManyPoints;
    const uv = buf[0..pts.len];
    const max_dist = try invertLoop(s, place, pts, uv, tol);
    var r = Rect{ .u0 = std.math.inf(f64), .u1 = -std.math.inf(f64), .v0 = std.math.inf(f64), .v1 = -std.math.inf(f64) };
    for (uv) |q| {
        r.u0 = @min(r.u0, q[0]);
        r.u1 = @max(r.u1, q[0]);
        r.v0 = @min(r.v0, q[1]);
        r.v1 = @max(r.v1, q[1]);
    }
    if (!(r.u1 > r.u0) or !(r.v1 > r.v0)) return error.TrimNotRectangle;
    var sides: [max_loop]u4 = undefined;
    for (pts, uv, 0..) |p, q, k| {
        sides[k] = try sideBits(s, place, r, p, q, tol);
        if (sides[k] == 0) return error.TrimNotRectangle;
    }
    // Perimeter position: side 0 runs u0 -> u1 at v0, side 1 v0 -> v1 at u1, side 2
    // u1 -> u0 at v1, side 3 v1 -> v0 at u0. Each side has length 1.
    var total: f64 = 0;
    var dir: f64 = 0;
    for (0..pts.len) |k| {
        const k2 = (k + 1) % pts.len;
        const common = sides[k] & sides[k2];
        if (common == 0) return error.TrimNotRectangle;
        const side: u2 = @intCast(@ctz(common));
        const a = perim(r, uv[k], side);
        const b = perim(r, uv[k2], side);
        var d = b - a;
        if (d > 2) d -= 4;
        if (d < -2) d += 4;
        if (@abs(d) > 1 + 1e-9) return error.TrimNotRectangle;
        if (!step(&dir, d)) return error.TrimNotRectangle;
        total += d;
    }
    if (!(@abs(@abs(total) - 4) <= 1e-6)) return error.TrimNotRectangle;
    return .{ .kind = .rectangle, .rect = r, .clockwise = total < 0, .max_dist = max_dist };
}

/// Records the direction of a walk step. Returns false when the step turns back.
fn step(dir: *f64, d: f64) bool {
    if (@abs(d) <= walk_eps) return true;
    if (dir.* == 0) dir.* = std.math.sign(d);
    return std.math.sign(d) == dir.*;
}

/// Checks that two face loops bound a band of a surface closed in one direction.
///
/// On a surface closed in u, each loop must lie within `tol` of one iso-v line and run once
/// around u. The two loops must lie on different lines and run in opposite directions. On a
/// surface closed in v the roles of u and v swap. A surface closed in both directions or in
/// neither returns `error.TrimLoops`. The band is the rectangle between the two lines over
/// the full closed range.
///
/// A step between consecutive loop points must cover less than half of the closed range.
/// The direction of each step is taken as the shorter way around.
pub fn bandTrim(s: Surface, place: Place, loops: []const []const V3, tol: f64) Error!Domain {
    if (loops.len != 2) return error.TrimLoops;
    if (s.closed_u == s.closed_v) return error.TrimLoops;
    try checkTol(tol);
    // ax: the parameter that runs around each loop. ox: the parameter that is constant.
    const ax: usize = if (s.closed_u) 0 else 1;
    const ox = 1 - ax;
    const d = s.domain();
    const range = [2][2]f64{ .{ d.u0, d.u1 }, .{ d.v0, d.v1 } };
    var buf: [2][max_loop][2]f64 = undefined;
    var max_dist: f64 = 0;
    var lo = std.math.inf(f64);
    var hi = -std.math.inf(f64);
    for (loops, 0..) |l, li| {
        if (l.len < 3) return error.TrimNotBand;
        if (l.len > max_loop) return error.TooManyPoints;
        max_dist = @max(max_dist, try invertLoop(s, place, l, buf[li][0..l.len], tol));
        for (buf[li][0..l.len]) |q| {
            lo = @min(lo, q[ox]);
            hi = @max(hi, q[ox]);
        }
    }
    if (!(hi > lo)) return error.TrimNotBand;
    var turns: [2]f64 = undefined;
    var on_hi: [2]bool = undefined;
    for (loops, 0..) |l, li| {
        const uv = buf[li][0..l.len];
        var all_lo = true;
        var all_hi = true;
        for (l, uv) |p, q| {
            var at_lo = q;
            var at_hi = q;
            at_lo[ox] = lo;
            at_hi[ox] = hi;
            if (!(norm(sub(place.apply(try s.eval(at_lo[0], at_lo[1])), p)) <= tol)) all_lo = false;
            if (!(norm(sub(place.apply(try s.eval(at_hi[0], at_hi[1])), p)) <= tol)) all_hi = false;
        }
        if (all_lo == all_hi) return error.TrimNotBand;
        on_hi[li] = all_hi;
        const period = range[ax][1] - range[ax][0];
        var total: f64 = 0;
        var dir: f64 = 0;
        for (0..l.len) |k| {
            var dd = (uv[(k + 1) % l.len][ax] - uv[k][ax]) / period;
            if (dd > 0.5) dd -= 1;
            if (dd <= -0.5) dd += 1;
            if (!step(&dir, dd)) return error.TrimNotBand;
            total += dd;
        }
        if (!(@abs(@abs(total) - 1) <= 1e-6)) return error.TrimNotBand;
        turns[li] = total;
    }
    if (on_hi[0] == on_hi[1]) return error.TrimNotBand;
    // Counter-clockwise rectangle sides: v0 runs +u and v1 runs -u. u1 runs +v and u0 runs -v.
    var ccw: [2]bool = undefined;
    for (0..2) |li| {
        const up = turns[li] > 0;
        ccw[li] = if (ax == 0) up != on_hi[li] else up == on_hi[li];
    }
    if (ccw[0] != ccw[1]) return error.TrimNotBand;
    var r = d;
    if (ox == 1) {
        r.v0 = lo;
        r.v1 = hi;
    } else {
        r.u0 = lo;
        r.u1 = hi;
    }
    return .{ .kind = .band, .rect = r, .clockwise = !ccw[0], .max_dist = max_dist };
}

/// Checks that one face loop bounds the part of a single bilinear knot cell on one side of
/// `plane`.
///
/// The surface must be one bilinear knot cell, otherwise `error.TrimCutSurface`. On such a
/// cell the plane distance of the surface point is a bilinear function f of (u, v). A
/// corner with |f| <= `tol` counts as on the plane. f must have exactly two zeros on the
/// cell perimeter, with opposite signs on the two perimeter parts between them. Then the
/// zero set of f inside the cell is one arc between those zeros.
///
/// Every loop point must lie within `tol` of the surface. It must lie within `tol` of the
/// kept perimeter part or of the plane. The loop must run once around the kept part:
/// along the perimeter between the zeros, then along the arc. Arc points are ordered by
/// their projection on the chord between the two zeros.
pub fn planeTrim(s: Surface, place: Place, pts: []const V3, plane: Plane, tol: f64) Error!Domain {
    if (!s.singleCell()) return error.TrimCutSurface;
    try checkTol(tol);
    if (!finite3(plane.p) or !finite3(plane.n)) return error.ParameterNonfinite;
    const nl = norm(plane.n);
    if (!(nl > 0) or !std.math.isFinite(nl)) return error.TrimNotPlaneCut;
    const n = scl(plane.n, 1 / nl);
    if (pts.len < 3) return error.TrimNotPlaneCut;
    if (pts.len > max_loop) return error.TooManyPoints;
    const r = s.domain();
    const dist = struct {
        fn f(p0: V3, nn: V3, x: V3) f64 {
            return dot(sub(x, p0), nn);
        }
    }.f;
    var fc: [4]f64 = undefined;
    for (0..4) |k| {
        const q = perimUv(r, @floatFromInt(k));
        const v = dist(plane.p, n, place.apply(try s.eval(q[0], q[1])));
        fc[k] = if (@abs(v) <= tol) 0 else v;
    }
    // Perimeter zeros in increasing position.
    var zeros: [8]f64 = undefined;
    var nz: usize = 0;
    for (0..4) |k| {
        const nx = fc[(k + 1) % 4];
        if (fc[k] == 0 and nx == 0) return error.TrimNotPlaneCut;
        if (fc[k] == 0) {
            zeros[nz] = @floatFromInt(k);
            nz += 1;
        } else if (fc[k] * nx < 0) {
            zeros[nz] = @as(f64, @floatFromInt(k)) + fc[k] / (fc[k] - nx);
            nz += 1;
        }
    }
    if (nz != 2) return error.TrimNotPlaneCut;
    const za = zeros[0];
    const zb = zeros[1];
    const ma = perimF(fc, (za + zb) / 2);
    const mb = perimF(fc, @mod((zb + za + 4) / 2, 4));
    if (!(ma * mb < 0)) return error.TrimNotPlaneCut;

    var buf: [max_loop][2]f64 = undefined;
    const uv = buf[0..pts.len];
    const max_dist = try invertLoop(s, place, pts, uv, tol);
    var sides: [max_loop]u4 = undefined;
    // The kept side: the sign of f at the first loop point that lies on a side and off the
    // plane.
    var keep: f64 = 0;
    for (pts, uv, 0..) |p, q, k| {
        sides[k] = try sideBits(s, place, r, p, q, tol);
        const v = dist(plane.p, n, p);
        if (keep == 0 and sides[k] != 0 and @abs(v) > tol) keep = std.math.sign(v);
    }
    if (keep == 0) return error.TrimNotPlaneCut;
    // The kept perimeter part runs from z1 over length lp. The arc runs from the point at
    // z1 + lp back to the point at z1.
    const z1 = if (keep * ma > 0) za else zb;
    const lp = if (keep * ma > 0) zb - za else za + 4 - zb;
    const e0 = perimUv(r, @mod(z1 + lp, 4));
    const e1 = perimUv(r, z1);
    const arc_a = place.apply(try s.eval(e0[0], e0[1]));
    const arc_z = place.apply(try s.eval(e1[0], e1[1]));
    const chord = sub(arc_z, arc_a);
    const cl2 = dot(chord, chord);
    if (!(cl2 > 0)) return error.TrimNotPlaneCut;
    // Walk coordinates: perimeter part in [0, lp], arc in [lp, lp + 1].
    var pc: [max_loop]?f64 = undefined;
    var ac: [max_loop]?f64 = undefined;
    for (pts, uv, 0..) |p, q, k| {
        pc[k] = null;
        var m = sides[k];
        while (m != 0) : (m &= m - 1) {
            var c = @mod(perim(r, q, @intCast(@ctz(m))) - z1, 4);
            if (c > (lp + 4) / 2) c -= 4;
            if (c >= -walk_eps and c <= lp + walk_eps) pc[k] = std.math.clamp(c, 0, lp);
        }
        ac[k] = null;
        if (@abs(dist(plane.p, n, p)) <= tol) ac[k] = lp + std.math.clamp(dot(sub(p, arc_a), chord) / cl2, 0, 1);
        if (pc[k] == null and ac[k] == null) return error.TrimNotPlaneCut;
    }
    var total: f64 = 0;
    var dir: f64 = 0;
    for (0..pts.len) |k| {
        const k2 = (k + 1) % pts.len;
        var d: ?f64 = null;
        if (pc[k] != null and pc[k2] != null) d = pc[k2].? - pc[k].?;
        if (ac[k] != null and ac[k2] != null) {
            const da = ac[k2].? - ac[k].?;
            if (d == null or @abs(da) < @abs(d.?)) d = da;
        }
        const dd = d orelse return error.TrimNotPlaneCut;
        if (!step(&dir, dd)) return error.TrimNotPlaneCut;
        total += dd;
    }
    // A monotone closed walk advances by a whole number of turns of length lp + 1.
    if (!(@abs(@abs(total) - (lp + 1)) <= 0.01 * (lp + 1))) return error.TrimNotPlaneCut;
    return .{
        .kind = .plane_cut,
        .rect = r,
        .cut = .{ .plane = .{ .p = plane.p, .n = n }, .keep = keep, .corner = fc },
        .clockwise = total < 0,
        .max_dist = max_dist,
    };
}

/// The point of `r` at perimeter position `t` in [0, 4).
fn perimUv(r: Rect, t: f64) [2]f64 {
    const side: usize = @min(3, @as(usize, @intFromFloat(@floor(t))));
    const a = t - @as(f64, @floatFromInt(side));
    return switch (side) {
        0 => .{ r.u0 + (r.u1 - r.u0) * a, r.v0 },
        1 => .{ r.u1, r.v0 + (r.v1 - r.v0) * a },
        2 => .{ r.u1 + (r.u0 - r.u1) * a, r.v1 },
        else => .{ r.u0, r.v1 + (r.v0 - r.v1) * a },
    };
}

/// f at perimeter position `t`, linear along each side between the corner values.
fn perimF(fc: [4]f64, t: f64) f64 {
    const side: usize = @min(3, @as(usize, @intFromFloat(@floor(t))));
    const a = t - @as(f64, @floatFromInt(side));
    return fc[side] * (1 - a) + fc[(side + 1) % 4] * a;
}

/// The perimeter position of `q` measured on `side`, in [0, 4).
fn perim(r: Rect, q: [2]f64, side: u2) f64 {
    const fu = std.math.clamp((q[0] - r.u0) / (r.u1 - r.u0), 0, 1);
    const fv = std.math.clamp((q[1] - r.v0) / (r.v1 - r.v0), 0, 1);
    const p: f64 = switch (side) {
        0 => fu,
        1 => 1 + fv,
        2 => 3 - fu,
        3 => 4 - fv,
    };
    return if (p >= 4) p - 4 else p;
}

// Tests. Every expected value below comes from a closed-form formula in the test.

const testing = std.testing;

test {
    _ = trim;
}

fn bilinearFields(net: *const [12]f64) SurfaceFields {
    return .{
        .u_degree = 1,
        .v_degree = 1,
        .n_u = 2,
        .n_v = 2,
        .vertex_dim = 3,
        .rational = false,
        .vertices = net,
        .u_mult = &.{ 2, 2 },
        .v_mult = &.{ 2, 2 },
        .u_knots = &.{ 0, 1 },
        .v_knots = &.{ 0, 1 },
    };
}

test "bilinear: a planar patch is affine and meshes with zero deviation" {
    // P(i,j) at i·n_v + j: (0,0) (0,1) (1,0) (1,1) map to x = 2u, y = 3v, z = 0.
    const net = [12]f64{ 0, 0, 0, 0, 3, 0, 2, 0, 0, 2, 3, 0 };
    const s = try Surface.init(testing.allocator, bilinearFields(&net));
    defer s.deinit(testing.allocator);
    for ([_]f64{ 0, 0.25, 0.5, 1 }) |u| for ([_]f64{ 0, 0.3, 1 }) |v| {
        const p = try s.eval(u, v);
        try testing.expectApproxEqAbs(2 * u, p[0], 1e-15);
        try testing.expectApproxEqAbs(3 * v, p[1], 1e-15);
        try testing.expectEqual(@as(f64, 0), p[2]);
    };
    const m = try s.mesh(testing.allocator, .{}, s.domain(), .{ .tol = 1e-9 });
    defer m.deinit(testing.allocator);
    try testing.expectEqual(Bound.exact, m.bound);
    try testing.expectEqual(@as(f64, 0), m.deviation);
    try testing.expectEqual(@as(usize, 2), m.tris.len);
    // Winding gives normal du x dv = +z.
    const t = m.tris[0];
    const n = cross(sub(m.pts[t[1]], m.pts[t[0]]), sub(m.pts[t[2]], m.pts[t[0]]));
    try testing.expect(n[2] > 0);
}

test "bilinear: the twisted patch z = uv has the proved bound and meets it" {
    // Corners (0,0,0) (0,1,0) (1,0,0) (1,1,1): S(u,v) = (u, v, uv). Twist D = (0,0,1).
    const net = [12]f64{ 0, 0, 0, 0, 1, 0, 1, 0, 0, 1, 1, 1 };
    const s = try Surface.init(testing.allocator, bilinearFields(&net));
    defer s.deinit(testing.allocator);
    const p = try s.eval(0.3, 0.7);
    try testing.expectApproxEqAbs(0.21, p[2], 1e-15);
    const d = try s.derivs(0.3, 0.7);
    try testing.expectApproxEqAbs(0.7, d[1][2], 1e-15);
    try testing.expectApproxEqAbs(0.3, d[2][2], 1e-15);
    // One cell differs from its triangles by 1/4 at the centre.
    const one = try s.mesh(testing.allocator, .{}, s.domain(), .{ .tol = 0.25 });
    defer one.deinit(testing.allocator);
    try testing.expectEqual([2]usize{ 1, 1 }, one.seg);
    try testing.expectApproxEqAbs(0.25, one.deviation, 1e-15);
    // tol 0.01 needs seg >= sqrt(1 / 0.04) = 5. Check the bound by dense sampling.
    const m = try s.mesh(testing.allocator, .{}, s.domain(), .{ .tol = 0.01 });
    defer m.deinit(testing.allocator);
    try testing.expectEqual([2]usize{ 5, 5 }, m.seg);
    try testing.expectApproxEqAbs(0.01, m.deviation, 1e-15);
    const g = try s.grid(testing.allocator, .{}, s.domain(), 5, 5, 100);
    defer g.deinit(testing.allocator);
    const sampled = try s.sampledDeviation(.{}, g);
    try testing.expect(sampled <= m.deviation * (1 + 1e-12));
    try testing.expect(sampled > 0.9 * m.deviation);
}

test "bilinear: document placement scales the source and subtracts the translation" {
    const net = [12]f64{ 0, 0, 0, 0, 1, 0, 1, 0, 0, 1, 1, 1 };
    const s = try Surface.init(testing.allocator, bilinearFields(&net));
    defer s.deinit(testing.allocator);
    const pl = Place.xt(.{ 10, 20, 30 });
    const g = try s.grid(testing.allocator, pl, s.domain(), 1, 1, 16);
    defer g.deinit(testing.allocator);
    try testing.expectEqual(V3{ 1e4 - 10, 1e4 - 20, 1e4 - 30 }, g.pts[3]);
    // The proved bound is in document units: 1e4 / 4 for one cell.
    const m = try s.mesh(testing.allocator, pl, s.domain(), .{ .tol = 2500 });
    defer m.deinit(testing.allocator);
    try testing.expectApproxEqAbs(2500, m.deviation, 1e-9);
}

test "order: u_fastest input gives the same surface as v_fastest" {
    const vf = [12]f64{ 0, 0, 0, 0, 3, 1, 2, 0, 0, 2, 3, 5 };
    // Same points with u varying fastest: (0,0) (1,0) (0,1) (1,1).
    const uf = [12]f64{ 0, 0, 0, 2, 0, 0, 0, 3, 1, 2, 3, 5 };
    const a = try Surface.init(testing.allocator, bilinearFields(&vf));
    defer a.deinit(testing.allocator);
    var f = bilinearFields(&uf);
    f.order = .u_fastest;
    const b = try Surface.init(testing.allocator, f);
    defer b.deinit(testing.allocator);
    try testing.expectEqual(try a.eval(0.2, 0.9), try b.eval(0.2, 0.9));
}

/// A quarter of the unit circle as a rational quadratic: (1,0) w 1, (1,1) w sqrt(1/2), (0,1) w 1.
fn quarter(form: WeightForm, buf: *[12]f64) CurveFields {
    const w = @sqrt(0.5);
    buf.* = switch (form) {
        .homogeneous => .{ 1, 0, 0, 1, w, w, 0, w, 0, 1, 0, 1 },
        .cartesian => .{ 1, 0, 0, 1, 1, 1, 0, w, 0, 1, 0, 1 },
    };
    return .{ .degree = 2, .n_vertices = 3, .vertex_dim = 4, .rational = true, .vertices = buf, .knot_mult = &.{ 3, 3 }, .knots = &.{ 0, 1 }, .weights = form };
}

test "rational: a quadratic quarter circle stays on the unit circle in both weight forms" {
    for ([_]WeightForm{ .homogeneous, .cartesian }) |form| {
        var buf: [12]f64 = undefined;
        const c = try Curve.init(testing.allocator, quarter(form, &buf));
        defer c.deinit(testing.allocator);
        for (0..65) |i| {
            const p = try c.eval(@as(f64, @floatFromInt(i)) / 64);
            try testing.expectApproxEqAbs(1, norm(p), 1e-14);
        }
        const mid = try c.eval(0.5);
        try testing.expectApproxEqAbs(@sqrt(0.5), mid[0], 1e-15);
    }
    // Reading homogeneous values as Cartesian moves the middle point off the circle.
    var buf: [12]f64 = undefined;
    var f = quarter(.homogeneous, &buf);
    f.weights = .cartesian;
    const c = try Curve.init(testing.allocator, f);
    defer c.deinit(testing.allocator);
    try testing.expect(@abs(norm(try c.eval(0.5)) - 1) > 1e-3);
}

test "rational: a rational surface of revolution sweeps a quarter cylinder" {
    // u: the quarter circle of radius 2. v: z from 0 to 5. Homogeneous, v_fastest.
    const w = @sqrt(0.5);
    const net = [_]f64{
        2,     0,     0, 1, 2,     0,     5 * 1, 1,
        2 * w, 2 * w, 0, w, 2 * w, 2 * w, 5 * w, w,
        0,     2,     0, 1, 0,     2,     5,     1,
    };
    const s = try Surface.init(testing.allocator, .{
        .u_degree = 2,
        .v_degree = 1,
        .n_u = 3,
        .n_v = 2,
        .vertex_dim = 4,
        .rational = true,
        .vertices = &net,
        .u_mult = &.{ 3, 3 },
        .v_mult = &.{ 2, 2 },
        .u_knots = &.{ 0, 1 },
        .v_knots = &.{ 0, 1 },
    });
    defer s.deinit(testing.allocator);
    for (0..9) |i| for (0..5) |j| {
        const u = @as(f64, @floatFromInt(i)) / 8;
        const v = @as(f64, @floatFromInt(j)) / 4;
        const p = try s.eval(u, v);
        try testing.expectApproxEqAbs(2, @sqrt(p[0] * p[0] + p[1] * p[1]), 1e-14);
        try testing.expectApproxEqAbs(5 * v, p[2], 1e-14);
    };
    const m = try s.mesh(testing.allocator, .{}, s.domain(), .{ .tol = 1e-3 });
    defer m.deinit(testing.allocator);
    try testing.expectEqual(Bound.sampled, m.bound);
    try testing.expect(m.deviation <= 1e-3);
    // A chord of angle a on radius 2 sags 2(1 - cos(a/2)). 1e-3 needs a < 0.0633, so more
    // than 24 parts over the quarter turn. The rulings along v are straight, so v stays at
    // one part.
    try testing.expect(m.seg[0] > 24);
    try testing.expectEqual(@as(usize, 1), m.seg[1]);
    for (m.pts, m.uv) |p, q| {
        try testing.expectApproxEqAbs(2, @sqrt(p[0] * p[0] + p[1] * p[1]), 1e-14);
        try testing.expectApproxEqAbs(5 * q[1], p[2], 1e-14);
    }
}

test "mesh: the refinement stops at stop_share of the tolerance, not at the tolerance" {
    // z = u² over a step h sags h²/4 at the step midpoint. 16 steps sag 1/1024 = 0.977e-3:
    // within 1e-3 but past 0.97e-3, so the split doubles to 32.
    const net = [_]f64{ 0, 0, 0, 0, 1, 0, 0.5, 0, 0, 0.5, 1, 0, 1, 0, 1, 1, 1, 1 };
    const s = try Surface.init(testing.allocator, .{
        .u_degree = 2,
        .v_degree = 1,
        .n_u = 3,
        .n_v = 2,
        .vertex_dim = 3,
        .rational = false,
        .vertices = &net,
        .u_mult = &.{ 3, 3 },
        .v_mult = &.{ 2, 2 },
        .u_knots = &.{ 0, 1 },
        .v_knots = &.{ 0, 1 },
    });
    defer s.deinit(testing.allocator);
    const m = try s.mesh(testing.allocator, .{}, s.domain(), .{ .tol = 1e-3 });
    defer m.deinit(testing.allocator);
    try testing.expectEqual([2]usize{ 32, 1 }, m.seg);
    try testing.expectApproxEqRel(1.0 / 4096.0, m.deviation, 1e-9);
}

test "knots: repeated interior knots and an unclamped open vector" {
    // Degree 2, knots 0 0 0 1 1 2 2 2: a C0 joint at 1. The curve passes through P2.
    const pts = [_]f64{ 0, 0, 0, 1, 2, 0, 2, 0, 0, 3, 2, 0, 4, 0, 0 };
    const c = try Curve.init(testing.allocator, .{ .degree = 2, .n_vertices = 5, .vertex_dim = 3, .rational = false, .vertices = &pts, .knot_mult = &.{ 3, 2, 3 }, .knots = &.{ 0, 1, 2 } });
    defer c.deinit(testing.allocator);
    try testing.expectEqual(V3{ 2, 0, 0 }, try c.eval(1));
    try testing.expectEqual(V3{ 0, 0, 0 }, try c.eval(0));
    try testing.expectEqual(V3{ 4, 0, 0 }, try c.eval(2));
    // Quadratic Bezier at t = 0.5 on the first piece: (P0 + 2 P1 + P2) / 4.
    const h = try c.eval(0.5);
    try testing.expectApproxEqAbs(1, h[0], 1e-15);
    try testing.expectApproxEqAbs(1, h[1], 1e-15);

    // Uniform unclamped degree 1 with knots 0..4 and 3 vertices: domain [1, 3].
    const lin = [_]f64{ 0, 0, 0, 1, 0, 0, 1, 1, 0 };
    const d = try Curve.init(testing.allocator, .{ .degree = 1, .n_vertices = 3, .vertex_dim = 3, .rational = false, .vertices = &lin, .knot_mult = &.{ 1, 1, 1, 1, 1 }, .knots = &.{ 0, 1, 2, 3, 4 } });
    defer d.deinit(testing.allocator);
    try testing.expectEqual([2]f64{ 1, 3 }, d.domain());
    try testing.expectEqual(V3{ 0, 0, 0 }, try d.eval(1));
    try testing.expectEqual(V3{ 1, 1, 0 }, try d.eval(3));
    try testing.expectError(error.OutsideDomain, d.eval(0.999));
    try testing.expectError(error.OutsideDomain, d.eval(3.000001));
    try testing.expectError(error.ParameterNonfinite, d.eval(std.math.nan(f64)));
}

test "polyline: the points hit every knot and stay in the domain" {
    const pts = [_]f64{ 0, 0, 0, 1, 2, 0, 2, 0, 0, 3, 2, 0, 4, 0, 0 };
    const c = try Curve.init(testing.allocator, .{ .degree = 2, .n_vertices = 5, .vertex_dim = 3, .rational = false, .vertices = &pts, .knot_mult = &.{ 3, 2, 3 }, .knots = &.{ 0, 1, 2 } });
    defer c.deinit(testing.allocator);
    var ts: []f64 = undefined;
    const pl = try c.polyline(testing.allocator, .{}, 4, &ts);
    defer testing.allocator.free(pl);
    defer testing.allocator.free(ts);
    try testing.expectEqual(@as(usize, 9), ts.len);
    try testing.expectEqual(@as(f64, 1), ts[4]);
    try testing.expectEqual(@as(f64, 2), ts[8]);
    try testing.expectEqual(V3{ 2, 0, 0 }, pl[4]);
    try testing.expectError(error.Segments, c.polyline(testing.allocator, .{}, 0, null));
}

test "periodic: a clamped closed ring is accepted and an open one is refused" {
    // Closed square ring of degree 1: first vertex repeated last.
    const ring = [_]f64{ 0, 0, 0, 1, 0, 0, 1, 1, 0, 0, 1, 0, 0, 0, 0 };
    const c = try Curve.init(testing.allocator, .{ .degree = 1, .n_vertices = 5, .vertex_dim = 3, .rational = false, .periodic = true, .closed = true, .vertices = &ring, .knot_mult = &.{ 2, 1, 1, 1, 2 }, .knots = &.{ 0, 1, 2, 3, 4 } });
    defer c.deinit(testing.allocator);
    try testing.expectEqual(try c.eval(0), try c.eval(4));
    const open = [_]f64{ 0, 0, 0, 1, 0, 0, 1, 1, 0, 0, 1, 0, 0, 0.5, 0 };
    try testing.expectError(error.PeriodicNotClosed, Curve.init(testing.allocator, .{ .degree = 1, .n_vertices = 5, .vertex_dim = 3, .rational = false, .periodic = true, .closed = true, .vertices = &open, .knot_mult = &.{ 2, 1, 1, 1, 2 }, .knots = &.{ 0, 1, 2, 3, 4 } }));
    // The closed flag must match the end points.
    try testing.expectError(error.ClosedMismatch, Curve.init(testing.allocator, .{ .degree = 1, .n_vertices = 5, .vertex_dim = 3, .rational = false, .closed = false, .vertices = &ring, .knot_mult = &.{ 2, 1, 1, 1, 2 }, .knots = &.{ 0, 1, 2, 3, 4 } }));
}

test "periodic: an unclamped record is clamped and keeps its spline on the domain" {
    const a = testing.allocator;
    // Degree 3 on uniform knots -3..10: the domain is [0, 7], and the last 3 vertices repeat the first 3.
    var ring: [10 * 4]f64 = undefined;
    for (0..10) |i| {
        const ang = @as(f64, @floatFromInt(i % 7)) * 2 * std.math.pi / 7;
        const w: f64 = if (i % 7 == 2) 2 else 1;
        ring[4 * i ..][0..4].* = .{ @cos(ang) * w, @sin(ang) * w, 0.3 * w, w };
    }
    const mult = [_]u32{1} ** 14;
    var knots: [14]f64 = undefined;
    for (&knots, 0..) |*k, i| k.* = @as(f64, @floatFromInt(i)) - 3;
    const fields: CurveFields = .{ .degree = 3, .n_vertices = 10, .vertex_dim = 4, .rational = true, .closed = true, .vertices = &ring, .knot_mult = &mult, .knots = &knots };
    const open = try Curve.init(a, fields);
    defer open.deinit(a);
    var pf = fields;
    pf.periodic = true;
    const c = try Curve.init(a, pf);
    defer c.deinit(a);
    try testing.expect(c.basis.clamped());
    try testing.expectEqual(@as(usize, 10), c.basis.n);
    try testing.expectEqual([2]f64{ 0, 7 }, c.domain());
    for (0..71) |i| {
        const t = @as(f64, @floatFromInt(i)) / 10;
        const d = norm(sub(try c.eval(t), try open.eval(t)));
        try testing.expect(d < 1e-12);
    }

    // The same ring as the u direction of a surface with a clamped degree 1 v direction.
    var net: [10 * 2 * 4]f64 = undefined;
    for (0..10) |i| for (0..2) |j| {
        const q = ring[4 * i ..][0..4];
        net[4 * (2 * i + j) ..][0..4].* = .{ q[0], q[1], q[2] + @as(f64, @floatFromInt(j)) * q[3], q[3] };
    };
    const sf: SurfaceFields = .{ .u_degree = 3, .v_degree = 1, .n_u = 10, .n_v = 2, .vertex_dim = 4, .rational = true, .u_closed = true, .vertices = &net, .u_mult = &mult, .v_mult = &.{ 2, 2 }, .u_knots = &knots, .v_knots = &.{ 0, 1 } };
    const so = try Surface.init(a, sf);
    defer so.deinit(a);
    var ps = sf;
    ps.u_periodic = true;
    const sp = try Surface.init(a, ps);
    defer sp.deinit(a);
    try testing.expect(sp.bu.clamped());
    try testing.expectEqual(@as(usize, 10), sp.bu.n);
    for (0..71) |i| for ([_]f64{ 0, 0.4, 1 }) |v| {
        const u = @as(f64, @floatFromInt(i)) / 10;
        try testing.expect(norm(sub(try sp.eval(u, v), try so.eval(u, v))) < 1e-12);
    };

    // The v direction of the transposed net.
    var tnet: [10 * 2 * 4]f64 = undefined;
    for (0..10) |i| for (0..2) |j| {
        tnet[4 * (10 * j + i) ..][0..4].* = net[4 * (2 * i + j) ..][0..4].*;
    };
    const tf: SurfaceFields = .{ .u_degree = 1, .v_degree = 3, .n_u = 2, .n_v = 10, .vertex_dim = 4, .rational = true, .v_periodic = true, .vertices = &tnet, .u_mult = &.{ 2, 2 }, .v_mult = &mult, .u_knots = &.{ 0, 1 }, .v_knots = &knots };
    const st = try Surface.init(a, tf);
    defer st.deinit(a);
    try testing.expect(st.bv.clamped());
    for (0..71) |i| for ([_]f64{ 0, 0.4, 1 }) |v| {
        const u = @as(f64, @floatFromInt(i)) / 10;
        try testing.expect(norm(sub(try st.eval(v, u), try so.eval(u, v))) < 1e-12);
    };
}

test "refusal: invalid fields return their reason codes" {
    const a = testing.allocator;
    const net = [12]f64{ 0, 0, 0, 0, 1, 0, 1, 0, 0, 1, 1, 1 };
    var f = bilinearFields(&net);
    f.u_degree = 0;
    try testing.expectError(error.DegreeZero, Surface.init(a, f));
    f = bilinearFields(&net);
    f.u_degree = 16;
    try testing.expectError(error.DegreeTooHigh, Surface.init(a, f));
    f = bilinearFields(&net);
    f.u_degree = 2;
    try testing.expectError(error.TooFewVertices, Surface.init(a, f));
    f = bilinearFields(&net);
    f.vertex_dim = 4;
    try testing.expectError(error.VertexDim, Surface.init(a, f));
    f = bilinearFields(&net);
    f.vertices = net[0..9];
    try testing.expectError(error.VertexCount, Surface.init(a, f));
    f = bilinearFields(&net);
    f.u_knots = &.{ 0, 1, 2 };
    try testing.expectError(error.KnotCount, Surface.init(a, f));
    f = bilinearFields(&net);
    f.u_knots = &.{ 1, 1 };
    try testing.expectError(error.KnotOrder, Surface.init(a, f));
    f = bilinearFields(&net);
    f.u_knots = &.{ 0, std.math.inf(f64) };
    try testing.expectError(error.KnotNonfinite, Surface.init(a, f));
    f = bilinearFields(&net);
    f.u_mult = &.{ 3, 2 };
    try testing.expectError(error.KnotMultiplicity, Surface.init(a, f));
    f = bilinearFields(&net);
    f.u_mult = &.{ 1, 2 };
    try testing.expectError(error.KnotSum, Surface.init(a, f));
    f = bilinearFields(&net);
    f.u_closed = true;
    try testing.expectError(error.ClosedMismatch, Surface.init(a, f));
    var bad = net;
    bad[4] = std.math.nan(f64);
    f = bilinearFields(&bad);
    try testing.expectError(error.VertexNonfinite, Surface.init(a, f));
    const flat = [12]f64{ 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1 };
    try testing.expectError(error.Degenerate, Surface.init(a, bilinearFields(&flat)));
    // Weights.
    var buf: [12]f64 = undefined;
    var c = quarter(.homogeneous, &buf);
    buf[7] = 0;
    try testing.expectError(error.WeightNonpositive, Curve.init(a, c));
    c = quarter(.homogeneous, &buf);
    buf[7] = -0.5;
    try testing.expectError(error.WeightNonpositive, Curve.init(a, c));
    c = quarter(.homogeneous, &buf);
    buf[7] = std.math.inf(f64);
    try testing.expectError(error.VertexNonfinite, Curve.init(a, c));
    // Overflow in the result.
    const huge = [_]f64{ 0, 0, 0, std.math.floatMax(f64), 0, 0, -std.math.floatMax(f64), 0, 0 };
    try testing.expectError(error.VertexNonfinite, Curve.init(a, .{ .degree = 2, .n_vertices = 3, .vertex_dim = 3, .rational = false, .vertices = &huge, .knot_mult = &.{ 3, 3 }, .knots = &.{ 0, 1 } }));
    // Domain checks on a valid surface.
    const s = try Surface.init(a, bilinearFields(&net));
    defer s.deinit(a);
    try testing.expectError(error.OutsideDomain, s.eval(-1e-12, 0.5));
    try testing.expectError(error.OutsideDomain, s.eval(0.5, 1 + 1e-12));
    try testing.expectError(error.OutsideDomain, s.grid(a, .{}, .{ .u0 = 0, .u1 = 1.5, .v0 = 0, .v1 = 1 }, 1, 1, 100));
    try testing.expectError(error.EmptyDomain, s.grid(a, .{}, .{ .u0 = 0.5, .u1 = 0.5, .v0 = 0, .v1 = 1 }, 1, 1, 100));
    try testing.expectError(error.TooManyPoints, s.grid(a, .{}, s.domain(), 100, 100, 1000));
    try testing.expectError(error.TooManyPoints, s.mesh(a, .{}, s.domain(), .{ .tol = 1e-15 }));
    try testing.expectEqualStrings("knot_sum", reason(error.KnotSum));
    try testing.expectEqual(Category.missing_topology, category(error.TrimNotRectangle));
    try testing.expectEqual(Category.missing_decoder, category(error.PeriodicNotClosed));
}

test "mesh: a rational surface that needs more points than allowed is refused, or with best_effort meshed at the last grid within them" {
    const w = @sqrt(0.5);
    const net = [_]f64{ 2, 0, 0, 1, 2, 0, 5, 1, 2 * w, 2 * w, 0, w, 2 * w, 2 * w, 5 * w, w, 0, 2, 0, 1, 0, 2, 5, 1 };
    const s = try Surface.init(testing.allocator, .{
        .u_degree = 2,
        .v_degree = 1,
        .n_u = 3,
        .n_v = 2,
        .vertex_dim = 4,
        .rational = true,
        .vertices = &net,
        .u_mult = &.{ 3, 3 },
        .v_mult = &.{ 2, 2 },
        .u_knots = &.{ 0, 1 },
        .v_knots = &.{ 0, 1 },
    });
    defer s.deinit(testing.allocator);
    try testing.expectError(error.ToleranceNotReached, s.mesh(testing.allocator, .{}, s.domain(), .{ .tol = 1e-9, .max_points = 100 }));
    // With best_effort the last grid within the limit is returned. Its deviation is the
    // sampled one, above the tolerance, and finer grids reach a smaller one.
    const m = try s.mesh(testing.allocator, .{}, s.domain(), .{ .tol = 1e-9, .max_points = 100, .best_effort = true });
    defer m.deinit(testing.allocator);
    try testing.expect(m.pts.len > 4 and m.pts.len <= 100);
    try testing.expect(m.tris.len > 0);
    try testing.expect(m.deviation > 1e-9);
    try testing.expectEqual(Bound.sampled, m.bound);
    const coarse = try s.mesh(testing.allocator, .{}, s.domain(), .{ .tol = 1e-9, .max_points = 20, .best_effort = true });
    defer coarse.deinit(testing.allocator);
    try testing.expect(coarse.pts.len < m.pts.len);
    try testing.expect(coarse.deviation > m.deviation);
}

test "trim: an iso rectangle loop is accepted and other loops are refused" {
    const a = testing.allocator;
    const net = [12]f64{ 0, 0, 0, 0, 1, 0, 1, 0, 0, 1, 1, 1 };
    const s = try Surface.init(a, bilinearFields(&net));
    defer s.deinit(a);
    const S = struct {
        fn p(u: f64, v: f64) V3 {
            return .{ u, v, u * v };
        }
    };
    // Full domain, counter-clockwise, with a mid-side point.
    const full = [_]V3{ S.p(0, 0), S.p(0.5, 0), S.p(1, 0), S.p(1, 1), S.p(0, 1) };
    const t = try rectTrim(s, .{}, &.{&full}, 1e-9);
    try testing.expectEqual(Rect{ .u0 = 0, .u1 = 1, .v0 = 0, .v1 = 1 }, t.rect);
    try testing.expect(!t.clockwise);
    // A sub-rectangle, clockwise.
    const sub_r = [_]V3{ S.p(0.25, 0.5), S.p(0.25, 0.75), S.p(0.75, 0.75), S.p(0.75, 0.5) };
    const t2 = try rectTrim(s, .{}, &.{&sub_r}, 1e-9);
    try testing.expectApproxEqAbs(0.25, t2.rect.u0, 1e-12);
    try testing.expectApproxEqAbs(0.75, t2.rect.v1, 1e-12);
    try testing.expect(t2.clockwise);
    // A triangle in the domain: the corner (1,1) is missing.
    const tri = [_]V3{ S.p(0, 0), S.p(1, 0), S.p(0, 1), S.p(0, 0.5) };
    try testing.expectError(error.TrimNotRectangle, rectTrim(s, .{}, &.{&tri}, 1e-9));
    // A loop that turns back.
    const back = [_]V3{ S.p(0, 0), S.p(1, 0), S.p(1, 1), S.p(0, 1), S.p(1, 1), S.p(0.5, 1) };
    try testing.expectError(error.TrimNotRectangle, rectTrim(s, .{}, &.{&back}, 1e-9));
    // A point off the surface.
    const off = [_]V3{ S.p(0, 0), S.p(1, 0), .{ 1, 1, 2 }, S.p(0, 1) };
    try testing.expectError(error.TrimOffSurface, rectTrim(s, .{}, &.{&off}, 1e-6));
    // A hole.
    try testing.expectError(error.TrimLoops, rectTrim(s, .{}, &.{ &full, &sub_r }, 1e-9));
}

/// A full circle of radius 1 in u (9 homogeneous rational quadratic vertices) swept along
/// z from 0 to 2 in v. The surface is closed in u.
fn cylinderNet() [72]f64 {
    const w = @sqrt(0.5);
    const xy = [9][3]f64{ .{ 1, 0, 1 }, .{ 1, 1, w }, .{ 0, 1, 1 }, .{ -1, 1, w }, .{ -1, 0, 1 }, .{ -1, -1, w }, .{ 0, -1, 1 }, .{ 1, -1, w }, .{ 1, 0, 1 } };
    var net: [72]f64 = undefined;
    for (xy, 0..) |c, i| for (0..2) |j| {
        const z: f64 = @floatFromInt(2 * j);
        net[(i * 2 + j) * 4 ..][0..4].* = .{ c[2] * c[0], c[2] * c[1], c[2] * z, c[2] };
    };
    return net;
}

fn cylinderFields(net: *const [72]f64) SurfaceFields {
    return .{
        .u_degree = 2,
        .v_degree = 1,
        .n_u = 9,
        .n_v = 2,
        .vertex_dim = 4,
        .rational = true,
        .u_closed = true,
        .vertices = net,
        .u_mult = &.{ 3, 2, 2, 2, 3 },
        .v_mult = &.{ 2, 2 },
        .u_knots = &.{ 0, 0.25, 0.5, 0.75, 1 },
        .v_knots = &.{ 0, 1 },
    };
}

/// 32 points of the unit circle at height z, by increasing angle when `up`.
fn circle(z: f64, up: bool) [32]V3 {
    var r: [32]V3 = undefined;
    for (&r, 0..) |*p, k| {
        const a = 2 * std.math.pi * @as(f64, @floatFromInt(if (up) k else 32 - k)) / 32;
        p.* = .{ @cos(a), @sin(a), z };
    }
    return r;
}

test "band: two rings on a surface closed in u bound the band between them" {
    const a = testing.allocator;
    const net = cylinderNet();
    const s = try Surface.init(a, cylinderFields(&net));
    defer s.deinit(a);
    try testing.expect(s.closed_u and !s.closed_v);
    const bottom_up = circle(0, true);
    const top_down = circle(2, false);
    const d = try faceDomain(s, .{}, &.{ &bottom_up, &top_down }, null, 1e-9);
    try testing.expectEqual(DomainKind.band, d.kind);
    try testing.expectEqual(s.domain(), d.rect);
    try testing.expect(!d.clockwise);
    // Both rings reversed: the same band, clockwise.
    const bottom_down = circle(0, false);
    const top_up = circle(2, true);
    try testing.expect((try bandTrim(s, .{}, &.{ &top_up, &bottom_down }, 1e-9)).clockwise);
    // A ring at mid height bounds the upper half.
    const mid = circle(1, true);
    const half = try bandTrim(s, .{}, &.{ &mid, &top_down }, 1e-9);
    try testing.expectApproxEqAbs(0.5, half.rect.v0, 1e-12);
    // Both rings in the same direction, both on one line, and a ring that leaves its line.
    try testing.expectError(error.TrimNotBand, bandTrim(s, .{}, &.{ &bottom_up, &top_up }, 1e-9));
    try testing.expectError(error.TrimNotBand, bandTrim(s, .{}, &.{ &bottom_up, &bottom_down }, 1e-9));
    var bent = bottom_up;
    bent[5][2] = 1;
    try testing.expectError(error.TrimNotBand, bandTrim(s, .{}, &.{ &bent, &top_down }, 1e-9));
    // Half a turn per ring.
    try testing.expectError(error.TrimNotBand, bandTrim(s, .{}, &.{ bottom_up[0..17], top_down[0..17] }, 1e-9));
    // A surface closed in neither direction.
    const flat = [12]f64{ 0, 0, 0, 0, 1, 0, 1, 0, 0, 1, 1, 1 };
    const sq = try Surface.init(a, bilinearFields(&flat));
    defer sq.deinit(a);
    try testing.expectError(error.TrimLoops, faceDomain(sq, .{}, &.{ &bottom_up, &top_down }, null, 1e-9));
    // The band mesh meets the tolerance. The rulings along v are straight, so v stays at one part.
    const m = try s.meshDomain(a, .{}, d, .{ .tol = 1e-3 });
    defer m.deinit(a);
    try testing.expect(m.deviation <= 1e-3);
    try testing.expectEqual(@as(usize, 1), m.seg[1]);
    for (m.pts) |p| try testing.expectApproxEqAbs(1, @sqrt(p[0] * p[0] + p[1] * p[1]), 1e-14);
}

fn uvArea(m: Mesh) f64 {
    var area: f64 = 0;
    for (m.tris) |t| {
        const p = m.uv[t[0]];
        const q = m.uv[t[1]];
        const r = m.uv[t[2]];
        area += ((q[0] - p[0]) * (r[1] - p[1]) - (r[0] - p[0]) * (q[1] - p[1])) / 2;
    }
    return area;
}

test "cut: a plane through two corners keeps the triangle on one side" {
    // S(u,v) = (u, v, uv). The plane x + y = 1 meets the cell on u + v = 1, through the
    // corners (1,0) and (0,1). The loop keeps the half with u + v <= 1.
    const a = testing.allocator;
    const net = [12]f64{ 0, 0, 0, 0, 1, 0, 1, 0, 0, 1, 1, 1 };
    const s = try Surface.init(a, bilinearFields(&net));
    defer s.deinit(a);
    const plane = Plane{ .p = .{ 0.5, 0.5, 0 }, .n = .{ 1, 1, 0 } };
    const loop = [_]V3{ .{ 0, 0, 0 }, .{ 1, 0, 0 }, .{ 0.75, 0.25, 0.1875 }, .{ 0.5, 0.5, 0.25 }, .{ 0.25, 0.75, 0.1875 }, .{ 0, 1, 0 } };
    const d = try faceDomain(s, .{}, &.{&loop}, plane, 1e-9);
    try testing.expectEqual(DomainKind.plane_cut, d.kind);
    try testing.expect(!d.clockwise);
    try testing.expectEqual(@as(f64, -1), d.cut.?.keep);
    for ([4]f64{ -@sqrt(0.5), 0, @sqrt(0.5), 0 }, d.cut.?.corner) |want, got| try testing.expectApproxEqAbs(want, got, 1e-15);
    const m = try s.meshDomain(a, .{}, d, .{ .tol = 1e-3 });
    defer m.deinit(a);
    try testing.expectEqual(Bound.sampled, m.bound);
    try testing.expect(m.deviation <= 1e-3);
    try testing.expectApproxEqAbs(0.5, uvArea(m), 1e-12);
    for (m.pts, m.uv) |p, q| {
        try testing.expect(q[0] + q[1] <= 1 + 1e-12);
        try testing.expectApproxEqAbs(q[0] * q[1], p[2], 1e-15);
    }
    // The reversed loop is clockwise.
    var rev: [loop.len]V3 = undefined;
    for (&rev, 0..) |*p, k| p.* = loop[loop.len - 1 - k];
    try testing.expect((try planeTrim(s, .{}, &rev, plane, 1e-9)).clockwise);
}

test "cut: the plane z = 1/4 cuts the twisted patch along the hyperbola uv = 1/4" {
    const a = testing.allocator;
    const net = [12]f64{ 0, 0, 0, 0, 1, 0, 1, 0, 0, 1, 1, 1 };
    const s = try Surface.init(a, bilinearFields(&net));
    defer s.deinit(a);
    const plane = Plane{ .p = .{ 0, 0, 0.25 }, .n = .{ 0, 0, 2 } };
    // Keep uv >= 1/4: (1, 1/4) -> (1, 1) -> (1/4, 1), then the arc back to (1, 1/4).
    var loop: [19]V3 = undefined;
    loop[0] = .{ 1, 0.25, 0.25 };
    loop[1] = .{ 1, 1, 1 };
    for (0..17) |k| {
        const u = 0.25 + 0.75 * @as(f64, @floatFromInt(k)) / 16;
        loop[2 + k] = .{ u, 0.25 / u, 0.25 };
    }
    // loop[18] repeats loop[0]. Drop it.
    const d = try planeTrim(s, .{}, loop[0..18], plane, 1e-9);
    try testing.expectEqual(@as(f64, 1), d.cut.?.keep);
    try testing.expect(!d.clockwise);
    const m = try s.meshDomain(a, .{}, d, .{ .tol = 1e-4 });
    defer m.deinit(a);
    try testing.expect(m.deviation <= 1e-4);
    // Area of uv >= 1/4 in the unit square: 3/4 - ln(4)/4. Chords cut inside the arc.
    const exact = 0.75 - @log(@as(f64, 4)) / 4;
    const area = uvArea(m);
    try testing.expect(area <= exact + 1e-12);
    try testing.expect(area > exact - 1e-3);
    for (m.uv) |q| try testing.expect(q[0] * q[1] >= 0.25 - 1e-12);
    // The loop fixes the kept side. A reversed normal keeps the same region with keep = -1.
    const neg = try planeTrim(s, .{}, loop[0..18], .{ .p = plane.p, .n = .{ 0, 0, -1 } }, 1e-9);
    try testing.expectEqual(@as(f64, -1), neg.cut.?.keep);
    try testing.expectEqual([4]f64{ 0.25, 0.25, -0.75, 0.25 }, neg.cut.?.corner);
}

test "cut: unsupported cuts return their reason codes" {
    const a = testing.allocator;
    const net = [12]f64{ 0, 0, 0, 0, 1, 0, 1, 0, 0, 1, 1, 1 };
    const s = try Surface.init(a, bilinearFields(&net));
    defer s.deinit(a);
    const full = [_]V3{ .{ 0, 0, 0 }, .{ 1, 0, 0 }, .{ 1, 1, 1 }, .{ 0, 1, 0 } };
    // The plane misses the cell.
    try testing.expectError(error.TrimNotPlaneCut, planeTrim(s, .{}, &full, .{ .p = .{ 0, 0, 5 }, .n = .{ 0, 0, 1 } }, 1e-9));
    // The plane holds the side v = 0.
    try testing.expectError(error.TrimNotPlaneCut, planeTrim(s, .{}, &full, .{ .p = .{ 0, 0, 0 }, .n = .{ 0, 1, 0 } }, 1e-9));
    // The full rectangle is no plane-cut loop.
    try testing.expectError(error.TrimNotPlaneCut, planeTrim(s, .{}, &full, .{ .p = .{ 0.5, 0.5, 0 }, .n = .{ 1, 1, 0 } }, 1e-9));
    // A saddle S = (u, v, (u - 1/2)(v - 1/2)) meets z = 0 at four perimeter points.
    const saddle = [12]f64{ 0, 0, 0.25, 0, 1, -0.25, 1, 0, -0.25, 1, 1, 0.25 };
    const sd = try Surface.init(a, bilinearFields(&saddle));
    defer sd.deinit(a);
    try testing.expectError(error.TrimNotPlaneCut, planeTrim(sd, .{}, &full, .{ .p = .{ 0, 0, 0 }, .n = .{ 0, 0, 1 } }, 1e-9));
    // A rational surface.
    const cyl = cylinderNet();
    const c = try Surface.init(a, cylinderFields(&cyl));
    defer c.deinit(a);
    try testing.expectError(error.TrimCutSurface, faceDomain(c, .{}, &.{&full}, .{ .p = .{ 0, 0, 1 }, .n = .{ 0, 0, 1 } }, 1e-9));
    // Three loops.
    try testing.expectError(error.TrimLoops, faceDomain(s, .{}, &.{ &full, &full, &full }, null, 1e-9));
    try testing.expectEqualStrings("trim_not_plane_cut", reason(error.TrimNotPlaneCut));
    try testing.expectEqual(Category.missing_topology, category(error.TrimCutSurface));
}

test "alloc: every allocation failure frees what was taken" {
    const net = [12]f64{ 0, 0, 0, 0, 1, 0, 1, 0, 0, 1, 1, 1 };
    const T = struct {
        fn run(a: Allocator, n: *const [12]f64) !void {
            var f = bilinearFields(n);
            f.order = .u_fastest;
            const s = try Surface.init(a, f);
            defer s.deinit(a);
            const m = try s.mesh(a, Place.xt(.{ 1, 2, 3 }), s.domain(), .{ .tol = 10 });
            defer m.deinit(a);
            const loop = [_]V3{ .{ 0, 0, 0 }, .{ 1, 0, 0 }, .{ 0.5, 0.5, 0.25 }, .{ 0, 1, 0 } };
            const d = try planeTrim(s, .{}, &loop, .{ .p = .{ 0.5, 0.5, 0 }, .n = .{ 1, 1, 0 } }, 1e-9);
            const cm = try s.meshDomain(a, .{}, d, .{ .tol = 0.05 });
            defer cm.deinit(a);
            const cyl = cylinderNet();
            const cy = try Surface.init(a, cylinderFields(&cyl));
            defer cy.deinit(a);
            const r0 = circle(0, true);
            const r2 = circle(2, false);
            const bd = try faceDomain(cy, .{}, &.{ &r0, &r2 }, null, 1e-9);
            const bm = try cy.meshDomain(a, .{}, bd, .{ .tol = 0.01 });
            defer bm.deinit(a);
            var buf: [12]f64 = undefined;
            const c = try Curve.init(a, quarter(.homogeneous, &buf));
            defer c.deinit(a);
            var ts: []f64 = undefined;
            const pl = try c.polyline(a, .{}, 3, &ts);
            a.free(pl);
            a.free(ts);
            const p2 = try c.polyline(a, .{}, 3, null);
            a.free(p2);
        }
    };
    try testing.checkAllAllocationFailures(testing.allocator, T.run, .{&net});
}

/// The largest |S(x) - L(x)| over an n-step barycentric grid of every triangle, where L is
/// the triangle point at the same parameter x.
fn denseSameParam(s: Surface, place: Place, m: Mesh, n: usize) !f64 {
    var worst: f64 = 0;
    const fnn: f64 = @floatFromInt(n);
    for (m.tris) |t| for (0..n + 1) |i| for (0..n + 1 - i) |j| {
        const l = [3]f64{ @as(f64, @floatFromInt(i)) / fnn, @as(f64, @floatFromInt(j)) / fnn, @as(f64, @floatFromInt(n - i - j)) / fnn };
        var uv: [2]f64 = .{ 0, 0 };
        var lin: V3 = .{ 0, 0, 0 };
        for (0..3) |k| {
            uv = .{ uv[0] + l[k] * m.uv[t[k]][0], uv[1] + l[k] * m.uv[t[k]][1] };
            lin = add(lin, scl(m.pts[t[k]], l[k]));
        }
        worst = @max(worst, norm(sub(place.apply(try s.eval(uv[0], uv[1])), lin)));
    };
    return worst;
}

/// `denseSameParam` for a mesh from `Surface.mesh` with no dropped triangle. The n-step
/// barycentric grids of the two triangles of a grid cell are the (n + 1) x (n + 1) lattice of
/// the cell. Each lattice u gets one basis row and one sum over the net rows, so a point costs
/// one sum over q + 1 columns.
fn denseLattice(s: Surface, place: Place, m: Mesh, n: usize) !f64 {
    const a = testing.allocator;
    var nv: usize = 1;
    while (nv < m.uv.len and m.uv[nv][0] == m.uv[0][0]) nv += 1;
    const nu = m.uv.len / nv;
    const fnn: f64 = @floatFromInt(n);
    const rv = try a.alloc(Basis.Row, (nv - 1) * (n + 1));
    defer a.free(rv);
    for (0..nv - 1) |j| for (0..n + 1) |ib| {
        const va = m.uv[j][1];
        rv[j * (n + 1) + ib] = try s.bv.row(va + (m.uv[j + 1][1] - va) * @as(f64, @floatFromInt(ib)) / fnn);
    };
    const col = try a.alloc(@Vector(4, f64), s.bv.n);
    defer a.free(col);
    var worst: f64 = 0;
    for (0..nu - 1) |i| for (0..n + 1) |ia| {
        const ua = m.uv[i * nv][0];
        const fa = @as(f64, @floatFromInt(ia)) / fnn;
        const ru = try s.bu.row(ua + (m.uv[(i + 1) * nv][0] - ua) * fa);
        for (col, 0..) |*c, jj| {
            c.* = @splat(0);
            for (0..s.bu.degree + 1) |ii| {
                const h: @Vector(4, f64) = s.h[(ru.k - s.bu.degree + ii) * s.bv.n + jj];
                c.* += @as(@Vector(4, f64), @splat(ru.n[0][ii])) * h;
            }
        }
        for (0..nv - 1) |j| for (0..n + 1) |ib| {
            const r = &rv[j * (n + 1) + ib];
            var w: @Vector(4, f64) = @splat(0);
            for (0..s.bv.degree + 1) |jj| w += @as(@Vector(4, f64), @splat(r.n[0][jj])) * col[r.k - s.bv.degree + jj];
            const p = place.apply(.{ w[0] / w[3], w[1] / w[3], w[2] / w[3] });
            const fb = @as(f64, @floatFromInt(ib)) / fnn;
            const p00 = m.pts[i * nv + j];
            const p10 = m.pts[(i + 1) * nv + j];
            const p01 = m.pts[i * nv + j + 1];
            const p11 = m.pts[(i + 1) * nv + j + 1];
            const l = if (fa >= fb)
                add(add(p00, scl(sub(p10, p00), fa)), scl(sub(p11, p10), fb))
            else
                add(add(p00, scl(sub(p01, p00), fb)), scl(sub(p11, p01), fa));
            worst = @max(worst, norm(sub(p, l)));
        };
    };
    return worst;
}

test "proved: the bound of z = k·u² equals the closed-form sag k·h²/4 and the samples reach it" {
    const k = 3.0;
    // Quadratic Bezier in u: x = u, z = k·u². Linear in v: y = v.
    const net = [_]f64{ 0, 0, 0, 0, 1, 0, 0.5, 0, 0, 0.5, 1, 0, 1, 0, k, 1, 1, k };
    const s = try Surface.init(testing.allocator, .{
        .u_degree = 2,
        .v_degree = 1,
        .n_u = 3,
        .n_v = 2,
        .vertex_dim = 3,
        .rational = false,
        .vertices = &net,
        .u_mult = &.{ 3, 3 },
        .v_mult = &.{ 2, 2 },
        .u_knots = &.{ 0, 1 },
        .v_knots = &.{ 0, 1 },
    });
    defer s.deinit(testing.allocator);
    const m = try s.mesh(testing.allocator, .{}, s.domain(), .{ .tol = 1e-3 });
    defer m.deinit(testing.allocator);
    const h = 1 / @as(f64, @floatFromInt(m.seg[0]));
    // The chord of k·u² over a step h sags k·h²/4 at the step midpoint.
    try testing.expectApproxEqRel(k * h * h / 4, m.proved.?, 1e-12);
    // The samples take in the step midpoint, so the sampled figure is the sag itself.
    try testing.expectApproxEqRel(m.proved.?, m.deviation, 1e-12);
    try testing.expect(m.deviation <= stop_share * 1e-3);
    try testing.expect(try denseSameParam(s, .{}, m, 16) <= m.proved.? * (1 + 1e-12));
}

test "proved: a rational cylinder of radius 1000 mm: the samples reach the dense sag and the bound holds it" {
    const a = testing.allocator;
    const net = cylinderNet();
    const s = try Surface.init(a, cylinderFields(&net));
    defer s.deinit(a);
    const place = Place{ .scale = 1000 };
    const m = try s.mesh(a, place, s.domain(), .{ .tol = 5e-3 });
    defer m.deinit(a);
    try testing.expectEqual(Bound.sampled, m.bound);
    try testing.expect(m.deviation <= 5e-3);
    // Closed form: the distance from a triangle point to the cylinder of radius 1000.
    var radial: f64 = 0;
    for (m.tris) |t| for (0..17) |i| for (0..17 - i) |j| {
        const l = [3]f64{ @as(f64, @floatFromInt(i)) / 16, @as(f64, @floatFromInt(j)) / 16, @as(f64, @floatFromInt(16 - i - j)) / 16 };
        var p: V3 = .{ 0, 0, 0 };
        for (0..3) |c| p = add(p, scl(m.pts[t[c]], l[c]));
        radial = @max(radial, 1000 - @sqrt(p[0] * p[0] + p[1] * p[1]));
    };
    const dense = try denseSameParam(s, place, m, 16);
    // The sag of the u chords peaks on the half-lines that the samples take in.
    try testing.expect(dense <= m.deviation * (1 + 1e-9));
    try testing.expect(dense + 1e-9 >= radial);
    try testing.expect(m.proved.? >= dense);
}

/// A whole rational sphere of radius `r` about `c`: u runs once around z from the +x seam,
/// v from the south pole to the north pole. The caller frees it.
fn testSphere(a: Allocator, c: V3, r: f64) !Surface {
    const h = @sqrt(0.5);
    // Circle in xy and half circle in (radius, z), each with its weights.
    const cu = [9][3]f64{ .{ 1, 0, 1 }, .{ 1, 1, h }, .{ 0, 1, 1 }, .{ -1, 1, h }, .{ -1, 0, 1 }, .{ -1, -1, h }, .{ 0, -1, 1 }, .{ 1, -1, h }, .{ 1, 0, 1 } };
    const cv = [5][3]f64{ .{ 0, -1, 1 }, .{ 1, -1, h }, .{ 1, 0, 1 }, .{ 1, 1, h }, .{ 0, 1, 1 } };
    var net: [9 * 5 * 4]f64 = undefined;
    for (cu, 0..) |pu, i| for (cv, 0..) |pv, j| {
        const w = pu[2] * pv[2];
        const p = V3{ c[0] + r * pv[0] * pu[0], c[1] + r * pv[0] * pu[1], c[2] + r * pv[1] };
        net[(i * 5 + j) * 4 ..][0..4].* = .{ w * p[0], w * p[1], w * p[2], w };
    };
    return Surface.init(a, .{
        .u_degree = 2,
        .v_degree = 2,
        .n_u = 9,
        .n_v = 5,
        .vertex_dim = 4,
        .rational = true,
        .u_closed = true,
        .vertices = &net,
        .u_mult = &.{ 3, 2, 2, 2, 3 },
        .v_mult = &.{ 3, 2, 3 },
        .u_knots = &.{ 0, 0.25, 0.5, 0.75, 1 },
        .v_knots = &.{ 0, 0.5, 1 },
    });
}

test "init: two sides that are each one point are poles, not a seam" {
    const a = testing.allocator;
    const h = @sqrt(0.5);
    const cu = [9][3]f64{ .{ 1, 0, 1 }, .{ 1, 1, h }, .{ 0, 1, 1 }, .{ -1, 1, h }, .{ -1, 0, 1 }, .{ -1, -1, h }, .{ 0, -1, 1 }, .{ 1, -1, h }, .{ 1, 0, 1 } };
    const cv = [9][3]f64{ .{ -1, 0, 1 }, .{ -1, -1, h }, .{ 0, -1, 1 }, .{ 1, -1, h }, .{ 1, 0, 1 }, .{ 1, 1, h }, .{ 0, 1, 1 }, .{ -1, 1, h }, .{ -1, 0, 1 } };
    // A horn torus (major radius = minor) and a ring torus (major above minor), both whole,
    // the profile from its point nearest the axis.
    for ([_]f64{ 1, 3 }) |big| {
        var net: [324]f64 = undefined;
        for (cu, 0..) |pu, i| for (cv, 0..) |pv, j| {
            const w = pu[2] * pv[2];
            const rho = big + pv[0];
            net[(i * 9 + j) * 4 ..][0..4].* = .{ w * rho * pu[0], w * rho * pu[1], w * pv[1], w };
        };
        const horn = big == 1;
        const sr = Surface.init(a, .{ .u_degree = 2, .v_degree = 2, .n_u = 9, .n_v = 9, .vertex_dim = 4, .rational = true, .u_closed = true, .v_closed = !horn, .vertices = &net, .u_mult = &.{ 3, 2, 2, 2, 3 }, .v_mult = &.{ 3, 2, 2, 2, 3 }, .u_knots = &.{ 0, 0.25, 0.5, 0.75, 1 }, .v_knots = &.{ 0, 0.25, 0.5, 0.75, 1 } });
        try testing.expect(if (sr) |_| true else |_| false);
        const s = sr catch unreachable;
        defer s.deinit(a);
        // The horn torus is closed around its axis only; its profile ends are poles.
        try testing.expect(s.closed_u and s.closed_v == !horn);
    }
    // A sphere keeps its flags: closed in u, its 2 poles distinct points.
    const sp = try testSphere(a, .{ 0, 0, 0 }, 1);
    defer sp.deinit(a);
    try testing.expect(sp.closed_u and !sp.closed_v);
}

test "invert: points on a sphere near its poles and on its seam invert onto the sphere" {
    const a = testing.allocator;
    const c = V3{ 29, 16.5, 12.75 };
    const r = 7.5;
    const s = try testSphere(a, c, r);
    defer s.deinit(a);
    const place = Place{ .scale = 1, .offset = .{ 0, 0, 0 } };
    // Polar angles from the north and south poles, azimuths on and off the seam.
    for ([_]f64{ 0, 1e-6, 1e-4, 1e-3, 1e-2, 0.05, 0.2 }) |t| {
        for ([_]f64{ 0, 1e-9, 0.3, 1.5, std.math.pi, 6.2, 2 * std.math.pi - 1e-9 }) |az| {
            for ([_]f64{ 1, -1 }) |pole| {
                const p = V3{ c[0] + r * @sin(t) * @cos(az), c[1] + r * @sin(t) * @sin(az), c[2] + pole * r * @cos(t) };
                const iv = try invert(s, place, p);
                try testing.expect(iv.dist <= 1e-9);
            }
        }
    }
    // The equator on the seam and beside it.
    for ([_]f64{ 0, 1e-12, 1e-7, 2 * std.math.pi - 1e-7 }) |az| {
        const p = V3{ c[0] + r * @cos(az), c[1] + r * @sin(az), c[2] };
        try testing.expect((try invert(s, place, p)).dist <= 1e-9);
    }
}

test "invert: the pruned scan finds the nearest sample of the full scan" {
    const a = testing.allocator;
    // 9x8 bicubic net on nonuniform knots with a raised point and a heavy weight: 30 cells.
    var net: [9 * 8 * 4]f64 = undefined;
    for (0..9) |i| for (0..8) |j| {
        const w: f64 = if (i == 4 and j == 3) 25 else 1;
        const z: f64 = if (i == 6 and j == 5) 40 else @sin(@as(f64, @floatFromInt(i * 3 + j)));
        net[(i * 8 + j) * 4 ..][0..4].* = .{ w * @as(f64, @floatFromInt(i)), w * @as(f64, @floatFromInt(j)), w * z, w };
    };
    const s = try Surface.init(a, .{
        .u_degree = 3,
        .v_degree = 3,
        .n_u = 9,
        .n_v = 8,
        .vertex_dim = 4,
        .rational = true,
        .vertices = &net,
        .u_mult = &.{ 4, 1, 1, 1, 1, 1, 4 },
        .v_mult = &.{ 4, 1, 1, 1, 1, 4 },
        .u_knots = &.{ 0, 0.1, 0.3, 0.35, 0.6, 0.9, 1 },
        .v_knots = &.{ 0, 0.2, 0.5, 0.55, 0.8, 1 },
    });
    defer s.deinit(a);
    const place = Place{ .scale = 1e4, .offset = .{ 3e4, -2e4, 5e3 } };
    var prng = std.Random.DefaultPrng.init(7);
    const rnd = prng.random();
    for (0..200) |n| {
        const p: V3 = if (n % 2 == 0)
            place.apply(try s.eval(rnd.float(f64), rnd.float(f64)))
        else
            .{ (rnd.float(f64) * 12 - 2) * 1e4 - 3e4, (rnd.float(f64) * 11 - 2) * 1e4 + 2e4, (rnd.float(f64) * 50 - 5) * 1e4 - 5e3 };
        var best = std.math.inf(f64);
        var bu: f64 = 0;
        var bv: f64 = 0;
        var ki = s.bu.degree;
        while (ki < s.bu.n) : (ki += 1) {
            var kj = s.bv.degree;
            while (kj < s.bv.n) : (kj += 1) {
                if (s.bu.u[ki + 1] > s.bu.u[ki] and s.bv.u[kj + 1] > s.bv.u[kj]) try s.cellSamples(place, ki, kj, p, &best, &bu, &bv);
            }
        }
        try testing.expectEqual(Inverted{ .u = bu, .v = bv, .dist = best }, try nearestSample(s, place, p));
    }
}

test "invert: a tie between two cells keeps the sample of the first cell" {
    const a = testing.allocator;
    // A tent along u with its ridge at x = 0.8. The point lies under x = 1, so the box of the
    // second cell is nearest, and the corners u = 0 and u = 2 are equally near.
    const net = [_]f64{ 0, 0, 0, 0, 1, 0, 0.8, 0, 1, 0.8, 1, 1, 2, 0, 0, 2, 1, 0 };
    const s = try Surface.init(a, .{
        .u_degree = 1,
        .v_degree = 1,
        .n_u = 3,
        .n_v = 2,
        .vertex_dim = 3,
        .rational = false,
        .vertices = &net,
        .u_mult = &.{ 2, 1, 2 },
        .v_mult = &.{ 2, 2 },
        .u_knots = &.{ 0, 1, 2 },
        .v_knots = &.{ 0, 1 },
    });
    defer s.deinit(a);
    const p = V3{ 1, 0.5, -10 };
    try testing.expect(s.cellBound(.{}, 2, 1, p).? < s.cellBound(.{}, 1, 1, p).?);
    try testing.expectEqual(Inverted{ .u = 0, .v = 0.5, .dist = @sqrt(101.0) }, try nearestSample(s, .{}, p));
}

test "proved: an adversarial bicubic bump and a heavy weight stay under the bound" {
    const a = testing.allocator;
    // 6x5 bicubic net on nonuniform knots, one control point raised 40 units, one weight 25.
    var net: [6 * 5 * 4]f64 = undefined;
    for (0..6) |i| for (0..5) |j| {
        const w: f64 = if (i == 2 and j == 3) 25 else 1;
        const z: f64 = if (i == 3 and j == 1) 40 else 0.1 * @as(f64, @floatFromInt(i * j));
        net[(i * 5 + j) * 4 ..][0..4].* = .{ w * @as(f64, @floatFromInt(i)), w * @as(f64, @floatFromInt(j)), w * z, w };
    };
    const s = try Surface.init(a, .{
        .u_degree = 3,
        .v_degree = 3,
        .n_u = 6,
        .n_v = 5,
        .vertex_dim = 4,
        .rational = true,
        .vertices = &net,
        .u_mult = &.{ 4, 1, 1, 4 },
        .v_mult = &.{ 4, 1, 4 },
        .u_knots = &.{ 0, 0.1, 0.7, 1 },
        .v_knots = &.{ 0, 0.85, 1 },
    });
    defer s.deinit(a);
    for ([_]f64{ 0.5, 0.05, 0.01 }) |tol| {
        const m = try s.mesh(a, .{}, s.domain(), .{ .tol = tol });
        defer m.deinit(a);
        try testing.expectEqual(@as(usize, 0), m.dropped);
        const dense = try denseLattice(s, .{}, m, 12);
        if (tol == 0.5) try testing.expectApproxEqAbs(try denseSameParam(s, .{}, m, 12), dense, 1e-12);
        try testing.expect(m.proved.? >= dense);
        try testing.expect(m.proved.? >= m.deviation);
    }
}

test "proved: a triangle across a C0 knot has no bound and one across a C1 knot has one" {
    const a = testing.allocator;
    const net = cylinderNet();
    const s = try Surface.init(a, cylinderFields(&net));
    defer s.deinit(a);
    const c = try Curvature.init(a, s, .{});
    defer c.deinit(a);
    // Knot 0.25 has multiplicity 2 = degree: the parameterization is C0 there.
    try testing.expectEqual(@as(?f64, null), c.triangle(.{ .{ 0.2, 0 }, .{ 0.3, 0 }, .{ 0.3, 1 } }));
    // A triangle that ends on the knot stays in the span below it.
    try testing.expect(c.triangle(.{ .{ 0.2, 0 }, .{ 0.25, 0 }, .{ 0.25, 1 } }) != null);
    try testing.expect(c.triangle(.{ .{ 0.25, 0 }, .{ 0.3, 0 }, .{ 0.3, 1 } }) != null);
    // A cubic with simple interior knots is C2 across them.
    var cn: [5 * 2 * 3]f64 = undefined;
    for (0..5) |i| for (0..2) |j| {
        const fi: f64 = @floatFromInt(i);
        cn[(i * 2 + j) * 3 ..][0..3].* = .{ fi, @floatFromInt(j), fi * fi };
    };
    const cub = try Surface.init(a, .{ .u_degree = 3, .v_degree = 1, .n_u = 5, .n_v = 2, .vertex_dim = 3, .rational = false, .vertices = &cn, .u_mult = &.{ 4, 1, 4 }, .v_mult = &.{ 2, 2 }, .u_knots = &.{ 0, 0.5, 1 }, .v_knots = &.{ 0, 1 } });
    defer cub.deinit(a);
    const cc2 = try Curvature.init(a, cub, .{});
    defer cc2.deinit(a);
    try testing.expect(cc2.triangle(.{ .{ 0.4, 0 }, .{ 0.6, 0 }, .{ 0.6, 1 } }) != null);
}

test "proved: a bilinear mesh repeats its exact bound and a plane cut has none" {
    const a = testing.allocator;
    const net = [12]f64{ 0, 0, 0, 0, 1, 0, 1, 0, 0, 1, 1, 1 };
    const s = try Surface.init(a, bilinearFields(&net));
    defer s.deinit(a);
    const m = try s.mesh(a, .{}, s.domain(), .{ .tol = 0.01 });
    defer m.deinit(a);
    try testing.expectEqual(@as(?f64, m.deviation), m.proved);
    const loop = [_]V3{ .{ 0, 0, 0 }, .{ 1, 0, 0 }, .{ 0.5, 0.5, 0.25 }, .{ 0, 1, 0 } };
    const d = try planeTrim(s, .{}, &loop, .{ .p = .{ 0.5, 0.5, 0 }, .n = .{ 1, 1, 0 } }, 1e-9);
    const cm = try s.meshDomain(a, .{}, d, .{ .tol = 0.05 });
    defer cm.deinit(a);
    try testing.expectEqual(@as(?f64, null), cm.proved);
    try testing.expectEqual(d.max_dist, cm.max_dist);
}

test "refusal: association errors have reason codes in missing_topology" {
    const es = [_]Error{ error.TrimNullCurve, error.TrimUnsupportedCurve, error.TrimNoRecord, error.TrimAmbiguous, error.TrimShared, error.TrimEdgeTolerance, error.TrimNoDirection, error.TrimSenseConflict };
    const names = [_][]const u8{ "trim_null_curve", "trim_unsupported_curve", "trim_no_record", "trim_ambiguous", "trim_shared", "trim_edge_tolerance", "trim_no_direction", "trim_sense_conflict" };
    for (es, names) |e, n| {
        try testing.expectEqualStrings(n, reason(e));
        try testing.expectEqual(Category.missing_topology, category(e));
    }
}
