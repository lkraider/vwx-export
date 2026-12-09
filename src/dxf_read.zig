// SPDX-License-Identifier: Apache-2.0
//! Reading a DXF: the audit, diff and digest commands. It reaches main.zig's names through the aliases below.

const std = @import("std");
const main = @import("main.zig");
const Allocator = main.Allocator;
const ArrayList = main.ArrayList;
const AttribStats = main.AttribStats;
const BlockDef = main.BlockDef;
const CensusCause = main.CensusCause;
const CensusRefs = main.CensusRefs;
const Complete = main.Complete;
const CsgDecline = main.CsgDecline;
const CsgDir = main.CsgDir;
const CsgShell = main.CsgShell;
const DefWalk = main.DefWalk;
const Dir = main.Dir;
const DxfLayer = main.DxfLayer;
const Edge = main.Edge;
const ExtRec = main.ExtRec;
const Formats = main.Formats;
const HandleGen = main.HandleGen;
const Header = main.Header;
const Io = main.Io;
const LayerRule = main.LayerRule;
const Out = main.Out;
const Placement = main.Placement;
const PlanMode = main.PlanMode;
const PlanStats = main.PlanStats;
const PluginProbe = main.PluginProbe;
const PointOptions = main.PointOptions;
const PrismDecline = main.PrismDecline;
const Pt = main.Pt;
const RecordFormat = main.RecordFormat;
const SabBody = main.SabBody;
const SabSurface = main.SabSurface;
const SolidHead = main.SolidHead;
const SolidOutcome = main.SolidOutcome;
const SolidRecord = main.SolidRecord;
const Tree = main.Tree;
const Xt = main.Xt;
const XtSabBodies = main.XtSabBodies;
const XtSabRead = main.XtSabRead;
const add3 = main.add3;
const addrOf = main.addrOf;
const assignPlanModes = main.assignPlanModes;
const boundary_rep_node = main.boundary_rep_node;
const bsa = main.bsa;
const censusReport = main.censusReport;
const census_causes = main.census_causes;
const circle_chords = main.circle_chords;
const class_visibility = main.class_visibility;
const cmdDxf = main.cmdDxf;
const composite_node = main.composite_node;
const coord = main.coord;
const cross3 = main.cross3;
const csgCurved = main.csgCurved;
const csg_tree_node = main.csg_tree_node;
const dist3 = main.dist3;
const dot3 = main.dot3;
const emitContainerDefinition = main.emitContainerDefinition;
const emitDefinition = main.emitDefinition;
const emitPluginDefinition = main.emitPluginDefinition;
const eprint = main.eprint;
const export_report = main.export_report;
const extrude_node = main.extrude_node;
const fillPattern = main.fillPattern;
const findColourTable = main.findColourTable;
const freeCsg = main.freeCsg;
const hatch_def_node = main.hatch_def_node;
const headerExtents = main.headerExtents;
const insertCycle = main.insertCycle;
const lattice_node = main.lattice_node;
const layerZAt = main.layerZAt;
const layer_hidden_at = main.layer_hidden_at;
const layer_kind_before_name = main.layer_kind_before_name;
const layer_name_offsets = main.layer_name_offsets;
const len3 = main.len3;
const mask_fill = main.mask_fill;
const max_multi_lattices = main.max_multi_lattices;
const mesh = main.mesh;
const mesh_document_entries = main.mesh_document_entries;
const min_node_size = main.min_node_size;
const model_world = main.model_world;
const nameGroups = main.nameGroups;
const nurbs_nodes = main.nurbs_nodes;
const parametric_node = main.parametric_node;
const parseSolidQuery = main.parseSolidQuery;
const parseTree = main.parseTree;
const pcurveEnd = main.pcurveEnd;
const readCsg = main.readCsg;
const readMultiPrism = main.readMultiPrism;
const readXtSab = main.readXtSab;
const run = main.run;
const sabMove = main.sabMove;
const sab_fit_tol = main.sab_fit_tol;
const scale3 = main.scale3;
const solidReport = main.solidReport;
const sub3 = main.sub3;
const test_ref908 = main.test_ref908;
const text_ascent_default = main.text_ascent_default;
const text_node = main.text_node;
const treeClassify = main.treeClassify;
const treeDeinit = main.treeDeinit;
const treeEdge = main.treeEdge;
const unit3 = main.unit3;
const unsup_nodes = main.unsup_nodes;
const usage = main.usage;
const worldOccurrences = main.worldOccurrences;
const worldPlacements = main.worldPlacements;
const writeSabBody = main.writeSabBody;

/// When set, `exportDxf` appends the DXF to this list and writes no file. `vwx-export audit` on a
/// .vwx uses it to read the export without a temporary file.
pub var dxf_capture: ?*ArrayList(u8) = null;

/// When set, the complete export appends its `vwx-export/1` rows to this list and writes
/// nothing on stderr.
var report_capture: ?*ArrayList(u8) = null;

pub fn writeReportOut(gpa: Allocator, io: Io, rows: []const u8) !void {
    if (report_capture) |cap| return cap.appendSlice(gpa, rows);
    Io.File.stderr().writeStreamingAll(io, rows) catch {};
}

/// The file as Python's text mode reads it with `errors='replace'`. Each invalid UTF-8
/// sequence becomes U+FFFD, so layer names print, sort and hash as the Python tools see them.
/// `\r\n` and a lone `\r` become `\n`: a reference DXF can have CRLF line ends, and an exact
/// `ENTITIES` line is found only after this.
fn pyDecode(a: Allocator, raw: []const u8) ![]const u8 {
    var d = raw;
    if (std.mem.indexOfScalar(u8, raw, '\r') != null) {
        var nl: ArrayList(u8) = try .initCapacity(a, raw.len);
        var i: usize = 0;
        while (i < raw.len) : (i += 1) {
            if (raw[i] == '\r') {
                nl.appendAssumeCapacity('\n');
                if (i + 1 < raw.len and raw[i + 1] == '\n') i += 1;
            } else nl.appendAssumeCapacity(raw[i]);
        }
        d = nl.items;
    }
    if (std.unicode.utf8ValidateSlice(d)) return d;
    var o: ArrayList(u8) = .empty;
    var i: usize = 0;
    while (i < d.len) {
        const n = std.unicode.utf8ByteSequenceLength(d[i]) catch {
            try o.appendSlice(a, "\u{FFFD}");
            i += 1;
            continue;
        };
        if (i + n <= d.len) {
            if (std.unicode.utf8Decode(d[i .. i + n])) |_| {
                try o.appendSlice(a, d[i .. i + n]);
                i += n;
                continue;
            } else |_| {}
        }
        // The maximal valid prefix of a broken sequence is one replacement character, as in
        // CPython's decoder.
        var k: usize = 1;
        while (k < n and i + k < d.len and d[i + k] & 0xc0 == 0x80) : (k += 1) {
            if (k == 1) {
                const b0 = d[i];
                const b1 = d[i + 1];
                const ok = switch (b0) {
                    0xe0 => b1 >= 0xa0,
                    0xed => b1 < 0xa0,
                    0xf0 => b1 >= 0x90,
                    0xf4 => b1 < 0x90,
                    else => true,
                };
                if (!ok) break;
            }
        }
        try o.appendSlice(a, "\u{FFFD}");
        i += k;
    }
    return o.items;
}

fn splitLines(a: Allocator, text: []const u8) ![][]const u8 {
    var ls: ArrayList([]const u8) = .empty;
    var it = std.mem.splitScalar(u8, text, '\n');
    while (it.next()) |l| try ls.append(a, l);
    return ls.items;
}

const py_ws = " \t\n\r\x0b\x0c\x1c\x1d\x1e\x1f";

fn pyStrip(s: []const u8) []const u8 {
    return std.mem.trim(u8, s, py_ws);
}

fn rstripCr(s: []const u8) []const u8 {
    return std.mem.trimEnd(u8, s, "\r");
}

/// Python's `int()` of a string: surrounding whitespace, an optional sign, decimal digits.
fn pyInt(s0: []const u8) ?i64 {
    const s = pyStrip(s0);
    if (s.len == 0) return null;
    var i: usize = 0;
    var neg = false;
    if (s[0] == '+' or s[0] == '-') {
        neg = s[0] == '-';
        i = 1;
    }
    if (i == s.len) return null;
    var v: i64 = 0;
    while (i < s.len) : (i += 1) {
        const c = s[i];
        if (c == '_' and i > 0 and i + 1 < s.len and std.ascii.isDigit(s[i - 1]) and std.ascii.isDigit(s[i + 1])) continue;
        if (!std.ascii.isDigit(c)) return null;
        v = std.math.mul(i64, v, 10) catch return null;
        v = std.math.add(i64, v, c - '0') catch return null;
    }
    return if (neg) -v else v;
}

fn pyIsDigit(s: []const u8) bool {
    if (s.len == 0) return false;
    for (s) |c| if (!std.ascii.isDigit(c)) return false;
    return true;
}

/// Python's `float()` of a string.
fn pyFloat(s0: []const u8) ?f64 {
    const s = pyStrip(s0);
    if (s.len == 0) return null;
    // Zig accepts hex floats and Python does not.
    if (std.mem.indexOfAny(u8, s, "xXpP") != null) return null;
    return std.fmt.parseFloat(f64, s) catch null;
}

/// `f'{v:.{prec}f}'`. Python rounds the exact binary value half to even. Zig's `{d:.6}`
/// rounds its shortest decimal form, so 5e-7 prints 0.000001 there and 0.000000 here.
fn fmtFixed(buf: []u8, v: f64, prec: u5) []const u8 {
    if (std.math.isNan(v)) return "nan";
    if (std.math.isInf(v)) return if (v < 0) "-inf" else "inf";
    const neg = std.math.signbit(v);
    const bits: u64 = @bitCast(@abs(v));
    const eb: i32 = @intCast((bits >> 52) & 0x7ff);
    var mant: u64 = bits & ((@as(u64, 1) << 52) - 1);
    var e: i32 = -1074;
    if (eb != 0) {
        mant |= @as(u64, 1) << 52;
        e = eb - 1075;
    }
    var p10: u128 = 1;
    for (0..prec) |_| p10 *= 10;
    var q: u128 = 0;
    if (e >= 0) {
        // An integer. Above 2^60 the exact digits come from Zig, which prints integers exactly.
        if (e > 60) return std.fmt.bufPrint(buf, "{d:.6}", .{v}) catch "?";
        q = (@as(u128, mant) << @intCast(e)) * p10;
    } else {
        const sh: u32 = @intCast(-e);
        const n: u128 = @as(u128, mant) * p10;
        if (sh < 127) {
            q = n >> @intCast(sh);
            const r = n & ((@as(u128, 1) << @intCast(sh)) - 1);
            const half = @as(u128, 1) << @intCast(sh - 1);
            if (r > half or (r == half and q & 1 == 1)) q += 1;
        }
    }
    const ip = q / p10;
    const fp = q % p10;
    var w: std.Io.Writer = .fixed(buf);
    if (neg) w.writeAll("-") catch return "?";
    w.print("{d}", .{ip}) catch return "?";
    if (prec > 0) w.print(".{d:0>[1]}", .{ fp, @as(usize, prec) }) catch return "?";
    return w.buffered();
}

fn pyRound(v: f64, prec: u5) f64 {
    var b: [400]u8 = undefined;
    const s = fmtFixed(&b, v, prec);
    return std.fmt.parseFloat(f64, s) catch v;
}

/// `repr(v)`: the shortest digits that read back, fixed notation from 1e-4 to below 1e16.
fn pyReprFloat(w: *std.Io.Writer, v: f64) !void {
    if (std.math.isNan(v)) return w.writeAll("nan");
    if (std.math.isInf(v)) return w.writeAll(if (v < 0) "-inf" else "inf");
    var b: [64]u8 = undefined;
    const s = try std.fmt.bufPrint(&b, "{e}", .{v});
    var i: usize = 0;
    if (s[0] == '-') {
        try w.writeAll("-");
        i = 1;
    }
    const epos = std.mem.indexOfScalar(u8, s, 'e').?;
    var digits: [32]u8 = undefined;
    var nd: usize = 0;
    for (s[i..epos]) |c| if (c != '.') {
        digits[nd] = c;
        nd += 1;
    };
    const ex = try std.fmt.parseInt(i32, s[epos + 1 ..], 10);
    const dp: i32 = ex + 1;
    if (ex < -4 or ex >= 16) {
        try w.writeAll(digits[0..1]);
        if (nd > 1) {
            try w.writeAll(".");
            try w.writeAll(digits[1..nd]);
        }
        try w.print("e{s}{d:0>2}", .{ if (ex < 0) "-" else "+", @abs(ex) });
    } else if (dp <= 0) {
        try w.writeAll("0.");
        for (0..@intCast(-dp)) |_| try w.writeAll("0");
        try w.writeAll(digits[0..nd]);
    } else if (dp >= nd) {
        try w.writeAll(digits[0..nd]);
        for (0..@as(usize, @intCast(dp)) - nd) |_| try w.writeAll("0");
        try w.writeAll(".0");
    } else {
        const k: usize = @intCast(dp);
        try w.writeAll(digits[0..k]);
        try w.writeAll(".");
        try w.writeAll(digits[k..nd]);
    }
}

/// `repr(s)` for a str.
fn pyReprStr(w: *std.Io.Writer, s: []const u8) !void {
    const q: u8 = if (std.mem.indexOfScalar(u8, s, '\'') != null and std.mem.indexOfScalar(u8, s, '"') == null) '"' else '\'';
    try w.writeByte(q);
    var it = std.unicode.Utf8View.initUnchecked(s).iterator();
    while (it.nextCodepointSlice()) |cs| {
        const cp = std.unicode.utf8Decode(cs) catch 0xfffd;
        if (cp == q or cp == '\\') {
            try w.writeByte('\\');
            try w.writeByte(@intCast(cp));
        } else if (cp == '\n') {
            try w.writeAll("\\n");
        } else if (cp == '\r') {
            try w.writeAll("\\r");
        } else if (cp == '\t') {
            try w.writeAll("\\t");
        } else if (cp < 0x20 or (cp >= 0x7f and cp <= 0xa0) or cp == 0xad) {
            try w.print("\\x{x:0>2}", .{cp});
        } else {
            try w.writeAll(cs);
        }
    }
    try w.writeByte(q);
}

fn cpLen(s: []const u8) usize {
    return std.unicode.utf8CountCodepoints(s) catch s.len;
}

/// `f'{s:<n}'`, which pads by code points.
fn padR(w: *std.Io.Writer, s: []const u8, n: usize) !void {
    try w.writeAll(s);
    const l = cpLen(s);
    if (l < n) try w.splatByteAll(' ', n - l);
}

/// `f'{s:>n}'`.
fn padL(w: *std.Io.Writer, s: []const u8, n: usize) !void {
    const l = cpLen(s);
    if (l < n) try w.splatByteAll(' ', n - l);
    try w.writeAll(s);
}

fn padLInt(w: *std.Io.Writer, v: i64, n: usize, plus: bool) !void {
    var b: [32]u8 = undefined;
    const s = if (plus and v >= 0) try std.fmt.bufPrint(&b, "+{d}", .{v}) else try std.fmt.bufPrint(&b, "{d}", .{v});
    try padL(w, s, n);
}

fn fx(buf: []u8, v: f64, prec: u5) []const u8 {
    return fmtFixed(buf, v, prec);
}

fn strLess(_: void, a: []const u8, b: []const u8) bool {
    return std.mem.lessThan(u8, a, b);
}

/// A count per key, in first-seen order.
const Counts = std.StringArrayHashMapUnmanaged(i64);

fn bump(a: Allocator, c: *Counts, k: []const u8, by: i64) !void {
    const g = try c.getOrPut(a, k);
    if (!g.found_existing) g.value_ptr.* = 0;
    g.value_ptr.* += by;
}

fn cntOf(c: *const Counts, k: []const u8) i64 {
    return c.get(k) orelse 0;
}

/// The key under which an entity with no group 8 is counted. Python counts it under None and
/// prints `None`. A line holds no newline, so this key cannot be a layer name.
const vd_none = "\n";

const VdEnt = struct { t: []const u8, layer: []const u8, pts: []const ?f64 };

fn vdLayerName(l: []const u8) []const u8 {
    return if (std.mem.eql(u8, l, vd_none)) "None" else l;
}

/// The `diff` reader: the first ENTITIES section, positionally paired.
fn vdRead(a: Allocator, text: []const u8) ![]VdEnt {
    const lines = try splitLines(a, text);
    var start: ?usize = null;
    for (lines, 0..) |l, i| if (std.mem.eql(u8, l, "ENTITIES")) {
        start = i;
        break;
    };
    const s0 = start orelse return &.{};
    var end: ?usize = null;
    for (lines[s0..], s0..) |l, i| if (std.mem.eql(u8, l, "ENDSEC")) {
        end = i;
        break;
    };
    const e0 = end orelse return &.{};
    const body = lines[s0 + 1 .. e0];
    var out: ArrayList(VdEnt) = .empty;
    var pts: ArrayList(?f64) = .empty;
    var cur_t: ?[]const u8 = null;
    var cur_l: []const u8 = vd_none;
    var k: usize = 0;
    while (k + 1 < body.len) {
        const code = pyStrip(body[k]);
        const value = body[k + 1];
        if (!pyIsDigit(code)) {
            k += 1;
            continue;
        }
        if (std.mem.eql(u8, code, "0")) {
            if (cur_t) |t| try out.append(a, .{ .t = t, .layer = cur_l, .pts = try pts.toOwnedSlice(a) });
            cur_t = pyStrip(value);
            cur_l = vd_none;
        } else if (std.mem.eql(u8, code, "8")) {
            cur_l = pyStrip(value);
        } else if (code.len == 2 and (code[0] == '1' or code[0] == '2' or code[0] == '3') and (code[1] == '0' or code[1] == '1' or code[1] == '2')) {
            try pts.append(a, pyFloat(value));
        }
        k += 2;
    }
    if (cur_t) |t| try out.append(a, .{ .t = t, .layer = cur_l, .pts = try pts.toOwnedSlice(a) });
    return out.items;
}

/// `points()`: the flat list grouped in threes, keeping finite triples.
fn vdPoints(a: Allocator, pts: []const ?f64) ![][3]f64 {
    var o: ArrayList([3]f64) = .empty;
    var i: usize = 0;
    while (i + 2 < pts.len) : (i += 3) {
        const x = pts[i] orelse continue;
        const y = pts[i + 1] orelse continue;
        const z = pts[i + 2] orelse continue;
        if (!std.math.isFinite(x) or !std.math.isFinite(y) or !std.math.isFinite(z)) continue;
        try o.append(a, .{ x, y, z });
    }
    return o.items;
}

const Deficit = struct { fam: []const u8, cap: i64, line: []const u8 };

/// `load_deficit_baseline()`: `<FAMILY>(<max missing>): ...` per line. An absent file
/// allows no shortfall.
pub fn loadDeficits(a: Allocator, io: Io, path: ?[]const u8) ![]Deficit {
    var out: ArrayList(Deficit) = .empty;
    const p = path orelse return out.items;
    const d = Dir.cwd().readFileAlloc(io, p, a, .unlimited) catch return out.items;
    const text = try pyDecode(a, d);
    var it = std.mem.splitScalar(u8, text, '\n');
    while (it.next()) |raw| {
        const line = std.mem.trim(u8, raw, py_ws);
        if (line.len == 0 or line[0] == '#') continue;
        var i: usize = 0;
        while (i < line.len and (std.ascii.isAlphanumeric(line[i]) or line[i] == '_')) i += 1;
        if (i == 0) continue;
        const fam = line[0..i];
        while (i < line.len and std.ascii.isWhitespace(line[i])) i += 1;
        if (i >= line.len or line[i] != '(') continue;
        i += 1;
        while (i < line.len and std.ascii.isWhitespace(line[i])) i += 1;
        const ds = i;
        while (i < line.len and std.ascii.isDigit(line[i])) i += 1;
        if (i == ds) continue;
        const cap = std.fmt.parseInt(i64, line[ds..i], 10) catch continue;
        while (i < line.len and std.ascii.isWhitespace(line[i])) i += 1;
        if (i >= line.len or line[i] != ')') continue;
        i += 1;
        while (i < line.len and std.ascii.isWhitespace(line[i])) i += 1;
        if (i >= line.len or line[i] != ':') continue;
        const up = try std.ascii.allocUpperString(a, fam);
        // A later line for the same family replaces the earlier one, as in the dict.
        for (out.items) |*e| {
            if (std.mem.eql(u8, e.fam, up)) {
                e.* = .{ .fam = up, .cap = cap, .line = line };
                break;
            }
        } else try out.append(a, .{ .fam = up, .cap = cap, .line = line });
    }
    return out.items;
}

/// Keys of the union of two counters, by total descending. Ties go by name, so the order does
/// not depend on a hash seed.
fn unionByTotal(a: Allocator, x: *const Counts, y: *const Counts) ![][]const u8 {
    var ks: ArrayList([]const u8) = .empty;
    for (x.keys()) |k| try ks.append(a, k);
    for (y.keys()) |k| if (!x.contains(k)) try ks.append(a, k);
    const Ctx = struct {
        x: *const Counts,
        y: *const Counts,
        pub fn less(c: @This(), p: []const u8, q: []const u8) bool {
            const tp = cntOf(c.x, p) + cntOf(c.y, p);
            const tq = cntOf(c.x, q) + cntOf(c.y, q);
            if (tp != tq) return tp > tq;
            return std.mem.lessThan(u8, vdLayerName(p), vdLayerName(q));
        }
    };
    std.mem.sort([]const u8, ks.items, Ctx{ .x = x, .y = y }, Ctx.less);
    return ks.items;
}

const Fam = struct { t: []const u8, o: i64, r: i64 };

const DiffResult = struct { status: u8, verdict: []const u8 };

/// `vwx-export diff`. Returns its exit status.
fn runVisibleDiff(a: Allocator, io: Io, w: *std.Io.Writer, ours_path: []const u8, ours_text: []const u8, ref_path: ?[]const u8, ref_text: ?[]const u8, check: bool, deficit_path: ?[]const u8) !u8 {
    const ours = try vdRead(a, ours_text);
    const ref: ?[]VdEnt = if (ref_text) |t| try vdRead(a, t) else null;
    try w.print("ours {s}: {d} entities\n", .{ ours_path, ours.len });
    if (ref) |r| try w.print("ref  {s}: {d} entities\n", .{ ref_path.?, r.len });

    var spurious: ArrayList([]const u8) = .empty;
    var surplus: ArrayList(Fam) = .empty;
    var missing: ArrayList(Fam) = .empty;
    var badlayers: ArrayList([]const u8) = .empty;

    var ot: Counts = .empty;
    var rt: Counts = .empty;
    for (ours) |e| try bump(a, &ot, e.t, 1);
    if (ref) |r| for (r) |e| try bump(a, &rt, e.t, 1);
    try w.writeAll("\nby type (ours, ref, delta) - only families either side has\n");
    for (try unionByTotal(a, &ot, &rt)) |t| {
        const o = cntOf(&ot, t);
        const r = cntOf(&rt, t);
        var mb: [96]u8 = undefined;
        var mark: []const u8 = "";
        if (ref != null) {
            if (o != 0 and r == 0) {
                mark = "  <- SPURIOUS: we write this family and the reference has none";
                try spurious.append(a, t);
            } else if (r != 0 and o == 0) {
                mark = "  <- MISSING: the reference draws this and we draw nothing";
                try missing.append(a, .{ .t = t, .o = o, .r = r });
            } else if (r > o) {
                mark = try std.fmt.bufPrint(&mb, "  <- {d} fewer than the reference", .{r - o});
                try missing.append(a, .{ .t = t, .o = o, .r = r });
            } else if (r != 0 and o > r) {
                mark = try std.fmt.bufPrint(&mb, "  <- {d} more than the reference", .{o - r});
                try surplus.append(a, .{ .t = t, .o = o, .r = r });
            }
        }
        try w.writeAll("  ");
        try padR(w, t, 14);
        try w.writeAll(" ");
        try padLInt(w, o, 6, false);
        try w.writeAll(" ");
        try padLInt(w, r, 6, false);
        try w.writeAll(" ");
        try padLInt(w, o - r, 7, true);
        try w.print("{s}\n", .{mark});
    }

    var ol: Counts = .empty;
    var rl: Counts = .empty;
    for (ours) |e| try bump(a, &ol, e.layer, 1);
    if (ref) |r| for (r) |e| try bump(a, &rl, e.layer, 1);
    try w.writeAll("\nby layer (ours, ref, delta) - a layer differs visibly, because layers carry colour\n");
    for (try unionByTotal(a, &ol, &rl)) |l| {
        const o = cntOf(&ol, l);
        const r = cntOf(&rl, l);
        var mb: [64]u8 = undefined;
        var mark: []const u8 = "";
        if (ref != null) {
            if (o != 0 and r == 0) {
                mark = "  <- layer not in the reference";
                try badlayers.append(a, l);
            } else if (r != 0 and o == 0) {
                mark = "  <- reference layer we never write";
            } else if (o != r) {
                mark = try std.fmt.bufPrint(&mb, "  <- {s}{d}", .{ if (o - r >= 0) "+" else "", o - r });
            }
        }
        try w.writeAll("  ");
        try padR(w, vdLayerName(l), 24);
        try w.writeAll(" ");
        try padLInt(w, o, 6, false);
        try w.writeAll(" ");
        try padLInt(w, r, 6, false);
        try w.print("{s}\n", .{mark});
    }

    // --- artifacts
    var pts_of = try a.alloc([][3]f64, ours.len);
    var have = false;
    var x0: f64 = 0;
    var y0: f64 = 0;
    var x1: f64 = 0;
    var y1: f64 = 0;
    for (ours, 0..) |e, i| {
        pts_of[i] = try vdPoints(a, e.pts);
        for (pts_of[i]) |p| {
            if (!have) {
                x0 = p[0];
                x1 = p[0];
                y0 = p[1];
                y1 = p[1];
                have = true;
            }
            x0 = @min(x0, p[0]);
            x1 = @max(x1, p[0]);
            y0 = @min(y0, p[1]);
            y1 = @max(y1, p[1]);
        }
    }
    try w.writeAll("\nartifacts (what will be seen that should not be)\n");
    if (!have) {
        try w.writeAll("  no coordinates at all in ENTITIES\n");
        return 0;
    }
    var b1: [400]u8 = undefined;
    var b2: [400]u8 = undefined;
    var b3: [400]u8 = undefined;
    var b4: [400]u8 = undefined;
    const wd = x1 - x0;
    const ht = y1 - y0;
    const diag = std.math.hypot(wd, ht);
    try w.print("  drawing extent {s} x {s} (diagonal {s})\n", .{ fx(&b1, wd, 1), fx(&b2, ht, 1), fx(&b3, diag, 1) });

    const pad = 0.05 * diag;
    var nstray: usize = 0;
    var lines_stray: ArrayList(u8) = .empty;
    for (ours, 0..) |e, i| {
        const ps = pts_of[i];
        if (ps.len == 0) continue;
        var ex0 = ps[0][0];
        var ey0 = ps[0][1];
        var ex1 = ps[0][0];
        var ey1 = ps[0][1];
        for (ps) |p| {
            ex0 = @min(ex0, p[0]);
            ey0 = @min(ey0, p[1]);
            ex1 = @max(ex1, p[0]);
            ey1 = @max(ey1, p[1]);
        }
        if (ex0 < x0 - pad or ey0 < y0 - pad or ex1 > x1 + pad or ey1 > y1 + pad) {
            nstray += 1;
            if (nstray <= 15) {
                var lw: std.Io.Writer.Allocating = .init(a);
                const ww = &lw.writer;
                try ww.writeAll("    ");
                try padR(ww, e.t, 12);
                try ww.writeAll(" layer ");
                try padR(ww, vdLayerName(e.layer), 20);
                try ww.print(" bbox {s},{s} .. {s},{s}\n", .{ fx(&b1, ex0, 1), fx(&b2, ey0, 1), fx(&b3, ex1, 1), fx(&b4, ey1, 1) });
                try lines_stray.appendSlice(a, lw.written());
            }
        }
    }
    try w.print("  entities outside the extent (+5% pad): {d}\n", .{nstray});
    try w.writeAll(lines_stray.items);

    var ndeg: usize = 0;
    var lines_deg: ArrayList(u8) = .empty;
    for (ours, 0..) |e, i| {
        const ps = pts_of[i];
        if (ps.len < 2) continue;
        var span: f64 = 0;
        for (0..3) |c| {
            var lo = ps[0][c];
            var hi = ps[0][c];
            for (ps) |p| {
                lo = @min(lo, p[c]);
                hi = @max(hi, p[c]);
            }
            span = @max(span, hi - lo);
        }
        if (span == 0) {
            ndeg += 1;
            if (ndeg <= 10) {
                var lw: std.Io.Writer.Allocating = .init(a);
                const ww = &lw.writer;
                try ww.writeAll("    ");
                try padR(ww, e.t, 12);
                try ww.writeAll(" layer ");
                try padR(ww, vdLayerName(e.layer), 20);
                try ww.print(" at {s},{s}\n", .{ fx(&b1, ps[0][0], 1), fx(&b2, ps[0][1], 1) });
                try lines_deg.appendSlice(a, lw.written());
            }
        }
    }
    try w.print("  degenerate (all vertices identical): {d}\n", .{ndeg});
    try w.writeAll(lines_deg.items);

    // round(x, 6) gives the same double as Python's, so equal keys here are equal keys there.
    var sig: Counts = .empty;
    for (ours, 0..) |e, i| {
        for (pts_of[i]) |p| {
            const k = try std.fmt.allocPrint(a, "{s}\x00{s}\x00{x}\x00{x}", .{ e.t, e.layer, @as(u64, @bitCast(pyRound(p[0], 6) + 0.0)), @as(u64, @bitCast(pyRound(p[1], 6) + 0.0)) });
            try bump(a, &sig, k, 1);
        }
    }
    var dup: i64 = 0;
    for (sig.values()) |v| if (v > 1) {
        dup += v - 1;
    };
    try w.print("  coincident vertices shared by several entities: {d}\n", .{dup});

    if (!check) return 0;
    if (ref == null) {
        try w.writeAll("\nverdict: --check needs a reference DXF to compare against\n");
        return 2;
    }
    var problems: ArrayList([]const u8) = .empty;
    if (spurious.items.len > 0) {
        const j = try std.mem.join(a, ", ", spurious.items);
        try problems.append(a, try std.fmt.allocPrint(a, "spurious family(ies), which the reference never draws: {s}", .{j}));
    }
    const ByExcess = struct {
        pub fn less(_: void, p: Fam, q: Fam) bool {
            return p.o - p.r > q.o - q.r;
        }
    };
    std.mem.sort(Fam, surplus.items, {}, ByExcess.less);
    for (surplus.items) |f| try problems.append(a, try std.fmt.allocPrint(a, "{s}: {d} entities where the reference has {d} (+{d})", .{ f.t, f.o, f.r, f.o - f.r }));
    if (badlayers.items.len > 0) {
        var names: ArrayList([]const u8) = .empty;
        for (badlayers.items) |l| try names.append(a, vdLayerName(l));
        try problems.append(a, try std.fmt.allocPrint(a, "layer(s) the reference does not have: {s}", .{try std.mem.join(a, ", ", names.items)}));
    }
    if (nstray > 0) try problems.append(a, try std.fmt.allocPrint(a, "{d} entity(ies) outside the drawing extent", .{nstray}));
    if (ndeg > 0) try problems.append(a, try std.fmt.allocPrint(a, "{d} degenerate entity(ies)", .{ndeg}));

    const allowed = try loadDeficits(a, io, deficit_path);
    const ByShort = struct {
        pub fn less(_: void, p: Fam, q: Fam) bool {
            return p.r - p.o > q.r - q.o;
        }
    };
    std.mem.sort(Fam, missing.items, {}, ByShort.less);
    var short: ArrayList([]const u8) = .empty;
    for (missing.items) |f| {
        var cap: i64 = 0;
        for (allowed) |d| if (std.mem.eql(u8, d.fam, f.t)) {
            cap = d.cap;
        };
        if (f.r - f.o > cap) {
            try problems.append(a, try std.fmt.allocPrint(a, "{s}: {d} where the reference has {d} (-{d}); allowed {d} by the deficit baseline", .{ f.t, f.o, f.r, f.r - f.o, cap }));
        } else if (cap != 0) {
            try short.append(a, try std.fmt.allocPrint(a, "{s}: {d} of the reference's {d}, {d} short (allowed {d})", .{ f.t, f.o, f.r, f.r - f.o, cap }));
        }
    }
    const sorted_allowed = try a.dupe(Deficit, allowed);
    const ByFam = struct {
        pub fn less(_: void, p: Deficit, q: Deficit) bool {
            return std.mem.lessThan(u8, p.fam, q.fam);
        }
    };
    std.mem.sort(Deficit, sorted_allowed, {}, ByFam.less);
    var stale: ArrayList([]const u8) = .empty;
    for (sorted_allowed) |d| {
        if (d.cap == 0) continue;
        var is_missing = false;
        for (missing.items) |f| if (std.mem.eql(u8, f.t, d.fam)) {
            is_missing = true;
        };
        if (!is_missing) try stale.append(a, d.line);
    }
    if (short.items.len > 0 or stale.items.len > 0) {
        try w.writeAll("\nknown missing, allowed by the deficit baseline:\n");
        for (short.items) |l| try w.print("  {s}\n", .{l});
        for (stale.items) |l| {
            const c = std.mem.indexOfScalar(u8, l, ':') orelse l.len;
            try w.print("  no longer short, remove this line: {s}\n", .{l[0..c]});
        }
    }
    if (problems.items.len > 0) {
        try w.writeAll("\nverdict: ARTIFACTS\n");
        for (problems.items) |p| try w.print("  {s}\n", .{p});
        return 1;
    }
    if (short.items.len > 0) {
        try w.print("\nverdict: no artifacts; {d} famil{s} short of the reference, allowed by the deficit baseline\n", .{ short.items.len, if (short.items.len == 1) "y" else "ies" });
    } else {
        try w.writeAll("\nverdict: no artifacts - no spurious family, nothing outside the extent, nothing degenerate, nothing missing\n");
    }
    return 0;
}

const CPair = struct { code: i64, val: []const u8 };

/// One record of compare.py's `entities()`. Its groups are the pairs from `lo` to `hi`,
/// leaving out code 0. A record before ENDSEC also takes the next section's `2` pair,
/// because compare.py appends it to the record that is still open.
const CRec = struct { t: []const u8, sec: ?[]const u8, lo: usize, hi: usize };

const CDoc = struct {
    pairs: []CPair,
    recs: []CRec,

    pub fn parse(a: Allocator, text: []const u8) !CDoc {
        const lines = try splitLines(a, text);
        var ps: ArrayList(CPair) = .empty;
        var i: usize = 0;
        while (i + 1 < lines.len) {
            const c = pyInt(lines[i]) orelse {
                i += 1;
                continue;
            };
            try ps.append(a, .{ .code = c, .val = rstripCr(lines[i + 1]) });
            i += 2;
        }
        var rs: ArrayList(CRec) = .empty;
        var sec: ?[]const u8 = null;
        for (ps.items, 0..) |p, k| {
            if (p.code == 0 and std.mem.eql(u8, p.val, "SECTION")) {
                sec = if (k + 1 < ps.items.len) ps.items[k + 1].val else null;
                continue;
            }
            if (p.code == 0 and std.mem.eql(u8, p.val, "ENDSEC")) {
                sec = null;
                continue;
            }
            if (p.code == 0) {
                if (rs.items.len > 0) rs.items[rs.items.len - 1].hi = k;
                try rs.append(a, .{ .t = p.val, .sec = sec, .lo = k + 1, .hi = ps.items.len });
            }
        }
        return .{ .pairs = ps.items, .recs = rs.items };
    }

    pub fn inScope(r: CRec, scope: []const u8) bool {
        const s = r.sec orelse return false;
        return std.mem.eql(u8, s, scope);
    }

    pub fn first(d: CDoc, r: CRec, code: i64) ?[]const u8 {
        for (d.pairs[r.lo..r.hi]) |p| if (p.code == code) return p.val;
        return null;
    }

    pub fn str(d: CDoc, r: CRec, code: i64, default: []const u8) []const u8 {
        return d.first(r, code) orelse default;
    }

    pub fn has(d: CDoc, r: CRec, code: i64) bool {
        return d.first(r, code) != null;
    }

    /// `fl(g, code, default)`. A value Python's float() rejects stops the command, as the
    /// Python tool stops with a ValueError.
    pub fn fl(d: CDoc, r: CRec, code: i64, default: f64) !f64 {
        const v = d.first(r, code) orelse return default;
        return pyFloat(v) orelse error.BadFloat;
    }

    pub fn header(d: CDoc, name: []const u8) ?[]const u8 {
        var inside = false;
        for (d.pairs, 0..) |p, i| {
            if (p.code == 0 and std.mem.eql(u8, p.val, "SECTION")) {
                inside = i + 1 < d.pairs.len and std.mem.eql(u8, d.pairs[i + 1].val, "HEADER");
                continue;
            }
            if (p.code == 0 and std.mem.eql(u8, p.val, "ENDSEC")) inside = false;
            if (inside and p.code == 9 and i + 1 < d.pairs.len and std.mem.eql(u8, p.val, name)) return d.pairs[i + 1].val;
        }
        return null;
    }
};

fn v3unit(v: [3]f64) [3]f64 {
    // sum() of floats is compensated since Python 3.12, and math.sqrt of it is the norm.
    var f: f64 = 0;
    var c: f64 = 0;
    for (v) |x0| {
        const x = x0 * x0;
        const t = f + x;
        if (@abs(f) >= @abs(x)) c += (f - t) + x else c += (x - t) + f;
        f = t;
    }
    if (c != 0 and std.math.isFinite(c)) f += c;
    var n = @sqrt(f);
    if (n == 0) n = 1.0;
    return .{ v[0] / n, v[1] / n, v[2] / n };
}

fn v3cross(a: [3]f64, b: [3]f64) [3]f64 {
    return .{ a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0] };
}

/// compare.py's `wcs()`. Returns the point and whether it stayed 2D.
fn cmpWcs(p: [3]f64, n: [3]f64) struct { v: [3]f64, flat: bool } {
    if (n[0] == 0 and n[1] == 0 and n[2] == 1) return .{ .v = .{ p[0], p[1], 0 }, .flat = true };
    const nz = v3unit(n);
    const ax = if (@abs(nz[0]) < 1.0 / 64.0 and @abs(nz[1]) < 1.0 / 64.0) v3unit(v3cross(.{ 0, 1, 0 }, nz)) else v3unit(v3cross(.{ 0, 0, 1 }, nz));
    const ay = v3unit(v3cross(nz, ax));
    var wv: [3]f64 = undefined;
    for (0..3) |i| wv[i] = p[0] * ax[i] + p[1] * ay[i] + p[2] * nz[i];
    return .{ .v = wv, .flat = @abs(nz[0]) < 1e-12 and @abs(nz[1]) < 1e-12 };
}

const Poly = struct { layer: []const u8, closed: bool, ocs: [][2]f64, elev: f64, n: [3]f64 };

fn cmpExtrusion(d: CDoc, r: CRec) ![3]f64 {
    return .{ try d.fl(r, 210, 0), try d.fl(r, 220, 0), try d.fl(r, 230, 1) };
}

/// compare.py's `polylines()` before `with_wcs`.
fn cmpPolylines(a: Allocator, d: CDoc, scope: []const u8) ![]Poly {
    var out: ArrayList(Poly) = .empty;
    var pend: ?Poly = null;
    var pend_v: ArrayList([2]f64) = .empty;
    for (d.recs) |r| {
        if (!CDoc.inScope(r, scope)) continue;
        if (std.mem.eql(u8, r.t, "POLYLINE")) {
            const fs = d.str(r, 70, "0");
            const flag: i64 = if (fs.len == 0) 0 else (pyInt(fs) orelse return error.BadInt);
            const flat = flag & (8 | 16 | 64) == 0;
            pend_v = .empty;
            pend = .{
                .layer = d.str(r, 8, "0"),
                .closed = flag & 1 != 0,
                .ocs = &.{},
                .elev = if (flat) try d.fl(r, 30, 0) else 0.0,
                .n = if (flat) try cmpExtrusion(d, r) else .{ 0, 0, 1 },
            };
        } else if (std.mem.eql(u8, r.t, "VERTEX") and pend != null) {
            try pend_v.append(a, .{ try d.fl(r, 10, 0), try d.fl(r, 20, 0) });
        } else if (std.mem.eql(u8, r.t, "SEQEND") and pend != null) {
            pend.?.ocs = try pend_v.toOwnedSlice(a);
            try out.append(a, pend.?);
            pend = null;
        } else if (std.mem.eql(u8, r.t, "LWPOLYLINE")) {
            var xs: ArrayList(f64) = .empty;
            var ys: ArrayList(f64) = .empty;
            for (d.pairs[r.lo..r.hi]) |p| {
                if (p.code == 10) try xs.append(a, pyFloat(p.val) orelse return error.BadFloat);
                if (p.code == 20) try ys.append(a, pyFloat(p.val) orelse return error.BadFloat);
            }
            const nv = @min(xs.items.len, ys.items.len);
            const vs = try a.alloc([2]f64, nv);
            for (0..nv) |i| vs[i] = .{ xs.items[i], ys.items[i] };
            const fs = d.str(r, 70, "0");
            const flag: i64 = if (fs.len == 0) 0 else (pyInt(fs) orelse return error.BadInt);
            try out.append(a, .{ .layer = d.str(r, 8, "0"), .closed = flag & 1 != 0, .ocs = vs, .elev = try d.fl(r, 38, 0), .n = try cmpExtrusion(d, r) });
        }
    }
    if (pend) |*p| if (pend_v.items.len > 0) {
        p.ocs = pend_v.items;
        try out.append(a, p.*);
    };
    var kept: ArrayList(Poly) = .empty;
    for (out.items) |p| if (p.ocs.len >= 2) try kept.append(a, p);
    return kept.items;
}

fn geomRows(a: Allocator, d: CDoc, scope: []const u8) ![][]const u8 {
    var rows: ArrayList([]const u8) = .empty;
    var b1: [400]u8 = undefined;
    var b2: [400]u8 = undefined;
    var b3: [400]u8 = undefined;
    var b4: [400]u8 = undefined;
    for (try cmpPolylines(a, d, scope)) |p| {
        var rw: std.Io.Writer.Allocating = .init(a);
        const w = &rw.writer;
        try w.print("POLY|{s}|{d}|", .{ p.layer, @intFromBool(p.closed) });
        for (p.ocs, 0..) |v, i| {
            // The digest writes a vertex's x and y only.
            const q = cmpWcs(.{ v[0], v[1], p.elev }, p.n);
            if (i > 0) try w.writeAll(";");
            try w.print("{s},{s}", .{ fx(&b1, q.v[0], 6), fx(&b2, q.v[1], 6) });
        }
        try rows.append(a, rw.written());
    }
    for (d.recs) |r| {
        if (!CDoc.inScope(r, scope) or !std.mem.eql(u8, r.t, "LINE")) continue;
        try rows.append(a, try std.fmt.allocPrint(a, "LINE|{s}|{s},{s}|{s},{s}", .{
            d.str(r, 8, "0"), fx(&b1, try d.fl(r, 10, 0), 6), fx(&b2, try d.fl(r, 20, 0), 6), fx(&b3, try d.fl(r, 11, 0), 6), fx(&b4, try d.fl(r, 21, 0), 6),
        }));
    }
    for (d.recs) |r| {
        if (!CDoc.inScope(r, scope) or !std.mem.eql(u8, r.t, "INSERT")) continue;
        var b6: [400]u8 = undefined;
        try rows.append(a, try std.fmt.allocPrint(a, "INS|{s}|{s}|{s},{s},0.000000|{s}|{s},{s}", .{
            d.str(r, 8, "0"),               d.str(r, 2, ""),
            fx(&b1, try d.fl(r, 10, 0), 6), fx(&b2, try d.fl(r, 20, 0), 6),
            fx(&b3, try d.fl(r, 50, 0), 6), fx(&b4, try d.fl(r, 41, 1), 6),
            fx(&b6, try d.fl(r, 42, 1), 6),
        }));
    }
    for (d.recs) |r| {
        if (!CDoc.inScope(r, scope)) continue;
        if (!std.mem.eql(u8, r.t, "MTEXT") and !std.mem.eql(u8, r.t, "TEXT")) continue;
        var rot = try d.fl(r, 50, 0);
        if (d.has(r, 11) and d.has(r, 21)) {
            const dx = try d.fl(r, 11, 0);
            const dy = try d.fl(r, 21, 0);
            if (dx != 0 or dy != 0) rot = std.math.atan2(dy, dx) * (180.0 / std.math.pi);
        }
        var b6: [400]u8 = undefined;
        try rows.append(a, try std.fmt.allocPrint(a, "TXT|{s}|{s}|{s},{s},{s}|{s}|{s}", .{
            d.str(r, 8, "0"),               d.str(r, 1, ""),
            fx(&b1, try d.fl(r, 10, 0), 6), fx(&b2, try d.fl(r, 20, 0), 6),
            fx(&b3, try d.fl(r, 30, 0), 6), fx(&b4, try d.fl(r, 40, 0), 6),
            fx(&b6, rot, 6),
        }));
    }
    // attrib_groups(): an instance's attributes in stream order, keyed by the Python repr of
    // its owner tuple.
    var owner: ?[]const u8 = null;
    var acc: ArrayList([]const u8) = .empty;
    for (d.recs) |r| {
        if (!CDoc.inScope(r, scope)) continue;
        if (std.mem.eql(u8, r.t, "INSERT") or std.mem.eql(u8, r.t, "BLOCK")) {
            if (acc.items.len > 0) try rows.append(a, try std.fmt.allocPrint(a, "ATT|{s}|{s}", .{ owner.?, try std.mem.join(a, ";", acc.items) }));
            acc = .empty;
            var ow: std.Io.Writer.Allocating = .init(a);
            const w = &ow.writer;
            try w.writeAll("(");
            try pyReprStr(w, d.str(r, 2, ""));
            try w.writeAll(", ");
            try pyReprStr(w, d.str(r, 8, "0"));
            try w.writeAll(", ");
            try pyReprFloat(w, pyRound(try d.fl(r, 10, 0), 3));
            try w.writeAll(", ");
            try pyReprFloat(w, pyRound(try d.fl(r, 20, 0), 3));
            try w.writeAll(")");
            owner = ow.written();
        } else if (std.mem.eql(u8, r.t, "ATTRIB") and owner != null) {
            try acc.append(a, try std.fmt.allocPrint(a, "{s}={s}", .{ d.str(r, 2, ""), d.str(r, 1, "") }));
        }
    }
    if (acc.items.len > 0) try rows.append(a, try std.fmt.allocPrint(a, "ATT|{s}|{s}", .{ owner.?, try std.mem.join(a, ";", acc.items) }));
    std.mem.sort([]const u8, rows.items, {}, strLess);
    return rows.items;
}

pub fn field(row: []const u8, idx: usize) []const u8 {
    var it = std.mem.splitScalar(u8, row, '|');
    var i: usize = 0;
    while (it.next()) |f| : (i += 1) if (i == idx) return f;
    return "";
}

pub fn hexSha(out: *[64]u8, data: []const []const u8) void {
    var h = std.crypto.hash.sha2.Sha256.init(.{});
    for (data, 0..) |r, i| {
        if (i > 0) h.update("\n");
        h.update(r);
    }
    var dg: [32]u8 = undefined;
    h.final(&dg);
    const hexd = "0123456789abcdef";
    for (dg, 0..) |b, i| {
        out[2 * i] = hexd[b >> 4];
        out[2 * i + 1] = hexd[b & 15];
    }
}

/// The geometry digest of `vwx-export digests`. Returns the sha256 line's hash in `sha`.
fn runGeomDigest(a: Allocator, w: *std.Io.Writer, path: []const u8, text: []const u8, sha: *[64]u8) !void {
    const d = try CDoc.parse(a, text);
    try w.print("geomdigest {s}\n", .{std.fs.path.basename(path)});
    var everything: ArrayList([]const u8) = .empty;
    for ([_][]const u8{ "model", "blocks" }) |scope| {
        const rows = try geomRows(a, d, if (std.mem.eql(u8, scope, "model")) "ENTITIES" else "BLOCKS");
        try everything.appendSlice(a, rows);
        var by_layer: Counts = .empty;
        var by_kind: Counts = .empty;
        for (rows) |r| {
            try bump(a, &by_layer, field(r, 1), 1);
            try bump(a, &by_kind, field(r, 0), 1);
        }
        const kinds = try a.dupe([]const u8, by_kind.keys());
        std.mem.sort([]const u8, kinds, {}, strLess);
        try w.writeAll("  ");
        try padR(w, scope, 7);
        try w.writeAll(" ");
        try padLInt(w, @intCast(rows.len), 5, false);
        try w.writeAll(" entities (");
        for (kinds, 0..) |k, i| {
            if (i > 0) try w.writeAll(", ");
            try w.print("{s} {d}", .{ k, cntOf(&by_kind, k) });
        }
        try w.writeAll(")\n");
        if (std.mem.eql(u8, scope, "model")) {
            const ls = try a.dupe([]const u8, by_layer.keys());
            const Ctx = struct {
                c: *const Counts,
                pub fn less(c: @This(), p: []const u8, q: []const u8) bool {
                    const np = cntOf(c.c, p);
                    const nq = cntOf(c.c, q);
                    if (np != nq) return np > nq;
                    return std.mem.lessThan(u8, p, q);
                }
            };
            std.mem.sort([]const u8, ls, Ctx{ .c = &by_layer }, Ctx.less);
            for (ls) |l| {
                try w.writeAll("    ");
                try padR(w, l, 28);
                try w.writeAll(" ");
                try padLInt(w, cntOf(&by_layer, l), 4, false);
                try w.writeAll("\n");
            }
        } else {
            var nb: usize = 0;
            for (d.recs) |r| if (CDoc.inScope(r, "BLOCKS") and std.mem.eql(u8, r.t, "BLOCK")) {
                nb += 1;
            };
            try w.print("    block definitions: {d}\n", .{nb});
        }
    }
    hexSha(sha, everything.items);
    try w.print("  sha256 {s}\n", .{sha});
}

/// `digests --rows=ours|ref`: the rows the geometry digest of `audit` hashes for that side, in the order it
/// hashes them, each after its scope (`model` or `blocks`) and a tab, then the digest. `audit` first leaves
/// out the records on that side's off layers (`dropHiddenLayers`), so the digest printed here is the
/// `geomdigest` of that side in `audit --json`, and the rows are what the `geom` column of
/// tools/rosetta-check.sh compares (tools/rosetta-explain.py reads them).
fn runGeomRows(a: Allocator, w: *std.Io.Writer, text: []const u8, sha: *[64]u8) !void {
    const d = try CDoc.parse(a, text);
    var everything: ArrayList([]const u8) = .empty;
    for ([_][]const u8{ "model", "blocks" }) |scope| {
        const rows = try geomRows(a, d, if (std.mem.eql(u8, scope, "model")) "ENTITIES" else "BLOCKS");
        try everything.appendSlice(a, rows);
        for (rows) |r| try w.print("{s}\t{s}\n", .{ scope, r });
    }
    hexSha(sha, everything.items);
    try w.print("sha256 {s}\n", .{sha});
}

test "digests --rows hashes to the --geom digest" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const text = "0\nSECTION\n2\nENTITIES\n0\nLINE\n8\nA\n10\n1.5\n20\n2\n11\n3\n21\n4\n" ++
        "0\nTEXT\n8\nB\n1\nhi\n10\n0\n20\n0\n40\n2.5\n0\nENDSEC\n0\nEOF\n";
    var g: std.Io.Writer.Allocating = .init(a);
    var r: std.Io.Writer.Allocating = .init(a);
    var gsha: [64]u8 = undefined;
    var rsha: [64]u8 = undefined;
    try runGeomDigest(a, &g.writer, "t.dxf", text, &gsha);
    try runGeomRows(a, &r.writer, text, &rsha);
    try std.testing.expectEqualStrings(&gsha, &rsha);
    try std.testing.expect(std.mem.indexOf(u8, r.written(), "model\tLINE|A|1.500000,2.000000|3.000000,4.000000\n") != null);
}

const SPair = struct { code: i64, val: []const u8 };

const SRec = struct { sec: ?[]const u8, block: ?[]const u8, t: []const u8, lo: usize, hi: usize };

/// The entity reader of the `soliddigest` check: lines two at a time, code and value stripped.
fn solidRecords(a: Allocator, text: []const u8, ps: *ArrayList(SPair)) ![]SRec {
    const lines = try splitLines(a, text);
    var out: ArrayList(SRec) = .empty;
    var sec: ?[]const u8 = null;
    var block: ?[]const u8 = null;
    var cur: ?SRec = null;
    var k: usize = 0;
    while (k + 1 < lines.len) : (k += 2) {
        const code = pyStrip(lines[k]);
        const value = pyStrip(lines[k + 1]);
        if (!std.mem.eql(u8, code, "0")) {
            if (cur) |*c| {
                // int(code) raises on a code that is not a number. The pair is skipped here.
                if (pyInt(code)) |ci| {
                    try ps.append(a, .{ .code = ci, .val = value });
                    c.hi = ps.items.len;
                }
                if (std.mem.eql(u8, code, "2")) {
                    if (std.mem.eql(u8, c.t, "SECTION")) sec = value else if (std.mem.eql(u8, c.t, "BLOCK")) block = value;
                }
            }
            continue;
        }
        if (cur) |c| {
            if (c.sec) |s| if ((std.mem.eql(u8, s, "ENTITIES") or std.mem.eql(u8, s, "BLOCKS")) and !std.mem.eql(u8, c.t, "SECTION")) try out.append(a, c);
        }
        cur = .{ .sec = sec, .block = block, .t = value, .lo = ps.items.len, .hi = ps.items.len };
        if (std.mem.eql(u8, value, "ENDSEC")) sec = null;
    }
    return out.items;
}

fn orient(p: [2]f64, q: [2]f64, r: [2]f64) i32 {
    const v = (q[0] - p[0]) * (r[1] - p[1]) - (q[1] - p[1]) * (r[0] - p[0]);
    return @as(i32, @intFromBool(v > 0)) - @as(i32, @intFromBool(v < 0));
}

fn crosses(a: [2]f64, b: [2]f64, c: [2]f64, d: [2]f64) bool {
    return orient(a, b, c) * orient(a, b, d) < 0 and orient(c, d, a) * orient(c, d, b) < 0;
}

const solid_digested = [_][]const u8{ "POLYLINE", "VERTEX", "SEQEND", "LWPOLYLINE", "LINE", "INSERT", "MTEXT", "TEXT", "ATTRIB", "SOLID", "BLOCK", "ENDBLK", "ENDSEC" };

/// The `soliddigest` check. Returns the number of self-crossing SOLIDs, which is its exit condition.
fn runSolidDigest(a: Allocator, w: *std.Io.Writer, path: []const u8, text: []const u8, sha: *[64]u8) !usize {
    var ps: ArrayList(SPair) = .empty;
    const recs = try solidRecords(a, text, &ps);
    var rows: ArrayList([]const u8) = .empty;
    var crossed: ArrayList([]const u8) = .empty;
    var other: Counts = .empty;
    var b: [12][400]u8 = undefined;
    for (recs) |r| {
        if (!std.mem.eql(u8, r.t, "SOLID")) {
            var dig = false;
            for (solid_digested) |t| if (std.mem.eql(u8, t, r.t)) {
                dig = true;
            };
            if (!dig) try bump(a, &other, r.t, 1);
            continue;
        }
        // The dict comprehension keeps the last value of a repeated code.
        var g: [4][3]f64 = .{ .{ 0, 0, 0 }, .{ 0, 0, 0 }, .{ 0, 0, 0 }, .{ 0, 0, 0 } };
        var layer: ?[]const u8 = null;
        var handle: ?[]const u8 = null;
        for (ps.items[r.lo..r.hi]) |p| {
            if (p.code >= 10 and p.code <= 33 and @mod(p.code, 10) <= 3) {
                const axis: usize = @intCast(@divTrunc(p.code, 10) - 1);
                const i: usize = @intCast(@mod(p.code, 10));
                g[i][axis] = pyFloat(p.val) orelse return error.BadFloat;
            }
            if (p.code == 8 and layer == null) layer = p.val;
            if (p.code == 5 and handle == null) handle = p.val;
        }
        const scope = if (r.sec != null and std.mem.eql(u8, r.sec.?, "ENTITIES")) "model" else try std.fmt.allocPrint(a, "block {s}", .{r.block orelse ""});
        var rw: std.Io.Writer.Allocating = .init(a);
        const rr = &rw.writer;
        try rr.print("SOLID|{s}|{s}|", .{ scope, layer orelse "" });
        for (g, 0..) |q, i| {
            if (i > 0) try rr.writeAll(";");
            try rr.print("{s},{s},{s}", .{ fx(&b[3 * i], q[0], 6), fx(&b[3 * i + 1], q[1], 6), fx(&b[3 * i + 2], q[2], 6) });
        }
        try rows.append(a, rw.written());
        const q = [4][2]f64{ .{ g[0][0], g[0][1] }, .{ g[1][0], g[1][1] }, .{ g[3][0], g[3][1] }, .{ g[2][0], g[2][1] } };
        if (crosses(q[0], q[1], q[2], q[3]) or crosses(q[1], q[2], q[3], q[0])) try crossed.append(a, handle orelse "?");
    }
    std.mem.sort([]const u8, rows.items, {}, strLess);
    try w.print("soliddigest {s}\n", .{std.fs.path.basename(path)});
    // by (scope word, layer), sorted as tuples.
    var by: Counts = .empty;
    for (rows.items) |r| {
        const sc = field(r, 1);
        const word = sc[0 .. std.mem.indexOfScalar(u8, sc, ' ') orelse sc.len];
        try bump(a, &by, try std.fmt.allocPrint(a, "{s}\x00{s}", .{ word, field(r, 2) }), 1);
    }
    const keys = try a.dupe([]const u8, by.keys());
    std.mem.sort([]const u8, keys, {}, strLess);
    try w.print("  SOLID {d}\n", .{rows.items.len});
    for (keys) |k| {
        const z = std.mem.indexOfScalar(u8, k, 0).?;
        try w.writeAll("    ");
        try padR(w, k[0..z], 6);
        try w.writeAll(" ");
        try padR(w, k[z + 1 ..], 28);
        try w.writeAll(" ");
        try padLInt(w, cntOf(&by, k), 4, false);
        try w.writeAll("\n");
    }
    try w.print("  self-crossing {d}", .{crossed.items.len});
    if (crossed.items.len > 0) try w.print(": {s}", .{try std.mem.join(a, " ", crossed.items[0..@min(20, crossed.items.len)])});
    try w.writeAll("\n");
    hexSha(sha, rows.items);
    try w.print("  sha256 {s}\n", .{sha});
    const ok = try a.dupe([]const u8, other.keys());
    std.mem.sort([]const u8, ok, {}, strLess);
    try w.writeAll("  types in no digest: {");
    for (ok, 0..) |k, i| {
        if (i > 0) try w.writeAll(", ");
        try pyReprStr(w, k);
        try w.print(": {d}", .{cntOf(&other, k)});
    }
    try w.writeAll("}\n");
    return crossed.items.len;
}

/// One entity as the distribution check reads it. A group the entity lacks is "-".
const DEnt = struct { t: []const u8, space_model: bool, block: ?[]const u8, layer: ?[]const u8, c62: []const u8 = "-", c370: []const u8 = "-", c6: []const u8 = "-", c420: ?[]const u8 = null, c70: ?[]const u8 = null };

fn distEntities(a: Allocator, text: []const u8) ![]DEnt {
    const lines = try splitLines(a, text);
    var out: ArrayList(DEnt) = .empty;
    var section: ?[]const u8 = null;
    var block: ?[]const u8 = null;
    var cur: ?DEnt = null;
    var in_block_header = false;
    var expect_section_name = false;
    var k: usize = 0;
    while (k + 1 < lines.len) : (k += 2) {
        const code = pyStrip(lines[k]);
        const val = rstripCr(lines[k + 1]);
        if (std.mem.eql(u8, code, "0")) {
            if (cur) |c| try out.append(a, c);
            cur = null;
            in_block_header = false;
            if (std.mem.eql(u8, val, "SECTION")) {
                expect_section_name = true;
                continue;
            }
            if (std.mem.eql(u8, val, "ENDSEC")) {
                section = null;
                continue;
            }
            const in_blocks = section != null and std.mem.eql(u8, section.?, "BLOCKS");
            if (in_blocks) {
                if (std.mem.eql(u8, val, "BLOCK")) {
                    block = "";
                    in_block_header = true;
                    continue;
                }
                if (std.mem.eql(u8, val, "ENDBLK")) {
                    block = null;
                    continue;
                }
            }
            const in_ents = section != null and std.mem.eql(u8, section.?, "ENTITIES");
            if (in_ents or (in_blocks and block != null and !std.mem.startsWith(u8, block.?, "*"))) {
                cur = .{ .t = val, .space_model = in_ents, .block = block, .layer = null };
            }
            continue;
        }
        if (expect_section_name and std.mem.eql(u8, code, "2")) {
            section = val;
            expect_section_name = false;
            continue;
        }
        if (in_block_header) {
            if (std.mem.eql(u8, code, "2")) block = val;
            continue;
        }
        const c = if (cur) |*c| c else continue;
        if (std.mem.eql(u8, code, "8") and c.layer == null) {
            c.layer = val;
        } else if (std.mem.eql(u8, code, "62") and std.mem.eql(u8, c.c62, "-")) {
            c.c62 = pyStrip(val);
        } else if (std.mem.eql(u8, code, "370") and std.mem.eql(u8, c.c370, "-")) {
            c.c370 = pyStrip(val);
        } else if (std.mem.eql(u8, code, "6") and std.mem.eql(u8, c.c6, "-")) {
            c.c6 = pyStrip(val);
        } else if (std.mem.eql(u8, code, "420") and c.c420 == null) {
            c.c420 = pyStrip(val);
        } else if (std.mem.eql(u8, code, "70") and c.c70 == null) {
            c.c70 = pyStrip(val);
        }
    }
    if (cur) |c| try out.append(a, c);
    return out.items;
}

/// `count:value` pairs sorted by value, as the distribution and lineweight checks print them.
fn writeValueCounts(a: Allocator, w: *std.Io.Writer, c: *const Counts) !void {
    const ks = try a.dupe([]const u8, c.keys());
    std.mem.sort([]const u8, ks, {}, strLess);
    for (ks, 0..) |k, i| {
        if (i > 0) try w.writeAll(" ");
        try w.print("{s}:{d}", .{ k, cntOf(c, k) });
    }
}

/// The lineweight check. Returns the number of entities that state a lineweight.
fn runLwCheck(a: Allocator, w: *std.Io.Writer, ents: []const DEnt, prefix: []const u8) !usize {
    var fam = std.StringArrayHashMapUnmanaged(Counts).empty;
    var stated: usize = 0;
    for (ents) |e| {
        const g = try fam.getOrPut(a, e.t);
        if (!g.found_existing) g.value_ptr.* = .empty;
        try bump(a, g.value_ptr, e.c370, 1);
        if (!std.mem.eql(u8, e.c370, "-")) {
            const v = pyInt(e.c370) orelse return error.BadInt;
            if (v >= 0) stated += 1;
        }
    }
    const ts = try a.dupe([]const u8, fam.keys());
    std.mem.sort([]const u8, ts, {}, strLess);
    for (ts) |t| {
        try w.writeAll(prefix);
        try padR(w, t, 12);
        try w.writeAll(" ");
        try writeValueCounts(a, w, fam.getPtr(t).?);
        try w.writeAll("\n");
    }
    try w.print("{s}stated {d} of {d}\n", .{ prefix, stated, ents.len });
    if (stated == 0) try w.print("{s}FAIL: no entity states a lineweight\n", .{prefix});
    return stated;
}

const AuditSide = struct {
    path: []const u8,
    text: []const u8,
    cdoc: CDoc,
    dents: []DEnt,
    hidden: HiddenLayers = .{},
};

/// What dropHiddenLayers left out. `off` lists the off or frozen layers that stay in the
/// counts, and `on` the export's off layers that are on. Both are empty for a reference side.
const HiddenLayers = struct {
    layers: usize = 0,
    entities: usize = 0,
    types: Counts = .empty,
    off: []const []const u8 = &.{},
    on: []const []const u8 = &.{},
};

/// The names of the layers that a default export writes off: content Vectorworks hides at the
/// export detail level, in component groups, by class, or in the Top/Plan view of a layer.
const archive_suffixes = [_][]const u8{ " (hidden)", " (detail)", " (component)", " (3D)" };

/// One of the export's off layers, or `_Viewport_Crop`, which holds the border of a sheet viewport and is off
/// in the Vectorworks export.
pub fn archiveLayer(name: []const u8) bool {
    if (std.mem.eql(u8, name, "_Viewport_Crop")) return true;
    for (archive_suffixes) |x| if (std.mem.endsWith(u8, name, x)) return true;
    return false;
}

/// The text with every ENTITIES and BLOCKS record on a left-out layer removed, as the raster
/// renderer and render-dxf.py leave those records out of the picture. A layer is left out when it is off
/// (group 62 negative) or frozen (group 70 bit 1). With `ours`, the export's off layers and a frozen
/// layer are left out, and every other off layer is listed in `off`. Ours freezes only the
/// class layer of a hidden class, as Vectorworks does. A layer-0 record in a block
/// takes the layer of its INSERT, so it stays. The VERTEX, ATTRIB and SEQEND records of a
/// left-out POLYLINE or INSERT go with it. The text is returned as given when no layer is left
/// out.
pub fn dropHiddenLayers(a: Allocator, text: []const u8, ours: bool) !struct { text: []const u8, hidden: HiddenLayers } {
    const d = try CDoc.parse(a, text);
    var drop_layer: std.StringHashMapUnmanaged(void) = .empty;
    var off: ArrayList([]const u8) = .empty;
    var on: ArrayList([]const u8) = .empty;
    for (d.recs) |r| if (CDoc.inScope(r, "TABLES") and std.mem.eql(u8, r.t, "LAYER")) {
        const name = d.str(r, 2, "");
        const c62 = pyInt(d.str(r, 62, "7")) orelse 7;
        const c70 = pyInt(d.str(r, 70, "0")) orelse 0;
        const hidden = c62 < 0 or c70 & 1 != 0;
        if (!ours) {
            if (hidden) try drop_layer.put(a, name, {});
        } else if (archiveLayer(name)) {
            if (hidden) try drop_layer.put(a, name, {}) else try on.append(a, name);
        } else if (c70 & 1 != 0) {
            try drop_layer.put(a, name, {});
        } else if (hidden) try off.append(a, name);
    };
    var h = HiddenLayers{ .layers = drop_layer.count(), .off = off.items, .on = on.items };
    if (drop_layer.count() == 0) return .{ .text = text, .hidden = h };
    var drop = try a.alloc(bool, d.pairs.len);
    @memset(drop, false);
    var owner_dropped = false;
    for (d.recs) |r| {
        const in_block = CDoc.inScope(r, "BLOCKS");
        if (!in_block and !CDoc.inScope(r, "ENTITIES")) continue;
        if (std.mem.eql(u8, r.t, "BLOCK") or std.mem.eql(u8, r.t, "ENDBLK")) {
            owner_dropped = false;
            continue;
        }
        const part = std.mem.eql(u8, r.t, "VERTEX") or std.mem.eql(u8, r.t, "ATTRIB") or std.mem.eql(u8, r.t, "SEQEND");
        const layer = d.str(r, 8, "0");
        var gone = drop_layer.contains(layer) and !(in_block and std.mem.eql(u8, layer, "0"));
        if (part and owner_dropped) gone = true;
        if (!part) owner_dropped = gone and (std.mem.eql(u8, r.t, "POLYLINE") or std.mem.eql(u8, r.t, "INSERT"));
        if (!gone) continue;
        if (!part) h.entities += 1;
        try bump(a, &h.types, r.t, 1);
        var k = r.lo - 1;
        drop[k] = true;
        k += 1;
        while (k < d.pairs.len and d.pairs[k].code != 0) : (k += 1) drop[k] = true;
    }
    var out: std.Io.Writer.Allocating = .init(a);
    for (d.pairs, drop) |p, x| if (!x) try out.writer.print("{d}\n{s}\n", .{ p.code, p.val });
    return .{ .text = out.written(), .hidden = h };
}

/// The left-out layers and records of one side, and the off and on layers that fail the
/// hidden_layers check.
fn writeHidden(a: Allocator, w: *std.Io.Writer, label: []const u8, h: HiddenLayers) !void {
    try w.print("{s} layers {d} entities left out {d}\n", .{ label, h.layers, h.entities });
    const ks = try a.dupe([]const u8, h.types.keys());
    std.mem.sort([]const u8, ks, {}, strLess);
    for (ks) |k| try w.print("{s} type {s} {d}\n", .{ label, k, cntOf(&h.types, k) });
    for (h.off) |n| try w.print("{s} FAIL layer {s} is off and is not one of the export's off layers\n", .{ label, n });
    for (h.on) |n| try w.print("{s} FAIL the export's off layer {s} is on\n", .{ label, n });
}

fn auditSide(a: Allocator, path: []const u8, raw: []const u8, ours: bool) !AuditSide {
    const kept = try dropHiddenLayers(a, try pyDecode(a, raw), ours);
    const text = kept.text;
    return .{ .path = path, .text = text, .cdoc = try CDoc.parse(a, text), .dents = try distEntities(a, text), .hidden = kept.hidden };
}

/// Entities per block definition, from the distribution check's reading (`*` blocks left out).
fn blockFill(a: Allocator, ents: []const DEnt, names: *Counts) !void {
    for (ents) |e| if (!e.space_model) try bump(a, names, e.block orelse "", 1);
}

fn blockNames(a: Allocator, d: CDoc) !Counts {
    var c: Counts = .empty;
    for (d.recs) |r| if (CDoc.inScope(r, "BLOCKS") and std.mem.eql(u8, r.t, "BLOCK")) {
        const n = d.str(r, 2, "");
        if (!std.mem.startsWith(u8, n, "*")) try bump(a, &c, n, 0);
    };
    return c;
}

const ArcForms = struct { circle: i64 = 0, arc: i64 = 0, bulge_polys: i64 = 0, bulge_vertices: i64 = 0, ellipse: i64 = 0 };

/// CIRCLE, ARC, ELLIPSE and bulged polylines, model space and blocks together. A POLYLINE's
/// bulges are on its VERTEX records, so they are credited to the open POLYLINE.
fn arcForms(d: CDoc) !ArcForms {
    var f = ArcForms{};
    var open_poly = false;
    var poly_bulged = false;
    for (d.recs) |r| {
        const in = CDoc.inScope(r, "ENTITIES") or CDoc.inScope(r, "BLOCKS");
        if (!in) continue;
        if (std.mem.eql(u8, r.t, "CIRCLE")) f.circle += 1;
        if (std.mem.eql(u8, r.t, "ARC")) f.arc += 1;
        if (std.mem.eql(u8, r.t, "ELLIPSE")) f.ellipse += 1;
        if (std.mem.eql(u8, r.t, "POLYLINE")) {
            open_poly = true;
            poly_bulged = false;
        } else if (std.mem.eql(u8, r.t, "VERTEX") and open_poly) {
            if ((try d.fl(r, 42, 0)) != 0) {
                f.bulge_vertices += 1;
                if (!poly_bulged) f.bulge_polys += 1;
                poly_bulged = true;
            }
        } else if (std.mem.eql(u8, r.t, "SEQEND")) {
            open_poly = false;
        } else if (std.mem.eql(u8, r.t, "LWPOLYLINE")) {
            var any = false;
            for (d.pairs[r.lo..r.hi]) |p| if (p.code == 42) {
                if ((pyFloat(p.val) orelse 0) != 0) {
                    f.bulge_vertices += 1;
                    any = true;
                }
            };
            if (any) f.bulge_polys += 1;
        }
    }
    return f;
}

const AttribFacts = struct { n: i64 = 0, invisible: i64 = 0, visible: i64 = 0, attmode: ?[]const u8 = null };

fn attribFacts(s: AuditSide) AttribFacts {
    var f = AttribFacts{ .attmode = if (s.cdoc.header("$ATTMODE")) |v| pyStrip(v) else null };
    for (s.dents) |e| if (std.mem.eql(u8, e.t, "ATTRIB")) {
        f.n += 1;
        const fl = pyInt(e.c70 orelse "0") orelse 0;
        if (fl & 1 != 0) f.invisible += 1 else f.visible += 1;
    };
    return f;
}

const Opts = struct { check: bool = false, json: bool = false, only: ?[]const u8 = null, deficit: ?[]const u8 = null };

fn jb(v: bool) []const u8 {
    return if (v) "true" else "false";
}

fn jsonStr(w: *std.Io.Writer, s: []const u8) !void {
    try w.writeByte('"');
    for (s) |c| switch (c) {
        '"' => try w.writeAll("\\\""),
        '\\' => try w.writeAll("\\\\"),
        0...0x1f => try w.print("\\u{x:0>4}", .{c}),
        else => try w.writeByte(c),
    };
    try w.writeByte('"');
}

fn auditCounts(a: Allocator, ents: []const DEnt, by_layer: bool, model_only: bool) !Counts {
    var c: Counts = .empty;
    for (ents) |e| {
        if (model_only and !e.space_model) continue;
        try bump(a, &c, if (by_layer) (e.layer orelse vd_none) else e.t, 1);
    }
    return c;
}

const ColourRow = struct { c62: Counts, n420: i64, n: i64 };

/// Colour per family as written: group 62 values, and how many entities carry 420.
fn colourTable(a: Allocator, ents: []const DEnt) !std.StringArrayHashMapUnmanaged(ColourRow) {
    var t = std.StringArrayHashMapUnmanaged(ColourRow).empty;
    for (ents) |e| {
        const g = try t.getOrPut(a, e.t);
        if (!g.found_existing) g.value_ptr.* = .{ .c62 = .empty, .n420 = 0, .n = 0 };
        g.value_ptr.n += 1;
        try bump(a, &g.value_ptr.c62, e.c62, 1);
        if (e.c420 != null) g.value_ptr.n420 += 1;
    }
    return t;
}

fn countsEqual(x: *const Counts, y: *const Counts) bool {
    if (x.count() != y.count()) return false;
    for (x.keys()) |k| if (cntOf(x, k) != cntOf(y, k)) return false;
    return true;
}

/// `vwx-export audit`. Every verdict line starts with `check `, then the check name, then `ok`,
/// `FAIL` or `n/a`. Returns 1 when --check is given and a check failed.
pub fn runAudit(a: Allocator, io: Io, w: *std.Io.Writer, ours_path: []const u8, ours_raw: []const u8, ref_path: ?[]const u8, ref_raw: ?[]const u8, o: Opts) !u8 {
    if (o.only) |only| {
        if (std.mem.eql(u8, only, "lw")) {
            const ents = try distEntities(a, try pyDecode(a, ours_raw));
            const n = try runLwCheck(a, w, ents, "");
            return if (n == 0) 1 else 0;
        }
        return error.BadUsage;
    }

    const ours = try auditSide(a, ours_path, ours_raw, true);
    const ref: ?AuditSide = if (ref_raw) |r| try auditSide(a, ref_path.?, r, false) else null;
    var failed = false;

    // Counts by type and layer: model space, as `diff` counts them.
    const ot = try auditCounts(a, ours.dents, false, true);
    const ol = try auditCounts(a, ours.dents, true, true);
    var rt: Counts = .empty;
    var rl: Counts = .empty;
    if (ref) |r| {
        rt = try auditCounts(a, r.dents, false, true);
        rl = try auditCounts(a, r.dents, true, true);
    }
    var nblock: usize = 0;
    for (ours.dents) |e| if (!e.space_model) {
        nblock += 1;
    };

    // Lineweights, attribute visibility, arcs, blocks, colours and digests are computed
    // before printing, so --json and the text report read the same values.
    var lw_buf: std.Io.Writer.Allocating = .init(a);
    const stated = try runLwCheck(a, &lw_buf.writer, ours.dents, "lw ");
    const af = attribFacts(ours);
    const rf: ?AttribFacts = if (ref) |r| attribFacts(r) else null;
    const arcs_o = try arcForms(ours.cdoc);
    const arcs_r: ?ArcForms = if (ref) |r| try arcForms(r.cdoc) else null;

    var geom_sha: [64]u8 = undefined;
    var solid_sha: [64]u8 = undefined;
    var dig: std.Io.Writer.Allocating = .init(a);
    try runGeomDigest(a, &dig.writer, ours_path, ours.text, &geom_sha);
    const ncross = try runSolidDigest(a, &dig.writer, ours_path, ours.text, &solid_sha);

    var diff_status: ?u8 = null;
    var diff_out: std.Io.Writer.Allocating = .init(a);
    if (ref) |r| diff_status = try runVisibleDiff(a, io, &diff_out.writer, ours_path, ours.text, r.path, r.text, true, o.deficit);

    // The attribute check's rule and header readings, with the reference read from its DXF.
    var att_ok: ?bool = null;
    var att_outside: i64 = 0;
    if (rf) |r| {
        const ref_has_vis = r.visible > 0;
        const ref_has_inv = r.invisible > 0;
        if (!ref_has_vis) att_outside += af.visible;
        if (!ref_has_inv) att_outside += af.invisible;
        const mode_eq = if (af.attmode != null and r.attmode != null) std.mem.eql(u8, af.attmode.?, r.attmode.?) else af.attmode == null and r.attmode == null;
        att_ok = r.n > 0 and att_outside == 0 and mode_eq;
    }

    const lw_ok = stated > 0;
    const hidden_ok = ours.hidden.off.len == 0 and ours.hidden.on.len == 0;
    const solid_ok = ncross == 0;
    const diff_ok: ?bool = if (diff_status) |s| s == 0 else null;
    if (o.check) {
        if (!lw_ok or !solid_ok or !hidden_ok) failed = true;
        if (att_ok) |v| if (!v) {
            failed = true;
        };
        if (diff_ok) |v| if (!v) {
            failed = true;
        };
    }

    if (o.json) {
        try w.writeAll("{\"path\":");
        try jsonStr(w, ours_path);
        try w.print(",\"entities\":{{\"model\":{d},\"blocks\":{d}}}", .{ ours.dents.len - nblock, nblock });
        for ([_]struct { []const u8, *const Counts }{ .{ "types", &ot }, .{ "layers", &ol }, .{ "ref_types", &rt }, .{ "ref_layers", &rl } }) |kv| {
            try w.print(",\"{s}\":{{", .{kv[0]});
            for (kv[1].keys(), 0..) |k, i| {
                if (i > 0) try w.writeAll(",");
                try jsonStr(w, vdLayerName(k));
                try w.print(":{d}", .{cntOf(kv[1], k)});
            }
            try w.writeAll("}");
        }
        try w.print(",\"lineweight_stated\":{d},\"solid_self_crossing\":{d}", .{ stated, ncross });
        try jsonSideFacts(a, w, ours, arcs_o, af, &geom_sha, &solid_sha);
        if (ref) |r| {
            var rgeom: [64]u8 = undefined;
            var rsolid: [64]u8 = undefined;
            var sink: std.Io.Writer.Allocating = .init(a);
            try runGeomDigest(a, &sink.writer, r.path, r.text, &rgeom);
            _ = try runSolidDigest(a, &sink.writer, r.path, r.text, &rsolid);
            var rb: usize = 0;
            for (r.dents) |e| if (!e.space_model) {
                rb += 1;
            };
            try w.writeAll(",\"ref\":{\"path\":");
            try jsonStr(w, r.path);
            try w.print(",\"entities\":{{\"model\":{d},\"blocks\":{d}}}", .{ r.dents.len - rb, rb });
            try jsonSideFacts(a, w, r, arcs_r.?, rf.?, &rgeom, &rsolid);
            try w.writeAll("}");
        }
        try w.writeAll(",\"checks\":{");
        try w.print("\"lineweight\":{s},\"solid\":{s},\"hidden_layers\":{s}", .{ jb(lw_ok), jb(solid_ok), jb(hidden_ok) });
        if (att_ok) |v| try w.print(",\"attrib\":{s}", .{jb(v)});
        if (diff_ok) |v| try w.print(",\"diff\":{s}", .{jb(v)});
        try w.writeAll("}}\n");
        return if (failed) 1 else 0;
    }

    try w.print("audit {s}\n", .{ours_path});
    if (ref) |r| try w.print("ref   {s}\n", .{r.path});
    try w.print("entities model {d} blocks {d}\n", .{ ours.dents.len - nblock, nblock });
    try writeHidden(a, w, "hidden", ours.hidden);
    if (ref) |r| try writeHidden(a, w, "hidden ref", r.hidden);
    if (ref) |r| {
        var rb: usize = 0;
        for (r.dents) |e| if (!e.space_model) {
            rb += 1;
        };
        try w.print("entities ref model {d} blocks {d}\n", .{ r.dents.len - rb, rb });
    }

    // type and layer agreement
    for ([_]struct { []const u8, *const Counts, *const Counts }{ .{ "type", &ot, &rt }, .{ "layer", &ol, &rl } }) |kv| {
        var agree: usize = 0;
        const ks = try unionByTotal(a, kv[1], kv[2]);
        for (ks) |k| {
            const x = cntOf(kv[1], k);
            const y = cntOf(kv[2], k);
            try w.print("{s} ", .{kv[0]});
            try padR(w, vdLayerName(k), 24);
            try w.writeAll(" ");
            try padLInt(w, x, 6, false);
            if (ref != null) {
                try w.writeAll(" ");
                try padLInt(w, y, 6, false);
                try w.writeAll(" ");
                try padLInt(w, x - y, 7, true);
                if (x == y) agree += 1;
            }
            try w.writeAll("\n");
        }
        if (ref != null) try w.print("{s}s agreeing {d} of {d}\n", .{ kv[0], agree, ks.len });
    }

    // block families: which definitions hold entities on each side
    {
        var on = try blockNames(a, ours.cdoc);
        try blockFill(a, ours.dents, &on);
        var filled: usize = 0;
        for (on.values()) |v| if (v > 0) {
            filled += 1;
        };
        try w.print("blocks defined {d} holding entities {d}\n", .{ on.count(), filled });
        if (ref) |r| {
            var rn = try blockNames(a, r.cdoc);
            try blockFill(a, r.dents, &rn);
            var rfilled: usize = 0;
            for (rn.values()) |v| if (v > 0) {
                rfilled += 1;
            };
            try w.print("blocks ref defined {d} holding entities {d}\n", .{ rn.count(), rfilled });
            var only_o: usize = 0;
            var only_r: usize = 0;
            var empty_o: usize = 0;
            var both: usize = 0;
            var names: ArrayList([]const u8) = .empty;
            for (on.keys()) |k| try names.append(a, k);
            for (rn.keys()) |k| if (!on.contains(k)) try names.append(a, k);
            std.mem.sort([]const u8, names.items, {}, strLess);
            for (names.items) |k| {
                const in_o = on.contains(k);
                const in_r = rn.contains(k);
                const x = cntOf(&on, k);
                const y = cntOf(&rn, k);
                var tag: []const u8 = "";
                if (in_o and !in_r) {
                    only_o += 1;
                    tag = "only in ours";
                } else if (in_r and !in_o) {
                    only_r += 1;
                    tag = "only in ref";
                } else if (x == 0 and y > 0) {
                    empty_o += 1;
                    tag = "empty in ours";
                } else {
                    both += 1;
                    if (x != y) tag = "count differs";
                }
                if (tag.len > 0) {
                    try w.writeAll("block ");
                    try padR(w, k, 32);
                    try w.print(" {d:>6} {d:>6}  {s}\n", .{ x, y, tag });
                }
            }
            try w.print("blocks in both {d}, only in ours {d}, only in ref {d}, empty in ours and filled in ref {d}\n", .{ both, only_o, only_r, empty_o });
        }
    }

    // colour as written, per family
    {
        const tc = try colourTable(a, ours.dents);
        var rc: @TypeOf(tc) = .empty;
        if (ref) |r| rc = try colourTable(a, r.dents);
        const ks = try a.dupe([]const u8, tc.keys());
        std.mem.sort([]const u8, ks, {}, strLess);
        var agree: usize = 0;
        for (ks) |k| {
            const row = tc.getPtr(k).?;
            try w.writeAll("colour ");
            try padR(w, k, 12);
            try w.writeAll(" 62 ");
            try writeValueCounts(a, w, &row.c62);
            try w.print(" 420 {d}", .{row.n420});
            if (ref != null) {
                if (rc.getPtr(k)) |rr| {
                    try w.writeAll(" | ref 62 ");
                    try writeValueCounts(a, w, &rr.c62);
                    try w.print(" 420 {d}", .{rr.n420});
                    if (countsEqual(&row.c62, &rr.c62) and row.n420 == rr.n420) agree += 1;
                } else try w.writeAll(" | ref none");
            }
            try w.writeAll("\n");
        }
        if (ref != null) try w.print("colours agreeing {d} of {d} families\n", .{ agree, ks.len });
    }

    try w.writeAll(lw_buf.written());

    try w.print("attrib ATTRIB {d} visible {d} invisible {d} $ATTMODE {s}\n", .{ af.n, af.visible, af.invisible, af.attmode orelse "-" });
    if (rf) |r| {
        try w.print("attrib ref ATTRIB {d} visible {d} invisible {d} $ATTMODE {s}\n", .{ r.n, r.visible, r.invisible, r.attmode orelse "-" });
        try w.print("attrib ours outside the reference's flag set {d}\n", .{att_outside});
    }

    try w.print("arcs CIRCLE {d} ARC {d} ELLIPSE {d} bulged polylines {d} bulged vertices {d}\n", .{ arcs_o.circle, arcs_o.arc, arcs_o.ellipse, arcs_o.bulge_polys, arcs_o.bulge_vertices });
    if (arcs_r) |r| try w.print("arcs ref CIRCLE {d} ARC {d} ELLIPSE {d} bulged polylines {d} bulged vertices {d}\n", .{ r.circle, r.arc, r.ellipse, r.bulge_polys, r.bulge_vertices });

    // drawing extents as the header states them
    for ([_]?AuditSide{ ours, ref }, 0..) |side_o, i| {
        const s = side_o orelse continue;
        var b: [4][400]u8 = undefined;
        const ext = headerExtent(s.cdoc);
        if (ext) |e| {
            try w.print("extent{s} header {s},{s} .. {s},{s}\n", .{ if (i == 0) "" else " ref", fx(&b[0], e[0], 3), fx(&b[1], e[1], 3), fx(&b[2], e[2], 3), fx(&b[3], e[3], 3) });
        } else try w.print("extent{s} header none\n", .{if (i == 0) "" else " ref"});
    }

    try w.writeAll(dig.written());
    if (diff_status != null) try w.writeAll(diff_out.written());

    try w.print("check lineweight {s}\n", .{if (lw_ok) "ok" else "FAIL"});
    try w.print("check solid {s}\n", .{if (solid_ok) "ok" else "FAIL"});
    try w.print("check hidden_layers {s}\n", .{if (hidden_ok) "ok" else "FAIL"});
    if (att_ok) |v| try w.print("check attrib {s}\n", .{if (v) "ok" else "FAIL"}) else try w.writeAll("check attrib n/a: no reference\n");
    if (diff_ok) |v| try w.print("check diff {s}\n", .{if (v) "ok" else "FAIL"}) else try w.writeAll("check diff n/a: no reference\n");
    return if (failed) 1 else 0;
}

/// The `--json` fields that `vwx-export audit` writes for each side: arcs, attributes, digests, header
/// extent, block definitions and INSERT count.
fn jsonSideFacts(a: Allocator, w: *std.Io.Writer, s: AuditSide, arcs: ArcForms, af: AttribFacts, geom_sha: *const [64]u8, solid_sha: *const [64]u8) !void {
    try w.print(",\"arcs\":{{\"circle\":{d},\"arc\":{d},\"ellipse\":{d},\"bulge_polylines\":{d},\"bulge_vertices\":{d}}}", .{ arcs.circle, arcs.arc, arcs.ellipse, arcs.bulge_polys, arcs.bulge_vertices });
    try w.print(",\"attrib\":{{\"n\":{d},\"visible\":{d},\"invisible\":{d}}}", .{ af.n, af.visible, af.invisible });
    try w.print(",\"geomdigest\":\"{s}\",\"soliddigest\":\"{s}\"", .{ geom_sha, solid_sha });
    try w.print(",\"hidden\":{{\"layers\":{d},\"entities\":{d},\"types\":{{", .{ s.hidden.layers, s.hidden.entities });
    for (s.hidden.types.keys(), 0..) |k, i| {
        if (i > 0) try w.writeAll(",");
        try jsonStr(w, k);
        try w.print(":{d}", .{cntOf(&s.hidden.types, k)});
    }
    try w.writeAll("}");
    for ([_]struct { []const u8, []const []const u8 }{ .{ "off", s.hidden.off }, .{ "on", s.hidden.on } }) |kv| {
        try w.print(",\"{s}\":[", .{kv[0]});
        for (kv[1], 0..) |n, i| {
            if (i > 0) try w.writeAll(",");
            try jsonStr(w, n);
        }
        try w.writeAll("]");
    }
    try w.writeAll("}");
    // A header that states no finite extent has none. The 2D export writes $EXTMIN inf,inf and
    // $EXTMAX -inf,-inf when it draws nothing, and JSON has no number for inf.
    if (finiteExtent(headerExtent(s.cdoc))) |e| {
        var b: [4][400]u8 = undefined;
        try w.print(",\"extent\":[{s},{s},{s},{s}]", .{ fx(&b[0], e[0], 3), fx(&b[1], e[1], 3), fx(&b[2], e[2], 3), fx(&b[3], e[3], 3) });
    } else try w.writeAll(",\"extent\":null");
    var names = try blockNames(a, s.cdoc);
    try blockFill(a, s.dents, &names);
    var filled: usize = 0;
    for (names.values()) |v| if (v > 0) {
        filled += 1;
    };
    var inserts: usize = 0;
    for (s.dents) |e| if (std.mem.eql(u8, e.t, "INSERT")) {
        inserts += 1;
    };
    try w.print(",\"blocks\":{{\"defined\":{d},\"filled\":{d}}},\"inserts\":{d}", .{ names.count(), filled, inserts });
}

test "runAudit leaves out entities on off and frozen layers, and --only=lw counts entities on off and frozen layers too" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const layer = "0\nLAYER\n2\n{s}\n70\n{s}\n62\n{s}\n";
    const tables = "0\nSECTION\n2\nTABLES\n0\nTABLE\n2\nLAYER\n" ++
        std.fmt.comptimePrint(layer, .{ "0", "0", "7" }) ++ std.fmt.comptimePrint(layer, .{ "On", "0", "7" }) ++
        std.fmt.comptimePrint(layer, .{ "On (hidden)", "0", "-7" }) ++ std.fmt.comptimePrint(layer, .{ "On (detail)", "1", "7" }) ++
        std.fmt.comptimePrint(layer, .{ "Off", "0", "-7" }) ++ std.fmt.comptimePrint(layer, .{ "On (component)", "0", "7" }) ++
        "0\nENDTAB\n0\nENDSEC\n";
    const line = "0\nLINE\n8\n{s}\n10\n0\n20\n0\n11\n1\n21\n1\n";
    const blocks = "0\nSECTION\n2\nBLOCKS\n0\nBLOCK\n8\n0\n2\nB1\n" ++ std.fmt.comptimePrint(line, .{"0"}) ++
        std.fmt.comptimePrint(line, .{"On (hidden)"}) ++ "0\nENDBLK\n8\n0\n0\nENDSEC\n";
    const ents = "0\nSECTION\n2\nENTITIES\n" ++ std.fmt.comptimePrint(line, .{"On"}) ++ std.fmt.comptimePrint(line, .{"On (hidden)"}) ++
        std.fmt.comptimePrint(line, .{"On (detail)"}) ++ std.fmt.comptimePrint(line, .{"Off"}) ++ "0\nINSERT\n8\nOn\n2\nB1\n10\n0\n20\n0\n" ++
        "0\nPOLYLINE\n8\nOn (detail)\n66\n1\n0\nVERTEX\n8\nOn (detail)\n10\n0\n20\n0\n0\nSEQEND\n8\nOn (detail)\n0\nENDSEC\n0\nEOF\n";
    const doc = tables ++ blocks ++ ents;
    const ours = try dropHiddenLayers(a, doc, true);
    try std.testing.expectEqual(@as(usize, 2), ours.hidden.layers);
    try std.testing.expectEqual(@as(usize, 4), ours.hidden.entities);
    try std.testing.expectEqual(@as(i64, 4), cntOf(&ours.hidden.types, "LINE") + cntOf(&ours.hidden.types, "POLYLINE"));
    try std.testing.expectEqual(@as(i64, 1), cntOf(&ours.hidden.types, "VERTEX"));
    try std.testing.expectEqual(@as(usize, 1), ours.hidden.off.len);
    try std.testing.expectEqualStrings("Off", ours.hidden.off[0]);
    try std.testing.expectEqualStrings("On (component)", ours.hidden.on[0]);
    const ref = try dropHiddenLayers(a, doc, false);
    try std.testing.expectEqual(@as(usize, 3), ref.hidden.layers);
    try std.testing.expectEqual(@as(usize, 5), ref.hidden.entities);
    try std.testing.expectEqual(@as(usize, 0), ref.hidden.off.len + ref.hidden.on.len);
    var aw: std.Io.Writer.Allocating = .init(a);
    try std.testing.expectEqual(@as(u8, 1), try runAudit(a, std.testing.io, &aw.writer, "ours.dxf", doc, null, null, .{ .check = true }));
    const out = aw.written();
    try std.testing.expect(std.mem.indexOf(u8, out, "entities model 3 blocks 1\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, out, "hidden layers 2 entities left out 4\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, out, "hidden FAIL layer Off is off and is not one of the export's off layers\n") != null);
    var lw: std.Io.Writer.Allocating = .init(a);
    _ = try runAudit(a, std.testing.io, &lw.writer, "ours.dxf", doc, null, null, .{ .only = "lw" });
    try std.testing.expect(std.mem.indexOf(u8, lw.written(), "stated 0 of 10\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, out, "check hidden_layers FAIL\n") != null);
    var jw: std.Io.Writer.Allocating = .init(a);
    _ = try runAudit(a, std.testing.io, &jw.writer, "ours.dxf", doc, "ref.dxf", doc, .{ .json = true });
    const j = try std.json.parseFromSliceLeaky(std.json.Value, a, jw.written(), .{});
    const h = j.object.get("hidden").?.object;
    try std.testing.expectEqualStrings("Off", h.get("off").?.array.items[0].string);
    try std.testing.expectEqual(@as(i64, 5), j.object.get("ref").?.object.get("hidden").?.object.get("entities").?.integer);
    const plain = try dropHiddenLayers(a, ents, true);
    try std.testing.expectEqual(@as(usize, 0), plain.hidden.layers);
    try std.testing.expectEqualStrings(ents, plain.text);
}

/// $EXTMIN and $EXTMAX from the header, x and y.
fn headerExtent(d: CDoc) ?[4]f64 {
    var r: [4]f64 = undefined;
    var found: u8 = 0;
    var inside = false;
    var cur: u8 = 0;
    for (d.pairs, 0..) |p, i| {
        if (p.code == 0 and std.mem.eql(u8, p.val, "SECTION")) {
            inside = i + 1 < d.pairs.len and std.mem.eql(u8, d.pairs[i + 1].val, "HEADER");
            continue;
        }
        if (p.code == 0 and std.mem.eql(u8, p.val, "ENDSEC")) inside = false;
        if (!inside) continue;
        if (p.code == 9) {
            cur = if (std.mem.eql(u8, p.val, "$EXTMIN")) 1 else if (std.mem.eql(u8, p.val, "$EXTMAX")) 2 else 0;
            continue;
        }
        if (cur == 0) continue;
        const base: usize = if (cur == 1) 0 else 2;
        if (p.code == 10) {
            r[base] = pyFloat(p.val) orelse return null;
            found |= @as(u8, 1) << @intCast(base);
        } else if (p.code == 20) {
            r[base + 1] = pyFloat(p.val) orelse return null;
            found |= @as(u8, 2) << @intCast(base);
        }
    }
    return if (found == 15) r else null;
}

/// The extent when each of its coordinates is a finite number, else null.
fn finiteExtent(e: ?[4]f64) ?[4]f64 {
    const v = e orelse return null;
    for (v) |x| if (!std.math.isFinite(x)) return null;
    return v;
}

/// True when the bytes read as a DXF: the first pair is `0` / `SECTION`.
fn looksLikeDxf(d: []const u8) bool {
    var it = std.mem.splitScalar(u8, d[0..@min(d.len, 256)], '\n');
    const c = it.next() orelse return false;
    const v = it.next() orelse return false;
    return std.mem.eql(u8, pyStrip(c), "0") and std.mem.eql(u8, pyStrip(v), "SECTION");
}

/// The deficit baseline: --deficit, else $VWX_DEFICIT_BASELINE, else null. Null allows no
/// shortfall. No baseline file is read unless a caller names it.
pub fn deficitPath(env: ?[]const u8, flag: ?[]const u8) ?[]const u8 {
    if (flag) |f| return f;
    return env;
}

pub fn cmdDxfTools(gpa: Allocator, io: Io, cmd: []const u8, path: []const u8, data: []const u8, args: *main.ArgIter, out: *Out, env_deficit: ?[]const u8) !u8 {
    var arena = std.heap.ArenaAllocator.init(gpa);
    defer arena.deinit();
    const a = arena.allocator();

    var o = Opts{};
    var second: ?[]const u8 = null;
    var ref_flag: ?[]const u8 = null;
    var deficit_flag: ?[]const u8 = null;
    var geom = true;
    var solid = true;
    var rows_side: ?bool = null;
    if (std.mem.eql(u8, cmd, "diff")) second = args.path();
    while (args.next()) |arg| {
        if (std.mem.eql(u8, arg, "--check")) {
            o.check = true;
        } else if (std.mem.eql(u8, arg, "--json") and std.mem.eql(u8, cmd, "audit")) {
            o.json = true;
        } else if (std.mem.startsWith(u8, arg, "--ref=") and std.mem.eql(u8, cmd, "audit")) {
            ref_flag = arg["--ref=".len..];
        } else if (std.mem.startsWith(u8, arg, "--only=") and std.mem.eql(u8, cmd, "audit")) {
            o.only = arg["--only=".len..];
        } else if (std.mem.startsWith(u8, arg, "--deficit=")) {
            deficit_flag = arg["--deficit=".len..];
        } else if (std.mem.eql(u8, arg, "--geom") and std.mem.eql(u8, cmd, "digests")) {
            solid = false;
        } else if (std.mem.eql(u8, arg, "--solid") and std.mem.eql(u8, cmd, "digests")) {
            geom = false;
        } else if (std.mem.startsWith(u8, arg, "--rows=") and std.mem.eql(u8, cmd, "digests")) {
            const side = arg["--rows=".len..];
            if (std.mem.eql(u8, side, "ours")) rows_side = true else if (std.mem.eql(u8, side, "ref")) rows_side = false else {
                eprint(io, "vwx-export: error: --rows takes ours or ref, not {s}\n", .{side});
                return usage(io);
            }
            solid = false;
        } else {
            eprint(io, "vwx-export: error: {s} does not take {s}\n", .{ cmd, arg });
            return usage(io);
        }
    }

    if (main.args_only) return 0;
    // `vwx-export audit <file.vwx>` exports the document as `vwx-export dxf` does by default, and audits that DXF.
    var ours_raw = data;
    var ours_name = path;
    var captured: ArrayList(u8) = .empty;
    if (std.mem.eql(u8, cmd, "audit") and !looksLikeDxf(data)) {
        var ebuf: [1 << 12]u8 = undefined;
        var eout = Out{ .io = io, .file = Io.File.stderr(), .buf = &ebuf };
        var opts = PointOptions{};
        const uh = try Header.parse(data);
        if (uh.unit()) |u| {
            opts.unit = u;
            opts.feet_inches = uh.feet_inches;
        }
        dxf_capture = &captured;
        defer dxf_capture = null;
        // The export's vwx-export/1 rows describe each object. `audit` reports on the DXF, so it
        // leaves them out of stderr; `vwx-export dxf` writes them.
        var rows: ArrayList(u8) = .empty;
        report_capture = &rows;
        defer report_capture = null;
        try cmdDxf(a, io, &eout, data, "(memory)", opts);
        eout.flush() catch {};
        ours_raw = captured.items;
        ours_name = try std.fmt.allocPrint(a, "{s} (exported)", .{path});
    }

    var aw: std.Io.Writer.Allocating = .init(a);
    const w = &aw.writer;
    var status: u8 = 0;
    const dpath = deficitPath(env_deficit, deficit_flag);
    if (std.mem.eql(u8, cmd, "diff")) {
        const text = try pyDecode(a, ours_raw);
        var rtext: ?[]const u8 = null;
        if (second) |p| {
            main.failed_path = p;
            rtext = try pyDecode(a, try Dir.cwd().readFileAlloc(io, p, a, .unlimited));
        }
        status = try runVisibleDiff(a, io, w, path, text, second, rtext, o.check, dpath);
    } else if (std.mem.eql(u8, cmd, "digests")) {
        const text = try pyDecode(a, ours_raw);
        var sha: [64]u8 = undefined;
        if (rows_side) |side_ours| {
            if (!geom) {
                eprint(io, "vwx-export: error: digests takes --rows with --geom only\n", .{});
                return usage(io);
            }
            try runGeomRows(a, w, (try dropHiddenLayers(a, text, side_ours)).text, &sha);
        } else if (geom) try runGeomDigest(a, w, path, text, &sha);
        if (solid) {
            if (try runSolidDigest(a, w, path, text, &sha) > 0) status = 1;
        }
    } else {
        var rraw: ?[]const u8 = null;
        if (ref_flag) |p| {
            main.failed_path = p;
            rraw = try Dir.cwd().readFileAlloc(io, p, a, .unlimited);
        }
        status = try runAudit(a, io, w, ours_name, ours_raw, ref_flag, rraw, .{ .check = o.check, .json = o.json, .only = o.only, .deficit = dpath });
    }
    try out.write(aw.written());
    return status;
}

/// Builds a node stream for the tests of the 3D-only plan projection.
pub const TestStream = struct {
    buf: std.ArrayList(u8) = .empty,

    pub const gpa = std.testing.allocator;

    pub fn deinit(self: *TestStream) void {
        self.buf.deinit(gpa);
    }
    pub fn node(self: *TestStream, size: usize, td: u8) !usize {
        const off = self.buf.items.len;
        try self.buf.appendNTimes(gpa, 0, size);
        std.mem.writeInt(u32, self.buf.items[off..][0..4], @intCast(size), .little);
        self.buf.items[off + 25] = td;
        return off;
    }
    pub fn put(self: *TestStream, at: usize, v: f64) void {
        std.mem.writeInt(u64, self.buf.items[at..][0..8], @bitCast(v), .little);
    }
    pub fn end(self: *TestStream) !void {
        _ = try self.node(min_node_size, 0);
    }
    /// An extrude node (td24) with the identity matrix and translation `t`. Its children follow.
    pub fn extrude(self: *TestStream, t: [3]f64) !usize {
        const off = try self.node(300, extrude_node);
        for (0..3) |i| self.put(off + 204 + 32 * i, 1);
        for (t, 0..) |x, i| self.put(off + 276 + 8 * i, x);
        return off;
    }
    /// A two-row `42` lattice: column `c` runs from `bottom[c]` to `bottom[c] + d`.
    pub fn lattice(self: *TestStream, bottom: []const [3]f64, d: [3]f64) !usize {
        const n = 2 * bottom.len;
        const off = try self.node(114 + 24 * n, lattice_node);
        std.mem.writeInt(u16, self.buf.items[off + 108 ..][0..2], @intCast(bottom.len), .little);
        std.mem.writeInt(u16, self.buf.items[off + 110 ..][0..2], 2, .little);
        std.mem.writeInt(u16, self.buf.items[off + 112 ..][0..2], @intCast(n), .little);
        for (bottom, 0..) |p, c| for (0..3) |i| {
            self.put(off + 114 + 48 * c + 8 * i, p[i]);
            self.put(off + 114 + 48 * c + 24 + 8 * i, p[i] + d[i]);
        };
        return off;
    }
    /// A closed polyline node (td21): each vertex is `(x, y, type)`.
    pub fn profile(self: *TestStream, v: []const [3]f64) !usize {
        const off = try self.node(144 + 36 * v.len, 21);
        std.mem.writeInt(u16, self.buf.items[off + 142 ..][0..2], @intCast(v.len), .little);
        for (v, 0..) |q, i| {
            const at = off + 144 + 36 * i;
            self.put(at, q[1]);
            self.put(at + 8, q[0]);
            self.buf.items[at + 16] = 0x80;
            self.buf.items[at + 17] = @intFromFloat(q[2]);
        }
        return off;
    }
    /// A 3D polygon (td25) with bit 0 of its closed byte at `+141` set, so three or more points close.
    pub fn qpoly(self: *TestStream, pts: []const [3]f64) !usize {
        const off = try self.node(210 + 24 * pts.len, 25);
        self.buf.items[off + 141] = 1;
        std.mem.writeInt(u16, self.buf.items[off + 208 ..][0..2], @intCast(pts.len), .little);
        for (pts, 0..) |p, j| for (0..3) |i| self.put(off + 210 + 24 * j + 8 * i, p[i]);
        return off;
    }
};

/// A drain symbol's two extrusions as one 3D-only definition with ref `ref`: the channel
/// seen edge-on and the grate plate, here a plain `plate_w` x 200 mm rectangle at the
/// definition origin. Both hold pen 0x0101 and weight 2 unless the plate's are set. `r`
/// places both solids after their own matrices, and `plate_r` places the plate alone. Without
/// `channel` or `plate` that solid is left out. An instance of the definition with the identity matrix follows it.
pub const TestDrain = struct {
    ref: u16 = 7,
    r: [9]f64 = .{ 1, 0, 0, 0, 1, 0, 0, 0, 1 },
    plate_r: [9]f64 = .{ 1, 0, 0, 0, 1, 0, 0, 0, 1 },
    plate_t: [3]f64 = .{ 0, 0, 235 },
    plate_w: f64 = 1000,
    plate_pen: u16 = 0x0101,
    plate_lw: u16 = 2,
    plate_reversed: bool = false,
    plate_first: bool = false,
    channel: bool = true,
    plate: bool = true,
    /// Added to the translation of both extrusions, in native units.
    shift: [3]f64 = .{ 0, 0, 0 },

    pub fn style(s: *TestStream, off: usize, pen: u16, lw: u16) void {
        std.mem.writeInt(u16, s.buf.items[off + 0x54 ..][0..2], lw, .little);
        std.mem.writeInt(u16, s.buf.items[off + 0x5a ..][0..2], pen, .little);
    }
    pub fn place(d: TestDrain, s: *TestStream, ex: usize, m: [9]f64, t: [3]f64) void {
        for (m, 0..) |x, i| s.put(ex + 204 + 8 * i, x);
        for (t, 0..) |x, i| s.put(ex + 276 + 8 * i, x + d.shift[i]);
    }
    pub fn addChannel(d: TestDrain, s: *TestStream) !void {
        const v = [_][3]f64{ .{ -3288.215594, 96.016632, 0 }, .{ -3218, 25.801037, 4 }, .{ -3147.784406, 96.016632, 0 }, .{ -3147.784406, 234.581313, 0 }, .{ -3118, 235, 0 }, .{ -3118, 0, 0 }, .{ -3318, 0, 0 }, .{ -3318, 235, 0 }, .{ -3288.215594, 235, 0 } };
        const ex = try s.extrude(.{ 0, 0, 0 });
        d.place(s, ex, testMul(.{ 0, -1, 0, 0, 0, 1, -1, 0, 0 }, d.r), testPlace(d.r, .{ 0, 0, 0 }, .{ 1000, -3118, -250 }));
        style(s, ex, 0x0101, 2);
        var bottom: [v.len][3]f64 = undefined;
        for (v, 0..) |q, i| bottom[i] = .{ q[0], q[1], 0 };
        _ = try s.lattice(&bottom, .{ 0, 0, 1000 });
        style(s, try s.profile(&v), 0x0101, 2);
        try s.end();
    }
    pub fn addPlate(d: TestDrain, s: *TestStream) !void {
        const w = d.plate_w;
        const fwd = [_][3]f64{ .{ 0, 0, 0 }, .{ w, 0, 0 }, .{ w, 200, 0 }, .{ 0, 200, 0 } };
        const rev = [_][3]f64{ .{ 0, 200, 0 }, .{ w, 200, 0 }, .{ w, 0, 0 }, .{ 0, 0, 0 } };
        const v = if (d.plate_reversed) rev else fwd;
        const m = testMul(d.plate_r, d.r);
        const ex = try s.extrude(.{ 0, 0, 0 });
        d.place(s, ex, m, testPlace(d.r, .{ 0, 0, 0 }, d.plate_t));
        style(s, ex, d.plate_pen, d.plate_lw);
        _ = try s.lattice(&v, .{ 0, 0, 15 });
        style(s, try s.profile(&v), d.plate_pen, d.plate_lw);
        try s.end();
    }
    pub fn add(d: TestDrain, s: *TestStream) !usize {
        const def = try s.node(min_node_size, 16);
        std.mem.writeInt(u16, s.buf.items[def + 0x1a ..][0..2], d.ref, .little);
        if (d.plate_first and d.plate) try d.addPlate(s);
        if (d.channel) try d.addChannel(s);
        if (!d.plate_first and d.plate) try d.addPlate(s);
        try s.end();
        const inst = try s.node(280, 15);
        std.mem.writeInt(u32, s.buf.items[inst + 142 ..][0..4], d.ref, .little);
        for ([9]f64{ 1, 0, 0, 0, 1, 0, 0, 0, 1 }, 0..) |x, i| s.put(inst + 150 + 8 * i, x);
        return def;
    }
};

/// The LINE records of `text`, each as its group 10, 20, 11 and 21 values.
fn testLines(text: []const u8, out: *std.ArrayList([4]f64)) !void {
    var at: usize = 0;
    while (std.mem.indexOfPos(u8, text, at, "0\nLINE\n")) |i| {
        at = i + 7;
        // The record ends at the next group code 0. Codes and values alternate by line.
        var end = at;
        var it = std.mem.splitScalar(u8, text[at..], '\n');
        while (it.next()) |c| {
            if (std.mem.eql(u8, c, "0")) break;
            const v = it.next() orelse break;
            end += c.len + v.len + 2;
        }
        const rec = text[at..end];
        try out.append(std.testing.allocator, .{ try testGroup(rec, "10"), try testGroup(rec, "20"), try testGroup(rec, "11"), try testGroup(rec, "21") });
    }
}

/// Emit the definitions `defs` in turn, as blocks `0..`, each through its own `emitDefinition`
/// walk with unit factor `k`. `lines[i]` and `polylines[i]` count what definition `i` writes.
pub fn testEmitDefs(s: *TestStream, defs: []const usize, k: f64, lines: []std.ArrayList([4]f64), polylines: []usize) !void {
    const a = std.testing.allocator;
    var tree = try parseTree(a, s.buf.items);
    defer testFreeTree(&tree);
    var tw = TestWalk.init();
    defer tw.deinit();
    var blocks: [4]BlockDef = undefined;
    var edges = std.ArrayList(Edge).empty;
    defer edges.deinit(a);
    for (defs, 0..) |d, bi| {
        const addr: u64 = 0x100 * (bi + 1);
        try tw.def_offs.put(addr, d);
        blocks[bi] = .{ .addr = addr };
        var it = tree.children(tree.by_off.get(d).?);
        while (it.next_()) |ci| try edges.append(a, .{ .owner = addr, .off = tree.off[ci], .td = tree.td[ci], .size = std.mem.readInt(u32, s.buf.items[tree.off[ci]..][0..4], .little) });
    }
    try assignPlanModes(a, blocks[0..defs.len], &tw.def_offs, &tree, s.buf.items, 1, &tw.plan);
    for (0..defs.len) |bi| {
        try std.testing.expectEqual(PlanMode.plan, blocks[bi].plan_mode);
        var ctx = tw.walk(s.buf.items, &tree, edges.items, blocks[0..defs.len]);
        ctx.cur_block = bi;
        ctx.k = k;
        var out: std.Io.Writer.Allocating = .init(a);
        defer out.deinit();
        _ = try emitDefinition(&out.writer, &ctx, blocks[bi].addr, 0, false, false, 0);
        try testLines(out.written(), &lines[bi]);
        polylines[bi] = std.mem.count(u8, out.written(), "0\nPOLYLINE\n");
    }
}

/// Whether `lines` holds the segment from (x0, y0) to (x1, y1), in either direction, to 1e-6.
fn testHasLine(lines: []const [4]f64, x0: f64, y0: f64, x1: f64, y1: f64) bool {
    for (lines) |l| {
        const fwd = @abs(l[0] - x0) < 1e-6 and @abs(l[1] - y0) < 1e-6 and @abs(l[2] - x1) < 1e-6 and @abs(l[3] - y1) < 1e-6;
        const rev = @abs(l[0] - x1) < 1e-6 and @abs(l[1] - y1) < 1e-6 and @abs(l[2] - x0) < 1e-6 and @abs(l[3] - y0) < 1e-6;
        if (fwd or rev) return true;
    }
    return false;
}

test "emitDefinition: a plan LINE that another solid's polyline edge covers in the same pen and weight is left out" {
    const a = std.testing.allocator;
    const rz = testRot(2, 0.7);
    const Case = struct { name: []const u8, d: TestDrain, lines: usize, polylines: usize = 1, k: f64 = 1 };
    const cases = [_]Case{
        // A drain symbol. The channel's 2 end segments and its side lines at y 0 and 200
        // lie on the plate's 4 edges, in the reverse direction.
        .{ .name = "drain", .d = .{}, .lines = 9 },
        .{ .name = "plate first", .d = .{ .plate_first = true }, .lines = 9 },
        .{ .name = "plate edges reversed", .d = .{ .plate_reversed = true }, .lines = 9 },
        // Both solids rotated in plan: the projected segments still coincide.
        .{ .name = "rotated in plan", .d = .{ .r = rz }, .lines = 9 },
        // Ends 1e-7 mm apart print equal at 6 decimals.
        .{ .name = "plate 1e-7 mm away", .d = .{ .plate_t = .{ 0, 1e-7, 235 } }, .lines = 9 },
        // Nearby distinct segments: 0.001 mm apart.
        .{ .name = "plate 1e-3 mm away", .d = .{ .plate_t = .{ 0, 1e-3, 235 } }, .lines = 13 },
        // The whole definition 1e9 mm from the origin, at negative x and y.
        .{ .name = "translated", .d = .{ .shift = .{ -1e9, -1e9, 0 } }, .lines = 9 },
        .{ .name = "translated, plate 1e-3 mm away", .d = .{ .shift = .{ -1e9, -1e9, 0 }, .plate_t = .{ 0, 1e-3, 235 } }, .lines = 13 },
        .{ .name = "translated +, plate 1e-3 mm away", .d = .{ .shift = .{ 1e9, 1e9, 0 }, .plate_t = .{ 0, 1e-3, 235 } }, .lines = 13 },
        // In inches the 1e-7 offset is 2.54e-6 mm and prints as 0.000003.
        .{ .name = "inches", .d = .{}, .lines = 9, .k = 25.4 },
        .{ .name = "inches, plate 1e-7 away", .d = .{ .plate_t = .{ 0, 1e-7, 235 } }, .lines = 13, .k = 25.4 },
        // A plate of half the length covers the end segment at x 0 alone. Its edges at y 0 and
        // 200 overlap half of the side lines, and the side lines are written.
        .{ .name = "partial overlap", .d = .{ .plate_w = 500 }, .lines = 12 },
        .{ .name = "other pen", .d = .{ .plate_pen = 0x0102 }, .lines = 13 },
        .{ .name = "other weight", .d = .{ .plate_lw = 7 }, .lines = 13 },
        // The plate tilted about x alone moves in plan. Its prism writes the bottom face at
        // y 0..196.95, the top face 2.61 mm lower and 4 side lines. Only the bottom edge at
        // y 0 lies on a channel line. 12 channel lines and 4 plate lines remain.
        .{ .name = "plate tilted", .d = .{ .plate_r = testRot(0, 0.175), .plate_t = .{ 0, 0, 0 } }, .lines = 16, .polylines = 2 },
        .{ .name = "channel alone", .d = .{ .plate = false }, .lines = 13, .polylines = 0 },
    };
    for (cases) |cs| {
        var s = TestStream{};
        defer s.deinit();
        const def = try cs.d.add(&s);
        try s.end();
        var lines = [1]std.ArrayList([4]f64){.empty};
        defer lines[0].deinit(a);
        var polys = [1]usize{0};
        testEmitDefs(&s, &.{def}, cs.k, &lines, &polys) catch |err| {
            std.debug.print("case {s}\n", .{cs.name});
            return err;
        };
        const got = lines[0].items;
        std.testing.expectEqual(cs.lines, got.len) catch |err| {
            std.debug.print("case {s}: {d} LINE {any}\n", .{ cs.name, got.len, got });
            return err;
        };
        try std.testing.expectEqual(cs.polylines, polys[0]);
        // The 7 facet lines and the 2 trough corner lines are always written, along x for
        // the unrotated cases.
        if (std.meta.eql(cs.d.r, (TestDrain{}).r) and cs.k == 1) {
            const sx = cs.d.shift[0];
            const sy = cs.d.shift[1];
            for ([_]f64{ 29.784406, 35.129250, 50.350077, 73.129655, 100, 126.870345, 149.649923, 164.870750, 170.215594 }) |y| {
                std.testing.expect(testHasLine(got, 1000 + sx, y + sy, sx, y + sy)) catch |err| {
                    std.debug.print("case {s}: no line at y {d}\n", .{ cs.name, y });
                    return err;
                };
            }
        }
        if (std.mem.eql(u8, cs.name, "plate tilted")) {
            try std.testing.expect(!testHasLine(got, 1000, 0, 0, 0));
            try std.testing.expect(testHasLine(got, 1000, 200, 0, 200));
            try std.testing.expect(testHasLine(got, 0, 0, 0, 200));
            try std.testing.expect(testHasLine(got, 1000, 0, 1000, 200));
        }
    }
}

test "emitDefinition: each definition holds its own plan cover, so a nested definition's edges never cover its parent's lines" {
    const a = std.testing.allocator;
    var s = TestStream{};
    defer s.deinit();
    // Definition 8 holds the plate alone. Definition 7 holds the channel and an instance of 8 at
    // its origin, so the plate's INSERT lies on the channel's 4 boundary lines in the drawing.
    const child = try (TestDrain{ .ref = 8, .channel = false }).add(&s);
    const parent = try (TestDrain{ .ref = 7, .plate = false }).add(&s);
    try s.end();
    var lines = [2]std.ArrayList([4]f64){ .empty, .empty };
    defer for (&lines) |*l| l.deinit(a);
    var polys = [2]usize{ 0, 0 };
    try testEmitDefs(&s, &.{ child, parent }, 1, &lines, &polys);
    try std.testing.expectEqual(@as(usize, 0), lines[0].items.len);
    try std.testing.expectEqual(@as(usize, 1), polys[0]);
    try std.testing.expectEqual(@as(usize, 13), lines[1].items.len);
    try std.testing.expectEqual(@as(usize, 0), polys[1]);
}

/// The DXF text of one definition walk over a hybrid fixture, and the number of LWPOLYLINEs in it.
/// The fixture is a reference list, then a root of type `root_td` that holds one genuine 2D
/// polyline and one node of type `body` with ref 1. The body holds a closed profile. `walk` picks
/// `emitDefinition` over the owner graph, `emitContainerDefinition` over the containment tree or
/// `emitPluginDefinition` over the containment tree.
pub fn testBodyWalk(body: u8, walk: enum { owner_graph, container, plugin }, declined: *[2]usize) !usize {
    const a = std.testing.allocator;
    var s = TestStream{};
    defer s.deinit();
    // A reference list whose ref 1 is address 0x500. `addrOf` reads entry r at +84 + 12 r.
    const rl = try s.node(84 + 12 * 3, 33);
    std.mem.writeInt(u64, s.buf.items[rl + 84 + 12 ..][0..8], 0x500, .little);
    try s.end();
    const root_td: u8 = switch (walk) {
        .owner_graph => 16,
        .container => 11,
        .plugin => parametric_node,
    };
    const root = try s.node(if (root_td == parametric_node) 336 else min_node_size, root_td);
    const genuine = try s.profile(&.{ .{ 0, 0, 0 }, .{ 100, 0, 0 }, .{ 100, 50, 0 }, .{ 0, 50, 0 } });
    const b = try s.node(if (body == extrude_node) 300 else min_node_size, body);
    std.mem.writeInt(u16, s.buf.items[b + 0x1a ..][0..2], 1, .little);
    // A sweep's profile, in the sweep's own frame: 325 × 570 mm, as in the Flute definitions.
    const prof = try s.profile(&.{ .{ -922, 609.6, 0 }, .{ -596.9, 609.6, 0 }, .{ -596.9, 1179.1, 0 }, .{ -922, 1179.1, 0 } });
    try s.end();
    try s.end();
    var tree = try parseTree(a, s.buf.items);
    defer testFreeTree(&tree);
    var tw = TestWalk.init();
    defer tw.deinit();
    var blocks = [1]BlockDef{.{ .addr = 0x100 }};
    const size = struct {
        pub fn of(buf: []const u8, off: usize) usize {
            return std.mem.readInt(u32, buf[off..][0..4], .little);
        }
    };
    const edges = [_]Edge{
        .{ .owner = 0x100, .off = genuine, .td = 21, .size = size.of(s.buf.items, genuine) },
        .{ .owner = 0x100, .off = b, .td = body, .size = size.of(s.buf.items, b) },
        .{ .owner = 0x500, .off = prof, .td = 21, .size = size.of(s.buf.items, prof) },
    };
    var ctx = tw.walk(s.buf.items, &tree, &edges, &blocks);
    ctx.ref_off = rl;
    ctx.ref_entries = 3;
    var out: std.Io.Writer.Allocating = .init(a);
    defer out.deinit();
    _ = switch (walk) {
        .owner_graph => try emitDefinition(&out.writer, &ctx, 0x100, 0, false, false, 0),
        .container => try emitContainerDefinition(&out.writer, &ctx, root, 0, 0),
        .plugin => try emitPluginDefinition(&out.writer, &ctx, root, 0, 0),
    };
    declined.* = .{ tw.counts[6], tw.counts[15] };
    // The genuine polyline spans x 0 … 100. The profile would add x -922.
    if (std.mem.indexOf(u8, out.written(), "\n-922.000000\n") != null) return error.ProfileWritten;
    return std.mem.count(u8, out.written(), "0\nLWPOLYLINE\n");
}

/// Export the definitions of `defs` with `testInstanceDefs`, one block per definition at address
/// 0x100 (i + 1), and count the INSERTs and POLYLINEs that `emitDefinition` writes in each block.
/// `emit` limits the emitted blocks to the first ones.
pub fn testExportDefs(defs: []const []const TestKid, emit: usize, inserts: []usize, polylines: []usize, plan: *PlanStats) !?usize {
    const a = std.testing.allocator;
    const n = defs.len;
    var s = TestStream{};
    defer s.deinit();
    const offs = try a.alloc(usize, n);
    defer a.free(offs);
    try testInstanceDefs(&s, defs, offs);
    try s.end();
    var tree = try parseTree(a, s.buf.items);
    defer testFreeTree(&tree);
    const ref_off = s.buf.items.len - 84;
    try s.buf.appendNTimes(a, 0, 12 * (n + 1));
    var tw = TestWalk.init();
    defer tw.deinit();
    const blocks = try a.alloc(BlockDef, n);
    defer a.free(blocks);
    var edges = std.ArrayList(Edge).empty;
    defer edges.deinit(a);
    for (offs, 0..) |d, i| {
        blocks[i] = .{ .addr = 0x100 * (i + 1) };
        std.mem.writeInt(u64, s.buf.items[ref_off + 84 + 12 * (i + 1) ..][0..8], blocks[i].addr, .little);
        try tw.def_offs.put(blocks[i].addr, d);
        try tw.by_addr.put(blocks[i].addr, i);
        var it = tree.children(tree.by_off.get(d).?);
        while (it.next_()) |ci| {
            var e = treeEdge(&tree, s.buf.items, ci);
            e.owner = blocks[i].addr;
            try edges.append(a, e);
        }
    }
    try assignPlanModes(a, blocks, &tw.def_offs, &tree, s.buf.items, 1, &tw.plan);
    var ctx = tw.walk(s.buf.items, &tree, edges.items, blocks);
    ctx.ref_off = ref_off;
    ctx.ref_entries = n + 1;
    for (0..emit) |i| {
        ctx.cur_block = i;
        var out: std.Io.Writer.Allocating = .init(a);
        defer out.deinit();
        _ = try emitDefinition(&out.writer, &ctx, blocks[i].addr, 0, false, false, 0);
        inserts[i] = std.mem.count(u8, out.written(), "0\nINSERT\n");
        polylines[i] = std.mem.count(u8, out.written(), "0\nPOLYLINE\n");
    }
    plan.* = tw.plan;
    return try insertCycle(a, n, tw.placements.items);
}

/// A child of a `testInstanceDefs` definition.
pub const TestKid = union(enum) { solid, grouped_solid, two_d, td17, plugin, plugin_solid, plugin_2d, inst: u32 };

/// Symbol definitions with references 1, 2, ... in order, each holding `kids`. A `solid` is a
/// qPoly, `grouped_solid` a qPoly in a nib-1 group, `two_d` a td5, `td17` a td17 leaf,
/// `plugin` an empty plug-in, `plugin_solid` a plug-in holding a qPoly, `plugin_2d` a plug-in
/// holding a td5, and `inst` a td15 whose `+142` holds the reference. Returns the offset of each definition.
pub fn testInstanceDefs(s: *TestStream, defs: []const []const TestKid, out: []usize) !void {
    const sq = [_][3]f64{ .{ 0, 0, 0 }, .{ 40, 0, 0 }, .{ 40, 30, 0 } };
    for (defs, 0..) |kids, r| {
        out[r] = try s.node(min_node_size, 16);
        std.mem.writeInt(u16, s.buf.items[out[r] + 0x1a ..][0..2], @intCast(r + 1), .little);
        for (kids) |kid| switch (kid) {
            .solid => _ = try s.qpoly(&sq),
            .grouped_solid => {
                const g = try s.node(min_node_size, 11);
                s.buf.items[g + 0x2f] = 1;
                _ = try s.qpoly(&sq);
                try s.end();
            },
            .two_d => _ = try s.node(188, 5),
            .td17 => _ = try s.node(min_node_size, 17),
            .plugin, .plugin_solid, .plugin_2d => {
                _ = try s.node(min_node_size, parametric_node);
                if (kid == .plugin_solid) _ = try s.qpoly(&sq);
                if (kid == .plugin_2d) _ = try s.node(188, 5);
                try s.end();
            },
            .inst => |ref| {
                const i = try s.node(280, 15);
                std.mem.writeInt(u32, s.buf.items[i + 142 ..][0..4], ref, .little);
                for ([9]f64{ 1, 0, 0, 0, 1, 0, 0, 0, 1 }, 0..) |x, j| s.put(i + 150 + 8 * j, x);
            },
        };
        try s.end();
    }
}

pub fn testFreeTree(tree: *Tree) void {
    treeDeinit(tree, std.testing.allocator);
}

/// `readMultiPrism` on the extrusion at `off` of `s`, with `k` 1.
pub fn testMultiPrism(a: Allocator, s: []const u8, off: usize, why: *PrismDecline) !?[]CsgShell {
    var tree = try parseTree(a, s);
    defer testFreeTree(&tree);
    return readMultiPrism(a, s, &tree, off, 1, why);
}

pub const test_tri = [_][3]f64{ .{ 0, 0, 0 }, .{ 1, 0, 0 }, .{ 0, 1, 0 } };

/// Two halves of a 30 mm square around a 10 mm square hole. The right half runs
/// clockwise.
const test_left = [_][3]f64{ .{ 0, 0, 0 }, .{ 15, 0, 0 }, .{ 15, 10, 0 }, .{ 10, 10, 0 }, .{ 10, 20, 0 }, .{ 15, 20, 0 }, .{ 15, 30, 0 }, .{ 0, 30, 0 } };

const test_right_cw = [_][3]f64{ .{ 15, 10, 0 }, .{ 20, 10, 0 }, .{ 20, 20, 0 }, .{ 15, 20, 0 }, .{ 15, 30, 0 }, .{ 30, 30, 0 }, .{ 30, 0, 0 }, .{ 15, 0, 0 } };

test "readMultiPrism: two pieces around a hole give one shell with one hole loop, either winding" {
    const a = std.testing.allocator;
    var s = TestStream{};
    defer s.deinit();
    const ex = try s.extrude(.{ 0, 0, 0 });
    _ = try s.profile(&test_tri);
    _ = try s.lattice(&test_left, .{ 0, 0, 2 });
    _ = try s.lattice(&test_right_cw, .{ 0, 0, 2 });
    _ = try s.profile(&test_tri);
    try s.end();
    var why: PrismDecline = undefined;
    const shells = (try testMultiPrism(a, s.buf.items, ex, &why)).?;
    defer freeCsg(a, shells);
    try std.testing.expectEqual(@as(usize, 1), shells.len);
    const fs = shells[0].fs;
    // The cut edges at x 15 are dropped. The outer loop keeps 6 points and the hole 6.
    try std.testing.expectEqual(@as(usize, 2 * 12), shells[0].v.len);
    try std.testing.expectEqual(@as(usize, 2), fs.loops(0)[1] - fs.loops(0)[0]);
    try std.testing.expectEqual(@as(usize, 2 + 12), fs.count());
    try std.testing.expectApproxEqAbs(@as(f64, (900 - 100) * 2), fs.volume, 1e-9);
}

test "readMultiPrism: malformed, open, crossing, unmatched and excessive owners are declined with their cause" {
    const a = std.testing.allocator;
    const nan = std.math.nan(f64);
    const sq = [_][3]f64{ .{ 0, 0, 0 }, .{ 10, 0, 0 }, .{ 10, 10, 0 }, .{ 0, 10, 0 } };
    const Case = struct { PrismDecline, []const u8 };
    const cases = [_]Case{
        .{ .lattice_first, "a lattice before any profile" },
        .{ .not_two_rows, "a lattice of three rows" },
        .{ .bad_size, "a column count that disagrees with the point count" },
        .{ .nonfinite, "a NaN bottom point" },
        .{ .nonfinite, "a NaN matrix entry" },
        .{ .uneven_levels, "three lattices in two levels" },
        .{ .not_planar, "a second piece one mm higher" },
        .{ .degenerate, "a piece of collinear points" },
        .{ .open_region, "one square given twice from different first points" },
        .{ .crossing_region, "two overlapping squares" },
        .{ .unmatched_holes, "a hole loop without a latticeless profile" },
        .{ .excessive, "more than max_multi_lattices lattices" },
    };
    for (cases, 0..) |case, n| {
        var s = TestStream{};
        defer s.deinit();
        const ex = try s.extrude(.{ 0, 0, 0 });
        if (n != 0) _ = try s.profile(&test_tri);
        switch (n) {
            0 => {
                _ = try s.lattice(&sq, .{ 0, 0, 1 });
                _ = try s.lattice(&sq, .{ 0, 0, 1 });
            },
            1, 2 => {
                _ = try s.lattice(&sq, .{ 0, 0, 1 });
                const lo = try s.lattice(&sq, .{ 0, 0, 1 });
                if (n == 1) std.mem.writeInt(u16, s.buf.items[lo + 110 ..][0..2], 3, .little);
                if (n == 2) std.mem.writeInt(u16, s.buf.items[lo + 108 ..][0..2], 3, .little);
            },
            3 => {
                _ = try s.lattice(&sq, .{ 0, 0, 1 });
                _ = try s.lattice(&.{ .{ 20, 0, 0 }, .{ 30, 0, 0 }, .{ 30, nan, 0 } }, .{ 0, 0, 1 });
            },
            4 => {
                s.put(ex + 204 + 8 * 3, nan);
                _ = try s.lattice(&sq, .{ 0, 0, 1 });
                _ = try s.lattice(&.{ .{ 20, 0, 0 }, .{ 30, 0, 0 }, .{ 30, 10, 0 } }, .{ 0, 0, 1 });
            },
            5 => {
                _ = try s.lattice(&sq, .{ 0, 0, 1 });
                _ = try s.lattice(&sq, .{ 0, 0, 1 });
                _ = try s.lattice(&.{ .{ 20, 0, 0 }, .{ 30, 0, 0 }, .{ 30, 10, 0 } }, .{ 0, 0, 1 });
            },
            6 => {
                _ = try s.lattice(&sq, .{ 0, 0, 1 });
                _ = try s.lattice(&.{ .{ 20, 0, 1 }, .{ 30, 0, 1 }, .{ 30, 10, 1 } }, .{ 0, 0, 1 });
            },
            7 => {
                _ = try s.lattice(&sq, .{ 0, 0, 1 });
                _ = try s.lattice(&.{ .{ 20, 0, 0 }, .{ 30, 0, 0 }, .{ 40, 0, 0 } }, .{ 0, 0, 1 });
            },
            8 => {
                _ = try s.lattice(&sq, .{ 0, 0, 1 });
                _ = try s.lattice(&.{ .{ 10, 0, 0 }, .{ 10, 10, 0 }, .{ 0, 10, 0 }, .{ 0, 0, 0 } }, .{ 0, 0, 1 });
            },
            9 => {
                _ = try s.lattice(&sq, .{ 0, 0, 1 });
                _ = try s.lattice(&.{ .{ 5, 5, 0 }, .{ 15, 5, 0 }, .{ 15, 15, 0 }, .{ 5, 15, 0 } }, .{ 0, 0, 1 });
            },
            10 => {
                _ = try s.lattice(&test_left, .{ 0, 0, 1 });
                _ = try s.lattice(&test_right_cw, .{ 0, 0, 1 });
            },
            11 => for (0..max_multi_lattices + 1) |_| {
                _ = try s.lattice(&sq, .{ 0, 0, 1 });
            },
            else => unreachable,
        }
        try s.end();
        var why: PrismDecline = .several_lattices;
        const got = try testMultiPrism(a, s.buf.items, ex, &why);
        if (got) |shells| freeCsg(a, shells);
        std.testing.expect(got == null and why == case[0]) catch |e| {
            std.debug.print("case {d} ({s}): expected {s}, got {s}\n", .{ n, case[1], @tagName(case[0]), if (got == null) @tagName(why) else "shells" });
            return e;
        };
    }
}

fn testMultiPrismAlloc(a: Allocator, s: []const u8, tree: *const Tree, off: usize) !void {
    var why: PrismDecline = undefined;
    if (try readMultiPrism(a, s, tree, off, 1, &why)) |shells| freeCsg(a, shells);
}

test "readMultiPrism: each allocation failure returns OutOfMemory and frees what was taken" {
    var s = TestStream{};
    defer s.deinit();
    const ex = try s.extrude(.{ 0, 0, 0 });
    _ = try s.profile(&test_tri);
    _ = try s.lattice(&test_left, .{ 0, 0, 2 });
    _ = try s.lattice(&test_right_cw, .{ 0, 0, 2 });
    _ = try s.profile(&test_tri);
    _ = try s.profile(&test_tri);
    _ = try s.lattice(&.{ .{ 40, 0, 0 }, .{ 50, 0, 0 }, .{ 50, 10, 0 } }, .{ 0, 0, 2 });
    try s.end();
    var tree = try parseTree(std.testing.allocator, s.buf.items);
    defer testFreeTree(&tree);
    try std.testing.checkAllAllocationFailures(std.testing.allocator, testMultiPrismAlloc, .{ s.buf.items, &tree, ex });
}

/// Rotation matrices in the stream's row form: row i is the image of local axis i.
pub fn testRot(axis: u2, rad: f64) [9]f64 {
    const c = @cos(rad);
    const s = @sin(rad);
    return switch (axis) {
        0 => .{ 1, 0, 0, 0, c, s, 0, -s, c },
        1 => .{ c, 0, -s, 0, 1, 0, s, 0, c },
        else => .{ c, s, 0, -s, c, 0, 0, 0, 1 },
    };
}

/// `a` then `b` in the row form: p a b.
pub fn testMul(a: [9]f64, b: [9]f64) [9]f64 {
    var m: [9]f64 = undefined;
    for (0..3) |r| for (0..3) |c| {
        m[3 * r + c] = a[3 * r] * b[c] + a[3 * r + 1] * b[3 + c] + a[3 * r + 2] * b[6 + c];
    };
    return m;
}

/// The native placement of `p`: p M + t.
pub fn testPlace(m: [9]f64, t: [3]f64, p: [3]f64) [3]f64 {
    var q: [3]f64 = undefined;
    for (0..3) |c| q[c] = p[0] * m[c] + p[1] * m[3 + c] + p[2] * m[6 + c] + t[c];
    return q;
}

/// Group code `code` of the first record in `text`, as a number.
pub fn testGroup(text: []const u8, code: []const u8) !f64 {
    var it = std.mem.splitScalar(u8, text, '\n');
    while (it.next()) |c| {
        const v = it.next() orelse break;
        if (std.mem.eql(u8, c, code)) return std.fmt.parseFloat(f64, v);
    }
    return error.TestGroupMissing;
}

/// Where the INSERT written in `text` puts block point `p`, by the DXF rules alone: scale by
/// 41/42/43, rotate by 50 about z, add 10/20/30, then map the OCS of 210/220/230 to WCS. The
/// OCS basis is rebuilt here with the arbitrary-axis formulas written out, not with
/// `arbitraryAxis`.
pub fn testDxfPoint(text: []const u8, p: [3]f64) ![3]f64 {
    const n0 = [3]f64{ try testGroup(text, "210"), try testGroup(text, "220"), try testGroup(text, "230") };
    const l = @sqrt(n0[0] * n0[0] + n0[1] * n0[1] + n0[2] * n0[2]);
    const n = [3]f64{ n0[0] / l, n0[1] / l, n0[2] / l };
    var ax = if (@abs(n[0]) < 1.0 / 64.0 and @abs(n[1]) < 1.0 / 64.0)
        [3]f64{ n[2], 0, -n[0] }
    else
        [3]f64{ -n[1], n[0], 0 };
    const la = @sqrt(ax[0] * ax[0] + ax[1] * ax[1] + ax[2] * ax[2]);
    for (&ax) |*v| v.* /= la;
    const ay = [3]f64{ n[1] * ax[2] - n[2] * ax[1], n[2] * ax[0] - n[0] * ax[2], n[0] * ax[1] - n[1] * ax[0] };
    const sx = try testGroup(text, "41") * p[0];
    const sy = try testGroup(text, "42") * p[1];
    const sz = try testGroup(text, "43") * p[2];
    const r = try testGroup(text, "50") * std.math.pi / 180.0;
    const o = [3]f64{
        @cos(r) * sx - @sin(r) * sy + try testGroup(text, "10"),
        @sin(r) * sx + @cos(r) * sy + try testGroup(text, "20"),
        sz + try testGroup(text, "30"),
    };
    var q: [3]f64 = undefined;
    for (0..3) |i| q[i] = ax[i] * o[0] + ay[i] * o[1] + n[i] * o[2];
    return q;
}

/// A rotation whose row 2 is the unit normal (nx, ny, nz) with nz > 0.
pub fn testFromNormal(nx: f64, ny: f64) [9]f64 {
    const n = [3]f64{ nx, ny, @sqrt(1 - nx * nx - ny * ny) };
    const x = unit3(cross3(if (@abs(nx) < 0.5) .{ 0, 1, 0 } else .{ 1, 0, 0 }, n));
    const y = cross3(n, x);
    return .{ x[0], x[1], x[2], y[0], y[1], y[2], n[0], n[1], n[2] };
}

/// A 3D-only definition with ref 7 at `def`, one direct child per `kind`, then one instance of
/// it with matrix `m` and one instance of ref 8 with a tilt.
pub fn testPlanDef(s: *TestStream, kind: enum { qpoly, extrude, qpoly_csg, grouped_qpoly, nested_group_qpoly, component_group_qpoly, boxed_qpoly, boxed_qpoly_alone }, m: [9]f64) !struct { def: usize, child: usize, inst: usize } {
    const def = try s.node(min_node_size, 16);
    std.mem.writeInt(u16, s.buf.items[def + 0x1a ..][0..2], 7, .little);
    const sq = [_][3]f64{ .{ -85, -85, 0 }, .{ 85, -85, 0 }, .{ 85, 85, 20 }, .{ -85, 85, 0 } };
    var child: usize = 0;
    switch (kind) {
        .qpoly => child = try s.qpoly(&sq),
        .extrude => {
            child = try s.extrude(.{ 0, 0, 0 });
            _ = try s.lattice(&.{ .{ 0, 0, 0 }, .{ 1, 0, 0 }, .{ 1, 1, 0 } }, .{ 0, 0, 1 });
            try s.end();
        },
        .qpoly_csg => {
            child = try s.qpoly(&sq);
            _ = try s.node(min_node_size, csg_tree_node);
            try s.end();
        },
        .grouped_qpoly => {
            const g = try s.node(min_node_size, 11);
            s.buf.items[g + 0x2f] = 1;
            child = try s.qpoly(&sq);
            try s.end();
        },
        .nested_group_qpoly => {
            _ = try s.node(min_node_size, 11);
            _ = try s.node(min_node_size, 11);
            child = try s.qpoly(&sq);
            try s.end();
            try s.end();
        },
        // A component group, with a direct qPoly beside it. `child` is the grouped one.
        .component_group_qpoly => {
            _ = try s.qpoly(&sq);
            const g = try s.node(min_node_size, 11);
            s.buf.items[g + 0x2f] = 2;
            child = try s.qpoly(&sq);
            try s.end();
        },
        // A direct qPoly and a qPoly below a td89 node. `isPrGroup` opens a child list for td89.
        // The drawn list of `treeClassify` stops at the td89, so the direct qPoly alone makes the definition 3D.
        // `child` is the boxed one.
        .boxed_qpoly => {
            _ = try s.qpoly(&sq);
            _ = try s.node(min_node_size, 89);
            child = try s.qpoly(&sq);
            try s.end();
        },
        // A qPoly below a td89 node alone. `treeClassify` reads the definition as empty.
        .boxed_qpoly_alone => {
            _ = try s.node(min_node_size, 89);
            child = try s.qpoly(&sq);
            try s.end();
        },
    }
    try s.end();
    const inst = try s.node(280, 15);
    std.mem.writeInt(u32, s.buf.items[inst + 142 ..][0..4], 7, .little);
    for (m, 0..) |x, i| s.put(inst + 150 + 8 * i, x);
    for ([3]f64{ 100, 200, 300 }, 0..) |x, i| s.put(inst + 222 + 8 * i, x);
    const other = try s.node(280, 15);
    std.mem.writeInt(u32, s.buf.items[other + 142 ..][0..4], 8, .little);
    for (testRot(0, 0.5), 0..) |x, i| s.put(other + 150 + 8 * i, x);
    return .{ .def = def, .child = child, .inst = inst };
}

/// The group 10, 20 and 30 values of `text`, in order.
pub fn testCoords(text: []const u8, out: *std.ArrayList(f64)) !void {
    var it = std.mem.splitScalar(u8, text, '\n');
    while (it.next()) |c| {
        const v = it.next() orelse break;
        if (std.mem.eql(u8, c, "10") or std.mem.eql(u8, c, "20") or std.mem.eql(u8, c, "30")) try out.append(std.testing.allocator, try std.fmt.parseFloat(f64, v));
    }
}

/// The storage behind a `DefWalk` for one symbol definition, for tests of `emitDefinition`.
pub const TestWalk = struct {
    classes: std.AutoHashMap(u16, usize),
    by_addr: std.AutoHashMap(u64, usize),
    by_off: std.AutoHashMap(usize, usize),
    def_offs: std.AutoHashMap(u64, usize),
    placements: std.ArrayList(Placement) = .empty,
    sab: std.ArrayList(u8) = .empty,
    solids: std.ArrayList(SolidRecord) = .empty,
    formats: Formats,
    points: [64]Pt = undefined,
    mask: [4 * (circle_chords + 1) + 1]Pt = undefined,
    gen: HandleGen = .{},
    counts: [24]usize = @splat(0),
    size_bad: [128]usize = @splat(0),
    written: [128]usize = @splat(0),
    bbox: [4]f64 = .{ std.math.inf(f64), std.math.inf(f64), -std.math.inf(f64), -std.math.inf(f64) },
    att: AttribStats = .{},
    plan: PlanStats = .{},
    prism: [@typeInfo(PrismDecline).@"enum".fields.len]usize = @splat(0),
    csg: [@typeInfo(CsgDecline).@"enum".fields.len]usize = @splat(0),

    pub fn init() TestWalk {
        const a = std.testing.allocator;
        return .{
            .classes = .init(a),
            .by_addr = .init(a),
            .by_off = .init(a),
            .def_offs = .init(a),
            .formats = .{ .arena = std.heap.ArenaAllocator.init(a) },
        };
    }
    pub fn deinit(self: *TestWalk) void {
        const a = std.testing.allocator;
        self.classes.deinit();
        self.by_addr.deinit();
        self.by_off.deinit();
        self.def_offs.deinit();
        self.placements.deinit(a);
        self.sab.deinit(a);
        self.solids.deinit(a);
        self.formats.arena.deinit();
    }
    pub fn walk(self: *TestWalk, stream: []const u8, tree: *const Tree, edges: []const Edge, blocks: []BlockDef) DefWalk {
        const c = &self.counts;
        return .{
            .stream = stream,
            .class_record = &self.classes,
            .lw_unknown = &c[0],
            .gpa = std.testing.allocator,
            .edges = edges,
            .ref_off = 0,
            .ref_entries = 0,
            .points = &self.points,
            .gen = &self.gen,
            .size_bad = &self.size_bad,
            .curve_bad = &c[1],
            .nn = &c[2],
            .cur_block = 0,
            .placements = &self.placements,
            .bbox = &self.bbox,
            .by_addr = &self.by_addr,
            .container_by_off = &self.by_off,
            .blocks = blocks,
            .written = &self.written,
            .k = 1,
            .ascent = text_ascent_default,
            .tree = tree,
            .formats = &self.formats,
            .att_stats = &self.att,
            .att_missing_format = &c[3],
            .att_instances = &c[4],
            .declined_zero = &c[5],
            .declined_solid = &c[6],
            .declined_body = &c[15],
            .def_offs = &self.def_offs,
            .plan = &self.plan,
            .sab = &self.sab,
            .solids = &self.solids,
            .declined_prism = &self.prism,
            .declined_csg = &self.csg,
            .block_solids = &c[7],
            .plugin_dupes = &c[8],
            .plugin_same_text = &c[9],
            .mask_points = &self.mask,
            .masked = &c[10],
            .hatched = &c[11],
            .hatch_declined = &c[12],
            .unstroked = &c[13],
            .cubic_splined = &c[14],
            .unstroked_lines = &c[16],
        };
    }
};

/// A td114 node with the given sections in order, each `(id, bytes)`, and the 6-byte trailer
/// that directory entry 0 points at.
pub fn testCsgNode(buf: *std.ArrayList(u8), sections: []const struct { u16, []const u8 }) !usize {
    const a = std.testing.allocator;
    const ro = buf.items.len;
    try buf.appendNTimes(a, 0, CsgDir.head);
    for (1..15) |i| std.mem.writeInt(u16, buf.items[ro + 90 + 6 * i ..][0..2], 0xFFFF, .little);
    for (sections, 1..) |sec, i| {
        std.mem.writeInt(u16, buf.items[ro + 90 + 6 * i ..][0..2], sec[0], .little);
        std.mem.writeInt(u32, buf.items[ro + 92 + 6 * i ..][0..4], @intCast(buf.items.len - ro - 96), .little);
        try buf.appendSlice(a, sec[1]);
    }
    std.mem.writeInt(u16, buf.items[ro + 90 ..][0..2], @intCast(sections.len), .little);
    std.mem.writeInt(u32, buf.items[ro + 92 ..][0..4], @intCast(buf.items.len - ro - 96), .little);
    try buf.appendNTimes(a, 0, 6);
    std.mem.writeInt(u32, buf.items[ro..][0..4], @intCast(buf.items.len - ro), .little);
    buf.items[ro + 25] = composite_node;
    return ro;
}

pub fn testF64s(comptime n: usize, v: [n]f64) [8 * n]u8 {
    var b: [8 * n]u8 = undefined;
    for (v, 0..) |x, i| std.mem.writeInt(u64, b[8 * i ..][0..8], @bitCast(x), .little);
    return b;
}

/// An XT stream with an optional ELLIPSE node and `edges` EDGE nodes, in the base layouts.
pub fn testXt(buf: *std.ArrayList(u8), edges: usize, ellipse: bool) !void {
    const a = std.testing.allocator;
    try buf.appendSlice(a, "PS\x00\x00" ++ "\x00\x01x" ++ "\x00\x00\x00\x0dSCH_1_2_13006" ++ "\x00\x13" ++ "\x00\x00\x00\x00");
    var idx: i16 = 1;
    const null_ptr = "\x00\x01";
    // Each f ends in 0x7f, so a field read one byte short turns the next type into 0x7f10.
    const f = "\x40\x00\x00\x00\x00\x00\x00\x7f";
    if (ellipse) {
        try buf.appendSlice(a, "\x00\x20\xff");
        try buf.appendSlice(a, &std.mem.toBytes(std.mem.nativeToBig(i16, idx + 1)));
        idx += 1;
        try buf.appendSlice(a, "\x00\x00\x00\x00" ++ null_ptr ** 5 ++ "+" ++ "\x00" ** 72 ++ f ** 2);
    }
    for (0..edges) |i| {
        try buf.appendSlice(a, "\x00\x10");
        if (i == 0) try buf.append(a, 0xff);
        try buf.appendSlice(a, &std.mem.toBytes(std.mem.nativeToBig(i16, idx + 1)));
        idx += 1;
        try buf.appendSlice(a, "\x00\x00\x00\x00" ++ null_ptr ++ f ++ null_ptr ** 7);
    }
    try buf.appendSlice(a, "\x00\x01\x00\x01");
}

/// One cached wireframe: its points and the `(count, first)` records of sections 13 and 14.
pub const TestWire = struct {
    pts: []const [3]f64,
    s13: []const [2]u32,
    s14: []const [2]u32 = &.{},
    /// Optional section 18 metadata.
    t: ?[4]f64 = null,
    /// The XT body's EDGE count, `s13.len` unless a test sets it.
    xt_edges: ?usize = null,
    /// Section 0 is written with this many bytes cut from its end.
    cut: usize = 0,
};

/// Append a td114 node holding `wire` to `buf` and return its offset.
pub fn testWireNode(buf: *std.ArrayList(u8), wire: TestWire) !usize {
    const a = std.testing.allocator;
    var p0 = std.ArrayList(u8).empty;
    defer p0.deinit(a);
    for (wire.pts) |q| for (q) |c| try p0.appendSlice(a, &std.mem.toBytes(c));
    var r = [2]std.ArrayList(u8){ .empty, .empty };
    defer for (&r) |*x| x.deinit(a);
    for ([_][]const [2]u32{ wire.s13, wire.s14 }, 0..) |recs, i| for (recs) |rec| {
        try r[i].appendSlice(a, &std.mem.toBytes(@as(u16, @intCast(rec[0]))));
        try r[i].appendSlice(a, &std.mem.toBytes(rec[1]));
    };
    var xt = std.ArrayList(u8).empty;
    defer xt.deinit(a);
    try testXt(&xt, wire.xt_edges orelse wire.s13.len, true);
    const pts = p0.items[0 .. p0.items.len - wire.cut];
    var sections: [5]struct { u16, []const u8 } = undefined;
    sections[0] = .{ 0, pts };
    sections[1] = .{ 13, r[0].items };
    var count: usize = 2;
    if (wire.s14.len != 0) {
        sections[count] = .{ 14, r[1].items };
        count += 1;
    }
    const translation = testF64s(4, wire.t orelse .{ 0, 0, 0, 1 });
    if (wire.t != null) {
        sections[count] = .{ 18, &translation };
        count += 1;
    }
    sections[count] = .{ 19, xt.items };
    return testCsgNode(buf, sections[0 .. count + 1]);
}

/// Two open polylines on section 13 and a closed ring on section 14, from 7 points.
pub const test_wire = TestWire{
    .pts = &.{ .{ 0, 0, 0 }, .{ 10, 0, -5 }, .{ 10, 0, -5 }, .{ 10, 20, -5 }, .{ 1, 1, 1 }, .{ 2, 1, 1 }, .{ 1, 1, 1 } },
    .s13 = &.{ .{ 2, 0 }, .{ 2, 2 } },
    .s14 = &.{.{ 3, 4 }},
};

/// A symbol definition (ref 7) whose direct children are a td84 per wire, each with its result
/// td114, and one instance of it with matrix `m`. Each td84 has the owner matrix of a 90 degree
/// rotation about z and the translation (107, 0, 0).
pub fn testWireDef(s: *TestStream, wires: []const TestWire, m: [9]f64, qpoly: bool) !struct { def: usize, inst: usize } {
    const def = try s.node(min_node_size, 16);
    std.mem.writeInt(u16, s.buf.items[def + 0x1a ..][0..2], 7, .little);
    if (qpoly) _ = try s.qpoly(&.{ .{ 0, 27, -73 }, .{ 0, -23, -73 } });
    for (wires) |wire| {
        const owner = try s.node(300, csg_tree_node);
        for ([9]f64{ 0, 1, 0, -1, 0, 0, 0, 0, 1 }, 0..) |x, i| s.put(owner + 204 + 8 * i, x);
        s.put(owner + 276, 107);
        _ = try testWireNode(&s.buf, wire);
        try s.end();
    }
    try s.end();
    const inst = try s.node(280, 15);
    std.mem.writeInt(u32, s.buf.items[inst + 142 ..][0..4], 7, .little);
    for (m, 0..) |x, i| s.put(inst + 150 + 8 * i, x);
    for ([3]f64{ 100, 200, 300 }, 0..) |x, i| s.put(inst + 222 + 8 * i, x);
    return .{ .def = def, .inst = inst };
}

/// A closed four-vertex polygon of node type `td` with solid fill `colour`, line style 2, line
/// weight 7 mils, the `+0x2f` byte `b2f` and the `+0x1f` byte `b1f`.
pub fn testFilledPolygon(s: *TestStream, td: u8, r: [4]f64, colour: u16, b2f: u8, b1f: u8) !usize {
    const stride: usize = if (td == 5) 16 else 36;
    const off = try s.node(144 + stride * 4, td);
    s.buf.items[off + 0x1f] = b1f;
    s.buf.items[off + 0x2f] = b2f;
    s.buf.items[off + 141] = 1;
    std.mem.writeInt(u16, s.buf.items[off + 142 ..][0..2], 4, .little);
    for ([4][2]f64{ .{ r[0], r[1] }, .{ r[2], r[1] }, .{ r[2], r[3] }, .{ r[0], r[3] } }, 0..) |q, i| {
        s.put(off + 144 + stride * i, q[1]);
        s.put(off + 144 + stride * i + 8, q[0]);
        if (td == 21) s.buf.items[off + 144 + stride * i + 16] = 0x80;
    }
    for ([4]f64{ r[1], r[0], r[3], r[2] }, 0..) |v, i| s.put(off + 104 + 8 * i, v);
    std.mem.writeInt(i32, s.buf.items[off + 0x50 ..][0..4], 2, .little);
    std.mem.writeInt(u16, s.buf.items[off + 0x54 ..][0..2], 7, .little);
    std.mem.writeInt(u16, s.buf.items[off + 0x58 ..][0..2], colour, .little);
    std.mem.writeInt(i32, s.buf.items[off + 0x64 ..][0..4], 1, .little);
    return off;
}

/// The plug-in definition text of a stream that `build` fills with the plug-in's children.
fn testPluginText(build: *const fn (*TestStream) anyerror!void) ![]u8 {
    const a = std.testing.allocator;
    var s = TestStream{};
    defer s.deinit();
    const layer = try s.node(128, 31);
    const plug = try s.node(min_node_size, parametric_node);
    try build(&s);
    try s.end();
    var tree = try parseTree(a, s.buf.items);
    defer testFreeTree(&tree);
    var tw = TestWalk.init();
    defer tw.deinit();
    try tw.classes.put(0, layer);
    var blocks = [_]BlockDef{.{ .addr = plug, .container = true, .parametric = true }};
    var ctx = tw.walk(s.buf.items, &tree, &.{}, &blocks);
    var out: std.Io.Writer.Allocating = .init(a);
    defer out.deinit();
    _ = try emitDefinition(&out.writer, &ctx, plug, 0, true, true, 0);
    return out.toOwnedSlice();
}

/// The plug-in definition text of a plug-in that holds `fills.len` td 5 children with the
/// outline `test_plate` and the fill patterns `fills`, on a layer of scale 100. Ref 908 is
/// `test_ref908`. Sets `lines` to the hatch pattern line count.
pub fn testPatternPlugin(fills: []const i32, lines: *usize) ![]u8 {
    return testPatternPluginStyled(fills, null, lines);
}

/// `testPatternPlugin` with each child's line style (`i32` at +0x50) from `styles`.
pub fn testPatternPluginStyled(fills: []const i32, styles: ?[]const i32, lines: *usize) ![]u8 {
    const a = std.testing.allocator;
    var s = TestStream{};
    defer s.deinit();
    const def = try s.node(test_ref908.len / 2, hatch_def_node);
    _ = try std.fmt.hexToBytes(s.buf.items[def..][0 .. test_ref908.len / 2], test_ref908);
    const layer = try s.node(128, 31);
    const plug = try s.node(min_node_size, parametric_node);
    for (fills, 0..) |f, i| {
        const off = try testFilledPolygon(&s, 5, test_plate, 340, 0, 0x40);
        std.mem.writeInt(i32, s.buf.items[off + 0x64 ..][0..4], f, .little);
        if (styles) |st| std.mem.writeInt(i32, s.buf.items[off + 0x50 ..][0..4], st[i], .little);
    }
    try s.end();
    var tree = try parseTree(a, s.buf.items);
    defer testFreeTree(&tree);
    var tw = TestWalk.init();
    defer tw.deinit();
    try tw.classes.put(0, layer);
    var blocks = [_]BlockDef{.{ .addr = plug, .container = true, .parametric = true }};
    var ctx = tw.walk(s.buf.items, &tree, &.{}, &blocks);
    var declined: usize = 0;
    lines.* = 0;
    ctx.pattern_scale = 100;
    ctx.pattern_lines = lines;
    ctx.pattern_declined = &declined;
    var out: std.Io.Writer.Allocating = .init(a);
    defer out.deinit();
    _ = try emitDefinition(&out.writer, &ctx, plug, 0, true, true, 0);
    try std.testing.expectEqual(@as(usize, 0), declined);
    return out.toOwnedSlice();
}

/// Emits a plug-in that holds two identical nodes of type `td` with fill -908. It returns the
/// pattern line count and the repeat count of `pluginKey` or `pluginNestedKey`.
pub fn testRepeatedNode(td: u8, size: u32, dupes: *usize) !usize {
    const a = std.testing.allocator;
    var s = TestStream{};
    defer s.deinit();
    const def = try s.node(test_ref908.len / 2, hatch_def_node);
    _ = try std.fmt.hexToBytes(s.buf.items[def..][0 .. test_ref908.len / 2], test_ref908);
    const layer = try s.node(128, 31);
    const plug = try s.node(min_node_size, parametric_node);
    for (0..2) |_| {
        const off = try s.node(size, td);
        // `fillOutline` reads +104..+200 of an unlisted td as a frame. These bytes give the
        // 450 x 575 plate, so a frame read draws ref 908 lines.
        for ([4]f64{ 0, 0, 575, 450 }, 0..) |v, i| s.put(off + 104 + 8 * i, v);
        s.put(off + 168, 575);
        s.put(off + 192, 1);
        std.mem.writeInt(i32, s.buf.items[off + 0x64 ..][0..4], -908, .little);
        // A td 86 opens a container. The end node closes it.
        if (td == parametric_node) try s.end();
    }
    try s.end();
    var tree = try parseTree(a, s.buf.items);
    defer testFreeTree(&tree);
    var tw = TestWalk.init();
    defer tw.deinit();
    try tw.classes.put(0, layer);
    var blocks = [_]BlockDef{.{ .addr = plug, .container = true, .parametric = true }};
    var ctx = tw.walk(s.buf.items, &tree, &.{}, &blocks);
    var declined: usize = 0;
    var lines: usize = 0;
    ctx.pattern_scale = 100;
    ctx.pattern_lines = &lines;
    ctx.pattern_declined = &declined;
    var out: std.Io.Writer.Allocating = .init(a);
    defer out.deinit();
    _ = try emitDefinition(&out.writer, &ctx, plug, 0, true, true, 0);
    dupes.* = ctx.plugin_dupes.*;
    try std.testing.expectEqual(lines, std.mem.count(u8, out.written(), "\nLINE\n"));
    return lines;
}

pub const test_plate = [4]f64{ 0, 0, 450, 575 };

pub const test_slot = [4]f64{ 100, 100, 200, 400 };

test "emitContainerDefinition: a white rounded rectangle in a group writes its WIPEOUT of 261 vertices before its SPLINE" {
    const a = std.testing.allocator;
    for ([_]u16{ 256, 0x04ea }) |colour| {
        var s = TestStream{};
        defer s.deinit();
        const layer = try s.node(128, 31);
        const root = try s.node(min_node_size, 11);
        const rb = try s.node(unsup_nodes.rbox_size, unsup_nodes.rbox_type);
        for ([_]struct { usize, f64 }{
            .{ 104, 20 }, .{ 112, -50 }, .{ 120, -20 }, .{ 128, 50 }, .{ 140, -20 }, .{ 148, -50 },
            .{ 156, 0 },  .{ 164, 1 },   .{ 172, 100 }, .{ 180, 40 }, .{ 188, 10 },  .{ 196, 30 },
        }) |f| s.put(rb + f[0], f[1]);
        std.mem.writeInt(i32, s.buf.items[rb + 0x50 ..][0..4], 2, .little);
        std.mem.writeInt(u16, s.buf.items[rb + 0x58 ..][0..2], colour, .little);
        std.mem.writeInt(i32, s.buf.items[rb + 0x64 ..][0..4], 1, .little);
        try s.end();
        var tree = try parseTree(a, s.buf.items);
        defer testFreeTree(&tree);
        var tw = TestWalk.init();
        defer tw.deinit();
        try tw.classes.put(0, layer);
        var blocks = [_]BlockDef{.{ .addr = root, .container = true }};
        var ctx = tw.walk(s.buf.items, &tree, &.{}, &blocks);
        var out: std.Io.Writer.Allocating = .init(a);
        defer out.deinit();
        const n = try emitContainerDefinition(&out.writer, &ctx, root, 0, 0);
        const o = out.written();
        const white = colour == 256;
        try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, o, "\nSPLINE\n"));
        try std.testing.expectEqual(@as(usize, if (white) 1 else 0), std.mem.count(u8, o, "\nWIPEOUT\n"));
        try std.testing.expectEqual(@as(usize, if (white) 2 else 1), n);
        if (white) {
            try std.testing.expect(std.mem.indexOf(u8, o, "\n71\n2\n91\n261\n") != null);
            try std.testing.expect(std.mem.indexOf(u8, o, "\nWIPEOUT\n").? < std.mem.indexOf(u8, o, "\nSPLINE\n").?);
        }
    }
}

test "emitPluginDefinition: a contour outside its owner is no hole, so a white owner writes one WIPEOUT and a grey owner one path" {
    for ([_]u16{ 256, 340 }) |colour| {
        test_owner_colour = colour;
        const o = try testPluginText(struct {
            pub fn f(s: *TestStream) !void {
                _ = try testFilledPolygon(s, 21, test_plate, test_owner_colour, 0x11, 0x40);
                _ = try testFilledPolygon(s, 21, .{ 500, 100, 600, 400 }, 256, 0x12, 0x41);
            }
        }.f);
        defer std.testing.allocator.free(o);
        const white = colour == 256;
        try std.testing.expectEqual(@as(usize, if (white) 1 else 0), std.mem.count(u8, o, "\nWIPEOUT\n"));
        try std.testing.expectEqual(@as(usize, if (white) 0 else 1), std.mem.count(u8, o, "\nHATCH\n"));
        try std.testing.expectEqual(@as(usize, 2), std.mem.count(u8, o, "\nLWPOLYLINE\n"));
        if (!white) try std.testing.expect(std.mem.indexOf(u8, o, "\n91\n1\n92\n1\n93\n4\n") != null);
    }
}

var test_owner_colour: u16 = 0;

test "emitPluginDefinition: a grey td 21 plate over no backing writes its slot as a HATCH island and the slot writes no WIPEOUT" {
    const o = try testPluginText(struct {
        pub fn f(s: *TestStream) !void {
            _ = try testFilledPolygon(s, 21, test_plate, 340, 0x11, 0x40);
            _ = try s.node(min_node_size, 76);
            _ = try testFilledPolygon(s, 21, test_slot, 256, 0x12, 0x41);
        }
    }.f);
    defer std.testing.allocator.free(o);
    try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, o, "\nHATCH\n"));
    try std.testing.expectEqual(@as(usize, 0), std.mem.count(u8, o, "\nWIPEOUT\n"));
    try std.testing.expectEqual(@as(usize, 2), std.mem.count(u8, o, "\nLWPOLYLINE\n"));
    // Two boundary paths: the plate with flag 1 and the slot with flag 0, odd parity.
    const h = o[std.mem.indexOf(u8, o, "\nHATCH\n").?..];
    try std.testing.expect(std.mem.indexOf(u8, h, "\n91\n2\n92\n1\n93\n4\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, h, "\n92\n0\n93\n4\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, h, "\n75\n0\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, o, "\nHATCH\n").? < std.mem.indexOf(u8, o, "\nLWPOLYLINE\n").?);
}

test "emitPluginDefinition: a slot over a brown backing with the plate's outline shows the brown fill, and each outline follows its fill" {
    const o = try testPluginText(struct {
        pub fn f(s: *TestStream) !void {
            _ = try testFilledPolygon(s, 5, test_plate, 285, 0, 0x40);
            _ = try testFilledPolygon(s, 21, test_plate, 340, 0x11, 0x40);
            _ = try testFilledPolygon(s, 21, test_slot, 256, 0x12, 0x41);
        }
    }.f);
    defer std.testing.allocator.free(o);
    try std.testing.expectEqual(@as(usize, 2), std.mem.count(u8, o, "\nHATCH\n"));
    try std.testing.expectEqual(@as(usize, 0), std.mem.count(u8, o, "\nWIPEOUT\n"));
    // The td 5 backing writes a POLYLINE, and the td 21 plate and slot an LWPOLYLINE each.
    try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, o, "\nPOLYLINE\n"));
    try std.testing.expectEqual(@as(usize, 2), std.mem.count(u8, o, "\nLWPOLYLINE\n"));
    const brown = std.mem.indexOf(u8, o, "\n420\n10906679\n").?;
    const grey = std.mem.indexOf(u8, o, "\n420\n12303291\n").?;
    const first_line = std.mem.indexOf(u8, o, "\nPOLYLINE\n").?;
    const plate_line = std.mem.indexOf(u8, o, "\nLWPOLYLINE\n").?;
    // The brown fill has one path. The grey fill has the slot as its island.
    try std.testing.expect(std.mem.indexOf(u8, o[brown..grey], "\n91\n1\n92\n1\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, o[grey..], "\n91\n2\n92\n1\n") != null);
    try std.testing.expect(brown < first_line);
    try std.testing.expect(first_line < grey);
    try std.testing.expect(grey < plate_line);
}

test "emitPluginDefinition: a grey plate with the outline of a grey backing and no slot writes one HATCH and one outline" {
    const o = try testPluginText(struct {
        pub fn f(s: *TestStream) !void {
            _ = try testFilledPolygon(s, 5, test_plate, 340, 0, 0x40);
            _ = try testFilledPolygon(s, 21, test_plate, 340, 0x11, 0x40);
        }
    }.f);
    defer std.testing.allocator.free(o);
    try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, o, "\nHATCH\n"));
    // The td 5 backing writes the outline. The td 21 plate with the same corners writes none.
    try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, o, "\nPOLYLINE\n"));
    try std.testing.expectEqual(@as(usize, 0), std.mem.count(u8, o, "\nLWPOLYLINE\n"));
}

test "emitPluginDefinition: a white first child with nibble 2 and +0x1f 0x40 keeps its WIPEOUT" {
    const o = try testPluginText(struct {
        pub fn f(s: *TestStream) !void {
            _ = try testFilledPolygon(s, 21, test_slot, 256, 0x12, 0x40);
        }
    }.f);
    defer std.testing.allocator.free(o);
    try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, o, "\nWIPEOUT\n"));
    try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, o, "\nLWPOLYLINE\n"));
}

test "emitPluginDefinition: a white plate writes WIPEOUT tiles around its slots and no HATCH" {
    const o = try testPluginText(struct {
        pub fn f(s: *TestStream) !void {
            _ = try testFilledPolygon(s, 21, test_plate, 256, 0x11, 0x40);
            _ = try testFilledPolygon(s, 21, test_slot, 256, 0x12, 0x41);
            _ = try testFilledPolygon(s, 21, .{ 250, 100, 350, 400 }, 256, 0x12, 0x41);
        }
    }.f);
    defer std.testing.allocator.free(o);
    // The first slot is followed by a contour, and it writes no fill of its own. The slab
    // y 100..400 holds three tiles, and y 0..100 and y 400..575 hold one each.
    try testWhiteHoleTiles(o, 0, 5, 3);
}

/// Checks that `o` holds `before` `WIPEOUT`s, then `tiles` `WIPEOUT`s, then `outlines`
/// LWPOLYLINEs with no `HATCH` and no `WIPEOUT` after the first LWPOLYLINE.
fn testWhiteHoleTiles(o: []const u8, before: usize, tiles: usize, outlines: usize) !void {
    try std.testing.expectEqual(before + tiles, std.mem.count(u8, o, "\nWIPEOUT\n"));
    try std.testing.expectEqual(@as(usize, 0), std.mem.count(u8, o, "\nHATCH\n"));
    try std.testing.expectEqual(outlines, std.mem.count(u8, o, "\nLWPOLYLINE\n"));
    const first = std.mem.indexOf(u8, o, "\nLWPOLYLINE\n").?;
    try std.testing.expectEqual(@as(usize, 0), std.mem.count(u8, o[first..], "\nWIPEOUT\n"));
}

/// Gives the layer record at offset 0 of `s` fill colour `colour` and fill pattern `pattern`,
/// and makes the plug-in child at `off` take both from it with own pattern 0.
fn testInheritFill(s: *TestStream, off: usize, colour: u16, pattern: i32) void {
    std.mem.writeInt(u16, s.buf.items[84..86], colour, .little);
    std.mem.writeInt(i32, s.buf.items[96..100], pattern, .little);
    std.mem.writeInt(u16, s.buf.items[off + 0x24 ..][0..2], 0xc0, .little);
    std.mem.writeInt(u16, s.buf.items[off + 0x58 ..][0..2], 0, .little);
    std.mem.writeInt(i32, s.buf.items[off + 0x64 ..][0..4], 0, .little);
}

/// The 208-byte td 66 ref 9 of resource.hatch.placed, named Rosetta-Hatch, with 2 levels.
pub const test_rosetta_hatch = "d000000000000000a42c7905000000000000000000000000004209000000004000000000000050cec6ea040000000051000000000000000092cce480a2084fadbe8873543c079e0d00000000000000000008000000010200000000000000000000000000000000000000000000000240000000000000f83f000000000000e8bf000000000000d03f000000000000f03f01010100000000000000e03f00000000000000000000000000000840000000000000f4bf000000000000c03f000000000000e03f9a9999999999d93f01010200";

test "fillPattern: flag 0x80 reads the class pattern at +96 and a clear flag reads the node's own at +0x64" {
    var s = TestStream{};
    defer s.deinit();
    _ = try s.node(128, 31);
    var classes = std.AutoHashMap(u16, usize).init(std.testing.allocator);
    defer classes.deinit();
    try classes.put(0, 0);
    const off = try testFilledPolygon(&s, 21, test_plate, 256, 0x11, 0x40);
    std.mem.writeInt(i32, s.buf.items[96..100], 0, .little);
    try std.testing.expectEqual(@as(?i32, 1), fillPattern(s.buf.items, off, &classes));
    testInheritFill(&s, off, 256, 1);
    try std.testing.expectEqual(@as(?i32, 1), fillPattern(s.buf.items, off, &classes));
    std.mem.writeInt(i32, s.buf.items[96..100], 0, .little);
    try std.testing.expectEqual(@as(?i32, 0), fillPattern(s.buf.items, off, &classes));
    std.mem.writeInt(u16, s.buf.items[off + 0x20 ..][0..2], 7, .little);
    try std.testing.expectEqual(@as(?i32, null), fillPattern(s.buf.items, off, &classes));
}

test "emitPluginDefinition: a stage with class fill pattern 1 over no backing writes WIPEOUT tiles around its trap" {
    const o = try testPluginText(struct {
        pub fn f(s: *TestStream) !void {
            const stage = try testFilledPolygon(s, 21, test_plate, 0, 0x21, 0x40);
            testInheritFill(s, stage, 256, 1);
            // A stage holds own line style 0 and takes line style 2 from its class.
            std.mem.writeInt(i32, s.buf.items[stage + 0x50 ..][0..4], 0, .little);
            std.mem.writeInt(u16, s.buf.items[stage + 0x24 ..][0..2], 0xe0, .little);
            std.mem.writeInt(i32, s.buf.items[90..94], 2, .little);
            _ = try testFilledPolygon(s, 21, test_slot, 256, 0x22, 0x41);
        }
    }.f);
    defer std.testing.allocator.free(o);
    try testWhiteHoleTiles(o, 0, 4, 2);
}

test "emitPluginDefinition: a stage over a white backing writes the backing WIPEOUT before its own tiles" {
    const o = try testPluginText(struct {
        pub fn f(s: *TestStream) !void {
            _ = try testFilledPolygon(s, 21, .{ -100, -100, 600, 700 }, 256, 0x11, 0x40);
            const stage = try testFilledPolygon(s, 21, test_plate, 0, 0x21, 0x40);
            testInheritFill(s, stage, 256, 1);
            _ = try testFilledPolygon(s, 21, test_slot, 256, 0x22, 0x41);
        }
    }.f);
    defer std.testing.allocator.free(o);
    // The backing has no contour, so `maskOutline` writes its WIPEOUT and its outline first.
    const outline = std.mem.indexOf(u8, o, "\nLWPOLYLINE\n").?;
    try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, o[0..outline], "\nWIPEOUT\n"));
    try testWhiteHoleTiles(o[outline + 1 ..], 0, 4, 2);
}

test "emitPluginDefinition: a stage with class fill pattern 0 or own pattern 0 writes no fill" {
    for ([_]bool{ true, false }) |inherit| {
        const o = try testPluginText(if (inherit) struct {
            pub fn f(s: *TestStream) !void {
                const stage = try testFilledPolygon(s, 21, test_plate, 0, 0x21, 0x40);
                testInheritFill(s, stage, 256, 0);
                _ = try testFilledPolygon(s, 21, test_slot, 256, 0x22, 0x41);
            }
        }.f else struct {
            pub fn f(s: *TestStream) !void {
                std.mem.writeInt(i32, s.buf.items[96..100], 1, .little);
                const stage = try testFilledPolygon(s, 21, test_plate, 256, 0x21, 0x40);
                std.mem.writeInt(i32, s.buf.items[stage + 0x64 ..][0..4], 0, .little);
                _ = try testFilledPolygon(s, 21, test_slot, 256, 0x22, 0x41);
            }
        }.f);
        defer std.testing.allocator.free(o);
        try std.testing.expectEqual(@as(usize, 0), std.mem.count(u8, o, "\nHATCH\n"));
        try std.testing.expectEqual(@as(usize, 0), std.mem.count(u8, o, "\nWIPEOUT\n"));
        try std.testing.expectEqual(@as(usize, 2), std.mem.count(u8, o, "\nLWPOLYLINE\n"));
    }
}

/// A layer that holds a prism, an extrusion with two lattices, a CSG tree with a result, one
/// without, one with a result whose directory entry 0 misses its trailer, a line and a wall
/// with a CSG tree. A definition with ref 77 at the root holds an extrusion, and an instance
/// on the layer places the definition.
pub const SolidFixture = struct {
    s: TestStream = .{},
    layer: usize = 0,
    prism: usize = 0,
    two: usize = 0,
    csg: usize = 0,
    bare: usize = 0,
    broken: usize = 0,
    line: usize = 0,
    wall_csg: usize = 0,
    def_prism: usize = 0,

    pub fn build(f: *SolidFixture) !void {
        const sq = [_][3]f64{ .{ 0, 0, 0 }, .{ 10, 0, 0 }, .{ 10, 10, 0 }, .{ 0, 10, 0 } };
        f.layer = try f.s.node(min_node_size, 31);
        f.prism = try f.s.extrude(.{ 0, 0, 0 });
        _ = try f.s.lattice(&sq, .{ 0, 0, 5 });
        try f.s.end();
        f.two = try f.s.extrude(.{ 0, 0, 0 });
        _ = try f.s.lattice(&sq, .{ 0, 0, 5 });
        _ = try f.s.lattice(&sq, .{ 0, 0, 5 });
        try f.s.end();
        f.csg = try f.s.node(300, csg_tree_node);
        _ = try testWireNode(&f.s.buf, test_wire);
        try f.s.end();
        f.bare = try f.s.node(300, csg_tree_node);
        try f.s.end();
        f.broken = try f.s.node(300, csg_tree_node);
        const ro = try testWireNode(&f.s.buf, test_wire);
        const e0 = f.s.buf.items[ro + 92 ..][0..4];
        std.mem.writeInt(u32, e0, std.mem.readInt(u32, e0, .little) - 1, .little);
        try f.s.end();
        f.line = try f.s.node(min_node_size, 2);
        const inst = try f.s.node(200, 15);
        std.mem.writeInt(u32, f.s.buf.items[inst + 142 ..][0..4], 77, .little);
        _ = try f.s.node(min_node_size, 68);
        f.wall_csg = try f.s.node(300, csg_tree_node);
        _ = try testWireNode(&f.s.buf, test_wire);
        try f.s.end();
        try f.s.end();
        try f.s.end();
        const def = try f.s.node(min_node_size, 16);
        std.mem.writeInt(u16, f.s.buf.items[def + 0x1a ..][0..2], 77, .little);
        f.def_prism = try f.s.extrude(.{ 1, 2, 3 });
        std.mem.writeInt(u16, f.s.buf.items[f.def_prism + 0x1a ..][0..2], 78, .little);
        _ = try f.s.lattice(&sq, .{ 0, 0, 5 });
        try f.s.end();
        try f.s.end();
        try f.s.end();
    }
};

pub const solid_test_head = SolidHead{ .file_bytes = 0, .file_sha256 = @splat('0'), .decode_complete = true, .chain_break = null };

fn testSolidReport(stream: []const u8, argv: []const []const u8, out: *std.Io.Writer.Allocating) !SolidOutcome {
    const a = std.testing.allocator;
    var tree = try parseTree(a, stream);
    defer testFreeTree(&tree);
    var why: []const u8 = "";
    const q = try parseSolidQuery(argv, &why);
    return solidReport(a, &out.writer, stream, &tree, null, &q, solid_test_head);
}

/// The owner row for stream offset `off` in `text`, parsed.
pub fn testSolidRow(a: Allocator, text: []const u8, off: usize) !std.json.Parsed(std.json.Value) {
    var lines = std.mem.splitScalar(u8, text, '\n');
    while (lines.next()) |l| {
        if (l.len == 0) continue;
        const p = try std.json.parseFromSlice(std.json.Value, a, l, .{});
        const o = p.value.object;
        if (std.mem.eql(u8, o.get("record").?.string, "owner") and o.get("offset").?.integer == @as(i64, @intCast(off))) return p;
        p.deinit();
    }
    return error.TestUnexpectedResult;
}

pub fn testStr(v: std.json.Value, key: []const u8) []const u8 {
    return switch (v.object.get(key).?) {
        .string => |s| s,
        else => "<not a string>",
    };
}

fn testInt(v: std.json.Value, key: []const u8) i64 {
    return switch (v.object.get(key).?) {
        .integer => |x| x,
        else => -1,
    };
}

test "solidReport: prism, CSG and non-solid owners report the production decoder result, chain and context" {
    const a = std.testing.allocator;
    var f = SolidFixture{};
    defer f.s.deinit();
    try f.build();
    const s = f.s.buf.items;
    var out: std.Io.Writer.Allocating = .init(a);
    defer out.deinit();
    const res = try testSolidReport(s, &.{ "--td=24", "--td=84", "--at=" ++ "0" }, &out);
    try std.testing.expectEqual(SolidOutcome{ .selected = 8, .rows = 8, .missing = 0 }, res);
    const text = out.written();
    // Every line is one JSON object.
    var lines = std.mem.splitScalar(u8, text, '\n');
    var nl: usize = 0;
    while (lines.next()) |l| {
        if (l.len == 0) continue;
        nl += 1;
        var p = try std.json.parseFromSlice(std.json.Value, a, l, .{});
        p.deinit();
    }
    try std.testing.expectEqual(@as(usize, 10), nl);
    try std.testing.expect(std.mem.startsWith(u8, text, "{\"record\":\"header\",\"schema\":\"vwx-solid/1\""));

    {
        var p = try testSolidRow(a, text, f.prism);
        defer p.deinit();
        try std.testing.expectEqualStrings("ok", testStr(p.value, "result"));
        try std.testing.expectEqualStrings("prism", testStr(p.value, "decoder"));
        try std.testing.expectEqual(@as(i64, 8), testInt(p.value, "vertices"));
        try std.testing.expectEqual(@as(i64, 31), testInt(p.value, "parent_td"));
        try std.testing.expectEqualStrings("other_layer", testStr(p.value, "context"));
        try std.testing.expectEqual(true, p.value.object.get("group_chain").?.bool);
        const lat = p.value.object.get("lattices").?;
        try std.testing.expectEqual(@as(i64, 1), testInt(lat, "count"));
        try std.testing.expectEqual(@as(i64, 4), testInt(lat.object.get("items").?.array.items[0], "cols"));
        try std.testing.expectEqual(@as(i64, @intCast(f.layer)), testInt(p.value.object.get("layer").?, "offset"));
    }
    {
        var p = try testSolidRow(a, text, f.two);
        defer p.deinit();
        try std.testing.expectEqualStrings("declined", testStr(p.value, "result"));
        // `readMultiPrism` takes owners of several lattices. These two lattices have no profile before them.
        try std.testing.expectEqualStrings("lattice_first", testStr(p.value, "reason"));
        try std.testing.expectEqual(@as(i64, 2), testInt(p.value.object.get("lattices").?, "count"));
    }
    {
        // The test XT body holds edges and no faces, so readCsg finds no solid, and its
        // wireframe agrees with the edge count.
        var p = try testSolidRow(a, text, f.csg);
        defer p.deinit();
        try std.testing.expectEqualStrings("csg", testStr(p.value, "decoder"));
        try std.testing.expectEqualStrings("no_solid", testStr(p.value, "reason"));
        const r = p.value.object.get("csg_result").?;
        try std.testing.expectEqualStrings("ok", testStr(r, "directory"));
        const ids = r.object.get("sections").?.array.items;
        try std.testing.expectEqual(@as(usize, 4), ids.len);
        for (ids, [_]i64{ 0, 13, 14, 19 }) |sec, id| try std.testing.expectEqual(id, testInt(sec, "id"));
        // Section 0 runs to section 13.
        try std.testing.expectEqual(testInt(ids[1], "offset"), testInt(ids[0], "end"));
        try std.testing.expectEqual(testInt(r, "trailer"), testInt(ids[3], "end"));
        try std.testing.expectEqualStrings("ok", testStr(p.value.object.get("wire").?, "result"));
        try std.testing.expectEqual(@as(i64, 7), testInt(p.value.object.get("wire").?, "points"));
    }
    {
        var p = try testSolidRow(a, text, f.bare);
        defer p.deinit();
        try std.testing.expectEqualStrings("no_result", testStr(p.value, "reason"));
        try std.testing.expect(p.value.object.get("csg_result").? == .null);
        try std.testing.expectEqualStrings("no_result", testStr(p.value.object.get("wire").?, "reason"));
    }
    {
        var p = try testSolidRow(a, text, f.broken);
        defer p.deinit();
        try std.testing.expectEqualStrings("bad_sections", testStr(p.value, "reason"));
        const r = p.value.object.get("csg_result").?;
        try std.testing.expectEqualStrings("EntryZero", testStr(r, "directory"));
        try std.testing.expect(r.object.get("sections").? == .null);
        try std.testing.expectEqualStrings("entry_zero", testStr(p.value.object.get("wire").?, "reason"));
    }
    {
        // The decoder reads a CSG tree under a wall. The layer walk declines it as wall_body.
        var p = try testSolidRow(a, text, f.wall_csg);
        defer p.deinit();
        try std.testing.expectEqualStrings("wall", testStr(p.value, "context"));
        try std.testing.expectEqual(true, p.value.object.get("under_wall").?.bool);
        try std.testing.expectEqual(false, p.value.object.get("group_chain").?.bool);
        try std.testing.expectEqual(@as(usize, 2), p.value.object.get("chain").?.array.items.len);
    }
    {
        var p = try testSolidRow(a, text, f.def_prism);
        defer p.deinit();
        try std.testing.expectEqualStrings("symbol_definition", testStr(p.value, "context"));
        try std.testing.expectEqual(@as(i64, 78), testInt(p.value, "ref"));
        const d = p.value.object.get("definition").?;
        try std.testing.expectEqual(@as(i64, 77), testInt(d, "ref"));
        try std.testing.expectEqual(@as(i64, 1), testInt(d, "instance_refs"));
        try std.testing.expect(d.object.get("name").? == .null);
        try std.testing.expect(p.value.object.get("layer").? == .null);
    }
    {
        // --at=0 selects the layer node itself.
        var p = try testSolidRow(a, text, f.layer);
        defer p.deinit();
        try std.testing.expectEqualStrings("not_solid", testStr(p.value, "result"));
        try std.testing.expect(p.value.object.get("decoder").? == .null);
        try std.testing.expectEqualStrings("none", testStr(p.value, "context"));
    }
    const summary = text[std.mem.lastIndexOfScalar(u8, text[0 .. text.len - 1], '\n').? + 1 ..];
    try std.testing.expect(std.mem.indexOf(u8, summary, "\"by_td\":{\"24\":3,\"31\":1,\"84\":4}") != null);
    try std.testing.expect(std.mem.indexOf(u8, summary, "\"prism\":{\"ok\":2,\"no_lattice\":0,\"several_lattices\":0,") != null);
    try std.testing.expect(std.mem.indexOf(u8, summary, "\"lattice_first\":1,") != null);
    try std.testing.expect(std.mem.indexOf(u8, summary, "\"no_result\":1,\"bad_sections\":1,") != null);
}

test "solidReport: --at and --ref selectors, missing rows, a non-solid node, the limit, and byte-identical output for any selector order" {
    const a = std.testing.allocator;
    var f = SolidFixture{};
    defer f.s.deinit();
    try f.build();
    const s = f.s.buf.items;
    var bufs: [4]std.Io.Writer.Allocating = undefined;
    for (&bufs) |*b| b.* = .init(a);
    defer for (&bufs) |*b| b.deinit();
    var at_line: [32]u8 = undefined;
    var at_prism: [32]u8 = undefined;
    var inside: [32]u8 = undefined;
    const l = try std.fmt.bufPrint(&at_line, "--at={d}", .{f.line});
    const p = try std.fmt.bufPrint(&at_prism, "--at=0x{x}", .{f.prism});
    const in = try std.fmt.bufPrint(&inside, "--at={d}", .{f.prism + 7});
    const r0 = try testSolidReport(s, &.{ l, "--ref=78", in, p, "--ref=4000" }, &bufs[0]);
    const r1 = try testSolidReport(s, &.{ "--ref=4000", p, in, "--ref=78", l, p }, &bufs[1]);
    try std.testing.expectEqual(SolidOutcome{ .selected = 3, .rows = 3, .missing = 2 }, r0);
    try std.testing.expectEqual(r0, r1);
    // The missing rows follow the selector order, and the owner rows the stream order.
    const t0 = bufs[0].written();
    const t1 = bufs[1].written();
    const owners0 = t0[std.mem.indexOf(u8, t0, "{\"record\":\"owner\"").?..];
    const owners1 = t1[std.mem.indexOf(u8, t1, "{\"record\":\"owner\"").?..];
    try std.testing.expectEqualStrings(owners0, owners1);
    var again: std.Io.Writer.Allocating = .init(a);
    defer again.deinit();
    _ = try testSolidReport(s, &.{ l, "--ref=78", in, p, "--ref=4000" }, &again);
    try std.testing.expectEqualStrings(t0, again.written());
    var want: [160]u8 = undefined;
    const miss = try std.fmt.bufPrint(&want, "{{\"record\":\"missing\",\"selector\":\"at\",\"value\":{d},\"reason\":\"no node starts at this offset\",\"containing\":{{\"index\":1,\"offset\":{d},\"td\":24}}}}\n", .{ f.prism + 7, f.prism });
    try std.testing.expect(std.mem.indexOf(u8, t0, miss) != null);
    try std.testing.expect(std.mem.indexOf(u8, t0, "\"selector\":\"ref\",\"value\":4000,") != null);
    {
        var row = try testSolidRow(a, t0, f.line);
        defer row.deinit();
        try std.testing.expectEqualStrings("not_solid", testStr(row.value, "result"));
        try std.testing.expectEqual(@as(i64, 2), testInt(row.value, "td"));
    }
    // An offset past the stream has no containing node.
    const r2 = try testSolidReport(s, &.{"--at=0xffffffff"}, &bufs[2]);
    try std.testing.expectEqual(SolidOutcome{ .selected = 0, .rows = 0, .missing = 1 }, r2);
    try std.testing.expect(std.mem.indexOf(u8, bufs[2].written(), "\"containing\":null}") != null);
    // The limit keeps the first rows in stream order and the summary counts the rest.
    const r3 = try testSolidReport(s, &.{ "--td=84", "--limit=2" }, &bufs[3]);
    try std.testing.expectEqual(SolidOutcome{ .selected = 4, .rows = 2, .missing = 0 }, r3);
    const t3 = bufs[3].written();
    try std.testing.expectEqual(@as(usize, 2), std.mem.count(u8, t3, "\"record\":\"owner\""));
    try std.testing.expect(std.mem.indexOf(u8, t3, "\"selected\":4,\"rows\":2,\"truncated\":true,") != null);
    var row = try testSolidRow(a, t3, f.bare);
    row.deinit();
    try std.testing.expectError(error.TestUnexpectedResult, testSolidRow(a, t3, f.broken));
}

/// A stream for the census tests. `finish` appends a reference list in which reference `r`
/// names address 0x1000 `r`.
pub const TestCensus = struct {
    s: TestStream = .{},
    tree: Tree = undefined,
    parsed: bool = false,
    def_offs: std.AutoHashMap(u64, usize),
    ref_off: usize = 0,
    entries: usize = 0,
    /// `Complete.k` for `TestComplete`.
    k: f64 = 1,
    /// `DefWalk.acis` for `TestComplete`.
    acis: bool = true,

    pub fn init() TestCensus {
        return .{ .def_offs = .init(std.testing.allocator) };
    }
    pub fn deinit(self: *TestCensus) void {
        if (self.parsed) testFreeTree(&self.tree);
        self.def_offs.deinit();
        self.s.deinit();
    }
    pub fn ref(self: *TestCensus, off: usize, r: u16) usize {
        std.mem.writeInt(u16, self.s.buf.items[off + 0x1a ..][0..2], r, .little);
        return off;
    }
    /// A layer named "L" with kind byte `kind`, 1 for design and 2 for sheet.
    pub fn layer(self: *TestCensus, kind: u8, r: u16) !usize {
        const q = layer_name_offsets[0];
        const off = try self.s.node(q + 4 + 2 + 4, 31);
        const b = self.s.buf.items;
        std.mem.writeInt(u32, b[off + q ..][0..4], 2, .little);
        b[off + q + 4] = 'L';
        b[off + q - layer_kind_before_name] = kind;
        return self.ref(off, r);
    }
    pub fn container(self: *TestCensus, td: u8, r: u16) !usize {
        return self.ref(try self.s.node(min_node_size, td), r);
    }
    pub fn inst(self: *TestCensus, target: u32) !usize {
        const off = try self.s.node(280, 15);
        std.mem.writeInt(u32, self.s.buf.items[off + 142 ..][0..4], target, .little);
        return off;
    }
    /// A td40 mesh with ref `r`, the vertices `verts` in mm and its +156 cube at their extent,
    /// then one td41 child per face with 1-based indices. The caller closes it.
    pub fn mesh40(self: *TestCensus, r: u16, verts: []const [3]f64, faces: []const []const u32) !usize {
        const off = try self.s.node(mesh.vertex_at + mesh.vertex_size * verts.len, mesh.node_type);
        const b = self.s.buf.items;
        std.mem.writeInt(u32, b[off + mesh.count_at ..][0..4], @intCast(verts.len), .little);
        var lo = verts[0];
        var hi = verts[0];
        for (verts, 0..) |p, k| for (0..3) |i| {
            self.s.put(off + mesh.vertex_at + mesh.vertex_size * k + 8 * i, p[i]);
            lo[i] = @min(lo[i], p[i]);
            hi[i] = @max(hi[i], p[i]);
        };
        for ([6]f64{ hi[0], hi[1], hi[2], lo[0], lo[1], lo[2] }, 0..) |v, j| self.s.put(off + mesh.cube_at + 8 * j, v);
        for (faces) |f| {
            const fo = try self.s.node(mesh.face_index_at + 4 * f.len, mesh.face_type);
            std.mem.writeInt(u16, self.s.buf.items[fo + mesh.face_count_at ..][0..2], @intCast(f.len), .little);
            for (f, 0..) |ix, q| std.mem.writeInt(u32, self.s.buf.items[fo + mesh.face_index_at + 4 * q ..][0..4], ix, .little);
        }
        return self.ref(off, r);
    }
    pub fn box(self: *TestCensus) !usize {
        const off = try self.s.extrude(.{ 0, 0, 0 });
        _ = try self.s.lattice(&test_box, .{ 0, 0, 10 });
        try self.s.end();
        return off;
    }
    /// Close the stream, parse it, append a reference list of `entries` entries and classify
    /// the tree with it. The entries in `unlisted` hold address 0.
    pub fn finish(self: *TestCensus, entries: usize, unlisted: []const u16) !void {
        const a = std.testing.allocator;
        try self.s.end();
        self.tree = try parseTree(a, self.s.buf.items);
        self.parsed = true;
        self.ref_off = self.s.buf.items.len - 84;
        self.entries = entries;
        try self.s.buf.appendNTimes(a, 0, 12 * entries);
        for (1..entries) |r| {
            if (std.mem.indexOfScalar(u16, unlisted, @intCast(r)) != null) continue;
            std.mem.writeInt(u64, self.s.buf.items[self.ref_off + 84 + 12 * r ..][0..8], 0x1000 * r, .little);
        }
        for (self.tree.off, self.tree.td) |o, t| {
            if (t != 16) continue;
            if (addrOf(self.s.buf.items, self.ref_off, entries, o)) |ad| try self.def_offs.put(ad, o);
        }
        try treeClassify(a, &self.tree, self.s.buf.items, .{ .ref_off = self.ref_off, .ref_entries = entries, .def_offs = &self.def_offs });
    }
    pub fn report(self: *TestCensus, argv: []const []const u8, out: *std.Io.Writer.Allocating) !SolidOutcome {
        var why: []const u8 = "";
        const q = try parseSolidQuery(argv, &why);
        const refs = CensusRefs{ .ref_off = self.ref_off, .ref_entries = self.entries, .def_offs = &self.def_offs };
        return censusReport(std.testing.allocator, &out.writer, self.s.buf.items, &self.tree, null, &q, solid_test_head, refs, .{ .offset = self.ref_off, .entries = self.entries });
    }
};

const test_census_all = [_][]const u8{ "--schema=vwx-census/1", "--td=24", "--td=84" };

/// The first row of `record` in `text`, parsed.
fn testCensusRecord(a: Allocator, text: []const u8, record: []const u8) !std.json.Parsed(std.json.Value) {
    var lines = std.mem.splitScalar(u8, text, '\n');
    while (lines.next()) |l| {
        if (l.len == 0) continue;
        const p = try std.json.parseFromSlice(std.json.Value, a, l, .{});
        if (std.mem.eql(u8, p.value.object.get("record").?.string, record)) return p;
        p.deinit();
    }
    return error.TestUnexpectedResult;
}

/// Check the owner row of `off`: its category, status, instances, eligible and the
/// suppressed count of each cause in `suppressed`, in `CensusCause` order. A status other
/// than ok checks that the counts are null.
fn testCensusOwner(text: []const u8, off: usize, category: []const u8, status: []const u8, instances: i64, eligible: i64, suppressed: [census_causes]i64) !void {
    const a = std.testing.allocator;
    var p = try testSolidRow(a, text, off);
    defer p.deinit();
    const v = p.value;
    std.testing.expectEqualStrings(category, testStr(v, "category")) catch |err| {
        std.debug.print("owner {d}\n", .{off});
        return err;
    };
    try std.testing.expectEqualStrings(status, testStr(v, "status"));
    try std.testing.expectEqualStrings("unknown", testStr(v, "native"));
    if (!std.mem.eql(u8, status, "ok")) {
        try std.testing.expect(v.object.get("instances").? == .null);
        try std.testing.expect(v.object.get("eligible").? == .null);
        try std.testing.expect(v.object.get("policy_suppressed").? == .null);
        return;
    }
    std.testing.expectEqual(instances, testInt(v, "instances")) catch |err| {
        std.debug.print("owner {d}\n", .{off});
        return err;
    };
    try std.testing.expectEqual(eligible, testInt(v, "eligible"));
    const ps = v.object.get("policy_suppressed").?;
    inline for (@typeInfo(CensusCause).@"enum".fields) |f| try std.testing.expectEqual(suppressed[f.value], testInt(ps, f.name));
}

test "censusReport: nested placements multiply, two parents add, unreached definitions count 0, and an outer owner with operands is one row" {
    const a = std.testing.allocator;
    var c = TestCensus.init();
    defer c.deinit();
    // A design layer holds a box, a CSG tree with two operands, a box in two groups, a wall
    // CSG tree, A directly and in a group, and B.
    _ = try c.layer(1, 1);
    const top = try c.box();
    const csg = try c.s.node(300, csg_tree_node);
    const op1 = try c.box();
    _ = try c.box();
    try c.s.end();
    _ = try c.container(11, 2);
    _ = try c.container(11, 3);
    const grouped = try c.box();
    try c.s.end();
    try c.s.end();
    _ = try c.container(68, 4);
    const wall = try c.s.node(300, csg_tree_node);
    try c.s.end();
    try c.s.end();
    _ = try c.inst(10);
    _ = try c.container(11, 5);
    _ = try c.inst(10);
    try c.s.end();
    _ = try c.inst(11);
    try c.s.end();
    // A sheet layer places U and C.
    _ = try c.layer(2, 6);
    const sheet_box = try c.box();
    _ = try c.inst(13);
    _ = try c.inst(12);
    try c.s.end();
    // A holds a box and C 3 times. B holds C twice. C holds a box. U holds a box and C.
    _ = try c.container(16, 10);
    const in_a = try c.box();
    for (0..3) |_| _ = try c.inst(12);
    try c.s.end();
    _ = try c.container(16, 11);
    for (0..2) |_| _ = try c.inst(12);
    try c.s.end();
    _ = try c.container(16, 12);
    const in_c = try c.box();
    try c.s.end();
    _ = try c.container(16, 13);
    const in_u = try c.box();
    _ = try c.inst(12);
    try c.s.end();
    try c.finish(16, &.{});

    var out: std.Io.Writer.Allocating = .init(a);
    defer out.deinit();
    const res = try c.report(&test_census_all, &out);
    try std.testing.expectEqual(SolidOutcome{ .selected = 10, .rows = 8, .missing = 0 }, res);
    const text = out.written();
    const none: [census_causes]i64 = @splat(0);
    try testCensusOwner(text, top, "design_direct", "ok", 1, 1, none);
    try testCensusOwner(text, csg, "design_direct", "ok", 1, 1, none);
    try testCensusOwner(text, grouped, "design_group_chain", "ok", 1, 1, none);
    try testCensusOwner(text, wall, "wall_body", "ok", 1, 0, .{ 0, 1, 0, 0, 0 });
    try testCensusOwner(text, sheet_box, "sheet_layer", "ok", 0, 0, none);
    // A: the layer and the group. C: 3 per A and 2 per B.
    try testCensusOwner(text, in_a, "definition_3d_only", "ok", 2, 2, none);
    try testCensusOwner(text, in_c, "definition_3d_only", "ok", 8, 8, none);
    try testCensusOwner(text, in_u, "definition_3d_only", "ok", 0, 0, none);
    {
        var p = try testSolidRow(a, text, csg);
        defer p.deinit();
        const sel = p.value.object.get("selected").?;
        try std.testing.expectEqual(@as(i64, 3), testInt(sel, "count"));
        try std.testing.expectEqual(@as(i64, @intCast(op1)), sel.object.get("offsets").?.array.items[1].integer);
    }
    var d = try testCensusRecord(a, text, "document");
    defer d.deinit();
    try std.testing.expectEqual(@as(i64, 4), testInt(d.value, "definitions"));
    try std.testing.expectEqual(@as(i64, 4), testInt(d.value, "addressed_definitions"));
    try std.testing.expectEqual(@as(i64, 3), testInt(d.value, "reached_definitions"));
    try std.testing.expectEqual(@as(i64, 11), testInt(d.value, "instances"));
    try std.testing.expectEqual(@as(i64, 11), testInt(d.value, "resolved"));
    var sm = try testCensusRecord(a, text, "summary");
    defer sm.deinit();
    const by = sm.value.object.get("by_category").?;
    const d3 = by.object.get("definition_3d_only").?;
    try std.testing.expectEqual(@as(i64, 3), testInt(d3, "owners"));
    try std.testing.expectEqual(@as(i64, 10), testInt(d3, "instances"));
    try std.testing.expectEqual(@as(i64, 2), testInt(by.object.get("design_direct").?, "owners"));
    try std.testing.expectEqual(@as(i64, 8), testInt(sm.value, "owners"));
}

test "censusReport: R4 in a plug-in and in a hybrid definition, a component group and an unaddressed container suppress their routes by cause" {
    const a = std.testing.allocator;
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    // P draws a td5, so R4 leaves out its instance of the 3D-only D. Q draws no 2D.
    _ = try c.container(parametric_node, 2);
    _ = try c.s.node(188, 5);
    _ = try c.inst(10);
    const in_p = try c.box();
    try c.s.end();
    _ = try c.container(parametric_node, 3);
    _ = try c.inst(10);
    const in_q = try c.box();
    try c.s.end();
    // The wall has reference 0, so `addrOf` gives no address for it.
    _ = try c.container(68, 0);
    const in_wall = try c.box();
    _ = try c.inst(10);
    try c.s.end();
    _ = try c.inst(11);
    try c.s.end();
    // D holds a box. H holds a td5, a box, D and a component group with a box.
    _ = try c.container(16, 10);
    const in_d = try c.box();
    try c.s.end();
    _ = try c.container(16, 11);
    _ = try c.s.node(188, 5);
    const in_h = try c.box();
    _ = try c.inst(10);
    const comp = try c.container(11, 12);
    c.s.buf.items[comp + 0x2f] = 2;
    const in_comp = try c.box();
    try c.s.end();
    try c.s.end();
    try c.finish(16, &.{});

    var out: std.Io.Writer.Allocating = .init(a);
    defer out.deinit();
    _ = try c.report(&test_census_all, &out);
    const text = out.written();
    // Cause order: unaddressed, wall_body, component_group, hybrid_plugin, hybrid_definition.
    try testCensusOwner(text, in_d, "definition_3d_only", "ok", 4, 1, .{ 1, 0, 0, 1, 1 });
    try testCensusOwner(text, in_p, "hybrid_plugin_direct", "ok", 1, 0, .{ 0, 0, 0, 1, 0 });
    try testCensusOwner(text, in_q, "design_plugin_3d", "ok", 1, 1, @splat(0));
    try testCensusOwner(text, in_wall, "design_layer_container", "ok", 1, 0, .{ 1, 0, 0, 0, 0 });
    try testCensusOwner(text, in_h, "hybrid_symbol_definition", "ok", 1, 0, .{ 0, 0, 0, 0, 1 });
    try testCensusOwner(text, in_comp, "definition_component", "ok", 1, 0, .{ 0, 0, 1, 0, 0 });
    var sm = try testCensusRecord(a, text, "summary");
    defer sm.deinit();
    const d3 = sm.value.object.get("by_category").?.object.get("definition_3d_only").?;
    try std.testing.expectEqual(@as(i64, 1), testInt(d3, "eligible"));
    try std.testing.expectEqual(@as(i64, 1), testInt(d3.object.get("policy_suppressed").?, "hybrid_plugin"));
}

test "censusReport: a cycle, a reference that only Tree.by_ref resolves and a parent after its child give a status and null counts" {
    const a = std.testing.allocator;
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    _ = try c.inst(10);
    // Reference 13 holds address 0, so `symbolDefAddr` resolves no definition for M.
    _ = try c.inst(13);
    const bad_inst = try c.inst(14);
    const bad_box = try c.box();
    try c.s.end();
    // X holds a box and Y. Y holds X and Z. V and W place each other and no layer places them.
    _ = try c.container(16, 10);
    const in_x = try c.box();
    _ = try c.inst(11);
    try c.s.end();
    _ = try c.container(16, 11);
    _ = try c.inst(10);
    _ = try c.inst(12);
    try c.s.end();
    _ = try c.container(16, 12);
    const in_z = try c.box();
    try c.s.end();
    _ = try c.container(16, 13);
    const in_m = try c.box();
    try c.s.end();
    _ = try c.container(16, 14);
    const in_n = try c.box();
    try c.s.end();
    _ = try c.container(16, 15);
    const in_v = try c.box();
    _ = try c.inst(16);
    try c.s.end();
    _ = try c.container(16, 16);
    _ = try c.inst(15);
    try c.s.end();
    try c.finish(17, &.{13});
    // `parseTree` gives a parent a lower index than its child. Point two parents forward.
    for ([_]usize{ bad_inst, bad_box }) |o| {
        const i = c.tree.by_off.get(o).?;
        c.tree.parent[i] = i + 1;
    }

    var out: std.Io.Writer.Allocating = .init(a);
    defer out.deinit();
    _ = try c.report(&test_census_all, &out);
    const text = out.written();
    const none: [census_causes]i64 = @splat(0);
    try testCensusOwner(text, in_x, "definition_3d_only", "cycle", 0, 0, none);
    try testCensusOwner(text, in_z, "definition_3d_only", "cycle", 0, 0, none);
    try testCensusOwner(text, in_m, "definition_3d_only", "missing_ref", 0, 0, none);
    try testCensusOwner(text, in_n, "definition_3d_only", "malformed", 0, 0, none);
    try testCensusOwner(text, bad_box, "resource", "malformed", 0, 0, none);
    try testCensusOwner(text, in_v, "definition_3d_only", "ok", 0, 0, none);
    var d = try testCensusRecord(a, text, "document");
    defer d.deinit();
    try std.testing.expectEqual(@as(i64, 7), testInt(d.value, "definitions"));
    try std.testing.expectEqual(@as(i64, 7), testInt(d.value, "addressed_definitions"));
    try std.testing.expectEqual(@as(i64, 5), testInt(d.value, "reached_definitions"));
    try std.testing.expectEqual(@as(i64, 8), testInt(d.value, "instances"));
    try std.testing.expectEqual(@as(i64, 7), testInt(d.value, "resolved"));
    try std.testing.expectEqual(@as(i64, 1), testInt(d.value, "name_only"));
    try std.testing.expectEqual(@as(i64, 1), testInt(d.value, "malformed"));
    const st = d.value.object.get("definitions_by_status").?;
    try std.testing.expectEqual(@as(i64, 2), testInt(st, "ok"));
    try std.testing.expectEqual(@as(i64, 3), testInt(st, "cycle"));
    try std.testing.expectEqual(@as(i64, 1), testInt(st, "missing_ref"));
    try std.testing.expectEqual(@as(i64, 1), testInt(st, "malformed"));
    var sm = try testCensusRecord(a, text, "summary");
    defer sm.deinit();
    const by = sm.value.object.get("by_status").?;
    try std.testing.expectEqual(@as(i64, 1), testInt(by, "ok"));
    try std.testing.expectEqual(@as(i64, 2), testInt(by, "cycle"));
    try std.testing.expectEqual(@as(i64, 2), testInt(by, "malformed"));
    // Counts of other statuses stay out of the category sums.
    const d3 = sm.value.object.get("by_category").?.object.get("definition_3d_only").?;
    try std.testing.expectEqual(@as(i64, 5), testInt(d3, "owners"));
    try std.testing.expectEqual(@as(i64, 1), testInt(d3, "ok"));
}

test "censusReport: 64 levels of 2 instances give 2^63, and the next level saturates" {
    const a = std.testing.allocator;
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    _ = try c.inst(10);
    try c.s.end();
    var boxes: [2]usize = undefined;
    for (0..65) |k| {
        _ = try c.container(16, @intCast(10 + k));
        if (k < 64) for (0..2) |_| {
            _ = try c.inst(@intCast(11 + k));
        };
        if (k >= 63) boxes[k - 63] = try c.box();
        try c.s.end();
    }
    try c.finish(76, &.{});

    var out: std.Io.Writer.Allocating = .init(a);
    defer out.deinit();
    _ = try c.report(&test_census_all, &out);
    const text = out.written();
    try testCensusOwner(text, boxes[1], "definition_3d_only", "saturated", 0, 0, @splat(0));
    var p = try testSolidRow(a, text, boxes[0]);
    defer p.deinit();
    try std.testing.expectEqualStrings("ok", testStr(p.value, "status"));
    try std.testing.expect(std.mem.indexOf(u8, text, "\"instances\":9223372036854775808,\"eligible\":9223372036854775808") != null);
    var d = try testCensusRecord(a, text, "document");
    defer d.deinit();
    const st = d.value.object.get("definitions_by_status").?;
    try std.testing.expectEqual(@as(i64, 64), testInt(st, "ok"));
    try std.testing.expectEqual(@as(i64, 1), testInt(st, "saturated"));
}

test "censusReport: without a reference list each instance resolves by name alone and its definition reads missing_ref" {
    const a = std.testing.allocator;
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    _ = try c.inst(10);
    try c.s.end();
    _ = try c.container(16, 10);
    const in_d = try c.box();
    try c.s.end();
    try c.finish(11, &.{});
    var why: []const u8 = "";
    const q = try parseSolidQuery(&test_census_all, &why);
    var empty = std.AutoHashMap(u64, usize).init(a);
    defer empty.deinit();
    var out: std.Io.Writer.Allocating = .init(a);
    defer out.deinit();
    _ = try censusReport(a, &out.writer, c.s.buf.items, &c.tree, null, &q, solid_test_head, .{ .ref_off = 0, .ref_entries = 0, .def_offs = &empty }, null);
    const text = out.written();
    try testCensusOwner(text, in_d, "definition_3d_only", "missing_ref", 0, 0, @splat(0));
    var d = try testCensusRecord(a, text, "document");
    defer d.deinit();
    try std.testing.expect(d.value.object.get("reference_list").? == .null);
    try std.testing.expectEqual(@as(i64, 1), testInt(d.value, "name_only"));
    try std.testing.expectEqual(@as(i64, 0), testInt(d.value, "addressed_definitions"));
}

/// An XT body for `readXtCurvedShells` tests, in mm. `testCurvedXt` writes it as XT nodes in
/// the base layouts, and `testCurvedNode` writes the td114 node with its wireframe.
pub const TestBody = struct {
    pub const Curve = union(enum) {
        line,
        /// No curve, as on a tolerant edge.
        tolerant,
        circle: struct { c: [3]f64, n: [3]f64, x: [3]f64, r: f64 },
        ellipse: struct { c: [3]f64, n: [3]f64, x: [3]f64, r: f64, minor: f64 },
        bcurve: BCurve,
        /// The INTERSECTION of the surfaces of faces `faces`, its CHART the edge's `pts`.
        intersection: struct { faces: [2]usize, chordal: f64 },
    };
    /// A B_CURVE of `pts`, with weights `w` when rational, on distinct knots with
    /// multiplicities. When `trim` is set, the edge curve is a TRIMMED_CURVE with those parameters.
    pub const BCurve = struct { pts: []const [3]f64, w: ?[]const f64 = null, knots: []const f64, mult: []const u16, closed: bool = false, trim: ?[2]f64 = null };
    /// `pts` run in the edge direction from vertex `a` to vertex `b`. A ring has no vertex
    /// and repeats its first point at the end.
    pub const BodyEdge = struct { curve: Curve, a: ?usize = null, b: ?usize = null, pts: []const [3]f64 };
    /// The fin's SP_CURVE: a B-spline in the (u, v) of its face's surface, on distinct knots
    /// with multiplicities, trimmed to `t`. KNOT_SET and KNOT_MULT end with `pad` entries past
    /// the knot count, each knot -31415800000000 of multiplicity 0.
    pub const Sp = struct { uv: []const [2]f64, knots: []const f64, mult: []const u16, t: [2]f64, pad: usize = 0 };
    pub const Use = struct { e: usize, fwd: bool, sp: ?Sp = null };
    pub const Surface = union(enum) {
        plane: struct { p: [3]f64, n: [3]f64, x: [3]f64 },
        cylinder: struct { p: [3]f64, axis: [3]f64, r: f64, x: [3]f64 },
        /// Radius `r` at `p`, widening by `sin / cos` along `axis`.
        cone: struct { p: [3]f64, axis: [3]f64, r: f64, sin: f64, cos: f64, x: [3]f64 },
        sphere: struct { p: [3]f64, axis: [3]f64, r: f64, x: [3]f64 },
        /// The tube of radius `b` about the circle of radius `r` about `axis` at `p`.
        torus: struct { p: [3]f64, axis: [3]f64, r: f64, b: f64, x: [3]f64 },
        /// A bilinear B_SURFACE over the square of side `2 half` at `p` spanned by `x` and
        /// `n × x`. Its normal is `n`.
        bplane: struct { p: [3]f64, n: [3]f64, x: [3]f64, half: f64 },
        /// A B_SURFACE net of `n[0]` x `n[1]` points, v fastest, with weights `w` when
        /// rational, on distinct knots with multiplicities. A `closed` direction is written
        /// periodic and closed, as the rosetta loft nurbs.loft.closed has it.
        bnet: struct { n: [2]u32, pts: []const [3]f64, w: ?[]const f64 = null, knots: [2][]const f64, mult: [2][]const u16, closed: [2]bool = .{ false, false } },
        /// A SWEPT_SURF of `section` along the unit `d`, with no scale.
        swept: struct { section: BCurve, d: [3]f64 },
        /// A SPUN_SURF of the ELLIPSE about centre `c` (normal `n`, major axis `x`, radii `r`
        /// and `minor`) spun about `axis` through `base`.
        spun: struct { base: [3]f64, axis: [3]f64, c: [3]f64, n: [3]f64, x: [3]f64, r: f64, minor: f64 },
    };
    /// Each of `poles` is a loop of one fin with no edge at that vertex.
    pub const Face = struct { s: Surface, sense: u8 = '+', loops: []const []const Use, poles: []const usize = &.{} };

    v: []const [3]f64,
    e: []const BodyEdge,
    f: []const Face,
    /// Section 18, added to every XT coordinate.
    t: [3]f64 = .{ 0, 0, 0 },
    /// The REGION type of the shell: 'S' solid, 'V' void for a sheet.
    region: u8 = 'S',
    /// The faces from this index on lie in a second shell, of a second solid region.
    split: ?usize = null,
    /// The second shell of `split` lies in the first shell's region.
    cavity: bool = false,
};

const TestXtVal = union(enum) { d, p: u32, c: u8, f: f64, v: [3]f64, n: u16, i: u32 };

fn testXtNode(buf: *std.ArrayList(u8), seen: *[Xt.max_type]bool, t: u16, id: u32, vals: []const TestXtVal) !void {
    const a = std.testing.allocator;
    try buf.appendSlice(a, &std.mem.toBytes(std.mem.nativeToBig(u16, t)));
    if (!seen[t]) try buf.append(a, 0xff);
    seen[t] = true;
    try buf.appendSlice(a, &std.mem.toBytes(std.mem.nativeToBig(u16, @intCast(id + 1))));
    for (vals) |val| switch (val) {
        .d => try buf.appendSlice(a, "\x00\x00\x00\x00"),
        .p => |p| try buf.appendSlice(a, &std.mem.toBytes(std.mem.nativeToBig(u16, @intCast(p + 1)))),
        .c => |c| try buf.append(a, c),
        .f => |f| try buf.appendSlice(a, &std.mem.toBytes(std.mem.nativeToBig(u64, @bitCast(f)))),
        .v => |v| for (v) |f| try buf.appendSlice(a, &std.mem.toBytes(std.mem.nativeToBig(u64, @bitCast(f)))),
        .n => |n| try buf.appendSlice(a, &std.mem.toBytes(std.mem.nativeToBig(u16, n))),
        .i => |n| try buf.appendSlice(a, &std.mem.toBytes(std.mem.nativeToBig(u32, n))),
    };
}

/// A variable-length XT node. The u32 element count precedes the index.
fn testXtVar(buf: *std.ArrayList(u8), seen: *[Xt.max_type]bool, t: u16, id: u32, vals: []const TestXtVal) !void {
    const a = std.testing.allocator;
    try buf.appendSlice(a, &std.mem.toBytes(std.mem.nativeToBig(u16, t)));
    if (!seen[t]) try buf.append(a, 0xff);
    seen[t] = true;
    try buf.appendSlice(a, &std.mem.toBytes(std.mem.nativeToBig(u32, @intCast(vals.len))));
    try buf.appendSlice(a, &std.mem.toBytes(std.mem.nativeToBig(u16, @intCast(id + 1))));
    for (vals) |val| switch (val) {
        .n => |n| try buf.appendSlice(a, &std.mem.toBytes(std.mem.nativeToBig(u16, n))),
        .f => |f| try buf.appendSlice(a, &std.mem.toBytes(std.mem.nativeToBig(u64, @bitCast(f)))),
        else => unreachable,
    };
}

/// Write `body` as an XT stream. Node 0 is the null pointer, so ids start at 1.
/// A fin ends at its vertex. A ring fin has no vertex.
fn testCurvedXt(buf: *std.ArrayList(u8), body: TestBody) !void {
    const a = std.testing.allocator;
    try buf.appendSlice(a, "PS\x00\x00" ++ "\x00\x01x" ++ "\x00\x00\x00\x0dSCH_1_2_13006" ++ "\x00\x13" ++ "\x00\x00\x00\x00");
    var seen: [Xt.max_type]bool = @splat(false);
    const xt = struct {
        pub fn pt(b: TestBody, p: [3]f64) [3]f64 {
            return .{ (p[0] + b.t[0]) / 1e4, (p[1] + b.t[1]) / 1e4, (p[2] + b.t[2]) / 1e4 };
        }

        /// The B_CURVE `id` and its NURBS_CURVE, BSPLINE_VERTICES, KNOT_MULT and KNOT_SET at
        /// `ns` on.
        pub fn bcurve(bf: *std.ArrayList(u8), sn: *[Xt.max_type]bool, b: TestBody, id: u32, ns: u32, c: TestBody.BCurve) !void {
            const al = std.testing.allocator;
            const hd = [_]TestXtVal{ .d, .{ .p = 0 }, .{ .p = 0 }, .{ .p = 0 }, .{ .p = 0 }, .{ .p = 0 }, .{ .c = '+' } };
            try testXtNode(bf, sn, 134, id, &(hd ++ [_]TestXtVal{ .{ .p = ns }, .{ .p = 0 } }));
            var sum: u32 = 0;
            for (c.mult) |m| sum += m;
            try testXtNode(bf, sn, 136, ns, &.{
                .{ .n = @intCast(sum - c.pts.len - 1) }, .{ .i = @intCast(c.pts.len) },    .{ .n = if (c.w == null) 3 else 4 }, .{ .i = @intCast(c.knots.len) }, .{ .c = 0 },
                .{ .c = 0 },                             .{ .c = @intFromBool(c.closed) }, .{ .c = @intFromBool(c.w != null) }, .{ .c = 0 },                     .{ .p = ns + 1 },
                .{ .p = ns + 2 },                        .{ .p = ns + 3 },
            });
            var vals: std.ArrayList(TestXtVal) = .empty;
            defer vals.deinit(al);
            for (c.pts, 0..) |q, k| {
                const w = if (c.w) |ws| ws[k] else 1;
                for (pt(b, q)) |e| try vals.append(al, .{ .f = e * w });
                if (c.w != null) try vals.append(al, .{ .f = w });
            }
            try testXtVar(bf, sn, 45, ns + 1, vals.items);
            vals.clearRetainingCapacity();
            for (c.mult) |m| try vals.append(al, .{ .n = m });
            try testXtVar(bf, sn, 127, ns + 2, vals.items);
            vals.clearRetainingCapacity();
            for (c.knots) |k| try vals.append(al, .{ .f = k });
            try testXtVar(bf, sn, 128, ns + 3, vals.items);
        }
    };
    var nfins: u32 = 0;
    var nloops: u32 = 0;
    for (body.f) |f| {
        nloops += @intCast(f.loops.len + f.poles.len);
        nfins += @intCast(f.poles.len);
        for (f.loops) |l| nfins += @intCast(l.len);
    }
    const nf: u32 = @intCast(body.f.len);
    const ne: u32 = @intCast(body.e.len);
    const nv: u32 = @intCast(body.v.len);
    // Ids by kind.
    const region: u32 = 1;
    const shell: u32 = 2;
    const face0: u32 = 3;
    const surf0 = face0 + nf;
    const loop0 = surf0 + nf;
    const fin0 = loop0 + nloops;
    const edge0 = fin0 + nfins;
    const curve0 = edge0 + ne;
    const vert0 = curve0 + ne;
    const point0 = vert0 + nv;
    var extra = point0 + nv;
    try testXtNode(buf, &seen, 19, region, &.{ .d, .{ .p = 0 }, .{ .p = 0 }, .{ .p = 0 }, .{ .p = 0 }, .{ .p = 0 }, .{ .c = body.region } });
    try testXtNode(buf, &seen, 13, shell, &.{ .d, .{ .p = 0 }, .{ .p = 0 }, .{ .p = 0 }, .{ .p = 0 }, .{ .p = 0 }, .{ .p = 0 }, .{ .p = region }, .{ .p = 0 } });
    const shell2 = extra;
    if (body.split != null) {
        try testXtNode(buf, &seen, 19, extra + 1, &.{ .d, .{ .p = 0 }, .{ .p = 0 }, .{ .p = 0 }, .{ .p = 0 }, .{ .p = 0 }, .{ .c = 'S' } });
        try testXtNode(buf, &seen, 13, shell2, &.{ .d, .{ .p = 0 }, .{ .p = 0 }, .{ .p = 0 }, .{ .p = 0 }, .{ .p = 0 }, .{ .p = 0 }, .{ .p = if (body.cavity) region else extra + 1 }, .{ .p = 0 } });
        extra += 2;
    }
    // The two fins of each edge, in use order.
    const edge_fins = try a.alloc([2]u32, ne);
    defer a.free(edge_fins);
    @memset(edge_fins, .{ 0, 0 });
    var fin = fin0;
    var loop = loop0;
    for (body.f, 0..) |f, fi| {
        try testXtNode(buf, &seen, 14, face0 + @as(u32, @intCast(fi)), &.{ .d, .{ .p = 0 }, .{ .f = 0 }, .{ .p = 0 }, .{ .p = 0 }, .{ .p = if (f.loops.len + f.poles.len == 0) 0 else loop }, .{ .p = if (body.split != null and fi >= body.split.?) shell2 else shell }, .{ .p = surf0 + @as(u32, @intCast(fi)) }, .{ .c = f.sense }, .{ .p = 0 }, .{ .p = 0 }, .{ .p = 0 }, .{ .p = 0 }, .{ .p = 0 } });
        for (f.loops, 0..) |l, li| {
            const next: u32 = if (li + 1 < f.loops.len + f.poles.len) loop + 1 else 0;
            try testXtNode(buf, &seen, 15, loop, &.{ .d, .{ .p = 0 }, .{ .p = fin }, .{ .p = face0 + @as(u32, @intCast(fi)) }, .{ .p = next } });
            for (l) |u| {
                if (edge_fins[u.e][0] == 0) edge_fins[u.e][0] = fin else edge_fins[u.e][1] = fin;
                fin += 1;
            }
            loop += 1;
        }
        for (0..f.poles.len) |pi| {
            const next: u32 = if (pi + 1 < f.poles.len) loop + 1 else 0;
            try testXtNode(buf, &seen, 15, loop, &.{ .d, .{ .p = 0 }, .{ .p = fin }, .{ .p = face0 + @as(u32, @intCast(fi)) }, .{ .p = next } });
            fin += 1;
            loop += 1;
        }
    }
    fin = fin0;
    loop = loop0;
    for (body.f, 0..) |f, fi| {
        for (f.loops) |l| {
            for (l, 0..) |u, i| {
                const e = body.e[u.e];
                const end = if (u.fwd) e.b else e.a;
                const other = if (edge_fins[u.e][0] == fin) edge_fins[u.e][1] else edge_fins[u.e][0];
                const fwd = fin0 + @as(u32, @intCast(fin - fin0 - i + (i + 1) % l.len));
                const back = fin0 + @as(u32, @intCast(fin - fin0 - i + (i + l.len - 1) % l.len));
                const tc: u32 = if (u.sp != null) extra else 0;
                try testXtNode(buf, &seen, 17, fin, &.{ .{ .p = 0 }, .{ .p = loop }, .{ .p = fwd }, .{ .p = back }, .{ .p = if (end) |v| vert0 + @as(u32, @intCast(v)) else 0 }, .{ .p = other }, .{ .p = edge0 + @as(u32, @intCast(u.e)) }, .{ .p = tc }, .{ .p = 0 }, .{ .c = if (u.fwd) '+' else '-' } });
                if (u.sp) |sp| {
                    // TRIMMED_CURVE, SP_CURVE, B_CURVE, NURBS_CURVE, BSPLINE_VERTICES, KNOT_MULT, KNOT_SET.
                    extra += 7;
                    const head = [_]TestXtVal{ .d, .{ .p = 0 }, .{ .p = 0 }, .{ .p = 0 }, .{ .p = 0 }, .{ .p = 0 }, .{ .c = '+' } };
                    try testXtNode(buf, &seen, 133, tc, &(head ++ [_]TestXtVal{ .{ .p = tc + 1 }, .{ .v = .{ 0, 0, 0 } }, .{ .v = .{ 0, 0, 0 } }, .{ .f = sp.t[0] }, .{ .f = sp.t[1] } }));
                    try testXtNode(buf, &seen, 137, tc + 1, &(head ++ [_]TestXtVal{ .{ .p = surf0 + @as(u32, @intCast(fi)) }, .{ .p = tc + 2 }, .{ .p = 0 }, .{ .f = 0 } }));
                    try testXtNode(buf, &seen, 134, tc + 2, &(head ++ [_]TestXtVal{ .{ .p = tc + 3 }, .{ .p = 0 } }));
                    var sum: u32 = 0;
                    for (sp.mult) |m| sum += m;
                    try testXtNode(buf, &seen, 136, tc + 3, &.{
                        .{ .n = @intCast(sum - sp.uv.len - 1) }, .{ .i = @intCast(sp.uv.len) }, .{ .n = 2 },     .{ .i = @intCast(sp.knots.len) }, .{ .c = 0 },
                        .{ .c = 0 },                                .{ .c = 0 },                         .{ .c = 0 },     .{ .c = 0 },                         .{ .p = tc + 4 },
                        .{ .p = tc + 5 },                           .{ .p = tc + 6 },
                    });
                    var vals: std.ArrayList(TestXtVal) = .empty;
                    defer vals.deinit(a);
                    for (sp.uv) |q| try vals.appendSlice(a, &.{ .{ .f = q[0] }, .{ .f = q[1] } });
                    try testXtVar(buf, &seen, 45, tc + 4, vals.items);
                    vals.clearRetainingCapacity();
                    for (sp.mult) |m| try vals.append(a, .{ .n = m });
                    try vals.appendNTimes(a, .{ .n = 0 }, sp.pad);
                    try testXtVar(buf, &seen, 127, tc + 5, vals.items);
                    vals.clearRetainingCapacity();
                    for (sp.knots) |k| try vals.append(a, .{ .f = k });
                    try vals.appendNTimes(a, .{ .f = -31415800000000 }, sp.pad);
                    try testXtVar(buf, &seen, 128, tc + 6, vals.items);
                }
                fin += 1;
            }
            loop += 1;
        }
        for (f.poles) |v| {
            try testXtNode(buf, &seen, 17, fin, &.{ .{ .p = 0 }, .{ .p = loop }, .{ .p = fin }, .{ .p = fin }, .{ .p = vert0 + @as(u32, @intCast(v)) }, .{ .p = 0 }, .{ .p = 0 }, .{ .p = 0 }, .{ .p = 0 }, .{ .c = '+' } });
            fin += 1;
            loop += 1;
        }
    }
    for (body.e, 0..) |e, i| {
        const id = @as(u32, @intCast(i));
        try testXtNode(buf, &seen, 16, edge0 + id, &.{ .d, .{ .p = 0 }, .{ .f = 0 }, .{ .p = edge_fins[i][0] }, .{ .p = 0 }, .{ .p = 0 }, .{ .p = if (e.curve == .tolerant) 0 else curve0 + id }, .{ .p = 0 }, .{ .p = 0 }, .{ .p = 0 } });
        const head = [_]TestXtVal{ .d, .{ .p = 0 }, .{ .p = 0 }, .{ .p = 0 }, .{ .p = 0 }, .{ .p = 0 }, .{ .c = '+' } };
        switch (e.curve) {
            .tolerant => {},
            .line => {
                const p = e.pts[0];
                const q = e.pts[e.pts.len - 1];
                const d = sub3(q, p);
                const len = @sqrt(dot3(d, d));
                try testXtNode(buf, &seen, 30, curve0 + id, &(head ++ [_]TestXtVal{ .{ .v = xt.pt(body, p) }, .{ .v = .{ d[0] / len, d[1] / len, d[2] / len } } }));
            },
            .circle => |c| try testXtNode(buf, &seen, 31, curve0 + id, &(head ++ [_]TestXtVal{ .{ .v = xt.pt(body, c.c) }, .{ .v = c.n }, .{ .v = c.x }, .{ .f = c.r / 1e4 } })),
            .ellipse => |c| try testXtNode(buf, &seen, 32, curve0 + id, &(head ++ [_]TestXtVal{ .{ .v = xt.pt(body, c.c) }, .{ .v = c.n }, .{ .v = c.x }, .{ .f = c.r / 1e4 }, .{ .f = c.minor / 1e4 } })),
            .bcurve => |c| {
                if (c.trim) |tr| {
                    try testXtNode(buf, &seen, 133, curve0 + id, &(head ++ [_]TestXtVal{ .{ .p = extra }, .{ .v = .{ 0, 0, 0 } }, .{ .v = .{ 0, 0, 0 } }, .{ .f = tr[0] }, .{ .f = tr[1] } }));
                    try xt.bcurve(buf, &seen, body, extra, extra + 1, c);
                    extra += 5;
                } else {
                    try xt.bcurve(buf, &seen, body, curve0 + id, extra, c);
                    extra += 4;
                }
            },
            .intersection => |c| {
                try testXtNode(buf, &seen, 38, curve0 + id, &(head ++ [_]TestXtVal{ .{ .p = surf0 + @as(u32, @intCast(c.faces[0])) }, .{ .p = surf0 + @as(u32, @intCast(c.faces[1])) }, .{ .p = extra }, .{ .p = 0 }, .{ .p = 0 } }));
                // The CHART is a variable node of its points: base parameter, base scale, point
                // count, chordal error, angular error and two parameter errors precede them.
                try buf.appendSlice(a, &std.mem.toBytes(std.mem.nativeToBig(u16, 40)));
                if (!seen[40]) try buf.append(a, 0xff);
                seen[40] = true;
                try buf.appendSlice(a, &std.mem.toBytes(std.mem.nativeToBig(u32, @intCast(e.pts.len))));
                try buf.appendSlice(a, &std.mem.toBytes(std.mem.nativeToBig(u16, @intCast(extra + 1))));
                const f64s = struct {
                    pub fn put(bf: *std.ArrayList(u8), fs: []const f64) !void {
                        for (fs) |f| try bf.appendSlice(std.testing.allocator, &std.mem.toBytes(std.mem.nativeToBig(u64, @bitCast(f))));
                    }
                };
                try f64s.put(buf, &.{ 0, 1 });
                try buf.appendSlice(a, &std.mem.toBytes(std.mem.nativeToBig(u32, @intCast(e.pts.len))));
                try f64s.put(buf, &.{ c.chordal / 1e4, 0, 0, 0 });
                for (e.pts) |q| try f64s.put(buf, &xt.pt(body, q));
                extra += 1;
            },
        }
    }
    for (body.v, 0..) |p, i| {
        const id = @as(u32, @intCast(i));
        try testXtNode(buf, &seen, 18, vert0 + id, &.{ .d, .{ .p = 0 }, .{ .p = 0 }, .{ .p = 0 }, .{ .p = 0 }, .{ .p = point0 + id }, .{ .f = 0 }, .{ .p = 0 } });
        try testXtNode(buf, &seen, 29, point0 + id, &.{ .d, .{ .p = 0 }, .{ .p = 0 }, .{ .p = 0 }, .{ .p = 0 }, .{ .v = xt.pt(body, p) } });
    }
    for (body.f, 0..) |f, i| {
        const id = surf0 + @as(u32, @intCast(i));
        const head = [_]TestXtVal{ .d, .{ .p = 0 }, .{ .p = 0 }, .{ .p = 0 }, .{ .p = 0 }, .{ .p = 0 }, .{ .c = '+' } };
        switch (f.s) {
            .plane => |s| try testXtNode(buf, &seen, 50, id, &(head ++ [_]TestXtVal{ .{ .v = xt.pt(body, s.p) }, .{ .v = s.n }, .{ .v = s.x } })),
            .cylinder => |s| try testXtNode(buf, &seen, 51, id, &(head ++ [_]TestXtVal{ .{ .v = xt.pt(body, s.p) }, .{ .v = s.axis }, .{ .f = s.r / 1e4 }, .{ .v = s.x } })),
            .cone => |s| try testXtNode(buf, &seen, 52, id, &(head ++ [_]TestXtVal{ .{ .v = xt.pt(body, s.p) }, .{ .v = s.axis }, .{ .f = s.r / 1e4 }, .{ .f = s.sin }, .{ .f = s.cos }, .{ .v = s.x } })),
            .sphere => |s| try testXtNode(buf, &seen, 53, id, &(head ++ [_]TestXtVal{ .{ .v = xt.pt(body, s.p) }, .{ .f = s.r / 1e4 }, .{ .v = s.axis }, .{ .v = s.x } })),
            .torus => |s| try testXtNode(buf, &seen, 54, id, &(head ++ [_]TestXtVal{ .{ .v = xt.pt(body, s.p) }, .{ .v = s.axis }, .{ .f = s.r / 1e4 }, .{ .f = s.b / 1e4 }, .{ .v = s.x } })),
            .bplane => |s| {
                // NURBS_SURF, BSPLINE_VERTICES, KNOT_MULT and KNOT_SET follow the points.
                const ns = extra;
                extra += 4;
                try testXtNode(buf, &seen, 124, id, &(head ++ [_]TestXtVal{ .{ .p = ns }, .{ .p = 0 } }));
                try testXtNode(buf, &seen, 126, ns, &.{
                    .{ .c = 0 }, .{ .c = 0 },      .{ .n = 1 },      .{ .n = 1 },      .{ .i = 2 },      .{ .i = 2 },      .{ .c = 0 },
                    .{ .c = 0 }, .{ .i = 2 },      .{ .i = 2 },      .{ .c = 0 },      .{ .c = 0 },      .{ .c = 0 },      .{ .c = 0 },
                    .{ .n = 3 }, .{ .p = ns + 1 }, .{ .p = ns + 2 }, .{ .p = ns + 2 }, .{ .p = ns + 3 }, .{ .p = ns + 3 },
                });
                // v runs fastest in the net.
                const y = cross3(s.n, s.x);
                var net: [12]TestXtVal = undefined;
                for (0..2) |iu| for (0..2) |iv| {
                    const su: f64 = if (iu == 0) -s.half else s.half;
                    const sv: f64 = if (iv == 0) -s.half else s.half;
                    const q = xt.pt(body, .{ s.p[0] + su * s.x[0] + sv * y[0], s.p[1] + su * s.x[1] + sv * y[1], s.p[2] + su * s.x[2] + sv * y[2] });
                    for (0..3) |c| net[3 * (2 * iu + iv) + c] = .{ .f = q[c] };
                };
                try testXtVar(buf, &seen, 45, ns + 1, &net);
                try testXtVar(buf, &seen, 127, ns + 2, &.{ .{ .n = 2 }, .{ .n = 2 } });
                try testXtVar(buf, &seen, 128, ns + 3, &.{ .{ .f = 0 }, .{ .f = 1 } });
            },
            .spun => |s| {
                try testXtNode(buf, &seen, 68, id, &(head ++ [_]TestXtVal{ .{ .p = extra }, .{ .v = xt.pt(body, s.base) }, .{ .v = s.axis }, .{ .v = .{ 0, 0, 0 } }, .{ .v = .{ 0, 0, 0 } }, .{ .f = 0 }, .{ .f = 0 }, .{ .v = .{ 0, 0, 0 } }, .{ .f = 0 } }));
                const ch = [_]TestXtVal{ .d, .{ .p = 0 }, .{ .p = 0 }, .{ .p = 0 }, .{ .p = 0 }, .{ .p = 0 }, .{ .c = '+' } };
                try testXtNode(buf, &seen, 32, extra, &(ch ++ [_]TestXtVal{ .{ .v = xt.pt(body, s.c) }, .{ .v = s.n }, .{ .v = s.x }, .{ .f = s.r / 1e4 }, .{ .f = s.minor / 1e4 } }));
                extra += 1;
            },
            .swept => |s| {
                try testXtNode(buf, &seen, 67, id, &(head ++ [_]TestXtVal{ .{ .p = extra }, .{ .v = s.d }, .{ .f = -31415800000000 } }));
                try xt.bcurve(buf, &seen, body, extra, extra + 1, s.section);
                extra += 5;
            },
            .bnet => |s| {
                const ns = extra;
                extra += 6;
                var deg: [2]u16 = undefined;
                for (&deg, s.mult, s.n) |*d, m, n| {
                    var sum: u32 = 0;
                    for (m) |q| sum += q;
                    d.* = @intCast(sum - n - 1);
                }
                try testXtNode(buf, &seen, 124, id, &(head ++ [_]TestXtVal{ .{ .p = ns }, .{ .p = 0 } }));
                try testXtNode(buf, &seen, 126, ns, &.{
                    .{ .c = @intFromBool(s.closed[0]) }, .{ .c = @intFromBool(s.closed[1]) }, .{ .n = deg[0] }, .{ .n = deg[1] }, .{ .i = s.n[0] }, .{ .i = s.n[1] }, .{ .c = 0 },
                    .{ .c = 0 },                         .{ .i = @intCast(s.knots[0].len) },  .{ .i = @intCast(s.knots[1].len) }, .{ .c = @intFromBool(s.w != null) }, .{ .c = @intFromBool(s.closed[0]) }, .{ .c = @intFromBool(s.closed[1]) },
                    .{ .c = 0 },                         .{ .n = if (s.w == null) 3 else 4 },                              .{ .p = ns + 1 }, .{ .p = ns + 2 }, .{ .p = ns + 3 }, .{ .p = ns + 4 },
                    .{ .p = ns + 5 },
                });
                var vals: std.ArrayList(TestXtVal) = .empty;
                defer vals.deinit(a);
                // A rational point is stored multiplied by its weight.
                for (s.pts, 0..) |q, k| {
                    const w = if (s.w) |ws| ws[k] else 1;
                    for (xt.pt(body, q)) |c| try vals.append(a, .{ .f = c * w });
                    if (s.w != null) try vals.append(a, .{ .f = w });
                }
                try testXtVar(buf, &seen, 45, ns + 1, vals.items);
                for (0..2) |d| {
                    vals.clearRetainingCapacity();
                    for (s.mult[d]) |m| try vals.append(a, .{ .n = m });
                    try testXtVar(buf, &seen, 127, ns + 2 + @as(u32, @intCast(d)), vals.items);
                }
                for (0..2) |d| {
                    vals.clearRetainingCapacity();
                    for (s.knots[d]) |k| try vals.append(a, .{ .f = k });
                    try testXtVar(buf, &seen, 128, ns + 4 + @as(u32, @intCast(d)), vals.items);
                }
            },
        }
    }
    try buf.appendSlice(a, "\x00\x01\x00\x01");
}

/// A CSG owner whose result holds `body`. Section 13 lists the edges in `order`, reversed
/// where `flip` is set. Section 0 adds `extra` points after them, and section 14 holds one
/// record for those points when they fit one record.
pub fn testCurvedStream(s: *TestStream, body: TestBody, order: []const usize, flip: []const bool, extra: []const [3]f64) !usize {
    const a = std.testing.allocator;
    const owner = try s.node(300, csg_tree_node);
    var p0 = std.ArrayList(u8).empty;
    defer p0.deinit(a);
    var r13 = std.ArrayList(u8).empty;
    defer r13.deinit(a);
    var r14 = std.ArrayList(u8).empty;
    defer r14.deinit(a);
    var n: u32 = 0;
    for (order, flip) |ei, fl| {
        const pts = body.e[ei].pts;
        try r13.appendSlice(a, &std.mem.toBytes(@as(u16, @intCast(pts.len))));
        try r13.appendSlice(a, &std.mem.toBytes(n));
        for (0..pts.len) |i| {
            const q = pts[if (fl) pts.len - 1 - i else i];
            for (q) |c| try p0.appendSlice(a, &std.mem.toBytes(c));
        }
        n += @intCast(pts.len);
    }
    for (extra) |q| for (q) |c| try p0.appendSlice(a, &std.mem.toBytes(c));
    if (extra.len >= 2 and extra.len <= std.math.maxInt(u16)) {
        try r14.appendSlice(a, &std.mem.toBytes(@as(u16, @intCast(extra.len))));
        try r14.appendSlice(a, &std.mem.toBytes(n));
    }
    var xt = std.ArrayList(u8).empty;
    defer xt.deinit(a);
    try testCurvedXt(&xt, body);
    const t18 = testF64s(4, .{ body.t[0], body.t[1], body.t[2], 1 });
    var secs: [5]struct { u16, []const u8 } = undefined;
    var k: usize = 0;
    secs[k] = .{ 0, p0.items };
    k += 1;
    secs[k] = .{ 13, r13.items };
    k += 1;
    if (r14.items.len != 0) {
        secs[k] = .{ 14, r14.items };
        k += 1;
    }
    if (body.t[0] != 0 or body.t[1] != 0 or body.t[2] != 0) {
        secs[k] = .{ 18, &t18 };
        k += 1;
    }
    secs[k] = .{ 19, xt.items };
    k += 1;
    _ = try testCsgNode(&s.buf, secs[0..k]);
    try s.end();
    return owner;
}

/// Points of the circle of radius `r` at height `z` in the frame (`m`, `o`), from angle
/// `t0` to `t1` in `n` steps.
pub fn testArc(a: Allocator, m: [9]f64, o: [3]f64, r: f64, z: f64, t0: f64, t1: f64, n: usize) ![][3]f64 {
    const p = try a.alloc([3]f64, n + 1);
    for (p, 0..) |*q, i| {
        const t = t0 + (t1 - t0) * @as(f64, @floatFromInt(i)) / @as(f64, @floatFromInt(n));
        q.* = testPlace(m, o, .{ r * @cos(t), r * @sin(t), z });
    }
    // The closing point of a full circle equals the first.
    if (@abs(t1 - t0 - 2 * std.math.pi) < 1e-12) p[n] = p[0];
    return p;
}

/// A body built in a test arena.
const TestCurved = struct {
    arena: std.heap.ArenaAllocator,
    body: TestBody,
    pub fn deinit(self: *TestCurved) void {
        self.arena.deinit();
    }
};

/// A cylinder of radius `r` and height `h` on the z axis of the frame (`m`, `o`): two ring
/// edges of `n` segments, two caps and one band. The bottom cap uses the +z normal with
/// face sense '-'.
pub fn testCylinder(m: [9]f64, o: [3]f64, t: [3]f64, r: f64, h: f64, n: usize) !TestCurved {
    var tc = TestCurved{ .arena = .init(std.testing.allocator), .body = undefined };
    const a = tc.arena.allocator();
    const z = testPlace(m, .{ 0, 0, 0 }, .{ 0, 0, 1 });
    const x = testPlace(m, .{ 0, 0, 0 }, .{ 1, 0, 0 });
    const top = testPlace(m, o, .{ 0, 0, h });
    const e = try a.dupe(TestBody.BodyEdge, &.{
        .{ .curve = .{ .circle = .{ .c = o, .n = z, .x = x, .r = r } }, .pts = try testArc(a, m, o, r, 0, 0, 2 * std.math.pi, n) },
        .{ .curve = .{ .circle = .{ .c = top, .n = z, .x = x, .r = r } }, .pts = try testArc(a, m, o, r, h, 0, 2 * std.math.pi, n) },
    });
    const U = TestBody.Use;
    const f = try a.dupe(TestBody.Face, &.{
        .{ .s = .{ .plane = .{ .p = o, .n = z, .x = x } }, .sense = '-', .loops = try a.dupe([]const U, &.{try a.dupe(U, &.{.{ .e = 0, .fwd = false }})}) },
        .{ .s = .{ .plane = .{ .p = top, .n = z, .x = x } }, .loops = try a.dupe([]const U, &.{try a.dupe(U, &.{.{ .e = 1, .fwd = true }})}) },
        .{ .s = .{ .cylinder = .{ .p = o, .axis = z, .r = r, .x = x } }, .loops = try a.dupe([]const U, &.{ try a.dupe(U, &.{.{ .e = 0, .fwd = true }}), try a.dupe(U, &.{.{ .e = 1, .fwd = false }}) }) },
    });
    tc.body = .{ .v = &.{}, .e = e, .f = f, .t = t };
    return tc;
}

/// The half of `testCylinder` at x >= 0: two arcs of `n` segments from -90 to 90 degrees,
/// four lines and the flat face x = 0. The cylinder face has one loop with two axial lines.
pub fn testHalfCylinder(m: [9]f64, o: [3]f64, t: [3]f64, r: f64, h: f64, n: usize) !TestCurved {
    var tc = TestCurved{ .arena = .init(std.testing.allocator), .body = undefined };
    const a = tc.arena.allocator();
    const z = testPlace(m, .{ 0, 0, 0 }, .{ 0, 0, 1 });
    const x = testPlace(m, .{ 0, 0, 0 }, .{ 1, 0, 0 });
    const y = testPlace(m, .{ 0, 0, 0 }, .{ 0, 1, 0 });
    const top = testPlace(m, o, .{ 0, 0, h });
    const v = try a.dupe([3]f64, &.{ testPlace(m, o, .{ 0, -r, 0 }), testPlace(m, o, .{ 0, r, 0 }), testPlace(m, o, .{ 0, -r, h }), testPlace(m, o, .{ 0, r, h }) });
    const hp = std.math.pi / 2.0;
    var b0 = try testArc(a, m, o, r, 0, -hp, hp, n);
    b0[0] = v[0];
    b0[n] = v[1];
    var b1 = try testArc(a, m, o, r, h, -hp, hp, n);
    b1[0] = v[2];
    b1[n] = v[3];
    const e = try a.dupe(TestBody.BodyEdge, &.{
        .{ .curve = .{ .circle = .{ .c = o, .n = z, .x = x, .r = r } }, .a = 0, .b = 1, .pts = b0 },
        .{ .curve = .{ .circle = .{ .c = top, .n = z, .x = x, .r = r } }, .a = 2, .b = 3, .pts = b1 },
        .{ .curve = .line, .a = 1, .b = 0, .pts = try a.dupe([3]f64, &.{ v[1], v[0] }) },
        .{ .curve = .line, .a = 3, .b = 2, .pts = try a.dupe([3]f64, &.{ v[3], v[2] }) },
        .{ .curve = .line, .a = 0, .b = 2, .pts = try a.dupe([3]f64, &.{ v[0], v[2] }) },
        .{ .curve = .line, .a = 1, .b = 3, .pts = try a.dupe([3]f64, &.{ v[1], v[3] }) },
    });
    const U = TestBody.Use;
    const L = []const U;
    const minus_x = [3]f64{ -x[0], -x[1], -x[2] };
    const f = try a.dupe(TestBody.Face, &.{
        .{ .s = .{ .plane = .{ .p = o, .n = z, .x = x } }, .sense = '-', .loops = try a.dupe(L, &.{try a.dupe(U, &.{ .{ .e = 0, .fwd = false }, .{ .e = 2, .fwd = false } })}) },
        .{ .s = .{ .plane = .{ .p = top, .n = z, .x = x } }, .loops = try a.dupe(L, &.{try a.dupe(U, &.{ .{ .e = 1, .fwd = true }, .{ .e = 3, .fwd = true } })}) },
        .{ .s = .{ .plane = .{ .p = o, .n = minus_x, .x = y } }, .loops = try a.dupe(L, &.{try a.dupe(U, &.{ .{ .e = 4, .fwd = true }, .{ .e = 3, .fwd = false }, .{ .e = 5, .fwd = false }, .{ .e = 2, .fwd = true } })}) },
        .{ .s = .{ .cylinder = .{ .p = o, .axis = z, .r = r, .x = x } }, .loops = try a.dupe(L, &.{try a.dupe(U, &.{ .{ .e = 0, .fwd = true }, .{ .e = 5, .fwd = true }, .{ .e = 1, .fwd = false }, .{ .e = 4, .fwd = false } })}) },
    });
    tc.body = .{ .v = v, .e = e, .f = f, .t = t };
    return tc;
}

/// `testHalfCylinder` on a CONE from radius `r` at the base to `r1` at height `h`.
fn testHalfCone(m: [9]f64, o: [3]f64, r: f64, r1: f64, h: f64, n: usize) !TestCurved {
    var tc = TestCurved{ .arena = .init(std.testing.allocator), .body = undefined };
    const a = tc.arena.allocator();
    const z = testPlace(m, .{ 0, 0, 0 }, .{ 0, 0, 1 });
    const x = testPlace(m, .{ 0, 0, 0 }, .{ 1, 0, 0 });
    const y = testPlace(m, .{ 0, 0, 0 }, .{ 0, 1, 0 });
    const top = testPlace(m, o, .{ 0, 0, h });
    const v = try a.dupe([3]f64, &.{ testPlace(m, o, .{ 0, -r, 0 }), testPlace(m, o, .{ 0, r, 0 }), testPlace(m, o, .{ 0, -r1, h }), testPlace(m, o, .{ 0, r1, h }) });
    const hp = std.math.pi / 2.0;
    const sl = (r1 - r) / h;
    var b0 = try testArc(a, m, o, r, 0, -hp, hp, n);
    b0[0] = v[0];
    b0[n] = v[1];
    var b1 = try testArc(a, m, o, r1, h, -hp, hp, n);
    b1[0] = v[2];
    b1[n] = v[3];
    const e = try a.dupe(TestBody.BodyEdge, &.{
        .{ .curve = .{ .circle = .{ .c = o, .n = z, .x = x, .r = r } }, .a = 0, .b = 1, .pts = b0 },
        .{ .curve = .{ .circle = .{ .c = top, .n = z, .x = x, .r = r1 } }, .a = 2, .b = 3, .pts = b1 },
        .{ .curve = .line, .a = 1, .b = 0, .pts = try a.dupe([3]f64, &.{ v[1], v[0] }) },
        .{ .curve = .line, .a = 3, .b = 2, .pts = try a.dupe([3]f64, &.{ v[3], v[2] }) },
        .{ .curve = .line, .a = 0, .b = 2, .pts = try a.dupe([3]f64, &.{ v[0], v[2] }) },
        .{ .curve = .line, .a = 1, .b = 3, .pts = try a.dupe([3]f64, &.{ v[1], v[3] }) },
    });
    const U = TestBody.Use;
    const L = []const U;
    const minus_x = [3]f64{ -x[0], -x[1], -x[2] };
    const f = try a.dupe(TestBody.Face, &.{
        .{ .s = .{ .plane = .{ .p = o, .n = z, .x = x } }, .sense = '-', .loops = try a.dupe(L, &.{try a.dupe(U, &.{ .{ .e = 0, .fwd = false }, .{ .e = 2, .fwd = false } })}) },
        .{ .s = .{ .plane = .{ .p = top, .n = z, .x = x } }, .loops = try a.dupe(L, &.{try a.dupe(U, &.{ .{ .e = 1, .fwd = true }, .{ .e = 3, .fwd = true } })}) },
        .{ .s = .{ .plane = .{ .p = o, .n = minus_x, .x = y } }, .loops = try a.dupe(L, &.{try a.dupe(U, &.{ .{ .e = 4, .fwd = true }, .{ .e = 3, .fwd = false }, .{ .e = 5, .fwd = false }, .{ .e = 2, .fwd = true } })}) },
        .{ .s = .{ .cone = .{ .p = o, .axis = z, .r = r, .sin = sl / @sqrt(1 + sl * sl), .cos = 1 / @sqrt(1 + sl * sl), .x = x } }, .loops = try a.dupe(L, &.{try a.dupe(U, &.{ .{ .e = 0, .fwd = true }, .{ .e = 5, .fwd = true }, .{ .e = 1, .fwd = false }, .{ .e = 4, .fwd = false } })}) },
    });
    tc.body = .{ .v = v, .e = e, .f = f };
    return tc;
}

pub fn testReadCurved(a: Allocator, body: TestBody, order: []const usize, flip: []const bool, extra: []const [3]f64, why: *CsgDecline) !?[]CsgShell {
    var s = TestStream{};
    defer s.deinit();
    const owner = try testCurvedStream(&s, body, order, flip, extra);
    var tree = try parseTree(a, s.buf.items);
    defer testFreeTree(&tree);
    return readCsg(a, s.buf.items, &tree, owner, 1, why);
}

test "readCsg: a half cylinder with two axial lines reads as one closed shell with its fin directions" {
    const a = std.testing.allocator;
    const n = 32;
    const r = 10.0;
    const h = 20.0;
    const want = 0.5 * n * r * r * @sin(std.math.pi / @as(f64, n)) * h;
    for ([_][9]f64{ testRot(2, 0), testMul(testRot(1, 0.7), testRot(2, 1.1)) }) |m| {
        var tc = try testHalfCylinder(m, .{ 3, 4, 5 }, .{ 0, 0, 0 }, r, h, n);
        defer tc.deinit();
        var why: CsgDecline = .no_result;
        const shells = (try testReadCurved(a, tc.body, &.{ 5, 4, 3, 2, 1, 0 }, &.{ true, false, true, false, true, false }, &.{}, &why)) orelse {
            std.debug.print("declined {s}\n", .{@tagName(why)});
            return error.TestUnexpectedResult;
        };
        defer freeCsg(a, shells);
        try std.testing.expectEqual(@as(usize, 2 * (n + 1)), shells[0].v.len);
        try std.testing.expectApproxEqRel(want, shells[0].fs.volume, 1e-9);
    }
}

test "readCsg: a tolerant arc takes the record on both its faces, and a tolerant closed edge declines as curved_edge" {
    const a = std.testing.allocator;
    const n = 16;
    const r = 10.0;
    const h = 20.0;
    const want = 0.5 * n * r * r * @sin(std.math.pi / @as(f64, n)) * h;
    for ([_][6]usize{ .{ 5, 4, 3, 2, 1, 0 }, .{ 0, 1, 2, 3, 4, 5 } }) |order| {
        var tc = try testHalfCylinder(testRot(2, 0), .{ 3, 4, 5 }, .{ 0, 0, 0 }, r, h, n);
        defer tc.deinit();
        const e: []TestBody.BodyEdge = @constCast(tc.body.e);
        e[0].curve = .tolerant;
        e[1].curve = .tolerant;
        var why: CsgDecline = .no_result;
        const shells = (try testReadCurved(a, tc.body, &order, &.{ true, false, true, false, true, false }, &.{}, &why)) orelse {
            std.debug.print("declined {s}\n", .{@tagName(why)});
            return error.TestUnexpectedResult;
        };
        defer freeCsg(a, shells);
        try std.testing.expectEqual(@as(usize, 2 * (n + 1)), shells[0].v.len);
        try std.testing.expectApproxEqRel(want, shells[0].fs.volume, 1e-9);
    }
    for ([_]bool{ false, true }) |one_vertex| {
        var tc = try testCylinder(testRot(2, 0), .{ 0, 0, 0 }, .{ 0, 0, 0 }, r, h, n);
        defer tc.deinit();
        const e: []TestBody.BodyEdge = @constCast(tc.body.e);
        e[0].curve = .tolerant;
        if (one_vertex) {
            tc.body.v = e[0].pts[0..1];
            e[0].a = 0;
            e[0].b = 0;
        }
        var why: CsgDecline = .no_result;
        try std.testing.expect(try testReadCurved(a, tc.body, &.{ 0, 1 }, &.{ false, false }, &.{}, &why) == null);
        try std.testing.expectEqual(CsgDecline.curved_edge, why);
    }
}

test "readCsg: the hole of a slab, with each rim in two tolerant halves, keeps its wall facing the axis in either record order" {
    // A slab of the corpus has this shape. Either half record fits either half edge, and
    // only one choice gives each hole loop its sense.
    const a = std.testing.allocator;
    const m = testRot(2, 0);
    const o = [3]f64{ 0, 0, 0 };
    const n = 16;
    const r = 12.5;
    const w = 346.0;
    const h = 2.0;
    const want = (4 * w * w - n * r * r * @sin(std.math.pi / @as(f64, n))) * h;
    const zx = [3]f64{ 1, 0, 0 };
    const up = [3]f64{ 0, 0, 1 };
    var arena: std.heap.ArenaAllocator = .init(a);
    defer arena.deinit();
    const aa = arena.allocator();
    var v: [12][3]f64 = undefined;
    for ([4][2]f64{ .{ w, w }, .{ -w, w }, .{ -w, -w }, .{ w, -w } }, 0..) |c, i| {
        v[i] = .{ c[0], c[1], 0 };
        v[4 + i] = .{ c[0], c[1], h };
    }
    v[8] = .{ 0, r, 0 };
    v[9] = .{ 0, -r, 0 };
    v[10] = .{ 0, r, h };
    v[11] = .{ 0, -r, h };
    const hp = std.math.pi / 2.0;
    var e: [16]TestBody.BodyEdge = undefined;
    for (0..4) |i| {
        const j = (i + 1) % 4;
        e[i] = .{ .curve = .line, .a = i, .b = j, .pts = try aa.dupe([3]f64, &.{ v[i], v[j] }) };
        e[4 + i] = .{ .curve = .line, .a = 4 + i, .b = 4 + j, .pts = try aa.dupe([3]f64, &.{ v[4 + i], v[4 + j] }) };
        e[8 + i] = .{ .curve = .line, .a = i, .b = 4 + i, .pts = try aa.dupe([3]f64, &.{ v[i], v[4 + i] }) };
    }
    for ([4][2]usize{ .{ 8, 9 }, .{ 9, 8 }, .{ 10, 11 }, .{ 11, 10 } }, [4]f64{ hp, 3 * hp, hp, 3 * hp }, 0..) |ab, t0, i| {
        const pts = try testArc(aa, m, o, r, v[ab[0]][2], t0, t0 + 2 * hp, n);
        pts[0] = v[ab[0]];
        pts[n] = v[ab[1]];
        e[12 + i] = .{ .curve = .tolerant, .a = ab[0], .b = ab[1], .pts = pts };
    }
    const U = TestBody.Use;
    const L = []const U;
    var f: [7]TestBody.Face = undefined;
    f[0] = .{ .s = .{ .plane = .{ .p = v[4], .n = up, .x = zx } }, .loops = try aa.dupe(L, &.{
        try aa.dupe(U, &.{ .{ .e = 4, .fwd = true }, .{ .e = 5, .fwd = true }, .{ .e = 6, .fwd = true }, .{ .e = 7, .fwd = true } }),
        try aa.dupe(U, &.{ .{ .e = 15, .fwd = false }, .{ .e = 14, .fwd = false } }),
    }) };
    f[1] = .{ .s = .{ .plane = .{ .p = v[0], .n = up, .x = zx } }, .sense = '-', .loops = try aa.dupe(L, &.{
        try aa.dupe(U, &.{ .{ .e = 3, .fwd = false }, .{ .e = 2, .fwd = false }, .{ .e = 1, .fwd = false }, .{ .e = 0, .fwd = false } }),
        try aa.dupe(U, &.{ .{ .e = 12, .fwd = true }, .{ .e = 13, .fwd = true } }),
    }) };
    for ([4][3]f64{ .{ 0, 1, 0 }, .{ -1, 0, 0 }, .{ 0, -1, 0 }, .{ 1, 0, 0 } }, 0..) |sn, i| {
        const j = (i + 1) % 4;
        f[2 + i] = .{ .s = .{ .plane = .{ .p = v[i], .n = sn, .x = up } }, .loops = try aa.dupe(L, &.{try aa.dupe(U, &.{ .{ .e = i, .fwd = true }, .{ .e = 8 + j, .fwd = true }, .{ .e = 4 + i, .fwd = false }, .{ .e = 8 + i, .fwd = false } })}) };
    }
    f[6] = .{ .s = .{ .cylinder = .{ .p = o, .axis = up, .r = r, .x = zx } }, .sense = '-', .loops = try aa.dupe(L, &.{
        try aa.dupe(U, &.{ .{ .e = 13, .fwd = false }, .{ .e = 12, .fwd = false } }),
        try aa.dupe(U, &.{ .{ .e = 14, .fwd = true }, .{ .e = 15, .fwd = true } }),
    }) };
    const body = TestBody{ .v = &v, .e = &e, .f = &f, .t = .{ 0, 0, 0 } };
    var order: [16]usize = undefined;
    const no_flip = [_]bool{false} ** 16;
    for (0..4) |swap| {
        for (&order, 0..) |*q, i| q.* = i;
        if (swap & 1 != 0) std.mem.swap(usize, &order[12], &order[13]);
        if (swap & 2 != 0) std.mem.swap(usize, &order[14], &order[15]);
        var why: CsgDecline = .no_result;
        const shells = (try testReadCurved(a, body, &order, &no_flip, &.{}, &why)) orelse {
            std.debug.print("declined {s}\n", .{@tagName(why)});
            return error.TestUnexpectedResult;
        };
        defer freeCsg(a, shells);
        try std.testing.expectApproxEqRel(want, shells[0].fs.volume, 1e-9);
    }
}

test "readCsg: a section 0 point after the section 13 polylines that no section 14 record holds declines as wireframe_mismatch" {
    const a = std.testing.allocator;
    // testCurvedStream writes a section 14 record for 2 or more extra points. One extra point
    // stays outside every record.
    var tc = try testCylinder(testRot(2, 0), .{ 0, 0, 0 }, .{ 0, 0, 0 }, 10, 20, 6);
    defer tc.deinit();
    var why: CsgDecline = .no_result;
    try std.testing.expect(try testReadCurved(a, tc.body, &.{ 0, 1 }, &.{ false, false }, &.{.{ 0, 10, 0 }}, &why) == null);
    try std.testing.expectEqual(CsgDecline.wireframe_mismatch, why);
}

test "readCsg: a fin cycle that misses the loop's first fin declines as curved_open" {
    const a = std.testing.allocator;
    // A cylinder with 256 ring points, and one byte edited so that the bottom cap's only fin
    // points forward to the band fin of the same ring, which is its own forward fin. Without the
    // repeated-fin check, the walk copies the ring 200,000 times (423 MB).
    var tc = try testCylinder(testRot(2, 0), .{ 0, 0, 0 }, .{ 0, 0, 0 }, 10, 20, 256);
    defer tc.deinit();
    var s = TestStream{};
    defer s.deinit();
    const owner = try testCurvedStream(&s, tc.body, &.{ 0, 1 }, &.{ false, false }, &.{});
    const pat = "\x00\x11\xff\x00\x0e\x00\x01\x00\x0a\x00\x0e";
    const at = std.mem.indexOf(u8, s.buf.items, pat) orelse return error.TestUnexpectedResult;
    try std.testing.expect(std.mem.indexOfPos(u8, s.buf.items, at + 1, pat) == null);
    s.buf.items[at + 10] = 0x10;
    var tree = try parseTree(a, s.buf.items);
    defer testFreeTree(&tree);
    var why: CsgDecline = .no_result;
    try std.testing.expect(try readCsg(a, s.buf.items, &tree, owner, 1, &why) == null);
    try std.testing.expectEqual(CsgDecline.curved_open, why);
}

test "readCsg: a curved body declines whole for an off-curve point, a bad parameter, a wrong sense, an unsupported trim or surface" {
    const a = std.testing.allocator;
    const Case = struct { CsgDecline, *const fn (*TestCurved) anyerror!void };
    const cases = [_]Case{
        .{ .curved_wire, struct {
            pub fn f(tc: *TestCurved) !void {
                const pts: [][3]f64 = @constCast(tc.body.e[0].pts);
                pts[3][2] += 2e-3;
            }
        }.f },
        .{ .curved_param, struct {
            pub fn f(tc: *TestCurved) !void {
                const e: []TestBody.BodyEdge = @constCast(tc.body.e);
                e[1].curve.circle.r = std.math.nan(f64);
            }
        }.f },
        .{ .curved_param, struct {
            pub fn f(tc: *TestCurved) !void {
                const fs: []TestBody.Face = @constCast(tc.body.f);
                fs[2].s.cylinder.r = std.math.inf(f64);
            }
        }.f },
        // Both fins of the bottom ring reversed: the cap loop turns against its outward normal.
        .{ .curved_sense, struct {
            pub fn f(tc: *TestCurved) !void {
                const fs: []TestBody.Face = @constCast(tc.body.f);
                for ([_]usize{ 0, 2 }) |i| {
                    const l: []TestBody.Use = @constCast(fs[i].loops[0]);
                    l[0].fwd = !l[0].fwd;
                }
            }
        }.f },
        // The bottom cap and a band with one ring loop. The top ring and cap are gone.
        .{ .curved_trim, struct {
            pub fn f(tc: *TestCurved) !void {
                const fs: []TestBody.Face = @constCast(tc.body.f);
                fs[1] = fs[2];
                fs[1].loops = fs[1].loops[0..1];
                tc.body.f = fs[0..2];
                tc.body.e = tc.body.e[0..1];
            }
        }.f },
        .{ .curved_face, struct {
            pub fn f(tc: *TestCurved) !void {
                const fs: []TestBody.Face = @constCast(tc.body.f);
                fs[2].s = .{ .cone = .{ .p = .{ 0, 0, 0 }, .axis = .{ 0, 0, 1 }, .r = 1e4, .sin = 0, .cos = 1, .x = .{ 1, 0, 0 } } };
            }
        }.f },
    };
    for (cases) |c| {
        var tc = try testCylinder(testRot(2, 0), .{ 0, 0, 0 }, .{ 0, 0, 0 }, 10, 20, 16);
        defer tc.deinit();
        try c[1](&tc);
        var why: CsgDecline = .no_result;
        const got = try testReadCurved(a, tc.body, (&[_]usize{ 0, 1 })[0..tc.body.e.len], (&[_]bool{ false, false })[0..tc.body.e.len], &.{}, &why);
        if (got) |sh| freeCsg(a, sh);
        try std.testing.expect(got == null);
        try std.testing.expectEqual(c[0], why);
        try std.testing.expect(csgCurved(why));
    }
}

/// What one test definition of `testM3d` holds. `box` is a one-lattice extrusion of a 40 x 30
/// rectangle, 10 deep, translated by `t`. `grouped_box` is the same inside a nib-1 group. `two`
/// is one extrusion with two profiles and two lattices that touch along y = 10. `holed` is one
/// extrusion whose two lattices meet around a 10 mm square hole. `inst` is a td15 of definition
/// reference `ref` with matrix `m` and translation `t`. `two_d` is a td5.
const TestM3dKid = union(enum) {
    box: [3]f64,
    grouped_box: [3]f64,
    two,
    holed,
    two_d,
    inst: struct { ref: u32, m: [9]f64 = .{ 1, 0, 0, 0, 1, 0, 0, 0, 1 }, t: [3]f64 = .{ 0, 0, 0 } },
};

pub const test_box = [_][3]f64{ .{ 0, 0, 0 }, .{ 40, 0, 0 }, .{ 40, 30, 0 }, .{ 0, 30, 0 } };

/// The definitions `defs`, with references 1, 2, ... and block addresses 0x100, 0x200, ...,
/// written block by block as `cmdDxf` writes them. `model[i]` model-space INSERTs place block
/// `i`. `texts[i]` holds block `i`'s entities and `world` the result of `worldPlacements`.
pub const TestM3d = struct {
    s: TestStream = .{},
    tw: TestWalk,
    tree: Tree = undefined,
    blocks: [4]BlockDef = undefined,
    texts: [4]std.ArrayList(u8) = @splat(.empty),
    world: []u64 = &.{},
    offs: [4]usize = undefined,
    n: usize = 0,

    pub fn run(self: *TestM3d, defs: []const []const TestM3dKid, model: []const usize) !void {
        const a = std.testing.allocator;
        const s = &self.s;
        self.n = defs.len;
        for (defs, 0..) |kids, r| {
            self.offs[r] = try s.node(min_node_size, 16);
            std.mem.writeInt(u16, s.buf.items[self.offs[r] + 0x1a ..][0..2], @intCast(r + 1), .little);
            for (kids) |kid| switch (kid) {
                .box, .grouped_box => |t| {
                    if (kid == .grouped_box) s.buf.items[try s.node(min_node_size, 11) + 0x2f] = 1;
                    _ = try s.extrude(t);
                    _ = try s.lattice(&test_box, .{ 0, 0, 10 });
                    _ = try s.profile(&test_box);
                    try s.end();
                    if (kid == .grouped_box) try s.end();
                },
                .two => {
                    _ = try s.extrude(.{ 0, 0, 0 });
                    _ = try s.profile(&test_tri);
                    _ = try s.lattice(&.{ .{ 0, 0, 0 }, .{ 10, 0, 0 }, .{ 10, 10, 0 }, .{ 0, 10, 0 } }, .{ 0, 0, 5 });
                    _ = try s.profile(&test_tri);
                    _ = try s.lattice(&.{ .{ 0, 10, 0 }, .{ 10, 10, 0 }, .{ 10, 30, 0 }, .{ 0, 30, 0 } }, .{ 0, 0, 5 });
                    try s.end();
                },
                .holed => {
                    _ = try s.extrude(.{ 0, 0, 0 });
                    _ = try s.profile(&test_tri);
                    _ = try s.lattice(&test_left, .{ 0, 0, 2 });
                    _ = try s.lattice(&test_right_cw, .{ 0, 0, 2 });
                    _ = try s.profile(&test_tri);
                    try s.end();
                },
                .two_d => _ = try s.node(188, 5),
                .inst => |in| {
                    const i = try s.node(280, 15);
                    std.mem.writeInt(u32, s.buf.items[i + 142 ..][0..4], in.ref, .little);
                    for (in.m, 0..) |x, j| s.put(i + 150 + 8 * j, x);
                    for (in.t, 0..) |x, j| s.put(i + 222 + 8 * j, x);
                },
            };
            try s.end();
        }
        try s.end();
        self.tree = try parseTree(a, s.buf.items);
        // Reference r names block address 0x100 r.
        const ref_off = s.buf.items.len - 84;
        try s.buf.appendNTimes(a, 0, 12 * (defs.len + 1));
        var edges = std.ArrayList(Edge).empty;
        defer edges.deinit(a);
        for (0..defs.len) |i| {
            self.blocks[i] = .{ .addr = 0x100 * (i + 1) };
            std.mem.writeInt(u64, s.buf.items[ref_off + 84 + 12 * (i + 1) ..][0..8], self.blocks[i].addr, .little);
            try self.tw.def_offs.put(self.blocks[i].addr, self.offs[i]);
            try self.tw.by_addr.put(self.blocks[i].addr, i);
            var it = self.tree.children(self.tree.by_off.get(self.offs[i]).?);
            while (it.next_()) |ci| {
                var e = treeEdge(&self.tree, s.buf.items, ci);
                e.owner = self.blocks[i].addr;
                try edges.append(a, e);
            }
        }
        try assignPlanModes(a, self.blocks[0..defs.len], &self.tw.def_offs, &self.tree, s.buf.items, 1, &self.tw.plan);
        for (0..defs.len) |bi| {
            var ctx = self.tw.walk(s.buf.items, &self.tree, edges.items, self.blocks[0..defs.len]);
            ctx.ref_off = ref_off;
            ctx.ref_entries = defs.len + 1;
            ctx.cur_block = bi;
            var out: std.Io.Writer.Allocating = .init(a);
            defer out.deinit();
            self.blocks[bi].entities = try emitDefinition(&out.writer, &ctx, self.blocks[bi].addr, 0, false, false, 0);
            try self.texts[bi].appendSlice(a, out.written());
        }
        for (model, 0..) |c, bi| for (0..c) |_| {
            try self.tw.placements.append(a, .{ .parent = null, .child = bi, .m = .{ 1, 0, 0, 0, 1, 0, 0, 0, 1 }, .t = .{ 0, 0, 0 }, .k = 1 });
        };
        self.world = try worldPlacements(a, defs.len, self.tw.placements.items);
    }
    pub fn solids(self: *const TestM3d, bi: usize) usize {
        return std.mem.count(u8, self.texts[bi].items, "0\n3DSOLID\n");
    }
    pub fn deinit(self: *TestM3d) void {
        const a = std.testing.allocator;
        for (&self.texts) |*t| t.deinit(a);
        if (self.n != 0) testFreeTree(&self.tree);
        a.free(self.world);
        self.tw.deinit();
        self.s.deinit();
    }
};

test "emitDefinitionSolid: a 3D-only definition writes each decoded shell once as a 3DSOLID beside its plan" {
    const Case = struct { name: []const u8, kids: []const TestM3dKid, bodies: usize, components: usize, polylines: usize };
    const cases = [_]Case{
        .{ .name = "direct box", .kids = &.{.{ .box = .{ 0, 0, 0 } }}, .bodies = 1, .components = 1, .polylines = 1 },
        .{ .name = "box in a nib-1 group", .kids = &.{.{ .grouped_box = .{ 0, 0, 0 } }}, .bodies = 1, .components = 1, .polylines = 1 },
        .{ .name = "two components", .kids = &.{.two}, .bodies = 1, .components = 2, .polylines = 2 },
        .{ .name = "one shell with a hole", .kids = &.{.holed}, .bodies = 1, .components = 1, .polylines = 2 },
        .{ .name = "two bodies", .kids = &.{ .{ .box = .{ 0, 0, 0 } }, .{ .box = .{ 100, 0, 0 } } }, .bodies = 2, .components = 2, .polylines = 2 },
    };
    for (cases) |c| {
        var t = TestM3d{ .tw = TestWalk.init() };
        defer t.deinit();
        try t.run(&.{c.kids}, &.{2});
        const b = &t.blocks[0];
        std.testing.expectEqual(PlanMode.plan, b.plan_mode) catch |err| {
            std.debug.print("case {s}\n", .{c.name});
            return err;
        };
        try std.testing.expectEqual(c.bodies, b.m3d.bodies);
        try std.testing.expectEqual(c.components, b.m3d.components);
        try std.testing.expectEqual(@as(usize, 0), b.m3d.declined);
        try std.testing.expectEqual(c.components, t.solids(0));
        try std.testing.expectEqual(c.components, t.tw.solids.items.len);
        std.testing.expectEqual(c.polylines, std.mem.count(u8, t.texts[0].items, "0\nPOLYLINE\n")) catch |err| {
            std.debug.print("case {s}\n{s}\n", .{ c.name, t.texts[0].items });
            return err;
        };
        // The group-block count stays for `groupChain` solids alone.
        try std.testing.expectEqual(@as(usize, 0), t.tw.counts[7]);
        try std.testing.expectEqual(@as(u64, 2), t.world[0]);
    }
}

test "emitDefinitionSolid: a cycle and a hybrid definition omit instances by cause, and a missing reference reaches nothing" {
    var t = TestM3d{ .tw = TestWalk.init() };
    defer t.deinit();
    // Definition 1 places itself. Definition 2 draws 2D and holds an instance of definition 3.
    // Definition 3 is 3D-only and holds an instance of reference 9, which names no definition.
    try t.run(&.{
        &.{ .{ .box = .{ 0, 0, 0 } }, .{ .inst = .{ .ref = 1 } } },
        &.{ .two_d, .{ .inst = .{ .ref = 3 } } },
        &.{ .{ .box = .{ 0, 0, 0 } }, .{ .inst = .{ .ref = 9 } } },
    }, &.{ 1, 1, 0 });
    try std.testing.expectEqual(@as(usize, 1), t.blocks[0].m3d.cycle);
    try std.testing.expectEqual(t.offs[0], t.blocks[0].m3d.first_omitter);
    try std.testing.expectEqual(@as(usize, 0), t.blocks[0].placed);
    try std.testing.expectEqual(@as(usize, 1), t.blocks[2].m3d.hybrid_definition);
    try std.testing.expectEqual(t.offs[1], t.blocks[2].m3d.first_omitter);
    try std.testing.expectEqual(@as(usize, 0), t.blocks[2].placed);
    try std.testing.expectEqual(@as(u64, 0), t.world[2]);
    // Each 3D-only block still holds its body once.
    try std.testing.expectEqual(@as(usize, 1), t.solids(0));
    try std.testing.expectEqual(@as(usize, 1), t.solids(2));
    try std.testing.expectEqual(@as(usize, 0), std.mem.count(u8, t.texts[2].items, "0\nINSERT\n"));
}

pub fn testOccurrencesAlloc(a: Allocator, ps: []const Placement) !void {
    var arena = std.heap.ArenaAllocator.init(a);
    defer arena.deinit();
    const w = try worldOccurrences(a, arena.allocator(), 4, ps);
    a.free(w);
}

pub fn testWorldAlloc(a: Allocator, ps: []const Placement) !void {
    const w = try worldPlacements(a, 4, ps);
    a.free(w);
}

/// A 40 x 30 x 10 mm box at the origin as a `TestBody` of PLANE faces and LINE edges, so
/// `readXtShells` reads it and `readXtCurvedShells` is never called. Each loop runs
/// counterclockwise about its outward plane normal. Each edge has two fins of opposite sense.
const test_planar_box = blk: {
    const v = [_][3]f64{ .{ 0, 0, 0 }, .{ 40, 0, 0 }, .{ 40, 30, 0 }, .{ 0, 30, 0 }, .{ 0, 0, 10 }, .{ 40, 0, 10 }, .{ 40, 30, 10 }, .{ 0, 30, 10 } };
    const ends = [_][2]usize{ .{ 0, 1 }, .{ 1, 2 }, .{ 2, 3 }, .{ 3, 0 }, .{ 4, 5 }, .{ 5, 6 }, .{ 6, 7 }, .{ 7, 4 }, .{ 0, 4 }, .{ 1, 5 }, .{ 2, 6 }, .{ 3, 7 } };
    var e: [ends.len]TestBody.BodyEdge = undefined;
    for (ends, 0..) |ab, i| e[i] = .{ .curve = .line, .a = ab[0], .b = ab[1], .pts = &.{ v[ab[0]], v[ab[1]] } };
    const U = TestBody.Use;
    const L = []const U;
    const f = [_]TestBody.Face{
        .{ .s = .{ .plane = .{ .p = v[0], .n = .{ 0, 0, -1 }, .x = .{ 1, 0, 0 } } }, .loops = &[_]L{&.{ .{ .e = 3, .fwd = false }, .{ .e = 2, .fwd = false }, .{ .e = 1, .fwd = false }, .{ .e = 0, .fwd = false } }} },
        .{ .s = .{ .plane = .{ .p = v[4], .n = .{ 0, 0, 1 }, .x = .{ 1, 0, 0 } } }, .loops = &[_]L{&.{ .{ .e = 4, .fwd = true }, .{ .e = 5, .fwd = true }, .{ .e = 6, .fwd = true }, .{ .e = 7, .fwd = true } }} },
        .{ .s = .{ .plane = .{ .p = v[0], .n = .{ 0, -1, 0 }, .x = .{ 1, 0, 0 } } }, .loops = &[_]L{&.{ .{ .e = 0, .fwd = true }, .{ .e = 9, .fwd = true }, .{ .e = 4, .fwd = false }, .{ .e = 8, .fwd = false } }} },
        .{ .s = .{ .plane = .{ .p = v[1], .n = .{ 1, 0, 0 }, .x = .{ 0, 1, 0 } } }, .loops = &[_]L{&.{ .{ .e = 1, .fwd = true }, .{ .e = 10, .fwd = true }, .{ .e = 5, .fwd = false }, .{ .e = 9, .fwd = false } }} },
        .{ .s = .{ .plane = .{ .p = v[2], .n = .{ 0, 1, 0 }, .x = .{ 1, 0, 0 } } }, .loops = &[_]L{&.{ .{ .e = 2, .fwd = true }, .{ .e = 11, .fwd = true }, .{ .e = 6, .fwd = false }, .{ .e = 10, .fwd = false } }} },
        .{ .s = .{ .plane = .{ .p = v[3], .n = .{ -1, 0, 0 }, .x = .{ 0, 1, 0 } } }, .loops = &[_]L{&.{ .{ .e = 3, .fwd = true }, .{ .e = 8, .fwd = true }, .{ .e = 7, .fwd = false }, .{ .e = 11, .fwd = false } }} },
    };
    const vc = v;
    const ec = e;
    const fc = f;
    break :blk TestBody{ .v = &vc, .e = &ec, .f = &fc };
};

/// A layer node, a group under it and the CSG owner of `test_planar_box` in the group, as
/// `groupChain` accepts them. Section 13 holds one 2-point record per box edge. Returns the
/// owner's offset.
pub fn testPlanarGroupStream(s: *TestStream) !usize {
    _ = try s.node(min_node_size, 31);
    _ = try s.node(min_node_size, 11);
    const order = [_]usize{ 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11 };
    const flip: [order.len]bool = @splat(false);
    const owner = try testCurvedStream(s, test_planar_box, &order, &flip, &.{});
    try s.end();
    try s.end();
    return owner;
}

/// The group code 0 records of DXF text `text`, counted in total and by name.
pub const TestRecords = struct {
    total: usize = 0,
    solids: usize = 0,
    polylines: usize = 0,
    vertices: usize = 0,
    seqends: usize = 0,

    pub fn of(text: []const u8) !TestRecords {
        var r = TestRecords{};
        var lines = std.mem.splitScalar(u8, text, '\n');
        while (lines.next()) |code| {
            if (code.len == 0 and lines.peek() == null) break;
            const value = lines.next() orelse return error.TestUnexpectedResult;
            if (!std.mem.eql(u8, std.mem.trim(u8, code, " "), "0")) continue;
            r.total += 1;
            if (std.mem.eql(u8, value, "3DSOLID")) r.solids += 1;
            if (std.mem.eql(u8, value, "POLYLINE")) r.polylines += 1;
            if (std.mem.eql(u8, value, "VERTEX")) r.vertices += 1;
            if (std.mem.eql(u8, value, "SEQEND")) r.seqends += 1;
        }
        return r;
    }
};

/// One complete export of a `TestCensus` stream: every design layer of kind 1 walked with
/// `Complete`, then `finish` and `writeReport`. `ent` holds the model-space entities,
/// `blks` the block bodies and `rep` the `vwx-export/1` lines.
pub const TestComplete = struct {
    tw: TestWalk,
    classes: std.AutoHashMap(u16, []const u8),
    layers: std.ArrayList(DxfLayer) = .empty,
    lr: LayerRule = undefined,
    dctx: DefWalk = undefined,
    cx: Complete = undefined,
    ent: std.Io.Writer.Allocating,
    blks: std.Io.Writer.Allocating,
    rep: std.Io.Writer.Allocating,
    ext: ExtRec,
    cycle: ?usize = null,

    pub fn run(c: *TestCensus) !*TestComplete {
        return runClasses(c, &.{});
    }
    /// `run` with the class records in `cls`. Each is a ref, a record offset and a name.
    pub fn runClasses(c: *TestCensus, cls: []const struct { u16, usize, []const u8 }) !*TestComplete {
        return runWith(c, cls, mesh_document_entries, .archive, false);
    }
    /// The default, `--omit-hidden-classes` and `--match-vectorworks`.
    pub const Hidden = enum { archive, omit_classes, match };
    /// `runClasses` with `mesh_left` td40 vertices and indices left in the document budget,
    /// `hidden` for the flags and `spline_solids` false for `--no-spline-solids`.
    pub fn runWith(c: *TestCensus, cls: []const struct { u16, usize, []const u8 }, mesh_left: usize, hidden: Hidden, spline_solids: bool) !*TestComplete {
        return runView(c, cls, mesh_left, hidden, spline_solids, null);
    }
    pub fn viewAlways(_: *const DxfLayer) bool {
        return true;
    }
    /// `runWith` with every design layer written through the view matrix `view`.
    pub fn runView(c: *TestCensus, cls: []const struct { u16, usize, []const u8 }, mesh_left: usize, hidden: Hidden, spline_solids: bool, view: ?[12]f64) !*TestComplete {
        return runPlan(c, cls, mesh_left, hidden, spline_solids, view, false);
    }
    /// `runView` with `Complete.plan_layers` set to `plan`. With `plan` set, each layer takes
    /// `view` and `Complete.view_rule` keeps its default. Match mode also keeps the default, and a
    /// turned layer places its INSERTs in world coordinates.
    pub fn runPlan(c: *TestCensus, cls: []const struct { u16, usize, []const u8 }, mesh_left: usize, hidden: Hidden, spline_solids: bool, view: ?[12]f64, plan: bool) !*TestComplete {
        return runFormats(c, cls, mesh_left, hidden, spline_solids, view, plan, &.{});
    }
    /// `runPlan` with the record formats `fmts`, each a ref and a format.
    pub fn runFormats(c: *TestCensus, cls: []const struct { u16, usize, []const u8 }, mesh_left: usize, hidden: Hidden, spline_solids: bool, view: ?[12]f64, plan: bool, fmts: []const struct { u32, RecordFormat }) !*TestComplete {
        const a = std.testing.allocator;
        const t = try a.create(TestComplete);
        errdefer a.destroy(t);
        t.* = .{
            .tw = .init(),
            .classes = .init(a),
            .ent = .init(a),
            .blks = .init(a),
            .rep = .init(a),
            .ext = .{ .gpa = a },
        };
        const stream = c.s.buf.items;
        for (c.tree.td, c.tree.off) |td, off| {
            if (td != 31 or c.tree.parent[c.tree.by_off.get(off).?] != Tree.no_node) continue;
            if (stream[off + layer_name_offsets[0] - layer_kind_before_name] != 1) continue;
            var L = DxfLayer{ .node = off };
            L.setName("L");
            L.hidden = main.layerHidden(stream, off);
            L.z = coord(stream, off + layerZAt(layer_name_offsets[0]));
            L.view = view;
            try t.layers.append(a, L);
        }
        for (cls) |x| {
            try t.tw.classes.put(x[0], x[1]);
            try t.classes.put(x[0], x[2]);
        }
        for (fmts) |x| try t.tw.formats.map.put(t.tw.formats.arena.allocator(), x[0], x[1]);
        t.tw.formats.match = hidden == .match;
        t.lr = .{ .classes = &t.classes, .design = t.layers.items };
        t.dctx = t.tw.walk(stream, &c.tree, &.{}, &.{});
        t.dctx.cur_block = null;
        t.dctx.ref_off = c.ref_off;
        t.dctx.ref_entries = c.entries;
        t.dctx.def_offs = &c.def_offs;
        t.dctx.acis = c.acis;
        t.cx = .{
            .gpa = a,
            .stream = stream,
            .tree = &c.tree,
            .k = c.k,
            .ref_off = c.ref_off,
            .ref_entries = c.entries,
            .def_offs = &c.def_offs,
            .classes = &t.classes,
            .lr = &t.lr,
            .dctx = &t.dctx,
            .arena = .init(a),
            .mesh_left = mesh_left,
            .omit_hidden = hidden != .archive,
            .omit_hidden_layers = hidden == .match,
            .colours = findColourTable(stream),
            .spline_solids = spline_solids,
            .plan_layers = plan,
            .sheet_active = view != null and hidden == .match,
            .face_tol = main.faceTol(c.acis),
        };
        if (view != null and !plan and hidden != .match) t.cx.view_rule = viewAlways;
        // As `exportDxf`: pens take the document's colour table in every mode.
        main.pen_table = t.cx.colours;
        defer main.pen_table = null;
        main.fill_table = t.cx.colours;
        defer main.fill_table = null;
        try t.cx.run(t.layers.items, &t.ent.writer, &t.blks.writer, &t.ext);
        t.cycle = try insertCycle(a, t.cx.blocks.items.len, t.cx.placements.items);
        if (t.cycle) |bi| try t.cx.diag(.insert_cycle, t.cx.roots.items[bi], null, null);
        try t.cx.finish();
        try t.cx.writeReport(&t.rep.writer, "");
        return t;
    }
    pub fn deinit(t: *TestComplete) void {
        const a = std.testing.allocator;
        t.cx.deinit();
        t.lr.derived.deinit(a);
        t.layers.deinit(a);
        t.classes.deinit();
        t.tw.deinit();
        t.ent.deinit();
        t.blks.deinit();
        t.rep.deinit();
        t.ext.prims.deinit(a);
        a.destroy(t);
    }
    /// The row of the node at `off`.
    pub fn row(t: *const TestComplete, off: usize) ?export_report.Row {
        for (t.cx.rows.items) |r| if (r.off == off) return r;
        return null;
    }
    pub fn diags(t: *const TestComplete, code: export_report.Code) usize {
        var n: usize = 0;
        for (t.cx.diags.items) |d| n += @intFromBool(d.code == code);
        return n;
    }
    pub fn count(text: []const u8, needle: []const u8) usize {
        return std.mem.count(u8, text, needle);
    }
};

/// A td15 of the definition with ref `target`, with matrix `m` and translation `t`.
pub fn testCompleteInst(c: *TestCensus, target: u32, m: [9]f64, t: [3]f64) !usize {
    const off = try c.inst(target);
    for (m, 0..) |x, i| c.s.put(off + 150 + 8 * i, x);
    for (t, 0..) |x, i| c.s.put(off + 222 + 8 * i, x);
    return off;
}

/// An isometric view. `decomposeFull` reads a placement turned by it with a tolerance of 1e-9, so
/// rounded entries make it decline the placement as shear.
pub const test_iso = [9]f64{ @sqrt(0.5), -@sqrt(1.0 / 6.0), @sqrt(1.0 / 3.0), @sqrt(0.5), @sqrt(1.0 / 6.0), -@sqrt(1.0 / 3.0), 0, 2 * @sqrt(1.0 / 6.0), @sqrt(1.0 / 3.0) };

pub const test_identity = [9]f64{ 1, 0, 0, 0, 1, 0, 0, 0, 1 };

test "complete export: on a Top/Plan layer an extrusion, a mesh, a 3D-only symbol and a line PlanWriter did not write stay on the layer, and a hybrid symbol goes on the (3D) layer and into the extent, or is left out in match mode" {
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    _ = try c.box();
    const quad = try c.mesh40(2, &test_mesh_quad, &test_mesh_quad_faces);
    try c.s.end();
    _ = try testCompleteLine(&c, 0, 0, 10, 0);
    const solo = try testCompleteInst(&c, 10, test_identity, .{ 100, 0, 0 });
    const mixed = try testCompleteInst(&c, 11, test_identity, .{ 200, 0, 0 });
    try c.s.end();
    _ = try c.container(16, 10);
    _ = try c.box();
    try c.s.end();
    const hybrid = try c.container(16, 11);
    _ = try c.box();
    _ = try testCompleteLine(&c, 0, 0, 10, 0);
    try c.s.end();
    try c.finish(16, &.{});
    {
        const t = try TestComplete.runPlan(&c, &.{}, mesh_document_entries, .archive, false, null, true);
        defer t.deinit();
        const ent = t.ent.written();
        try std.testing.expectEqual(@as(usize, 1), TestComplete.count(ent, "0\n3DSOLID\n"));
        try std.testing.expectEqual(@as(usize, 1), TestComplete.count(ent, "0\nLINE\n"));
        // The quad mesh is a POLYLINE, 4 vertex VERTEX, 1 face VERTEX and a SEQEND, each on L.
        try std.testing.expectEqual(@as(usize, 1), TestComplete.count(ent, "0\nPOLYLINE\n"));
        try std.testing.expectEqual(@as(usize, 10), TestComplete.count(ent, "\n8\nL\n"));
        try std.testing.expectEqual(@as(usize, 1), TestComplete.count(ent, "\n8\nL (3D)\n"));
        try std.testing.expectEqual(@as(usize, 2), TestComplete.count(ent, "0\nINSERT\n"));
        try std.testing.expect(t.lr.derived.items[0].off);
        try std.testing.expectEqualStrings("L (3D)", t.lr.derived.items[0].rawName());
        try std.testing.expect(t.cx.plan3dOnly(c.tree.by_off.get(solo).?));
        try std.testing.expect(!t.cx.plan3dOnly(c.tree.by_off.get(mixed).?));
        var bb = t.cx.bbox;
        try headerExtents(std.testing.allocator, t.cx.blocks.items, t.ext.prims.items, t.cx.placements.items, t.cx.place_off.items, &bb, t.cx.ins_bbox, null);
        try std.testing.expect(bb[2] >= 200);
    }
    {
        const t = try TestComplete.runPlan(&c, &.{}, mesh_document_entries, .match, false, null, true);
        defer t.deinit();
        const ent = t.ent.written();
        try std.testing.expectEqual(@as(usize, 1), TestComplete.count(ent, "0\n3DSOLID\n"));
        try std.testing.expectEqual(@as(usize, 0), TestComplete.count(ent, "(3D)"));
        try std.testing.expectEqual(@as(usize, 1), TestComplete.count(ent, "0\nINSERT\n"));
        try std.testing.expectEqual(@as(usize, 1), TestComplete.count(ent, "0\nLINE\n"));
        // The quad mesh is a POLYLINE, 4 vertex VERTEX, 1 face VERTEX and a SEQEND, each on L.
        try std.testing.expectEqual(@as(usize, 1), TestComplete.count(ent, "0\nPOLYLINE\n"));
        try std.testing.expectEqual(@as(usize, 10), TestComplete.count(ent, "\n8\nL\n"));
        try std.testing.expect(t.cx.skipped.get(c.tree.by_off.get(quad).?) == null);
        try std.testing.expectEqual(Complete.Unreached.plan_layer, t.cx.skipped.get(c.tree.by_off.get(hybrid).?).?);
    }
}

test "complete export: a hybrid symbol whose only 3D writes nothing has an empty 3D block, so its plan keeps the extent" {
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    _ = try testCompleteInst(&c, 10, test_identity, .{ 100, 0, 0 });
    _ = try testCompleteInst(&c, 11, test_identity, .{ 200, 0, 0 });
    try c.s.end();
    const drawn = try c.container(16, 10);
    _ = try c.box();
    _ = try testCompleteLine(&c, 0, 0, 10, 0);
    try c.s.end();
    // An extrusion with no lattice is omitted (no_lattice), so this definition's 3D block holds nothing.
    const empty = try c.container(16, 11);
    _ = try c.s.extrude(.{ 0, 0, 0 });
    try c.s.end();
    _ = try testCompleteLine(&c, 0, 0, 10, 0);
    try c.s.end();
    try c.finish(16, &.{});
    const t = try TestComplete.run(&c);
    defer t.deinit();
    var none = std.AutoHashMap(u64, usize).init(std.testing.allocator);
    defer none.deinit();
    try std.testing.expect(!t.cx.empty3d(&BlockDef{ .addr = drawn, .parametric = true }, &none));
    try std.testing.expect(t.cx.empty3d(&BlockDef{ .addr = empty, .parametric = true }, &none));
}

/// The node stream `body`, closed by its root terminator, as a whole document in memory: the
/// 148-byte preamble that `Header.parse` reads, a zero record 1, then a reference list (td33)
/// whose reference r holds address 0x1000 r, carrying the node marker at +8, then `body`, which
/// runs to the end of the file, and the declared length. Each node's owner
/// address at +38 is that of its parent in the tree, so the layer walk finds it.
fn testDocument(a: std.mem.Allocator, body: []const u8) ![]u8 {
    const entries = 32;
    var stream: ArrayList(u8) = .empty;
    try stream.appendNTimes(a, 0, 84 + 12 * entries);
    std.mem.writeInt(u32, stream.items[0..4], @intCast(stream.items.len), .little);
    @memcpy(stream.items[8..12], &main.NODE_MAGIC);
    stream.items[25] = 33;
    std.mem.writeInt(u32, stream.items[80..84], entries, .little);
    for (1..entries) |r| std.mem.writeInt(u64, stream.items[84 + 12 * r ..][0..8], 0x1000 * r, .little);
    try stream.appendSlice(a, body);
    var tree = try parseTree(a, stream.items);
    defer treeDeinit(&tree, a);
    for (tree.off, tree.parent) |o, p| {
        if (p == Tree.no_node) continue;
        const r = std.mem.readInt(u16, stream.items[tree.off[p] + 0x1a ..][0..2], .little);
        if (r != 0) std.mem.writeInt(u64, stream.items[o + 38 ..][0..8], 0x1000 * @as(u64, r), .little);
    }
    const pre_len = 148;
    const rec1 = 200;
    var d = try a.alloc(u8, pre_len + rec1 + stream.items.len);
    @memset(d, 0);
    std.mem.writeInt(u32, d[0..4], rec1, .big);
    std.mem.writeInt(u32, d[8..12], pre_len, .big);
    @memcpy(d[14..23], "VW24.0.0\x00");
    @memcpy(d[23..31], "VW31.6.0");
    std.mem.writeInt(u32, d[0x50..][0..4], 872399, .big);
    @memcpy(d[0x58..][0..13], "BUILD: 872399");
    std.mem.writeInt(u32, d[pre_len..][0..4], rec1, .little);
    @memcpy(d[pre_len + rec1 ..][0..stream.items.len], stream.items);
    std.mem.writeInt(u32, d[0x54..][0..4], @intCast(d.len), .big);
    return d;
}

/// The DXF that `cmdDxf` writes for the node stream `body` with `opts`.
fn testExportDocument(a: std.mem.Allocator, body: []const u8, opts: PointOptions) ![]const u8 {
    const doc = try testDocument(a, body);
    var captured: ArrayList(u8) = .empty;
    dxf_capture = &captured;
    defer dxf_capture = null;
    var rows: ArrayList(u8) = .empty;
    report_capture = &rows;
    defer report_capture = null;
    var buf: [1 << 14]u8 = undefined;
    var out = Out{ .io = std.testing.io, .file = Io.File.stderr(), .buf = &buf };
    try cmdDxf(a, std.testing.io, &out, doc, "(memory)", opts);
    return captured.items;
}

/// A closed component group (td11, `componentGroup`) with ref `r` that holds a box and a line.
fn testComponentGroup(c: *TestCensus, r: u16) !void {
    const g = try c.container(11, r);
    c.s.buf.items[g + 0x2f] = 2;
    _ = try c.box();
    _ = try testCompleteLine(c, 0, 0, 10, 0);
    try c.s.end();
}

/// A td86 plug-in with ref `r`, placed at the origin. The caller closes it.
fn testPlugin(c: *TestCensus, r: u16) !usize {
    const off = c.ref(try c.s.node(336, parametric_node), r);
    for (test_identity, 0..) |x, i| c.s.put(off + 240 + 8 * i, x);
    return off;
}

test "complete export: a symbol that draws 3D only gets no plan block, and a hybrid one does" {
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    _ = try testCompleteInst(&c, 10, test_identity, .{ 100, 0, 0 });
    _ = try testCompleteInst(&c, 11, test_identity, .{ 200, 0, 0 });
    try c.s.end();
    const solid = try c.container(16, 10);
    _ = try c.box();
    try c.s.end();
    const hybrid = try c.container(16, 11);
    _ = try c.box();
    _ = try testCompleteLine(&c, 0, 0, 10, 0);
    try c.s.end();
    try c.finish(16, &.{});
    const t = try TestComplete.run(&c);
    defer t.deinit();
    try std.testing.expect(t.cx.drawsOnly3d(@intCast(c.tree.by_off.get(solid).?)));
    try std.testing.expect(!t.cx.drawsOnly3d(@intCast(c.tree.by_off.get(hybrid).?)));
}

test "complete export: with --match-vectorworks a group that holds 3D in a hybrid symbol writes its 2D, and the symbol's own 2D stays its plan" {
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    _ = try testCompleteInst(&c, 10, test_identity, .{ 0, 0, 0 });
    try c.s.end();
    // Hybrid: a plan polyline and a box. A group holds a second box and a polyline.
    _ = try c.container(16, 10);
    _ = try c.s.profile(&.{ .{ 0, 0, 0 }, .{ 40, 0, 0 }, .{ 40, 30, 0 } });
    _ = try c.box();
    _ = try c.container(11, 12);
    _ = try c.box();
    _ = try c.s.profile(&.{ .{ 0, 0, 0 }, .{ 5, 0, 0 }, .{ 5, 5, 0 } });
    try c.s.end();
    try c.s.end();
    try c.finish(16, &.{});
    const t = try TestComplete.runWith(&c, &.{}, 0, .match, false);
    defer t.deinit();
    try std.testing.expectEqual(@as(usize, 1), t.cx.c.alternate_2d);
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(t.blks.written(), "0\nLWPOLYLINE\n") + TestComplete.count(t.blks.written(), "0\nPOLYLINE\n"));
}

test "complete export: a symbol whose 2D is all in a hidden class stays a hybrid with --match-vectorworks" {
    var c = TestCensus.init();
    defer c.deinit();
    const co = try c.s.node(class_visibility.record_size, class_visibility.node_type);
    std.mem.writeInt(i16, c.s.buf.items[co + class_visibility.visibility_at ..][0..2], -1, .little);
    _ = try c.layer(1, 1);
    _ = try testCompleteInst(&c, 10, test_identity, .{ 0, 0, 0 });
    try c.s.end();
    const def = try c.container(16, 10);
    _ = try c.box();
    _ = testCompleteClass(&c, try testCompleteLine(&c, 0, 0, 10, 0), 50);
    try c.s.end();
    try c.finish(16, &.{});
    const t = try TestComplete.runWith(&c, &.{.{ 50, co, "C" }}, mesh_document_entries, .match, false);
    defer t.deinit();
    try std.testing.expect(!t.cx.drawsOnly3d(@intCast(c.tree.by_off.get(def).?)));
}

test "dxf: a line after a header-only type-128 node is written; after a node of type 129 the export is partial" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    for ([_]u8{ 128, 129 }) |td| {
        var c = TestCensus.init();
        defer c.deinit();
        _ = try c.layer(1, 1);
        _ = try testCompleteLine(&c, 0, 0, 10, 0);
        // As a Vectorworks 2023 body holds it: 80 bytes, no node marker, 0x40 at +31 and a 16-byte value at +56.
        const skip = try c.s.node(min_node_size, td);
        c.s.buf.items[skip + 31] = 0x40;
        @memset(c.s.buf.items[skip + 56 ..][0..16], 0xa5);
        // The second line follows the dropped node; its owner at +0x26 is the layer's address.
        const second = try testCompleteLine(&c, 0, 5, 10, 5);
        try c.s.end();
        try c.s.end();
        try std.testing.expect(second > skip);
        if (td == 128) {
            const dxf = try testExportDocument(a, c.s.buf.items, .{});
            try std.testing.expectEqual(@as(usize, 2), TestComplete.count(dxf, "0\nLINE\n"));
        } else {
            // `extent_out` keeps the export quiet, so the test writes nothing to stderr.
            var box: [4]f64 = undefined;
            const quiet = PointOptions{ .extent_out = &box };
            try std.testing.expectError(error.NodeChainBroken, testExportDocument(a, c.s.buf.items, quiet));
        }
    }
}

test "dxf: a 3D-only plug-in writes no '(2D)' block, and a hybrid symbol writes one" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    {
        // A plug-in that draws 3D only: it holds a component group of a box and a line, which
        // passes 3D alone, and the plan pass finds the line. The symbol beside it holds the same
        // group inside a plain group; the plan pass writes nothing for it either way.
        var c = TestCensus.init();
        defer c.deinit();
        _ = try c.layer(1, 1);
        _ = try testCompleteInst(&c, 10, test_identity, .{ 100, 0, 0 });
        _ = try testPlugin(&c, 12);
        try testComponentGroup(&c, 13);
        try c.s.end();
        try c.s.end();
        _ = try c.container(16, 10);
        _ = try c.container(11, 14);
        try testComponentGroup(&c, 15);
        try c.s.end();
        try c.s.end();
        try c.s.end();
        const dxf = try testExportDocument(a, c.s.buf.items, .{});
        try std.testing.expect(dxf.len > 0);
        try std.testing.expectEqual(@as(usize, 0), TestComplete.count(dxf, " (2D)\n"));
    }
    {
        var c = TestCensus.init();
        defer c.deinit();
        _ = try c.layer(1, 1);
        _ = try testCompleteInst(&c, 11, test_identity, .{ 200, 0, 0 });
        try c.s.end();
        _ = try c.container(16, 11);
        _ = try c.box();
        _ = try testCompleteLine(&c, 0, 0, 10, 0);
        try c.s.end();
        try c.s.end();
        const dxf = try testExportDocument(a, c.s.buf.items, .{});
        try std.testing.expect(TestComplete.count(dxf, " (2D)\n") > 0);
    }
    {
        // A design layer saved hidden holds a box. `--match-vectorworks` alone leaves it out;
        // `--match-vectorworks --vw-export=all-design` writes it on the layer, visible.
        var c = TestCensus.init();
        defer c.deinit();
        const hl = try c.layer(1, 1);
        std.mem.writeInt(i16, c.s.buf.items[hl + layer_hidden_at ..][0..2], -1, .little);
        _ = try c.box();
        try c.s.end();
        try c.s.end();
        const match_only = try testExportDocument(a, c.s.buf.items, .{ .keep_hidden = false });
        try std.testing.expectEqual(@as(usize, 0), TestComplete.count(match_only, "0\n3DSOLID\n"));
        const all_design = try testExportDocument(a, c.s.buf.items, .{ .keep_hidden = false, .all_design = true });
        try std.testing.expectEqual(@as(usize, 1), TestComplete.count(all_design, "0\n3DSOLID\n"));
        try std.testing.expectEqual(@as(usize, 0), TestComplete.count(all_design, " (hidden)\n"));
    }
    {
        // With an active sheet layer, `--match-vectorworks --vw-export=current-layer` names the
        // paper layout after the sheet in ACAD_LAYOUT (entries in case-insensitive name order)
        // and AcDbLayout, unless the sheet name is "Model" (case-insensitively), which keeps
        // "Layout1"; other modes keep "Layout1".
        for ([_]struct { name: []const u8, current: bool, match: bool, want: []const u8, paper_first: bool }{
            .{ .name = "A-Sheet", .current = true, .match = true, .want = "A-Sheet", .paper_first = true },
            .{ .name = "Sht-1", .current = true, .match = true, .want = "Sht-1", .paper_first = false },
            .{ .name = "Sht-1", .current = false, .match = true, .want = "Layout1", .paper_first = true },
            .{ .name = "Sht-1", .current = true, .match = false, .want = "Layout1", .paper_first = true },
            .{ .name = "model", .current = true, .match = true, .want = "Layout1", .paper_first = true },
        }) |cs| {
            var c = TestCensus.init();
            defer c.deinit();
            _ = try c.layer(1, 1);
            _ = try c.box();
            try c.s.end();
            const q = layer_name_offsets[0];
            const nl = 2 * cs.name.len;
            const sh = c.ref(try c.s.node(q + 4 + nl + 4, 31), 2);
            std.mem.writeInt(u32, c.s.buf.items[sh + q ..][0..4], @intCast(nl), .little);
            for (cs.name, 0..) |ch, i| c.s.buf.items[sh + q + 4 + 2 * i] = ch;
            c.s.buf.items[sh + q - layer_kind_before_name] = 2;
            c.s.buf.items[sh + 31] = 1;
            try c.s.end();
            try c.s.end();
            const dxf = try testExportDocument(a, c.s.buf.items, .{ .keep_hidden = !cs.match, .current_layer = cs.current });
            const want_dict = if (cs.paper_first)
                try std.fmt.allocPrint(a, "100\nAcDbDictionary\n281\n1\n3\n{s}\n350\n{X}\n3\nModel\n350\n{X}\n", .{ cs.want, main.H_LAYOUT_PAPER, main.H_LAYOUT_MODEL })
            else
                try std.fmt.allocPrint(a, "100\nAcDbDictionary\n281\n1\n3\nModel\n350\n{X}\n3\n{s}\n350\n{X}\n", .{ main.H_LAYOUT_MODEL, cs.want, main.H_LAYOUT_PAPER });
            defer a.free(want_dict);
            const want_rec = try std.fmt.allocPrint(a, "100\nAcDbLayout\n1\n{s}\n70\n1\n71\n1\n", .{cs.want});
            defer a.free(want_rec);
            try std.testing.expectEqual(@as(usize, 1), TestComplete.count(dxf, want_dict));
            try std.testing.expectEqual(@as(usize, 1), TestComplete.count(dxf, want_rec));
        }
    }
}

test "dxf: a symbol's group of working-plane 2D is written in the default export and left out with --match-vectorworks" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    for ([_]bool{ true, false }) |keep_hidden| {
        var c = TestCensus.init();
        defer c.deinit();
        _ = try c.layer(1, 1);
        _ = try testCompleteInst(&c, 11, test_identity, .{ 0, 0, 0 });
        try c.s.end();
        _ = c.ref(try c.s.node(196, 16), 11);
        _ = try testCompleteLine(&c, 0, 20, 10, 20);
        _ = try c.container(11, 13);
        const ln = try testCompleteLine(&c, 0, 0, 10, 0);
        c.s.buf.items[ln + 53] = 0x80;
        try c.s.end();
        try c.s.end();
        try c.s.end();
        const dxf = try testExportDocument(a, c.s.buf.items, .{ .keep_hidden = keep_hidden });
        // The flat line in both exports; the group's line only where the symbol is one block.
        std.testing.expectEqual(@as(usize, if (keep_hidden) 2 else 1), TestComplete.count(dxf, "\nLINE\n")) catch |err| {
            std.debug.print("keep_hidden {}\n", .{keep_hidden});
            return err;
        };
    }
}

test "dxf: with --match-vectorworks, a symbol plan block writes the ATTDEFs of its definition's records" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var c = TestCensus.init();
    defer c.deinit();
    const fmt = c.ref(try c.s.node(96 + 136, 47), 9);
    std.mem.writeInt(u32, c.s.buf.items[fmt + 80 ..][0..4], 1, .little);
    std.mem.writeInt(u16, c.s.buf.items[fmt + 96 ..][0..2], 1, .little);
    std.mem.writeInt(u16, c.s.buf.items[fmt + 96 + 8 ..][0..2], 'T', .little);
    _ = try c.layer(1, 1);
    _ = try testCompleteInst(&c, 10, test_identity, .{ 100, 0, 0 });
    _ = try testCompleteInst(&c, 11, test_identity, .{ 200, 0, 0 });
    try c.s.end();
    _ = c.ref(try c.s.node(196, 16), 10);
    const r10 = try c.s.node(96, 48);
    std.mem.writeInt(u32, c.s.buf.items[r10 + 80 ..][0..4], 9, .little);
    _ = try testCompleteLine(&c, 0, 0, 10, 0);
    try c.s.end();
    _ = c.ref(try c.s.node(196, 16), 11);
    const r11 = try c.s.node(96, 48);
    std.mem.writeInt(u32, c.s.buf.items[r11 + 80 ..][0..4], 9, .little);
    _ = try c.box();
    _ = try testCompleteLine(&c, 0, 0, 10, 0);
    try c.s.end();
    try c.s.end();
    const dxf = try testExportDocument(a, c.s.buf.items, .{ .keep_hidden = false });
    try std.testing.expectEqual(@as(usize, 2), TestComplete.count(dxf, "0\nATTDEF\n"));
    try std.testing.expectEqual(@as(usize, 2), TestComplete.count(dxf, "0\nATTRIB\n"));
    try std.testing.expect(TestComplete.count(dxf, " (2D)\n") > 0);
}

test "dxf: with --match-vectorworks, a design layer with a turned view and t != 0 turns onto layer 0 only when a sheet layer is active" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    for ([_]bool{ false, true }) |sheet_active| {
        var c = TestCensus.init();
        defer c.deinit();
        const lay = try c.layer(1, 1);
        if (!sheet_active) c.s.buf.items[lay + 31] = 1;
        const iso = test_iso ++ [3]f64{ 10, 20, 30 };
        for (iso, 0..) |v, i| c.s.put(lay + 360 + 8 * i, v);
        _ = try c.box();
        _ = try testCompleteLine(&c, 0, 0, 10, 0);
        _ = try testCompleteInst(&c, 10, test_identity, .{ 100, 0, 0 });
        try c.s.end();
        _ = try c.container(16, 10);
        _ = try c.box();
        _ = try testCompleteLine(&c, 0, 0, 10, 0);
        try c.s.end();
        const sh = try c.layer(2, 2);
        const q = layer_name_offsets[0];
        c.s.buf.items[sh + q + 4] = 'S';
        c.s.put(sh + 248, 1.0);
        if (sheet_active) c.s.buf.items[sh + 31] = 1;
        try c.s.end();
        try c.s.end();
        const dxf = try testExportDocument(a, c.s.buf.items, .{ .keep_hidden = false });
        try std.testing.expectEqual(@as(usize, if (sheet_active) 2 else 1), TestComplete.count(dxf, "0\n3DSOLID\n"));
        try std.testing.expectEqual(@as(usize, if (sheet_active) 0 else 2), TestComplete.count(dxf, "0\nLINE\n"));
        try std.testing.expectEqual(@as(usize, if (sheet_active) 0 else 4), TestComplete.count(dxf, " (2D)\n"));
        try std.testing.expectEqual(@as(usize, if (sheet_active) 4 else 0), TestComplete.count(dxf, " (3D)\n"));
        const solid = std.mem.indexOf(u8, dxf, "0\n3DSOLID\n").?;
        const end = std.mem.indexOfPos(u8, dxf, solid + 2, "\n100\nAcDbModelerGeometry\n").?;
        try std.testing.expectEqual(@as(usize, 1), TestComplete.count(dxf[solid..end], if (sheet_active) "\n8\n0\n" else "\n8\nL\n"));
        const ins = std.mem.indexOf(u8, dxf, "0\nINSERT\n").?;
        const ins_end = std.mem.indexOfPos(u8, dxf, ins + 2, "\n100\nAcDbBlockReference\n").?;
        try std.testing.expectEqual(@as(usize, 1), TestComplete.count(dxf[ins..ins_end], if (sheet_active) "\n8\n0\n" else "\n8\nL\n"));
    }
}

test "dxf: a hybrid symbol whose 3D is omitted drops its empty '(3D)' block without leaking or double-freeing buffers" {
    const gpa = std.testing.allocator;
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    _ = try testCompleteInst(&c, 10, test_identity, .{ 0, 0, 0 });
    try c.s.end();
    _ = c.ref(try c.s.node(196, 16), 10);
    _ = try c.s.extrude(.{ 0, 0, 0 });
    try c.s.end();
    _ = try testCompleteLine(&c, 0, 0, 10, 0);
    try c.s.end();
    try c.s.end();
    const doc = blk: {
        var arena = std.heap.ArenaAllocator.init(gpa);
        defer arena.deinit();
        break :blk try gpa.dupe(u8, try testDocument(arena.allocator(), c.s.buf.items));
    };
    defer gpa.free(doc);
    var captured: ArrayList(u8) = .empty;
    defer captured.deinit(gpa);
    dxf_capture = &captured;
    defer dxf_capture = null;
    var rows: ArrayList(u8) = .empty;
    defer rows.deinit(gpa);
    report_capture = &rows;
    defer report_capture = null;
    var buf: [1 << 14]u8 = undefined;
    var out = Out{ .io = std.testing.io, .file = Io.File.stderr(), .buf = &buf };
    try cmdDxf(gpa, std.testing.io, &out, doc, "(memory)", .{});
    try std.testing.expect(TestComplete.count(captured.items, " (2D)\n") > 0);
    try std.testing.expectEqual(@as(usize, 0), TestComplete.count(captured.items, " (3D)\n"));
}

test "complete export: in match mode a layer with a turned view and t not 0 writes its 3D, the 3D block of a hybrid symbol, and no 2D" {
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    _ = try c.box();
    _ = try c.mesh40(2, &test_mesh_quad, &test_mesh_quad_faces);
    try c.s.end();
    _ = try testCompleteLine(&c, 0, 0, 10, 0);
    _ = try testCompleteInst(&c, 10, test_identity, .{ 100, 0, 0 });
    _ = try testCompleteInst(&c, 11, test_identity, .{ 200, 0, 0 });
    _ = try testCompleteInst(&c, 12, test_identity, .{ 300, 0, 0 });
    try c.s.end();
    _ = try c.container(16, 10);
    _ = try c.box();
    try c.s.end();
    _ = try c.container(16, 11);
    _ = try c.box();
    _ = try testCompleteLine(&c, 0, 0, 10, 0);
    try c.s.end();
    const flat_def = try c.container(16, 12);
    _ = try testCompleteLine(&c, 0, 0, 10, 0);
    try c.s.end();
    try c.finish(16, &.{});
    const iso = test_iso ++ [3]f64{ 10, 20, 30 };
    const t = try TestComplete.runPlan(&c, &.{}, mesh_document_entries, .match, false, iso, true);
    defer t.deinit();
    const ent = t.ent.written();
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(ent, "0\n3DSOLID\n"));
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(ent, "0\nPOLYLINE\n"));
    try std.testing.expectEqual(@as(usize, 0), TestComplete.count(ent, "0\nLINE\n"));
    try std.testing.expectEqual(@as(usize, 2), TestComplete.count(ent, "0\nINSERT\n"));
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(ent, " (3D)\n"));
    try std.testing.expectEqual(@as(usize, 0), TestComplete.count(t.blks.written(), "0\nLINE\n"));
    try std.testing.expectEqual(Complete.Unreached.alternate_2d, t.cx.skipped.get(c.tree.by_off.get(flat_def).?).?);
}

test "complete export: a body in a component group of a plug-in is written and stays out of the header extent" {
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    const pi = try c.s.node(336, parametric_node);
    for (test_identity, 0..) |x, i| c.s.put(pi + 240 + 8 * i, x);
    c.s.put(pi + 312, 500);
    _ = try c.box();
    const g = try c.container(11, 0);
    c.s.buf.items[g + 0x2f] = 0x12;
    _ = try c.s.extrude(.{ 1000, 0, 0 });
    _ = try c.s.lattice(&test_box, .{ 0, 0, 10 });
    try c.s.end();
    try c.s.end();
    try c.s.end();
    try c.finish(16, &.{});
    const t = try TestComplete.run(&c);
    defer t.deinit();
    try std.testing.expectEqual(@as(usize, 2), TestComplete.count(t.blks.written(), "0\n3DSOLID\n"));
    var bb = t.cx.bbox;
    try headerExtents(std.testing.allocator, t.cx.blocks.items, t.ext.prims.items, t.cx.placements.items, t.cx.place_off.items, &bb, t.cx.ins_bbox, null);
    try std.testing.expectApproxEqAbs(@as(f64, 540), bb[2], 1e-9);
}

test "complete export: a body in a group of a plug-in that holds a plug-in is left out, with or without --match-vectorworks" {
    for ([_]TestComplete.Hidden{ .archive, .omit_classes, .match }) |mode| for ([_]bool{ false, true }) |nested| {
        var c = TestCensus.init();
        defer c.deinit();
        _ = try c.layer(1, 1);
        const pi = try c.s.node(336, parametric_node);
        for (test_identity, 0..) |x, i| c.s.put(pi + 240 + 8 * i, x);
        const g = try c.container(11, 0);
        c.s.buf.items[g + 0x2f] = 0x21;
        const body = try c.s.extrude(.{ 1000, 0, 0 });
        _ = try c.s.lattice(&test_box, .{ 0, 0, 10 });
        try c.s.end();
        try c.s.end();
        if (nested) {
            const inner = try c.s.node(336, parametric_node);
            for (test_identity, 0..) |x, i| c.s.put(inner + 240 + 8 * i, x);
            _ = try c.box();
            try c.s.end();
        }
        try c.s.end();
        try c.finish(16, &.{});
        const t = try TestComplete.runWith(&c, &.{}, mesh_document_entries, mode, false);
        defer t.deinit();
        try std.testing.expectEqual(nested, t.row(body).?.status == .alternate);
    };
}

test "complete export: a text in a data group of a plug-in is left out, and a text in a plain group is walked" {
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    const pi = try c.s.node(336, parametric_node);
    for (test_identity, 0..) |x, i| c.s.put(pi + 240 + 8 * i, x);
    const T = struct {
        // One style record and the one character 'A', with a style size of 10.
        pub fn text(st: *TestStream) !void {
            const off = try st.node(262 + 38 + 10, text_node);
            std.mem.writeInt(u16, st.buf.items[off + 166 ..][0..2], 1, .little);
            std.mem.writeInt(u16, st.buf.items[off + 258 ..][0..2], 1, .little);
            st.put(off + 262 + 22, 10);
            std.mem.writeInt(u16, st.buf.items[off + 262 + 38 + 8 ..][0..2], 'A', .little);
        }
    };
    const g = try c.container(11, 0);
    c.s.buf.items[g + 0x2f] = 0x12;
    try T.text(&c.s);
    try c.s.end();
    _ = try c.container(11, 0);
    try T.text(&c.s);
    try c.s.end();
    try c.s.end();
    try c.finish(16, &.{});
    const t = try TestComplete.run(&c);
    defer t.deinit();
    try std.testing.expectEqual(@as(usize, 1), t.cx.c.declined_text);
    const all = TestComplete.count(t.ent.written(), "0\nMTEXT\n") + TestComplete.count(t.blks.written(), "0\nMTEXT\n");
    try std.testing.expectEqual(@as(usize, 1), all);
}

test "complete export: a td56 worksheet image writes a WIPEOUT and an INSERT of a block with its border and a LINE per cell edge" {
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    const ws = c.ref(try c.s.node(200, 18), 9);
    std.mem.writeInt(u16, c.s.buf.items[ws + 150 ..][0..2], 3, .little);
    std.mem.writeInt(u16, c.s.buf.items[ws + 158 ..][0..2], 13, .little);
    std.mem.writeInt(u16, c.s.buf.items[ws + 160 ..][0..2], 130, .little);
    const img = try c.s.node(192, 56);
    for ([_]f64{ 61.25, 24.5, -855.9722222222222, 6903.666666666667 }, 0..) |v, i| c.s.put(img + 104 + 8 * i, v);
    std.mem.writeInt(u32, c.s.buf.items[img + 0x8C ..][0..4], 9, .little);
    try c.finish(16, &.{});
    const t = try TestComplete.run(&c);
    defer t.deinit();
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(t.ent.written(), "0\nWIPEOUT\n"));
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(t.ent.written(), "0\nINSERT\n"));
    const blks = t.blks.written();
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(blks, "0\nWIPEOUT\n"));
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(blks, "70\n129\n"));
    try std.testing.expectEqual(@as(usize, 4), TestComplete.count(blks, "0\nVERTEX\n"));
    try std.testing.expectEqual(@as(usize, 3 * 4 * 2 + 3 + 4), TestComplete.count(blks, "0\nLINE\n"));
    try std.testing.expect(std.mem.indexOf(u8, blks, "10\n24.500000\n20\n-168.055556\n30\n0.0\n11\n2317.555556\n21\n-168.055556\n") != null);
    try std.testing.expect(t.cx.bbox[0] > t.cx.bbox[2]);
    try std.testing.expect(t.cx.ins_bbox[0] > t.cx.ins_bbox[2]);
}

test "complete export: a td56 worksheet image of more than 1 << 20 cells is not written" {
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    const ws = c.ref(try c.s.node(200, 18), 9);
    std.mem.writeInt(u16, c.s.buf.items[ws + 150 ..][0..2], 65535, .little);
    std.mem.writeInt(u16, c.s.buf.items[ws + 158 ..][0..2], 1, .little);
    std.mem.writeInt(u16, c.s.buf.items[ws + 160 ..][0..2], 1, .little);
    const img = try c.s.node(192, 56);
    for ([_]f64{ 0.17, 0, 0, 655.35 }, 0..) |v, i| c.s.put(img + 104 + 8 * i, v);
    std.mem.writeInt(u32, c.s.buf.items[img + 0x8C ..][0..4], 9, .little);
    try c.finish(16, &.{});
    const t = try TestComplete.run(&c);
    defer t.deinit();
    try std.testing.expectEqual(@as(usize, 0), TestComplete.count(t.ent.written(), "0\nINSERT\n"));
    try std.testing.expectEqual(@as(usize, 0), TestComplete.count(t.blks.written(), "0\nLINE\n"));
}

test "complete export: --match-vectorworks leaves out the 3D bodies in a gorp group of a plug-in" {
    for ([_]bool{ false, true }) |match| {
        var c = TestCensus.init();
        defer c.deinit();
        _ = try c.layer(1, 1);
        const pi = try c.s.node(336, parametric_node);
        for (test_identity, 0..) |x, i| c.s.put(pi + 240 + 8 * i, x);
        const plain = try c.mesh40(2, &test_mesh_quad, &test_mesh_quad_faces);
        try c.s.end();
        _ = try c.container(11, 0);
        const tag = try c.s.node(84, 76);
        @memcpy(c.s.buf.items[tag + 80 ..][0..4], "gorp");
        const box = try c.box();
        const data = try c.mesh40(3, &test_mesh_quad, &test_mesh_quad_faces);
        try c.s.end();
        try c.s.end();
        try c.s.end();
        try c.finish(16, &.{});
        const t = try TestComplete.runWith(&c, &.{}, mesh_document_entries, if (match) .match else .archive, false);
        defer t.deinit();
        const blks = t.blks.written();
        try std.testing.expectEqual(@as(usize, if (match) 1 else 2), TestComplete.count(blks, "AcDbPolyFaceMesh\n"));
        try std.testing.expectEqual(@as(usize, if (match) 0 else 1), TestComplete.count(blks, "0\n3DSOLID\n"));
        try std.testing.expect(t.row(plain).?.status != .unreached);
        for ([_]usize{ box, data }) |x| {
            try std.testing.expectEqual(match, t.row(x).?.status == .unreached);
            if (match) try std.testing.expect(std.mem.endsWith(u8, t.row(x).?.detail.?, ": alternate_2d"));
        }
    }
}

test "complete export: --match-vectorworks leaves out the 2D in a gtap or gorp group of a plug-in" {
    for ([_]bool{ false, true }) |match| {
        for ([_]*const [4]u8{ "gtap", "gorp" }) |name| {
            var c = TestCensus.init();
            defer c.deinit();
            _ = try c.layer(1, 1);
            const pi = try c.s.node(336, parametric_node);
            for (test_identity, 0..) |x, i| c.s.put(pi + 240 + 8 * i, x);
            const T = struct {
                pub fn line(st: *TestStream, x: f64) !void {
                    const off = try st.node(140, 2);
                    std.mem.writeInt(i32, st.buf.items[off + 0x50 ..][0..4], 2, .little);
                    for ([_]f64{ 0, x, 5, x }, 0..) |v, i| st.put(off + 104 + 8 * i, v);
                }
            };
            try T.line(&c.s, 1);
            _ = try c.container(11, 0);
            const tag = try c.s.node(84, 76);
            @memcpy(c.s.buf.items[tag + 80 ..][0..4], name);
            try T.line(&c.s, 2);
            try c.s.end();
            try c.s.end();
            try c.finish(16, &.{});
            const t = try TestComplete.runWith(&c, &.{}, mesh_document_entries, if (match) .match else .archive, false);
            defer t.deinit();
            const all = TestComplete.count(t.ent.written(), "0\nLINE\n") + TestComplete.count(t.blks.written(), "0\nLINE\n");
            try std.testing.expectEqual(@as(usize, if (match) 1 else 2), all);
        }
    }
}

test "complete export: --match-vectorworks leaves out the 2D in a component group of a plug-in" {
    for ([_]bool{ false, true }) |match| {
        var c = TestCensus.init();
        defer c.deinit();
        _ = try c.layer(1, 1);
        const pi = try c.s.node(336, parametric_node);
        for (test_identity, 0..) |x, i| c.s.put(pi + 240 + 8 * i, x);
        const T = struct {
            pub fn line(st: *TestStream, x: f64) !void {
                const off = try st.node(140, 2);
                std.mem.writeInt(i32, st.buf.items[off + 0x50 ..][0..4], 2, .little);
                for ([_]f64{ 0, x, 5, x }, 0..) |v, i| st.put(off + 104 + 8 * i, v);
            }
        };
        try T.line(&c.s, 1);
        const g = try c.container(11, 0);
        c.s.buf.items[g + 0x2f] = 0x12;
        const tag = try c.s.node(84, 76);
        @memcpy(c.s.buf.items[tag + 80 ..][0..4], "gles");
        try T.line(&c.s, 2);
        try c.s.end();
        try c.s.end();
        try c.finish(16, &.{});
        const t = try TestComplete.runWith(&c, &.{}, mesh_document_entries, if (match) .match else .archive, false);
        defer t.deinit();
        const all = TestComplete.count(t.ent.written(), "0\nLINE\n") + TestComplete.count(t.blks.written(), "0\nLINE\n");
        try std.testing.expectEqual(@as(usize, if (match) 1 else 2), all);
    }
}

test "complete export: --match-vectorworks leaves out the instances in a gorp group of a plug-in" {
    for ([_]bool{ false, true }) |match| {
        var c = TestCensus.init();
        defer c.deinit();
        _ = try c.layer(1, 1);
        const pi = try c.s.node(336, parametric_node);
        for (test_identity, 0..) |x, i| c.s.put(pi + 240 + 8 * i, x);
        _ = try testCompleteInst(&c, 11, test_identity, .{ 200, 0, 0 });
        _ = try c.container(11, 0);
        const tag = try c.s.node(84, 76);
        @memcpy(c.s.buf.items[tag + 80 ..][0..4], "gorp");
        _ = try testCompleteInst(&c, 11, test_identity, .{ 200, 0, 0 });
        try c.s.end();
        try c.s.end();
        try c.s.end();
        _ = try c.container(16, 11);
        _ = try c.box();
        try c.s.end();
        try c.finish(16, &.{});
        const t = try TestComplete.runWith(&c, &.{}, mesh_document_entries, if (match) .match else .archive, false);
        defer t.deinit();
        const all = try std.mem.concat(std.testing.allocator, u8, &.{ t.ent.written(), t.blks.written() });
        defer std.testing.allocator.free(all);
        try std.testing.expectEqual(@as(usize, if (match) 2 else 3), TestComplete.count(all, "0\nINSERT\n"));
        try std.testing.expectEqual(@as(usize, 1), TestComplete.count(all, "0\n3DSOLID\n"));
    }
}

test "complete export: a group that holds a symbol with a 2D and a 3D view stays on the layer walk" {
    inline for (.{ TestComplete.Hidden.archive, .match }) |hidden| {
        var c = TestCensus.init();
        defer c.deinit();
        _ = try c.layer(1, 1);
        const mixed = try c.container(11, 0);
        _ = try testCompleteLine(&c, 0, 0, 10, 0);
        _ = try testCompleteInst(&c, 11, test_identity, .{ 200, 0, 0 });
        try c.s.end();
        const solo = try c.container(11, 0);
        _ = try testCompleteLine(&c, 0, 0, 10, 0);
        _ = try testCompleteInst(&c, 10, test_identity, .{ 100, 0, 0 });
        try c.s.end();
        try c.s.end();
        _ = try c.container(16, 10);
        _ = try c.box();
        try c.s.end();
        _ = try c.container(16, 11);
        _ = try c.box();
        _ = try testCompleteLine(&c, 0, 0, 10, 0);
        try c.s.end();
        try c.finish(16, &.{});
        const t = try TestComplete.runPlan(&c, &.{}, mesh_document_entries, hidden, false, null, true);
        defer t.deinit();
        try std.testing.expect(!t.cx.groupBlock(c.tree.by_off.get(mixed).?));
        try std.testing.expect(t.cx.groupBlock(c.tree.by_off.get(solo).?));
    }
}

test "complete export: a group after an image that holds one 2D leaf is its crop and stays on the layer walk" {
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    _ = try c.s.node(min_node_size, 14);
    _ = try c.s.node(min_node_size, 76);
    const crop = try c.container(11, 0);
    _ = try c.s.node(min_node_size, 76);
    _ = try testCompleteLine(&c, 0, 0, 10, 0);
    try c.s.end();
    _ = try testCompleteLine(&c, 0, 0, 10, 0);
    const after_line = try c.container(11, 0);
    _ = try testCompleteLine(&c, 0, 0, 10, 0);
    try c.s.end();
    _ = try c.s.node(min_node_size, 14);
    const two = try c.container(11, 0);
    _ = try testCompleteLine(&c, 0, 0, 10, 0);
    _ = try testCompleteLine(&c, 0, 10, 10, 10);
    try c.s.end();
    try c.s.end();
    try c.finish(16, &.{});
    const t = try TestComplete.run(&c);
    defer t.deinit();
    try std.testing.expect(!t.cx.groupBlock(c.tree.by_off.get(crop).?));
    try std.testing.expect(t.cx.groupBlock(c.tree.by_off.get(after_line).?));
    try std.testing.expect(t.cx.groupBlock(c.tree.by_off.get(two).?));
}

test "complete export: a layer box is a 3DSOLID on its layer, and a definition placed twice is one block with two INSERTs" {
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    const top = try c.box();
    _ = try testCompleteInst(&c, 10, test_identity, .{ 100, 0, 0 });
    _ = try testCompleteInst(&c, 10, test_identity, .{ 200, 0, 50 });
    try c.s.end();
    _ = try c.container(16, 10);
    const in_def = try c.box();
    try c.s.end();
    try c.finish(16, &.{});
    const t = try TestComplete.run(&c);
    defer t.deinit();
    const ent = t.ent.written();
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(ent, "0\n3DSOLID\n"));
    try std.testing.expectEqual(@as(usize, 3), TestComplete.count(ent, "\n8\nL\n"));
    try std.testing.expectEqual(@as(usize, 2), TestComplete.count(ent, "0\nINSERT\n"));
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(t.blks.written(), "0\n3DSOLID\n"));
    try std.testing.expectEqual(@as(usize, 1), t.cx.blocks.items.len);
    try std.testing.expectEqual(@as(usize, 2), t.cx.blocks.items[0].placed);
    try std.testing.expectEqual(export_report.Status.exact, t.row(top).?.status);
    try std.testing.expectEqualStrings("L", t.row(top).?.layer.?);
    try std.testing.expectEqual(@as(u64, 1), t.row(top).?.placements);
    try std.testing.expectEqual(export_report.Status.exact, t.row(in_def).?.status);
    try std.testing.expectEqual(@as(u64, 2), t.row(in_def).?.placements);
    try std.testing.expectEqual(@as(?usize, null), t.cycle);
}

test "complete export: nested instances multiply placements, and negative and nonuniform scales keep their sign" {
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    for (0..3) |i| _ = try testCompleteInst(&c, 10, test_identity, .{ 0, 100 * @as(f64, @floatFromInt(i)), 0 });
    try c.s.end();
    // A places B twice: once mirrored in x, once stretched 2 in y.
    _ = try c.container(16, 10);
    _ = try testCompleteInst(&c, 11, .{ -1, 0, 0, 0, 1, 0, 0, 0, 1 }, .{ 0, 0, 0 });
    _ = try testCompleteInst(&c, 11, .{ 1, 0, 0, 0, 2, 0, 0, 0, 1 }, .{ 50, 0, 0 });
    try c.s.end();
    _ = try c.container(16, 11);
    const in_b = try c.box();
    try c.s.end();
    try c.finish(16, &.{});
    const t = try TestComplete.run(&c);
    defer t.deinit();
    try std.testing.expectEqual(@as(u64, 6), t.row(in_b).?.placements);
    try std.testing.expectEqual(@as(usize, 2), t.cx.blocks.items.len);
    try std.testing.expectEqual(@as(usize, 5), t.cx.c.inserts);
    // Block A holds both INSERTs of B. Each is placed in A.
    var in_a: usize = 0;
    for (t.cx.placements.items) |p| in_a += @intFromBool(p.parent != null and p.parent.? == 0);
    try std.testing.expectEqual(@as(usize, 2), in_a);
    const blks = t.blks.written();
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(blks, "\n42\n2.0"));
    // The mirror in x is a scale of -1 on one axis with a 180-degree turn, or -1 in 41.
    try std.testing.expect(TestComplete.count(blks, "\n41\n-1.0") + TestComplete.count(blks, "\n42\n-1.0") + TestComplete.count(blks, "\n43\n-1.0") == 1);
    try std.testing.expectEqual(@as(usize, 0), t.diags(.degenerate_transform));
}

test "complete export: a recursive instance and a missing target write diagnostics and no INSERT" {
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    _ = try testCompleteInst(&c, 10, test_identity, .{ 0, 0, 0 });
    // Ref 14 has address 0 in the reference list.
    const missing = try testCompleteInst(&c, 14, test_identity, .{ 0, 0, 0 });
    try c.s.end();
    _ = try c.container(16, 10);
    _ = try c.box();
    const self_inst = try testCompleteInst(&c, 10, test_identity, .{ 10, 0, 0 });
    try c.s.end();
    try c.finish(16, &.{14});
    const t = try TestComplete.run(&c);
    defer t.deinit();
    try std.testing.expectEqual(@as(usize, 1), t.diags(.recursive_block));
    try std.testing.expectEqual(@as(usize, 1), t.diags(.missing_ref));
    for (t.cx.diags.items) |d| switch (d.code) {
        .recursive_block => try std.testing.expectEqual(self_inst, d.off),
        .missing_ref => {
            try std.testing.expectEqual(missing, d.off);
            try std.testing.expectEqualStrings("unresolved", d.detail.?);
        },
        else => {},
    };
    try std.testing.expectEqual(@as(usize, 1), t.cx.c.inserts);
    try std.testing.expectEqual(@as(?usize, null), t.cycle);
}

test "complete export: a zero-scale instance is left out with degenerate_transform and missing_placement" {
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    const flat = try testCompleteInst(&c, 10, .{ 1, 0, 0, 0, 0, 0, 0, 0, 1 }, .{ 0, 0, 0 });
    const nan = try testCompleteInst(&c, 10, .{ std.math.nan(f64), 0, 0, 0, 1, 0, 0, 0, 1 }, .{ 0, 0, 0 });
    const shear = try testCompleteInst(&c, 10, .{ 1, 0, 0, 1, 1, 0, 0, 0, 1 }, .{ 0, 0, 0 });
    _ = try testCompleteInst(&c, 10, test_identity, .{ 0, 0, 0 });
    try c.s.end();
    _ = try c.container(16, 10);
    _ = try c.box();
    try c.s.end();
    try c.finish(16, &.{});
    const t = try TestComplete.run(&c);
    defer t.deinit();
    try std.testing.expectEqual(@as(usize, 1), t.cx.c.inserts);
    try std.testing.expectEqual(@as(usize, 1), t.diags(.degenerate_transform));
    try std.testing.expectEqual(@as(usize, 1), t.diags(.nonfinite_transform));
    try std.testing.expectEqual(@as(usize, 1), t.diags(.unrepresentable_transform));
    for (t.cx.diags.items) |d| switch (d.code) {
        .degenerate_transform => {
            try std.testing.expectEqual(flat, d.off);
            try std.testing.expectEqual(export_report.Reason.missing_placement, d.reason.?);
        },
        .nonfinite_transform => try std.testing.expectEqual(nan, d.off),
        .unrepresentable_transform => try std.testing.expectEqual(shear, d.off),
        else => {},
    };
    try std.testing.expectEqual(@as(usize, 0), TestComplete.count(t.ent.written(), "\n41\n0.0"));
}

test "complete export: a hybrid symbol writes its 3D and counts its 2D as alternate, and a 2D-only symbol keeps its 2D" {
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    _ = try testCompleteInst(&c, 10, test_identity, .{ 0, 0, 0 });
    _ = try testCompleteInst(&c, 11, test_identity, .{ 0, 0, 0 });
    const plan = try c.s.profile(&.{ .{ 0, 0, 0 }, .{ 10, 0, 0 }, .{ 10, 10, 0 } });
    try c.s.end();
    // Hybrid: a plan polyline and a box. A component group holds a second box.
    _ = try c.container(16, 10);
    _ = try c.s.profile(&.{ .{ 0, 0, 0 }, .{ 40, 0, 0 }, .{ 40, 30, 0 } });
    const body = try c.box();
    const cg = try c.container(11, 12);
    c.s.buf.items[cg + 0x2f] = 2;
    const alt = try c.box();
    try c.s.end();
    try c.s.end();
    // 2D only.
    _ = try c.container(16, 11);
    _ = try c.s.profile(&.{ .{ 0, 0, 0 }, .{ 5, 0, 0 }, .{ 5, 5, 0 } });
    try c.s.end();
    try c.finish(16, &.{});
    _ = plan;
    const t = try TestComplete.run(&c);
    defer t.deinit();
    try std.testing.expectEqual(export_report.Status.exact, t.row(body).?.status);
    try std.testing.expectEqual(export_report.Status.alternate, t.row(alt).?.status);
    try std.testing.expectEqual(@as(usize, 1), t.cx.c.alternate_2d);
    try std.testing.expectEqual(@as(usize, 2), t.cx.c.inserts);
    // The 2D-only block writes its polyline. The model-scope rule declines the bare td21 on the layer.
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(t.blks.written(), "0\nLWPOLYLINE\n") + TestComplete.count(t.blks.written(), "0\nPOLYLINE\n"));
    try std.testing.expectEqual(@as(usize, 1), t.cx.c.declined_2d);
}

test "complete export: the 3D of a hybrid symbol with a hidden class goes on 0 (hidden), and match mode leaves it out" {
    var c = TestCensus.init();
    defer c.deinit();
    const co = try c.s.node(class_visibility.record_size, class_visibility.node_type);
    std.mem.writeInt(i16, c.s.buf.items[co + class_visibility.visibility_at ..][0..2], -1, .little);
    _ = try c.layer(1, 1);
    _ = try testCompleteInst(&c, 10, test_identity, .{ 0, 0, 0 });
    try c.s.end();
    _ = try c.container(16, 10);
    _ = try c.s.profile(&.{ .{ 0, 0, 0 }, .{ 40, 0, 0 }, .{ 40, 30, 0 } });
    const body = testCompleteClass(&c, try c.box(), 50);
    try c.s.end();
    try c.finish(16, &.{});
    for ([_]TestComplete.Hidden{ .archive, .match }) |h| {
        const t = try TestComplete.runWith(&c, &.{.{ 50, co, "C" }}, mesh_document_entries, h, false);
        defer t.deinit();
        try std.testing.expect(t.row(body).?.hidden);
        try std.testing.expect(std.mem.indexOf(u8, t.blks.written(), "\n60\n1\n") == null);
        const solid = std.mem.indexOf(u8, t.blks.written(), "0\n3DSOLID\n");
        if (h == .archive) {
            try std.testing.expect(std.mem.indexOf(u8, t.blks.written()[solid.?..], "\n8\n0 (hidden)\n") != null);
        } else try std.testing.expect(solid == null);
    }
}

test "complete export: owners without a decoder or a cache are omitted with their cause, and unplaced definitions are unreached" {
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    const empty_mesh = try c.container(40, 2);
    try c.s.end();
    const csg = try c.container(csg_tree_node, 3);
    try c.s.end();
    // A qPoly with one point.
    const q = try c.s.qpoly(&.{.{ 0, 0, 0 }});
    try c.s.end();
    const def = try c.container(16, 10);
    const unplaced = try c.box();
    try c.s.end();
    try c.finish(16, &.{});
    const t = try TestComplete.run(&c);
    defer t.deinit();
    // `mesh.decode` refuses a td40 shorter than its vertex count field.
    const m = t.row(empty_mesh).?;
    try std.testing.expectEqual(export_report.Status.omitted, m.status);
    try std.testing.expectEqual(export_report.Reason.missing_topology, m.reason.?);
    try std.testing.expectEqualStrings("td40 record_short", m.detail.?);
    const r = t.row(csg).?;
    try std.testing.expectEqual(export_report.Status.omitted, r.status);
    try std.testing.expectEqual(export_report.Reason.missing_topology, r.reason.?);
    try std.testing.expectEqual(export_report.Status.omitted, t.row(q).?.status);
    try std.testing.expectEqual(export_report.Status.unreached, t.row(unplaced).?.status);
    const why = try std.fmt.allocPrint(std.testing.allocator, "definition {d}: unplaced_definition", .{def});
    defer std.testing.allocator.free(why);
    try std.testing.expectEqualStrings(why, t.row(unplaced).?.detail.?);
    // The fallback, omitted and unreached rows are lines. The summary is the last line.
    const rep = t.rep.written();
    try std.testing.expectEqual(@as(usize, 4), TestComplete.count(rep, "\"kind\":\"object\""));
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(rep, "\"status\":\"unreached\",\"reason\":null,\"detail\":\"definition "));
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(rep, ": unplaced_definition\",\"representation\":null,\"placements\":0}"));
    const last = std.mem.lastIndexOfScalar(u8, rep[0 .. rep.len - 1], '\n').?;
    const a = std.testing.allocator;
    var p = try std.json.parseFromSlice(std.json.Value, a, rep[last + 1 ..], .{});
    defer p.deinit();
    try std.testing.expectEqualStrings("summary", testStr(p.value, "kind"));
    try std.testing.expectEqual(@as(i64, 3), testInt(p.value, "omitted"));
    try std.testing.expectEqual(@as(i64, 1), testInt(p.value, "unreached"));
    try std.testing.expectEqual(@as(i64, 4), testInt(p.value, "owners"));
    try std.testing.expectEqual(@as(usize, 1), t.diags(.view_visibility_undecoded));
}

test "complete export: a box under groups nested to the depth cap is written, and a 70-level chain of doubled instances saturates" {
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    for (0..main.max_tree_depth - 2) |_| _ = try c.container(11, 0);
    const deep = try c.box();
    for (0..main.max_tree_depth - 2) |_| try c.s.end();
    _ = try testCompleteInst(&c, 100, test_identity, .{ 0, 0, 0 });
    try c.s.end();
    for (0..70) |i| {
        _ = try c.container(16, @intCast(100 + i));
        if (i == 69) {
            _ = try c.box();
        } else for (0..2) |_| {
            _ = try testCompleteInst(&c, @intCast(101 + i), test_identity, .{ 0, 0, 0 });
        }
        try c.s.end();
    }
    try c.finish(200, &.{});
    const t = try TestComplete.run(&c);
    defer t.deinit();
    try std.testing.expectEqual(export_report.Status.exact, t.row(deep).?.status);
    try std.testing.expectEqual(@as(usize, 71), t.cx.blocks.items.len);
    var sat: usize = 0;
    for (t.cx.rows.items) |r| sat += @intFromBool(r.saturated);
    try std.testing.expectEqual(@as(usize, 1), sat);
    try std.testing.expect(t.diags(.saturated) >= 1);
    try std.testing.expect(TestComplete.count(t.rep.written(), "\"placements\":null") == 0);
}

test "complete export: rows reached only from a hidden design layer are hidden, and one INSERT on a visible layer shows the block" {
    var c = TestCensus.init();
    defer c.deinit();
    const lay = try c.layer(1, 1);
    std.mem.writeInt(i16, c.s.buf.items[lay + layer_hidden_at ..][0..2], -1, .little);
    const on_hidden = try c.container(40, 2);
    try c.s.end();
    _ = try testCompleteInst(&c, 10, test_identity, .{ 0, 0, 0 });
    _ = try testCompleteInst(&c, 11, test_identity, .{ 0, 0, 0 });
    try c.s.end();
    _ = try c.layer(1, 4);
    _ = try testCompleteInst(&c, 11, test_identity, .{ 0, 0, 0 });
    try c.s.end();
    // Definition 10 holds definition 12. Only the hidden layer places 10.
    _ = try c.container(16, 10);
    const in_10 = try c.container(40, 3);
    try c.s.end();
    _ = try testCompleteInst(&c, 12, test_identity, .{ 0, 0, 0 });
    try c.s.end();
    _ = try c.container(16, 11);
    const in_11 = try c.container(40, 5);
    try c.s.end();
    try c.s.end();
    _ = try c.container(16, 12);
    const in_12 = try c.container(40, 6);
    try c.s.end();
    try c.s.end();
    const def13 = try c.container(16, 13);
    const unplaced = try c.container(40, 7);
    try c.s.end();
    try c.s.end();
    try c.finish(16, &.{});
    const t = try TestComplete.run(&c);
    defer t.deinit();
    try std.testing.expect(t.row(on_hidden).?.hidden);
    try std.testing.expect(t.row(in_10).?.hidden);
    try std.testing.expect(t.row(in_12).?.hidden);
    try std.testing.expect(!t.row(in_11).?.hidden);
    try std.testing.expect(!t.row(unplaced).?.hidden);
    const rep = t.rep.written();
    try std.testing.expectEqual(@as(usize, 3), TestComplete.count(rep, "\"hidden\":true,\"hidden_source\":\"layer\""));
    // The omitted row of `in_11` and the unreached row of `unplaced` are visible.
    try std.testing.expectEqual(@as(usize, 2), TestComplete.count(rep, "\"hidden\":false,\"hidden_source\":null"));
    const why = try std.fmt.allocPrint(std.testing.allocator, "\"status\":\"unreached\",\"reason\":null,\"detail\":\"definition {d}: unplaced_definition\"", .{def13});
    defer std.testing.allocator.free(why);
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(rep, why));
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(rep, "\"code\":\"view_visibility_undecoded\""));
}

/// True for a locus with a nonzero u64 at +16 and ref number 0 at +0x1a. Vectorworks writes
/// no POINT for it: the layer loci of curtain_wall and roof.two_edges, 3 of the 5 in door.free,
/// and the 583 in one document's lighting plug-ins. The layer loci of planar.locus.asym and
/// document.origin.offset hold ref 9 and keep their POINT. option.linetype.complex holds ref 0
/// and its reference writes the POINT in block *U1.
pub fn objectLocus(stream: []const u8, e: Edge) bool {
    if (e.td != 17 or e.size < 0x1c) return false;
    return std.mem.readInt(u64, stream[e.off + 16 ..][0..8], .little) != 0 and std.mem.readInt(u16, stream[e.off + 0x1a ..][0..2], .little) == 0;
}

test "complete export: each model and block entity carries VWX_SOURCE with its node offset, type, census index, part and scope" {
    const a = std.testing.allocator;
    var c = TestCensus.init();
    defer c.deinit();
    const lay = try c.layer(1, 1);
    const quad = try c.mesh40(2, &test_mesh_quad, &test_mesh_quad_faces);
    try c.s.end();
    const inst = try testCompleteInst(&c, 10, test_identity, .{ 0, 500, 0 });
    try c.s.end();
    const hl = try c.layer(1, 7);
    std.mem.writeInt(i16, c.s.buf.items[hl + layer_hidden_at ..][0..2], -1, .little);
    const pent = try c.mesh40(8, &test_mesh_pent, &test_mesh_pent_faces);
    try c.s.end();
    try c.s.end();
    const def = try c.container(16, 10);
    const inner = try c.mesh40(4, &test_mesh_quad, &test_mesh_quad_faces);
    try c.s.end();
    try c.s.end();
    try c.finish(16, &.{});
    const t = try TestComplete.run(&c);
    defer t.deinit();
    const ent = t.ent.written();
    const blk = t.blks.written();
    const Want = struct { []const u8, usize, u8, usize };
    for ([_]Want{
        .{ ent, quad, 40, lay },
        .{ ent, inst, 15, lay },
        .{ ent, pent, 40, hl },
        .{ blk, inner, 40, def },
    }) |x| {
        const want = try std.fmt.allocPrint(a, "1001\nVWX_SOURCE\n1071\n{d}\n1070\n{d}\n1071\n{d}\n1071\n0\n1071\n{d}\n", .{ x[1], x[2], t.cx.tree.by_off.get(x[1]).?, x[3] });
        defer a.free(want);
        try std.testing.expectEqual(@as(usize, 1), TestComplete.count(x[0], want));
    }
    try std.testing.expectEqual(@as(usize, 3), TestComplete.count(ent, "\n1001\nVWX_SOURCE\n"));
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(blk, "\n1001\nVWX_SOURCE\n"));
    // The MESH of the hidden layer.
    try std.testing.expectEqual(@as(usize, 0), TestComplete.count(ent, "\n60\n1\n"));
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(ent, "\n100\nAcDbEntity\n8\nL (hidden)\n"));
}

test "complete export: a parts row gives the entity count and scope of each source node that the walk emits in a scope" {
    const a = std.testing.allocator;
    var c = TestCensus.init();
    defer c.deinit();
    const lay = try c.layer(1, 1);
    const quad = try c.mesh40(2, &test_mesh_quad, &test_mesh_quad_faces);
    try c.s.end();
    const inst = try testCompleteInst(&c, 10, test_identity, .{ 0, 500, 0 });
    // The td5 makes the plug-in draw 2D and 3D. `Complete.emitTo` counts the td5 in
    // `alternate_2d` and writes no entity for it.
    const plug = try c.s.node(336, parametric_node);
    for (test_identity, 0..) |x, i| c.s.put(plug + 240 + 8 * i, x);
    const alt = try c.s.node(188, 5);
    const in_plug = try c.mesh40(5, &test_mesh_pent, &test_mesh_pent_faces);
    try c.s.end();
    try c.s.end();
    try c.s.end();
    const def = try c.container(16, 10);
    const inner = try c.mesh40(4, &test_mesh_quad, &test_mesh_quad_faces);
    try c.s.end();
    try c.s.end();
    try c.finish(16, &.{});
    const t = try TestComplete.run(&c);
    defer t.deinit();
    const rep = t.rep.written();
    const Want = struct { usize, u8, usize, []const u8 };
    for ([_]Want{
        .{ quad, 40, lay, "design_layer" },
        .{ inst, 15, lay, "design_layer" },
        .{ plug, parametric_node, lay, "design_layer" },
        .{ alt, 5, plug, "plugin" },
        .{ in_plug, 40, plug, "plugin" },
        .{ inner, 40, def, "definition" },
    }) |x| {
        const n: usize = if (x[0] == alt) 0 else 1;
        const want = try std.fmt.allocPrint(a, "{{\"schema\":\"vwx-export/1\",\"kind\":\"parts\",\"source_offset\":{d},\"node_type\":{d},\"emitted_part_count\":{d},\"emitted_scope\":{d},\"emitted_scope_kind\":\"{s}\"}}\n", .{ x[0], x[1], n, x[2], x[3] });
        defer a.free(want);
        try std.testing.expectEqual(@as(usize, 1), TestComplete.count(rep, want));
    }
    try std.testing.expectEqual(@as(usize, 6), TestComplete.count(rep, "\"kind\":\"parts\""));
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(rep, ",\"parts_rows\":6,"));
    // The parts rows sit between the diagnostics and the summary, in order of source offset.
    const first = std.mem.indexOf(u8, rep, "\"kind\":\"parts\"").?;
    try std.testing.expect(std.mem.lastIndexOf(u8, rep, "\"kind\":\"diagnostic\"").? < first);
    try std.testing.expect(std.mem.lastIndexOf(u8, rep, "\"kind\":\"parts\"").? < std.mem.indexOf(u8, rep, "\"kind\":\"summary\"").?);
    var last: usize = 0;
    var it = std.mem.splitScalar(u8, rep, '\n');
    while (it.next()) |l| {
        if (std.mem.indexOf(u8, l, "\"kind\":\"parts\"") == null) continue;
        const at = std.mem.indexOf(u8, l, "\"source_offset\":").? + "\"source_offset\":".len;
        const end = std.mem.indexOfScalarPos(u8, l, at, ',').?;
        const off = try std.fmt.parseInt(usize, l[at..end], 10);
        try std.testing.expect(off >= last);
        last = off;
    }
}

test "complete export: a run without a graphic node writes no parts row and summary parts_rows 0" {
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    try c.s.end();
    try c.finish(16, &.{});
    const t = try TestComplete.run(&c);
    defer t.deinit();
    const rep = t.rep.written();
    try std.testing.expectEqual(@as(usize, 0), TestComplete.count(rep, "\"kind\":\"parts\""));
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(rep, "\"entities\":0,"));
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(rep, "\"parts_rows\":0,"));
}

/// A nonplanar quad at known nonzero coordinates. Vertex 3 lies 5 mm above the other three.
pub const test_mesh_quad = [_][3]f64{ .{ 1200, -1200, -30 }, .{ 1300, -1200, -30 }, .{ 1300, -1100, -25 }, .{ 1200, -1100, -30 } };

pub const test_mesh_quad_faces = [_][]const u32{&.{ 1, 2, 3, 4 }};

/// The header, first vertex and face record of the polyface of `test_mesh_quad` at k = 1.
const test_mesh_quad_dxf = [_][]const u8{
    "\n100\nAcDbPolyFaceMesh\n66\n1\n10\n0.0\n20\n0.0\n30\n0.0\n70\n64\n71\n4\n72\n1\n",
    "\n10\n1200.000000\n20\n-1200.000000\n30\n-30.000000\n70\n192\n",
    "\n70\n128\n71\n1\n72\n2\n73\n3\n74\n4\n0\nSEQEND\n",
};

/// A nonplanar pentagon. `mesh.polyface` refuses it, and MESH keeps it as one face.
const test_mesh_pent = [_][3]f64{ .{ 10, 20, 5 }, .{ 40, 20, 5 }, .{ 50, 45, 9 }, .{ 25, 60, 5 }, .{ 0, 45, 5 } };

const test_mesh_pent_faces = [_][]const u32{&.{ 5, 4, 3, 2, 1 }};

/// The vertex extent (min x, min y, min z, max x, max y, max z) of each MESH in `text`, in order.
fn testMeshBoxes(a: Allocator, text: []const u8) ![][6]f64 {
    var out: std.ArrayList([6]f64) = .empty;
    errdefer out.deinit(a);
    var at: usize = 0;
    while (std.mem.indexOfPos(u8, text, at, "\nAcDbSubDMesh\n")) |i| {
        var lines = std.mem.splitScalar(u8, text[i + "\nAcDbSubDMesh\n".len ..], '\n');
        var b = [6]f64{ std.math.inf(f64), std.math.inf(f64), std.math.inf(f64), -std.math.inf(f64), -std.math.inf(f64), -std.math.inf(f64) };
        while (lines.next()) |code| {
            const v = lines.next() orelse break;
            if (std.mem.eql(u8, code, "93")) break;
            const axis: usize = if (std.mem.eql(u8, code, "10")) 0 else if (std.mem.eql(u8, code, "20")) 1 else if (std.mem.eql(u8, code, "30")) 2 else continue;
            const x = try std.fmt.parseFloat(f64, v);
            b[axis] = @min(b[axis], x);
            b[axis + 3] = @max(b[axis + 3], x);
        }
        try out.append(a, b);
        at = i + 1;
    }
    return out.toOwnedSlice(a);
}

/// The +156 cube of the td40 at `off` as (min x, min y, min z, max x, max y, max z).
fn testMeshCube(stream: []const u8, off: usize) [6]f64 {
    const c = [6]f64{ coord(stream, off + 156), coord(stream, off + 164), coord(stream, off + 172), coord(stream, off + 180), coord(stream, off + 188), coord(stream, off + 196) };
    return .{ c[3], c[4], c[5], c[0], c[1], c[2] };
}

test "complete export: a td40 quad mesh on a layer is a polyface POLYLINE, a nonplanar pentagon in a group block is one MESH, and both keep their source extent and z range" {
    const a = std.testing.allocator;
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    const quad = try c.mesh40(2, &test_mesh_quad, &test_mesh_quad_faces);
    try c.s.end();
    _ = try c.container(11, 3);
    const pent = try c.mesh40(4, &test_mesh_pent, &test_mesh_pent_faces);
    try c.s.end();
    try c.s.end();
    try c.s.end();
    try c.finish(16, &.{});
    const t = try TestComplete.run(&c);
    defer t.deinit();
    const ent = t.ent.written();
    const blks = t.blks.written();
    for ([_]usize{ quad, pent }) |o| {
        const r = t.row(o).?;
        try std.testing.expectEqual(export_report.Status.exact, r.status);
        try std.testing.expectEqualStrings("mesh", r.representation.?);
        try std.testing.expectEqual(@as(u64, 1), r.placements);
    }
    try std.testing.expectEqualStrings("L", t.row(quad).?.layer.?);
    try std.testing.expect(t.row(pent).?.block != null);
    try std.testing.expectEqual(@as(usize, 0), TestComplete.count(ent, "0\nMESH\n"));
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(ent, "0\nPOLYLINE\n"));
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(blks, "0\nMESH\n"));
    try std.testing.expectEqual(@as(usize, 2), TestComplete.count(ent, "\n100\nAcDbEntity\n8\nL\n6\nByLayer\n"));
    for (test_mesh_quad_dxf) |x| try std.testing.expectEqual(@as(usize, 1), TestComplete.count(ent, x));
    // The pentagon is one face of 5 indices in stored order.
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(blks, "\n93\n6\n90\n5\n90\n4\n90\n3\n90\n2\n90\n1\n90\n0\n94\n0\n"));
    const boxes = try testMeshBoxes(a, blks);
    defer a.free(boxes);
    try std.testing.expectEqual(@as(usize, 1), boxes.len);
    try std.testing.expectEqual(testMeshCube(c.s.buf.items, pent), boxes[0]);
    var bb = t.cx.bbox;
    var zr = t.cx.zr;
    try headerExtents(a, t.cx.blocks.items, t.ext.prims.items, t.cx.placements.items, t.cx.place_off.items, &bb, t.cx.ins_bbox, &zr);
    try std.testing.expectEqual([4]f64{ 0, -1200, 1300, 60 }, bb);
    try std.testing.expectEqual([2]f64{ -30, 9 }, zr);
    try std.testing.expectEqual(@as(usize, 2), t.cx.c.mesh_owners);
    try std.testing.expectEqual(@as(usize, 2), t.cx.c.mesh_faces);
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(t.rep.written(), "\"mesh_owners\":2,\"mesh_faces\":2,\"mesh_placements\":2,"));
}

test "complete export: a td40 mesh with pen 288 or 6373 takes its match_pen_colours row, in the default export as in match mode" {
    for ([_]TestComplete.Hidden{ .archive, .match }) |h| {
        var c = TestCensus.init();
        defer c.deinit();
        _ = try c.layer(1, 1);
        const top = try c.mesh40(2, &test_mesh_quad, &test_mesh_quad_faces);
        try c.s.end();
        const side = try c.mesh40(3, &test_mesh_quad, &test_mesh_quad_faces);
        try c.s.end();
        try c.s.end();
        try c.finish(16, &.{});
        std.mem.writeInt(u16, c.s.buf.items[top + 0x5a ..][0..2], 288, .little);
        std.mem.writeInt(u16, c.s.buf.items[side + 0x5a ..][0..2], 6373, .little);
        const t = try TestComplete.runWith(&c, &.{}, mesh_document_entries, h, false);
        defer t.deinit();
        const ent = t.ent.written();
        try std.testing.expectEqual(@as(usize, 2), TestComplete.count(ent, "0\nPOLYLINE\n"));
        try std.testing.expectEqual(@as(usize, 1), TestComplete.count(ent, "\n62\n31\n420\n14732189\n"));
        try std.testing.expectEqual(@as(usize, 1), TestComplete.count(ent, "\n62\n8\n420\n7959393\n"));
        try std.testing.expectEqual(@as(usize, 0), TestComplete.count(ent, "\n62\n256\n100\nAcDbPolyFaceMesh\n"));
    }
}

test "complete export: a line's pen colour from the document's colour table is written in the default export as in match mode" {
    // option.pen_fill_colour: Vectorworks writes each outline with its pen's true colour. Before,
    // the default export wrote only the pens of a 6-row table and ByLayer for the rest.
    for ([_]TestComplete.Hidden{ .archive, .match }) |h| {
        var c = TestCensus.init();
        defer c.deinit();
        _ = try c.layer(1, 1);
        // A colour table (td76 TDMD/NDCD) whose index 0x105 is cyan: C 1, M 0, Y 0, K 0.
        const cap = 0x110;
        const sec_len = 6 + 4 * cap;
        const ct = try c.s.node(96 + 6 * 5 + 4 * sec_len, 76);
        const b = c.s.buf.items[ct..];
        @memcpy(b[80..84], "TDMD");
        @memcpy(b[86..90], "NDCD");
        for (0..4) |k| {
            std.mem.writeInt(u16, b[96 + 6 * k ..][0..2], @intCast(k + 2), .little);
            std.mem.writeInt(u32, b[98 + 6 * k ..][0..4], @intCast(6 * 5 + k * sec_len), .little);
            std.mem.writeInt(u32, b[96 + 30 + k * sec_len + 2 ..][0..4], cap, .little);
        }
        std.mem.writeInt(u32, b[96 + 30 + 6 + 4 * 0x105 ..][0..4], 0x3f800000, .little);
        const line = try testCompleteLine(&c, 0, 0, 10, 0);
        std.mem.writeInt(u16, c.s.buf.items[line + 0x5a ..][0..2], 0x105, .little);
        try c.s.end();
        try c.finish(16, &.{});
        const t = try TestComplete.runWith(&c, &.{}, mesh_document_entries, h, false);
        defer t.deinit();
        try std.testing.expectEqual(@as(usize, 1), TestComplete.count(t.ent.written(), "\n62\n4\n420\n65535\n"));
    }
}

test "complete export: in match mode a plug-in group with the same td40 meshes as an earlier sibling group writes nothing" {
    for ([_]TestComplete.Hidden{ .archive, .match }) |h| {
        var c = TestCensus.init();
        defer c.deinit();
        _ = try c.layer(1, 1);
        const plug = try c.s.node(336, parametric_node);
        for (test_identity, 0..) |x, i| c.s.put(plug + 240 + 8 * i, x);
        _ = try c.container(11, 3);
        _ = try c.mesh40(4, &test_mesh_quad, &test_mesh_quad_faces);
        try c.s.end();
        try c.s.end();
        _ = try c.container(11, 5);
        const copy = try c.mesh40(6, &test_mesh_quad, &test_mesh_quad_faces);
        try c.s.end();
        try c.s.end();
        _ = try c.container(11, 7);
        _ = try c.mesh40(8, &test_mesh_pent, &test_mesh_pent_faces);
        try c.s.end();
        try c.s.end();
        try c.s.end();
        try c.s.end();
        try c.finish(16, &.{});
        const t = try TestComplete.runWith(&c, &.{}, mesh_document_entries, h, false);
        defer t.deinit();
        const all = try std.mem.concat(std.testing.allocator, u8, &.{ t.ent.written(), t.blks.written() });
        defer std.testing.allocator.free(all);
        try std.testing.expectEqual(@as(usize, if (h == .match) 1 else 2), TestComplete.count(all, "0\nPOLYLINE\n"));
        try std.testing.expectEqual(@as(usize, 1), TestComplete.count(all, "0\nMESH\n"));
        const at: u32 = @intCast(std.mem.indexOfScalar(usize, t.cx.tree.off, copy).?);
        try std.testing.expectEqual(h == .match, t.cx.skipped.get(at) == .alternate_2d);
    }
}

test "complete export: the spline writer writes a closed td85 as the XT of its td95 placed by the td95 frame, and a bad frame keeps the cached solid" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    // A sphere cap with no pole loop in the td95's local coordinates, as on knob solids in the corpus.
    const id = testRot(2, 0);
    const r = 10.0;
    const rho = @sqrt(r * r - 9);
    const c0 = [3]f64{ 0, 0, -3 };
    const U = TestBody.Use;
    const body = TestBody{ .v = &.{}, .e = try a.dupe(TestBody.BodyEdge, &.{
        .{ .curve = .{ .circle = .{ .c = c0, .n = .{ 0, 0, 1 }, .x = .{ 1, 0, 0 }, .r = rho } }, .pts = try testArc(a, id, .{ 0, 0, 0 }, rho, -3, 0, 2 * std.math.pi, 16) },
    }), .f = try a.dupe(TestBody.Face, &.{
        .{ .s = .{ .plane = .{ .p = c0, .n = .{ 0, 0, 1 }, .x = .{ 1, 0, 0 } } }, .sense = '-', .loops = try a.dupe([]const U, &.{try a.dupe(U, &.{.{ .e = 0, .fwd = false }})}) },
        .{ .s = .{ .sphere = .{ .p = .{ 0, 0, 0 }, .axis = .{ 0, 0, 1 }, .r = r, .x = .{ 1, 0, 0 } } }, .loops = try a.dupe([]const U, &.{try a.dupe(U, &.{.{ .e = 0, .fwd = true }})}) },
    }) };
    var p0 = std.ArrayList(u8).empty;
    for (body.e[0].pts) |q| for (q) |x| try p0.appendSlice(a, &std.mem.toBytes(x));
    var r13 = std.ArrayList(u8).empty;
    try r13.appendSlice(a, &std.mem.toBytes(@as(u16, @intCast(body.e[0].pts.len))));
    try r13.appendSlice(a, &std.mem.toBytes(@as(u32, 0)));
    var xt = std.ArrayList(u8).empty;
    defer xt.deinit(std.testing.allocator);
    try testCurvedXt(&xt, body);
    const m = testRot(0, 0.7);
    const o = [3]f64{ 100, 200, 300 };
    for ([_]bool{ true, false }) |good| {
        var c = TestCensus.init();
        defer c.deinit();
        c.k = 2.5;
        _ = try c.layer(1, 1);
        const t95 = try c.s.node(unsup_nodes.solid_size, unsup_nodes.solid_type);
        var lo = [3]f64{ std.math.inf(f64), std.math.inf(f64), std.math.inf(f64) };
        var hi = scale3(lo, -1);
        for (body.e[0].pts) |q| for (testPlace(m, o, q), 0..) |x, i| {
            lo[i] = @min(lo[i], x);
            hi[i] = @max(hi[i], x);
        };
        for (0..3) |i| {
            const row = testPlace(m, .{ 0, 0, 0 }, .{ @floatFromInt(@intFromBool(i == 0)), @floatFromInt(@intFromBool(i == 1)), @floatFromInt(@intFromBool(i == 2)) });
            for (0..3) |j| c.s.put(t95 + unsup_nodes.solid_rot_at + 24 * i + 8 * j, if (good) row[j] else 2 * row[j]);
            c.s.put(t95 + unsup_nodes.solid_origin_at + 8 * i, o[i]);
            c.s.put(t95 + unsup_nodes.solid_max_at + 8 * i, hi[i]);
            c.s.put(t95 + unsup_nodes.solid_min_at + 8 * i, lo[i]);
        }
        const ro = try testCsgNode(&c.s.buf, &.{ .{ 0, p0.items }, .{ 13, r13.items }, .{ 19, xt.items } });
        std.mem.writeInt(u64, c.s.buf.items[ro + unsup_nodes.owner_at ..][0..8], t95, .little);
        const pts = [_][3]f64{ .{ 0, 0, 0 }, .{ 10, 0, 0 }, .{ 10, 10, 0 }, .{ 0, 10, 0 }, .{ 5, 5, 8 } };
        const ix = [_]u32{ 1, 4, 3, 2, 1, 2, 5, 2, 3, 5, 3, 4, 5, 4, 1, 5 };
        const faces = [_][2]u32{ .{ 4, 0 }, .{ 3, 4 }, .{ 3, 7 }, .{ 3, 10 }, .{ 3, 13 } };
        const off = try c.s.node(156 + 24 * pts.len + 4 * ix.len + 8 * faces.len + 16 * 8, boundary_rep_node);
        const b = c.s.buf.items;
        for ([_]u32{ pts.len, ix.len, faces.len, 8 }, 0..) |n, i| std.mem.writeInt(u32, b[off + 140 + 4 * i ..][0..4], n, .little);
        for (pts, 0..) |p, i| for (p, 0..) |x, j| c.s.put(off + 156 + 24 * i + 8 * j, x);
        const ix_at = off + 156 + 24 * pts.len;
        for (ix, 0..) |x, i| std.mem.writeInt(u32, b[ix_at + 4 * i ..][0..4], x, .little);
        for (faces, 0..) |f, i| for (f, 0..) |x, j| std.mem.writeInt(u32, b[ix_at + 4 * ix.len + 8 * i + 4 * j ..][0..4], x, .little);
        try c.s.end();
        try c.finish(16, &.{});
        const t = try TestComplete.runWith(&c, &.{}, mesh_document_entries, .archive, true);
        defer t.deinit();
        const rw = t.row(off).?;
        try std.testing.expectEqual(@as(usize, 1), TestComplete.count(t.ent.written(), "\n3DSOLID\n"));
        try std.testing.expectEqual([2]usize{ @intFromBool(good), @intFromBool(!good) }, t.cx.spline_count.td85);
        if (good) {
            try std.testing.expectEqual(export_report.Status.exact, rw.status);
            try std.testing.expectEqualStrings("spline_solid", rw.representation.?);
            try std.testing.expectEqualStrings("td85 spline_solid faces=2 spline_faces=1 edges=2 spline_edges=2 vertices=2", rw.detail.?);
            // The SAB points are relative to the translation of its transform record.
            const sab = t.dctx.sab.items;
            const tr = "1 0 0 0 1 0 0 0 1 ";
            var it = std.mem.tokenizeScalar(u8, sab[std.mem.indexOf(u8, sab, tr).? + tr.len ..], ' ');
            var center: [3]f64 = undefined;
            for (&center) |*x| x.* = try std.fmt.parseFloat(f64, it.next().?);
            var got: [2][3]f64 = undefined;
            var n: usize = 0;
            var at: usize = 0;
            while (std.mem.indexOfPos(u8, sab, at, "point")) |i| : (n += 1) {
                at = std.mem.indexOfScalarPos(u8, sab, i, 0x13).? + 1;
                for (&got[n], 0..) |*x, j| x.* = @as(f64, @bitCast(std.mem.readInt(u64, sab[at + 8 * j ..][0..8], .little))) + center[j];
            }
            try std.testing.expectEqual(@as(usize, 2), n);
            // The ring starts on the sphere's line at angle 0, and the cap ends at the pole above the ring.
            for (got, [2][3]f64{ .{ rho, 0, -3 }, .{ 0, 0, r } }) |q, want| for (q, testPlace(m, o, want)) |x, y| try std.testing.expectApproxEqAbs(c.k * y, x, 1e-9);
        } else {
            try std.testing.expectEqual(export_report.Status.fallback, rw.status);
            try std.testing.expectEqualStrings("solid", rw.representation.?);
            try std.testing.expectEqualStrings("td85 cached_mesh points=5 faces=5 triangles=6; spline_solid declined: td95_solid_rotation", rw.detail.?);
        }
    }
}

test "complete export: in match mode a group in a plug-in and a group inside it are Group blocks, each placed in its parent block" {
    var blocks: [2]usize = undefined;
    for ([_]TestComplete.Hidden{ .archive, .match }, 0..) |h, k| {
        var c = TestCensus.init();
        defer c.deinit();
        _ = try c.layer(1, 1);
        const plug = try c.s.node(336, parametric_node);
        for (test_identity, 0..) |x, i| c.s.put(plug + 240 + 8 * i, x);
        _ = try c.container(11, 3);
        _ = try c.mesh40(4, &test_mesh_quad, &test_mesh_quad_faces);
        try c.s.end();
        _ = try c.container(11, 5);
        _ = try c.mesh40(6, &test_mesh_pent, &test_mesh_pent_faces);
        try c.s.end();
        try c.s.end();
        try c.s.end();
        try c.s.end();
        try c.s.end();
        try c.finish(16, &.{});
        const t = try TestComplete.runWith(&c, &.{}, mesh_document_entries, h, false);
        defer t.deinit();
        const all = try std.mem.concat(std.testing.allocator, u8, &.{ t.ent.written(), t.blks.written() });
        defer std.testing.allocator.free(all);
        try std.testing.expectEqual(@as(usize, 2), TestComplete.count(all, "0\nPOLYLINE\n") + TestComplete.count(all, "0\nMESH\n"));
        blocks[k] = TestComplete.count(all, "0\nBLOCK\n");
        if (h == .match) {
            try std.testing.expectEqual(blocks[0] + 2, blocks[1]);
            const named = try nameGroups(std.testing.allocator, &c.tree, "", t.cx.blocks.items, all);
            defer std.testing.allocator.free(named);
            try std.testing.expect(std.mem.indexOfScalar(u8, named, 0xff) == null);
            try std.testing.expect(std.mem.indexOf(u8, named, "\n2\nGroup\n") != null);
            try std.testing.expect(std.mem.indexOf(u8, named, "\n2\nGroup-1\n") != null);
        }
    }
}

test "complete export: in match mode a group in a plug-in that holds a symbol with a 2D and a 3D view is a Group block" {
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    const plug = try c.s.node(336, parametric_node);
    for (test_identity, 0..) |x, i| c.s.put(plug + 240 + 8 * i, x);
    const grp = try c.container(11, 3);
    _ = try testCompleteInst(&c, 11, test_identity, .{ 200, 0, 0 });
    try c.s.end();
    try c.s.end();
    try c.s.end();
    _ = try c.container(16, 11);
    _ = try c.box();
    _ = try testCompleteLine(&c, 0, 0, 10, 0);
    try c.s.end();
    try c.finish(16, &.{});
    const t = try TestComplete.runWith(&c, &.{}, mesh_document_entries, .match, false);
    defer t.deinit();
    try std.testing.expect(t.cx.groupContent(c.tree.by_off.get(grp).?, true));
    try std.testing.expect(!t.cx.groupContent(c.tree.by_off.get(grp).?, false));
    const all = try std.mem.concat(std.testing.allocator, u8, &.{ t.ent.written(), t.blks.written() });
    defer std.testing.allocator.free(all);
    const named = try nameGroups(std.testing.allocator, &c.tree, "", t.cx.blocks.items, all);
    defer std.testing.allocator.free(named);
    try std.testing.expect(std.mem.indexOfScalar(u8, named, 0xff) == null);
    try std.testing.expect(std.mem.indexOf(u8, named, "\n2\nGroup\n") != null);
}

test "complete export: in match mode a td40 in a plug-in group hidden at medium detail is left out" {
    for ([_]TestComplete.Hidden{ .archive, .match }) |h| {
        var c = TestCensus.init();
        defer c.deinit();
        _ = try c.layer(1, 1);
        const plug = try c.s.node(336, parametric_node);
        for (test_identity, 0..) |x, i| c.s.put(plug + 240 + 8 * i, x);
        _ = try c.container(11, 2);
        const slab = try c.mesh40(3, &test_mesh_pent, &test_mesh_pent_faces);
        c.s.buf.items[slab + 0x63] = 6;
        try c.s.end();
        _ = try c.container(11, 4);
        const frame = try c.mesh40(5, &test_mesh_quad, &test_mesh_quad_faces);
        c.s.buf.items[frame + 0x63] = 1;
        try c.s.end();
        try c.s.end();
        try c.s.end();
        try c.s.end();
        try c.s.end();
        try c.finish(16, &.{});
        const t = try TestComplete.runWith(&c, &.{}, mesh_document_entries, h, false);
        defer t.deinit();
        const all = try std.mem.concat(std.testing.allocator, u8, &.{ t.ent.written(), t.blks.written() });
        defer std.testing.allocator.free(all);
        const n: usize = if (h == .match) 0 else 1;
        try std.testing.expectEqual(@as(usize, 1), TestComplete.count(all, "0\nPOLYLINE\n"));
        try std.testing.expectEqual(n, TestComplete.count(all, "0\nMESH\n"));
        const at: u32 = @intCast(std.mem.indexOfScalar(usize, t.cx.tree.off, slab).?);
        try std.testing.expectEqual(h == .match, t.cx.skipped.get(at) == .alternate_2d);
    }
}

test "complete export: a td21 with a hidden side is written as one open piece per run of drawn sides" {
    for ([_]bool{ true, false }) |match| for ([_]bool{ true, false }) |hidden| {
        var c = TestCensus.init();
        defer c.deinit();
        _ = try c.layer(1, 1);
        const off = try testFilledPolygon(&c.s, 21, .{ 0, 0, 40, 30 }, 0, 0, 0);
        if (hidden) c.s.buf.items[off + 144 + 36 + 16] = 0;
        try c.finish(16, &.{});
        const t = try TestComplete.runPlan(&c, &.{}, mesh_document_entries, if (match) .match else .archive, false, null, true);
        defer t.deinit();
        const ent = t.ent.written();
        try std.testing.expectEqual(@intFromBool(hidden), TestComplete.count(ent, "0\nLINE\n"));
        try std.testing.expectEqual(@as(usize, 1), TestComplete.count(ent, "0\nLWPOLYLINE\n"));
        if (hidden) {
            try std.testing.expect(std.mem.indexOf(u8, ent, "10\n0.000000\n20\n0.000000\n30\n0.0\n11\n40.000000\n21\n0.000000\n") != null);
            try std.testing.expect(std.mem.indexOf(u8, ent, "90\n3\n70\n128\n43\n0.0\n10\n40.000000\n20\n30.000000\n10\n0.000000\n20\n30.000000\n10\n0.000000\n20\n0.000000\n") != null);
        } else try std.testing.expect(std.mem.indexOf(u8, ent, "90\n4\n70\n129\n") != null);
    };
}

test "complete export: a td40 planar pentagon is split into 3 polyface triangles with invisible diagonals" {
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    const pts = [_][3]f64{ .{ 0, 0, 0 }, .{ 10, 0, 0 }, .{ 12, 8, 0 }, .{ 5, 14, 0 }, .{ -2, 8, 0 } };
    _ = try c.mesh40(2, &pts, &.{ &.{ 1, 2, 3, 4 }, &.{ 1, 2, 3, 4, 5 } });
    try c.s.end();
    try c.s.end();
    try c.finish(16, &.{});
    const t = try TestComplete.run(&c);
    defer t.deinit();
    const ent = t.ent.written();
    try std.testing.expectEqual(@as(usize, 0), TestComplete.count(ent, "0\nMESH\n"));
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(ent, "\n70\n64\n71\n5\n72\n4\n"));
    try std.testing.expectEqual(@as(usize, 5), TestComplete.count(ent, "\n70\n192\n"));
    try std.testing.expectEqual(@as(usize, 4), TestComplete.count(ent, "\n70\n128\n"));
    // Each of the 2 diagonals is an edge of 2 triangles, negative at its start in each.
    var negative: usize = 0;
    for ([_][]const u8{ "\n71\n-", "\n72\n-", "\n73\n-", "\n74\n-" }) |x| negative += TestComplete.count(ent, x);
    try std.testing.expectEqual(@as(usize, 4), negative);
    try std.testing.expectEqual(@as(usize, 2), t.cx.c.mesh_faces);
}

test "complete export: a td40 mesh in a definition is written once in its block, and the INSERTs keep negative and nonuniform scales" {
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    _ = try testCompleteInst(&c, 10, .{ -1, 0, 0, 0, 2, 0, 0, 0, 3 }, .{ 100, 0, 0 });
    _ = try testCompleteInst(&c, 10, test_identity, .{ 0, 500, 0 });
    try c.s.end();
    _ = try c.container(16, 10);
    const quad = try c.mesh40(2, &test_mesh_quad, &test_mesh_quad_faces);
    try c.s.end();
    try c.s.end();
    try c.finish(16, &.{});
    const t = try TestComplete.run(&c);
    defer t.deinit();
    const r = t.row(quad).?;
    try std.testing.expectEqual(export_report.Status.exact, r.status);
    try std.testing.expectEqual(@as(u64, 2), r.placements);
    try std.testing.expectEqual(@as(?usize, 0), r.block);
    try std.testing.expectEqual(@as(usize, 0), TestComplete.count(t.ent.written(), "0\nMESH\n"));
    try std.testing.expectEqual(@as(usize, 2), TestComplete.count(t.ent.written(), "0\nINSERT\n"));
    // The block holds the stored vertices. The INSERT applies the instance transform once.
    for (test_mesh_quad_dxf) |x| try std.testing.expectEqual(@as(usize, 1), TestComplete.count(t.blks.written(), x));
    try std.testing.expectEqual([6]f64{ 1200, -1200, -30, 1300, -1100, -25 }, t.cx.blocks.items[0].box3);
    try std.testing.expectEqual(testMeshCube(c.s.buf.items, quad), t.cx.blocks.items[0].box3);
    var mirrored: usize = 0;
    for (t.cx.placements.items) |p| {
        if (p.m[0] == -1 and p.m[4] == 2 and p.m[8] == 3 and std.mem.eql(f64, &p.t, &.{ 100, 0, 0 })) mirrored += 1;
    }
    try std.testing.expectEqual(@as(usize, 1), mirrored);
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(t.rep.written(), "\"mesh_owners\":1,\"mesh_faces\":1,\"mesh_placements\":2,"));
}

test "complete export: a td40 mesh off its cube, in a plane frame, with a bad face or over the budget is omitted with its cause, and a hidden class goes on the off layer" {
    var c = TestCensus.init();
    defer c.deinit();
    const co = try c.s.node(class_visibility.record_size, class_visibility.node_type);
    std.mem.writeInt(i16, c.s.buf.items[co + class_visibility.visibility_at ..][0..2], -1, .little);
    _ = try c.layer(1, 1);
    const off_cube = try c.mesh40(2, &test_mesh_quad, &test_mesh_quad_faces);
    try c.s.end();
    c.s.put(off_cube + mesh.cube_at, 1400);
    const framed = try c.mesh40(3, &test_mesh_quad, &test_mesh_quad_faces);
    try c.s.end();
    c.s.buf.items[framed + 53] = 0x80;
    const bad_face = try c.mesh40(4, &test_mesh_quad, &.{&.{ 1, 2, 5 }});
    try c.s.end();
    const hidden = try c.mesh40(5, &test_mesh_pent, &test_mesh_pent_faces);
    try c.s.end();
    std.mem.writeInt(u16, c.s.buf.items[hidden + 0x20 ..][0..2], 50, .little);
    const over = try c.mesh40(6, &test_mesh_quad, &test_mesh_quad_faces);
    try c.s.end();
    var wide_face: [4097]u32 = undefined;
    for (&wide_face, 0..) |*ix, q| ix.* = @intCast(q % 4 + 1);
    const wide = try c.mesh40(7, &test_mesh_quad, &.{&wide_face});
    try c.s.end();
    try c.s.end();
    try c.finish(16, &.{});
    // The pentagon takes 5 vertices and 5 indices. The quad needs 8 and finds 1.
    const t = try TestComplete.runWith(&c, &.{.{ 50, co, "C" }}, 11, .archive, false);
    defer t.deinit();
    const Want = struct { usize, export_report.Reason, []const u8 };
    for ([_]Want{
        .{ off_cube, .missing_placement, "td40 cube_mismatch" },
        .{ framed, .missing_placement, "td40 plane_frame" },
        .{ bad_face, .missing_topology, "td40 index_range" },
        .{ over, .resource_limit, "td40 document_budget: the mesh holds 8 vertices and indices, and 1 of the 8388608 in mesh_document_entries are left" },
        .{ wide, .resource_limit, "td40 face_vertex_limit: mesh.Limits holds 4194304 vertices, 4194304 faces, 4096 indices per face and 16777216 indices" },
    }) |x| {
        const r = t.row(x[0]).?;
        try std.testing.expectEqual(export_report.Status.omitted, r.status);
        try std.testing.expectEqual(x[1], r.reason.?);
        try std.testing.expectEqualStrings(x[2], r.detail.?);
    }
    try std.testing.expectEqual(@as(usize, 2), t.diags(.mesh_budget));
    try std.testing.expectEqual(@as(usize, 2), TestComplete.count(t.rep.written(), "\"code\":\"mesh_budget\",\"source_offset\""));
    const r = t.row(hidden).?;
    try std.testing.expectEqual(export_report.Status.exact, r.status);
    try std.testing.expect(r.hidden);
    try std.testing.expectEqual(@as(?export_report.HiddenSource, .class), r.hidden_source);
    const ent = t.ent.written();
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(ent, "0\nMESH\n"));
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(ent, "\n100\nAcDbEntity\n8\nL (hidden)\n"));
    try std.testing.expectEqual(@as(usize, 1), t.cx.c.mesh_owners);
}

/// A td2 line from (x0, y0) to (x1, y1) in mm with its own line style 2. The node holds
/// each point as (y, x).
pub fn testCompleteLine(c: *TestCensus, x0: f64, y0: f64, x1: f64, y1: f64) !usize {
    const off = try c.s.node(140, 2);
    std.mem.writeInt(i32, c.s.buf.items[off + 0x50 ..][0..4], 2, .little);
    for ([_]f64{ y0, x0, y1, x1 }, 0..) |v, i| c.s.put(off + 104 + 8 * i, v);
    return off;
}

/// Set the class ref at +0x20 of the node at `off`.
pub fn testCompleteClass(c: *TestCensus, off: usize, r: u16) usize {
    std.mem.writeInt(u16, c.s.buf.items[off + 0x20 ..][0..2], r, .little);
    return off;
}

/// The `detail` of the only diagnostic with `code` at `off`.
pub fn testCompleteDiag(t: *const TestComplete, code: export_report.Code, off: usize) !export_report.Diag {
    var found: ?export_report.Diag = null;
    for (t.cx.diags.items) |d| {
        if (d.code != code or d.off != off) continue;
        try std.testing.expect(found == null);
        found = d;
    }
    return found orelse error.TestUnexpectedResult;
}

test "complete export: a placed definition or plug-in whose 3D body is in a wall, roof or slab writes one INSERT" {
    inline for (.{ 68, 71, 83 }) |holder| {
        var c = TestCensus.init();
        defer c.deinit();
        _ = try c.layer(1, 1);
        _ = try testCompleteInst(&c, 10, test_identity, .{ 100, 0, 0 });
        const pi = try c.s.node(336, parametric_node);
        for (test_identity, 0..) |x, i| c.s.put(pi + 240 + 8 * i, x);
        _ = try c.container(holder, 3);
        const in_plugin = try c.box();
        try c.s.end();
        try c.s.end();
        try c.s.end();
        _ = try c.container(16, 10);
        _ = try c.container(holder, 2);
        const body = try c.box();
        try c.s.end();
        try c.s.end();
        try c.finish(16, &.{});
        const t = try TestComplete.run(&c);
        defer t.deinit();
        try std.testing.expectEqual(@as(usize, 2), t.cx.c.inserts);
        try std.testing.expectEqual(@as(usize, 2), TestComplete.count(t.ent.written(), "0\nINSERT\n"));
        try std.testing.expectEqual(@as(usize, 0), t.cx.c.empty_targets);
        try std.testing.expectEqual(@as(usize, 0), t.diags(.empty_target));
        for ([_]usize{ body, in_plugin }) |o| {
            try std.testing.expectEqual(export_report.Status.exact, t.row(o).?.status);
            try std.testing.expectEqual(@as(u64, 1), t.row(o).?.placements);
        }
    }
}

test "complete export: a td63 whose descendants write nothing gets an omitted graphic row, and a group of records gets none" {
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    const bare = try c.container(63, 2);
    try c.s.end();
    const records = try c.container(63, 3);
    _ = try c.s.node(min_node_size, 76);
    _ = try c.s.node(min_node_size, 76);
    try c.s.end();
    const lit = try c.container(63, 4);
    const light = try c.s.node(min_node_size, 81);
    try c.s.end();
    const drawn = try c.container(63, 5);
    _ = try c.container(11, 6);
    _ = try testCompleteLine(&c, 0, 0, 10, 0);
    try c.s.end();
    try c.s.end();
    const group = try c.container(11, 7);
    _ = try c.s.node(min_node_size, 76);
    try c.s.end();
    _ = try testCompleteInst(&c, 10, test_identity, .{ 0, 0, 0 });
    try c.s.end();
    _ = try c.container(16, 10);
    const in_def = try c.container(63, 8);
    try c.s.end();
    _ = try testCompleteLine(&c, 0, 0, 0, 10);
    try c.s.end();
    try c.finish(16, &.{});
    const t = try TestComplete.run(&c);
    defer t.deinit();
    const W = struct { usize, []const u8 };
    for ([_]W{
        .{ bare, "td63 dimension: no DIMENSION writer, descendants none" },
        .{ records, "td63 dimension: no DIMENSION writer, descendants td76:2" },
        .{ lit, "td63 dimension: no DIMENSION writer, descendants td81:1" },
        .{ in_def, "td63 dimension: no DIMENSION writer, descendants none" },
    }) |x| {
        const r = t.row(x[0]) orelse return error.TestUnexpectedResult;
        try std.testing.expectEqual(export_report.Kind.graphic, r.kind);
        try std.testing.expectEqual(export_report.Status.omitted, r.status);
        try std.testing.expectEqual(export_report.Reason.missing_dxf_mapping, r.reason.?);
        try std.testing.expectEqualStrings(x[1], r.detail.?);
    }
    try std.testing.expect(t.row(in_def).?.block != null);
    try std.testing.expectEqual(export_report.Kind.graphic, t.row(light).?.kind);
    try std.testing.expect(t.row(drawn) == null);
    try std.testing.expect(t.row(group) == null);
    try std.testing.expectEqual(@as(usize, 2), TestComplete.count(t.ent.written(), "0\nLINE\n") + TestComplete.count(t.blks.written(), "0\nLINE\n"));
    try std.testing.expectEqual(@as(usize, 0), t.diags(.unsupported_graphic));
}

test "complete export: an instance or plug-in whose target draws nothing writes an empty_target that names what the target holds" {
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    // Instance k places definition 10 + k.
    var insts: [8]usize = undefined;
    for (0..8) |k| insts[k] = try testCompleteInst(&c, @intCast(10 + k), test_identity, .{ 0, 0, 0 });
    const pi = try c.s.node(336, parametric_node);
    for (test_identity, 0..) |x, i| c.s.put(pi + 240 + 8 * i, x);
    const pi_light = try c.s.node(min_node_size, 81);
    try c.s.end();
    try c.s.end();
    const d10 = try c.container(16, 10);
    const dim = try c.container(63, 2);
    try c.s.end();
    try c.s.end();
    const d11 = try c.container(16, 11);
    const vp = try c.container(122, 3);
    try c.s.end();
    try c.s.end();
    const d12 = try c.container(16, 12);
    const locus3d = try c.s.node(min_node_size, 9);
    try c.s.end();
    const d13 = try c.container(16, 13);
    _ = try c.container(11, 4);
    _ = try c.s.node(min_node_size, 76);
    try c.s.end();
    try c.s.end();
    const d14 = try c.container(16, 14);
    const cg = try c.container(11, 5);
    c.s.buf.items[cg + 0x2f] = 2;
    _ = try testCompleteLine(&c, 0, 0, 10, 0);
    try c.s.end();
    try c.s.end();
    // Definitions 15 and 16 place definition 18, whose only graphic is a td63.
    const d15 = try c.container(16, 15);
    _ = try testCompleteInst(&c, 18, test_identity, .{ 0, 0, 0 });
    _ = try testCompleteInst(&c, 18, test_identity, .{ 5, 0, 0 });
    try c.s.end();
    const d16 = try c.container(16, 16);
    _ = try testCompleteInst(&c, 18, test_identity, .{ 0, 0, 0 });
    try c.s.end();
    _ = try c.container(16, 18);
    const nested_dim = try c.container(63, 6);
    try c.s.end();
    try c.s.end();
    // Definition 17 holds a light alone. Its instance is an INSERT, not an empty target.
    const d17 = try c.container(16, 17);
    const light = try c.s.node(min_node_size, 81);
    try c.s.end();
    try c.finish(24, &.{});
    const t = try TestComplete.run(&c);
    defer t.deinit();
    const a = std.testing.allocator;
    const Want = struct { usize, usize, u8, []const u8, ?export_report.Reason };
    const pi_td: u8 = parametric_node;
    for ([_]Want{
        .{ insts[0], d10, 16, "unsupported_graphic td63:1", .missing_dxf_mapping },
        .{ insts[1], d11, 16, "unsupported_graphic td122:1", .missing_dxf_mapping },
        .{ insts[2], d12, 16, "unsupported_graphic td9:1", .missing_dxf_mapping },
        .{ insts[3], d13, 16, "records_only", null },
        .{ insts[4], d14, 16, "alternate_only td2:1", null },
        .{ insts[5], d15, 16, "unsupported_graphic td63:1", .missing_dxf_mapping },
        .{ insts[6], d16, 16, "unsupported_graphic td63:1", .missing_dxf_mapping },
        .{ pi, pi, pi_td, "unsupported_graphic td81:1", .missing_dxf_mapping },
    }) |x| {
        const d = try testCompleteDiag(t, .empty_target, x[0]);
        const want = try std.fmt.allocPrint(a, "target {d} td{d}: {s}", .{ x[1], x[2], x[3] });
        defer a.free(want);
        try std.testing.expectEqualStrings(want, d.detail.?);
        try std.testing.expectEqual(x[4], d.reason);
    }
    try std.testing.expectEqual(@as(usize, 1), t.cx.c.inserts);
    try std.testing.expect(t.cx.has3d[t.cx.tree.by_off.get(d17).?]);
    try std.testing.expect(t.cx.lightOnly(t.cx.tree.by_off.get(d17).?));
    try std.testing.expect(!t.cx.lightOnly(t.cx.tree.by_off.get(d14).?));
    try std.testing.expect(!t.cx.lightOnly(t.cx.tree.by_off.get(d10).?));
    try std.testing.expectEqual(@as(usize, 8), t.diags(.empty_target));
    try std.testing.expectEqual(t.diags(.empty_target), t.cx.c.empty_targets);
    try std.testing.expectEqual(export_report.Status.omitted, t.row(light).?.status);
    // Each graphic node has one unsupported_graphic diagnostic, and the nested td63 is one
    // node under two targets.
    const G = struct { usize, ?export_report.Reason, []const u8 };
    for ([_]G{
        .{ dim, .missing_dxf_mapping, "td63: no DXF entity written" },
        .{ vp, .missing_dxf_mapping, "td122: no DXF entity written" },
        .{ pi_light, .missing_dxf_mapping, "td81 light: no LIGHT writer" },
        .{ nested_dim, .missing_dxf_mapping, "td63: no DXF entity written" },
    }) |x| {
        const d = try testCompleteDiag(t, .unsupported_graphic, x[0]);
        try std.testing.expectEqual(x[1], d.reason);
        try std.testing.expectEqualStrings(x[2], d.detail.?);
    }
    const l3 = try testCompleteDiag(t, .unsupported_graphic, locus3d);
    try std.testing.expectEqual(export_report.Reason.missing_decoder, l3.reason.?);
    try std.testing.expectEqual(@as(usize, 5), t.diags(.unsupported_graphic));
    const rep = t.rep.written();
    try std.testing.expectEqual(t.cx.c.empty_targets, TestComplete.count(rep, "\"code\":\"empty_target\""));
    try std.testing.expectEqual(@as(usize, 5), TestComplete.count(rep, "\"code\":\"unsupported_graphic\""));
}

test "complete export: each declined 2D leaf writes a declined_2d diagnostic with its cause" {
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    _ = try c.container(11, 2);
    const zero = try testCompleteLine(&c, 5, 5, 5, 5);
    // A line with line style 0.
    const no_pen = try testCompleteLine(&c, 0, 0, 10, 0);
    std.mem.writeInt(i32, c.s.buf.items[no_pen + 0x50 ..][0..4], 0, .little);
    const short_point = try c.s.node(100, 17);
    const nan_point = try c.s.node(120, 17);
    c.s.put(nan_point + 104, std.math.nan(f64));
    try c.s.end();
    // A wall with no 3D: its 2-vertex axis and a text outside a group.
    _ = try c.container(68, 3);
    const axis = try c.s.profile(&.{ .{ 0, 0, 0 }, .{ 100, 0, 0 } });
    const text = try c.s.node(min_node_size, 10);
    try c.s.end();
    try c.s.end();
    try c.finish(16, &.{});
    const t = try TestComplete.run(&c);
    defer t.deinit();
    // The group writes no entity, so it writes no block and no INSERT.
    try std.testing.expectEqual(@as(usize, 0), t.ent.written().len);
    try std.testing.expectEqual(@as(usize, 0), t.blks.written().len);
    const W = struct { usize, []const u8, ?export_report.Reason };
    for ([_]W{
        .{ zero, "zero_length", null },
        .{ no_pen, "unstroked", null },
        .{ short_point, "point_size", .missing_topology },
        .{ nan_point, "point_nonfinite", .missing_topology },
        .{ axis, "wall_axis", null },
        .{ text, "text_outside_group", null },
    }) |x| {
        const d = try testCompleteDiag(t, .declined_2d, x[0]);
        try std.testing.expectEqualStrings(x[1], d.detail.?);
        try std.testing.expectEqual(x[2], d.reason);
    }
    try std.testing.expectEqual(@as(usize, 6), t.diags(.declined_2d));
    try std.testing.expectEqual(@as(usize, 6), t.cx.c.declined_2d);
    try std.testing.expectEqual(@as(usize, 1), t.cx.c.declined_text);
    const rep = t.rep.written();
    try std.testing.expectEqual(@as(usize, 6), TestComplete.count(rep, "\"code\":\"declined_2d\""));
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(rep, "\"declined_2d\":6,\"declined_text\":1,"));
}

test "complete export: a 2D wall writes a WIPEOUT for its white component and declines its outline and its grey component with line style 0" {
    for ([_]TestComplete.Hidden{ .archive, .match }) |h| {
        var c = TestCensus.init();
        defer c.deinit();
        _ = try c.layer(1, 1);
        _ = try c.container(68, 2);
        const outline = try testFilledPolygon(&c.s, 5, .{ 0, 0, 100, 20 }, mask_fill, 0, 0);
        c.s.buf.items[outline + 0x63] = 6;
        const white = try testFilledPolygon(&c.s, 5, .{ 0, 0, 100, 10 }, mask_fill, 0, 0);
        const grey = try testFilledPolygon(&c.s, 5, .{ 0, 10, 100, 20 }, 0x0101, 0, 0);
        for ([_]usize{ outline, white, grey }) |off| std.mem.writeInt(i32, c.s.buf.items[off + 0x50 ..][0..4], 0, .little);
        for ([_]usize{ white, grey }) |off| c.s.buf.items[off + 0x63] = 1;
        try c.s.end();
        try c.finish(16, &.{});
        const t = try TestComplete.runWith(&c, &.{.{ 0, 0, "C" }}, mesh_document_entries, h, false);
        defer t.deinit();
        const ent = t.ent.written();
        try std.testing.expectEqual(@as(usize, 1), TestComplete.count(ent, "0\nWIPEOUT\n"));
        try std.testing.expectEqual(@as(usize, 0), TestComplete.count(ent, "0\nPOLYLINE\n"));
        for ([_]usize{ outline, grey }) |off| try std.testing.expectEqualStrings("wall_plan", (try testCompleteDiag(t, .declined_2d, off)).detail.?);
        try std.testing.expectEqual(@as(usize, 2), t.diags(.declined_2d));
    }
}

test "complete export: a 2D wall writes a SOLID of colour 255 for its white component with a fill pattern and declines its line with weight 0" {
    for ([_]TestComplete.Hidden{ .archive, .match }) |h| {
        var c = TestCensus.init();
        defer c.deinit();
        _ = try c.layer(1, 1);
        _ = try c.container(68, 2);
        const hatched = try testFilledPolygon(&c.s, 5, .{ 0, 0, 100, 10 }, mask_fill, 0, 0);
        std.mem.writeInt(i32, c.s.buf.items[hatched + 0x50 ..][0..4], 0, .little);
        std.mem.writeInt(i32, c.s.buf.items[hatched + 0x64 ..][0..4], 3, .little);
        c.s.buf.items[hatched + 0x63] = 1;
        var lines: [2]usize = undefined;
        for (&lines, [_]u16{ 2, 0 }) |*off, mils| {
            off.* = try c.s.node(140, 2);
            std.mem.writeInt(i32, c.s.buf.items[off.* + 0x50 ..][0..4], 2, .little);
            std.mem.writeInt(u16, c.s.buf.items[off.* + 0x54 ..][0..2], mils, .little);
            for ([_]f64{ 5, 0, 5, 100 }, 0..) |v, i| c.s.put(off.* + 104 + 8 * i, v);
        }
        try c.s.end();
        try c.finish(16, &.{});
        const t = try TestComplete.runWith(&c, &.{.{ 0, 0, "C" }}, mesh_document_entries, h, false);
        defer t.deinit();
        const ent = t.ent.written();
        try std.testing.expectEqual(@as(usize, 1), TestComplete.count(ent, "0\nSOLID\n"));
        try std.testing.expectEqual(@as(usize, 1), TestComplete.count(ent, "\n62\n255\n"));
        try std.testing.expectEqual(@as(usize, 1), TestComplete.count(ent, "0\nLINE\n"));
        try std.testing.expectEqualStrings("wall_weightless", (try testCompleteDiag(t, .declined_2d, lines[1])).detail.?);
        try std.testing.expectEqual(@as(usize, 1), t.diags(.declined_2d));
    }
}

test "complete export: an owner with no entity writes an unreached row that names its place and cause" {
    var c = TestCensus.init();
    defer c.deinit();
    const lay = try c.layer(1, 1);
    _ = try testCompleteInst(&c, 10, .{ 1, 0, 0, 0, 0, 0, 0, 0, 1 }, .{ 0, 0, 0 });
    _ = try testCompleteInst(&c, 12, test_identity, .{ 0, 0, 0 });
    try c.s.end();
    const sheet = try c.layer(2, 2);
    const on_sheet = try c.box();
    try c.s.end();
    // Definition 10 is placed only by the zero-scale instance.
    const d10 = try c.container(16, 10);
    const in_10 = try c.box();
    try c.s.end();
    // Definition 12 draws a box and places definition 13 in its component group.
    _ = try c.container(16, 12);
    const in_12 = try c.box();
    const cg = try c.container(11, 3);
    c.s.buf.items[cg + 0x2f] = 2;
    _ = try testCompleteInst(&c, 13, test_identity, .{ 0, 0, 0 });
    try c.s.end();
    try c.s.end();
    const d13 = try c.container(16, 13);
    const in_13 = try c.box();
    try c.s.end();
    const d14 = try c.container(16, 14);
    const in_14 = try c.box();
    try c.s.end();
    try c.finish(16, &.{});
    const t = try TestComplete.run(&c);
    defer t.deinit();
    _ = lay;
    const a = std.testing.allocator;
    try std.testing.expectEqual(export_report.Status.exact, t.row(in_12).?.status);
    try std.testing.expectEqual(@as(usize, 1), t.cx.c.inserts);
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(t.ent.written(), "0\nINSERT\n"));
    const W = struct { usize, []const u8, usize, []const u8 };
    const rep = t.rep.written();
    for ([_]W{
        .{ in_10, "definition", d10, "degenerate_transform" },
        .{ in_13, "definition", d13, "alternate_2d" },
        .{ in_14, "definition", d14, "unplaced_definition" },
        .{ on_sheet, "sheet_layer", sheet, "layer_not_exported" },
    }) |x| {
        const r = t.row(x[0]).?;
        const want = try std.fmt.allocPrint(a, "{s} {d}: {s}", .{ x[1], x[2], x[3] });
        defer a.free(want);
        try std.testing.expectEqual(export_report.Status.unreached, r.status);
        try std.testing.expectEqualStrings(want, r.detail.?);
        try std.testing.expectEqual(@as(?export_report.Reason, null), r.reason);
        try std.testing.expectEqual(@as(u64, 0), r.placements);
        const line = try std.fmt.allocPrint(a, "\"source_offset\":{d},", .{x[0]});
        defer a.free(line);
        const at = std.mem.indexOf(u8, rep, line) orelse return error.TestUnexpectedResult;
        const end = std.mem.indexOfScalarPos(u8, rep, at, '\n').?;
        try std.testing.expect(std.mem.indexOf(u8, rep[at..end], "\"status\":\"unreached\",\"reason\":null") != null);
        try std.testing.expect(std.mem.endsWith(u8, rep[at..end], "\"placements\":0}"));
    }
    try std.testing.expectEqual(@as(usize, 4), TestComplete.count(rep, "\"status\":\"unreached\""));
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(rep, "\"unreached\":4,\"owners\""));
}

/// Expect the `unreached` row of `off` with detail `definition {def}: {cause}`.
fn testUnreached(t: *const TestComplete, off: usize, def: usize, cause: []const u8) !void {
    const a = std.testing.allocator;
    const r = t.row(off) orelse return error.TestUnexpectedResult;
    const want = try std.fmt.allocPrint(a, "definition {d}: {s}", .{ def, cause });
    defer a.free(want);
    try std.testing.expectEqual(export_report.Status.unreached, r.status);
    try std.testing.expectEqualStrings(want, r.detail.?);
    try std.testing.expectEqual(@as(u64, 0), r.placements);
}

test "complete export: an owner reached only through an empty target's alternate has cause alternate_2d" {
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    const inst10 = try testCompleteInst(&c, 10, test_identity, .{ 0, 0, 0 });
    const inst20 = try testCompleteInst(&c, 20, test_identity, .{ 0, 0, 0 });
    const inst30 = try testCompleteInst(&c, 30, test_identity, .{ 0, 0, 0 });
    _ = try testCompleteInst(&c, 21, test_identity, .{ 0, 0, 0 });
    try c.s.end();
    // Definition 10 holds a box in a component group.
    const d10 = try c.container(16, 10);
    const cg10 = try c.container(11, 2);
    c.s.buf.items[cg10 + 0x2f] = 2;
    const in_10 = try c.box();
    try c.s.end();
    try c.s.end();
    // Definition 20 places definition 21 from its component group. A model
    // instance also places definition 21.
    const d20 = try c.container(16, 20);
    const cg20 = try c.container(11, 3);
    c.s.buf.items[cg20 + 0x2f] = 2;
    _ = try testCompleteInst(&c, 21, test_identity, .{ 0, 0, 0 });
    try c.s.end();
    try c.s.end();
    _ = try c.container(16, 21);
    const in_21 = try c.box();
    try c.s.end();
    // Definition 30 places 31 from its component group. 31 places 32 and 30, a reference cycle.
    const d30 = try c.container(16, 30);
    const cg30 = try c.container(11, 4);
    c.s.buf.items[cg30 + 0x2f] = 2;
    _ = try testCompleteInst(&c, 31, test_identity, .{ 0, 0, 0 });
    try c.s.end();
    try c.s.end();
    const d31 = try c.container(16, 31);
    const in_31 = try c.box();
    _ = try testCompleteInst(&c, 32, test_identity, .{ 0, 0, 0 });
    _ = try testCompleteInst(&c, 30, test_identity, .{ 0, 0, 0 });
    try c.s.end();
    const d32 = try c.container(16, 32);
    const in_32 = try c.box();
    try c.s.end();
    const d50 = try c.container(16, 50);
    const in_50 = try c.box();
    try c.s.end();
    try c.finish(64, &.{});
    const t = try TestComplete.run(&c);
    defer t.deinit();
    const a = std.testing.allocator;
    try std.testing.expectEqual(@as(usize, 1), t.cx.c.inserts);
    try std.testing.expectEqual(@as(usize, 3), t.cx.c.empty_targets);
    const E = struct { usize, usize, []const u8 };
    for ([_]E{ .{ inst10, d10, "td24:1" }, .{ inst20, d20, "td24:1" }, .{ inst30, d30, "td24:2" } }) |x| {
        const want = try std.fmt.allocPrint(a, "target {d} td16: alternate_only {s}", .{ x[1], x[2] });
        defer a.free(want);
        const d = try testCompleteDiag(t, .empty_target, x[0]);
        try std.testing.expectEqualStrings(want, d.detail.?);
        try std.testing.expectEqual(@as(?export_report.Reason, null), d.reason);
    }
    try std.testing.expectEqual(@as(usize, 0), t.diags(.unsupported_graphic));
    try testUnreached(t, in_10, d10, "alternate_2d");
    try testUnreached(t, in_31, d31, "alternate_2d");
    try testUnreached(t, in_32, d32, "alternate_2d");
    try testUnreached(t, in_50, d50, "unplaced_definition");
    // The model instance keeps definition 21 written with one placement.
    const r21 = t.row(in_21).?;
    try std.testing.expectEqual(export_report.Status.exact, r21.status);
    try std.testing.expectEqual(@as(u64, 1), r21.placements);
}

test "complete export: a definition placed only from a sheet layer has cause layer_not_exported" {
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    _ = try testCompleteInst(&c, 12, test_identity, .{ 0, 0, 0 });
    try c.s.end();
    _ = try c.layer(2, 2);
    _ = try testCompleteInst(&c, 10, test_identity, .{ 0, 0, 0 });
    _ = try testCompleteInst(&c, 12, test_identity, .{ 0, 0, 0 });
    try c.s.end();
    // Definition 10 places 11. Definition 11 places 10, a reference cycle.
    const d10 = try c.container(16, 10);
    const in_10 = try c.box();
    _ = try testCompleteInst(&c, 11, test_identity, .{ 0, 0, 0 });
    try c.s.end();
    const d11 = try c.container(16, 11);
    const in_11 = try c.box();
    _ = try testCompleteInst(&c, 10, test_identity, .{ 0, 0, 0 });
    try c.s.end();
    _ = try c.container(16, 12);
    const in_12 = try c.box();
    try c.s.end();
    const d13 = try c.container(16, 13);
    const in_13 = try c.box();
    try c.s.end();
    try c.finish(16, &.{});
    const t = try TestComplete.run(&c);
    defer t.deinit();
    try std.testing.expectEqual(@as(usize, 1), t.cx.c.inserts);
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(t.ent.written(), "0\nINSERT\n"));
    try testUnreached(t, in_10, d10, "layer_not_exported");
    try testUnreached(t, in_11, d11, "layer_not_exported");
    try testUnreached(t, in_13, d13, "unplaced_definition");
    // The sheet instance adds no placement to the definition that a model instance places.
    const r12 = t.row(in_12).?;
    try std.testing.expectEqual(export_report.Status.exact, r12.status);
    try std.testing.expectEqual(@as(u64, 1), r12.placements);
    // `propagate` returns each allocation failure.
    const a = std.testing.allocator;
    t.cx.skipped.deinit(a);
    t.cx.skipped = .empty;
    var count = std.testing.FailingAllocator.init(a, .{});
    t.cx.gpa = count.allocator();
    try t.cx.propagate();
    t.cx.gpa = a;
    try std.testing.expectEqual(@as(u32, 2), t.cx.skipped.count());
    try std.testing.expect(count.allocations != 0);
    for (0..count.allocations) |fi| {
        t.cx.skipped.deinit(a);
        t.cx.skipped = .empty;
        var failing = std.testing.FailingAllocator.init(a, .{ .fail_index = fi });
        t.cx.gpa = failing.allocator();
        const r = t.cx.propagate();
        t.cx.gpa = a;
        try std.testing.expectError(error.OutOfMemory, r);
    }
}

test "complete export: a definition that an empty target's component group and a sheet layer place has cause alternate_2d" {
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    _ = try testCompleteInst(&c, 10, test_identity, .{ 0, 0, 0 });
    try c.s.end();
    _ = try c.layer(2, 2);
    _ = try testCompleteInst(&c, 11, test_identity, .{ 0, 0, 0 });
    _ = try testCompleteInst(&c, 20, test_identity, .{ 0, 0, 0 });
    try c.s.end();
    // Definition 10 is an empty target. Its component group places 11.
    const d10 = try c.container(16, 10);
    const cg10 = try c.container(11, 3);
    c.s.buf.items[cg10 + 0x2f] = 2;
    _ = try testCompleteInst(&c, 11, test_identity, .{ 0, 0, 0 });
    try c.s.end();
    try c.s.end();
    // Definition 11 places 12. Definition 12 places 11, a reference cycle.
    const d11 = try c.container(16, 11);
    const in_11 = try c.box();
    _ = try testCompleteInst(&c, 12, test_identity, .{ 0, 0, 0 });
    try c.s.end();
    const d12 = try c.container(16, 12);
    const in_12 = try c.box();
    _ = try testCompleteInst(&c, 11, test_identity, .{ 0, 0, 0 });
    try c.s.end();
    // Only the sheet layer places definition 20. Its component group places 21.
    const d20 = try c.container(16, 20);
    const in_20 = try c.box();
    const cg20 = try c.container(11, 4);
    c.s.buf.items[cg20 + 0x2f] = 2;
    _ = try testCompleteInst(&c, 21, test_identity, .{ 0, 0, 0 });
    try c.s.end();
    try c.s.end();
    const d21 = try c.container(16, 21);
    const in_21 = try c.box();
    try c.s.end();
    try c.finish(64, &.{});
    const t = try TestComplete.run(&c);
    defer t.deinit();
    try std.testing.expectEqual(@as(usize, 0), t.cx.c.inserts);
    try testUnreached(t, in_11, d11, "alternate_2d");
    try testUnreached(t, in_12, d12, "alternate_2d");
    try testUnreached(t, in_20, d20, "layer_not_exported");
    try testUnreached(t, in_21, d21, "layer_not_exported");
    // `propagate` returns each allocation failure from the causes that the walk recorded.
    const a = std.testing.allocator;
    const tree = t.cx.tree;
    const full = t.cx.skipped.count();
    var walked: std.ArrayList(struct { u32, Complete.Unreached }) = .empty;
    defer walked.deinit(a);
    var it = t.cx.skipped.iterator();
    while (it.next()) |e| {
        const k = e.key_ptr.*;
        if (tree.td[k] != 16 or tree.off[k] == d10) try walked.append(a, .{ k, e.value_ptr.* });
    }
    try std.testing.expect(walked.items.len != 0);
    try std.testing.expect(walked.items.len < full);
    var count = std.testing.FailingAllocator.init(a, .{});
    var fi: usize = 0;
    while (true) : (fi += 1) {
        t.cx.skipped.clearRetainingCapacity();
        for (walked.items) |w| try t.cx.skipped.put(a, w[0], w[1]);
        if (fi == 0) {
            t.cx.gpa = count.allocator();
            try t.cx.propagate();
            t.cx.gpa = a;
            try std.testing.expectEqual(full, t.cx.skipped.count());
            try std.testing.expect(count.allocations != 0);
            continue;
        }
        if (fi > count.allocations) break;
        var failing = std.testing.FailingAllocator.init(a, .{ .fail_index = fi - 1 });
        t.cx.gpa = failing.allocator();
        const r = t.cx.propagate();
        t.cx.gpa = a;
        try std.testing.expectError(error.OutOfMemory, r);
    }
}

/// With controls: the component group of empty target 10 and definition 30,
/// which a design-layer td15 with a zero matrix places, both place definition 11. Definition 11
/// places 12. Definition 12 places 11, a reference cycle, and 13. A sheet layer also places 13.
/// Definition 14 has a design-layer instance, a zero-matrix instance and the component group
/// route. `def30_first` puts definition 30 before definition 10 in the stream.
fn testCauseOrder(def30_first: bool) !void {
    const zero = [_]f64{0} ** 9;
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    _ = try testCompleteInst(&c, 10, test_identity, .{ 0, 0, 0 });
    _ = try testCompleteInst(&c, 30, zero, .{ 0, 0, 0 });
    _ = try testCompleteInst(&c, 14, zero, .{ 0, 0, 0 });
    _ = try testCompleteInst(&c, 14, test_identity, .{ 0, 0, 0 });
    try c.s.end();
    _ = try c.layer(2, 2);
    _ = try testCompleteInst(&c, 13, test_identity, .{ 0, 0, 0 });
    try c.s.end();
    var d30: usize = 0;
    var in_30: usize = 0;
    for (0..2) |pass| {
        if ((pass == 0) == def30_first) {
            d30 = try c.container(16, 30);
            in_30 = try c.box();
            _ = try testCompleteInst(&c, 11, test_identity, .{ 0, 0, 0 });
            try c.s.end();
        } else {
            _ = try c.container(16, 10);
            const cg = try c.container(11, 3);
            c.s.buf.items[cg + 0x2f] = 2;
            _ = try testCompleteInst(&c, 11, test_identity, .{ 0, 0, 0 });
            _ = try testCompleteInst(&c, 14, test_identity, .{ 0, 0, 0 });
            try c.s.end();
            try c.s.end();
        }
    }
    const d11 = try c.container(16, 11);
    const in_11 = try c.box();
    _ = try testCompleteInst(&c, 12, test_identity, .{ 0, 0, 0 });
    try c.s.end();
    const d12 = try c.container(16, 12);
    const in_12 = try c.box();
    _ = try testCompleteInst(&c, 11, test_identity, .{ 0, 0, 0 });
    _ = try testCompleteInst(&c, 13, test_identity, .{ 0, 0, 0 });
    try c.s.end();
    const d13 = try c.container(16, 13);
    const in_13 = try c.box();
    try c.s.end();
    _ = try c.container(16, 14);
    const in_14 = try c.box();
    try c.s.end();
    try c.finish(64, &.{});
    const t = try TestComplete.run(&c);
    defer t.deinit();
    try std.testing.expectEqual(@as(usize, 1), t.cx.c.inserts);
    try testUnreached(t, in_30, d30, "degenerate_transform");
    try testUnreached(t, in_11, d11, "degenerate_transform");
    try testUnreached(t, in_12, d12, "degenerate_transform");
    try testUnreached(t, in_13, d13, "degenerate_transform");
    // The design-layer instance writes definition 14.
    const r14 = t.row(in_14).?;
    try std.testing.expectEqual(export_report.Status.exact, r14.status);
    try std.testing.expectEqual(@as(u64, 1), r14.placements);
    // `spread` gives the same causes for every pop order of the seeds. In the order that pops
    // the component group first, alternate_2d reaches 11, 12 and 13 before degenerate_transform
    // replaces it.
    const a = std.testing.allocator;
    const tree = t.cx.tree;
    var full: std.AutoHashMapUnmanaged(u32, Complete.Unreached) = .empty;
    defer full.deinit(a);
    var all = t.cx.skipped.iterator();
    while (all.next()) |e| try full.put(a, e.key_ptr.*, e.value_ptr.*);
    var seeds: std.ArrayList(struct { u32, Complete.Unreached }) = .empty;
    defer seeds.deinit(a);
    var it = t.cx.skipped.iterator();
    while (it.next()) |e| {
        const k = e.key_ptr.*;
        // The walk causes of the component group, definition 30 and definition 14, which has a
        // block, and the sheet cause of definition 13.
        const seed = tree.td[k] != 16 or tree.off[k] == d30 or tree.off[k] == d13 or t.cx.block_of.contains(k);
        if (seed) try seeds.append(a, .{ k, e.value_ptr.* });
    }
    try std.testing.expectEqual(@as(usize, 4), seeds.items.len);
    var work: std.ArrayList(u32) = .empty;
    defer work.deinit(a);
    var orders: usize = 0;
    for (0..256) |n| {
        const o = [4]u8{ @intCast(n & 3), @intCast(n >> 2 & 3), @intCast(n >> 4 & 3), @intCast(n >> 6 & 3) };
        var used: u4 = 0;
        for (o) |j| used |= @as(u4, 1) << @intCast(j);
        if (used != 15) continue;
        orders += 1;
        t.cx.skipped.clearRetainingCapacity();
        work.clearRetainingCapacity();
        for (o) |j| {
            try t.cx.skipped.put(a, seeds.items[j][0], seeds.items[j][1]);
            try work.append(a, seeds.items[j][0]);
        }
        try t.cx.spread(&work);
        try std.testing.expectEqual(full.count(), t.cx.skipped.count());
        var f = full.iterator();
        while (f.next()) |e| try std.testing.expectEqual(e.value_ptr.*, t.cx.skipped.get(e.key_ptr.*).?);
    }
    try std.testing.expectEqual(@as(usize, 24), orders);
    // `propagate` returns each allocation failure from the seeds, with both `spread` passes
    // over a cause that rises. Each resize fails, so each growth is a counted allocation.
    var fi: usize = 0;
    var allocations: usize = 0;
    while (true) : (fi += 1) {
        t.cx.skipped.deinit(a);
        t.cx.skipped = .empty;
        for (seeds.items) |s| try t.cx.skipped.put(a, s[0], s[1]);
        if (fi == 0) {
            var count = std.testing.FailingAllocator.init(a, .{ .resize_fail_index = 0 });
            t.cx.gpa = count.allocator();
            try t.cx.propagate();
            t.cx.gpa = a;
            allocations = count.allocations;
            try std.testing.expect(allocations != 0);
            try std.testing.expectEqual(full.count(), t.cx.skipped.count());
            continue;
        }
        if (fi > allocations) break;
        var failing = std.testing.FailingAllocator.init(a, .{ .fail_index = fi - 1, .resize_fail_index = 0 });
        t.cx.gpa = failing.allocator();
        const r = t.cx.propagate();
        t.cx.gpa = a;
        try std.testing.expectError(error.OutOfMemory, r);
    }
}

test "complete export: definition 30 after the empty target, a failed design route outranks the component group route" {
    try testCauseOrder(false);
}

test "complete export: definition 30 before the empty target, a failed design route outranks the component group route" {
    try testCauseOrder(true);
}

/// The routes into definition 11 of `testGroupCause`.
const TestGroupRoute = enum { failed, alternate, sheet, unplaced, mixed, written };

/// Definition 30 holds a box and places 11. Definition 11 holds a box and a component group
/// with a box and a td15 that places 12. Definition 12 holds a box. The component group of
/// empty target 10 places 11. `order` gives the stream order of the blocks 30, 11, 12 and 10.
/// `route` gives the layer instances. Expect the row of each box in every order.
fn testGroupCause(route: TestGroupRoute, order: [4]u8) !void {
    const zero = [_]f64{0} ** 9;
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    switch (route) {
        .failed, .mixed => _ = try testCompleteInst(&c, 30, zero, .{ 0, 0, 0 }),
        .alternate => _ = try testCompleteInst(&c, 10, test_identity, .{ 0, 0, 0 }),
        .written => _ = try testCompleteInst(&c, 30, test_identity, .{ 0, 0, 0 }),
        .sheet, .unplaced => {},
    }
    try c.s.end();
    _ = try c.layer(2, 2);
    if (route == .sheet or route == .mixed) _ = try testCompleteInst(&c, 11, test_identity, .{ 0, 0, 0 });
    try c.s.end();
    var d: [4]usize = undefined;
    var in_30: usize = 0;
    var in_11: usize = 0;
    var in_cg: usize = 0;
    var in_12: usize = 0;
    for (order) |b| switch (b) {
        0 => {
            d[0] = try c.container(16, 30);
            in_30 = try c.box();
            _ = try testCompleteInst(&c, 11, test_identity, .{ 0, 0, 0 });
            try c.s.end();
        },
        1 => {
            d[1] = try c.container(16, 11);
            in_11 = try c.box();
            const cg = try c.container(11, 3);
            c.s.buf.items[cg + 0x2f] = 2;
            in_cg = try c.box();
            _ = try testCompleteInst(&c, 12, test_identity, .{ 0, 0, 0 });
            try c.s.end();
            try c.s.end();
        },
        2 => {
            d[2] = try c.container(16, 12);
            in_12 = try c.box();
            try c.s.end();
        },
        else => {
            d[3] = try c.container(16, 10);
            const cg = try c.container(11, 4);
            c.s.buf.items[cg + 0x2f] = 2;
            _ = try testCompleteInst(&c, 11, test_identity, .{ 0, 0, 0 });
            try c.s.end();
            try c.s.end();
        },
    };
    try c.finish(64, &.{});
    const t = try TestComplete.run(&c);
    defer t.deinit();
    switch (route) {
        .failed, .mixed => {
            try testUnreached(t, in_30, d[0], "degenerate_transform");
            try testUnreached(t, in_11, d[1], "degenerate_transform");
            try testUnreached(t, in_cg, d[1], "alternate_2d");
            try testUnreached(t, in_12, d[2], "alternate_2d");
        },
        .alternate => {
            try testUnreached(t, in_30, d[0], "unplaced_definition");
            try testUnreached(t, in_11, d[1], "alternate_2d");
            try testUnreached(t, in_cg, d[1], "alternate_2d");
            try testUnreached(t, in_12, d[2], "alternate_2d");
        },
        .sheet => {
            try testUnreached(t, in_30, d[0], "unplaced_definition");
            try testUnreached(t, in_11, d[1], "layer_not_exported");
            try testUnreached(t, in_cg, d[1], "layer_not_exported");
            try testUnreached(t, in_12, d[2], "layer_not_exported");
        },
        .unplaced => {
            try testUnreached(t, in_30, d[0], "unplaced_definition");
            try testUnreached(t, in_11, d[1], "unplaced_definition");
            try testUnreached(t, in_cg, d[1], "unplaced_definition");
            try testUnreached(t, in_12, d[2], "unplaced_definition");
        },
        .written => {
            for ([_]usize{ in_30, in_11 }) |off| {
                const r = t.row(off).?;
                try std.testing.expectEqual(export_report.Status.exact, r.status);
                try std.testing.expectEqual(@as(u64, 1), r.placements);
            }
            const g = t.row(in_cg).?;
            try std.testing.expectEqual(export_report.Status.alternate, g.status);
            try std.testing.expectEqualStrings("component_group", g.detail.?);
            try testUnreached(t, in_12, d[2], "alternate_2d");
        },
    }
}

test "complete export: a component group in an unreached definition takes alternate_2d from a failed design or alternate route in every block order" {
    for (0..256) |n| {
        const o = [4]u8{ @intCast(n & 3), @intCast(n >> 2 & 3), @intCast(n >> 4 & 3), @intCast(n >> 6 & 3) };
        var used: u4 = 0;
        for (o) |j| used |= @as(u4, 1) << @intCast(j);
        if (used != 15) continue;
        inline for (@typeInfo(TestGroupRoute).@"enum".fields) |f| try testGroupCause(@enumFromInt(f.value), o);
    }
}

test "complete export: an entity of a hidden design layer or a hidden class goes on the off layer of its derived layer" {
    var c = TestCensus.init();
    defer c.deinit();
    const Cls = struct { u16, usize, []const u8 };
    var cls: [2]Cls = undefined;
    for ([_]i16{ 0, -1 }, 0..) |v, i| {
        const co = try c.s.node(class_visibility.record_size, class_visibility.node_type);
        std.mem.writeInt(i16, c.s.buf.items[co + class_visibility.visibility_at ..][0..2], v, .little);
        cls[i] = .{ @intCast(50 + i), co, if (i == 0) "L-X" else "L-Y" };
    }
    const hid = try c.layer(1, 1);
    std.mem.writeInt(i16, c.s.buf.items[hid + layer_hidden_at ..][0..2], -1, .little);
    const box_h = testCompleteClass(&c, try c.box(), 50);
    _ = testCompleteClass(&c, try testCompleteInst(&c, 10, test_identity, .{ 0, 0, 0 }), 50);
    _ = try c.container(11, 2);
    _ = testCompleteClass(&c, try testCompleteLine(&c, 0, 0, 10, 0), 50);
    try c.s.end();
    // Class Y is hidden as well.
    const box_hy = testCompleteClass(&c, try c.box(), 51);
    try c.s.end();
    _ = try c.layer(1, 4);
    const box_v = testCompleteClass(&c, try c.box(), 50);
    const box_vy = testCompleteClass(&c, try c.box(), 51);
    try c.s.end();
    _ = try c.container(16, 10);
    _ = try c.box();
    try c.s.end();
    try c.finish(16, &.{});
    const t = try TestComplete.runClasses(&c, &cls);
    defer t.deinit();
    const ent = t.ent.written();
    var names: [4][]const u8 = undefined;
    try std.testing.expectEqual(names.len, t.lr.derived.items.len);
    for (t.lr.derived.items, &names) |*D, *n| n.* = D.name();
    std.mem.sort([]const u8, &names, {}, struct {
        pub fn lt(_: void, x: []const u8, y: []const u8) bool {
            return std.mem.lessThan(u8, x, y);
        }
    }.lt);
    try std.testing.expectEqualStrings("L (hidden)", names[0]);
    try std.testing.expectEqualStrings("X", names[1]);
    try std.testing.expectEqualStrings("X (hidden)", names[2]);
    try std.testing.expectEqualStrings("Y (hidden)", names[3]);
    for (t.lr.derived.items) |*D| try std.testing.expectEqual(std.mem.endsWith(u8, D.name(), " (hidden)"), D.off);
    // On X: the visible box. On X (hidden): the box and INSERT of the hidden layer. The group has
    // no class, so its INSERT goes on L (hidden), and its LINE is in the group block. On Y
    // (hidden): two boxes.
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(ent, "\n8\nX\n"));
    try std.testing.expectEqual(@as(usize, 2), TestComplete.count(ent, "\n8\nX (hidden)\n"));
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(ent, "\n8\nL (hidden)\n"));
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(t.blks.written(), "0\nLINE\n"));
    try std.testing.expectEqual(@as(usize, 0), TestComplete.count(ent, "\n8\nY\n"));
    try std.testing.expectEqual(@as(usize, 2), TestComplete.count(ent, "\n8\nY (hidden)\n"));
    try std.testing.expectEqual(@as(usize, 0), TestComplete.count(ent, "\n60\n1\n"));
    const Want = struct { usize, bool, ?export_report.HiddenSource };
    for ([_]Want{
        .{ box_h, true, .layer },
        .{ box_hy, true, .layer_class },
        .{ box_v, false, null },
        .{ box_vy, true, .class },
    }) |x| {
        const r = t.row(x[0]).?;
        try std.testing.expectEqual(x[1], r.hidden);
        try std.testing.expectEqual(x[2], r.hidden_source);
    }
}

/// A visible box and an INSERT of definition 10 on a visible layer. With `hidden`, also a box of
/// the hidden class 50 at x -5000, and a hidden layer with a box at x 5000 and an INSERT at
/// x 9000. Definition 10 holds a visible box and a box of class 50.
pub fn testArchiveCensus(c: *TestCensus, hidden: bool) !void {
    _ = try c.layer(1, 1);
    _ = try c.box();
    _ = try testCompleteInst(c, 10, test_identity, .{ 100, 0, 0 });
    if (hidden) {
        _ = testCompleteClass(c, try c.s.extrude(.{ -5000, 0, 0 }), 50);
        _ = try c.s.lattice(&test_box, .{ 0, 0, 10 });
        try c.s.end();
    }
    try c.s.end();
    if (hidden) {
        const hl = try c.layer(1, 2);
        std.mem.writeInt(i16, c.s.buf.items[hl + layer_hidden_at ..][0..2], -1, .little);
        _ = try c.s.extrude(.{ 5000, 0, 0 });
        _ = try c.s.lattice(&test_box, .{ 0, 0, 10 });
        try c.s.end();
        _ = try testCompleteInst(c, 10, test_identity, .{ 9000, 0, 0 });
        try c.s.end();
    }
    _ = try c.container(16, 10);
    _ = try c.box();
    _ = testCompleteClass(c, try c.box(), 50);
    try c.s.end();
    try c.finish(16, &.{});
}

pub fn unitRows(m: [9]f64) [9]f64 {
    var r: [9]f64 = undefined;
    const x = unit3(m[0..3].*);
    const z0 = cross3(x, m[3..6].*);
    const z = unit3(z0);
    const y = cross3(z, x);
    r[0..3].* = x;
    r[3..6].* = y;
    r[6..9].* = z;
    return r;
}

test "PluginProbe: a plug-in whose 2D node has a hidden class and whose instance is of a 3D-only symbol draws nothing when the export leaves out hidden classes" {
    var c = TestCensus.init();
    defer c.deinit();
    const co = try c.s.node(class_visibility.record_size, class_visibility.node_type);
    std.mem.writeInt(i16, c.s.buf.items[co + class_visibility.visibility_at ..][0..2], -1, .little);
    const cls = [_]struct { u16, usize, []const u8 }{.{ 50, co, "C" }};
    _ = try c.layer(1, 1);
    const plug = try c.s.node(336, parametric_node);
    for (test_identity, 0..) |x, i| c.s.put(plug + 240 + 8 * i, x);
    _ = testCompleteClass(&c, try testCompleteLine(&c, 0, 0, 10, 0), 50);
    _ = try testCompleteInst(&c, 10, test_identity, .{ 0, 0, 0 });
    try c.s.end();
    try c.s.end();
    _ = try c.container(16, 10);
    _ = try c.box();
    try c.s.end();
    try c.finish(16, &.{});
    const t = try TestComplete.runWith(&c, &cls, mesh_document_entries, .match, false);
    defer t.deinit();
    var tw = TestWalk.init();
    defer tw.deinit();
    for ([_]bool{ false, true }) |omit| {
        var probe = PluginProbe{ .gpa = std.testing.allocator, .stream = c.s.buf.items, .tree = &c.tree, .ref_off = c.ref_off, .ref_entries = c.entries, .def_offs = &c.def_offs, .points = &tw.points, .k = 1, .hidden_classes = if (omit) &t.cx else null };
        defer probe.deinit();
        try std.testing.expectEqual(!omit, try probe.draws(plug, 0));
    }
}

test "PluginProbe: a plug-in whose only 2D node has a hidden class draws nothing when the export leaves out hidden classes" {
    var c = TestCensus.init();
    defer c.deinit();
    const co = try c.s.node(class_visibility.record_size, class_visibility.node_type);
    std.mem.writeInt(i16, c.s.buf.items[co + class_visibility.visibility_at ..][0..2], -1, .little);
    const cls = [_]struct { u16, usize, []const u8 }{.{ 50, co, "C" }};
    _ = try c.layer(1, 1);
    var plug: [2]usize = undefined;
    for (&plug, [_]u16{ 50, 0 }) |*pi, r| {
        pi.* = try c.s.node(336, parametric_node);
        for (test_identity, 0..) |x, i| c.s.put(pi.* + 240 + 8 * i, x);
        _ = testCompleteClass(&c, try testCompleteLine(&c, 0, 0, 10, 0), r);
        try c.s.end();
    }
    try c.s.end();
    try c.finish(16, &.{});
    const t = try TestComplete.runWith(&c, &cls, mesh_document_entries, .match, false);
    defer t.deinit();
    var tw = TestWalk.init();
    defer tw.deinit();
    for ([_]bool{ false, true }) |omit| {
        var probe = PluginProbe{ .gpa = std.testing.allocator, .stream = c.s.buf.items, .tree = &c.tree, .ref_off = 0, .ref_entries = 0, .def_offs = &tw.def_offs, .points = &tw.points, .k = 1, .hidden_classes = if (omit) &t.cx else null };
        defer probe.deinit();
        try std.testing.expectEqual(!omit, try probe.draws(plug[0], 0));
        try std.testing.expect(try probe.draws(plug[1], 0));
    }
}

test "complete export: a curved CSG body written from cached facets names the facet source and an unknown deviation" {
    var tc = try testCylinder(testRot(2, 0), .{ 0, 0, 0 }, .{ 0, 0, 0 }, 10, 20, 16);
    defer tc.deinit();
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    const owner = try testCurvedStream(&c.s, tc.body, &.{ 0, 1 }, &.{ false, false }, &.{});
    try c.s.end();
    try c.finish(16, &.{});
    const t = try TestComplete.run(&c);
    defer t.deinit();
    const r = t.row(owner).?;
    try std.testing.expectEqual(export_report.Status.fallback, r.status);
    try std.testing.expectEqual(export_report.Reason.missing_decoder, r.reason.?);
    try std.testing.expectEqualStrings("curved_faces_tessellated: facets through Vectorworks cached edge points, deviation=unknown", r.detail.?);
    try std.testing.expectEqualStrings("faceted_solid", r.representation.?);
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(t.rep.written(), "\"status\":\"fallback\",\"reason\":\"missing_decoder\",\"detail\":\"curved_faces_tessellated: facets through Vectorworks cached edge points, deviation=unknown\",\"representation\":\"faceted_solid\""));
}

test "complete export: a td34 sweep or a td38 multiple extrude with a CSG body writes one 3DSOLID" {
    var tc = try testCylinder(testRot(2, 0), .{ 0, 0, 0 }, .{ 0, 0, 0 }, 10, 20, 16);
    defer tc.deinit();
    for ([_]u8{ 34, 38 }) |td| {
        var c = TestCensus.init();
        defer c.deinit();
        _ = try c.layer(1, 1);
        const owner = try testCurvedStream(&c.s, tc.body, &.{ 0, 1 }, &.{ false, false }, &.{});
        c.s.buf.items[owner + 25] = td;
        try c.s.end();
        try c.finish(16, &.{});
        const t = try TestComplete.run(&c);
        defer t.deinit();
        try std.testing.expectEqualStrings("faceted_solid", t.row(owner).?.representation.?);
        try std.testing.expectEqual(@as(usize, 1), TestComplete.count(t.ent.written(), "0\n3DSOLID\n"));
    }
}

test "complete export: the spline writer writes a curved CSG body that readCsg facets as one spline 3DSOLID" {
    var tc = try testHalfCylinder(testRot(2, 0), .{ 3, 4, 5 }, .{ 0, 0, 0 }, 10, 20, 32);
    defer tc.deinit();
    for ([_]bool{ false, true }) |spline| {
        var c = TestCensus.init();
        defer c.deinit();
        _ = try c.layer(1, 1);
        const owner = try testCurvedStream(&c.s, tc.body, &.{ 5, 4, 3, 2, 1, 0 }, &.{ true, false, true, false, true, false }, &.{});
        try c.s.end();
        try c.finish(16, &.{});
        const t = try TestComplete.runWith(&c, &.{}, mesh_document_entries, .archive, spline);
        defer t.deinit();
        const r = t.row(owner).?;
        try std.testing.expectEqualStrings(if (spline) "spline_solid" else "faceted_solid", r.representation.?);
        try std.testing.expectEqual(if (spline) export_report.Status.exact else export_report.Status.fallback, r.status);
        try std.testing.expectEqual(@as(usize, 1), TestComplete.count(t.ent.written(), "0\n3DSOLID\n"));
        try std.testing.expectEqual(spline, std.mem.indexOf(u8, t.dctx.sab.items, "spline") != null);
        try std.testing.expectEqual([2]usize{ @intFromBool(spline), 0 }, t.cx.spline_count.faceted);
        if (spline) try std.testing.expectEqualStrings("td84 spline_solid faces=4 spline_faces=1 edges=6 spline_edges=2 vertices=4", r.detail.?);
    }
}

test "complete export: the spline writer writes a CSG body that readCsg declines as curved_wire, and a curved_trim decline names both causes" {
    {
        var tc = try testHalfCylinder(testRot(2, 0), .{ 3, 4, 5 }, .{ 0, 0, 0 }, 10, 20, 32);
        defer tc.deinit();
        const pts: [][3]f64 = @constCast(tc.body.e[0].pts);
        pts[3][2] += 2e-3;
        for ([_]bool{ false, true }) |spline| {
            var c = TestCensus.init();
            defer c.deinit();
            _ = try c.layer(1, 1);
            const owner = try testCurvedStream(&c.s, tc.body, &.{ 5, 4, 3, 2, 1, 0 }, &.{ true, false, true, false, true, false }, &.{});
            try c.s.end();
            try c.finish(16, &.{});
            const t = try TestComplete.runWith(&c, &.{}, mesh_document_entries, .archive, spline);
            defer t.deinit();
            const r = t.row(owner).?;
            try std.testing.expectEqualStrings(if (spline) "spline_solid" else "wire", r.representation.?);
            try std.testing.expectEqualStrings(if (spline) "td84 spline_solid faces=4 spline_faces=1 edges=6 spline_edges=2 vertices=4" else "curved_wire", r.detail.?);
            try std.testing.expectEqual(@as(usize, @intFromBool(spline)), TestComplete.count(t.ent.written(), "0\n3DSOLID\n"));
            try std.testing.expectEqual([2]usize{ @intFromBool(spline), 0 }, t.cx.spline_count.td84);
        }
    }
    // The bottom cap and a band with one ring loop, as in the readCsg curved_trim case.
    var tc = try testCylinder(testRot(2, 0), .{ 0, 0, 0 }, .{ 0, 0, 0 }, 10, 20, 16);
    defer tc.deinit();
    const fs: []TestBody.Face = @constCast(tc.body.f);
    fs[1] = fs[2];
    fs[1].loops = fs[1].loops[0..1];
    tc.body.f = fs[0..2];
    tc.body.e = tc.body.e[0..1];
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    const owner = try testCurvedStream(&c.s, tc.body, &.{0}, &.{false}, &.{});
    try c.s.end();
    try c.finish(16, &.{});
    const t = try TestComplete.runWith(&c, &.{}, mesh_document_entries, .archive, true);
    defer t.deinit();
    const r = t.row(owner).?;
    try std.testing.expectEqualStrings("wire", r.representation.?);
    try std.testing.expectEqualStrings("curved_trim; spline_solid declined: wire_only ring_cylinder", r.detail.?);
    try std.testing.expectEqual(@as(usize, 0), TestComplete.count(t.ent.written(), "0\n3DSOLID\n"));
    try std.testing.expectEqual([2]usize{ 0, 1 }, t.cx.spline_count.td84);
}

test "complete export: the spline writer writes a planar body whose fins pair across shells, which readCsg declines as inverted" {
    var box = testSabBox(10);
    var fs = box.f[0..6].*;
    fs[0].s = .{ .plane = .{ .p = .{ 0, 0, 10 }, .n = .{ 0, 0, 1 }, .x = .{ 1, 0, 0 } } };
    box.f = &fs;
    box.split = 1;
    for ([_]bool{ false, true }) |spline| {
        var c = TestCensus.init();
        defer c.deinit();
        _ = try c.layer(1, 1);
        const owner = try testCurvedStream(&c.s, box, &.{ 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11 }, &([_]bool{false} ** 12), &.{});
        try c.s.end();
        try c.finish(16, &.{});
        const t = try TestComplete.runWith(&c, &.{}, mesh_document_entries, .archive, spline);
        defer t.deinit();
        const r = t.row(owner).?;
        try std.testing.expectEqualStrings(if (spline) "spline_solid" else "wire", r.representation.?);
        try std.testing.expectEqualStrings(if (spline) "td84 spline_solid faces=6 spline_faces=0 edges=24 spline_edges=0 vertices=24" else "inverted", r.detail.?);
        try std.testing.expectEqual(@as(usize, @intFromBool(spline)), TestComplete.count(t.ent.written(), "0\n3DSOLID\n"));
        try std.testing.expectEqual([2]usize{ @intFromBool(spline), 0 }, t.cx.spline_count.td84);
    }
}

test "complete export: splineCsg writes a spline solid without meshing its B-surface faces, and the extents are the wire's" {
    // testSabBox with its top on a plane, its +x side on a quadratic B_SURFACE that bulges to
    // x = 11 between its straight edges at x = 10, and its -x side on a bilinear B_SURFACE.
    var box = testSabBox(10);
    var fs = box.f[0..6].*;
    fs[0].s = .{ .plane = .{ .p = .{ 0, 0, 10 }, .n = .{ 0, 0, 1 }, .x = .{ 1, 0, 0 } } };
    var net: [9][3]f64 = undefined;
    for (&net, 0..) |*q, k| q.* = .{ if (k == 4) 14 else 10, @as(f64, @floatFromInt(k / 3)) * 10 - 10, @as(f64, @floatFromInt(k % 3)) * 10 - 10 };
    fs[3].s = .{ .bnet = .{ .n = .{ 3, 3 }, .pts = &net, .knots = .{ &.{ 0, 1 }, &.{ 0, 1 } }, .mult = .{ &.{ 3, 3 }, &.{ 3, 3 } } } };
    const side = fs[5].s.plane;
    fs[5].s = .{ .bplane = .{ .p = side.p, .n = side.n, .x = side.x, .half = 10 } };
    box.f = &fs;
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    const owner = try testCurvedStream(&c.s, box, &.{ 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11 }, &([_]bool{false} ** 12), &.{});
    try c.s.end();
    try c.finish(16, &.{});
    const t = try TestComplete.runWith(&c, &.{}, mesh_document_entries, .archive, true);
    defer t.deinit();
    try std.testing.expectEqualStrings("spline_solid", t.row(owner).?.representation.?);
    // Both faces mesh, but the written solid takes no point of the budget.
    var all: usize = main.bsurf_document_points;
    var r = (try main.readBSurfaces(std.testing.allocator, c.s.buf.items, &c.tree, owner, c.k, main.bsurf_mesh_tol, &all, false)).?;
    defer r.deinit(std.testing.allocator);
    try std.testing.expect(all < main.bsurf_document_points);
    try std.testing.expectEqual(main.bsurf_document_points, t.cx.surface_left);
    var bb = t.cx.bbox;
    try headerExtents(std.testing.allocator, t.cx.blocks.items, t.ext.prims.items, t.cx.placements.items, t.cx.place_off.items, &bb, t.cx.ins_bbox, null);
    try std.testing.expectEqual([4]f64{ -10, -10, 10, 10 }, bb);
}

test "complete export: splineCsg with no cached wire grows the extents by the surface of its spline faces, not by their control nets" {
    // The body of the test above, with no cached wire: its +x side bulges to x = 11, and the
    // control net of that side reaches x = 14.
    var box = testSabBox(10);
    var fs = box.f[0..6].*;
    fs[0].s = .{ .plane = .{ .p = .{ 0, 0, 10 }, .n = .{ 0, 0, 1 }, .x = .{ 1, 0, 0 } } };
    var net: [9][3]f64 = undefined;
    for (&net, 0..) |*q, k| q.* = .{ if (k == 4) 14 else 10, @as(f64, @floatFromInt(k / 3)) * 10 - 10, @as(f64, @floatFromInt(k % 3)) * 10 - 10 };
    fs[3].s = .{ .bnet = .{ .n = .{ 3, 3 }, .pts = &net, .knots = .{ &.{ 0, 1 }, &.{ 0, 1 } }, .mult = .{ &.{ 3, 3 }, &.{ 3, 3 } } } };
    const side = fs[5].s.plane;
    fs[5].s = .{ .bplane = .{ .p = side.p, .n = side.n, .x = side.x, .half = 10 } };
    box.f = &fs;
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    // Section 0 holds one point of the box and section 13 no record, so the result reads but its
    // wire does not.
    const owner = try testCurvedStream(&c.s, box, &.{}, &.{}, &.{.{ 10, 10, 10 }});
    try c.s.end();
    try c.finish(16, &.{});
    const t = try TestComplete.runWith(&c, &.{}, mesh_document_entries, .archive, true);
    defer t.deinit();
    try std.testing.expectEqualStrings("spline_solid", t.row(owner).?.representation.?);
    var why: main.WireDecline = .no_result;
    try std.testing.expect(try main.readCsgWire(std.testing.allocator, c.s.buf.items, &c.tree, owner, c.k, &why) == null);
    var bb = t.cx.bbox;
    try headerExtents(std.testing.allocator, t.cx.blocks.items, t.ext.prims.items, t.cx.placements.items, t.cx.place_off.items, &bb, t.cx.ins_bbox, null);
    // The surface's farthest point, (u, v) = (1/2, 1/2), is a sample.
    for (bb, [4]f64{ -10, -10, 11, 10 }) |got, want| try std.testing.expectApproxEqAbs(want, got, 1e-9);
}

test "complete export: with --vw-acis=0 a body whose B-surface faces are all refused is written as its XT faces, not as a 3DSOLID" {
    // The body of the test above. Section 13 holds every edge twice, so the B-surface mesher
    // refuses both of its B-surface faces, and readXtSab reads every face.
    var box = testSabBox(10);
    var fs = box.f[0..6].*;
    fs[0].s = .{ .plane = .{ .p = .{ 0, 0, 10 }, .n = .{ 0, 0, 1 }, .x = .{ 1, 0, 0 } } };
    var net: [9][3]f64 = undefined;
    for (&net, 0..) |*q, k| q.* = .{ if (k == 4) 14 else 10, @as(f64, @floatFromInt(k / 3)) * 10 - 10, @as(f64, @floatFromInt(k % 3)) * 10 - 10 };
    fs[3].s = .{ .bnet = .{ .n = .{ 3, 3 }, .pts = &net, .knots = .{ &.{ 0, 1 }, &.{ 0, 1 } }, .mult = .{ &.{ 3, 3 }, &.{ 3, 3 } } } };
    const side = fs[5].s.plane;
    fs[5].s = .{ .bplane = .{ .p = side.p, .n = side.n, .x = side.x, .half = 10 } };
    box.f = &fs;
    var c = TestCensus.init();
    defer c.deinit();
    c.acis = false;
    _ = try c.layer(1, 1);
    var order: [24]usize = undefined;
    for (&order, 0..) |*q, k| q.* = k / 2;
    const flip: [24]bool = @splat(false);
    const owner = try testCurvedStream(&c.s, box, &order, &flip, &.{});
    try c.s.end();
    try c.finish(16, &.{});
    const t = try TestComplete.runWith(&c, &.{}, mesh_document_entries, .archive, false);
    defer t.deinit();
    const r = t.row(owner).?;
    try std.testing.expectEqual(export_report.Status.fallback, r.status);
    try std.testing.expectEqualStrings("xt_faces", r.representation.?);
    try std.testing.expect(t.diags(.b_surface_refused) != 0);
    const n = TestComplete.count(t.ent.written(), "\n3DFACE\n");
    try std.testing.expect(n > 10);
    try std.testing.expectEqualStrings(try std.fmt.allocPrint(t.cx.arena.allocator(), "curved_face; xt faces as {d} 3DFACE", .{n}), r.detail.?);
    try std.testing.expectEqual(@as(usize, 0), TestComplete.count(t.ent.written(), "\n3DSOLID\n"));
    // The faces reach the bulge of the +x side, within the 0.1 mm face tolerance.
    var bb = t.cx.bbox;
    try headerExtents(std.testing.allocator, t.cx.blocks.items, t.ext.prims.items, t.cx.placements.items, t.cx.place_off.items, &bb, t.cx.ins_bbox, null);
    for (bb, [4]f64{ -10, -10, 11, 10 }) |got, want| try std.testing.expectApproxEqAbs(want, got, main.acis_off_face_tol);
}

test "complete export: with --vw-acis=0 a body whose B-surface faces are all refused and whose XT faces decline keeps its edges and names the XT reason" {
    // Section 13 holds both rings twice, so the B-surface mesher refuses both caps. The XT
    // mesher declines the band, a whole ring of the cylinder, and the spline writer declines
    // the body, so nothing is written and the row is the one before the XT attempt plus its
    // reason.
    var tc = try testBSurfCylinder(10, 20, 16);
    defer tc.deinit();
    var c = TestCensus.init();
    defer c.deinit();
    c.acis = false;
    _ = try c.layer(1, 1);
    const flip: [4]bool = @splat(false);
    const owner = try testCurvedStream(&c.s, tc.body, &.{ 0, 0, 1, 1 }, &flip, &.{});
    try c.s.end();
    try c.finish(16, &.{});
    const t = try TestComplete.runWith(&c, &.{}, mesh_document_entries, .archive, false);
    defer t.deinit();
    const r = t.row(owner).?;
    try std.testing.expectEqual(export_report.Status.omitted, r.status);
    try std.testing.expect(r.representation == null);
    try std.testing.expectEqual(@as(usize, 2), t.diags(.b_surface_refused));
    try std.testing.expect(std.mem.indexOf(u8, r.detail.?, "; xt faces declined: ring_surface") != null);
    try std.testing.expectEqual(@as(usize, 0), TestComplete.count(t.ent.written(), "\n3DFACE\n"));
    try std.testing.expectEqual(@as(usize, 0), TestComplete.count(t.ent.written(), "\n3DSOLID\n"));
}

/// `testCylinder` with both caps on bilinear B_SURFACE squares of side 4 r. The band stays a
/// cylinder, so `readCsg` declines the body as `curved_face`.
fn testBSurfCylinder(r: f64, h: f64, n: usize) !TestCurved {
    const tc = try testCylinder(testRot(2, 0), .{ 0, 0, 0 }, .{ 0, 0, 0 }, r, h, n);
    const fs: []TestBody.Face = @constCast(tc.body.f);
    for (fs[0..2]) |*f| {
        const s = f.s.plane;
        f.s = .{ .bplane = .{ .p = s.p, .n = s.n, .x = s.x, .half = 2 * r } };
    }
    return tc;
}

/// `testBSurfCylinder` whose top cap is a square of side 3 r with the top ring as its hole.
/// Four LINE edges bound the square. A plane lid face holds their other fins. `hole_fwd`
/// is the sense of the top cap fin on the ring. The ring record runs counter-clockwise seen
/// from +z, so the hole runs clockwise with `hole_fwd` false.
fn testBSurfWasher(r: f64, h: f64, n: usize, hole_fwd: bool) !TestCurved {
    var tc = try testBSurfCylinder(r, h, n);
    const a = tc.arena.allocator();
    const s = 1.5 * r;
    const v = try a.dupe([3]f64, &.{ .{ -s, -s, h }, .{ s, -s, h }, .{ s, s, h }, .{ -s, s, h } });
    var e = try a.alloc(TestBody.BodyEdge, 6);
    e[0] = tc.body.e[0];
    e[1] = tc.body.e[1];
    for (0..4) |i| {
        const j = (i + 1) % 4;
        e[2 + i] = .{ .curve = .line, .a = i, .b = j, .pts = try a.dupe([3]f64, &.{ v[i], v[j] }) };
    }
    const U = TestBody.Use;
    const z = [3]f64{ 0, 0, 1 };
    const x = [3]f64{ 1, 0, 0 };
    const f = try a.dupe(TestBody.Face, tc.body.f);
    f[1].loops = try a.dupe([]const U, &.{
        try a.dupe(U, &.{ .{ .e = 2, .fwd = true }, .{ .e = 3, .fwd = true }, .{ .e = 4, .fwd = true }, .{ .e = 5, .fwd = true } }),
        try a.dupe(U, &.{.{ .e = 1, .fwd = hole_fwd }}),
    });
    f[2].loops = try a.dupe([]const U, &.{ f[2].loops[0], try a.dupe(U, &.{.{ .e = 1, .fwd = !hole_fwd }}) });
    const lid = TestBody.Face{ .s = .{ .plane = .{ .p = .{ 0, 0, h }, .n = z, .x = x } }, .sense = '-', .loops = try a.dupe([]const U, &.{
        try a.dupe(U, &.{ .{ .e = 5, .fwd = false }, .{ .e = 4, .fwd = false }, .{ .e = 3, .fwd = false }, .{ .e = 2, .fwd = false } }),
    }) };
    var all = try a.alloc(TestBody.Face, 4);
    @memcpy(all[0..3], f);
    all[3] = lid;
    tc.body = .{ .v = v, .e = e, .f = all, .t = tc.body.t };
    return tc;
}

/// The complete export of a layer that holds the CSG owner of `body` with section 13 in
/// `order`.
fn testBSurfExport(c: *TestCensus, body: TestBody, order: []const usize) !struct { *TestComplete, usize } {
    _ = try c.layer(1, 1);
    const flip: [8]bool = @splat(false);
    const owner = try testCurvedStream(&c.s, body, order, flip[0..order.len], &.{});
    try c.s.end();
    try c.finish(16, &.{});
    return .{ try TestComplete.run(c), owner };
}

/// The `b_surface_refused` details of `t` joined by newlines.
fn testBSurfRefused(a: Allocator, t: *const TestComplete) ![]u8 {
    var out: std.ArrayList(u8) = .empty;
    for (t.cx.diags.items) |d| if (d.code == .b_surface_refused) {
        try out.appendSlice(a, d.detail.?);
        try out.append(a, '\n');
    };
    return out.toOwnedSlice(a);
}

test "next wiring: B-surface caps mesh through bspline_assoc and the row names the proved bound, loop distance and dropped triangles" {
    var tc = try testBSurfCylinder(10, 20, 16);
    defer tc.deinit();
    var c = TestCensus.init();
    defer c.deinit();
    const t, const owner = try testBSurfExport(&c, tc.body, &.{ 0, 1 });
    defer t.deinit();
    const r = t.row(owner).?;
    try std.testing.expectEqual(export_report.Status.fallback, r.status);
    try std.testing.expectEqualStrings("wire+surface_mesh", r.representation.?);
    try testStarts(r.detail, "curved_face; b_surface faces 2 of 2 meshed with 32 points, deviation ");
    // Both caps are flat. `Mesh.proved` is 0 and the 16-gon loops lie on the surface.
    try std.testing.expect(std.mem.endsWith(u8, r.detail.?, " 0 faces over the point budget and 1 other faces as wire. proved bound 0.000e0 mm, loop distance 5.617e-15 mm, dropped 0 zero-area triangles"));
    try std.testing.expectEqual(@as(usize, 2), t.cx.c.surface_faces);
    try std.testing.expectEqual(@as(usize, 0), t.diags(.b_surface_refused));
    try std.testing.expectEqual(@as(usize, 2), TestComplete.count(t.ent.written(), "AcDbPolyFaceMesh\n"));
}

test "complete export: a meshed B-surface owner in a definition placed twice carries the world occurrences of that definition" {
    var tc = try testBSurfCylinder(10, 20, 16);
    defer tc.deinit();
    var c = TestCensus.init();
    defer c.deinit();
    const flip: [8]bool = @splat(false);
    _ = try c.layer(1, 1);
    const top = try testCurvedStream(&c.s, tc.body, &.{ 0, 1 }, flip[0..2], &.{});
    _ = try testCompleteInst(&c, 10, test_identity, .{ 100, 0, 0 });
    // The second INSERT mirrors y and doubles it.
    _ = try testCompleteInst(&c, 10, .{ 1, 0, 0, 0, -2, 0, 0, 0, 1 }, .{ 300, 0, 0 });
    try c.s.end();
    _ = try c.container(16, 10);
    const inner = try testCurvedStream(&c.s, tc.body, &.{ 0, 1 }, flip[0..2], &.{});
    try c.s.end();
    try c.finish(64, &.{});
    const t = try TestComplete.run(&c);
    defer t.deinit();
    const World = export_report.World;
    for ([_]usize{ top, inner }) |off| {
        const r = t.row(off).?;
        try std.testing.expectEqualStrings("wire+surface_mesh", r.representation.?);
        // The cap meshes take a sampled bound. The row deviation is the note value and the note
        // keeps the sampled kind.
        const at = std.mem.indexOf(u8, r.detail.?, ", deviation ").? + ", deviation ".len;
        const end = std.mem.indexOfPos(u8, r.detail.?, at, " mm sampled. ").?;
        try std.testing.expectApproxEqAbs(try std.fmt.parseFloat(f64, r.detail.?[at..end]), r.deviation.?, 5e-4 * r.deviation.? + 1e-300);
        try std.testing.expectApproxEqRel(@sqrt(3.0) * 0.5e-6, r.rounding.?, 1e-15);
    }
    try std.testing.expectEqualDeep(@as(?World, model_world), t.row(top).?.world);
    const r = t.row(inner).?;
    try std.testing.expect(r.block != null);
    try std.testing.expectEqual(@as(u64, 2), r.placements);
    try std.testing.expectEqualDeep(@as(?World, .{ .scale_min = 1, .scale_max = 2, .bound = .composite, .mirrored = 1, .nonuniform = 1, .classes = &.{
        .{ .count = 1, .mirrored = false, .scale_min = 1, .scale_max = 1 },
        .{ .count = 1, .mirrored = true, .scale_min = 1, .scale_max = 2 },
    } }), r.world);
    try std.testing.expectEqual(@as(usize, 2), TestComplete.count(t.blks.written(), "AcDbPolyFaceMesh\n"));
}

test "next wiring: a hole ring keeps its fin sense through bspline_assoc, and the reversed fin refuses the face with trim_orientation" {
    const a = std.testing.allocator;
    for ([_]bool{ false, true }) |hole_fwd| {
        var tc = try testBSurfWasher(10, 20, 16, hole_fwd);
        defer tc.deinit();
        var c = TestCensus.init();
        defer c.deinit();
        const t, const owner = try testBSurfExport(&c, tc.body, &.{ 0, 1, 2, 3, 4, 5 });
        defer t.deinit();
        const r = t.row(owner).?;
        const refused = try testBSurfRefused(a, t);
        defer a.free(refused);
        if (!hole_fwd) {
            // The bottom disk and the square minus the 16-gon.
            try testStarts(r.detail, "curved_face; b_surface faces 2 of 2 meshed with ");
            try std.testing.expectEqualStrings("", refused);
        } else {
            try testStarts(r.detail, "curved_face; b_surface faces 1 of 2 meshed with ");
            const want = try std.fmt.allocPrint(a, "XT face {d}: trim_orientation\n", .{4});
            defer a.free(want);
            try std.testing.expectEqualStrings(want, refused);
        }
        try std.testing.expect(std.mem.indexOf(u8, r.detail.?, " 2 other faces as wire") != null);
    }
}

test "next wiring: two section 13 records on one ring refuse that cap with trim_ambiguous and keep the other cap" {
    const a = std.testing.allocator;
    var tc = try testBSurfCylinder(10, 20, 16);
    defer tc.deinit();
    var c = TestCensus.init();
    defer c.deinit();
    const t, const owner = try testBSurfExport(&c, tc.body, &.{ 0, 1, 1 });
    defer t.deinit();
    const r = t.row(owner).?;
    try testStarts(r.detail, "curved_face; b_surface faces 1 of 2 meshed with 16 points, deviation ");
    const refused = try testBSurfRefused(a, t);
    defer a.free(refused);
    try std.testing.expectEqualStrings("XT face 4: trim_ambiguous\n", refused);
    for (t.cx.diags.items) |d| if (d.code == .b_surface_refused) try std.testing.expectEqual(export_report.Reason.missing_topology, d.reason.?);
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(t.ent.written(), "AcDbPolyFaceMesh\n"));
}

test "next wiring: a td111 outside the run of its td113 refuses the td113 with trim_identity" {
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    const st = try testTrimmedFlat(&c, 0x200, &test_unit2);
    try c.s.end();
    _ = try c.layer(1, 2);
    // A td111 after the td0 that carries the confirmed address 0x200 is `detached`.
    _ = try testNurbsCurve(&c, 0x200, &test_uv_loop);
    try c.s.end();
    try c.finish(16, &.{});
    const t = try TestComplete.run(&c);
    defer t.deinit();
    const r = t.row(st[0]).?;
    try std.testing.expectEqual(export_report.Status.omitted, r.status);
    try std.testing.expectEqual(export_report.Reason.missing_topology, r.reason.?);
    try std.testing.expectEqualStrings("td113 trim_identity", r.detail.?);
    try std.testing.expectEqual(@as(?f64, null), r.deviation);
    const tr = t.row(st[1]).?;
    try std.testing.expectEqual(export_report.Status.omitted, tr.status);
    var want_buf: [64]u8 = undefined;
    try std.testing.expectEqualStrings(try std.fmt.bufPrint(&want_buf, "trim of td113 {d}: target omitted. td113 trim_identity", .{st[0]}), tr.detail.?);
    try std.testing.expectEqual(@as(usize, 0), TestComplete.count(t.ent.written(), "AcDbPolyFaceMesh\n"));
}

/// The value of group `code` after offset `from` in the DXF text `text`.
fn testGroupValue(text: []const u8, from: usize, code: []const u8) !f64 {
    var lines = std.mem.splitScalar(u8, text[from..], '\n');
    while (lines.next()) |l| {
        const val = lines.next() orelse break;
        if (std.mem.eql(u8, l, code)) return std.fmt.parseFloat(f64, val);
    }
    return error.TestUnexpectedResult;
}

/// A td13 at the cursor with `unsupported_nodes` fields. The box spans x -50 to 50 and
/// y -20 to 20. `dy` and `dx` are the corner diameters.
pub fn testRbox(c: *TestCensus, dy: f64, dx: f64) !usize {
    const rb = try c.s.node(unsup_nodes.rbox_size, unsup_nodes.rbox_type);
    for ([_]struct { usize, f64 }{
        .{ 104, 20 }, .{ 112, -50 }, .{ 120, -20 }, .{ 128, 50 }, .{ 140, -20 }, .{ 148, -50 },
        .{ 156, 0 },  .{ 164, 1 },   .{ 172, 100 }, .{ 180, 40 }, .{ 188, dy },  .{ 196, dx },
    }) |f| c.s.put(rb + f[0], f[1]);
    return rb;
}

test "complete export: a rounded rectangle with a dash style writes its SPLINE with the line type, on a layer and in a block" {
    const gpa = std.testing.allocator;
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    _ = try testCompleteInst(&c, 10, test_identity, .{ 0, 0, 0 });
    const model = try testRbox(&c, 10, 30);
    try c.s.end();
    _ = try c.container(16, 10);
    const inner = try testRbox(&c, 10, 30);
    try c.s.end();
    try c.finish(16, &.{});
    for ([_]usize{ model, inner }) |o| std.mem.writeInt(i32, c.s.buf.items[o + 0x50 ..][0..4], -9, .little);
    var classes = std.AutoHashMap(u16, usize).init(gpa);
    defer classes.deinit();
    var lt = main.LineTypes{ .by_ref = std.AutoHashMap(u16, main.LineType).init(gpa), .classes = &classes, .class_layers = false, .ltscale = 1 };
    defer lt.by_ref.deinit();
    try lt.by_ref.put(9, main.LineType.named("Rosetta-Dash", 5.588, 0));
    main.line_types = &lt;
    defer main.line_types = null;
    const t = try TestComplete.run(&c);
    defer t.deinit();
    // The model-space SPLINE (plan2d) and the block's SPLINE (emitRoundedRect) both name it.
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(t.ent.written(), "0\nSPLINE\n"));
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(t.ent.written(), "\n6\nRosetta-Dash\n"));
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(t.blks.written(), "\n6\nRosetta-Dash\n"));
    try std.testing.expect(main.cur_ltype == null);
}

test "next wiring: a td9 POINT in a block lands on p M + k t through the INSERT, and a td13 writes the native-knot SPLINE" {
    const a = std.testing.allocator;
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    // A 90 degree turn about z with scale 2.
    const m = [9]f64{ 0, 2, 0, -2, 0, 0, 0, 0, 2 };
    const tr = [3]f64{ 1000, 2000, 300 };
    _ = try testCompleteInst(&c, 10, m, tr);
    const rb = try testRbox(&c, 10, 30);
    const bad = try testRbox(&c, 20, 0);
    try c.s.end();
    const def = try c.container(16, 10);
    const pt = try c.s.node(unsup_nodes.locus_size, unsup_nodes.locus_type);
    const p = [3]f64{ 7907.7, 12297.5, 2650 };
    for (p, 0..) |q, i| c.s.put(pt + unsup_nodes.locus_xyz_at + 8 * i, q);
    // The block also holds a td13, so it draws and the INSERT is written.
    _ = try testRbox(&c, 10, 30);
    try c.s.end();
    try c.finish(16, &.{});
    const t = try TestComplete.run(&c);
    defer t.deinit();
    const ent = t.ent.written();
    const blk = t.blks.written();

    // The POINT keeps the stored xyz in the block. The INSERT carries the placement.
    const at_pt = std.mem.indexOf(u8, blk, "0\nPOINT\n") orelse return error.TestUnexpectedResult;
    var q: [3]f64 = undefined;
    for (&q, [_][]const u8{ "10", "20", "30" }) |*v, code| v.* = try testGroupValue(blk, at_pt, code);
    for (p, q) |x, y| try std.testing.expectApproxEqAbs(x, y, 1e-6);
    const xd = try std.fmt.allocPrint(a, "1001\nVWX_SOURCE\n1071\n{d}\n1070\n9\n1071\n{d}\n1071\n0\n1071\n{d}\n", .{ pt, t.cx.tree.by_off.get(pt).?, def });
    defer a.free(xd);
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(blk, xd));
    const at_ins = std.mem.indexOf(u8, ent, "0\nINSERT\n") orelse return error.TestUnexpectedResult;
    const ins = [3]f64{ try testGroupValue(ent, at_ins, "10"), try testGroupValue(ent, at_ins, "20"), try testGroupValue(ent, at_ins, "30") };
    const sx = try testGroupValue(ent, at_ins, "41");
    const sz = try testGroupValue(ent, at_ins, "43");
    const rot = std.math.degreesToRadians(try testGroupValue(ent, at_ins, "50"));
    const world = [3]f64{
        ins[0] + sx * (q[0] * @cos(rot) - q[1] * @sin(rot)),
        ins[1] + sx * (q[0] * @sin(rot) + q[1] * @cos(rot)),
        ins[2] + sz * q[2],
    };
    const native = testPlace(m, tr, p);
    for (native, world) |x, y| try std.testing.expectApproxEqAbs(x, y, 1e-6);

    // The model-space td13 SPLINE uses `unsupported_nodes.native_knots` and the native net.
    const at_sp = std.mem.indexOf(u8, ent, "0\nSPLINE\n") orelse return error.TestUnexpectedResult;
    try std.testing.expect(std.mem.indexOf(u8, ent[at_sp..], "\n70\n11\n71\n2\n72\n21\n73\n18\n") != null);
    var lines = std.mem.splitScalar(u8, ent[at_sp..], '\n');
    var knots: std.ArrayList(f64) = .empty;
    defer knots.deinit(a);
    var ctrl: std.ArrayList(f64) = .empty;
    defer ctrl.deinit(a);
    while (lines.next()) |code| {
        const val = lines.next() orelse break;
        if (std.mem.eql(u8, code, "1001")) break;
        if (std.mem.eql(u8, code, "40")) try knots.append(a, try std.fmt.parseFloat(f64, val));
        if (std.mem.eql(u8, code, "10") or std.mem.eql(u8, code, "20")) try ctrl.append(a, try std.fmt.parseFloat(f64, val));
    }
    try std.testing.expectEqualSlices(f64, &unsup_nodes.native_knots, knots.items);
    const net = unsup_nodes.decodeAt(c.s.buf.items, rb, .{}).rounded_rect.nativeNet();
    try std.testing.expectEqual(2 * net.len, ctrl.items.len);
    for (net, 0..) |n, i| for (0..2) |j| try std.testing.expectApproxEqAbs(n[j], ctrl.items[2 * i + j], 1e-9);
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(ent, "0\nSPLINE\n"));
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(blk, "0\nSPLINE\n"));

    // A td13 that unsupported_nodes refuses keeps its graphic row with the refusal.
    const r = t.row(bad).?;
    try std.testing.expectEqual(export_report.Reason.missing_dxf_mapping, r.reason.?);
    try std.testing.expect(std.mem.endsWith(u8, r.detail.?, ". unsupported_nodes box_corner_unverified +196"));
    try std.testing.expectEqual(@as(?export_report.Row, null), t.row(rb));
    try std.testing.expectEqual(@as(?export_report.Row, null), t.row(pt));
}

/// A td9 at the cursor that `unsupported_nodes` decodes to the point `p`.
fn testLocus(c: *TestCensus, p: [3]f64) !usize {
    const pt = try c.s.node(unsup_nodes.locus_size, unsup_nodes.locus_type);
    for (p, 0..) |q, i| c.s.put(pt + unsup_nodes.locus_xyz_at + 8 * i, q);
    return pt;
}

test "complete export: a td9 POINT on a design layer grows the z range of the extent" {
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    _ = try testLocus(&c, .{ 10, 20, 13.25 });
    try c.s.end();
    try c.finish(16, &.{});
    const t = try TestComplete.run(&c);
    defer t.deinit();
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(t.ent.written(), "0\nPOINT\n"));
    try std.testing.expectEqual([2]f64{ 13.25, 13.25 }, t.cx.zr);
}

test "complete export: an object of a hidden design layer leaves the z range of the extent alone" {
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    _ = try testLocus(&c, .{ 10, 20, 5 });
    try c.s.end();
    const hid = try c.layer(1, 2);
    std.mem.writeInt(i16, c.s.buf.items[hid + layer_hidden_at ..][0..2], -1, .little);
    _ = try testLocus(&c, .{ 10, 20, 13.25 });
    _ = try c.box();
    try c.s.end();
    try c.finish(16, &.{});
    const t = try TestComplete.run(&c);
    defer t.deinit();
    try std.testing.expectEqual(@as(usize, 2), TestComplete.count(t.ent.written(), "0\nPOINT\n"));
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(t.ent.written(), "0\n3DSOLID\n"));
    try std.testing.expectEqual([2]f64{ 5, 5 }, t.cx.zr);
}

test "complete export: a definition whose only graphic is a decoded td9 keeps its INSERTs and its POINT, and a refused td9 or an empty target stays empty_target" {
    const a = std.testing.allocator;
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    // Definition 10 is placed twice directly and once through definition 11.
    _ = try testCompleteInst(&c, 10, test_identity, .{ 100, 0, 0 });
    _ = try testCompleteInst(&c, 10, test_identity, .{ 200, 0, 0 });
    _ = try testCompleteInst(&c, 11, test_identity, .{ 0, 300, 0 });
    const ins12 = try testCompleteInst(&c, 12, test_identity, .{ 0, 0, 0 });
    const ins13 = try testCompleteInst(&c, 13, test_identity, .{ 0, 0, 0 });
    _ = try testCompleteInst(&c, 15, test_identity, .{ 0, 0, 0 });
    try c.s.end();
    const hid = try c.layer(1, 2);
    std.mem.writeInt(i16, c.s.buf.items[hid + layer_hidden_at ..][0..2], -1, .little);
    _ = try testCompleteInst(&c, 14, test_identity, .{ 0, 0, 0 });
    try c.s.end();
    const d10 = try c.container(16, 10);
    const p10 = try testLocus(&c, .{ 1.5, -2.25, 3 });
    try c.s.end();
    _ = try c.container(16, 11);
    _ = try testCompleteInst(&c, 10, test_identity, .{ 7, 0, 0 });
    try c.s.end();
    // Definition 12 holds a td9 in a plane frame, which `unsupported_nodes` refuses.
    const d12 = try c.container(16, 12);
    const p12 = try testLocus(&c, .{ 1, 1, 1 });
    c.s.buf.items[p12 + unsup_nodes.frame_flag_at] = 0x80;
    try c.s.end();
    const d13 = try c.container(16, 13);
    try c.s.end();
    const d14 = try c.container(16, 14);
    const p14 = try testLocus(&c, .{ 4, 5, 6 });
    try c.s.end();
    // Definition 15 holds 3D, so its walk is hybrid. Its td9 POINT is a design entity.
    const d15 = try c.container(16, 15);
    _ = try c.box();
    const p15 = try testLocus(&c, .{ 8, 9, 10 });
    try c.s.end();
    try c.finish(24, &.{});
    const t = try TestComplete.run(&c);
    defer t.deinit();
    const ent = t.ent.written();
    const blk = t.blks.written();

    // Model space places 10 twice, 11, 14 and 15. Block 11 places 10 once.
    try std.testing.expectEqual(@as(usize, 5), TestComplete.count(ent, "0\nINSERT\n"));
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(blk, "0\nINSERT\n"));
    try std.testing.expectEqual(@as(usize, 0), TestComplete.count(ent, "0\nPOINT\n"));
    try std.testing.expectEqual(@as(usize, 3), TestComplete.count(blk, "0\nPOINT\n"));
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(blk, "\n10\n1.500000\n20\n-2.250000\n30\n3.000000\n"));
    for ([_]struct { usize, usize }{ .{ p10, d10 }, .{ p14, d14 }, .{ p15, d15 } }) |x| {
        const xd = try std.fmt.allocPrint(a, "1001\nVWX_SOURCE\n1071\n{d}\n1070\n9\n1071\n{d}\n1071\n0\n1071\n{d}\n", .{ x[0], t.cx.tree.by_off.get(x[0]).?, x[1] });
        defer a.free(xd);
        try std.testing.expectEqual(@as(usize, 1), TestComplete.count(blk, xd));
    }
    // Block A is definition 10, B is 11, E is 14 and F is 15. Definitions 12 and 13 write no
    // BLOCK. A name in the block text is a BLOCK header or the INSERT in block B.
    try std.testing.expectEqual(@as(usize, 4), TestComplete.count(blk, "0\nBLOCK\n"));
    for ([_]struct { []const u8, usize, usize }{
        .{ "\n2\nVW_BLOCK_A000\n", 2, 2 },
        .{ "\n2\nVW_BLOCK_B000\n", 1, 1 },
        .{ "\n2\nVW_BLOCK_C000\n", 0, 0 },
        .{ "\n2\nVW_BLOCK_D000\n", 0, 0 },
        .{ "\n2\nVW_BLOCK_E000\n", 1, 1 },
        .{ "\n2\nVW_BLOCK_F000\n", 1, 1 },
    }) |x| {
        try std.testing.expectEqual(x[1], TestComplete.count(ent, x[0]));
        try std.testing.expectEqual(x[2], TestComplete.count(blk, x[0]));
    }
    // The INSERT from the hidden layer is on the off layer. The other INSERTs are not.
    const at_e = std.mem.indexOf(u8, ent, "\n2\nVW_BLOCK_E000\n").?;
    const e_start = std.mem.lastIndexOf(u8, ent[0..at_e], "0\nINSERT\n").?;
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(ent[e_start..at_e], "\n8\nL (hidden)\n"));
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(ent, "\n8\nL (hidden)\n"));
    try std.testing.expectEqual(@as(usize, 0), TestComplete.count(ent, "\n60\n1\n"));

    // Only the refused td9 and the empty definition are empty targets.
    try std.testing.expectEqual(@as(usize, 2), t.diags(.empty_target));
    try std.testing.expectEqual(@as(usize, 2), t.cx.c.empty_targets);
    for ([_]struct { usize, usize, []const u8 }{
        .{ ins12, d12, "unsupported_graphic td9:1" },
        .{ ins13, d13, "records_only" },
    }) |x| {
        const d = try testCompleteDiag(t, .empty_target, x[0]);
        const want = try std.fmt.allocPrint(a, "target {d} td16: {s}", .{ x[1], x[2] });
        defer a.free(want);
        try std.testing.expectEqualStrings(want, d.detail.?);
    }
    const r12 = try testCompleteDiag(t, .unsupported_graphic, p12);
    try std.testing.expect(std.mem.endsWith(u8, r12.detail.?, ". unsupported_nodes plane_frame +53"));
}

/// A td113 at the cursor with owner `owner`, the `n[0]` by `n[1]` net `h` with v fastest,
/// degrees `d` and knots `ku` and `kv`. The layout is that of `nurbs_nodes.decodeSurface`.
fn testNurbsSurface(c: *TestCensus, owner: u64, n: [2]u32, d: [2]u32, h: []const [4]f64, ku: []const f64, kv: []const f64) !usize {
    const off = try c.s.node(nurbs_nodes.net_at + 24 + 32 * h.len + 8 * (ku.len + kv.len), nurbs_nodes.surface_type);
    const b = c.s.buf.items;
    std.mem.writeInt(u64, b[off + nurbs_nodes.owner_at ..][0..8], owner, .little);
    std.mem.writeInt(i32, b[off + 140 ..][0..4], -1, .little);
    for ([_]u32{ n[0], n[1], @intCast(ku.len), @intCast(kv.len), d[0], d[1] }, 0..) |x, i| std.mem.writeInt(u32, b[off + nurbs_nodes.net_at + 4 * i ..][0..4], x, .little);
    var at = off + nurbs_nodes.net_at + 24;
    for (h) |q| for (q) |x| {
        c.s.put(at, x);
        at += 8;
    };
    for ([2][]const f64{ ku, kv }) |ks| for (ks) |x| {
        c.s.put(at, x);
        at += 8;
    };
    return off;
}

/// One td111 piece: degree, homogeneous points and knots.
const TestPiece = struct { degree: u32, h: []const [4]f64, knots: []const f64 };

/// A td111 at the cursor with owner `owner` and `pieces`, as `nurbs_nodes.decodeCurve` reads it.
fn testNurbsCurve(c: *TestCensus, owner: u64, pieces: []const TestPiece) !usize {
    var size: usize = nurbs_nodes.piece_count_at + 4;
    for (pieces) |p| size += 16 + 32 * p.h.len + 8 * p.knots.len;
    const off = try c.s.node(size, nurbs_nodes.curve_type);
    const b = c.s.buf.items;
    std.mem.writeInt(u64, b[off + nurbs_nodes.owner_at ..][0..8], owner, .little);
    std.mem.writeInt(u32, b[off + nurbs_nodes.piece_count_at ..][0..4], @intCast(pieces.len), .little);
    var at = off + nurbs_nodes.piece_count_at + 4;
    for (pieces) |p| {
        for ([_]u32{ @intCast(p.h.len), @intCast(p.knots.len), p.degree, 0 }) |x| {
            std.mem.writeInt(u32, b[at..][0..4], x, .little);
            at += 4;
        }
        for (p.h) |q| for (q) |x| {
            c.s.put(at, x);
            at += 8;
        };
        for (p.knots) |x| {
            c.s.put(at, x);
            at += 8;
        }
    }
    return off;
}

/// A td76 record with owner `owner` and the tag `tag` at +86.
fn testNurbsTagged(c: *TestCensus, owner: u64, tag: *const [4]u8) !usize {
    const off = try c.s.node(120, nurbs_nodes.tagged_type);
    const b = c.s.buf.items;
    std.mem.writeInt(u64, b[off + nurbs_nodes.owner_at ..][0..8], owner, .little);
    @memcpy(b[off + 80 ..][0..4], "TDMD");
    @memcpy(b[off + 86 ..][0..4], tag);
    return off;
}

pub const test_unit2 = [_]f64{ 0, 0, 1, 1 };

/// A skewed planar parallelogram, as in src/nurbs_nodes.zig.
const test_flat_h = [_][4]f64{ .{ 100, 200, 10, 1 }, .{ 103, 230, 50, 1 }, .{ 160, 205, 12, 1 }, .{ 163, 235, 52, 1 } };

/// A parabolic cylinder 80 mm long in u and 100 mm wide in v that rises 15 mm.
const test_curved_h = [_][4]f64{ .{ 0, 0, 0, 1 }, .{ 0, 50, 30, 1 }, .{ 0, 100, 0, 1 }, .{ 80, 0, 0, 1 }, .{ 80, 50, 30, 1 }, .{ 80, 100, 0, 1 } };

const test_quad_k = [_]f64{ 0, 0, 0, 1, 1, 1 };

/// A rational quadratic arc and a line, as in src/nurbs_nodes.zig.
const test_arc_h = [_][4]f64{ .{ 10, 20, 30, 1 }, .{ 0.5 * 40, 0.5 * 90, 0.5 * 10, 0.5 }, .{ 70, 25, -5, 1 } };

const test_arc_k = [_]f64{ 0, 0, 0, 2, 2, 2 };

const test_line_h = [_][4]f64{ .{ 70, 25, -5, 1 }, .{ 71, 26, -3, 1 } };

fn testUvSeg(p: [2]f64, q: [2]f64) [2][4]f64 {
    return .{ .{ p[0], p[1], 0, 1 }, .{ q[0], q[1], 0, 1 } };
}

const test_uv_box = [4][2][4]f64{ testUvSeg(.{ 0, 0 }, .{ 1, 0 }), testUvSeg(.{ 1, 0 }, .{ 1, 1 }), testUvSeg(.{ 1, 1 }, .{ 0, 1 }), testUvSeg(.{ 0, 1 }, .{ 0, 0 }) };

const test_uv_loop = [4]TestPiece{
    .{ .degree = 1, .h = &test_uv_box[0], .knots = &test_unit2 },
    .{ .degree = 1, .h = &test_uv_box[1], .knots = &test_unit2 },
    .{ .degree = 1, .h = &test_uv_box[2], .knots = &test_unit2 },
    .{ .degree = 1, .h = &test_uv_box[3], .knots = &test_unit2 },
};

/// The flat td113 with its sncb and ttwr records, a trim td111 around the full parameter
/// rectangle and a td114 cache. The records carry owner `addr`. Returns the td113 and the trim.
pub fn testTrimmedFlat(c: *TestCensus, addr: u64, ku: []const f64) ![2]usize {
    const s = try testNurbsSurface(c, 0, .{ 2, 2 }, .{ 1, 1 }, &test_flat_h, ku, &test_unit2);
    _ = try testNurbsTagged(c, addr, "sncb");
    _ = try testNurbsTagged(c, addr, "ttwr");
    const t = try testNurbsCurve(c, addr, &test_uv_loop);
    const k = try c.s.node(100, nurbs_nodes.cache_type);
    std.mem.writeInt(u64, c.s.buf.items[k + nurbs_nodes.owner_at ..][0..8], addr + 1, .little);
    return .{ s, t };
}

fn testStarts(text: ?[]const u8, prefix: []const u8) !void {
    const t = text orelse return error.TestUnexpectedResult;
    if (!std.mem.startsWith(u8, t, prefix)) {
        std.debug.print("expected prefix '{s}', got '{s}'\n", .{ prefix, t });
        return error.TestUnexpectedResult;
    }
}

test "complete export: td113 polyfaces, td111 SPLINEs and trim rows in a layer, a group and a definition placed twice" {
    const a = std.testing.allocator;
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    const st1 = try testTrimmedFlat(&c, 0x200, &test_unit2);
    _ = try c.container(11, 5);
    const s2 = try testNurbsSurface(&c, 0, .{ 2, 3 }, .{ 1, 2 }, &test_curved_h, &test_unit2, &test_quad_k);
    try c.s.end();
    const c1 = try testNurbsCurve(&c, 0, &.{ .{ .degree = 2, .h = &test_arc_h, .knots = &test_arc_k }, .{ .degree = 1, .h = &test_line_h, .knots = &test_unit2 } });
    _ = try testCompleteInst(&c, 10, test_identity, .{ 100, 0, 0 });
    // The second INSERT mirrors y and doubles it.
    _ = try testCompleteInst(&c, 10, .{ 1, 0, 0, 0, -2, 0, 0, 0, 1 }, .{ 300, 0, 0 });
    try c.s.end();
    _ = try c.container(16, 10);
    const st3 = try testTrimmedFlat(&c, 0x400, &test_unit2);
    try c.s.end();
    try c.finish(64, &.{});
    const t = try TestComplete.run(&c);
    defer t.deinit();
    const ent = t.ent.written();
    const blk = t.blks.written();

    const r1 = t.row(st1[0]).?;
    try std.testing.expectEqual(export_report.Status.exact, r1.status);
    try std.testing.expectEqualStrings("surface_mesh", r1.representation.?);
    try testStarts(r1.detail, "td113 full_rectangle rectangle_grid exact ");
    const tr1 = t.row(st1[1]).?;
    try std.testing.expectEqual(export_report.Status.fallback, tr1.status);
    try std.testing.expectEqual(export_report.Reason.missing_dxf_mapping, tr1.reason.?);
    try std.testing.expectEqualStrings("trim_of_surface", tr1.representation.?);
    const want1 = try std.fmt.allocPrint(a, "trim of td113 {d}: {s}", .{ st1[0], r1.detail.? });
    defer a.free(want1);
    try std.testing.expectEqualStrings(want1, tr1.detail.?);

    const r2 = t.row(s2).?;
    try std.testing.expectEqual(export_report.Status.fallback, r2.status);
    try std.testing.expectEqual(export_report.Reason.missing_dxf_mapping, r2.reason.?);
    try testStarts(r2.detail, "td113 untrimmed rectangle_grid sampled deviation=");

    const rc = t.row(c1).?;
    try std.testing.expectEqual(export_report.Status.exact, rc.status);
    try std.testing.expectEqualStrings("spline", rc.representation.?);
    try std.testing.expectEqualStrings("td111 pieces=2", rc.detail.?);

    // The definition holds one polyface and two INSERTs place it. The trim follows.
    const r3 = t.row(st3[0]).?;
    try std.testing.expect(r3.block != null);
    try std.testing.expectEqual(@as(u64, 2), r3.placements);
    const tr3 = t.row(st3[1]).?;
    try std.testing.expectEqual(export_report.Status.fallback, tr3.status);
    try std.testing.expectEqual(@as(u64, 2), tr3.placements);
    const World = export_report.World;
    try std.testing.expectEqualDeep(@as(?World, .{ .scale_min = 1, .scale_max = 2, .bound = .composite, .mirrored = 1, .nonuniform = 1, .classes = &.{
        .{ .count = 1, .mirrored = false, .scale_min = 1, .scale_max = 1 },
        .{ .count = 1, .mirrored = true, .scale_min = 1, .scale_max = 2 },
    } }), r3.world);
    try std.testing.expectApproxEqRel(@sqrt(3.0) * 0.5e-6, r3.rounding.?, 1e-15);
    try std.testing.expectEqual(r3.deviation, tr3.deviation);
    try std.testing.expectEqualDeep(r3.world, tr3.world);
    // Model-space rows and the rows of the group block, placed once at the origin, have the
    // identity occurrence.
    try std.testing.expectEqualDeep(@as(?World, model_world), r1.world);
    try std.testing.expectEqualDeep(@as(?World, model_world), r2.world);
    try std.testing.expect(r2.deviation.? > 0);
    try std.testing.expectEqual(@as(?World, null), rc.world);

    // The trims write no entity. The standalone td111 writes one SPLINE per piece.
    try std.testing.expectEqual(@as(usize, 2), TestComplete.count(ent, "\nSPLINE\n"));
    try std.testing.expectEqual(@as(usize, 0), TestComplete.count(blk, "\nSPLINE\n"));
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(ent, "AcDbPolyFaceMesh\n"));
    try std.testing.expectEqual(@as(usize, 2), TestComplete.count(blk, "AcDbPolyFaceMesh\n"));
    try std.testing.expectEqual(@as(usize, 3), TestComplete.count(ent, "\nINSERT\n"));
}

test "complete export: with --vw-acis=0 a td113 surface meshes within 0.1 mm, and the default export within 0.01 mm" {
    // The parabolic net rises 30 units over 100, so a 0.1 mm mesh sags past 0.01 mm.
    var dev: [2]f64 = undefined;
    for ([_]bool{ true, false }, 0..) |acis, i| {
        var c = TestCensus.init();
        defer c.deinit();
        c.acis = acis;
        _ = try c.layer(1, 1);
        const s = try testNurbsSurface(&c, 0, .{ 2, 3 }, .{ 1, 2 }, &test_curved_h, &test_unit2, &test_quad_k);
        try c.finish(64, &.{});
        const t = try TestComplete.run(&c);
        defer t.deinit();
        try std.testing.expectEqual(main.faceTol(acis), t.cx.face_tol);
        dev[i] = t.row(s).?.deviation.?;
    }
    try std.testing.expect(dev[0] <= main.bsurf_mesh_tol);
    try std.testing.expect(dev[1] > main.bsurf_mesh_tol);
    try std.testing.expect(dev[1] <= main.acis_off_face_tol);
}

test "complete export: a td113 whose mesh needs more grid points than its budget is written at the last grid, with a mesh_budget row" {
    // The parabolic net rises 3e6 mm over 100, so a 0.01 mm mesh needs more than 16384 points.
    var net = test_curved_h;
    for (&net) |*q| q[2] *= 1e5;
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    const s = try testNurbsSurface(&c, 0, .{ 2, 3 }, .{ 1, 2 }, &net, &test_unit2, &test_quad_k);
    try c.finish(64, &.{});
    const t = try TestComplete.run(&c);
    defer t.deinit();
    const r = t.row(s).?;
    try std.testing.expectEqual(export_report.Status.fallback, r.status);
    try std.testing.expectEqualStrings("surface_mesh", r.representation.?);
    const dev = r.deviation.?;
    try std.testing.expect(dev > t.cx.face_tol);
    try std.testing.expect(TestComplete.count(t.ent.written(), "\nPOLYLINE\n") > 0);
    const at = std.mem.indexOf(u8, r.detail.?, "points=").? + "points=".len;
    var e = at;
    while (e < r.detail.?.len and std.ascii.isDigit(r.detail.?[e])) e += 1;
    const points = try std.fmt.parseInt(usize, r.detail.?[at..e], 10);
    try std.testing.expect(points <= 16384);
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const want = try @import("complete_export.zig").budgetSagDetail(arena.allocator(), t.cx.face_tol, 16384, .face, dev, points);
    try std.testing.expectEqualStrings(want, (try testCompleteDiag(t, .mesh_budget, s)).detail.?);
}

test "complete export: td113 behind a degenerate transform or a 2D component group is unreached" {
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    _ = try testCompleteInst(&c, 30, [_]f64{0} ** 9, .{ 0, 0, 0 });
    _ = try testCompleteInst(&c, 10, test_identity, .{ 0, 0, 0 });
    try c.s.end();
    const d30 = try c.container(16, 30);
    const s30 = try testTrimmedFlat(&c, 0x200, &test_unit2);
    try c.s.end();
    _ = try c.container(16, 10);
    const s10 = try testNurbsSurface(&c, 0, .{ 2, 2 }, .{ 1, 1 }, &test_flat_h, &test_unit2, &test_unit2);
    const cg = try c.container(11, 3);
    c.s.buf.items[cg + 0x2f] = 2;
    _ = try testCompleteInst(&c, 11, test_identity, .{ 0, 0, 0 });
    try c.s.end();
    try c.s.end();
    const d11 = try c.container(16, 11);
    const s11 = try testTrimmedFlat(&c, 0x300, &test_unit2);
    try c.s.end();
    try c.finish(64, &.{});
    const t = try TestComplete.run(&c);
    defer t.deinit();
    for (s30) |o| try testUnreached(t, o, d30, "degenerate_transform");
    for (s11) |o| try testUnreached(t, o, d11, "alternate_2d");
    const r10 = t.row(s10).?;
    try std.testing.expectEqual(export_report.Status.exact, r10.status);
    try std.testing.expectEqual(@as(u64, 1), r10.placements);
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(t.blks.written(), "AcDbPolyFaceMesh\n"));
}

test "complete export: the trims of a refused td113 are omitted with its reason and write no SPLINE" {
    const a = std.testing.allocator;
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    // More than max_trims trim td111 give TrimCount. trimIndex holds none of them.
    const s7 = try testNurbsSurface(&c, 0, .{ 2, 2 }, .{ 1, 1 }, &test_flat_h, &test_unit2, &test_unit2);
    var t7: [nurbs_nodes.max_trims + 1]usize = undefined;
    for (&t7) |*o| o.* = try testNurbsCurve(&c, 0x500, &test_uv_loop);
    try c.s.end();
    _ = try c.layer(1, 2);
    // A trimmed u domain of [0, 2] gives TrimDomainUnverified.
    const s8 = try testTrimmedFlat(&c, 0x600, &[_]f64{ 0, 0, 2, 2 });
    try c.s.end();
    _ = try c.layer(1, 3);
    // A trim and 64 td76 records give RecordLimit.
    const s9 = try testNurbsSurface(&c, 0, .{ 2, 2 }, .{ 1, 1 }, &test_flat_h, &test_unit2, &test_unit2);
    const t9 = try testNurbsCurve(&c, 0x700, &test_uv_loop);
    for (0..64) |_| _ = try testNurbsTagged(&c, 0x700, "xxxx");
    try c.s.end();
    try c.finish(64, &.{});
    const t = try TestComplete.run(&c);
    defer t.deinit();
    const E = struct { usize, []const usize, export_report.Reason, []const u8 };
    for ([_]E{
        .{ s7, &t7, .missing_topology, "td113 trim_count" },
        .{ s8[0], &.{s8[1]}, .missing_topology, "td113 trim_domain_unverified" },
        .{ s9, &.{t9}, .resource_limit, "td113 record_limit: nurbs_nodes.Limits holds 4096 pieces, 65536 points per net and 64 records" },
    }) |x| {
        const r = t.row(x[0]).?;
        try std.testing.expectEqual(export_report.Status.omitted, r.status);
        try std.testing.expectEqual(x[2], r.reason.?);
        try std.testing.expectEqualStrings(x[3], r.detail.?);
        for (x[1]) |o| {
            const tr = t.row(o).?;
            try std.testing.expectEqual(export_report.Status.omitted, tr.status);
            try std.testing.expectEqual(x[2], tr.reason.?);
            const want = try std.fmt.allocPrint(a, "trim of td113 {d}: target omitted. {s}", .{ x[0], x[3] });
            defer a.free(want);
            try std.testing.expectEqualStrings(want, tr.detail.?);
        }
    }
    try std.testing.expectEqual(@as(usize, 2), t.diags(.mesh_budget));
    try std.testing.expectEqual(@as(usize, 0), TestComplete.count(t.ent.written(), "\nSPLINE\n"));
    try std.testing.expectEqual(@as(usize, 0), TestComplete.count(t.ent.written(), "AcDbPolyFaceMesh\n"));
}

/// A cube of side 2 `s` at the origin. Its top face lies on a bilinear B_SURFACE whose
/// corners are the top vertices, and the other faces on planes. Every loop runs
/// counter-clockwise seen from outside.
pub fn testSabBox(s: f64) TestBody {
    const U = TestBody.Use;
    const S = struct {
        pub const v = [8][3]f64{ .{ -1, -1, -1 }, .{ 1, -1, -1 }, .{ 1, 1, -1 }, .{ -1, 1, -1 }, .{ -1, -1, 1 }, .{ 1, -1, 1 }, .{ 1, 1, 1 }, .{ -1, 1, 1 } };
        pub const ends = [12][2]usize{ .{ 0, 1 }, .{ 1, 2 }, .{ 2, 3 }, .{ 3, 0 }, .{ 4, 5 }, .{ 5, 6 }, .{ 6, 7 }, .{ 7, 4 }, .{ 0, 4 }, .{ 1, 5 }, .{ 2, 6 }, .{ 3, 7 } };
        pub const loops = [6][4]U{
            .{ .{ .e = 4, .fwd = true }, .{ .e = 5, .fwd = true }, .{ .e = 6, .fwd = true }, .{ .e = 7, .fwd = true } },
            .{ .{ .e = 3, .fwd = false }, .{ .e = 2, .fwd = false }, .{ .e = 1, .fwd = false }, .{ .e = 0, .fwd = false } },
            .{ .{ .e = 0, .fwd = true }, .{ .e = 9, .fwd = true }, .{ .e = 4, .fwd = false }, .{ .e = 8, .fwd = false } },
            .{ .{ .e = 1, .fwd = true }, .{ .e = 10, .fwd = true }, .{ .e = 5, .fwd = false }, .{ .e = 9, .fwd = false } },
            .{ .{ .e = 2, .fwd = true }, .{ .e = 11, .fwd = true }, .{ .e = 6, .fwd = false }, .{ .e = 10, .fwd = false } },
            .{ .{ .e = 3, .fwd = true }, .{ .e = 8, .fwd = true }, .{ .e = 7, .fwd = false }, .{ .e = 11, .fwd = false } },
        };
        pub var vs: [8][3]f64 = undefined;
        pub var pts: [12][2][3]f64 = undefined;
        pub var es: [12]TestBody.BodyEdge = undefined;
        pub var ls: [6][1][]const U = undefined;
        pub var fs: [6]TestBody.Face = undefined;
    };
    for (&S.vs, S.v) |*q, p| q.* = .{ s * p[0], s * p[1], s * p[2] };
    for (&S.es, &S.pts, S.ends) |*e, *pp, ab| {
        pp.* = .{ S.vs[ab[0]], S.vs[ab[1]] };
        e.* = .{ .curve = .line, .a = ab[0], .b = ab[1], .pts = pp };
    }
    const n = [6][3]f64{ .{ 0, 0, 1 }, .{ 0, 0, -1 }, .{ 0, -1, 0 }, .{ 1, 0, 0 }, .{ 0, 1, 0 }, .{ -1, 0, 0 } };
    const x = [6][3]f64{ .{ 1, 0, 0 }, .{ 1, 0, 0 }, .{ 1, 0, 0 }, .{ 0, 1, 0 }, .{ 1, 0, 0 }, .{ 0, 1, 0 } };
    for (&S.fs, &S.ls, &S.loops, n, x, 0..) |*f, *l, *lp, nn, xx, i| {
        l.* = .{lp};
        const p = [3]f64{ s * nn[0], s * nn[1], s * nn[2] };
        f.* = .{ .s = if (i == 0) .{ .bplane = .{ .p = p, .n = nn, .x = xx, .half = s } } else .{ .plane = .{ .p = p, .n = nn, .x = xx } }, .loops = l };
    }
    return .{ .v = &S.vs, .e = &S.es, .f = &S.fs };
}

/// Two unit cubes 5 apart along x, the second in a second shell.
pub fn testTwoCubes(a: Allocator, cavity: bool) !XtSabBodies {
    const box = testSabBox(1);
    const nv = box.v.len;
    const ne = box.e.len;
    const v = try a.alloc([3]f64, 2 * nv);
    for (box.v, 0..) |p, i| {
        v[i] = p;
        v[nv + i] = add3(p, .{ 5, 0, 0 });
    }
    const e = try a.alloc(TestBody.BodyEdge, 2 * ne);
    for (box.e, 0..) |ed, i| {
        e[i] = ed;
        const pts = try a.alloc([3]f64, ed.pts.len);
        for (ed.pts, pts) |p, *q| q.* = add3(p, .{ 5, 0, 0 });
        e[ne + i] = .{ .curve = ed.curve, .a = ed.a.? + nv, .b = ed.b.? + nv, .pts = pts };
    }
    const f = try a.alloc(TestBody.Face, 2 * box.f.len);
    for (box.f, 0..) |fc, i| {
        f[i] = fc;
        const loops = try a.alloc([]const TestBody.Use, fc.loops.len);
        for (fc.loops, loops) |l, *nl| {
            const us = try a.alloc(TestBody.Use, l.len);
            for (l, us) |u, *nu| nu.* = .{ .e = u.e + ne, .fwd = u.fwd };
            nl.* = us;
        }
        f[box.f.len + i] = .{ .s = switch (fc.s) {
            .plane => |q| .{ .plane = .{ .p = add3(q.p, .{ 5, 0, 0 }), .n = q.n, .x = q.x } },
            .bplane => |q| .{ .bplane = .{ .p = add3(q.p, .{ 5, 0, 0 }), .n = q.n, .x = q.x, .half = q.half } },
            else => unreachable,
        }, .sense = fc.sense, .loops = loops };
    }
    var buf: std.ArrayList(u8) = .empty;
    defer buf.deinit(std.testing.allocator);
    try testCurvedXt(&buf, .{ .v = v, .e = e, .f = f, .split = box.f.len, .cavity = cavity });
    const x = try Xt.parse(a, try a.dupe(u8, buf.items));
    return readXtSab(a, &x, bsa.Place.xt(.{ 0, 0, 0 }), 1);
}

pub fn testXtSab(a: Allocator, body: TestBody) !XtSabRead {
    var buf: std.ArrayList(u8) = .empty;
    defer buf.deinit(std.testing.allocator);
    try testCurvedXt(&buf, body);
    const x = try Xt.parse(a, try a.dupe(u8, buf.items));
    return switch (try readXtSab(a, &x, bsa.Place.xt(.{ 0, 0, 0 }), 1)) {
        .bodies => |b| if (b.len == 1) .{ .body = b[0] } else .{ .declined = "test_shells" },
        .declined => |d| .{ .declined = d },
    };
}

test "readXtSab: a loop of one fin with no edge adds no SAB loop" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const box = testSabBox(10);
    var f: [6]TestBody.Face = undefined;
    @memcpy(&f, box.f);
    f[0].poles = &.{ 0, 1 };
    var body = box;
    body.f = &f;
    const r = try testXtSab(a, body);
    if (r == .declined) std.debug.print("declined {s}\n", .{r.declined});
    try std.testing.expectEqual(@as(usize, 6), r.body.loops.len);
    try std.testing.expectEqual(@as(usize, 24), r.body.coedges.len);
}

test "readXtSab: a pole loop at a vertex of no edge adds no point" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const box = testSabBox(10);
    var v: [9][3]f64 = undefined;
    @memcpy(v[0..8], box.v);
    v[8] = .{ 5, 5, 10 };
    var f: [6]TestBody.Face = undefined;
    @memcpy(&f, box.f);
    f[0].poles = &.{8};
    var body = box;
    body.v = &v;
    body.f = &f;
    const r = (try testXtSab(a, body)).body;
    try std.testing.expectEqual(@as(usize, 8), r.points.len);
    var sab: std.ArrayList(u8) = .empty;
    defer sab.deinit(std.testing.allocator);
    try writeSabBody(std.testing.allocator, &sab, r, .{ 0, 0, 0 });
}

test "readXtSab: the B_SURFACE face alone is a sheet with one coedge per edge in a void region, and declines in a solid region" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const box = testSabBox(10);
    const U = TestBody.Use;
    const loop = [_]U{ .{ .e = 0, .fwd = true }, .{ .e = 1, .fwd = true }, .{ .e = 2, .fwd = true }, .{ .e = 3, .fwd = true } };
    const loops = [_][]const U{&loop};
    const face = [_]TestBody.Face{.{ .s = box.f[0].s, .loops = &loops }};
    var sheet = TestBody{ .v = box.v[4..8], .e = &.{
        .{ .curve = .line, .a = 0, .b = 1, .pts = box.e[4].pts },
        .{ .curve = .line, .a = 1, .b = 2, .pts = box.e[5].pts },
        .{ .curve = .line, .a = 2, .b = 3, .pts = box.e[6].pts },
        .{ .curve = .line, .a = 3, .b = 0, .pts = box.e[7].pts },
    }, .f = &face, .region = 'V' };
    const r = try testXtSab(a, sheet);
    if (r == .declined) std.debug.print("declined {s}\n", .{r.declined});
    try std.testing.expectEqual(@as(usize, 1), r.body.faces.len);
    try std.testing.expectEqual(@as(usize, 4), r.body.coedges.len);
    for (r.body.coedges, 0..) |c, ci| {
        try std.testing.expectEqual(@as(?usize, null), c.partner);
        try std.testing.expect(c.pcurve != null);
        try std.testing.expectEqual(ci, r.body.edges[c.edge].coedge);
    }
    var sab: std.ArrayList(u8) = .empty;
    defer sab.deinit(std.testing.allocator);
    try writeSabBody(std.testing.allocator, &sab, r.body, .{ 0, 0, 10 });
    try std.testing.expectEqual(@as(usize, 4), std.mem.count(u8, sab.items, "exp_par_cur"));
    sheet.region = 'S';
    try std.testing.expectEqualStrings("open_edge", (try testXtSab(a, sheet)).declined);
}

test "readXtSab: a sheet of open B_SURFACE faces with a misplaced XT vertex builds each face's rectangle loop and welds their shared side" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const U = TestBody.Use;
    // Two 2x2 bilinear B_SURFACE faces sharing the v=1 / v=0 side from (0, 5, 2) to (10, 5, 2),
    // with one misplaced XT vertex (5, 5, 1) and two B_CURVE edges along the v=1 sides, as in spatial.sweep.pitch.
    const net0 = [4][3]f64{ .{ 0, 0, 0 }, .{ 0, 5, 2 }, .{ 10, 0, 0 }, .{ 10, 5, 2 } };
    const net1 = [4][3]f64{ .{ 0, 5, 2 }, .{ 0, 10, 4 }, .{ 10, 5, 2 }, .{ 10, 10, 4 } };
    const mid = [2][3]f64{ .{ 0, 5, 2 }, .{ 10, 5, 2 } };
    const top = [2][3]f64{ .{ 0, 10, 4 }, .{ 10, 10, 4 } };
    const k2 = [_]f64{ 0, 1 };
    const m2 = [_]u16{ 2, 2 };
    const v = [1][3]f64{.{ 5, 5, 1 }};
    const es = [2]TestBody.BodyEdge{
        .{ .curve = .{ .bcurve = .{ .pts = &mid, .knots = &k2, .mult = &m2, .trim = .{ 1, 0 } } }, .a = 0, .b = 0, .pts = &mid },
        .{ .curve = .{ .bcurve = .{ .pts = &top, .knots = &k2, .mult = &m2, .trim = .{ 0, 1 } } }, .a = 0, .b = 0, .pts = &top },
    };
    const l0 = [_]U{.{ .e = 0, .fwd = true }};
    const l1 = [_]U{ .{ .e = 0, .fwd = false }, .{ .e = 1, .fwd = true } };
    const fs = [2]TestBody.Face{
        .{ .s = .{ .bnet = .{ .n = .{ 2, 2 }, .pts = &net0, .knots = .{ &k2, &k2 }, .mult = .{ &m2, &m2 } } }, .loops = &.{&l0} },
        .{ .s = .{ .bnet = .{ .n = .{ 2, 2 }, .pts = &net1, .knots = .{ &k2, &k2 }, .mult = .{ &m2, &m2 } } }, .loops = &.{&l1} },
    };
    const got = try testXtSab(a, .{ .v = &v, .e = &es, .f = &fs, .region = 'V' });
    const b = got.body;
    try std.testing.expectEqual(@as(usize, 2), b.faces.len);
    try std.testing.expectEqual(@as(usize, 7), b.edges.len);
    try std.testing.expectEqual(@as(usize, 6), b.points.len);
    try std.testing.expectEqual(@as(usize, 8), b.coedges.len);
    var partnered: usize = 0;
    for (b.coedges, 0..) |c, ci| if (c.partner) |p| {
        partnered += 1;
        try std.testing.expectEqual(ci, b.coedges[p].partner.?);
        try std.testing.expectEqual(c.edge, b.coedges[p].edge);
        try std.testing.expect(c.reversed != b.coedges[p].reversed);
    };
    try std.testing.expectEqual(@as(usize, 2), partnered);
    var sab: std.ArrayList(u8) = .empty;
    defer sab.deinit(std.testing.allocator);
    try writeSabBody(std.testing.allocator, &sab, b, .{ 5, 5, 2 });
    try std.testing.expectEqual(@as(usize, 2), std.mem.count(u8, sab.items, "exact_spl_sur"));
    // In a solid region, or when a TRIMMED_CURVE spans only part of its basis, the misplaced vertex still declines as edge_ends.
    try std.testing.expectEqualStrings("edge_ends", (try testXtSab(a, .{ .v = &v, .e = &es, .f = &fs, .region = 'S' })).declined);
    const half_es = [2]TestBody.BodyEdge{
        .{ .curve = .{ .bcurve = .{ .pts = &mid, .knots = &k2, .mult = &m2, .trim = .{ 0, 0.5 } } }, .a = 0, .b = 0, .pts = &mid },
        es[1],
    };
    try std.testing.expectEqualStrings("edge_ends", (try testXtSab(a, .{ .v = &v, .e = &half_es, .f = &fs, .region = 'V' })).declined);
}

/// Checks the partners and the vertex chain of `b`, and that the pcurves of face `fi` join
/// around its one loop. Returns the (u, v) area that loop encloses, positive counterclockwise.
pub fn testRingLoop(b: SabBody, fi: usize) !f64 {
    try std.testing.expectEqual(@as(usize, 1), b.faces[fi].loops[1] - b.faces[fi].loops[0]);
    for (b.coedges, 0..) |cd, ci| {
        const p = cd.partner.?;
        try std.testing.expectEqual(ci, b.coedges[p].partner.?);
        try std.testing.expectEqual(cd.edge, b.coedges[p].edge);
        try std.testing.expect(cd.reversed != b.coedges[p].reversed);
    }
    var area: f64 = 0;
    for (b.loops) |lp| for (lp.first..lp.end) |ci| {
        const cd = b.coedges[ci];
        const nx = b.coedges[if (ci + 1 == lp.end) lp.first else ci + 1];
        try std.testing.expectEqual(b.edges[cd.edge].v[@intFromBool(!cd.reversed)], b.edges[nx.edge].v[@intFromBool(nx.reversed)]);
        if (lp.face != fi) continue;
        const s0 = pcurveEnd(cd, false).?;
        const e0 = pcurveEnd(cd, true).?;
        const s1 = pcurveEnd(nx, false).?;
        try std.testing.expectApproxEqAbs(e0[0], s1[0], 1e-6);
        try std.testing.expectApproxEqAbs(e0[1], s1[1], 1e-6);
        area += (s0[0] * e0[1] - e0[0] * s0[1]) / 2;
    };
    return area;
}

test "readXtSab: a whole cylinder between two CIRCLE rings is one closed face with a seam" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    for ([_][9]f64{ testRot(2, 0), testRot(0, 0.7) }) |m| {
        var tc = try testCylinder(m, .{ 3, -2, 5 }, .{ 0, 0, 0 }, 10, 20, 16);
        defer tc.deinit();
        const got = try testXtSab(arena.allocator(), tc.body);
        if (got == .declined) std.debug.print("declined {s}\n", .{got.declined});
        const b = got.body;
        try std.testing.expectEqual(@as(usize, 3), b.faces.len);
        try std.testing.expectEqual(@as(usize, 3), b.edges.len);
        try std.testing.expectEqual(@as(usize, 6), b.coedges.len);
        const sf = b.faces[2].surface.spline.sf;
        try std.testing.expectEqual([2]bool{ true, false }, sf.closed);
        // The pcurves run once counterclockwise around the whole (angle, height) rectangle.
        const full = (sf.knots[0][sf.knots[0].len - 1] - sf.knots[0][0]) * (sf.knots[1][sf.knots[1].len - 1] - sf.knots[1][0]);
        try std.testing.expectApproxEqRel(full, try testRingLoop(b, 2), 1e-9);
    }
}

test "readXtSab: a cylinder ring edge with no curve is the circle that the SP_CURVE of its cylinder fin traces" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    // Rows in (angle, height), in source units of 1e4 mm: once around the top rim, a 1 mm climb
    // around it, a half turn, and a turn that rises 1 mm halfway and comes back.
    const h = 20e-4;
    const cases = [_][]const [2]f64{
        &.{ .{ 0, h }, .{ 2 * std.math.pi, h } },
        &.{ .{ 0, h }, .{ 2 * std.math.pi, h + 1e-4 } },
        &.{ .{ 0, h }, .{ std.math.pi, h } },
        &.{ .{ 0, h }, .{ std.math.pi, h + 1e-4 }, .{ 2 * std.math.pi, h } },
    };
    for (cases, 0..) |uv, k| {
        var tc = try testCylinder(testRot(0, 0.7), .{ 3, -2, 5 }, .{ 0, 0, 0 }, 10, 20, 16);
        defer tc.deinit();
        const want = (try testXtSab(a, tc.body)).body;
        @constCast(tc.body.e)[1].curve = .tolerant;
        @constCast(tc.body.f[2].loops[1])[0].sp = if (uv.len == 2)
            .{ .uv = uv, .knots = &.{ 0, 1 }, .mult = &.{ 2, 2 }, .t = .{ 0, 1 } }
        else
            .{ .uv = uv, .knots = &.{ 0, 0.5, 1 }, .mult = &.{ 2, 1, 2 }, .t = .{ 0, 1 } };
        const got = try testXtSab(a, tc.body);
        if (k > 0) {
            try std.testing.expectEqualStrings("ring_cylinder", got.declined);
            continue;
        }
        try std.testing.expectEqual(want.faces.len, got.body.faces.len);
        try std.testing.expectEqual(want.edges.len, got.body.edges.len);
        try std.testing.expectEqual(want.points.len, got.body.points.len);
        for (want.points, got.body.points) |p, q| for (p, q) |x, y| try std.testing.expectApproxEqAbs(x, y, 1e-9);
        for (want.edges, got.body.edges) |p, q| try std.testing.expectEqual(std.meta.activeTag(p.curve), std.meta.activeTag(q.curve));
    }
}

test "readXtSab: a whole cylinder whose rims are two half circles each is one closed face with a seam at a vertex" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const m = testRot(0, 0.7);
    const o = [3]f64{ 3, -2, 5 };
    const r = 10.0;
    const h = 20.0;
    const n = 8;
    const z = testPlace(m, .{ 0, 0, 0 }, .{ 0, 0, 1 });
    const x = testPlace(m, .{ 0, 0, 0 }, .{ 1, 0, 0 });
    const top = testPlace(m, o, .{ 0, 0, h });
    const v = try a.dupe([3]f64, &.{ testPlace(m, o, .{ r, 0, 0 }), testPlace(m, o, .{ -r, 0, 0 }), testPlace(m, o, .{ r, 0, h }), testPlace(m, o, .{ -r, 0, h }) });
    var arcs: [4][][3]f64 = undefined;
    for (&arcs, 0..) |*q, i| {
        const k: f64 = @floatFromInt(i % 2);
        q.* = try testArc(a, m, o, r, if (i < 2) 0 else h, k * std.math.pi, (k + 1) * std.math.pi, n);
        q.*[0] = v[2 * (i / 2) + i % 2];
        q.*[n] = v[2 * (i / 2) + 1 - i % 2];
    }
    const e = try a.dupe(TestBody.BodyEdge, &.{
        .{ .curve = .{ .circle = .{ .c = o, .n = z, .x = x, .r = r } }, .a = 0, .b = 1, .pts = arcs[0] },
        .{ .curve = .{ .circle = .{ .c = o, .n = z, .x = x, .r = r } }, .a = 1, .b = 0, .pts = arcs[1] },
        .{ .curve = .{ .circle = .{ .c = top, .n = z, .x = x, .r = r } }, .a = 2, .b = 3, .pts = arcs[2] },
        .{ .curve = .{ .circle = .{ .c = top, .n = z, .x = x, .r = r } }, .a = 3, .b = 2, .pts = arcs[3] },
    });
    const U = TestBody.Use;
    const L = []const U;
    const f = try a.dupe(TestBody.Face, &.{
        .{ .s = .{ .plane = .{ .p = o, .n = z, .x = x } }, .sense = '-', .loops = try a.dupe(L, &.{try a.dupe(U, &.{ .{ .e = 1, .fwd = false }, .{ .e = 0, .fwd = false } })}) },
        .{ .s = .{ .plane = .{ .p = top, .n = z, .x = x } }, .loops = try a.dupe(L, &.{try a.dupe(U, &.{ .{ .e = 2, .fwd = true }, .{ .e = 3, .fwd = true } })}) },
        .{ .s = .{ .cylinder = .{ .p = o, .axis = z, .r = r, .x = x } }, .loops = try a.dupe(L, &.{ try a.dupe(U, &.{ .{ .e = 0, .fwd = true }, .{ .e = 1, .fwd = true } }), try a.dupe(U, &.{ .{ .e = 3, .fwd = false }, .{ .e = 2, .fwd = false } }) }) },
    });
    const got = try testXtSab(a, .{ .v = v, .e = e, .f = f });
    if (got == .declined) std.debug.print("declined {s}\n", .{got.declined});
    const b = got.body;
    try std.testing.expectEqual(@as(usize, 3), b.faces.len);
    try std.testing.expectEqual(@as(usize, 5), b.edges.len);
    const sf = b.faces[2].surface.spline.sf;
    try std.testing.expectEqual([2]bool{ true, false }, sf.closed);
    const full = (sf.knots[0][sf.knots[0].len - 1] - sf.knots[0][0]) * (sf.knots[1][sf.knots[1].len - 1] - sf.knots[1][0]);
    try std.testing.expectApproxEqRel(full, try testRingLoop(b, 2), 1e-9);
}

test "readXtSab: a cylinder between one CIRCLE ring and one rim of two half circles starts its ring at a vertex of the rim" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const m = testRot(0, 0.7);
    const o = [3]f64{ 3, -2, 5 };
    const r = 10.0;
    const h = 20.0;
    const n = 8;
    // The rim's vertices lie off the cylinder's x axis, at 0.6 and 0.6 + pi.
    const a0 = 0.6;
    // The ring on top and listed second, then on the bottom and listed first.
    for ([2]bool{ true, false }) |ring_top| {
        const zr: f64 = if (ring_top) h else 0;
        const zv: f64 = if (ring_top) 0 else h;
        const z = testPlace(m, .{ 0, 0, 0 }, .{ 0, 0, 1 });
        const x = testPlace(m, .{ 0, 0, 0 }, .{ 1, 0, 0 });
        const cr = testPlace(m, o, .{ 0, 0, zr });
        const cv = testPlace(m, o, .{ 0, 0, zv });
        const v = try a.dupe([3]f64, &.{ testPlace(m, o, .{ r * @cos(a0), r * @sin(a0), zv }), testPlace(m, o, .{ -r * @cos(a0), -r * @sin(a0), zv }) });
        var arcs: [2][][3]f64 = undefined;
        for (&arcs, 0..) |*q, i| {
            const k: f64 = @floatFromInt(i);
            q.* = try testArc(a, m, o, r, zv, a0 + k * std.math.pi, a0 + (k + 1) * std.math.pi, n);
            q.*[0] = v[i];
            q.*[n] = v[1 - i];
        }
        const e = try a.dupe(TestBody.BodyEdge, &.{
            .{ .curve = .{ .circle = .{ .c = cv, .n = z, .x = x, .r = r } }, .a = 0, .b = 1, .pts = arcs[0] },
            .{ .curve = .{ .circle = .{ .c = cv, .n = z, .x = x, .r = r } }, .a = 1, .b = 0, .pts = arcs[1] },
            .{ .curve = .{ .circle = .{ .c = cr, .n = z, .x = x, .r = r } }, .pts = try testArc(a, m, o, r, zr, 0, 2 * std.math.pi, n) },
        });
        const U = TestBody.Use;
        const L = []const U;
        // Each face lies to the left of its loops about its outward normal.
        const rim_plane: TestBody.Face = .{ .s = .{ .plane = .{ .p = cv, .n = z, .x = x } }, .sense = if (ring_top) '-' else '+', .loops = try a.dupe(L, &.{try a.dupe(U, if (ring_top) &.{ .{ .e = 1, .fwd = false }, .{ .e = 0, .fwd = false } } else &.{ .{ .e = 0, .fwd = true }, .{ .e = 1, .fwd = true } })}) };
        const ring_plane: TestBody.Face = .{ .s = .{ .plane = .{ .p = cr, .n = z, .x = x } }, .sense = if (ring_top) '+' else '-', .loops = try a.dupe(L, &.{try a.dupe(U, &.{.{ .e = 2, .fwd = ring_top }})}) };
        const rim_loop = try a.dupe(U, if (ring_top) &.{ .{ .e = 0, .fwd = true }, .{ .e = 1, .fwd = true } } else &.{ .{ .e = 1, .fwd = false }, .{ .e = 0, .fwd = false } });
        const ring_loop = try a.dupe(U, &.{.{ .e = 2, .fwd = !ring_top }});
        const f = try a.dupe(TestBody.Face, &.{ rim_plane, ring_plane, .{ .s = .{ .cylinder = .{ .p = o, .axis = z, .r = r, .x = x } }, .loops = try a.dupe(L, if (ring_top) &.{ rim_loop, ring_loop } else &.{ ring_loop, rim_loop }) } });
        const got = try testXtSab(a, .{ .v = v, .e = e, .f = f });
        if (got == .declined) std.debug.print("declined {s}\n", .{got.declined});
        const b = got.body;
        try std.testing.expectEqual(@as(usize, 3), b.faces.len);
        // Two half circles, the ring and the seam.
        try std.testing.expectEqual(@as(usize, 4), b.edges.len);
        const sf = b.faces[2].surface.spline.sf;
        try std.testing.expectEqual([2]bool{ true, false }, sf.closed);
        const full = (sf.knots[0][sf.knots[0].len - 1] - sf.knots[0][0]) * (sf.knots[1][sf.knots[1].len - 1] - sf.knots[1][0]);
        try std.testing.expectApproxEqRel(full, try testRingLoop(b, 2), 1e-9);
        // The ring's vertex lies on the cylinder's line through a vertex of the rim.
        const ring_v = b.points[b.edges[2].v[0]];
        const d0 = dist3(ring_v, testPlace(m, o, .{ r * @cos(a0), r * @sin(a0), zr }));
        const d1 = dist3(ring_v, testPlace(m, o, .{ -r * @cos(a0), -r * @sin(a0), zr }));
        try std.testing.expect(@min(d0, d1) < 1e-9);
    }
}

/// `testCylinder` with the band on `surf`, its rings at heights `z0` < `z1` of radii `r0` and
/// `r1` about the z axis turned by `m` about `o`.
fn testRevolveBand(m: [9]f64, o: [3]f64, surf: TestBody.Surface, r0: f64, z0: f64, r1: f64, z1: f64, n: usize) !TestCurved {
    var tc = TestCurved{ .arena = .init(std.testing.allocator), .body = undefined };
    const a = tc.arena.allocator();
    const z = testPlace(m, .{ 0, 0, 0 }, .{ 0, 0, 1 });
    const x = testPlace(m, .{ 0, 0, 0 }, .{ 1, 0, 0 });
    const bot = testPlace(m, o, .{ 0, 0, z0 });
    const top = testPlace(m, o, .{ 0, 0, z1 });
    const e = try a.dupe(TestBody.BodyEdge, &.{
        .{ .curve = .{ .circle = .{ .c = bot, .n = z, .x = x, .r = r0 } }, .pts = try testArc(a, m, o, r0, z0, 0, 2 * std.math.pi, n) },
        .{ .curve = .{ .circle = .{ .c = top, .n = z, .x = x, .r = r1 } }, .pts = try testArc(a, m, o, r1, z1, 0, 2 * std.math.pi, n) },
    });
    const U = TestBody.Use;
    const f = try a.dupe(TestBody.Face, &.{
        .{ .s = .{ .plane = .{ .p = bot, .n = z, .x = x } }, .sense = '-', .loops = try a.dupe([]const U, &.{try a.dupe(U, &.{.{ .e = 0, .fwd = false }})}) },
        .{ .s = .{ .plane = .{ .p = top, .n = z, .x = x } }, .loops = try a.dupe([]const U, &.{try a.dupe(U, &.{.{ .e = 1, .fwd = true }})}) },
        .{ .s = surf, .loops = try a.dupe([]const U, &.{ try a.dupe(U, &.{.{ .e = 0, .fwd = true }}), try a.dupe(U, &.{.{ .e = 1, .fwd = false }}) }) },
    });
    tc.body = .{ .v = &.{}, .e = e, .f = f };
    return tc;
}

test "readXtSab: a CONE ring edge with no curve is the circle that the SP_CURVE of its cone fin traces" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const m = testRot(0, 0.7);
    const o = [3]f64{ 3, -2, 5 };
    const c = 1.0 / @sqrt(1.25);
    const surf: TestBody.Surface = .{ .cone = .{ .p = o, .axis = testPlace(m, .{ 0, 0, 0 }, .{ 0, 0, 1 }), .r = 10, .sin = -0.5 * c, .cos = c, .x = testPlace(m, .{ 0, 0, 0 }, .{ 1, 0, 0 }) } };
    // Rows in (angle, height), in source units of 1e4 mm: once clockwise around the top rim of
    // radius 6 at height 8, as its fin runs; the same rim counterclockwise; a turn that climbs 1 mm.
    const h = 8e-4;
    const tau = 2 * std.math.pi;
    for ([_][]const [2]f64{ &.{ .{ tau, h }, .{ 0, h } }, &.{ .{ 0, h }, .{ tau, h } }, &.{ .{ tau, h }, .{ 0, h + 1e-4 } } }, 0..) |uv, k| {
        var tc = try testRevolveBand(m, o, surf, 10, 0, 6, 8, 16);
        defer tc.deinit();
        const want = (try testXtSab(a, tc.body)).body;
        @constCast(tc.body.e)[1].curve = .tolerant;
        @constCast(tc.body.f[2].loops[1])[0].sp = .{ .uv = uv, .knots = &.{ 0, 1 }, .mult = &.{ 2, 2 }, .t = .{ 0, 1 } };
        const got = try testXtSab(a, tc.body);
        if (k > 0) {
            try std.testing.expectEqualStrings(if (k == 1) "ring_sense" else "ring_cone", got.declined);
            continue;
        }
        if (got == .declined) std.debug.print("declined {s}\n", .{got.declined});
        try std.testing.expect(got == .body);
        try std.testing.expectEqual(want.edges.len, got.body.edges.len);
        try std.testing.expectEqual(want.points.len, got.body.points.len);
        for (want.points, got.body.points) |p, q| for (p, q) |x, y| try std.testing.expectApproxEqAbs(x, y, 1e-9);
        try std.testing.expectApproxEqRel(try testRingLoop(want, 2), try testRingLoop(got.body, 2), 1e-9);
    }
}

test "readXtSab: the pcurves of an INTERSECTION edge with its vertices on its faces fit the same in metres as in millimetres" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    // testHalfCylinder with its top plane turned 0.3 rad about the y axis, through the line x = 0
    // that holds the top vertices. The top arc is the INTERSECTION of that plane and the cylinder.
    const r = 10.0;
    const h = 20.0;
    const tn = 0.3;
    var tc = try testHalfCylinder(testRot(2, 0), .{ 0, 0, 0 }, .{ 0, 0, 0 }, r, h, 16);
    defer tc.deinit();
    const es: []TestBody.BodyEdge = @constCast(tc.body.e);
    const top: [][3]f64 = @constCast(es[1].pts);
    for (top[1 .. top.len - 1], 1..) |*q, j| {
        const t = std.math.pi * (@as(f64, @floatFromInt(j)) / 16 - 0.5);
        q.* = .{ r * @cos(t), r * @sin(t), h - r * @cos(t) * @tan(tn) };
    }
    es[1].curve = .{ .intersection = .{ .faces = .{ 1, 3 }, .chordal = 0.1 } };
    @constCast(tc.body.f)[1].s = .{ .plane = .{ .p = .{ 0, 0, h }, .n = .{ @sin(tn), 0, @cos(tn) }, .x = .{ @cos(tn), 0, -@sin(tn) } } };
    var buf: std.ArrayList(u8) = .empty;
    defer buf.deinit(std.testing.allocator);
    try testCurvedXt(&buf, tc.body);
    const x = try Xt.parse(a, try a.dupe(u8, buf.items));
    // fitGap's floor exceeds sab_fit_tol * k in metres. It must not widen the pcurve gap, so the
    // fits keep their knots, as the gap scales with k.
    var knots: [2][]usize = undefined;
    for ([_]f64{ 1, 1e-3 }, &knots) |k, *kn| {
        const got = try readXtSab(a, &x, bsa.Place.xt(.{ 0, 0, 0 }), k);
        if (got == .declined) std.debug.print("declined {s}\n", .{got.declined});
        try std.testing.expect(got == .bodies);
        const b = got.bodies[0];
        kn.* = try a.alloc(usize, b.coedges.len);
        for (b.coedges, kn.*) |c, *n| n.* = if (c.pcurve) |pc| switch (pc) {
            .line => 2,
            .spline => |q| q.knots.len,
        } else 0;
    }
    try std.testing.expect(std.mem.max(usize, knots[0]) > 8);
    try std.testing.expectEqualSlices(usize, knots[0], knots[1]);
}

test "readXtSab: a whole CONE, SPHERE or TORUS band between two CIRCLE rings is one closed face on its surface with a seam" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const o = [3]f64{ 3, -2, 5 };
    const r = 10.0;
    const b = 4.0;
    // A cone from radius 10 at z = 0 to radius 6 at z = 8: slope -0.5.
    const cone_cos = 1.0 / @sqrt(1.25);
    const Case = struct { m: [9]f64, kind: enum { cone, sphere, torus }, r0: f64, z0: f64, r1: f64, z1: f64 };
    const zone = r * @cos(0.5);
    for ([_]Case{
        .{ .m = testRot(2, 0), .kind = .cone, .r0 = r, .z0 = 0, .r1 = 6, .z1 = 8 },
        .{ .m = testRot(0, 0.7), .kind = .cone, .r0 = r, .z0 = 0, .r1 = 6, .z1 = 8 },
        .{ .m = testRot(0, 0.7), .kind = .sphere, .r0 = zone, .z0 = -r * @sin(0.5), .r1 = zone, .z1 = r * @sin(0.5) },
        // The outer half of the tube: from its bottom at z = -b to its top at z = b.
        .{ .m = testRot(0, 0.7), .kind = .torus, .r0 = r, .z0 = -b, .r1 = r, .z1 = b },
    }) |c| {
        const ax = testPlace(c.m, .{ 0, 0, 0 }, .{ 0, 0, 1 });
        const xa = testPlace(c.m, .{ 0, 0, 0 }, .{ 1, 0, 0 });
        const p = testPlace(c.m, o, .{ 0, 0, 0 });
        const surf: TestBody.Surface = switch (c.kind) {
            .cone => .{ .cone = .{ .p = p, .axis = ax, .r = r, .sin = -0.5 * cone_cos, .cos = cone_cos, .x = xa } },
            .sphere => .{ .sphere = .{ .p = p, .axis = ax, .r = r, .x = xa } },
            .torus => .{ .torus = .{ .p = p, .axis = ax, .r = r, .b = b, .x = xa } },
        };
        var tc = try testRevolveBand(c.m, o, surf, c.r0, c.z0, c.r1, c.z1, 16);
        defer tc.deinit();
        const got = try testXtSab(arena.allocator(), tc.body);
        if (got == .declined) std.debug.print("{s} declined {s}\n", .{ @tagName(c.kind), got.declined });
        const bd = got.body;
        try std.testing.expectEqual(@as(usize, 3), bd.faces.len);
        try std.testing.expectEqual(@as(usize, 3), bd.edges.len);
        const sf = bd.faces[2].surface.spline.sf;
        try std.testing.expectEqual([2]bool{ true, false }, sf.closed);
        const full = (sf.knots[0][sf.knots[0].len - 1] - sf.knots[0][0]) * (sf.knots[1][sf.knots[1].len - 1] - sf.knots[1][0]);
        try std.testing.expectApproxEqRel(full, try testRingLoop(bd, 2), 1e-9);
        const ku = sf.knots[0];
        const kv = sf.knots[1];
        for (0..17) |i| for (0..17) |j| {
            const u = ku[0] + (ku[ku.len - 1] - ku[0]) * @as(f64, @floatFromInt(i)) / 16;
            const v = kv[0] + (kv[kv.len - 1] - kv[0]) * @as(f64, @floatFromInt(j)) / 16;
            const d = sub3(testSabSurfaceAt(sf, u, v), p);
            const h = dot3(d, ax);
            const rho = len3(sub3(d, scale3(ax, h)));
            switch (c.kind) {
                .cone => {
                    try std.testing.expectApproxEqAbs(r - 0.5 * h, rho, 1e-9);
                    try std.testing.expect(h > -1e-9 and h < 8 + 1e-9);
                },
                .sphere => {
                    try std.testing.expectApproxEqAbs(r, len3(d), 1e-9);
                    try std.testing.expect(@abs(h) < r * @sin(0.5) + 1e-9);
                },
                .torus => {
                    try std.testing.expectApproxEqAbs(b, @sqrt((rho - r) * (rho - r) + h * h), 1e-9);
                    try std.testing.expect(rho > r - 1e-9);
                },
            }
        };
    }
}

test "readXtSab: a CYLINDER band and a CONE band on one ring share its vertex" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const m = testRot(0, 0.7);
    const o = [3]f64{ 3, -2, 5 };
    const cone_cos = 1.0 / @sqrt(1.25);
    const z = testPlace(m, .{ 0, 0, 0 }, .{ 0, 0, 1 });
    const x = testPlace(m, .{ 0, 0, 0 }, .{ 1, 0, 0 });
    const c0 = testPlace(m, o, .{ 0, 0, 0 });
    const c1 = testPlace(m, o, .{ 0, 0, 8 });
    const c2 = testPlace(m, o, .{ 0, 0, 16 });
    const e = try a.dupe(TestBody.BodyEdge, &.{
        .{ .curve = .{ .circle = .{ .c = c0, .n = z, .x = x, .r = 10 } }, .pts = try testArc(a, m, o, 10, 0, 0, 2 * std.math.pi, 16) },
        .{ .curve = .{ .circle = .{ .c = c1, .n = z, .x = x, .r = 10 } }, .pts = try testArc(a, m, o, 10, 8, 0, 2 * std.math.pi, 16) },
        .{ .curve = .{ .circle = .{ .c = c2, .n = z, .x = x, .r = 6 } }, .pts = try testArc(a, m, o, 6, 16, 0, 2 * std.math.pi, 16) },
    });
    const U = TestBody.Use;
    const f = try a.dupe(TestBody.Face, &.{
        .{ .s = .{ .plane = .{ .p = c0, .n = z, .x = x } }, .sense = '-', .loops = try a.dupe([]const U, &.{try a.dupe(U, &.{.{ .e = 0, .fwd = false }})}) },
        .{ .s = .{ .plane = .{ .p = c2, .n = z, .x = x } }, .loops = try a.dupe([]const U, &.{try a.dupe(U, &.{.{ .e = 2, .fwd = true }})}) },
        .{ .s = .{ .cylinder = .{ .p = c0, .axis = z, .r = 10, .x = x } }, .loops = try a.dupe([]const U, &.{ try a.dupe(U, &.{.{ .e = 0, .fwd = true }}), try a.dupe(U, &.{.{ .e = 1, .fwd = false }}) }) },
        .{ .s = .{ .cone = .{ .p = c1, .axis = z, .r = 10, .sin = -0.5 * cone_cos, .cos = cone_cos, .x = x } }, .loops = try a.dupe([]const U, &.{ try a.dupe(U, &.{.{ .e = 1, .fwd = true }}), try a.dupe(U, &.{.{ .e = 2, .fwd = false }}) }) },
    });
    const got = try testXtSab(a, .{ .v = &.{}, .e = e, .f = f });
    if (got == .declined) std.debug.print("declined {s}\n", .{got.declined});
    const bd = got.body;
    try std.testing.expectEqual(@as(usize, 4), bd.faces.len);
    try std.testing.expectEqual(@as(usize, 5), bd.edges.len);
    try std.testing.expectEqual(@as(usize, 3), bd.points.len);
    var used = [_]bool{false} ** 3;
    for (bd.edges) |ed| for (ed.v) |v| {
        used[v] = true;
    };
    try std.testing.expectEqual([_]bool{true} ** 3, used);
}

test "readXtSab: a B_SURFACE band and a CONE band on one ring share its vertex" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const m = testRot(0, 0.7);
    const o = [3]f64{ 3, -2, 5 };
    const cone_cos = 1.0 / @sqrt(1.25);
    const z = testPlace(m, .{ 0, 0, 0 }, .{ 0, 0, 1 });
    const x = testPlace(m, .{ 0, 0, 0 }, .{ 1, 0, 0 });
    const c0 = testPlace(m, o, .{ 0, 0, 0 });
    const c1 = testPlace(m, o, .{ 0, 0, 8 });
    const c2 = testPlace(m, o, .{ 0, 0, 16 });
    const e = try a.dupe(TestBody.BodyEdge, &.{
        .{ .curve = .{ .circle = .{ .c = c0, .n = z, .x = x, .r = 10 } }, .pts = try testArc(a, m, o, 10, 0, 0, 2 * std.math.pi, 16) },
        .{ .curve = .{ .circle = .{ .c = c1, .n = z, .x = x, .r = 10 } }, .pts = try testArc(a, m, o, 10, 8, 0, 2 * std.math.pi, 16) },
        .{ .curve = .{ .circle = .{ .c = c2, .n = z, .x = x, .r = 6 } }, .pts = try testArc(a, m, o, 6, 16, 0, 2 * std.math.pi, 16) },
    });
    const sq = [9][2]f64{ .{ 1, 0 }, .{ 1, -1 }, .{ 0, -1 }, .{ -1, -1 }, .{ -1, 0 }, .{ -1, 1 }, .{ 0, 1 }, .{ 1, 1 }, .{ 1, 0 } };
    var net: [18][3]f64 = undefined;
    var ws: [18]f64 = undefined;
    for (0..2) |iu| for (sq, 0..) |q, iv| {
        net[iu * 9 + iv] = testPlace(m, o, .{ 10 * q[0], 10 * q[1], @as(f64, @floatFromInt(iu)) * 8 });
        ws[iu * 9 + iv] = if (iv % 2 == 1) std.math.sqrt1_2 else 1;
    };
    const U = TestBody.Use;
    const f = try a.dupe(TestBody.Face, &.{
        .{ .s = .{ .plane = .{ .p = c0, .n = z, .x = x } }, .sense = '-', .loops = try a.dupe([]const U, &.{try a.dupe(U, &.{.{ .e = 0, .fwd = false }})}) },
        .{ .s = .{ .plane = .{ .p = c2, .n = z, .x = x } }, .loops = try a.dupe([]const U, &.{try a.dupe(U, &.{.{ .e = 2, .fwd = true }})}) },
        .{ .s = .{ .bnet = .{ .n = .{ 2, 9 }, .pts = &net, .w = &ws, .knots = .{ &.{ 0, 1 }, &.{ 0, 1, 2, 3, 4 } }, .mult = .{ &.{ 2, 2 }, &.{ 3, 2, 2, 2, 3 } }, .closed = .{ false, true } } }, .loops = try a.dupe([]const U, &.{ try a.dupe(U, &.{.{ .e = 0, .fwd = true }}), try a.dupe(U, &.{.{ .e = 1, .fwd = false }}) }) },
        .{ .s = .{ .cone = .{ .p = c1, .axis = z, .r = 10, .sin = -0.5 * cone_cos, .cos = cone_cos, .x = x } }, .loops = try a.dupe([]const U, &.{ try a.dupe(U, &.{.{ .e = 1, .fwd = true }}), try a.dupe(U, &.{.{ .e = 2, .fwd = false }}) }) },
    });
    const got = try testXtSab(a, .{ .v = &.{}, .e = e, .f = f });
    if (got == .declined) std.debug.print("declined {s}\n", .{got.declined});
    const bd = got.body;
    try std.testing.expectEqual(@as(usize, 4), bd.faces.len);
    try std.testing.expectEqual(@as(usize, 3), bd.points.len);
}

test "readXtSab: a CONE band before a B_SURFACE band whose seam is a quarter turn from the cone x axis shares its ring vertex" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const m = testRot(0, 0.7);
    const o = [3]f64{ 3, -2, 5 };
    const cone_cos = 1.0 / @sqrt(1.25);
    const z = testPlace(m, .{ 0, 0, 0 }, .{ 0, 0, 1 });
    const x = testPlace(m, .{ 0, 0, 0 }, .{ 1, 0, 0 });
    const c0 = testPlace(m, o, .{ 0, 0, 0 });
    const c1 = testPlace(m, o, .{ 0, 0, 8 });
    const c2 = testPlace(m, o, .{ 0, 0, 16 });
    const e = try a.dupe(TestBody.BodyEdge, &.{
        .{ .curve = .{ .circle = .{ .c = c0, .n = z, .x = x, .r = 10 } }, .pts = try testArc(a, m, o, 10, 0, 0, 2 * std.math.pi, 16) },
        .{ .curve = .{ .circle = .{ .c = c1, .n = z, .x = x, .r = 10 } }, .pts = try testArc(a, m, o, 10, 8, 0, 2 * std.math.pi, 16) },
        .{ .curve = .{ .circle = .{ .c = c2, .n = z, .x = x, .r = 6 } }, .pts = try testArc(a, m, o, 6, 16, 0, 2 * std.math.pi, 16) },
    });
    const sq = [9][2]f64{ .{ 1, 0 }, .{ 1, -1 }, .{ 0, -1 }, .{ -1, -1 }, .{ -1, 0 }, .{ -1, 1 }, .{ 0, 1 }, .{ 1, 1 }, .{ 1, 0 } };
    var net: [18][3]f64 = undefined;
    var ws: [18]f64 = undefined;
    for (0..2) |iu| for (sq, 0..) |q, iv| {
        net[iu * 9 + iv] = testPlace(m, o, .{ -10 * q[1], 10 * q[0], @as(f64, @floatFromInt(iu)) * 8 });
        ws[iu * 9 + iv] = if (iv % 2 == 1) std.math.sqrt1_2 else 1;
    };
    const U = TestBody.Use;
    const f = try a.dupe(TestBody.Face, &.{
        .{ .s = .{ .plane = .{ .p = c0, .n = z, .x = x } }, .sense = '-', .loops = try a.dupe([]const U, &.{try a.dupe(U, &.{.{ .e = 0, .fwd = false }})}) },
        .{ .s = .{ .plane = .{ .p = c2, .n = z, .x = x } }, .loops = try a.dupe([]const U, &.{try a.dupe(U, &.{.{ .e = 2, .fwd = true }})}) },
        .{ .s = .{ .cone = .{ .p = c1, .axis = z, .r = 10, .sin = -0.5 * cone_cos, .cos = cone_cos, .x = x } }, .loops = try a.dupe([]const U, &.{ try a.dupe(U, &.{.{ .e = 1, .fwd = true }}), try a.dupe(U, &.{.{ .e = 2, .fwd = false }}) }) },
        .{ .s = .{ .bnet = .{ .n = .{ 2, 9 }, .pts = &net, .w = &ws, .knots = .{ &.{ 0, 1 }, &.{ 0, 1, 2, 3, 4 } }, .mult = .{ &.{ 2, 2 }, &.{ 3, 2, 2, 2, 3 } }, .closed = .{ false, true } } }, .loops = try a.dupe([]const U, &.{ try a.dupe(U, &.{.{ .e = 0, .fwd = true }}), try a.dupe(U, &.{.{ .e = 1, .fwd = false }}) }) },
    });
    const got = try testXtSab(a, .{ .v = &.{}, .e = e, .f = f });
    if (got == .declined) std.debug.print("declined {s}\n", .{got.declined});
    const bd = got.body;
    try std.testing.expectEqual(@as(usize, 4), bd.faces.len);
    try std.testing.expectEqual(@as(usize, 3), bd.points.len);
}

test "readXtSab: two CONE bands on one ring with opposite axes and x directions share its vertex" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const m = testRot(0, 0.7);
    const o = [3]f64{ 3, -2, 5 };
    const cone_cos = 1.0 / @sqrt(1.25);
    const z = testPlace(m, .{ 0, 0, 0 }, .{ 0, 0, 1 });
    const x = testPlace(m, .{ 0, 0, 0 }, .{ 1, 0, 0 });
    const c0 = testPlace(m, o, .{ 0, 0, 0 });
    const c1 = testPlace(m, o, .{ 0, 0, 8 });
    const c2 = testPlace(m, o, .{ 0, 0, 16 });
    const e = try a.dupe(TestBody.BodyEdge, &.{
        .{ .curve = .{ .circle = .{ .c = c0, .n = z, .x = x, .r = 10 } }, .pts = try testArc(a, m, o, 10, 0, 0, 2 * std.math.pi, 16) },
        .{ .curve = .{ .circle = .{ .c = c1, .n = z, .x = x, .r = 6 } }, .pts = try testArc(a, m, o, 6, 8, 0, 2 * std.math.pi, 16) },
        .{ .curve = .{ .circle = .{ .c = c2, .n = z, .x = x, .r = 10 } }, .pts = try testArc(a, m, o, 10, 16, 0, 2 * std.math.pi, 16) },
    });
    const U = TestBody.Use;
    // The upper cone starts its ring at angle 0 of its own x, on the far side of the shared ring.
    const f = try a.dupe(TestBody.Face, &.{
        .{ .s = .{ .plane = .{ .p = c0, .n = z, .x = x } }, .sense = '-', .loops = try a.dupe([]const U, &.{try a.dupe(U, &.{.{ .e = 0, .fwd = false }})}) },
        .{ .s = .{ .plane = .{ .p = c2, .n = z, .x = x } }, .loops = try a.dupe([]const U, &.{try a.dupe(U, &.{.{ .e = 2, .fwd = true }})}) },
        .{ .s = .{ .cone = .{ .p = c0, .axis = z, .r = 10, .sin = -0.5 * cone_cos, .cos = cone_cos, .x = x } }, .loops = try a.dupe([]const U, &.{ try a.dupe(U, &.{.{ .e = 0, .fwd = true }}), try a.dupe(U, &.{.{ .e = 1, .fwd = false }}) }) },
        .{ .s = .{ .cone = .{ .p = c1, .axis = scale3(z, -1), .r = 6, .sin = -0.5 * cone_cos, .cos = cone_cos, .x = scale3(x, -1) } }, .loops = try a.dupe([]const U, &.{ try a.dupe(U, &.{.{ .e = 1, .fwd = true }}), try a.dupe(U, &.{.{ .e = 2, .fwd = false }}) }) },
    });
    const got = try testXtSab(a, .{ .v = &.{}, .e = e, .f = f });
    if (got == .declined) std.debug.print("declined {s}\n", .{got.declined});
    const bd = got.body;
    try std.testing.expectEqual(@as(usize, 4), bd.faces.len);
    try std.testing.expectEqual(@as(usize, 5), bd.edges.len);
    try std.testing.expectEqual(@as(usize, 3), bd.points.len);
    var used = [_]bool{false} ** 3;
    for (bd.edges) |ed| for (ed.v) |v| {
        used[v] = true;
    };
    try std.testing.expectEqual([_]bool{true} ** 3, used);
    const sf = bd.faces[3].surface.spline.sf;
    const ku = sf.knots[0];
    const kv = sf.knots[1];
    for (0..17) |i| for (0..17) |j| {
        const u = ku[0] + (ku[ku.len - 1] - ku[0]) * @as(f64, @floatFromInt(i)) / 16;
        const v = kv[0] + (kv[kv.len - 1] - kv[0]) * @as(f64, @floatFromInt(j)) / 16;
        const d = sub3(testSabSurfaceAt(sf, u, v), c1);
        const h = dot3(d, z);
        try std.testing.expectApproxEqAbs(6 + 0.5 * h, len3(sub3(d, scale3(z, h))), 1e-9);
        try std.testing.expect(h > -1e-9 and h < 8 + 1e-9);
    };
}

test "readXtSab: a CYLINDER after two CONE bands with opposite axes shares a vertex with each CONE" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const m = testRot(0, 0.7);
    const o = [3]f64{ 3, -2, 5 };
    const cone_cos = 1.0 / @sqrt(1.25);
    const z = testPlace(m, .{ 0, 0, 0 }, .{ 0, 0, 1 });
    const x = testPlace(m, .{ 0, 0, 0 }, .{ 1, 0, 0 });
    const c0 = testPlace(m, o, .{ 0, 0, 0 });
    const c1 = testPlace(m, o, .{ 0, 0, 8 });
    const c2 = testPlace(m, o, .{ 0, 0, 16 });
    const c3 = testPlace(m, o, .{ 0, 0, 24 });
    const e = try a.dupe(TestBody.BodyEdge, &.{
        .{ .curve = .{ .circle = .{ .c = c0, .n = z, .x = x, .r = 10 } }, .pts = try testArc(a, m, o, 10, 0, 0, 2 * std.math.pi, 16) },
        .{ .curve = .{ .circle = .{ .c = c1, .n = z, .x = x, .r = 6 } }, .pts = try testArc(a, m, o, 6, 8, 0, 2 * std.math.pi, 16) },
        .{ .curve = .{ .circle = .{ .c = c2, .n = z, .x = x, .r = 6 } }, .pts = try testArc(a, m, o, 6, 16, 0, 2 * std.math.pi, 16) },
        .{ .curve = .{ .circle = .{ .c = c3, .n = z, .x = x, .r = 10 } }, .pts = try testArc(a, m, o, 10, 24, 0, 2 * std.math.pi, 16) },
    });
    const U = TestBody.Use;
    // The lower CONE starts its rings at angle 0 of x, and the upper CONE at angle 0 of -x.
    const f = try a.dupe(TestBody.Face, &.{
        .{ .s = .{ .plane = .{ .p = c0, .n = z, .x = x } }, .sense = '-', .loops = try a.dupe([]const U, &.{try a.dupe(U, &.{.{ .e = 0, .fwd = false }})}) },
        .{ .s = .{ .plane = .{ .p = c3, .n = z, .x = x } }, .loops = try a.dupe([]const U, &.{try a.dupe(U, &.{.{ .e = 3, .fwd = true }})}) },
        .{ .s = .{ .cone = .{ .p = c0, .axis = z, .r = 10, .sin = -0.5 * cone_cos, .cos = cone_cos, .x = x } }, .loops = try a.dupe([]const U, &.{ try a.dupe(U, &.{.{ .e = 0, .fwd = true }}), try a.dupe(U, &.{.{ .e = 1, .fwd = false }}) }) },
        .{ .s = .{ .cone = .{ .p = c2, .axis = scale3(z, -1), .r = 6, .sin = -0.5 * cone_cos, .cos = cone_cos, .x = scale3(x, -1) } }, .loops = try a.dupe([]const U, &.{ try a.dupe(U, &.{.{ .e = 2, .fwd = true }}), try a.dupe(U, &.{.{ .e = 3, .fwd = false }}) }) },
        .{ .s = .{ .cylinder = .{ .p = c1, .axis = z, .r = 6, .x = x } }, .loops = try a.dupe([]const U, &.{ try a.dupe(U, &.{.{ .e = 1, .fwd = true }}), try a.dupe(U, &.{.{ .e = 2, .fwd = false }}) }) },
    });
    const got = try testXtSab(a, .{ .v = &.{}, .e = e, .f = f });
    if (got == .declined) std.debug.print("declined {s}\n", .{got.declined});
    const bd = got.body;
    try std.testing.expectEqual(@as(usize, 5), bd.faces.len);
    try std.testing.expectEqual(@as(usize, 7), bd.edges.len);
    try std.testing.expectEqual(@as(usize, 4), bd.points.len);
    var used = [_]bool{false} ** 4;
    for (bd.edges) |ed| for (ed.v) |v| {
        used[v] = true;
    };
    try std.testing.expectEqual([_]bool{true} ** 4, used);
}

test "readXtSab: a TORUS band whose ring fins run the other way is the inner half of the tube" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const r = 10.0;
    const b = 4.0;
    var tc = try testRevolveBand(testRot(2, 0), .{ 0, 0, 0 }, .{ .torus = .{ .p = .{ 0, 0, 0 }, .axis = .{ 0, 0, 1 }, .r = r, .b = b, .x = .{ 1, 0, 0 } } }, r, -b, r, b, 16);
    defer tc.deinit();
    const fs: []TestBody.Face = @constCast(tc.body.f);
    for (fs) |*f| for (f.loops) |l| {
        const u: []TestBody.Use = @constCast(l);
        u[0].fwd = !u[0].fwd;
    };
    fs[0].sense = '+';
    fs[1].sense = '-';
    const got = try testXtSab(arena.allocator(), tc.body);
    if (got == .declined) std.debug.print("declined {s}\n", .{got.declined});
    const sf = got.body.faces[2].surface.spline.sf;
    const kv = sf.knots[1];
    try std.testing.expectApproxEqAbs(std.math.pi, kv[kv.len - 1] - kv[0], 1e-9);
    for (0..17) |j| {
        const v = kv[0] + (kv[kv.len - 1] - kv[0]) * @as(f64, @floatFromInt(j)) / 16;
        const q = testSabSurfaceAt(sf, sf.knots[0][0], v);
        try std.testing.expect(q[0] < r + 1e-9);
        try std.testing.expectApproxEqAbs(b, @sqrt((q[0] - r) * (q[0] - r) + q[2] * q[2]), 1e-9);
    }
}

test "readXtSab: a TORUS bend between two plane caps starts both rings on the inside of the bend" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const r = 10.0;
    const b = 2.0;
    const z = [3]f64{ 0, 0, 1 };
    const xd = [3]f64{ 1, 0, 0 };
    const c0 = [3]f64{ r, 0, 0 };
    const c1 = [3]f64{ 0, 0, r };
    const e = try a.dupe(TestBody.BodyEdge, &.{
        .{ .curve = .{ .circle = .{ .c = c0, .n = z, .x = xd, .r = b } }, .pts = try testArc(a, testRot(0, 0), c0, b, 0, 0, 2 * std.math.pi, 16) },
        .{ .curve = .{ .circle = .{ .c = c1, .n = .{ -1, 0, 0 }, .x = z, .r = b } }, .pts = try testArc(a, testRot(1, -std.math.pi / 2.0), c1, b, 0, 0, 2 * std.math.pi, 16) },
    });
    const U = TestBody.Use;
    const f = try a.dupe(TestBody.Face, &.{
        .{ .s = .{ .plane = .{ .p = c0, .n = z, .x = xd } }, .sense = '-', .loops = try a.dupe([]const U, &.{try a.dupe(U, &.{.{ .e = 0, .fwd = false }})}) },
        .{ .s = .{ .torus = .{ .p = .{ 0, 0, 0 }, .axis = .{ 0, -1, 0 }, .r = r, .b = b, .x = xd } }, .loops = try a.dupe([]const U, &.{ try a.dupe(U, &.{.{ .e = 0, .fwd = true }}), try a.dupe(U, &.{.{ .e = 1, .fwd = false }}) }) },
        .{ .s = .{ .plane = .{ .p = c1, .n = .{ -1, 0, 0 }, .x = z } }, .loops = try a.dupe([]const U, &.{try a.dupe(U, &.{.{ .e = 1, .fwd = true }})}) },
    });
    const bd = (try testXtSab(a, .{ .v = &.{}, .e = e, .f = f })).body;
    try std.testing.expectEqual(@as(usize, 3), bd.faces.len);
    try std.testing.expectEqual(@as(usize, 2), bd.points.len);
    for (bd.points) |p| {
        try std.testing.expectApproxEqAbs(0, p[1], 1e-9);
        try std.testing.expectApproxEqAbs(r - b, @sqrt(p[0] * p[0] + p[2] * p[2]), 1e-9);
    }
}

test "readXtSab: a SPHERE face of one CIRCLE ring loop and no pole loop is a cap to the end of the axis on its side" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    // The td95 hemispheres of one document and of rosetta solid.hemisphere.tilted have no pole vertex.
    const m = testRot(0, 0.7);
    const o = [3]f64{ 3, -2, 5 };
    const r = 10.0;
    const z = testPlace(m, .{ 0, 0, 0 }, .{ 0, 0, 1 });
    const x = testPlace(m, .{ 0, 0, 0 }, .{ 1, 0, 0 });
    const U = TestBody.Use;
    for ([_]f64{ 1, -1 }) |up| {
        const h0 = -up * 3;
        const rho = @sqrt(r * r - h0 * h0);
        const c0 = testPlace(m, o, .{ 0, 0, h0 });
        const e = try a.dupe(TestBody.BodyEdge, &.{
            .{ .curve = .{ .circle = .{ .c = c0, .n = z, .x = x, .r = rho } }, .pts = try testArc(a, m, o, rho, h0, 0, 2 * std.math.pi, 16) },
        });
        const f = try a.dupe(TestBody.Face, &.{
            .{ .s = .{ .plane = .{ .p = c0, .n = z, .x = x } }, .sense = if (up > 0) '-' else '+', .loops = try a.dupe([]const U, &.{try a.dupe(U, &.{.{ .e = 0, .fwd = up < 0 }})}) },
            .{ .s = .{ .sphere = .{ .p = testPlace(m, o, .{ 0, 0, 0 }), .axis = z, .r = r, .x = x } }, .loops = try a.dupe([]const U, &.{try a.dupe(U, &.{.{ .e = 0, .fwd = up > 0 }})}) },
        });
        const got = try testXtSab(a, .{ .v = &.{}, .e = e, .f = f });
        if (got == .declined) std.debug.print("declined {s}\n", .{got.declined});
        const bd = got.body;
        try std.testing.expectEqual(@as(usize, 2), bd.faces.len);
        try std.testing.expectEqual(@as(usize, 2), bd.edges.len);
        try std.testing.expectEqual(@as(usize, 2), bd.points.len);
        try std.testing.expect(dist3(bd.points[1], testPlace(m, o, .{ 0, 0, up * r })) < 1e-9);
        const sf = bd.faces[1].surface.spline.sf;
        try std.testing.expectEqual([2]bool{ true, false }, sf.closed);
        const ku = sf.knots[0];
        const kv = sf.knots[1];
        for (0..17) |i| for (0..17) |j| {
            const u = ku[0] + (ku[ku.len - 1] - ku[0]) * @as(f64, @floatFromInt(i)) / 16;
            const w = kv[0] + (kv[kv.len - 1] - kv[0]) * @as(f64, @floatFromInt(j)) / 16;
            const d = sub3(testSabSurfaceAt(sf, u, w), testPlace(m, o, .{ 0, 0, 0 }));
            try std.testing.expectApproxEqAbs(r, len3(d), 1e-9);
            try std.testing.expect(up * dot3(d, z) > up * h0 - 1e-9);
        };
    }
}

test "readXtSab: a SPHERE face with no loop is the whole sphere with a seam from pole to pole" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    // rosetta solid.sphere.offset: the reference solid has 1 face, 1 edge and 2 vertices.
    const m = testRot(0, 0.7);
    const o = [3]f64{ 3, -2, 5 };
    const r = 10.0;
    const z = testPlace(m, .{ 0, 0, 0 }, .{ 0, 0, 1 });
    const f = try a.dupe(TestBody.Face, &.{
        .{ .s = .{ .sphere = .{ .p = testPlace(m, o, .{ 0, 0, 0 }), .axis = z, .r = r, .x = testPlace(m, .{ 0, 0, 0 }, .{ 1, 0, 0 }) } }, .loops = &.{} },
    });
    const got = try testXtSab(a, .{ .v = &.{}, .e = &.{}, .f = f });
    if (got == .declined) std.debug.print("declined {s}\n", .{got.declined});
    const bd = got.body;
    try std.testing.expectEqual(@as(usize, 1), bd.faces.len);
    try std.testing.expectEqual(@as(usize, 1), bd.edges.len);
    try std.testing.expectEqual(@as(usize, 2), bd.points.len);
    try std.testing.expect(dist3(bd.points[bd.edges[0].v[0]], testPlace(m, o, .{ 0, 0, -r })) < 1e-9);
    try std.testing.expect(dist3(bd.points[bd.edges[0].v[1]], testPlace(m, o, .{ 0, 0, r })) < 1e-9);
    const sf = bd.faces[0].surface.spline.sf;
    try std.testing.expectEqual([2]bool{ true, false }, sf.closed);
    const ku = sf.knots[0];
    const kv = sf.knots[1];
    for (0..17) |i| for (0..17) |j| {
        const u = ku[0] + (ku[ku.len - 1] - ku[0]) * @as(f64, @floatFromInt(i)) / 16;
        const w = kv[0] + (kv[kv.len - 1] - kv[0]) * @as(f64, @floatFromInt(j)) / 16;
        try std.testing.expectApproxEqAbs(r, len3(sub3(testSabSurfaceAt(sf, u, w), testPlace(m, o, .{ 0, 0, 0 }))), 1e-9);
    };
}

/// The csg.intersect shape: the sphere of radius `r` at the origin, cut by the planes z = `zc`
/// and x = `xc`. Two arcs meet the line where the planes cross at A (y > 0) and B.
fn testSphereTwoCuts(a: Allocator, r: f64, zc: f64, xc: f64, axis: [3]f64, sx: [3]f64, n: usize) !TestBody {
    const yv = @sqrt(r * r - zc * zc - xc * xc);
    const pa = [3]f64{ xc, yv, zc };
    const pb = [3]f64{ xc, -yv, zc };
    const rz = @sqrt(r * r - zc * zc);
    const rx = @sqrt(r * r - xc * xc);
    // Arc 0 on the circle z = zc from A to B through x < xc, counterclockwise about +z.
    const ta = std.math.atan2(yv, xc);
    const p0 = try a.alloc([3]f64, n + 1);
    for (p0, 0..) |*q, i| {
        const t = ta + (2 * std.math.pi - 2 * ta) * @as(f64, @floatFromInt(i)) / @as(f64, @floatFromInt(n));
        q.* = .{ rz * @cos(t), rz * @sin(t), zc };
    }
    // Arc 1 on the circle x = xc, (y, z) = rx (cos s, sin s), from B to A through z < zc.
    const sa = std.math.atan2(zc, yv);
    const sb = std.math.atan2(zc, -yv) - 2 * std.math.pi;
    const p1 = try a.alloc([3]f64, n + 1);
    for (p1, 0..) |*q, i| {
        const t = sb + (sa - sb) * @as(f64, @floatFromInt(i)) / @as(f64, @floatFromInt(n));
        q.* = .{ xc, rx * @cos(t), rx * @sin(t) };
    }
    p0[0] = pa;
    p0[n] = pb;
    p1[0] = pb;
    p1[n] = pa;
    const v = try a.dupe([3]f64, &.{ pa, pb });
    const e = try a.dupe(TestBody.BodyEdge, &.{
        .{ .curve = .{ .circle = .{ .c = .{ 0, 0, zc }, .n = .{ 0, 0, 1 }, .x = .{ 1, 0, 0 }, .r = rz } }, .a = 0, .b = 1, .pts = p0 },
        .{ .curve = .{ .circle = .{ .c = .{ xc, 0, 0 }, .n = .{ 1, 0, 0 }, .x = .{ 0, 1, 0 }, .r = rx } }, .a = 1, .b = 0, .pts = p1 },
        .{ .curve = .line, .a = 0, .b = 1, .pts = try a.dupe([3]f64, &.{ pa, pb }) },
    });
    const U = TestBody.Use;
    const f = try a.dupe(TestBody.Face, &.{
        .{ .s = .{ .plane = .{ .p = .{ 0, 0, zc }, .n = .{ 0, 0, 1 }, .x = .{ 1, 0, 0 } } }, .loops = try a.dupe([]const U, &.{try a.dupe(U, &.{ .{ .e = 0, .fwd = true }, .{ .e = 2, .fwd = false } })}) },
        .{ .s = .{ .plane = .{ .p = .{ xc, 0, 0 }, .n = .{ 1, 0, 0 }, .x = .{ 0, 1, 0 } } }, .loops = try a.dupe([]const U, &.{try a.dupe(U, &.{ .{ .e = 1, .fwd = true }, .{ .e = 2, .fwd = true } })}) },
        .{ .s = .{ .sphere = .{ .p = .{ 0, 0, 0 }, .axis = axis, .r = r, .x = sx } }, .loops = try a.dupe([]const U, &.{try a.dupe(U, &.{ .{ .e = 0, .fwd = false }, .{ .e = 1, .fwd = false } })}) },
    });
    return .{ .v = v, .e = e, .f = f };
}

test "sab_mesh.faces: a sphere cut by two planes meshes with no triangle past a plane by more than tol" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    // The sphere's axis lies 1.4 rad off z, so neither cut circle is a u or v line of its
    // surface: a straight (u, v) segment between two loop points leaves the circle. Before
    // the (u, v) chord test the sphere face reached 0.0142 past the plane z = 1.5 at tol 0.01.
    const th = 1.4;
    const body = try testSphereTwoCuts(a, 7.5, 1.5, 4.75, .{ @sin(th), 0, @cos(th) }, .{ 0, 1, 0 }, 64);
    const got = try testXtSab(a, body);
    if (got == .declined) std.debug.print("declined {s}\n", .{got.declined});
    const tol = 0.01;
    var decline: ?main.sab_mesh.Decline = null;
    const tris = (try main.sab_mesh.faces(std.testing.allocator, got.body, tol, &decline)) orelse {
        std.debug.print("declined face {d}: {s}\n", .{ decline.?.face, decline.?.why });
        return error.TestUnexpectedResult;
    };
    defer std.testing.allocator.free(tris);
    try std.testing.expect(tris.len > 1000);
    var over: f64 = 0;
    for (tris) |t| for (t.v) |p| {
        over = @max(over, @max(p[2] - 1.5, p[0] - 4.75));
    };
    if (over > tol) std.debug.print("a vertex lies {d} past a plane\n", .{over});
    try std.testing.expect(over <= tol);
}

test "sab_mesh.faces: a face whose refined loops go over the loop budget meshes with its chord samples" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    // The two-cut sphere with a loop budget of 3 points: every face goes over it, so each
    // meshes on the samples of the chord test alone, as before the (u, v) test, and the sphere
    // face reaches 0.0142 past the plane z = 1.5 again. Without the fallback the refined loops
    // would go to bspline_trim and a face over its budget would refuse with trim_loop_points.
    const th = 1.4;
    const body = try testSphereTwoCuts(a, 7.5, 1.5, 4.75, .{ @sin(th), 0, @cos(th) }, .{ 0, 1, 0 }, 64);
    const got = try testXtSab(a, body);
    const tol = 0.01;
    var decline: ?main.sab_mesh.Decline = null;
    const tris = (try main.sab_mesh.facesIn(std.testing.allocator, got.body, tol, &decline, .{ .loop = 3, .total = 3 })) orelse {
        std.debug.print("declined face {d}: {s}\n", .{ decline.?.face, decline.?.why });
        return error.TestUnexpectedResult;
    };
    defer std.testing.allocator.free(tris);
    var over: f64 = 0;
    for (tris) |t| for (t.v) |p| {
        over = @max(over, @max(p[2] - 1.5, p[0] - 4.75));
    };
    try std.testing.expect(over > tol);
}

test "readXtSab: a SPUN_SURF of a circle touching its axis, with no loop, is the whole horn torus with a seam from the axis point back to it" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    // rosetta solid.sweep.circle: an ELLIPSE of equal radii, turned about an axis in its plane
    // as far from its centre as its radius. Vectorworks writes it as 1664 3DFACE.
    const m = testRot(0, 0.7);
    const o = [3]f64{ 3, -2, 5 };
    const b = 4.25;
    const ax = testPlace(m, .{ 0, 0, 0 }, .{ 0, -1, 0 });
    const f = try a.dupe(TestBody.Face, &.{
        .{ .s = .{ .spun = .{ .base = testPlace(m, o, .{ 0, 0, 0 }), .axis = ax, .c = testPlace(m, o, .{ 0, 0, b }), .n = testPlace(m, .{ 0, 0, 0 }, .{ -1, 0, 0 }), .x = testPlace(m, .{ 0, 0, 0 }, .{ 0, 1, 0 }), .r = b, .minor = b } }, .loops = &.{} },
    });
    const got = try testXtSab(a, .{ .v = &.{}, .e = &.{}, .f = f });
    if (got == .declined) std.debug.print("declined {s}\n", .{got.declined});
    const bd = got.body;
    try std.testing.expectEqual(@as(usize, 1), bd.faces.len);
    try std.testing.expectEqual(@as(usize, 1), bd.edges.len);
    // The seam runs from the axis point around the profile and back to the same point.
    try std.testing.expectEqual(@as(usize, 1), bd.points.len);
    try std.testing.expect(dist3(bd.points[0], o) < 1e-9);
    const sf = bd.faces[0].surface.spline.sf;
    try std.testing.expectEqual([2]bool{ true, false }, sf.closed);
    const ku = sf.knots[0];
    const kv = sf.knots[1];
    for (0..17) |i| for (0..17) |j| {
        const u = ku[0] + (ku[ku.len - 1] - ku[0]) * @as(f64, @floatFromInt(i)) / 16;
        const w = kv[0] + (kv[kv.len - 1] - kv[0]) * @as(f64, @floatFromInt(j)) / 16;
        // A point of the torus: its distance from the axis and its height along it lie on the
        // profile circle of radius b about (b, 0).
        const d = sub3(testSabSurfaceAt(sf, u, w), o);
        const h = dot3(d, ax);
        const rho = len3(sub3(d, scale3(ax, h)));
        try std.testing.expectApproxEqAbs(b, @sqrt((rho - b) * (rho - b) + h * h), 1e-9);
    };
}

test "complete export: a whole horn torus with no edge section is a spline 3DSOLID with solids on and 3DFACE only with --vw-acis=0" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    // rosetta solid.sweep.circle: one wire point (section 0), no section 13 and the XT body
    // (section 19), so the solid declines as bad_sections. Its one face is the horn torus of the test above.
    const m = testRot(0, 0.7);
    const o = [3]f64{ 3, -2, 5 };
    const b = 4.25;
    const ax = testPlace(m, .{ 0, 0, 0 }, .{ 0, -1, 0 });
    const f = try a.dupe(TestBody.Face, &.{
        .{ .s = .{ .spun = .{ .base = testPlace(m, o, .{ 0, 0, 0 }), .axis = ax, .c = testPlace(m, o, .{ 0, 0, b }), .n = testPlace(m, .{ 0, 0, 0 }, .{ -1, 0, 0 }), .x = testPlace(m, .{ 0, 0, 0 }, .{ 0, 1, 0 }), .r = b, .minor = b } }, .loops = &.{} },
    });
    var xt = std.ArrayList(u8).empty;
    defer xt.deinit(std.testing.allocator);
    try testCurvedXt(&xt, .{ .v = &.{}, .e = &.{}, .f = f });
    // Solids on, then solids on without spline solids, then --vw-acis=0 (which turns spline
    // solids off).
    for ([_][2]bool{ .{ true, true }, .{ true, false }, .{ false, false } }) |mode| {
        var c = TestCensus.init();
        defer c.deinit();
        c.acis = mode[0];
        _ = try c.layer(1, 1);
        const owner = try c.s.node(300, csg_tree_node);
        _ = try testCsgNode(&c.s.buf, &.{ .{ 0, std.mem.asBytes(&o) }, .{ 19, xt.items } });
        try c.s.end();
        try c.finish(16, &.{});
        const t = try TestComplete.runWith(&c, &.{}, mesh_document_entries, .archive, mode[1]);
        defer t.deinit();
        const solids = TestComplete.count(t.ent.written(), "\n3DSOLID\n");
        const faces = TestComplete.count(t.ent.written(), "\n3DFACE\n");
        if (mode[1]) {
            try std.testing.expectEqual(@as(usize, 1), solids);
            try std.testing.expectEqualStrings("spline_solid", t.row(owner).?.representation.?);
        } else try std.testing.expectEqual(@as(usize, 0), solids);
        // Only the export without solids writes the faces.
        if (mode[0]) try std.testing.expectEqual(@as(usize, 0), faces) else {
            try std.testing.expect(faces > 100);
            try std.testing.expectEqualStrings("xt_faces", t.row(owner).?.representation.?);
        }
    }
}

test "complete export: with --vw-acis=0 a body with no edge section and no horn torus face writes no 3DFACE" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    // A whole sphere, which readXtSab reads with a seam from pole to pole and sab_mesh meshes, in
    // the sections of the horn torus test above: it declines as bad_sections, and only a horn
    // torus takes the XT faces.
    const m = testRot(0, 0.7);
    const o = [3]f64{ 3, -2, 5 };
    const f = try a.dupe(TestBody.Face, &.{
        .{ .s = .{ .sphere = .{ .p = o, .axis = testPlace(m, .{ 0, 0, 0 }, .{ 0, 0, 1 }), .r = 5, .x = testPlace(m, .{ 0, 0, 0 }, .{ 1, 0, 0 }) } }, .loops = &.{} },
    });
    var xt = std.ArrayList(u8).empty;
    defer xt.deinit(std.testing.allocator);
    try testCurvedXt(&xt, .{ .v = &.{}, .e = &.{}, .f = f });
    var c = TestCensus.init();
    defer c.deinit();
    c.acis = false;
    _ = try c.layer(1, 1);
    const owner = try c.s.node(300, csg_tree_node);
    _ = try testCsgNode(&c.s.buf, &.{ .{ 0, std.mem.asBytes(&o) }, .{ 19, xt.items } });
    try c.s.end();
    try c.finish(16, &.{});
    const t = try TestComplete.runWith(&c, &.{}, mesh_document_entries, .archive, false);
    defer t.deinit();
    try std.testing.expectEqual(@as(usize, 0), TestComplete.count(t.ent.written(), "\n3DFACE\n"));
    try std.testing.expect(t.row(owner).?.representation == null or !std.mem.eql(u8, t.row(owner).?.representation.?, "xt_faces"));
}

test "readXtSab: a TORUS with no loop and its major radius above its minor is the whole ring torus, cut along two seams that meet at one vertex" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    // rosetta plugin.combined.09's Torus Object, and the races of two bearings: one face, no loop.
    // Vectorworks writes it as one face with one loop of two edges at one vertex.
    const m = testRot(0, 0.7);
    const o = [3]f64{ 3, -2, 5 };
    const r = 6.0;
    const b = 1.5;
    const ax = testPlace(m, .{ 0, 0, 0 }, .{ 0, 0, 1 });
    for ([2]bool{ false, true }) |rev| {
        const f = try a.dupe(TestBody.Face, &.{
            .{ .s = .{ .torus = .{ .p = o, .axis = ax, .r = r, .b = b, .x = testPlace(m, .{ 0, 0, 0 }, .{ 1, 0, 0 }) } }, .loops = &.{}, .sense = if (rev) '-' else '+' },
        });
        const got = try testXtSab(a, .{ .v = &.{}, .e = &.{}, .f = f });
        if (got == .declined) std.debug.print("declined {s}\n", .{got.declined});
        const bd = got.body;
        try std.testing.expectEqual(@as(usize, 1), bd.faces.len);
        try std.testing.expectEqual(@as(usize, 2), bd.edges.len);
        try std.testing.expectEqual(@as(usize, 1), bd.points.len);
        try std.testing.expectEqual(@as(usize, 4), bd.coedges.len);
        const sf = bd.faces[0].surface.spline.sf;
        try std.testing.expectEqual([2]bool{ true, true }, sf.closed);
        // The pcurves run once around the whole (u, v) rectangle, clockwise on a reversed face.
        const full = (sf.knots[0][sf.knots[0].len - 1] - sf.knots[0][0]) * (sf.knots[1][sf.knots[1].len - 1] - sf.knots[1][0]);
        try std.testing.expectApproxEqRel(if (rev) -full else full, try testRingLoop(bd, 0), 1e-9);
        for (0..17) |i| for (0..17) |j| {
            const u = sf.knots[0][0] + (sf.knots[0][sf.knots[0].len - 1] - sf.knots[0][0]) * @as(f64, @floatFromInt(i)) / 16;
            const w = sf.knots[1][0] + (sf.knots[1][sf.knots[1].len - 1] - sf.knots[1][0]) * @as(f64, @floatFromInt(j)) / 16;
            // A point of the torus lies b from the circle of radius r about the axis.
            const d = sub3(testSabSurfaceAt(sf, u, w), o);
            const h = dot3(d, ax);
            const rho = len3(sub3(d, scale3(ax, h)));
            try std.testing.expectApproxEqAbs(b, @sqrt((rho - r) * (rho - r) + h * h), 1e-9);
        };
        // Both seams start and end at the vertex, on the torus.
        for (bd.edges) |e| try std.testing.expectEqual([2]usize{ 0, 0 }, e.v);
        var sab: std.ArrayList(u8) = .empty;
        defer sab.deinit(std.testing.allocator);
        try writeSabBody(std.testing.allocator, &sab, bd, .{ 0, 0, 0 });
        try std.testing.expectEqual(@as(usize, 4), std.mem.count(u8, sab.items, "exp_par_cur"));
    }
}

test "readXtSab: a SPUN_SURF of an ellipse of unequal radii declines other_face" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const f = try a.dupe(TestBody.Face, &.{
        .{ .s = .{ .spun = .{ .base = .{ 0, 0, 0 }, .axis = .{ 0, -1, 0 }, .c = .{ 0, 0, 4.25 }, .n = .{ -1, 0, 0 }, .x = .{ 0, 1, 0 }, .r = 4.25, .minor = 3 } }, .loops = &.{} },
    });
    try std.testing.expectEqualStrings("other_face", (try testXtSab(a, .{ .v = &.{}, .e = &.{}, .f = f })).declined);
}

test "sabMove: turns and moves the points, planes and spline nets of a body" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var tc = try testCylinder(testRot(2, 0), .{ 0, 0, 0 }, .{ 0, 0, 0 }, 10, 20, 16);
    defer tc.deinit();
    const bd = (try testXtSab(a, tc.body)).body;
    const m = testRot(0, 0.7);
    const rows = [3][3]f64{ testPlace(m, .{ 0, 0, 0 }, .{ 1, 0, 0 }), testPlace(m, .{ 0, 0, 0 }, .{ 0, 1, 0 }), testPlace(m, .{ 0, 0, 0 }, .{ 0, 0, 1 }) };
    const o = [3]f64{ 3, -2, 5 };
    const mv = try sabMove(a, bd, rows, o);
    for (bd.points, mv.points) |p, q| try std.testing.expect(dist3(testPlace(m, o, p), q) < 1e-9);
    for (bd.faces, mv.faces) |f, g| switch (f.surface) {
        .plane => |pl| {
            try std.testing.expect(dist3(testPlace(m, o, pl.p), g.surface.plane.p) < 1e-9);
            try std.testing.expect(dist3(testPlace(m, .{ 0, 0, 0 }, pl.n), g.surface.plane.n) < 1e-9);
        },
        .spline => |sp| for (sp.sf.points, g.surface.spline.sf.points) |p, q| try std.testing.expect(dist3(testPlace(m, o, p), q) < 1e-9),
    };
}

test "readXtSab: a CONE band whose ring fins put the face above its high ring declines as ring_sense" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const c = 1.0 / @sqrt(1.25);
    var tc = try testRevolveBand(testRot(2, 0), .{ 0, 0, 0 }, .{ .cone = .{ .p = .{ 0, 0, 0 }, .axis = .{ 0, 0, 1 }, .r = 10, .sin = -0.5 * c, .cos = c, .x = .{ 1, 0, 0 } } }, 10, 0, 6, 8, 16);
    defer tc.deinit();
    const fs: []TestBody.Face = @constCast(tc.body.f);
    for (fs) |f| for (f.loops) |l| {
        const u: []TestBody.Use = @constCast(l);
        u[0].fwd = !u[0].fwd;
    };
    try std.testing.expectEqualStrings("ring_sense", (try testXtSab(arena.allocator(), tc.body)).declined);
}

test "readXtSab: a whole cylinder between a CIRCLE ring and a tilted ELLIPSE ring is one closed face with a seam" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const r = 10.0;
    const h = 20.0;
    const tilt = 0.3;
    var tc = try testCylinder(testRot(2, 0), .{ 0, 0, 0 }, .{ 0, 0, 0 }, r, h, 16);
    defer tc.deinit();
    // The top plane turns about the y axis through (0, 0, h).
    const n = [3]f64{ @sin(tilt), 0, @cos(tilt) };
    const xa = [3]f64{ @cos(tilt), 0, -@sin(tilt) };
    const e: []TestBody.BodyEdge = @constCast(tc.body.e);
    e[1].curve = .{ .ellipse = .{ .c = .{ 0, 0, h }, .n = n, .x = xa, .r = r / @cos(tilt), .minor = r } };
    const pts: [][3]f64 = @constCast(e[1].pts);
    for (pts, 0..) |*q, i| {
        const t = 2 * std.math.pi * @as(f64, @floatFromInt(i)) / @as(f64, @floatFromInt(pts.len - 1));
        q.* = .{ r * @cos(t), r * @sin(t), h - r * @cos(t) * @tan(tilt) };
    }
    pts[pts.len - 1] = pts[0];
    const fs: []TestBody.Face = @constCast(tc.body.f);
    fs[1].s.plane = .{ .p = .{ 0, 0, h }, .n = n, .x = xa };
    const got = try testXtSab(arena.allocator(), tc.body);
    if (got == .declined) std.debug.print("declined {s}\n", .{got.declined});
    const b = got.body;
    try std.testing.expectEqual(@as(usize, 3), b.faces.len);
    try std.testing.expectEqual(@as(usize, 3), b.edges.len);
    try std.testing.expectEqual(@as(usize, 6), b.coedges.len);
    const sf = b.faces[2].surface.spline.sf;
    try std.testing.expectEqual([2]bool{ true, false }, sf.closed);
    // The ellipse ring lies on the cylinder and on the top plane, and starts at angle 0.
    const top = b.edges[1];
    const c = top.curve.spline;
    for (0..33) |i| {
        const t = top.t[0] + (top.t[1] - top.t[0]) * @as(f64, @floatFromInt(i)) / 32;
        const p = testSplineAt(3, c.degree, c.knots, c.points, c.weights, t);
        try std.testing.expectApproxEqAbs(r, @sqrt(p[0] * p[0] + p[1] * p[1]), 1e-9);
        try std.testing.expectApproxEqAbs(@as(f64, 0), dot3(sub3(p, .{ 0, 0, h }), n), 1e-9);
    }
    for ([3]f64{ r, 0, h - r * @tan(tilt) }, b.points[top.v[0]]) |want, q| try std.testing.expectApproxEqAbs(want, q, 1e-9);
    // The seam runs from the bottom ring to the top ring at angle 0, and the pcurves run once
    // counterclockwise around the (angle, height) region between them.
    const seam = b.edges[2];
    const urange = sf.knots[0][sf.knots[0].len - 1] - sf.knots[0][0];
    try std.testing.expectApproxEqRel(urange * (seam.t[1] - seam.t[0]), try testRingLoop(b, 2), 1e-9);
    // testRingLoop reads the pcurve ends only. Inside, each pcurve of the side maps onto its edge.
    var pcurves: usize = 0;
    for (b.coedges) |cd| {
        if (b.loops[cd.loop].face != 2) continue;
        const ed = b.edges[cd.edge];
        pcurves += 1;
        for (0..17) |i| {
            const s = @as(f64, @floatFromInt(i)) / 16;
            const t = ed.t[0] + (ed.t[1] - ed.t[0]) * s;
            const uv = switch (cd.pcurve.?) {
                .line => |l| [2]f64{ l[0][0] + (l[1][0] - l[0][0]) * s, l[0][1] + (l[1][1] - l[0][1]) * s },
                .spline => |q| testSplineAt(2, 3, q.knots, q.points, null, t),
            };
            const want = switch (ed.curve) {
                .line => |l| [3]f64{ l.p[0] + t * l.d[0], l.p[1] + t * l.d[1], l.p[2] + t * l.d[2] },
                .spline => |q| testSplineAt(3, q.degree, q.knots, q.points, q.weights, t),
            };
            try std.testing.expect(dist3(testSabSurfaceAt(sf, uv[0], uv[1]), want) < sab_fit_tol);
        }
    }
    try std.testing.expectEqual(@as(usize, 4), pcurves);
}

test "readXtSab: a ring inside the open range of a closed B_SURFACE is the iso-curve there, and the seam stops at it" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const U = TestBody.Use;
    const r = 10;
    const h = 20;
    const c = 4;
    const z = [3]f64{ 0, 0, 1 };
    const x = [3]f64{ 1, 0, 0 };
    // The net runs from z = 0 to h, but the bottom cap cuts it at z = c.
    var es: [2]TestBody.BodyEdge = undefined;
    for (&es, [2]f64{ c, h }) |*e, zz| e.* = .{ .curve = .{ .circle = .{ .c = .{ 0, 0, zz }, .n = z, .x = x, .r = r } }, .pts = try testArc(a, testRot(2, 0), .{ 0, 0, 0 }, r, zz, 0, 2 * std.math.pi, 16) };
    const sq = [9][2]f64{ .{ 1, 0 }, .{ 1, -1 }, .{ 0, -1 }, .{ -1, -1 }, .{ -1, 0 }, .{ -1, 1 }, .{ 0, 1 }, .{ 1, 1 }, .{ 1, 0 } };
    var net: [18][3]f64 = undefined;
    var ws: [18]f64 = undefined;
    for (0..2) |iu| for (sq, 0..) |q, iv| {
        net[iu * 9 + iv] = .{ r * q[0], r * q[1], @as(f64, @floatFromInt(iu)) * h };
        ws[iu * 9 + iv] = if (iv % 2 == 1) std.math.sqrt1_2 else 1;
    };
    const fs = [_]TestBody.Face{
        .{ .s = .{ .bnet = .{ .n = .{ 2, 9 }, .pts = &net, .w = &ws, .knots = .{ &.{ 0, 1 }, &.{ 0, 1, 2, 3, 4 } }, .mult = .{ &.{ 2, 2 }, &.{ 3, 2, 2, 2, 3 } }, .closed = .{ false, true } } }, .loops = &.{ &[_]U{.{ .e = 0, .fwd = true }}, &[_]U{.{ .e = 1, .fwd = false }} } },
        .{ .s = .{ .plane = .{ .p = .{ 0, 0, c }, .n = z, .x = x } }, .sense = '-', .loops = &.{&[_]U{.{ .e = 0, .fwd = false }}} },
        .{ .s = .{ .plane = .{ .p = .{ 0, 0, h }, .n = z, .x = x } }, .loops = &.{&[_]U{.{ .e = 1, .fwd = true }}} },
    };
    const got = try testXtSab(a, .{ .v = &.{}, .e = &es, .f = &fs });
    if (got == .declined) std.debug.print("declined {s}\n", .{got.declined});
    const b = got.body;
    try std.testing.expectEqual(@as(usize, 3), b.edges.len);
    try std.testing.expectEqual(@as(usize, 6), b.coedges.len);
    // The seam is the net's v = 0 column from u = c / h, at the ring's vertex, to u = 1.
    const seam = b.edges[2];
    try std.testing.expectApproxEqAbs(@as(f64, c) / h, seam.t[0], 1e-9);
    try std.testing.expectEqual(@as(f64, 1), seam.t[1]);
    for ([2][3]f64{ .{ r, 0, c }, .{ r, 0, h } }, seam.v) |want, vi| for (want, b.points[vi]) |p, q| {
        try std.testing.expectApproxEqAbs(p, q, 1e-9);
    };
    // The bottom ring lies on the cylinder at z = c.
    const ring = b.edges[0].curve.spline;
    for (ring.points, ring.weights) |q, w| {
        try std.testing.expectApproxEqAbs(@as(f64, c), q[2], 1e-9);
        try std.testing.expect(w > 0);
    }
    try std.testing.expectApproxEqRel((1 - @as(f64, c) / h) * 4, try testRingLoop(b, 0), 1e-9);
}

test "readXtSab: a ring that is no iso-curve of its closed B_SURFACE declines" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const U = TestBody.Use;
    const r = 10;
    const h = 20;
    const z = [3]f64{ 0, 0, 1 };
    const x = [3]f64{ 1, 0, 0 };
    // The bottom ring is a smaller circle, off the net.
    var es: [2]TestBody.BodyEdge = undefined;
    for (&es, [2]f64{ 0, h }, [2]f64{ r / 2, r }) |*e, zz, rr| e.* = .{ .curve = .{ .circle = .{ .c = .{ 0, 0, zz }, .n = z, .x = x, .r = rr } }, .pts = try testArc(a, testRot(2, 0), .{ 0, 0, 0 }, rr, zz, 0, 2 * std.math.pi, 16) };
    const sq = [9][2]f64{ .{ 1, 0 }, .{ 1, -1 }, .{ 0, -1 }, .{ -1, -1 }, .{ -1, 0 }, .{ -1, 1 }, .{ 0, 1 }, .{ 1, 1 }, .{ 1, 0 } };
    var net: [18][3]f64 = undefined;
    var ws: [18]f64 = undefined;
    for (0..2) |iu| for (sq, 0..) |q, iv| {
        net[iu * 9 + iv] = .{ r * q[0], r * q[1], @as(f64, @floatFromInt(iu)) * h };
        ws[iu * 9 + iv] = if (iv % 2 == 1) std.math.sqrt1_2 else 1;
    };
    const fs = [_]TestBody.Face{
        .{ .s = .{ .bnet = .{ .n = .{ 2, 9 }, .pts = &net, .w = &ws, .knots = .{ &.{ 0, 1 }, &.{ 0, 1, 2, 3, 4 } }, .mult = .{ &.{ 2, 2 }, &.{ 3, 2, 2, 2, 3 } }, .closed = .{ false, true } } }, .loops = &.{ &[_]U{.{ .e = 0, .fwd = true }}, &[_]U{.{ .e = 1, .fwd = false }} } },
        .{ .s = .{ .plane = .{ .p = .{ 0, 0, 0 }, .n = z, .x = x } }, .sense = '-', .loops = &.{&[_]U{.{ .e = 0, .fwd = false }}} },
        .{ .s = .{ .plane = .{ .p = .{ 0, 0, h }, .n = z, .x = x } }, .loops = &.{&[_]U{.{ .e = 1, .fwd = true }}} },
    };
    try std.testing.expectEqualStrings("ring_iso", (try testXtSab(a, .{ .v = &.{}, .e = &es, .f = &fs })).declined);
}

test "readXtSab: a cylinder band between two ring edges on B_SURFACE caps declines" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    var tc = try testBSurfCylinder(10, 20, 16);
    defer tc.deinit();
    try std.testing.expectEqualStrings("ring_surface", (try testXtSab(arena.allocator(), tc.body)).declined);
}

/// The point at `t` of the clamped B-spline of degree `deg` on the expanded `knots`, with
/// `w` null for a polynomial curve. Each control point has `dim` coordinates.
pub fn testSplineAt(comptime dim: usize, deg: usize, knots: []const f64, pts: []const [dim]f64, w: ?[]const f64, t: f64) [dim]f64 {
    const n = pts.len;
    var h: [dim + 1]f64 = @splat(0);
    for (0..n) |i| {
        const b = testBasis(deg, knots, i, t, n);
        const wi = if (w) |ws| ws[i] else 1;
        for (0..dim) |c| h[c] += b * wi * pts[i][c];
        h[dim] += b * wi;
    }
    var out: [dim]f64 = undefined;
    for (0..dim) |c| out[c] = h[c] / h[dim];
    return out;
}

/// Cox-de Boor for basis function `i` of `n`. The last function takes t = the domain end.
fn testBasis(deg: usize, knots: []const f64, i: usize, t: f64, n: usize) f64 {
    if (deg == 0) {
        if (knots[i] <= t and t < knots[i + 1]) return 1;
        return if (t == knots[n] and knots[i] < knots[i + 1] and knots[i + 1] == knots[n]) 1 else 0;
    }
    var r: f64 = 0;
    const d0 = knots[i + deg] - knots[i];
    if (d0 > 0) r += (t - knots[i]) / d0 * testBasis(deg - 1, knots, i, t, n);
    const d1 = knots[i + deg + 1] - knots[i + 1];
    if (d1 > 0) r += (knots[i + deg + 1] - t) / d1 * testBasis(deg - 1, knots, i + 1, t, n);
    return r;
}

pub fn testSabSurfaceAt(sf: SabSurface, u: f64, v: f64) [3]f64 {
    var h: [4]f64 = @splat(0);
    for (0..sf.n[0]) |i| for (0..sf.n[1]) |j| {
        const k = i * sf.n[1] + j;
        const b = testBasis(sf.degree[0], sf.knots[0], i, u, sf.n[0]) * testBasis(sf.degree[1], sf.knots[1], j, v, sf.n[1]) * sf.weight(k);
        for (0..3) |c| h[c] += b * sf.points[k][c];
        h[3] += b;
    };
    return .{ h[0] / h[3], h[1] / h[3], h[2] / h[3] };
}

test "readXtSab: a half cylinder sheet on one B_SURFACE closed in v is one loop of its four edges with no seam" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const U = TestBody.Use;
    const r = 10;
    const h = 20;
    const z = [3]f64{ 0, 0, 1 };
    const x = [3]f64{ 1, 0, 0 };
    const v = [4][3]f64{ .{ r, 0, 0 }, .{ -r, 0, 0 }, .{ r, 0, h }, .{ -r, 0, h } };
    var es: [4]TestBody.BodyEdge = undefined;
    for (es[0..2], 0..) |*e, i| {
        const zz: f64 = if (i == 0) 0 else h;
        const pts = try a.alloc([3]f64, 9);
        for (pts, 0..) |*q, j| {
            const t = std.math.pi * @as(f64, @floatFromInt(j)) / 8;
            q.* = .{ r * @cos(t), r * @sin(t), zz };
        }
        pts[0] = v[2 * i];
        pts[8] = v[2 * i + 1];
        e.* = .{ .curve = .{ .circle = .{ .c = .{ 0, 0, zz }, .n = z, .x = x, .r = r } }, .a = 2 * i, .b = 2 * i + 1, .pts = pts };
    }
    es[2] = .{ .curve = .line, .a = 1, .b = 3, .pts = &.{ v[1], v[3] } };
    es[3] = .{ .curve = .line, .a = 0, .b = 2, .pts = &.{ v[0], v[2] } };
    const sq = [9][2]f64{ .{ 1, 0 }, .{ 1, -1 }, .{ 0, -1 }, .{ -1, -1 }, .{ -1, 0 }, .{ -1, 1 }, .{ 0, 1 }, .{ 1, 1 }, .{ 1, 0 } };
    var net: [18][3]f64 = undefined;
    var ws: [18]f64 = undefined;
    for (0..2) |iu| for (sq, 0..) |q, iv| {
        net[iu * 9 + iv] = .{ r * q[0], r * q[1], @as(f64, @floatFromInt(iu)) * h };
        ws[iu * 9 + iv] = if (iv % 2 == 1) std.math.sqrt1_2 else 1;
    };
    const loop = [_]U{ .{ .e = 3, .fwd = false }, .{ .e = 0, .fwd = true }, .{ .e = 2, .fwd = true }, .{ .e = 1, .fwd = false } };
    const fs = [_]TestBody.Face{
        .{ .s = .{ .bnet = .{ .n = .{ 2, 9 }, .pts = &net, .w = &ws, .knots = .{ &.{ 0, 1 }, &.{ 0, 1, 2, 3, 4 } }, .mult = .{ &.{ 2, 2 }, &.{ 3, 2, 2, 2, 3 } }, .closed = .{ false, true } } }, .loops = &.{&loop} },
    };
    const got = try testXtSab(a, .{ .v = &v, .e = &es, .f = &fs, .region = 'V' });
    if (got == .declined) std.debug.print("declined {s}\n", .{got.declined});
    const b = got.body;
    try std.testing.expectEqual(@as(usize, 4), b.edges.len);
    try std.testing.expectEqual(@as(usize, 1), b.loops.len);
    try std.testing.expectEqual(@as(usize, 4), b.coedges.len);
}

test "readXtSab: a half tube on a SWEPT_SURF across the seam of its section is one face with pcurves on it" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const U = TestBody.Use;
    const r = 10;
    const h = 20;
    const w = std.math.sqrt1_2;
    // The section circle starts at (r, 0), inside the face.
    const ring = [9][2]f64{ .{ 1, 0 }, .{ 1, 1 }, .{ 0, 1 }, .{ -1, 1 }, .{ -1, 0 }, .{ -1, -1 }, .{ 0, -1 }, .{ 1, -1 }, .{ 1, 0 } };
    var sec: [9][3]f64 = undefined;
    for (&sec, ring) |*q, c| q.* = .{ r * c[0], r * c[1], 0 };
    const v = [4][3]f64{ .{ 0, -r, 0 }, .{ 0, r, 0 }, .{ 0, -r, h }, .{ 0, r, h } };
    var es: [4]TestBody.BodyEdge = undefined;
    for (es[0..2], 0..) |*e, i| {
        const zz: f64 = if (i == 0) 0 else h;
        const pts = try a.alloc([3]f64, 9);
        for (pts, 0..) |*q, j| {
            const t = std.math.pi * (@as(f64, @floatFromInt(j)) / 8 - 0.5);
            q.* = .{ r * @cos(t), r * @sin(t), zz };
        }
        pts[0] = v[2 * i];
        pts[8] = v[2 * i + 1];
        const arc = try a.alloc([3]f64, 5);
        for (arc, [5][2]f64{ .{ 0, -1 }, .{ 1, -1 }, .{ 1, 0 }, .{ 1, 1 }, .{ 0, 1 } }) |*q, c| q.* = .{ r * c[0], r * c[1], zz };
        e.* = .{ .curve = .{ .bcurve = .{ .pts = arc, .w = &.{ 1, w, 1, w, 1 }, .knots = &.{ 0, 1, 2 }, .mult = &.{ 3, 2, 3 } } }, .a = 2 * i, .b = 2 * i + 1, .pts = pts };
    }
    es[2] = .{ .curve = .line, .a = 1, .b = 3, .pts = &.{ v[1], v[3] } };
    es[3] = .{ .curve = .line, .a = 0, .b = 2, .pts = &.{ v[0], v[2] } };
    const loop = [_]U{ .{ .e = 3, .fwd = false }, .{ .e = 0, .fwd = true }, .{ .e = 2, .fwd = true }, .{ .e = 1, .fwd = false } };
    const fs = [_]TestBody.Face{.{ .s = .{ .swept = .{
        .section = .{ .pts = &sec, .w = &.{ 1, w, 1, w, 1, w, 1, w, 1 }, .knots = &.{ 0, 1, 2, 3, 4 }, .mult = &.{ 3, 2, 2, 2, 3 }, .closed = true },
        .d = .{ 0, 0, 1 },
    } }, .loops = &.{&loop} }};
    const got = try testXtSab(a, .{ .v = &v, .e = &es, .f = &fs, .region = 'V' });
    if (got == .declined) std.debug.print("declined {s}\n", .{got.declined});
    const b = got.body;
    try std.testing.expectEqual(@as(usize, 1), b.loops.len);
    try std.testing.expectEqual(@as(usize, 4), b.coedges.len);
    const sf = b.faces[0].surface.spline.sf;
    for (b.coedges) |c| {
        const e = b.edges[c.edge];
        for (0..17) |i| {
            const s = @as(f64, @floatFromInt(i)) / 16;
            const t = e.t[0] + (e.t[1] - e.t[0]) * s;
            const uv = switch (c.pcurve.?) {
                .line => |l| [2]f64{ l[0][0] + (l[1][0] - l[0][0]) * s, l[0][1] + (l[1][1] - l[0][1]) * s },
                .spline => |q| testSplineAt(2, 3, q.knots, q.points, null, t),
            };
            const p = testSabSurfaceAt(sf, uv[0], uv[1]);
            const want = switch (e.curve) {
                .line => |l| [3]f64{ l.p[0] + t * l.d[0], l.p[1] + t * l.d[1], l.p[2] + t * l.d[2] },
                .spline => |q| testSplineAt(3, q.degree, q.knots, q.points, q.weights, t),
            };
            try std.testing.expect(dist3(p, want) < sab_fit_tol);
        }
    }
}

test "readXtSab: a B_SURFACE closed in v with no edge and a pole loop at each end gets one loop of a pole-to-pole seam twice" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const r = 10;
    const h = 20;
    const v = [2][3]f64{ .{ 0, 0, 0 }, .{ 0, 0, h } };
    // A double cone: a pole row, a circle row and a pole row, clockwise seen from +z.
    const sq = [9][2]f64{ .{ 1, 0 }, .{ 1, -1 }, .{ 0, -1 }, .{ -1, -1 }, .{ -1, 0 }, .{ -1, 1 }, .{ 0, 1 }, .{ 1, 1 }, .{ 1, 0 } };
    var net: [27][3]f64 = undefined;
    var ws: [27]f64 = undefined;
    for (0..3) |iu| for (sq, 0..) |q, iv| {
        const ring: f64 = if (iu == 1) r else 0;
        net[iu * 9 + iv] = .{ ring * q[0], ring * q[1], @as(f64, @floatFromInt(iu)) * h / 2 };
        ws[iu * 9 + iv] = if (iv % 2 == 1) std.math.sqrt1_2 else 1;
    };
    const fs = [_]TestBody.Face{
        .{ .s = .{ .bnet = .{ .n = .{ 3, 9 }, .pts = &net, .w = &ws, .knots = .{ &.{ 0, 1 }, &.{ 0, 1, 2, 3, 4 } }, .mult = .{ &.{ 3, 3 }, &.{ 3, 2, 2, 2, 3 } }, .closed = .{ false, true } } }, .loops = &.{}, .poles = &.{ 0, 1 } },
    };
    const got = try testXtSab(a, .{ .v = &v, .e = &.{}, .f = &fs });
    if (got == .declined) std.debug.print("declined {s}\n", .{got.declined});
    const b = got.body;
    try std.testing.expectEqual(@as(usize, 1), b.faces.len);
    try std.testing.expectEqual(@as(usize, 1), b.edges.len);
    try std.testing.expectEqual(@as(usize, 1), b.loops.len);
    try std.testing.expectEqual(@as(usize, 2), b.coedges.len);
    for (v, b.edges[0].v) |want, vi| for (want, b.points[vi]) |p, q| {
        try std.testing.expectApproxEqAbs(p, q, 1e-9);
    };
    try std.testing.expectEqual(@as(?usize, 1), b.coedges[0].partner);
    try std.testing.expectEqual(@as(?usize, 0), b.coedges[1].partner);
    try std.testing.expect(!b.coedges[0].reversed and b.coedges[1].reversed);
    try std.testing.expectEqual([2][2]f64{ .{ 0, 0 }, .{ 1, 0 } }, b.coedges[0].pcurve.?.line);
    try std.testing.expectEqual([2][2]f64{ .{ 0, 4 }, .{ 1, 4 } }, b.coedges[1].pcurve.?.line);
    try std.testing.expectEqual([2]i32{ 3, 0 }, b.faces[0].surface.spline.singular);
}

test "readXtSab: a B_SURFACE closed in v with no edge and a pole loop at each end on a reversed face runs up the seam at the high v end" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const r = 10;
    const h = 20;
    const v = [2][3]f64{ .{ 0, 0, 0 }, .{ 0, 0, h } };
    // A double cone: a pole row, a circle row and a pole row, clockwise seen from +z.
    const sq = [9][2]f64{ .{ 1, 0 }, .{ 1, -1 }, .{ 0, -1 }, .{ -1, -1 }, .{ -1, 0 }, .{ -1, 1 }, .{ 0, 1 }, .{ 1, 1 }, .{ 1, 0 } };
    var net: [27][3]f64 = undefined;
    var ws: [27]f64 = undefined;
    for (0..3) |iu| for (sq, 0..) |q, iv| {
        const ring: f64 = if (iu == 1) r else 0;
        net[iu * 9 + iv] = .{ ring * q[0], ring * q[1], @as(f64, @floatFromInt(iu)) * h / 2 };
        ws[iu * 9 + iv] = if (iv % 2 == 1) std.math.sqrt1_2 else 1;
    };
    const fs = [_]TestBody.Face{
        .{ .s = .{ .bnet = .{ .n = .{ 3, 9 }, .pts = &net, .w = &ws, .knots = .{ &.{ 0, 1 }, &.{ 0, 1, 2, 3, 4 } }, .mult = .{ &.{ 3, 3 }, &.{ 3, 2, 2, 2, 3 } }, .closed = .{ false, true } } }, .sense = '-', .loops = &.{}, .poles = &.{ 0, 1 } },
    };
    const got = try testXtSab(a, .{ .v = &v, .e = &.{}, .f = &fs });
    if (got == .declined) std.debug.print("declined {s}\n", .{got.declined});
    const b = got.body;
    try std.testing.expectEqual(@as(usize, 1), b.faces.len);
    try std.testing.expectEqual(@as(usize, 1), b.edges.len);
    try std.testing.expectEqual(@as(usize, 1), b.loops.len);
    try std.testing.expectEqual(@as(usize, 2), b.coedges.len);
    for (v, b.edges[0].v) |want, vi| for (want, b.points[vi]) |p, q| {
        try std.testing.expectApproxEqAbs(p, q, 1e-9);
    };
    try std.testing.expectEqual(@as(?usize, 1), b.coedges[0].partner);
    try std.testing.expectEqual(@as(?usize, 0), b.coedges[1].partner);
    try std.testing.expect(!b.coedges[0].reversed and b.coedges[1].reversed);
    try std.testing.expect(b.faces[0].reversed);
    try std.testing.expectEqual([2][2]f64{ .{ 0, 4 }, .{ 1, 4 } }, b.coedges[0].pcurve.?.line);
    try std.testing.expectEqual([2][2]f64{ .{ 0, 0 }, .{ 1, 0 } }, b.coedges[1].pcurve.?.line);
}

test "readXtSab: an edge with no curve that starts on the seam of a closed B_SURFACE states the deviation from its SP_CURVE" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const U = TestBody.Use;
    const r = 10;
    const h = 20;
    const z = [3]f64{ 0, 0, 1 };
    const x = [3]f64{ 1, 0, 0 };
    const c = std.math.sqrt1_2 * r;
    // A sheet on the cylinder between the seam and 45°. The edge with no curve runs from the
    // seam at z = 0 to 45° at z = h. One document's curved planter walls have such edges.
    const v = [3][3]f64{ .{ r, 0, 0 }, .{ c, c, h }, .{ r, 0, h } };
    const arc = try a.alloc([3]f64, 9);
    for (arc, 0..) |*q, j| {
        const t = std.math.pi / 4.0 * @as(f64, @floatFromInt(j)) / 8;
        q.* = .{ r * @cos(t), r * @sin(t), h };
    }
    arc[0] = v[2];
    arc[8] = v[1];
    const es = [3]TestBody.BodyEdge{
        .{ .curve = .tolerant, .a = 0, .b = 1, .pts = &.{ v[0], v[1] } },
        .{ .curve = .{ .circle = .{ .c = .{ 0, 0, h }, .n = z, .x = x, .r = r } }, .a = 2, .b = 1, .pts = arc },
        .{ .curve = .line, .a = 0, .b = 2, .pts = &.{ v[0], v[2] } },
    };
    const sq = [9][2]f64{ .{ 1, 0 }, .{ 1, -1 }, .{ 0, -1 }, .{ -1, -1 }, .{ -1, 0 }, .{ -1, 1 }, .{ 0, 1 }, .{ 1, 1 }, .{ 1, 0 } };
    var net: [18][3]f64 = undefined;
    var ws: [18]f64 = undefined;
    for (0..2) |iu| for (sq, 0..) |q, iv| {
        net[iu * 9 + iv] = .{ r * q[0], r * q[1], @as(f64, @floatFromInt(iu)) * h };
        ws[iu * 9 + iv] = if (iv % 2 == 1) std.math.sqrt1_2 else 1;
    };
    const sp = TestBody.Sp{ .uv = &.{ .{ 0, 4 }, .{ 1, 3.5 } }, .knots = &.{ 0, 1 }, .mult = &.{ 2, 2 }, .t = .{ 0, 1 } };
    const loop = [_]U{ .{ .e = 0, .fwd = true, .sp = sp }, .{ .e = 1, .fwd = false }, .{ .e = 2, .fwd = false } };
    const fs = [_]TestBody.Face{
        .{ .s = .{ .bnet = .{ .n = .{ 2, 9 }, .pts = &net, .w = &ws, .knots = .{ &.{ 0, 1 }, &.{ 0, 1, 2, 3, 4 } }, .mult = .{ &.{ 2, 2 }, &.{ 3, 2, 2, 2, 3 } }, .closed = .{ false, true } } }, .loops = &.{&loop} },
    };
    const got = try testXtSab(a, .{ .v = &v, .e = &es, .f = &fs, .region = 'V' });
    if (got == .declined) std.debug.print("declined {s}\n", .{got.declined});
    const b = got.body;
    var fitted: usize = 0;
    for (b.edges) |e| if (e.curve == .spline and b.points[e.v[0]][2] != b.points[e.v[1]][2]) {
        try std.testing.expect(e.curve.spline.fitol < 1e-3);
        fitted += 1;
    };
    try std.testing.expectEqual(@as(usize, 1), fitted);
}

test "readXtSab: a face with no loop declines" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    var tc = try testHalfCylinder(testRot(2, 0), .{ 0, 0, 0 }, .{ 0, 0, 0 }, 10, 20, 8);
    defer tc.deinit();
    // The fins of a loopless face are gone too, so a face walked before it declines open_edge.
    const f = try tc.arena.allocator().dupe(TestBody.Face, tc.body.f);
    f[0].loops = &.{};
    var body = tc.body;
    body.f = f;
    try std.testing.expectEqualStrings("face_loop", (try testXtSab(arena.allocator(), body)).declined);
}

test "readXtSab: a half cylinder with a tilted top writes the ELLIPSE edge as an exact arc on the cylinder and the plane" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const r = 10.0;
    const h = 20.0;
    const tilt = 0.5;
    var tc = try testHalfCylinder(testRot(2, 0), .{ 0, 0, 0 }, .{ 0, 0, 0 }, r, h, 8);
    defer tc.deinit();
    // The top plane turns about the y axis, through the top vertices (0, ±r, h).
    const n = [3]f64{ @sin(tilt), 0, @cos(tilt) };
    const xa = [3]f64{ @cos(tilt), 0, -@sin(tilt) };
    const e: []TestBody.BodyEdge = @constCast(tc.body.e);
    e[1].curve = .{ .ellipse = .{ .c = .{ 0, 0, h }, .n = n, .x = xa, .r = r / @cos(tilt), .minor = r } };
    const pts: [][3]f64 = @constCast(e[1].pts);
    for (pts, 0..) |*q, i| {
        const t = -std.math.pi / 2.0 + std.math.pi * @as(f64, @floatFromInt(i)) / @as(f64, @floatFromInt(pts.len - 1));
        q.* = .{ r * @cos(t), r * @sin(t), h - r * @cos(t) * @tan(tilt) };
    }
    pts[0] = tc.body.v[2];
    pts[pts.len - 1] = tc.body.v[3];
    const fs: []TestBody.Face = @constCast(tc.body.f);
    fs[1].s.plane = .{ .p = .{ 0, 0, h }, .n = n, .x = xa };
    const got = try testXtSab(a, tc.body);
    if (got == .declined) std.debug.print("declined {s}\n", .{got.declined});
    const b = got.body;
    try std.testing.expectEqual(@as(usize, 4), b.faces.len);
    try std.testing.expectEqual(@as(usize, 6), b.edges.len);
    var top = false;
    for (b.edges) |ed| if (ed.curve == .spline) {
        const c = ed.curve.spline;
        const p0 = testSplineAt(3, c.degree, c.knots, c.points, c.weights, ed.t[0]);
        if (p0[2] < h / 2) continue;
        top = true;
        for (0..33) |i| {
            const t = ed.t[0] + (ed.t[1] - ed.t[0]) * @as(f64, @floatFromInt(i)) / 32;
            const p = testSplineAt(3, c.degree, c.knots, c.points, c.weights, t);
            try std.testing.expectApproxEqAbs(r, @sqrt(p[0] * p[0] + p[1] * p[1]), 1e-9);
            try std.testing.expectApproxEqAbs(@as(f64, 0), dot3(sub3(p, .{ 0, 0, h }), n), 1e-9);
            try std.testing.expect(p[0] > -1e-9);
        }
    };
    try std.testing.expect(top);
    // Each coedge on the cylinder has a pcurve, and S(pcurve(t)) stays on its edge.
    for (b.coedges) |c| if (c.pcurve) |pc| {
        const sf = b.faces[b.loops[c.loop].face].surface.spline.sf;
        const ed = b.edges[c.edge];
        for (0..17) |i| {
            const s = @as(f64, @floatFromInt(i)) / 16;
            const t = ed.t[0] + (ed.t[1] - ed.t[0]) * s;
            const uv = switch (pc) {
                .line => |l| [2]f64{ l[0][0] + (l[1][0] - l[0][0]) * s, l[0][1] + (l[1][1] - l[0][1]) * s },
                .spline => |q| testSplineAt(2, 3, q.knots, q.points, null, t),
            };
            const want = switch (ed.curve) {
                .line => |l| [3]f64{ l.p[0] + t * l.d[0], l.p[1] + t * l.d[1], l.p[2] + t * l.d[2] },
                .spline => |q| testSplineAt(3, q.degree, q.knots, q.points, q.weights, t),
            };
            try std.testing.expect(dist3(testSabSurfaceAt(sf, uv[0], uv[1]), want) < sab_fit_tol);
        }
    };
}

test "readXtSab: a half CONE writes its cone as a rational spline face on the cone with pcurves on it" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var tc = try testHalfCone(testRot(2, 0), .{ 0, 0, 0 }, 10, 6, 8, 8);
    defer tc.deinit();
    const got = try testXtSab(a, tc.body);
    if (got == .declined) std.debug.print("declined {s}\n", .{got.declined});
    const b = got.body;
    try std.testing.expectEqual(@as(usize, 4), b.faces.len);
    try std.testing.expectEqual(@as(usize, 6), b.edges.len);
    const sf = b.faces[3].surface.spline.sf;
    const ku = sf.knots[0];
    const kv = sf.knots[1];
    for (0..17) |i| for (0..17) |j| {
        const u = ku[0] + (ku[ku.len - 1] - ku[0]) * @as(f64, @floatFromInt(i)) / 16;
        const v = kv[0] + (kv[kv.len - 1] - kv[0]) * @as(f64, @floatFromInt(j)) / 16;
        const p = testSabSurfaceAt(sf, u, v);
        try std.testing.expectApproxEqAbs(10 - 0.5 * p[2], @sqrt(p[0] * p[0] + p[1] * p[1]), 1e-9);
        try std.testing.expect(p[0] > -1e-9 and p[2] > -1e-9 and p[2] < 8 + 1e-9);
    };
    for (b.coedges) |c| {
        if (b.loops[c.loop].face != 3) continue;
        const e = b.edges[c.edge];
        for (0..17) |i| {
            const s = @as(f64, @floatFromInt(i)) / 16;
            const t = e.t[0] + (e.t[1] - e.t[0]) * s;
            const uv = switch (c.pcurve.?) {
                .line => |l| [2]f64{ l[0][0] + (l[1][0] - l[0][0]) * s, l[0][1] + (l[1][1] - l[0][1]) * s },
                .spline => |q| testSplineAt(2, 3, q.knots, q.points, null, t),
            };
            const want = switch (e.curve) {
                .line => |l| [3]f64{ l.p[0] + t * l.d[0], l.p[1] + t * l.d[1], l.p[2] + t * l.d[2] },
                .spline => |q| testSplineAt(3, q.degree, q.knots, q.points, q.weights, t),
            };
            try std.testing.expect(len3(sub3(testSabSurfaceAt(sf, uv[0], uv[1]), want)) < sab_fit_tol);
        }
    }
}
