// SPDX-License-Identifier: Apache-2.0
//! Source-bound geometry of the td111 and td113 records for check.zig.
//!
//! This file reads the stream that `vwx-export decode F --dump=OUT` writes with its own decoder and
//! evaluator. It imports nothing from src/. check.zig compares the DXF SPLINE and polyface
//! entities with the values here.
//!
//! Layout. Offsets are from the node's size word. Reals are little-endian f64. Integers are
//! little-endian u32.
//! - `+25` node type. `+0x26` u64 owner address. `+53` flag 0x80 marks a plane frame.
//! - td111. `+140` piece count. Pieces follow from `+144`. A piece is u32 n, u32 knot count
//!   n + degree + 1, u32 degree, u32 flag 0, then n points (w·x, w·y, w·z, w), then the knots.
//! - td113. `+152` n0, `+156` n1, `+160` k0, `+164` k1, `+168` d0, `+172` d1, then n0·n1
//!   points (w·x, w·y, w·z, w) with point (i, j) at index i·n1 + j, then k0 and k1 knots.
//!   The n0 direction is u.
//! - Trim. The node after a td113 carries the td113 address A as its owner. The td111 among
//!   the following td76, td101, td111 and td114 records whose owner is A is the trim. It holds
//!   loops in (u, v) with z = 0, x as u and y as v.

const std = @import("std");
const Allocator = std.mem.Allocator;
const ArrayList = std.ArrayList;

pub const curve_td = 111;
pub const surface_td = 113;
const type_at = 25;
const owner_at = 0x26;
const frame_at = 53;
const min_node = 80;
const max_degree = 25;
const max_pieces = 4096;
const max_points = 1 << 16;
const max_records = 64;

pub const V3 = [3]f64;

fn u32At(s: []const u8, o: usize) u32 {
    return std.mem.readInt(u32, s[o..][0..4], .little);
}

fn f64At(s: []const u8, o: usize) f64 {
    return @bitCast(std.mem.readInt(u64, s[o..][0..8], .little));
}

fn ownerAt(s: []const u8, o: usize) u64 {
    return std.mem.readInt(u64, s[o + owner_at ..][0..8], .little);
}

/// The size of the node at `o`, or null when no node of at least 80 bytes fits there.
fn sizeAt(s: []const u8, o: usize) ?usize {
    if (o + min_node > s.len) return null;
    const n = u32At(s, o);
    if (n < min_node or n > s.len - o) return null;
    return n;
}

/// One B-spline: homogeneous points (w·x, w·y, w·z, w) and the expanded knots.
pub const Piece = struct {
    degree: usize,
    knots: []const f64,
    hw: []const [4]f64,

    pub fn rational(p: Piece) bool {
        for (p.hw) |q| if (q[3] != 1) return true;
        return false;
    }

    /// The Cartesian control point `i`.
    pub fn point(p: Piece, i: usize) V3 {
        const q = p.hw[i];
        return .{ q[0] / q[3], q[1] / q[3], q[2] / q[3] };
    }

    pub fn eval(p: Piece, t: f64) V3 {
        var n: [max_degree + 1]f64 = undefined;
        const s = span(p.knots, p.degree, p.hw.len, t);
        basis(p.knots, s, t, p.degree, &n);
        var h: [4]f64 = @splat(0);
        for (0..p.degree + 1) |k| for (0..4) |c| {
            h[c] += n[k] * p.hw[s - p.degree + k][c];
        };
        return .{ h[0] / h[3], h[1] / h[3], h[2] / h[3] };
    }
};

/// Checks a knot vector of `n` points of `degree`. Returns the cause of a defect.
fn checkKnots(knots: []const f64, n: usize, degree: usize) ?[]const u8 {
    for (knots, 0..) |k, i| {
        if (!std.math.isFinite(k)) return "knot_nonfinite";
        if (i > 0 and k < knots[i - 1]) return "knot_descending";
    }
    if (!(knots[n] > knots[degree])) return "empty_domain";
    return null;
}

/// Checks the homogeneous points. Returns the cause of a defect.
fn checkPoints(hw: []const [4]f64) ?[]const u8 {
    for (hw) |q| for (q) |x| if (!std.math.isFinite(x)) return "point_nonfinite";
    for (hw) |q| if (!(q[3] > 0)) return "weight_not_positive";
    return null;
}

/// Decodes the td111 at `off`. Returns null with the cause in `why`.
pub fn readCurve(a: Allocator, s: []const u8, off: u64, why: *[]const u8) !?[]Piece {
    const o: usize = @intCast(off);
    const size = sizeAt(s, o) orelse {
        why.* = "record_short";
        return null;
    };
    const node = s[o..][0..size];
    if (node[type_at] != curve_td) {
        why.* = "not_td111";
        return null;
    }
    if (node[frame_at] & 0x80 != 0) {
        why.* = "plane_frame";
        return null;
    }
    if (size < 144) {
        why.* = "record_short";
        return null;
    }
    const count = u32At(node, 140);
    if (count == 0 or count > max_pieces) {
        why.* = "piece_count";
        return null;
    }
    var out: ArrayList(Piece) = .empty;
    var at: usize = 144;
    for (0..count) |_| {
        if (size - at < 16) {
            why.* = "piece_short";
            return null;
        }
        const n: usize = u32At(node, at);
        const nk: usize = u32At(node, at + 4);
        const d: usize = u32At(node, at + 8);
        if (u32At(node, at + 12) != 0 or d == 0 or d > max_degree or n <= d or n > max_points or nk != n + d + 1) {
            why.* = "piece_header";
            return null;
        }
        if (size - at - 16 < 32 * n + 8 * nk) {
            why.* = "piece_short";
            return null;
        }
        const hw = try a.alloc([4]f64, n);
        for (hw, 0..) |*q, i| for (q, 0..) |*x, c| {
            x.* = f64At(node, at + 16 + 32 * i + 8 * c);
        };
        const knots = try a.alloc(f64, nk);
        for (knots, 0..) |*k, i| k.* = f64At(node, at + 16 + 32 * n + 8 * i);
        if (checkKnots(knots, n, d) orelse checkPoints(hw)) |w| {
            why.* = w;
            return null;
        }
        try out.append(a, .{ .degree = d, .knots = knots, .hw = hw });
        at += 16 + 32 * n + 8 * nk;
    }
    if (at != size) {
        why.* = "size_mismatch";
        return null;
    }
    return out.items;
}

/// A td113 control net with homogeneous points at i·n1 + j.
pub const Net = struct {
    n: [2]usize,
    degree: [2]usize,
    knots: [2][]const f64,
    hw: []const [4]f64,

    pub fn rational(net: Net) bool {
        for (net.hw) |q| if (q[3] != 1) return true;
        return false;
    }

    pub fn point(net: Net, i: usize, j: usize) V3 {
        const q = net.hw[i * net.n[1] + j];
        return .{ q[0] / q[3], q[1] / q[3], q[2] / q[3] };
    }

    pub fn lo(net: Net, dir: usize) f64 {
        return net.knots[dir][net.degree[dir]];
    }

    pub fn hi(net: Net, dir: usize) f64 {
        return net.knots[dir][net.n[dir]];
    }

    pub fn eval(net: Net, u: f64, v: f64) V3 {
        var nu: [max_degree + 1]f64 = undefined;
        var nv: [max_degree + 1]f64 = undefined;
        const su = span(net.knots[0], net.degree[0], net.n[0], u);
        const sv = span(net.knots[1], net.degree[1], net.n[1], v);
        basis(net.knots[0], su, u, net.degree[0], &nu);
        basis(net.knots[1], sv, v, net.degree[1], &nv);
        var h: [4]f64 = @splat(0);
        for (0..net.degree[0] + 1) |a| {
            const i = su - net.degree[0] + a;
            for (0..net.degree[1] + 1) |b| {
                const j = sv - net.degree[1] + b;
                const q = net.hw[i * net.n[1] + j];
                for (0..4) |c| h[c] += nu[a] * nv[b] * q[c];
            }
        }
        return .{ h[0] / h[3], h[1] / h[3], h[2] / h[3] };
    }

    /// Central differences of `eval` with steps of 1e-6 of the domain, kept inside it.
    pub fn partials(net: Net, u: f64, v: f64) [2]V3 {
        var out: [2]V3 = undefined;
        for (0..2) |dir| {
            const h = 1e-6 * (net.hi(dir) - net.lo(dir));
            const x = if (dir == 0) u else v;
            const x0 = @max(net.lo(dir), x - h);
            const x1 = @min(net.hi(dir), x + h);
            const p0 = if (dir == 0) net.eval(x0, v) else net.eval(u, x0);
            const p1 = if (dir == 0) net.eval(x1, v) else net.eval(u, x1);
            out[dir] = scale(sub(p1, p0), 1 / (x1 - x0));
        }
        return out;
    }

    /// Whether the net is one degree 1x1 non-rational cell whose largest twist coordinate
    /// p00 - p01 - p10 + p11 is at most 1e-9 of the net extent plus 16 ulp of the largest
    /// coordinate. src/nurbs_nodes.zig meshes a polygon or curved trim only on such a net.
    pub fn affine(net: Net) bool {
        if (net.n[0] != 2 or net.n[1] != 2 or net.degree[0] != 1 or net.degree[1] != 1 or net.rational()) return false;
        var ext: f64 = 0;
        var twist: f64 = 0;
        var mag: f64 = 1;
        const p = [4]V3{ net.point(0, 0), net.point(0, 1), net.point(1, 0), net.point(1, 1) };
        for (0..3) |c| {
            twist = @max(twist, @abs(p[0][c] - p[1][c] - p[2][c] + p[3][c]));
            for (p) |q| {
                ext = @max(ext, @abs(q[c] - p[0][c]));
                mag = @max(mag, @abs(q[c]));
            }
        }
        return twist <= 1e-9 * ext + 16 * std.math.floatEps(f64) * mag;
    }

    /// Whether the net is one degree 1x1 non-rational cell whose twist is at most `tol`.
    pub fn flat(net: Net, tol: f64) bool {
        if (net.n[0] != 2 or net.n[1] != 2 or net.degree[0] != 1 or net.degree[1] != 1 or net.rational()) return false;
        const t = add(sub(sub(net.point(0, 0), net.point(0, 1)), net.point(1, 0)), net.point(1, 1));
        return len(t) / 4 <= tol;
    }
};

/// Decodes the td113 at `off`. Returns null with the cause in `why`.
pub fn readNet(a: Allocator, s: []const u8, off: u64, why: *[]const u8) !?Net {
    const o: usize = @intCast(off);
    const size = sizeAt(s, o) orelse {
        why.* = "record_short";
        return null;
    };
    const node = s[o..][0..size];
    if (node[type_at] != surface_td) {
        why.* = "not_td113";
        return null;
    }
    if (node[frame_at] & 0x80 != 0) {
        why.* = "plane_frame";
        return null;
    }
    if (size < 176) {
        why.* = "record_short";
        return null;
    }
    var f: [6]usize = undefined;
    for (&f, 0..) |*x, i| x.* = u32At(node, 152 + 4 * i);
    const n0 = f[0];
    const n1 = f[1];
    const d0 = f[4];
    const d1 = f[5];
    if (d0 == 0 or d1 == 0 or d0 > max_degree or d1 > max_degree or n0 <= d0 or n1 <= d1 or n0 * n1 > max_points or f[2] != n0 + d0 + 1 or f[3] != n1 + d1 + 1) {
        why.* = "net_header";
        return null;
    }
    if (176 + 32 * n0 * n1 + 8 * (f[2] + f[3]) != size) {
        why.* = "size_mismatch";
        return null;
    }
    const hw = try a.alloc([4]f64, n0 * n1);
    for (hw, 0..) |*q, i| for (q, 0..) |*x, c| {
        x.* = f64At(node, 176 + 32 * i + 8 * c);
    };
    const kb = 176 + 32 * n0 * n1;
    const ku = try a.alloc(f64, f[2]);
    for (ku, 0..) |*k, i| k.* = f64At(node, kb + 8 * i);
    const kv = try a.alloc(f64, f[3]);
    for (kv, 0..) |*k, i| k.* = f64At(node, kb + 8 * (f[2] + i));
    if (checkKnots(ku, n0, d0) orelse checkKnots(kv, n1, d1) orelse checkPoints(hw)) |w| {
        why.* = w;
        return null;
    }
    return .{ .n = .{ n0, n1 }, .degree = .{ d0, d1 }, .knots = .{ ku, kv }, .hw = hw };
}

/// The trim td111 of the td113 at `off`, or null for an untrimmed surface. `twice` is set when
/// two td111 records carry the td113 address.
pub fn trimOf(s: []const u8, off: u64, twice: *bool) ?u64 {
    twice.* = false;
    const o: usize = @intCast(off);
    const size = sizeAt(s, o) orelse return null;
    if (s[o + type_at] != surface_td) return null;
    const c = ownerAt(s, o);
    var at = o + size;
    _ = sizeAt(s, at) orelse return null;
    const addr = ownerAt(s, at);
    if (addr == c) return null;
    var found: ?u64 = null;
    while (sizeAt(s, at)) |sz| : (at += sz) {
        const ow = ownerAt(s, at);
        const td = s[at + type_at];
        if (ow == c) break;
        if (td != 76 and td != 101 and td != curve_td and td != 114) break;
        if (td == curve_td and ow == addr) {
            if (found != null) twice.* = true else found = at;
        }
    }
    return found;
}

/// Every td111 that the address of the td113 at `off` owns, in the scan of `trimOf`. A td113
/// with two of them has no trim that src/nurbs_nodes.zig accepts, and each holds (u, v) points.
pub fn trimsOf(a: Allocator, s: []const u8, off: u64) Allocator.Error![]const u64 {
    var out: ArrayList(u64) = .empty;
    const o: usize = @intCast(off);
    const size = sizeAt(s, o) orelse return out.items;
    if (s[o + type_at] != surface_td) return out.items;
    const c = ownerAt(s, o);
    var at = o + size;
    _ = sizeAt(s, at) orelse return out.items;
    const addr = ownerAt(s, at);
    if (addr == c) return out.items;
    while (sizeAt(s, at)) |sz| : (at += sz) {
        const ow = ownerAt(s, at);
        const td = s[at + type_at];
        if (ow == c or (td != 76 and td != 101 and td != curve_td and td != 114)) break;
        if (td == curve_td and ow == addr) try out.append(a, at);
    }
    return out.items;
}

/// Whether the td111 or td113 at `off` exceeds the `nurbs_nodes.Limits` value that `code`
/// names: 4096 pieces, 65536 points per piece or net, or 64 records after a td113.
pub fn limitHolds(s: []const u8, off: u64, code: []const u8) bool {
    const o: usize = @intCast(off);
    const size = sizeAt(s, o) orelse return false;
    const td = s[o + type_at];
    if (std.mem.eql(u8, code, "piece_limit")) return td == curve_td and size >= 144 and u32At(s, o + 140) > max_pieces;
    if (std.mem.eql(u8, code, "point_limit")) {
        if (td == surface_td) {
            if (size < 176) return false;
            const n0: u64 = u32At(s, o + 152);
            const n1: u64 = u32At(s, o + 156);
            return n0 > max_points or n1 > max_points or n0 * n1 > max_points;
        }
        if (td != curve_td or size < 144) return false;
        var at: usize = 144;
        for (0..u32At(s, o + 140)) |_| {
            if (size - at < 16) return false;
            const n: usize = u32At(s, o + at);
            if (n > max_points) return true;
            const body = 32 * n + 8 * @as(usize, u32At(s, o + at + 4));
            if (size - at - 16 < body) return false;
            at += 16 + body;
        }
        return false;
    }
    if (std.mem.eql(u8, code, "record_limit")) {
        // The src/nurbs_nodes.zig surfaceRecords walk. Records owned by the first following
        // owner come first. Nested records follow one of them or continue the same owner.
        if (td != surface_td) return false;
        const c = ownerAt(s, o);
        var at = o + size;
        if (sizeAt(s, at) == null or ownerAt(s, at) == c) return false;
        const direct = ownerAt(s, at);
        var nested: ?u64 = null;
        var after_direct = false;
        var trims: usize = 0;
        var seen: usize = 0;
        while (sizeAt(s, at)) |sz| : (at += sz) {
            const ow = ownerAt(s, at);
            const t = s[at + type_at];
            if (ow == direct) {
                if (t != 76 and t != 101 and t != curve_td) break;
                if (t == curve_td) {
                    trims += 1;
                    if (trims > 1) return false;
                }
                nested = null;
                after_direct = true;
            } else if (ow != c and (if (nested) |n| ow == n else after_direct) and (t == 114 or t == 101 or t == 76)) {
                nested = ow;
            } else break;
            seen += 1;
            if (seen > max_records) return true;
        }
        return false;
    }
    return false;
}

/// The index `s` with knots[s] <= t < knots[s + 1] in [p, n - 1]. A t at the end of the
/// domain takes the last nonempty span.
fn span(knots: []const f64, p: usize, n: usize, t: f64) usize {
    if (t >= knots[n]) {
        var s = n - 1;
        while (s > p and knots[s] == knots[n]) s -= 1;
        return s;
    }
    if (t <= knots[p]) {
        var s = p;
        while (s + 1 < n and knots[s + 1] == knots[p]) s += 1;
        return s;
    }
    var lo = p;
    var hi = n;
    while (hi - lo > 1) {
        const mid = (lo + hi) / 2;
        if (t < knots[mid]) hi = mid else lo = mid;
    }
    return lo;
}

/// The p + 1 nonzero basis functions at t in span s (The NURBS Book, algorithm A2.2).
fn basis(knots: []const f64, s: usize, t: f64, p: usize, n: *[max_degree + 1]f64) void {
    var left: [max_degree + 1]f64 = undefined;
    var right: [max_degree + 1]f64 = undefined;
    n[0] = 1;
    for (1..p + 1) |j| {
        left[j] = t - knots[s + 1 - j];
        right[j] = knots[s + j] - t;
        var saved: f64 = 0;
        for (0..j) |r| {
            const den = right[r + 1] + left[j - r];
            const tmp = if (den == 0) 0 else n[r] / den;
            n[r] = saved + right[r + 1] * tmp;
            saved = left[j - r] * tmp;
        }
        n[j] = saved;
    }
}

pub fn sub(x: V3, y: V3) V3 {
    return .{ x[0] - y[0], x[1] - y[1], x[2] - y[2] };
}

pub fn add(x: V3, y: V3) V3 {
    return .{ x[0] + y[0], x[1] + y[1], x[2] + y[2] };
}

pub fn scale(x: V3, k: f64) V3 {
    return .{ k * x[0], k * x[1], k * x[2] };
}

pub fn dot(x: V3, y: V3) f64 {
    return x[0] * y[0] + x[1] * y[1] + x[2] * y[2];
}

pub fn cross(x: V3, y: V3) V3 {
    return .{ x[1] * y[2] - x[2] * y[1], x[2] * y[0] - x[0] * y[2], x[0] * y[1] - x[1] * y[0] };
}

pub fn len(x: V3) f64 {
    return @sqrt(dot(x, x));
}

/// A closest surface point: its parameters and distance.
pub const Foot = struct { uv: [2]f64, d: f64 };

/// Gauss-Newton from `uv` toward the surface point closest to `q`, kept in the domain.
fn descend(net: Net, q: V3, uv0: [2]f64) Foot {
    var uv = uv0;
    var d = len(sub(net.eval(uv[0], uv[1]), q));
    var it: usize = 0;
    while (it < 40) : (it += 1) {
        const p = net.eval(uv[0], uv[1]);
        const r = sub(q, p);
        const j = net.partials(uv[0], uv[1]);
        // The damping moves a start on a collapsed edge, where Su or Sv is zero, along the
        // other direction.
        const mu = 1e-12 * (dot(j[0], j[0]) + dot(j[1], j[1]));
        const a00 = dot(j[0], j[0]) + mu;
        const a01 = dot(j[0], j[1]);
        const a11 = dot(j[1], j[1]) + mu;
        const b0 = dot(j[0], r);
        const b1 = dot(j[1], r);
        const det = a00 * a11 - a01 * a01;
        if (!(det > 1e-300)) break;
        var du = (a11 * b0 - a01 * b1) / det;
        var dv = (a00 * b1 - a01 * b0) / det;
        // A step out of the domain at a parameter bound becomes a step in the other parameter.
        // Clamping the joint step stalls the descent at 1e-6 mm near a collapsed edge.
        const out_u = (uv[0] <= net.lo(0) and du < 0) or (uv[0] >= net.hi(0) and du > 0);
        const out_v = (uv[1] <= net.lo(1) and dv < 0) or (uv[1] >= net.hi(1) and dv > 0);
        if (out_u and !out_v) {
            du = 0;
            dv = b1 / a11;
        } else if (out_v and !out_u) {
            du = b0 / a00;
            dv = 0;
        }
        var step: f64 = 1;
        var moved = false;
        while (step > 1e-6) : (step /= 2) {
            const nu = std.math.clamp(uv[0] + step * du, net.lo(0), net.hi(0));
            const nv = std.math.clamp(uv[1] + step * dv, net.lo(1), net.hi(1));
            const nd = len(sub(net.eval(nu, nv), q));
            if (nd < d) {
                moved = @abs(nu - uv[0]) + @abs(nv - uv[1]) > 1e-15 * (net.hi(0) - net.lo(0) + net.hi(1) - net.lo(1));
                uv = .{ nu, nv };
                d = nd;
                break;
            }
        }
        if (!moved) break;
    }
    return .{ .uv = uv, .d = d };
}

/// The surface point closest to `q`, starting from `hint`. When the descent ends farther than
/// `tol`, a grid of 8 steps per knot span gives a second start.
pub fn project(net: Net, q: V3, hint: ?[2]f64, tol: f64) Foot {
    var best = descend(net, q, hint orelse .{ (net.lo(0) + net.hi(0)) / 2, (net.lo(1) + net.hi(1)) / 2 });
    if (best.d <= tol) return best;
    const g = [2]usize{ @min(64, 8 * (net.n[0] - net.degree[0])), @min(64, 8 * (net.n[1] - net.degree[1])) };
    var start = best.uv;
    var sd = std.math.inf(f64);
    for (0..g[0] + 1) |i| for (0..g[1] + 1) |j| {
        const u = net.lo(0) + (net.hi(0) - net.lo(0)) * @as(f64, @floatFromInt(i)) / @as(f64, @floatFromInt(g[0]));
        const v = net.lo(1) + (net.hi(1) - net.lo(1)) * @as(f64, @floatFromInt(j)) / @as(f64, @floatFromInt(g[1]));
        const d = len(sub(net.eval(u, v), q));
        if (d < sd) {
            sd = d;
            start = .{ u, v };
        }
    };
    const f = descend(net, q, start);
    if (f.d < best.d) best = f;
    return best;
}

/// The trim region in (u, v). `rect` is set for no trim and for one straight loop around an
/// axis-aligned box. `loops` holds each loop as a closed polygon without the repeated first
/// point. A curved piece is sampled at 64 steps per knot span.
pub const Region = struct {
    rect: ?[4]f64,
    loops: []const []const [2]f64,
    /// Whether every trim piece is degree 1 and non-rational.
    linear: bool,
    /// The parity of the loops around each loop. 0 for an outer loop.
    depth: []const usize,
};

/// Joins the trim pieces into closed loops. Returns null with the cause in `why`.
pub fn region(a: Allocator, net: Net, trim: ?[]const Piece, why: *[]const u8) !?Region {
    const dom = [4]f64{ net.lo(0), net.hi(0), net.lo(1), net.hi(1) };
    const pieces = trim orelse return .{ .rect = dom, .loops = &.{}, .linear = true, .depth = &.{} };
    var loops: ArrayList([]const [2]f64) = .empty;
    var ring: ArrayList([2]f64) = .empty;
    var start: ?[2]f64 = null;
    var linear = true;
    for (pieces) |p| {
        for (p.hw) |h| if (h[2] != 0) {
            why.* = "trim_not_planar";
            return null;
        };
        const straight = p.degree == 1 and !p.rational();
        if (!straight) linear = false;
        const first = p.eval(p.knots[p.degree]);
        const last = p.eval(p.knots[p.hw.len]);
        if (ring.items.len > 0 and @max(@abs(first[0] - ring.items[ring.items.len - 1][0]), @abs(first[1] - ring.items[ring.items.len - 1][1])) > 1e-6) {
            if (start == null or ring.items.len == 0) {
                why.* = "trim_open";
                return null;
            }
        }
        if (start == null) start = .{ first[0], first[1] };
        if (straight) {
            for (0..p.hw.len - 1) |i| {
                const q = p.point(i);
                try ring.append(a, .{ q[0], q[1] });
            }
        } else {
            var s = p.degree;
            while (s < p.hw.len) : (s += 1) {
                if (p.knots[s + 1] == p.knots[s]) continue;
                for (0..64) |k| {
                    const t = p.knots[s] + (p.knots[s + 1] - p.knots[s]) * @as(f64, @floatFromInt(k)) / 64;
                    const q = p.eval(t);
                    try ring.append(a, .{ q[0], q[1] });
                }
            }
        }
        if (@max(@abs(last[0] - start.?[0]), @abs(last[1] - start.?[1])) <= 1e-6) {
            try loops.append(a, try ring.toOwnedSlice(a));
            start = null;
        }
    }
    if (start != null) {
        why.* = "trim_open";
        return null;
    }
    const depth = try a.alloc(usize, loops.items.len);
    for (loops.items, depth, 0..) |l, *dp, i| {
        dp.* = 0;
        if (l.len < 3) {
            why.* = "trim_degenerate";
            return null;
        }
        for (loops.items, 0..) |o, j| if (j != i and inside(o, l[0])) {
            dp.* += 1;
        };
    }
    var r = Region{ .rect = null, .loops = loops.items, .linear = linear, .depth = depth };
    if (linear and loops.items.len == 1) {
        const l = loops.items[0];
        var b = [4]f64{ std.math.inf(f64), -std.math.inf(f64), std.math.inf(f64), -std.math.inf(f64) };
        for (l) |q| {
            b[0] = @min(b[0], q[0]);
            b[1] = @max(b[1], q[0]);
            b[2] = @min(b[2], q[1]);
            b[3] = @max(b[3], q[1]);
        }
        var on_box = true;
        for (l) |q| {
            if (!(@abs(q[0] - b[0]) <= 1e-9 or @abs(q[0] - b[1]) <= 1e-9 or @abs(q[1] - b[2]) <= 1e-9 or @abs(q[1] - b[3]) <= 1e-9)) on_box = false;
        }
        if (on_box and @abs(@abs(ringArea(l)) - (b[1] - b[0]) * (b[3] - b[2])) <= 1e-9) r.rect = b;
    }
    return r;
}

pub fn ringArea(r: []const [2]f64) f64 {
    var s: f64 = 0;
    for (r, 0..) |p, i| {
        const q = r[(i + 1) % r.len];
        s += p[0] * q[1] - q[0] * p[1];
    }
    return s / 2;
}

/// Whether `p` lies inside the ring by the even-odd rule.
pub fn inside(r: []const [2]f64, p: [2]f64) bool {
    var in = false;
    for (r, 0..) |x, i| {
        const y = r[(i + 1) % r.len];
        if ((x[1] > p[1]) != (y[1] > p[1])) {
            const c = x[0] + (p[1] - x[1]) * (y[0] - x[0]) / (y[1] - x[1]);
            if (p[0] < c) in = !in;
        }
    }
    return in;
}

fn segDist2(p: [2]f64, x: [2]f64, y: [2]f64) f64 {
    const d = [2]f64{ y[0] - x[0], y[1] - x[1] };
    const l2 = d[0] * d[0] + d[1] * d[1];
    const t = if (l2 > 0) std.math.clamp(((p[0] - x[0]) * d[0] + (p[1] - x[1]) * d[1]) / l2, 0, 1) else 0;
    const e = [2]f64{ p[0] - x[0] - t * d[0], p[1] - x[1] - t * d[1] };
    return @sqrt(e[0] * e[0] + e[1] * e[1]);
}

/// Whether `p` is in the region by the even-odd rule or within `tol` of its boundary in (u, v).
pub fn inRegion(r: Region, p: [2]f64, tol: f64) bool {
    if (r.rect) |b| return p[0] >= b[0] - tol and p[0] <= b[1] + tol and p[1] >= b[2] - tol and p[1] <= b[3] + tol;
    var in = false;
    for (r.loops) |l| {
        if (inside(l, p)) in = !in;
    }
    if (in) return true;
    for (r.loops) |l| for (l, 0..) |x, i| {
        if (segDist2(p, x, l[(i + 1) % l.len]) <= tol) return true;
    };
    return false;
}

const gauss5 = [5][2]f64{
    .{ -0.9061798459386640, 0.2369268850561891 },
    .{ -0.5384693101056831, 0.4786286704993665 },
    .{ 0.0, 0.5688888888888889 },
    .{ 0.5384693101056831, 0.4786286704993665 },
    .{ 0.9061798459386640, 0.2369268850561891 },
};

/// The surface area over the parameter box `b` by 5-point Gauss-Legendre in 8 cells per knot
/// span and direction.
pub fn rectArea(a: Allocator, net: Net, b: [4]f64) !f64 {
    var area: f64 = 0;
    var cu: ArrayList(f64) = .empty;
    var cv: ArrayList(f64) = .empty;
    try cuts(a, &cu, net.knots[0], b[0], b[1]);
    try cuts(a, &cv, net.knots[1], b[2], b[3]);
    for (cu.items[0 .. cu.items.len - 1], cu.items[1..]) |ua, ub| for (cv.items[0 .. cv.items.len - 1], cv.items[1..]) |va, vb| {
        for (gauss5) |gu| for (gauss5) |gv| {
            const u = (ua + ub) / 2 + (ub - ua) / 2 * gu[0];
            const v = (va + vb) / 2 + (vb - va) / 2 * gv[0];
            const j = net.partials(u, v);
            area += len(cross(j[0], j[1])) * gu[1] * gv[1] * (ub - ua) * (vb - va) / 4;
        };
    };
    return area;
}

/// The knot values inside [x0, x1] with both ends, each span split into 8 cells.
fn cuts(a: Allocator, out: *ArrayList(f64), knots: []const f64, x0: f64, x1: f64) !void {
    var marks: ArrayList(f64) = .empty;
    try marks.append(a, x0);
    for (knots) |k| if (k > marks.items[marks.items.len - 1] and k < x1) try marks.append(a, k);
    try marks.append(a, x1);
    for (marks.items[0 .. marks.items.len - 1], marks.items[1..]) |m0, m1| {
        for (0..8) |i| try out.append(a, m0 + (m1 - m0) * @as(f64, @floatFromInt(i)) / 8);
    }
    try out.append(a, x1);
}

/// The length in mm of the region boundary on the surface, by 64 steps per edge of a
/// rectangle and one step per polygon edge.
pub fn perimeter(net: Net, r: Region) f64 {
    var p: f64 = 0;
    if (r.rect) |b| {
        const corners = [4][2]f64{ .{ b[0], b[2] }, .{ b[1], b[2] }, .{ b[1], b[3] }, .{ b[0], b[3] } };
        for (0..4) |e| {
            const x = corners[e];
            const y = corners[(e + 1) % 4];
            var prev = net.eval(x[0], x[1]);
            for (1..65) |k| {
                const t = @as(f64, @floatFromInt(k)) / 64;
                const q = net.eval(x[0] + t * (y[0] - x[0]), x[1] + t * (y[1] - x[1]));
                p += len(sub(q, prev));
                prev = q;
            }
        }
        return p;
    }
    for (r.loops) |l| for (l, 0..) |x, i| {
        const y = l[(i + 1) % l.len];
        p += len(sub(net.eval(clampDom(net, 0, y[0]), clampDom(net, 1, y[1])), net.eval(clampDom(net, 0, x[0]), clampDom(net, 1, x[1]))));
    };
    return p;
}

pub fn clampDom(net: Net, dir: usize, x: f64) f64 {
    return std.math.clamp(x, net.lo(dir), net.hi(dir));
}

/// The (u, v) area of the region by the even-odd rule.
pub fn uvArea(r: Region) f64 {
    if (r.rect) |b| return (b[1] - b[0]) * (b[3] - b[2]);
    var s: f64 = 0;
    for (r.loops, r.depth) |l, d| {
        const x = @abs(ringArea(l));
        s += if (d % 2 == 0) x else -x;
    }
    return s;
}

/// The values of a td113 row detail that src/complete_export.zig `Complete.nurbsSurface` writes:
/// `td113 KIND METHOD BOUND deviation=E mm points=N triangles=N dropped=N`.
pub const Detail = struct {
    kind: []const u8,
    method: []const u8,
    bound: []const u8,
    deviation: f64,
    points: u64,
    triangles: u64,
    dropped: u64,
};

pub const kinds = [_][]const u8{ "untrimmed", "full_rectangle", "rectangle", "polygon", "curved" };

/// A td113 detail split at the text that src/complete_export.zig `Complete` appends when
/// `Complete.splineSolid` declines the td113: `; spline_solid declined: CAUSE`. `cause` is
/// null when the detail holds no such text.
pub const Declined = struct { body: []const u8, cause: ?[]const u8 };

const declined_mark = "; spline_solid declined: ";

pub fn splitDeclined(detail: []const u8) Declined {
    const at = std.mem.lastIndexOf(u8, detail, declined_mark) orelse return .{ .body = detail, .cause = null };
    return .{ .body = detail[0..at], .cause = detail[at + declined_mark.len ..] };
}

/// The detail may end with the decline text of `splitDeclined`. Its cause must be non-empty.
pub fn parseDetail(detail: []const u8) ?Detail {
    const sd = splitDeclined(detail);
    if (sd.cause) |c| if (c.len == 0 or std.mem.indexOfScalar(u8, c, ' ') != null) return null;
    var it = std.mem.splitScalar(u8, sd.body, ' ');
    if (!std.mem.eql(u8, it.next() orelse return null, "td113")) return null;
    var d: Detail = undefined;
    d.kind = it.next() orelse return null;
    d.method = it.next() orelse return null;
    d.bound = it.next() orelse return null;
    var known = false;
    for (kinds) |k| if (std.mem.eql(u8, k, d.kind)) {
        known = true;
    };
    if (!known) return null;
    if (!std.mem.eql(u8, d.method, "rectangle_grid") and !std.mem.eql(u8, d.method, "trim_polygon")) return null;
    if (!std.mem.eql(u8, d.bound, "exact") and !std.mem.eql(u8, d.bound, "sampled")) return null;
    const dev = it.next() orelse return null;
    if (!std.mem.startsWith(u8, dev, "deviation=")) return null;
    d.deviation = std.fmt.parseFloat(f64, dev["deviation=".len..]) catch return null;
    if (!std.mem.eql(u8, it.next() orelse return null, "mm")) return null;
    inline for (.{ "points=", "triangles=", "dropped=" }, .{ "points", "triangles", "dropped" }) |pre, f| {
        const t = it.next() orelse return null;
        if (!std.mem.startsWith(u8, t, pre)) return null;
        @field(d, f) = std.fmt.parseInt(u64, t[pre.len..], 10) catch return null;
    }
    if (it.next() != null) return null;
    return d;
}

/// The values of the detail that src/complete_export.zig `Complete.splineSolid` gives a td113 it writes
/// as one 3DSOLID: `td113 KIND spline_solid net=NUxNV degree=DUxDV rational=BOOL edges=N
/// singular=A,B`.
pub const SplineDetail = struct {
    kind: []const u8,
    n: [2]usize,
    degree: [2]usize,
    rational: bool,
    edges: u64,
    singular: [2]u64,
};

pub fn parseSplineDetail(detail: []const u8) ?SplineDetail {
    var it = std.mem.splitScalar(u8, detail, ' ');
    if (!std.mem.eql(u8, it.next() orelse return null, "td113")) return null;
    var d: SplineDetail = undefined;
    d.kind = it.next() orelse return null;
    if (!std.mem.eql(u8, d.kind, "untrimmed") and !std.mem.eql(u8, d.kind, "full_rectangle")) return null;
    if (!std.mem.eql(u8, it.next() orelse return null, "spline_solid")) return null;
    d.n = pairOf(usize, it.next() orelse return null, "net=", 'x') orelse return null;
    d.degree = pairOf(usize, it.next() orelse return null, "degree=", 'x') orelse return null;
    const r = it.next() orelse return null;
    if (std.mem.eql(u8, r, "rational=true")) d.rational = true else if (std.mem.eql(u8, r, "rational=false")) d.rational = false else return null;
    const e = it.next() orelse return null;
    if (!std.mem.startsWith(u8, e, "edges=")) return null;
    d.edges = std.fmt.parseInt(u64, e["edges=".len..], 10) catch return null;
    d.singular = pairOf(u64, it.next() orelse return null, "singular=", ',') orelse return null;
    if (it.next() != null) return null;
    return d;
}

/// The two integers of `PREFIXAsepB`, or null.
fn pairOf(comptime T: type, t: []const u8, prefix: []const u8, sep: u8) ?[2]T {
    if (!std.mem.startsWith(u8, t, prefix)) return null;
    const body = t[prefix.len..];
    const at = std.mem.indexOfScalar(u8, body, sep) orelse return null;
    return .{ std.fmt.parseInt(T, body[0..at], 10) catch return null, std.fmt.parseInt(T, body[at + 1 ..], 10) catch return null };
}

/// The trim kind of `r` as src/nurbs_nodes.zig `TrimKind` names it.
pub fn kindOf(net: Net, r: Region, trimmed: bool) []const u8 {
    if (!trimmed) return "untrimmed";
    if (r.rect) |b| {
        const full = @abs(b[0] - net.lo(0)) <= 1e-9 and @abs(b[1] - net.hi(0)) <= 1e-9 and @abs(b[2] - net.lo(1)) <= 1e-9 and @abs(b[3] - net.hi(1)) <= 1e-9;
        return if (full) "full_rectangle" else "rectangle";
    }
    return if (r.linear) "polygon" else "curved";
}

/// What `verify` measured on the polyfaces of one td113.
pub const Measure = struct {
    vertices: u64 = 0,
    triangles: u64 = 0,
    /// Largest distance in mm from a written vertex to the surface.
    vertex_dev: f64 = 0,
    /// Largest distance in mm from a triangle centroid to the surface.
    centroid_dev: f64 = 0,
    /// Centroids whose closest surface point lies outside the trim region.
    outside: u64 = 0,
    /// Triangles of zero area or with a normal against the surface normal.
    flipped: u64 = 0,
    mesh_area: f64 = 0,
    /// The sum of the triangle edge lengths in mm.
    edges: f64 = 0,
    surface_area: f64 = 0,
    perimeter: f64 = 0,
    /// The first vertex farther than the vertex allowance, by index in the polyface list.
    far_vertex: ?usize = null,
};

/// Measures the polyface `verts` (x, y, z per vertex in DXF units) and `tris` (0-based) of
/// one td113 against the surface. `k` is the DXF units per mm. `vertex_tol` is the allowed
/// vertex distance in mm. `uv_tol` widens the trim region for centroids.
pub fn verify(net: Net, r: Region, verts: []const f64, tris: []const [3]u32, k: f64, vertex_tol: f64, uv_tol: f64, m: *Measure) void {
    m.vertices = verts.len / 3;
    m.triangles = tris.len;
    var hint: ?[2]f64 = null;
    var i: usize = 0;
    while (i + 2 < verts.len) : (i += 3) {
        const q = V3{ verts[i] / k, verts[i + 1] / k, verts[i + 2] / k };
        const f = project(net, q, hint, vertex_tol);
        hint = f.uv;
        if (f.d > m.vertex_dev) m.vertex_dev = f.d;
        if (f.d > vertex_tol and m.far_vertex == null) m.far_vertex = i / 3;
    }
    hint = null;
    for (tris) |t| {
        var p: [3]V3 = undefined;
        for (t, 0..) |vi, c| {
            if (3 * vi + 2 >= verts.len) return;
            p[c] = .{ verts[3 * vi] / k, verts[3 * vi + 1] / k, verts[3 * vi + 2] / k };
        }
        const n = cross(sub(p[1], p[0]), sub(p[2], p[0]));
        m.mesh_area += len(n) / 2;
        m.edges += len(sub(p[1], p[0])) + len(sub(p[2], p[1])) + len(sub(p[0], p[2]));
        const g = scale(add(add(p[0], p[1]), p[2]), 1.0 / 3.0);
        const f = project(net, g, hint, vertex_tol);
        hint = f.uv;
        if (f.d > m.centroid_dev) m.centroid_dev = f.d;
        if (!inRegion(r, f.uv, uv_tol)) m.outside += 1;
        const j = net.partials(f.uv[0], f.uv[1]);
        if (!(dot(n, cross(j[0], j[1])) > 0)) m.flipped += 1;
    }
}

/// The surface area in mm² of the region. A loop region uses `loopArea`.
pub fn regionArea(a: Allocator, net: Net, r: Region) !f64 {
    if (r.rect) |b| return try rectArea(a, net, b);
    var s: f64 = 0;
    for (r.loops, r.depth) |l, d| {
        const x = @abs(loopArea(net, l));
        s += if (d % 2 == 0) x else -x;
    }
    return s;
}

/// The signed surface area in mm² inside the closed polygon `l` in (u, v), by Green's
/// theorem. With F(u, v) the integral of |Su x Sv| from lo(0) to u, the area is the line
/// integral of F dv around `l`. Each edge splits at the knots it crosses and at 4 equal steps,
/// and each piece takes 5-point Gauss-Legendre.
pub fn loopArea(net: Net, l: []const [2]f64) f64 {
    var s: f64 = 0;
    for (l, 0..) |p0, i| {
        const p1 = l[(i + 1) % l.len];
        const dv = p1[1] - p0[1];
        if (dv == 0) continue;
        var ts: [2 * max_cuts + 6]f64 = undefined;
        var nt: usize = 0;
        for (0..5) |k| {
            ts[nt] = @as(f64, @floatFromInt(k)) / 4;
            nt += 1;
        }
        for (0..2) |dir| {
            const d = p1[dir] - p0[dir];
            if (d == 0) continue;
            for (net.knots[dir]) |kn| {
                const t = (kn - p0[dir]) / d;
                if (t > 0 and t < 1 and nt < ts.len) {
                    ts[nt] = t;
                    nt += 1;
                }
            }
        }
        std.mem.sort(f64, ts[0..nt], {}, std.sort.asc(f64));
        for (ts[0 .. nt - 1], ts[1..nt]) |ta, tb| {
            if (tb <= ta) continue;
            for (gauss5) |g| {
                const t = (ta + tb) / 2 + (tb - ta) / 2 * g[0];
                const u = clampDom(net, 0, p0[0] + t * (p1[0] - p0[0]));
                const v = clampDom(net, 1, p0[1] + t * dv);
                s += uIntegral(net, u, v) * dv * g[1] * (tb - ta) / 2;
            }
        }
    }
    return s;
}

/// The bound on the knots of one direction that `loopArea` splits an edge at.
const max_cuts = 512;

/// The integral of |Su x Sv| over u from lo(0) to `u` at `v`. Each knot span splits into 4
/// cells with 5-point Gauss-Legendre each.
fn uIntegral(net: Net, u: f64, v: f64) f64 {
    var s: f64 = 0;
    var x0 = net.lo(0);
    var ki: usize = 0;
    const knots = net.knots[0];
    while (x0 < u) {
        while (ki < knots.len and knots[ki] <= x0) ki += 1;
        const x1 = if (ki < knots.len) @min(knots[ki], u) else u;
        for (0..4) |c| {
            const ca = x0 + (x1 - x0) * @as(f64, @floatFromInt(c)) / 4;
            const cb = x0 + (x1 - x0) * @as(f64, @floatFromInt(c + 1)) / 4;
            for (gauss5) |g| {
                const j = net.partials((ca + cb) / 2 + (cb - ca) / 2 * g[0], v);
                s += len(cross(j[0], j[1])) * g[1] * (cb - ca) / 2;
            }
        }
        if (x1 <= x0) break;
        x0 = x1;
    }
    return s;
}

// Tests. Records are built in memory with the layout above.

const testing = std.testing;

fn putU32(b: []u8, o: usize, x: u32) void {
    std.mem.writeInt(u32, b[o..][0..4], x, .little);
}

fn putF64(b: []u8, o: usize, x: f64) void {
    std.mem.writeInt(u64, b[o..][0..8], @bitCast(x), .little);
}

/// A td113 with a 2x2 degree 1x1 net from `p` (point (i, j) at i·2 + j) and owner `owner`.
fn testNet(a: Allocator, p: [4]V3, owner: u64) ![]u8 {
    const size = 176 + 32 * 4 + 8 * 8;
    const b = try a.alloc(u8, size);
    @memset(b, 0);
    putU32(b, 0, size);
    b[type_at] = surface_td;
    std.mem.writeInt(u64, b[owner_at..][0..8], owner, .little);
    for ([_]u32{ 2, 2, 4, 4, 1, 1 }, 0..) |x, i| putU32(b, 152 + 4 * i, x);
    for (p, 0..) |q, i| {
        for (0..3) |c| putF64(b, 176 + 32 * i + 8 * c, q[c]);
        putF64(b, 176 + 32 * i + 24, 1);
    }
    for ([_]f64{ 0, 0, 1, 1, 0, 0, 1, 1 }, 0..) |x, i| putF64(b, 176 + 128 + 8 * i, x);
    return b;
}

/// A td111 with one degree-1 piece through `pts` and owner `owner`.
fn testCurve(a: Allocator, pts: []const V3, owner: u64) ![]u8 {
    const n = pts.len;
    const size = 144 + 16 + 32 * n + 8 * (n + 2);
    const b = try a.alloc(u8, size);
    @memset(b, 0);
    putU32(b, 0, @intCast(size));
    b[type_at] = curve_td;
    std.mem.writeInt(u64, b[owner_at..][0..8], owner, .little);
    putU32(b, 140, 1);
    putU32(b, 144, @intCast(n));
    putU32(b, 148, @intCast(n + 2));
    putU32(b, 152, 1);
    for (pts, 0..) |q, i| {
        for (0..3) |c| putF64(b, 160 + 32 * i + 8 * c, q[c]);
        putF64(b, 160 + 32 * i + 24, 1);
    }
    for (0..n + 2) |i| {
        const t: f64 = if (i == 0) 0 else if (i >= n) @floatFromInt(n - 1) else @floatFromInt(i - 1);
        putF64(b, 160 + 32 * n + 8 * i, t);
    }
    return b;
}

/// A td76 record of 96 bytes with owner `owner`.
fn testRecord(a: Allocator, owner: u64) ![]u8 {
    const b = try a.alloc(u8, 96);
    @memset(b, 0);
    putU32(b, 0, 96);
    b[type_at] = 76;
    std.mem.writeInt(u64, b[owner_at..][0..8], owner, .little);
    return b;
}

test "nurbs check: a flat td113 decodes, evaluates and projects" {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const s = try testNet(a, .{ .{ 0, 0, 0 }, .{ 0, 10, 0 }, .{ 20, 0, 0 }, .{ 20, 10, 0 } }, 7);
    var why: []const u8 = "";
    const net = (try readNet(a, s, 0, &why)).?;
    try testing.expectEqual(@as(f64, 5), net.eval(0.25, 0.5)[0]);
    try testing.expectEqual(@as(f64, 5), net.eval(0.25, 0.5)[1]);
    try testing.expect(net.flat(1e-9));
    const f = project(net, .{ 4, 3, 2 }, null, 1e-9);
    try testing.expectApproxEqAbs(@as(f64, 2), f.d, 1e-9);
    try testing.expectApproxEqAbs(@as(f64, 0.2), f.uv[0], 1e-9);
    const r = (try region(a, net, null, &why)).?;
    try testing.expectApproxEqAbs(@as(f64, 200), try regionArea(a, net, r), 1e-9);
    try testing.expectApproxEqAbs(@as(f64, 60), perimeter(net, r), 1e-9);
}

test "nurbs check: a curved td113 projects within 1e-9 mm" {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    // A quarter cylinder of radius 10 along y: rational degree 2 in u, degree 1 in v.
    const w = @sqrt(0.5);
    const hw = [_][4]f64{
        .{ 10, 0, 0, 1 },      .{ 10, 5, 0, 1 },
        .{ 10 * w, 0, 10 * w, w }, .{ 10 * w, 5 * w, 10 * w, w },
        .{ 0, 0, 10, 1 },      .{ 0, 5, 10, 1 },
    };
    const net = Net{ .n = .{ 3, 2 }, .degree = .{ 2, 1 }, .knots = .{ &.{ 0, 0, 0, 1, 1, 1 }, &.{ 0, 0, 1, 1 } }, .hw = &hw };
    for ([_]f64{ 0.1, 0.37, 0.8 }) |u| {
        const p = net.eval(u, 0.4);
        try testing.expectApproxEqAbs(@as(f64, 10), @sqrt(p[0] * p[0] + p[2] * p[2]), 1e-12);
    }
    const q = V3{ 12 * @cos(0.3), 2, 12 * @sin(0.3) };
    const f = project(net, q, null, 1e-9);
    try testing.expectApproxEqAbs(@as(f64, 2), f.d, 1e-9);
    const area = try rectArea(a, net, .{ 0, 1, 0, 1 });
    try testing.expectApproxEqRel(@as(f64, std.math.pi * 25.0), area, 1e-9);
    // The weights are symmetric in u, so the arc length s(u) + s(1 - u) is 5π. Each half
    // triangle of the unit square covers 5 times the mean of s, which is 12.5π mm².
    try testing.expectApproxEqRel(@as(f64, std.math.pi * 25.0), loopArea(net, &.{ .{ 0, 0 }, .{ 1, 0 }, .{ 1, 1 }, .{ 0, 1 } }), 1e-9);
    try testing.expectApproxEqRel(@as(f64, std.math.pi * 12.5), loopArea(net, &.{ .{ 0, 0 }, .{ 1, 0 }, .{ 0, 1 } }), 1e-9);
    try testing.expectApproxEqRel(@as(f64, -std.math.pi * 12.5), loopArea(net, &.{ .{ 1, 0 }, .{ 0, 1 }, .{ 1, 1 } }), 1e-9);
}

test "nurbs check: the trim of a td113 follows the owner records" {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const sq = [_]V3{ .{ 0.25, 0.25, 0 }, .{ 0.75, 0.25, 0 }, .{ 0.75, 0.75, 0 }, .{ 0.25, 0.75, 0 }, .{ 0.25, 0.25, 0 } };
    const surf = try testNet(a, .{ .{ 0, 0, 0 }, .{ 0, 10, 0 }, .{ 10, 0, 0 }, .{ 10, 10, 0 } }, 7);
    const stream = try std.mem.concat(a, u8, &.{ surf, try testRecord(a, 900), try testCurve(a, &sq, 900), try testCurve(a, &sq, 7) });
    var twice = false;
    const t = trimOf(stream, 0, &twice).?;
    try testing.expectEqual(@as(u64, surf.len + 96), t);
    try testing.expect(!twice);
    var why: []const u8 = "";
    const net = (try readNet(a, stream, 0, &why)).?;
    const pieces = (try readCurve(a, stream, t, &why)).?;
    const r = (try region(a, net, pieces, &why)).?;
    try testing.expectEqualStrings("rectangle", kindOf(net, r, true));
    try testing.expectApproxEqAbs(@as(f64, 25), try regionArea(a, net, r), 1e-9);
    // A td111 offset has no trim.
    try testing.expectEqual(@as(?u64, null), trimOf(stream, surf.len + 96, &twice));
    const two = try std.mem.concat(a, u8, &.{ surf, try testRecord(a, 900), try testCurve(a, &sq, 900), try testCurve(a, &sq, 900) });
    _ = trimOf(two, 0, &twice);
    try testing.expect(twice);
}

test "nurbs check: verify measures a mesh and counts a wrong region" {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const s = try testNet(a, .{ .{ 0, 0, 0 }, .{ 0, 10, 0 }, .{ 10, 0, 0 }, .{ 10, 10, 0 } }, 7);
    var why: []const u8 = "";
    const net = (try readNet(a, s, 0, &why)).?;
    const r = (try region(a, net, null, &why)).?;
    const verts = [_]f64{ 0, 0, 0, 10, 0, 0, 10, 10, 0, 0, 10, 0 };
    const tris = [_][3]u32{ .{ 0, 1, 2 }, .{ 0, 2, 3 } };
    var m = Measure{};
    verify(net, r, &verts, &tris, 1, 1e-6, 1e-9, &m);
    try testing.expectEqual(@as(?usize, null), m.far_vertex);
    try testing.expectApproxEqAbs(@as(f64, 100), m.mesh_area, 1e-9);
    try testing.expectEqual(@as(u64, 0), m.flipped);
    // A vertex lifted by 1 mm and a reversed triangle.
    const lifted = [_]f64{ 0, 0, 0, 10, 0, 1, 10, 10, 0, 0, 10, 0 };
    const rev = [_][3]u32{ .{ 0, 2, 1 }, .{ 0, 2, 3 } };
    var m2 = Measure{};
    verify(net, r, &lifted, &rev, 1, 1e-6, 1e-9, &m2);
    try testing.expectEqual(@as(?usize, 1), m2.far_vertex);
    try testing.expectEqual(@as(u64, 1), m2.flipped);
}

test "nurbs check: parseDetail reads the td113 row detail" {
    const d = parseDetail("td113 curved trim_polygon sampled deviation=7.512e-3 mm points=40 triangles=38 dropped=0").?;
    try testing.expectEqualStrings("curved", d.kind);
    try testing.expectApproxEqAbs(@as(f64, 7.512e-3), d.deviation, 1e-15);
    try testing.expectEqual(@as(u64, 38), d.triangles);
    try testing.expectEqual(@as(?Detail, null), parseDetail("td113 curved trim_polygon sampled deviation=7.512e-3 mm points=40"));
    try testing.expectEqual(@as(?Detail, null), parseDetail("td113 bent trim_polygon sampled deviation=0 mm points=4 triangles=2 dropped=0"));
    const c = parseDetail("td113 curved trim_polygon sampled deviation=7.512e-3 mm points=40 triangles=38 dropped=0; spline_solid declined: curved").?;
    try testing.expectEqual(@as(u64, 38), c.triangles);
    try testing.expectEqualStrings("curved", splitDeclined("td113 x; spline_solid declined: curved").cause.?);
    try testing.expectEqual(@as(?Detail, null), parseDetail("td113 curved trim_polygon sampled deviation=7.512e-3 mm points=40 triangles=38 dropped=0; spline_solid declined: "));
}

test "nurbs check: parseSplineDetail reads the spline_solid detail" {
    const d = parseSplineDetail("td113 full_rectangle spline_solid net=4x7 degree=3x2 rational=true edges=4 singular=0,1").?;
    try testing.expectEqualStrings("full_rectangle", d.kind);
    try testing.expectEqual([2]usize{ 4, 7 }, d.n);
    try testing.expectEqual([2]usize{ 3, 2 }, d.degree);
    try testing.expect(d.rational);
    try testing.expectEqual([2]u64{ 0, 1 }, d.singular);
    try testing.expectEqual(@as(?SplineDetail, null), parseSplineDetail("td113 curved spline_solid net=4x7 degree=3x2 rational=true edges=4 singular=0,1"));
    try testing.expectEqual(@as(?SplineDetail, null), parseSplineDetail("td113 untrimmed spline_solid net=4x7 degree=3x2 rational=yes edges=4 singular=0,1"));
    try testing.expectEqual(@as(?SplineDetail, null), parseSplineDetail("td113 untrimmed spline_solid net=4x7 degree=3x2 rational=false edges=4"));
}
