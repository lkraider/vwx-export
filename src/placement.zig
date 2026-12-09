// SPDX-License-Identifier: Apache-2.0
//! The placement census, the Parasolid XT reader, and symbol and plug-in blocks. It reaches main.zig's names through
//! the aliases below.

const std = @import("std");
const main = @import("main.zig");
const Allocator = main.Allocator;
const ArrayList = main.ArrayList;
const AttribStats = main.AttribStats;
const ColourTable = main.ColourTable;
const CsgDecline = main.CsgDecline;
const CsgShell = main.CsgShell;
const Decoded = main.Decoded;
const DxfLayer = main.DxfLayer;
const Edge = main.Edge;
const ExtPrim = main.ExtPrim;
const ExtRec = main.ExtRec;
const Faces = main.Faces;
const Formats = main.Formats;
const GroupBlock = main.GroupBlock;
const H_APPID_SOURCE = main.H_APPID_SOURCE;
const H_APPID_TABLE = main.H_APPID_TABLE;
const H_BLK_PAPER = main.H_BLK_PAPER;
const H_BLOCKRECORD_TABLE = main.H_BLOCKRECORD_TABLE;
const H_BR_MODEL = main.H_BR_MODEL;
const H_BR_PAPER = main.H_BR_PAPER;
const H_DIMSTYLE = main.H_DIMSTYLE;
const H_DIMSTYLE_TABLE = main.H_DIMSTYLE_TABLE;
const H_EBLK_PAPER = main.H_EBLK_PAPER;
const H_GROUP = main.H_GROUP;
const H_IMAGE_DICT = main.H_IMAGE_DICT;
const H_IMAGE_VARS = main.H_IMAGE_VARS;
const H_LAYER_0 = main.H_LAYER_0;
const H_LAYER_TABLE = main.H_LAYER_TABLE;
const H_LAYOUT_DICT = main.H_LAYOUT_DICT;
const H_LAYOUT_MODEL = main.H_LAYOUT_MODEL;
const H_LAYOUT_PAPER = main.H_LAYOUT_PAPER;
const H_LTYPE_BYBLOCK = main.H_LTYPE_BYBLOCK;
const H_LTYPE_BYLAYER = main.H_LTYPE_BYLAYER;
const H_LTYPE_CONTINUOUS = main.H_LTYPE_CONTINUOUS;
const H_LTYPE_TABLE = main.H_LTYPE_TABLE;
const H_PLOTSTYLE_DICT = main.H_PLOTSTYLE_DICT;
const H_PLOTSTYLE_NORMAL = main.H_PLOTSTYLE_NORMAL;
const H_ROOT = main.H_ROOT;
const H_STYLE = main.H_STYLE;
const H_STYLE_TABLE = main.H_STYLE_TABLE;
const H_UCS_TABLE = main.H_UCS_TABLE;
const H_VAR_DICT = main.H_VAR_DICT;
const H_VAR_WIPEOUTFRAME = main.H_VAR_WIPEOUTFRAME;
const H_VIEWPORT_PAPER = main.H_VIEWPORT_PAPER;
const H_VPORT = main.H_VPORT;
const H_WIPEOUT_VARS = main.H_WIPEOUT_VARS;
const HandleGen = main.HandleGen;
const Images = main.Images;
const Io = main.Io;
const LayerRule = main.LayerRule;
const LayerUcs = main.LayerUcs;
const NODE_MAGIC = main.NODE_MAGIC;
const Out = main.Out;
const Pen = main.Pen;
const PlanDecline = main.PlanDecline;
const PlanMode = main.PlanMode;
const PlanStats = main.PlanStats;
const PrismDecline = main.PrismDecline;
const Pt = main.Pt;
const SabBody = main.SabBody;
const SabLoop = main.SabLoop;
const SabSurface = main.SabSurface;
const SnappyStats = main.SnappyStats;
const SolidHead = main.SolidHead;
const SolidOutcome = main.SolidOutcome;
const SolidQuery = main.SolidQuery;
const TestBody = main.TestBody;
const TestStream = main.TestStream;
const TestWalk = main.TestWalk;
const Tree = main.Tree;
const Unit = main.Unit;
const Xt = main.Xt;
const add3 = main.add3;
const addrOf = main.addrOf;
const b_assoc = main.b_assoc;
const bboxGrow = main.bboxGrow;
const box3Grow = main.box3Grow;
const bsa = main.bsa;
const cc = main.cc;
const chainBreak = main.chainBreak;
const componentGroup = main.componentGroup;
const coord = main.coord;
const cross3 = main.cross3;
const csgDirectory = main.csgDirectory;
const csgResult = main.csgResult;
const cubicSpline = main.cubicSpline;
const bezierSpline = main.bezierSpline;
const openCubicSpline = main.openCubicSpline;
const polylineSpanSpline = main.polylineSpanSpline;
const decodeBody = main.decodeBody;
const definitionDraws3dOnly = main.definitionDraws3dOnly;
const definitionOmits3dOnly = main.definitionOmits3dOnly;
const dist3 = main.dist3;
const dot3 = main.dot3;
const emitGradientHatch = main.emitGradientHatch;
const emitHatch = main.emitHatch;
const emitHatchHoles = main.emitHatchHoles;
const emitHatchIn = main.emitHatchIn;
const boxPlane = main.boxPlane;
const emitSpline = main.emitSpline;
const emitSplineKnots = main.emitSplineKnots;
const emitWipeout = main.emitWipeout;
const emitNodeWipeout = main.emitNodeWipeout;
const setLineType = main.setLineType;
const eprint = main.eprint;
const export_report = main.export_report;
const extAdd = main.extAdd;
const arcBbox = main.arcBbox;
const field = main.field;
const fillOutline = main.fillOutline;
const fillPattern = main.fillPattern;
const fillResource = main.fillResource;
const fill_transform_node = main.fill_transform_node;
const findLayerName = main.findLayerName;
const freeHoles = main.freeHoles;
const gradientAxis = main.gradientAxis;
const gradientColours = main.gradientColours;
const gradient_node = main.gradient_node;
const groupPlaceholder = main.groupPlaceholder;
const group_mark = main.group_mark;
const grow3 = main.grow3;
const growRec = main.growRec;
const hasHoles = main.hasHoles;
const hatchColour = main.hatchColour;
const blackForeground = main.blackForeground;
const hatchDefOf = main.hatchDefOf;
const hatchLevel = main.hatchLevel;
const hatchLevelCount = main.hatchLevelCount;
const hatchOutline = main.hatchOutline;
const foregroundArc = main.foregroundArc;
const emitPieHatch = main.emitPieHatch;
const black_fill = main.black_fill;
const hatchPageUnits = main.hatchPageUnits;
const hatchPath = main.hatchPath;
const hatch_def_node = main.hatch_def_node;
const hexSha = main.hexSha;
const holeContour = main.holeContour;
const holeOutlines = main.holeOutlines;
const OwnedPolygons = main.OwnedPolygons;
const holeRing = main.holeRing;
const instanceTarget = main.instanceTarget;
const keepsPlan = main.keepsPlan;
const len3 = main.len3;
const maskOutline = main.maskOutline;
const mask_fill = main.mask_fill;
const max_solid_list = main.max_solid_list;
const mesh = main.mesh;
const min_node_size = main.min_node_size;
const nearestAci = main.nearestAci;
const nodeLineweight = main.nodeLineweight;
const nodePen = main.nodePen;
const parseSolidQuery = main.parseSolidQuery;
const parseTree = main.parseTree;
const penAt = main.penAt;
const planeFrameAt = main.planeFrameAt;
const pluginDraws2d = main.pluginDraws2d;
const pluginKey = main.pluginKey;
const pluginOmitsInstances3dOnly = main.pluginOmitsInstances3dOnly;
const sabCornerAt = main.sabCornerAt;
const sabKnotsDeclined = main.sabKnotsDeclined;
const sabLoop = main.sabLoop;
const sab_corner_uv = main.sab_corner_uv;
const sab_fitol = main.sab_fitol;
const sab_sides = main.sab_sides;
const scale3 = main.scale3;
const solidReport = main.solidReport;
const solidSelect = main.solidSelect;
const splineHatch = main.splineHatch;
const sub3 = main.sub3;
const sweepFrame = main.sweepFrame;
const testArc = main.testArc;
const testCylinder = main.testCylinder;
const testDxfPoint = main.testDxfPoint;
const testFilledPolygon = main.testFilledPolygon;
const testFreeTree = main.testFreeTree;
const testFromNormal = main.testFromNormal;
const testHalfCylinder = main.testHalfCylinder;
const testMul = main.testMul;
const testOccurrencesAlloc = main.testOccurrencesAlloc;
const testPlace = main.testPlace;
const testRingLoop = main.testRingLoop;
const testRot = main.testRot;
const testSabBox = main.testSabBox;
const testSabSurfaceAt = main.testSabSurfaceAt;
const testSplineAt = main.testSplineAt;
const testTwoCubes = main.testTwoCubes;
const testWorldAlloc = main.testWorldAlloc;
const testXtSab = main.testXtSab;
const test_plate = main.test_plate;
const test_rosetta_hatch = main.test_rosetta_hatch;
const test_square = main.test_square;
const text_styles = main.text_styles;
const treeClassify = main.treeClassify;
const treeDeinit = main.treeDeinit;
const unit3 = main.unit3;
const unstroked = main.unstroked;
const unsup_nodes = main.unsup_nodes;
const usage = main.usage;
const version = main.version;
const write3dFace = main.write3dFace;
const writeBlockDef = main.writeBlockDef;
const writeJsonStr = main.writeJsonStr;
const writePen = main.writePen;
const writeSabBody = main.writeSabBody;
const writeStyle = main.writeStyle;
const writeSymbolInsert = main.writeSymbolInsert;
const writtenPlacement = main.writtenPlacement;
const xt_f = main.xt_f;
const xt_t = main.xt_t;

test "writeTables: a STYLE row per text style an MTEXT names" {
    var tw: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer tw.deinit();
    try writeTables(&tw.writer, &.{}, &.{}, &.{}, .{ 0, 0, 1, 1 }, true, false, 0b0011);
    const got = tw.written();
    try std.testing.expect(std.mem.indexOf(u8, got, "AcDbSymbolTable\n70\n3\n0\nSTYLE\n5\n41\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, got, "0\nSTYLE\n5\n43\n330\n40\n100\nAcDbSymbolTableRecord\n100\nAcDbTextStyleTableRecord\n" ++
        "2\nArial (bold)\n70\n0\n40\n0.0\n41\n1.0\n50\n0.0\n71\n0\n42\n0.2\n3\nArial Bold.ttf\n4\n\n1001\nACAD\n1000\nArial\n1071\n33554432\n0\nENDTAB\n") != null);
}

test "writeTables: a layer with a colour writes groups 62 and 420, 62 negative when the layer is off, and a layer without one writes 7" {
    var red = DxfLayer{ .handle = 0x100, .colour = .{ .vw = 1236, .aci = 1, .rgb = 0xFF0000 } };
    red.setName("Rosetta-Red");
    var blue = DxfLayer{ .handle = 0x101, .hidden = true, .colour = .{ .vw = 1237, .aci = 5, .rgb = 0x0000FF } };
    blue.setName("Rosetta-Blue");
    var plain = DxfLayer{ .handle = 0x102 };
    plain.setName("Design Layer-1");
    var tw: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer tw.deinit();
    try writeTables(&tw.writer, &.{ red, blue, plain }, &.{}, &.{}, .{ 0, 0, 1, 1 }, true, false, 0);
    const got = tw.written();
    try std.testing.expect(std.mem.indexOf(u8, got, "2\nRosetta-Red\n70\n0\n62\n1\n420\n16711680\n6\nContinuous\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, got, "2\nRosetta-Blue\n70\n0\n62\n-5\n420\n255\n6\nContinuous\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, got, "2\nDesign Layer-1\n70\n0\n62\n7\n6\nContinuous\n") != null);
}

test "writeTables: a used dash style is an LTYPE record with its elements, and a class layer names its line type" {
    const gpa = std.testing.allocator;
    var classes = std.AutoHashMap(u16, usize).init(gpa);
    defer classes.deinit();
    var lt = main.LineTypes{ .by_ref = std.AutoHashMap(u16, main.LineType).init(gpa), .classes = &classes, .class_layers = true, .ltscale = 50 };
    defer lt.by_ref.deinit();
    var dash = main.LineType.named("Rosetta-Dash", 5.588, 4);
    dash.used = true;
    dash.handle = 0x300;
    @memcpy(dash.el[0..4], &[_]f64{ 2.54, -1.27, 0.508, -1.27 });
    try lt.by_ref.put(9, dash);
    try lt.by_ref.put(10, main.LineType.named("Unused", 1, 1));
    main.line_types = &lt;
    defer main.line_types = null;
    var blue = DxfLayer{ .handle = 0x101, .ltype = "Rosetta-Dash" };
    blue.setName("Rosetta-Blue");
    var tw: std.Io.Writer.Allocating = .init(gpa);
    defer tw.deinit();
    try writeTables(&tw.writer, &.{blue}, &.{}, &.{}, .{ 0, 0, 1, 1 }, true, false, 0);
    const got = tw.written();
    try std.testing.expect(std.mem.indexOf(u8, got, "2\nLTYPE\n5\n20\n330\n0\n100\nAcDbSymbolTable\n70\n4\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, got, "2\nRosetta-Dash\n70\n0\n3\n\n72\n65\n73\n4\n40\n5.588\n49\n2.54\n74\n0\n49\n-1.27\n74\n0\n49\n0.508\n74\n0\n49\n-1.27\n74\n0\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, got, "Unused") == null);
    try std.testing.expect(std.mem.indexOf(u8, got, "2\nRosetta-Blue\n70\n0\n62\n7\n6\nRosetta-Dash\n") != null);
    var hw: std.Io.Writer.Allocating = .init(gpa);
    defer hw.deinit();
    try writeHeader(&hw.writer, .{ 0, 0, 1, 1 }, null, true, 0x400, .mm);
    try std.testing.expect(std.mem.indexOf(u8, hw.written(), "9\n$LTSCALE\n40\n50\n") != null);
}

/// The `schema` value of the header row of `vwx-export solid --schema=vwx-census/1`. A change to a
/// field name, a field meaning or the row order takes a new number.
pub const census_schema = "vwx-census/1";

/// The node types that `treeClassify` reads as 3D. An outer owner is a node of one of these
/// types with no such ancestor. A CSG
/// operand and a profile are parts of their outer owner.
pub fn census3d(td: u8) bool {
    return switch (td) {
        24, 25, 34, 38, 40, 84, 95, 111, 113 => true,
        else => false,
    };
}

/// The 3D owners of the complete export: `census3d` and the td85 boundary-rep solid, which
/// `Complete.boundaryRep` writes from its cached mesh.
pub fn complete3d(td: u8) bool {
    return census3d(td) or td == boundary_rep_node;
}

/// td85: a B-rep body with a cached polygon mesh.
pub const boundary_rep_node = 85;

/// A production export policy that leaves a route out. A route takes the cause of the
/// innermost container that applies one.
/// - `unaddressed`: a container other than a group (td11) or a plug-in (td86) between the node
///   and its place, or the layer of the place, has no reference-list address (`addrOf`). The
///   layer walk and `emitDefinition` reach children through that address.
/// - `wall_body`: a CSG tree (td84) directly in a wall, which the layer walk declines.
/// - `component_group`: a definition's direct child group that `componentGroup` accepts.
///   `emitDefinition` writes no block for it.
/// - `hybrid_plugin`: R4 in a plug-in that `pluginOmitsInstances3dOnly` accepts.
/// - `hybrid_definition`: R4 in a definition, or a drawn group in one, that
///   `definitionOmits3dOnly` accepts.
pub const CensusCause = enum { unaddressed, wall_body, component_group, hybrid_plugin, hybrid_definition };

pub const census_causes = @typeInfo(CensusCause).@"enum".fields.len;

/// Why a count is not a finite number. A count takes the highest status of its routes.
/// - `saturated`: the sum passes 2^64 - 1.
/// - `missing_ref`: an instance names the definition at `+142` through `Tree.by_ref`, and
///   `symbolDefAddr` with the definition addresses resolves it to no definition.
/// - `cycle`: the definition is reached from a design layer and lies in a cycle of
///   instances, or is reached through one.
/// - `malformed`: a parent index at or after its child, which `parseTree` never writes.
const CensusStatus = enum { ok, saturated, missing_ref, cycle, malformed };

fn censusWorse(a: CensusStatus, b: CensusStatus) CensusStatus {
    return if (@intFromEnum(b) > @intFromEnum(a)) b else a;
}

/// The node that places a node: the nearest symbol definition (td16) above it, or the
/// nearest layer (td31) above it that `layerNested` accepts as a top layer. A nested layer
/// belongs to the container that holds it. `none` is a node with neither above it.
const CensusPlace = struct {
    at: u32 = Tree.no_node,
    kind: enum { design_layer, sheet_layer, other_layer, definition, none, fault } = .none,
};

pub fn censusPlace(tree: *const Tree, stream: []const u8, i: u32) CensusPlace {
    var def: u32 = Tree.no_node;
    // The outermost layer so far, and whether a definition or a plug-in holds it.
    var layer: u32 = Tree.no_node;
    var held = false;
    var cur = i;
    while (true) {
        const p = tree.parent[cur];
        if (p == Tree.no_node) break;
        if (p >= cur) return .{ .kind = .fault };
        switch (tree.td[p]) {
            16 => {
                if (def == Tree.no_node) def = p;
                held = true;
            },
            parametric_node => held = true,
            31 => {
                layer = p;
                held = false;
            },
            else => {},
        }
        cur = p;
    }
    // A parent has a lower index than its child, so the nearer of the two has the higher one.
    if (layer != Tree.no_node and !held and (def == Tree.no_node or layer > def)) {
        const o = tree.off[layer];
        const ln = findLayerName(stream, o, std.mem.readInt(u32, stream[o..][0..4], .little));
        return .{ .at = layer, .kind = if (ln) |l| switch (l.kind()) {
            .design => .design_layer,
            .sheet => .sheet_layer,
            .other => .other_layer,
        } else .other_layer };
    }
    if (def != Tree.no_node) return .{ .at = def, .kind = .definition };
    return .{};
}

/// The production references that the census reads, as `exportDxf` builds them.
pub const CensusRefs = struct {
    ref_off: usize,
    ref_entries: usize,
    def_offs: *const std.AutoHashMap(u64, usize),
};

/// The production predicates that the census reads, each cached by tree index. One document's
/// plug-ins hold thousands of instances each, and `pluginDraws2d` walks the whole plug-in.
const CensusMemo = struct {
    gpa: Allocator,
    tree: *const Tree,
    stream: []const u8,
    /// `pluginOmitsInstances3dOnly` by plug-in.
    plugin_omits: std.AutoHashMapUnmanaged(u32, bool) = .empty,
    /// `pluginDraws2d` by plug-in.
    plugin_2d: std.AutoHashMapUnmanaged(u32, bool) = .empty,
    /// `definitionOmits3dOnly` by the parent of an instance.
    def_omits: std.AutoHashMapUnmanaged(u32, bool) = .empty,

    pub fn deinit(m: *CensusMemo) void {
        m.plugin_omits.deinit(m.gpa);
        m.plugin_2d.deinit(m.gpa);
        m.def_omits.deinit(m.gpa);
    }

    pub fn get(m: *CensusMemo, map: *std.AutoHashMapUnmanaged(u32, bool), i: u32, f: fn (*const Tree, []const u8, u32) bool) !bool {
        const g = try map.getOrPut(m.gpa, i);
        if (!g.found_existing) g.value_ptr.* = f(m.tree, m.stream, i);
        return g.value_ptr.*;
    }
};

/// The cause that leaves out the route from node `i` to its place `pl`, innermost first.
/// `target_3d_only` is `definitionDraws3dOnly` of the definition that `i` places, and is
/// false for an owner. R4 omits instances of such definitions alone.
fn censusRouteCause(m: *CensusMemo, refs: CensusRefs, i: u32, pl: CensusPlace, target_3d_only: bool) !?CensusCause {
    const tree = m.tree;
    const stream = m.stream;
    if (pl.kind == .definition and target_3d_only and try m.get(&m.def_omits, tree.parent[i], definitionOmits3dOnly)) return .hybrid_definition;
    var plugin_seen = false;
    var cur = i;
    while (tree.parent[cur] != pl.at) {
        const p = tree.parent[cur];
        switch (tree.td[p]) {
            11 => if (pl.kind == .definition and tree.parent[p] == pl.at and componentGroup(stream, tree.off[p])) return .component_group,
            // The nearest plug-in writes the instance in its own block.
            parametric_node => if (!plugin_seen) {
                plugin_seen = true;
                if (target_3d_only and try m.get(&m.plugin_omits, p, pluginOmitsInstances3dOnly)) return .hybrid_plugin;
            },
            else => if (addrOf(stream, refs.ref_off, refs.ref_entries, tree.off[p]) == null) return .unaddressed,
        }
        cur = p;
    }
    if (pl.kind == .design_layer and addrOf(stream, refs.ref_off, refs.ref_entries, tree.off[pl.at]) == null) return .unaddressed;
    return null;
}

/// The category of an outer owner. The predicates are the production ones. A plug-in is the
/// nearest one above the owner.
const CensusCategory = enum {
    design_direct,
    design_group_chain,
    design_layer_container,
    design_plugin_3d,
    design_mixed,
    wall_body,
    hybrid_plugin_direct,
    definition_component,
    hybrid_plugin_in_definition,
    hybrid_symbol_definition,
    definition_3d_only,
    sheet_layer,
    other_layer,
    resource,
};

fn censusCategory(m: *CensusMemo, o: u32, pl: CensusPlace) !CensusCategory {
    const tree = m.tree;
    const stream = m.stream;
    switch (pl.kind) {
        .none, .fault => return .resource,
        .sheet_layer => return .sheet_layer,
        .other_layer => return .other_layer,
        .design_layer, .definition => {},
    }
    var all_groups = true;
    var any_group = false;
    var plugin: ?u32 = null;
    var top = o;
    while (tree.parent[top] != pl.at) {
        const p = tree.parent[top];
        if (tree.td[p] == 11) any_group = true else all_groups = false;
        if (tree.td[p] == parametric_node and plugin == null) plugin = p;
        top = p;
    }
    if (pl.kind == .definition) {
        if (top != o and componentGroup(stream, tree.off[top])) return .definition_component;
        if (plugin) |p| if (try m.get(&m.plugin_2d, p, pluginDraws2d)) return .hybrid_plugin_in_definition;
        return if (definitionDraws3dOnly(tree, tree.off[pl.at])) .definition_3d_only else .hybrid_symbol_definition;
    }
    if (top == o) return .design_direct;
    if (tree.td[o] == csg_tree_node and tree.td[tree.parent[o]] == 68) return .wall_body;
    if (all_groups) return .design_group_chain;
    if (plugin) |p| return if (try m.get(&m.plugin_2d, p, pluginDraws2d)) .hybrid_plugin_direct else .design_plugin_3d;
    return if (any_group) .design_mixed else .design_layer_container;
}

fn censusCategoryCause(c: CensusCategory) ?CensusCause {
    return switch (c) {
        .wall_body => .wall_body,
        .hybrid_plugin_direct, .hybrid_plugin_in_definition => .hybrid_plugin,
        .definition_component => .component_group,
        .hybrid_symbol_definition => .hybrid_definition,
        else => null,
    };
}

/// The design-layer instances of one definition or one owner. `total` counts every route
/// from a design layer. `eligible` counts the routes that no production policy leaves out,
/// and `suppressed` the others by `CensusCause`, so `total` is their sum. The numbers hold
/// when `status` is `ok`.
const CensusCounts = struct {
    total: u64 = 0,
    eligible: u64 = 0,
    suppressed: [census_causes]u64 = @splat(0),
    status: CensusStatus = .ok,

    /// Add `k` routes that `cause` leaves out, or `from` when no cause applies.
    pub fn add(c: *CensusCounts, from: *const CensusCounts, cause: ?CensusCause) void {
        c.status = censusWorse(c.status, from.status);
        if (from.status != .ok) return;
        const t = @addWithOverflow(c.total, from.total);
        if (t[1] != 0) {
            c.status = censusWorse(c.status, .saturated);
            return;
        }
        c.total = t[0];
        if (cause) |k| {
            c.suppressed[@intFromEnum(k)] += from.total;
            return;
        }
        c.eligible += from.eligible;
        for (&c.suppressed, from.suppressed) |*x, y| x.* += y;
    }
};

const census_one = CensusCounts{ .total = 1, .eligible = 1 };

/// The document counts of the census.
const CensusDoc = struct {
    definitions: usize = 0,
    addressed_definitions: usize = 0,
    reached_definitions: usize = 0,
    instances: usize = 0,
    /// Instances that `symbolDefAddr` and the definition addresses resolve.
    resolved: usize = 0,
    /// Instances that `instanceTarget` resolves and the production references do not.
    name_only: usize = 0,
    /// Instances that neither resolves.
    unresolved: usize = 0,
    /// Resolved instances whose `instanceTarget` names another definition. The census
    /// follows the production target.
    disagreements: usize = 0,
    /// Instances whose parent chain has a fault.
    malformed: usize = 0,
    by_status: [@typeInfo(CensusStatus).@"enum".fields.len]usize = @splat(0),
};

/// One instance (td15) for the census.
const CensusEdge = struct {
    i: u32,
    place: CensusPlace,
    /// The definition index into `Census.defs`.
    target: u32,
    /// Resolved by `instanceTarget` alone.
    name_only: bool,
    cause: ?CensusCause,
};

/// The design-layer instances of each symbol definition, through nested definitions.
const Census = struct {
    /// The tree index of each definition, in stream order.
    defs: []u32,
    /// Per tree node, its index into `defs`, or `Tree.no_node`.
    ord: []u32,
    counts: []CensusCounts,
    doc: CensusDoc = .{},

    pub fn deinit(c: *Census, gpa: Allocator) void {
        gpa.free(c.defs);
        gpa.free(c.ord);
        gpa.free(c.counts);
    }

    pub fn of(c: *const Census, def: u32) *const CensusCounts {
        return &c.counts[c.ord[def]];
    }
};

/// Count the design-layer instances of every definition in `tree`. An instance on a design
/// layer counts 1. An instance in definition H counts the instances of H. An instance on a
/// sheet layer, another layer or outside any layer counts 0, so a definition that no design
/// layer reaches counts 0. A group or a plug-in between an instance and its place counts once.
///
/// The census reads `tree.kind` through `definitionDraws3dOnly`, so `treeClassify` must have
/// run with the same `refs`. Evaluation is a topological order over the definitions that a
/// design layer reaches (Kahn). A reached definition that the order leaves is in a cycle or
/// below one. Heap memory grows with the definitions and the instances.
fn censusDefinitions(gpa: Allocator, m: *CensusMemo, refs: CensusRefs) !Census {
    const tree = m.tree;
    const stream = m.stream;
    const n = tree.td.len;
    const no = Tree.no_node;
    var c = Census{ .defs = &.{}, .ord = &.{}, .counts = &.{} };
    errdefer c.deinit(gpa);
    c.ord = try gpa.alloc(u32, n);
    @memset(c.ord, no);
    var defs = std.ArrayList(u32).empty;
    defer defs.deinit(gpa);
    for (tree.td, 0..) |t, j| if (t == 16) {
        c.ord[j] = @intCast(defs.items.len);
        try defs.append(gpa, @intCast(j));
        if (addrOf(stream, refs.ref_off, refs.ref_entries, tree.off[j])) |a| {
            if (refs.def_offs.get(a)) |o| {
                if (o == tree.off[j]) c.doc.addressed_definitions += 1;
            }
        }
    };
    c.defs = try defs.toOwnedSlice(gpa);
    const nd = c.defs.len;
    c.doc.definitions = nd;
    c.counts = try gpa.alloc(CensusCounts, nd);
    @memset(c.counts, .{});

    const flags = try gpa.alloc(CensusStatus, nd);
    defer gpa.free(flags);
    @memset(flags, .ok);
    var edges = std.ArrayList(CensusEdge).empty;
    defer edges.deinit(gpa);
    for (tree.td, 0..) |t, j| {
        if (t != 15) continue;
        c.doc.instances += 1;
        const i: u32 = @intCast(j);
        var prod: u32 = no;
        if (symbolDefAddr(stream, refs.ref_off, refs.ref_entries, tree.off[j])) |a| {
            if (refs.def_offs.get(a)) |o| {
                if (tree.by_off.get(o)) |d| {
                    if (tree.td[d] == 16) prod = d;
                }
            }
        }
        var named: u32 = no;
        if (instanceTarget(tree, stream, i)) |d| {
            if (tree.td[d] == 16) named = d;
        }
        if (prod != no) c.doc.resolved += 1 else if (named != no) c.doc.name_only += 1 else c.doc.unresolved += 1;
        if (prod != no and named != no and prod != named) c.doc.disagreements += 1;
        const d = if (prod != no) prod else named;
        const pl = censusPlace(tree, stream, i);
        if (pl.kind == .fault) {
            c.doc.malformed += 1;
            if (d != no) flags[c.ord[d]] = .malformed;
            continue;
        }
        if (d == no) continue;
        try edges.append(gpa, .{
            .i = i,
            .place = pl,
            .target = c.ord[d],
            .name_only = prod == no,
            .cause = if (prod == no) null else try censusRouteCause(m, refs, i, pl, definitionDraws3dOnly(tree, tree.off[d])),
        });
    }

    // The instances into each definition, and the instances inside each definition.
    const in_first = try gpa.alloc(u32, nd + 1);
    defer gpa.free(in_first);
    const out_first = try gpa.alloc(u32, nd + 1);
    defer gpa.free(out_first);
    @memset(in_first, 0);
    @memset(out_first, 0);
    for (edges.items) |e| {
        in_first[e.target + 1] += 1;
        if (e.place.kind == .definition) out_first[c.ord[e.place.at] + 1] += 1;
    }
    for (0..nd) |k| {
        in_first[k + 1] += in_first[k];
        out_first[k + 1] += out_first[k];
    }
    const in_list = try gpa.alloc(u32, edges.items.len);
    defer gpa.free(in_list);
    const out_list = try gpa.alloc(u32, edges.items.len);
    defer gpa.free(out_list);
    {
        const in_at = try gpa.dupe(u32, in_first[0..nd]);
        defer gpa.free(in_at);
        const out_at = try gpa.dupe(u32, out_first[0..nd]);
        defer gpa.free(out_at);
        for (edges.items, 0..) |e, k| {
            in_list[in_at[e.target]] = @intCast(k);
            in_at[e.target] += 1;
            if (e.place.kind == .definition) {
                const h = c.ord[e.place.at];
                out_list[out_at[h]] = @intCast(k);
                out_at[h] += 1;
            }
        }
    }

    // The definitions that a design layer reaches. A malformed instance may come from one.
    const reached = try gpa.alloc(bool, nd);
    defer gpa.free(reached);
    @memset(reached, false);
    var queue = std.ArrayList(u32).empty;
    defer queue.deinit(gpa);
    for (flags, 0..) |f, k| if (f == .malformed) {
        reached[k] = true;
        try queue.append(gpa, @intCast(k));
    };
    for (edges.items) |e| if (e.place.kind == .design_layer and !reached[e.target]) {
        reached[e.target] = true;
        try queue.append(gpa, e.target);
    };
    var qi: usize = 0;
    while (qi < queue.items.len) : (qi += 1) {
        for (out_list[out_first[queue.items[qi]]..out_first[queue.items[qi] + 1]]) |k| {
            const t = edges.items[k].target;
            if (reached[t]) continue;
            reached[t] = true;
            try queue.append(gpa, t);
        }
    }
    for (edges.items) |e| {
        if (!e.name_only) continue;
        const live = e.place.kind == .design_layer or (e.place.kind == .definition and reached[c.ord[e.place.at]]);
        if (live) flags[e.target] = censusWorse(flags[e.target], .missing_ref);
    }

    // Kahn over the resolved instances between reached definitions.
    const waiting = try gpa.alloc(u32, nd);
    defer gpa.free(waiting);
    @memset(waiting, 0);
    for (edges.items) |e| {
        if (e.name_only or e.place.kind != .definition or !reached[c.ord[e.place.at]]) continue;
        waiting[e.target] += 1;
    }
    queue.clearRetainingCapacity();
    for (0..nd) |k| if (reached[k] and waiting[k] == 0) try queue.append(gpa, @intCast(k));
    const done = try gpa.alloc(bool, nd);
    defer gpa.free(done);
    @memset(done, false);
    qi = 0;
    while (qi < queue.items.len) : (qi += 1) {
        const d = queue.items[qi];
        var cnt = CensusCounts{ .status = flags[d] };
        for (in_list[in_first[d]..in_first[d + 1]]) |k| {
            const e = edges.items[k];
            if (e.name_only) continue;
            switch (e.place.kind) {
                .design_layer => cnt.add(&census_one, e.cause),
                .definition => {
                    const h = c.ord[e.place.at];
                    if (reached[h]) cnt.add(&c.counts[h], e.cause);
                },
                else => {},
            }
        }
        c.counts[d] = cnt;
        done[d] = true;
        for (out_list[out_first[d]..out_first[d + 1]]) |k| {
            const e = edges.items[k];
            if (e.name_only) continue;
            waiting[e.target] -= 1;
            if (waiting[e.target] == 0) try queue.append(gpa, e.target);
        }
    }
    for (0..nd) |k| {
        if (reached[k]) c.doc.reached_definitions += 1;
        if (reached[k] and !done[k]) c.counts[k] = .{ .status = censusWorse(flags[k], .cycle) };
        c.doc.by_status[@intFromEnum(c.counts[k].status)] += 1;
    }
    return c;
}

/// The census of one outer owner.
const CensusOwner = struct {
    place: CensusPlace,
    category: CensusCategory,
    counts: CensusCounts,
};

fn censusOwner(c: *const Census, m: *CensusMemo, refs: CensusRefs, o: u32) !CensusOwner {
    const pl = censusPlace(m.tree, m.stream, o);
    const cat = try censusCategory(m, o, pl);
    var r = CensusOwner{ .place = pl, .category = cat, .counts = .{} };
    const from: *const CensusCounts = switch (pl.kind) {
        .fault => {
            r.counts.status = .malformed;
            return r;
        },
        .design_layer => &census_one,
        .definition => c.of(pl.at),
        else => return r,
    };
    r.counts.add(from, censusCategoryCause(cat) orelse try censusRouteCause(m, refs, o, pl, false));
    return r;
}

/// The outer owner of node `i`: its outermost ancestor-or-self of a `census3d` type, or `i`
/// when it has none. Null when the parent chain has a fault.
pub fn censusOuter(tree: *const Tree, i: u32) ?u32 {
    var o = i;
    var cur = i;
    while (true) {
        const p = tree.parent[cur];
        if (p == Tree.no_node) return o;
        if (p >= cur) return null;
        if (census3d(tree.td[p])) o = p;
        cur = p;
    }
}

/// Where `censusReport` finds the reference list, or null when the stream has none.
const CensusRefList = ?struct { offset: usize, entries: usize };

/// Write the `vwx-census/1` rows for query `q`: one header row, one document row, one
/// `missing` row per `--at` or `--ref` selector that matches no node, one `owner` row per
/// distinct outer owner of the selected nodes in stream order up to `q.limit`, and one summary
/// row. `vwx-export help` documents the fields.
pub fn censusReport(gpa: Allocator, w: *std.Io.Writer, stream: []const u8, tree: *const Tree, names: ?*const NameTable, q: *const SolidQuery, head: SolidHead, refs: CensusRefs, list: CensusRefList) !SolidOutcome {
    var res = SolidOutcome{};
    var m = CensusMemo{ .gpa = gpa, .tree = tree, .stream = stream };
    defer m.deinit();
    var c = try censusDefinitions(gpa, &m, refs);
    defer c.deinit(gpa);

    var sha: [64]u8 = undefined;
    hexSha(&sha, &.{stream});
    try w.print("{{\"record\":\"header\",\"schema\":\"{s}\",\"version\":\"{s}\",\"file_bytes\":{d},\"file_sha256\":\"{s}\"," ++
        "\"stream_bytes\":{d},\"stream_sha256\":\"{s}\",\"offset_domain\":\"decoded stream\",\"nodes\":{d}," ++
        "\"decode_complete\":{},\"chain_break\":", .{ census_schema, version, head.file_bytes, head.file_sha256, stream.len, sha, tree.td.len, head.decode_complete });
    if (head.chain_break) |b| try w.print("{d}", .{b}) else try w.writeAll("null");
    try w.print(",\"limit\":{d},\"native\":\"unknown\"}}\n", .{q.limit});

    const d = c.doc;
    try w.writeAll("{\"record\":\"document\",\"reference_list\":");
    if (list) |l| try w.print("{{\"offset\":{d},\"entries\":{d}}}", .{ l.offset, l.entries }) else try w.writeAll("null");
    try w.print(",\"definitions\":{d},\"addressed_definitions\":{d},\"reached_definitions\":{d},\"instances\":{d},\"resolved\":{d}," ++
        "\"name_only\":{d},\"unresolved\":{d},\"target_disagreements\":{d},\"malformed\":{d},\"definitions_by_status\":{{", .{ d.definitions, d.addressed_definitions, d.reached_definitions, d.instances, d.resolved, d.name_only, d.unresolved, d.disagreements, d.malformed });
    inline for (@typeInfo(CensusStatus).@"enum".fields, 0..) |f, k| try w.print("{s}\"{s}\":{d}", .{ if (k == 0) "" else ",", f.name, d.by_status[f.value] });
    try w.writeAll("}}\n");

    var pick = try solidSelect(gpa, w, stream, tree, q, &res);
    defer pick.deinit(gpa);
    // (outer owner, selected node), sorted, so each owner is one row.
    var pairs = std.ArrayList([2]u32).empty;
    defer pairs.deinit(gpa);
    var it = pick.iterator(.{});
    while (it.next()) |i| {
        res.selected += 1;
        try pairs.append(gpa, .{ censusOuter(tree, @intCast(i)) orelse @intCast(i), @intCast(i) });
    }
    std.mem.sort([2]u32, pairs.items, {}, struct {
        pub fn lt(_: void, a: [2]u32, b: [2]u32) bool {
            return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]);
        }
    }.lt);

    const ncat = @typeInfo(CensusCategory).@"enum".fields.len;
    const Tally = struct { owners: usize = 0, ok: usize = 0, total: u128 = 0, eligible: u128 = 0, suppressed: [census_causes]u128 = @splat(0) };
    var tally: [ncat]Tally = @splat(.{});
    var by_status: [@typeInfo(CensusStatus).@"enum".fields.len]usize = @splat(0);
    var owners: usize = 0;
    var k: usize = 0;
    while (k < pairs.items.len) {
        const o = pairs.items[k][0];
        var e = k;
        while (e < pairs.items.len and pairs.items[e][0] == o) e += 1;
        defer k = e;
        owners += 1;
        const r = try censusOwner(&c, &m, refs, o);
        const t = &tally[@intFromEnum(r.category)];
        t.owners += 1;
        by_status[@intFromEnum(r.counts.status)] += 1;
        if (r.counts.status == .ok) {
            t.ok += 1;
            t.total += r.counts.total;
            t.eligible += r.counts.eligible;
            for (&t.suppressed, r.counts.suppressed) |*x, y| x.* += y;
        }
        if (res.rows == q.limit) continue;
        res.rows += 1;
        try censusRow(w, stream, tree, names, o, pairs.items[k..e], &r);
    }

    try w.print("{{\"record\":\"summary\",\"selected\":{d},\"owners\":{d},\"rows\":{d},\"truncated\":{},\"missing\":{d},\"by_category\":{{", .{ res.selected, owners, res.rows, owners > res.rows, res.missing });
    inline for (@typeInfo(CensusCategory).@"enum".fields, 0..) |f, j| {
        const t = tally[f.value];
        try w.print("{s}\"{s}\":{{\"owners\":{d},\"ok\":{d},\"instances\":{d},\"eligible\":{d},\"policy_suppressed\":{{", .{ if (j == 0) "" else ",", f.name, t.owners, t.ok, t.total, t.eligible });
        inline for (@typeInfo(CensusCause).@"enum".fields, 0..) |g, x| try w.print("{s}\"{s}\":{d}", .{ if (x == 0) "" else ",", g.name, t.suppressed[g.value] });
        try w.writeAll("}}");
    }
    try w.writeAll("},\"by_status\":{");
    inline for (@typeInfo(CensusStatus).@"enum".fields, 0..) |f, j| try w.print("{s}\"{s}\":{d}", .{ if (j == 0) "" else ",", f.name, by_status[f.value] });
    try w.writeAll("}}\n");
    return res;
}

/// One `owner` row of the census for outer owner `o`. `sel` holds the (owner, selected node)
/// pairs of `o`.
fn censusRow(w: *std.Io.Writer, stream: []const u8, tree: *const Tree, names: ?*const NameTable, o: u32, sel: []const [2]u32, r: *const CensusOwner) !void {
    try w.print("{{\"record\":\"owner\",\"index\":{d},\"offset\":{d},\"td\":{d},\"solid\":{},\"selected\":{{\"count\":{d},\"offsets\":[", .{ o, tree.off[o], tree.td[o], census3d(tree.td[o]), sel.len });
    for (sel[0..@min(sel.len, max_solid_list)], 0..) |s, j| try w.print("{s}{d}", .{ if (j == 0) "" else ",", tree.off[s[1]] });
    try w.print("]}},\"place\":\"{s}\",\"place_offset\":", .{@tagName(r.place.kind)});
    if (r.place.at != Tree.no_node) try w.print("{d}", .{tree.off[r.place.at]}) else try w.writeAll("null");
    try w.writeAll(",\"layer\":");
    switch (r.place.kind) {
        .design_layer, .sheet_layer, .other_layer => {
            const po = tree.off[r.place.at];
            try w.print("{{\"offset\":{d},\"name\":", .{po});
            if (findLayerName(stream, po, std.mem.readInt(u32, stream[po..][0..4], .little))) |ln| {
                var buf: [256]u8 = undefined;
                try writeJsonStr(w, ln.utf8(&buf));
            } else try w.writeAll("null");
            try w.writeAll("}");
        },
        else => try w.writeAll("null"),
    }
    try w.writeAll(",\"definition\":");
    if (r.place.kind == .definition) {
        const po = tree.off[r.place.at];
        const dref: u16 = if (po + 0x1c <= stream.len) std.mem.readInt(u16, stream[po + 0x1a ..][0..2], .little) else 0;
        try w.print("{{\"offset\":{d},\"ref\":{d},\"name\":", .{ po, dref });
        if (if (names) |nt| nt.get(dref) else null) |nm| try writeJsonStr(w, nm) else try w.writeAll("null");
        try w.print(",\"draws_3d_only\":{}}}", .{definitionDraws3dOnly(tree, po)});
    } else try w.writeAll("null");
    try w.print(",\"category\":\"{s}\",\"status\":\"{s}\"", .{ @tagName(r.category), @tagName(r.counts.status) });
    if (r.counts.status == .ok) {
        try w.print(",\"instances\":{d},\"eligible\":{d},\"policy_suppressed\":{{", .{ r.counts.total, r.counts.eligible });
        inline for (@typeInfo(CensusCause).@"enum".fields, 0..) |g, x| try w.print("{s}\"{s}\":{d}", .{ if (x == 0) "" else ",", g.name, r.counts.suppressed[g.value] });
        try w.writeAll("}");
    } else try w.writeAll(",\"instances\":null,\"eligible\":null,\"policy_suppressed\":null");
    try w.writeAll(",\"native\":\"unknown\"}\n");
}

/// `vwx-export solid`: decode the body, build the production tree and write `solidReport`, or
/// `censusReport` under `--schema=vwx-census/1`.
pub fn cmdSolid(gpa: Allocator, io: Io, out: *Out, data: []const u8, argv: []const []const u8) !void {
    var why: []const u8 = "";
    const q = parseSolidQuery(argv, &why) catch {
        eprint(io, "vwx-export: error: {s}\n", .{why});
        return usage(io);
    };
    var st = SnappyStats{};
    var dec: Decoded = .{};
    defer dec.deinit(gpa);
    const stream = try decodeBody(gpa, data, &st, &dec);
    const complete = st.reason.len == 0 and st.end == data.len;
    const brk = chainBreak(stream, 0);
    var tree = try parseTree(gpa, stream);
    defer treeDeinit(&tree, gpa);
    // The name table is the first td55 node of 104 bytes or more, as `exportDxf` takes it.
    var names: ?NameTable = null;
    defer if (names) |*nt| nt.deinit(gpa);
    for (tree.off, tree.td) |o, t| {
        if (t != 55) continue;
        const size = std.mem.readInt(u32, stream[o..][0..4], .little);
        if (size < 104) continue;
        names = try parseNameTable(gpa, io, stream, o, size, true, false);
        break;
    }
    var head = SolidHead{ .file_bytes = data.len, .file_sha256 = undefined, .decode_complete = complete, .chain_break = brk };
    hexSha(&head.file_sha256, &.{data});
    var buf: std.Io.Writer.Allocating = .init(gpa);
    defer buf.deinit();
    var list: CensusRefList = null;
    const res = if (q.census) blk: {
        // The reference list and the definition addresses, as `exportDxf` reads them.
        for (tree.off, tree.td) |o, t| {
            const size = std.mem.readInt(u32, stream[o..][0..4], .little);
            if (t != 33 or size < 84 + 12) continue;
            list = .{ .offset = o, .entries = (size - 84) / 12 };
            break;
        }
        const ref_off = if (list) |l| l.offset else 0;
        const ref_entries = if (list) |l| l.entries else 0;
        var def_offs = std.AutoHashMap(u64, usize).init(gpa);
        defer def_offs.deinit();
        for (tree.off, tree.td) |o, t| {
            if (t != 16) continue;
            if (addrOf(stream, ref_off, ref_entries, o)) |a| try def_offs.put(a, o);
        }
        const refs = CensusRefs{ .ref_off = ref_off, .ref_entries = ref_entries, .def_offs = &def_offs };
        try treeClassify(gpa, &tree, stream, .{ .ref_off = ref_off, .ref_entries = ref_entries, .def_offs = &def_offs });
        break :blk try censusReport(gpa, &buf.writer, stream, &tree, if (names) |*nt| nt else null, &q, head, refs, list);
    } else try solidReport(gpa, &buf.writer, stream, &tree, if (names) |*nt| nt else null, &q, head);
    try out.write(buf.written());
    if (!complete) {
        eprint(io, "vwx-export: solid: the Snappy chain stopped at 0x{x:0>8} of 0x{x:0>8}: {s}\n", .{ st.end, data.len, st.reason });
        return error.DecodeFailed;
    }
    if (brk) |at| {
        eprint(io, "vwx-export: solid: the node chain breaks at 0x{x:0>8} of 0x{x:0>8}\n", .{ at, stream.len });
        return error.NodeChainBroken;
    }
    if (q.census and list == null) {
        eprint(io, "vwx-export: solid: no reference list (td33), so no instance resolves\n", .{});
        return error.NoReferenceList;
    }
    if (res.missing != 0) return error.SolidSelectorMissing;
}

/// Append the shells of the solid regions of `x` to `out`, in drawing mm. Returns a
/// decline reason for a body this writer does not take.
pub fn readXtShells(gpa: Allocator, arena: Allocator, x: *const Xt, t: [3]f64, out: *std.ArrayList(CsgShell)) !?CsgDecline {
    // Faces grouped by their shell, in stream order.
    var shell_ids = std.ArrayList(u32).empty;
    var shell_faces = std.ArrayList(std.ArrayList(Xt.Node)).empty;
    for (x.order.items) |ni| {
        const n = x.nodes.get(ni).?;
        if (n.t != xt_t.face) continue;
        if (x.get(try x.ptrField(n, xt_f.face_surface), xt_t.plane) == null) return .curved_face;
        const sh = try x.ptrField(n, xt_f.face_shell);
        const at = std.mem.indexOfScalar(u32, shell_ids.items, sh) orelse blk: {
            try shell_ids.append(arena, sh);
            try shell_faces.append(arena, .empty);
            break :blk shell_ids.items.len - 1;
        };
        try shell_faces.items[at].append(arena, n);
    }
    for (shell_ids.items, shell_faces.items) |si, faces| {
        const sh = x.get(si, xt_t.shell) orelse return error.XtBad;
        const reg = x.get(try x.ptrField(sh, xt_f.shell_region), xt_t.region) orelse return error.XtBad;
        if (try x.charField(reg, xt_f.region_type) == 'V') continue;

        var vmap = std.AutoHashMap(u32, usize).init(arena);
        var v = std.ArrayList([3]f64).empty;
        errdefer v.deinit(gpa);
        var idx = std.ArrayList(usize).empty;
        errdefer idx.deinit(gpa);
        var start = std.ArrayList(usize).empty;
        errdefer start.deinit(gpa);
        var loop_start = std.ArrayList(usize).empty;
        errdefer loop_start.deinit(gpa);
        try start.append(gpa, 0);
        try loop_start.append(gpa, 0);
        var decline: ?CsgDecline = null;
        faces: for (faces.items) |f| {
            var li = try x.ptrField(f, xt_f.face_loop);
            var nloops: usize = 0;
            while (li != 0) : (nloops += 1) {
                if (nloops > 100_000) return error.XtBad;
                const lp = x.get(li, xt_t.loop) orelse return error.XtBad;
                const f0 = try x.ptrField(lp, xt_f.loop_fin);
                var fi = f0;
                const first = idx.items.len;
                while (true) {
                    if (idx.items.len - first > 1_000_000) {
                        decline = .open_loop;
                        break :faces;
                    }
                    const fin = x.get(fi, xt_t.fin) orelse return error.XtBad;
                    const e = x.get(try x.ptrField(fin, xt_f.fin_edge), xt_t.edge) orelse {
                        decline = .dummy_fin;
                        break :faces;
                    };
                    // A tolerant edge has no curve, and its fins carry SP-curves. Between
                    // two planes it is a straight segment.
                    var c = x.nodes.get(try x.ptrField(e, xt_f.edge_curve));
                    if (c != null and c.?.t == xt_t.trimmed_curve) c = x.nodes.get(try x.ptrField(c.?, xt_f.trimmed_basis));
                    if (c != null and c.?.t != xt_t.line) {
                        decline = .curved_edge;
                        break :faces;
                    }
                    const vi = try x.ptrField(fin, xt_f.fin_vertex);
                    const vx = x.get(vi, xt_t.vertex) orelse return error.XtBad;
                    const gop = try vmap.getOrPut(vi);
                    if (!gop.found_existing) {
                        const pt = x.get(try x.ptrField(vx, xt_f.vertex_point), xt_t.point) orelse return error.XtBad;
                        const p = try x.vecField(pt, xt_f.point_pvec);
                        gop.value_ptr.* = v.items.len;
                        try v.append(gpa, .{ p[0] * 1e4 - t[0], p[1] * 1e4 - t[1], p[2] * 1e4 - t[2] });
                    }
                    try idx.append(gpa, gop.value_ptr.*);
                    fi = try x.ptrField(fin, xt_f.fin_forward);
                    if (fi == f0) break;
                }
                if (idx.items.len - first < 3) {
                    decline = .open_loop;
                    break :faces;
                }
                try start.append(gpa, idx.items.len);
                li = try x.ptrField(lp, xt_f.loop_next);
            }
            try loop_start.append(gpa, start.items.len - 1);
        }
        if (decline) |d| {
            v.deinit(gpa);
            idx.deinit(gpa);
            start.deinit(gpa);
            loop_start.deinit(gpa);
            return d;
        }
        var fs = Faces{
            .idx = try idx.toOwnedSlice(gpa),
            .start = try start.toOwnedSlice(gpa),
            .loop_start = try loop_start.toOwnedSlice(gpa),
            .volume = 0,
        };
        const vs = v.toOwnedSlice(gpa) catch |err| {
            fs.deinit(gpa);
            return err;
        };
        const o = vs[0];
        for (0..fs.start.len - 1) |l| {
            const q = fs.loop(l);
            var i: usize = 1;
            while (i + 1 < q.len) : (i += 1)
                fs.volume += dot3(sub3(vs[q[0]], o), cross3(sub3(vs[q[i]], o), sub3(vs[q[i + 1]], o))) / 6.0;
        }
        out.append(gpa, .{ .v = vs, .fs = fs }) catch |err| {
            gpa.free(vs);
            fs.deinit(gpa);
            return err;
        };
        if (fs.volume <= 0) return .inverted;
    }
    return null;
}

/// Whether `readCsg` declined a CSG result for a curved face or edge. `blockCsgWire` writes
/// the cached wireframe of these results.
pub fn csgCurved(why: CsgDecline) bool {
    return switch (why) {
        .curved_face, .curved_edge, .curved_wire, .curved_trim, .curved_param, .curved_sense, .curved_open, .curved_excess => true,
        else => false,
    };
}

/// XT node types and field indices of B-surface faces, verified on the 39 B-surface faces of
/// 4 corpus bodies.
const xt_b = struct {
    pub const b_surface = 124;
    pub const nurbs_surf = 126;
    pub const knot_mult = 127;
    pub const knot_set = 128;
    pub const b_curve = 134;
    pub const nurbs_curve = 136;
    pub const intersection = 38;
    pub const bspline_vertices = 45;
    /// B_SURFACE and B_CURVE: field 6 is the sense and field 7 the NURBS node.
    pub const sense = 6;
    pub const nurbs = 7;
    /// INTERSECTION field 7 holds the two surface pointers.
    pub const intersection_surfaces = 7;
    pub const intersection_chart = 8;
    /// CHART: field 3 is the chordal error and field 6 the points, three doubles each.
    pub const chart = 40;
    pub const chart_chordal_error = 3;
    pub const chart_points = 6;
    pub const fin_backward = 3;
    /// SP_CURVE: field 7 is the surface and field 8 the B_CURVE in its (u, v).
    pub const sp_curve = 137;
    pub const sp_surface = 7;
    pub const sp_b_curve = 8;
};

/// The largest distance in mm from a B-surface to its DXF triangles.
pub const bsurf_mesh_tol = 0.01;

/// The most grid points `bspline.Surface.meshDomain` makes for one face. Each grid point
/// writes one VERTEX and about two face VERTEX records. An export of 208635 points writes
/// 70.8 MB of DXF, about 340 bytes per point.
const bsurf_face_points = 1 << 14;

/// The most grid points of all B-surface faces of one CSG owner.
pub const bsurf_owner_points = 1 << 16;

/// The most grid points of all B-surface faces of one export, about 360 MB of DXF.
pub const bsurf_document_points = 1 << 20;

/// The most td40 vertices plus face indices that one export writes. A vertex
/// writes three coordinate groups of up to 25 bytes each. One document's 21116
/// meshes hold 2088673 vertices and 1151087 faces.
pub const mesh_document_entries = 1 << 23;

/// The largest proved td113 mesh bound in mm of an `exact` row. Flat 2x2
/// patches prove 1.6e-30 to 5.6e-17 mm, and up to 4.5e-13 mm where the twist is rounded.
/// The polyface writes 6 decimals.
pub const nurbs_flat_tol = 1e-9;

/// The mesh point budget that refused a face.
pub const BSurfBudget = enum { face, owner, document };

/// The grid point limit of the next face and the budget that sets it. The smallest budget
/// sets the limit. On a tie the document budget names it before the owner budget.
pub fn bsurfLimit(owner_left: usize, document_left: usize) struct { usize, BSurfBudget } {
    const limit = @min(bsurf_face_points, owner_left, document_left);
    const budget: BSurfBudget = if (limit == document_left) .document else if (limit == owner_left) .owner else .face;
    return .{ limit, budget };
}

/// The `b_surface_mesh_budget` row of XT face `face` of the CSG owner at `off`. The reason is
/// null. The polyface writer maps the face, and `limit` points of `budget` stop the mesh short
/// of `tol` mm.
pub fn bsurfBudgetDiag(a: Allocator, off: usize, td: u8, face: u32, tol: f64, limit: usize, budget: BSurfBudget) !export_report.Diag {
    return .{
        .code = .b_surface_mesh_budget,
        .off = off,
        .td = td,
        .reason = null,
        .detail = try std.fmt.allocPrint(a, "XT face {d}: the mesh within {d} mm needs more than {d} grid points. {d} is the {s} budget", .{ face, tol, limit, limit, @tagName(budget) }),
    };
}

test "complete export: a B-surface face over its point budget writes a b_surface_mesh_budget row with reason null and the budget detail" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    var out: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer out.deinit();
    const limit, const budget = bsurfLimit(100, bsurf_document_points);
    try export_report.writeDiag(&out.writer, try bsurfBudgetDiag(arena.allocator(), 4096, 84, 7, bsurf_mesh_tol, limit, budget));
    try std.testing.expectEqualStrings(
        "{\"schema\":\"vwx-export/1\",\"kind\":\"diagnostic\",\"code\":\"b_surface_mesh_budget\",\"source_offset\":4096,\"node_type\":84,\"reason\":null,\"detail\":\"XT face 7: the mesh within 0.01 mm needs more than 100 grid points. 100 is the owner budget\"}\n",
        out.written(),
    );
}

test "bsurfLimit: the smallest of the face, owner and document budgets limits a face mesh" {
    try std.testing.expectEqual(.{ bsurf_face_points, BSurfBudget.face }, bsurfLimit(bsurf_owner_points, bsurf_document_points));
    try std.testing.expectEqual(.{ 100, BSurfBudget.owner }, bsurfLimit(100, bsurf_document_points));
    try std.testing.expectEqual(.{ 0, BSurfBudget.document }, bsurfLimit(100, 0));
}

fn xtInt(x: *const Xt, n: Xt.Node, bi: usize, width: u8) !u32 {
    const o = try x.fieldAt(n, bi);
    if (o + width > x.b.len) return error.XtBad;
    return switch (width) {
        1 => x.b[o],
        2 => std.mem.readInt(u16, x.b[o..][0..2], .big),
        else => std.mem.readInt(u32, x.b[o..][0..4], .big),
    };
}

/// The element count of the variable-length node `idx`. The u32 count precedes the one-word
/// index `idx + 1`.
fn xtCount(x: *const Xt, idx: u32, n: Xt.Node) !usize {
    const o = n.off[0];
    if (idx + 1 > 32767 or o < 6) return error.XtBad;
    if (std.mem.readInt(u16, x.b[o - 2 ..][0..2], .big) != idx + 1) return error.XtBad;
    return std.mem.readInt(u32, x.b[o - 6 ..][0..4], .big);
}

fn xtReals(a: Allocator, x: *const Xt, idx: u32, t: u16) ![]f64 {
    const n = x.get(idx, t) orelse return error.XtBad;
    const c = try xtCount(x, idx, n);
    if (n.off[0] + 8 * c > x.b.len) return error.XtBad;
    const out = try a.alloc(f64, c);
    for (out, 0..) |*r, i| r.* = @bitCast(std.mem.readInt(u64, x.b[n.off[0] + 8 * i ..][0..8], .big));
    return out;
}

fn xtMults(a: Allocator, x: *const Xt, idx: u32) ![]u32 {
    const n = x.get(idx, xt_b.knot_mult) orelse return error.XtBad;
    const c = try xtCount(x, idx, n);
    if (n.off[0] + 2 * c > x.b.len) return error.XtBad;
    const out = try a.alloc(u32, c);
    for (out, 0..) |*r, i| r.* = std.mem.readInt(u16, x.b[n.off[0] + 2 * i ..][0..2], .big);
    return out;
}

/// The NURBS_SURF fields: u_periodic v_periodic u_degree v_degree n_u n_v u_knot_type
/// v_knot_type n_u_knots n_v_knots rational u_closed v_closed surface_form vertex_dim
/// bspline_vertices u_knot_mult v_knot_mult u_knots v_knots.
fn xtSurfaceFields(a: Allocator, x: *const Xt, ns: Xt.Node) !bsa.SurfaceFields {
    return .{
        .u_periodic = try xtInt(x, ns, 0, 1) != 0,
        .v_periodic = try xtInt(x, ns, 1, 1) != 0,
        .u_degree = try xtInt(x, ns, 2, 2),
        .v_degree = try xtInt(x, ns, 3, 2),
        .n_u = try xtInt(x, ns, 4, 4),
        .n_v = try xtInt(x, ns, 5, 4),
        .rational = try xtInt(x, ns, 10, 1) != 0,
        .u_closed = try xtInt(x, ns, 11, 1) != 0,
        .v_closed = try xtInt(x, ns, 12, 1) != 0,
        .vertex_dim = try xtInt(x, ns, 14, 2),
        .vertices = try xtReals(a, x, try x.ptrField(ns, 15), xt_b.bspline_vertices),
        .u_mult = xtFirst(u32, try xtMults(a, x, try x.ptrField(ns, 16)), try xtInt(x, ns, 8, 4)),
        .v_mult = xtFirst(u32, try xtMults(a, x, try x.ptrField(ns, 17)), try xtInt(x, ns, 9, 4)),
        .u_knots = xtFirst(f64, try xtReals(a, x, try x.ptrField(ns, 18), xt_b.knot_set), try xtInt(x, ns, 8, 4)),
        .v_knots = xtFirst(f64, try xtReals(a, x, try x.ptrField(ns, 19), xt_b.knot_set), try xtInt(x, ns, 9, 4)),
    };
}

/// The fields of SWEPT_SURF `sn`, C(u) + v·d with C the B_CURVE section, as a surface of
/// degree 1 in v. The v range covers every POINT of `x` with a margin. When the B_CURVE edges of `face`
/// cross the seam of a closed section, the seam moves to a knot of multiplicity `degree`
/// that they do not cross. A face on a closed surface with one loop gets no seam edge.
fn xtSweptFields(a: Allocator, x: *const Xt, sn: Xt.Node, face: Xt.Node) !bsa.SurfaceFields {
    const f = try xtSweptAt(a, x, sn, null);
    if (!f.u_closed) return f;
    const bs = try bsa.Surface.init(a, f);
    var us: std.ArrayList([]f64) = .empty;
    var li = try x.ptrField(face, xt_f.face_loop);
    while (li != 0) : (li = try x.ptrField(x.get(li, xt_t.loop) orelse return error.XtBad, xt_f.loop_next)) {
        const fin0 = try x.ptrField(x.get(li, xt_t.loop) orelse return error.XtBad, xt_f.loop_fin);
        var fi = fin0;
        while (true) {
            if (us.items.len > 4096) return error.XtBad;
            const fin = x.get(fi, xt_t.fin) orelse return error.XtBad;
            if (x.get(try x.ptrField(fin, xt_f.fin_edge), xt_t.edge)) |e| if (x.get(try x.ptrField(e, xt_f.edge_curve), xt_b.b_curve)) |c| {
                const bc = try xtBCurve(a, x, c);
                const d = bc.domain();
                const u = try a.alloc(f64, 17);
                for (u, 0..) |*w, i| w.* = (try bsa.invert(bs, .{}, try bc.eval(d[0] + (d[1] - d[0]) * @as(f64, @floatFromInt(i)) / 16))).u;
                try us.append(a, u);
            };
            fi = try x.ptrField(fin, xt_f.fin_forward);
            if (fi == fin0) break;
        }
    }
    const k = f.u_knots;
    const per = k[k.len - 1] - k[0];
    for (k[0 .. k.len - 1], 0..) |s, ks| {
        if (ks > 0 and f.u_mult[ks] != f.u_degree) continue;
        var crossed = false;
        for (us.items) |u| for (u[1..], u[0 .. u.len - 1]) |p, q| {
            if (@abs(@mod(p - s, per) - @mod(q - s, per)) > per / 2) crossed = true;
        };
        if (!crossed) return if (ks == 0) f else xtSweptAt(a, x, sn, ks);
    }
    return f;
}

/// The fields of `xtSweptFields` with the section's seam at its knot `seam`, which has
/// multiplicity `degree`. The knots past the seam move up by the period.
fn xtSweptAt(a: Allocator, x: *const Xt, sn: Xt.Node, seam: ?usize) !bsa.SurfaceFields {
    // XT writes the null double for a sweep with no scale.
    if (try x.realField(sn, 9) != -31415800000000) return error.XtBad;
    const bc = x.get(try x.ptrField(sn, 7), xt_b.b_curve) orelse return error.XtBad;
    const nc = x.get(try x.ptrField(bc, xt_b.nurbs), xt_b.nurbs_curve) orelse return error.XtBad;
    var c = try xtCurveFields(a, x, nc);
    const dim = c.vertex_dim;
    if (dim != (if (c.rational) @as(usize, 4) else 3) or c.vertices.len != c.n_vertices * dim) return error.XtBad;
    const d = unit3(try x.vecField(sn, 8));
    if (seam) |ks| c = try xtRotateSeam(a, c, ks);
    var lo: f64 = std.math.inf(f64);
    var hi: f64 = -std.math.inf(f64);
    for (x.order.items) |ni| {
        const n = x.nodes.get(ni).?;
        if (n.t != xt_t.point) continue;
        const t = dot3(try x.vecField(n, xt_f.point_pvec), d);
        lo = @min(lo, t);
        hi = @max(hi, t);
    }
    var clo: f64 = std.math.inf(f64);
    var chi: f64 = -std.math.inf(f64);
    for (0..c.n_vertices) |i| {
        const q = c.vertices[i * dim ..][0..dim];
        const w = if (c.rational) q[3] else 1;
        const t = (q[0] * d[0] + q[1] * d[1] + q[2] * d[2]) / w;
        clo = @min(clo, t);
        chi = @max(chi, t);
    }
    // A pcurve along an end of the range can step past it by rounding.
    const pad = (hi - clo - (lo - chi)) / 16;
    const v0 = lo - chi - pad;
    const v1 = hi - clo + pad;
    if (!(v1 > v0)) return error.XtBad;
    const verts = try a.alloc(f64, 2 * c.vertices.len);
    for (0..c.n_vertices) |i| for ([2]f64{ v0, v1 }, 0..) |v, j| {
        const q = c.vertices[i * dim ..][0..dim];
        const o = verts[(2 * i + j) * dim ..][0..dim];
        const w = if (c.rational) q[3] else 1;
        for (0..3) |m| o[m] = q[m] + w * v * d[m];
        if (c.rational) o[3] = w;
    };
    return .{
        .u_periodic = c.periodic,
        .u_degree = c.degree,
        .v_degree = 1,
        .n_u = c.n_vertices,
        .n_v = 2,
        .rational = c.rational,
        .u_closed = c.closed,
        .vertex_dim = dim,
        .vertices = verts,
        .u_mult = c.knot_mult,
        .v_mult = try a.dupe(u32, &.{ 2, 2 }),
        .u_knots = c.knots,
        .v_knots = try a.dupe(f64, &.{ v0, v1 }),
    };
}

/// The closed clamped curve `c` started at its knot `ks` of multiplicity `degree`. The old
/// seam becomes a knot of multiplicity `degree`, and the knots before `ks` move up by the
/// period.
fn xtRotateSeam(a: Allocator, c: bsa.CurveFields, ks: usize) !bsa.CurveFields {
    const k = c.knots;
    const m = c.knot_mult;
    const p: u32 = @intCast(c.degree);
    const dim = c.vertex_dim;
    const last = k.len - 1;
    if (k.len != m.len or ks == 0 or ks >= last or m[ks] != p or m[0] != p + 1 or m[last] != p + 1) return error.XtBad;
    var at: usize = 0;
    for (m[0..ks]) |q| at += q;
    if (at > c.n_vertices or c.vertices.len != c.n_vertices * dim) return error.XtBad;
    const per = k[last] - k[0];
    var nk: std.ArrayList(f64) = .empty;
    var nm: std.ArrayList(u32) = .empty;
    try nk.appendSlice(a, k[ks..]);
    try nm.append(a, p + 1);
    try nm.appendSlice(a, m[ks + 1 .. last]);
    try nm.append(a, p);
    for (k[1 .. ks + 1]) |q| try nk.append(a, q + per);
    try nm.appendSlice(a, m[1..ks]);
    try nm.append(a, p + 1);
    var nv: std.ArrayList(f64) = .empty;
    try nv.appendSlice(a, c.vertices[(at - 1) * dim ..]);
    try nv.appendSlice(a, c.vertices[dim .. at * dim]);
    var r = c;
    r.knots = nk.items;
    r.knot_mult = nm.items;
    r.vertices = nv.items;
    return r;
}

/// The NURBS_CURVE fields: degree n_vertices vertex_dim n_knots knot_type periodic closed
/// rational curve_form bspline_vertices knot_mult knots.
fn xtCurveFields(a: Allocator, x: *const Xt, nc: Xt.Node) !bsa.CurveFields {
    return .{
        .degree = try xtInt(x, nc, 0, 2),
        .n_vertices = try xtInt(x, nc, 1, 4),
        .vertex_dim = try xtInt(x, nc, 2, 2),
        .periodic = try xtInt(x, nc, 5, 1) != 0,
        .closed = try xtInt(x, nc, 6, 1) != 0,
        .rational = try xtInt(x, nc, 7, 1) != 0,
        .vertices = try xtReals(a, x, try x.ptrField(nc, 9), xt_b.bspline_vertices),
        .knot_mult = xtFirst(u32, try xtMults(a, x, try x.ptrField(nc, 10)), try xtInt(x, nc, 3, 4)),
        .knots = xtFirst(f64, try xtReals(a, x, try x.ptrField(nc, 11), xt_b.knot_set), try xtInt(x, nc, 3, 4)),
    };
}

/// The first `n` entries of a knot or multiplicity array. A KNOT_SET or KNOT_MULT array can hold
/// more entries than the knot count. One measured surface has 7 knots in arrays of 9,
/// padded with knot -31415800000000 of multiplicity 0.
fn xtFirst(comptime T: type, s: []const T, n: u32) []const T {
    return s[0..@min(s.len, n)];
}

fn wirePt(wire: []const u8, i: usize) [3]f64 {
    return .{ coord(wire, 24 * i), coord(wire, 24 * i + 8), coord(wire, 24 * i + 16) };
}

/// The B-spline curve of the B_CURVE node `bc`.
fn xtBCurve(a: Allocator, x: *const Xt, bc: Xt.Node) !bsa.Curve {
    const nc = x.get(try x.ptrField(bc, xt_b.nurbs), xt_b.nurbs_curve) orelse return error.XtBad;
    return bsa.Curve.init(a, try xtCurveFields(a, x, nc));
}

fn xtVertexPoint(x: *const Xt, vi: u32) ![3]f64 {
    const vx = x.get(vi, xt_t.vertex) orelse return error.XtBad;
    const pt = x.get(try x.ptrField(vx, xt_f.vertex_point), xt_t.point) orelse return error.XtBad;
    return x.vecField(pt, xt_f.point_pvec);
}

/// One B-surface face of a CSG result: its mesh in drawing units, or the cause of its refusal.
const BSurfFace = struct {
    face: u32,
    mesh: ?bsa.Mesh = null,
    why: []const u8 = "",
    category: bsa.Category = .missing_decoder,
    /// Set when the face needs more grid points than `limit` to reach its mesh tolerance.
    budget: ?BSurfBudget = null,
    limit: usize = 0,
};

const BSurfRead = struct {
    faces: std.ArrayList(BSurfFace) = .empty,
    /// The faces on other surface types. The cached wire draws their edges.
    other: usize = 0,

    pub fn deinit(r: *BSurfRead, gpa: Allocator) void {
        for (r.faces.items) |f| if (f.mesh) |m| m.deinit(gpa);
        r.faces.deinit(gpa);
    }
};

/// The XT body of the CSG result below the owner at `off`, with its placement, its section 0
/// points and its section 13 records. Null when the result or its XT body is unreadable.
const CsgXt = struct { x: Xt, place: bsa.Place, wire: []const u8, recs: []const u8 };

pub fn csgXt(a: Allocator, stream: []const u8, tree: *const Tree, off: usize) !?CsgXt {
    return csgXtAt(a, stream, csgResult(tree, off) orelse return null);
}

/// `csgXt` for the td114 node at `ro`.
pub fn csgXtAt(a: Allocator, stream: []const u8, ro: usize) !?CsgXt {
    const dir = csgDirectory(stream, ro) catch return null;
    const s0 = dir.at[0] orelse return null;
    // A body with no edge, such as one closed B_SURFACE face, has no section 13.
    const s13 = dir.at[13] orelse dir.next(s0);
    const s19 = dir.at[19] orelse return null;
    if (s13 != dir.next(s0) or s0 >= s13 or (s13 - s0) % 24 != 0 or s19 >= dir.node_end) return null;
    const t = dir.translation(stream) catch return null;
    const x = Xt.parse(a, stream[s19..dir.node_end]) catch |e| switch (e) {
        error.OutOfMemory => return e,
        else => return null,
    };
    return .{ .x = x, .place = bsa.Place.xt(t), .wire = stream[s0..s13], .recs = if (dir.at[13] == null) &.{} else stream[s13..dir.next(s13)] };
}

/// The largest distance in mm from a curve that `readXtSab` fits to the surfaces it lies on.
pub const sab_fit_tol = 1e-4;

/// The most nodes of one fitted curve.
const sab_fit_nodes = 2048;

/// A C1 piecewise cubic through `p[i]` with derivative `d[i]` at parameter `t[i]`. A curve
/// in (u, v) has 0 as its third coordinate.
const Hermite = struct {
    t: std.ArrayList(f64) = .empty,
    p: std.ArrayList([3]f64) = .empty,
    d: std.ArrayList([3]f64) = .empty,

    pub fn insert(h: *Hermite, a: Allocator, i: usize, t: f64, p: [3]f64, d: [3]f64) !void {
        try h.t.insert(a, i, t);
        try h.p.insert(a, i, p);
        try h.d.insert(a, i, d);
    }

    /// The Bézier control points of segment `i`.
    pub fn bezier(h: Hermite, i: usize) [4][3]f64 {
        const dt = h.t.items[i + 1] - h.t.items[i];
        const p0 = h.p.items[i];
        const p1 = h.p.items[i + 1];
        return .{ p0, add3(p0, scale3(h.d.items[i], dt / 3)), sub3(p1, scale3(h.d.items[i + 1], dt / 3)), p1 };
    }

    /// The point and derivative at fraction `s` of segment `i`.
    pub fn at(h: Hermite, i: usize, s: f64) [2][3]f64 {
        const b = h.bezier(i);
        const dt = h.t.items[i + 1] - h.t.items[i];
        const r = 1 - s;
        var p: [3]f64 = undefined;
        var d: [3]f64 = undefined;
        for (0..3) |c| {
            p[c] = b[0][c] * r * r * r + 3 * b[1][c] * r * r * s + 3 * b[2][c] * r * s * s + b[3][c] * s * s * s;
            d[c] = 3 * ((b[1][c] - b[0][c]) * r * r + 2 * (b[2][c] - b[1][c]) * r * s + (b[3][c] - b[2][c]) * s * s) / dt;
        }
        return .{ p, d };
    }

    /// The point and derivative at `t`, clamped to the parameter range.
    pub fn eval(h: Hermite, t: f64) [2][3]f64 {
        const ts = h.t.items;
        var lo: usize = 0;
        var hi: usize = ts.len - 1;
        while (hi - lo > 1) {
            const mid = (lo + hi) / 2;
            if (t < ts[mid]) hi = mid else lo = mid;
        }
        return h.at(lo, std.math.clamp((t - ts[lo]) / (ts[lo + 1] - ts[lo]), 0, 1));
    }

    /// The same curve as a clamped cubic B-spline with expanded knots: the first and last
    /// parameter 4 times, every inner parameter twice. Its control points are the Bézier
    /// points of the segments without the inner nodes. A node lies on the line between its
    /// neighbours at the ratio of the segment lengths, which double knots of a C1 cubic give.
    pub fn bspline(h: Hermite, a: Allocator) !struct { knots: []f64, points: [][3]f64 } {
        const segs = h.t.items.len - 1;
        const knots = try a.alloc(f64, 2 * segs + 6);
        const points = try a.alloc([3]f64, 2 * segs + 2);
        for (knots, 0..) |*q, m| q.* = h.t.items[if (m < 4) 0 else if (m >= knots.len - 4) segs else (m - 2) / 2];
        points[0] = h.p.items[0];
        for (0..segs) |i| {
            const b = h.bezier(i);
            points[1 + 2 * i] = b[1];
            points[2 + 2 * i] = b[2];
        }
        points[points.len - 1] = h.p.items[segs];
        return .{ .knots = knots, .points = points };
    }
};

/// A surface that `readXtSab` fits curves on, in export units.
const FitSurface = union(enum) {
    /// The plane through `p` with unit normal `n`.
    plane: struct { p: [3]f64, n: [3]f64 },
    /// `place` maps the source coordinates of `bs` to export units.
    spline: struct { bs: bsa.Surface, place: bsa.Place },
    /// The cylinder of radius `r` about the line through `p` along the unit `axis`.
    cylinder: struct { p: [3]f64, axis: [3]f64, r: f64 },
    /// A CONE, SPHERE or TORUS in export units.
    revolve: XtRevolve,

    /// A surface point `q` with its unit normal `n`, and on a spline its (u, v) and the
    /// derivatives there.
    pub const Foot = struct { q: [3]f64, n: [3]f64, uv: [2]f64 = .{ 0, 0 }, su: [3]f64 = .{ 0, 0, 0 }, sv: [3]f64 = .{ 0, 0, 0 } };

    /// How a foot on a spline treats the seam of a closed direction. `clamp` keeps the side
    /// of `start`, as a curve in (u, v) needs. `cross` lets a step leave the domain at the seam
    /// and come back at the other end, so a foot started on the seam reaches the side where
    /// the point lies. An open direction is clamped either way.
    pub const Seam = enum { clamp, cross };

    /// The surface point nearest `p`, by Gauss-Newton steps in (u, v) from `start` or else from
    /// `bsa.invert`, kept in the domain as `seam` says. Null where the surface normal vanishes.
    pub fn foot(fs: FitSurface, p: [3]f64, start: ?[2]f64, seam: Seam) !?Foot {
        switch (fs) {
            .plane => |pl| return .{ .q = sub3(p, scale3(pl.n, dot3(sub3(p, pl.p), pl.n))), .n = pl.n },
            .cylinder => |cy| {
                const on = add3(cy.p, scale3(cy.axis, dot3(sub3(p, cy.p), cy.axis)));
                const rad = sub3(p, on);
                if (!(len3(rad) > 1e-9 * cy.r)) return null;
                const n = unit3(rad);
                return .{ .q = add3(on, scale3(n, cy.r)), .n = n };
            },
            .revolve => |rv| {
                const d = sub3(p, rv.p);
                const z = dot3(d, rv.axis);
                const radial = sub3(d, scale3(rv.axis, z));
                const rho = len3(radial);
                if (rv.kind == .sphere) {
                    if (!(len3(d) > 1e-9 * rv.r)) return null;
                    const n = unit3(d);
                    return .{ .q = add3(rv.p, scale3(n, rv.r)), .n = n };
                }
                if (!(rho > 1e-9 * (rv.r + rv.b + @abs(z)))) return null;
                const e = scale3(radial, 1 / rho);
                if (rv.kind == .torus) {
                    const c = add3(rv.p, scale3(e, rv.r));
                    const dc = sub3(p, c);
                    if (!(len3(dc) > 1e-9 * rv.b)) return null;
                    const n = unit3(dc);
                    return .{ .q = add3(c, scale3(n, rv.b)), .n = n };
                }
                const k2 = 1 + rv.slope * rv.slope;
                const s = ((rho - rv.r) * rv.slope + z) / k2;
                return .{ .q = add3(add3(rv.p, scale3(rv.axis, s)), scale3(e, rv.r + rv.slope * s)), .n = scale3(sub3(e, scale3(rv.axis, rv.slope)), 1 / @sqrt(k2)) };
            },
            .spline => |sp| {
                const r = sp.bs.domain();
                var uv = start orelse blk: {
                    const iv = try bsa.invert(sp.bs, sp.place, p);
                    break :blk [2]f64{ iv.u, iv.v };
                };
                const stay = struct {
                    fn domain(t: f64, lo: f64, hi: f64, wrap: bool) f64 {
                        if (wrap and hi > lo and (t < lo or t > hi)) return lo + @mod(t - lo, hi - lo);
                        return std.math.clamp(t, lo, hi);
                    }
                }.domain;
                const wrap = [2]bool{ seam == .cross and sp.bs.closed_u, seam == .cross and sp.bs.closed_v };
                uv = .{ stay(uv[0], r.u0, r.u1, wrap[0]), stay(uv[1], r.v0, r.v1, wrap[1]) };
                var f: Foot = undefined;
                for (0..40) |it| {
                    const dv = try sp.bs.derivs(uv[0], uv[1]);
                    f = .{ .q = sp.place.apply(dv[0]), .n = undefined, .uv = uv, .su = scale3(dv[1], sp.place.scale), .sv = scale3(dv[2], sp.place.scale) };
                    if (it == 39) break;
                    const e = sub3(p, f.q);
                    const a11 = dot3(f.su, f.su);
                    const a12 = dot3(f.su, f.sv);
                    const a22 = dot3(f.sv, f.sv);
                    const det = a11 * a22 - a12 * a12;
                    if (!(det > 0)) return null;
                    const du = (dot3(f.su, e) * a22 - dot3(f.sv, e) * a12) / det;
                    const dw = (a11 * dot3(f.sv, e) - a12 * dot3(f.su, e)) / det;
                    const next = [2]f64{ stay(uv[0] + du, r.u0, r.u1, wrap[0]), stay(uv[1] + dw, r.v0, r.v1, wrap[1]) };
                    if (next[0] == uv[0] and next[1] == uv[1]) break;
                    uv = next;
                }
                const n = cross3(f.su, f.sv);
                if (!(len3(n) > 1e-9 * len3(f.su) * len3(f.sv))) return null;
                f.n = unit3(n);
                return f;
            },
        }
    }

    /// The distance from `p` to its foot, or null where the foot is undefined.
    pub fn dist(fs: FitSurface, p: [3]f64, start: ?[2]f64, seam: Seam) !?f64 {
        const f = try fs.foot(p, start, seam) orelse return null;
        return dist3(p, f.q);
    }
};

/// A point `p` where two surfaces meet, the unit tangent `d` of their curve there, and the
/// (u, v) on each surface.
const FitMeet = struct { p: [3]f64, d: [3]f64, uv: [2][2]f64 };

/// The point where `s1` and `s2` meet near `x0`. Each step moves the point along the two
/// surface normals onto both tangent planes. Null where the surfaces meet at less than 0.01°
/// or the steps do not settle within `tol`/1000 in 30 steps.
fn fitMeet(s1: FitSurface, s2: FitSurface, x0: [3]f64, uv: ?[2][2]f64, tol: f64) !?FitMeet {
    var x = x0;
    var st: [2]?[2]f64 = if (uv) |q| .{ q[0], q[1] } else .{ null, null };
    for (0..30) |_| {
        const f1 = try s1.foot(x, st[0], .cross) orelse return null;
        const f2 = try s2.foot(x, st[1], .cross) orelse return null;
        st = .{ f1.uv, f2.uv };
        const c = dot3(f1.n, f2.n);
        const det = 1 - c * c;
        if (!(det > 3e-8)) return null;
        const b1 = dot3(f1.n, sub3(f1.q, x));
        const b2 = dot3(f2.n, sub3(f2.q, x));
        const step = add3(scale3(f1.n, (b1 - c * b2) / det), scale3(f2.n, (b2 - c * b1) / det));
        x = add3(x, step);
        if (len3(step) <= tol * 1e-3) return .{ .p = x, .d = unit3(cross3(f1.n, f2.n)), .uv = .{ f1.uv, f2.uv } };
    }
    return null;
}

/// The foot of `x` on `s1` as a point where `s1` and `s2` meet, with unit tangent along `d`, when
/// it lies within `tol` of `s2`. For surfaces that meet too flat for `fitMeet`.
fn touchMeet(s1: FitSurface, s2: FitSurface, x: [3]f64, uv: ?[2][2]f64, d: [3]f64, tol: f64) !?FitMeet {
    const f1 = try s1.foot(x, if (uv) |q| q[0] else null, .cross) orelse return null;
    const f2 = try s2.foot(f1.q, if (uv) |q| q[1] else null, .cross) orelse return null;
    if (!(dist3(f1.q, f2.q) <= tol) or !(len3(d) > 0)) return null;
    return .{ .p = f1.q, .d = unit3(d), .uv = .{ f1.uv, f2.uv } };
}

const FitRead = union(enum) { fit: Hermite, declined: []const u8 };

/// Each segment of a fit is checked at 3 points. Its stated deviation is the largest of
/// `fit_steps` + 1 even points per segment, which can exceed the check tolerance.
const fit_steps = 40;

/// The largest distance of `h` from the surfaces `fs`. The foot of each point starts from the
/// foot of the point before. Null when a foot fails.
fn fitGap(h: Hermite, fs: []const FitSurface) !?f64 {
    var g: f64 = 0;
    for (fs) |sf| {
        var start: ?[2]f64 = null;
        for (0..h.p.items.len - 1) |i| for (0..fit_steps + 1) |j| {
            const q = h.at(i, @as(f64, @floatFromInt(j)) / fit_steps)[0];
            const f = try sf.foot(q, start, .cross) orelse return null;
            start = f.uv;
            g = @max(g, dist3(q, f.q));
        };
    }
    return @max(g, sab_fitol);
}

/// The largest distance between the surface point of the pcurve `h` on `fs` and the edge
/// curve `e`.
fn pcurveGap(h: Hermite, fs: FitSurface, e: EdgeEval) !f64 {
    var g: f64 = 0;
    const r = fs.spline.bs.domain();
    for (0..h.p.items.len - 1) |i| for (0..fit_steps + 1) |j| {
        const s = @as(f64, @floatFromInt(j)) / fit_steps;
        const uv = h.at(i, s)[0];
        const q = fs.spline.place.apply(try fs.spline.bs.eval(std.math.clamp(uv[0], r.u0, r.u1), std.math.clamp(uv[1], r.v0, r.v1)));
        g = @max(g, dist3(q, (try e.at(h.t.items[i] + (h.t.items[i + 1] - h.t.items[i]) * s))[0]));
    };
    return @max(g, sab_fitol);
}

/// The curve where `s1` and `s2` meet, from `pa` to `pb`, as a cubic through points where
/// both surfaces meet within `tol`/1000, at unit tangents, over the chord length.
///
/// The first nodes are the chart points between the projections of `pa` and `pb` on the chart
/// polyline, each moved onto both surfaces. A projection farther than `reach` from its
/// vertex declines as `chart_ends`. Every segment is checked at a quarter, half and three
/// quarters of its parameter. A point farther than `tol` from either surface, plus the
/// distance of the segment's vertex ends from that surface, gets a node at the segment's
/// middle. Where the surfaces touch at a vertex end, the tangent there runs to the next node.
/// Where they meet too flat for `fitMeet`, a node is the foot on `s1` when it lies within
/// `tol` of `s2`, with the tangent of its neighbours' chord.
///
/// A vertex end that lies off a surface by more than `tol` and at most `end_gap` lies off the
/// curve where the surfaces meet, so no node reaches it: its segment passes once it is at most
/// `end_gap` long. plugin.combined.01 holds such vertices 2.5e-3 to 6.5e-3 mm off.
/// `end_off`, when given, receives the largest distance of a vertex end from either surface.
fn fitIntersection(a: Allocator, s1: FitSurface, s2: FitSurface, chart: []const [3]f64, pa: [3]f64, pb: [3]f64, reach: f64, tol: f64, end_gap: f64, end_off: ?*f64) !FitRead {
    if (chart.len < 2) return .{ .declined = "chart_short" };
    if (dist3(chart[0], chart[chart.len - 1]) <= reach) return .{ .declined = "chart_closed" };
    var sig: [2]f64 = undefined;
    for ([2][3]f64{ pa, pb }, &sig) |q, *sg| {
        var best = std.math.inf(f64);
        for (chart[0 .. chart.len - 1], chart[1..], 0..) |c0, c1, i| {
            const d = sub3(c1, c0);
            const dd = dot3(d, d);
            const f = if (dd > 0) std.math.clamp(dot3(sub3(q, c0), d) / dd, 0, 1) else 0;
            const e = dist3(q, add3(c0, scale3(d, f)));
            if (e < best) {
                best = e;
                sg.* = @as(f64, @floatFromInt(i)) + f;
            }
        }
        if (best > reach) return .{ .declined = "chart_ends" };
    }
    if (sig[0] == sig[1]) return .{ .declined = "chart_ends" };
    var pts: std.ArrayList([3]f64) = .empty;
    try pts.append(a, pa);
    var j: f64 = if (sig[0] < sig[1]) @floor(sig[0]) + 1 else @ceil(sig[0]) - 1;
    const step: f64 = if (sig[0] < sig[1]) 1 else -1;
    while ((j - sig[1]) * step < 0) : (j += step) {
        const q = chart[@intFromFloat(j)];
        if (dist3(q, pa) > 100 * tol and dist3(q, pb) > 100 * tol) try pts.append(a, q);
    }
    try pts.append(a, pb);

    // Vertex ends stay where they are. Their distances from the surfaces widen the check.
    var off: [2][2]f64 = undefined;
    var h = Hermite{};
    var uvs: std.ArrayList([2][2]f64) = .empty;
    var prev: ?[2][2]f64 = null;
    var touch = [2]bool{ false, false };
    for (pts.items, 0..) |q, i| {
        const end = i == 0 or i == pts.items.len - 1;
        const m: FitMeet = if (end) blk: {
            const f1 = try s1.foot(q, if (prev) |pv| pv[0] else null, .cross) orelse return .{ .declined = "fit_normal" };
            const f2 = try s2.foot(q, if (prev) |pv| pv[1] else null, .cross) orelse return .{ .declined = "fit_normal" };
            off[@intFromBool(i != 0)] = .{ dist3(q, f1.q), dist3(q, f2.q) };
            const n = cross3(f1.n, f2.n);
            touch[@intFromBool(i != 0)] = !(len3(n) > 1.7e-4);
            const d = if (len3(n) > 1.7e-4) n else sub3(pts.items[if (i == 0) 1 else i - 1], q);
            break :blk .{ .p = q, .d = unit3(d), .uv = .{ f1.uv, f2.uv } };
        } else try fitMeet(s1, s2, q, prev, tol) orelse
            try touchMeet(s1, s2, q, prev, sub3(pts.items[i + 1], pts.items[i - 1]), tol) orelse
            return .{ .declined = "fit_tangent" };
        prev = m.uv;
        try h.insert(a, i, 0, m.p, m.d);
        try uvs.append(a, m.uv);
    }
    const chord = struct {
        pub fn set(hh: *Hermite, ends: [2]bool) void {
            const n = hh.p.items.len;
            hh.t.items[0] = 0;
            for (1..n) |i| hh.t.items[i] = hh.t.items[i - 1] + dist3(hh.p.items[i - 1], hh.p.items[i]);
            for (0..n) |i| {
                const ref = sub3(hh.p.items[@min(i + 1, n - 1)], hh.p.items[i -| 1]);
                if (dot3(hh.d.items[i], ref) < 0) hh.d.items[i] = scale3(hh.d.items[i], -1);
            }
            if (ends[0]) hh.d.items[0] = unit3(sub3(hh.p.items[1], hh.p.items[0]));
            if (ends[1]) hh.d.items[n - 1] = unit3(sub3(hh.p.items[n - 1], hh.p.items[n - 2]));
        }
    }.set;
    chord(&h, touch);
    var i: usize = 0;
    while (i + 1 < h.p.items.len) {
        const n = h.p.items.len;
        var ok = true;
        check: for ([3]f64{ 0.25, 0.5, 0.75 }) |s| {
            const x = h.at(i, s)[0];
            for ([2]FitSurface{ s1, s2 }, 0..) |sf, w| {
                var allow = tol;
                if (i == 0) allow += off[0][w] * (1 - s);
                if (i + 2 == n) allow += off[1][w] * s;
                const d = try sf.dist(x, uvs.items[i][w], .cross) orelse return .{ .declined = "fit_normal" };
                if (d > allow) {
                    ok = false;
                    break :check;
                }
            }
        }
        if (!ok and dist3(h.p.items[i], h.p.items[i + 1]) <= end_gap) {
            const at_end = @max(if (i == 0) @max(off[0][0], off[0][1]) else 0, if (i + 2 == n) @max(off[1][0], off[1][1]) else 0);
            ok = at_end > tol and at_end <= end_gap;
        }
        if (ok) {
            i += 1;
            continue;
        }
        if (n >= sab_fit_nodes) return .{ .declined = "fit_nodes" };
        const x = h.at(i, 0.5)[0];
        const m = try fitMeet(s1, s2, x, uvs.items[i], tol) orelse
            try touchMeet(s1, s2, x, uvs.items[i], sub3(h.p.items[i + 1], h.p.items[i]), tol) orelse
            return .{ .declined = "fit_tangent" };
        try h.insert(a, i + 1, 0, m.p, m.d);
        try uvs.insert(a, i + 1, m.uv);
        chord(&h, touch);
    }
    if (end_off) |eo| eo.* = @max(@max(off[0][0], off[0][1]), @max(off[1][0], off[1][1]));
    return .{ .fit = h };
}

/// The 3D curve of a `readXtSab` edge at edge parameter τ, in export units: point and
/// derivative.
const EdgeEval = union(enum) {
    /// The point `p + d·τ`.
    line: struct { p: [3]f64, d: [3]f64 },
    /// `place` maps to export units. The edge runs over the negated curve parameters when
    /// `neg` is set.
    bcurve: struct { c: bsa.Curve, place: bsa.Place, neg: bool },
    fit: Hermite,

    pub fn at(e: EdgeEval, t: f64) ![2][3]f64 {
        switch (e) {
            .line => |l| return .{ add3(l.p, scale3(l.d, t)), l.d },
            .bcurve => |b| {
                const r = b.c.domain();
                const s = if (b.neg) -t else t;
                const hs = 1e-6 * (r[1] - r[0]);
                const lo = @max(r[0], s - hs);
                const hi = @min(r[1], s + hs);
                const d = scale3(sub3(try b.c.eval(hi), try b.c.eval(lo)), b.place.scale / (hi - lo));
                return .{ b.place.apply(try b.c.eval(std.math.clamp(s, r[0], r[1]))), if (b.neg) scale3(d, -1) else d };
            },
            .fit => |h| return h.eval(t),
        }
    }
};

/// The curve in (u, v) of `fs` under the edge curve `e` over the edge parameters `t`, as a
/// cubic. The nodes start at 5 even parameters. At each node the (u, v) is the foot of the
/// edge point and its derivative is the least-squares solution of Su·du + Sv·dv = C′. Every
/// segment is checked at a quarter, half and three quarters, where S(u, v) must lie within
/// `tol` of the edge point. A failed segment gets a node at its middle.
///
/// On a surface closed in one direction, a point on the seam has two (u, v). Each of the 5
/// first nodes then takes its foot without a start, and an end node on the seam takes the
/// side of the node beside it.
///
/// The first node of a surface open in both directions takes its foot from `seed` when given.
fn fitPcurve(a: Allocator, fs: FitSurface, e: EdgeEval, t: [2]f64, tol: f64, seed: ?[2]f64) !FitRead {
    const Node = struct {
        pub fn at(sf: FitSurface, ev: EdgeEval, tt: f64, start: ?[2]f64, tl: f64) !?[2][3]f64 {
            const c = try ev.at(tt);
            const f = try sf.foot(c[0], start, .clamp) orelse return null;
            if (dist3(f.q, c[0]) > tl) return null;
            const a11 = dot3(f.su, f.su);
            const a12 = dot3(f.su, f.sv);
            const a22 = dot3(f.sv, f.sv);
            const det = a11 * a22 - a12 * a12;
            const b1 = dot3(f.su, c[1]);
            const b2 = dot3(f.sv, c[1]);
            return .{ .{ f.uv[0], f.uv[1], 0 }, .{ (b1 * a22 - b2 * a12) / det, (a11 * b2 - a12 * b1) / det, 0 } };
        }
    };
    var h = Hermite{};
    var start: ?[2]f64 = seed;
    const closed: ?usize = if (fs != .spline) null else if (fs.spline.bs.closed_u) 0 else if (fs.spline.bs.closed_v) 1 else null;
    for (0..5) |i| {
        const tt = t[0] + (t[1] - t[0]) * @as(f64, @floatFromInt(i)) / 4;
        const nd = try Node.at(fs, e, tt, if (closed != null) null else start, tol) orelse return .{ .declined = "pcurve_foot" };
        start = .{ nd[0][0], nd[0][1] };
        try h.insert(a, i, tt, nd[0], nd[1]);
    }
    if (closed) |ax| {
        const d = fs.spline.bs.domain();
        const r = if (ax == 0) [2]f64{ d.u0, d.u1 } else [2]f64{ d.v0, d.v1 };
        for ([2][2]usize{ .{ 0, 1 }, .{ 4, 3 } }) |ij| {
            const q = h.p.items[ij[0]][ax];
            if (@min(q - r[0], r[1] - q) > 1e-6 * (r[1] - r[0])) continue;
            const by = h.p.items[ij[1]][ax];
            const side = if (by - r[0] < r[1] - by) r[0] else r[1];
            var uv = [2]f64{ h.p.items[ij[0]][0], h.p.items[ij[0]][1] };
            uv[ax] = side;
            var nd = try Node.at(fs, e, h.t.items[ij[0]], uv, tol) orelse return .{ .declined = "pcurve_foot" };
            nd[0][ax] = side;
            h.p.items[ij[0]] = nd[0];
            h.d.items[ij[0]] = nd[1];
        }
    }
    var i: usize = 0;
    while (i + 1 < h.p.items.len) {
        const t0 = h.t.items[i];
        const dt = h.t.items[i + 1] - t0;
        const ok = for ([3]f64{ 0.25, 0.5, 0.75 }) |s| {
            const uv = h.at(i, s)[0];
            const r = fs.spline.bs.domain();
            const q = fs.spline.place.apply(try fs.spline.bs.eval(std.math.clamp(uv[0], r.u0, r.u1), std.math.clamp(uv[1], r.v0, r.v1)));
            if (dist3(q, (try e.at(t0 + dt * s))[0]) > tol) break false;
        } else true;
        if (ok) {
            i += 1;
            continue;
        }
        if (h.p.items.len >= sab_fit_nodes) return .{ .declined = "pcurve_nodes" };
        const p0 = h.p.items[i];
        const nd = try Node.at(fs, e, t0 + dt / 2, .{ p0[0], p0[1] }, tol) orelse return .{ .declined = "pcurve_foot" };
        try h.insert(a, i + 1, t0 + dt / 2, nd[0], nd[1]);
    }
    return .{ .fit = h };
}

/// The parameter of the point of `c` nearest `p`, with `pk` mapping to export units: the
/// nearest of 16 samples per knot span, then 80 ternary steps over the samples beside it.
/// Null when that point is farther than `tol` from `p`.
fn xtCurveParam(c: bsa.Curve, pk: bsa.Place, p: [3]f64, tol: f64) !?f64 {
    const u = c.basis.u;
    const r = c.domain();
    var best = std.math.inf(f64);
    var lo = r[0];
    var hi = r[0];
    // Spans share their end samples. `before` is the sample below `t`, and `open` is set until
    // the sample above the best one closes the bracket.
    var last = r[0];
    var before = r[0];
    var open = false;
    for (u[0 .. u.len - 1], u[1..]) |k0, k1| {
        if (!(k1 > k0) or k1 <= r[0] or k0 >= r[1]) continue;
        for (0..17) |i| {
            const t = k0 + (k1 - k0) * @as(f64, @floatFromInt(i)) / 16;
            if (t > last) {
                before = last;
                last = t;
            }
            if (open and t > hi) {
                hi = t;
                open = false;
            }
            const d = dist3(pk.apply(try c.eval(t)), p);
            if (d < best) {
                best = d;
                lo = before;
                hi = t;
                open = true;
            }
        }
    }
    for (0..80) |_| {
        const m1 = lo + (hi - lo) / 3;
        const m2 = hi - (hi - lo) / 3;
        if (dist3(pk.apply(try c.eval(m1)), p) < dist3(pk.apply(try c.eval(m2)), p)) hi = m2 else lo = m1;
    }
    const t = (lo + hi) / 2;
    return if (dist3(pk.apply(try c.eval(t)), p) <= tol) t else null;
}

/// The arc of the XT CIRCLE or ELLIPSE `c` from `pa` to `pb`, source points, along the conic when
/// `minus` is unset and against it when set: a rational quadratic B-spline with at most 90° per
/// span, whose parameter at the knots is the angle. `whole` makes it the full conic. An ellipse
/// arc is the circle arc of the major radius with its y axis scaled to the minor radius. The
/// scale keeps the weights, and the angle is the eccentric angle.
fn xtConicArc(a: Allocator, x: *const Xt, c: Xt.Node, pa: [3]f64, pb: [3]f64, whole: bool, minus: bool) !bsa.Curve {
    const r = try x.realField(c, xt_f.conic_major);
    const n = scale3(unit3(try x.vecField(c, xt_f.conic_normal)), if (minus) -1 else 1);
    return conicArc(a, try x.vecField(c, xt_f.conic_centre), n, unit3(try x.vecField(c, xt_f.conic_x_axis)), r, if (c.t == xt_t.ellipse) try x.realField(c, xt_f.conic_minor) else r, pa, pb, whole);
}

/// `xtConicArc` of the conic about `ctr` in the plane of normal `n`, with radius `r` along
/// `xa` and `rb` across it.
fn conicArc(a: Allocator, ctr: [3]f64, n: [3]f64, xa: [3]f64, r: f64, rb: f64, pa: [3]f64, pb: [3]f64, whole: bool) !bsa.Curve {
    const ya = cross3(n, xa);
    if (!(r > 0 and rb > 0)) return error.XtBad;
    const angle = struct {
        pub fn of(q: [3]f64, o: [3]f64, xx: [3]f64, yy: [3]f64, ra: f64, rr: f64) f64 {
            // y scales by ra / rr, which is 1 on a circle.
            return std.math.atan2(dot3(sub3(q, o), yy) * (ra / rr), dot3(sub3(q, o), xx));
        }
    }.of;
    const a0 = angle(pa, ctr, xa, ya, r, rb);
    var a1 = angle(pb, ctr, xa, ya, r, rb);
    if (whole or a1 <= a0) a1 += 2 * std.math.pi;
    const m: usize = @intFromFloat(@max(1, @ceil((a1 - a0) / (std.math.pi / 2.0) - 1e-9)));
    const da = (a1 - a0) / @as(f64, @floatFromInt(m));
    const w = @cos(da / 2);
    const verts = try a.alloc(f64, 4 * (2 * m + 1));
    for (0..2 * m + 1) |i| {
        const ang = a0 + da * @as(f64, @floatFromInt(i)) / 2;
        const wt: f64 = if (i % 2 == 1) w else 1;
        const q = add3(ctr, add3(scale3(xa, r / wt * @cos(ang)), scale3(ya, rb / wt * @sin(ang))));
        verts[4 * i ..][0..4].* = .{ q[0] * wt, q[1] * wt, q[2] * wt, wt };
    }
    const knots = try a.alloc(f64, m + 1);
    const mult = try a.alloc(u32, m + 1);
    for (knots, mult, 0..) |*k, *ml, j| {
        k.* = a0 + da * @as(f64, @floatFromInt(j));
        ml.* = if (j == 0 or j == m) 3 else 2;
    }
    return bsa.Curve.init(a, .{ .degree = 2, .n_vertices = 2 * m + 1, .vertex_dim = 4, .rational = true, .closed = whole, .vertices = verts, .knot_mult = mult, .knots = knots });
}

/// An OFFSET_SURF over a B_SURFACE: S(u, v) + d·unit(Su × Sv) in source coordinates.
const XtOffset = struct {
    bs: bsa.Surface,
    d: f64,

    /// Null for a base of another type, or a base with sense '-'. The vertices of the offset
    /// faces of solid.shell.surface lie at S + d·unit(Su × Sv) with d from field 10.
    pub fn of(a: Allocator, x: *const Xt, sn: Xt.Node) !?XtOffset {
        const bn = x.get(try x.ptrField(sn, 9), xt_b.b_surface) orelse return null;
        if (try x.charField(bn, xt_f.geom_sense) != '+') return null;
        const ns = x.get(try x.ptrField(bn, xt_b.nurbs), xt_b.nurbs_surf) orelse return error.XtBad;
        return .{ .bs = try bsa.Surface.init(a, try xtSurfaceFields(a, x, ns)), .d = try x.realField(sn, 10) };
    }

    pub fn at(o: XtOffset, u: f64, v: f64) ![3]f64 {
        const q = try o.bs.derivs(u, v);
        const n = cross3(q[1], q[2]);
        const l = len3(n);
        if (!(l > 0)) return error.Degenerate;
        return add3(q[0], scale3(n, o.d / l));
    }

    /// A bicubic within a quarter of `sab_fit_tol` of the offset over the base domain, with the
    /// same (u, v), so the SP_CURVEs of the face stay valid. Each cell of an even m × m grid is
    /// the Hermite patch of the point and its central-difference derivatives at the cell
    /// corners, and m doubles up to 64 until every cell is within the tolerance at 9 inner
    /// points. Null when m = 64 fails.
    pub fn fit(o: XtOffset, a: Allocator) !?bsa.SurfaceFields {
        const tol = @as(f64, sab_fit_tol) / 4 / bsa.Place.xt(.{ 0, 0, 0 }).scale;
        const r = o.bs.domain();
        var m: usize = 4;
        while (m <= 64) : (m *= 2) {
            const du = (r.u1 - r.u0) / @as(f64, @floatFromInt(m));
            const dv = (r.v1 - r.v0) / @as(f64, @floatFromInt(m));
            const hu = 1e-4 * du;
            const hv = 1e-4 * dv;
            const nodes = try a.alloc([4][3]f64, (m + 1) * (m + 1));
            for (0..m + 1) |i| for (0..m + 1) |j| {
                const u = r.u0 + du * @as(f64, @floatFromInt(i));
                const v = r.v0 + dv * @as(f64, @floatFromInt(j));
                const ua = @max(r.u0, u - hu);
                const ub = @min(r.u1, u + hu);
                const va = @max(r.v0, v - hv);
                const vb = @min(r.v1, v + hv);
                const aa = try o.at(ua, va);
                const ab = try o.at(ua, vb);
                const ba = try o.at(ub, va);
                const bb = try o.at(ub, vb);
                nodes[i * (m + 1) + j] = .{
                    try o.at(u, v),
                    scale3(sub3(try o.at(ub, v), try o.at(ua, v)), du / (3 * (ub - ua))),
                    scale3(sub3(try o.at(u, vb), try o.at(u, va)), dv / (3 * (vb - va))),
                    scale3(sub3(add3(bb, aa), add3(ab, ba)), du * dv / (9 * (ub - ua) * (vb - va))),
                };
            };
            const n = 3 * m + 1;
            const verts = try a.alloc(f64, 3 * n * n);
            for (0..n) |ci| for (0..n) |cj| {
                const i = (ci + 1) / 3;
                const j = (cj + 1) / 3;
                const su: f64 = @floatFromInt(@as(isize, @intCast(ci)) - @as(isize, @intCast(3 * i)));
                const sv: f64 = @floatFromInt(@as(isize, @intCast(cj)) - @as(isize, @intCast(3 * j)));
                const q = nodes[i * (m + 1) + j];
                verts[3 * (ci * n + cj) ..][0..3].* = add3(add3(q[0], scale3(q[1], su)), add3(scale3(q[2], sv), scale3(q[3], su * sv)));
            };
            const knots = try a.alloc(f64, m + 1);
            const mult = try a.alloc(u32, m + 1);
            for (knots, mult, 0..) |*kn, *ml, i| {
                kn.* = if (i == m) r.u1 else r.u0 + du * @as(f64, @floatFromInt(i));
                ml.* = if (i == 0 or i == m) 4 else 3;
            }
            const vknots = try a.alloc(f64, m + 1);
            for (vknots, 0..) |*kn, j| kn.* = if (j == m) r.v1 else r.v0 + dv * @as(f64, @floatFromInt(j));
            const f = bsa.SurfaceFields{ .u_degree = 3, .v_degree = 3, .n_u = n, .n_v = n, .vertex_dim = 3, .rational = false, .vertices = verts, .u_mult = mult, .v_mult = mult, .u_knots = knots, .v_knots = vknots };
            const fs = try bsa.Surface.init(a, f);
            const ok = check: {
                for (0..m) |i| for (0..m) |j| for ([3]f64{ 0.25, 0.5, 0.75 }) |s| for ([3]f64{ 0.25, 0.5, 0.75 }) |t| {
                    const u = r.u0 + du * (@as(f64, @floatFromInt(i)) + s);
                    const v = r.v0 + dv * (@as(f64, @floatFromInt(j)) + t);
                    if (!(dist3(try fs.eval(u, v), try o.at(u, v)) <= tol)) break :check false;
                };
                break :check true;
            };
            if (ok) return f;
        }
        return null;
    }
};

/// The fitted OFFSET_SURFs of one `readXtShell` call by node, null for a base that
/// `XtOffset.of` refuses or a failed fit. Each edge on an offset face measures its gap on the
/// face's surface, and one fit at m = 64 holds about 1.2 MB of control points.
const XtOffsets = struct {
    fits: std.AutoHashMapUnmanaged(usize, ?bsa.Surface) = .empty,

    pub fn surface(c: *XtOffsets, a: Allocator, x: *const Xt, sn: Xt.Node) !?bsa.Surface {
        const key = @intFromPtr(sn.off.ptr);
        if (c.fits.get(key)) |s| return s;
        const o = try XtOffset.of(a, x, sn);
        const f = if (o) |q| try q.fit(a) else null;
        const s = if (f) |q| try bsa.Surface.init(a, q) else null;
        try c.fits.put(a, key, s);
        return s;
    }
};

/// The surface of XT node `sn` for `fitIntersection`, with `pk` mapping to export units.
fn xtFitSurface(a: Allocator, x: *const Xt, sn: Xt.Node, pk: bsa.Place, offsets: *XtOffsets) !FitSurface {
    if (sn.t == xt_t.plane) return .{ .plane = .{ .p = pk.apply(try x.vecField(sn, xt_f.plane_pvec)), .n = unit3(try x.vecField(sn, xt_f.plane_normal)) } };
    if (sn.t == xt_t.cylinder) return .{ .cylinder = .{
        .p = pk.apply(try x.vecField(sn, xt_f.cylinder_pvec)),
        .axis = unit3(try x.vecField(sn, xt_f.cylinder_axis)),
        .r = try x.realField(sn, xt_f.cylinder_radius) * pk.scale,
    } };
    if (try XtRevolve.of(x, sn)) |rv| return .{ .revolve = rv.placed(pk) };
    if (sn.t == xt_t.offset_surf) return .{ .spline = .{ .bs = try offsets.surface(a, x, sn) orelse return error.XtBad, .place = pk } };
    const ns = x.get(try x.ptrField(sn, xt_b.nurbs), xt_b.nurbs_surf) orelse return error.XtBad;
    return .{ .spline = .{ .bs = try bsa.Surface.init(a, try xtSurfaceFields(a, x, ns)), .place = pk } };
}

/// An XT surface over its own (u, v) in source coordinates, for the SP_CURVE of an edge with
/// no curve. A PLANE is p + u·x + v·(n × x). A CYLINDER is p + r·(cos u·x + sin u·y) + v·axis
/// with y = axis × x. A CONE, SPHERE or TORUS is `XtRevolve.at`, with u the angle about the
/// axis and v the profile parameter.
const XtSurf = union(enum) {
    plane: struct { p: [3]f64, x: [3]f64, y: [3]f64 },
    cylinder: struct { p: [3]f64, axis: [3]f64, x: [3]f64, y: [3]f64, r: f64 },
    revolve: XtRevolve,
    spline: bsa.Surface,
    offset: XtOffset,

    pub fn at(s: XtSurf, u: f64, v: f64) ![3]f64 {
        return switch (s) {
            .plane => |pl| add3(pl.p, add3(scale3(pl.x, u), scale3(pl.y, v))),
            .cylinder => |cy| add3(cy.p, add3(scale3(add3(scale3(cy.x, @cos(u)), scale3(cy.y, @sin(u))), cy.r), scale3(cy.axis, v))),
            .revolve => |rv| rv.at(u, v),
            // An SP_CURVE may stray past the domain by rounding. The gap check measures the clamped point.
            .spline => |bs| blk: {
                const r = bs.domain();
                break :blk bs.eval(std.math.clamp(u, r.u0, r.u1), std.math.clamp(v, r.v0, r.v1));
            },
            .offset => |o| blk: {
                const r = o.bs.domain();
                break :blk o.at(std.math.clamp(u, r.u0, r.u1), std.math.clamp(v, r.v0, r.v1));
            },
        };
    }
};

/// The `XtSurf` of XT node `sn`, or null for a surface of another type.
fn xtSurf(a: Allocator, x: *const Xt, sn: Xt.Node) !?XtSurf {
    switch (sn.t) {
        xt_t.plane => {
            const n = unit3(try x.vecField(sn, xt_f.plane_normal));
            const xa = unit3(try x.vecField(sn, xt_f.plane_x_axis));
            return .{ .plane = .{ .p = try x.vecField(sn, xt_f.plane_pvec), .x = xa, .y = cross3(n, xa) } };
        },
        xt_t.cylinder => {
            const ax = unit3(try x.vecField(sn, xt_f.cylinder_axis));
            const xa = unit3(try x.vecField(sn, xt_f.cylinder_x_axis));
            return .{ .cylinder = .{ .p = try x.vecField(sn, xt_f.cylinder_pvec), .axis = ax, .x = xa, .y = cross3(ax, xa), .r = try x.realField(sn, xt_f.cylinder_radius) } };
        },
        xt_b.b_surface => {
            const ns = x.get(try x.ptrField(sn, xt_b.nurbs), xt_b.nurbs_surf) orelse return error.XtBad;
            return .{ .spline = try bsa.Surface.init(a, try xtSurfaceFields(a, x, ns)) };
        },
        xt_t.offset_surf => return .{ .offset = try XtOffset.of(a, x, sn) orelse return null },
        else => return if (try XtRevolve.of(x, sn)) |rv| .{ .revolve = rv } else null,
    }
}

/// The point S(pc(t)) of an SP_CURVE in export units over the edge parameter `s`:
/// t = t0 + sign·s/k. `k` makes the edge parameter range about the curve's length.
const SpEdge = struct {
    s: XtSurf,
    pc: bsa.Curve,
    place: bsa.Place,
    t0: f64,
    sign: f64,
    k: f64,
    /// Set when the SP_CURVE is closed: a parameter past either end of its domain is taken
    /// round the curve. See `closedPeriod`.
    closed: bool = false,

    /// `t` within the domain of a closed SP_CURVE, else `t`.
    pub fn wrap(e: SpEdge, t: f64) f64 {
        if (!e.closed) return t;
        const r = e.pc.domain();
        const p = r[1] - r[0];
        if (!(p > 0) or (t >= r[0] and t <= r[1])) return t;
        return r[0] + @mod(t - r[0], p);
    }

    pub fn point(e: SpEdge, t: f64) ![3]f64 {
        const q = try e.pc.eval(e.wrap(t));
        return e.place.apply(try e.s.at(q[0], q[1]));
    }

    /// Whether the SP_CURVE closes on its surface: the ends of its domain map to points within
    /// `tol`. plugin.combined.01, .02 and spatial.sweep.pitch hold SP_CURVEs that run once round a
    /// periodic surface, u from pi to 3 pi at one v, and EDGEs whose trim runs over the end of
    /// the domain, as 0.925 to 1.075 of a domain 0 to 1.
    pub fn closesOn(e: SpEdge, tol: f64) bool {
        const r = e.pc.domain();
        const a = e.point(r[0]) catch return false;
        const b = e.point(r[1]) catch return false;
        return dist3(a, b) <= tol;
    }

    /// The point and its derivative by `s`, the derivative from a central difference.
    pub fn at(e: SpEdge, s: f64) ![2][3]f64 {
        const r = e.pc.domain();
        const t = if (e.closed) e.t0 + e.sign * s / e.k else std.math.clamp(e.t0 + e.sign * s / e.k, r[0], r[1]);
        const hs = 1e-6 * (r[1] - r[0]);
        const lo = if (e.closed) t - hs else @max(r[0], t - hs);
        const hi = if (e.closed) t + hs else @min(r[1], t + hs);
        const d = scale3(sub3(try e.point(hi), try e.point(lo)), e.sign / (e.k * (hi - lo)));
        return .{ try e.point(t), d };
    }
};

/// A cubic within `tol` of `src.at` over [0, len]. The nodes start at 5 even parameters.
/// Every segment is checked at a quarter, half and three quarters, and a failed segment gets
/// a node at its middle.
fn fitHermite(a: Allocator, src: anytype, len: f64, tol: f64) !FitRead {
    var h = Hermite{};
    for (0..5) |i| {
        const t = len * @as(f64, @floatFromInt(i)) / 4;
        const q = try src.at(t);
        try h.insert(a, i, t, q[0], q[1]);
    }
    var i: usize = 0;
    while (i + 1 < h.p.items.len) {
        const t0 = h.t.items[i];
        const dt = h.t.items[i + 1] - t0;
        const ok = for ([3]f64{ 0.25, 0.5, 0.75 }) |s| {
            if (dist3(h.at(i, s)[0], (try src.at(t0 + dt * s))[0]) > tol) break false;
        } else true;
        if (ok) {
            i += 1;
            continue;
        }
        if (h.p.items.len >= sab_fit_nodes) return .{ .declined = "fit_nodes" };
        const q = try src.at(t0 + dt / 2);
        try h.insert(a, i + 1, t0 + dt / 2, q[0], q[1]);
    }
    return .{ .fit = h };
}

/// The part of the XT CYLINDER `sn` between angles `a0` < `a1` about its x axis and heights
/// `h0` < `h1` along its axis, in source coordinates. It is rational quadratic in u with at
/// most 90° per span, whose parameter at the knots is the angle, and linear in v = height.
/// It is closed in u when it spans one turn. A span over one turn overlaps itself.
fn xtCylinderPatch(a: Allocator, x: *const Xt, sn: Xt.Node, a0: f64, a1: f64, h0: f64, h1: f64) !bsa.Surface {
    const p = try x.vecField(sn, xt_f.cylinder_pvec);
    const ax = unit3(try x.vecField(sn, xt_f.cylinder_axis));
    const xa = unit3(try x.vecField(sn, xt_f.cylinder_x_axis));
    const ya = cross3(ax, xa);
    const r = try x.realField(sn, xt_f.cylinder_radius);
    const m: usize = @intFromFloat(@max(1, @ceil((a1 - a0) / (std.math.pi / 2.0) - 1e-9)));
    const da = (a1 - a0) / @as(f64, @floatFromInt(m));
    const w = @cos(da / 2);
    const verts = try a.alloc(f64, 8 * (2 * m + 1));
    for (0..2 * m + 1) |i| {
        const ang = a0 + da * @as(f64, @floatFromInt(i)) / 2;
        const wt: f64 = if (i % 2 == 1) w else 1;
        for ([2]f64{ h0, h1 }, 0..) |hh, j| {
            const q = add3(add3(p, scale3(ax, hh)), add3(scale3(xa, r / wt * @cos(ang)), scale3(ya, r / wt * @sin(ang))));
            verts[8 * i + 4 * j ..][0..4].* = .{ q[0] * wt, q[1] * wt, q[2] * wt, wt };
        }
    }
    const knots = try a.alloc(f64, m + 1);
    const mult = try a.alloc(u32, m + 1);
    for (knots, mult, 0..) |*k, *ml, j| {
        k.* = a0 + da * @as(f64, @floatFromInt(j));
        ml.* = if (j == 0 or j == m) 3 else 2;
    }
    return bsa.Surface.init(a, .{ .u_degree = 2, .v_degree = 1, .n_u = 2 * m + 1, .n_v = 2, .vertex_dim = 4, .rational = true, .u_closed = @abs(a1 - a0 - 2 * std.math.pi) <= 1e-9, .vertices = verts, .u_mult = mult, .v_mult = &.{ 2, 2 }, .u_knots = knots, .v_knots = &.{ h0, h1 } });
}

/// `XtRevolve.offPoles`: the distance from a sphere pole, in radii, within which an edge
/// passes over it.
const pole_near = 1e-3;

/// The distance from `p` to the segment from `a` to `b`.
fn segDist3(p: [3]f64, a: [3]f64, b: [3]f64) f64 {
    const ab = sub3(b, a);
    const l = dot3(ab, ab);
    const f = if (l > 0) std.math.clamp(dot3(sub3(p, a), ab) / l, 0, 1) else 0;
    return dist3(p, add3(a, scale3(ab, f)));
}

/// An XT CONE, SPHERE or TORUS. Each turns a profile in the half-plane of `axis` and `x` about
/// `axis` through `p`. A point of the profile is its distance `rho` from the axis and its height
/// `z` along the axis. A CONE's profile is the line rho = r + slope·z, with slope the tangent of
/// its half angle. A SPHERE's profile is the circle of radius `r` about `p`, and a TORUS's the
/// circle of radius `b` about rho = r, z = 0. The profile parameter `s` is z on a CONE, and the
/// angle of the point about the profile circle's centre on a SPHERE or TORUS.
const XtRevolve = struct {
    kind: enum { cone, sphere, torus },
    p: [3]f64,
    axis: [3]f64,
    x: [3]f64,
    y: [3]f64,
    r: f64,
    b: f64 = 0,
    slope: f64 = 0,

    pub fn of(x: *const Xt, sn: Xt.Node) !?XtRevolve {
        if (sn.t == xt_t.spun_surf) return spunTorus(x, sn);
        const c = try x.vecField(sn, 7);
        switch (sn.t) {
            xt_t.cone => {
                const ax = unit3(try x.vecField(sn, 8));
                const xa = unit3(try x.vecField(sn, xt_f.cone_x_axis));
                const cs = try x.realField(sn, xt_f.cone_cos_half_angle);
                if (!(cs > 0)) return error.XtBad;
                return .{ .kind = .cone, .p = c, .axis = ax, .x = xa, .y = cross3(ax, xa), .r = try x.realField(sn, xt_f.cone_radius), .slope = try x.realField(sn, xt_f.cone_sin_half_angle) / cs };
            },
            xt_t.sphere => {
                const ax = unit3(try x.vecField(sn, xt_f.sphere_axis));
                const xa = unit3(try x.vecField(sn, xt_f.sphere_x_axis));
                return .{ .kind = .sphere, .p = c, .axis = ax, .x = xa, .y = cross3(ax, xa), .r = try x.realField(sn, xt_f.sphere_radius) };
            },
            xt_t.torus => {
                const ax = unit3(try x.vecField(sn, 8));
                const xa = unit3(try x.vecField(sn, xt_f.torus_x_axis));
                return .{ .kind = .torus, .p = c, .axis = ax, .x = xa, .y = cross3(ax, xa), .r = try x.realField(sn, xt_f.torus_major_radius), .b = try x.realField(sn, xt_f.torus_minor_radius) };
            },
            else => return null,
        }
    }

    /// A SPUN_SURF whose profile is a CIRCLE, or an ELLIPSE with equal radii, in a plane through the spin axis, as the TORUS it
    /// is: the centre is the circle centre's foot on the axis, the major radius the circle
    /// centre's distance from the axis, the minor radius the circle's. Its profile parameter is
    /// the torus's, so a point maps to the same place on both. Null for another profile, or a
    /// circle off the axis plane or centred on the axis.
    fn spunTorus(x: *const Xt, sn: Xt.Node) !?XtRevolve {
        const pc = x.nodes.get(try x.ptrField(sn, 7)) orelse return null;
        if (pc.t != xt_t.circle and pc.t != xt_t.ellipse) return null;
        const base = try x.vecField(sn, 8);
        const ax = unit3(try x.vecField(sn, 9));
        const ctr = try x.vecField(pc, xt_f.conic_centre);
        const n = unit3(try x.vecField(pc, xt_f.conic_normal));
        const b = try x.realField(pc, xt_f.conic_major);
        if (!(b > 0)) return error.XtBad;
        // An ELLIPSE with equal radii is a circle: solid.sweep.circle stores its profile so.
        if (pc.t == xt_t.ellipse and @abs(try x.realField(pc, xt_f.conic_minor) - b) > 1e-9 * b) return null;
        const h = dot3(sub3(ctr, base), ax);
        const p = add3(base, scale3(ax, h));
        const d = sub3(ctr, p);
        const r = @sqrt(dot3(d, d));
        // The plane of the circle holds the axis: its normal is across the axis, and the axis
        // point lies in it, within 1e-9 of the circle radius.
        if (@abs(dot3(n, ax)) > 1e-9 or @abs(dot3(sub3(base, ctr), n)) > 1e-9 * b or !(r > 1e-9 * b)) return null;
        const xa = scale3(d, 1 / r);
        return .{ .kind = .torus, .p = p, .axis = ax, .x = xa, .y = cross3(ax, xa), .r = r, .b = b };
    }

    /// A SPHERE `rv` turned so that no edge of `loops` passes over a pole, else `rv`. Its patch
    /// is singular at the poles, and a pcurve cannot run across one. A sphere's axis is free.
    /// Each edge is 64 chords between 65 samples, in source units after `pk`. It turns when a
    /// chord passes within `pole_near` times the radius of a pole of `rv`, which covers the chord
    /// sag of an edge on the sphere. The axis then becomes `rv.x` or `rv.y`, whichever keeps the
    /// chords farther from its poles, if that clears `pole_near`; else it stays.
    pub fn offPoles(rv: XtRevolve, pk: bsa.Place, loops: []const SabBody.Loop, coedges: []const SabBody.Coedge, edges: []const SabBody.Bedge, evals: []const EdgeEval) !XtRevolve {
        if (rv.kind != .sphere) return rv;
        const turned = [3]XtRevolve{
            rv,
            .{ .kind = .sphere, .p = rv.p, .axis = rv.x, .x = rv.y, .y = rv.axis, .r = rv.r },
            .{ .kind = .sphere, .p = rv.p, .axis = rv.y, .x = rv.axis, .y = rv.x, .r = rv.r },
        };
        var near = [3]f64{ std.math.inf(f64), std.math.inf(f64), std.math.inf(f64) };
        for (loops) |lp| for (coedges[lp.first..lp.end]) |c| {
            const e = edges[c.edge];
            var prev: ?[3]f64 = null;
            for (0..65) |i| {
                const q = (try evals[c.edge].at(e.t[0] + (e.t[1] - e.t[0]) * @as(f64, @floatFromInt(i)) / 64))[0];
                const d = sub3(scale3(add3(q, pk.offset), 1 / pk.scale), rv.p);
                if (prev) |d0| for (turned, &near) |t, *n| for ([2]f64{ t.r, -t.r }) |z| {
                    n.* = @min(n.*, segDist3(scale3(t.axis, z), d0, d));
                };
                prev = d;
            }
        };
        if (!(near[0] <= pole_near * rv.r)) return rv;
        const k: usize = if (near[1] >= near[2]) 1 else 2;
        return if (near[k] > pole_near * rv.r) turned[k] else rv;
    }

    /// A SPHERE `rv` turned about its centre so its axis is the normal of the one CIRCLE ring of
    /// `face`, else `rv`. A sphere's axis is free, and `xtRingRevolve` takes only a ring about the
    /// axis. Two overlapping spheres of a union meet in a circle about the line through their
    /// centres, not about their own axes.
    pub fn onRing(rv: XtRevolve, x: *const Xt, face: Xt.Node) !XtRevolve {
        if (rv.kind != .sphere) return rv;
        const lp = x.get(try x.ptrField(face, xt_f.face_loop), xt_t.loop) orelse return rv;
        if (try x.ptrField(lp, xt_f.loop_next) != 0) return rv;
        const f0 = try x.ptrField(lp, xt_f.loop_fin);
        const fin = x.get(f0, xt_t.fin) orelse return rv;
        if (try x.ptrField(fin, xt_f.fin_vertex) != 0 or try x.ptrField(fin, xt_f.fin_forward) != f0) return rv;
        const e = x.get(try x.ptrField(fin, xt_f.fin_edge), xt_t.edge) orelse return rv;
        const c = x.get(try x.ptrField(e, xt_f.edge_curve), xt_t.circle) orelse return rv;
        const n = unit3(try x.vecField(c, xt_f.conic_normal));
        if (@abs(dot3(n, rv.axis)) > 1 - 1e-9) return rv;
        const xa = unit3(try x.vecField(c, xt_f.conic_x_axis));
        return .{ .kind = .sphere, .p = rv.p, .axis = n, .x = xa, .y = cross3(n, xa), .r = rv.r };
    }

    /// `rv` with `pk` applied: in export units.
    pub fn placed(rv: XtRevolve, pk: bsa.Place) XtRevolve {
        var q = rv;
        q.p = pk.apply(rv.p);
        q.r = rv.r * pk.scale;
        q.b = rv.b * pk.scale;
        return q;
    }

    /// The profile parameter of the point at `rho`, `z`.
    pub fn param(rv: XtRevolve, rho: f64, z: f64) f64 {
        return switch (rv.kind) {
            .cone => z,
            .sphere => std.math.atan2(z, rho),
            .torus => std.math.atan2(z, rho - rv.r),
        };
    }

    /// The point at angle `u` about `axis` from `x` and profile parameter `s`.
    pub fn at(rv: XtRevolve, u: f64, s: f64) [3]f64 {
        const rz: [2]f64 = switch (rv.kind) {
            .cone => .{ rv.r + rv.slope * s, s },
            .sphere => .{ rv.r * @cos(s), rv.r * @sin(s) },
            .torus => .{ rv.r + rv.b * @cos(s), rv.b * @sin(s) },
        };
        return add3(rv.p, add3(scale3(add3(scale3(rv.x, @cos(u)), scale3(rv.y, @sin(u))), rz[0]), scale3(rv.axis, rz[1])));
    }

    /// The distance of the point at `rho`, `z` from the profile.
    pub fn off(rv: XtRevolve, rho: f64, z: f64) f64 {
        return switch (rv.kind) {
            .cone => @abs(rho - rv.r - rv.slope * z) / @sqrt(1 + rv.slope * rv.slope),
            .sphere => @abs(@sqrt(rho * rho + z * z) - rv.r),
            .torus => @abs(@sqrt((rho - rv.r) * (rho - rv.r) + z * z) - rv.b),
        };
    }

    /// The part between angles `a0` < `a1` about `x` and profile parameters `s0` < `s1`. It is
    /// rational quadratic in u with at most 90° per span, whose parameter at the knots is the
    /// angle. In v it is linear on a CONE, and rational quadratic in the same way on a SPHERE
    /// or TORUS, with v = s. Its normal points away from the axis on a CONE, from `p` on a
    /// SPHERE and from the profile circle's centre on a TORUS.
    pub fn patch(rv: XtRevolve, a: Allocator, a0: f64, a1: f64, s0: f64, s1: f64) !bsa.Surface {
        const Prof = struct { rho: f64, z: f64, w: f64 };
        var prof: std.ArrayList(Prof) = .empty;
        var v_knots: std.ArrayList(f64) = .empty;
        var v_mult: std.ArrayList(u32) = .empty;
        var v_degree: u32 = 1;
        if (rv.kind == .cone) {
            for ([2]f64{ s0, s1 }) |z| try prof.append(a, .{ .rho = rv.r + rv.slope * z, .z = z, .w = 1 });
            try v_knots.appendSlice(a, &.{ s0, s1 });
            try v_mult.appendSlice(a, &.{ 2, 2 });
        } else {
            const cr: f64 = if (rv.kind == .torus) rv.r else 0;
            const rad = if (rv.kind == .torus) rv.b else rv.r;
            const n: usize = @intFromFloat(@max(1, @ceil((s1 - s0) / (std.math.pi / 2.0) - 1e-9)));
            const ds = (s1 - s0) / @as(f64, @floatFromInt(n));
            for (0..2 * n + 1) |i| {
                const ang = s0 + ds * @as(f64, @floatFromInt(i)) / 2;
                const wt: f64 = if (i % 2 == 1) @cos(ds / 2) else 1;
                try prof.append(a, .{ .rho = cr + rad / wt * @cos(ang), .z = rad / wt * @sin(ang), .w = wt });
            }
            for (0..n + 1) |j| {
                try v_knots.append(a, s0 + ds * @as(f64, @floatFromInt(j)));
                try v_mult.append(a, if (j == 0 or j == n) 3 else 2);
            }
            v_degree = 2;
        }
        const m: usize = @intFromFloat(@max(1, @ceil((a1 - a0) / (std.math.pi / 2.0) - 1e-9)));
        const da = (a1 - a0) / @as(f64, @floatFromInt(m));
        const nv = prof.items.len;
        const verts = try a.alloc(f64, 4 * (2 * m + 1) * nv);
        for (0..2 * m + 1) |i| {
            const ang = a0 + da * @as(f64, @floatFromInt(i)) / 2;
            const wu: f64 = if (i % 2 == 1) @cos(da / 2) else 1;
            const dir = add3(scale3(rv.x, @cos(ang) / wu), scale3(rv.y, @sin(ang) / wu));
            for (prof.items, 0..) |q, j| {
                const pt = add3(add3(rv.p, scale3(rv.axis, q.z)), scale3(dir, q.rho));
                const wt = wu * q.w;
                verts[4 * (i * nv + j) ..][0..4].* = .{ pt[0] * wt, pt[1] * wt, pt[2] * wt, wt };
            }
        }
        const knots = try a.alloc(f64, m + 1);
        const mult = try a.alloc(u32, m + 1);
        for (knots, mult, 0..) |*k, *ml, j| {
            k.* = a0 + da * @as(f64, @floatFromInt(j));
            ml.* = if (j == 0 or j == m) 3 else 2;
        }
        return bsa.Surface.init(a, .{ .u_degree = 2, .v_degree = v_degree, .n_u = 2 * m + 1, .n_v = @intCast(nv), .vertex_dim = 4, .rational = true, .u_closed = a1 - a0 >= 2 * std.math.pi - 1e-9, .v_closed = rv.kind != .cone and s1 - s0 >= 2 * std.math.pi - 1e-9 and !(rv.kind == .torus and @abs(rv.r + rv.b * @cos(s0)) <= 1e-9 * rv.b), .vertices = verts, .u_mult = mult, .v_mult = v_mult.items, .u_knots = knots, .v_knots = v_knots.items });
    }
};

/// For a whole TORUS face whose ring loops are cross-sections of the tube from `xtRingTube`:
/// the angle about the axis of the ring the face lies after, the angle of the other ring above
/// it, and the profile parameter where both rings start. The face lies to the left of its
/// coedges about its normal, which points out of the tube unless `reversed`. Null when a ring
/// runs about the axis. An inner null when both rings have the face on one side or start at
/// different profile parameters.
fn xtTubeRange(rv: XtRevolve, pk: bsa.Place, st: f64, loops: []const SabBody.Loop, coedges: []const SabBody.Coedge, edges: []const SabBody.Bedge, evals: []const EdgeEval, reversed: bool) !??[3]f64 {
    var ang: [2]f64 = undefined;
    var prm: [2]f64 = undefined;
    var low: [2]bool = undefined;
    for (loops, 0..) |lp, i| {
        const c = coedges[lp.first];
        const e = edges[c.edge];
        const d = sub3(scale3(add3((try evals[c.edge].at(e.t[0]))[0], pk.offset), 1 / pk.scale), rv.p);
        const d1 = sub3(scale3(add3((try evals[c.edge].at(e.t[0] + (e.t[1] - e.t[0]) / 4))[0], pk.offset), 1 / pk.scale), rv.p);
        ang[i] = std.math.atan2(dot3(d, rv.y), dot3(d, rv.x));
        const da = std.math.atan2(dot3(d1, rv.y), dot3(d1, rv.x)) - ang[i];
        if (@abs(std.math.atan2(@sin(da), @cos(da))) > std.math.pi / 4.0) return null;
        const z = dot3(d, rv.axis);
        prm[i] = rv.param(len3(sub3(d, scale3(rv.axis, z))), z);
        const rad = add3(scale3(rv.x, @cos(ang[i])), scale3(rv.y, @sin(ang[i])));
        const out = sub3(d, scale3(rad, rv.r));
        // The quarter chord differs from the tangent at `d` only along `out`.
        const along = scale3(sub3(d1, d), if (c.reversed) -1 else 1);
        const left = cross3(if (reversed) scale3(out, -1) else out, along);
        low[i] = dot3(left, cross3(rv.axis, rad)) > 0;
    }
    if (low[0] == low[1]) return @as(?[3]f64, null);
    const dp = prm[1] - prm[0];
    if (@abs(std.math.atan2(@sin(dp), @cos(dp))) * rv.b > st) return @as(?[3]f64, null);
    const lo: usize = if (low[0]) 0 else 1;
    var a1 = ang[1 - lo];
    if (a1 <= ang[lo]) a1 += 2 * std.math.pi;
    return @as(?[3]f64, .{ ang[lo], a1, prm[lo] });
}

/// The angle range of the sorted angles `ang`: from the end to the start of the widest gap
/// between them, and that gap.
fn xtAngleRange(ang: []const f64) struct { a0: f64, a1: f64, gap: f64 } {
    var gap = ang[0] + 2 * std.math.pi - ang[ang.len - 1];
    var a0 = ang[0];
    var a1 = ang[ang.len - 1];
    for (ang[0 .. ang.len - 1], ang[1..]) |lo, hi| if (hi - lo > gap) {
        gap = hi - lo;
        a0 = hi;
        a1 = lo + 2 * std.math.pi;
    };
    return .{ .a0 = a0, .a1 = a1, .gap = gap };
}

/// `xtCylinderFace` for the CONE, SPHERE or TORUS `rv`. Every sample must lie within `tol`
/// of the surface, or the face declines as `<kind>_edges`. A sample on the axis has no angle.
/// The angle gap and, on a TORUS, the profile gap must be 22.5° or more, or the face declines
/// as `<kind>_whole`. A CONE part must stay on one side of the apex, or it declines as
/// `cone_apex`.
///
/// A `whole` face has two ring loops from `xtRingRevolve` and spans every angle from the start
/// of its first ring edge. Its profile runs from the ring whose coedge runs counterclockwise
/// about the axis, on a face of plus sense, to the other ring. A `whole` cap has one ring loop,
/// and its profile ends at the XT point `pole` on the axis. A TORUS cap must stay on its side
/// of the axis, or it declines as `torus_pole`.
/// A SPHERE face that is not `whole`, with a gap under 22.5° and a `pole`, spans every angle
/// from the start of its first coedge. Its profile runs from the pole to the farthest sample.
/// A CONE face that is not `whole`, with a gap under 22.5° and the coedge `ring` of
/// an `xtRingRevolve` ring alone in one of its two loops, spans every angle from the start of
/// that ring, where a vertex of the other loop lies. Its profile spans the samples.
/// The pole of a whole SPHERE face of one ring loop and no pole loop: the end of the axis on the
/// side of the ring that the face lies on, as `xtRevolveFace` reads that side.
fn xtSpherePole(rv: XtRevolve, pk: bsa.Place, lp: SabBody.Loop, coedges: []const SabBody.Coedge, edges: []const SabBody.Bedge, evals: []const EdgeEval, reversed: bool) ![3]f64 {
    const c = coedges[lp.first];
    const e = edges[c.edge];
    const d = sub3(scale3(add3((try evals[c.edge].at(e.t[0]))[0], pk.offset), 1 / pk.scale), rv.p);
    const d1 = sub3(scale3(add3((try evals[c.edge].at(e.t[0] + (e.t[1] - e.t[0]) / 4))[0], pk.offset), 1 / pk.scale), rv.p);
    const low = ((dot3(cross3(d, d1), rv.axis) > 0) != c.reversed) != reversed;
    return add3(rv.p, scale3(rv.axis, if (low) rv.r else -rv.r));
}

/// The pole of a SPHERE face whose loop `lp` runs once about the axis: the end of the axis
/// that the face holds, from 65 samples per coedge. Null when the loop turns about the axis
/// any other number of times or passes within `st` of it.
fn xtSphereLoopPole(rv: XtRevolve, pk: bsa.Place, st: f64, lp: SabBody.Loop, coedges: []const SabBody.Coedge, edges: []const SabBody.Bedge, evals: []const EdgeEval, reversed: bool) !?[3]f64 {
    var turn: f64 = 0;
    var last: ?f64 = null;
    for (coedges[lp.first..lp.end]) |c| {
        const e = edges[c.edge];
        for (0..65) |i| {
            const s = @as(f64, @floatFromInt(if (c.reversed) 64 - i else i)) / 64;
            const d = sub3(scale3(add3((try evals[c.edge].at(e.t[0] + (e.t[1] - e.t[0]) * s))[0], pk.offset), 1 / pk.scale), rv.p);
            const z = dot3(d, rv.axis);
            if (len3(sub3(d, scale3(rv.axis, z))) < st) return null;
            const ang = std.math.atan2(dot3(d, rv.y), dot3(d, rv.x));
            if (last) |l| turn += std.math.atan2(@sin(ang - l), @cos(ang - l));
            last = ang;
        }
    }
    if (@abs(@abs(turn) - 2 * std.math.pi) > 1e-6) return null;
    const low = (turn > 0) != reversed;
    return add3(rv.p, scale3(rv.axis, if (low) rv.r else -rv.r));
}

/// The least and greatest profile parameter on the edges of `loops`. Each extreme of 65 samples
/// per edge is refined by 40 ternary steps between the samples beside it. The sampled extreme
/// of an arc can fall short of the arc's extreme by more than the fit tolerance.
fn xtLoopParamRange(rv: XtRevolve, pk: bsa.Place, loops: []const SabBody.Loop, coedges: []const SabBody.Coedge, edges: []const SabBody.Bedge, evals: []const EdgeEval) ![2]f64 {
    const P = struct {
        pub fn at(r: XtRevolve, k: bsa.Place, ev: EdgeEval, t: f64) !f64 {
            const d = sub3(scale3(add3((try ev.at(t))[0], k.offset), 1 / k.scale), r.p);
            const z = dot3(d, r.axis);
            return r.param(len3(sub3(d, scale3(r.axis, z))), z);
        }
    };
    var range = [2]f64{ std.math.inf(f64), -std.math.inf(f64) };
    for (loops) |lp| for (coedges[lp.first..lp.end]) |c| {
        const e = edges[c.edge];
        const step = (e.t[1] - e.t[0]) / 64;
        for ([2]f64{ -1, 1 }, 0..) |sign, side| {
            var best: usize = 0;
            var bv = -std.math.inf(f64);
            for (0..65) |i| {
                const v = sign * try P.at(rv, pk, evals[c.edge], e.t[0] + step * @as(f64, @floatFromInt(i)));
                if (v > bv) {
                    bv = v;
                    best = i;
                }
            }
            var lo = e.t[0] + step * @as(f64, @floatFromInt(best -| 1));
            var hi = e.t[0] + step * @as(f64, @floatFromInt(@min(best + 1, 64)));
            for (0..40) |_| {
                const m1 = lo + (hi - lo) / 3;
                const m2 = hi - (hi - lo) / 3;
                if (sign * try P.at(rv, pk, evals[c.edge], m1) < sign * try P.at(rv, pk, evals[c.edge], m2)) lo = m1 else hi = m2;
            }
            const v = @max(bv, sign * try P.at(rv, pk, evals[c.edge], (lo + hi) / 2));
            range[side] = if (side == 0) @min(range[0], -v) else @max(range[1], v);
        }
    };
    return range;
}

/// The seam angle about the axis of a SPHERE cap whose loop `lp` runs once about the axis. It
/// is the angle of the first loop vertex whose angle the loop crosses once. A plane-cut arc
/// next to a vertex can turn back across the angle of that vertex, and a seam at that angle
/// crosses the arc. Null when every vertex has such an arc.
fn xtCapSeamAngle(a: Allocator, rv: XtRevolve, pk: bsa.Place, lp: SabBody.Loop, coedges: []const SabBody.Coedge, edges: []const SabBody.Bedge, evals: []const EdgeEval) !?f64 {
    const per = 64;
    const angs = try a.alloc(f64, (lp.end - lp.first) * per);
    for (coedges[lp.first..lp.end], 0..) |c, k| {
        const e = edges[c.edge];
        for (0..per) |i| {
            const s = @as(f64, @floatFromInt(i)) / per;
            const q = (try evals[c.edge].at(e.t[0] + (e.t[1] - e.t[0]) * (if (c.reversed) 1 - s else s)))[0];
            const d = sub3(scale3(add3(q, pk.offset), 1 / pk.scale), rv.p);
            angs[k * per + i] = std.math.atan2(dot3(d, rv.y), dot3(d, rv.x));
        }
    }
    const n = angs.len;
    for (0..lp.end - lp.first) |k| {
        const av = angs[k * per];
        var prev: ?f64 = null;
        var first: f64 = 0;
        const once = for (1..n) |j| {
            const w = angs[(k * per + j) % n] - av;
            const diff = std.math.atan2(@sin(w), @cos(w));
            if (prev) |pv| {
                if (@abs(pv) + @abs(diff) < std.math.pi and (pv < 0) != (diff < 0)) break false;
            } else first = diff;
            prev = diff;
        } else (first < 0) != (prev.? < 0);
        if (once) return av;
    }
    return null;
}

/// The patch of the CONE, SPHERE or TORUS `rv` that the edges of `loops` bound, or the reason
/// it declines. Each point of an edge must lie on the surface within `tol`, plus, near an end
/// that lies off the surface by more than `tol` and at most the edge's `end_gaps`, that end's
/// distance, fading to nothing at the other end.
fn xtRevolveFace(a: Allocator, rv: XtRevolve, pk: bsa.Place, tol: f64, loops: []const SabBody.Loop, coedges: []const SabBody.Coedge, edges: []const SabBody.Bedge, evals: []const EdgeEval, end_gaps: []const f64, whole: ?bool, pole: ?[3]f64, ring: ?SabBody.Coedge) !union(enum) { surface: bsa.Surface, declined: []const u8 } {
    const st = tol / pk.scale;
    if (whole) |reversed| {
        if (rv.kind == .torus and loops.len == 2) if (try xtTubeRange(rv, pk, st, loops, coedges, edges, evals, reversed)) |tr| {
            const t = tr orelse return .{ .declined = "ring_sense" };
            return .{ .surface = try rv.patch(a, t[0], t[1], t[2], t[2] + 2 * std.math.pi) };
        };
        var s0: ?f64 = null;
        var s1: ?f64 = null;
        for (loops) |lp| {
            const c = coedges[lp.first];
            const d = sub3(scale3(add3((try evals[c.edge].at(edges[c.edge].t[0]))[0], pk.offset), 1 / pk.scale), rv.p);
            const z = dot3(d, rv.axis);
            const sv = rv.param(len3(sub3(d, scale3(rv.axis, z))), z);
            const e = edges[c.edge];
            const d1 = sub3(scale3(add3((try evals[c.edge].at(e.t[0] + (e.t[1] - e.t[0]) / 4))[0], pk.offset), 1 / pk.scale), rv.p);
            const ccw = dot3(cross3(d, d1), rv.axis) > 0;
            if ((ccw != c.reversed) != reversed) s0 = sv else s1 = sv;
        }
        if (pole) |pp| if (loops.len == 1) {
            const d = sub3(pp, rv.p);
            const z = dot3(d, rv.axis);
            const sv = rv.param(len3(sub3(d, scale3(rv.axis, z))), z);
            if (s0 == null) s0 = sv else s1 = sv;
        };
        var hi = s1 orelse return .{ .declined = "ring_sense" };
        const lo = s0 orelse return .{ .declined = "ring_sense" };
        if (rv.kind == .torus and hi <= lo) hi += 2 * std.math.pi;
        if (!(hi > lo)) return .{ .declined = "ring_sense" };
        if (rv.kind == .torus and loops.len == 1) for (1..16) |i| {
            if (rv.r + rv.b * @cos(lo + (hi - lo) * @as(f64, @floatFromInt(i)) / 16) < st) return .{ .declined = "torus_pole" };
        };
        const c = coedges[loops[0].first];
        const d = sub3(scale3(add3((try evals[c.edge].at(edges[c.edge].t[0]))[0], pk.offset), 1 / pk.scale), rv.p);
        const a0 = std.math.atan2(dot3(d, rv.y), dot3(d, rv.x));
        return .{ .surface = try rv.patch(a, a0, a0 + 2 * std.math.pi, lo, hi) };
    }
    var angles: std.ArrayList(f64) = .empty;
    var params: std.ArrayList(f64) = .empty;
    for (loops) |lp| for (coedges[lp.first..lp.end]) |c| {
        const e = edges[c.edge];
        var ends: [2]f64 = .{ 0, 0 };
        for (&ends, [2]f64{ e.t[0], e.t[1] }) |*w, t| {
            const d = sub3(scale3(add3((try evals[c.edge].at(t))[0], pk.offset), 1 / pk.scale), rv.p);
            const z = dot3(d, rv.axis);
            const o = rv.off(len3(sub3(d, scale3(rv.axis, z))), z);
            if (o > st and o * pk.scale <= end_gaps[c.edge]) w.* = o;
        }
        for (0..65) |i| {
            const f = @as(f64, @floatFromInt(i)) / 64;
            const q = (try evals[c.edge].at(e.t[0] + (e.t[1] - e.t[0]) * f))[0];
            const d = sub3(scale3(add3(q, pk.offset), 1 / pk.scale), rv.p);
            const z = dot3(d, rv.axis);
            const rho = len3(sub3(d, scale3(rv.axis, z)));
            if (rv.off(rho, z) > st + ends[0] * (1 - f) + ends[1] * f) return .{ .declined = try std.fmt.allocPrint(a, "{s}_edges", .{@tagName(rv.kind)}) };
            if (rho > st) try angles.append(a, std.math.atan2(dot3(d, rv.y), dot3(d, rv.x)));
            try params.append(a, rv.param(rho, z));
        }
    };
    const no_gap = try std.fmt.allocPrint(a, "{s}_whole", .{@tagName(rv.kind)});
    if (angles.items.len == 0) return .{ .declined = no_gap };
    std.mem.sort(f64, angles.items, {}, std.sort.asc(f64));
    std.mem.sort(f64, params.items, {}, std.sort.asc(f64));
    const ar = xtAngleRange(angles.items);
    if (ar.gap < std.math.pi / 8.0) if (ring) |c| {
        const d = sub3(scale3(add3((try evals[c.edge].at(edges[c.edge].t[0]))[0], pk.offset), 1 / pk.scale), rv.p);
        const a0 = std.math.atan2(dot3(d, rv.y), dot3(d, rv.x));
        const s0 = params.items[0];
        const s1 = params.items[params.items.len - 1];
        if (!(s1 > s0)) return .{ .declined = try std.fmt.allocPrint(a, "{s}_height", .{@tagName(rv.kind)}) };
        if (rv.kind == .cone and (rv.r + rv.slope * s0 < -st or rv.r + rv.slope * s1 < -st)) return .{ .declined = "cone_apex" };
        return .{ .surface = try rv.patch(a, a0, a0 + 2 * std.math.pi, s0, s1) };
    };
    if (ar.gap < std.math.pi / 8.0) {
        const pp = pole orelse return .{ .declined = no_gap };
        if (rv.kind != .sphere) return .{ .declined = no_gap };
        const dp = sub3(pp, rv.p);
        const zp = dot3(dp, rv.axis);
        const sp = rv.param(len3(sub3(dp, scale3(rv.axis, zp))), zp);
        const a0 = try xtCapSeamAngle(a, rv, pk, loops[0], coedges, edges, evals) orelse return .{ .declined = "sphere_seam" };
        const vr = try xtLoopParamRange(rv, pk, loops, coedges, edges, evals);
        return .{ .surface = try rv.patch(a, a0, a0 + 2 * std.math.pi, @min(sp, vr[0]), @max(sp, vr[1])) };
    }
    var s0 = params.items[0];
    var s1 = params.items[params.items.len - 1];
    if (rv.kind == .torus) {
        const pr = xtAngleRange(params.items);
        if (pr.gap < std.math.pi / 8.0) return .{ .declined = no_gap };
        s0 = pr.a0;
        s1 = pr.a1;
    }
    if (!(s1 > s0)) return .{ .declined = try std.fmt.allocPrint(a, "{s}_height", .{@tagName(rv.kind)}) };
    if (rv.kind == .cone and (rv.r + rv.slope * s0 < -st or rv.r + rv.slope * s1 < -st)) return .{ .declined = "cone_apex" };
    return .{ .surface = try rv.patch(a, ar.a0, ar.a1, s0, s1) };
}

/// The SAB face surface of `bs`, its points mapped by `place` times `k`. `sabLoop` must take it.
fn sabSplineFace(a: Allocator, bs: bsa.Surface, place: bsa.Place, k: f64) !union(enum) { face: SabBody.Surface, declined: []const u8 } {
    const pts = try a.alloc([3]f64, bs.h.len);
    const ws = try a.alloc(f64, bs.h.len);
    for (pts, ws, bs.h) |*q, *wt, h| {
        q.* = scale3(place.apply(.{ h[0] / h[3], h[1] / h[3], h[2] / h[3] }), k);
        wt.* = h[3];
    }
    const sf = SabSurface{ .n = .{ bs.bu.n, bs.bv.n }, .degree = .{ bs.bu.degree, bs.bv.degree }, .knots = .{ bs.bu.u, bs.bv.u }, .points = pts, .weights = if (bs.rational) ws else null, .closed = .{ bs.closed_u, bs.closed_v } };
    // The corners of a closed net meet, so its loop comes from the face's edges and a seam.
    if (bs.closed_u or bs.closed_v) {
        if (sabKnotsDeclined(sf)) |d| return .{ .declined = try std.fmt.allocPrint(a, "surface_{s}", .{d}) };
        var singular = [2]i32{ 0, 0 };
        for (sab_sides) |c| {
            const first = sf.points[sf.at(c, 0)];
            for (1..sf.n[c.dir]) |m| {
                if (dist3(sf.points[sf.at(c, m)], first) > 1e-6) break;
            } else singular[1 - @as(usize, c.dir)] |= @as(i32, 1) << c.end;
        }
        return .{ .face = .{ .spline = .{ .sf = sf, .singular = singular } } };
    }
    const lp = sabLoop(sf);
    if (lp.declined) |d| return .{ .declined = try std.fmt.allocPrint(a, "surface_{s}", .{d}) };
    return .{ .face = .{ .spline = .{ .sf = sf, .singular = lp.singular } } };
}

/// The part of the XT CYLINDER `sn` that holds the edges of `loops`, from 64 points per edge.
/// The angles run from the end to the start of the widest gap between the points' angles.
/// With a gap under 22.5° and two loops, the part is the whole cylinder from the start of the
/// first coedge of `loops[0]`, so the seam meets a vertex. One loop that does not turn about the
/// axis, as on a split washer, keeps the part between the least and greatest of its angles
/// unwound along the loop at any gap. That part passes a full turn where the washer's ends
/// overlap. A point of the overlap then lies at two angles of the part, so `seeds` gets the
/// unwound angle at the first edge parameter of each coedge of the loop. With a gap under
/// 22.5° and any other loop count it declines as `cylinder_whole`. With `whole` set, for loops
/// of `xtRings` rings, the part is the whole cylinder from its x axis, or from the start of the
/// first coedge of `loops[0]` with `turned` set, and its heights reach the control points of
/// the ring curves. A face of one `xtRings` ring, the coedge `ring`, and one loop of edges
/// starts the whole cylinder at the start of `ring`, where `xtRingCylinder` put the angle of a
/// vertex of the other loop.
fn xtCylinderFace(a: Allocator, x: *const Xt, sn: Xt.Node, pk: bsa.Place, loops: []const SabBody.Loop, coedges: []const SabBody.Coedge, edges: []const SabBody.Bedge, evals: []const EdgeEval, whole: bool, turned: bool, ring: ?SabBody.Coedge, seeds: *std.AutoHashMapUnmanaged(usize, f64)) !union(enum) { surface: bsa.Surface, declined: []const u8 } {
    const p = try x.vecField(sn, xt_f.cylinder_pvec);
    const ax = unit3(try x.vecField(sn, xt_f.cylinder_axis));
    const xa = unit3(try x.vecField(sn, xt_f.cylinder_x_axis));
    const ya = cross3(ax, xa);
    var angles: std.ArrayList(f64) = .empty;
    var h0 = std.math.inf(f64);
    var h1 = -std.math.inf(f64);
    for (loops) |lp| for (coedges[lp.first..lp.end]) |c| {
        const e = edges[c.edge];
        for (0..65) |i| {
            const q = (try evals[c.edge].at(e.t[0] + (e.t[1] - e.t[0]) * @as(f64, @floatFromInt(i)) / 64))[0];
            const d = sub3(scale3(add3(q, pk.offset), 1 / pk.scale), p);
            try angles.append(a, std.math.atan2(dot3(d, ya), dot3(d, xa)));
            h0 = @min(h0, dot3(d, ax));
            h1 = @max(h1, dot3(d, ax));
        }
    };
    std.mem.sort(f64, angles.items, {}, std.sort.asc(f64));
    const ang = angles.items;
    var gap = ang[0] + 2 * std.math.pi - ang[ang.len - 1];
    var a0 = ang[0];
    var a1 = ang[ang.len - 1];
    for (ang[0 .. ang.len - 1], ang[1..]) |lo, hi| if (hi - lo > gap) {
        gap = hi - lo;
        a0 = hi;
        a1 = lo + 2 * std.math.pi;
    };
    if (!(h1 > h0)) return .{ .declined = "cylinder_height" };
    const av = if (turned or (!whole and gap < std.math.pi / 8.0)) blk: {
        const c = ring orelse coedges[loops[0].first];
        const e = edges[c.edge];
        const d = sub3(scale3(add3((try evals[c.edge].at(if (c.reversed) e.t[1] else e.t[0]))[0], pk.offset), 1 / pk.scale), p);
        break :blk std.math.atan2(dot3(d, ya), dot3(d, xa));
    } else 0;
    if (whole) {
        // An ELLIPSE ring can peak between the samples. Its control points bound it.
        for (loops) |lp| for (coedges[lp.first..lp.end]) |c| if (edges[c.edge].curve == .spline) for (edges[c.edge].curve.spline.points) |q| {
            const h = dot3(sub3(scale3(add3(q, pk.offset), 1 / pk.scale), p), ax);
            if (h < h0 - 1e-9 * (h1 - h0)) h0 = h;
            if (h > h1 + 1e-9 * (h1 - h0)) h1 = h;
        };
        return .{ .surface = try xtCylinderPatch(a, x, sn, av, av + 2 * std.math.pi, h0, h1) };
    }
    if (gap < std.math.pi / 8.0 and loops.len == 1) {
        var turn: f64 = 0;
        var lo = std.math.inf(f64);
        var hi = -std.math.inf(f64);
        var prev: ?f64 = null;
        var first: f64 = 0;
        const starts = try a.alloc(f64, loops[0].end - loops[0].first);
        for (coedges[loops[0].first..loops[0].end], starts) |c, *st| {
            const e = edges[c.edge];
            for (0..65) |i| {
                const s = @as(f64, @floatFromInt(i)) / 64;
                const q = (try evals[c.edge].at(e.t[0] + (e.t[1] - e.t[0]) * (if (c.reversed) 1 - s else s)))[0];
                const d = sub3(scale3(add3(q, pk.offset), 1 / pk.scale), p);
                const at = std.math.atan2(dot3(d, ya), dot3(d, xa));
                if (prev) |pv| turn += std.math.atan2(@sin(at - pv), @cos(at - pv)) else first = at;
                prev = at;
                lo = @min(lo, first + turn);
                hi = @max(hi, first + turn);
                if (i == if (c.reversed) @as(usize, 64) else 0) st.* = first + turn;
            }
        }
        turn += std.math.atan2(@sin(first - prev.?), @cos(first - prev.?));
        if (@abs(turn) < std.math.pi) {
            if (hi - lo > 2 * std.math.pi + 1e-9) for (starts, loops[0].first..) |st, ci| try seeds.put(a, ci, st);
            return .{ .surface = try xtCylinderPatch(a, x, sn, lo, hi, h0, h1) };
        }
    }
    if (gap < std.math.pi / 8.0) {
        if (loops.len != 2) return .{ .declined = "cylinder_whole" };
        return .{ .surface = try xtCylinderPatch(a, x, sn, av, av + 2 * std.math.pi, h0, h1) };
    }
    return .{ .surface = try xtCylinderPatch(a, x, sn, a0, a1, h0, h1) };
}

/// The gap limit of `xtCurvelessEdge` for an EDGE of tolerance `etol` in XT units. A null
/// tolerance reads as a negative number and keeps `bsurf_mesh_tol`.
fn xtEdgeGapTol(etol: f64, scale: f64, k: f64) f64 {
    return @max(bsurf_mesh_tol * k, if (etol > 0) etol * scale else 0);
}

/// The XT edge with no curve whose first fin is `f0`, from `pa` to `pb` in export units, as
/// a cubic within `tol` of the SP_CURVE of one fin. That fin is the one on a curved surface
/// when the other lies on a plane, else `f0`. The SP_CURVE ends must lie within `end_tol` of
/// the vertices, and the cubic ends at the vertices. `gap` is the largest distance of the
/// cubic from the surfaces of both fins, at its nodes and at a quarter, half and three
/// quarters of each segment. A gap over `gap_tol` declines as `sp_curve_gap`.
/// `other` takes the SP_CURVE of the other fin when that fin lies on a surface that is not a
/// plane, and declines as `sp_curve_gap` otherwise.
///
/// Two planes meet in a line. An edge whose fins lie on planes is the line from `pa` to `pb`
/// when 17 points of its SP_CURVE lie within `end_tol` of that line, and declines as
/// `sp_curve_planes` otherwise.
fn xtCurvelessEdge(a: Allocator, x: *const Xt, f0: Xt.Node, pk: bsa.Place, pa: [3]f64, pb: [3]f64, end_tol: f64, tol: f64, gap_tol: f64, other: bool, offsets: *XtOffsets) !union(enum) { line, fit: struct { h: Hermite, len: f64, gap: f64, fitol: f64 }, declined: []const u8 } {
    const fins = [2]?Xt.Node{ f0, x.get(try x.ptrField(f0, xt_f.fin_other), xt_t.fin) };
    var trims: [2]?Xt.Node = .{ null, null };
    var surfs: [2]?Xt.Node = .{ null, null };
    for (fins, 0..) |fo, i| if (fo) |fin| {
        // The second fin of a sheet's boundary edge may have no curve.
        const tc = x.get(try x.ptrField(fin, xt_f.fin_curve), xt_t.trimmed_curve) orelse if (i == 0) return .{ .declined = "fin_curve" } else continue;
        const spn = x.get(try x.ptrField(tc, xt_f.trimmed_basis), xt_b.sp_curve) orelse return .{ .declined = "fin_curve" };
        trims[i] = tc;
        surfs[i] = x.nodes.get(try x.ptrField(spn, xt_b.sp_surface)) orelse return .{ .declined = "fin_curve" };
    };
    const first: usize = if (surfs[0].?.t == xt_t.plane and surfs[1] != null and surfs[1].?.t != xt_t.plane) 1 else 0;
    const pick = if (other) 1 - first else first;
    if (other and (surfs[pick] == null or surfs[pick].?.t == xt_t.plane)) return .{ .declined = "sp_curve_gap" };
    const tc = trims[pick].?;
    const spn = x.get(try x.ptrField(tc, xt_f.trimmed_basis), xt_b.sp_curve).?;
    const xs = (xtSurf(a, x, surfs[pick].?) catch |err| {
        if (err == error.OutOfMemory) return err;
        return .{ .declined = try std.fmt.allocPrint(a, "b_surface_{s}", .{bsa.reason(err)}) };
    }) orelse return .{ .declined = "fin_surface" };
    const bcn = x.get(try x.ptrField(spn, xt_b.sp_b_curve), xt_b.b_curve) orelse return .{ .declined = "fin_curve" };
    const pc = xtBCurve(a, x, bcn) catch |err| {
        if (err == error.OutOfMemory) return err;
        return .{ .declined = try std.fmt.allocPrint(a, "sp_curve_{s}", .{bsa.reason(err)}) };
    };
    var e = SpEdge{ .s = xs, .pc = pc, .place = pk, .t0 = 0, .sign = 1, .k = 1 };
    e.closed = e.closesOn(end_tol);
    var ta = try x.realField(tc, xt_f.trimmed_parm_1);
    var tb = try x.realField(tc, xt_f.trimmed_parm_2);
    const qa = e.point(ta) catch return .{ .declined = "edge_ends" };
    const qb = e.point(tb) catch return .{ .declined = "edge_ends" };
    if (dist3(qb, pa) + dist3(qa, pb) < dist3(qa, pa) + dist3(qb, pb)) std.mem.swap(f64, &ta, &tb);
    // The ends may miss the vertices by up to the edge's own tolerance, `gap_tol`: plugin.combined
    // and another document hold SP_CURVEs that end 2.4e-6 to 4.3e-6 mm from their vertices,
    // and 0.042 mm at EDGEs with a tolerance of 0.05 mm.
    const ends_tol = @max(end_tol, gap_tol);
    if (dist3(try e.point(ta), pa) > ends_tol or dist3(try e.point(tb), pb) > ends_tol or ta == tb) return .{ .declined = "edge_ends" };
    var len: f64 = 0;
    var prev = try e.point(ta);
    for (1..17) |i| {
        const q = try e.point(ta + (tb - ta) * @as(f64, @floatFromInt(i)) / 16);
        len += dist3(prev, q);
        prev = q;
    }
    if (!(len > 0)) return .{ .declined = "edge_sense" };
    if (surfs[pick].?.t == xt_t.plane) {
        const d = unit3(sub3(pb, pa));
        for (0..17) |i| {
            const r = sub3(try e.point(ta + (tb - ta) * @as(f64, @floatFromInt(i)) / 16), pa);
            if (len3(sub3(r, scale3(d, dot3(r, d)))) > end_tol) return .{ .declined = "sp_curve_planes" };
        }
        return .line;
    }
    e.t0 = ta;
    e.sign = if (tb > ta) 1 else -1;
    e.k = len / @abs(tb - ta);
    var h = switch (try fitHermite(a, e, len, tol)) {
        .declined => |d| return .{ .declined = d },
        .fit => |h| h,
    };
    h.p.items[0] = pa;
    h.p.items[h.p.items.len - 1] = pb;
    // Each foot on the SP_CURVE's own surface starts from the SP_CURVE's (u, v) there. An edge
    // can start where a boundary of the surface meets the face, and a foot chained from there
    // stays clamped on that boundary. The gap takes every tenth point, the stated deviation
    // every point.
    var gap: f64 = 0;
    var fitol: f64 = sab_fitol;
    for (surfs, 0..) |so, si| if (so) |sn| {
        const fs = xtFitSurface(a, x, sn, pk, offsets) catch |err| {
            if (err == error.OutOfMemory) return err;
            return .{ .declined = try std.fmt.allocPrint(a, "b_surface_{s}", .{bsa.reason(err)}) };
        };
        for (0..h.p.items.len) |i| for (0..fit_steps) |j| {
            if (i + 1 == h.p.items.len and j != 0) break;
            const s = @as(f64, @floatFromInt(j)) / fit_steps;
            const ht = if (i + 1 == h.p.items.len) h.t.items[i] else h.t.items[i] + (h.t.items[i + 1] - h.t.items[i]) * s;
            const q = if (i + 1 == h.p.items.len) h.p.items[i] else h.at(i, s)[0];
            const start: ?[2]f64 = if (si == pick and fs == .spline) blk: {
                const uv = try e.pc.eval(std.math.clamp(e.t0 + e.sign * ht / e.k, e.pc.domain()[0], e.pc.domain()[1]));
                break :blk .{ uv[0], uv[1] };
            } else null;
            const f = try fs.foot(q, start, .clamp) orelse return .{ .declined = "fin_foot" };
            if (j % (fit_steps / 4) == 0) gap = @max(gap, dist3(q, f.q));
            fitol = @max(fitol, dist3(q, f.q));
        };
    };
    if (gap > gap_tol) return .{ .declined = "sp_curve_gap" };
    return .{ .fit = .{ .h = h, .len = len, .gap = gap, .fitol = fitol } };
}

/// An XT ring edge as `readXtSab` writes it, or the reason it declines. `fin` is the XT fin
/// of the ring on its closed face. `plus` is set when that fin runs toward the high end of the
/// face's closed direction. A ring of a CYLINDER, CONE, SPHERE or TORUS starts at `q` in export
/// units and runs counterclockwise about `ax`.
const XtRing = union(enum) {
    ring: struct { edge: SabBody.Bedge, ev: EdgeEval, fin: u32, plus: bool, share: enum { none, cylinder, revolve, bsurface } = .none, q: [3]f64 = .{ 0, 0, 0 }, ax: [3]f64 = .{ 0, 0, 0 } },
    declined: []const u8,
};

/// The ring edges of `faces` by XT edge. A ring edge has no vertex, and its fin is alone in its
/// loop. Its closed face is a B_SURFACE closed in one direction, or a CYLINDER, CONE, SPHERE or
/// TORUS whose two loops are both rings, or a CYLINDER or CONE of one ring and one loop of
/// edges. `xtSeamEdge` joins the loops of that face along the seam at the low end of
/// the closed direction, so each ring gets a vertex where the seam meets it, appended to
/// `points`.
///
/// On a B_SURFACE the ring lies on an iso-curve of the open direction: every point of
/// `xtRingPoints` within its reach of that curve. The ring is written as that iso-curve, which
/// starts at the seam. On a CYLINDER the ring is a CIRCLE about the axis, or an ELLIPSE where a
/// plane cuts the cylinder. A ring edge with no curve is the CIRCLE that the SP_CURVE of its fin
/// traces on the cylinder at one height. It is written whole from the start of a ring of the face
/// that an earlier CONE, SPHERE, TORUS or B_SURFACE face holds, else from the cylinder's line
/// at angle 0, along the cylinder angle. The height ranges of the two rings along the axis must
/// not overlap.
/// On a CONE, SPHERE or TORUS the ring is a CIRCLE about the axis on the surface, written by
/// `xtRingRevolve`.
///
/// The face lies to the left of its loops about the face normal. In (u, v) that runs a loop
/// counterclockwise about u x v, so `plus` follows from the side of the ring the face lies on,
/// from which of u and v is closed and from the face sense.
///
/// The faces go in `xtRingFront` order. When two faces disagree on a ring in that order,
/// `xtRings` starts again with the faces in `xtRingOrder` order.
fn xtRings(a: Allocator, x: *const Xt, place: bsa.Place, k: f64, faces: []const Xt.Node, points: *std.ArrayList([3]f64)) !std.AutoHashMapUnmanaged(u32, XtRing) {
    const start = points.items.len;
    const rings = try xtRingsIn(a, x, place, k, try xtRingFront(a, x, faces), points);
    var it = rings.valueIterator();
    while (it.next()) |r| {
        if (r.* == .declined and std.mem.eql(u8, r.declined, "ring_faces")) break;
    } else return rings;
    points.shrinkRetainingCapacity(start);
    return xtRingsIn(a, x, place, k, try xtRingOrder(a, x, faces), points);
}

fn xtRingsIn(a: Allocator, x: *const Xt, place: bsa.Place, k: f64, order: []const Xt.Node, points: *std.ArrayList([3]f64)) !std.AutoHashMapUnmanaged(u32, XtRing) {
    const pk = bsa.Place{ .scale = place.scale * k, .offset = scale3(place.offset, k) };
    const tol = curved_tol * k;
    var rings: std.AutoHashMapUnmanaged(u32, XtRing) = .empty;
    for (order) |face| {
        const si = try x.ptrField(face, xt_f.face_surface);
        const sn = x.nodes.get(si) orelse continue;
        const rv = if (try XtRevolve.of(x, sn)) |q| try q.onRing(x, face) else null;
        if (sn.t != xt_t.cylinder and sn.t != xt_b.b_surface and rv == null) continue;
        var fins: std.ArrayList(u32) = .empty;
        var other: ?[3]f64 = null;
        var pole: ?[3]f64 = null;
        var loops: usize = 0;
        var li = try x.ptrField(face, xt_f.face_loop);
        while (li != 0) : (loops += 1) {
            if (loops > 4096) return error.XtBad;
            const lp = x.get(li, xt_t.loop) orelse return error.XtBad;
            const f0 = try x.ptrField(lp, xt_f.loop_fin);
            const fin = x.get(f0, xt_t.fin) orelse return error.XtBad;
            const vi = try x.ptrField(fin, xt_f.fin_vertex);
            if (vi == 0 and try x.ptrField(fin, xt_f.fin_forward) == f0) {
                try fins.append(a, f0);
            } else if (vi != 0 and other == null) other = pk.apply(try xtVertexPoint(x, vi));
            if (vi != 0 and try x.ptrField(fin, xt_f.fin_edge) == 0 and try x.ptrField(fin, xt_f.fin_forward) == f0) pole = try xtVertexPoint(x, vi);
            li = try x.ptrField(lp, xt_f.loop_next);
        }
        if (fins.items.len == 0) continue;
        const reversed = (try x.charField(face, xt_f.face_sense) == '-') != (try x.charField(sn, xt_f.geom_sense) == '-');
        var got: [2]XtRing = undefined;
        const start = points.items.len;
        const why: ?[]const u8 = if (sn.t == xt_t.cylinder)
            try xtRingCylinder(a, x, sn, pk, tol, fins.items, loops, if (pole == null) other else null, reversed, points, &got, &rings)
        else if (rv) |q|
            try xtRingRevolve(a, x, q, sn, pk, tol, fins.items, loops, pole, other, reversed, points, &got, &rings)
        else
            try xtRingBSurface(a, x, sn, si, pk, tol, fins.items, other, reversed, points, &got);
        // A ring that an earlier face holds keeps that face's vertex, so this face's start point
        // of it leaves `points`.
        var keep = start;
        if (why == null) for (fins.items, 0..) |f0, i| {
            if (rings.contains(try x.ptrField(x.get(f0, xt_t.fin).?, xt_f.fin_edge))) continue;
            points.items[keep] = points.items[got[i].ring.edge.v[0]];
            got[i].ring.edge.v = .{ keep, keep };
            keep += 1;
        };
        points.shrinkRetainingCapacity(keep);
        // A ring keeps the decline reason of the first face that declines it.
        for (fins.items, 0..) |f0, i| {
            const ei = try x.ptrField(x.get(f0, xt_t.fin).?, xt_f.fin_edge);
            const gop = try rings.getOrPut(a, ei);
            if (gop.found_existing and gop.value_ptr.* == .declined) continue;
            gop.value_ptr.* = if (why) |d|
                .{ .declined = d }
            else if (!gop.found_existing)
                got[i]
            else if (try xtRingShared(gop.value_ptr.*, got[i], tol))
                gop.value_ptr.*
            else
                .{ .declined = "ring_faces" };
        }
    }
    return rings;
}

/// `faces` in the order `xtRings` first writes their rings. A B_SURFACE face that shares a ring
/// with an earlier CYLINDER, CONE, SPHERE or TORUS face moves to the front, so that the other
/// face starts the ring at the B_SURFACE seam. With no such face the order is `faces`.
fn xtRingFront(a: Allocator, x: *const Xt, faces: []const Xt.Node) ![]const Xt.Node {
    var held: std.AutoHashMapUnmanaged(u32, void) = .empty;
    var first: std.ArrayList(Xt.Node) = .empty;
    for (faces) |face| {
        const sn = x.nodes.get(try x.ptrField(face, xt_f.face_surface)) orelse continue;
        const bsurf = sn.t == xt_b.b_surface;
        if (!bsurf and sn.t != xt_t.cylinder and try XtRevolve.of(x, sn) == null) continue;
        var li = try x.ptrField(face, xt_f.face_loop);
        var n: usize = 0;
        while (li != 0) : (n += 1) {
            if (n > 4096) return error.XtBad;
            const lp = x.get(li, xt_t.loop) orelse return error.XtBad;
            const f0 = try x.ptrField(lp, xt_f.loop_fin);
            const fin = x.get(f0, xt_t.fin) orelse return error.XtBad;
            li = try x.ptrField(lp, xt_f.loop_next);
            if (try x.ptrField(fin, xt_f.fin_vertex) != 0 or try x.ptrField(fin, xt_f.fin_forward) != f0) continue;
            const ei = try x.ptrField(fin, xt_f.fin_edge);
            if (!bsurf) {
                try held.put(a, ei, {});
            } else if (held.contains(ei)) {
                try first.append(a, face);
                break;
            }
        }
    }
    if (first.items.len == 0) return faces;
    const out = try a.alloc(Xt.Node, faces.len);
    @memcpy(out[0..first.items.len], first.items);
    var k = first.items.len;
    for (faces) |face| {
        const moved = for (first.items) |f| {
            if (f.off.ptr == face.off.ptr) break true;
        } else false;
        if (moved) continue;
        out[k] = face;
        k += 1;
    }
    return out;
}

/// `faces` in the order `xtRings` writes their rings after a ring conflict. The CYLINDER, CONE,
/// SPHERE, TORUS and B_SURFACE faces go breadth first along the ring edges they share. A face
/// then finds one ring already held, by the face it was reached from, and starts its own rings
/// there. In
/// plugin.combined.03 a CYLINDER after two CONEs with opposite axes found both rings held, and
/// the two CONEs start them on opposite sides. A walk starts at each B_SURFACE face that shares a
/// ring, so that the other faces start the ring at the B_SURFACE seam. Then a walk starts at each
/// face in `faces` not yet reached. The other faces follow in their order. With no shared ring
/// the order is `faces`.
fn xtRingOrder(a: Allocator, x: *const Xt, faces: []const Xt.Node) ![]const Xt.Node {
    const rings = try a.alloc([]const u32, faces.len);
    const bsurf = try a.alloc(bool, faces.len);
    var holders: std.AutoHashMapUnmanaged(u32, std.ArrayList(u32)) = .empty;
    var shared = false;
    for (faces, 0..) |face, fi| {
        rings[fi] = &.{};
        bsurf[fi] = false;
        const sn = x.nodes.get(try x.ptrField(face, xt_f.face_surface)) orelse continue;
        bsurf[fi] = sn.t == xt_b.b_surface;
        if (!bsurf[fi] and sn.t != xt_t.cylinder and try XtRevolve.of(x, sn) == null) continue;
        var edges: std.ArrayList(u32) = .empty;
        var li = try x.ptrField(face, xt_f.face_loop);
        var n: usize = 0;
        while (li != 0) : (n += 1) {
            if (n > 4096) return error.XtBad;
            const lp = x.get(li, xt_t.loop) orelse return error.XtBad;
            const f0 = try x.ptrField(lp, xt_f.loop_fin);
            const fin = x.get(f0, xt_t.fin) orelse return error.XtBad;
            li = try x.ptrField(lp, xt_f.loop_next);
            if (try x.ptrField(fin, xt_f.fin_vertex) != 0 or try x.ptrField(fin, xt_f.fin_forward) != f0) continue;
            const ei = try x.ptrField(fin, xt_f.fin_edge);
            try edges.append(a, ei);
            const gop = try holders.getOrPut(a, ei);
            if (gop.found_existing) shared = true else gop.value_ptr.* = .empty;
            try gop.value_ptr.append(a, @intCast(fi));
        }
        rings[fi] = edges.items;
    }
    if (!shared) return faces;
    const reached = try a.alloc(bool, faces.len);
    @memset(reached, false);
    var queue: std.ArrayList(u32) = .empty;
    for (0..2) |pass| for (faces, 0..) |_, s| {
        if (reached[s] or rings[s].len == 0) continue;
        if (pass == 0) {
            if (!bsurf[s]) continue;
            const shares = for (rings[s]) |ei| {
                if (holders.get(ei).?.items.len > 1) break true;
            } else false;
            if (!shares) continue;
        }
        reached[s] = true;
        var head = queue.items.len;
        try queue.append(a, @intCast(s));
        while (head < queue.items.len) : (head += 1) {
            for (rings[queue.items[head]]) |ei| for (holders.get(ei).?.items) |g| {
                if (reached[g]) continue;
                reached[g] = true;
                try queue.append(a, g);
            };
        }
    };
    const out = try a.alloc(Xt.Node, faces.len);
    for (queue.items, 0..) |fi, k| out[k] = faces[fi];
    var k = queue.items.len;
    for (faces, 0..) |face, fi| {
        if (reached[fi]) continue;
        out[k] = face;
        k += 1;
    }
    return out;
}

/// Whether the ring `b` of a second face is the ring `a` of the first. One face must be a CONE,
/// SPHERE or TORUS, and the other one a CONE, SPHERE, TORUS, CYLINDER or B_SURFACE. A CYLINDER
/// also shares with a B_SURFACE. Both rings start at the same point and run about the same axis
/// line, in either direction, so both faces put their seam at that point. A B_SURFACE ring is an
/// iso-curve of its net, so 7 more of its points must lie on the other ring.
fn xtRingShared(a: XtRing, b: XtRing, tol: f64) !bool {
    if (a != .ring or b != .ring) return false;
    const p = a.ring;
    const q = b.ring;
    const pair = switch (p.share) {
        .none => false,
        .revolve => q.share != .none,
        .cylinder => q.share == .revolve or q.share == .bsurface,
        .bsurface => q.share == .revolve or q.share == .cylinder,
    };
    if (!pair or dist3(p.q, q.q) > tol or @abs(dot3(p.ax, q.ax)) <= 1 - 1e-9) return false;
    const bsr, const other = if (p.share == .bsurface) .{ p.ev.bcurve, q.ev.bcurve } else if (q.share == .bsurface) .{ q.ev.bcurve, p.ev.bcurve } else return true;
    const r = bsr.c.domain();
    for (1..8) |k| {
        const t = r[0] + (r[1] - r[0]) * @as(f64, @floatFromInt(k)) / 8;
        if (try xtCurveParam(other.c, other.place, bsr.place.apply(try bsr.c.eval(t)), tol) == null) return false;
    }
    return true;
}

/// `xtRings` for the ring fins `fins` of the CONE, SPHERE or TORUS `rv` with `loops` loops. Each
/// ring is a CIRCLE about the axis on the surface, written whole from the start of a ring of the
/// face that an earlier face in `held` holds, else from the surface's line at angle 0. A fin
/// runs counterclockwise about the axis when its sense, its curve's sense and the side of the
/// curve normal on the axis multiply to plus. The face lies to the left of its fins, so the
/// fin of the low ring of the profile runs counterclockwise on a face of plus sense. The fins
/// must agree on which ring is low. On a CONE or SPHERE the low ring must also have the lower
/// profile parameter.
///
/// A face of one ring and a `pole` loop is a cap. The pole is an XT vertex on the axis and on
/// the surface, and on a CONE or SPHERE it lies above a low ring and below a high one. A SPHERE
/// face of one ring loop alone is a cap whose pole is the end of the axis on the face's side.
///
/// A CONE face of one ring and one loop of edges, whose vertex `other` is given in
/// export units, starts its ring at the angle of `other`, so the seam runs from the ring to that
/// vertex. `other` lies above a low ring and below a high one.
///
/// A ring EDGE of a CONE with no curve is the circle that its fin's SP_CURVE on the CONE's
/// surface `sn` traces (`xtSpRing`), and that fin runs counterclockwise as `xtSpRing` reads it.
fn xtRingRevolve(a: Allocator, x: *const Xt, rv: XtRevolve, sn: Xt.Node, pk: bsa.Place, tol: f64, fins: []const u32, loops: usize, pole_loop: ?[3]f64, other: ?[3]f64, reversed: bool, points: *std.ArrayList([3]f64), got: *[2]XtRing, held: *const std.AutoHashMapUnmanaged(u32, XtRing)) !?[]const u8 {
    const kind = try std.fmt.allocPrint(a, "ring_{s}", .{@tagName(rv.kind)});
    const sphere_cap = rv.kind == .sphere and loops == 1 and fins.len == 1 and pole_loop == null;
    const beside: ?[3]f64 = if (rv.kind == .cone and loops == 2 and fins.len == 1 and pole_loop == null) if (other) |o| scale3(add3(o, pk.offset), 1 / pk.scale) else null else null;
    if (!sphere_cap and beside == null and (loops != 2 or !(fins.len == 2 or (fins.len == 1 and pole_loop != null)))) return kind;
    if (rv.kind == .torus and fins.len == 2) {
        const e = x.get(try x.ptrField(x.get(fins[0], xt_t.fin).?, xt_f.fin_edge), xt_t.edge) orelse return error.XtBad;
        const c = x.nodes.get(try x.ptrField(e, xt_f.edge_curve));
        if (c == null or (c.?.t == xt_t.circle and @abs(dot3(unit3(try x.vecField(c.?, xt_f.conic_normal)), rv.axis)) < 0.5))
            return xtRingTube(a, x, rv, pk, tol, fins, points, got, held);
    }
    const st = tol / pk.scale;
    var ss: [2]f64 = undefined;
    var ccw: [2]bool = undefined;
    var qs: [2][3]f64 = undefined;
    // A null curve is the circle about the axis at height hs[i], of radius rs[i].
    var cs: [2]?Xt.Node = undefined;
    var hs: [2]f64 = undefined;
    var rs: [2]f64 = undefined;
    var a0: f64 = 0;
    if (beside) |o| {
        const d = sub3(o, rv.p);
        a0 = std.math.atan2(dot3(d, rv.y), dot3(d, rv.x));
    } else for (fins) |f0| {
        const r = held.get(try x.ptrField(x.get(f0, xt_t.fin).?, xt_f.fin_edge)) orelse continue;
        if (r != .ring or r.ring.share == .none) continue;
        const d = sub3(scale3(add3(r.ring.q, pk.offset), 1 / pk.scale), rv.p);
        a0 = std.math.atan2(dot3(d, rv.y), dot3(d, rv.x));
        break;
    }
    for (fins, 0..) |f0, i| {
        const fin = x.get(f0, xt_t.fin).?;
        const e = x.get(try x.ptrField(fin, xt_f.fin_edge), xt_t.edge) orelse return error.XtBad;
        const c = x.nodes.get(try x.ptrField(e, xt_f.edge_curve)) orelse {
            if (rv.kind != .cone) return kind;
            const sp = (try xtSpRing(a, x, fin, sn, rv.p, rv.axis, st)) orelse return kind;
            hs[i] = sp.h;
            rs[i] = rv.r + rv.slope * sp.h;
            ss[i] = rv.param(rs[i], sp.h);
            ccw[i] = sp.ccw;
            qs[i] = add3(add3(rv.p, scale3(rv.axis, sp.h)), scale3(add3(scale3(rv.x, @cos(a0)), scale3(rv.y, @sin(a0))), rs[i]));
            cs[i] = null;
            continue;
        };
        if (c.t != xt_t.circle) return kind;
        const d = sub3(try x.vecField(c, xt_f.conic_centre), rv.p);
        const n = unit3(try x.vecField(c, xt_f.conic_normal));
        const rc = try x.realField(c, xt_f.conic_major);
        const h = dot3(d, rv.axis);
        if (len3(cross3(n, rv.axis)) * rc > st or len3(sub3(d, scale3(rv.axis, h))) > st or rv.off(rc, h) > st) return kind;
        ss[i] = rv.param(rc, h);
        ccw[i] = ((dot3(n, rv.axis) > 0) == (try x.charField(fin, xt_f.fin_sense) == '+')) == (try x.charField(c, xt_f.geom_sense) == '+');
        qs[i] = add3(add3(rv.p, scale3(rv.axis, h)), scale3(add3(scale3(rv.x, @cos(a0)), scale3(rv.y, @sin(a0))), rc));
        cs[i] = c;
    }
    const low = ccw[0] != reversed;
    if (fins.len == 2) {
        if (low == (ccw[1] != reversed)) return "ring_sense";
        if (rv.kind != .torus and (ss[0] < ss[1]) != low) return "ring_sense";
    } else if (beside) |o| {
        const d = sub3(o, rv.p);
        const z = dot3(d, rv.axis);
        if ((ss[0] < rv.param(len3(sub3(d, scale3(rv.axis, z))), z)) != low) return "ring_sense";
    } else {
        const pole = pole_loop orelse add3(rv.p, scale3(rv.axis, if (low) rv.r else -rv.r));
        const d = sub3(pole, rv.p);
        const z = dot3(d, rv.axis);
        if (len3(sub3(d, scale3(rv.axis, z))) > st or rv.off(0, z) > st) return kind;
        if (rv.kind != .torus and (ss[0] < rv.param(0, z)) != low) return "ring_sense";
    }
    for (fins, cs[0..fins.len], qs[0..fins.len], 0..) |f0, c, q, i| {
        const arc = if (c) |kc| xtConicArc(a, x, kc, q, q, true, dot3(try x.vecField(kc, xt_f.conic_normal), rv.axis) < 0) else conicArc(a, add3(rv.p, scale3(rv.axis, hs[i])), rv.axis, unit3(sub3(q, add3(rv.p, scale3(rv.axis, hs[i])))), rs[i], rs[i], q, q, true);
        const bc = arc catch |err| {
            if (err == error.OutOfMemory) return err;
            return try std.fmt.allocPrint(a, "circle_{s}", .{bsa.reason(err)});
        };
        try points.append(a, pk.apply(q));
        got[i] = .{ .ring = .{ .edge = try xtRingEdge(a, bc, pk, points.items.len - 1), .ev = .{ .bcurve = .{ .c = bc, .place = pk, .neg = false } }, .fin = f0, .plus = ccw[i], .share = .revolve, .q = pk.apply(q), .ax = rv.axis } };
    }
    return null;
}

/// `xtRingRevolve` for the ring fins `fins` of a TORUS face whose rings are cross-sections of
/// the tube, as on the bend of a pipe. Each ring is a CIRCLE of the minor radius about a point of
/// the major circle, with its normal along the major circle there. A ring with no curve is the
/// ring of the same edge that an earlier face in `held` holds. Both rings start at the profile
/// parameter of the first held ring, else at pi on the inside of the bend, where Vectorworks
/// puts the seam vertex of a swept circle. They run counterclockwise about their normal.
fn xtRingTube(a: Allocator, x: *const Xt, rv: XtRevolve, pk: bsa.Place, tol: f64, fins: []const u32, points: *std.ArrayList([3]f64), got: *[2]XtRing, held: *const std.AutoHashMapUnmanaged(u32, XtRing)) !?[]const u8 {
    const st = tol / pk.scale;
    var ctr: [2][3]f64 = undefined;
    var ns: [2][3]f64 = undefined;
    var rads: [2][3]f64 = undefined;
    var cs: [2]?Xt.Node = undefined;
    var s0: ?f64 = null;
    for (fins, 0..) |f0, i| {
        const ei = try x.ptrField(x.get(f0, xt_t.fin).?, xt_f.fin_edge);
        const e = x.get(ei, xt_t.edge) orelse return error.XtBad;
        const hr: ?@FieldType(XtRing, "ring") = if (held.get(ei)) |r| (if (r == .ring and r.ring.share != .none) r.ring else null) else null;
        const h: ?[3]f64 = if (hr) |r| scale3(add3(r.q, pk.offset), 1 / pk.scale) else null;
        cs[i] = x.nodes.get(try x.ptrField(e, xt_f.edge_curve));
        if (cs[i]) |c| {
            if (c.t != xt_t.circle or @abs(try x.realField(c, xt_f.conic_major) - rv.b) > st) return "ring_torus";
            ctr[i] = try x.vecField(c, xt_f.conic_centre);
            ns[i] = unit3(try x.vecField(c, xt_f.conic_normal));
        } else {
            const q = h orelse return "ring_torus";
            ns[i] = hr.?.ax;
            // The tube runs along `ns[i]` where the radial direction of the major circle is ±ns[i] × axis.
            const rad = scale3(unit3(cross3(ns[i], rv.axis)), rv.r);
            const near = add3(rv.p, rad);
            const far = sub3(rv.p, rad);
            ctr[i] = if (dist3(q, near) <= dist3(q, far)) near else far;
            if (@abs(dist3(q, ctr[i]) - rv.b) > st or @abs(dot3(sub3(q, ctr[i]), ns[i])) > st) return "ring_torus";
        }
        const d = sub3(ctr[i], rv.p);
        const z = dot3(d, rv.axis);
        rads[i] = unit3(sub3(d, scale3(rv.axis, z)));
        if (@abs(z) > st or @abs(len3(sub3(d, scale3(rv.axis, z))) - rv.r) > st or len3(cross3(ns[i], cross3(rv.axis, rads[i]))) * rv.b > st) return "ring_torus";
        if (s0 == null) if (h) |q| {
            const dq = sub3(q, rv.p);
            const zq = dot3(dq, rv.axis);
            s0 = rv.param(len3(sub3(dq, scale3(rv.axis, zq))), zq);
        };
    }
    const s = s0 orelse std.math.pi;
    for (fins, cs, 0..) |f0, oc, i| {
        const q = add3(ctr[i], scale3(add3(scale3(rads[i], @cos(s)), scale3(rv.axis, @sin(s))), rv.b));
        const arc = if (oc) |c| xtConicArc(a, x, c, q, q, true, false) else conicArc(a, ctr[i], ns[i], rads[i], rv.b, rv.b, q, q, true);
        const bc = arc catch |err| {
            if (err == error.OutOfMemory) return err;
            return try std.fmt.allocPrint(a, "circle_{s}", .{bsa.reason(err)});
        };
        // A ring with no curve takes `q` from the ring that an earlier face holds, and `xtRings` keeps that face's `plus`.
        const plus = if (oc) |c| (try x.charField(x.get(f0, xt_t.fin).?, xt_f.fin_sense) == '+') == (try x.charField(c, xt_f.geom_sense) == '+') else false;
        try points.append(a, pk.apply(q));
        got[i] = .{ .ring = .{ .edge = try xtRingEdge(a, bc, pk, points.items.len - 1), .ev = .{ .bcurve = .{ .c = bc, .place = pk, .neg = false } }, .fin = f0, .plus = plus, .share = .revolve, .q = pk.apply(q), .ax = ns[i] } };
    }
    return null;
}

/// A ring that the SP_CURVE of `fin` traces on the surface `sn`: its height `h` along `ax`
/// from `p`, and whether the fin runs counterclockwise about `ax`.
const XtSpRing = struct { h: f64, ccw: bool };

/// The ring that the SP_CURVE of `fin` traces on the CYLINDER or CONE `sn` about the axis `ax`
/// through `p`. The curve runs over its TRIMMED_CURVE parameters, or over its whole domain when
/// they give no range: plugin.combined.01 holds rings with parameters (0, -1) on a curve over
/// [0, 1]. The fin runs along the curve, or against it when the SP_CURVE's sense is '-'.
/// Null when the fin has no SP_CURVE on `sn`, when the height of one of 17 points of the curve
/// differs from the first by more than `st`, or when its ends are more than `st` apart.
fn xtSpRing(a: Allocator, x: *const Xt, fin: Xt.Node, sn: Xt.Node, p: [3]f64, ax: [3]f64, st: f64) !?XtSpRing {
    const tc = x.get(try x.ptrField(fin, xt_f.fin_curve), xt_t.trimmed_curve) orelse return null;
    const spn = x.get(try x.ptrField(tc, xt_f.trimmed_basis), xt_b.sp_curve) orelse return null;
    const sf = x.nodes.get(try x.ptrField(spn, xt_b.sp_surface)) orelse return null;
    if (sf.off.ptr != sn.off.ptr) return null;
    const bcn = x.get(try x.ptrField(spn, xt_b.sp_b_curve), xt_b.b_curve) orelse return null;
    const pc = xtBCurve(a, x, bcn) catch |err| {
        if (err == error.OutOfMemory) return err;
        return null;
    };
    const xs = (try xtSurf(a, x, sn)).?;
    const t1 = try x.realField(tc, xt_f.trimmed_parm_1);
    const t2 = try x.realField(tc, xt_f.trimmed_parm_2);
    const ta = if (t2 > t1) t1 else pc.domain()[0];
    const tb = if (t2 > t1) t2 else pc.domain()[1];
    var h0: f64 = undefined;
    var q0: [3]f64 = undefined;
    var q1: [3]f64 = undefined;
    for (0..17) |j| {
        const uv = pc.eval(ta + (tb - ta) * @as(f64, @floatFromInt(j)) / 16) catch return null;
        const q = sub3(try xs.at(uv[0], uv[1]), p);
        const h = dot3(q, ax);
        if (j == 0) {
            h0 = h;
            q0 = q;
        }
        if (j == 1) q1 = q;
        if (@abs(h - h0) > st) return null;
    }
    const end = pc.eval(tb) catch return null;
    if (dist3(sub3(try xs.at(end[0], end[1]), p), q0) > st) return null;
    const turn = dot3(cross3(q0, q1), ax) > 0;
    return .{ .h = h0, .ccw = turn == (try x.charField(spn, xt_f.geom_sense) == '+') };
}

/// `xtRings` for the ring fins `fins` of a CYLINDER face with `loops` loops. Each ring starts on
/// the cylinder's line at the angle of the start of a ring that an earlier CONE, SPHERE, TORUS
/// or B_SURFACE face in `held` holds, else at angle 0. Fills `got` and returns null, or returns
/// the reason the face's rings decline.
///
/// A face of one ring and one loop of edges, whose vertex `other` is given in export units,
/// starts its ring at the angle of `other`, as a CONE face does in `xtRingRevolve`, so the seam
/// runs from the ring to that vertex. `other` lies more than the tolerance above or below the
/// ring's heights, and the face lies on its side of the ring.
fn xtRingCylinder(a: Allocator, x: *const Xt, sn: Xt.Node, pk: bsa.Place, tol: f64, fins: []const u32, loops: usize, other: ?[3]f64, reversed: bool, points: *std.ArrayList([3]f64), got: *[2]XtRing, held: *const std.AutoHashMapUnmanaged(u32, XtRing)) !?[]const u8 {
    const beside: ?[3]f64 = if (loops == 2 and fins.len == 1) if (other) |o| scale3(add3(o, pk.offset), 1 / pk.scale) else null else null;
    if (loops != 2 or (fins.len != 2 and beside == null)) return "ring_cylinder";
    const p = try x.vecField(sn, xt_f.cylinder_pvec);
    const ax = unit3(try x.vecField(sn, xt_f.cylinder_axis));
    const x0 = unit3(try x.vecField(sn, xt_f.cylinder_x_axis));
    const r = try x.realField(sn, xt_f.cylinder_radius);
    const xa = if (beside) |o| blk: {
        const d = sub3(o, p);
        const a0 = std.math.atan2(dot3(d, cross3(ax, x0)), dot3(d, x0));
        break :blk add3(scale3(x0, @cos(a0)), scale3(cross3(ax, x0), @sin(a0)));
    } else for (fins) |f0| {
        const hr = held.get(try x.ptrField(x.get(f0, xt_t.fin).?, xt_f.fin_edge)) orelse continue;
        if (hr != .ring or (hr.ring.share != .revolve and hr.ring.share != .bsurface)) continue;
        const d = sub3(scale3(add3(hr.ring.q, pk.offset), 1 / pk.scale), p);
        const a0 = std.math.atan2(dot3(d, cross3(ax, x0)), dot3(d, x0));
        break add3(scale3(x0, @cos(a0)), scale3(cross3(ax, x0), @sin(a0)));
    } else x0;
    const st = tol / pk.scale;
    var hs: [2]f64 = undefined;
    // The height range of each ring along the axis.
    var span: [2][2]f64 = undefined;
    var qs: [2][3]f64 = undefined;
    // A null conic is the circle of radius r at height hs[i].
    var cs: [2]?Xt.Node = undefined;
    for (fins, 0..) |f0, i| {
        const fin = x.get(f0, xt_t.fin).?;
        const e = x.get(try x.ptrField(fin, xt_f.fin_edge), xt_t.edge) orelse return error.XtBad;
        const c = x.nodes.get(try x.ptrField(e, xt_f.edge_curve)) orelse {
            hs[i] = ((try xtSpRing(a, x, fin, sn, p, ax, st)) orelse return "ring_cylinder").h;
            span[i] = .{ hs[i], hs[i] };
            qs[i] = add3(add3(p, scale3(ax, hs[i])), scale3(xa, r));
            cs[i] = null;
            continue;
        };
        if (c.t != xt_t.circle and c.t != xt_t.ellipse) return "ring_cylinder";
        const ctr = try x.vecField(c, xt_f.conic_centre);
        const d = sub3(ctr, p);
        const n = unit3(try x.vecField(c, xt_f.conic_normal));
        const rc = try x.realField(c, xt_f.conic_major);
        hs[i] = dot3(d, ax);
        if (c.t == xt_t.circle) {
            if (len3(cross3(n, ax)) * rc > st or @abs(rc - r) > st or len3(sub3(d, scale3(ax, hs[i]))) > st) return "ring_cylinder";
            span[i] = .{ hs[i], hs[i] };
            qs[i] = add3(add3(p, scale3(ax, hs[i])), scale3(xa, r));
        } else {
            // A plane cuts the cylinder in an ellipse whose points all lie at radius r from the axis.
            const ex = unit3(try x.vecField(c, xt_f.conic_x_axis));
            const ey = cross3(n, ex);
            const rb = try x.realField(c, xt_f.conic_minor);
            const cn_ax = dot3(n, ax);
            if (!(@abs(cn_ax) > 1e-6)) return "ring_cylinder";
            for (0..16) |j| {
                const ang = std.math.pi * @as(f64, @floatFromInt(j)) / 8;
                const q = add3(d, add3(scale3(ex, rc * @cos(ang)), scale3(ey, rb * @sin(ang))));
                if (@abs(len3(sub3(q, scale3(ax, dot3(q, ax)))) - r) > st) return "ring_cylinder";
            }
            const half = r * len3(cross3(n, ax)) / @abs(cn_ax);
            span[i] = .{ hs[i] - half, hs[i] + half };
            // The ring starts where the cylinder's line through `xa` meets the ellipse plane.
            const o = add3(p, scale3(xa, r));
            qs[i] = add3(o, scale3(ax, dot3(sub3(ctr, o), n) / cn_ax));
        }
        cs[i] = c;
    }
    // The height of the face's other loop, beyond the range of each ring.
    var beyond: [2]f64 = undefined;
    if (beside) |o| {
        const ho = dot3(sub3(o, p), ax);
        if (!(span[0][1] + st < ho or ho + st < span[0][0])) return "ring_cylinder";
        beyond[0] = ho;
    } else {
        if (!(span[0][1] + st < span[1][0] or span[1][1] + st < span[0][0])) return "ring_cylinder";
        beyond = .{ hs[1], hs[0] };
    }
    for (fins, cs[0..fins.len], hs[0..fins.len], qs[0..fins.len], 0..) |f0, oc, h, q, i| {
        const arc = if (oc) |c| xtConicArc(a, x, c, q, q, true, dot3(try x.vecField(c, xt_f.conic_normal), ax) < 0) else conicArc(a, add3(p, scale3(ax, h)), ax, xa, r, r, q, q, true);
        const bc = arc catch |err| {
            if (err == error.OutOfMemory) return err;
            return try std.fmt.allocPrint(a, "{s}_{s}", .{ if (oc == null or oc.?.t == xt_t.circle) "circle" else "ellipse", bsa.reason(err) });
        };
        try points.append(a, pk.apply(q));
        got[i] = .{ .ring = .{ .edge = try xtRingEdge(a, bc, pk, points.items.len - 1), .ev = .{ .bcurve = .{ .c = bc, .place = pk, .neg = false } }, .fin = f0, .plus = (h < beyond[i]) != reversed, .share = .cylinder, .q = pk.apply(q), .ax = ax } };
    }
    return null;
}

/// `xtRings` for the ring fins `fins` of the B_SURFACE face on node `sn`, id `si`. `other` is
/// a vertex of the face's other loop, if it has one. Fills `got` and returns null, or returns
/// the reason the face's rings decline.
fn xtRingBSurface(a: Allocator, x: *const Xt, sn: Xt.Node, si: u32, pk: bsa.Place, tol: f64, fins: []const u32, other: ?[3]f64, reversed: bool, points: *std.ArrayList([3]f64), got: *[2]XtRing) !?[]const u8 {
    if (fins.len > 2) return "ring_loops";
    const ns = x.get(try x.ptrField(sn, xt_b.nurbs), xt_b.nurbs_surf) orelse return error.XtBad;
    const bs = bsa.Surface.init(a, try xtSurfaceFields(a, x, ns)) catch |err| {
        if (err == error.OutOfMemory) return err;
        return try std.fmt.allocPrint(a, "b_surface_{s}", .{bsa.reason(err)});
    };
    if (bs.closed_u == bs.closed_v) return "ring_surface";
    const cu = bs.closed_u;
    const bo = if (cu) bs.bv else bs.bu;
    if (bo.u[0] != bo.u[bo.degree] or bo.u[bo.u.len - 1] != bo.u[bo.u.len - 1 - bo.degree]) return "ring_surface";
    const ends = [2]f64{ bo.lo(), bo.hi() };
    var iso: [2]bsa.Curve = undefined;
    for (&iso, ends) |*c, s| c.* = try xtIso(a, bs, s);
    var at: [2]f64 = undefined;
    var curves: [2]bsa.Curve = undefined;
    for (fins, 0..) |f0, i| {
        const rp = try xtRingPoints(a, x, x.get(f0, xt_t.fin).?, si, bs, pk, tol) orelse return "ring_curve";
        // A cap plane can cut the net inside its open range. The ring then lies on the iso-curve
        // at the mean open parameter of its points.
        const side: ?usize = for (0..2) |side| {
            const on = for (rp.pts) |q| {
                if (try xtCurveParam(iso[side], pk, q, rp.reach) == null) break false;
            } else true;
            if (on) break side;
        } else null;
        if (side) |sd| {
            at[i] = ends[sd];
            curves[i] = iso[sd];
        } else {
            var sum: f64 = 0;
            for (rp.pts) |q| {
                const iv = try bsa.invert(bs, pk, q);
                sum += if (cu) iv.v else iv.u;
            }
            at[i] = sum / @as(f64, @floatFromInt(rp.pts.len));
            curves[i] = try xtIso(a, bs, at[i]);
            for (rp.pts) |q| if (try xtCurveParam(curves[i], pk, q, rp.reach) == null) return "ring_iso";
        }
    }
    for (fins, at[0..fins.len], curves[0..fins.len], 0..) |f0, s, c, i| {
        // The face lies on the side of the ring toward the face's other loop.
        const beside = if (fins.len == 2) at[1 - i] else blk: {
            const q = other orelse return "ring_side";
            const iv = try bsa.invert(bs, pk, q);
            break :blk if (cu) iv.v else iv.u;
        };
        if (s == beside) return "ring_side";
        const d = c.domain();
        var e: [3][3]f64 = undefined;
        for (&e, 0..) |*q, k| q.* = pk.apply(try c.eval(d[0] + (d[1] - d[0]) * @as(f64, @floatFromInt(k)) / 3));
        try points.append(a, e[0]);
        got[i] = .{ .ring = .{ .edge = try xtRingEdge(a, c, pk, points.items.len - 1), .ev = .{ .bcurve = .{ .c = c, .place = pk, .neg = false } }, .fin = f0, .plus = ((s < beside) == cu) != reversed, .share = .bsurface, .q = e[0], .ax = unit3(cross3(sub3(e[1], e[0]), sub3(e[2], e[0]))) } };
    }
    return null;
}

/// The iso-curve of `bs`, closed in one direction, along that direction at parameter `s` of the
/// open direction. Its control points are the open-direction basis sums of the net rows.
fn xtIso(a: Allocator, bs: bsa.Surface, s: f64) !bsa.Curve {
    const cu = bs.closed_u;
    const bc = if (cu) bs.bu else bs.bv;
    const bo = if (cu) bs.bv else bs.bu;
    const h = try a.alloc([4]f64, bc.n);
    const row = try a.alloc([4]f64, bo.n);
    for (h, 0..) |*q, m| {
        for (row, 0..) |*w, o| w.* = bs.h[if (cu) m * bs.bv.n + o else o * bs.bv.n + m];
        q.* = try (bsa.Curve{ .basis = bo, .h = row, .rational = bs.rational, .space = 3 }).evalH(s);
    }
    return .{ .basis = bc, .h = h, .rational = bs.rational, .space = 3 };
}

/// The closed SAB edge along all of `c`, mapped by `pk`, from and to point `v`.
fn xtRingEdge(a: Allocator, c: bsa.Curve, pk: bsa.Place, v: usize) !SabBody.Bedge {
    const cps = try a.alloc([3]f64, c.h.len);
    const ws = try a.alloc(f64, c.h.len);
    for (cps, ws, c.h) |*q, *w, hq| {
        q.* = pk.apply(.{ hq[0] / hq[3], hq[1] / hq[3], hq[2] / hq[3] });
        w.* = hq[3];
    }
    return .{ .v = .{ v, v }, .t = c.domain(), .coedge = 0, .curve = .{ .spline = .{ .degree = c.basis.degree, .knots = c.basis.u, .points = cps, .weights = ws, .face = std.math.maxInt(usize) } } };
}

/// Points along the XT ring edge of `fin`, mapped by `pk`, and the distance within which they
/// lie on the true curve: the chart points of an INTERSECTION, 2 chordal errors plus `tol`
/// from it. Else 33 points and `tol`: of a CIRCLE, of a B_CURVE, or of the SP_CURVE of `fin`
/// on its B_SURFACE `bs` on node `si` when the edge has no curve. Null for any other ring.
fn xtRingPoints(a: Allocator, x: *const Xt, fin: Xt.Node, si: u32, bs: bsa.Surface, pk: bsa.Place, tol: f64) !?struct { pts: []const [3]f64, reach: f64 } {
    const e = x.get(try x.ptrField(fin, xt_f.fin_edge), xt_t.edge) orelse return error.XtBad;
    const pts = try a.alloc([3]f64, 33);
    const c = x.nodes.get(try x.ptrField(e, xt_f.edge_curve)) orelse {
        const tc = x.get(try x.ptrField(fin, xt_f.fin_curve), xt_t.trimmed_curve) orelse return null;
        const spn = x.get(try x.ptrField(tc, xt_f.trimmed_basis), xt_b.sp_curve) orelse return null;
        if (try x.ptrField(spn, xt_b.sp_surface) != si) return null;
        const pc = xtBCurve(a, x, x.get(try x.ptrField(spn, xt_b.sp_b_curve), xt_b.b_curve) orelse return null) catch |err| {
            if (err == error.OutOfMemory) return err;
            return null;
        };
        const t0 = try x.realField(tc, xt_f.trimmed_parm_1);
        const t1 = try x.realField(tc, xt_f.trimmed_parm_2);
        const pr = pc.domain();
        const r = bs.domain();
        for (pts, 0..) |*q, i| {
            const uv = try pc.eval(std.math.clamp(t0 + (t1 - t0) * @as(f64, @floatFromInt(i)) / 32, pr[0], pr[1]));
            q.* = pk.apply(try bs.eval(std.math.clamp(uv[0], r.u0, r.u1), std.math.clamp(uv[1], r.v0, r.v1)));
        }
        return .{ .pts = pts, .reach = tol };
    };
    switch (c.t) {
        xt_b.intersection => {
            const ch = x.get(try x.ptrField(c, xt_b.intersection_chart), xt_b.chart) orelse return error.XtBad;
            const o = try x.fieldAt(ch, xt_b.chart_points);
            if (o + 24 * ch.n > x.b.len) return error.XtBad;
            const chart = try a.alloc([3]f64, ch.n);
            for (chart, 0..) |*q, i| {
                var hv: [3]f64 = undefined;
                for (&hv, 0..) |*w, j| w.* = @bitCast(std.mem.readInt(u64, x.b[o + 24 * i + 8 * j ..][0..8], .big));
                q.* = pk.apply(hv);
            }
            return .{ .pts = chart, .reach = 2 * @max(0, try x.realField(ch, xt_b.chart_chordal_error)) * pk.scale + tol };
        },
        xt_t.circle, xt_t.ellipse => {
            const ctr = try x.vecField(c, xt_f.conic_centre);
            const n = unit3(try x.vecField(c, xt_f.conic_normal));
            const xa = unit3(try x.vecField(c, xt_f.conic_x_axis));
            const ya = cross3(n, xa);
            const r = try x.realField(c, xt_f.conic_major);
            const rb = if (c.t == xt_t.ellipse) try x.realField(c, xt_f.conic_minor) else r;
            for (pts, 0..) |*q, i| {
                const t = 2 * std.math.pi * @as(f64, @floatFromInt(i)) / 32;
                q.* = pk.apply(add3(ctr, add3(scale3(xa, r * @cos(t)), scale3(ya, rb * @sin(t)))));
            }
            return .{ .pts = pts, .reach = tol };
        },
        xt_b.b_curve => {
            const bc = xtBCurve(a, x, c) catch |err| {
                if (err == error.OutOfMemory) return err;
                return null;
            };
            const r = bc.domain();
            for (pts, 0..) |*q, i| q.* = pk.apply(try bc.eval(r[0] + (r[1] - r[0]) * @as(f64, @floatFromInt(i)) / 32));
            return .{ .pts = pts, .reach = tol };
        },
        else => return null,
    }
}

/// The XT types of a body that `readXtSab` has no SAB record for. Each is a cause of decline.
const XtSabTypes = struct {
    intersection_edge: bool = false,
    other_face: bool = false,
    other_edge: bool = false,
};

pub const XtSabRead = union(enum) { body: SabBody, declined: []const u8 };

pub const XtSabBodies = union(enum) { bodies: []const SabBody, declined: []const u8 };

/// The decline label of an error from `readXtSab`: `face_records` for an XT record that
/// does not parse, else the `bsa.reason` name.
pub fn xtSabReason(err: anyerror) []const u8 {
    return switch (err) {
        error.XtBad, error.XtTruncated => "face_records",
        else => bsa.reason(err),
    };
}

/// Read the XT body `x` as one `SabBody` per shell, in export units: `place` times `k`.
///
/// Every face must lie on a PLANE, a CYLINDER, a CONE, a SPHERE, a TORUS or a B_SURFACE. Every edge must lie on a LINE,
/// a CIRCLE, a B_CURVE or an INTERSECTION of those surfaces, directly or as the basis of a
/// TRIMMED_CURVE, or have no curve. Otherwise the body declines with the `XtSabTypes` it
/// holds, joined by commas. Every face must have a loop. The shell of a sheet body has void on
/// both sides, and its boundary edges have one fin in a loop. `readXtShell` reads each shell
/// with faces as its own body, as Vectorworks writes one 3DSOLID per lump of
/// a body. A sheet body of several shells declines as `shells`. Two shells with faces in one
/// region bound a cavity and decline as `shell_region`.
///
/// A fin runs from the vertex of its other fin to its own vertex. The SAB edge runs with its
/// '+' fin and the coedge of the '-' fin is reversed. The SAB face normal is the XT face
/// normal: the surface normal, negated once by a '-' face sense and once by a '-' surface
/// sense. A loop's coedges follow `fin_forward`.
///
/// A B_SURFACE is written on its whole net, as `writeSabSurface` writes a td113. A CYLINDER is
/// written by `xtCylinderFace` and a CONE, SPHERE or TORUS by `xtRevolveFace` as the rational
/// part that holds its edges. `sabLoop` must take
/// either, and its collapsed sides are singular. A fin on a side of the parameter rectangle,
/// its ends at the side's corners within `curved_tol` and its curve within `curved_tol` of the
/// side at 15 points spaced evenly in both parameters, has that side as its pcurve. Every
/// other fin on such a face gets a cubic pcurve from `fitPcurve`.
///
/// A B_CURVE is written reversed when it runs against its edge, so every edge runs along its
/// curve. A B_CURVE edge must end at the curve ends, at the TRIMMED_CURVE parameters, or at
/// curve points found by `xtCurveParam`. A CIRCLE or ELLIPSE edge is the arc of `xtConicArc`. An
/// INTERSECTION edge is the cubic of `fitIntersection` and an edge with no curve the cubic of
/// `xtCurvelessEdge`, both within `sab_fit_tol` mm. An edge with no vertex is the closed curve
/// of `xtRings`.
///
/// A face closed in one direction gets the seam edge of `xtSeamEdge`, and its two loops are
/// joined into one along the seam. A CYLINDER, CONE, SPHERE or TORUS whose loops are all rings
/// is written whole. A SPHERE face of one loop that circles the axis is a cap, and an
/// OFFSET_SURF face is read.
pub fn readXtSab(a: Allocator, x: *const Xt, place: bsa.Place, k: f64) !XtSabBodies {
    var types = XtSabTypes{};
    var faces: std.ArrayList(Xt.Node) = .empty;
    for (x.order.items) |ni| {
        const n = x.nodes.get(ni).?;
        if (n.t == xt_t.face) {
            try faces.append(a, n);
            const sn = x.nodes.get(try x.ptrField(n, xt_f.face_surface)) orelse {
                types.other_face = true;
                continue;
            };
            switch (sn.t) {
                xt_t.plane, xt_b.b_surface, xt_t.swept_surf, xt_t.offset_surf, xt_t.cylinder, xt_t.cone, xt_t.sphere, xt_t.torus => {},
                xt_t.spun_surf => if (try XtRevolve.of(x, sn) == null) {
                    types.other_face = true;
                },
                else => types.other_face = true,
            }
        } else if (n.t == xt_t.edge) {
            // An edge with no curve has an SP_CURVE on each fin.
            var c = x.nodes.get(try x.ptrField(n, xt_f.edge_curve)) orelse continue;
            if (c.t == xt_t.trimmed_curve) c = x.nodes.get(try x.ptrField(c, xt_f.trimmed_basis)) orelse return error.XtBad;
            switch (c.t) {
                xt_t.line, xt_b.b_curve => {},
                xt_b.intersection => {
                    var r = Xt{ .b = x.b, .at = try x.fieldAt(c, xt_b.intersection_surfaces), .layout = &.{} };
                    for ([2]u32{ try r.ptr(), try r.ptr() }) |si| {
                        const st = if (x.nodes.get(si)) |q| q.t else 0;
                        switch (st) {
                            xt_t.plane, xt_b.b_surface, xt_t.cylinder, xt_t.cone, xt_t.sphere, xt_t.torus => {},
                            else => types.intersection_edge = true,
                        }
                    }
                },
                xt_t.circle, xt_t.ellipse => {},
                else => types.other_edge = true,
            }
        }
    }
    var why: std.ArrayList(u8) = .empty;
    inline for (std.meta.fields(XtSabTypes)) |f| if (@field(types, f.name)) {
        if (why.items.len != 0) try why.append(a, ',');
        try why.appendSlice(a, f.name);
    };
    if (why.items.len != 0) return .{ .declined = why.items };
    if (faces.items.len == 0) return .{ .declined = "no_faces" };
    // The faces of each shell, shells in stream order.
    var shells: std.ArrayList(u32) = .empty;
    var shell_faces: std.ArrayList(std.ArrayList(Xt.Node)) = .empty;
    for (faces.items) |f| {
        const si = try x.ptrField(f, xt_f.face_shell);
        const at = std.mem.indexOfScalar(u32, shells.items, si) orelse blk: {
            try shells.append(a, si);
            try shell_faces.append(a, .empty);
            break :blk shells.items.len - 1;
        };
        try shell_faces.items[at].append(a, f);
    }
    if (try xtCrossedShells(x)) {
        var all: std.ArrayList(Xt.Node) = .empty;
        for (shell_faces.items) |fs| try all.appendSlice(a, fs.items);
        var b = switch (try readXtShell(a, x, place, k, all.items, true, true)) {
            .body => |q| q,
            .declined => |d| return .{ .declined = d },
        };
        const lumps = try a.alloc(usize, b.faces.len - 1);
        for (lumps, 1..) |*l, i| l.* = i;
        b.lumps = lumps;
        return .{ .bodies = try a.dupe(SabBody, &.{b}) };
    }
    const regions = try a.alloc(u32, shells.items.len);
    for (shells.items, regions, 0..) |si, *ri, i| {
        const sh = x.get(si, xt_t.shell) orelse return error.XtBad;
        ri.* = try x.ptrField(sh, xt_f.shell_region);
        if (std.mem.indexOfScalar(u32, regions[0..i], ri.*) != null) return .{ .declined = "shell_region" };
    }
    const bodies = try a.alloc(SabBody, shells.items.len);
    for (shell_faces.items, bodies, regions) |fs, *b, ri| {
        const reg = x.get(ri, xt_t.region) orelse return error.XtBad;
        // A shell with void on both sides belongs to a sheet body. Its boundary edges have one fin.
        const sheet = try x.charField(reg, xt_f.region_type) == 'V';
        if (sheet and shells.items.len > 1) return .{ .declined = "shells" };
        var got = try readXtShell(a, x, place, k, fs.items, sheet, false);
        if (sheet and got == .declined and std.mem.eql(u8, got.declined, "edge_ends")) {
            if (try xtUntrimmedSheet(a, x, place, k, fs.items)) |sb| got = .{ .body = sb };
        }
        b.* = switch (got) {
            .body => |q| q,
            .declined => |d| return .{ .declined = d },
        };
    }
    return .{ .bodies = bodies };
}

/// A sheet shell of open `B_SURFACE` faces whose XT edges are boundary sides of their parameter
/// rectangles, when `readXtShell` declined `edge_ends` because the XT topology gave the open
/// `B_CURVE` edges one misplaced vertex (as in `spatial.sweep.pitch`, where two `13 × 2` helical
/// `B_SURFACE` patches have one `VERTEX` 6.5 and 11.3 mm from their ends and no `EDGE` records for
/// the other five rectangle sides). Each face gets the loop of its kept boundary sides (`sabLoop`),
/// and a boundary side shared by two faces becomes one edge with partner coedges.
fn xtUntrimmedSheet(a: Allocator, x: *const Xt, place: bsa.Place, k: f64, faces: []const Xt.Node) !?SabBody {
    const tol = 1e-6 * k;
    var sfs: std.ArrayList(SabSurface) = .empty;
    var out_faces: std.ArrayList(SabBody.Face) = .empty;
    for (faces) |face| {
        const sn = x.get(try x.ptrField(face, xt_f.face_surface), xt_b.b_surface) orelse return null;
        const ns = x.get(try x.ptrField(sn, xt_b.nurbs), xt_b.nurbs_surf) orelse return null;
        const bs = bsa.Surface.init(a, try xtSurfaceFields(a, x, ns)) catch |e| {
            if (e == error.OutOfMemory) return e;
            return null;
        };
        if (bs.closed_u or bs.closed_v) return null;
        const f = switch (try sabSplineFace(a, bs, place, k)) {
            .face => |q| q,
            .declined => return null,
        };
        const sf = f.spline.sf;
        var li = try x.ptrField(face, xt_f.face_loop);
        if (li == 0) return null;
        while (li != 0) {
            const lp = x.get(li, xt_t.loop) orelse return null;
            const fin0 = try x.ptrField(lp, xt_f.loop_fin);
            var fni = fin0;
            var steps: usize = 0;
            while (true) : (steps += 1) {
                if (steps > 4096) return null;
                const fin = x.get(fni, xt_t.fin) orelse return null;
                const e = x.get(try x.ptrField(fin, xt_f.fin_edge), xt_t.edge) orelse return null;
                var c = x.nodes.get(try x.ptrField(e, xt_f.edge_curve)) orelse return null;
                var tc: ?Xt.Node = null;
                if (c.t == xt_t.trimmed_curve) {
                    tc = c;
                    c = x.nodes.get(try x.ptrField(c, xt_f.trimmed_basis)) orelse return null;
                }
                if (c.t != xt_b.b_curve) return null;
                const bc = xtBCurve(a, x, c) catch |err| {
                    if (err == error.OutOfMemory) return err;
                    return null;
                };
                if (tc) |t| {
                    const t0 = try x.realField(t, xt_f.trimmed_parm_1);
                    const t1 = try x.realField(t, xt_f.trimmed_parm_2);
                    const dom = bc.domain();
                    if (@min(t0, t1) - dom[0] > 1e-6 or dom[1] - @max(t0, t1) > 1e-6) return null;
                }
                if (!xtCurveMatchesSide(bc, place, k, sf, tol)) return null;
                fni = try x.ptrField(fin, xt_f.fin_forward);
                if (fni == fin0) break;
            }
            li = try x.ptrField(lp, xt_f.loop_next);
        }
        const fminus = try x.charField(face, xt_f.face_sense) == '-';
        try sfs.append(a, sf);
        try out_faces.append(a, .{ .surface = f, .reversed = fminus != (try x.charField(sn, xt_f.geom_sense) == '-'), .loops = .{ out_faces.items.len, out_faces.items.len + 1 } });
    }
    var loops: std.ArrayList(SabBody.Loop) = .empty;
    var coedges: std.ArrayList(SabBody.Coedge) = .empty;
    var edges: std.ArrayList(SabBody.Bedge) = .empty;
    var points: std.ArrayList([3]f64) = .empty;
    const vertOf = struct {
        pub fn at(al: Allocator, pts: *std.ArrayList([3]f64), p: [3]f64, t: f64) !usize {
            for (pts.items, 0..) |q, i| if (dist3(p, q) <= t) return i;
            try pts.append(al, p);
            return pts.items.len - 1;
        }
    }.at;
    for (sfs.items, 0..) |sf, fi| {
        const lp = sabLoop(sf);
        if (lp.declined != null) return null;
        const range = [2][2]f64{
            .{ sf.knots[0][0], sf.knots[0][sf.knots[0].len - 1] },
            .{ sf.knots[1][0], sf.knots[1][sf.knots[1].len - 1] },
        };
        const first = coedges.items.len;
        for (lp.sides[0..lp.n]) |side| {
            const c = sab_sides[side];
            const n = sf.n[c.dir];
            const pts = try a.alloc([3]f64, n);
            const ws = try a.alloc(f64, n);
            for (pts, ws, 0..) |*p, *wt, m| {
                p.* = sf.points[sf.at(c, m)];
                wt.* = sf.weight(sf.at(c, m));
            }
            const v0 = try vertOf(a, &points, pts[0], tol);
            const v1 = try vertOf(a, &points, pts[n - 1], tol);
            if (v0 == v1) return null;
            const uv = [2][2]f64{
                .{ range[0][@intFromBool(sab_corner_uv[c.from][0])], range[1][@intFromBool(sab_corner_uv[c.from][1])] },
                .{ range[0][@intFromBool(sab_corner_uv[c.to][0])], range[1][@intFromBool(sab_corner_uv[c.to][1])] },
            };
            const ci = coedges.items.len;
            var matched: ?struct { ei: usize, rev: bool } = null;
            for (edges.items, 0..) |ed, ei| {
                const sp = ed.curve.spline;
                if (sp.degree != sf.degree[c.dir] or sp.points.len != n or coedges.items[ed.coedge].partner != null) continue;
                const fwd = for (pts, ws, sp.points, sp.weights) |p0, w0, p1, w1| {
                    if (dist3(p0, p1) > tol or @abs(w0 - w1) > 1e-6) break false;
                } else true;
                const bwd = !fwd and for (0..n) |m| {
                    if (dist3(pts[m], sp.points[n - 1 - m]) > tol or @abs(ws[m] - sp.weights[n - 1 - m]) > 1e-6) break false;
                } else true;
                if (fwd or bwd) {
                    matched = .{ .ei = ei, .rev = if (fwd) c.reversed else !c.reversed };
                    break;
                }
            }
            if (matched) |m| {
                const pci = edges.items[m.ei].coedge;
                coedges.items[pci].partner = ci;
                try coedges.append(a, .{ .partner = pci, .edge = m.ei, .reversed = m.rev, .loop = fi, .pcurve = .{ .line = uv } });
            } else {
                const ei = edges.items.len;
                try edges.append(a, .{
                    .v = .{ v0, v1 },
                    .t = range[c.dir],
                    .coedge = ci,
                    .curve = .{ .spline = .{ .degree = sf.degree[c.dir], .knots = sf.knots[c.dir], .points = pts, .weights = ws, .face = fi } },
                });
                try coedges.append(a, .{ .partner = null, .edge = ei, .reversed = c.reversed, .loop = fi, .pcurve = .{ .line = uv } });
            }
        }
        try loops.append(a, .{ .face = fi, .first = first, .end = coedges.items.len });
    }
    return .{ .faces = out_faces.items, .loops = loops.items, .coedges = coedges.items, .edges = edges.items, .points = points.items };
}

/// True when `bc` has the degree, control points and weights of one of `sf`'s four boundary sides
/// (`sab_sides`), in either direction. `xtUntrimmedSheet` writes the surface's own knot vector and
/// requires a `TRIMMED_CURVE` edge to span the full basis domain, so knots need not be compared.
fn xtCurveMatchesSide(bc: bsa.Curve, place: bsa.Place, k: f64, sf: SabSurface, tol: f64) bool {
    const n = bc.h.len;
    for (sab_sides) |c| {
        if (sf.degree[c.dir] != bc.basis.degree or sf.n[c.dir] != n) continue;
        for ([2]bool{ false, true }) |rev| {
            const ok = for (0..n) |m| {
                const h = bc.h[if (rev) n - 1 - m else m];
                const p = scale3(place.apply(.{ h[0] / h[3], h[1] / h[3], h[2] / h[3] }), k);
                const si = sf.at(c, m);
                if (dist3(p, sf.points[si]) > tol or @abs(h[3] - sf.weight(si)) > 1e-6) break false;
            } else true;
            if (ok) return true;
        }
    }
    return false;
}

/// True when a fin in a loop has its other fin in a loop of a face of another shell.
fn xtCrossedShells(x: *const Xt) !bool {
    for (x.order.items) |ni| {
        const fin = x.nodes.get(ni).?;
        if (fin.t != xt_t.fin) continue;
        const of = x.get(try x.ptrField(fin, xt_f.fin_other), xt_t.fin) orelse continue;
        var sh: [2]u32 = undefined;
        for ([2]Xt.Node{ fin, of }, &sh) |f, *s| {
            const lp = x.get(try x.ptrField(f, xt_f.fin_loop), xt_t.loop) orelse break;
            const face = x.get(try x.ptrField(lp, xt_f.loop_face), xt_t.face) orelse return error.XtBad;
            s.* = try x.ptrField(face, xt_f.face_shell);
        } else if (sh[0] != sh[1]) return true;
    }
    return false;
}

/// `readXtSab` for the faces `faces` of one shell. `sheet` is true for the shell of a sheet body.
/// With `lumps`, each face gets its own edges and vertices and its coedges pair only within the
/// face, as Vectorworks writes a body whose fins pair across shells: one lump per face.
fn readXtShell(a: Allocator, x: *const Xt, place: bsa.Place, k: f64, faces: []const Xt.Node, sheet: bool, lumps: bool) !XtSabRead {
    var any_horn = false;
    const tol = curved_tol * k;
    const pk = bsa.Place{ .scale = place.scale * k, .offset = scale3(place.offset, k) };
    var points: std.ArrayList([3]f64) = .empty;
    var vertex: std.AutoHashMapUnmanaged(u32, usize) = .empty;
    var offsets = XtOffsets{};
    var edges: std.ArrayList(SabBody.Bedge) = .empty;
    var evals: std.ArrayList(EdgeEval) = .empty;
    // The distance of each edge curve from its faces beyond the fit.
    var gaps: std.ArrayList(f64) = .empty;
    // How far each edge's ends may lie off its faces: `xtEdgeGapTol`.
    var end_gaps: std.ArrayList(f64) = .empty;
    var edge_of: std.AutoHashMapUnmanaged(u32, usize) = .empty;
    var out_faces: std.ArrayList(SabBody.Face) = .empty;
    var loops: std.ArrayList(SabBody.Loop) = .empty;
    var coedges: std.ArrayList(SabBody.Coedge) = .empty;
    var coedge_fin: std.ArrayList(Xt.Node) = .empty;
    var fin_coedge: std.AutoHashMapUnmanaged(u32, usize) = .empty;
    var seeds: std.AutoHashMapUnmanaged(usize, f64) = .empty;
    var surfaces: std.ArrayList(?bsa.Surface) = .empty;
    var seams: std.ArrayList(XtSeam) = .empty;
    var tori: std.ArrayList(XtTorus) = .empty;
    // The XT vertex of each pole loop of the current face.
    var poles: std.ArrayList(u32) = .empty;
    const rings = try xtRings(a, x, place, k, faces, &points);
    const vertexAt = struct {
        pub fn at(xx: *const Xt, pl: bsa.Place, kk: f64, al: Allocator, map: *std.AutoHashMapUnmanaged(u32, usize), pts: *std.ArrayList([3]f64), vi: u32) !usize {
            const gop = try map.getOrPut(al, vi);
            if (!gop.found_existing) {
                gop.value_ptr.* = pts.items.len;
                try pts.append(al, scale3(pl.apply(try xtVertexPoint(xx, vi)), kk));
            }
            return gop.value_ptr.*;
        }
    }.at;

    for (faces) |face| {
        if (lumps) {
            edge_of.clearRetainingCapacity();
            vertex.clearRetainingCapacity();
        }
        const sn = x.nodes.get(try x.ptrField(face, xt_f.face_surface)).?;
        const fminus = try x.charField(face, xt_f.face_sense) == '-';
        var f = SabBody.Face{ .surface = undefined, .reversed = fminus != (try x.charField(sn, xt_f.geom_sense) == '-'), .loops = .{ loops.items.len, 0 } };
        if (sn.t == xt_t.plane) {
            f.surface = .{ .plane = .{
                .p = scale3(place.apply(try x.vecField(sn, xt_f.plane_pvec)), k),
                .n = try x.vecField(sn, xt_f.plane_normal),
                .x = try x.vecField(sn, xt_f.plane_x_axis),
            } };
            try surfaces.append(a, null);
        } else if (sn.t == xt_b.b_surface or sn.t == xt_t.swept_surf or sn.t == xt_t.offset_surf) {
            const bs = if (sn.t == xt_t.offset_surf) (offsets.surface(a, x, sn) catch |e| {
                if (e == error.OutOfMemory) return e;
                return .{ .declined = try std.fmt.allocPrint(a, "offset_surf_{s}", .{bsa.reason(e)}) };
            }) orelse return .{ .declined = "offset_surf" } else blk: {
                const fields = if (sn.t == xt_t.swept_surf) try xtSweptFields(a, x, sn, face) else fields: {
                    const ns = x.get(try x.ptrField(sn, xt_b.nurbs), xt_b.nurbs_surf) orelse return error.XtBad;
                    break :fields try xtSurfaceFields(a, x, ns);
                };
                break :blk bsa.Surface.init(a, fields) catch |e| {
                    if (e == error.OutOfMemory) return e;
                    return .{ .declined = try std.fmt.allocPrint(a, "b_surface_{s}", .{bsa.reason(e)}) };
                };
            };
            if (bs.closed_u and bs.closed_v) return .{ .declined = "closed_surface" };
            f.surface = switch (try sabSplineFace(a, bs, place, k)) {
                .face => |q| q,
                .declined => |d| return .{ .declined = d },
            };
            try surfaces.append(a, bs);
        } else {
            // A cylinder, cone, sphere or torus is cut to its edges after they are read.
            try surfaces.append(a, null);
        }
        const fi = out_faces.items.len;
        poles.clearRetainingCapacity();
        var li = try x.ptrField(face, xt_f.face_loop);
        // writeSabBody points a face at the loop record after it, and xtCylinderFace reads
        // the angles of its edges. A whole SPHERE has no loop and gets a seam from pole to pole.
        // So does a whole horn TORUS, its major radius equal to its minor: its profile circle
        // runs from the point where it touches the axis around and back, a seam whose two
        // ends are that one point.
        // A whole ring TORUS, its major radius above its minor, has no seam and no pole: it is
        // cut along the two boundary curves of its net, which meet at one vertex.
        const rev0 = if (li == 0) try XtRevolve.of(x, sn) else null;
        const horn = if (rev0) |q| q.kind == .torus and @abs(q.r - q.b) <= 1e-9 * q.b else false;
        const ring_torus = if (rev0) |q| q.kind == .torus and q.r - q.b > 1e-9 * q.b else false;
        const loopless_sphere = li == 0 and (sn.t == xt_t.sphere or horn);
        if (li == 0 and !loopless_sphere and !ring_torus) return .{ .declined = "face_loop" };
        while (li != 0) {
            if (loops.items.len - f.loops[0] > 4096) return error.XtBad;
            const lp = x.get(li, xt_t.loop) orelse return error.XtBad;
            const first = coedges.items.len;
            const fin0 = try x.ptrField(lp, xt_f.loop_fin);
            // A loop of one fin with no edge is a vertex on the face, such as the pole of a
            // closed B_SURFACE. The SAB face has no loop for it.
            if (x.get(fin0, xt_t.fin)) |fin| if (try x.ptrField(fin, xt_f.fin_edge) == 0 and try x.ptrField(fin, xt_f.fin_forward) == fin0) {
                try poles.append(a, try x.ptrField(fin, xt_f.fin_vertex));
                li = try x.ptrField(lp, xt_f.loop_next);
                continue;
            };
            var fni = fin0;
            while (true) {
                if (coedges.items.len - first > 4096) return error.XtBad;
                const fin = x.get(fni, xt_t.fin) orelse return error.XtBad;
                if ((try fin_coedge.getOrPut(a, fni)).found_existing) return error.XtBad;
                fin_coedge.putAssumeCapacity(fni, coedges.items.len);
                const ei = try x.ptrField(fin, xt_f.fin_edge);
                const ek = edge_of.get(ei) orelse blk: {
                    const e = x.get(ei, xt_t.edge) orelse return error.XtBad;
                    const f0 = x.get(try x.ptrField(e, xt_f.edge_fin), xt_t.fin) orelse return error.XtBad;
                    const s0 = try x.charField(f0, xt_f.fin_sense);
                    var va: u32 = 0;
                    var vb: u32 = 0;
                    if (x.get(try x.ptrField(f0, xt_f.fin_other), xt_t.fin)) |f1| {
                        if (s0 == try x.charField(f1, xt_f.fin_sense)) return .{ .declined = "fin_sense" };
                        va = try x.ptrField(if (s0 == '+') f1 else f0, xt_f.fin_vertex);
                        vb = try x.ptrField(if (s0 == '+') f0 else f1, xt_f.fin_vertex);
                    } else {
                        if (!sheet) return .{ .declined = "open_edge" };
                        // The previous fin in the loop ends where this one starts.
                        const back = x.get(try x.ptrField(f0, xt_f.fin_backward), xt_t.fin) orelse return error.XtBad;
                        const v0 = try x.ptrField(back, xt_f.fin_vertex);
                        const v1 = try x.ptrField(f0, xt_f.fin_vertex);
                        va = if (s0 == '+') v0 else v1;
                        vb = if (s0 == '+') v1 else v0;
                    }
                    if (va == 0 or vb == 0) {
                        // xtRings gives each ring one set of points for all faces.
                        if (lumps) return .{ .declined = "lump_ring" };
                        const ring = switch (rings.get(ei) orelse return .{ .declined = "ring_edge" }) {
                            .declined => |d| return .{ .declined = d },
                            .ring => |q| q,
                        };
                        try edge_of.put(a, ei, edges.items.len);
                        try edges.append(a, ring.edge);
                        try evals.append(a, ring.ev);
                        try gaps.append(a, 0);
                        try end_gaps.append(a, 0);
                        break :blk edges.items.len - 1;
                    }
                    const v = [2]usize{ try vertexAt(x, place, k, a, &vertex, &points, va), try vertexAt(x, place, k, a, &vertex, &points, vb) };
                    const pa = points.items[v[0]];
                    const pb = points.items[v[1]];
                    const curveless = x.nodes.get(try x.ptrField(e, xt_f.edge_curve)) == null;
                    var c = x.nodes.get(try x.ptrField(e, xt_f.edge_curve)) orelse e;
                    var cminus = false;
                    var trim: ?[2]f64 = null;
                    if (c.t == xt_t.trimmed_curve) {
                        cminus = try x.charField(c, xt_f.geom_sense) == '-';
                        trim = .{ try x.realField(c, xt_f.trimmed_parm_1), try x.realField(c, xt_f.trimmed_parm_2) };
                        c = x.nodes.get(try x.ptrField(c, xt_f.trimmed_basis)).?;
                    }
                    if (!curveless) cminus = cminus != (try x.charField(c, xt_f.geom_sense) == '-');
                    var ed = SabBody.Bedge{ .v = v, .t = undefined, .coedge = 0, .curve = undefined };
                    var ev: EdgeEval = undefined;
                    var gap: f64 = 0;
                    // How far the edge's ends may lie off its faces.
                    const end_gap = xtEdgeGapTol(try x.realField(e, xt_f.edge_tolerance), pk.scale, k);
                    if (curveless) edge: {
                        // A document holds edges between a CYLINDER and a B_SURFACE whose CYLINDER
                        // SP_CURVE lies 0.055 mm from the B_SURFACE. The B_SURFACE SP_CURVE lies on both.
                        // solid.shell.surface joins each OFFSET_SURF face to a B_SURFACE 0.017 mm
                        // away, at EDGEs with a tolerance of 0.05 mm.
                        const gap_tol = end_gap;
                        var got = try xtCurvelessEdge(a, x, f0, pk, pa, pb, tol, sab_fit_tol * k, gap_tol, false, &offsets);
                        if (got == .declined and std.mem.eql(u8, got.declined, "sp_curve_gap")) got = try xtCurvelessEdge(a, x, f0, pk, pa, pb, tol, sab_fit_tol * k, gap_tol, true, &offsets);
                        const cf = switch (got) {
                            .declined => |d| return .{ .declined = d },
                            .line => {
                                ed.curve = .{ .line = .{ .p = pa, .d = unit3(sub3(pb, pa)) } };
                                ed.t = .{ 0, dist3(pa, pb) };
                                ev = .{ .line = .{ .p = pa, .d = unit3(sub3(pb, pa)) } };
                                break :edge;
                            },
                            .fit => |q| q,
                        };
                        const bsp = try cf.h.bspline(a);
                        const ws = try a.alloc(f64, bsp.points.len);
                        @memset(ws, 1);
                        ed.curve = .{ .spline = .{ .degree = 3, .knots = bsp.knots, .points = bsp.points, .weights = ws, .face = std.math.maxInt(usize), .fitol = cf.fitol } };
                        ed.t = .{ 0, cf.len };
                        ev = .{ .fit = cf.h };
                        gap = cf.gap;
                    } else if (c.t == xt_b.intersection) {
                        var r = Xt{ .b = x.b, .at = try x.fieldAt(c, xt_b.intersection_surfaces), .layout = &.{} };
                        var fs: [2]FitSurface = undefined;
                        for (&fs) |*q| q.* = xtFitSurface(a, x, x.nodes.get(try r.ptr()).?, pk, &offsets) catch |err| {
                            if (err == error.OutOfMemory) return err;
                            return .{ .declined = try std.fmt.allocPrint(a, "b_surface_{s}", .{bsa.reason(err)}) };
                        };
                        const ch = x.get(try x.ptrField(c, xt_b.intersection_chart), xt_b.chart) orelse return error.XtBad;
                        const o = try x.fieldAt(ch, xt_b.chart_points);
                        if (o + 24 * ch.n > x.b.len) return error.XtBad;
                        const chart = try a.alloc([3]f64, ch.n);
                        for (chart, 0..) |*q, i| {
                            var hv: [3]f64 = undefined;
                            for (&hv, 0..) |*w, j| w.* = @bitCast(std.mem.readInt(u64, x.b[o + 24 * i + 8 * j ..][0..8], .big));
                            q.* = pk.apply(hv);
                        }
                        const reach = 2 * @max(0, try x.realField(ch, xt_b.chart_chordal_error)) * pk.scale + tol;
                        var end_off: f64 = 0;
                        const h = switch (try fitIntersection(a, fs[0], fs[1], chart, pa, pb, reach, sab_fit_tol * k, end_gap, &end_off)) {
                            .declined => |d| return .{ .declined = d },
                            .fit => |h| h,
                        };
                        const bsp = try h.bspline(a);
                        const ws = try a.alloc(f64, bsp.points.len);
                        @memset(ws, 1);
                        const fitol = try fitGap(h, &fs) orelse return .{ .declined = "fit_normal" };
                        ed.curve = .{ .spline = .{ .degree = 3, .knots = bsp.knots, .points = bsp.points, .weights = ws, .face = std.math.maxInt(usize), .fitol = fitol } };
                        ed.t = .{ 0, h.t.items[h.t.items.len - 1] };
                        ev = .{ .fit = h };
                        // fitIntersection checks each segment at three points only. A vertex end
                        // off the faces by more than `tol` moves the curve off them by the measured
                        // fitol. fitGap's floor, sab_fitol, does not widen the gap of other edges.
                        gap = if (end_off > tol) @max(sab_fit_tol * k, fitol) else sab_fit_tol * k;
                    } else if (c.t == xt_t.line) {
                        const lp0 = scale3(place.apply(try x.vecField(c, xt_f.line_pvec)), k);
                        var d = try x.vecField(c, xt_f.line_direction);
                        if (cminus) d = scale3(d, -1);
                        // A vertex may lie off the line by the edge's gap tolerance, as for an edge
                        // with no curve: plugin.combined.01 and .02 hold LINE edges whose vertices lie
                        // 4.5e-3 to 5.2e-3 mm off the line, with no edge tolerance set.
                        const line_tol = @max(tol, end_gap);
                        for ([2][3]f64{ pa, pb }) |q| {
                            const r = sub3(q, lp0);
                            if (len3(sub3(r, scale3(d, dot3(r, d)))) > line_tol) return .{ .declined = "edge_ends" };
                        }
                        const len = dist3(pa, pb);
                        if (!(len > tol) or dot3(sub3(pb, pa), d) <= 0) return .{ .declined = "edge_sense" };
                        ed.curve = .{ .line = .{ .p = pa, .d = unit3(sub3(pb, pa)) } };
                        ed.t = .{ 0, len };
                        ev = .{ .line = .{ .p = pa, .d = unit3(sub3(pb, pa)) } };
                    } else {
                        const circle = c.t == xt_t.circle or c.t == xt_t.ellipse;
                        const bc = (if (circle) xtConicArc(a, x, c, try xtVertexPoint(x, va), try xtVertexPoint(x, vb), va == vb, cminus) else xtBCurve(a, x, c)) catch |err| {
                            if (err == error.OutOfMemory) return err;
                            return .{ .declined = try std.fmt.allocPrint(a, "{s}_{s}", .{ if (c.t == xt_t.ellipse) "ellipse" else if (circle) "circle" else "b_curve", bsa.reason(err) }) };
                        };
                        // The arc runs with the edge over its own parameters.
                        if (circle) {
                            cminus = false;
                            trim = null;
                        }
                        const at = struct {
                            pub fn at(cv: bsa.Curve, pl: bsa.Place, kk: f64, t: f64) ![3]f64 {
                                return scale3(pl.apply(try cv.eval(t)), kk);
                            }
                        }.at;
                        const ends = trim orelse bc.domain();
                        // The candidate parameter nearer the start vertex is the start.
                        const swap = dist3(at(bc, place, k, ends[1]) catch return .{ .declined = "edge_ends" }, pa) < dist3(at(bc, place, k, ends[0]) catch return .{ .declined = "edge_ends" }, pa);
                        var ta = if (swap) ends[1] else ends[0];
                        var tb = if (swap) ends[0] else ends[1];
                        if (dist3(try at(bc, place, k, ta), pa) > tol or dist3(try at(bc, place, k, tb), pb) > tol) {
                            // The edge runs over part of the curve.
                            if (trim != null or bc.basis.u[0] != bc.basis.u[bc.basis.degree]) return .{ .declined = "edge_ends" };
                            if (dist3(try at(bc, place, k, ends[0]), try at(bc, place, k, ends[1])) <= tol) return .{ .declined = "edge_ends" };
                            ta = try xtCurveParam(bc, pk, pa, tol) orelse return .{ .declined = "edge_ends" };
                            tb = try xtCurveParam(bc, pk, pb, tol) orelse return .{ .declined = "edge_ends" };
                        }
                        if ((ta < tb) == cminus) return .{ .declined = "edge_sense" };
                        const u = bc.basis.u;
                        const p = bc.basis.degree;
                        if (u[0] != u[p] or u[u.len - 1] != u[u.len - 1 - p]) return .{ .declined = "unclamped_curve" };
                        const n = bc.h.len;
                        const knots = try a.alloc(f64, u.len);
                        const cps = try a.alloc([3]f64, n);
                        const ws = try a.alloc(f64, n);
                        for (0..n) |i| {
                            const h = bc.h[if (ta < tb) i else n - 1 - i];
                            cps[i] = scale3(place.apply(.{ h[0] / h[3], h[1] / h[3], h[2] / h[3] }), k);
                            ws[i] = h[3];
                        }
                        for (knots, 0..) |*q, i| q.* = if (ta < tb) u[i] else -u[u.len - 1 - i];
                        ed.curve = .{ .spline = .{ .degree = p, .knots = knots, .points = cps, .weights = ws, .face = std.math.maxInt(usize) } };
                        ed.t = if (ta < tb) .{ ta, tb } else .{ -ta, -tb };
                        ev = .{ .bcurve = .{ .c = bc, .place = pk, .neg = ta > tb } };
                    }
                    try edge_of.put(a, ei, edges.items.len);
                    try edges.append(a, ed);
                    try evals.append(a, ev);
                    try gaps.append(a, gap);
                    try end_gaps.append(a, end_gap);
                    break :blk edges.items.len - 1;
                };
                const ed = &edges.items[ek];
                if (ed.curve == .spline and ed.curve.spline.face == std.math.maxInt(usize) and sn.t != xt_t.plane) ed.curve.spline.face = fi;
                // A ring edge runs along its closed face's closed direction.
                const reversed = if (rings.get(ei)) |rg| (if (fni == rg.ring.fin) !rg.ring.plus else rg.ring.plus) else try x.charField(fin, xt_f.fin_sense) == '-';
                try coedges.append(a, .{ .partner = undefined, .edge = ek, .reversed = reversed, .loop = loops.items.len });
                try coedge_fin.append(a, fin);
                fni = try x.ptrField(fin, xt_f.fin_forward);
                if (fni == fin0) break;
            }
            try loops.append(a, .{ .face = fi, .first = first, .end = coedges.items.len });
            li = try x.ptrField(lp, xt_f.loop_next);
        }
        f.loops[1] = loops.items.len;
        // The point of the pole of a SPHERE cap with no pole loop.
        var sphere_pole: ?usize = null;
        var sphere_ends: ?[2]usize = null;
        var wraps = false;
        if (sn.t == xt_t.cylinder) {
            const whole = for (loops.items[f.loops[0]..]) |lp| {
                if (lp.end - lp.first != 1 or !rings.contains(try x.ptrField(coedge_fin.items[lp.first], xt_f.fin_edge))) break false;
            } else true;
            const turned = whole and for (loops.items[f.loops[0]..]) |lp| {
                const fin = coedge_fin.items[lp.first];
                const r = rings.get(try x.ptrField(fin, xt_f.fin_edge)).?;
                if (r == .ring and (r.ring.share == .revolve or r.ring.share == .bsurface) and x.get(r.ring.fin, xt_t.fin).?.off.ptr != fin.off.ptr) break true;
            } else false;
            const ring: ?SabBody.Coedge = if (!whole and f.loops[1] - f.loops[0] == 2) for (loops.items[f.loops[0]..f.loops[1]]) |lp| {
                if (lp.end - lp.first != 1) continue;
                const r = rings.get(try x.ptrField(coedge_fin.items[lp.first], xt_f.fin_edge)) orelse continue;
                if (r == .ring) break coedges.items[lp.first];
            } else null else null;
            const bs = switch (try xtCylinderFace(a, x, sn, pk, loops.items[f.loops[0]..], coedges.items, edges.items, evals.items, whole, turned, ring, &seeds)) {
                .surface => |q| q,
                .declined => |d| return .{ .declined = d },
            };
            f.surface = switch (try sabSplineFace(a, bs, place, k)) {
                .face => |q| q,
                .declined => |d| return .{ .declined = d },
            };
            surfaces.items[fi] = bs;
        } else if (try XtRevolve.of(x, sn)) |sv| {
            const whole = for (loops.items[f.loops[0]..]) |lp| {
                if (lp.end - lp.first != 1 or !rings.contains(try x.ptrField(coedge_fin.items[lp.first], xt_f.fin_edge))) break false;
            } else true;
            const ringed = try sv.onRing(x, face);
            const rv = if (whole or poles.items.len != 0) ringed else try ringed.offPoles(pk, loops.items[f.loops[0]..f.loops[1]], coedges.items, edges.items, evals.items);
            const one = f.loops[1] - f.loops[0] == 1;
            const ring: ?SabBody.Coedge = if (!whole and rv.kind == .cone and f.loops[1] - f.loops[0] == 2) for (loops.items[f.loops[0]..f.loops[1]]) |lp| {
                if (lp.end - lp.first != 1) continue;
                const r = rings.get(try x.ptrField(coedge_fin.items[lp.first], xt_f.fin_edge)) orelse continue;
                if (r == .ring) break coedges.items[lp.first];
            } else null else null;
            const pole: ?[3]f64 = if (poles.items.len == 1)
                try xtVertexPoint(x, poles.items[0])
            else if (rv.kind == .sphere and whole and one and poles.items.len == 0)
                try xtSpherePole(rv, pk, loops.items[f.loops[0]], coedges.items, edges.items, evals.items, f.reversed)
            else if (rv.kind == .sphere and one and poles.items.len == 0)
                try xtSphereLoopPole(rv, pk, tol / pk.scale, loops.items[f.loops[0]], coedges.items, edges.items, evals.items, f.reversed)
            else
                null;
            if (pole != null and poles.items.len == 0) {
                try points.append(a, pk.apply(pole.?));
                sphere_pole = points.items.len - 1;
            }
            if (loopless_sphere and horn) {
                any_horn = true;
                try points.append(a, pk.apply(rv.p));
                sphere_ends = .{ points.items.len - 1, points.items.len - 1 };
            } else if (loopless_sphere) {
                var ends: [2]usize = undefined;
                for (&ends, [2]f64{ -rv.r, rv.r }) |*q, z| {
                    try points.append(a, pk.apply(add3(rv.p, scale3(rv.axis, z))));
                    q.* = points.items.len - 1;
                }
                sphere_ends = ends;
            }
            // The horn torus's profile angle runs from the axis point at -pi to the same point at pi.
            // Both ends of that profile are the one axis point, so the patch also reads as closed
            // across the profile. Those ends are poles, as on a sphere: the profile is open.
            const bs = if (loopless_sphere and horn) hb: {
                var q = try rv.patch(a, 0, 2 * std.math.pi, -std.math.pi, std.math.pi);
                q.closed_v = false;
                break :hb q;
            } else if (loopless_sphere) try rv.patch(a, 0, 2 * std.math.pi, -std.math.pi / 2.0, std.math.pi / 2.0) else if (ring_torus) try rv.patch(a, 0, 2 * std.math.pi, -std.math.pi, std.math.pi) else switch (try xtRevolveFace(a, rv, pk, tol, loops.items[f.loops[0]..], coedges.items, edges.items, evals.items, end_gaps.items, if (whole) f.reversed else null, pole, ring)) {
                .surface => |q| q,
                .declined => |d| return .{ .declined = d },
            };
            f.surface = switch (try sabSplineFace(a, bs, place, k)) {
                .face => |q| q,
                .declined => |d| return .{ .declined = d },
            };
            surfaces.items[fi] = bs;
            wraps = pole != null and !whole;
        }
        // A closed face of one loop of more than one coedge is a patch that the loop bounds,
        // with no seam. A loop of one ring coedge wraps the surface, and so does a SPHERE loop
        // about the axis.
        const patch = f.loops[1] - f.loops[0] == 1 and loops.items[f.loops[0]].end - loops.items[f.loops[0]].first > 1 and !wraps;
        if (ring_torus) {
            const bs = surfaces.items[fi].?;
            if (!bs.closed_u or !bs.closed_v) return .{ .declined = "closed_mismatch" };
            const h0 = bs.h[0];
            try points.append(a, pk.apply(.{ h0[0] / h0[3], h0[1] / h0[3], h0[2] / h0[3] }));
            const vi = points.items.len - 1;
            var tor: XtTorus = .{ .face = fi, .edges = undefined };
            for (&tor.edges, [2]bool{ true, false }) |*te, along_u| {
                const c = try netCurve(a, bs, along_u);
                const cps = try a.alloc([3]f64, c.h.len);
                const ws = try a.alloc(f64, c.h.len);
                for (cps, ws, c.h) |*q, *w, hq| {
                    q.* = pk.apply(.{ hq[0] / hq[3], hq[1] / hq[3], hq[2] / hq[3] });
                    w.* = hq[3];
                }
                te.* = edges.items.len;
                try edges.append(a, .{ .v = .{ vi, vi }, .t = c.domain(), .coedge = 0, .curve = .{ .spline = .{ .degree = c.basis.degree, .knots = c.basis.u, .points = cps, .weights = ws, .face = fi, .closed = true } } });
                try evals.append(a, .{ .bcurve = .{ .c = c, .place = pk, .neg = false } });
                try gaps.append(a, 0);
                try end_gaps.append(a, 0);
            }
            try tori.append(a, tor);
        } else if (surfaces.items[fi] != null and (surfaces.items[fi].?.closed_u or surfaces.items[fi].?.closed_v) and !patch) {
            // writeSabBody needs an edge at every point, so a pole is a point only on a pole seam.
            var pole_pts: [2]usize = undefined;
            const np: usize = if (f.loops[0] == f.loops[1] and (poles.items.len == 2 or sphere_ends != null)) 2 else if (f.loops[1] - f.loops[0] == 1 and (poles.items.len == 1 or sphere_pole != null)) 1 else 0;
            for (pole_pts[0..np], 0..) |*q, i| q.* = if (sphere_ends) |e| e[i] else sphere_pole orelse try vertexAt(x, place, k, a, &vertex, &points, poles.items[i]);
            const sm = switch (try xtSeamEdge(a, surfaces.items[fi].?, pk, fi, f.loops, pole_pts[0..np], loops.items, coedges.items, edges.items, points.items, tol)) {
                .declined => |d| return .{ .declined = d },
                .seam => |q| q,
            };
            try seams.append(a, .{ .face = fi, .loops = sm.loops, .first = sm.first, .edge = edges.items.len, .poles = f.loops[0] == f.loops[1], .cap = np == 1 });
            try edges.append(a, sm.edge);
            try evals.append(a, sm.ev);
            try gaps.append(a, 0);
            try end_gaps.append(a, 0);
        }
        try out_faces.append(a, f);
    }

    for (coedges.items, coedge_fin.items, 0..) |*c, fin, ci| {
        const other = try x.ptrField(fin, xt_f.fin_other);
        c.partner = fin_coedge.get(other);
        if (lumps) if (c.partner) |p| if (loops.items[coedges.items[p].loop].face != loops.items[c.loop].face) {
            c.partner = null;
        };
        if (c.partner == null and !lumps) {
            // A boundary edge of a sheet has a second fin in no loop.
            const of = x.get(other, xt_t.fin);
            if (!sheet or (of != null and try x.ptrField(of.?, xt_f.fin_loop) != 0)) return .{ .declined = "open_edge" };
        }
        if (!c.reversed or c.partner == null) edges.items[c.edge].coedge = ci;
    }
    for (edges.items) |e| if (e.curve == .spline and e.curve.spline.face == std.math.maxInt(usize)) return .{ .declined = "b_curve_on_planes" };

    // The pcurves of the B_SURFACE faces.
    for (loops.items) |lp| {
        const f = out_faces.items[lp.face];
        if (f.surface != .spline) continue;
        const sf = f.surface.spline.sf;
        const bs = surfaces.items[lp.face].?;
        const sl = if (sf.closed[0] or sf.closed[1]) SabLoop{} else sabLoop(sf);
        const range = [2][2]f64{ .{ sf.knots[0][0], sf.knots[0][sf.knots[0].len - 1] }, .{ sf.knots[1][0], sf.knots[1][sf.knots[1].len - 1] } };
        for (coedges.items[lp.first..lp.end], lp.first..) |*c, ci| {
            const e = edges.items[c.edge];
            const pa = points.items[e.v[0]];
            const pb = points.items[e.v[1]];
            c.pcurve = for (sl.sides[0..sl.n]) |side| {
                const sd = sab_sides[side];
                const cf = sf.points[sabCornerAt(sf, sd.from)];
                const ct = sf.points[sabCornerAt(sf, sd.to)];
                const uf = [2]f64{ range[0][@intFromBool(sab_corner_uv[sd.from][0])], range[1][@intFromBool(sab_corner_uv[sd.from][1])] };
                const ut = [2]f64{ range[0][@intFromBool(sab_corner_uv[sd.to][0])], range[1][@intFromBool(sab_corner_uv[sd.to][1])] };
                const uv: [2][2]f64 = if (dist3(pa, cf) <= tol and dist3(pb, ct) <= tol)
                    .{ uf, ut }
                else if (dist3(pa, ct) <= tol and dist3(pb, cf) <= tol)
                    .{ ut, uf }
                else
                    continue;
                const on = for (1..16) |i| {
                    const s = @as(f64, @floatFromInt(i)) / 16;
                    const q = (try evals.items[c.edge].at(e.t[0] + (e.t[1] - e.t[0]) * s))[0];
                    const sp = scale3(place.apply(try bs.eval(uv[0][0] + (uv[1][0] - uv[0][0]) * s, uv[0][1] + (uv[1][1] - uv[0][1]) * s)), k);
                    if (dist3(q, sp) > tol) break false;
                } else true;
                if (on) break .{ .line = uv };
            } else switch (try fitPcurve(a, .{ .spline = .{ .bs = bs, .place = pk } }, evals.items[c.edge], e.t, sab_fit_tol * k + gaps.items[c.edge], if (seeds.get(ci)) |u| .{ u, (range[1][0] + range[1][1]) / 2 } else null)) {
                .declined => |d| return .{ .declined = d },
                .fit => |h| blk: {
                    const bsp = try h.bspline(a);
                    const uvs = try a.alloc([2]f64, bsp.points.len);
                    for (uvs, bsp.points) |*q, w| q.* = .{ w[0], w[1] };
                    const fitol = try pcurveGap(h, .{ .spline = .{ .bs = bs, .place = pk } }, evals.items[c.edge]);
                    break :blk .{ .spline = .{ .knots = bsp.knots, .points = uvs, .fitol = fitol } };
                },
            };
        }
        // A cylinder patch of more than one turn holds a point of its overlap at two (u, v),
        // so each coedge must start where the one before it ends.
        if (seeds.contains(lp.first)) {
            const cs = coedges.items[lp.first..lp.end];
            for (cs, 0..) |c, i| {
                const b = cs[(i + cs.len - 1) % cs.len];
                const s0 = pcurveEnd(c, false).?;
                const e0 = pcurveEnd(b, true).?;
                const dv = try bs.derivs(s0[0], s0[1]);
                const off = std.math.hypot(len3(dv[1]) * (s0[0] - e0[0]), len3(dv[2]) * (s0[1] - e0[1])) * pk.scale;
                if (off > sab_fit_tol * k + @max(gaps.items[c.edge], gaps.items[b.edge])) return .{ .declined = "pcurve_loop" };
            }
        }
    }
    if (seams.items.len == 0 and tori.items.len == 0) return .{ .body = .{ .faces = out_faces.items, .loops = loops.items, .coedges = coedges.items, .edges = edges.items, .points = points.items, .horn = any_horn } };

    // Each closed face gets one loop, as the rosetta loft nurbs.loft.closed has it: its first
    // loop from the seam's start vertex, the seam, its second loop from the seam's end vertex
    // and the seam back. The seam coedges lie at the (u, v) where the loops beside them end.
    var nc: std.ArrayList(SabBody.Coedge) = .empty;
    var nl: std.ArrayList(SabBody.Loop) = .empty;
    const map = try a.alloc(usize, coedges.items.len);
    var seam_up: std.ArrayList(usize) = .empty;
    var next_seam: usize = 0;
    var next_torus: usize = 0;
    var torus_first: std.ArrayList(usize) = .empty;
    for (out_faces.items, 0..) |*f, fi| {
        const l0 = nl.items.len;
        const sm: ?XtSeam = if (next_seam < seams.items.len and seams.items[next_seam].face == fi) seams.items[next_seam] else null;
        if (sm != null) next_seam += 1;
        if (next_torus < tori.items.len and tori.items[next_torus].face == fi) {
            // One loop around the (u, v) rectangle: the u boundary curve at v low, the v boundary
            // curve at u high, then both back at the other ends. It runs counter-clockwise in
            // (u, v), clockwise on a reversed face.
            const tor = tori.items[next_torus];
            next_torus += 1;
            const sf = f.surface.spline.sf;
            const u = [2]f64{ sf.knots[0][0], sf.knots[0][sf.knots[0].len - 1] };
            const v = [2]f64{ sf.knots[1][0], sf.knots[1][sf.knots[1].len - 1] };
            const li = nl.items.len;
            const first = nc.items.len;
            // Each side: the edge, the pcurve along the edge, and whether the loop runs against it.
            const sides = [4]struct { e: usize, l: [2][2]f64, rev: bool }{
                .{ .e = tor.edges[0], .l = .{ .{ u[0], v[0] }, .{ u[1], v[0] } }, .rev = false },
                .{ .e = tor.edges[1], .l = .{ .{ u[1], v[0] }, .{ u[1], v[1] } }, .rev = false },
                .{ .e = tor.edges[0], .l = .{ .{ u[0], v[1] }, .{ u[1], v[1] } }, .rev = true },
                .{ .e = tor.edges[1], .l = .{ .{ u[0], v[0] }, .{ u[0], v[1] } }, .rev = true },
            };
            for (0..4) |m| {
                const sd = sides[if (f.reversed) 3 - m else m];
                try nc.append(a, .{ .partner = null, .edge = sd.e, .reversed = sd.rev != f.reversed, .loop = li, .pcurve = .{ .line = sd.l } });
            }
            try nl.append(a, .{ .face = fi, .first = first, .end = nc.items.len });
            try torus_first.append(a, first);
        }
        if (sm != null and sm.?.poles) {
            // The loop runs counter-clockwise in (u, v), clockwise on a reversed face: up the
            // seam at one end of the closed direction and back down at the other.
            const sf = f.surface.spline.sf;
            const ax: usize = if (sf.closed[0]) 0 else 1;
            const kc = sf.knots[ax];
            const up_low = (ax == 1) != f.reversed;
            const te = edges.items[sm.?.edge].t;
            const li = nl.items.len;
            const first = nc.items.len;
            for (0..2) |side| {
                var line: [2][2]f64 = undefined;
                line[0][ax] = if ((side == 0) == up_low) kc[0] else kc[kc.len - 1];
                line[1][ax] = line[0][ax];
                line[0][1 - ax] = te[0];
                line[1][1 - ax] = te[1];
                if (side == 0) try seam_up.append(a, nc.items.len);
                try nc.append(a, .{ .partner = null, .edge = sm.?.edge, .reversed = side == 1, .loop = li, .pcurve = .{ .line = line } });
            }
            try nl.append(a, .{ .face = fi, .first = first, .end = nc.items.len });
        }
        for (f.loops[0]..f.loops[1]) |l| {
            const li = nl.items.len;
            const first = nc.items.len;
            const q = sm orelse {
                for (loops.items[l].first..loops.items[l].end) |ci| {
                    map[ci] = nc.items.len;
                    var c = coedges.items[ci];
                    c.loop = li;
                    try nc.append(a, c);
                }
                try nl.append(a, .{ .face = fi, .first = first, .end = nc.items.len });
                continue;
            };
            if (q.cap) {
                // The loop runs once around the closed direction, with the seam up to the pole
                // before it or after it and back down at its other end.
                const rs = @intFromBool(q.loops[1] == l);
                if (q.loops[rs] != l) return .{ .declined = "closed_loops" };
                const sf = f.surface.spline.sf;
                const ax: usize = if (sf.closed[0]) 0 else 1;
                const kc = sf.knots[ax];
                const span = kc[kc.len - 1] - kc[0];
                const te = edges.items[q.edge].t;
                const lq = loops.items[l];
                const n = lq.end - lq.first;
                const s0 = pcurveEnd(coedges.items[q.first[rs]], false) orelse return .{ .declined = "closed_pcurve" };
                const s1 = pcurveEnd(coedges.items[lq.first + (q.first[rs] - lq.first + n - 1) % n], true) orelse return .{ .declined = "closed_pcurve" };
                if (@abs(@abs(s1[ax] - s0[ax]) - span) > 1e-6 * span) return .{ .declined = "closed_seam_side" };
                var line: [2][2]f64 = undefined;
                line[0][1 - ax] = te[0];
                line[1][1 - ax] = te[1];
                line[0][ax] = if (rs == 1) s0[ax] else s1[ax];
                line[1][ax] = line[0][ax];
                if (rs == 1) {
                    try seam_up.append(a, nc.items.len);
                    try nc.append(a, .{ .partner = null, .edge = q.edge, .reversed = false, .loop = li, .pcurve = .{ .line = line } });
                }
                for (0..n) |m| {
                    const ci = lq.first + (q.first[rs] - lq.first + m) % n;
                    map[ci] = nc.items.len;
                    var c = coedges.items[ci];
                    c.loop = li;
                    try nc.append(a, c);
                }
                if (rs == 0) {
                    try seam_up.append(a, nc.items.len);
                    try nc.append(a, .{ .partner = null, .edge = q.edge, .reversed = false, .loop = li, .pcurve = .{ .line = line } });
                }
                line[0][ax] = if (rs == 1) s1[ax] else s0[ax];
                line[1][ax] = line[0][ax];
                try nc.append(a, .{ .partner = null, .edge = q.edge, .reversed = true, .loop = li, .pcurve = .{ .line = line } });
                try nl.append(a, .{ .face = fi, .first = first, .end = nc.items.len });
                continue;
            }
            if (l == q.loops[1]) continue;
            if (l != q.loops[0]) return .{ .declined = "closed_loops" };
            const sf = f.surface.spline.sf;
            const ax: usize = if (sf.closed[0]) 0 else 1;
            const kc = sf.knots[ax];
            const te = edges.items[q.edge].t;
            const rc = [2]f64{ kc[0], kc[kc.len - 1] };
            var at_end: [2]f64 = undefined;
            for (0..2) |side| {
                const lq = loops.items[q.loops[side]];
                const n = lq.end - lq.first;
                const from = nc.items.len;
                for (0..n) |m| {
                    const ci = lq.first + (q.first[side] - lq.first + m) % n;
                    map[ci] = nc.items.len;
                    var c = coedges.items[ci];
                    c.loop = li;
                    try nc.append(a, c);
                }
                // Each loop runs once around the closed direction, the second back where the first ended.
                const s0 = pcurveEnd(nc.items[from], false) orelse return .{ .declined = "closed_pcurve" };
                const s1 = pcurveEnd(nc.items[nc.items.len - 1], true) orelse return .{ .declined = "closed_pcurve" };
                const want = if (side == 0) s0[ax] else at_end[0];
                const ok0 = @abs(s0[ax] - want) <= 1e-6 * (rc[1] - rc[0]);
                const ok1 = @abs(@abs(s1[ax] - s0[ax]) - (rc[1] - rc[0])) <= 1e-6 * (rc[1] - rc[0]);
                if (!ok0 or !ok1) return .{ .declined = "closed_seam_side" };
                at_end[side] = s1[ax];
                var line: [2][2]f64 = undefined;
                line[0][ax] = s1[ax];
                line[1][ax] = s1[ax];
                line[0][1 - ax] = te[0];
                line[1][1 - ax] = te[1];
                if (side == 0) try seam_up.append(a, nc.items.len);
                try nc.append(a, .{ .partner = null, .edge = q.edge, .reversed = side == 1, .loop = li, .pcurve = .{ .line = line } });
            }
            try nl.append(a, .{ .face = fi, .first = first, .end = nc.items.len });
        }
        f.loops = .{ l0, nl.items.len };
    }
    for (nc.items) |*c| if (c.partner) |p| {
        c.partner = map[p];
    };
    // A seam edge takes its coedge below. A body of pole seams only has no other coedge.
    for (edges.items) |*e| if (e.coedge < map.len) {
        e.coedge = map[e.coedge];
    };
    // A torus loop's coedges m and m + 2 lie on one edge.
    for (torus_first.items) |first| for (0..4) |m| {
        nc.items[first + m].partner = first + (m + 2) % 4;
        const e = &edges.items[nc.items[first + m].edge];
        if (!nc.items[first + m].reversed) e.coedge = first + m;
    };
    for (seam_up.items, seams.items) |up, q| {
        const down = for (nc.items[up + 1 ..], up + 1..) |c, ci| {
            if (c.edge == q.edge) break ci;
        } else unreachable;
        nc.items[up].partner = down;
        nc.items[down].partner = up;
        edges.items[q.edge].coedge = up;
    }
    return .{ .body = .{ .faces = out_faces.items, .loops = nl.items, .coedges = nc.items, .edges = edges.items, .points = points.items, .horn = any_horn } };
}

/// A seam of a closed face: the face, its two loops, the coedge of each loop that
/// starts at the seam, and the seam edge.
/// A face of no loops and two poles has a seam from pole to pole, and `poles` set. A face of
/// one loop and one pole has a seam from the loop to the pole, and `cap` set.
const XtSeam = struct { face: usize, loops: [2]usize, first: [2]usize, edge: usize, poles: bool = false, cap: bool = false };

/// A whole ring TORUS face and its two seam edges: the u boundary curve of its net, then the v one.
const XtTorus = struct { face: usize, edges: [2]usize };

/// The boundary curve of the net of `bs` at the low end of v when `along_u` is set, else at
/// the low end of u.
fn netCurve(a: Allocator, bs: bsa.Surface, along_u: bool) !bsa.Curve {
    const basis = if (along_u) bs.bu else bs.bv;
    const h = try a.alloc([4]f64, basis.n);
    for (h, 0..) |*q, m| q.* = bs.h[if (along_u) m * bs.bv.n else m];
    return .{ .basis = basis, .h = h, .rational = bs.rational, .space = 3 };
}

/// The (u, v) at the start of coedge `c`, or at its end when `end` is set, from its pcurve.
pub fn pcurveEnd(c: SabBody.Coedge, end: bool) ?[2]f64 {
    // A reversed coedge runs against its edge and pcurve.
    const last = end != c.reversed;
    return switch (c.pcurve orelse return null) {
        .line => |l| l[@intFromBool(last)],
        .spline => |sp| sp.points[if (last) sp.points.len - 1 else 0],
    };
}

/// The seam edge of spline face `fi` with loops `face_loops`, on `bs` closed in one direction:
/// the boundary curve of the net at the low end of the closed direction, in export units by
/// `pk`. The face must have two loops, and each loop a coedge whose start vertex lies within
/// `tol` of that curve. The edge runs between those two vertices. A face of no loops must have
/// two `poles` on that curve, and the edge runs between them. A face of one loop and one pole
/// has the pole in place of its second loop.
fn xtSeamEdge(a: Allocator, bs: bsa.Surface, pk: bsa.Place, fi: usize, face_loops: [2]usize, poles: []const usize, loops: []const SabBody.Loop, coedges: []const SabBody.Coedge, edges: []const SabBody.Bedge, points: []const [3]f64, tol: f64) !union(enum) { seam: struct { loops: [2]usize, first: [2]usize, edge: SabBody.Bedge, ev: EdgeEval }, declined: []const u8 } {
    const at_poles = face_loops[1] == face_loops[0] and poles.len == 2;
    const cap = face_loops[1] - face_loops[0] == 1 and poles.len == 1;
    if (face_loops[1] - face_loops[0] != 2 and !at_poles and !cap) return .{ .declined = "closed_loops" };
    // The seam runs along the open direction.
    const along_u = bs.closed_v;
    const basis = if (along_u) bs.bu else bs.bv;
    const h = try a.alloc([4]f64, basis.n);
    for (h, 0..) |*q, m| q.* = bs.h[if (along_u) m * bs.bv.n else m];
    const c = bsa.Curve{ .basis = basis, .h = h, .rational = bs.rational, .space = 3 };
    const r = c.domain();
    var lps: [2]usize = undefined;
    var first: [2]usize = undefined;
    var v: [2]usize = undefined;
    var t: [2]f64 = undefined;
    for (0..2) |side| {
        if (at_poles or (cap and side == 1)) {
            const vi = poles[if (cap) 0 else side];
            const p = points[vi];
            // The second pole tries the far end first: a horn torus's two poles are one point,
            // at both ends of its seam.
            t[side] = if (side == 1 and dist3(p, pk.apply(try c.eval(r[1]))) <= tol) r[1] else if (dist3(p, pk.apply(try c.eval(r[0]))) <= tol) r[0] else if (dist3(p, pk.apply(try c.eval(r[1]))) <= tol) r[1] else try xtCurveParam(c, pk, p, tol) orelse return .{ .declined = "closed_seam" };
            lps[side] = std.math.maxInt(usize);
            first[side] = std.math.maxInt(usize);
            v[side] = vi;
            continue;
        }
        const l = face_loops[0] + side;
        first[side] = for (loops[l].first..loops[l].end) |ci| {
            const cd = coedges[ci];
            const p = points[edges[cd.edge].v[@intFromBool(cd.reversed)]];
            // The net ends stay exact.
            t[side] = if (dist3(p, pk.apply(try c.eval(r[0]))) <= tol) r[0] else if (dist3(p, pk.apply(try c.eval(r[1]))) <= tol) r[1] else try xtCurveParam(c, pk, p, tol) orelse continue;
            break ci;
        } else return .{ .declined = "closed_seam" };
        lps[side] = l;
        v[side] = edges[coedges[first[side]].edge].v[@intFromBool(coedges[first[side]].reversed)];
    }
    if (t[0] == t[1]) return .{ .declined = "closed_seam" };
    if (t[0] > t[1]) {
        std.mem.swap(usize, &lps[0], &lps[1]);
        std.mem.swap(usize, &first[0], &first[1]);
        std.mem.swap(usize, &v[0], &v[1]);
        std.mem.swap(f64, &t[0], &t[1]);
    }
    const cps = try a.alloc([3]f64, h.len);
    const ws = try a.alloc(f64, h.len);
    for (cps, ws, h) |*q, *w, hq| {
        q.* = pk.apply(.{ hq[0] / hq[3], hq[1] / hq[3], hq[2] / hq[3] });
        w.* = hq[3];
    }
    return .{ .seam = .{
        .loops = lps,
        .first = first,
        .edge = .{ .v = v, .t = t, .coedge = 0, .curve = .{ .spline = .{ .degree = basis.degree, .knots = basis.u, .points = cps, .weights = ws, .face = fi } } },
        .ev = .{ .bcurve = .{ .c = c, .place = pk, .neg = false } },
    } };
}

/// Mesh every B-surface face of the CSG result below the owner at `off` with `bspline.zig`,
/// scaled by `k`. Returns null when the result or its XT body is unreadable. `bsurfAssoc`
/// gives each EDGE its section 13 record once per owner. When it fails, every B-surface face
/// refuses with its error. `bsurfAssocFace` checks the loops within `curved_tol`. The mesh
/// lies within `tol` mm of the surface, by the bound that `Mesh.bound` names. `left`
/// holds the document point budget. Each mesh takes its point count from it. `first` stops
/// after the first face that meshes, for a caller that only asks whether one does.
pub fn readBSurfaces(gpa: Allocator, stream: []const u8, tree: *const Tree, off: usize, k: f64, tol: f64, left: *usize, first: bool) !?BSurfRead {
    var arena_state = std.heap.ArenaAllocator.init(gpa);
    defer arena_state.deinit();
    const a = arena_state.allocator();
    const cx = try csgXt(a, stream, tree, off) orelse return null;
    const x = cx.x;
    const place = cx.place;
    const wire = cx.wire;
    const recs = cx.recs;
    var out = BSurfRead{};
    errdefer out.deinit(gpa);
    var assoc_err: ?anyerror = null;
    var assoc: ?BSurfAssoc = bsurfAssoc(gpa, a, &x, place, wire, recs) catch |e| blk: {
        if (e == error.OutOfMemory) return e;
        assoc_err = e;
        break :blk null;
    };
    defer if (assoc) |*b| b.body.deinit(gpa);
    var owner_left: usize = bsurf_owner_points;
    for (x.order.items) |ni| {
        const face = x.nodes.get(ni).?;
        if (face.t != xt_t.face) continue;
        const sn = x.get(x.ptrField(face, xt_f.face_surface) catch continue, xt_b.b_surface) orelse {
            out.other += 1;
            continue;
        };
        try out.faces.append(gpa, .{ .face = ni });
        const f = &out.faces.items[out.faces.items.len - 1];
        const limit, const budget = bsurfLimit(owner_left, left.*);
        const got: anyerror!void = if (assoc) |*b| bsurfAssocFace(gpa, a, &x, place, b, face, sn, k, tol, limit, f) else assoc_err.?;
        got catch |e| {
            if (e == error.OutOfMemory) return e;
            if (e == error.ToleranceNotReached or e == error.TooManyPoints) {
                f.budget = budget;
                f.limit = limit;
                continue;
            }
            f.why = switch (e) {
                error.XtBad, error.XtTruncated => "face_records",
                error.CutPlanes => "cut_planes",
                else => bsa.reason(e),
            };
            f.category = switch (e) {
                error.XtBad, error.XtTruncated, error.CutPlanes => .missing_topology,
                else => bsa.category(e),
            };
        };
        if (f.mesh) |m| {
            owner_left -|= m.pts.len;
            left.* -|= m.pts.len;
            if (first) break;
        }
    }
    if (sweepFrame(stream, tree, off, k)) |sf| for (out.faces.items) |f| if (f.mesh) |m| for (m.pts) |*p| {
        p.* = sf.pt(p.*);
    };
    return out;
}

/// The `bspline_assoc` record association of one CSG result. `readBSurfaces` builds it once
/// per owner. `edge` maps each EDGE node to its index in `body.edges`.
const BSurfAssoc = struct {
    body: b_assoc.Body,
    edge: std.AutoHashMapUnmanaged(u32, u32),
};

/// A surface of an INTERSECTION edge in document coordinates. A surface that fails to read is
/// `other`, which the fit skips.
fn assocSurf(a: Allocator, x: *const Xt, place: bsa.Place, si: u32) !b_assoc.Surf {
    if (x.get(si, xt_t.plane)) |pn| return .{ .plane = .{ .p = place.apply(try x.vecField(pn, xt_f.plane_pvec)), .n = try x.vecField(pn, xt_f.plane_normal) } };
    const sn = x.get(si, xt_b.b_surface) orelse return .other;
    const ns = x.get(try x.ptrField(sn, xt_b.nurbs), xt_b.nurbs_surf) orelse return .other;
    const fields = xtSurfaceFields(a, x, ns) catch |e| if (e == error.OutOfMemory) return e else return .other;
    return .{ .b_surface = bsa.Surface.init(a, fields) catch |e| if (e == error.OutOfMemory) return e else return .other };
}

/// The `bspline_assoc.Edge` of EDGE `e`. A TRIMMED_CURVE gives its basis, with the basis sense
/// flipped by a '-' TRIMMED_CURVE sense. A B_CURVE that `bspline.Curve.init` refuses and an
/// INTERSECTION whose CHART holds fewer than 2 points are `unsupported`. A null EDGE tolerance
/// reads as -3.1416e13 and gives null. `ends` holds the vertices of the EDGE fin and its other
/// fin.
fn assocEdge(a: Allocator, x: *const Xt, place: bsa.Place, e: Xt.Node) !b_assoc.Edge {
    var ed = b_assoc.Edge{ .geom = .none };
    if (x.nodes.get(try x.ptrField(e, xt_f.edge_curve))) |c0| {
        var c = c0;
        var minus = false;
        if (c.t == xt_t.trimmed_curve) {
            minus = try x.charField(c, xt_f.geom_sense) == '-';
            c = x.nodes.get(try x.ptrField(c, xt_f.trimmed_basis)) orelse return error.XtBad;
        }
        ed.sense = if ((try x.charField(c, xt_f.geom_sense) == '-') != minus) '-' else '+';
        ed.geom = switch (c.t) {
            xt_t.line => .{ .line = .{ .p = place.apply(try x.vecField(c, xt_f.line_pvec)), .d = try x.vecField(c, xt_f.line_direction) } },
            xt_t.circle, xt_t.ellipse => blk: {
                const r = try x.realField(c, xt_f.conic_major);
                break :blk .{ .conic = .{
                    .c = place.apply(try x.vecField(c, xt_f.conic_centre)),
                    .n = try x.vecField(c, xt_f.conic_normal),
                    .x = try x.vecField(c, xt_f.conic_x_axis),
                    .a = r * place.scale,
                    .b = if (c.t == xt_t.ellipse) try x.realField(c, xt_f.conic_minor) * place.scale else r * place.scale,
                } };
            },
            xt_b.b_curve => if (xtBCurve(a, x, c)) |bc| .{ .b_curve = bc } else |err| if (err == error.OutOfMemory) return err else .{ .unsupported = c.t },
            xt_b.intersection => blk: {
                var r = Xt{ .b = x.b, .at = try x.fieldAt(c, xt_b.intersection_surfaces), .layout = &.{} };
                const si = [2]u32{ try r.ptr(), try r.ptr() };
                // INTERSECTION field 8 is the CHART (type 40). CHART field 2 is the point count,
                // field 3 the chordal error and field 6 the points.
                const ch = x.get(try x.ptrField(c, 8), 40) orelse break :blk .{ .unsupported = c.t };
                const o = try x.fieldAt(ch, 6);
                const n: usize = @intCast(@max(0, std.mem.readInt(i32, x.b[try x.fieldAt(ch, 2)..][0..4], .big)));
                if (n < 2 or o + 24 * n > x.b.len) break :blk .{ .unsupported = c.t };
                const pts = try a.alloc([3]f64, n);
                for (pts, 0..) |*p, i| {
                    var v: [3]f64 = undefined;
                    for (&v, 0..) |*q, j| q.* = @bitCast(std.mem.readInt(u64, x.b[o + 24 * i + 8 * j ..][0..8], .big));
                    p.* = place.apply(v);
                }
                break :blk .{ .intersection = .{ .chart = pts, .chordal = try x.realField(ch, 3) * place.scale, .surfaces = .{ try assocSurf(a, x, place, si[0]), try assocSurf(a, x, place, si[1]) } } };
            },
            else => .{ .unsupported = c.t },
        };
    }
    const tol = try x.realField(e, 2);
    if (tol > 0) ed.tol = tol * place.scale;
    const f0 = x.get(try x.ptrField(e, xt_f.edge_fin), xt_t.fin) orelse return error.XtBad;
    const f1 = x.get(try x.ptrField(f0, xt_f.fin_other), xt_t.fin) orelse return error.XtBad;
    const v0 = try x.ptrField(f0, xt_f.fin_vertex);
    const v1 = try x.ptrField(f1, xt_f.fin_vertex);
    if (v0 != 0) ed.ends = .{ place.apply(try xtVertexPoint(x, v0)), place.apply(try xtVertexPoint(x, v1)) };
    return ed;
}

/// The record association of the XT body `x`. Each section 13 record becomes its points. A
/// record that runs past section 0 is empty. Each EDGE in stream order becomes one
/// `bspline_assoc.Edge`. An EDGE that fails to read keeps its index with a null curve, so its
/// fins refuse as `trim_null_curve`.
fn bsurfAssoc(gpa: Allocator, a: Allocator, x: *const Xt, place: bsa.Place, wire: []const u8, recs: []const u8) !BSurfAssoc {
    const npts = wire.len / 24;
    const rp = try a.alloc([]const [3]f64, recs.len / 6);
    for (rp, 0..) |*r, i| {
        const n: usize = std.mem.readInt(u16, recs[6 * i ..][0..2], .little);
        const first: usize = std.mem.readInt(u32, recs[6 * i + 2 ..][0..4], .little);
        if (first + n > npts) {
            r.* = &.{};
            continue;
        }
        const pts = try a.alloc([3]f64, n);
        for (pts, 0..) |*p, j| p.* = wirePt(wire, first + j);
        r.* = pts;
    }
    var edges: std.ArrayList(b_assoc.Edge) = .empty;
    var by_node: std.AutoHashMapUnmanaged(u32, u32) = .empty;
    for (x.order.items) |ni| {
        const e = x.nodes.get(ni).?;
        if (e.t != xt_t.edge) continue;
        const ed = assocEdge(a, x, place, e) catch |err| if (err == error.OutOfMemory) return err else b_assoc.Edge{ .geom = .none };
        try by_node.put(a, ni, @intCast(edges.items.len));
        try edges.append(a, ed);
    }
    return .{ .body = try b_assoc.Body.init(gpa, place, rp, edges.items, curved_tol), .edge = by_node };
}

/// Mesh B-surface face `face` with the record association `assoc`. The fins run in `fin_forward` order. An
/// open fin runs from the vertex of the `fin_backward` fin to its own vertex. A ring fin has no
/// vertices. `Body.face` gives the loops or the first refusal in walk order. A face with one
/// INTERSECTION cut PLANE goes to `planeTrim`. A face with two or more refuses as
/// `cut_planes`. `faceDomainIn` and `meshDomain` follow.
fn bsurfAssocFace(gpa: Allocator, a: Allocator, x: *const Xt, place: bsa.Place, assoc: *const BSurfAssoc, face: Xt.Node, sn: Xt.Node, k: f64, tol: f64, limit: usize, f: *BSurfFace) !void {
    const ns = x.get(try x.ptrField(sn, xt_b.nurbs), xt_b.nurbs_surf) orelse return error.XtBad;
    const s = try bsa.Surface.init(a, try xtSurfaceFields(a, x, ns));
    var loops: std.ArrayList([]const b_assoc.Fin) = .empty;
    var cuts: std.ArrayList(u32) = .empty;
    var li = try x.ptrField(face, xt_f.face_loop);
    while (li != 0) {
        if (loops.items.len > 64) return error.XtBad;
        const lp = x.get(li, xt_t.loop) orelse return error.XtBad;
        var fins: std.ArrayList(b_assoc.Fin) = .empty;
        const fin0 = try x.ptrField(lp, xt_f.loop_fin);
        var fi = fin0;
        while (true) {
            if (fins.items.len > 4096) return error.XtBad;
            const fin = x.get(fi, xt_t.fin) orelse return error.XtBad;
            const prev = x.get(try x.ptrField(fin, xt_b.fin_backward), xt_t.fin) orelse return error.XtBad;
            const ei = try x.ptrField(fin, xt_f.fin_edge);
            const ek = assoc.edge.get(ei) orelse return error.XtBad;
            if (x.nodes.get(try x.ptrField(x.nodes.get(ei).?, xt_f.edge_curve))) |cn| if (cn.t == xt_b.intersection) {
                var r = Xt{ .b = x.b, .at = try x.fieldAt(cn, xt_b.intersection_surfaces), .layout = &.{} };
                for ([2]u32{ try r.ptr(), try r.ptr() }) |pi| {
                    if (x.get(pi, xt_t.plane) == null) continue;
                    if (std.mem.indexOfScalar(u32, cuts.items, pi) == null) try cuts.append(a, pi);
                }
            };
            var bf = b_assoc.Fin{ .edge = ek, .sense = try x.charField(fin, xt_f.fin_sense) };
            const v1 = try x.ptrField(fin, xt_f.fin_vertex);
            if (v1 != 0) {
                bf.from = place.apply(try xtVertexPoint(x, try x.ptrField(prev, xt_f.fin_vertex)));
                bf.to = place.apply(try xtVertexPoint(x, v1));
            }
            try fins.append(a, bf);
            fi = try x.ptrField(fin, xt_f.fin_forward);
            if (fi == fin0) break;
        }
        try loops.append(a, fins.items);
        li = try x.ptrField(lp, xt_f.loop_next);
    }
    const af = try assoc.body.face(gpa, loops.items, s);
    defer af.deinit(gpa);
    if (af.refusal) |e| return e;
    if (cuts.items.len > 1) return error.CutPlanes;
    var cut: ?bsa.Plane = null;
    if (cuts.items.len == 1) {
        const pn = x.get(cuts.items[0], xt_t.plane).?;
        cut = .{ .p = place.apply(try x.vecField(pn, xt_f.plane_pvec)), .n = try x.vecField(pn, xt_f.plane_normal) };
    }
    const pl = try a.alloc([]const [3]f64, af.loops.len);
    for (pl, af.loops) |*d, l| d.* = l;
    var why: bsa.Refusal = .{};
    const d = try bsa.faceDomainIn(gpa, s, place, pl, cut, curved_tol, &why);
    const flip = (try x.charField(face, xt_f.face_sense) == '-') != (try x.charField(sn, xt_b.sense) == '-');
    const m = try s.meshDomain(gpa, place, d, .{ .tol = tol, .flip = flip, .max_points = limit });
    for (m.pts) |*p| for (p) |*c| {
        c.* *= k;
    };
    f.mesh = m;
}

/// The most vertices and faces of one DXF polyface mesh. Groups 71 and 72 are 16-bit.
pub const polyface_max = 32767;

/// The distance in mm from its Newell plane that a vertex of a td40 face of more than 4
/// indices may have, for `mesh.polyface` to split the face into polyface triangles. A td40
/// with a face beyond it, or with more than `polyface_max` vertices or faces, is a MESH.
pub const mesh_polyface_tol = 0.01;

/// The tolerance in mm of the B-surface, NURBS and XT face meshes with `--vw-acis=0`, where
/// Vectorworks writes such faces as 3DFACEs that sag 0.04 to 0.1 mm. The default and match
/// exports keep `bsurf_mesh_tol` and `mesh_polyface_tol`.
pub const acis_off_face_tol = 0.1;

/// Write triangles `tris` over `pts` as polyface mesh POLYLINEs of at most `polyface_max`
/// vertices and faces each. Returns the POLYLINE count. With `ctx.acis` false it writes one
/// 3DFACE per triangle and returns their count. A triangle repeats its third corner, as in the
/// nurbs.loft.closed acis-off reference. An edge that two triangles of `tris` share is hidden:
/// bit 1 for corners 1-2, bit 2 for corners 2-3, bit 8 for corners 3-1. The reference also
/// hides edge 3-1 of every triangle, shared or not, so its group 70 runs from 8 to 11.
pub fn writePolyface(w: anytype, ctx: *const DefWalk, pts: []const [3]f64, tris: []const [3]u32, lw: i16, pen: ?Pen, owner: u32) !usize {
    if (!ctx.acis) {
        var p = pen;
        if (p) |*q| if (q.rgb) |rgb| {
            q.aci = nearestAci(rgb);
        };
        var uses: std.AutoHashMapUnmanaged([2]u32, u8) = .empty;
        defer uses.deinit(ctx.gpa);
        for (tris) |tr| for (0..3) |j| {
            const g = try uses.getOrPut(ctx.gpa, .{ @min(tr[j], tr[(j + 1) % 3]), @max(tr[j], tr[(j + 1) % 3]) });
            g.value_ptr.* = if (g.found_existing) 2 else 1;
        };
        for (tris) |tr| {
            var hidden: u8 = 0;
            for (0..3, [3]u8{ 1, 2, 8 }) |j, bit| {
                if (uses.get(.{ @min(tr[j], tr[(j + 1) % 3]), @max(tr[j], tr[(j + 1) % 3]) }).? == 2) hidden |= bit;
            }
            try write3dFace(w, ctx, .{ pts[tr[0]], pts[tr[1]], pts[tr[2]], pts[tr[2]] }, hidden, lw, p, owner);
            for (tr) |vi| {
                grow3(ctx, pts[vi]);
                try extAdd(ctx.ext, .{ .pt = pts[vi] });
            }
        }
        return tris.len;
    }
    const gpa = ctx.gpa;
    var local: std.AutoArrayHashMapUnmanaged(u32, void) = .empty;
    defer local.deinit(gpa);
    var written: usize = 0;
    var at: usize = 0;
    while (at < tris.len) {
        local.clearRetainingCapacity();
        var end = at;
        while (end < tris.len and end - at < polyface_max and local.count() + 3 <= polyface_max) : (end += 1) {
            for (tris[end]) |v| try local.put(gpa, v, {});
        }
        const ph = ctx.gen.take();
        try w.print("0\nPOLYLINE\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\n{s}\n", .{ ph, owner, ctx.layer });
        try writeStyle(w, lw, pen, ctx.match);
        // Flag 64 is a polyface mesh.
        try w.print("100\nAcDbPolyFaceMesh\n66\n1\n10\n0.0\n20\n0.0\n30\n0.0\n70\n64\n71\n{d}\n72\n{d}\n", .{ local.count(), end - at });
        for (local.keys()) |vi| {
            const q = pts[vi];
            try w.print("0\nVERTEX\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\n{s}\n100\nAcDbVertex\n100\nAcDbPolyFaceMeshVertex\n10\n{d:.6}\n20\n{d:.6}\n30\n{d:.6}\n70\n192\n", .{ ctx.gen.take(), ph, ctx.layer, q[0], q[1], q[2] });
            grow3(ctx, q);
            try extAdd(ctx.ext, .{ .pt = q });
        }
        for (tris[at..end]) |tr| {
            // Flag 128 is a face record. Groups 71 to 73 are 1-based vertex indices.
            try w.print("0\nVERTEX\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\n{s}\n100\nAcDbFaceRecord\n10\n0.0\n20\n0.0\n30\n0.0\n70\n128\n71\n{d}\n72\n{d}\n73\n{d}\n", .{ ctx.gen.take(), ph, ctx.layer, local.getIndex(tr[0]).? + 1, local.getIndex(tr[1]).? + 1, local.getIndex(tr[2]).? + 1 });
        }
        try w.print("0\nSEQEND\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\n{s}\n", .{ ctx.gen.take(), ph, ctx.layer });
        written += 1;
        at = end;
    }
    return written;
}

/// The most section 0 points `readXtCurvedShells` reads for one result. The largest
/// PLANE and CYLINDER result measured has fewer than 10000.
pub const curved_max_points = 200_000;

/// The free edges with two equal records that `readXtCurvedShells` tries both ways. A
/// shell with more such edges takes the first record of each and declines on a failed check.
const curved_max_ties = 4;

/// Distance in mm from an XT curve or surface that a cached point may have.
const curved_tol = 1e-3;

/// The `detail` of a `faceted_solid` row. `readXtCurvedShells` triangulates a CYLINDER face
/// between the section 13 edge points that Vectorworks cached. Each point lies within
/// `curved_tol` of the XT surface. The distance of a triangle interior from the surface is
/// not measured. The `b_surface` meshes of `src/bspline.zig` sample their faces to a stated
/// tolerance.
pub const curved_facets_detail = "curved_faces_tessellated: facets through Vectorworks cached edge points, deviation=unknown";

/// One XT edge with its section 13 polyline as shell vertex indices, in record order.
const CurvedEdge = struct {
    ids: []usize,
    /// No vertex: `ids` is the closed ring with its closing point dropped.
    ring: bool,
    line: bool,
    /// An INTERSECTION, a B_CURVE or a tolerant edge. Its record is matched by its end
    /// vertices and the surfaces of its faces. A 2-point record makes it a line.
    free: bool = false,
    /// For a CIRCLE or an ELLIPSE: whether the record runs counter-clockwise about the
    /// curve normal, and whether the curve's direction is counter-clockwise.
    record_ccw: bool = false,
    curve_ccw: bool = false,
};

/// Read the shells of an XT body whose faces are PLANE or CYLINDER. An edge is a LINE, a
/// CIRCLE or an ELLIPSE, directly or as the basis of a TRIMMED_CURVE, or a free edge. A free
/// edge has another curve, such as an INTERSECTION or a B_CURVE, or no curve. Its record
/// points must lie within `curved_tol` of the surfaces of both its faces, and the longest
/// such record wins. A free edge without two distinct vertices is declined as `curved_edge`.
///
/// `wire` is section 0 in mm and `recs` is section 13. Section 13 holds one record per XT
/// EDGE. The records follow neither the stream order of the EDGE nodes nor the body's edge
/// chain: on 247 results of one document a circle's record in stream order lies on the coaxial circle
/// 1 mm away. Each edge takes the one unused record whose end points lie within
/// `curved_tol` of its XT vertices, or coincide for a ring, and whose points all lie within
/// `curved_tol` of its XT curve. A CIRCLE or an ELLIPSE takes a record of 3 points or more.
/// The record's points become the edge in the shell. They
/// must also lie within `curved_tol` of the surface of each face that uses the edge.
///
/// A fin runs from the vertex of its other fin to its own vertex. A fin of a CIRCLE or an
/// ELLIPSE runs counter-clockwise about the curve normal when its sense and the curve
/// sense are equal. An edge whose two readings disagree is declined as `curved_sense`.
///
/// A PLANE face keeps its loops. A CYLINDER face is triangulated between two rails by
/// `cc.zipper`. Its loops must be one loop of two LINE fins and two rails of conic fins,
/// or two loops of conic fins around the axis. Other loops are declined as `curved_trim`.
pub fn readXtCurvedShells(gpa: Allocator, arena: Allocator, x: *const Xt, t: [3]f64, wire: []const u8, recs: []const u8, out: *std.ArrayList(CsgShell)) !?CsgDecline {
    const npts = wire.len / 24;
    if (npts > curved_max_points) return .curved_excess;
    if (recs.len % 6 != 0) return .curved_wire;
    var edges: usize = 0;
    var shell_ids = std.ArrayList(u32).empty;
    var shell_faces = std.ArrayList(std.ArrayList(Xt.Node)).empty;
    for (x.order.items) |ni| {
        const n = x.nodes.get(ni).?;
        if (n.t == xt_t.edge) edges += 1;
        if (n.t != xt_t.face) continue;
        const sf = x.nodes.get(try x.ptrField(n, xt_f.face_surface)) orelse return error.XtBad;
        if (sf.t != xt_t.plane and sf.t != xt_t.cylinder) return .curved_face;
        const sh = try x.ptrField(n, xt_f.face_shell);
        const at = std.mem.indexOfScalar(u32, shell_ids.items, sh) orelse blk: {
            try shell_ids.append(arena, sh);
            try shell_faces.append(arena, .empty);
            break :blk shell_ids.items.len - 1;
        };
        try shell_faces.items[at].append(arena, n);
    }
    if (edges != recs.len / 6) return .curved_wire;
    const used = try arena.alloc(bool, edges);
    @memset(used, false);
    // Each edge has one record and at most two fins, so a valid body copies at most twice
    // the record points into fin paths.
    var path_left: usize = edges;
    var ri: usize = 0;
    while (ri < recs.len) : (ri += 6) path_left += std.mem.readInt(u16, recs[ri..][0..2], .little);
    path_left *= 2;
    var fins_seen: std.AutoHashMapUnmanaged(u32, void) = .empty;

    for (shell_ids.items, shell_faces.items) |si, faces| {
        const sh = x.get(si, xt_t.shell) orelse return error.XtBad;
        const reg = x.get(try x.ptrField(sh, xt_f.shell_region), xt_t.region) orelse return error.XtBad;
        if (try x.charField(reg, xt_f.region_type) == 'V') continue;

        const used0 = try arena.dupe(bool, used);
        const path0 = path_left;
        const seen0 = try fins_seen.clone(arena);
        var first: ?CsgDecline = null;
        var tries: u32 = 1;
        var flip: u32 = 0;
        var b = while (flip < tries) : (flip += 1) {
            @memcpy(used, used0);
            path_left = path0;
            fins_seen = try seen0.clone(arena);
            var b = CurvedBuild{ .gpa = gpa, .arena = arena, .x = x, .t = t, .wire = wire, .recs = recs, .used = used, .fins_seen = &fins_seen, .path_left = &path_left, .flip = flip };
            errdefer b.deinit();
            const d = try b.shell(faces.items) orelse if (b.volume() > 0) break b else .inverted;
            b.deinit();
            if (first == null) first = d;
            if (b.ties <= curved_max_ties) tries = @max(tries, @as(u32, 1) << @intCast(b.ties));
        } else return first.?;
        errdefer b.deinit();
        var fs = Faces{
            .idx = try b.idx.toOwnedSlice(gpa),
            .start = undefined,
            .loop_start = null,
            .volume = 0,
        };
        fs.start = b.start.toOwnedSlice(gpa) catch |err| {
            gpa.free(fs.idx);
            return err;
        };
        fs.loop_start = b.loop_start.toOwnedSlice(gpa) catch |err| {
            fs.deinit(gpa);
            return err;
        };
        const vs = b.v.toOwnedSlice(gpa) catch |err| {
            fs.deinit(gpa);
            return err;
        };
        const o = vs[0];
        for (0..fs.start.len - 1) |l| {
            const q = fs.loop(l);
            var i: usize = 1;
            while (i + 1 < q.len) : (i += 1)
                fs.volume += dot3(sub3(vs[q[0]], o), cross3(sub3(vs[q[i]], o), sub3(vs[q[i + 1]], o))) / 6.0;
        }
        out.append(gpa, .{ .v = vs, .fs = fs, .curved = true }) catch |err| {
            gpa.free(vs);
            fs.deinit(gpa);
            return err;
        };
        if (!(fs.volume > 0)) return .inverted;
    }
    return null;
}

const FaceSurface = union(enum) {
    plane: struct { p: [3]f64, n: [3]f64 },
    cylinder: cc.Cylinder,

    pub fn distance(s: FaceSurface, q: [3]f64) f64 {
        return switch (s) {
            .plane => |pl| @abs(cc.dot(cc.sub(q, pl.p), pl.n)),
            .cylinder => |c| c.distance(q),
        };
    }
};

/// The state of one shell while `readXtCurvedShells` builds it. `v`, `idx`, `start` and
/// `loop_start` are in `gpa`. The rest is in `arena`.
const CurvedBuild = struct {
    gpa: Allocator,
    arena: Allocator,
    x: *const Xt,
    t: [3]f64,
    wire: []const u8,
    recs: []const u8,
    /// The section 13 records an edge of this body already took.
    used: []bool,
    /// The fins of this body that a loop walk already took.
    fins_seen: *std.AutoHashMapUnmanaged(u32, void),
    /// The fin path indices this body may still copy.
    path_left: *usize,
    v: std.ArrayList([3]f64) = .empty,
    idx: std.ArrayList(usize) = .empty,
    start: std.ArrayList(usize) = .empty,
    loop_start: std.ArrayList(usize) = .empty,
    vmap: std.AutoHashMapUnmanaged(u32, usize) = .empty,
    edges: std.AutoHashMapUnmanaged(u32, CurvedEdge) = .empty,
    /// Bit i set: the i-th free edge with two equal records takes the later one.
    flip: u32 = 0,
    /// The free edges with two equal records so far.
    ties: u32 = 0,

    pub fn deinit(b: *CurvedBuild) void {
        b.v.deinit(b.gpa);
        b.idx.deinit(b.gpa);
        b.start.deinit(b.gpa);
        b.loop_start.deinit(b.gpa);
    }

    pub fn volume(b: *const CurvedBuild) f64 {
        const vs = b.v.items;
        if (vs.len == 0) return 0;
        var vol: f64 = 0;
        for (0..b.start.items.len - 1) |l| {
            const q = b.idx.items[b.start.items[l]..b.start.items[l + 1]];
            var i: usize = 1;
            while (i + 1 < q.len) : (i += 1)
                vol += dot3(sub3(vs[q[0]], vs[0]), cross3(sub3(vs[q[i]], vs[0]), sub3(vs[q[i + 1]], vs[0]))) / 6.0;
        }
        return vol;
    }

    pub fn shell(b: *CurvedBuild, faces: []const Xt.Node) !?CsgDecline {
        b.shellFaces(faces) catch |e| switch (e) {
            error.Wire => return .curved_wire,
            error.Trim => return .curved_trim,
            error.Param => return .curved_param,
            error.Sense => return .curved_sense,
            error.Open => return .curved_open,
            error.Excess => return .curved_excess,
            error.CurvedEdge => return .curved_edge,
            else => |other| return other,
        };
        return null;
    }

    pub fn mm(b: *const CurvedBuild, p: [3]f64) [3]f64 {
        return .{ p[0] * 1e4 - b.t[0], p[1] * 1e4 - b.t[1], p[2] * 1e4 - b.t[2] };
    }
    pub fn wirePoint(b: *const CurvedBuild, i: usize) [3]f64 {
        return .{ coord(b.wire, 24 * i), coord(b.wire, 24 * i + 8), coord(b.wire, 24 * i + 16) };
    }

    /// The shell index of XT vertex `vi`.
    pub fn vertex(b: *CurvedBuild, vi: u32) !usize {
        const gop = try b.vmap.getOrPut(b.arena, vi);
        if (!gop.found_existing) {
            const vx = b.x.get(vi, xt_t.vertex) orelse return error.XtBad;
            const pt = b.x.get(try b.x.ptrField(vx, xt_f.vertex_point), xt_t.point) orelse return error.XtBad;
            const p = b.mm(try b.x.vecField(pt, xt_f.point_pvec));
            if (!cc.finite(p)) return error.Param;
            gop.value_ptr.* = b.v.items.len;
            try b.v.append(b.gpa, p);
        }
        return gop.value_ptr.*;
    }

    pub fn conic(b: *const CurvedBuild, c: Xt.Node) !cc.Conic {
        const r = try b.x.realField(c, xt_f.conic_major);
        return .{
            .c = b.mm(try b.x.vecField(c, xt_f.conic_centre)),
            .n = try b.x.vecField(c, xt_f.conic_normal),
            .x = try b.x.vecField(c, xt_f.conic_x_axis),
            .a = r * 1e4,
            .b = if (c.t == xt_t.ellipse) try b.x.realField(c, xt_f.conic_minor) * 1e4 else r * 1e4,
        };
    }

    /// The surface of the face of fin `fin`.
    pub fn finSurface(b: *const CurvedBuild, fin: Xt.Node) !FaceSurface {
        const x = b.x;
        const lp = x.get(try x.ptrField(fin, xt_f.fin_loop), xt_t.loop) orelse return error.XtBad;
        const f = x.get(try x.ptrField(lp, xt_f.loop_face), xt_t.face) orelse return error.XtBad;
        const sf = x.nodes.get(try x.ptrField(f, xt_f.face_surface)) orelse return error.XtBad;
        if (sf.t == xt_t.plane) {
            const p = b.mm(try x.vecField(sf, xt_f.plane_pvec));
            const n = try x.vecField(sf, xt_f.plane_normal);
            if (!cc.finite(p) or !cc.finite(n) or @abs(cc.norm(n) - 1) > 1e-9) return error.Param;
            return .{ .plane = .{ .p = p, .n = n } };
        }
        if (sf.t != xt_t.cylinder) return error.XtBad;
        const cyl = cc.Cylinder{
            .p = b.mm(try x.vecField(sf, xt_f.cylinder_pvec)),
            .axis = try x.vecField(sf, xt_f.cylinder_axis),
            .r = try x.realField(sf, xt_f.cylinder_radius) * 1e4,
            .x = try x.vecField(sf, xt_f.cylinder_x_axis),
        };
        if (!cyl.valid()) return error.Param;
        return .{ .cylinder = cyl };
    }

    /// Edge `ei` with its section 13 record, read once per body.
    pub fn edge(b: *CurvedBuild, ei: u32) !CurvedEdge {
        if (b.edges.get(ei)) |ce| return ce;
        const x = b.x;
        const e = x.get(ei, xt_t.edge) orelse return error.XtBad;
        var cn = x.nodes.get(try x.ptrField(e, xt_f.edge_curve));
        var ccw = true;
        if (cn) |c| if (c.t == xt_t.trimmed_curve) {
            if (try x.charField(c, xt_f.geom_sense) == '-') ccw = !ccw;
            cn = x.nodes.get(try x.ptrField(c, xt_f.trimmed_basis)) orelse return error.XtBad;
        };
        const free = if (cn) |c| c.t != xt_t.line and c.t != xt_t.circle and c.t != xt_t.ellipse else true;
        var ce = CurvedEdge{ .ids = undefined, .ring = false, .line = !free and cn.?.t == xt_t.line, .free = free };
        var line_p: [3]f64 = undefined;
        var line_d: [3]f64 = undefined;
        var k: cc.Conic = undefined;
        const f0 = x.get(try x.ptrField(e, xt_f.edge_fin), xt_t.fin) orelse return error.XtBad;
        const f1 = x.get(try x.ptrField(f0, xt_f.fin_other), xt_t.fin) orelse return error.XtBad;
        var on: [2]FaceSurface = undefined;
        if (free) {
            on = .{ try b.finSurface(f0), try b.finSurface(f1) };
        } else if (ce.line) {
            const c = cn.?;
            line_p = b.mm(try x.vecField(c, xt_f.line_pvec));
            line_d = try x.vecField(c, xt_f.line_direction);
            if (!cc.finite(line_p) or !cc.finite(line_d) or @abs(cc.norm(line_d) - 1) > 1e-9) return error.Param;
        } else {
            const c = cn.?;
            if (try x.charField(c, xt_f.geom_sense) == '-') ccw = !ccw;
            k = try b.conic(c);
            if (!k.valid()) return error.Param;
            ce.curve_ccw = ccw;
        }

        const v0 = try x.ptrField(f0, xt_f.fin_vertex);
        const v1 = try x.ptrField(f1, xt_f.fin_vertex);
        if ((v0 == 0) != (v1 == 0)) return error.XtBad;
        ce.ring = v0 == 0;
        if (ce.ring and ce.line) return error.Param;
        // A free edge takes its direction from its two vertices.
        if (free and (ce.ring or v0 == v1)) return error.CurvedEdge;
        const a = if (ce.ring) 0 else try b.vertex(v0);
        const z = if (ce.ring) 0 else try b.vertex(v1);

        // The one unused record whose end points lie on the edge's vertices, or close for a
        // ring, and whose points all lie on the curve.
        var found: ?usize = null;
        var from_a = true;
        var tied = false;
        for (0..b.recs.len / 6) |r| {
            if (b.used[r]) continue;
            const n: usize = std.mem.readInt(u16, b.recs[6 * r ..][0..2], .little);
            const first: usize = std.mem.readInt(u32, b.recs[6 * r + 2 ..][0..4], .little);
            if (n < 2 or first + n > b.wire.len / 24) return error.Wire;
            const p0 = b.wirePoint(first);
            const p1 = b.wirePoint(first + n - 1);
            var fwd = true;
            // A 2-point record between an arc's vertices is the chord, and both its points
            // lie on the circle. A D-shaped face has a LINE edge with that record.
            if (!ce.line and !free and n < 3) continue;
            if (ce.ring) {
                if (n < 4 or !(cc.dist(p0, p1) <= curved_tol)) continue;
            } else if (cc.dist(p0, b.v.items[a]) <= curved_tol and cc.dist(p1, b.v.items[z]) <= curved_tol) {
                fwd = true;
            } else if (cc.dist(p0, b.v.items[z]) <= curved_tol and cc.dist(p1, b.v.items[a]) <= curved_tol) {
                fwd = false;
            } else continue;
            const fits = for (0..n) |i| {
                const p = b.wirePoint(first + i);
                if (!cc.finite(p)) return error.Param;
                const d = if (free) @max(on[0].distance(p), on[1].distance(p)) else if (ce.line) cc.norm(cc.cross(cc.sub(p, line_p), line_d)) else k.distance(p);
                if (!(d <= curved_tol)) break false;
            } else true;
            if (!fits) continue;
            if (found) |f| {
                // On a D-shaped face both the arc and its chord fit a free arc. Two halves
                // of a circle between the same vertices and faces fit either free edge.
                // The shell checks decide between them.
                if (!free) return error.Wire;
                const m = std.mem.readInt(u16, b.recs[6 * f ..][0..2], .little);
                if (n < m) continue;
                if (n == m) {
                    tied = true;
                    if (b.ties >= 32 or (b.flip >> @intCast(b.ties)) & 1 == 0) continue;
                }
            }
            found = r;
            from_a = fwd;
        }
        if (tied) b.ties += 1;
        const r = found orelse return error.Wire;
        b.used[r] = true;
        const n: usize = std.mem.readInt(u16, b.recs[6 * r ..][0..2], .little);
        const first: usize = std.mem.readInt(u32, b.recs[6 * r + 2 ..][0..4], .little);
        if (free) {
            ce.line = n == 2;
        } else if (!ce.line) {
            const pts = try b.arena.alloc([3]f64, n);
            for (pts, 0..) |*p, i| p.* = b.wirePoint(first + i);
            const turn = k.turn(pts);
            if (turn == 0) return error.Wire;
            ce.record_ccw = turn > 0;
        }
        var ids = std.ArrayList(usize).empty;
        if (!ce.ring) try ids.append(b.arena, if (from_a) a else z);
        const lo = if (ce.ring) first else first + 1;
        for (lo..first + n - 1) |i| {
            try ids.append(b.arena, b.v.items.len);
            try b.v.append(b.gpa, b.wirePoint(i));
        }
        if (!ce.ring) try ids.append(b.arena, if (from_a) z else a);
        if (b.v.items.len > curved_max_points) return error.Excess;
        ce.ids = ids.items;
        try b.edges.put(b.arena, ei, ce);
        return ce;
    }

    /// The vertices fin `fin` visits in its direction. An open edge's path ends at the
    /// vertex the next fin starts at. A ring's path is the ring.
    pub fn finPath(b: *CurvedBuild, fin: Xt.Node) !struct { ids: []const usize, ring: bool, line: bool } {
        const x = b.x;
        const ei = try x.ptrField(fin, xt_f.fin_edge);
        if (x.get(ei, xt_t.edge) == null) return error.Open;
        const ce = try b.edge(ei);
        const plus = try x.charField(fin, xt_f.fin_sense) == '+';
        var forward: bool = undefined;
        const on_conic = !ce.line and !ce.free;
        if (on_conic) forward = ce.record_ccw == (ce.curve_ccw == plus);
        if (!ce.ring) {
            // The fin ends at its vertex.
            const s = try b.vertex(try x.ptrField(fin, xt_f.fin_vertex));
            const by_vertex = ce.ids[ce.ids.len - 1] == s;
            if (!by_vertex and ce.ids[0] != s) return error.Sense;
            // A closed edge with one vertex starts and ends there. Its direction is the sense.
            if (ce.line or ce.ids[0] != ce.ids[ce.ids.len - 1]) {
                if (on_conic and forward != by_vertex) return error.Sense;
                forward = by_vertex;
            }
        }
        if (ce.ids.len > b.path_left.*) return error.Excess;
        b.path_left.* -= ce.ids.len;
        const p = try b.arena.dupe(usize, ce.ids);
        if (!forward) std.mem.reverse(usize, p);
        return .{ .ids = p, .ring = ce.ring, .line = ce.line };
    }

    pub fn shellFaces(b: *CurvedBuild, faces: []const Xt.Node) !void {
        const x = b.x;
        try b.start.append(b.gpa, 0);
        try b.loop_start.append(b.gpa, 0);
        for (faces) |f| {
            const sf = x.nodes.get(try x.ptrField(f, xt_f.face_surface)).?;
            var outward: f64 = if (try x.charField(f, xt_f.face_sense) == '-') -1 else 1;
            if (try x.charField(sf, xt_f.geom_sense) == '-') outward = -outward;
            // The fin paths of each loop of the face.
            var loops = std.ArrayList([]const []const usize).empty;
            var lines = std.ArrayList([]const bool).empty;
            var li = try x.ptrField(f, xt_f.face_loop);
            while (li != 0) {
                if (loops.items.len > 100_000) return error.XtBad;
                const lp = x.get(li, xt_t.loop) orelse return error.XtBad;
                var paths = std.ArrayList([]const usize).empty;
                var is_line = std.ArrayList(bool).empty;
                const fin0 = try x.ptrField(lp, xt_f.loop_fin);
                var fi = fin0;
                var ring = false;
                while (true) {
                    if (paths.items.len > curved_max_points) return error.Excess;
                    const fin = x.get(fi, xt_t.fin) orelse return error.XtBad;
                    // A forward chain that cycles without fin0 repeats a fin.
                    if ((try b.fins_seen.getOrPut(b.arena, fi)).found_existing) return error.Open;
                    const p = try b.finPath(fin);
                    ring = ring or p.ring;
                    try paths.append(b.arena, p.ids);
                    try is_line.append(b.arena, p.line);
                    fi = try x.ptrField(fin, xt_f.fin_forward);
                    if (fi == fin0) break;
                }
                if (ring and paths.items.len != 1) return error.Sense;
                if (!ring) for (paths.items, 0..) |p, i| {
                    const q = paths.items[(i + 1) % paths.items.len];
                    if (p[p.len - 1] != q[0]) return error.Sense;
                };
                try loops.append(b.arena, paths.items);
                try lines.append(b.arena, is_line.items);
                li = try x.ptrField(lp, xt_f.loop_next);
            }
            if (loops.items.len == 0) return error.Open;
            if (sf.t == xt_t.plane) {
                try b.planeFace(sf, outward, loops.items);
            } else {
                try b.cylinderFace(sf, outward, loops.items, lines.items);
            }
        }
        if (!try cc.closedShell(b.arena, b.idx.items, b.start.items)) return error.Open;
    }

    pub fn newell(v: []const [3]f64, ids: []const usize) [3]f64 {
        var s = [3]f64{ 0, 0, 0 };
        for (ids, 0..) |a, i| {
            const p = v[a];
            const q = v[ids[(i + 1) % ids.len]];
            s = .{ s[0] + (p[1] - q[1]) * (p[2] + q[2]), s[1] + (p[2] - q[2]) * (p[0] + q[0]), s[2] + (p[0] - q[0]) * (p[1] + q[1]) };
        }
        return s;
    }

    /// The vertices of a loop of fin paths, each joint once. A ring path is the whole loop.
    pub fn loopIds(b: *CurvedBuild, paths: []const []const usize, closed: bool) ![]usize {
        var ids = std.ArrayList(usize).empty;
        if (paths.len == 1 and paths[0][0] != paths[0][paths[0].len - 1]) {
            try ids.appendSlice(b.arena, paths[0]);
            return ids.items;
        }
        for (paths, 0..) |p, i| {
            const last = !closed and i + 1 == paths.len;
            try ids.appendSlice(b.arena, if (last) p else p[0 .. p.len - 1]);
        }
        return ids.items;
    }

    pub fn planeFace(b: *CurvedBuild, sf: Xt.Node, outward: f64, loops: []const []const []const usize) !void {
        const x = b.x;
        const p0 = b.mm(try x.vecField(sf, xt_f.plane_pvec));
        const n = try x.vecField(sf, xt_f.plane_normal);
        if (!cc.finite(p0) or !cc.finite(n) or @abs(cc.norm(n) - 1) > 1e-9) return error.Param;
        // The outer loop, the one of largest area, turns counterclockwise about the outward
        // normal and every hole turns clockwise.
        const area = try b.arena.alloc(f64, loops.len);
        var outer: usize = 0;
        for (loops, area, 0..) |paths, *ar, li| {
            const ids = try b.loopIds(paths, true);
            if (ids.len < 3) return error.Open;
            for (ids) |a| if (@abs(cc.dot(cc.sub(b.v.items[a], p0), n)) > curved_tol) return error.Wire;
            ar.* = outward * cc.dot(newell(b.v.items, ids), n);
            if (@abs(ar.*) > @abs(area[outer])) outer = li;
            try b.idx.appendSlice(b.gpa, ids);
            try b.start.append(b.gpa, b.idx.items.len);
        }
        for (area, 0..) |ar, li| if (!(if (li == outer) ar > 0 else ar < 0)) return error.Sense;
        try b.loop_start.append(b.gpa, b.start.items.len - 1);
    }

    pub fn cylinderFace(b: *CurvedBuild, sf: Xt.Node, outward: f64, loops: []const []const []const usize, lines: []const []const bool) !void {
        const x = b.x;
        const cyl = cc.Cylinder{
            .p = b.mm(try x.vecField(sf, xt_f.cylinder_pvec)),
            .axis = try x.vecField(sf, xt_f.cylinder_axis),
            .r = try x.realField(sf, xt_f.cylinder_radius) * 1e4,
            .x = try x.vecField(sf, xt_f.cylinder_x_axis),
        };
        if (!cyl.valid()) return error.Param;
        for (loops) |paths| for (paths) |p| for (p) |a| {
            if (cyl.distance(b.v.items[a]) > curved_tol) return error.Wire;
        };
        var rail_a: []usize = undefined;
        var rail_b: []usize = undefined;
        var periodic = false;
        if (loops.len == 1) {
            const paths = loops[0];
            var at: [2]usize = undefined;
            var nl: usize = 0;
            for (lines[0], 0..) |l, i| if (l) {
                if (nl == 2) return error.Trim;
                at[nl] = i;
                nl += 1;
            };
            if (nl != 2 or at[1] == at[0] + 1 or (at[0] == 0 and at[1] == paths.len - 1)) return error.Trim;
            rail_a = try b.loopIds(paths[at[0] + 1 .. at[1]], false);
            var rest = std.ArrayList([]const usize).empty;
            try rest.appendSlice(b.arena, paths[at[1] + 1 ..]);
            try rest.appendSlice(b.arena, paths[0..at[0]]);
            rail_b = try b.loopIds(rest.items, false);
        } else if (loops.len == 2) {
            for (lines) |ls| for (ls) |l| if (l) return error.Trim;
            rail_a = try b.loopIds(loops[0], true);
            rail_b = try b.loopIds(loops[1], true);
            periodic = true;
            // The face lies on the left of each loop about the outward normal. So on an
            // outward face the loop at the lower end along the axis turns counterclockwise.
            const ta = outward * cc.dot(newell(b.v.items, rail_a), cyl.axis);
            const tb = outward * cc.dot(newell(b.v.items, rail_b), cyl.axis);
            const ha = cc.dot(cc.sub(b.v.items[rail_a[0]], cyl.p), cyl.axis);
            const hb = cc.dot(cc.sub(b.v.items[rail_b[0]], cyl.p), cyl.axis);
            if (!(ta * tb < 0 and (ha - hb) * ta < 0)) return error.Sense;
        } else return error.Trim;
        const pa = try b.arena.alloc([3]f64, rail_a.len);
        for (pa, rail_a) |*p, a| p.* = b.v.items[a];
        const pb = try b.arena.alloc([3]f64, rail_b.len);
        for (pb, rail_b) |*p, a| p.* = b.v.items[a];
        var tris = std.ArrayList([3]usize).empty;
        cc.zipper(b.arena, cyl, rail_a, pa, rail_b, pb, periodic, curved_tol, &tris) catch |e| return switch (e) {
            error.OutOfMemory => e,
            else => error.Trim,
        };
        if (tris.items.len > curved_max_points) return error.Excess;
        for (tris.items) |tri| {
            try b.idx.appendSlice(b.gpa, &tri);
            try b.start.append(b.gpa, b.idx.items.len);
            try b.loop_start.append(b.gpa, b.start.items.len - 1);
        }
    }
};

/// One written `3DSOLID`: its handle and its SAB bytes in the shared buffer.
pub const SolidRecord = struct { handle: u32, start: usize, len: usize };

/// Write the `3DSOLID` entity. Its body lives in the `ACDSDATA` section and names this
/// entity by handle. The GUID is derived from the handle so the export is reproducible.
fn emit3dSolid(w: anytype, layer: []const u8, lw: i16, match: bool, h: u32, owner: u32) !void {
    try emit3dSolidPen(w, layer, lw, null, match, h, owner);
}

/// The pen of the 3DSOLIDs of node `e` when `pen_table` holds a colour table, and null
/// otherwise. A null pen writes ByLayer. An export of a document with a colour table sets
/// `pen_table`. The references write each 3DSOLID with the colour of its node's pen.
pub fn matchSolidPen(stream: []const u8, e: Edge, classes: *const std.AutoHashMap(u16, usize)) ?Pen {
    return if (main.pen_table == null) null else penAt(stream, e.off, classes);
}

/// `emit3dSolid` with the colour of `pen`. A null pen writes ByLayer.
/// A `3DSOLID` with a pen colour writes the ACI nearest to it. The pen row of 285 holds aci 7
/// for A66C37, and the references write its 3DSOLIDs as `62 35`.
pub fn emit3dSolidPen(w: anytype, layer: []const u8, lw: i16, pen: ?Pen, match: bool, h: u32, owner: u32) !void {
    try w.print("0\n3DSOLID\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\n{s}\n", .{ h, owner, layer });
    var p = pen;
    if (p) |*q| if (q.rgb) |rgb| {
        q.aci = nearestAci(rgb);
    };
    try writeStyle(w, lw, p, match);
    try w.print("100\nAcDbModelerGeometry\n290\n1\n2\n{{00000000-0000-4000-8000-{X:0>12}}}\n100\nAcDb3dSolid\n350\n0\n", .{h});
}

/// The `ACDSDATA` section: the two schemas every AutoCAD 2013+ file with a solid
/// declares, then one record per solid holding its SAB as group 310 chunks of 127
/// bytes. The schema text is what ezdxf and the ODA converter both write.
pub fn writeAcdsData(w: anytype, solids: []const SolidRecord, sab: []const u8) !void {
    try w.writeAll("0\nSECTION\n2\nACDSDATA\n70\n2\n71\n2\n");
    for ([_][]const u8{ "AcDb_Thumbnail_Schema", "AcDb3DSolid_ASM_Data" }, [_][]const u8{ "Thumbnail_Data", "ASM_Data" }, 0..) |schema, prop, i| {
        try w.print("0\nACDSSCHEMA\n90\n{d}\n1\n{s}\n2\nAcDbDs::ID\n280\n10\n91\n8\n2\n{s}\n280\n15\n91\n0\n" ++
            "101\nACDSRECORD\n95\n{d}\n90\n2\n2\nAcDbDs::TreatedAsObjectData\n280\n1\n291\n1\n" ++
            "101\nACDSRECORD\n95\n{d}\n90\n3\n2\nAcDbDs::Legacy\n280\n1\n291\n1\n" ++
            "101\nACDSRECORD\n1\nAcDbDs::ID\n90\n4\n2\nAcDs:Indexable\n280\n1\n291\n1\n" ++
            "101\nACDSRECORD\n1\nAcDbDs::ID\n90\n5\n2\nAcDbDs::HandleAttribute\n280\n7\n282\n1\n", .{ i, schema, prop, i, i });
    }
    try w.writeAll("0\nACDSSCHEMA\n90\n2\n1\nAcDbDs::TreatedAsObjectDataSchema\n2\nAcDbDs::TreatedAsObjectData\n280\n1\n91\n0\n" ++
        "0\nACDSSCHEMA\n90\n3\n1\nAcDbDs::LegacySchema\n2\nAcDbDs::Legacy\n280\n1\n91\n0\n" ++
        "0\nACDSSCHEMA\n90\n4\n1\nAcDbDs::IndexedPropertySchema\n2\nAcDs:Indexable\n280\n1\n91\n0\n" ++
        "0\nACDSSCHEMA\n90\n5\n1\nAcDbDs::HandleAttributeSchema\n2\nAcDbDs::HandleAttribute\n280\n7\n91\n1\n284\n1\n");
    for (solids) |sr| {
        try w.print("0\nACDSRECORD\n90\n1\n2\nAcDbDs::ID\n280\n10\n320\n{X}\n2\nASM_Data\n280\n15\n94\n{d}\n", .{ sr.handle, sr.len });
        var at: usize = 0;
        const body = sab[sr.start..][0..sr.len];
        while (at < body.len) : (at += 127) {
            const chunk = body[at..@min(body.len, at + 127)];
            try w.writeAll("310\n");
            for (chunk) |c| try w.print("{X:0>2}", .{c});
            try w.writeAll("\n");
        }
    }
    try w.writeAll("0\nENDSEC\n");
}

/// Write a `POLYLINE` and its `VERTEX` rows, with group 70 bit 1 when `closed`. The default
/// export writes every td5 and td21 this way.
pub fn emitPolyline(
    w: anytype,
    layer: []const u8,
    lw: i16,
    pen: ?Pen,
    match: bool,
    pts: []const Pt,
    closed: bool,
    z: Z,
    gen: *HandleGen,
    nn: *usize,
    owner: u32,
) !void {
    try writePolyline(w, layer, lw, pen, match, pts, @intFromBool(closed), z, gen, nn, owner);
}

/// A DXF z coordinate. Zero prints as `0.0`.
pub const Z = struct {
    v: f64,
    /// The extrusion of an entity in the OCS of a tilted plane (`writer2d.boxPlane`), or null
    /// for (0, 0, 1).
    n: ?[3]f64 = null,
    pub fn format(z: Z, w: *std.Io.Writer) std.Io.Writer.Error!void {
        if (z.v == 0) return w.writeAll("0.0");
        try w.print("{d:.6}", .{z.v});
    }
};

/// Groups 210, 220 and 230: the extrusion `n`.
pub fn writeExtrusion(w: anytype, n: [3]f64) !void {
    if (n[0] == 0 and n[1] == 0 and n[2] == 1) return w.writeAll("210\n0.0\n220\n0.0\n230\n1.0\n");
    try w.print("210\n{d:.15}\n220\n{d:.15}\n230\n{d:.15}\n", .{ n[0], n[1], n[2] });
}

/// Group 70 bit 128 of a polyline: the linetype pattern runs on through the vertices.
pub const linetype_gen: u8 = 128;

/// Write a `POLYLINE` with group 70 `flags` and its `VERTEX` rows. The `VERTEX` rows and the
/// `SEQEND` belong to the `POLYLINE` through its handle, so this function takes the handle.
pub fn writePolyline(
    w: anytype,
    layer: []const u8,
    lw: i16,
    pen: ?Pen,
    match: bool,
    pts: []const Pt,
    flags: u8,
    z: Z,
    gen: *HandleGen,
    nn: *usize,
    owner: u32,
) !void {
    const ph = gen.take();
    try w.print("0\nPOLYLINE\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\n{s}\n", .{ ph, owner, layer });
    try writeStyle(w, lw, pen, match);
    try w.print("100\nAcDb2dPolyline\n66\n1\n70\n{d}\n10\n0.0\n20\n0.0\n30\n{f}\n40\n0.0\n41\n0.0\n", .{ flags, z });
    if (z.n) |n| try writeExtrusion(w, n);
    for (pts) |p| {
        try w.print("0\nVERTEX\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\n{s}\n", .{ gen.take(), ph, layer });
        try writeStyle(w, lw, pen, match);
        try w.print("100\nAcDbVertex\n100\nAcDb2dVertex\n10\n{d:.6}\n20\n{d:.6}\n30\n{f}\n", .{ p.x, p.y, z });
        if (p.bulge != 0) try w.print("42\n{d:.9}\n", .{p.bulge});
    }
    try w.print("0\nSEQEND\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\n{s}\n", .{ gen.take(), ph, layer });
    try writeStyle(w, lw, pen, match);
    nn.* += pts.len;
}

/// A td21 polyline in the complete export. Vectorworks writes an open one with 2 vertices as a
/// `LINE` and every other one as an `LWPOLYLINE` with group 70 bit 128, as in
/// building.site_model.points. The default references write the same entities.
pub fn emitLwPolyline(
    w: anytype,
    layer: []const u8,
    lw: i16,
    pen: ?Pen,
    match: bool,
    pts: []const Pt,
    closed: bool,
    z: Z,
    gen: *HandleGen,
    nn: *usize,
    owner: u32,
) !void {
    if (!closed and pts.len == 2 and pts[0].bulge == 0) {
        try w.print("0\nLINE\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\n{s}\n", .{ gen.take(), owner, layer });
        try writeStyle(w, lw, pen, match);
        try w.print("100\nAcDbLine\n10\n{d:.6}\n20\n{d:.6}\n30\n{f}\n11\n{d:.6}\n21\n{d:.6}\n31\n{f}\n", .{ pts[0].x, pts[0].y, z, pts[1].x, pts[1].y, z });
    } else {
        try w.print("0\nLWPOLYLINE\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\n{s}\n", .{ gen.take(), owner, layer });
        try writeStyle(w, lw, pen, match);
        try w.print("100\nAcDbPolyline\n90\n{d}\n70\n{d}\n43\n0.0\n", .{ pts.len, linetype_gen | @intFromBool(closed) });
        if (z.v != 0) try w.print("38\n{f}\n", .{z});
        for (pts) |p| {
            try w.print("10\n{d:.6}\n20\n{d:.6}\n", .{ p.x, p.y });
            if (p.bulge != 0) try w.print("42\n{d:.9}\n", .{p.bulge});
        }
    }
    nn.* += pts.len;
}

/// The HEADER and TABLES sections.
///
/// Every one of these records is here because removing it was tried and the DWG
/// converter stopped producing a readable file: LibreDWG's importer needs the full
/// R2000-era symbol table set even though nothing in it is referenced by the
/// geometry.
/// A `z` range with z min > z max writes z 0, as a null `z` does.
pub fn writeHeader(w: anytype, bbox: [4]f64, z: ?[2]f64, have_geom: bool, handseed: u32, unit: Unit) !void {
    try w.writeAll("0\nSECTION\n2\nHEADER\n");
    try w.writeAll("9\n$ACADVER\n1\nAC1032\n");
    try w.writeAll("9\n$DWGCODEPAGE\n3\nANSI_1252\n");
    try w.writeAll("9\n$INSBASE\n10\n0.0\n20\n0.0\n30\n0.0\n");
    if (have_geom) {
        const zr = if (z) |r| (if (r[0] <= r[1]) r else null) else null;
        if (zr) |r| {
            try w.print("9\n$EXTMIN\n10\n{d:.6}\n20\n{d:.6}\n30\n{d:.6}\n", .{ bbox[0] + 0.0, bbox[1] + 0.0, r[0] + 0.0 });
            try w.print("9\n$EXTMAX\n10\n{d:.6}\n20\n{d:.6}\n30\n{d:.6}\n", .{ bbox[2] + 0.0, bbox[3] + 0.0, r[1] + 0.0 });
        } else {
            try w.print("9\n$EXTMIN\n10\n{d:.6}\n20\n{d:.6}\n30\n0.0\n", .{ bbox[0] + 0.0, bbox[1] + 0.0 });
            try w.print("9\n$EXTMAX\n10\n{d:.6}\n20\n{d:.6}\n30\n0.0\n", .{ bbox[2] + 0.0, bbox[3] + 0.0 });
        }
    }
    try w.print("9\n$LTSCALE\n40\n{d}\n", .{if (main.line_types) |lt| lt.ltscale else 1.0});
    // `$ATTMODE` 1 draws each attribute by its own flag, and every ATTRIB is written with
    // flag 1, as Vectorworks writes both.
    try w.writeAll("9\n$ATTMODE\n70\n1\n");
    try w.writeAll("9\n$TEXTSTYLE\n7\nSTANDARD\n");
    try w.writeAll("9\n$CLAYER\n8\n0\n");
    try w.writeAll("9\n$CELTYPE\n6\nByLayer\n");
    try w.writeAll("9\n$CECOLOR\n62\n256\n");
    try w.print("9\n$INSUNITS\n70\n{d}\n", .{unit.insunits()});
    try w.print("9\n$MEASUREMENT\n70\n{d}\n", .{unit.measurement()});
    // $HANDSEED must be past every handle actually used, so it is written last from
    // the generator's final counter.
    try w.print("9\n$HANDSEED\n5\n{X}\n", .{handseed});
    try w.writeAll("0\nENDSEC\n");
}

test "writeHeader: an extent of -0.0 writes 0.000000" {
    var out: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer out.deinit();
    try writeHeader(&out.writer, .{ -0.0, -0.0, 3, 4 }, null, true, 16, .mm);
    try std.testing.expect(std.mem.indexOf(u8, out.written(), "$EXTMIN\n10\n0.000000\n20\n0.000000\n") != null);
}

test "writeHeader: a z range writes 30 in EXTMIN and EXTMAX, and a null or empty one writes z 0" {
    for ([_]?[2]f64{ .{ -2.5, 7 }, null, .{ std.math.inf(f64), -std.math.inf(f64) } }) |z| {
        var out: std.Io.Writer.Allocating = .init(std.testing.allocator);
        defer out.deinit();
        try writeHeader(&out.writer, .{ 1, 2, 3, 4 }, z, true, 16, .mm);
        const lo, const hi = if (z != null and z.?[0] <= z.?[1]) .{ "-2.500000", "7.000000" } else .{ "0.0", "0.0" };
        var buf: [160]u8 = undefined;
        const want = try std.fmt.bufPrint(&buf, "$EXTMIN\n10\n1.000000\n20\n2.000000\n30\n{s}\n9\n$EXTMAX\n10\n3.000000\n20\n4.000000\n30\n{s}\n", .{ lo, hi });
        try std.testing.expect(std.mem.indexOf(u8, out.written(), want) != null);
    }
}

/// `source_app` registers `VWX_SOURCE`, the xdata application of `writeTagged`.
pub fn writeTables(w: anytype, layers: []const DxfLayer, blocks: []const BlockDef, ucs: []const LayerUcs, bbox: [4]f64, have_geom: bool, source_app: bool, styles: u4) !void {
    // DXF layer names are keys and may not repeat. Vectorworks does repeat them -
    // __NNA_PrivateLayer appears more than once in one document - so the table lists
    // each name once. Geometry from a duplicate still lands on the same named layer.
    var unique: usize = 0;
    // `$CLAYER`, every BLOCK and ENDBLK, every ATTRIB and most block entities name
    // layer `0`. The ODA converter creates the row when it is missing and moves
    // `$CLAYER` to the first layer in the table.
    var have_0 = false;
    for (layers, 0..) |L, i| {
        if (std.mem.eql(u8, L.name(), "0")) have_0 = true;
        var dup = false;
        for (layers[0..i]) |E| {
            if (std.mem.eql(u8, E.name(), L.name())) {
                dup = true;
                break;
            }
        }
        if (!dup) unique += 1;
    }
    // The opening view, `*Active`, is what AutoCAD-family readers show when the file opens. It
    // frames the drawing extents, as the reference does: `12`/`22` is the middle of the extents,
    // `40` their y span and `41` their x span over their y span. `10`/`20` stay 0.0, as in the
    // reference. A fixed view would open on an empty screen for a drawing far from the origin.
    // Without extents the view is centre (0, 0) with height 100 and width 150.
    const have_extent = have_geom and bbox[2] > bbox[0] and bbox[3] > bbox[1];
    const cx = if (have_extent) (bbox[0] + bbox[2]) / 2.0 else 0.0;
    const cy = if (have_extent) (bbox[1] + bbox[3]) / 2.0 else 0.0;
    const vh = if (have_extent) bbox[3] - bbox[1] else 100.0;
    const vw = if (have_extent) bbox[2] - bbox[0] else 150.0;
    try w.writeAll("0\nSECTION\n2\nTABLES\n");

    try w.writeAll("0\nTABLE\n2\nVPORT\n5\n10\n330\n0\n100\nAcDbSymbolTable\n70\n1\n");
    try w.writeAll("0\nVPORT\n5\n11\n330\n10\n100\nAcDbSymbolTableRecord\n100\nAcDbViewportTableRecord\n2\n*Active\n70\n0\n");
    try w.writeAll("10\n0.0\n20\n0.0\n11\n1.0\n21\n1.0\n");
    try w.print("12\n{d:.6}\n22\n{d:.6}\n13\n0.0\n23\n0.0\n", .{ cx, cy });
    try w.writeAll("14\n1.0\n24\n1.0\n15\n0.0\n25\n0.0\n16\n0.0\n26\n0.0\n36\n1.0\n17\n0.0\n27\n0.0\n37\n0.0\n");
    try w.print("40\n{d:.6}\n41\n{d:.6}\n42\n50.0\n43\n0.0\n44\n0.0\n50\n0.0\n51\n0.0\n71\n0\n", .{ vh, vw / vh });
    try w.writeAll("72\n100\n73\n1\n74\n3\n75\n0\n76\n0\n77\n0\n78\n0\n0\nENDTAB\n");

    var used: u32 = 0;
    if (main.line_types) |lt| {
        var it = lt.by_ref.valueIterator();
        while (it.next()) |t| used += @intFromBool(t.used);
    }
    try w.print("0\nTABLE\n2\nLTYPE\n5\n20\n330\n0\n100\nAcDbSymbolTable\n70\n{d}\n", .{3 + used});
    for ([_]struct { h: u32, n: []const u8, d: []const u8 }{
        .{ .h = H_LTYPE_BYBLOCK, .n = "ByBlock", .d = "" },
        .{ .h = H_LTYPE_BYLAYER, .n = "ByLayer", .d = "" },
        .{ .h = H_LTYPE_CONTINUOUS, .n = "Continuous", .d = "Solid line" },
    }) |t| {
        try w.print("0\nLTYPE\n5\n{X}\n330\n{X}\n100\nAcDbSymbolTableRecord\n100\nAcDbLinetypeTableRecord\n" ++
            "2\n{s}\n70\n0\n3\n{s}\n72\n65\n73\n0\n40\n0.0\n", .{ t.h, H_LTYPE_TABLE, t.n, t.d });
    }
    // Each used dash style, its elements in mm as Vectorworks writes them: `$LTSCALE` scales
    // them to the drawing.
    if (main.line_types) |lt| {
        var it = lt.by_ref.valueIterator();
        while (it.next()) |t| if (t.used) {
            try w.print("0\nLTYPE\n5\n{X}\n330\n{X}\n100\nAcDbSymbolTableRecord\n100\nAcDbLinetypeTableRecord\n" ++
                "2\n{s}\n70\n0\n3\n\n72\n65\n73\n{d}\n40\n{d}\n", .{ t.handle, H_LTYPE_TABLE, t.name(), t.n, t.total });
            for (t.el[0..t.n]) |x| try w.print("49\n{d}\n74\n0\n", .{x});
        };
    }
    try w.writeAll("0\nENDTAB\n");

    try w.print("0\nTABLE\n2\nLAYER\n5\n{X}\n330\n0\n100\nAcDbSymbolTable\n70\n{d}\n", .{
        H_LAYER_TABLE, unique + @intFromBool(!have_0),
    });
    if (!have_0) {
        try w.print("0\nLAYER\n5\n{X}\n330\n{X}\n100\nAcDbSymbolTableRecord\n100\nAcDbLayerTableRecord\n" ++
            "2\n0\n70\n0\n62\n7\n6\nContinuous\n370\n-3\n390\n{X}\n", .{ H_LAYER_0, H_LAYER_TABLE, H_PLOTSTYLE_NORMAL });
    }
    for (layers, 0..) |L, i| {
        var dup = false;
        for (layers[0..i]) |E| {
            if (std.mem.eql(u8, E.name(), L.name())) {
                dup = true;
                break;
            }
        }
        if (dup) continue;
        // An off layer writes its colour negative.
        const aci: i16 = if (L.colour) |c| c.aci else 7;
        try w.print("0\nLAYER\n5\n{X}\n330\n{X}\n100\nAcDbSymbolTableRecord\n100\nAcDbLayerTableRecord\n" ++
            "2\n{s}\n70\n{d}\n62\n{d}\n", .{ L.handle, H_LAYER_TABLE, L.name(), @intFromBool(L.frozen), if (L.hidden) -aci else aci });
        if (L.colour) |c| if (c.rgb) |rgb| try w.print("420\n{d}\n", .{rgb});
        try w.print("6\n{s}\n370\n-3\n390\n{X}\n", .{ L.ltype orelse "Continuous", H_PLOTSTYLE_NORMAL });
    }
    try w.writeAll("0\nENDTAB\n");

    try w.print("0\nTABLE\n2\nSTYLE\n5\n40\n330\n0\n100\nAcDbSymbolTable\n70\n{d}\n", .{1 + @as(u8, @popCount(styles))});
    try w.writeAll("0\nSTYLE\n5\n41\n330\n40\n100\nAcDbSymbolTableRecord\n100\nAcDbTextStyleTableRecord\n");
    try w.writeAll("2\nSTANDARD\n70\n0\n40\n0.0\n41\n1.0\n50\n0.0\n71\n0\n42\n1.0\n3\ntxt\n4\n\n");
    for (text_styles, 0..) |t, i| if (styles >> @intCast(i) & 1 != 0) {
        try w.print("0\nSTYLE\n5\n{X}\n330\n{X}\n100\nAcDbSymbolTableRecord\n100\nAcDbTextStyleTableRecord\n" ++
            "2\n{s}\n70\n0\n40\n0.0\n41\n1.0\n50\n0.0\n71\n0\n42\n0.2\n3\n{s}\n4\n\n1001\nACAD\n1000\n{s}\n1071\n{d}\n", .{ H_STYLE + 1 + i, H_STYLE_TABLE, t.name, t.file, t.family, t.flags });
    };
    try w.writeAll("0\nENDTAB\n");

    try w.writeAll("0\nTABLE\n2\nVIEW\n5\n50\n330\n0\n100\nAcDbSymbolTable\n70\n0\n0\nENDTAB\n");
    try w.print("0\nTABLE\n2\nUCS\n5\n{X}\n330\n0\n100\nAcDbSymbolTable\n70\n{d}\n", .{ H_UCS_TABLE, ucs.len });
    for (ucs) |u| {
        try w.print("0\nUCS\n5\n{X}\n330\n{X}\n100\nAcDbSymbolTableRecord\n100\nAcDbUCSTableRecord\n2\n{s}\n70\n0\n" ++
            "10\n{d:.9}\n20\n{d:.9}\n30\n{d:.9}\n11\n{d:.15}\n21\n{d:.15}\n31\n{d:.15}\n12\n{d:.15}\n22\n{d:.15}\n32\n{d:.15}\n79\n0\n146\n0.0\n", .{
            u.handle, H_UCS_TABLE, u.name, u.origin[0], u.origin[1], u.origin[2], u.x[0], u.x[1], u.x[2], u.y[0], u.y[1], u.y[2],
        });
    }
    try w.writeAll("0\nENDTAB\n");

    try w.print("0\nTABLE\n2\nAPPID\n5\n70\n330\n0\n100\nAcDbSymbolTable\n70\n{d}\n", .{@as(u8, if (source_app) 2 else 1)});
    try w.writeAll("0\nAPPID\n5\n71\n330\n70\n100\nAcDbSymbolTableRecord\n100\nAcDbRegAppTableRecord\n2\nACAD\n70\n0\n");
    if (source_app) try w.print("0\nAPPID\n5\n{X}\n330\n{X}\n100\nAcDbSymbolTableRecord\n100\nAcDbRegAppTableRecord\n2\nVWX_SOURCE\n70\n0\n", .{ H_APPID_SOURCE, H_APPID_TABLE });
    try w.writeAll("0\nENDTAB\n");

    // The row copies the reference's `Standard`. The ODA converter adds `ISO-25` to a
    // file with an empty table, because `$MEASUREMENT` is 1. DIMSTYLE rows carry their
    // handle in group 105.
    try w.writeAll("0\nTABLE\n2\nDIMSTYLE\n5\n80\n330\n0\n100\nAcDbSymbolTable\n70\n1\n100\nAcDbDimStyleTable\n");
    try w.print("0\nDIMSTYLE\n105\n{X}\n330\n{X}\n100\nAcDbSymbolTableRecord\n100\nAcDbDimStyleTableRecord\n" ++
        "2\nStandard\n70\n0\n178\n0\n340\n{X}\n0\nENDTAB\n", .{ H_DIMSTYLE, H_DIMSTYLE_TABLE, H_STYLE });
    // One BLOCK_RECORD per block written to BLOCKS, plus model and paper space. A
    // record with no BLOCK behind it corrupts LibreDWG's block handling,
    // so `writeBlocks` writes the `*Paper_Space` BLOCK and ENDBLK beside this row.
    var written: usize = 0;
    for (blocks) |*b| written += @intFromBool(!b.inlined);
    try w.print("0\nTABLE\n2\nBLOCK_RECORD\n5\n90\n330\n0\n100\nAcDbSymbolTable\n70\n{d}\n", .{written + 2});
    for ([_]struct { h: u32, n: []const u8, layout: u32 }{
        .{ .h = H_BR_MODEL, .n = "*Model_Space", .layout = H_LAYOUT_MODEL },
        .{ .h = H_BR_PAPER, .n = "*Paper_Space", .layout = H_LAYOUT_PAPER },
    }) |r| {
        try w.print("0\nBLOCK_RECORD\n5\n{X}\n330\n{X}\n100\nAcDbSymbolTableRecord\n" ++
            "100\nAcDbBlockTableRecord\n2\n{s}\n340\n{X}\n70\n0\n280\n1\n281\n0\n", .{ r.h, H_BLOCKRECORD_TABLE, r.n, r.layout });
    }
    for (blocks) |*b| if (!b.inlined) try writeBlockDef(w, b, H_BLOCKRECORD_TABLE);
    try w.writeAll("0\nENDTAB\n0\nENDSEC\n");
}

/// The BLOCKS section: model space, paper space, then the symbol blocks.
///
/// The order is fixed by the format - a block's contents sit between its `BLOCK` and
/// `ENDBLK` - so the model space block is opened, closed immediately (it has no
/// entities; they live in ENTITIES), and only then does the pre-rendered block body
/// follow. Everything the reference drawing has in model space stays in model space.
/// The BLOCKS section up to the block bodies: the model and paper space blocks.
pub fn writeBlocksStart(w: anytype, blk: u32, eblk: u32) !void {
    try w.writeAll("0\nSECTION\n2\nBLOCKS\n");
    try w.print("0\nBLOCK\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\n0\n100\nAcDbBlockBegin\n" ++
        "2\n{s}\n70\n0\n10\n0.0\n20\n0.0\n30\n0.0\n3\n{s}\n1\n\n", .{ blk, H_BR_MODEL, "*Model_Space", "*Model_Space" });
    try w.print("0\nENDBLK\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\n0\n100\nAcDbBlockEnd\n", .{ eblk, H_BR_MODEL });
    // Group 67 = 1 marks paper space, as in the reference.
    try w.print("0\nBLOCK\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n67\n1\n8\n0\n100\nAcDbBlockBegin\n" ++
        "2\n{s}\n70\n0\n10\n0.0\n20\n0.0\n30\n0.0\n3\n{s}\n1\n\n", .{ H_BLK_PAPER, H_BR_PAPER, "*Paper_Space", "*Paper_Space" });
    try w.print("0\nENDBLK\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n67\n1\n8\n0\n100\nAcDbBlockEnd\n", .{ H_EBLK_PAPER, H_BR_PAPER });
}

/// The OBJECTS section, reduced to the root dictionary and the dictionaries it
/// owns. The R2000+ readers expect this section to exist.
pub fn writeObjects(w: anytype, masks: bool, images: ?*const Images, bbox: [4]f64, have_geom: bool, paper_layout: []const u8) !void {
    try w.writeAll("0\nSECTION\n2\nOBJECTS\n");
    try w.print("0\nDICTIONARY\n5\n{X}\n330\n0\n100\nAcDbDictionary\n281\n1\n3\nACAD_GROUP\n350\n{X}\n", .{ H_ROOT, H_GROUP });
    if (images != null) try w.print("3\nACAD_IMAGE_DICT\n350\n{X}\n3\nACAD_IMAGE_VARS\n350\n{X}\n", .{ H_IMAGE_DICT, H_IMAGE_VARS });
    try w.print("3\nACAD_LAYOUT\n350\n{X}\n3\nACAD_PLOTSTYLENAME\n350\n{X}\n", .{ H_LAYOUT_DICT, H_PLOTSTYLE_DICT });
    if (masks) try w.print("3\nACAD_WIPEOUT_VARS\n350\n{X}\n3\nAcDbVariableDictionary\n350\n{X}\n", .{
        H_WIPEOUT_VARS, H_VAR_DICT,
    });
    try w.print("0\nDICTIONARY\n5\n{X}\n330\n{X}\n100\nAcDbDictionary\n281\n1\n", .{ H_GROUP, H_ROOT });
    try writeLayouts(w, bbox, have_geom, paper_layout);
    // LAYER group 390 points at `Normal`. The reference DWG has the same dictionary and
    // placeholder. The ODA converter creates them when 390 is 0.
    try w.print("0\nACDBDICTIONARYWDFLT\n5\n{X}\n102\n{{ACAD_REACTORS\n330\n{X}\n102\n}}\n330\n{X}\n" ++
        "100\nAcDbDictionary\n281\n1\n3\nNormal\n350\n{X}\n100\nAcDbDictionaryWithDefault\n340\n{X}\n", .{
        H_PLOTSTYLE_DICT, H_ROOT, H_ROOT, H_PLOTSTYLE_NORMAL, H_PLOTSTYLE_NORMAL,
    });
    try w.print("0\nACDBPLACEHOLDER\n5\n{X}\n102\n{{ACAD_REACTORS\n330\n{X}\n102\n}}\n330\n{X}\n", .{
        H_PLOTSTYLE_NORMAL, H_PLOTSTYLE_DICT, H_PLOTSTYLE_DICT,
    });
    // AutoCAD draws and plots a frame around every WIPEOUT while WIPEOUTFRAME is 1, its
    // initial value. The reference sets it to 0 in both records, and so does ezdxf's add_wipeout.
    if (masks) {
        try w.print("0\nWIPEOUTVARIABLES\n5\n{X}\n102\n{{ACAD_REACTORS\n330\n{X}\n102\n}}\n330\n{X}\n" ++
            "100\nAcDbWipeoutVariables\n70\n0\n", .{ H_WIPEOUT_VARS, H_ROOT, H_ROOT });
        try w.print("0\nDICTIONARY\n5\n{X}\n102\n{{ACAD_REACTORS\n330\n{X}\n102\n}}\n330\n{X}\n" ++
            "100\nAcDbDictionary\n281\n1\n3\nWIPEOUTFRAME\n350\n{X}\n", .{ H_VAR_DICT, H_ROOT, H_ROOT, H_VAR_WIPEOUTFRAME });
        try w.print("0\nDICTIONARYVAR\n5\n{X}\n102\n{{ACAD_REACTORS\n330\n{X}\n102\n}}\n330\n{X}\n" ++
            "100\nDictionaryVariables\n280\n0\n1\n0\n", .{ H_VAR_WIPEOUTFRAME, H_VAR_DICT, H_VAR_DICT });
    }
    if (images) |im| try im.writeObjects(w);
    try w.writeAll("0\nENDSEC\n");
}

/// The `Model` and paper (`Layout1` or the active sheet layer's name) layouts and their
/// dictionary, with the fields of the
/// reference's two records. The reference's plot settings name no device, so the
/// paper size is the only print setting carried. `Layout1` is empty in the reference,
/// and its extents are the `(1e20, -1e20)` placeholder that AutoCAD uses for a layout
/// with none. Its one VIEWPORT is `paperViewport`.
///
/// `Model` carries the drawing's own extents, which the reference's `Model` also carries:
/// `14`/`24` its lower corner and `15`/`25` its upper. They are the same rectangle the
/// header holds, taken after block contents are folded in, so a viewer that zooms to the
/// layout's extents and one that uses `$EXTMIN`/`$EXTMAX` land in the same place.
fn writeLayouts(w: anytype, bbox: [4]f64, have_geom: bool, paper_layout: []const u8) !void {
    const paper_first = std.ascii.orderIgnoreCase(paper_layout, "Model") == .lt;
    const first_name = if (paper_first) paper_layout else "Model";
    const first_h = if (paper_first) H_LAYOUT_PAPER else H_LAYOUT_MODEL;
    const second_name = if (paper_first) "Model" else paper_layout;
    const second_h = if (paper_first) H_LAYOUT_MODEL else H_LAYOUT_PAPER;
    try w.print("0\nDICTIONARY\n5\n{X}\n102\n{{ACAD_REACTORS\n330\n{X}\n102\n}}\n330\n{X}\n" ++
        "100\nAcDbDictionary\n281\n1\n3\n{s}\n350\n{X}\n3\n{s}\n350\n{X}\n", .{
        H_LAYOUT_DICT, H_ROOT, H_ROOT, first_name, first_h, second_name, second_h,
    });
    const layouts = [_]struct {
        h: u32,
        name: []const u8,
        paper: []const u8,
        margins: []const u8,
        size: []const u8,
        flags: []const u8,
        tab: u8,
        limits: []const u8,
        block: u32,
        view: u32,
    }{
        .{
            .h = H_LAYOUT_PAPER,
            .name = paper_layout,
            .paper = "ISO_A4_(210.00_x_297.00_MM)",
            .margins = "40\n7.5\n41\n20.0\n42\n7.5\n43\n20.0\n",
            .size = "44\n210.0\n45\n297.0\n",
            .flags = "70\n688\n72\n1\n73\n1\n74\n5\n7\n\n75\n16\n",
            .tab = 1,
            .limits = "10\n-20.0\n20\n-7.5\n11\n277.0\n21\n202.5\n",
            .block = H_BR_PAPER,
            .view = H_VIEWPORT_PAPER,
        },
        .{
            .h = H_LAYOUT_MODEL,
            .name = "Model",
            .paper = "Letter_(8.50_x_11.00_Inches)",
            .margins = "40\n6.35\n41\n6.35\n42\n6.35000508\n43\n6.35000508\n",
            .size = "44\n215.9\n45\n279.4\n",
            .flags = "70\n1712\n72\n0\n73\n0\n74\n0\n7\n\n75\n0\n",
            .tab = 0,
            .limits = "10\n0.0\n20\n0.0\n11\n12.0\n21\n9.0\n",
            .block = H_BR_MODEL,
            .view = H_VPORT,
        },
    };
    const empty = [4]f64{ 1.0e20, 1.0e20, -1.0e20, -1.0e20 };
    for (layouts) |l| {
        // Only `Model` carries the drawing's extents. `Layout1` keeps the placeholder, which
        // is what the reference's `Layout1` holds. A document with nothing drawn has no
        // extents to state, so it keeps the placeholder too.
        const ex = if (l.tab == 0 and have_geom) bbox else empty;
        try w.print("0\nLAYOUT\n5\n{X}\n102\n{{ACAD_REACTORS\n330\n{X}\n102\n}}\n330\n{X}\n" ++
            "100\nAcDbPlotSettings\n1\n\n2\nnone_device\n4\n{s}\n6\n\n{s}{s}" ++
            "46\n0.0\n47\n0.0\n48\n0.0\n49\n0.0\n140\n0.0\n141\n0.0\n142\n1.0\n143\n1.0\n{s}" ++
            "76\n0\n77\n2\n78\n300\n147\n1.0\n148\n0.0\n149\n0.0\n" ++
            "100\nAcDbLayout\n1\n{s}\n70\n1\n71\n{d}\n{s}12\n0.0\n22\n0.0\n32\n0.0\n" ++
            "14\n{d:.6}\n24\n{d:.6}\n34\n1.0E+20\n15\n{d:.6}\n25\n{d:.6}\n35\n-1.0E+20\n" ++
            "146\n0.0\n13\n0.0\n23\n0.0\n33\n0.0\n16\n1.0\n26\n0.0\n36\n0.0\n17\n0.0\n27\n1.0\n37\n0.0\n" ++
            "76\n0\n330\n{X}\n331\n{X}\n", .{
            l.h,     H_LAYOUT_DICT, H_LAYOUT_DICT, l.paper, l.margins, l.size, l.flags,
            l.name,  l.tab,         l.limits,      ex[0],   ex[1],     ex[2],  ex[3],
            l.block, l.view,
        });
    }
}

/// The paper-space viewport of `Layout1`, with the reference's fields. Viewport ID 1
/// (group 69) is the layout's own view of paper space. Its view centre (12, 22) equals
/// its centre (10, 20), so it shows the sheet and no part of the model. The reference's
/// visual-style (348) and sun (361) handles are left out, because this writer has
/// neither object.
pub fn writePaperViewport(w: anytype) !void {
    try w.print("0\nVIEWPORT\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n67\n1\n8\n0\n100\nAcDbViewport\n" ++
        "10\n128.5\n20\n97.5\n30\n0.0\n40\n314.226\n41\n222.18\n68\n1\n69\n1\n" ++
        "12\n128.5\n22\n97.5\n13\n0.0\n23\n0.0\n14\n10.0\n24\n10.0\n15\n10.0\n25\n10.0\n" ++
        "16\n0.0\n26\n0.0\n36\n1.0\n17\n0.0\n27\n0.0\n37\n0.0\n42\n50.0\n43\n0.0\n44\n0.0\n" ++
        "45\n222.18\n50\n0.0\n51\n0.0\n72\n100\n90\n557152\n1\n\n281\n0\n71\n1\n74\n0\n" ++
        "110\n0.0\n120\n0.0\n130\n0.0\n111\n1.0\n121\n0.0\n131\n0.0\n112\n0.0\n122\n1.0\n132\n0.0\n" ++
        "79\n0\n146\n0.0\n170\n0\n61\n5\n292\n1\n282\n1\n141\n0.0\n142\n0.0\n63\n256\n", .{ H_VIEWPORT_PAPER, H_BR_PAPER });
}

/// One name-table row's slice of `NameTable.bytes`.
pub const NameEntry = struct { off: u32, len: u32 };

/// The document's name table: td55, a sequence of `[u32 ref][u32 byte
/// length][UTF-16LE name]` entries at `+92`.
///
/// A node is named by matching its **own ref number** (the `u16` at `+0x1a`) against
/// an entry's `ref` field. That indirection is why the obvious searches fail: the
/// name is not a field of the named record and not in its children either. Layer
/// names and symbol names both resolve this way, and it is the same mechanism that
/// makes attribution hard.
pub const NameTable = struct {
    /// Names are stored as UTF-8 for `dxf`, and as ASCII for the `solid` report, which writes
    /// ASCII: there a code point above 0x7E becomes `?`. A control character becomes `?` in both, and so
    /// does a lone surrogate in UTF-8. `lossy` counts the characters that became `?`.
    bytes: ArrayList(u8) = .empty,
    index: std.AutoHashMap(u32, NameEntry) = undefined,
    entries: usize = 0,
    lossy: usize = 0,

    pub fn deinit(self: *NameTable, gpa: Allocator) void {
        self.bytes.deinit(gpa);
        self.index.deinit();
    }

    pub fn get(self: *const NameTable, ref: u32) ?[]const u8 {
        const e = self.index.get(ref) orelse return null;
        return self.bytes.items[e.off .. e.off + e.len];
    }
};

/// Read the td55 name table at `off`.
///
/// One entry array at `+92`, `declared` = `u32` at `+88`, and the count includes a
/// header row, so a whole table has `declared - 1` entries. What moves between
/// format generations is not the start but the *padding*: the array may carry runs
/// of zero words between entries (8 bytes after the first entry in one document,
/// and 8 before the first in another).
///
/// Terminating the walk on the first zero length reads 1 entry out of 384 in such a
/// document. Every one of its symbol definitions then misses the table and every
/// block in the export is named `VW_BLOCK_<address>` instead of a real name. The
/// declared count is what catches that: skipping the zero runs reproduces
/// `declared - 1` on all four documents measured, at `+92` every time (163 of 164,
/// 384 of 385, 179 of 180 and 735 of 736).
///
/// A record too small to hold even one entry returns null, so a malformed document
/// degrades to generated names rather than failing the export.
pub fn parseNameTable(gpa: Allocator, io: Io, stream: []const u8, off: usize, size: usize, warn: bool, utf8: bool) !?NameTable {
    if (size < 104 or off + size > stream.len) return null;
    const declared = std.mem.readInt(u32, stream[off + 88 ..][0..4], .little);
    if (declared == 0) return null;
    const want = declared - 1;
    const t = try readNameEntries(gpa, stream, off + 92, off + size, want, utf8);
    // Read short and the export stops naming things, which is a failure that looks
    // like a document with no names rather than like a parser bug: every block comes
    // out as `VW_BLOCK_<address>` and every class as a number. One document loses 382
    // of its 384 names this way with no other sign. The declared count is the one
    // figure that can tell, and it is the reason it is read at all.
    if (warn) if (t) |tt| if (tt.entries != want) eprint(io, "vwx-export: name table at {x}: {d} of {d} entries read; names past that point are generated\n", .{ off, tt.entries, want });
    return t;
}

/// Parse the entry array starting at `start`, bounded by `end`, expecting `want`. With `utf8`
/// each name is UTF-8, else ASCII (`NameTable`).
///
/// A run of zero words between entries is padding and is stepped over. It cannot be
/// an entry: a length of zero has nothing to read a name from, and an entry with a
/// zero length is not written at all.
fn readNameEntries(gpa: Allocator, stream: []const u8, start: usize, end: usize, want: u32, utf8: bool) !?NameTable {
    var t = NameTable{ .index = std.AutoHashMap(u32, NameEntry).init(gpa) };
    var p = start;
    while (p + 8 <= end and t.entries < want) {
        const ref = std.mem.readInt(u32, stream[p..][0..4], .little);
        const blen = @as(usize, std.mem.readInt(u32, stream[p + 4 ..][0..4], .little));
        if (ref == 0 and blen == 0) {
            // Two zero words, and the step is eight bytes rather than four. Stepping
            // four lands on the second zero word, where the pair reads as
            // `ref 0, length 8` - not a zero pair, so the walk reads a name out of
            // the padding and then terminates on the garbage. That desynchronisation
            // reads 2 entries out of 385 in one document.
            p += 8;
            continue;
        }
        // The length bound is a sanity check as much as a bounds check: a name is
        // short, so a huge one means this is not an entry and the walk must stop
        // rather than read to the end of the record looking for a coincidence.
        if (blen == 0 or blen % 2 != 0 or blen > 512 or p + 8 + blen > end) break;
        const s: u32 = @intCast(t.bytes.items.len);
        var q: usize = 0;
        while (q < blen) : (q += 2) {
            const ch = std.mem.readInt(u16, stream[p + 8 + q ..][0..2], .little);
            if (ch == 0) break;
            if (utf8 and ch >= 0x20 and ch != 0x7F) {
                var cp: u21 = ch;
                if (ch >= 0xD800 and ch <= 0xDBFF and q + 4 <= blen) {
                    const lo = std.mem.readInt(u16, stream[p + 8 + q + 2 ..][0..2], .little);
                    if (lo >= 0xDC00 and lo <= 0xDFFF) {
                        cp = 0x10000 + ((@as(u21, ch) - 0xD800) << 10) + (lo - 0xDC00);
                        q += 2;
                    }
                }
                var buf: [4]u8 = undefined;
                if (std.unicode.utf8Encode(cp, &buf)) |n| {
                    try t.bytes.appendSlice(gpa, buf[0..n]);
                    continue;
                } else |_| {}
            } else if (!utf8 and ch >= 0x20 and ch <= 0x7E) {
                try t.bytes.append(gpa, @intCast(ch));
                continue;
            }
            t.lossy += 1;
            try t.bytes.append(gpa, '?');
        }
        const len: u32 = @intCast(t.bytes.items.len - s);
        if (len != 0) try t.index.put(ref, .{ .off = s, .len = len });
        t.entries += 1;
        p += 8 + blen;
    }
    if (t.entries == 0) {
        t.deinit(gpa);
        return null;
    }
    return t;
}

/// One symbol definition that the instance walk actually used.
///
/// Only definitions an INSERT points at get a `BLOCK`: emitting every definition of a
/// document would declare blocks that nothing references, and an unreferenced
/// `BLOCK_RECORD` is exactly the shape that corrupted LibreDWG's block handling.
/// td86: a plug-in object, whose geometry the application generates from
/// its parameters and stores as the node's children. `emitPluginDefinition` draws them.
pub const parametric_node: u8 = 86;

/// td10, a text. Named because two walks treat it specially: the layer walk by the
/// drawn-text rule, and `emitPluginDefinition`, which skips it.
pub const text_node: u8 = 10;

/// td24, an extrude, and td84, a CSG tree. Their 2D children are the profile of an extrusion
/// and the operands of a boolean, so the layer walk does not descend into either. In one
/// document that descent writes 16 polylines the reference does not have: 14 on its roof
/// print layer and 1 on its ground-floor print layer, where the reference draws only
/// `3DSOLID`s, and 1 on its ground-floor design layer. The ground-floor print-layer one
/// repeats an outline of the ground-floor design layer at 2 mm.
pub const extrude_node: u8 = 24;

pub const layer_link_node: u8 = 29;

pub const csg_tree_node: u8 = 84;

pub const BlockDef = struct {
    /// Symbol definitions use their saved address. Anonymous group containers use
    /// their decoded stream offset because a group (td11) has no reference-list address.
    addr: u64,
    /// A group container is walked through the terminator-delimited tree rather than
    /// the owner-address graph used by symbol definitions.
    container: bool = false,
    /// True for a plug-in object. It is set with `container`, and the body walk is
    /// `emitPluginDefinition`.
    parametric: bool = false,
    /// True for a group of a hidden class (`hideClasses`). It is set with `container`. The
    /// export writes no BLOCK and no INSERT for it, and `emitContainerDefinition` writes its
    /// children in the block of its container.
    inlined: bool = false,
    name_buf: [128]u8 = undefined,
    name_len: usize = 0,
    /// The length of the name before `uniqueName` appended a suffix.
    base_len: usize = 0,
    /// The character `uniqueName` put before the number.
    sep: u8 = '_',
    /// The trailing spaces that `dxfName` trimmed from the name-table entry.
    trail: u8 = 0,
    /// The name-table entry, set only when `dxfName` replaced a character in it.
    raw: []const u8 = "",
    record_handle: u32 = 0,
    block_handle: u32 = 0,
    end_handle: u32 = 0,
    /// How many times the walk *reached* this definition, which is deliberately not
    /// called an instance count because it is not one.
    ///
    /// It over-counts, by more than a rounding error: a seat symbol of one document is reached 360
    /// times and placed 90, a factor of four, because a definition is walked as well as
    /// instanced and the plug-in copies of it are walked again. It under-counts nothing -
    /// every placement is preceded by a reach - but a reach is not an instance. The
    /// output says `reached` for it, and `placed` sits beside it as the number that is exact.
    instances: usize = 0,
    /// `INSERT`s actually written that name this block, wherever they sit: model space,
    /// or nested inside another block definition.
    placed: usize = 0,
    entities: usize = 0,
    /// Where `PlanWriter.writeBlockBodies` wrote the block, from its BLOCK to its ENDBLK, as
    /// offsets into the text it wrote, and the ATTDEFs it wrote there.
    text_lo: usize = 0,
    text_hi: usize = 0,
    attdefs: usize = 0,
    /// The `calloutLeader` of a Callout plug-in that caches no drawing. Its block holds that
    /// leader alone, as `PlanWriter.writeLeader` writes it.
    leader: ?[3]f64 = null,
    /// How a symbol definition draws its solids in plan, set by `assignPlanModes` before any
    /// `INSERT` that names the block is written.
    plan_mode: PlanMode = .none,
    plan_checked: bool = false,
    /// Set by `assignPlanModes` when the definition draws only 3D by `definitionDraws3dOnly`.
    /// R4 omits an instance of such a definition in a definition or plug-in that draws 2D.
    three_d_only: bool = false,
    /// The placement accounting of a `three_d_only` definition that `vwx-export dxf` reports.
    m3d: M3dDef = .{},
    /// Set by `assignFullParents` when the definition or plug-in draws through symbol instances
    /// alone and each names a block on the `full` or `wire` path, or another such parent. A
    /// tilted instance of it is placed by its full 3D transform.
    full_parent: bool = false,
    parent_checked: bool = false,
    /// The x and y extent of this definition's 2D entities in block coordinates, taken by the
    /// definition walk. `foldExtents` adds the blocks placed inside this one to `box3`
    /// afterwards, because the child may be walked after the parent. A minimum above its
    /// maximum marks a box that nothing has grown.
    bbox: [4]f64 = .{ std.math.inf(f64), std.math.inf(f64), -std.math.inf(f64), -std.math.inf(f64) },
    /// The x, y and z extent of the 3D POLYLINE entities and of the nested placements, as
    /// minimum then maximum. `bbox` holds the 2D entities, which lie at z = 0.
    box3: [6]f64 = .{ std.math.inf(f64), std.math.inf(f64), std.math.inf(f64), -std.math.inf(f64), -std.math.inf(f64), -std.math.inf(f64) },
    /// `ExtRec.prims[ext_lo..ext_hi]` are the primitives that the definition walk wrote in this
    /// block, in block coordinates.
    ext_lo: usize = 0,
    ext_hi: usize = 0,

    pub fn name(self: *const BlockDef) []const u8 {
        return self.name_buf[0..self.name_len];
    }
};

/// Counts of one 3D-only symbol definition, taken by the walks that write its block and its
/// INSERTs. A body is a td24 or td84 node of the definition. A component is one closed shell
/// that `readPrism`, `readMultiPrism` or `readCsg` returns for a body. Each component is one
/// `3DSOLID` in the definition's block, written once however often the block is placed.
pub const M3dDef = struct {
    bodies: usize = 0,
    components: usize = 0,
    /// Bodies whose decoder returned no shell. `prism` and `csg` hold the causes.
    declined: usize = 0,
    prism: [@typeInfo(PrismDecline).@"enum".fields.len]usize = @splat(0),
    csg: [@typeInfo(CsgDecline).@"enum".fields.len]usize = @splat(0),
    /// Instance nodes of this definition that a walk reached and wrote no INSERT for, by cause.
    /// `hybrid_plugin` is `pluginOmitsInstances3dOnly`, `hybrid_definition` is
    /// `definitionOmits3dOnly`, `cycle` is `insertCloses` and `nonfinite` is a NaN or infinite
    /// matrix or translation in `writeSymbolInsert`.
    hybrid_plugin: usize = 0,
    hybrid_definition: usize = 0,
    cycle: usize = 0,
    nonfinite: usize = 0,
    /// The stream offset of the first container whose walk omitted an instance, 0 for none.
    first_omitter: usize = 0,
    /// Written INSERTs of this block whose matrix has a negative z scale. `writeInsertPlaced`
    /// writes the length of the z row as group 43, so such a `3DSOLID` is drawn unmirrored in z.
    z_mirrored: usize = 0,
};

/// The count of model-space placements of each block: 1 for each model-space INSERT, plus the
/// count of the block that holds each nested INSERT. `insertCycle` has found no cycle in
/// `placements`. A count saturates at the u64 maximum.
pub fn worldPlacements(gpa: Allocator, nblocks: usize, placements: []const Placement) ![]u64 {
    const world = try gpa.alloc(u64, nblocks);
    errdefer gpa.free(world);
    @memset(world, 0);
    const indeg = try gpa.alloc(u32, nblocks);
    defer gpa.free(indeg);
    @memset(indeg, 0);
    const first = try gpa.alloc(u32, nblocks + 1);
    defer gpa.free(first);
    @memset(first, 0);
    for (placements) |p| {
        if (p.parent) |par| {
            first[par + 1] += 1;
            indeg[p.child] += 1;
        } else world[p.child] +|= 1;
    }
    for (0..nblocks) |b| first[b + 1] += first[b];
    const kids = try gpa.alloc(u32, first[nblocks]);
    defer gpa.free(kids);
    const fill = try gpa.dupe(u32, first[0..nblocks]);
    defer gpa.free(fill);
    for (placements) |p| if (p.parent) |par| {
        kids[fill[par]] = @intCast(p.child);
        fill[par] += 1;
    };
    var queue = try std.ArrayList(u32).initCapacity(gpa, nblocks);
    defer queue.deinit(gpa);
    for (0..nblocks) |b| if (indeg[b] == 0) queue.appendAssumeCapacity(@intCast(b));
    var qi: usize = 0;
    while (qi < queue.items.len) : (qi += 1) {
        const b = queue.items[qi];
        for (kids[first[b]..first[b + 1]]) |c| {
            world[c] +|= world[b];
            indeg[c] -= 1;
            if (indeg[c] == 0) queue.appendAssumeCapacity(c);
        }
    }
    return world;
}

/// The identity occurrence of a model-space row.
pub const model_world = export_report.World{ .scale_min = 1, .scale_max = 1, .bound = .composite, .mirrored = 0, .nonuniform = 0, .classes = &.{.{ .count = 1, .mirrored = false, .scale_min = 1, .scale_max = 1 }} };

/// The smallest and largest singular values of the row-vector matrix `m`. Cyclic Jacobi
/// rotations diagonalize m·mᵀ, and the singular values are the square roots of its
/// eigenvalues.
fn singular3(m: [9]f64) [2]f64 {
    var s: [3][3]f64 = undefined;
    for (0..3) |i| for (0..3) |j| {
        s[i][j] = m[3 * i] * m[3 * j] + m[3 * i + 1] * m[3 * j + 1] + m[3 * i + 2] * m[3 * j + 2];
    };
    var sweep: usize = 0;
    while (sweep < 64) : (sweep += 1) {
        const off = s[0][1] * s[0][1] + s[0][2] * s[0][2] + s[1][2] * s[1][2];
        const diag = s[0][0] * s[0][0] + s[1][1] * s[1][1] + s[2][2] * s[2][2];
        if (!(off > 1e-32 * diag)) break;
        for ([_][2]usize{ .{ 0, 1 }, .{ 0, 2 }, .{ 1, 2 } }) |pq| {
            const p = pq[0];
            const q = pq[1];
            if (s[p][q] == 0) continue;
            const theta = (s[q][q] - s[p][p]) / (2 * s[p][q]);
            const t = @as(f64, if (theta < 0) -1 else 1) / (@abs(theta) + @sqrt(theta * theta + 1));
            const c = 1 / @sqrt(t * t + 1);
            const sn = t * c;
            for (0..3) |k| {
                const kp = s[k][p];
                const kq = s[k][q];
                s[k][p] = c * kp - sn * kq;
                s[k][q] = sn * kp + c * kq;
            }
            for (0..3) |k| {
                const pk = s[p][k];
                const qk = s[q][k];
                s[p][k] = c * pk - sn * qk;
                s[q][k] = sn * pk + c * qk;
            }
        }
    }
    const lo = @min(s[0][0], s[1][1], s[2][2]);
    const hi = @max(s[0][0], s[1][1], s[2][2]);
    return .{ @sqrt(@max(lo, 0)), @sqrt(@max(hi, 0)) };
}

/// `export_report.Row.rounding` of a `writePolyface` mesh in a document of unit factor `k`.
pub fn polyfaceRounding(k: f64) f64 {
    return @sqrt(3.0) * 0.5 * std.math.pow(f64, 10, -@as(f64, export_report.polyface_decimals)) / k;
}

pub fn det3(m: [9]f64) f64 {
    return m[0] * (m[4] * m[8] - m[5] * m[7]) - m[1] * (m[3] * m[8] - m[5] * m[6]) + m[2] * (m[3] * m[7] - m[4] * m[6]);
}

/// The product of row-vector matrices `a` then `b`. A child block point maps through its
/// INSERT matrix `a` into the parent block and through `b` into model space.
fn mul3(a: [9]f64, b: [9]f64) [9]f64 {
    var r: [9]f64 = undefined;
    for (0..3) |i| for (0..3) |j| {
        r[3 * i + j] = a[3 * i] * b[j] + a[3 * i + 1] * b[3 + j] + a[3 * i + 2] * b[6 + j];
    };
    return r;
}

/// The model-space occurrences of one block during `worldOccurrences`. `mats` maps the bit
/// pattern of each distinct composed matrix to its occurrence count. `sign` counts the
/// occurrences with a positive and a negative determinant.
const BlockOccurrences = struct {
    mats: std.AutoArrayHashMapUnmanaged([9]u64, u64) = .empty,
    over: bool = false,
    pmin: f64 = std.math.inf(f64),
    pmax: f64 = 0,
    sign: [2]u64 = .{ 0, 0 },

    pub fn add(o: *BlockOccurrences, gpa: Allocator, m: [9]f64, n: u64) !void {
        if (o.over) return;
        const gop = try o.mats.getOrPut(gpa, @bitCast(m));
        gop.value_ptr.* = if (gop.found_existing) gop.value_ptr.* +| n else n;
        if (o.mats.count() > export_report.occurrence_cap) {
            o.over = true;
            o.mats.clearAndFree(gpa);
        }
    }

    /// Add the occurrences of `from` placed through the INSERT matrix `m`.
    pub fn through(o: *BlockOccurrences, gpa: Allocator, from: *const BlockOccurrences, m: [9]f64) !void {
        const sv = singular3(m);
        o.pmin = @min(o.pmin, from.pmin * sv[0]);
        o.pmax = @max(o.pmax, from.pmax * sv[1]);
        const flip = det3(m) < 0;
        o.sign[0] +|= from.sign[@intFromBool(flip)];
        o.sign[1] +|= from.sign[@intFromBool(!flip)];
        if (from.over) {
            o.over = true;
            o.mats.clearAndFree(gpa);
            return;
        }
        var it = from.mats.iterator();
        while (it.next()) |kv| try o.add(gpa, mul3(m, @bitCast(kv.key_ptr.*)), kv.value_ptr.*);
    }
};

/// The `export_report.World` of each block, or null for a block that no INSERT chain from
/// model space places. `insertCycle` has found no cycle in `placements`. The blocks are
/// visited parents first, as in `worldPlacements`. `arena` holds the classes.
pub fn worldOccurrences(gpa: Allocator, arena: Allocator, nblocks: usize, placements: []const Placement) ![]?export_report.World {
    const occ = try gpa.alloc(BlockOccurrences, nblocks);
    @memset(occ, .{});
    defer {
        for (occ) |*o| o.mats.deinit(gpa);
        gpa.free(occ);
    }
    const indeg = try gpa.alloc(u32, nblocks);
    defer gpa.free(indeg);
    @memset(indeg, 0);
    const first = try gpa.alloc(u32, nblocks + 1);
    defer gpa.free(first);
    @memset(first, 0);
    var model = BlockOccurrences{ .pmin = 1, .pmax = 1, .sign = .{ 1, 0 } };
    defer model.mats.deinit(gpa);
    try model.add(gpa, .{ 1, 0, 0, 0, 1, 0, 0, 0, 1 }, 1);
    for (placements) |p| {
        if (p.parent) |par| {
            first[par + 1] += 1;
            indeg[p.child] += 1;
        } else try occ[p.child].through(gpa, &model, p.m);
    }
    for (0..nblocks) |b| first[b + 1] += first[b];
    const kids = try gpa.alloc(u32, first[nblocks]);
    defer gpa.free(kids);
    const fill = try gpa.dupe(u32, first[0..nblocks]);
    defer gpa.free(fill);
    for (placements, 0..) |p, pi| if (p.parent) |par| {
        kids[fill[par]] = @intCast(pi);
        fill[par] += 1;
    };
    var queue = try std.ArrayList(u32).initCapacity(gpa, nblocks);
    defer queue.deinit(gpa);
    for (0..nblocks) |b| if (indeg[b] == 0) queue.appendAssumeCapacity(@intCast(b));
    var qi: usize = 0;
    while (qi < queue.items.len) : (qi += 1) {
        const b = queue.items[qi];
        for (kids[first[b]..first[b + 1]]) |pi| {
            const c = placements[pi].child;
            try occ[c].through(gpa, &occ[b], placements[pi].m);
            indeg[c] -= 1;
            if (indeg[c] == 0) queue.appendAssumeCapacity(@intCast(c));
        }
    }
    const out = try gpa.alloc(?export_report.World, nblocks);
    errdefer gpa.free(out);
    var classes: std.ArrayList(export_report.Occurrence) = .empty;
    defer classes.deinit(gpa);
    for (occ, out) |*o, *r| {
        if (o.sign[0] == 0 and o.sign[1] == 0) {
            r.* = null;
            continue;
        }
        if (o.over) {
            r.* = .{ .scale_min = o.pmin, .scale_max = o.pmax, .bound = .product, .mirrored = o.sign[1], .nonuniform = null };
            continue;
        }
        var w = export_report.World{ .scale_min = std.math.inf(f64), .scale_max = 0, .bound = .composite, .mirrored = o.sign[1], .nonuniform = 0 };
        classes.clearRetainingCapacity();
        var it = o.mats.iterator();
        while (it.next()) |kv| {
            const m: [9]f64 = @bitCast(kv.key_ptr.*);
            const sv = singular3(m);
            w.scale_min = @min(w.scale_min, sv[0]);
            w.scale_max = @max(w.scale_max, sv[1]);
            if (sv[1] - sv[0] > 1e-9 * sv[1]) w.nonuniform.? +|= kv.value_ptr.*;
            const mirrored = det3(m) < 0;
            for (classes.items) |*c| {
                if (c.mirrored == mirrored and @abs(c.scale_min - sv[0]) <= 1e-9 * c.scale_max and @abs(c.scale_max - sv[1]) <= 1e-9 * c.scale_max) {
                    c.count +|= kv.value_ptr.*;
                    break;
                }
            } else try classes.append(gpa, .{ .count = kv.value_ptr.*, .mirrored = mirrored, .scale_min = sv[0], .scale_max = sv[1] });
        }
        if (classes.items.len <= export_report.class_cap) {
            std.mem.sort(export_report.Occurrence, classes.items, {}, struct {
                pub fn lt(_: void, x: export_report.Occurrence, y: export_report.Occurrence) bool {
                    if (x.mirrored != y.mirrored) return !x.mirrored;
                    if (x.scale_max != y.scale_max) return x.scale_max < y.scale_max;
                    return x.scale_min < y.scale_min;
                }
            }.lt);
            w.classes = try arena.dupe(export_report.Occurrence, classes.items);
        }
        r.* = w;
    }
    return out;
}

/// Decompose the instance's matrix into the rotation and scale a DXF `INSERT` can
/// carry.
///
/// A DXF INSERT maps a block point as `insert + R(angle) * (sx*lx, sy*ly)`, so the
/// stored local x axis `(m0, m1)` must equal `sx * (cos a, sin a)`. Round-tripping
/// from a pure 2x2 is exact only when the matrix is orthogonal up to scale; a shear
/// would need the geometry expanded by hand instead. In this document all 51
/// instances are orthogonal with determinant +1 or -1, so 21 are mirrors and are
/// carried by a negative `sx`.
pub fn decompose(m: [9]f64) struct { rot_deg: f64, sx: f64, sy: f64 } {
    const r0 = @sqrt(m[0] * m[0] + m[1] * m[1]);
    const r1 = @sqrt(m[3] * m[3] + m[4] * m[4]);
    const det = m[0] * m[4] - m[1] * m[3];
    const rad = if (det >= 0)
        std.math.atan2(m[1], m[0])
    else
        std.math.atan2(-m[1], -m[0]);
    return .{
        .rot_deg = rad * 180.0 / std.math.pi,
        .sx = if (det >= 0) r0 else -r0,
        .sy = r1,
    };
}

/// The DXF INSERT fields of a full 3D instance matrix: the extrusion normal `n` (210/220/230),
/// its OCS basis `ax`, `ay`, the rotation about `n` in degrees (50) and the signed scales
/// (41/42/43), and the insertion point `ins` in the OCS (10/20/30).
pub const FullPlacement = struct { n: [3]f64, ax: [3]f64, ay: [3]f64, rot_deg: f64, s: [3]f64, ins: [3]f64 };

/// `f` as the Vectorworks references write an INSERT of a turned layer or a mirrored INSERT: a
/// mirror as a negative x scale with the angle turned by 180, and the angle in [0, 360).
pub fn turnedFields(f_in: FullPlacement) FullPlacement {
    var f = f_in;
    if (f.s[1] < 0) {
        f.s[0] = -f.s[0];
        f.s[1] = -f.s[1];
        f.rot_deg += 180;
    }
    f.rot_deg = @mod(f.rot_deg, 360);
    return f;
}

/// The OCS x and y axes of the extrusion normal `n`, a unit vector, by the DXF arbitrary-axis
/// algorithm: x is (0, 1, 0) × n when |n.x| and |n.y| are both below 1/64, and (0, 0, 1) × n
/// otherwise. y is n × x.
pub fn arbitraryAxis(n: [3]f64) [2][3]f64 {
    const near_z = @abs(n[0]) < 1.0 / 64.0 and @abs(n[1]) < 1.0 / 64.0;
    const ax = unit3(cross3(if (near_z) .{ 0, 1, 0 } else .{ 0, 0, 1 }, n));
    return .{ ax, cross3(n, ax) };
}

/// Decompose an instance matrix, row-major with local point p placed at `p M + t` (the column
/// form `Mᵀp + t` that `placementOf` documents), into the fields of a DXF INSERT with an
/// extrusion normal. A DXF INSERT maps a block point to `B (Rz(rot) S p + ins)`, where B holds
/// the OCS axes as columns. Row i of M is the image of local axis i, so the normal is row 2
/// over its length, local x is row 0 at angle `rot` in the OCS plane, and local y is the
/// perpendicular with a signed scale. A mirror is carried by a negative y scale. `t` is the
/// translation in drawing units, already multiplied by the unit factor, and `ins` is `t`
/// projected on the OCS axes.
///
/// Returns null, with the cause in `why`, for a nonfinite matrix, an axis shorter than 1e-9 of
/// the longest, or a matrix whose rebuilt rows differ from its own by more than 1e-9 of the
/// longest axis. The last case is a shear: rows that are not mutually perpendicular. A NaN or
/// infinite component of `t` or of `ins` returns null with `nonfinite_translation`. The unit
/// factor or the projection can overflow a finite stored translation to infinity.
pub fn decomposeFull(m: [9]f64, t: [3]f64, why: *PlanDecline) ?FullPlacement {
    for (m) |x| if (!std.math.isFinite(x)) {
        why.* = .nonfinite_matrix;
        return null;
    };
    const r = [3][3]f64{ m[0..3].*, m[3..6].*, m[6..9].* };
    const len = [3]f64{ len3(r[0]), len3(r[1]), len3(r[2]) };
    const big = @max(len[0], len[1], len[2]);
    if (!(@min(len[0], len[1], len[2]) > 1e-9 * big)) {
        why.* = .singular;
        return null;
    }
    const n = [3]f64{ r[2][0] / len[2], r[2][1] / len[2], r[2][2] / len[2] };
    const b = arbitraryAxis(n);
    const a = std.math.atan2(dot3(r[0], b[1]), dot3(r[0], b[0]));
    const c = @cos(a);
    const s = @sin(a);
    var xdir: [3]f64 = undefined;
    var ydir: [3]f64 = undefined;
    for (0..3) |i| {
        xdir[i] = c * b[0][i] + s * b[1][i];
        ydir[i] = -s * b[0][i] + c * b[1][i];
    }
    const sy = dot3(r[1], ydir);
    for (0..3) |i| {
        const back = [3]f64{ len[0] * xdir[i], sy * ydir[i], len[2] * n[i] };
        for (0..3) |row| if (!(@abs(back[row] - r[row][i]) <= 1e-9 * big)) {
            why.* = .shear;
            return null;
        };
    }
    const ins = [3]f64{ dot3(t, b[0]), dot3(t, b[1]), dot3(t, n) };
    for (t ++ ins) |x| if (!std.math.isFinite(x)) {
        why.* = .nonfinite_translation;
        return null;
    };
    return .{ .n = n, .ax = b[0], .ay = b[1], .rot_deg = a * 180.0 / std.math.pi, .s = .{ len[0], sy, len[2] }, .ins = ins };
}

/// A block placed somewhere: in model space, or inside another definition.
///
/// The extent a viewer is shown comes from the drawing, and a block's contents are part of the
/// drawing. A document's rightmost geometry can sit inside a block, and the reference's own
/// `$EXTMAX` reaches it, so the extents have to be taken through these placements rather than from
/// the insertion points alone. `parent` is null for a model-space `INSERT`.
pub const Placement = struct {
    parent: ?usize,
    child: usize,
    /// The block-to-target matrix and the translation, as `writeInsertPlaced` reads them.
    m: [9]f64,
    t: [3]f64,
    /// The unit factor. It scales the translation and not the matrix, exactly as in
    /// `writeInsertPlaced`: the matrix is a ratio and the translation is a length.
    k: f64,
    /// The placed instance sits in a wall. Set for model-space `PlanWriter` placements only.
    in_wall: bool = false,
    /// The INSERT goes on an off layer, and the header extent leaves it out. Set for
    /// model-space `PlanWriter` placements only.
    off: bool = false,
};

/// A block that a chain of the INSERTs in `placements` places inside itself, or null when the
/// INSERTs form no cycle. `insertCloses` drops each INSERT whose cycle runs through the tree
/// containment. This check reads the INSERTs that the emitters wrote, which follow the owner
/// addresses. The search uses an explicit stack and visits each block once.
pub fn insertCycle(gpa: Allocator, nblocks: usize, placements: []const Placement) !?usize {
    const first = try gpa.alloc(u32, nblocks + 1);
    defer gpa.free(first);
    @memset(first, 0);
    for (placements) |p| if (p.parent) |par| {
        first[par + 1] += 1;
    };
    for (0..nblocks) |b| first[b + 1] += first[b];
    const to = try gpa.alloc(u32, first[nblocks]);
    defer gpa.free(to);
    const fill = try gpa.dupe(u32, first[0..nblocks]);
    defer gpa.free(fill);
    for (placements) |p| if (p.parent) |par| {
        to[fill[par]] = @intCast(p.child);
        fill[par] += 1;
    };
    // State 1 is on the current path and 2 is finished.
    const state = try gpa.alloc(u8, nblocks);
    defer gpa.free(state);
    @memset(state, 0);
    var path = std.ArrayList([2]u32).empty;
    defer path.deinit(gpa);
    for (0..nblocks) |b0| {
        if (state[b0] != 0) continue;
        state[b0] = 1;
        try path.append(gpa, .{ @intCast(b0), first[b0] });
        while (path.items.len > 0) {
            const f = &path.items[path.items.len - 1];
            const v = f[0];
            if (f[1] == first[v + 1]) {
                state[v] = 2;
                _ = path.pop();
                continue;
            }
            const w = to[f[1]];
            f[1] += 1;
            if (state[w] == 1) return w;
            if (state[w] == 0) {
                state[w] = 1;
                try path.append(gpa, .{ w, first[w] });
            }
        }
    }
    return null;
}

/// The box of `inner` moved by `p`, through its 8 corners, so a tilt carries the z extent
/// into x and y. An empty `inner` comes back empty.
fn placedBox(p: Placement, inner: [6]f64) [6]f64 {
    if (inner[0] > inner[3]) return inner;
    const inf = std.math.inf(f64);
    var g = [6]f64{ inf, inf, inf, -inf, -inf, -inf };
    for (0..8) |c| {
        const v = [3]f64{ inner[if (c & 1 == 0) 0 else 3], inner[if (c & 2 == 0) 1 else 4], inner[if (c & 4 == 0) 2 else 5] };
        var q: [3]f64 = undefined;
        for (0..3) |i| q[i] = p.m[i] * v[0] + p.m[3 + i] * v[1] + p.m[6 + i] * v[2] + p.t[i] * p.k;
        box3Grow(&g, q);
    }
    return g;
}

/// The whole content of block `bi` as one 3D box: its 2D entities at z = 0 and its `box3`.
fn blockBox(b: *const BlockDef) [6]f64 {
    var g = b.box3;
    if (b.bbox[0] <= b.bbox[2]) {
        box3Grow(&g, .{ b.bbox[0], b.bbox[1], 0 });
        box3Grow(&g, .{ b.bbox[2], b.bbox[3], 0 });
    }
    return g;
}

/// Fold every placement's child extent into its parent block's `box3`, or into the drawing's
/// `bbox` for a model-space placement. A definition may be placed inside another definition
/// (121 of 312 definitions in one document), and the parent may be walked before the child, so
/// this repeats until no box grows. The bound is one pass per definition. A longer chain would
/// need a cycle, and the format has none.
fn foldExtents(blocks: []BlockDef, placements: []const Placement, bbox: *[4]f64) void {
    var pass: usize = 0;
    while (pass <= blocks.len) : (pass += 1) {
        var moved = false;
        for (placements) |p| {
            const grown = placedBox(p, blockBox(&blocks[p.child]));
            if (grown[0] > grown[3]) continue;
            if (p.parent) |par| {
                const dst = &blocks[par].box3;
                if (dst[0] <= dst[3] and grown[0] >= dst[0] and grown[1] >= dst[1] and grown[2] >= dst[2] and
                    grown[3] <= dst[3] and grown[4] <= dst[4] and grown[5] <= dst[5]) continue;
                box3Grow(dst, grown[0..3].*);
                box3Grow(dst, grown[3..6].*);
            } else {
                if (bbox[0] <= bbox[2] and grown[0] >= bbox[0] and grown[1] >= bbox[1] and
                    grown[3] <= bbox[2] and grown[4] <= bbox[3]) continue;
                bboxGrow(bbox, grown[0], grown[1]);
                bboxGrow(bbox, grown[3], grown[4]);
            }
            moved = true;
        }
        if (!moved) break;
    }
}

/// Whether the `PlanWriter` block `b` is the plan of a symbol definition or plug-in that holds 3D.
pub fn planBlockHybrid(b: *const BlockDef, def_offs: *const std.AutoHashMap(u64, usize), tree: *const Tree, has3d: []const bool) bool {
    if (b.container and !b.parametric) return false;
    const off = if (b.parametric) b.addr else def_offs.get(b.addr) orelse return false;
    const i = tree.by_off.get(@intCast(off)) orelse return false;
    return has3d[i];
}

/// Give the `PlanWriter` group block `b`, a container of a td11 node, a `groupPlaceholder` name,
/// which `assignGroupNames` turns into 'Group', 'Group-1' and on. The complete export calls it
/// for every block: a group on a layer, in a plug-in or in a symbol definition. The rosetta
/// wall references name these blocks so, for example 'Group' to 'Group-5' in
/// building.wall.joined_l_t, and the reference's 'Group-15' holds two WIPEOUTs of the window in
/// building.wall.with_door_window_plugins. The new names share the numbering with the groups that
/// already had one, so those can take another number. A block it does not name keeps the name
/// `blockName` gives, which then takes ' (2D)'.
pub fn groupPlanName(tree: *const Tree, b: *BlockDef) void {
    if (!b.container or b.parametric or std.mem.startsWith(u8, b.name(), group_mark)) return;
    if (tree.by_off.get(@intCast(b.addr))) |gi| if (tree.td[gi] == 11) groupPlaceholder(b, gi);
}

/// Whether the `PlanWriter` block `b` is the plan of a symbol definition or plug-in without 3D.
/// A group block with a `groupPlaceholder` name takes its name from `assignGroupNames`, which
/// `groupPlanName` gives every group block of the export. A block whose node is unknown gets the
/// ' (2D)' name.
pub fn planBlockKeepsName(b: *const BlockDef, def_offs: *const std.AutoHashMap(u64, usize), tree: *const Tree, has3d: []const bool) bool {
    if (std.mem.startsWith(u8, b.name(), group_mark)) return true;
    if (b.container and !b.parametric) return false;
    const off = if (b.parametric) b.addr else def_offs.get(b.addr) orelse return false;
    const i = tree.by_off.get(@intCast(off)) orelse return false;
    return !has3d[i];
}

/// The header XY extents of the written drawing. `bbox` enters with the geometry the layer walk
/// wrote. Each placement is replaced by `writtenPlacement`. Each model-space placement then
/// grows `bbox` by the extreme of its block in +x, -x, +y and -y, from `blockSupport`.
/// `ins_bbox`, the model-space insertion points, is the result only when no written geometry
/// reaches `bbox`. A placement whose `off` entry is true is on an off layer or in paper
/// space and adds nothing. `off` is empty or holds one entry per placement. A non-null `zr`
/// grows by the extreme of each model-space placement in -z and +z.
pub fn headerExtents(gpa: Allocator, blocks: []const BlockDef, prims: []const ExtPrim, placements: []Placement, off: []const bool, bbox: *[4]f64, ins_bbox: [4]f64, zr: ?*[2]f64) !void {
    for (placements) |*p| p.* = writtenPlacement(p.*, &blocks[p.child]);
    // The placements inside each block, as `kids[first[b]..first[b + 1]]`.
    const first = try gpa.alloc(usize, blocks.len + 1);
    defer gpa.free(first);
    const kids = try gpa.alloc(usize, placements.len);
    defer gpa.free(kids);
    @memset(first, 0);
    for (placements) |p| if (p.parent) |par| {
        first[par + 1] += 1;
    };
    for (0..blocks.len) |bi| first[bi + 1] += first[bi];
    const fill = try gpa.dupe(usize, first[0..blocks.len]);
    defer gpa.free(fill);
    for (placements, 0..) |p, pi| if (p.parent) |par| {
        kids[fill[par]] = pi;
        fill[par] += 1;
    };
    const tree = ExtTree{ .blocks = blocks, .prims = prims, .placements = placements, .first = first, .kids = kids, .off = off };
    const dirs = [4][3]f64{ .{ -1, 0, 0 }, .{ 0, -1, 0 }, .{ 1, 0, 0 }, .{ 0, 1, 0 } };
    for (placements, 0..) |p, pi| {
        if (p.parent != null or tree.isOff(pi)) continue;
        for (dirs, 0..) |d, i| {
            const v = tree.placedSupport(p, d, 0);
            if (v == -std.math.inf(f64)) continue;
            if (i < 2) bbox[i] = @min(bbox[i], -v) else bbox[i] = @max(bbox[i], v);
        }
        const r = zr orelse continue;
        const lo = tree.placedSupport(p, .{ 0, 0, -1 }, 0);
        if (lo != -std.math.inf(f64)) r[0] = @min(r[0], -lo);
        const hi = tree.placedSupport(p, .{ 0, 0, 1 }, 0);
        if (hi != -std.math.inf(f64)) r[1] = @max(r[1], hi);
    }
    if (bbox[0] > bbox[2]) bbox.* = ins_bbox;
}

/// The written blocks and their placements, for the support function of `headerExtents`.
const ExtTree = struct {
    blocks: []const BlockDef,
    prims: []const ExtPrim,
    placements: []const Placement,
    first: []const usize,
    kids: []const usize,
    off: []const bool = &.{},

    pub fn isOff(self: ExtTree, pi: usize) bool {
        return pi < self.off.len and self.off[pi];
    }

    /// The largest `q·d` over the content of block `bi`, or -inf for a block that draws
    /// nothing. The content is the block's primitives and the blocks placed in it. `insertCycle`
    /// rejects a cycle before the header is computed. `depth` stops a chain longer than the
    /// block count.
    pub fn blockSupport(self: ExtTree, bi: usize, d: [3]f64, depth: usize) f64 {
        var best = -std.math.inf(f64);
        if (depth > self.blocks.len) return best;
        const b = &self.blocks[bi];
        for (self.prims[b.ext_lo..b.ext_hi]) |q| best = @max(best, primSupport(q, d));
        for (self.kids[self.first[bi]..self.first[bi + 1]]) |pi| if (!self.isOff(pi)) {
            best = @max(best, self.placedSupport(self.placements[pi], d, depth + 1));
        };
        return best;
    }

    /// The largest `q·d` over the content of `p.child` placed by `p`. A placement maps a block
    /// point v to `v M + k t`, so `(v M)·d = v·(M d)`.
    pub fn placedSupport(self: ExtTree, p: Placement, d: [3]f64, depth: usize) f64 {
        var md: [3]f64 = undefined;
        for (0..3) |j| md[j] = p.m[3 * j] * d[0] + p.m[3 * j + 1] * d[1] + p.m[3 * j + 2] * d[2];
        const inner = self.blockSupport(p.child, md, depth);
        if (inner == -std.math.inf(f64)) return inner;
        return inner + p.k * (p.t[0] * d[0] + p.t[1] * d[1] + p.t[2] * d[2]);
    }
};

/// The largest `q·d` over the points q of one primitive.
fn primSupport(q: ExtPrim, d: [3]f64) f64 {
    switch (q) {
        .pt => |v| return v[0] * d[0] + v[1] * d[1] + v[2] * d[2],
        .ell => |e| return e.c[0] * d[0] + e.c[1] * d[1] + std.math.hypot(e.a[0] * d[0] + e.a[1] * d[1], e.b[0] * d[0] + e.b[1] * d[1]),
        .arc => |a| {
            const c = a.cx * d[0] + a.cy * d[1];
            const rho = std.math.hypot(d[0], d[1]);
            // The arc point at angle t gives r (cos t, sin t)·d = r rho cos(t - phi). Its maximum
            // is r rho at t = phi when phi lies in the sweep, and at an end of the arc otherwise.
            const phi = std.math.radiansToDegrees(std.math.atan2(d[1], d[0]));
            if (a.sweep >= 360.0 or @mod(phi - a.start, 360.0) <= a.sweep) return c + a.r * rho;
            var best = -std.math.inf(f64);
            for ([_]f64{ a.start, a.start + a.sweep }) |deg| {
                const t = std.math.degreesToRadians(deg);
                best = @max(best, c + a.r * (@cos(t) * d[0] + @sin(t) * d[1]));
            }
            return best;
        },
    }
}

/// Read a placement out of the stream: `m_off` is the matrix and `t_off` the translation,
/// which is what `writeInsert` and its two siblings are called with. The parent and the child
/// are the caller's to set; only the transform is read here.
pub fn placementOf(stream: []const u8, m_off: usize, t_off: usize, k: f64) Placement {
    var m: [9]f64 = undefined;
    for (0..9) |i| m[i] = coord(stream, m_off + 8 * i);
    return .{
        .parent = null,
        .child = 0,
        .m = m,
        .t = .{ coord(stream, t_off), coord(stream, t_off + 8), coord(stream, t_off + 16) },
        .k = k,
    };
}

/// The scale a symbol instance (td15) at `off` stores apart from its matrix. The `u16` at +254 is the
/// scale type, 1 for none, 2 for symmetric and 3 for asymmetric. The x, y and z factors are the
/// `f64` at +256, +264 and +272, the app's object variables 102 to 104. A type 2 or 3 node
/// with three finite factors above 0 is `scaled`. A type 2 or 3 node with any other factor is
/// `invalid`. For 10 instances of a trellis symbol that store an identity matrix, type 2 or 3 and
/// 0.7 in each factor, the app draws their td5 strip at 0.7 of its definition length. Every
/// instance of another document stores 1 in each factor.
const InstanceScale = union(enum) { unit, scaled: [3]f64, invalid };

fn instanceScale(stream: []const u8, off: usize) InstanceScale {
    if (off + 280 > stream.len or std.mem.readInt(u32, stream[off..][0..4], .little) < 280) return .unit;
    const kind = std.mem.readInt(u16, stream[off + 254 ..][0..2], .little);
    if (kind != 2 and kind != 3) return .unit;
    const s = [3]f64{ coord(stream, off + 256), coord(stream, off + 264), coord(stream, off + 272) };
    for (s) |x| if (!(std.math.isFinite(x) and x > 0)) return .invalid;
    return .{ .scaled = s };
}

/// Every definition walk writes a plan block. Vectorworks puts a symbol
/// instance whose matrix tilts its plan in the 3D block, as a lamp
/// symbol tilted inside the 3D block of a cooker hood. `writeInsertPlaced` would flatten it
/// to a zero scale.
pub fn tiltedInPlan(ctx: *const DefWalk, bs: Placement) bool {
    if (keepsPlan(bs.m)) return false;
    ctx.plan.tilted_plan_inserts += 1;
    return true;
}

/// The placement a symbol instance (td15) at `off` stores: the matrix at +150 with row i multiplied
/// by scale factor i, and the translation at +222. Row i is the image of local axis i, so the
/// scale acts in the definition frame before the rotation and the mirror. An `invalid` scale
/// leaves the stored matrix and adds 1 to `invalid_scales`.
pub fn instancePlacement(stream: []const u8, off: usize, k: f64, invalid_scales: *usize) Placement {
    var p = placementOf(stream, off + 150, off + 222, k);
    switch (instanceScale(stream, off)) {
        .unit => {},
        .invalid => invalid_scales.* += 1,
        .scaled => |s| for (0..3) |r| for (0..3) |c| {
            p.m[3 * r + c] *= s[r];
        },
    }
    return p;
}

/// The placement of a symbol instance (td15) at `off`, through its plane frame when it has one.
///
/// A symbol whose byte +53 is 0x80 stores its matrix and translation in the plane of frame
/// `i`, the `u16` at +50 of the table `isPlaneTable` finds, as `bezierSpline` reads a
/// polyline. The stored map p -> Mᵀp + t composed with the frame's v -> Fᵀv + f gives
/// matrix M·F and translation Fᵀt + f. Only a frame whose third row and column are
/// (0, 0, 1) is taken, so the INSERT keeps the z axis. For a framed tree symbol
/// whose frame 0 is the identity with a translation, the reference INSERT sits at the stored
/// translation plus that translation, z included, to 4e-9 m.
pub fn symbolPlacement(stream: []const u8, plane_table: ?usize, off: usize, k: f64, invalid_scales: *usize) Placement {
    const p = instancePlacement(stream, off, k, invalid_scales);
    const at = planeFrameAt(stream, plane_table, off) orelse return p;
    var f: [12]f64 = undefined;
    for (&f, 0..) |*v, j| v.* = coord(stream, at + 8 * j);
    return framePlacement(p, f);
}

/// `p` followed by the frame `f`, a row-major 3x3 matrix F then a translation f.
fn framePlacement(p: Placement, f: [12]f64) Placement {
    var q = p;
    for (0..3) |r| for (0..3) |c| {
        q.m[3 * r + c] = p.m[3 * r] * f[c] + p.m[3 * r + 1] * f[3 + c] + p.m[3 * r + 2] * f[6 + c];
    };
    for (0..3) |c| q.t[c] = f[c] * p.t[0] + f[3 + c] * p.t[1] + f[6 + c] * p.t[2] + f[9 + c];
    return q;
}

/// Everything the definition walk needs. Bundled because the nested case recurses
/// and a long parameter list at each level is where mistakes hide.
pub const DefWalk = struct {
    stream: []const u8,
    /// The z of the 2D in a group block on a design layer in `--match-vectorworks` (`groupLayerZ`),
    /// in drawing units; 0 elsewhere.
    plan_z: f64 = 0,
    /// The export's `Complete`, which writes the IMAGE of a td14 in a plug-in block
    /// (`emitPluginDefinition`). Null in a test walk.
    cx: ?*main.Complete = null,
    /// Class ref to class record offset, for `nodeLineweight`.
    class_record: *const std.AutoHashMap(u16, usize),
    /// Nodes whose line weight comes from a class with no record. See `nodeLineweight`.
    lw_unknown: *usize,
    /// The allocator the attribute record lists come from. Only the attribute path
    /// needs it, and it is here rather than at each call because the walk is the thing
    /// that knows when one is finished.
    gpa: Allocator,
    edges: []const Edge,
    ref_off: usize,
    ref_entries: usize,
    points: []Pt,
    gen: *HandleGen,
    size_bad: *[128]usize,
    curve_bad: *usize,
    nn: *usize,
    /// The definition currently being walked, so a block placed inside it can be recorded as
    /// sitting in that parent rather than in model space. See `Placement`.
    cur_block: ?usize = null,
    /// Set by the export, in both modes. `emitPluginDefinition` adds each drawn td11
    /// group of a plug-in here as a block of its own, and places it in its parent by one
    /// identity INSERT. A test walk leaves it null and writes the group's content inline.
    groups: ?*std.ArrayList(GroupBlock) = null,
    /// Every placement seen, model space and nested, for the extent fold after the walk.
    placements: *std.ArrayList(Placement),
    /// The box the defintion being walked grows, in its own coordinates. The caller points
    /// this at the current definition, so a body's extent lands in that definition and not in
    /// the drawing's. See the fold in `exportDxf`.
    bbox: *[4]f64,
    /// The 3D box of the definition being walked. `write3dPolyline` grows it when it is set,
    /// and grows `bbox` with x and y when it is null.
    box3: ?*[6]f64 = null,
    /// The z range of the model-space 3D, for the header extent of `--match-vectorworks`.
    /// `grow3` and `growZ` grow it when `box3` is null.
    zr: ?*[2]f64 = null,
    /// Receives every drawn primitive of the definition being walked, for `headerExtents`.
    ext: ?*ExtRec = null,
    /// The DXF layer of the 3D entities that `appendBlockSolid` and `write3dPolyline` write.
    /// The complete export walks model space with the design layer here.
    layer: []const u8 = "0",
    /// The view of a turned layer, with t in drawing units. `appendBlockSolid` places each
    /// vertex p at `p M + t`.
    turn: ?[12]f64 = null,
    /// `PlanWriter.plan_only`: the definitions hold no `3DSOLID`.
    no_solids: bool = false,
    /// `writeStyle` in the order of `--match-vectorworks`.
    match: bool = false,
    /// Write a `markChild` record before the entities of each child, for `PlanWriter.tagBody`.
    tag_children: bool = false,
    /// Per tree node, `Complete.draws`: what the export writes from the node and from the
    /// nodes below it. Empty in a test walk with no `Complete`.
    draws: []const u8 = &.{},
    /// False writes no WIPEOUT and no HATCH.
    fills: bool = true,
    /// False: `appendBlockSolid` writes 3DFACEs. See `solidFaces`.
    acis: bool = true,

    by_addr: *const std.AutoHashMap(u64, usize),
    /// Anonymous container blocks are keyed by decoded stream offset; unlike symbol
    /// definitions, a group (td11) has no saved address in the reference list.
    container_by_off: *const std.AutoHashMap(usize, usize),
    blocks: []BlockDef,
    written: *[128]usize,
    /// Multiplies every coordinate on the way out: the stream's millimetres become the
    /// unit the drawing is written in. It must not touch the `INSERT` scale factors,
    /// which are ratios and already unitless.
    k: f64,
    /// The ascent ratio for text placement; see `text_ascent_default`.
    ascent: f64,
    /// The document shows lengths in feet and inches. See `dimensionText`.
    feet_inches: bool = false,
    /// The container tree, which is where a definition's records are found.
    tree: *const Tree,
    /// The attribute formats, and where the attribute counts are accumulated. A pointer
    /// because a definition walk and the layer walk write into the same totals.
    formats: *const Formats,
    att_stats: *AttribStats,
    att_missing_format: *usize,
    att_instances: *usize,
    /// When set, the stream offset of each instance whose INSERT gets ATTRIBs in a block.
    attrib_nodes: ?*std.AutoHashMapUnmanaged(usize, void) = null,
    /// When set, the `recordsKey` of each instance whose INSERT gets ATTRIBs in a block.
    attrib_keys: ?*std.AutoHashMapUnmanaged(u64, void) = null,
    /// The layer walk's counts, so one report line covers both walks.
    declined_zero: *usize,
    declined_solid: *usize,
    /// Sweeps, multi-extrudes and meshes that `solidGroup` stops at. No writer draws their body.
    declined_body: *usize,
    /// Symbol definition stream offsets by saved address, for `definitionThreeDOnly`.
    def_offs: *const std.AutoHashMap(u64, usize),
    plan: *PlanStats,
    /// The layer walk's solid buffers and decline counts, which `emitBlockSolid` shares so
    /// one `ACDSDATA` section holds every written body.
    sab: *std.ArrayList(u8),
    solids: *std.ArrayList(SolidRecord),
    declined_prism: *[@typeInfo(PrismDecline).@"enum".fields.len]usize,
    declined_csg: *[@typeInfo(CsgDecline).@"enum".fields.len]usize,
    /// `3DSOLID`s written inside group blocks. See `groupChain`.
    block_solids: *usize,
    /// Plug-in nodes skipped because an earlier node of the same plug-in has the same
    /// `pluginKey` or `pluginNestedKey`. See `emitPluginDefinition`.
    plugin_dupes: *usize,
    /// Plug-in entities skipped because an earlier entity of the same plug-in has the
    /// same `entityKey`.
    plugin_same_text: *usize,
    /// The scale of page-unit hatch levels in plug-in blocks. A block definition has no layer,
    /// so this is the scale every design layer shares. It is 0 when two design layers differ,
    /// and `patternFill` then declines page-unit levels.
    pattern_scale: f64 = 0,
    /// LINE entities `patternFill` wrote, and plug-in nodes whose pattern it declined.
    pattern_lines: ?*usize = null,
    pattern_declined: ?*usize = null,
    /// The outline buffer `maskOutline` fills, and the count the layer walk's masks go into.
    mask_points: []Pt,
    masked: *usize,
    /// The layer walk's fill counts, which `emitBlockHatch` adds to.
    hatched: *usize,
    hatch_declined: *usize,
    /// Outlines skipped after their fill because `unstroked` holds, in blocks and on layers.
    unstroked: *usize,
    /// The SPLINEs `cubicSpline` writes, in blocks and on layers.
    cubic_splined: *usize,
    /// LINEs skipped because `unstrokedLine` holds, in blocks and on layers.
    unstroked_lines: *usize,
};

/// Writes the `WIPEOUT` that the reference writes inside a block for a node `maskOutline`
/// accepts, just before the node's own entity, on layer 0 like the rest of the body.
pub fn emitBlockMask(w: anytype, ctx: *const DefWalk, e: Edge, owner: u32, colours: ?ColourTable) !usize {
    return emitMask(w, ctx, e, owner, colours);
}

pub fn emitMask(w: anytype, ctx: *const DefWalk, e: Edge, owner: u32, colours: ?ColourTable) !usize {
    if (!ctx.fills) return 0;
    const q = maskOutline(ctx.stream, e, ctx.k, ctx.class_record, colours, ctx.mask_points) orelse return 0;
    if (try emitHoleMask(w, ctx, e, q, owner)) |n| {
        for (q) |p| try growRec(ctx.bbox, ctx.ext, p.x, p.y);
        ctx.masked.* += n;
        return n;
    }
    if (!try emitNodeWipeout(w, ctx.stream, e, "0", nodeLineweight(ctx.stream, e, ctx.class_record), q, .{ .v = ctx.plan_z }, ctx.gen, owner)) return 0;
    for (q) |p| try growRec(ctx.bbox, ctx.ext, p.x, p.y);
    ctx.masked.* += 1;
    return 1;
}

/// The share of its box width at which the reference cuts the mask of a polygon with one hole:
/// 0.500825 on two rounded rectangles and 0.500834 on a chair outline whose hole has a vertex at
/// its middle, in one document. A fit to those 3 cases, not a derived rule.
pub const hole_mask_cut: f64 = 0.50083;

/// The mask of the td 21 `e`, with the outline `q` that `maskOutline` read, when `e` owns exactly
/// one hole (`OwnedPolygons`): two `WIPEOUT`s, the right and then the left part of the outline
/// without the hole, split by the vertical line at `hole_mask_cut` of the outline's box width.
/// A `WIPEOUT` has one boundary, and the reference writes these 2 for each of the 3 such
/// polygons measured. Null when `e` owns no hole or more than one, when `holeRing` reads no
/// outline of the hole, or when the line does not cross the outline and the hole twice each,
/// with the hole's crossings between the outline's; the caller then writes one `WIPEOUT` over
/// the whole outline. Those cases are not measured.
fn emitHoleMask(w: anytype, ctx: *const DefWalk, e: Edge, q: []const Pt, owner: u32) !?usize {
    var it = OwnedPolygons.init(ctx.stream, e);
    const h = it.next() orelse return null;
    if (it.next() != null) return null;
    const buf = try ctx.gpa.alloc(Pt, ctx.mask_points.len);
    defer ctx.gpa.free(buf);
    const hole = holeRing(ctx.stream, h, ctx.k, buf) orelse return null;
    var lo = q[0].x;
    var hi = q[0].x;
    for (q) |p| {
        lo = @min(lo, p.x);
        hi = @max(hi, p.x);
    }
    const c = lo + hole_mask_cut * (hi - lo);
    const right = (try holeHalf(ctx.gpa, q, hole, c, true)) orelse return null;
    defer ctx.gpa.free(right);
    const left = (try holeHalf(ctx.gpa, q, hole, c, false)) orelse return null;
    defer ctx.gpa.free(left);
    const lw = nodeLineweight(ctx.stream, e, ctx.class_record);
    var n: usize = 0;
    for ([2][]const Pt{ right, left }) |r| {
        if (try emitNodeWipeout(w, ctx.stream, e, "0", lw, r, .{ .v = ctx.plan_z }, ctx.gen, owner)) n += 1;
    }
    return n;
}

/// The closed outline of the part of the region inside `outer` and outside `hole` on the right
/// (`right`) or the left of the vertical line at `x = c`: `outer`'s side from its upper to its
/// lower crossing, then `hole`'s side from its lower crossing back up, closed. Both rings repeat
/// their first point last. Null unless each ring crosses the line exactly twice and the hole's
/// crossings lie between the outer ones. The caller owns the result.
pub fn holeHalf(gpa: Allocator, outer: []const Pt, hole: []const Pt, c: f64, right: bool) !?[]Pt {
    var o = (try sideChain(gpa, outer, c, right)) orelse return null;
    defer o.deinit(gpa);
    var i = (try sideChain(gpa, hole, c, right)) orelse return null;
    defer i.deinit(gpa);
    if (!(i.items[0].y < o.items[0].y and i.items[i.items.len - 1].y > o.items[o.items.len - 1].y)) return null;
    const r = try gpa.alloc(Pt, o.items.len + i.items.len + 1);
    @memcpy(r[0..o.items.len], o.items);
    for (i.items, 0..) |p, j| r[r.len - 2 - j] = p;
    r[r.len - 1] = o.items[0];
    return r;
}

/// The points of the closed ring `q` (first point repeated last) on the right (`right`) or the
/// left of the line `x = c`, from the upper crossing to the lower one, both crossings included,
/// with no bulge. A point on the line counts as left. Null unless `q` crosses the line exactly
/// twice.
fn sideChain(gpa: Allocator, q: []const Pt, c: f64, right: bool) !?std.ArrayList(Pt) {
    const m = if (q.len > 1 and q[0].x == q[q.len - 1].x and q[0].y == q[q.len - 1].y) q.len - 1 else q.len;
    if (m < 3) return null;
    var cut: [2]usize = undefined;
    var nc: usize = 0;
    for (0..m) |j| {
        if ((q[j].x > c) != (q[(j + 1) % m].x > c)) {
            if (nc == 2) return null;
            cut[nc] = j;
            nc += 1;
        }
    }
    if (nc != 2) return null;
    const p0 = lineCross(q[cut[0]], q[(cut[0] + 1) % m], c);
    const p1 = lineCross(q[cut[1]], q[(cut[1] + 1) % m], c);
    var r = std.ArrayList(Pt).empty;
    errdefer r.deinit(gpa);
    if ((q[(cut[0] + 1) % m].x > c) == right) {
        try r.append(gpa, p0);
        for (cut[0] + 1..cut[1] + 1) |j| try r.append(gpa, .{ .x = q[j].x, .y = q[j].y });
        try r.append(gpa, p1);
    } else {
        try r.append(gpa, p1);
        for (cut[1] + 1..m + cut[0] + 1) |j| try r.append(gpa, .{ .x = q[j % m].x, .y = q[j % m].y });
        try r.append(gpa, p0);
    }
    if (r.items[0].y < r.items[r.items.len - 1].y) std.mem.reverse(Pt, r.items);
    return r;
}

/// The point where the segment from `a` to `b` meets the vertical line `x = c`.
fn lineCross(a: Pt, b: Pt, c: f64) Pt {
    return .{ .x = c, .y = a.y + (c - a.x) / (b.x - a.x) * (b.y - a.y) };
}

/// The gradient fill of `e` in a block: its fill names a td 120 gradient, and the gradient's
/// first two colours, its td 121 axis and the node's outline (in `ctx.mask_points`) all read.
/// Null otherwise, and the node keeps the fills it has without a gradient.
pub fn blockGradient(ctx: *const DefWalk, e: Edge) ?struct { colours: [2]u24, axis: [2]Pt, q: []Pt } {
    const g = fillResource(ctx.stream, ctx.tree, e.off, ctx.class_record, gradient_node) orelse return null;
    const colours = gradientColours(ctx.stream, g) orelse return null;
    const axis = gradientAxis(ctx.stream, e, ctx.k) orelse return null;
    const q = fillOutline(ctx.stream, e, ctx.k, ctx.mask_points) orelse return null;
    return .{ .colours = colours, .axis = axis, .q = q };
}

/// Writes the solid `HATCH` that the reference writes inside a block for a node that
/// `hatchOutline` accepts, just before the node's own entity, on layer 0. The
/// reference writes such fills over boxes and polygons in group blocks: 74 in one document's
/// reference, in three groups of 7, 64 and 3. Its 75th block fill, over a tree canopy, has an outline that is a td 21 node of cubic vertices (type 2), and `emitBlockCurve` writes it.
/// A node with a `blockGradient` writes the gradient `HATCH` of the layer walk
/// (`emitModelFills`), as Vectorworks writes the gradient box of a sheet's title-block group.
pub fn emitBlockHatch(w: anytype, ctx: *const DefWalk, e: Edge, owner: u32) !usize {
    if (!ctx.fills) return 0;
    if (blockGradient(ctx, e)) |g| {
        try emitGradientHatch(w, "0", nodeLineweight(ctx.stream, e, ctx.class_record), g.q, .{ .v = ctx.plan_z }, g.colours, g.axis, ctx.gen, owner);
        for (g.q) |p| try growRec(ctx.bbox, ctx.ext, p.x, p.y);
        ctx.hatched.* += 1;
        return 1;
    }
    if (foregroundArc(ctx.stream, e, ctx.k)) |a| {
        try emitPieHatch(w, "0", a, ctx.plan_z, black_fill, ctx.gen, owner);
        // The pie is the centre and the arc: an arc left out after its fill grows nothing else.
        try growRec(ctx.bbox, ctx.ext, a.cx, a.cy);
        arcBbox(ctx.bbox, a);
        try extAdd(ctx.ext, .{ .arc = .{ .cx = a.cx, .cy = a.cy, .r = a.r, .start = a.start, .sweep = @mod(a.end - a.start, 360.0) } });
        ctx.hatched.* += 1;
        return 1;
    }
    if (e.td == 3 and e.frame_at != 0) return emitPlaneBoxHatch(w, ctx, e, owner);
    const h = hatchOutline(ctx.stream, e, ctx.k, ctx.class_record, ctx.mask_points) orelse return 0;
    const c = h.colour orelse {
        ctx.hatch_declined.* += 1;
        return 0;
    };
    var holes = (try holeOutlines(ctx.gpa, ctx.stream, e, ctx.k, h.q)) orelse {
        ctx.hatch_declined.* += 1;
        return 0;
    };
    defer freeHoles(ctx.gpa, &holes);
    try emitHatchHoles(w, "0", h.q, holes.items, ctx.plan_z, c, ctx.gen, owner);
    for (h.q) |p| try growRec(ctx.bbox, ctx.ext, p.x, p.y);
    ctx.hatched.* += 1;
    return 1;
}

/// The solid `HATCH` of a box (td3) in a tilted frame, in the frame's OCS (`boxPlane`), under the
/// rules of `hatchOutline` for a box. Vectorworks writes it before the box's POLYLINE, as for a
/// box in the plan.
fn emitPlaneBoxHatch(w: anytype, ctx: *const DefWalk, e: Edge, owner: u32) !usize {
    if (holeContour(ctx.stream, e) or blackForeground(ctx.stream, e)) return 0;
    const c = (hatchColour(ctx.stream, e, ctx.class_record) orelse return 0) orelse {
        ctx.hatch_declined.* += 1;
        return 0;
    };
    var q: [5]Pt = undefined;
    const pl = boxPlane(ctx.stream, e, ctx.k, q[0..4]) orelse return 0;
    q[4] = q[0];
    try emitHatchIn(w, "0", &q, &.{}, .{ .v = pl.elev, .n = pl.n }, c, ctx.gen, owner);
    for (pl.xy) |p| try growRec(ctx.bbox, ctx.ext, p.x, p.y);
    ctx.hatched.* += 1;
    return 1;
}

/// Writes the white fill of a `whiteHoleOwner` as one `WIPEOUT` per `holeTiles` tile, on
/// layer 0, and returns the count. A `WIPEOUT` has one boundary, so one `WIPEOUT` over the
/// owner would cover its contours. A white `HATCH` with holes draws black in
/// `tools/render-dxf.py`, because `near_white` draws true-colour white as black. The app draws
/// such a fill white: a screen capture of a stage beside its trap shows it white on 546,155
/// of the capture's pixels.
/// Returns 0 and counts the
/// node in `hatch_declined` when `fillOutline` reads no outline of the owner or of one of its
/// contours. An owner with no contour inside it writes the `emitMask` `WIPEOUT`.
pub fn emitWhiteHoles(w: anytype, ctx: *const DefWalk, e: Edge, owner: u32) !usize {
    if (!ctx.fills) return 0;
    const q = fillOutline(ctx.stream, e, ctx.k, ctx.mask_points) orelse {
        ctx.hatch_declined.* += 1;
        return 0;
    };
    var holes = (try holeOutlines(ctx.gpa, ctx.stream, e, ctx.k, q)) orelse {
        ctx.hatch_declined.* += 1;
        return 0;
    };
    defer freeHoles(ctx.gpa, &holes);
    if (holes.items.len == 0) return emitMask(w, ctx, e, owner, null);
    var tiles = try holeTiles(ctx.gpa, q, holes.items);
    defer tiles.deinit(ctx.gpa);
    const lw = nodeLineweight(ctx.stream, e, ctx.class_record);
    var n: usize = 0;
    for (tiles.items) |t| {
        if (try emitWipeout(w, "0", lw, &t, .{ .v = 0 }, ctx.gen, owner)) n += 1;
    }
    for (q) |p| try growRec(ctx.bbox, ctx.ext, p.x, p.y);
    ctx.masked.* += n;
    return n;
}

/// Closed four-corner outlines that cover the area inside the closed outline `q` and outside
/// each closed outline in `holes`, by odd parity. Each vertex y of an outline starts a slab.
/// The edges that cross a slab are sorted by x, and each pair of them bounds one tile. A tile
/// whose bottom edge is the top edge of a tile in the slab below, with each side continuing
/// that tile's side, extends that tile. A tile side of length 0 repeats a corner.
fn holeTiles(gpa: Allocator, q: []const Pt, holes: []const []const Pt) !std.ArrayList([5]Pt) {
    var ys = std.ArrayList(f64).empty;
    defer ys.deinit(gpa);
    var edges = std.ArrayList([2]Pt).empty;
    defer edges.deinit(gpa);
    for ([_][]const []const Pt{ &.{q}, holes }) |rings| for (rings) |r| {
        for (r[0 .. r.len - 1], r[1..]) |a, b| {
            try ys.append(gpa, a.y);
            if (a.y != b.y) try edges.append(gpa, if (a.y < b.y) .{ a, b } else .{ b, a });
        }
    };
    std.mem.sort(f64, ys.items, {}, std.sort.asc(f64));
    var tiles = std.ArrayList([5]Pt).empty;
    errdefer tiles.deinit(gpa);
    var xs = std.ArrayList([2]f64).empty;
    defer xs.deinit(gpa);
    for (ys.items[0 .. ys.items.len - 1], ys.items[1..]) |y0, y1| {
        if (y1 == y0) continue;
        xs.clearRetainingCapacity();
        for (edges.items) |ed| {
            if (ed[0].y > y0 or ed[1].y < y1) continue;
            const t = (ed[1].x - ed[0].x) / (ed[1].y - ed[0].y);
            try xs.append(gpa, .{ ed[0].x + (y0 - ed[0].y) * t, ed[0].x + (y1 - ed[0].y) * t });
        }
        std.mem.sort([2]f64, xs.items, {}, struct {
            pub fn lt(_: void, a: [2]f64, b: [2]f64) bool {
                return a[0] + a[1] < b[0] + b[1];
            }
        }.lt);
        const first = tiles.items.len;
        var i: usize = 0;
        while (i + 1 < xs.items.len) : (i += 2) {
            const l = xs.items[i];
            const r = xs.items[i + 1];
            const t: [5]Pt = .{ .{ .x = l[0], .y = y0 }, .{ .x = r[0], .y = y0 }, .{ .x = r[1], .y = y1 }, .{ .x = l[1], .y = y1 }, .{ .x = l[0], .y = y0 } };
            for (tiles.items[0..first]) |*b| {
                if (b[2].y == y0 and b[3].x == l[0] and b[2].x == r[0] and onLine(b[0], b[3], t[3]) and onLine(b[1], b[2], t[2])) {
                    b[2] = t[2];
                    b[3] = t[3];
                    break;
                }
            } else try tiles.append(gpa, t);
        }
    }
    return tiles;
}

/// Whether `c` lies on the line through `a` and `b`, within 1e-9 of their distance squared.
pub fn onLine(a: Pt, b: Pt, c: Pt) bool {
    const cross = (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x);
    const d = (b.x - a.x) * (b.x - a.x) + (b.y - a.y) * (b.y - a.y);
    return @abs(cross) <= 1e-9 * @max(d, 1e-300);
}

/// Writes the `WIPEOUT` and the solid `HATCH` that the layer walk writes for a node on
/// `layer`, and returns how many it wrote. The reference writes each mask just before the
/// entity it lies under. Each written outline grows `bbox`. An `unstroked` node writes no
/// entity after its fill, so these points are its whole extent.
pub fn emitModelFills(w: anytype, stream: []const u8, e: Edge, k: f64, classes: *const std.AutoHashMap(u16, usize), layer: []const u8, q: []Pt, bbox: *[4]f64, gen: *HandleGen, masked: *usize, hatched: *usize, hatch_declined: *usize, tree: ?*const Tree, names: ?*const NameTable, z: Z) !usize {
    var fills: usize = 0;
    if (tree) |t| if (fillResource(stream, t, e.off, classes, gradient_node)) |g| {
        if (gradientColours(stream, g)) |c| if (gradientAxis(stream, e, k)) |axis| if (fillOutline(stream, e, k, q)) |m| {
            try emitGradientHatch(w, layer, nodeLineweight(stream, e, classes), m, z, c, axis, gen, H_BR_MODEL);
            for (m) |p| bboxGrow(bbox, p.x, p.y);
            return 1;
        };
    };
    if (maskOutline(stream, e, k, classes, null, q)) |m| {
        if (try emitNodeWipeout(w, stream, e, layer, nodeLineweight(stream, e, classes), m, z, gen, H_BR_MODEL)) {
            for (m) |p| bboxGrow(bbox, p.x, p.y);
            masked.* += 1;
            fills += 1;
        }
    }
    if (tree) |t| if (patternOutline(stream, t, e, k, classes, q)) |pq| {
        const n = try emitPatternHatch(w, stream, layer, pq.q, pq.def, k, names, nodeLineweight(stream, e, classes), nodePen(stream, e, classes), gen, H_BR_MODEL);
        if (n != 0) for (pq.q) |p| bboxGrow(bbox, p.x, p.y);
        fills += n;
    };
    if (foregroundArc(stream, e, k)) |a| {
        try emitPieHatch(w, layer, a, z.v, black_fill, gen, H_BR_MODEL);
        bboxGrow(bbox, a.cx, a.cy);
        arcBbox(bbox, a);
        hatched.* += 1;
        fills += 1;
    }
    if (hatchOutline(stream, e, k, classes, q)) |h| {
        // The layer walk holds no allocator for contour outlines. It declines an owner's fill.
        if (h.colour != null and hasHoles(stream, e)) {
            hatch_declined.* += 1;
        } else if (h.colour) |c| {
            try emitHatch(w, layer, h.q, 0, c, gen, H_BR_MODEL);
            for (h.q) |p| bboxGrow(bbox, p.x, p.y);
            hatched.* += 1;
            fills += 1;
        } else hatch_declined.* += 1;
    }
    return fills;
}

/// The outline of a box, polygon or polyline whose fill pattern, its own or its class's through
/// flag 0x80, names a td 66 hatch, and that hatch's offset.
fn patternOutline(stream: []const u8, tree: *const Tree, e: Edge, k: f64, classes: *const std.AutoHashMap(u16, usize), q: []Pt) ?struct { q: []Pt, def: usize } {
    if (holeContour(stream, e)) return null;
    switch (e.td) {
        3, 4, 5, 6, 21 => {},
        else => return null,
    }
    const def = hatchDefOf(tree, fillPattern(stream, e.off, classes) orelse return null) orelse return null;
    if (!hatchExported(stream, e, def)) return null;
    return .{ .q = fillOutline(stream, e, k, q) orelse return null, .def = def };
}

/// Whether the fill of `e` holds the values of the 3 rosetta boxes whose references write a
/// pattern HATCH: resource.hatch.placed and the 2 boxes of option.hatch.class_fill. The
/// roof boxes of one document name a td 66 hatch, and its reference writes no
/// HATCH for them. They differ from the rosetta boxes in 3 fields, and the data does not
/// show which one stops the HATCH:
/// - byte +0x85 of the td 121 that follows the box is 1. Their hatch axes turn
///   with the box edge.
/// - the td 66 holds flag 0x2 at +0x24.
/// - the box holds flags 0x770 at +0x24. The rosetta boxes hold 0 or 0x80.
/// A box that differs in any of them keeps its mask only.
fn hatchExported(stream: []const u8, e: Edge, def: usize) bool {
    if (std.mem.readInt(u16, stream[e.off + 0x24 ..][0..2], .little) & ~@as(u16, 0x80) != 0) return false;
    if (def + 0x26 > stream.len or std.mem.readInt(u16, stream[def + 0x24 ..][0..2], .little) & 0x2 != 0) return false;
    const t = e.off + e.size;
    if (t + 0x86 > stream.len or stream[t + 25] != fill_transform_node or std.mem.readInt(u32, stream[t..][0..4], .little) < 0x86) return false;
    return stream[t + 0x85] == 0;
}

/// Writes one pattern `HATCH` over the closed outline `q` per level of the td 66 node at
/// `def`, and returns the count. Level `i` is named after the hatch's ref in `names`, with
/// `-i` added after the first. The reference of resource.hatch.placed writes `Rosetta-Hatch`
/// and `Rosetta-Hatch-1`, one family each, in that order. A level's start, offset and repeat
/// angle are its groups 43/44, 45/46 and 53. A dash factor below 1 writes a dash of
/// `dash * |repeat|` and a gap of the rest. Writes nothing for page-unit levels or a level
/// with a non-finite value or zero repeat.
fn emitPatternHatch(w: anytype, stream: []const u8, layer: []const u8, q: []const Pt, def: usize, k: f64, names: ?*const NameTable, lw: i16, pen: ?Pen, gen: *HandleGen, owner: u32) !usize {
    const levels = hatchLevelCount(stream, def) orelse return 0;
    if (levels == 0 or hatchPageUnits(stream, def)) return 0;
    const mm = 25.4 * k;
    for (0..levels) |i| {
        const lv = hatchLevel(stream, def, i, mm);
        const v = [_]f64{ lv.start.x, lv.start.y, lv.offset.x, lv.offset.y, lv.dash, std.math.hypot(lv.repeat.x, lv.repeat.y) };
        for (v) |x| if (!std.math.isFinite(x)) return 0;
        if (!(v[5] > 0) or lv.dash < 0) return 0;
    }
    const ref = std.mem.readInt(u16, stream[def + 0x1a ..][0..2], .little);
    var fallback: [16]u8 = undefined;
    const name = (if (names) |nt| nt.get(ref) else null) orelse try std.fmt.bufPrint(&fallback, "VW_HATCH_{d}", .{ref});
    for (0..levels) |i| {
        const lv = hatchLevel(stream, def, i, mm);
        const len = std.math.hypot(lv.repeat.x, lv.repeat.y);
        var angle = std.math.radiansToDegrees(std.math.atan2(lv.repeat.y, lv.repeat.x));
        if (angle < 0) angle += 360;
        try w.print("0\nHATCH\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\n{s}\n6\nByLayer\n370\n{d}\n", .{ gen.take(), owner, layer, lw });
        try writePen(w, pen);
        try w.print("100\nAcDbHatch\n10\n0.0\n20\n0.0\n30\n0.0\n210\n0.0\n220\n0.0\n230\n1.0\n2\n{s}", .{name});
        if (i != 0) try w.print("-{d}", .{i});
        try w.writeAll("\n70\n0\n71\n0\n91\n1\n92\n1\n");
        try hatchPath(w, q);
        try w.print("75\n0\n76\n2\n52\n0.0\n41\n1.0\n77\n0\n78\n1\n53\n{d:.9}\n43\n{d:.9}\n44\n{d:.9}\n45\n{d:.9}\n46\n{d:.9}\n", .{ angle, lv.start.x, lv.start.y, lv.offset.x, lv.offset.y });
        if (lv.dash < 1) {
            try w.print("79\n2\n49\n{d:.9}\n49\n{d:.9}\n", .{ lv.dash * len, -(1 - lv.dash) * len });
        } else try w.writeAll("79\n0\n");
        try w.writeAll("98\n0\n");
    }
    return levels;
}

/// Writes a node that `cubicSpline` accepts as a SPLINE on layer 0, preceded by its solid
/// `HATCH` when its fill colour is in `fill_colours`, and returns the entity count. Null
/// leaves the node to `emitNode`. A reference writes a tree canopy
/// this way: 1 HATCH of 72 edges and 2 SPLINE.
///
/// A node that a block body holds takes the other SPLINE forms of a layer's node too
/// (`bezierSpline` with no plane frame, `openCubicSpline`, `polylineSpanSpline`), preceded by
/// its `WIPEOUT` and its `HATCH` as on a layer: a reference writes a curve the same way in a
/// symbol, plug-in or group block as on its layer. A node whose +53 is 0x80 needs the plane
/// table, which a block walk does not hold, and stays a polyline. `mask` false leaves the
/// `WIPEOUT` to the caller: a plug-in body orders its masks itself (`pluginMasks`).
pub fn emitBlockCurve(w: anytype, ctx: *const DefWalk, e: Edge, owner: u32, mask: bool) !?usize {
    const cubic = cubicSpline(ctx.stream, e, ctx.k, ctx.points);
    const curve = cubic orelse bezierSpline(ctx.stream, null, e, ctx.k, ctx.points) orelse openCubicSpline(ctx.stream, e, ctx.k, ctx.points) orelse polylineSpanSpline(ctx.stream, e, ctx.k, ctx.points) orelse return null;
    var n: usize = 0;
    if (mask and cubic == null) n += try emitBlockMask(w, ctx, e, owner, null);
    if (if (ctx.fills) hatchColour(ctx.stream, e, ctx.class_record) else null) |fc| {
        if (fc) |c| {
            if (splineHatch(curve, ctx.mask_points)) |q| {
                try emitHatch(w, "0", q, curve.z, c, ctx.gen, owner);
                ctx.hatched.* += 1;
                n += 1;
            } else ctx.hatch_declined.* += 1;
        } else ctx.hatch_declined.* += 1;
    }
    {
        const saved_lt = setLineType(ctx.stream, e);
        defer main.cur_ltype = saved_lt;
        try emitSpline(w, "0", nodeLineweight(ctx.stream, e, ctx.class_record), nodePen(ctx.stream, e, ctx.class_record), curve, ctx.gen, owner);
    }
    // The header takes the control points of a SPLINE, as the model-space SPLINE below does.
    for (curve.ctrl) |p| try growRec(ctx.bbox, ctx.ext, p.x, p.y);
    ctx.written[21] += 1;
    ctx.cubic_splined.* += 1;
    return n + 1;
}

/// Write the td13 rounded rectangle `r` of `e` as one closed SPLINE at z 0 with the native
/// knots and the 18 points of `RoundedRect.nativeNet`. `model` takes the extent of a
/// model-space SPLINE. A block SPLINE grows the box of the definition being walked.
pub fn emitRoundedRect(w: anytype, ctx: *const DefWalk, e: Edge, r: unsup_nodes.RoundedRect, layer: []const u8, owner: u32, model: ?*[4]f64) !void {
    const k = ctx.k;
    const net = r.nativeNet();
    {
        const saved_lt = setLineType(ctx.stream, e);
        defer main.cur_ltype = saved_lt;
        try emitSplineKnots(w, layer, nodeLineweight(ctx.stream, e, ctx.class_record), nodePen(ctx.stream, e, ctx.class_record), &net, k, &unsup_nodes.native_knots, 0, ctx.gen, owner);
    }
    for (net) |p| {
        if (model) |b| bboxGrow(b, p[0] * k, p[1] * k) else try growRec(ctx.bbox, ctx.ext, p[0] * k, p[1] * k);
    }
}

/// Write the td13 `e` in a block on layer 0, after its `WIPEOUT` when `emitBlockMask` masks
/// it, as a layer's td13 is. A reference writes a white rounded rectangle in a group block as a
/// WIPEOUT of 261 vertices, the `maskOutline` clip, before its SPLINE. Returns the entity
/// count, or null when `unsupported_nodes.decodeAt` gives no rounded rectangle.
pub fn emitBlockRoundedRect(w: anytype, ctx: *const DefWalk, e: Edge, owner: u32) !?usize {
    if (e.td != unsup_nodes.rbox_type) return null;
    const r = switch (unsup_nodes.decodeAt(ctx.stream, e.off, .{})) {
        .rounded_rect => |r| r,
        else => return null,
    };
    const masks = try emitBlockMask(w, ctx, e, owner, null);
    try emitRoundedRect(w, ctx, e, r, "0", owner, null);
    ctx.written[13] += 1;
    return masks + 1;
}

/// The definition a td15 symbol instance points at, through the ref list.
pub fn symbolDefAddr(stream: []const u8, ref_off: usize, ref_entries: usize, off: usize) ?u64 {
    if (off + 146 > stream.len) return null;
    const ref = std.mem.readInt(u32, stream[off + 142 ..][0..4], .little);
    if (ref >= ref_entries) return null;
    const a = std.mem.readInt(u64, stream[ref_off + 84 + ref * 12 ..][0..8], .little);
    return if (a == 0) null else a;
}

test "emitModelFills: a fill-only box on a layer grows the drawing extent by its HATCH" {
    var classes = std.AutoHashMap(u16, usize).init(std.testing.allocator);
    defer classes.deinit();
    // A box on a layer: own style 0, flags 0x0598, own colour
    // 0x04ec, class pattern 2. The box runs from (20, 10) to (50, 15) in mm.
    var buf = [_]u8{0} ** 360;
    std.mem.writeInt(u16, buf[0x20..][0..2], 949, .little);
    std.mem.writeInt(u16, buf[0x24..][0..2], 0x0598, .little);
    std.mem.writeInt(u16, buf[0x58..][0..2], 0x04ec, .little);
    for ([_]struct { at: usize, v: f64 }{
        .{ .at = 104, .v = 10 }, .{ .at = 112, .v = 20 }, .{ .at = 120, .v = 15 }, .{ .at = 128, .v = 50 },
        .{ .at = 140, .v = 10 }, .{ .at = 148, .v = 20 }, .{ .at = 164, .v = 1 },  .{ .at = 172, .v = 30 },
        .{ .at = 180, .v = 5 },
    }) |f| std.mem.writeInt(u64, buf[f.at..][0..8], @bitCast(f.v), .little);
    std.mem.writeInt(i32, buf[256 + 90 ..][0..4], 2, .little);
    // The class's fill pattern (`fillPattern`, +96) is 1, solid.
    std.mem.writeInt(i32, buf[256 + 96 ..][0..4], 1, .little);
    try classes.put(949, 256);
    const box = Edge{ .owner = 0, .off = 0, .td = 3, .size = 188 };
    try std.testing.expect(unstroked(&buf, box, &classes));

    var out: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer out.deinit();
    var q: [8]Pt = undefined;
    const inf = std.math.inf(f64);
    var bbox = [4]f64{ inf, inf, -inf, -inf };
    var gen = HandleGen{};
    var masked: usize = 0;
    var hatched: usize = 0;
    var declined: usize = 0;
    const n = try emitModelFills(&out.writer, &buf, box, 1, &classes, "Facades", &q, &bbox, &gen, &masked, &hatched, &declined, null, null, .{ .v = 0 });
    try std.testing.expectEqual(@as(usize, 1), n);
    try std.testing.expectEqual(@as(usize, 1), hatched);
    try std.testing.expectEqual(@as(usize, 0), masked);
    try std.testing.expectEqual([4]f64{ 20, 10, 50, 15 }, bbox);
    try std.testing.expect(std.mem.indexOf(u8, out.written(), "0\nHATCH\n") != null);

    // A colour outside `fill_colours` writes nothing and leaves the extent empty.
    std.mem.writeInt(u16, buf[0x58..][0..2], 0x04ef, .little);
    bbox = .{ inf, inf, -inf, -inf };
    try std.testing.expectEqual(@as(usize, 0), try emitModelFills(&out.writer, &buf, box, 1, &classes, "Facades", &q, &bbox, &gen, &masked, &hatched, &declined, null, null, .{ .v = 0 }));
    try std.testing.expectEqual(@as(usize, 1), declined);
    try std.testing.expectEqual(inf, bbox[0]);
}

test "emitModelFills: a white box on a layer grows the drawing extent by its WIPEOUT" {
    var classes = std.AutoHashMap(u16, usize).init(std.testing.allocator);
    defer classes.deinit();
    // Own colour 0x0100, own pattern 2 and fill pattern 1 under flags 0, as `maskOutline`
    // masks. The box runs from (20, 10) to (50, 15) in mm.
    var buf = [_]u8{0} ** 360;
    std.mem.writeInt(u16, buf[0x20..][0..2], 949, .little);
    std.mem.writeInt(i32, buf[0x50..][0..4], 2, .little);
    std.mem.writeInt(i32, buf[0x64..][0..4], 1, .little);
    std.mem.writeInt(u16, buf[0x58..][0..2], mask_fill, .little);
    for ([_]struct { at: usize, v: f64 }{
        .{ .at = 104, .v = 10 }, .{ .at = 112, .v = 20 }, .{ .at = 120, .v = 15 }, .{ .at = 128, .v = 50 },
        .{ .at = 140, .v = 10 }, .{ .at = 148, .v = 20 }, .{ .at = 164, .v = 1 },  .{ .at = 172, .v = 30 },
        .{ .at = 180, .v = 5 },
    }) |f| std.mem.writeInt(u64, buf[f.at..][0..8], @bitCast(f.v), .little);
    try classes.put(949, 256);
    const box = Edge{ .owner = 0, .off = 0, .td = 3, .size = 188 };

    var out: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer out.deinit();
    var q: [8]Pt = undefined;
    const inf = std.math.inf(f64);
    var bbox = [4]f64{ inf, inf, -inf, -inf };
    var gen = HandleGen{};
    var masked: usize = 0;
    var hatched: usize = 0;
    var declined: usize = 0;
    const n = try emitModelFills(&out.writer, &buf, box, 1, &classes, "Facades", &q, &bbox, &gen, &masked, &hatched, &declined, null, null, .{ .v = 0 });
    try std.testing.expectEqual(@as(usize, 1), n);
    try std.testing.expectEqual(@as(usize, 1), masked);
    try std.testing.expectEqual(@as(usize, 0), hatched);
    try std.testing.expectEqual([4]f64{ 20, 10, 50, 15 }, bbox);
    try std.testing.expect(std.mem.indexOf(u8, out.written(), "0\nWIPEOUT\n") != null);
}

test "foldExtents: a tilted placement carries the z extent of a qPoly and of a nested block into x and y" {
    const inf = std.math.inf(f64);
    const empty = [4]f64{ inf, inf, -inf, -inf };
    // The qPoly (0,0,0),(100,0,0),(100,50,300),(0,50,0) under Rx(pi/2): y becomes -z, so the
    // drawing spans y -300..0. The xy box of the points alone gives 0..0.
    var blocks = [_]BlockDef{ .{ .addr = 1 }, .{ .addr = 2 } };
    for ([_][3]f64{ .{ 0, 0, 0 }, .{ 100, 0, 0 }, .{ 100, 50, 300 }, .{ 0, 50, 0 } }) |q| box3Grow(&blocks[0].box3, q);
    const c = @cos(std.math.pi / 2.0);
    const rx = [9]f64{ 1, 0, 0, 0, c, 1, 0, -1, c };
    var bbox = empty;
    foldExtents(&blocks, &.{.{ .parent = null, .child = 0, .m = rx, .t = .{ 0, 0, 0 }, .k = 1 }}, &bbox);
    try std.testing.expectApproxEqAbs(@as(f64, 0), bbox[0], 1e-9);
    try std.testing.expectApproxEqAbs(@as(f64, -300), bbox[1], 1e-9);
    try std.testing.expectApproxEqAbs(@as(f64, 100), bbox[2], 1e-9);
    try std.testing.expectApproxEqAbs(@as(f64, 0), bbox[3], 1e-9);

    // The same qPoly placed untilted at z = 30 inside block 1, which model space places under
    // Rx(pi/2) at (10,20,0). The parent is listed first, so the fold needs a second pass. The
    // child's z range 30..330 becomes y 20-330..20-30.
    bbox = empty;
    const id = [9]f64{ 1, 0, 0, 0, 1, 0, 0, 0, 1 };
    foldExtents(&blocks, &.{
        .{ .parent = null, .child = 1, .m = rx, .t = .{ 10, 20, 0 }, .k = 1 },
        .{ .parent = 1, .child = 0, .m = id, .t = .{ 0, 0, 30 }, .k = 1 },
    }, &bbox);
    try std.testing.expectApproxEqAbs(@as(f64, 10), bbox[0], 1e-9);
    try std.testing.expectApproxEqAbs(@as(f64, -310), bbox[1], 1e-9);
    try std.testing.expectApproxEqAbs(@as(f64, 110), bbox[2], 1e-9);
    try std.testing.expectApproxEqAbs(@as(f64, -10), bbox[3], 1e-9);

    // A 2D block lies at z = 0, so the same tilt flattens its y extent to the placement's y.
    var flat = [_]BlockDef{.{ .addr = 1, .bbox = .{ 0, 0, 100, 50 } }};
    bbox = empty;
    foldExtents(&flat, &.{.{ .parent = null, .child = 0, .m = rx, .t = .{ 0, 20, 0 }, .k = 2 }}, &bbox);
    try std.testing.expectApproxEqAbs(@as(f64, 40), bbox[1], 1e-9);
    try std.testing.expectApproxEqAbs(@as(f64, 40), bbox[3], 1e-9);
}

test "symbolPlacement: a framed symbol instance is placed through its plane frame" {
    // A frame table of one frame, rotation 90 degrees and f = (1000, 2000, 300) mm, then a
    // A symbol instance (td15) with matrix identity and translation (10, 20, 0) mm in that frame.
    const tbl = 130 + 96;
    var s = [_]u8{0} ** (tbl + 280);
    s[25] = 76;
    @memcpy(s[80..84], "TDMD");
    @memcpy(s[86..90], "NDPD");
    std.mem.writeInt(u32, s[120..124], 1, .little);
    const f = [12]f64{ 0, 1, 0, -1, 0, 0, 0, 0, 1, 1000, 2000, 300 };
    for (f, 0..) |v, j| std.mem.writeInt(u64, s[130 + 8 * j ..][0..8], @bitCast(v), .little);
    const o = tbl;
    s[o + 25] = 15;
    const m = [9]f64{ 1, 0, 0, 0, 1, 0, 0, 0, 1 };
    for (m, 0..) |v, j| std.mem.writeInt(u64, s[o + 150 + 8 * j ..][0..8], @bitCast(v), .little);
    std.mem.writeInt(u64, s[o + 222 ..][0..8], @bitCast(@as(f64, 10)), .little);
    std.mem.writeInt(u64, s[o + 230 ..][0..8], @bitCast(@as(f64, 20)), .little);

    var invalid: usize = 0;
    // Unframed: the stored placement.
    var p = symbolPlacement(&s, 0, o, 1e-3, &invalid);
    try std.testing.expectEqual(@as(f64, 10), p.t[0]);
    try std.testing.expectEqual(@as(f64, 1), p.m[0]);

    s[o + 53] = 0x80;
    p = symbolPlacement(&s, 0, o, 1e-3, &invalid);
    // Fᵀ(10, 20, 0) + f = (-20, 10, 0) + (1000, 2000, 300).
    try std.testing.expectApproxEqAbs(@as(f64, 980), p.t[0], 1e-9);
    try std.testing.expectApproxEqAbs(@as(f64, 2010), p.t[1], 1e-9);
    try std.testing.expectApproxEqAbs(@as(f64, 300), p.t[2], 1e-9);
    try std.testing.expectApproxEqAbs(@as(f64, 90), decompose(p.m).rot_deg, 1e-9);
    // No table, or a frame index past its count: the stored placement.
    try std.testing.expectEqual(@as(f64, 10), symbolPlacement(&s, null, o, 1e-3, &invalid).t[0]);
    std.mem.writeInt(u16, s[o + 50 ..][0..2], 1, .little);
    try std.testing.expectEqual(@as(f64, 10), symbolPlacement(&s, 0, o, 1e-3, &invalid).t[0]);
    std.mem.writeInt(u16, s[o + 50 ..][0..2], 0, .little);
    // A tilted frame would move the INSERT out of the xy plane, and is not taken.
    std.mem.writeInt(u64, s[130 + 8 * 8 ..][0..8], @bitCast(@as(f64, 0.5)), .little);
    try std.testing.expectEqual(@as(f64, 10), symbolPlacement(&s, 0, o, 1e-3, &invalid).t[0]);
}

test "readNameEntries: an accented class name reads as UTF-8 and matches its accented design layer" {
    const gpa = std.testing.allocator;
    // One entry, ref 7, "Étage-Murs" as UTF-16LE: the class of an object on design layer "Étage".
    const name = [_]u16{ 0xC9, 't', 'a', 'g', 'e', '-', 'M', 'u', 'r', 's' };
    var raw: [8 + 2 * name.len]u8 = undefined;
    std.mem.writeInt(u32, raw[0..4], 7, .little);
    std.mem.writeInt(u32, raw[4..8], 2 * name.len, .little);
    for (name, 0..) |cu, i| std.mem.writeInt(u16, raw[8 + 2 * i ..][0..2], cu, .little);

    var u = (try readNameEntries(gpa, &raw, 0, raw.len, 1, true)).?;
    defer u.deinit(gpa);
    try std.testing.expectEqualStrings("\u{C9}tage-Murs", u.get(7).?);
    try std.testing.expectEqual(@as(usize, 0), u.lossy);
    // The `solid` report keeps the ASCII reading.
    var a = (try readNameEntries(gpa, &raw, 0, raw.len, 1, false)).?;
    defer a.deinit(gpa);
    try std.testing.expectEqualStrings("?tage-Murs", a.get(7).?);

    for ([_]bool{ true, false }) |utf8| {
        var classes = std.AutoHashMap(u16, []const u8).init(gpa);
        defer classes.deinit();
        try classes.put(7, if (utf8) u.get(7).? else a.get(7).?);
        var design = [_]DxfLayer{.{}};
        design[0].setName("\u{C9}tage");
        const lr = LayerRule{ .classes = &classes, .design = &design };
        var stream = [_]u8{0} ** 0x22;
        std.mem.writeInt(u16, stream[0x20..0x22], 7, .little);
        const e = Edge{ .owner = 1, .off = 0, .td = 2, .size = stream.len };
        const got = lr.derive(&stream, e, &design[0]);
        if (utf8) try std.testing.expectEqualStrings("Murs", got.?) else try std.testing.expect(got == null);
    }
}

test "insertCycle: a block that INSERTs itself through other blocks, and none in a tree of INSERTs" {
    const a = std.testing.allocator;
    const id = [9]f64{ 1, 0, 0, 0, 1, 0, 0, 0, 1 };
    const P = struct {
        pub fn of(parent: ?usize, child: usize) Placement {
            return .{ .parent = parent, .child = child, .m = id, .t = .{ 0, 0, 0 }, .k = 1 };
        }
    };
    try std.testing.expectEqual(@as(?usize, null), try insertCycle(a, 4, &.{ P.of(null, 0), P.of(0, 1), P.of(0, 2), P.of(1, 3), P.of(2, 3) }));
    try std.testing.expectEqual(@as(?usize, 1), try insertCycle(a, 4, &.{ P.of(null, 0), P.of(0, 1), P.of(1, 2), P.of(2, 1) }));
    try std.testing.expectEqual(@as(?usize, 3), try insertCycle(a, 4, &.{P.of(3, 3)}));
}

test "decomposeFull: a shear, a NaN and a zero axis are refused with their cause" {
    var why: PlanDecline = undefined;
    const o = [3]f64{ 0, 0, 0 };
    const shear = [9]f64{ 1, 0, 0, 0.2, 1, 0, 0, 0, 1 };
    try std.testing.expect(decomposeFull(shear, o, &why) == null);
    try std.testing.expectEqual(PlanDecline.shear, why);
    // A shear that moves z only: rows 0 and 2 are not perpendicular.
    const zshear = [9]f64{ 1, 0, 0.3, 0, 1, 0, 0, 0, 1 };
    try std.testing.expect(decomposeFull(zshear, o, &why) == null);
    try std.testing.expectEqual(PlanDecline.shear, why);
    // Shears of 5e-8, 1e-6 and 1e-3 lie between the limit 1e-9 and 1e-7, 1e-5 or 1e-1.
    for ([_]f64{ 5e-8, 1e-6, 1e-3 }) |e| {
        try std.testing.expect(decomposeFull(testMul(.{ 1, 0, 0, 0, 1, 0, e, 0, 1 }, testRot(0, 0.4)), o, &why) == null);
        try std.testing.expectEqual(PlanDecline.shear, why);
    }
    const nan = [9]f64{ 1, 0, 0, 0, std.math.nan(f64), 0, 0, 0, 1 };
    try std.testing.expect(decomposeFull(nan, o, &why) == null);
    try std.testing.expectEqual(PlanDecline.nonfinite_matrix, why);
    const flat = [9]f64{ 1, 0, 0, 0, 1, 0, 0, 0, 0 };
    try std.testing.expect(decomposeFull(flat, o, &why) == null);
    try std.testing.expectEqual(PlanDecline.singular, why);
    // A mirror is a negative y scale, and a non-uniform scale is kept per axis.
    const f = decomposeFull(.{ 0, 2, 0, 3, 0, 0, 0, 0, 1 }, o, &why).?;
    try std.testing.expectApproxEqAbs(@as(f64, 2), f.s[0], 1e-12);
    try std.testing.expectApproxEqAbs(@as(f64, -3), f.s[1], 1e-12);
    try std.testing.expectApproxEqAbs(@as(f64, 1), f.s[2], 1e-12);
}

test "decomposeFull: a NaN or infinite translation component is refused, and so is one that k or the OCS overflows" {
    var why: PlanDecline = undefined;
    const tilt = testMul(testRot(0, 0.4), testRot(2, 0.3));
    const bad = [_]f64{ std.math.nan(f64), std.math.inf(f64), -std.math.inf(f64) };
    for (0..3) |i| for (bad) |v| {
        var t = [3]f64{ 10, 20, 30 };
        t[i] = v;
        try std.testing.expect(decomposeFull(tilt, t, &why) == null);
        try std.testing.expectEqual(PlanDecline.nonfinite_translation, why);
    };
    // The normal (0.6, 0.6, 0.53) has the OCS x axis (-0.707, 0.707, 0). The finite
    // translation (big, -big, 0) projects on it to -1.414 big, past the largest f64.
    const big = std.math.floatMax(f64);
    try std.testing.expect(decomposeFull(testFromNormal(0.6, 0.6), .{ big, -big, 0 }, &why) == null);
    try std.testing.expectEqual(PlanDecline.nonfinite_translation, why);
    try std.testing.expect(decomposeFull(tilt, .{ 1e300, 0, 0 }, &why) != null);
}

test "arbitraryAxis: x is (0, 0, 1) x n when |n.x| or |n.y| is 1/64 or more, and (0, 1, 0) x n below that" {
    const Case = struct { n: [2]f64, ax: [3]f64 };
    const e = 1.0 / 64.0;
    const cases = [_]Case{
        // (0, 0, 1) x n is (-n.y, n.x, 0) over its length.
        .{ .n = .{ e, 0 }, .ax = .{ 0, 1, 0 } },
        .{ .n = .{ 0, e }, .ax = .{ -1, 0, 0 } },
        .{ .n = .{ 0, 0.02 }, .ax = .{ -1, 0, 0 } },
        .{ .n = .{ 0.02, 0 }, .ax = .{ 0, 1, 0 } },
        // (0, 1, 0) x n is (n.z, 0, -n.x) over its length.
        .{ .n = .{ 0, 0.01 }, .ax = .{ 1, 0, 0 } },
        .{ .n = .{ 0, 0 }, .ax = .{ 1, 0, 0 } },
    };
    for (cases) |c| {
        const n = [3]f64{ c.n[0], c.n[1], @sqrt(1 - c.n[0] * c.n[0] - c.n[1] * c.n[1]) };
        const b = arbitraryAxis(n);
        for (0..3) |i| try std.testing.expectApproxEqAbs(c.ax[i], b[0][i], 2e-4);
    }
}

test "instancePlacement: a stored scale of type 2 or 3 places p S M + k t, through the plan and full INSERT" {
    const a = std.testing.allocator;
    var s = [_]u8{0} ** 280;
    std.mem.writeInt(u32, s[0..4], 280, .little);
    s[25] = 15;
    const put = struct {
        pub fn f(b: []u8, o: usize, v: f64) void {
            std.mem.writeInt(u64, b[o..][0..8], @bitCast(v), .little);
        }
    }.f;
    const t = [3]f64{ 100, -200, 30 };
    for (t, 0..) |v, i| put(&s, 222 + 8 * i, v);
    const mirror_x = [9]f64{ -1, 0, 0, 0, 1, 0, 0, 0, 1 };
    const nan = std.math.nan(f64);
    const Case = struct { m: [9]f64, kind: u16, f: [3]f64, k: f64 = 1, mode: PlanMode = .none, s: [3]f64, invalid: usize = 0 };
    for ([_]Case{
        // A trellis instance: a half turn with 0.7 in each factor, type 3 and type 2.
        .{ .m = testRot(2, std.math.pi), .kind = 3, .f = .{ 0.7, 0.7, 0.7 }, .s = .{ 0.7, 0.7, 0.7 } },
        .{ .m = testRot(2, std.math.pi), .kind = 2, .f = .{ 0.7, 0.7, 0.7 }, .s = .{ 0.7, 0.7, 0.7 } },
        // A mirror with inch units, and the nonuniform factors of two instances of one document.
        .{ .m = testMul(mirror_x, testRot(2, 0.4)), .kind = 2, .f = .{ 0.5, 0.5, 0.5 }, .k = 25.4, .s = .{ 0.5, 0.5, 0.5 } },
        .{ .m = testRot(2, 1.1), .kind = 3, .f = .{ 0.3, 0.9, 0.9 }, .s = .{ 0.3, 0.9, 0.9 } },
        // A tilted full-path instance with a nonuniform scale and a mirror.
        .{ .m = testMul(mirror_x, testRot(0, 0.5)), .kind = 3, .f = .{ 2, 3, 0.5 }, .mode = .full, .s = .{ 2, 3, 0.5 } },
        // Type 1 leaves the factors unread. A factor of 0 or NaN is invalid.
        .{ .m = testRot(2, 0.4), .kind = 1, .f = .{ 0.7, 0.7, 0.7 }, .s = .{ 1, 1, 1 } },
        .{ .m = testRot(2, 0.4), .kind = 3, .f = .{ 0.7, 0, 0.7 }, .s = .{ 1, 1, 1 }, .invalid = 1 },
        .{ .m = testRot(2, 0.4), .kind = 2, .f = .{ nan, nan, nan }, .s = .{ 1, 1, 1 }, .invalid = 1 },
    }) |c| {
        for (c.m, 0..) |v, i| put(&s, 150 + 8 * i, v);
        std.mem.writeInt(u16, s[254..256], c.kind, .little);
        for (c.f, 0..) |v, i| put(&s, 256 + 8 * i, v);
        var invalid: usize = 0;
        const pl = instancePlacement(&s, 0, c.k, &invalid);
        try std.testing.expectEqual(c.invalid, invalid);
        var gen = HandleGen{};
        var plan = PlanStats{};
        var out: std.Io.Writer.Allocating = .init(a);
        defer out.deinit();
        const b = BlockDef{ .addr = 1, .plan_mode = c.mode };
        _ = (try writeSymbolInsert(&out.writer, pl, &b, "0", &gen, false, 0, &plan)) orelse return error.TestUnexpectedNull;
        try std.testing.expectEqual(@as(usize, if (c.mode == .full) 1 else 0), plan.full_inserts);
        // writeInsertPlaced writes no normal, and the DXF default is (0, 0, 1).
        try out.writer.writeAll("210\n0\n220\n0\n230\n1\n");
        for ([_][3]f64{ .{ -85, -85, 0 }, .{ 85, -85, 0 }, .{ 85, 85, 40 } }) |q| {
            const want = testPlace(c.m, .{ c.k * t[0], c.k * t[1], c.k * t[2] }, .{ c.s[0] * q[0], c.s[1] * q[1], c.s[2] * q[2] });
            const got = try testDxfPoint(out.written(), q);
            for (0..3) |i| try std.testing.expectApproxEqAbs(want[i], got[i], 1e-4);
        }
    }
    // A quarter turn about x on the plan path writes 43 as the z row length. Two lamp
    // symbol instances of one document store this matrix.
    {
        var gen = HandleGen{};
        var plan = PlanStats{};
        var out: std.Io.Writer.Allocating = .init(a);
        defer out.deinit();
        const b = BlockDef{ .addr = 1 };
        _ = try writeSymbolInsert(&out.writer, .{ .parent = null, .child = 0, .m = .{ 1, 0, 0, 0, 0, 1, 0, -1, 0 }, .t = t, .k = 1 }, &b, "0", &gen, false, 0, &plan);
        try std.testing.expect(std.mem.indexOf(u8, out.written(), "\n43\n1.0\n") != null);
        out.clearRetainingCapacity();
        _ = try writeSymbolInsert(&out.writer, .{ .parent = null, .child = 0, .m = .{ 1, 0, 0, 0, 0, 1, 0, -0.5, 0 }, .t = t, .k = 1 }, &b, "0", &gen, false, 0, &plan);
        try std.testing.expect(std.mem.indexOf(u8, out.written(), "\n43\n0.5\n") != null);
    }
    // A node shorter than 280 bytes has no scale fields.
    std.mem.writeInt(u16, s[254..256], 3, .little);
    for (0..3) |i| put(&s, 256 + 8 * i, 0.7);
    std.mem.writeInt(u32, s[0..4], 254, .little);
    var invalid: usize = 0;
    try std.testing.expectApproxEqAbs(@as(f64, 1), decompose(instancePlacement(&s, 0, 1, &invalid).m).sx, 1e-12);
    // Two plug-in children that differ in their scale alone keep two keys.
    std.mem.writeInt(u32, s[0..4], 280, .little);
    const k07 = pluginKey(&s, 0, 15);
    put(&s, 256, 0.5);
    try std.testing.expect(k07.? != pluginKey(&s, 0, 15).?);
}

test "holeTiles: the tiles cover the outline minus its holes and merge where their sides continue" {
    const a = std.testing.allocator;
    const r = struct {
        pub fn ring(x0: f64, y0: f64, x1: f64, y1: f64) [5]Pt {
            return .{ .{ .x = x0, .y = y0 }, .{ .x = x1, .y = y0 }, .{ .x = x1, .y = y1 }, .{ .x = x0, .y = y1 }, .{ .x = x0, .y = y0 } };
        }
        pub fn area(t: []const [5]Pt) f64 {
            var sum: f64 = 0;
            for (t) |q| for (q[0..4], q[1..]) |p, n| {
                sum += p.x * n.y - n.x * p.y;
            };
            return @abs(sum) / 2;
        }
    };
    const plate = r.ring(0, 0, 450, 575);
    const slot = r.ring(100, 100, 200, 400);
    var t = try holeTiles(a, &plate, &.{&slot});
    defer t.deinit(a);
    try std.testing.expectEqual(@as(usize, 4), t.items.len);
    try std.testing.expectApproxEqAbs(@as(f64, 450 * 575 - 100 * 300), r.area(t.items), 1e-6);
    // A slot that reaches the plate's left edge leaves one tile above and one right of it.
    const edge = r.ring(0, 100, 200, 400);
    var u = try holeTiles(a, &plate, &.{&edge});
    defer u.deinit(a);
    try std.testing.expectApproxEqAbs(@as(f64, 450 * 575 - 200 * 300), r.area(u.items), 1e-6);
    // A vertex at (300,300) lies on the line from (400,0) to (200,600), so both sides of the
    // two slabs continue and their tiles merge. A vertex at (350,300) bends the right side.
    for ([_]struct { x: f64, tiles: usize, area: f64 }{
        .{ .x = 300, .tiles = 1, .area = 120000 },
        .{ .x = 350, .tiles = 2, .area = 135000 },
    }) |c| {
        const tri = [_]Pt{ .{ .x = 0, .y = 0 }, .{ .x = 400, .y = 0 }, .{ .x = c.x, .y = 300 }, .{ .x = 200, .y = 600 }, .{ .x = 0, .y = 0 } };
        var v = try holeTiles(a, &tri, &.{});
        defer v.deinit(a);
        try std.testing.expectEqual(c.tiles, v.items.len);
        try std.testing.expectApproxEqAbs(c.area, r.area(v.items), 1e-6);
    }
}

test "emitModelFills: a white polygon whose fill pattern names a td 120 gradient writes a gradient HATCH from its first two stops along the td 121 axis" {
    const gpa = std.testing.allocator;
    var s = TestStream{};
    defer s.deinit();
    _ = try s.node(128, 31);
    var classes = std.AutoHashMap(u16, usize).init(gpa);
    defer classes.deinit();
    try classes.put(0, 0);
    const off = try testFilledPolygon(&s, 5, .{ 2.5, 4.5, 33.75, 21.25 }, mask_fill, 0, 0);
    std.mem.writeInt(i32, s.buf.items[off + 0x64 ..][0..4], -9, .little);
    const ft = try s.node(136, fill_transform_node);
    @memcpy(s.buf.items[ft + 8 .. ft + 12], &NODE_MAGIC);
    for ([_]f64{ 12.875, 2.5, 12.875, 33.75 }, 0..) |v, i| s.put(ft + 0x50 + 8 * i, v);
    const g = try s.node(156, gradient_node);
    std.mem.writeInt(u16, s.buf.items[g + 0x52 ..][0..2], 3, .little);
    for ([_][3]u16{ .{ 255, 255, 255 }, .{ 255, 255, 0 }, .{ 0, 0, 0 } }, 0..) |rgb, i| {
        for (rgb, 0..) |v, j| std.mem.writeInt(u16, s.buf.items[g + 0x54 + 24 * i + 16 + 2 * j ..][0..2], v, .little);
    }
    const e = Edge{ .owner = 0, .off = off, .td = 5, .size = std.mem.readInt(u32, s.buf.items[off..][0..4], .little) };
    var offs = [_]usize{ 0, off, g };
    var td = [_]u8{ 31, 5, gradient_node };
    var links = [_]u32{Tree.no_node} ** 3;
    var tree = Tree{ .off = &offs, .td = &td, .parent = &links, .first_child = &links, .next_sibling = &links };
    defer tree.by_ref.deinit(gpa);
    try tree.by_ref.put(gpa, 9, 2);
    var out: std.Io.Writer.Allocating = .init(gpa);
    defer out.deinit();
    var q: [8]Pt = undefined;
    const inf = std.math.inf(f64);
    var bbox = [4]f64{ inf, inf, -inf, -inf };
    var gen = HandleGen{};
    var masked: usize = 0;
    var hatched: usize = 0;
    var declined: usize = 0;
    try std.testing.expectEqual(@as(usize, 1), try emitModelFills(&out.writer, s.buf.items, e, 1, &classes, "None", &q, &bbox, &gen, &masked, &hatched, &declined, &tree, null, .{ .v = 0 }));
    const o = out.written();
    try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, o, "0\nHATCH\n"));
    try std.testing.expectEqual(@as(usize, 0), std.mem.count(u8, o, "WIPEOUT"));
    for ([_][]const u8{ "\n450\n1\n", "\n460\n0.000000000\n", "\n63\n7\n421\n16777215\n", "\n63\n2\n421\n16776960\n", "\n470\nCYLINDER\n", "\n1010\n2.500000000\n1020\n12.875000000\n" }) |want|
        try std.testing.expect(std.mem.indexOf(u8, o, want) != null);
    try std.testing.expectEqual([4]f64{ 2.5, 4.5, 33.75, 21.25 }, bbox);
    // A td 66 hatch at ref 9 leaves the polygon to the mask.
    td[2] = hatch_def_node;
    out.clearRetainingCapacity();
    _ = try emitModelFills(&out.writer, s.buf.items, e, 1, &classes, "None", &q, &bbox, &gen, &masked, &hatched, &declined, &tree, null, .{ .v = 0 });
    try std.testing.expectEqual(@as(usize, 0), std.mem.count(u8, out.written(), "450\n1\n"));
    try std.testing.expectEqual(@as(usize, 1), masked);
    // A gradient with one stop writes no HATCH, and the mask keeps the lines under it hidden.
    td[2] = gradient_node;
    std.mem.writeInt(u16, s.buf.items[g + 0x52 ..][0..2], 1, .little);
    out.clearRetainingCapacity();
    try std.testing.expectEqual(@as(usize, 1), try emitModelFills(&out.writer, s.buf.items, e, 1, &classes, "None", &q, &bbox, &gen, &masked, &hatched, &declined, &tree, null, .{ .v = 0 }));
    try std.testing.expectEqual(@as(usize, 0), std.mem.count(u8, out.written(), "0\nHATCH\n"));
    try std.testing.expectEqual(@as(usize, 2), masked);
}

test "emitPatternHatch: resource.hatch.placed writes the two families of its reference" {
    var def: [test_rosetta_hatch.len / 2]u8 = undefined;
    _ = try std.fmt.hexToBytes(&def, test_rosetta_hatch);
    var out = std.Io.Writer.Allocating.init(std.testing.allocator);
    defer out.deinit();
    var gen = HandleGen{};
    try std.testing.expectEqual(@as(usize, 2), try emitPatternHatch(&out.writer, &def, "L", &test_square, 0, 1, null, 5, null, &gen, H_BR_MODEL));
    const got = out.written();
    for ([_][]const u8{
        "2\nVW_HATCH_9\n70\n0\n",
        "53\n56.309932474\n43\n0.000000000\n44\n0.000000000\n45\n6.350000000\n46\n-19.050000000\n79\n0\n",
        "2\nVW_HATCH_9-1\n70\n0\n",
        "53\n112.619864948\n43\n0.000000000\n44\n12.700000000\n45\n12.700000000\n46\n3.175000000\n79\n2\n49\n33.020000000\n49\n-49.530000000\n",
    }) |want| try std.testing.expect(std.mem.indexOf(u8, got, want) != null);
    try std.testing.expectEqual(@as(usize, 2), std.mem.count(u8, got, "0\nHATCH\n"));
    // Bit 0x01 at +0x51 marks page-unit levels, which write nothing.
    def[0x51] |= 1;
    try std.testing.expectEqual(@as(usize, 0), try emitPatternHatch(&out.writer, &def, "L", &test_square, 0, 1, null, 5, null, &gen, H_BR_MODEL));
}

test "patternOutline: option.hatch.class_fill takes fill pattern -9 from its class through flag 0x80" {
    const gpa = std.testing.allocator;
    var s = TestStream{};
    defer s.deinit();
    _ = try s.node(128, 31);
    var classes = std.AutoHashMap(u16, usize).init(gpa);
    defer classes.deinit();
    try classes.put(0, 0);
    const off = try testFilledPolygon(&s, 5, test_plate, mask_fill, 0, 0);
    std.mem.writeInt(i32, s.buf.items[off + 0x64 ..][0..4], 0, .little);
    std.mem.writeInt(i32, s.buf.items[96..100], -9, .little);
    const ft = try s.node(136, 121);
    const e = Edge{ .owner = 0, .off = off, .td = 5, .size = std.mem.readInt(u32, s.buf.items[off..][0..4], .little) };
    var offs = [_]usize{ 0, off, 0x40 };
    var td = [_]u8{ 31, 5, hatch_def_node };
    var links = [_]u32{Tree.no_node} ** 3;
    var tree = Tree{ .off = &offs, .td = &td, .parent = &links, .first_child = &links, .next_sibling = &links };
    defer tree.by_ref.deinit(gpa);
    try tree.by_ref.put(gpa, 9, 2);
    var q: [8]Pt = undefined;
    try std.testing.expect(patternOutline(s.buf.items, &tree, e, 1, &classes, &q) == null);
    std.mem.writeInt(u16, s.buf.items[off + 0x24 ..][0..2], 0x80, .little);
    try std.testing.expectEqual(@as(usize, 0x40), patternOutline(s.buf.items, &tree, e, 1, &classes, &q).?.def);
    // Roof boxes without a HATCH: each field that differs from the rosetta boxes keeps the mask only.
    s.buf.items[ft + 0x85] = 1;
    try std.testing.expect(patternOutline(s.buf.items, &tree, e, 1, &classes, &q) == null);
    s.buf.items[ft + 0x85] = 0;
    s.buf.items[0x40 + 0x24] = 0x2;
    try std.testing.expect(patternOutline(s.buf.items, &tree, e, 1, &classes, &q) == null);
    s.buf.items[0x40 + 0x24] = 0;
    std.mem.writeInt(u16, s.buf.items[off + 0x24 ..][0..2], 0x770 | 0x80, .little);
    try std.testing.expect(patternOutline(s.buf.items, &tree, e, 1, &classes, &q) == null);
    std.mem.writeInt(u16, s.buf.items[off + 0x24 ..][0..2], 0x80, .little);
    // A ref that names a gradient is no hatch.
    td[2] = gradient_node;
    try std.testing.expect(patternOutline(s.buf.items, &tree, e, 1, &classes, &q) == null);
}

test "worldPlacements: model-space counts multiply through nested INSERTs and saturate" {
    const a = std.testing.allocator;
    const I = [9]f64{ 1, 0, 0, 0, 1, 0, 0, 0, 1 };
    const z = [3]f64{ 0, 0, 0 };
    // 0 is placed twice in model space, 1 three times in 0 and once in model space, 2 in 1,
    // 3 nowhere.
    const ps = [_]Placement{
        .{ .parent = null, .child = 0, .m = I, .t = z, .k = 1 },
        .{ .parent = null, .child = 0, .m = I, .t = z, .k = 1 },
        .{ .parent = 0, .child = 1, .m = I, .t = z, .k = 1 },
        .{ .parent = 0, .child = 1, .m = I, .t = z, .k = 1 },
        .{ .parent = 0, .child = 1, .m = I, .t = z, .k = 1 },
        .{ .parent = null, .child = 1, .m = I, .t = z, .k = 1 },
        .{ .parent = 1, .child = 2, .m = I, .t = z, .k = 1 },
    };
    const w = try worldPlacements(a, 4, &ps);
    defer a.free(w);
    try std.testing.expectEqualSlices(u64, &.{ 2, 7, 7, 0 }, w);
    // 70 levels of 2 INSERTs each pass 2^64 and stop at the maximum.
    var deep: [141]Placement = undefined;
    deep[0] = .{ .parent = null, .child = 0, .m = I, .t = z, .k = 1 };
    for (0..70) |i| {
        deep[1 + 2 * i] = .{ .parent = i, .child = i + 1, .m = I, .t = z, .k = 1 };
        deep[2 + 2 * i] = deep[1 + 2 * i];
    }
    const w2 = try worldPlacements(a, 71, &deep);
    defer a.free(w2);
    try std.testing.expectEqual(@as(u64, 1 << 63), w2[63]);
    try std.testing.expectEqual(std.math.maxInt(u64), w2[70]);
    try std.testing.checkAllAllocationFailures(a, testWorldAlloc, .{ps[0..]});
}

test "worldOccurrences: composed scales, mirrors and nonuniform counts per block" {
    const a = std.testing.allocator;
    const z = [3]f64{ 0, 0, 0 };
    const mirror_y = [9]f64{ 1, 0, 0, 0, -1, 0, 0, 0, 1 };
    const stretch_x = [9]f64{ 3, 0, 0, 0, 1, 0, 0, 0, 1 };
    const rot90 = [9]f64{ 0, 1, 0, -1, 0, 0, 0, 0, 1 };
    const half_z = [9]f64{ 1, 0, 0, 0, 1, 0, 0, 0, 0.5 };
    // Block 0 is mirrored in y in model space. Block 1 is stretched in x inside 0 and turned
    // 90 degrees in model space. Block 2 is halved in z inside 1. Block 3 has no placement.
    const ps = [_]Placement{
        .{ .parent = null, .child = 0, .m = mirror_y, .t = z, .k = 1 },
        .{ .parent = 0, .child = 1, .m = stretch_x, .t = z, .k = 1 },
        .{ .parent = null, .child = 1, .m = rot90, .t = z, .k = 1 },
        .{ .parent = 1, .child = 2, .m = half_z, .t = z, .k = 1 },
    };
    var arena = std.heap.ArenaAllocator.init(a);
    defer arena.deinit();
    const w = try worldOccurrences(a, arena.allocator(), 4, &ps);
    defer a.free(w);
    const World = export_report.World;
    try std.testing.expectEqualDeep(@as(?World, .{ .scale_min = 1, .scale_max = 1, .bound = .composite, .mirrored = 1, .nonuniform = 0, .classes = &.{
        .{ .count = 1, .mirrored = true, .scale_min = 1, .scale_max = 1 },
    } }), w[0]);
    // diag(3, -1, 1) and the 90 degree turn.
    try std.testing.expectEqualDeep(@as(?World, .{ .scale_min = 1, .scale_max = 3, .bound = .composite, .mirrored = 1, .nonuniform = 1, .classes = &.{
        .{ .count = 1, .mirrored = false, .scale_min = 1, .scale_max = 1 },
        .{ .count = 1, .mirrored = true, .scale_min = 1, .scale_max = 3 },
    } }), w[1]);
    // diag(3, -1, 0.5) and the turn halved in z.
    try std.testing.expectEqualDeep(@as(?World, .{ .scale_min = 0.5, .scale_max = 3, .bound = .composite, .mirrored = 1, .nonuniform = 2, .classes = &.{
        .{ .count = 1, .mirrored = false, .scale_min = 0.5, .scale_max = 1 },
        .{ .count = 1, .mirrored = true, .scale_min = 0.5, .scale_max = 3 },
    } }), w[2]);
    try std.testing.expectEqual(@as(?World, null), w[3]);
    try std.testing.checkAllAllocationFailures(a, testOccurrencesAlloc, .{ps[0..]});
}

test "worldOccurrences: past the cap the scales are products along the chains" {
    const a = std.testing.allocator;
    const z = [3]f64{ 0, 0, 0 };
    var ps: [export_report.occurrence_cap + 2]Placement = undefined;
    // Block 0 gets one more distinct turn of diag(2, 1, 1) than the cap holds. Block 1 sits
    // in 0 at diag(1, 2, 1). Each composed map is diag(2, 2, 1) turned, so its largest
    // singular value is 2. The product of the per-INSERT values is 4.
    for (ps[0 .. export_report.occurrence_cap + 1], 0..) |*p, i| {
        const t: f64 = @as(f64, @floatFromInt(i)) * 1e-3;
        const c = @cos(t);
        const s = @sin(t);
        p.* = .{ .parent = null, .child = 0, .m = .{ 2 * c, 2 * s, 0, -s, c, 0, 0, 0, 1 }, .t = z, .k = 1 };
    }
    ps[export_report.occurrence_cap + 1] = .{ .parent = 0, .child = 1, .m = .{ 1, 0, 0, 0, 2, 0, 0, 0, 1 }, .t = z, .k = 1 };
    var arena = std.heap.ArenaAllocator.init(a);
    defer arena.deinit();
    const w = try worldOccurrences(a, arena.allocator(), 2, &ps);
    defer a.free(w);
    try std.testing.expectEqual(export_report.ScaleBound.product, w[0].?.bound);
    try std.testing.expectEqual(@as(?[]const export_report.Occurrence, null), w[0].?.classes);
    try std.testing.expectApproxEqRel(@as(f64, 2), w[0].?.scale_max, 1e-12);
    try std.testing.expectApproxEqRel(@as(f64, 1), w[0].?.scale_min, 1e-12);
    try std.testing.expectEqual(@as(?u64, null), w[0].?.nonuniform);
    try std.testing.expectEqual(export_report.ScaleBound.product, w[1].?.bound);
    try std.testing.expectApproxEqRel(@as(f64, 4), w[1].?.scale_max, 1e-12);
    try std.testing.expectApproxEqRel(@as(f64, 1), w[1].?.scale_min, 1e-12);
    try std.testing.expectEqual(@as(u64, 0), w[1].?.mirrored);
}

test "singular3: a shear has the golden-ratio singular values" {
    const sv = singular3(.{ 1, 1, 0, 0, 1, 0, 0, 0, 1 });
    try std.testing.expectApproxEqRel(@as(f64, (@sqrt(5.0) - 1) / 2.0), sv[0], 1e-14);
    try std.testing.expectApproxEqRel(@as(f64, (@sqrt(5.0) + 1) / 2.0), sv[1], 1e-14);
    const r = singular3(.{ 0.36, 0.48, -0.8, -0.8, 0.6, 0, 0.48, 0.64, 0.6 });
    try std.testing.expectApproxEqRel(@as(f64, 1), r[0], 1e-14);
    try std.testing.expectApproxEqRel(@as(f64, 1), r[1], 1e-14);
}

test "planBlockHybrid: a symbol or plug-in plan block with 3D is hybrid, a group never is" {
    const gpa = std.testing.allocator;
    var off = [_]usize{ 0x100, 0x200, 0x300 };
    var td = [_]u8{ 16, 16, parametric_node };
    var parent = [_]u32{Tree.no_node} ** 3;
    var links = [_]u32{Tree.no_node} ** 3;
    var tree = Tree{ .off = &off, .td = &td, .parent = &parent, .first_child = &links, .next_sibling = &links };
    defer tree.by_off.deinit(gpa);
    for (off, 0..) |o, i| try tree.by_off.put(gpa, o, @intCast(i));
    var def_offs = std.AutoHashMap(u64, usize).init(gpa);
    defer def_offs.deinit();
    try def_offs.put(7, 0x100);
    try def_offs.put(8, 0x200);
    const has3d = [_]bool{ true, false, true };
    try std.testing.expect(planBlockHybrid(&.{ .addr = 7 }, &def_offs, &tree, &has3d));
    try std.testing.expect(!planBlockHybrid(&.{ .addr = 8 }, &def_offs, &tree, &has3d));
    try std.testing.expect(planBlockHybrid(&.{ .addr = 0x300, .container = true, .parametric = true }, &def_offs, &tree, &has3d));
    try std.testing.expect(!planBlockHybrid(&.{ .addr = 0x100, .container = true }, &def_offs, &tree, &has3d));
}

test "planBlockKeepsName: a symbol or plug-in plan block without 3D keeps its name, a group never does" {
    const gpa = std.testing.allocator;
    var off = [_]usize{ 0x100, 0x200, 0x300, 0x400 };
    var td = [_]u8{ 16, 16, parametric_node, parametric_node };
    var parent = [_]u32{Tree.no_node} ** 4;
    var links = [_]u32{Tree.no_node} ** 4;
    var tree = Tree{ .off = &off, .td = &td, .parent = &parent, .first_child = &links, .next_sibling = &links };
    defer tree.by_off.deinit(gpa);
    for (off, 0..) |o, i| try tree.by_off.put(gpa, o, @intCast(i));
    var def_offs = std.AutoHashMap(u64, usize).init(gpa);
    defer def_offs.deinit();
    try def_offs.put(7, 0x100);
    try def_offs.put(8, 0x200);
    const has3d = [_]bool{ true, false, true, false };
    try std.testing.expect(!planBlockKeepsName(&.{ .addr = 7 }, &def_offs, &tree, &has3d));
    try std.testing.expect(planBlockKeepsName(&.{ .addr = 8 }, &def_offs, &tree, &has3d));
    try std.testing.expect(!planBlockKeepsName(&.{ .addr = 9 }, &def_offs, &tree, &has3d));
    try std.testing.expect(!planBlockKeepsName(&.{ .addr = 0x300, .container = true, .parametric = true }, &def_offs, &tree, &has3d));
    try std.testing.expect(planBlockKeepsName(&.{ .addr = 0x400, .container = true, .parametric = true }, &def_offs, &tree, &has3d));
    try std.testing.expect(!planBlockKeepsName(&.{ .addr = 0x200, .container = true }, &def_offs, &tree, &has3d));
}

test "writePolyface: with acis off each triangle is one 3DFACE that repeats its third corner and hides its shared edge" {
    const a = std.testing.allocator;
    var s = TestStream{};
    defer s.deinit();
    _ = try s.node(min_node_size, 0);
    var tree = try parseTree(a, s.buf.items);
    defer testFreeTree(&tree);
    var tw = TestWalk.init();
    defer tw.deinit();
    var ctx = tw.walk(s.buf.items, &tree, &.{}, &.{});
    ctx.acis = false;
    ctx.match = true;
    const pts = [_][3]f64{ .{ 0, 0, 0 }, .{ 1, 0, 0 }, .{ 0, 1, 0 }, .{ 1, 1, 2 } };
    const tris = [_][3]u32{ .{ 0, 1, 2 }, .{ 1, 3, 2 } };
    var out: std.Io.Writer.Allocating = .init(a);
    defer out.deinit();
    try std.testing.expectEqual(@as(usize, 2), try writePolyface(&out.writer, &ctx, &pts, &tris, 5, .{ .vw = 288, .aci = 31, .rgb = 0xE0CB9D }, 0x10));
    const text = out.written();
    try std.testing.expectEqual(@as(usize, 2), std.mem.count(u8, text, "\n3DFACE\n"));
    try std.testing.expectEqual(@as(usize, 0), std.mem.count(u8, text, "POLYLINE"));
    // Edge 1-2 is shared: corners 2-3 of the first triangle and 3-1 of the second.
    try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, text, "12\n0.000000\n22\n1.000000\n32\n0.000000\n13\n0.000000\n23\n1.000000\n33\n0.000000\n70\n2\n"));
    try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, text, "10\n1.000000\n20\n0.000000\n30\n0.000000\n11\n1.000000\n21\n1.000000\n31\n2.000000\n12\n0.000000\n22\n1.000000\n32\n0.000000\n13\n0.000000\n23\n1.000000\n33\n0.000000\n70\n8\n"));
}

test "emitLwPolyline: an open td21 with 2 vertices is a LINE, every other one an LWPOLYLINE with 70 bit 128" {
    const a = std.testing.allocator;
    var gen = HandleGen{};
    var nn: usize = 0;
    const two = [_]Pt{ .{ .x = 500, .y = 1200 }, .{ .x = 0, .y = 2000 } };
    const three = [_]Pt{ .{ .x = 4000, .y = 0 }, .{ .x = 500, .y = 400, .bulge = 0.5 }, .{ .x = 500, .y = 1200 } };
    const cases = [_]struct { pts: []const Pt, closed: bool, want: []const u8 }{
        .{ .pts = &two, .closed = false, .want = "100\nAcDbLine\n10\n500.000000\n20\n1200.000000\n30\n0.0\n11\n0.000000\n21\n2000.000000\n31\n0.0\n" },
        .{ .pts = &two, .closed = true, .want = "100\nAcDbPolyline\n90\n2\n70\n129\n43\n0.0\n10\n500.000000\n20\n1200.000000\n10\n0.000000\n20\n2000.000000\n" },
        .{ .pts = &three, .closed = false, .want = "100\nAcDbPolyline\n90\n3\n70\n128\n43\n0.0\n10\n4000.000000\n20\n0.000000\n10\n500.000000\n20\n400.000000\n42\n0.500000000\n10\n500.000000\n20\n1200.000000\n" },
    };
    for (cases) |c| {
        for ([_]bool{ true, false }) |match| {
            var out: std.Io.Writer.Allocating = .init(a);
            defer out.deinit();
            try emitLwPolyline(&out.writer, "L", 5, null, match, c.pts, c.closed, .{ .v = 0 }, &gen, &nn, 0x10);
            const style = if (match) "\n6\nContinuous\n62\n256\n440\n33554687\n370\n5\n" else "\n6\nByLayer\n370\n5\n62\n256\n";
            try std.testing.expect(std.mem.indexOf(u8, out.written(), style) != null);
            try std.testing.expect(std.mem.endsWith(u8, out.written(), c.want));
        }
    }
    try std.testing.expectEqual(@as(usize, 14), nn);
}

test "writePolyface: a mesh above 32767 faces splits into polyfaces with their own vertex lists" {
    const a = std.testing.allocator;
    var s = TestStream{};
    defer s.deinit();
    _ = try s.node(min_node_size, 0);
    var tree = try parseTree(a, s.buf.items);
    defer testFreeTree(&tree);
    var tw = TestWalk.init();
    defer tw.deinit();
    const ctx = tw.walk(s.buf.items, &tree, &.{}, &.{});
    const nu = 200;
    const nv = 100;
    var pts: [nu * nv][3]f64 = undefined;
    for (0..nu) |i| for (0..nv) |j| {
        pts[i * nv + j] = .{ @floatFromInt(i), @floatFromInt(j), 0 };
    };
    var tris: std.ArrayList([3]u32) = .empty;
    defer tris.deinit(a);
    for (0..nu - 1) |i| for (0..nv - 1) |j| {
        const p: u32 = @intCast(i * nv + j);
        try tris.append(a, .{ p, p + nv, p + nv + 1 });
        try tris.append(a, .{ p, p + nv + 1, p + 1 });
    };
    var out: std.Io.Writer.Allocating = .init(a);
    defer out.deinit();
    try std.testing.expectEqual(@as(usize, 2), try writePolyface(&out.writer, &ctx, &pts, tris.items, 25, null, 0x10));
    const text = out.written();
    try std.testing.expectEqual(@as(usize, 2), std.mem.count(u8, text, "\n70\n64\n71\n"));
    try std.testing.expectEqual(tris.items.len, std.mem.count(u8, text, "\n70\n128\n"));
    try std.testing.expectEqual(@as(usize, 2), std.mem.count(u8, text, "0\nSEQEND\n"));
    // The first polyface holds 32767 faces. Its last face indexes its own vertex list.
    try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, text, "\n72\n32767\n"));
    var lines = std.mem.splitScalar(u8, text, '\n');
    var nverts: usize = 0;
    var head = false;
    var faces: usize = 0;
    while (lines.next()) |code| {
        const value = lines.next() orelse break;
        if (std.mem.eql(u8, value, "AcDbPolyFaceMesh")) head = true;
        if (std.mem.eql(u8, value, "AcDbFaceRecord")) head = false;
        if (std.mem.eql(u8, code, "71") and head) {
            nverts = try std.fmt.parseInt(usize, value, 10);
            try std.testing.expect(nverts <= polyface_max);
        } else if (!head and (std.mem.eql(u8, code, "71") or std.mem.eql(u8, code, "72") or std.mem.eql(u8, code, "73"))) {
            const ix = try std.fmt.parseInt(usize, value, 10);
            try std.testing.expect(ix >= 1 and ix <= nverts);
            faces += 1;
        }
    }
    try std.testing.expectEqual(3 * tris.items.len, faces);
}

test "xtSabReason: an XT record error is face_records and a spline error names itself" {
    try std.testing.expectEqualStrings("face_records", xtSabReason(error.XtBad));
    try std.testing.expectEqualStrings("face_records", xtSabReason(error.XtTruncated));
    try std.testing.expectEqualStrings("closed_mismatch", xtSabReason(error.ClosedMismatch));
}

test "readXtSab: two disjoint cubes in two shells give one body each" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const got = try testTwoCubes(arena.allocator(), false);
    try std.testing.expect(got == .bodies);
    try std.testing.expectEqual(@as(usize, 2), got.bodies.len);
    for (got.bodies, [2]f64{ 0, 5 }) |b, dx| {
        try std.testing.expectEqual(@as(usize, 6), b.faces.len);
        try std.testing.expectEqual(@as(usize, 12), b.edges.len);
        try std.testing.expectEqual(@as(usize, 24), b.coedges.len);
        try std.testing.expectEqual(@as(usize, 8), b.points.len);
        for (b.coedges) |c| try std.testing.expect(c.partner != null);
        for (b.points) |p| try std.testing.expect(@abs(p[0] - dx) <= 1 + 1e-9);
    }
}

test "readXtSab: two shells with faces in one region decline as shell_region" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const got = try testTwoCubes(arena.allocator(), true);
    try std.testing.expectEqualStrings("shell_region", got.declined);
}

test "readXtSab: a box whose fins pair across two shells is one body of one lump per face" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var box = testSabBox(10);
    box.split = 3;
    const b = (try testXtSab(a, box)).body;
    try std.testing.expectEqual(@as(usize, 6), b.faces.len);
    try std.testing.expectEqualSlices(usize, &.{ 1, 2, 3, 4, 5 }, b.lumps);
    try std.testing.expectEqual(@as(usize, 24), b.edges.len);
    try std.testing.expectEqual(@as(usize, 24), b.points.len);
    for (b.coedges, 0..) |c, ci| {
        try std.testing.expect(c.partner == null);
        try std.testing.expectEqual(ci, b.edges[c.edge].coedge);
    }
    var sab: std.ArrayList(u8) = .empty;
    defer sab.deinit(std.testing.allocator);
    try writeSabBody(std.testing.allocator, &sab, b, .{ 0, 0, 0 });
    try std.testing.expectEqual(@as(usize, 6), std.mem.count(u8, sab.items, "\x04lump"));
}

test "readXtSab: a cube with a B_SURFACE top is six faces, 12 straight edges, partner coedges and a pcurve per top coedge" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const r = try testXtSab(a, testSabBox(10));
    if (r == .declined) std.debug.print("declined {s}\n", .{r.declined});
    const b = r.body;
    try std.testing.expectEqual(@as(usize, 6), b.faces.len);
    try std.testing.expectEqual(@as(usize, 12), b.edges.len);
    try std.testing.expectEqual(@as(usize, 24), b.coedges.len);
    try std.testing.expectEqual(@as(usize, 8), b.points.len);
    var spline: usize = 0;
    for (b.faces) |f| {
        // Each face normal points out of the cube, so no face is reversed.
        try std.testing.expect(!f.reversed);
        if (f.surface == .spline) spline += 1;
    }
    try std.testing.expectEqual(@as(usize, 1), spline);
    var pcurves: usize = 0;
    for (b.coedges, 0..) |c, ci| {
        const p = c.partner.?;
        try std.testing.expectEqual(ci, b.coedges[p].partner.?);
        try std.testing.expectEqual(c.edge, b.coedges[p].edge);
        try std.testing.expect(c.reversed != b.coedges[p].reversed);
        if (c.pcurve != null) {
            pcurves += 1;
            try std.testing.expect(b.faces[b.loops[c.loop].face].surface == .spline);
        }
    }
    try std.testing.expectEqual(@as(usize, 4), pcurves);
    // A coedge runs from its edge's start, or its end when reversed, to the other vertex.
    for (b.loops) |lp| for (lp.first..lp.end) |ci| {
        const c = b.coedges[ci];
        const nx = b.coedges[if (ci + 1 == lp.end) lp.first else ci + 1];
        const end = b.edges[c.edge].v[@intFromBool(!c.reversed)];
        const start = b.edges[nx.edge].v[@intFromBool(nx.reversed)];
        try std.testing.expectEqual(end, start);
    };
    var sab: std.ArrayList(u8) = .empty;
    defer sab.deinit(std.testing.allocator);
    try writeSabBody(std.testing.allocator, &sab, b, .{ 0, 0, 0 });
    try std.testing.expect(std.mem.startsWith(u8, sab.items, "ACIS BinaryFile"));
    try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, sab.items, "exact_spl_sur"));
    try std.testing.expectEqual(@as(usize, 4), std.mem.count(u8, sab.items, "exp_par_cur"));
    try std.testing.expectEqual(@as(usize, 0), std.mem.count(u8, sab.items, "exact_int_cur"));
    try std.testing.expectEqual(@as(usize, 12), std.mem.count(u8, sab.items, "straight"));
    try std.testing.expectEqual(@as(usize, 5), std.mem.count(u8, sab.items, "\x05plane"));
}

test "readXtSab: a pcurve fitted to a ring on a rational cylinder states its measured deviation, and the SAB writes it" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    var tc = try testCylinder(testRot(2, 0), .{ 3, -2, 5 }, .{ 0, 0, 0 }, 10, 20, 16);
    defer tc.deinit();
    const b = (try testXtSab(arena.allocator(), tc.body)).body;
    var sab: std.ArrayList(u8) = .empty;
    defer sab.deinit(std.testing.allocator);
    try writeSabBody(std.testing.allocator, &sab, b, .{ 0, 0, 0 });
    var fitted: usize = 0;
    for (b.coedges) |c| if (c.pcurve) |pc| if (pc == .spline) {
        const fitol = pc.spline.fitol;
        try std.testing.expect(fitol > sab_fitol and fitol < 1e-4);
        var tol: [9]u8 = undefined;
        tol[0] = 0x06;
        std.mem.writeInt(u64, tol[1..9], @bitCast(fitol), .little);
        try std.testing.expect(std.mem.indexOf(u8, sab.items, &tol) != null);
        fitted += 1;
    };
    try std.testing.expectEqual(@as(usize, 2), fitted);
}

test "fitGap: a cubic quarter circle states its largest distance from the cylinder, and a line on a plane states 1e-6" {
    const a = std.testing.allocator;
    const r: f64 = 10;
    const k = r * std.math.pi / 2;
    var h = Hermite{};
    defer {
        h.t.deinit(a);
        h.p.deinit(a);
        h.d.deinit(a);
    }
    try h.insert(a, 0, 0, .{ r, 0, 0 }, .{ 0, k, 0 });
    try h.insert(a, 1, 1, .{ 0, r, 0 }, .{ -k, 0, 0 });
    var dense: f64 = 0;
    for (0..2001) |j| {
        const q = h.at(0, @as(f64, @floatFromInt(j)) / 2000)[0];
        dense = @max(dense, @abs(@sqrt(q[0] * q[0] + q[1] * q[1]) - r));
    }
    try std.testing.expect(dense > 1e-3);
    const cyl = [_]FitSurface{.{ .cylinder = .{ .p = .{ 0, 0, 0 }, .axis = .{ 0, 0, 1 }, .r = r } }};
    try std.testing.expectApproxEqRel(dense, (try fitGap(h, &cyl)).?, 1e-3);
    const plane = [_]FitSurface{.{ .plane = .{ .p = .{ 0, 0, 0 }, .n = .{ 0, 0, 1 } } }};
    var line = Hermite{};
    defer {
        line.t.deinit(a);
        line.p.deinit(a);
        line.d.deinit(a);
    }
    try line.insert(a, 0, 0, .{ 0, 0, 0 }, .{ 1, 2, 0 });
    try line.insert(a, 1, 1, .{ 1, 2, 0 }, .{ 1, 2, 0 });
    try std.testing.expectEqual(sab_fitol, (try fitGap(line, &plane)).?);
}

test "readXtSab: a TORUS bend between a CYLINDER ring and a cross-section CIRCLE ring is one face closed around the tube with a seam, with or without a curve on the CYLINDER ring" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const r = 10.0;
    const b = 2.0;
    const z = [3]f64{ 0, 0, 1 };
    const xd = [3]f64{ 1, 0, 0 };
    const yd = [3]f64{ 0, 1, 0 };
    const ring = struct {
        pub fn pts(al: Allocator, c: [3]f64, n: [3]f64, x0: [3]f64, rr: f64) ![][3]f64 {
            const q = try al.alloc([3]f64, 17);
            for (q, 0..) |*w, i| {
                const t = 2 * std.math.pi * @as(f64, @floatFromInt(i % 16)) / 16;
                w.* = add3(c, add3(scale3(x0, rr * @cos(t)), scale3(cross3(n, x0), rr * @sin(t))));
            }
            return q;
        }
    }.pts;
    // The leg rises along z at x = r to z = 8. The bend about -y at (0, 0, 8) turns it to run along -x at z = 8 + r.
    const c0 = [3]f64{ r, 0, 0 };
    const c1 = [3]f64{ r, 0, 8 };
    const c2 = [3]f64{ 0, 0, 8 + r };
    const e = try a.dupe(TestBody.BodyEdge, &.{
        .{ .curve = .{ .circle = .{ .c = c0, .n = z, .x = xd, .r = b } }, .pts = try ring(a, c0, z, xd, b) },
        .{ .curve = .{ .circle = .{ .c = c1, .n = z, .x = xd, .r = b } }, .pts = try ring(a, c1, z, xd, b) },
        .{ .curve = .{ .circle = .{ .c = c2, .n = .{ -1, 0, 0 }, .x = z, .r = b } }, .pts = try ring(a, c2, .{ -1, 0, 0 }, z, b) },
    });
    const U = TestBody.Use;
    // The leg's x is y, so the shared ring starts at the profile parameter -pi / 2 of the bend.
    const f = try a.dupe(TestBody.Face, &.{
        .{ .s = .{ .plane = .{ .p = c0, .n = z, .x = xd } }, .sense = '-', .loops = try a.dupe([]const U, &.{try a.dupe(U, &.{.{ .e = 0, .fwd = false }})}) },
        .{ .s = .{ .cylinder = .{ .p = c0, .axis = z, .r = b, .x = yd } }, .loops = try a.dupe([]const U, &.{ try a.dupe(U, &.{.{ .e = 0, .fwd = true }}), try a.dupe(U, &.{.{ .e = 1, .fwd = false }}) }) },
        .{ .s = .{ .torus = .{ .p = .{ 0, 0, 8 }, .axis = .{ 0, -1, 0 }, .r = r, .b = b, .x = xd } }, .loops = try a.dupe([]const U, &.{ try a.dupe(U, &.{.{ .e = 1, .fwd = true }}), try a.dupe(U, &.{.{ .e = 2, .fwd = false }}) }) },
        .{ .s = .{ .plane = .{ .p = c2, .n = .{ -1, 0, 0 }, .x = z } }, .loops = try a.dupe([]const U, &.{try a.dupe(U, &.{.{ .e = 2, .fwd = true }})}) },
    });
    var want: ?SabBody = null;
    for ([_]bool{ false, true }) |tolerant| {
        if (tolerant) {
            e[1].curve = .tolerant;
            @constCast(f[1].loops[1])[0].sp = .{ .uv = &.{ .{ 0, 8e-4 }, .{ 2 * std.math.pi, 8e-4 } }, .knots = &.{ 0, 1 }, .mult = &.{ 2, 2 }, .t = .{ 0, 1 } };
        }
        const bd = (try testXtSab(a, .{ .v = &.{}, .e = e, .f = f })).body;
        try std.testing.expectEqual(@as(usize, 4), bd.faces.len);
        try std.testing.expectEqual(@as(usize, 5), bd.edges.len);
        try std.testing.expectEqual(@as(usize, 3), bd.points.len);
        const sf = bd.faces[2].surface.spline.sf;
        try std.testing.expectEqual([2]bool{ false, true }, sf.closed);
        const ku = sf.knots[0];
        const kv = sf.knots[1];
        try std.testing.expectApproxEqAbs(std.math.pi / 2.0, ku[ku.len - 1] - ku[0], 1e-9);
        try std.testing.expectApproxEqAbs(-std.math.pi / 2.0, kv[0], 1e-9);
        const full = (ku[ku.len - 1] - ku[0]) * (kv[kv.len - 1] - kv[0]);
        try std.testing.expectApproxEqRel(full, try testRingLoop(bd, 2), 1e-9);
        for (0..17) |i| for (0..17) |j| {
            const u = ku[0] + (ku[ku.len - 1] - ku[0]) * @as(f64, @floatFromInt(i)) / 16;
            const v = kv[0] + (kv[kv.len - 1] - kv[0]) * @as(f64, @floatFromInt(j)) / 16;
            const d = sub3(testSabSurfaceAt(sf, u, v), .{ 0, 0, 8 });
            const rho = @sqrt(d[0] * d[0] + d[2] * d[2]);
            try std.testing.expectApproxEqAbs(b, @sqrt((rho - r) * (rho - r) + d[1] * d[1]), 1e-9);
            try std.testing.expect(d[0] > -b - 1e-9 and d[2] > -b - 1e-9);
        };
        if (want) |w| {
            for (w.points, bd.points) |p, q| for (p, q) |u, v| try std.testing.expectApproxEqAbs(u, v, 1e-9);
            try std.testing.expectEqual(w.coedges.len, bd.coedges.len);
            for (w.coedges, bd.coedges) |p, q| try std.testing.expectEqual(p.reversed, q.reversed);
        }
        want = bd;
    }
}

test "readXtSab: a TORUS cap of one CIRCLE ring and a pole loop on the axis above or below it is one closed face with a seam to the pole" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    // A spindle torus, its tube wider than its centre circle, as on a lamp dome.
    const m = testRot(0, 0.7);
    const o = [3]f64{ 3, -2, 5 };
    const r = 1.0;
    const b = 5.0;
    const top = @sqrt(b * b - r * r);
    const z = testPlace(m, .{ 0, 0, 0 }, .{ 0, 0, 1 });
    const x = testPlace(m, .{ 0, 0, 0 }, .{ 1, 0, 0 });
    const c0 = testPlace(m, o, .{ 0, 0, 0 });
    const e = try a.dupe(TestBody.BodyEdge, &.{
        .{ .curve = .{ .circle = .{ .c = c0, .n = z, .x = x, .r = r + b } }, .pts = try testArc(a, m, o, r + b, 0, 0, 2 * std.math.pi, 16) },
    });
    const U = TestBody.Use;
    for ([_]f64{ 1, -1 }) |up| {
        const v = [1][3]f64{testPlace(m, o, .{ 0, 0, up * top })};
        const f = try a.dupe(TestBody.Face, &.{
            .{ .s = .{ .plane = .{ .p = c0, .n = z, .x = x } }, .sense = if (up > 0) '-' else '+', .loops = try a.dupe([]const U, &.{try a.dupe(U, &.{.{ .e = 0, .fwd = up < 0 }})}) },
            .{ .s = .{ .torus = .{ .p = c0, .axis = z, .r = r, .b = b, .x = x } }, .loops = try a.dupe([]const U, &.{try a.dupe(U, &.{.{ .e = 0, .fwd = up > 0 }})}), .poles = &.{0} },
        });
        const got = try testXtSab(a, .{ .v = &v, .e = e, .f = f });
        if (got == .declined) std.debug.print("declined {s}\n", .{got.declined});
        const bd = got.body;
        try std.testing.expectEqual(@as(usize, 2), bd.faces.len);
        try std.testing.expectEqual(@as(usize, 2), bd.edges.len);
        try std.testing.expectEqual(@as(usize, 2), bd.points.len);
        const sf = bd.faces[1].surface.spline.sf;
        try std.testing.expectEqual([2]bool{ true, false }, sf.closed);
        try std.testing.expectEqual([2]i32{ 0, if (up > 0) 2 else 1 }, bd.faces[1].surface.spline.singular);
        const ku = sf.knots[0];
        const kv = sf.knots[1];
        const full = (ku[ku.len - 1] - ku[0]) * (kv[kv.len - 1] - kv[0]);
        // The loop is the ring and the seam twice. It crosses the singular end of v with no coedge.
        const lp = bd.loops[bd.faces[1].loops[0]];
        try std.testing.expectEqual(@as(usize, 1), bd.faces[1].loops[1] - bd.faces[1].loops[0]);
        try std.testing.expectEqual(@as(usize, 3), lp.end - lp.first);
        var area: f64 = 0;
        for (lp.first..lp.end) |ci| {
            const cd = bd.coedges[ci];
            const nx = bd.coedges[if (ci + 1 == lp.end) lp.first else ci + 1];
            try std.testing.expectEqual(ci, bd.coedges[cd.partner.?].partner.?);
            try std.testing.expectEqual(bd.edges[cd.edge].v[@intFromBool(!cd.reversed)], bd.edges[nx.edge].v[@intFromBool(nx.reversed)]);
            const s0 = pcurveEnd(cd, false).?;
            const e0 = pcurveEnd(cd, true).?;
            const s1 = pcurveEnd(nx, false).?;
            if (@abs(e0[0] - s1[0]) > 1e-6) try std.testing.expectApproxEqAbs(if (up > 0) kv[kv.len - 1] else kv[0], e0[1], 1e-9);
            try std.testing.expectApproxEqAbs(e0[1], s1[1], 1e-6);
            area += (s0[0] * e0[1] - e0[0] * s0[1] + e0[0] * s1[1] - s1[0] * e0[1]) / 2;
        }
        try std.testing.expectApproxEqRel(full, area, 1e-9);
        for (0..17) |i| for (0..17) |j| {
            const u = ku[0] + (ku[ku.len - 1] - ku[0]) * @as(f64, @floatFromInt(i)) / 16;
            const w = kv[0] + (kv[kv.len - 1] - kv[0]) * @as(f64, @floatFromInt(j)) / 16;
            const d = sub3(testSabSurfaceAt(sf, u, w), c0);
            const h = dot3(d, z);
            const rho = len3(sub3(d, scale3(z, h)));
            try std.testing.expectApproxEqAbs(b, @sqrt((rho - r) * (rho - r) + h * h), 1e-9);
            try std.testing.expect(up * h > -1e-9 and up * h < b + 1e-9);
        };
    }
}

test "readXtSab: a SPHERE face of one loop of arcs about the axis is a cap with a seam from a vertex to the pole" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    // rosetta solid.csg.intersect: the reference sphere face has one loop of 6 coedges, two of
    // them on a seam from a loop vertex to the pole.
    const m = testRot(0, 0.7);
    const o = [3]f64{ 3, -2, 5 };
    const r = 10.0;
    const z = testPlace(m, .{ 0, 0, 0 }, .{ 0, 0, 1 });
    const tilt = 0.3;
    const n = [3]f64{ 0, -@sin(tilt), @cos(tilt) };
    const nx = [3]f64{ 1, 0, 0 };
    const ny = cross3(n, nx);
    const U = TestBody.Use;
    for ([_]f64{ 1, -1 }) |up| {
        const h0 = -up * 3;
        const rho = @sqrt(r * r - h0 * h0);
        const at = struct {
            pub fn f(mm: [9]f64, oo: [3]f64, c: [3]f64, xx: [3]f64, yy: [3]f64, rr: f64, ang: f64) [3]f64 {
                return testPlace(mm, oo, add3(c, add3(scale3(xx, rr * @cos(ang)), scale3(yy, rr * @sin(ang)))));
            }
        }.f;
        const cl = scale3(n, h0);
        var halves: [2][][3]f64 = undefined;
        for (&halves, 0..) |*q, hi| {
            q.* = try a.alloc([3]f64, 17);
            for (q.*, 0..) |*pt, i| pt.* = at(m, o, cl, nx, ny, rho, std.math.pi * (@as(f64, @floatFromInt(hi)) + @as(f64, @floatFromInt(i)) / 16));
        }
        halves[1][16] = halves[0][0];
        const v = [2][3]f64{ halves[0][0], halves[1][0] };
        const circle = TestBody.Curve{ .circle = .{ .c = testPlace(m, o, cl), .n = testPlace(m, .{ 0, 0, 0 }, n), .x = testPlace(m, .{ 0, 0, 0 }, nx), .r = rho } };
        const e = try a.dupe(TestBody.BodyEdge, &.{
            .{ .curve = circle, .a = 0, .b = 1, .pts = halves[0] },
            .{ .curve = circle, .a = 1, .b = 0, .pts = halves[1] },
        });
        const fwd = try a.dupe(U, &.{ .{ .e = 0, .fwd = true }, .{ .e = 1, .fwd = true } });
        const back = try a.dupe(U, &.{ .{ .e = 1, .fwd = false }, .{ .e = 0, .fwd = false } });
        const f = try a.dupe(TestBody.Face, &.{
            .{ .s = .{ .plane = .{ .p = testPlace(m, o, cl), .n = testPlace(m, .{ 0, 0, 0 }, n), .x = testPlace(m, .{ 0, 0, 0 }, nx) } }, .sense = if (up > 0) '-' else '+', .loops = try a.dupe([]const U, &.{if (up > 0) back else fwd}) },
            .{ .s = .{ .sphere = .{ .p = testPlace(m, o, .{ 0, 0, 0 }), .axis = z, .r = r, .x = testPlace(m, .{ 0, 0, 0 }, .{ 1, 0, 0 }) } }, .loops = try a.dupe([]const U, &.{if (up > 0) fwd else back}) },
        });
        const got = try testXtSab(a, .{ .v = &v, .e = e, .f = f });
        if (got == .declined) std.debug.print("declined {s}\n", .{got.declined});
        const bd = got.body;
        try std.testing.expectEqual(@as(usize, 2), bd.faces.len);
        try std.testing.expectEqual(@as(usize, 3), bd.edges.len);
        try std.testing.expectEqual(@as(usize, 3), bd.points.len);
        try std.testing.expect(dist3(bd.points[2], testPlace(m, o, .{ 0, 0, up * r })) < 1e-9);
        const sf = bd.faces[1].surface.spline.sf;
        try std.testing.expectEqual([2]bool{ true, false }, sf.closed);
        const lp = bd.loops[bd.faces[1].loops[0]];
        try std.testing.expectEqual(@as(usize, 1), bd.faces[1].loops[1] - bd.faces[1].loops[0]);
        try std.testing.expectEqual(@as(usize, 4), lp.end - lp.first);
        for (lp.first..lp.end) |ci| {
            const cd = bd.coedges[ci];
            const nc = bd.coedges[if (ci + 1 == lp.end) lp.first else ci + 1];
            try std.testing.expectEqual(ci, bd.coedges[cd.partner.?].partner.?);
            try std.testing.expectEqual(bd.edges[cd.edge].v[@intFromBool(!cd.reversed)], bd.edges[nc.edge].v[@intFromBool(nc.reversed)]);
        }
        // The loop reaches farthest from the pole at a quarter turn from the vertices.
        const far = up * h0 * @cos(tilt) - rho * @sin(tilt);
        var reach = std.math.inf(f64);
        const ku = sf.knots[0];
        const kv = sf.knots[1];
        for (0..17) |i| for (0..17) |j| {
            const u = ku[0] + (ku[ku.len - 1] - ku[0]) * @as(f64, @floatFromInt(i)) / 16;
            const w = kv[0] + (kv[kv.len - 1] - kv[0]) * @as(f64, @floatFromInt(j)) / 16;
            const d = sub3(testSabSurfaceAt(sf, u, w), testPlace(m, o, .{ 0, 0, 0 }));
            try std.testing.expectApproxEqAbs(r, len3(d), 1e-9);
            try std.testing.expect(up * dot3(d, z) > far - 1e-9);
            reach = @min(reach, up * dot3(d, z));
        };
        try std.testing.expectApproxEqAbs(far, reach, 1e-9);
    }
}

test "readXtSab: an edge with no curve whose first SP_CURVE lies off the other face takes the SP_CURVE of the other fin" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const U = TestBody.Use;
    // Two bilinear B_SURFACE squares of side 10 meet at x = 0, z = 0. The z = 0 face's SP_CURVE
    // bows 0.2 mm into it, and the x = 0 face's SP_CURVE is the line on both.
    const v = [6][3]f64{ .{ 0, 0, 0 }, .{ 0, 10, 0 }, .{ 10, 0, 0 }, .{ 10, 10, 0 }, .{ 0, 0, 10 }, .{ 0, 10, 10 } };
    var es: [7]TestBody.BodyEdge = undefined;
    es[0] = .{ .curve = .tolerant, .a = 0, .b = 1, .pts = &.{ v[0], v[1] } };
    for ([6][2]usize{ .{ 1, 3 }, .{ 3, 2 }, .{ 2, 0 }, .{ 1, 5 }, .{ 5, 4 }, .{ 4, 0 } }, es[1..]) |ab, *e| {
        e.* = .{ .curve = .line, .a = ab[0], .b = ab[1], .pts = try a.dupe([3]f64, &.{ v[ab[0]], v[ab[1]] }) };
    }
    const bow = TestBody.Sp{ .uv = &.{ .{ 0, 0 }, .{ 0.04, 0.5 }, .{ 0, 1 } }, .knots = &.{ 0, 1 }, .mult = &.{ 3, 3 }, .t = .{ 0, 1 } };
    const line = TestBody.Sp{ .uv = &.{ .{ 0, 0 }, .{ 0, 1 } }, .knots = &.{ 0, 1 }, .mult = &.{ 2, 2 }, .t = .{ 0, 1 } };
    const la = [_]U{ .{ .e = 0, .fwd = true, .sp = bow }, .{ .e = 1, .fwd = true }, .{ .e = 2, .fwd = true }, .{ .e = 3, .fwd = true } };
    const lb = [_]U{ .{ .e = 0, .fwd = false, .sp = line }, .{ .e = 6, .fwd = false }, .{ .e = 5, .fwd = false }, .{ .e = 4, .fwd = false } };
    const square = struct {
        pub fn net(p: [3]f64, du: [3]f64, dv: [3]f64) [4][3]f64 {
            return .{ p, add3(p, dv), add3(p, du), add3(add3(p, du), dv) };
        }
    };
    const na = square.net(v[0], .{ 10, 0, 0 }, .{ 0, 10, 0 });
    const nb = square.net(v[0], .{ 0, 0, 10 }, .{ 0, 10, 0 });
    const fs = [_]TestBody.Face{
        .{ .s = .{ .bnet = .{ .n = .{ 2, 2 }, .pts = &na, .knots = .{ &.{ 0, 1 }, &.{ 0, 1 } }, .mult = .{ &.{ 2, 2 }, &.{ 2, 2 } } } }, .loops = &.{&la} },
        .{ .s = .{ .bnet = .{ .n = .{ 2, 2 }, .pts = &nb, .knots = .{ &.{ 0, 1 }, &.{ 0, 1 } }, .mult = .{ &.{ 2, 2 }, &.{ 2, 2 } } } }, .loops = &.{&lb} },
    };
    const got = try testXtSab(a, .{ .v = &v, .e = &es, .f = &fs, .region = 'V' });
    if (got == .declined) std.debug.print("declined {s}\n", .{got.declined});
    const b = got.body;
    try std.testing.expectEqual(@as(usize, 7), b.edges.len);
    var spline: ?SabBody.Bedge = null;
    for (b.edges) |e| if (e.curve == .spline) {
        spline = e;
    };
    for (spline.?.curve.spline.points) |q| try std.testing.expectApproxEqAbs(@as(f64, 0), q[0], 1e-6);
}

test "readXtSab: an SP_CURVE reads the knots up to its knot count" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const U = TestBody.Use;
    // The other-fin SP_CURVE body, with 2 entries past the knot count in each knot array.
    const v = [6][3]f64{ .{ 0, 0, 0 }, .{ 0, 10, 0 }, .{ 10, 0, 0 }, .{ 10, 10, 0 }, .{ 0, 0, 10 }, .{ 0, 10, 10 } };
    var es: [7]TestBody.BodyEdge = undefined;
    es[0] = .{ .curve = .tolerant, .a = 0, .b = 1, .pts = &.{ v[0], v[1] } };
    for ([6][2]usize{ .{ 1, 3 }, .{ 3, 2 }, .{ 2, 0 }, .{ 1, 5 }, .{ 5, 4 }, .{ 4, 0 } }, es[1..]) |ab, *e| {
        e.* = .{ .curve = .line, .a = ab[0], .b = ab[1], .pts = try a.dupe([3]f64, &.{ v[ab[0]], v[ab[1]] }) };
    }
    const bow = TestBody.Sp{ .uv = &.{ .{ 0, 0 }, .{ 0.04, 0.5 }, .{ 0, 1 } }, .knots = &.{ 0, 1 }, .mult = &.{ 3, 3 }, .t = .{ 0, 1 }, .pad = 2 };
    const line = TestBody.Sp{ .uv = &.{ .{ 0, 0 }, .{ 0, 1 } }, .knots = &.{ 0, 1 }, .mult = &.{ 2, 2 }, .t = .{ 0, 1 }, .pad = 2 };
    const la = [_]U{ .{ .e = 0, .fwd = true, .sp = bow }, .{ .e = 1, .fwd = true }, .{ .e = 2, .fwd = true }, .{ .e = 3, .fwd = true } };
    const lb = [_]U{ .{ .e = 0, .fwd = false, .sp = line }, .{ .e = 6, .fwd = false }, .{ .e = 5, .fwd = false }, .{ .e = 4, .fwd = false } };
    const square = struct {
        pub fn net(p: [3]f64, du: [3]f64, dv: [3]f64) [4][3]f64 {
            return .{ p, add3(p, dv), add3(p, du), add3(add3(p, du), dv) };
        }
    };
    const na = square.net(v[0], .{ 10, 0, 0 }, .{ 0, 10, 0 });
    const nb = square.net(v[0], .{ 0, 0, 10 }, .{ 0, 10, 0 });
    const fs = [_]TestBody.Face{
        .{ .s = .{ .bnet = .{ .n = .{ 2, 2 }, .pts = &na, .knots = .{ &.{ 0, 1 }, &.{ 0, 1 } }, .mult = .{ &.{ 2, 2 }, &.{ 2, 2 } } } }, .loops = &.{&la} },
        .{ .s = .{ .bnet = .{ .n = .{ 2, 2 }, .pts = &nb, .knots = .{ &.{ 0, 1 }, &.{ 0, 1 } }, .mult = .{ &.{ 2, 2 }, &.{ 2, 2 } } } }, .loops = &.{&lb} },
    };
    const got = try testXtSab(a, .{ .v = &v, .e = &es, .f = &fs, .region = 'V' });
    if (got == .declined) std.debug.print("declined {s}\n", .{got.declined});
    const b = got.body;
    try std.testing.expectEqual(@as(usize, 7), b.edges.len);
    var spline: ?SabBody.Bedge = null;
    for (b.edges) |e| if (e.curve == .spline) {
        spline = e;
    };
    for (spline.?.curve.spline.points) |q| try std.testing.expectApproxEqAbs(@as(f64, 0), q[0], 1e-6);
}

test "readXtSab: a cylinder on one B_SURFACE closed in v gets a seam edge and one loop of both rims and the seam twice" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const U = TestBody.Use;
    const r = 10;
    const h = 20;
    const z = [3]f64{ 0, 0, 1 };
    const x = [3]f64{ 1, 0, 0 };
    const v = [4][3]f64{ .{ r, 0, 0 }, .{ -r, 0, 0 }, .{ r, 0, h }, .{ -r, 0, h } };
    // Each rim is two half circles, counter-clockwise seen from +z, split at the seam.
    var es: [4]TestBody.BodyEdge = undefined;
    for (&es, 0..) |*e, i| {
        const zz: f64 = if (i < 2) 0 else h;
        const pts = try a.alloc([3]f64, 9);
        for (pts, 0..) |*q, j| {
            const t = std.math.pi * (@as(f64, @floatFromInt(i % 2)) + @as(f64, @floatFromInt(j)) / 8);
            q.* = .{ r * @cos(t), r * @sin(t), zz };
        }
        pts[0] = v[i / 2 * 2 + i % 2];
        pts[8] = v[i / 2 * 2 + 1 - i % 2];
        e.* = .{ .curve = .{ .circle = .{ .c = .{ 0, 0, zz }, .n = z, .x = x, .r = r } }, .a = i / 2 * 2 + i % 2, .b = i / 2 * 2 + 1 - i % 2, .pts = pts };
    }
    // The net runs clockwise seen from +z, from the seam back to it, so its normal points out.
    const sq = [9][2]f64{ .{ 1, 0 }, .{ 1, -1 }, .{ 0, -1 }, .{ -1, -1 }, .{ -1, 0 }, .{ -1, 1 }, .{ 0, 1 }, .{ 1, 1 }, .{ 1, 0 } };
    var net: [18][3]f64 = undefined;
    var ws: [18]f64 = undefined;
    for (0..2) |iu| for (sq, 0..) |q, iv| {
        net[iu * 9 + iv] = .{ r * q[0], r * q[1], @as(f64, @floatFromInt(iu)) * h };
        ws[iu * 9 + iv] = if (iv % 2 == 1) std.math.sqrt1_2 else 1;
    };
    const bottom = [_]U{ .{ .e = 0, .fwd = true }, .{ .e = 1, .fwd = true } };
    const top = [_]U{ .{ .e = 3, .fwd = false }, .{ .e = 2, .fwd = false } };
    const fs = [_]TestBody.Face{
        .{ .s = .{ .bnet = .{ .n = .{ 2, 9 }, .pts = &net, .w = &ws, .knots = .{ &.{ 0, 1 }, &.{ 0, 1, 2, 3, 4 } }, .mult = .{ &.{ 2, 2 }, &.{ 3, 2, 2, 2, 3 } }, .closed = .{ false, true } } }, .loops = &.{ &bottom, &top } },
        .{ .s = .{ .plane = .{ .p = .{ 0, 0, 0 }, .n = .{ 0, 0, -1 }, .x = x } }, .loops = &.{&[_]U{ .{ .e = 1, .fwd = false }, .{ .e = 0, .fwd = false } }} },
        .{ .s = .{ .plane = .{ .p = .{ 0, 0, h }, .n = z, .x = x } }, .loops = &.{&[_]U{ .{ .e = 2, .fwd = true }, .{ .e = 3, .fwd = true } }} },
    };
    const got = try testXtSab(a, .{ .v = &v, .e = &es, .f = &fs });
    if (got == .declined) std.debug.print("declined {s}\n", .{got.declined});
    const b = got.body;
    try std.testing.expectEqual(@as(usize, 3), b.faces.len);
    try std.testing.expectEqual(@as(usize, 5), b.edges.len);
    try std.testing.expectEqual(@as(usize, 3), b.loops.len);
    try std.testing.expectEqual(@as(usize, 10), b.coedges.len);
    try std.testing.expectEqual([2]bool{ false, true }, b.faces[0].surface.spline.sf.closed);
    // The seam is the net's v = 0 column, from the bottom seam vertex up to the top one.
    const seam = b.edges[4];
    for ([2][3]f64{ .{ r, 0, 0 }, .{ r, 0, h } }, seam.v) |want, vi| for (want, b.points[vi]) |p, q| {
        try std.testing.expectApproxEqAbs(p, q, 1e-9);
    };
    try std.testing.expectEqual(@as(usize, 1), b.faces[0].loops[1] - b.faces[0].loops[0]);
    const side = b.loops[b.faces[0].loops[0]];
    try std.testing.expectEqual(@as(usize, 6), side.end - side.first);
    var uses: [2]usize = .{ 0, 0 };
    for (b.coedges, 0..) |cd, ci| {
        const p = cd.partner.?;
        try std.testing.expectEqual(ci, b.coedges[p].partner.?);
        try std.testing.expectEqual(cd.edge, b.coedges[p].edge);
        try std.testing.expect(cd.reversed != b.coedges[p].reversed);
        if (cd.edge == 4) uses[@intFromBool(cd.reversed)] += 1;
    }
    try std.testing.expectEqual([2]usize{ 1, 1 }, uses);
    try std.testing.expect(b.coedges[seam.coedge].edge == 4 and !b.coedges[seam.coedge].reversed);
    // The rims lie exactly on the rational net, so their fitted pcurves state 1e-6.
    for (b.coedges) |cd| if (cd.pcurve) |pc| if (pc == .spline) try std.testing.expectEqual(sab_fitol, pc.spline.fitol);
    // Around every loop each coedge ends where the next starts. Around the side loop the
    // pcurves join too, and they run once counter-clockwise around [0, 1] x [0, 4].
    var area: f64 = 0;
    for (b.loops) |lp| for (lp.first..lp.end) |ci| {
        const cd = b.coedges[ci];
        const nx = b.coedges[if (ci + 1 == lp.end) lp.first else ci + 1];
        try std.testing.expectEqual(b.edges[cd.edge].v[@intFromBool(!cd.reversed)], b.edges[nx.edge].v[@intFromBool(nx.reversed)]);
        if (lp.face != 0) continue;
        const s0 = pcurveEnd(cd, false).?;
        const e0 = pcurveEnd(cd, true).?;
        const s1 = pcurveEnd(nx, false).?;
        try std.testing.expectApproxEqAbs(e0[0], s1[0], 1e-9);
        try std.testing.expectApproxEqAbs(e0[1], s1[1], 1e-9);
        area += (s0[0] * e0[1] - e0[0] * s0[1]) / 2;
    };
    try std.testing.expectApproxEqAbs(@as(f64, 4), area, 1e-9);
    var sab: std.ArrayList(u8) = .empty;
    defer sab.deinit(std.testing.allocator);
    try writeSabBody(std.testing.allocator, &sab, b, .{ 0, 0, 0 });
    try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, sab.items, "exact_spl_sur"));
    try std.testing.expectEqual(@as(usize, 6), std.mem.count(u8, sab.items, "exp_par_cur"));
}

test "readXtSab: a half cylinder writes its cylinder as a rational spline face with exact arcs and pcurves on it" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const r = 10.0;
    const h = 20.0;
    var tc = try testHalfCylinder(testRot(2, 0), .{ 0, 0, 0 }, .{ 0, 0, 0 }, r, h, 8);
    defer tc.deinit();
    const got = try testXtSab(a, tc.body);
    if (got == .declined) std.debug.print("declined {s}\n", .{got.declined});
    const b = got.body;
    try std.testing.expectEqual(@as(usize, 4), b.faces.len);
    try std.testing.expectEqual(@as(usize, 6), b.edges.len);
    var cyl: ?usize = null;
    for (b.faces, 0..) |f, fi| if (f.surface == .spline) {
        try std.testing.expectEqual(@as(?usize, null), cyl);
        cyl = fi;
    };
    const sf = b.faces[cyl.?].surface.spline.sf;
    try std.testing.expect(sf.weights != null);
    // The surface lies on the cylinder over its whole domain.
    const ku = sf.knots[0];
    const kv = sf.knots[1];
    for (0..17) |i| for (0..17) |j| {
        const u = ku[0] + (ku[ku.len - 1] - ku[0]) * @as(f64, @floatFromInt(i)) / 16;
        const v = kv[0] + (kv[kv.len - 1] - kv[0]) * @as(f64, @floatFromInt(j)) / 16;
        const p = testSabSurfaceAt(sf, u, v);
        try std.testing.expectApproxEqAbs(r, @sqrt(p[0] * p[0] + p[1] * p[1]), 1e-9);
        try std.testing.expect(p[0] > -1e-9 and p[2] > -1e-9 and p[2] < h + 1e-9);
    };
    var arcs: usize = 0;
    for (b.edges) |e| switch (e.curve) {
        .line => {},
        .spline => |c| {
            arcs += 1;
            try std.testing.expectEqual(cyl.?, c.face);
            for (0..17) |i| {
                const t = e.t[0] + (e.t[1] - e.t[0]) * @as(f64, @floatFromInt(i)) / 16;
                const p = testSplineAt(3, c.degree, c.knots, c.points, c.weights, t);
                try std.testing.expectApproxEqAbs(r, @sqrt(p[0] * p[0] + p[1] * p[1]), 1e-9);
            }
        },
    };
    try std.testing.expectEqual(@as(usize, 2), arcs);
    // Each coedge on the cylinder has a pcurve, and S(pcurve(t)) stays on its edge.
    var pcurves: usize = 0;
    for (b.coedges) |c| {
        if (b.loops[c.loop].face != cyl.?) {
            try std.testing.expect(c.pcurve == null);
            continue;
        }
        pcurves += 1;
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
            const d = sub3(testSabSurfaceAt(sf, uv[0], uv[1]), want);
            try std.testing.expect(@sqrt(dot3(d, d)) < sab_fit_tol);
        }
    }
    try std.testing.expectEqual(@as(usize, 4), pcurves);
    var sab: std.ArrayList(u8) = .empty;
    defer sab.deinit(std.testing.allocator);
    try writeSabBody(std.testing.allocator, &sab, b, .{ 0, 0, 0 });
    try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, sab.items, "exact_spl_sur"));
    try std.testing.expectEqual(@as(usize, 2), std.mem.count(u8, sab.items, "exact_int_cur"));
    try std.testing.expectEqual(@as(usize, 4), std.mem.count(u8, sab.items, "exp_par_cur"));
    try std.testing.expectEqual(@as(usize, 4), std.mem.count(u8, sab.items, "straight"));
    try std.testing.expectEqual(@as(usize, 3), std.mem.count(u8, sab.items, "\x05plane"));
}

test "fitHermite: a helix fits within the tolerance between the checked points, and a jump declines" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const Helix = struct {
        pub fn at(_: @This(), s: f64) ![2][3]f64 {
            return .{ .{ 10 * @cos(s / 10), 10 * @sin(s / 10), s / 4 }, .{ -@sin(s / 10), @cos(s / 10), 0.25 } };
        }
    };
    const h = (try fitHermite(a, Helix{}, 100, sab_fit_tol)).fit;
    try std.testing.expect(h.t.items.len > 5);
    for (0..h.t.items.len - 1) |i| for (0..33) |j| {
        const s = @as(f64, @floatFromInt(j)) / 32;
        const t = h.t.items[i] + (h.t.items[i + 1] - h.t.items[i]) * s;
        try std.testing.expect(dist3(h.at(i, s)[0], (try Helix.at(.{}, t))[0]) < sab_fit_tol);
    };
    const Jump = struct {
        pub fn at(_: @This(), s: f64) ![2][3]f64 {
            return .{ .{ s, if (s < 1.0 / 3.0) 0 else 1, 0 }, .{ 1, 0, 0 } };
        }
    };
    try std.testing.expectEqualStrings("fit_nodes", (try fitHermite(a, Jump{}, 1, sab_fit_tol)).declined);
}

test "xtEdgeGapTol: a null EDGE tolerance keeps 0.01 mm, and the 0.05 mm tolerance of solid.shell.surface raises it" {
    const scale = bsa.Place.xt(.{ 0, 0, 0 }).scale;
    try std.testing.expectEqual(bsurf_mesh_tol, xtEdgeGapTol(-3.14158e13, scale, 1));
    try std.testing.expectEqual(bsurf_mesh_tol, xtEdgeGapTol(1e-7, scale, 1));
    try std.testing.expectApproxEqAbs(0.05, xtEdgeGapTol(5e-6, scale, 1), 1e-12);
    try std.testing.expectApproxEqAbs(0.5, xtEdgeGapTol(5e-6, 10 * scale, 10), 1e-12);
}

test "XtOffset: the shell of solid.shell.surface meets the corner of its reference STEP face, and the fit stays within tolerance" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const net = [9][3]f64{ .{ -0.5, 23.5, 1.25 }, .{ 12, 24.75, 6 }, .{ 27.25, 22, 0.5 }, .{ 1.5, 11, 4.5 }, .{ 13.75, 12.25, 9.5 }, .{ 24.5, 10.5, 2.75 }, .{ 0, 0, 0 }, .{ 12.5, -1.5, 3.25 }, .{ 26, 0.75, 1 } };
    var verts: [36]f64 = undefined;
    for (net, 0..) |q, i| verts[4 * i ..][0..4].* = .{ q[0] * 1e-4, q[1] * 1e-4, q[2] * 1e-4, if (i == 4) 0.625 else 1 };
    const bs = try bsa.Surface.init(a, .{ .u_degree = 2, .v_degree = 2, .n_u = 3, .n_v = 3, .vertex_dim = 4, .rational = true, .vertices = &verts, .u_mult = &.{ 3, 3 }, .v_mult = &.{ 3, 3 }, .u_knots = &.{ 0, 1 }, .v_knots = &.{ 0, 1 }, .weights = .cartesian });
    // The STEP net has the opposite orientation of the XT base, so its distance has the
    // opposite sign of field 10.
    const o = XtOffset{ .bs = bs, .d = -0.75e-4 };
    try std.testing.expect(dist3(scale3(try o.at(1, 0), 1e4), .{ 0.205856468088079, 0.248844142306472, -0.676904503889624 }) < 1e-3);
    const fs = try bsa.Surface.init(a, (try o.fit(a)).?);
    for (0..11) |i| for (0..11) |j| {
        const u = @as(f64, @floatFromInt(i)) / 10 + 0.013;
        const v = @as(f64, @floatFromInt(j)) / 10 + 0.007;
        if (u > 1 or v > 1) continue;
        try std.testing.expect(dist3(try fs.eval(u, v), try o.at(u, v)) * 1e4 < @as(f64, sab_fit_tol) / 4);
    };
}

test "FitSurface: the foot on a spline closed in u, started on its seam, crosses it to the point's side with `cross`" {
    const a = std.testing.allocator;
    // A NURBS cylinder of radius 1 about z, z 0..2: a whole circle in u, so u = 0 and u = 1 are
    // the seam at angle 0.
    const w = @sqrt(0.5);
    const xy = [9][3]f64{ .{ 1, 0, 1 }, .{ 1, 1, w }, .{ 0, 1, 1 }, .{ -1, 1, w }, .{ -1, 0, 1 }, .{ -1, -1, w }, .{ 0, -1, 1 }, .{ 1, -1, w }, .{ 1, 0, 1 } };
    var net: [72]f64 = undefined;
    for (xy, 0..) |c, i| for (0..2) |j| {
        const z: f64 = @floatFromInt(2 * j);
        net[(i * 2 + j) * 4 ..][0..4].* = .{ c[2] * c[0], c[2] * c[1], c[2] * z, c[2] };
    };
    const bs = try bsa.Surface.init(a, .{ .u_degree = 2, .v_degree = 1, .n_u = 9, .n_v = 2, .vertex_dim = 4, .rational = true, .u_closed = true, .vertices = &net, .u_mult = &.{ 3, 2, 2, 2, 3 }, .v_mult = &.{ 2, 2 }, .u_knots = &.{ 0, 0.25, 0.5, 0.75, 1 }, .v_knots = &.{ 0, 1 } });
    defer bs.deinit(a);
    try std.testing.expect(bs.closed_u);
    const fs = FitSurface{ .spline = .{ .bs = bs, .place = .{} } };
    // Points just below the seam (angle < 0), on and off the surface, with feet started at u = 0.
    for ([_]f64{ -0.3, -0.01, -1e-4 }) |t| for ([_]f64{ 1, 1.5 }) |rad| {
        const p = [3]f64{ rad * @cos(t), rad * @sin(t), 0.7 };
        const f = (try fs.foot(p, .{ 0, 0.35 }, .cross)).?;
        try std.testing.expect(dist3(f.q, .{ @cos(t), @sin(t), 0.7 }) < 1e-9);
        try std.testing.expect(f.uv[0] > 0.75);
        // `clamp` keeps the side of the start, as a curve in (u, v) needs.
        try std.testing.expect((try fs.foot(p, .{ 0, 0.35 }, .clamp)).?.uv[0] == 0);
    };
}

test "FitSurface: the foot on a CONE, SPHERE or TORUS lies on the surface along its outward normal from the point" {
    const ax = unit3(.{ 0.2, -0.3, 1 });
    const xa = unit3(cross3(.{ 0, 1, 0 }, ax));
    const base = XtRevolve{ .kind = .cone, .p = .{ 1, 2, 3 }, .axis = ax, .x = xa, .y = cross3(ax, xa), .r = 10 };
    var cone = base;
    cone.slope = -0.5;
    var sphere = base;
    sphere.kind = .sphere;
    var torus = base;
    torus.kind = .torus;
    torus.b = 4;
    for ([_]XtRevolve{ cone, sphere, torus }) |rv| for (0..20) |i| {
        const t: f64 = @floatFromInt(i);
        const p = add3(rv.p, .{ 13 * @cos(t), 11 * @sin(1.3 * t), 5 * @cos(0.7 * t) });
        const f = (try (FitSurface{ .revolve = rv }).foot(p, null, .clamp)).?;
        const d = sub3(f.q, rv.p);
        const z = dot3(d, ax);
        try std.testing.expectApproxEqAbs(0, rv.off(len3(sub3(d, scale3(ax, z))), z), 1e-9);
        try std.testing.expectApproxEqAbs(1, len3(f.n), 1e-12);
        try std.testing.expect(len3(cross3(sub3(p, f.q), f.n)) < 1e-9);
        // A point a little out along the normal lies farther from the axis or centre.
        const o = sub3(add3(f.q, scale3(f.n, 0.01)), rv.p);
        const oz = dot3(o, ax);
        const orho = len3(sub3(o, scale3(ax, oz)));
        switch (rv.kind) {
            .cone => try std.testing.expect(orho - 10 + 0.5 * oz > 0),
            .sphere => try std.testing.expect(len3(o) > 10),
            .torus => try std.testing.expect(@sqrt((orho - 10) * (orho - 10) + oz * oz) > 4),
        }
    };
}

test "XtSurf: a CONE, SPHERE or TORUS point at (u, v) lies on the profile at angle u about the axis, with profile parameter v" {
    const ax = unit3(.{ 0, 1, 1 });
    const xa = [3]f64{ 1, 0, 0 };
    const p = [3]f64{ 3, -2, 5 };
    for ([_]XtRevolve{
        .{ .kind = .cone, .p = p, .axis = ax, .x = xa, .y = cross3(ax, xa), .r = 10, .slope = 0.5 },
        .{ .kind = .sphere, .p = p, .axis = ax, .x = xa, .y = cross3(ax, xa), .r = 10 },
        .{ .kind = .torus, .p = p, .axis = ax, .x = xa, .y = cross3(ax, xa), .r = 10, .b = 3 },
    }) |rv| for ([_][2]f64{ .{ 0.3, 0.2 }, .{ 2.5, -1.1 }, .{ -2, 1.4 } }) |uv| {
        const d = sub3(try (XtSurf{ .revolve = rv }).at(uv[0], uv[1]), p);
        const z = dot3(d, ax);
        const rho = len3(sub3(d, scale3(ax, z)));
        try std.testing.expectApproxEqAbs(uv[0], std.math.atan2(dot3(d, rv.y), dot3(d, xa)), 1e-12);
        try std.testing.expectApproxEqAbs(@as(f64, 0), rv.off(rho, z), 1e-12);
        try std.testing.expectApproxEqAbs(uv[1], rv.param(rho, z), 1e-12);
    };
}

test "XtRevolve.patch: a whole turn from an angle where a0 + 2π - a0 rounds below 2π is closed" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a0: f64 = 2.1829905511425176;
    try std.testing.expect((a0 + 2 * std.math.pi) - a0 < 2 * std.math.pi);
    const rv = XtRevolve{ .kind = .cone, .p = .{ 0, 0, 0 }, .axis = .{ 0, 0, 1 }, .x = .{ 1, 0, 0 }, .y = .{ 0, 1, 0 }, .r = 10, .slope = 0.5 };
    const sf = try rv.patch(arena.allocator(), a0, a0 + 2 * std.math.pi, 0, 4);
    try std.testing.expect(sf.closed_u);
}

test "fitIntersection: a tilted plane across a cylinder fits an arc of the ellipse on both surfaces" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const n = unit3(.{ 0.3, 0, 1 });
    const plane = FitSurface{ .plane = .{ .p = .{ 0, 0, 5 }, .n = n } };
    const cyl = FitSurface{ .cylinder = .{ .p = .{ 0, 0, 0 }, .axis = .{ 0, 0, 1 }, .r = 10 } };
    var chart: [9][3]f64 = undefined;
    for (&chart, 0..) |*c, i| {
        const th = std.math.pi / 2.0 * @as(f64, @floatFromInt(i)) / 8;
        c.* = .{ 10 * @cos(th), 10 * @sin(th), 5 - 3 * @cos(th) };
    }
    const h = (try fitIntersection(a, plane, cyl, &chart, chart[0], chart[8], 1e-3, sab_fit_tol, 0, null)).fit;
    try std.testing.expectEqual(chart[0], h.p.items[0]);
    try std.testing.expectEqual(chart[8], h.p.items[h.p.items.len - 1]);
    for (0..h.t.items.len - 1) |i| for (0..33) |j| {
        const q = h.at(i, @as(f64, @floatFromInt(j)) / 32)[0];
        try std.testing.expect(@abs(dot3(sub3(q, .{ 0, 0, 5 }), n)) < sab_fit_tol);
        try std.testing.expect(@abs(@sqrt(q[0] * q[0] + q[1] * q[1]) - 10) < sab_fit_tol);
    };
}

test "xtRevolveFace: an edge end off the cone by less than its end gap passes, the end's offset fading along the edge" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    // The cone of radius 10 + z about z, between two of its lines at angles 0 and 90 degrees.
    const rv = XtRevolve{ .kind = .cone, .p = .{ 0, 0, 0 }, .axis = .{ 0, 0, 1 }, .x = .{ 1, 0, 0 }, .y = .{ 0, 1, 0 }, .r = 10, .slope = 1 };
    const pk = bsa.Place{ .scale = 1, .offset = .{ 0, 0, 0 } };
    // The second line ends 3e-3 off the cone, as plugin.combined.01's vertices do.
    const ends = [2][2][3]f64{ .{ .{ 10, 0, 0 }, .{ 13, 0, 3 } }, .{ .{ 0, 13 + 3e-3, 3 }, .{ 0, 10, 0 } } };
    var edges: [2]SabBody.Bedge = undefined;
    var evals: [2]EdgeEval = undefined;
    for (&edges, &evals, ends) |*e, *ev, q| {
        const d = unit3(sub3(q[1], q[0]));
        e.* = .{ .v = .{ 0, 1 }, .t = .{ 0, dist3(q[0], q[1]) }, .coedge = 0, .curve = .{ .line = .{ .p = q[0], .d = d } } };
        ev.* = .{ .line = .{ .p = q[0], .d = d } };
    }
    const coedges = [_]SabBody.Coedge{ .{ .partner = null, .edge = 0, .reversed = false, .loop = 0 }, .{ .partner = null, .edge = 1, .reversed = false, .loop = 0 } };
    const loops = [_]SabBody.Loop{.{ .face = 0, .first = 0, .end = 2 }};
    const got = try xtRevolveFace(a, rv, pk, sab_fit_tol, &loops, &coedges, &edges, &evals, &.{ 0, 0 }, null, null, null);
    try std.testing.expectEqualStrings("cone_edges", got.declined);
    try std.testing.expect(try xtRevolveFace(a, rv, pk, sab_fit_tol, &loops, &coedges, &edges, &evals, &.{ 0.01, 0.01 }, null, null, null) == .surface);
    // An end gap below the offset keeps the decline.
    try std.testing.expectEqualStrings("cone_edges", (try xtRevolveFace(a, rv, pk, sab_fit_tol, &loops, &coedges, &edges, &evals, &.{ 1e-3, 1e-3 }, null, null, null)).declined);
}

test "fitIntersection: a vertex off the curve where a plane meets a cone ends its fit within end_gap" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    // A hex nut's flat y = 5 across its chamfer cone, radius 10 + z about z: a hyperbola.
    const plane = FitSurface{ .plane = .{ .p = .{ 0, 5, 0 }, .n = .{ 0, 1, 0 } } };
    const cone = FitSurface{ .revolve = .{ .kind = .cone, .p = .{ 0, 0, 0 }, .axis = .{ 0, 0, 1 }, .x = .{ 1, 0, 0 }, .y = .{ 0, 1, 0 }, .r = 10, .slope = 1 } };
    var chart: [9][3]f64 = undefined;
    for (&chart, 0..) |*c, i| {
        const z = 3 * @as(f64, @floatFromInt(i)) / 8;
        c.* = .{ @sqrt((10 + z) * (10 + z) - 25), 5, z };
    }
    // The end vertex lies 3e-3 off the plane and off the cone, as plugin.combined.01's do.
    const out = unit3(.{ chart[8][0], chart[8][1], -(10 + chart[8][2]) });
    const pb = add3(chart[8], add3(.{ 0, 3e-3, 0 }, scale3(out, 3e-3)));
    // No node reaches the vertex, within no end gap or one smaller than its offset.
    for ([_]f64{ 0, 2e-3 }) |g|
        try std.testing.expectEqualStrings("fit_nodes", (try fitIntersection(a, plane, cone, &chart, chart[0], pb, 0.02, sab_fit_tol, g, null)).declined);
    var end_off: f64 = 0;
    const h = switch (try fitIntersection(a, plane, cone, &chart, chart[0], pb, 0.02, sab_fit_tol, 0.01, &end_off)) {
        .fit => |f| f,
        .declined => return error.TestUnexpectedResult,
    };
    // readXtShell widens the edge's pcurve gap only for an end this far off: 3e-3 off the
    // plane, a little more off the cone.
    try std.testing.expect(end_off >= 3e-3 - 1e-12 and end_off < 5e-3);
    try std.testing.expectEqual(chart[0], h.p.items[0]);
    try std.testing.expectEqual(pb, h.p.items[h.p.items.len - 1]);
    // The curve leaves the surfaces by about the vertex's offset: the fitol it is written with.
    const g = (try fitGap(h, &.{ plane, cone })).?;
    try std.testing.expect(g > 3e-3 and g < 0.01);
}

test "fitIntersection: two equal cylinders at right angles fit their curve from the vertex where they touch" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const c1 = FitSurface{ .cylinder = .{ .p = .{ 0, 0, 0 }, .axis = .{ 0, 0, 1 }, .r = 10 } };
    const c2 = FitSurface{ .cylinder = .{ .p = .{ 0, 0, 0 }, .axis = .{ 1, 0, 0 }, .r = 10 } };
    var chart: [9][3]f64 = undefined;
    for (&chart, 0..) |*c, i| {
        const th = std.math.pi / 2.0 * @as(f64, @floatFromInt(i)) / 8;
        c.* = .{ 10 * @sin(th), 10 * @cos(th), 10 * @sin(th) };
    }
    for ([_][2]usize{ .{ 0, 8 }, .{ 8, 0 } }) |ends| {
        const h = (try fitIntersection(a, c1, c2, &chart, chart[ends[0]], chart[ends[1]], 1e-3, sab_fit_tol, 0, null)).fit;
        try std.testing.expectEqual(chart[ends[0]], h.p.items[0]);
        try std.testing.expectEqual(chart[ends[1]], h.p.items[h.p.items.len - 1]);
        for (0..h.t.items.len - 1) |i| for (0..33) |j| {
            const q = h.at(i, @as(f64, @floatFromInt(j)) / 32)[0];
            try std.testing.expect(@abs(@sqrt(q[0] * q[0] + q[1] * q[1]) - 10) < sab_fit_tol);
            try std.testing.expect(@abs(@sqrt(q[1] * q[1] + q[2] * q[2]) - 10) < sab_fit_tol);
        };
    }
}

test "fitIntersection: a plane that touches a cylinder along a line fits that line" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const plane = FitSurface{ .plane = .{ .p = .{ 10, 0, 0 }, .n = .{ 1, 0, 0 } } };
    const cyl = FitSurface{ .cylinder = .{ .p = .{ 0, 0, 0 }, .axis = .{ 0, 0, 1 }, .r = 10 } };
    var chart: [5][3]f64 = undefined;
    for (&chart, 0..) |*c, i| c.* = .{ 10, 0, 2 * @as(f64, @floatFromInt(i)) };
    const h = (try fitIntersection(a, plane, cyl, &chart, chart[0], chart[4], 1e-3, sab_fit_tol, 0, null)).fit;
    try std.testing.expectEqual(chart[4], h.p.items[h.p.items.len - 1]);
    for (0..h.t.items.len - 1) |i| for (0..33) |j| {
        const q = h.at(i, @as(f64, @floatFromInt(j)) / 32)[0];
        try std.testing.expect(@abs(q[0] - 10) < sab_fit_tol and @abs(q[1]) < sab_fit_tol);
    };
}

test "xtRotateSeam: a closed curve started at a knot keeps its points" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    // A unit circle of four rational quadratic quarters, homogeneous.
    const w = @sqrt(0.5);
    const f = bsa.CurveFields{
        .degree = 2,
        .n_vertices = 9,
        .vertex_dim = 4,
        .rational = true,
        .closed = true,
        .vertices = &.{ 1, 0, 0, 1, w, w, 0, w, 0, 1, 0, 1, -w, w, 0, w, -1, 0, 0, 1, -w, -w, 0, w, 0, -1, 0, 1, w, -w, 0, w, 1, 0, 0, 1 },
        .knot_mult = &.{ 3, 2, 2, 2, 3 },
        .knots = &.{ 0, 1, 2, 3, 4 },
    };
    const c = try bsa.Curve.init(a, f);
    const r = try bsa.Curve.init(a, try xtRotateSeam(a, f, 2));
    try std.testing.expectEqual([2]f64{ 2, 6 }, r.domain());
    for (0..33) |i| {
        const t = 2 + @as(f64, @floatFromInt(i)) / 8;
        const p = try r.eval(t);
        const q = try c.eval(@mod(t, 4));
        try std.testing.expect(dist3(p, q) < 1e-12);
    }
}

test "XtRevolve.offPoles: an edge over a sphere pole turns the axis away from it; other edges and kinds keep it" {
    const rv = XtRevolve{ .kind = .sphere, .p = .{ 0, 0, 0 }, .axis = .{ 0, 0, 1 }, .x = .{ 1, 0, 0 }, .y = .{ 0, 1, 0 }, .r = 1 };
    const pk = bsa.Place{};
    const loops = [_]SabBody.Loop{.{ .face = 0, .first = 0, .end = 1 }};
    const coedges = [_]SabBody.Coedge{.{ .partner = null, .edge = 0, .reversed = false, .loop = 0 }};
    // The edge runs along x at the height of the north pole and passes through it at t = 0.5.
    const over = [_]SabBody.Bedge{.{ .v = .{ 0, 1 }, .t = .{ 0, 1 }, .coedge = 0, .curve = .{ .line = .{ .p = .{ -0.5, 0, 1 }, .d = .{ 1, 0, 0 } } } }};
    const over_ev = [_]EdgeEval{.{ .line = .{ .p = .{ -0.5, 0, 1 }, .d = .{ 1, 0, 0 } } }};
    const t = try rv.offPoles(pk, &loops, &coedges, &over, &over_ev);
    // Turned to y: its poles (0, ±1, 0) lie 1.414 from the edge, those of x 1.118.
    try std.testing.expectEqual([3]f64{ 0, 1, 0 }, t.axis);
    try std.testing.expectEqual([3]f64{ 0, 0, 1 }, t.x);
    try std.testing.expectEqual([3]f64{ 1, 0, 0 }, t.y);
    try std.testing.expectEqual(rv.r, t.r);
    // An edge 0.5 below the pole keeps the axis.
    const clear_ev = [_]EdgeEval{.{ .line = .{ .p = .{ -0.5, 0, 0.5 }, .d = .{ 1, 0, 0 } } }};
    try std.testing.expectEqual(rv.axis, (try rv.offPoles(pk, &loops, &coedges, &over, &clear_ev)).axis);
    // Edges over a pole of each of the three axes: no turn clears them, so the axis stays.
    const loop3 = [_]SabBody.Loop{.{ .face = 0, .first = 0, .end = 3 }};
    const co3 = [_]SabBody.Coedge{
        .{ .partner = null, .edge = 0, .reversed = false, .loop = 0 },
        .{ .partner = null, .edge = 1, .reversed = false, .loop = 0 },
        .{ .partner = null, .edge = 2, .reversed = false, .loop = 0 },
    };
    const ps = [3][3]f64{ .{ -0.5, 0, 1 }, .{ 1, -0.5, 0 }, .{ -0.5, 1, 0 } };
    const ds = [3][3]f64{ .{ 1, 0, 0 }, .{ 0, 1, 0 }, .{ 1, 0, 0 } };
    var e3: [3]SabBody.Bedge = undefined;
    var ev3: [3]EdgeEval = undefined;
    for (ps, ds, &e3, &ev3, 0..) |p, d, *e, *ev, i| {
        e.* = .{ .v = .{ 0, 1 }, .t = .{ 0, 1 }, .coedge = @intCast(i), .curve = .{ .line = .{ .p = p, .d = d } } };
        ev.* = .{ .line = .{ .p = p, .d = d } };
    }
    const kept = try rv.offPoles(pk, &loop3, &co3, &e3, &ev3);
    try std.testing.expectEqual(rv.axis, kept.axis);
    try std.testing.expectEqual(rv.x, kept.x);
    // A cone keeps its axis whatever its edges do.
    var cone = rv;
    cone.kind = .cone;
    try std.testing.expectEqual(rv.axis, (try cone.offPoles(pk, &loops, &coedges, &over, &over_ev)).axis);
}

test "holeHalf: a square with a square hole, cut at x 5, gives each side's ring from the top crossing round to it" {
    const a = std.testing.allocator;
    const outer = [_]Pt{ .{ .x = 0, .y = 0 }, .{ .x = 10, .y = 0 }, .{ .x = 10, .y = 10 }, .{ .x = 0, .y = 10 }, .{ .x = 0, .y = 0 } };
    const hole = [_]Pt{ .{ .x = 3, .y = 3 }, .{ .x = 7, .y = 3 }, .{ .x = 7, .y = 7 }, .{ .x = 3, .y = 7 }, .{ .x = 3, .y = 3 } };
    const want = [2][9][2]f64{
        .{ .{ 5, 10 }, .{ 10, 10 }, .{ 10, 0 }, .{ 5, 0 }, .{ 5, 3 }, .{ 7, 3 }, .{ 7, 7 }, .{ 5, 7 }, .{ 5, 10 } },
        .{ .{ 5, 10 }, .{ 0, 10 }, .{ 0, 0 }, .{ 5, 0 }, .{ 5, 3 }, .{ 3, 3 }, .{ 3, 7 }, .{ 5, 7 }, .{ 5, 10 } },
    };
    for ([2]bool{ true, false }, want) |right, wp| {
        const r = (try holeHalf(a, &outer, &hole, 5, right)).?;
        defer a.free(r);
        try std.testing.expectEqual(wp.len, r.len);
        for (r, wp) |p, q| {
            try std.testing.expectEqual(q[0], p.x);
            try std.testing.expectEqual(q[1], p.y);
        }
    }
    // A line that misses the hole gives no ring.
    try std.testing.expect((try holeHalf(a, &outer, &hole, 8, true)) == null);
    // A hole that reaches below the outline: the line crosses each ring twice, but the hole's
    // lower crossing is outside the outline's, so neither side gives a ring.
    const low = [_]Pt{ .{ .x = 3, .y = -2 }, .{ .x = 7, .y = -2 }, .{ .x = 7, .y = 7 }, .{ .x = 3, .y = 7 }, .{ .x = 3, .y = -2 } };
    for ([2]bool{ true, false }) |right| try std.testing.expect((try holeHalf(a, &outer, &low, 5, right)) == null);
}
