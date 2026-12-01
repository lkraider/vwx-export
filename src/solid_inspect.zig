// SPDX-License-Identifier: Apache-2.0
//! Solid inspection: the solid query, the chain walk and the report. It reaches main.zig's names through the
//! aliases below.

const std = @import("std");
const main = @import("main.zig");
const Allocator = main.Allocator;
const CsgDecline = main.CsgDecline;
const NameTable = main.NameTable;
const PrismDecline = main.PrismDecline;
const Tree = main.Tree;
const WireDecline = main.WireDecline;
const Xt = main.Xt;
const census3d = main.census3d;
const census_schema = main.census_schema;
const composite_node = main.composite_node;
const csgDirectory = main.csgDirectory;
const csgResult = main.csgResult;
const csg_tree_node = main.csg_tree_node;
const extrude_node = main.extrude_node;
const findLayerName = main.findLayerName;
const freeCsg = main.freeCsg;
const groupChain = main.groupChain;
const hexSha = main.hexSha;
const instanceTarget = main.instanceTarget;
const lattice_node = main.lattice_node;
const layerNested = main.layerNested;
const parametric_node = main.parametric_node;
const prismFaces = main.prismFaces;
const readCsg = main.readCsg;
const readCsgWire = main.readCsgWire;
const readMultiPrism = main.readMultiPrism;
const readPrism = main.readPrism;
const underWall = main.underWall;
const version = main.version;
const writeJsonStr = main.writeJsonStr;
const xt_f = main.xt_f;
const xt_t = main.xt_t;

/// The `schema` value of the `vwx-export solid` header row. A change to a field name, a field
/// meaning or the row order takes a new number.
const solid_schema = "vwx-solid/1";

/// The most `--at`, `--ref` and `--td` selectors one `vwx-export solid` call takes.
pub const max_solid_selectors = 64;

/// The default and the largest `--limit`, in owner rows.
const solid_max_limit = 100_000;

/// The most ancestors an owner row lists. The walk stops there and the row says `limit`.
pub const max_solid_chain = 64;

/// The most lattices an owner row lists one by one. `count` covers all of them.
pub const max_solid_list = 16;

const SolidSelector = union(enum) { at: usize, ref: u16, td: u8 };

pub const SolidQuery = struct {
    sel: [max_solid_selectors]SolidSelector = undefined,
    n: usize = 0,
    limit: usize = solid_max_limit,
    /// `--schema=vwx-census/1` writes the placement census rows of `censusReport`.
    census: bool = false,
};

/// Parse the arguments of `vwx-export solid` that follow the file path. On `error.BadUsage`,
/// `why` names the argument that failed.
pub fn parseSolidQuery(argv: []const []const u8, why: *[]const u8) error{BadUsage}!SolidQuery {
    var q = SolidQuery{};
    var limit_seen = false;
    var schema_seen = false;
    for (argv) |a| {
        var s: SolidSelector = undefined;
        if (std.mem.startsWith(u8, a, "--schema=")) {
            const v = a["--schema=".len..];
            if (schema_seen or !(std.mem.eql(u8, v, solid_schema) or std.mem.eql(u8, v, census_schema))) {
                why.* = "--schema takes one value, vwx-solid/1 or vwx-census/1";
                return error.BadUsage;
            }
            q.census = std.mem.eql(u8, v, census_schema);
            schema_seen = true;
            continue;
        } else if (std.mem.startsWith(u8, a, "--at=")) {
            const v = a["--at=".len..];
            const o = if (std.mem.startsWith(u8, v, "0x"))
                std.fmt.parseUnsigned(usize, v[2..], 16)
            else
                std.fmt.parseUnsigned(usize, v, 10);
            s = .{ .at = o catch {
                why.* = "--at takes a decimal or 0x-prefixed hexadecimal offset of the decoded stream";
                return error.BadUsage;
            } };
        } else if (std.mem.startsWith(u8, a, "--ref=")) {
            const r = std.fmt.parseUnsigned(u16, a["--ref=".len..], 10) catch 0;
            if (r == 0) {
                why.* = "--ref takes a decimal reference from 1 to 65535";
                return error.BadUsage;
            }
            s = .{ .ref = r };
        } else if (std.mem.startsWith(u8, a, "--td=")) {
            const t = std.fmt.parseUnsigned(u8, a["--td=".len..], 10) catch 0;
            if (!census3d(t)) {
                why.* = "--td takes 24 or 84, and under --schema=vwx-census/1 also 25, 34, 38, 40, 95, 111 or 113";
                return error.BadUsage;
            }
            s = .{ .td = t };
        } else if (std.mem.startsWith(u8, a, "--limit=")) {
            const l = std.fmt.parseUnsigned(usize, a["--limit=".len..], 10) catch 0;
            if (limit_seen or l == 0 or l > solid_max_limit) {
                why.* = "--limit takes one value from 1 to 100000";
                return error.BadUsage;
            }
            q.limit = l;
            limit_seen = true;
            continue;
        } else {
            why.* = "solid takes --at=, --ref=, --td=, --limit= and --schema=";
            return error.BadUsage;
        }
        if (q.n == max_solid_selectors) {
            why.* = "solid takes at most 64 selectors";
            return error.BadUsage;
        }
        q.sel[q.n] = s;
        q.n += 1;
    }
    if (q.n == 0) {
        why.* = "solid needs at least one --at=, --ref= or --td= selector";
        return error.BadUsage;
    }
    if (!q.census) for (q.sel[0..q.n]) |s| switch (s) {
        .td => |t| if (t != extrude_node and t != csg_tree_node) {
            why.* = "--td takes 24 or 84, and under --schema=vwx-census/1 also 25, 34, 38, 40, 95, 111 or 113";
            return error.BadUsage;
        },
        else => {},
    };
    return q;
}

/// The containment ancestors of node `i`, nearest first.
const SolidChain = struct {
    idx: [max_solid_chain]u32 = undefined,
    n: usize = 0,
    /// `root` when the walk reached a node without a parent. `limit` after
    /// `max_solid_chain` ancestors. `fault` at a parent index outside the tree or at or
    /// after its child, which `parseTree` never writes.
    end: enum { root, limit, fault } = .root,
};

pub fn solidChain(parent: []const u32, i: u32) SolidChain {
    var c = SolidChain{};
    var cur = i;
    while (cur < parent.len) {
        const p = parent[cur];
        if (p == Tree.no_node) return c;
        if (p >= cur) break;
        if (c.n == max_solid_chain) {
            c.end = .limit;
            return c;
        }
        c.idx[c.n] = p;
        c.n += 1;
        cur = p;
    }
    c.end = .fault;
    return c;
}

/// The nearest ancestor that is a layer (31), a symbol definition (16), a plug-in (86) or a
/// wall (68). `unknown` when the chain ends at `limit` or `fault` before one.
const SolidContext = enum { design_layer, sheet_layer, other_layer, symbol_definition, plugin, wall, none, unknown };

pub const SolidHead = struct {
    file_bytes: usize,
    file_sha256: [64]u8,
    decode_complete: bool,
    chain_break: ?usize,
};

pub const SolidOutcome = struct { selected: usize = 0, rows: usize = 0, missing: usize = 0 };

/// The decoder results of the owner rows written, for the summary row.
const SolidSummary = struct {
    by_td: [256]usize = @splat(0),
    by_context: [@typeInfo(SolidContext).@"enum".fields.len]usize = @splat(0),
    prism_ok: usize = 0,
    prism: [@typeInfo(PrismDecline).@"enum".fields.len]usize = @splat(0),
    csg_ok: usize = 0,
    csg: [@typeInfo(CsgDecline).@"enum".fields.len]usize = @splat(0),
    shells: usize = 0,
    not_solid: usize = 0,
};

/// Per node, the count of td15 nodes whose `+142` reference `instanceTarget` resolves to it.
fn solidInstanceRefs(gpa: Allocator, tree: *const Tree, stream: []const u8) ![]u32 {
    const refs = try gpa.alloc(u32, tree.td.len);
    @memset(refs, 0);
    for (tree.td, 0..) |t, j| {
        if (t != 15) continue;
        if (instanceTarget(tree, stream, @intCast(j))) |d| refs[d] +|= 1;
    }
    return refs;
}

/// Write the `vwx-export solid` rows for query `q`: one header row, one `missing` row per
/// `--at` or `--ref` selector that matches no node, one `owner` row per selected node in
/// stream order up to `q.limit`, and one summary row. `vwx-export help` documents the fields.
pub fn solidReport(gpa: Allocator, w: *std.Io.Writer, stream: []const u8, tree: *const Tree, names: ?*const NameTable, q: *const SolidQuery, head: SolidHead) !SolidOutcome {
    var res = SolidOutcome{};
    const n = tree.td.len;
    const inst_refs = try solidInstanceRefs(gpa, tree, stream);
    defer gpa.free(inst_refs);

    var sha: [64]u8 = undefined;
    hexSha(&sha, &.{stream});
    try w.print("{{\"record\":\"header\",\"schema\":\"{s}\",\"version\":\"{s}\",\"file_bytes\":{d},\"file_sha256\":\"{s}\"," ++
        "\"stream_bytes\":{d},\"stream_sha256\":\"{s}\",\"offset_domain\":\"decoded stream\",\"nodes\":{d}," ++
        "\"decode_complete\":{},\"chain_break\":", .{ solid_schema, version, head.file_bytes, head.file_sha256, stream.len, sha, n, head.decode_complete });
    if (head.chain_break) |b| try w.print("{d}", .{b}) else try w.writeAll("null");
    try w.print(",\"limit\":{d},\"unit_scale\":1}}\n", .{q.limit});

    var pick = try solidSelect(gpa, w, stream, tree, q, &res);
    defer pick.deinit(gpa);

    var sum = SolidSummary{};
    var it = pick.iterator(.{});
    while (it.next()) |i| {
        res.selected += 1;
        if (res.rows == q.limit) continue;
        res.rows += 1;
        try solidRow(gpa, w, stream, tree, names, inst_refs, @intCast(i), &sum);
    }

    try w.print("{{\"record\":\"summary\",\"selected\":{d},\"rows\":{d},\"truncated\":{},\"missing\":{d},\"by_td\":{{", .{ res.selected, res.rows, res.selected > res.rows, res.missing });
    var first = true;
    for (sum.by_td, 0..) |c, t| if (c != 0) {
        try w.print("{s}\"{d}\":{d}", .{ if (first) "" else ",", t, c });
        first = false;
    };
    try w.writeAll("},\"by_context\":{");
    inline for (@typeInfo(SolidContext).@"enum".fields, 0..) |f, k| try w.print("{s}\"{s}\":{d}", .{ if (k == 0) "" else ",", f.name, sum.by_context[f.value] });
    try w.print("}},\"prism\":{{\"ok\":{d}", .{sum.prism_ok});
    inline for (@typeInfo(PrismDecline).@"enum".fields) |f| try w.print(",\"{s}\":{d}", .{ f.name, sum.prism[f.value] });
    try w.print("}},\"csg\":{{\"ok\":{d}", .{sum.csg_ok});
    inline for (@typeInfo(CsgDecline).@"enum".fields) |f| try w.print(",\"{s}\":{d}", .{ f.name, sum.csg[f.value] });
    try w.print("}},\"shells\":{d},\"not_solid\":{d}}}\n", .{ sum.shells, sum.not_solid });
    return res;
}

/// The nodes that the selectors of `q` match, as a set of tree indices. Writes one `missing`
/// row per `--at` or `--ref` selector that matches no node and counts it in `res.missing`.
pub fn solidSelect(gpa: Allocator, w: *std.Io.Writer, stream: []const u8, tree: *const Tree, q: *const SolidQuery, res: *SolidOutcome) !std.DynamicBitSetUnmanaged {
    const n = tree.td.len;
    var pick = try std.DynamicBitSetUnmanaged.initEmpty(gpa, n);
    errdefer pick.deinit(gpa);
    for (q.sel[0..q.n]) |s| switch (s) {
        .at => |o| if (tree.by_off.get(o)) |i| pick.set(i) else {
            res.missing += 1;
            try w.print("{{\"record\":\"missing\",\"selector\":\"at\",\"value\":{d},\"reason\":\"no node starts at this offset\",\"containing\":", .{o});
            // The node whose bytes hold `o`: the last start at or before it.
            var lo: usize = 0;
            var hi: usize = n;
            while (lo < hi) {
                const mid = lo + (hi - lo) / 2;
                if (tree.off[mid] <= o) lo = mid + 1 else hi = mid;
            }
            const c = if (lo > 0) lo - 1 else n;
            if (c < n and o - tree.off[c] < std.mem.readInt(u32, stream[tree.off[c]..][0..4], .little)) {
                try w.print("{{\"index\":{d},\"offset\":{d},\"td\":{d}}}}}\n", .{ c, tree.off[c], tree.td[c] });
            } else try w.writeAll("null}\n");
        },
        .ref => |r| {
            var hit = false;
            for (tree.off, 0..) |o, i| {
                if (o + 0x1c > stream.len or std.mem.readInt(u16, stream[o + 0x1a ..][0..2], .little) != r) continue;
                pick.set(i);
                hit = true;
            }
            if (!hit) {
                res.missing += 1;
                try w.print("{{\"record\":\"missing\",\"selector\":\"ref\",\"value\":{d},\"reason\":\"no node holds this reference at +0x1a\",\"containing\":null}}\n", .{r});
            }
        },
        .td => |t| for (tree.td, 0..) |x, i| if (x == t) pick.set(i),
    };
    return pick;
}

/// One `owner` row for node `i`.
fn solidRow(gpa: Allocator, w: *std.Io.Writer, stream: []const u8, tree: *const Tree, names: ?*const NameTable, inst_refs: []const u32, i: u32, sum: *SolidSummary) !void {
    const off = tree.off[i];
    const td = tree.td[i];
    const size = std.mem.readInt(u32, stream[off..][0..4], .little);
    sum.by_td[td] += 1;
    try w.print("{{\"record\":\"owner\",\"index\":{d},\"offset\":{d},\"td\":{d},\"size\":{d},\"ref\":", .{ i, off, td, size });
    const ref: u16 = if (off + 0x1c <= stream.len) std.mem.readInt(u16, stream[off + 0x1a ..][0..2], .little) else 0;
    if (ref != 0) try w.print("{d}", .{ref}) else try w.writeAll("null");
    try w.writeAll(",\"owner_addr\":");
    if (off + 0x2e <= stream.len) {
        try w.print("\"0x{x}\"", .{std.mem.readInt(u64, stream[off + 0x26 ..][0..8], .little)});
    } else try w.writeAll("null");

    const chain = solidChain(tree.parent, i);
    try w.writeAll(",\"parent_td\":");
    if (chain.n > 0) try w.print("{d}", .{tree.td[chain.idx[0]]}) else try w.writeAll("null");
    try w.writeAll(",\"chain\":[");
    for (chain.idx[0..chain.n], 0..) |p, k| {
        try w.print("{s}{{\"index\":{d},\"offset\":{d},\"td\":{d}}}", .{ if (k == 0) "" else ",", p, tree.off[p], tree.td[p] });
    }
    try w.print("],\"chain_end\":\"{s}\"", .{@tagName(chain.end)});

    var context: SolidContext = if (chain.end == .root) .none else .unknown;
    var context_at: ?u32 = null;
    var layer: ?u32 = null;
    var def: ?u32 = null;
    for (chain.idx[0..chain.n]) |p| {
        const t = tree.td[p];
        if (t == 31 and layer == null) layer = p;
        if (t == 16 and def == null) def = p;
        if (context_at == null) switch (t) {
            31 => {
                context_at = p;
                const po = tree.off[p];
                const ln = findLayerName(stream, po, std.mem.readInt(u32, stream[po..][0..4], .little));
                context = if (ln) |l| switch (l.kind()) {
                    .design => .design_layer,
                    .sheet => .sheet_layer,
                    .other => .other_layer,
                } else .other_layer;
            },
            16 => {
                context_at = p;
                context = .symbol_definition;
            },
            parametric_node => {
                context_at = p;
                context = .plugin;
            },
            68 => {
                context_at = p;
                context = .wall;
            },
            else => {},
        };
    }
    sum.by_context[@intFromEnum(context)] += 1;
    try w.print(",\"context\":\"{s}\",\"context_offset\":", .{@tagName(context)});
    if (context_at) |p| try w.print("{d}", .{tree.off[p]}) else try w.writeAll("null");

    try w.writeAll(",\"layer\":");
    if (layer) |p| {
        const po = tree.off[p];
        try w.print("{{\"offset\":{d},\"name\":", .{po});
        if (findLayerName(stream, po, std.mem.readInt(u32, stream[po..][0..4], .little))) |ln| {
            var buf: [256]u8 = undefined;
            try writeJsonStr(w, ln.utf8(&buf));
            try w.print(",\"kind_byte\":{d},\"kind\":\"{s}\"", .{ ln.kind_byte, @tagName(ln.kind()) });
        } else try w.writeAll("null,\"kind_byte\":null,\"kind\":null");
        try w.print(",\"nested\":{}}}", .{layerNested(tree, po)});
    } else try w.writeAll("null");

    try w.writeAll(",\"definition\":");
    if (def) |p| {
        const po = tree.off[p];
        const dref: u16 = if (po + 0x1c <= stream.len) std.mem.readInt(u16, stream[po + 0x1a ..][0..2], .little) else 0;
        try w.print("{{\"offset\":{d},\"ref\":{d},\"name\":", .{ po, dref });
        if (if (names) |nt| nt.get(dref) else null) |nm| try writeJsonStr(w, nm) else try w.writeAll("null");
        try w.print(",\"instance_refs\":{d}}}", .{inst_refs[p]});
    } else try w.writeAll("null");
    try w.print(",\"under_wall\":{},\"group_chain\":{}", .{ underWall(tree, off), groupChain(tree, off) });

    // Lattices and composite results among the direct children.
    var lat_n: usize = 0;
    var comp_n: usize = 0;
    try w.writeAll(",\"lattices\":{\"items\":[");
    var children = tree.children(i);
    while (children.next_()) |ci| {
        if (tree.td[ci] == composite_node) comp_n += 1;
        if (tree.td[ci] != lattice_node) continue;
        lat_n += 1;
        if (lat_n > max_solid_list) continue;
        const lo = tree.off[ci];
        try w.print("{s}{{\"offset\":{d},\"size\":{d}", .{ if (lat_n == 1) "" else ",", lo, std.mem.readInt(u32, stream[lo..][0..4], .little) });
        if (lo + 114 <= stream.len) {
            try w.print(",\"cols\":{d},\"rows\":{d},\"points\":{d}}}", .{
                std.mem.readInt(u16, stream[lo + 108 ..][0..2], .little),
                std.mem.readInt(u16, stream[lo + 110 ..][0..2], .little),
                std.mem.readInt(u16, stream[lo + 112 ..][0..2], .little),
            });
        } else try w.writeAll(",\"cols\":null,\"rows\":null,\"points\":null}");
    }
    try w.print("],\"count\":{d}}},\"composites\":{d},\"csg_result\":", .{ lat_n, comp_n });
    if (csgResult(tree, off)) |ro| {
        try w.print("{{\"offset\":{d},\"size\":{d},\"directory\":", .{ ro, std.mem.readInt(u32, stream[ro..][0..4], .little) });
        if (csgDirectory(stream, ro)) |d| {
            try w.writeAll("\"ok\",\"sections\":[");
            var listed: usize = 0;
            for (d.at, 0..) |a, id| if (a) |x| {
                try w.print("{s}{{\"id\":{d},\"offset\":{d},\"end\":{d}}}", .{ if (listed == 0) "" else ",", id, x, d.next(x) });
                listed += 1;
            };
            try w.print("],\"ids_above_19\":{d},\"trailer\":{d}}}", .{ d.n - listed, d.trailer });
        } else |e| try w.print("\"{s}\",\"sections\":null,\"ids_above_19\":null,\"trailer\":null}}", .{@errorName(e)});
    } else try w.writeAll("null");

    // The production decoders, in the document unit (`k` = 1).
    switch (td) {
        extrude_node => {
            var why: PrismDecline = undefined;
            if (try readPrism(gpa, stream, tree, off, 1, &why)) |pr| {
                defer gpa.free(pr.v);
                var fs = try prismFaces(gpa, pr);
                defer fs.deinit(gpa);
                sum.prism_ok += 1;
                sum.shells += 1;
                try w.print(",\"decoder\":\"prism\",\"result\":\"ok\",\"reason\":null,\"shells\":1,\"vertices\":{d},\"holes\":0,\"volume\":{d:.6},\"wire\":null", .{ pr.v.len, fs.volume });
            } else if (if (why == .several_lattices) try readMultiPrism(gpa, stream, tree, off, 1, &why) else null) |shells| {
                defer freeCsg(gpa, shells);
                var nv: usize = 0;
                var holes: usize = 0;
                var vol: f64 = 0;
                for (shells) |sh| {
                    nv += sh.v.len;
                    holes += sh.fs.loops(0)[1] - sh.fs.loops(0)[0] - 1;
                    vol += sh.fs.volume;
                }
                sum.prism_ok += 1;
                sum.shells += shells.len;
                try w.print(",\"decoder\":\"prism\",\"result\":\"ok\",\"reason\":null,\"shells\":{d},\"vertices\":{d},\"holes\":{d},\"volume\":{d:.6},\"wire\":null", .{ shells.len, nv, holes, vol });
            } else {
                sum.prism[@intFromEnum(why)] += 1;
                try w.print(",\"decoder\":\"prism\",\"result\":\"declined\",\"reason\":\"{s}\",\"shells\":0,\"vertices\":0,\"holes\":0,\"volume\":null,\"wire\":null", .{@tagName(why)});
            }
            try solidXt(gpa, w, stream, tree, off);
            try w.writeAll("}\n");
        },
        csg_tree_node => {
            var why: CsgDecline = undefined;
            if (try readCsg(gpa, stream, tree, off, 1, &why)) |shells| {
                defer freeCsg(gpa, shells);
                var nv: usize = 0;
                var vol: f64 = 0;
                for (shells) |s| {
                    nv += s.v.len;
                    vol += s.fs.volume;
                }
                sum.csg_ok += 1;
                sum.shells += shells.len;
                try w.print(",\"decoder\":\"csg\",\"result\":\"ok\",\"reason\":null,\"shells\":{d},\"vertices\":{d},\"volume_mm3\":{d:.3}", .{ shells.len, nv, vol });
            } else {
                sum.csg[@intFromEnum(why)] += 1;
                try w.print(",\"decoder\":\"csg\",\"result\":\"declined\",\"reason\":\"{s}\",\"shells\":0,\"vertices\":0,\"volume_mm3\":null", .{@tagName(why)});
            }
            try solidXtClasses(gpa, w, stream, tree, off);
            var wd: WireDecline = undefined;
            if (try readCsgWire(gpa, stream, tree, off, 1, &wd)) |wire_| {
                var wire = wire_;
                defer wire.deinit(gpa);
                try w.print(",\"wire\":{{\"result\":\"ok\",\"reason\":null,\"points\":{d},\"edges\":{d},\"lines\":{d}}}}}\n", .{ wire.pts.len, wire.edges, wire.lines.len });
            } else {
                try w.print(",\"wire\":{{\"result\":\"declined\",\"reason\":\"{s}\",\"points\":0,\"edges\":0,\"lines\":0}}}}\n", .{@tagName(wd)});
            }
        },
        else => {
            sum.not_solid += 1;
            try w.writeAll(",\"decoder\":null,\"result\":\"not_solid\",\"reason\":null,\"shells\":0,\"vertices\":0,\"wire\":null}\n");
        },
    }
}

/// The `xt` field of an extrusion row: `readCsg` on the Parasolid body the extrusion caches
/// in its first td114 child. `faces` counts XT faces and `loops` their loops, so a cap face
/// with holes has more loops than faces. `null` when the extrusion has no td114 child.
fn solidXt(gpa: Allocator, w: *std.Io.Writer, stream: []const u8, tree: *const Tree, off: usize) !void {
    try w.writeAll(",\"xt\":");
    if (csgResult(tree, off) == null) return w.writeAll("null");
    var why: CsgDecline = undefined;
    const shells = try readCsg(gpa, stream, tree, off, 1, &why) orelse
        return w.print("{{\"result\":\"declined\",\"reason\":\"{s}\",\"shells\":0,\"faces\":0,\"loops\":0,\"vertices\":0,\"volume\":0}}", .{@tagName(why)});
    defer freeCsg(gpa, shells);
    var nf: usize = 0;
    var nl: usize = 0;
    var nv: usize = 0;
    var vol: f64 = 0;
    for (shells) |s| {
        nf += s.fs.count();
        nl += s.fs.start.len - 1;
        nv += s.v.len;
        vol += s.fs.volume;
    }
    try w.print("{{\"result\":\"ok\",\"reason\":null,\"shells\":{d},\"faces\":{d},\"loops\":{d},\"vertices\":{d},\"volume\":{d:.6}}}", .{ shells.len, nf, nl, nv, vol });
}

/// The `xt_classes` field of a CSG row: the XT node type of each face surface and of each
/// edge curve in the cached result, with counts. A TRIMMED_CURVE counts as its basis curve.
/// `0` counts an edge without a curve, which is a tolerant edge. `null` when the result has
/// no readable XT stream.
fn solidXtClasses(gpa: Allocator, w: *std.Io.Writer, stream: []const u8, tree: *const Tree, off: usize) !void {
    try w.writeAll(",\"xt_classes\":");
    const ro = csgResult(tree, off) orelse return w.writeAll("null");
    const dir = csgDirectory(stream, ro) catch return w.writeAll("null");
    const xt0 = dir.at[19] orelse return w.writeAll("null");
    var arena_state = std.heap.ArenaAllocator.init(gpa);
    defer arena_state.deinit();
    const x = Xt.parse(arena_state.allocator(), stream[xt0..dir.node_end]) catch |e| switch (e) {
        error.OutOfMemory => return e,
        else => return w.writeAll("null"),
    };
    var faces: [Xt.max_type]u32 = @splat(0);
    var edges: [Xt.max_type]u32 = @splat(0);
    for (x.order.items) |ni| {
        const n = x.nodes.get(ni).?;
        if (n.t == xt_t.face) {
            const sn = x.nodes.get(x.ptrField(n, xt_f.face_surface) catch continue) orelse continue;
            faces[sn.t] += 1;
        } else if (n.t == xt_t.edge) {
            var c = x.nodes.get(x.ptrField(n, xt_f.edge_curve) catch continue);
            if (c != null and c.?.t == xt_t.trimmed_curve) c = x.nodes.get(x.ptrField(c.?, xt_f.trimmed_basis) catch continue);
            edges[if (c) |cn| cn.t else 0] += 1;
        }
    }
    for ([_][]const u8{ "{\"faces\":{", "},\"edges\":{" }, [_]*const [Xt.max_type]u32{ &faces, &edges }) |open, counts| {
        try w.writeAll(open);
        var first = true;
        for (counts, 0..) |c, t| if (c != 0) {
            try w.print("{s}\"{d}\":{d}", .{ if (first) "" else ",", t, c });
            first = false;
        };
    }
    try w.writeAll("}}");
}

test "parseSolidQuery: selectors and a limit are taken, and a missing, malformed or extra argument is refused" {
    var why: []const u8 = "";
    const q = try parseSolidQuery(&.{ "--at=0x1f", "--at=31", "--ref=65535", "--td=24", "--td=84", "--limit=7" }, &why);
    try std.testing.expectEqual(@as(usize, 5), q.n);
    try std.testing.expectEqual(SolidSelector{ .at = 31 }, q.sel[0]);
    try std.testing.expectEqual(SolidSelector{ .at = 31 }, q.sel[1]);
    try std.testing.expectEqual(SolidSelector{ .ref = 65535 }, q.sel[2]);
    try std.testing.expectEqual(SolidSelector{ .td = 84 }, q.sel[4]);
    try std.testing.expectEqual(@as(usize, 7), q.limit);
    try std.testing.expectEqual(@as(usize, solid_max_limit), (try parseSolidQuery(&.{"--td=24"}, &why)).limit);
    const bad = [_][]const []const u8{
        &.{},
        &.{"--limit=5"},
        &.{"--at="},
        &.{"--at=-1"},
        &.{"--at=0x"},
        &.{"--at=12abc"},
        &.{"--ref=0"},
        &.{"--ref=65536"},
        &.{"--ref=x"},
        &.{"--td=34"},
        &.{"--td=0"},
        &.{ "--td=24", "--limit=0" },
        &.{ "--td=24", "--limit=100001" },
        &.{ "--td=24", "--limit=1", "--limit=2" },
        &.{ "--td=24", "--all" },
        &.{"24"},
    };
    for (bad, 0..) |argv, i| {
        why = "";
        std.testing.expectError(error.BadUsage, parseSolidQuery(argv, &why)) catch |err| {
            std.debug.print("case {d}\n", .{i});
            return err;
        };
        try std.testing.expect(why.len != 0);
    }
    var many: [max_solid_selectors + 1][]const u8 = undefined;
    for (&many) |*x| x.* = "--td=24";
    try std.testing.expectError(error.BadUsage, parseSolidQuery(&many, &why));
    _ = try parseSolidQuery(many[0..max_solid_selectors], &why);
}

test "parseSolidQuery: --schema=vwx-census/1 takes every census3d type, and --schema takes one known value once" {
    var why: []const u8 = "";
    const q = try parseSolidQuery(&.{ "--td=34", "--schema=vwx-census/1", "--td=113" }, &why);
    try std.testing.expect(q.census);
    try std.testing.expectEqual(@as(usize, 2), q.n);
    try std.testing.expectEqual(SolidSelector{ .td = 34 }, q.sel[0]);
    const s = try parseSolidQuery(&.{ "--schema=vwx-solid/1", "--td=84" }, &why);
    try std.testing.expect(!s.census);
    const bad = [_][]const []const u8{
        &.{ "--schema=vwx-solid/1", "--td=34" },
        &.{ "--schema=vwx-census/2", "--td=24" },
        &.{ "--schema=", "--td=24" },
        &.{ "--schema=vwx-census/1", "--schema=vwx-census/1", "--td=24" },
        &.{ "--schema=vwx-solid/1", "--schema=vwx-census/1", "--td=24" },
        &.{ "--schema=vwx-census/1", "--td=42" },
        &.{"--schema=vwx-census/1"},
    };
    for (bad, 0..) |argv, i| {
        why = "";
        std.testing.expectError(error.BadUsage, parseSolidQuery(argv, &why)) catch |err| {
            std.debug.print("case {d}\n", .{i});
            return err;
        };
        try std.testing.expect(why.len != 0);
    }
}
