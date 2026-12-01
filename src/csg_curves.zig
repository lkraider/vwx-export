// SPDX-License-Identifier: Apache-2.0
//! Geometry for CSG results whose faces are PLANE or CYLINDER and whose edges are LINE,
//! CIRCLE or ELLIPSE. `readXtCurvedShells` in placement.zig reads the XT records and the cached
//! section 13 polylines. The functions here check points against those records and
//! triangulate a cylinder face between its two rails.

const std = @import("std");

pub const V3 = [3]f64;

pub fn sub(a: V3, b: V3) V3 {
    return .{ a[0] - b[0], a[1] - b[1], a[2] - b[2] };
}
pub fn dot(a: V3, b: V3) f64 {
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
}
pub fn cross(a: V3, b: V3) V3 {
    return .{ a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0] };
}
pub fn norm(a: V3) f64 {
    return @sqrt(dot(a, a));
}
pub fn dist(a: V3, b: V3) f64 {
    return norm(sub(a, b));
}
pub fn finite(a: V3) bool {
    return std.math.isFinite(a[0]) and std.math.isFinite(a[1]) and std.math.isFinite(a[2]);
}

/// A circle or an ellipse in mm. A circle has `a == b`. `n` and `x` are unit vectors and
/// `x` is perpendicular to `n`.
pub const Conic = struct {
    c: V3,
    n: V3,
    x: V3,
    a: f64,
    b: f64,

    /// Whether the record describes a conic this reader takes: finite fields, unit axes
    /// within 1e-9, perpendicular axes within 1e-9 and radii above 1e-9 mm.
    pub fn valid(k: Conic) bool {
        if (!finite(k.c) or !finite(k.n) or !finite(k.x)) return false;
        if (!std.math.isFinite(k.a) or !std.math.isFinite(k.b)) return false;
        if (@abs(norm(k.n) - 1) > 1e-9 or @abs(norm(k.x) - 1) > 1e-9) return false;
        if (@abs(dot(k.n, k.x)) > 1e-9) return false;
        return k.a > 1e-9 and k.b > 1e-9;
    }

    /// An upper bound on the distance from `p` to the conic: the out-of-plane offset plus
    /// the in-plane distance to the conic point at the eccentric angle of `p`.
    pub fn distance(k: Conic, p: V3) f64 {
        const q = sub(p, k.c);
        const y = cross(k.n, k.x);
        const px = dot(q, k.x);
        const py = dot(q, y);
        const t = std.math.atan2(py / k.b, px / k.a);
        const ex = k.a * @cos(t);
        const ey = k.b * @sin(t);
        return @abs(dot(q, k.n)) + @sqrt((px - ex) * (px - ex) + (py - ey) * (py - ey));
    }

    /// +1 when the polyline turns counter-clockwise about `n`, -1 when clockwise, 0 when it
    /// encloses no area about the centre.
    pub fn turn(k: Conic, pts: []const V3) i2 {
        var s: f64 = 0;
        for (pts[0 .. pts.len - 1], pts[1..]) |p, q| s += dot(k.n, cross(sub(p, k.c), sub(q, k.c)));
        return if (s > 0) 1 else if (s < 0) -1 else 0;
    }
};

/// A cylinder in mm: a point on the axis, the unit axis, the radius and the unit x axis
/// that fixes the zero of the angle.
pub const Cylinder = struct {
    p: V3,
    axis: V3,
    r: f64,
    x: V3,

    pub fn valid(c: Cylinder) bool {
        if (!finite(c.p) or !finite(c.axis) or !finite(c.x) or !std.math.isFinite(c.r)) return false;
        if (@abs(norm(c.axis) - 1) > 1e-9 or @abs(norm(c.x) - 1) > 1e-9) return false;
        if (@abs(dot(c.axis, c.x)) > 1e-9) return false;
        return c.r > 1e-9;
    }
    /// The distance from `p` to the cylinder surface.
    pub fn distance(c: Cylinder, p: V3) f64 {
        const q = sub(p, c.p);
        const h = dot(q, c.axis);
        const radial = sub(q, .{ h * c.axis[0], h * c.axis[1], h * c.axis[2] });
        return @abs(norm(radial) - c.r);
    }
    /// The angle of `p` about the axis, from `x`, in (-pi, pi].
    pub fn angle(c: Cylinder, p: V3) f64 {
        const q = sub(p, c.p);
        return std.math.atan2(dot(q, cross(c.axis, c.x)), dot(q, c.x));
    }
};

pub const RailError = error{ NotMonotone, RailsApart, NotOneTurn, OutOfMemory };

/// Unwrapped angles of `pts` about `cyl`, starting within pi of `from`.
fn unwrap(gpa: std.mem.Allocator, cyl: Cylinder, pts: []const V3, from: f64) ![]f64 {
    const u = try gpa.alloc(f64, pts.len);
    var prev = from;
    for (pts, u) |p, *o| {
        var a = cyl.angle(p);
        while (a - prev > std.math.pi) a -= 2 * std.math.pi;
        while (a - prev <= -std.math.pi) a += 2 * std.math.pi;
        o.* = a;
        prev = a;
    }
    return u;
}

/// Triangles of a cylinder face between two rails, as vertex index triples.
///
/// `a` and `b` are the rails in the order the face loop visits them, so they run in
/// opposite angular directions. `pa` and `pb` are their points. For an open face the loop
/// is `a`, an axial line from the end of `a` to the start of `b`, `b`, and an axial line
/// from the end of `b` to the start of `a`. For a band (`periodic`) each rail is a closed
/// loop around the axis and lists each point once.
///
/// Each triangle uses one rail segment in the loop's direction, so the triangles keep the
/// loop's orientation. Each rail must turn monotonically. The open rails must start and end
/// at the same angles within `tol` mm of arc. Each band rail must turn once around the axis.
pub fn zipper(gpa: std.mem.Allocator, cyl: Cylinder, a: []const usize, pa: []const V3, b: []const usize, pb: []const V3, periodic: bool, tol: f64, out: *std.ArrayList([3]usize)) RailError!void {
    std.debug.assert(a.len == pa.len and b.len == pb.len and a.len > 0 and b.len > 0);
    const atol = tol / cyl.r;
    // `b` reversed runs the same angular way as `a`.
    const rb = try gpa.alloc(usize, b.len);
    defer gpa.free(rb);
    const rpb = try gpa.alloc(V3, b.len);
    defer gpa.free(rpb);
    for (0..b.len) |i| {
        rb[i] = b[b.len - 1 - i];
        rpb[i] = pb[b.len - 1 - i];
    }
    var ia = std.ArrayList(usize).empty;
    defer ia.deinit(gpa);
    var ib = std.ArrayList(usize).empty;
    defer ib.deinit(gpa);
    var ua: []f64 = undefined;
    var ub: []f64 = undefined;
    if (periodic) {
        if (a.len < 3 or b.len < 3) return error.NotOneTurn;
        // Close each rail and start `b` at the point nearest the start of `a` in angle.
        const ua0 = try unwrap(gpa, cyl, pa, cyl.angle(pa[0]));
        defer gpa.free(ua0);
        var best: usize = 0;
        var bd: f64 = std.math.inf(f64);
        for (rpb, 0..) |p, i| {
            var d = @abs(cyl.angle(p) - ua0[0]);
            if (d > std.math.pi) d = 2 * std.math.pi - d;
            if (d < bd) {
                bd = d;
                best = i;
            }
        }
        const pts_a = try gpa.alloc(V3, a.len + 1);
        defer gpa.free(pts_a);
        const pts_b = try gpa.alloc(V3, b.len + 1);
        defer gpa.free(pts_b);
        for (0..a.len + 1) |i| {
            try ia.append(gpa, a[i % a.len]);
            pts_a[i] = pa[i % a.len];
        }
        for (0..b.len + 1) |i| {
            try ib.append(gpa, rb[(best + i) % b.len]);
            pts_b[i] = rpb[(best + i) % b.len];
        }
        ua = try unwrap(gpa, cyl, pts_a, ua0[0]);
        errdefer gpa.free(ua);
        ub = try unwrap(gpa, cyl, pts_b, ua0[0]);
        errdefer gpa.free(ub);
        // Each closed rail ends where it starts. Unwrapping step by step adds the turn.
        const sa = ua[ua.len - 1] - ua[0];
        const sb = ub[ub.len - 1] - ub[0];
        if (@abs(@abs(sa) - 2 * std.math.pi) > atol or @abs(sa - sb) > atol) return error.NotOneTurn;
    } else {
        try ia.appendSlice(gpa, a);
        try ib.appendSlice(gpa, rb);
        ua = try unwrap(gpa, cyl, pa, cyl.angle(pa[0]));
        errdefer gpa.free(ua);
        ub = try unwrap(gpa, cyl, rpb, ua[0]);
        errdefer gpa.free(ub);
        if (@abs(ua[0] - ub[0]) > atol or @abs(ua[ua.len - 1] - ub[ub.len - 1]) > atol) return error.RailsApart;
    }
    defer gpa.free(ua);
    defer gpa.free(ub);
    const span = if (ua.len > 1) ua[ua.len - 1] - ua[0] else ub[ub.len - 1] - ub[0];
    const s: f64 = if (span < 0) -1 else 1;
    for ([_][]const f64{ ua, ub }) |u| {
        for (u[0 .. u.len - 1], u[1..]) |p, q| if (s * (q - p) <= 0) return error.NotMonotone;
    }
    var i: usize = 0;
    var j: usize = 0;
    const n = ia.items.len;
    const m = ib.items.len;
    while (i + 1 < n or j + 1 < m) {
        const step_a = j + 1 == m or (i + 1 < n and s * ua[i + 1] <= s * ub[j + 1]);
        const t: [3]usize = if (step_a) .{ ia.items[i], ia.items[i + 1], ib.items[j] } else .{ ia.items[i], ib.items[j + 1], ib.items[j] };
        if (step_a) i += 1 else j += 1;
        if (t[0] == t[1] or t[1] == t[2] or t[0] == t[2]) continue;
        try out.append(gpa, t);
    }
}

/// Whether every directed edge of the polygons appears once and its reverse appears once.
/// `start` delimits the polygons in `idx`.
pub fn closedShell(gpa: std.mem.Allocator, idx: []const usize, start: []const usize) !bool {
    var seen = std.AutoHashMap([2]usize, void).init(gpa);
    defer seen.deinit();
    for (start[0 .. start.len - 1], start[1..]) |s, e| {
        const q = idx[s..e];
        for (q, 0..) |a, k| {
            const b = q[(k + 1) % q.len];
            if (a == b) return false;
            const gop = try seen.getOrPut(.{ a, b });
            if (gop.found_existing) return false;
        }
    }
    var it = seen.keyIterator();
    while (it.next()) |k| if (!seen.contains(.{ k[1], k[0] })) return false;
    return true;
}

const testing = std.testing;

test "Conic: a circle point is on the circle, an offset point is off, and turn reads the direction" {
    const k = Conic{ .c = .{ 1, 2, 3 }, .n = .{ 0, 0, 1 }, .x = .{ 1, 0, 0 }, .a = 5, .b = 5 };
    try testing.expect(k.valid());
    try testing.expect(k.distance(.{ 1, 7, 3 }) < 1e-12);
    try testing.expectApproxEqAbs(@as(f64, 0.5), k.distance(.{ 1, 7.5, 3 }), 1e-12);
    try testing.expectApproxEqAbs(@as(f64, 0.25), k.distance(.{ 6, 2, 3.25 }), 1e-12);
    const ccw = [_]V3{ .{ 6, 2, 3 }, .{ 1, 7, 3 }, .{ -4, 2, 3 } };
    const cw = [_]V3{ .{ -4, 2, 3 }, .{ 1, 7, 3 }, .{ 6, 2, 3 } };
    try testing.expectEqual(@as(i2, 1), k.turn(&ccw));
    try testing.expectEqual(@as(i2, -1), k.turn(&cw));
    const e = Conic{ .c = .{ 0, 0, 0 }, .n = .{ 0, 0, 1 }, .x = .{ 0, 1, 0 }, .a = 4, .b = 2 };
    try testing.expect(e.distance(.{ 0, 4, 0 }) < 1e-12);
    try testing.expect(e.distance(.{ 2, 0, 0 }) < 1e-12);
    try testing.expect(e.distance(.{ 0, 2, 0 }) > 1);
}

test "Conic and Cylinder: nonfinite, non-unit, skew and zero-radius records are not valid" {
    const ok = Conic{ .c = .{ 0, 0, 0 }, .n = .{ 0, 0, 1 }, .x = .{ 1, 0, 0 }, .a = 1, .b = 1 };
    var k = ok;
    k.c[0] = std.math.nan(f64);
    try testing.expect(!k.valid());
    k = ok;
    k.n = .{ 0, 0, 2 };
    try testing.expect(!k.valid());
    k = ok;
    k.x = .{ 0, 0, 1 };
    try testing.expect(!k.valid());
    k = ok;
    k.b = 0;
    try testing.expect(!k.valid());
    const c = Cylinder{ .p = .{ 0, 0, 0 }, .axis = .{ 0, 0, 1 }, .r = 2, .x = .{ 1, 0, 0 } };
    try testing.expect(c.valid());
    var d = c;
    d.r = std.math.inf(f64);
    try testing.expect(!d.valid());
    d = c;
    d.x = .{ 1, 0, 1 };
    try testing.expect(!d.valid());
    try testing.expectApproxEqAbs(@as(f64, 1), c.distance(.{ 0, 3, 9 }), 1e-12);
    try testing.expectApproxEqAbs(std.math.pi / 2.0, c.angle(.{ 0, 2, 5 }), 1e-12);
}

fn ring(gpa: std.mem.Allocator, n: usize, z: f64, r: f64, ccw: bool) ![]V3 {
    const p = try gpa.alloc(V3, n);
    for (p, 0..) |*q, i| {
        const t = 2 * std.math.pi * @as(f64, @floatFromInt(i)) / @as(f64, @floatFromInt(n));
        q.* = .{ r * @cos(t), if (ccw) r * @sin(t) else -r * @sin(t), z };
    }
    return p;
}

test "zipper: a band between two rings of different sample counts closes, and its triangles stay within one step" {
    const gpa = testing.allocator;
    const cyl = Cylinder{ .p = .{ 0, 0, 0 }, .axis = .{ 0, 0, 1 }, .r = 10, .x = .{ 1, 0, 0 } };
    // The loop runs the bottom ring counter-clockwise and the top ring clockwise.
    const pa = try ring(gpa, 12, 0, 10, true);
    defer gpa.free(pa);
    const pb = try ring(gpa, 7, 5, 10, false);
    defer gpa.free(pb);
    var a: [12]usize = undefined;
    for (&a, 0..) |*x, i| x.* = i;
    var b: [7]usize = undefined;
    for (&b, 0..) |*x, i| x.* = 12 + i;
    var tris = std.ArrayList([3]usize).empty;
    defer tris.deinit(gpa);
    try zipper(gpa, cyl, &a, pa, &b, pb, true, 1e-6, &tris);
    try testing.expectEqual(@as(usize, 12 + 7), tris.items.len);
    // With both ring loops the band is closed over its own boundary.
    var idx = std.ArrayList(usize).empty;
    defer idx.deinit(gpa);
    var start = std.ArrayList(usize).empty;
    defer start.deinit(gpa);
    try start.append(gpa, 0);
    for (tris.items) |t| {
        try idx.appendSlice(gpa, &t);
        try start.append(gpa, idx.items.len);
    }
    // Add the two rings as caps that run opposite to the band's use of each ring.
    var cap_a: [12]usize = undefined;
    for (&cap_a, 0..) |*x, i| x.* = 11 - i;
    try idx.appendSlice(gpa, &cap_a);
    try start.append(gpa, idx.items.len);
    var cap_b: [7]usize = undefined;
    for (&cap_b, 0..) |*x, i| x.* = 12 + 6 - i;
    try idx.appendSlice(gpa, &cap_b);
    try start.append(gpa, idx.items.len);
    try testing.expect(try closedShell(gpa, idx.items, start.items));
    // Every triangle normal points away from the axis: the loop orientation is kept.
    const pts = try gpa.alloc(V3, 19);
    defer gpa.free(pts);
    @memcpy(pts[0..12], pa);
    @memcpy(pts[12..], pb);
    for (tris.items) |t| {
        const nrm = cross(sub(pts[t[1]], pts[t[0]]), sub(pts[t[2]], pts[t[0]]));
        const c = [3]f64{ (pts[t[0]][0] + pts[t[1]][0] + pts[t[2]][0]) / 3, (pts[t[0]][1] + pts[t[1]][1] + pts[t[2]][1]) / 3, 0 };
        try testing.expect(dot(nrm, c) > 0);
    }
}

test "zipper: an open face between two arcs and two axial lines, and the refusals" {
    const gpa = testing.allocator;
    const cyl = Cylinder{ .p = .{ 0, 0, 0 }, .axis = .{ 0, 0, 1 }, .r = 1, .x = .{ 1, 0, 0 } };
    const h = std.math.sqrt1_2;
    const pa = [_]V3{ .{ 1, 0, 0 }, .{ h, h, 0 }, .{ 0, 1, 0 } };
    const pb = [_]V3{ .{ 0, 1, 2 }, .{ 1, 0, 2 } };
    var tris = std.ArrayList([3]usize).empty;
    defer tris.deinit(gpa);
    try zipper(gpa, cyl, &.{ 0, 1, 2 }, &pa, &.{ 3, 4 }, &pb, false, 1e-6, &tris);
    try testing.expectEqual(@as(usize, 3), tris.items.len);
    try testing.expectEqualSlices(usize, &.{ 0, 1, 4 }, &tris.items[0]);
    // A rail that turns back is refused.
    const back = [_]V3{ .{ 1, 0, 0 }, .{ 0, 1, 0 }, .{ h, h, 0 } };
    try testing.expectError(error.NotMonotone, zipper(gpa, cyl, &.{ 0, 1, 2 }, &back, &.{ 3, 4 }, &.{ .{ h, h, 2 }, .{ 1, 0, 2 } }, false, 1e-6, &tris));
    // Rails that end at different angles are not joined by an axial line.
    try testing.expectError(error.RailsApart, zipper(gpa, cyl, &.{ 0, 1, 2 }, &pa, &.{ 3, 4 }, &.{ .{ h, h, 2 }, .{ 1, 0, 2 } }, false, 1e-6, &tris));
    // A band rail that covers half a turn is refused.
    const half = [_]V3{ .{ 1, 0, 0 }, .{ h, h, 0 }, .{ 0, 1, 0 }, .{ -1, 0, 0 } };
    try testing.expectError(error.NotOneTurn, zipper(gpa, cyl, &.{ 0, 1, 2, 3 }, &half, &.{ 4, 5, 6, 7 }, &half, true, 1e-6, &tris));
}

test "closedShell: a tetrahedron closes, a missing face and a repeated edge do not" {
    const gpa = testing.allocator;
    const idx = [_]usize{ 0, 2, 1, 0, 1, 3, 1, 2, 3, 2, 0, 3 };
    try testing.expect(try closedShell(gpa, &idx, &.{ 0, 3, 6, 9, 12 }));
    try testing.expect(!try closedShell(gpa, idx[0..9], &.{ 0, 3, 6, 9 }));
    const twice = [_]usize{ 0, 2, 1, 0, 2, 1 };
    try testing.expect(!try closedShell(gpa, &twice, &.{ 0, 3, 6 }));
}
