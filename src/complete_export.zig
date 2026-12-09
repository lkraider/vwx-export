// SPDX-License-Identifier: Apache-2.0
//! The complete export: the default and match routes. It reaches main.zig's names through the aliases below.

const std = @import("std");
const main = @import("main.zig");
const Allocator = main.Allocator;
const ArrayList = main.ArrayList;
const AttribStats = main.AttribStats;
const BSurfBudget = main.BSurfBudget;
const BlockDef = main.BlockDef;
const ColourTable = main.ColourTable;
const CsgDecline = main.CsgDecline;
const CsgShell = main.CsgShell;
const CsgWire = main.CsgWire;
const Decoded = main.Decoded;
const DefWalk = main.DefWalk;
const DimEnds = main.DimEnds;
const DxfLayer = main.DxfLayer;
const DxfOut = main.DxfOut;
const Edge = main.Edge;
const ExtRec = main.ExtRec;
const Faces = main.Faces;
const Formats = main.Formats;
const FullPlacement = main.FullPlacement;
const H_BR_MODEL = main.H_BR_MODEL;
const H_BR_PAPER = main.H_BR_PAPER;
const HandleGen = main.HandleGen;
const Images = main.Images;
const Io = main.Io;
const LayerRule = main.LayerRule;
const M3dDef = main.M3dDef;
const NameTable = main.NameTable;
const Out = main.Out;
const Pen = main.Pen;
const Placement = main.Placement;
const PointOptions = main.PointOptions;
const Prism = main.Prism;
const PrismDecline = main.PrismDecline;
const Pt = main.Pt;
const SabBody = main.SabBody;
const SabLoop = main.SabLoop;
const SabSurface = main.SabSurface;
const SnappyStats = main.SnappyStats;
const SolidRecord = main.SolidRecord;
const Sub = main.Sub;
const TestCensus = main.TestCensus;
const TestDrain = main.TestDrain;
const TestKid = main.TestKid;
const TestM3d = main.TestM3d;
const TestRecords = main.TestRecords;
const TestStream = main.TestStream;
const TestWalk = main.TestWalk;
const TestWire = main.TestWire;
const Timings = main.Timings;
const Tree = main.Tree;
const Unit = main.Unit;
const Vec3 = main.Vec3;
const WireDecline = main.WireDecline;
const XtSabBodies = main.XtSabBodies;
const Z = main.Z;
const addrOf = main.addrOf;
const angularDimension = main.angularDimension;
const arcGeom = main.arcGeom;
const attribAnchor = main.attribAnchor;
const attribOcsPoint = main.attribOcsPoint;
const attrib_height_mm = main.attrib_height_mm;
const attributeRecords = main.attributeRecords;
const DimText = main.DimText;
const bboxGrow = main.bboxGrow;
const bboxGrowBox = main.bboxGrowBox;
const bezierSpline = main.bezierSpline;
const blockAttdefs = main.blockAttdefs;
const blockName = main.blockName;
const boundary_rep_node = main.boundary_rep_node;
const boxCenter = main.boxCenter;
const boxCorners = main.boxCorners;
const bsurfBudgetDiag = main.bsurfBudgetDiag;
const bsurfLimit = main.bsurfLimit;
const bsurf_document_points = main.bsurf_document_points;
const bsurf_mesh_tol = main.bsurf_mesh_tol;
const bsurf_owner_points = main.bsurf_owner_points;
const calloutLeader = main.calloutLeader;
const cc = main.cc;
const census3d = main.census3d;
const censusOuter = main.censusOuter;
const censusPlace = main.censusPlace;
const chainBreak = main.chainBreak;
const childrenOf = main.childrenOf;
const class_def_node = main.class_def_node;
const class_visibility = main.class_visibility;
const complete3d = main.complete3d;
const coord = main.coord;
const covered = main.covered;
const cropCircle = main.cropCircle;
const cropBox = main.cropBox;
const cropPixel = main.cropPixel;
const cropPoint = main.cropPoint;
const crop_points = main.crop_points;
const csgCurved = main.csgCurved;
const csgResult = main.csgResult;
const csgXtStop = main.csgXtStop;
const csgXt = main.csgXt;
const csgXtAt = main.csgXtAt;
const csg_tree_node = main.csg_tree_node;
const cubicSpline = main.cubicSpline;
const openCubicSpline = main.openCubicSpline;
const curved_facets_detail = main.curved_facets_detail;
const decodeBody = main.decodeBody;
const decomposeFull = main.decomposeFull;
const dimensionEnds = main.dimensionEnds;
const dimensionKind = main.dimensionKind;
const dimensionLine = main.dimensionLine;
const dimensionMarker = main.dimensionMarker;
const dimensionText = main.dimensionText;
const drawnDefinitionGroup = main.drawnDefinitionGroup;
const edgeLess = main.edgeLess;
const emit3dSolidPen = main.emit3dSolidPen;
const emitBlockCurve = main.emitBlockCurve;
const emitBlockHatch = main.emitBlockHatch;
const blockGradient = main.blockGradient;
const emitBlockMask = main.emitBlockMask;
const emitBlockRoundedRect = main.emitBlockRoundedRect;
const emitHatch = main.emitHatch;
const emitImage = main.emitImage;
const emitLwPolyline = main.emitLwPolyline;
const emitMask = main.emitMask;
const emitModelFills = main.emitModelFills;
const emitNode = main.emitNode;
const emitPolyline = main.emitPolyline;
const emitRoundedRect = main.emitRoundedRect;
const emitSolid = main.emitSolid;
const emitSpline = main.emitSpline;
const emitWhiteHoles = main.emitWhiteHoles;
const emitWipeout = main.emitWipeout;
const emitNodeWipeout = main.emitNodeWipeout;
const setLineType = main.setLineType;
const ltOr = main.ltOr;
const endMarkers = main.endMarkers;
const ensureContainerBlock = main.ensureContainerBlock;
const ensurePluginBlock = main.ensurePluginBlock;
const eprint = main.eprint;
const export_report = main.export_report;
const extAdd = main.extAdd;
const extrudeSab = main.extrudeSab;
const extrude_node = main.extrude_node;
const fillOutline = main.fillOutline;
const fillResource = main.fillResource;
const findColourTable = main.findColourTable;
const findFontTable = main.findFontTable;
const findLayerName = main.findLayerName;
const freeCsg = main.freeCsg;
const graphicOwners = main.graphicOwners;
const groupOwnsRecords = main.groupOwnsRecords;
const groupPlanName = main.groupPlanName;
const grow3 = main.grow3;
const growPolyline = main.growPolyline;
const growRec = main.growRec;
const growZ = main.growZ;
const hatchColour = main.hatchColour;
const hatchOutline = main.hatchOutline;
const foregroundBox = main.foregroundBox;
const foregroundArc = main.foregroundArc;
const blackForeground = main.blackForeground;
const headerExtents = main.headerExtents;
const hideClasses = main.hideClasses;
const imageFillFrame = main.imageFillFrame;
const insertCycle = main.insertCycle;
const instancePlacement = main.instancePlacement;
const isGraphic = main.isGraphic;
const isPlaneTable = main.isPlaneTable;
const isPrGroup = main.isPrGroup;
const isWallGroupProduct = main.isWallGroupProduct;
const lattice_node = main.lattice_node;
const layerNested = main.layerNested;
const layerHidden = main.layerHidden;
const pascalLayerUnknownVisibility = main.pascalLayerUnknownVisibility;
const layer_hidden_at = main.layer_hidden_at;
const layer_link_node = main.layer_link_node;
const layer_name_bytes = main.layer_name_bytes;
const len3 = main.len3;
const linetype_gen = main.linetype_gen;
const linkedLayer = main.linkedLayer;
const listedLayers = main.listedLayers;
const maskOutline = main.maskOutline;
const mask_fill = main.mask_fill;
const matchPenAt = main.matchPenAt;
const matchSolidPen = main.matchSolidPen;
const max_lineweight_mils = main.max_lineweight_mils;
const max_verts = main.max_verts;
const mesh = main.mesh;
const sab_mesh = main.sab_mesh;
const mesh_document_entries = main.mesh_document_entries;
const mesh_polyface_tol = main.mesh_polyface_tol;
const acis_off_face_tol = main.acis_off_face_tol;
const min_node_size = main.min_node_size;
const model_world = main.model_world;
const nameLayer = main.nameLayer;
const nearestAci = main.nearestAci;
const nodeFill = main.nodeFill;
const nodeLineweight = main.nodeLineweight;
const nodePen = main.nodePen;
const nurbs_flat_tol = main.nurbs_flat_tol;
const nurbs_nodes = main.nurbs_nodes;
const onLine = main.onLine;
const onWorkingPlane = main.onWorkingPlane;
const polylineSpanSpline = main.polylineSpanSpline;
const parametric_node = main.parametric_node;
const parseNameTable = main.parseNameTable;
const parseRecordFormats = main.parseRecordFormats;
const parseTree = main.parseTree;
const penAt = main.penAt;
const penIndex = main.penIndex;
const placementOf = main.placementOf;
const planBlockHybrid = main.planBlockHybrid;
const planBlockKeepsName = main.planBlockKeepsName;
const planBlockName = main.planBlockName;
const planeFrameAt = main.planeFrameAt;
const tiltedFrameAt = main.tiltedFrameAt;
const polyfaceRounding = main.polyfaceRounding;
const polyface_max = main.polyface_max;
const polygonQuad = main.polygonQuad;
const polylineArcs = main.polylineArcs;
const polylineClosed = main.polylineClosed;
const prismFaces = main.prismFaces;
const prismFromLattice = main.prismFromLattice;
const sweepLatticeCells = main.sweepLatticeCells;
const radialEnds = main.radialEnds;
const readBSurfaces = main.readBSurfaces;
const readCsg = main.readCsg;
const readCsgWire = main.readCsgWire;
const readDouble = main.readDouble;
const readMultiPrism = main.readMultiPrism;
const readPrism = main.readPrism;
const readWireSections = main.readWireSections;
const readXtSab = main.readXtSab;
const roofBoxRepeat = main.roofBoxRepeat;
const run = main.run;
const sabBand = main.sabBand;
const sabLoop = main.sabLoop;
const sabMove = main.sabMove;
const sabSeamBody = main.sabSeamBody;
const sabTrimmedPatch = main.sabTrimmedPatch;
const sameCoord = main.sameCoord;
const scale3 = main.scale3;
const solidGroup = main.solidGroup;
const splineHatch = main.splineHatch;
const sub3 = main.sub3;
const sweepFrame = main.sweepFrame;
const symbolDefAddr = main.symbolDefAddr;
const symbolPlacement = main.symbolPlacement;
const testCompleteLine = main.testCompleteLine;
const testCoords = main.testCoords;
const testCurvedStream = main.testCurvedStream;
const testCylinder = main.testCylinder;
const testEmitDefs = main.testEmitDefs;
const testExportDefs = main.testExportDefs;
const testFilledPolygon = main.testFilledPolygon;
const testFreeTree = main.testFreeTree;
const testGroup = main.testGroup;
const testInstanceDefs = main.testInstanceDefs;
const testMul = main.testMul;
const testPatternPlugin = main.testPatternPlugin;
const testPatternPluginStyled = main.testPatternPluginStyled;
const testPlanDef = main.testPlanDef;
const testPlanarGroupStream = main.testPlanarGroupStream;
const testRepeatedNode = main.testRepeatedNode;
const testRot = main.testRot;
const testWireDef = main.testWireDef;
const testWireNode = main.testWireNode;
const test_plate = main.test_plate;
const test_slot = main.test_slot;
const test_wire = main.test_wire;
const text_ascent_default = main.text_ascent_default;
const text_node = main.text_node;
const threeDName = main.threeDName;
const tiltedInPlan = main.tiltedInPlan;
const treeDeinit = main.treeDeinit;
const turnedFields = main.turnedFields;
const typeNameBlock = main.typeNameBlock;
const underWall = main.underWall;
const unstroked = main.unstroked;
const unstrokedLine = main.unstrokedLine;
const weightless = main.weightless;
const white_pattern_fill = main.white_pattern_fill;
const unsup_nodes = main.unsup_nodes;
const utf8Prefix = main.utf8Prefix;
const vertexByte = main.vertexByte;
const verticesInHeaderBox = main.verticesInHeaderBox;
const viewBlockName = main.viewBlockName;
const vt_corner = main.vt_corner;
const vt_radius = main.vt_radius;
const vt_bezier = main.vt_bezier;
const vt_cubic = main.vt_cubic;
const wallHasGroupProducts = main.wallHasGroupProducts;
const wallInlineRepeat = main.wallInlineRepeat;
const wallLineWrapper = main.wallLineWrapper;
const wallMask = main.wallMask;
const wallOutline = main.wallOutline;
const wallPatternHatch = main.wallPatternHatch;
const wallComponent = main.wallComponent;
const WallPiece = main.WallPiece;
const wallPatternSolid = main.wallPatternSolid;
const wallWeightless = main.wallWeightless;
const worldOccurrences = main.worldOccurrences;
const worldPlacements = main.worldPlacements;
const writeAcdsData = main.writeAcdsData;
const writeAngularMarkers = main.writeAngularMarkers;
const writeAngularArc = main.writeAngularArc;
const arcBbox = main.arcBbox;
const writeAttribs = main.writeAttribs;
const writeBlockEnd = main.writeBlockEnd;
const writeBlockHeader = main.writeBlockHeader;
const writeBlocksStart = main.writeBlocksStart;
const writeChunked = main.writeChunked;
const writeClasses = main.writeClasses;
const writeDefpoints = main.writeDefpoints;
const writeDimension = main.writeDimension;
const writeDimensionMarkers = main.writeDimensionMarkers;
const writeEndMarkers = main.writeEndMarkers;
const writeHeader = main.writeHeader;
const writeInsertFull = main.writeInsertFull;
const writeInsertPlaced = main.writeInsertPlaced;
const writeMarkerBody = main.writeMarkerBody;
const classPen = main.classPen;
const layer_name_chars = main.layer_name_chars;
const filled_arrow_length = main.filled_arrow_length;
const arrowScale = main.arrowScale;
const writeObjects = main.writeObjects;
const writeOriginInsert = main.writeOriginInsert;
const writePaperViewport = main.writePaperViewport;
const writePen = main.writePen;
const writePluginInsert = main.writePluginInsert;
const writePolyface = main.writePolyface;
const writePolyline = main.writePolyline;
const writeReportOut = main.writeReportOut;
const writeSab = main.writeSab;
const writeSabBody = main.writeSabBody;
const writeSabSurface = main.writeSabSurface;
const writeSeqend = main.writeSeqend;
const writeStyle = main.writeStyle;
const writeSymbolInsert = main.writeSymbolInsert;
const writeTables = main.writeTables;
const xtSabReason = main.xtSabReason;
const zeroLine = main.zeroLine;

/// A container on the walk stack of `Complete.walk`.
const CompleteFrame = struct {
    node: u32,
    /// The scope draws 2D and 3D. Its 2D leaves, 2D-only instances and 2D-only plug-ins are its
    /// plan representation, and the walk counts them in `alternate_2d`.
    hybrid: bool,
    /// Every container between the node and its design layer is a group (td11). See the
    /// drawn-text rule in `exportDxf`.
    groups: bool,
    /// The node is a wall (td68).
    wall: bool,
    /// The node is a wall whose polygon and line products are groups. See `wallHasGroupProducts`.
    wall_products: bool,
    /// The node is a component group of a symbol definition, or inside one.
    alternate: bool,
    /// The node is a component group of a plug-in, or inside one. See `Complete.componentBody`.
    component: bool = false,
    /// The node is a group of a plug-in for which `pluginDataGroup` holds, or inside one.
    data: bool = false,
    /// The node or a container above it in the scope has a hidden class.
    class_hidden: bool = false,
    /// The offset of the td63 dimension above the node when `groups` holds, or 0.
    dim: usize = 0,
};

/// The document visibility of the td94 class record at `co`. `class_visibility.decode` reads
/// the record from its size word to its end.
fn classRecordVisibility(stream: []const u8, co: usize) class_visibility.Error!class_visibility.Visibility {
    return (try class_visibility.decode(classRecordNode(stream, co))).visibility;
}

/// The class record at `co` from its size word to its end, cut at the end of `stream`.
fn classRecordNode(stream: []const u8, co: usize) []const u8 {
    if (co + 4 > stream.len) return stream[@min(co, stream.len)..];
    const size = std.mem.readInt(u32, stream[co..][0..4], .little);
    return stream[co..@min(stream.len, co +| size)];
}

/// The `class_visibility_unknown` detail of the class record at `co`. The `+182` value is
/// read only inside the record. A record shorter than 184 bytes gets no value.
pub fn classUnknownDetail(a: Allocator, stream: []const u8, co: usize, ref: u16, name: []const u8) ![]const u8 {
    const node = classRecordNode(stream, co);
    const c = class_visibility.decode(node) catch |e| return if (class_visibility.raw(node)) |v|
        std.fmt.allocPrint(a, "class {d} {s}. {s}. +182 holds {d}", .{ ref, name, class_visibility.reason(e), v })
    else
        std.fmt.allocPrint(a, "class {d} {s}. {s}", .{ ref, name, class_visibility.reason(e) });
    return std.fmt.allocPrint(a, "class {d} {s}. +182 holds {d}, {s}", .{ ref, name, @intFromEnum(c.visibility), switch (c.visibility) {
        .gray => "gray. DXF has no gray state",
        .visible => "visible",
        .hidden => "hidden",
    } });
}

/// True on a hidden class and false on a visible one. Null on a gray class, because DXF has
/// no gray state, and on a record that `class_visibility.decode` refuses.
pub fn classRecordHidden(stream: []const u8, co: usize) ?bool {
    return switch (classRecordVisibility(stream, co) catch return null) {
        .hidden => true,
        .visible => false,
        .gray => null,
    };
}

/// The source of the entities that `Complete.emit` writes for one node.
const SourceTag = struct {
    /// The decoded-stream offset of the node.
    off: usize,
    td: u8,
    /// The tree index of the node. The census writes it as `index`.
    index: u32,
    /// The decoded-stream offset of the scope root: the td31 design layer in model space, or
    /// the td16 definition or td86 plug-in of the block.
    scope: usize,
    /// The part of the first entity.
    part: usize = 0,
};

/// Copy the DXF records in `src` to `w` and end each entity with `VWX_SOURCE` xdata. The
/// xdata holds the 1071 node offset, the 1070 node type, the 1071 census index, the 1071 part
/// and the 1071 scope offset of `tag`. The part counts the entities of the node in this
/// scope from 0. VERTEX, SEQEND and ATTRIB records belong to the entity before them and get
/// no xdata. With `layer0`, each group 8 of layer `0` names `layer0`.
/// Returns the number of entities that got xdata.
fn writeTagged(w: anytype, src: []const u8, layer0: ?[]const u8, tag: SourceTag) !usize {
    var start: usize = 0;
    var i: usize = 0;
    var part: usize = tag.part;
    var open = false;
    while (std.mem.indexOfScalarPos(u8, src, i, '\n')) |e1| {
        const e2 = std.mem.indexOfScalarPos(u8, src, e1 + 1, '\n') orelse break;
        const code = std.mem.trim(u8, src[i..e1], " ");
        const value = src[e1 + 1 .. e2];
        if (std.mem.eql(u8, code, "0")) {
            try w.writeAll(src[start..i]);
            start = i;
            if (open) {
                try writeSourceXdata(w, tag, part);
                part += 1;
            }
            open = !(std.mem.eql(u8, value, "VERTEX") or std.mem.eql(u8, value, "SEQEND") or std.mem.eql(u8, value, "ATTRIB"));
        }
        i = e2 + 1;
        if (layer0) |name| if (std.mem.eql(u8, code, "8") and std.mem.eql(u8, value, "0")) {
            try w.writeAll(src[start .. e1 + 1]);
            try w.print("{s}\n", .{name});
            start = i;
        };
    }
    try w.writeAll(src[start..]);
    if (open) try writeSourceXdata(w, tag, part);
    return part - tag.part + @intFromBool(open);
}

/// `src` with every group 8 of layer `0` naming `name` instead, and nothing else changed.
fn writeLayer0As(w: anytype, src: []const u8, name: []const u8) !void {
    var start: usize = 0;
    var i: usize = 0;
    while (std.mem.indexOfScalarPos(u8, src, i, '\n')) |e1| {
        const e2 = std.mem.indexOfScalarPos(u8, src, e1 + 1, '\n') orelse break;
        if (std.mem.eql(u8, std.mem.trim(u8, src[i..e1], " "), "8") and std.mem.eql(u8, src[e1 + 1 .. e2], "0")) {
            try w.writeAll(src[start .. e1 + 1]);
            try w.print("{s}\n", .{name});
            start = e2 + 1;
        }
        i = e2 + 1;
    }
    try w.writeAll(src[start..]);
}

/// True when a record in `src` has group 8 of layer `0`.
fn hasLayer0(src: []const u8) bool {
    var i: usize = 0;
    while (std.mem.indexOfScalarPos(u8, src, i, '\n')) |e1| {
        const e2 = std.mem.indexOfScalarPos(u8, src, e1 + 1, '\n') orelse break;
        if (std.mem.eql(u8, std.mem.trim(u8, src[i..e1], " "), "8") and std.mem.eql(u8, src[e1 + 1 .. e2], "0")) return true;
        i = e2 + 1;
    }
    return false;
}

fn writeSourceXdata(w: anytype, tag: SourceTag, part: usize) !void {
    try w.print("1001\nVWX_SOURCE\n1071\n{d}\n1070\n{d}\n1071\n{d}\n1071\n{d}\n1071\n{d}\n", .{ tag.off, tag.td, tag.index, part, tag.scope });
}

/// Where `Complete.walk` writes: model space on a design layer, or a block body.
const CompleteScope = struct {
    /// The design layer in model space. Null in a block.
    layer: ?*DxfLayer = null,
    /// The block being written. Null in model space.
    block: ?usize = null,
    /// The tree index the walk starts from.
    root: u32,
    /// Group 330 of the written entities.
    owner: u32,
    /// The design layer's elevation for a text (td10), in drawing units.
    layer_z: f64 = 0,
    /// `PlanWriter` writes the plan of the design layer. See `topPlanLayer`.
    plan: bool = false,
    /// The design layer has a `turnedView` in match mode. Its walk writes 3D only.
    turned: bool = false,
    /// The block holds the 3D of a layer that a layer link places. Its 3D owners already
    /// have their rows from the walk of their own layer.
    link: bool = false,
};

/// True when `PlanWriter` writes node type `td` on a sheet layer. Groups, instances and
/// viewports are left out.
fn paperLeaf(td: u8) bool {
    return switch (td) {
        11, 15, 122 => false,
        else => true,
    };
}

/// `src` moved to paper space: each entity gets group 67 = 1, and an owner of `H_BR_MODEL`
/// becomes `H_BR_PAPER`. A VERTEX or SEQEND keeps its POLYLINE owner.
fn paperSpace(gpa: Allocator, src: []const u8) ![]u8 {
    const ent = "100\nAcDbEntity\n";
    const model = std.fmt.comptimePrint("330\n{X}\n", .{H_BR_MODEL});
    const paper = std.fmt.comptimePrint("330\n{X}\n", .{H_BR_PAPER});
    var out: std.ArrayList(u8) = .empty;
    errdefer out.deinit(gpa);
    var at: usize = 0;
    while (std.mem.indexOfPos(u8, src, at, ent)) |i| {
        const end = i + ent.len;
        if (i >= model.len and std.mem.eql(u8, src[i - model.len .. i], model) and (i == model.len or src[i - model.len - 1] == '\n')) {
            try out.appendSlice(gpa, src[at .. i - model.len]);
            try out.appendSlice(gpa, paper);
            try out.appendSlice(gpa, ent);
        } else try out.appendSlice(gpa, src[at..end]);
        try out.appendSlice(gpa, "67\n1\n");
        at = end;
    }
    try out.appendSlice(gpa, src[at..]);
    return out.toOwnedSlice(gpa);
}

/// The paper rectangle of sheet viewport `off` (td122) as left, bottom, right, top. The crop
/// rectangle sets it when the viewport has one. Otherwise the box at +104 (top, left, bottom,
/// right) grows by 1.5 mm on each side, as in the reference of annotation.viewport.hidden_line.
fn viewportRect(stream: []const u8, tree: *const Tree, off: usize, k: f64) [4]f64 {
    if (viewportCrop(stream, tree, off, k)) |r| return r;
    const m = 1.5;
    return .{ coord(stream, off + 112) * k - m, coord(stream, off + 120) * k - m, coord(stream, off + 128) * k + m, coord(stream, off + 104) * k + m };
}

/// The bounds of the crop of sheet viewport `off`: the td3 box in the second of the two
/// groups after it, as in ix.mech. A viewport with one group after it has no crop.
fn viewportCrop(stream: []const u8, tree: *const Tree, off: usize, k: f64) ?[4]f64 {
    const i = tree.by_off.get(off) orelse return null;
    const g1 = tree.next_sibling[i];
    if (g1 == Tree.no_node or tree.td[g1] != 11) return null;
    const g2 = tree.next_sibling[g1];
    if (g2 == Tree.no_node or tree.td[g2] != 11) return null;
    var it = tree.children(g2);
    while (it.next_()) |j| {
        const o = tree.off[j];
        if (tree.td[j] != 3 or std.mem.readInt(u32, stream[o..][0..4], .little) != 188) continue;
        var q: [4]Pt = undefined;
        if (!boxCorners(stream, o, k, &q)) return null;
        const inf = std.math.inf(f64);
        var r: [4]f64 = .{ inf, inf, -inf, -inf };
        for (q) |p| r = .{ @min(r[0], p.x), @min(r[1], p.y), @max(r[2], p.x), @max(r[3], p.y) };
        return r;
    }
    return null;
}

/// Sheet viewport `off` as a `VIEWPORT` with ID `id` on `layer`, then its border as a closed
/// `POLYLINE` on `border_layer`. The view centre and height are the paper ones times the scale
/// at +740. The view direction is the third column of the view matrix at +574. Both entities
/// are owned by the model block record, for `paperSpace`.
fn writeViewport(w: anytype, stream: []const u8, tree: *const Tree, off: usize, k: f64, id: u32, layer: []const u8, border_layer: []const u8, match: bool, gen: *HandleGen) !void {
    const r = viewportRect(stream, tree, off, k);
    const scale = coord(stream, off + 740);
    const c = Pt{ .x = (r[0] + r[2]) / 2, .y = (r[1] + r[3]) / 2 };
    const h = r[3] - r[1];
    const vp = gen.take();
    const border = gen.take();
    try w.print("0\nVIEWPORT\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\n{s}\n100\nAcDbViewport\n" ++
        "10\n{d:.6}\n20\n{d:.6}\n30\n0.0\n40\n{d:.6}\n41\n{d:.6}\n68\n{d}\n69\n{d}\n" ++
        "12\n{d:.6}\n22\n{d:.6}\n13\n0.0\n23\n0.0\n14\n10.0\n24\n10.0\n15\n10.0\n25\n10.0\n" ++
        "16\n{d:.6}\n26\n{d:.6}\n36\n{d:.6}\n17\n0.0\n27\n0.0\n37\n0.0\n42\n50.0\n43\n0.0\n44\n0.0\n" ++
        "45\n{d:.6}\n50\n0.0\n51\n0.0\n72\n100\n90\n639072\n340\n{X}\n1\n\n281\n0\n71\n1\n74\n0\n" ++
        "110\n0.0\n120\n0.0\n130\n0.0\n111\n1.0\n121\n0.0\n131\n0.0\n112\n0.0\n122\n1.0\n132\n0.0\n" ++
        "79\n0\n146\n0.0\n170\n0\n61\n5\n292\n1\n282\n1\n141\n0.0\n142\n0.0\n63\n256\n", .{
        vp,                                  H_BR_MODEL,                          layer,
        c.x,                                 c.y,                                 r[2] - r[0],
        h,                                   id,                                  id,
        c.x * scale,                         c.y * scale,                         coord(stream, off + 574 + 16) + 0.0,
        coord(stream, off + 574 + 40) + 0.0, coord(stream, off + 574 + 64) + 0.0, h * scale,
        border,
    });
    const pen = Pen{ .vw = 0, .aci = 7, .rgb = null };
    try w.print("0\nPOLYLINE\n5\n{X}\n102\n{{ACAD_REACTORS\n330\n{X}\n102\n}}\n330\n{X}\n100\nAcDbEntity\n8\n{s}\n", .{ border, vp, H_BR_MODEL, border_layer });
    try writeStyle(w, 5, pen, match);
    try w.writeAll("100\nAcDb2dPolyline\n66\n1\n10\n0.0\n20\n0.0\n30\n0.0\n70\n129\n");
    for ([_]Pt{ .{ .x = r[0], .y = r[3] }, .{ .x = r[2], .y = r[3] }, .{ .x = r[2], .y = r[1] }, .{ .x = r[0], .y = r[1] } }) |p| {
        try w.print("0\nVERTEX\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\n{s}\n", .{ gen.take(), border, border_layer });
        try writeStyle(w, 5, pen, match);
        try w.print("100\nAcDbVertex\n100\nAcDb2dVertex\n10\n{d:.6}\n20\n{d:.6}\n30\n0.0\n", .{ p.x, p.y });
    }
    try w.print("0\nSEQEND\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\n{s}\n", .{ gen.take(), border, border_layer });
    try writeStyle(w, 5, pen, match);
}

/// The design layers that the viewports (td 122) of the sheet layer at `sheet_off` show, as
/// the `+0x1a` name refs of their layer nodes. A viewport node ends with its visibility lists:
/// at `+0x356` a u16 count of layer entries and a u16 count of class entries, then from
/// `+0x35a` 8-byte entries of a u32 ref, an i16 visibility (0 shown, -1 hidden) and a u16 1,
/// the layers first. rosetta annotation.sheet.multiple's two viewports hold the layer refs 9
/// and 11 with visibility 0/-1 and -1/0, as its recipe's SetVPLayerVisibility calls set them,
/// and each reference writes the shown layer's objects only. A sheet with no viewport shows no
/// design layer: the reference of a document saved on such a sheet writes its title block
/// alone.
/// Only viewports that are direct children of the sheet are read: viewports nested in groups or
/// plug-ins are not measured, and a layer that only such a viewport shows is left out.
/// Returns false, and the caller keeps every layer, when a viewport's lists do not fill its node.
fn sheetShownLayers(stream: []const u8, tree: *const Tree, sheet_off: usize, out: *std.AutoHashMap(u32, void)) !bool {
    const si = tree.by_off.get(@intCast(sheet_off)) orelse return false;
    var it = tree.children(si);
    while (it.next_()) |ci| {
        if (tree.td[ci] != 122) continue;
        const o = tree.off[ci];
        const size = @as(usize, std.mem.readInt(u32, stream[o..][0..4], .little));
        if (size < 0x35a or o + size > stream.len) return false;
        const nl = @as(usize, std.mem.readInt(u16, stream[o + 0x356 ..][0..2], .little));
        const nc = @as(usize, std.mem.readInt(u16, stream[o + 0x358 ..][0..2], .little));
        if (0x35a + 8 * (nl + nc) != size) return false;
        for (0..nl) |k| {
            const e = o + 0x35a + 8 * k;
            if (std.mem.readInt(i16, stream[e + 4 ..][0..2], .little) == 0) try out.put(std.mem.readInt(u32, stream[e..][0..4], .little), {});
        }
    }
    return true;
}

/// True when the complete export writes design layer `L` through `PlanWriter`: every layer,
/// except with `match` a hidden layer or, when a sheet layer is active (`sheet_active`), a
/// `turnedView` layer. The default writes the plan of a hidden layer on its off layer
/// `<layer> (hidden)`, as `PlanWriter.emitLayer` sets it. Vectorworks writes the plan graphics
/// of container.layer.frames_iso, whose view (+360) is Right Isometric with t 0, as it does for
/// frames_base.
pub fn topPlanLayer(L: *const DxfLayer, match: bool, sheet_active: bool) bool {
    return !(match and (L.hidden or (sheet_active and turnedView(L.view))));
}

/// True when view matrix `v` turns its layer out of plan: M is not the identity and t is not 0.
/// A reference DXF writes each of 12 layers with such a view in 3D only. The frames_iso layer 'L1' has M Right Isometric and t 0, and its reference writes
/// its plan.
fn turnedView(view: ?[12]f64) bool {
    const v = view orelse return false;
    var m = v;
    @memset(m[9..], 0);
    return !topPlanView(m) and (v[9] != 0 or v[10] != 0 or v[11] != 0);
}

test "Complete.turnedPlacement and turnedFields place a symbol and a mirrored symbol on a turned layer" {
    // A front view M, (x, y, z) to (x, z, -y), with a round t. A placement p lands at p M + t in world
    // coordinates, and the INSERT writes it in the OCS of normal (0, 1, 0): (-x, z, y).
    var L = DxfLayer{ .view = .{ 1, 0, 0, 0, 0, -1, 0, 1, 0, -1000, -5000, -30000 } };
    const sc = CompleteScope{ .layer = &L, .root = 0, .owner = 0, .turned = true };
    const cases = [_]struct { m: [9]f64, t: [3]f64, ins: [3]f64, rot: f64, s: [2]f64 }{
        // p M + t = (-9000, -9000, -38000).
        .{ .m = .{ 1, 0, 0, 0, 1, 0, 0, 0, 1 }, .t = .{ -8000, 8000, -4000 }, .ins = .{ 9000, -38000, -9000 }, .rot = 180, .s = .{ 1, 1 } },
        // p M + t = (12000, -1000, -39000).
        .{ .m = .{ -1, 0, 0, 0, 1, 0, 0, 0, 1 }, .t = .{ 13000, 9000, 4000 }, .ins = .{ -12000, -39000, -1000 }, .rot = 180, .s = .{ -1, 1 } },
    };
    for (cases) |c| {
        const pl = Complete.turnedPlacement(&sc, .{ .parent = null, .child = 0, .m = c.m, .t = c.t, .k = 1 });
        var why: PlanDecline = undefined;
        const f = turnedFields(decomposeFull(pl.m, pl.t, &why).?);
        for (0..3) |i| try std.testing.expectApproxEqAbs(c.ins[i], f.ins[i], 0.011);
        for (0..3) |i| try std.testing.expectApproxEqAbs(@as(f64, if (i == 1) 1 else 0), f.n[i], 1e-12);
        try std.testing.expectApproxEqAbs(c.rot, f.rot_deg, 1e-9);
        try std.testing.expectApproxEqAbs(c.s[0], f.s[0], 1e-12);
        try std.testing.expectApproxEqAbs(c.s[1], f.s[1], 1e-12);
    }
}

/// True when the 3D owner `i` of td `td` stays on its visible Top/Plan layer, outside a wall.
/// Vectorworks' DXF of a floor plan keeps its 24 roof solids, 2 extrusions in a group and 1
/// extrusion in a td54 as 3DSOLIDs on the layer. The rosetta top-plan references keep a 3D
/// polygon (25), a sweep (34), a multiple extrusion (38), a mesh (40), a NURBS curve (111) and
/// a NURBS surface (113) on the layer. The rosetta references of each solid primitive keep its
/// boundary rep (85) as a 3DSOLID on the layer.
fn planSolid(tree: *const Tree, i: u32, td: u8) bool {
    switch (td) {
        extrude_node, csg_tree_node, boundary_rep_node, 25, 34, 38, 40, 111, 113 => {},
        else => return false,
    }
    const p = tree.parent[i];
    return p == Tree.no_node or tree.td[p] != 68;
}

/// The 2D node types that `emitNode` writes.
fn completeMapped2d(td: u8) bool {
    return switch (td) {
        2, 3, 4, 5, 6, 10, 21 => true,
        else => false,
    };
}

fn prismReason(why: PrismDecline) export_report.Reason {
    return switch (why) {
        .no_lattice, .bad_size, .nonfinite, .degenerate, .open_region, .crossing_region, .unmatched_holes => .missing_topology,
        else => .missing_decoder,
    };
}

fn csgReason(why: CsgDecline) export_report.Reason {
    return switch (why) {
        .no_translation, .bad_translation => .missing_placement,
        .no_result, .bad_sections, .xt_unreadable, .open_loop, .inverted, .wireframe_mismatch, .no_solid, .dummy_fin => .missing_topology,
        else => .missing_decoder,
    };
}

/// True when the complete export writes design layer `L` in a block placed by its view matrix.
/// The rosetta frames experiment decides which layers Vectorworks writes that way. Until it
/// reports, no layer is.
fn layerViewApplied(L: *const DxfLayer) bool {
    _ = L;
    return false;
}

/// True when view matrix `v` is Top/Plan: M is the identity and t is 0, within 1e-12.
pub fn topPlanView(v: [12]f64) bool {
    for (v, 0..) |x, i| {
        const want: f64 = if (i < 9 and i % 4 == 0) 1 else 0;
        if (@abs(x - want) > 1e-12) return false;
    }
    return true;
}

/// A design layer that `Complete.run` walked into `text` for its view block. `first..end` are
/// the placements of that walk.
/// A named UCS in the UCS table. A CAD user switches to it to work in the frame of a layer
/// written through its view matrix.
pub const LayerUcs = struct { handle: u32, name: []const u8, origin: [3]f64, x: [3]f64, y: [3]f64 };

const LayerView = struct {
    layer: *DxfLayer,
    root: u32,
    pl: Placement,
    first: usize,
    end: usize,
    bbox: [4]f64,
    text: []u8,
};

/// Copy the DXF records in `src` to `w` with each group 330 of `from` set to `to`.
fn writeOwnedBy(w: anytype, src: []const u8, from: u32, to: u32) !void {
    var start: usize = 0;
    var i: usize = 0;
    while (std.mem.indexOfScalarPos(u8, src, i, '\n')) |e1| {
        const e2 = std.mem.indexOfScalarPos(u8, src, e1 + 1, '\n') orelse break;
        const code = std.mem.trim(u8, src[i..e1], " ");
        if (std.mem.eql(u8, code, "330") and (std.fmt.parseInt(u32, src[e1 + 1 .. e2], 16) catch null) == from) {
            try w.writeAll(src[start .. e1 + 1]);
            try w.print("{X}\n", .{to});
            start = e2 + 1;
        }
        i = e2 + 1;
    }
    try w.writeAll(src[start..]);
}

/// The complete export: every design layer walked through the containment tree, every
/// definition and plug-in it reaches written once as a block, and every instance written as
/// an INSERT with its full 3D transform. `exportDxf` runs it when `PointOptions.complete` is
/// set and assembles the DXF from `blocks`, `placements` and the two writers.
///
/// A 3D outer owner (`census3d`) is written from its decoded body when `readPrism`,
/// `readMultiPrism` or `readCsg` accepts it. A declined body is written as its cached wire
/// (`readCsgWire`) when one is stored, and is otherwise omitted. A td40 mesh is one polyface
/// POLYLINE or one MESH (`meshOwner`). Its td41 faces are part of its row. Each outer owner gets one row
/// in `rows`. The walk keeps its containers on a growable stack.
/// Whether the polyline (td21) at `off` holds a bezier or cubic vertex: a curve that only a
/// SPLINE draws. Arc and radius vertices are written as bulges.
fn curveVertex(stream: []const u8, off: usize) bool {
    const size = std.mem.readInt(u32, stream[off..][0..4], .little);
    if (size < 144 or (size - 144) % 36 != 0 or off + size > stream.len) return false;
    const n = (size - 144) / 36;
    if (std.mem.readInt(u16, stream[off + 142 ..][0..2], .little) != n) return false;
    for (0..n) |j| switch (vertexByte(stream, off, j, 17)) {
        vt_bezier, vt_cubic => return true,
        else => {},
    };
    return false;
}

pub const Complete = struct {
    gpa: Allocator,
    stream: []const u8,
    tree: *const Tree,
    k: f64,
    ref_off: usize,
    ref_entries: usize,
    def_offs: *const std.AutoHashMap(u64, usize),
    plane_table: ?usize = null,
    name_table: ?*const NameTable = null,
    classes: *const std.AutoHashMap(u16, []const u8),
    filled_classes: ?*const std.AutoHashMap(u16, void) = null,
    lr: *LayerRule,
    /// The writers and counters of the definition walk. `layer`, `bbox`, `box3`, `ext` and
    /// `cur_block` follow the scope being written.
    dctx: *DefWalk,
    blocks: std.ArrayList(BlockDef) = .empty,
    /// The blocks of the `PlanWriter` that writes into the same DXF.
    plan_blocks: []const BlockDef = &.{},
    /// The instances whose INSERTs `PlanWriter` wrote with ATTRIBs in its plan blocks.
    plan_attrib_nodes: ?*const std.AutoHashMapUnmanaged(usize, void) = null,
    /// The `recordsKey` of each instance `PlanWriter` wrote with ATTRIBs in its plan blocks.
    plan_attrib_keys: ?*const std.AutoHashMapUnmanaged(u64, void) = null,
    /// The tree index of each block's definition or plug-in, by block index.
    roots: std.ArrayList(u32) = .empty,
    block_of: std.AutoHashMapUnmanaged(u32, usize) = .empty,
    placements: std.ArrayList(Placement) = .empty,
    /// Per placement, true for an INSERT on a hidden design layer. A placement in a block holds
    /// false and takes the state of its parent block.
    place_layer_hidden: std.ArrayList(bool) = .empty,
    /// Per placement, true for an INSERT whose class or container class is hidden.
    place_class_hidden: std.ArrayList(bool) = .empty,
    /// Per placement, true for an INSERT on an off layer. `headerExtents` leaves it out.
    place_off: std.ArrayList(bool) = .empty,
    /// The `class_hidden` of the frame that holds the node being written.
    up_hidden: bool = false,
    /// `--omit-hidden-classes` or `--match-vectorworks`. `emit` writes nothing for a node of a
    /// hidden class.
    omit_hidden: bool = false,
    /// `--match-vectorworks`. `run` walks no hidden design layer.
    omit_hidden_layers: bool = false,
    /// The document is in the Vectorworks 2008 node layout (`main.vw2008_header`).
    vw2008: bool = false,
    /// `--match-vectorworks` with `--classes-as-layers` and without `--omit-hidden-classes`.
    /// Vectorworks then writes the objects of a hidden class on its class layer, frozen, and
    /// counts them in $EXTMIN/$EXTMAX (ix.planar.d064e8d18eb2, resource.class.visibility).
    freeze_hidden: bool = false,
    /// The box of the objects `freeze_hidden` writes. The header extent of the match export
    /// comes from the default run, which leaves them out.
    frozen_bbox: [4]f64 = .{ std.math.inf(f64), std.math.inf(f64), -std.math.inf(f64), -std.math.inf(f64) },
    /// The colour table `matchPenAt` reads.
    colours: ?ColourTable = null,
    /// `exportDxf` writes the plan of each `topPlanLayer` through `PlanWriter`.
    plan_layers: bool = false,
    /// False under `--no-spline-solids`. A td113 that `splineSolid` takes is a `3DSOLID` sheet body.
    spline_solids: bool = true,
    view_rule: *const fn (*const DxfLayer) bool = layerViewApplied,
    /// With `spline_solids`: the td113, td84, td24 and td85 owners written as spline 3DSOLIDs and
    /// the ones declined. Their written rows are complete and leave no report line.
    spline_count: struct { td113: [2]usize = .{ 0, 0 }, td84: [2]usize = .{ 0, 0 }, faceted: [2]usize = .{ 0, 0 }, td24: [2]usize = .{ 0, 0 }, td85: [2]usize = .{ 0, 0 } } = .{},
    /// The tolerance in mm of the B-surface, NURBS and XT face meshes, `faceTol` of the run.
    face_tol: f64 = bsurf_mesh_tol,
    /// The B-surface grid points left in `bsurf_document_points`.
    surface_left: usize = bsurf_document_points,
    /// The td40 vertices and face indices left in `mesh_document_entries`.
    mesh_left: usize = mesh_document_entries,
    /// The trim td111 of each td113, by stream offset. `run` builds it.
    trims: nurbs_nodes.TrimIndex = .{},
    /// The td111 records that the address of a td113 owns, by stream offset, for the td113s
    /// whose records `nurbs_nodes.surfaceRecords` refuses. `run` builds it.
    uv_curves: std.AutoHashMapUnmanaged(usize, usize) = .empty,
    rows: std.ArrayList(export_report.Row) = .empty,
    diags: std.ArrayList(export_report.Diag) = .empty,
    /// The row of each outer owner the walk reached, by tree index.
    owner_row: std.AutoHashMapUnmanaged(u32, usize) = .empty,
    /// The entity count of each source node in each scope that `emit` ran for.
    parts: std.ArrayList(export_report.Parts) = .empty,
    /// The index in `parts` of each source offset and scope offset.
    part_of: std.AutoHashMapUnmanaged([2]usize, usize) = .empty,
    /// The source offsets that have an `approximated_2d` diagnostic, one per node.
    approximated: std.AutoHashMapUnmanaged(usize, void) = .empty,
    /// Layer and detail strings of the rows.
    arena: std.heap.ArenaAllocator,
    /// Per node, whether it or a node below it draws 3D. Instances take their target's bit.
    has3d: []bool = &.{},
    /// Per node, what the walk writes from it and from the nodes below it: 1 for 2D, 2 for 3D.
    /// `classify` fills it. `kindOf` reads it.
    draws: []u8 = &.{},
    /// Per container that the walk does not write, the cause. A plug-in, a symbol definition and
    /// a component group of an empty target are keys. Each key keeps the cause of highest `rank`.
    skipped: std.AutoHashMapUnmanaged(u32, Unreached) = .empty,
    /// Per td11 group directly in a plug-in, its `meshGroupKey`. `copyGroup` fills it.
    group_keys: std.AutoHashMapUnmanaged(u32, ?u64) = .empty,
    /// The nodes that have an `unsupported_graphic` diagnostic.
    told_graphic: std.AutoHashMapUnmanaged(u32, void) = .empty,
    /// The plug-ins on Top/Plan layers that `PlanWriter` writes 2D for. `classifyDraws` passes
    /// the 2D of a component group in a plug-in as 3D. Vectorworks writes each of 2 such
    /// plug-ins measured as 2 LINEs.
    drawn_2d: std.AutoHashMapUnmanaged(u32, void) = .empty,
    /// With `--match-vectorworks`, the plug-ins of a turned-view layer that draw 2D and a td9
    /// point and no other 3D. Vectorworks writes the point as their 3D: such a plug-in's
    /// '(3D)' block holds 1 POINT and no 2D.
    point_3d: std.AutoHashMapUnmanaged(u32, void) = .empty,
    /// The cause of the last `.declined` leaf.
    declined: Declined = .not_written,
    frames: std.ArrayList(CompleteFrame) = .empty,
    /// The body of each group block, by block index. `groupBody` writes it during the layer walk.
    group_bodies: std.AutoHashMapUnmanaged(usize, []u8) = .empty,
    /// The layers that `run` walks. A layer link finds its linked layer here.
    layers: []DxfLayer = &.{},
    /// The sheet layers that `PlanWriter` walks to paper space.
    sheets: []const DxfLayer = &.{},
    /// The blocks that hold the 3D of a linked layer, by block index.
    link_blocks: std.AutoHashMapUnmanaged(usize, void) = .empty,
    /// The document was saved on a sheet layer. Vectorworks then writes the linked layer's 3D
    /// once, in block '<layer> (3D)', and freezes the design layers
    /// (ix.mech.viewport-crop-annotation-visibility). `layerLink` writes the layout of a design
    /// layer saved active, so the walk skips layer links here.
    sheet_active: bool = false,
    /// With `--match-vectorworks`, the definition and the instance of the first `INSERT` of a
    /// block that writes `ATTRIB`s, by block index. Their records give the block's `ATTDEF`s.
    attdef_of: std.AutoHashMapUnmanaged(usize, [2]u32) = .empty,
    attdefs: usize = 0,
    /// The `*D<n>` blocks of td63 dimensions so far.
    dims: usize = 0,
    /// The scale of the design layer that the walk is in.
    layer_scale: f64 = 1,
    /// The markers of the `*D` block that the walk is in.
    dim_ends: ?DimEnds = null,
    /// The design layer of the dimension whose `*D` block the walk is in. See `dimTarget`.
    dim_layer: ?*DxfLayer = null,
    /// Whether the walk has written the blocks VW_SLASH and VW_FILLEDARROW.
    marker_blocks: [2]bool = .{ false, false },
    /// The length of the VW_FILLEDARROW block that the walk has written (`filled_arrow_length`).
    arrow_body: f64 = filled_arrow_length,
    /// The POINTs that `writeDefpoints` wrote. The LAYER table lists Defpoints when there are any.
    defpoints: usize = 0,
    /// The extent of those POINTs. A `*D` block sits on a design layer, so its points are world
    /// points. The default export writes no `*D` block, so the match export adds them to the
    /// default export's extent.
    defpoint_bbox: [4]f64 = .{ std.math.inf(f64), std.math.inf(f64), -std.math.inf(f64), -std.math.inf(f64) },
    /// The group blocks that `groupBody` keeps with no INSERT.
    uninserted: std.AutoHashMapUnmanaged(usize, void) = .empty,
    /// The extent record of `run`.
    ext: ?*ExtRec = null,
    ucs: std.ArrayList(LayerUcs) = .empty,
    bbox: [4]f64 = .{ std.math.inf(f64), std.math.inf(f64), -std.math.inf(f64), -std.math.inf(f64) },
    ins_bbox: [4]f64 = .{ std.math.inf(f64), std.math.inf(f64), -std.math.inf(f64), -std.math.inf(f64) },
    zr: [2]f64 = .{ std.math.inf(f64), -std.math.inf(f64) },
    c: export_report.Counts = .{},
    images: Images = .{},
    /// The td11 crop groups of the written cropped td14 nodes, with the placement of each.
    crops: std.AutoHashMapUnmanaged(u32, unsup_nodes.PaintPlacement) = .empty,

    pub fn deinit(cx: *Complete) void {
        cx.images.deinit(cx.gpa);
        cx.crops.deinit(cx.gpa);
        cx.ucs.deinit(cx.gpa);
        cx.group_keys.deinit(cx.gpa);
        cx.blocks.deinit(cx.gpa);
        cx.roots.deinit(cx.gpa);
        cx.block_of.deinit(cx.gpa);
        cx.placements.deinit(cx.gpa);
        cx.place_layer_hidden.deinit(cx.gpa);
        cx.place_class_hidden.deinit(cx.gpa);
        cx.place_off.deinit(cx.gpa);
        cx.rows.deinit(cx.gpa);
        cx.diags.deinit(cx.gpa);
        cx.owner_row.deinit(cx.gpa);
        cx.link_blocks.deinit(cx.gpa);
        cx.parts.deinit(cx.gpa);
        cx.part_of.deinit(cx.gpa);
        cx.approximated.deinit(cx.gpa);
        cx.arena.deinit();
        cx.gpa.free(cx.has3d);
        cx.gpa.free(cx.draws);
        cx.skipped.deinit(cx.gpa);
        cx.told_graphic.deinit(cx.gpa);
        cx.drawn_2d.deinit(cx.gpa);
        cx.point_3d.deinit(cx.gpa);
        cx.frames.deinit(cx.gpa);
        var bodies = cx.group_bodies.valueIterator();
        while (bodies.next()) |body| cx.gpa.free(body.*);
        cx.group_bodies.deinit(cx.gpa);
        cx.attdef_of.deinit(cx.gpa);
        cx.uninserted.deinit(cx.gpa);
        cx.trims.deinit(cx.gpa);
        cx.uv_curves.deinit(cx.gpa);
    }

    /// Why an outer owner has no DXF entity, as the `detail` of its `unreached` row.
    /// - `unplaced_definition`: no instance that a walk reaches places the definition.
    /// - `alternate_2d`: the instance or plug-in that holds it is in a component group or in a
    ///   scope that draws 2D and 3D. An empty target's component group also gives it. An owner
    ///   or a td15 in a component group directly in a definition takes it from every cause of
    ///   that definition that ranks at or above it. See `groupCause`. With
    ///   `--match-vectorworks`, a 3D body in a data group of a plug-in takes it.
    /// - `recursive_block`, `nonfinite_transform`, `degenerate_transform`,
    ///   `unrepresentable_transform`, `malformed_node`: the diagnostic of the instance or
    ///   plug-in that would place it.
    /// - `layer_not_exported`: the place is a sheet layer or another non-design layer, or only
    ///   an instance on such a layer places the definition.
    /// - `no_place`: the owner has no layer or definition above it.
    /// - `hidden_class`: the owner, or the instance or plug-in that would place it, has a hidden
    ///   class or a container of a hidden class. `--match-vectorworks` and `--omit-hidden-classes` leave it out.
    /// - `hidden_layer`: the owner, or the instance or plug-in that would place it, is on a
    ///   hidden design layer. `--match-vectorworks` leaves it out.
    /// - `plan_layer`: the owner, or the instance or plug-in that would place it, is on a
    ///   visible Top/Plan design layer. `PlanWriter` writes its plan there. A 2D-only
    ///   definition or plug-in, and with `--match-vectorworks` every 3D owner except a
    ///   `planSolid`, takes this cause.
    /// - `not_walked`: none of the causes above applies.
    /// `rank` orders the causes that `skipped` records.
    pub const Unreached = enum { unplaced_definition, hidden_layer, hidden_class, plan_layer, alternate_2d, recursive_block, nonfinite_transform, degenerate_transform, unrepresentable_transform, malformed_node, layer_not_exported, no_place, not_walked };

    /// Why a mapped 2D leaf has no entity, as the `detail` of its `declined_2d` diagnostic.
    /// - `text_outside_group`: a td10 outside a chain of groups on a design layer. It is a label
    ///   definition (`declined_text`).
    /// - `zero_length`: `zeroLine` holds.
    /// - `wall_axis`: a 2-vertex td21 directly in a wall. It is the wall's centreline.
    /// - `wall_plan`: a td5 or td21 directly in a wall that is its whole outline
    ///   (`wallOutline`), or a component with line style 0 that `wallMask` gives no WIPEOUT,
    ///   `wallPatternSolid` no SOLID and `wallPatternHatch` no HATCH.
    /// - `wall_weightless`: a td2 directly in a wall with line weight 0 (`wallWeightless`).
    /// - `outside_header_box`: a td5 or td21 vertex lies outside the node's header box.
    /// - `unstroked`: `unstrokedLine` holds and the node has no fill.
    /// - `point_size`: a td17 that is not 120 bytes.
    /// - `point_nonfinite`: a td17 coordinate that is not finite.
    /// - `not_written`: `emitNode` wrote nothing.
    /// - `dimension_leader`: a leader of a dimension whose markers sit inside (`dimensionLine`).
    /// - `dimension_arc`: an arc an angular dimension stores. The export draws the measured arc
    ///   in its place (`writeAngularArc`).
    /// - `weightless`: under `--match-vectorworks`, an unfilled node that `weightless` says draws
    ///   nothing.
    pub const Declined = enum { text_outside_group, zero_length, wall_axis, wall_plan, wall_weightless, outside_header_box, unstroked, point_size, point_nonfinite, not_written, dimension_leader, dimension_arc, weightless };

    /// The 2D node types that the walk writes or reports as a graphic row.
    pub fn draws2d(td: u8) bool {
        return switch (td) {
            2, 3, 4, 5, 6, 8, 10, 13, 14, 17, 21, 22 => true,
            else => false,
        };
    }

    /// Whether the definition or plug-in `t` draws 3D and no 2D in this export, and holds no 2D
    /// of a hidden class either. The walk writes such an object whole in its plain block, so the
    /// plan pass writes no plan block for it. A symbol whose 2D is all in hidden classes stays a
    /// hybrid: the export that leaves those classes out draws its 3D alone, but
    /// container.symbol.hybrid_hidden_2d's all-content reference keeps its plan block and INSERT.
    pub fn drawsOnly3d(cx: *const Complete, t: u32) bool {
        return cx.draws[t] & 3 == 2 and !cx.hidden2d(t);
    }

    /// Whether a 2D graphic record of a hidden class lies below `t`, with the objects of hidden
    /// classes included (`Tree.all`). Groups are entered, not counted. Instances, plug-ins, nested
    /// definitions and 3D owners, whose 2D children are profiles, are not counted or entered.
    fn hidden2d(cx: *const Complete, t: u32) bool {
        var stack: [64]u32 = undefined;
        var n: usize = 1;
        stack[0] = t;
        while (n > 0) {
            n -= 1;
            var it = cx.tree.all(stack[n]);
            while (it.next_()) |ci| {
                const td = cx.tree.td[ci];
                if (td == 16) continue;
                const leaf2d = isGraphic(td) and !complete3d(td) and !isPrGroup(td) and td != 15 and td != parametric_node;
                if (leaf2d and (cx.classHidden(cx.tree.off[ci]) orelse false)) return true;
                if (isPrGroup(td) and !complete3d(td) and td != parametric_node and n < stack.len) {
                    stack[n] = ci;
                    n += 1;
                }
            }
        }
        return false;
    }

    /// What container `c` draws in this export: `containerKind`, with the bits of `draws`.
    pub fn kindOf(cx: *const Complete, c: u32) u2 {
        return containerKind(cx.tree, c) | @as(u2, @intCast(cx.draws[c] & 3));
    }

    /// The td31 design layer that holds node `i` in model space. Null when a definition or a
    /// plug-in holds `i`.
    pub fn modelLayer(tree: *const Tree, i: u32) ?u32 {
        var p = tree.parent[i];
        while (p != Tree.no_node) : (p = tree.parent[p]) {
            switch (tree.td[p]) {
                31 => return p,
                16, parametric_node => return null,
                else => {},
            }
        }
        return null;
    }

    /// True when node `i` is an instance or plug-in in model space whose content draws 3D and
    /// no 2D. On a Top/Plan layer `emit` writes it on the layer, and `PlanWriter` leaves it out.
    /// A plug-in in `drawn_2d` draws 2D.
    pub fn plan3dOnly(cx: *const Complete, i: u32) bool {
        const td = cx.tree.td[i];
        if (td != 15 and td != parametric_node) return false;
        if (modelLayer(cx.tree, i) == null or cx.drawn_2d.contains(i)) return false;
        const t = if (td == 15) cx.target(i) orelse return false else i;
        return cx.kindOf(t) == 2;
    }

    /// True when `PlanWriter` wrote an entity of `e` in scope `sc`. `emit` writes a node on its
    /// Top/Plan layer when `PlanWriter` wrote nothing for it, such as a td17 POINT, or a
    /// plug-in of td9 POINTs and a td10 text.
    pub fn planWrote(cx: *const Complete, sc: *const CompleteScope, e: Edge) bool {
        return cx.part_of.contains(.{ e.off, cx.tree.off[sc.root] });
    }

    /// Fill `has3d`. A parent has a lower index than its child, so one pass from the end
    /// visits every child before its parent.
    pub fn classify(cx: *Complete) !void {
        const tree = cx.tree;
        const n = tree.td.len;
        try cx.classifyDraws();
        cx.has3d = try cx.gpa.alloc(bool, n);
        @memset(cx.has3d, false);
        var i = n;
        while (i > 0) {
            i -= 1;
            const td = tree.td[i];
            if (complete3d(td)) cx.has3d[i] = true;
            if ((td == 16 or td == parametric_node) and cx.kindOf(@intCast(i)) & 2 != 0) cx.has3d[i] = true;
            if (td == 16 and cx.draws[i] & 16 != 0) cx.has3d[i] = true;
            if (td == 15) {
                if (cx.target(@intCast(i))) |t| {
                    if (cx.kindOf(t) & 2 != 0) cx.has3d[i] = true;
                }
            }
            const p = tree.parent[i];
            if (cx.has3d[i] and p != Tree.no_node and p < i) cx.has3d[p] = true;
        }
    }

    /// Fill `draws`. `treeClassify` reads a container's drawn list and enters td11 groups alone.
    /// The walk also enters walls (td68), roofs (td71), slabs (td83) and the other graphic
    /// containers, so `draws` collects their bits too. A node passes its bits to its parent, with
    /// these exceptions. A td16 passes nothing, because the walk skips a nested definition. A
    /// component group directly in a td16 passes nothing, because its content is an alternate.
    /// Another component group passes 2 alone. `treeClassify` reads no 2D in a component group,
    /// and the 2D of a component group in a plug-in keeps that reading. A 3D owner passes 2
    /// alone, because its profiles are part of its body. A graphic container
    /// with 3D passes 2 alone, because the walk counts its 2D children as alternates. Bit 4 marks
    /// a td9 that `unsupported_nodes` decodes to a point, which `unsupportedNode` writes as a
    /// POINT. It passes up where bit 1 passes. `kindOf` leaves it out, so a td9 beside 3D keeps
    /// the walk of its container design and its POINT is written there. Bit 16 marks a td81
    /// light, which has no DXF writer, and passes up where bit 1 passes. `instance` reads it:
    /// a light symbol that holds one td81 alone has its 2 instances in another symbol written
    /// by Vectorworks as INSERTs of a block of ATTDEFs alone. A
    /// definition with bit 16 counts as 3D in `has3d`, so the plan block of `PlanWriter` takes
    /// the name '<name> (2D)' and the INSERTs keep the plain name. A layer (td31) passes its bits.
    /// Another container that is not a graphic object passes its bits when it
    /// holds 3D, because the walk enters it only then. An instance takes the
    /// bits of its definition. The passes repeat until no bit changes, so a chain of instances of
    /// any length resolves. A pass sets bits and never clears one. With `omit_hidden`, a node of
    /// a hidden class passes bit 8 alone, because `emit` skips it. Bit 8 passes up and through
    /// instances wherever a container holds one.
    pub fn classifyDraws(cx: *Complete) !void {
        const tree = cx.tree;
        const n = tree.td.len;
        cx.draws = try cx.gpa.alloc(u8, n);
        @memset(cx.draws, 0);
        const bits = cx.draws;
        var changed = true;
        while (changed) {
            changed = false;
            var i = n;
            while (i > 0) {
                i -= 1;
                const td = tree.td[i];
                var b = bits[i];
                const hidden = cx.omitsHidden(@intCast(i));
                if (hidden) {
                    b |= 8;
                } else {
                    if (complete3d(td)) b |= 2;
                    if (draws2d(td)) b |= 1;
                    if (td == unsup_nodes.locus_type and b & 4 == 0 and unsup_nodes.decodeAt(cx.stream, tree.off[i], .{}) == .point) b |= 4;
                    if (td == 81) b |= 16;
                    if (td == 15) {
                        if (cx.target(@intCast(i))) |t| b |= bits[t] & 31;
                    }
                }
                if (b != bits[i]) {
                    bits[i] = b;
                    changed = true;
                }
                const p = tree.parent[i];
                if (p == Tree.no_node or p >= i or td == 16) continue;
                const cg = td == 11 and componentGroup(cx.stream, tree.off[i]);
                if (cg and tree.td[p] == 16) continue;
                const up: u8 = if (hidden) 8 else b & 8 | if (census3d(td) or cg)
                    b & 2
                else if (td == 11 or td == parametric_node or !isPrGroup(td))
                    b
                else if (b & 2 != 0)
                    (if (isGraphic(td)) 2 else b)
                else if (isGraphic(td) or td == 31)
                    b
                else
                    0;
                if (bits[p] | up != bits[p]) {
                    bits[p] |= up;
                    changed = true;
                }
            }
        }
    }

    /// Count the instance or plug-in `ci` whose target `t` draws nothing in this export, and
    /// write its `empty_target` diagnostic. The scan follows the walk. It enters graphic
    /// containers and layers, and the targets of nested instances and plug-ins. It leaves out
    /// nested definitions and containers that are not graphic objects. Every graphic node it
    /// meets, groups excepted, writes nothing, because `draws` of `t` is 0. Such a node outside
    /// a component group gets one `unsupported_graphic` diagnostic. Graphic nodes inside a
    /// component group are alternate views of the definition or plug-in. A nested target placed
    /// from inside a component group is scanned as alternate too. Each component group the scan
    /// meets gets cause `alternate_2d`, which `propagate` passes to the definitions it places.
    pub fn emptyTarget(cx: *Complete, ci: u32, t: u32) !void {
        const tree = cx.tree;
        var by_td = [_]usize{0} ** 256;
        var alt_td = [_]usize{0} ** 256;
        var graphic = false;
        var alternate = false;
        var hidden = false;
        const Root = struct { at: u32, alt: bool };
        var roots: std.ArrayList(Root) = .empty;
        defer roots.deinit(cx.gpa);
        // Per scanned root, whether it was scanned only as an alternate. A root met again outside
        // an alternate is scanned again.
        var seen: std.AutoHashMapUnmanaged(u32, bool) = .empty;
        defer seen.deinit(cx.gpa);
        try roots.append(cx.gpa, .{ .at = t, .alt = false });
        try seen.put(cx.gpa, t, false);
        while (roots.pop()) |root| {
            const r = root.at;
            var it = tree.walk(r);
            while (it.next_()) |i| {
                const td = tree.td[i];
                if (td == 16 or td == 0) {
                    it.skip();
                    continue;
                }
                if (cx.omitsHidden(i)) {
                    it.skip();
                    hidden = true;
                    continue;
                }
                var in_alt = root.alt;
                var up = tree.parent[i];
                while (up != r and !in_alt) : (up = tree.parent[up]) {
                    if (tree.td[up] == 11 and componentGroup(cx.stream, tree.off[up])) in_alt = true;
                }
                if (td == 15 or (td == parametric_node and i != r)) {
                    it.skip();
                    const nt = if (td == 15) cx.target(i) else i;
                    if (nt) |x| {
                        const g = try seen.getOrPut(cx.gpa, x);
                        if (!g.found_existing or (g.value_ptr.* and !in_alt)) {
                            g.value_ptr.* = in_alt;
                            try roots.append(cx.gpa, .{ .at = x, .alt = in_alt });
                        }
                    }
                    continue;
                }
                if (isPrGroup(td) and !isGraphic(td) and td != 31) {
                    it.skip();
                    continue;
                }
                if (td == 11 and componentGroup(cx.stream, tree.off[i])) try cx.skip(i, .alternate_2d);
                if (td == 11 or !isGraphic(td)) continue;
                if (in_alt) {
                    alt_td[td] += 1;
                    alternate = true;
                    continue;
                }
                by_td[td] += 1;
                graphic = true;
                if ((try cx.told_graphic.getOrPut(cx.gpa, i)).found_existing) continue;
                const known = unmappedDetail(td);
                // Nothing of the target is written, whether or not the type has a writer.
                var detail = if (known.len != 0) known else try std.fmt.allocPrint(cx.arena.allocator(), "td{d}: no DXF entity written", .{td});
                if (try cx.unsupportedRefusal(tree.off[i])) |why| detail = try std.fmt.allocPrint(cx.arena.allocator(), "{s}. unsupported_nodes {s}", .{ detail, why });
                try cx.diag(.unsupported_graphic, i, if (td == 9) .missing_decoder else .missing_dxf_mapping, detail);
            }
        }
        if (hidden and !graphic and !alternate) return cx.skip(t, .hidden_class);
        cx.c.empty_targets += 1;
        var d: std.Io.Writer.Allocating = .init(cx.arena.allocator());
        try d.writer.print("target {d} td{d}: ", .{ tree.off[t], tree.td[t] });
        const list: *const [256]usize = if (graphic) &by_td else &alt_td;
        try d.writer.writeAll(if (graphic) "unsupported_graphic" else if (alternate) "alternate_only" else "records_only");
        for (list, 0..) |c, td| if (c != 0) try d.writer.print(" td{d}:{d}", .{ td, c });
        try cx.diag(.empty_target, ci, if (graphic) .missing_dxf_mapping else null, d.written());
    }

    /// The precedence of a cause in `skipped`. `skip` and `spread` keep the cause with the higher
    /// rank, so the walk order and the definition order do not change the result.
    /// - A failed design route outranks an alternate route. A td15 reached from a design layer
    ///   gives the definition design reach, and check.zig rejects `alternate_2d` with design reach.
    /// - The failed design routes rank in the order that `instance` tests them:
    ///   `recursive_block`, `malformed_node`, then the `insertFields` order `nonfinite_transform`,
    ///   `degenerate_transform`, `unrepresentable_transform`.
    /// - An alternate route outranks a sheet or other layer route.
    /// - `unplaced_definition`, `no_place` and `not_walked` rank 0. `unreachedDetail` derives them
    ///   and `skipped` never holds them.
    pub fn rank(why: Unreached) u8 {
        return switch (why) {
            .unplaced_definition, .no_place, .not_walked => 0,
            .layer_not_exported => 1,
            .hidden_layer => 2,
            .hidden_class => 3,
            .plan_layer => 4,
            .alternate_2d => 5,
            .unrepresentable_transform => 6,
            .degenerate_transform => 7,
            .nonfinite_transform => 8,
            .malformed_node => 9,
            .recursive_block => 10,
        };
    }

    /// Record cause `why` for container `t` when `t` has no cause or a cause of lower `rank`.
    pub fn skip(cx: *Complete, t: u32, why: Unreached) !void {
        _ = try cx.raise(t, why);
    }

    /// `skip`, and return whether the cause of `t` changed. A key with a cause changes in place,
    /// so only a new key allocates.
    pub fn raise(cx: *Complete, t: u32, why: Unreached) !bool {
        if (cx.skipped.getPtr(t)) |v| {
            if (rank(why) <= rank(v.*)) return false;
            v.* = why;
            return true;
        }
        try cx.skipped.put(cx.gpa, t, why);
        return true;
    }

    /// The cause that a node in a component group directly in a definition takes from cause `why`
    /// of the definition. `walk` writes such a group as a 2D alternate at every placement of the
    /// definition, and the census counts its routes as `component_group`. So a design or
    /// alternate route to the definition gives the group `alternate_2d`, whatever failed on that
    /// route. A sheet route and no route keep their cause, because the definition has no design
    /// or alternate placement.
    pub fn groupCause(why: Unreached) Unreached {
        return if (rank(why) >= rank(.alternate_2d)) .alternate_2d else why;
    }

    /// Whether node `i` below definition `d` is in a component group that is a direct child of
    /// `d`. `walk` sets `alternate` for such a group alone.
    pub fn inDefinitionGroup(cx: *const Complete, d: u32, i: u32) bool {
        const tree = cx.tree;
        if (tree.td[d] != 16) return false;
        var cur = i;
        while (tree.parent[cur] != d) {
            const p = tree.parent[cur];
            if (p == Tree.no_node or p >= cur) return false;
            cur = p;
        }
        return cur != i and tree.td[cur] == 11 and componentGroup(cx.stream, tree.off[cur]);
    }

    /// Give causes to the definitions that no walk placed, after the walks.
    /// - A definition with no block that a td15 on a sheet layer or another non-design layer
    ///   places gets `layer_not_exported`. `run` walks design layers alone.
    /// - `spread` then passes each cause to the definitions with no block that a td15 below the
    ///   container places, through nested definitions.
    /// Each definition keeps the cause of highest `rank` that reaches it. The result is the same
    /// for every order of the `skipped` keys and of the definitions in the stream. A definition
    /// with a block keeps no cause from `spread` and passes none on.
    pub fn propagate(cx: *Complete) !void {
        const tree = cx.tree;
        for (tree.td, 0..) |td, i| {
            if (td != 15) continue;
            switch (censusPlace(tree, cx.stream, @intCast(i)).kind) {
                .sheet_layer, .other_layer => {},
                else => continue,
            }
            const x = cx.target(@intCast(i)) orelse continue;
            if (!cx.block_of.contains(x)) try cx.skip(x, .layer_not_exported);
        }
        var work: std.ArrayList(u32) = .empty;
        defer work.deinit(cx.gpa);
        var keys = cx.skipped.keyIterator();
        while (keys.next()) |k| try work.append(cx.gpa, k.*);
        try cx.spread(&work);
    }

    /// Pass the cause of each container on `work` to the definitions with no block that its td15s
    /// place. A td15 in a component group directly in a definition passes `groupCause` of the
    /// cause. A definition whose cause rises joins `work` again, so a stronger cause that arrives
    /// later replaces a weaker one in every definition below it. Each rise increases the `rank` of
    /// one key, and a rank has 10 values. So each key joins `work` a bounded number of times, and
    /// a reference cycle ends. `groupCause` keeps the rank order, so the result is the same for
    /// every pop order.
    pub fn spread(cx: *Complete, work: *std.ArrayList(u32)) !void {
        const tree = cx.tree;
        while (work.pop()) |k| {
            if (cx.block_of.contains(k)) continue;
            const why = cx.skipped.get(k).?;
            var it = tree.walk(k);
            while (it.next_()) |i| {
                if (tree.td[i] == 16) {
                    it.skip();
                    continue;
                }
                if (tree.td[i] != 15) continue;
                const x = cx.target(i) orelse continue;
                if (cx.block_of.contains(x)) continue;
                const pass = if (cx.inDefinitionGroup(k, i)) groupCause(why) else why;
                if (try cx.raise(x, pass)) try work.append(cx.gpa, x);
            }
        }
    }

    /// The `detail` of the `unreached` row of outer owner `i`, or of an unreached td14 image: its
    /// place, the place's offset and the cause. On a sheet layer in `cx.sheets`, `PlanWriter`
    /// walks the sheet to paper space (`not_walked`), whereas `Complete.walk` walks design layers
    /// alone and leaves out any outer 3D owner on the sheet (`layer_not_exported`).
    pub fn unreachedDetail(cx: *Complete, i: u32) ![]const u8 {
        const tree = cx.tree;
        const pl = censusPlace(tree, cx.stream, i);
        const why: Unreached = switch (pl.kind) {
            .none, .fault => .no_place,
            .other_layer => .layer_not_exported,
            .sheet_layer => if (!complete3d(tree.td[i]) and for (cx.sheets) |L| {
                if (L.node == tree.off[pl.at]) break true;
            } else false) .not_walked else .layer_not_exported,
            // The nearest container above the owner with a cause gives it. A design layer
            // inside a definition is walked only as part of the definition's block. An owner in
            // a component group of the definition takes `groupCause` of the definition's cause.
            .design_layer, .definition => w: {
                if (cx.skipped.get(i)) |y| break :w y;
                var a = tree.parent[i];
                while (a != Tree.no_node) : (a = tree.parent[a]) {
                    if (cx.skipped.get(a)) |y| break :w if (cx.inDefinitionGroup(a, i)) groupCause(y) else y;
                    if (tree.td[a] == 16) break :w if (cx.block_of.contains(a)) .not_walked else .unplaced_definition;
                }
                break :w .not_walked;
            },
        };
        const a = cx.arena.allocator();
        if (pl.at == Tree.no_node) return std.fmt.allocPrint(a, "{s}: {s}", .{ @tagName(pl.kind), @tagName(why) });
        return std.fmt.allocPrint(a, "{s} {d}: {s}", .{ @tagName(pl.kind), tree.off[pl.at], @tagName(why) });
    }

    /// The `Unreached` cause of the last diagnostic, which `insertFields` added.
    pub fn lastCause(cx: *const Complete) Unreached {
        return switch (cx.diags.items[cx.diags.items.len - 1].code) {
            .nonfinite_transform => .nonfinite_transform,
            .degenerate_transform => .degenerate_transform,
            else => .unrepresentable_transform,
        };
    }

    /// The symbol definition that the td15 instance `ci` places, by the production route:
    /// `symbolDefAddr`, then the definition offsets.
    pub fn target(cx: *const Complete, ci: u32) ?u32 {
        const da = symbolDefAddr(cx.stream, cx.ref_off, cx.ref_entries, cx.tree.off[ci]) orelse return null;
        const off = cx.def_offs.get(da) orelse return null;
        const t = cx.tree.by_off.get(off) orelse return null;
        return if (cx.tree.td[t] == 16) t else null;
    }

    pub fn diag(cx: *Complete, code: export_report.Code, i: u32, reason: ?export_report.Reason, detail: ?[]const u8) !void {
        try cx.diags.append(cx.gpa, .{ .code = code, .off = cx.tree.off[i], .td = cx.tree.td[i], .reason = reason, .detail = detail });
    }

    /// One `vw2008_unread` row per document type that `widenNodes` left unmapped, in type order.
    pub fn vw2008Rows(cx: *Complete) !void {
        var count = [_]usize{0} ** 256;
        var first = [_]usize{0} ** 256;
        var list = [_]bool{false} ** 256;
        for (cx.tree.off, cx.tree.td) |off, td| {
            if (td != main.vw2008_unread and td != main.vw2008_unread_list) continue;
            const t = cx.stream[off + 4];
            if (count[t] == 0) first[t] = off;
            count[t] += 1;
            if (td == main.vw2008_unread_list) list[t] = true;
        }
        const a = cx.arena.allocator();
        for (count) |n| cx.c.vw2008_unread += n;
        for (count, 0..) |n, t| if (n != 0) try cx.diags.append(cx.gpa, .{
            .code = .vw2008_unread,
            .off = first[t],
            .td = @intCast(t),
            .reason = .missing_dxf_mapping,
            .detail = try std.fmt.allocPrint(a, "{d} td{d} {s} not read in the Vectorworks 2008 layout{s}", .{
                n,
                t,
                if (list[t]) (if (n == 1) "list is" else "lists are") else if (n == 1) "record is" else "records are",
                if (list[t]) (if (n == 1) ", nor what it holds" else ", nor what they hold") else "",
            }),
        });
    }

    /// Whether the plan block `b` belongs to a definition or plug-in whose block in `cx` was
    /// walked and holds no entity.
    pub fn empty3d(cx: *const Complete, b: *const BlockDef, def_offs: *const std.AutoHashMap(u64, usize)) bool {
        const off = if (b.parametric) b.addr else def_offs.get(b.addr) orelse return false;
        const i = cx.tree.by_off.get(@intCast(off)) orelse return false;
        const bi = cx.block_of.get(@intCast(i)) orelse return false;
        return cx.blocks.items[bi].entities == 0 and cx.blocks.items[bi].attdefs == 0;
    }

    pub fn className(cx: *const Complete, off: usize) ?[]const u8 {
        if (off + 0x22 > cx.stream.len) return null;
        return cx.classes.get(std.mem.readInt(u16, cx.stream[off + 0x20 ..][0..2], .little));
    }

    /// The visibility of the class of the node at `off`, or null when it is not read.
    /// Whether `emit` skips node `i` for its hidden class. A layer and a definition are never
    /// skipped this way.
    pub fn omitsHidden(cx: *const Complete, i: u32) bool {
        const td = cx.tree.td[i];
        if (!cx.omit_hidden or td == 31 or td == 16) return false;
        return cx.classHidden(cx.tree.off[i]) orelse false;
    }

    /// Whether td85 `ci` follows a td95 of a hidden class among its siblings, with only td114
    /// and td76 nodes between them. The td85 is the cached body of that td95 and carries class
    /// None. In ix.spatial.156868e1946a the td95 is in Rosetta-F3-Hidden, and the reference
    /// design-layers extent leaves the body out.
    pub fn csgBodyHidden(cx: *const Complete, ci: u32) bool {
        const tree = cx.tree;
        var hidden = false;
        var sib = tree.all(tree.parent[ci]);
        while (sib.next_()) |s| {
            if (s == ci) return hidden;
            switch (tree.td[s]) {
                95 => hidden = cx.classHidden(tree.off[s]) orelse false,
                76, 114 => {},
                else => hidden = false,
            }
        }
        return false;
    }

    /// The offset of the td95 that td85 `ci` caches, as in `csgBodyHidden`.
    pub fn td95Of(cx: *const Complete, ci: u32) ?usize {
        const tree = cx.tree;
        var t95: ?usize = null;
        var sib = tree.all(tree.parent[ci]);
        while (sib.next_()) |s| {
            if (s == ci) return t95;
            switch (tree.td[s]) {
                95 => t95 = tree.off[s],
                76, 114 => {},
                else => t95 = null,
            }
        }
        return null;
    }

    /// The offset of the td85 after the td95 `ci` that caches it, as `td95Of` pairs them. The
    /// td85 writes the body. Each of 5 td95 in one symbol definition measured has its td85
    /// written as one 3DSOLID.
    pub fn td85Of(cx: *const Complete, ci: u32) ?usize {
        const tree = cx.tree;
        var s = tree.next_sibling[ci];
        while (s != Tree.no_node) : (s = tree.next_sibling[s]) switch (tree.td[s]) {
            76, 114 => {},
            boundary_rep_node => return if (cx.td95Of(s) == tree.off[ci]) tree.off[s] else null,
            else => return null,
        };
        return null;
    }

    /// The name of the nearest hidden class on node `i` or its ancestors below the design
    /// layer. In ix.spatial.6a273393b8fa the hidden class is on the td95 solid, and its td85
    /// mesh child has class `None`.
    pub fn hiddenClass(cx: *const Complete, i: u32) ?[]const u8 {
        var p = i;
        while (p != Tree.no_node and cx.tree.td[p] != 31) : (p = cx.tree.parent[p]) {
            const off = cx.tree.off[p];
            if (cx.classHidden(off) orelse false) return cx.lr.classes.get(std.mem.readInt(u16, cx.stream[off + 0x20 ..][0..2], .little));
        }
        return null;
    }

    pub fn classHidden(cx: *const Complete, off: usize) ?bool {
        if (off + 0x22 > cx.stream.len) return null;
        const ref = std.mem.readInt(u16, cx.stream[off + 0x20 ..][0..2], .little);
        const co = cx.dctx.class_record.get(ref) orelse return null;
        return classRecordHidden(cx.stream, co);
    }

    /// Add the row of node `i`. `layer` is copied, because a derived layer moves when
    /// `LayerRule.derived` grows.
    pub fn row(cx: *Complete, i: u32, kind: export_report.Kind, sc: *const CompleteScope, layer: ?[]const u8, status: export_report.Status, reason: ?export_report.Reason, detail: ?[]const u8, rep: ?[]const u8) !void {
        const off = cx.tree.off[i];
        const r = export_report.Row{
            .kind = kind,
            .off = off,
            .ref = if (off + 0x1c <= cx.stream.len) std.mem.readInt(u16, cx.stream[off + 0x1a ..][0..2], .little) else 0,
            .td = cx.tree.td[i],
            .layer = if (layer) |l| try cx.arena.allocator().dupe(u8, l) else null,
            .class = cx.className(off),
            .status = status,
            .reason = reason,
            .detail = detail,
            .representation = rep,
            .block = sc.block,
            .hidden = cx.lr.three_d or if (sc.layer) |L| L.hidden else false,
            .class_hidden = cx.classHidden(off),
            .class_up = cx.up_hidden,
        };
        if (kind == .object) try cx.owner_row.put(cx.gpa, i, cx.rows.items.len);
        try cx.rows.append(cx.gpa, r);
    }

    pub fn newBlock(cx: *Complete, root: u32, b: *BlockDef) !usize {
        const bi = try cx.appendBlock(root, b);
        try cx.block_of.put(cx.gpa, root, bi);
        return bi;
    }

    pub fn appendBlock(cx: *Complete, root: u32, b: *BlockDef) !usize {
        b.plan_mode = .full;
        b.record_handle = cx.dctx.gen.take();
        b.block_handle = cx.dctx.gen.take();
        b.end_handle = cx.dctx.gen.take();
        const bi = cx.blocks.items.len;
        try cx.blocks.append(cx.gpa, b.*);
        try cx.roots.append(cx.gpa, root);
        cx.c.blocks += 1;
        return bi;
    }

    /// The marker blocks of a `*D` block. Every reference with a `*D` block defines
    /// VW_FILLEDARROW, and VW_SLASH before it when a marker uses it. annotation.dimension.standard
    /// defines VW_FILLEDARROW alone, 1 long: `unit_arrow` when the dimension that first writes
    /// the arrow block stores the arrow standard.
    pub fn markerBlocks(cx: *Complete, ci: u32, slash: bool, unit_arrow: bool) !void {
        for ([_][]const u8{ "VW_SLASH", "VW_FILLEDARROW" }, &cx.marker_blocks, [_]bool{ slash, true }) |name, *done, want| {
            if (done.* or !want) continue;
            done.* = true;
            var b = BlockDef{ .addr = cx.tree.off[ci], .container = true };
            @memcpy(b.name_buf[0..name.len], name);
            b.name_len = name.len;
            b.base_len = name.len;
            const bi = try cx.appendBlock(ci, &b);
            var body: std.Io.Writer.Allocating = .init(cx.gpa);
            defer body.deinit();
            if (std.mem.eql(u8, name, "VW_FILLEDARROW") and unit_arrow) cx.arrow_body = 1;
            try writeMarkerBody(&body.writer, name, cx.arrow_body, cx.dctx.gen, cx.blocks.items[bi].record_handle);
            try cx.group_bodies.put(cx.gpa, bi, try body.toOwnedSlice());
        }
    }

    pub fn definitionBlock(cx: *Complete, t: u32) !usize {
        if (cx.block_of.get(t)) |bi| return bi;
        const off = cx.tree.off[t];
        const da = addrOf(cx.stream, cx.ref_off, cx.ref_entries, off) orelse off;
        var b = BlockDef{ .addr = da };
        blockName(cx.blocks.items, cx.plan_blocks, cx.name_table, cx.stream, off, da, &b);
        cx.hybridName(t, &b);
        return cx.newBlock(t, &b);
    }

    /// Whether td11 group `i` on a design layer becomes a block with one INSERT at the origin.
    /// The block holds the 2D and the 3D of the group: container.group.asym writes block
    /// `group-a` with its 3DSOLID. A group whose every child has a class that `omit_hidden`
    /// leaves out writes nothing, as in the top-plan reference of
    /// container.group.hidden_class_member_visible. A group that holds a symbol instance or a
    /// plug-in with both a 2D and a 3D view stays on the layer walk, because only `PlanWriter`
    /// writes the plan INSERT of that view. The crop of an
    /// image stays on the layer walk, as `imageCrop` finds it. In match mode a td11 inside such
    /// a group qualifies too. Vectorworks writes it as its own block, placed by an INSERT in the
    /// block of the outer group.
    pub fn groupBlock(cx: *const Complete, i: u32) bool {
        const tree = cx.tree;
        if (tree.td[i] != 11) return false;
        const p = tree.parent[i];
        if (p == Tree.no_node) return false;
        if (tree.td[p] != 31 and !(tree.td[p] == 11 and cx.omit_hidden_layers and cx.groupBlock(p))) return false;
        return cx.groupContent(i, false);
    }

    /// Whether td63 dimension `i` on a design layer becomes a `*D` block with a DIMENSION, as
    /// in the match and default references of annotation.dimension.linear. The block holds the
    /// children.
    pub fn dimensionBlock(cx: *const Complete, i: u32) bool {
        const tree = cx.tree;
        if (tree.td[i] != 63 or cx.draws[i] & 15 == 0) return false;
        const p = tree.parent[i];
        if (p == Tree.no_node or tree.td[p] != 31) return false;
        const off = tree.off[i];
        const kind = dimensionKind(cx.stream, .{ .owner = 0, .off = off, .td = 63, .size = std.mem.readInt(u32, cx.stream[off..][0..4], .little) }) orelse return false;
        if (kind == .angular) return angularDimension(cx.stream, tree, i, cx.k) != null;
        return kind != .linear or horizontalDimension(cx.stream, tree, i);
    }

    /// Whether linear td63 `i` holds a td2 line from x1 to x2 at y1 + offset, the dimension
    /// line that `writeDimension` writes. The direction field of the record is not decoded.
    pub fn horizontalDimension(stream: []const u8, tree: *const Tree, i: u32) bool {
        const off = tree.off[i];
        const x1 = coord(stream, off + 166);
        const x2 = coord(stream, off + 182);
        const y = coord(stream, off + 158) + coord(stream, off + 190);
        const near = sameCoord;
        var it = tree.walk(i);
        while (it.next_()) |c| {
            if (tree.td[c] != 2) continue;
            const o = tree.off[c];
            const ax = coord(stream, o + 112);
            const bx = coord(stream, o + 128);
            if (!near(coord(stream, o + 104), y) or !near(coord(stream, o + 120), y)) continue;
            if ((near(ax, x1) and near(bx, x2)) or (near(ax, x2) and near(bx, x1))) return true;
        }
        return false;
    }

    /// Whether the body of td11 group `i` can be a block: it is no image crop, it draws a child,
    /// and it holds no symbol or plug-in with both a 2D and a 3D view unless `hybrid` is set.
    /// Inside a block the walk writes the INSERT of such a view itself: a symbol inside such a
    /// group is placed by the reference in the Group block.
    pub fn groupContent(cx: *const Complete, i: u32, hybrid: bool) bool {
        const tree = cx.tree;
        if (imageCrop(tree, i)) return false;
        var drawn = false;
        var it = tree.children(i);
        while (it.next_()) |c| {
            if (tree.td[c] != 0 and !cx.omitsHidden(c)) drawn = true;
        }
        if (!drawn) return false;
        if (hybrid) return true;
        var w = tree.walk(i);
        while (w.next_()) |c| {
            const t = switch (tree.td[c]) {
                15 => cx.target(c),
                parametric_node => c,
                else => continue,
            };
            w.skip();
            if (t) |x| if (cx.kindOf(x) == 3) return false;
        }
        return true;
    }

    /// Whether td11 `i` is the crop of a td14 image: the sibling before it, td76 skipped, is a
    /// td14, and its body is one 2D leaf beside td76 nodes. Vectorworks writes the leaf flat on the layer beside the
    /// IMAGE, as annotation.bitmap.rotated_cropped writes the td6 oval of td11 178323 after td14
    /// 174727. Sheet layers can hold such pairs with a td3 rectangle.
    pub fn imageCrop(tree: *const Tree, i: u32) bool {
        var prev: ?u32 = null;
        var it = tree.children(tree.parent[i]);
        while (it.next_()) |c| {
            if (c == i) break;
            if (tree.td[c] != 76) prev = c;
        }
        const img = prev orelse return false;
        if (tree.td[img] != 14) return false;
        var n: usize = 0;
        var body = tree.children(i);
        while (body.next_()) |c| {
            if (tree.td[c] == 0 or tree.td[c] == 76) continue;
            if (!draws2d(tree.td[c]) or tree.first_child[c] != Tree.no_node) return false;
            n += 1;
        }
        return n == 1;
    }

    /// The INSERT of a group of a hidden class goes on the off layer `<layer> (hidden)`, as the
    /// members of the group do on the layer walk.
    pub fn group(cx: *Complete, w: anytype, sc: *const CompleteScope, ci: u32, e: Edge, hide: bool, hybrid: bool) !void {
        const layer_hidden = if (sc.layer) |l| l.hidden else false;
        const bi = cx.block_of.get(ci) orelse try cx.groupBody(ci, sc.layer, layer_hidden, hide, hybrid) orelse return;
        if (cx.uninserted.contains(bi)) return;
        const pl = turnedPlacement(sc, .{ .parent = null, .child = 0, .m = .{ 1, 0, 0, 0, 1, 0, 0, 0, 1 }, .t = .{ 0, 0, 0 }, .k = cx.k });
        const f = try cx.insertFields(pl, ci) orelse return cx.skip(ci, cx.lastCause());
        const hidden_class = if (hide and cx.freeze_hidden) cx.hiddenClass(ci) else null;
        cx.lr.off = (hide and hidden_class == null) or layer_hidden;
        cx.lr.freeze = hidden_class != null and !cx.lr.off;
        cx.lr.freeze_class = hidden_class;
        defer cx.lr.off = false;
        defer cx.lr.freeze = false;
        defer cx.lr.freeze_class = null;
        const ins_bbox = cx.ins_bbox;
        try cx.insert(w, sc, ci, e, f, pl, bi, if (cx.tree.td[ci] == 11 and groupOwnsRecords(cx.tree, ci)) ci else null);
        if (cx.lr.off) cx.ins_bbox = ins_bbox;
    }

    /// Layer link `ci` writes 2 INSERTs at the origin on its own layer. Vectorworks names the
    /// blocks '<linked layer> (3D)', which is empty, and '<linked layer> (3D)-1', which holds the
    /// 3D of the linked layer (container.layer_link.design). The u32 at `+0xEC` of the link is
    /// the reference number of the linked layer, the u16 at `+0x1a` of its td31.
    pub fn layerLink(cx: *Complete, w: anytype, sc: *const CompleteScope, ci: u32, e: Edge) !void {
        const off = cx.tree.off[ci];
        const linked = if (e.size >= 0xEC + 4) linkedLayer(cx.stream, cx.layers, std.mem.readInt(u32, cx.stream[off + 0xEC ..][0..4], .little)) else null;
        const L = linked orelse {
            cx.c.metadata += 1;
            return;
        };
        const lt = cx.tree.by_off.get(L.node) orelse {
            cx.c.metadata += 1;
            return;
        };
        const empty = cx.block_of.get(ci) orelse blk: {
            var b = BlockDef{ .addr = off, .container = true };
            cx.layerBlockName(L, &b);
            const bi = try cx.newBlock(ci, &b);
            try cx.group_bodies.put(cx.gpa, bi, &.{});
            break :blk bi;
        };
        const full = cx.block_of.get(lt) orelse blk: {
            var b = BlockDef{ .addr = L.node, .container = true };
            cx.layerBlockName(L, &b);
            const bi = try cx.newBlock(lt, &b);
            try cx.link_blocks.put(cx.gpa, bi, {});
            break :blk bi;
        };
        const pl = turnedPlacement(sc, .{ .parent = null, .child = 0, .m = .{ 1, 0, 0, 0, 1, 0, 0, 0, 1 }, .t = .{ 0, 0, 0 }, .k = cx.k });
        const f = try cx.insertFields(pl, ci) orelse return cx.skip(ci, cx.lastCause());
        try cx.insert(w, sc, ci, e, f, pl, empty, null);
        try cx.insert(w, sc, ci, e, f, pl, full, null);
    }

    /// Worksheet image td56 `ci` writes a WIPEOUT and an INSERT at the origin of block
    /// `<td56 name>`, as annotation.worksheet.formula writes block `ws-image-a`. The block holds
    /// the same WIPEOUT, the border as a POLYLINE and the cell grid as LINEs, row by row. Each
    /// cell writes its top in the first row, its left in the first column, then its bottom and
    /// its right. The td56 box is at `+104`: top, left, bottom, right. The u32 at `+0x8C` is the
    /// reference of the td18 worksheet. In the td18 the u16 at `+150` is the column count, and
    /// the u16s at `+158` and `+160` are the row height and the column width in points. Every
    /// column of both rosetta worksheets has that width. The cell text is not written.
    pub fn worksheet(cx: *Complete, w: anytype, sc: *const CompleteScope, ci: u32, e: Edge) !Leaf {
        const stream = cx.stream;
        const tree = cx.tree;
        if (e.size < 0x90) return .unmapped;
        const ws = tree.by_ref.get(std.mem.readInt(u32, stream[e.off + 0x8C ..][0..4], .little)) orelse return .unmapped;
        const wo = tree.off[ws];
        if (tree.td[ws] != 18 or wo + 162 > stream.len) return .unmapped;
        const cols = std.mem.readInt(u16, stream[wo + 150 ..][0..2], .little);
        const row_pt: f64 = @floatFromInt(std.mem.readInt(u16, stream[wo + 158 ..][0..2], .little));
        const col_pt: f64 = @floatFromInt(std.mem.readInt(u16, stream[wo + 160 ..][0..2], .little));
        const k = cx.k;
        const top = coord(stream, e.off + 104) * k;
        const left = coord(stream, e.off + 112) * k;
        const bottom = coord(stream, e.off + 120) * k;
        const right = coord(stream, e.off + 128) * k;
        if (cols == 0 or !(row_pt > 0 and col_pt > 0 and right > left and top > bottom)) return .unmapped;
        const cw = (right - left) / @as(f64, @floatFromInt(cols));
        const rows_f = @round((top - bottom) / (cw * row_pt / col_pt));
        if (!(rows_f >= 1 and rows_f <= 4096)) return .unmapped;
        const rows: usize = @intFromFloat(rows_f);
        if (rows * cols > 1 << 20) return .unmapped;
        const rh = (top - bottom) / rows_f;
        const L = sc.layer.?;
        const T = try cx.lr.target(cx.gpa, stream, e, L);
        const ctx = cx.dctx;
        const lw = nodeLineweight(stream, e, ctx.class_record);
        const pen = nodePen(stream, e, ctx.class_record);
        const match = cx.omit_hidden_layers;
        const box = [_]Pt{ .{ .x = left, .y = top }, .{ .x = right, .y = top }, .{ .x = right, .y = bottom }, .{ .x = left, .y = bottom }, .{ .x = left, .y = top } };
        const bi = cx.block_of.get(ci) orelse blk: {
            var b = BlockDef{ .addr = e.off, .container = true };
            blockName(cx.blocks.items, cx.plan_blocks, cx.name_table, stream, e.off, e.off, &b);
            const bi = try cx.newBlock(ci, &b);
            const owner = cx.blocks.items[bi].record_handle;
            const layer = if (cx.lr.by_class) T.name() else "0";
            var body: std.Io.Writer.Allocating = .init(cx.gpa);
            defer body.deinit();
            const bw = &body.writer;
            _ = try emitWipeout(bw, layer, lw, &box, .{ .v = 0 }, ctx.gen, owner);
            var nn: usize = 0;
            try writePolyline(bw, layer, lw, pen, match, box[0..4], 1 | linetype_gen, .{ .v = 0 }, ctx.gen, &nn, owner);
            for (0..rows) |r| {
                const y0 = top - @as(f64, @floatFromInt(r)) * rh;
                const y1 = if (r + 1 == rows) bottom else top - @as(f64, @floatFromInt(r + 1)) * rh;
                for (0..cols) |c| {
                    const x0 = left + @as(f64, @floatFromInt(c)) * cw;
                    const x1 = if (c + 1 == cols) right else left + @as(f64, @floatFromInt(c + 1)) * cw;
                    if (r == 0) try writeGridLine(bw, layer, lw, pen, match, .{ x0, y0, x1, y0 }, ctx.gen, owner);
                    if (c == 0) try writeGridLine(bw, layer, lw, pen, match, .{ x0, y0, x0, y1 }, ctx.gen, owner);
                    try writeGridLine(bw, layer, lw, pen, match, .{ x0, y1, x1, y1 }, ctx.gen, owner);
                    try writeGridLine(bw, layer, lw, pen, match, .{ x1, y0, x1, y1 }, ctx.gen, owner);
                }
            }
            try cx.group_bodies.put(cx.gpa, bi, try body.toOwnedSlice());
            break :blk bi;
        };
        const pl = turnedPlacement(sc, .{ .parent = null, .child = 0, .m = .{ 1, 0, 0, 0, 1, 0, 0, 0, 1 }, .t = .{ 0, 0, 0 }, .k = k });
        const f = try cx.insertFields(pl, ci) orelse {
            try cx.skip(ci, cx.lastCause());
            return .written;
        };
        if (try emitWipeout(w, T.name(), lw, &box, .{ .v = 0 }, ctx.gen, H_BR_MODEL)) {
            ctx.masked.* += 1;
            cx.c.entities += 1;
        }
        // Vectorworks leaves the worksheet image out of $EXTMIN/$EXTMAX
        // (annotation.worksheet.formula, annotation.worksheet.database).
        const bbox = cx.bbox;
        const ins_bbox = cx.ins_bbox;
        try cx.insert(w, sc, ci, e, f, pl, bi, null);
        cx.bbox = bbox;
        cx.ins_bbox = ins_bbox;
        return .written;
    }

    pub fn writeGridLine(w: anytype, layer: []const u8, lw: i16, pen: ?Pen, match: bool, l: [4]f64, gen: *HandleGen, owner: u32) !void {
        try w.print("0\nLINE\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\n{s}\n", .{ gen.take(), owner, layer });
        try writeStyle(w, lw, pen, match);
        try w.print("100\nAcDbLine\n10\n{d:.6}\n20\n{d:.6}\n30\n0.0\n11\n{d:.6}\n21\n{d:.6}\n31\n0.0\n", .{ l[0], l[1], l[2], l[3] });
    }

    pub fn layerBlockName(cx: *const Complete, L: *const DxfLayer, b: *BlockDef) void {
        const n = utf8Prefix(L.name(), b.name_buf.len - 13, std.math.maxInt(usize));
        @memcpy(b.name_buf[0..n], L.name()[0..n]);
        b.name_len = n;
        b.base_len = n;
        threeDName(cx.blocks.items, cx.plan_blocks, b);
    }

    /// Create the block of group `ci` and walk its body. Return the block that takes an INSERT,
    /// or null. The writer declines some leaves only in `emit`, such as a zero-length line. A body
    /// that writes no entity drops its block. Its rows then take the hidden state of the layer
    /// walk, `layer_hidden` and `class_hidden`, which an INSERT would have given them. A visible
    /// body with an omitted row of a visible class keeps its block and INSERT, as Vectorworks
    /// writes block 'nurbs-revolved' of nurbs.surface.revolved, whose td113 and td111 surfaces
    /// are omitted. The walk runs inside the layer walk, so it keeps the layer walk's frames and
    /// scope state.
    pub fn groupBody(cx: *Complete, ci: u32, layer: ?*DxfLayer, layer_hidden: bool, class_hidden: bool, hybrid: bool) anyerror!?usize {
        const off = cx.tree.off[ci];
        var b = BlockDef{ .addr = off, .container = true };
        blockName(cx.blocks.items, cx.plan_blocks, cx.name_table, cx.stream, off, off, &b);
        if (cx.tree.td[ci] == 63) {
            cx.dims += 1;
            b.name_len = (std.fmt.bufPrint(&b.name_buf, "*D{d}", .{cx.dims}) catch unreachable).len;
        } else if (cx.omit_hidden_layers and std.mem.startsWith(u8, b.name_buf[0..b.name_len], "VW_BLOCK_")) groupPlaceholder(&b, ci);
        const bi = try cx.newBlock(ci, &b);
        const frames = try cx.gpa.dupe(CompleteFrame, cx.frames.items);
        defer cx.gpa.free(frames);
        const d = cx.dctx;
        const saved = .{ d.bbox, d.box3, d.ext, d.cur_block, d.layer, cx.up_hidden };
        // Vectorworks writes the 2D of a group that a design layer holds through groups only at
        // the layer elevation in match mode, as it writes the layer's own 2D (`model2d`).
        const plan_z = d.plan_z;
        defer d.plan_z = plan_z;
        d.plan_z = if (cx.omit_hidden_layers) groupLayerZ(cx.tree, cx.layers, off, cx.k) else 0;
        var bbox = cx.blocks.items[bi].bbox;
        var box3 = cx.blocks.items[bi].box3;
        d.bbox = &bbox;
        d.box3 = &box3;
        d.ext = cx.ext;
        d.cur_block = bi;
        d.layer = "0";
        const lo = cx.ext.?.prims.items.len;
        const entities = cx.c.entities;
        const rows = cx.rows.items.len;
        var held: std.Io.Writer.Allocating = .init(cx.gpa);
        defer held.deinit();
        const sc = CompleteScope{ .block = bi, .root = ci, .owner = cx.blocks.items[bi].record_handle };
        const dim_ends = cx.dim_ends;
        defer cx.dim_ends = dim_ends;
        const dim_layer = cx.dim_layer;
        defer cx.dim_layer = dim_layer;
        if (cx.tree.td[ci] == 63) cx.dim_layer = layer;
        const kind = if (cx.tree.td[ci] == 63) dimensionKind(cx.stream, .{ .owner = 0, .off = off, .td = 63, .size = std.mem.readInt(u32, cx.stream[off..][0..4], .little) }) else null;
        cx.dim_ends = if (kind == .linear and horizontalDimension(cx.stream, cx.tree, ci))
            dimensionEnds(cx.stream, off, cx.layer_scale)
        else if (kind == .radial or kind == .diameter)
            radialEnds(cx.stream, off, cx.layer_scale)
        else
            null;
        try cx.walk(&held.writer, &sc, hybrid);
        // An angular dimension draws its measured arc whatever the walk wrote: its stored arcs are
        // left out (`dimension_arc`).
        const arc = if (kind == .angular) angularDimension(cx.stream, cx.tree, ci, cx.k) else null;
        if (cx.tree.td[ci] == 63 and (cx.c.entities != entities or arc != null)) {
            // The stored marker decides VW_SLASH: a radial td63 of marker 1 draws VW_FILLEDARROW,
            // and its reference defines both blocks.
            const slash = if (cx.dim_ends != null or arc != null) if (dimensionMarker(cx.stream, off)) |m| std.mem.eql(u8, m.name, "VW_SLASH") else false else false;
            const unit_arrow = if (dimensionMarker(cx.stream, off)) |m| std.mem.eql(u8, m.name, "VW_FILLEDARROW") else false;
            try cx.markerBlocks(ci, slash, unit_arrow);
            if (cx.dim_ends) |de| {
                const C = try cx.dimTarget(off, pluginAbove(cx.tree, ci));
                const markers: u32 = if (de.radial) 1 else 2;
                if (C) |c| c.written += markers;
                try writeDimensionMarkers(&held.writer, de, if (C) |c| c.name() else "0", cx.k, cx.arrow_body, d.gen, sc.owner);
                cx.c.entities += markers;
            } else if (arc) |a| {
                const dim_edge = Edge{ .owner = 0, .off = off, .td = 63, .size = std.mem.readInt(u32, cx.stream[off..][0..4], .little) };
                const AC = try cx.dimTarget(off, pluginAbove(cx.tree, ci));
                if (AC) |c| c.written += 1;
                try writeAngularArc(&held.writer, a, if (AC) |c| c.name() else "0", nodeLineweight(cx.stream, dim_edge, cx.dctx.class_record), d.gen, sc.owner);
                arcBbox(&bbox, .{ .cx = a.v[0], .cy = a.v[1], .r = a.r, .start = @mod(a.start, 360.0), .end = @mod(a.start + a.sweep, 360.0), .full = false });
                cx.c.entities += 1;
                if (dimensionMarker(cx.stream, off) != null and cx.layer_scale > 0 and std.math.isFinite(cx.layer_scale)) {
                    const C = try cx.dimTarget(off, pluginAbove(cx.tree, ci));
                    if (C) |c| c.written += 2;
                    try writeAngularMarkers(&held.writer, a, arrowScale(3.175 * cx.layer_scale * cx.k, cx.arrow_body), if (C) |c| c.name() else "0", d.gen, sc.owner);
                    cx.c.entities += 2;
                }
            }
            const n = try writeDefpoints(&held.writer, cx.stream, cx.tree, off, cx.k, d.gen, sc.owner, &bbox, cx.ext, &cx.defpoint_bbox);
            cx.c.entities += n;
            cx.defpoints += n;
        }
        d.bbox, d.box3, d.ext, d.cur_block, d.layer, cx.up_hidden = saved;
        cx.frames.clearRetainingCapacity();
        try cx.frames.appendSlice(cx.gpa, frames);
        const omitted = !layer_hidden and !class_hidden and for (cx.rows.items[rows..]) |r| {
            if (r.block == bi and r.status == .omitted and r.class_hidden != true and !r.class_up) break true;
        } else false;
        const empty = cx.c.entities == entities and !omitted;
        if (empty and bi + 1 == cx.blocks.items.len) {
            _ = cx.blocks.pop();
            _ = cx.roots.pop();
            _ = cx.block_of.remove(ci);
            cx.c.blocks -= 1;
            for (cx.rows.items[rows..]) |*r| if (r.block == bi) {
                r.block = null;
                r.hidden = r.hidden or layer_hidden;
                r.class_up = r.class_up or class_hidden;
            };
            return null;
        }
        const B = &cx.blocks.items[bi];
        B.bbox = bbox;
        B.box3 = box3;
        B.ext_lo = lo;
        B.ext_hi = cx.ext.?.prims.items.len;
        try cx.group_bodies.put(cx.gpa, bi, if (empty) &.{} else try held.toOwnedSlice());
        if (empty) try cx.uninserted.put(cx.gpa, bi, {});
        return if (empty) null else bi;
    }

    /// `LayerRule.blockTarget` of the node at `off`, and in a `*D` block without
    /// --classes-as-layers the dimension's design layer for a node of a class other than None.
    /// The design-layers and top-plan references of annotation.dimension.linear and associative
    /// write the content of the *D block on 'Design Layer-1', where the all-content references
    /// write it on the class layer 'Dimension'.
    pub fn dimTarget(cx: *Complete, off: usize, above: ?usize) !?*DxfLayer {
        if (try cx.lr.blockTarget(cx.gpa, cx.stream, off, above)) |C| return C;
        const L = cx.dim_layer orelse return null;
        if (cx.lr.by_class) return null;
        const cn = cx.lr.classAt(cx.stream, off) orelse return null;
        return if (std.ascii.eqlIgnoreCase(cn, "None")) null else L;
    }

    pub fn pluginBlock(cx: *Complete, ci: u32) !usize {
        if (cx.block_of.get(ci)) |bi| return bi;
        const off = cx.tree.off[ci];
        var b = BlockDef{ .addr = off, .container = true, .parametric = true };
        blockName(cx.blocks.items, cx.plan_blocks, cx.name_table, cx.stream, off, off, &b);
        typeNameBlock(cx.blocks.items, cx.plan_blocks, cx.stream, cx.tree, cx.dctx.formats, ci, &b);
        cx.hybridName(ci, &b);
        return cx.newBlock(ci, &b);
    }

    /// The block of a definition or plug-in that draws 2D and 3D holds its 3D only, and
    /// Vectorworks names it '<name> (3D)', beside its plan block '<name> (2D)'. Both modes name
    /// it so. The test is whether the object draws both, not `has3d`: an object that draws 3D
    /// only keeps its plain name, as the 128 3D-only symbols and plug-ins of the rosetta
    /// references do. The plan block name asks `has3d` instead; see the
    /// `planBlockName` loop of the complete export.
    pub fn hybridName(cx: *const Complete, t: u32, b: *BlockDef) void {
        if (cx.draws[t] & 3 == 3 or cx.point_3d.contains(t)) threeDName(cx.blocks.items, cx.plan_blocks, b);
    }

    /// Placement `pl` of scope `sc` in world coordinates. The view of a turned layer places a
    /// layer point p at `p M + t`. A reference writes each model-space INSERT of its turned
    /// layers at that world placement, on layer 0.
    pub fn turnedPlacement(sc: *const CompleteScope, pl: Placement) Placement {
        if (!sc.turned) return pl;
        const v = sc.layer.?.view.?;
        var q = pl;
        for (0..3) |j| {
            for (0..3) |i| q.m[3 * i + j] = pl.m[3 * i] * v[j] + pl.m[3 * i + 1] * v[3 + j] + pl.m[3 * i + 2] * v[6 + j];
            q.t[j] = v[9 + j] + pl.t[0] * v[j] + pl.t[1] * v[3 + j] + pl.t[2] * v[6 + j];
        }
        return q;
    }

    /// The INSERT fields of `pl`, or null with a diagnostic on node `i`.
    pub fn insertFields(cx: *Complete, pl: Placement, i: u32) !?FullPlacement {
        var why: PlanDecline = undefined;
        if (decomposeFull(pl.m, .{ pl.t[0] * pl.k, pl.t[1] * pl.k, pl.t[2] * pl.k }, &why)) |f| return f;
        const code: export_report.Code = switch (why) {
            .nonfinite_matrix, .nonfinite_translation => .nonfinite_transform,
            .singular => .degenerate_transform,
            else => .unrepresentable_transform,
        };
        try cx.diag(code, i, .missing_placement, @tagName(why));
        return null;
    }

    /// Write the INSERT of block `bi` at `pl` for node `i` in scope `sc`, with the attribute
    /// records of definition `def` when it has them.
    pub fn insert(cx: *Complete, w: anytype, sc: *const CompleteScope, i: u32, e: Edge, f_in: FullPlacement, pl_in: Placement, bi: usize, def: ?u32) !void {
        var pl = pl_in;
        const f = if (sc.turned or f_in.s[1] < 0) turnedFields(f_in) else f_in;
        const ctx = cx.dctx;
        var recs = if (def) |d|
            try attributeRecords(cx.gpa, cx.stream, cx.tree, ctx.formats, d, i, ctx.att_missing_format, true)
        else
            std.ArrayList(u32).empty;
        defer recs.deinit(cx.gpa);
        // In a block, the default leaves out the ATTRIBs of a 3D copy whose plan twin carries them:
        // an instance `PlanWriter` wrote in the plan block of the same root, of the same
        // definition, with the same instance bytes past +104 and the same record bytes (`recordsKey`).
        if (recs.items.len != 0 and sc.layer == null and !cx.omit_hidden_layers) if (cx.plan_attrib_keys) |m| {
            if (m.contains(recordsKey(cx.stream, cx.tree, sc.root, def.?, e.off, recs.items))) recs.clearRetainingCapacity();
        };
        const T = if (sc.layer) |L| try cx.lr.target(cx.gpa, cx.stream, e, L) else null;
        // In match mode the INSERT of a group inside a block is written untagged, so it takes
        // the group's class layer here (`PlanWriter.tagBody` gives the others theirs).
        const G = if (T == null and !sc.turned and cx.omit_hidden_layers and cx.tree.td[i] == 11) try cx.lr.blockTarget(cx.gpa, cx.stream, e.off, pluginAbove(cx.tree, i)) else null;
        if (G) |g| g.written += 1;
        const lname = if (sc.turned) "0" else if (T) |t| t.name() else if (G) |g| g.name() else "0";
        const B = &cx.blocks.items[bi];
        const h = if (cx.tree.td[i] == 63)
            try writeDimension(w, cx.stream, cx.tree, e.off, B.name(), cx.k, lname, ctx.gen, sc.owner)
        else
            try writeInsertFull(w, f, B.name(), lname, ctx.gen, recs.items.len != 0, sc.owner);
        if (recs.items.len != 0) {
            const k = cx.k;
            const at = attribOcsPoint(cx.stream, cx.tree, def, f, k);
            try writeAttribs(w, cx.stream, cx.tree, recs.items, ctx.formats, h, if (cx.lr.by_class) lname else "0", at[0], at[1], at[2], attrib_height_mm * k, ctx.gen, ctx.att_stats);
            try writeSeqend(w, lname, h, ctx.gen);
            ctx.att_instances.* += 1;
            _ = try cx.attdef_of.getOrPutValue(cx.gpa, bi, .{ def.?, i });
        }
        pl.parent = sc.block;
        pl.child = bi;
        try cx.placements.append(cx.gpa, pl);
        try cx.place_layer_hidden.append(cx.gpa, cx.lr.three_d or if (sc.layer) |L| L.hidden else false);
        try cx.place_class_hidden.append(cx.gpa, cx.up_hidden or (cx.classHidden(e.off) orelse false));
        try cx.place_off.append(cx.gpa, cx.lr.off);
        cx.blocks.items[bi].placed += 1;
        if (T) |t| {
            cx.lr.wrote(t, sc.layer.?, e.td);
            bboxGrow(&cx.ins_bbox, f.ins[0], f.ins[1]);
        }
        if (cx.tree.td[i] != 63) cx.c.inserts += 1;
        cx.c.entities += 1;
    }

    /// Whether node `t` holds a light alone: no 2D, no 3D and no POINT. `PlanWriter` writes no
    /// plan block for such a definition: the reference holds the light symbol's block and no
    /// '(2D)' block.
    pub fn lightOnly(cx: *const Complete, t: u32) bool {
        return cx.draws[t] & 23 == 16;
    }

    pub fn instance(cx: *Complete, w: anytype, fr: CompleteFrame, sc: *const CompleteScope, ci: u32, e: Edge) !void {
        if (fr.alternate) {
            cx.c.alternate_2d += 1;
            if (cx.target(ci)) |t| try cx.skip(t, .alternate_2d);
            return;
        }
        const t = cx.target(ci) orelse {
            const by_ref = instanceTarget(cx.tree, cx.stream, ci) != null;
            try cx.diag(.missing_ref, ci, null, if (by_ref) "name_only" else "unresolved");
            return;
        };
        const tree = cx.tree;
        var holder = tree.parent[ci];
        while (holder != Tree.no_node and tree.td[holder] != 16) holder = tree.parent[holder];
        if (holder != Tree.no_node) {
            const scc = tree.scc;
            if (t == holder or (scc.len != 0 and scc[t] != Tree.no_node and scc[t] == scc[holder])) {
                try cx.diag(.recursive_block, ci, null, null);
                return cx.skip(t, .recursive_block);
            }
        }
        // `omit_hidden` leaves out every 3D node of `t`. Vectorworks draws the 2D component of a
        // hybrid symbol in Top/Plan alone, where `PlanWriter` writes it.
        if (containerKind(tree, t) & 2 != 0 and cx.draws[t] & 10 == 8) return cx.skip(t, .hidden_class);
        const kind = cx.kindOf(t);
        if (kind == 0 and cx.draws[t] & 20 == 0) return cx.emptyTarget(ci, t);
        if (fr.hybrid and kind & 2 == 0 and cx.draws[t] & 16 == 0) {
            cx.c.alternate_2d += 1;
            return cx.skip(t, .alternate_2d);
        }
        if (e.size < 246) {
            try cx.diag(.malformed_node, ci, .missing_placement, "size");
            return cx.skip(t, .malformed_node);
        }
        var invalid: usize = 0;
        const pl = turnedPlacement(sc, symbolPlacement(cx.stream, cx.plane_table, e.off, cx.k, &invalid));
        if (invalid != 0) try cx.diag(.invalid_scale, ci, null, null);
        const f = try cx.insertFields(pl, ci) orelse return cx.skip(t, cx.lastCause());
        const bi = try cx.definitionBlock(t);
        // On a Top/Plan layer the ATTRIBs go with the plan INSERT that `PlanWriter` writes. In a
        // block, the default leaves them out where `PlanWriter` has written them on this instance
        // in its plan block, so the plan form alone holds them, as the reference does.
        const plan_attribs = (sc.plan and cx.lr.three_d) or (sc.layer == null and !cx.omit_hidden_layers and
            if (cx.plan_attrib_nodes) |m| m.contains(e.off) else false);
        try cx.insert(w, sc, ci, e, f, pl, bi, if (plan_attribs) null else t);
    }

    pub fn plugin(cx: *Complete, w: anytype, fr: CompleteFrame, sc: *const CompleteScope, ci: u32, e: Edge) !void {
        if (fr.alternate) {
            cx.c.alternate_2d += 1;
            return cx.skip(ci, .alternate_2d);
        }
        const kind = cx.kindOf(ci);
        if (kind == 0 and cx.draws[ci] & 4 == 0) {
            // `PlanWriter` writes the leader block of a Callout on a Top/Plan layer it reaches.
            if (sc.plan and calloutLeader(cx.stream, cx.tree, cx.dctx.formats, e, cx.k) != null and cx.planWrote(sc, e)) return;
            return cx.emptyTarget(ci, ci);
        }
        // The reference keeps each plug-in of a turned layer, such as section-elevation lines,
        // which draw 2D only.
        if (fr.hybrid and kind & 2 == 0 and !sc.turned) {
            cx.c.alternate_2d += 1;
            return cx.skip(ci, .alternate_2d);
        }
        if (sc.turned and cx.draws[ci] & 7 == 5) try cx.point_3d.put(cx.gpa, ci, {});
        if (e.size < 336) {
            try cx.diag(.malformed_node, ci, .missing_placement, "size");
            return cx.skip(ci, .malformed_node);
        }
        // A section-elevation line draws 2D only, and its reference INSERT keeps the plan
        // point. A stake draws 2D and a td9 point, and its reference INSERT is turned.
        const plan = placementOf(cx.stream, e.off + 240, e.off + 312, cx.k);
        const pl = if (kind & 2 != 0 or cx.draws[ci] & 4 != 0) turnedPlacement(sc, plan) else plan;
        const f = try cx.insertFields(pl, ci) orelse return cx.skip(ci, cx.lastCause());
        const bi = try cx.pluginBlock(ci);
        try cx.insert(w, sc, ci, e, f, pl, bi, if (sc.plan and cx.lr.three_d) null else ci);
    }

    /// Point the definition-walk writers at scope `sc`. A model-space entity goes on layer `T`.
    pub fn aim(cx: *Complete, sc: *const CompleteScope, T: ?*DxfLayer) void {
        cx.dctx.turn = null;
        if (sc.turned) {
            var v = sc.layer.?.view.?;
            for (v[9..]) |*x| x.* *= cx.k;
            cx.dctx.turn = v;
        }
        if (sc.layer != null) {
            cx.dctx.layer = if (T != null and !sc.turned) T.?.name() else "0";
            cx.dctx.bbox = &cx.bbox;
            // The match header z counts no object of a hidden design layer. The default export's extent
            // run keeps hidden layers. container.layer.hidden_design has a 3DSOLID up to z 500
            // on its hidden layer, and the reference header z is 0..0.
            cx.dctx.zr = if (sc.layer.?.hidden) null else &cx.zr;
            cx.dctx.box3 = null;
            cx.dctx.ext = null;
        } else cx.dctx.layer = "0";
    }

    /// Write the decoded shells of one body. Returns the count written.
    pub fn solids(cx: *Complete, w: anytype, shells: []const CsgShell, lw: i16, pen: ?Pen, owner: u32) !usize {
        for (shells) |*sh| try appendBlockSolid(w, cx.dctx, sh.v, &sh.fs, lw, pen, owner);
        return shells.len;
    }

    /// Write the cached wire of owner `e`, or return null with the cause in `why`.
    pub fn wire(cx: *Complete, w: anytype, e: Edge, owner: u32, why: *WireDecline) !?usize {
        var wr = try readCsgWire(cx.gpa, cx.stream, cx.tree, e.off, cx.k, why) orelse return null;
        defer wr.deinit(cx.gpa);
        if (wr.lines.len == 0) {
            why.* = .edge_count;
            return null;
        }
        _ = try writeCsgWire(w, cx.dctx, e, &wr, owner);
        return wr.lines.len;
    }

    pub fn owner3d(cx: *Complete, w: anytype, fr: CompleteFrame, sc: *const CompleteScope, ci: u32, e: Edge) !void {
        const copy = cx.owner_row.contains(ci);
        if (copy and (!sc.link or fr.alternate)) return;
        if (fr.alternate) return cx.row(ci, .object, sc, null, .alternate, null, "component_group", null);
        const T = if (sc.layer) |L| try cx.lr.target(cx.gpa, cx.stream, e, L) else null;
        const lname: ?[]const u8 = if (T) |t| t.name() else null;
        cx.aim(sc, T);
        defer cx.dctx.turn = null;
        const lw = nodeLineweight(cx.stream, e, cx.dctx.class_record);
        const a = cx.arena.allocator();
        var written: usize = 0;
        var status: export_report.Status = .exact;
        var reason: ?export_report.Reason = null;
        var detail: ?[]const u8 = null;
        var rep: ?[]const u8 = null;
        var wire_why: WireDecline = .no_result;
        // Polyface meshes of the B-surface faces of a curved CSG result. The cached wire
        // still draws the edges of the other faces.
        var meshed: usize = 0;
        var mesh_note: []const u8 = "";
        var trim = false;
        var deviation: ?f64 = null;
        switch (e.td) {
            extrude_node => {
                var why: PrismDecline = undefined;
                if (try readPrism(cx.gpa, cx.stream, cx.tree, e.off, cx.k, &why)) |pr| {
                    defer cx.gpa.free(pr.v);
                    const declined = if (cx.spline_solids) try cx.splineExtrude(w, e, &.{pr.v}, lw, sc.owner, &detail) else null;
                    if (declined == null and detail != null) {
                        written = 1;
                        rep = "spline_solid";
                    } else {
                        var fs = try prismFaces(cx.gpa, pr);
                        defer fs.deinit(cx.gpa);
                        try appendBlockSolid(w, cx.dctx, pr.v, &fs, lw, matchSolidPen(cx.stream, e, cx.dctx.class_record), sc.owner);
                        written = 1;
                        rep = "solid";
                        if (declined) |d| try cx.diag(.spline_solid_declined, ci, null, d);
                    }
                } else if (if (why == .several_lattices) try readMultiPrism(cx.gpa, cx.stream, cx.tree, e.off, cx.k, &why) else null) |shells| {
                    defer freeCsg(cx.gpa, shells);
                    const vs = try a.alloc([]const [3]f64, shells.len);
                    for (vs, shells) |*v, sh| v.* = sh.v;
                    const declined = if (cx.spline_solids) try cx.splineExtrude(w, e, vs, lw, sc.owner, &detail) else null;
                    if (declined == null and detail != null) {
                        written = shells.len;
                        rep = "spline_solid";
                    } else {
                        written = try cx.solids(w, shells, lw, matchSolidPen(cx.stream, e, cx.dctx.class_record), sc.owner);
                        rep = "solid";
                        if (declined) |d| try cx.diag(.spline_solid_declined, ci, null, d);
                    }
                } else {
                    reason = prismReason(why);
                    detail = @tagName(why);
                }
            },
            csg_tree_node, 34, 38 => {
                var why: CsgDecline = undefined;
                if (try readCsg(cx.gpa, cx.stream, cx.tree, e.off, cx.k, &why)) |shells| {
                    defer freeCsg(cx.gpa, shells);
                    const curved = for (shells) |sh| {
                        if (sh.curved) break true;
                    } else false;
                    const declined = if (cx.spline_solids and curved) try cx.splineFaceted(w, e, shells, lw, sc.owner, &detail, &written) else null;
                    if (cx.spline_solids and curved) cx.spline_count.faceted[@intFromBool(declined != null)] += 1;
                    if (cx.spline_solids and curved and declined == null) {
                        rep = "spline_solid";
                    } else {
                        written = try cx.solids(w, shells, lw, matchSolidPen(cx.stream, e, cx.dctx.class_record), sc.owner);
                        rep = "solid";
                        if (curved) {
                            status = .fallback;
                            reason = .missing_decoder;
                            detail = if (declined) |d| try std.fmt.allocPrint(a, "{s}; spline_solid declined: {s}", .{ curved_facets_detail, d }) else curved_facets_detail;
                            rep = "faceted_solid";
                        }
                    }
                } else {
                    reason = csgReason(why);
                    detail = @tagName(why);
                    if (why == .xt_unreadable) if (try csgXtStop(cx.gpa, cx.stream, cx.tree, e.off)) |t| {
                        detail = try std.fmt.allocPrint(a, "xt_unreadable at node type {d}", .{t});
                    };
                    // A sweep with no CSG result, as plugin.combined.02's rivet, stores its turned
                    // profile as ring meshes, which Vectorworks writes as 3DFACEs in every mode.
                    if (why == .no_result and e.td == 34) if (try cx.latticeFaces(w, e, lw, sc.owner)) |nf| {
                        written = nf;
                        status = .fallback;
                        rep = "lattice_faces";
                        detail = try std.fmt.allocPrint(a, "{s}; lattice cells as {d} 3DFACE", .{ detail.?, nf });
                    };
                    // readXtSab reads the XT faces and edges with no section 13 record. Some
                    // bodies have no section 13 at all. readCsg measures each shell alone, so a
                    // body whose fins pair across shells can decline as inverted. readXtSab reads such a
                    // body as one lump per face.
                    const spline = cx.spline_solids and (csgCurved(why) or why == .bad_sections or why == .inverted);
                    const declined = if (spline) try cx.splineCsg(w, e, lw, sc.owner, &detail, &written) else null;
                    if (spline) cx.spline_count.td84[@intFromBool(declined != null)] += 1;
                    if (spline and declined == null) {
                        reason = null;
                        rep = "spline_solid";
                    } else {
                        if (why == .curved_face) meshed = try cx.surfaces(w, ci, e, lw, sc.owner, &mesh_note, &deviation);
                        // The B-surface mesher refuses every B-surface face, as the one face of
                        // nurbs.loft.closed. The acis-off export writes the body's XT faces as
                        // 3DFACE when they all mesh, as Vectorworks writes its facets, and else
                        // keeps the spline 3DSOLID of the default export. A body with no
                        // B-surface face, as solid.csg.subtract, is written as 3DFACE below.
                        if (why == .curved_face and meshed == 0 and mesh_note.len != 0 and !cx.dctx.acis) {
                            var face_why: []const u8 = "";
                            if (try cx.sabFacesCsg(w, e, lw, sc.owner, &face_why, false)) |nf| {
                                written = nf;
                                status = .fallback;
                                rep = "xt_faces";
                                detail = try std.fmt.allocPrint(a, "{s}; xt faces as {d} 3DFACE", .{ detail.?, nf });
                            } else {
                                detail = try std.fmt.allocPrint(a, "{s}; xt faces declined: {s}", .{ detail.?, face_why });
                                if (try cx.splineCsg(w, e, lw, sc.owner, &detail, &written) == null) {
                                    reason = null;
                                    rep = "spline_solid";
                                }
                            }
                        }
                        // solid.csg.subtract and the other planes-and-sphere bodies: no B-surface
                        // face, so `surfaces` wrote nothing. Vectorworks writes their facets as
                        // 3DFACE, and so does the export, from the XT body. Every face is written,
                        // and the 3DFACE edge flags draw its loops, so the cached wire is left out,
                        // as Vectorworks writes no edges beside its facets.
                        if (why == .curved_face and meshed == 0 and mesh_note.len == 0 and !cx.dctx.acis) {
                            var face_why: []const u8 = "";
                            if (try cx.sabFacesCsg(w, e, lw, sc.owner, &face_why, false)) |nf| {
                                written = nf;
                                status = .fallback;
                                rep = "xt_faces";
                                detail = try std.fmt.allocPrint(a, "{s}; xt faces as {d} 3DFACE", .{ detail.?, nf });
                            } else detail = try std.fmt.allocPrint(a, "{s}; xt faces declined: {s}", .{ detail.?, face_why });
                        }
                        // solid.sweep.circle: a sweep with no cached wire, whose one curved face is a
                        // whole horn torus. The acis-off export writes the body's XT faces as 3DFACE,
                        // as Vectorworks writes its facets; other bodies with bad sections still write
                        // nothing. The default export keeps its spline 3DSOLID.
                        if (why == .bad_sections and !cx.dctx.acis) {
                            var face_why: []const u8 = "";
                            if (try cx.sabFacesCsg(w, e, lw, sc.owner, &face_why, true)) |nf| {
                                written = nf;
                                status = .fallback;
                                reason = .missing_decoder;
                                rep = "xt_faces";
                                detail = try std.fmt.allocPrint(a, "{s}; xt faces as {d} 3DFACE", .{ detail.?, nf });
                            }
                        }
                        if (declined) |d| detail = try std.fmt.allocPrint(a, "{s}; spline_solid declined: {s}", .{ detail.?, d });
                    }
                }
            },
            mesh.node_type => {
                if (try cx.meshOwner(w, ci, e, lw, sc.owner, &reason, &detail)) {
                    written = 1;
                    rep = "mesh";
                } else status = .omitted;
            },
            boundary_rep_node => {
                rep = "mesh";
                written = try cx.boundaryRep(w, ci, e, lw, sc.owner, &detail, &rep);
                if (written != 0) {
                    if (!std.mem.eql(u8, rep.?, "spline_solid")) {
                        status = .fallback;
                        reason = .missing_decoder;
                    }
                } else {
                    rep = null;
                    status = .omitted;
                    reason = .missing_topology;
                }
            },
            25 => {
                const n: usize = if (e.off + 210 <= cx.stream.len) std.mem.readInt(u16, cx.stream[e.off + 208 ..][0..2], .little) else 0;
                var ok = n >= 2 and e.off + 210 + 24 * n <= e.off + e.size;
                if (ok) for (0..3 * n) |j| {
                    if (!std.math.isFinite(coord(cx.stream, e.off + 210 + 8 * j))) ok = false;
                };
                if (ok) written = try emitFullQPoly(w, cx.dctx, e, sc.owner, sc.layer != null);
                if (written != 0) {
                    rep = "polyline";
                } else {
                    reason = .missing_topology;
                    detail = if (ok) "degenerate" else "bad_points";
                }
            },
            nurbs_nodes.surface_type => {
                const declined = if (cx.spline_solids) try cx.splineSolid(w, e, lw, sc.owner, &detail) else null;
                if (cx.spline_solids) cx.spline_count.td113[@intFromBool(declined != null)] += 1;
                if (cx.spline_solids and declined == null) {
                    written = 1;
                    rep = "spline_solid";
                } else {
                    written = try cx.nurbsSurface(w, ci, e, lw, sc.owner, &status, &reason, &detail, &deviation);
                    if (written != 0) rep = "surface_mesh";
                    if (declined) |why| detail = try std.fmt.allocPrint(a, "{s}; spline_solid declined: {s}", .{ detail orelse "none", why });
                }
            },
            nurbs_nodes.curve_type => if (cx.trims.surfaceOf(e.off) orelse cx.uv_curves.get(e.off)) |so| {
                try cx.trimRow(ci, sc, lname, so, &status, &reason, &detail, &deviation);
                if (status == .fallback) rep = "trim_of_surface";
                trim = true;
            } else {
                written = try cx.nurbsCurve(w, ci, e, lw, sc.owner, &status, &reason, &detail);
                if (written != 0) rep = "spline";
            },
            else => {
                reason = .missing_decoder;
                detail = try std.fmt.allocPrint(a, "td{d}", .{e.td});
            },
        }
        // A td40 mesh stores no cached wire. `meshOwner` sets the cause of an omitted mesh.
        // A trim row writes no entity.
        if (written == 0 and status != .omitted and !trim) {
            if (try cx.wire(w, e, sc.owner, &wire_why)) |n| {
                written = n + meshed;
                status = .fallback;
                rep = if (meshed != 0) "wire+surface_mesh" else "wire";
                if (meshed != 0) detail = try std.fmt.allocPrint(a, "{s}; {s}", .{ detail orelse "none", mesh_note });
            } else if (meshed != 0) {
                written = meshed;
                status = .fallback;
                rep = "surface_mesh";
                detail = try std.fmt.allocPrint(a, "{s}; {s}; wire {s}", .{ detail orelse "none", mesh_note, @tagName(wire_why) });
            } else {
                status = .omitted;
                detail = try std.fmt.allocPrint(a, "{s}; wire {s}", .{ detail orelse "none", @tagName(wire_why) });
            }
        }
        if (written != 0) {
            cx.c.entities += written;
            if (T) |t| {
                var j: usize = 0;
                while (j < written) : (j += 1) cx.lr.wrote(t, sc.layer.?, e.td);
            }
        }
        if (copy) return;
        if (e.td == unsup_nodes.solid_type and written == 0) if (cx.td85Of(ci)) |t85| {
            status = .exact;
            reason = null;
            detail = try std.fmt.allocPrint(a, "cached by td85 {d}", .{t85});
            rep = "by_td85";
        };
        try cx.row(ci, .object, sc, lname, status, reason, detail, rep);
        cx.rows.items[cx.rows.items.len - 1].deviation = deviation;
        if (deviation != null) cx.rows.items[cx.rows.items.len - 1].rounding = polyfaceRounding(cx.k);
    }

    /// Write the td85 `e` from its cached mesh. The body format is undecoded. The reference of
    /// each corpus td85 is one `3DSOLID` with SAB data. A closed mesh, where each directed edge
    /// has exactly one opposite and the volume is positive, is one faceted `3DSOLID`. Any other
    /// mesh is written as polyface meshes. The node holds the u32
    /// counts of points, indices, faces and edges at +140. From +156 follow the points as three
    /// f64 in the frame of the scope, the 1-based u32 point indices, a u32 (count, start) pair
    /// per face with `start` 0-based in the indices, and 16 bytes per edge. A face of n indices
    /// is a fan of n - 2 triangles: the n-gon caps of rosetta's solid.cone.asym and
    /// solid.hemisphere.tilted are convex. Returns the entity count, or 0 with `detail` set
    /// when the counts run past the node or a face is out of range.
    pub fn boundaryRep(cx: *Complete, w: anytype, ci: u32, e: Edge, lw: i16, owner: u32, detail: *?[]const u8, rep: *?[]const u8) !usize {
        const a = cx.arena.allocator();
        const s = cx.stream[e.off..][0..@min(e.size, cx.stream.len - e.off)];
        if (s.len < 156) {
            detail.* = "td85 short_node";
            return 0;
        }
        const np = std.mem.readInt(u32, s[140..][0..4], .little);
        const ni = std.mem.readInt(u32, s[144..][0..4], .little);
        const nf = std.mem.readInt(u32, s[148..][0..4], .little);
        const ne = std.mem.readInt(u32, s[152..][0..4], .little);
        const ix_at = 156 + 24 * @as(u64, np);
        const f_at = ix_at + 4 * @as(u64, ni);
        if (np > polyface_max or f_at + 8 * @as(u64, nf) + 16 * @as(u64, ne) != s.len) {
            detail.* = try std.fmt.allocPrint(a, "td85 counts: points={d} indices={d} faces={d} edges={d} size={d}", .{ np, ni, nf, ne, s.len });
            return 0;
        }
        const pts = try a.alloc([3]f64, np);
        for (pts, 0..) |*p, i| for (p, 0..) |*c, j| {
            c.* = cx.k * coord(s, 156 + 24 * i + 8 * j);
            if (!std.math.isFinite(c.*)) {
                detail.* = "td85 bad_points";
                return 0;
            }
        };
        var tris: std.ArrayList([3]u32) = .empty;
        const idx = try a.alloc(usize, ni);
        const loop_at = try a.alloc(usize, nf + 1);
        var used: usize = 0;
        for (0..nf) |f| {
            const at: usize = @intCast(f_at + 8 * f);
            const n = std.mem.readInt(u32, s[at..][0..4], .little);
            const start = std.mem.readInt(u32, s[at + 4 ..][0..4], .little);
            if (n < 3 or @as(u64, start) + n > ni) {
                detail.* = try std.fmt.allocPrint(a, "td85 face {d}: count={d} start={d} indices={d}", .{ f, n, start, ni });
                return 0;
            }
            var v: [3]u32 = undefined;
            for (0..n) |j| {
                const ix = std.mem.readInt(u32, s[@intCast(ix_at + 4 * (@as(u64, start) + j))..][0..4], .little);
                if (ix == 0 or ix > np) {
                    detail.* = try std.fmt.allocPrint(a, "td85 face {d}: index {d} of {d} points", .{ f, ix, np });
                    return 0;
                }
                if (j == 0) loop_at[f] = used;
                idx[used] = ix - 1;
                used += 1;
                if (j == 0) v[0] = ix - 1 else if (j == 1) v[2] = ix - 1 else {
                    v[1] = v[2];
                    v[2] = ix - 1;
                    try tris.append(a, v);
                }
            }
        }
        detail.* = try std.fmt.allocPrint(a, "td85 cached_mesh points={d} faces={d} triangles={d}", .{ np, nf, tris.items.len });
        loop_at[nf] = used;
        var directed = std.AutoHashMap([2]usize, void).init(a);
        var closed = true;
        for (0..nf) |f| {
            const l = idx[loop_at[f]..loop_at[f + 1]];
            for (l, 0..) |p, j| {
                const q = l[(j + 1) % l.len];
                if ((try directed.getOrPut(.{ p, q })).found_existing) closed = false;
            }
        }
        var it = directed.keyIterator();
        while (it.next()) |d| {
            if (!directed.contains(.{ d[1], d[0] })) closed = false;
        }
        var volume: f64 = 0;
        for (tris.items) |t| {
            const p = pts[t[0]];
            const q = pts[t[1]];
            const r = pts[t[2]];
            volume += (p[0] * (q[1] * r[2] - q[2] * r[1]) - p[1] * (q[0] * r[2] - q[2] * r[0]) + p[2] * (q[0] * r[1] - q[1] * r[0])) / 6;
        }
        if (closed and volume > 0) {
            if (cx.spline_solids) if (cx.td95Of(ci)) |t95| {
                const mesh_detail = detail.*.?;
                var n: usize = 0;
                const declined = try cx.splineTd95(w, e, t95, pts, lw, owner, detail, &n);
                cx.spline_count.td85[@intFromBool(declined != null)] += 1;
                if (declined == null) {
                    rep.* = "spline_solid";
                    return n;
                }
                detail.* = try std.fmt.allocPrint(a, "{s}; spline_solid declined: {s}", .{ mesh_detail, declined.? });
            };
            const fs = Faces{ .idx = idx[0..used], .start = loop_at, .volume = volume };
            try appendBlockSolid(w, cx.dctx, pts, &fs, lw, matchSolidPen(cx.stream, e, cx.dctx.class_record), owner);
            rep.* = "solid";
            return 1;
        }
        const pen = matchPenAt(cx.stream, e.off, cx.dctx.class_record, cx.colours);
        return writePolyface(w, cx.dctx, pts, tris.items, lw, pen, owner);
    }

    /// Write the td40 mesh `e` as one polyface POLYLINE with the stored vertices, and the
    /// records of `mesh.polyface` for the td41 faces in stored order. A mesh with a face that
    /// `mesh.polyface` refuses, or beyond `polyface_max`, is one MESH with the td41 faces and
    /// their stored index counts. Returns false with `reason` and `detail` set
    /// when the export writes nothing for the mesh.
    ///
    /// `mesh.decode` returns the vertices as stored. They are in the frame of the scope being
    /// written: the design layer in model space, or the definition in a block. The INSERT of
    /// the block carries the instance transform, and `symbolPlacement` composes the plane frame
    /// of a framed instance. No td40 in the corpus has 0x80 at +53, the flag of a plane frame
    /// in `symbolPlacement` and `bezierSpline`. In every corpus td40 the vertex extent equals the
    /// +156 cube, which holds the extent in the container frame. The `tomx` child matrix is
    /// undecoded and is not applied. A mesh with 0x80 at +53 or with a vertex extent off its
    /// cube is omitted with `missing_placement`.
    pub fn meshOwner(cx: *Complete, w: anytype, ci: u32, e: Edge, lw: i16, owner: u32, reason: *?export_report.Reason, detail: *?[]const u8) !bool {
        const a = cx.arena.allocator();
        const stream = cx.stream;
        const tree = cx.tree;
        var kids: std.ArrayList([]const u8) = .empty;
        defer kids.deinit(cx.gpa);
        var ch = tree.children(ci);
        while (ch.next_()) |c| {
            const co = tree.off[c];
            try kids.append(cx.gpa, stream[co..][0..@min(std.mem.readInt(u32, stream[co..][0..4], .little), stream.len - co)]);
        }
        const limits = mesh.Limits{};
        var m = mesh.decode(cx.gpa, stream[e.off..][0..@min(e.size, stream.len - e.off)], kids.items, limits) catch |err| {
            if (err == error.OutOfMemory) return error.OutOfMemory;
            switch (err) {
                error.VertexLimit, error.FaceLimit, error.FaceVertexLimit, error.IndexLimit => {
                    const text = try std.fmt.allocPrint(a, "td40 {s}: mesh.Limits holds {d} vertices, {d} faces, {d} indices per face and {d} indices", .{ mesh.reason(err), limits.max_vertices, limits.max_faces, limits.max_face_vertices, limits.max_indices });
                    try cx.diag(.mesh_budget, ci, null, text);
                    reason.* = .resource_limit;
                    detail.* = text;
                },
                else => {
                    reason.* = if (err == error.UnknownChild) .missing_decoder else .missing_topology;
                    detail.* = try std.fmt.allocPrint(a, "td40 {s}", .{mesh.reason(err)});
                },
            }
            return false;
        };
        defer m.deinit(cx.gpa);
        if (stream[e.off + 53] == 0x80 or !m.cube_matches) {
            reason.* = .missing_placement;
            detail.* = if (m.cube_matches) "td40 plane_frame" else "td40 cube_mismatch";
            return false;
        }
        const entries = m.positions.len + m.indices.len;
        if (entries > cx.mesh_left) {
            const text = try std.fmt.allocPrint(a, "td40 document_budget: the mesh holds {d} vertices and indices, and {d} of the {d} in mesh_document_entries are left", .{ entries, cx.mesh_left, mesh_document_entries });
            try cx.diag(.mesh_budget, ci, null, text);
            reason.* = .resource_limit;
            detail.* = text;
            return false;
        }
        cx.mesh_left -= entries;
        const ctx = cx.dctx;
        const pen = matchPenAt(stream, e.off, ctx.class_record, cx.colours);
        var pf = try mesh.polyface(cx.gpa, &m, mesh_polyface_tol);
        defer pf.deinit(cx.gpa);
        if (pf.refused.len == 0 and m.positions.len <= polyface_max and pf.records.len <= polyface_max) {
            const ph = ctx.gen.take();
            try w.print("0\nPOLYLINE\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\n{s}\n", .{ ph, owner, ctx.layer });
            try writeStyle(w, lw, pen, ctx.match);
            try w.print("100\nAcDbPolyFaceMesh\n66\n1\n10\n0.0\n20\n0.0\n30\n0.0\n70\n64\n71\n{d}\n72\n{d}\n", .{ m.positions.len, pf.records.len });
            for (m.positions) |p| {
                try w.print("0\nVERTEX\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\n{s}\n100\nAcDbVertex\n100\nAcDbPolyFaceMeshVertex\n10\n{d:.6}\n20\n{d:.6}\n30\n{d:.6}\n70\n192\n", .{ ctx.gen.take(), ph, ctx.layer, cx.k * p[0], cx.k * p[1], cx.k * p[2] });
            }
            for (pf.records) |r| {
                try w.print("0\nVERTEX\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\n{s}\n100\nAcDbFaceRecord\n10\n0.0\n20\n0.0\n30\n0.0\n70\n128\n", .{ ctx.gen.take(), ph, ctx.layer });
                for (r, 71..) |ix, code| if (ix != 0) try w.print("{d}\n{d}\n", .{ code, ix });
            }
            try w.print("0\nSEQEND\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\n{s}\n", .{ ctx.gen.take(), ph, ctx.layer });
        } else {
            try w.print("0\nMESH\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\n{s}\n6\nByLayer\n370\n{d}\n", .{ ctx.gen.take(), owner, ctx.layer, lw });
            try writePen(w, pen);
            try mesh.writeSubDMesh(w, &m, cx.k, null);
        }
        for (m.positions) |p| {
            const q = [3]f64{ cx.k * p[0], cx.k * p[1], cx.k * p[2] };
            grow3(ctx, q);
            try extAdd(ctx.ext, .{ .pt = q });
        }
        cx.c.mesh_owners += 1;
        cx.c.mesh_faces += m.faceCount();
        return true;
    }

    /// Write the td113 `e` as polyface meshes of `nurbs_nodes.mesh` within `cx.face_tol`.
    /// The surface takes the face and owner budgets of one XT face and counts against
    /// `surface_left`. The status is `exact` for a mesh whose proved bound is at most
    /// `nurbs_flat_tol`. Any other mesh is a `fallback` with `missing_dxf_mapping`, because
    /// DXF holds a NURBS surface only in an ACIS body. The detail holds the trim kind, the
    /// mesh method, the bound, the deviation in mm and the mesh size. `deviation` gets the
    /// deviation of a written mesh. A rectangle grid that needs more points than its budget to
    /// reach `cx.face_tol` is written at the last grid within the budget, with a `mesh_budget`
    /// diagnostic that gives the deviation it reached. Returns the POLYLINE count.
    pub fn nurbsSurface(cx: *Complete, w: anytype, ci: u32, e: Edge, lw: i16, owner: u32, status: *export_report.Status, reason: *?export_report.Reason, detail: *?[]const u8, deviation: *?f64) !usize {
        const limit, const budget = bsurfLimit(bsurf_owner_points, cx.surface_left);
        var s = nurbs_nodes.decodeSurface(cx.gpa, cx.stream, e.off, .{}) catch |err| return cx.nurbsRefuse(ci, err, limit, budget, status, reason, detail);
        defer s.deinit(cx.gpa);
        // A td111 of a `shared_address` or `detached` identity has an unproved owner. Its
        // surface refuses before meshing. `trimRow` gives the reason to each trim, so a
        // sibling trim writes no SPLINE.
        if (cx.trims.surfaceAmbiguous(e.off)) return cx.nurbsRefuse(ci, error.TrimIdentity, limit, budget, status, reason, detail);
        const sm = nurbs_nodes.mesh(cx.gpa, &s, .{}, .{ .tol = cx.face_tol, .best_effort = true }, .{ .max_mesh_points = limit }) catch |err| return cx.nurbsRefuse(ci, err, limit, budget, status, reason, detail);
        defer sm.mesh.deinit(cx.gpa);
        const m = sm.mesh;
        const a = cx.arena.allocator();
        if (m.tris.len == 0) {
            status.* = .omitted;
            reason.* = .missing_topology;
            detail.* = try std.fmt.allocPrint(a, "td113 {s} {s}: no triangle of nonzero area", .{ @tagName(s.kind), @tagName(sm.method) });
            return 0;
        }
        for (m.pts) |*p| for (p) |*c| {
            c.* *= cx.k;
        };
        const n = try writePolyface(w, cx.dctx, m.pts, m.tris, lw, nodePen(cx.stream, e, cx.dctx.class_record), owner);
        cx.surface_left -|= m.pts.len;
        const flat = m.bound == .exact and m.deviation <= nurbs_flat_tol;
        status.* = if (flat) .exact else .fallback;
        reason.* = if (flat) null else .missing_dxf_mapping;
        detail.* = try std.fmt.allocPrint(a, "td113 {s} {s} {s} deviation={e:.3} mm points={d} triangles={d} dropped={d}", .{ @tagName(s.kind), @tagName(sm.method), @tagName(m.bound), m.deviation, m.pts.len, m.tris.len, m.dropped });
        deviation.* = m.deviation;
        if (m.deviation > cx.face_tol) try cx.diag(.mesh_budget, ci, null, try budgetSagDetail(a, cx.face_tol, limit, budget, m.deviation, m.pts.len));
        return n;
    }

    /// Write the td113 `e` as one `3DSOLID` that holds a sheet body of one
    /// face on its exact net, through `writeSabSurface`. The surface must be `untrimmed` or
    /// `full_rectangle`, and `sabLoop` must take it. A `rectangle` or `full_rectangle`
    /// surface closed in exactly one direction is a band, written through `sabBand`. An
    /// untrimmed surface closed in one direction is written through `sabSeamBody`, and a
    /// `curved` trim through `sabTrimmedPatch`. These three go through `writeSabBody`. It
    /// does not count against `surface_left`. The row is `exact` with the net size, degrees
    /// and weights in `detail`. Returns null when written, else the reason it declines. The
    /// caller then writes the polyface of `nurbsSurface`.
    pub fn splineSolid(cx: *Complete, w: anytype, e: Edge, lw: i16, owner: u32, detail: *?[]const u8) !?[]const u8 {
        var s = nurbs_nodes.decodeSurface(cx.gpa, cx.stream, e.off, .{}) catch |err| {
            if (err == error.OutOfMemory) return error.OutOfMemory;
            return nurbs_nodes.reason(err);
        };
        defer s.deinit(cx.gpa);
        if (cx.trims.surfaceAmbiguous(e.off)) return "trim_identity";
        const quad = if (s.kind == .polygon) polygonQuad(&s) orelse return "polygon" else null;
        const closed = [2]bool{ s.surface.closed_u, s.surface.closed_v };
        const band = closed[0] != closed[1] and (s.kind == .rectangle or s.kind == .full_rectangle);
        if (!band) {
            if (quad == null and s.kind != .untrimmed and s.kind != .full_rectangle and s.kind != .curved) return @tagName(s.kind);
            if (closed[0] and closed[1]) return "closed";
        }
        const net: []const [3]f64 = if (quad) |*q| q else s.points;
        const pts = try cx.gpa.alloc([3]f64, net.len);
        defer cx.gpa.free(pts);
        for (pts, net) |*q, p| q.* = .{ cx.k * p[0], cx.k * p[1], cx.k * p[2] };
        const unit_knots = [2][]const f64{ &.{ 0, 0, 1, 1 }, &.{ 0, 0, 1, 1 } };
        const sf: SabSurface = if (quad != null)
            .{ .n = .{ 2, 2 }, .degree = .{ 1, 1 }, .knots = unit_knots, .points = pts, .weights = null }
        else
            .{ .n = s.n, .degree = s.degree, .knots = s.knots, .points = pts, .weights = if (s.rational) s.weights else null, .closed = closed };
        var arena_state = std.heap.ArenaAllocator.init(cx.gpa);
        defer arena_state.deinit();
        var lp = SabLoop{};
        var body: ?SabBody = null;
        if (band) {
            var why: []const u8 = undefined;
            body = try sabBand(arena_state.allocator(), s.surface, s.trim_rect, sf, cx.k, &why) orelse return why;
        } else if (s.kind == .curved) {
            switch (try sabTrimmedPatch(arena_state.allocator(), &s, sf)) {
                .declined => |why| return why,
                .body => |b| body = b,
            }
        } else if (closed[0] or closed[1]) {
            switch (try sabSeamBody(arena_state.allocator(), sf, @intFromBool(closed[1]))) {
                .declined => |why| return why,
                .body => |b| body = b,
            }
        } else {
            lp = sabLoop(sf);
            if (lp.declined) |why| return why;
        }
        // The net's box holds the surface, by the convex hull property.
        var lo = pts[0];
        var hi = pts[0];
        for (pts) |p| for (0..3) |i| {
            lo[i] = @min(lo[i], p[i]);
            hi[i] = @max(hi[i], p[i]);
        };
        const center = [3]f64{ (lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2, (lo[2] + hi[2]) / 2 };
        const ctx = cx.dctx;
        const h = ctx.gen.take();
        const start = ctx.sab.items.len;
        if (body) |b| try writeSabBody(ctx.gpa, ctx.sab, b, center) else try writeSabSurface(ctx.gpa, ctx.sab, sf, lp, center);
        try ctx.solids.append(ctx.gpa, .{ .handle = h, .start = start, .len = ctx.sab.items.len - start });
        try emit3dSolidPen(w, ctx.layer, lw, nodePen(cx.stream, e, ctx.class_record), cx.omit_hidden_layers, h, owner);
        // The extents grow by the points of the polyface that `nurbsSurface` writes, so they
        // match the default export. The net's box reaches past a curved surface. It stays as
        // the bound when the mesh refuses. A band grows them by its whole surface, as
        // Vectorworks does (nurbs.surface.revolved).
        if (band) s.trim_rect = s.surface.domain();
        const limit, _ = bsurfLimit(bsurf_owner_points, cx.surface_left);
        const sm: ?nurbs_nodes.SurfaceMesh = nurbs_nodes.mesh(cx.gpa, &s, .{}, .{ .tol = cx.face_tol }, .{ .max_mesh_points = limit }) catch |err| blk: {
            if (err == error.OutOfMemory) return error.OutOfMemory;
            break :blk null;
        };
        defer if (sm) |r| r.mesh.deinit(cx.gpa);
        const bound = if (sm) |r| r.mesh.pts else s.points;
        for (bound) |p| {
            const q = [3]f64{ cx.k * p[0], cx.k * p[1], cx.k * p[2] };
            grow3(ctx, q);
            try extAdd(ctx.ext, .{ .pt = q });
        }
        const edges = if (body) |b| b.edges.len else lp.n;
        const singular = if (body) |b| b.faces[0].surface.spline.singular else lp.singular;
        detail.* = try std.fmt.allocPrint(cx.arena.allocator(), "td113 {s} spline_solid net={d}x{d} degree={d}x{d} rational={} edges={d} singular={d},{d}", .{ @tagName(s.kind), s.n[0], s.n[1], s.degree[0], s.degree[1], sf.weights != null, edges, singular[0], singular[1] });
        if (body != null and !band and s.kind != .curved) detail.* = try std.fmt.allocPrint(cx.arena.allocator(), "{s} seam={s}", .{ detail.*.?, if (closed[0]) "u" else "v" });
        return null;
    }

    /// Write the cells of the ring meshes stored under the sweep `e` (`sweepLatticeCells`) as
    /// 3DFACEs with every edge drawn, as Vectorworks writes them. Null when it stores none.
    pub fn latticeFaces(cx: *Complete, w: anytype, e: Edge, lw: i16, owner: u32) !?usize {
        const cells = try sweepLatticeCells(cx.gpa, cx.stream, cx.tree, e.off, cx.k) orelse return null;
        defer cx.gpa.free(cells);
        const ctx = cx.dctx;
        var pen = matchSolidPen(cx.stream, e, ctx.class_record);
        if (pen) |*q| if (q.rgb) |rgb| {
            q.aci = nearestAci(rgb);
        };
        for (cells) |cell| {
            var v = cell;
            if (ctx.turn) |m| for (&v) |*p| {
                const q = p.*;
                for (0..3) |j| p[j] = m[9 + j] + q[0] * m[j] + q[1] * m[3 + j] + q[2] * m[6 + j];
            };
            try write3dFace(w, ctx, v, 0, lw, pen, owner);
            for (v) |q| {
                grow3(ctx, q);
                try extAdd(ctx.ext, .{ .pt = q });
            }
        }
        return cells.len;
    }

    /// With `--vw-acis=0`, write the curved CSG result of `e` as 3DFACE triangles of its
    /// `readXtSab` bodies (`sab_mesh.faces`), where Vectorworks writes 3D faces. It serves a body
    /// whose curved faces are not B-surfaces (planes and spheres), which the CSG reader declines
    /// as `curved_face` and the B-surface mesher does not reach. Returns the face count, or
    /// null with `why` set when the XT reader or a face declines.
    /// `horn_only` writes faces only for a body with a whole horn torus face (`SabBody.horn`),
    /// as solid.sweep.circle has; any other body declines as `not_horn_torus`.
    pub fn sabFacesCsg(cx: *Complete, w: anytype, e: Edge, lw: i16, owner: u32, why: *[]const u8, horn_only: bool) !?usize {
        var arena_state = std.heap.ArenaAllocator.init(cx.gpa);
        defer arena_state.deinit();
        const a = arena_state.allocator();
        const keep = cx.arena.allocator();
        const cr = try csgXt(a, cx.stream, cx.tree, e.off) orelse {
            why.* = "no_result";
            return null;
        };
        const got: XtSabBodies = readXtSab(a, &cr.x, cr.place, cx.k) catch |err| switch (err) {
            error.OutOfMemory => return error.OutOfMemory,
            else => .{ .declined = xtSabReason(err) },
        };
        const bodies = switch (got) {
            .declined => |d| {
                why.* = try keep.dupe(u8, d);
                return null;
            },
            .bodies => |bd| bd,
        };
        if (horn_only) for (bodies) |body| {
            if (body.horn) break;
        } else {
            why.* = "not_horn_torus";
            return null;
        };
        const ctx = cx.dctx;
        const frame = sweepFrame(cx.stream, cx.tree, e.off, cx.k);
        // Every body meshes before the first face is written, so a declined body writes nothing.
        var all: std.ArrayList(sab_mesh.Tri) = .empty;
        for (bodies) |body| {
            const placed = if (frame) |f| try sabMove(a, body, f.r, f.o) else body;
            var refused: ?sab_mesh.Decline = null;
            const tris = try sab_mesh.faces(cx.gpa, placed, cx.face_tol * cx.k, &refused) orelse {
                const d = refused.?;
                why.* = try std.fmt.allocPrint(keep, "face {d}: {s}", .{ d.face, d.why });
                return null;
            };
            defer cx.gpa.free(tris);
            try all.appendSlice(a, tris);
        }
        var pen = matchSolidPen(cx.stream, e, ctx.class_record);
        if (pen) |*q| if (q.rgb) |rgb| {
            q.aci = nearestAci(rgb);
        };
        for (all.items) |t| {
            var v = t.v;
            if (ctx.turn) |m| for (&v) |*p| {
                const q = p.*;
                for (0..3) |j| p[j] = m[9 + j] + q[0] * m[j] + q[1] * m[3 + j] + q[2] * m[6 + j];
            };
            // Corner 4 repeats corner 1, so the fourth edge has no length, as `solidFaces` writes.
            var hidden: u8 = 0;
            for (t.drawn, 0..) |dr, j| {
                if (!dr) hidden |= @as(u8, 1) << @intCast(j);
            }
            if (hidden & 4 != 0) hidden |= 8;
            try write3dFace(w, ctx, .{ v[0], v[1], v[2], v[0] }, hidden, lw, pen, owner);
            for (v) |q| {
                grow3(ctx, q);
                try extAdd(ctx.ext, .{ .pt = q });
            }
        }
        return all.items.len;
    }

    /// Surface samples per knot span for the extents of a spline body with no cached wire, and
    /// the most along one direction of a face.
    const spline_extent_per_span = 64;
    const spline_extent_side = 256;

    /// Write the curved CSG result of `e` as one spline 3DSOLID per shell through `readXtSab`
    /// and `writeSabBody`, and set `n` to their count. Returns null when written, else the
    /// reason it declines. The caller then
    /// writes the B-surface polyfaces of `surfaces` and the cached wire. The extents grow by the
    /// points of that wire. When `readXtSab` declines, the reason starts with `wire_only` if no
    /// B-surface face meshes, so `readBSurfaces` stops at the first face that meshes. The
    /// written solid takes no point of `surface_left`.
    pub fn splineCsg(cx: *Complete, w: anytype, e: Edge, lw: i16, owner: u32, detail: *?[]const u8, n: *usize) !?[]const u8 {
        var arena_state = std.heap.ArenaAllocator.init(cx.gpa);
        defer arena_state.deinit();
        const a = arena_state.allocator();
        const keep = cx.arena.allocator();
        const cr = try csgXt(a, cx.stream, cx.tree, e.off) orelse return "no_result";
        const got: XtSabBodies = readXtSab(a, &cr.x, cr.place, cx.k) catch |err| switch (err) {
            error.OutOfMemory => return error.OutOfMemory,
            else => .{ .declined = xtSabReason(err) },
        };
        const bodies = switch (got) {
            .declined => |why| {
                // A body whose B-surface faces all stay unmeshed is wire in the default export.
                // The reason says so for the report.
                const left = cx.surface_left;
                defer cx.surface_left = left;
                var bsurf = try readBSurfaces(cx.gpa, cx.stream, cx.tree, e.off, cx.k, cx.face_tol, &cx.surface_left, true);
                defer if (bsurf) |*r| r.deinit(cx.gpa);
                const meshed = if (bsurf) |r| for (r.faces.items) |f| {
                    if (f.mesh != null) break true;
                } else false else false;
                return if (meshed) try keep.dupe(u8, why) else try std.fmt.allocPrint(keep, "wire_only {s}", .{why});
            },
            .bodies => |bd| bd,
        };
        const ctx = cx.dctx;
        const frame = sweepFrame(cx.stream, cx.tree, e.off, cx.k);
        const placed_all = try a.alloc(SabBody, bodies.len);
        for (bodies, placed_all) |body, *placed| {
            placed.* = if (frame) |f| try sabMove(a, body, f.r, f.o) else body;
            try emit3dSolidPen(w, ctx.layer, lw, nodePen(cx.stream, e, ctx.class_record), cx.omit_hidden_layers, try cx.sabBody(placed.*, "td84", detail), owner);
        }
        if (bodies.len > 1) detail.* = try std.fmt.allocPrint(keep, "{s} bodies={d}", .{ detail.*.?, bodies.len });
        n.* = bodies.len;
        var why: WireDecline = .no_result;
        if (try readCsgWire(cx.gpa, cx.stream, cx.tree, e.off, cx.k, &why)) |wr0| {
            var wr = wr0;
            defer wr.deinit(cx.gpa);
            for (wr.lines) |l| for (wr.pts[l.first..][0..l.n]) |q| {
                grow3(ctx, q);
                try extAdd(ctx.ext, .{ .pt = q });
            };
        } else for (placed_all) |body| {
            // No cached wire: the extents grow by the body's vertices and by points of the
            // surface of each spline face, 64 per knot span (`sab_mesh.surfaceSamples`). A face
            // lies on its surface, and the control net can reach past it. A face trimmed to part
            // of its surface makes the box wider than the face.
            var pts: std.ArrayList([3]f64) = .empty;
            try pts.appendSlice(a, body.points);
            const read = for (body.faces) |f| {
                if (f.surface != .spline) continue;
                const samples = sab_mesh.surfaceSamples(a, f.surface.spline.sf, spline_extent_per_span, spline_extent_side) catch |err| switch (err) {
                    error.OutOfMemory => return error.OutOfMemory,
                    else => break false,
                };
                try pts.appendSlice(a, samples);
            } else true;
            // A surface that does not read: on a spun surface (solid.sweep.circle) its net of
            // quarter arcs has the surface's box, so the net bounds it. Another body stays out.
            if (!read) {
                if (!xtHas(&cr.x, main.xt_t.spun_surf)) continue;
                pts.clearRetainingCapacity();
                try pts.appendSlice(a, body.points);
                for (body.faces) |f| if (f.surface == .spline) try pts.appendSlice(a, f.surface.spline.sf.points);
            }
            for (pts.items) |q| {
                grow3(ctx, q);
                try extAdd(ctx.ext, .{ .pt = q });
            }
        }
        return null;
    }

    fn xtHas(x: *const main.Xt, t: u16) bool {
        for (x.order.items) |i| if (x.nodes.get(i)) |nd| if (nd.t == t) return true;
        return false;
    }

    /// Write the td85 `e` as one spline 3DSOLID per body of the XT of the td95 at `t95`, and
    /// set `n` to their count. `unsup_nodes.decodeAt` reads the td95 frame and its td114.
    /// Returns null when written, else the reason it declines. The extents are those of the
    /// td85 points `pts`.
    pub fn splineTd95(cx: *Complete, w: anytype, e: Edge, t95: usize, pts: []const [3]f64, lw: i16, owner: u32, detail: *?[]const u8, n: *usize) !?[]const u8 {
        var arena_state = std.heap.ArenaAllocator.init(cx.gpa);
        defer arena_state.deinit();
        const a = arena_state.allocator();
        const sr = switch (unsup_nodes.decodeAt(cx.stream, t95, .{ .mesh = e.off })) {
            .solid => |q| q,
            .refused => |f| return try std.fmt.allocPrint(cx.arena.allocator(), "td95_{s}", .{@tagName(f.category)}),
            else => return "td95_type",
        };
        const r = [3][3]f64{ sr.rot[0..3].*, sr.rot[3..6].*, sr.rot[6..9].* };
        const o = scale3(sr.origin, cx.k);
        const cr = try csgXtAt(a, cx.stream, sr.cache_offset) orelse return "no_result";
        const got = readXtSab(a, &cr.x, cr.place, cx.k) catch |err| {
            if (err == error.OutOfMemory) return error.OutOfMemory;
            return xtSabReason(err);
        };
        const bodies = switch (got) {
            .declined => |why| return try cx.arena.allocator().dupe(u8, why),
            .bodies => |bd| bd,
        };
        const ctx = cx.dctx;
        for (bodies) |body| try emit3dSolidPen(w, ctx.layer, lw, matchSolidPen(cx.stream, e, cx.dctx.class_record), cx.omit_hidden_layers, try cx.sabBody(try sabMove(a, body, r, o), "td85", detail), owner);
        if (bodies.len > 1) detail.* = try std.fmt.allocPrint(cx.arena.allocator(), "{s} bodies={d}", .{ detail.*.?, bodies.len });
        n.* = bodies.len;
        for (pts) |q| {
            grow3(ctx, q);
            try extAdd(ctx.ext, .{ .pt = q });
        }
        return null;
    }

    /// Write the CSG result of `e`, whose shells `readCsg` facets, as one spline 3DSOLID per
    /// shell through `readXtSab`, and set `n` to their count. Returns null when written, else
    /// the reason it declines. The entity
    /// and the extents are those of `solids`, so only the ACIS data differs from the default.
    pub fn splineFaceted(cx: *Complete, w: anytype, e: Edge, shells: []const CsgShell, lw: i16, owner: u32, detail: *?[]const u8, n: *usize) !?[]const u8 {
        var arena_state = std.heap.ArenaAllocator.init(cx.gpa);
        defer arena_state.deinit();
        const a = arena_state.allocator();
        const cr = try csgXt(a, cx.stream, cx.tree, e.off) orelse return "no_result";
        const got = readXtSab(a, &cr.x, cr.place, cx.k) catch |err| {
            if (err == error.OutOfMemory) return error.OutOfMemory;
            return xtSabReason(err);
        };
        const bodies = switch (got) {
            .declined => |why| return try cx.arena.allocator().dupe(u8, why),
            .bodies => |bd| bd,
        };
        const ctx = cx.dctx;
        const frame = sweepFrame(cx.stream, cx.tree, e.off, cx.k);
        for (bodies) |body| {
            const placed = if (frame) |f| try sabMove(a, body, f.r, f.o) else body;
            try emit3dSolidPen(w, ctx.layer, lw, matchSolidPen(cx.stream, e, cx.dctx.class_record), cx.omit_hidden_layers, try cx.sabBody(placed, "td84", detail), owner);
        }
        if (bodies.len > 1) detail.* = try std.fmt.allocPrint(cx.arena.allocator(), "{s} bodies={d}", .{ detail.*.?, bodies.len });
        n.* = bodies.len;
        for (shells) |sh| for (sh.v) |q| {
            bboxGrow(ctx.bbox, q[0], q[1]);
            growZ(ctx, q[2]);
            try extAdd(ctx.ext, .{ .pt = q });
        };
        return null;
    }

    /// Write the extrusion `e` through `extrudeSab`, one spline 3DSOLID per body. Returns null
    /// with `detail` set when written, and null with `detail` unset when every side is straight.
    /// Else it returns the reason it declines. The extents grow by the shell points `vs` of the
    /// default export, as in `appendBlockSolid`.
    pub fn splineExtrude(cx: *Complete, w: anytype, e: Edge, vs: []const []const [3]f64, lw: i16, owner: u32, detail: *?[]const u8) !?[]const u8 {
        var arena_state = std.heap.ArenaAllocator.init(cx.gpa);
        defer arena_state.deinit();
        const a = arena_state.allocator();
        const got = try extrudeSab(a, cx.stream, cx.tree, e.off, cx.k, vs);
        const res = switch (got) {
            .straight => return null,
            .declined => |why| {
                cx.spline_count.td24[1] += 1;
                return try cx.arena.allocator().dupe(u8, why);
            },
            .bodies => |b| b,
        };
        if (res.bodies.len != vs.len) {
            cx.spline_count.td24[1] += 1;
            return "shell_count";
        }
        cx.spline_count.td24[0] += 1;
        const ctx = cx.dctx;
        for (res.bodies) |body| try emit3dSolidPen(w, ctx.layer, lw, matchSolidPen(cx.stream, e, cx.dctx.class_record), cx.omit_hidden_layers, try cx.sabBody(body, "td24", detail), owner);
        detail.* = try std.fmt.allocPrint(cx.arena.allocator(), "{s} bodies={d} lattice_off={e:.2}", .{ detail.*.?, res.bodies.len, res.off });
        for (vs) |v| for (v) |p| {
            bboxGrow(ctx.bbox, p[0], p[1]);
            growZ(ctx, p[2]);
            try extAdd(ctx.ext, .{ .pt = p });
        };
        return null;
    }

    /// Append `body` to the ACIS data with a new handle and return the handle. `detail` gets
    /// the counts of the report row, after the node type `td`.
    pub fn sabBody(cx: *Complete, body: SabBody, td: []const u8, detail: *?[]const u8) !u32 {
        var lo = body.points[0];
        var hi = body.points[0];
        var spline_faces: usize = 0;
        for (body.faces) |f| {
            const pts: []const [3]f64 = switch (f.surface) {
                .plane => &.{},
                .spline => |sp| sp.sf.points,
            };
            if (f.surface == .spline) spline_faces += 1;
            for (pts) |p| for (0..3) |i| {
                lo[i] = @min(lo[i], p[i]);
                hi[i] = @max(hi[i], p[i]);
            };
        }
        for (body.points) |p| for (0..3) |i| {
            lo[i] = @min(lo[i], p[i]);
            hi[i] = @max(hi[i], p[i]);
        };
        var spline_edges: usize = 0;
        for (body.edges) |ed| spline_edges += @intFromBool(ed.curve == .spline);
        const center = [3]f64{ (lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2, (lo[2] + hi[2]) / 2 };
        const ctx = cx.dctx;
        const h = ctx.gen.take();
        const start = ctx.sab.items.len;
        try writeSabBody(ctx.gpa, ctx.sab, body, center);
        try ctx.solids.append(ctx.gpa, .{ .handle = h, .start = start, .len = ctx.sab.items.len - start });
        detail.* = try std.fmt.allocPrint(cx.arena.allocator(), "{s} spline_solid faces={d} spline_faces={d} edges={d} spline_edges={d} vertices={d}", .{ td, body.faces.len, spline_faces, body.edges.len, spline_edges, body.points.len });
        return h;
    }

    /// Write each piece of the standalone td111 `e` as one SPLINE with its stored degree,
    /// knots, weights and control points. The points are in the frame of the scope, as for
    /// `meshOwner`. Returns the SPLINE count.
    pub fn nurbsCurve(cx: *Complete, w: anytype, ci: u32, e: Edge, lw: i16, owner: u32, status: *export_report.Status, reason: *?export_report.Reason, detail: *?[]const u8) !usize {
        const node = cx.stream[e.off..][0..@min(e.size, cx.stream.len - e.off)];
        const c = nurbs_nodes.decodeCurve(cx.gpa, node, .{}) catch |err| return cx.nurbsRefuse(ci, err, 0, .face, status, reason, detail);
        defer c.deinit(cx.gpa);
        const ctx = cx.dctx;
        const pen = nodePen(cx.stream, e, ctx.class_record);
        for (c.pieces) |p| {
            try w.print("0\nSPLINE\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\n{s}\n6\nByLayer\n370\n{d}\n", .{ ctx.gen.take(), owner, ctx.layer, lw });
            try writePen(w, pen);
            try nurbs_nodes.writeSplineBody(w, p, cx.k);
            for (p.points) |q0| {
                const q = [3]f64{ cx.k * q0[0], cx.k * q0[1], cx.k * q0[2] };
                grow3(ctx, q);
                try extAdd(ctx.ext, .{ .pt = q });
            }
        }
        detail.* = try std.fmt.allocPrint(cx.arena.allocator(), "td111 pieces={d}", .{c.pieces.len});
        return c.pieces.len;
    }

    /// The omitted row of a td111 or td113 that `nurbs_nodes` refuses. A resource refusal
    /// also gets a `mesh_budget` diagnostic with the row detail. `limit` and `budget` are the
    /// mesh point limit of a td113.
    pub fn nurbsRefuse(cx: *Complete, ci: u32, err: nurbs_nodes.Error, limit: usize, budget: BSurfBudget, status: *export_report.Status, reason: *?export_report.Reason, detail: *?[]const u8) !usize {
        if (err == error.OutOfMemory) return error.OutOfMemory;
        const a = cx.arena.allocator();
        const td = cx.tree.td[ci];
        const lim = nurbs_nodes.Limits{};
        const cat = nurbs_nodes.category(err);
        status.* = .omitted;
        reason.* = switch (cat) {
            .missing_decoder => .missing_decoder,
            .missing_topology => .missing_topology,
            .missing_placement => .missing_placement,
            .resource_limit => .resource_limit,
        };
        detail.* = switch (err) {
            error.TooManyPoints, error.ToleranceNotReached => try std.fmt.allocPrint(a, "td{d} {s}: the mesh within {d} mm needs more than {d} grid points. {d} is the {s} budget", .{ td, nurbs_nodes.reason(err), cx.face_tol, limit, limit, @tagName(budget) }),
            error.PieceLimit, error.PointLimit, error.RecordLimit => try std.fmt.allocPrint(a, "td{d} {s}: nurbs_nodes.Limits holds {d} pieces, {d} points per net and {d} records", .{ td, nurbs_nodes.reason(err), lim.max_pieces, lim.max_points, lim.max_records }),
            else => try std.fmt.allocPrint(a, "td{d} {s}", .{ td, nurbs_nodes.reason(err) }),
        };
        if (cat == .resource_limit) try cx.diag(.mesh_budget, ci, null, detail.*);
        return 0;
    }

    /// The row of the trim td111 `ci` of the td113 at stream offset `so`. The trim holds
    /// (u, v) parameters of its surface, so the export writes no entity for it. It is a
    /// `fallback` with rep `trim_of_surface` when the td113 has a `surface_mesh` row in the
    /// same container, block, layer and hidden state. The boundary of that polyface carries
    /// the trim. Its fidelity is the bound and deviation in the detail, copied from the td113
    /// row. Otherwise the trim is omitted. An omitted td113 gives its reason to the trim. A
    /// `resource_limit` trim gets its own `mesh_budget` diagnostic. Any other mismatch gives
    /// `missing_topology` with the cause in the detail. A `fallback` trim gets the `deviation`
    /// of the td113 row.
    pub fn trimRow(cx: *Complete, ci: u32, sc: *const CompleteScope, lname: ?[]const u8, so: usize, status: *export_report.Status, reason: *?export_report.Reason, detail: *?[]const u8, deviation: *?f64) !void {
        const a = cx.arena.allocator();
        const tree = cx.tree;
        status.* = .omitted;
        reason.* = .missing_topology;
        const t = tree.by_off.get(so).?;
        const cause: []const u8 = cause: {
            if (tree.parent[t] != tree.parent[ci]) break :cause "different_container";
            const ri = cx.owner_row.get(t) orelse break :cause "target_without_row";
            const r = cx.rows.items[ri];
            if (r.block != sc.block) break :cause "different_block";
            if (r.status == .omitted) {
                reason.* = r.reason;
                detail.* = try std.fmt.allocPrint(a, "trim of td113 {d}: target omitted. {s}", .{ so, r.detail orelse "" });
                if (r.reason == .resource_limit) try cx.diag(.mesh_budget, ci, null, detail.*);
                return;
            }
            if (r.status != .exact and r.status != .fallback) break :cause @tagName(r.status);
            const rep = r.representation orelse "";
            if (!std.mem.eql(u8, rep, "surface_mesh") and !std.mem.eql(u8, rep, "spline_solid")) break :cause "target_not_surface_mesh";
            // A hidden state that differs puts the trim on another off layer, so it is tested first.
            const hidden = if (sc.layer) |L| L.hidden else false;
            if (r.hidden != hidden or r.class_hidden != cx.classHidden(tree.off[ci]) or r.class_up != cx.up_hidden) break :cause "different_hidden_state";
            if (!std.mem.eql(u8, r.layer orelse "", lname orelse "") or (r.layer == null) != (lname == null)) break :cause "different_layer";
            status.* = .fallback;
            reason.* = .missing_dxf_mapping;
            detail.* = try std.fmt.allocPrint(a, "trim of td113 {d}: {s}", .{ so, r.detail.? });
            deviation.* = r.deviation;
            return;
        };
        detail.* = try std.fmt.allocPrint(a, "trim of td113 {d}: {s}", .{ so, cause });
    }

    /// Put in `uv_curves` each td111 that the address of a td113 owns and `trims` lacks. These
    /// are the trims of a td113 with a second trim td111 or more than 64 records. Their points
    /// are (u, v) parameters, so `trimRow` gives them the row of the omitted td113. The scan
    /// runs over the td76, td101, td111 and td114 records after the td113 that its own owner
    /// does not own. The address of the td113 is the owner of the first of them.
    pub fn uvCurves(cx: *Complete) !void {
        const s = cx.stream;
        const owner = struct {
            pub fn at(st: []const u8, o: usize) ?u64 {
                if (o + min_node_size > st.len) return null;
                const n = std.mem.readInt(u32, st[o..][0..4], .little);
                if (n < min_node_size or n > st.len - o) return null;
                return std.mem.readInt(u64, st[o + nurbs_nodes.owner_at ..][0..8], .little);
            }
        }.at;
        for (cx.tree.off, cx.tree.td) |o, td| {
            if (td != nurbs_nodes.surface_type) continue;
            const c = owner(s, o) orelse continue;
            var at = o + std.mem.readInt(u32, s[o..][0..4], .little);
            const addr = owner(s, at) orelse continue;
            if (addr == c) continue;
            while (owner(s, at)) |ow| : (at += std.mem.readInt(u32, s[at..][0..4], .little)) {
                const t = s[at + 25];
                if (ow == c or (t != 76 and t != 101 and t != nurbs_nodes.curve_type and t != nurbs_nodes.cache_type)) break;
                if (t == nurbs_nodes.curve_type and ow == addr and cx.trims.surfaceOf(at) == null) try cx.uv_curves.put(cx.gpa, at, o);
            }
        }
    }

    /// Write the B-surface faces of the CSG owner `ci` as polyface meshes. A refused face gets a
    /// `b_surface_refused` diagnostic. Returns the POLYLINE count and sets `note` to the row
    /// detail. With a meshed face the note ends with the largest `Mesh.proved` bound, or none
    /// when a face has no proved bound, the largest `Mesh.max_dist` and the sum of
    /// `Mesh.dropped`. The deviation stays `sampled` when one face has a sampled bound.
    /// With a meshed face `dev` is the largest `Mesh.deviation`, so `finish` gives the row its
    /// world occurrences.
    pub fn surfaces(cx: *Complete, w: anytype, ci: u32, e: Edge, lw: i16, owner: u32, note: *[]const u8, dev: *?f64) !usize {
        var r = try readBSurfaces(cx.gpa, cx.stream, cx.tree, e.off, cx.k, cx.face_tol, &cx.surface_left, false) orelse return 0;
        defer r.deinit(cx.gpa);
        if (r.faces.items.len == 0) return 0;
        const a = cx.arena.allocator();
        const pen = nodePen(cx.stream, e, cx.dctx.class_record);
        var written: usize = 0;
        var meshed: usize = 0;
        var deviation: f64 = 0;
        var sampled = false;
        var points: usize = 0;
        var budget: usize = 0;
        // `Mesh.proved` of every meshed face, null when one face has none.
        var proved: ?f64 = 0;
        var max_dist: f64 = 0;
        var dropped: usize = 0;
        for (r.faces.items) |f| {
            if (f.budget) |b| {
                try cx.diags.append(cx.gpa, try bsurfBudgetDiag(a, cx.tree.off[ci], cx.tree.td[ci], f.face, cx.face_tol, f.limit, b));
                budget += 1;
                continue;
            }
            const m = f.mesh orelse {
                const why: export_report.Reason = switch (f.category) {
                    .missing_decoder => .missing_decoder,
                    .missing_topology => .missing_topology,
                };
                try cx.diag(.b_surface_refused, ci, why, try std.fmt.allocPrint(a, "XT face {d}: {s}", .{ f.face, f.why }));
                continue;
            };
            written += try writePolyface(w, cx.dctx, m.pts, m.tris, lw, pen, owner);
            meshed += 1;
            points += m.pts.len;
            deviation = @max(deviation, m.deviation);
            if (m.bound == .sampled) sampled = true;
            proved = if (proved != null and m.proved != null) @max(proved.?, m.proved.?) else null;
            max_dist = @max(max_dist, m.max_dist);
            dropped += m.dropped;
        }
        if (meshed != 0) {
            cx.c.surface_faces += meshed;
            dev.* = deviation;
        }
        var nb: std.Io.Writer.Allocating = .init(a);
        try nb.writer.print("b_surface faces {d} of {d} meshed with {d} points, deviation {e:.3} mm {s}. {d} faces over the point budget and {d} other faces as wire", .{ meshed, r.faces.items.len, points, deviation, if (sampled) "sampled" else "exact", budget, r.other });
        if (meshed != 0) {
            if (proved) |p| try nb.writer.print(". proved bound {e:.3} mm", .{p}) else try nb.writer.writeAll(". proved bound none");
            try nb.writer.print(", loop distance {e:.3} mm, dropped {d} zero-area triangles", .{ max_dist, dropped });
        }
        note.* = nb.written();
        return written;
    }

    pub const Leaf = enum { written, declined, unmapped };

    pub fn decline(cx: *Complete, why: Declined) Leaf {
        cx.declined = why;
        return .declined;
    }

    /// A 2D locus (td17) as a POINT. The node is 120 bytes with one `(y, x)` pair at +104,
    /// at the same offset as the start point of a line (td2). A locus measured reads
    /// (y, x) = (-7302.809, 3264.373) mm, inside its document's extents.
    pub fn point(cx: *Complete, w: anytype, sc: *const CompleteScope, e: Edge) !Leaf {
        if (e.size != 120) return cx.decline(.point_size);
        const stream = cx.stream;
        const ctx = cx.dctx;
        const cr = ctx.class_record;
        const x = coord(stream, e.off + 112) * cx.k;
        const y = coord(stream, e.off + 104) * cx.k;
        if (!std.math.isFinite(x) or !std.math.isFinite(y)) return cx.decline(.point_nonfinite);
        const T = if (sc.layer) |L| try cx.lr.target(cx.gpa, stream, e, L) else null;
        const z = if (sc.layer != null) sc.layer_z else 0;
        try w.print("0\nPOINT\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\n{s}\n6\nByLayer\n370\n{d}\n", .{ ctx.gen.take(), sc.owner, if (T) |t| t.name() else "0", nodeLineweight(stream, e, cr) });
        try writePen(w, nodePen(stream, e, cr));
        try w.print("100\nAcDbPoint\n10\n{d:.6}\n20\n{d:.6}\n30\n{d:.6}\n", .{ x, y, z });
        if (T) |t| {
            bboxGrow(&cx.bbox, x, y);
            cx.lr.wrote(t, sc.layer.?, 17);
        } else try growRec(ctx.bbox, ctx.ext, x, y);
        cx.c.entities += 1;
        return .written;
    }

    /// Write the td9, td13 or td14 `e` that `unsupported_nodes.decodeAt` decodes. A td9 point
    /// is one POINT at `xyz` times `k`. Its z is the stored z, as for the 3D owners, so the
    /// layer elevation is left out. A td13 rounded rectangle is one closed SPLINE at z 0 with
    /// the native knots and the 18 points of `RoundedRect.nativeNet`. A td14 bitmap is one
    /// IMAGE by the contract of `unsupported_nodes.Image`. Model space writes on the layer
    /// target `T`. A block writes on layer 0. The container placement is the INSERT of the
    /// block. Returns false for a refusal and for other node types. `emitTo` then writes the
    /// omitted row with the refusal in its detail.
    pub fn unsupportedNode(cx: *Complete, w: anytype, sc: *const CompleteScope, e: Edge, T: ?*DxfLayer) !bool {
        if (e.td != unsup_nodes.locus_type and e.td != unsup_nodes.rbox_type and e.td != unsup_nodes.paint_type) return false;
        const stream = cx.stream;
        const ctx = cx.dctx;
        const cr = ctx.class_record;
        const k = cx.k;
        const layer = if (T) |t| t.name() else "0";
        const owner = if (T != null) H_BR_MODEL else sc.owner;
        const lw = nodeLineweight(stream, e, cr);
        switch (unsup_nodes.decodeAt(stream, e.off, .{ .plane_table = cx.plane_table })) {
            .point => |p| {
                const q = [3]f64{ p.xyz[0] * k, p.xyz[1] * k, p.xyz[2] * k };
                try w.print("0\nPOINT\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\n{s}\n6\nByLayer\n370\n{d}\n", .{ ctx.gen.take(), owner, layer, lw });
                try writePen(w, nodePen(stream, e, cr));
                try w.print("100\nAcDbPoint\n10\n{d:.6}\n20\n{d:.6}\n30\n{d:.6}\n", .{ q[0], q[1], q[2] });
                if (T != null) {
                    bboxGrow(&cx.bbox, q[0], q[1]);
                    if (!sc.layer.?.hidden) cx.zr = .{ @min(cx.zr[0], q[2]), @max(cx.zr[1], q[2]) };
                } else {
                    grow3(ctx, q);
                    try extAdd(ctx.ext, .{ .pt = q });
                }
            },
            .rounded_rect => |r| try emitRoundedRect(w, ctx, e, r, layer, owner, if (T != null) &cx.bbox else null),
            .image => |m| if (!try cx.image(w, sc, e, m, layer, owner, T != null)) return false,
            else => return false,
        }
        if (T) |t| cx.lr.wrote(t, sc.layer.?, e.td);
        cx.c.entities += 1;
        return true;
    }

    /// Write the image fill of `e` as one IMAGE clipped to its outline, at elevation `z`, and
    /// add its raster file. The fill pattern names a td 119 that holds the raster and whose
    /// name names the file. `imageFillFrame` places the image: one pixel along a row is the
    /// bottom edge over the pixel width, one up a column the left edge over the pixel height.
    /// The clip is the outline in pixels, counterclockwise from its lowest vertex, as in the
    /// reference of option.fill.image_applied. The outline grows `bbox`. False when the node
    /// has no image fill, or its raster, frame or outline does not read, or `Images.def`
    /// declines the raster.
    pub fn imageFill(cx: *Complete, w: anytype, e: Edge, layer: []const u8, z: f64, gen: *HandleGen, q: []Pt, bbox: *[4]f64) !bool {
        const stream = cx.stream;
        const def = fillResource(stream, cx.tree, e.off, cx.dctx.class_record, unsup_nodes.image_fill_type) orelse return false;
        const fr = imageFillFrame(stream, e, cx.k) orelse return false;
        const r = unsup_nodes.paintRaster(stream, def, .{}) catch return false;
        const m = fillOutline(stream, e, cx.k, q) orelse return false;
        const pw: f64 = @floatFromInt(r.width);
        const ph: f64 = @floatFromInt(r.height);
        const u = Pt{ .x = (fr[1].x - fr[0].x) / pw, .y = (fr[1].y - fr[0].y) / pw };
        const v = Pt{ .x = (fr[2].x - fr[0].x) / ph, .y = (fr[2].y - fr[0].y) / ph };
        const det = u.x * v.y - u.y * v.x;
        if (!(@abs(det) > 0)) return false;
        const n = m.len - 1;
        const px = try cx.arena.allocator().alloc([2]f64, n + 1);
        var area: f64 = 0;
        for (px[0..n], m[0..n], m[1..]) |*c, a, b| {
            const d = Pt{ .x = a.x - fr[0].x, .y = a.y - fr[0].y };
            c.* = .{ (d.x * v.y - d.y * v.x) / det - 0.5, (u.x * d.y - u.y * d.x) / det - 0.5 };
            area += a.x * b.y - b.x * a.y;
        }
        if ((area < 0) != (det < 0)) std.mem.reverse([2]f64, px[0..n]);
        var lo: usize = 0;
        for (px[0..n], 0..) |c, i| if (c[1] < px[lo][1] or (c[1] == px[lo][1] and c[0] < px[lo][0])) {
            lo = i;
        };
        std.mem.rotate([2]f64, px[0..n], lo);
        px[n] = px[0];
        const name = if (cx.name_table) |nt| nt.get(std.mem.readInt(u16, stream[def + 0x1a ..][0..2], .little)) else null;
        const di = switch (try cx.images.def(cx.gpa, gen, stream[r.at..][0..r.len], r.format, .{ r.width, r.height }, name)) {
            .def => |i| i,
            .declined => return false,
        };
        const use = Images.ImageUse{ .def = di, .image = gen.take(), .reactor = gen.take() };
        try cx.images.uses.append(cx.gpa, use);
        try emitImage(w, layer, H_BR_MODEL, use, cx.images.defs.items[di].handle, .{ fr[0].x, fr[0].y, z }, .{ u.x, u.y }, .{ v.x, v.y }, .{ r.width, r.height }, px);
        for (m) |p| bboxGrow(bbox, p.x, p.y);
        return true;
    }

    /// Write the IMAGE of the td14 `e` and add its raster file. A cropped td14 clips the IMAGE
    /// to its `cropCircle`, which `cropOutline` draws, or to its `cropBox`, which is not drawn.
    /// False when the crop is another one or `Images.def` declines the raster. `unsupportedRefusal` then gives the reason.
    pub fn image(cx: *Complete, w: anytype, sc: *const CompleteScope, e: Edge, m: unsup_nodes.Image, layer: []const u8, owner: u32, model: bool) !bool {
        return cx.imageWith(w, cx.dctx, sc, e, m, layer, owner, model);
    }

    /// `image` with the definition walk `ctx` that takes the handles and, in a block, the
    /// extents.
    pub fn imageWith(cx: *Complete, w: anytype, ctx: *const DefWalk, sc: *const CompleteScope, e: Edge, m: unsup_nodes.Image, layer: []const u8, owner: u32, model: bool) !bool {
        const r = m.raster;
        const ti = cx.tree.by_off.get(e.off);
        const crop = if (!m.cropped) null else if (ti) |i| cropCircle(cx.stream, cx.tree, i) else null;
        const box = if (!m.cropped or crop != null) null else if (ti) |i| cropBox(cx.stream, cx.tree, i, m.place, .{ r.width, r.height }) else null;
        if (m.cropped and crop == null and box == null) {
            try cx.images.why.put(cx.gpa, e.off, "image_cropped: the crop is other than one circle or one box in a td11 group beside a niap record");
            return false;
        }
        const bytes = cx.stream[r.at..][0..r.len];
        const di = switch (try cx.images.def(cx.gpa, ctx.gen, bytes, r.format, .{ r.width, r.height }, null)) {
            .def => |i| i,
            .declined => |why| {
                try cx.images.why.put(cx.gpa, e.off, why);
                return false;
            },
        };
        const use = Images.ImageUse{ .def = di, .image = ctx.gen.take(), .reactor = ctx.gen.take() };
        try cx.images.uses.append(cx.gpa, use);
        const k = cx.k;
        const pl = m.place;
        const z = if (model and cx.omit_hidden_layers and !onWorkingPlane(cx.stream, e.off)) sc.layer_z else 0;
        const lo = pl.toWorld(0, -pl.height);
        const su = k * pl.width / @as(f64, @floatFromInt(r.width));
        const sv = k * pl.height / @as(f64, @floatFromInt(r.height));
        var clip: [crop_points + 1][2]f64 = undefined;
        if (crop) |c| {
            for (clip[0..crop_points], 0..) |*q, i| q.* = cropPixel(pl, .{ r.width, r.height }, cropPoint(c.arc, i));
            clip[crop_points] = clip[0];
            try cx.crops.put(cx.gpa, c.group, pl);
        }
        try emitImage(w, layer, owner, use, cx.images.defs.items[di].handle, .{ lo[0] * k, lo[1] * k, z }, .{ pl.rot[0] * su, pl.rot[1] * su }, .{ pl.rot[3] * sv, pl.rot[4] * sv }, .{ r.width, r.height }, if (crop != null) &clip else if (box) |*b| b else null);
        // The header extent of annotation.bitmap.rotated_cropped is the td14 header rect.
        const t = pl.rect;
        const corners = if (crop != null or box != null)
            [_][2]f64{ .{ t[1], t[2] }, .{ t[3], t[2] }, .{ t[1], t[0] }, .{ t[3], t[0] } }
        else
            [_][2]f64{ pl.toWorld(0, 0), pl.toWorld(pl.width, 0), pl.toWorld(0, -pl.height), pl.toWorld(pl.width, -pl.height) };
        for (corners) |q| {
            if (model) {
                bboxGrow(&cx.bbox, q[0] * k, q[1] * k);
            } else {
                grow3(ctx, .{ q[0] * k, q[1] * k, 0 });
                try extAdd(ctx.ext, .{ .pt = .{ q[0] * k, q[1] * k, 0 } });
            }
        }
        return true;
    }

    /// The `unsupported_nodes` refusal of the node at `off` as `category +field`, or null when
    /// the module decodes it or has no decoder for its type. A td14 that decodes gives the
    /// `Images.def` reason of its missing IMAGE.
    /// `decodeAt` refuses td63, td81 and td122 by type alone. Their details keep the
    /// `unmappedDetail` text that the empty_target test pins.
    pub fn unsupportedRefusal(cx: *Complete, off: usize) !?[]const u8 {
        const td = cx.stream[off + unsup_nodes.type_at];
        switch (td) {
            9, 13, 14, 95 => {},
            else => return null,
        }
        return switch (unsup_nodes.decodeAt(cx.stream, off, .{ .plane_table = cx.plane_table })) {
            .refused => |f| try std.fmt.allocPrint(cx.arena.allocator(), "{s} +{d}", .{ @tagName(f.category), f.field }),
            .image => cx.images.why.get(off),
            else => null,
        };
    }

    /// The `detail` of a graphic node that writes nothing. It names the node type and what the
    /// export writes for that type. `emitTo` and `emptyTarget` append the `unsupported_nodes`
    /// refusal of the node.
    pub fn unmappedDetail(td: u8) []const u8 {
        return switch (td) {
            9 => "td9 3D locus: a POINT is written when unsupported_nodes decodes the node and the walk reaches it",
            // The test "a locus is a POINT, and a rounded rectangle is a graphic row" pins this
            // text. `emitTo` appends the `unsupported_nodes` refusal of the node.
            13 => "td13 rounded rectangle: not written. Only a node that unsupported_nodes decodes is written",
            14 => "td14 image: not written. Only a raster that Images.def accepts is written, as an IMAGE and its file",
            81 => "td81 light: no LIGHT writer",
            else => "",
        };
    }

    /// The model-space rules of the `exportDxf` layer walk for one 2D leaf.
    pub fn model2d(cx: *Complete, w: anytype, fr: CompleteFrame, sc: *const CompleteScope, e: Edge) !Leaf {
        const L = sc.layer.?;
        const stream = cx.stream;
        const ctx = cx.dctx;
        const cr = ctx.class_record;
        const k = cx.k;
        if (e.td == 10 and !fr.groups) {
            cx.c.declined_text += 1;
            return cx.decline(.text_outside_group);
        }
        var tbuf: [64]u8 = undefined;
        const text = if (e.td == 10 and fr.dim != 0) dimensionText(&tbuf, stream, cx.tree, fr.dim, e, k, ctx.feet_inches, false) else null;
        if (zeroLine(stream, e, k)) return cx.decline(.zero_length);
        if (fr.wall and e.td == 21 and e.size == 144 + 2 * 36) return cx.decline(.wall_axis);
        if (fr.wall and wallWeightless(stream, e, cr)) return cx.decline(.wall_weightless);
        if (if (fr.wall) wallComponent(stream, e, k, cr, ctx.mask_points, ctx.fills) else null) |piece| {
            const z: f64 = if (cx.omit_hidden_layers and !onWorkingPlane(stream, e.off)) sc.layer_z else 0;
            switch (piece) {
                .mask => |q| {
                    const T = try cx.lr.target(cx.gpa, stream, e, L);
                    if (!try emitNodeWipeout(w, stream, e, T.name(), nodeLineweight(stream, e, cr), q, .{ .v = z }, ctx.gen, H_BR_MODEL)) return cx.decline(.wall_plan);
                    for (q) |p| bboxGrow(&cx.bbox, p.x, p.y);
                    ctx.masked.* += 1;
                    LayerRule.source(T, L);
                },
                .solid => |q| {
                    const T = try cx.lr.target(cx.gpa, stream, e, L);
                    try emitSolid(w, T.name(), nodeLineweight(stream, e, cr), 255, q, z, ctx.gen, H_BR_MODEL);
                    for (q) |p| bboxGrow(&cx.bbox, p.x, p.y);
                    LayerRule.source(T, L);
                },
                .hatch => |q| {
                    const T = try cx.lr.target(cx.gpa, stream, e, L);
                    try emitHatch(w, T.name(), q, z, white_pattern_fill, ctx.gen, H_BR_MODEL);
                    try growPolyline(&cx.bbox, null, q[0 .. q.len - 1], true);
                    LayerRule.source(T, L);
                },
                .none => return cx.decline(.wall_plan),
            }
            cx.c.entities += 1;
            cx.planZ(L, sc.layer_z, e.off);
            return .written;
        }
        const bezier = bezierSpline(stream, cx.plane_table, e, k, ctx.points);
        const cubic = if (bezier == null) cubicSpline(stream, e, k, ctx.points) orelse openCubicSpline(stream, e, k, ctx.points) else null;
        const spans = if (bezier == null and cubic == null) polylineSpanSpline(stream, e, k, ctx.points) else null;
        if (bezier orelse cubic orelse spans) |curve| {
            const T = try cx.lr.target(cx.gpa, stream, e, L);
            if (if (ctx.fills) maskOutline(stream, e, k, cr, null, ctx.mask_points) else null) |q| {
                const z: Z = .{ .v = if (cx.omit_hidden_layers and !onWorkingPlane(stream, e.off)) sc.layer_z else 0 };
                if (try emitNodeWipeout(w, stream, e, T.name(), nodeLineweight(stream, e, cr), q, z, ctx.gen, H_BR_MODEL)) {
                    for (q) |p| bboxGrow(&cx.bbox, p.x, p.y);
                    ctx.masked.* += 1;
                    cx.c.entities += 1;
                }
            }
            if (if (ctx.fills) hatchColour(stream, e, cr) else null) |fc| {
                if (fc) |col| {
                    if (splineHatch(curve, ctx.mask_points)) |q| {
                        try emitHatch(w, T.name(), q, curve.z, col, ctx.gen, H_BR_MODEL);
                        ctx.hatched.* += 1;
                        cx.c.entities += 1;
                    } else ctx.hatch_declined.* += 1;
                } else ctx.hatch_declined.* += 1;
            }
            {
                // The curve takes the node's dash style, as `emitNode` gives the others.
                const saved_lt = setLineType(stream, e);
                defer main.cur_ltype = saved_lt;
                try emitSpline(w, T.name(), nodeLineweight(stream, e, cr), nodePen(stream, e, cr), curve, ctx.gen, H_BR_MODEL);
            }
            for (curve.ctrl) |p| bboxGrow(&cx.bbox, p.x, p.y);
            cx.lr.wrote(T, L, 21);
            cx.c.entities += 1;
            return .written;
        }
        if ((e.td == 5 or e.td == 21) and !verticesInHeaderBox(stream, e)) return cx.decline(.outside_header_box);
        const T = try cx.lr.target(cx.gpa, stream, e, L);
        const lw = nodeLineweight(stream, e, cr);
        if (cx.filled_classes) |fc| {
            if (e.td == 3 and e.size == 188 and
                fc.contains(std.mem.readInt(u16, stream[e.off + 0x20 ..][0..2], .little)) and
                boxCorners(stream, e.off, k, ctx.points[0..4]))
            {
                try emitSolid(w, T.name(), lw, 256, ctx.points[0..4], sc.layer_z, ctx.gen, H_BR_MODEL);
                for (ctx.points[0..4]) |p| bboxGrow(&cx.bbox, p.x, p.y);
                cx.lr.wrote(T, L, 3);
                cx.planZ(L, sc.layer_z, e.off);
                cx.c.entities += 1;
                return .written;
            }
        }
        if (ctx.fills and foregroundBox(stream, e, k, ctx.points[0..4])) {
            try emitSolid(w, T.name(), lw, 7, ctx.points[0..4], sc.layer_z, ctx.gen, H_BR_MODEL);
            for (ctx.points[0..4]) |p| bboxGrow(&cx.bbox, p.x, p.y);
            cx.lr.wrote(T, L, 3);
            cx.planZ(L, sc.layer_z, e.off);
            cx.c.entities += 1;
            return .written;
        }
        const fz: f64 = if (cx.omit_hidden_layers and !onWorkingPlane(stream, e.off)) sc.layer_z else 0;
        const fills: usize = if (!ctx.fills or text != null) 0 else if (try cx.imageFill(w, e, T.name(), fz, ctx.gen, ctx.mask_points, &cx.bbox)) 1 else try emitModelFills(w, stream, e, k, cr, T.name(), ctx.mask_points, &cx.bbox, ctx.gen, ctx.masked, ctx.hatched, ctx.hatch_declined, cx.tree, cx.name_table, .{ .v = fz });
        cx.c.entities += fills;
        if (fills != 0) {
            LayerRule.source(T, L);
            cx.planZ(L, sc.layer_z, e.off);
        }
        if (unstrokedLine(stream, e, cr)) return if (fills != 0) .written else cx.decline(.unstroked);
        if (fills != 0 and unstroked(stream, e, cr)) return .written;
        if (weightless(stream, e, cr)) |wl| switch (wl) {
            .fill => if (fills != 0) return .written,
            .nothing => if (ctx.match) return cx.decline(.weightless),
        };
        if (try emitNode(w, stream, e, text, T.name(), lw, nodePen(stream, e, cr), cx.omit_hidden_layers, ctx.points, ctx.nn, &cx.bbox, null, ctx.size_bad, ctx.curve_bad, ctx.gen, k, ctx.ascent, sc.layer_z, H_BR_MODEL, false)) {
            if (lw == -3) ctx.lw_unknown.* += 1;
            cx.lr.wrote(T, L, e.td);
            cx.planZ(L, sc.layer_z, e.off);
            cx.c.entities += 1;
            if (e.td == 2 or e.td == 6) {
                if (endMarkers(stream, cx.tree, e.off)) |ms| {
                    const mz: Z = .{ .v = if (cx.omit_hidden_layers and !onWorkingPlane(stream, e.off)) sc.layer_z else 0 };
                    cx.c.entities += try writeEndMarkers(w, stream, e, ms, T.name(), lw, nodePen(stream, e, cr), cx.omit_hidden_layers, k, cx.layer_scale, mz, ctx.gen, ctx.nn, H_BR_MODEL);
                }
            }
            return .written;
        }
        if (try cx.unsupportedNode(w, sc, e, T)) return .written;
        if (fills != 0) return .written;
        return if (completeMapped2d(e.td)) cx.decline(.not_written) else .unmapped;
    }

    /// Write the crop circle `e` of the td14 placed by `pl` as one closed LWPOLYLINE of
    /// `crop_points` vertices with no fill, as annotation.bitmap.rotated_cropped draws it.
    pub fn cropOutline(cx: *Complete, w: anytype, sc: *const CompleteScope, e: Edge, pl: unsup_nodes.PaintPlacement) !Leaf {
        const stream = cx.stream;
        const ctx = cx.dctx;
        const cr = ctx.class_record;
        const a = arcGeom(stream, e.off, e.size, 1) orelse return cx.decline(.not_written);
        var pts: [crop_points]Pt = undefined;
        for (&pts, 0..) |*p, i| {
            const q = cropPoint(a, i);
            const g = pl.toWorld(q[0], q[1]);
            p.* = .{ .x = g[0] * cx.k, .y = g[1] * cx.k };
        }
        const lw = nodeLineweight(stream, e, cr);
        const pen = nodePen(stream, e, cr);
        if (sc.layer) |L| {
            const T = try cx.lr.target(cx.gpa, stream, e, L);
            const z: Z = .{ .v = if (cx.omit_hidden_layers and !onWorkingPlane(stream, e.off)) sc.layer_z else 0 };
            try emitLwPolyline(w, T.name(), lw, pen, true, &pts, true, z, ctx.gen, ctx.nn, H_BR_MODEL);
            for (pts) |p| bboxGrow(&cx.bbox, p.x, p.y);
            cx.lr.wrote(T, L, e.td);
            cx.planZ(L, sc.layer_z, e.off);
        } else {
            try emitLwPolyline(w, "0", lw, pen, true, &pts, true, .{ .v = 0 }, ctx.gen, ctx.nn, sc.owner);
            for (pts) |p| try growRec(ctx.bbox, ctx.ext, p.x, p.y);
        }
        cx.c.entities += 1;
        return .written;
    }

    /// Grows the z range of the extent by the elevation `z` of a 2D object of `L`, as the
    /// extents of ix.planar.18e402f11398 and ix.planar.d064e8d18eb2 show. The match export
    /// takes its header z from the default export's extent run, so that run grows it too.
    /// The references of building.roof.two_edges (240..413.54) and building.roof.hip
    /// (3000..5554.84) leave out the plan of a roof that has a 3D body, and
    /// ix.planar.76a55dfa0e99 (0..0) leaves out a node on a working plane. A group takes
    /// `has3d` from any child, so it is skipped as the walk's `hybrid` frame skips it.
    pub fn planZ(cx: *Complete, L: *const DxfLayer, z: f64, off: usize) void {
        if (L.hidden or onWorkingPlane(cx.stream, off)) return;
        if (cx.tree.by_off.get(off)) |i| {
            var p = cx.tree.parent[i];
            while (p != Tree.no_node) : (p = cx.tree.parent[p]) if (cx.tree.td[p] != 11 and isGraphic(cx.tree.td[p]) and cx.has3d[p]) return;
        }
        cx.zr = .{ @min(cx.zr[0], z), @max(cx.zr[1], z) };
    }

    /// Grows the z range of the extent by the height of roof `off` (td71) of `L`, which holds no
    /// 3D body. The roof rises from its base at +248 by its thickness at +204 plus the run times
    /// rise (+222) over run (+230). The run is the distance from the upslope point (y, x) at +188
    /// to the edge between the points at +156 and +172. The match references of
    /// building.roof_face.single (0..2309.4) and spatial.floor.legacy (0..200) count that height
    /// and hold no 3D.
    pub fn roofZ(cx: *Complete, L: *const DxfLayer, layer_z: f64, off: usize) void {
        const s = cx.stream;
        if (L.hidden or off + 256 > s.len or std.mem.readInt(u32, s[off..][0..4], .little) < 256) return;
        const a = Pt{ .x = coord(s, off + 164), .y = coord(s, off + 156) };
        const b = Pt{ .x = coord(s, off + 180), .y = coord(s, off + 172) };
        const u = Pt{ .x = coord(s, off + 196), .y = coord(s, off + 188) };
        const len = std.math.hypot(b.x - a.x, b.y - a.y);
        const run_ratio = coord(s, off + 230);
        const dist = if (len > 0) @abs((b.x - a.x) * (u.y - a.y) - (b.y - a.y) * (u.x - a.x)) / len else 0;
        const rise = if (run_ratio != 0) dist * coord(s, off + 222) / run_ratio else 0;
        const lo = layer_z + coord(s, off + 248) * cx.k;
        const hi = lo + (coord(s, off + 204) + rise) * cx.k;
        if (!std.math.isFinite(lo) or !std.math.isFinite(hi)) return;
        cx.zr = .{ @min(cx.zr[0], lo, hi), @max(cx.zr[1], lo, hi) };
    }

    /// Writes a td5 triangle or quad whose fill RGB is 000000 as one `SOLID` of colour 7 in
    /// place of its outline. 14 section-elevation line groups measured hold a triangle with
    /// fill 0x0106, and the reference draws each as a SOLID alone. No rosetta reference holds a
    /// black fill.
    pub fn blackSolid(cx: *Complete, w: anytype, sc: *const CompleteScope, e: Edge) !bool {
        const ctx = cx.dctx;
        const t = cx.colours orelse return false;
        const f = nodeFill(cx.stream, e, ctx.class_record) orelse return false;
        if (f.pattern != 2 or f.own_pattern != 2 or t.rgb(f.colour) != 0x000000) return false;
        const q = fillOutline(cx.stream, e, cx.k, ctx.mask_points) orelse return false;
        if (q.len != 4 and q.len != 5) return false;
        const quad = [4]Pt{ q[0], q[1], q[2], q[q.len - 2] };
        try emitSolid(w, "0", nodeLineweight(cx.stream, e, ctx.class_record), 7, &quad, ctx.plan_z, ctx.gen, sc.owner);
        for (quad) |p| try growRec(ctx.bbox, ctx.ext, p.x, p.y);
        cx.c.entities += 1;
        return true;
    }

    /// The block rules of `emitContainerDefinition` for one 2D leaf.
    pub fn block2d(cx: *Complete, w: anytype, fr: CompleteFrame, sc: *const CompleteScope, e: Edge) !Leaf {
        const stream = cx.stream;
        const ctx = cx.dctx;
        const cr = ctx.class_record;
        var tbuf: [64]u8 = undefined;
        const text = if (e.td == 10 and fr.dim != 0) dimensionText(&tbuf, stream, cx.tree, fr.dim, e, cx.k, ctx.feet_inches, true) else null;
        // An object on a working plane keeps z 0, as on the layer walk (`model2d`).
        const plan_z = ctx.plan_z;
        defer ctx.plan_z = plan_z;
        if (onWorkingPlane(stream, e.off)) ctx.plan_z = 0;
        // The arcs an angular dimension stores do not draw its measured side; the export draws
        // that arc in their place (`writeAngularArc`).
        if (e.td == 6 and fr.dim != 0) if (cx.tree.by_off.get(fr.dim)) |di| if (angularDimension(stream, cx.tree, di, cx.k) != null) return cx.decline(.dimension_arc);
        if (zeroLine(stream, e, cx.k)) return cx.decline(.zero_length);
        if (try emitBlockCurve(w, ctx, e, sc.owner, true)) |n| {
            cx.c.entities += n;
            return .written;
        }
        var corners: [4]Pt = undefined;
        if (ctx.fills and foregroundBox(stream, e, cx.k, &corners)) {
            try emitSolid(w, "0", nodeLineweight(stream, e, cr), 7, &corners, ctx.plan_z, ctx.gen, sc.owner);
            for (corners) |p| try growRec(ctx.bbox, ctx.ext, p.x, p.y);
            cx.c.entities += 1;
            return .written;
        }
        if (cx.omit_hidden_layers and e.td == 5 and try cx.blackSolid(w, sc, e)) return .written;
        const fills = if (text != null) 0 else try emitBlockMask(w, ctx, e, sc.owner, null) + try emitBlockHatch(w, ctx, e, sc.owner);
        cx.c.entities += fills;
        if (unstrokedLine(stream, e, cr)) return if (fills != 0) .written else cx.decline(.unstroked);
        if (fills != 0 and unstroked(stream, e, cr)) return .written;
        if (weightless(stream, e, cr)) |wl| switch (wl) {
            .fill => if (fills != 0) return .written,
            .nothing => if (ctx.match) return cx.decline(.weightless),
        };
        const lw = nodeLineweight(stream, e, cr);
        var moved: [140]u8 = undefined;
        var src = stream;
        var at = e;
        // Vectorworks takes $EXTMIN/$EXTMAX from the stored leaders, as written outside a `*D`
        // block. annotation.dimension.linear reaches x 428 by the leader end.
        if (fr.dim != 0) if (cx.dim_ends) |de| switch (dimensionLine(stream, e, de)) {
            .keep => {},
            .drop => {
                try growLine(ctx, stream, e, cx.k);
                return cx.decline(.dimension_leader);
            },
            .x => |x| {
                try growLine(ctx, stream, e, cx.k);
                moved = stream[e.off..][0..140].*;
                std.mem.writeInt(u64, moved[112..120], @bitCast(x[0]), .little);
                std.mem.writeInt(u64, moved[128..136], @bitCast(x[1]), .little);
                src = &moved;
                at.off = 0;
            },
        };
        // Everything in a dimension's `*D` block is ByBlock, 62 0, as Vectorworks writes it.
        if (try emitNode(w, src, at, text, "0", lw, if (fr.dim != 0) Pen{ .vw = 0, .aci = 0, .rgb = null } else nodePen(stream, e, cr), cx.omit_hidden_layers, ctx.points, ctx.nn, ctx.bbox, ctx.ext, ctx.size_bad, ctx.curve_bad, ctx.gen, cx.k, ctx.ascent, ctx.plan_z, sc.owner, false)) {
            if (lw == -3) ctx.lw_unknown.* += 1;
            cx.c.entities += 1;
            return .written;
        }
        if (try cx.unsupportedNode(w, sc, e, null)) return .written;
        if (fills != 0) return .written;
        return if (completeMapped2d(e.td)) cx.decline(.not_written) else .unmapped;
    }

    pub fn growLine(ctx: anytype, stream: []const u8, e: Edge, k: f64) !void {
        try growRec(ctx.bbox, ctx.ext, coord(stream, e.off + 112) * k, coord(stream, e.off + 104) * k);
        try growRec(ctx.bbox, ctx.ext, coord(stream, e.off + 128) * k, coord(stream, e.off + 120) * k);
    }

    /// Write the children of `sc.root` and of every container below it.
    pub fn walk(cx: *Complete, w: anytype, sc: *const CompleteScope, hybrid: bool) !void {
        const tree = cx.tree;
        const stream = cx.stream;
        cx.frames.clearRetainingCapacity();
        try cx.frames.append(cx.gpa, .{ .node = sc.root, .hybrid = hybrid, .groups = true, .dim = if (tree.td[sc.root] == 63) tree.off[sc.root] else 0, .wall = false, .wall_products = false, .alternate = false });
        while (cx.frames.pop()) |fr| {
            var children = tree.children(fr.node);
            while (children.next_()) |ci| {
                const td = tree.td[ci];
                const off = tree.off[ci];
                if (td == 0 or td == 16) continue;
                // A reference draws no text of a plug-in data group: 15 of 19 sheet-number texts
                // measured sit in a `gorp` group, and 2 of 4 others in a group with `+0x2f` 0x12.
                if (td == 10 and fr.data) {
                    cx.c.declined_text += 1;
                    continue;
                }
                var e = Edge{ .owner = 0, .off = off, .td = td, .size = std.mem.readInt(u32, stream[off..][0..4], .little) };
                if (td == 5 and e.size >= 144) e.frame_at = planeFrameAt(stream, cx.plane_table, off) orelse 0;
                if (td == 3 and e.size == 188) e.frame_at = tiltedFrameAt(stream, cx.plane_table, off) orelse 0;
                const hide = fr.class_hidden or (cx.classHidden(off) orelse false) or (td == boundary_rep_node and cx.csgBodyHidden(ci));
                cx.up_hidden = fr.class_hidden;
                if (td == 15 or td == parametric_node or complete3d(td)) {
                    try cx.emit(w, hide, fr, sc, ci, e);
                    continue;
                }
                if (isPrGroup(td)) {
                    // A container that is not a graphic object holds settings and records. It is walked
                    // when a 3D owner or a 3D instance is below it.
                    if (!isGraphic(td) and td != 31 and !cx.has3d[ci]) {
                        cx.c.metadata += 1;
                        continue;
                    }
                    if (td == 11 and cx.crops.contains(ci)) {
                        var nf = fr;
                        nf.node = ci;
                        nf.class_hidden = hide;
                        try cx.frames.append(cx.gpa, nf);
                        continue;
                    }
                    if (!sc.turned and !(hide and cx.omit_hidden) and cx.dimensionBlock(ci)) {
                        try cx.group(w, sc, ci, e, hide, false);
                        continue;
                    }
                    if (td == 63 and cx.draws[ci] & 15 == 0 and !fr.hybrid and !fr.alternate) try cx.emptyDimension(sc, ci);
                    if (td == 11 and cx.omit_hidden_layers and fr.node == sc.root and tree.td[sc.root] == parametric_node and try cx.copyGroup(ci)) continue;
                    const in_group = cx.omit_hidden_layers and sc.block != null and tree.td[sc.root] == 11;
                    if ((sc.layer != null or in_group) and !(hide and cx.omit_hidden) and cx.groupBlock(ci)) {
                        try cx.group(w, sc, ci, e, hide, false);
                        continue;
                    }
                    var nf = fr;
                    nf.node = ci;
                    nf.class_hidden = hide;
                    if (td == 11) {
                        if (sc.block != null and fr.node == sc.root and tree.td[sc.root] == 16 and componentGroup(stream, off)) nf.alternate = true;
                        if (tree.td[sc.root] == parametric_node and componentGroup(stream, off)) nf.component = true;
                        if (fr.node == sc.root and tree.td[sc.root] == parametric_node and holdsPlugin(tree, sc.root)) nf.alternate = true;
                        if (tree.td[sc.root] == parametric_node and pluginDataGroup(tree, stream, ci)) nf.data = true;
                        nf.wall = false;
                        nf.wall_products = false;
                        // The match reference writes a drawn td11 inside a plug-in or symbol
                        // block as its own Group block; one plug-in measured places 218.
                        // The `*D` block of a dimension holds the entities of its group flat.
                        // A group that holds 3D in a hybrid symbol draws its 2D beside the 3D: the
                        // match reference writes the 16 boxes of one such group (with its 3 solids)
                        // and the 6 outlines and masks of another (with its 93) in their Group
                        // blocks. The symbol's own 2D, outside such groups, stays its plan view.
                        if (cx.omit_hidden_layers and sc.block != null and tree.td[sc.root] != 63 and !nf.alternate and !nf.component and !nf.data and !(hide and cx.omit_hidden) and cx.groupContent(ci, true)) {
                            try cx.group(w, sc, ci, e, hide, nf.hybrid and !(tree.td[sc.root] == 16 and cx.has3d[ci]));
                            continue;
                        }
                    } else {
                        // A graphic object that draws 3D, such as a wall, a slab or a roof, also
                        // stores its plan. Its 2D children are that plan.
                        nf.hybrid = fr.hybrid or (isGraphic(td) and cx.has3d[ci]);
                        nf.groups = fr.groups and td == 63;
                        nf.dim = if (nf.groups) off else 0;
                        nf.wall = td == 68;
                        if (td == 71 and !cx.has3d[ci]) if (sc.layer) |L| cx.roofZ(L, sc.layer_z, off);
                        nf.wall_products = td == 68 and wallHasGroupProducts(tree, off);
                    }
                    try cx.frames.append(cx.gpa, nf);
                    continue;
                }
                if (td == layer_link_node and sc.layer != null and !cx.sheet_active) {
                    try cx.layerLink(w, sc, ci, e);
                    continue;
                }
                if (!isGraphic(td)) {
                    cx.c.metadata += 1;
                    continue;
                }
                try cx.emit(w, hide, fr, sc, ci, e);
            }
        }
    }

    /// Whether td11 group `ci` directly in a plug-in has an earlier sibling group with the same
    /// `meshGroupKey`. A stairs plug-in measured holds two td11 groups of 41 td40 meshes
    /// each. Their records differ in ids, GUIDs and links. The reference writes the
    /// 41 polyfaces once. The td40 meshes of the copy are skipped as `alternate_2d`.
    pub fn copyGroup(cx: *Complete, ci: u32) !bool {
        const tree = cx.tree;
        const key = (try cx.groupKey(ci)) orelse return false;
        var sib = tree.children(tree.parent[ci]);
        while (sib.next_()) |s| {
            if (s == ci) return false;
            if (tree.td[s] != 11 or (try cx.groupKey(s)) != key) continue;
            var it = tree.walk(ci);
            while (it.next_()) |d| if (tree.td[d] == 40) try cx.skip(d, .alternate_2d);
            return true;
        }
        return false;
    }

    pub fn groupKey(cx: *Complete, i: u32) !?u64 {
        if (cx.group_keys.get(i)) |k| return k;
        const k = try meshGroupKey(cx.gpa, cx.stream, cx.tree, i);
        try cx.group_keys.put(cx.gpa, i, k);
        return k;
    }

    /// Add the omitted row of a td63 dimension header `ci` whose descendants write nothing. The
    /// 848-byte td63 record holds the measurement of a DIMENSION, and the complete export has no
    /// DIMENSION writer. Every td63 of the corpus holds a td11 group with 5 lines and 1 text, and
    /// those children write. The detail counts the descendants by td.
    pub fn emptyDimension(cx: *Complete, sc: *const CompleteScope, ci: u32) !void {
        const tree = cx.tree;
        var by_td = [_]usize{0} ** 256;
        var it = tree.walk(ci);
        while (it.next_()) |i| {
            if (i != ci and tree.td[i] != 0) by_td[tree.td[i]] += 1;
        }
        var d: std.Io.Writer.Allocating = .init(cx.arena.allocator());
        try d.writer.writeAll("td63 dimension: no DIMENSION writer, descendants");
        var any = false;
        for (by_td, 0..) |c, td| if (c != 0) {
            try d.writer.print(" td{d}:{d}", .{ td, c });
            any = true;
        };
        if (!any) try d.writer.writeAll(" none");
        try cx.row(ci, .graphic, sc, if (sc.layer) |L| L.name() else null, .omitted, .missing_dxf_mapping, d.written(), null);
    }

    /// Whether node `td` in frame `fr` is a 3D body in a component group of a plug-in. Vectorworks
    /// leaves these bodies out of its 3D exports and its header extent. building.window.free
    /// holds a 910 x 4000 x 1810 box in a group tagged `gchw` and a 910 x 100 x 1810 box in a
    /// group tagged `ggcw`. Its OBJ export holds the other 3 bodies, and they span the header
    /// extent of its DXF exports.
    pub fn componentBody(fr: CompleteFrame, td: u8) bool {
        return fr.component and complete3d(td);
    }

    /// Whether node `td` is a 3D body of a hidden class in a symbol definition. The header extent
    /// of Vectorworks counts it. ix.mech.hybrid-2d-3d-class-override holds one in class
    /// Rosetta-3D in a definition that draws 2D and 3D, and its reference extent spans it with the
    /// class hidden or shown. container.symbol.hidden_class_3d holds one in class
    /// Rosetta-Hidden-H in a 3D-only definition, and its reference EXTMIN x is 500 from that body.
    pub fn symbolHidden3d(cx: *const Complete, hide: bool, sc: *const CompleteScope, td: u8) bool {
        return hide and sc.layer == null and complete3d(td) and cx.tree.td[sc.root] == 16;
    }

    /// Write node `ci` to `held` and copy it with `writeTagged`. A node of a hidden class or of
    /// a hidden design layer goes on an off layer, and its geometry leaves the extents as
    /// they were, unless `symbolHidden3d` holds. So does a body for which `componentBody` holds.
    pub fn emit(cx: *Complete, w: anytype, hide: bool, fr: CompleteFrame, sc: *const CompleteScope, ci: u32, e: Edge) !void {
        if (hide and cx.omit_hidden) {
            if (e.td == 15) {
                if (cx.target(ci)) |t| try cx.skip(t, .hidden_class);
            } else if (e.td == parametric_node or complete3d(e.td)) try cx.skip(ci, .hidden_class);
            return;
        }
        // A plug-in measured stores its mesh drawing twice, with 7804 of its 15608 td40 in
        // gorp groups. The reference holds 10548 polyface meshes and leaves those
        // copies out. Each Plant plug-in holds its n plant instances directly, n copies in a gles
        // group and 1 more in a gorp group. The reference writes the direct n only.
        if (cx.omit_hidden_layers and fr.data) {
            if (e.td == 15) {
                cx.c.alternate_2d += 1;
                if (cx.target(ci)) |t| try cx.skip(t, .alternate_2d);
                return;
            }
            if (complete3d(e.td)) return cx.skip(ci, .alternate_2d);
        }
        if (cx.omit_hidden_layers and hiddenAtMedium3d(cx.stream, cx.tree.off[ci], e.td)) return cx.skip(ci, .alternate_2d);
        // A hidden class that `hiddenClass` cannot find, such as the class of an instance
        // above a definition's content, leaves the content on the off layer.
        const hidden_class = if (hide and cx.freeze_hidden) cx.hiddenClass(ci) else null;
        const frozen = hidden_class != null;
        const off = (hide and !frozen) or (if (sc.layer) |L| L.hidden else false);
        // On a Top/Plan layer `PlanWriter` writes the 2D. A 3D body that Vectorworks keeps on
        // the layer stays there. Every other one goes on the off layer `<layer> (3D)`.
        var three_d = false;
        if (sc.plan and (!off or !cx.omit_hidden_layers)) {
            const placed = e.td == 15 or e.td == parametric_node;
            // `emitTo` counts a 2D node of an alternate or hybrid frame and writes nothing.
            const alt = fr.alternate or fr.hybrid;
            if (!placed and !complete3d(e.td)) {
                if (!alt and cx.planWrote(sc, e)) return;
            } else {
                const t = if (e.td == 15) cx.target(ci) else ci;
                const kind = if (placed) (if (t) |x| cx.kindOf(x) else 0) else 2;
                if (placed and (fr.alternate or (alt and kind & 2 == 0))) {
                    // `instance` and `plugin` record the alternate.
                } else if (placed and kind == 1) {
                    if (cx.planWrote(sc, e)) return cx.skip(t.?, .plan_layer);
                } else if (cx.plan3dOnly(ci)) {
                    // Vectorworks writes a symbol or plug-in with no 2D component in 3D on the
                    // layer, such as 2 door symbols kept as INSERTs of one 3DSOLID each.
                } else if (!planSolid(cx.tree, ci, e.td)) {
                    if (cx.omit_hidden_layers) {
                        if (t) |x| try cx.skip(x, .plan_layer);
                        return;
                    }
                    three_d = true;
                }
            }
        }
        var held: std.Io.Writer.Allocating = .init(cx.gpa);
        defer held.deinit();
        const bbox = cx.bbox;
        const ins_bbox = cx.ins_bbox;
        const prims = if (cx.dctx.ext) |x| x.prims.items.len else 0;
        cx.lr.off = off;
        cx.lr.three_d = three_d;
        cx.lr.freeze = frozen and !off;
        cx.lr.freeze_class = hidden_class;
        defer cx.lr.off = false;
        defer cx.lr.three_d = false;
        defer cx.lr.freeze = false;
        defer cx.lr.freeze_class = null;
        if (cx.lr.freeze) cx.bbox = .{ std.math.inf(f64), std.math.inf(f64), -std.math.inf(f64), -std.math.inf(f64) };
        try cx.emitTo(&held.writer, fr, sc, ci, e);
        if (cx.lr.freeze) {
            bboxGrowBox(&cx.frozen_bbox, cx.bbox);
            const own = cx.bbox;
            cx.bbox = bbox;
            bboxGrowBox(&cx.bbox, own);
        }
        cx.lr.off = false;
        cx.lr.three_d = false;
        cx.lr.freeze = false;
        cx.lr.freeze_class = null;
        // A block entity, and the ATTRIB of an INSERT, is on layer 0. `writeTagged` moves it
        // to `0 (hidden)`, or with `--classes-as-layers` to the layer of its class.
        var block_off: [@as(DxfLayer, .{}).buf.len]u8 = undefined;
        var block_layer: ?[]const u8 = null;
        // The header extent of Vectorworks counts the 3D bodies of a Top/Plan layer, which go on
        // its (3D) layer.
        if ((off and !cx.symbolHidden3d(hide, sc, e.td)) or componentBody(fr, e.td)) {
            cx.bbox = bbox;
            cx.ins_bbox = ins_bbox;
            if (cx.dctx.ext) |x| x.prims.shrinkRetainingCapacity(prims);
        }
        if (off or three_d) {
            if (hasLayer0(held.written())) {
                const A = if (off) try cx.lr.archive(cx.gpa, "0") else try cx.lr.offLayer(cx.gpa, "0", " (3D)");
                A.written += 1;
                @memcpy(block_off[0..A.len], A.name());
                block_layer = block_off[0..A.len];
            }
        } else if (sc.layer == null and hasLayer0(held.written())) {
            if (if (hidden_class) |hc| try cx.lr.frozenLayer(cx.gpa, hc) else try cx.dimTarget(e.off, pluginAbove(cx.tree, ci))) |C| {
                C.written += 1;
                @memcpy(block_off[0..C.len], C.name());
                block_layer = block_off[0..C.len];
            }
        }
        const scope = cx.tree.off[sc.root];
        const kind: export_report.ScopeKind = if (sc.layer != null) .design_layer else switch (cx.tree.td[sc.root]) {
            16 => .definition,
            11, 63 => .group,
            else => .plugin,
        };
        try cx.tagged(w, held.written(), block_layer, .{ .off = e.off, .td = e.td, .index = ci, .scope = scope }, kind);
    }

    /// Copy `src` to `w` with `writeTagged` and count its entities in the parts row of the node
    /// in its scope. The parts of a node that `PlanWriter` wrote first continue from its count.
    pub fn tagged(cx: *Complete, w: anytype, src: []const u8, layer0: ?[]const u8, tag: SourceTag, kind: export_report.ScopeKind) !void {
        const g = try cx.part_of.getOrPut(cx.gpa, .{ tag.off, tag.scope });
        var t = tag;
        if (g.found_existing) t.part = cx.parts.items[g.value_ptr.*].count;
        const n = try writeTagged(w, src, layer0, t);
        if (g.found_existing) {
            cx.parts.items[g.value_ptr.*].count += n;
            return;
        }
        g.value_ptr.* = cx.parts.items.len;
        try cx.parts.append(cx.gpa, .{ .off = tag.off, .td = tag.td, .scope = tag.scope, .scope_kind = kind, .count = n });
        if (n != 0 and tag.td == 21 and curveVertex(cx.stream, tag.off) and std.mem.indexOf(u8, src, "0\nSPLINE\n") == null) {
            const a = try cx.approximated.getOrPut(cx.gpa, tag.off);
            if (!a.found_existing) try cx.diags.append(cx.gpa, .{ .code = .approximated_2d, .off = tag.off, .td = tag.td, .detail = "curve_as_corners" });
        }
    }

    pub fn emitTo(cx: *Complete, w: anytype, fr: CompleteFrame, sc: *const CompleteScope, ci: u32, e: Edge) !void {
        const td = e.td;
        if (td == 15) return cx.instance(w, fr, sc, ci, e);
        if (td == parametric_node) return cx.plugin(w, fr, sc, ci, e);
        if (complete3d(td)) return cx.owner3d(w, fr, sc, ci, e);
        if ((fr.alternate or fr.hybrid) and !(td == unsup_nodes.locus_type and !fr.component and cx.point_3d.contains(sc.root))) {
            cx.c.alternate_2d += 1;
            return;
        }
        // A `gtap` or `gorp` group or a component group of a plug-in writes no 2D in the match
        // export. A section-elevation line measured holds a td5 triangle, a td6 circle and a td2
        // line in a gorp group and a td21 in a gtap group. Its reference block holds only the
        // direct td2 and the two untagged groups. Its two component groups, tagged `gles` and
        // `gbfi`, hold 10 td2, 2 td5 and 8 td6, and the reference block holds none of them.
        if (cx.omit_hidden_layers and fr.data) {
            cx.c.alternate_2d += 1;
            return;
        }
        if (fr.wall_products and (td == 21 or ((td == 2 or td == 5) and wallInlineRepeat(cx.stream, cx.tree, e.off, td)))) {
            cx.c.wall_repeats += 1;
            return;
        }
        if (roofBoxRepeat(cx.stream, cx.tree, e.off, td)) {
            cx.c.alternate_2d += 1;
            return;
        }
        const got = if (td == 17)
            try cx.point(w, sc, e)
        else if (td == 6 and cx.crops.contains(cx.tree.parent[ci]))
            try cx.cropOutline(w, sc, e, cx.crops.get(cx.tree.parent[ci]).?)
        else if (td == 56 and sc.layer != null and !cx.sheet_active)
            try cx.worksheet(w, sc, ci, e)
        else if (sc.layer != null)
            try cx.model2d(w, fr, sc, e)
        else
            try cx.block2d(w, fr, sc, e);
        switch (got) {
            .written => {},
            .declined => {
                cx.c.declined_2d += 1;
                const why = cx.declined;
                const reason: ?export_report.Reason = switch (why) {
                    .outside_header_box, .point_size, .point_nonfinite, .not_written => .missing_topology,
                    else => null,
                };
                try cx.diag(.declined_2d, ci, reason, @tagName(why));
            },
            .unmapped => {
                const known = unmappedDetail(td);
                var detail = if (known.len != 0) known else try std.fmt.allocPrint(cx.arena.allocator(), "td{d}: no DXF writer", .{td});
                if (try cx.unsupportedRefusal(e.off)) |why| detail = try std.fmt.allocPrint(cx.arena.allocator(), "{s}. unsupported_nodes {s}", .{ detail, why });
                // td9 has a DXF entity. Its coordinates are not decoded.
                const reason: export_report.Reason = if (td == 9) .missing_decoder else .missing_dxf_mapping;
                try cx.row(ci, .graphic, sc, if (sc.layer) |L| L.name() else null, .omitted, reason, detail, null);
            },
        }
    }

    /// Walk every design layer in `layers` into `ent`, then every block that the walks reach
    /// into `blks`. A block body can reach more blocks, so the loop runs until the last block
    /// adds none.
    pub fn run(cx: *Complete, layers: []DxfLayer, ent: anytype, blks: anytype, ext: *ExtRec) !void {
        if (cx.draws.len == 0) try cx.classify();
        cx.ext = ext;
        cx.layers = layers;
        cx.trims = try nurbs_nodes.trimIndex(cx.gpa, cx.stream, cx.tree.off, .{});
        try cx.uvCurves();
        const tree = cx.tree;
        var views: std.ArrayList(LayerView) = .empty;
        defer {
            for (views.items) |v| cx.gpa.free(v.text);
            views.deinit(cx.gpa);
        }
        for (layers) |*L| {
            const li = tree.by_off.get(L.node) orelse continue;
            // Vectorworks writes no object of a hidden design layer.
            if (cx.omit_hidden_layers and L.hidden) {
                try cx.skip(li, .hidden_layer);
                continue;
            }
            const sc = CompleteScope{ .layer = L, .root = li, .owner = H_BR_MODEL, .layer_z = L.z * cx.k, .plan = cx.plan_layers and topPlanLayer(L, cx.omit_hidden_layers, cx.sheet_active), .turned = cx.omit_hidden_layers and cx.sheet_active and turnedView(L.view) };
            cx.layer_scale = main.layerScale(cx.stream, L.node);
            const pl = (try cx.viewPlacement(L, li)) orelse {
                try cx.walk(ent, &sc, sc.turned);
                continue;
            };
            // The walk grows `cx.bbox` in layer coordinates. The view block takes that box,
            // and `headerExtents` places it.
            var held: std.Io.Writer.Allocating = .init(cx.gpa);
            defer held.deinit();
            const bbox = cx.bbox;
            const ins_bbox = cx.ins_bbox;
            cx.bbox = .{ std.math.inf(f64), std.math.inf(f64), -std.math.inf(f64), -std.math.inf(f64) };
            const first = cx.placements.items.len;
            try cx.walk(&held.writer, &sc, sc.turned);
            try views.ensureUnusedCapacity(cx.gpa, 1);
            views.appendAssumeCapacity(.{ .layer = L, .root = li, .pl = pl, .first = first, .end = cx.placements.items.len, .bbox = cx.bbox, .text = try held.toOwnedSlice() });
            cx.bbox = bbox;
            cx.ins_bbox = ins_bbox;
        }
        var bi: usize = 0;
        while (bi < cx.blocks.items.len) : (bi += 1) {
            const root = cx.roots.items[bi];
            const record = cx.blocks.items[bi].record_handle;
            try writeBlockHeader(blks, &cx.blocks.items[bi]);
            if (cx.group_bodies.get(bi)) |body| {
                try blks.writeAll(body);
                if (cx.attdef_of.get(bi)) |di| _ = try cx.writeBlockAttdefs(blks, &cx.blocks.items[bi], di);
                try writeBlockEnd(blks, &cx.blocks.items[bi]);
                continue;
            }
            var bbox = cx.blocks.items[bi].bbox;
            var box3 = cx.blocks.items[bi].box3;
            cx.dctx.bbox = &bbox;
            cx.dctx.box3 = &box3;
            cx.dctx.ext = ext;
            cx.dctx.cur_block = bi;
            cx.dctx.layer = "0";
            const lo = ext.prims.items.len;
            const sc = CompleteScope{ .block = bi, .root = root, .owner = record, .link = cx.link_blocks.contains(bi) };
            const before = cx.c.entities;
            try cx.walk(blks, &sc, (cx.kindOf(root) == 3 and cx.tree.td[root] != 11) or cx.point_3d.contains(root));
            const b = &cx.blocks.items[bi];
            b.entities = cx.c.entities - before;
            b.bbox = bbox;
            b.box3 = box3;
            b.ext_lo = lo;
            b.ext_hi = ext.prims.items.len;
            if (cx.attdef_of.get(bi)) |di| b.attdefs = try cx.writeBlockAttdefs(blks, b, di);
            try writeBlockEnd(blks, b);
        }
        for (views.items) |*v| try cx.writeLayerView(ent, blks, ext, v);
        cx.dctx.cur_block = null;
        cx.dctx.box3 = null;
        cx.dctx.ext = null;
        cx.dctx.bbox = &cx.bbox;
        cx.dctx.layer = "0";
    }

    /// The `ATTDEF`s of block `b`, as `blockAttdefs` writes them. With `--classes-as-layers`, the
    /// `ATTDEF`s take the class layer of `di[0]`, as Vectorworks writes them.
    pub fn writeBlockAttdefs(cx: *Complete, w: anytype, b: *const BlockDef, di: [2]u32) !usize {
        const ctx = cx.dctx;
        const C = try cx.lr.blockTarget(cx.gpa, cx.stream, cx.tree.off[di[0]], pluginAbove(cx.tree, di[0]));
        const n = try blockAttdefs(w, cx.gpa, cx.stream, cx.tree, ctx.formats, ctx.att_missing_format, b, di, if (C) |c| c.name() else "0", cx.k, ctx.gen);
        if (C) |c| c.written += n;
        cx.attdefs += n;
        return n;
    }

    /// The placement of design layer `L` by its view matrix, or null when `view_rule` leaves the
    /// layer in world coordinates, the matrix is Top/Plan, or the matrix has no INSERT form.
    pub fn viewPlacement(cx: *Complete, L: *const DxfLayer, li: u32) !?Placement {
        const v = L.view orelse return null;
        if (topPlanView(v)) return null;
        if (!cx.view_rule(L)) return null;
        const pl = Placement{ .parent = null, .child = 0, .m = v[0..9].*, .t = v[9..12].*, .k = cx.k };
        if (try cx.insertFields(pl, li) == null) return null;
        return pl;
    }

    /// Write the walk of `v` as block `<layer> (view)` and its INSERT on the layer. The
    /// placements of the walk move into the block. The block's extent is the walk's box at the
    /// layer elevation.
    pub fn writeLayerView(cx: *Complete, w: anytype, blks: anytype, ext: *ExtRec, v: *const LayerView) !void {
        const L = v.layer;
        var b = BlockDef{ .addr = L.node };
        viewBlockName(&b, L.name());
        const bi = try cx.newBlock(v.root, &b);
        const B = &cx.blocks.items[bi];
        try writeBlockHeader(blks, B);
        try writeOwnedBy(blks, v.text, H_BR_MODEL, B.record_handle);
        B.bbox = v.bbox;
        B.ext_lo = ext.prims.items.len;
        if (v.bbox[0] <= v.bbox[2]) {
            const z = L.z * cx.k;
            for ([_][2]f64{ .{ v.bbox[0], v.bbox[1] }, .{ v.bbox[2], v.bbox[1] }, .{ v.bbox[2], v.bbox[3] }, .{ v.bbox[0], v.bbox[3] } }) |q|
                try extAdd(ext, .{ .pt = .{ q[0], q[1], z } });
        }
        B.ext_hi = ext.prims.items.len;
        try writeBlockEnd(blks, B);
        for (cx.placements.items[v.first..v.end]) |*p| {
            if (p.parent == null) p.parent = bi;
        }
        const f = (try cx.insertFields(v.pl, v.root)).?;
        const T = if (L.hidden) try cx.lr.archive(cx.gpa, L.rawName()) else L;
        var held: std.Io.Writer.Allocating = .init(cx.gpa);
        defer held.deinit();
        _ = try writeInsertFull(&held.writer, f, B.name(), T.name(), cx.dctx.gen, false, H_BR_MODEL);
        _ = try writeTagged(w, held.written(), null, .{ .off = L.node, .td = 31, .index = v.root, .scope = L.node });
        var pl = v.pl;
        pl.child = bi;
        try cx.placements.append(cx.gpa, pl);
        try cx.place_layer_hidden.append(cx.gpa, L.hidden);
        try cx.place_class_hidden.append(cx.gpa, false);
        try cx.place_off.append(cx.gpa, T.off);
        B.placed += 1;
        cx.lr.wrote(T, L, 31);
        bboxGrow(&cx.ins_bbox, f.ins[0], f.ins[1]);
        cx.c.inserts += 1;
        const k = v.pl.k;
        try cx.ucs.append(cx.gpa, .{
            .handle = cx.dctx.gen.take(),
            .name = L.name(),
            .origin = .{ v.pl.t[0] * k, v.pl.t[1] * k, v.pl.t[2] * k },
            .x = v.pl.m[0..3].*,
            .y = v.pl.m[3..6].*,
        });
    }

    /// Add a row for every outer owner the walks did not reach, set the placement count of
    /// every row, and sort the rows by source offset. `insertCycle` has found no cycle.
    pub fn finish(cx: *Complete) !void {
        const tree = cx.tree;
        try cx.propagate();
        for (tree.td, 0..) |td, i| {
            if (!complete3d(td)) continue;
            const idx: u32 = @intCast(i);
            if ((censusOuter(tree, idx) orelse idx) != idx) continue;
            if (cx.owner_row.contains(idx)) continue;
            const none = CompleteScope{ .root = idx, .owner = 0 };
            cx.up_hidden = false;
            try cx.row(idx, .object, &none, null, .unreached, null, try cx.unreachedDetail(idx), null);
        }
        var reached_images: std.AutoHashMapUnmanaged(usize, void) = .empty;
        defer reached_images.deinit(cx.gpa);
        for (cx.parts.items) |p| if (p.td == unsup_nodes.paint_type and p.count != 0) try reached_images.put(cx.gpa, p.off, {});
        for (cx.rows.items) |r| if (r.td == unsup_nodes.paint_type) try reached_images.put(cx.gpa, r.off, {});
        var exported_roots: std.AutoHashMapUnmanaged(u32, void) = .empty;
        defer exported_roots.deinit(cx.gpa);
        for (cx.layers) |L| if (!(cx.omit_hidden_layers and L.hidden)) if (tree.by_off.get(L.node)) |li| try exported_roots.put(cx.gpa, li, {});
        for (cx.sheets) |L| if (tree.by_off.get(L.node)) |li| try exported_roots.put(cx.gpa, li, {});
        for (cx.roots.items) |r| try exported_roots.put(cx.gpa, r, {});
        for (cx.plan_blocks) |b| if (!b.inlined) {
            const off = if (b.container) @as(?usize, @intCast(b.addr)) else cx.def_offs.get(b.addr);
            if (off) |o| if (tree.by_off.get(o)) |r| try exported_roots.put(cx.gpa, r, {});
        };
        for (tree.td, tree.off, 0..) |td, off, i| {
            if (td != unsup_nodes.paint_type or reached_images.contains(off)) continue;
            const idx: u32 = @intCast(i);
            const scope = scopeNode(tree, idx) orelse continue;
            if (!exported_roots.contains(scope)) continue;
            if (cx.omit_hidden and hiddenBelow(tree, cx, idx, scope)) continue;
            const none = CompleteScope{ .root = idx, .owner = 0 };
            cx.up_hidden = false;
            try cx.row(idx, .graphic, &none, null, .unreached, null, try cx.unreachedDetail(idx), null);
        }
        const world = try worldPlacements(cx.gpa, cx.blocks.items.len, cx.placements.items);
        defer cx.gpa.free(world);
        const occurrences = try worldOccurrences(cx.gpa, cx.arena.allocator(), cx.blocks.items.len, cx.placements.items);
        defer cx.gpa.free(occurrences);
        const shown_layer = try cx.blockShown(.layer);
        defer cx.gpa.free(shown_layer);
        const shown_class = try cx.blockShown(.class);
        defer cx.gpa.free(shown_class);
        const shown = try cx.blockShown(.layer_class);
        defer cx.gpa.free(shown);
        var told = try cx.gpa.alloc(bool, cx.blocks.items.len);
        defer cx.gpa.free(told);
        @memset(told, false);
        for (cx.rows.items) |*r| {
            if (r.status == .unreached) {
                // An unreached row has no placement. Its own layer and class decide.
                const by_class = r.class_up or (r.class_hidden orelse false);
                r.hidden_source = if (r.hidden and by_class) .layer_class else if (r.hidden) .layer else if (by_class) .class else null;
                r.hidden = r.hidden or by_class;
                continue;
            }
            var by_layer = r.hidden;
            var by_class = r.class_up or (r.class_hidden orelse false);
            var by_both = by_layer;
            if (r.block) |b| {
                r.placements = world[b];
                by_layer = world[b] != 0 and !shown_layer[b];
                by_class = by_class or (world[b] != 0 and !shown_class[b]);
                by_both = world[b] != 0 and !shown[b];
            } else r.placements = 1;
            if (r.deviation != null) r.world = if (r.block) |b| occurrences[b] else model_world;
            r.hidden = by_layer or by_class or by_both;
            r.hidden_source = if (by_layer and by_class) .layer_class else if (by_layer) .layer else if (by_class) .class else if (by_both) .layer_class else null;
            const b = r.block orelse continue;
            if (world[b] == std.math.maxInt(u64)) {
                r.saturated = true;
                if (!told[b]) {
                    told[b] = true;
                    try cx.diag(.saturated, cx.roots.items[b], null, cx.blocks.items[b].name());
                }
            }
        }
        try cx.diags.append(cx.gpa, .{ .code = .view_visibility_undecoded, .off = 0, .td = 0, .detail = "saved views and viewport class overrides" });
        if (cx.vw2008) try cx.vw2008Rows();
        try cx.unknownLayers();
        try cx.unknownClasses();
        std.mem.sort(export_report.Row, cx.rows.items, {}, struct {
            pub fn lt(_: void, x: export_report.Row, y: export_report.Row) bool {
                return x.off < y.off;
            }
        }.lt);
        std.mem.sort(export_report.Parts, cx.parts.items, {}, struct {
            pub fn lt(_: void, x: export_report.Parts, y: export_report.Parts) bool {
                return x.off < y.off or (x.off == y.off and x.scope < y.scope);
            }
        }.lt);
    }

    /// A `layer_visibility_unknown` diagnostic for each Pascal layer record whose `i16` at
    /// `+268` holds a value other than `0` and `-1`, in stream order.
    pub fn unknownLayers(cx: *Complete) !void {
        const a = cx.arena.allocator();
        for (cx.tree.off, cx.tree.td) |off, td| {
            if (td != 31) continue;
            const v = pascalLayerUnknownVisibility(cx.stream, off) orelse continue;
            const size = @min(@as(usize, std.mem.readInt(u32, cx.stream[off..][0..4], .little)), cx.stream.len - off);
            const ln = findLayerName(cx.stream, off, size).?;
            var raw: [layer_name_bytes]u8 = undefined;
            const ref = if (off + 0x1c <= cx.stream.len) std.mem.readInt(u16, cx.stream[off + 0x1a ..][0..2], .little) else 0;
            const detail = try std.fmt.allocPrint(a, "layer {d} {s}. +268 holds {d}; treated as visible", .{ ref, ln.utf8(&raw), v });
            try cx.diags.append(cx.gpa, .{ .code = .layer_visibility_unknown, .off = off, .td = 31, .detail = detail });
        }
    }

    /// A `class_visibility_unknown` diagnostic for each class record whose visibility is not
    /// read, in stream order.
    pub fn unknownClasses(cx: *Complete) !void {
        var recs: std.ArrayList([2]usize) = .empty;
        defer recs.deinit(cx.gpa);
        var it = cx.dctx.class_record.iterator();
        while (it.next()) |kv| {
            if (classRecordHidden(cx.stream, kv.value_ptr.*) == null) try recs.append(cx.gpa, .{ kv.value_ptr.*, kv.key_ptr.* });
        }
        std.mem.sort([2]usize, recs.items, {}, struct {
            pub fn lt(_: void, x: [2]usize, y: [2]usize) bool {
                return x[0] < y[0];
            }
        }.lt);
        const a = cx.arena.allocator();
        for (recs.items) |r| {
            const co = r[0];
            const ref: u16 = @intCast(r[1]);
            const name = cx.classes.get(ref) orelse "";
            const detail = try classUnknownDetail(a, cx.stream, co, ref, name);
            try cx.diags.append(cx.gpa, .{ .code = .class_visibility_unknown, .off = co, .td = 94, .detail = detail });
        }
    }

    pub const HideMode = enum { layer, class, layer_class };

    /// Per block, true when an INSERT chain reaches it from model space with every INSERT
    /// visible in `mode`.
    pub fn blockShown(cx: *Complete, mode: HideMode) ![]bool {
        const shown = try cx.gpa.alloc(bool, cx.blocks.items.len);
        @memset(shown, false);
        var changed = true;
        while (changed) {
            changed = false;
            for (cx.placements.items, cx.place_layer_hidden.items, cx.place_class_hidden.items) |p, hl, hc| {
                if (shown[p.child]) continue;
                const h = switch (mode) {
                    .layer => hl,
                    .class => hc,
                    .layer_class => hl or hc,
                };
                const from = !h and (if (p.parent) |q| shown[q] else true);
                if (!from) continue;
                shown[p.child] = true;
                changed = true;
            }
        }
        return shown;
    }

    /// Write the `fallback`, `omitted` and `unreached` rows, the diagnostics, the parts rows and
    /// the summary. The summary counts every row.
    pub fn writeReport(cx: *const Complete, w: *std.Io.Writer, input: []const u8) !void {
        for (cx.rows.items) |r| switch (r.status) {
            .fallback, .omitted, .unreached => try export_report.writeRow(w, r),
            else => {},
        };
        for (cx.diags.items) |d| try export_report.writeDiag(w, d);
        for (cx.parts.items) |p| try export_report.writeParts(w, p);
        var s = export_report.Summary{ .counts = cx.c, .input_sha256 = undefined, .stream_sha256 = undefined, .unit_factor = cx.k };
        s.counts.parts_rows = cx.parts.items.len;
        for (cx.rows.items) |r| {
            if (r.representation != null and std.mem.eql(u8, r.representation.?, "mesh")) s.counts.mesh_placements +|= r.placements;
        }
        std.crypto.hash.sha2.Sha256.hash(input, &s.input_sha256, .{});
        std.crypto.hash.sha2.Sha256.hash(cx.stream, &s.stream_sha256, .{});
        try export_report.writeSummary(w, cx.rows.items, cx.diags.items, s);
    }
};

/// A later error in `exportDxf` can come from the damage that set `incomplete`,
/// for example a layer record cut by a broken chain, so 2 wins over it.
pub fn cmdDxf(gpa: Allocator, io: Io, out: *Out, d: []const u8, outpath: []const u8, opts: PointOptions) !void {
    var incomplete: ?anyerror = null;
    exportDxf(gpa, io, out, d, outpath, opts, &incomplete) catch |err| return incomplete orelse err;
    if (incomplete) |err| return err;
}

/// The Top/Plan layer walk: model-space entities of the design layers, the blocks their
/// symbols, groups and plug-ins place, and the block bodies. `exportDxf` runs it for the
/// Top/Plan layers, beside `Complete`.
const PlanWriter = struct {
    gpa: Allocator,
    stream: []const u8,
    k: f64,
    opts: *const PointOptions,
    edges: []const Edge,
    ref_off: usize,
    ref_entries: usize,
    plane_table: ?usize,
    pattern_scale: ?f64,
    name_table: ?*NameTable,
    tree: *const Tree,
    def_offs: *const std.AutoHashMap(u64, usize),
    class_record: *const std.AutoHashMap(u16, usize),
    filled_classes: *const std.AutoHashMap(u16, void),
    inline_groups: *const std.AutoHashMapUnmanaged(usize, void),
    written: *[128]usize,
    size_bad: *[128]usize,
    curve_bad: *usize,
    gen: *HandleGen,
    lr: *LayerRule,
    formats: Formats,
    att_stats: AttribStats = .{},
    att_missing_format: usize = 0,
    att_instances: usize = 0,
    /// The plug-in node of each block whose match INSERT has ATTRIBs. The block takes their ATTDEFs.
    attdef_of: std.AutoHashMapUnmanaged(usize, u32) = .empty,
    blocks: std.ArrayList(BlockDef) = .empty,
    block_index: std.AutoHashMap(u64, usize),
    container_index: std.AutoHashMap(usize, usize),
    points: []Pt,
    mask_points: []Pt,
    probe: PluginProbe,
    /// Plug-in nodes that repeat an earlier node of the plug-in. See `emitPluginDefinition`.
    plugin_dupes: usize = 0,
    plugin_same_text: usize = 0,
    /// The complete export writes the 3D bodies. This writer writes the plan of its
    /// Top/Plan layers and tags each entity through `cx`.
    plan_only: bool = false,
    /// The layer walked is a sheet layer. Its 2D leaves go to paper space through `paperSpace`.
    /// Its groups, instances, plug-ins and viewports are skipped.
    paper: bool = false,
    /// The viewport ID of the last sheet viewport written. ID 1 is the layout's own viewport.
    viewport_id: u32 = 1,
    cx: ?*Complete = null,
    pattern_lines: usize = 0,
    pattern_declined: usize = 0,
    bbox: [4]f64 = .{ inf, inf, -inf, -inf },
    /// The insertion points of the model-space INSERTs. The header uses them only when no
    /// written geometry reaches the extents.
    ins_bbox: [4]f64 = .{ inf, inf, -inf, -inf },
    nn: usize = 0,
    total: usize = 0,
    /// Text nodes that are definitions rather than labels, and so are not drawn. See the
    /// drawn-text rule in `emitLayer`.
    declined_text: usize = 0,
    /// Extrusions and CSG trees on a layer. See `extrude_node`.
    declined_solid: usize = 0,
    /// Sweeps, multi-extrudes and meshes. See `solidGroup`. The report omits this count, so
    /// its text stays as it is.
    declined_body: usize = 0,
    /// The plan of 3D-only definitions. See `emitPlanSolid`.
    plan_stats: PlanStats = .{},
    /// Extrusions not written as a `3DSOLID`, by `PrismDecline`.
    declined_prism: [@typeInfo(PrismDecline).@"enum".fields.len]usize = @splat(0),
    /// CSG trees not written as `3DSOLID`s, by `CsgDecline`.
    declined_csg: [@typeInfo(CsgDecline).@"enum".fields.len]usize = @splat(0),
    /// Extrusions and CSG trees written inside group blocks. See `groupChain`.
    block_solids: usize = 0,
    /// The SAB bodies of the written `3DSOLID`s, for the `ACDSDATA` section.
    sab: std.ArrayList(u8) = .empty,
    solids: std.ArrayList(SolidRecord) = .empty,
    declined_zero: usize = 0,
    unstroked_n: usize = 0,
    unstroked_lines: usize = 0,
    lw_unknown: usize = 0,
    /// False writes no WIPEOUT and no HATCH.
    fills: bool = true,
    masked: usize = 0,
    /// The instances whose INSERTs `writeBlockBodies` wrote with ATTRIBs.
    attrib_nodes: std.AutoHashMapUnmanaged(usize, void) = .empty,
    /// The `recordsKey` of each instance `writeBlockBodies` wrote with ATTRIBs.
    attrib_keys: std.AutoHashMapUnmanaged(u64, void) = .empty,
    hatched: usize = 0,
    hatch_declined: usize = 0,
    cubic_splined: usize = 0,
    stack: [max_stack]Frame = undefined,
    sp: usize = 0,
    instances: usize = 0,
    /// Block contents keep their own counters and their own box. The vertices and extents
    /// inside a definition are in the block's own space, and folding them into the model
    /// figures would report a vertex count and a drawing extent that the drawing does not
    /// have.
    blk_nn: usize = 0,
    blk_bbox: [4]f64 = .{ inf, inf, -inf, -inf },
    /// Every block placement seen, so the drawing's extent can include what the blocks
    /// hold. The definition walk runs after the model walk, so the fold cannot happen where
    /// the `INSERT` is written: it runs once, after both walks. See `Placement`.
    placements: std.ArrayList(Placement) = .empty,

    pub const inf = std.math.inf(f64);
    pub const max_depth = 64;
    pub const max_stack = 8192;
    pub const Frame = struct {
        addr: u64,
        depth: u8,
        /// Whether every ancestor between this node and its layer is a group (td11).
        ///
        /// This is the drawn-text rule, and it is the only reason text is emitted at
        /// all. A text (td10) is a *definition* of a label, not a label: a title-block
        /// field, a plug-in object's display string, a dimension's measurement. The
        /// 9 texts a reference draws are exactly the 9 of its document's 1,044 text nodes
        /// whose ancestor chain below the layer is all groups on a design layer; the
        /// other 1,035 are definitions nothing draws, and a tool that wrote them all
        /// would put 1,044 labels on a drawing that holds 9.
        groups: bool,
        /// True only while visiting the direct children of a wall whose polygon and
        /// line-wrapper products are block containers.
        wall_products: bool,
        /// The offset of the td63 dimension above the node when `groups` holds, or 0.
        dim: usize = 0,
        /// True while visiting the direct children of any wall (td68).
        wall: bool,
        /// True while visiting the direct children of a roof that `bareRoof` admits.
        roof: bool = false,
        /// The tree index of a roof face that `roofFace` admits. Its children come from the tree.
        face: u32 = Tree.no_node,
        /// True below a node of a hidden class in the default export. The plan form of such a
        /// node goes on the off layer `<layer> (hidden)`.
        hidden: bool = false,
    };

    pub fn deinit(pw: *PlanWriter) void {
        pw.attrib_nodes.deinit(pw.gpa);
        pw.attrib_keys.deinit(pw.gpa);
        pw.formats.arena.deinit();
        pw.blocks.deinit(pw.gpa);
        pw.block_index.deinit();
        pw.container_index.deinit();
        pw.probe.deinit();
        pw.gpa.free(pw.mask_points);
        pw.gpa.free(pw.points);
        pw.sab.deinit(pw.gpa);
        pw.solids.deinit(pw.gpa);
        pw.placements.deinit(pw.gpa);
        pw.attdef_of.deinit(pw.gpa);
    }

    /// Whether --omit-hidden-classes leaves the definition at `addr` with no plan to draw. The
    /// complete export leaves a node of a hidden class out of `edges`. container.symbol.hybrid_hidden_2d
    /// holds a hybrid symbol whose 2D nodes are all in hidden classes. Its top-plan reference,
    /// exported with hidden classes off, has no block and no INSERT for the plan. Its all-content
    /// reference keeps both, in the default and the --match-vectorworks export. The complete
    /// export also leaves out a definition that holds a light alone (`Complete.lightOnly`), and
    /// one that draws 3D only (`Complete.draws`), which it writes whole in its plain block: a
    /// Vectorworks export writes one plain block for such an object, and no plan block beside it.
    pub fn emptyPlan(pw: *const PlanWriter, addr: u64) bool {
        if (pw.cx) |cx| if (pw.def_offs.get(addr)) |off| if (pw.tree.by_off.get(@intCast(off))) |t| if (cx.lightOnly(t) or cx.drawsOnly3d(t)) return true;
        return pw.plan_only and pw.opts.omit_hidden_classes and !pw.planDraws(addr, 0);
    }

    /// Whether the content at `addr` holds a node of `edges` that this writer draws.
    pub fn planDraws(pw: *const PlanWriter, addr: u64, depth: usize) bool {
        var seen = std.AutoHashMapUnmanaged(u64, bool).empty;
        defer seen.deinit(pw.gpa);
        return pw.planDrawsIn(addr, depth, &seen) catch true;
    }

    /// `planDraws` with `seen`, which holds each address the query reached: true while it is on
    /// the path, false once it is done. A definition that places itself, directly or through
    /// others, reaches an address on its own path, and that answers true, as the depth bound
    /// does. A done address answered false, or the query would have ended. So each address is
    /// read once, and a self-placing definition with two instances of itself stays linear.
    fn planDrawsIn(pw: *const PlanWriter, addr: u64, depth: usize, seen: *std.AutoHashMapUnmanaged(u64, bool)) !bool {
        if (depth >= max_depth) return true;
        if (seen.get(addr)) |on_path| return on_path;
        try seen.put(pw.gpa, addr, true);
        for (childrenOf(pw.edges, addr)) |ch| {
            if (!isGraphic(ch.td) or census3d(ch.td)) continue;
            const a = switch (ch.td) {
                15 => symbolDefAddr(pw.stream, pw.ref_off, pw.ref_entries, ch.off),
                11 => addrOf(pw.stream, pw.ref_off, pw.ref_entries, ch.off) orelse pw.childOwner(ch.off),
                else => return true,
            } orelse continue;
            if (try pw.planDrawsIn(a, depth + 1, seen)) return true;
        }
        try seen.put(pw.gpa, addr, false);
        return false;
    }

    /// The owner address that the children of node `off` carry at `+0x26`, which is how
    /// `edges` lists them. A group in a symbol definition can have no reference-list entry,
    /// and its children still name it as their owner. The td76 records and the end mark are
    /// passed over.
    fn childOwner(pw: *const PlanWriter, off: usize) ?u64 {
        const i = pw.tree.by_off.get(off) orelse return null;
        var it = pw.tree.children(i);
        while (it.next_()) |ci| {
            const td = pw.tree.td[ci];
            if (td == 0 or td == 76) continue;
            const o = pw.tree.off[ci];
            if (o + 0x2e > pw.stream.len) return null;
            const a = std.mem.readInt(u64, pw.stream[o + 0x26 ..][0..8], .little);
            return if (a == 0) null else a;
        }
        return null;
    }

    /// The block of the plug-in at `off`. In the complete export a new block takes the name of
    /// the plug-in type, as `Complete.pluginBlock` does.
    pub fn pluginBlock(pw: *PlanWriter, off: usize) !usize {
        const known = pw.container_index.contains(off);
        const bi = try ensurePluginBlock(pw.gpa, &pw.blocks, &pw.container_index, pw.name_table, pw.stream, off, pw.gen);
        if (known) return bi;
        if (pw.cx == null) return bi;
        const ci = pw.tree.by_off.get(off) orelse return bi;
        typeNameBlock(pw.blocks.items, &.{}, pw.stream, pw.tree, &pw.formats, ci, &pw.blocks.items[bi]);
        return bi;
    }

    /// Count a reach of the plug-in at `off` when its block holds an entity: its cached drawing,
    /// or else in the complete export the leader of a Callout.
    pub fn countPlugin(pw: *PlanWriter, off: usize) !void {
        // The complete export writes a plug-in that draws 3D only whole in its own block, as
        // `emptyPlan` says for a definition.
        if (pw.cx) |cx| if (pw.tree.by_off.get(off)) |ci| if (cx.drawsOnly3d(ci)) return;
        var leader: ?[3]f64 = null;
        if (!try pw.probe.draws(off, 0)) {
            if (pw.cx == null) return;
            const ci = pw.tree.by_off.get(off) orelse return;
            leader = calloutLeader(pw.stream, pw.tree, &pw.formats, treeEdge(pw.tree, pw.stream, ci), pw.k) orelse return;
        }
        const bi = try pw.pluginBlock(off);
        pw.blocks.items[bi].instances += 1;
        if (leader) |l| pw.blocks.items[bi].leader = l;
    }

    /// Write leader `l` of Callout block `b` as one LINE from the right end to the left end, as
    /// annotation.callout.single writes block `callout-a`. The text and its frame are not
    /// written.
    pub fn writeLeader(pw: *PlanWriter, w: anytype, b: *BlockDef, l: [3]f64) !usize {
        const e = treeEdge(pw.tree, pw.stream, pw.tree.by_off.get(@intCast(b.addr)).?);
        const layer = if (try pw.lr.blockTarget(pw.gpa, pw.stream, e.off, null)) |T| T.name() else "0";
        const lw = nodeLineweight(pw.stream, e, pw.class_record);
        const pen = nodePen(pw.stream, e, pw.class_record);
        try Complete.writeGridLine(w, layer, lw, pen, pw.cx.?.omit_hidden_layers, .{ l[1], l[2], l[0], l[2] }, pw.gen, b.record_handle);
        bboxGrow(&b.bbox, l[0], l[2]);
        bboxGrow(&b.bbox, l[1], l[2]);
        return 1;
    }

    /// Whether child `ch` of frame `fr` is a group that the layer walk writes as one INSERT.
    pub fn preserveGroup(pw: *const PlanWriter, fr: Frame, ch: Edge) bool {
        if (ch.td != 11) return false;
        if (fr.depth == 0 or (fr.wall_products and isWallGroupProduct(pw.tree, ch.off))) return true;
        return fr.wall and pw.cx != null and wallLineWrapper(pw.tree, ch.off);
    }

    /// The children of frame `fr`. The children of a roof face are its outline, its td10 texts
    /// and its td11 groups. The outline is its td21, or, when it has none, its td3 or td5. The
    /// references of building.roof.hip and building.roof.two_edges draw the td21 and the groups;
    /// there the face's td5 holds the corners of its td21. A floor plan measured has faces whose
    /// outline is a td3 or td5, and Vectorworks draws it, and a text, beside the group. The
    /// face's td84 is the 3D body.
    pub fn frameChildren(pw: *PlanWriter, fr: Frame, buf: []Edge) []const Edge {
        if (fr.face == Tree.no_node) return childrenOf(pw.edges, fr.addr);
        var polyline = false;
        var scan = pw.tree.children(fr.face);
        while (scan.next_()) |ci| polyline = polyline or pw.tree.td[ci] == 21;
        var n: usize = 0;
        var it = pw.tree.children(fr.face);
        while (it.next_()) |ci| {
            const td = pw.tree.td[ci];
            const outline = td == 21 or (!polyline and (td == 3 or td == 5));
            if (!outline and td != 10 and td != 11) continue;
            if (n == buf.len) {
                continue;
            }
            const off = pw.tree.off[ci];
            buf[n] = .{ .owner = 0, .off = off, .td = td, .size = std.mem.readInt(u32, pw.stream[off..][0..4], .little) };
            n += 1;
        }
        return buf[0..n];
    }

    /// The tree index of roof face `ch` (td71), whose plan comes from its tree children
    /// (`frameChildren`). The faces of building.roof.hip and building.roof.two_edges have no
    /// address. Those of a floor plan measured have one, and the walk by address wrote their
    /// outline but not the group whose outline Vectorworks draws.
    pub fn roofFace(pw: *const PlanWriter, ch: Edge) ?u32 {
        if (ch.td != 71) return null;
        return pw.tree.by_off.get(ch.off);
    }

    /// Whether `ch` is a roof (td83) with a face that has no address. Roofs whose faces
    /// have an address keep the LINEs of their td2.
    pub fn bareRoof(pw: *const PlanWriter, ch: Edge) bool {
        if (ch.td != 83) return false;
        const ri = pw.tree.by_off.get(ch.off) orelse return false;
        var it = pw.tree.children(ri);
        while (it.next_()) |ci| {
            if (pw.tree.td[ci] != 71) continue;
            const off = pw.tree.off[ci];
            if (addrOf(pw.stream, pw.ref_off, pw.ref_entries, off) == null) return true;
        }
        return false;
    }
    /// The frame of roof face `face` below frame `fr`. A face takes `groups` from `fr`, as a td11
    /// does, so the drawn-text rule writes the text of a face on a layer: a floor plan measured
    /// has one, which Vectorworks writes. A face in a roof (td83) takes false from the roof.
    pub fn faceFrame(fr: Frame, face: u32) Frame {
        return .{ .addr = 0, .depth = fr.depth + 1, .groups = fr.groups, .wall_products = false, .wall = false, .face = face };
    }

    /// Count one INSERT of group `off`. A `numbered` group takes a `groupPlaceholder` name, which
    /// `assignGroupNames` turns into 'Group', 'Group-1' and on. A group of a roof face is
    /// numbered in both exports, as in the references of building.roof.hip and
    /// building.roof.two_edges. The complete export numbers every other group block in
    /// `groupPlanName`.
    pub fn countGroup(pw: *PlanWriter, off: usize, numbered: bool) !void {
        const known = pw.container_index.contains(off);
        const bi = try ensureContainerBlock(pw.gpa, &pw.blocks, &pw.container_index, pw.name_table, pw.stream, off, pw.gen);
        if (!known and numbered) if (pw.tree.by_off.get(off)) |gi| groupPlaceholder(&pw.blocks.items[bi], gi);
        pw.blocks.items[bi].instances += 1;
    }

    /// Count the instances of each block that layer `L` places, and create the blocks.
    /// It runs before any geometry is written, because an INSERT has to name its block
    /// while the names are not known until every instance has been seen.
    pub fn discoverLayer(pw: *PlanWriter, L: *DxfLayer) !void {
        pw.stack[0] = .{ .addr = L.addr, .depth = 0, .groups = true, .wall_products = false, .wall = false };
        pw.sp = 1;
        while (pw.sp > 0) {
            pw.sp -= 1;
            const fr = pw.stack[pw.sp];
            if (fr.depth >= max_depth) continue;
            var buf: [16]Edge = undefined;
            for (pw.frameChildren(fr, &buf)) |ch| {
                if (pw.paper and !paperLeaf(ch.td)) continue;
                if (pw.preserveGroup(fr, ch)) {
                    try pw.countGroup(ch.off, false);
                    continue;
                }
                if (ch.td == 15) {
                    const da = symbolDefAddr(pw.stream, pw.ref_off, pw.ref_entries, ch.off) orelse {
                        continue;
                    };
                    if (!pw.def_offs.contains(da)) {
                        continue;
                    }
                    if (pw.emptyPlan(da)) continue;
                    if (!pw.block_index.contains(da)) {
                        var b = BlockDef{ .addr = da };
                        b.record_handle = pw.gen.take();
                        b.block_handle = pw.gen.take();
                        b.end_handle = pw.gen.take();
                        blockName(pw.blocks.items, &.{}, pw.name_table, pw.stream, pw.def_offs.get(da).?, da, &b);
                        try pw.block_index.put(da, pw.blocks.items.len);
                        try pw.blocks.append(pw.gpa, b);
                    }
                    pw.blocks.items[pw.block_index.get(da).?].instances += 1;
                    pw.instances += 1;
                    continue;
                }
                if (ch.td == parametric_node) {
                    try pw.countPlugin(ch.off);
                    continue;
                }
                if (pw.roofFace(ch)) |face| {
                    var fbuf: [16]Edge = undefined;
                    for (pw.frameChildren(faceFrame(fr, face), &fbuf)) |fc| if (fc.td == 11) try pw.countGroup(fc.off, true);
                    continue;
                }
                if (addrOf(pw.stream, pw.ref_off, pw.ref_entries, ch.off)) |a| {
                    // A container writes no entity of its own but its children do, so
                    // descend. A leaf's children simply come back empty.
                    if (pw.sp < max_stack) {
                        pw.stack[pw.sp] = .{
                            .addr = a,
                            .depth = fr.depth + 1,
                            .groups = fr.groups and (ch.td == 11 or ch.td == 63),
                            .dim = if (!fr.groups) 0 else if (ch.td == 63) ch.off else if (ch.td == 11) fr.dim else 0,
                            .wall_products = ch.td == 68 and wallHasGroupProducts(pw.tree, ch.off),
                            .wall = ch.td == 68,
                            .roof = pw.bareRoof(ch),
                            .hidden = fr.hidden or pw.classOff(ch),
                        };
                        pw.sp += 1;
                    }
                }
            }
        }
    }

    /// Write the model-space entities of layer `L` to `w`.
    pub fn emitLayer(pw: *PlanWriter, w: *std.Io.Writer, L: *DxfLayer) !void {
        pw.sp = 0;
        pw.stack[0] = .{ .addr = L.addr, .depth = 0, .groups = true, .wall_products = false, .wall = false };
        pw.sp = 1;
        // A text (td10) does not store its own elevation; the layer's does. See `DxfLayer.z`.
        const layer_z = L.z * pw.k;
        const was_off = pw.lr.off;
        pw.lr.off = was_off or L.hidden;
        defer pw.lr.off = was_off;
        while (pw.sp > 0) {
            pw.sp -= 1;
            const fr = pw.stack[pw.sp];
            if (fr.depth >= max_depth) {
                continue;
            }
            var buf: [16]Edge = undefined;
            for (pw.frameChildren(fr, &buf)) |ch| {
                if (pw.paper and !paperLeaf(ch.td)) {
                    if (ch.td == 122) try pw.emitTagged(w, L, fr, ch, layer_z);
                    continue;
                }
                // A roof face writes its children in place, so they keep the stream order.
                const face = pw.roofFace(ch) orelse {
                    try pw.emitTagged(w, L, fr, ch, layer_z);
                    continue;
                };
                const ff = faceFrame(fr, face);
                var fbuf: [16]Edge = undefined;
                for (pw.frameChildren(ff, &fbuf)) |fc| try pw.emitTagged(w, L, ff, fc, layer_z);
            }
        }
    }

    /// Whether `ch` is of a hidden class in the default export, which writes the plan form of
    /// hidden content on off layers. With `--match-vectorworks` the plan-edge filter leaves such
    /// nodes to `Complete`, which leaves them out or, with `--classes-as-layers`, freezes them.
    fn classOff(pw: *const PlanWriter, ch: Edge) bool {
        const cx = pw.cx orelse return false;
        if (pw.paper or cx.omit_hidden or cx.omit_hidden_layers) return false;
        return switch (ch.td) {
            0, 16, 31 => false,
            else => cx.classHidden(ch.off) orelse false,
        };
    }

    pub fn emitTagged(pw: *PlanWriter, w: *std.Io.Writer, L: *DxfLayer, fr: Frame, ch: Edge, layer_z: f64) !void {
        const cx = pw.cx orelse return pw.emitChild(w, L, fr, ch, layer_z);
        var held: std.Io.Writer.Allocating = .init(pw.gpa);
        defer held.deinit();
        const was_off = pw.lr.off;
        pw.lr.off = was_off or fr.hidden or pw.classOff(ch);
        defer pw.lr.off = was_off;
        // An entity on an off layer leaves the extents as they were, as in `Complete.emit`.
        const bbox = pw.bbox;
        const ins_bbox = pw.ins_bbox;
        const placed = pw.placements.items.len;
        try pw.emitChild(&held.writer, L, fr, ch, layer_z);
        if (pw.lr.off) {
            pw.bbox = bbox;
            pw.ins_bbox = ins_bbox;
            for (pw.placements.items[placed..]) |*p| p.off = true;
        }
        if (held.written().len == 0) return;
        const tag = SourceTag{ .off = ch.off, .td = ch.td, .index = pw.tree.by_off.get(ch.off) orelse Tree.no_node, .scope = L.node };
        if (!pw.paper) return cx.tagged(w, held.written(), null, tag, .design_layer);
        const paper = try paperSpace(pw.gpa, held.written());
        defer pw.gpa.free(paper);
        try cx.tagged(w, paper, null, tag, .sheet_layer);
    }

    /// The td14 image `ch` on sheet layer `L` as one `IMAGE` on its class layer, written by
    /// `Complete.image` as on a design layer. The caller moves it to paper space. The model
    /// extents stay as they were, as for the other paper-space entities. When the node does not
    /// decode or `Complete.image` declines it, an `omitted` `graphic` row with the refusal
    /// detail is added, as on a design layer.
    fn paperImage(pw: *PlanWriter, w: *std.Io.Writer, L: *DxfLayer, ch: Edge, layer_z: f64) !void {
        const cx = pw.cx orelse return;
        const sc = CompleteScope{ .layer = L, .root = 0, .owner = H_BR_MODEL, .layer_z = layer_z };
        const wrote = switch (unsup_nodes.decodeAt(pw.stream, ch.off, .{ .plane_table = pw.plane_table })) {
            .image => |m| blk: {
                const T = try pw.lr.target(pw.gpa, pw.stream, ch, L);
                const bbox = cx.bbox;
                defer cx.bbox = bbox;
                if (!try cx.image(w, &sc, ch, m, T.name(), H_BR_MODEL, true)) break :blk false;
                pw.written[unsup_nodes.paint_type] += 1;
                pw.lr.wrote(T, L, unsup_nodes.paint_type);
                pw.total += 1;
                break :blk true;
            },
            else => false,
        };
        if (wrote) return;
        const ci = pw.tree.by_off.get(ch.off) orelse return;
        var detail = Complete.unmappedDetail(unsup_nodes.paint_type);
        if (try cx.unsupportedRefusal(ch.off)) |why| detail = try std.fmt.allocPrint(cx.arena.allocator(), "{s}. unsupported_nodes {s}", .{ detail, why });
        cx.up_hidden = false;
        try cx.row(ci, .graphic, &sc, L.name(), .omitted, .missing_dxf_mapping, detail, null);
    }

    /// Sheet viewport `ch` (td122) as a `VIEWPORT` on its class layer and its border on the
    /// off layer `_Viewport_Crop`. The caller moves both to paper space.
    pub fn emitViewport(pw: *PlanWriter, w: *std.Io.Writer, L: *DxfLayer, ch: Edge) !void {
        if (ch.size < 748 or ch.off + 748 > pw.stream.len) return;
        pw.viewport_id += 1;
        const T = try pw.lr.named(pw.gpa, pw.lr.classAt(pw.stream, ch.off) orelse "None");
        const B = try pw.lr.offLayer(pw.gpa, "_Viewport_Crop", "");
        try writeViewport(w, pw.stream, pw.tree, ch.off, pw.k, pw.viewport_id, T.name(), B.name(), pw.opts.matchStyle(), pw.gen);
        pw.lr.wrote(T, L, 122);
        pw.lr.wrote(B, L, 122);
        pw.written[122] += 1;
        pw.total += 1;
    }

    /// Write child `ch` of frame `fr` on layer `L` to `w`. A container that writes no entity
    /// of its own goes on the stack.
    pub fn emitChild(pw: *PlanWriter, w: *std.Io.Writer, L: *DxfLayer, fr: Frame, ch: Edge, layer_z: f64) !void {
        if (pw.paper and ch.td == 122) return pw.emitViewport(w, L, ch);
        if (pw.paper and ch.td == unsup_nodes.paint_type) return pw.paperImage(w, L, ch, layer_z);
        if (pw.plan_only and census3d(ch.td)) return;
        if (pw.preserveGroup(fr, ch) or (ch.td == 11 and fr.face != Tree.no_node)) {
            if (pw.container_index.get(ch.off)) |bi| {
                const T = try pw.lr.target(pw.gpa, pw.stream, ch, L);
                _ = try writeOriginInsert(w, pw.blocks.items[bi].name(), T.name(), nodePen(pw.stream, ch, pw.class_record), pw.gen, H_BR_MODEL);
                // A group container's children already carry world coordinates, so its
                // placement is the identity: the block's own extent is the extent it adds.
                try pw.placements.append(pw.gpa, .{
                    .parent = null,
                    .child = bi,
                    .m = .{ 1, 0, 0, 0, 1, 0, 0, 0, 1 },
                    .t = .{ 0, 0, 0 },
                    .k = 1.0,
                });
                pw.blocks.items[bi].placed += 1;
                pw.written[11] += 1;
                pw.lr.wrote(T, L, 11);
                pw.total += 1;
            }
            return;
        }
        // The inline duplicates of a qualifying wall's two block products:
        // polygon/wipeout boundary and the two line representations. Every
        // inline polyline under such a wall is its two-vertex centreline.
        if (fr.wall_products and (ch.td == 21 or ((ch.td == 2 or ch.td == 5) and wallInlineRepeat(pw.stream, pw.tree, ch.off, ch.td)))) return;
        if (roofBoxRepeat(pw.stream, pw.tree, ch.off, ch.td)) return;
        // The references of building.roof.hip and building.roof.two_edges write no line for the
        // 4 td2 directly in the roof.
        if (fr.roof and ch.td == 2) return;
        if (ch.td == 15) {
            // A symbol instance is one `INSERT`. Its children in the tree are
            // the *definition's* contents, reached from the definition's own
            // address, so descending here would draw them at local coordinates
            // in the wrong place, and skipping it drops the symbol entirely.
            if (symbolDefAddr(pw.stream, pw.ref_off, pw.ref_entries, ch.off)) |da| {
                if (pw.block_index.get(da)) |bi| {
                    // The attributes come first, because the `INSERT` has to
                    // declare them with group 66 when it has them. The definition
                    // is reached by the ref number the instance carries at +142,
                    // which is the same route `symbolDefAddr` takes to the
                    // address - and both are needed, the address for the geometry
                    // walk and the index for the records.
                    const def_ref = std.mem.readInt(u32, pw.stream[ch.off + 142 ..][0..4], .little);
                    const def_idx = pw.tree.by_ref.get(def_ref);
                    const inst_idx = pw.tree.by_off.get(ch.off);
                    var recs = if (def_idx != null and inst_idx != null)
                        try attributeRecords(pw.gpa, pw.stream, pw.tree, &pw.formats, def_idx.?, inst_idx.?, &pw.att_missing_format, false)
                    else
                        std.ArrayList(u32).empty;
                    defer recs.deinit(pw.gpa);
                    const T = try pw.lr.target(pw.gpa, pw.stream, ch, L);
                    var pl = symbolPlacement(pw.stream, pw.plane_table, ch.off, pw.k, &pw.plan_stats.invalid_scales);
                    const h = (try writeSymbolInsert(w, pl, &pw.blocks.items[bi], T.name(), pw.gen, recs.items.len != 0, H_BR_MODEL, &pw.plan_stats)) orelse {
                        pw.blocks.items[bi].m3d.nonfinite += 1;
                        return;
                    };
                    noteInsert(&pw.blocks.items[bi], pl);
                    // The extents need what the block holds, not just where it is placed:
                    // a reference's `$EXTMAX` can reach geometry that lives inside a block.
                    // See the fold after the definition walk.
                    pl.child = bi;
                    pl.in_wall = underWall(pw.tree, ch.off);
                    try pw.placements.append(pw.gpa, pl);
                    pw.blocks.items[bi].placed += 1;
                    const at = attribAnchor(pw.stream, pw.tree, def_idx, pl);
                    if (recs.items.len != 0) {
                        try writeAttribs(w, pw.stream, pw.tree, recs.items, &pw.formats, h, if (pw.lr.by_class) T.name() else "0", at[0], at[1], at[2], attrib_height_mm * pw.k, pw.gen, &pw.att_stats);
                        try writeSeqend(w, T.name(), h, pw.gen);
                        pw.att_instances += 1;
                    }
                    pw.written[15] += 1;
                    pw.lr.wrote(T, L, 15);
                    pw.total += 1;
                    // The block's contents reach the extents through the fold after the
                    // definition walk.
                    bboxGrow(&pw.ins_bbox, coord(pw.stream, ch.off + 222) * pw.k, coord(pw.stream, ch.off + 230) * pw.k);
                }
            }
            return;
        }
        if (ch.td == parametric_node) {
            // A plug-in object is placed like a symbol instance: its children are
            // in its own frame, and the node stores the matrix and translation
            // that map them to the layer (`writePluginInsert`). A plug-in whose
            // block would hold nothing gets no `INSERT` and is counted.
            const bi = pw.container_index.get(ch.off) orelse {
                return;
            };
            const T = try pw.lr.target(pw.gpa, pw.stream, ch, L);
            // Without a `Complete` (a test walk) the layer walk writes no ATTRIB.
            const ci = if (pw.cx != null) pw.tree.by_off.get(ch.off) else null;
            var recs = if (ci) |i|
                try attributeRecords(pw.gpa, pw.stream, pw.tree, &pw.formats, i, i, &pw.att_missing_format, true)
            else
                std.ArrayList(u32).empty;
            defer recs.deinit(pw.gpa);
            var pp = placementOf(pw.stream, ch.off + 240, ch.off + 312, pw.k);
            const h = try writeSymbolInsert(w, pp, &pw.blocks.items[bi], T.name(), pw.gen, recs.items.len != 0, H_BR_MODEL, &pw.plan_stats);
            if (h != null and recs.items.len != 0) {
                const at = attribAnchor(pw.stream, pw.tree, ci, pp);
                try writeAttribs(w, pw.stream, pw.tree, recs.items, &pw.formats, h.?, if (pw.lr.by_class) T.name() else "0", at[0], at[1], at[2], attrib_height_mm * pw.k, pw.gen, &pw.att_stats);
                try writeSeqend(w, T.name(), h.?, pw.gen);
                pw.att_instances += 1;
                _ = try pw.attdef_of.getOrPutValue(pw.gpa, bi, ci.?);
            }
            pp.child = bi;
            pp.in_wall = underWall(pw.tree, ch.off);
            try pw.placements.append(pw.gpa, pp);
            pw.blocks.items[bi].placed += 1;
            pw.written[86] += 1;
            pw.lr.wrote(T, L, parametric_node);
            pw.total += 1;
            bboxGrow(&pw.ins_bbox, coord(pw.stream, ch.off + 312) * pw.k, coord(pw.stream, ch.off + 320) * pw.k);
            return;
        }
        // The drawn-text rule. A text (td10) is a *definition* of a label, not
        // the label: a title-block field or a plug-in object's display string.
        // Only text whose whole ancestor chain below the layer is groups (td11)
        // or a td63 dimension header is a label the drawing shows - which is 9
        // of one document's 1,044 text nodes, and those 9 are exactly its
        // reference's 9 `MTEXT`. Writing the other 1,035 would put 1,044 labels on a
        // drawing that holds 9, so the rule is load-bearing, not a filter.
        if (ch.td == 10 and !fr.groups) {
            pw.declined_text += 1;
            return;
        }
        var tbuf: [64]u8 = undefined;
        const text = if (ch.td == 10 and fr.dim != 0) dimensionText(&tbuf, pw.stream, pw.tree, fr.dim, ch, pw.k, pw.opts.feet_inches, false) else null;
        if (ch.td == extrude_node) {
            var why: PrismDecline = undefined;
            const pr = try readPrism(pw.gpa, pw.stream, pw.tree, ch.off, pw.k, &why) orelse {
                const shells = (if (why == .several_lattices) try readMultiPrism(pw.gpa, pw.stream, pw.tree, ch.off, pw.k, &why) else null) orelse {
                    pw.declined_prism[@intFromEnum(why)] += 1;
                    return;
                };
                defer freeCsg(pw.gpa, shells);
                const T = try pw.lr.target(pw.gpa, pw.stream, ch, L);
                for (shells) |*sh| {
                    const h = pw.gen.take();
                    const start = pw.sab.items.len;
                    try writeSab(pw.gpa, &pw.sab, sh.v, &sh.fs, boxCenter(sh.v));
                    try pw.solids.append(pw.gpa, .{ .handle = h, .start = start, .len = pw.sab.items.len - start });
                    try emit3dSolidPen(w, T.name(), nodeLineweight(pw.stream, ch, pw.class_record), matchSolidPen(pw.stream, ch, pw.class_record), pw.opts.matchStyle(), h, H_BR_MODEL);
                    for (sh.v) |p| bboxGrow(&pw.bbox, p[0], p[1]);
                    // A literal index, so a search for the node type finds this writer.
                    pw.written[24] += 1;
                    pw.lr.wrote(T, L, ch.td);
                    pw.total += 1;
                }
                return;
            };
            defer pw.gpa.free(pr.v);
            var fs = try prismFaces(pw.gpa, pr);
            defer fs.deinit(pw.gpa);
            var lo = pr.v[0];
            var hi = pr.v[0];
            for (pr.v) |p| for (0..3) |i| {
                lo[i] = @min(lo[i], p[i]);
                hi[i] = @max(hi[i], p[i]);
            };
            const center = [3]f64{ (lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2, (lo[2] + hi[2]) / 2 };
            const T = try pw.lr.target(pw.gpa, pw.stream, ch, L);
            const h = pw.gen.take();
            const start = pw.sab.items.len;
            try writeSab(pw.gpa, &pw.sab, pr.v, &fs, center);
            try pw.solids.append(pw.gpa, .{ .handle = h, .start = start, .len = pw.sab.items.len - start });
            try emit3dSolidPen(w, T.name(), nodeLineweight(pw.stream, ch, pw.class_record), matchSolidPen(pw.stream, ch, pw.class_record), pw.opts.matchStyle(), h, H_BR_MODEL);
            for (pr.v) |p| bboxGrow(&pw.bbox, p[0], p[1]);
            // A literal index, so a search for the node type finds this writer.
            pw.written[24] += 1;
            pw.lr.wrote(T, L, ch.td);
            pw.total += 1;
            return;
        }
        // A CSG tree directly under a wall is the wall's 3D body. A reference with 16 on two
        // layers draws those walls as their 2D sides and holds no 3DSOLID on either layer.
        if (ch.td == csg_tree_node and fr.wall) {
            pw.declined_csg[@intFromEnum(CsgDecline.wall_body)] += 1;
            return;
        }
        if (ch.td == csg_tree_node) {
            var why: CsgDecline = undefined;
            const shells = try readCsg(pw.gpa, pw.stream, pw.tree, ch.off, pw.k, &why) orelse {
                pw.declined_csg[@intFromEnum(why)] += 1;
                return;
            };
            defer freeCsg(pw.gpa, shells);
            const T = try pw.lr.target(pw.gpa, pw.stream, ch, L);
            for (shells) |sh| {
                var lo = sh.v[0];
                var hi = sh.v[0];
                for (sh.v) |p| for (0..3) |i| {
                    lo[i] = @min(lo[i], p[i]);
                    hi[i] = @max(hi[i], p[i]);
                };
                const center = [3]f64{ (lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2, (lo[2] + hi[2]) / 2 };
                const h = pw.gen.take();
                const start = pw.sab.items.len;
                try writeSab(pw.gpa, &pw.sab, sh.v, &sh.fs, center);
                try pw.solids.append(pw.gpa, .{ .handle = h, .start = start, .len = pw.sab.items.len - start });
                try emit3dSolidPen(w, T.name(), nodeLineweight(pw.stream, ch, pw.class_record), matchSolidPen(pw.stream, ch, pw.class_record), pw.opts.matchStyle(), h, H_BR_MODEL);
                for (sh.v) |p| bboxGrow(&pw.bbox, p[0], p[1]);
                // A literal index, so a search for the node type finds this writer. It
                // counts 3DSOLIDs, so 3DSOLID = written[24] + written[84]
                // holds when one result has several shells.
                pw.written[84] += 1;
                pw.lr.wrote(T, L, ch.td);
                pw.total += 1;
            }
            return;
        }
        if (solidGroup(ch.td)) {
            pw.declined_body += 1;
            return;
        }
        if (zeroLine(pw.stream, ch, pw.k)) {
            pw.declined_zero += 1;
            return;
        }
        // A two-vertex polyline (td21) directly under a wall is the wall's
        // centreline. It lies midway between the wall's two side LINEs in all 113
        // measured in four documents. The references, and Vectorworks' own plot of
        // one of them, draw the sides and no centreline.
        if (fr.wall and ch.td == 21 and ch.size == 144 + 2 * 36) {
            return;
        }
        if (fr.wall and pw.cx != null and wallWeightless(pw.stream, ch, pw.class_record)) {
            return;
        }
        if (if (fr.wall and pw.cx != null) wallComponent(pw.stream, ch, pw.k, pw.class_record, pw.mask_points, pw.fills) else null) |piece| {
            const z: f64 = if (pw.opts.matchStyle() and !onWorkingPlane(pw.stream, ch.off)) layer_z else 0;
            switch (piece) {
                .mask => |q| {
                    const T = try pw.lr.target(pw.gpa, pw.stream, ch, L);
                    if (!try emitNodeWipeout(w, pw.stream, ch, T.name(), nodeLineweight(pw.stream, ch, pw.class_record), q, .{ .v = z }, pw.gen, H_BR_MODEL)) return;
                    for (q) |p| bboxGrow(&pw.bbox, p.x, p.y);
                    pw.masked += 1;
                },
                .solid => |q| {
                    const T = try pw.lr.target(pw.gpa, pw.stream, ch, L);
                    try emitSolid(w, T.name(), nodeLineweight(pw.stream, ch, pw.class_record), 255, q, z, pw.gen, H_BR_MODEL);
                    for (q) |p| bboxGrow(&pw.bbox, p.x, p.y);
                },
                .hatch => |q| {
                    const T = try pw.lr.target(pw.gpa, pw.stream, ch, L);
                    try emitHatch(w, T.name(), q, z, white_pattern_fill, pw.gen, H_BR_MODEL);
                    try growPolyline(&pw.bbox, null, q[0 .. q.len - 1], true);
                },
                .none => return,
            }
            pw.total += 1;
            pw.cx.?.planZ(L, layer_z, ch.off);
            return;
        }
        const bezier = bezierSpline(pw.stream, pw.plane_table, ch, pw.k, pw.points);
        const cubic = if (bezier == null) cubicSpline(pw.stream, ch, pw.k, pw.points) orelse openCubicSpline(pw.stream, ch, pw.k, pw.points) else null;
        const spans = if (bezier == null and cubic == null) polylineSpanSpline(pw.stream, ch, pw.k, pw.points) else null;
        if (bezier orelse cubic orelse spans) |curve| {
            const T = try pw.lr.target(pw.gpa, pw.stream, ch, L);
            if (if (pw.fills) maskOutline(pw.stream, ch, pw.k, pw.class_record, null, pw.mask_points) else null) |q| {
                const z: Z = .{ .v = if (pw.opts.matchStyle() and !onWorkingPlane(pw.stream, ch.off)) layer_z else 0 };
                if (try emitNodeWipeout(w, pw.stream, ch, T.name(), nodeLineweight(pw.stream, ch, pw.class_record), q, z, pw.gen, H_BR_MODEL)) {
                    for (q) |p| bboxGrow(&pw.bbox, p.x, p.y);
                    pw.masked += 1;
                    pw.total += 1;
                }
            }
            // The reference writes a filled curve's HATCH just before its SPLINE.
            if (if (pw.fills) hatchColour(pw.stream, ch, pw.class_record) else null) |fc| {
                if (fc) |c| {
                    if (splineHatch(curve, pw.mask_points)) |q| {
                        try emitHatch(w, T.name(), q, curve.z, c, pw.gen, H_BR_MODEL);
                        pw.hatched += 1;
                        pw.total += 1;
                    }
                } else pw.hatch_declined += 1;
            }
            {
                const saved_lt = setLineType(pw.stream, ch);
                defer main.cur_ltype = saved_lt;
                try emitSpline(w, T.name(), nodeLineweight(pw.stream, ch, pw.class_record), nodePen(pw.stream, ch, pw.class_record), curve, pw.gen, H_BR_MODEL);
            }
            // The header takes the control points of a SPLINE. A Vectorworks DWG states
            // $EXTMIN y -11029710.25708672, the lowest control point of one of its SPLINEs,
            // while the quadratic curve reaches -11029710.065.
            for (curve.ctrl) |p| bboxGrow(&pw.bbox, p.x, p.y);
            pw.written[21] += 1;
            pw.lr.wrote(T, L, 21);
            pw.total += 1;
            if (cubic != null) pw.cubic_splined += 1;
            return;
        }
        if ((ch.td == 5 or ch.td == 21) and !verticesInHeaderBox(pw.stream, ch)) {
            return;
        }
        const T = try pw.lr.target(pw.gpa, pw.stream, ch, L);
        if (ch.td == 3 and ch.size == 188 and
            pw.filled_classes.contains(std.mem.readInt(u16, pw.stream[ch.off + 0x20 ..][0..2], .little)) and
            boxCorners(pw.stream, ch.off, pw.k, pw.points[0..4]))
        {
            try emitSolid(w, T.name(), nodeLineweight(pw.stream, ch, pw.class_record), 256, pw.points[0..4], layer_z, pw.gen, H_BR_MODEL);
            for (pw.points[0..4]) |p| bboxGrow(&pw.bbox, p.x, p.y);
            pw.written[3] += 1;
            pw.lr.wrote(T, L, 3);
            if (pw.cx) |cx| cx.planZ(L, layer_z, ch.off);
            pw.total += 1;
            return;
        }
        if (pw.fills and foregroundBox(pw.stream, ch, pw.k, pw.points[0..4])) {
            try emitSolid(w, T.name(), nodeLineweight(pw.stream, ch, pw.class_record), 7, pw.points[0..4], layer_z, pw.gen, H_BR_MODEL);
            for (pw.points[0..4]) |p| bboxGrow(&pw.bbox, p.x, p.y);
            pw.written[3] += 1;
            pw.lr.wrote(T, L, 3);
            if (pw.cx) |cx| cx.planZ(L, layer_z, ch.off);
            pw.total += 1;
            return;
        }
        // A td13 takes its WIPEOUT from `Complete.model2d`, which writes its SPLINE after it. A
        // WIPEOUT here would tag the node as written, and the complete walk would skip it.
        const fz: f64 = if (pw.opts.matchStyle() and !onWorkingPlane(pw.stream, ch.off)) layer_z else 0;
        const imaged = if (pw.cx) |cx| pw.fills and ch.td != unsup_nodes.rbox_type and text == null and try cx.imageFill(w, ch, T.name(), fz, pw.gen, pw.mask_points, &pw.bbox) else false;
        const fills: usize = if (imaged) 1 else if (pw.fills and ch.td != unsup_nodes.rbox_type and text == null) try emitModelFills(w, pw.stream, ch, pw.k, pw.class_record, T.name(), pw.mask_points, &pw.bbox, pw.gen, &pw.masked, &pw.hatched, &pw.hatch_declined, pw.tree, pw.name_table, .{ .v = fz }) else 0;
        pw.total += fills;
        if (fills != 0) if (pw.cx) |cx| cx.planZ(L, layer_z, ch.off);
        if (unstrokedLine(pw.stream, ch, pw.class_record)) {
            pw.unstroked_lines += 1;
            return;
        }
        if (fills != 0 and unstroked(pw.stream, ch, pw.class_record)) {
            pw.unstroked_n += 1;
            return;
        }
        if (pw.cx != null) if (weightless(pw.stream, ch, pw.class_record)) |wl| switch (wl) {
            .fill => if (fills != 0) return,
            .nothing => if (pw.opts.matchStyle()) return,
        };
        if (try emitNode(w, pw.stream, ch, text, T.name(), nodeLineweight(pw.stream, ch, pw.class_record), nodePen(pw.stream, ch, pw.class_record), pw.opts.matchStyle(), pw.points, &pw.nn, &pw.bbox, null, pw.size_bad, pw.curve_bad, pw.gen, pw.k, pw.opts.text_ascent, layer_z, H_BR_MODEL, false)) {
            if (nodeLineweight(pw.stream, ch, pw.class_record) == -3) pw.lw_unknown += 1;
            pw.written[ch.td] += 1;
            pw.lr.wrote(T, L, ch.td);
            if (pw.cx) |cx| cx.planZ(L, layer_z, ch.off);
            pw.total += 1;
            if (pw.cx != null and (ch.td == 2 or ch.td == 6)) {
                if (endMarkers(pw.stream, pw.tree, ch.off)) |ms| {
                    const scale = main.layerScale(pw.stream, L.node);
                    const mz: Z = .{ .v = if (pw.opts.matchStyle() and !onWorkingPlane(pw.stream, ch.off)) layer_z else 0 };
                    pw.total += try writeEndMarkers(w, pw.stream, ch, ms, T.name(), nodeLineweight(pw.stream, ch, pw.class_record), nodePen(pw.stream, ch, pw.class_record), pw.opts.matchStyle(), pw.k, scale, mz, pw.gen, &pw.nn, H_BR_MODEL);
                }
            }
        } else if (addrOf(pw.stream, pw.ref_off, pw.ref_entries, ch.off)) |a| {
            // A container writes no entity of its own but its children do, so
            // descend. A leaf's children simply come back empty.
            if (pw.sp < max_stack) {
                pw.stack[pw.sp] = .{
                    .addr = a,
                    .depth = fr.depth + 1,
                    .groups = fr.groups and (ch.td == 11 or ch.td == 63),
                    .dim = if (!fr.groups) 0 else if (ch.td == 63) ch.off else if (ch.td == 11) fr.dim else 0,
                    .wall_products = ch.td == 68 and wallHasGroupProducts(pw.tree, ch.off),
                    .wall = ch.td == 68,
                    .roof = pw.bareRoof(ch),
                    .hidden = fr.hidden or pw.classOff(ch),
                };
                pw.sp += 1;
            }
        }
    }

    /// Add the definitions that are reachable only through a block. The walk from the
    /// layers does not reach them, because a definition's own references are not on a layer.
    pub fn nestBlocks(pw: *PlanWriter) !void {
        var scanned: usize = 0;
        var nested = std.ArrayList(u64).empty;
        defer nested.deinit(pw.gpa);
        while (scanned < pw.blocks.items.len) {
            if (pw.blocks.items[scanned].container) {
                const root = pw.tree.by_off.get(@intCast(pw.blocks.items[scanned].addr)) orelse {
                    scanned += 1;
                    continue;
                };
                if (pw.blocks.items[scanned].parametric) {
                    var reached = std.ArrayList(u32).empty;
                    defer reached.deinit(pw.gpa);
                    try pluginReached(pw.gpa, pw.stream, pw.tree, root, &reached);
                    for (reached.items) |ci| {
                        const child_off = pw.tree.off[ci];
                        if (pw.tree.td[ci] == parametric_node) {
                            try pw.countPlugin(child_off);
                            continue;
                        }
                        const da = symbolDefAddr(pw.stream, pw.ref_off, pw.ref_entries, child_off) orelse continue;
                        const def_off = pw.def_offs.get(da) orelse continue;
                        if (pw.emptyPlan(da)) continue;
                        if (!pw.block_index.contains(da)) {
                            var b = BlockDef{ .addr = da };
                            b.record_handle = pw.gen.take();
                            b.block_handle = pw.gen.take();
                            b.end_handle = pw.gen.take();
                            blockName(pw.blocks.items, &.{}, pw.name_table, pw.stream, def_off, da, &b);
                            try pw.block_index.put(da, pw.blocks.items.len);
                            try pw.blocks.append(pw.gpa, b);
                        }
                        pw.blocks.items[pw.block_index.get(da).?].instances += 1;
                    }
                    scanned += 1;
                    continue;
                }
                var tree_stack = std.ArrayList(u32).empty;
                defer tree_stack.deinit(pw.gpa);
                try tree_stack.append(pw.gpa, root);
                while (tree_stack.pop()) |top| {
                    var children = pw.tree.children(top);
                    while (children.next_()) |ci| {
                        const td = pw.tree.td[ci];
                        if (td == 0) continue;
                        const child_off = pw.tree.off[ci];
                        if (td == parametric_node) {
                            try pw.countPlugin(child_off);
                            continue;
                        }
                        if (td == 11) {
                            const bi = try ensureContainerBlock(pw.gpa, &pw.blocks, &pw.container_index, pw.name_table, pw.stream, child_off, pw.gen);
                            pw.blocks.items[bi].instances += 1;
                            pw.blocks.items[bi].inlined = pw.inline_groups.contains(child_off);
                            continue;
                        }
                        if (td == 15) {
                            const da = symbolDefAddr(pw.stream, pw.ref_off, pw.ref_entries, child_off) orelse continue;
                            const def_off = pw.def_offs.get(da) orelse continue;
                            if (pw.emptyPlan(da)) continue;
                            if (!pw.block_index.contains(da)) {
                                var b = BlockDef{ .addr = da };
                                b.record_handle = pw.gen.take();
                                b.block_handle = pw.gen.take();
                                b.end_handle = pw.gen.take();
                                blockName(pw.blocks.items, &.{}, pw.name_table, pw.stream, def_off, da, &b);
                                try pw.block_index.put(da, pw.blocks.items.len);
                                try pw.blocks.append(pw.gpa, b);
                            }
                            pw.blocks.items[pw.block_index.get(da).?].instances += 1;
                            continue;
                        }
                        if (isPrGroup(td)) try tree_stack.append(pw.gpa, ci);
                    }
                }
                scanned += 1;
                continue;
            }
            nested.clearRetainingCapacity();
            try nested.append(pw.gpa, pw.blocks.items[scanned].addr);
            while (nested.pop()) |top| {
                const at_definition = top == pw.blocks.items[scanned].addr;
                for (childrenOf(pw.edges, top)) |ch| {
                    if (ch.td == 11 and at_definition and !pw.blocks.items[scanned].parametric) {
                        if (drawnDefinitionGroup(pw.stream, pw.tree, ch.off, pw.opts.matchStyle())) {
                            const bi = try ensureContainerBlock(pw.gpa, &pw.blocks, &pw.container_index, pw.name_table, pw.stream, ch.off, pw.gen);
                            pw.blocks.items[bi].instances += 1;
                            pw.blocks.items[bi].inlined = pw.inline_groups.contains(ch.off);
                        }
                        continue;
                    }
                    if (ch.td == 15) {
                        const da = symbolDefAddr(pw.stream, pw.ref_off, pw.ref_entries, ch.off) orelse continue;
                        const def_off = pw.def_offs.get(da) orelse continue;
                        if (pw.emptyPlan(da)) continue;
                        if (!pw.block_index.contains(da)) {
                            var b = BlockDef{ .addr = da };
                            b.record_handle = pw.gen.take();
                            b.block_handle = pw.gen.take();
                            b.end_handle = pw.gen.take();
                            blockName(pw.blocks.items, &.{}, pw.name_table, pw.stream, def_off, da, &b);
                            try pw.block_index.put(da, pw.blocks.items.len);
                            try pw.blocks.append(pw.gpa, b);
                        }
                        pw.blocks.items[pw.block_index.get(da).?].instances += 1;
                        continue;
                    }
                    if (ch.td == parametric_node) {
                        try pw.countPlugin(ch.off);
                        continue;
                    }
                    if (addrOf(pw.stream, pw.ref_off, pw.ref_entries, ch.off)) |a| try nested.append(pw.gpa, a);
                }
            }
            scanned += 1;
        }
    }

    /// The definition node of symbol plan block `b`, as the (definition, instance) pair `blockAttdefs`
    /// takes, when the definition has attribute records; the block then takes their ATTDEFs. Null for a
    /// plug-in or group block, or a definition without records.
    fn symbolAttdefs(pw: *PlanWriter, b: *const BlockDef) !?[2]u32 {
        if (b.parametric or b.container) return null;
        const def_off = pw.def_offs.get(b.addr) orelse return null;
        const di = pw.tree.by_off.get(def_off) orelse return null;
        var missing: usize = 0;
        var recs = try attributeRecords(pw.gpa, pw.stream, pw.tree, &pw.formats, di, di, &missing, false);
        defer recs.deinit(pw.gpa);
        return if (recs.items.len == 0) null else .{ di, di };
    }

    /// Write each block body to `blks` and its extent primitives to `ext`.
    pub fn writeBlockBodies(pw: *PlanWriter, blks: *std.Io.Writer, ext: *ExtRec) !void {
        var dctx = DefWalk{
            .cx = pw.cx,
            .fills = pw.fills,
            .acis = pw.opts.acis,
            .match = pw.opts.matchStyle(),
            .stream = pw.stream,
            .class_record = pw.class_record,
            .lw_unknown = &pw.lw_unknown,
            .edges = pw.edges,
            .ref_off = pw.ref_off,
            .ref_entries = pw.ref_entries,
            .points = pw.points,
            .gen = pw.gen,
            .size_bad = pw.size_bad,
            .curve_bad = pw.curve_bad,
            .nn = &pw.blk_nn,
            .bbox = &pw.blk_bbox,
            .placements = &pw.placements,
            .by_addr = &pw.block_index,
            .container_by_off = &pw.container_index,
            .blocks = pw.blocks.items,
            .written = pw.written,
            .k = pw.k,
            .ascent = pw.opts.text_ascent,
            .feet_inches = pw.opts.feet_inches,
            .gpa = pw.gpa,
            .tree = pw.tree,
            .formats = &pw.formats,
            .att_stats = &pw.att_stats,
            .att_missing_format = &pw.att_missing_format,
            .att_instances = &pw.att_instances,
            .declined_zero = &pw.declined_zero,
            .declined_solid = &pw.declined_solid,
            .declined_body = &pw.declined_body,
            .def_offs = pw.def_offs,
            .plan = &pw.plan_stats,
            .sab = &pw.sab,
            .solids = &pw.solids,
            .declined_prism = &pw.declined_prism,
            .declined_csg = &pw.declined_csg,
            .block_solids = &pw.block_solids,
            .plugin_dupes = &pw.plugin_dupes,
            .plugin_same_text = &pw.plugin_same_text,
            .pattern_scale = pw.pattern_scale orelse 0,
            .pattern_lines = &pw.pattern_lines,
            .pattern_declined = &pw.pattern_declined,
            .mask_points = pw.mask_points,
            .masked = &pw.masked,
            .hatched = &pw.hatched,
            .hatch_declined = &pw.hatch_declined,
            .unstroked = &pw.unstroked_n,
            .cubic_splined = &pw.cubic_splined,
            .unstroked_lines = &pw.unstroked_lines,
            .ext = ext,
            .no_solids = pw.plan_only,
            .tag_children = pw.cx != null,
            .draws = if (pw.cx) |cx| cx.draws else &.{},
            .attrib_nodes = &pw.attrib_nodes,
            .attrib_keys = &pw.attrib_keys,
        };
        var held: std.Io.Writer.Allocating = .init(pw.gpa);
        defer held.deinit();
        var groups = std.ArrayList(GroupBlock).empty;
        defer {
            for (groups.items) |g| pw.gpa.free(g.text);
            groups.deinit(pw.gpa);
        }
        // Both modes write a plug-in's drawn td11 groups as Group blocks, as the references do.
        // Without a `Complete` (a test walk) they stay inline.
        if (pw.cx != null) dctx.groups = &groups;
        var group_defs = std.ArrayList(BlockDef).empty;
        defer group_defs.deinit(pw.gpa);
        for (pw.blocks.items, 0..) |*b, bi| {
            if (b.inlined) continue;
            b.text_lo = blks.end;
            try writeBlockHeader(blks, b);
            // The body's own extent, and the identity of the block it belongs to: an `INSERT`
            // written inside this body sits in *this* block, not in model space, and may be walked
            // before or after the block it names. Both facts are what the fold below needs.
            dctx.bbox = &b.bbox;
            dctx.box3 = &b.box3;
            dctx.cur_block = bi;
            b.ext_lo = ext.prims.items.len;
            if (pw.cx) |cx| {
                held.clearRetainingCapacity();
                b.entities = if (b.leader) |l| try pw.writeLeader(&held.writer, b, l) else try emitDefinition(&held.writer, &dctx, b.addr, 0, b.parametric, b.container, b.record_handle);
                try PlanWriter.tagBody(pw.tree, cx, blks, held.written(), wrappedGroup(pw.tree, cx, b));
            } else b.entities = try emitDefinition(blks, &dctx, b.addr, 0, b.parametric, b.container, b.record_handle);
            b.ext_hi = ext.prims.items.len;
            bboxGrow(&pw.blk_bbox, b.bbox[0], b.bbox[1]);
            bboxGrow(&pw.blk_bbox, b.bbox[2], b.bbox[3]);
            if (pw.cx) |cx| {
                const di: ?[2]u32 = if (pw.attdef_of.get(bi)) |ci| .{ ci, ci } else try pw.symbolAttdefs(b);
                if (di) |d| b.attdefs = try cx.writeBlockAttdefs(blks, b, d);
            }
            try writeBlockEnd(blks, b);
            b.text_hi = blks.end;
            for (groups.items) |g| {
                try writeBlockHeader(blks, &g.def);
                try PlanWriter.tagBody(pw.tree, pw.cx.?, blks, g.text, g.node);
                if (groupOwnsRecords(pw.tree, g.node)) _ = try pw.cx.?.writeBlockAttdefs(blks, &g.def, .{ g.node, g.node });
                try writeBlockEnd(blks, &g.def);
                try group_defs.append(pw.gpa, g.def);
                pw.gpa.free(g.text);
            }
            groups.clearRetainingCapacity();
        }
        if (pw.cx != null) blks.end = dropEmptySymbols(pw.blocks.items, blks.buffer, blks.end).end;
        try pw.blocks.appendSlice(pw.gpa, group_defs.items);
        dctx.cur_block = null;
        dctx.box3 = null;
        dctx.ext = null;
    }

    /// The td11 of container block `b` when it sits in a wall line wrapper in match mode, or
    /// null. `tagBody` leaves its INSERT in the wrapper untagged, so its body takes the group
    /// as scope.
    pub fn wrappedGroup(tree: *const Tree, cx: *const Complete, b: *const BlockDef) ?u32 {
        if (!b.container or !cx.omit_hidden_layers) return null;
        const i = tree.by_off.get(b.addr) orelse return null;
        const p = tree.parent[i];
        if (tree.td[i] != 11 or p == Tree.no_node or tree.td[p] != 11) return null;
        if (tree.parent[p] == Tree.no_node or tree.td[tree.parent[p]] != 68) return null;
        return i;
    }

    /// Copy block body `src` to `w` without its `markChild` records. Each entity gets the
    /// `VWX_SOURCE` of the child named by the marker before it, in the scope of that child.
    /// A child with no td31, td16 or td86 ancestor has no scope, and its entities stay untagged.
    /// The body of the block of td11 group `group` takes the group as scope, as `Complete.group`
    /// gives it. A td11 marker comes before the INSERT of a group block only. In match mode that
    /// INSERT stays untagged, as `Complete.group` writes it. The default export writes a group
    /// of a definition as block 'VW_BLOCK_<td11> (2D)', scoped by the td16, and tags its INSERT.
    pub fn tagBody(tree: *const Tree, cx: *Complete, w: anytype, src: []const u8, group: ?u32) !void {
        var at = std.mem.indexOf(u8, src, child_mark) orelse src.len;
        try w.writeAll(src[0..at]);
        while (at < src.len) {
            const nl = std.mem.indexOfScalarPos(u8, src, at + child_mark.len, '\n').?;
            const off = try std.fmt.parseInt(usize, src[at + child_mark.len .. nl], 10);
            const end = std.mem.indexOfPos(u8, src, nl + 1, child_mark) orelse src.len;
            const seg = src[nl + 1 .. end];
            at = end;
            if (seg.len == 0) continue;
            const i = tree.by_off.get(off).?;
            const s = scopeNode(tree, i) orelse {
                try w.writeAll(seg);
                continue;
            };
            // In match mode the INSERT of a td11 Group block stays untagged (`Complete.group`
            // scopes that block by the td11). It still takes the group's class layer with
            // `--classes-as-layers`, as `Complete.insert` gives it: the rosetta references put
            // a group's INSERT inside a block on a class layer, never on layer 0.
            if (tree.td[i] == 11 and cx.omit_hidden_layers) {
                const C = if (hasLayer0(seg)) try cx.lr.blockTarget(cx.gpa, cx.stream, off, pluginAbove(tree, i)) else null;
                if (C) |c| {
                    c.written += 1;
                    try writeLayer0As(w, seg, c.name());
                } else try w.writeAll(seg);
                continue;
            }
            const kind: export_report.ScopeKind = if (group != null) .group else switch (tree.td[s]) {
                31 => .design_layer,
                16 => .definition,
                else => .plugin,
            };
            var block_off: [@as(DxfLayer, .{}).buf.len]u8 = undefined;
            var block_layer: ?[]const u8 = null;
            const hid_below = hiddenBelow(tree, cx, i, s);
            const hid_layer = hiddenLayerScope(tree, cx, s);
            if ((hid_below or hid_layer) and hasLayer0(seg)) {
                if (cx.omit_hidden) continue;
                const hc = if (hid_below and !hid_layer and cx.freeze_hidden) cx.hiddenClass(i) else null;
                const A = if (hc) |cn| try cx.lr.frozenLayer(cx.gpa, cn) else try cx.lr.archive(cx.gpa, "0");
                A.written += 1;
                @memcpy(block_off[0..A.len], A.name());
                block_layer = block_off[0..A.len];
            } else if (hasLayer0(seg)) {
                const plug = if (tree.td[i] == unsup_nodes.paint_type) null else pluginAbove(tree, i);
                if (try cx.lr.blockTarget(cx.gpa, cx.stream, off, plug)) |C| {
                    C.written += 1;
                    @memcpy(block_off[0..C.len], C.name());
                    block_layer = block_off[0..C.len];
                }
            }
            try cx.tagged(w, seg, block_layer, .{ .off = off, .td = tree.td[i], .index = i, .scope = tree.off[group orelse s] }, kind);
        }
    }
};

/// Whether the class of node `i`, or of a container of `i` below scope `s`, is hidden.
/// A plug-in can draw a text in a hidden class, and the Vectorworks DXF holds it on that
/// class's frozen layer.
fn hiddenBelow(tree: *const Tree, cx: *const Complete, i: u32, s: u32) bool {
    var x = i;
    while (x != s and x != Tree.no_node) : (x = tree.parent[x]) {
        if (cx.classHidden(tree.off[x]) orelse false) return true;
    }
    return false;
}

/// Whether scope `s` is a hidden design layer that the default export writes. `PlanWriter`
/// writes a group there as a 'Group' block, whose entities go on `0 (hidden)`.
fn hiddenLayerScope(tree: *const Tree, cx: *const Complete, s: u32) bool {
    if (cx.omit_hidden_layers or tree.td[s] != 31) return false;
    return layerHidden(cx.stream, tree.off[s]);
}

/// The stream offset of the nearest plug-in that holds node `i` inside its td31 or td16.
fn pluginAbove(tree: *const Tree, i: u32) ?usize {
    var p = tree.parent[i];
    while (p != Tree.no_node) : (p = tree.parent[p]) {
        switch (tree.td[p]) {
            31, 16 => return null,
            parametric_node => return tree.off[p],
            else => {},
        }
    }
    return null;
}

/// The reference number of the active class: the u32 at `+0x146` of the first td43 node.
/// `NameClass` sets it. In the rosetta streams it is always the reference of a td94 class
/// record.
fn activeClass(stream: []const u8, tree: *const Tree) ?u32 {
    for (tree.td, tree.off) |td, off| {
        if (td != 43) continue;
        if (std.mem.readInt(u32, stream[off..][0..4], .little) < 0x14a) return null;
        return std.mem.readInt(u32, stream[off + 0x146 ..][0..4], .little);
    }
    return null;
}

test "activeClass: the u32 at +0x146 of the first td43 node" {
    const a = std.testing.allocator;
    var s = TestStream{};
    defer s.deinit();
    _ = try s.node(min_node_size, 76);
    const first = try s.node(370, 43);
    std.mem.writeInt(u32, s.buf.items[first + 0x146 ..][0..4], 12, .little);
    const second = try s.node(370, 43);
    std.mem.writeInt(u32, s.buf.items[second + 0x146 ..][0..4], 11, .little);
    var tree = try parseTree(a, s.buf.items);
    defer testFreeTree(&tree);
    try std.testing.expectEqual(@as(?u32, 12), activeClass(s.buf.items, &tree));
    var short = TestStream{};
    defer short.deinit();
    _ = try short.node(0x140, 43);
    var tree2 = try parseTree(a, short.buf.items);
    defer testFreeTree(&tree2);
    try std.testing.expectEqual(@as(?u32, null), activeClass(short.buf.items, &tree2));
}

/// The nearest td31, td16 or td86 container of node `i`. `Complete.walk` writes a node in the
/// scope of that container.
fn scopeNode(tree: *const Tree, i: u32) ?u32 {
    var p = tree.parent[i];
    while (p != Tree.no_node) : (p = tree.parent[p]) {
        switch (tree.td[p]) {
            31, 16, parametric_node => return p,
            else => {},
        }
    }
    return null;
}

/// The header extent of a document with no entity: the printed page times the design layer
/// scale, centred on the origin. The print record follows the 32 bytes of its paper and page
/// rectangles, 8 `i32` in dots, and starts with the `i16` values 600, 600, 1 and 100. The page
/// rectangle ends with its bottom and right edges. control.blank.imperial and control.blank.mm
/// hold a 6800 by 4758 page at 600 dpi and layer scale 50, and Vectorworks writes $EXTMAX
/// 198.25, 283.333 inches. text2bim-2025, from the public Text2BIM repository, holds the same
/// page. A scale read at the wrong offset gives it 6.2e201, and a scale above
/// `page_scale_max` or a page edge above `page_dots_max` gives no extent.
const page_scale_max = 1e6;

/// 1000 inches at 600 dpi.
const page_dots_max = 600_000;

fn pageExtent(stream: []const u8, scale: f64, k: f64) ?[4]f64 {
    if (!(scale > 0 and scale <= page_scale_max)) return null;
    const marker = [_]u8{ 0x58, 0x02, 0x58, 0x02, 0x01, 0x00, 0x64, 0x00 };
    const at = std.mem.indexOf(u8, stream, &marker) orelse return null;
    if (at < 32) return null;
    const bottom = std.mem.readInt(i32, stream[at - 8 ..][0..4], .little);
    const right = std.mem.readInt(i32, stream[at - 4 ..][0..4], .little);
    if (bottom <= 0 or right <= 0 or bottom > page_dots_max or right > page_dots_max) return null;
    const f = 25.4 * scale * k / 600.0 / 2.0;
    const x = @as(f64, @floatFromInt(right)) * f;
    const y = @as(f64, @floatFromInt(bottom)) * f;
    return .{ -x, -y, x, y };
}

test "pageExtent: the page of control.blank at layer scale 50, in inches and in mm" {
    var buf: [48]u8 = @splat(0);
    for ([_]i32{ -108, -100, 6909, 4858, 0, 0, 6800, 4758 }, 0..) |v, i| std.mem.writeInt(i32, buf[4 + 4 * i ..][0..4], v, .little);
    @memcpy(buf[36..44], &[_]u8{ 0x58, 0x02, 0x58, 0x02, 0x01, 0x00, 0x64, 0x00 });
    const in = pageExtent(&buf, 50, Unit.in.k()).?;
    try std.testing.expectApproxEqAbs(@as(f64, -198.25), in[0], 1e-9);
    try std.testing.expectApproxEqAbs(@as(f64, 283.333333333), in[3], 1e-6);
    const mm = pageExtent(&buf, 50, Unit.mm.k()).?;
    try std.testing.expectApproxEqAbs(@as(f64, 5035.55), mm[2], 1e-6);
    try std.testing.expectApproxEqAbs(@as(f64, -7196.666666667), mm[1], 1e-6);
    try std.testing.expect(pageExtent(&buf, 0, Unit.in.k()) == null);
    try std.testing.expect(pageExtent(buf[0..36], 50, Unit.in.k()) == null);
    try std.testing.expect(pageExtent(&buf, 6.2e201, Unit.mm.k()) == null);
    try std.testing.expect(pageExtent(&buf, std.math.inf(f64), Unit.mm.k()) == null);
    std.mem.writeInt(i32, buf[32..36], page_dots_max + 1, .little);
    try std.testing.expect(pageExtent(&buf, 50, Unit.mm.k()) == null);
}

/// The counts of the `dxf` stdout line, read off the written text: `entities`, the records of the
/// model-space text `ents` except an INSERT and the VERTEX, SEQEND and ATTRIB records that follow a
/// POLYLINE or an INSERT; `inserts`, its INSERT records; `blocks`, the BLOCK records of the block
/// text `blks` (the *Model_Space and *Paper_Space blocks are written apart from it).
const RecordCounts = struct { entities: usize = 0, inserts: usize = 0, blocks: usize = 0 };

/// Whether block name `n` is a 3D form's, `<name> (3D)` or `<name> (3D)-<n>`.
fn threeDBlockName(n: []const u8) bool {
    if (std.mem.endsWith(u8, n, " (3D)")) return true;
    const dash = std.mem.lastIndexOfScalar(u8, n, '-') orelse return false;
    if (dash + 1 == n.len) return false;
    for (n[dash + 1 ..]) |ch| if (!std.ascii.isDigit(ch)) return false;
    return std.mem.endsWith(u8, n[0..dash], " (3D)");
}

/// `text` without the blocks named in `names` and the INSERTs of them. A BLOCK record of such a
/// name goes with everything up to its ENDBLK; an INSERT of one goes with its ATTRIBs and SEQEND.
/// The layer of each INSERT left out is appended to `layers` (slices of `text`), and its
/// `VWX_SOURCE` node and scope offsets to `sources`. The text is DXF group pairs, a code line
/// then a value line, as the export writes it.
fn dropBlocks(gpa: Allocator, text: []const u8, names: []const []const u8, layers: *ArrayList([]const u8), sources: *ArrayList([2]usize)) ![]u8 {
    if (names.len == 0) return gpa.dupe(u8, text);
    var out: ArrayList(u8) = .empty;
    errdefer out.deinit(gpa);
    var skip_to_endblk = false;
    var skip_attribs = false;
    var a: usize = 0;
    while (a < text.len) {
        var pos = a;
        while (pos < text.len) {
            const code_end = std.mem.indexOfScalarPos(u8, text, pos, '\n') orelse text.len;
            const val_end = if (code_end < text.len) std.mem.indexOfScalarPos(u8, text, code_end + 1, '\n') orelse text.len else text.len;
            if (pos > a and std.mem.eql(u8, std.mem.trim(u8, text[pos..code_end], " "), "0")) break;
            pos = @min(text.len, val_end + 1);
        }
        const rec = text[a..pos];
        a = pos;
        const kind = groupValue(rec, "0") orelse "";
        if (skip_to_endblk) {
            if (std.mem.eql(u8, kind, "ENDBLK")) skip_to_endblk = false;
            continue;
        }
        if (skip_attribs) {
            if (std.mem.eql(u8, kind, "ATTRIB")) continue;
            skip_attribs = false;
            if (std.mem.eql(u8, kind, "SEQEND")) continue;
        }
        const name = groupValue(rec, "2") orelse "";
        const listed = for (names) |n| {
            if (std.mem.eql(u8, n, name)) break true;
        } else false;
        if (listed and std.mem.eql(u8, kind, "BLOCK")) {
            skip_to_endblk = true;
            continue;
        }
        if (listed and std.mem.eql(u8, kind, "INSERT")) {
            if (groupValue(rec, "8")) |l| try layers.append(gpa, try gpa.dupe(u8, l));
            if (sourceXdata(rec)) |src| try sources.append(gpa, src);
            skip_attribs = std.mem.eql(u8, groupValue(rec, "66") orelse "", "1");
            continue;
        }
        try out.appendSlice(gpa, rec);
    }
    return out.toOwnedSlice(gpa);
}

/// The node and scope offsets of the `VWX_SOURCE` xdata of DXF record `rec` (`writeSourceXdata`:
/// 1071 node, 1070 type, 1071 census index, 1071 part, 1071 scope), or null without it.
fn sourceXdata(rec: []const u8) ?[2]usize {
    const at = std.mem.indexOf(u8, rec, "\nVWX_SOURCE\n") orelse return null;
    var it = std.mem.splitScalar(u8, rec[at + "\nVWX_SOURCE\n".len ..], '\n');
    var v: [4]usize = undefined;
    var n: usize = 0;
    while (n < 4) {
        const c = it.next() orelse return null;
        const val = it.next() orelse return null;
        if (!std.mem.eql(u8, std.mem.trim(u8, c, " "), "1071")) continue;
        v[n] = std.fmt.parseInt(usize, std.mem.trim(u8, val, " "), 10) catch return null;
        n += 1;
    }
    return .{ v[0], v[3] };
}

/// Take each INSERT that `dropBlocks` left out, by its node and scope offsets, out of the
/// count of its parts row, so the row counts the entities the DXF holds.
fn unpartDropped(parts: []export_report.Parts, dropped: []const [2]usize) void {
    for (dropped) |src| for (parts) |*p| {
        if (p.off == src[0] and p.scope == src[1]) {
            p.count -|= 1;
            break;
        }
    };
}

/// The value of the first group `code` in DXF record `rec`, or null.
fn groupValue(rec: []const u8, code: []const u8) ?[]const u8 {
    var it = std.mem.splitScalar(u8, rec, '\n');
    while (it.next()) |c| {
        const v = it.next() orelse return null;
        if (std.mem.eql(u8, std.mem.trim(u8, c, " "), code)) return v;
    }
    return null;
}

test "dropBlocks: a listed block goes with its body, each INSERT of it with its ATTRIBs and SEQEND, and the INSERT's parts row counts 0" {
    const gpa = std.testing.allocator;
    const text = "0\nBLOCK\n8\n0\n2\nA (3D)\n0\nENDBLK\n8\n0\n" ++
        "0\nBLOCK\n8\n0\n2\nB\n0\nLINE\n8\n0\n0\nENDBLK\n8\n0\n" ++
        "0\nINSERT\n8\nL (3D)\n66\n1\n2\nA (3D)\n1001\nVWX_SOURCE\n1071\n700\n1070\n15\n1071\n4\n1071\n0\n1071\n300\n0\nATTRIB\n8\nL\n0\nSEQEND\n8\nL\n" ++
        "0\nINSERT\n8\nL\n2\nB\n";
    var layers: ArrayList([]const u8) = .empty;
    defer {
        for (layers.items) |l| gpa.free(l);
        layers.deinit(gpa);
    }
    var sources: ArrayList([2]usize) = .empty;
    defer sources.deinit(gpa);
    const got = try dropBlocks(gpa, text, &.{"A (3D)"}, &layers, &sources);
    defer gpa.free(got);
    try std.testing.expectEqualStrings("0\nBLOCK\n8\n0\n2\nB\n0\nLINE\n8\n0\n0\nENDBLK\n8\n0\n0\nINSERT\n8\nL\n2\nB\n", got);
    try std.testing.expectEqual(@as(usize, 1), layers.items.len);
    try std.testing.expectEqualStrings("L (3D)", layers.items[0]);
    // The INSERT's parts row (node 700 in scope 300) counted it, and now counts 0.
    try std.testing.expectEqualSlices([2]usize, &.{.{ 700, 300 }}, sources.items);
    var parts = [_]export_report.Parts{
        .{ .off = 700, .td = 15, .scope = 300, .scope_kind = .plugin, .count = 1 },
        .{ .off = 700, .td = 15, .scope = 301, .scope_kind = .plugin, .count = 1 },
    };
    unpartDropped(&parts, sources.items);
    try std.testing.expectEqual(@as(usize, 0), parts[0].count);
    try std.testing.expectEqual(@as(usize, 1), parts[1].count);
    try std.testing.expect(threeDBlockName("A (3D)") and threeDBlockName("A (3D)-2"));
    try std.testing.expect(!threeDBlockName("A") and !threeDBlockName("A (3D)-") and !threeDBlockName("A (2D)-1"));
}

fn recordCounts(ents: []const u8, blks: []const u8) RecordCounts {
    var c = RecordCounts{};
    for ([_][]const u8{ ents, blks }, 0..) |text, which| {
        var it = std.mem.splitScalar(u8, text, '\n');
        while (it.next()) |code| {
            const value = it.next() orelse break;
            if (!std.mem.eql(u8, std.mem.trim(u8, code, " "), "0")) continue;
            const t = std.mem.trim(u8, value, " \r");
            if (which == 1) {
                if (std.mem.eql(u8, t, "BLOCK")) c.blocks += 1;
            } else if (std.mem.eql(u8, t, "INSERT")) {
                c.inserts += 1;
            } else if (!std.mem.eql(u8, t, "VERTEX") and !std.mem.eql(u8, t, "SEQEND") and !std.mem.eql(u8, t, "ATTRIB")) {
                c.entities += 1;
            }
        }
    }
    return c;
}

test "recordCounts: an INSERT with its ATTRIB and a POLYLINE with its VERTEX records count one entity and one INSERT" {
    const ents = "0\nLINE\n8\n0\n0\nINSERT\n2\nB\n0\nATTRIB\n1\nx\n0\nSEQEND\n0\nPOLYLINE\n70\n1\n0\nVERTEX\n10\n0\n0\nSEQEND\n";
    const blks = "0\nBLOCK\n2\nB\n0\nLINE\n8\n0\n0\nENDBLK\n";
    const c = recordCounts(ents, blks);
    try std.testing.expectEqual(@as(usize, 2), c.entities);
    try std.testing.expectEqual(@as(usize, 1), c.inserts);
    try std.testing.expectEqual(@as(usize, 1), c.blocks);
    try std.testing.expectEqual(RecordCounts{}, recordCounts("", ""));
}

/// Drop from `edges` each node whose address its own owner chain holds, and return the offset of
/// the first one, or null. A node with owner `o` and address `a` makes `a` a child frame of `o`, and
/// every walk of `childrenOf` descends that way, with a depth bound. In a sound body each address
/// has one owner chain and the frames form a tree. A damaged one can name an address that is
/// already on its chain: the walks then revisit the same frames, and with two or more such
/// children they visit 2^depth frames, which does not end in practice. Without these edges the
/// frames are a forest again, so every walk stays linear.
fn dropOwnerCycles(gpa: Allocator, stream: []const u8, ref_off: usize, ref_entries: usize, edges: *std.ArrayList(Edge)) !?usize {
    // 1 while a frame is on the walk's path, 2 when it is done.
    var state = std.AutoHashMapUnmanaged(u64, u8).empty;
    defer state.deinit(gpa);
    var drop = std.AutoHashMapUnmanaged(usize, void).empty;
    defer drop.deinit(gpa);
    const Top = struct { addr: u64, next: usize };
    var path = std.ArrayList(Top).empty;
    defer path.deinit(gpa);
    var first: ?usize = null;
    for (edges.items) |root| {
        if (state.contains(root.owner)) continue;
        try state.put(gpa, root.owner, 1);
        try path.append(gpa, .{ .addr = root.owner, .next = 0 });
        while (path.items.len > 0) {
            const top = &path.items[path.items.len - 1];
            const kids = childrenOf(edges.items, top.addr);
            if (top.next == kids.len) {
                try state.put(gpa, top.addr, 2);
                _ = path.pop();
                continue;
            }
            const ch = kids[top.next];
            top.next += 1;
            const a = addrOf(stream, ref_off, ref_entries, ch.off) orelse continue;
            switch (state.get(a) orelse 0) {
                0 => {
                    try state.put(gpa, a, 1);
                    try path.append(gpa, .{ .addr = a, .next = 0 });
                },
                1 => {
                    try drop.put(gpa, ch.off, {});
                    if (first == null or ch.off < first.?) first = ch.off;
                },
                else => {},
            }
        }
    }
    if (drop.count() == 0) return null;
    var n: usize = 0;
    for (edges.items) |e| {
        if (drop.contains(e.off)) continue;
        edges.items[n] = e;
        n += 1;
    }
    edges.shrinkRetainingCapacity(n);
    return first;
}

test "dropOwnerCycles: two children that name an address on their own owner chain are dropped, and the tree stays" {
    const a = std.testing.allocator;
    // A reference list of 3 entries, then four 80-byte nodes. Entry 1 is address 0x100 and entry
    // 2 is 0x200. A (0x100) is owned by 0x50, B (0x200) by A, and C and D both name 0x100, A's
    // address, while their owner is B: the frames 0x100 -> 0x200 -> 0x100 close a cycle twice.
    var s = [_]u8{0} ** (120 + 4 * 80);
    std.mem.writeInt(u32, s[0..4], 120, .little);
    s[25] = 33;
    std.mem.writeInt(u64, s[84 + 12 ..][0..8], 0x100, .little);
    std.mem.writeInt(u64, s[84 + 24 ..][0..8], 0x200, .little);
    const nodes = [_]struct { ref: u16, owner: u64 }{ .{ .ref = 1, .owner = 0x50 }, .{ .ref = 2, .owner = 0x100 }, .{ .ref = 1, .owner = 0x200 }, .{ .ref = 1, .owner = 0x200 } };
    var edges = std.ArrayList(Edge).empty;
    defer edges.deinit(a);
    for (nodes, 0..) |n, i| {
        const off = 120 + 80 * i;
        std.mem.writeInt(u32, s[off..][0..4], 80, .little);
        std.mem.writeInt(u16, s[off + 0x1a ..][0..2], n.ref, .little);
        std.mem.writeInt(u64, s[off + 0x26 ..][0..8], n.owner, .little);
        try edges.append(a, .{ .owner = n.owner, .off = off, .td = 11, .size = 80 });
    }
    std.mem.sort(Edge, edges.items, {}, edgeLess);
    try std.testing.expectEqual(@as(?usize, 280), try dropOwnerCycles(a, &s, 0, 3, &edges));
    try std.testing.expectEqual(@as(usize, 2), edges.items.len);
    for (edges.items) |e| try std.testing.expect(e.off == 120 or e.off == 200);
    try std.testing.expectEqual(@as(?usize, null), try dropOwnerCycles(a, &s, 0, 3, &edges));
}

test "dropOwnerCycles: two nodes that share an address with no cycle keep their edges" {
    const a = std.testing.allocator;
    // A (0x100) is owned by 0x50. B and B' both name 0x200 and are owned by A, so frame 0x200 is
    // reached twice, and C (no address) is owned by 0x200. That is a shared frame, not a cycle.
    var s = [_]u8{0} ** (120 + 4 * 80);
    std.mem.writeInt(u32, s[0..4], 120, .little);
    s[25] = 33;
    std.mem.writeInt(u64, s[84 + 12 ..][0..8], 0x100, .little);
    std.mem.writeInt(u64, s[84 + 24 ..][0..8], 0x200, .little);
    const nodes = [_]struct { ref: u16, owner: u64 }{ .{ .ref = 1, .owner = 0x50 }, .{ .ref = 2, .owner = 0x100 }, .{ .ref = 2, .owner = 0x100 }, .{ .ref = 0, .owner = 0x200 } };
    var edges = std.ArrayList(Edge).empty;
    defer edges.deinit(a);
    for (nodes, 0..) |n, i| {
        const off = 120 + 80 * i;
        std.mem.writeInt(u32, s[off..][0..4], 80, .little);
        std.mem.writeInt(u16, s[off + 0x1a ..][0..2], n.ref, .little);
        std.mem.writeInt(u64, s[off + 0x26 ..][0..8], n.owner, .little);
        try edges.append(a, .{ .owner = n.owner, .off = off, .td = 11, .size = 80 });
    }
    std.mem.sort(Edge, edges.items, {}, edgeLess);
    try std.testing.expectEqual(@as(?usize, null), try dropOwnerCycles(a, &s, 0, 3, &edges));
    try std.testing.expectEqual(@as(usize, 4), edges.items.len);
}

/// The colour of the class layer named `name` with `--classes-as-layers`: the pen of the class of
/// that name, in the document's colour table (`classPen`). Null when no class has that name or
/// the document has no colour table.
fn classLayerPen(stream: []const u8, class_defs: []const usize, classes: *const std.AutoHashMap(u16, []const u8), name: []const u8) ?Pen {
    const table = main.pen_table orelse return null;
    return classPen(stream, classLayerRecord(stream, class_defs, classes, name) orelse return null, table);
}

/// The class record whose class names layer `name`. A layer keeps 64 characters of its name
/// (`LayerRule.named`), so a class name is compared cut the same way, without case.
fn classLayerRecord(stream: []const u8, class_defs: []const usize, classes: *const std.AutoHashMap(u16, []const u8), name: []const u8) ?usize {
    for (class_defs) |co| {
        const cn = classes.get(std.mem.readInt(u16, stream[co + 0x1a ..][0..2], .little)) orelse continue;
        const ck = cn[0..utf8Prefix(cn, @as(DxfLayer, .{}).raw_buf.len, layer_name_chars)];
        if (std.ascii.eqlIgnoreCase(ck, name)) return co;
    }
    return null;
}

test "classLayerRecord: a class name over 64 characters finds its layer, whose name keeps 64" {
    var stream = [_]u8{0} ** 0x40;
    std.mem.writeInt(u16, stream[0x1a..0x1c], 7, .little);
    var classes = std.AutoHashMap(u16, []const u8).init(std.testing.allocator);
    defer classes.deinit();
    const long = "Class-" ++ "x" ** 70;
    try classes.put(7, long);
    var L = DxfLayer{};
    L.setName(long);
    try std.testing.expectEqual(@as(usize, 64), L.rawName().len);
    try std.testing.expectEqual(@as(?usize, 0), classLayerRecord(&stream, &.{0}, &classes, L.rawName()));
    try std.testing.expectEqual(@as(?usize, 0), classLayerRecord(&stream, &.{0}, &classes, "CLASS-" ++ "X" ** 58));
    try std.testing.expectEqual(@as(?usize, null), classLayerRecord(&stream, &.{0}, &classes, "Other"));
}

/// The `mesh_budget` detail of a td113 written at the last grid within its point budget:
/// the tolerance it missed, the budget, and the deviation and point count it reached.
pub fn budgetSagDetail(a: Allocator, tol: f64, limit: usize, budget: BSurfBudget, dev: f64, points: usize) ![]const u8 {
    return std.fmt.allocPrint(a, "td113 tolerance_not_reached: the mesh within {d} mm needs more than {d} grid points. {d} is the {s} budget; written with {d} points at a sampled deviation of {e:.3} mm", .{ tol, limit, limit, @tagName(budget), points, dev });
}

test "budgetSagDetail names the missed tolerance, the budget and the reached deviation" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const got = try budgetSagDetail(arena.allocator(), 0.1, 16384, .face, 0.25, 12545);
    try std.testing.expectEqualStrings("td113 tolerance_not_reached: the mesh within 0.1 mm needs more than 16384 grid points. 16384 is the face budget; written with 12545 points at a sampled deviation of 2.500e-1 mm", got);
}

/// The tolerance in mm of the B-surface, NURBS and XT face meshes: `acis_off_face_tol` with
/// `--vw-acis=0` (`acis` false), where Vectorworks writes such faces as 3DFACEs, else
/// `bsurf_mesh_tol`.
pub fn faceTol(acis: bool) f64 {
    return if (acis) bsurf_mesh_tol else acis_off_face_tol;
}

fn exportDxf(gpa: Allocator, io: Io, out: *Out, d: []const u8, outpath: []const u8, opts: PointOptions, incomplete: *?anyerror) anyerror!void {
    // The geometry is read from the decoded tree, not guessed from double runs, so
    // none of the run filters apply any more. The rest of the parameters stay because
    // `points` and `dxf` share one argument parser.
    //
    // The unit factor is applied at the few places a coordinate becomes a DXF value,
    // so the stream stays in its own unit throughout and the transform maths - which
    // needs unscaled matrix elements - is unaffected.
    const k = opts.unit.k();
    const quiet = opts.extent_out != null;
    var tm = Timings.begin(io);
    defer if (!quiet) tm.report(d.len);

    // Vectorworks counts the 3D bodies of Top/Plan layers in $EXTMIN/$EXTMAX, and the 3D of a
    // hybrid symbol of a hidden class. The match export and --omit-hidden-classes leave them
    // out, so they take the extent of the default export. On a failed default run they keep
    // their own extent.
    var archive_bbox: ?[4]f64 = null;
    var archive_z: ?[2]f64 = null;
    if ((!opts.keep_hidden or opts.omit_hidden_classes) and !quiet) {
        var bb: [4]f64 = undefined;
        var bz: [2]f64 = undefined;
        var ao = opts;
        ao.keep_hidden = true;
        ao.omit_hidden_classes = false;
        ao.extent_out = &bb;
        ao.extent_z_out = &bz;
        var ai: ?anyerror = null;
        var mext = tm.mark("extent", 0);
        if (exportDxf(gpa, io, out, d, outpath, ao, &ai)) |_| {
            archive_bbox = bb;
            archive_z = bz;
        } else |_| {}
        mext.stop();
    }

    var st = SnappyStats{};
    var dec: Decoded = .{};
    defer dec.deinit(gpa);
    var mdec = tm.mark("decode", 0);
    var lay = main.NodeLayout{};
    const stream = try main.decodeBodyLayout(gpa, d, &st, &dec, &lay);
    mdec.stop();
    // `decodeBody` returns the blocks that decoded before a Snappy fault, so the
    // export goes on from a partial stream and `cmdDxf` returns this. Below 0x58
    // bytes the file cannot hold its own length, so it is a stub and exits 1, as
    // `cmdDecode` and `decode --dump` do (`src/main.zig` exit status).
    if (st.reason.len != 0 or st.end != d.len) {
        if (!quiet) eprint(io, "vwx-export: dxf: the Snappy chain stopped at 0x{x:0>8} of 0x{x:0>8}: {s}\n", .{ st.end, d.len, st.reason });
        incomplete.* = if (d.len < 0x58) error.FileTooSmall else error.DecodeFailed;
    }

    var mscan = tm.mark("index", stream.len);
    var edges = std.ArrayList(Edge).empty;
    defer edges.deinit(gpa);
    var seen: [128]usize = [_]usize{0} ** 128;
    var written: [128]usize = [_]usize{0} ** 128;
    var size_bad: [128]usize = [_]usize{0} ** 128;
    var curve_bad: usize = 0;
    var ref_off: usize = 0;
    var ref_entries: usize = 0;
    var have_refs = false;
    var name_off: usize = 0;
    var name_size: usize = 0;
    // Definitions by their own address, so an instance's `+142` ref can be turned
    // into the record offset whose name and geometry the block needs.
    var def_offs = std.AutoHashMap(u64, usize).init(gpa);
    defer def_offs.deinit();
    var class_defs: ArrayList(usize) = .empty;
    defer class_defs.deinit(gpa);
    // The offset of the plane-frame table. See `isPlaneTable`.
    var plane_table: ?usize = null;
    var off: usize = 0;
    while (off + min_node_size <= stream.len) {
        const size = @as(usize, std.mem.readInt(u32, stream[off..][0..4], .little));
        if (size < min_node_size or off + size > stream.len) break;
        const td = stream[off + 25];
        if (td > 127) break;
        seen[td] += 1;
        if (td == 33 and !have_refs and size >= 84 + 12) {
            ref_off = off;
            ref_entries = (size - 84) / 12;
            have_refs = true;
        }
        // The name table. It is a single early node, so the first one wins.
        if (td == 55 and name_off == 0 and size >= 104) {
            name_off = off;
            name_size = size;
        }
        if (td == class_def_node and size >= 0x1c) try class_defs.append(gpa, off);
        if (plane_table == null and isPlaneTable(stream, off, size)) plane_table = off;
        if (off + 0x30 <= stream.len) {
            const owner = std.mem.readInt(u64, stream[off + 0x26 ..][0..8], .little);
            if (owner != 0)
                try edges.append(gpa, .{ .owner = owner, .off = off, .td = td, .size = size });
        }
        off += size;
    }
    if (incomplete.* == null) {
        if (chainBreak(stream, off)) |at| {
            if (!quiet) eprint(io, "vwx-export: dxf: the node chain breaks at 0x{x:0>8} of 0x{x:0>8}\n", .{ at, stream.len });
            incomplete.* = error.NodeChainBroken;
        }
    }
    for (edges.items) |*e| {
        if (e.td == 5 and e.size >= 144) e.frame_at = planeFrameAt(stream, plane_table, e.off) orelse 0;
        if (e.td == 3 and e.size == 188) e.frame_at = tiltedFrameAt(stream, plane_table, e.off) orelse 0;
    }
    std.mem.sort(Edge, edges.items, {}, edgeLess);
    if (!have_refs) {
        if (!quiet) eprint(io, "vwx-export: dxf: no reference list (td33), so no layer can be resolved\n", .{});
        return error.NoReferenceList;
    }
    // A second pass for the definitions, not a line in the loop above: the reference
    // list is a single node and may appear *after* the definitions it indexes, so
    // resolving an address during the first pass silently yields zero for the defs
    // that come first. Splitting the pass is cheaper than making the first pass
    // order-dependent, and the timing still covers it.
    off = 0;
    while (off + min_node_size <= stream.len) {
        const size = @as(usize, std.mem.readInt(u32, stream[off..][0..4], .little));
        if (size < min_node_size or off + size > stream.len) break;
        if (stream[off + 25] == 16) {
            if (addrOf(stream, ref_off, ref_entries, off)) |a| try def_offs.put(a, off);
        }
        off += size;
    }
    mscan.stop();

    // The container tree. Attributes are read from it and not from the owner addresses;
    // see `Tree` for why the two are different graphs. The layer scan below also needs it.
    var tree = try parseTree(gpa, stream);
    defer treeDeinit(&tree, gpa);
    if (incomplete.* == null and !tree.balanced()) {
        if (!quiet) eprint(io, "vwx-export: dxf: the node lists do not balance: {d} left open, {d} terminators with no list (1 expected)\n", .{ tree.open_lists, tree.root_closes });
        incomplete.* = error.NodeTreeUnbalanced;
    }
    if (try dropOwnerCycles(gpa, stream, ref_off, ref_entries, &edges)) |at| {
        if (!quiet) eprint(io, "vwx-export: dxf: node 0x{x} names an address that its own owner chain holds; the walks leave it out\n", .{at});
        if (incomplete.* == null) incomplete.* = error.OwnerCycle;
    }
    try treeClassify(gpa, &tree, stream, .{ .ref_off = ref_off, .ref_entries = ref_entries, .def_offs = &def_offs });
    // The design layers, in document order, each with the address its children carry.
    var mlay = tm.mark("layers", stream.len);
    var layers = std.ArrayList(DxfLayer).empty;
    defer layers.deinit(gpa);
    // The sheet layers that the match export writes to paper space.
    var sheets = std.ArrayList(DxfLayer).empty;
    defer sheets.deinit(gpa);
    var design_layers: usize = 0;
    // The scale all design layers share, or 0 when two differ. See `DefWalk.pattern_scale`.
    var pattern_scale: ?f64 = null;
    var sheet_layers: usize = 0;
    var active_sheet_scale: ?f64 = null;
    // The node offset of the sheet layer active at save, when there is one.
    var active_sheet_node: ?usize = null;
    var nested_layers: usize = 0;
    var name_dup: usize = 0;
    var unread_layer: ?usize = null;
    off = 0;
    while (off + min_node_size <= stream.len) {
        const size = @as(usize, std.mem.readInt(u32, stream[off..][0..4], .little));
        if (size < min_node_size or off + size > stream.len) break;
        if (stream[off + 25] == 31) {
            if (findLayerName(stream, off, size) == null and unread_layer == null) unread_layer = off;
            if (findLayerName(stream, off, size)) |ln| {
                // The same classification `decode` reports; see `LayerName.kind`.
                const sheet = ln.kind() == .sheet;
                const design = ln.kind() == .design;
                if (sheet) sheet_layers += 1;
                if (sheet and ln.active) {
                    active_sheet_scale = ln.scale;
                    active_sheet_node = off;
                }
                // Vectorworks writes paper space only for the sheet layer active at save, and only
                // when it exports the current layer: a document saved on a sheet writes that
                // sheet's title block alone. Its design-layers and top-plan exports, and every
                // export of a document saved on a design layer, hold the default VIEWPORT only.
                if (sheet and ln.active and opts.current_layer and !opts.keep_hidden) if (addrOf(stream, ref_off, ref_entries, off)) |a| {
                    var L = DxfLayer{ .addr = a, .node = off };
                    var raw: [layer_name_bytes]u8 = undefined;
                    nameLayer(&L, ln.utf8(&raw), layers.items, sheets.items);
                    try sheets.append(gpa, L);
                };
                // A design layer inside a plug-in, a symbol definition or another layer is
                // a drawing that belongs to that object, such as the swatch squares of a
                // graphic legend plug-in. Walked as layers, such groups would be INSERTs
                // stacked at the model origin.
                if (design and layerNested(&tree, off)) {
                    nested_layers += 1;
                    off += size;
                    continue;
                }
                // The default export walks design layers only. The match export also writes
                // the 2D of sheet layers to paper space, as the rosetta references do. A
                // sheet layer without a reference-list address has no children to walk.
                if (design) {
                    design_layers += 1;
                    const scale = ln.scale;
                    pattern_scale = if (pattern_scale == null or pattern_scale.? == scale) scale else 0;
                    // The complete export walks the tree from `node`, so it also takes a
                    // design layer without a reference-list address.
                    const a = addrOf(stream, ref_off, ref_entries, off) orelse 0;
                    {
                        // The elevation is in the *node*, so it has to be read from the
                        // scan offset and not from the ref-list address `a`. See
                        // `DxfLayer.z` and `layerZAt`. The buffer gets the name as UTF-8.
                        var L = DxfLayer{ .addr = a, .node = off };
                        L.z = ln.z;
                        L.view = ln.view;
                        L.hidden = !opts.all_design and layerHidden(stream, off);
                        var raw: [layer_name_bytes]u8 = undefined;
                        // Two layers with one name share a DXF layer, which is intended.
                        nameLayer(&L, ln.utf8(&raw), layers.items, sheets.items);
                        // Duplicates are kept for the walk - their geometry belongs
                        // on the same named layer - and de-duplicated only in the
                        // layer table, where a repeated name would be invalid.
                        for (layers.items) |E| {
                            if (std.mem.eql(u8, E.name(), L.name())) {
                                name_dup += 1;
                                break;
                            }
                        }
                        try layers.append(gpa, L);
                    }
                }
            }
        }
        off += size;
    }
    mlay.stop();
    // An export of the active layer, when that layer is a sheet, writes in model space only the
    // design layers that the sheet's viewports show (`sheetShownLayers`). The other design
    // layers are treated as hidden, so the match walk leaves them out.
    if (opts.current_layer and !opts.keep_hidden) if (active_sheet_node) |sn| {
        var shown = std.AutoHashMap(u32, void).init(gpa);
        defer shown.deinit();
        if (try sheetShownLayers(stream, &tree, sn, &shown)) for (layers.items) |*L| {
            if (L.node + 0x1c > stream.len) continue;
            const ref = @as(u32, std.mem.readInt(u16, stream[L.node + 0x1a ..][0..2], .little));
            if (!shown.contains(ref)) L.hidden = true;
        };
    };
    // A layer record whose name does not decode has unknown kind and unknown content.
    // Writing the rest would drop that layer's objects from a DXF that exits 0. A
    // VW20/VW21 record with a kind byte other than 1 lands here, and so does one with
    // a nonzero byte in `pascal_layer_zero_run`.
    if (unread_layer) |at| {
        if (!quiet) eprint(io, "vwx-export: dxf: layer record (td31) at stream 0x{x} has no name at any known offset, so its kind and its objects are unknown\n", .{at});
        return error.LayerRecordUnreadable;
    }

    // Handles are reserved before the entities that reference them, and in a fixed
    // order, so the output is byte-stable across runs.
    var gen = HandleGen{};
    for (layers.items) |*L| L.handle = gen.take();
    const blk_model = gen.take();
    const eblk_model = gen.take();

    var name_table: ?NameTable = null;
    defer if (name_table) |*nt| nt.deinit(gpa);
    if (name_off != 0) name_table = try parseNameTable(gpa, io, stream, name_off, name_size, !quiet, true);

    var classes = std.AutoHashMap(u16, []const u8).init(gpa);
    defer classes.deinit();
    if (name_table) |*nt| for (class_defs.items) |co| {
        const ref = std.mem.readInt(u16, stream[co + 0x1a ..][0..2], .little);
        if (nt.get(ref)) |nm| try classes.put(ref, nm);
    };
    var hide: ArrayList(u16) = .empty;
    defer hide.deinit(gpa);
    try hide.appendSlice(gpa, opts.hide_refs[0..opts.hide_ref_n]);
    for (opts.hide_names[0..opts.hide_name_n]) |name| {
        var found = false;
        var ci = classes.iterator();
        while (ci.next()) |e| if (std.mem.eql(u8, e.value_ptr.*, name)) {
            try hide.append(gpa, e.key_ptr.*);
            found = true;
            break;
        };
        if (!found) {
            if (!quiet) eprint(io, "vwx-export: dxf: no class is named {s}\n", .{name});
            return error.UnknownClass;
        }
    }
    // The export leaves out the hidden objects as it walks. See `Complete.emit`.
    var gone: std.AutoHashMapUnmanaged(usize, void) = .empty;
    defer gone.deinit(gpa);
    var inline_groups: std.AutoHashMapUnmanaged(usize, void) = .empty;
    defer inline_groups.deinit(gpa);
    _ = try hideClasses(gpa, &tree, stream, hide.items, &gone, &inline_groups);
    if (gone.count() != 0) {
        var kept: usize = 0;
        for (edges.items) |e| if (!gone.contains(e.off)) {
            edges.items[kept] = e;
            kept += 1;
        };
        edges.shrinkRetainingCapacity(kept);
    }
    // The classes whose record holds 1 at +84. Two classes measured differ at that byte
    // alone, besides the ref and the GUID. The reference draws each of the 29 on-layer boxes
    // of the class holding 1 as a SOLID, and every box whose class holds 0 there as a
    // POLYLINE. Wall classes can also hold 1 there and own no boxes. The rule reads the byte
    // for boxes only, because boxes are all that reference covers.
    var filled_classes = std.AutoHashMap(u16, void).init(gpa);
    defer filled_classes.deinit();
    for (class_defs.items) |co| {
        if (co + 85 > stream.len or stream[co + 84] != 1) continue;
        try filled_classes.put(std.mem.readInt(u16, stream[co + 0x1a ..][0..2], .little), {});
    }
    main.pen_table = findColourTable(stream);
    defer main.pen_table = null;
    main.fill_table = findColourTable(stream);
    defer main.fill_table = null;
    main.text_font_table = findFontTable(stream);
    main.text_styles_used = 0;
    defer main.text_font_table = null;
    var class_record = std.AutoHashMap(u16, usize).init(gpa);
    defer class_record.deinit();
    for (class_defs.items) |co| try class_record.put(std.mem.readInt(u16, stream[co + 0x1a ..][0..2], .little), co);
    // The dash styles (type 96 resources) by ref, named by the name table. `$LTSCALE` is the
    // layer scale in the drawing unit, as Vectorworks writes it; 1 in mm when layers differ.
    const ps = pattern_scale orelse 0;
    var line_types = main.LineTypes{ .by_ref = std.AutoHashMap(u16, main.LineType).init(gpa), .classes = &class_record, .class_layers = opts.class_layers, .ltscale = (if (ps > 0) ps else 1.0) * k };
    defer line_types.by_ref.deinit();
    if (name_table) |*nt| for (tree.td, 0..) |t, i| {
        if (t != 96) continue;
        const o = tree.off[i];
        const size = @as(usize, std.mem.readInt(u32, stream[o..][0..4], .little));
        const ref = std.mem.readInt(u16, stream[o + 26 ..][0..2], .little);
        const name = nt.get(ref) orelse continue;
        if (main.decodeDashStyle(stream, o, size, name)) |lt| try line_types.by_ref.put(ref, lt);
    };
    main.line_types = &line_types;
    defer main.line_types = null;
    var lr = LayerRule{ .classes = &classes, .design = layers.items, .by_class = opts.class_layers };
    defer lr.derived.deinit(gpa);

    var pw = PlanWriter{
        .gpa = gpa,
        .fills = opts.fills,
        .stream = stream,
        .k = k,
        .opts = &opts,
        .edges = edges.items,
        .ref_off = ref_off,
        .ref_entries = ref_entries,
        .plane_table = plane_table,
        .pattern_scale = pattern_scale,
        .name_table = if (name_table) |*nt| nt else null,
        .tree = &tree,
        .def_offs = &def_offs,
        .class_record = &class_record,
        .filled_classes = &filled_classes,
        .inline_groups = &inline_groups,
        .written = &written,
        .size_bad = &size_bad,
        .curve_bad = &curve_bad,
        .gen = &gen,
        .lr = &lr,
        .formats = try parseRecordFormats(gpa, stream, if (name_table) |*nt| nt else null),
        .block_index = .init(gpa),
        .container_index = .init(gpa),
        .points = &.{},
        .mask_points = &.{},
        .probe = undefined,
    };
    pw.probe = .{ .gpa = gpa, .stream = stream, .tree = &tree, .ref_off = ref_off, .ref_entries = ref_entries, .def_offs = &def_offs, .points = &.{}, .k = k  };
    defer pw.deinit();
    pw.points = try gpa.alloc(Pt, max_verts);
    pw.mask_points = try gpa.alloc(Pt, max_verts + 1);
    pw.formats.attributes = opts.records;
    pw.formats.match = opts.matchStyle();
    pw.formats.doc_name = opts.doc_name;
    pw.probe.points = pw.points;
    // Every emitted entity goes into `ent` and the block bodies into `blks`, both buffered
    // because $HANDSEED is written from the generator's final counter and so must come
    // after all of them.
    var ent: std.Io.Writer.Allocating = .init(gpa);
    defer ent.deinit();
    const w = &ent.writer;

    var blks: std.Io.Writer.Allocating = .init(gpa);
    defer blks.deinit();
    var ext = ExtRec{ .gpa = gpa };
    defer ext.prims.deinit(gpa);
    // `pw` writes the plan of the Top/Plan layers with its own blocks. The definition walks
    // of `cx` keep their placements and block lookups apart from those blocks.
    var cx_index = std.AutoHashMap(u64, usize).init(gpa);
    defer cx_index.deinit();
    var cx_containers = std.AutoHashMap(usize, usize).init(gpa);
    defer cx_containers.deinit();
    var cx_placements: std.ArrayList(Placement) = .empty;
    defer cx_placements.deinit(gpa);
    var dctx = DefWalk{
        .fills = opts.fills,
        .acis = opts.acis,
        .match = opts.matchStyle(),
        .stream = stream,
        .class_record = &class_record,
        .lw_unknown = &pw.lw_unknown,
        .edges = edges.items,
        .ref_off = ref_off,
        .ref_entries = ref_entries,
        .points = pw.points,
        .gen = &gen,
        .size_bad = &size_bad,
        .curve_bad = &curve_bad,
        .nn = &pw.nn,
        .bbox = &pw.bbox,
        .placements = &cx_placements,
        .by_addr = &cx_index,
        .container_by_off = &cx_containers,
        .blocks = &.{},
        .written = &written,
        .k = k,
        .ascent = opts.text_ascent,
        .feet_inches = opts.feet_inches,
        .gpa = gpa,
        .tree = &tree,
        .formats = &pw.formats,
        .att_stats = &pw.att_stats,
        .att_missing_format = &pw.att_missing_format,
        .att_instances = &pw.att_instances,
        .declined_zero = &pw.declined_zero,
        .declined_solid = &pw.declined_solid,
        .declined_body = &pw.declined_body,
        .def_offs = &def_offs,
        .plan = &pw.plan_stats,
        .sab = &pw.sab,
        .solids = &pw.solids,
        .declined_prism = &pw.declined_prism,
        .declined_csg = &pw.declined_csg,
        .block_solids = &pw.block_solids,
        .plugin_dupes = &pw.plugin_dupes,
        .plugin_same_text = &pw.plugin_same_text,
        .pattern_scale = pattern_scale orelse 0,
        .pattern_lines = &pw.pattern_lines,
        .pattern_declined = &pw.pattern_declined,
        .mask_points = pw.mask_points,
        .masked = &pw.masked,
        .hatched = &pw.hatched,
        .hatch_declined = &pw.hatch_declined,
        .unstroked = &pw.unstroked_n,
        .cubic_splined = &pw.cubic_splined,
        .unstroked_lines = &pw.unstroked_lines,
    };
    const freeze_hidden = !opts.keep_hidden and opts.class_layers and !opts.omit_hidden_classes;
    var cx = Complete{
        .vw2008 = lay.header == main.vw2008_header,
        .gpa = gpa,
        .stream = stream,
        .tree = &tree,
        .k = k,
        .ref_off = ref_off,
        .ref_entries = ref_entries,
        .def_offs = &def_offs,
        .plane_table = plane_table,
        .name_table = if (name_table) |*nt| nt else null,
        .classes = &classes,
        .filled_classes = &filled_classes,
        .lr = &lr,
        .dctx = &dctx,
        .arena = .init(gpa),
        .omit_hidden = opts.omit_hidden_classes or (!opts.keep_hidden and !freeze_hidden),
        .omit_hidden_layers = !opts.keep_hidden,
        .freeze_hidden = freeze_hidden,
        .face_tol = faceTol(opts.acis),
        .colours = findColourTable(stream),
        .spline_solids = opts.spline_solids,
        .sheet_active = active_sheet_scale != null,
        .images = .open(io, outpath, quiet),
    };
    defer cx.deinit();
    dctx.cx = &cx;
    // Vectorworks writes the plan graphics of a visible Top/Plan layer. `PlanWriter` writes
    // them, and `cx` writes the 3D bodies of the layer. Objects of a hidden class go to `cx`.
    cx.plan_layers = true;
    try cx.classify();
    dctx.draws = cx.draws;
    if (cx.omit_hidden) pw.probe.hidden_classes = &cx;
    var plan_roots: std.AutoHashMapUnmanaged(usize, void) = .empty;
    defer plan_roots.deinit(gpa);
    for (layers.items) |*L| if (topPlanLayer(L, !opts.keep_hidden, cx.sheet_active)) try plan_roots.put(gpa, L.node, {});
    for (edges.items) |e| if (e.td == parametric_node) if (tree.by_off.get(e.off)) |i| {
        const li = Complete.modelLayer(&tree, i) orelse continue;
        if (plan_roots.contains(tree.off[li]) and cx.plan3dOnly(i) and try pw.probe.draws(e.off, 0)) try cx.drawn_2d.put(gpa, i, {});
    };
    var plan_edges: std.ArrayList(Edge) = .empty;
    defer plan_edges.deinit(gpa);
    // When the export keeps hidden classes, a hidden-class node inside a symbol or plug-in
    // stays, and `tagBody` writes it on '0 (hidden)'. The reference '(2D)' block of
    // hybrid_hidden_2d holds the WIPEOUT and POLYLINE of hidden class Rosetta-Hidden-H.
    // Vectorworks shows the active class even when the class is hidden. On a sheet layer,
    // its objects stay in every profile. In ix.planar.b592862becd2 the hidden class
    // Rosetta-F-Hidden is the active class, and the reference writes its paper-space
    // POLYLINE on a layer that is on. In container.layer.sheet_hidden_class the active
    // class is Rosetta-Visible-V, and the reference layer of Rosetta-F-Hidden is frozen.
    const active = activeClass(stream, &tree);
    var sheet_nodes: std.AutoHashMapUnmanaged(usize, void) = .empty;
    defer sheet_nodes.deinit(gpa);
    for (sheets.items) |*L| try sheet_nodes.put(gpa, L.node, {});
    for (edges.items) |e| {
        const node = tree.by_off.get(e.off);
        const in_layer = if (node) |i| if (scopeNode(&tree, i)) |s| tree.td[s] == 31 else true else true;
        const on_sheet = if (node) |i| if (Complete.modelLayer(&tree, i)) |li| sheet_nodes.contains(tree.off[li]) else false else false;
        const shown = on_sheet and active != null and e.off + 0x22 <= stream.len and
            std.mem.readInt(u16, stream[e.off + 0x20 ..][0..2], .little) == active.?;
        const off_class = switch (e.td) {
            0, 16, 31 => false,
            // The default writes the plan of a hidden class through `PlanWriter`, on its off
            // layer. `--match-vectorworks` leaves such a node to `Complete`.
            else => !shown and (cx.omit_hidden or (cx.omit_hidden_layers and in_layer)) and (cx.classHidden(e.off) orelse false),
        };
        const three_d = if (node) |i| cx.plan3dOnly(i) else false;
        const group = if (node) |i| cx.groupBlock(i) or cx.dimensionBlock(i) else false;
        if (!off_class and !three_d and !group) try plan_edges.append(gpa, e);
    }
    pw.edges = plan_edges.items;
    pw.plan_only = true;
    pw.cx = &cx;
    var mplan = tm.mark("plan", stream.len);
    for (layers.items) |*L| if (topPlanLayer(L, !opts.keep_hidden, cx.sheet_active)) try pw.discoverLayer(L);
    pw.paper = true;
    for (sheets.items) |*L| try pw.discoverLayer(L);
    pw.paper = false;
    try pw.nestBlocks();
    try assignPlanModes(gpa, pw.blocks.items, &def_offs, &tree, stream, k, &pw.plan_stats);
    try assignFullParents(gpa, pw.blocks.items, &def_offs, &tree, stream, ref_off, ref_entries, k);
    // The Vectorworks DXF names the plan block of a hybrid symbol or plug-in '<name> (2D)', and
    // `cx` writes the 3D under '<name> (3D)'. A symbol or plug-in without 3D keeps its name, as
    // frames-section in frames_base does. The two suffixes ask different questions. This test,
    // `has3d`, asks whether the object holds 3D: here the object already has a plan, and
    // `has3d` also counts 3D of a hidden class, as the ' (2D)' references of
    // container.symbol.hybrid_hidden_2d and ix.mech.hybrid-2d-3d-class-override show.
    // `Complete.hybridName` asks whether the object draws both 2D and 3D, because a 3D-only
    // object keeps its plain name. Over the corpus, the 130 objects where the two answers
    // differ and a reference names the block all agree with the reference.
    for (pw.blocks.items) |*b| {
        groupPlanName(&tree, b);
        if (!planBlockKeepsName(b, &def_offs, &tree, cx.has3d)) planBlockName(pw.blocks.items, b);
    }
    for (layers.items) |*L| if (topPlanLayer(L, !opts.keep_hidden, cx.sheet_active)) try pw.emitLayer(w, L);
    const plan_bbox = pw.bbox;
    const plan_ins_bbox = pw.ins_bbox;
    const paper_from = pw.placements.items.len;
    // Paper-space entities stay out of the model extents in the header.
    pw.paper = true;
    for (sheets.items) |*L| try pw.emitLayer(w, L);
    const paper_to = pw.placements.items.len;
    pw.paper = false;
    pw.bbox = plan_bbox;
    pw.ins_bbox = plan_ins_bbox;
    mplan.stop();
    var pblks: std.Io.Writer.Allocating = .init(gpa);
    defer pblks.deinit();
    var pext = ExtRec{ .gpa = gpa };
    defer pext.prims.deinit(gpa);
    // `Complete.planWrote` reads the parts that `PlanWriter` tagged, in model space and in
    // its blocks.
    try pw.writeBlockBodies(&pblks.writer, &pext);
    cx.plan_blocks = pw.blocks.items;
    cx.sheets = sheets.items;
    cx.plan_attrib_nodes = &pw.attrib_nodes;
    cx.plan_attrib_keys = &pw.attrib_keys;
    var mwalk = tm.mark("complete", stream.len);
    try cx.run(layers.items, w, &blks.writer, &ext);
    mwalk.stop();
    var rep: std.Io.Writer.Allocating = .init(gpa);
    defer rep.deinit();
    if (try insertCycle(gpa, cx.blocks.items.len, cx.placements.items)) |bi| {
        if (quiet) return error.InsertCycle;
        try cx.diag(.insert_cycle, cx.roots.items[bi], null, cx.blocks.items[bi].name());
        try cx.finish();
        try cx.writeReport(&rep.writer, d);
        try writeReportOut(gpa, io, rep.written());
        try out.print("dxf      block {s} places itself through its INSERTs. No DXF written\n", .{cx.blocks.items[bi].name()});
        return error.InsertCycle;
    }
    if (try insertCycle(gpa, pw.blocks.items.len, pw.placements.items)) |bi| {
        if (quiet) return error.InsertCycle;
        try out.print("dxf      block {s} places itself through its INSERTs. No DXF written\n", .{pw.blocks.items[bi].name()});
        return error.InsertCycle;
    }
    try cx.finish();
    pw.bbox = cx.bbox;
    if (plan_bbox[0] <= plan_bbox[2]) {
        bboxGrow(&pw.bbox, plan_bbox[0], plan_bbox[1]);
        bboxGrow(&pw.bbox, plan_bbox[2], plan_bbox[3]);
    }
    var ins_bbox = cx.ins_bbox;
    if (pw.ins_bbox[0] <= pw.ins_bbox[2]) {
        bboxGrow(&ins_bbox, pw.ins_bbox[0], pw.ins_bbox[1]);
        bboxGrow(&ins_bbox, pw.ins_bbox[2], pw.ins_bbox[3]);
    }
    var zr = cx.zr;
    try headerExtents(gpa, cx.blocks.items, ext.prims.items, cx.placements.items, cx.place_off.items, &pw.bbox, ins_bbox, &zr);
    // The header extent of Vectorworks leaves out the model-space INSERT of the plan block of
    // a hybrid symbol or plug-in, and counts its 3D. ix.mech.hybrid-2d-3d-class-override,
    // container.symbol.def_instance, landscape.plant.single and plugin.combined.14 hold such
    // an INSERT, and their reference extents span the 3D alone.
    const plan_off = try gpa.alloc(bool, pw.placements.items.len);
    defer gpa.free(plan_off);
    // A door or window in a wall keeps its plan in the extent. The reference extents of
    // building.wall.with_door_window and building.wall.with_door_window_plugins reach the
    // door swing.
    //
    // A hybrid whose 3D block holds nothing keeps its plan in the extent: Vectorworks writes no
    // 3D block for plugin.combined.11's HVAC Elbow Duct, whose extrusion the export omits too,
    // and its reference extent reaches the plan.
    for (pw.placements.items, plan_off) |p, *o| o.* = p.off or p.parent == null and !p.in_wall and planBlockHybrid(&pw.blocks.items[p.child], &def_offs, &tree, cx.has3d) and !cx.empty3d(&pw.blocks.items[p.child], &def_offs);
    @memset(plan_off[paper_from..paper_to], true);
    try headerExtents(gpa, pw.blocks.items, pext.prims.items, pw.placements.items, plan_off, &pw.bbox, ins_bbox, &zr);
    if (opts.extent_out) |eo| {
        eo.* = pw.bbox;
        if (opts.extent_z_out) |ez| ez.* = zr;
        return;
    }
    if (archive_bbox) |bb| {
        pw.bbox = bb;
        if (cx.defpoints != 0) {
            bboxGrow(&pw.bbox, cx.defpoint_bbox[0], cx.defpoint_bbox[1]);
            bboxGrow(&pw.bbox, cx.defpoint_bbox[2], cx.defpoint_bbox[3]);
        }
        bboxGrowBox(&pw.bbox, cx.frozen_bbox);
    }
    // Vectorworks exports the active sheet layer, so the extent is its page, with z 0,
    // whatever the design layers hold, as in 10 rosetta references.
    const sheet_page: ?[4]f64 = if (!opts.current_layer) null else if (active_sheet_scale) |sc| pageExtent(stream, sc, opts.unit.k()) else null;
    if (sheet_page) |b| pw.bbox = b;
    // The match export writes the z range of the extent. The other exports write z 0.
    const header_z: ?[2]f64 = if (opts.keep_hidden or sheet_page != null) null else archive_z orelse zr;
    // A hybrid's 3D block that holds nothing is left out with each INSERT of it: Vectorworks
    // writes neither for the 4 empty 3D forms of plugin.combined.10 and the one of .11. A layer
    // link's (3D) block stays, as Vectorworks keeps an empty one (container.layer_link.design),
    // and so does every other empty block it writes (a Group block).
    var drop_names: ArrayList([]const u8) = .empty;
    defer drop_names.deinit(gpa);
    // `entities` is the count `Complete.run` stores for each walked block, INSERTs included (a 3D
    // block holding only nested INSERTs is kept); a group's body is written whole and is not walked
    // there, so groups are skipped here.
    for (cx.blocks.items, 0..) |*b, bi| {
        if (b.entities != 0 or b.attdefs != 0 or cx.link_blocks.contains(bi) or cx.group_bodies.contains(bi)) continue;
        if (threeDBlockName(b.name())) try drop_names.append(gpa, b.name());
    }
    var dropped_layers: ArrayList([]const u8) = .empty;
    defer {
        for (dropped_layers.items) |l| gpa.free(l);
        dropped_layers.deinit(gpa);
    }
    var dropped_sources: ArrayList([2]usize) = .empty;
    defer dropped_sources.deinit(gpa);
    var ent_text: ?[]u8 = if (drop_names.items.len == 0) null else blk: {
        const s = try dropBlocks(gpa, ent.written(), drop_names.items, &dropped_layers, &dropped_sources);
        ent.deinit();
        ent = .init(gpa);
        break :blk s;
    };
    defer if (ent_text) |s| gpa.free(s);
    var blks_text: ?[]u8 = if (drop_names.items.len == 0) null else blk: {
        const s = try dropBlocks(gpa, blks.written(), drop_names.items, &dropped_layers, &dropped_sources);
        blks.deinit();
        blks = .init(gpa);
        break :blk s;
    };
    defer if (blks_text) |s| gpa.free(s);
    var pblks_text: ?[]u8 = if (drop_names.items.len == 0) null else blk: {
        const s = try dropBlocks(gpa, pblks.written(), drop_names.items, &dropped_layers, &dropped_sources);
        pblks.deinit();
        pblks = .init(gpa);
        break :blk s;
    };
    defer if (pblks_text) |s| gpa.free(s);
    for (dropped_layers.items) |l| for (lr.derived.items) |*D| {
        if (std.mem.eql(u8, D.name(), l) and D.written > 0) {
            D.written -= 1;
            break;
        }
    };
    unpartDropped(cx.parts.items, dropped_sources.items);
    cx.c.blocks -|= drop_names.items.len;
    cx.c.inserts -|= dropped_layers.items.len;
    cx.c.entities -|= dropped_layers.items.len;
    var kept_blocks: ArrayList(BlockDef) = .empty;
    defer kept_blocks.deinit(gpa);
    for (cx.blocks.items) |b| {
        const left_out = for (drop_names.items) |n| {
            if (std.mem.eql(u8, n, b.name())) break true;
        } else false;
        if (!left_out) try kept_blocks.append(gpa, b);
    }
    const all_blocks = try std.mem.concat(gpa, BlockDef, &.{ kept_blocks.items, pw.blocks.items });
    defer gpa.free(all_blocks);
    var out_layers = try ArrayList(DxfLayer).initCapacity(gpa, layers.items.len + sheets.items.len + lr.derived.items.len + 1);
    defer out_layers.deinit(gpa);
    out_layers.appendSliceAssumeCapacity(layers.items);
    out_layers.shrinkRetainingCapacity(listedLayers(out_layers.items));
    for (sheets.items) |*L| if (L.written != 0) {
        L.handle = gen.take();
        out_layers.appendAssumeCapacity(L.*);
    };
    // The objects of a hidden design layer are on its off layer, so the design layer
    // is on. Only the export's off layers are off.
    for (out_layers.items) |*L| L.hidden = false;
    for (lr.derived.items) |*D| if (D.written != 0) {
        D.handle = gen.take();
        D.hidden = D.off;
        if (opts.class_layers and !D.off) D.colour = classLayerPen(stream, class_defs.items, &classes, D.rawName());
        if (opts.class_layers and !D.off) if (classLayerRecord(stream, class_defs.items, &classes, D.rawName())) |co| {
            D.ltype = main.classLineType(stream, co);
        };
        out_layers.appendAssumeCapacity(D.*);
    };
    if (cx.defpoints != 0) {
        var D = DxfLayer{ .handle = gen.take() };
        D.setName("Defpoints");
        out_layers.appendAssumeCapacity(D);
    }
    var have = sheet_page != null or (cx.c.entities > 0 or pw.nn > 0 or pw.total > 0) and pw.bbox[0] <= pw.bbox[2];
    if (!have) if (pageExtent(stream, pattern_scale orelse 0, opts.unit.k())) |b| {
        pw.bbox = b;
        have = true;
    };
    // The header and tables name the group blocks by placeholder, as the block and entity
    // text does, so `writeGroupNames` replaces them all the same way.
    var head: std.Io.Writer.Allocating = .init(gpa);
    defer head.deinit();
    // An LTYPE record for each dash style an entity or a class layer names.
    {
        var it = line_types.by_ref.valueIterator();
        while (it.next()) |lt| if (lt.used) {
            lt.handle = gen.take();
        };
    }
    try writeHeader(&head.writer, pw.bbox, header_z, have, gen.next, opts.unit);
    const images: ?*const Images = if (cx.images.uses.items.len > 0) &cx.images else null;
    try writeClasses(&head.writer, pw.masked > 0, images != null);
    try writeTables(&head.writer, out_layers.items, all_blocks, cx.ucs.items, pw.bbox, have, true, main.text_styles_used);
    var names = try assignGroupNames(gpa, &tree, stream, all_blocks);
    defer names.deinit();
    const c_blks = recordCounts(ent_text orelse ent.written(), blks_text orelse blks.written());
    const c_pblks = recordCounts("", pblks_text orelse pblks.written());
    const counts = RecordCounts{
        .entities = c_blks.entities,
        .inserts = c_blks.inserts,
        .blocks = c_blks.blocks + c_pblks.blocks,
    };
    var o: DxfOut = undefined;
    try o.init(gpa, io, outpath);
    defer o.deinit(gpa);
    const f = o.writer();
    try writeGroupNames(f, head.written(), all_blocks, &names);
    head.deinit();
    head = .init(gpa);
    try writeBlocksStart(f, blk_model, eblk_model);
    try writeGroupNames(f, blks_text orelse blks.written(), all_blocks, &names);
    if (blks_text) |s| {
        gpa.free(s);
        blks_text = null;
    } else {
        blks.deinit();
        blks = .init(gpa);
    }
    try writeGroupNames(f, pblks_text orelse pblks.written(), all_blocks, &names);
    if (pblks_text) |s| {
        gpa.free(s);
        pblks_text = null;
    } else {
        pblks.deinit();
        pblks = .init(gpa);
    }
    try f.writeAll("0\nENDSEC\n0\nSECTION\n2\nENTITIES\n");
    try writeGroupNames(f, ent_text orelse ent.written(), all_blocks, &names);
    if (ent_text) |s| {
        gpa.free(s);
        ent_text = null;
    } else {
        ent.deinit();
        ent = .init(gpa);
    }
    try writePaperViewport(f);
    try f.writeAll("0\nENDSEC\n");
    const paper_layout = if (sheets.items.len != 0 and !std.ascii.eqlIgnoreCase(sheets.items[0].name(), "Model")) sheets.items[0].name() else "Layout1";
    try writeObjects(f, pw.masked > 0, images, pw.bbox, have, paper_layout);
    if (pw.solids.items.len > 0) try writeAcdsData(f, pw.solids.items, pw.sab.items);
    try f.writeAll("0\nEOF\n");
    const len = try o.finish(gpa);
    try cx.writeReport(&rep.writer, d);
    try writeReportOut(gpa, io, rep.written());
    // A Vectorworks 2008 document with records that are not read is `partial`.
    try out.print("dxf      {s}  {d} bytes  AC1032  {s}  layers {d}  entities {d}  blocks {d}  inserts {d}  solids {d}\n", .{
        outpath, len, if (cx.c.vw2008_unread != 0) "partial" else "complete", out_layers.items.len, counts.entities, counts.blocks, counts.inserts, pw.solids.items.len,
    });
    if (cx.c.vw2008_unread != 0) {
        try out.print("  unread   {d} records not read in the Vectorworks 2008 layout (the vw2008_unread report rows name their types)\n", .{cx.c.vw2008_unread});
    } else if (cx.c.entities == 0 and cx.c.inserts == 0 and cx.c.blocks == 0 and pw.total == 0 and pw.nn == 0) {
        const g = graphicOwners(tree.td, tree.parent);
        const all = g.under_layer + g.under_symdef + g.under_neither;
        if (all == 0) {
            try out.print("  empty    the document holds no drawn object\n", .{});
        } else {
            try out.print("  empty    drawn objects in the document, none written: {d} on layers, {d} inside symbol definitions, {d} elsewhere\n", .{
                g.under_layer, g.under_symdef, g.under_neither,
            });
        }
    }
    if (have) {
        try out.print("  extents x {d:.3}..{d:.3}  y {d:.3}..{d:.3}  ({s}, $INSUNITS {d})\n", .{
            pw.bbox[0], pw.bbox[2], pw.bbox[1], pw.bbox[3], opts.unit.label(), opts.unit.insunits(),
        });
    }
    if (opts.spline_solids) {
        const n = cx.spline_count;
        try out.print("  spline solids  td113 written {d} declined {d}  td84 written {d} declined {d}  faceted td84 written {d} declined {d}  td24 written {d} declined {d}  td85 written {d} declined {d}\n", .{ n.td113[0], n.td113[1], n.td84[0], n.td84[1], n.faceted[0], n.faceted[1], n.td24[0], n.td24[1], n.td85[0], n.td85[1] });
    }
}

/// Emit a symbol definition's contents, returning how many entities were written.
///
/// The count is returned rather than taken from the writer's delta: the caller wants
/// entities and a writer delta is bytes.
///
/// Nested instances become nested `INSERT`s, because their definition is a block of
/// its own; writing the contents instead would expand them twice and place the inner
/// copy at the outer block's origin.
/// The marker of `markChild`. Group 999 is a DXF comment.
const child_mark = "999\nVWX_CHILD ";

fn markChild(w: anytype, ctx: *const DefWalk, off: usize) !void {
    if (ctx.tag_children) try w.print(child_mark ++ "{d}\n", .{off});
}

pub fn emitDefinition(w: anytype, ctx: *const DefWalk, addr: u64, depth: u8, parametric: bool, container: bool, owner: u32) !usize {
    if (container and parametric) return emitPluginDefinition(w, ctx, @intCast(addr), depth, owner);
    if (container) return emitContainerDefinition(w, ctx, @intCast(addr), depth, owner);
    var n: usize = 0;
    if (depth > 16) return 0;
    // An explicit stack rather than recursion, so a malformed stream cannot recurse
    // without bound the way the layer walk guards against.
    var stack = std.ArrayList(struct { addr: u64, depth: u8, groups: bool }).empty;
    defer stack.deinit(ctx.gpa);
    // `groups` is false here, and that is the drawn-text rule doing its job: this
    // walk emits a symbol *definition*, whose text is a definition too, drawn
    // wherever an instance puts it rather than where the definition stores it.
    try stack.append(ctx.gpa, .{ .addr = addr, .depth = depth, .groups = false });
    // A definition that draws only 3D shows its top projection in Top/Plan, so its direct
    // solids and qPolys are written as plan geometry, or as 3D polylines under the full
    // instance transform. Every other definition draws its 2D part alone (see `groupChain`).
    // `assignPlanModes` decided the path before any INSERT naming this block was written.
    const mode: PlanMode = if (depth == 0 and !parametric and ctx.cur_block != null and ctx.blocks[ctx.cur_block.?].addr == addr)
        ctx.blocks[ctx.cur_block.?].plan_mode
    else
        .none;
    if (mode == .plan) ctx.plan.definitions += 1;
    var cover = PlanCover{};
    defer cover.deinit(ctx.gpa);
    if (mode == .plan) try planCoverOf(ctx, addr, &cover);
    const def_root: ?u32 = if (depth == 0 and !parametric) if (ctx.def_offs.get(addr)) |off| ctx.tree.by_off.get(off) else null else null;
    const omits_3d_only = if (def_root) |root| definitionOmits3dOnly(ctx.tree, ctx.stream, root) else false;
    while (stack.pop()) |fr| {
        if (fr.depth > 16) continue;
        for (childrenOf(ctx.edges, fr.addr)) |ch| {
            try markChild(w, ctx, ch.off);
            if (ch.td == parametric_node) {
                if (ctx.container_by_off.get(ch.off)) |bi| {
                    _ = try writePluginInsert(w, ctx.stream, ch.off, &ctx.blocks[bi], "0", ctx.gen, ctx.k, owner, ctx.plan);
                    // A nest: this block is placed inside whatever definition is being walked.
                    var bp = placementOf(ctx.stream, ch.off + 240, ch.off + 312, ctx.k);
                    bp.parent = ctx.cur_block;
                    bp.child = bi;
                    try ctx.placements.append(ctx.gpa, bp);
                    ctx.blocks[bi].placed += 1;
                    ctx.written[86] += 1;
                    n += 1;
                }
                continue;
            }
            if (ch.td == 15) {
                if (symbolDefAddr(ctx.stream, ctx.ref_off, ctx.ref_entries, ch.off)) |da| {
                    if (ctx.by_addr.get(da)) |bi| {
                        if (dropsCycle(ctx, bi)) continue;
                        if (omits_3d_only and fr.addr == addr and ctx.blocks[bi].three_d_only) {
                            ctx.plan.hybrid_def_omitted += 1;
                            omitInstance(&ctx.blocks[bi].m3d, &ctx.blocks[bi].m3d.hybrid_definition, ctx.tree.off[def_root.?]);
                            continue;
                        }
                        // The definition's own records are the attribute definitions; an
                        // instance inside a block definition can override them the same way
                        // a model-space instance can, so the same rule applies here.
                        const def_ref = std.mem.readInt(u32, ctx.stream[ch.off + 142 ..][0..4], .little);
                        var recs = if (ctx.tree.by_ref.get(def_ref)) |di|
                            if (ctx.tree.by_off.get(ch.off)) |ii|
                                try attributeRecords(ctx.gpa, ctx.stream, ctx.tree, ctx.formats, di, ii, ctx.att_missing_format, false)
                            else
                                std.ArrayList(u32).empty
                        else
                            std.ArrayList(u32).empty;
                        defer recs.deinit(ctx.gpa);
                        var bs = instancePlacement(ctx.stream, ch.off, ctx.k, &ctx.plan.invalid_scales);
                        if (tiltedInPlan(ctx, bs)) continue;
                        const h = (try writeSymbolInsert(w, bs, &ctx.blocks[bi], "0", ctx.gen, recs.items.len != 0, owner, ctx.plan)) orelse {
                            ctx.blocks[bi].m3d.nonfinite += 1;
                            continue;
                        };
                        noteInsert(&ctx.blocks[bi], bs);
                        bs.parent = ctx.cur_block;
                        bs.child = bi;
                        try ctx.placements.append(ctx.gpa, bs);
                        ctx.blocks[bi].placed += 1;
                        if (recs.items.len != 0) {
                            const at = attribAnchor(ctx.stream, ctx.tree, ctx.tree.by_ref.get(def_ref), bs);
                            try writeAttribs(w, ctx.stream, ctx.tree, recs.items, ctx.formats, h, "0", at[0], at[1], at[2], attrib_height_mm * ctx.k, ctx.gen, ctx.att_stats);
                            try writeSeqend(w, "0", h, ctx.gen);
                            ctx.att_instances.* += 1;
                            if (ctx.attrib_nodes) |m| try m.put(ctx.gpa, ch.off, {});
                            try noteAttribKey(ctx, if (ctx.def_offs.get(addr)) |o| ctx.tree.by_off.get(o) else null, ctx.tree.by_ref.get(def_ref), ch.off, recs.items);
                        }
                        ctx.written[15] += 1;
                        n += 1;
                    }
                }
                continue;
            }
            if (ch.td == 11 and fr.addr == addr and !parametric) {
                // The discovery pass made a block of each group `drawnDefinitionGroup` accepts.
                // The other groups here are component groups and 3D-only groups.
                if (ctx.container_by_off.get(ch.off)) |bi| {
                    if (ctx.blocks[bi].inlined) {
                        n += try emitContainerDefinition(w, ctx, ch.off, 1, owner);
                        continue;
                    }
                    _ = try writeOriginInsert(w, ctx.blocks[bi].name(), "0", nodePen(ctx.stream, ch, ctx.class_record), ctx.gen, owner);
                    try ctx.placements.append(ctx.gpa, .{ .parent = ctx.cur_block, .child = bi, .m = .{ 1, 0, 0, 0, 1, 0, 0, 0, 1 }, .t = .{ 0, 0, 0 }, .k = 1.0 });
                    ctx.blocks[bi].placed += 1;
                    ctx.written[11] += 1;
                    n += 1;
                } else if (mode == .plan or mode == .full or mode == .wire) {
                    n += try emitGroupPlan(w, ctx, ch.off, mode, owner, &cover);
                }
                continue;
            }
            if (mode == .plan and fr.addr == addr and (ch.td == extrude_node or ch.td == 25)) {
                n += try emitPlanSolid(w, ctx, ch, owner, &cover);
                if (ch.td == extrude_node) n += try emitDefinitionSolid(w, ctx, ch, owner);
                continue;
            }
            if (mode == .full and fr.addr == addr and ch.td == 25) {
                n += try emitFullQPoly(w, ctx, ch, owner, false);
                continue;
            }
            if (mode == .wire and fr.addr == addr and ch.td == 25) {
                ctx.plan.wire_qpolys += 1;
                continue;
            }
            if (mode == .wire and fr.addr == addr and ch.td == csg_tree_node) {
                n += try emitCsgWire(w, ctx, ch, owner);
                n += try emitDefinitionSolid(w, ctx, ch, owner);
                continue;
            }
            if (ch.td == extrude_node or ch.td == csg_tree_node) {
                ctx.declined_solid.* += 1;
                continue;
            }
            if (solidGroup(ch.td)) {
                ctx.declined_body.* += 1;
                continue;
            }
            if (zeroLine(ctx.stream, ch, ctx.k)) {
                ctx.declined_zero.* += 1;
                continue;
            }
            if (try emitBlockCurve(w, ctx, ch, owner, true)) |c| {
                n += c;
                continue;
            }
            if (try emitBlockRoundedRect(w, ctx, ch, owner)) |c| {
                n += c;
                continue;
            }
            const fills = try emitBlockMask(w, ctx, ch, owner, null) + try emitBlockHatch(w, ctx, ch, owner);
            n += fills;
            if (unstrokedLine(ctx.stream, ch, ctx.class_record)) {
                ctx.unstroked_lines.* += 1;
                continue;
            }
            if (fills != 0 and unstroked(ctx.stream, ch, ctx.class_record)) {
                ctx.unstroked.* += 1;
                continue;
            }
            if (weightless(ctx.stream, ch, ctx.class_record)) |wl| switch (wl) {
                .fill => if (fills != 0) continue,
                .nothing => if (ctx.match) continue,
            };
            if (try emitNode(w, ctx.stream, ch, null, "0", nodeLineweight(ctx.stream, ch, ctx.class_record), nodePen(ctx.stream, ch, ctx.class_record), ctx.match, ctx.points, ctx.nn, ctx.bbox, ctx.ext, ctx.size_bad, ctx.curve_bad, ctx.gen, ctx.k, ctx.ascent, 0, owner, false)) {
                if (nodeLineweight(ctx.stream, ch, ctx.class_record) == -3) ctx.lw_unknown.* += 1;
                _ = try blockMarkers(w, ctx, ch, owner);
                ctx.written[ch.td] += 1;
                n += 1;
                if (ch.td == 21) n += try emitHoleOutlines(w, ctx, ch, owner);
                continue;
            }
            if (addrOf(ctx.stream, ctx.ref_off, ctx.ref_entries, ch.off)) |a| {
                try stack.append(ctx.gpa, .{ .addr = a, .depth = fr.depth + 1, .groups = false });
            }
        }
    }
    return n;
}

/// The elevation, in drawing units, of the design layer that holds group `off` through groups
/// only, or 0. Vectorworks writes the 2D of such a group's block at the layer elevation, as it
/// writes the layer's own 2D; a group of a wall (td68) or a roof face (td71) keeps z 0.
fn groupLayerZ(tree: *const Tree, layers: []const DxfLayer, off: usize, k: f64) f64 {
    var i = tree.by_off.get(off) orelse return 0;
    while (tree.td[i] == 11) {
        i = tree.parent[i];
        if (i == Tree.no_node) return 0;
    }
    for (layers) |L| if (L.node == tree.off[i]) return L.z * k;
    return 0;
}

/// Emit an anonymous group (td11) block from the containment tree. Group nodes have no
/// reference-list address, so the owner graph cannot reach their children. Nested
/// groups remain nested zero-origin blocks rather than being flattened.
pub fn emitContainerDefinition(w: anytype, ctx: *const DefWalk, root_off: usize, depth: u8, owner: u32) !usize {
    if (depth > 16) return 0;
    const root = ctx.tree.by_off.get(root_off) orelse return 0;
    var n: usize = 0;
    var stack = std.ArrayList(u32).empty;
    defer stack.deinit(ctx.gpa);
    try stack.append(ctx.gpa, root);
    const omits_3d_only = definitionOmits3dOnly(ctx.tree, ctx.stream, root);
    while (stack.pop()) |top| {
        var children = ctx.tree.children(top);
        while (children.next_()) |ci| {
            const td = ctx.tree.td[ci];
            if (td == 0) continue;
            const off = ctx.tree.off[ci];
            try markChild(w, ctx, off);
            if (td == parametric_node) {
                if (ctx.container_by_off.get(off)) |bi| {
                    _ = try writePluginInsert(w, ctx.stream, off, &ctx.blocks[bi], "0", ctx.gen, ctx.k, owner, ctx.plan);
                    var bp = placementOf(ctx.stream, off + 240, off + 312, ctx.k);
                    bp.parent = ctx.cur_block;
                    bp.child = bi;
                    try ctx.placements.append(ctx.gpa, bp);
                    ctx.blocks[bi].placed += 1;
                    ctx.written[86] += 1;
                    n += 1;
                }
                continue;
            }
            if (td == 11) {
                if (ctx.container_by_off.get(off)) |bi| {
                    if (ctx.blocks[bi].inlined) {
                        n += try emitContainerDefinition(w, ctx, off, depth + 1, owner);
                        continue;
                    }
                    _ = try writeOriginInsert(w, ctx.blocks[bi].name(), "0", penAt(ctx.stream, off, ctx.class_record), ctx.gen, owner);
                    // A group container's children carry their own coordinates, so it adds its own
                    // extent at the identity, inside whatever definition is being walked.
                    try ctx.placements.append(ctx.gpa, .{
                        .parent = ctx.cur_block,
                        .child = bi,
                        .m = .{ 1, 0, 0, 0, 1, 0, 0, 0, 1 },
                        .t = .{ 0, 0, 0 },
                        .k = 1.0,
                    });
                    ctx.blocks[bi].placed += 1;
                    ctx.written[11] += 1;
                    n += 1;
                }
                continue;
            }
            if (td == 15) {
                if (symbolDefAddr(ctx.stream, ctx.ref_off, ctx.ref_entries, off)) |da| {
                    if (ctx.by_addr.get(da)) |bi| {
                        if (dropsCycle(ctx, bi)) continue;
                        if (omits_3d_only and ctx.blocks[bi].three_d_only) {
                            ctx.plan.hybrid_def_omitted += 1;
                            omitInstance(&ctx.blocks[bi].m3d, &ctx.blocks[bi].m3d.hybrid_definition, root_off);
                            continue;
                        }
                        const def_ref = std.mem.readInt(u32, ctx.stream[off + 142 ..][0..4], .little);
                        var recs = if (ctx.tree.by_ref.get(def_ref)) |di|
                            try attributeRecords(ctx.gpa, ctx.stream, ctx.tree, ctx.formats, di, ci, ctx.att_missing_format, false)
                        else
                            std.ArrayList(u32).empty;
                        defer recs.deinit(ctx.gpa);
                        var bs = instancePlacement(ctx.stream, off, ctx.k, &ctx.plan.invalid_scales);
                        if (tiltedInPlan(ctx, bs)) continue;
                        const h = (try writeSymbolInsert(w, bs, &ctx.blocks[bi], "0", ctx.gen, recs.items.len != 0, owner, ctx.plan)) orelse {
                            ctx.blocks[bi].m3d.nonfinite += 1;
                            continue;
                        };
                        noteInsert(&ctx.blocks[bi], bs);
                        bs.parent = ctx.cur_block;
                        bs.child = bi;
                        try ctx.placements.append(ctx.gpa, bs);
                        ctx.blocks[bi].placed += 1;
                        if (recs.items.len != 0) {
                            const at = attribAnchor(ctx.stream, ctx.tree, ctx.tree.by_ref.get(def_ref), bs);
                            try writeAttribs(w, ctx.stream, ctx.tree, recs.items, ctx.formats, h, "0", at[0], at[1], at[2], attrib_height_mm * ctx.k, ctx.gen, ctx.att_stats);
                            try writeSeqend(w, "0", h, ctx.gen);
                            ctx.att_instances.* += 1;
                            if (ctx.attrib_nodes) |m| try m.put(ctx.gpa, off, {});
                            try noteAttribKey(ctx, ctx.tree.by_off.get(root_off), ctx.tree.by_ref.get(def_ref), off, recs.items);
                        }
                        ctx.written[15] += 1;
                        n += 1;
                    }
                }
                continue;
            }
            const size = @as(usize, std.mem.readInt(u32, ctx.stream[off..][0..4], .little));
            const edge = Edge{ .owner = 0, .off = off, .td = td, .size = size };
            if (td == extrude_node or td == csg_tree_node) {
                if (groupChain(ctx.tree, off)) {
                    n += try emitBlockSolid(w, ctx, edge, owner);
                } else ctx.declined_solid.* += 1;
                continue;
            }
            if (solidGroup(td)) {
                ctx.declined_body.* += 1;
                continue;
            }
            if (zeroLine(ctx.stream, edge, ctx.k)) {
                ctx.declined_zero.* += 1;
                continue;
            }
            if (try emitBlockCurve(w, ctx, edge, owner, true)) |c| {
                n += c;
                continue;
            }
            if (try emitBlockRoundedRect(w, ctx, edge, owner)) |c| {
                n += c;
                continue;
            }
            // A polygon in a group of a wall is a wall component, written as the wall's own are; a component
            // with no fill keeps the block's polygon rules.
            const piece: WallPiece = if (wallGroupPiece(ctx.tree, ci)) wallComponent(ctx.stream, edge, ctx.k, ctx.class_record, ctx.mask_points, ctx.fills) orelse .none else .none;
            if (piece != .none) {
                const lw = nodeLineweight(ctx.stream, edge, ctx.class_record);
                switch (piece) {
                    .mask => |q| {
                        if (!try emitNodeWipeout(w, ctx.stream, edge, "0", lw, q, .{ .v = ctx.plan_z }, ctx.gen, owner)) continue;
                        for (q) |p| try growRec(ctx.bbox, ctx.ext, p.x, p.y);
                        ctx.masked.* += 1;
                    },
                    .solid => |q| {
                        try emitSolid(w, "0", lw, 255, q, ctx.plan_z, ctx.gen, owner);
                        for (q) |p| try growRec(ctx.bbox, ctx.ext, p.x, p.y);
                    },
                    .hatch => |q| {
                        try emitHatch(w, "0", q, ctx.plan_z, white_pattern_fill, ctx.gen, owner);
                        for (q[0 .. q.len - 1]) |p| try growRec(ctx.bbox, ctx.ext, p.x, p.y);
                        ctx.hatched.* += 1;
                    },
                    .none => unreachable,
                }
                ctx.written[td] += 1;
                n += 1;
                continue;
            }
            const fills = try emitBlockMask(w, ctx, edge, owner, null) + try emitBlockHatch(w, ctx, edge, owner);
            n += fills;
            if (unstrokedLine(ctx.stream, edge, ctx.class_record)) {
                ctx.unstroked_lines.* += 1;
                continue;
            }
            if (fills != 0 and unstroked(ctx.stream, edge, ctx.class_record)) {
                ctx.unstroked.* += 1;
                continue;
            }
            if (weightless(ctx.stream, edge, ctx.class_record)) |wl| switch (wl) {
                .fill => if (fills != 0) continue,
                .nothing => if (ctx.match) continue,
            };
            if (try emitNode(w, ctx.stream, edge, null, "0", nodeLineweight(ctx.stream, edge, ctx.class_record), nodePen(ctx.stream, edge, ctx.class_record), ctx.match, ctx.points, ctx.nn, ctx.bbox, ctx.ext, ctx.size_bad, ctx.curve_bad, ctx.gen, ctx.k, ctx.ascent, 0, owner, false)) {
                if (nodeLineweight(ctx.stream, edge, ctx.class_record) == -3) ctx.lw_unknown.* += 1;
                _ = try blockMarkers(w, ctx, edge, owner);
                ctx.written[td] += 1;
                n += 1;
                continue;
            }
            if (isPrGroup(td)) try stack.append(ctx.gpa, ci);
        }
    }
    return n;
}

/// Whether node `i` is a polygon (td5) in a group that sits directly in a wall (td68).
fn wallGroupPiece(tree: *const Tree, i: u32) bool {
    if (tree.td[i] != 5) return false;
    const g = tree.parent[i];
    if (g == Tree.no_node or tree.td[g] != 11) return false;
    const wi = tree.parent[g];
    return wi != Tree.no_node and tree.td[wi] == 68;
}

/// Whether every ancestor of a node up to its layer is a group (td11).
///
/// A solid in such a chain is drawn as a `3DSOLID` inside the group's block, as the
/// application writes 4 solids in nested groups.
/// A solid under a symbol definition, a plug-in or a wall is the 3D part of an object that also
/// draws 2D. A reference writes the 2D part alone: its 21 symbol blocks hold no `3DSOLID`,
/// while the symbol definitions hold 42 extrusions and CSG trees. Every plug-in measured that
/// holds a solid also holds 2D nodes outside its solids.
pub fn groupChain(tree: *const Tree, off: usize) bool {
    const i = tree.by_off.get(off) orelse return false;
    var p = tree.parent[i];
    while (p != Tree.no_node) : (p = tree.parent[p]) {
        switch (tree.td[p]) {
            11 => {},
            31 => return true,
            else => return false,
        }
    }
    return false;
}

/// Write an extrusion or a CSG tree inside a group block, on layer 0 like the rest of the body.
/// A group block is inserted at the identity, so the coordinates are those the layer walk
/// writes for the same node. Returns the count of `3DSOLID` and 3D `POLYLINE` entities written.
fn emitBlockSolid(w: anytype, ctx: *const DefWalk, e: Edge, owner: u32) !usize {
    if (ctx.no_solids) return 0;
    const lw = nodeLineweight(ctx.stream, e, ctx.class_record);
    if (e.td == extrude_node) {
        var why: PrismDecline = undefined;
        const pr = try readPrism(ctx.gpa, ctx.stream, ctx.tree, e.off, ctx.k, &why) orelse {
            const shells = (if (why == .several_lattices) try readMultiPrism(ctx.gpa, ctx.stream, ctx.tree, e.off, ctx.k, &why) else null) orelse {
                ctx.declined_prism[@intFromEnum(why)] += 1;
                return 0;
            };
            defer freeCsg(ctx.gpa, shells);
            for (shells) |*sh| {
                try appendBlockSolid(w, ctx, sh.v, &sh.fs, lw, matchSolidPen(ctx.stream, e, ctx.class_record), owner);
                // A literal index, so a search for the node type finds this writer.
                ctx.written[24] += 1;
            }
            ctx.block_solids.* += shells.len;
            return shells.len;
        };
        defer ctx.gpa.free(pr.v);
        var fs = try prismFaces(ctx.gpa, pr);
        defer fs.deinit(ctx.gpa);
        try appendBlockSolid(w, ctx, pr.v, &fs, lw, matchSolidPen(ctx.stream, e, ctx.class_record), owner);
        // A literal index, so a search for the node type finds this writer.
        ctx.written[24] += 1;
        ctx.block_solids.* += 1;
        return 1;
    }
    var why: CsgDecline = undefined;
    const shells = try readCsg(ctx.gpa, ctx.stream, ctx.tree, e.off, ctx.k, &why) orelse {
        ctx.declined_csg[@intFromEnum(why)] += 1;
        return blockCsgWire(w, ctx, e, why, owner);
    };
    defer freeCsg(ctx.gpa, shells);
    for (shells) |*sh| {
        try appendBlockSolid(w, ctx, sh.v, &sh.fs, lw, matchSolidPen(ctx.stream, e, ctx.class_record), owner);
        // A literal index, so a search for the node type finds this writer.
        ctx.written[84] += 1;
    }
    ctx.block_solids.* += shells.len;
    // A plan view of the DXF draws no 3DSOLID. The cached wireframe keeps the plan outline
    // of a curved result as Vectorworks draws it.
    const wires = if (shells[0].curved) try writeBlockCsgWire(w, ctx, e, owner) else 0;
    return shells.len + wires;
}

/// Writes the cached wireframe of a CSG tree in a group block when `readCsg` declines it as
/// `curved_face` or `curved_edge`. `writeSab` writes planar faces and straight edges only. On
/// a group measured, the cached wireframe lies at x -5510.3..7749.8, y 9020.1..9751.8 mm, and
/// Vectorworks' Top/Plan draws an outer rectangle at x -5517..7782, y 8983..9758 there.
/// Returns the count of 3D `POLYLINE` entities written.
fn blockCsgWire(w: anytype, ctx: *const DefWalk, e: Edge, why: CsgDecline, owner: u32) !usize {
    if (!csgCurved(why)) return 0;
    return writeBlockCsgWire(w, ctx, e, owner);
}

/// Writes the cached wireframe of a CSG tree in a group block. `emitBlockSolid` calls it for a
/// curved result beside its `3DSOLID`s. Returns the count of 3D `POLYLINE` entities written.
fn writeBlockCsgWire(w: anytype, ctx: *const DefWalk, e: Edge, owner: u32) !usize {
    var wd: WireDecline = undefined;
    var wire = try readCsgWire(ctx.gpa, ctx.stream, ctx.tree, e.off, ctx.k, &wd) orelse return 0;
    defer wire.deinit(ctx.gpa);
    ctx.plan.group_wire_points += try writeCsgWire(w, ctx, e, &wire, owner);
    ctx.plan.group_wires += 1;
    ctx.plan.group_wire_polylines += wire.lines.len;
    return wire.lines.len;
}

/// One 3DFACE of `solidFaces`. A triangle repeats its first vertex as the fourth.
/// `hidden` is group 70: bits 1, 2 and 4 hide edges 1 to 3, and bit 8 hides edge 4.
const SolidFace = struct { v: [4]usize, hidden: u8 };

/// The 3DFACEs of `fs` over `v`, as Vectorworks writes a solid with "Export solids as ACIS
/// solids" off. A face of 3 or 4 vertices is one 3DFACE. A larger face is ear clipped with
/// its diagonals hidden. Null when a face has a hole, or when `mesh.earClip` declines it with
/// `tol`. The references hide edge 4 of a triangle with its edge 3.
fn solidFaces(gpa: Allocator, v: []const [3]f64, fs: *const Faces, tol: f64) !?[]SolidFace {
    var out: std.ArrayList(SolidFace) = .empty;
    errdefer out.deinit(gpa);
    var ids: std.ArrayList(u32) = .empty;
    defer ids.deinit(gpa);
    var tris: std.ArrayList([3]u32) = .empty;
    defer tris.deinit(gpa);
    for (0..fs.count()) |f| {
        const ls = fs.loops(f);
        if (ls[1] - ls[0] != 1) {
            out.deinit(gpa);
            return null;
        }
        const lp = fs.loop(ls[0]);
        if (lp.len < 3) continue;
        if (lp.len <= 4) {
            try out.append(gpa, .{ .v = .{ lp[0], lp[1], lp[2], if (lp.len == 4) lp[3] else lp[0] }, .hidden = 0 });
            continue;
        }
        ids.clearRetainingCapacity();
        for (lp) |i| try ids.append(gpa, @intCast(i));
        tris.clearRetainingCapacity();
        if (!try mesh.earClip(gpa, v, ids.items, tol, &tris)) {
            out.deinit(gpa);
            return null;
        }
        for (tris.items) |t| {
            var hidden: u8 = 0;
            for (t, 0..) |k, j| {
                const next = t[(j + 1) % 3];
                if ((k + 1) % lp.len != next and (next + 1) % lp.len != k) hidden |= @as(u8, 1) << @intCast(j);
            }
            if (hidden & 4 != 0) hidden |= 8;
            try out.append(gpa, .{ .v = .{ lp[t[0]], lp[t[1]], lp[t[2]], lp[t[0]] }, .hidden = hidden });
        }
    }
    return try out.toOwnedSlice(gpa);
}

/// One 3DFACE at corners `c` with group 70 `hidden`, as `SolidFace` describes it.
pub fn write3dFace(w: anytype, ctx: *const DefWalk, c: [4][3]f64, hidden: u8, lw: i16, pen: ?Pen, owner: u32) !void {
    try w.print("0\n3DFACE\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\n{s}\n", .{ ctx.gen.take(), owner, ctx.layer });
    try writeStyle(w, lw, pen, ctx.match);
    try w.writeAll("100\nAcDbFace\n");
    for (c, 0..) |q, j| try w.print("1{d}\n{d:.6}\n2{d}\n{d:.6}\n3{d}\n{d:.6}\n", .{ j, q[0], j, q[1], j, q[2] });
    try w.print("70\n{d}\n", .{hidden});
}

fn appendBlockSolid(w: anytype, ctx: *const DefWalk, v_in: []const [3]f64, fs: *const Faces, lw: i16, pen: ?Pen, owner: u32) !void {
    var turned: std.ArrayList([3]f64) = .empty;
    defer turned.deinit(ctx.gpa);
    const v = if (ctx.turn) |m| t: {
        try turned.ensureTotalCapacity(ctx.gpa, v_in.len);
        for (v_in) |p| {
            var q: [3]f64 = undefined;
            for (0..3) |j| q[j] = m[9 + j] + p[0] * m[j] + p[1] * m[3 + j] + p[2] * m[6 + j];
            turned.appendAssumeCapacity(q);
        }
        break :t turned.items;
    } else v_in;
    if (!ctx.acis) if (try solidFaces(ctx.gpa, v, fs, mesh_polyface_tol * ctx.k)) |faces| {
        defer ctx.gpa.free(faces);
        var p = pen;
        if (p) |*q| if (q.rgb) |rgb| {
            q.aci = nearestAci(rgb);
        };
        for (faces) |f| try write3dFace(w, ctx, .{ v[f.v[0]], v[f.v[1]], v[f.v[2]], v[f.v[3]] }, f.hidden, lw, p, owner);
        for (v) |q| {
            bboxGrow(ctx.bbox, q[0], q[1]);
            growZ(ctx, q[2]);
            try extAdd(ctx.ext, .{ .pt = q });
        }
        return;
    };
    var lo = v[0];
    var hi = v[0];
    for (v) |p| for (0..3) |i| {
        lo[i] = @min(lo[i], p[i]);
        hi[i] = @max(hi[i], p[i]);
    };
    const center = [3]f64{ (lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2, (lo[2] + hi[2]) / 2 };
    const h = ctx.gen.take();
    const start = ctx.sab.items.len;
    try writeSab(ctx.gpa, ctx.sab, v, fs, center);
    try ctx.solids.append(ctx.gpa, .{ .handle = h, .start = start, .len = ctx.sab.items.len - start });
    try emit3dSolidPen(w, ctx.layer, lw, pen, ctx.match, h, owner);
    for (v) |p| {
        bboxGrow(ctx.bbox, p[0], p[1]);
        growZ(ctx, p[2]);
        try extAdd(ctx.ext, .{ .pt = p });
    }
}

/// Write each closed shell of one td24 or td84 body of a 3D-only definition as a `3DSOLID` on
/// layer 0 of the definition's block, in the definition frame. `emitDefinition` calls this once
/// per body while it writes the block, and every INSERT of the block places the same entities.
/// The body's plan entities are written beside it unchanged. A body whose decoder returns no
/// shell is counted in `M3dDef.prism` or `M3dDef.csg` by cause. Returns the count written.
fn emitDefinitionSolid(w: anytype, ctx: *const DefWalk, e: Edge, owner: u32) !usize {
    if (ctx.no_solids) return 0;
    const bi = ctx.cur_block orelse return 0;
    const m = &ctx.blocks[bi].m3d;
    m.bodies += 1;
    const lw = nodeLineweight(ctx.stream, e, ctx.class_record);
    if (e.td == extrude_node) {
        var why: PrismDecline = undefined;
        if (try readPrism(ctx.gpa, ctx.stream, ctx.tree, e.off, ctx.k, &why)) |pr| {
            defer ctx.gpa.free(pr.v);
            var fs = try prismFaces(ctx.gpa, pr);
            defer fs.deinit(ctx.gpa);
            try appendBlockSolid(w, ctx, pr.v, &fs, lw, matchSolidPen(ctx.stream, e, ctx.class_record), owner);
            m.components += 1;
            return 1;
        }
        const shells = (if (why == .several_lattices) try readMultiPrism(ctx.gpa, ctx.stream, ctx.tree, e.off, ctx.k, &why) else null) orelse {
            m.prism[@intFromEnum(why)] += 1;
            m.declined += 1;
            return 0;
        };
        defer freeCsg(ctx.gpa, shells);
        for (shells) |*sh| try appendBlockSolid(w, ctx, sh.v, &sh.fs, lw, matchSolidPen(ctx.stream, e, ctx.class_record), owner);
        m.components += shells.len;
        return shells.len;
    }
    if (e.td != csg_tree_node) return 0;
    var why: CsgDecline = undefined;
    const shells = try readCsg(ctx.gpa, ctx.stream, ctx.tree, e.off, ctx.k, &why) orelse {
        m.csg[@intFromEnum(why)] += 1;
        m.declined += 1;
        return 0;
    };
    defer freeCsg(ctx.gpa, shells);
    for (shells) |*sh| try appendBlockSolid(w, ctx, sh.v, &sh.fs, lw, matchSolidPen(ctx.stream, e, ctx.class_record), owner);
    m.components += shells.len;
    return shells.len;
}

/// How the export resolves the definition of a td15 instance: `symbolDefAddr` through the ref
/// list, then `def_offs`. `treeClassify` adds an edge for this target beside the edge for
/// `instanceTarget`, so the components cover every INSERT that the emitters write.
const InstanceResolve = struct {
    ref_off: usize,
    ref_entries: usize,
    def_offs: *const std.AutoHashMap(u64, usize),
};

/// Fill `tree.scc` and `tree.kind`. Both use heap memory in proportion to the tree and the
/// instances. No depth, count or read limit applies.
///
/// The graph has one vertex per td16. Each td15 adds an edge from every td16 that holds it in
/// the tree to the td16 that it places. A definition is in the same component as the definition
/// that holds an instance of it exactly when it places that holder again through instances.
/// The emitters drop the INSERT of such an instance (`insertCloses`).
///
/// `kind` holds what each container draws. The drawn list of
/// a container enters each td11 that `componentGroup` rejects, and no other node. A node of a
/// hidden class counts (`Tree.all`). An instance adds the bits of its definition, and a plug-in
/// adds its own bits. An instance whose reference names no td16 adds nothing. An instance whose
/// definition is in the component of the td16 that holds the container adds nothing, as an
/// instance already being classified reads as empty. Each remaining edge leads to
/// a lower component or to a plug-in inside the container, so the evaluation order exists.
pub fn treeClassify(gpa: Allocator, tree: *Tree, stream: []const u8, resolve: ?InstanceResolve) !void {
    const n = tree.td.len;
    const no = Tree.no_node;
    if (tree.scc.len != 0) gpa.free(tree.scc);
    if (tree.kind.len != 0) gpa.free(tree.kind);
    tree.scc = &.{};
    tree.kind = &.{};
    const scc = try gpa.alloc(u32, n);
    errdefer gpa.free(scc);
    const kind = try gpa.alloc(u8, n);
    errdefer gpa.free(kind);
    @memset(scc, no);
    @memset(kind, 0);

    // The nearest td16 above each node. A parent precedes its children in stream order.
    const up = try gpa.alloc(u32, n);
    defer gpa.free(up);
    for (0..n) |j| {
        const p = tree.parent[j];
        up[j] = if (p == no) no else if (tree.td[p] == 16) p else up[p];
    }

    var pairs = std.ArrayList([2]u32).empty;
    defer pairs.deinit(gpa);
    for (0..n) |j| {
        if (tree.td[j] != 15) continue;
        var t = [2]u32{ no, no };
        if (instanceTarget(tree, stream, @intCast(j))) |d| {
            if (tree.td[d] == 16) t[0] = d;
        }
        if (resolve) |r| {
            if (symbolDefAddr(stream, r.ref_off, r.ref_entries, tree.off[j])) |a| {
                if (r.def_offs.get(a)) |o| {
                    if (tree.by_off.get(o)) |d| {
                        if (d != t[0] and tree.td[d] == 16) t[1] = d;
                    }
                }
            }
        }
        var h = up[j];
        while (h != no) : (h = up[h]) {
            for (t) |d| if (d != no) try pairs.append(gpa, .{ h, d });
        }
    }
    std.mem.sort([2]u32, pairs.items, {}, struct {
        pub fn lt(_: void, a: [2]u32, b: [2]u32) bool {
            return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]);
        }
    }.lt);
    const first = try gpa.alloc(u32, n + 1);
    defer gpa.free(first);
    @memset(first, 0);
    for (pairs.items) |e| first[e[0] + 1] += 1;
    for (0..n) |j| first[j + 1] += first[j];

    // Tarjan's algorithm with an explicit stack.
    const index = try gpa.alloc(u32, n);
    defer gpa.free(index);
    const low = try gpa.alloc(u32, n);
    defer gpa.free(low);
    const on = try gpa.alloc(bool, n);
    defer gpa.free(on);
    @memset(index, no);
    @memset(on, false);
    var open = std.ArrayList(u32).empty;
    defer open.deinit(gpa);
    const Frame = struct { v: u32, e: u32 };
    var calls = std.ArrayList(Frame).empty;
    defer calls.deinit(gpa);
    var counter: u32 = 0;
    var comps: u32 = 0;
    for (0..n) |s0| {
        if (tree.td[s0] != 16 or index[s0] != no) continue;
        try calls.append(gpa, .{ .v = @intCast(s0), .e = first[s0] });
        index[s0] = counter;
        low[s0] = counter;
        counter += 1;
        try open.append(gpa, @intCast(s0));
        on[s0] = true;
        while (calls.items.len > 0) {
            const f = &calls.items[calls.items.len - 1];
            const v = f.v;
            if (f.e < first[v + 1]) {
                const w = pairs.items[f.e][1];
                f.e += 1;
                if (index[w] == no) {
                    index[w] = counter;
                    low[w] = counter;
                    counter += 1;
                    try open.append(gpa, w);
                    on[w] = true;
                    try calls.append(gpa, .{ .v = w, .e = first[w] });
                } else if (on[w]) {
                    low[v] = @min(low[v], index[w]);
                }
                continue;
            }
            _ = calls.pop();
            if (calls.items.len > 0) {
                const u = calls.items[calls.items.len - 1].v;
                low[u] = @min(low[u], low[v]);
            }
            if (low[v] == index[v]) {
                while (true) {
                    const w = open.pop().?;
                    on[w] = false;
                    scc[w] = comps;
                    if (w == v) break;
                }
                comps += 1;
            }
        }
    }

    // The own bits and the dependencies of each container, read from its drawn list.
    const dep_first = try gpa.alloc(u32, n + 1);
    defer gpa.free(dep_first);
    var deps = std.ArrayList(u32).empty;
    defer deps.deinit(gpa);
    var walk = std.ArrayList(Tree.ChildIter).empty;
    defer walk.deinit(gpa);
    for (0..n) |c| {
        dep_first[c] = @intCast(deps.items.len);
        const td = tree.td[c];
        if (td != 16 and td != parametric_node) continue;
        const owner: u32 = if (td == 16) @intCast(c) else up[c];
        var bits: u8 = 0;
        walk.clearRetainingCapacity();
        try walk.append(gpa, tree.all(@intCast(c)));
        while (walk.items.len > 0) {
            const ci = walk.items[walk.items.len - 1].next_() orelse {
                _ = walk.pop();
                continue;
            };
            switch (tree.td[ci]) {
                2, 3, 4, 5, 6, 8, 10, 13, 14, 17, 21, 22 => bits |= 1,
                24, 25, 34, 38, 40, 84, 95, 111, 113 => bits |= 2 | 4,
                11 => if (!componentGroup(stream, tree.off[ci])) try walk.append(gpa, tree.all(ci)),
                15 => if (instanceTarget(tree, stream, ci)) |d| {
                    if (tree.td[d] != 16) continue;
                    if (owner != no and scc[d] == scc[owner]) continue;
                    try deps.append(gpa, d);
                },
                parametric_node => try deps.append(gpa, ci),
                else => {},
            }
        }
        kind[c] = bits;
    }
    dep_first[n] = @intCast(deps.items.len);

    // Post-order over the dependencies with an explicit stack. State 1 is open and 2 is done.
    const state = try gpa.alloc(u8, n);
    defer gpa.free(state);
    @memset(state, 0);
    for (0..n) |c0| {
        const td = tree.td[c0];
        if ((td != 16 and td != parametric_node) or state[c0] != 0) continue;
        calls.clearRetainingCapacity();
        try calls.append(gpa, .{ .v = @intCast(c0), .e = dep_first[c0] });
        state[c0] = 1;
        while (calls.items.len > 0) {
            const f = &calls.items[calls.items.len - 1];
            const v = f.v;
            if (f.e < dep_first[v + 1]) {
                const w = deps.items[f.e];
                f.e += 1;
                if (state[w] == 0) {
                    state[w] = 1;
                    try calls.append(gpa, .{ .v = w, .e = dep_first[w] });
                }
                continue;
            }
            _ = calls.pop();
            for (deps.items[dep_first[v]..dep_first[v + 1]]) |w| {
                if (state[w] == 2) kind[v] |= kind[w] & 3;
            }
            state[v] = 2;
        }
    }
    tree.scc = scc;
    tree.kind = kind;
}

/// Whether a symbol definition draws only 3D: its `klass` is 3D, and its own drawn list holds a
/// solid or 3D polygon (td25) (`treeClassify`). Vectorworks' symbol-type query returns 1 for the
/// instances of five such definitions measured, and draws their top projection in Top/Plan.
/// A definition that holds 3 extrusions and a plug-in that draws 3 POLYLINEs gets 2 from the
/// same query for its 10 instances. A node of a hidden class counts, so a
/// definition whose 2D nodes are all hidden draws 2D and 3D.
fn definitionThreeDOnly(tree: *const Tree, off: usize) bool {
    const root = tree.by_off.get(off) orelse return false;
    if (tree.kind.len == 0) return false;
    return tree.kind[root] & 3 == 2 and tree.kind[root] & 4 != 0;
}

/// Whether `treeClassify` reads the symbol definition at `off` as 3D. A definition that holds
/// instances of 3D-only definitions alone gives true here and false in `definitionThreeDOnly`.
/// Its `plan_mode` stays `none`, because it has no solid of its own to project, and
/// `assignFullParents` reads such a definition.
pub fn definitionDraws3dOnly(tree: *const Tree, off: usize) bool {
    const root = tree.by_off.get(off) orelse return false;
    if (tree.kind.len == 0) return false;
    return tree.kind[root] & 3 == 2;
}

/// Whether the plug-in at `root` sits in a symbol definition and draws 2D. Its parent, after any
/// groups that `componentGroup` rejects, is a symbol definition (td16), and it holds a 2D node
/// outside its component groups. `pluginOmitsData` omits data groups only in such a plug-in.
///
/// The app draws such a definition in `CreateImgFromSymbolN` view 2 as the td5 strip of its
/// plug-in alone, although that plug-in also holds 3000 instances of a 3D-only symbol.
fn pluginOmits3dOnly(tree: *const Tree, stream: []const u8, root: u32) bool {
    var up = tree.parent[root];
    while (up != Tree.no_node and tree.td[up] == 11 and !componentGroup(stream, tree.off[up])) up = tree.parent[up];
    if (up == Tree.no_node or tree.td[up] != 16) return false;
    return pluginDraws2d(tree, stream, root);
}

/// Whether the plug-in at `root` omits its instances of 3D-only symbols in Top/Plan. It holds a
/// 2D node outside its component groups (`pluginDraws2d`). This is the hybrid-leaf rule for a
/// plug-in under any parent.
///
/// 38 instances of a 3D-only symbol as direct children of such plug-ins on a design layer
/// (td31), and 198 in nib-1 groups of such plug-ins, are drawn with 0 pixels by Vectorworks.
/// Deleting one of those instances leaves its image unchanged. Deleting the td5 of its plug-in
/// removes 673 pixels.
pub fn pluginOmitsInstances3dOnly(tree: *const Tree, stream: []const u8, root: u32) bool {
    return pluginDraws2d(tree, stream, root);
}

/// Whether the symbol definition at tree index `root`, or a drawn group at `root` inside one,
/// omits its instances of 3D-only symbols in Top/Plan. The definition holds a 2D node outside
/// its component groups (`pluginDraws2d`). Each group between `root` and the definition is a
/// td 11 that `componentGroup` rejects.
///
/// This is the hybrid-leaf rule that `pluginOmits3dOnly` applies in a plug-in. That rule also
/// counts a definition as hybrid when its 2D comes from a nested instance alone; this function
/// reads the definition's own nodes. One definition measured holds a 2D node and 3D-only
/// instances, and its 6 instances are outside its drawn list, so its output does not change.
pub fn definitionOmits3dOnly(tree: *const Tree, stream: []const u8, root: u32) bool {
    var i = root;
    while (tree.td[i] == 11) {
        if (componentGroup(stream, tree.off[i])) return false;
        i = tree.parent[i];
        if (i == Tree.no_node) return false;
    }
    return tree.td[i] == 16 and pluginDraws2d(tree, stream, i);
}

/// The td16 definition that holds the block `b` being walked, or the definition of `b` itself.
fn blockDefinition(ctx: *const DefWalk, b: usize) ?u32 {
    const blk = &ctx.blocks[b];
    const off: usize = if (blk.container) @intCast(blk.addr) else ctx.def_offs.get(blk.addr) orelse return null;
    var i = ctx.tree.by_off.get(off) orelse return null;
    while (ctx.tree.td[i] != 16) {
        i = ctx.tree.parent[i];
        if (i == Tree.no_node) return null;
    }
    return i;
}

/// Whether an INSERT of the symbol block `bi` in the block being walked closes a cycle of
/// INSERTs. The definition of `bi` is then the definition that holds the block being walked, or
/// is in its component (`treeClassify`). A DXF reader expands such a block without end.
/// `treeClassify` reads the instance as adding nothing.
fn insertCloses(ctx: *const DefWalk, bi: usize) bool {
    const cur = ctx.cur_block orelse return false;
    const owner = blockDefinition(ctx, cur) orelse return false;
    const off = ctx.def_offs.get(ctx.blocks[bi].addr) orelse return false;
    const d = ctx.tree.by_off.get(off) orelse return false;
    if (d == owner) return true;
    const scc = ctx.tree.scc;
    return scc.len != 0 and scc[d] != Tree.no_node and scc[d] == scc[owner];
}

/// Whether the emitter drops the INSERT of block `bi` by `insertCloses`, with the count.
fn dropsCycle(ctx: *const DefWalk, bi: usize) bool {
    const closes = insertCloses(ctx, bi);
    if (closes) ctx.plan.cycle_inserts += 1;
    if (closes) omitInstance(&ctx.blocks[bi].m3d, &ctx.blocks[bi].m3d.cycle, if (ctx.cur_block) |cb| blockOffset(ctx, cb) else 0);
    return closes;
}

/// Count one instance of a definition that a walk reached and wrote no INSERT for.
/// `container` is the stream offset of the container whose walk omitted it.
fn omitInstance(m: *M3dDef, cause: *usize, container: usize) void {
    cause.* += 1;
    if (m.first_omitter == 0) m.first_omitter = container;
}

/// The stream offset of the node that block `b` is written from, or 0 when it has none.
fn blockOffset(ctx: *const DefWalk, b: usize) usize {
    const blk = &ctx.blocks[b];
    if (blk.container) return @intCast(blk.addr);
    return ctx.def_offs.get(blk.addr) orelse 0;
}

/// Count a written INSERT of block `b` whose z scale is negative on the `writeInsertPlaced` path.
fn noteInsert(b: *BlockDef, p: Placement) void {
    const placed_path = b.plan_mode != .full and b.plan_mode != .wire and !(b.full_parent and !keepsPlan(p.m));
    if (placed_path and p.m[8] < 0) b.m3d.z_mirrored += 1;
}

/// The tree index of the symbol definition that the td15 instance at `ci` places: the node
/// whose reference is the u32 at `+142`.
pub fn instanceTarget(tree: *const Tree, stream: []const u8, ci: u32) ?u32 {
    const off = tree.off[ci];
    if (off + 146 > stream.len) return null;
    return tree.by_ref.get(std.mem.readInt(u32, stream[off + 142 ..][0..4], .little));
}

/// What container `c` draws as bits: 1 for 2D, 2 for 3D, read from `treeClassify`. Any node
/// other than a td16 or a td86 gives 0.
pub fn containerKind(tree: *const Tree, c: u32) u2 {
    if (tree.kind.len == 0) return 0;
    return @intCast(tree.kind[c] & 3);
}

/// Whether a td 21 node is a contour of the filled td 21 before it: the low nibble of `+0x2f`
/// is 2 and bit 0x01 of `+0x1f` is set. The owner is the nearest earlier sibling that is
/// neither a td 76 record nor another contour. A drain plug-in measured holds 25 grey plates
/// (td 21, fill 340, `+0x2f` 0x11, `+0x1f` 0x40) and 490 slot contours (fill 256, pattern 1,
/// `+0x2f` 0x12, `+0x1f` 0x41). The app draws no fill for a slot. Its plate fill has a hole at
/// each slot, and the grey td 5 under the plate shows through. The app lists the td 5, the
/// plate and the td 15 as objects of each group, and no slot. One document holds 2192 such
/// contours after a td 21 and 189 after a td 42 lattice, under an extrusion. A plug-in's first
/// child also holds nibble 2 with `+0x1f` 0x40, and that node is drawn like any other.
pub fn holeContour(stream: []const u8, e: Edge) bool {
    return e.td == 21 and e.off + 0x30 <= stream.len and stream[e.off + 0x2f] & 0xf == 2 and stream[e.off + 0x1f] & 1 != 0;
}

/// The closed outlines of the contours that follow the td 21 at `e` in the stream and lie
/// inside its closed outline `owner`, skipping td 76 records, or null when one of them has no
/// outline that `fillOutline` reads. The scan stops at the first node that is neither a td 76
/// nor a contour. An owner of another node type gets an empty list. A contour with a vertex
/// outside `owner` is skipped. A block measured holds two 8-vertex white td 21 owners of
/// 0.9 mm2 at x -13224..-12947, each followed by a 39-vertex contour at x -8143..15257, and odd
/// parity would fill that contour as a 4.64 m2 white band. Each outline is allocated with `gpa` and is the whole allocation,
/// because `fillOutline` returns all `n + 1` points of a td 21 with `n` vertices.
pub fn holeOutlines(gpa: Allocator, stream: []const u8, e: Edge, k: f64, owner: []const Pt) !?std.ArrayList([]Pt) {
    var holes = std.ArrayList([]Pt).empty;
    errdefer freeHoles(gpa, &holes);
    if (e.td != 21) return holes;
    var off = e.off + e.size;
    while (off + min_node_size <= stream.len) {
        const size: usize = std.mem.readInt(u32, stream[off..][0..4], .little);
        if (size < min_node_size or off + size > stream.len) break;
        const h = Edge{ .owner = 0, .off = off, .td = stream[off + 25], .size = size };
        off += size;
        if (h.td == 76) continue;
        if (!holeContour(stream, h)) break;
        if (size < 144) {
            freeHoles(gpa, &holes);
            return null;
        }
        const q = try gpa.alloc(Pt, (size - 144) / 36 + 1);
        errdefer gpa.free(q);
        const outline = fillOutline(stream, h, k, q) orelse {
            gpa.free(q);
            freeHoles(gpa, &holes);
            return null;
        };
        if (!ringInside(outline, owner)) {
            gpa.free(q);
            continue;
        }
        try holes.append(gpa, outline);
    }
    return holes;
}

/// Whether each vertex of the closed outline `r` lies inside the closed outline `q` by odd
/// parity, or on one of its edges.
fn ringInside(r: []const Pt, q: []const Pt) bool {
    for (r) |p| {
        var in = false;
        for (q[0 .. q.len - 1], q[1..]) |a, b| {
            if (onLine(a, b, p) and p.x >= @min(a.x, b.x) and p.x <= @max(a.x, b.x) and p.y >= @min(a.y, b.y) and p.y <= @max(a.y, b.y)) break;
            if ((a.y > p.y) != (b.y > p.y) and p.x < a.x + (p.y - a.y) * (b.x - a.x) / (b.y - a.y)) in = !in;
        } else if (!in) return false;
    }
    return true;
}

/// Whether a contour follows the td 21 at `e`, after any td 76 records.
pub fn hasHoles(stream: []const u8, e: Edge) bool {
    if (e.td != 21) return false;
    var off = e.off + e.size;
    while (off + min_node_size <= stream.len) {
        const size: usize = std.mem.readInt(u32, stream[off..][0..4], .little);
        if (size < min_node_size or off + size > stream.len) return false;
        const h = Edge{ .owner = 0, .off = off, .td = stream[off + 25], .size = size };
        if (h.td != 76) return holeContour(stream, h);
        off += size;
    }
    return false;
}

/// The td 21 nodes that the td 21 at `e` owns: its holes. A node's owner address is the `u64`
/// at `+0x26`. A td 21 stores no address of its own, but the td 76 records that follow it carry
/// it as their owner. The owned td 21 nodes follow those records, each with records of its own,
/// up to the next node of `e`'s own owner. A chair symbol measured holds a white-filled td 21
/// that owns an 11-vertex td 21: the reference writes that hole as an outline of its own and
/// leaves it open in the mask.
pub const OwnedPolygons = struct {
    stream: []const u8,
    off: usize,
    addr: u64 = 0,
    up: u64 = 0,
    steps: usize = 0,

    /// The scan reads at most this many nodes after `e`.
    const max_steps = 256;

    pub fn init(stream: []const u8, e: Edge) OwnedPolygons {
        const first = e.off + e.size;
        var it = OwnedPolygons{ .stream = stream, .off = stream.len };
        if (e.td != 21 or first + 0x2e > stream.len or stream[first + 25] != 76) return it;
        it.addr = std.mem.readInt(u64, stream[first + 0x26 ..][0..8], .little);
        it.up = std.mem.readInt(u64, stream[e.off + 0x26 ..][0..8], .little);
        if (it.addr != 0) it.off = first;
        return it;
    }

    pub fn next(self: *OwnedPolygons) ?Edge {
        const s = self.stream;
        while (self.off + min_node_size <= s.len and self.off + 0x2e <= s.len and self.steps < max_steps) : (self.steps += 1) {
            const off = self.off;
            const size: usize = std.mem.readInt(u32, s[off..][0..4], .little);
            if (size < min_node_size or off + size > s.len) break;
            const td = s[off + 25];
            const o = std.mem.readInt(u64, s[off + 0x26 ..][0..8], .little);
            if (td == 0 or o == self.up) break;
            self.off += size;
            if (td == 21 and o == self.addr) {
                self.steps += 1;
                return .{ .owner = 0, .off = off, .td = 21, .size = size };
            }
        }
        self.off = s.len;
        return null;
    }
};

/// Write the outline of each hole (`OwnedPolygons`) of the td 21 `e` that a symbol definition
/// holds, after `e`'s own, and return the count. The symbol walk reaches a node through its owner
/// address, and a hole's owner is its td 21, so the walk alone leaves the hole out. A group
/// block walks the stream, where each hole follows its td 21, and writes it already.
fn emitHoleOutlines(w: anytype, ctx: *const DefWalk, e: Edge, owner: u32) !usize {
    var n: usize = 0;
    var it = OwnedPolygons.init(ctx.stream, e);
    while (it.next()) |h| {
        if (try emitNode(w, ctx.stream, h, null, "0", nodeLineweight(ctx.stream, h, ctx.class_record), nodePen(ctx.stream, h, ctx.class_record), ctx.match, ctx.points, ctx.nn, ctx.bbox, ctx.ext, ctx.size_bad, ctx.curve_bad, ctx.gen, ctx.k, ctx.ascent, 0, owner, false)) {
            ctx.written[21] += 1;
            n += 1;
        }
    }
    return n;
}

pub fn freeHoles(gpa: Allocator, holes: *std.ArrayList([]Pt)) void {
    for (holes.items) |q| gpa.free(q);
    holes.deinit(gpa);
}

/// Whether a td 11 node is a component group: the low nibble of its byte `+0x2f` is 2.
/// `drawnDefinitionGroup` describes these groups.
pub fn componentGroup(stream: []const u8, off: usize) bool {
    return off + 0x30 <= stream.len and stream[off + 25] == 11 and stream[off + 0x2f] & 0xf == 2;
}

/// Whether the node at `off` has fill pattern 1, the solid fill. The fill pattern is the `i32`
/// at +0x64 when flag 0x80 at +0x24 is clear. It equals the fill pattern the app reports on 599 of
/// 599 such objects measured. That count includes 2 objects whose class holds 0x80 at +80. Pattern 0
/// draws no fill. A table plug-in measured holds its td 4 top and td 5 rails, with pattern 1,
/// in a class that holds 0xe0 at +80, and the app fills them white.
pub fn solidFill(stream: []const u8, off: usize, classes: *const std.AutoHashMap(u16, usize)) bool {
    return (fillPattern(stream, off, classes) orelse return false) == 1;
}

/// The fill pattern of the node at `off`, as the app reports it. Flag 0x80 at `+0x24` takes it
/// from the `i32` at `+96` of the class record, and the node's own `i32` at `+0x64` holds it
/// otherwise. Null when the node or its class record is short or missing. The class field
/// equals the class fill pattern the app reports on 4 of 4 measured classes: three hold 1 and one holds 0. A
/// td 21 with own pattern 0 and flag 0x80 in a class holding 1 has fill pattern 1 in the app.
pub fn fillPattern(stream: []const u8, off: usize, classes: *const std.AutoHashMap(u16, usize)) ?i32 {
    if (off + 0x68 > stream.len) return null;
    if (std.mem.readInt(u16, stream[off + 0x24 ..][0..2], .little) & 0x80 == 0)
        return std.mem.readInt(i32, stream[off + 0x64 ..][0..4], .little);
    const co = classes.get(std.mem.readInt(u16, stream[off + 0x20 ..][0..2], .little)) orelse return null;
    if (co + 100 > stream.len) return null;
    return std.mem.readInt(i32, stream[co + 96 ..][0..4], .little);
}

/// Whether the td 21 at `e` has a solid white fill and contours, and is itself no contour.
/// `emitWhiteHoles` writes its fill. The app draws such a td 21 measured as a white fill with
/// its two contours open to the layers below. The slots of a drain plug-in are white contours,
/// and each one except the last is followed by another.
fn whiteHoleOwner(stream: []const u8, e: Edge, classes: *const std.AutoHashMap(u16, usize)) bool {
    if (e.td != 21 or holeContour(stream, e) or !solidFill(stream, e.off, classes)) return false;
    const f = nodeFill(stream, e, classes) orelse return false;
    return f.colour == mask_fill and hasHoles(stream, e);
}

/// td66, a hatch definition. A node whose fill pattern
/// `i32` at +0x64 is negative fills with the td 66 node whose ref number, the `u16` at +0x1a,
/// is that pattern negated.
pub const hatch_def_node = 66;

/// One line family of a td 66 node. A level is 60 bytes from +0x58. It holds 7 `f64` in
/// inches: start (y, x), repeat (y, x), offset (y, x) and the dash factor. The last 4 bytes
/// are unread. The `u16` at +0x56 counts the levels. Line `i` of the family
/// passes through `start + i * offset` along `repeat`. Each period of length `|repeat|` draws
/// a dash of `dash * |repeat|` from its start.
const HatchLevel = struct { start: Pt, repeat: Pt, offset: Pt, dash: f64 };

const hatch_level_size = 60;

const hatch_levels_at = 0x58;

/// Bit 0x01 of the `u8` at +0x51 of a td 66 node marks page-unit levels. A hatch measured with
/// the bit clear holds a world length of 33.07087 in, which is 840 mm. Another has it set, and
/// its 0.172 in spacing times layer scale 100 is the 436.9 mm spacing Vectorworks draws.
pub fn hatchPageUnits(stream: []const u8, off: usize) bool {
    return stream[off + 0x51] & 1 != 0;
}

/// The level count of the td 66 node at `off`, or null when the node is too short for it.
pub fn hatchLevelCount(stream: []const u8, off: usize) ?usize {
    if (off + hatch_levels_at > stream.len) return null;
    const size = @as(usize, std.mem.readInt(u32, stream[off..][0..4], .little));
    const n: usize = std.mem.readInt(u16, stream[off + 0x56 ..][0..2], .little);
    if (size < hatch_levels_at + hatch_level_size * n or off + size > stream.len) return null;
    return n;
}

/// Level `i` of the td 66 node at `off`, with every length multiplied by `mm`.
pub fn hatchLevel(stream: []const u8, off: usize, i: usize, mm: f64) HatchLevel {
    const b = off + hatch_levels_at + hatch_level_size * i;
    return .{
        .start = .{ .x = coord(stream, b + 8) * mm, .y = coord(stream, b) * mm },
        .repeat = .{ .x = coord(stream, b + 24) * mm, .y = coord(stream, b + 16) * mm },
        .offset = .{ .x = coord(stream, b + 40) * mm, .y = coord(stream, b + 32) * mm },
        .dash = coord(stream, b + 48),
    };
}

/// The td 66 node offset of the node at `off`, or null when its fill is no hatch.
fn hatchDef(stream: []const u8, tree: *const Tree, off: usize) ?usize {
    if (off + 0x68 > stream.len) return null;
    if (std.mem.readInt(u16, stream[off + 0x24 ..][0..2], .little) & 0x80 != 0) return null;
    return hatchDefOf(tree, std.mem.readInt(i32, stream[off + 0x64 ..][0..4], .little));
}

/// The td 66 node offset that fill pattern `pat` names, or null when it names none.
pub fn hatchDefOf(tree: *const Tree, pat: i32) ?usize {
    if (pat >= 0 or pat < -0xffff) return null;
    const i = tree.by_ref.get(@intCast(-pat)) orelse return null;
    if (tree.td[i] != hatch_def_node) return null;
    return tree.off[i];
}

/// Whether the hatch pattern of the plug-in node at `off`, whose `pluginKey` is `key`, is new
/// to `seen`. The pattern key hashes `key` with the td 66 offset. False for a node without a
/// hatch.
fn newPattern(seen: *std.AutoHashMap(u64, void), stream: []const u8, tree: *const Tree, off: usize, key: u64) !bool {
    const def = hatchDef(stream, tree, off) orelse return false;
    var h = std.hash.Wyhash.init(hatch_def_node);
    h.update(std.mem.asBytes(&key));
    h.update(std.mem.asBytes(&@as(u64, def)));
    return !(try seen.getOrPut(h.final())).found_existing;
}

/// More segments than this for one node make `patternFill` decline the node.
const pattern_segment_cap = 4096;

/// The pieces of one level's lines that lie inside the closed outline `q`, by the even-odd
/// rule. `q[q.len - 1]` equals `q[0]`. Calls `out.segment(a, b)` for each piece. Returns
/// the piece count, or null when the count passes `cap` or the level is degenerate.
/// The level values are raw `f64` from the stream. A non-finite value, a line or dash index
/// at or above `hatch_index_limit`, or more than `cap` lines or dash periods also give null.
fn hatchClip(q: []const Pt, lv: HatchLevel, cap: usize, out: anytype) !?usize {
    for ([_]f64{ lv.start.x, lv.start.y, lv.repeat.x, lv.repeat.y, lv.offset.x, lv.offset.y, lv.dash }) |v| {
        if (!std.math.isFinite(v)) return null;
    }
    for (q) |p| if (!std.math.isFinite(p.x) or !std.math.isFinite(p.y)) return null;
    const len = @sqrt(lv.repeat.x * lv.repeat.x + lv.repeat.y * lv.repeat.y);
    if (!(len > 1e-9) or !(lv.dash > 0)) return null;
    const u = Pt{ .x = lv.repeat.x / len, .y = lv.repeat.y / len };
    const nrm = Pt{ .x = -u.y, .y = u.x };
    const step = lv.offset.x * nrm.x + lv.offset.y * nrm.y;
    if (@abs(step) < 1e-9) return null;
    var lo = std.math.inf(f64);
    var hi = -std.math.inf(f64);
    for (q) |p| {
        const c = (p.x - lv.start.x) * nrm.x + (p.y - lv.start.y) * nrm.y;
        lo = @min(lo, c);
        hi = @max(hi, c);
    }
    const ia = hatchIndex(@ceil(@min(lo / step, hi / step))) orelse return null;
    const ib = hatchIndex(@floor(@max(lo / step, hi / step))) orelse return null;
    if (ib - ia > @as(i64, @intCast(cap))) return null;
    var count: usize = 0;
    var ts: [256]f64 = undefined;
    var i = ia;
    while (i <= ib) : (i += 1) {
        const fi: f64 = @floatFromInt(i);
        const o = Pt{ .x = lv.start.x + fi * lv.offset.x, .y = lv.start.y + fi * lv.offset.y };
        // The crossings of the line `o + t u` with each outline edge, as `t`.
        var nt: usize = 0;
        for (0..q.len - 1) |j| {
            const a = q[j];
            const b = q[j + 1];
            const da = (a.x - o.x) * nrm.x + (a.y - o.y) * nrm.y;
            const db = (b.x - o.x) * nrm.x + (b.y - o.y) * nrm.y;
            // A half-open test counts a vertex on the line once.
            if ((da > 0) == (db > 0)) continue;
            if (nt == ts.len) return null;
            const f = da / (da - db);
            const x = a.x + f * (b.x - a.x);
            const y = a.y + f * (b.y - a.y);
            ts[nt] = (x - o.x) * u.x + (y - o.y) * u.y;
            nt += 1;
        }
        std.mem.sort(f64, ts[0..nt], {}, std.sort.asc(f64));
        var k: usize = 0;
        while (k + 1 < nt) : (k += 2) {
            const t0 = ts[k];
            const t1 = ts[k + 1];
            if (lv.dash >= 1) {
                if (t1 - t0 < 1e-9) continue;
                count += 1;
                if (count > cap) return null;
                try out.segment(.{ .x = o.x + t0 * u.x, .y = o.y + t0 * u.y }, .{ .x = o.x + t1 * u.x, .y = o.y + t1 * u.y });
                continue;
            }
            const dl = lv.dash * len;
            const ka = hatchIndex(@floor(t0 / len)) orelse return null;
            const kb = hatchIndex(@ceil(t1 / len)) orelse return null;
            if (kb - ka > @as(i64, @intCast(cap)) + 1) return null;
            var kp = ka;
            while (kp < kb) : (kp += 1) {
                const p0 = @as(f64, @floatFromInt(kp)) * len;
                const s0 = @max(p0, t0);
                const s1 = @min(p0 + dl, t1);
                if (s1 - s0 < 1e-9) continue;
                count += 1;
                if (count > cap) return null;
                try out.segment(.{ .x = o.x + s0 * u.x, .y = o.y + s0 * u.y }, .{ .x = o.x + s1 * u.x, .y = o.y + s1 * u.y });
            }
        }
    }
    return count;
}

/// `hatchClip` counts lines and dash periods in `i64`. An `f64` index at or above 2^52 has a
/// spacing of 1 or more, so `start + i * offset` no longer moves by one line per step. With a
/// start.x of 1e17 mm, an `f64` index never advances the line, and the loop does not end.
const hatch_index_limit: f64 = 1 << 52;

fn hatchIndex(v: f64) ?i64 {
    if (!(@abs(v) < hatch_index_limit)) return null;
    return @intFromFloat(v);
}

/// Collects segments into a fixed buffer, so `patternFill` writes nothing for a node it
/// declines.
const SegmentBuf = struct {
    items: []Pt,
    n: usize = 0,
    pub fn segment(self: *SegmentBuf, a: Pt, b: Pt) !void {
        if (2 * self.n + 2 > self.items.len) return error.SegmentBufFull;
        self.items[2 * self.n] = a;
        self.items[2 * self.n + 1] = b;
        self.n += 1;
    }
};

/// Writes the hatch lines of a plug-in node whose fill is a td 66 hatch, as LINE entities
/// clipped to `fillOutline`. The lines take the node's layer "0", line weight and pen. Level
/// coordinates are relative to the block origin. A paving block measured is placed at
/// x - y = 15400.80 mm, which is 572.9 mm modulo the 617.83 mm x period of its hatch's 45 degree
/// level, and Vectorworks' diagonals sit at 573.5 mm modulo the period.
fn patternFill(w: anytype, ctx: *const DefWalk, e: Edge, owner: u32) !void {
    const def = hatchDef(ctx.stream, ctx.tree, e.off) orelse return;
    const declined = ctx.pattern_declined orelse return;
    const levels = hatchLevelCount(ctx.stream, def) orelse {
        declined.* += 1;
        return;
    };
    const page = hatchPageUnits(ctx.stream, def);
    if (page and !(ctx.pattern_scale > 0)) {
        declined.* += 1;
        return;
    }
    const q = fillOutline(ctx.stream, e, ctx.k, ctx.mask_points) orelse {
        declined.* += 1;
        return;
    };
    const mm = 25.4 * ctx.k * (if (page) ctx.pattern_scale else 1);
    var segs: [2 * pattern_segment_cap]Pt = undefined;
    var buf = SegmentBuf{ .items = &segs };
    var left: usize = pattern_segment_cap;
    for (0..levels) |i| {
        const got = (hatchClip(q, hatchLevel(ctx.stream, def, i, mm), left, &buf) catch null) orelse {
            declined.* += 1;
            return;
        };
        left -= got;
    }
    const lw = nodeLineweight(ctx.stream, e, ctx.class_record);
    const pen = nodePen(ctx.stream, e, ctx.class_record);
    for (0..buf.n) |i| {
        const a = segs[2 * i];
        const b = segs[2 * i + 1];
        try w.print("0\nLINE\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\n0\n6\nByLayer\n370\n{d}\n", .{ ctx.gen.take(), owner, lw });
        try writePen(w, pen);
        try w.print("100\nAcDbLine\n10\n{d:.6}\n20\n{d:.6}\n30\n0.0\n11\n{d:.6}\n21\n{d:.6}\n31\n0.0\n", .{ a.x, a.y, b.x, b.y });
        try growRec(ctx.bbox, ctx.ext, a.x, a.y);
        try growRec(ctx.bbox, ctx.ext, b.x, b.y);
    }
    if (ctx.pattern_lines) |c| c.* += buf.n;
}

const SegmentList = struct {
    items: std.ArrayList([2]Pt) = .empty,
    pub fn segment(self: *SegmentList, a: Pt, b: Pt) !void {
        try self.items.append(std.testing.allocator, .{ a, b });
    }
};

/// A 10 by 10 square from the origin, closed.
pub const test_square = [_]Pt{ .{ .x = 0, .y = 0 }, .{ .x = 10, .y = 0 }, .{ .x = 10, .y = 10 }, .{ .x = 0, .y = 10 }, .{ .x = 0, .y = 0 } };

test "hatchClip: a continuous 45 degree family in a square" {
    var out = SegmentList{};
    defer out.items.deinit(std.testing.allocator);
    // Spacing sqrt(2) along the normal, so the lines are x - y = 2 j.
    const lv = HatchLevel{ .start = .{ .x = 0, .y = 0 }, .repeat = .{ .x = 1, .y = 1 }, .offset = .{ .x = 1, .y = -1 }, .dash = 1 };
    const n = (try hatchClip(&test_square, lv, 100, &out)).?;
    // x - y = -8 .. 8 in steps of 2. The lines through the corners (0,10) and (10,0) have zero length.
    try std.testing.expectEqual(@as(usize, 9), n);
    for (out.items.items) |sg| {
        try std.testing.expectApproxEqAbs(sg[0].x - sg[0].y, sg[1].x - sg[1].y, 1e-9);
        const d = sg[0].x - sg[0].y;
        try std.testing.expectApproxEqAbs(@round(d / 2) * 2, d, 1e-9);
        for (sg) |p| {
            try std.testing.expect(p.x >= -1e-9 and p.x <= 10 + 1e-9 and p.y >= -1e-9 and p.y <= 10 + 1e-9);
        }
    }
}

test "hatchClip: a dashed horizontal family keeps the dash phase from the start point" {
    var out = SegmentList{};
    defer out.items.deinit(std.testing.allocator);
    // Lines y = 1 + 4 j. Each 4 mm period from x = 1 draws 1 mm.
    const lv = HatchLevel{ .start = .{ .x = 1, .y = 1 }, .repeat = .{ .x = 4, .y = 0 }, .offset = .{ .x = 0, .y = 4 }, .dash = 0.25 };
    const n = (try hatchClip(&test_square, lv, 100, &out)).?;
    // 3 lines (y = 1, 5, 9) with dashes at x 1..2, 5..6 and 9..10.
    try std.testing.expectEqual(@as(usize, 9), n);
    for (out.items.items) |sg| {
        try std.testing.expectApproxEqAbs(@as(f64, 1), sg[1].x - sg[0].x, 1e-9);
        try std.testing.expectApproxEqAbs(@as(f64, 1), @mod(sg[0].x, 4), 1e-9);
    }
}

test "hatchClip: even-odd clipping of a square with a notch" {
    var out = SegmentList{};
    defer out.items.deinit(std.testing.allocator);
    // A U shape. The line y = 5 crosses the notch x 4..6, so it splits in two.
    const u = [_]Pt{ .{ .x = 0, .y = 0 }, .{ .x = 10, .y = 0 }, .{ .x = 10, .y = 10 }, .{ .x = 6, .y = 10 }, .{ .x = 6, .y = 2 }, .{ .x = 4, .y = 2 }, .{ .x = 4, .y = 10 }, .{ .x = 0, .y = 10 }, .{ .x = 0, .y = 0 } };
    const lv = HatchLevel{ .start = .{ .x = 0, .y = 5 }, .repeat = .{ .x = 1, .y = 0 }, .offset = .{ .x = 0, .y = 20 }, .dash = 1 };
    try std.testing.expectEqual(@as(?usize, 2), try hatchClip(&u, lv, 100, &out));
    try std.testing.expectApproxEqAbs(@as(f64, 4), out.items.items[0][1].x, 1e-9);
    try std.testing.expectApproxEqAbs(@as(f64, 6), out.items.items[1][0].x, 1e-9);
}

test "hatchClip: mutations return null for a zero repeat, a zero offset, a zero dash and the cap" {
    var out = SegmentList{};
    defer out.items.deinit(std.testing.allocator);
    const ok = HatchLevel{ .start = .{ .x = 0, .y = 0 }, .repeat = .{ .x = 1, .y = 1 }, .offset = .{ .x = 1, .y = -1 }, .dash = 1 };
    var lv = ok;
    lv.repeat = .{ .x = 0, .y = 0 };
    try std.testing.expectEqual(@as(?usize, null), try hatchClip(&test_square, lv, 100, &out));
    lv = ok;
    // An offset along the line direction gives no next line.
    lv.offset = .{ .x = 2, .y = 2 };
    try std.testing.expectEqual(@as(?usize, null), try hatchClip(&test_square, lv, 100, &out));
    lv = ok;
    lv.dash = 0;
    try std.testing.expectEqual(@as(?usize, null), try hatchClip(&test_square, lv, 100, &out));
    try std.testing.expectEqual(@as(?usize, null), try hatchClip(&test_square, ok, 8, &out));
    try std.testing.expectEqual(@as(usize, 0), out.items.items.len);
}

test "hatchClip: a huge start, a non-finite field or a far dash phase returns null" {
    var out = SegmentList{};
    defer out.items.deinit(std.testing.allocator);
    // A level whose start is 1e17 mm. Line indices near 1e17 keep an `f64` counter at one value.
    const huge = HatchLevel{ .start = .{ .x = 1e17, .y = 0 }, .repeat = .{ .x = 0, .y = 1 }, .offset = .{ .x = -1, .y = 0 }, .dash = 1 };
    try std.testing.expectEqual(@as(?usize, null), try hatchClip(&test_square, huge, 4096, &out));
    // Lines at x = 0..10 and t near 1e17 give dash period indices above 2^52.
    const far = HatchLevel{ .start = .{ .x = 0, .y = -1e17 }, .repeat = .{ .x = 0, .y = 1 }, .offset = .{ .x = 1, .y = 0 }, .dash = 0.5 };
    try std.testing.expectEqual(@as(?usize, null), try hatchClip(&test_square, far, 4096, &out));
    // A 1e-6 mm period gives 1e7 periods per line. A 1e-18 mm dash gives no piece in any of
    // them, so the piece count stays below `cap`.
    var fine = far;
    fine.start.y = 0;
    fine.repeat.y = 1e-6;
    fine.dash = 1e-12;
    try std.testing.expectEqual(@as(?usize, null), try hatchClip(&test_square, fine, 4096, &out));
    const ok = HatchLevel{ .start = .{ .x = 0, .y = 0 }, .repeat = .{ .x = 0, .y = 1 }, .offset = .{ .x = 1, .y = 0 }, .dash = 0.5 };
    for ([_]f64{ std.math.inf(f64), -std.math.inf(f64), std.math.nan(f64) }) |v| {
        for (0..7) |f| {
            var lv = ok;
            switch (f) {
                0 => lv.start.x = v,
                1 => lv.start.y = v,
                2 => lv.repeat.x = v,
                3 => lv.repeat.y = v,
                4 => lv.offset.x = v,
                5 => lv.offset.y = v,
                else => lv.dash = v,
            }
            try std.testing.expectEqual(@as(?usize, null), try hatchClip(&test_square, lv, 4096, &out));
        }
        // A non-finite y on the first vertex passes the index checks. The crossings then hold
        // the value.
        for ([_]usize{ 0, 2 }) |k| {
            var q = test_square;
            q[k].y = v;
            try std.testing.expectEqual(@as(?usize, null), try hatchClip(&q, ok, 4096, &out));
        }
    }
    try std.testing.expectEqual(@as(usize, 0), out.items.items.len);
    // Mutation: the same level with finite values gives 10 lines of 10 dashes each.
    try std.testing.expectEqual(@as(?usize, 100), try hatchClip(&test_square, ok, 4096, &out));
}

test "hatchLevel: reads (y, x) pairs in inches and the page-unit bit" {
    var node = [_]u8{0} ** (hatch_levels_at + hatch_level_size);
    std.mem.writeInt(u32, node[0..4], node.len, .little);
    std.mem.writeInt(u16, node[0x56..][0..2], 1, .little);
    node[0x51] = 0x09;
    const vals = [_]f64{ 1, 2, 0.7071, 0.5, 0.12162, -0.25, 0.5 };
    for (vals, 0..) |v, i| std.mem.writeInt(u64, node[hatch_levels_at + 8 * i ..][0..8], @bitCast(v), .little);
    try std.testing.expect(hatchPageUnits(&node, 0));
    try std.testing.expectEqual(@as(?usize, 1), hatchLevelCount(&node, 0));
    const lv = hatchLevel(&node, 0, 0, 2540);
    try std.testing.expectApproxEqAbs(@as(f64, 5080), lv.start.x, 1e-9);
    try std.testing.expectApproxEqAbs(@as(f64, 2540), lv.start.y, 1e-9);
    try std.testing.expectApproxEqAbs(@as(f64, 1270), lv.repeat.x, 1e-9);
    try std.testing.expectApproxEqAbs(@as(f64, -635), lv.offset.x, 1e-9);
    try std.testing.expectApproxEqAbs(@as(f64, 0.5), lv.dash, 1e-12);
    // Mutation: a level count past the node size.
    std.mem.writeInt(u16, node[0x56..][0..2], 2, .little);
    try std.testing.expectEqual(@as(?usize, null), hatchLevelCount(&node, 0));
    node[0x51] = 0x0c;
    try std.testing.expect(!hatchPageUnits(&node, 0));
}

/// A synthetic 148-byte td 66 hatch definition, ref 908: page units (bit 0x01 of +0x51) and one
/// level at +0x58 of vertical lines 0.033465 in apart, with a dash factor of 1. Every byte the
/// readers do not use is 0.
pub const test_ref908 = "94000000000000000000000000000000000000000000000000428c0300000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000100000000010000000000000000000000000000000000000000000000f03f00000000000000000000000000000000350c1f115322a1bf000000000000f03f00000000";

test "hatchLevel: hatch ref 908 gives vertical joints 85 mm apart on a 1:100 layer" {
    var node: [test_ref908.len / 2]u8 = undefined;
    _ = try std.fmt.hexToBytes(&node, test_ref908);
    try std.testing.expect(hatchPageUnits(&node, 0));
    try std.testing.expectEqual(@as(?usize, 1), hatchLevelCount(&node, 0));
    // `patternFill` multiplies page units by 25.4 mm and the layer scale 100.
    const lv = hatchLevel(&node, 0, 0, 2540);
    try std.testing.expectApproxEqAbs(@as(f64, 0), lv.repeat.x, 1e-9);
    try std.testing.expectApproxEqAbs(@as(f64, 2540), lv.repeat.y, 1e-9);
    try std.testing.expectApproxEqAbs(@as(f64, -85.0), lv.offset.x, 0.01);
    try std.testing.expectApproxEqAbs(@as(f64, 1), lv.dash, 1e-12);
    // Vectorworks draws the band joints at 84.84 mm and this exporter at 84.72 mm.
    // A box from x 10 to 1010 holds the lines x = 85.0011 j for j 11 down to 1, from the
    // start point at 0. The offset is -85.0011 mm, so the walk runs from x 935 to x 85.
    const box = [_]Pt{ .{ .x = 10, .y = 0 }, .{ .x = 1010, .y = 0 }, .{ .x = 1010, .y = 300 }, .{ .x = 10, .y = 300 }, .{ .x = 10, .y = 0 } };
    var out = SegmentList{};
    defer out.items.deinit(std.testing.allocator);
    try std.testing.expectEqual(@as(?usize, 11), try hatchClip(&box, lv, 100, &out));
    for (out.items.items, 0..) |sg, j| {
        try std.testing.expectApproxEqAbs(sg[0].x, sg[1].x, 1e-9);
        try std.testing.expectApproxEqAbs(@as(f64, 300), @abs(sg[1].y - sg[0].y), 1e-6);
        try std.testing.expectApproxEqAbs(85.0011 * @as(f64, @floatFromInt(11 - j)), sg[0].x, 0.01);
    }
}

test "newPattern: a hatch is new once per plug-in key and td 66 node" {
    const gpa = std.testing.allocator;
    // Nodes 0 to 2 are td 5 at 0x000, 0x080 and 0x100 with fills -908, -1580 and 1. Nodes 3
    // and 4 are td 66 refs 908 and 1580 at 0x180 and 0x200.
    var stream = [_]u8{0} ** 0x280;
    const pats = [_]i32{ -908, -1580, 1 };
    for (pats, 0..) |p, i| std.mem.writeInt(i32, stream[0x80 * i + 0x64 ..][0..4], p, .little);
    var off = [_]usize{ 0, 0x80, 0x100, 0x180, 0x200 };
    var td = [_]u8{ 5, 5, 5, hatch_def_node, hatch_def_node };
    var links = [_]u32{Tree.no_node} ** 5;
    var tree = Tree{ .off = &off, .td = &td, .parent = &links, .first_child = &links, .next_sibling = &links };
    defer tree.by_ref.deinit(gpa);
    try tree.by_ref.put(gpa, 908, 3);
    try tree.by_ref.put(gpa, 1580, 4);
    var seen = std.AutoHashMap(u64, void).init(gpa);
    defer seen.deinit();
    try std.testing.expect(try newPattern(&seen, &stream, &tree, 0, 7));
    try std.testing.expect(!try newPattern(&seen, &stream, &tree, 0, 7));
    try std.testing.expect(try newPattern(&seen, &stream, &tree, 0x80, 7));
    try std.testing.expect(try newPattern(&seen, &stream, &tree, 0, 8));
    // A solid fill has no hatch.
    try std.testing.expect(!try newPattern(&seen, &stream, &tree, 0x100, 9));
    // Mutation: bit 0x80 of the `u16` at +0x24 makes `hatchDef` decline the node.
    stream[0x24] = 0x80;
    try std.testing.expect(!try newPattern(&seen, &stream, &tree, 0, 10));
    // Mutation: a ref that names a td 5 node is no hatch.
    try tree.by_ref.put(gpa, 908, 2);
    stream[0x24] = 0;
    try std.testing.expect(!try newPattern(&seen, &stream, &tree, 0, 11));
}

/// Whether the node at tree index `i` is the top view component group of a plug-in. It is a
/// `componentGroup` with a 156-byte td 76 child tagged `TDMD` at +80 and `paws` at +86 whose
/// `f64` at +136 is above 0. The `f64` at +120, +128 and +136 is (0, 0, 1) on these groups
/// and (0, 0, -1) on the other component groups with the record. Byte +147 is 8 on every
/// group with (0, 0, 1) measured.
///
/// Table plug-ins hold one each. In one it holds two chairs of td 21 and td 2 with an octagon
/// seat at x -569..-40 and the td 4 top. The app's Top/Plan view draws the plug-in's td 5 rails
/// and bars at y 203..223 and x -533..-457, and no octagon. A door plug-in holds one with 124 2D
/// nodes and a (0, 0, -1) group with the same 124 nodes, which `pluginKey` matches.
fn topViewGroup(tree: *const Tree, stream: []const u8, i: u32) bool {
    if (!componentGroup(stream, tree.off[i])) return false;
    var it = tree.children(i);
    while (it.next_()) |ci| {
        const o = tree.off[ci];
        if (tree.td[ci] != 76 or o + 156 > stream.len or std.mem.readInt(u32, stream[o..][0..4], .little) != 156) continue;
        if (!std.mem.eql(u8, stream[o + 80 ..][0..4], "TDMD") or !std.mem.eql(u8, stream[o + 86 ..][0..4], "paws")) continue;
        if (coord(stream, o + 136) > 0) return true;
    }
    return false;
}

/// Whether the plug-in at `root` holds a 2D node outside its component groups, its solids,
/// its instances and its nested plug-ins. A node of a hidden class counts (`Tree.all`).
pub fn pluginDraws2d(tree: *const Tree, stream: []const u8, root: u32) bool {
    var it = tree.walkAll(root);
    while (it.next_()) |ci| {
        if (componentGroup(stream, tree.off[ci])) {
            it.skip();
            continue;
        }
        switch (tree.td[ci]) {
            2, 3, 4, 5, 6, 8, 10, 13, 14, 21, 22 => return true,
            15, 86, 24, 25, 34, 38, 40, 84, 95, 111, 113 => it.skip(),
            else => {},
        }
    }
    return false;
}

/// Whether the plug-in at `root` omits its data groups in Top/Plan, as `pluginDataGroup` finds
/// them. `pluginOmits3dOnly` holds for it, and it holds an instance of a definition for which
/// `definitionThreeDOnly` holds.
///
/// A foliage plug-in measured holds 3 data groups and 3000 instances of a 3D-only symbol. Its
/// `gles` component group holds a td5 box at local y -76.2..3776.676 and a copy of the td5
/// strip. Its `gorp` group holds the same box. Its `gtap` group holds a 15-vertex open td21 at
/// y = 0 from x = 4572 to 8229.6. The app's view 2 image draws only the strip, which is also a
/// direct child. It is the one plug-in measured that meets this test, among 170 `gtap` and 281
/// `gorp` groups under plug-ins in its document. The other plug-ins in symbol definitions keep
/// their groups, because no app image measures them.
fn pluginOmitsData(tree: *const Tree, stream: []const u8, root: u32) bool {
    if (!pluginOmits3dOnly(tree, stream, root)) return false;
    var it = tree.walkAll(root);
    while (it.next_()) |ci| {
        switch (tree.td[ci]) {
            15 => {
                it.skip();
                const o = tree.off[ci];
                if (o + 146 > stream.len) continue;
                const di = tree.by_ref.get(std.mem.readInt(u32, stream[o + 142 ..][0..4], .little)) orelse continue;
                if (definitionDraws3dOnly(tree, tree.off[di])) return true;
            },
            86 => it.skip(),
            else => {},
        }
    }
    return false;
}

/// Whether plug-in `i` holds a td86 as a direct child. No mode writes a group (td11) of such a
/// plug-in: Vectorworks writes the inner plug-in and none of the groups. In rosetta
/// building.site_model.points, Site Model td86 197842 draws its boundary td5 212368 in group
/// 211491 (`+0x2f` 0x22) and the same boundary as td21 225073 in group 224785 (`+0x2f` 0x21).
/// Its inner td86 225601 draws the boundary as td5 228013. The reference block 'Site Model
/// (2D)' holds only the ATTDEFs and the INSERT of the inner plug-in. A plant plug-in holds an
/// Image Prop plug-in and, in a group, a second Image Prop, mostly with another box and faces;
/// the reference (3D) block inserts one Image Prop, whose block holds the inner plug-in's faces.
fn holdsPlugin(tree: *const Tree, i: u32) bool {
    var it = tree.children(i);
    while (it.next_()) |ci| if (tree.td[ci] == parametric_node) return true;
    return false;
}

/// Whether the node at tree index `i` is a data group of a plug-in: a component group, where
/// the low nibble of `+0x2f` is 2, or a group with an 84-byte td76 child whose 4 bytes at +80
/// are `gtap` or `gorp`.
fn pluginDataGroup(tree: *const Tree, stream: []const u8, i: u32) bool {
    if (tree.td[i] != 11) return false;
    const off = tree.off[i];
    if (off + 0x30 > stream.len) return false;
    if (stream[off + 0x2f] & 0xf == 2) return true;
    var it = tree.children(i);
    while (it.next_()) |ci| {
        const o = tree.off[ci];
        if (tree.td[ci] != 76 or o + 84 > stream.len or std.mem.readInt(u32, stream[o..][0..4], .little) != 84) continue;
        const tag = stream[o + 80 ..][0..4];
        if (std.mem.eql(u8, tag, "gtap") or std.mem.eql(u8, tag, "gorp")) return true;
    }
    return false;
}

/// Whether symbol block `bi` has a definition that the export writes nothing from, by the rule
/// `Complete.instance` applies before `emptyTarget`: its kind and its `draws` bits 4 and 16 are 0.
/// False without `ctx.draws`, which is empty only in a test walk with no `Complete`.
fn emptyDefinition(ctx: *const DefWalk, bi: usize) bool {
    const off = ctx.def_offs.get(ctx.blocks[bi].addr) orelse return false;
    const di = ctx.tree.by_off.get(off) orelse return false;
    if (di >= ctx.draws.len) return false;
    return containerKind(ctx.tree, di) | (ctx.draws[di] & 3) == 0 and ctx.draws[di] & 20 == 0;
}

/// Take out of `buf[0..end]` each symbol block of `blocks` that wrote nothing and that no INSERT
/// names, and mark it `inlined` so no BLOCK_RECORD names it either. Returns the new end and the
/// blocks taken out. A plug-in can hold instances of a symbol whose definition draws nothing;
/// it writes no INSERT for them, and the reference writes no block for the symbol. Every INSERT
/// of a plan block counts in its `placed`, and the count is final once `writeBlockBodies` has
/// written the bodies: the complete walk names its own blocks.
fn dropEmptySymbols(blocks: []BlockDef, buf: []u8, end: usize) struct { end: usize, n: usize } {
    var out: usize = 0;
    var at: usize = 0;
    var n: usize = 0;
    for (blocks) |*b| {
        if (b.inlined or b.placed != 0 or b.entities != 0 or b.attdefs != 0 or b.container or b.parametric or b.leader != null) continue;
        if (b.text_hi <= b.text_lo or b.text_lo < at or b.text_hi > end) continue;
        std.mem.copyForwards(u8, buf[out..], buf[at..b.text_lo]);
        out += b.text_lo - at;
        at = b.text_hi;
        b.inlined = true;
        n += 1;
    }
    if (n == 0) return .{ .end = end, .n = 0 };
    std.mem.copyForwards(u8, buf[out..], buf[at..end]);
    return .{ .end = out + end - at, .n = n };
}

test "dropEmptySymbols: an empty symbol block that nothing places goes, with its text" {
    var buf = "[A][B][C][D]".*;
    var blocks = [_]BlockDef{
        .{ .addr = 1, .placed = 1, .text_lo = 0, .text_hi = 3 }, // placed: stays
        .{ .addr = 2, .text_lo = 3, .text_hi = 6 }, // empty and unplaced: goes
        .{ .addr = 3, .entities = 2, .text_lo = 6, .text_hi = 9 }, // draws: stays
        .{ .addr = 4, .parametric = true, .text_lo = 9, .text_hi = 12 }, // a plug-in: stays
    };
    const d = dropEmptySymbols(&blocks, &buf, buf.len);
    try std.testing.expectEqual(@as(usize, 1), d.n);
    try std.testing.expectEqualStrings("[A][C][D]", buf[0..d.end]);
    try std.testing.expect(blocks[1].inlined and !blocks[0].inlined and !blocks[2].inlined and !blocks[3].inlined);
    blocks[1].inlined = false;
    blocks[1].attdefs = 2; // holds ATTDEFs: stays
    var buf2 = "[A][B][C][D]".*;
    try std.testing.expectEqual(@as(usize, 0), dropEmptySymbols(&blocks, &buf2, buf2.len).n);
}

/// Write the end markers of line or arc `e` in a block body, in page units scaled by the scale
/// every design layer shares (`DefWalk.pattern_scale`): a symbol block has no layer of its own,
/// and nothing is drawn when the layers differ. A plug-in block sits on one layer, so when the
/// design layers differ (`pattern_scale == 0`) it takes its own layer's scale.
fn blockMarkers(w: anytype, ctx: *const DefWalk, e: Edge, owner: u32) !usize {
    if (e.td != 2 and e.td != 6) return 0;
    const ms = endMarkers(ctx.stream, ctx.tree, e.off) orelse return 0;
    const scale = if (ctx.pattern_scale > 0) ctx.pattern_scale else blk: {
        const i = ctx.tree.by_off.get(e.off) orelse break :blk 0;
        var p = ctx.tree.parent[i];
        while (p != Tree.no_node) : (p = ctx.tree.parent[p]) {
            if (ctx.tree.td[p] == 16) break :blk 0;
            if (ctx.tree.td[p] == 31) {
                const lo = ctx.tree.off[p];
                break :blk if (findLayerName(ctx.stream, lo, std.mem.readInt(u32, ctx.stream[lo..][0..4], .little))) |ln| ln.scale else 0;
            }
        }
        break :blk 0;
    };
    return writeEndMarkers(w, ctx.stream, e, ms, "0", nodeLineweight(ctx.stream, e, ctx.class_record), nodePen(ctx.stream, e, ctx.class_record), ctx.match, ctx.k, scale, .{ .v = 0 }, ctx.gen, ctx.nn, owner);
}

/// A key for the ATTRIBs of the instance at stream offset `inst` of definition `def` in the
/// block of tree node `root`: equal keys mean the same definition in the same block, the same
/// instance bytes past +104 (placement, scale, plane and definition) and record nodes with the
/// same bytes past their headers, so the same tags and values. A plug-in that holds each
/// instance twice, directly and in a group, holds the two copies with equal bytes there, so
/// they share a key; distinct instances differ in placement. Two instances at one placement
/// with equal records also share a key, and nothing in them tells them apart.
fn recordsKey(stream: []const u8, tree: *const Tree, root: u32, def: u32, inst: usize, recs: []const u32) u64 {
    var h = std.hash.Wyhash.init(0);
    h.update(std.mem.asBytes(&root));
    h.update(std.mem.asBytes(&def));
    const inst_end = @min(inst + std.mem.readInt(u32, stream[inst..][0..4], .little), stream.len);
    h.update(stream[@min(inst + 104, inst_end)..inst_end]);
    for (recs) |j| {
        const o = tree.off[j];
        const size: usize = std.mem.readInt(u32, stream[o..][0..4], .little);
        const end = @min(o + size, stream.len);
        const body = if (end > o + 80) stream[o + 80 .. end] else stream[0..0];
        h.update(std.mem.asBytes(&body.len));
        h.update(body);
    }
    return h.final();
}

/// Note the ATTRIBs of the instance at `inst`, with records `recs`, of definition `def` in the
/// block of `root` in `ctx.attrib_keys`, for `Complete.insert`.
fn noteAttribKey(ctx: *const DefWalk, root: ?u32, def: ?u32, inst: usize, recs: []const u32) !void {
    const m = ctx.attrib_keys orelse return;
    const r = root orelse return;
    const d = def orelse return;
    try m.put(ctx.gpa, recordsKey(ctx.stream, ctx.tree, r, d, inst, recs), {});
}

/// Why a 3D-only definition wrote nothing, counted once per definition by its first cause.
pub const PlanDecline = enum {
    /// A `42` lattice or 3D polygon (td25) whose counts disagree with its size or the stream.
    bad_size,
    no_lattice,
    not_two_rows,
    not_prism,
    nonfinite,
    degenerate,
    /// A CSG tree (td84) beside an extrusion or another solid in one definition.
    csg,
    /// A CSG tree (td84) whose cached wireframe `readCsgWire` refuses.
    csg_wire,
    /// A sweep (td34), multi-extrude, mesh, solid or NURBS node.
    other_solid,
    /// A solid below a node other than a group of the definition. `groupSolids` collects the
    /// direct solids and the solids inside groups.
    nested_solid,
    /// An instance whose matrix moves z into plan, in a definition that holds a solid other
    /// than a 3D polygon (td25).
    tilted_instance,
    /// An instance matrix with a NaN or infinite entry.
    nonfinite_matrix,
    /// An instance translation, times the unit factor or projected on the OCS axes, with a NaN
    /// or infinite component.
    nonfinite_translation,
    /// An instance matrix with an axis shorter than 1e-9 of its longest.
    singular,
    /// An instance matrix whose rows are not mutually perpendicular. See `decomposeFull`.
    shear,
};

/// How `emitDefinition` draws a symbol definition's solids.
pub const PlanMode = enum {
    /// The definition is not 3D-only. Its 2D walk is unchanged.
    none,
    /// Every instance keeps plan and every solid projects: `emitPlanSolid` writes the plan.
    plan,
    /// The definition holds only 3D polygons (td25) and an instance is tilted. Each is a 3D
    /// POLYLINE of its native points, and each instance is an INSERT with the extrusion normal
    /// of its full matrix (`writeInsertFull`).
    full,
    /// The definition's solids are CSG trees (td84) whose cached wireframes `readCsgWire` reads,
    /// and 3D polygons (td25). Each wireframe polyline is a 3D POLYLINE in the definition frame, and
    /// every instance is placed as on the `full` path. The qPolys are left out. In one
    /// definition measured, the one qPoly is a 2-point segment at x = 0, and written with the
    /// wireframes it puts 95 pixels of ink farther than 1 px from the app's plan image. Without it
    /// the count is 0.
    wire,
    /// A 3D-only definition that writes no solid. `PlanStats.declined` counts the cause.
    declined,
};

/// Whether an instance matrix keeps plan: its z row and z column are (0, 0, s) to 1e-9, with
/// |s| above 1e-9. `writeInsertPlaced` writes a z rotation and three scales, which is exact for
/// such a matrix up to the sign of s. `instancePlacement` puts an instance's z scale in s.
pub fn keepsPlan(m: [9]f64) bool {
    const tol = 1e-9;
    return @abs(m[2]) <= tol and @abs(m[5]) <= tol and @abs(m[6]) <= tol and @abs(m[7]) <= tol and
        @abs(m[8]) > tol;
}

/// The plan path of the symbol definition at `off`, with the cause of a decline in `why`.
///
/// Every solid that `definitionThreeDOnly` finds must be a direct child or sit inside groups of
/// the definition (`groupSolids`), and every one must project, or the definition writes
/// nothing. A td24 inside a nib-1 group of a 3D-only definition projects too. A definition
/// measured holds 3 td84 CSG trees and one td25 qPoly, and the qPoly alone is a 2-point segment
/// that the app's plan image does not show.
///
/// An instance that keeps plan leaves the definition on the `plan` path. A tilted instance
/// selects the `full` path when every solid is a 3D polygon (td25) and every instance matrix
/// decomposes in `decomposeFull`. All 3000 instances of one definition measured are tilted,
/// orthonormal to 1.5e-16 with determinant +1, and its one solid is a 4-point qPoly at z = 0.
///
/// A definition whose solids are CSG trees and qPolys selects the `wire` path when every
/// CSG tree's cached wireframe reads, tilted instance or not. One refused wireframe declines
/// the whole definition. On two definitions measured, with 3 CSG trees and 1, the wireframes
/// match the app's plan images at 1 px.
fn definitionPlanMode(gpa: Allocator, tree: *const Tree, stream: []const u8, off: usize, k: f64, why: *PlanDecline) !PlanMode {
    if (!definitionThreeDOnly(tree, off)) return .none;
    const root = tree.by_off.get(off) orelse return .none;
    if (off + 0x1c > stream.len) {
        why.* = .bad_size;
        return .declined;
    }
    const ref = std.mem.readInt(u16, stream[off + 0x1a ..][0..2], .little);
    var tilted = false;
    for (tree.td, tree.off) |t, o| {
        if (t != 15 or o + 222 > stream.len) continue;
        if (std.mem.readInt(u32, stream[o + 142 ..][0..4], .little) != ref) continue;
        var invalid: usize = 0;
        const p = instancePlacement(stream, o, k, &invalid);
        if (keepsPlan(p.m)) continue;
        const tr = [3]f64{ k * p.t[0], k * p.t[1], k * p.t[2] };
        _ = decomposeFull(p.m, tr, why) orelse return .declined;
        tilted = true;
    }
    // The solids anywhere under the definition, with component groups skipped as
    // `definitionThreeDOnly` skips them, against the ones `groupSolids` finds. A plug-in
    // draws its solids in its own block.
    var all: usize = 0;
    var it = tree.walkAll(root);
    while (it.next_()) |ci| {
        const t = tree.td[ci];
        if (t == 11 and tree.off[ci] + 0x30 <= stream.len and stream[tree.off[ci] + 0x2f] & 0xf == 2) {
            it.skip();
            continue;
        }
        switch (t) {
            24, 25, 34, 38, 40, 84, 95, 111, 113 => {
                it.skip();
                all += 1;
            },
            parametric_node => it.skip(),
            else => {},
        }
    }
    var g = PlanGeom{};
    defer g.deinit(gpa);
    var found: usize = 0;
    var qpoly_only = true;
    var csgs: usize = 0;
    var solids = std.ArrayList(u32).empty;
    defer solids.deinit(gpa);
    try groupSolids(gpa, tree, stream, root, &solids, 0, .all);
    for (solids.items) |ci| {
        const t = tree.td[ci];
        const ok = switch (t) {
            extrude_node => try projectExtrusion(gpa, &g, stream, tree, tree.off[ci], k, why) != 0,
            25 => try projectQPoly(gpa, &g, stream, tree.off[ci], k, why),
            csg_tree_node => blk: {
                var wd: WireDecline = undefined;
                var wire = try readCsgWire(gpa, stream, tree, tree.off[ci], k, &wd) orelse {
                    why.* = .csg_wire;
                    break :blk false;
                };
                wire.deinit(gpa);
                csgs += 1;
                break :blk true;
            },
            34, 38, 40, 95, 111, 113 => blk: {
                why.* = .other_solid;
                break :blk false;
            },
            else => unreachable,
        };
        if (!ok) return .declined;
        found += 1;
        if (t != 25 and t != csg_tree_node) qpoly_only = false;
    }
    if (found != all) {
        why.* = .nested_solid;
        return .declined;
    }
    if (csgs != 0) {
        if (!qpoly_only) {
            why.* = .csg;
            return .declined;
        }
        return .wire;
    }
    if (!tilted) return .plan;
    if (!qpoly_only) {
        why.* = .tilted_instance;
        return .declined;
    }
    return .full;
}

/// Which child links `groupSolids` reads.
const View = enum { all, linked };

/// Append to `out`, in tree order, each solid and 3D polygon (td25) among the children of `parent`
/// and inside its groups that `componentGroup` rejects. A group places its children at the
/// identity, as `emitContainerDefinition` places a group block, so each solid keeps its own
/// coordinates in the definition frame. Groups deeper than 16 levels are left out. `view`
/// selects `Tree.all` for a decision and `Tree.children` for the geometry that is written.
fn groupSolids(gpa: Allocator, tree: *const Tree, stream: []const u8, parent: u32, out: *std.ArrayList(u32), depth: u8, view: View) !void {
    var it = if (view == .all) tree.all(parent) else tree.children(parent);
    while (it.next_()) |ci| switch (tree.td[ci]) {
        24, 25, 34, 38, 40, 84, 95, 111, 113 => try out.append(gpa, ci),
        11 => if (depth < 16 and !componentGroup(stream, tree.off[ci])) try groupSolids(gpa, tree, stream, ci, out, depth + 1, view),
        else => {},
    };
}

/// Set `plan_mode` on every symbol definition block not yet checked, and count the declines.
pub fn assignPlanModes(gpa: Allocator, blocks: []BlockDef, def_offs: *const std.AutoHashMap(u64, usize), tree: *const Tree, stream: []const u8, k: f64, plan: *PlanStats) !void {
    for (blocks) |*b| {
        if (b.plan_checked) continue;
        b.plan_checked = true;
        if (b.container or b.parametric) continue;
        const off = def_offs.get(b.addr) orelse continue;
        var why: PlanDecline = .other_solid;
        b.three_d_only = definitionDraws3dOnly(tree, off);
        b.plan_mode = try definitionPlanMode(gpa, tree, stream, off, k, &why);
        if (b.plan_mode == .declined) plan.declined[@intFromEnum(why)] += 1;
    }
}

/// Whether the symbol definition or plug-in at `off` draws through symbol instances alone, and
/// each instance names a definition on the `full` or `wire` path or another such parent. The
/// walk skips component groups as `definitionThreeDOnly` does. A 2D node, a solid or a nested
/// plug-in makes the answer false, and so does a definition with no instance. `memo` holds the
/// answer per definition offset, and `modes` holds `definitionPlanMode` per definition offset.
///
/// `writeInsertPlaced` writes a z rotation and two scales. A full child under a tilted parent
/// written that way lands off its point in Vectorworks by up to 9.634 mm in a synthetic case.
/// A parent with 2D content keeps that path,
/// because no app image measures how Top/Plan draws such a parent tilted.
fn holdsFullOnly(gpa: Allocator, tree: *const Tree, stream: []const u8, off: usize, ref_off: usize, ref_entries: usize, def_offs: *const std.AutoHashMap(u64, usize), k: f64, memo: *std.AutoHashMap(usize, bool), modes: *std.AutoHashMap(usize, PlanMode), depth: u8) !bool {
    if (memo.get(off)) |v| return v;
    // A cycle reads its own entry as false.
    try memo.put(off, false);
    if (depth > 16) return false;
    const root = tree.by_off.get(off) orelse return false;
    var any = false;
    var stack = std.ArrayList(u32).empty;
    defer stack.deinit(gpa);
    try stack.append(gpa, root);
    while (stack.pop()) |top| {
        var it = tree.children(top);
        while (it.next_()) |ci| {
            const t = tree.td[ci];
            if (t == 11 and tree.off[ci] + 0x30 <= stream.len and stream[tree.off[ci] + 0x2f] & 0xf == 2) continue;
            switch (t) {
                2, 3, 4, 5, 6, 8, 10, 13, 14, 21, 22, 24, 25, 34, 38, 40, 84, 86, 95, 111, 113 => return false,
                15 => {
                    const da = symbolDefAddr(stream, ref_off, ref_entries, tree.off[ci]) orelse return false;
                    const doff = def_offs.get(da) orelse return false;
                    const mode = modes.get(doff) orelse m: {
                        var why: PlanDecline = .other_solid;
                        const m = try definitionPlanMode(gpa, tree, stream, doff, k, &why);
                        try modes.put(doff, m);
                        break :m m;
                    };
                    if (mode != .full and mode != .wire and
                        !try holdsFullOnly(gpa, tree, stream, doff, ref_off, ref_entries, def_offs, k, memo, modes, depth + 1)) return false;
                    any = true;
                },
                else => try stack.append(gpa, ci),
            }
        }
    }
    try memo.put(off, any);
    return any;
}

/// Set `full_parent` on every symbol definition and plug-in block not yet checked. A plug-in
/// block's address is the stream offset of its node.
fn assignFullParents(gpa: Allocator, blocks: []BlockDef, def_offs: *const std.AutoHashMap(u64, usize), tree: *const Tree, stream: []const u8, ref_off: usize, ref_entries: usize, k: f64) !void {
    var memo = std.AutoHashMap(usize, bool).init(gpa);
    defer memo.deinit();
    var modes = std.AutoHashMap(usize, PlanMode).init(gpa);
    defer modes.deinit();
    for (blocks) |*b| {
        if (b.parent_checked) continue;
        b.parent_checked = true;
        if (b.plan_mode != .none or (b.container and !b.parametric)) continue;
        const off = if (b.parametric) @as(usize, @intCast(b.addr)) else def_offs.get(b.addr) orelse continue;
        b.full_parent = try holdsFullOnly(gpa, tree, stream, off, ref_off, ref_entries, def_offs, k, &memo, &modes, 0);
    }
}

/// The plan projection of a 3D-only definition's solids, in drawing units.
pub const PlanGeom = struct {
    pts: std.ArrayList(Pt) = .empty,
    /// Polyline `i` is `pts[start[i]..start[i + 1]]`.
    start: std.ArrayList(usize) = .empty,
    closed: std.ArrayList(bool) = .empty,
    lines: std.ArrayList([2]Pt) = .empty,

    pub fn deinit(self: *PlanGeom, gpa: Allocator) void {
        self.pts.deinit(gpa);
        self.start.deinit(gpa);
        self.closed.deinit(gpa);
        self.lines.deinit(gpa);
    }
    pub fn polylines(self: *const PlanGeom) usize {
        return self.closed.items.len;
    }
    pub fn polyline(self: *const PlanGeom, i: usize) []const Pt {
        const end = if (i + 1 < self.start.items.len) self.start.items[i + 1] else self.pts.items.len;
        return self.pts.items[self.start.items[i]..end];
    }
    pub fn addPolyline(self: *PlanGeom, gpa: Allocator, p: []const Pt, closed: bool) !void {
        try self.start.append(gpa, self.pts.items.len);
        try self.pts.appendSlice(gpa, p);
        try self.closed.append(gpa, closed);
    }
};

/// A straight plan segment of a 3D-only definition and the stored style of the solid that
/// projects it: the pen index `penIndex` reads and the group 370 value `nodeLineweight` gives.
const PlanEdge = struct { a: Pt, b: Pt, pen: ?u16, lw: i16 };

/// The plan segments of the direct solids of one 3D-only definition, for `emitPlanSolid`.
/// The plan is the top projection of the definition's solids, so two solids that share a
/// boundary edge in plan project it twice. In a drain symbol measured, the channel extrusion
/// writes end segments at x 0 and 1000 and side lines at y 0 and 200, and the edges of its grate
/// plate profile are the same 4 segments. Both extrusions hold pen 0x0101, flags 0 and line
/// weight 2.
///
/// A LINE is left out when an edge of the same definition already covers it: a straight edge
/// of any of the definition's projected polylines, or a LINE written before it. Covering means
/// equal printed ends in either order (`printedCoord`), and equal pen and weight. A segment that overlaps only part of another, or lies in another pen or
/// weight, is written. Polylines are written whole. Each definition walk holds its own cover,
/// so a nested definition's segments never cover its parent's. The 2D records of a definition
/// and the `full` and `wire` paths write 3D points and do not use the cover.
const PlanCover = struct {
    edges: std.ArrayList(PlanEdge) = .empty,
    lines: std.ArrayList(PlanEdge) = .empty,

    pub fn deinit(self: *PlanCover, gpa: Allocator) void {
        self.edges.deinit(gpa);
        self.lines.deinit(gpa);
    }
    /// Record every straight edge of the polylines of `g`, with printed ends.
    pub fn addPolylines(self: *PlanCover, gpa: Allocator, g: *const PlanGeom, pen: ?u16, lw: i16) !void {
        for (0..g.polylines()) |i| {
            const p = g.polyline(i);
            const segs = if (g.closed.items[i] and p.len > 2) p.len else p.len -| 1;
            for (0..segs) |j| {
                if (p[j].bulge != 0) continue;
                try self.edges.append(gpa, printedEdge(.{ .a = p[j], .b = p[(j + 1) % p.len], .pen = pen, .lw = lw }));
            }
        }
    }
    pub fn covered(self: *const PlanCover, e: PlanEdge) bool {
        const k = printedEdge(e);
        for ([2][]const PlanEdge{ self.edges.items, self.lines.items }) |list| {
            for (list) |c| if (sameSegment(c, k)) return true;
        }
        return false;
    }
    /// True when the LINE `e` is to be written. A written LINE covers later ones.
    pub fn keepLine(self: *PlanCover, gpa: Allocator, e: PlanEdge) !bool {
        if (self.covered(e)) return false;
        try self.lines.append(gpa, printedEdge(e));
        return true;
    }
};

/// The value a DXF reader parses from `x` written as `{d:.6}`, the format of the LINE and
/// VERTEX coordinates of `emitPlanSolid`. "-0.000000" and "0.000000" both parse to zero. A
/// coordinate too long for the buffer keeps its own value.
fn printedCoord(x: f64) f64 {
    var buf: [400]u8 = undefined;
    const text = std.fmt.bufPrint(&buf, "{d:.6}", .{x}) catch return x;
    return std.fmt.parseFloat(f64, text) catch x;
}

fn printedEdge(e: PlanEdge) PlanEdge {
    return .{
        .a = .{ .x = printedCoord(e.a.x), .y = printedCoord(e.a.y) },
        .b = .{ .x = printedCoord(e.b.x), .y = printedCoord(e.b.y) },
        .pen = e.pen,
        .lw = e.lw,
    };
}

/// Whether the printed edges `c` and `e` (`printedEdge`) are one segment in one style. A
/// tolerance that grows with the coordinate covers distinct segments far from the origin. At
/// x 1e9 a relative 1e-9 is 1 mm, and it covered a LINE at y 0.001 with an edge at y 0.
fn sameSegment(c: PlanEdge, e: PlanEdge) bool {
    if (c.lw != e.lw) return false;
    if ((c.pen == null) != (e.pen == null)) return false;
    if (c.pen != null and c.pen.? != e.pen.?) return false;
    const eq = struct {
        pub fn f(p: Pt, q: Pt) bool {
            return p.x == q.x and p.y == q.y;
        }
    }.f;
    return (eq(c.a, e.a) and eq(c.b, e.b)) or (eq(c.a, e.b) and eq(c.b, e.a));
}

fn planArea(p: []const Pt) f64 {
    var a: f64 = 0;
    for (p, 0..) |q, i| {
        const r = p[(i + 1) % p.len];
        a += q.x * r.y - r.x * q.y;
    }
    return a / 2;
}

fn ptLess(_: void, a: Pt, b: Pt) bool {
    return a.x < b.x or (a.x == b.x and a.y < b.y);
}

/// Append the plan wireframe of a prism: every edge of its lattice dropped to z = 0.
///
/// A profile with plan area is written as a closed polyline. An extrusion with a plan
/// component also writes the moved profile and one line per distinct profile vertex along
/// the extrusion vector. A vertical extrusion therefore writes its profile alone, such as a
/// door's 800 x 50 mm leaf. A profile whose plan is a segment is written as the segment
/// between its farthest vertices: a drain channel extruded 1000 mm along x writes its two end
/// segments and one line along x per distinct profile y.
fn projectPrism(gpa: Allocator, g: *PlanGeom, pr: Prism) !void {
    const n = pr.cols;
    const b = try gpa.alloc(Pt, n);
    defer gpa.free(b);
    var lo = [2]f64{ pr.v[0][0], pr.v[0][1] };
    var hi = lo;
    for (0..n) |c| {
        b[c] = .{ .x = pr.v[2 * c][0], .y = pr.v[2 * c][1] };
        for (0..2) |i| {
            lo[i] = @min(lo[i], pr.v[2 * c][i]);
            hi[i] = @max(hi[i], pr.v[2 * c][i]);
        }
    }
    const dx = pr.v[1][0] - pr.v[0][0];
    const dy = pr.v[1][1] - pr.v[0][1];
    const span = @max(1.0, @max(hi[0] - lo[0], hi[1] - lo[1]), @sqrt(dx * dx + dy * dy));
    const eps = 1e-9 * span;
    const moves = @sqrt(dx * dx + dy * dy) > eps;
    if (@abs(planArea(b)) > eps * span) {
        try g.addPolyline(gpa, b, true);
        if (!moves) return;
        const t = try gpa.alloc(Pt, n);
        defer gpa.free(t);
        for (b, t) |p, *q| q.* = .{ .x = p.x + dx, .y = p.y + dy };
        try g.addPolyline(gpa, t, true);
    } else {
        // The farthest vertex from any vertex is one end of the segment, and the farthest
        // from that end is the other.
        var a = b[0];
        for (b) |p| if (std.math.hypot(p.x - b[0].x, p.y - b[0].y) > std.math.hypot(a.x - b[0].x, a.y - b[0].y)) {
            a = p;
        };
        var e = a;
        for (b) |p| if (std.math.hypot(p.x - a.x, p.y - a.y) > std.math.hypot(e.x - a.x, e.y - a.y)) {
            e = p;
        };
        const cap = std.math.hypot(e.x - a.x, e.y - a.y) > eps;
        if (cap) try g.lines.append(gpa, .{ a, e });
        if (!moves) return;
        if (cap) try g.lines.append(gpa, .{ .{ .x = a.x + dx, .y = a.y + dy }, .{ .x = e.x + dx, .y = e.y + dy } });
    }
    std.mem.sort(Pt, b, {}, ptLess);
    for (b, 0..) |p, i| {
        if (i > 0 and @abs(p.x - b[i - 1].x) <= eps and @abs(p.y - b[i - 1].y) <= eps) continue;
        try g.lines.append(gpa, .{ p, .{ .x = p.x + dx, .y = p.y + dy } });
    }
}

/// Append the plan of an extrude (td24) at `off` from its polyline (td21) profiles. Returns
/// null when the extrusion has no profile, when a profile vertex is neither a corner nor a
/// radius vertex, or when a profile with plan area moves in plan. `projectExtrusion` then
/// projects the lattices.
///
/// A profile vertex `(x, y)` sits at `(x, y, 0)` in the extrusion's frame, which the matrix at
/// `+204` and the translation at `+276` place in the definition, as `prismFromLattice` places
/// lattice points. The extrusion vector comes from the coarsest lattice.
///
/// A profile with plan area is written as a closed polyline with one bulge per radius vertex,
/// as `polylineArcs` writes a 2D polyline. A drain grate measured holds 22 profiles: the
/// 1000 x 200 mm plate and 21 slots with round ends. Its lattices tile the plate in 22 pieces
/// whose shared edges are no edge of the solid.
///
/// A profile whose plan is a segment writes that segment at both ends of the extrusion and one
/// side line per distinct plan position of a corner vertex. An arc adds a side line where its
/// plan position is extreme inside the arc. A drain channel profile with one arc between two
/// corners writes side lines at y 0, 29.78, 170.22 and 200 mm. The lattice samples of the arc
/// are no edge of the solid.
fn projectProfiles(gpa: Allocator, g: *PlanGeom, stream: []const u8, tree: *const Tree, off: usize, k: f64, why: *PlanDecline) !?bool {
    const idx = tree.by_off.get(off) orelse return null;
    if (off + 300 > stream.len) return null;
    var profiles = std.ArrayList(usize).empty;
    defer profiles.deinit(gpa);
    var lat: ?usize = null;
    var lat_cols: u16 = 0;
    var it = tree.children(idx);
    while (it.next_()) |ci| {
        const o = tree.off[ci];
        if (tree.td[ci] == 21) try profiles.append(gpa, o);
        if (tree.td[ci] == lattice_node and o + 110 <= stream.len) {
            const cols = std.mem.readInt(u16, stream[o + 108 ..][0..2], .little);
            if (lat == null or cols < lat_cols) {
                lat = o;
                lat_cols = cols;
            }
        }
    }
    if (profiles.items.len == 0) return null;
    const lo = lat orelse {
        why.* = .no_lattice;
        return false;
    };
    var pwhy: PrismDecline = undefined;
    const pr = try prismFromLattice(gpa, stream, off, lo, k, &pwhy) orelse return null;
    defer gpa.free(pr.v);
    const d = sub3(pr.v[1], pr.v[0]);
    var m: [9]f64 = undefined;
    for (&m, 0..) |*x, i| x.* = coord(stream, off + 204 + 8 * i);
    const t = [3]f64{ coord(stream, off + 276), coord(stream, off + 284), coord(stream, off + 292) };
    for (m ++ t ++ d) |x| if (!std.math.isFinite(x)) {
        why.* = .nonfinite;
        return false;
    };
    // The plan of a profile point (x, y) is A (x, y) + t, with A the xy columns of rows 0 and 1.
    const det = m[0] * m[4] - m[1] * m[3];
    const row_len = @max(@sqrt(m[0] * m[0] + m[1] * m[1]), @sqrt(m[3] * m[3] + m[4] * m[4]));
    const flat = !(@abs(det) > 1e-9 * @max(1e-300, row_len * row_len));
    var lo_xy = [2]f64{ std.math.inf(f64), std.math.inf(f64) };
    var hi_xy = [2]f64{ -std.math.inf(f64), -std.math.inf(f64) };
    // Validate every profile before any geometry is appended.
    for (profiles.items) |o| {
        const size: usize = std.mem.readInt(u32, stream[o..][0..4], .little);
        if (size < 144 + 72 or (size - 144) % 36 != 0 or o + size > stream.len) {
            why.* = .bad_size;
            return false;
        }
        const n = (size - 144) / 36;
        if (n > max_verts or std.mem.readInt(u16, stream[o + 142 ..][0..2], .little) != n) {
            why.* = .bad_size;
            return false;
        }
        if (!polylineClosed(stream, o, n)) return null;
        for (0..n) |i| {
            const vt = vertexByte(stream, o, i, 17);
            if (vt != vt_corner and vt != vt_radius) return null;
            if (vt == vt_radius and (vertexByte(stream, o, (i + n - 1) % n, 17) != vt_corner or vertexByte(stream, o, (i + 1) % n, 17) != vt_corner)) return null;
            const base = o + 144 + 36 * i;
            const x = coord(stream, base + 8);
            const y = coord(stream, base);
            if (!std.math.isFinite(x) or !std.math.isFinite(y)) {
                why.* = .nonfinite;
                return false;
            }
            const px = k * (x * m[0] + y * m[3] + t[0]);
            const py = k * (x * m[1] + y * m[4] + t[1]);
            lo_xy = .{ @min(lo_xy[0], px), @min(lo_xy[1], py) };
            hi_xy = .{ @max(hi_xy[0], px), @max(hi_xy[1], py) };
        }
    }
    const span = @max(1.0, hi_xy[0] - lo_xy[0], hi_xy[1] - lo_xy[1], len3(d));
    const eps = 1e-9 * span;
    const moves = @sqrt(d[0] * d[0] + d[1] * d[1]) > eps;
    if (!flat and moves) return null;
    var side = std.ArrayList(Pt).empty;
    defer side.deinit(gpa);
    for (profiles.items) |o| {
        const n = (std.mem.readInt(u32, stream[o..][0..4], .little) - 144) / 36;
        const loc = try gpa.alloc([2]f64, n);
        defer gpa.free(loc);
        // `polylineArcs` writes up to 2 n points for arc vertices.
        const room = try gpa.alloc(Pt, 2 * n + 1);
        defer gpa.free(room);
        const p = room[0..n];
        for (0..n) |i| {
            const base = o + 144 + 36 * i;
            loc[i] = .{ coord(stream, base + 8), coord(stream, base) };
            p[i] = .{ .x = k * (loc[i][0] * m[0] + loc[i][1] * m[3] + t[0]), .y = k * (loc[i][0] * m[1] + loc[i][1] * m[4] + t[1]) };
        }
        if (!flat) {
            const kept = polylineArcs(stream, o, n, k * @sqrt(@abs(m[0] * m[4] - m[1] * m[3])), room) orelse return null;
            try g.addPolyline(gpa, room[0..kept], true);
            continue;
        }
        // The plan is a segment. Its two ends are the plan points farthest apart.
        var a = p[0];
        for (p) |q| if (std.math.hypot(q.x - p[0].x, q.y - p[0].y) > std.math.hypot(a.x - p[0].x, a.y - p[0].y)) {
            a = q;
        };
        var e = a;
        for (p) |q| if (std.math.hypot(q.x - a.x, q.y - a.y) > std.math.hypot(e.x - a.x, e.y - a.y)) {
            e = q;
        };
        if (std.math.hypot(e.x - a.x, e.y - a.y) > eps) {
            try g.lines.append(gpa, .{ a, e });
            if (moves) try g.lines.append(gpa, .{ .{ .x = a.x + d[0], .y = a.y + d[1] }, .{ .x = e.x + d[0], .y = e.y + d[1] } });
        }
        if (!moves) continue;
        for (0..n) |i| {
            const vt = vertexByte(stream, o, i, 17);
            if (vt == vt_corner) {
                try side.append(gpa, p[i]);
                continue;
            }
            // The arc's two ends are corners and are appended as corners. Its facet vertices
            // between them are side lines too.
            const pa = loc[(i + n - 1) % n];
            const pb = loc[(i + 1) % n];
            const c = circumcentre(pa, loc[i], pb) orelse continue;
            const r = std.math.hypot(loc[i][0] - c[0], loc[i][1] - c[1]);
            const a0 = std.math.atan2(pa[1] - c[1], pa[0] - c[0]);
            const tau = 2 * std.math.pi;
            const ccw = @mod(std.math.atan2(pb[1] - c[1], pb[0] - c[0]) - a0, tau);
            const mid = @mod(std.math.atan2(loc[i][1] - c[1], loc[i][0] - c[0]) - a0, tau);
            const sweep = if (mid < ccw) ccw else ccw - tau;
            const segs: usize = @intFromFloat(@max(1, @ceil(@abs(sweep) / profile_facet_rad - 1e-6)));
            for (1..segs) |j| {
                const ang = a0 + sweep * @as(f64, @floatFromInt(j)) / @as(f64, @floatFromInt(segs));
                const q = [2]f64{ c[0] + r * @cos(ang), c[1] + r * @sin(ang) };
                try side.append(gpa, .{ .x = k * (q[0] * m[0] + q[1] * m[3] + t[0]), .y = k * (q[0] * m[1] + q[1] * m[4] + t[1]) });
            }
        }
    }
    std.mem.sort(Pt, side.items, {}, ptLess);
    for (side.items, 0..) |q, i| {
        if (i > 0 and @abs(q.x - side.items[i - 1].x) <= eps and @abs(q.y - side.items[i - 1].y) <= eps) continue;
        try g.lines.append(gpa, .{ .{ .x = q.x, .y = q.y }, .{ .x = q.x + d[0], .y = q.y + d[1] } });
    }
    return true;
}

/// The largest angle one facet of a profile arc spans, when `projectProfiles` draws the side
/// lines of an extrusion seen edge-on. The app's plan image of a drain shows its 180-degree
/// trough as 8 facets: each of the 9 facet edges lies within 1.0 px of an app ink row. The
/// drain's cached lattices hold 16, 64 and 128 facets for the same arc, so no lattice gives
/// this count. An arc whose sweep is no multiple of 22.5 degrees is split into equal facets of at
/// most 22.5 degrees. No measured arc tests that rule. The count allows 1e-6 of a facet over a
/// whole number: the drain's points stored to 6 decimals give a sweep of 180.0000016 degrees.
const profile_facet_rad = std.math.pi / 8.0;

/// The centre of the circle through three points, or null when they are collinear.
fn circumcentre(a: [2]f64, b: [2]f64, c: [2]f64) ?[2]f64 {
    const dd = 2 * (a[0] * (b[1] - c[1]) + b[0] * (c[1] - a[1]) + c[0] * (a[1] - b[1]));
    if (!(@abs(dd) > 0)) return null;
    const a2 = a[0] * a[0] + a[1] * a[1];
    const b2 = b[0] * b[0] + b[1] * b[1];
    const c2 = c[0] * c[0] + c[1] * c[1];
    const r = [2]f64{
        (a2 * (b[1] - c[1]) + b2 * (c[1] - a[1]) + c2 * (a[1] - b[1])) / dd,
        (a2 * (c[0] - b[0]) + b2 * (a[0] - c[0]) + c2 * (b[0] - a[0])) / dd,
    };
    return if (std.math.isFinite(r[0]) and std.math.isFinite(r[1])) r else null;
}

/// Append the plan wireframe of every lattice of an extrude (td24) at `off`, at one detail
/// level per piece.
///
/// The lattices of one profile piece start at the same vertex. A drain extrusion measured
/// holds 66 lattices in 22 such groups of 22, 134 and 70 columns. The coarsest lattice of each
/// group is taken. Its side lines are 18 for the drain's channel. The finer levels give
/// 66 and 34, and the app's 256 px plan image shows about 11 lines along the channel.
/// Returns the count of lattices projected.
pub fn projectExtrusion(gpa: Allocator, g: *PlanGeom, stream: []const u8, tree: *const Tree, off: usize, k: f64, why: *PlanDecline) !usize {
    if (try projectProfiles(gpa, g, stream, tree, off, k, why)) |ok| return @intFromBool(ok);
    const idx = tree.by_off.get(off) orelse {
        why.* = .no_lattice;
        return 0;
    };
    var lats = std.ArrayList(usize).empty;
    defer lats.deinit(gpa);
    var it = tree.children(idx);
    while (it.next_()) |ci| if (tree.td[ci] == lattice_node) try lats.append(gpa, tree.off[ci]);
    if (lats.items.len == 0) {
        why.* = .no_lattice;
        return 0;
    }
    for (lats.items) |lo| if (lo + 138 > stream.len) {
        why.* = .bad_size;
        return 0;
    };
    var n: usize = 0;
    for (lats.items, 0..) |lo, i| {
        const cols = std.mem.readInt(u16, stream[lo + 108 ..][0..2], .little);
        var best = true;
        for (lats.items, 0..) |lo2, j| {
            if (j == i or !std.mem.eql(u8, stream[lo + 114 ..][0..24], stream[lo2 + 114 ..][0..24])) continue;
            const cols2 = std.mem.readInt(u16, stream[lo2 + 108 ..][0..2], .little);
            if (cols2 < cols or (cols2 == cols and j < i)) best = false;
        }
        if (!best) continue;
        var pwhy: PrismDecline = undefined;
        const pr = try prismFromLattice(gpa, stream, off, lo, k, &pwhy) orelse {
            why.* = switch (pwhy) {
                .no_lattice => .no_lattice,
                // `prismFromLattice` returns none of the `readMultiPrism` causes.
                .several_lattices, .bad_size, .lattice_first, .uneven_levels, .nonfinite, .not_planar, .open_region, .crossing_region, .unmatched_holes, .excessive => .bad_size,
                .not_two_rows => .not_two_rows,
                .not_prism => .not_prism,
                .degenerate => .degenerate,
            };
            return 0;
        };
        defer gpa.free(pr.v);
        for (pr.v) |p| for (p) |x| if (!std.math.isFinite(x)) {
            why.* = .nonfinite;
            return 0;
        };
        try projectPrism(gpa, g, pr);
        n += 1;
    }
    return n;
}

/// Whether a 3D polygon (td25) is closed: bit 0 of the byte at `+141`, as for a 2D polygon.
/// plugin.combined.13's Piping Run path holds 0 and spatial.poly3d.asym holds 46, and Vectorworks
/// draws both open.
pub fn qpolyClosed(stream: []const u8, off: usize) bool {
    return stream[off + 141] & 1 != 0;
}

/// Append the plan of a 3D polygon (td25): its `(x, y, z)` points at `+210` dropped to z = 0, in
/// the definition's frame. Consecutive equal points are dropped. A closed polygon (`qpolyClosed`)
/// of three or more points closes, and drops a last point equal to its first. An open one keeps
/// every other point.
pub fn projectQPoly(gpa: Allocator, g: *PlanGeom, stream: []const u8, off: usize, k: f64, why: *PlanDecline) !bool {
    if (off + 210 > stream.len) {
        why.* = .bad_size;
        return false;
    }
    const size: usize = std.mem.readInt(u32, stream[off..][0..4], .little);
    const n: usize = std.mem.readInt(u16, stream[off + 208 ..][0..2], .little);
    if (size != 210 + 24 * n or off + size > stream.len) {
        why.* = .bad_size;
        return false;
    }
    const p = try gpa.alloc(Pt, n);
    defer gpa.free(p);
    var kept: usize = 0;
    for (0..n) |i| {
        const at = off + 210 + 24 * i;
        const x = coord(stream, at);
        const y = coord(stream, at + 8);
        if (!std.math.isFinite(x) or !std.math.isFinite(y) or !std.math.isFinite(coord(stream, at + 16))) {
            why.* = .nonfinite;
            return false;
        }
        const q = Pt{ .x = k * x, .y = k * y };
        if (kept > 0 and q.x == p[kept - 1].x and q.y == p[kept - 1].y) continue;
        p[kept] = q;
        kept += 1;
    }
    const closed = qpolyClosed(stream, off);
    if (closed and kept > 2 and p[0].x == p[kept - 1].x and p[0].y == p[kept - 1].y) kept -= 1;
    if (kept < 2) {
        why.* = .degenerate;
        return false;
    }
    try g.addPolyline(gpa, p[0..kept], closed and kept > 2);
    return true;
}

/// Project one solid or 3D polygon (td25) of a 3D-only definition into `g`. Returns false and sets
/// `why` when the node has no plan.
fn projectPlanSolid(ctx: *const DefWalk, g: *PlanGeom, e: Edge, why: *PlanDecline) !bool {
    return switch (e.td) {
        extrude_node => try projectExtrusion(ctx.gpa, g, ctx.stream, ctx.tree, e.off, ctx.k, why) != 0,
        25 => try projectQPoly(ctx.gpa, g, ctx.stream, e.off, ctx.k, why),
        csg_tree_node => blk: {
            why.* = .csg;
            break :blk false;
        },
        else => false,
    };
}

/// Fill `cover` with the polyline edges of every solid and 3D polygon (td25) of the definition at
/// `addr`, before `emitPlanSolid` writes the first of them. The direct children come first in
/// owner order, then the solids inside groups in tree order.
fn planCoverOf(ctx: *const DefWalk, addr: u64, cover: *PlanCover) !void {
    for (childrenOf(ctx.edges, addr)) |ch| try coverPlanSolid(ctx, ch, cover);
    const off = ctx.def_offs.get(addr) orelse return;
    const root = ctx.tree.by_off.get(off) orelse return;
    var solids = std.ArrayList(u32).empty;
    defer solids.deinit(ctx.gpa);
    var it = ctx.tree.children(root);
    while (it.next_()) |ci| {
        if (ctx.tree.td[ci] != 11 or componentGroup(ctx.stream, ctx.tree.off[ci])) continue;
        try groupSolids(ctx.gpa, ctx.tree, ctx.stream, ci, &solids, 1, .linked);
    }
    for (solids.items) |ci| try coverPlanSolid(ctx, treeEdge(ctx.tree, ctx.stream, ci), cover);
}

/// Fill `cover` with the polyline edges of each td 24 and td 25 that `pluginDrawnSolid` accepts
/// in the plug-in at tree index `root`, in tree order.
fn pluginPlanCover(ctx: *const DefWalk, root: u32, cover: *PlanCover) !void {
    var walk = std.ArrayList(Tree.ChildIter).empty;
    defer walk.deinit(ctx.gpa);
    try walk.append(ctx.gpa, ctx.tree.children(root));
    while (walk.items.len > 0) {
        const ci = walk.items[walk.items.len - 1].next_() orelse {
            _ = walk.pop();
            continue;
        };
        if (ctx.tree.td[ci] == 11 and !componentGroup(ctx.stream, ctx.tree.off[ci])) {
            try walk.append(ctx.gpa, ctx.tree.children(ci));
            continue;
        }
        if (pluginDrawnSolid(ctx.tree, ctx.stream, root, ci)) try coverPlanSolid(ctx, treeEdge(ctx.tree, ctx.stream, ci), cover);
    }
}

fn coverPlanSolid(ctx: *const DefWalk, ch: Edge, cover: *PlanCover) !void {
    if (ch.td != extrude_node and ch.td != 25) return;
    var g = PlanGeom{};
    defer g.deinit(ctx.gpa);
    var why: PlanDecline = .other_solid;
    if (!try projectPlanSolid(ctx, &g, ch, &why)) return;
    try cover.addPolylines(ctx.gpa, &g, penIndex(ctx.stream, ch.off, ctx.class_record), nodeLineweight(ctx.stream, ch, ctx.class_record));
}

/// The `Edge` of tree node `i`. Its owner is left 0, as `emitContainerDefinition` leaves it.
pub fn treeEdge(tree: *const Tree, stream: []const u8, i: u32) Edge {
    const off = tree.off[i];
    return .{ .owner = 0, .off = off, .td = tree.td[i], .size = std.mem.readInt(u32, stream[off..][0..4], .little) };
}

/// Write the solids and 3D polygons (td25) inside the group at `group_off` of a 3D-only definition on
/// the path `mode`, as `emitDefinition` writes the direct ones. The group adds no transform.
/// Returns the count of entities written.
fn emitGroupPlan(w: anytype, ctx: *const DefWalk, group_off: usize, mode: PlanMode, owner: u32, cover: *PlanCover) !usize {
    if (componentGroup(ctx.stream, group_off)) return 0;
    const group = ctx.tree.by_off.get(group_off) orelse return 0;
    var solids = std.ArrayList(u32).empty;
    defer solids.deinit(ctx.gpa);
    try groupSolids(ctx.gpa, ctx.tree, ctx.stream, group, &solids, 1, .linked);
    var n: usize = 0;
    for (solids.items) |ci| {
        const e = treeEdge(ctx.tree, ctx.stream, ci);
        try markChild(w, ctx, e.off);
        switch (mode) {
            .plan => if (e.td == extrude_node or e.td == 25) {
                n += try emitPlanSolid(w, ctx, e, owner, cover);
                if (e.td == extrude_node) n += try emitDefinitionSolid(w, ctx, e, owner);
            },
            .full => if (e.td == 25) {
                n += try emitFullQPoly(w, ctx, e, owner, false);
            },
            .wire => if (e.td == 25) {
                ctx.plan.wire_qpolys += 1;
            } else if (e.td == csg_tree_node) {
                n += try emitCsgWire(w, ctx, e, owner);
                n += try emitDefinitionSolid(w, ctx, e, owner);
            },
            else => {},
        }
    }
    return n;
}

/// Write the plan of one solid or 3D polygon (td25) of a 3D-only definition on layer 0, with the
/// node's own pen and line weight. A LINE that `cover` already holds is left out. Returns the
/// count of entities written.
fn emitPlanSolid(w: anytype, ctx: *const DefWalk, e: Edge, owner: u32, cover: *PlanCover) !usize {
    var g = PlanGeom{};
    defer g.deinit(ctx.gpa);
    var why: PlanDecline = .other_solid;
    const ok = try projectPlanSolid(ctx, &g, e, &why);
    if (!ok) {
        ctx.plan.declined[@intFromEnum(why)] += 1;
        return 0;
    }
    const lw = nodeLineweight(ctx.stream, e, ctx.class_record);
    const pen = nodePen(ctx.stream, e, ctx.class_record);
    const pen_index = penIndex(ctx.stream, e.off, ctx.class_record);
    // The node's outlines take its dash style, as `emitNode` gives a node's.
    const saved_lt = setLineType(ctx.stream, e);
    defer main.cur_ltype = saved_lt;
    for (0..g.polylines()) |i| {
        const p = g.polyline(i);
        try emitPolyline(w, "0", lw, pen, ctx.match, p, g.closed.items[i], .{ .v = 0 }, ctx.gen, ctx.nn, owner);
        try growPolyline(ctx.bbox, ctx.ext, p, g.closed.items[i]);
    }
    var lines: usize = 0;
    for (g.lines.items) |l| {
        if (!try cover.keepLine(ctx.gpa, .{ .a = l[0], .b = l[1], .pen = pen_index, .lw = lw })) {
            continue;
        }
        lines += 1;
        try w.print("0\nLINE\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\n0\n6\n{s}\n370\n{d}\n", .{ ctx.gen.take(), owner, ltOr("ByLayer"), lw });
        try writePen(w, pen);
        try w.print("100\nAcDbLine\n10\n{d:.6}\n20\n{d:.6}\n30\n0.0\n11\n{d:.6}\n21\n{d:.6}\n31\n0.0\n", .{ l[0].x, l[0].y, l[1].x, l[1].y });
        try growRec(ctx.bbox, ctx.ext, l[0].x, l[0].y);
        try growRec(ctx.bbox, ctx.ext, l[1].x, l[1].y);
    }
    // Literal indices, so a search for the node type finds this writer.
    if (e.td == extrude_node) ctx.written[24] += 1 else ctx.written[25] += 1;
    if (e.td == extrude_node) ctx.plan.extrusions += 1;
    ctx.plan.nodes += 1;
    ctx.plan.polylines += g.polylines();
    ctx.plan.lines += lines;
    return g.polylines() + lines;
}

/// Write a 3D polygon (td25) of a definition on the `full` plan path as a 3D POLYLINE of its native
/// `(x, y, z)` points at `+210`, scaled by the unit factor. Points are kept and the polygon
/// closes as in `projectQPoly`. `definitionPlanMode` has already checked the node's size and
/// points. With `face`, four kept points are one 3DFACE, its fourth edge hidden when the polygon
/// is open, as Vectorworks writes the open 3D polygon of spatial.poly3d.asym on a design layer.
/// A closed polygon of four kept points is one 3DFACE without `face` too, as Vectorworks writes
/// closed 4-point polygons in symbol definitions; the open path of plugin.combined.13's Piping
/// Run stays a 3D POLYLINE there. Without `face`, a closed polygon of more points within
/// `mesh_polyface_tol` of its plane is ear clipped into triangle 3DFACEs, each with its fourth
/// point on its first and its edges inside the polygon hidden, as Vectorworks writes the crossed
/// 5-point planes of an image prop as 6 such triangles. Its diagonals can differ from
/// Vectorworks': both cover the polygon and draw its outline. Returns the count of entities.
fn emitFullQPoly(w: anytype, ctx: *const DefWalk, e: Edge, owner: u32, face: bool) !usize {
    const n: usize = std.mem.readInt(u16, ctx.stream[e.off + 208 ..][0..2], .little);
    const p = try ctx.gpa.alloc([3]f64, n);
    defer ctx.gpa.free(p);
    var kept: usize = 0;
    for (0..n) |i| {
        const at = e.off + 210 + 24 * i;
        const q = [3]f64{ ctx.k * coord(ctx.stream, at), ctx.k * coord(ctx.stream, at + 8), ctx.k * coord(ctx.stream, at + 16) };
        if (kept > 0 and std.mem.eql(f64, &q, &p[kept - 1])) continue;
        p[kept] = q;
        kept += 1;
    }
    const closed = qpolyClosed(ctx.stream, e.off);
    if (closed and kept > 2 and std.mem.eql(f64, &p[0], &p[kept - 1])) kept -= 1;
    if (kept < 2) return 0;
    const lw = nodeLineweight(ctx.stream, e, ctx.class_record);
    const pen = nodePen(ctx.stream, e, ctx.class_record);
    var count: usize = 1;
    if ((face or closed) and kept == 4) {
        try write3dFace(w, ctx, p[0..4].*, if (closed) 0 else 8, lw, pen, owner);
    } else if (!face and closed and kept > 4) {
        const ring = try ctx.gpa.alloc(u32, kept);
        defer ctx.gpa.free(ring);
        for (ring, 0..) |*r, i| r.* = @intCast(i);
        var tris: std.ArrayList([3]u32) = .empty;
        defer tris.deinit(ctx.gpa);
        if (!try mesh.earClip(ctx.gpa, p[0..kept], ring, mesh_polyface_tol * ctx.k, &tris)) {
            try write3dPolyline(w, ctx, p[0..kept], true, lw, pen, owner);
            ctx.written[25] += 1;
            return 1;
        }
        for (tris.items) |t| {
            // Bit j hides edge j, from point j to the next; edge 3 runs from the repeated point.
            var hidden: u8 = 8;
            for (0..3) |j| {
                const x = t[j];
                const y = t[(j + 1) % 3];
                if ((x + 1) % kept != y and (y + 1) % kept != x) hidden |= @as(u8, 1) << @intCast(j);
            }
            try write3dFace(w, ctx, .{ p[t[0]], p[t[1]], p[t[2]], p[t[0]] }, hidden, lw, pen, owner);
        }
        count = tris.items.len;
    } else {
        try write3dPolyline(w, ctx, p[0..kept], closed and kept > 2, lw, pen, owner);
        ctx.written[25] += 1;
        return 1;
    }
    for (p[0..kept]) |q| {
        grow3(ctx, q);
        try extAdd(ctx.ext, .{ .pt = q });
    }
    // Literal index, so a search for the node type finds this writer.
    ctx.written[25] += 1;
    return count;
}

/// A 3D POLYLINE on `ctx.layer` whose vertices are points of the block.
fn write3dPolyline(w: anytype, ctx: *const DefWalk, p: []const [3]f64, closed: bool, lw: i16, pen: ?Pen, owner: u32) !void {
    const ph = ctx.gen.take();
    try w.print("0\nPOLYLINE\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\n{s}\n", .{ ph, owner, ctx.layer });
    try writeStyle(w, lw, pen, ctx.match);
    // Flag 8 is a 3D polyline, whose vertices are WCS points of the block.
    try w.print("100\nAcDb3dPolyline\n66\n1\n10\n0.0\n20\n0.0\n30\n0.0\n70\n{d}\n", .{@as(u8, if (closed) 9 else 8)});
    for (p) |q| {
        try w.print("0\nVERTEX\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\n{s}\n", .{ ctx.gen.take(), ph, ctx.layer });
        try writeStyle(w, lw, pen, ctx.match);
        // Flag 32 is a 3D polyline vertex.
        try w.print("100\nAcDbVertex\n100\nAcDb3dPolylineVertex\n10\n{d:.6}\n20\n{d:.6}\n30\n{d:.6}\n70\n32\n", .{ q[0], q[1], q[2] });
        grow3(ctx, q);
        try extAdd(ctx.ext, .{ .pt = q });
    }
    try w.print("0\nSEQEND\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\n{s}\n", .{ ctx.gen.take(), ph, ctx.layer });
    try writeStyle(w, lw, pen, ctx.match);
    ctx.nn.* += p.len;
}

/// Write the cached wireframe of a CSG tree on the `wire` plan path, one 3D POLYLINE per
/// section 13 or section 14 record, with the CSG tree's own pen and line weight. The points
/// stay as stored: the owner transform is already applied to them, and the instance INSERT
/// applies the rest of the chain. A polyline whose last point equals its first exactly is
/// written closed without the repeated point. The clamp's other 6 rings close within 1e-3 mm
/// and are written open with every point. `definitionPlanMode` has already read the wireframe.
fn emitCsgWire(w: anytype, ctx: *const DefWalk, e: Edge, owner: u32) !usize {
    var why: WireDecline = undefined;
    const ro = csgResult(ctx.tree, e.off) orelse return 0;
    var wire = try readWireSections(ctx.gpa, ctx.stream, ro, ctx.k, &why) orelse return 0;
    defer wire.deinit(ctx.gpa);
    ctx.plan.wire_points += try writeCsgWire(w, ctx, e, &wire, owner);
    ctx.plan.wire_trees += 1;
    return wire.lines.len;
}

/// Write `wire` as `emitCsgWire` describes. Returns the count of vertices written.
fn writeCsgWire(w: anytype, ctx: *const DefWalk, e: Edge, wire: *const CsgWire, owner: u32) !usize {
    const lw = nodeLineweight(ctx.stream, e, ctx.class_record);
    const pen = nodePen(ctx.stream, e, ctx.class_record);
    var points: usize = 0;
    for (wire.lines) |l| {
        const p = wire.pts[l.first..][0..l.n];
        const closed = p.len > 2 and std.mem.eql(f64, &p[0], &p[p.len - 1]);
        try write3dPolyline(w, ctx, if (closed) p[0 .. p.len - 1] else p, closed, lw, pen, owner);
        points += if (closed) p.len - 1 else p.len;
    }
    // Literal index, so a search for the node type finds this writer.
    ctx.written[84] += 1;
    return points;
}

/// Counts of the plan projection that `emitPlanSolid` writes for 3D-only definitions, and of
/// the `full` path that `emitFullQPoly` and `writeSymbolInsert` write.
pub const PlanStats = struct {
    definitions: usize = 0,
    nodes: usize = 0,
    polylines: usize = 0,
    lines: usize = 0,
    full_inserts: usize = 0,
    full_fallback: usize = 0,
    /// Tilted instances of a `full_parent` block written by `writeInsertFull`.
    parent_inserts: usize = 0,
    /// Symbol instances whose scale `instanceScale` reads as `invalid`.
    invalid_scales: usize = 0,
    nonfinite_inserts: usize = 0,
    /// Symbol instances that `tiltedInPlan` leaves out of a plan block.
    tilted_plan_inserts: usize = 0,
    /// Instances of a 3D-only definition that `pluginOmits3dOnly` leaves out.
    hybrid_omitted: usize = 0,
    /// Instances of a 3D-only definition that `definitionOmits3dOnly` leaves out.
    hybrid_def_omitted: usize = 0,
    /// Symbol instances in a block whose INSERT `insertCloses` drops.
    cycle_inserts: usize = 0,
    /// Groups that `pluginDataGroup` finds in a plug-in for which `pluginOmitsData` holds.
    hybrid_groups: usize = 0,
    /// `topViewGroup`s of a plug-in for which `pluginDraws2d` holds.
    component_groups: usize = 0,
    /// Extrusions on the `plan` path and CSG trees on the `wire` path. `written[24]` and
    /// `written[84]` count them, and each writes POLYLINE and LINE entities in place of a 3DSOLID.
    extrusions: usize = 0,
    wire_trees: usize = 0,
    wire_points: usize = 0,
    wire_inserts: usize = 0,
    wire_qpolys: usize = 0,
    /// CSG trees under groups alone that `emitBlockSolid` writes as their cached wireframe.
    group_wires: usize = 0,
    group_wire_polylines: usize = 0,
    group_wire_points: usize = 0,
    declined: [@typeInfo(PlanDecline).@"enum".fields.len]usize = @splat(0),
};

/// The key `emitPluginDefinition` compares the nodes of one plug-in by: the type and
/// the geometry bytes. A symbol instance's geometry is its definition ref, matrix and
/// x, y translation. The z translation (+238) is left out because a plan drawing does
/// not show it. A planting plug-in measured holds two instances of one plant at the same
/// x, y with z 0 and 13.75. A line also counts its line style and weight (+0x50..+0x56): a
/// cabinet plug-in measured draws a dotted line of weight 9 over a solid one of weight 5 with
/// the same ends, and Vectorworks writes both. A rectangle, polygon or polyline does not: a
/// paving plug-in measured holds a polygon of fill -908 and line style 0 with the outline of
/// two of fill 1 and style 2, and it must stay their twin to draw its joints.
/// Null for a type the comparison leaves out.
pub fn pluginKey(stream: []const u8, off: usize, td: u8) ?u64 {
    const size = @as(usize, std.mem.readInt(u32, stream[off..][0..4], .little));
    const lo: usize, const hi: usize = switch (td) {
        2, 3, 5, 21 => .{ 104, size },
        15 => .{ 142, 238 },
        else => return null,
    };
    if (hi <= lo or off + hi > stream.len) return null;
    var h = std.hash.Wyhash.init(td);
    if (td == 2) h.update(stream[off + 0x50 .. off + 0x56]);
    h.update(stream[off + lo .. off + hi]);
    // The scale type and factors of an instance, which `instancePlacement` applies.
    if (td == 15 and off + 280 <= stream.len and size >= 280) h.update(stream[off + 254 .. off + 280]);
    return h.final();
}

test "pluginKey: a line twin in another line style or weight is not a duplicate; one that differs only in its fill pattern is, and so is a polygon twin in another style" {
    var a = [_]u8{0} ** 140;
    std.mem.writeInt(u32, a[0..4], 140, .little);
    a[25] = 2;
    std.mem.writeInt(i32, a[0x50..][0..4], 2, .little);
    std.mem.writeInt(u16, a[0x54..][0..2], 5, .little);
    std.mem.writeInt(u64, a[104..][0..8], @bitCast(@as(f64, -570.0)), .little);
    std.mem.writeInt(u64, a[120..][0..8], @bitCast(@as(f64, -570.0)), .little);
    std.mem.writeInt(u64, a[128..][0..8], @bitCast(@as(f64, 1000.0)), .little);
    const k = pluginKey(&a, 0, 2).?;
    var b = a;
    std.mem.writeInt(i32, b[0x50..][0..4], -3, .little);
    try std.testing.expect(pluginKey(&b, 0, 2).? != k);
    b = a;
    std.mem.writeInt(u16, b[0x54..][0..2], 9, .little);
    try std.testing.expect(pluginKey(&b, 0, 2).? != k);
    b = a;
    std.mem.writeInt(i32, b[0x64..][0..4], 1, .little);
    try std.testing.expectEqual(k, pluginKey(&b, 0, 2).?);
    // A polygon keys its outline alone: a twin in another line style stays a duplicate.
    b = a;
    b[25] = 5;
    const kp = pluginKey(&b, 0, 5).?;
    std.mem.writeInt(i32, b[0x50..][0..4], 0, .little);
    try std.testing.expectEqual(kp, pluginKey(&b, 0, 5).?);
}

/// The key of a nested plug-in: its header box (+104), its matrix and x, y translation
/// (+240..+328), and the sum of the `pluginKey`s under it. A site model measured holds one
/// plug-in as a direct child and its twin under a group. The two records differ only in their
/// ref and owner fields, and their blocks hold the same 581 entities.
fn pluginNestedKey(stream: []const u8, tree: *const Tree, i: u32) ?u64 {
    const off = tree.off[i];
    if (off + 336 > stream.len) return null;
    var sum: u64 = 0;
    var it = tree.walk(i);
    while (it.next_()) |ci| {
        const td = tree.td[ci];
        if (pluginKey(stream, tree.off[ci], td)) |key| sum +%= key;
        if (!isPrGroup(td)) it.skip();
    }
    var h = std.hash.Wyhash.init(parametric_node);
    h.update(stream[off + 104 .. off + 136]);
    h.update(stream[off + 240 .. off + 328]);
    h.update(std.mem.asBytes(&sum));
    return h.final();
}

/// The key of a group that draws td40 meshes only: the sum of a hash of each mesh's vertices
/// and faces. Null when the group holds no td40, a td40 that does not decode, or another
/// graphic node.
fn meshGroupKey(gpa: Allocator, stream: []const u8, tree: *const Tree, i: u32) !?u64 {
    var sum: u64 = 0;
    var meshes: usize = 0;
    var kids: std.ArrayList([]const u8) = .empty;
    defer kids.deinit(gpa);
    var it = tree.walk(i);
    while (it.next_()) |d| {
        const td = tree.td[d];
        if (d == i) continue;
        if (td != 40) {
            if (census3d(td) or td == parametric_node) return null;
            if (!isPrGroup(td) and isGraphic(td)) return null;
            continue;
        }
        it.skip();
        const off = tree.off[d];
        const size = @min(std.mem.readInt(u32, stream[off..][0..4], .little), stream.len - off);
        kids.clearRetainingCapacity();
        var ch = tree.children(d);
        while (ch.next_()) |c| {
            const co = tree.off[c];
            try kids.append(gpa, stream[co..][0..@min(std.mem.readInt(u32, stream[co..][0..4], .little), stream.len - co)]);
        }
        var m = mesh.decode(gpa, stream[off..][0..size], kids.items, .{}) catch |err| {
            if (err == error.OutOfMemory) return error.OutOfMemory;
            return null;
        };
        defer m.deinit(gpa);
        var h = std.hash.Wyhash.init(40);
        h.update(std.mem.sliceAsBytes(m.positions));
        h.update(std.mem.sliceAsBytes(m.face_start));
        h.update(std.mem.sliceAsBytes(m.indices));
        sum +%= h.final();
        meshes += 1;
    }
    if (meshes == 0) return null;
    return sum;
}

/// A hash of one entity's DXF text without the values of group codes 5 (handle), 330
/// (owner) and 370 (lineweight). Handle and owner differ between two otherwise equal
/// entities. One document measured has 10 plug-in copies that differ from an earlier entity in
/// 370 only. The first entity is kept with its own lineweight. The VERTEX records
/// of a POLYLINE are hashed in the order whose record hashes sort first, among the
/// forward and reversed orders and, for a closed POLYLINE, every rotation of each. 21
/// groups of a drain plug-in measured each hold a polygon (5) and a polyline (21) with the
/// same 4 corners in the opposite direction. The exporter writes both as a
/// closed POLYLINE.
fn entityKey(gpa: Allocator, text: []const u8) !u64 {
    var head = std.hash.Wyhash.init(0);
    var verts = std.ArrayList(u64).empty;
    defer verts.deinit(gpa);
    var rec: ?std.hash.Wyhash = null;
    var in_vertex = false;
    var in_polyline = false;
    var closed = false;
    var lines = std.mem.splitScalar(u8, text, '\n');
    while (lines.next()) |code| {
        const value = lines.next() orelse break;
        const c = std.mem.trim(u8, code, " \r");
        const v = std.mem.trim(u8, value, " \r");
        if (std.mem.eql(u8, c, "0")) {
            if (rec) |*r| try verts.append(gpa, r.final());
            rec = null;
            in_vertex = std.mem.eql(u8, v, "VERTEX");
            in_polyline = std.mem.eql(u8, v, "POLYLINE");
            if (in_vertex) {
                rec = std.hash.Wyhash.init(1);
                continue;
            }
        }
        if (std.mem.eql(u8, c, "5") or std.mem.eql(u8, c, "330") or std.mem.eql(u8, c, "370")) continue;
        if (in_polyline and std.mem.eql(u8, c, "70")) {
            const flags = std.fmt.parseInt(u32, v, 10) catch 0;
            closed = flags & 1 != 0;
        }
        const h = if (rec) |*r| r else &head;
        h.update(c);
        h.update("\n");
        h.update(v);
        h.update("\n");
    }
    if (rec) |*r| try verts.append(gpa, r.final());
    const n = verts.items.len;
    const vs = verts.items;
    // An order is a start index and a direction. at() gives the t-th record of an order.
    const at = struct {
        pub fn f(items: []const u64, start: usize, back: bool, t: usize) u64 {
            const m = items.len;
            return if (back) items[(start + m - t % m) % m] else items[(start + t) % m];
        }
    }.f;
    var best_start: usize = 0;
    var best_back = false;
    const starts: usize = if (closed) n else 1;
    for (0..2) |dir| {
        const back = dir == 1;
        for (0..starts) |cand| {
            // Reversing an open POLYLINE starts at its last vertex.
            const start = if (back and !closed) n -| 1 else cand;
            for (0..n) |t| {
                const a = at(vs, start, back, t);
                const b = at(vs, best_start, best_back, t);
                if (a != b) {
                    if (a < b) {
                        best_start = start;
                        best_back = back;
                    }
                    break;
                }
            }
        }
    }
    for (0..n) |t| head.update(std.mem.asBytes(&at(vs, best_start, best_back, t)));
    return head.final();
}

/// The node types that hold only 3D geometry.
fn solidOnly(td: u8) bool {
    return switch (td) {
        24, 25, 34, 40, 84, 111, 113, 114 => true,
        else => false,
    };
}

/// Whether the plug-in at tree index `i` belongs to the 3D component of a hybrid
/// symbol, which a top/plan drawing leaves out. That holds when the plug-in has a
/// direct child of a `solidOnly` type, and its enclosing symbol definition (16) holds a
/// line, box, polygon or polyline outside any plug-in, extrusion or CSG tree. A chair symbol
/// measured holds 4 such plug-ins, each with NURBS surfaces and a 19 mm square under a group,
/// and its reference '(2D)' block has no square. A door plug-in can also hold 3D children; it
/// sits on a layer, so the rule keeps it.
fn pluginIn3dComponent(tree: *const Tree, i: u32) bool {
    var solid = false;
    var children = tree.children(i);
    while (children.next_()) |ci| {
        if (solidOnly(tree.td[ci])) solid = true;
    }
    if (!solid) return false;
    var p = tree.parent[i];
    while (p != Tree.no_node and tree.td[p] != 16) p = tree.parent[p];
    if (p == Tree.no_node) return false;
    var it = tree.walk(p);
    while (it.next_()) |ci| {
        switch (tree.td[ci]) {
            2, 3, 5, 21 => return true,
            parametric_node, extrude_node, 34, 38, 40, csg_tree_node, 15 => it.skip(),
            else => if (!isPrGroup(tree.td[ci])) it.skip(),
        }
    }
    return false;
}

/// Whether the solids of the plug-in at tree index `i` project in plan. It draws 3D
/// (`containerKind` 2), inside a symbol definition that draws 3D. Each node between `i` and that
/// td16 is a td11 that `componentGroup` rejects or a td86. Each td 24 and td 25 of such a plug-in
/// is projected.
///
/// Under a hybrid td16 these solids are projected in plan, and the plug-in writes nothing else
/// there. Plant definitions measured hold 7 such plug-ins. The solids of a plug-in on a design
/// layer or under any other container are not projected. 85 plug-ins on design layers measured
/// hold only extrusions and CSG trees, and their reference DXF draws none of them.
fn pluginProjects(tree: *const Tree, stream: []const u8, i: u32) bool {
    if (containerKind(tree, i) != 2) return false;
    var p = tree.parent[i];
    while (p != Tree.no_node) : (p = tree.parent[p]) {
        switch (tree.td[p]) {
            16 => return containerKind(tree, p) == 2,
            parametric_node => {},
            11 => if (componentGroup(stream, tree.off[p])) return false,
            else => return false,
        }
    }
    return false;
}

/// Whether the td 24 or td 25 at tree index `ci` is in the drawn list of the plug-in at `root`:
/// each node between them is a td11 that `componentGroup` rejects.
fn pluginDrawnSolid(tree: *const Tree, stream: []const u8, root: u32, ci: u32) bool {
    if (tree.td[ci] != extrude_node and tree.td[ci] != 25) return false;
    var p = tree.parent[ci];
    while (p != root) : (p = tree.parent[p]) {
        if (p == Tree.no_node or tree.td[p] != 11 or componentGroup(stream, tree.off[p])) return false;
    }
    return true;
}

/// Whether every ancestor of node `i` below `root` is a group (td11) and no `pluginDataGroup`.
/// A reference draws no text of such a group: 15 of 19 sheet-number texts measured sit in a
/// `gorp` group, and 2 of 4 others in a group with `+0x2f` 0x12. 17 of 18 drawn texts of the
/// same kind sit in groups with no tag.
fn underGroupsOnly(tree: *const Tree, stream: []const u8, i: u32, root: u32) bool {
    var p = tree.parent[i];
    while (p != root) : (p = tree.parent[p]) {
        if (p == Tree.no_node or tree.td[p] != 11 or pluginDataGroup(tree, stream, p)) return false;
    }
    return true;
}

/// Whether the td2 or td3 node at `off` is hidden at the medium detail level. Bit 0x02 of byte
/// +0x63 marks it. Vectorworks leaves such a node out of a plug-in '(2D)' block: 32 of 32 in the
/// door and window plug-ins of plugin.hidden_class, building.door.free and building.window.free.
fn hiddenAtMedium(stream: []const u8, off: usize, td: u8) bool {
    if (td != 2 and td != 3) return false;
    if (off + 0x64 > stream.len) return false;
    return stream[off + 0x63] & 0x02 != 0;
}

/// Whether the td24, td25 or td40 node at `off` is hidden at the medium detail level. Bit 0x02 of
/// byte +0x63 marks it, as on the td2 and td3 of `hiddenAtMedium`. Cabinet and door plug-ins
/// can store each door twice, a slab with 6 or 7 and a frame with 1. Their reference DXF holds
/// every body with 1 or 8 and none with 6 or 7. A stair holds one td25 with 6 and one with 1,
/// and the reference writes only the second.
fn hiddenAtMedium3d(stream: []const u8, off: usize, td: u8) bool {
    if (td != 24 and td != 25 and td != 40) return false;
    if (off + 0x64 > stream.len) return false;
    return stream[off + 0x63] & 0x02 != 0;
}

/// The `entityKey` of td5 or td21 node `i` in its plain form (`emitNode` with `plain`), a `POLYLINE` with
/// group 70 0 or 1. The complete export writes a td21 as an `LWPOLYLINE` and a td5 as a
/// `POLYLINE`, so `entityKey` of its text tells a td5 and a td21 with the same corners
/// apart. building.space.rect plug-in 269711 holds td21 273646 and td5 286396 with the same 4
/// corners, and its reference writes one `POLYLINE` 70 129 there.
fn plainPolylineKey(ctx: *const DefWalk, i: u32, owner: u32) !?u64 {
    const off = ctx.tree.off[i];
    const e = Edge{ .owner = 0, .off = off, .td = ctx.tree.td[i], .size = std.mem.readInt(u32, ctx.stream[off..][0..4], .little) };
    var text: std.Io.Writer.Allocating = .init(ctx.gpa);
    defer text.deinit();
    var gen = HandleGen{};
    var nn: usize = 0;
    var bbox = [4]f64{ 0, 0, 0, 0 };
    var size_bad = [_]usize{0} ** 128;
    var curve_bad: usize = 0;
    if (!try emitNode(&text.writer, ctx.stream, e, null, "0", nodeLineweight(ctx.stream, e, ctx.class_record), nodePen(ctx.stream, e, ctx.class_record), false, ctx.points, &nn, &bbox, null, &size_bad, &curve_bad, &gen, ctx.k, ctx.ascent, 0, owner, true)) return null;
    return try entityKey(ctx.gpa, text.written());
}

/// The key of the same-text check in a plan block: `plain`, the `plainPolylineKey` of a td21,
/// or else the `entityKey` of the written text. The export writes a td21 as an `LWPOLYLINE` or a
/// `LINE` and a td5 as a `POLYLINE`, so only the plain text keeps a td21 and a td5 with the same
/// corners one entity, as `entityKey` describes.
fn sameTextKey(gpa: Allocator, written: []const u8, plain: ?u64) !u64 {
    return plain orelse try entityKey(gpa, written);
}

/// Emit a plug-in object's (td86) drawing as a block, from the
/// containment tree. The node's children are in its own frame, and `writePluginInsert`
/// places the block.
///
/// A plug-in can store its drawing several times: as direct children, and again under
/// each of several group (td11) children. A door plug-in can hold its drawing under the
/// groups only, and one measured holds 3 sibling groups, each with the same 48 nodes twice. So every group is walked, direct children first, and a node
/// is written only when no earlier node of the plug-in has its `pluginKey`. A nested
/// plug-in is compared by `pluginNestedKey`.
///
/// Text is written when its ancestors below the plug-in are all groups (td11), as `Complete`
/// writes it. frames-section in frames_base draws 2 such td10 nodes. Other text is a display
/// string.
pub fn emitPluginDefinition(w: anytype, ctx: *const DefWalk, root_off: usize, depth: u8, block_owner: u32) !usize {
    if (depth > 16) return 0;
    const root = ctx.tree.by_off.get(root_off) orelse return 0;
    const omits_3d_only = pluginOmitsInstances3dOnly(ctx.tree, ctx.stream, root);
    const omits_data = pluginOmitsData(ctx.tree, ctx.stream, root);
    // The match references write no data group of a plug-in: rosetta building.space.rect's
    // Data Tag drops its `gorp` group, and building.door.free's door drops its component group.
    const skips_components = pluginDraws2d(ctx.tree, ctx.stream, root);
    const projects = pluginProjects(ctx.tree, ctx.stream, root);
    const skips_groups = holdsPlugin(ctx.tree, root);
    var cover = PlanCover{};
    defer cover.deinit(ctx.gpa);
    if (projects) try pluginPlanCover(ctx, root, &cover);
    // The block text of each written node, keyed by its stream offset for `writeStreamOrder`.
    var body: std.Io.Writer.Allocating = .init(ctx.gpa);
    defer body.deinit();
    var pieces = std.ArrayList(Piece).empty;
    defer pieces.deinit(ctx.gpa);
    var seen = std.AutoHashMap(u64, void).init(ctx.gpa);
    defer seen.deinit();
    // One entity's DXF text, held until `entityKey` shows it is new to this plug-in.
    var ent: std.Io.Writer.Allocating = .init(ctx.gpa);
    defer ent.deinit();
    var polygons = std.AutoHashMap(u64, void).init(ctx.gpa);
    defer polygons.deinit();
    if (ctx.match) {
        // The td5 nodes that the walk below writes, with the skips of that walk. A td21 drops
        // only when its td5 is written.
        var groups = std.ArrayList(u32).empty;
        defer groups.deinit(ctx.gpa);
        try groups.append(ctx.gpa, root);
        var gi: usize = 0;
        while (gi < groups.items.len) : (gi += 1) {
            var children = ctx.tree.children(groups.items[gi]);
            while (children.next_()) |ci| {
                const td = ctx.tree.td[ci];
                if (td == 0 or td == 15 or td == parametric_node or td == extrude_node or td == csg_tree_node or solidGroup(td)) continue;
                if (pluginDataGroup(ctx.tree, ctx.stream, ci)) continue;
                if (skips_components and topViewGroup(ctx.tree, ctx.stream, ci)) continue;
                if (skips_groups and td == 11) continue;
                if (projects and pluginDrawnSolid(ctx.tree, ctx.stream, root, ci)) continue;
                if (td == 5) {
                    const edge = treeEdge(ctx.tree, ctx.stream, ci);
                    if (zeroLine(ctx.stream, edge, ctx.k) or unstrokedLine(ctx.stream, edge, ctx.class_record)) continue;
                    if (try plainPolylineKey(ctx, ci, block_owner)) |k| try polygons.put(k, {});
                } else if (isPrGroup(td) and groups.items.len < 1 << 20) try groups.append(ctx.gpa, ci);
            }
        }
    }
    var n: usize = 0;
    // A FIFO walk: the direct children come before any node under a group.
    var queue = std.ArrayList(u32).empty;
    defer queue.deinit(ctx.gpa);
    try queue.append(ctx.gpa, root);
    // Per queue entry, the innermost group block that holds it, or `root`.
    var qgroup = std.ArrayList(u32).empty;
    defer qgroup.deinit(ctx.gpa);
    try qgroup.append(ctx.gpa, root);
    var gdefs = std.ArrayList(GroupBlock).empty;
    defer gdefs.deinit(ctx.gpa);
    var gindex = std.AutoHashMap(u32, usize).init(ctx.gpa);
    defer gindex.deinit();
    var qi: usize = 0;
    while (qi < queue.items.len) : (qi += 1) {
        const group = qgroup.items[qi];
        const owner = if (gindex.get(group)) |gi| gdefs.items[gi].def.record_handle else block_owner;
        var children = ctx.tree.children(queue.items[qi]);
        while (children.next_()) |ci| {
            const td = ctx.tree.td[ci];
            if (td == 0) continue;
            if (td == text_node and !underGroupsOnly(ctx.tree, ctx.stream, ci, root)) continue;
            if (hiddenAtMedium(ctx.stream, ctx.tree.off[ci], td)) continue;
            if (pluginDataGroup(ctx.tree, ctx.stream, ci)) {
                if (omits_data) ctx.plan.hybrid_groups += 1;
                continue;
            }
            const off = ctx.tree.off[ci];
            if (skips_components and topViewGroup(ctx.tree, ctx.stream, ci)) {
                ctx.plan.component_groups += 1;
                continue;
            }
            if (skips_groups and td == 11) {
                ctx.plan.component_groups += 1;
                continue;
            }
            try pieces.append(ctx.gpa, .{ .off = off, .start = body.written().len, .group = group, .owner = owner });
            try markChild(&body.writer, ctx, off);
            pieces.items[pieces.items.len - 1].mark_end = body.written().len;
            const key = if (td == parametric_node) pluginNestedKey(ctx.stream, ctx.tree, ci) else pluginKey(ctx.stream, off, td);
            if (key) |kk| {
                if ((try seen.getOrPut(kk)).found_existing) {
                    ctx.plugin_dupes.* += 1;
                    // `pluginKey` reads from +104, so siblings that differ only in their fill
                    // pattern share a key. A paving plug-in measured holds a td 5 with fill -908
                    // after two td 5 of fill 1 with the same outline, and the app draws the -908
                    // joints over the band.
                    // A td 15 or td 86 holds a matrix at +104..+200. `fillOutline` would read it
                    // as a text frame, so only the outline nodes of `pluginKey` qualify.
                    const outline_node = td == 2 or td == 3 or td == 5 or td == 21;
                    if (outline_node and try newPattern(&seen, ctx.stream, ctx.tree, off, kk)) {
                        const size = @as(usize, std.mem.readInt(u32, ctx.stream[off..][0..4], .little));
                        try patternFill(&body.writer, ctx, .{ .owner = 0, .off = off, .td = td, .size = size }, owner);
                    }
                    continue;
                }
            }
            if (td == parametric_node) {
                if (ctx.container_by_off.get(off)) |bi| {
                    _ = try writePluginInsert(&body.writer, ctx.stream, off, &ctx.blocks[bi], "0", ctx.gen, ctx.k, owner, ctx.plan);
                    var bp = placementOf(ctx.stream, off + 240, off + 312, ctx.k);
                    bp.parent = ctx.cur_block;
                    bp.child = bi;
                    try ctx.placements.append(ctx.gpa, bp);
                    ctx.blocks[bi].placed += 1;
                    ctx.written[86] += 1;
                    n += 1;
                }
                continue;
            }
            if (td == 15) {
                if (symbolDefAddr(ctx.stream, ctx.ref_off, ctx.ref_entries, off)) |da| {
                    if (ctx.by_addr.get(da)) |bi| {
                        if (dropsCycle(ctx, bi)) continue;
                        // A symbol instance whose definition draws nothing gets no INSERT, as in the model walk.
                        if (emptyDefinition(ctx, bi)) continue;
                        if (omits_3d_only and ctx.blocks[bi].three_d_only) {
                            ctx.plan.hybrid_omitted += 1;
                            omitInstance(&ctx.blocks[bi].m3d, &ctx.blocks[bi].m3d.hybrid_plugin, root_off);
                            continue;
                        }
                        const def_ref = std.mem.readInt(u32, ctx.stream[off + 142 ..][0..4], .little);
                        var recs = if (ctx.tree.by_ref.get(def_ref)) |di|
                            try attributeRecords(ctx.gpa, ctx.stream, ctx.tree, ctx.formats, di, ci, ctx.att_missing_format, false)
                        else
                            std.ArrayList(u32).empty;
                        defer recs.deinit(ctx.gpa);
                        var bs = instancePlacement(ctx.stream, off, ctx.k, &ctx.plan.invalid_scales);
                        if (tiltedInPlan(ctx, bs)) continue;
                        const h = (try writeSymbolInsert(&body.writer, bs, &ctx.blocks[bi], "0", ctx.gen, recs.items.len != 0, owner, ctx.plan)) orelse {
                            ctx.blocks[bi].m3d.nonfinite += 1;
                            continue;
                        };
                        noteInsert(&ctx.blocks[bi], bs);
                        bs.parent = ctx.cur_block;
                        bs.child = bi;
                        try ctx.placements.append(ctx.gpa, bs);
                        ctx.blocks[bi].placed += 1;
                        if (recs.items.len != 0) {
                            const at = attribAnchor(ctx.stream, ctx.tree, ctx.tree.by_ref.get(def_ref), bs);
                            try writeAttribs(&body.writer, ctx.stream, ctx.tree, recs.items, ctx.formats, h, "0", at[0], at[1], at[2], attrib_height_mm * ctx.k, ctx.gen, ctx.att_stats);
                            try writeSeqend(&body.writer, "0", h, ctx.gen);
                            ctx.att_instances.* += 1;
                            if (ctx.attrib_nodes) |m| try m.put(ctx.gpa, off, {});
                            try noteAttribKey(ctx, ctx.tree.by_off.get(root_off), ctx.tree.by_ref.get(def_ref), off, recs.items);
                        }
                        ctx.written[15] += 1;
                        n += 1;
                    }
                }
                continue;
            }
            if (projects and pluginDrawnSolid(ctx.tree, ctx.stream, root, ci)) {
                n += try emitPlanSolid(&body.writer, ctx, treeEdge(ctx.tree, ctx.stream, ci), owner, &cover);
                continue;
            }
            if (td == extrude_node or td == csg_tree_node) {
                ctx.declined_solid.* += 1;
                continue;
            }
            if (solidGroup(td)) {
                ctx.declined_body.* += 1;
                continue;
            }
            const size = @as(usize, std.mem.readInt(u32, ctx.stream[off..][0..4], .little));
            const edge = Edge{ .owner = 0, .off = off, .td = td, .size = size };
            if (zeroLine(ctx.stream, edge, ctx.k)) {
                ctx.declined_zero.* += 1;
                continue;
            }
            if (unstrokedLine(ctx.stream, edge, ctx.class_record)) {
                ctx.unstroked_lines.* += 1;
                continue;
            }
            if (ctx.match and weightless(ctx.stream, edge, ctx.class_record) == .nothing) continue;
            if (td == 21 and polygons.count() != 0) if (try plainPolylineKey(ctx, ci, block_owner)) |k| if (polygons.contains(k)) {
                ctx.plugin_same_text.* += 1;
                continue;
            };
            // A curve takes the SPLINE forms of a curve in the other block writers. Its WIPEOUT,
            // if any, comes from `pluginMasks` with the other fills of the plug-in.
            if (try emitBlockCurve(&body.writer, ctx, edge, owner, false)) |c| {
                if (solidFill(ctx.stream, off, ctx.class_record)) pieces.items[pieces.items.len - 1].fill = edge;
                n += c;
                continue;
            }
            // A box filled black in its foreground colour is a SOLID alone (`foregroundBox`).
            var corners: [4]Pt = undefined;
            if (foregroundBox(ctx.stream, edge, ctx.k, &corners)) {
                try emitSolid(&body.writer, "0", nodeLineweight(ctx.stream, edge, ctx.class_record), 7, &corners, 0, ctx.gen, owner);
                for (corners) |p| try growRec(ctx.bbox, ctx.ext, p.x, p.y);
                ctx.written[td] += 1;
                n += 1;
                continue;
            }
            // An image the walk reaches is an IMAGE of the block, as Vectorworks writes the 2
            // images of a sheet's title block. The plug-in's other images sit in groups the
            // walk leaves out.
            if (td == unsup_nodes.paint_type) if (ctx.cx) |cx| switch (unsup_nodes.decodeAt(ctx.stream, off, .{})) {
                .image => |m| {
                    const sc = CompleteScope{ .layer = null, .root = 0, .owner = owner };
                    if (try cx.imageWith(&body.writer, ctx, &sc, edge, m, "0", owner, false)) {
                        ctx.written[td] += 1;
                        n += 1;
                        continue;
                    }
                },
                else => {},
            };
            ent.clearRetainingCapacity();
            const nn_before = ctx.nn.*;
            const ext_before = if (ctx.ext) |e| e.prims.items.len else 0;
            if (try emitNode(&ent.writer, ctx.stream, edge, if (td == text_node) DimText{ .upright = true } else null, "0", nodeLineweight(ctx.stream, edge, ctx.class_record), nodePen(ctx.stream, edge, ctx.class_record), ctx.match, ctx.points, ctx.nn, ctx.bbox, ctx.ext, ctx.size_bad, ctx.curve_bad, ctx.gen, ctx.k, ctx.ascent, 0, owner, false)) {
                _ = try blockMarkers(&ent.writer, ctx, edge, owner);
                const plain = if (td == 21) try plainPolylineKey(ctx, ci, owner) else null;
                if ((try seen.getOrPut(try sameTextKey(ctx.gpa, ent.written(), plain))).found_existing) {
                    if (ctx.ext) |e| e.prims.shrinkRetainingCapacity(ext_before);
                    ctx.plugin_same_text.* += 1;
                    // A dropped node with a colour fill keeps its text. The app draws its outline
                    // after its fill, and the fill would hide the earlier outline.
                    if (solidFill(ctx.stream, off, ctx.class_record) or blackForeground(ctx.stream, edge)) {
                        const h = hatchOutline(ctx.stream, edge, ctx.k, ctx.class_record, ctx.mask_points);
                        if (h != null and h.?.colour != null) {
                            pieces.items[pieces.items.len - 1].fill = edge;
                            pieces.items[pieces.items.len - 1].dropped = ctx.nn.* - nn_before;
                            try body.writer.writeAll(ent.written());
                        }
                    }
                    ctx.nn.* = nn_before;
                    continue;
                }
                const piece = &pieces.items[pieces.items.len - 1];
                if (solidFill(ctx.stream, off, ctx.class_record) or blackForeground(ctx.stream, edge) or blockGradient(ctx, edge) != null) piece.fill = edge;
                try body.writer.writeAll(ent.written());
                if (key == null or try newPattern(&seen, ctx.stream, ctx.tree, off, key.?))
                    try patternFill(&body.writer, ctx, edge, owner);
                ctx.written[td] += 1;
                n += 1;
                continue;
            }
            if (isPrGroup(td) and queue.items.len < 1 << 20) {
                try queue.append(ctx.gpa, ci);
                if (ctx.groups != null and td == 11) {
                    var b = BlockDef{ .addr = off, .container = true };
                    b.record_handle = ctx.gen.take();
                    b.block_handle = ctx.gen.take();
                    b.end_handle = ctx.gen.take();
                    groupPlaceholder(&b, ci);
                    try gindex.put(ci, gdefs.items.len);
                    try gdefs.append(ctx.gpa, .{ .node = ci, .def = b, .text = &.{} });
                    pieces.items[pieces.items.len - 1].sub = ci;
                    try qgroup.append(ctx.gpa, ci);
                } else try qgroup.append(ctx.gpa, group);
            }
        }
    }
    const masks = try pluginMasks(ctx, pieces.items);
    const coloured = blk: {
        for (pieces.items) |p| {
            if (p.fill) |e| {
                if (foregroundArc(ctx.stream, e, ctx.k) != null or blockGradient(ctx, e) != null) break :blk true;
                const h = hatchOutline(ctx.stream, e, ctx.k, ctx.class_record, ctx.mask_points) orelse continue;
                if (h.colour != null) break :blk true;
            }
        }
        break :blk false;
    };
    // Filled pieces follow the native stream order. Unfilled blocks retain their walk order.
    const sorted = masks != 0 or coloured;
    if (!sorted and ctx.groups == null) {
        try w.writeAll(body.written());
        return n;
    }
    const text = body.written();
    for (pieces.items, 0..) |*p, i| p.end = if (i + 1 < pieces.items.len) pieces.items[i + 1].start else text.len;
    // A group is drawn when a piece in it, or in a group under it, writes text. The walk visits
    // a group after the piece that places it, so the reverse walk order meets the inner pieces
    // first.
    var drawn = std.AutoHashMap(u32, void).init(ctx.gpa);
    defer drawn.deinit();
    if (ctx.groups != null) {
        var i = pieces.items.len;
        while (i > 0) {
            i -= 1;
            const p = pieces.items[i];
            const writes = if (p.sub != Tree.no_node) drawn.contains(p.sub) else p.end > p.mark_end;
            if (writes and p.group != root) try drawn.put(p.group, {});
        }
    }
    if (sorted) std.mem.sort(Piece, pieces.items, {}, struct {
        pub fn lt(_: void, a: Piece, b: Piece) bool {
            return a.off < b.off;
        }
    }.lt);
    try writePieces(w, ctx, pieces.items, text, root, sorted, &drawn, gdefs.items, &gindex, &seen, &n);
    const out = ctx.groups orelse return n;
    for (gdefs.items) |*g| {
        if (!drawn.contains(g.node)) continue;
        var gb: std.Io.Writer.Allocating = .init(ctx.gpa);
        defer gb.deinit();
        try writePieces(&gb.writer, ctx, pieces.items, text, g.node, sorted, &drawn, gdefs.items, &gindex, &seen, &n);
        try out.append(ctx.gpa, .{ .node = g.node, .def = g.def, .text = try gb.toOwnedSlice() });
    }
    return n;
}

/// Write the pieces of `group`, the plug-in root or one of its td11 groups. A piece that places
/// a drawn group writes the group's INSERT. `sorted` pieces write their masks and hatches.
///
/// `n` is the caller's entity count, which already holds each piece's outline: a piece that
/// leaves its outline out takes it off there.
///
/// A piece whose outline `entityKey` dropped writes its fill and its outline when the fill's
/// own text is new. A drain plug-in measured holds a td 5 and a td 21 plate with the same 4
/// corners in each of 22 groups. Only the plate holds the slot contours.
fn writePieces(
    w: anytype,
    ctx: *const DefWalk,
    pieces: []const Piece,
    text: []const u8,
    group: u32,
    sorted: bool,
    drawn: *const std.AutoHashMap(u32, void),
    gdefs: []const GroupBlock,
    gindex: *const std.AutoHashMap(u32, usize),
    seen: *std.AutoHashMap(u64, void),
    n: *usize,
) !void {
    var hatch: std.Io.Writer.Allocating = .init(ctx.gpa);
    defer hatch.deinit();
    // The marker comes before the fill, so `PlanWriter.tagBody` tags the fill with its own node.
    for (pieces) |p| {
        if (p.group != group) continue;
        if (p.sub != Tree.no_node) {
            if (!drawn.contains(p.sub)) continue;
            try w.writeAll(text[p.start..p.mark_end]);
            const pl = Placement{ .parent = null, .child = 0, .m = .{ 1, 0, 0, 0, 1, 0, 0, 0, 1 }, .t = .{ 0, 0, 0 }, .k = ctx.k };
            // A group that owns its records carries them as ATTRIBs, as a group of a layer does
            // (`Complete.group`). The groups of a Section-Elevation Marker hold their Marker and
            // WhichOne record first, and the reference writes both on each group's INSERT.
            var recs = if (groupOwnsRecords(ctx.tree, p.sub))
                try attributeRecords(ctx.gpa, ctx.stream, ctx.tree, ctx.formats, p.sub, p.sub, ctx.att_missing_format, true)
            else
                std.ArrayList(u32).empty;
            defer recs.deinit(ctx.gpa);
            const h = try writeInsertPlaced(w, pl, gdefs[gindex.get(p.sub).?].def.name(), "0", ctx.gen, recs.items.len != 0, p.owner);
            if (recs.items.len != 0) {
                const at = attribAnchor(ctx.stream, ctx.tree, p.sub, pl);
                try writeAttribs(w, ctx.stream, ctx.tree, recs.items, ctx.formats, h, "0", at[0], at[1], at[2], attrib_height_mm * ctx.k, ctx.gen, ctx.att_stats);
                try writeSeqend(w, "0", h, ctx.gen);
                ctx.att_instances.* += 1;
            }
            try w.writeAll(text[p.mark_end..p.end]);
            n.* += 1;
            continue;
        }
        if (!sorted) {
            try w.writeAll(text[p.start..p.end]);
            continue;
        }
        try w.writeAll(text[p.start..p.mark_end]);
        if (p.masked or p.white) {
            const e = p.fill.?;
            n.* += if (p.white) try emitWhiteHoles(w, ctx, e, p.owner) else try emitMask(w, ctx, e, p.owner, null);
            if (unstroked(ctx.stream, e, ctx.class_record)) {
                ctx.unstroked.* += 1;
                ctx.written[e.td] -= 1;
                n.* -= 1;
                continue;
            }
            if (weightless(ctx.stream, e, ctx.class_record) == .fill) {
                ctx.written[e.td] -= 1;
                n.* -= 1;
                continue;
            }
        } else if (p.fill) |e| {
            hatch.clearRetainingCapacity();
            const hatched_before = ctx.hatched.*;
            const h = try emitBlockHatch(&hatch.writer, ctx, e, p.owner);
            const repeated = h != 0 and (try seen.getOrPut(try entityKey(ctx.gpa, hatch.written()))).found_existing;
            if (p.dropped) |nn| {
                if (h == 0 or repeated) {
                    ctx.hatched.* = hatched_before;
                    continue;
                }
                ctx.plugin_same_text.* -= 1;
                ctx.nn.* += nn;
                ctx.written[e.td] += 1;
                n.* += 1;
            }
            try w.writeAll(hatch.written());
            n.* += h;
            if (h != 0 and weightless(ctx.stream, e, ctx.class_record) == .fill) {
                ctx.written[e.td] -= 1;
                n.* -= 1;
                continue;
            }
        }
        try w.writeAll(text[p.mark_end..p.end]);
    }
}

/// A td11 group of a plug-in that `emitPluginDefinition` writes as a block, with its body text.
/// The block name is `groupPlaceholder` of `node` until `nameGroups` gives it its number.
pub const GroupBlock = struct { node: u32, def: BlockDef, text: []u8 };

/// Byte 0xff never occurs in UTF-8, so a name decoded from the source never holds this text.
pub const group_mark = "\xffGroup ";

pub fn groupPlaceholder(b: *BlockDef, node: u32) void {
    b.name_len = (std.fmt.bufPrint(&b.name_buf, group_mark ++ "{d}\xff", .{node}) catch unreachable).len;
    b.base_len = b.name_len;
}

/// The last node of the subtree of `i`, in stream order.
fn subtreeLast(tree: *const Tree, i: u32) u32 {
    var at = i;
    while (true) {
        var last: u32 = Tree.no_node;
        var it = tree.all(at);
        while (it.next_()) |c| last = c;
        if (last == Tree.no_node) return at;
        at = last;
    }
}

/// The nearest symbol definition (td16) that holds node `i`, or null.
fn symbolDefinitionOf(tree: *const Tree, i: u32) ?u32 {
    var p = tree.parent[i];
    while (p != Tree.no_node) : (p = tree.parent[p]) {
        if (tree.td[p] == 16) return p;
    }
    return null;
}

/// Where symbol definition `d` is first used: the lowest node of a td15 instance of `d` outside
/// definitions. An instance inside another definition counts at that definition's first use.
/// Null when no instance reaches a layer. `uses` maps each definition to its instances, `memo`
/// holds the answers so far, and a definition under evaluation reads as unused.
fn firstUse(tree: *const Tree, uses: *const std.AutoHashMap(u32, std.ArrayList(u32)), memo: *std.AutoHashMap(u32, ?u32), d: u32) !?u32 {
    if (memo.get(d)) |m| return m;
    try memo.put(d, null);
    var best: ?u32 = null;
    if (uses.get(d)) |list| for (list.items) |j| {
        const at = if (symbolDefinitionOf(tree, j)) |outer| try firstUse(tree, uses, memo, outer) else j;
        if (at) |a| best = if (best) |b| @min(a, b) else a;
    };
    try memo.put(d, best);
    return best;
}

/// Number the group blocks of `blocks` across the document: 'Group', then 'Group-1' and on, in
/// the order each group ends in the stream. A group on a layer ends with its content. A group in
/// a symbol definition ends where the symbol is first used (`firstUse`), and groups of one
/// definition follow the order their content ends. An inner group that ends with its
/// outer group takes the lower number, as the door-a groups of building.door.free do. A number
/// whose name another block already holds is skipped. Returns the block index of each group node,
/// for `writeGroupNames`.
fn assignGroupNames(gpa: Allocator, tree: *const Tree, stream: []const u8, blocks: []BlockDef) !std.AutoHashMap(u32, usize) {
    const G = struct { node: u32, at: u32, last: u32, depth: u32, bi: usize };
    var gs = std.ArrayList(G).empty;
    defer gs.deinit(gpa);
    var uses = std.AutoHashMap(u32, std.ArrayList(u32)).init(gpa);
    defer {
        var it = uses.valueIterator();
        while (it.next()) |l| l.deinit(gpa);
        uses.deinit();
    }
    var memo = std.AutoHashMap(u32, ?u32).init(gpa);
    defer memo.deinit();
    for (tree.td, 0..) |t, j| {
        if (t != 15) continue;
        const d = instanceTarget(tree, stream, @intCast(j)) orelse continue;
        const e = try uses.getOrPut(d);
        if (!e.found_existing) e.value_ptr.* = .empty;
        try e.value_ptr.append(gpa, @intCast(j));
    }
    for (blocks, 0..) |*b, bi| {
        const nm = b.name();
        if (!std.mem.startsWith(u8, nm, group_mark)) continue;
        const node = try std.fmt.parseInt(u32, nm[group_mark.len .. nm.len - 1], 10);
        var depth: u32 = 0;
        var p = tree.parent[node];
        while (p != Tree.no_node) : (p = tree.parent[p]) depth += 1;
        const last = subtreeLast(tree, node);
        const def_use = if (symbolDefinitionOf(tree, node)) |d| try firstUse(tree, &uses, &memo, d) else null;
        try gs.append(gpa, .{ .node = node, .at = def_use orelse last, .last = last, .depth = depth, .bi = bi });
    }
    std.mem.sort(G, gs.items, {}, struct {
        pub fn lt(_: void, a: G, b: G) bool {
            if (a.at != b.at) return a.at < b.at;
            return a.last < b.last or (a.last == b.last and a.depth > b.depth);
        }
    }.lt);
    var names = std.AutoHashMap(u32, usize).init(gpa);
    errdefer names.deinit();
    var n: usize = 0;
    for (gs.items) |g| {
        try names.put(g.node, g.bi);
        const b = &blocks[g.bi];
        while (true) : (n += 1) {
            const nb = if (n == 0) std.fmt.bufPrint(&b.name_buf, "Group", .{}) else std.fmt.bufPrint(&b.name_buf, "Group-{d}", .{n});
            b.name_len = (nb catch unreachable).len;
            const taken = for (blocks) |*o| {
                if (o != b and std.ascii.eqlIgnoreCase(o.name(), b.name())) break true;
            } else false;
            if (!taken) break;
        }
        n += 1;
        b.base_len = b.name_len;
    }
    return names;
}

/// Write `text` to `w` with each `groupPlaceholder` name replaced by the name `assignGroupNames` gave it.
fn writeGroupNames(w: *Io.Writer, text: []const u8, blocks: []const BlockDef, names: *const std.AutoHashMap(u32, usize)) !void {
    var at: usize = 0;
    while (std.mem.indexOfPos(u8, text, at, group_mark)) |m| {
        const close = std.mem.indexOfScalarPos(u8, text, m + group_mark.len, 0xff) orelse return error.GroupPlaceholder;
        const node = try std.fmt.parseInt(u32, text[m + group_mark.len .. close], 10);
        try writeChunked(w, text[at..m]);
        try w.writeAll(blocks[names.get(node) orelse return error.GroupPlaceholder].name());
        at = close + 1;
    }
    try writeChunked(w, text[at..]);
}

/// `text` with each `groupPlaceholder` name replaced, owned by the caller.
pub fn nameGroups(gpa: Allocator, tree: *const Tree, stream: []const u8, blocks: []BlockDef, text: []const u8) ![]u8 {
    var names = try assignGroupNames(gpa, tree, stream, blocks);
    defer names.deinit();
    var aw = try std.Io.Writer.Allocating.initCapacity(gpa, text.len);
    errdefer aw.deinit();
    try writeGroupNames(&aw.writer, text, blocks, &names);
    return aw.toOwnedSlice();
}

/// The DXF text of one node of a plug-in, at `start..end` of the walk's buffer. The walk records
/// `start` before it visits the node, and `end` is the next piece's `start`. `start..mark_end`
/// holds the node's `markChild` marker. `fill` is the node's edge when the node has `solidFill`.
const Piece = struct {
    off: usize,
    start: usize,
    mark_end: usize = 0,
    end: usize = 0,
    fill: ?Edge = null,
    masked: bool = false,
    /// The node is a `whiteHoleOwner`.
    white: bool = false,
    /// The count that `emitNode` added to `nn` for a node whose outline `entityKey` dropped.
    /// The piece holds the outline's text when the node has a colour fill.
    dropped: ?usize = null,
    /// The group block the piece sits in, or the plug-in root.
    group: u32 = Tree.no_node,
    /// The td11 that the piece places, when it is a group block.
    sub: u32 = Tree.no_node,
    /// The record handle of `group`, the group 330 of the piece's entities.
    owner: u32 = 0,
};

/// Sets `masked` on each piece whose node `maskOutline` accepts in `.block` scope. Returns the
/// count. The caller writes the pieces in stream offset order, the order the app draws a plug-in
/// in, with a `WIPEOUT` before each masked piece.
///
/// A table plug-in measured holds its white td 4 top after two groups of white td 5 chair
/// rails, and the rails run under the top. The app draws the top over the rails. The app also
/// draws a plug-in's fill over entities of other blocks written before the block's `INSERT`:
/// a cabinet plug-in measured holds a white td 5 with fill pattern 1 two td 11 groups below the
/// plug-in, and the app draws it over an earlier `INSERT`.
/// A node that `pluginKey` or `entityKey` drops writes no piece, so it gets no mask. The
/// `.wall` scope was measured on wall polygons, and no reference measures a plug-in in a
/// wall.
fn pluginMasks(ctx: *const DefWalk, pieces: []Piece) !usize {
    var masks: usize = 0;
    for (pieces) |*p| {
        if (p.dropped != null) continue;
        const e = p.fill orelse continue;
        // A gradient that reads is its `HATCH` (`emitBlockHatch`), never a white mask.
        if (blockGradient(ctx, e) != null) continue;
        if (whiteHoleOwner(ctx.stream, e, ctx.class_record)) {
            p.white = true;
            masks += 1;
            continue;
        }
        if (maskOutline(ctx.stream, e, ctx.k, ctx.class_record, null, ctx.mask_points) == null) continue;
        p.masked = true;
        masks += 1;
    }
    return masks;
}

/// The symbol instances (15) and nested plug-ins (86) that `emitPluginDefinition` reaches
/// in the plug-in at tree index `root` and does not skip by key. The block scan creates
/// blocks for these only, so the grouped twin of a nested plug-in gets no block.
fn pluginReached(gpa: Allocator, stream: []const u8, tree: *const Tree, root: u32, out: *std.ArrayList(u32)) !void {
    const omits_data = pluginOmitsData(tree, stream, root);
    const skips_components = pluginDraws2d(tree, stream, root);
    var seen = std.AutoHashMap(u64, void).init(gpa);
    defer seen.deinit();
    var queue = std.ArrayList(u32).empty;
    defer queue.deinit(gpa);
    try queue.append(gpa, root);
    var qi: usize = 0;
    while (qi < queue.items.len) : (qi += 1) {
        var children = tree.children(queue.items[qi]);
        while (children.next_()) |ci| {
            const td = tree.td[ci];
            if (td == 0 or td == text_node) continue;
            if (hiddenAtMedium(stream, tree.off[ci], td)) continue;
            if (omits_data and pluginDataGroup(tree, stream, ci)) continue;
            if (skips_components and topViewGroup(tree, stream, ci)) continue;
            const key = if (td == parametric_node) pluginNestedKey(stream, tree, ci) else pluginKey(stream, tree.off[ci], td);
            if (key) |kk| {
                if ((try seen.getOrPut(kk)).found_existing) continue;
            }
            switch (td) {
                parametric_node, 15 => try out.append(gpa, ci),
                extrude_node, 34, 38, 40, csg_tree_node => {},
                else => if (isPrGroup(td) and queue.items.len < 1 << 20) try queue.append(gpa, ci),
            }
        }
    }
}

/// Whether a plug-in object's block would hold an entity, decided before any block is
/// written, so that a plug-in that draws nothing gets no `BLOCK` and no `INSERT`.
/// For 85 plug-ins measured that hold only extrusions and CSG trees, an empty `INSERT` would
/// add a model-space entity the reference does not have.
///
/// It runs the rules of `emitPluginDefinition` with `emitNode` writing to a discarding
/// writer and scratch counters. It leaves out the duplicate skips: a skipped node has an
/// earlier twin in the same plug-in, which the probe judges the same way.
pub const PluginProbe = struct {
    gpa: Allocator,
    stream: []const u8,
    tree: *const Tree,
    ref_off: usize,
    ref_entries: usize,
    def_offs: *const std.AutoHashMap(u64, usize),
    points: []Pt,
    k: f64,
    memo: std.AutoHashMapUnmanaged(usize, bool) = .empty,
    /// The export whose plug-in blocks leave out the nodes of hidden classes, as
    /// `PlanWriter.tagBody` does. 38 truss plug-ins measured, whose plan is a WIPEOUT and an
    /// MTEXT of a hidden class and an instance of a 3D-only symbol, have no block and no INSERT
    /// in their match reference.
    hidden_classes: ?*const Complete = null,

    pub fn deinit(self: *PluginProbe) void {
        self.memo.deinit(self.gpa);
    }

    pub fn draws(self: *PluginProbe, off: usize, depth: u8) anyerror!bool {
        if (self.memo.get(off)) |v| return v;
        const solid = if (self.tree.by_off.get(off)) |i| pluginIn3dComponent(self.tree, i) else false;
        const v = !solid and try self.walk(off, depth);
        try self.memo.put(self.gpa, off, v);
        return v;
    }

    pub fn walk(self: *PluginProbe, off: usize, depth: u8) anyerror!bool {
        if (depth > 16) return false;
        const root = self.tree.by_off.get(off) orelse return false;
        var gen = HandleGen{};
        var nn: usize = 0;
        var bbox = [4]f64{ 0, 0, 0, 0 };
        var size_bad = [_]usize{0} ** 128;
        var curve_bad: usize = 0;
        var buf: [256]u8 = undefined;
        var sink = std.Io.Writer.Discarding.init(&buf);
        const omits_data = pluginOmitsData(self.tree, self.stream, root);
        const skips_components = pluginDraws2d(self.tree, self.stream, root);
        const projects = pluginProjects(self.tree, self.stream, root);
        var stack = std.ArrayList(u32).empty;
        defer stack.deinit(self.gpa);
        try stack.append(self.gpa, root);
        while (stack.pop()) |top| {
            var children = self.tree.children(top);
            while (children.next_()) |ci| {
                const td = self.tree.td[ci];
                if (self.hidden_classes) |cx| if (cx.classHidden(self.tree.off[ci]) orelse false) continue;
                if (projects and pluginDrawnSolid(self.tree, self.stream, root, ci)) {
                    var g = PlanGeom{};
                    defer g.deinit(self.gpa);
                    var why: PlanDecline = .other_solid;
                    const ok = if (td == extrude_node)
                        try projectExtrusion(self.gpa, &g, self.stream, self.tree, self.tree.off[ci], self.k, &why) != 0
                    else
                        try projectQPoly(self.gpa, &g, self.stream, self.tree.off[ci], self.k, &why);
                    if (ok and g.polylines() + g.lines.items.len != 0) return true;
                    continue;
                }
                if (td == 0 or td == text_node or solidGroup(td)) continue;
                if (omits_data and pluginDataGroup(self.tree, self.stream, ci)) continue;
                const coff = self.tree.off[ci];
                if (skips_components and topViewGroup(self.tree, self.stream, ci)) continue;
                if (td == parametric_node) {
                    if (try self.draws(coff, depth + 1)) return true;
                    continue;
                }
                if (td == 15) {
                    const da = symbolDefAddr(self.stream, self.ref_off, self.ref_entries, coff) orelse continue;
                    const def = self.def_offs.get(da) orelse continue;
                    // `emitPluginDefinition` leaves this instance out. When the export keeps hidden
                    // classes, the block still holds the hidden-class text that this walk skips.
                    if (self.hidden_classes != null and skips_components and definitionDraws3dOnly(self.tree, def)) continue;
                    return true;
                }
                const size = @as(usize, std.mem.readInt(u32, self.stream[coff..][0..4], .little));
                const edge = Edge{ .owner = 0, .off = coff, .td = td, .size = size };
                if (zeroLine(self.stream, edge, self.k)) continue;
                if (try emitNode(&sink.writer, self.stream, edge, null, "0", -3, null, false, self.points, &nn, &bbox, null, &size_bad, &curve_bad, &gen, self.k, text_ascent_default, 0, 0, false)) return true;
                if (isPrGroup(td)) try stack.append(self.gpa, ci);
            }
        }
        return false;
    }
};

/// Applies the same class/range/locality filters as `points` and reports which
/// one rejected the run. Kept in one place so both exporters agree.
fn keepRun(
    d: []const u8,
    r: Sub,
    triples: usize,
    opts: PointOptions,
    skipped_unit: *usize,
    skipped_wild: *usize,
    skipped_scattered: *usize,
) !bool {
    var max_abs: f64 = 0;
    var wild = false;
    for (0..triples) |k| {
        const off = r.start + k * 24;
        inline for (0..3) |c| {
            const v = readDouble(d, off + c * 8);
            const a = @abs(v);
            if (a > max_abs) max_abs = a;
            if (!std.math.isFinite(v) or a > 1.0e6) wild = true;
        }
    }
    if (wild) {
        skipped_wild.* += 1;
        return false;
    }
    if (max_abs < 2.0 and !opts.include_unit) {
        skipped_unit.* += 1;
        return false;
    }
    var lo = Vec3{ .x = std.math.inf(f64), .y = std.math.inf(f64), .z = std.math.inf(f64) };
    var hi = Vec3{ .x = -std.math.inf(f64), .y = -std.math.inf(f64), .z = -std.math.inf(f64) };
    var small_steps: usize = 0;
    for (0..triples) |k| {
        const off = r.start + k * 24;
        const p = Vec3{
            .x = readDouble(d, off),
            .y = readDouble(d, off + 8),
            .z = readDouble(d, off + 16),
        };
        lo.x = @min(lo.x, p.x);
        lo.y = @min(lo.y, p.y);
        lo.z = @min(lo.z, p.z);
        hi.x = @max(hi.x, p.x);
        hi.y = @max(hi.y, p.y);
        hi.z = @max(hi.z, p.z);
        if (k > 0) {
            const prev = Vec3{
                .x = readDouble(d, off - 24),
                .y = readDouble(d, off - 16),
                .z = readDouble(d, off - 8),
            };
            const step = @sqrt((p.x - prev.x) * (p.x - prev.x) +
                (p.y - prev.y) * (p.y - prev.y) +
                (p.z - prev.z) * (p.z - prev.z));
            if (step <= opts.max_step) small_steps += 1;
        }
    }
    const extent = @max(hi.x - lo.x, @max(hi.y - lo.y, hi.z - lo.z));
    const step_frac = @as(f64, @floatFromInt(small_steps)) / @as(f64, @floatFromInt(triples - 1));
    if (extent > opts.max_extent or step_frac < 0.9) {
        skipped_scattered.* += 1;
        return false;
    }
    return true;
}

pub fn testArcNode(buf: []u8, size: usize, p1: [2]f64, p2: [2]f64, c: [2]f64, a_end: f64, sweep: f64) void {
    @memset(buf, 0);
    const b: usize = if (size == 210) 4 else 0;
    const vals = [_]f64{ p1[0], p1[1], p2[0], p2[1], c[0], c[1], a_end, sweep };
    for (vals, 0..) |v, i| std.mem.writeInt(u64, buf[b + 140 + 8 * i ..][0..8], @bitCast(v), .little);
}

test "sheetShownLayers: an active sheet shows the layers its viewports list as visible, and none without a viewport" {
    const a = std.testing.allocator;
    const Vp = struct {
        pub fn put(s: *TestStream, layers: []const [2]i32, classes: usize) !void {
            const vp = try s.node(0x35a + 8 * (layers.len + classes), 122);
            std.mem.writeInt(u16, s.buf.items[vp + 0x356 ..][0..2], @intCast(layers.len), .little);
            std.mem.writeInt(u16, s.buf.items[vp + 0x358 ..][0..2], @intCast(classes), .little);
            for (layers, 0..) |l, k| {
                const e = vp + 0x35a + 8 * k;
                std.mem.writeInt(u32, s.buf.items[e..][0..4], @intCast(l[0]), .little);
                std.mem.writeInt(i16, s.buf.items[e + 4 ..][0..2], @intCast(l[1]), .little);
                std.mem.writeInt(u16, s.buf.items[e + 6 ..][0..2], 1, .little);
            }
        }
    };
    var s = TestStream{};
    defer s.deinit();
    // annotation.sheet.multiple: layer refs 9 and 11; each sheet's viewport shows one of them.
    const sheet1 = try s.node(128, 31);
    try Vp.put(&s, &.{ .{ 9, 0 }, .{ 11, -1 } }, 1);
    try s.end();
    const sheet2 = try s.node(128, 31);
    try Vp.put(&s, &.{ .{ 9, -1 }, .{ 11, 0 } }, 1);
    try s.end();
    const empty = try s.node(128, 31);
    try s.end();
    var tree = try parseTree(a, s.buf.items);
    defer testFreeTree(&tree);
    for ([_]struct { sheet: usize, shown: ?u32 }{ .{ .sheet = sheet1, .shown = 9 }, .{ .sheet = sheet2, .shown = 11 }, .{ .sheet = empty, .shown = null } }) |c| {
        var shown = std.AutoHashMap(u32, void).init(a);
        defer shown.deinit();
        try std.testing.expect(try sheetShownLayers(s.buf.items, &tree, c.sheet, &shown));
        try std.testing.expectEqual(@as(usize, if (c.shown != null) 1 else 0), shown.count());
        if (c.shown) |r| try std.testing.expect(shown.contains(r));
    }
    // A viewport whose lists do not fill its node is not read, and the caller keeps every layer.
    var t = TestStream{};
    defer t.deinit();
    const bad = try t.node(128, 31);
    const vp = try t.node(0x35a + 16, 122);
    std.mem.writeInt(u16, t.buf.items[vp + 0x356 ..][0..2], 1, .little);
    try t.end();
    var tree2 = try parseTree(a, t.buf.items);
    defer testFreeTree(&tree2);
    var shown = std.AutoHashMap(u32, void).init(a);
    defer shown.deinit();
    try std.testing.expect(!try sheetShownLayers(t.buf.items, &tree2, bad, &shown));
}

test "projectExtrusion: a plate profile with slots writes its outline and slots, and none of the lattice pieces' shared edges" {
    const a = std.testing.allocator;
    var s = TestStream{};
    defer s.deinit();
    const ex = try s.extrude(.{ 0, 0, -15 });
    // Two lattice pieces that tile the plate. Their shared edge at x = 50 is no edge of the solid.
    _ = try s.lattice(&.{ .{ 0, 0, 0 }, .{ 50, 0, 0 }, .{ 50, 40, 0 }, .{ 0, 40, 0 } }, .{ 0, 0, 15 });
    _ = try s.lattice(&.{ .{ 50, 0, 0 }, .{ 100, 0, 0 }, .{ 100, 40, 0 }, .{ 50, 40, 0 } }, .{ 0, 0, 15 });
    _ = try s.profile(&.{ .{ 0, 0, 0 }, .{ 100, 0, 0 }, .{ 100, 40, 0 }, .{ 0, 40, 0 } });
    for ([2]f64{ 20, 70 }) |x| {
        // A slot 10 wide with round ends: corner, radius, corner on each end.
        _ = try s.profile(&.{ .{ x, 10, 0 }, .{ x + 5, 5, 4 }, .{ x + 10, 10, 0 }, .{ x + 10, 30, 0 }, .{ x + 5, 35, 4 }, .{ x, 30, 0 } });
    }
    try s.end();
    var tree = try parseTree(a, s.buf.items);
    defer testFreeTree(&tree);
    var g = PlanGeom{};
    defer g.deinit(a);
    var why: PlanDecline = .other_solid;
    try std.testing.expectEqual(@as(usize, 1), try projectExtrusion(a, &g, s.buf.items, &tree, ex, 1, &why));
    try std.testing.expectEqual(@as(usize, 3), g.polylines());
    try std.testing.expectEqual(@as(usize, 0), g.lines.items.len);
    try std.testing.expectEqual(@as(usize, 4), g.polyline(0).len);
    for (g.pts.items) |q| try std.testing.expect(q.x != 50);
    for (1..3) |i| {
        const p = g.polyline(i);
        try std.testing.expectEqual(@as(usize, 4), p.len);
        var arcs: usize = 0;
        for (p) |q| {
            if (q.bulge != 0) {
                try std.testing.expectApproxEqAbs(@as(f64, 1), @abs(q.bulge), 1e-12);
                arcs += 1;
            }
        }
        try std.testing.expectEqual(@as(usize, 2), arcs);
    }
}

test "projectExtrusion: a profile seen edge-on writes its end segments and a side line per corner and per arc facet vertex" {
    const a = std.testing.allocator;
    const Case = struct { m: [9]f64, t: [3]f64, v: []const [3]f64, d: f64, want: []const f64 };
    const cases = [_]Case{
        // A drain channel. Profile x maps to plan
        // -y, profile y to z, and the extrusion runs 1000 mm along -x. The 180-degree trough
        // is 8 facets of 22.5 degrees, as in the app's plan image.
        .{
            .m = .{ 0, -1, 0, 0, 0, 1, -1, 0, 0 },
            .t = .{ 1000, -3118, -250 },
            .v = &.{ .{ -3288.215594, 96.016632, 0 }, .{ -3218, 25.801037, 4 }, .{ -3147.784406, 96.016632, 0 }, .{ -3147.784406, 234.581313, 0 }, .{ -3118, 235, 0 }, .{ -3118, 0, 0 }, .{ -3318, 0, 0 }, .{ -3318, 235, 0 }, .{ -3288.215594, 235, 0 } },
            .d = 1000,
            .want = &.{ 0, 29.784406, 35.129250, 50.350077, 73.129655, 100, 126.870345, 149.649923, 164.870750, 170.215594, 200 },
        },
        // Profile x maps to plan x. The arc from (10, 0) through (15, 5) to (10, 10) has facet
        // vertices at x = 10 + 5 sin(22.5 j) for j = 1..7. Two facet vertices of equal x give
        // one line.
        .{
            .m = .{ 1, 0, 0, 0, 0, 1, 0, -1, 0 },
            .t = .{ 0, 0, 0 },
            .v = &.{ .{ 0, 0, 0 }, .{ 10, 0, 0 }, .{ 15, 5, 4 }, .{ 10, 10, 0 }, .{ 0, 10, 0 } },
            .d = 40,
            .want = &.{ 0, 10, 11.913417, 13.535534, 14.619398, 15 },
        },
    };
    for (cases, 0..) |cs, ci| {
        var s = TestStream{};
        defer s.deinit();
        const ex = try s.extrude(cs.t);
        for (cs.m, 0..) |x, i| s.put(ex + 204 + 8 * i, x);
        var bottom: [9][3]f64 = undefined;
        for (cs.v, 0..) |q, i| bottom[i] = .{ q[0], q[1], 0 };
        _ = try s.lattice(bottom[0..cs.v.len], .{ 0, 0, cs.d });
        _ = try s.profile(cs.v);
        try s.end();
        var tree = try parseTree(a, s.buf.items);
        defer testFreeTree(&tree);
        var g = PlanGeom{};
        defer g.deinit(a);
        var why: PlanDecline = .other_solid;
        try std.testing.expectEqual(@as(usize, 1), try projectExtrusion(a, &g, s.buf.items, &tree, ex, 1, &why));
        try std.testing.expectEqual(@as(usize, 0), g.polylines());
        std.testing.expectEqual(2 + cs.want.len, g.lines.items.len) catch |err| {
            std.debug.print("case {d}: {any}\n", .{ ci, g.lines.items });
            return err;
        };
        // Side lines follow the two end segments, sorted by plan position.
        for (cs.want, g.lines.items[2..]) |w, l| {
            const along = if (ci == 0) l[0].y else l[0].x;
            try std.testing.expectApproxEqAbs(w, along, 1e-6);
            const moved = if (ci == 0) l[0].x - l[1].x else l[0].y - l[1].y;
            try std.testing.expectApproxEqAbs(cs.d, @abs(moved), 1e-6);
        }
    }
}

test "printedCoord and sameSegment: ends are one point when their {d:.6} text parses to one value" {
    const P = struct {
        pub fn text(buf: []u8, x: f64) []const u8 {
            return std.fmt.bufPrint(buf, "{d:.6}", .{x}) catch unreachable;
        }
        pub fn seg(x0: f64, y0: f64, x1: f64, y1: f64) PlanEdge {
            return printedEdge(.{ .a = .{ .x = x0, .y = y0 }, .b = .{ .x = x1, .y = y1 }, .pen = 0x0101, .lw = 2 });
        }
    };
    var b0: [400]u8 = undefined;
    var b1: [400]u8 = undefined;
    // Each row: two y values, their text, and whether the segments at those y values cover.
    const Row = struct { y0: f64, y1: f64, t0: []const u8, t1: []const u8, same: bool };
    const rows = [_]Row{
        .{ .y0 = 1.0000004, .y1 = 1.0000001, .t0 = "1.000000", .t1 = "1.000000", .same = true },
        // 2e-10 apart, on either side of the rounding point of the 6th decimal.
        .{ .y0 = 1.0000004999, .y1 = 1.0000005001, .t0 = "1.000000", .t1 = "1.000001", .same = false },
        .{ .y0 = -1.0000004999, .y1 = -1.0000005001, .t0 = "-1.000000", .t1 = "-1.000001", .same = false },
        .{ .y0 = -2.0000004, .y1 = -2.0000001, .t0 = "-2.000000", .t1 = "-2.000000", .same = true },
        .{ .y0 = -0.0000001, .y1 = 0.0000001, .t0 = "-0.000000", .t1 = "0.000000", .same = true },
        .{ .y0 = 0, .y1 = 0.001, .t0 = "0.000000", .t1 = "0.001000", .same = false },
        .{ .y0 = 0.0000004, .y1 = 0.0000006, .t0 = "0.000000", .t1 = "0.000001", .same = false },
    };
    for ([_]f64{ 0, 1e9, -1e9 }) |x| {
        for (rows) |r| {
            try std.testing.expectEqualStrings(r.t0, P.text(&b0, r.y0));
            try std.testing.expectEqualStrings(r.t1, P.text(&b1, r.y1));
            const c = P.seg(x, r.y0, x + 1000, r.y0);
            std.testing.expectEqual(r.same, sameSegment(c, P.seg(x, r.y1, x + 1000, r.y1))) catch |err| {
                std.debug.print("x {d} y {d} {d}\n", .{ x, r.y0, r.y1 });
                return err;
            };
            // Reversed ends.
            try std.testing.expectEqual(r.same, sameSegment(c, P.seg(x + 1000, r.y1, x, r.y1)));
        }
    }
    // At x 1e9 a LINE at y 0.001 and an edge at y 0 are distinct.
    try std.testing.expect(!sameSegment(P.seg(1000000000, 0, 1000001000, 0), P.seg(1000000000, 0.001, 1000001000, 0.001)));
    // 1e9 + 1e-7 rounds to the nearest double, 1000000000.0000001192, and prints as 1e9.
    try std.testing.expectEqualStrings("1000000000.000000", P.text(&b0, 1e9 + 1e-7));
    try std.testing.expect(sameSegment(P.seg(1e9 + 1e-7, 0, 1e9 + 1000, 0), P.seg(1e9, 0, 1e9 + 1000, 0)));
    try std.testing.expect(!sameSegment(P.seg(1e9 + 1e-6, 0, 1e9 + 1000, 0), P.seg(1e9, 0, 1e9 + 1000, 0)));
    try std.testing.expect(!sameSegment(P.seg(0, 0, 1000, 0), P.seg(0, 0, 1000, 0.000001)));
}

test "PlanCover: a straight edge covers a LINE, and an arc edge or the gap of an open polyline does not" {
    const a = std.testing.allocator;
    var g = PlanGeom{};
    defer g.deinit(a);
    // A closed square, and an open polyline whose segment from (10, 50) to (10, 60) is an arc.
    try g.addPolyline(a, &.{ .{ .x = 0, .y = 0 }, .{ .x = 10, .y = 0 }, .{ .x = 10, .y = 10 }, .{ .x = 0, .y = 10 } }, true);
    try g.addPolyline(a, &.{ .{ .x = 0, .y = 50 }, .{ .x = 10, .y = 50, .bulge = 1 }, .{ .x = 10, .y = 60 } }, false);
    var cover = PlanCover{};
    defer cover.deinit(a);
    try cover.addPolylines(a, &g, 0x0101, 2);
    const seg = struct {
        pub fn f(x0: f64, y0: f64, x1: f64, y1: f64) PlanEdge {
            return .{ .a = .{ .x = x0, .y = y0 }, .b = .{ .x = x1, .y = y1 }, .pen = 0x0101, .lw = 2 };
        }
    }.f;
    try std.testing.expect(cover.covered(seg(0, 0, 10, 0)));
    try std.testing.expect(cover.covered(seg(0, 0, 0, 10)));
    // The arc from (10, 50) to (10, 60) has the chord of a straight LINE.
    try std.testing.expect(!cover.covered(seg(10, 50, 10, 60)));
    // The open polyline has no edge from its last point back to its first.
    try std.testing.expect(!cover.covered(seg(10, 60, 0, 50)));
    try std.testing.expect(try cover.keepLine(a, seg(20, 0, 30, 0)));
    try std.testing.expect(!try cover.keepLine(a, seg(30, 0, 20, 0)));
}

test "definitionThreeDOnly: solids alone or beside an empty plug-in or an unresolved instance are 3D-only, and 2D is not" {
    const Kind = enum { three_d, hybrid, two_d, nested, plugin, qpoly, component_2d };
    // An empty plug-in adds nothing to `treeClassify`. The td15 of `nested` names no
    // definition. The emitters write no INSERT for it, so it adds nothing.
    const want = [_]bool{ true, false, false, true, true, true, true };
    for (std.enums.values(Kind), want) |kind, expect| {
        var s = TestStream{};
        defer s.deinit();
        const def = try s.node(min_node_size, 16);
        // The empty component group every measured definition holds first.
        const grp = try s.node(min_node_size, 11);
        s.buf.items[grp + 0x2f] = 0x12;
        if (kind == .component_2d) _ = try s.node(188, 3);
        try s.end();
        switch (kind) {
            .three_d, .hybrid, .nested, .plugin, .component_2d => {
                _ = try s.extrude(.{ 0, 0, 0 });
                _ = try s.lattice(&.{ .{ 0, 0, 0 }, .{ 1, 0, 0 }, .{ 1, 1, 0 } }, .{ 0, 0, 1 });
                // A box inside the extrusion is its profile, and leaves the definition 3D-only.
                _ = try s.node(188, 3);
                try s.end();
            },
            .two_d => _ = try s.node(188, 3),
            .qpoly => _ = try s.qpoly(&.{ .{ 0, 0, 0 }, .{ 1, 0, 0 }, .{ 1, 1, 0 } }),
        }
        switch (kind) {
            .hybrid => _ = try s.node(140, 2),
            .nested => _ = try s.node(280, 15),
            .plugin => {
                _ = try s.node(min_node_size, parametric_node);
                try s.end();
            },
            else => {},
        }
        try s.end();
        var tree = try parseTree(std.testing.allocator, s.buf.items);
        defer testFreeTree(&tree);
        std.testing.expectEqual(expect, definitionThreeDOnly(&tree, def)) catch |err| {
            std.debug.print("kind {s}\n", .{@tagName(kind)});
            return err;
        };
    }
}

test "emitDefinition: an instance in a reference cycle, or one whose reference names no td16, writes no INSERT" {
    const a = std.testing.allocator;
    const K = TestKid;
    // A tree passes when each INSERT names a block with an entity and the block INSERT graph
    // has no cycle. `polylines` holds
    // the plan POLYLINE of each 3D-only definition, and -1 skips the count for a 2D one.
    const Case = struct { name: []const u8, defs: []const []const K, group: bool = false, inserts: []const usize, polylines: []const i32, cycles: usize };
    const cases = [_]Case{
        .{ .name = "instance of itself", .defs = &.{&.{ .solid, .{ .inst = 1 } }}, .inserts = &.{0}, .polylines = &.{1}, .cycles = 1 },
        .{ .name = "3D-only pair", .defs = &.{ &.{ .solid, .{ .inst = 2 } }, &.{ .solid, .{ .inst = 1 } } }, .inserts = &.{ 0, 0 }, .polylines = &.{ 1, 1 }, .cycles = 2 },
        .{ .name = "hybrid pair", .defs = &.{ &.{ .two_d, .{ .inst = 2 } }, &.{ .solid, .{ .inst = 1 } } }, .inserts = &.{ 0, 0 }, .polylines = &.{ -1, 1 }, .cycles = 2 },
        .{ .name = "reference names no node", .defs = &.{&.{ .solid, .{ .inst = 9 } }}, .inserts = &.{0}, .polylines = &.{1}, .cycles = 0 },
        .{ .name = "reference names a nib-1 group", .defs = &.{&.{ .solid, .{ .inst = 2 } }}, .group = true, .inserts = &.{0}, .polylines = &.{1}, .cycles = 0 },
        .{ .name = "3D-only target outside a cycle", .defs = &.{ &.{ .solid, .{ .inst = 2 } }, &.{.solid} }, .inserts = &.{ 1, 0 }, .polylines = &.{ 1, 1 }, .cycles = 0 },
    };
    for (cases) |c| {
        var s = TestStream{};
        defer s.deinit();
        var offs: [2]usize = undefined;
        try testInstanceDefs(&s, c.defs, &offs);
        if (c.group) {
            const g = try s.node(min_node_size, 11);
            std.mem.writeInt(u16, s.buf.items[g + 0x1a ..][0..2], 2, .little);
            s.buf.items[g + 0x2f] = 1;
            _ = try s.qpoly(&.{ .{ 0, 0, 0 }, .{ 40, 0, 0 }, .{ 40, 30, 0 } });
            try s.end();
        }
        try s.end();
        var tree = try parseTree(a, s.buf.items);
        defer testFreeTree(&tree);
        const ref_off = s.buf.items.len - 84;
        try s.buf.appendNTimes(a, 0, 12 * 4);
        var tw = TestWalk.init();
        defer tw.deinit();
        var blocks = [2]BlockDef{ .{ .addr = 0x100 }, .{ .addr = 0x200 } };
        const n = c.defs.len;
        var edges = std.ArrayList(Edge).empty;
        defer edges.deinit(a);
        for (offs[0..n], 0..) |d, i| {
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
        try assignPlanModes(a, blocks[0..n], &tw.def_offs, &tree, s.buf.items, 1, &tw.plan);
        var ctx = tw.walk(s.buf.items, &tree, edges.items, blocks[0..n]);
        ctx.ref_off = ref_off;
        ctx.ref_entries = 4;
        for (0..n) |i| {
            ctx.cur_block = i;
            var out: std.Io.Writer.Allocating = .init(a);
            defer out.deinit();
            _ = try emitDefinition(&out.writer, &ctx, blocks[i].addr, 0, false, false, 0);
            std.testing.expectEqual(c.inserts[i], std.mem.count(u8, out.written(), "0\nINSERT\n")) catch |err| {
                std.debug.print("case {s}, definition {d}\n", .{ c.name, i + 1 });
                return err;
            };
            if (c.polylines[i] >= 0) std.testing.expectEqual(@as(usize, @intCast(c.polylines[i])), std.mem.count(u8, out.written(), "0\nPOLYLINE\n")) catch |err| {
                std.debug.print("case {s}, definition {d}\n", .{ c.name, i + 1 });
                return err;
            };
        }
        std.testing.expectEqual(c.cycles, tw.plan.cycle_inserts) catch |err| {
            std.debug.print("case {s}\n", .{c.name});
            return err;
        };
    }
}

test "emitDefinition: a cycle behind 1030 definitions drops its INSERTs, and a chain or fan of any size keeps plan projection and the omission of 3D-only instances" {
    const a = std.testing.allocator;
    const K = TestKid;
    var inserts: [2]usize = undefined;
    var polylines: [2]usize = undefined;
    var plan: PlanStats = .{};
    // Definitions 1 and 2 each hold a solid, instances of the 1030 leaf definitions 3 to 1032,
    // then an instance of the other one. Its blocks form an INSERT cycle.
    {
        const leaves = 1030;
        const kids = try a.alloc([leaves + 2]K, 2);
        defer a.free(kids);
        const defs = try a.alloc([]const K, leaves + 2);
        defer a.free(defs);
        for (0..2) |d| {
            kids[d][0] = .solid;
            for (0..leaves) |j| kids[d][1 + j] = .{ .inst = @intCast(3 + j) };
            kids[d][leaves + 1] = .{ .inst = @intCast(2 - d) };
            defs[d] = &kids[d];
        }
        for (defs[2..]) |*d| d.* = &.{.solid};
        const cycle = try testExportDefs(defs, 2, &inserts, &polylines, &plan);
        try std.testing.expectEqual(@as(?usize, null), cycle);
        try std.testing.expectEqual([2]usize{ leaves, leaves }, inserts);
        try std.testing.expectEqual([2]usize{ 1, 1 }, polylines);
        try std.testing.expectEqual(@as(usize, 2), plan.cycle_inserts);
    }
    // A chain of n definitions, each with a solid and an instance of the next. The solid of
    // every definition of the chain projects.
    for ([_]usize{ 17, 18, 1100 }) |n| {
        const kids = try a.alloc([2]K, n);
        defer a.free(kids);
        const defs = try a.alloc([]const K, n);
        defer a.free(defs);
        for (0..n) |i| {
            kids[i] = .{ .solid, .{ .inst = @intCast(i + 2) } };
            defs[i] = if (i + 1 < n) &kids[i] else kids[i][0..1];
        }
        _ = try testExportDefs(defs, 1, &inserts, &polylines, &plan);
        std.testing.expectEqual([2]usize{ 1, 1 }, [2]usize{ inserts[0], polylines[0] }) catch |err| {
            std.debug.print("chain of {d}\n", .{n});
            return err;
        };
    }
    // A hybrid definition with an instance of definition 2. `treeClassify` reads definition 2 as
    // 3d in each case below, and the hybrid definition omits the instance. In the last case definition 2 holds a
    // plug-in with a td5 and reads 2d, and the INSERT stays.
    const fan = try a.alloc(K, 65538);
    defer a.free(fan);
    fan[0] = .solid;
    for (fan[1..]) |*k| k.* = .{ .inst = 3 };
    const Case = struct { name: []const u8, defs: []const []const K, inserts: usize };
    const cases = [_]Case{
        .{ .name = "target with 65537 instances of a 3D-only definition", .defs = &.{ &.{ .two_d, .{ .inst = 2 } }, fan, &.{.solid} }, .inserts = 0 },
        .{ .name = "target with a plug-in holding a solid alone", .defs = &.{ &.{ .two_d, .{ .inst = 2 } }, &.{.plugin_solid} }, .inserts = 0 },
        .{ .name = "target with a plug-in holding a td5 alone", .defs = &.{ &.{ .two_d, .{ .inst = 2 } }, &.{.plugin_2d} }, .inserts = 1 },
    };
    for (cases) |c| {
        _ = try testExportDefs(c.defs, 1, &inserts, &polylines, &plan);
        std.testing.expectEqual(c.inserts, inserts[0]) catch |err| {
            std.debug.print("case {s}\n", .{c.name});
            return err;
        };
        try std.testing.expectEqual(1 - c.inserts, plan.hybrid_def_omitted);
    }
}

test "emitPluginDefinition: an image in a group of a plug-in is an IMAGE of the block, and a test walk with no Complete writes none" {
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    const plug = c.ref(try c.s.node(336, parametric_node), 2);
    for (main.test_identity, 0..) |x, i| c.s.put(plug + 240 + 8 * i, x);
    _ = try c.container(11, 3);
    const img = try c.s.node(unsup_nodes.paint_test_size, unsup_nodes.paint_type);
    unsup_nodes.paintTestNode(c.s.buf.items[img..][0..unsup_nodes.paint_test_size], 23, 17);
    try c.s.end();
    try c.s.end();
    try c.finish(16, &.{});
    const t = try main.TestComplete.run(&c);
    defer t.deinit();
    const a = std.testing.allocator;
    t.cx.images.on = true;
    for ([_]bool{ true, false }) |with_cx| {
        t.dctx.cx = if (with_cx) &t.cx else null;
        const uses = t.cx.images.uses.items.len;
        var out: std.Io.Writer.Allocating = .init(a);
        defer out.deinit();
        _ = try emitDefinition(&out.writer, &t.dctx, plug, 0, true, true, 0x77);
        const n: usize = if (with_cx) 1 else 0;
        try std.testing.expectEqual(n, main.TestComplete.count(out.written(), "0\nIMAGE\n"));
        try std.testing.expectEqual(uses + n, t.cx.images.uses.items.len);
        if (with_cx) try std.testing.expect(std.mem.indexOf(u8, out.written(), "0\nIMAGE\n5\n") != null and std.mem.indexOf(u8, out.written(), "\n330\n77\n") != null);
    }
}

test "emitPluginDefinition: a closed polyline of corners and a bezier vertex in a plug-in is a SPLINE" {
    const a = std.testing.allocator;
    var s = TestStream{};
    defer s.deinit();
    _ = try s.node(min_node_size, 31);
    const plug = try s.node(min_node_size, parametric_node);
    const curve = try s.profile(&.{ .{ 20, 0, vt_bezier }, .{ 40, 0, vt_corner }, .{ 40, 20, vt_corner }, .{ 20, 20, vt_corner } });
    std.mem.writeInt(i32, s.buf.items[curve + 0x50 ..][0..4], 2, .little);
    for ([4]f64{ 20, 20, 0, 40 }, 0..) |v, i| s.put(curve + 104 + 8 * i, v);
    try s.end();
    try s.end();
    var tree = try parseTree(a, s.buf.items);
    defer testFreeTree(&tree);
    var tw = TestWalk.init();
    defer tw.deinit();
    var blocks = [_]BlockDef{.{ .addr = plug, .container = true, .parametric = true }};
    var ctx = tw.walk(s.buf.items, &tree, &.{}, &blocks);
    ctx.cur_block = 0;
    var out: std.Io.Writer.Allocating = .init(a);
    defer out.deinit();
    _ = try emitDefinition(&out.writer, &ctx, plug, 0, true, true, 0);
    try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, out.written(), "0\nSPLINE\n"));
    try std.testing.expectEqual(@as(usize, 0), std.mem.count(u8, out.written(), "0\nLWPOLYLINE\n") + std.mem.count(u8, out.written(), "0\nPOLYLINE\n"));
}

test "emitPluginDefinition: a white box whose fill names a td 120 gradient is a gradient HATCH of the block, with no WIPEOUT" {
    const a = std.testing.allocator;
    var s = TestStream{};
    defer s.deinit();
    _ = try s.node(min_node_size, 31);
    const plug = try s.node(min_node_size, parametric_node);
    const box = try testFilledPolygon(&s, 5, .{ 2.5, 4.5, 33.75, 21.25 }, mask_fill, 0, 0);
    std.mem.writeInt(i32, s.buf.items[box + 0x64 ..][0..4], -9, .little);
    const ft = try s.node(136, main.fill_transform_node);
    @memcpy(s.buf.items[ft + 8 .. ft + 12], &main.NODE_MAGIC);
    for ([_]f64{ 12.875, 2.5, 12.875, 33.75 }, 0..) |v, i| s.put(ft + 0x50 + 8 * i, v);
    try s.end();
    const g = try s.node(156, main.gradient_node);
    std.mem.writeInt(u16, s.buf.items[g + 0x52 ..][0..2], 2, .little);
    for ([_][3]u16{ .{ 0x43, 0xce, 0xd6 }, .{ 0x32, 0x96, 0x9a } }, 0..) |rgb, i| {
        for (rgb, 0..) |v, j| std.mem.writeInt(u16, s.buf.items[g + 0x54 + 24 * i + 16 + 2 * j ..][0..2], v, .little);
    }
    try s.end();
    var tree = try parseTree(a, s.buf.items);
    defer testFreeTree(&tree);
    try tree.by_ref.put(a, 9, tree.by_off.get(@intCast(g)).?);
    var tw = TestWalk.init();
    defer tw.deinit();
    try tw.classes.put(0, 0);
    var blocks = [_]BlockDef{.{ .addr = plug, .container = true, .parametric = true }};
    var ctx = tw.walk(s.buf.items, &tree, &.{}, &blocks);
    var out: std.Io.Writer.Allocating = .init(a);
    defer out.deinit();
    _ = try emitDefinition(&out.writer, &ctx, plug, 0, true, true, 0);
    const o = out.written();
    try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, o, "0\nHATCH\n"));
    try std.testing.expectEqual(@as(usize, 0), std.mem.count(u8, o, "0\nWIPEOUT\n"));
    for ([_][]const u8{ "\n450\n1\n", "\n470\nCYLINDER\n", "\n421\n4443862\n", "\n421\n3315354\n" }) |want|
        try std.testing.expect(std.mem.indexOf(u8, o, want) != null);
    // A gradient of one stop does not read: the box writes its outline alone, with no HATCH and
    // no WIPEOUT, as a plug-in box whose fill pattern is a resource writes without a gradient.
    std.mem.writeInt(u16, s.buf.items[g + 0x52 ..][0..2], 1, .little);
    var out1: std.Io.Writer.Allocating = .init(a);
    defer out1.deinit();
    _ = try emitDefinition(&out1.writer, &ctx, plug, 0, true, true, 0);
    const o1 = out1.written();
    try std.testing.expectEqual(@as(usize, 0), std.mem.count(u8, o1, "0\nHATCH\n"));
    try std.testing.expectEqual(@as(usize, 0), std.mem.count(u8, o1, "0\nWIPEOUT\n"));
    try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, o1, "0\nLWPOLYLINE\n") + std.mem.count(u8, o1, "0\nPOLYLINE\n"));
}

test "emitPluginDefinition: a plug-in that holds a solid alone projects it in a 3D-only definition" {
    const a = std.testing.allocator;
    const sq = [_][3]f64{ .{ 0, 0, 0 }, .{ 40, 0, 0 }, .{ 40, 30, 0 } };
    // In a 3D-only definition the td86 draws in plan as 3D and its td25 projects. In a hybrid
    // definition the result depends on the `plugin` policy. On a design layer the output is
    // kept.
    const Case = struct { name: []const u8, parent: u8, beside: enum { solid, two_d, none }, polylines: usize };
    const cases = [_]Case{
        .{ .name = "3D-only definition", .parent = 16, .beside = .solid, .polylines = 1 },
        .{ .name = "hybrid definition", .parent = 16, .beside = .two_d, .polylines = 0 },
        .{ .name = "design layer", .parent = 31, .beside = .none, .polylines = 0 },
    };
    for (cases) |c| {
        var s = TestStream{};
        defer s.deinit();
        _ = try s.node(min_node_size, c.parent);
        switch (c.beside) {
            .solid => _ = try s.qpoly(&sq),
            .two_d => _ = try s.node(188, 5),
            .none => {},
        }
        const plug = try s.node(min_node_size, parametric_node);
        _ = try s.qpoly(&sq);
        try s.end();
        try s.end();
        var tree = try parseTree(a, s.buf.items);
        defer testFreeTree(&tree);
        var tw = TestWalk.init();
        defer tw.deinit();
        var probe = PluginProbe{ .gpa = a, .stream = s.buf.items, .tree = &tree, .ref_off = 0, .ref_entries = 0, .def_offs = &tw.def_offs, .points = &tw.points, .k = 1 };
        defer probe.deinit();
        std.testing.expectEqual(c.polylines != 0, try probe.draws(plug, 0)) catch |err| {
            std.debug.print("case {s}\n", .{c.name});
            return err;
        };
        var blocks = [_]BlockDef{.{ .addr = plug, .container = true, .parametric = true }};
        var ctx = tw.walk(s.buf.items, &tree, &.{}, &blocks);
        ctx.cur_block = 0;
        var out: std.Io.Writer.Allocating = .init(a);
        defer out.deinit();
        _ = try emitDefinition(&out.writer, &ctx, plug, 0, true, true, 0);
        std.testing.expectEqual(c.polylines, std.mem.count(u8, out.written(), "0\nPOLYLINE\n")) catch |err| {
            std.debug.print("case {s}\n{s}\n", .{ c.name, out.written() });
            return err;
        };
    }
}

test "emitDefinition: a hybrid definition omits an instance of a definition that holds instances of a 3D-only definition alone" {
    const a = std.testing.allocator;
    // `treeClassify` reads the middle definition as 3d, so the hybrid outer definition omits
    // its instance. With a 2D innermost definition it reads 2d and the INSERT stays.
    for ([_]struct { inner: TestKid, inserts: usize, omitted: u32 }{ .{ .inner = .solid, .inserts = 0, .omitted = 1 }, .{ .inner = .two_d, .inserts = 1, .omitted = 0 } }) |c| {
        var s = TestStream{};
        defer s.deinit();
        var offs: [3]usize = undefined;
        try testInstanceDefs(&s, &.{ &.{ .two_d, .solid, .{ .inst = 2 } }, &.{.{ .inst = 3 }}, &.{c.inner} }, &offs);
        try s.end();
        var tree = try parseTree(a, s.buf.items);
        defer testFreeTree(&tree);
        const ref_off = s.buf.items.len - 84;
        try s.buf.appendNTimes(a, 0, 12 * 4);
        var tw = TestWalk.init();
        defer tw.deinit();
        var blocks = [3]BlockDef{ .{ .addr = 0x100 }, .{ .addr = 0x200 }, .{ .addr = 0x300 } };
        for (offs, 0..) |d, i| {
            std.mem.writeInt(u64, s.buf.items[ref_off + 84 + 12 * (i + 1) ..][0..8], blocks[i].addr, .little);
            try tw.def_offs.put(blocks[i].addr, d);
            try tw.by_addr.put(blocks[i].addr, i);
        }
        try assignPlanModes(a, &blocks, &tw.def_offs, &tree, s.buf.items, 1, &tw.plan);
        // assignFullParents reads plan_mode .none for a definition of instances alone.
        try std.testing.expectEqual(PlanMode.none, blocks[1].plan_mode);
        var edges = std.ArrayList(Edge).empty;
        defer edges.deinit(a);
        var it = tree.children(tree.by_off.get(offs[0]).?);
        while (it.next_()) |ci| try edges.append(a, treeEdge(&tree, s.buf.items, ci));
        for (edges.items) |*e| e.owner = 0x100;
        var ctx = tw.walk(s.buf.items, &tree, edges.items, &blocks);
        ctx.ref_off = ref_off;
        ctx.ref_entries = 4;
        ctx.cur_block = 0;
        var out: std.Io.Writer.Allocating = .init(a);
        defer out.deinit();
        _ = try emitDefinition(&out.writer, &ctx, 0x100, 0, false, false, 0);
        try std.testing.expectEqual(c.inserts, std.mem.count(u8, out.written(), "0\nINSERT\n"));
        try std.testing.expectEqual(c.omitted, tw.plan.hybrid_def_omitted);
    }
}

test "definitionPlanMode: a 3D-only definition with a plug-in that holds a solid projects its own solid" {
    const a = std.testing.allocator;
    // `treeClassify` reads the definition as 3d, and its own qPoly projects.
    var s = TestStream{};
    defer s.deinit();
    var offs: [1]usize = undefined;
    try testInstanceDefs(&s, &.{&.{ .solid, .plugin_solid }}, &offs);
    try s.end();
    var tree = try parseTree(a, s.buf.items);
    defer testFreeTree(&tree);
    var why: PlanDecline = undefined;
    try std.testing.expectEqual(PlanMode.plan, try definitionPlanMode(a, &tree, s.buf.items, offs[0], 1, &why));
}

test "definitionThreeDOnly: an instance adds the class of its definition, a cycle or an unknown target adds nothing, at any depth and width" {
    const a = std.testing.allocator;
    const K = TestKid;
    const Case = struct { name: []const u8, defs: []const []const K, own: bool, draws: bool };
    // `treeClassify` reads the outer definition as 3d for every case whose `draws` is true, and
    // as 2d or hybrid for 2, 3, 12 and 15. An empty plug-in or definition adds nothing. For a
    // reference that names no definition and for a cycle, the expectation follows the INSERTs
    // that the emitters write. They write none for a reference that names no definition, and
    // `insertCloses` drops each INSERT in a cycle. Each such instance adds nothing.
    const cases = [_]Case{
        .{ .name = "3D-only target", .defs = &.{ &.{ .solid, .{ .inst = 2 } }, &.{.solid} }, .own = true, .draws = true },
        .{ .name = "target solid in a nib-1 group", .defs = &.{ &.{ .solid, .{ .inst = 2 } }, &.{.grouped_solid} }, .own = true, .draws = true },
        .{ .name = "2D target", .defs = &.{ &.{ .solid, .{ .inst = 2 } }, &.{.two_d} }, .own = false, .draws = false },
        .{ .name = "hybrid target", .defs = &.{ &.{ .solid, .{ .inst = 2 } }, &.{ .two_d, .solid } }, .own = false, .draws = false },
        .{ .name = "empty target", .defs = &.{ &.{ .solid, .{ .inst = 2 } }, &.{} }, .own = true, .draws = true },
        .{ .name = "reference names no definition", .defs = &.{&.{ .solid, .{ .inst = 9 } }}, .own = true, .draws = true },
        .{ .name = "instance of itself", .defs = &.{&.{ .solid, .{ .inst = 1 } }}, .own = true, .draws = true },
        .{ .name = "two definitions that instance each other", .defs = &.{ &.{ .solid, .{ .inst = 2 } }, &.{ .solid, .{ .inst = 1 } } }, .own = true, .draws = true },
        .{ .name = "instances alone", .defs = &.{ &.{.{ .inst = 2 }}, &.{.solid} }, .own = false, .draws = true },
        .{ .name = "target with an empty plug-in", .defs = &.{ &.{ .solid, .{ .inst = 2 } }, &.{ .solid, .plugin } }, .own = true, .draws = true },
        .{ .name = "two levels of 3D-only targets", .defs = &.{ &.{ .solid, .{ .inst = 2 } }, &.{.{ .inst = 3 }}, &.{.solid} }, .own = true, .draws = true },
        .{ .name = "target with a plug-in holding a solid", .defs = &.{ &.{ .solid, .{ .inst = 2 } }, &.{ .solid, .plugin_solid } }, .own = true, .draws = true },
        .{ .name = "target with a plug-in holding a td5", .defs = &.{ &.{ .solid, .{ .inst = 2 } }, &.{ .solid, .plugin_2d } }, .own = false, .draws = false },
        .{ .name = "plug-in holding a solid beside a solid", .defs = &.{&.{ .solid, .plugin_solid }}, .own = true, .draws = true },
        .{ .name = "plug-in holding a solid alone", .defs = &.{&.{.plugin_solid}}, .own = false, .draws = true },
        .{ .name = "td17 beside a solid", .defs = &.{&.{ .solid, .td17 }}, .own = false, .draws = false },
        .{ .name = "target in a cycle with a 2D definition", .defs = &.{ &.{ .solid, .{ .inst = 2 } }, &.{ .solid, .{ .inst = 3 } }, &.{ .two_d, .{ .inst = 2 } } }, .own = true, .draws = true },
    };
    for (cases) |c| {
        var s = TestStream{};
        defer s.deinit();
        var offs: [8]usize = undefined;
        try testInstanceDefs(&s, c.defs, &offs);
        var tree = try parseTree(a, s.buf.items);
        defer testFreeTree(&tree);
        std.testing.expectEqual(c.own, definitionThreeDOnly(&tree, offs[0])) catch |err| {
            std.debug.print("case {s}\n", .{c.name});
            return err;
        };
        std.testing.expectEqual(c.draws, definitionDraws3dOnly(&tree, offs[0])) catch |err| {
            std.debug.print("case {s}\n", .{c.name});
            return err;
        };
    }
    // A chain of n definitions, each with a solid and `per` instances of the next.
    // `treeClassify` reads every chain as 3d when the last definition holds a solid, and as hybrid when
    // it holds a td5. A chain of 16 with 3 instances per definition places 3^15 instances.
    const chains = [_]struct { n: usize, per: usize, last: K, want: bool }{
        .{ .n = 16, .per = 1, .last = .solid, .want = true },
        .{ .n = 17, .per = 1, .last = .solid, .want = true },
        .{ .n = 18, .per = 1, .last = .solid, .want = true },
        .{ .n = 1100, .per = 1, .last = .solid, .want = true },
        .{ .n = 1100, .per = 1, .last = .two_d, .want = false },
        .{ .n = 16, .per = 3, .last = .solid, .want = true },
        .{ .n = 16, .per = 3, .last = .two_d, .want = false },
    };
    for (chains) |c| {
        const kids = try a.alloc([4]K, c.n);
        defer a.free(kids);
        const defs = try a.alloc([]const K, c.n);
        defer a.free(defs);
        for (0..c.n) |i| {
            kids[i][0] = if (i + 1 == c.n) c.last else .solid;
            const more: usize = if (i + 1 < c.n) c.per else 0;
            for (0..more) |j| kids[i][1 + j] = .{ .inst = @intCast(i + 2) };
            defs[i] = kids[i][0 .. 1 + more];
        }
        var s = TestStream{};
        defer s.deinit();
        const offs = try a.alloc(usize, c.n);
        defer a.free(offs);
        try testInstanceDefs(&s, defs, offs);
        var tree = try parseTree(a, s.buf.items);
        defer testFreeTree(&tree);
        std.testing.expectEqual(c.want, definitionThreeDOnly(&tree, offs[0])) catch |err| {
            std.debug.print("chain of {d}, {d} per definition, last {s}\n", .{ c.n, c.per, @tagName(c.last) });
            return err;
        };
    }
    // One definition with a solid and 65537 instances of a second definition.
    for ([_]struct { last: K, want: bool }{ .{ .last = .solid, .want = true }, .{ .last = .two_d, .want = false } }) |c| {
        const fan = try a.alloc(K, 65538);
        defer a.free(fan);
        fan[0] = .solid;
        for (fan[1..]) |*k| k.* = .{ .inst = 2 };
        var s = TestStream{};
        defer s.deinit();
        var offs: [2]usize = undefined;
        try testInstanceDefs(&s, &.{ fan, &.{c.last} }, &offs);
        var tree = try parseTree(a, s.buf.items);
        defer testFreeTree(&tree);
        std.testing.expectEqual(c.want, definitionThreeDOnly(&tree, offs[0])) catch |err| {
            std.debug.print("fan of 65537, last {s}\n", .{@tagName(c.last)});
            return err;
        };
    }
}

test "emitDefinition: a 3D-only definition with an instance of a 3D-only definition writes its own plan and the instance's INSERT" {
    const a = std.testing.allocator;
    var s = TestStream{};
    defer s.deinit();
    var offs: [2]usize = undefined;
    // The outer definition holds a solid at x 0 ... 40 and an instance of the inner one, whose
    // solid lies at x 0 ... 40 too. The instance stands at (100, 200, 0) with a quarter turn.
    try testInstanceDefs(&s, &.{ &.{ .solid, .{ .inst = 2 } }, &.{.solid} }, &offs);
    try s.end();
    var tree = try parseTree(a, s.buf.items);
    defer testFreeTree(&tree);
    const outer = tree.by_off.get(offs[0]).?;
    var inst: usize = 0;
    var it = tree.children(outer);
    while (it.next_()) |ci| if (tree.td[ci] == 15) {
        inst = tree.off[ci];
    };
    for (testRot(2, std.math.pi / 2.0), 0..) |x, j| s.put(inst + 150 + 8 * j, x);
    for ([3]f64{ 100, 200, 0 }, 0..) |x, j| s.put(inst + 222 + 8 * j, x);
    // Reference r names block address 0x100 r.
    const ref_off = s.buf.items.len - 84;
    try s.buf.appendNTimes(a, 0, 12 * 3);
    var tw = TestWalk.init();
    defer tw.deinit();
    var blocks = [2]BlockDef{ .{ .addr = 0x100 }, .{ .addr = 0x200 } };
    for (offs, 0..) |d, i| {
        std.mem.writeInt(u64, s.buf.items[ref_off + 84 + 12 * (i + 1) ..][0..8], blocks[i].addr, .little);
        try tw.def_offs.put(blocks[i].addr, d);
        try tw.by_addr.put(blocks[i].addr, i);
    }
    try assignPlanModes(a, &blocks, &tw.def_offs, &tree, s.buf.items, 1, &tw.plan);
    try std.testing.expectEqual(PlanMode.plan, blocks[0].plan_mode);
    try std.testing.expectEqual(PlanMode.plan, blocks[1].plan_mode);
    var edges = std.ArrayList(Edge).empty;
    defer edges.deinit(a);
    it = tree.children(outer);
    while (it.next_()) |ci| try edges.append(a, treeEdge(&tree, s.buf.items, ci));
    for (edges.items) |*e| e.owner = 0x100;
    var ctx = tw.walk(s.buf.items, &tree, edges.items, &blocks);
    ctx.ref_off = ref_off;
    ctx.ref_entries = 3;
    ctx.cur_block = 0;
    var out: std.Io.Writer.Allocating = .init(a);
    defer out.deinit();
    _ = try emitDefinition(&out.writer, &ctx, 0x100, 0, false, false, 0);
    const text = out.written();
    try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, text, "0\nPOLYLINE\n"));
    try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, text, "0\nINSERT\n"));
    // The plan polyline lies at the outer definition's own x 0 ... 40, y 0 ... 30.
    const poly = text[std.mem.indexOf(u8, text, "0\nPOLYLINE\n").?..std.mem.indexOf(u8, text, "0\nINSERT\n").?];
    var xy = std.ArrayList(f64).empty;
    defer xy.deinit(a);
    try testCoords(poly, &xy);
    for (xy.items) |v| try std.testing.expect(v >= -1e-9 and v <= 40 + 1e-9);
    try std.testing.expectEqual(@as(usize, 1), tw.placements.items.len);
    const p = tw.placements.items[0];
    try std.testing.expectEqual(@as(?usize, 1), p.child);
    try std.testing.expectEqual(@as(?usize, 0), p.parent);
    try std.testing.expectEqualSlices(f64, &.{ 100, 200, 0 }, &p.t);
    // The INSERT stands at (100, 200) with a rotation of 90 degrees.
    const ins = text[std.mem.indexOf(u8, text, "0\nINSERT\n").?..];
    try std.testing.expect(std.mem.indexOf(u8, ins, "\n10\n100.000000\n20\n200.000000\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, ins, "\n50\n90.000000\n") != null);
}

test "pluginOmits3dOnly: a plug-in with 2D in a symbol definition omits, and one on a layer or without 2D keeps" {
    const Case = struct { parent: u8, two_d: bool, component_2d: bool, want: bool };
    const cases = [_]Case{
        .{ .parent = 16, .two_d = true, .component_2d = false, .want = true },
        .{ .parent = 31, .two_d = true, .component_2d = false, .want = false },
        .{ .parent = 16, .two_d = false, .component_2d = false, .want = false },
        .{ .parent = 16, .two_d = false, .component_2d = true, .want = false },
    };
    for (cases, 0..) |c, ci| {
        var s = TestStream{};
        defer s.deinit();
        _ = try s.node(min_node_size, c.parent);
        const plug = try s.node(min_node_size, parametric_node);
        const grp = try s.node(min_node_size, 11);
        s.buf.items[grp + 0x2f] = 0x12;
        if (c.component_2d) _ = try s.node(188, 3);
        try s.end();
        // A group that is not a component group, so the 2D node sits one level down.
        _ = try s.node(min_node_size, 11);
        if (c.two_d) _ = try s.node(188, 5);
        _ = try s.qpoly(&.{ .{ 0, 0, 0 }, .{ 1, 0, 0 }, .{ 1, 1, 0 } });
        try s.end();
        _ = try s.node(280, 15);
        try s.end();
        try s.end();
        var tree = try parseTree(std.testing.allocator, s.buf.items);
        defer testFreeTree(&tree);
        std.testing.expectEqual(c.want, pluginOmits3dOnly(&tree, s.buf.items, tree.by_off.get(plug).?)) catch |err| {
            std.debug.print("case {d}\n", .{ci});
            return err;
        };
    }
}

test "pluginOmits3dOnly: a plug-in in a group of a symbol definition omits, and one in a component group keeps" {
    // `grp` is the `+0x2f` byte of the group between the definition and the plug-in.
    const Case = struct { grp: u8, want: bool };
    const cases = [_]Case{
        .{ .grp = 0x01, .want = true },
        .{ .grp = 0x12, .want = false },
    };
    for (cases, 0..) |c, ci| {
        var s = TestStream{};
        defer s.deinit();
        _ = try s.node(min_node_size, 16);
        const g = try s.node(min_node_size, 11);
        s.buf.items[g + 0x2f] = c.grp;
        const plug = try s.node(min_node_size, parametric_node);
        _ = try s.node(188, 5);
        try s.end();
        try s.end();
        try s.end();
        var tree = try parseTree(std.testing.allocator, s.buf.items);
        defer testFreeTree(&tree);
        std.testing.expectEqual(c.want, pluginOmits3dOnly(&tree, s.buf.items, tree.by_off.get(plug).?)) catch |err| {
            std.debug.print("case {d}\n", .{ci});
            return err;
        };
    }
}

test "projectExtrusion: the coarsest detail level of each piece, concave vertices kept, placed and scaled" {
    const a = std.testing.allocator;
    var s = TestStream{};
    defer s.deinit();
    const ex = try s.extrude(.{ 100, 200, -50 });
    // Piece 1 at two detail levels with one start vertex: a 4-column square and an
    // 8-column square. Only the 4-column level is written.
    const sq4 = [_][3]f64{ .{ 0, 0, 0 }, .{ 10, 0, 0 }, .{ 10, 10, 0 }, .{ 0, 10, 0 } };
    const sq8 = [_][3]f64{ .{ 0, 0, 0 }, .{ 5, 0, 0 }, .{ 10, 0, 0 }, .{ 10, 5, 0 }, .{ 10, 10, 0 }, .{ 5, 10, 0 }, .{ 0, 10, 0 }, .{ 0, 5, 0 } };
    _ = try s.lattice(&sq8, .{ 0, 0, 30 });
    _ = try s.lattice(&sq4, .{ 0, 0, 30 });
    // Piece 2: an L whose concave vertex (25, 5) a convex hull would drop.
    const ell = [_][3]f64{ .{ 20, 0, 0 }, .{ 30, 0, 0 }, .{ 30, 5, 0 }, .{ 25, 5, 0 }, .{ 25, 10, 0 }, .{ 20, 10, 0 } };
    _ = try s.lattice(&ell, .{ 0, 0, 30 });
    try s.end();
    var tree = try parseTree(a, s.buf.items);
    defer testFreeTree(&tree);
    var g = PlanGeom{};
    defer g.deinit(a);
    var why: PlanDecline = undefined;
    try std.testing.expectEqual(@as(usize, 2), try projectExtrusion(a, &g, s.buf.items, &tree, ex, 0.1, &why));
    try std.testing.expectEqual(@as(usize, 2), g.polylines());
    try std.testing.expectEqual(@as(usize, 0), g.lines.items.len);
    const p0 = g.polyline(0);
    try std.testing.expectEqual(@as(usize, 4), p0.len);
    try std.testing.expect(g.closed.items[0]);
    // k (0.1) times (local + t): (0, 0) lands at (10, 20) and (10, 10) at (11, 21).
    try std.testing.expectApproxEqAbs(@as(f64, 10), p0[0].x, 1e-12);
    try std.testing.expectApproxEqAbs(@as(f64, 20), p0[0].y, 1e-12);
    try std.testing.expectApproxEqAbs(@as(f64, 11), p0[2].x, 1e-12);
    try std.testing.expectApproxEqAbs(@as(f64, 21), p0[2].y, 1e-12);
    const p1 = g.polyline(1);
    try std.testing.expectEqual(@as(usize, 6), p1.len);
    try std.testing.expectApproxEqAbs(@as(f64, 12.5), p1[3].x, 1e-12);
    try std.testing.expectApproxEqAbs(@as(f64, 20.5), p1[3].y, 1e-12);
}

test "projectPrism: a profile extruded along x writes its end segments and one line per distinct y" {
    const a = std.testing.allocator;
    var s = TestStream{};
    defer s.deinit();
    const ex = try s.extrude(.{ 0, 0, 0 });
    // A U channel in the yz plane, as a drain channel. Its bottom corners and
    // top lips share y, so 8 columns give 4 distinct plan points.
    const u = [_][3]f64{ .{ 0, 0, 0 }, .{ 0, 0, -20 }, .{ 0, 50, -20 }, .{ 0, 50, 0 }, .{ 0, 45, 0 }, .{ 0, 45, -15 }, .{ 0, 5, -15 }, .{ 0, 5, 0 } };
    _ = try s.lattice(&u, .{ 100, 0, 0 });
    try s.end();
    var tree = try parseTree(a, s.buf.items);
    defer testFreeTree(&tree);
    var g = PlanGeom{};
    defer g.deinit(a);
    var why: PlanDecline = undefined;
    try std.testing.expectEqual(@as(usize, 1), try projectExtrusion(a, &g, s.buf.items, &tree, ex, 1, &why));
    try std.testing.expectEqual(@as(usize, 0), g.polylines());
    // 2 end segments, then lines along x at y 0, 5, 45, 50.
    try std.testing.expectEqual(@as(usize, 6), g.lines.items.len);
    for (g.lines.items[0..2], [_]f64{ 0, 100 }) |l, x| {
        try std.testing.expectEqual(x, l[0].x);
        try std.testing.expectEqual(x, l[1].x);
        try std.testing.expectEqual(@as(f64, 50), @abs(l[1].y - l[0].y));
    }
    for (g.lines.items[2..], [_]f64{ 0, 5, 45, 50 }) |l, y| {
        try std.testing.expectEqual(y, l[0].y);
        try std.testing.expectEqual(@as(f64, 0), l[0].x);
        try std.testing.expectEqual(@as(f64, 100), l[1].x);
    }
}

test "definitionPlanMode: a tilted instance with a translation that k overflows declines the definition" {
    const a = std.testing.allocator;
    var s = TestStream{};
    defer s.deinit();
    const d = try testPlanDef(&s, .qpoly, testRot(0, 0.5));
    s.put(d.inst + 230, std.math.floatMax(f64) / 2);
    var tree = try parseTree(a, s.buf.items);
    defer testFreeTree(&tree);
    var why: PlanDecline = .other_solid;
    try std.testing.expectEqual(PlanMode.full, try definitionPlanMode(a, &tree, s.buf.items, d.def, 1, &why));
    try std.testing.expectEqual(PlanMode.declined, try definitionPlanMode(a, &tree, s.buf.items, d.def, 25.4, &why));
    try std.testing.expectEqual(PlanDecline.nonfinite_translation, why);
}

test "projectQPoly: bit 0 of +141 closes a 3D polygon, and an open one keeps a last point equal to its first" {
    const a = std.testing.allocator;
    const sq = [_][3]f64{ .{ 0, 0, 0 }, .{ 10, 0, 0 }, .{ 10, 10, 0 }, .{ 0, 10, 0 } };
    const ring = sq ++ [_][3]f64{.{ 0, 0, 0 }};
    const Case = struct { flag: u8, pts: []const [3]f64, closed: bool, n: usize };
    for ([_]Case{
        .{ .flag = 1, .pts = &sq, .closed = true, .n = 4 },
        .{ .flag = 121, .pts = &sq, .closed = true, .n = 4 },
        .{ .flag = 0, .pts = &sq, .closed = false, .n = 4 },
        .{ .flag = 46, .pts = &sq, .closed = false, .n = 4 },
        .{ .flag = 1, .pts = &ring, .closed = true, .n = 4 },
        .{ .flag = 68, .pts = &ring, .closed = false, .n = 5 },
    }) |c| {
        var s = TestStream{};
        defer s.deinit();
        const off = try s.qpoly(c.pts);
        s.buf.items[off + 141] = c.flag;
        try std.testing.expectEqual(c.closed, qpolyClosed(s.buf.items, off));
        var g = PlanGeom{};
        defer g.deinit(a);
        var why: PlanDecline = .other_solid;
        try std.testing.expect(try projectQPoly(a, &g, s.buf.items, off, 1, &why));
        try std.testing.expectEqual(c.closed, g.closed.items[0]);
        try std.testing.expectEqual(c.n, g.polyline(0).len);
    }
}

test "keepsPlan: a tilt of 5e-8 or a z scale of 1e-10 leaves plan, and a tilt of 1e-10 or a z scale of 0.7 keeps it" {
    for ([_]usize{ 2, 5, 6, 7 }) |i| {
        var m = [9]f64{ 1, 0, 0, 0, 1, 0, 0, 0, 1 };
        m[i] += 1e-10;
        try std.testing.expect(keepsPlan(m));
        m[i] += 5e-8;
        try std.testing.expect(!keepsPlan(m));
        m[i] += 1e-6;
        try std.testing.expect(!keepsPlan(m));
    }
    try std.testing.expect(!keepsPlan(testRot(0, 5e-8)));
    for ([_]f64{ 0.7, -0.7, 2e-9 }) |z| try std.testing.expect(keepsPlan(.{ 0.7, 0, 0, 0, 0.7, 0, 0, 0, z }));
    for ([_]f64{ 1e-10, 0, -1e-10 }) |z| try std.testing.expect(!keepsPlan(.{ 1, 0, 0, 0, 1, 0, 0, 0, z }));
}

test "definitionPlanMode: plan for kept instances, full for tilted qPolys, and a decline for the rest" {
    const a = std.testing.allocator;
    const flat = testRot(2, 0.5);
    const tilt = testRot(0, 0.5);
    // An xy shear keeps plan and stays with `writeInsertPlaced`. This shear moves z.
    const shear = [9]f64{ 1, 0, 0.3, 0, 1, 0, 0, 0, 1 };
    const kinds = .{ .qpoly, .qpoly, .extrude, .extrude, .qpoly_csg, .qpoly, .grouped_qpoly, .grouped_qpoly, .nested_group_qpoly, .component_group_qpoly, .boxed_qpoly, .boxed_qpoly_alone };
    const ms = [_][9]f64{ flat, tilt, flat, tilt, flat, shear, flat, tilt, flat, flat, flat, flat };
    const modes = [_]PlanMode{ .plan, .full, .plan, .declined, .declined, .declined, .plan, .full, .plan, .plan, .declined, .none };
    // The CSG tree of `qpoly_csg` caches no result, so its wireframe is refused.
    const whys = [_]?PlanDecline{ null, null, null, .tilted_instance, .csg_wire, .shear, null, null, null, null, .nested_solid, null };
    inline for (kinds, 0..) |kind, i| {
        var s = TestStream{};
        defer s.deinit();
        const d = try testPlanDef(&s, kind, ms[i]);
        var tree = try parseTree(a, s.buf.items);
        defer testFreeTree(&tree);
        var why: PlanDecline = .other_solid;
        const mode = try definitionPlanMode(a, &tree, s.buf.items, d.def, 1, &why);
        std.testing.expectEqual(modes[i], mode) catch |err| {
            std.debug.print("case {d} ({s})\n", .{ i, @tagName(kind) });
            return err;
        };
        if (whys[i]) |w| try std.testing.expectEqual(w, why);
    }
}

test "emitDefinition: a qPoly inside groups of a 3D-only definition writes the plan polyline or 3D face of a direct one" {
    const a = std.testing.allocator;
    const flat = testRot(2, 0.5);
    const tilt = testRot(0, 0.5);
    const Case = struct { m: [9]f64, mode: PlanMode, three_d: bool };
    const cases = [_]Case{ .{ .m = flat, .mode = .plan, .three_d = false }, .{ .m = tilt, .mode = .full, .three_d = true } };
    inline for (.{ .grouped_qpoly, .nested_group_qpoly }) |kind| for (cases) |c| {
        var coords: [2]std.ArrayList(f64) = .{ .empty, .empty };
        defer for (&coords) |*x| x.deinit(a);
        var polylines: [2]usize = undefined;
        inline for (.{ .qpoly, kind }, 0..) |k, vi| {
            var s = TestStream{};
            defer s.deinit();
            const d = try testPlanDef(&s, k, c.m);
            try s.end();
            var tree = try parseTree(a, s.buf.items);
            defer testFreeTree(&tree);
            var tw = TestWalk.init();
            defer tw.deinit();
            try tw.def_offs.put(0x100, d.def);
            var blocks = [1]BlockDef{.{ .addr = 0x100 }};
            var edges = std.ArrayList(Edge).empty;
            defer edges.deinit(a);
            var it = tree.children(tree.by_off.get(d.def).?);
            while (it.next_()) |ci| try edges.append(a, treeEdge(&tree, s.buf.items, ci));
            for (edges.items) |*e| e.owner = 0x100;
            try assignPlanModes(a, &blocks, &tw.def_offs, &tree, s.buf.items, 1, &tw.plan);
            try std.testing.expectEqual(c.mode, blocks[0].plan_mode);
            var ctx = tw.walk(s.buf.items, &tree, edges.items, &blocks);
            ctx.cur_block = 0;
            var out: std.Io.Writer.Allocating = .init(a);
            defer out.deinit();
            _ = try emitDefinition(&out.writer, &ctx, 0x100, 0, false, false, 0);
            polylines[vi] = std.mem.count(u8, out.written(), "0\nPOLYLINE\n") + std.mem.count(u8, out.written(), "0\n3DFACE\n");
            // The closed square is one 3DFACE in 3D, and a polyline in plan.
            try std.testing.expectEqual(c.three_d, std.mem.indexOf(u8, out.written(), "AcDbFace") != null);
            try testCoords(out.written(), &coords[vi]);
        }
        try std.testing.expectEqual(@as(usize, 1), polylines[0]);
        try std.testing.expectEqual(polylines[0], polylines[1]);
        try std.testing.expectEqualSlices(f64, coords[0].items, coords[1].items);
    };
}

test "emitDefinition: a tilted instance empties an extrusion's block and writes a closed qPoly's native points as a 3DFACE" {
    const a = std.testing.allocator;
    const tilt = testRot(0, 0.5);
    const flat = testRot(2, 0.5);
    const Want = enum { empty, poly3d, poly2d };
    const kinds = .{ .extrude, .qpoly, .qpoly, .qpoly_csg };
    const ms = [_][9]f64{ tilt, tilt, flat, flat };
    const wants = [_]Want{ .empty, .poly3d, .poly2d, .empty };
    inline for (kinds, 0..) |kind, i| {
        var s = TestStream{};
        defer s.deinit();
        const d = try testPlanDef(&s, kind, ms[i]);
        var tree = try parseTree(a, s.buf.items);
        defer testFreeTree(&tree);
        const addr: u64 = 0x100;
        var tw = TestWalk.init();
        defer tw.deinit();
        try tw.def_offs.put(addr, d.def);
        var edges = std.ArrayList(Edge).empty;
        defer edges.deinit(a);
        var it = tree.children(tree.by_off.get(d.def).?);
        while (it.next_()) |ci| try edges.append(a, .{ .owner = addr, .off = tree.off[ci], .td = tree.td[ci], .size = std.mem.readInt(u32, s.buf.items[tree.off[ci]..][0..4], .little) });
        var blocks = [_]BlockDef{.{ .addr = addr }};
        try assignPlanModes(a, &blocks, &tw.def_offs, &tree, s.buf.items, 1, &tw.plan);
        const ctx = tw.walk(s.buf.items, &tree, edges.items, &blocks);
        var out: std.Io.Writer.Allocating = .init(a);
        defer out.deinit();
        const n = try emitDefinition(&out.writer, &ctx, addr, 0, false, false, 0);
        const text = out.written();
        switch (wants[i]) {
            .empty => {
                try std.testing.expectEqual(@as(usize, 0), n);
                try std.testing.expect(std.mem.indexOf(u8, text, "POLYLINE") == null);
                try std.testing.expect(std.mem.indexOf(u8, text, "LINE") == null);
            },
            .poly3d => {
                try std.testing.expectEqual(@as(usize, 1), n);
                try std.testing.expect(std.mem.indexOf(u8, text, "100\nAcDbFace\n") != null);
                // The third corner keeps its native z of 20, and every edge is drawn.
                try std.testing.expect(std.mem.indexOf(u8, text, "12\n85.000000\n22\n85.000000\n32\n20.000000\n") != null);
                try std.testing.expect(std.mem.indexOf(u8, text, "\n70\n0\n") != null);
                // Its instance is written with the leaf's normal: row 2 of the tilt.
                var ins: std.Io.Writer.Allocating = .init(a);
                defer ins.deinit();
                const p = placementOf(s.buf.items, d.inst + 150, d.inst + 222, 1);
                _ = try writeSymbolInsert(&ins.writer, p, &blocks[0], "0", &tw.gen, false, 0, &tw.plan);
                try std.testing.expectApproxEqAbs(tilt[7], try testGroup(ins.written(), "220"), 1e-12);
                try std.testing.expectEqual(@as(usize, 1), tw.plan.full_inserts);
            },
            .poly2d => {
                try std.testing.expectEqual(@as(usize, 1), n);
                try std.testing.expect(std.mem.indexOf(u8, text, "100\nAcDb2dPolyline\n") != null);
                var ins: std.Io.Writer.Allocating = .init(a);
                defer ins.deinit();
                const p = placementOf(s.buf.items, d.inst + 150, d.inst + 222, 1);
                _ = try writeSymbolInsert(&ins.writer, p, &blocks[0], "0", &tw.gen, false, 0, &tw.plan);
                try std.testing.expect(std.mem.indexOf(u8, ins.written(), "\n210\n") == null);
            },
        }
    }
}

test "assignFullParents: a definition or plug-in of full instances alone is a full parent" {
    const a = std.testing.allocator;
    var s = TestStream{};
    defer s.deinit();
    const tilt = testMul(testRot(1, 0.3), testRot(2, 0.4));
    const flat = testRot(2, 0.4);
    const Inst = struct {
        pub fn put(st: *TestStream, ref: u32, m: [9]f64) !void {
            const off = try st.node(280, 15);
            std.mem.writeInt(u32, st.buf.items[off + 142 ..][0..4], ref, .little);
            for (m, 0..) |x, i| st.put(off + 150 + 8 * i, x);
        }
    };
    // Definitions by reference index: 0 C, a qPoly placed tilted. 1 C2, a qPoly placed flat.
    // 2 P holds C. 3 P2 holds C and a td5. 4 P3 holds P. 5 P4 holds C2.
    var defs: [6]usize = undefined;
    for (0..2) |r| {
        defs[r] = try s.node(min_node_size, 16);
        std.mem.writeInt(u16, s.buf.items[defs[r] + 0x1a ..][0..2], @intCast(r), .little);
        _ = try s.qpoly(&.{ .{ 0, 0, 0 }, .{ 100, 0, 0 }, .{ 100, 50, 0 } });
        try s.end();
    }
    const holds = [_][]const u32{ &.{0}, &.{ 0, 99 }, &.{2}, &.{1} };
    for (holds, 2..) |hs, r| {
        defs[r] = try s.node(min_node_size, 16);
        std.mem.writeInt(u16, s.buf.items[defs[r] + 0x1a ..][0..2], @intCast(r), .little);
        for (hs) |h| if (h == 99) {
            _ = try s.node(188, 5);
        } else try Inst.put(&s, h, if (h == 1) flat else tilt);
        try s.end();
    }
    // Plug-ins on a layer that hold C, C and a td5, and nothing.
    const plug = try s.node(min_node_size, parametric_node);
    try Inst.put(&s, 0, tilt);
    try s.end();
    const plug2d = try s.node(min_node_size, parametric_node);
    try Inst.put(&s, 0, tilt);
    _ = try s.node(188, 5);
    try s.end();
    const plug_empty = try s.node(min_node_size, parametric_node);
    try s.end();
    var tree = try parseTree(a, s.buf.items);
    defer testFreeTree(&tree);
    const ref_off = s.buf.items.len - 84;
    try s.buf.appendNTimes(a, 0, 12 * defs.len);
    var def_offs = std.AutoHashMap(u64, usize).init(a);
    defer def_offs.deinit();
    var blocks: [defs.len + 3]BlockDef = undefined;
    for (defs, 0..) |d, r| {
        const addr: u64 = 0x100 * (r + 1);
        std.mem.writeInt(u64, s.buf.items[ref_off + 84 + 12 * r ..][0..8], addr, .little);
        try def_offs.put(addr, d);
        blocks[r] = .{ .addr = addr };
    }
    blocks[defs.len] = .{ .addr = plug, .container = true, .parametric = true };
    blocks[defs.len + 1] = .{ .addr = plug2d, .container = true, .parametric = true };
    blocks[defs.len + 2] = .{ .addr = plug_empty, .container = true, .parametric = true };
    var plan = PlanStats{};
    try assignPlanModes(a, &blocks, &def_offs, &tree, s.buf.items, 1, &plan);
    try assignFullParents(a, &blocks, &def_offs, &tree, s.buf.items, ref_off, defs.len, 1);
    try std.testing.expectEqual(PlanMode.full, blocks[0].plan_mode);
    try std.testing.expectEqual(PlanMode.plan, blocks[1].plan_mode);
    const want = [_]bool{ false, false, true, false, true, false, true, false, false };
    for (want, blocks) |w, b| try std.testing.expectEqual(w, b.full_parent);
}

test "emitPluginDefinition: a plug-in with 2D omits its 3D-only instances in a symbol definition and on a layer" {
    const a = std.testing.allocator;
    const Case = struct { parent: u8, mode: PlanMode, grouped: bool = false, two_d: bool = true, inserts: usize };
    const cases = [_]Case{
        .{ .parent = 16, .mode = .full, .inserts = 0 },
        .{ .parent = 16, .mode = .none, .inserts = 1 },
        .{ .parent = 16, .mode = .full, .grouped = true, .inserts = 0 },
        .{ .parent = 31, .mode = .full, .inserts = 0 },
        .{ .parent = 31, .mode = .none, .inserts = 1 },
        .{ .parent = 31, .mode = .full, .grouped = true, .inserts = 0 },
        .{ .parent = 16, .mode = .full, .two_d = false, .inserts = 1 },
        .{ .parent = 31, .mode = .full, .two_d = false, .inserts = 1 },
    };
    for (cases, 0..) |c, ci| {
        var s = TestStream{};
        defer s.deinit();
        _ = try s.node(min_node_size, c.parent);
        const plug = try s.node(min_node_size, parametric_node);
        if (c.two_d) _ = try s.node(188, 5);
        if (c.grouped) s.buf.items[try s.node(min_node_size, 11) + 0x2f] = 1;
        const inst = try s.node(280, 15);
        for ([9]f64{ 1, 0, 0, 0, 1, 0, 0, 0, 1 }, 0..) |x, i| s.put(inst + 150 + 8 * i, x);
        try s.end();
        if (c.grouped) try s.end();
        try s.end();
        var tree = try parseTree(a, s.buf.items);
        defer testFreeTree(&tree);
        // Reference 0, which the instance stores at +142, names the leaf definition at 0x200.
        const ref_off = s.buf.items.len - 84;
        try s.buf.appendNTimes(a, 0, 12);
        std.mem.writeInt(u64, s.buf.items[ref_off + 84 ..][0..8], 0x200, .little);
        var tw = TestWalk.init();
        defer tw.deinit();
        try tw.by_addr.put(0x200, 1);
        var blocks = [_]BlockDef{ .{ .addr = plug, .container = true, .parametric = true }, .{ .addr = 0x200, .plan_mode = c.mode, .three_d_only = c.mode != .none } };
        var ctx = tw.walk(s.buf.items, &tree, &.{}, &blocks);
        ctx.ref_off = ref_off;
        ctx.ref_entries = 1;
        var out: std.Io.Writer.Allocating = .init(a);
        defer out.deinit();
        _ = try emitDefinition(&out.writer, &ctx, plug, 0, true, true, 0);
        std.testing.expectEqual(c.inserts, std.mem.count(u8, out.written(), "\nINSERT\n")) catch |err| {
            std.debug.print("case {d}\n{s}\n", .{ ci, out.written() });
            return err;
        };
        try std.testing.expectEqual(1 - c.inserts, tw.plan.hybrid_omitted);
    }
}

test "emitPluginDefinition: a symbol instance tilted out of plan stays out of the plan block" {
    const a = std.testing.allocator;
    const Case = struct { m: [9]f64, inserts: usize };
    const cases = [_]Case{
        .{ .m = .{ 1, 0, 0, 0, 1, 0, 0, 0, 1 }, .inserts = 1 },
        .{ .m = .{ 1, 0, 0, 0, 0, 1, 0, -1, 0 }, .inserts = 0 },
    };
    for (cases) |c| {
        var s = TestStream{};
        defer s.deinit();
        _ = try s.node(min_node_size, 31);
        const plug = try s.node(min_node_size, parametric_node);
        const inst = try s.node(280, 15);
        for (c.m, 0..) |x, i| s.put(inst + 150 + 8 * i, x);
        try s.end();
        try s.end();
        var tree = try parseTree(a, s.buf.items);
        defer testFreeTree(&tree);
        const ref_off = s.buf.items.len - 84;
        try s.buf.appendNTimes(a, 0, 12);
        std.mem.writeInt(u64, s.buf.items[ref_off + 84 ..][0..8], 0x200, .little);
        var tw = TestWalk.init();
        defer tw.deinit();
        try tw.by_addr.put(0x200, 1);
        var blocks = [_]BlockDef{ .{ .addr = plug, .container = true, .parametric = true }, .{ .addr = 0x200 } };
        var ctx = tw.walk(s.buf.items, &tree, &.{}, &blocks);
        ctx.ref_off = ref_off;
        ctx.ref_entries = 1;
        var out: std.Io.Writer.Allocating = .init(a);
        defer out.deinit();
        _ = try emitDefinition(&out.writer, &ctx, plug, 0, true, true, 0);
        try std.testing.expectEqual(c.inserts, std.mem.count(u8, out.written(), "\nINSERT\n"));
        try std.testing.expectEqual(1 - c.inserts, tw.plan.tilted_plan_inserts);
        try std.testing.expectEqual(c.inserts, blocks[1].placed);
    }
}

test "recordsKey: twins of one seat share a key, and distinct instances with equal records do not" {
    const a = std.testing.allocator;
    var s = TestStream{};
    defer s.deinit();
    _ = try s.node(min_node_size, 31);
    // Three instances, each followed by its record: 0 and 1 are the two copies of one seat
    // (a plug-in holds it directly and in a group), 2 is another seat at another placement.
    // The records' bytes are equal throughout.
    var inst: [3]usize = undefined;
    var rec: [3]usize = undefined;
    for (&inst, &rec, [3]f64{ 100, 100, 200 }) |*io, *ro, x| {
        io.* = try s.node(280, 15);
        for ([9]f64{ 1, 0, 0, 0, 1, 0, 0, 0, 1 }, 0..) |v, k| s.put(io.* + 150 + 8 * k, v);
        s.put(io.* + 222, x);
        ro.* = try s.node(90, 48);
        @memcpy(s.buf.items[ro.* + 80 ..][0..10], "123456789a");
    }
    try s.end();
    var tree = try parseTree(a, s.buf.items);
    defer testFreeTree(&tree);
    var r: [3]u32 = undefined;
    for (rec, &r) |o, *j| j.* = tree.by_off.get(o).?;
    const b = s.buf.items;
    // The plan form wrote seat 0 with its ATTRIBs.
    var plan: std.AutoHashMapUnmanaged(u64, void) = .empty;
    defer plan.deinit(a);
    try plan.put(a, recordsKey(b, &tree, 0, 1, inst[0], r[0..1]), {});
    // (a) Both 3D copies of seat 0 leave their ATTRIBs to it.
    try std.testing.expect(plan.contains(recordsKey(b, &tree, 0, 1, inst[0], r[0..1])));
    try std.testing.expect(plan.contains(recordsKey(b, &tree, 0, 1, inst[1], r[1..2])));
    // (b) Seat 2 has equal records but its own placement; the plan form did not write it, so
    // it keeps its ATTRIBs.
    try std.testing.expect(!plan.contains(recordsKey(b, &tree, 0, 1, inst[2], r[2..3])));
    // Another block, another definition or other records give another key.
    try std.testing.expect(!plan.contains(recordsKey(b, &tree, 5, 1, inst[0], r[0..1])));
    try std.testing.expect(!plan.contains(recordsKey(b, &tree, 0, 2, inst[0], r[0..1])));
    try std.testing.expect(!plan.contains(recordsKey(b, &tree, 0, 1, inst[0], r[0..2])));
    // A copy at the same placement with another scale is another instance.
    s.put(inst[1] + 256, 2);
    try std.testing.expect(!plan.contains(recordsKey(b, &tree, 0, 1, inst[1], r[1..2])));
    s.put(inst[1] + 256, 0);
    s.buf.items[rec[1] + 89] = 'b';
    try std.testing.expect(!plan.contains(recordsKey(b, &tree, 0, 1, inst[1], r[1..2])));
}

test "emitPluginDefinition: no INSERT for a symbol instance whose definition draws nothing" {
    const a = std.testing.allocator;
    // `draws` bits of the definition: 0 draws nothing, 1 draws 2D, 16 holds a light alone.
    // Without `draws` (a test walk with no `Complete`) the INSERT stays.
    const Case = struct { bits: ?u8, inserts: usize };
    for ([_]Case{ .{ .bits = 0, .inserts = 0 }, .{ .bits = 1, .inserts = 1 }, .{ .bits = 16, .inserts = 1 }, .{ .bits = null, .inserts = 1 } }) |c| {
        var s = TestStream{};
        defer s.deinit();
        _ = try s.node(min_node_size, 31);
        const plug = try s.node(min_node_size, parametric_node);
        const inst = try s.node(280, 15);
        for ([9]f64{ 1, 0, 0, 0, 1, 0, 0, 0, 1 }, 0..) |x, i| s.put(inst + 150 + 8 * i, x);
        try s.end();
        try s.end();
        const def = try s.node(min_node_size, 16);
        try s.end();
        var tree = try parseTree(a, s.buf.items);
        defer testFreeTree(&tree);
        const ref_off = s.buf.items.len - 84;
        try s.buf.appendNTimes(a, 0, 12);
        std.mem.writeInt(u64, s.buf.items[ref_off + 84 ..][0..8], 0x200, .little);
        var tw = TestWalk.init();
        defer tw.deinit();
        try tw.by_addr.put(0x200, 1);
        try tw.def_offs.put(0x200, def);
        var blocks = [_]BlockDef{ .{ .addr = plug, .container = true, .parametric = true }, .{ .addr = 0x200 } };
        const draws = try a.alloc(u8, tree.td.len);
        defer a.free(draws);
        @memset(draws, 0);
        if (c.bits) |b| draws[tree.by_off.get(def).?] = b;
        var ctx = tw.walk(s.buf.items, &tree, &.{}, &blocks);
        ctx.draws = if (c.bits != null) draws else &.{};
        ctx.ref_off = ref_off;
        ctx.ref_entries = 1;
        var out: std.Io.Writer.Allocating = .init(a);
        defer out.deinit();
        _ = try emitDefinition(&out.writer, &ctx, plug, 0, true, true, 0);
        try std.testing.expectEqual(c.inserts, std.mem.count(u8, out.written(), "\nINSERT\n"));
        try std.testing.expectEqual(c.inserts, blocks[1].placed);
    }
}

test "emitPluginDefinition: a plug-in omits its component, gorp and gtap groups, and counts them as hybrid groups when it has 2D and a 3D-only instance in a symbol definition" {
    const a = std.testing.allocator;
    const Td5 = struct {
        // A closed 4-vertex td5 whose x runs from `x` to `x + 10`.
        pub fn put(st: *TestStream, x: f64) !void {
            const off = try st.node(144 + 16 * 4, 5);
            st.buf.items[off + 141] = 1;
            std.mem.writeInt(u16, st.buf.items[off + 142 ..][0..2], 4, .little);
            for ([4][2]f64{ .{ 0, 0 }, .{ 10, 0 }, .{ 10, 5 }, .{ 0, 5 } }, 0..) |q, i| {
                st.put(off + 144 + 16 * i, q[1]);
                st.put(off + 144 + 16 * i + 8, x + q[0]);
            }
        }
        pub fn tagged(st: *TestStream, tag: *const [4]u8, x: f64) !void {
            _ = try st.node(min_node_size, 11);
            const t = try st.node(84, 76);
            @memcpy(st.buf.items[t + 80 ..][0..4], tag);
            try put(st, x);
            try st.end();
        }
    };
    // `solid` sets whether the instance's definition is 3D-only. The direct td5 starts at
    // x = 100. The component group's td5 starts at 200, the gorp td5 at 300, the gtap td5 at 400.
    const Case = struct { parent: u8, solid: bool, match: bool = false, polylines: usize, groups: usize };
    // Only the direct td5 is written in every case.
    const cases = [_]Case{
        .{ .parent = 16, .solid = true, .polylines = 1, .groups = 3 },
        .{ .parent = 16, .solid = false, .polylines = 1, .groups = 0 },
        .{ .parent = 31, .solid = true, .polylines = 1, .groups = 0 },
        .{ .parent = 31, .solid = true, .match = true, .polylines = 1, .groups = 0 },
    };
    for (cases, 0..) |c, ci| {
        var s = TestStream{};
        defer s.deinit();
        const def = try s.node(min_node_size, 16);
        std.mem.writeInt(u16, s.buf.items[def + 0x1a ..][0..2], 7, .little);
        if (c.solid) {
            _ = try s.qpoly(&.{ .{ 0, 0, 0 }, .{ 100, 0, 0 }, .{ 100, 50, 0 } });
        } else try Td5.put(&s, 0);
        try s.end();
        _ = try s.node(min_node_size, c.parent);
        const plug = try s.node(min_node_size, parametric_node);
        try Td5.put(&s, 100);
        const comp = try s.node(min_node_size, 11);
        s.buf.items[comp + 0x2f] = 2;
        try Td5.put(&s, 200);
        try s.end();
        try Td5.tagged(&s, "gorp", 300);
        try Td5.tagged(&s, "gtap", 400);
        const inst = try s.node(280, 15);
        std.mem.writeInt(u32, s.buf.items[inst + 142 ..][0..4], 7, .little);
        for ([9]f64{ 1, 0, 0, 0, 1, 0, 0, 0, 1 }, 0..) |x, i| s.put(inst + 150 + 8 * i, x);
        try s.end();
        try s.end();
        var tree = try parseTree(a, s.buf.items);
        defer testFreeTree(&tree);
        var tw = TestWalk.init();
        defer tw.deinit();
        var blocks = [_]BlockDef{.{ .addr = plug, .container = true, .parametric = true }};
        var ctx = tw.walk(s.buf.items, &tree, &.{}, &blocks);
        ctx.match = c.match;
        var out: std.Io.Writer.Allocating = .init(a);
        defer out.deinit();
        _ = try emitDefinition(&out.writer, &ctx, plug, 0, true, true, 0);
        std.testing.expectEqual(c.polylines, std.mem.count(u8, out.written(), "\nPOLYLINE\n")) catch |err| {
            std.debug.print("case {d}\n{s}\n", .{ ci, out.written() });
            return err;
        };
        try std.testing.expect(std.mem.indexOf(u8, out.written(), "\n10\n100.000000\n") != null);
        try std.testing.expectEqual(c.groups, tw.plan.hybrid_groups);
    }
}

test "hiddenAtMedium: bit 0x02 of +0x63 on a td2 or td3, never on another type or a short node" {
    var buf = [_]u8{0} ** 0x64;
    buf[0x63] = 0x03;
    try std.testing.expect(hiddenAtMedium(&buf, 0, 2));
    try std.testing.expect(hiddenAtMedium(&buf, 0, 3));
    try std.testing.expect(!hiddenAtMedium(&buf, 0, 5));
    try std.testing.expect(!hiddenAtMedium(buf[0..0x63], 0, 2));
    buf[0x63] = 0x05;
    try std.testing.expect(!hiddenAtMedium(&buf, 0, 2));
}

test "emitPluginDefinition: a group of a plug-in that holds a plug-in writes nothing, with or without --match-vectorworks" {
    const a = std.testing.allocator;
    for ([_]bool{ false, true }) |nested| for ([_]bool{ false, true }) |match| {
        var s = TestStream{};
        defer s.deinit();
        const layer = try s.node(128, 31);
        const plug = try s.node(min_node_size, parametric_node);
        const comp = try s.node(min_node_size, 11);
        s.buf.items[comp + 0x2f] = 0x21;
        const off = try s.node(144 + 16 * 4, 5);
        s.buf.items[off + 141] = 1;
        std.mem.writeInt(u16, s.buf.items[off + 142 ..][0..2], 4, .little);
        for ([4][2]f64{ .{ 0, 0 }, .{ 10, 0 }, .{ 10, 8 }, .{ 0, 8 } }, 0..) |q, i| {
            s.put(off + 144 + 16 * i, q[1]);
            s.put(off + 144 + 16 * i + 8, q[0]);
        }
        for ([4]f64{ 0, 0, 8, 10 }, 0..) |v, i| s.put(off + 104 + 8 * i, v);
        try s.end();
        if (nested) {
            _ = try s.node(min_node_size, parametric_node);
            try s.end();
        }
        try s.end();
        var tree = try parseTree(a, s.buf.items);
        defer testFreeTree(&tree);
        var tw = TestWalk.init();
        defer tw.deinit();
        try tw.classes.put(0, layer);
        var blocks = [_]BlockDef{.{ .addr = plug, .container = true, .parametric = true }};
        var ctx = tw.walk(s.buf.items, &tree, &.{}, &blocks);
        ctx.match = match;
        var out: std.Io.Writer.Allocating = .init(a);
        defer out.deinit();
        _ = try emitDefinition(&out.writer, &ctx, plug, 0, true, true, 0);
        const skipped = nested;
        try std.testing.expectEqual(@as(usize, if (skipped) 0 else 1), std.mem.count(u8, out.written(), "\nPOLYLINE\n"));
        try std.testing.expectEqual(@as(usize, @intFromBool(skipped)), tw.plan.component_groups);
    };
}

test "assignGroupNames: a group in a symbol definition takes its number where its symbol is first used, not where the definition ends" {
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    _ = try main.testCompleteInst(&c, 12, main.test_identity, .{ 0, 0, 0 });
    _ = try main.testCompleteInst(&c, 11, main.test_identity, .{ 100, 0, 0 });
    try c.s.end();
    _ = try c.container(16, 11);
    const ga = try c.container(11, 13);
    _ = try testCompleteLine(&c, 0, 0, 10, 0);
    try c.s.end();
    try c.s.end();
    _ = try c.container(16, 12);
    const gb = try c.container(11, 14);
    _ = try testCompleteLine(&c, 0, 10, 10, 10);
    try c.s.end();
    try c.s.end();
    try c.finish(16, &.{});
    const t = try main.TestComplete.runWith(&c, &.{}, mesh_document_entries, .match, false);
    defer t.deinit();
    var names = try assignGroupNames(std.testing.allocator, &c.tree, t.cx.stream, t.cx.blocks.items);
    defer names.deinit();
    const blocks = t.cx.blocks.items;
    // The definition of ref 11 comes first in the stream, but the layer places ref 12 first.
    try std.testing.expectEqualStrings("Group", blocks[names.get(c.tree.by_off.get(gb).?).?].name());
    try std.testing.expectEqualStrings("Group-1", blocks[names.get(c.tree.by_off.get(ga).?).?].name());
}

test "assignGroupNames: a symbol placed twice is first used at its earlier instance" {
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    _ = try main.testCompleteInst(&c, 12, main.test_identity, .{ 0, 0, 0 });
    _ = try main.testCompleteInst(&c, 11, main.test_identity, .{ 100, 0, 0 });
    _ = try main.testCompleteInst(&c, 12, main.test_identity, .{ 200, 0, 0 });
    try c.s.end();
    _ = try c.container(16, 11);
    const ga = try c.container(11, 13);
    _ = try testCompleteLine(&c, 0, 0, 10, 0);
    try c.s.end();
    try c.s.end();
    _ = try c.container(16, 12);
    const gb = try c.container(11, 14);
    _ = try testCompleteLine(&c, 0, 10, 10, 10);
    try c.s.end();
    try c.s.end();
    try c.finish(16, &.{});
    const t = try main.TestComplete.runWith(&c, &.{}, mesh_document_entries, .match, false);
    defer t.deinit();
    var names = try assignGroupNames(std.testing.allocator, &c.tree, t.cx.stream, t.cx.blocks.items);
    defer names.deinit();
    const blocks = t.cx.blocks.items;
    // Ref 12 is placed before and after ref 11; its first instance decides.
    try std.testing.expectEqualStrings("Group", blocks[names.get(c.tree.by_off.get(gb).?).?].name());
    try std.testing.expectEqualStrings("Group-1", blocks[names.get(c.tree.by_off.get(ga).?).?].name());
}

test "assignGroupNames: a symbol placed only inside another symbol is first used where that symbol is" {
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    _ = try main.testCompleteInst(&c, 13, main.test_identity, .{ 0, 0, 0 });
    _ = try main.testCompleteInst(&c, 12, main.test_identity, .{ 100, 0, 0 });
    try c.s.end();
    _ = try c.container(16, 11);
    const ga = try c.container(11, 14);
    _ = try testCompleteLine(&c, 0, 0, 10, 0);
    try c.s.end();
    try c.s.end();
    _ = try c.container(16, 12);
    const gb = try c.container(11, 15);
    _ = try testCompleteLine(&c, 0, 10, 10, 10);
    try c.s.end();
    try c.s.end();
    _ = try c.container(16, 13);
    _ = try main.testCompleteInst(&c, 11, main.test_identity, .{ 0, 0, 0 });
    try c.s.end();
    try c.finish(16, &.{});
    const t = try main.TestComplete.runWith(&c, &.{}, mesh_document_entries, .match, false);
    defer t.deinit();
    var names = try assignGroupNames(std.testing.allocator, &c.tree, t.cx.stream, t.cx.blocks.items);
    defer names.deinit();
    const blocks = t.cx.blocks.items;
    // Ref 11 is placed only in the definition of ref 13, which the layer places before ref 12.
    try std.testing.expectEqualStrings("Group", blocks[names.get(c.tree.by_off.get(ga).?).?].name());
    try std.testing.expectEqualStrings("Group-1", blocks[names.get(c.tree.by_off.get(gb).?).?].name());
}

test "emitPluginDefinition: with groups set, a drawn td11 is a block placed by an identity INSERT, an empty one is none, and nameGroups numbers the inner group first" {
    const a = std.testing.allocator;
    var s = TestStream{};
    defer s.deinit();
    const layer = try s.node(128, 31);
    const plug = try s.node(min_node_size, parametric_node);
    const T = struct {
        pub fn line(st: *TestStream, x: f64) !void {
            const off = try st.node(140, 2);
            std.mem.writeInt(i32, st.buf.items[off + 0x50 ..][0..4], 2, .little);
            for ([_]f64{ 0, x, 5, x }, 0..) |v, i| st.put(off + 104 + 8 * i, v);
        }
    };
    _ = try s.node(min_node_size, 11);
    try s.end();
    const outer = try s.node(min_node_size, 11);
    const inner = try s.node(min_node_size, 11);
    try T.line(&s, 1);
    try s.end();
    try T.line(&s, 2);
    try s.end();
    try T.line(&s, 3);
    try s.end();
    try s.end();
    var tree = try parseTree(a, s.buf.items);
    defer testFreeTree(&tree);
    var tw = TestWalk.init();
    defer tw.deinit();
    try tw.classes.put(0, layer);
    var blocks = [_]BlockDef{.{ .addr = plug, .container = true, .parametric = true }};
    blocks[0].name_len = (try std.fmt.bufPrint(&blocks[0].name_buf, "plug", .{})).len;
    var groups = std.ArrayList(GroupBlock).empty;
    defer {
        for (groups.items) |g| a.free(g.text);
        groups.deinit(a);
    }
    var ctx = tw.walk(s.buf.items, &tree, &.{}, &blocks);
    ctx.match = true;
    ctx.groups = &groups;
    var out: std.Io.Writer.Allocating = .init(a);
    defer out.deinit();
    _ = try emitDefinition(&out.writer, &ctx, plug, 0, true, true, 7);
    try std.testing.expectEqual(@as(usize, 2), groups.items.len);
    const io = tree.by_off.get(inner).?;
    const oo = tree.by_off.get(outer).?;
    var defs = [_]BlockDef{ groups.items[0].def, groups.items[1].def, blocks[0] };
    var all: std.Io.Writer.Allocating = .init(a);
    defer all.deinit();
    try all.writer.writeAll(out.written());
    for (groups.items) |g| {
        try all.writer.print("0\nBLOCK\n2\n{s}\n", .{g.def.name()});
        try all.writer.writeAll(g.text);
    }
    const named = try nameGroups(a, &tree, "", &defs, all.written());
    defer a.free(named);
    try std.testing.expectEqual(@as(?usize, null), std.mem.indexOfScalar(u8, named, 0xff));
    try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, named, "\nAcDbBlockReference\n2\nGroup-1\n10\n0.000000\n20\n0.000000\n30\n0.000000\n41\n1.000000\n42\n1.000000\n43\n1.0\n50\n0.000000\n"));
    try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, named, "\nAcDbBlockReference\n2\nGroup\n"));
    try std.testing.expectEqual(@as(usize, 3), std.mem.count(u8, named, "0\nLINE\n"));
    const root_text = out.written();
    try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, root_text, "0\nLINE\n"));
    try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, root_text, "0\nINSERT\n"));
    for (groups.items) |g| {
        try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, g.text, "0\nLINE\n"));
        try std.testing.expectEqual(@as(usize, @intFromBool(g.node == oo)), std.mem.count(u8, g.text, "0\nINSERT\n"));
        const owner = try std.fmt.allocPrint(a, "330\n{X}\n", .{g.def.record_handle});
        defer a.free(owner);
        try std.testing.expect(std.mem.indexOf(u8, g.text, owner) != null);
    }
    try std.testing.expectEqualStrings("Group", defs[if (groups.items[0].node == io) 0 else 1].name());
    try std.testing.expectEqualStrings("Group-1", defs[if (groups.items[0].node == oo) 0 else 1].name());
}

test "emitPluginDefinition: a group block of a plug-in whose record comes first carries it as ATTRIBs on its INSERT, and a group whose record follows a member does not" {
    const a = std.testing.allocator;
    var s = TestStream{};
    defer s.deinit();
    const layer = try s.node(128, 31);
    const plug = try s.node(min_node_size, parametric_node);
    const T = struct {
        pub fn line(st: *TestStream, x: f64) !void {
            const off = try st.node(140, 2);
            std.mem.writeInt(i32, st.buf.items[off + 0x50 ..][0..4], 2, .little);
            for ([_]f64{ 0, x, 5, x }, 0..) |v, i| st.put(off + 104 + 8 * i, v);
        }
        pub fn record(st: *TestStream) !void {
            const rec = try st.node(96, 48);
            std.mem.writeInt(u32, st.buf.items[rec + 80 ..][0..4], 9, .little);
        }
    };
    const owns = try s.node(min_node_size, 11);
    _ = try s.node(min_node_size, 76);
    try T.record(&s);
    try T.line(&s, 1);
    try s.end();
    const after = try s.node(min_node_size, 11);
    try T.line(&s, 2);
    try T.record(&s);
    try s.end();
    try s.end();
    var tree = try parseTree(a, s.buf.items);
    defer testFreeTree(&tree);
    var tw = TestWalk.init();
    defer tw.deinit();
    try tw.classes.put(0, layer);
    try tw.formats.map.put(tw.formats.arena.allocator(), 9, .{ .name = "R", .fields = &.{.{ .style = 1, .offset = 0, .name = "tag" }} });
    var blocks = [_]BlockDef{.{ .addr = plug, .container = true, .parametric = true }};
    blocks[0].name_len = (try std.fmt.bufPrint(&blocks[0].name_buf, "plug", .{})).len;
    var groups = std.ArrayList(GroupBlock).empty;
    defer {
        for (groups.items) |g| a.free(g.text);
        groups.deinit(a);
    }
    var ctx = tw.walk(s.buf.items, &tree, &.{}, &blocks);
    ctx.match = true;
    ctx.groups = &groups;
    var out: std.Io.Writer.Allocating = .init(a);
    defer out.deinit();
    _ = try emitDefinition(&out.writer, &ctx, plug, 0, true, true, 7);
    try std.testing.expect(groupOwnsRecords(&tree, tree.by_off.get(owns).?));
    try std.testing.expect(!groupOwnsRecords(&tree, tree.by_off.get(after).?));
    const o = out.written();
    try std.testing.expectEqual(@as(usize, 2), std.mem.count(u8, o, "0\nINSERT\n"));
    try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, o, "\n66\n1\n"));
    try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, o, "0\nATTRIB\n"));
    try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, o, "\n2\ntag\n"));
    try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, o, "0\nSEQEND\n"));
    try std.testing.expectEqual(@as(usize, 1), tw.counts[4]);
}

test "emitPluginDefinition: a solid white oval of the plug-in writes a WIPEOUT before it in stream order, in a group too, and the top view group is omitted" {
    const a = std.testing.allocator;
    const Put = struct {
        // A closed 4-vertex td5 over x `x0..x1` and y `y0..y1`, with that header box at +104.
        pub fn td5(st: *TestStream, r: [4]f64) !void {
            const x0, const y0, const x1, const y1 = r;
            const off = try st.node(144 + 16 * 4, 5);
            st.buf.items[off + 141] = 1;
            std.mem.writeInt(u16, st.buf.items[off + 142 ..][0..2], 4, .little);
            for ([4][2]f64{ .{ x0, y0 }, .{ x1, y0 }, .{ x1, y1 }, .{ x0, y1 } }, 0..) |q, i| {
                st.put(off + 144 + 16 * i, q[1]);
                st.put(off + 144 + 16 * i + 8, q[0]);
            }
            for ([4]f64{ y0, x0, y1, x1 }, 0..) |v, i| st.put(off + 104 + 8 * i, v);
        }
        // A white oval with line style 2 and fill pattern `fpat` over x 0..10 and y 0..10.
        pub fn oval(st: *TestStream, fpat: i32) !void {
            const off = try st.node(188, 4);
            std.mem.writeInt(i32, st.buf.items[off + 0x50 ..][0..4], 2, .little);
            // Line weight 2 mils, so the outline is drawn (`weightless`).
            std.mem.writeInt(u16, st.buf.items[off + 0x54 ..][0..2], 2, .little);
            std.mem.writeInt(u16, st.buf.items[off + 0x58 ..][0..2], mask_fill, .little);
            std.mem.writeInt(i32, st.buf.items[off + 0x64 ..][0..4], fpat, .little);
            for ([4]f64{ 0, 0, 10, 10 }, 0..) |v, i| st.put(off + 104 + 8 * i, v);
            // Corner (y 0, x 0), direction (dy 0, dx 1), lengths 10 and 10.
            st.put(off + 164, 1);
            st.put(off + 172, 10);
            st.put(off + 180, 10);
            try st.end();
        }
    };
    // `rail` is the td5 in the plain group. `view` is the td5 in the top view group. `twin`
    // puts a copy of the oval in the plain group, which `entityKey` drops. `nested` puts the
    // oval in the plain group after the rail.
    const Case = struct { name: []const u8, fpat: i32 = 1, rail: ?[4]f64 = null, view: [4]f64 = .{ 500, 0, 510, 10 }, twin: bool = false, nested: bool = false, masks: usize };
    const cases = [_]Case{
        .{ .name = "rail under the oval", .rail = .{ 5, 2, 15, 8 }, .masks = 1 },
        .{ .name = "fill pattern 0", .fpat = 0, .rail = .{ 5, 2, 15, 8 }, .masks = 0 },
        .{ .name = "rail away from the oval", .rail = .{ 50, 2, 60, 8 }, .masks = 1 },
        .{ .name = "frame around the oval, header boxes overlap", .rail = .{ -5, -5, 15, 15 }, .masks = 1 },
        .{ .name = "frame on the oval's box, touching it", .rail = .{ 0, 0, 10, 10 }, .masks = 1 },
        .{ .name = "only the omitted top view group lies under the oval", .view = .{ 5, 2, 15, 8 }, .masks = 1 },
        .{ .name = "the direct oval is a dropped twin of the grouped oval", .twin = true, .masks = 1 },
        .{ .name = "the oval is in a group", .rail = .{ 5, 2, 15, 8 }, .nested = true, .masks = 1 },
        .{ .name = "the oval is in a group, nothing else is written", .nested = true, .masks = 1 },
        .{ .name = "the oval is in a group, fill pattern 0", .fpat = 0, .nested = true, .masks = 0 },
    };
    for (cases) |c| {
        var s = TestStream{};
        defer s.deinit();
        // The layer's zero bytes at +80..+94 serve as class 0's record: no class flag is set.
        const layer = try s.node(128, 31);
        const plug = try s.node(min_node_size, parametric_node);
        const comp = try s.node(min_node_size, 11);
        s.buf.items[comp + 0x2f] = 2;
        const tag = try s.node(156, 76);
        @memcpy(s.buf.items[tag + 80 ..][0..4], "TDMD");
        @memcpy(s.buf.items[tag + 86 ..][0..4], "paws");
        s.put(tag + 136, 1);
        try Put.td5(&s, c.view);
        try s.end();
        _ = try s.node(min_node_size, 11);
        if (c.twin) try Put.oval(&s, c.fpat);
        if (c.rail) |r| try Put.td5(&s, r);
        if (c.nested) try Put.oval(&s, c.fpat);
        try s.end();
        if (!c.nested) try Put.oval(&s, c.fpat);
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
        const o = out.written();
        std.testing.expectEqual(c.masks, std.mem.count(u8, o, "\nWIPEOUT\n")) catch |err| {
            std.debug.print("case {s}\n{s}\n", .{ c.name, o });
            return err;
        };
        try std.testing.expectEqual(@as(usize, if (c.rail != null) 1 else 0), std.mem.count(u8, o, "\nPOLYLINE\n"));
        try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, o, "\nELLIPSE\n"));
        // The export skips every data group of a plug-in, the top view group among them,
        // before the component group test counts it, so the count stays 0. The POLYLINE count
        // above shows the view group's td5 is not written.
        try std.testing.expectEqual(@as(usize, 0), tw.plan.component_groups);
        const oval = std.mem.indexOf(u8, o, "\nELLIPSE\n").?;
        try std.testing.expect(std.mem.indexOf(u8, o, "100\nAcDbEllipse\n10\n5.000000\n20\n5.000000\n30\n0.0\n") != null);
        try std.testing.expect(std.mem.indexOf(u8, o, "\n40\n1.000000000\n41\n0.0\n") != null);
        if (c.masks != 0) {
            const mask = std.mem.indexOf(u8, o, "\nWIPEOUT\n").?;
            try std.testing.expect(mask < oval);
            if (std.mem.indexOf(u8, o, "\nPOLYLINE\n")) |rail| try std.testing.expect(rail < mask);
        }
    }
}

test "emitPluginDefinition: the marker of a white oval comes before its WIPEOUT, so tagBody tags the WIPEOUT with the oval" {
    const a = std.testing.allocator;
    var s = TestStream{};
    defer s.deinit();
    const layer = try s.node(128, 31);
    const plug = try s.node(min_node_size, parametric_node);
    var ovals: [2]usize = undefined;
    for (&ovals, 0..) |*ov, k| {
        const off = try s.node(188, 4);
        std.mem.writeInt(i32, s.buf.items[off + 0x50 ..][0..4], 2, .little);
        std.mem.writeInt(u16, s.buf.items[off + 0x58 ..][0..2], mask_fill, .little);
        std.mem.writeInt(i32, s.buf.items[off + 0x64 ..][0..4], 1, .little);
        const x: f64 = 100 * @as(f64, @floatFromInt(k));
        for ([4]f64{ 0, x, 10, x + 10 }, 0..) |v, i| s.put(off + 104 + 8 * i, v);
        s.put(off + 148, x);
        s.put(off + 164, 1);
        s.put(off + 172, 10);
        s.put(off + 180, 10);
        ov.* = off;
    }
    try s.end();
    var tree = try parseTree(a, s.buf.items);
    defer testFreeTree(&tree);
    var tw = TestWalk.init();
    defer tw.deinit();
    try tw.classes.put(0, layer);
    var blocks = [_]BlockDef{.{ .addr = plug, .container = true, .parametric = true }};
    var ctx = tw.walk(s.buf.items, &tree, &.{}, &blocks);
    ctx.tag_children = true;
    var out: std.Io.Writer.Allocating = .init(a);
    defer out.deinit();
    _ = try emitDefinition(&out.writer, &ctx, plug, 0, true, true, 0);
    const o = out.written();
    try std.testing.expectEqual(@as(usize, 2), std.mem.count(u8, o, "\nWIPEOUT\n"));
    var at: usize = 0;
    for (ovals) |ov| {
        var buf: [32]u8 = undefined;
        const mark = try std.fmt.bufPrint(&buf, child_mark ++ "{d}\n", .{ov});
        const m = std.mem.indexOfPos(u8, o, at, mark).?;
        const wipe = std.mem.indexOfPos(u8, o, m, "\nWIPEOUT\n").?;
        try std.testing.expect(std.mem.indexOfPos(u8, o, m + mark.len, child_mark) orelse o.len > wipe);
        at = wipe;
    }
}

/// A plug-in holding one oval of line style 2 and line weight 0, white-filled or unfilled, `size`
/// units across.
fn testWeightlessOval(s: *TestStream, filled: bool, size: f64) !usize {
    return testWeightlessShape(s, 4, filled, size);
}

/// As `testWeightlessOval`, with node type `td`: 4 for an oval, 3 for a box. Both read the same
/// fields.
fn testWeightlessShape(s: *TestStream, td: u8, filled: bool, size: f64) !usize {
    const plug = try s.node(min_node_size, parametric_node);
    const off = try s.node(188, td);
    std.mem.writeInt(i32, s.buf.items[off + 0x50 ..][0..4], 2, .little);
    std.mem.writeInt(u16, s.buf.items[off + 0x58 ..][0..2], mask_fill, .little);
    std.mem.writeInt(i32, s.buf.items[off + 0x64 ..][0..4], if (filled) 1 else 0, .little);
    for ([4]f64{ 0, 0, size, size }, 0..) |v, i| s.put(off + 104 + 8 * i, v);
    s.put(off + 164, 1);
    s.put(off + 172, size);
    s.put(off + 180, size);
    try s.end();
    return plug;
}

test "emitDefinition: a filled oval of line weight 0 writes its fill and no outline, in both modes" {
    const a = std.testing.allocator;
    var s = TestStream{};
    defer s.deinit();
    const layer = try s.node(128, 31);
    const plug = try testWeightlessOval(&s, true, 10);
    var tree = try parseTree(a, s.buf.items);
    defer testFreeTree(&tree);
    for ([2]bool{ false, true }) |match| {
        var tw = TestWalk.init();
        defer tw.deinit();
        try tw.classes.put(0, layer);
        var blocks = [_]BlockDef{.{ .addr = plug, .container = true, .parametric = true }};
        var ctx = tw.walk(s.buf.items, &tree, &.{}, &blocks);
        ctx.match = match;
        var out: std.Io.Writer.Allocating = .init(a);
        defer out.deinit();
        _ = try emitDefinition(&out.writer, &ctx, plug, 0, true, true, 0);
        try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, out.written(), "\nWIPEOUT\n"));
        try std.testing.expectEqual(@as(usize, 0), std.mem.count(u8, out.written(), "\nELLIPSE\n") + std.mem.count(u8, out.written(), "\nCIRCLE\n"));
    }
}

test "emitDefinition: an unfilled oval of line weight 0 keeps its outline by default and writes nothing under --match-vectorworks" {
    const a = std.testing.allocator;
    var s = TestStream{};
    defer s.deinit();
    const layer = try s.node(128, 31);
    const plug = try testWeightlessOval(&s, false, 10);
    var tree = try parseTree(a, s.buf.items);
    defer testFreeTree(&tree);
    for ([2]bool{ false, true }) |match| {
        var tw = TestWalk.init();
        defer tw.deinit();
        try tw.classes.put(0, layer);
        var blocks = [_]BlockDef{.{ .addr = plug, .container = true, .parametric = true }};
        var ctx = tw.walk(s.buf.items, &tree, &.{}, &blocks);
        ctx.match = match;
        var out: std.Io.Writer.Allocating = .init(a);
        defer out.deinit();
        _ = try emitDefinition(&out.writer, &ctx, plug, 0, true, true, 0);
        try std.testing.expectEqual(@as(usize, 0), std.mem.count(u8, out.written(), "\nWIPEOUT\n"));
        try std.testing.expectEqual(@as(usize, if (match) 0 else 1), std.mem.count(u8, out.written(), "\nELLIPSE\n") + std.mem.count(u8, out.written(), "\nCIRCLE\n"));
    }
}

test "emitDefinition: a white shape of line weight 0 whose mask writes nothing writes nothing and counts nothing" {
    const a = std.testing.allocator;
    // An oval with fills off, and a zero-size box with fills on, which emitWipeout declines: the
    // mask writes nothing either way. A zero-size oval would not do: ovalGeom refuses it before
    // any piece is made.
    for ([2]struct { td: u8, fills: bool, size: f64 }{ .{ .td = 4, .fills = false, .size = 10 }, .{ .td = 3, .fills = true, .size = 0 } }) |c| {
        var s = TestStream{};
        defer s.deinit();
        const layer = try s.node(128, 31);
        const plug = try testWeightlessShape(&s, c.td, true, c.size);
        var tree = try parseTree(a, s.buf.items);
        defer testFreeTree(&tree);
        var tw = TestWalk.init();
        defer tw.deinit();
        try tw.classes.put(0, layer);
        var blocks = [_]BlockDef{.{ .addr = plug, .container = true, .parametric = true }};
        var ctx = tw.walk(s.buf.items, &tree, &.{}, &blocks);
        ctx.fills = c.fills;
        var out: std.Io.Writer.Allocating = .init(a);
        defer out.deinit();
        const n = try emitDefinition(&out.writer, &ctx, plug, 0, true, true, 0);
        try std.testing.expectEqual(@as(usize, 0), n);
        for ([_][]const u8{ "\nWIPEOUT\n", "\nHATCH\n", "\nELLIPSE\n", "\nCIRCLE\n", "\nPOLYLINE\n", "\nLWPOLYLINE\n" }) |e|
            try std.testing.expectEqual(@as(usize, 0), std.mem.count(u8, out.written(), e));
    }
}

test "emitPluginDefinition: --vw-fills=0 writes the white ovals with no WIPEOUT" {
    const a = std.testing.allocator;
    var s = TestStream{};
    defer s.deinit();
    const layer = try s.node(128, 31);
    const plug = try s.node(min_node_size, parametric_node);
    for (0..2) |k| {
        const off = try s.node(188, 4);
        std.mem.writeInt(i32, s.buf.items[off + 0x50 ..][0..4], 2, .little);
        // A line weight, so each oval writes its outline as well as its fill.
        std.mem.writeInt(u16, s.buf.items[off + 0x54 ..][0..2], 7, .little);
        std.mem.writeInt(u16, s.buf.items[off + 0x58 ..][0..2], mask_fill, .little);
        std.mem.writeInt(i32, s.buf.items[off + 0x64 ..][0..4], 1, .little);
        const x: f64 = 100 * @as(f64, @floatFromInt(k));
        for ([4]f64{ 0, x, 10, x + 10 }, 0..) |v, i| s.put(off + 104 + 8 * i, v);
        s.put(off + 148, x);
        s.put(off + 164, 1);
        s.put(off + 172, 10);
        s.put(off + 180, 10);
    }
    try s.end();
    var tree = try parseTree(a, s.buf.items);
    defer testFreeTree(&tree);
    var written: [2][]u8 = undefined;
    for (&written, [2]bool{ true, false }) |*o, fills| {
        var tw = TestWalk.init();
        defer tw.deinit();
        try tw.classes.put(0, layer);
        var blocks = [_]BlockDef{.{ .addr = plug, .container = true, .parametric = true }};
        var ctx = tw.walk(s.buf.items, &tree, &.{}, &blocks);
        ctx.fills = fills;
        var out: std.Io.Writer.Allocating = .init(a);
        defer out.deinit();
        _ = try emitDefinition(&out.writer, &ctx, plug, 0, true, true, 0);
        o.* = try a.dupe(u8, out.written());
        try std.testing.expectEqual(@as(usize, if (fills) 2 else 0), tw.counts[10]);
    }
    defer for (written) |o| a.free(o);
    try std.testing.expectEqual(@as(usize, 2), std.mem.count(u8, written[0], "\nWIPEOUT\n"));
    try std.testing.expectEqual(@as(usize, 0), std.mem.count(u8, written[1], "\nWIPEOUT\n"));
    try std.testing.expectEqual(@as(usize, 2), std.mem.count(u8, written[1], "\nELLIPSE\n") + std.mem.count(u8, written[1], "\nCIRCLE\n"));
}

test "emitPluginDefinition: the white td 5 of a cabinet plug-in two td 11 groups down writes a WIPEOUT with no overlap in the plug-in" {
    const a = std.testing.allocator;
    // A closed 4-vertex td5 over x `x0..x1` and y `y0..y1`, with that header box at +104.
    // `white` sets the Cabinet 0x2D5987C6 fields: line style 2, line weight 7, fill 0x0100 and
    // fill pattern 1.
    const Put = struct {
        pub fn td5(st: *TestStream, r: [4]f64, white: bool) !void {
            const x0, const y0, const x1, const y1 = r;
            const off = try st.node(144 + 16 * 4, 5);
            st.buf.items[off + 141] = 1;
            std.mem.writeInt(u16, st.buf.items[off + 142 ..][0..2], 4, .little);
            for ([4][2]f64{ .{ x0, y0 }, .{ x1, y0 }, .{ x1, y1 }, .{ x0, y1 } }, 0..) |q, i| {
                st.put(off + 144 + 16 * i, q[1]);
                st.put(off + 144 + 16 * i + 8, q[0]);
            }
            for ([4]f64{ y0, x0, y1, x1 }, 0..) |v, i| st.put(off + 104 + 8 * i, v);
            if (white) {
                std.mem.writeInt(i32, st.buf.items[off + 0x50 ..][0..4], 2, .little);
                st.buf.items[off + 0x54] = 7;
                std.mem.writeInt(u16, st.buf.items[off + 0x58 ..][0..2], mask_fill, .little);
                std.mem.writeInt(i32, st.buf.items[off + 0x64 ..][0..4], 1, .little);
            }
        }
    };
    // `lines_first` puts the group of lines before the cabinet groups in the stream.
    for ([_]bool{ true, false }) |lines_first| {
        var s = TestStream{};
        defer s.deinit();
        const layer = try s.node(128, 31);
        const plug = try s.node(min_node_size, parametric_node);
        if (lines_first) {
            _ = try s.node(min_node_size, 11);
            try Put.td5(&s, .{ 600, 0, 700, 50 }, false);
            try s.end();
        }
        _ = try s.node(min_node_size, 11);
        _ = try s.node(min_node_size, 11);
        try Put.td5(&s, .{ 0, 0, 450, 575 }, true);
        try s.end();
        try s.end();
        if (!lines_first) {
            _ = try s.node(min_node_size, 11);
            try Put.td5(&s, .{ 600, 0, 700, 50 }, false);
            try s.end();
        }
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
        const o = out.written();
        try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, o, "\nWIPEOUT\n"));
        try std.testing.expectEqual(@as(usize, 2), std.mem.count(u8, o, "\nPOLYLINE\n"));
        const mask = std.mem.indexOf(u8, o, "\nWIPEOUT\n").?;
        const cabinet = std.mem.indexOf(u8, o, "\n10\n450.000000\n").?;
        const lines = std.mem.indexOf(u8, o, "\n10\n600.000000\n").?;
        try std.testing.expect(mask < cabinet);
        try std.testing.expect(std.mem.indexOf(u8, o[mask..cabinet], "\nPOLYLINE\n") != null);
        try std.testing.expectEqual(lines_first, lines < mask);
    }
}

test "emitFullQPoly: points scale by k, and a point that differs from the one before in z alone is kept" {
    const a = std.testing.allocator;
    var s = TestStream{};
    defer s.deinit();
    const def = try s.node(min_node_size, 16);
    std.mem.writeInt(u16, s.buf.items[def + 0x1a ..][0..2], 7, .little);
    // The second point repeats the first in x and y and rises 50 in z. The last repeats the third.
    _ = try s.qpoly(&.{ .{ 0, 0, 0 }, .{ 0, 0, 50 }, .{ 100, 0, 50 }, .{ 100, 0, 50 }, .{ 100, 40, 50 } });
    try s.end();
    const inst = try s.node(280, 15);
    std.mem.writeInt(u32, s.buf.items[inst + 142 ..][0..4], 7, .little);
    for (testRot(0, 0.5), 0..) |x, i| s.put(inst + 150 + 8 * i, x);
    var tree = try parseTree(a, s.buf.items);
    defer testFreeTree(&tree);
    const addr: u64 = 0x100;
    var tw = TestWalk.init();
    defer tw.deinit();
    try tw.def_offs.put(addr, def);
    var edges = std.ArrayList(Edge).empty;
    defer edges.deinit(a);
    var it = tree.children(tree.by_off.get(def).?);
    while (it.next_()) |ci| try edges.append(a, .{ .owner = addr, .off = tree.off[ci], .td = tree.td[ci], .size = std.mem.readInt(u32, s.buf.items[tree.off[ci]..][0..4], .little) });
    var blocks = [_]BlockDef{.{ .addr = addr }};
    try assignPlanModes(a, &blocks, &tw.def_offs, &tree, s.buf.items, 25.4, &tw.plan);
    try std.testing.expectEqual(PlanMode.full, blocks[0].plan_mode);
    var ctx = tw.walk(s.buf.items, &tree, edges.items, &blocks);
    ctx.k = 25.4;
    ctx.box3 = &blocks[0].box3;
    var out: std.Io.Writer.Allocating = .init(a);
    defer out.deinit();
    try std.testing.expectEqual(@as(usize, 1), try emitDefinition(&out.writer, &ctx, addr, 0, false, false, 0));
    try std.testing.expectEqual([6]f64{ 0, 0, 0, 2540, 1016, 1270 }, blocks[0].box3);
    try std.testing.expect(tw.bbox[0] > tw.bbox[2]);
    const text = out.written();
    // Four points are kept, so the closed polygon is one 3DFACE.
    try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, text, "\n3DFACE\n"));
    try std.testing.expect(std.mem.indexOf(u8, text, "11\n0.000000\n21\n0.000000\n31\n1270.000000\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, text, "13\n2540.000000\n23\n1016.000000\n33\n1270.000000\n") != null);
}

test "emitFullQPoly: a last point equal to the first in x, y and z is dropped, and one that differs in any axis is kept" {
    const a = std.testing.allocator;
    var s = TestStream{};
    defer s.deinit();
    const def = try s.node(min_node_size, 16);
    std.mem.writeInt(u16, s.buf.items[def + 0x1a ..][0..2], 7, .little);
    // The last point equals the first, shares x and y with it, or shares z with it.
    _ = try s.qpoly(&.{ .{ 0, 0, 0 }, .{ 10, 0, 0 }, .{ 10, 10, 5 }, .{ 0, 0, 0 } });
    _ = try s.qpoly(&.{ .{ 0, 0, 0 }, .{ 10, 0, 0 }, .{ 10, 10, 5 }, .{ 0, 0, 9 } });
    _ = try s.qpoly(&.{ .{ 0, 0, 7 }, .{ 10, 0, 7 }, .{ 10, 10, 7 }, .{ 0, 10, 7 } });
    try s.end();
    const inst = try s.node(280, 15);
    std.mem.writeInt(u32, s.buf.items[inst + 142 ..][0..4], 7, .little);
    for (testRot(0, 0.5), 0..) |x, i| s.put(inst + 150 + 8 * i, x);
    var tree = try parseTree(a, s.buf.items);
    defer testFreeTree(&tree);
    const addr: u64 = 0x100;
    var tw = TestWalk.init();
    defer tw.deinit();
    try tw.def_offs.put(addr, def);
    var edges = std.ArrayList(Edge).empty;
    defer edges.deinit(a);
    var it = tree.children(tree.by_off.get(def).?);
    while (it.next_()) |ci| try edges.append(a, .{ .owner = addr, .off = tree.off[ci], .td = tree.td[ci], .size = std.mem.readInt(u32, s.buf.items[tree.off[ci]..][0..4], .little) });
    var blocks = [_]BlockDef{.{ .addr = addr }};
    try assignPlanModes(a, &blocks, &tw.def_offs, &tree, s.buf.items, 1, &tw.plan);
    try std.testing.expectEqual(PlanMode.full, blocks[0].plan_mode);
    var ctx = tw.walk(s.buf.items, &tree, edges.items, &blocks);
    ctx.box3 = &blocks[0].box3;
    var out: std.Io.Writer.Allocating = .init(a);
    defer out.deinit();
    try std.testing.expectEqual(@as(usize, 3), try emitDefinition(&out.writer, &ctx, addr, 0, false, false, 0));
    // The first keeps 3 points, a closed 3D polyline (flag 9); the others keep 4, one 3DFACE each.
    const text = out.written();
    try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, text, "\nPOLYLINE\n"));
    try std.testing.expectEqual(@as(usize, 3), std.mem.count(u8, text, "70\n32\n"));
    try std.testing.expect(std.mem.indexOf(u8, text, "AcDb3dPolyline\n66\n1\n10\n0.0\n20\n0.0\n30\n0.0\n70\n9\n") != null);
    try std.testing.expectEqual(@as(usize, 2), std.mem.count(u8, text, "\n3DFACE\n"));
    try std.testing.expect(std.mem.indexOf(u8, text, "13\n0.000000\n23\n0.000000\n33\n9.000000\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, text, "13\n0.000000\n23\n10.000000\n33\n7.000000\n") != null);
}

test "emitFullQPoly: with face, four points are one 3DFACE, edge 4 hidden when open, and three points stay a POLYLINE" {
    const a = std.testing.allocator;
    var s = TestStream{};
    defer s.deinit();
    const def = try s.node(min_node_size, 16);
    // The open polygon of spatial.poly3d.asym: 46 at +141, bit 0 clear.
    const open = try s.qpoly(&.{ .{ 4.5, -3.25, 1.5 }, .{ 36.75, 2, 9.25 }, .{ 29, 24.5, 17 }, .{ -7.25, 15.75, 5.5 } });
    s.buf.items[open + 141] = 46;
    _ = try s.qpoly(&.{ .{ 0, 0, 0 }, .{ 10, 0, 0 }, .{ 10, 10, 5 } });
    _ = try s.qpoly(&.{ .{ 1, 1, 1 }, .{ 2, 1, 1 }, .{ 2, 2, 1 }, .{ 1, 2, 3 } });
    try s.end();
    var tree = try parseTree(a, s.buf.items);
    defer testFreeTree(&tree);
    var tw = TestWalk.init();
    defer tw.deinit();
    var edges = std.ArrayList(Edge).empty;
    defer edges.deinit(a);
    var it = tree.children(tree.by_off.get(def).?);
    while (it.next_()) |ci| try edges.append(a, .{ .owner = 0, .off = tree.off[ci], .td = tree.td[ci], .size = std.mem.readInt(u32, s.buf.items[tree.off[ci]..][0..4], .little) });
    var blocks = [_]BlockDef{.{ .addr = 0x100 }};
    var ctx = tw.walk(s.buf.items, &tree, edges.items, &blocks);
    ctx.box3 = &blocks[0].box3;
    var out: std.Io.Writer.Allocating = .init(a);
    defer out.deinit();
    for (edges.items) |e| if (e.td == 25) try std.testing.expectEqual(@as(usize, 1), try emitFullQPoly(&out.writer, &ctx, e, 0x20, true));
    const text = out.written();
    try std.testing.expectEqual(@as(usize, 2), std.mem.count(u8, text, "\n3DFACE\n"));
    try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, text, "\nPOLYLINE\n"));
    try std.testing.expect(std.mem.indexOf(u8, text, "13\n-7.250000\n23\n15.750000\n33\n5.500000\n70\n8\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, text, "13\n1.000000\n23\n2.000000\n33\n3.000000\n70\n0\n") != null);
    try std.testing.expectEqual([6]f64{ -7.25, -3.25, 0, 36.75, 24.5, 17 }, blocks[0].box3);
}

test "emitFullQPoly: without face, a closed polygon of four points is one 3DFACE, of five points three triangles with inner edges hidden, and an open one a POLYLINE" {
    const a = std.testing.allocator;
    var s = TestStream{};
    defer s.deinit();
    const def = try s.node(min_node_size, 16);
    const open = try s.qpoly(&.{ .{ 4.5, -3.25, 1.5 }, .{ 36.75, 2, 9.25 }, .{ 29, 24.5, 17 }, .{ -7.25, 15.75, 5.5 } });
    s.buf.items[open + 141] = 46;
    _ = try s.qpoly(&.{ .{ 1, 1, 1 }, .{ 2, 1, 1 }, .{ 2, 2, 1 }, .{ 1, 2, 3 } });
    // An image prop's plane: an 800 x 600 rectangle standing on y = 0 with a point at its foot's middle.
    _ = try s.qpoly(&.{ .{ -400, 0, 0 }, .{ 0, 0, 0 }, .{ 400, 0, 0 }, .{ 400, 0, 600 }, .{ -400, 0, 600 } });
    try s.end();
    var tree = try parseTree(a, s.buf.items);
    defer testFreeTree(&tree);
    var tw = TestWalk.init();
    defer tw.deinit();
    var edges = std.ArrayList(Edge).empty;
    defer edges.deinit(a);
    var it = tree.children(tree.by_off.get(def).?);
    while (it.next_()) |ci| try edges.append(a, .{ .owner = 0, .off = tree.off[ci], .td = tree.td[ci], .size = std.mem.readInt(u32, s.buf.items[tree.off[ci]..][0..4], .little) });
    var blocks = [_]BlockDef{.{ .addr = 0x100 }};
    var ctx = tw.walk(s.buf.items, &tree, edges.items, &blocks);
    ctx.box3 = &blocks[0].box3;
    var out: std.Io.Writer.Allocating = .init(a);
    defer out.deinit();
    var written: usize = 0;
    for (edges.items) |e| if (e.td == 25) {
        written += try emitFullQPoly(&out.writer, &ctx, e, 0x20, false);
    };
    try std.testing.expectEqual(@as(usize, 5), written);
    const text = out.written();
    try std.testing.expectEqual(@as(usize, 4), std.mem.count(u8, text, "\n3DFACE\n"));
    try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, text, "\nPOLYLINE\n"));
    try std.testing.expect(std.mem.indexOf(u8, text, "13\n1.000000\n23\n2.000000\n33\n3.000000\n70\n0\n") != null);
    // The pentagon's triangles: (4, 0, 1) hides 1-4, (4, 1, 2) hides 2-4 and 4-1, (2, 3, 4) hides 4-2.
    try std.testing.expectEqual(@as(usize, 2), std.mem.count(u8, text, "\n70\n12\n"));
    try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, text, "\n70\n13\n"));
}

test "blockCsgWire: a CSG tree declined as curved_face or curved_edge writes its cached wireframe" {
    const a = std.testing.allocator;
    const fields = @typeInfo(CsgDecline).@"enum".fields;
    inline for (fields) |f| {
        const why: CsgDecline = @enumFromInt(f.value);
        const curved = csgCurved(why);
        var s = TestStream{};
        defer s.deinit();
        _ = try s.node(min_node_size, 31);
        _ = try s.node(min_node_size, 11);
        const owner = try s.node(300, csg_tree_node);
        _ = try testWireNode(&s.buf, test_wire);
        try s.end();
        try s.end();
        try s.end();
        var tree = try parseTree(a, s.buf.items);
        defer testFreeTree(&tree);
        try std.testing.expect(groupChain(&tree, owner));
        var tw = TestWalk.init();
        defer tw.deinit();
        var blocks = [_]BlockDef{.{ .addr = 0x100 }};
        const ctx = tw.walk(s.buf.items, &tree, &.{}, &blocks);
        var out: std.Io.Writer.Allocating = .init(a);
        defer out.deinit();
        const e = Edge{ .owner = 0, .off = owner, .td = csg_tree_node, .size = 300 };
        const lines: usize = if (curved) test_wire.s13.len + test_wire.s14.len else 0;
        try std.testing.expectEqual(lines, try blockCsgWire(&out.writer, &ctx, e, why, 0));
        try std.testing.expectEqual(lines, std.mem.count(u8, out.written(), "100\nAcDb3dPolyline\n"));
        try std.testing.expectEqual(lines, tw.plan.group_wire_polylines);
        try std.testing.expectEqual(@as(usize, @intFromBool(curved)), tw.plan.group_wires);
        try std.testing.expectEqual(@as(usize, 0), tw.plan.wire_trees);
    }
}

test "emitDefinition: the wire path writes every body's cached polylines in the stored frame, or nothing" {
    const a = std.testing.allocator;
    const tilt = testRot(0, 0.5);
    const bad = TestWire{ .pts = &.{ .{ 0, 0, 0 }, .{ 1, 0, 0 } }, .s13 = &.{.{ 3, 0 }} };
    // An open polyline of 3 points.
    const open3 = TestWire{ .pts = &.{ .{ 0, 0, 0 }, .{ 1, 0, 0 }, .{ 1, 1, 0 } }, .s13 = &.{.{ 3, 0 }} };
    const Case = struct { wires: []const TestWire, m: [9]f64, lines: usize, rings: usize = 0, verts: usize = 0, qpoly: bool = false };
    const cases = [_]Case{
        .{ .wires = &.{test_wire}, .m = tilt, .lines = 3, .rings = 1, .verts = 6 },
        // The qPoly beside the CSG trees is left out.
        .{ .wires = &.{ test_wire, test_wire }, .m = testRot(2, 0.5), .lines = 6, .rings = 2, .verts = 12, .qpoly = true },
        .{ .wires = &.{ test_wire, open3 }, .m = tilt, .lines = 4, .rings = 1, .verts = 9 },
        // One refused body empties the block.
        .{ .wires = &.{ test_wire, bad }, .m = tilt, .lines = 0 },
    };
    for (cases) |c| {
        var s = TestStream{};
        defer s.deinit();
        const d = try testWireDef(&s, c.wires, c.m, c.qpoly);
        var tree = try parseTree(a, s.buf.items);
        defer testFreeTree(&tree);
        const addr: u64 = 0x100;
        var tw = TestWalk.init();
        defer tw.deinit();
        try tw.def_offs.put(addr, d.def);
        var edges = std.ArrayList(Edge).empty;
        defer edges.deinit(a);
        var it = tree.children(tree.by_off.get(d.def).?);
        while (it.next_()) |ci| try edges.append(a, .{ .owner = addr, .off = tree.off[ci], .td = tree.td[ci], .size = std.mem.readInt(u32, s.buf.items[tree.off[ci]..][0..4], .little) });
        var blocks = [_]BlockDef{.{ .addr = addr }};
        try assignPlanModes(a, &blocks, &tw.def_offs, &tree, s.buf.items, 1, &tw.plan);
        try std.testing.expectEqual(if (c.lines == 0) PlanMode.declined else PlanMode.wire, blocks[0].plan_mode);
        const ctx = tw.walk(s.buf.items, &tree, edges.items, &blocks);
        var out: std.Io.Writer.Allocating = .init(a);
        defer out.deinit();
        const n = try emitDefinition(&out.writer, &ctx, addr, 0, false, false, 0);
        const text = out.written();
        try std.testing.expectEqual(c.lines, n);
        try std.testing.expectEqual(c.lines, std.mem.count(u8, text, "100\nAcDb3dPolyline\n"));
        try std.testing.expectEqual(@as(usize, if (c.qpoly) 1 else 0), tw.plan.wire_qpolys);
        if (c.lines == 0) continue;
        // The ring of 3 points closes on its first point and is written as 2 vertices.
        try std.testing.expectEqual(c.rings, std.mem.count(u8, text, "70\n9\n"));
        try std.testing.expectEqual(c.verts, std.mem.count(u8, text, "70\n32\n"));
        // The stored point (10, 20, -5), without the owner's rotation and translation.
        try std.testing.expect(std.mem.indexOf(u8, text, "10\n10.000000\n20\n20.000000\n30\n-5.000000\n70\n32\n") != null);
        try std.testing.expect(std.mem.indexOf(u8, text, "10\n87.000000\n") == null);
        var ins: std.Io.Writer.Allocating = .init(a);
        defer ins.deinit();
        const p = placementOf(s.buf.items, d.inst + 150, d.inst + 222, 1);
        _ = try writeSymbolInsert(&ins.writer, p, &blocks[0], "0", &tw.gen, false, 0, &tw.plan);
        try std.testing.expectApproxEqAbs(c.m[7], try testGroup(ins.written(), "220"), 1e-12);
        try std.testing.expectApproxEqAbs(c.m[8], try testGroup(ins.written(), "230"), 1e-12);
        try std.testing.expectEqual(@as(usize, 1), tw.plan.wire_inserts);
    }
}

test "emitPluginDefinition: measured grey polygon fills precede their outlines at every group depth" {
    const a = std.testing.allocator;
    for ([_]u8{ 5, 21 }) |td| {
        for ([_]usize{ 0, 1, 2 }) |depth| {
            for ([_]u16{ 340, 999 }) |colour| {
                for ([_]bool{ true, false }) |filled| {
                    var s = TestStream{};
                    defer s.deinit();
                    const layer = try s.node(128, 31);
                    const plug = try s.node(min_node_size, parametric_node);
                    for (0..depth) |_| _ = try s.node(min_node_size, 11);
                    const stride: usize = if (td == 5) 16 else 36;
                    const off = try s.node(144 + stride * 4, td);
                    s.buf.items[off + 141] = 1;
                    std.mem.writeInt(u16, s.buf.items[off + 142 ..][0..2], 4, .little);
                    for ([4][2]f64{ .{ 0, 0 }, .{ 450, 0 }, .{ 450, 575 }, .{ 0, 575 } }, 0..) |q, i| {
                        s.put(off + 144 + stride * i, q[1]);
                        s.put(off + 144 + stride * i + 8, q[0]);
                        if (td == 21) s.buf.items[off + 144 + stride * i + 16] = 0x80;
                    }
                    for ([4]f64{ 0, 0, 575, 450 }, 0..) |v, i| s.put(off + 104 + 8 * i, v);
                    std.mem.writeInt(i32, s.buf.items[off + 0x50 ..][0..4], 2, .little);
                    std.mem.writeInt(u16, s.buf.items[off + 0x54 ..][0..2], 7, .little);
                    std.mem.writeInt(u16, s.buf.items[off + 0x58 ..][0..2], colour, .little);
                    std.mem.writeInt(i32, s.buf.items[off + 0x64 ..][0..4], if (filled) 1 else 0, .little);
                    for (0..depth + 1) |_| try s.end();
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
                    const o = out.written();
                    const expected: usize = if (filled and colour == 340) 1 else 0;
                    try std.testing.expectEqual(expected, std.mem.count(u8, o, "\nHATCH\n"));
                    // A td 5 outline is a POLYLINE, a td 21 outline an LWPOLYLINE.
                    const outline = if (td == 5) "\nPOLYLINE\n" else "\nLWPOLYLINE\n";
                    try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, o, outline));
                    try std.testing.expectEqual(@as(usize, 0), std.mem.count(u8, o, "\nWIPEOUT\n"));
                    if (expected == 1) {
                        try std.testing.expect(std.mem.indexOf(u8, o, "\nHATCH\n").? < std.mem.indexOf(u8, o, outline).?);
                        try std.testing.expect(std.mem.indexOf(u8, o, "420\n12303291\n") != null);
                        try std.testing.expectEqual([4]f64{ 0, 0, 450, 575 }, tw.bbox);
                    }
                }
            }
        }
    }
}

test "emitPluginDefinition: in match mode a td21 with the corners of a td5 in the plug-in writes nothing, and the td5 writes its POLYLINE" {
    const a = std.testing.allocator;
    for ([_]bool{ false, true }) |match| {
        for ([_][2]u8{ .{ 21, 5 }, .{ 5, 21 } }) |order| {
            var s = TestStream{};
            defer s.deinit();
            const layer = try s.node(128, 31);
            const plug = try s.node(min_node_size, parametric_node);
            for (order) |td| _ = try testFilledPolygon(&s, td, .{ 0, 0, 450, 575 }, 0, 0, 0);
            _ = try testFilledPolygon(&s, 21, .{ 0, 0, 200, 300 }, 0, 0, 0);
            try s.end();
            var tree = try parseTree(a, s.buf.items);
            defer testFreeTree(&tree);
            var tw = TestWalk.init();
            defer tw.deinit();
            try tw.classes.put(0, layer);
            var blocks = [_]BlockDef{.{ .addr = plug, .container = true, .parametric = true }};
            var ctx = tw.walk(s.buf.items, &tree, &.{}, &blocks);
            ctx.match = match;
            var out: std.Io.Writer.Allocating = .init(a);
            defer out.deinit();
            _ = try emitDefinition(&out.writer, &ctx, plug, 0, true, true, 0);
            const o = out.written();
            // Outside match mode the first of the two nodes with the same corners writes its
            // outline, a td 5 POLYLINE or a td 21 LWPOLYLINE, and the second writes none. The
            // smaller td 21 writes its LWPOLYLINE in both modes.
            const td5_first = order[0] == 5;
            try std.testing.expectEqual(@as(usize, if (match or td5_first) 1 else 0), std.mem.count(u8, o, "\nPOLYLINE\n"));
            try std.testing.expectEqual(@as(usize, if (match or td5_first) 1 else 2), std.mem.count(u8, o, "\nLWPOLYLINE\n"));
        }
    }
}

test "emitPluginDefinition: in match mode a td21 writes its LWPOLYLINE when the td5 with its corners is in a top view group that the walk skips" {
    const a = std.testing.allocator;
    var s = TestStream{};
    defer s.deinit();
    const layer = try s.node(128, 31);
    const plug = try s.node(min_node_size, parametric_node);
    _ = try testFilledPolygon(&s, 21, .{ 0, 0, 450, 575 }, 0, 0, 0);
    const comp = try s.node(min_node_size, 11);
    s.buf.items[comp + 0x2f] = 2;
    const tag = try s.node(156, 76);
    @memcpy(s.buf.items[tag + 80 ..][0..4], "TDMD");
    @memcpy(s.buf.items[tag + 86 ..][0..4], "paws");
    s.put(tag + 136, 1);
    _ = try testFilledPolygon(&s, 5, .{ 0, 0, 450, 575 }, 0, 0, 0);
    try s.end();
    try s.end();
    var tree = try parseTree(a, s.buf.items);
    defer testFreeTree(&tree);
    var tw = TestWalk.init();
    defer tw.deinit();
    try tw.classes.put(0, layer);
    var blocks = [_]BlockDef{.{ .addr = plug, .container = true, .parametric = true }};
    var ctx = tw.walk(s.buf.items, &tree, &.{}, &blocks);
    ctx.match = true;
    var out: std.Io.Writer.Allocating = .init(a);
    defer out.deinit();
    _ = try emitDefinition(&out.writer, &ctx, plug, 0, true, true, 0);
    const o = out.written();
    try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, o, "\nLWPOLYLINE\n"));
}

test "emitPluginDefinition: a hatch sibling with the outline of two solid fills draws its pattern once" {
    // A paving plug-in holds two td 5 of fill 1 and one of fill -908 with one outline. `pluginKey` gives all three the same key.
    var n: usize = 0;
    const o = try testPatternPlugin(&.{ 1, 1, -908 }, &n);
    defer std.testing.allocator.free(o);
    // The plate spans x 0..450. The ref 908 lines lie at x = 85.0011 j, so j 1..5 fall inside.
    try std.testing.expectEqual(@as(usize, 5), n);
    try std.testing.expectEqual(n, std.mem.count(u8, o, "\nLINE\n"));
    // Mutation: a second -908 sibling with the same outline adds no lines.
    var n2: usize = 0;
    const o2 = try testPatternPlugin(&.{ 1, 1, -908, -908 }, &n2);
    defer std.testing.allocator.free(o2);
    try std.testing.expectEqual(n, n2);
    // Mutation: without the hatch sibling, the plug-in draws no pattern.
    var n3: usize = 0;
    const o3 = try testPatternPlugin(&.{ 1, 1 }, &n3);
    defer std.testing.allocator.free(o3);
    try std.testing.expectEqual(@as(usize, 0), n3);
    try std.testing.expectEqual(@as(usize, 0), std.mem.count(u8, o3, "\nLINE\n"));
}

test "emitPluginDefinition: a hatch sibling in another line style than the solid fills still draws its pattern" {
    // The paving plug-in measured: two td 5 of fill 1 and line style 2, then one of fill -908
    // and style 0, with one outline.
    var n: usize = 0;
    const o = try testPatternPluginStyled(&.{ 1, 1, -908 }, &.{ 2, 2, 0 }, &n);
    defer std.testing.allocator.free(o);
    try std.testing.expectEqual(@as(usize, 5), n);
    try std.testing.expectEqual(n, std.mem.count(u8, o, "\nLINE\n"));
}

test "emitPluginDefinition: a repeated td 15 or td 86 with fill -908 draws no pattern" {
    // Read at +104..+200 as a frame, the symbol matrix of the second td 15 would give 5
    // pattern lines.
    for ([_]struct { td: u8, size: u32 }{ .{ .td = 15, .size = 300 }, .{ .td = parametric_node, .size = 340 } }) |c| {
        var dupes: usize = 0;
        try std.testing.expectEqual(@as(usize, 0), try testRepeatedNode(c.td, c.size, &dupes));
        try std.testing.expectEqual(@as(usize, 1), dupes);
    }
}

test "holeContour: a td 21 with nibble 2 at +0x2f and bit 0x01 at +0x1f is a contour" {
    var s = TestStream{};
    defer s.deinit();
    for ([_]struct { td: u8, b2f: u8, b1f: u8, hole: bool }{
        .{ .td = 21, .b2f = 0x12, .b1f = 0x41, .hole = true },
        .{ .td = 21, .b2f = 0x02, .b1f = 0x01, .hole = true },
        .{ .td = 21, .b2f = 0x12, .b1f = 0x40, .hole = false },
        .{ .td = 21, .b2f = 0x11, .b1f = 0x41, .hole = false },
        .{ .td = 5, .b2f = 0x12, .b1f = 0x41, .hole = false },
    }) |c| {
        const off = try testFilledPolygon(&s, c.td, test_slot, 256, c.b2f, c.b1f);
        const e = Edge{ .owner = 0, .off = off, .td = c.td, .size = s.buf.items.len - off };
        try std.testing.expectEqual(c.hole, holeContour(s.buf.items, e));
    }
}

test "holeOutlines: frees each outline when an append fails, skips a contour outside the owner and declines a contour without an outline" {
    var s = TestStream{};
    defer s.deinit();
    const plate = try testFilledPolygon(&s, 21, test_plate, 256, 0x11, 0x40);
    _ = try s.node(min_node_size, 76);
    _ = try testFilledPolygon(&s, 21, test_slot, 256, 0x12, 0x41);
    _ = try testFilledPolygon(&s, 21, .{ 500, 100, 600, 400 }, 256, 0x12, 0x41);
    const open = try testFilledPolygon(&s, 21, .{ 300, 100, 400, 400 }, 256, 0x12, 0x41);
    _ = try testFilledPolygon(&s, 21, test_slot, 256, 0x11, 0x40);
    _ = try testFilledPolygon(&s, 21, test_slot, 256, 0x12, 0x41);
    const buf = s.buf.items;
    const e = Edge{ .owner = 0, .off = plate, .td = 21, .size = 144 + 36 * 4 };
    var q: [5]Pt = undefined;
    const owner = fillOutline(buf, e, 1, &q).?;
    // The contour at x 500..600 lies outside the plate and is skipped.
    var holes = (try holeOutlines(std.testing.allocator, buf, e, 1, owner)).?;
    try std.testing.expectEqual(@as(usize, 2), holes.items.len);
    freeHoles(std.testing.allocator, &holes);
    for (0..3) |fail| {
        var fa = std.testing.FailingAllocator.init(std.testing.allocator, .{ .fail_index = fail });
        try std.testing.expectError(error.OutOfMemory, holeOutlines(fa.allocator(), buf, e, 1, owner));
    }
    // An open contour has no outline, so the owner declines its fill. The scan stops at the
    // td 21 owner after it, so the last contour belongs to that owner.
    buf[open + 144 + 36 * 3 + 16] = 0;
    try std.testing.expectEqual(@as(?std.ArrayList([]Pt), null), try holeOutlines(std.testing.allocator, buf, e, 1, owner));
    var none = (try holeOutlines(std.testing.allocator, buf, .{ .owner = 0, .off = plate, .td = 5, .size = e.size }, 1, owner)).?;
    try std.testing.expectEqual(@as(usize, 0), none.items.len);
    freeHoles(std.testing.allocator, &none);
}

test "emitDefinitionSolid: the plan entities are those of the walk without a 3DSOLID writer" {
    // The drain case of the plan cover test: 1 POLYLINE and 9 LINE. Both extrusions also write
    // one 3DSOLID each, and every other entity keeps its text.
    const a = std.testing.allocator;
    var s = TestStream{};
    defer s.deinit();
    const def = try (TestDrain{}).add(&s);
    try s.end();
    var lines = [1]std.ArrayList([4]f64){.empty};
    defer lines[0].deinit(a);
    var polylines: [1]usize = undefined;
    try testEmitDefs(&s, &.{def}, 1, &lines, &polylines);
    try std.testing.expectEqual(@as(usize, 1), polylines[0]);
    try std.testing.expectEqual(@as(usize, 9), lines[0].items.len);
    var tw = TestWalk.init();
    defer tw.deinit();
    var tree = try parseTree(a, s.buf.items);
    defer testFreeTree(&tree);
    var blocks = [1]BlockDef{.{ .addr = 0x100 }};
    try tw.def_offs.put(0x100, def);
    var edges = std.ArrayList(Edge).empty;
    defer edges.deinit(a);
    var it = tree.children(tree.by_off.get(def).?);
    while (it.next_()) |ci| try edges.append(a, treeEdge(&tree, s.buf.items, ci));
    for (edges.items) |*e| e.owner = 0x100;
    try assignPlanModes(a, &blocks, &tw.def_offs, &tree, s.buf.items, 1, &tw.plan);
    var ctx = tw.walk(s.buf.items, &tree, edges.items, &blocks);
    var out: std.Io.Writer.Allocating = .init(a);
    defer out.deinit();
    _ = try emitDefinition(&out.writer, &ctx, 0x100, 0, false, false, 0);
    const text = out.written();
    try std.testing.expectEqual(@as(usize, 2), std.mem.count(u8, text, "0\n3DSOLID\n"));
    try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, text, "0\nPOLYLINE\n"));
    try std.testing.expectEqual(@as(usize, 9), std.mem.count(u8, text, "0\nLINE\n"));
    try std.testing.expectEqual(@as(usize, 2), blocks[0].m3d.components);
    try std.testing.expectEqual(@as(usize, 2), tw.plan.extrusions);
}

test "emitDefinitionSolid: the shell lies in the definition frame, and a declined body is counted by cause" {
    const a = std.testing.allocator;
    var t = TestM3d{ .tw = TestWalk.init() };
    defer t.deinit();
    try t.run(&.{&.{.{ .box = .{ 100, 200, 5 } }}}, &.{1});
    // The block holds the box at its own translation. The INSERT carries the instance placement.
    const def = t.tree.by_off.get(t.offs[0]).?;
    var it = t.tree.children(def);
    const ex = it.next_().?;
    try std.testing.expectEqual(extrude_node, t.tree.td[ex]);
    var ctx = t.tw.walk(t.s.buf.items, &t.tree, &.{}, t.blocks[0..1]);
    var bbox = [4]f64{ std.math.inf(f64), std.math.inf(f64), -std.math.inf(f64), -std.math.inf(f64) };
    ctx.bbox = &bbox;
    var out: std.Io.Writer.Allocating = .init(a);
    defer out.deinit();
    try std.testing.expectEqual(@as(usize, 1), try emitDefinitionSolid(&out.writer, &ctx, treeEdge(&t.tree, t.s.buf.items, ex), 0));
    try std.testing.expectEqualSlices(f64, &.{ 100, 200, 140, 230 }, &bbox);
    // A lattice with one row is declined as `not_two_rows`, and nothing is written.
    std.mem.writeInt(u16, t.s.buf.items[t.tree.off[ex] + 300 + 110 ..][0..2], 1, .little);
    out.clearRetainingCapacity();
    try std.testing.expectEqual(@as(usize, 0), try emitDefinitionSolid(&out.writer, &ctx, treeEdge(&t.tree, t.s.buf.items, ex), 0));
    try std.testing.expectEqual(@as(usize, 0), out.written().len);
    try std.testing.expectEqual(@as(usize, 1), t.blocks[0].m3d.declined);
    try std.testing.expect(t.blocks[0].m3d.prism[@intFromEnum(PrismDecline.not_two_rows)] + t.blocks[0].m3d.prism[@intFromEnum(PrismDecline.bad_size)] == 1);
    // A CSG tree with no result is declined as a CSG cause.
    var s2 = TestStream{};
    defer s2.deinit();
    const csg = try s2.node(min_node_size, csg_tree_node);
    try s2.end();
    var tree2 = try parseTree(a, s2.buf.items);
    defer testFreeTree(&tree2);
    var ctx2 = t.tw.walk(s2.buf.items, &tree2, &.{}, t.blocks[0..1]);
    try std.testing.expectEqual(@as(usize, 0), try emitDefinitionSolid(&out.writer, &ctx2, treeEdge(&tree2, s2.buf.items, tree2.by_off.get(csg).?), 0));
    try std.testing.expectEqual(@as(usize, 2), t.blocks[0].m3d.declined);
    try std.testing.expectEqual(@as(usize, 1), t.blocks[0].m3d.csg[@intFromEnum(CsgDecline.no_result)]);
}

test "emitDefinitionSolid: a nested 3D-only definition writes its shell once, and each placement draws it" {
    // Definition 1 holds a box and two instances of definition 2, one mirrored in x with
    // scale 2, one turned a quarter and mirrored in z. Definition 2 holds a box.
    const mirror_x = [9]f64{ -2, 0, 0, 0, 1, 0, 0, 0, 1 };
    const turn_flip_z = [9]f64{ 0, 1, 0, -1, 0, 0, 0, 0, -1 };
    var t = TestM3d{ .tw = TestWalk.init() };
    defer t.deinit();
    try t.run(&.{
        &.{ .{ .box = .{ 0, 0, 0 } }, .{ .inst = .{ .ref = 2, .m = mirror_x, .t = .{ 100, 0, 0 } } }, .{ .inst = .{ .ref = 2, .m = turn_flip_z, .t = .{ 0, 100, 0 } } } },
        &.{.{ .box = .{ 0, 0, 0 } }},
    }, &.{ 3, 0 });
    try std.testing.expectEqual(PlanMode.plan, t.blocks[0].plan_mode);
    try std.testing.expectEqual(PlanMode.plan, t.blocks[1].plan_mode);
    try std.testing.expectEqual(@as(usize, 1), t.solids(0));
    try std.testing.expectEqual(@as(usize, 1), t.solids(1));
    try std.testing.expectEqual(@as(usize, 2), std.mem.count(u8, t.texts[0].items, "0\nINSERT\n"));
    try std.testing.expectEqual(@as(usize, 2), t.blocks[1].placed);
    try std.testing.expectEqual(@as(u64, 3), t.world[0]);
    try std.testing.expectEqual(@as(u64, 6), t.world[1]);
    // The x mirror is carried by a negative x scale. The z mirror has no INSERT group on the
    // `writeInsertPlaced` path and is counted.
    try std.testing.expect(std.mem.indexOf(u8, t.texts[0].items, "\n41\n-2.000000\n") != null or
        std.mem.indexOf(u8, t.texts[0].items, "\n42\n-1.000000\n") != null);
    try std.testing.expectEqual(@as(usize, 1), t.blocks[1].m3d.z_mirrored);
    for (t.tw.placements.items[0..2], [2][9]f64{ mirror_x, turn_flip_z }) |p, m| {
        try std.testing.expectEqual(@as(?usize, 0), p.parent);
        try std.testing.expectEqualSlices(f64, &m, &p.m);
    }
}

test "emitBlockSolid: a curved CSG tree in a group block keeps its 3DSOLID and writes its native-matched cached wireframe outline" {
    const a = std.testing.allocator;
    var tc = try testCylinder(testRot(2, 0), .{ 0, 0, 0 }, .{ 0, 0, 0 }, 10, 20, 16);
    defer tc.deinit();
    var s = TestStream{};
    defer s.deinit();
    _ = try s.node(min_node_size, 31);
    _ = try s.node(min_node_size, 11);
    const owner = try testCurvedStream(&s, tc.body, &.{ 0, 1 }, &.{ false, false }, &.{});
    try s.end();
    try s.end();
    var tree = try parseTree(a, s.buf.items);
    defer testFreeTree(&tree);
    try std.testing.expect(groupChain(&tree, owner));
    var why: CsgDecline = .no_result;
    const shells = (try readCsg(a, s.buf.items, &tree, owner, 1, &why)).?;
    defer freeCsg(a, shells);
    try std.testing.expect(shells[0].curved);

    var tw = TestWalk.init();
    defer tw.deinit();
    var blocks = [_]BlockDef{.{ .addr = 0x100 }};
    const ctx = tw.walk(s.buf.items, &tree, &.{}, &blocks);
    var out: std.Io.Writer.Allocating = .init(a);
    defer out.deinit();
    const e = Edge{ .owner = 0, .off = owner, .td = csg_tree_node, .size = 300 };
    // One 3DSOLID and one POLYLINE per ring record of section 13.
    try std.testing.expectEqual(@as(usize, 1 + 2), try emitBlockSolid(&out.writer, &ctx, e, 0x100));
    // The retained solid.
    try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, out.written(), "0\n3DSOLID\n"));
    try std.testing.expectEqual(@as(usize, 1), tw.solids.items.len);
    // `writeCsgWire` counts the tree a second time. The 3DSOLID count is `written[84]` less
    // `group_wires`.
    try std.testing.expectEqual(@as(usize, 2), tw.written[84]);
    // The native-matched outline: the cached section 13 polylines with every cached point.
    try std.testing.expectEqual(@as(usize, 2), std.mem.count(u8, out.written(), "100\nAcDb3dPolyline\n"));
    try std.testing.expectEqual(@as(usize, 2), tw.plan.group_wire_polylines);
    try std.testing.expectEqual(@as(usize, 1), tw.plan.group_wires);
    try std.testing.expectEqual(@as(usize, 2 * 16), tw.plan.group_wire_points);
    try std.testing.expectEqual(@as(usize, 0), tw.csg[@intFromEnum(CsgDecline.curved_face)]);
}

test "emitBlockSolid: a planar CSG tree in a group block writes one 3DSOLID and no cached wireframe" {
    const a = std.testing.allocator;
    var s = TestStream{};
    defer s.deinit();
    const owner = try testPlanarGroupStream(&s);
    var tree = try parseTree(a, s.buf.items);
    defer testFreeTree(&tree);
    try std.testing.expect(groupChain(&tree, owner));
    // The fixture decodes to one closed planar shell of the box's volume.
    var why: CsgDecline = .no_result;
    const shells = (try readCsg(a, s.buf.items, &tree, owner, 1, &why)) orelse {
        std.debug.print("declined {s}\n", .{@tagName(why)});
        return error.TestUnexpectedResult;
    };
    defer freeCsg(a, shells);
    try std.testing.expectEqual(@as(usize, 1), shells.len);
    try std.testing.expect(!shells[0].curved);
    try std.testing.expectEqual(@as(usize, 8), shells[0].v.len);
    try std.testing.expectEqual(@as(usize, 6), shells[0].fs.count());
    try std.testing.expectApproxEqRel(@as(f64, 40 * 30 * 10), shells[0].fs.volume, 1e-12);
    try std.testing.expect(try cc.closedShell(a, shells[0].fs.idx, shells[0].fs.start));

    var tw = TestWalk.init();
    defer tw.deinit();
    var blocks = [_]BlockDef{.{ .addr = 0x100 }};
    const ctx = tw.walk(s.buf.items, &tree, &.{}, &blocks);
    var out: std.Io.Writer.Allocating = .init(a);
    defer out.deinit();
    const e = Edge{ .owner = 0, .off = owner, .td = csg_tree_node, .size = 300 };
    const n = try emitBlockSolid(&out.writer, &ctx, e, 0x100);
    // The wireframe checks come first, so a wireframe written for a planar result fails on
    // them.
    const r = try TestRecords.of(out.written());
    try std.testing.expectEqual(@as(usize, 0), r.polylines);
    try std.testing.expectEqual(@as(usize, 0), tw.plan.group_wires);
    try std.testing.expectEqual(@as(usize, 0), tw.plan.group_wire_polylines);
    try std.testing.expectEqual(@as(usize, 0), tw.plan.group_wire_points);
    // Every record written is the one 3DSOLID.
    try std.testing.expectEqual(@as(usize, 1), r.total);
    try std.testing.expectEqual(@as(usize, 1), r.solids);
    try std.testing.expectEqual(@as(usize, 1), n);
    try std.testing.expectEqual(@as(usize, 1), tw.solids.items.len);
    try std.testing.expectEqual(@as(usize, 1), tw.written[84]);
}

test "writeBlockCsgWire: the planar group-block CSG fixture holds a cached wireframe of 12 polylines" {
    const a = std.testing.allocator;
    var s = TestStream{};
    defer s.deinit();
    const owner = try testPlanarGroupStream(&s);
    var tree = try parseTree(a, s.buf.items);
    defer testFreeTree(&tree);
    var tw = TestWalk.init();
    defer tw.deinit();
    var blocks = [_]BlockDef{.{ .addr = 0x100 }};
    const ctx = tw.walk(s.buf.items, &tree, &.{}, &blocks);
    var out: std.Io.Writer.Allocating = .init(a);
    defer out.deinit();
    const e = Edge{ .owner = 0, .off = owner, .td = csg_tree_node, .size = 300 };
    try std.testing.expectEqual(@as(usize, 12), try writeBlockCsgWire(&out.writer, &ctx, e, 0x100));
    // One POLYLINE, 2 VERTEX and one SEQEND per box edge, and no 3DSOLID.
    const r = try TestRecords.of(out.written());
    try std.testing.expectEqual(@as(usize, 0), r.solids);
    try std.testing.expectEqual(@as(usize, 12), r.polylines);
    try std.testing.expectEqual(@as(usize, 24), r.vertices);
    try std.testing.expectEqual(@as(usize, 12), r.seqends);
    try std.testing.expectEqual(@as(usize, 48), r.total);
    try std.testing.expectEqual(@as(usize, 1), tw.plan.group_wires);
    try std.testing.expectEqual(@as(usize, 12), tw.plan.group_wire_polylines);
    try std.testing.expectEqual(@as(usize, 24), tw.plan.group_wire_points);
    try std.testing.expectEqual(@as(usize, 1), tw.written[84]);
}

test "writeTagged: xdata ends each entity, a polyface and an INSERT keep their VERTEX, ATTRIB and SEQEND records" {
    const a = std.testing.allocator;
    const src = "0\nPOLYLINE\n5\n10\n100\nAcDbEntity\n8\nL\n70\n64\n0\nVERTEX\n5\n11\n100\nAcDbEntity\n8\nL\n0\nSEQEND\n5\n12\n100\nAcDbEntity\n8\nL\n" ++
        "0\nINSERT\n5\n13\n100\nAcDbEntity\n8\nL\n66\n1\n0\nATTRIB\n5\n14\n100\nAcDbEntity\n8\nL\n0\nSEQEND\n5\n15\n100\nAcDbEntity\n8\nL\n";
    const x0 = "1001\nVWX_SOURCE\n1071\n700\n1070\n84\n1071\n9\n1071\n0\n1071\n300\n";
    const x1 = "1001\nVWX_SOURCE\n1071\n700\n1070\n84\n1071\n9\n1071\n1\n1071\n300\n";
    const tag = SourceTag{ .off = 700, .td = 84, .index = 9, .scope = 300 };
    var out: std.Io.Writer.Allocating = .init(a);
    defer out.deinit();
    try std.testing.expectEqual(@as(usize, 2), try writeTagged(&out.writer, src, null, tag));
    try std.testing.expectEqualStrings("0\nPOLYLINE\n5\n10\n100\nAcDbEntity\n8\nL\n70\n64\n" ++ x0 ++
        "0\nVERTEX\n5\n11\n100\nAcDbEntity\n8\nL\n0\nSEQEND\n5\n12\n100\nAcDbEntity\n8\nL\n" ++
        "0\nINSERT\n5\n13\n100\nAcDbEntity\n8\nL\n66\n1\n" ++ x1 ++
        "0\nATTRIB\n5\n14\n100\nAcDbEntity\n8\nL\n0\nSEQEND\n5\n15\n100\nAcDbEntity\n8\nL\n", out.written());
    var none: std.Io.Writer.Allocating = .init(a);
    defer none.deinit();
    try std.testing.expectEqual(@as(usize, 0), try writeTagged(&none.writer, "", null, tag));
    try std.testing.expectEqualStrings("", none.written());
}

test "writeTagged: layer0 renames each group 8 of layer 0, and hasLayer0 finds one on a pair boundary only" {
    const a = std.testing.allocator;
    const src = "0\nINSERT\n5\n13\n100\nAcDbEntity\n8\nL (hidden)\n66\n1\n0\nATTRIB\n5\n14\n100\nAcDbEntity\n8\n0\n70\n8\n0\nSEQEND\n5\n15\n100\nAcDbEntity\n8\nL (hidden)\n";
    try std.testing.expect(hasLayer0(src));
    // Group 70 holds 8 and the next code is 0. That is no group 8.
    try std.testing.expect(!hasLayer0("0\nATTRIB\n8\nL\n70\n8\n0\nSEQEND\n8\nL\n"));
    try std.testing.expect(!hasLayer0(""));
    var out: std.Io.Writer.Allocating = .init(a);
    defer out.deinit();
    _ = try writeTagged(&out.writer, src, "0 (hidden)", .{ .off = 700, .td = 15, .index = 9, .scope = 300 });
    try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, out.written(), "\n8\n0 (hidden)\n70\n8\n"));
    try std.testing.expectEqual(@as(usize, 0), std.mem.count(u8, out.written(), "\nAcDbEntity\n8\n0\n"));
    try std.testing.expectEqual(@as(usize, 2), std.mem.count(u8, out.written(), "\n8\nL (hidden)\n"));
}

test "underGroupsOnly: plug-in text under a gorp group or a component group is left out" {
    var s = TestStream{};
    defer s.deinit();
    _ = try s.node(128, 31);
    const plug = try s.node(min_node_size, parametric_node);
    const direct = try s.node(min_node_size, text_node);
    _ = try s.node(min_node_size, 11);
    const tag = try s.node(84, 76);
    @memcpy(s.buf.items[tag + 80 ..][0..4], "gorp");
    const tagged = try s.node(min_node_size, text_node);
    try s.end();
    _ = try s.node(min_node_size, 11);
    const plain = try s.node(min_node_size, text_node);
    try s.end();
    const comp = try s.node(min_node_size, 11);
    s.buf.items[comp + 0x2f] = 0x12;
    _ = try s.node(min_node_size, 11);
    const in_comp = try s.node(min_node_size, text_node);
    try s.end();
    try s.end();
    try s.end();
    var tree = try parseTree(std.testing.allocator, s.buf.items);
    defer testFreeTree(&tree);
    const root = tree.by_off.get(plug).?;
    try std.testing.expect(underGroupsOnly(&tree, s.buf.items, tree.by_off.get(direct).?, root));
    try std.testing.expect(!underGroupsOnly(&tree, s.buf.items, tree.by_off.get(tagged).?, root));
    try std.testing.expect(underGroupsOnly(&tree, s.buf.items, tree.by_off.get(plain).?, root));
    try std.testing.expect(!underGroupsOnly(&tree, s.buf.items, tree.by_off.get(in_comp).?, root));
}

test "PlanWriter.tagBody: plug-in text of a hidden class goes on 0 (hidden), match mode leaves it out, and freeze_hidden puts it on its frozen class layer" {
    const gpa = std.testing.allocator;
    const Case = struct { omit: bool, freeze: bool, want: ?[]const u8 };
    for ([_]Case{
        .{ .omit = false, .freeze = false, .want = "MTEXT\n8\n0 (hidden)\n" },
        .{ .omit = true, .freeze = false, .want = null },
        .{ .omit = false, .freeze = true, .want = "MTEXT\n8\nRosetta-Hidden\n" },
    }) |cs| {
        var s = TestStream{};
        defer s.deinit();
        const co = try s.node(class_visibility.record_size, class_visibility.node_type);
        std.mem.writeInt(i16, s.buf.items[co + class_visibility.visibility_at ..][0..2], -1, .little);
        _ = try s.node(min_node_size, parametric_node);
        _ = try s.node(min_node_size, 11);
        const txt = try s.node(min_node_size, text_node);
        std.mem.writeInt(u16, s.buf.items[txt + 0x20 ..][0..2], 50, .little);
        const box = try s.node(min_node_size, 5);
        try s.end();
        try s.end();
        var tree = try parseTree(gpa, s.buf.items);
        defer testFreeTree(&tree);
        var tw = TestWalk.init();
        defer tw.deinit();
        try tw.classes.put(50, co);
        var dctx = tw.walk(s.buf.items, &tree, &.{}, &.{});
        var names = std.AutoHashMap(u16, []const u8).init(gpa);
        defer names.deinit();
        try names.put(50, "Rosetta-Hidden");
        var design = [_]DxfLayer{};
        var lr = LayerRule{ .classes = &names, .design = &design, .by_class = cs.freeze };
        defer lr.derived.deinit(gpa);
        var cx = Complete{ .gpa = gpa, .stream = s.buf.items, .tree = &tree, .k = 1, .ref_off = 0, .ref_entries = 0, .def_offs = undefined, .classes = &names, .lr = &lr, .dctx = &dctx, .arena = .init(gpa), .omit_hidden = cs.omit, .freeze_hidden = cs.freeze };
        defer cx.deinit();
        var body: std.Io.Writer.Allocating = .init(gpa);
        defer body.deinit();
        try body.writer.print(child_mark ++ "{d}\n0\nMTEXT\n8\n0\n" ++ child_mark ++ "{d}\n0\nLWPOLYLINE\n8\n0\n", .{ txt, box });
        var out: std.Io.Writer.Allocating = .init(gpa);
        defer out.deinit();
        try PlanWriter.tagBody(&tree, &cx, &out.writer, body.written(), null);
        const o = out.written();
        if (cs.want) |w| {
            try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, o, w));
        } else {
            try std.testing.expectEqual(@as(usize, 0), std.mem.count(u8, o, "MTEXT\n"));
        }
        if (cs.freeze) try std.testing.expect(lr.derived.items[0].frozen);
        try std.testing.expectEqual(@as(usize, 0), std.mem.count(u8, o, "MTEXT\n8\n0\n"));
        try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, o, "LWPOLYLINE\n8\n0\n"));
    }
}

test "PlanWriter.tagBody: the default puts the block entities of a group on a hidden design layer on 0 (hidden), and keeps them on 0 on a visible layer and with match" {
    const gpa = std.testing.allocator;
    for ([_]bool{ false, true }) |match| {
        var s = TestStream{};
        defer s.deinit();
        var boxes: [2]usize = undefined;
        for ([_]i16{ -1, 0 }, 0..) |hidden, i| {
            const lay = try s.node(layer_hidden_at + 2, 31);
            std.mem.writeInt(i16, s.buf.items[lay + layer_hidden_at ..][0..2], hidden, .little);
            _ = try s.node(min_node_size, 11);
            boxes[i] = try s.node(min_node_size, 5);
            try s.end();
            try s.end();
        }
        var tree = try parseTree(gpa, s.buf.items);
        defer testFreeTree(&tree);
        var tw = TestWalk.init();
        defer tw.deinit();
        var dctx = tw.walk(s.buf.items, &tree, &.{}, &.{});
        var names = std.AutoHashMap(u16, []const u8).init(gpa);
        defer names.deinit();
        var design = [_]DxfLayer{};
        var lr = LayerRule{ .classes = &names, .design = &design };
        defer lr.derived.deinit(gpa);
        var cx = Complete{ .gpa = gpa, .stream = s.buf.items, .tree = &tree, .k = 1, .ref_off = 0, .ref_entries = 0, .def_offs = undefined, .classes = &names, .lr = &lr, .dctx = &dctx, .arena = .init(gpa), .omit_hidden_layers = match };
        defer cx.deinit();
        var out: std.Io.Writer.Allocating = .init(gpa);
        defer out.deinit();
        for (boxes) |box| {
            var body: std.Io.Writer.Allocating = .init(gpa);
            defer body.deinit();
            try body.writer.print(child_mark ++ "{d}\n0\nLWPOLYLINE\n8\n0\n", .{box});
            try PlanWriter.tagBody(&tree, &cx, &out.writer, body.written(), null);
        }
        const o = out.written();
        try std.testing.expectEqual(@as(usize, @intFromBool(!match)), std.mem.count(u8, o, "LWPOLYLINE\n8\n0 (hidden)\n"));
        try std.testing.expectEqual(@as(usize, 1 + @as(usize, @intFromBool(match))), std.mem.count(u8, o, "LWPOLYLINE\n8\n0\n"));
    }
}

test "PlanWriter.tagBody: a child with no td31, td16 or td86 ancestor stays untagged, and a child in a definition is tagged" {
    const gpa = std.testing.allocator;
    // Node 0 is a td16 definition at 0x100. Node 1 at 0x200 is its child. Node 2 at 0x300 has no
    // parent, as when its owner field names a definition outside the list nesting.
    var off = [_]usize{ 0x100, 0x200, 0x300 };
    var td = [_]u8{ 16, 5, 5 };
    var parent = [_]u32{ Tree.no_node, 0, Tree.no_node };
    var links = [_]u32{Tree.no_node} ** 3;
    var tree = Tree{ .off = &off, .td = &td, .parent = &parent, .first_child = &links, .next_sibling = &links };
    defer tree.by_off.deinit(gpa);
    for (off, 0..) |o, i| try tree.by_off.put(gpa, o, @intCast(i));
    var lr = LayerRule{ .classes = undefined, .design = &.{} };
    var cx = Complete{ .gpa = gpa, .stream = &.{}, .tree = &tree, .k = 1, .ref_off = 0, .ref_entries = 0, .def_offs = undefined, .classes = undefined, .lr = &lr, .dctx = undefined, .arena = .init(gpa) };
    defer cx.deinit();
    const body = child_mark ++ "768\n0\nLINE\n8\n0\n" ++ child_mark ++ "512\n0\nLINE\n8\n0\n";
    var out: std.Io.Writer.Allocating = .init(gpa);
    defer out.deinit();
    try PlanWriter.tagBody(&tree, &cx, &out.writer, body, null);
    try std.testing.expectEqualStrings("0\nLINE\n8\n0\n0\nLINE\n8\n0\n1001\nVWX_SOURCE\n1071\n512\n1070\n5\n1071\n1\n1071\n0\n1071\n256\n", out.written());
    try std.testing.expectEqual(@as(usize, 1), cx.parts.items.len);
    try std.testing.expectEqual(export_report.ScopeKind.definition, cx.parts.items[0].scope_kind);
}

test "PlanWriter.tagBody: a group block body takes its td11 as scope, and in match mode the INSERT of an inner group stays untagged" {
    const gpa = std.testing.allocator;
    // Node 0 is a td86 plug-in at 0x100. Group 1 at 0x200 holds group 2 at 0x300 and line 3 at 0x400.
    var off = [_]usize{ 0x100, 0x200, 0x300, 0x400 };
    var td = [_]u8{ parametric_node, 11, 11, 5 };
    var parent = [_]u32{ Tree.no_node, 0, 1, 1 };
    var links = [_]u32{Tree.no_node} ** 4;
    var tree = Tree{ .off = &off, .td = &td, .parent = &parent, .first_child = &links, .next_sibling = &links };
    defer tree.by_off.deinit(gpa);
    for (off, 0..) |o, i| try tree.by_off.put(gpa, o, @intCast(i));
    var lr = LayerRule{ .classes = undefined, .design = &.{} };
    var cx = Complete{ .gpa = gpa, .stream = &.{}, .tree = &tree, .k = 1, .ref_off = 0, .ref_entries = 0, .def_offs = undefined, .classes = undefined, .lr = &lr, .dctx = undefined, .arena = .init(gpa), .omit_hidden_layers = true };
    defer cx.deinit();
    const body = child_mark ++ "768\n0\nINSERT\n8\n0\n" ++ child_mark ++ "1024\n0\nLINE\n8\n0\n";
    var out: std.Io.Writer.Allocating = .init(gpa);
    defer out.deinit();
    try PlanWriter.tagBody(&tree, &cx, &out.writer, body, 1);
    try std.testing.expectEqualStrings("0\nINSERT\n8\n0\n0\nLINE\n8\n0\n1001\nVWX_SOURCE\n1071\n1024\n1070\n5\n1071\n3\n1071\n0\n1071\n512\n", out.written());
    try std.testing.expectEqual(@as(usize, 1), cx.parts.items.len);
    try std.testing.expectEqual(export_report.ScopeKind.group, cx.parts.items[0].scope_kind);
}

test "PlanWriter.tagBody: in match mode with --classes-as-layers, the untagged INSERT of an inner group takes the group's class layer, and a td14 image of class None keeps None" {
    const gpa = std.testing.allocator;
    // Plug-in 0 at 0x100 of class 8 ("Rosetta-Plugin"), group 1 at 0x200 holding group 2 at 0x300
    // of class 7 ("Rosetta-Group"), line 3 at 0x400 of class 2 ("None") and td14 image 4 at 0x500
    // of class 2 ("None").
    var off = [_]usize{ 0x100, 0x200, 0x300, 0x400, 0x500 };
    var td = [_]u8{ parametric_node, 11, 11, 5, unsup_nodes.paint_type };
    var parent = [_]u32{ Tree.no_node, 0, 1, 1, 1 };
    var links = [_]u32{Tree.no_node} ** 5;
    var tree = Tree{ .off = &off, .td = &td, .parent = &parent, .first_child = &links, .next_sibling = &links };
    defer tree.by_off.deinit(gpa);
    for (off, 0..) |o, i| try tree.by_off.put(gpa, o, @intCast(i));
    var stream = [_]u8{0} ** 0x600;
    for (off, [_]u16{ 8, 0, 7, 2, 2 }) |o, c| {
        std.mem.writeInt(u32, stream[o..][0..4], 0x40, .little);
        std.mem.writeInt(u16, stream[o + 0x20 ..][0..2], c, .little);
    }
    var names = std.AutoHashMap(u16, []const u8).init(gpa);
    defer names.deinit();
    try names.put(2, "None");
    try names.put(7, "Rosetta-Group");
    try names.put(8, "Rosetta-Plugin");
    var lr = LayerRule{ .classes = &names, .design = &.{}, .by_class = true };
    defer lr.derived.deinit(gpa);
    var tw = TestWalk.init();
    defer tw.deinit();
    var dctx = tw.walk(&stream, &tree, &.{}, &.{});
    var cx = Complete{ .gpa = gpa, .stream = &stream, .tree = &tree, .k = 1, .ref_off = 0, .ref_entries = 0, .def_offs = undefined, .classes = &names, .lr = &lr, .dctx = &dctx, .arena = .init(gpa), .omit_hidden_layers = true };
    defer cx.deinit();
    const body = child_mark ++ "768\n0\nINSERT\n8\n0\n" ++ child_mark ++ "1024\n0\nLINE\n8\n0\n" ++ child_mark ++ "1280\n0\nIMAGE\n8\n0\n";
    var out: std.Io.Writer.Allocating = .init(gpa);
    defer out.deinit();
    try PlanWriter.tagBody(&tree, &cx, &out.writer, body, 1);
    try std.testing.expectEqualStrings("0\nINSERT\n8\nRosetta-Group\n0\nLINE\n8\nRosetta-Plugin\n1001\nVWX_SOURCE\n1071\n1024\n1070\n5\n1071\n3\n1071\n0\n1071\n512\n0\nIMAGE\n8\nNone\n1001\nVWX_SOURCE\n1071\n1280\n1070\n14\n1071\n4\n1071\n0\n1071\n512\n", out.written());
}

test "Complete.insert: in a block, a group's INSERT takes the group's class layer in match mode with --classes-as-layers, and the default keeps 0" {
    const gpa = std.testing.allocator;
    // Plug-in 0 at 0x100 holds group 1 at 0x200 of class 7, "Rosetta-Group".
    var off = [_]usize{ 0x100, 0x200 };
    var td = [_]u8{ parametric_node, 11 };
    var parent = [_]u32{ Tree.no_node, 0 };
    var links = [_]u32{Tree.no_node} ** 2;
    var tree = Tree{ .off = &off, .td = &td, .parent = &parent, .first_child = &links, .next_sibling = &links };
    defer tree.by_off.deinit(gpa);
    for (off, 0..) |o, i| try tree.by_off.put(gpa, o, @intCast(i));
    var stream = [_]u8{0} ** 0x300;
    for (off, [_]u16{ 0, 7 }) |o, c| {
        std.mem.writeInt(u32, stream[o..][0..4], 0x40, .little);
        std.mem.writeInt(u16, stream[o + 0x20 ..][0..2], c, .little);
    }
    var names = std.AutoHashMap(u16, []const u8).init(gpa);
    defer names.deinit();
    try names.put(7, "Rosetta-Group");
    var lr = LayerRule{ .classes = &names, .design = &.{}, .by_class = true };
    defer lr.derived.deinit(gpa);
    var tw = TestWalk.init();
    defer tw.deinit();
    var dctx = tw.walk(&stream, &tree, &.{}, &.{});
    const e = Edge{ .owner = 0, .off = 0x200, .td = 11, .size = 0x40 };
    const f = FullPlacement{ .n = .{ 0, 0, 1 }, .ax = .{ 1, 0, 0 }, .ay = .{ 0, 1, 0 }, .rot_deg = 0, .s = .{ 1, 1, 1 }, .ins = .{ 0, 0, 0 } };
    const pl = Placement{ .parent = null, .child = 0, .m = .{ 1, 0, 0, 0, 1, 0, 0, 0, 1 }, .t = .{ 0, 0, 0 }, .k = 1 };
    for ([_]struct { bool, []const u8 }{ .{ true, "\n8\nRosetta-Group\n" }, .{ false, "\n8\n0\n" } }) |c| {
        var cx = Complete{ .gpa = gpa, .stream = &stream, .tree = &tree, .k = 1, .ref_off = 0, .ref_entries = 0, .def_offs = undefined, .classes = &names, .lr = &lr, .dctx = &dctx, .arena = .init(gpa), .omit_hidden_layers = c[0] };
        defer cx.deinit();
        var b = BlockDef{ .addr = 0x200, .container = true };
        groupPlaceholder(&b, 1);
        try cx.blocks.append(gpa, b);
        const sc = CompleteScope{ .root = 0, .owner = 0x1f, .block = 0 };
        var out: std.Io.Writer.Allocating = .init(gpa);
        defer out.deinit();
        try cx.insert(&out.writer, &sc, 1, e, f, pl, 0, null);
        try std.testing.expect(std.mem.indexOf(u8, out.written(), c[1]) != null);
    }
}

test "writeLayer0As: every group 8 of layer 0 names the new layer, and nothing else changes" {
    var out: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer out.deinit();
    try writeLayer0As(&out.writer, "0\nINSERT\n8\n0\n2\n0\n0\nATTRIB\n8\n0\n0\nSEQEND\n8\nL\n", "C");
    try std.testing.expectEqualStrings("0\nINSERT\n8\nC\n2\n0\n0\nATTRIB\n8\nC\n0\nSEQEND\n8\nL\n", out.written());
}

test "PlanWriter.emitChild: a td14 on a sheet layer is one IMAGE and its raster, and the model extents stay as they were" {
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    _ = try c.box();
    try c.s.end();
    _ = try c.layer(2, 2);
    const img = try c.s.node(unsup_nodes.paint_test_size, unsup_nodes.paint_type);
    unsup_nodes.paintTestNode(c.s.buf.items[img..][0..unsup_nodes.paint_test_size], 23, 17);
    try c.s.end();
    try c.finish(16, &.{});
    const t = try main.TestComplete.run(&c);
    defer t.deinit();
    const a = std.testing.allocator;
    var written: [128]usize = @splat(0);
    var pw: PlanWriter = undefined;
    pw.gpa = a;
    pw.stream = t.cx.stream;
    pw.cx = &t.cx;
    pw.lr = &t.lr;
    pw.written = &written;
    pw.total = 0;
    pw.paper = true;
    // The fields the rest of `emitChild` reads, so that a td14 that misses the paper branch
    // reaches the expectations below instead of undefined memory.
    const opts = PointOptions{};
    var filled = std.AutoHashMap(u16, void).init(a);
    defer filled.deinit();
    pw.opts = &opts;
    pw.filled_classes = &filled;
    pw.plan_only = false;
    pw.fills = false;
    pw.tree = &c.tree;
    pw.k = 1;
    pw.ref_off = c.ref_off;
    pw.ref_entries = c.entries;
    pw.plane_table = null;
    pw.name_table = null;
    pw.class_record = t.dctx.class_record;
    pw.gen = t.dctx.gen;
    pw.points = t.dctx.points;
    pw.mask_points = t.dctx.mask_points;
    pw.size_bad = t.dctx.size_bad;
    pw.curve_bad = t.dctx.curve_bad;
    pw.nn = 0;
    pw.sp = 0;
    pw.bbox = .{ std.math.inf(f64), std.math.inf(f64), -std.math.inf(f64), -std.math.inf(f64) };
    pw.declined_body = 0;
    pw.declined_zero = 0;
    pw.unstroked_lines = 0;
    pw.unstroked_n = 0;
    pw.lw_unknown = 0;
    const fr = PlanWriter.Frame{ .addr = 0, .depth = 1, .groups = false, .wall_products = false, .wall = false };
    t.cx.images.on = true;
    const bbox = t.cx.bbox;
    const uses = t.cx.images.uses.items.len;
    var out: std.Io.Writer.Allocating = .init(a);
    defer out.deinit();
    const e = Edge{ .owner = 0, .off = img, .td = unsup_nodes.paint_type, .size = unsup_nodes.paint_test_size };
    try pw.emitChild(&out.writer, &t.layers.items[0], fr, e, 0);
    try std.testing.expectEqual(@as(usize, 1), main.TestComplete.count(out.written(), "0\nIMAGE\n"));
    try std.testing.expectEqual(uses + 1, t.cx.images.uses.items.len);
    try std.testing.expectEqual(@as(usize, 1), written[unsup_nodes.paint_type]);
    try std.testing.expectEqual(@as(usize, 1), pw.total);
    try std.testing.expectEqual(bbox, t.cx.bbox);
    // A td14 on a sheet layer that `decodeAt` refuses (e.g. a plane frame at +53) writes no
    // entity and adds an omitted graphic row with the refusal detail, not an unreached row.
    c.s.buf.items[img + 53] = 0x80;
    out.clearRetainingCapacity();
    try pw.emitChild(&out.writer, &t.layers.items[0], fr, e, 0);
    try std.testing.expectEqual(@as(usize, 0), out.written().len);
    const r = t.row(img).?;
    try std.testing.expectEqual(export_report.Kind.graphic, r.kind);
    try std.testing.expectEqual(export_report.Status.omitted, r.status);
    try std.testing.expectEqual(export_report.Reason.missing_dxf_mapping, r.reason.?);
    try std.testing.expectEqualStrings("L", r.layer.?);
    try std.testing.expect(std.mem.endsWith(u8, r.detail.?, "unsupported_nodes plane_frame +53"));
}

/// A plane table of one frame, the identity moved by (10, 0, -100), as `isPlaneTable` reads it.
fn testPlaneTable(c: *TestCensus) !usize {
    const t = try c.s.node(130 + 96, 76);
    @memcpy(c.s.buf.items[t + 80 ..][0..4], "TDMD");
    @memcpy(c.s.buf.items[t + 86 ..][0..4], "NDPD");
    std.mem.writeInt(u32, c.s.buf.items[t + 120 ..][0..4], 1, .little);
    for ([_]f64{ 1, 0, 0, 0, 1, 0, 0, 0, 1, 10, 0, -100 }, 0..) |v, j| std.mem.writeInt(u64, c.s.buf.items[t + 130 + 8 * j ..][0..8], @bitCast(v), .little);
    return t;
}

test "complete export: a td14 in a plane frame is one IMAGE on a design layer and on a sheet layer, placed in the frame at z 0" {
    var c = TestCensus.init();
    defer c.deinit();
    const table = try testPlaneTable(&c);
    _ = try c.layer(1, 1);
    const img = try c.s.node(unsup_nodes.paint_test_size, unsup_nodes.paint_type);
    unsup_nodes.paintTestNode(c.s.buf.items[img..][0..unsup_nodes.paint_test_size], 23, 17);
    c.s.buf.items[img + unsup_nodes.frame_flag_at] = 0x80;
    // The header rect holds the box in the plan, so it moves with the frame's (10, 0).
    for ([_]usize{ 112, 128 }) |at| {
        const v: f64 = @bitCast(std.mem.readInt(u64, c.s.buf.items[img + at ..][0..8], .little));
        std.mem.writeInt(u64, c.s.buf.items[img + at ..][0..8], @bitCast(v + 10), .little);
    }
    try c.s.end();
    try c.finish(16, &.{});
    const t = try main.TestComplete.run(&c);
    defer t.deinit();
    const a = std.testing.allocator;
    t.cx.images.on = true;
    t.cx.omit_hidden_layers = true;
    const L = &t.layers.items[0];
    const sc = CompleteScope{ .layer = L, .root = 0, .owner = H_BR_MODEL, .layer_z = 500 };
    const e = Edge{ .owner = 0, .off = img, .td = unsup_nodes.paint_type, .size = unsup_nodes.paint_test_size };
    var out: std.Io.Writer.Allocating = .init(a);
    defer out.deinit();
    t.cx.plane_table = null;
    try std.testing.expect(!try t.cx.unsupportedNode(&out.writer, &sc, e, L));
    try std.testing.expectEqualStrings("plane_frame +53", (try t.cx.unsupportedRefusal(img)).?);
    t.cx.plane_table = table;
    try std.testing.expect(try t.cx.unsupportedNode(&out.writer, &sc, e, L));
    try std.testing.expectEqual(@as(?[]const u8, null), try t.cx.unsupportedRefusal(img));
    // The insertion of paintTestNode, (-191.106, -159.124), moved by the frame's (10, 0), at z
    // 0 and not at the layer's 500.
    try std.testing.expectEqual(@as(usize, 1), main.TestComplete.count(out.written(), "0\nIMAGE\n"));
    try std.testing.expectEqual(@as(usize, 1), main.TestComplete.count(out.written(), "10\n-181.105983\n20\n-159.123789\n30\n0.000000\n"));
    // On a sheet layer, `PlanWriter.paperImage` reads the same frame.
    var written: [128]usize = @splat(0);
    var pw: PlanWriter = undefined;
    pw.gpa = a;
    pw.stream = t.cx.stream;
    pw.cx = &t.cx;
    pw.lr = &t.lr;
    pw.written = &written;
    pw.total = 0;
    pw.paper = true;
    pw.plane_table = table;
    const fr = PlanWriter.Frame{ .addr = 0, .depth = 1, .groups = false, .wall_products = false, .wall = false };
    out.clearRetainingCapacity();
    try pw.emitChild(&out.writer, L, fr, e, 0);
    try std.testing.expectEqual(@as(usize, 1), main.TestComplete.count(out.written(), "0\nIMAGE\n"));
    try std.testing.expectEqual(@as(usize, 1), written[unsup_nodes.paint_type]);
}

test "PlanWriter.classOff: the default writes the plan of a node of a hidden class on the off layer, and not with --match-vectorworks, with or without --classes-as-layers, or on a sheet layer" {
    var c = TestCensus.init();
    defer c.deinit();
    var cls: [2]struct { u16, usize, []const u8 } = undefined;
    for ([_]i16{ -1, 0 }, 0..) |v, i| {
        const co = try c.s.node(class_visibility.record_size, class_visibility.node_type);
        std.mem.writeInt(i16, c.s.buf.items[co + class_visibility.visibility_at ..][0..2], v, .little);
        cls[i] = .{ @intCast(50 + i), co, "C" };
    }
    _ = try c.layer(1, 1);
    const hidden = try c.container(40, 2);
    std.mem.writeInt(u16, c.s.buf.items[hidden + 0x20 ..][0..2], 50, .little);
    try c.s.end();
    const shown = try c.container(40, 3);
    std.mem.writeInt(u16, c.s.buf.items[shown + 0x20 ..][0..2], 51, .little);
    try c.s.end();
    try c.s.end();
    try c.finish(16, &.{});
    const t = try main.TestComplete.runClasses(&c, &cls);
    defer t.deinit();
    var pw: PlanWriter = undefined;
    pw.cx = &t.cx;
    pw.paper = false;
    const e = Edge{ .owner = 0, .off = hidden, .td = 40, .size = min_node_size };
    try std.testing.expect(pw.classOff(e));
    try std.testing.expect(!pw.classOff(.{ .owner = 0, .off = shown, .td = 40, .size = min_node_size }));
    // A layer or a symbol definition is never of a hidden class here.
    for ([_]u8{ 0, 16, 31 }) |td| try std.testing.expect(!pw.classOff(.{ .owner = 0, .off = hidden, .td = td, .size = min_node_size }));
    pw.paper = true;
    try std.testing.expect(!pw.classOff(e));
    pw.paper = false;
    // --match-vectorworks --classes-as-layers: `omit_hidden` is false there.
    t.cx.omit_hidden_layers = true;
    try std.testing.expect(!pw.classOff(e));
    t.cx.omit_hidden_layers = false;
    t.cx.omit_hidden = true;
    try std.testing.expect(!pw.classOff(e));
}

test "PlanWriter.symbolAttdefs: a symbol plan block takes ATTDEFs when its definition has records, and a definition without records, a plug-in or a group block does not" {
    const gpa = std.testing.allocator;
    var c = TestCensus.init();
    defer c.deinit();
    const with = try c.container(16, 2);
    const rec = try c.s.node(96, 48);
    std.mem.writeInt(u32, c.s.buf.items[rec + 80 ..][0..4], 9, .little);
    _ = try c.s.node(120, 2);
    try c.s.end();
    const without = try c.container(16, 3);
    _ = try c.s.node(120, 2);
    try c.s.end();
    try c.finish(16, &.{});
    var pw: PlanWriter = undefined;
    pw.gpa = gpa;
    pw.stream = c.s.buf.items;
    pw.tree = &c.tree;
    pw.def_offs = &c.def_offs;
    pw.formats = .{ .arena = .init(gpa) };
    defer pw.formats.arena.deinit();
    try pw.formats.map.put(pw.formats.arena.allocator(), 9, .{ .name = "R", .fields = &.{.{ .style = 1, .offset = 0, .name = "tag" }} });
    const a_with = addrOf(c.s.buf.items, c.ref_off, c.entries, with).?;
    const a_without = addrOf(c.s.buf.items, c.ref_off, c.entries, without).?;
    const di = c.tree.by_off.get(with).?;
    try std.testing.expectEqual(@as(?[2]u32, .{ di, di }), try pw.symbolAttdefs(&.{ .addr = a_with }));
    try std.testing.expectEqual(@as(?[2]u32, null), try pw.symbolAttdefs(&.{ .addr = a_without }));
    try std.testing.expectEqual(@as(?[2]u32, null), try pw.symbolAttdefs(&.{ .addr = a_with, .parametric = true }));
    try std.testing.expectEqual(@as(?[2]u32, null), try pw.symbolAttdefs(&.{ .addr = a_with, .container = true }));
}

test "PlanWriter.roofFace: a roof face gives its td21 outline and td11 group, and a face with an address and no td21 its td5 outline, td10 text and group" {
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    const roof = try c.container(83, 2);
    _ = try testCompleteLine(&c, 0, 0, 10, 0);
    const face = try c.s.node(309, 71);
    _ = try c.s.node(min_node_size, 76);
    const outline = try c.s.node(144 + 36 * 3, 21);
    _ = try c.s.node(144 + 16 * 3, 5);
    const group = try c.s.node(min_node_size, 11);
    _ = try c.s.node(144 + 36 * 3, 21);
    try c.s.end();
    try c.s.end();
    const listed = c.ref(try c.s.node(309, 71), 3);
    _ = try c.s.node(min_node_size, 76);
    const corners = try c.s.node(144 + 16 * 3, 5);
    const text = try c.s.node(min_node_size, 10);
    const listed_group = try c.s.node(min_node_size, 11);
    _ = try c.s.node(144 + 36 * 3, 21);
    try c.s.end();
    try c.s.end();
    try c.s.end();
    try c.finish(16, &.{});
    var opts = PointOptions{ .keep_hidden = false };
    var pw: PlanWriter = undefined;
    pw.stream = c.s.buf.items;
    pw.tree = &c.tree;
    pw.ref_off = c.ref_off;
    pw.ref_entries = c.entries;
    pw.opts = &opts;
    const fi = (pw.roofFace(.{ .owner = 0, .off = face, .td = 71, .size = 309 })).?;
    try std.testing.expectEqual(c.tree.by_off.get(face).?, fi);
    const li = (pw.roofFace(.{ .owner = 0, .off = listed, .td = 71, .size = 309 })).?;
    var buf: [16]Edge = undefined;
    const listed_kids = pw.frameChildren(PlanWriter.faceFrame(.{ .addr = 0x2000, .depth = 1, .groups = false, .wall_products = false, .wall = false }, li), &buf);
    try std.testing.expectEqual(@as(usize, 3), listed_kids.len);
    try std.testing.expectEqual(corners, listed_kids[0].off);
    try std.testing.expectEqual(text, listed_kids[1].off);
    try std.testing.expectEqual(listed_group, listed_kids[2].off);
    try std.testing.expect(PlanWriter.faceFrame(.{ .addr = 0x2000, .depth = 0, .groups = true, .wall_products = false, .wall = false }, li).groups);
    try std.testing.expect(!PlanWriter.faceFrame(.{ .addr = 0x2000, .depth = 1, .groups = false, .wall_products = false, .wall = false, .roof = true }, fi).groups);
    try std.testing.expect(pw.bareRoof(.{ .owner = 0, .off = roof, .td = 83, .size = min_node_size }));
    const kids = pw.frameChildren(PlanWriter.faceFrame(.{ .addr = 0x2000, .depth = 1, .groups = false, .wall_products = false, .wall = false, .roof = true }, fi), &buf);
    try std.testing.expectEqual(@as(usize, 2), kids.len);
    try std.testing.expectEqual(outline, kids[0].off);
    try std.testing.expectEqual(group, kids[1].off);
    opts.keep_hidden = true;
    try std.testing.expectEqual(fi, pw.roofFace(.{ .owner = 0, .off = face, .td = 71, .size = 309 }).?);
    try std.testing.expect(pw.bareRoof(.{ .owner = 0, .off = roof, .td = 83, .size = min_node_size }));
}

test "PlanWriter.discoverLayer: the group of a roof face takes the block name 'Group'" {
    var c = TestCensus.init();
    defer c.deinit();
    const lay = try c.layer(1, 1);
    const roof = try c.container(83, 2);
    _ = try testCompleteLine(&c, 0, 0, 10, 0);
    const face = try c.s.node(309, 71);
    _ = try c.s.node(min_node_size, 76);
    _ = try c.s.node(144 + 36 * 3, 21);
    _ = try c.s.node(144 + 16 * 3, 5);
    const group = try c.s.node(min_node_size, 11);
    _ = try c.s.node(144 + 36 * 3, 21);
    try c.s.end();
    try c.s.end();
    try c.s.end();
    try c.s.end();
    try c.finish(16, &.{});
    const stream = c.s.buf.items;
    const layer_addr = addrOf(stream, c.ref_off, c.entries, lay).?;
    const roof_addr = addrOf(stream, c.ref_off, c.entries, roof).?;
    var edges = [_]Edge{
        .{ .owner = layer_addr, .off = roof, .td = 83, .size = min_node_size },
        .{ .owner = roof_addr, .off = face, .td = 71, .size = 309 },
    };
    std.mem.sort(Edge, &edges, {}, edgeLess);
    for ([_]bool{ false, true }) |match| {
        const opts = PointOptions{ .keep_hidden = !match };
        var gen = HandleGen{};
        var pw: PlanWriter = undefined;
        pw.gpa = std.testing.allocator;
        pw.stream = stream;
        pw.tree = &c.tree;
        pw.ref_off = c.ref_off;
        pw.ref_entries = c.entries;
        pw.opts = &opts;
        pw.edges = &edges;
        pw.name_table = null;
        pw.gen = &gen;
        pw.blocks = .empty;
        pw.container_index = std.AutoHashMap(usize, usize).init(std.testing.allocator);
        pw.paper = false;
        pw.cx = null;
        defer pw.blocks.deinit(std.testing.allocator);
        defer pw.container_index.deinit();
        var L = DxfLayer{ .addr = layer_addr };
        try pw.discoverLayer(&L);
        try std.testing.expectEqual(@as(usize, 1), pw.blocks.items.len);
        try std.testing.expectEqual(@as(?usize, 0), pw.container_index.get(group));
        const b = &pw.blocks.items[0];
        if (!planBlockKeepsName(b, &c.def_offs, &c.tree, &.{})) planBlockName(pw.blocks.items, b);
        var names = try assignGroupNames(std.testing.allocator, &c.tree, "", pw.blocks.items);
        defer names.deinit();
        try std.testing.expectEqualStrings("Group", b.name());
    }
}

test "PlanWriter.emptyPlan: a definition whose 2D lies in a group with no reference-list entry keeps its plan" {
    // A symbol definition holds a td11 group with ref 0 and a line in it, which names the
    // group as its owner at +0x26 (address 0x9000, in no reference-list entry). The second
    // case leaves the line out of `edges`, as --omit-hidden-classes does for a hidden class.
    var c = TestCensus.init();
    defer c.deinit();
    const def = try c.container(16, 1);
    const group = try c.container(11, 0);
    const line = try testCompleteLine(&c, 0, 0, 10, 0);
    try c.s.end();
    try c.s.end();
    try c.finish(4, &.{});
    const stream = c.s.buf.items;
    const group_addr: u64 = 0x9000;
    std.mem.writeInt(u64, stream[line + 0x26 ..][0..8], group_addr, .little);
    const def_addr = addrOf(stream, c.ref_off, c.entries, def).?;
    try std.testing.expectEqual(@as(?u64, null), addrOf(stream, c.ref_off, c.entries, group));
    var both = [_]Edge{
        .{ .owner = def_addr, .off = group, .td = 11, .size = min_node_size },
        .{ .owner = group_addr, .off = line, .td = 2, .size = 140 },
    };
    std.mem.sort(Edge, &both, {}, edgeLess);
    var group_only = [_]Edge{both[0]};
    if (group_only[0].td != 11) group_only[0] = both[1];
    const opts = PointOptions{ .omit_hidden_classes = true };
    for ([_][]Edge{ &both, &group_only }, [_]bool{ false, true }) |edges, empty| {
        var pw: PlanWriter = undefined;
        pw.gpa = std.testing.allocator;
        pw.stream = stream;
        pw.tree = &c.tree;
        pw.ref_off = c.ref_off;
        pw.ref_entries = c.entries;
        pw.opts = &opts;
        pw.edges = edges;
        pw.plan_only = true;
        pw.cx = null;
        try std.testing.expectEqual(empty, pw.emptyPlan(def_addr));
    }
}

test "PlanWriter.emptyPlan: an unaddressed group takes its owner from the first drawn child, and an owner of 0 is none" {
    // Case 1: a td76 child naming another owner (0x7000) comes before the line, which names the
    // group (0x9000); the owner is read past the td76, so the plan is kept. No edge has owner 0x7000. Case 2: the line names
    // owner 0, and the edge with owner 0 is not taken as the group's, so the plan is empty.
    for ([_]u64{ 0x9000, 0 }, [_]bool{ false, true }) |line_owner, empty| {
        var c = TestCensus.init();
        defer c.deinit();
        const def = try c.container(16, 1);
        const group = try c.container(11, 0);
        const rec = try c.s.node(156, 76);
        const line = try testCompleteLine(&c, 0, 0, 10, 0);
        try c.s.end();
        try c.s.end();
        try c.finish(4, &.{});
        const stream = c.s.buf.items;
        std.mem.writeInt(u64, stream[rec + 0x26 ..][0..8], 0x7000, .little);
        std.mem.writeInt(u64, stream[line + 0x26 ..][0..8], line_owner, .little);
        const def_addr = addrOf(stream, c.ref_off, c.entries, def).?;
        var edges = [_]Edge{
            .{ .owner = def_addr, .off = group, .td = 11, .size = min_node_size },
            .{ .owner = line_owner, .off = line, .td = 2, .size = 140 },
        };
        std.mem.sort(Edge, &edges, {}, edgeLess);
        const opts = PointOptions{ .omit_hidden_classes = true };
        var pw: PlanWriter = undefined;
        pw.gpa = std.testing.allocator;
        pw.stream = stream;
        pw.tree = &c.tree;
        pw.ref_off = c.ref_off;
        pw.ref_entries = c.entries;
        pw.opts = &opts;
        pw.edges = &edges;
        pw.plan_only = true;
        pw.cx = null;
        try std.testing.expectEqual(empty, pw.emptyPlan(def_addr));
    }
}

test "PlanWriter.discoverLayer: a group on a layer takes 'Group'" {
    var c = TestCensus.init();
    defer c.deinit();
    const lay = try c.layer(1, 1);
    const group = try c.container(11, 2);
    _ = try testCompleteLine(&c, 0, 0, 10, 0);
    try c.s.end();
    try c.s.end();
    try c.finish(16, &.{});
    const stream = c.s.buf.items;
    const layer_addr = addrOf(stream, c.ref_off, c.entries, lay).?;
    var edges = [_]Edge{.{ .owner = layer_addr, .off = group, .td = 11, .size = min_node_size }};
    {
        const opts = PointOptions{ .keep_hidden = true };
        var gen = HandleGen{};
        var pw: PlanWriter = undefined;
        pw.gpa = std.testing.allocator;
        pw.stream = stream;
        pw.tree = &c.tree;
        pw.ref_off = c.ref_off;
        pw.ref_entries = c.entries;
        pw.opts = &opts;
        pw.edges = &edges;
        pw.name_table = null;
        pw.gen = &gen;
        pw.blocks = .empty;
        pw.container_index = std.AutoHashMap(usize, usize).init(std.testing.allocator);
        pw.paper = false;
        pw.cx = null;
        defer pw.blocks.deinit(std.testing.allocator);
        defer pw.container_index.deinit();
        var L = DxfLayer{ .addr = layer_addr };
        try pw.discoverLayer(&L);
        try std.testing.expectEqual(@as(usize, 1), pw.blocks.items.len);
        const b = &pw.blocks.items[0];
        groupPlanName(&c.tree, b);
        if (!planBlockKeepsName(b, &c.def_offs, &c.tree, &.{})) planBlockName(pw.blocks.items, b);
        var names = try assignGroupNames(std.testing.allocator, &c.tree, "", pw.blocks.items);
        defer names.deinit();
        try std.testing.expectEqualStrings("Group", b.name());
    }
}

test "PlanWriter.tagBody: the default export tags the INSERT of a definition group block" {
    const gpa = std.testing.allocator;
    // Node 0 is a td16 definition at 0x100. It holds group 1 at 0x200.
    var off = [_]usize{ 0x100, 0x200 };
    var td = [_]u8{ 16, 11 };
    var parent = [_]u32{ Tree.no_node, 0 };
    var links = [_]u32{Tree.no_node} ** 2;
    var tree = Tree{ .off = &off, .td = &td, .parent = &parent, .first_child = &links, .next_sibling = &links };
    defer tree.by_off.deinit(gpa);
    for (off, 0..) |o, i| try tree.by_off.put(gpa, o, @intCast(i));
    var lr = LayerRule{ .classes = undefined, .design = &.{} };
    var cx = Complete{ .gpa = gpa, .stream = &.{}, .tree = &tree, .k = 1, .ref_off = 0, .ref_entries = 0, .def_offs = undefined, .classes = undefined, .lr = &lr, .dctx = undefined, .arena = .init(gpa) };
    defer cx.deinit();
    var out: std.Io.Writer.Allocating = .init(gpa);
    defer out.deinit();
    try PlanWriter.tagBody(&tree, &cx, &out.writer, child_mark ++ "512\n0\nINSERT\n8\n0\n", null);
    try std.testing.expectEqualStrings("0\nINSERT\n8\n0\n1001\nVWX_SOURCE\n1071\n512\n1070\n11\n1071\n1\n1071\n0\n1071\n256\n", out.written());
    try std.testing.expectEqual(export_report.ScopeKind.definition, cx.parts.items[0].scope_kind);
}

test "solidFaces: a face with a hole gives null" {
    const a = std.testing.allocator;
    const v = [_][3]f64{ .{ 0, 0, 0 }, .{ 4, 0, 0 }, .{ 4, 4, 0 }, .{ 0, 4, 0 }, .{ 1, 1, 0 }, .{ 1, 2, 0 }, .{ 2, 2, 0 } };
    var idx = [_]usize{ 0, 1, 2, 3, 4, 5, 6 };
    var start = [_]usize{ 0, 4, 7 };
    var one = [_]usize{ 0, 2 };
    const holed = Faces{ .idx = &idx, .start = &start, .loop_start = &one, .volume = 1 };
    try std.testing.expect(try solidFaces(a, &v, &holed, 0.01) == null);
    var two = [_]usize{ 0, 1, 2 };
    const apart = Faces{ .idx = &idx, .start = &start, .loop_start = &two, .volume = 1 };
    const fs = (try solidFaces(a, &v, &apart, 0.01)).?;
    defer a.free(fs);
    try std.testing.expectEqual(@as(usize, 2), fs.len);
    try std.testing.expectEqual([4]usize{ 0, 1, 2, 3 }, fs[0].v);
    try std.testing.expectEqual([4]usize{ 4, 5, 6, 4 }, fs[1].v);
}

test "hiddenAtMedium3d: bit 0x02 of +0x63 on a td24, td25 or td40, never on another type or a short node" {
    var buf = [_]u8{0} ** 0x64;
    buf[0x63] = 0x07;
    try std.testing.expect(hiddenAtMedium3d(&buf, 0, 24));
    try std.testing.expect(hiddenAtMedium3d(&buf, 0, 25));
    try std.testing.expect(hiddenAtMedium3d(&buf, 0, 40));
    try std.testing.expect(!hiddenAtMedium3d(&buf, 0, 2));
    try std.testing.expect(!hiddenAtMedium3d(buf[0..0x63], 0, 24));
    buf[0x63] = 0x09;
    try std.testing.expect(!hiddenAtMedium3d(&buf, 0, 24));
}

test "PlanWriter.wrappedGroup: in match mode the group in a wall line wrapper is its block's scope, and a wrapper or a group in a plain group is not" {
    const gpa = std.testing.allocator;
    // Layer 0 holds wall 1 and group 4. Wrapper 2 in the wall holds group 3. Group 4 holds group 5.
    var off = [_]usize{ 0x100, 0x200, 0x300, 0x400, 0x500, 0x600 };
    var td = [_]u8{ 31, 68, 11, 11, 11, 11 };
    var parent = [_]u32{ Tree.no_node, 0, 1, 2, 0, 4 };
    var links = [_]u32{Tree.no_node} ** 6;
    var tree = Tree{ .off = &off, .td = &td, .parent = &parent, .first_child = &links, .next_sibling = &links };
    defer tree.by_off.deinit(gpa);
    for (off, 0..) |o, i| try tree.by_off.put(gpa, o, @intCast(i));
    var lr = LayerRule{ .classes = undefined, .design = &.{} };
    var cx = Complete{ .gpa = gpa, .stream = &.{}, .tree = &tree, .k = 1, .ref_off = 0, .ref_entries = 0, .def_offs = undefined, .classes = undefined, .lr = &lr, .dctx = undefined, .arena = .init(gpa), .omit_hidden_layers = true };
    defer cx.deinit();
    try std.testing.expectEqual(@as(?u32, 3), PlanWriter.wrappedGroup(&tree, &cx, &.{ .addr = 0x400, .container = true }));
    try std.testing.expectEqual(@as(?u32, null), PlanWriter.wrappedGroup(&tree, &cx, &.{ .addr = 0x300, .container = true }));
    try std.testing.expectEqual(@as(?u32, null), PlanWriter.wrappedGroup(&tree, &cx, &.{ .addr = 0x600, .container = true }));
    cx.omit_hidden_layers = false;
    try std.testing.expectEqual(@as(?u32, null), PlanWriter.wrappedGroup(&tree, &cx, &.{ .addr = 0x400, .container = true }));
}

test "paperSpace: each entity gets 67 1, a model-space owner becomes the paper block record, and a VERTEX keeps its POLYLINE owner" {
    var out: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer out.deinit();
    var gen = HandleGen{};
    var nn: usize = 0;
    const pts = [_]Pt{ .{ .x = 0, .y = 0 }, .{ .x = 1, .y = 0 }, .{ .x = 1, .y = 1 } };
    try writePolyline(&out.writer, "None", 5, null, true, &pts, linetype_gen | 1, .{ .v = 0 }, &gen, &nn, H_BR_MODEL);
    const src = out.written();
    const paper = try paperSpace(std.testing.allocator, src);
    defer std.testing.allocator.free(paper);
    const ent = "100\nAcDbEntity\n";
    const n = std.mem.count(u8, src, ent);
    try std.testing.expectEqual(@as(usize, 5), n);
    try std.testing.expectEqual(n, std.mem.count(u8, paper, ent ++ "67\n1\n"));
    try std.testing.expectEqual(@as(usize, 0), std.mem.count(u8, paper, std.fmt.comptimePrint("330\n{X}\n", .{H_BR_MODEL})));
    try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, paper, std.fmt.comptimePrint("330\n{X}\n", .{H_BR_PAPER})));
    try std.testing.expectEqual(src.len + 5 * 5, paper.len);
    try std.testing.expect(paperLeaf(5));
    try std.testing.expect(paperLeaf(parametric_node));
    try std.testing.expect(!paperLeaf(15));
}

test "writeViewport: a sheet viewport without a crop grows its box by 1.5, and one with a crop takes the crop's bounds" {
    const a = std.testing.allocator;
    var s = TestStream{};
    defer s.deinit();
    _ = try s.node(min_node_size, 31);
    const plain = try s.node(748, 122);
    s.put(plain + 104, 40);
    s.put(plain + 128, 60);
    s.put(plain + 574 + 40, -1);
    s.put(plain + 740, 50);
    _ = try s.node(min_node_size, 11);
    try s.end();
    _ = try s.node(84, 76);
    const cropped = try s.node(748, 122);
    s.put(cropped + 104, 40);
    s.put(cropped + 128, 60);
    _ = try s.node(min_node_size, 11);
    try s.end();
    _ = try s.node(min_node_size, 11);
    const box = try s.node(188, 3);
    s.put(box + 140, 5);
    s.put(box + 148, 10);
    s.put(box + 164, 1);
    s.put(box + 172, 20);
    s.put(box + 180, 8);
    try s.end();
    try s.end();
    var tree = try parseTree(a, s.buf.items);
    defer testFreeTree(&tree);
    try std.testing.expectEqual([4]f64{ -1.5, -1.5, 61.5, 41.5 }, viewportRect(s.buf.items, &tree, plain, 1));
    try std.testing.expectEqual([4]f64{ 10, 5, 30, 13 }, viewportRect(s.buf.items, &tree, cropped, 1));
    var out: std.Io.Writer.Allocating = .init(a);
    defer out.deinit();
    var gen = HandleGen{};
    try writeViewport(&out.writer, s.buf.items, &tree, plain, 1, 2, "None", "_Viewport_Crop", true, &gen);
    const dxf = out.written();
    for ([_][]const u8{ "10\n30.000000\n20\n20.000000\n", "40\n63.000000\n41\n43.000000\n68\n2\n69\n2\n", "12\n1500.000000\n22\n1000.000000\n", "16\n0.000000\n26\n-1.000000\n36\n0.000000\n", "45\n2150.000000\n", "70\n129\n", "10\n-1.500000\n20\n41.500000\n" }) |want|
        try std.testing.expect(std.mem.indexOf(u8, dxf, want) != null);
    try std.testing.expectEqual(@as(usize, 4), std.mem.count(u8, dxf, "0\nVERTEX\n"));
    try std.testing.expect(std.mem.indexOf(u8, dxf, "340\n3001\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, dxf, "0\nPOLYLINE\n5\n3001\n102\n{ACAD_REACTORS\n330\n3000\n") != null);
}

test "sameTextKey: a td21 and a td5 with the same corners share the key of their plain text" {
    const a = std.testing.allocator;
    const corners = [_]Pt{ .{ .x = 0, .y = 0 }, .{ .x = 100, .y = 0 }, .{ .x = 100, .y = 50 }, .{ .x = 0, .y = 50 } };
    const reversed = [_]Pt{ corners[3], corners[2], corners[1], corners[0] };
    var gen = HandleGen{};
    var nn: usize = 0;
    var td5: std.Io.Writer.Allocating = .init(a);
    defer td5.deinit();
    try emitPolyline(&td5.writer, "0", 5, null, false, &corners, true, .{ .v = 0 }, &gen, &nn, 0x10);
    var plain: std.Io.Writer.Allocating = .init(a);
    defer plain.deinit();
    try emitPolyline(&plain.writer, "0", 5, null, false, &reversed, true, .{ .v = 0 }, &gen, &nn, 0x10);
    var written: std.Io.Writer.Allocating = .init(a);
    defer written.deinit();
    try emitLwPolyline(&written.writer, "0", 5, null, false, &reversed, true, .{ .v = 0 }, &gen, &nn, 0x10);
    const td5_key = try sameTextKey(a, td5.written(), null);
    try std.testing.expectEqual(td5_key, try sameTextKey(a, written.written(), try entityKey(a, plain.written())));
    try std.testing.expect(td5_key != try sameTextKey(a, written.written(), null));
}

test "pluginBlock: a plug-in block takes its type name in the default export as in --match-vectorworks, and one with no parameter format keeps VW_BLOCK_" {
    const a = std.testing.allocator;
    for ([_]main.TestComplete.Hidden{ .archive, .match }) |hidden| {
        var c = TestCensus.init();
        defer c.deinit();
        _ = try c.layer(1, 1);
        var pis: [3]usize = undefined;
        for (&pis, [_]u32{ 8, 8, 9 }) |*pi, ref| {
            pi.* = try c.s.node(336, parametric_node);
            for (main.test_identity, 0..) |x, i| c.s.put(pi.* + 240 + 8 * i, x);
            const rec = try c.s.node(96, 48);
            std.mem.writeInt(u32, c.s.buf.items[rec + 80 ..][0..4], ref, .little);
            _ = try c.s.node(120, 2);
            try c.s.end();
        }
        try c.s.end();
        try c.finish(16, &.{});
        const t = try main.TestComplete.runFormats(&c, &.{}, mesh_document_entries, hidden, false, null, false, &.{
            .{ 8, .{ .name = "Stake Object", .parameters = true } },
            .{ 9, .{ .name = "Stake Record" } },
        });
        defer t.deinit();
        var names: [3][]const u8 = undefined;
        for (pis, &names) |off, *n| {
            const bi = t.cx.block_of.get(c.tree.by_off.get(off).?).?;
            n.* = t.cx.blocks.items[bi].name();
        }
        try std.testing.expectEqualStrings("Stake", names[0]);
        try std.testing.expectEqualStrings("Stake-1", names[1]);
        var want: [32]u8 = undefined;
        try std.testing.expectEqualStrings(try std.fmt.bufPrint(&want, "VW_BLOCK_{X}", .{pis[2]}), names[2]);

        // The plan writer names the plug-in blocks it writes the same way.
        var gen = HandleGen{};
        var pw: PlanWriter = undefined;
        pw.gpa = a;
        pw.stream = c.s.buf.items;
        pw.name_table = null;
        pw.tree = &c.tree;
        pw.gen = &gen;
        pw.formats = t.tw.formats;
        pw.blocks = .empty;
        defer pw.blocks.deinit(a);
        pw.container_index = .init(a);
        defer pw.container_index.deinit();
        pw.cx = &t.cx;
        for (pis, [_][]const u8{ "Stake", "Stake-1", "" }) |off, nm| {
            const bi = try pw.pluginBlock(off);
            if (nm.len != 0) try std.testing.expectEqualStrings(nm, pw.blocks.items[bi].name()) else try std.testing.expect(std.mem.startsWith(u8, pw.blocks.items[bi].name(), "VW_BLOCK_"));
        }
    }
}

test "emitDefinition: a polygon that a symbol's polygon owns (a hole) is written as an outline after it" {
    const a = std.testing.allocator;
    // The hole's owner is the address its polygon's td 76 record carries; with any other owner it is
    // not the polygon's, and the next polygon of the definition ends the scan either way.
    for ([_]u64{ 0x200, 0x300 }, [_]usize{ 3, 2 }) |hole_owner, want| {
        var s = TestStream{};
        defer s.deinit();
        const layer = try s.node(128, 31);
        const outline = try s.profile(&.{ .{ 0, 0, 0 }, .{ 100, 0, 0 }, .{ 100, 80, 0 }, .{ 0, 80, 0 } });
        const rec = try s.node(128, 76);
        const hole = try s.profile(&.{ .{ 30, 30, 0 }, .{ 70, 30, 0 }, .{ 70, 50, 0 } });
        const next = try s.profile(&.{ .{ 200, 0, 0 }, .{ 300, 0, 0 }, .{ 300, 80, 0 } });
        try s.end();
        const addr: u64 = 0x100;
        for ([_]usize{ outline, rec, hole, next }, [_]u64{ addr, 0x200, hole_owner, addr }) |off, o|
            std.mem.writeInt(u64, s.buf.items[off + 0x26 ..][0..8], o, .little);
        var tree = try parseTree(a, s.buf.items);
        defer testFreeTree(&tree);
        var tw = TestWalk.init();
        defer tw.deinit();
        try tw.classes.put(0, layer);
        var edges = std.ArrayList(Edge).empty;
        defer edges.deinit(a);
        for ([_]usize{ outline, next }) |off|
            try edges.append(a, .{ .owner = addr, .off = off, .td = 21, .size = std.mem.readInt(u32, s.buf.items[off..][0..4], .little) });
        var blocks = [_]BlockDef{.{ .addr = addr }};
        const ctx = tw.walk(s.buf.items, &tree, edges.items, &blocks);
        var out: std.Io.Writer.Allocating = .init(a);
        defer out.deinit();
        const n = try emitDefinition(&out.writer, &ctx, addr, 0, false, false, 0);
        try std.testing.expectEqual(want, n);
        try std.testing.expectEqual(want, std.mem.count(u8, out.written(), "0\nLWPOLYLINE\n") + std.mem.count(u8, out.written(), "0\nPOLYLINE\n"));
    }
}

test "emitMask: a white polygon that owns one hole writes 2 WIPEOUTs split at hole_mask_cut of its width, at the plan z" {
    const a = std.testing.allocator;
    // With the hole owned (0x200) the mask is split; with any other owner it is one WIPEOUT.
    for ([_]u64{ 0x200, 0x300 }, [_]usize{ 2, 1 }) |hole_owner, want| {
        var s = TestStream{};
        defer s.deinit();
        const layer = try s.node(128, 31);
        const outline = try s.profile(&.{ .{ 0, 0, 0 }, .{ 100, 0, 0 }, .{ 100, 80, 0 }, .{ 0, 80, 0 } });
        const rec = try s.node(128, 76);
        const hole = try s.profile(&.{ .{ 30, 30, 0 }, .{ 70, 30, 0 }, .{ 70, 50, 0 }, .{ 30, 50, 0 } });
        try s.end();
        // A white solid fill with a line weight.
        std.mem.writeInt(u16, s.buf.items[outline + 0x54 ..][0..2], 7, .little);
        std.mem.writeInt(u16, s.buf.items[outline + 0x58 ..][0..2], mask_fill, .little);
        std.mem.writeInt(i32, s.buf.items[outline + 0x64 ..][0..4], 1, .little);
        for ([_]usize{ outline, rec, hole }, [_]u64{ 0x100, 0x200, hole_owner }) |off, o|
            std.mem.writeInt(u64, s.buf.items[off + 0x26 ..][0..8], o, .little);
        var tree = try parseTree(a, s.buf.items);
        defer testFreeTree(&tree);
        var tw = TestWalk.init();
        defer tw.deinit();
        try tw.classes.put(0, layer);
        var blocks = [_]BlockDef{.{ .addr = 0x100 }};
        var ctx = tw.walk(s.buf.items, &tree, &.{}, &blocks);
        ctx.fills = true;
        // A group block on a design layer: each WIPEOUT, split or not, takes the plan z.
        ctx.plan_z = 13;
        var out: std.Io.Writer.Allocating = .init(a);
        defer out.deinit();
        const e = Edge{ .owner = 0, .off = outline, .td = 21, .size = std.mem.readInt(u32, s.buf.items[outline..][0..4], .little) };
        errdefer std.debug.print("{s}\n", .{out.written()});
        try std.testing.expectEqual(want, try emitMask(&out.writer, &ctx, e, 0, null));
        try std.testing.expectEqual(want, std.mem.count(u8, out.written(), "0\nWIPEOUT\n"));
        try std.testing.expectEqual(want, std.mem.count(u8, out.written(), "\n30\n13.000000\n"));
        // The right part comes first. Its insertion point is its lower-left corner, on the cut;
        // the left part's is the outline's.
        if (want == 2) {
            const right = std.mem.indexOf(u8, out.written(), "\n10\n50.083000\n20\n0.000000\n").?;
            const left = std.mem.indexOf(u8, out.written(), "\n10\n0.000000\n20\n0.000000\n").?;
            try std.testing.expect(right < left);
        }
    }
}

test "emitMask: a white polygon that owns two holes writes one WIPEOUT over its outline" {
    const a = std.testing.allocator;
    var s = TestStream{};
    defer s.deinit();
    const layer = try s.node(128, 31);
    const outline = try s.profile(&.{ .{ 0, 0, 0 }, .{ 100, 0, 0 }, .{ 100, 80, 0 }, .{ 0, 80, 0 } });
    const rec = try s.node(128, 76);
    const h1 = try s.profile(&.{ .{ 30, 30, 0 }, .{ 70, 30, 0 }, .{ 70, 50, 0 }, .{ 30, 50, 0 } });
    const h2 = try s.profile(&.{ .{ 40, 60, 0 }, .{ 60, 60, 0 }, .{ 60, 70, 0 }, .{ 40, 70, 0 } });
    try s.end();
    std.mem.writeInt(u16, s.buf.items[outline + 0x54 ..][0..2], 7, .little);
    std.mem.writeInt(u16, s.buf.items[outline + 0x58 ..][0..2], mask_fill, .little);
    std.mem.writeInt(i32, s.buf.items[outline + 0x64 ..][0..4], 1, .little);
    for ([_]usize{ outline, rec, h1, h2 }, [_]u64{ 0x100, 0x200, 0x200, 0x200 }) |off, o|
        std.mem.writeInt(u64, s.buf.items[off + 0x26 ..][0..8], o, .little);
    var tree = try parseTree(a, s.buf.items);
    defer testFreeTree(&tree);
    var tw = TestWalk.init();
    defer tw.deinit();
    try tw.classes.put(0, layer);
    var blocks = [_]BlockDef{.{ .addr = 0x100 }};
    var ctx = tw.walk(s.buf.items, &tree, &.{}, &blocks);
    ctx.fills = true;
    var out: std.Io.Writer.Allocating = .init(a);
    defer out.deinit();
    const e = Edge{ .owner = 0, .off = outline, .td = 21, .size = std.mem.readInt(u32, s.buf.items[outline..][0..4], .little) };
    try std.testing.expectEqual(@as(usize, 1), try emitMask(&out.writer, &ctx, e, 0, null));
    try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, out.written(), "0\nWIPEOUT\n"));
}

test "groupLayerZ: a group on a design layer, also inside another group, takes the layer elevation; a group of a wall keeps 0" {
    const a = std.testing.allocator;
    var s = TestStream{};
    defer s.deinit();
    const layer = try s.node(128, 31);
    const outer = try s.node(min_node_size, 11);
    const inner = try s.node(min_node_size, 11);
    try s.end();
    try s.end();
    _ = try s.node(min_node_size, 68);
    const walled = try s.node(min_node_size, 11);
    try s.end();
    try s.end();
    try s.end();
    var tree = try parseTree(a, s.buf.items);
    defer testFreeTree(&tree);
    const layers = [_]DxfLayer{.{ .node = layer, .z = 13 }};
    try std.testing.expectEqual(@as(f64, 13000), groupLayerZ(&tree, &layers, outer, 1000));
    try std.testing.expectEqual(@as(f64, 13000), groupLayerZ(&tree, &layers, inner, 1000));
    try std.testing.expectEqual(@as(f64, 0), groupLayerZ(&tree, &layers, walled, 1000));
}

test "Complete.block2d: in match mode a group block's polygon takes the walk's plan z, and one on a working plane keeps z 0" {
    const gpa = std.testing.allocator;
    var s = TestStream{};
    defer s.deinit();
    const layer = try s.node(128, 31);
    const root = try s.node(min_node_size, 11);
    const flat = try s.profile(&.{ .{ 0, 0, 0 }, .{ 100, 0, 0 }, .{ 100, 50, 0 } });
    const planar = try s.profile(&.{ .{ 0, 0, 0 }, .{ 0, 70, 0 }, .{ 30, 70, 0 } });
    s.buf.items[planar + 53] = 0x80;
    for ([_]usize{ flat, planar }) |o| {
        std.mem.writeInt(u16, s.buf.items[o + 0x54 ..][0..2], 7, .little);
        std.mem.writeInt(u16, s.buf.items[o + 0x58 ..][0..2], mask_fill, .little);
        std.mem.writeInt(i32, s.buf.items[o + 0x64 ..][0..4], 1, .little);
    }
    try s.end();
    try s.end();
    var tree = try parseTree(gpa, s.buf.items);
    defer testFreeTree(&tree);
    var tw = TestWalk.init();
    defer tw.deinit();
    try tw.classes.put(0, layer);
    var dctx = tw.walk(s.buf.items, &tree, &.{}, &.{});
    dctx.match = true;
    dctx.plan_z = 13;
    var names = std.AutoHashMap(u16, []const u8).init(gpa);
    defer names.deinit();
    var design = [_]DxfLayer{};
    var lr = LayerRule{ .classes = &names, .design = &design };
    defer lr.derived.deinit(gpa);
    var cx = Complete{ .gpa = gpa, .stream = s.buf.items, .tree = &tree, .k = 1, .ref_off = 0, .ref_entries = 0, .def_offs = undefined, .classes = &names, .lr = &lr, .dctx = &dctx, .arena = .init(gpa), .omit_hidden_layers = true };
    defer cx.deinit();
    const ri = tree.by_off.get(root).?;
    const fr = CompleteFrame{ .node = ri, .hybrid = false, .groups = true, .wall = false, .wall_products = false, .alternate = false };
    const sc = CompleteScope{ .block = 0, .root = ri, .owner = 0 };
    // With fills off each polygon writes its outline, with fills on its WIPEOUT (`emitBlockMask`).
    for ([_]bool{ false, true }) |fills| {
        dctx.fills = fills;
        for ([_]usize{ flat, planar }, [_]bool{ true, false }) |o, lifted| {
            var out: std.Io.Writer.Allocating = .init(gpa);
            defer out.deinit();
            const e = Edge{ .owner = 0, .off = o, .td = 21, .size = std.mem.readInt(u32, s.buf.items[o..][0..4], .little) };
            try std.testing.expectEqual(Complete.Leaf.written, try cx.block2d(&out.writer, fr, &sc, e));
            try std.testing.expectEqual(@as(usize, @intFromBool(fills)), std.mem.count(u8, out.written(), "0\nWIPEOUT\n"));
            try std.testing.expectEqual(lifted, std.mem.indexOf(u8, out.written(), "\n13.0") != null);
            try std.testing.expectEqual(@as(f64, 13), dctx.plan_z);
        }
    }
}

test "Complete.groupBody: in match mode the block of a group on a design layer holds its polygon at the layer elevation, and at 0 without match" {
    const gpa = std.testing.allocator;
    for ([_]bool{ false, true }) |match| {
        var s = TestStream{};
        defer s.deinit();
        const layer = try s.node(128, 31);
        const group = try s.node(min_node_size, 11);
        const poly = try s.profile(&.{ .{ 0, 0, 0 }, .{ 100, 0, 0 }, .{ 100, 50, 0 } });
        // A white fill: its WIPEOUT reads the plan z whatever the mode, so only the match check
        // keeps it at 0 without match.
        std.mem.writeInt(u16, s.buf.items[poly + 0x54 ..][0..2], 7, .little);
        std.mem.writeInt(u16, s.buf.items[poly + 0x58 ..][0..2], mask_fill, .little);
        std.mem.writeInt(i32, s.buf.items[poly + 0x64 ..][0..4], 1, .little);
        try s.end();
        try s.end();
        var tree = try parseTree(gpa, s.buf.items);
        defer testFreeTree(&tree);
        var tw = TestWalk.init();
        defer tw.deinit();
        var dctx = tw.walk(s.buf.items, &tree, &.{}, &.{});
        dctx.match = match;
        dctx.fills = true;
        try tw.classes.put(0, layer);
        var names = std.AutoHashMap(u16, []const u8).init(gpa);
        defer names.deinit();
        var layers = [_]DxfLayer{.{ .node = layer, .z = 13 }};
        var lr = LayerRule{ .classes = &names, .design = &layers };
        defer lr.derived.deinit(gpa);
        var ext = ExtRec{ .gpa = gpa };
        defer ext.prims.deinit(gpa);
        var cx = Complete{ .gpa = gpa, .stream = s.buf.items, .tree = &tree, .k = 1, .ref_off = 0, .ref_entries = 0, .def_offs = undefined, .classes = &names, .lr = &lr, .dctx = &dctx, .arena = .init(gpa), .omit_hidden_layers = match };
        defer cx.deinit();
        cx.layers = &layers;
        cx.ext = &ext;
        const bi = (try cx.groupBody(tree.by_off.get(group).?, &layers[0], false, false, false)).?;
        const body = cx.group_bodies.get(bi).?;
        try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, body, "0\nWIPEOUT\n"));
        try std.testing.expectEqual(match, std.mem.indexOf(u8, body, "\n13.0") != null);
        try std.testing.expectEqual(@as(f64, 0), dctx.plan_z);
    }
}

test "Complete.block2d: a black-filled polygon's HATCH and a black box's SOLID take the walk's plan z" {
    const gpa = std.testing.allocator;
    var s = TestStream{};
    defer s.deinit();
    const layer = try s.node(128, 31);
    const root = try s.node(min_node_size, 11);
    // Pattern 1 fills in the background colour at +0x58; 0x0101 is black.
    const poly = try testFilledPolygon(&s, 5, test_plate, 0x0101, 0, 0);
    const box = try s.node(188, 3);
    for ([_]struct { usize, f64 }{ .{ 156, 0 }, .{ 164, 1 }, .{ 172, 40 }, .{ 180, 360 } }) |f| s.put(box + f[0], f[1]);
    std.mem.writeInt(i32, s.buf.items[box + 0x50 ..][0..4], 2, .little);
    std.mem.writeInt(u16, s.buf.items[box + 0x54 ..][0..2], 7, .little);
    std.mem.writeInt(u16, s.buf.items[box + 0x58 ..][0..2], 0x0101, .little);
    std.mem.writeInt(i32, s.buf.items[box + 0x64 ..][0..4], 1, .little);
    try s.end();
    try s.end();
    var tree = try parseTree(gpa, s.buf.items);
    defer testFreeTree(&tree);
    var tw = TestWalk.init();
    defer tw.deinit();
    try tw.classes.put(0, layer);
    var dctx = tw.walk(s.buf.items, &tree, &.{}, &.{});
    dctx.fills = true;
    dctx.plan_z = 13.5;
    var names = std.AutoHashMap(u16, []const u8).init(gpa);
    defer names.deinit();
    var design = [_]DxfLayer{};
    var lr = LayerRule{ .classes = &names, .design = &design };
    defer lr.derived.deinit(gpa);
    // Outside match mode `emitNode` writes outlines at z 0, so a 13.5 is the fill's.
    var cx = Complete{ .gpa = gpa, .stream = s.buf.items, .tree = &tree, .k = 1, .ref_off = 0, .ref_entries = 0, .def_offs = undefined, .classes = &names, .lr = &lr, .dctx = &dctx, .arena = .init(gpa), .omit_hidden_layers = false };
    defer cx.deinit();
    const ri = tree.by_off.get(root).?;
    const fr = CompleteFrame{ .node = ri, .hybrid = false, .groups = true, .wall = false, .wall_products = false, .alternate = false };
    const sc = CompleteScope{ .block = 0, .root = ri, .owner = 0 };
    for ([_]usize{ poly, box }, [_]u8{ 5, 3 }, [_][]const u8{ "0\nHATCH\n", "0\nSOLID\n" }) |o, td, kind| {
        var out: std.Io.Writer.Allocating = .init(gpa);
        defer out.deinit();
        const e = Edge{ .owner = 0, .off = o, .td = td, .size = std.mem.readInt(u32, s.buf.items[o..][0..4], .little) };
        errdefer std.debug.print("{s}\n", .{out.written()});
        try std.testing.expectEqual(Complete.Leaf.written, try cx.block2d(&out.writer, fr, &sc, e));
        try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, out.written(), kind));
        try std.testing.expect(std.mem.indexOf(u8, out.written(), "\n13.5") != null);
    }
}

test "emitContainerDefinition: a white patterned polygon in a group of a wall is one SOLID of colour 255, and in a plain group it is not" {
    const a = std.testing.allocator;
    for ([_]bool{ true, false }) |in_wall| {
        var s = TestStream{};
        defer s.deinit();
        const layer = try s.node(128, 31);
        if (in_wall) _ = try s.node(min_node_size, 68);
        const group = try s.node(min_node_size, 11);
        const piece = try testFilledPolygon(&s, 5, .{ 0, 0, 100, 10 }, mask_fill, 0, 0);
        // Line style 0 and fill pattern 3, as a wall component stores them.
        std.mem.writeInt(i32, s.buf.items[piece + 0x50 ..][0..4], 0, .little);
        std.mem.writeInt(i32, s.buf.items[piece + 0x64 ..][0..4], 3, .little);
        s.buf.items[piece + 0x63] = 1;
        try s.end();
        if (in_wall) try s.end();
        try s.end();
        var tree = try parseTree(a, s.buf.items);
        defer testFreeTree(&tree);
        var tw = TestWalk.init();
        defer tw.deinit();
        try tw.classes.put(0, layer);
        var ctx = tw.walk(s.buf.items, &tree, &.{}, &.{});
        ctx.fills = true;
        var out: std.Io.Writer.Allocating = .init(a);
        defer out.deinit();
        _ = try emitContainerDefinition(&out.writer, &ctx, group, 0, 0);
        try std.testing.expectEqual(@as(usize, @intFromBool(in_wall)), std.mem.count(u8, out.written(), "0\nSOLID\n"));
        // In a plain group the fill is the block's white HATCH, also of colour 255.
        if (in_wall) {
            try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, out.written(), "\n62\n255\n"));
            try std.testing.expectEqual(@as(usize, 0), std.mem.count(u8, out.written(), "0\nHATCH\n"));
        }
        // Without fills the component has no wall piece, and the block draws its outline as in a plain group.
        ctx.fills = false;
        var bare: std.Io.Writer.Allocating = .init(a);
        defer bare.deinit();
        _ = try emitContainerDefinition(&bare.writer, &ctx, group, 0, 0);
        try std.testing.expect(std.mem.count(u8, bare.written(), "POLYLINE\n") > 0);
    }
}
