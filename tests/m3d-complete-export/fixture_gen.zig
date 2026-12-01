// SPDX-License-Identifier: Apache-2.0
// The generator of the fixture streams in tests/m3d-complete-export/fixtures/.
//
// `zig build fixtures -Dfixtures-out=DIR` appends this file to a copy of src/dxf_read.zig, where
// the test helpers it uses live (TestCensus, TestComplete, testCompleteInst and the others), and
// runs its `fixture` tests with DIR as the working directory. Each test builds one synthetic stream
// with those helpers, runs the complete export on it, and writes <name>.stream and <name>.census
// into DIR. tools/check.sh's `fixtures` part compares them byte for byte with the committed files.
// The .stderr and .dxf files of the fixtures are not written here: they are recorded exporter
// output (fixtures/README.md).
//
// The census header of TestCensus holds 64 zeros as file_sha256. The export summary holds the
// sha256 of the empty input. `fxDump` writes the empty-input sha256 into the census header.

const fx_out = "";

/// `TestCensus.finish` with the reference list in a td33 node of 84 + 12 `entries` bytes at
/// the end of the chain. tests/m3d-complete-export/check.zig `Source` finds the list there, as
/// src/complete_export.zig `exportDxf` does. `TestCensus.finish` puts the list past the last node.
fn fxFinish(c: *TestCensus, entries: usize) !void {
    const a = std.testing.allocator;
    try c.s.end();
    const rl = try c.s.node(84 + 12 * entries, 33);
    c.tree = try parseTree(a, c.s.buf.items);
    c.parsed = true;
    c.ref_off = rl;
    c.entries = entries;
    for (1..entries) |r| std.mem.writeInt(u64, c.s.buf.items[rl + 84 + 12 * r ..][0..8], 0x1000 * r, .little);
    for (c.tree.off, c.tree.td) |o, t| {
        if (t != 16) continue;
        if (addrOf(c.s.buf.items, rl, entries, o)) |ad| try c.def_offs.put(ad, o);
    }
    try treeClassify(a, &c.tree, c.s.buf.items, .{ .ref_off = rl, .ref_entries = entries, .def_offs = &c.def_offs });
}
const fx_zero = [_]f64{0} ** 9;

fn fxDump(c: *TestCensus, name: []const u8) !void {
    return fxDumpWith(c, name, &test_census_all);
}

/// The census arguments of the corpus run: the schema and every outer 3D type.
const fx_census_run = [_][]const u8{ "--schema=vwx-census/1", "--td=24", "--td=25", "--td=34", "--td=38", "--td=40", "--td=84", "--td=95", "--td=111", "--td=113" };

/// `fxDump` with the census arguments `argv`.
fn fxDumpWith(c: *TestCensus, name: []const u8, argv: []const []const u8) !void {
    const a = std.testing.allocator;
    const io = std.testing.io;
    var census: std.Io.Writer.Allocating = .init(a);
    defer census.deinit();
    _ = try c.report(argv, &census);
    const zeros = "\"file_sha256\":\"" ++ "0" ** 64 ++ "\"";
    const empty = "\"file_sha256\":\"e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855\"";
    if (std.mem.indexOf(u8, census.written(), zeros) == null) return error.TestUnexpectedResult;
    const cs = try std.mem.replaceOwned(u8, a, census.written(), zeros, empty);
    defer a.free(cs);
    for ([_]struct { []const u8, []const u8 }{
        .{ ".stream", c.s.buf.items },
        .{ ".census", cs },
    }) |f| {
        const p = try std.mem.concat(a, u8, &.{ fx_out, name, f[0] });
        defer a.free(p);
        try std.Io.Dir.cwd().writeFile(io, .{ .sub_path = p, .data = f[1] });
    }
}

/// One definition block. `group` holds the refs that a component group in the definition
/// places. `group_box` adds a box to that group. `places` holds the refs of direct td15 children.
const FxBlock = struct { ref: u16, box: bool = true, group: []const u16 = &.{}, group_box: bool = false, places: []const u16 = &.{} };

/// One layer td15. `m` is the matrix.
const FxInst = struct { ref: u16, m: [9]f64 = test_identity };

fn fxBlocks(c: *TestCensus, blocks: []const FxBlock, order: []const u8) !void {
    for (order) |j| {
        const b = blocks[j];
        _ = try c.container(16, b.ref);
        if (b.box) _ = try c.box();
        if (b.group.len != 0 or b.group_box) {
            const g = try c.container(11, 3);
            c.s.buf.items[g + 0x2f] = 2;
            if (b.group_box) _ = try c.box();
            for (b.group) |x| _ = try testCompleteInst(c, x, test_identity, .{ 0, 0, 0 });
            try c.s.end();
        }
        for (b.places) |x| _ = try testCompleteInst(c, x, test_identity, .{ 0, 0, 0 });
        try c.s.end();
    }
}

/// Write fixture `name` with the design-layer instances `design`, the sheet-layer instances
/// `sheet` and `blocks` in the order `order`.
fn fxWrite(name: []const u8, design: []const FxInst, sheet: []const u16, blocks: []const FxBlock, order: []const u8) !void {
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    for (design) |d| _ = try testCompleteInst(&c, d.ref, d.m, .{ 0, 0, 0 });
    try c.s.end();
    if (sheet.len != 0) {
        _ = try c.layer(2, 2);
        for (sheet) |x| _ = try testCompleteInst(&c, x, test_identity, .{ 0, 0, 0 });
        try c.s.end();
    }
    try fxBlocks(&c, blocks, order);
    try fxFinish(&c, 64);
    const t = try TestComplete.run(&c);
    defer t.deinit();
    try fxDump(&c, name);
}

/// Write `name` in the first block order and `name` with suffix `z` in the reversed order.
fn fxBoth(name: []const u8, design: []const FxInst, sheet: []const u16, blocks: []const FxBlock) !void {
    var order: [8]u8 = undefined;
    for (order[0..blocks.len], 0..) |*x, i| x.* = @intCast(i);
    try fxWrite(name, design, sheet, blocks, order[0..blocks.len]);
    std.mem.reverse(u8, order[0..blocks.len]);
    const a = std.testing.allocator;
    const z = try std.mem.concat(a, u8, &.{ name, "z" });
    defer a.free(z);
    try fxWrite(z, design, sheet, blocks, order[0..blocks.len]);
}

const fx_alt_failed = [_]FxInst{ .{ .ref = 10 }, .{ .ref = 30, .m = fx_zero } };

test "fixture u1 to u5: a definition that places others through a component group, beside a failed instance, in both block orders" {
    try fxBoth("u1", &fx_alt_failed, &.{}, &.{
        .{ .ref = 10, .box = false, .group = &.{11} },
        .{ .ref = 30, .places = &.{11} },
        .{ .ref = 11 },
    });
    try fxBoth("u2", &fx_alt_failed, &.{12}, &.{
        .{ .ref = 10, .box = false, .group = &.{40} },
        .{ .ref = 30, .places = &.{11} },
        .{ .ref = 40, .places = &.{ 11, 41 } },
        .{ .ref = 11, .places = &.{12} },
        .{ .ref = 12 },
        .{ .ref = 41 },
    });
    try fxBoth("u3", &fx_alt_failed, &.{}, &.{
        .{ .ref = 10, .box = false, .group = &.{11} },
        .{ .ref = 30, .places = &.{13} },
        .{ .ref = 11, .places = &.{12} },
        .{ .ref = 12, .places = &.{13} },
        .{ .ref = 13, .places = &.{14} },
        .{ .ref = 14, .places = &.{13} },
    });
    try fxBoth("u4", &.{ .{ .ref = 10 }, .{ .ref = 30, .m = fx_zero }, .{ .ref = 11 } }, &.{12}, &.{
        .{ .ref = 10, .box = false, .group = &.{ 11, 12 } },
        .{ .ref = 30, .places = &.{11} },
        .{ .ref = 11, .places = &.{12} },
        .{ .ref = 12 },
    });
    try fxBoth("u5", &fx_alt_failed, &.{20}, &.{
        .{ .ref = 10, .box = false, .group = &.{22} },
        .{ .ref = 30, .places = &.{23} },
        .{ .ref = 20, .places = &.{21} },
        .{ .ref = 21 },
        .{ .ref = 22 },
        .{ .ref = 23 },
    });
}

/// The `testGroupCause` blocks of src/dxf_read.zig. Definition 11 holds a box and a component
/// group with a box that places 12.
const fx_group = [_]FxBlock{
    .{ .ref = 30, .places = &.{11} },
    .{ .ref = 11, .group = &.{12}, .group_box = true },
    .{ .ref = 12 },
    .{ .ref = 10, .box = false, .group = &.{11} },
};

test "fixture g: the component group routes of testGroupCause" {
    try fxBoth("g-failed", &.{.{ .ref = 30, .m = fx_zero }}, &.{}, &fx_group);
    try fxBoth("g-alternate", &.{.{ .ref = 10 }}, &.{}, &fx_group);
    try fxBoth("g-sheet", &.{}, &.{11}, &fx_group);
    try fxBoth("g-unplaced", &.{}, &.{}, &fx_group);
    try fxBoth("g-mixed", &.{.{ .ref = 30, .m = fx_zero }}, &.{11}, &fx_group);
    try fxBoth("g-written", &.{.{ .ref = 30 }}, &.{}, &fx_group);
}

/// A design-layer td15 with matrix `m30` places definition 30. Definition 30 holds a box and a
/// td86 plug-in with matrix `m86`. The plug-in holds a box and a td15 that places 12.
/// Definition 12 holds a box. Assert the rows of the boxes.
fn fxPlugin(name: []const u8, m30: [9]f64, m86: [9]f64) !void {
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    _ = try testCompleteInst(&c, 30, m30, .{ 0, 0, 0 });
    try c.s.end();
    const d30 = try c.container(16, 30);
    const in_30 = try c.box();
    const pi = try c.s.node(336, parametric_node);
    for (m86, 0..) |x, i| c.s.put(pi + 240 + 8 * i, x);
    const in_86 = try c.box();
    _ = try testCompleteInst(&c, 12, test_identity, .{ 0, 0, 0 });
    try c.s.end();
    try c.s.end();
    const d12 = try c.container(16, 12);
    const in_12 = try c.box();
    try c.s.end();
    try fxFinish(&c, 64);
    const t = try TestComplete.run(&c);
    defer t.deinit();
    if (m30[0] == 0) {
        try testUnreached(t, in_30, d30, "degenerate_transform");
        try testUnreached(t, in_86, d30, "degenerate_transform");
        try testUnreached(t, in_12, d12, "degenerate_transform");
    } else if (std.math.isNan(m86[0])) {
        try std.testing.expectEqual(export_report.Status.exact, t.row(in_30).?.status);
        try testUnreached(t, in_86, d30, "nonfinite_transform");
        try testUnreached(t, in_12, d12, "nonfinite_transform");
    } else {
        try std.testing.expectEqual(export_report.Status.exact, t.row(in_86).?.status);
        try std.testing.expectEqual(export_report.Status.exact, t.row(in_12).?.status);
    }
    try fxDump(&c, name);
}

test "fixture p: a td86 plug-in in a written definition" {
    var nan = test_identity;
    nan[0] = std.math.nan(f64);
    try fxPlugin("p-written", test_identity, test_identity);
    try fxPlugin("p-failed", test_identity, nan);
    try fxPlugin("p-outer", [_]f64{0} ** 9, test_identity);
}

/// A td94 class record with ref `r` and visibility `v` at +182.
fn fxClass(c: *TestCensus, r: u16, v: i16) !usize {
    const co = try c.s.node(class_visibility.record_size, class_visibility.node_type);
    std.mem.writeInt(i16, c.s.buf.items[co + class_visibility.visibility_at ..][0..2], v, .little);
    return c.ref(co, r);
}

/// Set the class ref at +0x20 of the node at `off`.
fn fxSetClass(c: *TestCensus, off: usize, r: u16) usize {
    std.mem.writeInt(u16, c.s.buf.items[off + 0x20 ..][0..2], r, .little);
    return off;
}

/// `test_mesh_quad` moved by `dx` along x.
fn fxQuad(comptime dx: f64) [4][3]f64 {
    var q = test_mesh_quad;
    for (&q) |*p| p[0] += dx;
    return q;
}

// Source identity fixture `s`. Class 50 is hidden and class 51 is visible.
// - Layer 1 is visible. It holds a mesh of class 51, a mesh of class 50, a group of class 50
//   with a mesh of class 51, two td15 of definition 10, the second of class 50, and a td86
//   plug-in with a mesh.
// - Layer 7 is hidden. It holds a mesh and a box.
// - Definition 10 holds a mesh, a box and a mesh of class 50.
test "fixture s: source identity and visibility" {
    var c = TestCensus.init();
    defer c.deinit();
    const hid = try fxClass(&c, 50, -1);
    const vis = try fxClass(&c, 51, 0);
    _ = try c.layer(1, 1);
    const m_vis = fxSetClass(&c, try c.mesh40(2, &test_mesh_quad, &test_mesh_quad_faces), 51);
    try c.s.end();
    const m_own = fxSetClass(&c, try c.mesh40(3, &test_mesh_pent, &test_mesh_pent_faces), 50);
    try c.s.end();
    _ = fxSetClass(&c, try c.container(11, 4), 50);
    const m_up = fxSetClass(&c, try c.mesh40(5, &fxQuad(1000), &test_mesh_quad_faces), 51);
    try c.s.end();
    try c.s.end();
    _ = try testCompleteInst(&c, 10, test_identity, .{ 100, 0, 0 });
    _ = fxSetClass(&c, try testCompleteInst(&c, 10, test_identity, .{ 200, 0, 0 }), 50);
    const pi = try c.s.node(336, parametric_node);
    for (test_identity, 0..) |x, i| c.s.put(pi + 240 + 8 * i, x);
    const m_86 = try c.mesh40(6, &test_mesh_pent, &test_mesh_pent_faces);
    try c.s.end();
    try c.s.end();
    try c.s.end();
    const hl = try c.layer(1, 7);
    std.mem.writeInt(i16, c.s.buf.items[hl + layer_hidden_at ..][0..2], -1, .little);
    const m_hl = try c.mesh40(8, &fxQuad(2000), &test_mesh_quad_faces);
    try c.s.end();
    const b_hl = try c.box();
    try c.s.end();
    _ = try c.container(16, 10);
    const m_def = try c.mesh40(12, &fxQuad(3000), &test_mesh_quad_faces);
    try c.s.end();
    const b_def = try c.box();
    const m_defh = fxSetClass(&c, try c.mesh40(13, &test_mesh_pent, &test_mesh_pent_faces), 50);
    try c.s.end();
    try c.s.end();
    try fxFinish(&c, 64);
    const t = try TestComplete.runClasses(&c, &.{ .{ 50, hid, "H" }, .{ 51, vis, "V" } });
    defer t.deinit();
    for ([_]usize{ m_vis, m_own, m_up, m_86, m_hl, b_hl, m_def, b_def, m_defh }) |o| {
        const r = t.row(o).?;
        try std.testing.expect(r.status == .exact);
    }
    std.debug.print("fixture s: classes {d} {d}, meshes {d} {d} {d} {d} {d} {d} {d}, boxes {d} {d}, plug-in {d}\n", .{ hid, vis, m_vis, m_own, m_up, m_86, m_hl, m_def, m_defh, b_hl, b_def, pi });
    try fxDumpWith(&c, "s", &fx_census_run);
}

// Dimension fixture `d`. Layer 1 holds a mesh and these td63 dimension headers.
// - A td63 with no child.
// - A td63 with two td76 records.
// - A td63 with a group that holds a line.
// - A td63 with a td81 light.
test "fixture d: td63 dimension headers" {
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    const m = try c.mesh40(2, &test_mesh_quad, &test_mesh_quad_faces);
    try c.s.end();
    const bare = try c.container(63, 3);
    try c.s.end();
    const records = try c.container(63, 4);
    _ = try c.s.node(min_node_size, 76);
    _ = try c.s.node(min_node_size, 76);
    try c.s.end();
    const drawn = try c.container(63, 5);
    _ = try c.container(11, 6);
    const line = try testCompleteLine(&c, 0, 0, 10, 0);
    try c.s.end();
    try c.s.end();
    const lit = try c.container(63, 7);
    const light = try c.s.node(min_node_size, 81);
    try c.s.end();
    try c.s.end();
    try fxFinish(&c, 64);
    const t = try TestComplete.run(&c);
    defer t.deinit();
    for ([_]usize{ bare, records, lit, light }) |o| try std.testing.expect(t.row(o).?.kind == .graphic);
    try std.testing.expect(t.row(drawn) == null);
    std.debug.print("fixture d: mesh {d}, td63 {d} {d} {d} {d}, line {d}, light {d}\n", .{ m, bare, records, drawn, lit, line, light });
    try fxDumpWith(&c, "d", &fx_census_run);
}

// NURBS fixture `n`. It uses the td113 and td111 builders of the src/dxf_read.zig tests.
// - Layer 1 holds a flat td113 with a trim around its full parameter rectangle, a group with
//   a curved td113, a standalone td111 with a rational arc and a line, and two td15 of
//   definition 10.
// - Definition 10 holds a trimmed flat td113.
// - Layer 2 is hidden. It holds a trimmed flat td113.
// - Layer 3 holds a td113 with two trim td111 and a td113 with a trim and 64 td76 records.
test "fixture n: td113 polyfaces, td111 SPLINEs and trims" {
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    const st1 = try testTrimmedFlat(&c, 0x200, &test_unit2);
    _ = try c.container(11, 5);
    const s2 = try testNurbsSurface(&c, 0, .{ 2, 3 }, .{ 1, 2 }, &test_curved_h, &test_unit2, &test_quad_k);
    try c.s.end();
    const c1 = try testNurbsCurve(&c, 0, &.{ .{ .degree = 2, .h = &test_arc_h, .knots = &test_arc_k }, .{ .degree = 1, .h = &test_line_h, .knots = &test_unit2 } });
    _ = try testCompleteInst(&c, 10, test_identity, .{ 100, 0, 0 });
    _ = try testCompleteInst(&c, 10, test_identity, .{ 300, 0, 0 });
    try c.s.end();
    const hl = try c.layer(1, 2);
    std.mem.writeInt(i16, c.s.buf.items[hl + layer_hidden_at ..][0..2], -1, .little);
    const sh = try testTrimmedFlat(&c, 0x300, &test_unit2);
    try c.s.end();
    _ = try c.layer(1, 3);
    const s7 = try testNurbsSurface(&c, 0, .{ 2, 2 }, .{ 1, 1 }, &test_flat_h, &test_unit2, &test_unit2);
    const t7a = try testNurbsCurve(&c, 0x500, &test_uv_loop);
    const t7b = try testNurbsCurve(&c, 0x500, &test_uv_loop);
    const s9 = try testNurbsSurface(&c, 0x10, .{ 2, 2 }, .{ 1, 1 }, &test_flat_h, &test_unit2, &test_unit2);
    const t9 = try testNurbsCurve(&c, 0x700, &test_uv_loop);
    for (0..64) |_| _ = try testNurbsTagged(&c, 0x700, "xxxx");
    try c.s.end();
    _ = try c.container(16, 10);
    const st3 = try testTrimmedFlat(&c, 0x400, &test_unit2);
    try c.s.end();
    try fxFinish(&c, 64);
    const t = try TestComplete.run(&c);
    defer t.deinit();
    try std.testing.expectEqual(export_report.Status.exact, t.row(st1[0]).?.status);
    try std.testing.expectEqual(export_report.Status.fallback, t.row(s2).?.status);
    try std.testing.expectEqual(export_report.Status.omitted, t.row(t7b).?.status);
    try std.testing.expectEqual(export_report.Status.omitted, t.row(t9).?.status);
    std.debug.print("fixture n: trimmed {d} {d}, curved {d}, curve {d}, hidden {d} {d}, trim_count {d} {d} {d}, record_limit {d} {d}, definition {d} {d}\n", .{ st1[0], st1[1], s2, c1, sh[0], sh[1], s7, t7a, t7b, s9, t9, st3[0], st3[1] });
    try fxDumpWith(&c, "n", &fx_census_run);
}
