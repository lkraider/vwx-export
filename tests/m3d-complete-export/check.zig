// SPDX-License-Identifier: Apache-2.0
//! DXF and vwx-export/1 diagnostic checks for the complete default export.
//!
//!   zig run tests/m3d-complete-export/check.zig -- --doc=NAME --dxf=OUT.dxf
//!       [--stderr=OUT.stderr --census=CENSUS.jsonl --stream=DOC.stream] [--require-diagnostics]
//!   zig test tests/m3d-complete-export/check.zig
//!
//! Stdout holds `NAME<TAB>key<TAB>value` lines and one `FAIL<TAB>NAME<TAB>message` line per defect.
//! An `UNDECIDED<TAB>NAME<TAB>message` line names a rule that the DXF, stderr and stream leave
//! open. Exit 0 when no check fails and no rule is undecided, 1 when one fails, 3 when none
//! fails and one is undecided, 2 for bad arguments or an unreadable input.
//!
//! The checker reads only the DXF, the export's stderr, the production census of
//! `vwx-export solid --schema=vwx-census/1` and the stream of `vwx-export decode F --dump=OUT`. It walks the
//! stream node chain and reads the td94 class records. It predicts no traversal.
//! `nurbs_check.zig` decodes the td113 and td111 records of the stream with its own reader.
//! The polyface vertices of each td113 must lie on the surface the record defines, and each SPLINE
//! must carry the degree, knots, weights and control points of its td111 piece.
//! These checks compare the DXF with the same source records the export read.
//! They test source self-consistency. They give no independent agreement with Vectorworks geometry.
//! INSERT expansion is memoized per block, so a deep instance tree costs one pass per block.

const std = @import("std");
const nc = @import("nurbs_check.zig");
const Io = std.Io;
const Dir = Io.Dir;
const Allocator = std.mem.Allocator;
const ArrayList = std.ArrayList;

/// The census3d node types of `vwx-export solid --schema=vwx-census/1`.
const outer_types = [_]i64{ 24, 25, 34, 38, 40, 84, 95, 111, 113 };

/// A td85 node, a cached mesh. src/placement.zig `complete3d` writes a closed cached mesh as one
/// `3DSOLID` and any other cached mesh as a polyface, each with a fallback row. `census3d`
/// leaves it out, so the census holds no td85 owner. One test document holds 5 td85 in one
/// symbol definition.
const brep_td: i64 = 85;

/// `brep_mesh` is a polyface whose VWX_SOURCE names a td85.
const Cat = enum(u8) { entities, solid3d, face3d, polyface, pmesh, poly3d, mesh, insert, brep_mesh };
const ncat = @typeInfo(Cat).@"enum".fields.len;
const Counts = [ncat]u64;

/// `hidden` is true for an INSERT with group 60 = 1 or on a hidden DXF layer.
/// `lin` holds the INSERT's images of the block x, y and z axes as rows.
/// `err` bounds the spectral norm of `lin` minus the matrix of the unrounded 41, 42, 43 and 50
/// values. It is dimensionless. `Dxf.insert` derives it from the decimals of those texts.
const Edge = struct {
    target: []const u8,
    mult: u64,
    line: usize,
    hidden: bool = false,
    lin: [9]f64 = identity,
    err: f64 = 0,

    const identity = [9]f64{ 1, 0, 0, 0, 1, 0, 0, 0, 1 };
};

/// The model-space occurrences of one container. `mats` holds each composed row-vector matrix
/// from the container to model space with its occurrence count, up to `occ_cap` matrices.
/// Past the cap `over` is true and `mats` is empty. `pmin` and `pmax` are the smallest and
/// largest products of the per-INSERT smallest and largest singular values along the chains.
/// `sign` counts the occurrences with a positive and a negative determinant.
/// `err` bounds the spectral norm of each composed matrix minus the composition of the
/// unrounded INSERT matrices over every chain. By Weyl's inequality it also bounds the change
/// of each singular value and of `pmin` and `pmax`. It is dimensionless.
const Occ = struct {
    mats: std.AutoArrayHashMapUnmanaged([9]u64, u64) = .empty,
    over: bool = false,
    pmin: f64 = std.math.inf(f64),
    pmax: f64 = 0,
    sign: [2]u64 = .{ 0, 0 },
    err: f64 = 0,
};
/// The default of `Dxf.occ_cap`.
const occ_cap = 1 << 14;
/// The default of `Dxf.export_cap`. It is src/export_report.zig `occurrence_cap`, the most
/// distinct composed matrices that src/placement.zig `BlockOccurrences` keeps before it writes the
/// `product` bound.
const export_cap = 1024;
/// src/export_report.zig `class_cap`.
const class_cap = 64;

/// The DXF arbitrary axis algorithm: the OCS x and y axes of extrusion direction `n`.
fn ocsAxes(n: [3]f64) [2][3]f64 {
    const ax0 = if (@abs(n[0]) < 1.0 / 64.0 and @abs(n[1]) < 1.0 / 64.0) cross(.{ 0, 1, 0 }, n) else cross(.{ 0, 0, 1 }, n);
    const ax = unit(ax0);
    return .{ ax, unit(cross(n, ax)) };
}

fn cross(u: [3]f64, v: [3]f64) [3]f64 {
    return .{ u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0] };
}

fn unit(v: [3]f64) [3]f64 {
    const l = @sqrt(v[0] * v[0] + v[1] * v[1] + v[2] * v[2]);
    return .{ v[0] / l, v[1] / l, v[2] / l };
}

/// The INSERT block-to-parent rows: x is sx times the OCS x axis turned by the group 50
/// angle, y is sy times the turned OCS y axis, and z is sz times the extrusion direction.
fn insertLin(sx: f64, sy: f64, sz: f64, deg: f64, ext: [3]f64) [9]f64 {
    const n = unit(ext);
    const b = ocsAxes(n);
    const t = deg * std.math.pi / 180.0;
    const c = @cos(t);
    const s = @sin(t);
    var m: [9]f64 = undefined;
    for (0..3) |i| {
        m[i] = sx * (c * b[0][i] + s * b[1][i]);
        m[3 + i] = sy * (-s * b[0][i] + c * b[1][i]);
        m[6 + i] = sz * n[i];
    }
    return m;
}

/// The row-vector product `a` then `b`.
fn matMul(a: [9]f64, b: [9]f64) [9]f64 {
    var r: [9]f64 = @splat(0);
    for (0..3) |i| for (0..3) |k| for (0..3) |j| {
        r[3 * i + j] += a[3 * i + k] * b[3 * k + j];
    };
    return r;
}

/// The smallest and largest singular values of `m` by one-sided Jacobi rotations. The rotations
/// make the rows of `m` orthogonal, and the singular values are the row lengths.
fn svExtremes(m: [9]f64) [2]f64 {
    var r = [3][3]f64{ m[0..3].*, m[3..6].*, m[6..9].* };
    var sweep: usize = 0;
    while (sweep < 64) : (sweep += 1) {
        var rotated = false;
        for ([_][2]usize{ .{ 0, 1 }, .{ 0, 2 }, .{ 1, 2 } }) |pq| {
            const x = &r[pq[0]];
            const y = &r[pq[1]];
            const al = x[0] * x[0] + x[1] * x[1] + x[2] * x[2];
            const be = y[0] * y[0] + y[1] * y[1] + y[2] * y[2];
            const ga = x[0] * y[0] + x[1] * y[1] + x[2] * y[2];
            if (!(@abs(ga) > 1e-17 * @sqrt(al * be))) continue;
            rotated = true;
            const zeta = (be - al) / (2 * ga);
            const t = @as(f64, if (zeta < 0) -1 else 1) / (@abs(zeta) + @sqrt(1 + zeta * zeta));
            const c = 1 / @sqrt(1 + t * t);
            const sn = c * t;
            for (0..3) |k| {
                const xk = x[k];
                const yk = y[k];
                x[k] = c * xk - sn * yk;
                y[k] = sn * xk + c * yk;
            }
        }
        if (!rotated) break;
    }
    var lo = std.math.inf(f64);
    var hi: f64 = 0;
    for (r) |row| {
        const l = @sqrt(row[0] * row[0] + row[1] * row[1] + row[2] * row[2]);
        lo = @min(lo, l);
        hi = @max(hi, l);
    }
    return .{ lo, hi };
}

fn matDet(m: [9]f64) f64 {
    return m[0] * (m[4] * m[8] - m[5] * m[7]) - m[1] * (m[3] * m[8] - m[5] * m[6]) + m[2] * (m[3] * m[7] - m[4] * m[6]);
}

const Block = struct {
    name: []const u8,
    direct: Counts = @splat(0),
    edges: ArrayList(Edge) = .empty,
    refs: u64 = 0,
    flat: Counts = @splat(0),
    /// Model-space placements of this container through the INSERT graph.
    model_mult: u64 = 0,
    in_cycle: bool = false,
    saturated: bool = false,
    /// True when an INSERT chain from model space reaches this container and each INSERT on
    /// the chain has `Edge.hidden` false. src/complete_export.zig `Complete.blockShown` gives the same
    /// state for `.layer_class`.
    shown: bool = false,
};

const Section = enum { none, header, classes, tables, blocks, entities, objects, acdsdata, other };

const HandleKind = enum { solid3d, other };

const Pair = struct { code: i32, val: []const u8, line: usize };

const Ptr = struct { h: u64, code: i32, line: usize };

const SolidRef = struct { h: u64, line: usize, ds: bool, inline_sat: bool };

/// A DXF MESH or a td40 source mesh: counts and a Wyhash of the degree and 0-based index sequence.
/// `entries` is the vertex count plus the index count. `off` is the VWX_SOURCE value. `coords`
/// holds x, y, z per vertex in DXF units.
const MeshRec = struct { off: ?u64 = null, vertices: u64, faces: u64, entries: u64 = 0, hash: u64, line: usize = 0, coords: []const f64 = &.{} };

fn topoOrder(x: MeshRec, y: MeshRec) std.math.Order {
    if (x.vertices != y.vertices) return std.math.order(x.vertices, y.vertices);
    if (x.faces != y.faces) return std.math.order(x.faces, y.faces);
    return std.math.order(x.hash, y.hash);
}

/// Orders -0 with +0 and NaN after every number.
fn coordOrder(a: f64, b: f64) std.math.Order {
    if (std.math.isNan(a) or std.math.isNan(b)) return std.math.order(@intFromBool(std.math.isNan(a)), @intFromBool(std.math.isNan(b)));
    return std.math.order(a + 0.0, b + 0.0);
}

fn meshLess(_: void, x: MeshRec, y: MeshRec) bool {
    const t = topoOrder(x, y);
    if (t != .eq) return t == .lt;
    for (x.coords, 0..) |c, i| {
        if (i >= y.coords.len) return false;
        const o = coordOrder(c, y.coords[i]);
        if (o != .eq) return o == .lt;
    }
    return x.coords.len < y.coords.len;
}

/// The relative tolerance of a written MESH coordinate. Core writes `k * p` with `{d}`, which
/// round-trips the f64, so an exact writer differs by 0.
const mesh_coord_tol = 1e-9;

fn coordClose(got: f64, want: f64) bool {
    return @abs(got - want) <= mesh_coord_tol * @max(1.0, @abs(want));
}

/// The first vertex of `got` whose coordinate differs from `want`, or null when every coordinate is close.
/// The exporter writes a polyface vertex with 6 decimals, so each coordinate is within half a
/// unit of the sixth decimal.
fn polyCoordsDiffer(got: []const f64, want: []const f64) ?usize {
    if (got.len != want.len) return 0;
    for (got, want, 0..) |g, w, i| {
        if (!(@abs(g - w) <= 5.0e-7 * (1 + 1e-9) + 1e-12 * @abs(w))) return i / 3;
    }
    return null;
}

fn coordsDiffer(got: []const f64, want: []const f64) ?usize {
    if (got.len != want.len) return 0;
    var i: usize = 0;
    while (i < got.len) : (i += 1) {
        if (!coordClose(got[i], want[i])) return i / 3;
    }
    return null;
}

/// The DXF units per millimetre of `$INSUNITS`, as src/main.zig `Unit.k` at c2a59c85 computes them.
fn unitScale(insunits: i64) ?f64 {
    return switch (insunits) {
        4 => 1.0,
        5 => 0.1,
        6 => 0.001,
        1 => 1.0 / 25.4,
        2 => 1.0 / 304.8,
        else => null,
    };
}

fn meshHash(h: *std.hash.Wyhash, v: u32) void {
    var b: [4]u8 = undefined;
    std.mem.writeInt(u32, &b, v, .little);
    h.update(&b);
}

/// One entity with `VWX_SOURCE` xdata. src/complete_export.zig `writeTagged` writes the 1071 node offset,
/// the 1070 node type, the 1071 census index, the 1071 part and the 1071 scope offset. `hidden`
/// is true for group 60 = 1 or a hidden DXF layer, and null for layer 0 in a block. `g60` is
/// group 60 = 1 alone. `target` is the lower-case block name of an INSERT. `layer` is the
/// lower-case group 8.
const Prov = struct {
    container: usize,
    hidden: ?bool,
    layer: []const u8 = "",
    line: usize,
    polyface: bool,
    td: u64 = 0,
    index: u64 = 0,
    part: u64 = 0,
    scope: u64 = 0,
    g60: bool = false,
    type: []const u8 = "",
    target: ?[]const u8 = null,
    /// The 10, 20 and 30 groups of a POINT.
    at: ?[3]f64 = null,
};

/// The vertices (x, y, z in DXF units) and 0-based triangles of one polyface POLYLINE whose
/// `VWX_SOURCE` names a td113. `bad` holds the first face record defect.
const Decimals = struct {
    min: usize = std.math.maxInt(usize),
    max: usize = 0,

    fn add(d: *Decimals, n: usize) void {
        d.min = @min(d.min, n);
        d.max = @max(d.max, n);
    }
};

const NurbsPoly = struct { off: u64, container: usize, line: usize, verts: ArrayList(f64) = .empty, tris: ArrayList([3]u32) = .empty, bad: ?[]const u8 = null };

/// The AcDbSpline groups of one SPLINE whose `VWX_SOURCE` names a td111.
const SplineEnt = struct { off: u64, container: usize, line: usize, flags: i64, degree: i64, nknots: i64, ncp: i64, knots: []const f64, weights: []const f64, points: []const f64 };

/// The codes of the `VWX_SOURCE` values in src/complete_export.zig `writeSourceXdata` order.
const source_codes = [_]i32{ 1071, 1070, 1071, 1071, 1071 };

/// An entity in model space or a block without `VWX_SOURCE` xdata.
const Untagged = struct { line: usize, type: []const u8, target: ?[]const u8 = null, container: usize = 0 };

const max_fail_lines = 200_000;

pub const Report = struct {
    a: Allocator,
    doc: []const u8,
    out: ArrayList(u8) = .empty,
    fails: u64 = 0,
    printed: u64 = 0,
    undecided: u64 = 0,

    pub fn kv(r: *Report, key: []const u8, comptime fmt: []const u8, args: anytype) !void {
        try r.out.print(r.a, "{s}\t{s}\t" ++ fmt ++ "\n", .{ r.doc, key } ++ args);
    }

    pub fn fail(r: *Report, comptime fmt: []const u8, args: anytype) !void {
        r.fails += 1;
        if (r.printed >= max_fail_lines) return;
        r.printed += 1;
        try r.out.print(r.a, "FAIL\t{s}\t" ++ fmt ++ "\n", .{r.doc} ++ args);
    }

    pub fn undecide(r: *Report, comptime fmt: []const u8, args: anytype) !void {
        r.undecided += 1;
        if (r.printed >= max_fail_lines) return;
        r.printed += 1;
        try r.out.print(r.a, "UNDECIDED\t{s}\t" ++ fmt ++ "\n", .{r.doc} ++ args);
    }

    pub fn finish(r: *Report) !void {
        if (r.fails + r.undecided > r.printed) try r.out.print(r.a, "FAIL\t{s}\t{d} further failures and undecided rules not printed\n", .{ r.doc, r.fails + r.undecided - r.printed });
        try r.kv("failures", "{d}", .{r.fails});
        try r.kv("undecided", "{d}", .{r.undecided});
    }
};

fn lower(a: Allocator, s: []const u8) ![]const u8 {
    const o = try a.alloc(u8, s.len);
    for (s, 0..) |c, i| o[i] = std.ascii.toLower(c);
    return o;
}

fn trim(s: []const u8) []const u8 {
    return std.mem.trim(u8, s, " \t");
}

fn satAdd(x: u64, y: u64, sat: *bool) u64 {
    const r = @addWithOverflow(x, y);
    if (r[1] != 0) {
        sat.* = true;
        return std.math.maxInt(u64);
    }
    return r[0];
}

fn satMul(x: u64, y: u64, sat: *bool) u64 {
    const r = @mulWithOverflow(x, y);
    if (r[1] != 0) {
        sat.* = true;
        return std.math.maxInt(u64);
    }
    return r[0];
}

fn isFloatCode(c: i32) bool {
    return (c >= 10 and c <= 59) or (c >= 110 and c <= 149) or (c >= 210 and c <= 239) or
        (c >= 460 and c <= 469) or (c >= 1010 and c <= 1059);
}

fn isIntCode(c: i32) bool {
    return (c >= 60 and c <= 99) or (c >= 160 and c <= 179) or (c >= 270 and c <= 289) or
        (c >= 370 and c <= 389) or (c >= 400 and c <= 409) or (c >= 420 and c <= 429) or
        (c >= 440 and c <= 459) or (c >= 1060 and c <= 1071);
}

fn isPtrCode(c: i32) bool {
    return (c >= 320 and c <= 369) or (c >= 390 and c <= 399) or (c >= 480 and c <= 481) or c == 1005;
}

/// True when entity `obj` of type `t` is 3D: a solid, a 3DFACE, a MESH, a polyface, or an
/// INSERT of a block other than a `(2D)` plan block of src/complete_export.zig `PlanWriter`.
fn threeD(obj: []const Pair, t: []const u8) bool {
    if (isSolidType(t) or std.mem.eql(u8, t, "3DFACE") or std.mem.eql(u8, t, "MESH")) return true;
    if (std.mem.eql(u8, t, "POLYLINE")) return Dxf.findInt(obj, 70, 0) & 64 != 0;
    if (std.mem.eql(u8, t, "INSERT")) return !std.ascii.endsWithIgnoreCase(Dxf.findVal(obj, 2) orelse "", " (2D)");
    return false;
}

fn isSolidType(t: []const u8) bool {
    return std.mem.eql(u8, t, "3DSOLID") or std.mem.eql(u8, t, "BODY") or std.mem.eql(u8, t, "REGION") or
        std.mem.endsWith(u8, t, "SURFACE");
}

const LineReader = struct {
    data: []const u8,
    pos: usize = 0,
    line: usize = 0,

    fn nextLine(r: *LineReader) ?[]const u8 {
        if (r.pos >= r.data.len) return null;
        const start = r.pos;
        const end = std.mem.indexOfScalarPos(u8, r.data, start, '\n') orelse r.data.len;
        r.pos = if (end < r.data.len) end + 1 else end;
        r.line += 1;
        var s = r.data[start..end];
        if (s.len > 0 and s[s.len - 1] == '\r') s = s[0 .. s.len - 1];
        return s;
    }
};

pub const Dxf = struct {
    a: Allocator,
    r: *Report,
    section: Section = .none,
    sections: std.StringHashMapUnmanaged(void) = .empty,
    eof: bool = false,
    table: ?[]const u8 = null,
    handseed: ?u64 = null,
    insunits: ?i64 = null,
    handles: std.AutoHashMapUnmanaged(u64, HandleKind) = .empty,
    ptrs: ArrayList(Ptr) = .empty,
    layers: std.StringHashMapUnmanaged(bool) = .empty,
    /// The layers whose LAYER record has a negative group 62, by lower-case name.
    layers_off: std.StringHashMapUnmanaged(void) = .empty,
    ltypes: std.StringHashMapUnmanaged(void) = .empty,
    appids: std.StringHashMapUnmanaged(void) = .empty,
    block_records: std.StringHashMapUnmanaged(void) = .empty,
    /// The UCS records by lower-case name: the X axis in groups 11, 21, 31 and the Y axis in
    /// groups 12, 22, 32.
    ucs: std.StringHashMapUnmanaged([6]f64) = .empty,
    blocks: ArrayList(Block) = .empty,
    block_index: std.StringHashMapUnmanaged(usize) = .empty,
    cur_block: ?usize = null,
    pending: enum { none, polyline, attribs } = .none,
    poly: struct { flags: i64 = 0, nverts: i64 = 0, nfaces: i64 = 0, verts: i64 = 0, faces: i64 = 0, line: usize = 0, csg: bool = false, mesh_off: ?u64 = null } = .{},
    solids: ArrayList(SolidRef) = .empty,
    ds_records: std.AutoHashMapUnmanaged(u64, u32) = .empty,
    ds_lines: std.AutoHashMapUnmanaged(u64, usize) = .empty,
    xdata_apps: ArrayList(struct { name: []const u8, line: usize }) = .empty,
    prov: std.AutoArrayHashMapUnmanaged(u64, ArrayList(Prov)) = .empty,
    untagged: ArrayList(Untagged) = .empty,
    /// The MESH records of every container.
    meshes: ArrayList(MeshRec) = .empty,
    /// The polyface POLYLINEs whose `VWX_SOURCE` names a td40. src/complete_export.zig `Complete` writes a
    /// td40 as a polyface when `mesh.polyface` refuses no face. `faces` counts face records,
    /// which can differ from the td41 faces.
    mesh_polys: ArrayList(MeshRec) = .empty,
    mesh_poly_coords: ArrayList(f64) = .empty,
    /// The td113 polyfaces and the td111 SPLINE records of every container.
    nurbs_polys: ArrayList(NurbsPoly) = .empty,
    splines: ArrayList(SplineEnt) = .empty,
    /// The AcDbSpline groups of each SPLINE whose `VWX_SOURCE` names a td13, by DXF line.
    rbox: std.AutoHashMapUnmanaged(usize, SplineEnt) = .empty,
    /// The index in `nurbs_polys` of the open POLYLINE.
    nurbs_open: ?usize = null,
    /// The decimals of the 10, 20 and 30 texts of the td113 polyface vertices and of the
    /// SPLINE control points.
    poly_decimals: Decimals = .{},
    spline_decimals: Decimals = .{},
    /// The decimals of the 10, 20 and 30 texts of the polyface vertices of td84 owners.
    csg_decimals: Decimals = .{},
    /// The largest half unit of the last decimal of an INSERT 41, 42 or 43 text, and of an
    /// INSERT 50 text in degrees.
    insert_scale_half: f64 = 0,
    insert_angle_half_deg: f64 = 0,
    /// The MESH count of model space after INSERT expansion.
    model_flat_mesh: u64 = 0,
    /// The exporter sums the placements of each row with representation `mesh` into
    /// `mesh_placements`, and a td85 row written as a polyface has that representation.
    model_flat_brep_mesh: u64 = 0,
    model_saturated: bool = false,
    records: u64 = 0,
    hidden_layer_entities: u64 = 0,
    invisible_entities: u64 = 0,
    /// The entities on each `<layer> (hidden)` off layer, by lower-case layer name.
    layer_archive: std.StringHashMapUnmanaged(u64) = .empty,
    /// The entities on a `<layer> (3D)` layer that are not 3D, by entity type, with the line of
    /// the first. src/complete_export.zig `Complete.emit` puts only the 3D bodies of a Top/Plan layer there.
    layer_3d_bad: std.StringArrayHashMapUnmanaged(struct { n: u64, line: u64 }) = .empty,
    mirrored_inserts: u64 = 0,
    nonuniform_inserts: u64 = 0,
    /// The model-space occurrences of each container. `graph` fills it.
    occ: []Occ = &.{},
    /// The most distinct composed matrices that `occ` keeps per container.
    occ_cap: usize = occ_cap,
    export_cap: usize = export_cap,
    max_records: u64 = 50_000_000,

    const model: usize = 0;
    const paper: usize = 1;

    pub fn init(a: Allocator, r: *Report) !Dxf {
        var d = Dxf{ .a = a, .r = r };
        try d.blocks.append(a, .{ .name = "*model" });
        try d.blocks.append(a, .{ .name = "*paper" });
        d.blocks.items[model].model_mult = 1;
        return d;
    }

    pub fn parse(d: *Dxf, data: []const u8) !void {
        var lr = LineReader{ .data = data };
        var cur: ArrayList(Pair) = .empty;
        while (lr.nextLine()) |cl| {
            const ln = lr.line;
            const v = lr.nextLine() orelse {
                try d.r.fail("line {d}: a group code with no value line", .{ln});
                break;
            };
            const code = std.fmt.parseInt(i32, trim(cl), 10) catch {
                try d.r.fail("line {d}: group code '{s}' is not an integer", .{ ln, cl });
                return;
            };
            if (code == 0 and cur.items.len > 0) {
                try d.object(cur.items);
                cur.clearRetainingCapacity();
            }
            try cur.append(d.a, .{ .code = code, .val = v, .line = ln });
        }
        if (cur.items.len > 0) try d.object(cur.items);
        if (!d.eof) try d.r.fail("the file has no 0/EOF record", .{});
        if (d.section != .none) try d.r.fail("the last section has no ENDSEC", .{});
        try d.finish();
    }

    fn findVal(obj: []const Pair, code: i32) ?[]const u8 {
        for (obj[1..]) |p| if (p.code == code) return p.val;
        return null;
    }

    fn findFloat(obj: []const Pair, code: i32, default: f64) f64 {
        const v = findVal(obj, code) orelse return default;
        return std.fmt.parseFloat(f64, trim(v)) catch default;
    }

    /// The digits after the decimal point of `v`, up to an exponent.
    /// Half a unit of the last decimal of the number text `v`.
    fn halfUnit(v: []const u8) f64 {
        return 0.5 * std.math.pow(f64, 10, -@as(f64, @floatFromInt(decimals(v))));
    }

    fn decimals(v: []const u8) usize {
        const t = trim(v);
        const dot = std.mem.indexOfScalar(u8, t, '.') orelse return 0;
        var n: usize = 0;
        while (dot + 1 + n < t.len and std.ascii.isDigit(t[dot + 1 + n])) n += 1;
        return n;
    }

    fn findInt(obj: []const Pair, code: i32, default: i64) i64 {
        const v = findVal(obj, code) orelse return default;
        return std.fmt.parseInt(i64, trim(v), 10) catch default;
    }

    fn values(d: *Dxf, obj: []const Pair) !void {
        for (obj) |p| {
            if (isFloatCode(p.code)) {
                const f = std.fmt.parseFloat(f64, trim(p.val)) catch {
                    try d.r.fail("line {d}: code {d} value '{s}' is not a number", .{ p.line + 1, p.code, p.val });
                    continue;
                };
                if (!std.math.isFinite(f)) try d.r.fail("line {d}: code {d} value {s} is not finite", .{ p.line + 1, p.code, p.val });
            } else if (isIntCode(p.code)) {
                _ = std.fmt.parseInt(i64, trim(p.val), 10) catch
                    try d.r.fail("line {d}: code {d} value '{s}' is not an integer", .{ p.line + 1, p.code, p.val });
            }
        }
    }

    fn object(d: *Dxf, obj: []const Pair) !void {
        const t = obj[0].val;
        if (obj[0].code != 0) {
            try d.r.fail("line {d}: the file does not start with a 0 group", .{obj[0].line});
            return;
        }
        if (d.eof) {
            try d.r.fail("line {d}: {s} after EOF", .{ obj[0].line, t });
            return;
        }
        try d.values(obj);
        if (std.mem.eql(u8, t, "SECTION")) return d.sectionStart(obj);
        if (std.mem.eql(u8, t, "ENDSEC")) {
            if (d.section == .none) try d.r.fail("line {d}: ENDSEC with no open section", .{obj[0].line});
            if (d.cur_block != null) try d.r.fail("line {d}: ENDSEC inside BLOCK {s}", .{ obj[0].line, d.blocks.items[d.cur_block.?].name });
            if (d.table != null) try d.r.fail("line {d}: ENDSEC inside TABLE {s}", .{ obj[0].line, d.table.? });
            try d.endPending(obj[0].line);
            d.section = .none;
            d.cur_block = null;
            d.table = null;
            return;
        }
        if (std.mem.eql(u8, t, "EOF")) {
            d.eof = true;
            if (d.section != .none) try d.r.fail("line {d}: EOF inside a section", .{obj[0].line});
            return;
        }
        switch (d.section) {
            .none => try d.r.fail("line {d}: {s} outside a section", .{ obj[0].line, t }),
            .header, .classes, .other => {},
            .tables => try d.tableObject(obj),
            .blocks => try d.blockObject(obj),
            .entities => try d.entity(obj, if (findInt(obj, 67, 0) == 1) paper else model),
            .objects => try d.handled(obj, .other),
            .acdsdata => try d.dsRecord(obj),
        }
    }

    fn sectionStart(d: *Dxf, obj: []const Pair) !void {
        if (d.section != .none) try d.r.fail("line {d}: SECTION inside an open section", .{obj[0].line});
        const name = if (obj.len > 1 and obj[1].code == 2) obj[1].val else {
            try d.r.fail("line {d}: SECTION without a 2 name", .{obj[0].line});
            d.section = .other;
            return;
        };
        const gop = try d.sections.getOrPut(d.a, name);
        if (gop.found_existing) try d.r.fail("line {d}: second {s} section", .{ obj[0].line, name });
        const map = .{
            .{ "HEADER", Section.header },     .{ "CLASSES", Section.classes },
            .{ "TABLES", Section.tables },     .{ "BLOCKS", Section.blocks },
            .{ "ENTITIES", Section.entities }, .{ "OBJECTS", Section.objects },
            .{ "ACDSDATA", Section.acdsdata },
        };
        d.section = .other;
        inline for (map) |m| {
            if (std.mem.eql(u8, name, m[0])) d.section = m[1];
        }
        if (d.section == .header) {
            var i: usize = 2;
            while (i + 1 < obj.len) : (i += 1) {
                if (obj[i].code == 9 and std.mem.eql(u8, obj[i].val, "$HANDSEED") and obj[i + 1].code == 5) {
                    d.handseed = std.fmt.parseInt(u64, trim(obj[i + 1].val), 16) catch null;
                    if (d.handseed == null) try d.r.fail("line {d}: $HANDSEED '{s}' is not hex", .{ obj[i + 1].line, obj[i + 1].val });
                }
                if (obj[i].code == 9 and std.mem.eql(u8, obj[i].val, "$INSUNITS") and obj[i + 1].code == 70)
                    d.insunits = std.fmt.parseInt(i64, trim(obj[i + 1].val), 10) catch null;
            }
        }
    }

    /// Records the object's handle and its handle references.
    fn handled(d: *Dxf, obj: []const Pair, kind: HandleKind) !void {
        const t = obj[0].val;
        const hcode: i32 = if (std.mem.eql(u8, t, "DIMSTYLE")) 105 else 5;
        var have = false;
        for (obj[1..]) |p| {
            if (p.code == hcode and !have) {
                have = true;
                const h = std.fmt.parseInt(u64, trim(p.val), 16) catch {
                    try d.r.fail("line {d}: {s} handle '{s}' is not hex", .{ p.line, t, p.val });
                    continue;
                };
                if (h == 0) {
                    try d.r.fail("line {d}: {s} has handle 0", .{ p.line, t });
                    continue;
                }
                const gop = try d.handles.getOrPut(d.a, h);
                if (gop.found_existing) try d.r.fail("line {d}: {s} repeats handle {X}", .{ p.line, t, h });
                gop.value_ptr.* = kind;
            } else if (isPtrCode(p.code)) {
                const h = std.fmt.parseInt(u64, trim(p.val), 16) catch {
                    try d.r.fail("line {d}: code {d} reference '{s}' is not hex", .{ p.line, p.code, p.val });
                    continue;
                };
                if (h != 0) try d.ptrs.append(d.a, .{ .h = h, .code = p.code, .line = p.line });
            }
        }
        if (!have) try d.r.fail("line {d}: {s} has no handle", .{ obj[0].line, t });
    }

    fn tableObject(d: *Dxf, obj: []const Pair) !void {
        const t = obj[0].val;
        if (std.mem.eql(u8, t, "TABLE")) {
            if (d.table != null) try d.r.fail("line {d}: TABLE inside TABLE {s}", .{ obj[0].line, d.table.? });
            d.table = findVal(obj, 2) orelse "";
            return d.handled(obj, .other);
        }
        if (std.mem.eql(u8, t, "ENDTAB")) {
            if (d.table == null) try d.r.fail("line {d}: ENDTAB with no TABLE", .{obj[0].line});
            d.table = null;
            return;
        }
        const tab = d.table orelse {
            try d.r.fail("line {d}: {s} outside a TABLE", .{ obj[0].line, t });
            return;
        };
        if (!std.mem.eql(u8, tab, t)) try d.r.fail("line {d}: {s} inside TABLE {s}", .{ obj[0].line, t, tab });
        try d.handled(obj, .other);
        const name = try lower(d.a, findVal(obj, 2) orelse "");
        if (std.mem.eql(u8, t, "LAYER")) {
            const hidden = findInt(obj, 62, 7) < 0 or (findInt(obj, 70, 0) & 1) != 0;
            const gop = try d.layers.getOrPut(d.a, name);
            if (gop.found_existing) try d.r.fail("line {d}: second LAYER {s}", .{ obj[0].line, name });
            gop.value_ptr.* = hidden;
            if (findInt(obj, 62, 7) < 0) try d.layers_off.put(d.a, name, {});
        } else if (std.mem.eql(u8, t, "LTYPE")) {
            try d.ltypes.put(d.a, name, {});
        } else if (std.mem.eql(u8, t, "APPID")) {
            try d.appids.put(d.a, name, {});
        } else if (std.mem.eql(u8, t, "UCS")) {
            var axes: [6]f64 = undefined;
            for ([_]i32{ 11, 21, 31, 12, 22, 32 }, 0..) |code, i| axes[i] = findFloat(obj, code, 0);
            try d.ucs.put(d.a, name, axes);
        } else if (std.mem.eql(u8, t, "BLOCK_RECORD")) {
            const gop = try d.block_records.getOrPut(d.a, name);
            if (gop.found_existing) try d.r.fail("line {d}: second BLOCK_RECORD {s}", .{ obj[0].line, name });
        }
    }

    fn blockObject(d: *Dxf, obj: []const Pair) !void {
        const t = obj[0].val;
        if (std.mem.eql(u8, t, "BLOCK")) {
            if (d.cur_block) |b| try d.r.fail("line {d}: BLOCK inside BLOCK {s}", .{ obj[0].line, d.blocks.items[b].name });
            try d.handled(obj, .other);
            const name = try lower(d.a, findVal(obj, 2) orelse "");
            if (name.len == 0) try d.r.fail("line {d}: BLOCK without a name", .{obj[0].line});
            const gop = try d.block_index.getOrPut(d.a, name);
            if (gop.found_existing) {
                try d.r.fail("line {d}: second BLOCK {s}", .{ obj[0].line, name });
            } else {
                gop.value_ptr.* = d.blocks.items.len;
                try d.blocks.append(d.a, .{ .name = name });
            }
            d.cur_block = gop.value_ptr.*;
            if (!d.block_records.contains(name)) try d.r.fail("line {d}: BLOCK {s} has no BLOCK_RECORD", .{ obj[0].line, name });
            return;
        }
        if (std.mem.eql(u8, t, "ENDBLK")) {
            try d.endPending(obj[0].line);
            if (d.cur_block == null) try d.r.fail("line {d}: ENDBLK with no BLOCK", .{obj[0].line});
            d.cur_block = null;
            return d.handled(obj, .other);
        }
        const b = d.cur_block orelse {
            try d.r.fail("line {d}: {s} in BLOCKS outside a BLOCK", .{ obj[0].line, t });
            return;
        };
        try d.entity(obj, b);
    }

    /// The offset and td of the `VWX_SOURCE` xdata of `obj`.
    fn sourceOf(obj: []const Pair) ?struct { off: u64, td: u64 } {
        var i: usize = 1;
        while (i + 2 < obj.len) : (i += 1) {
            if (obj[i].code != 1001 or !std.mem.eql(u8, obj[i].val, "VWX_SOURCE")) continue;
            if (obj[i + 1].code != 1071 or obj[i + 2].code != 1070) return null;
            const off = std.fmt.parseInt(u64, trim(obj[i + 1].val), 10) catch return null;
            const td = std.fmt.parseInt(u64, trim(obj[i + 2].val), 10) catch return null;
            return .{ .off = off, .td = td };
        }
        return null;
    }

    /// Reads the AcDbSpline groups of a SPLINE in the order of src/nurbs_nodes.zig
    /// `writeSplineBody`.
    fn splineRead(d: *Dxf, obj: []const Pair, off: u64, container: usize) !void {
        var knots: ArrayList(f64) = .empty;
        var weights: ArrayList(f64) = .empty;
        var points: ArrayList(f64) = .empty;
        for (obj[1..]) |p| {
            if (p.code == 1001) break;
            const f = if (isFloatCode(p.code)) std.fmt.parseFloat(f64, trim(p.val)) catch std.math.nan(f64) else 0;
            switch (p.code) {
                40 => try knots.append(d.a, f),
                41 => try weights.append(d.a, f),
                10, 20, 30 => {
                    try points.append(d.a, f);
                    d.spline_decimals.add(decimals(p.val));
                },
                else => {},
            }
        }
        try d.splines.append(d.a, .{ .off = off, .container = container, .line = obj[0].line, .flags = findInt(obj, 70, -1), .degree = findInt(obj, 71, -1), .nknots = findInt(obj, 72, -1), .ncp = findInt(obj, 73, -1), .knots = knots.items, .weights = weights.items, .points = points.items });
    }

    fn endPending(d: *Dxf, line: usize) !void {
        if (d.pending == .polyline) try d.r.fail("line {d}: POLYLINE at line {d} has no SEQEND", .{ line, d.poly.line });
        if (d.pending == .attribs) try d.r.fail("line {d}: INSERT attributes have no SEQEND", .{line});
        d.pending = .none;
        d.nurbs_open = null;
    }

    fn polylineEnd(d: *Dxf, line: usize) !void {
        const p = d.poly;
        if (p.flags & 64 != 0) {
            if (p.verts < 3 or p.faces < 1) try d.r.fail("line {d}: polyface at line {d} holds {d} vertices and {d} faces", .{ line, p.line, p.verts, p.faces });
            if (p.nverts != p.verts) try d.r.fail("line {d}: polyface at line {d} declares {d} vertices and holds {d}", .{ line, p.line, p.nverts, p.verts });
            if (p.nfaces != p.faces) try d.r.fail("line {d}: polyface at line {d} declares {d} faces and holds {d}", .{ line, p.line, p.nfaces, p.faces });
            if (p.mesh_off) |o| try d.mesh_polys.append(d.a, .{ .off = o, .vertices = @intCast(p.verts), .faces = @intCast(p.faces), .hash = 0, .line = p.line, .coords = d.mesh_poly_coords.items });
        } else if (p.flags & 16 != 0) {
            if (p.nverts * p.nfaces != p.verts) try d.r.fail("line {d}: polygon mesh at line {d} declares {d}x{d} and holds {d} vertices", .{ line, p.line, p.nverts, p.nfaces, p.verts });
        }
    }

    fn entity(d: *Dxf, obj: []const Pair, container: usize) !void {
        const t = obj[0].val;
        const line = obj[0].line;
        d.records += 1;
        if (d.records == d.max_records + 1) try d.r.fail("line {d}: more than {d} records; the export is not bounded", .{ line, d.max_records });
        try d.handled(obj, if (isSolidType(t)) .solid3d else .other);
        try d.styleRefs(obj, container);

        if (std.mem.eql(u8, t, "VERTEX")) {
            if (d.pending != .polyline) return d.r.fail("line {d}: VERTEX outside a POLYLINE", .{line});
            const f = findInt(obj, 70, 0);
            if (d.poly.flags & 64 != 0) {
                if (f & 128 != 0 and f & 64 == 0) {
                    d.poly.faces += 1;
                    if (d.nurbs_open) |ni| {
                        const np = &d.nurbs_polys.items[ni];
                        var tri: [3]u32 = undefined;
                        for (&tri, 0..) |*x, j| {
                            const ix = findInt(obj, @intCast(71 + j), 0);
                            if (ix <= 0 or ix > np.verts.items.len / 3) np.bad = np.bad orelse "a face index is not a positive index of a vertex before it";
                            x.* = @intCast(@max(ix - 1, 0));
                        }
                        if (findInt(obj, 74, 0) != 0) np.bad = np.bad orelse "a face record holds a fourth index at code 74";
                        try np.tris.append(d.a, tri);
                    }
                    var k: i32 = 71;
                    while (k <= 74) : (k += 1) {
                        const ix = findInt(obj, k, 0);
                        if (k <= 73 and ix == 0) try d.r.fail("line {d}: polyface face has index 0 at code {d}", .{ line, k });
                        if (@abs(ix) > d.poly.nverts) try d.r.fail("line {d}: polyface face index {d} is above the {d} vertices", .{ line, ix, d.poly.nverts });
                    }
                } else {
                    d.poly.verts += 1;
                    if (d.poly.mesh_off != null)
                        try d.mesh_poly_coords.appendSlice(d.a, &.{ findFloat(obj, 10, std.math.nan(f64)), findFloat(obj, 20, std.math.nan(f64)), findFloat(obj, 30, std.math.nan(f64)) });
                    if (d.nurbs_open) |ni| {
                        const np = &d.nurbs_polys.items[ni];
                        if (f != 192) np.bad = np.bad orelse "a vertex record has flags other than 192";
                        try np.verts.appendSlice(d.a, &.{ findFloat(obj, 10, std.math.nan(f64)), findFloat(obj, 20, std.math.nan(f64)), findFloat(obj, 30, std.math.nan(f64)) });
                        for ([_]i32{ 10, 20, 30 }) |c| if (findVal(obj, c)) |v| d.poly_decimals.add(decimals(v));
                    }
                    if (d.poly.csg) for ([_]i32{ 10, 20, 30 }) |c| if (findVal(obj, c)) |v| d.csg_decimals.add(decimals(v));
                }
            } else d.poly.verts += 1;
            return;
        }
        if (std.mem.eql(u8, t, "ATTRIB")) {
            if (d.pending != .attribs) try d.r.fail("line {d}: ATTRIB outside an INSERT", .{line});
            return;
        }
        if (std.mem.eql(u8, t, "SEQEND")) {
            if (d.pending == .none) try d.r.fail("line {d}: SEQEND with no POLYLINE or INSERT", .{line});
            if (d.pending == .polyline) try d.polylineEnd(line);
            d.pending = .none;
            d.nurbs_open = null;
            return;
        }
        try d.endPending(line);

        const c = &d.blocks.items[container].direct;
        c[@intFromEnum(Cat.entities)] += 1;
        if (findInt(obj, 60, 0) == 1) d.invisible_entities += 1;
        const ent_layer = try lower(d.a, findVal(obj, 8) orelse "0");
        if (std.mem.endsWith(u8, ent_layer, " (hidden)")) {
            const g = try d.layer_archive.getOrPut(d.a, ent_layer);
            g.value_ptr.* = if (g.found_existing) g.value_ptr.* + 1 else 1;
        }
        if (std.mem.endsWith(u8, ent_layer, " (3d)") and !threeD(obj, t)) {
            const g = try d.layer_3d_bad.getOrPut(d.a, t);
            if (!g.found_existing) g.value_ptr.* = .{ .n = 0, .line = line };
            g.value_ptr.n += 1;
        }
        if (isSolidType(t)) {
            c[@intFromEnum(Cat.solid3d)] += 1;
            const h = std.fmt.parseInt(u64, trim(findVal(obj, 5) orelse "0"), 16) catch 0;
            try d.solids.append(d.a, .{ .h = h, .line = line, .ds = findInt(obj, 290, 0) == 1, .inline_sat = findVal(obj, 1) != null });
        } else if (std.mem.eql(u8, t, "3DFACE")) {
            c[@intFromEnum(Cat.face3d)] += 1;
        } else if (std.mem.eql(u8, t, "MESH")) {
            c[@intFromEnum(Cat.mesh)] += 1;
            try d.meshCheck(obj);
        } else if (std.mem.eql(u8, t, "POLYLINE")) {
            const f = findInt(obj, 70, 0);
            const mesh_off: ?u64 = if (f & 64 != 0) if (sourceOf(obj)) |so| (if (so.td == mesh_td) so.off else null) else null else null;
            const brep = f & 64 != 0 and if (sourceOf(obj)) |so| so.td == brep_td else false;
            if (mesh_off != null) c[@intFromEnum(Cat.mesh)] += 1 else if (brep) c[@intFromEnum(Cat.brep_mesh)] += 1 else if (f & 64 != 0) c[@intFromEnum(Cat.polyface)] += 1 else if (f & 16 != 0) c[@intFromEnum(Cat.pmesh)] += 1 else if (f & 8 != 0) c[@intFromEnum(Cat.poly3d)] += 1;
            d.pending = .polyline;
            d.poly = .{ .flags = f, .nverts = findInt(obj, 71, 0), .nfaces = findInt(obj, 72, 0), .line = line, .csg = if (sourceOf(obj)) |so| so.td == csg_td else false, .mesh_off = mesh_off };
            d.mesh_poly_coords = .empty;
            if (f & 64 != 0) if (sourceOf(obj)) |so| if (so.td == nc.surface_td) {
                d.nurbs_open = d.nurbs_polys.items.len;
                try d.nurbs_polys.append(d.a, .{ .off = so.off, .container = container, .line = line });
            };
        } else if (std.mem.eql(u8, t, "SPLINE")) {
            if (sourceOf(obj)) |so| {
                if (so.td == nc.curve_td) try d.splineRead(obj, so.off, container);
                if (so.td == rbox_td) try d.rbox.put(d.a, line, try rboxRead(d.a, obj, so.off, container));
            }
        } else if (std.mem.eql(u8, t, "INSERT")) {
            c[@intFromEnum(Cat.insert)] += 1;
            try d.insert(obj, container);
        }
    }

    /// Reads the AcDbSubDMesh groups: 92 and the 10 vertices, 93 and the face list of a count
    /// followed by that many 0-based indices, 94 and 2 indices per edge, 95 and a 140 value per crease.
    fn meshCheck(d: *Dxf, obj: []const Pair) !void {
        const line = obj[0].line;
        var i: usize = 1;
        while (i < obj.len and obj[i].code != 92) i += 1;
        if (i == obj.len) return d.r.fail("line {d}: MESH without a 92 vertex count", .{line});
        const nv = std.fmt.parseInt(u64, trim(obj[i].val), 10) catch return d.r.fail("line {d}: MESH 92 is not a count", .{line});
        i += 1;
        var verts: u64 = 0;
        var coords: ArrayList(f64) = .empty;
        while (i < obj.len and (obj[i].code == 10 or obj[i].code == 20 or obj[i].code == 30)) : (i += 1) {
            const axis: usize = @intCast(@divTrunc(obj[i].code, 10) - 1);
            if (axis == 0) {
                verts += 1;
                try coords.appendNTimes(d.a, std.math.nan(f64), 3);
            }
            const c = std.fmt.parseFloat(f64, trim(obj[i].val)) catch std.math.nan(f64);
            if (verts > 0) coords.items[coords.items.len - 3 + axis] = c;
        }
        if (verts != nv) try d.r.fail("line {d}: MESH declares {d} vertices and holds {d}", .{ line, nv, verts });
        if (i == obj.len or obj[i].code != 93) return d.r.fail("line {d}: MESH has no 93 face list after its vertices", .{line});
        const size = std.fmt.parseInt(u64, trim(obj[i].val), 10) catch return d.r.fail("line {d}: MESH 93 is not a count", .{line});
        i += 1;
        var h = std.hash.Wyhash.init(0);
        var faces: u64 = 0;
        var used: u64 = 0;
        while (used < size) {
            if (i == obj.len or obj[i].code != 90) return d.r.fail("line {d}: MESH face list holds {d} of its {d} entries", .{ line, used, size });
            const deg = std.fmt.parseInt(u32, trim(obj[i].val), 10) catch 0;
            if (deg < 3) try d.r.fail("line {d}: MESH face with {d} vertices", .{ obj[i].line, deg });
            meshHash(&h, deg);
            i += 1;
            used += 1;
            faces += 1;
            var k: u32 = 0;
            while (k < deg) : (k += 1) {
                if (i == obj.len or obj[i].code != 90 or used == size) return d.r.fail("line {d}: MESH face list ends inside a face of {d} vertices", .{ line, deg });
                const v = std.fmt.parseInt(i64, trim(obj[i].val), 10) catch -1;
                if (v < 0 or v >= nv) try d.r.fail("line {d}: MESH face index {d} is outside the {d} vertices", .{ obj[i].line, v, nv });
                meshHash(&h, @intCast(@max(v, 0)));
                i += 1;
                used += 1;
            }
        }
        if (faces == 0) try d.r.fail("line {d}: MESH holds no face", .{line});
        if (i < obj.len and obj[i].code == 94) {
            const ne = std.fmt.parseInt(u64, trim(obj[i].val), 10) catch 0;
            i += 1;
            var k: u64 = 0;
            while (k < 2 * ne) : (k += 1) {
                if (i == obj.len or obj[i].code != 90) return d.r.fail("line {d}: MESH edge list holds fewer than 2 x {d} entries", .{ line, ne });
                const v = std.fmt.parseInt(i64, trim(obj[i].val), 10) catch -1;
                if (v < 0 or v >= nv) try d.r.fail("line {d}: MESH edge index {d} is outside the {d} vertices", .{ obj[i].line, v, nv });
                i += 1;
            }
        } else try d.r.fail("line {d}: MESH has no 94 edge count after its face list", .{line});
        var off: ?u64 = null;
        var x: usize = 1;
        while (x + 1 < obj.len) : (x += 1) {
            if (obj[x].code == 1001 and std.mem.eql(u8, obj[x].val, "VWX_SOURCE") and obj[x + 1].code == 1071)
                off = std.fmt.parseInt(u64, trim(obj[x + 1].val), 10) catch null;
        }
        try d.meshes.append(d.a, .{ .off = off, .vertices = nv, .faces = faces, .entries = nv + size - faces, .hash = h.final(), .line = line, .coords = coords.items });
    }

    fn styleRefs(d: *Dxf, obj: []const Pair, container: usize) !void {
        const layer = try lower(d.a, findVal(obj, 8) orelse "0");
        const hidden = d.layers.get(layer);
        if (hidden == null) try d.r.fail("line {d}: {s} names layer {s}, which the LAYER table lacks", .{ obj[0].line, obj[0].val, layer });
        if (hidden orelse false) d.hidden_layer_entities += 1;
        if (findVal(obj, 6)) |lt| {
            const l = try lower(d.a, lt);
            if (!std.mem.eql(u8, l, "bylayer") and !std.mem.eql(u8, l, "byblock") and !d.ltypes.contains(l))
                try d.r.fail("line {d}: linetype {s} is not in the LTYPE table", .{ obj[0].line, lt });
        }
        var tags: usize = 0;
        var i: usize = 1;
        while (i < obj.len) : (i += 1) {
            if (obj[i].code != 1001) continue;
            try d.xdata_apps.append(d.a, .{ .name = obj[i].val, .line = obj[i].line });
            if (!std.mem.eql(u8, obj[i].val, "VWX_SOURCE")) continue;
            tags += 1;
            if (tags == 2) try d.r.fail("line {d}: {s} holds a second VWX_SOURCE xdata", .{ obj[0].line, obj[0].val });
            var v: [source_codes.len]u64 = undefined;
            var ok = true;
            for (source_codes, 0..) |code, j| {
                const at = i + 1 + j;
                if (at >= obj.len or obj[at].code != code) {
                    ok = false;
                    break;
                }
                v[j] = std.fmt.parseInt(u64, trim(obj[at].val), 10) catch {
                    ok = false;
                    break;
                };
            }
            if (!ok) {
                try d.r.fail("line {d}: VWX_SOURCE xdata of {s} does not hold 1071 offset, 1070 type, 1071 index, 1071 part and 1071 scope", .{ obj[i].line, obj[0].val });
                continue;
            }
            const off = v[0];
            const g60 = findInt(obj, 60, 0) == 1;
            const ent_hidden: ?bool = if (g60 or (hidden orelse false))
                true
            else if (std.mem.eql(u8, layer, "0") and container > paper) null else false;
            const gop = try d.prov.getOrPut(d.a, off);
            if (!gop.found_existing) gop.value_ptr.* = .empty;
            const polyface = std.mem.eql(u8, obj[0].val, "POLYLINE") and findInt(obj, 70, 0) & 64 != 0;
            const target = if (std.mem.eql(u8, obj[0].val, "INSERT")) try lower(d.a, findVal(obj, 2) orelse "") else null;
            const nan = std.math.nan(f64);
            const at: ?[3]f64 = if (std.mem.eql(u8, obj[0].val, "POINT")) .{ findFloat(obj, 10, nan), findFloat(obj, 20, nan), findFloat(obj, 30, nan) } else null;
            try gop.value_ptr.append(d.a, .{ .container = container, .hidden = ent_hidden, .layer = layer, .line = obj[0].line, .polyface = polyface, .td = v[1], .index = v[2], .part = v[3], .scope = v[4], .g60 = g60, .type = obj[0].val, .target = target, .at = at });
        }
        // src/record_attrs.zig `writeAttdefs` writes one ATTDEF per record field, and a field has no stream node.
        if (tags == 0 and container != paper and !isSubRecord(obj[0].val) and !std.mem.eql(u8, obj[0].val, "ATTDEF")) {
            const target = if (std.mem.eql(u8, obj[0].val, "INSERT")) try lower(d.a, findVal(obj, 2) orelse "") else null;
            try d.untagged.append(d.a, .{ .line = obj[0].line, .type = obj[0].val, .target = target, .container = container });
        }
    }

    /// VERTEX, SEQEND and ATTRIB belong to the POLYLINE or INSERT before them.
    fn isSubRecord(t: []const u8) bool {
        return std.mem.eql(u8, t, "VERTEX") or std.mem.eql(u8, t, "SEQEND") or std.mem.eql(u8, t, "ATTRIB");
    }

    fn insert(d: *Dxf, obj: []const Pair, container: usize) !void {
        const line = obj[0].line;
        const name = try lower(d.a, findVal(obj, 2) orelse "");
        const sx = findFloat(obj, 41, 1);
        const sy = findFloat(obj, 42, 1);
        const sz = findFloat(obj, 43, 1);
        if (sx == 0 or sy == 0 or sz == 0) try d.r.fail("line {d}: INSERT {s} has a zero scale {d} {d} {d}", .{ line, name, sx, sy, sz });
        if (sx < 0 or sy < 0 or sz < 0) d.mirrored_inserts += 1;
        if (@abs(sx) != @abs(sy) or @abs(sy) != @abs(sz)) d.nonuniform_inserts += 1;
        const ex = findFloat(obj, 210, 0);
        const ey = findFloat(obj, 220, 0);
        const ez = findFloat(obj, 230, 1);
        const zero_ext = ex * ex + ey * ey + ez * ez < 1e-24;
        if (zero_ext) try d.r.fail("line {d}: INSERT {s} has a zero extrusion vector", .{ line, name });
        const lin = if (zero_ext) Edge.identity else insertLin(sx, sy, sz, findFloat(obj, 50, 0), .{ ex, ey, ez });
        // `lin` is S R B with S the scales, R the rotation by group 50 and B the extrusion
        // frame. Each text differs from its value by at most half a unit of its last decimal.
        // The S change adds at most that scale half unit. The R change adds at most the largest
        // scale times the angle half unit in radians. An absent group is its exact default.
        // Groups 210, 220 and 230 are taken as exact.
        var ds: f64 = 0;
        for ([_]i32{ 41, 42, 43 }) |c| if (findVal(obj, c)) |v| {
            ds = @max(ds, halfUnit(v));
        };
        const da: f64 = if (findVal(obj, 50)) |v| halfUnit(v) else 0;
        d.insert_scale_half = @max(d.insert_scale_half, ds);
        d.insert_angle_half_deg = @max(d.insert_angle_half_deg, da);
        const err = ds + (@max(@abs(sx), @abs(sy), @abs(sz)) + ds) * da * std.math.pi / 180.0;
        const cols: u64 = @intCast(@max(1, findInt(obj, 70, 1)));
        const rows: u64 = @intCast(@max(1, findInt(obj, 71, 1)));
        var sat = false;
        const hidden = findInt(obj, 60, 0) == 1 or (d.layers.get(try lower(d.a, findVal(obj, 8) orelse "0")) orelse false);
        try d.blocks.items[container].edges.append(d.a, .{ .target = name, .mult = satMul(cols, rows, &sat), .line = line, .hidden = hidden, .lin = lin, .err = err });
        if (findInt(obj, 66, 0) == 1) d.pending = .attribs;
    }

    fn dsRecord(d: *Dxf, obj: []const Pair) !void {
        if (!std.mem.eql(u8, obj[0].val, "ACDSRECORD")) return;
        var h: ?u64 = null;
        var i: usize = 1;
        while (i < obj.len) : (i += 1) {
            if (obj[i].code == 320 and h == null) h = std.fmt.parseInt(u64, trim(obj[i].val), 16) catch null;
            if (obj[i].code == 2 and std.mem.eql(u8, obj[i].val, "ASM_Data")) break;
        }
        if (i >= obj.len) return;
        const target = h orelse return d.r.fail("line {d}: ASM_Data record without a 320 owner", .{obj[0].line});
        const gop = try d.ds_records.getOrPut(d.a, target);
        gop.value_ptr.* = if (gop.found_existing) gop.value_ptr.* + 1 else 1;
        try d.ds_lines.put(d.a, target, obj[0].line);
        var declared: i64 = -1;
        var bytes: ArrayList(u8) = .empty;
        defer bytes.deinit(d.a);
        for (obj[i + 1 ..]) |p| {
            if (p.code == 94 and declared < 0) declared = std.fmt.parseInt(i64, trim(p.val), 10) catch -1;
            if (p.code != 310) continue;
            const hex = trim(p.val);
            if (hex.len % 2 != 0) return d.r.fail("line {d}: 310 line of odd length", .{p.line});
            const start = bytes.items.len;
            try bytes.resize(d.a, start + hex.len / 2);
            _ = std.fmt.hexToBytes(bytes.items[start..], hex) catch return d.r.fail("line {d}: 310 line is not hex", .{p.line});
        }
        if (declared != @as(i64, @intCast(bytes.items.len)))
            try d.r.fail("line {d}: ASM_Data for {X} declares {d} bytes and holds {d}", .{ obj[0].line, target, declared, bytes.items.len });
        const b = bytes.items;
        if (!std.mem.startsWith(u8, b, "ACIS BinaryFile") and !std.mem.startsWith(u8, b, "ASM BinaryFile"))
            try d.r.fail("line {d}: ASM_Data for {X} has no ACIS or ASM binary header", .{ obj[0].line, target });
        const tail = b[b.len -| 64..];
        // SAB stores the end marker as the tokens "End", "of", "ASM" or "ACIS", then "data".
        const ends = [_][]const u8{ "\x0e\x03End\x0e\x02of\x0e\x03ASM\x0d\x04data", "\x0e\x03End\x0e\x02of\x0e\x04ACIS\x0d\x04data", "End-of-ACIS-data", "End-of-ASM-data" };
        var ended = false;
        for (ends) |e| ended = ended or std.mem.indexOf(u8, tail, e) != null;
        if (!ended)
            try d.r.fail("line {d}: ASM_Data for {X} has no end-of-data marker", .{ obj[0].line, target });
    }

    fn finish(d: *Dxf) !void {
        var top: u64 = 0;
        var it = d.handles.keyIterator();
        while (it.next()) |h| top = @max(top, h.*);
        if (d.handseed) |s| {
            if (s <= top) try d.r.fail("$HANDSEED {X} is not above the highest handle {X}", .{ s, top });
        } else try d.r.fail("the HEADER has no $HANDSEED", .{});
        var unresolved: u64 = 0;
        for (d.ptrs.items) |p| {
            if (!d.handles.contains(p.h)) {
                unresolved += 1;
                try d.r.fail("line {d}: code {d} names handle {X}, which no object holds", .{ p.line, p.code, p.h });
            }
        }
        for (d.xdata_apps.items) |x| {
            if (!d.appids.contains(try lower(d.a, x.name))) try d.r.fail("line {d}: xdata application {s} is not in the APPID table", .{ x.line, x.name });
        }
        var it2 = d.block_records.keyIterator();
        while (it2.next()) |n| {
            if (!d.block_index.contains(n.*)) try d.r.fail("BLOCK_RECORD {s} has no BLOCK", .{n.*});
        }
        for (d.solids.items) |s| {
            const n = d.ds_records.get(s.h) orelse 0;
            if (s.ds and n != 1) try d.r.fail("line {d}: 3D body {X} has {d} ASM_Data records", .{ s.line, s.h, n });
            if (!s.ds and !s.inline_sat) try d.r.fail("line {d}: 3D body {X} holds no body data", .{ s.line, s.h });
        }
        var it3 = d.ds_records.keyIterator();
        while (it3.next()) |h| {
            if (d.handles.get(h.*) != .solid3d) try d.r.fail("line {d}: ASM_Data names {X}, which is not a 3D body", .{ d.ds_lines.get(h.*) orelse 0, h.* });
        }
        try d.graph();
        try d.r.kv("dxf_records", "{d}", .{d.records});
        try d.r.kv("dxf_handles", "{d}", .{d.handles.count()});
        try d.r.kv("dxf_unresolved_refs", "{d}", .{unresolved});
        try d.r.kv("dxf_layers", "{d}", .{d.layers.count()});
        var hl: u64 = 0;
        var it4 = d.layers.valueIterator();
        while (it4.next()) |v| hl += @intFromBool(v.*);
        try d.r.kv("dxf_hidden_layers", "{d}", .{hl});
        try d.r.kv("dxf_hidden_layer_entities", "{d}", .{d.hidden_layer_entities});
        try d.r.kv("dxf_invisible_entities", "{d}", .{d.invisible_entities});
        try d.r.kv("dxf_mirrored_inserts", "{d}", .{d.mirrored_inserts});
        try d.r.kv("dxf_nonuniform_inserts", "{d}", .{d.nonuniform_inserts});
        try d.r.kv("dxf_asm_records", "{d}", .{d.ds_records.count()});
    }

    fn graph(d: *Dxf) !void {
        const n = d.blocks.items.len;
        const color = try d.a.alloc(u8, n);
        @memset(color, 0);
        var post: ArrayList(usize) = .empty;
        var targets = try d.a.alloc([]?usize, n);
        var missing: u64 = 0;
        for (d.blocks.items, 0..) |*b, i| {
            targets[i] = try d.a.alloc(?usize, b.edges.items.len);
            for (b.edges.items, 0..) |e, k| {
                targets[i][k] = d.block_index.get(e.target);
                if (targets[i][k]) |t| {
                    d.blocks.items[t].refs += 1;
                } else {
                    missing += 1;
                    try d.r.fail("line {d}: INSERT names block {s}, which BLOCKS lacks", .{ e.line, e.target });
                }
            }
        }
        var cycles: u64 = 0;
        const Frame = struct { b: usize, k: usize };
        var stack: ArrayList(Frame) = .empty;
        for (0..n) |root| {
            if (color[root] != 0) continue;
            try stack.append(d.a, .{ .b = root, .k = 0 });
            color[root] = 1;
            while (stack.items.len > 0) {
                const f = &stack.items[stack.items.len - 1];
                if (f.k < targets[f.b].len) {
                    const k = f.k;
                    f.k += 1;
                    const t = targets[f.b][k] orelse continue;
                    if (color[t] == 1) {
                        cycles += 1;
                        d.blocks.items[t].in_cycle = true;
                        d.blocks.items[f.b].in_cycle = true;
                        try d.r.fail("line {d}: block {s} inserts {s}, which is on the current insert path (cycle)", .{ d.blocks.items[f.b].edges.items[k].line, d.blocks.items[f.b].name, d.blocks.items[t].name });
                    } else if (color[t] == 0) {
                        color[t] = 1;
                        try stack.append(d.a, .{ .b = t, .k = 0 });
                    }
                } else {
                    color[f.b] = 2;
                    try post.append(d.a, f.b);
                    _ = stack.pop();
                }
            }
        }
        // Bottom-up flattened counts, memoized per block.
        for (post.items) |b| {
            var blk = &d.blocks.items[b];
            blk.flat = blk.direct;
            for (blk.edges.items, 0..) |e, k| {
                const t = targets[b][k] orelse continue;
                const child = d.blocks.items[t];
                if (child.in_cycle or color[t] != 2) {
                    blk.in_cycle = true;
                    continue;
                }
                if (child.saturated) blk.saturated = true;
                for (0..ncat) |c| blk.flat[c] = satAdd(blk.flat[c], satMul(e.mult, child.flat[c], &blk.saturated), &blk.saturated);
            }
        }
        // Top-down model-space multiplicity and shown state, in reverse post-order.
        d.blocks.items[model].shown = true;
        var i = post.items.len;
        while (i > 0) {
            i -= 1;
            const b = post.items[i];
            const m = d.blocks.items[b].model_mult;
            if (m == 0) continue;
            for (d.blocks.items[b].edges.items, 0..) |e, k| {
                const t = targets[b][k] orelse continue;
                var sat = false;
                d.blocks.items[t].model_mult = satAdd(d.blocks.items[t].model_mult, satMul(m, e.mult, &sat), &sat);
                if (d.blocks.items[b].shown and !e.hidden) d.blocks.items[t].shown = true;
            }
        }
        try d.occurrences(post.items, targets);
        var reused: u64 = 0;
        var unref: u64 = 0;
        var empty_targets: u64 = 0;
        var saturated: u64 = 0;
        for (d.blocks.items[2..]) |b| {
            if (b.refs >= 2) reused += 1;
            if (b.refs == 0 and !std.mem.startsWith(u8, b.name, "*")) unref += 1;
            if (b.refs > 0 and b.flat[@intFromEnum(Cat.entities)] == 0) empty_targets += 1;
            if (b.saturated) saturated += 1;
        }
        const m = d.blocks.items[model];
        d.model_flat_mesh = m.flat[@intFromEnum(Cat.mesh)];
        d.model_flat_brep_mesh = m.flat[@intFromEnum(Cat.brep_mesh)];
        d.model_saturated = m.saturated;
        try d.r.kv("blocks", "{d}", .{n - 2});
        try d.r.kv("blocks_reused", "{d}", .{reused});
        try d.r.kv("blocks_unreferenced", "{d}", .{unref});
        try d.r.kv("blocks_empty_but_inserted", "{d}", .{empty_targets});
        try d.r.kv("blocks_saturated", "{d}", .{saturated});
        try d.r.kv("insert_missing_targets", "{d}", .{missing});
        try d.r.kv("insert_cycles", "{d}", .{cycles});
        inline for (@typeInfo(Cat).@"enum".fields) |f| {
            try d.r.kv("model_direct_" ++ f.name, "{d}", .{m.direct[f.value]});
            try d.r.kv("model_flat_" ++ f.name, "{d}{s}", .{ m.flat[f.value], if (m.saturated) " saturated" else "" });
        }
        var blocks_3d: u64 = 0;
        for (d.blocks.items[2..]) |b| {
            if (b.direct[@intFromEnum(Cat.solid3d)] + b.direct[@intFromEnum(Cat.face3d)] + b.direct[@intFromEnum(Cat.polyface)] +
                b.direct[@intFromEnum(Cat.pmesh)] + b.direct[@intFromEnum(Cat.mesh)] + b.direct[@intFromEnum(Cat.brep_mesh)] > 0) blocks_3d += 1;
        }
        try d.r.kv("blocks_with_3d", "{d}", .{blocks_3d});
        try d.r.kv("insert_rounding_scale", "{e:.3}", .{d.insert_scale_half});
        try d.r.kv("insert_rounding_angle_deg", "{e:.3}", .{d.insert_angle_half_deg});
    }

    /// The hidden state of entity `p` in the DXF view. Its own group 60 or hidden layer hides
    /// it. A block that model space places and that no shown INSERT chain reaches hides it.
    pub fn viewHidden(d: *const Dxf, p: Prov) bool {
        if (p.hidden orelse false) return true;
        const b = d.blocks.items[p.container];
        return p.container != model and b.model_mult > 0 and !b.shown;
    }

    /// The polyface POLYLINE records tagged with `off`, in every container.
    pub fn provPolyfaces(d: *Dxf, off: u64) u64 {
        const list = d.prov.get(off) orelse return 0;
        var n: u64 = 0;
        for (list.items) |p| {
            if (p.polyface) n += 1;
        }
        return n;
    }

    /// Fill `occ` top-down in the reverse of the post-order `post`, from the identity of
    /// model space through the `lin` of each INSERT. A block in a cycle gets no occurrence.
    fn occurrences(d: *Dxf, post: []const usize, targets: []const []const ?usize) !void {
        d.occ = try d.a.alloc(Occ, d.blocks.items.len);
        @memset(d.occ, .{});
        const m0 = &d.occ[model];
        m0.pmin = 1;
        m0.pmax = 1;
        m0.sign = .{ 1, 0 };
        try m0.mats.put(d.a, @bitCast(Edge.identity), 1);
        var i = post.len;
        while (i > 0) {
            i -= 1;
            const b = post[i];
            if (d.blocks.items[b].in_cycle) continue;
            const from = d.occ[b];
            if (from.sign[0] == 0 and from.sign[1] == 0) continue;
            for (d.blocks.items[b].edges.items, 0..) |e, k| {
                const t = targets[b][k] orelse continue;
                if (d.blocks.items[t].in_cycle) continue;
                const o = &d.occ[t];
                const sv = svExtremes(e.lin);
                o.pmin = @min(o.pmin, from.pmin * sv[0]);
                o.pmax = @max(o.pmax, from.pmax * sv[1]);
                // P'M' - PM = (P' - P)M' + P(M' - M), with |P| at most pmax + err.
                o.err = @max(o.err, from.err * sv[1] + (from.pmax + from.err) * e.err);
                const flip: usize = @intFromBool(matDet(e.lin) < 0);
                var sat = false;
                o.sign[0] = satAdd(o.sign[0], satMul(from.sign[flip], e.mult, &sat), &sat);
                o.sign[1] = satAdd(o.sign[1], satMul(from.sign[1 - flip], e.mult, &sat), &sat);
                if (from.over or o.over) {
                    o.over = true;
                    o.mats.clearAndFree(d.a);
                    continue;
                }
                var it = from.mats.iterator();
                while (it.next()) |kv| {
                    const g = try o.mats.getOrPut(d.a, @bitCast(matMul(e.lin, @bitCast(kv.key_ptr.*))));
                    g.value_ptr.* = satAdd(if (g.found_existing) g.value_ptr.* else 0, satMul(kv.value_ptr.*, e.mult, &sat), &sat);
                    if (o.mats.count() > d.occ_cap) {
                        o.over = true;
                        o.mats.clearAndFree(d.a);
                        break;
                    }
                }
            }
        }
    }

    /// Model-space placements of the containers that hold entities tagged with `off`.
    pub fn provPlacements(d: *Dxf, off: u64) ?u64 {
        const list = d.prov.get(off) orelse return null;
        var seen: std.AutoHashMapUnmanaged(usize, void) = .empty;
        var total: u64 = 0;
        var sat = false;
        for (list.items) |p| {
            const gop = seen.getOrPut(d.a, p.container) catch return null;
            if (gop.found_existing) continue;
            total = satAdd(total, d.blocks.items[p.container].model_mult, &sat);
        }
        return if (sat) null else total;
    }
};

// ---------------------------------------------------------------------------
// vwx-export/1 diagnostics and the census accounting
// ---------------------------------------------------------------------------

/// `place` and `place_off` are the census `place` and `place_offset` fields. `alt_routes` sums
/// the `component_group`, `hybrid_plugin` and `hybrid_definition` routes of `policy_suppressed`.
/// src/complete_export.zig `Complete` writes those routes as 2D alternates.
const Owner = struct {
    td: i64,
    ok: bool,
    instances: ?u64,
    place: ?[]const u8 = null,
    place_off: ?u64 = null,
    eligible: u64 = 0,
    component_group: u64 = 0,
    alt_routes: u64 = 0,
    /// The census `status`. src/placement.zig `CensusStatus` gives `cycle` to the owners of a
    /// definition in a reference cycle and counts no routes for them.
    status: []const u8 = "ok",
};

pub const Census = struct {
    file_sha256: []const u8 = "",
    stream_sha256: []const u8 = "",
    stream_bytes: u64 = 0,
    complete: bool = false,
    owners: std.AutoHashMapUnmanaged(u64, Owner) = .empty,
    operands: std.AutoHashMapUnmanaged(u64, u64) = .empty,
    by_td: std.AutoHashMapUnmanaged(i64, u64) = .empty,
    no_route: u64 = 0,
    instances: u64 = 0,
    eligible: u64 = 0,
    not_ok: u64 = 0,

    pub fn parse(c: *Census, a: Allocator, r: *Report, text: []const u8) !void {
        var lines = std.mem.splitScalar(u8, text, '\n');
        var header = false;
        while (lines.next()) |l| {
            if (l.len == 0) continue;
            const v = std.json.parseFromSliceLeaky(std.json.Value, a, l, .{}) catch {
                try r.fail("census: a line is not JSON: {s}", .{l[0..@min(l.len, 80)]});
                continue;
            };
            if (v != .object) continue;
            const o = v.object;
            const rec = str(o, "record") orelse continue;
            if (std.mem.eql(u8, rec, "header")) {
                header = true;
                if (!std.mem.eql(u8, str(o, "schema") orelse "", "vwx-census/1")) try r.fail("census: schema is not vwx-census/1", .{});
                c.file_sha256 = str(o, "file_sha256") orelse "";
                c.stream_sha256 = str(o, "stream_sha256") orelse "";
                c.stream_bytes = uint(o, "stream_bytes") orelse 0;
                c.complete = (o.get("decode_complete") orelse .null) == .bool and o.get("decode_complete").?.bool;
            } else if (std.mem.eql(u8, rec, "owner")) {
                const off = uint(o, "offset") orelse continue;
                const td = int(o, "td") orelse 0;
                const ok = std.mem.eql(u8, str(o, "status") orelse "", "ok");
                const inst = uint(o, "instances");
                var cg: u64 = 0;
                var alt: u64 = 0;
                if (o.get("policy_suppressed")) |ps| if (ps == .object) {
                    cg = uint(ps.object, "component_group") orelse 0;
                    var sat_alt = false;
                    alt = satAdd(satAdd(cg, uint(ps.object, "hybrid_plugin") orelse 0, &sat_alt), uint(ps.object, "hybrid_definition") orelse 0, &sat_alt);
                };
                try c.owners.put(a, off, .{ .status = str(o, "status") orelse "", .td = td, .ok = ok, .instances = inst, .place = str(o, "place"), .place_off = uint(o, "place_offset"), .eligible = uint(o, "eligible") orelse 0, .component_group = cg, .alt_routes = alt });
                const g = try c.by_td.getOrPut(a, td);
                g.value_ptr.* = if (g.found_existing) g.value_ptr.* + 1 else 1;
                if (ok and inst != null and inst.? == 0) c.no_route += 1;
                if (!ok) c.not_ok += 1;
                var sat = false;
                c.instances = satAdd(c.instances, inst orelse 0, &sat);
                c.eligible = satAdd(c.eligible, uint(o, "eligible") orelse 0, &sat);
                if (o.get("selected")) |s| if (s == .object) if (s.object.get("offsets")) |arr| if (arr == .array) {
                    for (arr.array.items) |x| if (x == .integer and x.integer >= 0) {
                        const xo: u64 = @intCast(x.integer);
                        if (xo != off) try c.operands.put(a, xo, off);
                    };
                };
            } else if (std.mem.eql(u8, rec, "summary")) {
                const tr = o.get("truncated") orelse std.json.Value{ .null = {} };
                if (tr != .bool or tr.bool) try r.fail("census: the summary is truncated or has no truncated field", .{});
            }
        }
        if (!header) try r.fail("census: no header row", .{});
        if (!c.complete) try r.fail("census: decode_complete is not true", .{});
    }
};

const ClassNode = struct { size: u64, raw: ?i16 };

/// The node chain of the decoded stream that `vwx-export decode F --dump=OUT` writes. Each node starts
/// with its u32 size and holds its td at +25. The chain starts at offset 0 and ends at the first
/// size below 0x30, a size past the stream or a td above 127.
pub const Source = struct {
    sha256: [64]u8 = @splat('0'),
    bytes: u64 = 0,
    chain_end: u64 = 0,
    nodes: std.AutoHashMapUnmanaged(u64, u8) = .empty,
    classes: std.AutoArrayHashMapUnmanaged(u64, ClassNode) = .empty,
    /// td40 nodes with their direct td41 face children. A record that src/mesh.zig `decode`
    /// refuses holds the reason in `bad`.
    meshes: std.AutoArrayHashMapUnmanaged(u64, SrcMesh) = .empty,
    stream: []const u8 = &.{},
    /// The td15 instances with the place of each.
    insts: ArrayList(SrcInst) = .empty,
    /// Node offsets by the nonzero u16 at +0x1a. A later node replaces an earlier one, as in
    /// src/node_tree.zig `Tree.by_ref`.
    by_ref: std.AutoHashMapUnmanaged(u32, u64) = .empty,
    /// The nodes inside a component group that is a direct child of their nearest td16.
    in_alt: std.AutoHashMapUnmanaged(u64, void) = .empty,
    /// The `reach_*` bits of each td16 definition that a td15 places.
    reach: std.AutoHashMapUnmanaged(u64, u8) = .empty,
    /// The reference list of src/complete_export.zig `exportDxf`. It is the first td33 node of the chain
    /// with at least 96 bytes. Entry n holds an address as the u64 at +84 + 12 n.
    ref_off: u64 = 0,
    ref_entries: u64 = 0,
    /// td16 offsets by the address of their u16 ref at +0x1a, as src/writer2d.zig `addrOf` reads
    /// it. A later td16 replaces an earlier one, as in the `def_offs` map of `exportDxf`.
    def_addr: std.AutoHashMapUnmanaged(u64, u64) = .empty,
    /// The td86 plug-ins above a node and below its nearest td16, innermost first. Nodes with
    /// none are absent.
    plugins: std.AutoHashMapUnmanaged(u64, []const u64) = .empty,
    /// The src/node_tree.zig `parseTree` index of each node. `parseTree` counts the nodes of the
    /// chain up to the first node smaller than 80 bytes.
    index: std.AutoHashMapUnmanaged(u64, u64) = .empty,
    /// The innermost open container of each node that has one.
    parent: std.AutoHashMapUnmanaged(u64, u64) = .empty,
    /// The td94 class record of each class ref of the `parseTree` chain. A later record
    /// replaces an earlier one, as in the `class_record` map of src/complete_export.zig `exportDxf`.
    class_by_ref: std.AutoHashMapUnmanaged(u16, u64) = .empty,
    /// The td16 or td86 containers that hold a td9 that `locusPoint` decodes, below td11 groups
    /// that are not component groups. The value is the offset of the first such td9.
    point_holder: std.AutoHashMapUnmanaged(u64, u64) = .empty,
    /// The name table of src/complete_export.zig `exportDxf`. It is the first td55 node of the
    /// `parseTree` chain with at least 104 bytes. `readNames` reads it.
    names: std.AutoHashMapUnmanaged(u32, []const u8) = .empty,

    /// The container types of src/node_tree.zig `isPrGroup`. A td0 node closes the innermost one.
    fn isGroup(td: u8) bool {
        return switch (td) {
            11, 16, 24, 31, 32, 34, 38, 40, 51, 54, 57, 63, 65, 68, 71, 78, 83, 84, 86, 89, 92, 118 => true,
            else => false,
        };
    }

    /// The place of a node below the open containers in `offs` and `tds`, as the exporter
    /// `censusPlace` finds it. The nearest td16 is the place. Without one, the outermost td31 is
    /// the place when no td86 plug-in holds it.
    fn place(s: []const u8, offs: []const u64, tds: []const u8) SrcPlace {
        var i = tds.len;
        while (i > 0) {
            i -= 1;
            if (tds[i] != 16) continue;
            const alt = i + 1 < tds.len and tds[i + 1] == 11 and s[offs[i + 1] + 0x2f] & 0xf == 2;
            return .{ .kind = .definition, .at = offs[i], .alt = alt };
        }
        for (tds, 0..) |t, j| {
            if (t == 86) return .{};
            if (t == 31) return .{ .kind = layerKind(s, offs[j]), .at = offs[j] };
        }
        return .{};
    }

    /// The design/sheet byte of src/vwx_container.zig `findLayerName`. It sits 86 bytes before the u32
    /// name length at +674, +676, +658 or +654. The VW23 Pascal record holds 1 at +614. A layer
    /// whose name decodes at none of them is an other_layer.
    fn layerKind(s: []const u8, off: u64) PlaceKind {
        const size: usize = std.mem.readInt(u32, s[off..][0..4], .little);
        const r = s[off .. off + size];
        for ([_]usize{ 674, 676, 658, 654 }) |q| {
            if (q + 8 > size) continue;
            const nl: usize = std.mem.readInt(u32, r[q..][0..4], .little);
            if (nl < 2 or nl > 128 or nl % 2 != 0 or q + 4 + nl + 4 > size) continue;
            var ok = true;
            var i: usize = 0;
            while (i < nl) : (i += 2) {
                const c = r[q + 4 + i];
                if (r[q + 5 + i] != 0 or c < 0x20 or c >= 0x7f) ok = false;
            }
            if (!ok) continue;
            return switch (r[q - 86]) {
                1 => .design_layer,
                2 => .sheet_layer,
                else => .other_layer,
            };
        }
        if (size >= 576 and size > 614) {
            const nl: usize = r[204];
            var ok = nl >= 1 and nl <= 63 and r[614] == 1;
            if (ok) for (r[205 .. 205 + nl]) |c| {
                if (c < 0x20 or c >= 0x7f) ok = false;
            };
            if (ok) for (r[560..576]) |b| {
                if (b != 0) ok = false;
            };
            if (ok) return .design_layer;
        }
        return .other_layer;
    }

    /// The ASCII name of the td31 at `off`, at the places `layerKind` reads, as the exporter
    /// `findLayerName` decodes it. Null when no place holds a name.
    fn layerRawName(a: Allocator, s: []const u8, off: u64) !?[]const u8 {
        const size: usize = std.mem.readInt(u32, s[off..][0..4], .little);
        const r = s[off .. off + size];
        for ([_]usize{ 674, 676, 658, 654 }) |q| {
            if (q + 8 > size) continue;
            const nl: usize = std.mem.readInt(u32, r[q..][0..4], .little);
            if (nl < 2 or nl > 128 or nl % 2 != 0 or q + 4 + nl + 4 > size) continue;
            const out = try a.alloc(u8, nl / 2);
            var ok = true;
            for (out, 0..) |*o, i| {
                const c = r[q + 4 + 2 * i];
                if (r[q + 5 + 2 * i] != 0 or c < 0x20 or c >= 0x7f) ok = false;
                o.* = c;
            }
            if (ok) return out;
        }
        if (size >= 576 and size > 614) {
            const nl: usize = r[204];
            if (nl < 1 or nl > 63 or r[614] != 1) return null;
            for (r[205 .. 205 + nl]) |c| if (c < 0x20 or c >= 0x7f) return null;
            for (r[560..576]) |b| if (b != 0) return null;
            return r[205 .. 205 + nl];
        }
        return null;
    }

    /// The lower-case DXF name of the off layer that src/writer2d.zig `LayerRule.target`
    /// gives a hidden model-space node at `off` on the td31 `scope`. The node's class name
    /// `<layer>-X`, without case, gives the stem `X`. Any other class gives the layer's own
    /// name. `LayerRule.archive` keeps 55 bytes of the stem and appends ` (hidden)`, and
    /// `dxfName` trims spaces and tabs and writes `_` for each character of
    /// `dxf_name_forbidden`. Null when the td31 holds no readable name.
    fn archiveLayer(src: *const Source, a: Allocator, off: u64, scope: u64) !?[]const u8 {
        const full = (try layerRawName(a, src.stream, scope)) orelse return null;
        const ln = full[0..@min(full.len, 64)];
        var stem = ln;
        if (off + 0x22 <= src.stream.len and std.mem.readInt(u32, src.stream[off..][0..4], .little) >= 0x22) {
            const ref = std.mem.readInt(u16, src.stream[off + 0x20 ..][0..2], .little);
            if (src.class_by_ref.contains(ref)) if (src.names.get(ref)) |cn| {
                if (cn.len > ln.len + 1 and cn[ln.len] == '-' and std.ascii.eqlIgnoreCase(cn[0..ln.len], ln) and
                    !std.ascii.eqlIgnoreCase(cn[ln.len + 1 ..], "None")) stem = cn[ln.len + 1 ..];
            };
        }
        const suffix = " (hidden)";
        const raw = try std.mem.concat(a, u8, &.{ stem[0..@min(stem.len, 64 - suffix.len)], suffix });
        const t = std.mem.trim(u8, raw, " \t");
        const out = try a.alloc(u8, @min(t.len, 64));
        for (out, t[0..out.len]) |*o, c| o.* = if (std.mem.indexOfScalar(u8, dxf_name_forbidden, c) != null) '_' else std.ascii.toLower(c);
        return out;
    }

    /// Sets the `reach_*` bits of each definition to a fixed point. A td15 on a design layer
    /// gives its target reach_design, and one on a sheet or other layer gives reach_sheet. A
    /// td15 in a definition passes on the bits of that definition. A td15 in a component group
    /// of a definition that a layer or an alternate reaches gives reach_alt in place of
    /// reach_design.
    fn propagate(src: *Source, a: Allocator) !void {
        var changed = true;
        while (changed) {
            changed = false;
            for (src.insts.items) |in| {
                const t = in.prod orelse continue;
                const bits: u8 = switch (in.place.kind) {
                    .design_layer => reach_design,
                    .sheet_layer, .other_layer => reach_sheet,
                    .definition => blk: {
                        const m = src.reach.get(in.place.at) orelse 0;
                        if (!in.place.alt) break :blk m;
                        break :blk (m & reach_sheet) | (if (m & (reach_design | reach_alt) != 0) reach_alt else 0);
                    },
                    else => 0,
                };
                if (bits == 0) continue;
                const g = try src.reach.getOrPut(a, t);
                const old: u8 = if (g.found_existing) g.value_ptr.* else 0;
                g.value_ptr.* = old | bits;
                if (old | bits != old) changed = true;
            }
        }
    }

    pub fn parse(a: Allocator, s: []const u8) !Source {
        var src = Source{ .bytes = s.len, .stream = s };
        var h: [32]u8 = undefined;
        std.crypto.hash.sha2.Sha256.hash(s, &h, .{});
        src.sha256 = std.fmt.bytesToHex(h, .lower);
        var off: usize = 0;
        var stack: ArrayList(u64) = .empty;
        var stack_td: ArrayList(u8) = .empty;
        // The `plugins` list of the nodes inside each open container, and the td16 offsets in
        // chain order.
        var stack_plug: ArrayList([]const u64) = .empty;
        var defs: ArrayList(u64) = .empty;
        var have_refs = false;
        var have_names = false;
        var in_tree = true;
        while (off + 0x30 <= s.len) {
            const size: usize = std.mem.readInt(u32, s[off..][0..4], .little);
            if (size < 0x30 or off + size > s.len) break;
            const td = s[off + 25];
            if (td > 127) break;
            try src.nodes.put(a, off, td);
            if (size < tree_min_node) in_tree = false;
            if (in_tree) {
                try src.index.put(a, off, src.index.count());
                if (stack.items.len > 0) try src.parent.put(a, off, stack.items[stack.items.len - 1]);
                if (td == class_td) try src.class_by_ref.put(a, std.mem.readInt(u16, s[off + 0x1a ..][0..2], .little), off);
                if (td == 55 and !have_names and size >= 104) {
                    have_names = true;
                    src.names = try readNames(a, s[off .. off + size]);
                }
            }
            const n = s[off .. off + size];
            if (stack.items.len > 0 and stack_td.items[stack_td.items.len - 1] == mesh_td and td == mesh_face_td) {
                const m = src.meshes.getPtr(stack.items[stack.items.len - 1]).?;
                m.faceNode(n);
            }
            if (td == mesh_td) try src.meshes.put(a, off, SrcMesh.init(n));
            const r16 = std.mem.readInt(u16, s[off + 0x1a ..][0..2], .little);
            if (r16 != 0) try src.by_ref.put(a, r16, off);
            const pl = place(s, stack.items, stack_td.items);
            if (pl.alt) try src.in_alt.put(a, off, {});
            if (td == 15 and size >= 146) try src.insts.append(a, .{ .off = off, .ref = std.mem.readInt(u32, s[off + 142 ..][0..4], .little), .place = pl });
            const plugs: []const u64 = if (stack_plug.items.len > 0) stack_plug.items[stack_plug.items.len - 1] else &.{};
            if (plugs.len > 0) try src.plugins.put(a, off, plugs);
            if (td == 33 and !have_refs and size >= 84 + 12) {
                src.ref_off = off;
                src.ref_entries = (size - 84) / 12;
                have_refs = true;
            }
            if (td == 16) try defs.append(a, off);
            if (td == 0) {
                if (stack.items.len > 0) {
                    _ = stack.pop();
                    _ = stack_td.pop();
                    _ = stack_plug.pop();
                }
            } else if (isGroup(td)) {
                try stack.append(a, off);
                try stack_td.append(a, td);
                try stack_plug.append(a, switch (td) {
                    16 => &.{},
                    86 => try std.mem.concat(a, u64, &.{ &.{off}, plugs }),
                    else => plugs,
                });
            }
            if (td == class_td) {
                const raw: ?i16 = if (size >= 184) std.mem.readInt(i16, s[off + 182 ..][0..2], .little) else null;
                try src.classes.put(a, off, .{ .size = size, .raw = raw });
            }
            off += size;
        }
        src.chain_end = off;
        for (defs.items) |d| {
            const r16 = std.mem.readInt(u16, s[d + 0x1a ..][0..2], .little);
            if (r16 == 0) continue;
            if (src.refAddr(r16)) |ad| try src.def_addr.put(a, ad, d);
        }
        for (src.insts.items) |*in| {
            if (src.refAddr(in.ref)) |ad| if (src.def_addr.get(ad)) |d| {
                in.prod = d;
            };
            in.by_name = src.by_ref.contains(in.ref);
        }
        try src.propagate(a);
        var it = src.nodes.iterator();
        while (it.next()) |e| {
            if (e.value_ptr.* != locus_td or locusPoint(s, e.key_ptr.*) == null) continue;
            var x = src.parent.get(e.key_ptr.*) orelse continue;
            while ((src.nodes.get(x) orelse 0) == 11 and !componentGroup(s, x)) x = src.parent.get(x) orelse break;
            const t = src.nodes.get(x) orelse 0;
            if (t != 16 and t != 86) continue;
            const g = try src.point_holder.getOrPut(a, x);
            if (!g.found_existing or g.value_ptr.* > e.key_ptr.*) g.value_ptr.* = e.key_ptr.*;
        }
        return src;
    }

    /// True when the class of the node at `off` is hidden. The class ref is the u16 at +0x20.
    /// src/complete_export.zig `classRecordHidden` reads a 188-byte td94 record with -1 at +182 as hidden.
    fn classHidden(src: *const Source, off: u64) bool {
        if (off + 0x22 > src.stream.len) return false;
        const co = src.class_by_ref.get(std.mem.readInt(u16, src.stream[off + 0x20 ..][0..2], .little)) orelse return false;
        if (std.mem.readInt(u32, src.stream[co..][0..4], .little) != class_record_size) return false;
        return std.mem.readInt(i16, src.stream[co + class_visibility_at ..][0..2], .little) == -1;
    }

    /// The class visibility of the node at `off`. A 188-byte record with i16 -1 at +182 gives
    /// true and 0 gives false. Any other value, an unknown class ref or another record size
    /// gives null. src/complete_export.zig `Complete.classHidden` returns null for a gray class or an
    /// unread record, and `Complete.trimRow` compares the optional values.
    fn classState(src: *const Source, off: u64) ?bool {
        if (off + 0x22 > src.stream.len) return null;
        const co = src.class_by_ref.get(std.mem.readInt(u16, src.stream[off + 0x20 ..][0..2], .little)) orelse return null;
        if (co + class_record_size > src.stream.len) return null;
        if (std.mem.readInt(u32, src.stream[co..][0..4], .little) != class_record_size) return null;
        return switch (std.mem.readInt(i16, src.stream[co + class_visibility_at ..][0..2], .little)) {
            -1 => true,
            0 => false,
            else => null,
        };
    }

    /// The address in the `VW_BLOCK_<address>` name that src/record_attrs.zig `blockName` gives the
    /// block of container `off`. `Complete.definitionBlock` passes the reference-list entry of
    /// a td16, as `addrOf` reads it, or the offset when the ref at +0x1a is 0 or out of range.
    /// `Complete.pluginBlock` passes the offset of a td86.
    fn blockAddr(src: *const Source, off: u64) u64 {
        if (src.nodes.get(off) != 16 or off + 0x1c > src.stream.len) return off;
        const ref = std.mem.readInt(u16, src.stream[off + 0x1a ..][0..2], .little);
        if (ref == 0 or ref >= src.ref_entries) return off;
        const at = src.ref_off + 84 + 12 * @as(u64, ref);
        if (at + 8 > src.stream.len) return off;
        return std.mem.readInt(u64, src.stream[at..][0..8], .little);
    }

    /// The lowercased base name that src/record_attrs.zig `blockName` gives the block of container
    /// `off`. A name-table name of the u16 ref at +0x1a sets `named`. `dxfName` trims spaces and
    /// tabs, keeps 128 bytes and writes `_` for each character of `dxf_name_forbidden`. A
    /// container without a name, or with a blank one, takes `vw_block_<hex>` of `blockAddr`.
    fn blockBase(src: *const Source, a: Allocator, off: u64) !BlockBase {
        if (off + 0x1c <= src.stream.len) {
            const ref = std.mem.readInt(u16, src.stream[off + 0x1a ..][0..2], .little);
            if (src.names.get(ref)) |raw| {
                const t = trim(raw);
                if (t.len > 0) {
                    const out = try a.alloc(u8, @min(t.len, 128));
                    for (out, t[0..out.len]) |*o, c| o.* = if (std.mem.indexOfScalar(u8, dxf_name_forbidden, c) != null) '_' else std.ascii.toLower(c);
                    return .{ .name = out, .named = true };
                }
            }
        }
        return .{ .name = try std.fmt.allocPrint(a, "vw_block_{x}", .{src.blockAddr(off)}), .named = false };
    }

    /// The nearest td31, td16 or td86 container of the node at `off`. The exporter
    /// `Complete.walk` writes a node in the scope of that container.
    fn scopeOf(src: *const Source, off: u64) ?u64 {
        var x = off;
        while (src.parent.get(x)) |p| {
            switch (src.nodes.get(p) orelse 0) {
                31, 16, 86 => return p,
                else => x = p,
            }
        }
        return null;
    }

    /// Whether `scope` is a td11 group that holds the node at `off` below the nearest td31, td16
    /// or td86 container of the node. src/complete_export.zig `Complete.group` and `PlanWriter.tagBody`
    /// write such a group as a block, and the nodes in the block name the group as their scope.
    fn groupHolds(src: *const Source, scope: u64, off: u64) bool {
        var x = off;
        while (src.parent.get(x)) |p| : (x = p) switch (src.nodes.get(p) orelse 0) {
            31, 16, 86 => return false,
            11 => if (p == scope) return true,
            else => {},
        };
        return false;
    }

    /// Whether `scope` is the scope that src/complete_export.zig `Complete` can give the node at `off`.
    fn scopeFits(src: *const Source, off: u64, scope: u64) bool {
        return src.scopeOf(off) == scope or src.groupHolds(scope, off);
    }

    /// The group 60 state of src/complete_export.zig `Complete.emit` for the node at `off` in `scope`.
    /// A hidden class of the node or of a container below `scope` hides it. In model space the
    /// i16 -1 at +216 of the td31 layer also hides it.
    fn expectHidden(src: *const Source, off: u64, scope: u64) bool {
        if ((src.nodes.get(scope) orelse 0) == 31 and scope + layer_hidden_at + 2 <= src.stream.len and
            std.mem.readInt(i16, src.stream[scope + layer_hidden_at ..][0..2], .little) == -1) return true;
        var x = off;
        while (x != scope) {
            if (src.classHidden(x)) return true;
            x = src.parent.get(x) orelse return false;
        }
        return false;
    }

    /// The nonzero address at reference-list entry `ref`, as src/placement.zig `symbolDefAddr`
    /// reads it.
    fn refAddr(src: *const Source, ref: u64) ?u64 {
        if (ref >= src.ref_entries) return null;
        const at = src.ref_off + 84 + 12 * ref;
        if (at + 8 > src.stream.len) return null;
        const v = std.mem.readInt(u64, src.stream[at..][0..8], .little);
        return if (v == 0) null else v;
    }

    /// The failed-placement evidence of the definitions and plug-ins. `diags` holds the
    /// diagnostics whose code is in `failed_codes` on a td15 or a td86.
    /// - `good` holds each td16 that a td15 with no failure diagnostic places from a design
    ///   layer, or from a `good` definition outside its component group. The exporter
    ///   `Complete.walk` writes a block for such a definition.
    /// - `failed` holds the `failed_codes` bits of each container. A failed td15 gives its bit
    ///   to its `prod` target. A failed td86 takes its own bit. A td15 passes the bits of its
    ///   definition and of its plug-ins to its `prod` target, as src/complete_export.zig `Complete.spread`
    ///   does. A td15 in a component group directly in the definition passes alternate_2d,
    ///   which is no failed bit. A `good` definition takes and passes no bits.
    fn failedReach(src: *const Source, a: Allocator, diags: []const FailedDiag) !FailedReach {
        var fr = FailedReach{};
        var bad: std.AutoHashMapUnmanaged(u64, void) = .empty;
        for (diags) |d| try bad.put(a, d.off, {});
        var changed = true;
        while (changed) {
            changed = false;
            for (src.insts.items) |in| {
                const t = in.prod orelse continue;
                if (fr.good.contains(t) or bad.contains(in.off)) continue;
                const plug_bad = for (src.plugins.get(in.off) orelse &.{}) |p| {
                    if (bad.contains(p)) break true;
                } else false;
                if (plug_bad) continue;
                const ok = switch (in.place.kind) {
                    .design_layer => true,
                    .definition => !in.place.alt and fr.good.contains(in.place.at),
                    else => false,
                };
                if (!ok) continue;
                try fr.good.put(a, t, {});
                changed = true;
            }
        }
        for (diags) |d| {
            const at = if (d.td == 86) d.off else (src.prodTarget(d.off) orelse continue);
            if (fr.good.contains(at)) continue;
            const g = try fr.failed.getOrPut(a, at);
            g.value_ptr.* = (if (g.found_existing) g.value_ptr.* else 0) | (@as(u8, 1) << d.code);
        }
        changed = true;
        while (changed) {
            changed = false;
            for (src.insts.items) |in| {
                const t = in.prod orelse continue;
                if (fr.good.contains(t)) continue;
                var m: u8 = 0;
                if (in.place.kind == .definition and !in.place.alt) m |= fr.failed.get(in.place.at) orelse 0;
                for (src.plugins.get(in.off) orelse &.{}) |p| m |= fr.failed.get(p) orelse 0;
                if (m == 0) continue;
                const g = try fr.failed.getOrPut(a, t);
                const old: u8 = if (g.found_existing) g.value_ptr.* else 0;
                g.value_ptr.* = old | m;
                if (old | m != old) changed = true;
            }
        }
        return fr;
    }

    /// The `failed_codes` bits of each container by a search from each failed placement, for
    /// comparison with `failedReach.failed`. A td15 at X with target T gives an edge from each
    /// td86 above X inside its nearest td16, and from that td16 when X is outside a component
    /// group directly in it. A search starts at the target of a failed td15 or at a failed
    /// td86, follows edges depth first, and enters no `good` node. Every node it meets takes
    /// the bit of that placement.
    fn failedPaths(src: *const Source, a: Allocator, diags: []const FailedDiag, good: *const std.AutoHashMapUnmanaged(u64, void)) !std.AutoHashMapUnmanaged(u64, u8) {
        var out: std.AutoHashMapUnmanaged(u64, std.ArrayList(u64)) = .empty;
        for (src.insts.items) |in| {
            const t = in.prod orelse continue;
            var from: std.ArrayList(u64) = .empty;
            if (in.place.kind == .definition and !in.place.alt) try from.append(a, in.place.at);
            try from.appendSlice(a, src.plugins.get(in.off) orelse &.{});
            for (from.items) |f| {
                const g = try out.getOrPut(a, f);
                if (!g.found_existing) g.value_ptr.* = .empty;
                try g.value_ptr.append(a, t);
            }
        }
        var bits: std.AutoHashMapUnmanaged(u64, u8) = .empty;
        var seen: std.AutoHashMapUnmanaged(u64, void) = .empty;
        var stack: std.ArrayList(u64) = .empty;
        for (diags) |d| {
            const start = if (d.td == 86) d.off else (src.prodTarget(d.off) orelse continue);
            if (good.contains(start)) continue;
            const bit = @as(u8, 1) << d.code;
            seen.clearRetainingCapacity();
            stack.clearRetainingCapacity();
            try stack.append(a, start);
            try seen.put(a, start, {});
            while (stack.pop()) |x| {
                const g = try bits.getOrPut(a, x);
                g.value_ptr.* = (if (g.found_existing) g.value_ptr.* else 0) | bit;
                for ((out.get(x) orelse std.ArrayList(u64).empty).items) |y| {
                    if (good.contains(y) or seen.contains(y)) continue;
                    try seen.put(a, y, {});
                    try stack.append(a, y);
                }
            }
        }
        return bits;
    }

    /// The td16 that the td15 at `off` places by its `prod` route.
    fn prodTarget(src: *const Source, off: u64) ?u64 {
        if (off + 146 > src.stream.len) return null;
        const ad = src.refAddr(std.mem.readInt(u32, src.stream[off + 142 ..][0..4], .little)) orelse return null;
        return src.def_addr.get(ad);
    }
};

const mesh_td = 40;
const mesh_face_td = 41;

/// The `censusPlace` kinds of a place node.
const PlaceKind = enum { none, definition, design_layer, sheet_layer, other_layer };
/// `alt` holds when the node is in a component group that is a direct child of the td16 `at`.
const SrcPlace = struct { kind: PlaceKind = .none, at: u64 = 0, alt: bool = false };
/// One td15. `prod` is the td16 at the reference-list address, as the exporter
/// `Complete.target` finds it. `by_name` is true when a node carries the td15 ref at +0x1a.
/// The exporter writes no INSERT for a td15 without `prod`. Its `missing_ref` diagnostic says
/// `name_only` when `by_name` holds and `unresolved` otherwise.
const SrcInst = struct { off: u64, ref: u32, place: SrcPlace, prod: ?u64 = null, by_name: bool = false };
/// The failed-placement causes of src/complete_export.zig `Complete.rank`, lowest rank first. Bit n of a
/// `FailedReach.failed` mask is code n.
const failed_codes = [_][]const u8{ "unrepresentable_transform", "degenerate_transform", "nonfinite_transform", "malformed_node", "recursive_block" };
const FailedDiag = struct { off: u64, td: i64, code: u3 };
const FailedReach = struct {
    good: std.AutoHashMapUnmanaged(u64, void) = .empty,
    failed: std.AutoHashMapUnmanaged(u64, u8) = .empty,
};
/// An unreached row with a `failed_codes` cause in a definition. `routes` holds when the census
/// counts design-layer routes for the owner, or gives it status cycle.
const FailedRow = struct { off: u64, def: u64, code: u3, routes: ?u64, cycle: bool };

fn failedCode(c: []const u8) ?u3 {
    for (failed_codes, 0..) |x, i| if (std.mem.eql(u8, c, x)) return @intCast(i);
    return null;
}

const reach_design: u8 = 1;
const reach_sheet: u8 = 2;
const reach_alt: u8 = 4;

/// One td40 node as src/mesh.zig `decode` reads it. The vertex count is the u32 at +208, and the
/// node holds 212 + 28 n bytes. Each td41 child holds a u16 count m at +204 and m 1-based u32
/// indices at +206 in 206 + 4 m bytes.
const SrcMesh = struct {
    vertices: u64,
    faces: u64 = 0,
    indices: u64 = 0,
    max_degree: u64 = 0,
    h: std.hash.Wyhash = std.hash.Wyhash.init(0),
    bad: ?[]const u8 = null,

    fn init(n: []const u8) SrcMesh {
        if (n.len < 212) return .{ .vertices = 0, .bad = "record_short" };
        const nv: u64 = std.mem.readInt(u32, n[208..][0..4], .little);
        var m = SrcMesh{ .vertices = nv };
        if (n.len != 212 + 28 * nv) m.bad = "vertex_count";
        if (nv == 0) m.bad = "no_vertices";
        return m;
    }

    fn faceNode(m: *SrcMesh, n: []const u8) void {
        if (n.len < 206) {
            m.bad = "face_short";
            return;
        }
        const deg: u32 = std.mem.readInt(u16, n[204..][0..2], .little);
        if (n.len != 206 + 4 * @as(usize, deg)) {
            m.bad = "face_count";
            return;
        }
        if (deg < 3) m.bad = "face_degree";
        m.indices += deg;
        m.max_degree = @max(m.max_degree, deg);
        meshHash(&m.h, deg);
        for (0..deg) |q| {
            const ix = std.mem.readInt(u32, n[206 + 4 * q ..][0..4], .little);
            if (ix == 0 or ix > m.vertices) m.bad = "index_range";
            meshHash(&m.h, ix -% 1);
        }
        m.faces += 1;
    }

    fn rec(m: SrcMesh) MeshRec {
        var h = m.h;
        return .{ .vertices = m.vertices, .faces = m.faces, .entries = m.vertices + m.indices, .hash = h.final() };
    }

    /// The vertices of the td40 node at `off` as f64 millimetres at +212 + 28 v, times `k`.
    fn coords(a: Allocator, stream: []const u8, off: u64, nv: u64, k: f64) ![]f64 {
        const out = try a.alloc(f64, 3 * nv);
        for (0..nv) |v| for (0..3) |ax| {
            const at = off + 212 + 28 * v + 8 * ax;
            const p: f64 = @bitCast(std.mem.readInt(u64, stream[at..][0..8], .little));
            out[3 * v + ax] = k * p;
        };
        return out;
    }
};

/// A td94 record whose state `class_visibility.decode` reads: 188 bytes with 0 or -1 at +182.
fn classDecoded(c: ClassNode) bool {
    return c.size == 188 and c.raw != null and (c.raw.? == 0 or c.raw.? == -1);
}

/// Removes `lit` from the start of `s.*`. Returns false when `s.*` does not start with it.
fn take(s: *[]const u8, lit: []const u8) bool {
    if (!std.mem.startsWith(u8, s.*, lit)) return false;
    s.* = s.*[lit.len..];
    return true;
}

/// Removes the leading decimal digits of `s.*` and returns their value.
fn takeInt(s: *[]const u8) ?u64 {
    var i: usize = 0;
    while (i < s.len and std.ascii.isDigit(s.*[i])) i += 1;
    if (i == 0) return null;
    const v = std.fmt.parseInt(u64, s.*[0..i], 10) catch return null;
    s.* = s.*[i..];
    return v;
}

/// Removes the text before `stop` and returns it. `stop` stays in `s.*`.
fn takeUntil(s: *[]const u8, stop: []const u8) ?[]const u8 {
    const i = std.mem.indexOf(u8, s.*, stop) orelse return null;
    const v = s.*[0..i];
    s.* = s.*[i..];
    return v;
}

/// The B-surface note that src/complete_export.zig `surfaces` appends to a row detail:
/// `b_surface faces M of N meshed with P points, deviation D mm exact|sampled. B faces over the
/// point budget and O other faces as wire`.
const SurfaceNote = struct { meshed: u64, faces: u64, points: u64, deviation: f64, budget: u64, other: u64, sampled: bool = false };

/// The faces of a note that are neither meshed nor over budget. A note with M + B > N leaves 0.
fn refusedLeft(n: SurfaceNote) u64 {
    return n.faces -| (n.meshed + n.budget);
}

fn surfaceNote(detail: []const u8) ?SurfaceNote {
    const i = std.mem.indexOf(u8, detail, "b_surface faces ") orelse return null;
    var s = detail[i + "b_surface faces ".len ..];
    var n: SurfaceNote = undefined;
    n.meshed = takeInt(&s) orelse return null;
    if (!take(&s, " of ")) return null;
    n.faces = takeInt(&s) orelse return null;
    if (!take(&s, " meshed with ")) return null;
    n.points = takeInt(&s) orelse return null;
    if (!take(&s, " points, deviation ")) return null;
    const dv = takeUntil(&s, " mm ") orelse return null;
    n.deviation = std.fmt.parseFloat(f64, dv) catch return null;
    if (!take(&s, " mm ")) return null;
    n.sampled = take(&s, "sampled. ");
    if (!n.sampled and !take(&s, "exact. ")) return null;
    n.budget = takeInt(&s) orelse return null;
    if (!take(&s, " faces over the point budget and ")) return null;
    n.other = takeInt(&s) orelse return null;
    if (!take(&s, " other faces as wire")) return null;
    return n;
}

/// `XT face N: CODE` with CODE in lower case, digits and underscores.
fn refusedDetail(detail: []const u8) bool {
    var s = detail;
    if (!take(&s, "XT face ")) return false;
    _ = takeInt(&s) orelse return false;
    if (!take(&s, ": ") or s.len == 0) return false;
    for (s) |c| if (!(std.ascii.isLower(c) or std.ascii.isDigit(c) or c == '_')) return false;
    return true;
}

/// `XT face N: the mesh within T mm needs more than L grid points. L is the B budget`, with
/// T the mesh tolerance. src/placement.zig `bsurfLimit` sets L to the smallest of the face budget, the
/// owner points left and the document points left, and B names that budget. Returns the failure
/// text, or null.
fn budgetDetail(detail: []const u8) ?[]const u8 {
    var s = detail;
    if (!take(&s, "XT face ") or takeInt(&s) == null or !take(&s, ": the mesh within ")) return "the detail does not name the XT face and the mesh tolerance";
    const tol = std.fmt.parseFloat(f64, takeUntil(&s, " mm") orelse return "the detail names no tolerance in mm") catch return "the tolerance is not a number";
    if (tol != mesh_tolerance_mm) return "the tolerance is not the run's mesh tolerance";
    if (!take(&s, " mm needs more than ")) return "the detail names no grid point limit";
    const l1 = takeInt(&s) orelse return "the grid point limit is not an integer";
    if (!take(&s, " grid points. ")) return "the detail names no grid point limit";
    const l2 = takeInt(&s) orelse return "the budget limit is not an integer";
    if (!take(&s, " is the ")) return "the detail names no budget";
    const name = takeUntil(&s, " budget") orelse return "the detail names no budget";
    if (!std.mem.eql(u8, s, " budget")) return "text follows the budget name";
    if (l1 != l2) return "the two limits differ";
    if (std.mem.eql(u8, name, "face")) return if (l1 == bsurf_face_points) null else "the face budget limit is not 16384";
    if (std.mem.eql(u8, name, "owner") or std.mem.eql(u8, name, "document"))
        return if (l1 <= bsurf_face_points) null else "an owner or document limit is above the 16384-point face budget";
    return "the budget is not face, owner or document";
}

fn str(o: std.json.ObjectMap, k: []const u8) ?[]const u8 {
    const v = o.get(k) orelse return null;
    return if (v == .string) v.string else null;
}

fn int(o: std.json.ObjectMap, k: []const u8) ?i64 {
    const v = o.get(k) orelse return null;
    return if (v == .integer) v.integer else null;
}

fn uint(o: std.json.ObjectMap, k: []const u8) ?u64 {
    const v = o.get(k) orelse return null;
    return switch (v) {
        .integer => |i| if (i >= 0) @intCast(i) else null,
        .number_string => |s| std.fmt.parseInt(u64, s, 10) catch null,
        else => null,
    };
}

fn isOuterType(td: i64) bool {
    for (outer_types) |t| if (t == td) return true;
    return false;
}

const summary_fields = [_][]const u8{ "exact", "fallback", "omitted", "alternate", "unreached" };
/// `resource_limit` is valid only on an omitted td40 row with a mesh_budget diagnostic.
const omit_reasons = [_][]const u8{ "missing_decoder", "missing_topology", "missing_placement", "missing_dxf_mapping", "resource_limit" };
const hidden_sources = [_][]const u8{ "layer", "class", "layer_class" };
const class_sources = [_][]const u8{ "class", "layer_class" };
/// The diagnostic codes of src/export_report.zig `Code`. A code outside this list fails, so a new
/// code needs a check here before an export may write it.
const diag_codes = [_][]const u8{ "recursive_block", "missing_ref", "nonfinite_transform", "degenerate_transform", "unrepresentable_transform", "invalid_scale", "malformed_node", "saturated", "view_visibility_undecoded", "class_visibility_unknown", "layer_visibility_unknown", "insert_cycle", "b_surface_refused", "b_surface_mesh_budget", "mesh_budget", "empty_target", "unsupported_graphic", "declined_2d", "spline_solid_declined", "vw2008_unread", "approximated_2d" };
/// Codes about the whole document. Their rows carry source_offset 0 and node_type 0.
const document_codes = [_][]const u8{"view_visibility_undecoded"};
/// The `class_visibility.reason` codes of src/class_visibility.zig at bd3ab5c6.
const class_reasons = [_][]const u8{ "class_record_short", "class_record_size_mismatch", "class_record_not_td94", "class_record_size_unmeasured", "class_visibility_value_unknown" };
/// The reasons of a refused B-surface face. They are the two `bspline.zig` refusal categories.
const refused_reasons = [_][]const u8{ "missing_decoder", "missing_topology" };
/// The B-surface mesh tolerance in mm and the grid point budgets of src/placement.zig. The
/// tolerance is src/placement.zig `bsurf_mesh_tol`, or `acis_off_face_tol` with `--vw-acis=0`.
var mesh_tolerance_mm: f64 = 0.01;
const acis_off_face_tol_mm = 0.1;
const bsurf_face_points = 1 << 14;
const bsurf_owner_points = 1 << 16;
const bsurf_document_points = 1 << 20;
/// `mesh.Limits` of src/mesh.zig at 2624e37c, and `mesh_document_entries` of src/placement.zig.
/// The document budget counts the vertices and face indices of the written meshes.
const mesh_max_vertices = 1 << 22;
const mesh_max_faces = 1 << 22;
const mesh_max_face_vertices = 1 << 12;
const mesh_max_indices = 1 << 24;
const mesh_document_entries = 1 << 23;
const mesh_limit_text = ": mesh.Limits holds 4194304 vertices, 4194304 faces, 4096 indices per face and 16777216 indices";
const mesh_limit_codes = [_][]const u8{ "vertex_limit", "face_limit", "face_vertex_limit", "index_limit" };

/// A parsed `mesh_budget` detail. `code` is a `mesh_limit_codes` entry or `document_budget`.
const MeshBudget = struct { code: []const u8, entries: u64 = 0, left: u64 = 0 };

/// Parses `td40 CODE: mesh.Limits holds ...` or `td40 document_budget: the mesh holds N vertices
/// and indices, and L of the 8388608 in mesh_document_entries are left`.
fn meshBudget(detail: []const u8) ?MeshBudget {
    var t = detail;
    if (!take(&t, "td40 ")) return null;
    const colon = std.mem.indexOfScalar(u8, t, ':') orelse return null;
    const code = t[0..colon];
    if (oneOf(code, &mesh_limit_codes)) return if (std.mem.eql(u8, t[colon..], mesh_limit_text)) .{ .code = code } else null;
    if (!take(&t, "document_budget: the mesh holds ")) return null;
    const n = takeInt(&t) orelse return null;
    if (!take(&t, " vertices and indices, and ")) return null;
    const l = takeInt(&t) orelse return null;
    if (!std.mem.eql(u8, t, " of the 8388608 in mesh_document_entries are left")) return null;
    return .{ .code = "document_budget", .entries = n, .left = l };
}

/// Returns why the source mesh `m` fails the `mesh_budget` claim `b`, or null when it holds.
fn meshBudgetWhy(b: MeshBudget, m: SrcMesh) ?[]const u8 {
    if (std.mem.eql(u8, b.code, "vertex_limit")) return if (m.vertices > mesh_max_vertices) null else "the td40 record holds at most 4194304 vertices";
    if (std.mem.eql(u8, b.code, "face_limit")) return if (m.faces > mesh_max_faces) null else "the td40 record holds at most 4194304 faces";
    if (std.mem.eql(u8, b.code, "face_vertex_limit")) return if (m.max_degree > mesh_max_face_vertices) null else "every td41 face holds at most 4096 indices";
    if (std.mem.eql(u8, b.code, "index_limit")) return if (m.indices > mesh_max_indices) null else "the td40 record holds at most 16777216 indices";
    if (m.vertices > mesh_max_vertices or m.faces > mesh_max_faces or m.max_degree > mesh_max_face_vertices or m.indices > mesh_max_indices) return "the td40 record exceeds mesh.Limits, which mesh.decode reports first";
    if (b.entries != m.vertices + m.indices) return "the entry count differs from the td40 vertices plus td41 indices";
    return null;
}

/// The `Complete.Unreached` causes of src/complete_export.zig.
const unreached_causes = [_][]const u8{ "unplaced_definition", "hidden_layer", "hidden_class", "plan_layer", "alternate_2d", "recursive_block", "nonfinite_transform", "degenerate_transform", "unrepresentable_transform", "malformed_node", "layer_not_exported", "no_place", "not_walked" };
/// The `censusPlace` kinds of src/placement.zig. `none` and `fault` name no place node.
const census_places = [_][]const u8{ "definition", "design_layer", "sheet_layer", "other_layer", "none", "fault" };

/// A parsed unreached `detail`. `off` is null in the `<place>: <cause>` form.
const UnreachedDetail = struct { place: []const u8, off: ?u64, cause: []const u8 };

/// Parses `<place> <offset>: <cause>` or `<place>: <cause>`.
fn unreachedDetail(detail: []const u8) ?UnreachedDetail {
    const colon = std.mem.indexOf(u8, detail, ": ") orelse return null;
    const cause = detail[colon + 2 ..];
    if (!oneOf(cause, &unreached_causes)) return null;
    const head = detail[0..colon];
    const sp = std.mem.indexOfScalar(u8, head, ' ');
    const place = if (sp) |i| head[0..i] else head;
    if (!oneOf(place, &census_places)) return null;
    var off: ?u64 = null;
    if (sp) |i| {
        var t = head[i + 1 ..];
        off = takeInt(&t) orelse return null;
        if (t.len != 0) return null;
    }
    // A place with a node carries its offset. `none` and `fault` carry none.
    const nodeless = std.mem.eql(u8, place, "none") or std.mem.eql(u8, place, "fault");
    if (nodeless != (off == null)) return null;
    return .{ .place = place, .off = off, .cause = cause };
}

/// The `Complete.Declined` causes of src/complete_export.zig, with the
/// `declined_2d` reason of each. Null is a writer choice. missing_topology is unread geometry.
const declined_causes = [_]struct { []const u8, ?[]const u8 }{
    .{ "text_outside_group", null },          .{ "zero_length", null },
    .{ "wall_axis", null },                   .{ "unstroked", null },
    .{ "outside_header_box", "missing_topology" }, .{ "point_size", "missing_topology" },
    .{ "point_nonfinite", "missing_topology" }, .{ "not_written", "missing_topology" },
};
/// The 2D node types of src/complete_export.zig `Complete.draws2d`.
const draws2d_types = [_]u8{ 2, 3, 4, 5, 6, 8, 10, 13, 14, 17, 21, 22 };
/// The size of a td17 point that `emitNode` reads.
const point_bytes = 120;

/// A parsed `empty_target` detail. `counts` holds the graphic nodes per td.
const EmptyTarget = struct { off: u64, td: u64, class: []const u8, counts: [256]u64 = @splat(0), any: bool = false };

/// Parses `target <offset> td<n>: <class>` with ` td<a>:<count>` pairs after the class.
fn emptyTarget(detail: []const u8) ?EmptyTarget {
    var t = detail;
    if (!take(&t, "target ")) return null;
    var e = EmptyTarget{ .off = takeInt(&t) orelse return null, .td = 0, .class = "" };
    if (!take(&t, " td")) return null;
    e.td = takeInt(&t) orelse return null;
    if (!take(&t, ": ")) return null;
    const sp = std.mem.indexOfScalar(u8, t, ' ') orelse t.len;
    e.class = t[0..sp];
    t = t[sp..];
    while (t.len > 0) {
        if (!take(&t, " td")) return null;
        const td = takeInt(&t) orelse return null;
        if (td > 255 or !take(&t, ":")) return null;
        const n = takeInt(&t) orelse return null;
        if (n == 0) return null;
        e.counts[td] += n;
        e.any = true;
    }
    const counted = std.mem.eql(u8, e.class, "unsupported_graphic") or std.mem.eql(u8, e.class, "alternate_only");
    if (std.mem.eql(u8, e.class, "records_only")) {
        if (e.any) return null;
    } else if (!counted or !e.any) return null;
    return e;
}

/// The `curved_facets_detail` of src/placement.zig. The facets join
/// cached edge points, and core measures no distance of a facet interior from the surface.
const faceted_details = [_][]const u8{"curved_faces_tessellated: facets through Vectorworks cached edge points, deviation=unknown"};

/// A `--spline-solids` export appends the reason the exact spline solid declined.
const spline_declined = "; spline_solid declined: ";

fn facetedDetail(d: []const u8) bool {
    for (faceted_details) |f| {
        if (!std.mem.startsWith(u8, d, f)) continue;
        const rest = d[f.len..];
        if (rest.len == 0) return true;
        if (std.mem.startsWith(u8, rest, spline_declined) and rest.len > spline_declined.len) return true;
    }
    return false;
}

/// The td of a CSG owner, which holds the B-surface faces.
const csg_td = 84;
/// The td of a sweep. The complete export reads the CSG body of a td34 sweep as its own owner.
const sweep_td = 34;

fn csgOwner(td: anytype) bool {
    return td == csg_td or td == sweep_td;
}
/// The td of a class definition record.
const class_td = 94;
/// src/vwx_container.zig `min_node_size`.
const tree_min_node = 80;

/// The td9 point layout of src/unsupported_nodes.zig `decodeLocus`. The record holds 126 bytes.
/// 0x80 at +53 marks a plane frame, which the decoder refuses. The point is three f64 at +102.
const locus_td = 9;
const locus_bytes = 126;
const locus_frame_at = 53;
const locus_xyz_at = 102;

/// The point of the td9 at `off` in millimetres, or null for a record that
/// src/unsupported_nodes.zig `decodeLocus` refuses.
fn locusPoint(s: []const u8, off: u64) ?[3]f64 {
    if (off + locus_bytes > s.len or std.mem.readInt(u32, s[off..][0..4], .little) != locus_bytes) return null;
    if (s[off + locus_frame_at] == 0x80) return null;
    var p: [3]f64 = undefined;
    for (&p, 0..) |*c, i| {
        c.* = @bitCast(std.mem.readInt(u64, s[off + locus_xyz_at + 8 * i ..][0..8], .little));
        if (!std.math.isFinite(c.*)) return null;
    }
    return p;
}
/// The td13 rounded rectangle layout of src/unsupported_nodes.zig `decodeRbox`. The record
/// holds 204 bytes. 0x80 at +53 marks a plane frame. The f64 fields are the header rectangle
/// top, left, bottom and right at +104, the corner y and x at +140, the direction y and x at
/// +156, the sides l1 and l2 at +172 and the corner diameters y and x at +188.
const rbox_td = 13;
const rbox_bytes = 204;

/// The box of a td13 in millimetres: corners (x0, y0) and (x1, y1) and corner radii rx and ry.
const RboxRect = struct { x0: f64, y0: f64, x1: f64, y1: f64, rx: f64, ry: f64 };

/// The box of the td13 at `off`, or null for a record that src/unsupported_nodes.zig
/// `decodeRbox` refuses. The decoder refuses a direction other than (0, 1), a side that is not
/// positive, a header rectangle more than 1e-9 times max(1, the largest coordinate) from the
/// box, a diameter outside [0, side], and a diameter of 0 or within 1e-9 times max(1, side) of
/// the side.
fn rboxRect(s: []const u8, off: u64) ?RboxRect {
    if (off + rbox_bytes > s.len or std.mem.readInt(u32, s[off..][0..4], .little) != rbox_bytes) return null;
    if (s[off + locus_frame_at] == 0x80) return null;
    var v: [12]f64 = undefined;
    for (&v, [12]u64{ 104, 112, 120, 128, 140, 148, 156, 164, 172, 180, 188, 196 }) |*x, at| {
        x.* = @bitCast(std.mem.readInt(u64, s[off + at ..][0..8], .little));
        if (!std.math.isFinite(x.*)) return null;
    }
    const top, const left, const bottom, const right, const cy, const cx, const dy, const dx, const l1, const l2, const d_y, const d_x = v;
    if (dy != 0 or !(dx > 0) or !(l1 > 0) or !(l2 > 0)) return null;
    const b = RboxRect{ .x0 = cx, .y0 = cy, .x1 = cx + l1, .y1 = cy + l2, .rx = d_x / 2, .ry = d_y / 2 };
    const near = struct {
        fn f(x: f64, y: f64, scale: f64) bool {
            return @abs(x - y) <= 1e-9 * @max(1.0, scale);
        }
    }.f;
    const scale = @max(@max(@abs(b.x0), @abs(b.x1)), @max(@abs(b.y0), @abs(b.y1)));
    if (!near(left, b.x0, scale) or !near(right, b.x1, scale) or !near(bottom, b.y0, scale) or !near(top, b.y1, scale)) return null;
    if (d_y < 0 or d_y > l2 * (1 + 1e-12) or d_x < 0 or d_x > l1 * (1 + 1e-12)) return null;
    if (d_y == 0 or near(d_y, l2, l2) or d_x == 0 or near(d_x, l1, l1)) return null;
    return b;
}

/// The corner span a = 1 / (47.5 + 16√3) and the edge span e = (9 + 4√3) a of the native td13
/// SPLINE in a Vectorworks DXF reference.
fn rboxSpans() [2]f64 {
    const a = 1 / (47.5 + 16 * @sqrt(@as(f64, 3)));
    return .{ a, (9 + 4 * @sqrt(@as(f64, 3))) * a };
}

/// Three knots 0, then three spans of a at each of four corners with a span of e between
/// corners, then three knots 1.
fn rboxKnots() [21]f64 {
    const a, const e = rboxSpans();
    var k: [21]f64 = @splat(0);
    var t: f64 = 0;
    var i: usize = 3;
    for (0..4) |c| {
        for (0..3) |_| {
            t += a;
            k[i] = t;
            i += 1;
        }
        if (c == 3) break;
        t += e;
        k[i] = t;
        i += 1;
    }
    for (k[18..]) |*x| x.* = 1;
    return k;
}

/// The 18 control points of the native td13 SPLINE, clockwise from the top tangent point
/// (x1 - rx, y1). Each corner holds three points with u = √3 - 1 and v = 2 - √3. Coming along
/// a horizontal edge they are (X - sx rx u, Y), (X - sx rx v, Y - sy ry v) and
/// (X, Y - sy ry u) for the corner (X, Y) with the outward signs sx and sy. Coming along a
/// vertical edge the order turns round. The right, bottom and left midpoints sit between the
/// corners. Point 16 lies on the top edge at 1/2 + a/(4e) of the way from point 15 to point 17.
fn rboxNet(b: RboxRect) [18][2]f64 {
    const u = @sqrt(@as(f64, 3)) - 1;
    const v = 2 - @sqrt(@as(f64, 3));
    const corners = [4][4]f64{ .{ b.x1, b.y1, 1, 1 }, .{ b.x1, b.y0, 1, -1 }, .{ b.x0, b.y0, -1, -1 }, .{ b.x0, b.y1, -1, 1 } };
    const mids = [3][2]f64{ .{ b.x1, (b.y0 + b.y1) / 2 }, .{ (b.x0 + b.x1) / 2, b.y0 }, .{ b.x0, (b.y0 + b.y1) / 2 } };
    var n: [18][2]f64 = undefined;
    n[0] = .{ b.x1 - b.rx, b.y1 };
    var i: usize = 1;
    for (corners, 0..) |c, ci| {
        const X, const Y, const sx, const sy = c;
        var pts = [3][2]f64{ .{ X - sx * b.rx * u, Y }, .{ X - sx * b.rx * v, Y - sy * b.ry * v }, .{ X, Y - sy * b.ry * u } };
        if (ci % 2 == 1) std.mem.swap([2]f64, &pts[0], &pts[2]);
        for (pts) |q| {
            n[i] = q;
            i += 1;
        }
        if (ci < 3) {
            n[i] = mids[ci];
            i += 1;
        }
    }
    const a, const e = rboxSpans();
    n[17] = n[0];
    n[16] = .{ n[15][0] + (0.5 + a / (4 * e)) * (n[17][0] - n[15][0]), b.y1 };
    return n;
}

/// The size of a td94 record with a measured layout and the i16 visibility offset. See
/// src/class_visibility.zig.
const class_record_size = 188;
const class_visibility_at = 182;
/// The i16 hidden flag of a td31 layer. See src/vwx_container.zig `layer_hidden_at`.
const layer_hidden_at = 216;

fn oneOf(s: []const u8, set: []const []const u8) bool {
    for (set) |x| if (std.mem.eql(u8, s, x)) return true;
    return false;
}

pub const DiagOptions = struct {
    require: bool = false,
    source: ?*const Source = null,
    /// The MESH binding tests set this to join a DXF without xdata to a stream by its
    /// td40 records. The CLI leaves it false.
    legacy_dxf: bool = false,
    /// --match-vectorworks: the DXF comes from `vwx-export dxf --match-vectorworks`.
    match: bool = false,
};

fn codeIndex(c: []const u8) ?usize {
    for (diag_codes, 0..) |x, i| if (std.mem.eql(u8, c, x)) return i;
    return null;
}

const OwnerDiags = struct { refused: u64 = 0, budget: u64 = 0, line: u64 = 0 };

/// Review 796c4ec4 R2: core f55a5a6e wrote unplaced_definition for definitions that a component
/// group or a sheet layer places, and the check accepted any cause in a definition. `m` holds the
/// `reach_*` bits of definition `u.off` in the stream. `owner_alt` holds when the owner is in a
/// component group of that definition.
fn checkDefinitionCause(r: *Report, off: u64, u: UnreachedDetail, m: u8, owner_alt: bool, outer: ?Owner) !void {
    const po = u.off.?;
    const is = struct {
        fn cause(x: UnreachedDetail, c: []const u8) bool {
            return std.mem.eql(u8, x.cause, c);
        }
    };
    const placed = m & (reach_design | reach_alt) != 0;
    const design = m & reach_design != 0;
    const sheet = m & reach_sheet != 0;
    const alt = m & reach_alt != 0;
    if (is.cause(u, "alternate_2d")) {
        // A hybrid route is an alternate that the stream bits leave out.
        const hybrid = outer != null and outer.?.alt_routes > outer.?.component_group;
        if (!(owner_alt and placed) and !(!owner_alt and alt and !design) and !hybrid)
            try r.fail("row at {d}: alternate_2d, and no stream component group holds the owner or places definition {d}", .{ off, po });
        return;
    }
    if (is.cause(u, "plan_layer")) {
        if (!design) try r.fail("row at {d}: plan_layer, and no stream td15 on a design layer places definition {d}", .{ off, po });
        return;
    }
    if (m == 0) {
        if (!is.cause(u, "unplaced_definition"))
            try r.fail("row at {d}: cause {s}, and no stream td15 on a layer or in a placed definition places definition {d}, which is unplaced_definition", .{ off, u.cause, po });
        return;
    }
    if (is.cause(u, "unplaced_definition"))
        try r.fail("row at {d}: unplaced_definition, and stream td15 instances place definition {d} (design {}, sheet or other {}, component group {})", .{ off, po, design, sheet, alt });
    if (owner_alt and placed) {
        try r.fail("row at {d}: cause {s}, and the owner is in a component group of placed definition {d}, which is alternate_2d", .{ off, u.cause, po });
    } else if (!design and alt) {
        try r.fail("row at {d}: cause {s}, and only stream component groups place definition {d}, which is alternate_2d", .{ off, u.cause, po });
    } else if (m == reach_sheet and !is.cause(u, "layer_not_exported")) {
        try r.fail("row at {d}: cause {s}, and only stream td15 instances on sheet or other layers place definition {d}, which is layer_not_exported", .{ off, u.cause, po });
    }
}

/// The vwx-export/1 object row of a td111 or td113 node.
/// `world` is null when the row has no `world` key.
const NurbsRow = struct { td: i64, status: []const u8, reason: ?[]const u8, detail: ?[]const u8, repr: ?[]const u8, hidden: ?bool, placements: ?u64, layer: ?[]const u8 = null, world: ?std.json.Value = null };

/// The src/placement.zig `nurbs_flat_tol` in mm. A td113 whose proved mesh bound is at most this
/// value is `exact` and has no row.
const nurbs_flat_tol = 1e-9;
/// The `nurbs_nodes.reason` codes of a td113 mesh over its point limit.
const nurbs_budget_codes = [_][]const u8{ "too_many_points", "tolerance_not_reached" };
/// The `nurbs_nodes.reason` codes of a record over `nurbs_nodes.Limits`.
const nurbs_limit_codes = [_][]const u8{ "piece_limit", "point_limit", "record_limit" };
const nurbs_limit_text = ": nurbs_nodes.Limits holds 4096 pieces, 65536 points per net and 64 records";
/// The `Complete.trimRow` causes of an omitted trim whose target has a row that is not omitted.
const trim_causes = [_][]const u8{ "different_container", "target_without_row", "different_block", "target_not_surface_mesh", "different_layer", "different_hidden_state", "unreached" };

/// Returns why `detail` is not the resource refusal of the td111 or td113 at `off`, or null.
/// A trim detail `trim of td113 S: target omitted. D` holds the refusal D of its td113 S.
fn nurbsBudgetWhy(a: Allocator, td: i64, detail: []const u8, stream: ?[]const u8, off: u64) Allocator.Error!?[]const u8 {
    var t = detail;
    if (td == nc.curve_td and take(&t, "trim of td113 ")) {
        const so = takeInt(&t) orelse return "the trim detail names no td113 offset";
        if (!take(&t, ": target omitted. ")) return "the trim detail does not name an omitted target";
        if (stream) |s| if (std.mem.indexOfScalar(u64, try nc.trimsOf(a, s, so), off) == null) return "the stream gives the named td113 another trim";
        return nurbsBudgetWhy(a, nc.surface_td, t, stream, so);
    }
    if (td == nc.surface_td) t = nc.splitDeclined(t).body;
    if (!take(&t, if (td == nc.surface_td) "td113 " else "td111 ")) return "the detail does not start with the node type";
    const colon = std.mem.indexOfScalar(u8, t, ':') orelse return "the detail names no reason code";
    const code = t[0..colon];
    if (oneOf(code, &nurbs_limit_codes)) {
        if (!std.mem.eql(u8, t[colon..], nurbs_limit_text)) return "the detail does not give nurbs_nodes.Limits";
        if (stream) |s| if (!nc.limitHolds(s, off, code)) return "the stream record is within the limit that the code names";
        return null;
    }
    if (td != nc.surface_td or !oneOf(code, &nurbs_budget_codes)) return "the code is not a nurbs_nodes resource code";
    return budgetDetail(try std.fmt.allocPrint(a, "XT face 0{s}", .{t[colon..]}));
}

/// What checkNurbs found for one td113. The trim rows read it. `spline` marks a td113 written
/// as 3DSOLIDs. `n`, `degree` and `rational` are the checker decode of its net.
const SurfaceResult = struct {
    exact: bool = false,
    verified: bool = false,
    kind: []const u8 = "",
    spline: bool = false,
    n: [2]usize = .{ 0, 0 },
    degree: [2]usize = .{ 0, 0 },
    rational: bool = false,
};

/// Counts and maxima of checkNurbs. The deviations are in mm.
const NurbsTotals = struct {
    td113: u64 = 0,
    td113_exact: u64 = 0,
    td113_fallback: u64 = 0,
    td113_omitted: u64 = 0,
    td113_refused_by_checker: u64 = 0,
    td113_omitted_unconfirmed: u64 = 0,
    td113_omitted_confirmed: u64 = 0,
    /// td113s written as 3DSOLIDs by src/complete_export.zig `Complete.splineSolid`.
    td113_spline: u64 = 0,
    polyfaces: u64 = 0,
    triangles: u64 = 0,
    vertex_dev: f64 = 0,
    centroid_dev: f64 = 0,
    area_rel: f64 = 0,
    /// Area checks on a loop region of a surface that is flat and of one that is not.
    area_loops: [2]u64 = .{ 0, 0 },
    dropped: u64 = 0,
    /// Rows with a bound `world` object, and those whose occurrences mirror, change the shape
    /// or take the `product` bound.
    world: u64 = 0,
    world_mirrored: u64 = 0,
    world_nonuniform: u64 = 0,
    world_product: u64 = 0,
    /// Rows whose bound the INSERT texts leave open at `Dxf.export_cap`. `product` rows with at
    /// most `export_cap` distinct composed matrices, and `composite` rows with more.
    world_cap_product: u64 = 0,
    world_cap_composite: u64 = 0,
    world_max_scale: f64 = 0,
    /// Rows whose deviation has a `sampled` bound, and the largest `Occ.err` of a bound row.
    world_sampled: u64 = 0,
    world_insert_rounding: f64 = 0,
    td111: u64 = 0,
    splines: u64 = 0,
    td111_omitted: u64 = 0,
    trims: u64 = 0,
    trim_fallback: u64 = 0,
    trim_omitted: u64 = 0,
};

/// Binds each td111 and td113 row and DXF entity to the stream record. tests/m3d-complete-export/
/// nurbs_check.zig decodes the record and evaluates it. This is self-consistency between the
/// stream and the DXF, not agreement with the DXF that Vectorworks writes.
/// - A td113 polyface vertex lies on k times the surface within the 6-decimal rounding. A
///   `trim_polygon` vertex may also be off by the claimed deviation.
/// - A triangle centroid lies within the claimed deviation of the surface for an `exact`
///   bound and within the 0.01 mm mesh tolerance for a `sampled` bound. Its closest surface
///   point lies in the trim region. Each normal points along Su x Sv.
/// - The mesh area matches the surface area of the trim region.
/// - A td111 SPLINE holds the stored degree, knots, weights and control points.
/// - A `trim_of_surface` row names the td113 that the stream gives the trim. The td113
///   polyfaces carry its placements and hidden state.
fn checkNurbs(a: Allocator, r: *Report, dx: *Dxf, sr: *const Source, census: ?*Census, rows: *const std.AutoArrayHashMapUnmanaged(u64, NurbsRow), diags: *const std.AutoArrayHashMapUnmanaged(u64, []const u8)) !void {
    if (dx.prov.count() == 0) return;
    var offs: ArrayList(u64) = .empty;
    var it = sr.nodes.iterator();
    while (it.next()) |e| if (e.value_ptr.* == nc.curve_td or e.value_ptr.* == nc.surface_td) try offs.append(a, e.key_ptr.*);
    std.mem.sort(u64, offs.items, {}, std.sort.asc(u64));
    if (offs.items.len == 0 and dx.nurbs_polys.items.len == 0 and dx.splines.items.len == 0) return;
    const k = if (dx.insunits) |u| unitScale(u) else null;
    if (k == null) try r.fail("the DXF HEADER has no $INSUNITS of mm, cm, m, in or ft, so the td111 and td113 coordinates are compared at scale 1", .{});
    const kk = k orelse 1.0;
    var polys: std.AutoHashMapUnmanaged(u64, ArrayList(usize)) = .empty;
    for (dx.nurbs_polys.items, 0..) |p, i| {
        const g = try polys.getOrPut(a, p.off);
        if (!g.found_existing) g.value_ptr.* = .empty;
        try g.value_ptr.append(a, i);
    }
    var splines: std.AutoHashMapUnmanaged(u64, ArrayList(usize)) = .empty;
    for (dx.splines.items, 0..) |p, i| {
        const g = try splines.getOrPut(a, p.off);
        if (!g.found_existing) g.value_ptr.* = .empty;
        try g.value_ptr.append(a, i);
    }
    var trim_of: std.AutoHashMapUnmanaged(u64, u64) = .empty;
    var twice: std.AutoHashMapUnmanaged(u64, void) = .empty;
    for (offs.items) |off| if (sr.nodes.get(off).? == nc.surface_td) {
        const ts = try nc.trimsOf(a, sr.stream, off);
        for (ts) |t| try trim_of.put(a, t, off);
        if (ts.len > 1) try twice.put(a, off, {});
    };
    var results: std.AutoHashMapUnmanaged(u64, SurfaceResult) = .empty;
    var tot = NurbsTotals{};
    for (offs.items) |off| if (sr.nodes.get(off).? == nc.surface_td) {
        try results.put(a, off, try checkSurface(a, r, dx, sr, census, rows, &polys, &trim_of, twice.contains(off), off, kk, &tot));
    };
    for (offs.items) |off| if (sr.nodes.get(off).? == nc.curve_td) {
        if (trim_of.get(off)) |so| {
            try checkTrim(a, r, dx, sr, census, rows, &results, off, so, &tot);
        } else try checkCurve(a, r, dx, sr, census, rows, &splines, off, kk, &tot);
    };
    for (diags.keys(), diags.values()) |off, detail| {
        const row = rows.get(off) orelse {
            try r.fail("diagnostic mesh_budget at {d}: no td111 or td113 object row names this node", .{off});
            continue;
        };
        if (!std.mem.eql(u8, row.status, "omitted") or row.reason == null or !std.mem.eql(u8, row.reason.?, "resource_limit"))
            try r.fail("diagnostic mesh_budget at {d}: the row is '{s}' with reason '{s}', and a td{d} over its budget is omitted with resource_limit", .{ off, row.status, row.reason orelse "null", row.td });
        if (row.detail == null or !std.mem.eql(u8, row.detail.?, detail)) try r.fail("diagnostic mesh_budget at {d}: the row detail differs from the diagnostic detail", .{off});
    }
    for (rows.keys(), rows.values()) |off, row| {
        if (row.reason != null and std.mem.eql(u8, row.reason.?, "resource_limit") and !diags.contains(off))
            try r.fail("row at {d}: td{d} omitted with resource_limit, and no mesh_budget row names it", .{ off, row.td });
    }
    try r.kv("nurbs_td113", "{d}\t{d}\t{d}\t{d}", .{ tot.td113, tot.td113_exact, tot.td113_fallback, tot.td113_omitted });
    try r.kv("nurbs_td113_refused_by_checker", "{d}", .{tot.td113_refused_by_checker});
    try r.kv("nurbs_td113_omitted_unconfirmed", "{d}", .{tot.td113_omitted_unconfirmed});
    try r.kv("nurbs_td113_omitted_confirmed", "{d}", .{tot.td113_omitted_confirmed});
    try r.kv("nurbs_td113_spline_solid", "{d}", .{tot.td113_spline});
    try r.kv("nurbs_td113_polyfaces", "{d}\t{d}", .{ tot.polyfaces, tot.triangles });
    try r.kv("nurbs_td113_max_vertex_deviation_mm", "{e:.3}", .{tot.vertex_dev});
    try r.kv("nurbs_td113_max_centroid_deviation_mm", "{e:.3}", .{tot.centroid_dev});
    try r.kv("nurbs_td113_max_area_error_rel", "{e:.3}", .{tot.area_rel});
    try r.kv("nurbs_td113_area_loops", "{d}\t{d}", .{ tot.area_loops[0], tot.area_loops[1] });
    try r.kv("nurbs_td113_dropped", "{d}", .{tot.dropped});
    try r.kv("nurbs_world_rows", "{d}\t{d}\t{d}\t{d}", .{ tot.world, tot.world_mirrored, tot.world_nonuniform, tot.world_product });
    try r.kv("nurbs_world_cap_undecided", "{d}\t{d}", .{ tot.world_cap_product, tot.world_cap_composite });
    try r.kv("nurbs_world_max_scale", "{e:.3}", .{tot.world_max_scale});
    try r.kv("nurbs_world_insert_rounding", "{e:.3}", .{tot.world_insert_rounding});
    try r.kv("nurbs_td111_standalone", "{d}\t{d}\t{d}", .{ tot.td111, tot.splines, tot.td111_omitted });
    try r.kv("nurbs_td111_trims", "{d}\t{d}\t{d}", .{ tot.trims, tot.trim_fallback, tot.trim_omitted });
}

/// The first `n` bytes of a row detail for a failure message.
fn clip(detail: ?[]const u8, n: usize) []const u8 {
    const d: []const u8 = detail orelse "null";
    return d[0..@min(d.len, n)];
}

/// The routes of the census owner at `off`, or null for a node outside the census owners.
fn nurbsRoutes(census: ?*Census, off: u64) ?u64 {
    const c = census orelse return null;
    const ow = c.owners.get(off) orelse return null;
    return if (ow.ok) ow.instances else null;
}

fn checkSurface(a: Allocator, r: *Report, dx: *Dxf, sr: *const Source, census: ?*Census, rows: *const std.AutoArrayHashMapUnmanaged(u64, NurbsRow), polys: *const std.AutoHashMapUnmanaged(u64, ArrayList(usize)), trim_of: *const std.AutoHashMapUnmanaged(u64, u64), two_trims: bool, off: u64, k: f64, tot: *NurbsTotals) !SurfaceResult {
    _ = trim_of;
    const row = rows.get(off);
    const ps = polys.get(off);
    if (row) |rw| if (std.mem.eql(u8, rw.status, "unreached")) return .{};
    // src/complete_export.zig `Complete.splineSolid` writes the td113 as 3DSOLIDs with an exact row,
    // which prints no row. Its trim row holds the detail.
    var solids: u64 = 0;
    var others: u64 = 0;
    if (dx.prov.get(off)) |list| for (list.items) |p| {
        if (std.mem.eql(u8, p.type, "3DSOLID")) solids += 1 else others += 1;
    };
    if (solids > 0 and (row != null or others > 0)) {
        try r.fail("td113 at {d}: {d} 3DSOLIDs carry its VWX_SOURCE, with a row '{s}' and {d} other DXF entities. A spline td113 has 3DSOLIDs alone and no row", .{ off, solids, if (row) |rw| rw.status else "null", others });
        return .{};
    }
    const spline = solids > 0;
    if (row == null and ps == null and !spline) {
        if (nurbsRoutes(census, off)) |n| if (n > 0) try r.fail("td113 at {d}: the census owner has {d} routes, and no row, polyface or 3DSOLID names it", .{ off, n });
        return .{};
    }
    tot.td113 += 1;
    // The checker decodes the record and its trim and names the refusal it expects.
    var why: []const u8 = "";
    var refuse: ?[]const u8 = null;
    const net = try nc.readNet(a, sr.stream, off, &why);
    var region: ?nc.Region = null;
    var trimmed = false;
    var pieces: ?[]nc.Piece = null;
    if (net == null) refuse = why else {
        var two = false;
        const t = nc.trimOf(sr.stream, off, &two);
        trimmed = t != null;
        pieces = if (t) |to| try nc.readCurve(a, sr.stream, to, &why) else null;
        const n = net.?;
        if (two_trims) {
            refuse = "trim_count";
        } else if (t != null and pieces == null) {
            refuse = why;
        } else if (trimmed and (n.lo(0) != 0 or n.hi(0) != 1 or n.lo(1) != 0 or n.hi(1) != 1)) {
            refuse = "trim_domain_unverified";
        } else {
            region = try nc.region(a, n, pieces, &why);
            if (region == null) refuse = why else if (region.?.rect == null and !n.affine()) refuse = "trim_not_affine";
        }
    }
    if (refuse != null) tot.td113_refused_by_checker += 1;
    if (row) |rw| if (std.mem.eql(u8, rw.status, "omitted")) {
        tot.td113_omitted += 1;
        if (ps != null) try r.fail("row at {d}: td113 omitted, and {d} DXF polyfaces carry its VWX_SOURCE", .{ off, ps.?.items.len });
        const resource = rw.reason != null and std.mem.eql(u8, rw.reason.?, "resource_limit");
        if (!resource and refuse == null) switch (try omittedWhy(a, net.?, region.?, pieces, trimmed, rw)) {
            .confirmed => tot.td113_omitted_confirmed += 1,
            .unconfirmed => tot.td113_omitted_unconfirmed += 1,
            .contradicted => |why_not| try r.fail("row at {d}: td113 omitted with detail '{s}', and the checker decodes the record and its trim: {s}", .{ off, rw.detail orelse "null", why_not }),
        };
        return .{};
    };
    const n = net orelse {
        try r.fail("td113 at {d}: the export writes it, and the checker refuses the record: {s}", .{ off, why });
        return .{};
    };
    if (refuse) |x| {
        try r.fail("td113 at {d}: the export writes it, and the checker refuses the trimmed surface: {s}", .{ off, x });
        return .{};
    }
    const rg = region.?;
    const kind = nc.kindOf(n, rg, trimmed);
    if (spline) {
        tot.td113_spline += 1;
        if (!std.mem.eql(u8, kind, "untrimmed") and !std.mem.eql(u8, kind, "full_rectangle"))
            try r.fail("td113 at {d}: {d} 3DSOLIDs carry its VWX_SOURCE, and src/complete_export.zig `Complete.splineSolid` writes only untrimmed and full_rectangle surfaces, and the checker finds {s}", .{ off, solids, kind });
        const placed = dx.provPlacements(off);
        if (nurbsRoutes(census, off)) |routes| if (placed == null or placed.? != routes)
            try r.fail("td113 at {d}: the census owner has {d} routes, and the DXF places its 3DSOLIDs {?d} times", .{ off, routes, placed });
        return .{ .exact = true, .verified = true, .kind = kind, .spline = true, .n = n.n, .degree = n.degree, .rational = n.rational() };
    }
    const grid = rg.rect != null;
    var allow: f64 = nurbs_flat_tol;
    var dmesh: ?nc.Detail = null;
    if (row) |rw| {
        tot.td113_fallback += 1;
        if (!std.mem.eql(u8, rw.status, "fallback") or rw.repr == null or !std.mem.eql(u8, rw.repr.?, "surface_mesh"))
            try r.fail("row at {d}: td113 '{s}' with representation '{s}', and a written td113 is a surface_mesh fallback", .{ off, rw.status, rw.repr orelse "null" });
        if (rw.reason == null or !std.mem.eql(u8, rw.reason.?, "missing_dxf_mapping")) try r.fail("row at {d}: td113 fallback with reason '{s}', and the polyface stands for a surface without a DXF mapping", .{ off, rw.reason orelse "null" });
        dmesh = nc.parseDetail(rw.detail orelse "");
        // `Complete.splineSolid` declines with the trim kind when the surface is trimmed.
        if (nc.splitDeclined(rw.detail orelse "").cause) |c| if (oneOf(c, &nc.kinds) and (!std.mem.eql(u8, c, kind) or std.mem.eql(u8, c, "untrimmed") or std.mem.eql(u8, c, "full_rectangle")))
            try r.fail("row at {d}: td113 spline_solid declined: {s}, and the checker finds kind {s}", .{ off, c, kind });
        if (dmesh) |d| {
            if (!std.mem.eql(u8, d.kind, kind)) try r.fail("row at {d}: td113 detail names trim kind {s}, and the stream gives {s}", .{ off, d.kind, kind });
            if (!std.mem.eql(u8, d.method, if (grid) "rectangle_grid" else "trim_polygon")) try r.fail("row at {d}: td113 kind {s} with method {s}", .{ off, kind, d.method });
            if (!(d.deviation <= mesh_tolerance_mm)) try r.fail("row at {d}: td113 deviation {e} mm is above the {d} mm tolerance", .{ off, d.deviation, mesh_tolerance_mm });
            const exact = std.mem.eql(u8, d.bound, "exact");
            const provable = if (grid) n.degree[0] == 1 and n.degree[1] == 1 and !n.rational() else d.deviation == 0;
            if (exact and !provable) try r.fail("row at {d}: td113 bound exact, and only a degree 1x1 non-rational grid or a zero-deviation trim polygon has a proved bound", .{off});
            if (exact and d.deviation <= nurbs_flat_tol) try r.fail("row at {d}: td113 proved within {e} mm, and src/complete_export.zig writes such a surface as exact without a row", .{ off, d.deviation });
            if (d.points > bsurf_face_points) try r.fail("row at {d}: td113 mesh holds {d} points, above the 16384-point face budget", .{ off, d.points });
            allow = if (exact) d.deviation else mesh_tolerance_mm;
            try checkWorld(r, dx, rw, off, off, d.deviation, dx.poly_decimals, tot);
        } else try r.fail("row at {d}: td113 surface_mesh detail '{s}' is not 'td113 KIND METHOD BOUND deviation=E mm points=N triangles=N dropped=N'", .{ off, clip(rw.detail, 80) });
    } else {
        tot.td113_exact += 1;
        const provable = if (grid) n.degree[0] == 1 and n.degree[1] == 1 and !n.rational() else n.affine();
        if (!provable) try r.fail("td113 at {d}: no row marks it exact, and the {d}x{d} degree {d}x{d} {s} net has no proved mesh bound", .{ off, n.n[0], n.n[1], n.degree[0], n.degree[1], if (n.rational()) "rational" else "non-rational" });
    }
    const list = ps orelse {
        try r.fail("td113 at {d}: the row claims a mesh, and no DXF polyface carries its VWX_SOURCE", .{off});
        return .{};
    };
    var mag: f64 = 1;
    for (n.hw) |q| for (0..3) |c| {
        mag = @max(mag, @abs(q[c] / q[3]));
    };
    // The polyface writes 6 decimals in DXF units.
    const round = 1e-6 / k + 1e-12 * mag;
    const vtol = round + (if (grid) 0 else allow);
    const ctol = allow + round;
    var smin = std.math.inf(f64);
    for ([_]f64{ 0.25, 0.5, 0.75 }) |fu| for ([_]f64{ 0.25, 0.5, 0.75 }) |fv| {
        const j = n.partials(n.lo(0) + fu * (n.hi(0) - n.lo(0)), n.lo(1) + fv * (n.hi(1) - n.lo(1)));
        smin = @min(smin, @min(nc.len(j[0]), nc.len(j[1])));
    };
    const uv_tol = 1e-9 + ctol / @max(smin, 1e-300);
    const area = try nc.regionArea(a, n, rg);
    if (dmesh) |d| {
        // src/nurbs_nodes.zig `triangulate` bridges each hole into its outer loop with 2
        // repeated corners and ear clips each outer loop of V corners into V - 2 triangles.
        // `earClip` counts a zero-area ear as dropped. src/bspline.zig `gridMesh` makes
        // 2 (nu - 1)(nv - 1) triangles from nu x nv points and drops those of zero area.
        tot.dropped += d.dropped;
        var outer: u64 = 0;
        var holes: u64 = 0;
        for (rg.depth) |dp| {
            if (dp % 2 == 0) outer += 1 else holes += 1;
        }
        if (grid and gridSides(d.points, d.triangles + d.dropped) == null)
            try r.fail("row at {d}: td113 triangles={d} dropped={d} points={d}, and no nu x nv grid with nu, nv >= 2 gives 2 (nu - 1)(nv - 1) triangles", .{ off, d.triangles, d.dropped, d.points });
        if (!grid and d.triangles + d.dropped + 2 * outer != d.points + 2 * holes)
            try r.fail("row at {d}: td113 triangles={d} dropped={d} points={d}, and {d} outer loops with {d} holes give triangles + dropped = points + 2 x holes - 2 x outer loops", .{ off, d.triangles, d.dropped, d.points, outer, holes });
    }
    const perim = nc.perimeter(n, rg);
    // The polyfaces of the td113 in each container form one mesh.
    var done: std.AutoHashMapUnmanaged(usize, void) = .empty;
    for (list.items) |pi| {
        const container = dx.nurbs_polys.items[pi].container;
        if ((try done.getOrPut(a, container)).found_existing) continue;
        var verts: ArrayList(f64) = .empty;
        var tris: ArrayList([3]u32) = .empty;
        var line: usize = 0;
        for (list.items) |pj| {
            const p = dx.nurbs_polys.items[pj];
            if (p.container != container) continue;
            if (line == 0) line = p.line;
            tot.polyfaces += 1;
            if (p.bad) |b| try r.fail("line {d}: td113 {d} polyface: {s}", .{ p.line, off, b });
            const base: u32 = @intCast(verts.items.len / 3);
            try verts.appendSlice(a, p.verts.items);
            for (p.tris.items) |t| try tris.append(a, .{ t[0] + base, t[1] + base, t[2] + base });
        }
        tot.triangles += tris.items.len;
        var m = nc.Measure{};
        nc.verify(n, rg, verts.items, tris.items, k, vtol, uv_tol, &m);
        tot.vertex_dev = @max(tot.vertex_dev, m.vertex_dev);
        tot.centroid_dev = @max(tot.centroid_dev, m.centroid_dev);
        if (m.far_vertex) |v| try r.fail("line {d}: td113 {d} polyface vertex {d} is {e:.3} mm or more from the surface, above the {e:.3} mm allowance", .{ line, off, v, m.vertex_dev, vtol });
        if (m.centroid_dev > ctol) try r.fail("line {d}: td113 {d} triangle centroid is {e:.3} mm from the surface, above the {e:.3} mm allowance", .{ line, off, m.centroid_dev, ctol });
        if (m.outside > 0) try r.fail("line {d}: td113 {d}: {d} triangle centroids lie outside the {s} trim region", .{ line, off, m.outside, kind });
        if (m.flipped > 0) try r.fail("line {d}: td113 {d}: {d} triangles have zero area or a normal against Su x Sv", .{ line, off, m.flipped });
        if (dmesh) |d| if (d.triangles != tris.items.len) try r.fail("line {d}: td113 {d} polyfaces hold {d} triangles, and the row detail counts {d}", .{ line, off, tris.items.len, d.triangles });
        {
            const A = area;
            if (rg.rect == null) tot.area_loops[@intFromBool(!n.flat(nurbs_flat_tol))] += 1;
            // A mesh within the deviation bound has no upper area bound. Long thin triangles
            // on a twisted surface lie at an angle to it. One td113 of a test document has
            // 0.25 by 3e-4 triangles in (u, v) and 0.18% more area than the surface.
            const affine = n.affine();
            const tol = @as(f64, if (affine) 1e-9 else 1e-3) * A + perim * ctol + m.edges * round;
            const over_tol = @as(f64, if (affine) 1e-9 else 1e-2) * A + perim * ctol + m.edges * round;
            const err = m.mesh_area - A;
            if (A > 0) tot.area_rel = @max(tot.area_rel, @abs(err) / A);
            if (err < -tol or err > over_tol) try r.fail("line {d}: td113 {d} polyfaces cover {d:.6} mm2, and the {s} trim region covers {d:.6} mm2 of the surface", .{ line, off, m.mesh_area, kind, A });
        }
    }
    return .{ .exact = row == null, .verified = true, .kind = kind };
}

/// The grid sides nu <= nv with nu x nv = `points` and 2 (nu - 1)(nv - 1) = `cells2`, or null.
fn gridSides(points: u64, cells2: u64) ?[2]u64 {
    if (cells2 % 2 != 0) return null;
    var nu: u64 = 2;
    while (nu * nu <= points) : (nu += 1) {
        if (points % nu != 0) continue;
        const nv = points / nu;
        if ((nu - 1) * (nv - 1) * 2 == cells2) return .{ nu, nv };
    }
    return null;
}

fn checkCurve(a: Allocator, r: *Report, dx: *Dxf, sr: *const Source, census: ?*Census, rows: *const std.AutoArrayHashMapUnmanaged(u64, NurbsRow), splines: *const std.AutoHashMapUnmanaged(u64, ArrayList(usize)), off: u64, k: f64, tot: *NurbsTotals) !void {
    const row = rows.get(off);
    const sp = splines.get(off);
    if (row) |rw| if (std.mem.eql(u8, rw.status, "unreached")) return;
    if (row == null and sp == null) {
        if (nurbsRoutes(census, off)) |n| if (n > 0) try r.fail("td111 at {d}: the census owner has {d} routes, and no row or SPLINE names it", .{ off, n });
        return;
    }
    tot.td111 += 1;
    var why: []const u8 = "";
    const pieces = try nc.readCurve(a, sr.stream, off, &why);
    if (row) |rw| {
        if (std.mem.eql(u8, rw.status, "omitted")) {
            tot.td111_omitted += 1;
            if (sp != null) try r.fail("row at {d}: td111 omitted, and {d} DXF SPLINE records carry its VWX_SOURCE", .{ off, sp.?.items.len });
            var d = rw.detail orelse "";
            if (!take(&d, "td111 ") or d.len == 0) try r.fail("row at {d}: td111 omitted with detail '{s}', which names no nurbs_nodes reason", .{ off, rw.detail orelse "null" });
            return;
        }
        try r.fail("row at {d}: td111 '{s}' with representation '{s}', and the stream gives no td113 that it trims", .{ off, rw.status, rw.repr orelse "null" });
        return;
    }
    const ps = pieces orelse {
        try r.fail("td111 at {d}: the export writes SPLINE records, and the checker refuses the record: {s}", .{ off, why });
        return;
    };
    var done: std.AutoHashMapUnmanaged(usize, void) = .empty;
    for (sp.?.items) |si| {
        const container = dx.splines.items[si].container;
        if ((try done.getOrPut(a, container)).found_existing) continue;
        var i: usize = 0;
        for (sp.?.items) |sj| {
            const e = dx.splines.items[sj];
            if (e.container != container) continue;
            defer i += 1;
            if (i >= ps.len) {
                try r.fail("line {d}: td111 {d} SPLINE {d}, and the record holds {d} pieces", .{ e.line, off, i, ps.len });
                continue;
            }
            tot.splines += 1;
            if (try splineWhy(a, e, ps[i], k)) |w| try r.fail("line {d}: td111 {d} SPLINE {d}: {s}", .{ e.line, off, i, w });
        }
        if (i < ps.len) try r.fail("td111 at {d}: {s} holds {d} SPLINE records, and the record holds {d} pieces", .{ off, dx.blocks.items[container].name, i, ps.len });
    }
}

/// Returns how the SPLINE `e` differs from the piece `p` scaled by `k`, or null.
fn splineWhy(a: Allocator, e: SplineEnt, p: nc.Piece, k: f64) !?[]const u8 {
    const n = p.hw.len;
    const rational = p.rational();
    const first = p.point(0);
    const last = p.point(n - 1);
    const closed = first[0] == last[0] and first[1] == last[1] and first[2] == last[2];
    const flags: i64 = @as(i64, if (closed) 1 else 0) | @as(i64, if (rational) 4 else 0);
    if (e.flags != flags) return try std.fmt.allocPrint(a, "70 is {d}, and the piece gives {d}", .{ e.flags, flags });
    if (e.degree != p.degree) return try std.fmt.allocPrint(a, "71 is {d}, and the piece has degree {d}", .{ e.degree, p.degree });
    if (e.nknots != p.knots.len or e.knots.len != p.knots.len) return try std.fmt.allocPrint(a, "72 is {d} with {d} knots, and the piece has {d}", .{ e.nknots, e.knots.len, p.knots.len });
    if (e.ncp != n or e.points.len != 3 * n) return try std.fmt.allocPrint(a, "73 is {d} with {d} coordinates, and the piece has {d} points", .{ e.ncp, e.points.len, n });
    for (e.knots, p.knots, 0..) |x, y, i| if (!coordClose(x, y)) return try std.fmt.allocPrint(a, "knot {d} is {d}, and the record holds {d}", .{ i, x, y });
    if (e.weights.len != (if (rational) n else 0)) return try std.fmt.allocPrint(a, "{d} weights, and the piece is {s} with {d} points", .{ e.weights.len, if (rational) "rational" else "non-rational", n });
    for (e.weights, 0..) |x, i| if (!coordClose(x, p.hw[i][3])) return try std.fmt.allocPrint(a, "weight {d} is {d}, and the record holds {d}", .{ i, x, p.hw[i][3] });
    for (0..n) |i| {
        const q = p.point(i);
        for (0..3) |c| {
            const want = k * q[c];
            const got = e.points[3 * i + c];
            // The SPLINE writes 9 decimals.
            if (!(@abs(got - want) <= 1e-9 + 1e-12 * @abs(want))) return try std.fmt.allocPrint(a, "control point {d} coordinate {d} is {d}, and {d} times the record gives {d}", .{ i, c, got, k, want });
        }
    }
    return null;
}

/// The checker's finding on the detail of an omitted td113 that it decodes and maps to a region.
const OmittedFinding = union(enum) {
    /// The checker repeats the cause with its own test.
    confirmed,
    /// The checker meshes no surface, so the cause stays an exporter claim.
    unconfirmed,
    /// The checker finds the record free of the cause. The payload says why.
    contradicted: []const u8,
};

/// The `nurbs_nodes.reason` codes that nurbs_check.zig `readNet`, `readCurve`, `trimOf` and
/// `region` test. A record that the checker reads and maps to a region has none of them.
const nurbs_decoded_codes = [_][]const u8{ "record_short", "size_mismatch", "not_curve", "not_surface", "plane_frame", "no_pieces", "piece_short", "knot_count_field", "piece_flag", "knot_descending", "trim_count", "trim_not_planar", "trim_domain_unverified", "trim_not_affine" };

/// Binds the detail of an omitted td113 that is not a resource refusal to the record. `n`,
/// `rg` and `pieces` are the checker decode of the record and of its trim.
/// - A code in `nurbs_decoded_codes` is contradicted.
/// - `trim_open` is contradicted when every trim piece starts within 1e-9 of the end of the
///   piece before it or of its loop start. The exporter joins pieces within 1e-7.
/// - `trim_domain` is confirmed when an on-curve trim control point lies outside
///   [-1e-9, 1 + 1e-9]. The on-curve points are those of a degree-1 non-rational piece and
///   the first and last point of each piece.
/// - `trim_crossing` and `triangulation` are contradicted on a rectangle region, which
///   The exporter meshes with `rectangle_grid`. `trim_crossing` on straight loops is
///   confirmed by a proper crossing of two loop edges and contradicted without one. On
///   curved loops it is unconfirmed.
/// - `trim_degenerate` is unconfirmed when a loop has an absolute (u, v) area of at most
///   1e-6 and contradicted otherwise.
/// - `KIND METHOD: no triangle of nonzero area` needs the checker kind and method. It is
///   unconfirmed.
fn omittedWhy(a: Allocator, n: nc.Net, rg: nc.Region, pieces: ?[]const nc.Piece, trimmed: bool, rw: NurbsRow) !OmittedFinding {
    var d = nc.splitDeclined(rw.detail orelse "").body;
    if (!take(&d, "td113 ") or d.len == 0) return .{ .contradicted = "the detail names no nurbs_nodes reason" };
    const reason = rw.reason orelse "";
    if (std.mem.indexOfScalar(u8, d, ' ')) |sp| {
        const kind = d[0..sp];
        var rest = d[sp + 1 ..];
        const method = if (rg.rect != null) "rectangle_grid" else "trim_polygon";
        const want_kind = nc.kindOf(n, rg, trimmed);
        if (!take(&rest, method) or !std.mem.eql(u8, rest, ": no triangle of nonzero area"))
            return .{ .contradicted = try std.fmt.allocPrint(a, "the checker meshes kind {s} with {s}", .{ want_kind, method }) };
        if (!std.mem.eql(u8, kind, want_kind)) return .{ .contradicted = try std.fmt.allocPrint(a, "the checker finds kind {s}", .{want_kind}) };
        if (!std.mem.eql(u8, reason, "missing_topology")) return .{ .contradicted = "an empty mesh has reason missing_topology" };
        return .unconfirmed;
    }
    const code = d;
    if (oneOf(code, &nurbs_decoded_codes)) return .{ .contradicted = "the code names a record fault that the checker tests" };
    if (!std.mem.startsWith(u8, code, "trim_") and !std.mem.eql(u8, code, "triangulation")) return .{ .contradicted = "the code is not a nurbs_nodes reason for a decoded record" };
    if (!std.mem.eql(u8, reason, "missing_topology")) return .{ .contradicted = "a trim code has reason missing_topology" };
    const ps = pieces orelse return .{ .contradicted = "the td113 has no trim" };
    if (std.mem.eql(u8, code, "trim_open")) {
        return if (trimGap(ps) <= 1e-9) .{ .contradicted = "each trim piece starts at the end of the piece before it or closes its loop" } else .unconfirmed;
    }
    if (std.mem.eql(u8, code, "trim_domain")) {
        for (ps) |p| for (0..p.hw.len) |i| {
            if (!(p.degree == 1 and !p.rational()) and i != 0 and i != p.hw.len - 1) continue;
            const q = p.point(i);
            for (q[0..2]) |x| if (!(x >= -1e-9 and x <= 1 + 1e-9)) return .confirmed;
        };
        return .{ .contradicted = "every on-curve trim control point lies in the unit domain" };
    }
    if (std.mem.eql(u8, code, "trim_crossing") or std.mem.eql(u8, code, "triangulation")) {
        if (rg.rect != null) return .{ .contradicted = "the trim region is a rectangle, which src/nurbs_nodes.zig meshes with rectangle_grid" };
        if (std.mem.eql(u8, code, "triangulation") or !rg.linear) return .unconfirmed;
        return if (try loopsCross(a, rg.loops)) .confirmed else .{ .contradicted = "no two edges of the straight trim loops cross" };
    }
    if (std.mem.eql(u8, code, "trim_degenerate")) {
        for (rg.loops) |l| if (@abs(nc.ringArea(l)) <= 1e-6) return .unconfirmed;
        return .{ .contradicted = "each trim loop encloses more than 1e-6 in (u, v)" };
    }
    return .{ .contradicted = "the code is not a nurbs_nodes trim reason" };
}

/// The largest distance in (u, v) from the start of a trim piece to the nearer of the end of
/// the piece before it and the start of its loop. A loop closes when a piece ends within
/// 1e-6 of the loop start, as in nurbs_check.zig `region`.
fn trimGap(ps: []const nc.Piece) f64 {
    var g: f64 = 0;
    var start: ?nc.V3 = null;
    var prev: ?nc.V3 = null;
    for (ps) |p| {
        const first = p.eval(p.knots[p.degree]);
        const last = p.eval(p.knots[p.hw.len]);
        if (prev) |q| g = @max(g, @max(@abs(first[0] - q[0]), @abs(first[1] - q[1])));
        if (start == null) start = first;
        prev = last;
        if (@max(@abs(last[0] - start.?[0]), @abs(last[1] - start.?[1])) <= 1e-6) {
            g = @max(g, @max(@abs(last[0] - start.?[0]), @abs(last[1] - start.?[1])));
            start = null;
            prev = null;
        }
    }
    return g;
}

/// True when two edges of the closed `loops` cross at a point inside both edges. Edges that
/// share an end point or touch at an end point do not cross.
fn loopsCross(a: Allocator, loops: []const []const [2]f64) !bool {
    var edges: ArrayList([2][2]f64) = .empty;
    for (loops) |l| for (l, 0..) |p, i| {
        try edges.append(a, .{ p, l[(i + 1) % l.len] });
    };
    const e = edges.items;
    for (e, 0..) |x, i| for (e[i + 1 ..]) |y| {
        const d1 = orient(y[0], y[1], x[0]);
        const d2 = orient(y[0], y[1], x[1]);
        const d3 = orient(x[0], x[1], y[0]);
        const d4 = orient(x[0], x[1], y[1]);
        if (d1 * d2 < 0 and d3 * d4 < 0) return true;
    };
    return false;
}

fn orient(p: [2]f64, q: [2]f64, x: [2]f64) f64 {
    return (q[0] - p[0]) * (x[1] - p[1]) - (q[1] - p[1]) * (x[0] - p[0]);
}

/// Bind the `world` object of the td113 `surface_mesh` or `trim_of_surface` row at `off` to
/// `Dxf.occ` of the container that holds the polyfaces of the td113 at `so`. `dev` is the
/// detail deviation, which the detail rounds to 4 significant digits.
/// The summary `precision` object against the decimals of the DXF coordinate texts. The
/// rounding is half a unit of the last decimal in DXF units over the `$INSUNITS` DXF units
/// per mm.
fn checkPrecision(r: *Report, dx: *const Dxf, s: std.json.ObjectMap) !void {
    const used = dx.poly_decimals.max > 0 or dx.spline_decimals.max > 0;
    const p = s.get("precision") orelse {
        if (used) try r.fail("summary: precision is absent, and the DXF holds td113 polyface vertices or SPLINE control points", .{});
        return;
    };
    if (p != .object) return r.fail("summary: precision is not an object", .{});
    const k = if (dx.insunits) |u| unitScale(u) else null;
    for ([_]struct { []const u8, []const u8, Decimals, []const u8 }{
        .{ "polyface_decimals", "polyface_rounding_mm", dx.poly_decimals, "precision_polyface_decimals" },
        .{ "spline_decimals", "spline_rounding_mm", dx.spline_decimals, "precision_spline_decimals" },
    }) |e| {
        const d = uint(p.object, e[0]) orelse {
            try r.fail("summary: precision {s} is not a non-negative integer", .{e[0]});
            continue;
        };
        try r.kv(e[3], "{d}", .{d});
        if (e[2].max > 0 and (e[2].min != d or e[2].max != d)) try r.fail("summary: precision {s} {d}, and the DXF texts hold {d} to {d} decimals", .{ e[0], d, e[2].min, e[2].max });
        const got: ?f64 = switch (p.object.get(e[1]) orelse .null) {
            .float => |x| x,
            .integer => |x| @floatFromInt(x),
            else => null,
        };
        if (got == null) {
            try r.fail("summary: precision {s} is not a number", .{e[1]});
            continue;
        }
        if (k) |kk| {
            const want = 0.5 * std.math.pow(f64, 10, -@as(f64, @floatFromInt(d))) / kk;
            if (!(@abs(got.? - want) <= 1e-9 * want)) try r.fail("summary: precision {s} {e}, and half a unit of decimal {d} over {e} DXF units per mm is {e}", .{ e[1], got.?, d, kk, want });
        }
    }
}

/// The `classes` of a world object. Each composed matrix of the INSERT chains of the block
/// joins the first class with its determinant sign and singular values within 1e-9 of the
/// class `scale_max`. Each class count is the occurrences that join it. The list is null for
/// a `product` bound, for saturated placements and past `class_cap` classes.
fn checkClasses(r: *Report, dx: *Dxf, o: *const Occ, w: std.json.ObjectMap, none: bool, off: u64, name: []const u8, dev: f64) !void {
    const cls = w.get("classes") orelse std.json.Value.null;
    if (none) {
        if (cls != .null) try r.fail("row at {d}: world classes is set, and the bound is product or the placements saturate", .{off});
        return;
    }
    // `Occ.err` bounds the change of each singular value from the INSERT text rounding.
    const near = struct {
        fn f(x: f64, y: f64, scale: f64, err: f64) bool {
            return @abs(x - y) <= 1e-9 * scale + err;
        }
    }.f;
    if (cls == .null) {
        var reps: ArrayList(struct { bool, f64, f64 }) = .empty;
        var it = o.mats.iterator();
        while (it.next()) |kv| {
            const m: [9]f64 = @bitCast(kv.key_ptr.*);
            const sv = svExtremes(m);
            const neg = matDet(m) < 0;
            for (reps.items) |c| {
                if (c[0] == neg and near(c[1], sv[0], c[2], o.err) and near(c[2], sv[1], c[2], o.err)) break;
            } else try reps.append(dx.a, .{ neg, sv[0], sv[1] });
        }
        if (reps.items.len <= class_cap) try r.fail("row at {d}: world classes is null, and the composed INSERT chains of block {s} fall in {d} classes", .{ off, name, reps.items.len });
        return;
    }
    if (cls != .array or cls.array.items.len == 0 or cls.array.items.len > class_cap) return r.fail("row at {d}: world classes is not a list of 1 to {d} classes", .{ off, class_cap });
    const Class = struct { count: u64, neg: bool, smin: f64, smax: f64, seen: u64 = 0 };
    var list: ArrayList(Class) = .empty;
    for (cls.array.items, 0..) |c, i| {
        const num = struct {
            fn f(v: ?std.json.Value) ?f64 {
                return switch (v orelse return null) {
                    .float => |x| x,
                    .integer => |x| @floatFromInt(x),
                    else => null,
                };
            }
        }.f;
        if (c != .object) return r.fail("row at {d}: world class {d} is not an object", .{ off, i });
        const count = uint(c.object, "count");
        const neg = c.object.get("mirrored") orelse std.json.Value.null;
        const smin = num(c.object.get("scale_min"));
        const smax = num(c.object.get("scale_max"));
        const dmm = num(c.object.get("deviation_mm"));
        if (count == null or neg != .bool or smin == null or smax == null or dmm == null) return r.fail("row at {d}: world class {d} lacks a count, mirrored, scale_min, scale_max or deviation_mm", .{ off, i });
        const want = dev * smax.?;
        if (!(@abs(dmm.? - want) <= 5e-4 * want)) try r.fail("row at {d}: world class {d} deviation_mm {e}, and the detail deviation times its scale_max is {e}", .{ off, i, dmm.?, want });
        try list.append(dx.a, .{ .count = count.?, .neg = neg.bool, .smin = smin.?, .smax = smax.? });
    }
    var sat = false;
    var it = o.mats.iterator();
    while (it.next()) |kv| {
        const m: [9]f64 = @bitCast(kv.key_ptr.*);
        const sv = svExtremes(m);
        const neg = matDet(m) < 0;
        for (list.items) |*c| {
            if (c.neg == neg and near(c.smin, sv[0], c.smax, o.err) and near(c.smax, sv[1], c.smax, o.err)) {
                c.seen = satAdd(c.seen, kv.value_ptr.*, &sat);
                break;
            }
        } else try r.fail("row at {d}: a composed INSERT chain of block {s} with scales {e} to {e} and mirrored {} joins no world class", .{ off, name, sv[0], sv[1], neg });
    }
    for (list.items, 0..) |c, i| if (c.seen != c.count) try r.fail("row at {d}: world class {d} counts {d}, and {d} composed INSERT chains of block {s} join it", .{ off, i, c.count, c.seen, name });
}

/// `dec` holds the decimals of the polyface vertex texts of the row. The scale comparisons
/// allow 1e-9 of the scale plus `Occ.err` of the block. `Occ.err` is dimensionless. A vertex
/// at distance L mm from the block origin moves by at most `Occ.err` times L mm.
fn checkWorld(r: *Report, dx: *Dxf, row: NurbsRow, off: u64, so: u64, dev: f64, dec: Decimals, tot: *NurbsTotals) !void {
    const w = row.world orelse return r.fail("row at {d}: no world field, and a row with a td113 deviation has one", .{off});
    const list = dx.prov.get(so) orelse return;
    if (dx.occ.len == 0 or list.items.len == 0) return;
    const ci = list.items[0].container;
    for (list.items) |p| if (p.container != ci) return r.fail("td113 at {d}: polyfaces at DXF lines {d} and {d} are in two containers", .{ so, list.items[0].line, p.line });
    const o = &dx.occ[ci];
    const name = dx.blocks.items[ci].name;
    if (o.sign[0] == 0 and o.sign[1] == 0) {
        if (w != .null) try r.fail("row at {d}: world is set, and no INSERT chain from model space places block {s}", .{ off, name });
        return;
    }
    if (w != .object) return r.fail("row at {d}: world is not an object, and model space places block {s}", .{ off, name });
    const num = struct {
        fn f(obj: std.json.ObjectMap, key: []const u8) ?f64 {
            return switch (obj.get(key) orelse return null) {
                .float => |x| x,
                .integer => |x| @floatFromInt(x),
                else => null,
            };
        }
    }.f;
    const close = struct {
        fn f(x: f64, y: f64, err: f64) bool {
            return @abs(x - y) <= 1e-9 * @max(@abs(x), @abs(y)) + err;
        }
    }.f;
    const smin = num(w.object, "scale_min");
    const smax = num(w.object, "scale_max");
    const dmm = num(w.object, "deviation_mm");
    const bound = if (w.object.get("bound")) |b| (if (b == .string) b.string else "") else "";
    const mir = w.object.get("mirrored") orelse std.json.Value{ .bool = false };
    const non = w.object.get("nonuniform") orelse std.json.Value{ .bool = false };
    if (smin == null or smax == null or dmm == null) return r.fail("row at {d}: world scale_min, scale_max or deviation_mm is not a number", .{off});
    var cmin = std.math.inf(f64);
    var cmax: f64 = 0;
    var cnon: u64 = 0;
    var sat = false;
    var it = o.mats.iterator();
    while (it.next()) |kv| {
        const sv = svExtremes(@bitCast(kv.key_ptr.*));
        cmin = @min(cmin, sv[0]);
        cmax = @max(cmax, sv[1]);
        if (sv[1] - sv[0] > 1e-9 * sv[1]) cnon = satAdd(cnon, kv.value_ptr.*, &sat);
    }
    // src/placement.zig `BlockOccurrences.add` writes `product` when a block has more than
    // `export_cap` distinct composed matrices. Each INSERT chain composes one matrix, so a block
    // with at most `export_cap` chains takes `composite`. The INSERT texts round the matrices.
    // Two distinct product matrices can round to one checker matrix, and one product matrix can
    // come from chains whose rounded compositions differ. A count of distinct checker matrices
    // on the other side of `export_cap` leaves the bound undecided. The stream holds no
    // composed matrix, so the checker reports each such row as undecided.
    const chains = satAdd(o.sign[0], o.sign[1], &sat);
    if (std.mem.eql(u8, bound, "composite")) {
        if (!o.over and o.mats.count() > dx.export_cap) {
            tot.world_cap_composite += 1;
            try r.undecide("row at {d}: world bound composite, and the INSERT chains of block {s} compose {d} distinct checker matrices, more than src/export_report.zig occurrence_cap {d}. Rounded INSERT texts can split one product matrix", .{ off, name, o.mats.count(), dx.export_cap });
        }
        if (o.over) {
            try r.fail("row at {d}: world bound composite, and the INSERT chains of block {s} compose more than {d} distinct matrices", .{ off, name, dx.occ_cap });
        } else {
            if (!close(smin.?, cmin, o.err) or !close(smax.?, cmax, o.err)) try r.fail("row at {d}: world scales {e} to {e}, and the composed INSERT chains of block {s} give {e} to {e}. The INSERT texts allow a dimensionless scale change of {e}", .{ off, smin.?, smax.?, name, cmin, cmax, o.err });
            if (row.placements != null and !(non == .integer and non.integer >= 0 and @as(u64, @intCast(non.integer)) == cnon)) try r.fail("row at {d}: world nonuniform is not {d}, the count of composed INSERT chains of block {s} that change the shape", .{ off, cnon, name });
        }
    } else if (std.mem.eql(u8, bound, "product")) {
        tot.world_product += 1;
        if (chains <= dx.export_cap) {
            try r.fail("row at {d}: world bound product, and the {d} INSERT chains of block {s} compose at most {d} distinct matrices. src/export_report.zig occurrence_cap {d} keeps them", .{ off, chains, name, chains, dx.export_cap });
        } else if (!o.over and o.mats.count() <= dx.export_cap) {
            tot.world_cap_product += 1;
            try r.undecide("row at {d}: world bound product, and the {d} INSERT chains of block {s} compose {d} distinct checker matrices, at most src/export_report.zig occurrence_cap {d}. Rounded INSERT texts can merge product matrices", .{ off, chains, name, o.mats.count(), dx.export_cap });
        }
        if (!close(smin.?, o.pmin, o.err) or !close(smax.?, o.pmax, o.err)) try r.fail("row at {d}: world product scales {e} to {e}, and the per-INSERT products of block {s} give {e} to {e}. The INSERT texts allow a dimensionless scale change of {e}", .{ off, smin.?, smax.?, name, o.pmin, o.pmax, o.err });
        if (!o.over and (cmax > smax.? * (1 + 1e-9) + o.err or cmin < smin.? * (1 - 1e-9) - o.err)) try r.fail("row at {d}: world product scales {e} to {e}, and a composed chain of block {s} reaches {e} to {e}", .{ off, smin.?, smax.?, name, cmin, cmax });
        if (non != .null) try r.fail("row at {d}: world bound product with a nonuniform count", .{off});
    } else try r.fail("row at {d}: world bound '{s}' is not composite or product", .{ off, bound });
    if (row.placements == null) {
        if (mir != .null) try r.fail("row at {d}: placements saturate, and world mirrored is a count", .{off});
    } else if (!(mir == .integer and mir.integer >= 0 and @as(u64, @intCast(mir.integer)) == o.sign[1]))
        try r.fail("row at {d}: world mirrored is not {d}, the count of INSERT chains of block {s} with a negative determinant", .{ off, o.sign[1], name });
    const want = dev * smax.?;
    if (!(@abs(dmm.? - want) <= 5e-4 * want)) try r.fail("row at {d}: world deviation_mm {e}, and the detail deviation times scale_max is {e}", .{ off, dmm.?, want });
    try checkClasses(r, dx, o, w.object, row.placements == null or !std.mem.eql(u8, bound, "composite") or o.over, off, name, dev);
    if (num(w.object, "rounding_mm")) |rmm| {
        const k = if (dx.insunits) |u| unitScale(u) else null;
        if (k != null and dec.max > 0) {
            const half = 0.5 * std.math.pow(f64, 10, -@as(f64, @floatFromInt(dec.max))) / k.?;
            const rw = @sqrt(3.0) * half * smax.?;
            if (!(@abs(rmm - rw) <= 1e-9 * rw)) try r.fail("row at {d}: world rounding_mm {e}, and the {d} vertex decimals over {e} DXF units per mm times scale_max give {e}", .{ off, rmm, dec.max, k.?, rw });
        }
    } else try r.fail("row at {d}: world rounding_mm is not a number", .{off});
    tot.world += 1;
    if (o.sign[1] != 0) tot.world_mirrored += 1;
    if (cnon != 0 or o.over) tot.world_nonuniform += 1;
    tot.world_max_scale = @max(tot.world_max_scale, smax.?);
    tot.world_insert_rounding = @max(tot.world_insert_rounding, o.err);
}

/// Bind the `world` object of the td84 row at `off` with B-surface note `nt`. The exporter
/// `Complete.surfaces` gives a row with a meshed face the note deviation, and `finish` gives
/// it the world occurrences of its block. A `sampled` note deviation stays a sampled value in
/// `deviation_mm`. A row with no meshed face has no `world` key.
fn checkSurfaceWorld(r: *Report, dx: ?*Dxf, off: u64, o: std.json.ObjectMap, nt: SurfaceNote, placements: ?u64, tot: *NurbsTotals) !void {
    const w = o.get("world");
    if (nt.meshed == 0) {
        if (w != null) try r.fail("row at {d}: world is set, and the B-surface note meshes no face", .{off});
        return;
    }
    if (w == null) return r.fail("row at {d}: no world field, and a td84 row with meshed B-surface faces has one", .{off});
    if (nt.sampled) tot.world_sampled += 1;
    const d = dx orelse return;
    if (d.prov.count() == 0) return;
    const row = NurbsRow{ .td = csg_td, .status = "fallback", .reason = null, .detail = null, .repr = null, .hidden = null, .placements = placements, .world = w };
    try checkWorld(r, d, row, off, off, nt.deviation, d.csg_decimals, tot);
}

fn checkTrim(a: Allocator, r: *Report, dx: *Dxf, sr: *const Source, census: ?*Census, rows: *const std.AutoArrayHashMapUnmanaged(u64, NurbsRow), results: *const std.AutoHashMapUnmanaged(u64, SurfaceResult), off: u64, so: u64, tot: *NurbsTotals) !void {
    _ = a;
    const row = rows.get(off) orelse {
        if (dx.prov.contains(off)) try r.fail("td111 at {d}: the trim of td113 {d} has DXF entities and no row. Its (u, v) points are no world curve", .{ off, so });
        if (nurbsRoutes(census, off)) |n| if (n > 0) try r.fail("td111 at {d}: the trim of td113 {d} has {d} census routes and no row", .{ off, so, n });
        return;
    };
    if (std.mem.eql(u8, row.status, "unreached")) return;
    tot.trims += 1;
    // src/complete_export.zig `Complete.row` takes the layer of a td31 scope and null in a block.
    const on_layer = if (sr.scopeOf(off)) |sc| (sr.nodes.get(sc) orelse 0) == 31 else false;
    if (on_layer != (row.layer != null)) try r.fail("row at {d}: trim layer {s}{s}{s}, and its scope is {s}", .{ off, if (row.layer != null) "'" else "", row.layer orelse "null", if (row.layer != null) "'" else "", if (on_layer) "a td31 layer" else "a definition" });
    if (dx.prov.contains(off)) try r.fail("row at {d}: the trim of td113 {d} has DXF entities. Its (u, v) points are no world curve", .{ off, so });
    var t = row.detail orelse "";
    if (!take(&t, "trim of td113 ") or takeInt(&t) != so or !take(&t, ": ")) {
        try r.fail("row at {d}: trim detail '{s}', and the stream gives td113 {d} as its surface", .{ off, clip(row.detail, 60), so });
        return;
    }
    const trow = rows.get(so);
    const res = results.get(so) orelse SurfaceResult{};
    const want = trimCause(dx, sr, rows, off, so);
    if (std.mem.eql(u8, row.status, "fallback")) {
        tot.trim_fallback += 1;
        if (row.repr == null or !std.mem.eql(u8, row.repr.?, "trim_of_surface")) try r.fail("row at {d}: trim fallback with representation '{s}'", .{ off, row.repr orelse "null" });
        if (row.reason == null or !std.mem.eql(u8, row.reason.?, "missing_dxf_mapping")) try r.fail("row at {d}: trim fallback with reason '{s}'", .{ off, row.reason orelse "null" });
        if (want) |c| try r.fail("row at {d}: trim fallback, and the stream and DXF give the trim of td113 {d} the omitted cause {s}", .{ off, so, c });
        if (!res.verified) try r.fail("row at {d}: trim fallback, and the polyfaces or 3DSOLIDs of td113 {d} are not verified", .{ off, so });
        if (nc.parseDetail(t)) |d| try checkWorld(r, dx, row, off, so, d.deviation, dx.poly_decimals, tot);
        if (trow) |tr| {
            if (!std.mem.eql(u8, tr.status, "fallback") or tr.detail == null or !std.mem.eql(u8, t, tr.detail.?)) try r.fail("row at {d}: trim detail '{s}', and td113 {d} row is '{s}' with detail '{s}'", .{ off, t, so, tr.status, tr.detail orelse "null" });
            if (!eqlOpt(row.layer, tr.layer)) try r.fail("row at {d}: trim layer '{s}', and td113 {d} has layer '{s}'", .{ off, row.layer orelse "null", so, tr.layer orelse "null" });
        } else if (nc.parseDetail(t)) |d| {
            if (res.verified and !res.exact or res.spline or !std.mem.eql(u8, d.kind, res.kind) or !std.mem.eql(u8, d.bound, "exact") or !(d.deviation <= nurbs_flat_tol))
                try r.fail("row at {d}: trim detail '{s}' names an exact td113 {d}, and the checker finds kind {s} exact {} spline {}", .{ off, t, so, res.kind, res.exact, res.spline });
        } else if (nc.parseSplineDetail(t)) |d| {
            if (!res.spline or !std.mem.eql(u8, d.kind, res.kind) or !std.meta.eql(d.n, res.n) or !std.meta.eql(d.degree, res.degree) or d.rational != res.rational)
                try r.fail("row at {d}: trim detail '{s}' names a spline td113 {d}, and the checker finds spline {} kind {s} net={d}x{d} degree={d}x{d} rational={}", .{ off, t, so, res.spline, res.kind, res.n[0], res.n[1], res.degree[0], res.degree[1], res.rational });
        } else try r.fail("row at {d}: trim detail '{s}' is not the detail of td113 {d}", .{ off, t, so });
        const n = dx.provPlacements(so);
        if (n == null or row.placements == null or n.? != row.placements.?) try r.fail("row at {d}: trim placements {?d}, and the DXF places the polyfaces of td113 {d} {d} times", .{ off, row.placements, so, n orelse 0 });
        // Dxf.viewHidden folds in the INSERT chains, so a layer-0 polyface in a block also binds.
        if (dx.prov.get(so)) |list| for (list.items) |p| {
            const h = dx.viewHidden(p);
            if (row.hidden == null or row.hidden.? != h) try r.fail("row at {d}: trim hidden {?}, and DXF line {d} of td113 {d} is {s} through its group 60, layer and INSERT chains", .{ off, row.hidden, p.line, so, if (h) "hidden" else "shown" });
        };
        return;
    }
    if (!std.mem.eql(u8, row.status, "omitted")) {
        try r.fail("row at {d}: trim status '{s}' is not fallback, omitted or unreached", .{ off, row.status });
        return;
    }
    tot.trim_omitted += 1;
    if (take(&t, "target omitted. ")) {
        if (trow == null or !std.mem.eql(u8, trow.?.status, "omitted") or trow.?.detail == null or !std.mem.eql(u8, t, trow.?.detail.?))
            try r.fail("row at {d}: trim names an omitted target, and td113 {d} has no omitted row with detail '{s}'", .{ off, so, t });
        if (trow) |tr| if (!std.meta.eql(tr.reason != null, row.reason != null) or (tr.reason != null and row.reason != null and !std.mem.eql(u8, tr.reason.?, row.reason.?)))
            try r.fail("row at {d}: trim reason '{s}', and td113 {d} has reason '{s}'", .{ off, row.reason orelse "null", so, tr.reason orelse "null" });
        if (want) |c| if (!std.mem.eql(u8, c, "target_omitted")) try r.fail("row at {d}: trim names an omitted target, and the stream and DXF give the cause {s}", .{ off, c });
        return;
    }
    if (row.reason == null or !std.mem.eql(u8, row.reason.?, "missing_topology")) try r.fail("row at {d}: trim omitted with reason '{s}', and an unmatched target gives missing_topology", .{ off, row.reason orelse "null" });
    if (!oneOf(t, &trim_causes)) return r.fail("row at {d}: trim cause '{s}' is not a Complete.trimRow cause", .{ off, t });
    if (want == null or !std.mem.eql(u8, t, want.?)) try r.fail("row at {d}: trim cause {s}, and the stream and DXF give the trim of td113 {d} {s}", .{ off, t, so, want orelse "a fallback row" });
}

/// The `Complete.trimRow` cause that the stream and the DXF give the trim at `off` of the td113
/// at `so`, or null for a fallback trim. The causes are tested in the `Complete.trimRow` order.
/// - The stream parents differ: `different_container`.
/// - The td113 has no row and no DXF entity: `target_without_row`. A td113 with an `exact`
///   row has polyfaces.
/// - The td113 row is omitted: `target_omitted`.
/// - The td113 row is unreached: `unreached`.
/// - The td113 row is a fallback whose representation is not `surface_mesh`: `target_not_surface_mesh`.
/// - `Source.classState` differs between the two nodes: `different_hidden_state`.
/// One parent gives one scope. So one block, one layer and one class chain above the parent
/// follow, and `different_block` and `different_layer` never apply.
fn trimCause(dx: *const Dxf, sr: *const Source, rows: *const std.AutoArrayHashMapUnmanaged(u64, NurbsRow), off: u64, so: u64) ?[]const u8 {
    if (!std.meta.eql(sr.parent.get(off), sr.parent.get(so))) return "different_container";
    const trow = rows.get(so) orelse {
        return if (dx.prov.contains(so)) (if (std.meta.eql(sr.classState(off), sr.classState(so))) null else "different_hidden_state") else "target_without_row";
    };
    if (std.mem.eql(u8, trow.status, "omitted")) return "target_omitted";
    if (!std.mem.eql(u8, trow.status, "fallback") and !std.mem.eql(u8, trow.status, "exact")) return trow.status;
    if (trow.repr == null or !std.mem.eql(u8, trow.repr.?, "surface_mesh")) return "target_not_surface_mesh";
    if (!std.meta.eql(sr.classState(off), sr.classState(so))) return "different_hidden_state";
    return null;
}

fn eqlOpt(x: ?[]const u8, y: ?[]const u8) bool {
    if (x == null or y == null) return x == null and y == null;
    return std.mem.eql(u8, x.?, y.?);
}

/// A `parts` row of src/export_report.zig `writeParts`.
const PartsRow = struct { td: u64, count: u64 };
const PartsRows = std.AutoArrayHashMapUnmanaged([2]u64, PartsRow);

/// Read one `parts` row into `parts` by source offset and scope offset.
/// - Each field is present. `emitted_scope_kind` is `design_layer`, `definition`, `plugin`,
///   `group` or `sheet_layer`.
/// - One row names each source offset and scope offset.
/// - With `src`, the node has the row's type. The scope is `Source.scopeOf` of the node, and
///   its td is 31, 16 or 86 for the scope kind.
fn partsRow(a: Allocator, r: *Report, o: std.json.ObjectMap, src: ?*const Source, parts: *PartsRows) !void {
    const off = uint(o, "source_offset");
    const td = uint(o, "node_type");
    const count = uint(o, "emitted_part_count");
    const scope = uint(o, "emitted_scope");
    if (off == null or td == null or count == null or scope == null) {
        try r.fail("parts row {d}: source_offset, node_type, emitted_part_count or emitted_scope is not a non-negative integer", .{parts.count() + 1});
        return;
    }
    const kind = str(o, "emitted_scope_kind") orelse "";
    const kinds = [_]struct { []const u8, u8 }{ .{ "design_layer", 31 }, .{ "definition", 16 }, .{ "plugin", 86 }, .{ "group", 11 }, .{ "sheet_layer", 31 } };
    var scope_td: ?u8 = null;
    for (kinds) |k| if (std.mem.eql(u8, kind, k[0])) {
        scope_td = k[1];
    };
    if (scope_td == null) {
        try r.fail("parts row at {d}: emitted_scope_kind '{s}' is not design_layer, definition, plugin, group or sheet_layer", .{ off.?, kind });
        return;
    }
    const g = try parts.getOrPut(a, .{ off.?, scope.? });
    if (g.found_existing) {
        try r.fail("parts row at {d}: second parts row for scope {d}", .{ off.?, scope.? });
        return;
    }
    g.value_ptr.* = .{ .td = td.?, .count = count.? };
    const sr = src orelse return;
    const t = sr.nodes.get(off.?) orelse {
        try r.fail("parts row at {d}: the stream chain holds no node at this offset", .{off.?});
        return;
    };
    if (t != td.?) try r.fail("parts row at {d}: node_type {d}, and the stream node holds td {d}", .{ off.?, td.?, t });
    const want = sr.scopeOf(off.?);
    if (!sr.scopeFits(off.?, scope.?)) {
        try r.fail("parts row at {d}: emitted_scope {d}, and the nearest td31, td16 or td86 container of the node is {?d}", .{ off.?, scope.?, want });
        return;
    }
    const st = sr.nodes.get(scope.?).?;
    if (st != scope_td.?) try r.fail("parts row at {d}: emitted_scope_kind {s}, and scope {d} is td {d}", .{ off.?, kind, scope.?, st });
}

/// Bind the `parts` rows to the `VWX_SOURCE` entities of `dx`.
/// - Each source offset and scope offset in the xdata has a parts row. Its
///   `emitted_part_count` is the number of those entities, and its `node_type` is their 1070.
/// - A row with a count above 0 has entities in the DXF.
/// `source_parts_rows` counts the rows, the rows with count 0 and the entities they bind. It
/// is `absent` for a stderr without parts rows and without the summary `parts_rows` marker, as
/// from a binary before src/export_report.zig `writeParts`. With the marker, each xdata source
/// offset and scope offset fails without its row, also when the stderr holds no parts row.
/// The INSERT of a layer view block names its td31 as node and scope and has no row.
/// A move of an entity between nodes changes two DXF counts. A substitution
/// that keeps each count passes this rule.
fn bindParts(a: Allocator, r: *Report, dx: *const Dxf, parts: *const PartsRows, marker: bool) !void {
    if (parts.count() == 0 and !marker) {
        try r.kv("source_parts_rows", "absent", .{});
        return;
    }
    const Got = struct { count: u64 = 0, td: u64, line: usize };
    var got: std.AutoArrayHashMapUnmanaged([2]u64, Got) = .empty;
    for (dx.prov.keys(), dx.prov.values()) |off, list| for (list.items) |p| {
        const g = try got.getOrPut(a, .{ off, p.scope });
        if (!g.found_existing) g.value_ptr.* = .{ .td = p.td, .line = p.line };
        g.value_ptr.count += 1;
    };
    var entities: u64 = 0;
    for (got.keys(), got.values()) |k, g| {
        if (g.td == 31 and k[0] == k[1]) continue;
        const row = parts.get(k) orelse {
            try r.fail("line {d}: {d} entities of node {d} in scope {d}, and stderr holds no parts row for them", .{ g.line, g.count, k[0], k[1] });
            continue;
        };
        if (row.count != g.count) try r.fail("line {d}: the DXF holds {d} entities of node {d} in scope {d}, and its parts row gives emitted_part_count {d}", .{ g.line, g.count, k[0], k[1], row.count });
        if (row.td != g.td) try r.fail("line {d}: entities of node {d} name td {d}, and its parts row gives node_type {d}", .{ g.line, k[0], g.td, row.td });
        entities += g.count;
    }
    var zero: u64 = 0;
    for (parts.keys(), parts.values()) |k, row| {
        if (row.count == 0) {
            zero += 1;
        } else if (!got.contains(k)) try r.fail("parts row at {d}: emitted_part_count {d} in scope {d}, and the DXF holds no entity of the node in that scope", .{ k[0], row.count, k[1] });
    }
    try r.kv("source_parts_rows", "{d}\t{d}\t{d}", .{ parts.count(), zero, entities });
}

/// The off layer of the 3D form (a body, or the INSERT of a "(3D)" block) of hidden content, from
/// the off layer `want` of its plan form: src/writer2d.zig `LayerRule.target` puts it on
/// `<layer> (3D) (hidden)`, the `(hidden)` layer of the off layer `<layer> (3D)`.
fn archive3d(a: Allocator, want: []const u8) ![]const u8 {
    const hidden = " (hidden)";
    const suffix = " (3d) (hidden)";
    const stem = want[0 .. want.len - hidden.len];
    return std.mem.concat(a, u8, &.{ stem[0..@min(stem.len, 64 - suffix.len)], suffix });
}

/// True when the DXF layer `got` is `want`, or a name that src/writer2d.zig `LayerRule.add`
/// makes unique: 53 bytes of `want` and `_<n>`.
fn archiveNameMatch(got: []const u8, want: []const u8) bool {
    if (std.mem.eql(u8, got, want)) return true;
    const stem = want[0..@min(want.len, 53)];
    if (!std.mem.startsWith(u8, got, stem) or got.len < stem.len + 2 or got[stem.len] != '_') return false;
    for (got[stem.len + 1 ..]) |c| if (!std.ascii.isDigit(c)) return false;
    return true;
}

const MatchShown = struct { line: usize, type: []const u8, off: u64, scope: u64 };

/// The hidden cases of --match-vectorworks. Each case names the node that hides the content:
/// the outermost node of a hidden class below the scope, or the td31 of a hidden design layer.
/// `ref` is the rosetta pair whose Vectorworks DXF leaves that content out. A case without a
/// pair is open: no rosetta pair shows what Vectorworks writes for it.
const MatchCase = enum {
    object_2d,
    object_3d,
    instance,
    hybrid_3d,
    design_layer,
    symbol_2d,
    symbol_3d,
    hybrid_2d,
    group,
    plugin,
    sheet_layer,
    other,

    fn ref(c: MatchCase) ?[]const u8 {
        return switch (c) {
            .object_2d => "ix.planar.08a344dc9f96 dxf.top-plan",
            .object_3d => "ix.spatial.6a273393b8fa dxf.top-plan",
            .instance => "ix.mech.nested-reflected-elevated-hidden dxf.top-plan",
            .hybrid_3d => "ix.mech.hybrid-2d-3d-class-override dxf.top-plan",
            else => null,
        };
    }
};

fn matchCase(a: Allocator, sr: *const Source, kids: *const Kids, prod: *const std.AutoHashMapUnmanaged(u64, ?u64), kinds: *std.AutoHashMapUnmanaged(u64, BlockKind), off: u64, scope: u64) !struct { case: MatchCase, cause: u64 } {
    const st = sr.nodes.get(scope) orelse 0;
    if (st == 31 and Source.layerKind(sr.stream, scope) != .design_layer) return .{ .case = .sheet_layer, .cause = scope };
    if (st == 31 and scope + layer_hidden_at + 2 <= sr.stream.len and
        std.mem.readInt(i16, sr.stream[scope + layer_hidden_at ..][0..2], .little) == -1) return .{ .case = .design_layer, .cause = scope };
    var h = off;
    var x = off;
    while (x != scope) {
        if (sr.classHidden(x)) h = x;
        x = sr.parent.get(x) orelse break;
    }
    const ht = sr.nodes.get(h) orelse 0;
    const is3d = std.mem.indexOfScalar(i64, &outer_types, @intCast(ht)) != null;
    const case: MatchCase = if (st == 86 or ht == 86) .plugin else if (ht == 11) .group else if (st == 31) switch (ht) {
        15 => .instance,
        else => if (isDraw2d(ht)) .object_2d else if (is3d) .object_3d else .other,
    } else if (ht == 15) .other else blk: {
        const g = try kinds.getOrPut(a, scope);
        if (!g.found_existing) g.value_ptr.* = try blockKind(a, sr, kids, prod, scope);
        const hybrid = g.value_ptr.* == .hybrid;
        break :blk if (isDraw2d(ht)) (if (hybrid) .hybrid_2d else .symbol_2d) else if (is3d) (if (hybrid) .hybrid_3d else .symbol_3d) else .other;
    };
    return .{ .case = case, .cause = h };
}

/// --match-vectorworks: each `draws2d_types` node on a top-level design layer, directly or below td11
/// groups and td86 plug-ins, that `Source.expectHidden` leaves visible has a parts row, or a row
/// or diagnostic names it. A node below no plug-in needs a parts row in the layer scope, or in
/// the scope of the group on the layer that src/complete_export.zig `Complete.groupBlock` writes as a block.
/// src/complete_export.zig `Complete.emit` writes such a node when `PlanWriter` wrote nothing for it. A
/// node below a plug-in needs a parts row of any node in the scope of its nearest plug-in, or in
/// the scope of a group between the node and that plug-in. src/complete_export.zig `PlanWriter.tagBody`
/// gives the body of a group block that scope.
/// One test document holds 586 td17 nodes in plug-in blocks that both writers leave out.
/// `match_written` counts the nodes and the failures.
fn checkMatchWritten(r: *Report, sr: *const Source, parts: *const PartsRows, reported: *const std.AutoHashMapUnmanaged(u64, void)) !void {
    var nodes: u64 = 0;
    var missing: u64 = 0;
    var scopes: std.AutoHashMapUnmanaged(u64, void) = .empty;
    defer scopes.deinit(r.a);
    for (parts.keys()) |k| try scopes.put(r.a, k[1], {});
    var it = sr.nodes.iterator();
    next: while (it.next()) |e| {
        const off = e.key_ptr.*;
        const td = e.value_ptr.*;
        if (std.mem.indexOfScalar(u8, &draws2d_types, td) == null) continue;
        var x = sr.parent.get(off) orelse continue;
        var plugin: ?u64 = null;
        while (true) switch (sr.nodes.get(x) orelse 0) {
            11 => x = sr.parent.get(x) orelse continue :next,
            86 => {
                if (plugin == null) plugin = x;
                x = sr.parent.get(x) orelse continue :next;
            },
            else => break,
        };
        if ((sr.nodes.get(x) orelse 0) != 31 or Source.layerKind(sr.stream, x) != .design_layer) continue;
        // src/node_tree.zig `layerNested` skips a design layer inside a plug-in, a definition or a layer.
        if (sr.scopeOf(x) != null) continue;
        if (sr.expectHidden(off, x)) continue;
        nodes += 1;
        var group = false;
        var group_scope = false;
        var in_plugin = plugin != null;
        var g = sr.parent.get(off);
        while (g) |q| : (g = sr.parent.get(q)) {
            if (q == x) break;
            if (q == plugin) in_plugin = false;
            if (sr.nodes.get(q) != 11) continue;
            if (parts.contains(.{ off, q })) group = true;
            if (in_plugin and scopes.contains(q)) group_scope = true;
        }
        const written = if (plugin) |p| scopes.contains(p) or reported.contains(p) or group_scope else parts.contains(.{ off, x }) or group;
        if (written or reported.contains(off)) continue;
        missing += 1;
        if (missing <= 10) try r.fail("td{d} node {d} on design layer {d} is visible, and stderr holds no parts row, object row, graphic row or diagnostic for it", .{ td, off, x });
    }
    if (missing > 10) try r.fail("{d} more visible 2D nodes on design layers have no parts row, object row, graphic row or diagnostic", .{missing - 10});
    try r.kv("match_written", "{d}\t{d}", .{ nodes, missing });
}

/// --match-vectorworks: sort each node that `Source.expectHidden` hides into a `MatchCase` by
/// the node that hides it. An entity of a case with a reference pair fails, because that
/// Vectorworks DXF holds none. A case without a pair passes and fails nothing.
/// `match_hidden` gives per case the pair or `open`, the hiding nodes
/// and the entities in the DXF.
fn checkMatchHidden(a: Allocator, r: *Report, sr: *const Source, shown: []const MatchShown) !void {
    var kids = try childLists(a, sr);
    var prod: std.AutoHashMapUnmanaged(u64, ?u64) = .empty;
    for (sr.insts.items) |in| try prod.put(a, in.off, in.prod);
    var kinds: std.AutoHashMapUnmanaged(u64, BlockKind) = .empty;
    var causes: std.AutoHashMapUnmanaged(u64, MatchCase) = .empty;
    var it = sr.nodes.iterator();
    while (it.next()) |e| {
        const off = e.key_ptr.*;
        const scope = sr.scopeOf(off) orelse continue;
        if (!sr.expectHidden(off, scope)) continue;
        const m = try matchCase(a, sr, &kids, &prod, &kinds, off, scope);
        try causes.put(a, m.cause, m.case);
    }
    var nodes = [_]u64{0} ** @typeInfo(MatchCase).@"enum".fields.len;
    var ents = nodes;
    var cit = causes.valueIterator();
    while (cit.next()) |c| nodes[@intFromEnum(c.*)] += 1;
    for (shown) |s| {
        const m = try matchCase(a, sr, &kids, &prod, &kinds, s.off, s.scope);
        ents[@intFromEnum(m.case)] += 1;
        if (m.case.ref()) |ref| try r.fail("line {d}: {s} of node {d} is in the DXF, and node {d} hides it as case {s}, which the Vectorworks DXF of rosetta {s} leaves out", .{ s.line, s.type, s.off, m.cause, @tagName(m.case), ref });
    }
    for (nodes, ents, 0..) |n, en, i| {
        if (n == 0 and en == 0) continue;
        const c: MatchCase = @enumFromInt(i);
        if (c.ref()) |ref| {
            try r.kv("match_hidden", "{s}\t{s}\t{d}\t{d}", .{ @tagName(c), ref, n, en });
        } else try r.kv("match_hidden", "{s}\topen\t{d}\t{d}", .{ @tagName(c), n, en });
    }
}

/// The place of the UTF-16 name length in the td31 at `off`, as `Source.layerRawName` finds it.
fn layerNameAt(s: []const u8, off: u64) ?usize {
    const size: usize = std.mem.readInt(u32, s[off..][0..4], .little);
    const r = s[off .. off + size];
    for ([_]usize{ 674, 676, 658, 654 }) |q| {
        if (q + 8 > size) continue;
        const nl: usize = std.mem.readInt(u32, r[q..][0..4], .little);
        if (nl < 2 or nl > 128 or nl % 2 != 0 or q + 4 + nl + 4 > size) continue;
        var ok = true;
        var i: usize = 0;
        while (i < nl) : (i += 2) {
            const c = r[q + 4 + i];
            if (r[q + 5 + i] != 0 or c < 0x20 or c >= 0x7f) ok = false;
        }
        if (ok) return q;
    }
    return null;
}

/// Offset 360 (`src/vwx_container.zig` `layer_view_at`) is 314 bytes before the layer name at +674.
const layer_view_before_name = 314;

/// The layer view matrix (src/vwx_container.zig `LayerName.view`). A Top/Plan layer fails with an INSERT
/// of `<layer> (view)` or a UCS of its name. Each other design layer gives one `layer_view` row
/// with the mode. `applied` names a model-space INSERT of
/// block `<layer> (view)` whose axes are the rows of M. Any other axes fail. `open F1` names a
/// layer written in world coordinates. The Vectorworks frames experiment F1 decides which
/// layers each mode writes through the matrix.
fn checkLayerViews(a: Allocator, r: *Report, dx: *Dxf, sr: *const Source, match: bool) !void {
    const mode = if (match) "match" else "archive";
    const s = sr.stream;
    var it = sr.nodes.iterator();
    while (it.next()) |e| {
        if (e.value_ptr.* != 31) continue;
        const off = e.key_ptr.*;
        if (Source.layerKind(s, off) != .design_layer) continue;
        const q = layerNameAt(s, off) orelse continue;
        if (q < layer_view_before_name) continue;
        var v: [12]f64 = undefined;
        for (&v, 0..) |*x, i| x.* = @bitCast(std.mem.readInt(u64, s[off + q - layer_view_before_name + 8 * i ..][0..8], .little));
        var top = true;
        for (v, 0..) |x, i| {
            const want: f64 = if (i < 9 and i % 4 == 0) 1 else 0;
            if (@abs(x - want) > 1e-12) top = false;
        }
        const name = (try Source.layerRawName(a, s, off)) orelse continue;
        const t = std.mem.trim(u8, name, " \t");
        const block = try std.fmt.allocPrint(a, "{s} (view)", .{t});
        for (block) |*c| c.* = if (std.mem.indexOfScalar(u8, dxf_name_forbidden, c.*) != null) '_' else std.ascii.toLower(c.*);
        const ucs_name = block[0..t.len];
        var found: ?Edge = null;
        for (dx.blocks.items[Dxf.model].edges.items) |ed| {
            if (std.mem.eql(u8, ed.target, block)) found = ed;
        }
        if (top) {
            if (found) |ed| try r.fail("line {d}: INSERT {s}, and the view matrix of layer {s} is Top/Plan", .{ ed.line, block, name });
            if (dx.ucs.contains(ucs_name)) try r.fail("UCS {s} names layer {s}, and its view matrix is Top/Plan", .{ ucs_name, name });
            continue;
        }
        const ed = found orelse {
            if (dx.ucs.contains(ucs_name)) {
                try r.fail("UCS {s} names layer {s}, and model space has no INSERT of {s}", .{ ucs_name, name, block });
            } else try r.kv("layer_view", "{s}\t{s}\topen F1", .{ name, mode });
            continue;
        };
        var dev: f64 = 0;
        for (0..9) |i| dev = @max(dev, @abs(ed.lin[i] - v[i]));
        if (dev > 1e-9 + ed.err) {
            try r.fail("line {d}: INSERT {s} differs from the view matrix of layer {s} by {e}", .{ ed.line, block, name, dev });
            continue;
        }
        const axes = dx.ucs.get(ucs_name) orelse {
            try r.fail("layer {s} has its view INSERT and no UCS {s}", .{ name, ucs_name });
            continue;
        };
        var udev: f64 = 0;
        for (0..6) |i| udev = @max(udev, @abs(axes[i] - v[i]));
        if (udev > 1e-9) {
            try r.fail("UCS {s} axes differ from the view matrix of layer {s} by {e}", .{ ucs_name, name, udev });
        } else try r.kv("layer_view", "{s}\t{s}\tapplied", .{ name, mode });
    }
}

/// Join each `VWX_SOURCE` entity of `dx` to its node in `sr`.
/// - The node at the offset has the written type and census index.
/// - The scope is the nearest td31, td16 or td86 container of the node. Model space and a
///   layer view block `<layer> (view)` take a td31 scope. Any other block takes one td16 or
///   td86 scope. The INSERT of a layer view block names the td31 as node and scope. It is on
///   the off layer of the td31 when the td31 is hidden, and on a layer without the
///   ` (hidden)` suffix when it is not.
/// - The parts of one node in one container run from 0 in file order.
/// - An entity that `Source.expectHidden` hides is on an off layer `<layer> (hidden)` whose
///   LAYER record has a negative group 62. In model space and in a layer view block
///   `Source.archiveLayer` gives that layer from the td31 name and the node's class. In any
///   other block that layer is `0 (hidden)`. Each other
///   entity is on a layer without that suffix. No entity has group 60 = 1. With `match`, for
///   --match-vectorworks, `checkMatchHidden` takes the entities that `Source.expectHidden` hides.
///   `source_join_hidden` counts the entities on off layers, and
///   `source_join_archive_layer` counts them per layer.
/// - A td86 INSERT places the block of its own scope. A td15 INSERT places the block of the
///   td16 that src/complete_export.zig `Complete.target` finds through the reference list.
/// - The INSERT names the block that src/record_attrs.zig `blockName` gives the placed container.
///   `Source.blockBase` reads that name from the name table, or gives `VW_BLOCK_<hex>` of
///   `Source.blockAddr` for a container without a name. A collision name `blockMatch` passes.
///   `source_join_insert_names` counts the INSERTs with a `VW_BLOCK_<hex>` name and with any
///   other name. `source_join_insert_bases` counts the INSERTs of named containers, of
///   unnamed containers and with a collision name. Its last field counts the base names that
///   two INSERTed containers share. The collision number of such a block depends on the order
///   of `blockName` calls. A block with tagged entities binds to its container through their
///   scope. Two blocks of one base without tagged entities bind through their INSERTs alone.
///   That base is undecided, and `source_join_insert_swap_undecided` counts it.
/// - Each entity in model space or a block carries the xdata.
/// src/complete_export.zig `Complete.writeLayerView` names the block of a layer view `<layer> (view)`.
fn isLayerViewBlock(name: []const u8) bool {
    return std.mem.endsWith(u8, name, " (view)");
}

/// True when each entity in `list` is in a `PlanWriter` block.
fn inPlanBlocks(dx: *const Dxf, list: anytype) bool {
    for (list) |p| if (p.container == Dxf.model or !isPlanBlock(dx.blocks.items[p.container].name)) return false;
    return true;
}

/// A block of src/complete_export.zig `PlanWriter`. Its INSERTs bind through `PlanWriter`'s own block walk.
/// In match mode `planBlockName` numbers a repeated plug-in type after the ' (2D)', as a
/// Vectorworks reference names 'Slab (2D)-1'. src/record_attrs.zig `blockName` appends '_N' when
/// two definitions share a name.
fn isPlanBlock(name: []const u8) bool {
    const sep = std.mem.lastIndexOfAny(u8, name, "-_");
    const stem = if (sep) |d| for (name[d + 1 ..]) |c| {
        if (!std.ascii.isDigit(c)) break name;
    } else if (d + 1 < name.len) name[0..d] else name else name;
    return std.ascii.endsWithIgnoreCase(stem, " (2D)");
}

/// A block of src/complete_export.zig `PlanWriter.countGroup`: 'Group' or 'Group-N', as the references of
/// the rosetta wall cases and of building.roof.hip and building.roof.two_edges name it.
fn isGroupBlock(name: []const u8) bool {
    if (std.ascii.eqlIgnoreCase(name, "group")) return true;
    if (name.len < 7 or !std.ascii.startsWithIgnoreCase(name, "group-")) return false;
    for (name[6..]) |c| if (!std.ascii.isDigit(c)) return false;
    return true;
}

test "isPlanBlock: a plan block name may carry a '-N' or '_N' number after ' (2D)'" {
    try testing.expect(isPlanBlock("Slab (2D)"));
    try testing.expect(isPlanBlock("brxcustomtrusscross (2d)-12"));
    try testing.expect(isPlanBlock("Seat (2D)_1"));
    try testing.expect(!isPlanBlock("Seat (2D)_"));
    try testing.expect(!isPlanBlock("Seat (3D)_1"));
    try testing.expect(!isPlanBlock("Slab (2D)-"));
    try testing.expect(!isPlanBlock("Slab (2D)-x1"));
    try testing.expect(!isPlanBlock("Slab-1"));
}

fn checkSourceJoin(a: Allocator, r: *Report, dx: *Dxf, sr: *const Source, match: bool) !void {
    if (dx.prov.count() == 0) {
        if (match) try checkMatchHidden(a, r, sr, &.{});
        return;
    }
    var prod: std.AutoHashMapUnmanaged(u64, ?u64) = .empty;
    for (sr.insts.items) |in| try prod.put(a, in.off, in.prod);
    var block_scope: std.AutoHashMapUnmanaged(usize, u64) = .empty;
    const Ins = struct { line: usize, off: u64, td: u64, target: []const u8 };
    var inserts: ArrayList(Ins) = .empty;
    var entities: u64 = 0;
    var hidden: u64 = 0;
    var archive_layers: std.StringArrayHashMapUnmanaged(u64) = .empty;
    var shown: ArrayList(MatchShown) = .empty;
    var next_part: std.AutoHashMapUnmanaged(usize, u64) = .empty;
    var points: u64 = 0;
    var rboxes: u64 = 0;
    // src/complete_export.zig `Complete.tagged` numbers the parts of a node across its containers, in each
    // scope from 0 (`writeTagged`). A plug-in on a Top/Plan layer has entities in its block and
    // in its '(2D)' block. A nested plug-in of the default route can sit in two scopes: its 3D
    // INSERT in the plug-in that holds it, and its plan INSERT in that plug-in's Group block.
    var parts_seen: std.AutoHashMapUnmanaged([2]u64, void) = .empty;
    for (dx.prov.keys(), dx.prov.values()) |off, list| {
        next_part.clearRetainingCapacity();
        parts_seen.clearRetainingCapacity();
        for (list.items) |p| {
            entities += 1;
            const np = try next_part.getOrPut(a, p.container);
            if (!np.found_existing) np.value_ptr.* = p.part;
            if (p.part != np.value_ptr.*) try r.fail("line {d}: {s} of node {d} is part {d}, and the entities of the node before it in {s} make it part {d}", .{ p.line, p.type, off, p.part, dx.blocks.items[p.container].name, np.value_ptr.* });
            if (p.part >= list.items.len) try r.fail("line {d}: {s} of node {d} is part {d}, and the DXF holds {d} entities of the node", .{ p.line, p.type, off, p.part, list.items.len });
            if ((try parts_seen.getOrPut(a, .{ p.scope, p.part })).found_existing) try r.fail("line {d}: {s} of node {d} is part {d}, and an entity of the node before it in scope {d} has that part", .{ p.line, p.type, off, p.part, p.scope });
            np.value_ptr.* = p.part + 1;
            const t = sr.nodes.get(off) orelse {
                try r.fail("line {d}: {s} with VWX_SOURCE {d}, and the stream chain holds no node there", .{ p.line, p.type, off });
                continue;
            };
            if (t != p.td) try r.fail("line {d}: {s} with VWX_SOURCE {d} names td {d}, and the stream node is td {d}", .{ p.line, p.type, off, p.td, t });
            const ix = sr.index.get(off);
            if (ix == null or ix.? != p.index) try r.fail("line {d}: {s} with VWX_SOURCE {d} names census index {d}, and the node has index {?d}", .{ p.line, p.type, off, p.index, ix });
            if (t == 31 and off == p.scope and p.container == Dxf.model and p.target != null and isLayerViewBlock(p.target.?)) {
                const want = if (sr.expectHidden(off, off)) try sr.archiveLayer(a, off, off) else null;
                const ok = if (want) |w| archiveNameMatch(p.layer, w) else !std.mem.endsWith(u8, p.layer, " (hidden)");
                if (!ok) try r.fail("line {d}: INSERT {s} is on layer {s}, and src/writer2d.zig LayerRule gives td31 {d} layer {s}", .{ p.line, p.target.?, p.layer, off, want orelse "without the (hidden) suffix" });
                continue;
            }
            const want_scope = sr.scopeOf(off);
            if (!sr.scopeFits(off, p.scope)) {
                try r.fail("line {d}: {s} with VWX_SOURCE {d} names scope {d}, and the nearest td31, td16 or td86 container of the node is {?d}", .{ p.line, p.type, off, p.scope, want_scope });
                continue;
            }
            const st = sr.nodes.get(p.scope).?;
            // src/complete_export.zig `PlanWriter` writes a group on a Top/Plan layer as a 'Group' block, as
            // the rosetta wall and roof references name them. Their entities keep the td31 scope.
            const bname = dx.blocks.items[p.container].name;
            const on_layer = p.container == Dxf.model or (st == 31 and (isLayerViewBlock(bname) or isPlanBlock(bname) or isGroupBlock(bname)));
            if (on_layer) {
                if (st != 31) try r.fail("line {d}: {s} of node {d} is in model space, and its scope {d} is td {d}", .{ p.line, p.type, off, p.scope, st });
            } else {
                if (st != 16 and st != 86 and st != 11) try r.fail("line {d}: {s} of node {d} is in block {s}, and its scope {d} is td {d}", .{ p.line, p.type, off, dx.blocks.items[p.container].name, p.scope, st });
                const bs = try block_scope.getOrPut(a, p.container);
                if (!bs.found_existing) bs.value_ptr.* = p.scope else if (bs.value_ptr.* != p.scope)
                    try r.fail("line {d}: block {s} holds entities of scope {d} and of scope {d}", .{ p.line, dx.blocks.items[p.container].name, bs.value_ptr.*, p.scope });
            }
            const want_hidden = sr.expectHidden(off, p.scope);
            const archive = std.mem.endsWith(u8, p.layer, " (hidden)");
            if (archive) {
                hidden += 1;
                const al = try archive_layers.getOrPut(a, p.layer);
                if (!al.found_existing) al.value_ptr.* = 0;
                al.value_ptr.* += 1;
            }
            if (p.g60) try r.fail("line {d}: {s} of node {d} has group 60 1, and the complete route writes a hidden entity on an off layer", .{ p.line, p.type, off });
            if (want_hidden and match) {
                try shown.append(a, .{ .line = p.line, .type = p.type, .off = off, .scope = p.scope });
            } else if (want_hidden != archive) {
                try r.fail("line {d}: {s} of node {d} is on layer {s}, and the layer and class records of scope {d} give hidden {d}", .{ p.line, p.type, off, p.layer, p.scope, @intFromBool(want_hidden) });
            } else if (archive) {
                if (!dx.layers_off.contains(p.layer)) try r.fail("line {d}: {s} of node {d} is on off layer {s}, and its LAYER record has no negative group 62", .{ p.line, p.type, off, p.layer });
                if (on_layer) if (try sr.archiveLayer(a, off, p.scope)) |want| {
                    const three_d = isSolidType(p.type) or (p.target != null and std.ascii.endsWithIgnoreCase(p.target.?, " (3d)"));
                    // A 'Group' or plan block of hidden content holds its entities on `0 (hidden)`, as a
                    // visible one holds them on `0`.
                    const block0 = p.container != Dxf.model and (isGroupBlock(bname) or isPlanBlock(bname)) and std.mem.eql(u8, p.layer, "0 (hidden)");
                    if (!block0 and !archiveNameMatch(p.layer, want) and !(three_d and archiveNameMatch(p.layer, try archive3d(a, want)))) try r.fail("line {d}: {s} of node {d} is on layer {s}, and src/writer2d.zig LayerRule.archive gives the hidden node on td31 {d} layer {s}", .{ p.line, p.type, off, p.layer, p.scope, want });
                } else try r.fail("line {d}: {s} of node {d} is on layer {s}, and td31 {d} holds no readable layer name", .{ p.line, p.type, off, p.layer, p.scope });
                if (!on_layer and !std.mem.eql(u8, p.layer, "0 (hidden)")) try r.fail("line {d}: {s} of node {d} in block {s} is on layer {s}, and a hidden block entity goes on 0 (hidden)", .{ p.line, p.type, off, dx.blocks.items[p.container].name, p.layer });
            }
            if (p.target) |tg| try inserts.append(a, .{ .line = p.line, .off = off, .td = p.td, .target = tg });
            if (t == locus_td) try checkLocusPoint(r, dx, sr, off, p, &points);
            if (t == rbox_td) try checkRbox(r, dx, sr, off, p, &rboxes);
        }
    }
    // src/complete_export.zig `Complete.group` writes the INSERT of a group block with no xdata. A group
    // block that holds only such INSERTs has no scope. In one test document a group block
    // holds only the INSERT of another. `Complete.groupBody` keeps the empty block of a group
    // with an omitted row of a visible class. In one test document such a block holds no
    // entity, and its td11 holds td95 wires with no result.
    var group_blocks: std.AutoHashMapUnmanaged(usize, void) = .empty;
    var gs = block_scope.iterator();
    while (gs.next()) |e| if ((sr.nodes.get(e.value_ptr.*) orelse 0) == 11) try group_blocks.put(a, e.key_ptr.*, {});
    var grew = true;
    while (grew) {
        grew = false;
        var only: std.AutoHashMapUnmanaged(usize, bool) = .empty;
        for (dx.untagged.items) |u| {
            if (u.container == Dxf.model or block_scope.contains(u.container) or group_blocks.contains(u.container)) continue;
            const bi = if (u.target) |tg| dx.block_index.get(tg) else null;
            const g = try only.getOrPut(a, u.container);
            g.value_ptr.* = (!g.found_existing or g.value_ptr.*) and bi != null and group_blocks.contains(bi.?);
        }
        for (dx.untagged.items) |u| {
            if (!group_blocks.contains(u.container)) continue;
            const bi = (if (u.target) |tg| dx.block_index.get(tg) else null) orelse continue;
            if (dx.blocks.items[bi].flat[@intFromEnum(Cat.entities)] == 0 and !group_blocks.contains(bi)) try only.put(a, bi, true);
        }
        var it = only.iterator();
        while (it.next()) |e| if (e.value_ptr.*) {
            try group_blocks.put(a, e.key_ptr.*, {});
            grew = true;
        };
    }
    var group_inserts: u64 = 0;
    for (dx.untagged.items) |u| {
        const bi = if (u.target) |tg| dx.block_index.get(tg) else null;
        if (bi != null and group_blocks.contains(bi.?)) {
            group_inserts += 1;
            continue;
        }
        try r.fail("line {d}: {s} has no VWX_SOURCE xdata", .{ u.line, u.type });
    }
    try r.kv("dxf_untagged_entities", "{d}", .{dx.untagged.items.len});
    try r.kv("source_join_group_inserts", "{d}", .{group_inserts});
    if (match) try checkMatchHidden(a, r, sr, shown.items);
    var bound: u64 = 0;
    var empty: u64 = 0;
    // src/complete_export.zig `Complete.block_of` gives each definition or plug-in one block. A block
    // without tagged entities binds through the INSERTs that name it. A `PlanWriter` plan block
    // or group block is not that block: a 'Group' block of a group in a symbol definition holds
    // entities of the definition's scope, as the planters of one test document do.
    var scope_block: std.AutoHashMapUnmanaged(u64, usize) = .empty;
    var bit = block_scope.iterator();
    while (bit.next()) |e| {
        const name = dx.blocks.items[e.key_ptr.*].name;
        if (!isPlanBlock(name) and !isGroupBlock(name)) try scope_block.put(a, e.value_ptr.*, e.key_ptr.*);
    }
    var block_want: std.AutoHashMapUnmanaged(usize, u64) = .empty;
    var by_addr: u64 = 0;
    var by_name: u64 = 0;
    var named: u64 = 0;
    var suffixed: u64 = 0;
    var base_of: std.StringHashMapUnmanaged(u64) = .empty;
    var shared: std.StringHashMapUnmanaged(void) = .empty;
    var empty_base: std.StringHashMapUnmanaged(u64) = .empty;
    var swaps: std.StringHashMapUnmanaged(void) = .empty;
    // src/complete_export.zig `PlanWriter` names its blocks '<name> (2D)', and a group 'Group'. It binds
    // them through its own block walk, outside `Complete.block_of`.
    var plan_inserts: u64 = 0;
    for (inserts.items) |in| {
        if (isPlanBlock(in.target) or (in.td == 11 and isGroupBlock(in.target))) {
            plan_inserts += 1;
            continue;
        }
        const bi = dx.block_index.get(in.target) orelse continue;
        const want: u64 = switch (in.td) {
            86 => in.off,
            15 => (prod.get(in.off) orelse null) orelse {
                try r.fail("line {d}: INSERT of node {d} names block {s}, and the reference list resolves no definition for the node", .{ in.line, in.off, in.target });
                continue;
            },
            else => {
                try r.fail("line {d}: INSERT of node {d} names td {d}, and an INSERT comes from a td15 or a td86", .{ in.line, in.off, in.td });
                continue;
            },
        };
        if (vwBlockAddr(in.target) != null) by_addr += 1 else by_name += 1;
        const base = try sr.blockBase(a, want);
        if (base.named) named += 1;
        const bo = try base_of.getOrPut(a, base.name);
        if (!bo.found_existing) bo.value_ptr.* = want else if (bo.value_ptr.* != want) try shared.put(a, base.name, {});
        switch (blockMatch(in.target, base)) {
            .exact => {},
            .suffixed => suffixed += 1,
            .other => if (base.named)
                try r.fail("line {d}: INSERT of node {d} names block {s}, and src/record_attrs.zig blockName names the block of container {d} from name-table name {s}", .{ in.line, in.off, in.target, want, base.name })
            else if (match and in.td == 86 and vwBlockAddr(in.target) == null and dx.blocks.items[bi].flat[@intFromEnum(Cat.entities)] > 0) {
                // With --match-vectorworks, src/record_attrs.zig `pluginTypeName` names a plug-in with no
                // name-table name after a record format in the format table. check.zig reads no
                // format table, so it takes any block that exists and holds entities.
            } else
                try r.fail("line {d}: INSERT of node {d} names block {s}, and src/record_attrs.zig blockName names the block of container {d} VW_BLOCK_{X}", .{ in.line, in.off, in.target, want, sr.blockAddr(want) }),
        }
        const got = block_scope.get(bi);
        if (got != null and want != got.?) {
            try r.fail("line {d}: INSERT of node {d} places block {s} of scope {d}, and the node places {d}", .{ in.line, in.off, in.target, got.?, want });
            continue;
        }
        const sb = try scope_block.getOrPut(a, want);
        if (!sb.found_existing) sb.value_ptr.* = bi else if (sb.value_ptr.* != bi) {
            try r.fail("line {d}: INSERT of node {d} places definition {d} through block {s}, and block {s} holds that definition", .{ in.line, in.off, want, in.target, dx.blocks.items[sb.value_ptr.*].name });
            continue;
        }
        const bw = try block_want.getOrPut(a, bi);
        if (!bw.found_existing) bw.value_ptr.* = want else if (bw.value_ptr.* != want) {
            try r.fail("line {d}: INSERT of node {d} places definition {d} through block {s}, and another INSERT places definition {d} through it", .{ in.line, in.off, want, in.target, bw.value_ptr.* });
            continue;
        }
        if (got != null) {
            bound += 1;
            continue;
        }
        empty += 1;
        const eb = try empty_base.getOrPut(a, base.name);
        if (!eb.found_existing) {
            eb.value_ptr.* = want;
        } else if (eb.value_ptr.* != want and !swaps.contains(base.name)) {
            try swaps.put(a, base.name, {});
            try r.undecide("line {d}: the INSERT of node {d} names block {s}. Containers {d} and {d} share base name {s}, their blocks hold no tagged entities, and the collision number follows the order of src/record_attrs.zig blockName calls", .{ in.line, in.off, in.target, eb.value_ptr.*, want, base.name });
        }
    }
    try r.kv("source_join_entities", "{d}", .{entities});
    try r.kv("source_join_hidden", "{d}", .{hidden});
    for (archive_layers.keys(), archive_layers.values()) |k, v| try r.kv("source_join_archive_layer", "{s}\t{d}", .{ k, v });
    try r.kv("source_join_inserts", "{d}\t{d}", .{ bound, empty });
    try r.kv("source_join_insert_names", "{d}\t{d}", .{ by_addr, by_name });
    try r.kv("source_join_plan_inserts", "{d}", .{plan_inserts});
    try r.kv("source_join_insert_bases", "{d}\t{d}\t{d}\t{d}", .{ named, by_addr + by_name - named, suffixed, shared.count() });
    try r.kv("source_join_insert_swap_undecided", "{d}", .{swaps.count()});
    try r.kv("source_td9_points", "{d}", .{points});
    try r.kv("source_td13_splines", "{d}", .{rboxes});
}

/// Source self-consistency of the td13 entity `p` of node `off`. The exporter
/// `Complete.unsupportedNode` writes one closed SPLINE part 0 with flags 11, degree 2, the 21
/// `rboxKnots` and the 18 `rboxNet` points times the unit scale at z 0, without weights. Its
/// knot texts round trip. Its control point texts have 9 decimals. These checks bind the
/// export to the stream. They give no native agreement.
fn checkRbox(r: *Report, dx: *const Dxf, sr: *const Source, off: u64, p: Prov, rboxes: *u64) !void {
    const b = rboxRect(sr.stream, off) orelse return r.fail("line {d}: {s} of td13 {d}, and src/unsupported_nodes.zig refuses the record", .{ p.line, p.type, off });
    const e = dx.rbox.get(p.line) orelse return r.fail("line {d}: {s} of td13 {d}, and a td13 writes a SPLINE", .{ p.line, p.type, off });
    if (p.part != 0) try r.fail("line {d}: SPLINE of td13 {d} is part {d}, and a td13 writes one SPLINE", .{ p.line, off, p.part });
    if (e.flags != 11 or e.degree != 2 or e.nknots != 21 or e.knots.len != 21 or e.ncp != 18 or e.points.len != 54 or e.weights.len != 0)
        return r.fail("line {d}: SPLINE of td13 {d} has flags {d}, degree {d}, {d} knots for 72 = {d}, {d} control points for 73 = {d} and {d} weights, and a td13 writes 11, 2, 21 knots, 18 control points and no weights", .{ p.line, off, e.flags, e.degree, e.knots.len, e.nknots, @as(f64, @floatFromInt(e.points.len)) / 3, e.ncp, e.weights.len });
    const knots = rboxKnots();
    for (e.knots, knots, 0..) |got, want, i| {
        if (!(@abs(got - want) <= 1e-15)) try r.fail("line {d}: SPLINE of td13 {d} knot {d} is {d}, and the native knot spans give {d}", .{ p.line, off, i, got, want });
    }
    const k = (if (dx.insunits) |u| unitScale(u) else null) orelse return;
    rboxes.* += 1;
    for (rboxNet(b), 0..) |q, i| {
        for (0..3) |ax| {
            const got = e.points[3 * i + ax];
            const want = if (ax < 2) q[ax] * k else 0;
            if (!(@abs(got - want) <= 5e-10 + 4 * std.math.floatEps(f64) * @abs(want)))
                try r.fail("line {d}: SPLINE of td13 {d} control point {d} axis {d} is {d}, and the stream box gives {d} times {d}", .{ p.line, off, i, ax, got, if (ax < 2) q[ax] else 0, k });
        }
    }
}

/// The 40, 41, 10, 20 and 30 groups of a SPLINE whose `VWX_SOURCE` names a td13.
fn rboxRead(a: Allocator, obj: []const Pair, off: u64, container: usize) !SplineEnt {
    var knots: ArrayList(f64) = .empty;
    var weights: ArrayList(f64) = .empty;
    var points: ArrayList(f64) = .empty;
    for (obj[1..]) |p| {
        if (p.code == 1001) break;
        const f = std.fmt.parseFloat(f64, trim(p.val)) catch std.math.nan(f64);
        switch (p.code) {
            40 => try knots.append(a, f),
            41 => try weights.append(a, f),
            10, 20, 30 => try points.append(a, f),
            else => {},
        }
    }
    return .{ .off = off, .container = container, .line = obj[0].line, .flags = Dxf.findInt(obj, 70, -1), .degree = Dxf.findInt(obj, 71, -1), .nknots = Dxf.findInt(obj, 72, -1), .ncp = Dxf.findInt(obj, 73, -1), .knots = knots.items, .weights = weights.items, .points = points.items };
}

/// Source self-consistency of the td9 entity `p` of node `off`. The exporter
/// `Complete.unsupportedNode` writes one POINT part 0 at the stored point times the unit scale,
/// with 6 decimals. The stream axis order is unverified against the native application.
fn checkLocusPoint(r: *Report, dx: *const Dxf, sr: *const Source, off: u64, p: Prov, points: *u64) !void {
    const q = locusPoint(sr.stream, off) orelse return r.fail("line {d}: {s} of td9 {d}, and src/unsupported_nodes.zig refuses the record", .{ p.line, p.type, off });
    const at = p.at orelse return r.fail("line {d}: {s} of td9 {d}, and a td9 writes a POINT", .{ p.line, p.type, off });
    if (p.part != 0) try r.fail("line {d}: POINT of td9 {d} is part {d}, and a td9 writes one POINT", .{ p.line, off, p.part });
    const k = (if (dx.insunits) |u| unitScale(u) else null) orelse return;
    points.* += 1;
    for (at, q, 0..) |got, mm, i| {
        const want = mm * k;
        if (!(@abs(got - want) <= 5e-7 + 4 * std.math.floatEps(f64) * @abs(want)))
            try r.fail("line {d}: POINT of td9 {d} axis {d} is {d}, and the stream point {d} mm times {d} gives {d}", .{ p.line, off, i, got, mm, k, want });
    }
}

/// The names of the td55 name table `rec` by the u32 ref of each entry. The exporter
/// `readNameEntries` reads the same layout.
/// - The u32 at +88 declares one entry more than the table holds. Entries start at +92.
/// - An entry is a u32 ref, a u32 byte length and that many bytes of UTF-16LE.
/// - Two zero words are 8 bytes of padding.
/// - The walk stops at a zero, odd or over-512 length, or at the end of the record.
/// - A name ends at a zero character. A character outside 0x20 to 0x7e reads as `?`.
/// - An empty name has no entry. A later entry replaces an earlier entry with the same ref.
fn readNames(a: Allocator, rec: []const u8) !std.AutoHashMapUnmanaged(u32, []const u8) {
    var out: std.AutoHashMapUnmanaged(u32, []const u8) = .empty;
    if (rec.len < 104) return out;
    const declared = std.mem.readInt(u32, rec[88..92], .little);
    if (declared == 0) return out;
    var p: usize = 92;
    var n: u32 = 0;
    while (p + 8 <= rec.len and n < declared - 1) {
        const ref = std.mem.readInt(u32, rec[p..][0..4], .little);
        const len = std.mem.readInt(u32, rec[p + 4 ..][0..4], .little);
        if (ref == 0 and len == 0) {
            p += 8;
            continue;
        }
        if (len == 0 or len % 2 != 0 or len > 512 or p + 8 + len > rec.len) break;
        var name: ArrayList(u8) = .empty;
        var q: usize = 0;
        while (q < len) : (q += 2) {
            const ch = std.mem.readInt(u16, rec[p + 8 + q ..][0..2], .little);
            if (ch == 0) break;
            try name.append(a, if (ch < 0x20 or ch > 0x7e) '?' else @intCast(ch));
        }
        if (name.items.len > 0) try out.put(a, ref, name.items);
        n += 1;
        p += 8 + len;
    }
    return out;
}

/// The characters that src/writer2d.zig `dxfName` writes as `_`.
const dxf_name_forbidden = "<>/\\\":;?*|=`,";

const BlockBase = struct { name: []const u8, named: bool };

/// The stem of a lowercased block name '<stem> (3d)' or '<stem> (3d)-N', the names
/// src/record_attrs.zig `threeDName` gives the 3D block of an object that draws 2D and 3D, in both
/// modes; else null. `threeDName` keeps the
/// trailing spaces of a name before ' (3D)', as in a symbol named 'Fridge   (3D)', and
/// `blockName` drops them, so the stem drops them too.
fn threeDStem(name: []const u8) ?[]const u8 {
    if (std.mem.endsWith(u8, name, " (3d)")) return std.mem.trimEnd(u8, name[0 .. name.len - 5], " ");
    const at = std.mem.lastIndexOf(u8, name, " (3d)-") orelse return null;
    const num = name[at + 6 ..];
    if (num.len == 0 or num[0] == '0') return null;
    for (num) |c| if (!std.ascii.isDigit(c)) return null;
    return std.mem.trimEnd(u8, name[0..at], " ");
}

/// How the lowercased block name `name` matches `base`. src/record_attrs.zig `blockName` gives a
/// colliding block the first 96 bytes of the base, `_` and a decimal number from 1. An unnamed
/// container has base "" in `blockName`, so its collision name is `_` and the number.
fn blockMatch(name: []const u8, base: BlockBase) enum { exact, suffixed, other } {
    if (std.mem.eql(u8, name, base.name)) return .exact;
    if (threeDStem(name)) |st| return if (blockMatch(st, base) == .other) .other else .suffixed;
    const stem = if (base.named) base.name[0..@min(base.name.len, 96)] else "";
    if (name.len < stem.len + 2 or !std.mem.startsWith(u8, name, stem) or name[stem.len] != '_') return .other;
    const num = name[stem.len + 1 ..];
    if (num[0] == '0' or num.len > 10) return .other;
    for (num) |c| if (!std.ascii.isDigit(c)) return .other;
    return .suffixed;
}

/// The hex value of a lowercased block name `vw_block_<hex>`, or null for another name.
fn vwBlockAddr(name: []const u8) ?u64 {
    const head = "vw_block_";
    if (!std.mem.startsWith(u8, name, head) or name.len == head.len) return null;
    for (name[head.len..]) |c| if (!std.ascii.isHex(c)) return null;
    return std.fmt.parseInt(u64, name[head.len..], 16) catch null;
}

/// The td of a dimension header, `dimHeaderNode`.
const dimension_td = 63;

/// The 2D node types of src/complete_export.zig `Complete.draws2d`. The walk writes these or reports them
/// as a graphic row.
fn isDraw2d(td: u64) bool {
    return switch (td) {
        2, 3, 4, 5, 6, 8, 10, 13, 14, 17, 21, 22 => true,
        else => false,
    };
}

/// A td11 whose low nibble at +0x2f is 2, as src/complete_export.zig `componentGroup`.
fn componentGroup(s: []const u8, off: u64) bool {
    return off + 0x30 <= s.len and s[off + 0x2f] & 0xf == 2;
}

/// Each td63 on a walked design layer, below td11 groups alone, needs a written entity, a row or
/// a diagnostic in its subtree. Otherwise it needs its own graphic row. A td63 with written
/// entities below it has no graphic row. src/complete_export.zig `Complete.emptyDimension` writes that
/// row. A walked layer is a td31 scope of a VWX_SOURCE entity.
///
/// The same rule holds in a td16 or td86 block whose walk writes 2D. A block entity of a 2D
/// node type in that scope shows that walk. src/complete_export.zig `Complete.walk` counts the 2D of a
/// block that draws 2D and 3D as alternate_2d, and writes no td63 row there. The 2D below a
/// component group directly in a td16 is alternate_2d too. A td63 in a block scope without a
/// written 2D entity takes the `blockKind` of its scope.
/// - `no2d`: the td63 needs its graphic row, as in a block that writes 2D.
/// - `hybrid`: src/complete_export.zig `Complete.walk` runs with `hybrid` set and writes no td63 row. A
///   graphic row on the td63 fails.
/// - `undecided`: the td63 counts as undecided in `source_dimensions_blocks`.
/// `source_dimensions_block_kinds` counts the three kinds. These rules check the export
/// against the stream. They give no native agreement.
fn checkDimensions(a: Allocator, r: *Report, dx: *Dxf, sr: *const Source, reported: *const std.AutoHashMapUnmanaged(u64, void), dim_rows: *const std.AutoArrayHashMapUnmanaged(u64, void)) !void {
    if (dx.prov.count() == 0) return;
    var walked: std.AutoHashMapUnmanaged(u64, void) = .empty;
    // The td16 and td86 scopes of block entities, with true when one of them is a 2D node.
    var blocks2d: std.AutoHashMapUnmanaged(u64, bool) = .empty;
    // The containers of written entities, and those of reported nodes.
    var written: std.AutoHashMapUnmanaged(u64, void) = .empty;
    var told: std.AutoHashMapUnmanaged(u64, void) = .empty;
    for (dx.prov.keys(), dx.prov.values()) |off, list| {
        for (list.items) |p| if (p.container == Dxf.model) try walked.put(a, p.scope, {}) else {
            const g = try blocks2d.getOrPut(a, p.scope);
            if (!g.found_existing) g.value_ptr.* = false;
            if (isDraw2d(p.td)) g.value_ptr.* = true;
        };
        var x = off;
        while (sr.parent.get(x)) |up| : (x = up) if ((try written.getOrPut(a, up)).found_existing) break;
    }
    var rit = reported.keyIterator();
    while (rit.next()) |k| {
        var x = k.*;
        while (sr.parent.get(x)) |up| : (x = up) if ((try told.getOrPut(a, up)).found_existing) break;
    }
    var empty: u64 = 0;
    var drawn: u64 = 0;
    var in_blocks: u64 = 0;
    var alternate: u64 = 0;
    var undecided: u64 = 0;
    var no2d: u64 = 0;
    var hybrid: u64 = 0;
    var kids: ?Kids = null;
    var prod: std.AutoHashMapUnmanaged(u64, ?u64) = .empty;
    for (sr.insts.items) |in| try prod.put(a, in.off, in.prod);
    var nit = sr.nodes.iterator();
    while (nit.next()) |e| {
        if (e.value_ptr.* != dimension_td) continue;
        const off = e.key_ptr.*;
        const has_row = dim_rows.contains(off);
        if (written.contains(off)) {
            drawn += 1;
            if (has_row) try r.fail("graphic row at {d}: td63 with written entities below it, and the row names a td63 that draws nothing", .{off});
            continue;
        }
        const scope = sr.scopeOf(off) orelse continue;
        const st = sr.nodes.get(scope) orelse continue;
        if (st == 31 and !walked.contains(scope)) continue;
        if (st != 31 and blocks2d.get(scope) == null) continue;
        var below = off;
        var x = sr.parent.get(off) orelse continue;
        while (x != scope and (sr.nodes.get(x) orelse 0) == 11) {
            below = x;
            x = sr.parent.get(x) orelse break;
        }
        if (x != scope) continue;
        if (st == 16 and below != off and componentGroup(sr.stream, below)) {
            alternate += 1;
            continue;
        }
        if (st != 31 and !blocks2d.get(scope).?) {
            if (kids == null) kids = try childLists(a, sr);
            switch (try blockKind(a, sr, &kids.?, &prod, scope)) {
                .no2d => no2d += 1,
                .hybrid => {
                    hybrid += 1;
                    if (has_row) try r.fail("graphic row at {d}: td63 in block scope {d}, whose source draws 2D and 3D, and src/complete_export.zig Complete.walk writes no td63 row in that block", .{ off, scope });
                    continue;
                },
                .undecided => {
                    undecided += 1;
                    continue;
                },
            }
        }
        if (st != 31) in_blocks += 1;
        empty += 1;
        if (!has_row and !told.contains(off)) try r.fail("td63 at {d} on {s} {d}: no entity, row or diagnostic below it, and no graphic row names it", .{ off, if (st == 31) "layer" else "block scope", scope });
    }
    try r.kv("source_dimensions", "{d}\t{d}\t{d}", .{ drawn, empty, dim_rows.count() });
    try r.kv("source_dimensions_blocks", "{d}\t{d}\t{d}", .{ in_blocks, alternate, undecided });
    try r.kv("source_dimensions_block_kinds", "{d}\t{d}\t{d}", .{ no2d, hybrid, undecided });
}

/// The child offsets of each container in `Source.parent`.
const Kids = std.AutoHashMapUnmanaged(u64, ArrayList(u64));

fn childLists(a: Allocator, sr: *const Source) !Kids {
    var kids: Kids = .empty;
    var it = sr.parent.iterator();
    while (it.next()) |e| {
        const g = try kids.getOrPut(a, e.value_ptr.*);
        if (!g.found_existing) g.value_ptr.* = .empty;
        try g.value_ptr.append(a, e.key_ptr.*);
    }
    return kids;
}

/// The `hybrid` flag that src/complete_export.zig `Complete.walk` takes for block scope `scope`, from the
/// source. The flag is `Complete.kindOf(root) == 3`.
/// - `hybrid`: a 2D node type and a census3d node type sit in the scope, below td11 groups
///   alone that are not component groups. src/complete_export.zig `treeClassify` sets both container
///   kind bits from these nodes.
/// - `no2d`: the scope holds no 2D node type at any depth. Every td15 at any depth resolves
///   through `Source.insts` to a definition that meets the same condition. Kind bit 1 then
///   stays clear in `treeClassify` and in `Complete.classifyDraws`, so the flag is clear.
/// - `undecided`: any other scope. A td15 that resolves no definition makes the scope
///   undecided.
const BlockKind = enum { no2d, hybrid, undecided };

fn blockKind(a: Allocator, sr: *const Source, kids: *const Kids, prod: *const std.AutoHashMapUnmanaged(u64, ?u64), scope: u64) !BlockKind {
    var own: u2 = 0;
    var stack: ArrayList(u64) = .empty;
    try stack.append(a, scope);
    while (stack.pop()) |c| {
        const list = kids.get(c) orelse continue;
        for (list.items) |k| {
            const td = sr.nodes.get(k) orelse continue;
            if (td == 11 and !componentGroup(sr.stream, k)) {
                try stack.append(a, k);
            } else if (isDraw2d(td)) {
                own |= 1;
            } else if (std.mem.indexOfScalar(i64, &outer_types, td) != null) own |= 2;
        }
    }
    if (own == 3) return .hybrid;
    var seen: std.AutoHashMapUnmanaged(u64, void) = .empty;
    try seen.put(a, scope, {});
    stack.clearRetainingCapacity();
    try stack.append(a, scope);
    while (stack.pop()) |c| {
        const list = kids.get(c) orelse continue;
        for (list.items) |k| {
            const td = sr.nodes.get(k) orelse continue;
            if (isDraw2d(td)) return .undecided;
            if (td == 15) {
                const d = (prod.get(k) orelse null) orelse return .undecided;
                if (!(try seen.getOrPut(a, d)).found_existing) try stack.append(a, d);
            }
            try stack.append(a, k);
        }
    }
    return .no2d;
}

pub fn checkDiagnostics(a: Allocator, r: *Report, text: []const u8, census: ?*Census, dxf: ?*Dxf, opt: DiagOptions) !void {
    var lines = std.mem.splitScalar(u8, text, '\n');
    var rows: u64 = 0;
    var summaries: u64 = 0;
    var after_summary: u64 = 0;
    var n_fallback: u64 = 0;
    var n_omitted: u64 = 0;
    var n_fallback_3d: u64 = 0;
    var n_omitted_3d: u64 = 0;
    var n_other_rows: u64 = 0;
    var n_unreached_3d: u64 = 0;
    var n_unreached_rows: u64 = 0;
    var unreached_by_td: std.AutoHashMapUnmanaged(i64, u64) = .empty;
    var unreached_causes_n: std.StringArrayHashMapUnmanaged(u64) = .empty;
    var n_graphic: u64 = 0;
    var n_diag: u64 = 0;
    var diag_by_code: [diag_codes.len]u64 = @splat(0);
    var n_hidden: u64 = 0;
    var summary: ?std.json.ObjectMap = null;
    var seen: std.AutoHashMapUnmanaged(u64, void) = .empty;
    var reasons: std.StringArrayHashMapUnmanaged(u64) = .empty;
    var reprs: std.StringArrayHashMapUnmanaged(u64) = .empty;
    var prov_rows: u64 = 0;
    var hidden_bound: u64 = 0;
    // The empty_target rows by target offset, and the unsupported_graphic and declined_2d rows.
    var empty_targets: std.AutoArrayHashMapUnmanaged(u64, EmptyTarget) = .empty;
    var ug_by_td: [256]u64 = @splat(0);
    var ug_seen: std.AutoHashMapUnmanaged(u64, void) = .empty;
    var n_declined_text: u64 = 0;
    // Status of each object row by offset, and the B-surface notes and diagnostics by owner.
    var row_status: std.AutoHashMapUnmanaged(u64, []const u8) = .empty;
    var notes: std.AutoArrayHashMapUnmanaged(u64, SurfaceNote) = .empty;
    var surf_diags: std.AutoArrayHashMapUnmanaged(u64, OwnerDiags) = .empty;
    var class_diags: std.AutoHashMapUnmanaged(u64, void) = .empty;
    var mesh_diags: std.AutoArrayHashMapUnmanaged(u64, struct { detail: []const u8, b: ?MeshBudget }) = .empty;
    var mesh_rows: std.AutoArrayHashMapUnmanaged(u64, struct { status: []const u8, reason: ?[]const u8, detail: ?[]const u8 }) = .empty;
    // The td111 and td113 object rows, and the mesh_budget diagnostics of td111 and td113 nodes.
    var nurbs_rows: std.AutoArrayHashMapUnmanaged(u64, NurbsRow) = .empty;
    var nurbs_diags: std.AutoArrayHashMapUnmanaged(u64, []const u8) = .empty;
    var meshed_faces: u64 = 0;
    var note_points: u64 = 0;
    var surface_rows: u64 = 0;
    var surface_world: NurbsTotals = .{};
    // Unreached alternate_2d rows whose census owner has routes. Each is outside census no_route.
    var n_unreached_alt_routed: u64 = 0;
    // Unreached hidden_layer and hidden_class rows whose census owner has routes.
    // --match-vectorworks and --omit-hidden-classes leave those objects out.
    var n_unreached_hidden_routed: u64 = 0;
    // The failed-placement diagnostics on td15 and td86 nodes, the unreached rows that name a
    // failed cause in a definition, and those of them with census routes.
    var failed_diags: ArrayList(FailedDiag) = .empty;
    var failed_rows: ArrayList(FailedRow) = .empty;
    var n_unreached_failed_routed: u64 = 0;
    // The offsets that a row or a diagnostic names, and the td63 graphic rows.
    var reported: std.AutoHashMapUnmanaged(u64, void) = .empty;
    var dim_rows: std.AutoArrayHashMapUnmanaged(u64, void) = .empty;
    // The parts rows by source offset and scope offset.
    var parts: PartsRows = .empty;
    const src = opt.source;
    while (lines.next()) |raw| {
        const l = std.mem.trimEnd(u8, raw, "\r");
        if (l.len == 0 or l[0] != '{') continue;
        if (!std.mem.startsWith(u8, l, "{\"schema\":\"vwx-export/1\"")) {
            try r.fail("stderr: a JSON line does not start with the vwx-export/1 schema: {s}", .{l[0..@min(l.len, 80)]});
            continue;
        }
        const v = std.json.parseFromSliceLeaky(std.json.Value, a, l, .{}) catch {
            try r.fail("stderr: a vwx-export/1 line is not valid JSON: {s}", .{l[0..@min(l.len, 80)]});
            continue;
        };
        if (v != .object) continue;
        const o = v.object;
        if (summaries > 0) after_summary += 1;
        const kind = str(o, "kind") orelse "";
        if (std.mem.eql(u8, kind, "summary")) {
            summaries += 1;
            summary = o;
            continue;
        }
        if (std.mem.eql(u8, kind, "diagnostic")) {
            n_diag += 1;
            const dcode = str(o, "code") orelse "";
            const ci = codeIndex(dcode);
            if (ci) |i| diag_by_code[i] += 1 else try r.fail("diagnostic {d}: code '{s}' is not a vwx-export/1 diagnostic code", .{ n_diag, dcode });
            const doff = uint(o, "source_offset");
            const dtd = int(o, "node_type");
            if (doff == null or dtd == null) {
                try r.fail("diagnostic {d} ({s}): source_offset or node_type is not an integer", .{ n_diag, dcode });
            } else if (oneOf(dcode, &document_codes)) {
                if (doff.? != 0 or dtd.? != 0) try r.fail("diagnostic {s} at {d}: a document diagnostic names a source node", .{ dcode, doff.? });
            } else {
                if (doff.? == 0) try r.fail("diagnostic {s}: source_offset 0 names no source node", .{dcode});
                if (census) |c| if (c.stream_bytes > 0 and doff.? >= c.stream_bytes) try r.fail("diagnostic {s} at {d}: source_offset is past the {d}-byte stream", .{ dcode, doff.?, c.stream_bytes });
                if (src) |sr| if (doff.? != 0) {
                    if (sr.nodes.get(doff.?)) |t| {
                        if (t != dtd.?) try r.fail("diagnostic {s} at {d}: node_type {d}, and the stream node holds td {d}", .{ dcode, doff.?, dtd.?, t });
                    } else try r.fail("diagnostic {s} at {d}: the stream chain holds no node at this offset", .{ dcode, doff.? });
                };
            }
            const off0 = doff orelse 0;
            if (off0 != 0) try reported.put(a, off0, {});
            if (failedCode(dcode)) |fc| if (doff != null and dtd != null and (dtd.? == 15 or dtd.? == 86))
                try failed_diags.append(a, .{ .off = doff.?, .td = dtd.?, .code = fc });
            const dr = o.get("reason") orelse std.json.Value{ .string = "" };
            const dreason: ?[]const u8 = if (dr == .string) dr.string else null;
            const dd = str(o, "detail");
            if (dd == null or dd.?.len == 0) try r.fail("diagnostic {s} at {d}: no detail names the cause", .{ dcode, off0 });
            const detail = dd orelse "";
            const is = struct {
                fn eq(x: []const u8, y: []const u8) bool {
                    return std.mem.eql(u8, x, y);
                }
            };
            if (is.eq(dcode, "b_surface_mesh_budget")) {
                // Core f0de4ff3 writes reason null. A point budget is a mesher limit, and missing_dxf_mapping fails.
                if (dr != .null) try r.fail("diagnostic b_surface_mesh_budget at {d}: reason '{s}', and the budget row writes reason null", .{ off0, dreason orelse "?" });
            } else if (is.eq(dcode, "mesh_budget")) {
                // The diagnostic writes reason null. The object row carries resource_limit.
                if (dr != .null) try r.fail("diagnostic mesh_budget at {d}: reason '{s}', and the mesh budget row writes reason null", .{ off0, dreason orelse "?" });
            } else if (is.eq(dcode, "b_surface_refused")) {
                if (dreason == null or !oneOf(dreason.?, &refused_reasons)) try r.fail("diagnostic b_surface_refused at {d}: reason '{s}' is not missing_decoder or missing_topology", .{ off0, dreason orelse "null" });
            } else if (dr != .null and !(dreason != null and oneOf(dreason.?, &omit_reasons))) {
                try r.fail("diagnostic {s} at {d}: reason is not null or a missing-source reason", .{ dcode, off0 });
            }
            if (is.eq(dcode, "view_visibility_undecoded")) {
                if (dr != .null) try r.fail("diagnostic view_visibility_undecoded: reason is set", .{});
                if (std.mem.indexOf(u8, detail, "saved view") == null or std.mem.indexOf(u8, detail, "viewport") == null)
                    try r.fail("diagnostic view_visibility_undecoded: the detail does not name saved views and viewport overrides", .{});
            } else if (is.eq(dcode, "class_visibility_unknown")) {
                if (dtd != null and dtd.? != class_td) try r.fail("diagnostic class_visibility_unknown at {d}: node_type {d} is not the td94 class record", .{ off0, dtd.? });
                if (dr != .null) try r.fail("diagnostic class_visibility_unknown at {d}: reason is set", .{off0});
                var named = std.mem.indexOf(u8, detail, "+182 holds 2, gray") != null;
                for (class_reasons) |cr| if (std.mem.indexOf(u8, detail, cr) != null) {
                    named = true;
                };
                if (!std.mem.startsWith(u8, detail, "class ") or !named)
                    try r.fail("diagnostic class_visibility_unknown at {d}: the detail names no class with a class_visibility.reason code or the gray value", .{off0});
                try class_diags.put(a, off0, {});
                if (src) |sr| if (sr.classes.get(off0)) |cn| {
                    if (classDecoded(cn)) try r.fail("diagnostic class_visibility_unknown at {d}: the 188-byte td94 record holds {d} at +182, which is a decoded state", .{ off0, cn.raw.? });
                    if (std.mem.indexOf(u8, detail, "+182 holds ")) |hi| {
                        var t = detail[hi + "+182 holds ".len ..];
                        const neg = take(&t, "-");
                        if (takeInt(&t)) |hv| {
                            const want: i64 = if (neg) -@as(i64, @intCast(hv)) else @intCast(hv);
                            if (cn.raw == null or cn.raw.? != want) try r.fail("diagnostic class_visibility_unknown at {d}: the detail names +182 = {d}, and the stream holds {?d}", .{ off0, want, cn.raw });
                        }
                    }
                };
            } else if (is.eq(dcode, "layer_visibility_unknown")) {
                if (dtd != null and dtd.? != 31) try r.fail("diagnostic layer_visibility_unknown at {d}: node_type {d} is not the td31 layer record", .{ off0, dtd.? });
                if (dr != .null) try r.fail("diagnostic layer_visibility_unknown at {d}: reason is set", .{off0});
                if (!std.mem.startsWith(u8, detail, "layer ") or std.mem.indexOf(u8, detail, "+268 holds ") == null or std.mem.indexOf(u8, detail, "; treated as visible") == null)
                    try r.fail("diagnostic layer_visibility_unknown at {d}: the detail does not name the layer, its +268 value, and that it is treated as visible", .{off0});
            } else if (is.eq(dcode, "mesh_budget") and dtd != null and (dtd.? == nc.curve_td or dtd.? == nc.surface_td)) {
                // src/complete_export.zig `Complete.nurbsRefuse` and `Complete.trimRow` write the row detail.
                if (try nurbsBudgetWhy(a, dtd.?, detail, if (src) |sr| sr.stream else null, off0)) |why| try r.fail("diagnostic mesh_budget at {d}: td{d} detail '{s}': {s}", .{ off0, dtd.?, detail[0..@min(detail.len, 80)], why });
                const g = try nurbs_diags.getOrPut(a, off0);
                if (g.found_existing) try r.fail("diagnostic mesh_budget at {d}: a second mesh_budget row names this node", .{off0});
                g.value_ptr.* = detail;
            } else if (is.eq(dcode, "mesh_budget")) {
                if (dtd != null and dtd.? != mesh_td) try r.fail("diagnostic mesh_budget at {d}: node_type {d} is not a td40 mesh", .{ off0, dtd.? });
                const b = meshBudget(detail);
                if (b == null) try r.fail("diagnostic mesh_budget at {d}: the detail is not 'td40 CODE: mesh.Limits holds ...' or 'td40 document_budget: ...'", .{off0});
                if (b) |x| if (x.entries > 0 and x.entries <= x.left) try r.fail("diagnostic mesh_budget at {d}: the mesh holds {d} entries, and {d} are left", .{ off0, x.entries, x.left });
                if (b) |x| if (x.left > mesh_document_entries) try r.fail("diagnostic mesh_budget at {d}: {d} entries are left of the 8388608 in mesh_document_entries", .{ off0, x.left });
                const g = try mesh_diags.getOrPut(a, off0);
                if (g.found_existing) try r.fail("diagnostic mesh_budget at {d}: a second mesh_budget row names this mesh", .{off0});
                g.value_ptr.* = .{ .detail = detail, .b = b };
            } else if (is.eq(dcode, "missing_ref")) {
                if (dtd != null and dtd.? != 15) try r.fail("diagnostic missing_ref at {d}: node_type {d} is not a td15 instance", .{ off0, dtd.? });
                if (!is.eq(detail, "name_only") and !is.eq(detail, "unresolved")) try r.fail("diagnostic missing_ref at {d}: detail '{s}' is not name_only or unresolved", .{ off0, detail });
                if (src) |sr| {
                    const in = for (sr.insts.items) |x| {
                        if (x.off == off0) break x;
                    } else null;
                    if (in) |x| {
                        const want: []const u8 = if (x.prod != null) "a target" else if (x.by_name) "name_only" else "unresolved";
                        if (!is.eq(detail, want)) try r.fail("diagnostic missing_ref at {d}: detail '{s}', and the stream gives the td15 {s}", .{ off0, detail, want });
                    } else try r.fail("diagnostic missing_ref at {d}: the stream holds no td15 here", .{off0});
                }
            } else if (is.eq(dcode, "empty_target")) {
                // Review fa128d77 B2: core 6c621562 wrote no row for an instance or plug-in whose target draws nothing.
                if (dtd != null and dtd.? != 15 and dtd.? != 86) try r.fail("diagnostic empty_target at {d}: node_type {d} is not a td15 instance or a td86 plug-in", .{ off0, dtd.? });
                if (emptyTarget(detail)) |e| {
                    const want_reason: ?[]const u8 = if (is.eq(e.class, "unsupported_graphic")) "missing_dxf_mapping" else null;
                    if ((want_reason == null) != (dreason == null) or (want_reason != null and !is.eq(want_reason.?, dreason.?)))
                        try r.fail("diagnostic empty_target at {d}: class {s} with reason '{s}', and the class takes reason '{s}'", .{ off0, e.class, dreason orelse "null", want_reason orelse "null" });
                    if (dtd != null and dtd.? == 86 and e.off != off0) try r.fail("diagnostic empty_target at {d}: a td86 plug-in names target {d}, and a plug-in is its own target", .{ off0, e.off });
                    const want_td: u64 = if (dtd != null and dtd.? == 86) 86 else 16;
                    if (e.td != want_td) try r.fail("diagnostic empty_target at {d}: target td {d}, and a td{?d} places a td{d}", .{ off0, e.td, dtd, want_td });
                    if (src) |sr| {
                        if (sr.nodes.get(e.off)) |t| {
                            if (t != e.td) try r.fail("diagnostic empty_target at {d}: target {d} td{d}, and the stream node holds td {d}", .{ off0, e.off, e.td, t });
                        } else try r.fail("diagnostic empty_target at {d}: the stream chain holds no node at target {d}", .{ off0, e.off });
                        // Source self-consistency. src/complete_export.zig `Complete.unsupportedNode` writes a
                        // POINT for a decoded td9, so its target draws.
                        if (sr.point_holder.get(e.off)) |pt| try r.fail("diagnostic empty_target at {d}: target {d} holds the td9 at {d}, which decodes to a point below td11 groups alone", .{ off0, e.off, pt });
                    }
                    // Review 796c4ec4 R2: core f55a5a6e called a td24 in a component group a graphic
                    // without a DXF writer.
                    if (is.eq(e.class, "unsupported_graphic")) for (e.counts, 0..) |n, t| if (n > 0 and isOuterType(@intCast(t)))
                        try r.fail("diagnostic empty_target at {d}: class unsupported_graphic counts {d} td{d} nodes, and td {d} is an outer 3D type", .{ off0, n, t, t });
                    if (census) |c| {
                        // The owners of an alternate_only target hold component group or hybrid routes.
                        const alt_only = is.eq(e.class, "alternate_only");
                        var it = c.owners.iterator();
                        while (it.next()) |ce| {
                            const ow = ce.value_ptr.*;
                            if (ow.place_off == null or ow.place_off.? != e.off or ow.instances == null) continue;
                            const routes = if (alt_only) ow.instances.? -| ow.alt_routes else ow.instances.?;
                            if (routes == 0) continue;
                            try r.fail("diagnostic empty_target at {d}: target {d} draws nothing, and census owner {d} td {d} in it has {d} routes", .{ off0, e.off, ce.key_ptr.*, ow.td, routes });
                            break;
                        }
                    }
                    const g = try empty_targets.getOrPut(a, e.off);
                    if (g.found_existing) {
                        if (!std.mem.eql(u8, g.value_ptr.class, e.class) or !std.mem.eql(u64, &g.value_ptr.counts, &e.counts))
                            try r.fail("diagnostic empty_target at {d}: target {d} has another class or other counts in an earlier empty_target row", .{ off0, e.off });
                    } else g.value_ptr.* = e;
                } else try r.fail("diagnostic empty_target at {d}: the detail is not 'target <offset> td<n>: records_only' or a counted unsupported_graphic or alternate_only class", .{off0});
            } else if (is.eq(dcode, "unsupported_graphic")) {
                if (dtd) |t| {
                    if (isOuterType(t)) try r.fail("diagnostic unsupported_graphic at {d}: td {d} is an outer 3D type", .{ off0, t });
                    const want: []const u8 = if (t == 9) "missing_decoder" else "missing_dxf_mapping";
                    if (dreason == null or !is.eq(dreason.?, want)) try r.fail("diagnostic unsupported_graphic at {d}: td {d} with reason '{s}', and the reason is {s}", .{ off0, t, dreason orelse "null", want });
                    if (t >= 0 and t < 256) ug_by_td[@intCast(t)] += 1;
                }
                if ((try ug_seen.getOrPut(a, off0)).found_existing) try r.fail("diagnostic unsupported_graphic at {d}: a second row names this node", .{off0});
            } else if (is.eq(dcode, "declined_2d")) {
                var known = false;
                for (declined_causes) |dc| if (is.eq(detail, dc[0])) {
                    known = true;
                    if ((dc[1] == null) != (dreason == null) or (dc[1] != null and !is.eq(dc[1].?, dreason.?)))
                        try r.fail("diagnostic declined_2d at {d}: {s} with reason '{s}', and the cause takes reason '{s}'", .{ off0, detail, dreason orelse "null", dc[1] orelse "null" });
                };
                if (!known) try r.fail("diagnostic declined_2d at {d}: detail '{s}' is not a Complete.Declined cause", .{ off0, detail[0..@min(detail.len, 40)] });
                if (is.eq(detail, "text_outside_group")) n_declined_text += 1;
                if (dtd) |t| {
                    var drawn = false;
                    for (draws2d_types) |x| if (x == t) {
                        drawn = true;
                    };
                    if (!drawn) try r.fail("diagnostic declined_2d at {d}: td {d} is not a 2D type that the walk writes", .{ off0, t });
                    const ok_td = if (is.eq(detail, "text_outside_group")) t == 10 else if (is.eq(detail, "wall_axis")) t == 21 else if (is.eq(detail, "outside_header_box")) (t == 5 or t == 21) else if (is.eq(detail, "point_size") or is.eq(detail, "point_nonfinite")) t == 17 else true;
                    if (!ok_td) try r.fail("diagnostic declined_2d at {d}: {s} on td {d}", .{ off0, detail, t });
                }
                if (src) |sr| if (is.eq(detail, "point_size") and sr.nodes.contains(off0)) {
                    const size = std.mem.readInt(u32, sr.stream[off0..][0..4], .little);
                    if (size == point_bytes) try r.fail("diagnostic declined_2d at {d}: point_size, and the td17 node holds 120 bytes", .{off0});
                };
            } else if (is.eq(dcode, "spline_solid_declined")) {
                if (dtd != null and dtd.? != 24) try r.fail("diagnostic spline_solid_declined at {d}: node_type {d} is not a td24 extrude", .{ off0, dtd.? });
                if (dr != .null) try r.fail("diagnostic spline_solid_declined at {d}: reason '{s}', and the export writes reason null", .{ off0, dreason orelse "?" });
            } else if (is.eq(dcode, "approximated_2d")) {
                if (dtd != null and dtd.? != 21) try r.fail("diagnostic approximated_2d at {d}: node_type {d} is not a td21 polyline", .{ off0, dtd.? });
                if (dr != .null) try r.fail("diagnostic approximated_2d at {d}: reason '{s}', and the export writes reason null", .{ off0, dreason orelse "?" });
                if (!is.eq(detail, "curve_as_corners")) try r.fail("diagnostic approximated_2d at {d}: detail '{s}' is not curve_as_corners", .{ off0, detail[0..@min(detail.len, 40)] });
            } else if (is.eq(dcode, "b_surface_refused") or is.eq(dcode, "b_surface_mesh_budget")) {
                if (dtd != null and !csgOwner(dtd.?)) try r.fail("diagnostic {s} at {d}: node_type {d} is not a td84 CSG owner or td34 sweep", .{ dcode, off0, dtd.? });
                if (census) |c| if (c.owners.get(off0) == null) try r.fail("diagnostic {s} at {d}: the census holds no outer owner at this offset", .{ dcode, off0 });
                if (is.eq(dcode, "b_surface_refused")) {
                    if (!refusedDetail(detail)) try r.fail("diagnostic b_surface_refused at {d}: the detail is not 'XT face N: code'", .{off0});
                } else if (budgetDetail(detail)) |why| try r.fail("diagnostic b_surface_mesh_budget at {d}: {s}", .{ off0, why });
                const g = try surf_diags.getOrPut(a, off0);
                if (!g.found_existing) g.value_ptr.* = .{ .line = n_diag };
                if (is.eq(dcode, "b_surface_refused")) g.value_ptr.refused += 1 else g.value_ptr.budget += 1;
            }
            continue;
        }
        if (std.mem.eql(u8, kind, "parts")) {
            try partsRow(a, r, o, src, &parts);
            continue;
        }
        const graphic = std.mem.eql(u8, kind, "graphic");
        if (!graphic and !std.mem.eql(u8, kind, "object")) {
            try r.fail("stderr: kind '{s}' is not object, graphic, diagnostic, parts or summary", .{kind});
            continue;
        }
        rows += 1;
        const off = uint(o, "source_offset") orelse {
            try r.fail("row {d}: source_offset is not a non-negative integer", .{rows});
            continue;
        };
        const td = int(o, "node_type") orelse {
            try r.fail("row {d} at {d}: node_type is not an integer", .{ rows, off });
            continue;
        };
        if ((try seen.getOrPut(a, off)).found_existing) try r.fail("row at {d}: second row for this source_offset", .{off});
        try reported.put(a, off, {});
        if (src) |sr| {
            if (sr.nodes.get(off)) |t| {
                if (t != td) try r.fail("row at {d}: node_type {d}, and the stream node holds td {d}", .{ off, td, t });
            } else try r.fail("row at {d}: the stream chain holds no node at this offset", .{off});
        }
        if (census) |c| if (c.stream_bytes > 0 and off >= c.stream_bytes) try r.fail("row at {d}: source_offset is past the {d}-byte stream", .{ off, c.stream_bytes });
        inline for (.{ "source_ref", "layer", "class", "placements", "representation", "hidden_source" }) |k| {
            if (o.get(k) == null) try r.fail("row at {d}: field {s} is absent", .{ off, k });
        }
        if (o.get("source_ref")) |sr| if (sr != .null and !(sr == .integer and sr.integer >= 0 and sr.integer <= 65535))
            try r.fail("row at {d}: source_ref is not a u16 or null", .{off});
        const hv = o.get("hidden") orelse std.json.Value{ .null = {} };
        if (hv != .bool) {
            try r.fail("row at {d}: hidden is not true or false", .{off});
        } else {
            const hs = o.get("hidden_source") orelse std.json.Value{ .null = {} };
            if (hv.bool) {
                n_hidden += 1;
                if (hs != .string or !oneOf(hs.string, &hidden_sources)) try r.fail("row at {d}: hidden is true and hidden_source is not layer, class or layer_class", .{off});
            } else if (hs != .null) try r.fail("row at {d}: hidden is false and hidden_source is set", .{off});
            if (o.get("class_hidden")) |ch| {
                if (ch != .null and ch != .bool) try r.fail("row at {d}: class_hidden is not true, false or null", .{off});
                if (ch == .bool and ch.bool and !(hv.bool and hs == .string and oneOf(hs.string, &class_sources)))
                    try r.fail("row at {d}: class_hidden is true, and hidden or hidden_source does not name the class", .{off});
            }
        }
        const pl = o.get("placements") orelse std.json.Value{ .null = {} };
        if (pl != .null and !(pl == .integer and pl.integer >= 0)) try r.fail("row at {d}: placements is not a non-negative integer or null", .{off});
        const status = str(o, "status") orelse "";
        const reason = str(o, "reason");
        const detail = str(o, "detail");
        const repr = o.get("representation") orelse std.json.Value{ .null = {} };
        const outer = if (census) |c| c.owners.get(off) else null;
        if (census) |c| if (c.operands.get(off)) |owner| try r.fail("row at {d}: td {d} is an operand of outer owner {d}, which the totals must not count", .{ off, td, owner });
        if (outer) |ow| if (ow.td != td) try r.fail("row at {d}: node_type {d}, and the census owner has td {d}", .{ off, td, ow.td });
        if (graphic) {
            // A graphic row is a 2D node that wrote no DXF entity. It is outside the outer-owner totals.
            n_graphic += 1;
            if (isOuterType(td)) try r.fail("graphic row at {d}: td {d} is an outer 3D type", .{ off, td });
            if (outer != null) try r.fail("graphic row at {d}: the census holds this offset as an outer 3D owner", .{off});
            // A td9 point has a POINT writer. Its axis order is unverified, so its reason is missing_decoder.
            // A td14 image that no walk reaches is unreached with reason null and an unreachedDetail.
            if (td == 9) {
                if (!std.mem.eql(u8, status, "omitted") or reason == null or !std.mem.eql(u8, reason.?, "missing_decoder"))
                    try r.fail("graphic row at {d}: status '{s}' reason '{s}', and a td9 graphic row is omitted with missing_decoder", .{ off, status, reason orelse "null" });
            } else if (td == 14 and std.mem.eql(u8, status, "unreached")) {
                if (reason != null)
                    try r.fail("graphic row at {d}: unreached td14 with reason '{s}'", .{ off, reason.? });
                if (pl != .integer or pl.integer != 0)
                    try r.fail("graphic row at {d}: unreached td14, and placements is not 0", .{off});
                if (detail == null or unreachedDetail(detail.?) == null)
                    try r.fail("graphic row at {d}: unreached td14 detail '{s}' is not an unreachedDetail", .{ off, detail orelse "null" });
            } else if (!std.mem.eql(u8, status, "omitted") or reason == null or !std.mem.eql(u8, reason.?, "missing_dxf_mapping"))
                try r.fail("graphic row at {d}: status '{s}' reason '{s}', and a graphic row is omitted with missing_dxf_mapping", .{ off, status, reason orelse "null" });
            if (detail == null or detail.?.len == 0) try r.fail("graphic row at {d}: no detail code", .{off});
            if (repr != .null) try r.fail("graphic row at {d}: a representation is set", .{off});
            if (dxf) |dx| if (dx.prov.count() > 0 and dx.prov.contains(off)) try r.fail("graphic row at {d}: the DXF holds VWX_SOURCE entities for it", .{off});
            if (td == dimension_td) try dim_rows.put(a, off, {});
            const g = try reasons.getOrPut(a, try std.fmt.allocPrint(a, "graphic/td{d}", .{td}));
            g.value_ptr.* = if (g.found_existing) g.value_ptr.* + 1 else 1;
            continue;
        }
        if (census != null and outer == null and td != brep_td) try r.fail("object row at {d}: td {d} is not an outer 3D owner of the census", .{ off, td });
        try row_status.put(a, off, status);
        const nurbs_td = td == nc.curve_td or td == nc.surface_td;
        if (nurbs_td) try nurbs_rows.put(a, off, .{ .td = td, .status = status, .reason = reason, .detail = detail, .repr = if (repr == .string) repr.string else null, .hidden = if (hv == .bool) hv.bool else null, .placements = if (pl == .integer and pl.integer >= 0) @intCast(pl.integer) else null, .layer = str(o, "layer"), .world = o.get("world") });
        if (td == mesh_td) {
            try mesh_rows.put(a, off, .{ .status = status, .reason = reason, .detail = detail });
            if (std.mem.eql(u8, status, "fallback")) try r.fail("row at {d}: td40 fallback, and a td40 mesh stores no cached wire", .{off});
            if (reason != null and std.mem.eql(u8, reason.?, "missing_dxf_mapping")) try r.fail("row at {d}: td40 with missing_dxf_mapping, and the MESH writer maps every td40 record", .{off});
        }
        // An omitted td111 or td113 with resource_limit is bound to its mesh_budget row in checkNurbs.
        if (reason != null and std.mem.eql(u8, reason.?, "resource_limit") and ((td != mesh_td and !nurbs_td) or !std.mem.eql(u8, status, "omitted")))
            try r.fail("row at {d}: td {d} '{s}' with resource_limit, and resource_limit is the reason of an omitted td40 mesh over its mesh_budget", .{ off, td, status });
        const note = if (detail) |dt| surfaceNote(dt) else null;
        const mesh_repr = repr == .string and std.mem.indexOf(u8, repr.string, "surface_mesh") != null;
        if (detail) |dt| if (note == null and std.mem.indexOf(u8, dt, "b_surface faces") != null) try r.fail("row at {d}: the B-surface note in the detail does not parse", .{off});
        if (note) |nt| {
            surface_rows += 1;
            if (!csgOwner(td)) try r.fail("row at {d}: td {d} holds a B-surface note, and B-surface faces belong to td84 CSG owners and td34 sweeps", .{ off, td });
            try notes.put(a, off, nt);
            meshed_faces += nt.meshed;
            if (nt.meshed + nt.budget > nt.faces) try r.fail("row at {d}: {d} meshed and {d} over budget of {d} B-surface faces", .{ off, nt.meshed, nt.budget, nt.faces });
            note_points += nt.points;
            if (nt.points > bsurf_owner_points) try r.fail("row at {d}: {d} B-surface grid points are above the 65536-point owner budget", .{ off, nt.points });
            if (!(nt.deviation <= mesh_tolerance_mm)) try r.fail("row at {d}: B-surface mesh deviation {e} mm is above the {d} mm tolerance", .{ off, nt.deviation, mesh_tolerance_mm });
            if ((nt.meshed > 0) != mesh_repr) try r.fail("row at {d}: {d} B-surface faces meshed, and the representation is '{s}'", .{ off, nt.meshed, if (repr == .string) repr.string else "null" });
            if (nt.meshed > 0 and !std.mem.eql(u8, status, "fallback")) try r.fail("row at {d}: B-surface faces meshed, and the status is '{s}'", .{ off, status });
            try checkSurfaceWorld(r, dxf, off, o, nt, if (pl == .integer and pl.integer >= 0) @intCast(pl.integer) else null, &surface_world);
            if (dxf) |dx| if (dx.prov.count() > 0 and nt.meshed > 0) {
                const np = dx.provPolyfaces(off);
                if (np < nt.meshed) try r.fail("row at {d}: {d} B-surface faces meshed, and the DXF holds {d} polyface records with VWX_SOURCE {d}", .{ off, nt.meshed, np, off });
            };
        } else if (mesh_repr and !(td == nc.surface_td and detail != null and nc.parseDetail(detail.?) != null)) {
            // A td113 surface_mesh row holds the `Complete.nurbsSurface` detail. checkNurbs measures its polyfaces.
            try r.fail("row at {d}: representation '{s}' and no B-surface note in the detail", .{ off, repr.string });
        }
        if (std.mem.eql(u8, status, "unreached")) {
            if (outer != null or td == brep_td) n_unreached_3d += 1;
            n_unreached_rows += 1;
            const g = try unreached_by_td.getOrPut(a, td);
            g.value_ptr.* = if (g.found_existing) g.value_ptr.* + 1 else 1;
            if (repr != .null) try r.fail("row at {d}: unreached with a representation", .{off});
            if (pl != .integer) try r.fail("row at {d}: unreached, and placements is not 0", .{off});
            if (pl == .integer and pl.integer != 0) try r.fail("row at {d}: unreached with {d} placements", .{ off, pl.integer });
            if (detail == null or detail.?.len == 0) try r.fail("row at {d}: unreached with no detail code", .{off});
            const ud = if (detail) |dt| unreachedDetail(dt) else null;
            // Review 796c4ec4 R2: src/complete_export.zig `Complete` writes a census component_group or hybrid
            // route as a 2D alternate, so an alternate_2d owner holds those routes.
            const alt_cause = ud != null and std.mem.eql(u8, ud.?.cause, "alternate_2d");
            // src/complete_export.zig `PlanWriter` writes a plan_layer owner on its Top/Plan layer.
            const hidden_cause = ud != null and (std.mem.eql(u8, ud.?.cause, "hidden_layer") or std.mem.eql(u8, ud.?.cause, "hidden_class") or std.mem.eql(u8, ud.?.cause, "plan_layer"));
            // A failed cause in a definition is bound to the failed td15 and td86 diagnostics
            // after the loop. The census counts the failed routes as design-layer routes.
            const fcode: ?u3 = if (ud) |u| (if (src != null and u.off != null and std.mem.eql(u8, u.place, "definition")) failedCode(u.cause) else null) else null;
            const cycle = outer != null and std.mem.eql(u8, outer.?.status, "cycle");
            if (fcode) |fc| try failed_rows.append(a, .{ .off = off, .def = ud.?.off.?, .code = fc, .routes = if (outer) |ow| (if (ow.ok) ow.instances else null) else null, .cycle = cycle });
            if (outer) |ow| if (ow.ok and ow.instances != null) {
                const routes = if (alt_cause) ow.instances.? -| ow.alt_routes else ow.instances.?;
                if (routes > 0 and fcode == null and !hidden_cause) try r.fail("row at {d}: unreached, and the production census counts {d} design-layer routes", .{ off, routes });
                if (alt_cause and ow.instances.? > 0) n_unreached_alt_routed += 1;
                if (hidden_cause and fcode == null and ow.instances.? > 0) n_unreached_hidden_routed += 1;
                if (alt_cause and (ow.eligible > 0 or ow.alt_routes == 0))
                    try r.fail("row at {d}: alternate_2d, and the census owner has {d} eligible routes and {d} component group or hybrid routes", .{ off, ow.eligible, ow.alt_routes });
            };
            if (outer) |ow| if ((!ow.ok or ow.instances == null) and !(fcode != null and cycle))
                try r.fail("row at {d}: unreached, and the census owner is not ok with a route count", .{off});
            if (detail) |dt| if (dt.len > 0) {
                if (unreachedDetail(dt)) |u| {
                    const ug = try unreached_causes_n.getOrPut(a, u.cause);
                    ug.value_ptr.* = if (ug.found_existing) ug.value_ptr.* + 1 else 1;
                    if (outer) |ow| {
                        if (ow.place == null or !std.mem.eql(u8, ow.place.?, u.place))
                            try r.fail("row at {d}: unreached in '{s}', and the census place is '{s}'", .{ off, u.place, ow.place orelse "absent" });
                        if (!std.meta.eql(ow.place_off, u.off))
                            try r.fail("row at {d}: unreached in {s} {?d}, and the census place_offset is {?d}", .{ off, u.place, u.off, ow.place_off });
                    }
                    if (u.off) |po| if (src) |sr| {
                        const want: u8 = if (std.mem.eql(u8, u.place, "definition")) 16 else 31;
                        if (sr.nodes.get(po)) |pt| {
                            if (pt != want) try r.fail("row at {d}: unreached in {s} {d}, and the stream node there is td {d}", .{ off, u.place, po, pt });
                        } else try r.fail("row at {d}: unreached in {s} {d}, and the stream chain holds no node there", .{ off, u.place, po });
                    };
                    if (std.mem.eql(u8, u.cause, "unplaced_definition") and !std.mem.eql(u8, u.place, "definition"))
                        try r.fail("row at {d}: unplaced_definition, and the place is '{s}'", .{ off, u.place });
                    // The stream bits of the definition. A sheet-only definition is the place
                    // of a layer_not_exported owner. src/complete_export.zig `walk` places no part of it,
                    // so an owner in its component group keeps layer_not_exported.
                    const def_reach: ?u8 = if (src) |sr| (if (std.mem.eql(u8, u.place, "definition") and u.off != null) sr.reach.get(u.off.?) orelse 0 else null) else null;
                    const owner_alt = if (src) |sr| sr.in_alt.contains(off) else false;
                    const sheet_only = def_reach != null and def_reach.? == reach_sheet;
                    if (std.mem.eql(u8, u.cause, "layer_not_exported") and !(std.mem.eql(u8, u.place, "sheet_layer") or std.mem.eql(u8, u.place, "other_layer") or sheet_only))
                        try r.fail("row at {d}: layer_not_exported, and the place is '{s}'", .{ off, u.place });
                    if (def_reach) |m| try checkDefinitionCause(r, off, u, m, owner_alt, outer);
                    if (std.mem.eql(u8, u.cause, "no_place") != (u.off == null))
                        try r.fail("row at {d}: cause {s} in place '{s}', and no_place is the cause of an owner without a place node", .{ off, u.cause, u.place });
                } else try r.fail("row at {d}: unreached detail '{s}' is not '<place> <offset>: <cause>' or '<place>: <cause>' with a Complete.Unreached cause", .{ off, dt[0..@min(dt.len, 60)] });
            };
            // src/complete_export.zig `PlanWriter` writes the plan of a plan_layer owner in a '(2D)' block.
            const plan_cause = ud != null and std.mem.eql(u8, ud.?.cause, "plan_layer");
            if (dxf) |dx| if (dx.prov.get(off)) |list| if (!(plan_cause and inPlanBlocks(dx, list.items)))
                try r.fail("row at {d}: unreached, and the DXF holds VWX_SOURCE entities for it", .{off});
        } else if (std.mem.eql(u8, status, "omitted")) {
            n_omitted += 1;
            if (outer != null or td == brep_td) n_omitted_3d += 1;
            if (reason == null or !oneOf(reason.?, &omit_reasons)) try r.fail("row at {d}: omitted with reason '{s}', which names no missing decoder, topology, placement or DXF mapping", .{ off, reason orelse "null" });
            if (detail == null or detail.?.len == 0) try r.fail("row at {d}: omitted with no detail code", .{off});
            if (repr != .null) try r.fail("row at {d}: omitted with a representation", .{off});
            if (reason) |rs| {
                const g = try reasons.getOrPut(a, try std.fmt.allocPrint(a, "{s}/{s}", .{ rs, detail orelse "" }));
                g.value_ptr.* = if (g.found_existing) g.value_ptr.* + 1 else 1;
            }
            if (dxf) |dx| if (dx.prov.count() > 0 and dx.prov.contains(off)) try r.fail("row at {d}: omitted, and the DXF holds VWX_SOURCE entities for it", .{off});
        } else if (std.mem.eql(u8, status, "fallback")) {
            n_fallback += 1;
            if (outer != null or td == brep_td) n_fallback_3d += 1;
            if (repr != .string or repr.string.len == 0) try r.fail("row at {d}: fallback with no representation kind", .{off});
            if (repr == .string) {
                const g = try reprs.getOrPut(a, repr.string);
                g.value_ptr.* = if (g.found_existing) g.value_ptr.* + 1 else 1;
            }
            if (reason != null and !oneOf(reason.?, &omit_reasons)) try r.fail("row at {d}: fallback reason '{s}' is not a known reason", .{ off, reason.? });
            const faceted = repr == .string and std.mem.eql(u8, repr.string, "faceted_solid");
            const tessellated = detail != null and std.mem.startsWith(u8, detail.?, "curved_faces_tessellated");
            if (faceted or tessellated) {
                if (!faceted) try r.fail("row at {d}: detail curved_faces_tessellated, and the representation is not faceted_solid", .{off});
                if (!csgOwner(td)) try r.fail("row at {d}: faceted_solid on td {d}, and readXtCurvedShells reads td84 CSG owners and td34 sweeps", .{ off, td });
                if (reason == null or !std.mem.eql(u8, reason.?, "missing_decoder")) try r.fail("row at {d}: faceted_solid with reason '{s}', and the curved faces lack a surface decoder", .{ off, reason orelse "null" });
                if (detail == null or !facetedDetail(detail.?)) try r.fail("row at {d}: faceted_solid detail '{s}' names no facet source or deviation", .{ off, if (detail) |dt| dt[0..@min(dt.len, 60)] else "null" });
            }
            if (dxf) |dx| if (dx.prov.count() > 0) {
                if (dx.provPlacements(off)) |n| {
                    prov_rows += 1;
                    if (pl == .integer and @as(u64, @intCast(pl.integer)) != n) try r.fail("row at {d}: placements {d}, and the DXF places its VWX_SOURCE entities {d} times", .{ off, pl.integer, n });
                    for (dx.prov.get(off).?.items) |p| {
                        if (p.g60) try r.fail("row at {d}: DXF line {d} carries 60=1, and the complete route writes a hidden entity on an off layer", .{ off, p.line });
                        if (hv == .bool and hv.bool and p.hidden != null and !p.hidden.?) try r.fail("row at {d}: hidden, and DXF line {d} is on a visible layer", .{ off, p.line });
                        if (hv == .bool and !hv.bool and p.hidden != null and p.hidden.?) try r.fail("row at {d}: visible, and DXF line {d} is on a hidden layer or carries 60=1", .{ off, p.line });
                    }
                } else if (!(td == nc.curve_td and repr == .string and std.mem.eql(u8, repr.string, "trim_of_surface"))) {
                    // checkNurbs binds a trim_of_surface row to the polyfaces of its td113.
                    try r.fail("row at {d}: fallback, and no DXF entity carries VWX_SOURCE {d}", .{ off, off });
                }
            };
            // Review fa128d77 B3: core 6c621562 moved hidden-layer entities onto a visible layer.
            // A hidden row that names a visible DXF layer needs an entity on that layer's off
            // `<layer> (hidden)` off layer.
            if (dxf) |dx| if (hv == .bool and hv.bool and pl == .integer and pl.integer > 0) if (o.get("layer")) |lv| if (lv == .string) {
                const ln = try lower(a, lv.string);
                if (dx.layers.get(ln)) |layer_hidden| {
                    hidden_bound += 1;
                    const archive = try std.fmt.allocPrint(a, "{s} (hidden)", .{ln});
                    if (!layer_hidden and (!dx.layers_off.contains(archive) or (dx.layer_archive.get(archive) orelse 0) == 0))
                        try r.fail("row at {d}: hidden, and DXF layer {s} is visible and its off layer {s} holds no entity", .{ off, lv.string, archive });
                }
            };
        } else {
            try r.fail("row at {d}: status '{s}' is not fallback, omitted or unreached", .{ off, status });
        }
        if (outer == null) n_other_rows += 1;
        if (outer) |ow| if (ow.ok and ow.instances != null and pl == .integer and @as(u64, @intCast(pl.integer)) > ow.instances.?)
            try r.fail("row at {d}: placements {d} exceed the {d} design-layer routes of the production census", .{ off, pl.integer, ow.instances.? });
    }
    try r.kv("diag_rows", "{d}", .{rows});
    try r.kv("diag_fallback_rows", "{d}", .{n_fallback});
    try r.kv("diag_omitted_rows", "{d}", .{n_omitted});
    try r.kv("diag_rows_outer3d", "{d}", .{n_fallback_3d + n_omitted_3d});
    try r.kv("diag_rows_other", "{d}", .{n_other_rows});
    try r.kv("diag_unreached_rows", "{d}", .{n_unreached_3d});
    for (unreached_causes_n.keys(), unreached_causes_n.values()) |k, v| try r.kv("diag_unreached_cause", "{s}\t{d}", .{ k, v });
    if (census) |c| {
        // Each census owner without a design-layer route has its own unreached row.
        var missing: u64 = 0;
        var it = c.owners.iterator();
        while (it.next()) |e| {
            const ow = e.value_ptr.*;
            if (!(ow.ok and ow.instances != null and ow.instances.? == 0)) continue;
            const st = row_status.get(e.key_ptr.*);
            if (st != null and std.mem.eql(u8, st.?, "unreached")) continue;
            if (missing < 5) try r.fail("census owner at {d} td {d} has no design-layer route, and {s}", .{ e.key_ptr.*, ow.td, if (st) |x| try std.fmt.allocPrint(a, "its row is '{s}'", .{x}) else "no unreached row names it" });
            missing += 1;
        }
        if (missing > 5) try r.fail("{d} census owners without a design-layer route have no unreached row", .{missing});
        try r.kv("census_unreached_without_row", "{d}", .{missing});
    }
    try r.kv("diag_graphic_rows", "{d}", .{n_graphic});
    if (src) |sr| if (failed_rows.items.len > 0) {
        const fr = try sr.failedReach(a, failed_diags.items);
        const paths = try sr.failedPaths(a, failed_diags.items, &fr.good);
        for ([_]*const std.AutoHashMapUnmanaged(u64, u8){ &fr.failed, &paths }, 0..) |m, mi| {
            var it = m.keyIterator();
            while (it.next()) |k| {
                if (mi == 1 and fr.failed.contains(k.*)) continue;
                const x = fr.failed.get(k.*) orelse 0;
                const y = paths.get(k.*) orelse 0;
                if (x != y) try r.fail("node {d}: the fixpoint gives failed bits {b}, and the search from each failed placement gives {b}", .{ k.*, x, y });
            }
        }
        for (failed_rows.items) |row| {
            // src/complete_export.zig `unreachedDetail` takes the cause of the nearest container with one.
            // A failed td86 above the owner is nearer than the definition.
            var at = row.def;
            for (sr.plugins.get(row.off) orelse &.{}) |p| if (fr.failed.contains(p)) {
                at = p;
                break;
            };
            const m = fr.failed.get(at) orelse 0;
            const cause = failed_codes[row.code];
            if (m == 0) {
                if (row.routes != null and row.routes.? > 0) {
                    try r.fail("row at {d}: unreached, and the production census counts {d} design-layer routes", .{ row.off, row.routes.? });
                } else if (row.cycle) {
                    try r.fail("row at {d}: unreached, and the census owner is not ok with a route count", .{row.off});
                } else try r.fail("row at {d}: cause {s}, and no failed td15 or td86 diagnostic reaches definition {d}", .{ row.off, cause, row.def });
                continue;
            }
            const top: u3 = @intCast(7 - @clz(m));
            if (top != row.code) {
                try r.fail("row at {d}: cause {s}, and the failed placements that reach node {d} give {s}", .{ row.off, cause, at, failed_codes[top] });
            } else if (row.routes != null and row.routes.? > 0) n_unreached_failed_routed += 1;
        }
    };
    {
        // One unsupported_graphic row may count in several empty_target details, because the
        // scan enters nested targets. Each counted td has rows, and no td has more rows than
        // the details count.
        var listed: [256]u64 = @splat(0);
        for (empty_targets.values()) |e| if (std.mem.eql(u8, e.class, "unsupported_graphic")) {
            for (e.counts, 0..) |n, t| listed[t] += n;
        };
        for (listed, ug_by_td, 0..) |l, n, t| {
            if (l > 0 and n == 0) try r.fail("empty_target details count {d} td{d} graphic nodes, and no unsupported_graphic row has td {d}", .{ l, t, t });
            if (n > l) try r.fail("{d} unsupported_graphic rows have td {d}, and the empty_target details count {d}", .{ n, t, l });
        }
        try r.kv("diag_empty_target_targets", "{d}", .{empty_targets.count()});
    }
    try r.kv("diag_diagnostic_rows", "{d}", .{n_diag});
    for (diag_codes, diag_by_code) |c, n| if (n > 0) try r.kv("diag_code", "{s}\t{d}", .{ c, n });
    try r.kv("diag_hidden_rows", "{d}", .{n_hidden});
    try r.kv("diag_provenance_rows", "{d}", .{prov_rows});
    try r.kv("diag_hidden_rows_layer_bound", "{d}", .{hidden_bound});
    try r.kv("dxf_provenance", "{s}", .{if (dxf != null and dxf.?.prov.count() > 0) "xdata" else "none"});
    for (reasons.keys(), reasons.values()) |k, v| try r.kv("diag_omitted_reason", "{s}\t{d}", .{ k, v });
    for (reprs.keys(), reprs.values()) |k, v| try r.kv("diag_fallback_representation", "{s}\t{d}", .{ k, v });
    try r.kv("diag_surface_rows", "{d}", .{surface_rows});
    try r.kv("diag_surface_world_rows", "{d}\t{d}\t{d}\t{d}\t{d}", .{ surface_world.world, surface_world.world_sampled, surface_world.world_mirrored, surface_world.world_nonuniform, surface_world.world_product });
    try r.kv("diag_surface_world_cap_undecided", "{d}\t{d}", .{ surface_world.world_cap_product, surface_world.world_cap_composite });
    try r.kv("diag_surface_world_max_scale", "{e:.3}", .{surface_world.world_max_scale});
    try r.kv("diag_surface_world_insert_rounding", "{e:.3}", .{surface_world.world_insert_rounding});
    try r.kv("diag_surface_faces_meshed", "{d}", .{meshed_faces});
    try r.kv("diag_surface_points", "{d}", .{note_points});
    if (note_points > bsurf_document_points) try r.fail("the B-surface notes hold {d} grid points, above the 1048576-point document budget", .{note_points});
    for (surf_diags.keys(), surf_diags.values()) |off, sd| {
        const st = row_status.get(off);
        if (st == null or !(std.mem.eql(u8, st.?, "fallback") or std.mem.eql(u8, st.?, "omitted")))
            try r.fail("B-surface diagnostics at {d}: no fallback or omitted object row names this owner", .{off});
        if (notes.get(off)) |nt| {
            if (sd.budget != nt.budget) try r.fail("row at {d}: the note counts {d} faces over budget, and {d} b_surface_mesh_budget rows name the owner", .{ off, nt.budget, sd.budget });
            if (sd.refused != refusedLeft(nt)) try r.fail("row at {d}: the note leaves {d} faces refused, and {d} b_surface_refused rows name the owner", .{ off, refusedLeft(nt), sd.refused });
        }
    }
    for (notes.keys(), notes.values()) |off, nt| {
        const sd = surf_diags.get(off) orelse OwnerDiags{};
        if (surf_diags.get(off) == null and (nt.budget > 0 or refusedLeft(nt) > 0))
            try r.fail("row at {d}: the note leaves {d} faces refused and {d} over budget, and no B-surface diagnostic names the owner", .{ off, refusedLeft(nt), nt.budget + sd.budget });
    }
    if (dxf) |dx| {
        var mesh_faces: u64 = 0;
        for (dx.meshes.items) |m| mesh_faces += m.faces;
        try r.kv("dxf_mesh_records", "{d}\t{d}", .{ dx.meshes.items.len, mesh_faces });
        // `--require-diagnostics` with `--stream` selects the complete route, and that route
        // tags every model-space and block entity. A DXF without that xdata is checked as
        // untagged, without `--stream`.
        if (opt.require and !opt.legacy_dxf and src != null and dx.prov.count() == 0 and dx.untagged.items.len > 0)
            try r.fail("the DXF holds {d} entities and none carries VWX_SOURCE xdata on the complete route", .{dx.untagged.items.len});
        if (src) |sr| try checkSourceJoin(a, r, dx, sr, opt.match);
        if (src) |sr| try checkLayerViews(a, r, dx, sr, opt.match);
        for (dx.layer_3d_bad.keys(), dx.layer_3d_bad.values()) |t, v|
            try r.fail("line {d}: {s} on a (3D) layer, and src/complete_export.zig Complete.emit puts only 3D bodies there ({d} entities)", .{ v.line, t, v.n });
        if (src) |sr| try checkDimensions(a, r, dx, sr, &reported, &dim_rows);
        if (src) |sr| try checkNurbs(a, r, dx, sr, census, &nurbs_rows, &nurbs_diags);
        const k = if (dx.insunits) |u| unitScale(u) orelse 1.0 else 1.0;
        if (src) |sr| for (dx.meshes.items) |m| {
            const moff = m.off orelse continue;
            const t = sr.nodes.get(moff) orelse {
                try r.fail("line {d}: MESH with VWX_SOURCE {d}, and the stream chain holds no node there", .{ m.line, moff });
                continue;
            };
            if (t != mesh_td) {
                try r.fail("line {d}: MESH with VWX_SOURCE {d}, and the stream node is td {d}. A MESH carries the faces of a td40 mesh", .{ m.line, moff, t });
                continue;
            }
            const sm = sr.meshes.get(moff).?;
            if (sm.bad != null or sm.faces == 0) {
                try r.fail("line {d}: MESH with VWX_SOURCE {d}, and the td40 record is refused: {s}", .{ m.line, moff, sm.bad orelse "no_faces" });
                continue;
            }
            const want = sm.rec();
            if (m.vertices != want.vertices) try r.fail("line {d}: MESH with VWX_SOURCE {d} holds {d} vertices, and the td40 record holds {d}", .{ m.line, moff, m.vertices, want.vertices });
            if (m.faces != want.faces) try r.fail("line {d}: MESH with VWX_SOURCE {d} holds {d} faces, and the td40 record has {d} td41 faces", .{ m.line, moff, m.faces, want.faces });
            if (m.faces == want.faces and m.hash != want.hash) try r.fail("line {d}: MESH with VWX_SOURCE {d}: the face degrees or indices differ from the td41 faces in stored order", .{ m.line, moff });
            if (m.vertices == want.vertices and m.coords.len == 3 * want.vertices) {
                const wc = try SrcMesh.coords(a, sr.stream, moff, sm.vertices, k);
                if (coordsDiffer(m.coords, wc)) |v| try r.fail("line {d}: MESH with VWX_SOURCE {d}: vertex {d} is ({d}, {d}, {d}), and {d} times the td40 record gives ({d}, {d}, {d})", .{ m.line, moff, v, m.coords[3 * v], m.coords[3 * v + 1], m.coords[3 * v + 2], k, wc[3 * v], wc[3 * v + 1], wc[3 * v + 2] });
            }
        };
    }
    var written_entries: u64 = 0;
    if (dxf) |dx| for (dx.meshes.items) |m| {
        written_entries += m.entries;
    };
    if (written_entries > mesh_document_entries) try r.fail("the DXF MESH records hold {d} vertices and indices, above the 8388608 in mesh_document_entries", .{written_entries});
    for (mesh_diags.keys(), mesh_diags.values()) |off, md| {
        const mr = mesh_rows.get(off) orelse {
            try r.fail("diagnostic mesh_budget at {d}: no td40 object row names this mesh", .{off});
            continue;
        };
        if (!std.mem.eql(u8, mr.status, "omitted") or mr.reason == null or !std.mem.eql(u8, mr.reason.?, "resource_limit"))
            try r.fail("diagnostic mesh_budget at {d}: the row is '{s}' with reason '{s}', and a mesh over its budget is omitted with resource_limit", .{ off, mr.status, mr.reason orelse "null" });
        if (mr.detail == null or !std.mem.eql(u8, mr.detail.?, md.detail)) try r.fail("diagnostic mesh_budget at {d}: the row detail differs from the diagnostic detail", .{off});
        if (dxf != null) if (md.b) |b| if (b.entries > 0 and mesh_document_entries -| written_entries > b.left)
            try r.fail("diagnostic mesh_budget at {d}: {d} entries are left, and the written MESH records leave at least {d}", .{ off, b.left, mesh_document_entries - written_entries });
        if (src) |sr| if (md.b) |b| if (sr.meshes.get(off)) |sm| if (meshBudgetWhy(b, sm)) |why|
            try r.fail("diagnostic mesh_budget at {d}: {s} names {s}, and {s}", .{ off, md.detail[0..@min(md.detail.len, 40)], b.code, why });
    }
    for (mesh_rows.keys(), mesh_rows.values()) |off, mr| {
        if (mr.reason != null and std.mem.eql(u8, mr.reason.?, "resource_limit") and !mesh_diags.contains(off))
            try r.fail("row at {d}: td40 omitted with resource_limit, and no mesh_budget row names it", .{off});
    }
    if (src) |sr| {
        var bad: u64 = 0;
        for (sr.meshes.values()) |m| {
            if (m.bad != null or m.faces == 0) bad += 1;
        }
        try r.kv("stream_td40_records", "{d}\t{d}", .{ sr.meshes.count(), bad });
        // The export writes no row for an exact mesh or for an owner without a design-layer
        // route. Each other td40 is one DXF MESH.
        if (dxf) |dx| {
            var want: ArrayList(MeshRec) = .empty;
            var no_route: u64 = 0;
            var moved_poly: u64 = 0;
            const k = if (dx.insunits) |u| unitScale(u) else null;
            if (k == null and sr.meshes.count() > 0) try r.fail("the DXF HEADER has no $INSUNITS of mm, cm, m, in or ft, so the td40 coordinates are compared at scale 1", .{});
            try r.kv("dxf_mesh_scale", "{d}", .{k orelse 1.0});
            var mesh_ids: std.AutoHashMapUnmanaged(u64, u64) = .empty;
            for (dx.meshes.items) |m| if (m.off) |o| {
                const g = try mesh_ids.getOrPut(a, o);
                g.value_ptr.* = if (g.found_existing) g.value_ptr.* + 1 else 1;
            };
            var polys: std.AutoHashMapUnmanaged(u64, MeshRec) = .empty;
            for (dx.mesh_polys.items) |m| {
                const g = try mesh_ids.getOrPut(a, m.off.?);
                g.value_ptr.* = if (g.found_existing) g.value_ptr.* + 1 else 1;
                try polys.put(a, m.off.?, m);
            }
            for (sr.meshes.keys(), sr.meshes.values()) |off, m| {
                if (mesh_rows.contains(off)) continue;
                if (census) |c| if (c.owners.get(off)) |ow| if (ow.ok and ow.instances != null and ow.instances.? == 0) {
                    no_route += 1;
                    continue;
                };
                if (m.bad != null or m.faces == 0) {
                    try r.fail("td40 record at {d} is refused with {s}, and no row names it", .{ off, m.bad orelse "no_faces" });
                    continue;
                }
                if (dx.prov.count() > 0) {
                    const n = mesh_ids.get(off) orelse 0;
                    if (n != 1) try r.fail("td40 record at {d} has no row, and {d} DXF MESH records carry its VWX_SOURCE offset", .{ off, n });
                }
                if (polys.get(off)) |pm| {
                    if (pm.vertices != m.vertices) {
                        try r.fail("line {d}: polyface with VWX_SOURCE {d} holds {d} vertices, and the td40 record holds {d}", .{ pm.line, off, pm.vertices, m.vertices });
                    } else if (polyCoordsDiffer(pm.coords, try SrcMesh.coords(a, sr.stream, off, m.vertices, k orelse 1.0))) |v| {
                        const wc = try SrcMesh.coords(a, sr.stream, off, m.vertices, k orelse 1.0);
                        if (3 * v + 2 < pm.coords.len) {
                            try r.fail("line {d}: polyface with VWX_SOURCE {d}: vertex {d} is ({d}, {d}, {d}), and {d} times the td40 record gives ({d}, {d}, {d})", .{ pm.line, off, v, pm.coords[3 * v], pm.coords[3 * v + 1], pm.coords[3 * v + 2], k orelse 1.0, wc[3 * v], wc[3 * v + 1], wc[3 * v + 2] });
                        } else try r.fail("line {d}: polyface with VWX_SOURCE {d} holds {d} coordinates, and the td40 record holds {d}", .{ pm.line, off, pm.coords.len, wc.len });
                        moved_poly += 1;
                    }
                    continue;
                }
                var x = m.rec();
                x.off = off;
                x.coords = try SrcMesh.coords(a, sr.stream, off, m.vertices, k orelse 1.0);
                try want.append(a, x);
            }
            const got = try a.dupe(MeshRec, dx.meshes.items);
            std.mem.sort(MeshRec, want.items, {}, meshLess);
            std.mem.sort(MeshRec, got, {}, meshLess);
            var i: usize = 0;
            var j: usize = 0;
            var missing: u64 = 0;
            var extra: u64 = 0;
            var moved: u64 = 0;
            while (i < want.items.len or j < got.len) {
                if (i < want.items.len and j < got.len and topoOrder(want.items[i], got[j]) == .eq) {
                    const w = want.items[i];
                    const g = got[j];
                    if (coordsDiffer(g.coords, w.coords)) |v| {
                        if (moved < 5) {
                            if (3 * v + 2 < g.coords.len and 3 * v + 2 < w.coords.len) {
                                try r.fail("line {d}: MESH holds the vertex count, faces and indices of the td40 record at {d}, and vertex {d} is ({d}, {d}, {d}) where {d} times the record gives ({d}, {d}, {d})", .{ g.line, w.off.?, v, g.coords[3 * v], g.coords[3 * v + 1], g.coords[3 * v + 2], k orelse 1.0, w.coords[3 * v], w.coords[3 * v + 1], w.coords[3 * v + 2] });
                            } else try r.fail("line {d}: MESH holds {d} coordinates, and the td40 record at {d} holds {d}", .{ g.line, g.coords.len, w.off.?, w.coords.len });
                        }
                        moved += 1;
                    } else {
                        i += 1;
                        j += 1;
                        continue;
                    }
                }
                if (j == got.len or (i < want.items.len and meshLess({}, want.items[i], got[j]))) {
                    if (missing < 5) try r.fail("td40 record at {d} with {d} vertices and {d} td41 faces has no row, and no DXF MESH holds its vertex count, faces and indices at its coordinates", .{ want.items[i].off.?, want.items[i].vertices, want.items[i].faces });
                    missing += 1;
                    i += 1;
                } else if (i == want.items.len or meshLess({}, got[j], want.items[i])) {
                    if (extra < 5) try r.fail("line {d}: MESH with {d} vertices and {d} faces matches no td40 record without a row", .{ got[j].line, got[j].vertices, got[j].faces });
                    extra += 1;
                    j += 1;
                } else {
                    i += 1;
                    j += 1;
                }
            }
            if (missing > 5 or extra > 5) try r.fail("{d} td40 records without a row have no DXF MESH, and {d} DXF MESH records match no such td40 record", .{ missing, extra });
            try r.kv("stream_td40_written", "{d}\t{d}\t{d}\t{d}", .{ want.items.len, no_route, missing, extra });
            try r.kv("stream_td40_coordinate_mismatches", "{d}", .{moved + moved_poly});
            try r.kv("dxf_td40_polyfaces", "{d}", .{dx.mesh_polys.items.len});
        }
        try r.kv("stream_chain_end", "{d}\t{d}", .{ sr.chain_end, sr.bytes });
        var undecoded: u64 = 0;
        for (sr.classes.keys(), sr.classes.values()) |off, cn| {
            if (classDecoded(cn)) continue;
            undecoded += 1;
            if (!class_diags.contains(off)) try r.fail("td94 record at {d} holds {?d} at +182 in {d} bytes, and no class_visibility_unknown row names it", .{ off, cn.raw, cn.size });
        }
        try r.kv("stream_class_records", "{d}\t{d}", .{ sr.classes.count(), undecoded });
    }
    const marker = if (summary) |s| s.get("parts_rows") != null else false;
    if (dxf) |dx| if (dx.prov.count() > 0) try bindParts(a, r, dx, &parts, marker);
    if (opt.match and marker) if (src) |sr| try checkMatchWritten(r, sr, &parts, &reported);
    if (summaries == 0) {
        if (opt.require) try r.fail("stderr holds no vwx-export/1 summary row; the complete-default evidence is missing", .{}) else try r.kv("diag_summary", "absent", .{});
        return;
    }
    if (summaries > 1) try r.fail("stderr holds {d} summary rows", .{summaries});
    if (after_summary > 0) try r.fail("{d} vwx-export/1 lines follow the summary row", .{after_summary});
    const s = summary.?;
    // src/export_report.zig `Counts.parts_rows` counts the parts rows. A caller can require
    // `source_parts_marker reported` for each complete-route capture.
    if (s.get("parts_rows") == null) {
        try r.kv("source_parts_marker", "unreported", .{});
    } else if (uint(s, "parts_rows")) |n| {
        if (n != parts.count()) try r.fail("summary: parts_rows {d}, and stderr holds {d} parts rows", .{ n, parts.count() });
        try r.kv("source_parts_marker", "reported\t{d}", .{n});
    } else try r.fail("summary: parts_rows is not a non-negative integer", .{});
    var vals: [summary_fields.len]u64 = undefined;
    var total: u64 = 0;
    inline for (summary_fields, 0..) |f, i| {
        vals[i] = uint(s, f) orelse blk: {
            try r.fail("summary: {s} is not a non-negative integer", .{f});
            break :blk 0;
        };
        total += vals[i];
        try r.kv("summary_" ++ f, "{d}", .{vals[i]});
    }
    inline for (.{ "metadata", "alternate_2d" }) |f| {
        if (uint(s, f)) |x| try r.kv("summary_" ++ f, "{d}", .{x}) else try r.fail("summary: {s} is not a non-negative integer", .{f});
    }
    try r.kv("summary_outer_total", "{d}", .{total});
    if (vals[1] != n_fallback_3d) try r.fail("summary fallback {d}, and {d} fallback rows name outer 3D owners", .{ vals[1], n_fallback_3d });
    if (vals[2] != n_omitted_3d) try r.fail("summary omitted {d}, and {d} omitted rows name outer 3D owners", .{ vals[2], n_omitted_3d });
    if (n_unreached_3d > 0 and vals[4] != n_unreached_3d) try r.fail("summary unreached {d}, and {d} unreached rows name outer 3D owners", .{ vals[4], n_unreached_3d });
    if (vals[4] != n_unreached_rows) try r.fail("summary unreached {d}, and {d} unreached object rows exist", .{ vals[4], n_unreached_rows });
    if (o_owners: {
        const x = s.get("owners") orelse break :o_owners false;
        break :o_owners !(x == .integer and x.integer >= 0 and @as(u64, @intCast(x.integer)) == total);
    }) try r.fail("summary: owners differs from the sum of the five status counts {d}", .{total});
    if (s.get("graphic_unmapped")) |g| {
        if (!(g == .integer and g.integer >= 0 and @as(u64, @intCast(g.integer)) == n_graphic)) try r.fail("summary: graphic_unmapped differs from the {d} graphic rows", .{n_graphic});
    } else if (n_graphic > 0) try r.fail("summary: graphic_unmapped is absent, and {d} graphic rows exist", .{n_graphic});
    const DeclineKey = struct { []const u8, u64 };
    for ([_]DeclineKey{
        .{ "empty_targets", diag_by_code[codeIndex("empty_target").?] },
        .{ "declined_2d", diag_by_code[codeIndex("declined_2d").?] },
        .{ "declined_text", n_declined_text },
    }) |k| {
        if (s.get(k[0])) |x| {
            if (!(x == .integer and x.integer >= 0 and @as(u64, @intCast(x.integer)) == k[1])) try r.fail("summary: {s} differs from the {d} diagnostic rows that name each one", .{ k[0], k[1] });
        } else if (k[1] > 0) try r.fail("summary: {s} is absent, and {d} diagnostic rows name one", .{ k[0], k[1] });
    }
    if (s.get("surface_faces")) |sf| {
        if (!(sf == .integer and sf.integer >= 0 and @as(u64, @intCast(sf.integer)) == meshed_faces)) try r.fail("summary: surface_faces differs from the {d} meshed faces of the row notes", .{meshed_faces});
    } else if (surface_rows > 0) try r.fail("summary: surface_faces is absent, and {d} rows hold a B-surface note", .{surface_rows});
    if (dxf) |dx| {
        var faces: u64 = 0;
        for (dx.meshes.items) |m| faces += m.faces;
        // The exporter counts the td41 faces of a polyface owner, so take them from the stream.
        if (src) |sr| for (dx.mesh_polys.items) |m| {
            if (sr.meshes.get(m.off.?)) |sm| faces += sm.faces;
        };
        const td40 = if (src) |sr| sr.meshes.count() else 0;
        const MeshKey = struct { []const u8, u64 };
        for ([_]MeshKey{ .{ "mesh_owners", dx.meshes.items.len + dx.mesh_polys.items.len }, .{ "mesh_faces", faces }, .{ "mesh_placements", dx.model_flat_mesh + dx.model_flat_brep_mesh } }) |k| {
            if (s.get(k[0])) |x| {
                if (std.mem.eql(u8, k[0], "mesh_placements") and dx.model_saturated) continue;
                if (!(x == .integer and x.integer >= 0 and @as(u64, @intCast(x.integer)) == k[1])) try r.fail("summary: {s} differs from the {d} of the DXF MESH records", .{ k[0], k[1] });
            } else if (dx.meshes.items.len > 0 or td40 > 0) try r.fail("summary: {s} is absent, and the DXF holds {d} MESH records and the stream {d} td40 records", .{ k[0], dx.meshes.items.len, td40 });
        }
        try checkPrecision(r, dx, s);
    }
    if (src) |sr| if (!std.mem.eql(u8, str(s, "stream_sha256") orelse "", &sr.sha256)) try r.fail("summary stream_sha256 differs from the sha256 of the --stream dump", .{});
    if (s.get("diagnostics")) |dg| {
        if (dg == .object) {
            const nv = diag_by_code[codeIndex("view_visibility_undecoded").?];
            if (nv != 1) try r.fail("{d} view_visibility_undecoded rows, and the complete export writes one", .{nv});
        }
        if (dg != .object) {
            try r.fail("summary: diagnostics is not an object", .{});
        } else {
            for (dg.object.keys()) |k| if (!oneOf(k, &diag_codes)) try r.fail("summary: diagnostics holds code '{s}', which is not a vwx-export/1 diagnostic code", .{k});
            for (diag_codes, diag_by_code) |c, n| {
                const x = dg.object.get(c);
                const got: ?u64 = if (x) |xv| (if (xv == .integer and xv.integer >= 0) @as(u64, @intCast(xv.integer)) else null) else null;
                if (got == null and n > 0) try r.fail("summary: diagnostics has no count for {s}, and {d} rows exist", .{ c, n });
                if (got != null and got.? != n) try r.fail("summary: diagnostics {s} is {d}, and {d} rows exist", .{ c, got.?, n });
            }
        }
    } else if (n_diag > 0) try r.fail("summary: diagnostics is absent, and {d} diagnostic rows exist", .{n_diag});
    if (census) |c| {
        try r.kv("census_vs_summary_unreached", "{d}\t{d}", .{ c.no_route, vals[4] });
        try r.kv("unreached_alternate_with_routes", "{d}", .{n_unreached_alt_routed});
        try r.kv("unreached_failed_with_routes", "{d}", .{n_unreached_failed_routed});
        try r.kv("unreached_hidden_with_routes", "{d}", .{n_unreached_hidden_routed});
        if (c.not_ok == 0 and c.no_route + n_unreached_alt_routed + n_unreached_failed_routed + n_unreached_hidden_routed != vals[4]) try r.fail("summary unreached {d}, and the production census holds {d} outer owners without a design-layer route, {d} alternate_2d owners with routes, {d} failed-placement owners with routes and {d} hidden owners with routes", .{ vals[4], c.no_route, n_unreached_alt_routed, n_unreached_failed_routed, n_unreached_hidden_routed });
    }
    var by_total: u64 = 0;
    var brep_total: u64 = 0;
    if (s.get("by_node_type")) |bt| {
        if (bt != .object) {
            try r.fail("summary: by_node_type is not an object", .{});
        } else {
            var sums: [summary_fields.len]u64 = @splat(0);
            for (bt.object.keys(), bt.object.values()) |k, v| {
                const td = std.fmt.parseInt(i64, k, 10) catch {
                    try r.fail("summary: by_node_type key '{s}' is not a td", .{k});
                    continue;
                };
                if (!isOuterType(td) and td != brep_td) try r.fail("summary: by_node_type holds td {d}, which is not an outer 3D type", .{td});
                if (v != .object) continue;
                var sub: u64 = 0;
                inline for (summary_fields, 0..) |f, i| {
                    const x = uint(v.object, f) orelse 0;
                    sums[i] += x;
                    sub += x;
                }
                by_total += sub;
                if (v.object.get("owners")) |x| if (!(x == .integer and x.integer >= 0 and @as(u64, @intCast(x.integer)) == sub))
                    try r.fail("summary: by_node_type {d} owners differs from its five status counts {d}", .{ td, sub });
                try r.kv("summary_td", "{d}\t{d}", .{ td, sub });
                const ur = uint(v.object, "unreached") orelse 0;
                if (ur != (unreached_by_td.get(td) orelse 0)) try r.fail("summary: by_node_type {d} unreached is {d}, and {d} unreached rows have td {d}", .{ td, ur, unreached_by_td.get(td) orelse 0, td });
                if (td == brep_td) brep_total += sub;
                if (census) |c| if (td != brep_td) {
                    const want = c.by_td.get(td) orelse 0;
                    if (want != sub) try r.fail("td {d}: summary accounts for {d} outer owners, and the census holds {d}", .{ td, sub, want });
                };
            }
            inline for (summary_fields, 0..) |f, i| {
                if (sums[i] != vals[i]) try r.fail("summary: by_node_type {s} sums to {d}, and the summary says {d}", .{ f, sums[i], vals[i] });
            }
            if (census) |c| {
                var it = c.by_td.iterator();
                while (it.next()) |e| {
                    var key_buf: [24]u8 = undefined;
                    const key = std.fmt.bufPrint(&key_buf, "{d}", .{e.key_ptr.*}) catch unreachable;
                    if (bt.object.get(key) == null) try r.fail("td {d}: the census holds {d} outer owners, and by_node_type has no entry", .{ e.key_ptr.*, e.value_ptr.* });
                }
            }
        }
    } else try r.fail("summary: by_node_type is absent", .{});
    if (census) |c| {
        if (total - @min(total, brep_total) != c.owners.count()) try r.fail("summary accounts for {d} outer 3D owners and {d} td85, and the census holds {d}", .{ total - @min(total, brep_total), brep_total, c.owners.count() });
        if (!std.mem.eql(u8, str(s, "input_sha256") orelse "", c.file_sha256)) try r.fail("summary input_sha256 differs from the census file_sha256", .{});
        if (!std.mem.eql(u8, str(s, "stream_sha256") orelse "", c.stream_sha256)) try r.fail("summary stream_sha256 differs from the census stream_sha256", .{});
    }
}

// ---------------------------------------------------------------------------
// command line
// ---------------------------------------------------------------------------

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    var arena_state = std.heap.ArenaAllocator.init(init.gpa);
    defer arena_state.deinit();
    const a = arena_state.allocator();
    // Windows has no argument iterator without an allocator.
    var args = try std.process.Args.Iterator.initAllocator(init.minimal.args, a);
    defer args.deinit();
    _ = args.next();
    var doc: []const u8 = "doc";
    var dxf_path: ?[]const u8 = null;
    var err_path: ?[]const u8 = null;
    var census_path: ?[]const u8 = null;
    var stream_path: ?[]const u8 = null;
    var opt = DiagOptions{};
    var max_records: u64 = 50_000_000;
    while (args.next()) |x| {
        if (std.mem.startsWith(u8, x, "--doc=")) doc = x[6..] else if (std.mem.startsWith(u8, x, "--dxf=")) dxf_path = x[6..] else if (std.mem.startsWith(u8, x, "--stderr=")) err_path = x[9..] else if (std.mem.startsWith(u8, x, "--census=")) census_path = x[9..] else if (std.mem.startsWith(u8, x, "--stream=")) stream_path = x[9..] else if (std.mem.eql(u8, x, "--require-diagnostics")) opt.require = true else if (std.mem.eql(u8, x, "--match-vectorworks")) opt.match = true else if (std.mem.eql(u8, x, "--vw-acis=0")) mesh_tolerance_mm = acis_off_face_tol_mm else if (std.mem.startsWith(u8, x, "--max-records=")) {
            max_records = std.fmt.parseInt(u64, x[14..], 10) catch return usage(io);
        } else return usage(io);
    }
    const dp = dxf_path orelse return usage(io);
    var r = Report{ .a = a, .doc = doc };
    const data = mapFile(io, dp) catch |e| return die(io, "cannot read the DXF", e);
    var d = try Dxf.init(a, &r);
    d.max_records = max_records;
    try d.parse(data);
    var census: ?Census = null;
    if (census_path) |cp| {
        const ct = Dir.cwd().readFileAlloc(io, cp, a, .unlimited) catch |e| return die(io, "cannot read the census", e);
        census = .{};
        try census.?.parse(a, &r, ct);
        const c = census.?;
        try r.kv("census_outer_owners", "{d}", .{c.owners.count()});
        try r.kv("census_owners_not_ok", "{d}", .{c.not_ok});
        try r.kv("census_owners_without_route", "{d}", .{c.no_route});
        try r.kv("census_instances", "{d}", .{c.instances});
        try r.kv("census_eligible", "{d}", .{c.eligible});
    } else if (opt.require) try r.fail("no census was given, so the outer-owner accounting was not checked", .{});
    var source: ?Source = null;
    if (stream_path) |sp| {
        const st = mapFile(io, sp) catch |e| return die(io, "cannot read the stream dump", e);
        source = try Source.parse(a, st);
        opt.source = &source.?;
    } else if (opt.require) try r.fail("no stream dump was given, so source offsets and class records were not checked", .{});
    if (err_path) |ep| {
        const et = Dir.cwd().readFileAlloc(io, ep, a, .unlimited) catch |e| return die(io, "cannot read the stderr capture", e);
        try checkDiagnostics(a, &r, et, if (census) |*c| c else null, &d, opt);
    } else if (opt.require) try r.fail("no stderr capture was given, so the diagnostics were not checked", .{});
    try r.finish();
    Io.File.stdout().writeStreamingAll(io, r.out.items) catch {};
    std.process.exit(if (r.fails > 0) 1 else if (r.undecided > 0) 3 else 0);
}

/// The largest test document's DXF and stream dump hold 1.2 GB together. A read-only map keeps
/// their pages file-backed, so under memory pressure the kernel drops them and reads them back,
/// with no swap. The map lives until the process exits.
fn mapFile(io: Io, path: []const u8) ![]const u8 {
    const f = try Dir.cwd().openFile(io, path, .{});
    const len = try f.length(io);
    if (len == 0) return &.{};
    const mm = try f.createMemoryMap(io, .{ .len = std.math.cast(usize, len) orelse return error.FileTooBig, .protection = .{ .read = true } });
    return mm.memory;
}

fn usage(io: Io) void {
    Io.File.stderr().writeStreamingAll(io, "usage: check --doc=NAME --dxf=F [--stderr=F] [--census=F] [--stream=F] [--require-diagnostics] [--match-vectorworks] [--vw-acis=0] [--max-records=N]\n") catch {};
    std.process.exit(2);
}

fn die(io: Io, what: []const u8, e: anyerror) void {
    var buf: [256]u8 = undefined;
    const s = std.fmt.bufPrint(&buf, "check: {s}: {s}\n", .{ what, @errorName(e) }) catch "check: input error\n";
    Io.File.stderr().writeStreamingAll(io, s) catch {};
    std.process.exit(2);
}

// ---------------------------------------------------------------------------
// synthetic controls of the checker itself
// ---------------------------------------------------------------------------

const testing = std.testing;

fn runDxf(text: []const u8) !struct { fails: u64, out: []const u8 } {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    const aa = arena.allocator();
    var r = Report{ .a = aa, .doc = "t" };
    var d = try Dxf.init(aa, &r);
    try d.parse(text);
    const out = try testing.allocator.dupe(u8, r.out.items);
    const f = r.fails;
    arena.deinit();
    return .{ .fails = f, .out = out };
}

fn expectDxf(text: []const u8, want_fail: ?[]const u8) !void {
    const res = try runDxf(text);
    defer testing.allocator.free(res.out);
    if (want_fail) |w| {
        if (std.mem.indexOf(u8, res.out, w) == null) {
            std.debug.print("expected a failure containing '{s}', got:\n{s}\n", .{ w, res.out });
            return error.TestExpectedFailure;
        }
    } else if (res.fails != 0) {
        std.debug.print("expected no failure, got:\n{s}\n", .{res.out});
        return error.TestUnexpectedFailure;
    }
}

/// A minimal AC1032-like DXF with one block, B, holding `block_body`, and `model_body` in ENTITIES.
fn mini(comptime block_body: []const u8, comptime model_body: []const u8, comptime extra_blocks: []const u8) []const u8 {
    return "0\nSECTION\n2\nHEADER\n9\n$HANDSEED\n5\nFFFF\n9\n$INSUNITS\n70\n4\n0\nENDSEC\n" ++
        "0\nSECTION\n2\nTABLES\n" ++
        "0\nTABLE\n2\nLTYPE\n5\n10\n0\nLTYPE\n5\n11\n2\nContinuous\n0\nENDTAB\n" ++
        "0\nTABLE\n2\nLAYER\n5\n20\n0\nLAYER\n5\n21\n2\n0\n62\n7\n0\nLAYER\n5\n22\n2\nOFF\n62\n-7\n0\nENDTAB\n" ++
        "0\nTABLE\n2\nAPPID\n5\n30\n0\nAPPID\n5\n31\n2\nVWX_SOURCE\n0\nENDTAB\n" ++
        "0\nTABLE\n2\nBLOCK_RECORD\n5\n40\n0\nBLOCK_RECORD\n5\n41\n2\nB\n0\nBLOCK_RECORD\n5\n42\n2\nC\n0\nENDTAB\n" ++
        "0\nENDSEC\n" ++
        "0\nSECTION\n2\nBLOCKS\n0\nBLOCK\n5\n50\n330\n41\n2\nB\n" ++ block_body ++ "0\nENDBLK\n5\n51\n" ++ extra_blocks ++ "0\nENDSEC\n" ++
        "0\nSECTION\n2\nENTITIES\n" ++ model_body ++ "0\nENDSEC\n0\nEOF\n";
}

const line_b = "0\nLINE\n5\n60\n8\n0\n10\n0\n20\n0\n30\n0\n11\n1\n21\n1\n31\n1\n";
const ins_b = "0\nINSERT\n5\n70\n8\n0\n2\nB\n10\n0\n20\n0\n30\n0\n";
const block_c_empty = "0\nBLOCK\n5\n52\n2\nC\n0\nENDBLK\n5\n53\n";

test "check: a well-formed file passes" {
    try expectDxf(mini(line_b, ins_b, block_c_empty), null);
}

test "check: a repeated handle fails" {
    try expectDxf(mini(line_b, "0\nLINE\n5\n60\n8\n0\n10\n0\n20\n0\n11\n1\n21\n1\n", block_c_empty), "repeats handle 60");
}

test "check: an unresolved owner reference fails" {
    try expectDxf(mini(line_b, "0\nINSERT\n5\n70\n330\nABC\n8\n0\n2\nB\n", block_c_empty), "names handle ABC");
}

test "check: a non-finite coordinate fails" {
    try expectDxf(mini(line_b, "0\nLINE\n5\n71\n8\n0\n10\nnan\n20\n0\n11\n1\n21\n1\n", block_c_empty), "is not finite");
}

test "check: a missing insert target fails" {
    try expectDxf(mini(line_b, "0\nINSERT\n5\n70\n8\n0\n2\nNOPE\n", block_c_empty), "which BLOCKS lacks");
}

test "check: a block cycle fails" {
    try expectDxf(mini("0\nINSERT\n5\n61\n8\n0\n2\nC\n", ins_b, "0\nBLOCK\n5\n52\n2\nC\n0\nINSERT\n5\n54\n8\n0\n2\nB\n0\nENDBLK\n5\n53\n"), "(cycle)");
}

test "check: a zero insert scale fails" {
    try expectDxf(mini(line_b, "0\nINSERT\n5\n70\n8\n0\n2\nB\n41\n0\n", block_c_empty), "zero scale");
}

test "check: an undefined layer fails" {
    try expectDxf(mini(line_b, "0\nLINE\n5\n71\n8\nGHOST\n10\n0\n20\n0\n11\n1\n21\n1\n", block_c_empty), "which the LAYER table lacks");
}

test "check: a 3DSOLID without an ASM_Data record fails" {
    try expectDxf(mini(line_b, "0\n3DSOLID\n5\n80\n8\n0\n100\nAcDbModelerGeometry\n290\n1\n", block_c_empty), "has 0 ASM_Data records");
}

test "check: polyface index above the vertex count fails" {
    const pf = "0\nPOLYLINE\n5\n90\n8\n0\n70\n64\n71\n3\n72\n1\n" ++
        "0\nVERTEX\n5\n91\n8\n0\n10\n0\n20\n0\n30\n0\n70\n192\n" ++
        "0\nVERTEX\n5\n92\n8\n0\n10\n1\n20\n0\n30\n0\n70\n192\n" ++
        "0\nVERTEX\n5\n93\n8\n0\n10\n0\n20\n1\n30\n0\n70\n192\n" ++
        "0\nVERTEX\n5\n94\n8\n0\n10\n0\n20\n0\n30\n0\n70\n128\n71\n1\n72\n2\n73\n4\n" ++
        "0\nSEQEND\n5\n95\n8\n0\n";
    try expectDxf(mini(line_b, pf, block_c_empty), "above the 3 vertices");
}

test "check: a POLYLINE with no SEQEND fails" {
    try expectDxf(mini(line_b, "0\nPOLYLINE\n5\n90\n8\n0\n70\n8\n0\nVERTEX\n5\n91\n8\n0\n10\n0\n20\n0\n", block_c_empty), "has no SEQEND");
}

test "check: HANDSEED at or below a handle fails" {
    const t = comptime blk: {
        const s = mini(line_b, ins_b, block_c_empty);
        var buf: [s.len]u8 = undefined;
        @memcpy(&buf, s);
        const i = std.mem.indexOf(u8, s, "FFFF").?;
        @memcpy(buf[i .. i + 4], "0010");
        const out = buf;
        break :blk out;
    };
    try expectDxf(&t, "is not above the highest handle");
}

test "check: memoized expansion counts nested placements" {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var r = Report{ .a = a, .doc = "t" };
    var d = try Dxf.init(a, &r);
    // B holds 1 line. C holds 3 inserts of B. Model space holds 2 inserts of C and 1 of B.
    // Model space then places B 7 times. Its flattened entities are 3 inserts + 2 * (3 inserts + 3 lines) + 1 line.
    const c3 = "0\nBLOCK\n5\n52\n2\nC\n" ++
        "0\nINSERT\n5\n54\n8\n0\n2\nB\n0\nINSERT\n5\n55\n8\n0\n2\nB\n0\nINSERT\n5\n56\n8\n0\n2\nB\n41\n-1\n" ++
        "0\nENDBLK\n5\n53\n";
    const model = "0\nINSERT\n5\n70\n8\n0\n2\nC\n0\nINSERT\n5\n71\n8\n0\n2\nC\n0\nINSERT\n5\n72\n8\nOFF\n2\nB\n42\n2\n";
    try d.parse(mini(line_b, model, c3));
    try testing.expectEqual(@as(u64, 0), r.fails);
    try testing.expect(std.mem.indexOf(u8, r.out.items, "t\tmodel_flat_entities\t16\n") != null);
    try testing.expectEqual(@as(u64, 7), d.blocks.items[d.block_index.get("b").?].model_mult);
    try testing.expectEqual(@as(u64, 2), d.blocks.items[d.block_index.get("c").?].model_mult);
    try testing.expectEqual(@as(u64, 1), d.mirrored_inserts);
    try testing.expectEqual(@as(u64, 1), d.nonuniform_inserts);
    try testing.expectEqual(@as(u64, 1), d.hidden_layer_entities);
    // C places B through shown INSERTs, so the INSERT on layer OFF leaves B shown.
    try testing.expect(d.blocks.items[d.block_index.get("b").?].shown);
}

test "check: a block placed only through hidden INSERTs is hidden in the DXF view" {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var r = Report{ .a = a, .doc = "t" };
    var d = try Dxf.init(a, &r);
    // Model space places C with group 60 = 1 and B on the hidden layer OFF. C places B.
    const c1 = "0\nBLOCK\n5\n52\n2\nC\n0\nINSERT\n5\n54\n8\n0\n2\nB\n0\nENDBLK\n5\n53\n";
    const model = "0\nINSERT\n5\n70\n8\n0\n60\n1\n2\nC\n0\nINSERT\n5\n72\n8\nOFF\n2\nB\n";
    try d.parse(mini(line_b, model, c1));
    try testing.expectEqual(@as(u64, 0), r.fails);
    const b = d.block_index.get("b").?;
    try testing.expectEqual(@as(u64, 2), d.blocks.items[b].model_mult);
    try testing.expect(!d.blocks.items[b].shown);
    try testing.expect(!d.blocks.items[d.block_index.get("c").?].shown);
    try testing.expect(d.viewHidden(.{ .container = b, .hidden = null, .line = 0, .polyface = true }));
    try testing.expect(!d.viewHidden(.{ .container = Dxf.model, .hidden = false, .line = 0, .polyface = true }));
}

fn runDiag(stderr_text: []const u8, census_text: ?[]const u8, require: bool) !struct { fails: u64, out: []const u8 } {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var r = Report{ .a = a, .doc = "t" };
    var c = Census{};
    if (census_text) |ct| try c.parse(a, &r, ct);
    try checkDiagnostics(a, &r, stderr_text, if (census_text != null) &c else null, null, .{ .require = require });
    return .{ .fails = r.fails, .out = try testing.allocator.dupe(u8, r.out.items) };
}

fn expectDiag(stderr_text: []const u8, census_text: ?[]const u8, want_fail: ?[]const u8) !void {
    const res = try runDiag(stderr_text, census_text, true);
    defer testing.allocator.free(res.out);
    if (want_fail) |w| {
        if (std.mem.indexOf(u8, res.out, w) == null) {
            std.debug.print("expected a failure containing '{s}', got:\n{s}\n", .{ w, res.out });
            return error.TestExpectedFailure;
        }
    } else if (res.fails != 0) {
        std.debug.print("expected no failure, got:\n{s}\n", .{res.out});
        return error.TestUnexpectedFailure;
    }
}

const census_ok =
    \\{"record":"header","schema":"vwx-census/1","file_sha256":"aa","stream_sha256":"bb","stream_bytes":100000,"decode_complete":true}
    \\{"record":"owner","offset":1000,"td":84,"status":"ok","instances":2,"selected":{"count":2,"offsets":[1000,1100]}}
    \\{"record":"owner","offset":2000,"td":24,"status":"ok","instances":0,"place":"definition","place_offset":900,"selected":{"count":1,"offsets":[2000]}}
    \\{"record":"owner","offset":3000,"td":24,"status":"ok","instances":5,"selected":{"count":1,"offsets":[3000]}}
    \\
;

const row_fb = "{\"schema\":\"vwx-export/1\",\"kind\":\"object\",\"source_offset\":1000,\"source_ref\":7,\"node_type\":84,\"layer\":\"A\",\"class\":null,\"hidden\":true,\"hidden_source\":\"layer\",\"status\":\"fallback\",\"reason\":\"missing_topology\",\"detail\":\"csg_curved_face_no_wire\",\"representation\":\"wire\",\"placements\":2}\n";
const row_om = "{\"schema\":\"vwx-export/1\",\"kind\":\"object\",\"source_offset\":3000,\"source_ref\":null,\"node_type\":24,\"layer\":\"A\",\"class\":\"C\",\"hidden\":false,\"hidden_source\":null,\"status\":\"omitted\",\"reason\":\"missing_decoder\",\"detail\":\"td24_profile_unread\",\"representation\":null,\"placements\":null}\n";
const sum_ok = "{\"schema\":\"vwx-export/1\",\"kind\":\"summary\",\"exact\":0,\"fallback\":1,\"omitted\":1,\"alternate\":0,\"unreached\":1,\"metadata\":4,\"alternate_2d\":0,\"input_sha256\":\"aa\",\"stream_sha256\":\"bb\",\"by_node_type\":{\"84\":{\"exact\":0,\"fallback\":1,\"omitted\":0,\"alternate\":0,\"unreached\":0},\"24\":{\"exact\":0,\"fallback\":0,\"omitted\":1,\"alternate\":0,\"unreached\":1}}}\n";

test "diag: rows and summary that account for every census owner pass" {
    try expectDiag(row_fb ++ row_ur ++ row_om ++ sum_ok ++ "timings  single run\n", census_ok, null);
}

test "diag: a td85 fallback row passes beside the census owners, and the summary counts it outside the census" {
    const r = "{\"schema\":\"vwx-export/1\",\"kind\":\"object\",\"source_offset\":4000,\"source_ref\":null,\"node_type\":85,\"layer\":\"A\",\"class\":null,\"hidden\":false,\"hidden_source\":null,\"status\":\"fallback\",\"reason\":\"missing_decoder\",\"detail\":\"brep_cached_mesh\",\"representation\":\"mesh\",\"placements\":1}\n";
    const s = "{\"schema\":\"vwx-export/1\",\"kind\":\"summary\",\"exact\":0,\"fallback\":2,\"omitted\":1,\"alternate\":0,\"unreached\":1,\"metadata\":4,\"alternate_2d\":0,\"input_sha256\":\"aa\",\"stream_sha256\":\"bb\",\"by_node_type\":{\"84\":{\"exact\":0,\"fallback\":1,\"omitted\":0,\"alternate\":0,\"unreached\":0},\"24\":{\"exact\":0,\"fallback\":0,\"omitted\":1,\"alternate\":0,\"unreached\":1},\"85\":{\"exact\":0,\"fallback\":1,\"omitted\":0,\"alternate\":0,\"unreached\":0}}}\n";
    try expectDiag(row_fb ++ row_ur ++ row_om ++ r ++ s ++ "timings  single run\n", census_ok, null);
    // A summary that counts the td85 row under td84 fails the td84 census total.
    const s2 = "{\"schema\":\"vwx-export/1\",\"kind\":\"summary\",\"exact\":0,\"fallback\":2,\"omitted\":1,\"alternate\":0,\"unreached\":1,\"metadata\":4,\"alternate_2d\":0,\"input_sha256\":\"aa\",\"stream_sha256\":\"bb\",\"by_node_type\":{\"84\":{\"exact\":0,\"fallback\":2,\"omitted\":0,\"alternate\":0,\"unreached\":0},\"24\":{\"exact\":0,\"fallback\":0,\"omitted\":1,\"alternate\":0,\"unreached\":1}}}\n";
    try expectDiag(row_fb ++ row_ur ++ row_om ++ r ++ s2 ++ "timings  single run\n", census_ok, "td 84: summary accounts for 2 outer owners, and the census holds 1");
}

test "diag: a missing summary fails under require" {
    try expectDiag(row_fb, census_ok, "complete-default evidence is missing");
}

test "diag: an omission without a missing-source reason fails" {
    const r ="{\"schema\":\"vwx-export/1\",\"kind\":\"object\",\"source_offset\":3000,\"source_ref\":null,\"node_type\":24,\"layer\":\"A\",\"class\":\"C\",\"hidden\":false,\"hidden_source\":null,\"status\":\"omitted\",\"reason\":\"dxf_has_mapping\",\"detail\":\"x\",\"representation\":null,\"placements\":null}\n";
    try expectDiag(row_fb ++ r ++ sum_ok, census_ok, "names no missing decoder");
}

test "diag: a fallback without a representation fails" {
    const r = "{\"schema\":\"vwx-export/1\",\"kind\":\"object\",\"source_offset\":1000,\"source_ref\":7,\"node_type\":84,\"layer\":\"A\",\"class\":null,\"hidden\":false,\"hidden_source\":null,\"status\":\"fallback\",\"reason\":null,\"detail\":null,\"representation\":null,\"placements\":2}\n";
    try expectDiag(r ++ row_om ++ sum_ok, census_ok, "fallback with no representation kind");
}

test "diag: a row for a CSG operand fails" {
    const r = "{\"schema\":\"vwx-export/1\",\"kind\":\"object\",\"source_offset\":1100,\"source_ref\":null,\"node_type\":24,\"layer\":\"A\",\"class\":null,\"hidden\":false,\"hidden_source\":null,\"status\":\"omitted\",\"reason\":\"missing_decoder\",\"detail\":\"x\",\"representation\":null,\"placements\":null}\n";
    try expectDiag(row_fb ++ row_om ++ r ++ sum_ok, census_ok, "is an operand of outer owner 1000");
}

test "diag: totals that differ from the census fail" {
    const s = "{\"schema\":\"vwx-export/1\",\"kind\":\"summary\",\"exact\":5,\"fallback\":1,\"omitted\":1,\"alternate\":0,\"unreached\":1,\"metadata\":4,\"alternate_2d\":0,\"input_sha256\":\"aa\",\"stream_sha256\":\"bb\",\"by_node_type\":{\"84\":{\"exact\":0,\"fallback\":1,\"omitted\":0,\"alternate\":0,\"unreached\":0},\"24\":{\"exact\":5,\"fallback\":0,\"omitted\":1,\"alternate\":0,\"unreached\":1}}}\n";
    try expectDiag(row_fb ++ row_om ++ s, census_ok, "and the census holds 3");
}

test "diag: placements above the census routes fail" {
    const r = "{\"schema\":\"vwx-export/1\",\"kind\":\"object\",\"source_offset\":1000,\"source_ref\":7,\"node_type\":84,\"layer\":\"A\",\"class\":null,\"hidden\":false,\"hidden_source\":null,\"status\":\"fallback\",\"reason\":null,\"detail\":null,\"representation\":\"wire\",\"placements\":3}\n";
    try expectDiag(r ++ row_om ++ sum_ok, census_ok, "exceed the 2 design-layer routes");
}

test "diag: a hidden row without hidden_source fails" {
    const r = "{\"schema\":\"vwx-export/1\",\"kind\":\"object\",\"source_offset\":1000,\"source_ref\":7,\"node_type\":84,\"layer\":\"A\",\"class\":null,\"hidden\":true,\"hidden_source\":null,\"status\":\"fallback\",\"reason\":null,\"detail\":null,\"representation\":\"wire\",\"placements\":2}\n";
    try expectDiag(r ++ row_om ++ sum_ok, census_ok, "hidden_source is not layer");
}

test "diag: a second row for one offset fails" {
    try expectDiag(row_fb ++ row_fb ++ row_om ++ sum_ok, census_ok, "second row for this source_offset");
}

test "diag: a row after the summary fails" {
    try expectDiag(row_fb ++ sum_ok ++ row_om, census_ok, "follow the summary row");
}

test "diag: a summary hash that differs from the census fails" {
    const s = comptime blk: {
        var buf: [sum_ok.len]u8 = undefined;
        @memcpy(&buf, sum_ok);
        const i = std.mem.indexOf(u8, sum_ok, "\"input_sha256\":\"aa\"").?;
        buf[i + 16] = 'c';
        const out = buf;
        break :blk out;
    };
    try expectDiag(row_fb ++ row_om ++ &s, census_ok, "input_sha256 differs");
}

const row_ur = "{\"schema\":\"vwx-export/1\",\"kind\":\"object\",\"source_offset\":2000,\"source_ref\":null,\"node_type\":24,\"layer\":null,\"class\":null,\"hidden\":false,\"hidden_source\":null,\"class_hidden\":null,\"status\":\"unreached\",\"reason\":null,\"detail\":\"definition 900: unplaced_definition\",\"representation\":null,\"placements\":0}\n";
const row_gr = "{\"schema\":\"vwx-export/1\",\"kind\":\"graphic\",\"source_offset\":5000,\"source_ref\":null,\"node_type\":13,\"layer\":\"A\",\"class\":null,\"hidden\":false,\"hidden_source\":null,\"class_hidden\":null,\"status\":\"omitted\",\"reason\":\"missing_dxf_mapping\",\"detail\":\"td13\",\"representation\":null,\"placements\":1}\n";
const diag_vis = "{\"schema\":\"vwx-export/1\",\"kind\":\"diagnostic\",\"code\":\"view_visibility_undecoded\",\"source_offset\":0,\"node_type\":0,\"reason\":null,\"detail\":\"saved views and viewport class overrides\"}\n";
const diag_deg = "{\"schema\":\"vwx-export/1\",\"kind\":\"diagnostic\",\"code\":\"degenerate_transform\",\"source_offset\":6000,\"node_type\":15,\"reason\":\"missing_placement\",\"detail\":\"axis_below_1e-9\"}\n";
const sum_kinds = "{\"schema\":\"vwx-export/1\",\"kind\":\"summary\",\"exact\":0,\"fallback\":1,\"omitted\":1,\"alternate\":0,\"unreached\":1,\"owners\":3,\"graphic_unmapped\":1,\"metadata\":4,\"alternate_2d\":0,\"by_node_type\":{\"84\":{\"owners\":1,\"exact\":0,\"fallback\":1,\"omitted\":0,\"alternate\":0,\"unreached\":0},\"24\":{\"owners\":2,\"exact\":0,\"fallback\":0,\"omitted\":1,\"alternate\":0,\"unreached\":1}},\"diagnostics\":{\"degenerate_transform\":1,\"view_visibility_undecoded\":1,\"missing_ref\":0},\"input_sha256\":\"aa\",\"stream_sha256\":\"bb\"}\n";
const rows_kinds = row_fb ++ row_ur ++ row_om ++ row_gr ++ diag_vis ++ diag_deg;

/// `s` with the first `from` replaced by `to`.
fn swap(comptime s: []const u8, comptime from: []const u8, comptime to: []const u8) []const u8 {
    @setEvalBranchQuota(100_000);
    const i = comptime std.mem.indexOf(u8, s, from).?;
    return s[0..i] ++ to ++ s[i + from.len ..];
}

test "diag: unreached, graphic and diagnostic rows that match the summary pass" {
    try expectDiag(rows_kinds ++ sum_kinds, census_ok, null);
}

test "diag: an unreached row for an owner with census routes fails" {
    const r = comptime swap(swap(row_ur, "2000", "3000"), "\"layer\":null", "\"layer\":\"A\"");
    try expectDiag(row_fb ++ r ++ row_gr ++ diag_vis ++ diag_deg ++ sum_kinds, census_ok, "the production census counts 5 design-layer routes");
}

test "diag: an unreached hidden_layer or hidden_class row for an owner with census routes passes, and the summary counts it" {
    const census = comptime swap(census_ok, "\"instances\":5,", "\"instances\":5,\"place\":\"design_layer\",\"place_offset\":800,");
    const sum = comptime swap(swap(swap(sum_kinds, "\"omitted\":1,\"alternate\":0,\"unreached\":1,", "\"omitted\":0,\"alternate\":0,\"unreached\":2,"), "\"omitted\":1,\"alternate\":0,\"unreached\":1}", "\"omitted\":0,\"alternate\":0,\"unreached\":2}"), "\"graphic_unmapped\":1", "\"graphic_unmapped\":1");
    inline for (.{ "hidden_layer", "hidden_class" }) |cause| {
        const r = comptime swap(swap(swap(row_ur, "2000", "3000"), "\"layer\":null", "\"layer\":\"A\""), "definition 900: unplaced_definition", "design_layer 800: " ++ cause);
        try expectDiag(row_fb ++ row_ur ++ r ++ row_gr ++ diag_vis ++ diag_deg ++ sum, census, null);
    }
    const r = comptime swap(swap(swap(row_ur, "2000", "3000"), "\"layer\":null", "\"layer\":\"A\""), "definition 900: unplaced_definition", "design_layer 800: layer_not_exported");
    try expectDiag(row_fb ++ row_ur ++ r ++ row_gr ++ diag_vis ++ diag_deg ++ sum, census, "the production census counts 5 design-layer routes");
}

test "diag: an unreached row with placements fails" {
    try expectDiag(row_fb ++ comptime swap(row_ur, "\"placements\":0", "\"placements\":2") ++ row_om ++ row_gr ++ diag_vis ++ diag_deg ++ sum_kinds, census_ok, "unreached with 2 placements");
}

test "diag: summary unreached that differs from the census routes fails" {
    const s = "{\"schema\":\"vwx-export/1\",\"kind\":\"summary\",\"exact\":1,\"fallback\":1,\"omitted\":1,\"alternate\":0,\"unreached\":0,\"metadata\":4,\"alternate_2d\":0,\"input_sha256\":\"aa\",\"stream_sha256\":\"bb\",\"by_node_type\":{\"84\":{\"exact\":0,\"fallback\":1,\"omitted\":0,\"alternate\":0,\"unreached\":0},\"24\":{\"exact\":1,\"fallback\":0,\"omitted\":1,\"alternate\":0,\"unreached\":0}}}\n";
    try expectDiag(row_fb ++ row_om ++ s, census_ok, "1 outer owners without a design-layer route");
}

// Review fa128d77 B1: core 6c621562 counted unreached owners in the summary and wrote no row.

test "B1: a summary unreached count without unreached rows fails" {
    try expectDiag(row_fb ++ row_om ++ sum_ok, census_ok, "census owner at 2000 td 24 has no design-layer route, and no unreached row names it");
    try expectDiag(row_fb ++ row_om ++ sum_ok, census_ok, "summary unreached 1, and 0 unreached object rows exist");
}

test "B1: a census owner without a route whose row is not unreached fails" {
    const r = comptime swap(swap(row_om, "3000", "2000"), "\"layer\":\"A\"", "\"layer\":null");
    try expectDiag(row_fb ++ r ++ sum_ok, census_ok, "census owner at 2000 td 24 has no design-layer route, and its row is 'omitted'");
}

test "B1: an unreached row for one owner leaves another owner without a route uncovered" {
    const c = comptime swap(census_ok, "{\"record\":\"owner\",\"offset\":3000", "{\"record\":\"owner\",\"offset\":2500,\"td\":24,\"status\":\"ok\",\"instances\":0,\"place\":\"definition\",\"place_offset\":900,\"selected\":{\"count\":1,\"offsets\":[2500]}}\n{\"record\":\"owner\",\"offset\":3000");
    try expectDiag(row_fb ++ row_ur ++ row_om ++ sum_ok, c, "census owner at 2500 td 24 has no design-layer route, and no unreached row names it");
}

// Core 548d8cda keeps alternate rows, detail component_group, in the row list. writeReport
// writes no line for them, and the summary alternate field counts them.
test "B1: an alternate row written as a stderr line fails" {
    const r = comptime swap(swap(row_ur, "\"unreached\"", "\"alternate\""), "definition 900: unplaced_definition", "component_group");
    try expectDiag(row_fb ++ r ++ row_om ++ sum_ok, census_ok, "row at 2000: status 'alternate' is not fallback, omitted or unreached");
}

test "B1: an unreached row with the bare place as detail fails" {
    try expectDiag(row_fb ++ comptime swap(row_ur, "definition 900: unplaced_definition", "definition") ++ row_om ++ sum_ok, census_ok, "unreached detail 'definition' is not '<place> <offset>: <cause>'");
}

test "B1: an unreached row with an unknown cause fails" {
    try expectDiag(row_fb ++ comptime swap(row_ur, "unplaced_definition", "orphan") ++ row_om ++ sum_ok, census_ok, "unreached detail 'definition 900: orphan' is not");
}

test "B1: an unreached row in another place than the census fails" {
    const r = comptime swap(row_ur, "definition 900: unplaced_definition", "design_layer 900: not_walked");
    try expectDiag(row_fb ++ r ++ row_om ++ sum_ok, census_ok, "row at 2000: unreached in 'design_layer', and the census place is 'definition'");
}

test "B1: an unreached row with another place offset than the census fails" {
    const r = comptime swap(row_ur, "definition 900: ", "definition 950: ");
    try expectDiag(row_fb ++ r ++ row_om ++ sum_ok, census_ok, "row at 2000: unreached in definition 950, and the census place_offset is 900");
}

test "B1: unplaced_definition on a design layer fails" {
    const r = comptime swap(row_ur, "definition 900: ", "design_layer 900: ");
    try expectDiag(row_fb ++ r ++ row_om ++ sum_ok, census_ok, "row at 2000: unplaced_definition, and the place is 'design_layer'");
}

test "B1: layer_not_exported in a definition fails" {
    const r = comptime swap(row_ur, "unplaced_definition", "layer_not_exported");
    try expectDiag(row_fb ++ r ++ row_om ++ sum_ok, census_ok, "row at 2000: layer_not_exported, and the place is 'definition'");
}

test "B1: no_place with a place node fails" {
    const r = comptime swap(row_ur, "unplaced_definition", "no_place");
    try expectDiag(row_fb ++ r ++ row_om ++ sum_ok, census_ok, "no_place is the cause of an owner without a place node");
}

test "B1: a nodeless place with an offset fails" {
    const r = comptime swap(row_ur, "definition 900: unplaced_definition", "none 900: no_place");
    try expectDiag(row_fb ++ r ++ row_om ++ sum_ok, census_ok, "unreached detail 'none 900: no_place' is not");
}

test "B1: an unreached row with null placements fails" {
    try expectDiag(row_fb ++ comptime swap(row_ur, "\"placements\":0", "\"placements\":null") ++ row_om ++ sum_ok, census_ok, "row at 2000: unreached, and placements is not 0");
}

test "B1: an unreached row for a census owner that is not ok fails" {
    const c = comptime swap(census_ok, "\"offset\":2000,\"td\":24,\"status\":\"ok\"", "\"offset\":2000,\"td\":24,\"status\":\"fault\"");
    try expectDiag(row_fb ++ row_ur ++ row_om ++ sum_ok, c, "row at 2000: unreached, and the census owner is not ok with a route count");
}

test "B1: by_node_type unreached on another td than the rows fails" {
    const s = comptime swap(swap(sum_ok, "\"84\":{\"exact\":0,\"fallback\":1,\"omitted\":0,\"alternate\":0,\"unreached\":0}", "\"84\":{\"exact\":0,\"fallback\":0,\"omitted\":0,\"alternate\":0,\"unreached\":1}"), "\"24\":{\"exact\":0,\"fallback\":0,\"omitted\":1,\"alternate\":0,\"unreached\":1}", "\"24\":{\"exact\":0,\"fallback\":1,\"omitted\":1,\"alternate\":0,\"unreached\":0}");
    try expectDiag(row_fb ++ row_ur ++ row_om ++ s, census_ok, "summary: by_node_type 84 unreached is 1, and 0 unreached rows have td 84");
}

test "diag: a graphic row of an outer 3D type fails" {
    try expectDiag(row_fb ++ row_ur ++ row_om ++ comptime swap(row_gr, "\"node_type\":13", "\"node_type\":24") ++ diag_vis ++ diag_deg ++ sum_kinds, census_ok, "td 24 is an outer 3D type");
}

test "diag: a graphic row with another reason fails" {
    try expectDiag(row_fb ++ row_ur ++ row_om ++ comptime swap(row_gr, "missing_dxf_mapping", "missing_decoder") ++ diag_vis ++ diag_deg ++ sum_kinds, census_ok, "a graphic row is omitted with missing_dxf_mapping");
}

test "diag: graphic rows that differ from graphic_unmapped fail" {
    try expectDiag(rows_kinds ++ comptime swap(sum_kinds, "\"graphic_unmapped\":1", "\"graphic_unmapped\":2"), census_ok, "graphic_unmapped differs from the 1 graphic rows");
}

test "diag: an unknown diagnostic code fails" {
    try expectDiag(rows_kinds ++ comptime swap(diag_deg, "degenerate_transform", "zero_scale") ++ sum_kinds, census_ok, "code 'zero_scale' is not a vwx-export/1 diagnostic code");
}

test "diag: a node diagnostic at offset 0 fails" {
    try expectDiag(row_fb ++ row_ur ++ row_om ++ row_gr ++ diag_vis ++ comptime swap(diag_deg, "6000", "0") ++ sum_kinds, census_ok, "source_offset 0 names no source node");
}

test "diag: a diagnostic without a detail fails" {
    try expectDiag(row_fb ++ row_ur ++ row_om ++ row_gr ++ diag_vis ++ comptime swap(diag_deg, "\"axis_below_1e-9\"", "null") ++ sum_kinds, census_ok, "no detail names the cause");
}

test "diag: diagnostic counts that differ from the summary fail" {
    try expectDiag(rows_kinds ++ diag_deg ++ sum_kinds, census_ok, "diagnostics degenerate_transform is 1, and 2 rows exist");
}

test "diag: a class-hidden row whose hidden_source names no class fails" {
    const r = comptime swap(row_om, "\"hidden\":false,\"hidden_source\":null", "\"hidden\":true,\"hidden_source\":\"layer\",\"class_hidden\":true");
    try expectDiag(row_fb ++ row_ur ++ r ++ row_gr ++ diag_vis ++ diag_deg ++ sum_kinds, census_ok, "class_hidden is true");
}

// Review fa128d77 B2: core 6c621562 counted empty targets and declined 2D nodes and wrote no row.

fn diagRow(comptime code: []const u8, comptime off: []const u8, comptime td: []const u8, comptime reason: []const u8, comptime detail: []const u8) []const u8 {
    return "{\"schema\":\"vwx-export/1\",\"kind\":\"diagnostic\",\"code\":\"" ++ code ++ "\",\"source_offset\":" ++ off ++ ",\"node_type\":" ++ td ++ ",\"reason\":" ++ reason ++ ",\"detail\":\"" ++ detail ++ "\"}\n";
}
/// The td15 at 6000 places the td16 definition at 900, which holds the td13 at 5000.
const diag_et = diagRow("empty_target", "6000", "15", "\"missing_dxf_mapping\"", "target 900 td16: unsupported_graphic td13:1");
const diag_ug = diagRow("unsupported_graphic", "5000", "13", "\"missing_dxf_mapping\"", "td13");
const diag_dec = diagRow("declined_2d", "8000", "10", "null", "text_outside_group");
const sum_et = swap(swap(sum_kinds, "\"missing_ref\":0}", "\"missing_ref\":0,\"empty_target\":1,\"unsupported_graphic\":1}"), "\"metadata\":4,", "\"metadata\":4,\"empty_targets\":1,\"declined_2d\":0,\"declined_text\":0,");
const sum_b2 = swap(swap(sum_kinds, "\"missing_ref\":0}", "\"missing_ref\":0,\"empty_target\":1,\"unsupported_graphic\":1,\"declined_2d\":1}"), "\"metadata\":4,", "\"metadata\":4,\"empty_targets\":1,\"declined_2d\":1,\"declined_text\":1,");
const rows_et = rows_kinds ++ diag_et ++ diag_ug;

test "B2: empty_target, unsupported_graphic and declined_2d rows that match the summary pass" {
    try expectDiag(comptime rows_et ++ diag_dec ++ sum_b2, census_ok, null);
}

test "B2: an empty_target row bound to the stream passes" {
    try expectStream(comptime rows_et ++ sum_et, &nodes_kinds, true, null);
}

test "B2: a records_only empty_target with reason null passes" {
    const s = comptime swap(sum_et, ",\"unsupported_graphic\":1}", "}");
    try expectDiag(comptime rows_kinds ++ diagRow("empty_target", "6000", "15", "null", "target 900 td16: records_only") ++ s, census_ok, null);
}

test "B2: a summary empty_targets count without empty_target rows fails" {
    const s = comptime swap(sum_kinds, "\"metadata\":4,", "\"metadata\":4,\"empty_targets\":3,");
    try expectDiag(rows_kinds ++ s, census_ok, "summary: empty_targets differs from the 0 diagnostic rows that name each one");
}

test "B2: a summary declined_2d count without declined_2d rows fails" {
    const s = comptime swap(sum_kinds, "\"metadata\":4,", "\"metadata\":4,\"declined_2d\":26,\"declined_text\":2,");
    try expectDiag(rows_kinds ++ s, census_ok, "summary: declined_2d differs from the 0 diagnostic rows that name each one");
    try expectDiag(rows_kinds ++ s, census_ok, "summary: declined_text differs from the 0 diagnostic rows that name each one");
}

test "B2: declined_2d rows without the summary counts fail" {
    const s = comptime swap(sum_b2, "\"declined_2d\":1,\"declined_text\":1,", "");
    try expectDiag(comptime rows_et ++ diag_dec ++ s, census_ok, "summary: declined_2d is absent, and 1 diagnostic rows name one");
}

test "B2: declined_text that differs from the text_outside_group rows fails" {
    const s = comptime swap(sum_b2, "\"declined_text\":1,", "\"declined_text\":0,");
    try expectDiag(comptime rows_et ++ diag_dec ++ s, census_ok, "summary: declined_text differs from the 1 diagnostic rows");
}

test "B2: an empty_target on a definition node fails" {
    try expectDiag(comptime rows_kinds ++ swap(diag_et, "\"node_type\":15", "\"node_type\":16") ++ diag_ug ++ sum_et, census_ok, "diagnostic empty_target at 6000: node_type 16 is not a td15 instance or a td86 plug-in");
}

test "B2: a records_only empty_target with a reason fails" {
    const d = comptime diagRow("empty_target", "6000", "15", "\"missing_dxf_mapping\"", "target 900 td16: records_only");
    try expectDiag(comptime rows_kinds ++ d ++ swap(sum_et, ",\"unsupported_graphic\":1}", "}"), census_ok, "class records_only with reason 'missing_dxf_mapping', and the class takes reason 'null'");
}

test "B2: an unsupported_graphic empty_target with reason null fails" {
    try expectDiag(comptime rows_kinds ++ swap(diag_et, "\"missing_dxf_mapping\"", "null") ++ diag_ug ++ sum_et, census_ok, "class unsupported_graphic with reason 'null', and the class takes reason 'missing_dxf_mapping'");
}

test "B2: an empty_target detail without counts fails" {
    try expectDiag(comptime rows_kinds ++ swap(diag_et, " td13:1", "") ++ diag_ug ++ sum_et, census_ok, "diagnostic empty_target at 6000: the detail is not");
}

test "B2: a records_only detail with counts fails" {
    try expectDiag(comptime rows_kinds ++ swap(diag_et, "unsupported_graphic td13:1", "records_only td13:1") ++ diag_ug ++ sum_et, census_ok, "diagnostic empty_target at 6000: the detail is not");
}

test "B2: an empty_target count without an unsupported_graphic row fails" {
    try expectDiag(comptime rows_kinds ++ swap(diag_et, "td13:1", "td13:1 td14:2") ++ diag_ug ++ sum_et, census_ok, "empty_target details count 2 td14 graphic nodes, and no unsupported_graphic row has td 14");
}

test "B2: an unsupported_graphic row outside the empty_target counts fails" {
    try expectDiag(comptime rows_kinds ++ swap(diag_et, "td13:1", "td14:1") ++ diag_ug ++ sum_et, census_ok, "1 unsupported_graphic rows have td 13, and the empty_target details count 0");
}

test "B2: a td9 unsupported_graphic row with missing_dxf_mapping fails" {
    const u = comptime swap(diag_ug, "\"node_type\":13", "\"node_type\":9");
    try expectDiag(comptime rows_kinds ++ swap(diag_et, "td13:1", "td9:1") ++ u ++ sum_et, census_ok, "td 9 with reason 'missing_dxf_mapping', and the reason is missing_decoder");
}

test "B2: a second unsupported_graphic row for one node fails" {
    const s = comptime swap(sum_et, "\"unsupported_graphic\":1", "\"unsupported_graphic\":2");
    try expectDiag(comptime rows_et ++ diag_ug ++ s, census_ok, "diagnostic unsupported_graphic at 5000: a second row names this node");
}

test "B2: an unsupported_graphic row of an outer 3D type fails" {
    const u = comptime swap(diag_ug, "\"node_type\":13", "\"node_type\":84");
    try expectDiag(comptime rows_kinds ++ swap(diag_et, "td13:1", "td84:1") ++ u ++ sum_et, census_ok, "diagnostic unsupported_graphic at 5000: td 84 is an outer 3D type");
}

test "B2: an empty_target target that is not the stream node type fails" {
    try expectStream(comptime rows_et ++ sum_et, &comptime withNode(7, .{ .off = 900, .size = 100, .td = 31 }), true, "diagnostic empty_target at 6000: target 900 td16, and the stream node holds td 31");
}

test "B2: an empty_target target off the node chain fails" {
    try expectStream(comptime rows_kinds ++ swap(diag_et, "target 900", "target 950") ++ diag_ug ++ sum_et, &nodes_kinds, true, "the stream chain holds no node at target 950");
}

test "B2: an empty_target whose target holds a census owner with routes fails" {
    const c = comptime swap(census_ok, "\"offset\":3000,\"td\":24,\"status\":\"ok\",\"instances\":5,", "\"offset\":3000,\"td\":24,\"status\":\"ok\",\"instances\":5,\"place\":\"definition\",\"place_offset\":900,");
    try expectDiag(comptime rows_et ++ sum_et, c, "target 900 draws nothing, and census owner 3000 td 24 in it has 5 routes");
}

test "B2: a td86 empty_target that names another target fails" {
    const d = comptime swap(swap(diag_et, "\"node_type\":15", "\"node_type\":86"), "target 900 td16", "target 900 td86");
    try expectDiag(comptime rows_kinds ++ d ++ diag_ug ++ sum_et, census_ok, "a td86 plug-in names target 900, and a plug-in is its own target");
}

test "B2: a td15 empty_target that names a td86 target fails" {
    try expectDiag(comptime rows_kinds ++ swap(diag_et, "target 900 td16", "target 900 td86") ++ diag_ug ++ sum_et, census_ok, "target td 86, and a td15 places a td16");
}

test "B2: two empty_target rows with other counts for one target fail" {
    const d2 = comptime swap(swap(diag_et, "td13:1", "td13:2"), "6000", "6100");
    const s = comptime swap(swap(sum_et, "\"empty_target\":1", "\"empty_target\":2"), "\"empty_targets\":1", "\"empty_targets\":2");
    try expectDiag(comptime rows_et ++ d2 ++ s, census_ok, "diagnostic empty_target at 6100: target 900 has another class or other counts");
}

test "B2: a declined_2d row with an unknown cause fails" {
    try expectDiag(comptime rows_et ++ swap(diag_dec, "text_outside_group", "too_small") ++ swap(sum_b2, "\"declined_text\":1,", "\"declined_text\":0,"), census_ok, "detail 'too_small' is not a Complete.Declined cause");
}

test "B2: a declined_2d writer choice with missing_topology fails" {
    const d = comptime diagRow("declined_2d", "8000", "2", "\"missing_topology\"", "zero_length");
    try expectDiag(comptime rows_et ++ d ++ swap(sum_b2, "\"declined_text\":1,", "\"declined_text\":0,"), census_ok, "zero_length with reason 'missing_topology', and the cause takes reason 'null'");
}

test "B2: a declined_2d unread point with reason null fails" {
    const d = comptime diagRow("declined_2d", "8000", "17", "null", "point_size");
    try expectDiag(comptime rows_et ++ d ++ swap(sum_b2, "\"declined_text\":1,", "\"declined_text\":0,"), census_ok, "point_size with reason 'null', and the cause takes reason 'missing_topology'");
}

test "B2: text_outside_group on a line fails" {
    try expectDiag(comptime rows_et ++ swap(diag_dec, "\"node_type\":10", "\"node_type\":2") ++ sum_b2, census_ok, "diagnostic declined_2d at 8000: text_outside_group on td 2");
}

test "B2: a declined_2d row on a 3D type fails" {
    const d = comptime diagRow("declined_2d", "8000", "40", "null", "zero_length");
    try expectDiag(comptime rows_et ++ d ++ swap(sum_b2, "\"declined_text\":1,", "\"declined_text\":0,"), census_ok, "diagnostic declined_2d at 8000: td 40 is not a 2D type that the walk writes");
}

test "B2: point_size on a 120-byte td17 node fails" {
    const d = comptime diagRow("declined_2d", "5000", "17", "\"missing_topology\"", "point_size");
    try expectStream(comptime rows_kinds ++ d ++ swap(swap(sum_kinds, "\"missing_ref\":0}", "\"missing_ref\":0,\"declined_2d\":1}"), "\"metadata\":4,", "\"metadata\":4,\"declined_2d\":1,"), &comptime withNode(4, .{ .off = 5000, .size = 120, .td = 17 }), true, "diagnostic declined_2d at 5000: point_size, and the td17 node holds 120 bytes");
}

// Review fa128d77 B5: core 6c621562 wrote faceted_solid rows that named no facet source or deviation.

const row_fs = swap(swap(row_fb, "\"detail\":\"csg_curved_face_no_wire\",\"representation\":\"wire\"", "\"detail\":\"" ++ faceted_details[0] ++ "\",\"representation\":\"faceted_solid\""), "missing_topology", "missing_decoder");

test "B5: a faceted_solid row with its facet source and deviation passes" {
    try expectDiag(comptime row_fs ++ row_ur ++ row_om ++ row_gr ++ diag_vis ++ diag_deg ++ sum_kinds, census_ok, null);
}

test "B5: a faceted_solid row with a spline_solid decline reason passes" {
    const r = comptime swap(row_fs, faceted_details[0], faceted_details[0] ++ spline_declined ++ "cylinder_whole");
    try expectDiag(r ++ row_ur ++ row_om ++ row_gr ++ diag_vis ++ diag_deg ++ sum_kinds, census_ok, null);
}

test "B5: a faceted_solid row with an empty spline_solid decline reason fails" {
    const r = comptime swap(row_fs, faceted_details[0], faceted_details[0] ++ spline_declined);
    try expectDiag(r ++ row_ur ++ row_om ++ row_gr ++ diag_vis ++ diag_deg ++ sum_kinds, census_ok, "names no facet source or deviation");
}

test "B5: a faceted_solid row with another suffix fails" {
    const r = comptime swap(row_fs, faceted_details[0], faceted_details[0] ++ "; extra");
    try expectDiag(r ++ row_ur ++ row_om ++ row_gr ++ diag_vis ++ diag_deg ++ sum_kinds, census_ok, "names no facet source or deviation");
}

test "B5: a faceted_solid row with the fdaf5984 detail fails" {
    const r = comptime swap(row_fs, faceted_details[0], "curved_faces_tessellated");
    try expectDiag(r ++ row_ur ++ row_om ++ row_gr ++ diag_vis ++ diag_deg ++ sum_kinds, census_ok, "row at 1000: faceted_solid detail 'curved_faces_tessellated' names no facet source or deviation");
}

test "B5: a faceted_solid row with a stated deviation of zero fails" {
    const r = comptime swap(row_fs, "deviation=unknown", "deviation=0");
    try expectDiag(r ++ row_ur ++ row_om ++ row_gr ++ diag_vis ++ diag_deg ++ sum_kinds, census_ok, "names no facet source or deviation");
}

test "B5: a tessellated detail on a wire row fails" {
    const r = comptime swap(row_fs, "\"representation\":\"faceted_solid\"", "\"representation\":\"wire\"");
    try expectDiag(r ++ row_ur ++ row_om ++ row_gr ++ diag_vis ++ diag_deg ++ sum_kinds, census_ok, "row at 1000: detail curved_faces_tessellated, and the representation is not faceted_solid");
}

test "B5: a faceted_solid row with another reason fails" {
    const r = comptime swap(row_fs, "missing_decoder", "missing_topology");
    try expectDiag(r ++ row_ur ++ row_om ++ row_gr ++ diag_vis ++ diag_deg ++ sum_kinds, census_ok, "row at 1000: faceted_solid with reason 'missing_topology'");
}

test "B5: a faceted_solid row on another node type fails" {
    const r = comptime swap(row_fs, "\"node_type\":84", "\"node_type\":24");
    try expectDiag(r ++ row_ur ++ row_om ++ row_gr ++ diag_vis ++ diag_deg ++ sum_kinds, census_ok, "row at 1000: faceted_solid on td 24");
}

test "check: a 3DSOLID with a linked SAB record passes, a truncated one fails" {
    // "ACIS BinaryFile" + "\x0e\x03End\x0e\x02of\x0e\x03ASM\x0d\x04data", 33 bytes.
    const hex = "414349532042696E61727946696C65" ++ "0E03456E640E026F660E0341534D0D0464617461";
    const solid = "0\n3DSOLID\n5\n80\n8\n0\n100\nAcDbModelerGeometry\n290\n1\n";
    const tail = "0\nSECTION\n2\nACDSDATA\n0\nACDSRECORD\n5\n81\n90\n1\n2\nAcDbDs::ID\n280\n10\n320\n80\n2\nASM_Data\n280\n15\n94\n";
    const good = comptime blk: {
        const s = mini(line_b, solid, block_c_empty);
        const cut = s.len - "0\nEOF\n".len;
        break :blk s[0..cut] ++ tail ++ "35\n310\n" ++ hex ++ "\n0\nENDSEC\n0\nEOF\n";
    };
    try expectDxf(good, null);
    const short = comptime blk: {
        const s = mini(line_b, solid, block_c_empty);
        const cut = s.len - "0\nEOF\n".len;
        break :blk s[0..cut] ++ tail ++ "15\n310\n" ++ hex[0..30] ++ "\n0\nENDSEC\n0\nEOF\n";
    };
    try expectDxf(short, "no end-of-data marker");
}

// ---------------------------------------------------------------------------
// diagnostic codes of src/export_report.zig at core f0de4ff3
// ---------------------------------------------------------------------------

test "diag: the old visibility_undecoded code fails" {
    try expectDiag(row_fb ++ row_ur ++ row_om ++ row_gr ++ comptime swap(diag_vis, "view_visibility_undecoded", "visibility_undecoded") ++ diag_deg ++ sum_kinds, census_ok, "code 'visibility_undecoded' is not a vwx-export/1 diagnostic code");
}

test "diag: a view diagnostic with a reason fails" {
    try expectDiag(row_fb ++ row_ur ++ row_om ++ row_gr ++ comptime swap(diag_vis, "\"reason\":null", "\"reason\":\"missing_decoder\"") ++ diag_deg ++ sum_kinds, census_ok, "view_visibility_undecoded: reason is set");
}

test "diag: a view diagnostic that names no saved views and viewport overrides fails" {
    try expectDiag(row_fb ++ row_ur ++ row_om ++ row_gr ++ comptime swap(diag_vis, "saved views and viewport class overrides", "class_visibility") ++ diag_deg ++ sum_kinds, census_ok, "does not name saved views and viewport overrides");
}

test "diag: a view diagnostic at a node offset fails" {
    try expectDiag(row_fb ++ row_ur ++ row_om ++ row_gr ++ comptime swap(diag_vis, "\"source_offset\":0", "\"source_offset\":6000") ++ diag_deg ++ sum_kinds, census_ok, "a document diagnostic names a source node");
}

test "diag: two view diagnostics fail" {
    try expectDiag(rows_kinds ++ diag_vis ++ comptime swap(sum_kinds, "\"view_visibility_undecoded\":1", "\"view_visibility_undecoded\":2"), census_ok, "2 view_visibility_undecoded rows");
}

test "diag: a diagnostics summary without a view diagnostic fails" {
    try expectDiag(row_fb ++ row_ur ++ row_om ++ row_gr ++ diag_deg ++ comptime swap(sum_kinds, "\"view_visibility_undecoded\":1", "\"view_visibility_undecoded\":0"), census_ok, "0 view_visibility_undecoded rows");
}

test "diag: a td9 graphic row with missing_decoder passes" {
    try expectDiag(row_fb ++ row_ur ++ row_om ++ comptime swap(swap(row_gr, "\"node_type\":13", "\"node_type\":9"), "missing_dxf_mapping", "missing_decoder") ++ diag_vis ++ diag_deg ++ sum_kinds, census_ok, null);
}

test "diag: a td9 graphic row with missing_dxf_mapping fails" {
    try expectDiag(row_fb ++ row_ur ++ row_om ++ comptime swap(row_gr, "\"node_type\":13", "\"node_type\":9") ++ diag_vis ++ diag_deg ++ sum_kinds, census_ok, "a td9 graphic row is omitted with missing_decoder");
}

const diag_cls = "{\"schema\":\"vwx-export/1\",\"kind\":\"diagnostic\",\"code\":\"class_visibility_unknown\",\"source_offset\":7000,\"node_type\":94,\"reason\":null,\"detail\":\"class 3 Walls. +182 holds 2, gray. DXF has no gray state\"}\n";
const sum_cls = swap(sum_kinds, "\"missing_ref\":0", "\"missing_ref\":0,\"class_visibility_unknown\":1");

test "diag: a gray class diagnostic passes" {
    try expectDiag(rows_kinds ++ diag_cls ++ sum_cls, census_ok, null);
}

test "diag: a class diagnostic with a class_visibility reason code passes" {
    try expectDiag(rows_kinds ++ comptime swap(diag_cls, "+182 holds 2, gray. DXF has no gray state", "class_visibility_value_unknown. +182 holds 5") ++ sum_cls, census_ok, null);
}

test "diag: a class diagnostic on another node type fails" {
    try expectDiag(rows_kinds ++ comptime swap(diag_cls, "\"node_type\":94", "\"node_type\":24") ++ sum_cls, census_ok, "node_type 24 is not the td94 class record");
}

test "diag: a class diagnostic with a reason fails" {
    try expectDiag(rows_kinds ++ comptime swap(diag_cls, "\"reason\":null", "\"reason\":\"missing_decoder\"") ++ sum_cls, census_ok, "class_visibility_unknown at 7000: reason is set");
}

test "diag: a class diagnostic that names no reason code fails" {
    try expectDiag(rows_kinds ++ comptime swap(diag_cls, "+182 holds 2, gray. DXF has no gray state", "unknown") ++ sum_cls, census_ok, "names no class with a class_visibility.reason code");
}

const surface_note = "b_surface faces 2 of 5 meshed with 40 points, deviation 0.004 mm exact. 1 faces over the point budget and 0 other faces as wire";
// src/complete_export.zig `Complete.surfaces` gives a meshed row the note deviation, so the row has a
// `world` key. Two identity occurrences give scale 1 and deviation_mm 0.004.
const row_sm_world = "{\"deviation_mm\":4e-3,\"scale_min\":1e0,\"scale_max\":1e0,\"bound\":\"composite\",\"mirrored\":0,\"nonuniform\":0,\"rounding_mm\":8.660254037844386e-7,\"classes\":[{\"count\":2,\"mirrored\":false,\"scale_min\":1e0,\"scale_max\":1e0,\"deviation_mm\":4e-3}]}";
const row_sm = swap(swap(swap(row_fb, "\"detail\":\"csg_curved_face_no_wire\"", "\"detail\":\"csg_curved_face_no_wire. " ++ surface_note ++ "\""), "\"representation\":\"wire\"", "\"representation\":\"wire+surface_mesh\""), "\"placements\":2}", "\"placements\":2,\"world\":" ++ row_sm_world ++ "}");
const diag_ref = "{\"schema\":\"vwx-export/1\",\"kind\":\"diagnostic\",\"code\":\"b_surface_refused\",\"source_offset\":1000,\"node_type\":84,\"reason\":\"missing_decoder\",\"detail\":\"XT face 3: periodic_unclamped\"}\n";
const diag_ref2 = "{\"schema\":\"vwx-export/1\",\"kind\":\"diagnostic\",\"code\":\"b_surface_refused\",\"source_offset\":1000,\"node_type\":84,\"reason\":\"missing_topology\",\"detail\":\"XT face 4: trimmed_loop_open\"}\n";
const diag_bud = "{\"schema\":\"vwx-export/1\",\"kind\":\"diagnostic\",\"code\":\"b_surface_mesh_budget\",\"source_offset\":1000,\"node_type\":84,\"reason\":null,\"detail\":\"XT face 5: the mesh within 0.01 mm needs more than 16384 grid points. 16384 is the face budget\"}\n";
const rows_surf_head = row_ur ++ row_om ++ row_gr ++ diag_vis ++ diag_deg;
const sum_surf = swap(swap(sum_kinds, "\"missing_ref\":0", "\"missing_ref\":0,\"b_surface_refused\":2,\"b_surface_mesh_budget\":1"), "\"graphic_unmapped\":1", "\"graphic_unmapped\":1,\"surface_faces\":2");

fn surf(comptime row: []const u8, comptime diags: []const u8, comptime sum: []const u8) []const u8 {
    return row ++ rows_surf_head ++ diags ++ sum;
}

test "diag: a surface mesh row with matching face diagnostics passes" {
    try expectDiag(comptime surf(row_sm, diag_ref ++ diag_ref2 ++ diag_bud, sum_surf), census_ok, null);
}

test "diag: a surface mesh deviation above 0.01 mm fails" {
    try expectDiag(comptime surf(swap(row_sm, "deviation 0.004", "deviation 0.02"), diag_ref ++ diag_ref2 ++ diag_bud, sum_surf), census_ok, "above the 0.01 mm tolerance");
}

test "diag: with --vw-acis=0 a surface mesh within 0.1 mm passes, and the 0.01 mm budget detail fails" {
    mesh_tolerance_mm = acis_off_face_tol_mm;
    defer mesh_tolerance_mm = 0.01;
    const row = comptime swap(row_sm, "deviation 0.004", "deviation 0.02");
    const bud = comptime swap(diag_bud, "within 0.01 mm", "within 0.1 mm");
    try expectDiag(comptime surf(row, diag_ref ++ diag_ref2 ++ bud, sum_surf), census_ok, null);
    try expectDiag(comptime surf(swap(row_sm, "deviation 0.004", "deviation 0.2"), diag_ref ++ diag_ref2 ++ bud, sum_surf), census_ok, "above the 0.1 mm tolerance");
    try expectDiag(comptime surf(row, diag_ref ++ diag_ref2 ++ diag_bud, sum_surf), census_ok, "the tolerance is not the run's mesh tolerance");
}

test "diag: meshed faces with a wire representation fail" {
    try expectDiag(comptime surf(swap(row_sm, "wire+surface_mesh", "wire"), diag_ref ++ diag_ref2 ++ diag_bud, sum_surf), census_ok, "and the representation is 'wire'");
}

test "diag: a surface_mesh representation without a note fails" {
    try expectDiag(comptime swap(row_fb, "\"representation\":\"wire\"", "\"representation\":\"surface_mesh\"") ++ rows_surf_head ++ sum_kinds, census_ok, "and no B-surface note in the detail");
}

test "diag: a note that does not parse fails" {
    try expectDiag(comptime surf(swap(row_sm, "faces 2 of 5", "faces two of 5"), diag_ref ++ diag_ref2 ++ diag_bud, sum_surf), census_ok, "the B-surface note in the detail does not parse");
}

test "diag: meshed and budget faces above the face count fail" {
    try expectDiag(comptime surf(swap(row_sm, "faces 2 of 5", "faces 5 of 5"), diag_ref ++ diag_ref2 ++ diag_bud, sum_surf), census_ok, "5 meshed and 1 over budget of 5 B-surface faces");
}

test "diag: a missing refused face diagnostic fails" {
    try expectDiag(comptime surf(row_sm, diag_ref ++ diag_bud, swap(sum_surf, "\"b_surface_refused\":2", "\"b_surface_refused\":1")), census_ok, "the note leaves 2 faces refused, and 1 b_surface_refused rows name the owner");
}

test "diag: a missing budget face diagnostic fails" {
    try expectDiag(comptime surf(row_sm, diag_ref ++ diag_ref2, swap(sum_surf, "\"b_surface_mesh_budget\":1", "\"b_surface_mesh_budget\":0")), census_ok, "the note counts 1 faces over budget, and 0 b_surface_mesh_budget rows");
}

test "diag: a note with refused faces and no face diagnostics fails" {
    try expectDiag(comptime surf(row_sm, "", swap(swap(sum_surf, "\"b_surface_mesh_budget\":1", "\"b_surface_mesh_budget\":0"), "\"b_surface_refused\":2", "\"b_surface_refused\":0")), census_ok, "no B-surface diagnostic names the owner");
}

test "diag: surface_faces that differ from the meshed faces fail" {
    try expectDiag(comptime surf(row_sm, diag_ref ++ diag_ref2 ++ diag_bud, swap(sum_surf, "\"surface_faces\":2", "\"surface_faces\":3")), census_ok, "surface_faces differs from the 2 meshed faces");
}

test "diag: an absent surface_faces with a note fails" {
    try expectDiag(comptime surf(row_sm, diag_ref ++ diag_ref2 ++ diag_bud, swap(sum_surf, ",\"surface_faces\":2", "")), census_ok, "surface_faces is absent, and 1 rows hold a B-surface note");
}

test "diag: a refused face with missing_dxf_mapping fails" {
    try expectDiag(comptime surf(row_sm, swap(diag_ref, "missing_decoder", "missing_dxf_mapping") ++ diag_ref2 ++ diag_bud, sum_surf), census_ok, "reason 'missing_dxf_mapping' is not missing_decoder or missing_topology");
}

test "diag: a refused face without an XT face detail fails" {
    try expectDiag(comptime surf(row_sm, swap(diag_ref, "XT face 3: periodic_unclamped", "periodic") ++ diag_ref2 ++ diag_bud, sum_surf), census_ok, "the detail is not 'XT face N: code'");
}

test "diag: a refused face on another node type fails" {
    try expectDiag(comptime surf(row_sm, swap(diag_ref, "\"node_type\":84", "\"node_type\":24") ++ diag_ref2 ++ diag_bud, sum_surf), census_ok, "node_type 24 is not a td84 CSG owner or td34 sweep");
}

test "diag: a refused face of an owner outside the census fails" {
    const x = comptime swap(diag_ref, "1000", "4000");
    try expectDiag(comptime surf(row_sm, diag_ref ++ diag_ref2 ++ diag_bud ++ x, swap(sum_surf, "\"b_surface_refused\":2", "\"b_surface_refused\":3")), census_ok, "the census holds no outer owner at this offset");
    try expectDiag(comptime surf(row_sm, diag_ref ++ diag_ref2 ++ diag_bud ++ x, swap(sum_surf, "\"b_surface_refused\":2", "\"b_surface_refused\":3")), census_ok, "B-surface diagnostics at 4000: no fallback or omitted object row names this owner");
}

test "diag: a face diagnostic of an unreached owner fails" {
    const x = comptime swap(diag_ref, "1000", "2000");
    try expectDiag(comptime surf(row_sm, diag_ref ++ diag_ref2 ++ diag_bud ++ x, swap(sum_surf, "\"b_surface_refused\":2", "\"b_surface_refused\":3")), census_ok, "B-surface diagnostics at 2000: no fallback or omitted object row names this owner");
}

test "diag: a budget face with missing_dxf_mapping fails" {
    try expectDiag(comptime surf(row_sm, diag_ref ++ diag_ref2 ++ swap(diag_bud, "\"reason\":null", "\"reason\":\"missing_dxf_mapping\""), sum_surf), census_ok, "reason 'missing_dxf_mapping', and the budget row writes reason null");
}

test "diag: a budget face with any reason fails" {
    try expectDiag(comptime surf(row_sm, diag_ref ++ diag_ref2 ++ swap(diag_bud, "\"reason\":null", "\"reason\":\"resource_limit\""), sum_surf), census_ok, "reason 'resource_limit', and the budget row writes reason null");
}

test "diag: a budget face with another tolerance fails" {
    try expectDiag(comptime surf(row_sm, diag_ref ++ diag_ref2 ++ swap(diag_bud, "within 0.01 mm", "within 0.02 mm"), sum_surf), census_ok, "the tolerance is not the run's mesh tolerance");
}

test "diag: a budget face with an unknown budget fails" {
    try expectDiag(comptime surf(row_sm, diag_ref ++ diag_ref2 ++ swap(diag_bud, "the face budget", "the page budget"), sum_surf), census_ok, "the budget is not face, owner or document");
}

test "diag: a budget face with the points left in the owner budget passes" {
    try expectDiag(comptime surf(row_sm, diag_ref ++ diag_ref2 ++ swap(diag_bud, "16384 grid points. 16384 is the face", "7228 grid points. 7228 is the owner"), sum_surf), census_ok, null);
}

test "diag: a face budget limit other than 16384 fails" {
    try expectDiag(comptime surf(row_sm, diag_ref ++ diag_ref2 ++ swap(diag_bud, "16384 grid points. 16384", "7228 grid points. 7228"), sum_surf), census_ok, "the face budget limit is not 16384");
}

test "diag: an owner budget limit above the face budget fails" {
    try expectDiag(comptime surf(row_sm, diag_ref ++ diag_ref2 ++ swap(diag_bud, "16384 grid points. 16384 is the face", "65536 grid points. 65536 is the owner"), sum_surf), census_ok, "an owner or document limit is above the 16384-point face budget");
}

test "diag: a document budget limit above the face budget fails" {
    try expectDiag(comptime surf(row_sm, diag_ref ++ diag_ref2 ++ swap(diag_bud, "16384 grid points. 16384 is the face", "20000 grid points. 20000 is the document"), sum_surf), census_ok, "an owner or document limit is above the 16384-point face budget");
}

test "diag: a budget face with two different limits fails" {
    try expectDiag(comptime surf(row_sm, diag_ref ++ diag_ref2 ++ swap(diag_bud, "16384 is the face", "16000 is the face"), sum_surf), census_ok, "the two limits differ");
}

test "diag: a note with more points than the owner budget fails" {
    try expectDiag(comptime surf(swap(row_sm, "with 40 points", "with 70000 points"), diag_ref ++ diag_ref2 ++ diag_bud, sum_surf), census_ok, "70000 B-surface grid points are above the 65536-point owner budget");
}

test "diag: a budget face without an XT face fails" {
    try expectDiag(comptime surf(row_sm, diag_ref ++ diag_ref2 ++ swap(diag_bud, "XT face 5: ", ""), sum_surf), census_ok, "the detail does not name the XT face and the mesh tolerance");
}

// ---------------------------------------------------------------------------
// --stream checks against a synthetic node chain
// ---------------------------------------------------------------------------

/// `ref` is the td16 u16 at +0x1a or the td15 u32 at +142. `alt` marks a td11 component group.
/// `kind` is the td31 design/sheet byte of a layer named "L" at +674. `frame` is the byte at
/// +53 and `xyz` the three f64 at +102 of a td9.
const Node = struct { off: u32, size: u32, td: u8, raw: i16 = 0, ref: u32 = 0, alt: bool = false, kind: u8 = 0, frame: u8 = 0, xyz: ?[3]f64 = null };

/// The node chain of rows_kinds. Offset 7000 holds a 188-byte td94 class record. Offset 900
/// holds the td16 definition of the unreached owner at 2000.
const nodes_kinds = [_]Node{
    .{ .off = 0, .size = 900, .td = 0 },     .{ .off = 1000, .size = 1000, .td = 84 },
    .{ .off = 2000, .size = 1000, .td = 24 }, .{ .off = 3000, .size = 2000, .td = 24 },
    .{ .off = 5000, .size = 1000, .td = 13 }, .{ .off = 6000, .size = 1000, .td = 15 },
    .{ .off = 7000, .size = 188, .td = 94 },  .{ .off = 900, .size = 100, .td = 16 },
};

/// A td15 with a nonzero `ref` adds a td33 reference list after the last node. Entry `ref`
/// holds the address 0x10000 + ref, so a td15 and a td16 of one `ref` resolve through
/// `Source.refAddr` as src/placement.zig `symbolDefAddr` resolves them.
fn buildStream(a: Allocator, nodes: []const Node) ![]u8 {
    var end: usize = 0;
    var max_ref: u32 = 0;
    for (nodes) |n| {
        end = @max(end, n.off + n.size);
        if (n.td == 15) max_ref = @max(max_ref, n.ref);
    }
    const list = if (max_ref == 0) 0 else 84 + 12 * (max_ref + 1);
    const s = try a.alloc(u8, end + list);
    @memset(s, 0);
    if (list != 0) {
        std.mem.writeInt(u32, s[end..][0..4], @intCast(list), .little);
        s[end + 25] = 33;
        for (1..max_ref + 1) |ref| std.mem.writeInt(u64, s[end + 84 + 12 * ref ..][0..8], 0x10000 + ref, .little);
    }
    for (nodes) |n| {
        std.mem.writeInt(u32, s[n.off..][0..4], n.size, .little);
        s[n.off + 25] = n.td;
        if (n.td == class_td and n.size >= 184) std.mem.writeInt(i16, s[n.off + 182 ..][0..2], n.raw, .little);
        if (n.td == 16) std.mem.writeInt(u16, s[n.off + 0x1a ..][0..2], @intCast(n.ref), .little);
        if (n.td == 15 and n.size >= 146) std.mem.writeInt(u32, s[n.off + 142 ..][0..4], n.ref, .little);
        if (n.alt) s[n.off + 0x2f] = 2;
        s[n.off + locus_frame_at] = n.frame;
        if (n.xyz) |p| for (p, 0..) |v, i| std.mem.writeInt(u64, s[n.off + locus_xyz_at + 8 * i ..][0..8], @bitCast(v), .little);
        if (n.kind != 0) {
            std.mem.writeInt(u32, s[n.off + 674 ..][0..4], 2, .little);
            s[n.off + 678] = 'L';
            s[n.off + 674 - 86] = n.kind;
        }
    }
    return s;
}

/// Runs checkDiagnostics with a stream built from `nodes`. `bind` replaces the stream_sha256 "bb"
/// of the text and the census with the sha256 of that stream.
fn expectStream(text: []const u8, nodes: []const Node, bind: bool, want_fail: ?[]const u8) !void {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var src = try Source.parse(a, try buildStream(a, nodes));
    const sha = try std.fmt.allocPrint(a, "\"stream_sha256\":\"{s}\"", .{&src.sha256});
    const t = if (bind) try std.mem.replaceOwned(u8, a, text, "\"stream_sha256\":\"bb\"", sha) else text;
    const ct = if (bind) try std.mem.replaceOwned(u8, a, census_ok, "\"stream_sha256\":\"bb\"", sha) else census_ok;
    var r = Report{ .a = a, .doc = "t" };
    var c = Census{};
    try c.parse(a, &r, ct);
    try checkDiagnostics(a, &r, t, &c, null, .{ .require = true, .source = &src });
    if (want_fail) |w| {
        if (std.mem.indexOf(u8, r.out.items, w) == null) {
            std.debug.print("expected a failure containing '{s}', got:\n{s}\n", .{ w, r.out.items });
            return error.TestExpectedFailure;
        }
    } else if (r.fails != 0) {
        std.debug.print("expected no failure, got:\n{s}\n", .{r.out.items});
        return error.TestUnexpectedFailure;
    }
}

fn withNode(comptime i: usize, comptime n: Node) [nodes_kinds.len]Node {
    var x = nodes_kinds;
    x[i] = n;
    return x;
}

test "stream: rows on node starts with matching types pass" {
    try expectStream(rows_kinds ++ sum_kinds, &nodes_kinds, true, null);
}

test "stream: a summary stream_sha256 that differs from the dump fails" {
    try expectStream(rows_kinds ++ sum_kinds, &nodes_kinds, false, "differs from the sha256 of the --stream dump");
}

test "stream: a row whose node holds another type fails" {
    try expectStream(rows_kinds ++ sum_kinds, &comptime withNode(3, .{ .off = 3000, .size = 2000, .td = 25 }), true, "row at 3000: node_type 24, and the stream node holds td 25");
}

test "B1: an unreached definition place on a design layer node fails" {
    try expectStream(rows_kinds ++ sum_kinds, &comptime withNode(7, .{ .off = 900, .size = 100, .td = 31 }), true, "row at 2000: unreached in definition 900, and the stream node there is td 31");
}

test "B1: an unreached place off the node chain fails" {
    const n = comptime withNode(0, .{ .off = 0, .size = 1000, .td = 0 });
    try expectStream(rows_kinds ++ sum_kinds, n[0..7], true, "row at 2000: unreached in definition 900, and the stream chain holds no node there");
}

test "stream: a row between node starts fails" {
    const n = [_]Node{ nodes_kinds[0], nodes_kinds[1], .{ .off = 2000, .size = 3000, .td = 24 }, nodes_kinds[4], nodes_kinds[5], nodes_kinds[6], nodes_kinds[7] };
    try expectStream(rows_kinds ++ sum_kinds, &n, true, "row at 3000: the stream chain holds no node at this offset");
}

test "stream: a diagnostic whose node holds another type fails" {
    try expectStream(rows_kinds ++ sum_kinds, &comptime withNode(5, .{ .off = 6000, .size = 1000, .td = 16 }), true, "diagnostic degenerate_transform at 6000: node_type 15, and the stream node holds td 16");
}

test "stream: a gray class record with its diagnostic passes" {
    try expectStream(rows_kinds ++ diag_cls ++ sum_cls, &comptime withNode(6, .{ .off = 7000, .size = 188, .td = 94, .raw = 2 }), true, null);
}

test "stream: a gray class record without a diagnostic fails" {
    try expectStream(rows_kinds ++ sum_kinds, &comptime withNode(6, .{ .off = 7000, .size = 188, .td = 94, .raw = 2 }), true, "td94 record at 7000 holds 2 at +182 in 188 bytes, and no class_visibility_unknown row names it");
}

test "stream: a class record of another size without a diagnostic fails" {
    try expectStream(rows_kinds ++ sum_kinds, &comptime withNode(6, .{ .off = 7000, .size = 192, .td = 94, .raw = 0 }), true, "td94 record at 7000 holds 0 at +182 in 192 bytes");
}

test "stream: a class diagnostic on a decoded record fails" {
    try expectStream(rows_kinds ++ diag_cls ++ sum_cls, &nodes_kinds, true, "holds 0 at +182, which is a decoded state");
}

test "stream: a class diagnostic with another +182 value fails" {
    try expectStream(rows_kinds ++ comptime swap(diag_cls, "+182 holds 2, gray", "+182 holds 5, gray") ++ sum_cls, &comptime withNode(6, .{ .off = 7000, .size = 188, .td = 94, .raw = 2 }), true, "the detail names +182 = 5, and the stream holds 2");
}

/// The clock fixtures hold 156-byte td94 records. +182 of such a record lies inside the next node,
/// at its ref u16 +0x1a. Core f0de4ff3 wrote that ref as the class value.
const nodes_short_class = [_]Node{
    nodes_kinds[0], nodes_kinds[1], nodes_kinds[2], nodes_kinds[3], nodes_kinds[4], nodes_kinds[5], nodes_kinds[7],
    .{ .off = 7000, .size = 156, .td = 94 }, .{ .off = 7156, .size = 188, .td = 94 },
};
const diag_short = "{\"schema\":\"vwx-export/1\",\"kind\":\"diagnostic\",\"code\":\"class_visibility_unknown\",\"source_offset\":7000,\"node_type\":94,\"reason\":null,\"detail\":\"class 2 . class_record_size_unmeasured\"}\n";

test "stream: a 156-byte class record with a reason code and no value passes" {
    try expectStream(rows_kinds ++ diag_short ++ sum_cls, &nodes_short_class, true, null);
}

test "stream: a 156-byte class record with a value read from the next node fails" {
    try expectStream(rows_kinds ++ comptime swap(diag_short, "class_record_size_unmeasured", "class_record_size_unmeasured. +182 holds 3") ++ sum_cls, &nodes_short_class, true, "the detail names +182 = 3, and the stream holds null");
}

test "stream: a 156-byte class record without a diagnostic fails" {
    try expectStream(rows_kinds ++ sum_kinds, &nodes_short_class, true, "td94 record at 7000 holds null at +182 in 156 bytes");
}

// Binding followups: a td9 that src/unsupported_nodes.zig decodes to a point draws a POINT.
// These scratch streams and DXF texts are written by hand. They are source self-consistency
// checks. They make no claim about agreement with the native application.

/// nodes_kinds with three td0 closers after the class record, so the nodes after them sit
/// directly in the td16 at 900. `tail` follows the closers at 7428.
fn nodesTd9(comptime tail: []const Node) [nodes_kinds.len + 3 + tail.len]Node {
    return nodes_kinds ++ [_]Node{
        .{ .off = 7188, .size = 80, .td = 0 }, .{ .off = 7268, .size = 80, .td = 0 }, .{ .off = 7348, .size = 80, .td = 0 },
    } ++ tail[0..tail.len].*;
}

test "binding followups: an empty_target whose target holds a decoded td9 fails" {
    try expectStream(comptime rows_et ++ sum_et, &comptime nodesTd9(&.{.{ .off = 7428, .size = 126, .td = 9, .xyz = .{ 1, 2, 3 } }}), true, "diagnostic empty_target at 6000: target 900 holds the td9 at 7428, which decodes to a point below td11 groups alone");
}

test "binding followups: a decoded td9 below a td11 group in the target fails the empty_target" {
    const tail = [_]Node{ .{ .off = 7428, .size = 100, .td = 11 }, .{ .off = 7528, .size = 126, .td = 9 } };
    try expectStream(comptime rows_et ++ sum_et, &comptime nodesTd9(&tail), true, "target 900 holds the td9 at 7528");
}

test "binding followups: an empty_target passes over a refused td9, a td9 in a component group and a td9 in a nested definition" {
    for ([_][]const Node{
        &.{.{ .off = 7428, .size = 126, .td = 9, .frame = 0x80 }},
        &.{.{ .off = 7428, .size = 126, .td = 9, .xyz = .{ 0, std.math.inf(f64), 0 } }},
        &.{.{ .off = 7428, .size = 120, .td = 9 }},
        &.{ .{ .off = 7428, .size = 100, .td = 11, .alt = true }, .{ .off = 7528, .size = 126, .td = 9 } },
        &.{ .{ .off = 7428, .size = 100, .td = 16, .ref = 7 }, .{ .off = 7528, .size = 126, .td = 9 } },
    }) |tail| {
        var arena = std.heap.ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const n = try std.mem.concat(arena.allocator(), Node, &.{ &nodesTd9(&.{}), tail });
        try expectStream(comptime rows_et ++ sum_et, n, true, null);
    }
}

test "match: a visible td3 below a td11 on a design layer fails until a row names it" {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const sr = try Source.parse(a, try buildStream(a, &[_]Node{
        .{ .off = 0, .size = 900, .td = 0 },
        .{ .off = 900, .size = 1000, .td = 31, .kind = 1 },
        .{ .off = 1900, .size = 100, .td = 11 },
        .{ .off = 2000, .size = 100, .td = 3 },
        .{ .off = 2100, .size = 80, .td = 0 },
        .{ .off = 2180, .size = 80, .td = 0 },
    }));
    const parts: PartsRows = .empty;
    var reported: std.AutoHashMapUnmanaged(u64, void) = .empty;
    var r = Report{ .a = a, .doc = "t" };
    try checkMatchWritten(&r, &sr, &parts, &reported);
    try testing.expectEqual(1, r.fails);
    try testing.expect(std.mem.indexOf(u8, r.out.items, "td3 node 2000 on design layer 900 is visible") != null);
    try reported.put(a, 2000, {});
    r = Report{ .a = a, .doc = "t" };
    try checkMatchWritten(&r, &sr, &parts, &reported);
    try testing.expectEqual(0, r.fails);
}

test "match: a visible td3 inside a td86 on a design layer needs a parts row in the plug-in scope" {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const sr = try Source.parse(a, try buildStream(a, &[_]Node{
        .{ .off = 0, .size = 900, .td = 0 },
        .{ .off = 900, .size = 1000, .td = 31, .kind = 1 },
        .{ .off = 1900, .size = 100, .td = 86 },
        .{ .off = 2000, .size = 100, .td = 3 },
        .{ .off = 2100, .size = 80, .td = 0 },
        .{ .off = 2180, .size = 80, .td = 0 },
    }));
    var parts: PartsRows = .empty;
    var reported: std.AutoHashMapUnmanaged(u64, void) = .empty;
    try parts.put(a, .{ 2000, 900 }, .{ .td = 3, .count = 1 });
    var r = Report{ .a = a, .doc = "t" };
    try checkMatchWritten(&r, &sr, &parts, &reported);
    try testing.expectEqual(1, r.fails);
    try testing.expect(std.mem.indexOf(u8, r.out.items, "td3 node 2000 on design layer 900 is visible") != null);
    try parts.put(a, .{ 2100, 1900 }, .{ .td = 2, .count = 1 });
    r = Report{ .a = a, .doc = "t" };
    try checkMatchWritten(&r, &sr, &parts, &reported);
    try testing.expectEqual(0, r.fails);
}

test "match: a visible td3 in a td86 inside a td11 needs a parts row in the plug-in scope" {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const sr = try Source.parse(a, try buildStream(a, &[_]Node{
        .{ .off = 0, .size = 900, .td = 0 },
        .{ .off = 900, .size = 1000, .td = 31, .kind = 1 },
        .{ .off = 1900, .size = 100, .td = 11 },
        .{ .off = 2000, .size = 100, .td = 86 },
        .{ .off = 2100, .size = 100, .td = 3 },
        .{ .off = 2200, .size = 80, .td = 0 },
        .{ .off = 2280, .size = 80, .td = 0 },
        .{ .off = 2360, .size = 80, .td = 0 },
    }));
    var parts: PartsRows = .empty;
    var reported: std.AutoHashMapUnmanaged(u64, void) = .empty;
    try parts.put(a, .{ 2100, 1900 }, .{ .td = 3, .count = 1 });
    var r = Report{ .a = a, .doc = "t" };
    try checkMatchWritten(&r, &sr, &parts, &reported);
    try testing.expectEqual(1, r.fails);
}

test "match: a visible td3 in a td11 inside a td86 passes with a parts row in the group scope" {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const sr = try Source.parse(a, try buildStream(a, &[_]Node{
        .{ .off = 0, .size = 900, .td = 0 },
        .{ .off = 900, .size = 1000, .td = 31, .kind = 1 },
        .{ .off = 1900, .size = 100, .td = 86 },
        .{ .off = 2000, .size = 100, .td = 11 },
        .{ .off = 2100, .size = 100, .td = 3 },
        .{ .off = 2200, .size = 80, .td = 0 },
        .{ .off = 2280, .size = 80, .td = 0 },
        .{ .off = 2360, .size = 80, .td = 0 },
    }));
    var parts: PartsRows = .empty;
    var reported: std.AutoHashMapUnmanaged(u64, void) = .empty;
    try parts.put(a, .{ 2100, 900 }, .{ .td = 3, .count = 1 });
    var r = Report{ .a = a, .doc = "t" };
    try checkMatchWritten(&r, &sr, &parts, &reported);
    try testing.expectEqual(1, r.fails);
    try parts.put(a, .{ 2100, 2000 }, .{ .td = 3, .count = 1 });
    r = Report{ .a = a, .doc = "t" };
    try checkMatchWritten(&r, &sr, &parts, &reported);
    try testing.expectEqual(0, r.fails);
}

/// A design layer at 900 places definition ref 1 through the td15 at 1900. Definition 2260
/// holds the td9 points at 2360 and 2486. Definition 2692 holds the td9 at 2792, which
/// `frame` can mark as a plane frame. Indices count from the td0 at 0.
fn td9Stream(a: Allocator, frame: u8) ![]u8 {
    return buildStream(a, &[_]Node{
        .{ .off = 0, .size = 900, .td = 0 },
        .{ .off = 900, .size = 1000, .td = 31, .kind = 1 },
        .{ .off = 1900, .size = 280, .td = 15, .ref = 1 },
        .{ .off = 2180, .size = 80, .td = 0 },
        .{ .off = 2260, .size = 100, .td = 16, .ref = 1 },
        .{ .off = 2360, .size = 126, .td = 9, .xyz = .{ 1.5, -2.25, 3 } },
        .{ .off = 2486, .size = 126, .td = 9, .xyz = .{ -40, 50.125, 0 } },
        .{ .off = 2612, .size = 80, .td = 0 },
        .{ .off = 2692, .size = 100, .td = 16, .ref = 2 },
        .{ .off = 2792, .size = 126, .td = 9, .xyz = .{ 7, 8, 9 }, .frame = frame },
        .{ .off = 2918, .size = 80, .td = 0 },
    });
}

fn td9Point(comptime h: []const u8, comptime x: []const u8, comptime y: []const u8, comptime z: []const u8, comptime src: []const u8) []const u8 {
    return "0\nPOINT\n5\n" ++ h ++ "\n8\n0\n10\n" ++ x ++ "\n20\n" ++ y ++ "\n30\n" ++ z ++ "\n1001\nVWX_SOURCE\n" ++ src;
}
const td9_a = td9Point("80", "1.500000", "-2.250000", "3.000000", "1071\n2360\n1070\n9\n1071\n5\n1071\n0\n1071\n2260\n");
const td9_b = td9Point("81", "-40.000000", "50.125000", "0.000000", "1071\n2486\n1070\n9\n1071\n6\n1071\n0\n1071\n2260\n");
/// Block C holds the POINT of definition 2692.
const td9_c = "0\nBLOCK\n5\n52\n2\nC\n" ++ td9Point("82", "7.000000", "8.000000", "9.000000", "1071\n2792\n1070\n9\n1071\n9\n1071\n0\n1071\n2692\n") ++ "0\nENDBLK\n5\n53\n";
const td9_ins = "0\nINSERT\n5\n83\n8\n0\n2\nB\n10\n100\n20\n0\n30\n0\n1001\nVWX_SOURCE\n1071\n1900\n1070\n15\n1071\n2\n1071\n0\n1071\n900\n";

/// Runs checkSourceJoin on `dxf` and the stream of `td9Stream`. `want` names a failure, or
/// null for none. `kvs` must appear in the output. The stream holds no td55, so the test
/// names definition ref 1 `B` and ref 2 `C` in `Source.names`.
fn expectTd9(dxf: []const u8, frame: u8, want: ?[]const u8, kvs: []const []const u8) !void {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var r = Report{ .a = a, .doc = "t" };
    var d = try Dxf.init(a, &r);
    try d.parse(dxf);
    var src = try Source.parse(a, try td9Stream(a, frame));
    try src.names.put(a, 1, "B");
    try src.names.put(a, 2, "C");
    try checkSourceJoin(a, &r, &d, &src, false);
    var ok = if (want) |w| std.mem.indexOf(u8, r.out.items, w) != null else r.fails == 0;
    for (kvs) |k| ok = ok and std.mem.indexOf(u8, r.out.items, k) != null;
    if (!ok) {
        std.debug.print("expected {s}, got:\n{s}\n", .{ want orelse "no failure", r.out.items });
        return error.TestUnexpectedResult;
    }
}

test "binding followups: td9 POINTs at the stream points in a placed block pass, in either entity order" {
    try expectTd9(comptime mini(td9_a ++ td9_b, td9_ins, block_c_empty), 0, null, &.{ "\tsource_td9_points\t2\n", "\tsource_join_inserts\t1\t0\n" });
    try expectTd9(comptime mini(td9_b ++ td9_a, td9_ins, block_c_empty), 0, null, &.{"\tsource_td9_points\t2\n"});
}

test "binding followups: a td9 POINT off its stream point fails" {
    try expectTd9(comptime mini(swap(td9_a, "10\n1.500000", "10\n1.500002") ++ td9_b, td9_ins, block_c_empty), 0, "POINT of td9 2360 axis 0 is 1.500002, and the stream point 1.5 mm times 1 gives 1.5", &.{});
    try expectTd9(comptime mini(td9_a ++ swap(td9_b, "30\n0.000000", "30\n-0.000001"), td9_ins, block_c_empty), 0, "POINT of td9 2486 axis 2", &.{});
}

test "binding followups: two td9 POINTs that trade their xdata fail" {
    const traded_a = comptime td9Point("80", "1.500000", "-2.250000", "3.000000", "1071\n2486\n1070\n9\n1071\n6\n1071\n0\n1071\n2260\n");
    const traded_b = comptime td9Point("81", "-40.000000", "50.125000", "0.000000", "1071\n2360\n1070\n9\n1071\n5\n1071\n0\n1071\n2260\n");
    try expectTd9(comptime mini(traded_a ++ traded_b, td9_ins, block_c_empty), 0, "POINT of td9 2486 axis 0 is 1.5, and the stream point -40 mm", &.{});
}

test "binding followups: a td9 POINT that names another owner fails" {
    // The scope names definition 2692, and the nearest container of 2360 is 2260.
    try expectTd9(comptime mini(swap(td9_a, "1071\n2260\n", "1071\n2692\n") ++ td9_b, td9_ins, block_c_empty), 0, "POINT with VWX_SOURCE 2360 names scope 2692, and the nearest td31, td16 or td86 container of the node is 2260", &.{});
    // The INSERT of the td15 that places 2260 names block C, which holds the POINT of 2692.
    try expectTd9(comptime mini(td9_a ++ td9_b, swap(td9_ins, "2\nB\n", "2\nC\n"), td9_c), 0, "INSERT of node 1900 places block c of scope 2692, and the node places 2260", &.{});
}

test "binding followups: a POINT for a td9 in a plane frame fails" {
    try expectTd9(comptime mini(td9_a ++ td9_b, td9_ins, td9_c), 0, null, &.{"\tsource_td9_points\t3\n"});
    try expectTd9(comptime mini(td9_a ++ td9_b, td9_ins, td9_c), 0x80, "POINT of td9 2792, and src/unsupported_nodes.zig refuses the record", &.{});
}

/// A design layer at 900 holds the td71 roof face at 1900 with the td11 group at 2000 and its
/// td21 at 2100. The td11 group at 2360 on the layer holds the td21 at 2460.
const roof_group_nodes = [_]Node{
    .{ .off = 0, .size = 900, .td = 0 },     .{ .off = 900, .size = 1000, .td = 31, .kind = 1 },
    .{ .off = 1900, .size = 100, .td = 71 }, .{ .off = 2000, .size = 100, .td = 11 },
    .{ .off = 2100, .size = 100, .td = 21 }, .{ .off = 2200, .size = 80, .td = 0 },
    .{ .off = 2280, .size = 80, .td = 0 },   .{ .off = 2360, .size = 100, .td = 11 },
    .{ .off = 2460, .size = 100, .td = 21 }, .{ .off = 2560, .size = 80, .td = 0 },
    .{ .off = 2640, .size = 80, .td = 0 },
};

/// Block B, renamed `name`, holds a LINE of td21 `line` in the scope of the layer, and model
/// space holds an INSERT of it from td11 `group`.
fn roofGroupDxf(comptime name: []const u8, comptime group: []const u8, comptime index: []const u8, comptime line: []const u8, comptime line_index: []const u8) []const u8 {
    const body = "0\nLINE\n5\n60\n8\n0\n10\n0\n20\n0\n30\n0\n11\n1\n21\n1\n31\n0\n1001\nVWX_SOURCE\n1071\n" ++ line ++ "\n1070\n21\n1071\n" ++ line_index ++ "\n1071\n0\n1071\n900\n";
    const ins = "0\nINSERT\n5\n83\n8\n0\n2\n" ++ name ++ "\n10\n0\n20\n0\n30\n0\n1001\nVWX_SOURCE\n1071\n" ++ group ++ "\n1070\n11\n1071\n" ++ index ++ "\n1071\n0\n1071\n900\n";
    return swap(swap(mini(body, ins, block_c_empty), "0\nBLOCK_RECORD\n5\n41\n2\nB\n", "0\nBLOCK_RECORD\n5\n41\n2\n" ++ name ++ "\n"), "330\n41\n2\nB\n", "330\n41\n2\n" ++ name ++ "\n");
}

fn expectRoofGroup(dxf: []const u8, want: ?[]const u8) !void {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var r = Report{ .a = a, .doc = "t" };
    var d = try Dxf.init(a, &r);
    try d.parse(dxf);
    const src = try Source.parse(a, try buildStream(a, &roof_group_nodes));
    try checkSourceJoin(a, &r, &d, &src, false);
    const ok = if (want) |w| std.mem.indexOf(u8, r.out.items, w) != null else r.fails == 0;
    if (!ok) {
        std.debug.print("expected {s}, got:\n{s}\n", .{ want orelse "no failure", r.out.items });
        return error.TestUnexpectedResult;
    }
}

test "plan group: a 'Group' block of a roof face group or of another group keeps the td31 scope, and a group block of another name fails" {
    try expectRoofGroup(comptime roofGroupDxf("Group", "2000", "3", "2100", "4"), null);
    try expectRoofGroup(comptime roofGroupDxf("Group-1", "2000", "3", "2100", "4"), null);
    try expectRoofGroup(comptime roofGroupDxf("Group-1", "2360", "7", "2460", "8"), null);
    try expectRoofGroup(comptime roofGroupDxf("Roof", "2000", "3", "2100", "4"), "INSERT of node 2000 names td 11, and an INSERT comes from a td15 or a td86");
    try expectRoofGroup(comptime roofGroupDxf("Roof", "2360", "7", "2460", "8"), "INSERT of node 2360 names td 11, and an INSERT comes from a td15 or a td86");
}

// A td13 that src/unsupported_nodes.zig decodes draws one SPLINE. The scratch stream and the
// DXF texts are written by hand, with the knot and control point texts computed in Python. These
// checks give no agreement with the DXF that Vectorworks writes.

/// A design layer at 900 holds the td13 at 1900. Its box runs from (10, 20) to (110, 70) with
/// corner diameters 20 and 10. `edits` sets the f64 at each given offset of the td13 after that.
fn rboxStream(a: Allocator, edits: []const struct { u64, f64 }) ![]u8 {
    const s = try buildStream(a, &[_]Node{
        .{ .off = 0, .size = 900, .td = 0 },
        .{ .off = 900, .size = 1000, .td = 31, .kind = 1 },
        .{ .off = 1900, .size = 204, .td = 13 },
        .{ .off = 2104, .size = 80, .td = 0 },
    });
    const fields = [_]struct { u64, f64 }{
        .{ 104, 70 },  .{ 112, 10 }, .{ 120, 20 }, .{ 128, 110 }, .{ 140, 20 }, .{ 148, 10 },
        .{ 156, 0 },   .{ 164, 1 },  .{ 172, 100 }, .{ 180, 50 }, .{ 188, 10 }, .{ 196, 20 },
    };
    for (fields) |f| std.mem.writeInt(u64, s[1900 + f[0] ..][0..8], @bitCast(f[1]), .little);
    for (edits) |f| std.mem.writeInt(u64, s[1900 + f[0] ..][0..8], @bitCast(f[1]), .little);
    return s;
}

const rbox_knots = "40\n0.0\n40\n0.0\n40\n0.0\n40\n0.013295606973894147\n40\n0.026591213947788295\n40\n0.03988682092168244\n40\n0.2516619508717368\n40\n0.26495755784563096\n40\n0.2782531648195251\n40\n0.29154877179341926\n40\n0.5033239017434736\n40\n0.5166195087173677\n40\n0.5299151156912618\n40\n0.5432107226651559\n40\n0.7549858526152102\n40\n0.7682814595891043\n40\n0.7815770665629984\n40\n0.7948726735368925\n40\n1.0\n40\n1.0\n40\n1.0\n";
const rbox_points = "10\n100.000000000\n20\n70.000000000\n30\n0.000000\n10\n102.679491924\n20\n70.000000000\n30\n0.000000\n10\n107.320508076\n20\n68.660254038\n30\n0.000000\n10\n110.000000000\n20\n66.339745962\n30\n0.000000\n10\n110.000000000\n20\n45.000000000\n30\n0.000000\n10\n110.000000000\n20\n23.660254038\n30\n0.000000\n10\n107.320508076\n20\n21.339745962\n30\n0.000000\n10\n102.679491924\n20\n20.000000000\n30\n0.000000\n10\n60.000000000\n20\n20.000000000\n30\n0.000000\n10\n17.320508076\n20\n20.000000000\n30\n0.000000\n10\n12.679491924\n20\n21.339745962\n30\n0.000000\n10\n10.000000000\n20\n23.660254038\n30\n0.000000\n10\n10.000000000\n20\n45.000000000\n30\n0.000000\n10\n10.000000000\n20\n66.339745962\n30\n0.000000\n10\n12.679491924\n20\n68.660254038\n30\n0.000000\n10\n17.320508076\n20\n70.000000000\n30\n0.000000\n10\n59.957944222\n20\n70.000000000\n30\n0.000000\n10\n100.000000000\n20\n70.000000000\n30\n0.000000\n";
const rbox_spline = "0\nSPLINE\n5\n90\n8\n0\n100\nAcDbSpline\n210\n0.0\n220\n0.0\n230\n1.0\n70\n11\n71\n2\n72\n21\n73\n18\n74\n0\n42\n0.000000001\n43\n0.0000000000001\n" ++
    rbox_knots ++ rbox_points ++ "1001\nVWX_SOURCE\n1071\n1900\n1070\n13\n1071\n2\n1071\n0\n1071\n900\n";

/// Runs checkSourceJoin on the SPLINE text `spline` in model space and `rboxStream(edits)`.
/// `want` names a failure, or null for none. `kvs` must appear in the output.
fn expectRbox(comptime spline: []const u8, edits: []const struct { u64, f64 }, want: ?[]const u8, kvs: []const []const u8) !void {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var r = Report{ .a = a, .doc = "t" };
    var d = try Dxf.init(a, &r);
    try d.parse(mini("", spline, block_c_empty));
    const src = try Source.parse(a, try rboxStream(a, edits));
    try checkSourceJoin(a, &r, &d, &src, false);
    var ok = if (want) |w| std.mem.indexOf(u8, r.out.items, w) != null else r.fails == 0;
    for (kvs) |k| ok = ok and std.mem.indexOf(u8, r.out.items, k) != null;
    if (!ok) {
        std.debug.print("expected {s}, got:\n{s}\n", .{ want orelse "no failure", r.out.items });
        return error.TestUnexpectedResult;
    }
}

test "binding followups: a td13 SPLINE with the native knots and the stream box passes" {
    try expectRbox(rbox_spline, &.{}, null, &.{"\tsource_td13_splines\t1\n"});
    // The knot text differs from the computed knot in its last digit.
    try expectRbox(comptime swap(rbox_spline, "40\n0.5033239017434736\n", "40\n0.5033239017434735\n"), &.{}, null, &.{"\tsource_td13_splines\t1\n"});
}

test "binding followups: a td13 SPLINE with a moved knot or control point fails" {
    try expectRbox(comptime swap(rbox_spline, "40\n0.5033239017434736\n", "40\n0.6\n"), &.{}, "SPLINE of td13 1900 knot 10 is 0.6, and the native knot spans give 0.50332390174347", &.{});
    try expectRbox(comptime swap(rbox_spline, "10\n102.679491924\n20\n70.000000000\n", "10\n102.679491926\n20\n70.000000000\n"), &.{}, "SPLINE of td13 1900 control point 1 axis 0 is 102.679491926, and the stream box gives 102.67949192", &.{});
    try expectRbox(comptime swap(rbox_spline, "10\n59.957944222\n20\n70.000000000\n30\n0.000000\n", "10\n59.957944222\n20\n70.000000000\n30\n0.000001\n"), &.{}, "SPLINE of td13 1900 control point 16 axis 2 is 0.000001", &.{});
    // The stream box moves by 1 mm in y. The corner y at +140, the header bottom at +120 and
    // the header top at +104 move together, so the decoder accepts the box.
    try expectRbox(rbox_spline, &.{ .{ 140, 21 }, .{ 120, 21 }, .{ 104, 71 } }, "SPLINE of td13 1900 control point 0 axis 1 is 70, and the stream box gives 71 times 1", &.{});
}

test "binding followups: a td13 SPLINE with other headers or a refused record fails" {
    try expectRbox(comptime swap(rbox_spline, "70\n11\n", "70\n8\n"), &.{}, "SPLINE of td13 1900 has flags 8, degree 2, 21 knots for 72 = 21, 18 control points for 73 = 18 and 0 weights, and a td13 writes 11, 2, 21 knots, 18 control points and no weights", &.{});
    try expectRbox(comptime swap(rbox_spline, "40\n1.0\n40\n1.0\n40\n1.0\n", "40\n1.0\n40\n1.0\n40\n1.0\n41\n1\n"), &.{}, "and 1 weights", &.{});
    try expectRbox(comptime swap(rbox_spline, "1071\n2\n1071\n0\n1071\n900\n", "1071\n2\n1071\n1\n1071\n900\n"), &.{}, "SPLINE of td13 1900 is part 1, and a td13 writes one SPLINE", &.{});
    // A rotated direction, a diameter equal to its side and a header rectangle off the box.
    for ([_]struct { u64, f64 }{ .{ 156, 1 }, .{ 196, 100 }, .{ 104, 71 } }) |ed|
        try expectRbox(rbox_spline, &.{ed}, "SPLINE of td13 1900, and src/unsupported_nodes.zig refuses the record", &.{});
}

test "binding followups: rboxKnots and rboxNet follow the documented spans" {
    const k = rboxKnots();
    const a, const e = rboxSpans();
    try testing.expectApproxEqAbs(@as(f64, 1), 12 * a + 3 * e + (e - a / 2), 1e-15);
    try testing.expectEqual(@as(f64, 0), k[2]);
    try testing.expectApproxEqAbs(3 * a, k[5], 1e-16);
    try testing.expectApproxEqAbs(3 * a + e, k[6], 1e-16);
    const n = rboxNet(.{ .x0 = 0, .y0 = 0, .x1 = 4, .y1 = 2, .rx = 1, .ry = 0.5 });
    try testing.expectEqual([2]f64{ 3, 2 }, n[0]);
    try testing.expectEqual(n[0], n[17]);
    try testing.expectEqual([2]f64{ 4, 1 }, n[4]);
    try testing.expectEqual([2]f64{ 2, 0 }, n[8]);
    try testing.expectEqual([2]f64{ 0, 1 }, n[12]);
}

/// A polyface of the td84 at 1000 in block B with one triangle. The vertex texts have 6
/// decimals.
const csg_poly = "0\nPOLYLINE\n5\n61\n8\n0\n66\n1\n10\n0\n20\n0\n30\n0\n70\n64\n71\n3\n72\n1\n1001\nVWX_SOURCE\n1071\n1000\n1070\n84\n1071\n0\n1071\n0\n1071\n2000\n" ++
    "0\nVERTEX\n5\n62\n8\n0\n10\n0.000000\n20\n0.000000\n30\n0.000000\n70\n192\n" ++
    "0\nVERTEX\n5\n63\n8\n0\n10\n1.000000\n20\n0.000000\n30\n0.000000\n70\n192\n" ++
    "0\nVERTEX\n5\n64\n8\n0\n10\n0.000000\n20\n1.000000\n30\n0.000000\n70\n192\n" ++
    "0\nVERTEX\n5\n65\n8\n0\n10\n0\n20\n0\n30\n0\n70\n128\n71\n1\n72\n2\n73\n3\n" ++
    "0\nSEQEND\n5\n66\n8\n0\n";

/// Model space places block B at the identity and with group 42 `g42`.
fn csgInserts(comptime g42: []const u8) []const u8 {
    return "0\nINSERT\n5\n70\n8\n0\n2\nB\n10\n0\n20\n0\n30\n0\n41\n1.000000000000\n42\n1.000000000000\n43\n1.000000000000\n50\n0.000000000000\n" ++
        "0\nINSERT\n5\n71\n8\n0\n2\nB\n10\n9\n20\n0\n30\n0\n41\n1.000000000000\n42\n" ++ g42 ++ "\n43\n1.000000000000\n50\n0.000000000000\n";
}

fn csgNote(comptime kind: []const u8) []const u8 {
    return "curved_face; b_surface faces 1 of 1 meshed with 3 points, deviation 4.000e-3 mm " ++ kind ++ ". 0 faces over the point budget and 0 other faces as wire";
}

/// Runs `checkSurfaceWorld` on the td84 row at 1000 with `world` and detail `detail`, with the
/// polyface of block B placed by `csgInserts(g42)`. `want` names a failure, or null for none.
fn expectSurfaceWorld(comptime g42: []const u8, world: ?[]const u8, detail: []const u8, want: ?[]const u8) !NurbsTotals {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var r = Report{ .a = a, .doc = "t" };
    var d = try Dxf.init(a, &r);
    try d.parse(comptime mini(csg_poly, csgInserts(g42), block_c_empty));
    const text = if (world) |w| try std.mem.concat(a, u8, &.{ "{\"world\":", w, "}" }) else "{}";
    const o = try std.json.parseFromSliceLeaky(std.json.Value, a, text, .{});
    var tot: NurbsTotals = .{};
    try checkSurfaceWorld(&r, &d, 1000, o.object, surfaceNote(detail).?, 2, &tot);
    const ok = if (want) |w| r.fails > 0 and std.mem.indexOf(u8, r.out.items, w) != null else r.fails == 0;
    if (!ok) {
        std.debug.print("expected {s}, got:\n{s}\n", .{ want orelse "no failure", r.out.items });
        return error.TestUnexpectedResult;
    }
    return tot;
}

// Block B is placed at the identity and at diag(1, -2, 1). The second occurrence mirrors and
// stretches y. The note deviation 4e-3 mm times scale 2 is 8e-3 mm. The rounding is the square
// root of 3 times 0.5e-6 mm times 2.
const csg_world_mirror = "{\"deviation_mm\":8e-3,\"scale_min\":1e0,\"scale_max\":2e0,\"bound\":\"composite\",\"mirrored\":1,\"nonuniform\":1,\"rounding_mm\":1.7320508075688772e-6," ++
    "\"classes\":[{\"count\":1,\"mirrored\":false,\"scale_min\":1e0,\"scale_max\":1e0,\"deviation_mm\":4e-3},{\"count\":1,\"mirrored\":true,\"scale_min\":1e0,\"scale_max\":2e0,\"deviation_mm\":8e-3}]}";

test "binding followups: the world of a meshed td84 binds to the INSERT chains of its block and keeps a sampled note sampled" {
    const exact = try expectSurfaceWorld("-2.000000000000", csg_world_mirror, csgNote("exact"), null);
    try testing.expectEqual(@as(u64, 1), exact.world);
    try testing.expectEqual(@as(u64, 0), exact.world_sampled);
    try testing.expectEqual(@as(u64, 1), exact.world_mirrored);
    const sampled = try expectSurfaceWorld("-2.000000000000", csg_world_mirror, csgNote("sampled"), null);
    try testing.expectEqual(@as(u64, 1), sampled.world);
    try testing.expectEqual(@as(u64, 1), sampled.world_sampled);
}

test "binding followups: a meshed td84 world with a wrong scale, deviation or rounding fails" {
    _ = try expectSurfaceWorld("-2.000000000000", null, csgNote("exact"), "row at 1000: no world field, and a td84 row with meshed B-surface faces has one");
    _ = try expectSurfaceWorld("-2.000000000000", "null", csgNote("exact"), "row at 1000: world is not an object, and model space places block b");
    _ = try expectSurfaceWorld("-2.000000000000", comptime swap(csg_world_mirror, "\"deviation_mm\":8e-3,\"scale_min\"", "\"deviation_mm\":4e-3,\"scale_min\""), csgNote("exact"), "row at 1000: world deviation_mm 4e-3, and the detail deviation times scale_max is 8e-3");
    _ = try expectSurfaceWorld("-2.000000000000", comptime swap(csg_world_mirror, "\"scale_max\":2e0,\"bound\"", "\"scale_max\":1e0,\"bound\""), csgNote("exact"), "row at 1000: world scales 1e0 to 1e0, and the composed INSERT chains of block b give 1e0 to 2e0");
    _ = try expectSurfaceWorld("-2.000000000000", comptime swap(csg_world_mirror, "\"rounding_mm\":1.7320508075688772e-6", "\"rounding_mm\":8.660254037844386e-7"), csgNote("exact"), "row at 1000: world rounding_mm 8.660254037844386e-7, and the 6 vertex decimals");
}

test "binding followups: a meshed td84 row without a world key fails the row check" {
    try expectDiag(comptime surf(swap(row_sm, ",\"world\":" ++ row_sm_world, ""), diag_ref ++ diag_ref2 ++ diag_bud, sum_surf), census_ok, "row at 1000: no world field, and a td84 row with meshed B-surface faces has one");
}

test "binding followups: a td84 note with no meshed face and a world key fails" {
    const none = "curved_face; b_surface faces 0 of 1 meshed with 0 points, deviation 0.000e0 mm exact. 0 faces over the point budget and 0 other faces as wire";
    _ = try expectSurfaceWorld("-2.000000000000", null, none, null);
    _ = try expectSurfaceWorld("-2.000000000000", csg_world_mirror, none, "row at 1000: world is set, and the B-surface note meshes no face");
}

// The second INSERT has y scale 1e-5 / 3. Its 12-decimal text 0.000003333333 is 3.33e-13 below
// the scale. The scale half unit is 5e-13 and the angle half unit is 5e-13 deg. The world
// scales are those of the unrounded matrices.
const csg_world_small = "{\"deviation_mm\":4e-3,\"scale_min\":3.3333333333333333e-6,\"scale_max\":1e0,\"bound\":\"composite\",\"mirrored\":0,\"nonuniform\":1,\"rounding_mm\":8.660254037844386e-7," ++
    "\"classes\":[{\"count\":1,\"mirrored\":false,\"scale_min\":3.3333333333333333e-6,\"scale_max\":1e0,\"deviation_mm\":4e-3},{\"count\":1,\"mirrored\":false,\"scale_min\":1e0,\"scale_max\":1e0,\"deviation_mm\":4e-3}]}";

test "binding followups: L7 world scales allow the rounding of the INSERT scale and angle texts" {
    // 3.33e-13 is above 1e-9 of the scale 3.33e-6, and below the 5e-13 scale half unit.
    const tot = try expectSurfaceWorld("0.000003333333", csg_world_small, csgNote("exact"), null);
    // The bound is the scale half unit plus the largest scale 1 times 5e-13 deg in radians.
    try testing.expectApproxEqRel(5e-13 + (1 + 5e-13) * 5e-13 * std.math.pi / 180.0, tot.world_insert_rounding, 1e-12);
    // A 6-decimal text allows 5e-7. 0.000003 is 3.33e-7 below the scale.
    _ = try expectSurfaceWorld("0.000003", csg_world_small, csgNote("exact"), null);
}

test "binding followups: L7 a world scale past the INSERT text rounding fails and names the dimensionless bound" {
    // 2e-12 above the unrounded scale is past the 5.09e-13 bound.
    _ = try expectSurfaceWorld("0.000003333333", comptime swap(csg_world_small, "\"scale_min\":3.3333333333333333e-6,\"scale_max\":1e0,\"bound\"", "\"scale_min\":3.3333353333333333e-6,\"scale_max\":1e0,\"bound\""), csgNote("exact"), "row at 1000: world scales 3.3333353333333334e-6 to 1e0, and the composed INSERT chains of block b give 3.333333e-6 to 1e0. The INSERT texts allow a dimensionless scale change of 5.08");
    // The 12-decimal text 0.000003000000 allows 5e-13. It is 3.33e-7 below the world scale.
    _ = try expectSurfaceWorld("0.000003000000", csg_world_small, csgNote("exact"), "row at 1000: world scales 3.3333333333333333e-6 to 1e0, and the composed INSERT chains of block b give 3e-6 to 1e0");
}

// ---------------------------------------------------------------------------
// polyface output
// ---------------------------------------------------------------------------

/// The `VWX_SOURCE` values after the offset. These tests give no stream, so
/// `checkSourceJoin` leaves the values unread.
const test_source_rest = "1070\n24\n1071\n0\n1071\n0\n1071\n0\n";

fn pfRecord(comptime handle: []const u8, comptime off: []const u8) []const u8 {
    return "0\nPOLYLINE\n5\n" ++ handle ++ "0\n8\n0\n66\n1\n70\n64\n71\n3\n72\n1\n1001\nVWX_SOURCE\n1071\n" ++ off ++ "\n" ++ test_source_rest ++
        "0\nVERTEX\n5\n" ++ handle ++ "1\n8\n0\n10\n0\n20\n0\n30\n0\n70\n192\n" ++
        "0\nVERTEX\n5\n" ++ handle ++ "2\n8\n0\n10\n1\n20\n0\n30\n0\n70\n192\n" ++
        "0\nVERTEX\n5\n" ++ handle ++ "3\n8\n0\n10\n0\n20\n1\n30\n0\n70\n192\n" ++
        "0\nVERTEX\n5\n" ++ handle ++ "4\n8\n0\n10\n0\n20\n0\n30\n0\n70\n128\n71\n1\n72\n2\n73\n3\n" ++
        "0\nSEQEND\n5\n" ++ handle ++ "5\n8\n0\n";
}

test "check: a polyface with VWX_SOURCE counts as a polyface record of its owner" {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var r = Report{ .a = a, .doc = "t" };
    var d = try Dxf.init(a, &r);
    try d.parse(mini(line_b, pfRecord("A", "1000") ++ pfRecord("B", "1000") ++ pfRecord("C", "2000"), block_c_empty));
    if (r.fails != 0) {
        std.debug.print("{s}\n", .{r.out.items});
        return error.TestUnexpectedFailure;
    }
    try testing.expectEqual(@as(u64, 2), d.provPolyfaces(1000));
    try testing.expectEqual(@as(u64, 1), d.provPolyfaces(2000));
    try testing.expectEqual(@as(u64, 0), d.provPolyfaces(3000));
}

test "check: a polyface with two vertices fails" {
    const pf = "0\nPOLYLINE\n5\n90\n8\n0\n70\n64\n71\n2\n72\n1\n" ++
        "0\nVERTEX\n5\n91\n8\n0\n10\n0\n20\n0\n30\n0\n70\n192\n" ++
        "0\nVERTEX\n5\n92\n8\n0\n10\n1\n20\n0\n30\n0\n70\n192\n" ++
        "0\nVERTEX\n5\n94\n8\n0\n10\n0\n20\n0\n30\n0\n70\n128\n71\n1\n72\n2\n" ++
        "0\nSEQEND\n5\n95\n8\n0\n";
    try expectDxf(mini(line_b, pf, block_c_empty), "holds 2 vertices and 1 faces");
}

test "diag: meshed faces above the polyface records of the owner fail" {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var r = Report{ .a = a, .doc = "t" };
    var d = try Dxf.init(a, &r);
    try d.parse(mini(line_b, pfRecord("A", "1000"), block_c_empty));
    var c = Census{};
    try c.parse(a, &r, census_ok);
    try checkDiagnostics(a, &r, comptime surf(row_sm, diag_ref ++ diag_ref2 ++ diag_bud, sum_surf), &c, &d, .{ .require = true });
    if (std.mem.indexOf(u8, r.out.items, "2 B-surface faces meshed, and the DXF holds 1 polyface records with VWX_SOURCE 1000") == null) {
        std.debug.print("{s}\n", .{r.out.items});
        return error.TestExpectedFailure;
    }
}

// ---------------------------------------------------------------------------
// Review fa128d77 B3: hidden rows against DXF layers and group 60
// ---------------------------------------------------------------------------

/// Runs checkDiagnostics on `stderr_text` with census_ok and the DXF `dxf_text`.
fn expectVis(dxf_text: []const u8, stderr_text: []const u8, want_fail: ?[]const u8) !void {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var r = Report{ .a = a, .doc = "t" };
    var d = try Dxf.init(a, &r);
    try d.parse(dxf_text);
    var c = Census{};
    try c.parse(a, &r, census_ok);
    try checkDiagnostics(a, &r, stderr_text, &c, &d, .{ .require = true });
    if (want_fail) |w| {
        if (std.mem.indexOf(u8, r.out.items, w) == null) {
            std.debug.print("expected a failure containing '{s}', got:\n{s}\n", .{ w, r.out.items });
            return error.TestExpectedFailure;
        }
    } else if (r.fails != 0) {
        std.debug.print("expected no failure, got:\n{s}\n", .{r.out.items});
        return error.TestUnexpectedFailure;
    }
}

/// A LINE on layer 0 with VWX_SOURCE 1000. `g60` holds a group 60 pair or nothing.
fn provLine(comptime handle: []const u8, comptime g60: []const u8) []const u8 {
    return "0\nLINE\n5\n" ++ handle ++ "\n8\n0\n" ++ g60 ++ "10\n0\n20\n0\n30\n0\n11\n1\n21\n1\n31\n1\n1001\nVWX_SOURCE\n1071\n1000\n" ++ test_source_rest;
}
const ins_b2 = ins_b ++ "0\nINSERT\n5\n71\n8\n0\n2\nB\n10\n5\n20\n0\n30\n0\n";
/// row_fb on DXF layer 0, which mini writes with colour 7.
const row_fb0 = swap(row_fb, "\"layer\":\"A\"", "\"layer\":\"0\"");
const vis_rows = row_ur ++ row_om ++ sum_ok;

/// `dxf` with an off `0 (hidden)` LAYER record of colour `colour`.
fn withArchive(comptime dxf: []const u8, comptime colour: []const u8) []const u8 {
    return swap(dxf, "2\nOFF\n62\n-7\n", "2\nOFF\n62\n-7\n0\nLAYER\n5\n23\n2\n0 (hidden)\n62\n" ++ colour ++ "\n");
}
const line_archive = swap(provLine("61", ""), "5\n61\n8\n0\n", "5\n61\n8\n0 (hidden)\n");

test "B3: a hidden row whose entity is on the off layer passes" {
    try expectVis(comptime withArchive(mini(line_archive, ins_b2, block_c_empty), "-7"), comptime row_fb0 ++ vis_rows, null);
}

test "B3: a hidden row whose off layer is on fails" {
    try expectVis(comptime withArchive(mini(line_archive, ins_b2, block_c_empty), "7"), comptime row_fb0 ++ vis_rows, "row at 1000: hidden, and DXF line ");
    try expectVis(comptime withArchive(mini(line_archive, ins_b2, block_c_empty), "7"), comptime row_fb0 ++ vis_rows, "row at 1000: hidden, and DXF layer 0 is visible and its off layer 0 (hidden) holds no entity");
}

test "B3: a hidden row whose entities carry 60=1 fails" {
    try expectVis(comptime mini(provLine("61", "60\n1\n"), ins_b2, block_c_empty), comptime row_fb0 ++ vis_rows, "row at 1000: DXF line ");
    try expectVis(comptime mini(provLine("61", "60\n1\n"), ins_b2, block_c_empty), comptime row_fb0 ++ vis_rows, "carries 60=1, and the complete route writes a hidden entity on an off layer");
}

test "B3: a hidden row on a hidden DXF layer passes without xdata" {
    try expectVis(comptime mini(line_b, ins_b2, block_c_empty), comptime swap(row_fb, "\"layer\":\"A\"", "\"layer\":\"OFF\"") ++ vis_rows, null);
}

test "B3: a hidden-layer entity on a visible layer fails" {
    // Probe P4: the class moves the entity onto a visible derived layer.
    try expectVis(comptime mini(line_b, provLine("61", "") ++ "0\nINSERT\n5\n71\n8\n0\n2\nB\n10\n5\n20\n0\n30\n0\n", block_c_empty), comptime row_fb0 ++ vis_rows, "row at 1000: hidden, and DXF line ");
    try expectVis(comptime mini(line_b, provLine("61", "") ++ "0\nINSERT\n5\n71\n8\n0\n2\nB\n10\n5\n20\n0\n30\n0\n", block_c_empty), comptime row_fb0 ++ vis_rows, "is on a visible layer");
}

test "B3: a hidden row on a visible DXF layer with an empty off layer fails without xdata" {
    try expectVis(comptime mini(line_b, ins_b2, block_c_empty), comptime row_fb0 ++ vis_rows, "row at 1000: hidden, and DXF layer 0 is visible and its off layer 0 (hidden) holds no entity");
    try expectVis(comptime withArchive(mini(line_b, ins_b2, block_c_empty), "-7"), comptime row_fb0 ++ vis_rows, "row at 1000: hidden, and DXF layer 0 is visible and its off layer 0 (hidden) holds no entity");
}

test "B3: a visible row whose entity carries 60=1 fails" {
    const r = comptime swap(row_fb0, "\"hidden\":true,\"hidden_source\":\"layer\"", "\"hidden\":false,\"hidden_source\":null");
    try expectVis(comptime mini(provLine("61", "60\n1\n"), ins_b2, block_c_empty), r ++ vis_rows, "row at 1000: visible, and DXF line ");
}

// ---------------------------------------------------------------------------
// MESH output against td40 source meshes
// ---------------------------------------------------------------------------

/// A MESH entity with VWX_SOURCE `off`, or without xdata when `off` is empty. `faces` is the 93 face list after the count.
fn meshEnt(comptime nv: u32, comptime faces: []const []const u32, comptime off: []const u8) []const u8 {
    return meshEntAt(test_verts[0..nv], faces, off);
}

/// The vertices of the synthetic td40 record in mm. Vertex 0 holds -0.0.
const test_verts = [_][3]f64{
    .{ -0.0, 12.5, 3.0 },        .{ 1000.25, 12.5, 3.0 },        .{ 1000.25, 2400.125, 3.0 },
    .{ -0.0, 2400.125, 3.0 },    .{ 500.0, 1.0e-7, -250.75 },     .{ 123.456789, 987.654321, 0.1 },
};

/// `verts` times `k`, as src/mesh.zig `writeSubDMesh` computes them.
fn scaled(comptime verts: []const [3]f64, comptime k: f64) [verts.len][3]f64 {
    var out: [verts.len][3]f64 = undefined;
    for (verts, 0..) |v, i| out[i] = .{ k * v[0], k * v[1], k * v[2] };
    return out;
}

fn meshEntAt(comptime verts: []const [3]f64, comptime faces: []const []const u32, comptime off: []const u8) []const u8 {
    comptime var t: []const u8 = "0\nMESH\n5\nA0\n8\n0\n100\nAcDbEntity\n100\nAcDbSubDMesh\n71\n2\n72\n0\n91\n0\n92\n" ++ std.fmt.comptimePrint("{d}", .{verts.len}) ++ "\n";
    inline for (verts) |v| t = t ++ std.fmt.comptimePrint("10\n{d}\n20\n{d}\n30\n{d}\n", .{ v[0], v[1], v[2] });
    comptime var size: u32 = 0;
    inline for (faces) |f| size += 1 + f.len;
    t = t ++ std.fmt.comptimePrint("93\n{d}\n", .{size});
    inline for (faces) |f| {
        t = t ++ std.fmt.comptimePrint("90\n{d}\n", .{f.len});
        inline for (f) |ix| t = t ++ std.fmt.comptimePrint("90\n{d}\n", .{ix});
    }
    t = t ++ "94\n0\n95\n0\n90\n0\n";
    return if (off.len == 0) t else t ++ "1001\nVWX_SOURCE\n1071\n" ++ off ++ "\n" ++ test_source_rest;
}

/// A quad and a pentagon over 6 vertices, 0-based.
const dxf_faces = [_][]const u32{ &.{ 0, 1, 2, 3 }, &.{ 0, 1, 4, 5, 2 } };

test "check: a MESH with a quad and a pentagon passes" {
    try expectDxf(mini(line_b, meshEnt(6, &dxf_faces, "48"), block_c_empty), null);
}

test "check: a MESH whose second face has two vertices fails" {
    try expectDxf(mini(line_b, meshEnt(6, &.{ &.{ 0, 1, 2 }, &.{ 4, 5 } }, "48"), block_c_empty), "MESH face with 2 vertices");
}

test "check: a MESH index outside the vertices in a later face fails" {
    try expectDxf(mini(line_b, meshEnt(6, &.{ &.{ 0, 1, 2 }, &.{ 3, 4, 6 } }, "48"), block_c_empty), "MESH face index 6 is outside the 6 vertices");
}

test "check: a MESH vertex count that differs from its vertices fails" {
    try expectDxf(mini(line_b, comptime swap(meshEnt(6, &dxf_faces, "48"), "92\n6\n", "92\n7\n"), block_c_empty), "MESH declares 7 vertices and holds 6");
}

test "check: a MESH face list shorter than 93 fails" {
    try expectDxf(mini(line_b, comptime swap(meshEnt(6, &dxf_faces, "48"), "93\n11\n", "93\n12\n"), block_c_empty), "MESH face list holds 11 of its 12 entries");
}

test "check: a 93 count that ends inside the last face fails" {
    try expectDxf(mini(line_b, comptime swap(meshEnt(6, &dxf_faces, "48"), "93\n11\n", "93\n10\n"), block_c_empty), "MESH face list ends inside a face");
}

test "check: a MESH without an edge count fails" {
    try expectDxf(mini(line_b, comptime swap(meshEnt(6, &dxf_faces, "48"), "94\n0\n95\n0\n90\n0\n", ""), block_c_empty), "MESH has no 94 edge count");
}

/// A stream with a root node, a td40 mesh at offset 48 with `nv` vertices and one td41 child
/// per entry of `faces` (1-based), a td0 closer and a td84 node.
fn meshStream(a: Allocator, nv: u32, faces: []const []const u32) ![]u8 {
    var s: ArrayList(u8) = .empty;
    const node = struct {
        fn add(l: *ArrayList(u8), al: Allocator, size: usize, td: u8) ![]u8 {
            const at = l.items.len;
            try l.appendNTimes(al, 0, size);
            const n = l.items[at..][0..size];
            std.mem.writeInt(u32, n[0..4], @intCast(size), .little);
            n[25] = td;
            return n;
        }
    };
    _ = try node.add(&s, a, 48, 1);
    const m = try node.add(&s, a, 212 + 28 * @as(usize, nv), mesh_td);
    std.mem.writeInt(u32, m[208..][0..4], nv, .little);
    for (0..nv) |v| for (0..3) |ax| {
        std.mem.writeInt(u64, m[212 + 28 * v + 8 * ax ..][0..8], @bitCast(test_verts[v][ax]), .little);
    };
    for (faces) |f| {
        const n = try node.add(&s, a, 206 + 4 * f.len, mesh_face_td);
        std.mem.writeInt(u16, n[204..][0..2], @intCast(f.len), .little);
        for (f, 0..) |ix, q| std.mem.writeInt(u32, n[206 + 4 * q ..][0..4], ix, .little);
    }
    _ = try node.add(&s, a, 48, 0);
    _ = try node.add(&s, a, 48, 84);
    return s.items;
}

const src_faces = [_][]const u32{ &.{ 1, 2, 3, 4 }, &.{ 1, 2, 5, 6, 3 } };

/// Runs the MESH comparison of checkDiagnostics on `dxf_text` and a meshStream.
fn expectMesh(comptime model: []const u8, nv: u32, faces: []const []const u32, want_fail: ?[]const u8) !void {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var r = Report{ .a = a, .doc = "t" };
    var d = try Dxf.init(a, &r);
    try d.parse(mini(line_b, model, block_c_empty));
    // The stream holds no td31 layer and nodes below 80 bytes. The fixtures of
    // `checkSourceJoin` cover the entity join, so these tests drop it.
    d.prov.clearRetainingCapacity();
    var src = try Source.parse(a, try meshStream(a, nv, faces));
    try checkDiagnostics(a, &r, "", null, &d, .{ .source = &src });
    if (want_fail) |w| {
        if (std.mem.indexOf(u8, r.out.items, w) == null) {
            std.debug.print("expected a failure containing '{s}', got:\n{s}\n", .{ w, r.out.items });
            return error.TestExpectedFailure;
        }
    } else if (r.fails != 0) {
        std.debug.print("expected no failure, got:\n{s}\n", .{r.out.items});
        return error.TestUnexpectedFailure;
    }
}

test "mesh: a MESH with the td41 faces in stored order passes" {
    try expectMesh(meshEnt(6, &dxf_faces, "48"), 6, &src_faces, null);
}

test "mesh: the stream parser reads a td40 node and its td41 children" {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const src = try Source.parse(a, try meshStream(a, 6, &src_faces));
    const m = src.meshes.get(48).?;
    try testing.expectEqual(@as(u64, 6), m.vertices);
    try testing.expectEqual(@as(u64, 2), m.faces);
    try testing.expect(m.bad == null);
    try testing.expectEqual(@as(?u8, 84), src.nodes.get(48 + 212 + 28 * 6 + 222 + 226 + 48));
}

test "mesh: a fan-triangulated pentagon fails" {
    try expectMesh(meshEnt(6, &.{ &.{ 0, 1, 2, 3 }, &.{ 0, 1, 4 }, &.{ 0, 4, 5 }, &.{ 0, 5, 2 } }, "48"), 6, &src_faces, "holds 4 faces, and the td40 record has 2 td41 faces");
}

test "mesh: a face in another index order fails" {
    try expectMesh(meshEnt(6, &.{ &.{ 0, 1, 2, 3 }, &.{ 0, 2, 5, 4, 1 } }, "48"), 6, &src_faces, "the face degrees or indices differ from the td41 faces in stored order");
}

test "mesh: welded vertices fail" {
    try expectMesh(meshEnt(5, &.{ &.{ 0, 1, 2, 3 }, &.{ 0, 1, 4, 3, 2 } }, "48"), 6, &src_faces, "holds 5 vertices, and the td40 record holds 6");
}

test "mesh: a MESH tagged with a td84 node fails" {
    try expectMesh(meshEnt(6, &dxf_faces, "924"), 6, &src_faces, "the stream node is td 84");
}

test "mesh: a MESH tagged with an offset between nodes fails" {
    try expectMesh(meshEnt(6, &dxf_faces, "50"), 6, &src_faces, "the stream chain holds no node there");
}

test "mesh: a MESH of a td40 record with a face index past its vertices fails" {
    try expectMesh(meshEnt(6, &dxf_faces, "48"), 6, &.{ &.{ 1, 2, 3, 4 }, &.{ 1, 2, 5, 7, 3 } }, "the td40 record is refused: index_range");
}

test "diag: a B-surface note on a td40 row fails" {
    try expectDiag(comptime surf(swap(row_sm, "\"node_type\":84", "\"node_type\":40"), diag_ref ++ diag_ref2 ++ diag_bud, sum_surf), census_ok, "td 40 holds a B-surface note");
}

// ---------------------------------------------------------------------------
// mesh_budget rows, summary mesh counts and td40 to MESH binding without xdata
// ---------------------------------------------------------------------------

const census_mesh =
    \\{"record":"header","schema":"vwx-census/1","file_sha256":"aa","stream_sha256":"SHA","stream_bytes":100000,"decode_complete":true}
    \\{"record":"owner","offset":48,"td":40,"status":"ok","instances":1,"selected":{"count":1,"offsets":[48]}}
    \\
;
/// The 6 vertices and 9 td41 indices of `src_faces`.
const doc_detail = "td40 document_budget: the mesh holds 15 vertices and indices, and 3 of the 8388608 in mesh_document_entries are left";
const lim_detail = "td40 face_vertex_limit" ++ mesh_limit_text;
fn meshRow(comptime detail: []const u8) []const u8 {
    return "{\"schema\":\"vwx-export/1\",\"kind\":\"object\",\"source_offset\":48,\"source_ref\":null,\"node_type\":40,\"layer\":\"A\",\"class\":null,\"hidden\":false,\"hidden_source\":null,\"class_hidden\":null,\"status\":\"omitted\",\"reason\":\"resource_limit\",\"detail\":\"" ++ detail ++ "\",\"representation\":null,\"placements\":null}\n";
}
fn meshDiag(comptime detail: []const u8) []const u8 {
    return "{\"schema\":\"vwx-export/1\",\"kind\":\"diagnostic\",\"code\":\"mesh_budget\",\"source_offset\":48,\"node_type\":40,\"reason\":null,\"detail\":\"" ++ detail ++ "\"}\n";
}
/// A summary of the one td40 owner with `state` set to 1, `budget` mesh_budget rows and the
/// mesh counts. SHA is replaced with the sha256 of the synthetic stream.
fn meshSum(comptime state: []const u8, comptime budget: []const u8, comptime counts: []const u8) []const u8 {
    comptime var st: []const u8 = "";
    inline for (summary_fields) |f| st = st ++ ",\"" ++ f ++ "\":" ++ (if (comptime std.mem.eql(u8, f, state)) "1" else "0");
    return diag_vis ++ "{\"schema\":\"vwx-export/1\",\"kind\":\"summary\"" ++ st ++ ",\"owners\":1,\"graphic_unmapped\":0,\"metadata\":0,\"alternate_2d\":0,\"surface_faces\":0," ++ counts ++ ",\"by_node_type\":{\"40\":{\"owners\":1" ++ st ++ "}},\"diagnostics\":{\"view_visibility_undecoded\":1,\"mesh_budget\":" ++ budget ++ "},\"input_sha256\":\"aa\",\"stream_sha256\":\"SHA\"}\n";
}
const no_meshes = "\"mesh_owners\":0,\"mesh_faces\":0,\"mesh_placements\":0";
const one_mesh = "\"mesh_owners\":1,\"mesh_faces\":2,\"mesh_placements\":1";

/// Runs checkDiagnostics on `stderr_text` with the census `census_text`. `model` is the model
/// space of a DXF, or null for no DXF. `faces` are the td41 faces of the td40 at 48 in a
/// meshStream with 6 vertices, or null for no stream.
fn expectMeshRun(stderr_text: []const u8, census_text: []const u8, model: ?[]const u8, faces: ?[]const []const u32, want_fail: ?[]const u8) !void {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var r = Report{ .a = a, .doc = "t" };
    var d = try Dxf.init(a, &r);
    if (model) |m| try d.parse(m);
    var src: ?Source = if (faces) |f| try Source.parse(a, try meshStream(a, 6, f)) else null;
    const sha: []const u8 = if (src) |*sr| &sr.sha256 else "00";
    var census = Census{};
    try census.parse(a, &r, try std.mem.replaceOwned(u8, a, census_text, "SHA", sha));
    const text = try std.mem.replaceOwned(u8, a, stderr_text, "SHA", sha);
    try checkDiagnostics(a, &r, text, &census, if (model != null) &d else null, .{ .require = true, .source = if (src) |*sr| sr else null, .legacy_dxf = true });
    if (want_fail) |w| {
        if (std.mem.indexOf(u8, r.out.items, w) == null) {
            std.debug.print("expected a failure containing '{s}', got:\n{s}\n", .{ w, r.out.items });
            return error.TestExpectedFailure;
        }
    } else if (r.fails != 0) {
        std.debug.print("expected no failure, got:\n{s}\n", .{r.out.items});
        return error.TestUnexpectedFailure;
    }
}

const sum_budget = meshSum("omitted", "1", no_meshes);
const run_lim = meshRow(lim_detail) ++ meshDiag(lim_detail) ++ sum_budget;
const run_doc = meshRow(doc_detail) ++ meshDiag(doc_detail) ++ sum_budget;

test "mesh_budget: a mesh.Limits row with its omitted td40 row passes" {
    try expectMeshRun(run_lim, census_mesh, null, null, null);
}

test "mesh_budget: a document_budget row with the source entry count passes" {
    try expectMeshRun(run_doc, census_mesh, null, &src_faces, null);
}

test "mesh_budget: a summary count of 0 with no mesh_budget row passes" {
    try expectMeshRun(meshSum("exact", "0", no_meshes), census_mesh, null, null, null);
}

test "mesh_budget: a reason on the diagnostic fails" {
    try expectMeshRun(comptime swap(run_lim, "\"reason\":null,\"detail\":\"td40", "\"reason\":\"resource_limit\",\"detail\":\"td40"), census_mesh, null, null, "reason 'resource_limit', and the mesh budget row writes reason null");
}

test "mesh_budget: a diagnostic on a td84 node fails" {
    try expectMeshRun(comptime swap(run_lim, "\"node_type\":40,\"reason\":null", "\"node_type\":84,\"reason\":null"), census_mesh, null, null, "node_type 84 is not a td40 mesh");
}

test "mesh_budget: a limit that differs from mesh.Limits fails" {
    const d = comptime swap(lim_detail, "4096 indices per face", "4095 indices per face");
    try expectMeshRun(comptime meshRow(d) ++ meshDiag(d) ++ sum_budget, census_mesh, null, null, "the detail is not 'td40 CODE: mesh.Limits holds");
}

test "mesh_budget: an unknown limit code fails" {
    const d = comptime swap(lim_detail, "face_vertex_limit", "size_limit");
    try expectMeshRun(comptime meshRow(d) ++ meshDiag(d) ++ sum_budget, census_mesh, null, null, "the detail is not 'td40 CODE: mesh.Limits holds");
}

test "mesh_budget: a document_budget entry count within the entries left fails" {
    const d = comptime swap(doc_detail, "and 3 of the", "and 15 of the");
    try expectMeshRun(comptime meshRow(d) ++ meshDiag(d) ++ sum_budget, census_mesh, null, null, "the mesh holds 15 entries, and 15 are left");
}

test "mesh_budget: more entries left than mesh_document_entries fails" {
    const d = comptime swap(swap(doc_detail, "and 3 of the", "and 8388609 of the"), "holds 15 vertices", "holds 8388610 vertices");
    try expectMeshRun(comptime meshRow(d) ++ meshDiag(d) ++ sum_budget, census_mesh, null, null, "8388609 entries are left of the 8388608 in mesh_document_entries");
}

test "mesh_budget: a row omitted with another reason fails" {
    try expectMeshRun(comptime swap(run_lim, "\"reason\":\"resource_limit\"", "\"reason\":\"missing_topology\""), census_mesh, null, null, "a mesh over its budget is omitted with resource_limit");
}

test "mesh_budget: a td40 row omitted with missing_dxf_mapping fails" {
    try expectMeshRun(comptime swap(run_lim, "\"reason\":\"resource_limit\"", "\"reason\":\"missing_dxf_mapping\""), census_mesh, null, null, "td40 with missing_dxf_mapping, and the MESH writer maps every td40 record");
}

test "mesh_budget: resource_limit on a td24 row fails" {
    try expectDiag(comptime swap(row_om, "\"reason\":\"missing_decoder\"", "\"reason\":\"resource_limit\"") ++ sum_ok, census_ok, "td 24 'omitted' with resource_limit, and resource_limit is the reason of an omitted td40 mesh");
}

test "mesh_budget: a row detail that differs from the diagnostic fails" {
    try expectMeshRun(comptime meshRow("td40 vertex_limit" ++ mesh_limit_text) ++ meshDiag(lim_detail) ++ sum_budget, census_mesh, null, null, "the row detail differs from the diagnostic detail");
}

test "mesh_budget: a td40 row omitted with resource_limit and no diagnostic fails" {
    try expectMeshRun(comptime meshRow(lim_detail) ++ meshSum("omitted", "0", no_meshes), census_mesh, null, null, "td40 omitted with resource_limit, and no mesh_budget row names it");
}

test "mesh_budget: a diagnostic without a td40 row fails" {
    try expectMeshRun(comptime meshDiag(lim_detail) ++ meshSum("exact", "1", no_meshes), census_mesh, null, null, "no td40 object row names this mesh");
}

test "mesh_budget: two diagnostics for one mesh fail" {
    try expectMeshRun(comptime meshRow(lim_detail) ++ meshDiag(lim_detail) ++ meshDiag(lim_detail) ++ meshSum("omitted", "2", no_meshes), census_mesh, null, null, "a second mesh_budget row names this mesh");
}

test "mesh_budget: a summary without the mesh_budget count fails" {
    try expectMeshRun(comptime swap(run_lim, ",\"mesh_budget\":1}", "}"), census_mesh, null, null, "diagnostics has no count for mesh_budget");
}

test "mesh_budget: a td40 fallback row fails" {
    try expectMeshRun(comptime swap(swap(meshRow("td40"), "\"status\":\"omitted\"", "\"status\":\"fallback\""), "\"representation\":null", "\"representation\":\"wire\"") ++ meshSum("fallback", "0", no_meshes), census_mesh, null, null, "td40 fallback, and a td40 mesh stores no cached wire");
}

test "mesh_budget: a vertex_limit claim on a 6-vertex record fails" {
    const d = "td40 vertex_limit" ++ mesh_limit_text;
    try expectMeshRun(comptime meshRow(d) ++ meshDiag(d) ++ sum_budget, census_mesh, null, &src_faces, "the td40 record holds at most 4194304 vertices");
}

test "mesh_budget: a face_vertex_limit claim on 5-index faces fails" {
    try expectMeshRun(run_lim, census_mesh, null, &src_faces, "every td41 face holds at most 4096 indices");
}

test "mesh_budget: a document_budget entry count off the source fails" {
    const d = comptime swap(doc_detail, "holds 15 vertices", "holds 16 vertices");
    try expectMeshRun(comptime meshRow(d) ++ meshDiag(d) ++ sum_budget, census_mesh, null, &src_faces, "the entry count differs from the td40 vertices plus td41 indices");
}

test "mesh_budget: a document_budget row with entries left below the written MESH records fails" {
    try expectMeshRun(run_doc, census_mesh, mini(line_b, "", block_c_empty), &src_faces, "3 entries are left, and the written MESH records leave at least 8388608");
}

const model_mesh = mini(line_b, meshEnt(6, &dxf_faces, ""), block_c_empty);

test "binding: a MESH without xdata that matches the td40 record passes" {
    try expectMeshRun(meshSum("exact", "0", one_mesh), census_mesh, model_mesh, &src_faces, null);
}

test "binding: a td40 record with no row and no MESH fails" {
    try expectMeshRun(meshSum("exact", "0", no_meshes), census_mesh, mini(line_b, "", block_c_empty), &src_faces, "td40 record at 48 with 6 vertices and 2 td41 faces has no row, and no DXF MESH holds its vertex count, faces and indices");
}

test "binding: a fan-triangulated MESH without xdata fails" {
    try expectMeshRun(meshSum("exact", "0", "\"mesh_owners\":1,\"mesh_faces\":4,\"mesh_placements\":1"), census_mesh, mini(line_b, meshEnt(6, &.{ &.{ 0, 1, 2, 3 }, &.{ 0, 1, 4 }, &.{ 0, 4, 5 }, &.{ 0, 5, 2 } }, ""), block_c_empty), &src_faces, "MESH with 6 vertices and 4 faces matches no td40 record without a row");
}

test "binding: a MESH written for a mesh_budget row fails" {
    try expectMeshRun(comptime meshRow(doc_detail) ++ meshDiag(doc_detail) ++ meshSum("omitted", "1", one_mesh), census_mesh, model_mesh, &src_faces, "MESH with 6 vertices and 2 faces matches no td40 record without a row");
}

/// The td40 at 48 as a census owner with no route and no place node, and its unreached row.
const census_mesh_ur = swap(census_mesh, "\"instances\":1", "\"instances\":0,\"place\":\"none\",\"place_offset\":null");
const mesh_ur = "{\"schema\":\"vwx-export/1\",\"kind\":\"object\",\"source_offset\":48,\"source_ref\":null,\"node_type\":40,\"layer\":null,\"class\":null,\"hidden\":false,\"hidden_source\":null,\"class_hidden\":null,\"status\":\"unreached\",\"reason\":null,\"detail\":\"none: no_place\",\"representation\":null,\"placements\":0}\n";

test "binding: a td40 owner without a design-layer route needs no MESH" {
    try expectMeshRun(comptime mesh_ur ++ meshSum("unreached", "0", no_meshes), census_mesh_ur, mini(line_b, "", block_c_empty), &src_faces, null);
}

test "binding: a MESH for a td40 owner without a design-layer route fails" {
    try expectMeshRun(meshSum("unreached", "0", one_mesh), comptime swap(census_mesh, "\"instances\":1", "\"instances\":0"), model_mesh, &src_faces, "matches no td40 record without a row");
}

test "summary: mesh_owners above the DXF MESH records fails" {
    try expectMeshRun(meshSum("exact", "0", "\"mesh_owners\":2,\"mesh_faces\":2,\"mesh_placements\":1"), census_mesh, model_mesh, &src_faces, "summary: mesh_owners differs from the 1 of the DXF MESH records");
}

test "summary: mesh_faces that differ from the MESH faces fail" {
    try expectMeshRun(meshSum("exact", "0", "\"mesh_owners\":1,\"mesh_faces\":3,\"mesh_placements\":1"), census_mesh, model_mesh, &src_faces, "summary: mesh_faces differs from the 2 of the DXF MESH records");
}

test "summary: mesh_placements that differ from the model-space MESH count fail" {
    try expectMeshRun(meshSum("exact", "0", "\"mesh_owners\":1,\"mesh_faces\":2,\"mesh_placements\":2"), census_mesh, model_mesh, &src_faces, "summary: mesh_placements differs from the 1 of the DXF MESH records");
}

test "summary: absent mesh counts with a MESH fail" {
    try expectMeshRun(meshSum("exact", "0", "\"exact_meshes\":1"), census_mesh, model_mesh, &src_faces, "summary: mesh_owners is absent, and the DXF holds 1 MESH records and the stream 1 td40 records");
}

// ---------------------------------------------------------------------------
// MESH vertex coordinates against the td40 vertices times the $INSUNITS scale
// ---------------------------------------------------------------------------

fn modelAt(comptime verts: []const [3]f64) []const u8 {
    return mini(line_b, meshEntAt(verts, &dxf_faces, ""), block_c_empty);
}

fn movedVerts(comptime v: usize, comptime ax: usize, comptime d: f64) [test_verts.len][3]f64 {
    var out = test_verts;
    out[v][ax] += d;
    return out;
}

const sum_one = meshSum("exact", "0", one_mesh);

test "coords: a MESH that writes -0 as 0 passes" {
    try expectMeshRun(sum_one, census_mesh, comptime swap(modelAt(&test_verts), "10\n-0\n", "10\n0\n"), &src_faces, null);
}

test "coords: a MESH within 1e-9 relative of each vertex passes" {
    try expectMeshRun(sum_one, census_mesh, comptime modelAt(&movedVerts(2, 1, 2400.125 * 1e-12)), &src_faces, null);
}

test "coords: a MESH in metres with $INSUNITS 6 passes" {
    try expectMeshRun(sum_one, census_mesh, comptime swap(modelAt(&scaled(&test_verts, 0.001)), "$INSUNITS\n70\n4\n", "$INSUNITS\n70\n6\n"), &src_faces, null);
}

test "coords: a MESH in inches with $INSUNITS 1 passes" {
    try expectMeshRun(sum_one, census_mesh, comptime swap(modelAt(&scaled(&test_verts, 1.0 / 25.4)), "$INSUNITS\n70\n4\n", "$INSUNITS\n70\n1\n"), &src_faces, null);
}

test "coords: one vertex moved by 0.001 mm fails" {
    try expectMeshRun(sum_one, census_mesh, comptime modelAt(&movedVerts(2, 0, 0.001)), &src_faces, "vertex 2 is (1000.251, 2400.125, 3) where 1 times the record gives (1000.25, 2400.125, 3)");
}

test "coords: one vertex moved by 1e-6 relative fails" {
    try expectMeshRun(sum_one, census_mesh, comptime modelAt(&movedVerts(2, 1, 2400.125 * 1e-6)), &src_faces, "MESH holds the vertex count, faces and indices of the td40 record at 48, and vertex 2 is");
}

test "coords: a MESH shifted by 100 mm in x fails" {
    comptime var v = test_verts;
    inline for (&v) |*p| p[0] += 100;
    try expectMeshRun(sum_one, census_mesh, comptime modelAt(&v), &src_faces, "and vertex 0 is (100, 12.5, 3) where 1 times the record gives (-0, 12.5, 3)");
}

test "coords: a MESH with every vertex at 0 fails" {
    const zero: [test_verts.len][3]f64 = @splat(.{ 0, 0, 0 });
    try expectMeshRun(sum_one, census_mesh, comptime modelAt(&zero), &src_faces, "and vertex 0 is (0, 0, 0) where 1 times the record gives (-0, 12.5, 3)");
}

test "coords: a MESH with two vertices exchanged under the same indices fails" {
    comptime var v = test_verts;
    v[0] = test_verts[1];
    v[1] = test_verts[0];
    try expectMeshRun(sum_one, census_mesh, comptime modelAt(&v), &src_faces, "and vertex 0 is (1000.25, 12.5, 3) where 1 times the record gives (-0, 12.5, 3)");
}

test "coords: a MESH in mm with $INSUNITS 6 fails" {
    try expectMeshRun(sum_one, census_mesh, comptime swap(modelAt(&test_verts), "$INSUNITS\n70\n4\n", "$INSUNITS\n70\n6\n"), &src_faces, "and vertex 0 is (-0, 12.5, 3) where 0.001 times the record gives (-0, 0.0125, 0.003)");
}

test "coords: a MESH in metres with $INSUNITS 4 fails" {
    try expectMeshRun(sum_one, census_mesh, comptime modelAt(&scaled(&test_verts, 0.001)), &src_faces, "where 1 times the record gives (-0, 12.5, 3)");
}

test "coords: a DXF without $INSUNITS fails" {
    try expectMeshRun(sum_one, census_mesh, comptime swap(modelAt(&test_verts), "9\n$INSUNITS\n70\n4\n", ""), &src_faces, "the DXF HEADER has no $INSUNITS of mm, cm, m, in or ft");
}

test "coords: an unparsable coordinate fails" {
    try expectMeshRun(sum_one, census_mesh, comptime swap(modelAt(&test_verts), "20\n12.5\n", "20\nx\n"), &src_faces, "and vertex 0 is (-0, nan, 3)");
}

// ---------------------------------------------------------------------------
// Review 796c4ec4 R2: unreached causes bound to the census routes and the stream places
// ---------------------------------------------------------------------------

/// Q1 of review 796c4ec4. The td15 at 800 on design layer 100 places definition 1048. The td24
/// owner at 1248 is in the component group at 1148.
const nodes_q1 = [_]Node{
    .{ .off = 0, .size = 100, .td = 0 },                 .{ .off = 100, .size = 700, .td = 31, .kind = 1 },
    .{ .off = 800, .size = 200, .td = 15, .ref = 10 },   .{ .off = 1000, .size = 48, .td = 0 },
    .{ .off = 1048, .size = 100, .td = 16, .ref = 10 },  .{ .off = 1148, .size = 100, .td = 11, .alt = true },
    .{ .off = 1248, .size = 100, .td = 24 },             .{ .off = 1348, .size = 48, .td = 0 },
    .{ .off = 1396, .size = 48, .td = 0 },               .{ .off = 1444, .size = 48, .td = 0 },
};

/// Q1b. The td15 at 1248 in the component group of definition 1048 places definition 1544, which
/// holds the td24 owner at 1644.
const nodes_q1b = [_]Node{
    .{ .off = 0, .size = 100, .td = 0 },                .{ .off = 100, .size = 700, .td = 31, .kind = 1 },
    .{ .off = 800, .size = 200, .td = 15, .ref = 10 },  .{ .off = 1000, .size = 48, .td = 0 },
    .{ .off = 1048, .size = 100, .td = 16, .ref = 10 }, .{ .off = 1148, .size = 100, .td = 11, .alt = true },
    .{ .off = 1248, .size = 200, .td = 15, .ref = 11 }, .{ .off = 1448, .size = 48, .td = 0 },
    .{ .off = 1496, .size = 48, .td = 0 },              .{ .off = 1544, .size = 100, .td = 16, .ref = 11 },
    .{ .off = 1644, .size = 100, .td = 24 },            .{ .off = 1744, .size = 48, .td = 0 },
    .{ .off = 1792, .size = 48, .td = 0 },
};

/// Q2. The td15 at 800 on sheet layer 100 places definition 1048, which holds the td24 owner at
/// 1148.
const nodes_q2 = [_]Node{
    .{ .off = 0, .size = 100, .td = 0 },                .{ .off = 100, .size = 700, .td = 31, .kind = 2 },
    .{ .off = 800, .size = 200, .td = 15, .ref = 10 },  .{ .off = 1000, .size = 48, .td = 0 },
    .{ .off = 1048, .size = 100, .td = 16, .ref = 10 }, .{ .off = 1148, .size = 100, .td = 24 },
    .{ .off = 1248, .size = 48, .td = 0 },              .{ .off = 1296, .size = 48, .td = 0 },
};

fn urRow(comptime off: []const u8, comptime detail: []const u8) []const u8 {
    return "{\"schema\":\"vwx-export/1\",\"kind\":\"object\",\"source_offset\":" ++ off ++ ",\"source_ref\":null,\"node_type\":24,\"layer\":null,\"class\":null,\"hidden\":false,\"hidden_source\":null,\"class_hidden\":null,\"status\":\"unreached\",\"reason\":null,\"detail\":\"" ++ detail ++ "\",\"representation\":null,\"placements\":0}\n";
}

fn sumR2(comptime extra: []const u8, comptime diags: []const u8) []const u8 {
    return "{\"schema\":\"vwx-export/1\",\"kind\":\"summary\",\"exact\":0,\"fallback\":0,\"omitted\":0,\"alternate\":0,\"unreached\":1,\"owners\":1,\"graphic_unmapped\":0,\"metadata\":0,\"alternate_2d\":1," ++ extra ++ "\"by_node_type\":{\"24\":{\"owners\":1,\"exact\":0,\"fallback\":0,\"omitted\":0,\"alternate\":0,\"unreached\":1}},\"diagnostics\":{\"view_visibility_undecoded\":1" ++ diags ++ "},\"input_sha256\":\"aa\",\"stream_sha256\":\"bb\"}\n";
}

fn censusR2(comptime off: []const u8, comptime instances: []const u8, comptime eligible: []const u8, comptime cg: []const u8, comptime place_off: []const u8) []const u8 {
    return "{\"record\":\"header\",\"schema\":\"vwx-census/1\",\"file_sha256\":\"aa\",\"stream_sha256\":\"bb\",\"stream_bytes\":100000,\"decode_complete\":true}\n" ++
        "{\"record\":\"owner\",\"offset\":" ++ off ++ ",\"td\":24,\"status\":\"ok\",\"instances\":" ++ instances ++ ",\"eligible\":" ++ eligible ++ ",\"policy_suppressed\":{\"unaddressed\":0,\"wall_body\":0,\"component_group\":" ++ cg ++ ",\"hybrid_plugin\":0,\"hybrid_definition\":0},\"place\":\"definition\",\"place_offset\":" ++ place_off ++ ",\"selected\":{\"count\":1,\"offsets\":[" ++ off ++ "]}}\n";
}

const sum_r2_et = sumR2("\"empty_targets\":1,\"declined_2d\":0,\"declined_text\":0,", ",\"empty_target\":1");
const et_q1 = diagRow("empty_target", "800", "15", "null", "target 1048 td16: alternate_only td24:1");
const text_q1 = urRow("1248", "definition 1048: alternate_2d") ++ diag_vis ++ et_q1 ++ sum_r2_et;
const census_q1 = censusR2("1248", "1", "0", "1", "1048");
const text_q1b = urRow("1644", "definition 1544: alternate_2d") ++ diag_vis ++ et_q1 ++ sum_r2_et;
const census_q1b = censusR2("1644", "1", "0", "1", "1544");
const text_q2 = urRow("1148", "definition 1048: layer_not_exported") ++ diag_vis ++ sumR2("", "");
const census_q2 = censusR2("1148", "0", "0", "0", "1048");

/// Runs checkDiagnostics on `text` and `census_text` with the stream of `nodes` when `with_src`
/// holds. The stream_sha256 "bb" of both texts becomes the sha256 of that stream.
fn expectR2(text: []const u8, census_text: []const u8, nodes: []const Node, with_src: bool, want_fail: ?[]const u8) !void {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var src = try Source.parse(a, try buildStream(a, nodes));
    const sha = try std.fmt.allocPrint(a, "\"stream_sha256\":\"{s}\"", .{&src.sha256});
    const t = try std.mem.replaceOwned(u8, a, text, "\"stream_sha256\":\"bb\"", sha);
    const ct = try std.mem.replaceOwned(u8, a, census_text, "\"stream_sha256\":\"bb\"", sha);
    var r = Report{ .a = a, .doc = "t" };
    var c = Census{};
    try c.parse(a, &r, ct);
    try checkDiagnostics(a, &r, t, &c, null, .{ .require = true, .source = if (with_src) &src else null });
    if (want_fail) |w| {
        if (std.mem.indexOf(u8, r.out.items, w) == null) {
            std.debug.print("expected a failure containing '{s}', got:\n{s}\n", .{ w, r.out.items });
            return error.TestExpectedFailure;
        }
    } else if (r.fails != 0) {
        std.debug.print("expected no failure, got:\n{s}\n", .{r.out.items});
        return error.TestUnexpectedFailure;
    }
}

fn withAlt(comptime nodes: anytype, comptime off: u32, comptime alt: bool) @TypeOf(nodes) {
    var x = nodes;
    for (&x) |*n| if (n.off == off) {
        n.alt = alt;
    };
    return x;
}

fn withKind(comptime nodes: anytype, comptime off: u32, comptime kind: u8) @TypeOf(nodes) {
    var x = nodes;
    for (&x) |*n| if (n.off == off) {
        n.kind = kind;
    };
    return x;
}

fn withRef(comptime nodes: anytype, comptime off: u32, comptime ref: u32) @TypeOf(nodes) {
    var x = nodes;
    for (&x) |*n| if (n.off == off) {
        n.ref = ref;
    };
    return x;
}

test "R2: the stream gives definition 1048 of Q1 design reach and the owner a component group" {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const src = try Source.parse(a, try buildStream(a, &nodes_q1));
    try testing.expectEqual(@as(?u8, reach_design), src.reach.get(1048));
    try testing.expect(src.in_alt.contains(1248));
    try testing.expect(!src.in_alt.contains(1148));
    const src_b = try Source.parse(a, try buildStream(a, &nodes_q1b));
    try testing.expectEqual(@as(?u8, reach_alt), src_b.reach.get(1544));
    const src_2 = try Source.parse(a, try buildStream(a, &nodes_q2));
    try testing.expectEqual(@as(?u8, reach_sheet), src_2.reach.get(1048));
}

test "R2: Q1 alternate_2d in the placed definition passes with and without the stream" {
    try expectR2(text_q1, census_q1, &nodes_q1, true, null);
    try expectR2(text_q1, census_q1, &nodes_q1, false, null);
}

test "R2: Q1b alternate_2d in the inner definition passes" {
    try expectR2(text_q1b, census_q1b, &nodes_q1b, true, null);
}

test "R2: Q2 layer_not_exported in a sheet-only definition passes" {
    try expectR2(text_q2, census_q2, &nodes_q2, true, null);
}

test "R2: Q2 layer_not_exported in a definition fails without the stream" {
    try expectR2(text_q2, census_q2, &nodes_q2, false, "row at 1148: layer_not_exported, and the place is 'definition'");
}

test "R2: Q1 unplaced_definition from core f55a5a6e fails on the census component_group route" {
    const t = comptime swap(text_q1, "definition 1048: alternate_2d", "definition 1048: unplaced_definition");
    try expectR2(t, census_q1, &nodes_q1, false, "row at 1248: unreached, and the production census counts 1 design-layer routes");
}

test "R2: Q1 unplaced_definition from core f55a5a6e fails on the stream place" {
    const t = comptime swap(text_q1, "definition 1048: alternate_2d", "definition 1048: unplaced_definition");
    try expectR2(t, census_q1, &nodes_q1, true, "row at 1248: unplaced_definition, and stream td15 instances place definition 1048 (design true");
}

test "R2: Q1 alternate_2d fails when the census owner has an eligible route" {
    try expectR2(text_q1, censusR2("1248", "1", "1", "0", "1048"), &nodes_q1, false, "row at 1248: alternate_2d, and the census owner has 1 eligible routes and 0 component group or hybrid routes");
}

test "R2: Q1 alternate_2d fails when the stream group is no component group" {
    try expectR2(text_q1, census_q1, &comptime withAlt(nodes_q1, 1148, false), true, "row at 1248: alternate_2d, and no stream component group holds the owner or places definition 1048");
}

test "R2: Q1 alternate_2d fails when no stream td15 places the definition" {
    try expectR2(text_q1, census_q1, &comptime withRef(nodes_q1, 800, 99), true, "row at 1248: alternate_2d, and no stream component group holds the owner or places definition 1048");
}

test "R2: Q1b unplaced_definition from core f55a5a6e fails on the stream place" {
    const t = comptime swap(text_q1b, "definition 1544: alternate_2d", "definition 1544: unplaced_definition");
    try expectR2(t, census_q1b, &nodes_q1b, true, "row at 1644: unplaced_definition, and stream td15 instances place definition 1544 (design false, sheet or other false, component group true)");
}

test "R2: Q1b alternate_2d fails when a design-layer td15 also places the inner definition" {
    const n = comptime blk: {
        var x = nodes_q1b;
        x[2].ref = 11;
        break :blk x;
    };
    try expectR2(text_q1b, census_q1b, &n, true, "row at 1644: alternate_2d, and no stream component group holds the owner or places definition 1544");
}

test "R2: Q1b with the td24 unsupported_graphic rows of core f55a5a6e fails" {
    const et = comptime diagRow("empty_target", "800", "15", "\"missing_dxf_mapping\"", "target 1048 td16: unsupported_graphic td24:1");
    const ug = comptime diagRow("unsupported_graphic", "1644", "24", "\"missing_dxf_mapping\"", "td24: no DXF writer");
    const t = comptime urRow("1644", "definition 1544: alternate_2d") ++ diag_vis ++ et ++ ug ++
        sumR2("\"empty_targets\":1,\"declined_2d\":0,\"declined_text\":0,", ",\"empty_target\":1,\"unsupported_graphic\":1");
    try expectR2(t, census_q1b, &nodes_q1b, true, "diagnostic unsupported_graphic at 1644: td 24 is an outer 3D type");
    try expectR2(t, census_q1b, &nodes_q1b, true, "diagnostic empty_target at 800: class unsupported_graphic counts 1 td24 nodes, and td 24 is an outer 3D type");
}

test "R2: an alternate_only target whose owner has an eligible route fails" {
    try expectR2(text_q1, censusR2("1248", "2", "1", "1", "1048"), &nodes_q1, false, "diagnostic empty_target at 800: target 1048 draws nothing, and census owner 1248 td 24 in it has 1 routes");
}

test "R2: Q2 unplaced_definition from core f55a5a6e fails on the sheet-only place" {
    const t = comptime swap(text_q2, "layer_not_exported", "unplaced_definition");
    try expectR2(t, census_q2, &nodes_q2, true, "row at 1148: unplaced_definition, and stream td15 instances place definition 1048 (design false, sheet or other true, component group false)");
}

test "R2: Q2 not_walked fails on the sheet-only place" {
    const t = comptime swap(text_q2, "layer_not_exported", "not_walked");
    try expectR2(t, census_q2, &nodes_q2, true, "row at 1148: cause not_walked, and only stream td15 instances on sheet or other layers place definition 1048, which is layer_not_exported");
}

test "R2: Q2 layer_not_exported fails when the td15 is on a design layer" {
    try expectR2(text_q2, census_q2, &comptime withKind(nodes_q2, 100, 1), true, "row at 1148: layer_not_exported, and the place is 'definition'");
}

test "R2: a not_walked row in an unplaced definition fails" {
    const t = comptime swap(text_q2, "layer_not_exported", "not_walked");
    try expectR2(t, census_q2, &comptime withRef(nodes_q2, 800, 99), true, "row at 1148: cause not_walked, and no stream td15 on a layer or in a placed definition places definition 1048, which is unplaced_definition");
}

test "R2: an unplaced_definition row in an unplaced definition passes" {
    const t = comptime swap(text_q2, "layer_not_exported", "unplaced_definition");
    try expectR2(t, census_q2, &comptime withRef(nodes_q2, 800, 99), true, null);
}

test "R2: a summary unreached count without the alternate_2d owner fails" {
    const t = comptime swap(swap(text_q1, "\"unreached\":1,\"owners\"", "\"unreached\":0,\"owners\""), "\"alternate\":0,\"unreached\":1}", "\"alternate\":0,\"unreached\":0}");
    try expectR2(t, census_q1, &nodes_q1, false, "summary unreached 0, and the production census holds 0 outer owners without a design-layer route, 1 alternate_2d owners with routes, 0 failed-placement owners with routes and 0 hidden owners with routes");
}

/// The stream, export rows and census rows of fixture `name` in fixtures/. The streams and
/// census rows are synthetic, written by fixture_gen.zig (`zig build fixtures`); the export rows
/// and DXFs are recorded exporter output (fixtures/README.md).
fn Fixture(comptime name: []const u8) type {
    return struct {
        const stream = @embedFile("fixtures/" ++ name ++ ".stream");
        const stderr = if (std.mem.eql(u8, name, "n")) withWorld(@embedFile("fixtures/n.stderr"), &n_world) else @embedFile("fixtures/" ++ name ++ ".stderr");
        const census = @embedFile("fixtures/" ++ name ++ ".census");
        const dxf = if (std.mem.eql(u8, name, "s") or std.mem.eql(u8, name, "d") or std.mem.eql(u8, name, "n")) @embedFile("fixtures/" ++ name ++ ".dxf") else "";
    };
}

/// The `world` objects of the td113 deviation rows of fixture n. The fixture binary predates
/// the field. Every INSERT in fixtures/n.dxf has scales 1, angle 0 and extrusion (0, 0, 1),
/// so each row has the identity occurrence and its detail deviation.
// Fixture n has $INSUNITS 4, so 1 DXF unit per mm. The polyface rounding is the square root
// of 3 times 0.5e-6 mm.
const identity_world = "{\"deviation_mm\":0e0,\"scale_min\":1e0,\"scale_max\":1e0,\"bound\":\"composite\",\"mirrored\":0,\"nonuniform\":0,\"rounding_mm\":8.660254037844386e-7,\"classes\":[{\"count\":1,\"mirrored\":false,\"scale_min\":1e0,\"scale_max\":1e0,\"deviation_mm\":0e0}]}";
// Two identity INSERTs place VW_BLOCK_A000.
const block_world = "{\"deviation_mm\":0e0,\"scale_min\":1e0,\"scale_max\":1e0,\"bound\":\"composite\",\"mirrored\":0,\"nonuniform\":0,\"rounding_mm\":8.660254037844386e-7,\"classes\":[{\"count\":2,\"mirrored\":false,\"scale_min\":1e0,\"scale_max\":1e0,\"deviation_mm\":0e0}]}";
const n_precision = ",\"precision\":{\"polyface_decimals\":6,\"polyface_rounding_mm\":5e-7,\"spline_decimals\":9,\"spline_rounding_mm\":5e-10}";
const n_world = [_]struct { u64, []const u8 }{
    .{ 1292, identity_world },
    .{ 2064, "{\"deviation_mm\":3.433e-3,\"scale_min\":1e0,\"scale_max\":1e0,\"bound\":\"composite\",\"mirrored\":0,\"nonuniform\":0,\"rounding_mm\":8.660254037844386e-7,\"classes\":[{\"count\":1,\"mirrored\":false,\"scale_min\":1e0,\"scale_max\":1e0,\"deviation_mm\":3.433e-3}]}" },
    .{ 4940, identity_world },
    .{ 17356, block_world },
};

/// `rows` with `,"world":` and the object of `add` before the closing brace of each row whose
/// source_offset `add` names.
/// The summary row gets `n_precision` before its input_sha256.
fn withWorld(comptime rows: []const u8, comptime add: []const struct { u64, []const u8 }) []const u8 {
    @setEvalBranchQuota(1_000_000);
    comptime var out: []const u8 = "";
    comptime var it = std.mem.splitScalar(u8, rows, '\n');
    inline while (comptime it.next()) |line| {
        comptime var l: []const u8 = line;
        inline for (add) |x| {
            if (comptime std.mem.indexOf(u8, line, std.fmt.comptimePrint("\"source_offset\":{d},", .{x[0]})) != null)
                l = line[0 .. line.len - 1] ++ ",\"world\":" ++ x[1] ++ "}";
        }
        if (comptime std.mem.indexOf(u8, line, "\"kind\":\"summary\"") != null) {
            const at = comptime std.mem.indexOf(u8, line, ",\"input_sha256\"").?;
            l = line[0..at] ++ n_precision ++ line[at..];
        }
        out = out ++ l ++ (if (it.index != null) "\n" else "");
    }
    return out;
}

/// Run `checkDiagnostics` with the source `stream` on the rows `stderr` and the census `census`.
/// Return the report output and the failure count.
fn fixtureCheck(a: Allocator, stream: []const u8, stderr: []const u8, census: []const u8) !struct { fails: usize, out: []const u8 } {
    var src = try Source.parse(a, stream);
    var r = Report{ .a = a, .doc = "fixture" };
    var c = Census{};
    try c.parse(a, &r, census);
    try checkDiagnostics(a, &r, stderr, &c, null, .{ .require = true, .source = &src });
    return .{ .fails = r.fails, .out = r.out.items };
}

/// Expect `fixtureCheck` to pass when `want` is null, or to fail with a line holding `want`.
fn expectFixture(a: Allocator, stream: []const u8, stderr: []const u8, census: []const u8, want: ?[]const u8) !void {
    const x = try fixtureCheck(a, stream, stderr, census);
    const ok = if (want) |w| x.fails > 0 and std.mem.indexOf(u8, x.out, w) != null else x.fails == 0;
    if (!ok) {
        std.debug.print("expected {s}, got:\n{s}\n", .{ want orelse "no failure", x.out });
        return error.TestUnexpectedResult;
    }
}

/// `text` with every occurrence of `old` replaced by `new`. `old` must occur.
fn fixtureSwap(a: Allocator, text: []const u8, old: []const u8, new: []const u8) ![]const u8 {
    if (std.mem.indexOf(u8, text, old) == null) return error.TestUnexpectedResult;
    return std.mem.replaceOwned(u8, a, text, old, new);
}

/// `text` without the line that holds `needle`.
fn fixtureDrop(a: Allocator, text: []const u8, needle: []const u8) ![]const u8 {
    const at = std.mem.indexOf(u8, text, needle) orelse return error.TestUnexpectedResult;
    const start = if (std.mem.lastIndexOfScalar(u8, text[0..at], '\n')) |n| n + 1 else 0;
    const end = if (std.mem.indexOfScalarPos(u8, text, at, '\n')) |n| n + 1 else text.len;
    return std.mem.concat(a, u8, &.{ text[0..start], text[end..] });
}

/// The generator writes the reference list of 64 entries as the last node. Entry n holds
/// 0x1000 n.
fn fixtureRefEntry(stream: []const u8, n: usize) usize {
    return stream.len - 12 * 64 + 12 * n;
}

const fixture_names = .{ "u1", "u1z", "u2", "u2z", "u3", "u3z", "u4", "u4z", "u5", "u5z", "g-failed", "g-failedz", "g-alternate", "g-alternatez", "g-sheet", "g-sheetz", "g-unplaced", "g-unplacedz", "g-mixed", "g-mixedz", "g-written", "g-writtenz", "p-written", "p-failed", "p-outer" };

test "fixtures: the review R5 U1 to U5 rows, the component group routes and the plug-in routes pass" {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    inline for (fixture_names) |n| {
        const F = Fixture(n);
        try expectFixture(a, F.stream, F.stderr, F.census, null);
    }
    // The failed-placement owners with census routes. Each counts in the summary unreached.
    inline for (.{ .{ "u1", "2" }, .{ "u3", "1" }, .{ "u5", "2" }, .{ "g-mixed", "2" }, .{ "p-failed", "2" }, .{ "p-outer", "3" } }) |k| {
        const F = Fixture(k[0]);
        const x = try fixtureCheck(a, F.stream, F.stderr, F.census);
        try testing.expect(std.mem.indexOf(u8, x.out, "\tunreached_failed_with_routes\t" ++ k[1] ++ "\n") != null);
    }
}

test "fixtures: a failed cause fails without its source-bound diagnostic" {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const U1 = Fixture("u1");
    const deg = "\"code\":\"degenerate_transform\",\"source_offset\":964";
    // The degenerate_transform row is removed.
    try expectFixture(a, U1.stream, try fixtureDrop(a, U1.stderr, deg), U1.census, "row at 2004: unreached, and the production census counts 1 design-layer routes");
    // The row names another failed code.
    try expectFixture(a, U1.stream, try fixtureSwap(a, U1.stderr, deg, "\"code\":\"nonfinite_transform\",\"source_offset\":964"), U1.census, "row at 2004: cause degenerate_transform, and the failed placements that reach node 1924 give nonfinite_transform");
    // The row names the td15 at 684, which places empty target 10 and reaches no failed definition.
    try expectFixture(a, U1.stream, try fixtureSwap(a, U1.stderr, deg, "\"code\":\"degenerate_transform\",\"source_offset\":684"), U1.census, "row at 2004: unreached, and the production census counts 1 design-layer routes");
    // The identity td15 at 684 places definition 30, which is then written.
    const good = try a.dupe(u8, U1.stream);
    std.mem.writeInt(u32, good[684 + 142 ..][0..4], 30, .little);
    try expectFixture(a, good, U1.stderr, U1.census, "row at 2004: unreached, and the production census counts 1 design-layer routes");
    // The reference-list entry of ref 30 holds the address of ref 11. Definition 11 is the
    // later td16 with that address, so the failed td15 places 11.
    const bad = try a.dupe(u8, U1.stream);
    std.mem.writeInt(u64, bad[fixtureRefEntry(bad, 30)..][0..8], 0x1000 * 11, .little);
    try expectFixture(a, bad, U1.stderr, U1.census, "row at 2004: unreached, and the production census counts 1 design-layer routes");
    // A failed cause in a definition that no td15 places.
    const G = Fixture("g-unplaced");
    try expectFixture(a, G.stream, try fixtureSwap(a, G.stderr, "definition 764: unplaced_definition", "definition 764: degenerate_transform"), G.census, "row at 844: cause degenerate_transform, and no failed td15 or td86 diagnostic reaches definition 764");
}

test "fixtures: a census cycle owner passes only with a source-bound failed cause" {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const U3 = Fixture("u3");
    try expectFixture(a, U3.stream, try fixtureDrop(a, U3.stderr, "\"code\":\"degenerate_transform\",\"source_offset\":964"), U3.census, "row at 5382: unreached, and the census owner is not ok with a route count");
    try expectFixture(a, U3.stream, try fixtureSwap(a, U3.stderr, "definition 5302: degenerate_transform", "definition 5302: not_walked"), U3.census, "row at 5382: unreached, and the census owner is not ok with a route count");
}

test "fixtures: a failed td86 plug-in binds the owners and the definitions below it" {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const P = Fixture("p-failed");
    const nf = "\"code\":\"nonfinite_transform\",\"source_offset\":1810";
    try expectFixture(a, P.stream, try fixtureDrop(a, P.stderr, nf), P.census, "row at 2146: unreached, and the production census counts 1 design-layer routes");
    try expectFixture(a, P.stream, try fixtureDrop(a, P.stderr, nf), P.census, "row at 3352: unreached, and the production census counts 1 design-layer routes");
    try expectFixture(a, P.stream, try fixtureSwap(a, P.stderr, nf, "\"code\":\"degenerate_transform\",\"source_offset\":1810"), P.census, "row at 2146: cause nonfinite_transform, and the failed placements that reach node 1810 give degenerate_transform");
}

test "fixtures: an owner in a component group of a definition takes alternate_2d from a design route and layer_not_exported from a sheet route" {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    // Review R5 probe U7. The row of core 796c60cc.
    const G = Fixture("g-failed");
    try expectFixture(a, G.stream, try fixtureSwap(a, G.stderr, "definition 2170: alternate_2d", "definition 2170: degenerate_transform"), G.census, "row at 3016: cause degenerate_transform, and the owner is in a component group of placed definition 2170, which is alternate_2d");
    const S = Fixture("g-sheet");
    const grp = "\"source_offset\":3780,";
    const row = S.stderr[std.mem.indexOf(u8, S.stderr, grp).?..];
    const line = row[0..std.mem.indexOfScalar(u8, row, '\n').?];
    for ([_][]const u8{ "alternate_2d", "not_walked", "degenerate_transform" }) |cause| {
        const new = try fixtureSwap(a, line, "definition 2934: layer_not_exported", try std.fmt.allocPrint(a, "definition 2934: {s}", .{cause}));
        const t = try fixtureSwap(a, S.stderr, line, new);
        const want = if (std.mem.eql(u8, cause, "alternate_2d"))
            "row at 3780: alternate_2d, and no stream component group holds the owner or places definition 2934"
        else
            try std.fmt.allocPrint(a, "row at 3780: cause {s}, and only stream td15 instances on sheet or other layers place definition 2934, which is layer_not_exported", .{cause});
        try expectFixture(a, S.stream, t, S.census, want);
    }
}

/// Run the checks of src `main` on the DXF `dxf` of a generator fixture.
const CheckOut = struct { fails: usize, out: []const u8 };

fn fixtureDxfCheck(a: Allocator, dxf: []const u8, stream: []const u8, stderr: []const u8, census: []const u8) !CheckOut {
    return fixtureDxfCheckCap(a, dxf, stream, stderr, census, occ_cap);
}

fn fixtureDxfCheckCap(a: Allocator, dxf: []const u8, stream: []const u8, stderr: []const u8, census: []const u8, cap: usize) !CheckOut {
    var r = Report{ .a = a, .doc = "fixture" };
    var d = try Dxf.init(a, &r);
    d.occ_cap = cap;
    // A test cap below export_cap stands for the product cap too.
    d.export_cap = @min(cap, export_cap);
    try d.parse(dxf);
    var c = Census{};
    try c.parse(a, &r, census);
    var src = try Source.parse(a, stream);
    try checkDiagnostics(a, &r, stderr, &c, &d, .{ .require = true, .source = &src });
    return .{ .fails = r.fails, .out = r.out.items };
}

/// Expect `fixtureDxfCheck` of fixture `s` to pass when `want` is null, or to fail with a
/// line holding `want`.
fn expectSource(a: Allocator, dxf: []const u8, stream: []const u8, want: ?[]const u8) !void {
    const S = Fixture("s");
    const x = try fixtureDxfCheck(a, dxf, stream, S.stderr, S.census);
    const ok = if (want) |w| x.fails > 0 and std.mem.indexOf(u8, x.out, w) != null else x.fails == 0;
    if (!ok) {
        std.debug.print("expected {s}, got:\n{s}\n", .{ want orelse "no failure", x.out });
        return error.TestUnexpectedResult;
    }
}

/// The `VWX_SOURCE` xdata of node `off` in fixture `s`.
fn sourceXdata(a: Allocator, dxf: []const u8, off: u64) ![]const u8 {
    const head = try std.fmt.allocPrint(a, "1001\nVWX_SOURCE\n1071\n{d}\n", .{off});
    const at = std.mem.indexOf(u8, dxf, head) orelse return error.TestUnexpectedResult;
    var end = at + head.len;
    for (0..4) |_| end = std.mem.indexOfScalarPos(u8, dxf, std.mem.indexOfScalarPos(u8, dxf, end, '\n').? + 1, '\n').? + 1;
    return dxf[at..end];
}

/// `dxf` with the first `old` after the `100 AcDbEntity` of the entity of node `off` replaced
/// by `new`.
fn sourceEdit(a: Allocator, dxf: []const u8, off: u64, old: []const u8, new: []const u8) ![]const u8 {
    const x = try sourceXdata(a, dxf, off);
    const end = @intFromPtr(x.ptr) - @intFromPtr(dxf.ptr) + x.len;
    const start = std.mem.lastIndexOf(u8, dxf[0..end], "100\nAcDbEntity\n").?;
    const at = start + (std.mem.indexOf(u8, dxf[start..end], old) orelse return error.TestUnexpectedResult);
    return std.mem.concat(a, u8, &.{ dxf[0..at], new, dxf[at + old.len ..] });
}

/// Fixture `s` node offsets. The generator prints them.
const s_mesh_vis = 1060;
const s_mesh_own = 1686;
const s_mesh_up = 2424;
const s_inst = 3130;
const s_inst_hidden = 3410;
const s_plugin = 3690;
const s_layer_hidden = 4844;
const s_mesh_hl = 5528;
const s_mesh_block_hidden = 8312;
const s_class_hidden = 0;

test "source join: fixture s passes, with 12 tagged entities, 6 on off layers and 3 bound INSERTs" {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const S = Fixture("s");
    const x = try fixtureDxfCheck(a, S.dxf, S.stream, S.stderr, S.census);
    if (x.fails != 0) std.debug.print("{s}\n", .{x.out});
    try testing.expectEqual(@as(usize, 0), x.fails);
    for ([_][]const u8{ "\tsource_join_entities\t12\n", "\tsource_join_hidden\t6\n", "\tsource_join_archive_layer\tl (hidden)\t5\n", "\tsource_join_archive_layer\t0 (hidden)\t1\n", "\tsource_join_inserts\t3\t0\n", "\tdxf_untagged_entities\t0\n" }) |k|
        try testing.expect(std.mem.indexOf(u8, x.out, k) != null);
}

/// `dxf` with every group of code 1000 or above removed.
fn stripXdata(a: Allocator, dxf: []const u8) ![]const u8 {
    var out: ArrayList(u8) = .empty;
    var it = std.mem.splitScalar(u8, dxf, '\n');
    while (it.next()) |code| {
        const value = it.next() orelse {
            try out.appendSlice(a, code);
            break;
        };
        const c = std.fmt.parseInt(u32, std.mem.trim(u8, code, " \r"), 10) catch 0;
        if (c >= 1000) continue;
        try out.appendSlice(a, code);
        try out.append(a, '\n');
        try out.appendSlice(a, value);
        try out.append(a, '\n');
    }
    return out.items;
}

test "C5: a complete-route DXF without VWX_SOURCE xdata fails, and the untagged check passes it" {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const S = Fixture("s");
    const bare = try stripXdata(a, S.dxf);
    try testing.expect(std.mem.indexOf(u8, bare, "1001\nVWX_SOURCE") == null);
    try expectSource(a, bare, S.stream, "none carries VWX_SOURCE xdata on the complete route");
    var r = Report{ .a = a, .doc = "untagged" };
    var d = try Dxf.init(a, &r);
    try d.parse(bare);
    try testing.expectEqual(@as(usize, 0), r.fails);
}

test "source join: a missing, corrupt or swapped identity fails" {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const S = Fixture("s");
    const xv = try sourceXdata(a, S.dxf, s_mesh_vis);
    // Missing xdata.
    const gone = try fixtureSwap(a, S.dxf, xv, "");
    try expectSource(a, gone, S.stream, "MESH has no VWX_SOURCE xdata");
    try expectSource(a, gone, S.stream, "td40 record at 1060 has no row, and 0 DXF MESH records carry its VWX_SOURCE offset");
    // A value with the wrong group code.
    try expectSource(a, try fixtureSwap(a, S.dxf, xv, "1001\nVWX_SOURCE\n1071\n1060\n1071\n40\n1071\n3\n1071\n0\n1071\n376\n"), S.stream, "VWX_SOURCE xdata of MESH does not hold 1071 offset, 1070 type, 1071 index, 1071 part and 1071 scope");
    // Corrupt offset, type, index, part and scope.
    for ([_]struct { []const u8, []const u8 }{
        .{ "1001\nVWX_SOURCE\n1071\n1061\n1070\n40\n1071\n3\n1071\n0\n1071\n376\n", "MESH with VWX_SOURCE 1061, and the stream chain holds no node there" },
        .{ "1001\nVWX_SOURCE\n1071\n1060\n1070\n24\n1071\n3\n1071\n0\n1071\n376\n", "MESH with VWX_SOURCE 1060 names td 24, and the stream node is td 40" },
        .{ "1001\nVWX_SOURCE\n1071\n1060\n1070\n40\n1071\n4\n1071\n0\n1071\n376\n", "MESH with VWX_SOURCE 1060 names census index 4, and the node has index 3" },
        .{ "1001\nVWX_SOURCE\n1071\n1060\n1070\n40\n1071\n3\n1071\n1\n1071\n376\n", "MESH of node 1060 is part 1, and the DXF holds 1 entities of the node" },
        .{ "1001\nVWX_SOURCE\n1071\n1060\n1070\n40\n1071\n3\n1071\n0\n1071\n4844\n", "MESH with VWX_SOURCE 1060 names scope 4844, and the nearest td31, td16 or td86 container of the node is 376" },
    }) |c| try expectSource(a, try fixtureSwap(a, S.dxf, xv, c[0]), S.stream, c[1]);
    // The MESH records of 1060 and 5528 trade their xdata. The two quads have one vertex
    // count and face list, so the coordinate multiset still matches.
    const xh = try sourceXdata(a, S.dxf, s_mesh_hl);
    const t1 = try fixtureSwap(a, S.dxf, xv, "@1@");
    const t2 = try fixtureSwap(a, t1, xh, xv);
    const traded = try fixtureSwap(a, t2, "@1@", xh);
    try expectSource(a, traded, S.stream, "MESH with VWX_SOURCE 5528: vertex 0 is (1200, -1200, -30), and 1 times the td40 record gives (3200, -1200, -30)");
    const tx = try fixtureDxfCheck(a, traded, S.stream, Fixture("s").stderr, S.census);
    try testing.expect(std.mem.indexOf(u8, tx.out, "matches no td40 record") == null);
    // The td15 INSERT and the td86 INSERT trade their xdata.
    const xi = try sourceXdata(a, S.dxf, s_inst);
    const xp = try sourceXdata(a, S.dxf, s_plugin);
    const v1 = try fixtureSwap(a, S.dxf, xi, "@1@");
    const v2 = try fixtureSwap(a, v1, xp, xi);
    const ins = try fixtureSwap(a, v2, "@1@", xp);
    try expectSource(a, ins, S.stream, "INSERT of node 3690 places block vw_block_a000 of scope 6920, and the node places 3690");
}

/// `dxf` with the entities of block `name` removed.
fn emptyBlock(a: Allocator, dxf: []const u8, name: []const u8) ![]const u8 {
    const head = try std.fmt.allocPrint(a, "3\n{s}\n1\n\n", .{name});
    const start = (std.mem.indexOf(u8, dxf, head) orelse return error.TestUnexpectedResult) + head.len;
    const end = std.mem.indexOfPos(u8, dxf, start, "0\nENDBLK\n").?;
    return std.mem.concat(a, u8, &.{ dxf[0..start], dxf[end..] });
}

/// Expect `fixtureDxfCheck` of fixture `s` with `dxf` to report `kv` and to hold a failure
/// with `want`, or no INSERT failure when `want` is null.
fn expectInsertBinding(a: Allocator, dxf: []const u8, kv: []const u8, want: ?[]const u8) !void {
    const S = Fixture("s");
    const x = try fixtureDxfCheck(a, dxf, S.stream, S.stderr, S.census);
    const ok = std.mem.indexOf(u8, x.out, kv) != null and if (want) |w| std.mem.indexOf(u8, x.out, w) != null else std.mem.indexOf(u8, x.out, ": INSERT of node") == null;
    if (!ok) {
        std.debug.print("expected {s} and {s}, got:\n{s}\n", .{ kv, want orelse "no INSERT failure", x.out });
        return error.TestUnexpectedResult;
    }
}

test "C4: an INSERT of an empty block binds through the other INSERTs of its definition" {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const S = Fixture("s");
    const bare = try emptyBlock(a, try emptyBlock(a, S.dxf, "VW_BLOCK_A000"), "VW_BLOCK_E6A");
    try expectInsertBinding(a, bare, "source_join_inserts\t0\t3\n", null);
    // The td86 at s_plugin places its own block, and the td15 at s_inst places definition 6920.
    const shared = try sourceEdit(a, bare, s_plugin, "VW_BLOCK_E6A", "VW_BLOCK_A000");
    try expectInsertBinding(a, shared, "source_join_inserts\t0\t", "places definition 3690 through block vw_block_a000, and another INSERT places definition 6920 through it");
    const split = try sourceEdit(a, bare, s_inst, "VW_BLOCK_A000", "VW_BLOCK_E6A");
    try expectInsertBinding(a, split, "source_join_inserts\t0\t", "INSERT of node 3410 places definition 6920 through block vw_block_a000, and block vw_block_e6a holds that definition");
    // The block of definition 6920 keeps its entities, and an INSERT of 6920 names the empty block.
    const one = try emptyBlock(a, S.dxf, "VW_BLOCK_E6A");
    try expectInsertBinding(a, one, "source_join_inserts\t2\t1\n", null);
    try expectInsertBinding(a, try sourceEdit(a, one, s_inst, "VW_BLOCK_A000", "VW_BLOCK_E6A"), "source_join_inserts\t", "INSERT of node 3130 places definition 6920 through block vw_block_e6a, and block vw_block_a000 holds that definition");
}

/// A td55 record with `declared` at +88 and the entries in `ents` from +92. A ref 0 entry with
/// no characters and length 0 writes the two padding words. `len` overrides the byte length of
/// an entry when it is nonzero. The record has at least 104 bytes.
fn nameRec(a: Allocator, declared: u32, ents: []const struct { ref: u32, chars: []const u16, len: u32 = 0 }) ![]u8 {
    var b: ArrayList(u8) = .empty;
    try b.appendNTimes(a, 0, 88);
    try b.appendSlice(a, &std.mem.toBytes(std.mem.nativeToLittle(u32, declared)));
    for (ents) |e| {
        const len: u32 = if (e.len != 0) e.len else @intCast(2 * e.chars.len);
        try b.appendSlice(a, &std.mem.toBytes(std.mem.nativeToLittle(u32, e.ref)));
        try b.appendSlice(a, &std.mem.toBytes(std.mem.nativeToLittle(u32, len)));
        for (e.chars) |c| try b.appendSlice(a, &std.mem.toBytes(std.mem.nativeToLittle(u16, c)));
    }
    if (b.items.len < 104) try b.appendNTimes(a, 0, 104 - b.items.len);
    return b.items;
}

test "binding followups: readNames steps over padding, writes ? and stops at the declared count or a bad length" {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    // Declared 4 gives 3 entries. The empty name of ref 6 counts as an entry, the second ref 5
    // replaces the first, and ref 7 lies past the count.
    const t = try readNames(a, try nameRec(a, 4, &.{
        .{ .ref = 0, .chars = &.{} },
        .{ .ref = 5, .chars = &.{ 'A', 0xf6, 'b' } },
        .{ .ref = 6, .chars = &.{ 0, 'x' } },
        .{ .ref = 5, .chars = &.{ ' ', 'S', 'o', 'f', 'a', ' ' } },
        .{ .ref = 7, .chars = &.{'Q'} },
    }));
    try testing.expectEqual(@as(u32, 1), t.count());
    try testing.expectEqualStrings(" Sofa ", t.get(5).?);
    const u = try readNames(a, try nameRec(a, 10, &.{
        .{ .ref = 8, .chars = &.{ 'x', 1 } },
        .{ .ref = 9, .chars = &.{'y'}, .len = 3 },
        .{ .ref = 10, .chars = &.{'z'} },
    }));
    try testing.expectEqual(@as(u32, 1), u.count());
    try testing.expectEqualStrings("x?", u.get(8).?);
    try testing.expectEqual(@as(u32, 0), (try readNames(a, try nameRec(a, 0, &.{.{ .ref = 8, .chars = &.{'x'} }}))).count());
}

/// `fixtureDxfCheck` of fixture `s` with `dxf`, after `names` replaces `Source.names`. Fixture
/// `s` holds no td55. Definition 6920 has ref 10 at +0x1a and the td86 at s_plugin has ref 0.
fn namedCheck(a: Allocator, dxf: []const u8, names: []const struct { u32, []const u8 }) !CheckOut {
    const S = Fixture("s");
    var r = Report{ .a = a, .doc = "fixture" };
    var d = try Dxf.init(a, &r);
    try d.parse(dxf);
    var c = Census{};
    try c.parse(a, &r, S.census);
    var src = try Source.parse(a, S.stream);
    try testing.expectEqual(@as(u32, 0), src.names.count());
    for (names) |n| try src.names.put(a, n[0], n[1]);
    try checkDiagnostics(a, &r, S.stderr, &c, &d, .{ .require = true, .source = &src });
    return .{ .fails = r.fails, .out = r.out.items };
}

/// Expect `namedCheck` to report each of `kvs` and to fail with `want`, or to hold no INSERT
/// failure when `want` is null. An empty block drops MESH records, so the summary checks fail.
fn expectNamed(a: Allocator, dxf: []const u8, names: []const struct { u32, []const u8 }, kvs: []const []const u8, want: ?[]const u8) !void {
    const x = try namedCheck(a, dxf, names);
    var ok = if (want) |w| std.mem.indexOf(u8, x.out, w) != null else std.mem.indexOf(u8, x.out, ": INSERT of node") == null;
    for (kvs) |kv| ok = ok and std.mem.indexOf(u8, x.out, kv) != null;
    if (!ok) {
        std.debug.print("expected the kvs and {s}, got:\n{s}\n", .{ want orelse "no INSERT failure", x.out });
        return error.TestUnexpectedResult;
    }
}

test "binding followups: blocks with name-table names bind their INSERTs by name" {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const S = Fixture("s");
    const named = try fixtureSwap(a, try fixtureSwap(a, S.dxf, "VW_BLOCK_A000", "Sofa"), "VW_BLOCK_E6A", "Lamp");
    const sofa_lamp = [_]struct { u32, []const u8 }{ .{ 10, "Sofa" }, .{ 0, "Lamp" } };
    try expectNamed(a, named, &sofa_lamp, &.{"source_join_insert_names\t0\t3\n"}, null);
    try testing.expectEqual(@as(usize, 0), (try namedCheck(a, named, &sofa_lamp)).fails);
    // The two empty blocks trade the INSERT of the td15 at s_inst and of the td86 at s_plugin.
    const bare = try emptyBlock(a, try emptyBlock(a, named, "Sofa"), "Lamp");
    const single = try dropEntity(a, bare, s_inst_hidden);
    try expectNamed(a, single, &sofa_lamp, &.{"source_join_inserts\t0\t2\n"}, null);
    const swapped = try sourceEdit(a, try sourceEdit(a, single, s_inst, "Sofa", "Lamp"), s_plugin, "Lamp", "Sofa");
    try expectNamed(a, swapped, &sofa_lamp, &.{}, "INSERT of node 3130 names block lamp, and src/record_attrs.zig blockName names the block of container 6920 from name-table name sofa");
    try expectNamed(a, swapped, &sofa_lamp, &.{}, "INSERT of node 3690 names block sofa, and src/record_attrs.zig blockName names the block of container 3690 from name-table name lamp");
    // A named definition whose blocks keep the VW_BLOCK names.
    try expectNamed(a, S.dxf, &.{.{ 10, "Sofa" }}, &.{}, "INSERT of node 3130 names block vw_block_a000, and src/record_attrs.zig blockName names the block of container 6920 from name-table name sofa");
    // `dxfName` trims spaces and writes `_` for `:` and `?`.
    const clean = try fixtureSwap(a, S.dxf, "VW_BLOCK_A000", "So_fa_");
    try testing.expectEqual(@as(usize, 0), (try namedCheck(a, clean, &.{.{ 10, "  So:fa? \t" }})).fails);
}

test "binding followups: blockMatch takes the base and the blockName collision names" {
    const sofa = BlockBase{ .name = "sofa", .named = true };
    const bare = BlockBase{ .name = "vw_block_a000", .named = false };
    try testing.expectEqual(.exact, blockMatch("sofa", sofa));
    try testing.expectEqual(.suffixed, blockMatch("sofa_12", sofa));
    try testing.expectEqual(.suffixed, blockMatch("_1", bare));
    for ([_][]const u8{ "sofa_", "sofa_0", "sofa_01", "sofa_1a", "sof", "lamp_1", "_1" }) |n|
        try testing.expectEqual(.other, blockMatch(n, sofa));
    for ([_][]const u8{ "vw_block_a000_1", "vw_block_e6a", "_0" }) |n|
        try testing.expectEqual(.other, blockMatch(n, bare));
    const long = BlockBase{ .name = "x" ** 100, .named = true };
    try testing.expectEqual(.suffixed, blockMatch("x" ** 96 ++ "_3", long));
    try testing.expectEqual(.other, blockMatch("x" ** 100 ++ "_3", long));
}

test "binding followups: two containers with one name take the collision name and count as shared" {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const S = Fixture("s");
    const two = try fixtureSwap(a, try fixtureSwap(a, S.dxf, "VW_BLOCK_A000", "Sofa"), "VW_BLOCK_E6A", "Sofa_1");
    const names = [_]struct { u32, []const u8 }{ .{ 10, "Sofa" }, .{ 0, "Sofa " } };
    try expectNamed(a, two, &names, &.{"source_join_insert_bases\t3\t0\t1\t1\n"}, null);
    try testing.expectEqual(@as(usize, 0), (try namedCheck(a, two, &names)).fails);
    try expectNamed(a, S.dxf, &.{}, &.{"source_join_insert_bases\t0\t3\t0\t0\n"}, null);
}

test "binding followups: two containers whose names clean to one base bind through their entities, and empty blocks of that base stay undecided" {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const S = Fixture("s");
    // `dxfName` writes `_` for `:` and for `?`, so both names clean to `So_fa`.
    const names = [_]struct { u32, []const u8 }{ .{ 10, "So:fa" }, .{ 0, "So?fa" } };
    const two = try fixtureSwap(a, try fixtureSwap(a, S.dxf, "VW_BLOCK_A000", "So_fa"), "VW_BLOCK_E6A", "So_fa_1");
    const base = try namedCheck(a, two, &names);
    try testing.expectEqual(@as(usize, 0), base.fails);
    try testing.expect(std.mem.indexOf(u8, base.out, "\tsource_join_insert_bases\t3\t0\t1\t1\n") != null);
    try testing.expect(std.mem.indexOf(u8, base.out, "\tsource_join_insert_swap_undecided\t0\n") != null);
    try testing.expect(std.mem.indexOf(u8, base.out, "UNDECIDED") == null);
    // Each block holds tagged entities, so their scope rejects a swapped reference.
    try expectNamed(a, try sourceEdit(a, two, s_inst, "So_fa", "So_fa_1"), &names, &.{}, "INSERT of node 3130 places block so_fa_1 of scope 3690, and the node places 6920");
    try expectNamed(a, try sourceEdit(a, two, s_plugin, "So_fa_1", "So_fa"), &names, &.{}, "INSERT of node 3690 places block so_fa of scope 6920, and the node places 3690");
    // Two empty blocks of the base bind through one INSERT each, so both orders are undecided.
    const single = try dropEntity(a, try emptyBlock(a, try emptyBlock(a, two, "So_fa_1"), "So_fa"), s_inst_hidden);
    const swapped = try sourceEdit(a, try sourceEdit(a, single, s_inst, "So_fa", "So_fa_1"), s_plugin, "So_fa_1", "So_fa");
    for ([_][]const u8{ single, swapped }) |d| {
        const x = try namedCheck(a, d, &names);
        try testing.expect(std.mem.indexOf(u8, x.out, ": INSERT of node") == null);
        try testing.expect(std.mem.indexOf(u8, x.out, "\tsource_join_insert_swap_undecided\t1\n") != null);
        try testing.expect(std.mem.indexOf(u8, x.out, "share base name so_fa, their blocks hold no tagged entities") != null);
    }
    // Empty blocks of two bases bind by name.
    const lamp = [_]struct { u32, []const u8 }{ .{ 10, "Sofa" }, .{ 0, "Lamp" } };
    const other = try dropEntity(a, try emptyBlock(a, try emptyBlock(a, try fixtureSwap(a, try fixtureSwap(a, S.dxf, "VW_BLOCK_A000", "Sofa"), "VW_BLOCK_E6A", "Lamp"), "Sofa"), "Lamp"), s_inst_hidden);
    try testing.expect(std.mem.indexOf(u8, (try namedCheck(a, other, &lamp)).out, "\tsource_join_insert_swap_undecided\t0\n") != null);
}

test "source join: a hidden entity goes on its off layer, follows the hidden layer, the hidden class and the hidden container class, and --match-vectorworks fails it by case" {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const S = Fixture("s");
    const on = "AcDbEntity\n8\nL (hidden)\n";
    const off = "AcDbEntity\n8\nL\n";
    // Hidden layer: the entity moves to the visible layer.
    try expectSource(a, try sourceEdit(a, S.dxf, s_mesh_hl, on, off), S.stream, "MESH of node 5528 is on layer l, and the layer and class records of scope 4844 give hidden 1");
    // Hidden layer: the stream layer becomes visible.
    const vis_layer = try a.dupe(u8, S.stream);
    std.mem.writeInt(i16, vis_layer[s_layer_hidden + layer_hidden_at ..][0..2], 0, .little);
    try expectSource(a, S.dxf, vis_layer, "MESH of node 5528 is on layer l (hidden), and the layer and class records of scope 4844 give hidden 0");
    // Hidden class of the node.
    try expectSource(a, try sourceEdit(a, S.dxf, s_mesh_own, on, off), S.stream, "MESH of node 1686 is on layer l, and the layer and class records of scope 376 give hidden 1");
    const vis_class = try a.dupe(u8, S.stream);
    std.mem.writeInt(i16, vis_class[s_class_hidden + class_visibility_at ..][0..2], 0, .little);
    try expectSource(a, S.dxf, vis_class, "MESH of node 1686 is on layer l (hidden), and the layer and class records of scope 376 give hidden 0");
    // Hidden class of the container. The node class is visible.
    try expectSource(a, try sourceEdit(a, S.dxf, s_mesh_up, on, off), S.stream, "MESH of node 2424 is on layer l, and the layer and class records of scope 376 give hidden 1");
    try expectSource(a, try sourceEdit(a, S.dxf, s_inst_hidden, on, off), S.stream, "INSERT of node 3410 is on layer l, and the layer and class records of scope 376 give hidden 1");
    // A visible entity moves to the off layer.
    try expectSource(a, try sourceEdit(a, S.dxf, s_mesh_vis, off, on), S.stream, "MESH of node 1060 is on layer l (hidden), and the layer and class records of scope 376 give hidden 0");
    // A hidden entity on its off layer gains group 60.
    try expectSource(a, try sourceEdit(a, S.dxf, s_mesh_own, on, "AcDbEntity\n60\n1\n8\nL (hidden)\n"), S.stream, "MESH of node 1686 has group 60 1, and the complete route writes a hidden entity on an off layer");
    // The off layer is on.
    const layer_on = try fixtureSwap(a, S.dxf, "2\nL (hidden)\n70\n0\n62\n-7\n", "2\nL (hidden)\n70\n0\n62\n7\n");
    try expectSource(a, layer_on, S.stream, "MESH of node 1686 is on off layer l (hidden), and its LAYER record has no negative group 62");
    // The off layer of another source layer.
    const other = try std.mem.replaceOwned(u8, a, S.dxf, "L (hidden)\n", "K (hidden)\n");
    try expectSource(a, other, S.stream, "MESH of node 1686 is on layer k (hidden), and src/writer2d.zig LayerRule.archive gives the hidden node on td31 376 layer l (hidden)");
    // A hidden block entity on another off layer.
    try expectSource(a, try sourceEdit(a, S.dxf, s_mesh_block_hidden, "AcDbEntity\n8\n0 (hidden)\n", on), S.stream, "MESH of node 8312 in block vw_block_a000 is on layer l (hidden), and a hidden block entity goes on 0 (hidden)");
    try expectSource(a, try sourceEdit(a, S.dxf, s_mesh_block_hidden, "AcDbEntity\n8\n0 (hidden)\n", "AcDbEntity\n8\n0\n"), S.stream, "MESH of node 8312 is on layer 0, and the layer and class records of scope 6920 give hidden 1");
    // --match-vectorworks: the hidden entities of fixture s are in the DXF.
    var r = Report{ .a = a, .doc = "fixture" };
    var d = try Dxf.init(a, &r);
    try d.parse(S.dxf);
    var c = Census{};
    try c.parse(a, &r, S.census);
    var src = try Source.parse(a, S.stream);
    try checkDiagnostics(a, &r, S.stderr, &c, &d, .{ .require = true, .source = &src, .match = true });
    const o = r.out.items;
    try testing.expect(std.mem.indexOf(u8, o, "line 1133: MESH of node 1686 is in the DXF, and node 1686 hides it as case object_3d, which the Vectorworks DXF of rosetta ix.spatial.6a273393b8fa dxf.top-plan leaves out") != null);
    try testing.expect(std.mem.indexOf(u8, o, "line 1273: INSERT of node 3410 is in the DXF, and node 3410 hides it as case instance, which the Vectorworks DXF of rosetta ix.mech.nested-reflected-elevated-hidden dxf.top-plan leaves out") != null);
    // The entities of cases without a reference pair are reported and fail nothing.
    try testing.expectEqual(@as(usize, 2), std.mem.count(u8, o, "is in the DXF"));
    try testing.expect(std.mem.indexOf(u8, o, "match_hidden\tdesign_layer\topen\t1\t2\n") != null);
    try testing.expect(std.mem.indexOf(u8, o, "match_hidden\tsymbol_3d\topen\t1\t1\n") != null);
    try testing.expect(std.mem.indexOf(u8, o, "match_hidden\tgroup\topen\t1\t1\n") != null);
}

test "source join: --match-vectorworks reports a hidden node of a sheet layer as open when the DXF holds no sourced entity" {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const S = Fixture("s");
    const sheet = try a.dupe(u8, S.stream);
    try testing.expectEqual(PlaceKind.design_layer, Source.layerKind(sheet, s_layer_hidden));
    for ([_]u64{ 674, 676, 658, 654 }) |q| {
        const at = s_layer_hidden + q - 86;
        if (sheet[at] != 1) continue;
        sheet[at] = 2;
        if (Source.layerKind(sheet, s_layer_hidden) == .sheet_layer) break;
        sheet[at] = 1;
    }
    try testing.expectEqual(PlaceKind.sheet_layer, Source.layerKind(sheet, s_layer_hidden));
    var r = Report{ .a = a, .doc = "fixture" };
    var d = try Dxf.init(a, &r);
    try d.parse("  0\nSECTION\n  2\nENTITIES\n  0\nENDSEC\n  0\nEOF\n");
    var src = try Source.parse(a, sheet);
    try checkSourceJoin(a, &r, &d, &src, true);
    const o = r.out.items;
    try testing.expect(std.mem.indexOf(u8, o, "match_hidden\tsheet_layer\topen\t1\t0\n") != null);
    try testing.expectEqual(@as(usize, 0), std.mem.count(u8, o, "is in the DXF"));
}

test "layer views: a layer off Top/Plan is open F1 without its view INSERT and UCS, applied with both, and fails on other axes or a missing half" {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const s = try buildStream(a, &.{.{ .off = 0, .size = 800, .td = 31, .kind = 1 }});
    // Right Isometric. Its INSERT has extrusion (0, 0.8165, 0.5774) and rotation 135 degrees.
    const v = [12]f64{ 0.7071067811865476, -0.4082482904638631, 0.5773502691896258, 0.7071067811865476, 0.4082482904638631, -0.5773502691896258, 0, 0.8164965809277261, 0.5773502691896258, 0, 0, 0 };
    for (v, 0..) |x, i| std.mem.writeInt(u64, s[674 - layer_view_before_name + 8 * i ..][0..8], @bitCast(x), .little);
    const insert = "  0\nINSERT\n  8\nL\n  2\nL (view)\n 10\n0\n 20\n0\n 30\n0\n 50\n{s}\n210\n0\n220\n0.816496580927726\n230\n0.577350269189626\n";
    const ucs = "  0\nTABLE\n  2\nUCS\n  0\nUCS\n  2\nL\n 11\n0.707106781186548\n 21\n{s}\n 31\n0.577350269189626\n 12\n0.707106781186548\n 22\n0.408248290463863\n 32\n-0.577350269189626\n  0\nENDTAB\n";
    for ([_]struct { ?[]const u8, ?[]const u8, []const u8 }{
        .{ null, null, "layer_view\tL\tarchive\topen F1\n" },
        .{ "135", "-0.408248290463863", "layer_view\tL\tarchive\tapplied\n" },
        .{ "90", "-0.408248290463863", "differs from the view matrix of layer L" },
        .{ "135", null, "has its view INSERT and no UCS l" },
        .{ "135", "0.408248290463863", "UCS l axes differ from the view matrix of layer L" },
        .{ null, "-0.408248290463863", "UCS l names layer L, and model space has no INSERT of l (view)" },
    }) |x| {
        var r = Report{ .a = a, .doc = "fixture" };
        var d = try Dxf.init(a, &r);
        const tables = if (x[1]) |y| try std.fmt.allocPrint(a, ucs, .{y}) else "";
        const ent = if (x[0]) |deg| try std.fmt.allocPrint(a, insert, .{deg}) else "";
        try d.parse(try std.fmt.allocPrint(a, "  0\nSECTION\n  2\nTABLES\n{s}  0\nENDSEC\n  0\nSECTION\n  2\nENTITIES\n{s}  0\nENDSEC\n  0\nEOF\n", .{ tables, ent }));
        var src = try Source.parse(a, s);
        try checkLayerViews(a, &r, &d, &src, false);
        if (std.mem.indexOf(u8, r.out.items, x[2]) == null) {
            std.debug.print("expected {s}, got:\n{s}\n", .{ x[2], r.out.items });
            return error.TestUnexpectedResult;
        }
    }
}

test "layer views: a Top/Plan layer passes without a view INSERT and UCS, and fails with either" {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const s = try buildStream(a, &.{.{ .off = 0, .size = 800, .td = 31, .kind = 1 }});
    const v = [12]f64{ 1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0 };
    for (v, 0..) |x, i| std.mem.writeInt(u64, s[674 - layer_view_before_name + 8 * i ..][0..8], @bitCast(x), .little);
    const insert = "  0\nINSERT\n  8\nL\n  2\nL (view)\n 10\n0\n 20\n0\n 30\n0\n";
    const ucs = "  0\nTABLE\n  2\nUCS\n  0\nUCS\n  2\nL\n 11\n1\n 21\n0\n 31\n0\n 12\n0\n 22\n1\n 32\n0\n  0\nENDTAB\n";
    for ([_]struct { []const u8, []const u8, ?[]const u8 }{
        .{ "", "", null },
        .{ "", insert, "INSERT l (view), and the view matrix of layer L is Top/Plan" },
        .{ ucs, "", "UCS l names layer L, and its view matrix is Top/Plan" },
    }) |x| {
        var r = Report{ .a = a, .doc = "fixture" };
        var d = try Dxf.init(a, &r);
        try d.parse(try std.fmt.allocPrint(a, "  0\nSECTION\n  2\nTABLES\n{s}  0\nENDSEC\n  0\nSECTION\n  2\nENTITIES\n{s}  0\nENDSEC\n  0\nEOF\n", .{ x[0], x[1] }));
        var src = try Source.parse(a, s);
        try checkLayerViews(a, &r, &d, &src, false);
        const ok = if (x[2]) |w| std.mem.indexOf(u8, r.out.items, w) != null else std.mem.indexOf(u8, r.out.items, "Top/Plan") == null and std.mem.indexOf(u8, r.out.items, "layer_view") == null;
        if (!ok) {
            std.debug.print("expected {s}, got:\n{s}\n", .{ x[2] orelse "no Top/Plan or layer_view row", r.out.items });
            return error.TestUnexpectedResult;
        }
    }
}

test "source join: archiveNameMatch takes the name or its LayerRule.add suffix" {
    try testing.expect(archiveNameMatch("l (hidden)", "l (hidden)"));
    try testing.expect(archiveNameMatch("l (hidden)_2", "l (hidden)"));
    try testing.expect(!archiveNameMatch("l (hidden)_", "l (hidden)"));
    try testing.expect(!archiveNameMatch("l (hidden)_x", "l (hidden)"));
    try testing.expect(!archiveNameMatch("k (hidden)", "l (hidden)"));
}

/// Fixture `d` node offsets. The generator prints them.
const d_bare = 1310;
const d_records = 1470;
const d_drawn = 1790;
const d_lit = 2250;

/// Expect `fixtureDxfCheck` of fixture `d` with the rows `stderr` to pass when `want` is null,
/// or to fail with a line holding `want`.
fn expectDimension(a: Allocator, stderr: []const u8, want: ?[]const u8) !void {
    const D = Fixture("d");
    const x = try fixtureDxfCheck(a, D.dxf, D.stream, stderr, D.census);
    const ok = if (want) |w| x.fails > 0 and std.mem.indexOf(u8, x.out, w) != null else x.fails == 0;
    if (!ok) {
        std.debug.print("expected {s}, got:\n{s}\n", .{ want orelse "no failure", x.out });
        return error.TestUnexpectedResult;
    }
}

/// `text` without the line that holds `key`.
fn dropLine(a: Allocator, text: []const u8, key: []const u8) ![]const u8 {
    const at = std.mem.indexOf(u8, text, key) orelse return error.TestUnexpectedResult;
    const start = if (std.mem.lastIndexOfScalar(u8, text[0..at], '\n')) |n| n + 1 else 0;
    const end = std.mem.indexOfScalarPos(u8, text, at, '\n').? + 1;
    return std.mem.concat(a, u8, &.{ text[0..start], text[end..] });
}

/// `rows` with summary graphic_unmapped set to the count of its graphic rows.
fn swapSummary(a: Allocator, rows: []const u8) ![]const u8 {
    const n = std.mem.count(u8, rows, "\"kind\":\"graphic\"");
    const key = "\"graphic_unmapped\":";
    const at = (std.mem.indexOf(u8, rows, key) orelse return error.TestUnexpectedResult) + key.len;
    const end = std.mem.indexOfScalarPos(u8, rows, at, ',').?;
    return std.fmt.allocPrint(a, "{s}{d}{s}", .{ rows[0..at], n, rows[end..] });
}

test "dimensions: fixture d passes, with 1 drawn td63 and 3 td63 graphic rows" {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const D = Fixture("d");
    try expectDimension(a, D.stderr, null);
    const x = try fixtureDxfCheck(a, D.dxf, D.stream, D.stderr, D.census);
    try testing.expect(std.mem.indexOf(u8, x.out, "source_dimensions\t1\t3\t3") != null);
}

test "dimensions: a td63 that draws nothing and has no graphic row fails" {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const D = Fixture("d");
    for ([_]u64{ d_bare, d_records }) |off| {
        const key = try std.fmt.allocPrint(a, "\"source_offset\":{d},", .{off});
        const rows = try swapSummary(a, try dropLine(a, D.stderr, key));
        const want = try std.fmt.allocPrint(a, "td63 at {d} on layer", .{off});
        try expectDimension(a, rows, want);
    }
    // The td81 row below the td63 at d_lit reports its content.
    const lit_key = try std.fmt.allocPrint(a, "\"source_offset\":{d},", .{d_lit});
    try expectDimension(a, try swapSummary(a, try dropLine(a, D.stderr, lit_key)), null);
}

/// A td16 at 0 holds a td11 at 100, a td63 at 200 inside it and a td2 at 500. The DXF block
/// holds the LINE of the td2 when `line` is true.
fn expectDefinitionDimension(alt: bool, line: bool, row: bool, kv: []const u8, want: ?[]const u8) !void {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const nodes = [_]Node{
        .{ .off = 0, .size = 100, .td = 16, .ref = 1 }, .{ .off = 100, .size = 100, .td = 11, .alt = alt },
        .{ .off = 200, .size = 100, .td = 63 },         .{ .off = 300, .size = 100, .td = 0 },
        .{ .off = 400, .size = 100, .td = 0 },          .{ .off = 500, .size = 100, .td = 2 },
        .{ .off = 600, .size = 100, .td = 0 },
    };
    var src = try Source.parse(a, try buildStream(a, &nodes));
    try testing.expectEqual(@as(?u64, 0), src.scopeOf(200));
    const entity = if (line)
        "0\nLINE\n5\n20\n330\n1F\n100\nAcDbEntity\n8\n0\n100\nAcDbLine\n10\n0\n20\n0\n30\n0\n11\n1\n21\n0\n31\n0\n" ++
            "1001\nVWX_SOURCE\n1071\n500\n1070\n2\n1071\n5\n1071\n0\n1071\n0\n"
    else
        "0\nPOINT\n5\n20\n330\n1F\n100\nAcDbEntity\n8\n0\n100\nAcDbPoint\n10\n0\n20\n0\n30\n0\n" ++
            "1001\nVWX_SOURCE\n1071\n0\n1070\n16\n1071\n0\n1071\n0\n1071\n0\n";
    const dxf = try std.mem.concat(a, u8, &.{
        "0\nSECTION\n2\nBLOCKS\n0\nBLOCK\n5\n1E\n330\n1F\n100\nAcDbEntity\n8\n0\n100\nAcDbBlockBegin\n2\nD\n70\n0\n10\n0\n20\n0\n30\n0\n3\nD\n1\n\n",
        entity,
        "0\nENDBLK\n5\n21\n330\n1F\n100\nAcDbEntity\n8\n0\n100\nAcDbBlockEnd\n0\nENDSEC\n0\nEOF\n",
    });
    var r = Report{ .a = a, .doc = "t" };
    var d = try Dxf.init(a, &r);
    try d.parse(dxf);
    const reported: std.AutoHashMapUnmanaged(u64, void) = .empty;
    var dim_rows: std.AutoArrayHashMapUnmanaged(u64, void) = .empty;
    if (row) try dim_rows.put(a, 200, {});
    try checkDimensions(a, &r, &d, &src, &reported, &dim_rows);
    const ok = std.mem.indexOf(u8, r.out.items, kv) != null and if (want) |w| std.mem.indexOf(u8, r.out.items, w) != null else std.mem.indexOf(u8, r.out.items, "td63 at") == null;
    if (!ok) {
        std.debug.print("expected {s} and {s}, got:\n{s}\n", .{ kv, want orelse "no td63 failure", r.out.items });
        return error.TestUnexpectedResult;
    }
}

test "C4: a td63 in a definition that writes 2D needs its graphic row" {
    try expectDefinitionDimension(false, true, true, "source_dimensions\t0\t1\t1\n", null);
    try expectDefinitionDimension(false, true, false, "source_dimensions_blocks\t1\t0\t0\n", "td63 at 200 on block scope 0: no entity, row or diagnostic below it");
    try expectDefinitionDimension(true, true, false, "source_dimensions_blocks\t0\t1\t0\n", null);
    try expectDefinitionDimension(false, false, false, "source_dimensions_blocks\t0\t0\t1\n", null);
}

/// Run checkDimensions on a stream built from `nodes`. Block D holds one POINT tagged with the
/// td16 at 0, and a graphic row names the td63 at 200 when `row` is true. Expect each of `kvs`
/// and a failure with `want`, or no td63 failure when `want` is null.
fn expectBlockKind(nodes: []const Node, row: bool, kvs: []const []const u8, want: ?[]const u8) !void {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var src = try Source.parse(a, try buildStream(a, nodes));
    try testing.expectEqual(@as(?u64, 0), src.scopeOf(200));
    const dxf = "0\nSECTION\n2\nBLOCKS\n0\nBLOCK\n5\n1E\n330\n1F\n100\nAcDbEntity\n8\n0\n100\nAcDbBlockBegin\n2\nD\n70\n0\n10\n0\n20\n0\n30\n0\n3\nD\n1\n\n" ++
        "0\nPOINT\n5\n20\n330\n1F\n100\nAcDbEntity\n8\n0\n100\nAcDbPoint\n10\n0\n20\n0\n30\n0\n" ++
        "1001\nVWX_SOURCE\n1071\n0\n1070\n16\n1071\n0\n1071\n0\n1071\n0\n" ++
        "0\nENDBLK\n5\n21\n330\n1F\n100\nAcDbEntity\n8\n0\n100\nAcDbBlockEnd\n0\nENDSEC\n0\nEOF\n";
    var r = Report{ .a = a, .doc = "t" };
    var d = try Dxf.init(a, &r);
    try d.parse(dxf);
    const reported: std.AutoHashMapUnmanaged(u64, void) = .empty;
    var dim_rows: std.AutoArrayHashMapUnmanaged(u64, void) = .empty;
    if (row) try dim_rows.put(a, 200, {});
    try checkDimensions(a, &r, &d, &src, &reported, &dim_rows);
    var ok = if (want) |w| std.mem.indexOf(u8, r.out.items, w) != null else std.mem.indexOf(u8, r.out.items, "td63 at") == null;
    for (kvs) |kv| ok = ok and std.mem.indexOf(u8, r.out.items, kv) != null;
    if (!ok) {
        std.debug.print("expected the kvs and {s}, got:\n{s}\n", .{ want orelse "no td63 failure", r.out.items });
        return error.TestUnexpectedResult;
    }
}

// The td16 at 0 holds a td11 at 100 with a td63 at 200 inside it. The td0 at 300 closes the
// td63 and the td0 at 400 closes the td11. Each list below adds the nodes from 500 on. A td24
// is a container, so a td0 closes it.
const kind_head = [_]Node{
    .{ .off = 0, .size = 100, .td = 16, .ref = 1 }, .{ .off = 100, .size = 100, .td = 11 },
    .{ .off = 200, .size = 100, .td = 63 },         .{ .off = 300, .size = 100, .td = 0 },
    .{ .off = 400, .size = 100, .td = 0 },
};
// A td24 alone. Kind bit 1 is clear, so the walk of the block writes the td63 row.
const kind_3d = kind_head ++ [_]Node{ .{ .off = 500, .size = 100, .td = 24 }, .{ .off = 600, .size = 100, .td = 0 } };
// A td2 and a td24 directly in the td16. treeClassify gives the block kind 3.
const kind_hybrid = kind_head ++ [_]Node{
    .{ .off = 500, .size = 100, .td = 2 }, .{ .off = 600, .size = 100, .td = 24 }, .{ .off = 700, .size = 100, .td = 0 },
};
// A td2 directly in the td16, and a td24 in a component group. treeClassify skips the group.
const kind_alt3d = kind_head ++ [_]Node{
    .{ .off = 500, .size = 100, .td = 2 },  .{ .off = 600, .size = 100, .td = 11, .alt = true },
    .{ .off = 700, .size = 100, .td = 24 }, .{ .off = 800, .size = 100, .td = 0 },
    .{ .off = 900, .size = 100, .td = 0 },
};
/// A td15 at 500 in the td16 at 0 places the td16 at 800 through `ref`. The td16 at 800 holds
/// one node of type `td` at 900.
fn kindNested(comptime ref: u32, comptime td: u8) [11]Node {
    return kind_head ++ [_]Node{
        .{ .off = 500, .size = 200, .td = 15, .ref = ref }, .{ .off = 700, .size = 100, .td = 0 },
        .{ .off = 800, .size = 100, .td = 16, .ref = 2 },   .{ .off = 900, .size = 100, .td = td },
        .{ .off = 1000, .size = 100, .td = 0 },             .{ .off = 1100, .size = 100, .td = 0 },
    };
}

test "binding followups: a td63 in a block whose source holds no 2D needs its graphic row" {
    const kv = [_][]const u8{ "source_dimensions_blocks\t1\t0\t0\n", "source_dimensions_block_kinds\t1\t0\t0\n" };
    try expectBlockKind(&kind_3d, false, &kv, "td63 at 200 on block scope 0: no entity, row or diagnostic below it");
    try expectBlockKind(&kind_3d, true, &kv, null);
    // The nested definition holds a td24, so the closure holds no 2D either.
    try expectBlockKind(&kindNested(2, 24), false, &kv, "td63 at 200 on block scope 0: no entity, row or diagnostic below it");
    try expectBlockKind(&kindNested(2, 24), true, &kv, null);
}

test "binding followups: a td63 in a block whose source draws 2D and 3D takes no graphic row" {
    const kv = [_][]const u8{ "source_dimensions_blocks\t0\t0\t0\n", "source_dimensions_block_kinds\t0\t1\t0\n" };
    try expectBlockKind(&kind_hybrid, false, &kv, null);
    try expectBlockKind(&kind_hybrid, true, &kv, "graphic row at 200: td63 in block scope 0, whose source draws 2D and 3D, and src/complete_export.zig Complete.walk writes no td63 row in that block");
}

test "binding followups: a block td63 stays undecided for 3D in a component group, nested 2D or an unresolved td15" {
    const kv = [_][]const u8{ "source_dimensions_blocks\t0\t0\t1\n", "source_dimensions_block_kinds\t0\t0\t1\n" };
    // The nested td2 sets kind bit 1 through classifyDraws. The source gives no 3D bit in the
    // scope itself, so both flag values stay possible.
    inline for (.{ kind_alt3d, kindNested(2, 2), kindNested(3, 24) }) |nodes| {
        try expectBlockKind(&nodes, false, &kv, null);
        try expectBlockKind(&nodes, true, &kv, null);
    }
}

test "binding followups: vwBlockAddr reads the hex address of a VW_BLOCK name" {
    try testing.expectEqual(@as(?u64, 0xa000), vwBlockAddr("vw_block_a000"));
    try testing.expectEqual(@as(?u64, 0xe6a), vwBlockAddr("vw_block_e6a"));
    for ([_][]const u8{ "vw_block_", "vw_block_+a", "vw_block_a000_1", "furn sofa", "d" }) |n|
        try testing.expectEqual(@as(?u64, null), vwBlockAddr(n));
}

/// `dxf` with the entity that carries the `VWX_SOURCE` xdata of node `off` removed.
fn dropEntity(a: Allocator, dxf: []const u8, off: u64) ![]const u8 {
    const x = try sourceXdata(a, dxf, off);
    const end = @intFromPtr(x.ptr) - @intFromPtr(dxf.ptr) + x.len;
    const start = std.mem.lastIndexOf(u8, dxf[0..end], "\n0\nINSERT\n").? + 1;
    return std.mem.concat(a, u8, &.{ dxf[0..start], dxf[end..] });
}

test "binding followups: two empty blocks that trade their INSERTs fail on the VW_BLOCK address" {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const S = Fixture("s");
    try expectInsertBinding(a, S.dxf, "source_join_insert_names\t3\t0\n", null);
    const bare = try emptyBlock(a, try emptyBlock(a, S.dxf, "VW_BLOCK_A000"), "VW_BLOCK_E6A");
    // One INSERT names each empty block. The td15 at s_inst places definition 6920 and the
    // td86 at s_plugin places itself.
    const single = try dropEntity(a, bare, s_inst_hidden);
    try expectInsertBinding(a, single, "source_join_inserts\t0\t2\n", null);
    const t1 = try sourceEdit(a, single, s_inst, "VW_BLOCK_A000", "VW_BLOCK_E6A");
    const swapped = try sourceEdit(a, t1, s_plugin, "VW_BLOCK_E6A", "VW_BLOCK_A000");
    try expectInsertBinding(a, swapped, "source_join_inserts\t0\t2\n", "INSERT of node 3130 names block vw_block_e6a, and src/record_attrs.zig blockName names the block of container 6920 VW_BLOCK_A000");
    try expectInsertBinding(a, swapped, "source_join_insert_names\t2\t0\n", "INSERT of node 3690 names block vw_block_a000, and src/record_attrs.zig blockName names the block of container 3690 VW_BLOCK_E6A");
    // Both INSERTs of definition 6920 trade with the INSERT of the td86.
    const t2 = try sourceEdit(a, try sourceEdit(a, bare, s_inst, "VW_BLOCK_A000", "VW_BLOCK_E6A"), s_inst_hidden, "VW_BLOCK_A000", "VW_BLOCK_E6A");
    const all = try sourceEdit(a, t2, s_plugin, "VW_BLOCK_E6A", "VW_BLOCK_A000");
    try expectInsertBinding(a, all, "source_join_inserts\t0\t3\n", "INSERT of node 3410 names block vw_block_e6a, and src/record_attrs.zig blockName names the block of container 6920 VW_BLOCK_A000");
}

/// The output of `checkDiagnostics` of fixture `s` with `dxf`, with or without --match-vectorworks.
fn modeCheck(a: Allocator, dxf: []const u8, match: bool) ![]const u8 {
    const S = Fixture("s");
    var r = Report{ .a = a, .doc = "fixture" };
    var d = try Dxf.init(a, &r);
    try d.parse(dxf);
    var c = Census{};
    try c.parse(a, &r, S.census);
    var src = try Source.parse(a, S.stream);
    try checkDiagnostics(a, &r, S.stderr, &c, &d, .{ .require = true, .source = &src, .match = match });
    return r.out.items;
}

test "binding followups: --match-vectorworks takes a plug-in INSERT that names a block holding entities" {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const S = Fixture("s");
    const want = "INSERT of node 3690 names block lamp, and src/record_attrs.zig blockName names the block of container 3690 VW_BLOCK_E6A";
    const lamp = try fixtureSwap(a, S.dxf, "VW_BLOCK_E6A", "Lamp");
    try testing.expect(std.mem.indexOf(u8, try modeCheck(a, lamp, true), "INSERT of node 3690 names block") == null);
    try testing.expect(std.mem.indexOf(u8, try modeCheck(a, lamp, false), want) != null);
    try testing.expect(std.mem.indexOf(u8, try modeCheck(a, try emptyBlock(a, lamp, "Lamp"), true), want) != null);
}

// The td16 at 0 holds the td2 nodes at 100 and 200 and the td5 at 300. The td0 at 400 closes
// the td16.
const parts_nodes = [_]Node{
    .{ .off = 0, .size = 100, .td = 16, .ref = 1 }, .{ .off = 100, .size = 100, .td = 2 },
    .{ .off = 200, .size = 100, .td = 2 },          .{ .off = 300, .size = 100, .td = 5 },
    .{ .off = 400, .size = 100, .td = 0 },
};

/// A POINT in block D with `VWX_SOURCE` node `off`, td 2, part `part` and scope 0.
fn partsPoint(comptime handle: []const u8, comptime off: []const u8, comptime part: []const u8) []const u8 {
    return "0\nPOINT\n5\n" ++ handle ++ "\n330\n1F\n100\nAcDbEntity\n8\n0\n100\nAcDbPoint\n10\n0\n20\n0\n30\n0\n" ++
        "1001\nVWX_SOURCE\n1071\n" ++ off ++ "\n1070\n2\n1071\n0\n1071\n" ++ part ++ "\n1071\n0\n";
}

/// Block D with two POINTs of the td2 at 100 and one of the td2 at 200.
const parts_dxf = parts_head ++ partsPoint("20", "100", "0") ++ partsPoint("22", "100", "1") ++ partsPoint("24", "200", "0") ++ parts_tail;
const parts_head = "0\nSECTION\n2\nBLOCKS\n0\nBLOCK\n5\n1E\n330\n1F\n100\nAcDbEntity\n8\n0\n100\nAcDbBlockBegin\n2\nD\n70\n0\n10\n0\n20\n0\n30\n0\n3\nD\n1\n\n";
const parts_tail = "0\nENDBLK\n5\n21\n330\n1F\n100\nAcDbEntity\n8\n0\n100\nAcDbBlockEnd\n0\nENDSEC\n0\nEOF\n";

fn partsLine(comptime off: []const u8, comptime td: []const u8, comptime n: []const u8, comptime scope: []const u8, comptime kind: []const u8) []const u8 {
    return "{\"schema\":\"vwx-export/1\",\"kind\":\"parts\",\"source_offset\":" ++ off ++ ",\"node_type\":" ++ td ++ ",\"emitted_part_count\":" ++ n ++
        ",\"emitted_scope\":" ++ scope ++ ",\"emitted_scope_kind\":\"" ++ kind ++ "\"}\n";
}

/// The parts rows of `parts_dxf`. The td5 at 300 writes nothing and has count 0.
const parts_rows = partsLine("100", "2", "2", "0", "definition") ++ partsLine("200", "2", "1", "0", "definition") ++ partsLine("300", "5", "0", "0", "definition");

/// Run checkDiagnostics on `stderr` and `dxf` with the stream of `parts_nodes`. Expect each of
/// `kvs` and a failure with `want`, or no failure that names a parts row when `want` is null.
fn expectParts(stderr: []const u8, dxf: []const u8, kvs: []const []const u8, want: ?[]const u8) !void {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const src = try Source.parse(a, try buildStream(a, &parts_nodes));
    var r = Report{ .a = a, .doc = "t" };
    var d = try Dxf.init(a, &r);
    try d.parse(dxf);
    try checkDiagnostics(a, &r, stderr, null, &d, .{ .source = &src });
    var ok = if (want) |w| std.mem.indexOf(u8, r.out.items, w) != null else std.mem.indexOf(u8, r.out.items, "parts row") == null;
    for (kvs) |kv| ok = ok and std.mem.indexOf(u8, r.out.items, kv) != null;
    if (!ok) {
        std.debug.print("expected the kvs and {s}, got:\n{s}\n", .{ want orelse "no parts row failure", r.out.items });
        return error.TestUnexpectedResult;
    }
}

test "binding followups: parts rows bind the entity count of each node and scope" {
    try expectParts(parts_rows, parts_dxf, &.{"source_parts_rows\t3\t1\t3\n"}, null);
    // A stderr from a binary before writeParts.
    try expectParts("", parts_dxf, &.{"source_parts_rows\tabsent\n"}, null);
}

/// A summary row with only the `parts_rows` marker.
fn partsSummary(comptime n: []const u8) []const u8 {
    return "{\"schema\":\"vwx-export/1\",\"kind\":\"summary\",\"parts_rows\":" ++ n ++ "}\n";
}

test "binding followups: a reported parts_rows marker needs a parts row for each xdata node and scope" {
    try expectParts(comptime parts_rows ++ partsSummary("3"), parts_dxf, &.{ "source_parts_rows\t3\t1\t3\n", "source_parts_marker\treported\t3\n" }, null);
    // Review B4. Marker 0 and no parts rows for a DXF with VWX_SOURCE entities.
    try expectParts(partsSummary("0"), parts_dxf, &.{"source_parts_marker\treported\t0\n"}, "line 31: 2 entities of node 100 in scope 0, and stderr holds no parts row for them");
    try expectParts(partsSummary("0"), parts_dxf, &.{"source_parts_rows\t0\t0\t0\n"}, "entities of node 200 in scope 0, and stderr holds no parts row for them");
    // A DXF without VWX_SOURCE entities needs no parts row.
    try expectParts(partsSummary("0"), parts_head ++ parts_tail, &.{"source_parts_marker\treported\t0\n"}, null);
    // A td5 without entities has a row with count 0. Its marker counts that row.
    try expectParts(comptime partsLine("300", "5", "0", "0", "definition") ++ partsSummary("1"), parts_head ++ parts_tail, &.{"source_parts_marker\treported\t1\n"}, null);
}

test "binding followups: the summary parts_rows marker counts the parts rows" {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const N = Fixture("n");
    const before = try fixtureDxfCheck(a, N.dxf, N.stream, N.stderr, N.census);
    try testing.expectEqual(@as(usize, 0), before.fails);
    try testing.expect(std.mem.indexOf(u8, before.out, "\tsource_parts_marker\tunreported\n") != null);
    const tail = "\"mesh_placements\":0,";
    // Fixture n predates the parts rows. Its DXF holds VWX_SOURCE entities, so marker 0 fails.
    const zero = try fixtureDxfCheck(a, N.dxf, N.stream, try fixtureSwap(a, N.stderr, tail, tail ++ "\"parts_rows\":0,"), N.census);
    try testing.expect(std.mem.indexOf(u8, zero.out, "\tsource_parts_marker\treported\t0\n") != null);
    try expectFixtureFail(a, try fixtureSwap(a, N.stderr, tail, tail ++ "\"parts_rows\":0,"), "stderr holds no parts row for them");
    try expectFixtureFail(a, try fixtureSwap(a, N.stderr, tail, tail ++ "\"parts_rows\":2,"), "summary: parts_rows 2, and stderr holds 0 parts rows");
    try expectFixtureFail(a, try fixtureSwap(a, N.stderr, tail, tail ++ "\"parts_rows\":-1,"), "summary: parts_rows is not a non-negative integer");
}

/// Expect fixture n with `stderr` to fail with `want`.
fn expectFixtureFail(a: Allocator, stderr: []const u8, want: []const u8) !void {
    const N = Fixture("n");
    const x = try fixtureDxfCheck(a, N.dxf, N.stream, stderr, N.census);
    if (x.fails == 0 or std.mem.indexOf(u8, x.out, want) == null) {
        std.debug.print("expected {s}, got:\n{s}\n", .{ want, x.out });
        return error.TestUnexpectedResult;
    }
}

test "binding followups: a part moved between nodes fails on both parts rows" {
    const moved = comptime parts_head ++ partsPoint("20", "100", "0") ++ partsPoint("22", "200", "1") ++ partsPoint("24", "200", "0") ++ parts_tail;
    try expectParts(parts_rows, moved, &.{}, "the DXF holds 1 entities of node 100 in scope 0, and its parts row gives emitted_part_count 2");
    try expectParts(parts_rows, moved, &.{}, "the DXF holds 2 entities of node 200 in scope 0, and its parts row gives emitted_part_count 1");
}

test "binding followups: a changed, missing or extra parts row fails" {
    const changed = comptime partsLine("100", "2", "3", "0", "definition") ++ partsLine("200", "2", "1", "0", "definition");
    try expectParts(changed, parts_dxf, &.{}, "the DXF holds 2 entities of node 100 in scope 0, and its parts row gives emitted_part_count 3");
    try expectParts(comptime partsLine("100", "2", "2", "0", "definition"), parts_dxf, &.{}, "1 entities of node 200 in scope 0, and stderr holds no parts row for them");
    const extra = comptime parts_rows ++ partsLine("300", "5", "1", "0", "definition");
    try expectParts(extra, parts_dxf, &.{}, "parts row at 300: second parts row for scope 0");
    const written = comptime partsLine("100", "2", "2", "0", "definition") ++ partsLine("200", "2", "1", "0", "definition") ++ partsLine("300", "5", "1", "0", "definition");
    try expectParts(written, parts_dxf, &.{}, "parts row at 300: emitted_part_count 1 in scope 0, and the DXF holds no entity of the node in that scope");
    const td = comptime partsLine("100", "5", "2", "0", "definition") ++ partsLine("200", "2", "1", "0", "definition");
    try expectParts(td, parts_dxf, &.{}, "entities of node 100 name td 2, and its parts row gives node_type 5");
}

test "binding followups: a parts row names the scope of its node and that scope's kind" {
    const kind = comptime partsLine("100", "2", "2", "0", "plugin") ++ partsLine("200", "2", "1", "0", "definition");
    try expectParts(kind, parts_dxf, &.{}, "parts row at 100: emitted_scope_kind plugin, and scope 0 is td 16");
    const bad = comptime partsLine("100", "2", "2", "0", "block") ++ partsLine("200", "2", "1", "0", "definition");
    try expectParts(bad, parts_dxf, &.{}, "parts row at 100: emitted_scope_kind 'block' is not design_layer, definition, plugin, group or sheet_layer");
    const scope = comptime parts_rows ++ partsLine("300", "5", "0", "100", "definition");
    try expectParts(scope, parts_dxf, &.{}, "parts row at 300: emitted_scope 100, and the nearest td31, td16 or td86 container of the node is 0");
    try expectParts(comptime parts_rows ++ partsLine("250", "2", "0", "0", "definition"), parts_dxf, &.{}, "parts row at 250: the stream chain holds no node at this offset");
    try expectParts(comptime parts_rows ++ partsLine("300", "2", "0", "7", "definition"), parts_dxf, &.{}, "parts row at 300: node_type 2, and the stream node holds td 5");
    try expectParts("{\"schema\":\"vwx-export/1\",\"kind\":\"parts\",\"source_offset\":100}\n", parts_dxf, &.{}, "parts row 1: source_offset, node_type, emitted_part_count or emitted_scope is not a non-negative integer");
}

// The td31 at 0 holds the td11 group at 100, which holds the td2 at 200. The td16 at 500
// holds the td11 at 600, which holds the td2 at 700.
const group_nodes = [_]Node{
    .{ .off = 0, .size = 100, .td = 31 },           .{ .off = 100, .size = 100, .td = 11 },
    .{ .off = 200, .size = 100, .td = 2 },          .{ .off = 300, .size = 100, .td = 0 },
    .{ .off = 400, .size = 100, .td = 0 },          .{ .off = 500, .size = 100, .td = 16, .ref = 1 },
    .{ .off = 600, .size = 100, .td = 11 },         .{ .off = 700, .size = 100, .td = 2 },
    .{ .off = 800, .size = 100, .td = 0 },          .{ .off = 900, .size = 100, .td = 0 },
};

/// Block G with a POINT of td2 node `off` in scope `scope`, and an INSERT of block `target` in
/// model space with no xdata, as src/complete_export.zig `Complete.group` writes it.
fn groupDxf(comptime off: []const u8, comptime scope: []const u8, comptime target: []const u8) []const u8 {
    return "0\nSECTION\n2\nBLOCKS\n0\nBLOCK\n5\n1E\n330\n1F\n100\nAcDbEntity\n8\n0\n100\nAcDbBlockBegin\n2\nG\n70\n0\n10\n0\n20\n0\n30\n0\n3\nG\n1\n\n" ++
        "0\nPOINT\n5\n20\n330\n1F\n100\nAcDbEntity\n8\n0\n100\nAcDbPoint\n10\n0\n20\n0\n30\n0\n" ++
        "1001\nVWX_SOURCE\n1071\n" ++ off ++ "\n1070\n2\n1071\n0\n1071\n0\n1071\n" ++ scope ++ "\n" ++
        "0\nENDBLK\n5\n21\n330\n1F\n100\nAcDbEntity\n8\n0\n100\nAcDbBlockEnd\n0\nENDSEC\n" ++
        "0\nSECTION\n2\nENTITIES\n0\nINSERT\n5\n30\n330\n1F\n100\nAcDbEntity\n8\nL\n100\nAcDbBlockReference\n2\n" ++ target ++ "\n10\n0\n20\n0\n30\n0\n0\nENDSEC\n0\nEOF\n";
}

/// Run checkDiagnostics on `stderr` and `dxf` with the stream of `group_nodes`. Expect each of
/// `kvs` and a failure with `want`, or no failure of a parts row, a scope or the xdata when
/// `want` is null. The DXF has no tables, so the table checks fail.
fn expectGroup(stderr: []const u8, dxf: []const u8, kvs: []const []const u8, want: ?[]const u8) !void {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const src = try Source.parse(a, try buildStream(a, &group_nodes));
    var r = Report{ .a = a, .doc = "t" };
    var d = try Dxf.init(a, &r);
    try d.parse(dxf);
    try checkDiagnostics(a, &r, stderr, null, &d, .{ .source = &src });
    var ok = if (want) |w| std.mem.indexOf(u8, r.out.items, w) != null else true;
    if (want == null) for ([_][]const u8{ "parts row", "scope", "VWX_SOURCE xdata" }) |f| {
        ok = ok and std.mem.indexOf(u8, r.out.items, f) == null;
    };
    for (kvs) |kv| ok = ok and std.mem.indexOf(u8, r.out.items, kv) != null;
    if (!ok) {
        std.debug.print("expected the kvs and {s}, got:\n{s}\n", .{ want orelse "no parts, scope or xdata failure", r.out.items });
        return error.TestUnexpectedResult;
    }
}

test "group blocks: a node in the block of a group takes the group as scope" {
    const row = comptime partsLine("200", "2", "1", "100", "group");
    try expectGroup(row, groupDxf("200", "100", "G"), &.{ "source_join_group_inserts\t1\n", "dxf_untagged_entities\t1\n" }, null);
    try expectGroup(comptime partsLine("200", "2", "1", "100", "plugin"), groupDxf("200", "100", "G"), &.{}, "parts row at 200: emitted_scope_kind plugin, and scope 100 is td 11");
    // The td11 at 600 in the td16 at 500 is a group block of the definition block.
    try expectGroup(comptime partsLine("700", "2", "1", "600", "group"), groupDxf("700", "600", "G"), &.{"source_join_group_inserts\t1\n"}, null);
    // The group at 100 does not hold the node at 700.
    try expectGroup(comptime partsLine("700", "2", "1", "100", "group"), groupDxf("700", "100", "G"), &.{}, "parts row at 700: emitted_scope 100, and the nearest td31, td16 or td86 container of the node is 500");
    try expectGroup(comptime partsLine("700", "2", "1", "100", "group"), groupDxf("700", "100", "G"), &.{}, "POINT with VWX_SOURCE 700 names scope 100, and the nearest td31, td16 or td86 container of the node is 500");
    // An INSERT with no xdata of a block that holds no group fails.
    try expectGroup(row, groupDxf("200", "100", "H"), &.{"source_join_group_inserts\t0\n"}, "INSERT has no VWX_SOURCE xdata");
    // Block H holds only the INSERT of group block G, and model space places H.
    const outer = "0\nBLOCK\n5\n22\n330\n1F\n100\nAcDbEntity\n8\n0\n100\nAcDbBlockBegin\n2\nH\n70\n0\n10\n0\n20\n0\n30\n0\n3\nH\n1\n\n" ++
        "0\nINSERT\n5\n23\n330\n1F\n100\nAcDbEntity\n8\n0\n100\nAcDbBlockReference\n2\nG\n10\n0\n20\n0\n30\n0\n" ++
        "0\nENDBLK\n5\n24\n330\n1F\n100\nAcDbEntity\n8\n0\n100\nAcDbBlockEnd\n";
    const g = comptime groupDxf("200", "100", "H");
    const at = comptime std.mem.indexOf(u8, g, "0\nENDSEC\n").?;
    try expectGroup(row, g[0..at] ++ outer ++ g[at..], &.{"source_join_group_inserts\t2\n"}, null);
    // Group block G holds an INSERT of the empty block E.
    @setEvalBranchQuota(10000);
    const empty = "0\nBLOCK\n5\n25\n330\n1F\n100\nAcDbEntity\n8\n0\n100\nAcDbBlockBegin\n2\nE\n70\n0\n10\n0\n20\n0\n30\n0\n3\nE\n1\n\n" ++
        "0\nENDBLK\n5\n26\n330\n1F\n100\nAcDbEntity\n8\n0\n100\nAcDbBlockEnd\n";
    const ins_e = "0\nINSERT\n5\n27\n330\n1F\n100\nAcDbEntity\n8\n0\n100\nAcDbBlockReference\n2\nE\n10\n0\n20\n0\n30\n0\n";
    const gg = comptime groupDxf("200", "100", "G");
    const end_g = comptime std.mem.indexOf(u8, gg, "0\nENDBLK\n").?;
    const end_b = comptime std.mem.indexOf(u8, gg, "0\nENDSEC\n").?;
    try expectGroup(row, gg[0..end_g] ++ ins_e ++ gg[end_g..end_b] ++ empty ++ gg[end_b..], &.{"source_join_group_inserts\t2\n"}, null);
    // Model space places the empty block E with no xdata.
    const hh = comptime groupDxf("200", "100", "E");
    const end_h = comptime std.mem.indexOf(u8, hh, "0\nENDSEC\n").?;
    try expectGroup(row, hh[0..end_h] ++ empty ++ hh[end_h..], &.{"source_join_group_inserts\t0\n"}, "INSERT has no VWX_SOURCE xdata");
}

test "dimensions: a graphic row on a td63 with a written line below it fails" {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const D = Fixture("d");
    const old = try std.fmt.allocPrint(a, "\"source_offset\":{d},\"source_ref\":3,", .{d_bare});
    const at = std.mem.indexOf(u8, D.stderr, old).?;
    const start = if (std.mem.lastIndexOfScalar(u8, D.stderr[0..at], '\n')) |n| n + 1 else 0;
    const end = std.mem.indexOfScalarPos(u8, D.stderr, at, '\n').? + 1;
    const copy = try std.mem.replaceOwned(u8, a, D.stderr[start..end], old, try std.fmt.allocPrint(a, "\"source_offset\":{d},\"source_ref\":5,", .{d_drawn}));
    const rows = try swapSummary(a, try std.mem.concat(a, u8, &.{ D.stderr[0..end], copy, D.stderr[end..] }));
    const want = try std.fmt.allocPrint(a, "graphic row at {d}: td63 with written entities below it", .{d_drawn});
    try expectDimension(a, rows, want);
}

// Offsets of fixture n, as its generator prints them.
const nf_flat = 684;
const nf_flat_trim = 1292;
const nf_curved = 2064;
const nf_curve = 2592;
const nf_hidden = 4332;
const nf_trim_count = 6396;
const nf_record_limit = 7948;
const nf_def = 16748;
const nf_def_trim = 17356;

/// Expect `fixtureDxfCheck` of fixture n with the changed `dxf`, `stream` or `stderr` to pass
/// when `want` is null, or to fail with a line holding `want`.
fn expectNurbs(a: Allocator, dxf: []const u8, stream: []const u8, stderr: []const u8, want: ?[]const u8) !void {
    const x = try fixtureDxfCheck(a, dxf, stream, stderr, Fixture("n").census);
    const ok = if (want) |w| x.fails > 0 and std.mem.indexOf(u8, x.out, w) != null else x.fails == 0;
    if (!ok) {
        std.debug.print("expected {s}, got:\n{s}\n", .{ want orelse "no failure", x.out });
        return error.TestUnexpectedResult;
    }
}

test "nurbs: fixture n passes with its polyfaces, SPLINEs and trim rows" {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const N = Fixture("n");
    try expectNurbs(a, N.dxf, N.stream, N.stderr, null);
}

test "C3: a td113 grid detail binds its dropped count to the grid points" {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const N = Fixture("n");
    try testing.expectEqual(@as(?[2]u64, .{ 2, 65 }), gridSides(130, 128));
    try testing.expectEqual(@as(?[2]u64, null), gridSides(130, 130));
    const old = "points=130 triangles=128 dropped=0";
    try testing.expectEqual(@as(usize, 1), std.mem.count(u8, N.stderr, old));
    const bad = try std.mem.replaceOwned(u8, a, N.stderr, old, "points=130 triangles=128 dropped=2");
    try expectNurbs(a, N.dxf, N.stream, bad, "row at 2064: td113 triangles=128 dropped=2 points=130, and no nu x nv grid");
}

/// The xdata head of the entities of node `off`.
fn nurbsHead(a: Allocator, off: u64) ![]const u8 {
    return std.fmt.allocPrint(a, "1001\nVWX_SOURCE\n1071\n{d}\n1070\n", .{off});
}

/// `dxf` with the value of the `nth` group `code` after the first xdata of node `off`
/// replaced by `value`. `nth` counts from 0.
fn nurbsEdit(a: Allocator, dxf: []const u8, off: u64, code: []const u8, nth: usize, value: []const u8) ![]const u8 {
    var at = std.mem.indexOf(u8, dxf, try nurbsHead(a, off)) orelse return error.TestUnexpectedResult;
    const key = try std.fmt.allocPrint(a, "\n{s}\n", .{code});
    for (0..nth + 1) |_| at = (std.mem.indexOfPos(u8, dxf, at + 1, key) orelse return error.TestUnexpectedResult) + key.len - 1;
    const start = at + 1;
    const end = std.mem.indexOfScalarPos(u8, dxf, start, '\n').?;
    return std.mem.concat(a, u8, &.{ dxf[0..start], value, dxf[end..] });
}

/// The value of the `nth` group `code` after the first xdata of node `off`.
fn nurbsValue(a: Allocator, dxf: []const u8, off: u64, code: []const u8, nth: usize) ![]const u8 {
    var at = std.mem.indexOf(u8, dxf, try nurbsHead(a, off)) orelse return error.TestUnexpectedResult;
    const key = try std.fmt.allocPrint(a, "\n{s}\n", .{code});
    for (0..nth + 1) |_| at = (std.mem.indexOfPos(u8, dxf, at + 1, key) orelse return error.TestUnexpectedResult) + key.len;
    return dxf[at..std.mem.indexOfScalarPos(u8, dxf, at, '\n').?];
}

/// `dxf` without the first SPLINE of node `off`.
fn nurbsDropSpline(a: Allocator, dxf: []const u8, off: u64) ![]const u8 {
    const head = std.mem.indexOf(u8, dxf, try nurbsHead(a, off)) orelse return error.TestUnexpectedResult;
    const start = std.mem.lastIndexOf(u8, dxf[0..head], "0\nSPLINE\n").?;
    return std.mem.concat(a, u8, &.{ dxf[0..start], dxf[nurbsNext(dxf, start)..] });
}

/// `dxf` with group 8 of the POLYLINE of node `off` set to `layer`.
fn nurbsLayer(a: Allocator, dxf: []const u8, off: u64, layer: []const u8) ![]const u8 {
    const head = std.mem.indexOf(u8, dxf, try nurbsHead(a, off)) orelse return error.TestUnexpectedResult;
    const entity = std.mem.lastIndexOf(u8, dxf[0..head], "\n0\nPOLYLINE\n").?;
    const at = std.mem.indexOfPos(u8, dxf[0..head], entity, "\n8\n") orelse return error.TestUnexpectedResult;
    const start = at + 3;
    const end = std.mem.indexOfScalarPos(u8, dxf, start, '\n').?;
    return std.mem.concat(a, u8, &.{ dxf[0..start], layer, dxf[end..] });
}

/// `dxf` without the POLYLINE of node `off` and its VERTEX and SEQEND records.
fn nurbsDropPolyface(a: Allocator, dxf: []const u8, off: u64) ![]const u8 {
    const head = std.mem.indexOf(u8, dxf, try nurbsHead(a, off)) orelse return error.TestUnexpectedResult;
    const start = std.mem.lastIndexOf(u8, dxf[0..head], "0\nPOLYLINE\n").?;
    const seq = std.mem.indexOfPos(u8, dxf, head, "\n0\nSEQEND\n").?;
    return std.mem.concat(a, u8, &.{ dxf[0..start], dxf[nurbsNext(dxf, seq + 1)..] });
}

/// The offset of the group code 0 that follows the entity whose code 0 line starts at `at`.
/// The walk steps over code and value lines in pairs, so a layer named 0 is a value.
fn nurbsNext(dxf: []const u8, at: usize) usize {
    var pos = at;
    var first = true;
    while (true) {
        const code_end = std.mem.indexOfScalarPos(u8, dxf, pos, '\n').?;
        if (!first and std.mem.eql(u8, std.mem.trim(u8, dxf[pos..code_end], " "), "0")) return pos;
        first = false;
        pos = std.mem.indexOfScalarPos(u8, dxf, code_end + 1, '\n').? + 1;
    }
}

test "nurbs: corrupt or dropped geometry, a changed weight and wrong units fail" {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const N = Fixture("n");
    // A polyface vertex moved by 0.001 mm.
    try expectNurbs(a, try nurbsEdit(a, N.dxf, nf_flat, "20", 0, "200.001000"), N.stream, N.stderr, "td113 684 polyface vertex 0 is");
    // The curved td113 loses its polyface.
    try expectNurbs(a, try nurbsDropPolyface(a, N.dxf, nf_curved), N.stream, N.stderr, "td113 at 2064: the row claims a mesh, and no DXF polyface carries its VWX_SOURCE");
    // The first face record of the curved td113 with its 71 and 72 indices swapped.
    const first = try nurbsValue(a, N.dxf, nf_curved, "71", 0);
    const second = try nurbsValue(a, N.dxf, nf_curved, "72", 0);
    const flip = try nurbsEdit(a, try nurbsEdit(a, N.dxf, nf_curved, "71", 0, second), nf_curved, "72", 0, first);
    try expectNurbs(a, flip, N.stream, N.stderr, "td113 2064: 1 triangles have zero area or a normal against Su x Sv");
    // The SPLINE weight of the rational arc and the weight in the td111 record.
    try expectNurbs(a, try fixtureSwap(a, N.dxf, "41\n0.5\n", "41\n0.6\n"), N.stream, N.stderr, "td111 2592 SPLINE 0: weight 1 is 0.6, and the record holds 0.5");
    const st = try a.dupe(u8, N.stream);
    std.mem.writeInt(u64, st[nf_curve + 144 + 16 + 32 + 24 ..][0..8], @bitCast(@as(f64, 0.6)), .little);
    try expectNurbs(a, N.dxf, st, N.stderr, "td111 2592 SPLINE 0: weight 1 is 0.5, and the record holds 0.6");
    // The SPLINE degree.
    try expectNurbs(a, try nurbsEdit(a, N.dxf, nf_curve, "71", 0, "3"), N.stream, N.stderr, "td111 2592 SPLINE 1: 71 is 3, and the piece has degree 1");
    // $INSUNITS 1 is inches, so the checker scales the record by 25.4.
    try expectNurbs(a, try fixtureSwap(a, N.dxf, "$INSUNITS\n70\n4\n", "$INSUNITS\n70\n1\n"), N.stream, N.stderr, "td113 684 polyface vertex 0 is");
}

test "nurbs: a wrong trim target, a missing target mesh, a dropped SPLINE and a changed hidden state fail" {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const N = Fixture("n");
    // The trim at 1292 names the hidden td113 4332 as its target.
    try expectNurbs(a, N.dxf, N.stream, try fixtureSwap(a, N.stderr, "\"detail\":\"trim of td113 684: ", "\"detail\":\"trim of td113 4332: "), "row at 1292: trim detail");
    // The td113 of the trim in the definition loses its polyface.
    try expectNurbs(a, try nurbsDropPolyface(a, N.dxf, nf_def), N.stream, N.stderr, "row at 17356: trim fallback, and the polyfaces or 3DSOLIDs of td113 16748 are not verified");
    // The curved td113 claims an exact bound.
    try expectNurbs(a, N.dxf, N.stream, try fixtureSwap(a, N.stderr, "rectangle_grid sampled", "rectangle_grid exact"), "bound exact");
    // The first SPLINE of the td111 at 2592 is gone.
    try expectNurbs(a, try nurbsDropSpline(a, N.dxf, nf_curve), N.stream, N.stderr, "holds 1 SPLINE records");
    // The trim of the hidden td113 is reported as visible.
    try expectNurbs(a, N.dxf, N.stream, try fixtureSwap(a, N.stderr, "\"source_offset\":4940,\"source_ref\":null,\"node_type\":111,\"layer\":\"L\",\"class\":null,\"hidden\":true,\"hidden_source\":\"layer\"", "\"source_offset\":4940,\"source_ref\":null,\"node_type\":111,\"layer\":\"L\",\"class\":null,\"hidden\":false,\"hidden_source\":null"), "row at 4940: trim hidden false");
    // The polyface of the hidden td113 is written on its visible layer.
    try expectNurbs(a, try nurbsLayer(a, N.dxf, nf_hidden, "L"), N.stream, N.stderr, "row at 4940: trim hidden true, and DXF line 7559 of td113 4332 is shown");
}

/// `dxf` with the polyface POLYLINE of node `off` turned into one 3DSOLID with the same handle,
/// layer and xdata, as src/complete_export.zig `Complete.splineSolid` writes it. Its body data is one
/// inline SAT line, which the checker reads as present and does not decode.
fn nurbsSolid(a: Allocator, dxf: []const u8, off: u64) ![]const u8 {
    const head = std.mem.indexOf(u8, dxf, try nurbsHead(a, off)) orelse return error.TestUnexpectedResult;
    const start = std.mem.lastIndexOf(u8, dxf[0..head], "0\nPOLYLINE\n").?;
    const mesh = std.mem.indexOfPos(u8, dxf, start, "100\nAcDbPolyFaceMesh\n").?;
    const vertex = std.mem.indexOfPos(u8, dxf, head, "\n0\nVERTEX\n").? + 1;
    const seq = std.mem.indexOfPos(u8, dxf, head, "\n0\nSEQEND\n").?;
    return std.mem.concat(a, u8, &.{ dxf[0..start], "0\n3DSOLID\n", dxf[start + "0\nPOLYLINE\n".len .. mesh], "100\nAcDbModelerGeometry\n70\n1\n1\n700 0 1 0\n", dxf[head..vertex], dxf[nurbsNext(dxf, seq + 1)..] });
}

/// The `Complete.splineSolid` detail of the td113 at `off` in `stream`, with `extra` added to
/// the net size in u.
fn nurbsSplineDetail(a: Allocator, stream: []const u8, off: u64, kind: []const u8, extra: usize) ![]const u8 {
    var why: []const u8 = "";
    const n = (try nc.readNet(a, stream, off, &why)) orelse return error.TestUnexpectedResult;
    return std.fmt.allocPrint(a, "td113 {s} spline_solid net={d}x{d} degree={d}x{d} rational={} edges=4 singular=0,0", .{ kind, n.n[0] + extra, n.n[1], n.degree[0], n.degree[1], n.rational() });
}

test "nurbs: a td113 written as a spline 3DSOLID passes, and one with neither a 3DSOLID nor a row or polyface fails" {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const N = Fixture("n");
    const mesh_detail = "trim of td113 684: td113 full_rectangle rectangle_grid exact deviation=0.000e0 mm points=4 triangles=2 dropped=0";
    const spline = try std.fmt.allocPrint(a, "trim of td113 684: {s}", .{try nurbsSplineDetail(a, N.stream, nf_flat, "full_rectangle", 0)});
    const solid_dxf = try nurbsSolid(a, N.dxf, nf_flat);
    try expectNurbs(a, solid_dxf, N.stream, try fixtureSwap(a, N.stderr, mesh_detail, spline), null);
    // The td113 at 684 has no row, and its polyface is gone with no 3DSOLID in its place.
    try expectNurbs(a, try nurbsDropPolyface(a, N.dxf, nf_flat), N.stream, try fixtureSwap(a, N.stderr, mesh_detail, spline), "td113 at 684: the census owner has 1 routes, and no row, polyface or 3DSOLID names it");
    // The 3DSOLID and the polyface both carry its VWX_SOURCE.
    const at = std.mem.indexOf(u8, solid_dxf, "0\n3DSOLID\n5\n3000\n").?;
    const both = try std.mem.concat(a, u8, &.{ solid_dxf[0..at], "0\n3DSOLID\n5\n2FFF\n", solid_dxf[at + "0\n3DSOLID\n5\n3000\n".len .. nurbsNext(solid_dxf, at)], N.dxf[at..] });
    try expectNurbs(a, both, N.stream, N.stderr, "td113 at 684: 1 3DSOLIDs carry its VWX_SOURCE, with a row 'null' and 1 other DXF entities");
    // The trim detail names a net that the record does not hold.
    const wrong = try std.fmt.allocPrint(a, "trim of td113 684: {s}", .{try nurbsSplineDetail(a, N.stream, nf_flat, "full_rectangle", 1)});
    try expectNurbs(a, solid_dxf, N.stream, try fixtureSwap(a, N.stderr, mesh_detail, wrong), "names a spline td113 684, and the checker finds spline true kind full_rectangle");
    // The trim detail names the kind untrimmed for a full_rectangle td113.
    const kind = try std.fmt.allocPrint(a, "trim of td113 684: {s}", .{try nurbsSplineDetail(a, N.stream, nf_flat, "untrimmed", 0)});
    try expectNurbs(a, solid_dxf, N.stream, try fixtureSwap(a, N.stderr, mesh_detail, kind), "names a spline td113 684");
    // The polyface detail stays on the trim of a td113 written as a 3DSOLID.
    try expectNurbs(a, solid_dxf, N.stream, N.stderr, "names an exact td113 684, and the checker finds kind full_rectangle exact true spline true");
}

test "nurbs: a declined spline_solid suffix parses, and a decline cause of another kind fails" {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const N = Fixture("n");
    const mesh = "td113 untrimmed rectangle_grid sampled deviation=3.433e-3 mm points=130 triangles=128 dropped=0";
    // The td113 at 2064 is untrimmed. `Complete.splineSolid` declines it for a closed surface.
    try expectNurbs(a, N.dxf, N.stream, try fixtureSwap(a, N.stderr, mesh, mesh ++ "; spline_solid declined: closed"), null);
    try expectNurbs(a, N.dxf, N.stream, try fixtureSwap(a, N.stderr, mesh, mesh ++ "; spline_solid declined: curved"), "row at 2064: td113 spline_solid declined: curved, and the checker finds kind untrimmed");
    try expectNurbs(a, N.dxf, N.stream, try fixtureSwap(a, N.stderr, mesh, mesh ++ "; spline_solid declined: "), "is not 'td113 KIND METHOD BOUND");
}

/// `stderr` with the fallback row of the td111 or td113 at `off` turned into an omitted row
/// with `reason` and `detail`, and the summary counts moved from fallback to omitted.
fn nurbsOmit(a: Allocator, stderr: []const u8, off: u64, reason: []const u8, detail: []const u8) ![]const u8 {
    const key = try std.fmt.allocPrint(a, "\"source_offset\":{d},", .{off});
    const at = std.mem.indexOf(u8, stderr, key) orelse return error.TestUnexpectedResult;
    const start = if (std.mem.lastIndexOfScalar(u8, stderr[0..at], '\n')) |i| i + 1 else 0;
    const end = std.mem.indexOfScalarPos(u8, stderr, at, '\n').?;
    const line = stderr[start..end];
    const st = std.mem.indexOf(u8, line, "\"status\":").?;
    const node_td: []const u8 = if (std.mem.indexOf(u8, line, "\"node_type\":113,") != null) "113" else "111";
    const row = try std.fmt.allocPrint(a, "{s}\"status\":\"omitted\",\"reason\":\"{s}\",\"detail\":\"{s}\",\"representation\":null,\"placements\":{s}}}", .{ line[0..st], reason, detail, if (std.mem.indexOf(u8, line, "\"placements\":null") != null) "null" else "1" });
    const joined = try std.mem.concat(a, u8, &.{ stderr[0..start], row, stderr[end..] });
    const out = try fixtureSwap(a, joined, "\"fallback\":4,\"omitted\":5,", "\"fallback\":3,\"omitted\":6,");
    const by = try std.fmt.allocPrint(a, "\"{s}\":{{\"owners\":", .{node_td});
    const b = std.mem.indexOf(u8, out, by).?;
    const fb = std.mem.indexOfPos(u8, out, b, "\"fallback\":").? + "\"fallback\":".len;
    const fe = std.mem.indexOfScalarPos(u8, out, fb, ',').?;
    const fallback = try std.fmt.parseInt(u64, out[fb..fe], 10);
    const ob = std.mem.indexOfPos(u8, out, fe, "\"omitted\":").? + "\"omitted\":".len;
    const oe = std.mem.indexOfScalarPos(u8, out, ob, ',').?;
    const omitted = try std.fmt.parseInt(u64, out[ob..oe], 10);
    return std.fmt.allocPrint(a, "{s}{d}{s}{d}{s}", .{ out[0..fb], fallback - 1, out[fe..ob], omitted + 1, out[oe..] });
}

/// The `n` fixture with the polyface of the td113 at 2064 removed and its row omitted with
/// `detail`. The summary drops the polyface from `entities`.
fn nurbsDropCurved(a: Allocator, N: type, detail: []const u8) !struct { dxf: []const u8, stderr: []const u8 } {
    const err = try fixtureSwap(a, try nurbsOmit(a, N.stderr, nf_curved, "missing_topology", detail), "\"entities\":8,", "\"entities\":7,");
    return .{ .dxf = try nurbsDropPolyface(a, N.dxf, nf_curved), .stderr = err };
}

/// Expect fixture n with the second INSERT of VW_BLOCK_A000 at 42 = -2, the definition trim
/// row with world object `def` and `swap` applied to the rows to pass when `want` is null or
/// to fail with `want`. `cap` is `Dxf.occ_cap`.
fn expectWorld(def: []const u8, swap_from: []const u8, swap_to: []const u8, cap: usize, want: ?[]const u8) !void {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const N = Fixture("n");
    const ins = "2\nVW_BLOCK_A000\n10\n300.000000000\n20\n0.000000000\n30\n0.000000000\n41\n1.000000000000\n42\n1.000000000000\n";
    try testing.expectEqual(@as(usize, 1), std.mem.count(u8, N.dxf, ins));
    const dxf = try std.mem.replaceOwned(u8, a, N.dxf, ins, ins[0 .. ins.len - "1.000000000000\n".len] ++ "-2.000000000000\n");
    var rows = try std.mem.replaceOwned(u8, a, N.stderr, "\"placements\":2,\"world\":" ++ block_world, try std.mem.concat(a, u8, &.{ "\"placements\":2,\"world\":", def }));
    if (swap_from.len > 0) {
        try testing.expect(std.mem.indexOf(u8, rows, swap_from) != null);
        rows = try std.mem.replaceOwned(u8, a, rows, swap_from, swap_to);
    }
    const x = try fixtureDxfCheckCap(a, dxf, N.stream, rows, N.census, cap);
    const ok = if (want) |w| x.fails > 0 and std.mem.indexOf(u8, x.out, w) != null else x.fails == 0;
    if (!ok) {
        std.debug.print("expected {s}, got:\n{s}\n", .{ want orelse "no failure", x.out });
        return error.TestUnexpectedResult;
    }
}

/// Expect fixture n with the world object `world` on the definition trim row to report each of
/// `kvs` and to fail with `want`, or to pass when `want` is null. `stretch` writes the second
/// INSERT of VW_BLOCK_A000 with 42 = -2. `ecap` is `Dxf.export_cap`.
fn expectWorldCap(world: []const u8, stretch: bool, ecap: usize, kvs: []const []const u8, want: ?[]const u8) !void {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const N = Fixture("n");
    const ins = "2\nVW_BLOCK_A000\n10\n300.000000000\n20\n0.000000000\n30\n0.000000000\n41\n1.000000000000\n42\n1.000000000000\n";
    const dxf = if (stretch) try fixtureSwap(a, N.dxf, ins, ins[0 .. ins.len - "1.000000000000\n".len] ++ "-2.000000000000\n") else N.dxf;
    const rows = try fixtureSwap(a, N.stderr, "\"placements\":2,\"world\":" ++ block_world, try std.mem.concat(a, u8, &.{ "\"placements\":2,\"world\":", world }));
    var r = Report{ .a = a, .doc = "fixture" };
    var d = try Dxf.init(a, &r);
    d.export_cap = ecap;
    try d.parse(dxf);
    var c = Census{};
    try c.parse(a, &r, N.census);
    var src = try Source.parse(a, N.stream);
    try checkDiagnostics(a, &r, rows, &c, &d, .{ .require = true, .source = &src });
    var ok = if (want) |w| r.fails > 0 and std.mem.indexOf(u8, r.out.items, w) != null else r.fails == 0;
    for (kvs) |kv| ok = ok and std.mem.indexOf(u8, r.out.items, kv) != null;
    if (!ok) {
        std.debug.print("expected the kvs and {s}, got:\n{s}\n", .{ want orelse "no failure", r.out.items });
        return error.TestUnexpectedResult;
    }
}

test "binding followups: a product world bound needs more INSERT chains than the export occurrence cap" {
    try testing.expectEqual(@as(usize, 1024), export_cap);
    // VW_BLOCK_A000 at the identity and at diag(1, -2, 1). The per-INSERT products give 1 to 2.
    const stretched = "{\"deviation_mm\":0e0,\"scale_min\":1e0,\"scale_max\":2e0,\"bound\":\"product\",\"mirrored\":1,\"nonuniform\":null,\"rounding_mm\":1.7320508075688772e-6,\"classes\":null}";
    try expectWorldCap(stretched, true, export_cap, &.{}, "row at 17356: world bound product, and the 2 INSERT chains of block vw_block_a000 compose at most 2 distinct matrices. src/export_report.zig occurrence_cap 1024 keeps them");
    try expectWorldCap(stretched, true, 2, &.{}, "row at 17356: world bound product, and the 2 INSERT chains");
    try expectWorldCap(stretched, true, 1, &.{"\tnurbs_world_cap_undecided\t0\t0\n"}, null);
    // Two identity INSERTs compose one distinct matrix. A cap of 1 leaves the bound open.
    const twice = "{\"deviation_mm\":0e0,\"scale_min\":1e0,\"scale_max\":1e0,\"bound\":\"product\",\"mirrored\":0,\"nonuniform\":null,\"rounding_mm\":8.660254037844386e-7,\"classes\":null}";
    try expectWorldCap(twice, false, 1, &.{"\tnurbs_world_cap_undecided\t1\t0\n"}, null);
    try expectWorldCap(twice, false, export_cap, &.{}, "row at 17356: world bound product, and the 2 INSERT chains of block vw_block_a000 compose at most 2 distinct matrices");
    try expectWorldCap(block_world, false, 1, &.{"\tnurbs_world_cap_undecided\t0\t0\n"}, null);
    // Two distinct matrices over a cap of 1 leave a composite bound open.
    const composite = "{\"deviation_mm\":0e0,\"scale_min\":1e0,\"scale_max\":2e0,\"bound\":\"composite\",\"mirrored\":1,\"nonuniform\":1,\"rounding_mm\":1.7320508075688772e-6," ++
        "\"classes\":[{\"count\":1,\"mirrored\":false,\"scale_min\":1e0,\"scale_max\":1e0,\"deviation_mm\":0e0},{\"count\":1,\"mirrored\":true,\"scale_min\":1e0,\"scale_max\":2e0,\"deviation_mm\":0e0}]}";
    try expectWorldCap(composite, true, 1, &.{"\tnurbs_world_cap_undecided\t0\t1\n"}, null);
    try expectWorldCap(composite, true, export_cap, &.{"\tnurbs_world_cap_undecided\t0\t0\n"}, null);
}

/// Fixture n with `extra` more INSERTs of VW_BLOCK_A000 by the td15 at 3288, as parts 1 to
/// `extra`. With `turn` part i rotates by i hundredths of a degree, so each copy composes one
/// more distinct matrix. Without `turn` each copy composes the identity. The trim row at 17356
/// takes `world`, and the census, row and summary counts take the copies.
fn capFixture(a: Allocator, extra: usize, turn: bool, world: []const u8) !struct { dxf: []const u8, stderr: []const u8, census: []const u8 } {
    const N = Fixture("n");
    const head = "0\nINSERT\n5\n300E\n";
    const s = std.mem.indexOf(u8, N.dxf, head).?;
    const xd = "1071\n3288\n1070\n15\n1071\n11\n1071\n0\n1071\n0\n";
    const x = std.mem.indexOfPos(u8, N.dxf, s, xd).?;
    const e = x + xd.len;
    var out: ArrayList(u8) = .empty;
    try out.appendSlice(a, N.dxf[0..e]);
    for (1..extra + 1) |i| {
        const deg: f64 = if (turn) @as(f64, @floatFromInt(i)) / 100 else 0;
        const body = try fixtureSwap(a, N.dxf[s + head.len .. x], "50\n0.000000000000\n", try std.fmt.allocPrint(a, "50\n{d:.12}\n", .{deg}));
        try out.print(a, "0\nINSERT\n5\n{X}\n{s}1071\n3288\n1070\n15\n1071\n11\n1071\n{d}\n1071\n0\n", .{ 0x10000 + i, body, i });
    }
    try out.appendSlice(a, N.dxf[e..]);
    const n = 2 + extra;
    const dxf = try fixtureSwap(a, out.items, "$HANDSEED\n5\n3129\n", "$HANDSEED\n5\n20000\n");
    var rows = try fixtureSwap(a, N.stderr, "\"placements\":2,\"world\":" ++ block_world, try std.fmt.allocPrint(a, "\"placements\":{d},\"world\":{s}", .{ n, world }));
    rows = try fixtureSwap(a, rows, "\"entities\":8,\"inserts\":2,", try std.fmt.allocPrint(a, "\"entities\":{d},\"inserts\":{d},", .{ 8 + extra, n }));
    const census = try fixtureSwap(a, N.census, "\"instances\":2,\"eligible\":2,", try std.fmt.allocPrint(a, "\"instances\":{d},\"eligible\":{d},", .{ n, n }));
    return .{ .dxf = dxf, .stderr = rows, .census = census };
}

/// Expect `capFixture` under `Dxf.occ_cap` `cap` to fail with `want`, or to pass when `want`
/// is null. The output holds an UNDECIDED line with `undecided`, or none when it is null.
fn expectCap(extra: usize, turn: bool, world: []const u8, cap: usize, want: ?[]const u8, undecided: ?[]const u8) !void {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const N = Fixture("n");
    const f = try capFixture(a, extra, turn, world);
    const x = try fixtureDxfCheckCap(a, f.dxf, N.stream, f.stderr, f.census, cap);
    var ok = if (want) |w| x.fails > 0 and std.mem.indexOf(u8, x.out, w) != null else x.fails == 0;
    if (undecided) |u| {
        const at = std.mem.indexOf(u8, x.out, "UNDECIDED\tfixture\t");
        ok = ok and at != null and std.mem.indexOfPos(u8, x.out, at.?, u) != null;
    } else ok = ok and std.mem.indexOf(u8, x.out, "UNDECIDED") == null;
    if (!ok) {
        std.debug.print("expected {s} and undecided {s}, got:\n{s}\n", .{ want orelse "no failure", undecided orelse "none", x.out });
        return error.TestUnexpectedResult;
    }
}

test "binding followups: the product and composite bounds at the 1024 occurrence cap are decided or reported undecided" {
    try testing.expectEqual(@as(usize, 1024), export_cap);
    const product = "{\"deviation_mm\":0e0,\"scale_min\":1e0,\"scale_max\":1e0,\"bound\":\"product\",\"mirrored\":0,\"nonuniform\":null,\"rounding_mm\":8.660254037844386e-7,\"classes\":null}";
    // 1024 identity chains fit occurrence_cap, so product fails. 1025 chains of one checker
    // matrix leave product open.
    try expectCap(1022, false, product, occ_cap, "row at 17356: world bound product, and the 1024 INSERT chains of block vw_block_a000 compose at most 1024 distinct matrices", null);
    try expectCap(1023, false, product, occ_cap, null, "row at 17356: world bound product, and the 1025 INSERT chains of block vw_block_a000 compose 1 distinct checker matrices, at most src/export_report.zig occurrence_cap 1024");
    // 1025 distinct checker matrices decide a conservative product bound.
    try expectCap(1024, true, product, occ_cap, null, null);
    try expectCap(1024, true, product, 1024, null, null);
    const wide = "{\"deviation_mm\":0e0,\"scale_min\":1e0,\"scale_max\":2e0,\"bound\":\"product\",\"mirrored\":0,\"nonuniform\":null,\"rounding_mm\":1.7320508075688772e-6,\"classes\":null}";
    try expectCap(1024, true, wide, occ_cap, "row at 17356: world product scales 1e0 to 2e0, and the per-INSERT products of block vw_block_a000 give", null);
    const classes = "\"classes\":[{{\"count\":{d},\"mirrored\":false,\"scale_min\":1e0,\"scale_max\":1e0,\"deviation_mm\":0e0}}]}}";
    const composite = "{{\"deviation_mm\":0e0,\"scale_min\":1e0,\"scale_max\":1e0,\"bound\":\"composite\",\"mirrored\":0,\"nonuniform\":0,\"rounding_mm\":8.660254037844386e-7," ++ classes;
    var buf: [512]u8 = undefined;
    // 1024 distinct matrices decide composite. 1025 leave it open below the checker cap and
    // fail it at a checker cap of 1024.
    try expectCap(1023, true, try std.fmt.bufPrint(&buf, composite, .{1025}), occ_cap, null, null);
    try expectCap(1024, true, try std.fmt.bufPrint(&buf, composite, .{1026}), occ_cap, null, "row at 17356: world bound composite, and the INSERT chains of block vw_block_a000 compose 1025 distinct checker matrices, more than src/export_report.zig occurrence_cap 1024");
    try expectCap(1024, true, try std.fmt.bufPrint(&buf, composite, .{1026}), 1024, "row at 17356: world bound composite, and the INSERT chains of block vw_block_a000 compose more than 1024 distinct matrices", null);
}

test "L6: the world object of a td113 row binds to the composed INSERT chains of its block" {
    // VW_BLOCK_A000 is placed at the identity and at diag(1, -2, 1). The second occurrence
    // mirrors and stretches y. Its rounding is the square root of 3 times 0.5e-6 mm times 2.
    const def = "{\"deviation_mm\":0e0,\"scale_min\":1e0,\"scale_max\":2e0,\"bound\":\"composite\",\"mirrored\":1,\"nonuniform\":1,\"rounding_mm\":1.7320508075688772e-6," ++
        "\"classes\":[{\"count\":1,\"mirrored\":false,\"scale_min\":1e0,\"scale_max\":1e0,\"deviation_mm\":0e0},{\"count\":1,\"mirrored\":true,\"scale_min\":1e0,\"scale_max\":2e0,\"deviation_mm\":0e0}]}";
    try expectWorld(def, "", "", occ_cap, null);
    try expectWorld(block_world, "", "", occ_cap, "row at 17356: world scales 1e0 to 1e0, and the composed INSERT chains of block vw_block_a000 give 1e0 to 2e0");
    try expectWorld(def, "\"mirrored\":1", "\"mirrored\":0", occ_cap, "row at 17356: world mirrored is not 1");
    try expectWorld(def, "\"nonuniform\":1", "\"nonuniform\":0", occ_cap, "row at 17356: world nonuniform is not 1");
    try expectWorld(def, "\"bound\":\"composite\",\"mirrored\":1", "\"bound\":\"product\",\"mirrored\":1", occ_cap, "row at 17356: world bound product with a nonuniform count");
    try expectWorld(def, "\"deviation_mm\":3.433e-3,\"scale_min\"", "\"deviation_mm\":6.866e-3,\"scale_min\"", occ_cap, "row at 2064: world deviation_mm 6.866e-3, and the detail deviation times scale_max is 3.433e-3");
    try expectWorld(def, ",\"world\":" ++ identity_world ++ "}\n{\"schema\":\"vwx-export/1\",\"kind\":\"object\",\"source_offset\":2064", "}\n{\"schema\":\"vwx-export/1\",\"kind\":\"object\",\"source_offset\":2064", occ_cap, "row at 1292: no world field");
    try expectWorld(def, "\"rounding_mm\":1.7320508075688772e-6", "\"rounding_mm\":8.660254037844386e-7", occ_cap, "row at 17356: world rounding_mm 8.660254037844386e-7, and the 6 vertex decimals over 1e0 DXF units per mm times scale_max give 1.732050807568877");
    try expectWorld(def, "\"rounding_mm\":1.7320508075688772e-6", "\"rounding_mm\":null", occ_cap, "row at 17356: world rounding_mm is not a number");
    try expectWorld(def, "{\"count\":1,\"mirrored\":true", "{\"count\":2,\"mirrored\":true", occ_cap, "row at 17356: world class 1 counts 2, and 1 composed INSERT chains of block vw_block_a000 join it");
    try expectWorld(def, ",{\"count\":1,\"mirrored\":true,\"scale_min\":1e0,\"scale_max\":2e0,\"deviation_mm\":0e0}", "", occ_cap, "row at 17356: a composed INSERT chain of block vw_block_a000 with scales 1e0 to 2e0 and mirrored true joins no world class");
    try expectWorld(def, "\"mirrored\":true,\"scale_min\":1e0,\"scale_max\":2e0", "\"mirrored\":false,\"scale_min\":1e0,\"scale_max\":2e0", occ_cap, "joins no world class");
    try expectWorld(def, "\"deviation_mm\":3.433e-3}]", "\"deviation_mm\":1e-3}]", occ_cap, "row at 2064: world class 0 deviation_mm 1e-3, and the detail deviation times its scale_max is 3.433e-3");
    try expectWorld(def, "\"classes\":[{\"count\":1,\"mirrored\":false,\"scale_min\":1e0,\"scale_max\":1e0,\"deviation_mm\":0e0},{\"count\":1,\"mirrored\":true,\"scale_min\":1e0,\"scale_max\":2e0,\"deviation_mm\":0e0}]", "\"classes\":null", occ_cap, "row at 17356: world classes is null, and the composed INSERT chains of block vw_block_a000 fall in 2 classes");
    // With a cap of 1 the two distinct matrices take the product bound.
    const prod = "{\"deviation_mm\":0e0,\"scale_min\":1e0,\"scale_max\":2e0,\"bound\":\"product\",\"mirrored\":1,\"nonuniform\":null,\"rounding_mm\":1.7320508075688772e-6,\"classes\":null}";
    try expectWorld(prod, "", "", 1, null);
    try expectWorld(def, "", "", 1, "row at 17356: world bound composite, and the INSERT chains of block vw_block_a000 compose more than 1 distinct matrices");
    try expectWorld(prod, "\"scale_max\":2e0,\"bound\":\"product\"", "\"scale_max\":3e0,\"bound\":\"product\"", 1, "row at 17356: world product scales 1e0 to 3e0, and the per-INSERT products of block vw_block_a000 give 1e0 to 2e0");
    try expectWorld(prod, "\"classes\":null}", "\"classes\":[{\"count\":2,\"mirrored\":false,\"scale_min\":1e0,\"scale_max\":2e0,\"deviation_mm\":0e0}]}", 1, "row at 17356: world classes is set, and the bound is product or the placements saturate");
}

test "L7: the summary precision binds to the decimals of the DXF coordinate texts and $INSUNITS" {
    const ok = "{\"deviation_mm\":0e0,\"scale_min\":1e0,\"scale_max\":2e0,\"bound\":\"composite\",\"mirrored\":1,\"nonuniform\":1,\"rounding_mm\":1.7320508075688772e-6," ++
        "\"classes\":[{\"count\":1,\"mirrored\":false,\"scale_min\":1e0,\"scale_max\":1e0,\"deviation_mm\":0e0},{\"count\":1,\"mirrored\":true,\"scale_min\":1e0,\"scale_max\":2e0,\"deviation_mm\":0e0}]}";
    try expectWorld(ok, "\"polyface_decimals\":6", "\"polyface_decimals\":7", occ_cap, "summary: precision polyface_decimals 7, and the DXF texts hold 6 to 6 decimals");
    try expectWorld(ok, "\"spline_decimals\":9", "\"spline_decimals\":-1", occ_cap, "summary: precision spline_decimals is not a non-negative integer");
    try expectWorld(ok, "\"spline_rounding_mm\":5e-10", "\"spline_rounding_mm\":5e-9", occ_cap, "summary: precision spline_rounding_mm 5e-9, and half a unit of decimal 9 over 1e0 DXF units per mm is 5e-10");
    try expectWorld(ok, "\"polyface_rounding_mm\":5e-7", "\"polyface_rounding_mm\":\"5e-7\"", occ_cap, "summary: precision polyface_rounding_mm is not a number");
    try expectWorld(ok, n_precision, "", occ_cap, "summary: precision is absent, and the DXF holds td113 polyface vertices or SPLINE control points");
}

test "L6: Dxf.occ composes nested INSERTs and svExtremes matches a shear" {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    // Model space places B turned 90 degrees. B places C at x scale 3 and y scale -1 with
    // extrusion (0, 0, -1). Its OCS axes (-1, 0, 0), (0, 1, 0) and (0, 0, -1) are a
    // rotation, so the y scale alone mirrors.
    const blocks = "0\nSECTION\n2\nBLOCKS\n0\nBLOCK\n8\n0\n2\nB\n70\n0\n10\n0\n20\n0\n30\n0\n3\nB\n1\n\n" ++
        "0\nINSERT\n8\n0\n2\nC\n10\n0\n20\n0\n30\n0\n41\n3\n42\n-1\n210\n0\n220\n0\n230\n-1\n0\nENDBLK\n8\n0\n" ++
        "0\nBLOCK\n8\n0\n2\nC\n70\n0\n10\n0\n20\n0\n30\n0\n3\nC\n1\n\n0\nENDBLK\n8\n0\n0\nENDSEC\n";
    const ents = "0\nSECTION\n2\nENTITIES\n0\nINSERT\n8\n0\n2\nB\n10\n0\n20\n0\n30\n0\n50\n90\n0\nENDSEC\n0\nEOF\n";
    var r = Report{ .a = a, .doc = "t" };
    var d = try Dxf.init(a, &r);
    try d.parse(blocks ++ ents);
    const c = d.occ[d.block_index.get("c").?];
    try testing.expectEqual([2]u64{ 0, 1 }, c.sign);
    try testing.expectEqual(@as(usize, 1), c.mats.count());
    const sv = svExtremes(@bitCast(c.mats.keys()[0]));
    try testing.expectApproxEqRel(@as(f64, 1), sv[0], 1e-12);
    try testing.expectApproxEqRel(@as(f64, 3), sv[1], 1e-12);
    const sh = svExtremes(.{ 1, 1, 0, 0, 1, 0, 0, 0, 1 });
    try testing.expectApproxEqRel(@as(f64, (@sqrt(5.0) - 1) / 2.0), sh[0], 1e-12);
    try testing.expectApproxEqRel(@as(f64, (@sqrt(5.0) + 1) / 2.0), sh[1], 1e-12);
}

test "nurbs: a trim cause, a trim hidden state and an omitted td113 detail bind to the stream and the DXF" {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const N = Fixture("n");
    // The trim at 1292 shares one td31 parent and class state with td113 684, so each omitted cause fails.
    for ([_][]const u8{ "different_layer", "different_block", "different_hidden_state", "target_without_row", "target_not_surface_mesh", "unreached" }) |c| {
        const want = try std.fmt.allocPrint(a, "row at 1292: trim cause {s}, and the stream and DXF give the trim of td113 684 a fallback row", .{c});
        try expectNurbs(a, N.dxf, N.stream, try nurbsOmit(a, N.stderr, nf_flat_trim, "missing_topology", try std.fmt.allocPrint(a, "trim of td113 684: {s}", .{c})), want);
    }
    // The trim at 1292 in model space has no layer.
    try expectNurbs(a, N.dxf, N.stream, try fixtureSwap(a, N.stderr, "\"source_offset\":1292,\"source_ref\":null,\"node_type\":111,\"layer\":\"L\"", "\"source_offset\":1292,\"source_ref\":null,\"node_type\":111,\"layer\":null"), "row at 1292: trim layer null, and its scope");
    // The trim at 17356 in the definition names a layer.
    try expectNurbs(a, N.dxf, N.stream, try fixtureSwap(a, N.stderr, "\"source_offset\":17356,\"source_ref\":null,\"node_type\":111,\"layer\":null", "\"source_offset\":17356,\"source_ref\":null,\"node_type\":111,\"layer\":\"L\""), "row at 17356: trim layer 'L', and its scope");
    // The trim at 17356 in the definition says hidden. The DXF shows its layer-0 polyface through shown INSERTs.
    try expectNurbs(a, N.dxf, N.stream, try fixtureSwap(a, N.stderr, "\"source_offset\":17356,\"source_ref\":null,\"node_type\":111,\"layer\":null,\"class\":null,\"hidden\":false,\"hidden_source\":null", "\"source_offset\":17356,\"source_ref\":null,\"node_type\":111,\"layer\":null,\"class\":null,\"hidden\":true,\"hidden_source\":\"layer\""), "row at 17356: trim hidden true, and DXF line");
    // An omitted td113 at 2064 whose detail the checker decode contradicts.
    for ([_][2][]const u8{
        .{ "td113 crossing_trim", "the code is not a nurbs_nodes reason" },
        .{ "td113 trim_crossing", "the td113 has no trim" },
        .{ "td113 knot_descending", "the code names a record fault that the checker tests" },
        .{ "td113 untrimmed trim_polygon: no triangle of nonzero area", "the checker meshes kind untrimmed with rectangle_grid" },
        .{ "td113 polygon rectangle_grid: no triangle of nonzero area", "the checker finds kind untrimmed" },
    }) |x| {
        const m = try nurbsDropCurved(a, N, x[0]);
        try expectNurbs(a, m.dxf, N.stream, m.stderr, x[1]);
    }
    // The checker meshes no surface, so an empty mesh of the checker kind and method stays unconfirmed.
    const m = try nurbsDropCurved(a, N, "td113 untrimmed rectangle_grid: no triangle of nonzero area");
    const x = try fixtureDxfCheck(a, m.dxf, N.stream, m.stderr, N.census);
    if (x.fails != 0 or std.mem.indexOf(u8, x.out, "\tnurbs_td113_omitted_unconfirmed\t1\n") == null) {
        std.debug.print("expected one unconfirmed omission, got:\n{s}\n", .{x.out});
        return error.TestUnexpectedResult;
    }
}

test "nurbs: omittedWhy confirms a crossing trim and an out-of-domain trim point" {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const bow = [_][2]f64{ .{ 0, 0 }, .{ 1, 1 }, .{ 1, 0 }, .{ 0, 1 } };
    const square = [_][2]f64{ .{ 0, 0 }, .{ 1, 0 }, .{ 1, 1 }, .{ 0, 1 } };
    try testing.expect(try loopsCross(a, &.{&bow}));
    try testing.expect(!try loopsCross(a, &.{&square}));
    // A degree-1 piece from (0, 0) through (1.1, 0) to (0, 0.5) and back to (0, 0).
    const hw = [_][4]f64{ .{ 0, 0, 0, 1 }, .{ 1.1, 0, 0, 1 }, .{ 0, 0.5, 0, 1 }, .{ 0, 0, 0, 1 } };
    const knots = [_]f64{ 0, 0, 1, 2, 3, 3 };
    const piece = nc.Piece{ .degree = 1, .knots = &knots, .hw = &hw };
    try testing.expectEqual(@as(f64, 0), trimGap(&.{piece}));
    const loop = [_][2]f64{ .{ 0, 0 }, .{ 1.1, 0 }, .{ 0, 0.5 } };
    const rg = nc.Region{ .rect = null, .loops = &.{&loop}, .linear = true, .depth = &.{0} };
    var net: nc.Net = undefined;
    net.n = .{ 2, 2 };
    const row = NurbsRow{ .td = 113, .status = "omitted", .reason = "missing_topology", .detail = "td113 trim_domain", .repr = null, .hidden = false, .placements = 1 };
    try testing.expect(try omittedWhy(a, net, rg, &.{piece}, true, row) == .confirmed);
    var crossing = row;
    crossing.detail = "td113 trim_crossing";
    try testing.expect(try omittedWhy(a, net, rg, &.{piece}, true, crossing) == .contradicted);
    var degenerate = row;
    degenerate.detail = "td113 trim_degenerate";
    try testing.expect(try omittedWhy(a, net, rg, &.{piece}, true, degenerate) == .contradicted);
}

test "C6: a td15 whose ref resolves only by name places no definition" {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const s = try buildStream(a, &nodes_q2);
    const resolved = try Source.parse(a, s);
    try testing.expectEqual(@as(?u64, 1048), resolved.insts.items[0].prod);
    try testing.expectEqual(@as(?u8, reach_sheet), resolved.reach.get(1048));
    // Reference-list entry 10 holds address 0. The td16 at 1048 still carries ref 10 at +0x1a.
    std.mem.writeInt(u64, s[s.len - 12 ..][0..8], 0, .little);
    const named = try Source.parse(a, s);
    try testing.expectEqual(@as(?u64, null), named.insts.items[0].prod);
    try testing.expect(named.insts.items[0].by_name);
    try testing.expectEqual(@as(?u8, null), named.reach.get(1048));
    // The exporter writes unplaced_definition for the owner and missing_ref name_only for the td15.
    const text = comptime urRow("1148", "definition 1048: unplaced_definition") ++ diag_vis ++ diagRow("missing_ref", "800", "15", "null", "name_only") ++
        swap(sumR2("", ",\"missing_ref\":1"), "\"alternate_2d\":1,", "\"alternate_2d\":0,");
    try expectR2Stream(text, census_q2, s, null);
    const unresolved = comptime swap(diagRow("missing_ref", "800", "15", "null", "name_only"), "name_only", "unresolved");
    try expectR2Stream(comptime urRow("1148", "definition 1048: unplaced_definition") ++ diag_vis ++ unresolved ++ swap(sumR2("", ",\"missing_ref\":1"), "\"alternate_2d\":1,", "\"alternate_2d\":0,"), census_q2, s, "diagnostic missing_ref at 800: detail 'unresolved', and the stream gives the td15 name_only");
}

/// `expectR2` with the stream bytes `stream`.
fn expectR2Stream(text: []const u8, census_text: []const u8, stream: []const u8, want_fail: ?[]const u8) !void {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var src = try Source.parse(a, stream);
    const sha = try std.fmt.allocPrint(a, "\"stream_sha256\":\"{s}\"", .{&src.sha256});
    const t = try std.mem.replaceOwned(u8, a, text, "\"stream_sha256\":\"bb\"", sha);
    const ct = try std.mem.replaceOwned(u8, a, census_text, "\"stream_sha256\":\"bb\"", sha);
    var r = Report{ .a = a, .doc = "t" };
    var c = Census{};
    try c.parse(a, &r, ct);
    try checkDiagnostics(a, &r, t, &c, null, .{ .require = true, .source = &src });
    const ok = if (want_fail) |w| std.mem.indexOf(u8, r.out.items, w) != null else r.fails == 0;
    if (!ok) {
        std.debug.print("expected {s}, got:\n{s}\n", .{ want_fail orelse "no failure", r.out.items });
        return error.TestUnexpectedResult;
    }
}

/// One node of `c8Stream`. `close` appends a td0 that closes the innermost open container.
const C8 = union(enum) { def: u32, inst: u32, plugin, group_alt, layer, close };

/// A stream of `items` in order, with the offset of each item.
fn c8Stream(a: Allocator, items: []const C8) !struct { stream: []u8, offs: []u32 } {
    var nodes: ArrayList(Node) = .empty;
    const offs = try a.alloc(u32, items.len);
    var at: u32 = 0;
    for (items, offs) |it, *o| {
        o.* = at;
        const n: Node = switch (it) {
            .def => |ref| .{ .off = at, .size = 160, .td = 16, .ref = ref },
            .inst => |ref| .{ .off = at, .size = 160, .td = 15, .ref = ref },
            .plugin => .{ .off = at, .size = 160, .td = 86 },
            .group_alt => .{ .off = at, .size = 160, .td = 11, .alt = true },
            .layer => .{ .off = at, .size = 800, .td = 31, .kind = 1 },
            .close => .{ .off = at, .size = 160, .td = 0 },
        };
        try nodes.append(a, n);
        at += n.size;
    }
    return .{ .stream = try buildStream(a, nodes.items), .offs = offs };
}

/// The failed bits of `failedReach` and `failedPaths` for each td16 ref of 1 to 7, in
/// `want` order, after checking that both agree on every node.
fn c8Bits(a: Allocator, items: []const C8, diags: []const struct { item: usize, code: u3 }) ![8]u8 {
    const x = try c8Stream(a, items);
    var src = try Source.parse(a, x.stream);
    var fd: ArrayList(FailedDiag) = .empty;
    for (diags) |d| try fd.append(a, .{ .off = x.offs[d.item], .td = if (items[d.item] == .plugin) 86 else 15, .code = d.code });
    const fr = try src.failedReach(a, fd.items);
    const paths = try src.failedPaths(a, fd.items, &fr.good);
    var it = fr.failed.iterator();
    while (it.next()) |e| try testing.expectEqual(e.value_ptr.*, paths.get(e.key_ptr.*) orelse 0);
    try testing.expectEqual(fr.failed.count(), paths.count());
    var out: [8]u8 = @splat(0);
    for (items, x.offs) |item, off| switch (item) {
        .def => |ref| out[ref] = (fr.failed.get(off) orelse 0) | (if (fr.good.contains(off)) @as(u8, 0x80) else 0),
        else => {},
    };
    return out;
}

test "C8: hand-derived failed bits on a graph with a cycle, a plug-in and a component group" {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    // A design layer places A (ref 1) and C (ref 3), and a plug-in on it places B (ref 2). The
    // plug-in fails with malformed_node (bit 3) and the td15 of C fails with
    // degenerate_transform (bit 1). A places D, and D places E. B places C, and B places F
    // from a component group. C places B and G.
    const layer = [_]C8{ .layer, .{ .inst = 1 }, .plugin, .{ .inst = 2 }, .close, .{ .inst = 3 }, .close };
    const defs = [_][]const C8{
        &.{ .{ .def = 1 }, .{ .inst = 4 }, .close },
        &.{ .{ .def = 2 }, .{ .inst = 3 }, .group_alt, .{ .inst = 6 }, .close, .close },
        &.{ .{ .def = 3 }, .{ .inst = 2 }, .{ .inst = 7 }, .close },
        &.{ .{ .def = 4 }, .{ .inst = 5 }, .close },
        &.{ .{ .def = 5 }, .close },
        &.{ .{ .def = 6 }, .close },
        &.{ .{ .def = 7 }, .close },
    };
    // Bit 7 marks a good definition. B, C and G take both failed bits. F takes none, because
    // a component group passes alternate_2d.
    const want = [8]u8{ 0, 0x80, 0b1010, 0b1010, 0x80, 0x80, 0, 0b1010 };
    // Every order of the definitions after the layer gives the same bits.
    var perm = [_]usize{ 0, 1, 2, 3, 4, 5, 6 };
    var count: usize = 0;
    while (true) {
        var items: ArrayList(C8) = .empty;
        try items.appendSlice(a, &layer);
        for (perm) |i| try items.appendSlice(a, defs[i]);
        try testing.expectEqual(want, try c8Bits(a, items.items, &.{ .{ .item = 2, .code = 3 }, .{ .item = 5, .code = 1 } }));
        try testing.expectEqual(want, try c8Bits(a, items.items, &.{ .{ .item = 5, .code = 1 }, .{ .item = 2, .code = 3 } }));
        count += 1;
        if (!nextPermutation(&perm)) break;
    }
    try testing.expectEqual(@as(usize, 5040), count);
}

test "C8: the highest failed code wins along a chain and a good definition stops it" {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    // The layer places A through a td15 with unrepresentable_transform (bit 0) and B through a
    // td15 with recursive_block (bit 4). A and B place C. C places D. The layer also places E
    // cleanly, and C places E.
    const items = [_]C8{
        .layer,          .{ .inst = 1 }, .{ .inst = 2 }, .{ .inst = 5 }, .close,
        .{ .def = 1 },   .{ .inst = 3 }, .close,         .{ .def = 2 },  .{ .inst = 3 },
        .close,          .{ .def = 3 },  .{ .inst = 4 }, .{ .inst = 5 }, .close,
        .{ .def = 4 },   .close,         .{ .def = 5 },  .close,
    };
    const got = try c8Bits(a, &items, &.{ .{ .item = 1, .code = 0 }, .{ .item = 2, .code = 4 } });
    try testing.expectEqual([8]u8{ 0, 0b1, 0b10000, 0b10001, 0b10001, 0x80, 0, 0 }, got);
    // The cause of an unreached row is the highest bit.
    try testing.expectEqualStrings("recursive_block", failed_codes[7 - @clz(got[4])]);
}

/// The next permutation of `p` in lexicographic order, or false after the last.
fn nextPermutation(p: []usize) bool {
    if (p.len < 2) return false;
    var i = p.len - 1;
    while (i > 0 and p[i - 1] >= p[i]) i -= 1;
    if (i == 0) return false;
    var j = p.len - 1;
    while (p[j] <= p[i - 1]) j -= 1;
    std.mem.swap(usize, &p[i - 1], &p[j]);
    std.mem.reverse(usize, p[i..]);
    return true;
}
