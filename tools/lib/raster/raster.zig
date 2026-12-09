// SPDX-License-Identifier: Apache-2.0
//! The bbox() and draw() loops of tools/render-dxf.py, for a display list that render-dxf.py
//! writes to a file. The pixels and the box are bit-equal to the Python loops: every float
//! operation runs in the same order, and round() rounds half to even as Python does.
//!
//!     raster bbox LIST OUT                   OUT: 1 byte (1 = a box), then x0 y0 x1 y1 as f64
//!     raster draw LIST OUT X0 Y0 S W H M     X0 Y0 S are f64 bit patterns as decimal u64
//!                                            OUT: W*H*3 bytes of RGB
//!
//! LIST is "RST1", u32 block count, one u64 file offset per block, then the blocks. Block 0 is
//! the top-level list. A block is u32 item count, then items. All numbers are little-endian.
//!
//!     1 line  r g b, u32 n, n * (x y z)
//!     2 fill  r g b, u32 rings, per ring u32 n, n * (x y z)
//!     3 mask  u32 rings, per ring u32 n, n * (x y z)
//!     4 text  r g b, u32 len(s), u32 len(s.rstrip()), o xa ya (9 f64), len(s) * 7 glyph rows
//!     5 ref   u32 block, 3x4 matrix (12 f64, row-major)
//!
//! Exit 3 means the input reaches a case where the Python code raises or where the result is
//! not provably equal: a non-finite pixel coordinate, a pixel outside the canvas, or a text
//! height within 4e-12 of the 4-pixel limit. render-dxf.py then draws in Python.
//!
//! Built as a shared library, the file also exports the Raster.face, draw() and diff_counts()
//! loops of tools/lib/solid-visual/render.py, with the same bit-equal rule. render.py calls them
//! through ctypes. A pixel holds a depth only where its shade byte is nonzero. Return 3 has the
//! meaning of exit 3, and render.py then draws in Python.

const std = @import("std");
const Io = std.Io;
const Dir = Io.Dir;
const Allocator = std.mem.Allocator;

const Unsure = error{Unsure};
const Mat = [3][4]f64;

const List = struct {
    data: []const u8,
    blocks: []u64,

    fn u32At(l: List, at: usize) u32 {
        return std.mem.readInt(u32, l.data[at..][0..4], .little);
    }
    fn f64At(l: List, at: usize) f64 {
        return @bitCast(std.mem.readInt(u64, l.data[at..][0..8], .little));
    }
};

fn mul(a: Mat, b: Mat) Mat {
    var out: Mat = undefined;
    for (0..3) |r| {
        for (0..4) |c| {
            var s = a[r][0] * b[0][c] + a[r][1] * b[1][c] + a[r][2] * b[2][c];
            if (c == 3) s += a[r][3];
            out[r][c] = s;
        }
    }
    return out;
}

fn apply(m: Mat, p: [3]f64) [3]f64 {
    return .{
        m[0][0] * p[0] + m[0][1] * p[1] + m[0][2] * p[2] + m[0][3],
        m[1][0] * p[0] + m[1][1] * p[1] + m[1][2] * p[2] + m[1][3],
        m[2][0] * p[0] + m[2][1] * p[1] + m[2][2] * p[2] + m[2][3],
    };
}

fn turn(m: Mat, v: [3]f64) [3]f64 {
    return .{
        m[0][0] * v[0] + m[0][1] * v[1] + m[0][2] * v[2],
        m[1][0] * v[0] + m[1][1] * v[1] + m[1][2] * v[2],
        m[2][0] * v[0] + m[2][1] * v[1] + m[2][2] * v[2],
    };
}

/// Python's round() of a float to an int: half to even.
fn roundEven(x: f64) f64 {
    const r = @round(x);
    if (@abs(x - @trunc(x)) == 0.5) return 2.0 * @round(x / 2.0);
    return r;
}

fn toInt(x: f64) Unsure!i64 {
    if (!std.math.isFinite(x) or @abs(x) > 1e15) return error.Unsure;
    return @intFromFloat(x);
}

/// int(x) of a value that Python clamps to [lo, hi] afterwards. A clamp before the conversion
/// gives the same result for every finite x.
fn clampInt(x: f64, lo: i64, hi: i64) Unsure!i64 {
    if (std.math.isNan(x)) return error.Unsure;
    const c = std.math.clamp(x, -1e15, 1e15);
    return std.math.clamp(@as(i64, @intFromFloat(c)), lo, hi);
}

const Pt = [2]f64;

const Canvas = struct {
    w: i64,
    h: i64,
    px: []u8,
    edges: std.ArrayList([4]f64) = .empty,
    xs: std.ArrayList(f64) = .empty,
    gpa: Allocator,

    fn seg(cv: *Canvas, x0_in: f64, y0_in: f64, x1_in: f64, y1_in: f64, rgb: [3]u8) Unsure!void {
        var x0 = x0_in;
        var y0 = y0_in;
        var x1 = x1_in;
        var y1 = y1_in;
        if (!(std.math.isFinite(x0) and std.math.isFinite(y0) and std.math.isFinite(x1) and std.math.isFinite(y1)))
            return error.Unsure;
        if (y1 < y0 or (y1 == y0 and x1 < x0)) {
            x0 = x1_in;
            y0 = y1_in;
            x1 = x0_in;
            y1 = y0_in;
        }
        const dx = x1 - x0;
        const dy = y1 - y0;
        var t0: f64 = 0.0;
        var t1: f64 = 1.0;
        const wf: f64 = @floatFromInt(cv.w - 1);
        const hf: f64 = @floatFromInt(cv.h - 1);
        const pq = [4][2]f64{ .{ -dx, x0 }, .{ dx, wf - x0 }, .{ -dy, y0 }, .{ dy, hf - y0 } };
        for (pq) |e| {
            const p = e[0];
            const q = e[1];
            if (p == 0) {
                if (q < 0) return;
            } else {
                const t = q / p;
                if (p < 0) {
                    if (t > t1) return;
                    if (t > t0) t0 = t;
                } else {
                    if (t < t0) return;
                    if (t < t1) t1 = t;
                }
            }
        }
        var ax = try toInt(roundEven(x0 + t0 * dx));
        var ay = try toInt(roundEven(y0 + t0 * dy));
        const bx = try toInt(roundEven(x0 + t1 * dx));
        const by = try toInt(roundEven(y0 + t1 * dy));
        const ddx: i64 = @intCast(@abs(bx - ax));
        const ddy: i64 = -@as(i64, @intCast(@abs(by - ay)));
        const sx: i64 = if (ax < bx) 1 else -1;
        const sy: i64 = if (ay < by) 1 else -1;
        var err = ddx + ddy;
        while (true) {
            if (ax < 0 or ax >= cv.w or ay < 0 or ay >= cv.h) return error.Unsure;
            const o: usize = @intCast((ay * cv.w + ax) * 3);
            cv.px[o..][0..3].* = rgb;
            if (ax == bx and ay == by) break;
            const e2 = 2 * err;
            if (e2 >= ddy) {
                err += ddy;
                ax += sx;
            }
            if (e2 <= ddx) {
                err += ddx;
                ay += sy;
            }
        }
    }

    /// Even-odd fill of rings in pixel coordinates.
    fn poly(cv: *Canvas, rings: []const []const Pt, rgb: [3]u8) !void {
        cv.edges.clearRetainingCapacity();
        var ymin: f64 = @floatFromInt(cv.h);
        var ymax: f64 = -1;
        for (rings) |ring| {
            for (ring, 0..) |a, k| {
                const b = ring[(k + 1) % ring.len];
                if (!(std.math.isFinite(a[0]) and std.math.isFinite(a[1]))) return error.Unsure;
                if (a[1] == b[1]) continue;
                try cv.edges.append(cv.gpa, .{ a[0], a[1], b[0], b[1] });
                ymin = @min(ymin, @min(a[1], b[1]));
                ymax = @max(ymax, @max(a[1], b[1]));
            }
        }
        if (cv.edges.items.len == 0) return;
        const y0 = try clampInt(@floor(ymin), 0, std.math.maxInt(i64));
        const y1 = try clampInt(@ceil(ymax), std.math.minInt(i64), cv.h - 1);
        var y = y0;
        while (y <= y1) : (y += 1) {
            const yc = @as(f64, @floatFromInt(y)) + 0.5;
            cv.xs.clearRetainingCapacity();
            for (cv.edges.items) |e| {
                const xa = e[0];
                const ya = e[1];
                const xb = e[2];
                const yb = e[3];
                if ((ya <= yc and yc < yb) or (yb <= yc and yc < ya))
                    try cv.xs.append(cv.gpa, xa + (yc - ya) * (xb - xa) / (yb - ya));
            }
            std.mem.sort(f64, cv.xs.items, {}, std.sort.asc(f64));
            const xs = cv.xs.items;
            var k: usize = 0;
            while (k + 1 < xs.len) : (k += 2) {
                const a = try clampInt(@ceil(xs[k] - 0.5), 0, std.math.maxInt(i64));
                const b = try clampInt(@floor(xs[k + 1] - 0.5), std.math.minInt(i64), cv.w - 1);
                if (b >= a) {
                    var x = a;
                    while (x <= b) : (x += 1) {
                        const o: usize = @intCast((y * cv.w + x) * 3);
                        cv.px[o..][0..3].* = rgb;
                    }
                }
            }
        }
    }
};

const Draw = struct {
    cv: Canvas,
    x0: f64,
    y0: f64,
    s: f64,
    margin: f64,
    rings: std.ArrayList([]Pt) = .empty,
    pts: std.ArrayList(Pt) = .empty,

    fn tp(d: *Draw, p: [3]f64) Pt {
        return .{ (p[0] - d.x0) * d.s + d.margin, @as(f64, @floatFromInt(d.cv.h)) - ((p[1] - d.y0) * d.s + d.margin) };
    }
};

const Box = struct {
    lo: [2]f64 = .{ std.math.inf(f64), std.math.inf(f64) },
    hi: [2]f64 = .{ -std.math.inf(f64), -std.math.inf(f64) },

    fn add(b: *Box, x: f64, y: f64) void {
        if (!(std.math.isFinite(x) and std.math.isFinite(y))) return;
        if (x < b.lo[0]) b.lo[0] = x;
        if (y < b.lo[1]) b.lo[1] = y;
        if (x > b.hi[0]) b.hi[0] = x;
        if (y > b.hi[1]) b.hi[1] = y;
    }
};

const Mode = union(enum) { box: *Box, draw: *Draw };

fn point(l: List, at: usize, m: ?Mat) [3]f64 {
    const p = [3]f64{ l.f64At(at), l.f64At(at + 8), l.f64At(at + 16) };
    return if (m) |mm| apply(mm, p) else p;
}

/// Read rings at `at` into d.rings, as pixel coordinates. Returns the offset after them.
fn readRings(l: List, at_in: usize, m: ?Mat, d: *Draw, gpa: Allocator) !usize {
    var at = at_in;
    const nr = l.u32At(at);
    at += 4;
    d.pts.clearRetainingCapacity();
    var bounds: std.ArrayList([2]usize) = .empty;
    defer bounds.deinit(gpa);
    for (0..nr) |_| {
        const n = l.u32At(at);
        at += 4;
        const start = d.pts.items.len;
        for (0..n) |_| {
            try d.pts.append(gpa, d.tp(point(l, at, m)));
            at += 24;
        }
        try bounds.append(gpa, .{ start, d.pts.items.len });
    }
    d.rings.clearRetainingCapacity();
    for (bounds.items) |b| try d.rings.append(gpa, d.pts.items[b[0]..b[1]]);
    return at;
}

fn walk(l: List, block: u32, m: ?Mat, mode: Mode, gpa: Allocator, depth: u32) !void {
    if (depth > 64 or block >= l.blocks.len) return error.Unsure;
    var at: usize = @intCast(l.blocks[block]);
    const n = l.u32At(at);
    at += 4;
    for (0..n) |_| {
        const kind = l.data[at];
        at += 1;
        switch (kind) {
            1 => {
                const rgb = l.data[at..][0..3].*;
                at += 3;
                const np = l.u32At(at);
                at += 4;
                switch (mode) {
                    .box => |b| for (0..np) |k| {
                        const p = point(l, at + k * 24, m);
                        b.add(p[0], p[1]);
                    },
                    .draw => |d| {
                        if (np >= 1) {
                            var prev = d.tp(point(l, at, m));
                            if (np == 1) try d.cv.seg(prev[0], prev[1], prev[0], prev[1], rgb);
                            for (1..np) |k| {
                                const q = d.tp(point(l, at + k * 24, m));
                                try d.cv.seg(prev[0], prev[1], q[0], q[1], rgb);
                                prev = q;
                            }
                        }
                    },
                }
                at += np * 24;
            },
            2, 3 => {
                var rgb: [3]u8 = .{ 255, 255, 255 };
                if (kind == 2) {
                    rgb = l.data[at..][0..3].*;
                    at += 3;
                }
                switch (mode) {
                    .box => |b| {
                        const nr = l.u32At(at);
                        at += 4;
                        for (0..nr) |_| {
                            const np = l.u32At(at);
                            at += 4;
                            for (0..np) |_| {
                                if (kind == 2) {
                                    const p = point(l, at, m);
                                    b.add(p[0], p[1]);
                                }
                                at += 24;
                            }
                        }
                    },
                    .draw => |d| {
                        at = try readRings(l, at, m, d, gpa);
                        try d.cv.poly(d.rings.items, rgb);
                        if (kind == 2) {
                            for (d.rings.items) |ring| {
                                for (ring, 0..) |a, k| {
                                    const b = ring[(k + 1) % ring.len];
                                    try d.cv.seg(a[0], a[1], b[0], b[1], rgb);
                                }
                            }
                        }
                    },
                }
            },
            4 => {
                const rgb = l.data[at..][0..3].*;
                at += 3;
                const nch = l.u32At(at);
                const nstrip = l.u32At(at + 4);
                at += 8;
                var o = [3]f64{ l.f64At(at), l.f64At(at + 8), l.f64At(at + 16) };
                var xa = [3]f64{ l.f64At(at + 24), l.f64At(at + 32), l.f64At(at + 40) };
                var ya = [3]f64{ l.f64At(at + 48), l.f64At(at + 56), l.f64At(at + 64) };
                at += 72;
                if (m) |mm| {
                    o = apply(mm, o);
                    xa = turn(mm, xa);
                    ya = turn(mm, ya);
                }
                const glyphs = l.data[at .. at + nch * 7];
                at += nch * 7;
                switch (mode) {
                    .box => |b| {
                        const nf: f64 = @floatFromInt(@max(1, nch));
                        for ([4][2]f64{ .{ 0, 0 }, .{ nf, 0 }, .{ 0, 1 }, .{ nf, 1 } }) |ab|
                            b.add(o[0] + xa[0] * ab[0] + ya[0] * ab[1], o[1] + xa[1] * ab[0] + ya[1] * ab[1]);
                    },
                    .draw => |d| try drawText(d, o, xa, ya, nstrip, glyphs, rgb),
                }
            },
            5 => {
                const sub = l.u32At(at);
                at += 4;
                var r: Mat = undefined;
                for (0..3) |i| {
                    for (0..4) |j| r[i][j] = l.f64At(at + (i * 4 + j) * 8);
                }
                at += 96;
                try walk(l, sub, if (m) |mm| mul(mm, r) else r, mode, gpa, depth + 1);
            },
            else => return error.Unsure,
        }
    }
}

fn drawText(d: *Draw, o_w: [3]f64, xa_w: [3]f64, ya_w: [3]f64, nstrip: u32, glyphs: []const u8, rgb: [3]u8) !void {
    const s = d.s;
    const o = d.tp(o_w);
    const xa = Pt{ xa_w[0] * s, -xa_w[1] * s };
    const ya = Pt{ ya_w[0] * s, -ya_w[1] * s };
    const hpx = @sqrt(ya[0] * ya[0] + ya[1] * ya[1]);
    if (!std.math.isFinite(hpx) or @abs(hpx - 4) <= 4e-12) return error.Unsure;
    if (hpx < 4) {
        const n: f64 = @floatFromInt(@max(1, nstrip));
        return d.cv.seg(o[0], o[1], o[0] + xa[0] * n * 5 / 6, o[1] + xa[1] * n * 5 / 6, rgb);
    }
    const nch = glyphs.len / 7;
    for (0..nch) |ci| {
        for (0..7) |ry| {
            const row = glyphs[ci * 7 + ry];
            for (0..5) |rx| {
                if (row & (@as(u8, 16) >> @intCast(rx)) == 0) continue;
                const fx = @as(f64, @floatFromInt(ci)) + @as(f64, @floatFromInt(rx)) / 6.0;
                const fy = @as(f64, @floatFromInt(6 - @as(i64, @intCast(ry)))) / 7.0;
                const cx = o[0] + xa[0] * fx + ya[0] * fy;
                const cy = o[1] + xa[1] * fx + ya[1] * fy;
                const dxv = Pt{ xa[0] / 6.0, xa[1] / 6.0 };
                const dyv = Pt{ ya[0] / 7.0, ya[1] / 7.0 };
                const quad = [4]Pt{
                    .{ cx, cy },
                    .{ cx + dxv[0], cy + dxv[1] },
                    .{ cx + dxv[0] + dyv[0], cy + dxv[1] + dyv[1] },
                    .{ cx + dyv[0], cy + dyv[1] },
                };
                const rings = [1][]const Pt{&quad};
                try d.cv.poly(&rings, rgb);
            }
        }
    }
}

const V3 = [3]f64;

fn dot3(a: V3, b: V3) f64 {
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
}

const Solid = struct {
    w: i64,
    h: i64,
    left: f64,
    top: f64,
    s: f64,
    /// U, V, W and LIGHT of render.py.
    axes: [4]V3,
    depth: []f64,
    shade: []u8,
    gpa: Allocator,
    px: std.ArrayList(Pt) = .empty,
    edges: std.ArrayList([4]f64) = .empty,
    xs: std.ArrayList(f64) = .empty,

    fn deinit(r: *Solid) void {
        r.px.deinit(r.gpa);
        r.edges.deinit(r.gpa);
        r.xs.deinit(r.gpa);
    }

    fn project(r: *const Solid, p: V3) V3 {
        return .{ dot3(p, r.axes[0]), dot3(p, r.axes[1]), dot3(p, r.axes[2]) };
    }

    /// Raster.face of render.py for one face: pts holds the rings back to back, ring_n their
    /// lengths.
    fn face(r: *Solid, pts: []const V3, ring_n: []const u32) !void {
        var n = V3{ 0, 0, 0 };
        var off: usize = 0;
        for (ring_n) |cnt| {
            const ring = pts[off .. off + cnt];
            for (ring, 0..) |p, i| {
                const q = ring[(i + 1) % cnt];
                n = .{
                    n[0] + (p[1] - q[1]) * (p[2] + q[2]),
                    n[1] + (p[2] - q[2]) * (p[0] + q[0]),
                    n[2] + (p[0] - q[0]) * (p[1] + q[1]),
                };
            }
            off += cnt;
        }
        const len = @sqrt(dot3(n, n));
        if (len == 0) return;
        n = if (len > 0) .{ n[0] / len, n[1] / len, n[2] / len } else .{ 0, 0, 0 };
        const nu = dot3(n, r.axes[0]);
        const nv = dot3(n, r.axes[1]);
        const nw = dot3(n, r.axes[2]);
        if (@abs(nw) < 1e-9) return;
        const shade_f = 70 + 160 * @abs(dot3(n, r.axes[3]));
        if (!(shade_f >= 1 and shade_f < 256)) return error.Unsure;
        const shade: u8 = @intFromFloat(shade_f);
        if (ring_n.len == 0 or ring_n[0] == 0) return error.Unsure;
        const p0 = r.project(pts[0]);

        r.px.clearRetainingCapacity();
        var ymin = std.math.inf(f64);
        var ymax = -std.math.inf(f64);
        for (pts) |p| {
            const q = r.project(p);
            const a = Pt{ (q[0] - r.left) / r.s, (r.top - q[1]) / r.s };
            if (!(std.math.isFinite(a[0]) and std.math.isFinite(a[1]))) return error.Unsure;
            ymin = @min(ymin, a[1]);
            ymax = @max(ymax, a[1]);
            try r.px.append(r.gpa, a);
        }
        r.edges.clearRetainingCapacity();
        off = 0;
        for (ring_n) |cnt| {
            const ring = r.px.items[off .. off + cnt];
            for (ring, 0..) |a, i| {
                const b = ring[(i + 1) % cnt];
                if (a[1] != b[1]) try r.edges.append(r.gpa, .{ a[0], a[1], b[0], b[1] });
            }
            off += cnt;
        }
        const y0 = try clampInt(@floor(ymin), 0, std.math.maxInt(i64));
        const y1 = try clampInt(@ceil(ymax), std.math.minInt(i64), r.h - 1);
        var y = y0;
        while (y <= y1) : (y += 1) {
            const yc = @as(f64, @floatFromInt(y)) + 0.5;
            r.xs.clearRetainingCapacity();
            for (r.edges.items) |e| {
                if ((e[1] <= yc) != (e[3] <= yc))
                    try r.xs.append(r.gpa, e[0] + (yc - e[1]) * (e[2] - e[0]) / (e[3] - e[1]));
            }
            std.mem.sort(f64, r.xs.items, {}, std.sort.asc(f64));
            const xs = r.xs.items;
            const vm = r.top - yc * r.s;
            var k: usize = 0;
            while (k + 1 < xs.len) : (k += 2) {
                const xa = try clampInt(@ceil(xs[k] - 0.5), 0, std.math.maxInt(i64));
                const xb = try clampInt(@ceil(xs[k + 1] - 0.5), std.math.minInt(i64) + 1, r.w) - 1;
                var x = xa;
                while (x <= xb) : (x += 1) {
                    const um = r.left + (@as(f64, @floatFromInt(x)) + 0.5) * r.s;
                    const d = p0[2] - (nu * (um - p0[0]) + nv * (vm - p0[1])) / nw;
                    const i: usize = @intCast(y * r.w + x);
                    if (r.shade[i] == 0 or d > r.depth[i]) {
                        r.depth[i] = d;
                        r.shade[i] = shade;
                    }
                }
            }
        }
    }
};

/// draw() of render.py, for the window that starts at u0 = left and v1 = top. pts holds every point, ring_n every ring length and face_rings the ring
/// count of each face, in the order of the solids. shift is null or the point that draw()
/// subtracts. axes is U V W LIGHT. Returns 0, 3 for Unsure, or 1.
export fn raster_solid_draw(
    w: i64,
    h: i64,
    left: f64,
    top: f64,
    s: f64,
    axes: *const [12]f64,
    shift: ?*const [3]f64,
    pts: [*]const f64,
    ring_n: [*]const u32,
    face_rings: [*]const u32,
    nfaces: usize,
    depth: [*]f64,
    shade: [*]u8,
) c_int {
    const npx: usize = @intCast(w * h);
    var r = Solid{
        .w = w,
        .h = h,
        .left = left,
        .top = top,
        .s = s,
        .axes = @bitCast(axes.*),
        .depth = depth[0..npx],
        .shade = shade[0..npx],
        .gpa = std.heap.smp_allocator,
    };
    defer r.deinit();
    var moved: std.ArrayList(V3) = .empty;
    defer moved.deinit(r.gpa);
    var at_pt: usize = 0;
    var at_ring: usize = 0;
    for (face_rings[0..nfaces]) |nr| {
        const rings = ring_n[at_ring .. at_ring + nr];
        var np: usize = 0;
        for (rings) |c| np += c;
        const src: []const V3 = @as([*]const V3, @ptrCast(pts + at_pt * 3))[0..np];
        var face_pts = src;
        if (shift) |sh| {
            moved.clearRetainingCapacity();
            for (src) |p| moved.append(r.gpa, .{ p[0] - sh[0], p[1] - sh[1], p[2] - sh[2] }) catch return 1;
            face_pts = moved.items;
        }
        r.face(face_pts, rings) catch |err| return if (err == error.Unsure) 3 else 1;
        at_pt += np;
        at_ring += nr;
    }
    return 0;
}

/// diff_counts() of render.py over n pixels of width w. counts gets only_ours, only_ref,
/// depth_differs and same. out is null or the RGB image of width out_w that gets the colours
/// at (ox, oy).
export fn raster_solid_diff(
    w: usize,
    n: usize,
    da: [*]const f64,
    sa: [*]const u8,
    db: [*]const f64,
    sb: [*]const u8,
    tol: f64,
    counts: *[4]u64,
    out: ?[*]u8,
    ox: usize,
    oy: usize,
    out_w: usize,
) void {
    const colours = [5][3]u8{ .{ 220, 30, 30 }, .{ 30, 60, 220 }, .{ 240, 150, 0 }, .{ 150, 150, 150 }, .{ 255, 255, 255 } };
    counts.* = .{ 0, 0, 0, 0 };
    for (0..n) |i| {
        const k: usize = if (sa[i] == 0 and sb[i] == 0) 4 else if (sb[i] == 0) 0 else if (sa[i] == 0) 1 else if (@abs(da[i] - db[i]) > tol) 2 else 3;
        if (k < 4) counts[k] += 1;
        if (out) |o| {
            const j = ((oy + i / w) * out_w + ox + i % w) * 3;
            o[j..][0..3].* = colours[k];
        }
    }
}

fn parseBits(s: []const u8) !f64 {
    return @bitCast(try std.fmt.parseInt(u64, s, 10));
}

fn run(init: std.process.Init) !void {
    const io = init.io;
    const gpa = init.gpa;
    // Windows has no argument iterator without an allocator.
    var args = try std.process.Args.Iterator.initAllocator(init.minimal.args, gpa);
    defer args.deinit();
    _ = args.next();
    const cmd = args.next() orelse return error.Usage;
    const in_path = args.next() orelse return error.Usage;
    const out_path = args.next() orelse return error.Usage;
    const data = try Dir.cwd().readFileAlloc(io, in_path, gpa, .unlimited);
    defer gpa.free(data);
    if (data.len < 8 or !std.mem.eql(u8, data[0..4], "RST1")) return error.BadList;
    const nb = std.mem.readInt(u32, data[4..8], .little);
    const blocks = try gpa.alloc(u64, nb);
    defer gpa.free(blocks);
    for (blocks, 0..) |*b, i| b.* = std.mem.readInt(u64, data[8 + i * 8 ..][0..8], .little);
    const l = List{ .data = data, .blocks = blocks };

    if (std.mem.eql(u8, cmd, "bbox")) {
        var b = Box{};
        try walk(l, 0, null, .{ .box = &b }, gpa, 0);
        var out: [33]u8 = undefined;
        out[0] = if (b.lo[0] == std.math.inf(f64)) 0 else 1;
        for ([4]f64{ b.lo[0], b.lo[1], b.hi[0], b.hi[1] }, 0..) |v, i|
            std.mem.writeInt(u64, out[1 + i * 8 ..][0..8], @bitCast(v), .little);
        try Dir.cwd().writeFile(io, .{ .sub_path = out_path, .data = &out });
        return;
    }
    if (!std.mem.eql(u8, cmd, "draw")) return error.Usage;
    const x0 = try parseBits(args.next() orelse return error.Usage);
    const y0 = try parseBits(args.next() orelse return error.Usage);
    const s = try parseBits(args.next() orelse return error.Usage);
    const w = try std.fmt.parseInt(i64, args.next() orelse return error.Usage, 10);
    const h = try std.fmt.parseInt(i64, args.next() orelse return error.Usage, 10);
    const margin = try std.fmt.parseInt(i64, args.next() orelse return error.Usage, 10);
    const px = try gpa.alloc(u8, @intCast(w * h * 3));
    defer gpa.free(px);
    @memset(px, 0xff);
    var d = Draw{
        .cv = .{ .w = w, .h = h, .px = px, .gpa = gpa },
        .x0 = x0,
        .y0 = y0,
        .s = s,
        .margin = @floatFromInt(margin),
    };
    try walk(l, 0, null, .{ .draw = &d }, gpa, 0);
    var f = try Dir.cwd().createFile(io, out_path, .{});
    defer f.close(io);
    try f.writeStreamingAll(io, px);
}

pub fn main(init: std.process.Init) !void {
    run(init) catch |err| {
        var buf: [128]u8 = undefined;
        const msg = std.fmt.bufPrint(&buf, "raster: {s}\n", .{@errorName(err)}) catch "raster: error\n";
        Io.File.stderr().writeStreamingAll(init.io, msg) catch {};
        std.process.exit(if (err == error.Unsure) 3 else 1);
    };
}

test "raster_solid_draw fills a square facing the eye and keeps the nearer face" {
    const u = [3]f64{ 1, 0, 0 };
    const v = [3]f64{ 0, 1, 0 };
    const w = [3]f64{ 0, 0, 1 };
    const axes = u ++ v ++ w ++ [3]f64{ 0, 0, 1 };
    const pts = [_]f64{ 0, 0, 0, 4, 0, 0, 4, 4, 0, 0, 4, 0, 1, 1, 1, 3, 1, 1, 3, 3, 1, 1, 3, 1 };
    const ring_n = [_]u32{ 4, 4 };
    const face_rings = [_]u32{ 1, 1 };
    var depth = [_]f64{0} ** 16;
    var shade = [_]u8{0} ** 16;
    try std.testing.expectEqual(@as(c_int, 0), raster_solid_draw(4, 4, 0, 4, 1, &axes, null, &pts, &ring_n, &face_rings, 2, &depth, &shade));
    for (0..16) |i| {
        const inner = (i / 4 == 1 or i / 4 == 2) and (i % 4 == 1 or i % 4 == 2);
        try std.testing.expectEqual(@as(u8, 230), shade[i]);
        try std.testing.expectEqual(@as(f64, if (inner) 1 else 0), depth[i]);
    }
    var counts: [4]u64 = undefined;
    var empty = [_]u8{0} ** 16;
    raster_solid_diff(4, 16, &depth, &shade, &depth, &empty, 2, &counts, null, 0, 0, 0);
    try std.testing.expectEqual([4]u64{ 16, 0, 0, 0 }, counts);
}

test "roundEven rounds half to even as Python round() does" {
    try std.testing.expectEqual(@as(f64, 2), roundEven(2.5));
    try std.testing.expectEqual(@as(f64, 4), roundEven(3.5));
    try std.testing.expectEqual(@as(f64, -2), roundEven(-2.5));
    try std.testing.expectEqual(@as(f64, 3), roundEven(2.6));
    try std.testing.expectEqual(@as(f64, 0), roundEven(0.5));
}
