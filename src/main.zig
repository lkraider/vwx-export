// SPDX-License-Identifier: Apache-2.0
//! vwx-export — Vectorworks (.vwx) inspector and DXF exporter.
//!
//! Everything this tool knows about the format is documented in docs/format/, which
//! docs/FORMAT.md indexes. docs/DXF.md describes the DXF it writes.
//!
//! Commands
//!   info     <file>            header fields + content inventory
//!   strings  <file>            dump document strings (UTF-16 + ASCII)
//!   media    <file> <outdir>   extract embedded PNG resources
//!   points   <file> <out.obj>  extract embedded 3D double arrays as OBJ
//!   dxf      <file> <out.dxf>  write the document, 2D and 3D, as DXF (AC1032)
//!   sections <file>            container envelope: records, fields, coverage
//!   decode   <file>            body: raw nodes or Snappy, trees, layer tables
//!   visible  <file>            nodes a viewer draws, by type, and where they sit
//!   solid    <file> --at|--ref|--td  read-only solid owner rows as JSON Lines
//!   audit    <file.dxf>        one pass over a DXF: counts, colours, lineweights, digests
//!   diff     <ours> <ref>      what a viewer sees in two DXFs, by entity type and layer
//!   digests  <file.dxf>        a geometry digest, and a check of the SOLID entities

const std = @import("std");
const builtin = @import("builtin");
pub const cc = @import("csg_curves.zig");
pub const bsa = @import("bspline.zig");
pub const b_assoc = @import("bspline_assoc.zig");
pub const sab_mesh = @import("sab_mesh.zig");
pub const dxf_read = @import("dxf_read.zig");
const commands = @import("commands.zig");
const solid_inspect = @import("solid_inspect.zig");
const node_tree = @import("node_tree.zig");
const vwx_container = @import("vwx_container.zig");
const record_attrs = @import("record_attrs.zig");
const complete_export = @import("complete_export.zig");
const placement = @import("placement.zig");
const writer2d = @import("writer2d.zig");
pub const ColourTable = writer2d.ColourTable;
pub const CsgDecline = writer2d.CsgDecline;
pub const CsgDir = writer2d.CsgDir;
pub const CsgShell = writer2d.CsgShell;
pub const CsgWire = writer2d.CsgWire;
pub const DxfLayer = writer2d.DxfLayer;
pub const Edge = writer2d.Edge;
pub const ExtPrim = writer2d.ExtPrim;
pub const ExtRec = writer2d.ExtRec;
pub const Faces = writer2d.Faces;
pub const H_APPID_SOURCE = writer2d.H_APPID_SOURCE;
pub const H_APPID_TABLE = writer2d.H_APPID_TABLE;
pub const H_BLK_PAPER = writer2d.H_BLK_PAPER;
pub const H_BLOCKRECORD_TABLE = writer2d.H_BLOCKRECORD_TABLE;
pub const H_BR_MODEL = writer2d.H_BR_MODEL;
pub const H_BR_PAPER = writer2d.H_BR_PAPER;
pub const H_DIMSTYLE = writer2d.H_DIMSTYLE;
pub const H_DIMSTYLE_TABLE = writer2d.H_DIMSTYLE_TABLE;
pub const H_EBLK_PAPER = writer2d.H_EBLK_PAPER;
pub const H_GROUP = writer2d.H_GROUP;
pub const H_IMAGE_DICT = writer2d.H_IMAGE_DICT;
pub const H_IMAGE_VARS = writer2d.H_IMAGE_VARS;
pub const H_LAYER_0 = writer2d.H_LAYER_0;
pub const H_LAYER_TABLE = writer2d.H_LAYER_TABLE;
pub const H_LAYOUT_DICT = writer2d.H_LAYOUT_DICT;
pub const H_LAYOUT_MODEL = writer2d.H_LAYOUT_MODEL;
pub const H_LAYOUT_PAPER = writer2d.H_LAYOUT_PAPER;
pub const H_LTYPE_BYBLOCK = writer2d.H_LTYPE_BYBLOCK;
pub const H_LTYPE_BYLAYER = writer2d.H_LTYPE_BYLAYER;
pub const H_LTYPE_CONTINUOUS = writer2d.H_LTYPE_CONTINUOUS;
pub const H_LTYPE_TABLE = writer2d.H_LTYPE_TABLE;
pub const H_PLOTSTYLE_DICT = writer2d.H_PLOTSTYLE_DICT;
pub const H_PLOTSTYLE_NORMAL = writer2d.H_PLOTSTYLE_NORMAL;
pub const H_ROOT = writer2d.H_ROOT;
pub const H_STYLE = writer2d.H_STYLE;
pub const H_STYLE_TABLE = writer2d.H_STYLE_TABLE;
pub const H_UCS_TABLE = writer2d.H_UCS_TABLE;
pub const H_VAR_DICT = writer2d.H_VAR_DICT;
pub const H_VAR_WIPEOUTFRAME = writer2d.H_VAR_WIPEOUTFRAME;
pub const H_VIEWPORT_PAPER = writer2d.H_VIEWPORT_PAPER;
pub const H_VPORT = writer2d.H_VPORT;
pub const H_WIPEOUT_VARS = writer2d.H_WIPEOUT_VARS;
pub const HandleGen = writer2d.HandleGen;
pub const Images = writer2d.Images;
pub const LayerRule = writer2d.LayerRule;
pub const Pen = writer2d.Pen;
pub const Prism = writer2d.Prism;
pub const PrismDecline = writer2d.PrismDecline;
pub const Pt = writer2d.Pt;
pub const SabBody = writer2d.SabBody;
pub const SabLoop = writer2d.SabLoop;
pub const SabSurface = writer2d.SabSurface;
pub const WireDecline = writer2d.WireDecline;
pub const Xt = writer2d.Xt;
pub const add3 = writer2d.add3;
pub const addrOf = writer2d.addrOf;
pub const arcGeom = writer2d.arcGeom;
pub const bboxGrow = writer2d.bboxGrow;
pub const bboxGrowBox = writer2d.bboxGrowBox;
pub const bitmapPattern = writer2d.bitmapPattern;
pub const bezierSpline = writer2d.bezierSpline;
pub const box3Grow = writer2d.box3Grow;
pub const boxCenter = writer2d.boxCenter;
pub const boxCorners = writer2d.boxCorners;
pub const bulgeArc = writer2d.bulgeArc;
pub const childrenOf = writer2d.childrenOf;
pub const circle_chords = writer2d.circle_chords;
pub const class_def_node = writer2d.class_def_node;
pub const composite_node = writer2d.composite_node;
pub const coord = writer2d.coord;
pub const cropCircle = writer2d.cropCircle;
pub const cropBox = writer2d.cropBox;
pub const cropPixel = writer2d.cropPixel;
pub const cropPoint = writer2d.cropPoint;
pub const crop_points = writer2d.crop_points;
pub const cross3 = writer2d.cross3;
pub const csgDirectory = writer2d.csgDirectory;
pub const csgResult = writer2d.csgResult;
pub const csgXtStop = writer2d.csgXtStop;
pub const cubicSpline = writer2d.cubicSpline;
pub const openCubicSpline = writer2d.openCubicSpline;
pub const decodeBody = writer2d.decodeBody;
pub const decodeBodyLayout = writer2d.decodeBodyLayout;
pub const dist3 = writer2d.dist3;
pub const dot3 = writer2d.dot3;
pub const dxfName = writer2d.dxfName;
pub const edgeLess = writer2d.edgeLess;
pub const emitGradientHatch = writer2d.emitGradientHatch;
pub const emitHatch = writer2d.emitHatch;
pub const emitHatchHoles = writer2d.emitHatchHoles;
pub const emitHatchIn = writer2d.emitHatchIn;
pub const boxPlane = writer2d.boxPlane;
pub const tiltedFrameAt = writer2d.tiltedFrameAt;
pub const emitImage = writer2d.emitImage;
pub const emitNode = writer2d.emitNode;
pub const emitSolid = writer2d.emitSolid;
pub const emitSpline = writer2d.emitSpline;
pub const emitSplineKnots = writer2d.emitSplineKnots;
pub const emitWipeout = writer2d.emitWipeout;
pub const endMarkers = writer2d.endMarkers;
pub const extAdd = writer2d.extAdd;
pub const extrudeSab = writer2d.extrudeSab;
pub const fillOutline = writer2d.fillOutline;
pub const holeRing = writer2d.holeRing;
pub const fillResource = writer2d.fillResource;
pub const fill_transform_node = writer2d.fill_transform_node;
pub const findColourTable = writer2d.findColourTable;
pub const findFontTable = writer2d.findFontTable;
pub const freeCsg = writer2d.freeCsg;
pub const gradientAxis = writer2d.gradientAxis;
pub const gradientColours = writer2d.gradientColours;
pub const gradient_node = writer2d.gradient_node;
pub const grow3 = writer2d.grow3;
pub const growPolyline = writer2d.growPolyline;
pub const growRec = writer2d.growRec;
pub const growZ = writer2d.growZ;
pub const hatchColour = writer2d.hatchColour;
pub const hatchOutline = writer2d.hatchOutline;
pub const foregroundBox = writer2d.foregroundBox;
pub const foregroundArc = writer2d.foregroundArc;
pub const blackForeground = writer2d.blackForeground;
pub const emitPieHatch = writer2d.emitPieHatch;
pub const black_fill = writer2d.black_fill;
pub const hatchPath = writer2d.hatchPath;
pub const imageFillFrame = writer2d.imageFillFrame;
pub const isPlaneTable = writer2d.isPlaneTable;
pub const lattice_node = writer2d.lattice_node;
pub const layer_name_bytes = writer2d.layer_name_bytes;
pub const len3 = writer2d.len3;
pub const listedLayers = writer2d.listedLayers;
pub const maskOutline = writer2d.maskOutline;
pub const mask_fill = writer2d.mask_fill;
pub const matchPenAt = writer2d.matchPenAt;
pub const max_lineweight_mils = writer2d.max_lineweight_mils;
pub const max_multi_lattices = writer2d.max_multi_lattices;
pub const max_verts = writer2d.max_verts;
pub const nameLayer = writer2d.nameLayer;
pub const nearestAci = writer2d.nearestAci;
pub const nodeFill = writer2d.nodeFill;
pub const nodeLineweight = writer2d.nodeLineweight;
pub const nodePen = writer2d.nodePen;
pub const polylineSpanSpline = writer2d.polylineSpanSpline;
pub const penAt = writer2d.penAt;
pub const penIndex = writer2d.penIndex;
pub const planeFrameAt = writer2d.planeFrameAt;
pub const polygonQuad = writer2d.polygonQuad;
pub const polylineArcs = writer2d.polylineArcs;
pub const polylineClosed = writer2d.polylineClosed;
pub const prismFaces = writer2d.prismFaces;
pub const prismFromLattice = writer2d.prismFromLattice;
pub const sweepLatticeCells = writer2d.sweepLatticeCells;
pub const rawLineweight = writer2d.rawLineweight;
pub const readCsg = writer2d.readCsg;
pub const readCsgWire = writer2d.readCsgWire;
pub const readMultiPrism = writer2d.readMultiPrism;
pub const readPrism = writer2d.readPrism;
pub const readWireSections = writer2d.readWireSections;
pub const sabBand = writer2d.sabBand;
pub const sabCornerAt = writer2d.sabCornerAt;
pub const sabKnotsDeclined = writer2d.sabKnotsDeclined;
pub const sabLoop = writer2d.sabLoop;
pub const sabMove = writer2d.sabMove;
pub const sabSeamBody = writer2d.sabSeamBody;
pub const sabTrimmedPatch = writer2d.sabTrimmedPatch;
pub const sab_corner_uv = writer2d.sab_corner_uv;
pub const sab_fitol = writer2d.sab_fitol;
pub const sab_sides = writer2d.sab_sides;
pub const scale3 = writer2d.scale3;
pub const splineHatch = writer2d.splineHatch;
pub const sub3 = writer2d.sub3;
pub const sweepFrame = writer2d.sweepFrame;
pub const text_ascent_default = writer2d.text_ascent_default;
pub const text_styles = writer2d.text_styles;
pub const unit3 = writer2d.unit3;
pub const unstroked = writer2d.unstroked;
pub const unstrokedLine = writer2d.unstrokedLine;
pub const weightless = writer2d.weightless;
pub const white_pattern_fill = writer2d.white_pattern_fill;
pub const utf8Prefix = writer2d.utf8Prefix;
pub const vertexByte = writer2d.vertexByte;
pub const verticesInHeaderBox = writer2d.verticesInHeaderBox;
pub const vt_corner = writer2d.vt_corner;
pub const vt_cubic = writer2d.vt_cubic;
pub const vt_bezier = writer2d.vt_bezier;
pub const vt_radius = writer2d.vt_radius;
pub const writeClasses = writer2d.writeClasses;
pub const writeEndMarkers = writer2d.writeEndMarkers;
pub const writePen = writer2d.writePen;
pub const writeSab = writer2d.writeSab;
pub const writeSabBody = writer2d.writeSabBody;
pub const writeSabSurface = writer2d.writeSabSurface;
pub const writeStyle = writer2d.writeStyle;
pub const xt_f = writer2d.xt_f;
pub const xt_t = writer2d.xt_t;
pub const zeroLine = writer2d.zeroLine;
pub const BSurfBudget = placement.BSurfBudget;
pub const BlockDef = placement.BlockDef;
pub const CensusCause = placement.CensusCause;
pub const CensusRefs = placement.CensusRefs;
pub const DefWalk = placement.DefWalk;
pub const FullPlacement = placement.FullPlacement;
pub const M3dDef = placement.M3dDef;
pub const NameEntry = placement.NameEntry;
pub const NameTable = placement.NameTable;
pub const Placement = placement.Placement;
pub const SolidRecord = placement.SolidRecord;
pub const XtSabBodies = placement.XtSabBodies;
pub const XtSabRead = placement.XtSabRead;
pub const Z = placement.Z;
pub const arbitraryAxis = placement.arbitraryAxis;
pub const boundary_rep_node = placement.boundary_rep_node;
pub const bsurfBudgetDiag = placement.bsurfBudgetDiag;
pub const bsurfLimit = placement.bsurfLimit;
pub const bsurf_document_points = placement.bsurf_document_points;
pub const bsurf_mesh_tol = placement.bsurf_mesh_tol;
pub const bsurf_owner_points = placement.bsurf_owner_points;
pub const census3d = placement.census3d;
pub const censusOuter = placement.censusOuter;
pub const censusPlace = placement.censusPlace;
pub const censusReport = placement.censusReport;
pub const census_causes = placement.census_causes;
pub const census_schema = placement.census_schema;
pub const cmdSolid = placement.cmdSolid;
pub const complete3d = placement.complete3d;
pub const csgCurved = placement.csgCurved;
pub const csgXt = placement.csgXt;
pub const csgXtAt = placement.csgXtAt;
pub const csg_tree_node = placement.csg_tree_node;
pub const curved_facets_detail = placement.curved_facets_detail;
pub const curved_max_points = placement.curved_max_points;
pub const decompose = placement.decompose;
pub const decomposeFull = placement.decomposeFull;
pub const det3 = placement.det3;
pub const emit3dSolidPen = placement.emit3dSolidPen;
pub const emitBlockCurve = placement.emitBlockCurve;
pub const emitBlockHatch = placement.emitBlockHatch;
pub const blockGradient = placement.blockGradient;
pub const emitBlockMask = placement.emitBlockMask;
pub const emitBlockRoundedRect = placement.emitBlockRoundedRect;
pub const emitLwPolyline = placement.emitLwPolyline;
pub const emitMask = placement.emitMask;
pub const emitModelFills = placement.emitModelFills;
pub const emitPolyline = placement.emitPolyline;
pub const emitRoundedRect = placement.emitRoundedRect;
pub const emitWhiteHoles = placement.emitWhiteHoles;
pub const extrude_node = placement.extrude_node;
pub const groupPlanName = placement.groupPlanName;
pub const headerExtents = placement.headerExtents;
pub const insertCycle = placement.insertCycle;
pub const instancePlacement = placement.instancePlacement;
pub const layer_link_node = placement.layer_link_node;
pub const linetype_gen = placement.linetype_gen;
pub const matchSolidPen = placement.matchSolidPen;
pub const mesh_document_entries = placement.mesh_document_entries;
pub const mesh_polyface_tol = placement.mesh_polyface_tol;
pub const acis_off_face_tol = placement.acis_off_face_tol;
pub const model_world = placement.model_world;
pub const nurbs_flat_tol = placement.nurbs_flat_tol;
pub const onLine = placement.onLine;
pub const parametric_node = placement.parametric_node;
pub const parseNameTable = placement.parseNameTable;
pub const pcurveEnd = placement.pcurveEnd;
pub const placementOf = placement.placementOf;
pub const planBlockHybrid = placement.planBlockHybrid;
pub const planBlockKeepsName = placement.planBlockKeepsName;
pub const polyfaceRounding = placement.polyfaceRounding;
pub const polyface_max = placement.polyface_max;
pub const readBSurfaces = placement.readBSurfaces;
pub const readXtCurvedShells = placement.readXtCurvedShells;
pub const readXtSab = placement.readXtSab;
pub const readXtShells = placement.readXtShells;
pub const sab_fit_tol = placement.sab_fit_tol;
pub const symbolDefAddr = placement.symbolDefAddr;
pub const symbolPlacement = placement.symbolPlacement;
pub const text_node = placement.text_node;
pub const tiltedInPlan = placement.tiltedInPlan;
pub const turnedFields = placement.turnedFields;
pub const worldOccurrences = placement.worldOccurrences;
pub const worldPlacements = placement.worldPlacements;
pub const writeAcdsData = placement.writeAcdsData;
pub const writeBlocksStart = placement.writeBlocksStart;
pub const writeHeader = placement.writeHeader;
pub const writeObjects = placement.writeObjects;
pub const writePaperViewport = placement.writePaperViewport;
pub const writePolyface = placement.writePolyface;
pub const writePolyline = placement.writePolyline;
pub const writeExtrusion = placement.writeExtrusion;
pub const writeTables = placement.writeTables;
pub const xtSabReason = placement.xtSabReason;
pub const faceTol = complete_export.faceTol;
pub const Complete = complete_export.Complete;
pub const GroupBlock = complete_export.GroupBlock;
pub const LayerUcs = complete_export.LayerUcs;
pub const PlanDecline = complete_export.PlanDecline;
pub const PlanGeom = complete_export.PlanGeom;
pub const PlanMode = complete_export.PlanMode;
pub const PlanStats = complete_export.PlanStats;
pub const PluginProbe = complete_export.PluginProbe;
pub const assignPlanModes = complete_export.assignPlanModes;
pub const classRecordHidden = complete_export.classRecordHidden;
pub const classUnknownDetail = complete_export.classUnknownDetail;
pub const cmdDxf = complete_export.cmdDxf;
pub const componentGroup = complete_export.componentGroup;
pub const containerKind = complete_export.containerKind;
pub const definitionDraws3dOnly = complete_export.definitionDraws3dOnly;
pub const definitionOmits3dOnly = complete_export.definitionOmits3dOnly;
pub const emitContainerDefinition = complete_export.emitContainerDefinition;
pub const emitDefinition = complete_export.emitDefinition;
pub const emitPluginDefinition = complete_export.emitPluginDefinition;
pub const fillPattern = complete_export.fillPattern;
pub const freeHoles = complete_export.freeHoles;
pub const groupChain = complete_export.groupChain;
pub const groupPlaceholder = complete_export.groupPlaceholder;
pub const group_mark = complete_export.group_mark;
pub const hasHoles = complete_export.hasHoles;
pub const hatchDefOf = complete_export.hatchDefOf;
pub const hatchLevel = complete_export.hatchLevel;
pub const hatchLevelCount = complete_export.hatchLevelCount;
pub const hatchPageUnits = complete_export.hatchPageUnits;
pub const hatch_def_node = complete_export.hatch_def_node;
pub const holeContour = complete_export.holeContour;
pub const holeOutlines = complete_export.holeOutlines;
pub const OwnedPolygons = complete_export.OwnedPolygons;
pub const instanceTarget = complete_export.instanceTarget;
pub const keepsPlan = complete_export.keepsPlan;
pub const nameGroups = complete_export.nameGroups;
pub const pluginDraws2d = complete_export.pluginDraws2d;
pub const pluginKey = complete_export.pluginKey;
pub const pluginOmitsInstances3dOnly = complete_export.pluginOmitsInstances3dOnly;
pub const projectExtrusion = complete_export.projectExtrusion;
pub const projectQPoly = complete_export.projectQPoly;
pub const solidFill = complete_export.solidFill;
pub const testArcNode = complete_export.testArcNode;
pub const test_ref908 = complete_export.test_ref908;
pub const test_square = complete_export.test_square;
pub const topPlanLayer = complete_export.topPlanLayer;
pub const topPlanView = complete_export.topPlanView;
pub const treeClassify = complete_export.treeClassify;
pub const treeEdge = complete_export.treeEdge;
pub const write3dFace = complete_export.write3dFace;
pub const AttribStats = record_attrs.AttribStats;
pub const DimEnds = record_attrs.DimEnds;
pub const DimText = record_attrs.DimText;
pub const Formats = record_attrs.Formats;
pub const RecordField = record_attrs.RecordField;
pub const RecordFormat = record_attrs.RecordFormat;
pub const angularDimension = record_attrs.angularDimension;
pub const arialWidth = record_attrs.arialWidth;
pub const attribAnchor = record_attrs.attribAnchor;
pub const attribOcsPoint = record_attrs.attribOcsPoint;
pub const attrib_height_mm = record_attrs.attrib_height_mm;
pub const attributeRecords = record_attrs.attributeRecords;
pub const blockAttdefs = record_attrs.blockAttdefs;
pub const blockName = record_attrs.blockName;
pub const calloutLeader = record_attrs.calloutLeader;
pub const dimensionEnds = record_attrs.dimensionEnds;
pub const dimensionKind = record_attrs.dimensionKind;
pub const dimensionLine = record_attrs.dimensionLine;
pub const dimensionMarker = record_attrs.dimensionMarker;
pub const dimensionText = record_attrs.dimensionText;
pub const ensureContainerBlock = record_attrs.ensureContainerBlock;
pub const ensurePluginBlock = record_attrs.ensurePluginBlock;
pub const groupOwnsRecords = record_attrs.groupOwnsRecords;
pub const linkedLayer = record_attrs.linkedLayer;
pub const parseRecordFormats = record_attrs.parseRecordFormats;
pub const planBlockName = record_attrs.planBlockName;
pub const radialEnds = record_attrs.radialEnds;
pub const rewriteShift = record_attrs.rewriteShift;
pub const sameCoord = record_attrs.sameCoord;
pub const suffixBlockName = record_attrs.suffixBlockName;
pub const threeDName = record_attrs.threeDName;
pub const typeNameBlock = record_attrs.typeNameBlock;
pub const utf16ToUtf8 = record_attrs.utf16ToUtf8;
pub const viewBlockName = record_attrs.viewBlockName;
pub const writeAngularMarkers = record_attrs.writeAngularMarkers;
pub const writeAngularArc = record_attrs.writeAngularArc;
pub const arcBbox = writer2d.arcBbox;
pub const writeAttribs = record_attrs.writeAttribs;
pub const writeBlockDef = record_attrs.writeBlockDef;
pub const writeBlockEnd = record_attrs.writeBlockEnd;
pub const writeBlockHeader = record_attrs.writeBlockHeader;
pub const writeDefpoints = record_attrs.writeDefpoints;
pub const writeDimension = record_attrs.writeDimension;
pub const writeDimensionMarkers = record_attrs.writeDimensionMarkers;
pub const writeInsertFull = record_attrs.writeInsertFull;
pub const writeInsertPlaced = record_attrs.writeInsertPlaced;
pub const writeMarkerBody = record_attrs.writeMarkerBody;
pub const classPen = writer2d.classPen;
pub const emitNodeWipeout = writer2d.emitNodeWipeout;
pub const setLineType = writer2d.setLineType;
pub const ltOr = writer2d.ltOr;
pub const LineType = writer2d.LineType;
pub const LineTypes = writer2d.LineTypes;
pub const decodeDashStyle = writer2d.decodeDashStyle;
pub const classLineType = writer2d.classLineType;
pub const layer_name_chars = writer2d.layer_name_chars;
pub const filled_arrow_length = record_attrs.filled_arrow_length;
pub const arrowScale = record_attrs.arrowScale;
pub const writeOriginInsert = record_attrs.writeOriginInsert;
pub const writePluginInsert = record_attrs.writePluginInsert;
pub const writeSeqend = record_attrs.writeSeqend;
pub const writeSymbolInsert = record_attrs.writeSymbolInsert;
pub const writtenPlacement = record_attrs.writtenPlacement;
pub const Decoded = vwx_container.Decoded;
pub const Header = vwx_container.Header;
pub const bodyStart = vwx_container.bodyStart;
pub const knownFormat = vwx_container.knownFormat;
pub const NODE_MAGIC = vwx_container.NODE_MAGIC;
pub const NodeLayout = vwx_container.NodeLayout;
pub const SnappyStats = vwx_container.SnappyStats;
pub const Sub = vwx_container.Sub;
pub const chainBreak = vwx_container.chainBreak;
pub const cmdDecode = vwx_container.cmdDecode;
pub const cmdVisible = vwx_container.cmdVisible;
pub const covered = vwx_container.covered;
pub const decodeChain = vwx_container.decodeChain;
pub const decodeUtf16Ascii = vwx_container.decodeUtf16Ascii;
pub const findAll = vwx_container.findAll;
pub const findDoubleRuns = vwx_container.findDoubleRuns;
pub const findLayerName = vwx_container.findLayerName;
pub const findVersionToken = vwx_container.findVersionToken;
pub const layerZAt = vwx_container.layerZAt;
pub const layerHidden = vwx_container.layerHidden;
pub const pascalLayerUnknownVisibility = vwx_container.pascalLayerUnknownVisibility;
pub const layer_hidden_at = vwx_container.layer_hidden_at;
pub const layer_kind_before_name = vwx_container.layer_kind_before_name;
pub const layer_name_offsets = vwx_container.layer_name_offsets;
pub const layerScale = vwx_container.layerScale;
pub const layer_z_before_name = vwx_container.layer_z_before_name;
pub const min_node_size = vwx_container.min_node_size;
pub const normaliseLayout = vwx_container.normaliseLayout;
pub const rawNodes = vwx_container.rawNodes;
pub const vw2008_header = vwx_container.vw2008_header;
pub const vw2008_unread = vwx_container.vw2008_unread;
pub const vw2008_unread_list = vwx_container.vw2008_unread_list;
pub const readBuild = vwx_container.readBuild;
pub const readDouble = vwx_container.readDouble;
pub const readU32 = vwx_container.readU32;
pub const scan = vwx_container.scan;
pub const Tree = node_tree.Tree;
pub const drawnDefinitionGroup = node_tree.drawnDefinitionGroup;
pub const graphicOwners = node_tree.graphicOwners;
pub const hideClasses = node_tree.hideClasses;
pub const isGraphic = node_tree.isGraphic;
pub const isPrGroup = node_tree.isPrGroup;
pub const isWallGroupProduct = node_tree.isWallGroupProduct;
pub const layerNested = node_tree.layerNested;
pub const onWorkingPlane = node_tree.onWorkingPlane;
pub const parseTree = node_tree.parseTree;
pub const max_tree_depth = node_tree.max_depth;
pub const roofBoxRepeat = node_tree.roofBoxRepeat;
pub const solidGroup = node_tree.solidGroup;
pub const treeDeinit = node_tree.treeDeinit;
pub const underWall = node_tree.underWall;
pub const wallArcOutline = node_tree.wallArcOutline;
pub const wallHasGroupProducts = node_tree.wallHasGroupProducts;
pub const wallInlineRepeat = node_tree.wallInlineRepeat;
pub const wallLineWrapper = node_tree.wallLineWrapper;
pub const wallMask = node_tree.wallMask;
pub const wallOutline = node_tree.wallOutline;
pub const wallPatternHatch = node_tree.wallPatternHatch;
pub const wallComponent = node_tree.wallComponent;
pub const WallPiece = node_tree.WallPiece;
pub const wallPatternSolid = node_tree.wallPatternSolid;
pub const wallWeightless = node_tree.wallWeightless;
pub const SolidHead = solid_inspect.SolidHead;
pub const SolidOutcome = solid_inspect.SolidOutcome;
pub const SolidQuery = solid_inspect.SolidQuery;
pub const max_solid_chain = solid_inspect.max_solid_chain;
pub const max_solid_list = solid_inspect.max_solid_list;
pub const max_solid_selectors = solid_inspect.max_solid_selectors;
pub const parseSolidQuery = solid_inspect.parseSolidQuery;
pub const solidChain = solid_inspect.solidChain;
pub const solidReport = solid_inspect.solidReport;
pub const solidSelect = solid_inspect.solidSelect;
pub const cmdInfo = commands.cmdInfo;
pub const cmdMedia = commands.cmdMedia;
pub const cmdPoints = commands.cmdPoints;
pub const cmdSections = commands.cmdSections;
pub const cmdStrings = commands.cmdStrings;
pub const SolidFixture = dxf_read.SolidFixture;
pub const TestBody = dxf_read.TestBody;
pub const TestCensus = dxf_read.TestCensus;
pub const TestComplete = dxf_read.TestComplete;
pub const TestDrain = dxf_read.TestDrain;
pub const TestKid = dxf_read.TestKid;
pub const TestM3d = dxf_read.TestM3d;
pub const TestRecords = dxf_read.TestRecords;
pub const TestStream = dxf_read.TestStream;
pub const TestWalk = dxf_read.TestWalk;
pub const TestWire = dxf_read.TestWire;
pub const archiveLayer = dxf_read.archiveLayer;
pub const cmdDxfTools = dxf_read.cmdDxfTools;
pub const deficitPath = dxf_read.deficitPath;
pub const dropHiddenLayers = dxf_read.dropHiddenLayers;
pub const field = dxf_read.field;
pub const hexSha = dxf_read.hexSha;
pub const loadDeficits = dxf_read.loadDeficits;
pub const objectLocus = dxf_read.objectLocus;
pub const runAudit = dxf_read.runAudit;
pub const solid_test_head = dxf_read.solid_test_head;
pub const testArc = dxf_read.testArc;
pub const testArchiveCensus = dxf_read.testArchiveCensus;
pub const testBodyWalk = dxf_read.testBodyWalk;
pub const testCompleteClass = dxf_read.testCompleteClass;
pub const testCompleteDiag = dxf_read.testCompleteDiag;
pub const testCompleteInst = dxf_read.testCompleteInst;
pub const testCompleteLine = dxf_read.testCompleteLine;
pub const testCoords = dxf_read.testCoords;
pub const testCsgNode = dxf_read.testCsgNode;
pub const testCurvedStream = dxf_read.testCurvedStream;
pub const testCylinder = dxf_read.testCylinder;
pub const testDxfPoint = dxf_read.testDxfPoint;
pub const testEmitDefs = dxf_read.testEmitDefs;
pub const testExportDefs = dxf_read.testExportDefs;
pub const testF64s = dxf_read.testF64s;
pub const testFilledPolygon = dxf_read.testFilledPolygon;
pub const testFreeTree = dxf_read.testFreeTree;
pub const testFromNormal = dxf_read.testFromNormal;
pub const testGroup = dxf_read.testGroup;
pub const testHalfCylinder = dxf_read.testHalfCylinder;
pub const testInstanceDefs = dxf_read.testInstanceDefs;
pub const testMul = dxf_read.testMul;
pub const testMultiPrism = dxf_read.testMultiPrism;
pub const testOccurrencesAlloc = dxf_read.testOccurrencesAlloc;
pub const testPatternPlugin = dxf_read.testPatternPlugin;
pub const testPatternPluginStyled = dxf_read.testPatternPluginStyled;
pub const testPlace = dxf_read.testPlace;
pub const testPlanDef = dxf_read.testPlanDef;
pub const testPlanarGroupStream = dxf_read.testPlanarGroupStream;
pub const testRbox = dxf_read.testRbox;
pub const testReadCurved = dxf_read.testReadCurved;
pub const testRepeatedNode = dxf_read.testRepeatedNode;
pub const testRingLoop = dxf_read.testRingLoop;
pub const testRot = dxf_read.testRot;
pub const testSabBox = dxf_read.testSabBox;
pub const testSabSurfaceAt = dxf_read.testSabSurfaceAt;
pub const testSolidRow = dxf_read.testSolidRow;
pub const testSplineAt = dxf_read.testSplineAt;
pub const testStr = dxf_read.testStr;
pub const testTrimmedFlat = dxf_read.testTrimmedFlat;
pub const testTwoCubes = dxf_read.testTwoCubes;
pub const testWireDef = dxf_read.testWireDef;
pub const testWireNode = dxf_read.testWireNode;
pub const testWorldAlloc = dxf_read.testWorldAlloc;
pub const testXt = dxf_read.testXt;
pub const testXtSab = dxf_read.testXtSab;
pub const test_box = dxf_read.test_box;
pub const test_identity = dxf_read.test_identity;
pub const test_iso = dxf_read.test_iso;
pub const test_mesh_quad = dxf_read.test_mesh_quad;
pub const test_mesh_quad_faces = dxf_read.test_mesh_quad_faces;
pub const test_plate = dxf_read.test_plate;
pub const test_rosetta_hatch = dxf_read.test_rosetta_hatch;
pub const test_slot = dxf_read.test_slot;
pub const test_tri = dxf_read.test_tri;
pub const test_unit2 = dxf_read.test_unit2;
pub const test_wire = dxf_read.test_wire;
pub const unitRows = dxf_read.unitRows;
pub const writeReportOut = dxf_read.writeReportOut;
pub const class_visibility = @import("class_visibility.zig");
pub const export_report = @import("export_report.zig");
pub const mesh = @import("mesh.zig");
pub const nurbs_nodes = @import("nurbs_nodes.zig");
pub const unsup_nodes = @import("unsupported_nodes.zig");
pub const Io = std.Io;
pub const Dir = Io.Dir;
pub const Allocator = std.mem.Allocator;
pub const ArrayList = std.ArrayList;

/// The release version. It equals `.version` in build.zig.zon, which a test checks.
pub const version = "0.4.0";

const short_usage =
    \\vwx-export — Vectorworks (.vwx) inspector and DXF exporter
    \\
    \\usage: vwx-export <command> <file.vwx> [args]
    \\       vwx-export <command> --help   the command's arguments, output and exit status
    \\       vwx-export --version          print the version
    \\
    \\commands:
    \\  info     <file>               header fields + content inventory
    \\  strings  <file>               dump document strings (UTF-16 + ASCII)
    \\  media    <file> <outdir>      extract embedded PNG resources
    \\  points   <file> <out.obj>     extract embedded 3D double arrays as OBJ
    \\  dxf      <file> <out.dxf>     write the document as DXF (AC1032, AutoCAD 2018)
    \\  sections <file>               container envelope, records, fields, coverage
    \\  decode   <file>               decode the body: Snappy chain, trees, nodes
    \\  visible  <file>               drawable nodes on design layers
    \\  solid    <file>               read-only solid owner report or placement census
    \\  audit    <ours.dxf|file.vwx>  counts, blocks, colours, lineweights and digests of a DXF
    \\  diff     <ours.dxf> <ref.dxf> what a viewer sees in ours against the reference
    \\  digests  <file.dxf>           a digest of the geometry and a check of its SOLIDs
    \\
    \\exit status: 0 the whole input was read, 1 the command could not run, 2 the input is
    \\incomplete (`vwx-export <command> --help` gives the detail).
    \\
;

/// The text after each `vwx-export <command> --help`: exit status and timings.
const help_footer =
    \\
    \\exit status, the same for every command:
    \\  0  the command read the whole input. The objects that `dxf` leaves out or
    \\     approximates are rows on stderr and do not change the status.
    \\  1  the command could not run: bad arguments, an unreadable path, a file too
    \\     small to be a document, or a document the command cannot handle.
    \\  2  the input is incomplete. The file is not the length its header declares
    \\     at 0x54, or, for `decode` and `dxf`, the Snappy chain does not reach the
    \\     end of the file, the node chain does not end at the end of the body, or
    \\     the node lists do not open and close in pairs; or, for `dxf`, a node names
    \\     an address that its own owner chain holds.
    \\     The output that was written stays on disk and is partial.
    \\`info`, `sections`, `strings`, `media` and `points` do not decode the body, so
    \\for them only the length decides 2. A file below 0x58 bytes exits 1 from `info`,
    \\`decode`, `points` and `dxf`. `strings` and `media` exit 0 on it, and
    \\`sections` exits 0 on it from 24 bytes.
    \\A command that runs to its end prints a `timings` block on stderr; `--help`,
    \\a usage error and an error that stops the command before its end print none.
    \\
;

const help_info =
    \\usage: vwx-export info <file>            header fields + content inventory
    \\
++ help_footer;

const help_strings =
    \\usage: vwx-export strings <file>            dump document strings (UTF-16 + ASCII)
    \\
++ help_footer;

const help_media =
    \\usage: vwx-export media <file> <outdir>   extract embedded PNG resources
    \\
++ help_footer;

const help_points =
    \\usage: vwx-export points <file> <out.obj>  extract embedded 3D double arrays as OBJ
    \\
    \\options for `points`:
    \\  --all          also emit unit-scale arrays (normals / uv, usually noise)
    \\  --no-lines     emit vertices only, no connecting line strips
    \\  --min-run=N    minimum run of consecutive doubles to consider (default 64)
    \\  --max-extent=N reject runs with a larger bounding box (default 20000)
    \\  --max-step=N   reject runs whose points are mostly further apart (default 5)
    \\
++ help_footer;

const help_dxf =
    \\usage: vwx-export dxf <file> <out.dxf> [--match-vectorworks] [--omit-hidden-classes]
    \\           [--hide-class=NAME]... [--hide-class-ref=N]... [--classes-as-layers]
    \\           [--no-spline-solids] [--vw-<option>=<value>]...
    \\                             write every design layer, symbol and plug-in it reaches
    \\                             as DXF (AC1032, AutoCAD 2018): 2D entities,
    \\                             3DSOLIDs, meshes and INSERTs with their full 3D
    \\                             transform (docs/DXF.md).
    \\                             stderr holds one vwx-export/1 JSON row per 3D object
    \\                             written approximated, omitted or not reached, per
    \\                             unmapped graphic node and per diagnostic, then one
    \\                             parts row per graphic node and scope with the number
    \\                             of its entities in that scope, then a summary row that
    \\                             counts every 3D object. The stdout
    \\                             line counts entities (model-space records without an
    \\                             INSERT and its sub-records), inserts (model-space
    \\                             INSERTs) and blocks (BLOCK records besides the model and
    \\                             paper space blocks).
    \\                             The objects of hidden classes and hidden design layers
    \\                             go on layer '<layer> (hidden)', which is off.
    \\                             --match-vectorworks leaves them out, as Vectorworks
    \\                             does. --omit-hidden-classes leaves out the objects of
    \\                             each class the document saves as hidden.
    \\                             --hide-class and --hide-class-ref leave out the objects
    \\                             of a class, by name or by class ref, with or without
    \\                             --match-vectorworks.
    \\                             --classes-as-layers writes each entity on the layer
    \\                             named by its class. With --match-vectorworks it
    \\                             writes the objects of a hidden class on the layer of
    \\                             that class, which is frozen.
    \\                             Curved solids, and NURBS surfaces untrimmed or trimmed
    \\                             to their full rectangle, are 3DSOLIDs on exact spline
    \\                             faces. A body the spline writer declines is faceted,
    \\                             with its reason in stderr.
    \\                             --no-spline-solids writes every curved solid faceted.
    \\                             --vw-<option>=<value> names one option of the
    \\                             Vectorworks export dialog, with --match-vectorworks.
    \\                             Each takes the one value the export writes:
    \\                             layers-from=layers invisible-classes=1
    \\                             merge-same-name-classes=0 rescale-layers=0 fills=1
    \\                             tile-fills=1 image-fills=1 images=1 image-files=1
    \\                             hatches=1 hatch-files=1 fill-layers=0
    \\                             linetype-blocks=1 colors=true weight-colors=0
    \\                             selected=0 flatten=0 data-viz=0 vp-visibility=0
    \\                             spline-arcs=0 mapped-font=0 sia-dims=1 sia-text=1
    \\                             acis=1 triangulate-fills=1 decompose-3d=0
    \\                             group-blocks=0 records=1 linked-text-only=0
    \\                             decompose-plugins=0 version=2018
    \\                             export=visible-design georef=0 viewports-model=0.
    \\                             layers-from=layers is what the export writes; the
    \\                             dialog shows classes. invisible-classes=1 is
    \\                             <InvisibleClassesAre>1 of
    \\                             Vectorworks 2027/Settings/DWG_DXF/Export/Default.xml
    \\                             (installer) and of the user Default.xml. It has effect
    \\                             only with layers-from=classes, where it writes the
    \\                             objects of hidden classes on their class layer,
    \\                             frozen. The dialog disables it with layers-from=layers,
    \\                             so invisible-classes=0 gives the same output.
    \\                             Five other values work. fills=0 writes no WIPEOUT and
    \\                             no HATCH. records=0 writes no ATTRIB. acis=0, with or
    \\                             without --match-vectorworks, writes every curved solid
    \\                             faceted and each face of a faceted solid as a 3DFACE.
    \\                             export=current-layer: with a sheet layer active at
    \\                             save, $EXTMIN and $EXTMAX are that sheet's page.
    \\                             export=all-design writes every design layer, saved-hidden
    \\                             design layers included, as a visible DXF layer.
    \\                             export=current-layer and export=all-design cannot be
    \\                             used together.
    \\                             Viewports, plug-ins and worksheets stay as saved
    \\
    \\`dxf` output is an AutoCAD AC1032 (2018) DXF, in the document's own unit, on
    \\one layer per design layer of the document. docs/DXF.md lists the entity types
    \\it writes and the layer rules. Convert it to DWG, AutoCAD's native format, with
    \\LibreDWG (https://www.gnu.org/software/libredwg/):
    \\  dxf2dwg -y -o out.dwg out.dxf
    \\
    \\AC1032 rather than R12 is a measured requirement, not a preference: LibreDWG's
    \\importer writes a DWG its own reader cannot open from an R12 input, and a correct
    \\one from this dialect.
    \\
    \\options for `dxf`:
    \\  --unit=U       write in U instead of the document's own unit. Accepts mm,
    \\                 cm, m, in, ft. Rarely needed: the header carries the
    \\                 document's unit (unitsPerInch and a name, at 0x1ac), and
    \\                 that is the default. The DWG export unit is a separate
    \\                 export option the file does not record - a document in
    \\                 millimetres can have its reference in centimetres - so
    \\                 the flag exists for when the two differ. $INSUNITS is
    \\                 written from whichever is used, so the header always
    \\                 matches the coordinates.
    \\  --text-ascent=R  the text ascent as a fraction of the text size; it places
    \\                 each text's insertion point. The default, 0.900, fits the
    \\                 DXF of Vectorworks 2027; some documents fit 0.905.
    \\  --spline-solids  the default: writes curved solids as 3DSOLIDs on spline faces again
    \\                 after --no-spline-solids.
    \\
++ help_footer;

const help_sections =
    \\usage: vwx-export sections <file>            container envelope, records, fields, coverage
    \\
    \\`sections` reports offsets and sizes the container states about itself, plus
    \\every bitmap attribute field located by template, and it prints the number of
    \\bytes it could NOT classify. Use `--list` to list the fields.
    \\
++ help_footer;

const help_decode =
    \\usage: vwx-export decode <file>            decode the body: Snappy chain, trees, nodes
    \\
    \\`decode` decodes the document body and reports what it can prove about it. From
    \\`preamble + record 1` to EOF the body is a chain of u32-prefixed raw Snappy
    \\blocks; raw Snappy has no magic bytes, so a magic scan cannot find it
    \\(docs/format/container.md). Older and smaller documents instead keep
    \\the body uncompressed, which is detected by the `a4 2c 79 05` marker at
    \\body+8. Either way it then walks the body as a chain of nodes, each starting
    \\with a u32 size covering itself, and reads the layer (td31) records that
    \\carry the layer name (in a 2026 or 2027 document its u32 length at +674 and
    \\its characters from +678; docs/format/layers-classes.md) and the sheet title
    \\after it. It also walks
    \\the stream as serialized groups: a u16 group id and a u32 size, then a u32
    \\length and the bytes of each value, a `u32 0` terminator, then nested
    \\groups. A tree is only counted when it consumes exactly its declared size.
    \\Use `--list` to list the layers and the first trees, or `--dump=<out>` to write
    \\the decoded node stream to a file. The dump is what makes the exporter
    \\diagnosable: attribution questions are questions about offsets in that stream.
    \\
++ help_footer;

const help_visible =
    \\usage: vwx-export visible <file> [--count]  drawable nodes on design layers; --count prints the number
    \\
++ help_footer;

const help_solid =
    \\usage: vwx-export solid <file> [--at=OFF]... [--ref=N]... [--td=24|84]... [--limit=N]
    \\           [--schema=vwx-census/1]
    \\                             read-only solid owner report, JSON Lines, schema vwx-solid/1,
    \\                             or the placement census of the selected outer owners
    \\
    \\`solid` runs the export's own tree and decoders (`parseTree`, `readPrism`, `readCsg`,
    \\`csgDirectory`, `readCsgWire`) on selected nodes and writes nothing to disk.
    \\  --at=OFF      the node that starts at OFF, decimal or 0x hex, in the decoded
    \\                stream that `decode --dump` writes
    \\  --ref=N       every node whose u16 at +0x1a is N
    \\  --td=24|84    every extrusion (24) or every CSG tree (84): a constructive
    \\                solid geometry tree
    \\  --limit=N     at most N owner rows, 1 to 100000 (default 100000)
    \\  --schema=S    vwx-solid/1 (default) or vwx-census/1, once
    \\Selectors repeat, up to 64. Rows are one JSON object per line, in this order:
    \\  header   schema, version, file_bytes, file_sha256, stream_bytes, stream_sha256,
    \\           offset_domain, nodes, decode_complete, chain_break, limit, unit_scale
    \\  missing  one per --at or --ref that matches no node: selector, value, reason, and
    \\           for --at the node whose bytes hold the offset (containing)
    \\  owner    one per selected node, ascending offset: index, offset, td, size, ref,
    \\           owner_addr (the +0x26 saved address, not a stream offset), parent_td,
    \\           chain (containment ancestors, nearest first) and chain_end
    \\           (root|limit|fault), context (nearest layer, definition, plug-in or wall)
    \\           and context_offset, layer {offset, name, kind_byte, kind, nested},
    \\           definition {offset, ref, name, instance_refs}, under_wall, group_chain,
    \\           lattices {items, count} of td42 children, composites (td114 children),
    \\           csg_result {offset, size, directory, sections [{id, offset, end}],
    \\           ids_above_19, trailer}, decoder (prism|csg|null), result
    \\           (ok|declined|not_solid), reason, shells, vertices, and for td84 wire
    \\           {result, reason, points, edges, lines} from readCsgWire
    \\  summary  selected, rows, truncated, missing, by_td, by_context, prism and csg
    \\           result counts, shells, not_solid
    \\Every offset is a stream offset. `reason` is the decoder's own enum tag. The rows are
    \\decoder evidence: whether `dxf` writes a node also depends on the layer walk, and
    \\whether Vectorworks draws it depends on placement and visibility, which `solid` does
    \\not read. Exit 1 when a selector matches no node, after all rows are written.
    \\
    \\`solid --schema=vwx-census/1` counts the design-layer placements of each outer owner of
    \\the selected nodes. An outer owner is a node of type 24, 25, 34, 38, 40, 84, 95, 111 or
    \\113 with no such ancestor. --td also takes these types here. A selected operand or
    \\profile counts once, as its outer owner. An owner on a design layer counts 1. An owner in
    \\a symbol definition counts every route of instances from a design layer to it, through
    \\nested definitions. An owner on a sheet layer, and an owner in a definition that a design
    \\layer never reaches, counts 0. The counts are potential placements, and Vectorworks
    \\visibility is unknown.
    \\  header   schema, version, file_bytes, file_sha256, stream_bytes, stream_sha256,
    \\           offset_domain, nodes, decode_complete, chain_break, limit, native ("unknown")
    \\  document reference_list {offset, entries}, definitions, addressed_definitions,
    \\           reached_definitions, instances, resolved, name_only, unresolved,
    \\           target_disagreements, malformed, definitions_by_status
    \\  missing  as above
    \\  owner    one per outer owner, ascending offset: index, offset, td, solid, selected
    \\           {count, offsets}, place (design_layer|sheet_layer|other_layer|definition|
    \\           none|fault), place_offset, layer {offset, name}, definition {offset, ref,
    \\           name, draws_3d_only}, category, status, instances, eligible,
    \\           policy_suppressed {unaddressed, wall_body, component_group, hybrid_plugin,
    \\           hybrid_definition}, native ("unknown")
    \\  summary  selected, owners, rows, truncated, missing, by_category {owners, ok,
    \\           instances, eligible, policy_suppressed} over owners with status ok, by_status
    \\`instances` is eligible plus policy_suppressed. `eligible` counts the routes that pass
    \\every export policy in policy_suppressed. A status other than ok (saturated above
    \\2^64 - 1, missing_ref, cycle, malformed) writes the three counts as null. Exit 1 also
    \\when the stream has no reference list (td33).
    \\
++ help_footer;

const help_audit =
    \\usage: vwx-export audit <ours.dxf|file.vwx> [--ref=<ref.dxf>] [--check] [--json] [--only=lw]
    \\                             counts, blocks, colours, lineweights, attributes, arcs,
    \\                             extents and digests of one DXF in one pass
    \\
++ help_footer;

const help_diff =
    \\usage: vwx-export diff <ours.dxf> <ref.dxf> [--check] [--deficit=<file>]
    \\                             what a viewer sees in ours against the reference: entities
    \\                             per type and layer, and artifacts (outside the extent,
    \\                             degenerate, families or layers the reference lacks)
    \\
++ help_footer;

const help_digests =
    \\usage: vwx-export digests <file.dxf> [--geom|--solid] [--rows=ours|ref]
    \\                             a short deterministic digest of the geometry, then a check
    \\                             of the SOLID entities (self-crossing ones fail); --rows
    \\                             prints the rows `audit` digests for that side
    \\
++ help_footer;

/// The help of a known command (`knownCommand`).
fn commandHelp(cmd: []const u8) []const u8 {
    inline for (.{ "info", "strings", "media", "points", "dxf", "sections", "decode", "visible", "solid", "audit", "diff", "digests" }) |c| {
        if (std.mem.eql(u8, cmd, c)) return @field(@This(), "help_" ++ c);
    }
    return short_usage;
}

pub fn main(init: std.process.Init) !void {
    run(init) catch |err| {
        var buf: [512]u8 = undefined;
        var dbuf: [512]u8 = undefined;
        // A few failures need saying in words rather than as an error-set name,
        // because for these the caller's next question is "what does that mean about
        // my file?". Everything else falls through to the bare name.
        const msg = std.fmt.bufPrint(&buf, "vwx-export: error: {s}\n", .{describe(err, failed_path, &dbuf)}) catch "vwx-export: error\n";
        Io.File.stderr().writeStreamingAll(init.io, msg) catch {};
        std.process.exit(exitStatus(err));
    };
}

/// 2 when the input is incomplete: the file is not the length its header declares,
/// the body does not decode or walk to its end, its node lists do not open and
/// close in pairs, or a node's address is one its own owner chain holds. Output written before the fault
/// was found stays on disk and is partial. 2 also when a command that reads records meets the
/// Vectorworks 2008 node layout. 1 for every other failure.
fn exitStatus(err: anyerror) u8 {
    return switch (err) {
        error.LengthMismatch, error.DecodeFailed, error.NodeChainBroken, error.NodeTreeUnbalanced, error.OwnerCycle, error.Vw2008Layout => 2,
        else => 1,
    };
}

fn describe(err: anyerror, path: []const u8, buf: []u8) []const u8 {
    return switch (err) {
        error.FileNotFound => if (path.len > 0) std.fmt.bufPrint(buf, "{s}: no such file or directory", .{path}) catch "no such file or directory" else "no such file or directory",
        error.AccessDenied => if (path.len > 0) std.fmt.bufPrint(buf, "{s}: permission denied", .{path}) catch "permission denied" else "permission denied",
        error.IsDir => if (path.len > 0) std.fmt.bufPrint(buf, "{s}: is a directory", .{path}) catch "is a directory" else "is a directory",
        error.NotDir => if (path.len > 0) std.fmt.bufPrint(buf, "{s}: not a directory", .{path}) catch "not a directory" else "not a directory",
        error.FileTooSmall => "the file is shorter than the 88-byte .vwx header, so it is not a .vwx document",
        error.BodyStartPastEndOfFile => "the declared body start is past the end of the file, so this is not a .vwx document",
        error.BadUsage => "invalid arguments; see the usage above",
        error.UnknownClass => "a --hide-class name matches no class of the document, and no file was written",
        error.DecodeFailed => "the body did not decode to the end of the file",
        error.Vw2008Layout => "the document is in the node layout of Vectorworks 2008 (VW13), whose records this command does not read; decode and sections read its structure, dxf writes its layers, and no file was written",
        error.LengthMismatch => "the file is not the length its header declares, so it is truncated or has bytes appended; the output is partial",
        error.NodeChainBroken => "the node chain does not end at the end of the body, so the body is truncated or damaged; the output is partial",
        error.NodeTreeUnbalanced => "the node lists do not open and close in pairs, so the body is damaged; the output is partial",
        error.OwnerCycle => "a node's address is one that its own owner chain holds, so the body is damaged; the output is partial",
        error.NestingTooDeep => std.fmt.comptimePrint("the node lists nest deeper than {d} levels, and the deepest measured document nests 21, so the body is damaged; no file was written", .{max_tree_depth}),
        error.SolidSelectorMissing => "a --at or --ref selector matched no node; the missing rows name each one",
        else => @errorName(err),
    };
}

/// The declared length at 0x54, when the file holds a `VW` version token or a
/// `VectorWorks <n>` header of a document saved for 2022 to 2026, and is not that length.
/// Null for a file too short to hold the field: the PRONOM header stubs are 27 to 52
/// bytes. Null above 4 GiB, where a u32 cannot hold the length and no sample shows what
/// the writer stores.
const LengthFault = struct { declared: u32 };

fn lengthFault(d: []const u8) ?LengthFault {
    if (d.len < 0x58 or d.len > std.math.maxInt(u32)) return null;
    if (findVersionToken(d, 14) == null and !savedForEarlier(d)) return null;
    const declared = readU32(d, 0x54);
    if (declared == d.len) return null;
    return .{ .declared = declared };
}

/// Whether the header holds `VectorWorks <n>` at 0x0E with a number of 3 digits or more: a
/// document that Vectorworks 2027 saved for 2022 to 2026, where `<n>` is 214 to 228
/// (docs/format/versions.md). The pre-2008 `VectorWorks 9` to `11` is left out: no document
/// of that layout is measured, so what it stores at 0x54 is not known.
fn savedForEarlier(d: []const u8) bool {
    const p = "VectorWorks ";
    if (d.len < 0x0E + p.len or !std.mem.eql(u8, d[0x0E..][0..p.len], p)) return false;
    const n = d[0x0E + p.len ..];
    var i: usize = 0;
    while (i < n.len and std.ascii.isDigit(n[i])) i += 1;
    return i >= 3;
}

/// The most bytes passed to one write. macOS write(2) returns EINVAL for a count above
/// 2^31 - 1, and `Io.File.writeStreamingAll` maps it to error.Unexpected.
const write_chunk = 1 << 30;

/// Create `path` and write `data` to it in parts of at most `write_chunk` bytes.
pub fn writeFileChunked(io: Io, path: []const u8, data: []const u8) !void {
    failed_path = path;
    var file = try Dir.cwd().createFile(io, path, .{});
    defer file.close(io);
    var at: usize = 0;
    while (at < data.len) {
        const end = @min(data.len, at + write_chunk);
        try file.writeStreamingAll(io, data[at..end]);
        at = end;
    }
}

/// Refuse an output path that the export could not create, before the export runs: a directory, a path whose parent
/// directory is missing or not a directory, a new path that ends in a separator, an existing file that is not writable,
/// or a new file in a directory that is not writable. `failed_path` names the path that failed. An existing file is
/// checked on its own, so `/dev/null` passes.
pub fn checkOutputPath(dir: Dir, io: Io, path: []const u8) !void {
    failed_path = path;
    if (dir.statFile(io, path, .{})) |st| {
        if (st.kind == .directory) return error.IsDir;
        return dir.access(io, path, .{ .write = true });
    } else |err| if (err != error.FileNotFound) return err;
    // A path that ends in a separator names a directory, and creating it as a file fails.
    if (path.len > 0 and std.fs.path.isSep(path[path.len - 1])) return error.IsDir;
    const parent = std.fs.path.dirname(path) orelse ".";
    failed_path = parent;
    // Windows names a path through a file "not found", and its `access` checks only that the parent exists, so the
    // parent's kind is read here.
    if ((try dir.statFile(io, parent, .{})).kind != .directory) return error.NotDir;
    try dir.access(io, parent, .{ .write = true });
    failed_path = path;
}

/// Write `data` to `w` in parts of at most `write_chunk` bytes. A part larger than the buffer of `w`
/// goes to one write call.
pub fn writeChunked(w: *Io.Writer, data: []const u8) !void {
    var at: usize = 0;
    while (at < data.len) {
        const end = @min(data.len, at + write_chunk);
        try w.writeAll(data[at..end]);
        at = end;
    }
}

/// The buffer between the DXF writers and the output file.
const dxf_buffer_len = 256 << 10;

/// The DXF output: the file at `path` through a buffer of `dxf_buffer_len` bytes, or memory
/// when `dxf_capture` is set. `deinit` before `finish` removes the file.
pub const DxfOut = struct {
    io: Io,
    path: []const u8,
    file: ?Io.File = null,
    fw: Io.File.Writer = undefined,
    aw: std.Io.Writer.Allocating,
    buf: []u8 = &.{},
    done: bool = false,

    pub fn init(o: *DxfOut, gpa: Allocator, io: Io, path: []const u8) !void {
        o.* = .{ .io = io, .path = path, .aw = .init(gpa) };
        if (dxf_read.dxf_capture != null) return;
        o.buf = try gpa.alloc(u8, dxf_buffer_len);
        errdefer gpa.free(o.buf);
        failed_path = path;
        o.file = try Dir.cwd().createFile(io, path, .{});
        o.fw = o.file.?.writer(io, o.buf);
    }

    pub fn writer(o: *DxfOut) *Io.Writer {
        return if (o.file != null) &o.fw.interface else &o.aw.writer;
    }

    /// Flush the output and return its length in bytes.
    pub fn finish(o: *DxfOut, gpa: Allocator) !u64 {
        if (o.file == null) {
            try dxf_read.dxf_capture.?.appendSlice(gpa, o.aw.written());
            return o.aw.written().len;
        }
        o.fw.interface.flush() catch return o.fw.err orelse error.WriteFailed;
        o.done = true;
        return o.fw.pos;
    }

    pub fn deinit(o: *DxfOut, gpa: Allocator) void {
        o.aw.deinit();
        if (o.file) |f| {
            f.close(o.io);
            if (!o.done) Dir.cwd().deleteFile(o.io, o.path) catch {};
        }
        gpa.free(o.buf);
    }
};

pub fn eprint(io: Io, comptime fmt: []const u8, args: anytype) void {
    var buf: [4096]u8 = undefined;
    const s = std.fmt.bufPrint(&buf, fmt, args) catch return;
    Io.File.stderr().writeStreamingAll(io, s) catch {};
}

/// Print the short usage to stderr and report a failure.
///
/// It returns an error rather than returning void because every caller uses it as the
/// response to a bad invocation: a missing command, a missing path, or an argument
/// value that did not parse. Exiting zero there would let `--unit=furlong` look like a
/// successful export that silently wrote nothing, which is the worst kind of failure
/// for a tool whose output is a file.
pub fn usage(io: Io) error{BadUsage} {
    Io.File.stderr().writeStreamingAll(io, short_usage) catch {};
    return error.BadUsage;
}

// ---------------------------------------------------------------------------
// buffered stdout
// ---------------------------------------------------------------------------

pub const Out = struct {
    io: Io,
    file: Io.File,
    buf: []u8,
    n: usize = 0,

    pub fn init(io: Io, buf: []u8) Out {
        return .{ .io = io, .file = Io.File.stdout(), .buf = buf };
    }

    pub fn flush(self: *Out) !void {
        if (self.n == 0) return;
        try self.file.writeStreamingAll(self.io, self.buf[0..self.n]);
        self.n = 0;
    }

    pub fn write(self: *Out, bytes: []const u8) !void {
        if (bytes.len >= self.buf.len) {
            try self.flush();
            try self.file.writeStreamingAll(self.io, bytes);
            return;
        }
        if (self.n + bytes.len > self.buf.len) try self.flush();
        @memcpy(self.buf[self.n..][0..bytes.len], bytes);
        self.n += bytes.len;
    }

    pub fn print(self: *Out, comptime fmt: []const u8, args: anytype) !void {
        var tmp: [4096]u8 = undefined;
        const s = try std.fmt.bufPrint(&tmp, fmt, args);
        try self.write(s);
    }
};

// ---------------------------------------------------------------------------
// timings
// ---------------------------------------------------------------------------

/// Unconditional phase timings, always on and always written to stderr.
/// `Mark` is manual tic/toc - Zig has no scope guard - and each phase records the
/// bytes it processed, so the report shows throughput beside wall time. Throughput
/// is what distinguishes a real hot zone from a phase that is simply large.
const max_phases = 24;

const Phase = struct {
    name: []const u8 = "",
    ns: i128 = 0,
    bytes: usize = 0,
};

pub const Timings = struct {
    io: Io,
    /// Always true: timings are not optional. Kept as a field so the mark/stop
    /// checks read as the guard they are, and stay cheap to remove.
    on: bool = true,
    started: Io.Timestamp = undefined,
    phases: [max_phases]Phase = [_]Phase{.{}} ** max_phases,
    n: usize = 0,

    pub fn begin(io: Io) Timings {
        return .{ .io = io, .started = Io.Clock.awake.now(io) };
    }

    pub fn mark(self: *Timings, name: []const u8, bytes: usize) Mark {
        return .{
            .t = self,
            .name = name,
            .bytes = bytes,
            .t0 = if (self.on) Io.Clock.awake.now(self.io) else undefined,
        };
    }

    pub fn add(self: *Timings, name: []const u8, ns: i128, bytes: usize) void {
        for (self.phases[0..self.n]) |*p| {
            if (std.mem.eql(u8, p.name, name)) {
                p.ns += ns;
                p.bytes += bytes;
                return;
            }
        }
        if (self.n == max_phases) return;
        self.phases[self.n] = .{ .name = name, .ns = ns, .bytes = bytes };
        self.n += 1;
    }
    /// Written to **stderr** by every command run. Timings are diagnostic metadata, not output:
    /// keeping them off stdout is what lets the same run also be diffed against a
    /// committed expectation while every run still reports where its time went.
    pub fn report(self: *Timings, file_bytes: usize) void {
        // A unit test that runs a command writes nothing to stderr: `zig build test` reports any
        // test output as a failed command.
        if (builtin.is_test) return;
        var ebuf: [1 << 12]u8 = undefined;
        var e = Out{ .io = self.io, .file = Io.File.stderr(), .buf = &ebuf };
        defer e.flush() catch {};
        const total = self.started.untilNow(self.io, .awake).toNanoseconds();
        e.print("\ntimings  single run, wall clock\n", .{}) catch {};
        e.print("  {s:<10} {s:>10} {s:>7}  {s}\n", .{ "phase", "ms", "share", "throughput" }) catch {};
        var order: [max_phases]usize = undefined;
        for (0..self.n) |i| order[i] = i;
        var i: usize = 1;
        while (i < self.n) : (i += 1) {
            const k = order[i];
            var j = i;
            while (j > 0 and self.phases[order[j - 1]].ns < self.phases[k].ns) : (j -= 1) {
                order[j] = order[j - 1];
            }
            order[j] = k;
        }
        var accounted: i128 = 0;
        for (order[0..self.n]) |idx| {
            const p = self.phases[idx];
            accounted += p.ns;
            const share = if (total == 0) 0.0 else @as(f64, @floatFromInt(p.ns)) * 100.0 / @as(f64, @floatFromInt(total));
            e.print("  {s:<10} {d:>10.2} {d:>6.1}%  ", .{ p.name, nanosToMs(p.ns), share }) catch {};
            if (p.bytes != 0 and p.ns > 0) {
                const mbs = @as(f64, @floatFromInt(p.bytes)) / 1e6 / (@as(f64, @floatFromInt(p.ns)) / 1e9);
                e.print("{d:>7.1} MB/s  over {d} bytes", .{ mbs, p.bytes }) catch {};
            } else if (p.bytes != 0) {
                e.print("over {d} bytes", .{p.bytes}) catch {};
            }
            e.print("\n", .{}) catch {};
        }
        // What is not in a phase: reading the file, formatting output, process
        // start-up. Printed so the phases are not silently presented as the whole.
        e.print("  {s:<10} {d:>10.2} {d:>6.1}%  {d} bytes on disk\n", .{
            "unaccounted",
            nanosToMs(total - accounted),
            if (total == 0) 0.0 else @as(f64, @floatFromInt(total - accounted)) * 100.0 / @as(f64, @floatFromInt(total)),
            file_bytes,
        }) catch {};
        e.print("  {s:<10} {d:>10.2}\n", .{ "total", nanosToMs(total) }) catch {};
    }
};

fn nanosToMs(ns: i128) f64 {
    return @as(f64, @floatFromInt(ns)) / 1e6;
}

pub const Mark = struct {
    t: *Timings,
    name: []const u8,
    bytes: usize,
    t0: Io.Timestamp,

    pub fn stop(m: Mark) void {
        if (!m.t.on) return;
        m.t.add(m.name, m.t0.untilNow(m.t.io, .awake).toNanoseconds(), m.bytes);
    }
};

// ---------------------------------------------------------------------------
// entry
// ---------------------------------------------------------------------------

pub fn run(init: std.process.Init) !void {
    const io = init.io;
    const gpa = init.gpa;

    var args = try std.process.Args.Iterator.initAllocator(init.minimal.args, gpa);
    defer args.deinit();
    _ = args.next();

    // Timings are unconditional: the point of them is to be present in every run
    // while the tool is being built, so a slow phase cannot go unnoticed. They go
    // to stderr, so stdout stays byte-comparable with the committed expectations.
    var tm = Timings.begin(io);
    deficit_env = init.environ_map.get("VWX_DEFICIT_BASELINE");
    // The spill is mapped back with posix mmap, so on Windows the chain is decoded into the heap.
    if (builtin.os.tag != .windows) if (init.environ_map.get("VWX_TMP") orelse init.environ_map.get("TMPDIR")) |dir| {
        vwx_container.decode_spill = .{ .io = io, .dir = dir };
    };

    const cmd_arg = args.next() orelse return usage(io);
    var arg_list = std.ArrayList([]const u8).empty;
    defer arg_list.deinit(gpa);
    try arg_list.append(gpa, cmd_arg);
    while (args.next()) |a| try arg_list.append(gpa, a);
    var rest = try commandArgs(gpa, arg_list.items[1..]);
    defer gpa.free(rest.items);
    const cmd = cmd_arg;
    if (std.mem.eql(u8, cmd, "help") or std.mem.eql(u8, cmd, "--help") or std.mem.eql(u8, cmd, "-h")) {
        try Io.File.stdout().writeStreamingAll(io, short_usage);
        return;
    }
    if (std.mem.eql(u8, cmd, "--version") or std.mem.eql(u8, cmd, "version")) {
        try Io.File.stdout().writeStreamingAll(io, "vwx-export " ++ version ++ "\n");
        return;
    }
    if (!knownCommand(cmd)) {
        eprint(io, "vwx-export: error: unknown command {s}\n", .{cmd});
        return usage(io);
    }
    // `--help` or `-h` among a command's flags prints the command's help, wherever it stands.
    for (rest.items[rest.paths..]) |a| {
        if (std.mem.eql(u8, a, "--help") or std.mem.eql(u8, a, "-h")) {
            try Io.File.stdout().writeStreamingAll(io, commandHelp(cmd));
            return;
        }
    }
    const path = rest.path() orelse {
        eprint(io, "vwx-export: error: {s} needs an input path\n", .{cmd});
        return usage(io);
    };
    current_path = path;
    // The command reads its arguments once before the input is opened, so a flag it does not
    // take is named as such rather than read as a missing input file.
    {
        var probe = rest;
        var probe_buf: [256]u8 = undefined;
        var probe_out = Out.init(io, &probe_buf);
        var probe_tm = Timings.begin(io);
        args_only = true;
        defer args_only = false;
        try dispatch(gpa, io, cmd, &probe, "", &probe_out, &probe_tm);
    }

    var stdout_buf: [1 << 16]u8 = undefined;
    var out = Out.init(io, &stdout_buf);
    defer out.flush() catch {};

    var read_mark = tm.mark("read", 0);
    var input = try openInput(io, gpa, path);
    defer input.deinit(gpa);
    const data = input.bytes;
    read_mark.bytes = data.len;
    read_mark.stop();

    // The length check runs after the command, so a partial DXF or report is still
    // written. The exit status then says that it is partial.
    const fault = lengthFault(data);
    dispatch(gpa, io, cmd, &rest, data, &out, &tm) catch |err| {
        if (err == error.BadUsage) return err;
        if (fault == null) return err;
        var dbuf: [512]u8 = undefined;
        eprint(io, "vwx-export: {s}: {s}\n", .{ cmd, describe(err, failed_path, &dbuf) });
    };
    if (fault) |f| {
        out.flush() catch {};
        eprint(io, "vwx-export: the header declares {d} bytes at 0x54 and the file holds {d}\n", .{ f.declared, data.len });
        return error.LengthMismatch;
    }
}

/// The input file, mapped read-only. A file that cannot be mapped, such as an empty one, is read
/// into the heap, and so is every file on Windows, where posix mmap does not exist.
const Input = struct {
    bytes: []const u8,
    map: ?[]align(std.heap.page_size_min) const u8,

    pub fn deinit(self: *Input, gpa: Allocator) void {
        if (builtin.os.tag != .windows) if (self.map) |m| return std.posix.munmap(m);
        gpa.free(self.bytes);
    }
};

/// The arguments after the command, as the commands read them: each argument that is not a flag,
/// in order, then each flag, in order. A flag is an argument that starts with `-`, wherever it
/// stands, so `dxf --match-vectorworks in.vwx out.dxf` reads as `dxf in.vwx out.dxf
/// --match-vectorworks`. After a `--` every argument is a path, which names a file whose name
/// starts with `-`. A flag can never be taken as a path, so `dxf in.vwx -o out.dxf` fails on `-o`
/// rather than writing a file called `-o`. The caller frees `items`.
pub fn commandArgs(gpa: Allocator, args: []const []const u8) !ArgIter {
    var paths = std.ArrayList([]const u8).empty;
    defer paths.deinit(gpa);
    var flags = std.ArrayList([]const u8).empty;
    defer flags.deinit(gpa);
    var only_paths = false;
    for (args) |a| {
        if (!only_paths and std.mem.eql(u8, a, "--")) {
            only_paths = true;
        } else if (!only_paths and a.len > 1 and a[0] == '-') {
            try flags.append(gpa, a);
        } else try paths.append(gpa, a);
    }
    const n = paths.items.len;
    try paths.appendSlice(gpa, flags.items);
    return .{ .items = try paths.toOwnedSlice(gpa), .paths = n };
}

/// The arguments of a command in `commandArgs` order, read one at a time. The first `paths`
/// items are paths; `path` returns only those, so a flag never fills a path's place. `next`
/// returns the flags, then the paths that `path` has not returned, so a command that checks
/// its arguments names a wrong flag before a surplus path.
pub const ArgIter = struct {
    items: []const []const u8,
    paths: usize,
    i: usize = 0,
    flag: ?usize = null,

    pub fn path(it: *ArgIter) ?[]const u8 {
        if (it.i >= it.paths) return null;
        it.i += 1;
        return it.items[it.i - 1];
    }

    pub fn next(it: *ArgIter) ?[]const u8 {
        const f = it.flag orelse it.paths;
        if (f < it.items.len) {
            it.flag = f + 1;
            return it.items[f];
        }
        return it.path();
    }
};

fn knownCommand(cmd: []const u8) bool {
    inline for (.{ "info", "strings", "media", "points", "dxf", "sections", "decode", "visible", "solid", "audit", "diff", "digests" }) |c| {
        if (std.mem.eql(u8, cmd, c)) return true;
    }
    return false;
}

fn openInput(io: Io, gpa: Allocator, path: []const u8) !Input {
    failed_path = path;
    const file = try Dir.cwd().openFile(io, path, .{});
    defer file.close(io);
    const stat = try file.stat(io);
    if (stat.kind == .directory) return error.IsDir;
    const len = stat.size;
    if (builtin.os.tag != .windows and len > 0) {
        if (std.posix.mmap(null, len, .{ .READ = true }, .{ .TYPE = .PRIVATE }, file.handle, 0)) |m| {
            return .{ .bytes = m, .map = m };
        } else |_| {}
    }
    return .{ .bytes = try Dir.cwd().readFileAlloc(io, path, gpa, .unlimited), .map = null };
}

fn dispatch(gpa: Allocator, io: Io, cmd: []const u8, args: *ArgIter, data: []const u8, out: *Out, tm: *Timings) !void {
    // Commands that do not time their own phases are timed as a whole, so their
    // work is never hidden inside `unaccounted`. `decode` and `sections` time
    // themselves, and timing them again would count their phases twice.
    const self_timed = std.mem.eql(u8, cmd, "decode") or std.mem.eql(u8, cmd, "sections");
    var cmd_mark = tm.mark(cmd, if (self_timed) 0 else data.len);
    var exit_status: u8 = 0;

    if (std.mem.eql(u8, cmd, "audit") or std.mem.eql(u8, cmd, "diff") or std.mem.eql(u8, cmd, "digests")) {
        exit_status = try cmdDxfTools(gpa, io, cmd, current_path, data, args, out, deficit_env);
        if (args_only) return;
    } else if (std.mem.eql(u8, cmd, "info")) {
        if (args.next()) |a| {
            eprint(io, "vwx-export: error: info does not take {s}\n", .{a});
            return usage(io);
        }
        if (args_only) return;
        try cmdInfo(gpa, out, data);
    } else if (std.mem.eql(u8, cmd, "sections")) {
        var list_fields = false;
        while (args.next()) |a| {
            if (std.mem.eql(u8, a, "--list")) {
                list_fields = true;
            } else {
                eprint(io, "vwx-export: error: sections takes --list, not {s}\n", .{a});
                return usage(io);
            }
        }
        if (args_only) return;
        try cmdSections(gpa, out, data, list_fields, tm);
    } else if (std.mem.eql(u8, cmd, "strings")) {
        if (args.next()) |a| {
            eprint(io, "vwx-export: error: strings does not take {s}\n", .{a});
            return usage(io);
        }
        if (args_only) return;
        try cmdStrings(gpa, out, data);
    } else if (std.mem.eql(u8, cmd, "media")) {
        const outdir = args.path() orelse {
            eprint(io, "vwx-export: error: media needs an output directory\n", .{});
            return usage(io);
        };
        if (args.next()) |a| {
            eprint(io, "vwx-export: error: media does not take {s}\n", .{a});
            return usage(io);
        }
        if (args_only) return;
        try cmdMedia(gpa, io, out, data, outdir);
    } else if (std.mem.eql(u8, cmd, "points") or std.mem.eql(u8, cmd, "dxf")) {
        const outpath = args.path() orelse "";
        if (outpath.len == 0) {
            eprint(io, "vwx-export: error: {s} needs an output path\n", .{cmd});
            return usage(io);
        }
        var opts = PointOptions{};
        var dxf_only: ?[]const u8 = null;
        // The last `--vw-` flag.
        var dialog_given: ?[]const u8 = null;
        var match_given = false;
        while (args.next()) |a| {
            if (std.mem.eql(u8, a, "--all")) {
                opts.include_unit = true;
            } else if (std.mem.eql(u8, a, "--unit")) {
                eprint(io, "vwx-export: error: --unit takes =mm, =cm, =m, =in or =ft\n", .{});
                return usage(io);
            } else if (std.mem.startsWith(u8, a, "--unit=")) {
                opts.unit = Unit.parse(a["--unit=".len..]) orelse {
                    eprint(io, "vwx-export: error: --unit takes mm, cm, m, in or ft, not {s}\n", .{a["--unit=".len..]});
                    return usage(io);
                };
                opts.unit_given = true;
            } else if (std.mem.startsWith(u8, a, "--text-ascent=")) {
                opts.text_ascent = std.fmt.parseFloat(f64, a["--text-ascent=".len..]) catch {
                    eprint(io, "vwx-export: error: --text-ascent takes a number, not {s}\n", .{a["--text-ascent=".len..]});
                    return usage(io);
                };
            } else if (std.mem.eql(u8, a, "--no-lines")) {
                opts.lines = false;
            } else if (std.mem.startsWith(u8, a, "--hide-class-ref=")) {
                dxf_only = a;
                if (opts.hide_ref_n == max_hidden) {
                    eprint(io, "vwx-export: error: --hide-class-ref may be given at most {d} times\n", .{max_hidden});
                    return usage(io);
                }
                opts.hide_refs[opts.hide_ref_n] = std.fmt.parseInt(u16, a["--hide-class-ref=".len..], 10) catch {
                    eprint(io, "vwx-export: error: --hide-class-ref takes a reference number, not {s}\n", .{a["--hide-class-ref=".len..]});
                    return usage(io);
                };
                opts.hide_ref_n += 1;
            } else if (std.mem.startsWith(u8, a, "--hide-class=")) {
                dxf_only = a;
                if (opts.hide_name_n == max_hidden) {
                    eprint(io, "vwx-export: error: --hide-class may be given at most {d} times\n", .{max_hidden});
                    return usage(io);
                }
                opts.hide_names[opts.hide_name_n] = a["--hide-class=".len..];
                opts.hide_name_n += 1;
            } else if (std.mem.eql(u8, a, "--omit-hidden-classes")) {
                dxf_only = a;
                opts.omit_hidden_classes = true;
            } else if (std.mem.eql(u8, a, "--classes-as-layers")) {
                dxf_only = a;
                opts.class_layers = true;
            } else if (std.mem.eql(u8, a, "--match-vectorworks")) {
                dxf_only = a;
                match_given = true;
                opts.keep_hidden = false;
            } else if (std.mem.eql(u8, a, "--vw-fills=0")) {
                dxf_only = a;
                dialog_given = a;
                opts.fills = false;
            } else if (std.mem.eql(u8, a, "--vw-acis=0")) {
                dxf_only = a;
                opts.acis = false;
            } else if (std.mem.eql(u8, a, "--vw-records=0")) {
                dxf_only = a;
                dialog_given = a;
                opts.records = false;
            } else if (std.mem.eql(u8, a, "--vw-export=current-layer")) {
                dxf_only = a;
                dialog_given = a;
                opts.current_layer = true;
            } else if (std.mem.eql(u8, a, "--vw-export=all-design")) {
                dxf_only = a;
                dialog_given = a;
                opts.all_design = true;
            } else if (std.mem.startsWith(u8, a, "--vw-")) {
                dxf_only = a;
                dialog_given = a;
                const f = DialogFlag.find(a) orelse {
                    eprint(io, "vwx-export: error: unrecognised argument {s}\n", .{a});
                    return usage(io);
                };
                if (!f.accepts(a)) {
                    eprint(io, "vwx-export: error: {s} is not built. --match-vectorworks writes --vw-{s}={s}\n", .{ a, f.name, f.value });
                    return usage(io);
                }
            } else if (std.mem.eql(u8, a, "--spline-solids")) {
                // The default: alone it changes nothing, and after --no-spline-solids it turns spline
                // solids back on.
                dxf_only = a;
                opts.spline_solids = true;
            } else if (std.mem.eql(u8, a, "--no-spline-solids")) {
                dxf_only = a;
                opts.spline_solids = false;
            } else if (std.mem.startsWith(u8, a, "--min-run=")) {
                opts.min_run = std.fmt.parseInt(usize, a["--min-run=".len..], 10) catch {
                    eprint(io, "vwx-export: error: --min-run takes an integer, not {s}\n", .{a["--min-run=".len..]});
                    return usage(io);
                };
            } else if (std.mem.startsWith(u8, a, "--max-extent=")) {
                opts.max_extent = std.fmt.parseFloat(f64, a["--max-extent=".len..]) catch {
                    eprint(io, "vwx-export: error: --max-extent takes a number, not {s}\n", .{a["--max-extent=".len..]});
                    return usage(io);
                };
            } else if (std.mem.startsWith(u8, a, "--max-step=")) {
                opts.max_step = std.fmt.parseFloat(f64, a["--max-step=".len..]) catch {
                    eprint(io, "vwx-export: error: --max-step takes a number, not {s}\n", .{a["--max-step=".len..]});
                    return usage(io);
                };
            } else {
                // A flag this tool does not know was ignored in silence, and the argument
                // that was meant to be its value became the output path instead. That is how
                // a file named `-o` came to exist in the first place.
                eprint(io, "vwx-export: error: unrecognised argument {s}\n", .{a});
                return usage(io);
            }
        }

        if (args_only) return;
        // A file whose body would start past its end is not a document: say only that,
        // before reading a unit block from bytes that are not a header. A file too short
        // for a header gets FileTooSmall from the unit block below.
        const hdr = Header.parse(data) catch null;
        if (hdr != null and bodyStart(data) > data.len) return error.BodyStartPastEndOfFile;
        // The layout is read from the content, so a format version nobody has measured can
        // still export; say that it is unmeasured. The token is file bytes, so only its
        // printable ASCII is printed.
        if (hdr) |vh| if (!knownFormat(vh.version_string)) {
            var tok: [64]u8 = undefined;
            const n = @min(vh.version_string.len, tok.len);
            for (vh.version_string[0..n], tok[0..n]) |c, *t| t.* = if (c >= 0x20 and c < 0x7f) c else '?';
            eprint(io, "vwx-export: warning: format version \"{s}\" has not been measured (docs/format/versions.md); exporting anyway\n", .{tok[0..n]});
        };

        // The document's own unit is the default, read from the header's unit block, whose
        // `unitsPerInch` predicts the reference's `$INSUNITS`: 0.0254 is a reference in metres.
        // `--unit` overrides it, because the DWG export unit is a separate export option the
        // document does not hold: a document in millimetres can have its reference in
        // centimetres. The file supplies the default and the caller supplies the exception.
        if (!opts.unit_given) {
            const uh = try Header.parse(data);
            if (uh.unit()) |u| {
                opts.unit = u;
                opts.feet_inches = uh.feet_inches;
            } else if (uh.unit_name_len > 0) {
                eprint(io, "unit: document unit {s} ({d} per inch) is not one of mm/cm/m/in/ft; writing millimetres\n", .{
                    uh.unitName(), uh.units_per_inch,
                });
            } else {
                eprint(io, "unit: the header holds no unit block; writing millimetres\n", .{});
            }
        }
        if (dialog_given != null and !match_given) {
            eprint(io, "vwx-export: error: {s} applies with --match-vectorworks\n", .{dialog_given.?});
            return usage(io);
        }
        if (opts.exportConflict()) |msg| {
            eprint(io, "vwx-export: error: {s}\n", .{msg});
            return usage(io);
        }
        if (!opts.acis) opts.spline_solids = false;
        opts.doc_name = std.fs.path.basename(current_path);
        if (std.mem.eql(u8, cmd, "points")) {
            if (dxf_only) |a| {
                eprint(io, "vwx-export: error: {s} is an option of dxf, and points reads no class\n", .{a});
                return usage(io);
            }
            try checkOutputPath(Dir.cwd(), io, outpath);
            try cmdPoints(gpa, io, out, data, outpath, opts);
        } else {
            try checkOutputPath(Dir.cwd(), io, outpath);
            try cmdDxf(gpa, io, out, data, outpath, opts);
        }
    } else if (std.mem.eql(u8, cmd, "solid")) {
        var argv: [max_solid_selectors + 2][]const u8 = undefined;
        var argc: usize = 0;
        while (args.next()) |a| {
            if (argc == argv.len) {
                eprint(io, "vwx-export: error: solid takes at most 64 selectors\n", .{});
                return usage(io);
            }
            argv[argc] = a;
            argc += 1;
        }
        if (args_only) return;
        try cmdSolid(gpa, io, out, data, argv[0..argc]);
    } else if (std.mem.eql(u8, cmd, "visible")) {
        var count_only = false;
        while (args.next()) |a| {
            if (std.mem.eql(u8, a, "--count")) {
                count_only = true;
            } else {
                eprint(io, "vwx-export: error: visible takes --count, not {s}\n", .{a});
                return usage(io);
            }
        }
        if (args_only) return;
        try cmdVisible(gpa, out, data, count_only);
    } else if (std.mem.eql(u8, cmd, "decode")) {
        var list = false;
        var dump: ?[]const u8 = null;
        while (args.next()) |a| {
            if (std.mem.eql(u8, a, "--list")) {
                list = true;
            } else if (std.mem.startsWith(u8, a, "--dump=")) {
                const p = a["--dump=".len..];
                if (p.len == 0) {
                    eprint(io, "vwx-export: error: --dump takes a path\n", .{});
                    return usage(io);
                }
                dump = p;
            } else {
                eprint(io, "vwx-export: error: decode takes --list and --dump=, not {s}\n", .{a});
                return usage(io);
            }
        }
        if (args_only) return;
        var dump_fault: ?anyerror = null;
        // Writing the decoded stream out is what makes the exporter diagnosable: every
        // attribution question is a question about offsets in this byte stream, and it
        // cannot be answered by reading a summary of it.
        if (dump) |dpath| {
            var st = SnappyStats{};
            var dec: Decoded = .{};
            defer dec.deinit(gpa);
            var m = tm.mark("decode", data.len);
            var dlay = NodeLayout{};
            const stream = try decodeBodyLayout(gpa, data, &st, &dec, &dlay);
            m.stop();
            var mw = tm.mark("dump", stream.len);
            try writeFileChunked(io, dpath, stream);
            mw.stop();
            try out.print("dump     {s}  {d} bytes decoded\n", .{ dpath, stream.len });
            // The dump is written first, so a partial stream stays on disk.
            if (st.reason.len != 0 or st.end != data.len) {
                eprint(io, "vwx-export: decode: the Snappy chain stopped at 0x{x:0>8} of 0x{x:0>8}: {s}\n", .{ st.end, data.len, st.reason });
                dump_fault = if (data.len < 0x58) error.FileTooSmall else error.DecodeFailed;
            } else if (chainBreak(stream, 0)) |at| {
                eprint(io, "vwx-export: decode: the node chain breaks at 0x{x:0>8} of 0x{x:0>8}\n", .{ at, stream.len });
                dump_fault = error.NodeChainBroken;
            }
        }
        if (list or dump == null) try cmdDecode(gpa, io, out, data, list, tm);
        if (dump_fault) |err| return err;
    } else {
        return usage(io);
    }
    if (!self_timed) cmd_mark.stop();
    try out.flush();
    tm.report(data.len);
    // The DXF commands exit as the Python tools they replace: 1 on a failed check, 2 on
    // `diff --check` without a reference.
    if (exit_status != 0) std.process.exit(exit_status);
}

/// $VWX_DEFICIT_BASELINE, read once in `run`.
var deficit_env: ?[]const u8 = null;
/// The first positional argument, which `diff` and `digests` print as the Python tools do.
var current_path: []const u8 = "";
/// Set while `run` reads a command's arguments before opening its input: `dispatch` and
/// `cmdDxfTools` return after the arguments, before the first use of the input.
pub var args_only = false;
/// The path of the last file or directory operation, named when it fails.
pub var failed_path: []const u8 = "";

// ---------------------------------------------------------------------------
// header
// ---------------------------------------------------------------------------

// ---------------------------------------------------------------------------
// generic scanning helpers
// ---------------------------------------------------------------------------

// ---------------------------------------------------------------------------
// double arrays
// ---------------------------------------------------------------------------

// ---------------------------------------------------------------------------
// command: sections
// ---------------------------------------------------------------------------

// ---------------------------------------------------------------------------
// decode: raw Snappy block chain, serialized group trees, 80-byte node headers
//
// From `preamble + record 1` to EOF the body is a chain of u32-prefixed raw
// Snappy blocks. Raw Snappy carries no magic, so scanning for one never finds
// it (docs/format/container.md). The decoded stream is a tree of
// serialized groups, laid out as below. A tree counts only when it consumes
// exactly its declared size:
//
//   [u16 group id][u32 size]          the size covers these 6 bytes
//     repeated: [u32 length][length bytes]
//     [u32 0]
//     repeated: subgroup, recursive
//
// A zero-length value is written as length 1 with one 0x00 byte.
// ---------------------------------------------------------------------------

// ---------------------------------------------------------------------------
// command: info
// ---------------------------------------------------------------------------

// ---------------------------------------------------------------------------
// command: strings
// ---------------------------------------------------------------------------

// ---------------------------------------------------------------------------
// command: media
// ---------------------------------------------------------------------------

// ---------------------------------------------------------------------------
// command: points
// ---------------------------------------------------------------------------

/// The unit `dxf` writes in, and the divider from the millimetres the stream holds.
///
/// The default is the document's own unit, read from the header's unit block at
/// `0x1ac`: `unitsPerInch` plus a name, for example `0.0254` and "Meters", which
/// predicts `$INSUNITS 6` in the reference.
///
/// The default is a default and not a decision, because the DWG export unit is a
/// separate export option the document does not hold: a document in millimetres can
/// have its reference in centimetres. `--unit` is that exception, and `$INSUNITS` is
/// written from whichever value is used, so a file can never claim one unit and hold
/// another.
pub const Unit = enum {
    mm,
    cm,
    m,
    in,
    ft,

    /// The unit whose `unitsPerInch` this is, or null. Compared with a relative
    /// tolerance rather than for equality, because feet is 1/12 and a value read back
    /// from a double does not compare equal to a computed literal.
    pub fn fromUnitsPerInch(upi: f64) ?Unit {
        if (!std.math.isFinite(upi) or upi <= 0) return null;
        const all = [_]Unit{ .mm, .cm, .m, .in, .ft };
        for (all) |u| {
            const want = 25.4 * u.k();
            if (@abs(upi - want) <= want * 1e-9) return u;
        }
        return null;
    }

    /// Whether a document's unit name names this unit. Names are plurals ("Meters",
    /// "Millimeters") and are sometimes a display format rather than a unit
    /// ("Feet & Inches", which is an inches document), so the test is a substring
    /// for the inch and foot spellings and a prefix for the rest. `startsWith("met")`
    /// would wrongly match "Millimeters", hence "meter".
    pub fn nameMatches(self: Unit, name: []const u8) bool {
        if (name.len == 0 or name.len > 32) return false;
        var buf: [32]u8 = undefined;
        const low = std.ascii.lowerString(&buf, name);
        return switch (self) {
            .mm => std.mem.indexOf(u8, low, "millimet") != null,
            .cm => std.mem.indexOf(u8, low, "centimet") != null,
            .m => std.mem.startsWith(u8, low, "meter") or std.mem.startsWith(u8, low, "metre") or std.mem.eql(u8, low, "m"),
            .in => std.mem.indexOf(u8, low, "inch") != null or std.mem.eql(u8, low, "in"),
            .ft => std.mem.indexOf(u8, low, "feet") != null or std.mem.indexOf(u8, low, "foot") != null or std.mem.eql(u8, low, "ft"),
        };
    }

    pub fn parse(s: []const u8) ?Unit {
        // The full names are accepted too, because the value a user has in mind is
        // as likely to be "inches" as the two-letter form.
        if (std.mem.eql(u8, s, "mm") or std.mem.eql(u8, s, "millimeter") or std.mem.eql(u8, s, "millimeters")) return .mm;
        if (std.mem.eql(u8, s, "cm") or std.mem.eql(u8, s, "centimeter") or std.mem.eql(u8, s, "centimeters")) return .cm;
        if (std.mem.eql(u8, s, "m") or std.mem.eql(u8, s, "meter") or std.mem.eql(u8, s, "meters")) return .m;
        if (std.mem.eql(u8, s, "in") or std.mem.eql(u8, s, "inch") or std.mem.eql(u8, s, "inches")) return .in;
        if (std.mem.eql(u8, s, "ft") or std.mem.eql(u8, s, "foot") or std.mem.eql(u8, s, "feet")) return .ft;
        return null;
    }

    pub fn insunits(self: Unit) u32 {
        return switch (self) {
            .mm => 4,
            .cm => 5,
            .m => 6,
            .in => 1,
            .ft => 2,
        };
    }

    /// `$MEASUREMENT`: 0 English, 1 metric. It follows `$INSUNITS`, because a
    /// reader that fills in missing units uses it to pick inches or millimetres.
    pub fn measurement(self: Unit) u32 {
        return switch (self) {
            .mm, .cm, .m => 1,
            .in, .ft => 0,
        };
    }

    /// Multiply a stored millimetre value by this to get the output unit.
    pub fn k(self: Unit) f64 {
        return switch (self) {
            .mm => 1.0,
            .cm => 0.1,
            .m => 0.001,
            .in => 1.0 / 25.4,
            .ft => 1.0 / 304.8,
        };
    }

    pub fn label(self: Unit) []const u8 {
        return switch (self) {
            .mm => "mm",
            .cm => "cm",
            .m => "m",
            .in => "in",
            .ft => "ft",
        };
    }
};

/// One option of the Vectorworks DXF/DWG export dialog, as `--vw-<name>=<value>`. `value` is
/// the value the export writes. It is the value the dialog shows under '<Active
/// Settings>', except `layers-from`, which takes today's output. `same` is a second value
/// that gives the same output.
const DialogFlag = struct {
    name: []const u8,
    value: []const u8,
    same: ?[]const u8 = null,

    pub fn find(arg: []const u8) ?DialogFlag {
        const eq = std.mem.indexOfScalar(u8, arg, '=') orelse return null;
        const name = arg["--vw-".len..eq];
        for (dialog_flags) |f| if (std.mem.eql(u8, f.name, name)) return f;
        return null;
    }

    pub fn accepts(f: DialogFlag, arg: []const u8) bool {
        const v = arg[std.mem.indexOfScalar(u8, arg, '=').? + 1 ..];
        return std.mem.eql(u8, v, f.value) or if (f.same) |x| std.mem.eql(u8, v, x) else false;
    }
};

const dialog_flags = [_]DialogFlag{
    // Classes/Layers
    .{ .name = "layers-from", .value = "layers" },
    .{ .name = "invisible-classes", .value = "1", .same = "0" },
    .{ .name = "merge-same-name-classes", .value = "0" },
    .{ .name = "rescale-layers", .value = "0" },
    // Graphic Attributes
    .{ .name = "fills", .value = "1" },
    .{ .name = "tile-fills", .value = "1" },
    .{ .name = "image-fills", .value = "1" },
    .{ .name = "images", .value = "1" },
    .{ .name = "image-files", .value = "1" },
    .{ .name = "hatches", .value = "1" },
    .{ .name = "hatch-files", .value = "1" },
    .{ .name = "fill-layers", .value = "0" },
    .{ .name = "linetype-blocks", .value = "1" },
    .{ .name = "colors", .value = "true" },
    .{ .name = "weight-colors", .value = "0" },
    // Objects
    .{ .name = "selected", .value = "0" },
    .{ .name = "flatten", .value = "0" },
    .{ .name = "data-viz", .value = "0" },
    .{ .name = "vp-visibility", .value = "0" },
    .{ .name = "spline-arcs", .value = "0" },
    .{ .name = "mapped-font", .value = "0" },
    .{ .name = "sia-dims", .value = "1" },
    .{ .name = "sia-text", .value = "1" },
    .{ .name = "acis", .value = "1" },
    .{ .name = "triangulate-fills", .value = "1" },
    .{ .name = "decompose-3d", .value = "0" },
    .{ .name = "group-blocks", .value = "0" },
    .{ .name = "records", .value = "1" },
    .{ .name = "linked-text-only", .value = "0" },
    // Plug-in Objects
    .{ .name = "decompose-plugins", .value = "0" },
    // General
    .{ .name = "version", .value = "2018" },
    .{ .name = "export", .value = "visible-design" },
    .{ .name = "georef", .value = "0" },
    .{ .name = "viewports-model", .value = "0" },
};

test "DialogFlag: the written value is accepted, another value is refused, and an unknown name is not found" {
    const f = DialogFlag.find("--vw-tile-fills=0").?;
    try std.testing.expectEqualStrings("1", f.value);
    try std.testing.expect(!f.accepts("--vw-tile-fills=0"));
    try std.testing.expect(f.accepts("--vw-tile-fills=1"));
    const inv = DialogFlag.find("--vw-invisible-classes=1").?;
    try std.testing.expect(inv.accepts("--vw-invisible-classes=1"));
    try std.testing.expect(inv.accepts("--vw-invisible-classes=0"));
    try std.testing.expect(!inv.accepts("--vw-invisible-classes=2"));
    try std.testing.expect(DialogFlag.find("--vw-fill=1") == null);
    try std.testing.expect(DialogFlag.find("--vw-fills") == null);
}

pub const PointOptions = struct {
    include_unit: bool = false,
    /// The unit the `dxf` output is written in. Left alone it is replaced by the
    /// document's own unit before the command runs; `--unit` sets `unit_given`, so a
    /// value read from the file never overrides an explicit request.
    unit: Unit = .mm,
    unit_given: bool = false,
    /// The document shows lengths in feet and inches. See `dimensionText`.
    feet_inches: bool = false,
    lines: bool = true,
    min_run: usize = 64,
    /// Reject runs whose bounding box is larger than this (model units).
    max_extent: f64 = 20000.0,
    /// Reject runs whose consecutive point spacing is mostly larger than this.
    max_step: f64 = 5.0,
    /// The ascent ratio used to place text; see `text_ascent_default`. It is the one
    /// quantity in the text path that is not decoded, so it is settable rather than
    /// buried: 0.900 fits the rosetta references and 0.905 a document that uses the other
    /// font metric, and guessing wrong moves text by a fraction of its own height rather
    /// than corrupting it.
    text_ascent: f64 = text_ascent_default,
    /// Class refs (`+0x20`) and class names whose objects `dxf` leaves out. See `hideClasses`.
    hide_refs: [max_hidden]u16 = undefined,
    hide_ref_n: usize = 0,
    hide_names: [max_hidden][]const u8 = undefined,
    hide_name_n: usize = 0,
    /// `--omit-hidden-classes`: leave out the objects of each class the document saves as
    /// hidden. Vectorworks does this when it exports with "Export invisible classes" off.
    omit_hidden_classes: bool = false,
    /// `--classes-as-layers`: write each entity on the layer named by its class. Vectorworks
    /// does this when it exports with "Export classes as DXF/DWG layers" on.
    class_layers: bool = false,
    /// The complete export writes the objects of hidden classes and hidden design layers on
    /// layers that are off. `--match-vectorworks` sets it false, and they are left out.
    keep_hidden: bool = true,
    /// The complete export writes curved td24, td84 and td113 owners as spline `3DSOLID`s.
    /// `--no-spline-solids` sets it false and gives the faceted output.
    spline_solids: bool = true,
    /// `--vw-fills=0` sets it false. The export then writes no WIPEOUT and no HATCH.
    fills: bool = true,
    /// `--vw-records=0` sets it false. The export then writes no ATTRIB.
    records: bool = true,
    /// `--vw-acis=0` sets it and `spline_solids` false. `appendBlockSolid` then writes 3DFACEs.
    acis: bool = true,
    /// `--vw-export=current-layer` sets it. With a sheet layer active at save, the header
    /// extent is then the page at the sheet's scale.
    current_layer: bool = false,
    /// `--vw-export=all-design` sets it. Saved-hidden design layers are then written as visible
    /// design layers in `--match-vectorworks`.
    all_design: bool = false,
    /// The input file's name without its directory. A title block's 'File Name' field takes it,
    /// as Vectorworks fills that field with the document's name when it exports.
    doc_name: []const u8 = "",
    /// `exportDxf` stores the header extent here and returns before it writes the DXF.
    extent_out: ?*[4]f64 = null,
    /// `exportDxf` stores the z range of the header extent here with `extent_out`.
    extent_z_out: ?*[2]f64 = null,

    /// `--match-vectorworks`.
    pub fn matchStyle(o: PointOptions) bool {
        return !o.keep_hidden;
    }

    pub fn exportConflict(o: PointOptions) ?[]const u8 {
        if (o.current_layer and o.all_design) return "--vw-export=current-layer and --vw-export=all-design cannot be used together";
        return null;
    }
};

test "PointOptions.exportConflict refuses --vw-export=current-layer and --vw-export=all-design together and names both" {
    try std.testing.expectEqual(@as(?[]const u8, null), (PointOptions{}).exportConflict());
    try std.testing.expectEqual(@as(?[]const u8, null), (PointOptions{ .current_layer = true }).exportConflict());
    try std.testing.expectEqual(@as(?[]const u8, null), (PointOptions{ .all_design = true }).exportConflict());
    const msg = (PointOptions{ .current_layer = true, .all_design = true }).exportConflict().?;
    try std.testing.expect(std.mem.indexOf(u8, msg, "--vw-export=current-layer") != null);
    try std.testing.expect(std.mem.indexOf(u8, msg, "--vw-export=all-design") != null);
}

const max_hidden = 32;

pub const Vec3 = struct { x: f64, y: f64, z: f64 };

// ---------------------------------------------------------------------------
// command: dxf
// ---------------------------------------------------------------------------

/// Writes an AutoCAD R12 DXF ("AC1009"). This is the intermediate our DWG comes
/// from: `dxf2dwg` (LibreDWG) converts it, and a `dwg -> dxf -> dwg -> dxf`
/// round trip through LibreDWG preserves the full entity set, so nothing is lost
/// by not writing DWG ourselves.
///
/// Everything is one 3D POLYLINE per extracted point run, all on one layer.
/// Layer assignment, real entity types and attributes need the object database.
// ---------------------------------------------------------------------------
// dxf export
// ---------------------------------------------------------------------------

/// The td74 font table of the document a complete export writes, or null in every other
/// mode. `exportDxf` sets it for the length of the export.
pub var text_font_table: ?[]const u8 = null;
/// One bit per `text_styles` entry that an MTEXT of the export names. `writeTables` writes
/// a STYLE row for each.
pub var text_styles_used: u4 = 0;

/// The colour table that pens take their colours from: the table of the document an export
/// writes, or null outside an export. `exportDxf` sets it for the length of the export, in every
/// mode, so an object's pen colour reaches the DXF as Vectorworks writes it.
pub var pen_table: ?ColourTable = null;

/// The dash styles of the document an export writes (`LineTypes`), or null outside an export.
pub var line_types: ?*LineTypes = null;

/// The group 6 value of the node being written, set by `emitNode` and `emitNodeWipeout` for the
/// length of one node. Null keeps each writer's own value: ByLayer, or Continuous in match mode.
pub var cur_ltype: ?[]const u8 = null;

/// The colour table whose colours a solid fill may take, outside `fill_colours`. Every `dxf`
/// export sets it. Pens take `pen_table`.
pub var fill_table: ?ColourTable = null;

// ---------------------------------------------------------------------------
// solid inspection
// ---------------------------------------------------------------------------

pub fn writeJsonStr(w: *std.Io.Writer, s: []const u8) !void {
    try w.writeByte('"');
    for (s) |c| switch (c) {
        '"' => try w.writeAll("\\\""),
        '\\' => try w.writeAll("\\\\"),
        0x20...0x21, 0x23...0x5b, 0x5d...0x7e => try w.writeByte(c),
        else => try w.print("\\u{x:0>4}", .{c}),
    };
    try w.writeByte('"');
}

// ---------------------------------------------------------------------------
// placement census
// ---------------------------------------------------------------------------

// ---------------------------------------------------------------------------
// The container tree
// ---------------------------------------------------------------------------

// ---------------------------------------------------------------------------
// Attributes: records (td48) and their record formats (td47)
// ---------------------------------------------------------------------------

// ---------------------------------------------------------------------------
// Attributes: records (td48) and their record formats (td47)
// ---------------------------------------------------------------------------

test "attribOcsPoint places the ATTRIBs of a turned symbol and of a mirrored symbol" {
    var stream = [_]u8{0} ** 400;
    std.mem.writeInt(u64, stream[112..][0..8], @bitCast(@as(f64, -449)), .little);
    std.mem.writeInt(u64, stream[120..][0..8], @bitCast(@as(f64, -520)), .little);
    std.mem.writeInt(u64, stream[200 + 112 ..][0..8], @bitCast(@as(f64, -27.25239457831326)), .little);
    std.mem.writeInt(u64, stream[200 + 120 ..][0..8], @bitCast(@as(f64, -28.86697894549368)), .little);
    var off = [_]usize{ 0, 200 };
    var td = [_]u8{ 16, 16 };
    var links = [_]u32{Tree.no_node} ** 2;
    const tree = Tree{ .off = &off, .td = &td, .parent = &links, .first_child = &links, .next_sibling = &links };
    const n = [3]f64{ 0, 0.9891460181270085, 0.1469358867788391 };
    const miele = FullPlacement{ .n = n, .ax = .{ -1, 0, 0 }, .ay = .{ 0, -n[2], n[1] }, .rot_deg = 120.7248560962844, .s = .{ 1, 1, 1 }, .ins = .{ -2435.198530683073, -5040.898434475451, 2517.3898128515 } };
    const want = [3]f64{ -1758.789327930011, -5161.196358110759, 2517.3898128515 };
    const got = attribOcsPoint(&stream, &tree, 0, miele, 1);
    for (0..3) |j| try std.testing.expectApproxEqAbs(want[j], got[j], 1e-6);
    const halogen = FullPlacement{ .n = .{ 0, 1, 0 }, .ax = .{ -1, 0, 0 }, .ay = .{ 0, 0, 1 }, .rot_deg = 180, .s = .{ -1, 1, 1 }, .ins = .{ 284.6666666666654, -959.5298992142741, 91.55192250868569 } };
    const want_h = [3]f64{ 257.4142720883522, -930.6629202687805, 91.55192250868569 };
    const got_h = attribOcsPoint(&stream, &tree, 1, halogen, 1);
    for (0..3) |j| try std.testing.expectApproxEqAbs(want_h[j], got_h[j], 1e-6);
}

// ---------------------------------------------------------------------------
// complete export
// ---------------------------------------------------------------------------

test "complete export: a 156-byte class record before another node and a cut record at the stream end name no +182 value" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    // A 156-byte td94 record, then 64 bytes of 0x03 in place of the next node.
    var buf = [_]u8{0} ** (156 + 64);
    std.mem.writeInt(u32, buf[0..4], 156, .little);
    buf[class_visibility.type_at] = class_visibility.node_type;
    @memset(buf[156..], 3);
    try std.testing.expectEqualStrings("class 2 C. class_record_size_unmeasured", try classUnknownDetail(a, &buf, 0, 2, "C"));
    try std.testing.expectEqual(@as(?bool, null), classRecordHidden(&buf, 0));
    // A record whose size word says 188 at the end of a 160-byte stream.
    var cut = [_]u8{3} ** 160;
    std.mem.writeInt(u32, cut[0..4], 188, .little);
    cut[class_visibility.type_at] = class_visibility.node_type;
    try std.testing.expectEqualStrings("class 3 C. class_record_short", try classUnknownDetail(a, &cut, 0, 3, "C"));
    try std.testing.expectEqual(@as(?bool, null), classRecordHidden(&cut, 0));
    // A size word cut by the stream end.
    try std.testing.expectEqualStrings("class 4 C. class_record_short", try classUnknownDetail(a, cut[0..2], 0, 4, "C"));
}

test "turnedFields gives the INSERT of rosetta container.symbol.mirror_3d" {
    var why: PlanDecline = undefined;
    const f = turnedFields(decomposeFull(.{ -1, 0, 0, 0, 1, 0, 0, 0, 1 }, .{ 100, 0, 0 }, &why).?);
    try std.testing.expectApproxEqAbs(@as(f64, 0), f.rot_deg, 1e-9);
    try std.testing.expectApproxEqAbs(@as(f64, -1), f.s[0], 1e-12);
    try std.testing.expectApproxEqAbs(@as(f64, 1), f.s[1], 1e-12);
    try std.testing.expectApproxEqAbs(@as(f64, 100), f.ins[0], 1e-9);
}

test "topPlanLayer takes every layer, and in match mode no hidden layer and, with a sheet active, no layer with a turned view and t not 0" {
    const iso = [9]f64{ 0.7071, -0.4082, 0.5774, 0.7071, 0.4082, -0.5774, 0, 0.8165, 0.5774 };
    var L = DxfLayer{ .view = .{ 1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 355 } };
    for ([_]bool{ false, true }) |match| for ([_]bool{ false, true }) |sheet| try std.testing.expect(topPlanLayer(&L, match, sheet));
    L.view = iso ++ [3]f64{ 0, 0, 0 };
    for ([_]bool{ false, true }) |match| for ([_]bool{ false, true }) |sheet| try std.testing.expect(topPlanLayer(&L, match, sheet));
    L.view = iso ++ [3]f64{ 10, 20, 30 };
    for ([_]bool{ false, true }) |sheet| try std.testing.expect(topPlanLayer(&L, false, sheet));
    try std.testing.expect(topPlanLayer(&L, true, false));
    try std.testing.expect(!topPlanLayer(&L, true, true));
    L.view = null;
    for ([_]bool{ false, true }) |sheet| try std.testing.expect(topPlanLayer(&L, true, sheet));
    L.hidden = true;
    for ([_]bool{ false, true }) |sheet| {
        try std.testing.expect(topPlanLayer(&L, false, sheet));
        try std.testing.expect(!topPlanLayer(&L, true, sheet));
    }
}

test "topPlanView takes the identity with t 0 and no other matrix" {
    var v = [12]f64{ 1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0 };
    try std.testing.expect(topPlanView(v));
    v[10] = 1e-13;
    try std.testing.expect(topPlanView(v));
    v[10] = 1;
    try std.testing.expect(!topPlanView(v));
    v[10] = 0;
    v[1] = 1e-9;
    try std.testing.expect(!topPlanView(v));
}

test "suffixBlockName and uniqueName: a long non-ASCII block name is cut between characters" {
    // A layer link names its block after the layer, and a layer name can now pass 128 bytes.
    // 124 bytes; the byte cuts at 123 and 96 both fall inside a character.
    const name = "a" ++ "\u{20AC}" ** 41;
    var a = BlockDef{ .addr = 1 };
    @memcpy(a.name_buf[0..name.len], name);
    a.name_len = name.len;
    suffixBlockName(&.{}, &.{}, &a, " (3D)", '-');
    try std.testing.expectEqualStrings("a" ++ "\u{20AC}" ** 40 ++ " (3D)", a.name());
    var b = BlockDef{ .addr = 2 };
    @memcpy(b.name_buf[0..name.len], name);
    b.name_len = name.len;
    suffixBlockName(&.{a}, &.{}, &b, " (3D)", '-');
    try std.testing.expectEqualStrings("a" ++ "\u{20AC}" ** 31 ++ "-1", b.name());
    // A layer view's block: 121 bytes are left for the name, which falls inside a character here.
    var v = BlockDef{ .addr = 3 };
    viewBlockName(&v, "\u{8A2D}" ** 64);
    try std.testing.expectEqualStrings("\u{8A2D}" ** 40 ++ " (view)", v.name());
    viewBlockName(&v, "L");
    try std.testing.expectEqualStrings("L (view)", v.name());
}

// ---------------------------------------------------------------------------
// reading a DXF: audit, diff, digests
// ---------------------------------------------------------------------------
//
// Each command below keeps its own DXF reader, and their parsing rules differ. The `diff`
// reader reads only the first ENTITIES section and skips one line at a code that is not a
// number. compare.py's reader keeps a value's trailing spaces. The SOLID and distribution checks
// step two lines at a time and never resynchronise. A shared reader would change the verdict on
// a malformed file, so the readers are separate.

// --- diff ------------------------------------------------------------------

// --- compare.py ------------------------------------------------------------

// --- digests: the geometry digest -----------------------------------------

// --- digests: the SOLID check ---------------------------------------------

// --- the distribution and lineweight checks --------------------------------

// --- vwx-export audit ------------------------------------------------------

test "archiveLayer: the sheet viewport border layer may be off" {
    try std.testing.expect(archiveLayer("_Viewport_Crop"));
    try std.testing.expect(archiveLayer("Walls (hidden)"));
    try std.testing.expect(!archiveLayer("_Viewport_Crop2"));
}

test "runAudit --json: the ref object carries the reference digests, extent, blocks and inserts" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const head = "0\nSECTION\n2\nHEADER\n9\n$EXTMIN\n10\n0.0\n20\n0.0\n9\n$EXTMAX\n10\n";
    const blocks = "0\nENDSEC\n0\nSECTION\n2\nBLOCKS\n0\nBLOCK\n2\nB1\n0\nLINE\n8\n0\n10\n0\n20\n0\n11\n1\n21\n1\n0\nENDBLK\n0\nENDSEC\n0\nSECTION\n2\nENTITIES\n";
    const ins = "0\nINSERT\n8\nL\n2\nB1\n10\n0\n20\n0\n";
    const ours = head ++ "5.0\n20\n5.0\n" ++ blocks ++ ins ++ "0\nENDSEC\n0\nEOF\n";
    const ref = head ++ "9.0\n20\n9.0\n" ++ blocks ++ ins ++ ins ++ "0\nENDSEC\n0\nEOF\n";
    var aw: std.Io.Writer.Allocating = .init(a);
    _ = try runAudit(a, std.testing.io, &aw.writer, "ours.dxf", ours, "ref.dxf", ref, .{ .json = true });
    const out = aw.written();
    const at = std.mem.indexOf(u8, out, ",\"ref\":{\"path\":\"ref.dxf\"").?;
    try std.testing.expect(std.mem.indexOf(u8, out[0..at], "\"extent\":[0.000,0.000,5.000,5.000]") != null);
    try std.testing.expect(std.mem.indexOf(u8, out[0..at], "\"blocks\":{\"defined\":1,\"filled\":1},\"inserts\":1") != null);
    try std.testing.expect(std.mem.indexOf(u8, out[at..], "\"extent\":[0.000,0.000,9.000,9.000]") != null);
    try std.testing.expect(std.mem.indexOf(u8, out[at..], "\"blocks\":{\"defined\":1,\"filled\":1},\"inserts\":2") != null);
    try std.testing.expect(std.mem.indexOf(u8, out[at..], "\"geomdigest\":\"") != null);
}

test "runAudit --json: a header extent of inf and -inf is null, and the output parses as JSON" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    // The 2D export of a document it draws nothing of: nurbs.surface.revolved on dxf.top-plan.
    const head = "0\nSECTION\n2\nHEADER\n9\n$EXTMIN\n10\ninf\n20\ninf\n9\n$EXTMAX\n10\n-inf\n20\n-inf\n0\nENDSEC\n";
    const dxf = head ++ "0\nSECTION\n2\nENTITIES\n0\nENDSEC\n0\nEOF\n";
    var aw: std.Io.Writer.Allocating = .init(a);
    _ = try runAudit(a, std.testing.io, &aw.writer, "ours.dxf", dxf, "ref.dxf", dxf, .{ .json = true });
    const out = aw.written();
    try std.testing.expect(std.mem.indexOf(u8, out, "inf") == null);
    const parsed = try std.json.parseFromSlice(std.json.Value, a, out, .{});
    try std.testing.expect(parsed.value.object.get("extent").? == .null);
    try std.testing.expect(parsed.value.object.get("ref").?.object.get("extent").? == .null);
}

test "dropHiddenLayers leaves out the entities of a frozen layer of ours" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const doc = "0\nSECTION\n2\nTABLES\n0\nTABLE\n2\nLAYER\n0\nLAYER\n2\nC\n70\n1\n62\n7\n0\nENDTAB\n0\nENDSEC\n" ++
        "0\nSECTION\n2\nENTITIES\n0\nLINE\n8\nC\n10\n0\n20\n0\n11\n1\n21\n1\n0\nENDSEC\n0\nEOF\n";
    const ours = try dropHiddenLayers(arena.allocator(), doc, true);
    try std.testing.expectEqual(@as(usize, 1), ours.hidden.entities);
    try std.testing.expectEqual(@as(usize, 0), ours.hidden.off.len);
}

test "deficitPath: the flag, then the environment, then no baseline" {
    try std.testing.expectEqual(@as(?[]const u8, null), deficitPath(null, null));
    try std.testing.expectEqualStrings("e.txt", deficitPath("e.txt", null).?);
    try std.testing.expectEqualStrings("f.txt", deficitPath(null, "f.txt").?);
    try std.testing.expectEqualStrings("f.txt", deficitPath("e.txt", "f.txt").?);
    // An empty value is a path that cannot be opened. loadDeficits then allows no shortfall.
    try std.testing.expectEqualStrings("", deficitPath("", null).?);
    try std.testing.expectEqualStrings("", deficitPath("e.txt", "").?);
}

test "loadDeficits: no path and an unreadable path both allow no shortfall" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const io = std.testing.io;
    try std.testing.expectEqual(@as(usize, 0), (try loadDeficits(arena.allocator(), io, null)).len);
    try std.testing.expectEqual(@as(usize, 0), (try loadDeficits(arena.allocator(), io, "")).len);
}

test "definition walks: a 2D child of a sweep, multi-extrude, mesh, extrusion or CSG tree is left out, and a genuine polyline is written" {
    const Walk = @typeInfo(@TypeOf(testBodyWalk)).@"fn".params[1].type.?;
    for ([_]u8{ 34, 38, 40, extrude_node, csg_tree_node }) |body| {
        for (std.enums.values(Walk)) |walk| {
            var declined: [2]usize = undefined;
            const n = testBodyWalk(body, walk, &declined) catch |err| {
                std.debug.print("body td{d} walk {s}\n", .{ body, @tagName(walk) });
                return err;
            };
            std.testing.expectEqual(@as(usize, 1), n) catch |err| {
                std.debug.print("body td{d} walk {s}\n", .{ body, @tagName(walk) });
                return err;
            };
            // Extrusions and CSG trees count as declined solids, the other bodies as declined bodies.
            // The container walk writes a solid under a group chain. This root is a bare group.
            const solid = body == extrude_node or body == csg_tree_node;
            try std.testing.expectEqual(@as(usize, if (solid) 1 else 0), declined[0]);
            try std.testing.expectEqual(@as(usize, if (solid) 0 else 1), declined[1]);
        }
    }
}

test "drawnDefinitionGroup: a group whose plug-in draws 2D is drawn, and one whose plug-in, solids or working-plane 2D draw 3D alone is not" {
    // `plane_2d` holds a polygon on a working plane, `mixed_2d` adds a flat one beside it.
    const Kind = enum { plugin_2d, plugin_3d, solid, plane_2d, mixed_2d };
    // `hybrid` adds a qPoly beside the group, so the definition draws 2D and 3D.
    const Case = struct { kind: Kind, hybrid: bool = false, want: bool };
    const cases = [_]Case{
        .{ .kind = .plugin_2d, .want = true },
        .{ .kind = .plugin_3d, .want = false },
        .{ .kind = .solid, .want = false },
        .{ .kind = .plugin_2d, .hybrid = true, .want = true },
        .{ .kind = .plane_2d, .want = false },
        .{ .kind = .mixed_2d, .want = true },
    };
    for (cases, 0..) |c, ci| {
        var s = TestStream{};
        defer s.deinit();
        _ = try s.node(min_node_size, 16);
        const g = try s.node(min_node_size, 11);
        s.buf.items[g + 0x2f] = 0x01;
        const tri = [_][3]f64{ .{ 0, 0, 0 }, .{ 1, 0, 0 }, .{ 1, 1, 0 } };
        switch (c.kind) {
            .plugin_2d, .plugin_3d => {
                _ = try s.node(min_node_size, parametric_node);
                if (c.kind == .plugin_2d) _ = try s.node(188, 5) else _ = try s.qpoly(&tri);
                try s.end();
            },
            .solid => _ = try s.qpoly(&tri),
            .plane_2d, .mixed_2d => {
                const p = try s.node(188, 5);
                s.buf.items[p + 53] = 0x80;
                if (c.kind == .mixed_2d) _ = try s.node(188, 5);
            },
        }
        try s.end();
        if (c.hybrid) _ = try s.qpoly(&tri);
        try s.end();
        var tree = try parseTree(std.testing.allocator, s.buf.items);
        defer testFreeTree(&tree);
        std.testing.expectEqual(c.want, drawnDefinitionGroup(s.buf.items, &tree, g, true)) catch |err| {
            std.debug.print("case {d}\n", .{ci});
            return err;
        };
        // An export that writes a symbol as one block keeps working-plane 2D as drawn.
        const one_block = c.want or c.kind == .plane_2d;
        std.testing.expectEqual(one_block, drawnDefinitionGroup(s.buf.items, &tree, g, false)) catch |err| {
            std.debug.print("case {d}, one block\n", .{ci});
            return err;
        };
    }
}

test "hideClasses: a node of a hidden class and its subtree leave the tree, a group and other classes stay, and a hidden node inside a hidden one is counted once" {
    const a = std.testing.allocator;
    var s = TestStream{};
    defer s.deinit();
    const Put = struct {
        pub fn class(st: *TestStream, off: usize, c: u16) void {
            std.mem.writeInt(u16, st.buf.items[off + 0x20 ..][0..2], c, .little);
        }
    };
    const layer = try s.node(min_node_size, 31);
    const plug = try s.node(min_node_size, parametric_node);
    Put.class(&s, plug, 9);
    const inner_grp = try s.node(min_node_size, 11);
    const inner = try s.node(188, 5);
    Put.class(&s, inner, 9);
    try s.end();
    try s.end();
    const grp = try s.node(min_node_size, 11);
    Put.class(&s, grp, 9);
    const kept = try s.node(188, 5);
    Put.class(&s, kept, 3);
    const leaf = try s.node(188, 5);
    Put.class(&s, leaf, 9);
    try s.end();
    try s.end();
    var tree = try parseTree(a, s.buf.items);
    defer testFreeTree(&tree);
    var gone: std.AutoHashMapUnmanaged(usize, void) = .empty;
    defer gone.deinit(a);
    var inline_groups: std.AutoHashMapUnmanaged(usize, void) = .empty;
    defer inline_groups.deinit(a);
    try std.testing.expectEqual(@as(usize, 2), try hideClasses(a, &tree, s.buf.items, &.{9}, &gone, &inline_groups));
    // The group of class 9 sits on the layer, so it keeps its INSERT.
    try std.testing.expectEqual(@as(u32, 0), inline_groups.count());
    for ([_]usize{ plug, inner_grp, inner, leaf }) |off| try std.testing.expect(gone.contains(off));
    for ([_]usize{ layer, grp, kept }) |off| try std.testing.expect(!gone.contains(off));
    // The layer's child list now starts at the group. In the group the class-3 node is followed
    // by the group's td0 terminator.
    const g = tree.by_off.get(grp).?;
    try std.testing.expectEqual(g, tree.first_child[tree.by_off.get(layer).?]);
    const k = tree.by_off.get(kept).?;
    try std.testing.expectEqual(k, tree.first_child[g]);
    try std.testing.expectEqual(@as(u8, 0), tree.td[tree.next_sibling[k]]);
    // `all` still lists the unlinked nodes.
    var it = tree.all(g);
    try std.testing.expectEqual(k, it.next_().?);
    try std.testing.expectEqual(tree.by_off.get(leaf).?, it.next_().?);
    var lit = tree.all(tree.by_off.get(layer).?);
    try std.testing.expectEqual(tree.by_off.get(plug).?, lit.next_().?);
    try std.testing.expectEqual(@as(usize, 0), try hideClasses(a, &tree, s.buf.items, &.{}, &gone, &inline_groups));
}

test "hideClasses: a hidden group in a definition stays linked and is counted, and a hidden component group is skipped" {
    const a = std.testing.allocator;
    var s = TestStream{};
    defer s.deinit();
    const def = try s.node(min_node_size, 16);
    const grp = try s.node(min_node_size, 11);
    s.buf.items[grp + 0x2f] = 0x01;
    std.mem.writeInt(u16, s.buf.items[grp + 0x20 ..][0..2], 9, .little);
    const kept = try s.node(188, 5);
    try s.end();
    const comp = try s.node(min_node_size, 11);
    s.buf.items[comp + 0x2f] = 0x02;
    std.mem.writeInt(u16, s.buf.items[comp + 0x20 ..][0..2], 9, .little);
    try s.end();
    const leaf = try s.node(188, 5);
    std.mem.writeInt(u16, s.buf.items[leaf + 0x20 ..][0..2], 9, .little);
    try s.end();
    var tree = try parseTree(a, s.buf.items);
    defer testFreeTree(&tree);
    var gone: std.AutoHashMapUnmanaged(usize, void) = .empty;
    defer gone.deinit(a);
    var inline_groups: std.AutoHashMapUnmanaged(usize, void) = .empty;
    defer inline_groups.deinit(a);
    try std.testing.expectEqual(@as(usize, 2), try hideClasses(a, &tree, s.buf.items, &.{9}, &gone, &inline_groups));
    try std.testing.expect(inline_groups.contains(grp));
    try std.testing.expect(!inline_groups.contains(comp));
    try std.testing.expect(gone.contains(leaf));
    for ([_]usize{ grp, kept, comp }) |off| try std.testing.expect(!gone.contains(off));
    const d = tree.by_off.get(def).?;
    var linked: usize = 0;
    var it = tree.children(d);
    while (it.next_()) |ci| linked += @intFromBool(tree.off[ci] == leaf);
    try std.testing.expectEqual(@as(usize, 0), linked);
    var all: usize = 0;
    var ait = tree.all(d);
    while (ait.next_()) |ci| all += @intFromBool(tree.off[ci] == leaf);
    try std.testing.expectEqual(@as(usize, 1), all);
}

test "projectExtrusion and projectQPoly: truncated counts and nonfinite points are refused" {
    const a = std.testing.allocator;
    const nan = std.math.nan(f64);
    const Case = enum { lattice_count, lattice_nan, qpoly_count, qpoly_nan, qpoly_ok };
    for (std.enums.values(Case)) |case| {
        var s = TestStream{};
        defer s.deinit();
        var off: usize = 0;
        switch (case) {
            .lattice_count, .lattice_nan => {
                off = try s.extrude(.{ 0, 0, 0 });
                const lo = try s.lattice(&.{ .{ 0, 0, 0 }, .{ 1, 0, 0 }, .{ if (case == .lattice_nan) nan else 1, 1, 0 } }, .{ 0, 0, 1 });
                if (case == .lattice_count) std.mem.writeInt(u16, s.buf.items[lo + 112 ..][0..2], 7, .little);
                try s.end();
            },
            .qpoly_count, .qpoly_nan, .qpoly_ok => {
                off = try s.qpoly(&.{ .{ -85, -85, 0 }, .{ 85, -85, 0 }, .{ 85, 85, if (case == .qpoly_nan) nan else 0 }, .{ -85, 85, 0 } });
                if (case == .qpoly_count) std.mem.writeInt(u16, s.buf.items[off + 208 ..][0..2], 5, .little);
            },
        }
        var tree = try parseTree(a, s.buf.items);
        defer testFreeTree(&tree);
        var g = PlanGeom{};
        defer g.deinit(a);
        var why: PlanDecline = .other_solid;
        const ok = switch (case) {
            .lattice_count, .lattice_nan => try projectExtrusion(a, &g, s.buf.items, &tree, off, 1, &why) != 0,
            else => try projectQPoly(a, &g, s.buf.items, off, 1, &why),
        };
        const want: ?PlanDecline = switch (case) {
            .lattice_count, .qpoly_count => .bad_size,
            .lattice_nan, .qpoly_nan => .nonfinite,
            .qpoly_ok => null,
        };
        try std.testing.expectEqual(want == null, ok);
        if (want) |w| {
            try std.testing.expectEqual(w, why);
            try std.testing.expectEqual(@as(usize, 0), g.polylines() + g.lines.items.len);
        } else {
            // The square, closed.
            try std.testing.expectEqual(@as(usize, 1), g.polylines());
            try std.testing.expectEqual(@as(usize, 4), g.polyline(0).len);
            try std.testing.expect(g.closed.items[0]);
        }
    }
}

test "readPrism: a lattice with a repeated column and a closing column returns the points it keeps, freed at their length" {
    const a = std.testing.allocator;
    var s = TestStream{};
    defer s.deinit();
    const off = try s.extrude(.{ 0, 0, 0 });
    // Six columns: the third repeats the second, and the last repeats the first.
    _ = try s.lattice(&.{ .{ 0, 0, 0 }, .{ 10, 0, 0 }, .{ 10, 0, 0 }, .{ 10, 10, 0 }, .{ 0, 10, 0 }, .{ 0, 0, 0 } }, .{ 0, 0, 5 });
    try s.end();
    var tree = try parseTree(a, s.buf.items);
    defer testFreeTree(&tree);
    var why: PrismDecline = .no_lattice;
    const pr = (try readPrism(a, s.buf.items, &tree, off, 1, &why)).?;
    // `std.testing.allocator` fails the test when a free names another length than the alloc.
    defer a.free(pr.v);
    try std.testing.expectEqual(@as(usize, 4), pr.cols);
    try std.testing.expectEqual(@as(usize, 8), pr.v.len);
}

test "nameGroups skips a group number whose name a source block holds in any case" {
    const a = std.testing.allocator;
    var s = TestStream{};
    defer s.deinit();
    _ = try s.node(128, 31);
    const g0 = try s.node(min_node_size, 11);
    try s.end();
    const g1 = try s.node(min_node_size, 11);
    try s.end();
    try s.end();
    var tree = try parseTree(a, s.buf.items);
    defer testFreeTree(&tree);
    const n0 = tree.by_off.get(g0).?;
    const n1 = tree.by_off.get(g1).?;
    var defs = [_]BlockDef{ .{ .addr = g0 }, .{ .addr = g1 }, .{ .addr = 0 } };
    groupPlaceholder(&defs[0], n0);
    groupPlaceholder(&defs[1], n1);
    defs[2].name_len = (try std.fmt.bufPrint(&defs[2].name_buf, "GROUP", .{})).len;
    const text = try std.fmt.allocPrint(a, "2\n{s}\n2\n{s}\n", .{ defs[0].name(), defs[1].name() });
    defer a.free(text);
    const named = try nameGroups(a, &tree, "", &defs, text);
    defer a.free(named);
    try std.testing.expectEqualStrings("2\nGroup-1\n2\nGroup-2\n", named);
}


test "solidChain: the walk ends at the root, after max_solid_chain ancestors, or at a parent cycle or a parent outside the tree" {
    const none = Tree.no_node;
    const c = solidChain(&.{ none, 0, 1 }, 2);
    try std.testing.expectEqual(.root, c.end);
    try std.testing.expectEqualSlices(u32, &.{ 1, 0 }, c.idx[0..c.n]);
    try std.testing.expectEqual(.root, solidChain(&.{none}, 0).end);
    // 1 and 2 point at each other. 3 is its own parent. 4 points past the end.
    try std.testing.expectEqual(.fault, solidChain(&.{ none, 2, 1 }, 2).end);
    try std.testing.expectEqual(.fault, solidChain(&.{ none, 2, 1, 3 }, 3).end);
    try std.testing.expectEqual(.fault, solidChain(&.{ none, none, none, none, 99 }, 4).end);
    try std.testing.expectEqual(.fault, solidChain(&.{none}, 5).end);
    var deep: [max_solid_chain + 2]u32 = undefined;
    deep[0] = none;
    for (deep[1..], 0..) |*p, j| p.* = @intCast(j);
    const d = solidChain(&deep, deep.len - 1);
    try std.testing.expectEqual(.limit, d.end);
    try std.testing.expectEqual(@as(usize, max_solid_chain), d.n);
    try std.testing.expectEqual(.root, solidChain(&deep, deep.len - 2).end);
}

test "solidReport: a truncated stream reports the nodes parseTree reads, and the header names the chain break" {
    const a = std.testing.allocator;
    var f = SolidFixture{};
    defer f.s.deinit();
    try f.build();
    // Cut the stream inside the CSG result of `f.csg`.
    const s = f.s.buf.items[0 .. f.csg + 300 + 50];
    var tree = try parseTree(a, s);
    defer testFreeTree(&tree);
    var why: []const u8 = "";
    const q = try parseSolidQuery(&.{ "--td=24", "--td=84" }, &why);
    var head = solid_test_head;
    head.chain_break = chainBreak(s, 0);
    try std.testing.expectEqual(@as(?usize, f.csg + 300), head.chain_break);
    var out: std.Io.Writer.Allocating = .init(a);
    defer out.deinit();
    const res = try solidReport(a, &out.writer, s, &tree, null, &q, head);
    try std.testing.expectEqual(SolidOutcome{ .selected = 3, .rows = 3, .missing = 0 }, res);
    try std.testing.expect(std.mem.indexOf(u8, out.written(), "\"chain_break\":") != null);
    var p = try testSolidRow(a, out.written(), f.csg);
    defer p.deinit();
    try std.testing.expectEqualStrings("no_result", testStr(p.value, "reason"));
    try std.testing.expectEqualStrings("root", testStr(p.value, "chain_end"));
}

test {
    _ = writer2d;
    _ = sab_mesh;
    _ = placement;
    _ = complete_export;
    _ = record_attrs;
    _ = vwx_container;
    _ = node_tree;
    _ = solid_inspect;
    _ = commands;
    _ = dxf_read;
    _ = cc;
    _ = export_report;
}

test "complete export: --match-vectorworks leaves out a body in a component group of a plug-in" {
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    const pi = try c.s.node(336, parametric_node);
    for (test_identity, 0..) |x, i| c.s.put(pi + 240 + 8 * i, x);
    c.s.put(pi + 312, 500);
    const top = try c.box();
    const g = try c.container(11, 0);
    c.s.buf.items[g + 0x2f] = 0x12;
    const body = try c.s.extrude(.{ 1000, 0, 0 });
    _ = try c.s.lattice(&test_box, .{ 0, 0, 10 });
    try c.s.end();
    try c.s.end();
    try c.s.end();
    try c.finish(16, &.{});
    const t = try TestComplete.runWith(&c, &.{}, mesh_document_entries, .match, false);
    defer t.deinit();
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(t.blks.written(), "0\n3DSOLID\n"));
    try std.testing.expect(t.row(top).?.status != .unreached);
    try std.testing.expectEqual(export_report.Status.unreached, t.row(body).?.status);
    try std.testing.expect(std.mem.endsWith(u8, t.row(body).?.detail.?, ": alternate_2d"));
}

test "complete export: the text in the group of a td63 dimension is written" {
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    _ = try c.container(63, 2);
    _ = try c.container(11, 0);
    const off = try c.s.node(262 + 38 + 10, text_node);
    std.mem.writeInt(u16, c.s.buf.items[off + 166 ..][0..2], 1, .little);
    std.mem.writeInt(u16, c.s.buf.items[off + 258 ..][0..2], 1, .little);
    c.s.put(off + 262 + 22, 10);
    std.mem.writeInt(u16, c.s.buf.items[off + 262 + 38 + 8 ..][0..2], 'A', .little);
    try c.s.end();
    try c.s.end();
    try c.finish(16, &.{});
    const t = try TestComplete.run(&c);
    defer t.deinit();
    try std.testing.expectEqual(@as(usize, 0), t.cx.c.declined_text);
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(t.ent.written(), "0\nMTEXT\n"));
}

test "complete export: the text of a td63 dimension that differs from the measured length is written again from the length" {
    for ([_]struct { []const u8, bool, []const u8 }{ .{ "381", true, "381" }, .{ "381,0", true, "381,0" }, .{ "38", true, "381" }, .{ "380", true, "381" }, .{ "38,12", true, "381,00" }, .{ "15'", true, "15'" }, .{ "0,381", true, "0,381" }, .{ "38", false, "38" } }) |tc| {
        const text, const horizontal, const written = tc;
        for ([_]?TestComplete.Hidden{ null, .archive, .match }) |plan| {
            var c = TestCensus.init();
            defer c.deinit();
            _ = try c.layer(1, 1);
            const d = c.ref(try c.s.node(848, 63), 2);
            for ([_]struct { usize, f64 }{ .{ 158, 3.25 }, .{ 166, 5.5 }, .{ 174, 3.25 }, .{ 182, 386.5 }, .{ 190, 6.5 } }) |f| c.s.put(d + f[0], f[1]);
            _ = try testCompleteLine(&c, 386.5, 9.75, 5.5, if (horizontal) 9.75 else 30);
            _ = try c.container(11, 0);
            const size = 262 + 38 + 10 * text.len;
            const off = try c.s.node(size, text_node);
            std.mem.writeInt(u16, c.s.buf.items[off + 166 ..][0..2], @intCast(text.len), .little);
            std.mem.writeInt(u16, c.s.buf.items[off + 258 ..][0..2], 1, .little);
            c.s.put(off + 262 + 22, 10);
            for (text, 0..) |ch, i| std.mem.writeInt(u16, c.s.buf.items[off + size - 2 * text.len + 2 * i ..][0..2], ch, .little);
            try c.s.end();
            try c.s.end();
            try c.finish(16, &.{});
            const t = if (plan) |h| try TestComplete.runPlan(&c, &.{}, mesh_document_entries, h, false, null, true) else try TestComplete.run(&c);
            defer t.deinit();
            try std.testing.expectEqual(@as(usize, 1), TestComplete.count(t.ent.written(), "0\nMTEXT\n") + TestComplete.count(t.blks.written(), "0\nMTEXT\n"));
            var want: [36]u8 = undefined;
            const line = try std.fmt.bufPrint(&want, "  1\n{s}{s}\n", .{ if (horizontal) "\\A1;" else "", written });
            try std.testing.expectEqual(@as(usize, 1), TestComplete.count(t.ent.written(), line) + TestComplete.count(t.blks.written(), line));
        }
    }
}

test "complete export: a horizontal linear td63 dimension is a DIMENSION on block *D1" {
    for ([_][2]bool{ .{ false, true }, .{ false, false }, .{ true, true }, .{ true, false } }) |mh| {
        const match, const horizontal = mh;
        var c = TestCensus.init();
        defer c.deinit();
        _ = try c.layer(1, 1);
        const d = c.ref(try c.s.node(848, 63), 2);
        for ([_]struct { usize, f64 }{ .{ 158, 3.25 }, .{ 166, 5.5 }, .{ 174, 11.75 }, .{ 182, 47 }, .{ 190, 6.5 } }) |f| c.s.put(d + f[0], f[1]);
        _ = try testCompleteLine(&c, 47, 9.75, 5.5, if (horizontal) 9.75 else 30);
        _ = try c.container(11, 0);
        const off = try c.s.node(262 + 38 + 40, text_node);
        std.mem.writeInt(u16, c.s.buf.items[off + 166 ..][0..2], 4, .little);
        std.mem.writeInt(u16, c.s.buf.items[off + 258 ..][0..2], 1, .little);
        c.s.put(off + 262 + 22, 10);
        for ([_]struct { usize, f64 }{ .{ 104, 12 }, .{ 112, 7 }, .{ 120, 10 }, .{ 128, 9 }, .{ 168, 12 }, .{ 176, 7 }, .{ 192, 1 } }) |f| c.s.put(off + f[0], f[1]);
        for ("41.5", 0..) |ch, i| std.mem.writeInt(u16, c.s.buf.items[off + 262 + 38 + 32 + 2 * i ..][0..2], ch, .little);
        try c.s.end();
        try c.s.end();
        try c.finish(16, &.{});
        const t = try TestComplete.runPlan(&c, &.{}, mesh_document_entries, if (match) .match else .archive, false, null, true);
        defer t.deinit();
        const ent = t.ent.written();
        const dimension = horizontal;
        try std.testing.expectEqual(@intFromBool(dimension), TestComplete.count(ent, "0\nDIMENSION\n"));
        try std.testing.expectEqual(@intFromBool(!dimension), TestComplete.count(ent, "0\nMTEXT\n"));
        try std.testing.expectEqual(@intFromBool(!dimension), TestComplete.count(ent, "0\nLINE\n"));
        try std.testing.expectEqual(@as(usize, 0), t.cx.c.inserts);
        if (!dimension) continue;
        try std.testing.expect(std.mem.indexOf(u8, ent, "2\n*D1\n10\n5.500000000\n20\n9.750000000\n") != null);
        try std.testing.expect(std.mem.indexOf(u8, ent, "42\n41.500000000\n") != null);
        try std.testing.expect(std.mem.indexOf(u8, ent, "13\n47.000000000\n23\n11.750000000\n") != null);
        try std.testing.expect(std.mem.indexOf(u8, t.blks.written(), "2\n*D1\n70\n1\n") != null);
        try std.testing.expectEqual(@as(usize, 1), TestComplete.count(t.blks.written(), "0\nMTEXT\n"));
        try std.testing.expectEqual(@as(usize, 0), TestComplete.count(t.blks.written(), "0\nWIPEOUT\n"));
        try std.testing.expect(std.mem.indexOf(u8, t.blks.written(), "VW_FILLEDARROW") != null);
        try std.testing.expect(std.mem.indexOf(u8, t.blks.written(), "VW_SLASH") == null);
        // 5.5 + (0.01 + 3986 / 4096) * 10, and the frame bottom 10 + 0.57 * 10.
        try std.testing.expect(std.mem.indexOf(u8, t.blks.written(), "10\n15.331445\n20\n15.700000\n") != null);
        try std.testing.expect(std.mem.indexOf(u8, t.blks.written(), "\n71\n5\n72\n1\n") != null);
        try std.testing.expect(std.mem.indexOf(u8, t.blks.written(), "  1\n\\A1;41.5\n") != null);
        try std.testing.expectEqual(@as(usize, 1), TestComplete.count(t.blks.written(), "0\nLINE\n"));
        try std.testing.expectEqual(@as(usize, 3), TestComplete.count(t.blks.written(), "0\nPOINT\n"));
        try std.testing.expectEqual(@as(usize, 3), TestComplete.count(t.blks.written(), "8\nDefpoints\n"));
        try std.testing.expect(std.mem.indexOf(u8, t.blks.written(), "10\n5.500000000\n20\n3.250000000\n") != null);
        try std.testing.expectEqual(@as(usize, 3), t.cx.defpoints);
        try std.testing.expectEqual(@as(f64, 3.25), t.cx.defpoint_bbox[1]);
    }
}

test "complete export: an angular td63 dimension is a 3-point angular DIMENSION on the side its text states, and stays a group when the text states neither" {
    for ([_][]const u8{ "270\u{b0}", "90", "45" }) |text| {
        var c = TestCensus.init();
        defer c.deinit();
        _ = try c.layer(1, 1);
        const d = c.ref(try c.s.node(848, 63), 2);
        std.mem.writeInt(u16, c.s.buf.items[d + 156 ..][0..2], 5, .little);
        for ([_]struct { usize, f64 }{ .{ 158, 0 }, .{ 166, 40 }, .{ 174, 40 }, .{ 182, 0 }, .{ 190, 25 }, .{ 230, 79.375 } }) |f| c.s.put(d + f[0], f[1]);
        const arc = try c.s.node(210, 6);
        std.mem.writeInt(i32, c.s.buf.items[arc + 0x50 ..][0..4], 2, .little);
        for ([_]f64{ 0, 25, 25, 0, 0, 0, 0, 90 }, 0..) |v, i| c.s.put(arc + 144 + 8 * i, v);
        var chars: [4]u16 = undefined;
        var n: usize = 0;
        var it = (try std.unicode.Utf8View.init(text)).iterator();
        while (it.nextCodepoint()) |cp| : (n += 1) chars[n] = @intCast(cp);
        _ = try c.container(11, 0);
        const off = try c.s.node(262 + 38 + 32 + 2 * n, text_node);
        std.mem.writeInt(u16, c.s.buf.items[off + 166 ..][0..2], @intCast(n), .little);
        std.mem.writeInt(u16, c.s.buf.items[off + 258 ..][0..2], 1, .little);
        c.s.put(off + 262 + 22, 10);
        for ([_]struct { usize, f64 }{ .{ 104, 12 }, .{ 112, 7 }, .{ 120, 10 }, .{ 128, 9 }, .{ 168, 12 }, .{ 176, 7 }, .{ 192, 1 } }) |f| c.s.put(off + f[0], f[1]);
        for (chars[0..n], 0..) |ch, i| std.mem.writeInt(u16, c.s.buf.items[off + 262 + 38 + 32 + 2 * i ..][0..2], ch, .little);
        try c.s.end();
        try c.s.end();
        try c.finish(16, &.{});
        const t = try TestComplete.runPlan(&c, &.{}, mesh_document_entries, .match, false, null, true);
        defer t.deinit();
        const ent = t.ent.written();
        if (std.mem.eql(u8, text, "45")) {
            try std.testing.expectEqual(@as(usize, 0), TestComplete.count(ent, "0\nDIMENSION\n"));
            try std.testing.expectEqual(@as(usize, 1), TestComplete.count(ent, "0\nARC\n"));
            continue;
        }
        try std.testing.expectEqual(@as(usize, 1), TestComplete.count(ent, "0\nDIMENSION\n"));
        try std.testing.expectEqual(@as(usize, 0), TestComplete.count(ent, "0\nARC\n"));
        try std.testing.expect(std.mem.indexOf(u8, ent, "\n70\n165\n") != null);
        try std.testing.expect(std.mem.indexOf(u8, ent, "100\nAcDb3PointAngularDimension\n13\n40.000000000\n23\n0.000000000\n33\n0.0\n14\n0.000000000\n24\n40.000000000\n34\n0.0\n15\n0.000000000\n25\n0.000000000\n35\n0.0\n") != null);
        const reflex = text.len != 2;
        try std.testing.expect(std.mem.indexOf(u8, ent, if (reflex) "42\n4.712388980\n" else "42\n1.570796327\n") != null);
        try std.testing.expect(std.mem.indexOf(u8, ent, if (reflex)
            "10\n-17.677669530\n20\n-17.677669530\n30\n0.0\n11\n-73.804270286\n21\n-73.804270286\n"
        else
            "10\n17.677669530\n20\n17.677669530\n30\n0.0\n11\n73.804270286\n21\n73.804270286\n") != null);
        // One arc, on the measured side: 90 round to 0 for 270 degrees, 0 to 90 for 90. The
        // stored arc is left out (`dimension_arc`).
        try std.testing.expectEqual(@as(usize, 1), TestComplete.count(t.blks.written(), "0\nARC\n"));
        try std.testing.expect(std.mem.indexOf(u8, t.blks.written(), "0\nARC\n") != null and std.mem.indexOf(u8, t.blks.written()[std.mem.indexOf(u8, t.blks.written(), "0\nARC\n").?..], "\n62\n0\n100\nAcDbCircle\n") != null);
        try std.testing.expect(std.mem.indexOf(u8, t.blks.written(), if (reflex) "40\n25.000000\n100\nAcDbArc\n50\n90.000000000\n51\n0.000000000\n" else "40\n25.000000\n100\nAcDbArc\n50\n0.000000000\n51\n90.000000000\n") != null);
        try std.testing.expectEqual(@as(usize, 4), TestComplete.count(t.blks.written(), "8\nDefpoints\n"));
        // The text is centred on the DIMENSION's text point, along the tangent, left to right,
        // as the reference of annotation.dimension.angular writes it; not at its stored place.
        // Only the 4-character text fits the fixture's text size rule; "90" writes no MTEXT.
        if (!reflex) continue;
        const blks = t.blks.written();
        const mt = std.mem.indexOf(u8, blks, "0\nMTEXT\n").?;
        try std.testing.expect(std.mem.indexOf(u8, blks[mt..], "10\n-73.804270\n20\n-73.804270\n") != null);
        try std.testing.expect(std.mem.indexOf(u8, blks[mt..], "\n71\n5\n") != null);
        try std.testing.expect(std.mem.indexOf(u8, blks[mt..], "\n11\n0.707106781\n21\n-0.707106781\n") != null);
    }
}

test "complete export: the DIMENSION of a td63 dimension of a hidden class or a hidden design layer goes on <layer> (hidden)" {
    for ([_]bool{ false, true }) |hidden_layer| {
        var c = TestCensus.init();
        defer c.deinit();
        const co = try c.s.node(class_visibility.record_size, class_visibility.node_type);
        std.mem.writeInt(i16, c.s.buf.items[co + class_visibility.visibility_at ..][0..2], if (hidden_layer) 0 else -1, .little);
        const l = try c.layer(1, 1);
        if (hidden_layer) std.mem.writeInt(i16, c.s.buf.items[l + layer_hidden_at ..][0..2], -1, .little);
        const d = testCompleteClass(&c, c.ref(try c.s.node(848, 63), 2), 50);
        for ([_]struct { usize, f64 }{ .{ 158, 3.25 }, .{ 166, 5.5 }, .{ 174, 11.75 }, .{ 182, 47 }, .{ 190, 6.5 } }) |f| c.s.put(d + f[0], f[1]);
        _ = try testCompleteLine(&c, 47, 9.75, 5.5, 9.75);
        try c.s.end();
        try c.s.end();
        try c.finish(16, &.{});
        const t = try TestComplete.runPlan(&c, &.{.{ 50, co, "C" }}, mesh_document_entries, .archive, false, null, true);
        defer t.deinit();
        try std.testing.expectEqual(@as(usize, 1), TestComplete.count(t.ent.written(), "0\nDIMENSION\n"));
        try std.testing.expectEqual(@as(usize, 1), TestComplete.count(t.ent.written(), "\n100\nAcDbEntity\n8\nL (hidden)\n"));
    }
}

test "complete export: --match-vectorworks writes a black td5 of a plug-in as a SOLID, and both modes mask a circle whose fill RGB is white" {
    for ([_]bool{ false, true }) |match| {
        var c = TestCensus.init();
        defer c.deinit();
        _ = try c.layer(1, 1);
        const pi = try c.s.node(336, parametric_node);
        for (test_identity, 0..) |x, i| c.s.put(pi + 240 + 8 * i, x);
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
        std.mem.writeInt(u32, b[96 + 30 + 3 * sec_len + 6 + 4 * 0x106 ..][0..4], 0x3f800000, .little);
        _ = try testFilledPolygon(&c.s, 5, .{ 0, 0, 10, 10 }, 0x0106, 0, 0);
        const arc = c.s.buf.items.len;
        try c.s.buf.appendNTimes(std.testing.allocator, 0, 210);
        testArcNode(c.s.buf.items[arc..][0..210], 210, .{ 5, 0 }, .{ 5, 0 }, .{ 0, 0 }, 90, 360);
        std.mem.writeInt(u32, c.s.buf.items[arc..][0..4], 210, .little);
        c.s.buf.items[arc + 25] = 6;
        for ([4]f64{ -5, -5, 5, 5 }, 0..) |v, i| c.s.put(arc + 104 + 8 * i, v);
        std.mem.writeInt(i32, c.s.buf.items[arc + 0x50 ..][0..4], 2, .little);
        std.mem.writeInt(u16, c.s.buf.items[arc + 0x58 ..][0..2], 0x0105, .little);
        std.mem.writeInt(i32, c.s.buf.items[arc + 0x64 ..][0..4], 1, .little);
        try c.s.end();
        try c.finish(16, &.{});
        const t = try TestComplete.runWith(&c, &.{.{ 0, 0, "C" }}, mesh_document_entries, if (match) .match else .archive, false);
        defer t.deinit();
        const all = try std.mem.concat(std.testing.allocator, u8, &.{ t.ent.written(), t.blks.written() });
        defer std.testing.allocator.free(all);
        try std.testing.expectEqual(@as(usize, @intFromBool(match)), TestComplete.count(all, "0\nSOLID\n"));
        // The document colour table makes 0x0105 white in every mode.
        try std.testing.expectEqual(@as(usize, 1), TestComplete.count(all, "0\nWIPEOUT\n"));
        try std.testing.expectEqual(@as(usize, @intFromBool(!match)), TestComplete.count(all, "0\nPOLYLINE\n") + TestComplete.count(all, "0\nLWPOLYLINE\n"));
        try std.testing.expectEqual(@as(usize, 1), TestComplete.count(all, "0\nCIRCLE\n"));
    }
}

test "complete export: both modes name the block of a plug-in that draws 2D and 3D '<name> (3D)', and keep the plain name of a 3D-only one" {
    for ([_]bool{ false, true }) |match| {
        var c = TestCensus.init();
        defer c.deinit();
        _ = try c.layer(1, 1);
        for ([_]bool{ true, false }) |two_d| {
            const pi = try c.s.node(336, parametric_node);
            for (test_identity, 0..) |x, i| c.s.put(pi + 240 + 8 * i, x);
            if (two_d) _ = try c.s.node(120, 2);
            _ = try c.box();
            try c.s.end();
        }
        try c.s.end();
        try c.finish(16, &.{});
        const t = try TestComplete.runWith(&c, &.{}, mesh_document_entries, if (match) .match else .archive, false);
        defer t.deinit();
        try std.testing.expectEqual(@as(usize, 2), t.cx.blocks.items.len);
        try std.testing.expect(std.mem.endsWith(u8, t.cx.blocks.items[0].name(), " (3D)"));
        try std.testing.expect(!std.mem.endsWith(u8, t.cx.blocks.items[1].name(), " (3D)"));
    }
}

test "complete export: --match-vectorworks writes the td9 point of a 2D plug-in on a turned layer as its 3D" {
    const iso = test_iso;
    for ([_]bool{ false, true }) |turned| {
        var c = TestCensus.init();
        defer c.deinit();
        _ = try c.layer(1, 1);
        const pi = try c.s.node(336, parametric_node);
        for (test_identity, 0..) |x, i| c.s.put(pi + 240 + 8 * i, x);
        _ = try c.s.node(120, 2);
        const pt = try c.s.node(unsup_nodes.locus_size, unsup_nodes.locus_type);
        for ([3]f64{ 10, 20, 30 }, 0..) |q, i| c.s.put(pt + unsup_nodes.locus_xyz_at + 8 * i, q);
        // A Site Modifier can hold the same point in a component group and in a group
        // inside it. The reference (3D) block holds 1 POINT.
        const grp = try c.s.node(min_node_size, 11);
        c.s.buf.items[grp + 0x2f] = 0x12;
        _ = try c.s.node(unsup_nodes.locus_size, unsup_nodes.locus_type);
        const sub = try c.s.node(min_node_size, 11);
        c.s.buf.items[sub + 0x2f] = 0x11;
        _ = try c.s.node(unsup_nodes.locus_size, unsup_nodes.locus_type);
        try c.s.end();
        try c.s.end();
        try c.s.end();
        try c.s.end();
        try c.finish(16, &.{});
        const view: ?[12]f64 = if (turned) iso ++ [3]f64{ 10, 20, 30 } else null;
        const t = try TestComplete.runView(&c, &.{}, mesh_document_entries, .match, false, view);
        defer t.deinit();
        try std.testing.expectEqual(@as(usize, 1), t.cx.blocks.items.len);
        try std.testing.expectEqual(turned, std.mem.endsWith(u8, t.cx.blocks.items[0].name(), " (3D)"));
        const blk = t.blks.written();
        try std.testing.expectEqual(@as(usize, 1), TestComplete.count(blk, "\nPOINT\n"));
        try std.testing.expectEqual(@as(usize, if (turned) 3 else 2), t.cx.c.alternate_2d);
    }
}

test "complete export: writes an ATTDEF per record field at the end of a plug-in block" {
    for ([_]TestComplete.Hidden{ .archive, .match }) |hidden| {
        var c = TestCensus.init();
        defer c.deinit();
        _ = try c.layer(1, 1);
        const pi = try c.s.node(336, parametric_node);
        for (test_identity, 0..) |x, i| c.s.put(pi + 240 + 8 * i, x);
        c.s.put(pi + 112, @as(f64, -5));
        c.s.put(pi + 120, @as(f64, -7));
        const rec = try c.s.node(96, 48);
        std.mem.writeInt(u32, c.s.buf.items[rec + 80 ..][0..4], 9, .little);
        std.mem.writeInt(i32, c.s.buf.items[rec + 86 ..][0..4], 42, .little);
        _ = try c.s.node(120, 2);
        try c.s.end();
        try c.s.end();
        try c.finish(16, &.{});
        const fmt = RecordFormat{ .name = "Stake Record", .fields = &.{ .{ .style = 1, .offset = 0, .name = "Stake #" }, .{ .style = 1, .offset = 0, .name = "tag" } } };
        const t = try TestComplete.runFormats(&c, &.{}, mesh_document_entries, hidden, false, null, false, &.{.{ 9, fmt }});
        defer t.deinit();
        const blk = t.blks.written();
        try std.testing.expectEqual(@as(usize, 2), TestComplete.count(t.ent.written(), "\nATTRIB\n"));
        try std.testing.expectEqual(@as(usize, 2), TestComplete.count(blk, "\nATTDEF\n"));
        try std.testing.expectEqual(@as(usize, 2), t.cx.attdefs);
        try std.testing.expect(std.mem.indexOf(u8, blk, "10\n-5.000000\n20\n-7.000000\n30\n0.0\n40\n0.180000\n1\n42\n") != null);
        try std.testing.expect(std.mem.indexOf(u8, blk, "\n2\nStake_#\n70\n1\n280\n0\n71\n1\n72\n0\n11\n0.0\n21\n0.0\n31\n0.0\n0\n") != null);
        try std.testing.expect(std.mem.indexOf(u8, blk, "\n7\nStandard\n") == null);
        const last = std.mem.lastIndexOf(u8, blk, "\nATTDEF\n").?;
        try std.testing.expect(std.mem.indexOf(u8, blk[last..], "\nENDBLK\n") != null);
        try std.testing.expect(std.mem.indexOf(u8, blk[last + 1 ..], "\nATTDEF\n") == null);
        try std.testing.expectEqual(@as(usize, 2), TestComplete.count(blk, "0\nATTDEF\n") - TestComplete.count(blk, "\n100\nAcDbEntity\n8\nStake\n62\n0\n100\nAcDbText\n"));
        t.lr.by_class = true;
        try t.classes.put(0, "Stake");
        var by_class: std.Io.Writer.Allocating = .init(std.testing.allocator);
        defer by_class.deinit();
        const pi_idx = c.tree.by_off.get(pi).?;
        try std.testing.expectEqual(@as(usize, 2), try t.cx.writeBlockAttdefs(&by_class.writer, &t.cx.blocks.items[0], .{ pi_idx, pi_idx }));
        try std.testing.expectEqual(@as(usize, 2), TestComplete.count(by_class.written(), "\n100\nAcDbEntity\n8\nStake\n62\n0\n100\nAcDbText\n"));
    }
}

test "complete export: writes the ATTRIBs of a plug-in record after its drawing, and none of its parameter record" {
    for ([_]TestComplete.Hidden{ .archive, .match }) |hidden| {
        var c = TestCensus.init();
        defer c.deinit();
        _ = try c.layer(1, 1);
        const pi = try c.s.node(336, parametric_node);
        for (test_identity, 0..) |x, i| c.s.put(pi + 240 + 8 * i, x);
        _ = try c.s.node(120, 2);
        for ([_]u32{ 8, 9 }) |ref| {
            const rec = try c.s.node(96, 48);
            std.mem.writeInt(u32, c.s.buf.items[rec + 80 ..][0..4], ref, .little);
            std.mem.writeInt(i32, c.s.buf.items[rec + 86 ..][0..4], 42, .little);
        }
        try c.s.end();
        try c.s.end();
        try c.finish(16, &.{});
        const fields: []const RecordField = &.{ .{ .style = 1, .offset = 0, .name = "Stake #" }, .{ .style = 1, .offset = 0, .name = "tag" } };
        const t = try TestComplete.runFormats(&c, &.{}, mesh_document_entries, hidden, false, null, false, &.{
            .{ 8, .{ .name = "Stake Object", .fields = fields, .parameters = true } },
            .{ 9, .{ .name = "Stake Record", .fields = fields } },
        });
        defer t.deinit();
        try std.testing.expectEqual(@as(usize, 2), TestComplete.count(t.ent.written(), "\nATTRIB\n"));
        try std.testing.expectEqual(@as(usize, 2), TestComplete.count(t.blks.written(), "\nATTDEF\n"));
    }
}

test "complete export: --match-vectorworks fills an empty Device Type and Total Hung Weight of a plug-in record from the plug-in" {
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    const pi = try c.s.node(336, parametric_node);
    for (test_identity, 0..) |x, i| c.s.put(pi + 240 + 8 * i, x);
    _ = try c.s.node(120, 2);
    for ([_]u32{ 8, 9, 10 }) |ref| {
        const text = if (ref == 8) "0\x00.\x000\x000\x00 \x00k\x00g\x00" else "";
        const rec = try c.s.node(96 + text.len, 48);
        std.mem.writeInt(u32, c.s.buf.items[rec + 80 ..][0..4], ref, .little);
        std.mem.writeInt(u32, c.s.buf.items[rec + 86 ..][0..4], @intCast(text.len), .little);
        std.mem.writeInt(u32, c.s.buf.items[rec + 90 ..][0..4], 8, .little);
        @memcpy(c.s.buf.items[rec + 94 ..][0..text.len], text);
    }
    try c.s.end();
    try c.s.end();
    try c.finish(16, &.{});
    const t = try TestComplete.runFormats(&c, &.{}, mesh_document_entries, .match, false, null, false, &.{
        .{ 8, .{ .name = "Light Position Obj", .fields = &.{.{ .style = 14, .offset = 0, .name = "TotalHungWeight" }}, .parameters = true } },
        .{ 9, .{ .name = "EntEquipUniversal", .fields = &.{.{ .style = 4, .offset = 0, .name = "Device Type" }} } },
        .{ 10, .{ .name = "Rigging Object Info", .fields = &.{.{ .style = 4, .offset = 0, .name = "Total Hung Weight" }} } },
    });
    defer t.deinit();
    const ent = t.ent.written();
    try std.testing.expectEqual(@as(usize, 2), TestComplete.count(ent, "\nATTRIB\n"));
    try std.testing.expect(std.mem.indexOf(u8, ent, "\n1\nLight Position Obj\n7\nStandard\n100\nAcDbAttribute\n2\nDevice_Type\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, ent, "\n1\n0.00 kg\n7\nStandard\n100\nAcDbAttribute\n2\nTotal_Hung_Weight\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, t.blks.written(), "\n1\n0.00 kg\n100\nAcDbAttributeDefinition\n") != null);
}

test "complete export: --match-vectorworks takes the ATTDEF values of a symbol block from every record of its definition" {
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.container(16, 2);
    for ([_]i32{ 7, 8 }) |v| {
        const rec = try c.s.node(96, 48);
        std.mem.writeInt(u32, c.s.buf.items[rec + 80 ..][0..4], 9, .little);
        std.mem.writeInt(i32, c.s.buf.items[rec + 86 ..][0..4], v, .little);
        if (v == 7) {
            _ = try c.s.node(min_node_size, 11);
            try c.s.end();
        }
    }
    _ = try c.box();
    try c.s.end();
    _ = try c.layer(1, 1);
    const si = try c.inst(2);
    for (test_identity, 0..) |x, i| c.s.put(si + 150 + 8 * i, x);
    const rec = try c.s.node(96, 48);
    std.mem.writeInt(u32, c.s.buf.items[rec + 80 ..][0..4], 9, .little);
    std.mem.writeInt(i32, c.s.buf.items[rec + 86 ..][0..4], 42, .little);
    try c.s.end();
    try c.s.end();
    try c.finish(16, &.{});
    const fields: []const RecordField = &.{.{ .style = 1, .offset = 0, .name = "tag" }};
    const t = try TestComplete.runFormats(&c, &.{}, mesh_document_entries, .match, false, null, false, &.{
        .{ 9, .{ .name = "Stake Record", .fields = fields } },
    });
    defer t.deinit();
    const blk = t.blks.written();
    try std.testing.expectEqual(@as(usize, 2), TestComplete.count(blk, "\nATTDEF\n"));
    try std.testing.expect(std.mem.indexOf(u8, blk, "\n1\n7\n100\nAcDbAttributeDefinition\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, blk, "\n1\n8\n100\nAcDbAttributeDefinition\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, t.ent.written(), "\n1\n42\n") != null);
}

test "complete export: a group on a design layer is one block with its 2D and its 3D, placed by one INSERT" {
    inline for (.{ TestComplete.Hidden.archive, .match }) |hidden| {
        var c = TestCensus.init();
        defer c.deinit();
        _ = try c.layer(1, 1);
        const g = try c.container(11, 0);
        _ = try testCompleteLine(&c, 0, 0, 10, 0);
        _ = try c.box();
        try c.s.end();
        try c.finish(16, &.{});
        const t = try TestComplete.runPlan(&c, &.{}, mesh_document_entries, hidden, false, null, true);
        defer t.deinit();
        const ent = t.ent.written();
        const blks = t.blks.written();
        try std.testing.expectEqual(@as(usize, 1), TestComplete.count(ent, "0\nINSERT\n"));
        try std.testing.expectEqual(@as(usize, 0), TestComplete.count(ent, "0\n3DSOLID\n"));
        try std.testing.expectEqual(@as(usize, 0), TestComplete.count(ent, "0\nLINE\n"));
        try std.testing.expectEqual(@as(usize, 1), TestComplete.count(blks, "0\n3DSOLID\n"));
        try std.testing.expectEqual(@as(usize, 1), TestComplete.count(blks, "0\nLINE\n"));
        try std.testing.expectEqual(@as(usize, 1), t.cx.blocks.items.len);
        try std.testing.expectEqual(c.tree.by_off.get(g).?, t.cx.roots.items[0]);
        try std.testing.expectEqual(@as(usize, 2), t.cx.parts.items.len);
        for (t.cx.parts.items) |p| {
            try std.testing.expectEqual(g, p.scope);
            try std.testing.expectEqual(export_report.ScopeKind.group, p.scope_kind);
        }
    }
}

test "complete export: the INSERT of a group of a hidden class goes on <layer> (hidden), off the extent, and match mode writes none" {
    var c = TestCensus.init();
    defer c.deinit();
    const co = try c.s.node(class_visibility.record_size, class_visibility.node_type);
    std.mem.writeInt(i16, c.s.buf.items[co + class_visibility.visibility_at ..][0..2], -1, .little);
    _ = try c.layer(1, 1);
    _ = testCompleteClass(&c, try c.container(11, 0), 50);
    _ = try testCompleteLine(&c, 1000, 0, 1010, 0);
    try c.s.end();
    _ = try testCompleteLine(&c, 0, 20, 10, 20);
    try c.s.end();
    try c.finish(16, &.{});
    for ([_]TestComplete.Hidden{ .archive, .match }) |h| {
        const t = try TestComplete.runPlan(&c, &.{.{ 50, co, "C" }}, mesh_document_entries, h, false, null, true);
        defer t.deinit();
        const ent = t.ent.written();
        const archive = h == .archive;
        try std.testing.expectEqual(@as(usize, @intFromBool(archive)), TestComplete.count(ent, "0\nINSERT\n"));
        try std.testing.expectEqual(@as(usize, @intFromBool(archive)), TestComplete.count(ent, "\n100\nAcDbEntity\n8\nL (hidden)\n"));
        try std.testing.expectEqual(@as(usize, @intFromBool(archive)), TestComplete.count(t.blks.written(), "0\nLINE\n"));
        var bb = t.cx.bbox;
        try headerExtents(std.testing.allocator, t.cx.blocks.items, t.ext.prims.items, t.cx.placements.items, t.cx.place_off.items, &bb, t.cx.ins_bbox, null);
        try std.testing.expect(bb[2] < 1000);
    }
}

test "complete export: in match mode a group in a group is its own block placed in the outer block, and the groups are named by nameGroups" {
    inline for (.{ TestComplete.Hidden.archive, .match }) |hidden| {
        var c = TestCensus.init();
        defer c.deinit();
        _ = try c.layer(1, 1);
        const outer = try c.container(11, 0);
        _ = try testCompleteLine(&c, 0, 0, 10, 0);
        const inner = try c.container(11, 0);
        _ = try testCompleteLine(&c, 0, 10, 10, 10);
        try c.s.end();
        try c.s.end();
        try c.s.end();
        try c.finish(16, &.{});
        const t = try TestComplete.runWith(&c, &.{}, mesh_document_entries, hidden, false);
        defer t.deinit();
        const match = hidden == .match;
        try std.testing.expect(t.cx.groupBlock(c.tree.by_off.get(outer).?));
        try std.testing.expectEqual(match, t.cx.groupBlock(c.tree.by_off.get(inner).?));
        const text = try std.mem.concat(std.testing.allocator, u8, &.{ t.blks.written(), t.ent.written() });
        defer std.testing.allocator.free(text);
        try std.testing.expectEqual(@as(usize, if (match) 2 else 1), TestComplete.count(text, "0\nBLOCK\n"));
        try std.testing.expectEqual(@as(usize, if (match) 2 else 1), TestComplete.count(text, "0\nINSERT\n"));
        try std.testing.expectEqual(@as(usize, 1), TestComplete.count(t.ent.written(), "0\nINSERT\n"));
        if (match) {
            const named = try nameGroups(std.testing.allocator, &c.tree, "", t.cx.blocks.items, text);
            defer std.testing.allocator.free(named);
            try std.testing.expect(std.mem.indexOfScalar(u8, named, 0xff) == null);
            try std.testing.expect(std.mem.indexOf(u8, named, "\n2\nGroup\n") != null);
            try std.testing.expect(std.mem.indexOf(u8, named, "\n2\nGroup-1\n") != null);
        }
    }
}

test "complete export: a wall writes its 3D body and counts its 2D sides as alternate" {
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    _ = try c.container(68, 2);
    _ = try c.s.profile(&.{ .{ 0, 0, 0 }, .{ 100, 0, 0 }, .{ 100, 10, 0 } });
    const body = try c.box();
    try c.s.end();
    _ = try c.container(68, 3);
    _ = try c.s.profile(&.{ .{ 0, 0, 0 }, .{ 100, 0, 0 }, .{ 100, 10, 0 } });
    try c.s.end();
    try c.s.end();
    try c.finish(16, &.{});
    const t = try TestComplete.run(&c);
    defer t.deinit();
    try std.testing.expectEqual(export_report.Status.exact, t.row(body).?.status);
    try std.testing.expectEqual(@as(usize, 1), t.cx.c.alternate_2d);
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(t.ent.written(), "0\n3DSOLID\n"));
}

test "complete export: a plug-in that draws 3D is one block placed by its matrix" {
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    const pi = try c.s.node(336, parametric_node);
    for (test_identity, 0..) |x, i| c.s.put(pi + 240 + 8 * i, x);
    c.s.put(pi + 312, 500);
    const body = try c.box();
    try c.s.end();
    try c.s.end();
    try c.finish(16, &.{});
    const t = try TestComplete.run(&c);
    defer t.deinit();
    try std.testing.expectEqual(@as(usize, 1), t.cx.blocks.items.len);
    try std.testing.expect(t.cx.blocks.items[0].parametric);
    try std.testing.expectEqual(@as(usize, 1), t.cx.c.inserts);
    try std.testing.expectEqual(export_report.Status.exact, t.row(body).?.status);
    try std.testing.expectEqual(@as(u64, 1), t.row(body).?.placements);
    try std.testing.expect(TestComplete.count(t.ent.written(), "\n10\n500.0") == 1);
}

test "complete export: a hidden design layer writes nothing, its owners and the definitions only it places are unreached with hidden_layer, and their blocks are left out" {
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
    try c.finish(16, &.{});
    const t = try TestComplete.runWith(&c, &.{}, mesh_document_entries, .match, false);
    defer t.deinit();
    const on_layer = try std.fmt.allocPrint(std.testing.allocator, "design_layer {d}: hidden_layer", .{lay});
    defer std.testing.allocator.free(on_layer);
    try std.testing.expectEqual(export_report.Status.unreached, t.row(on_hidden).?.status);
    try std.testing.expectEqualStrings(on_layer, t.row(on_hidden).?.detail.?);
    for ([_]usize{ in_10, in_12 }) |off| {
        try std.testing.expectEqual(export_report.Status.unreached, t.row(off).?.status);
        try std.testing.expect(std.mem.endsWith(u8, t.row(off).?.detail.?, ": hidden_layer"));
    }
    try std.testing.expect(t.row(in_11).?.status != .unreached);
    try std.testing.expectEqual(@as(usize, 1), t.cx.blocks.items.len);
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(t.ent.written(), "0\nINSERT\n"));
    try std.testing.expectEqual(@as(usize, 0), TestComplete.count(t.ent.written(), "\n60\n1\n"));
}

test "complete export: a locus is a POINT, and a rounded rectangle is a graphic row that names its absent writer" {
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    const loc = try c.s.node(120, 17);
    c.s.put(loc + 104, -7302.5);
    c.s.put(loc + 112, 3264.25);
    const rbox = try c.s.node(204, 13);
    try c.s.end();
    try c.finish(16, &.{});
    const t = try TestComplete.run(&c);
    defer t.deinit();
    const ent = t.ent.written();
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(ent, "0\nPOINT\n"));
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(ent, "\n10\n3264.250000\n20\n-7302.500000\n30\n0.000000\n"));
    const r = t.row(rbox).?;
    try std.testing.expectEqual(export_report.Kind.graphic, r.kind);
    try std.testing.expectEqual(export_report.Reason.missing_dxf_mapping, r.reason.?);
    try std.testing.expect(std.mem.startsWith(u8, r.detail.?, "td13 rounded rectangle: not written. Only a node that unsupported_nodes decodes is written"));
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(t.rep.written(), "\"class_hidden\":null"));
}

test "complete export: an unreached td14 image on an exported layer or in an exported container is reported as an unreached graphic row, and one on an unexported layer, in an unplaced definition or of a hidden class in match mode is not" {
    var c = TestCensus.init();
    defer c.deinit();
    const hid_co = try c.s.node(class_visibility.record_size, class_visibility.node_type);
    std.mem.writeInt(i16, c.s.buf.items[hid_co + class_visibility.visibility_at ..][0..2], -1, .little);
    const lay = try c.layer(1, 1);
    const reached_img = try c.s.node(188, 14);
    const hidden_img = try c.s.node(188, 14);
    std.mem.writeInt(u16, c.s.buf.items[hidden_img + 0x20 ..][0..2], 50, .little);
    _ = try c.container(68, 2);
    _ = try c.box();
    const unreached_img = try c.s.node(188, 14);
    try c.s.end();
    _ = try testCompleteInst(&c, 10, test_identity, .{ 0, 0, 0 });
    try c.s.end();
    _ = try c.layer(2, 3);
    _ = try c.container(11, 4);
    const sheet_img = try c.s.node(188, 14);
    try c.s.end();
    try c.s.end();
    _ = try c.container(16, 5);
    const unplaced_img = try c.s.node(188, 14);
    try c.s.end();
    const placed_def = try c.container(16, 10);
    _ = try c.box();
    _ = try testCompleteLine(&c, 0, 0, 10, 0);
    const def_comp = try c.container(11, 0);
    c.s.buf.items[def_comp + 0x2f] = 0x12;
    const placed_def_img = try c.s.node(188, 14);
    try c.s.end();
    try c.s.end();
    const sheet_exported = try c.layer(2, 11);
    const sheet_exported_img = try c.s.node(188, 14);
    try c.s.end();
    try c.finish(16, &.{});
    var sheet_layer = DxfLayer{ .node = sheet_exported };
    const t = try TestComplete.runWith(&c, &.{.{ 50, hid_co, "H" }}, mesh_document_entries, .match, false);
    defer t.deinit();
    const rr = t.row(reached_img).?;
    try std.testing.expectEqual(export_report.Kind.graphic, rr.kind);
    try std.testing.expectEqual(export_report.Status.omitted, rr.status);
    try std.testing.expectEqual(export_report.Reason.missing_dxf_mapping, rr.reason.?);
    try std.testing.expect(t.row(hidden_img) == null);
    const ru = t.row(unreached_img).?;
    try std.testing.expectEqual(export_report.Kind.graphic, ru.kind);
    try std.testing.expectEqual(export_report.Status.unreached, ru.status);
    try std.testing.expectEqual(@as(?export_report.Reason, null), ru.reason);
    const a = std.testing.allocator;
    const want_lay = try std.fmt.allocPrint(a, "design_layer {d}: not_walked", .{lay});
    defer a.free(want_lay);
    try std.testing.expectEqualStrings(want_lay, ru.detail.?);
    const rpd = t.row(placed_def_img).?;
    try std.testing.expectEqual(export_report.Kind.graphic, rpd.kind);
    try std.testing.expectEqual(export_report.Status.unreached, rpd.status);
    const want_def = try std.fmt.allocPrint(a, "definition {d}: not_walked", .{placed_def});
    defer a.free(want_def);
    try std.testing.expectEqualStrings(want_def, rpd.detail.?);
    try std.testing.expect(t.row(sheet_img) == null);
    try std.testing.expect(t.row(unplaced_img) == null);
    try std.testing.expect(t.row(sheet_exported_img) == null);
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(t.rep.written(), "\"graphic_unmapped\":3"));
    t.cx.sheets = (&sheet_layer)[0..1];
    try t.cx.finish();
    const rse = t.row(sheet_exported_img).?;
    try std.testing.expectEqual(export_report.Kind.graphic, rse.kind);
    try std.testing.expectEqual(export_report.Status.unreached, rse.status);
    const want_sheet = try std.fmt.allocPrint(a, "sheet_layer {d}: not_walked", .{sheet_exported});
    defer a.free(want_sheet);
    try std.testing.expectEqualStrings(want_sheet, rse.detail.?);
}

test "complete export: a hidden class puts its nodes and the nodes below them on the off layer, and an unknown class value reads null" {
    var c = TestCensus.init();
    defer c.deinit();
    const Cls = struct { u16, usize, []const u8 };
    var cls: [4]Cls = undefined;
    for ([_]i16{ -1, 0, 2, 3 }, 0..) |v, i| {
        const co = try c.s.node(class_visibility.record_size, class_visibility.node_type);
        std.mem.writeInt(i16, c.s.buf.items[co + class_visibility.visibility_at ..][0..2], v, .little);
        cls[i] = .{ @intCast(50 + i), co, "C" };
    }
    const set = struct {
        pub fn class(tc: *TestCensus, off: usize, r: u16) usize {
            std.mem.writeInt(u16, tc.s.buf.items[off + 0x20 ..][0..2], r, .little);
            return off;
        }
    };
    _ = try c.layer(1, 1);
    const own = set.class(&c, try c.container(40, 2), 50);
    try c.s.end();
    _ = set.class(&c, try c.container(11, 3), 50);
    const below = set.class(&c, try c.container(40, 4), 51);
    try c.s.end();
    try c.s.end();
    const unknown = set.class(&c, try c.container(40, 5), 52);
    try c.s.end();
    _ = set.class(&c, try testCompleteInst(&c, 10, test_identity, .{ 0, 0, 0 }), 50);
    const rbox = set.class(&c, try c.s.node(204, 13), 50);
    _ = set.class(&c, try c.s.node(120, 17), 50);
    try c.s.end();
    const lay = try c.layer(1, 7);
    std.mem.writeInt(i16, c.s.buf.items[lay + layer_hidden_at ..][0..2], -1, .little);
    const both = set.class(&c, try c.container(40, 8), 50);
    try c.s.end();
    try c.s.end();
    _ = try c.container(16, 10);
    const in_10 = try c.container(40, 6);
    try c.s.end();
    try c.s.end();
    try c.finish(16, &.{});
    const t = try TestComplete.runClasses(&c, &cls);
    defer t.deinit();
    const Want = struct { usize, bool, ?export_report.HiddenSource, ?bool };
    for ([_]Want{
        .{ own, true, .class, true },
        .{ below, true, .class, false },
        .{ unknown, false, null, null },
        .{ in_10, true, .class, null },
        .{ rbox, true, .class, true },
        .{ both, true, .layer_class, true },
    }) |x| {
        const r = t.row(x[0]).?;
        try std.testing.expectEqual(x[1], r.hidden);
        try std.testing.expectEqual(x[2], r.hidden_source);
        try std.testing.expectEqual(x[3], r.class_hidden);
    }
    // The group of `below` writes no entity, so it has no block.
    try std.testing.expectEqual(@as(?usize, null), t.row(below).?.block);
    // The INSERT and the POINT.
    try std.testing.expectEqual(@as(usize, 0), TestComplete.count(t.ent.written(), "\n60\n1\n"));
    try std.testing.expectEqual(@as(usize, 2), TestComplete.count(t.ent.written(), "\n100\nAcDbEntity\n8\nL (hidden)\n"));
    try std.testing.expectEqual(@as(usize, 2), t.diags(.class_visibility_unknown));
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(t.rep.written(), "+182 holds 2, gray. DXF has no gray state"));
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(t.rep.written(), "class_visibility_value_unknown. +182 holds 3"));
    try std.testing.expectEqual(@as(usize, 1), t.diags(.view_visibility_undecoded));
    const rep = t.rep.written();
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(rep, "\"hidden\":true,\"hidden_source\":\"layer_class\",\"class_hidden\":true"));
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(rep, "\"hidden\":false,\"hidden_source\":null,\"class_hidden\":null"));
}

test "complete export: a Pascal layer with an unknown +268 visibility is treated as visible and reported by layer_visibility_unknown" {
    var c = TestCensus.init();
    defer c.deinit();
    const lay = c.ref(try c.s.node(812, 31), 9);
    const name = "Design Layer-1";
    c.s.buf.items[lay + 204] = name.len;
    @memcpy(c.s.buf.items[lay + 205 ..][0..name.len], name);
    c.s.buf.items[lay + 614] = 1;
    std.mem.writeInt(i16, c.s.buf.items[lay + 268 ..][0..2], 2, .little);
    try c.s.end();
    try c.finish(16, &.{});
    const t = try TestComplete.run(&c);
    defer t.deinit();
    try std.testing.expect(!layerHidden(c.s.buf.items, lay));
    try std.testing.expectEqual(@as(usize, 1), t.diags(.layer_visibility_unknown));
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(t.rep.written(), "\"code\":\"layer_visibility_unknown\""));
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(t.rep.written(), "layer 9 Design Layer-1. +268 holds 2; treated as visible"));
}

test "complete export: --omit-hidden-classes writes nothing for a node of a hidden class or below a hidden container, and reports its owners unreached with hidden_class" {
    var c = TestCensus.init();
    defer c.deinit();
    const Cls = struct { u16, usize, []const u8 };
    var cls: [3]Cls = undefined;
    // 255 is the hidden value of Vectorworks 2027.
    for ([_]i16{ -1, 255, 0 }, 0..) |v, i| {
        const co = try c.s.node(class_visibility.record_size, class_visibility.node_type);
        std.mem.writeInt(i16, c.s.buf.items[co + class_visibility.visibility_at ..][0..2], v, .little);
        cls[i] = .{ @intCast(50 + i), co, "C" };
    }
    const set = struct {
        pub fn class(tc: *TestCensus, off: usize, r: u16) usize {
            std.mem.writeInt(u16, tc.s.buf.items[off + 0x20 ..][0..2], r, .little);
            return off;
        }
    };
    const lay = try c.layer(1, 1);
    const own = set.class(&c, try c.container(40, 2), 50);
    try c.s.end();
    const own_255 = set.class(&c, try c.container(40, 3), 51);
    try c.s.end();
    _ = set.class(&c, try c.container(11, 4), 50);
    const below = set.class(&c, try c.container(40, 5), 52);
    try c.s.end();
    try c.s.end();
    const shown = set.class(&c, try c.container(40, 6), 52);
    try c.s.end();
    _ = set.class(&c, try testCompleteInst(&c, 10, test_identity, .{ 0, 0, 0 }), 50);
    _ = set.class(&c, try c.s.node(120, 17), 51);
    try c.s.end();
    _ = try c.container(16, 10);
    const in_10 = try c.container(40, 7);
    try c.s.end();
    try c.s.end();
    try c.finish(16, &.{});
    const t = try TestComplete.runWith(&c, &cls, mesh_document_entries, .omit_classes, false);
    defer t.deinit();
    const a = std.testing.allocator;
    const on_layer = try std.fmt.allocPrint(a, "design_layer {d}: hidden_class", .{lay});
    defer a.free(on_layer);
    for ([_]usize{ own, own_255, below }) |off| {
        const r = t.row(off).?;
        try std.testing.expectEqual(export_report.Status.unreached, r.status);
        try std.testing.expectEqualStrings(on_layer, r.detail.?);
    }
    try std.testing.expectEqual(export_report.Status.unreached, t.row(in_10).?.status);
    try std.testing.expect(std.mem.endsWith(u8, t.row(in_10).?.detail.?, ": hidden_class"));
    // The empty td40 has no mesh to write. The walk reached it.
    try std.testing.expect(t.row(shown).?.status != .unreached);
    try std.testing.expectEqual(@as(usize, 0), TestComplete.count(t.ent.written(), "0\nINSERT\n"));
    try std.testing.expectEqual(@as(usize, 0), TestComplete.count(t.ent.written(), "0\nPOINT\n"));
    try std.testing.expectEqual(@as(usize, 0), TestComplete.count(t.ent.written(), "\n60\n1\n"));
    try std.testing.expectEqual(@as(usize, 0), t.cx.blocks.items.len);
}

test "complete export: a td85 is a polyface of its cached mesh with each face a fan, and a face index past its points omits it" {
    for ([_]u32{ 4, 6 }) |last| {
        var c = TestCensus.init();
        defer c.deinit();
        _ = try c.layer(1, 1);
        const pts = [_][3]f64{ .{ 0, 0, 0 }, .{ 10, 0, 0 }, .{ 10, 10, 0 }, .{ 0, 10, 0 }, .{ 5, 5, 8 } };
        const ix = [_]u32{ 1, 2, 3, 4, 1, 2, 5, 3, last, 5 };
        const faces = [_][2]u32{ .{ 4, 0 }, .{ 3, 4 }, .{ 3, 7 } };
        const off = try c.s.node(156 + 24 * pts.len + 4 * ix.len + 8 * faces.len + 16, boundary_rep_node);
        const b = c.s.buf.items;
        for ([_]u32{ pts.len, ix.len, faces.len, 1 }, 0..) |n, i| std.mem.writeInt(u32, b[off + 140 + 4 * i ..][0..4], n, .little);
        for (pts, 0..) |p, i| for (p, 0..) |x, j| c.s.put(off + 156 + 24 * i + 8 * j, x);
        const ix_at = off + 156 + 24 * pts.len;
        for (ix, 0..) |x, i| std.mem.writeInt(u32, b[ix_at + 4 * i ..][0..4], x, .little);
        for (faces, 0..) |f, i| for (f, 0..) |x, j| std.mem.writeInt(u32, b[ix_at + 4 * ix.len + 8 * i + 4 * j ..][0..4], x, .little);
        try c.s.end();
        try c.finish(16, &.{});
        const t = try TestComplete.run(&c);
        defer t.deinit();
        const ent = t.ent.written();
        const r = t.row(off).?;
        if (last == 6) {
            try std.testing.expectEqual(export_report.Status.omitted, r.status);
            try std.testing.expectEqualStrings("td85 face 2: index 6 of 5 points", r.detail.?);
            try std.testing.expectEqual(@as(usize, 0), TestComplete.count(ent, "\nPOLYLINE\n"));
            continue;
        }
        try std.testing.expectEqual(export_report.Status.fallback, r.status);
        try std.testing.expectEqualStrings("td85 cached_mesh points=5 faces=3 triangles=4", r.detail.?);
        try std.testing.expectEqual(@as(usize, 1), TestComplete.count(ent, "\n70\n64\n71\n5\n72\n4\n"));
        try std.testing.expect(std.mem.indexOf(u8, ent, "\n70\n128\n71\n1\n72\n2\n73\n3\n") != null);
        try std.testing.expect(std.mem.indexOf(u8, ent, "\n70\n128\n71\n1\n72\n3\n73\n4\n") != null);
    }
}

test "complete export: a closed td85 mesh is one 3DSOLID, and the same mesh turned inside out is a polyface" {
    for ([_]bool{ false, true }) |inside_out| {
        var c = TestCensus.init();
        defer c.deinit();
        _ = try c.layer(1, 1);
        const pts = [_][3]f64{ .{ 0, 0, 0 }, .{ 10, 0, 0 }, .{ 10, 10, 0 }, .{ 0, 10, 0 }, .{ 5, 5, 8 } };
        var ix = [_]u32{ 1, 4, 3, 2, 1, 2, 5, 2, 3, 5, 3, 4, 5, 4, 1, 5 };
        const faces = [_][2]u32{ .{ 4, 0 }, .{ 3, 4 }, .{ 3, 7 }, .{ 3, 10 }, .{ 3, 13 } };
        if (inside_out) for (faces) |f| std.mem.reverse(u32, ix[f[1]..][0..f[0]]);
        const off = try c.s.node(156 + 24 * pts.len + 4 * ix.len + 8 * faces.len + 16 * 8, boundary_rep_node);
        const b = c.s.buf.items;
        for ([_]u32{ pts.len, ix.len, faces.len, 8 }, 0..) |n, i| std.mem.writeInt(u32, b[off + 140 + 4 * i ..][0..4], n, .little);
        for (pts, 0..) |p, i| for (p, 0..) |x, j| c.s.put(off + 156 + 24 * i + 8 * j, x);
        const ix_at = off + 156 + 24 * pts.len;
        for (ix, 0..) |x, i| std.mem.writeInt(u32, b[ix_at + 4 * i ..][0..4], x, .little);
        for (faces, 0..) |f, i| for (f, 0..) |x, j| std.mem.writeInt(u32, b[ix_at + 4 * ix.len + 8 * i + 4 * j ..][0..4], x, .little);
        try c.s.end();
        try c.finish(16, &.{});
        const t = try TestComplete.run(&c);
        defer t.deinit();
        const ent = t.ent.written();
        const r = t.row(off).?;
        try std.testing.expectEqual(export_report.Status.fallback, r.status);
        try std.testing.expectEqualStrings("td85 cached_mesh points=5 faces=5 triangles=6", r.detail.?);
        try std.testing.expectEqualStrings(if (inside_out) "mesh" else "solid", r.representation.?);
        try std.testing.expectEqual(@as(usize, @intFromBool(!inside_out)), TestComplete.count(ent, "\n3DSOLID\n"));
        try std.testing.expectEqual(@as(usize, @intFromBool(inside_out)), TestComplete.count(ent, "\n70\n64\n71\n5\n72\n6\n"));
    }
}

test "complete export: with acis off a closed td85 is one 3DFACE per face, and its pentagon is ear clipped with its diagonals hidden" {
    for ([_]bool{ true, false }) |acis| {
        var c = TestCensus.init();
        defer c.deinit();
        c.acis = acis;
        _ = try c.layer(1, 1);
        const pts = [_][3]f64{ .{ 10, 0, 0 }, .{ 3.09, 9.51, 0 }, .{ -8.09, 5.88, 0 }, .{ -8.09, -5.88, 0 }, .{ 3.09, -9.51, 0 }, .{ 0, 0, 8 } };
        const ix = [_]u32{ 1, 5, 4, 3, 2, 1, 2, 6, 2, 3, 6, 3, 4, 6, 4, 5, 6, 5, 1, 6 };
        const faces = [_][2]u32{ .{ 5, 0 }, .{ 3, 5 }, .{ 3, 8 }, .{ 3, 11 }, .{ 3, 14 }, .{ 3, 17 } };
        const off = try c.s.node(156 + 24 * pts.len + 4 * ix.len + 8 * faces.len + 16 * 10, boundary_rep_node);
        const b = c.s.buf.items;
        for ([_]u32{ pts.len, ix.len, faces.len, 10 }, 0..) |n, i| std.mem.writeInt(u32, b[off + 140 + 4 * i ..][0..4], n, .little);
        for (pts, 0..) |p, i| for (p, 0..) |x, j| c.s.put(off + 156 + 24 * i + 8 * j, x);
        const ix_at = off + 156 + 24 * pts.len;
        for (ix, 0..) |x, i| std.mem.writeInt(u32, b[ix_at + 4 * i ..][0..4], x, .little);
        for (faces, 0..) |f, i| for (f, 0..) |x, j| std.mem.writeInt(u32, b[ix_at + 4 * ix.len + 8 * i + 4 * j ..][0..4], x, .little);
        try c.s.end();
        try c.finish(16, &.{});
        const t = try TestComplete.run(&c);
        defer t.deinit();
        const ent = t.ent.written();
        try std.testing.expectEqual(@as(usize, @intFromBool(acis)), TestComplete.count(ent, "\n3DSOLID\n"));
        try std.testing.expectEqual(@as(usize, if (acis) 0 else 8), TestComplete.count(ent, "\n3DFACE\n"));
        try std.testing.expectEqual(@as(usize, if (acis) 0 else 5), TestComplete.count(ent, "\n70\n0\n"));
        try std.testing.expectEqual(@as(usize, if (acis) 0 else 2), TestComplete.count(ent, "\n70\n12\n"));
        try std.testing.expectEqual(@as(usize, if (acis) 0 else 1), TestComplete.count(ent, "\n70\n13\n"));
        try std.testing.expectEqual(@as(usize, if (acis) 0 else 1), TestComplete.count(ent, "\n13\n3.090000\n23\n9.510000\n33\n0.000000\n70\n0\n"));
    }
}

test "complete export: in match mode a closed td85 on a visible Top/Plan layer is one 3DSOLID on the layer" {
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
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
    const t = try TestComplete.runPlan(&c, &.{}, mesh_document_entries, .match, false, null, true);
    defer t.deinit();
    const r = t.row(off).?;
    try std.testing.expectEqual(export_report.Status.fallback, r.status);
    try std.testing.expectEqualStrings("solid", r.representation.?);
    try std.testing.expectEqualStrings("L", r.layer.?);
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(t.ent.written(), "\n3DSOLID\n"));
}

test "complete export: a td85 after a td95 of a hidden class goes on the hidden layer, the td95 row is exact by its td85, and a mesh between them breaks the link" {
    for ([_]bool{ false, true }) |between| {
        var c = TestCensus.init();
        defer c.deinit();
        const hid = c.ref(try c.s.node(class_visibility.record_size, class_visibility.node_type), 50);
        std.mem.writeInt(i16, c.s.buf.items[hid + class_visibility.visibility_at ..][0..2], -1, .little);
        _ = try c.layer(1, 1);
        const csg = try c.s.node(332, 95);
        std.mem.writeInt(u16, c.s.buf.items[csg + 0x20 ..][0..2], 50, .little);
        _ = try c.s.node(151, 76);
        if (between) {
            _ = try c.mesh40(4, &test_mesh_quad, &test_mesh_quad_faces);
            try c.s.end();
        }
        const pts = [_][3]f64{ .{ 0, 0, 0 }, .{ 10, 0, 0 }, .{ 5, 5, 8 } };
        const ix = [_]u32{ 1, 2, 3 };
        const off = try c.s.node(156 + 24 * pts.len + 4 * ix.len + 8 + 16, boundary_rep_node);
        const b = c.s.buf.items;
        for ([_]u32{ pts.len, ix.len, 1, 1 }, 0..) |n, i| std.mem.writeInt(u32, b[off + 140 + 4 * i ..][0..4], n, .little);
        for (pts, 0..) |p, i| for (p, 0..) |x, j| c.s.put(off + 156 + 24 * i + 8 * j, x);
        const ix_at = off + 156 + 24 * pts.len;
        for (ix, 0..) |x, i| std.mem.writeInt(u32, b[ix_at + 4 * i ..][0..4], x, .little);
        std.mem.writeInt(u32, b[ix_at + 4 * ix.len ..][0..4], 3, .little);
        try c.s.end();
        try c.finish(64, &.{});
        const t = try TestComplete.runClasses(&c, &.{.{ 50, hid, "H" }});
        defer t.deinit();
        const r = t.row(off).?;
        try std.testing.expectEqual(export_report.Status.fallback, r.status);
        try std.testing.expectEqual(!between, std.mem.endsWith(u8, r.layer.?, " (hidden)"));
        const r95 = t.row(csg).?;
        try std.testing.expectEqual(if (between) export_report.Status.omitted else .exact, r95.status);
        if (!between) try std.testing.expectEqualStrings("by_td85", r95.representation.?);
    }
}

test "complete export: a td85 on a hidden design layer is unreached with hidden_layer in match mode" {
    var c = TestCensus.init();
    defer c.deinit();
    const lay = try c.layer(1, 1);
    std.mem.writeInt(i16, c.s.buf.items[lay + layer_hidden_at ..][0..2], -1, .little);
    const off = try c.s.node(156, boundary_rep_node);
    try c.s.end();
    try c.s.end();
    try c.finish(16, &.{});
    const t = try TestComplete.runWith(&c, &.{}, mesh_document_entries, .match, false);
    defer t.deinit();
    const r = t.row(off).?;
    try std.testing.expectEqual(export_report.Status.unreached, r.status);
    try std.testing.expect(std.mem.endsWith(u8, r.detail.?, ": hidden_layer"));
}

test "wallArcOutline: each 90 degree arc of a curved wall component becomes 8 chords" {
    const n = 6;
    var buf = [_]u8{0} ** (144 + 36 * n);
    std.mem.writeInt(u32, buf[0..4], buf.len, .little);
    buf[25] = 21;
    const r = 0.5 * std.math.sqrt2;
    const v = [n][3]f64{ .{ 0, 100, vt_corner }, .{ 100 * r, 100 * r, vt_radius }, .{ 100, 0, vt_corner }, .{ 110, 0, vt_corner }, .{ 110 * r, 110 * r, vt_radius }, .{ 0, 110, vt_corner } };
    for (v, 0..) |p, i| {
        const b = 144 + 36 * i;
        std.mem.writeInt(u64, buf[b..][0..8], @bitCast(p[1]), .little);
        std.mem.writeInt(u64, buf[b + 8 ..][0..8], @bitCast(p[0]), .little);
        buf[b + 17] = @intFromFloat(p[2]);
    }
    buf[144 + 36 * (n - 1) + 16] = 0x80;
    var q: [64]Pt = undefined;
    const e = Edge{ .owner = 0, .off = 0, .td = 21, .size = buf.len };
    const o = wallArcOutline(&buf, e, 1, &q).?;
    try std.testing.expectEqual(@as(usize, 19), o.len);
    const a1 = std.math.degreesToRadians(78.75);
    try std.testing.expectApproxEqAbs(100 * @cos(a1), o[1].x, 1e-9);
    try std.testing.expectApproxEqAbs(100 * @sin(a1), o[1].y, 1e-9);
    for (o[1..8]) |p| try std.testing.expectApproxEqAbs(@as(f64, 100), std.math.hypot(p.x, p.y), 1e-9);
    for (o[10..17]) |p| try std.testing.expectApproxEqAbs(@as(f64, 110), std.math.hypot(p.x, p.y), 1e-9);
    try std.testing.expectEqual(o[0], o[18]);
}

test "wallPatternHatch: a white bitmap-pattern wall component that is not 4 corners is a HATCH, its arcs as arc edges" {
    var classes = std.AutoHashMap(u16, usize).init(std.testing.allocator);
    defer classes.deinit();
    // Class 0 is the node itself: its +80 holds no forced bit, so the node's own fields count.
    try classes.put(0, 0);
    var q: [64]Pt = undefined;
    // A 5-corner polygon: a HATCH outline of 6 points. 4 corners are wallPatternSolid's.
    for ([_]struct { usize, u16, i32, bool }{
        .{ 5, mask_fill, 43, true },
        .{ 4, mask_fill, 43, false },
        .{ 5, mask_fill, 1, false },
        .{ 5, mask_fill, 72, false },
        .{ 5, 0x0101, 43, false },
    }) |x| {
        var buf = [_]u8{0} ** (144 + 16 * 5);
        const size = 144 + 16 * x[0];
        std.mem.writeInt(u32, buf[0..4], @intCast(size), .little);
        buf[25] = 5;
        buf[141] = 1;
        std.mem.writeInt(i32, buf[0x50..][0..4], 2, .little);
        std.mem.writeInt(u16, buf[0x58..][0..2], x[1], .little);
        std.mem.writeInt(i32, buf[0x64..][0..4], x[2], .little);
        const v = [5][2]f64{ .{ 0, 0 }, .{ 100, 0 }, .{ 100, 10 }, .{ 50, 15 }, .{ 0, 10 } };
        for (v[0..x[0]], 0..) |p, i| {
            std.mem.writeInt(u64, buf[144 + 16 * i ..][0..8], @bitCast(p[1]), .little);
            std.mem.writeInt(u64, buf[144 + 16 * i + 8 ..][0..8], @bitCast(p[0]), .little);
        }
        const e = Edge{ .owner = 0, .off = 0, .td = 5, .size = size };
        const o = wallPatternHatch(&buf, e, 1, &classes, &q);
        try std.testing.expectEqual(x[3], o != null);
        if (o) |h| try std.testing.expectEqual(@as(usize, 6), h.len);
    }
    // A quarter ring of radius 100 to 110, as wallArcOutline's: two arc edges, the inner one clockwise.
    const n = 6;
    var buf = [_]u8{0} ** (144 + 36 * n);
    std.mem.writeInt(u32, buf[0..4], buf.len, .little);
    buf[25] = 21;
    std.mem.writeInt(i32, buf[0x50..][0..4], 2, .little);
    std.mem.writeInt(u16, buf[0x58..][0..2], mask_fill, .little);
    std.mem.writeInt(i32, buf[0x64..][0..4], 50, .little);
    const r = 0.5 * std.math.sqrt2;
    const v = [n][3]f64{ .{ 0, 100, vt_corner }, .{ 100 * r, 100 * r, vt_radius }, .{ 100, 0, vt_corner }, .{ 110, 0, vt_corner }, .{ 110 * r, 110 * r, vt_radius }, .{ 0, 110, vt_corner } };
    for (v, 0..) |p, i| {
        const b = 144 + 36 * i;
        std.mem.writeInt(u64, buf[b..][0..8], @bitCast(p[1]), .little);
        std.mem.writeInt(u64, buf[b + 8 ..][0..8], @bitCast(p[0]), .little);
        buf[b + 17] = @intFromFloat(p[2]);
    }
    buf[144 + 36 * (n - 1) + 16] = 0x80;
    const e = Edge{ .owner = 0, .off = 0, .td = 21, .size = buf.len };
    const o = wallPatternHatch(&buf, e, 1, &classes, &q).?;
    try std.testing.expectEqual(@as(usize, 5), o.len);
    var out: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer out.deinit();
    var gen = HandleGen{};
    try emitHatch(&out.writer, "0", o, 0, white_pattern_fill, &gen, 0x1f);
    const t = out.written();
    try std.testing.expect(std.mem.indexOf(u8, t, "\n62\n255\n100\nAcDbHatch\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, t, "\n93\n4\n72\n2\n10\n0.000000000\n20\n0.000000000\n40\n100.000000000\n50\n270.000000000\n51\n360.000000000\n73\n0\n72\n1\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, t, "\n72\n2\n10\n0.000000000\n20\n0.000000000\n40\n110.000000000\n50\n0.000000000\n51\n90.000000000\n73\n1\n72\n1\n") != null);
}

test "wallLineWrapper: a td11 in a wall that holds a td11 wraps the wall's lines, and a td11 that holds only lines does not" {
    var s = TestStream{};
    defer s.deinit();
    _ = try s.node(128, 31);
    _ = try s.node(min_node_size, 68);
    const wrapper = try s.node(min_node_size, 11);
    _ = try s.node(min_node_size, 11);
    _ = try s.node(136, 2);
    try s.end();
    try s.end();
    const lines = try s.node(min_node_size, 11);
    _ = try s.node(136, 2);
    try s.end();
    try s.end();
    try s.end();
    var tree = try parseTree(std.testing.allocator, s.buf.items);
    defer testFreeTree(&tree);
    try std.testing.expect(wallLineWrapper(&tree, wrapper));
    try std.testing.expect(!wallLineWrapper(&tree, lines));
}

test "wallInlineRepeat: a wall component after its outline copy is drawn, and a second copy of it is a repeat" {
    var s = TestStream{};
    defer s.deinit();
    _ = try s.node(128, 31);
    _ = try s.node(min_node_size, 68);
    _ = try s.node(min_node_size, 11);
    _ = try testFilledPolygon(&s, 5, .{ 0, 20, 100, 30 }, mask_fill, 0, 0);
    try s.end();
    var copies: [3]usize = undefined;
    for (&copies, [_]u8{ 6, 1, 1 }) |*off, flag| {
        off.* = try testFilledPolygon(&s, 5, .{ 0, 0, 100, 10 }, mask_fill, 0, 0);
        s.buf.items[off.* + 0x63] = flag;
    }
    try s.end();
    try s.end();
    var tree = try parseTree(std.testing.allocator, s.buf.items);
    defer testFreeTree(&tree);
    try std.testing.expect(!wallInlineRepeat(s.buf.items, &tree, copies[1], 5));
    try std.testing.expect(wallInlineRepeat(s.buf.items, &tree, copies[2], 5));
}

test "wallOutline and wallMask: bit 0x02 of +0x63 marks the outline, and only a white component with fill pattern 1 gets a mask" {
    var s = TestStream{};
    defer s.deinit();
    _ = try s.node(128, 31);
    var classes = std.AutoHashMap(u16, usize).init(std.testing.allocator);
    defer classes.deinit();
    try classes.put(0, 0);
    var q: [8]Pt = undefined;
    for ([_]struct { u8, u16, i32, bool, bool }{
        .{ 6, mask_fill, 1, true, true },
        .{ 2, mask_fill, 1, true, true },
        .{ 4, mask_fill, 1, false, true },
        .{ 1, mask_fill, 1, false, true },
        .{ 1, 0x0101, 1, false, false },
        .{ 1, mask_fill, 3, false, false },
    }) |x| {
        const off = try testFilledPolygon(&s, 5, .{ 0, 0, 100, 10 }, x[1], 0, 0);
        s.buf.items[off + 0x63] = x[0];
        std.mem.writeInt(i32, s.buf.items[off + 0x64 ..][0..4], x[2], .little);
        const e = Edge{ .owner = 0, .off = off, .td = 5, .size = std.mem.readInt(u32, s.buf.items[off..][0..4], .little) };
        try std.testing.expectEqual(x[3], wallOutline(s.buf.items, e));
        try std.testing.expectEqual(x[4], wallMask(s.buf.items, e, 1, &classes, &q) != null);
    }
    const line = try s.node(136, 2);
    s.buf.items[line + 0x63] = 6;
    try std.testing.expect(!wallOutline(s.buf.items, .{ .owner = 0, .off = line, .td = 2, .size = 136 }));
}

test "complete export: a group whose only member is omitted keeps its block and INSERT" {
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    _ = try c.container(11, 2);
    const empty_mesh = try c.container(40, 3);
    try c.s.end();
    try c.s.end();
    try c.finish(16, &.{});
    const t = try TestComplete.run(&c);
    defer t.deinit();
    const m = t.row(empty_mesh).?;
    try std.testing.expectEqual(export_report.Status.omitted, m.status);
    try std.testing.expect(m.block != null);
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(t.ent.written(), "0\nINSERT\n"));
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(t.blks.written(), "0\nBLOCK\n"));
}

test "complete export: skip keeps the cause of higher rank in either order" {
    const U = Complete.Unreached;
    const order = [_]U{ .layer_not_exported, .hidden_layer, .hidden_class, .plan_layer, .alternate_2d, .unrepresentable_transform, .degenerate_transform, .nonfinite_transform, .malformed_node, .recursive_block };
    for (order, 0..) |x, i| try std.testing.expectEqual(@as(u8, @intCast(i + 1)), Complete.rank(x));
    for ([_]U{ .unplaced_definition, .no_place, .not_walked }) |x| try std.testing.expectEqual(@as(u8, 0), Complete.rank(x));
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    try c.s.end();
    try c.finish(16, &.{});
    const t = try TestComplete.run(&c);
    defer t.deinit();
    for (order) |x| for (order) |y| {
        t.cx.skipped.clearRetainingCapacity();
        try t.cx.skip(7, x);
        try std.testing.expectEqual(x != y and Complete.rank(y) > Complete.rank(x), try t.cx.raise(7, y));
        const want = if (Complete.rank(y) > Complete.rank(x)) y else x;
        try std.testing.expectEqual(want, t.cx.skipped.get(7).?);
    };
}

test "complete export: off layers are off, a block entity goes on 0 (hidden), and the extents leave their entities out" {
    var ext: [3][4]f64 = undefined;
    for ([_]struct { bool, TestComplete.Hidden }{ .{ false, .archive }, .{ true, .archive }, .{ true, .match } }, &ext) |x, *bb| {
        var c = TestCensus.init();
        defer c.deinit();
        const co = try c.s.node(class_visibility.record_size, class_visibility.node_type);
        std.mem.writeInt(i16, c.s.buf.items[co + class_visibility.visibility_at ..][0..2], -1, .little);
        try testArchiveCensus(&c, x[0]);
        const t = try TestComplete.runWith(&c, &.{.{ 50, co, "H" }}, mesh_document_entries, x[1], false);
        defer t.deinit();
        const ent = t.ent.written();
        const blk = t.blks.written();
        try std.testing.expectEqual(@as(usize, 0), TestComplete.count(ent, "\n60\n1\n"));
        try std.testing.expectEqual(@as(usize, 0), TestComplete.count(blk, "\n60\n1\n"));
        const archive = x[1] == .archive;
        // The class 50 box of definition 10.
        try std.testing.expectEqual(@as(usize, @intFromBool(archive)), TestComplete.count(blk, "\n8\n0 (hidden)\n"));
        // The class 50 box, and with a hidden layer its box and INSERT.
        const on_archive: usize = if (!archive or !x[0]) 0 else 3;
        try std.testing.expectEqual(on_archive, TestComplete.count(ent, "\n8\nL (hidden)\n"));
        for (t.lr.derived.items) |*D| try std.testing.expect(D.off);
        try std.testing.expectEqual(@as(usize, @intFromBool(archive)) * (1 + @as(usize, @intFromBool(x[0]))), t.lr.derived.items.len);
        bb.* = t.cx.bbox;
        try headerExtents(std.testing.allocator, t.cx.blocks.items, t.ext.prims.items, t.cx.placements.items, t.cx.place_off.items, bb, t.cx.ins_bbox, null);
    }
    for (ext[1..]) |bb| for (bb, ext[0]) |v, w| try std.testing.expectApproxEqAbs(w, v, 1e-9);
    try std.testing.expect(ext[0][0] > -1000 and ext[0][2] < 1000);
}

test "complete export: a layer view block holds the layer in world coordinates, and its INSERT carries the view matrix" {
    // A layer view matrix, rounded, with its translation.
    const m = [9]f64{ 0.5109, -0.1263, 0.8503, 0.8596, 0.0751, -0.5054, 0, 0.9891, 0.1469 };
    var view: [12]f64 = undefined;
    for (unitRows(m), 0..) |x, i| view[i] = x;
    view[9..12].* = .{ -8630.96, -592.64, -2697.78 };
    var plain: [4]f64 = undefined;
    for ([_]?[12]f64{ null, view }) |vw| {
        var c = TestCensus.init();
        defer c.deinit();
        try testArchiveCensus(&c, false);
        const t = try TestComplete.runView(&c, &.{}, mesh_document_entries, .archive, false, vw);
        defer t.deinit();
        const ent = t.ent.written();
        const blk = t.blks.written();
        var bb = t.cx.bbox;
        try headerExtents(std.testing.allocator, t.cx.blocks.items, t.ext.prims.items, t.cx.placements.items, t.cx.place_off.items, &bb, t.cx.ins_bbox, null);
        if (vw == null) {
            try std.testing.expectEqual(@as(usize, 0), TestComplete.count(blk, "\n2\nL (view)\n"));
            plain = bb;
            continue;
        }
        // Model space holds one entity, the INSERT of the view block, on the layer.
        try std.testing.expectEqual(@as(usize, 1), TestComplete.count(ent, "\nAcDbEntity\n"));
        try std.testing.expect(std.mem.startsWith(u8, ent, "0\nINSERT\n"));
        try std.testing.expect(std.mem.indexOf(u8, ent, "\n8\nL\n") != null);
        try std.testing.expectEqual(@as(usize, 0), TestComplete.count(blk, "\n330\n91\n"));
        const bi = t.cx.blocks.items.len - 1;
        try std.testing.expectEqualStrings("L (view)", t.cx.blocks.items[bi].name());
        var top: usize = 0;
        for (t.cx.placements.items) |p| {
            if (p.parent == null) {
                top += 1;
                try std.testing.expectEqual(bi, p.child);
            }
        }
        try std.testing.expectEqual(@as(usize, 1), top);
        // The INSERT places a block point p at p M + t.
        const pl = writtenPlacement(t.cx.placements.items[t.cx.placements.items.len - 1], &t.cx.blocks.items[bi]);
        for (0..9) |i| try std.testing.expectApproxEqAbs(view[i], pl.m[i], 1e-9);
        for (0..3) |i| try std.testing.expectApproxEqAbs(view[9 + i], pl.t[i] * pl.k, 1e-6);
        try std.testing.expect(bb[0] <= bb[2]);
        try std.testing.expect(@abs(bb[0] - plain[0]) > 1);
        // The UCS named after the layer has the rows of M as its X and Y axes and t as its origin.
        try std.testing.expectEqual(@as(usize, 1), t.cx.ucs.items.len);
        var tw: std.Io.Writer.Allocating = .init(std.testing.allocator);
        defer tw.deinit();
        try writeTables(&tw.writer, &.{}, &.{}, t.cx.ucs.items, bb, true, true, 0);
        const tables = tw.written();
        const at = std.mem.indexOf(u8, tables, "\n100\nAcDbUCSTableRecord\n2\nL\n70\n0\n").?;
        var it = std.mem.splitScalar(u8, tables[at + 1 ..], '\n');
        var got: [12]f64 = undefined;
        var n: usize = 0;
        while (it.next()) |code| {
            const val = it.next() orelse break;
            const g = std.fmt.parseInt(u16, std.mem.trim(u8, code, " "), 10) catch continue;
            const slot: ?usize = switch (g) {
                10, 20, 30 => 9 + (g - 10) / 10,
                11, 21, 31 => (g - 11) / 10,
                12, 22, 32 => 3 + (g - 12) / 10,
                else => null,
            };
            if (slot) |i| {
                got[i] = try std.fmt.parseFloat(f64, val);
                n += 1;
            }
            if (g == 79) break;
        }
        try std.testing.expectEqual(@as(usize, 9), n);
        for (0..6) |i| try std.testing.expectApproxEqAbs(view[i], got[i], 1e-12);
        for (0..3) |i| try std.testing.expectApproxEqAbs(view[9 + i] * t.cx.k, got[9 + i], 1e-6);
    }
}

test "complete export: a Top/Plan view matrix writes no view block, and a hidden layer's view INSERT goes on its off layer" {
    const turn = [12]f64{ 0, 1, 0, -1, 0, 0, 0, 0, 1, 0, 0, 0 };
    for ([_]struct { [12]f64, bool }{ .{ .{ 1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0 }, false }, .{ turn, true } }) |x| {
        var c = TestCensus.init();
        defer c.deinit();
        try testArchiveCensus(&c, false);
        if (x[1]) for (c.tree.td, c.tree.off) |td, off| {
            if (td == 31) std.mem.writeInt(i16, c.s.buf.items[off + layer_hidden_at ..][0..2], -1, .little);
        };
        const t = try TestComplete.runView(&c, &.{}, mesh_document_entries, .archive, false, x[0]);
        defer t.deinit();
        const ent = t.ent.written();
        if (!x[1]) {
            try std.testing.expectEqual(@as(usize, 0), TestComplete.count(t.blks.written(), "\n2\nL (view)\n"));
            try std.testing.expectEqual(@as(usize, 0), TestComplete.count(ent, "\n2\nL (view)\n"));
            try std.testing.expectEqual(@as(usize, 0), t.cx.ucs.items.len);
            continue;
        }
        try std.testing.expectEqual(@as(usize, 1), TestComplete.count(ent, "\nAcDbEntity\n"));
        try std.testing.expect(std.mem.indexOf(u8, ent, "\n8\nL (hidden)\n") != null);
        try std.testing.expectEqual(@as(usize, 0), t.layers.items[0].written);
        var archive: ?*const DxfLayer = null;
        for (t.lr.derived.items) |*D| if (std.mem.eql(u8, D.name(), "L (hidden)")) {
            archive = D;
        };
        try std.testing.expect(archive.?.off);
        try std.testing.expectEqual(@as(usize, 1), archive.?.types[31]);
    }
}

test "tableHidden: a layer table entry is off when every entity on it comes from a hidden design layer" {
    for ([_]struct { bool, bool, bool, bool, bool }{
        // hidden, from_hidden, from_visible, design result, derived result
        .{ false, false, false, false, false },
        .{ true, false, false, true, false },
        .{ true, true, false, true, true },
        .{ true, true, true, false, false },
        .{ false, true, false, false, true },
        .{ false, false, true, false, false },
        .{ true, false, true, false, false },
        .{ false, true, true, false, false },
    }) |x| {
        const L = DxfLayer{ .hidden = x[0], .from_hidden = x[1], .from_visible = x[2] };
        try std.testing.expectEqual(x[3], L.tableHidden(false));
        try std.testing.expectEqual(x[4], L.tableHidden(true));
    }
}

test "Tree.walk: pre-order over 300 siblings and a chain nested to the depth cap, and skip leaves a subtree out" {
    var s = TestStream{};
    defer s.deinit();
    _ = try s.node(min_node_size, 31);
    for (0..300) |_| {
        _ = try s.node(min_node_size, 11);
        _ = try s.node(min_node_size, 2);
        try s.end();
    }
    for (0..max_tree_depth - 1) |_| _ = try s.node(min_node_size, 11);
    _ = try s.node(min_node_size, 2);
    for (0..max_tree_depth - 1) |_| try s.end();
    try s.end();
    const a = std.testing.allocator;
    var tree = try parseTree(a, s.buf.items);
    defer testFreeTree(&tree);
    const root = tree.by_off.get(0).?;
    var n: usize = 0;
    var last: u32 = root;
    var it = tree.walk(root);
    while (it.next_()) |i| {
        try std.testing.expect(i >= last);
        last = i;
        n += 1;
    }
    // `walk` returns the nodes below the root and leaves the root out.
    var all: usize = 0;
    for (tree.parent, 0..) |_, i| {
        if (i == root) continue;
        var p: u32 = @intCast(i);
        while (p != Tree.no_node and p != root) p = tree.parent[p];
        all += @intFromBool(p == root);
    }
    try std.testing.expect(all > 2 * max_tree_depth);
    try std.testing.expectEqual(all, n);
    // Skipping each td11 child of the root leaves the root and its td0 end nodes.
    var kept: usize = 0;
    var sk = tree.walk(root);
    while (sk.next_()) |i| {
        if (tree.td[i] == 11) {
            sk.skip();
            continue;
        }
        try std.testing.expectEqual(root, tree.parent[i]);
        kept += 1;
    }
    try std.testing.expect(kept < 10);
}

test "pluginDraws2d, drawnDefinitionGroup and PluginProbe find a 2D node after 300 siblings and under groups nested to the depth cap" {
    for ([_]bool{ false, true }) |deep| {
        var c = TestCensus.init();
        defer c.deinit();
        _ = try c.layer(1, 1);
        const pi = try c.s.node(336, parametric_node);
        for (test_identity, 0..) |x, i| c.s.put(pi + 240 + 8 * i, x);
        const n: usize = if (deep) max_tree_depth - 2 else 300;
        for (0..n) |k| {
            _ = try c.container(11, 0);
            if (!deep) {
                if (k == n - 1) _ = try testCompleteLine(&c, 0, 0, 10, 0);
                try c.s.end();
            }
        }
        if (deep) {
            _ = try testCompleteLine(&c, 0, 0, 10, 0);
            for (0..n) |_| try c.s.end();
        }
        try c.s.end();
        try c.s.end();
        _ = try c.container(16, 10);
        const grp = try c.container(11, 0);
        for (0..n) |k| {
            _ = try c.container(11, 0);
            if (!deep) {
                if (k == n - 1) _ = try testCompleteLine(&c, 0, 0, 10, 0);
                try c.s.end();
            }
        }
        if (deep) {
            _ = try testCompleteLine(&c, 0, 0, 10, 0);
            for (0..n) |_| try c.s.end();
        }
        try c.s.end();
        try c.s.end();
        try c.finish(16, &.{});
        const pii = c.tree.by_off.get(pi).?;
        try std.testing.expect(pluginDraws2d(&c.tree, c.s.buf.items, pii));
        try std.testing.expect(drawnDefinitionGroup(c.s.buf.items, &c.tree, grp, true));
        var tw = TestWalk.init();
        defer tw.deinit();
        var probe = PluginProbe{ .gpa = std.testing.allocator, .stream = c.s.buf.items, .tree = &c.tree, .ref_off = 0, .ref_entries = 0, .def_offs = &tw.def_offs, .points = &tw.points, .k = 1 };
        defer probe.deinit();
        try std.testing.expect(try probe.draws(pi, 0));
    }
}

test "readCsg and readCsgWire place a td34 sweep's result by its rotation and translation, and leave a mirror alone" {
    const a = std.testing.allocator;
    var tc = try testCylinder(testRot(2, 0), .{ 0, 0, 0 }, .{ 0, 0, 0 }, 10, 20, 16);
    defer tc.deinit();
    var s = TestStream{};
    defer s.deinit();
    const owner = try testCurvedStream(&s, tc.body, &.{ 0, 1 }, &.{ false, false }, &.{});
    try s.end();
    var tree = try parseTree(a, s.buf.items);
    defer testFreeTree(&tree);
    var why: CsgDecline = .no_result;
    var wd: WireDecline = .no_result;
    const local = (try readCsg(a, s.buf.items, &tree, owner, 2, &why)).?;
    defer freeCsg(a, local);
    var local_wire = (try readCsgWire(a, s.buf.items, &tree, owner, 2, &wd)).?;
    defer local_wire.deinit(a);

    s.buf.items[owner + 25] = 34;
    for ([_][12]f64{
        .{ 1, 0, 0, 0, 0, 1, 0, -1, 0, 1, 2, 3 },
        .{ 1, 0, 0, 0, 0, 1, 0, 1, 0, 1, 2, 3 },
    }, [_]bool{ true, false }) |m, turned| {
        for (m, 0..) |x, i| s.put(owner + 204 + 8 * i, x);
        var t34 = try parseTree(a, s.buf.items);
        defer testFreeTree(&t34);
        const placed = (try readCsg(a, s.buf.items, &t34, owner, 2, &why)).?;
        defer freeCsg(a, placed);
        var wire = (try readCsgWire(a, s.buf.items, &t34, owner, 2, &wd)).?;
        defer wire.deinit(a);
        const want = struct {
            pub fn at(p: [3]f64, turn: bool) [3]f64 {
                return if (turn) .{ p[0] + 2, -p[2] + 4, p[1] + 6 } else p;
            }
        };
        for (local, placed) |l, p| for (l.v, p.v) |q, got| {
            for (want.at(q, turned), got) |x, y| try std.testing.expectApproxEqAbs(x, y, 1e-9);
        };
        for (local_wire.pts, wire.pts) |q, got| {
            for (want.at(q, turned), got) |x, y| try std.testing.expectApproxEqAbs(x, y, 1e-9);
        }
    }
}

test "complete export: a td24 extrude that the spline writer declines keeps its exact faceted row and writes the cause as a diagnostic" {
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    const ex = try c.s.extrude(.{ 0, 0, 0 });
    _ = try c.s.lattice(&.{ .{ 0, 0, 0 }, .{ 10, 0, 0 }, .{ 10, 10, 0 }, .{ 0, 10, 0 } }, .{ 0, 0, 5 });
    _ = try c.s.profile(&.{ .{ 0, 0, vt_corner }, .{ 10, 0, vt_cubic }, .{ 10, 10, vt_corner }, .{ 0, 10, vt_corner } });
    try c.s.end();
    try c.finish(16, &.{});
    const t = try TestComplete.runWith(&c, &.{}, mesh_document_entries, .archive, true);
    defer t.deinit();
    const r = t.row(ex).?;
    try std.testing.expectEqualStrings("solid", r.representation.?);
    try std.testing.expectEqual(export_report.Status.exact, r.status);
    try std.testing.expectEqual([2]usize{ 0, 1 }, t.cx.spline_count.td24);
    const d = try testCompleteDiag(t, .spline_solid_declined, ex);
    try std.testing.expectEqualStrings("cubic_vertex", d.detail.?);
    try std.testing.expectEqual(@as(?export_report.Reason, null), d.reason);
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(t.rep.written(), "\"code\":\"spline_solid_declined\""));
}

test "complete export: a closed polyline of corners and a bezier vertex in a symbol block is a SPLINE, as on a layer" {
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    _ = try testCompleteInst(&c, 10, test_identity, .{ 0, 0, 0 });
    try c.s.end();
    _ = try c.container(16, 10);
    const curve = try c.s.profile(&.{ .{ 20, 0, vt_bezier }, .{ 40, 0, vt_corner }, .{ 40, 20, vt_corner }, .{ 20, 20, vt_corner } });
    std.mem.writeInt(i32, c.s.buf.items[curve + 0x50 ..][0..4], 2, .little);
    for ([4]f64{ 20, 20, 0, 40 }, 0..) |v, i| c.s.put(curve + 104 + 8 * i, v);
    try c.s.end();
    try c.finish(16, &.{});
    const t = try TestComplete.run(&c);
    defer t.deinit();
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(t.blks.written(), "0\nSPLINE\n"));
    try std.testing.expectEqual(@as(usize, 0), t.diags(.approximated_2d));
}

test "complete export: a closed polyline of corners and a bezier vertex in a plug-in is a SPLINE, as on a layer" {
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    const pi = try c.s.node(336, parametric_node);
    for (test_identity, 0..) |x, i| c.s.put(pi + 240 + 8 * i, x);
    const curve = try c.s.profile(&.{ .{ 20, 0, vt_bezier }, .{ 40, 0, vt_corner }, .{ 40, 20, vt_corner }, .{ 20, 20, vt_corner } });
    std.mem.writeInt(i32, c.s.buf.items[curve + 0x50 ..][0..4], 2, .little);
    for ([4]f64{ 20, 20, 0, 40 }, 0..) |v, i| c.s.put(curve + 104 + 8 * i, v);
    try c.s.end();
    try c.finish(16, &.{});
    const t = try TestComplete.runWith(&c, &.{.{ 0, 0, "C" }}, mesh_document_entries, .archive, false);
    defer t.deinit();
    const all = try std.mem.concat(std.testing.allocator, u8, &.{ t.ent.written(), t.blks.written() });
    defer std.testing.allocator.free(all);
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(all, "0\nSPLINE\n"));
    try std.testing.expectEqual(@as(usize, 0), t.diags(.approximated_2d));
}

test "complete export: a polyline whose bezier or cubic vertices no spline form takes is written and named approximated_2d" {
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    // Closed, with a cubic vertex among corners: no spline form, drawn as corners.
    const mixed = try c.s.profile(&.{ .{ 0, 0, vt_corner }, .{ 10, 0, vt_cubic }, .{ 10, 10, vt_corner }, .{ 0, 10, vt_corner } });
    // Closed, 3 corners and a bezier vertex: a SPLINE.
    const curve = try c.s.profile(&.{ .{ 20, 0, vt_bezier }, .{ 40, 0, vt_corner }, .{ 40, 20, vt_corner }, .{ 20, 20, vt_corner } });
    // Corners only.
    const plain = try c.s.profile(&.{ .{ 50, 0, vt_corner }, .{ 60, 0, vt_corner }, .{ 60, 10, vt_corner } });
    // Own line style 2, and the header box (top, left, bottom, right) around the vertices.
    for ([_]usize{ mixed, curve, plain }, [_][4]f64{ .{ 10, 0, 0, 10 }, .{ 20, 20, 0, 40 }, .{ 10, 50, 0, 60 } }) |o, box| {
        std.mem.writeInt(i32, c.s.buf.items[o + 0x50 ..][0..4], 2, .little);
        for (box, 0..) |v, i| c.s.put(o + 104 + 8 * i, v);
    }
    // Declined (no header box): it writes nothing, so it gets no approximated_2d row.
    const declined = try c.s.profile(&.{ .{ 70, 0, vt_corner }, .{ 80, 0, vt_cubic }, .{ 80, 10, vt_corner } });
    std.mem.writeInt(i32, c.s.buf.items[declined + 0x50 ..][0..4], 2, .little);
    try c.s.end();
    try c.finish(16, &.{});
    const t = try TestComplete.run(&c);
    defer t.deinit();
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(t.ent.written(), "0\nSPLINE\n"));
    try std.testing.expectEqual(@as(usize, 1), t.diags(.approximated_2d));
    const d = try testCompleteDiag(t, .approximated_2d, mixed);
    try std.testing.expectEqualStrings("curve_as_corners", d.detail.?);
    try std.testing.expectEqual(@as(?export_report.Reason, null), d.reason);
    try std.testing.expectEqual(@as(usize, 1), TestComplete.count(t.rep.written(), "\"approximated_2d\":1"));
    try std.testing.expectEqual(@as(usize, 1), t.cx.c.declined_2d);
    _ = try testCompleteDiag(t, .declined_2d, declined);
}

test "complete export: a 2D object grows the z range by the elevation of its design layer, and --match-vectorworks writes it at that elevation" {
    for ([_]TestComplete.Hidden{ .archive, .match }) |hidden| {
        var c = TestCensus.init();
        defer c.deinit();
        const lay = try c.layer(1, 1);
        c.s.put(lay + layer_name_offsets[0] - layer_z_before_name, 49.25);
        _ = try testCompleteLine(&c, 0, 0, 10, 0);
        const framed = try testCompleteLine(&c, 0, 5, 10, 5);
        c.s.buf.items[framed + 53] = 0x80;
        try c.s.end();
        try c.finish(16, &.{});
        const t = try TestComplete.runWith(&c, &.{}, mesh_document_entries, hidden, false);
        defer t.deinit();
        const match = hidden == .match;
        try std.testing.expectEqual(@as(usize, 1), TestComplete.count(t.ent.written(), if (match) "\n30\n49.250000\n11\n10.000000\n21\n0.000000\n31\n49.250000\n" else "\n30\n0.0\n11\n10.000000\n21\n0.000000\n31\n0.0\n"));
        try std.testing.expectEqual(@as(usize, 1), TestComplete.count(t.ent.written(), "\n30\n0.0\n11\n10.000000\n21\n5.000000\n31\n0.0\n"));
        try std.testing.expectEqual([2]f64{ 49.25, 49.25 }, t.cx.zr);
    }
}

test "complete export: planZ leaves out the plan of a roof that has a 3D body and a node on a working plane" {
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    const roof = c.ref(try c.s.node(309, 71), 2);
    const plan = try testCompleteLine(&c, 0, 0, 10, 0);
    try c.s.end();
    const free = try testCompleteLine(&c, 0, 5, 10, 5);
    const framed = try testCompleteLine(&c, 0, 9, 10, 9);
    c.s.buf.items[framed + 53] = 0x80;
    try c.s.end();
    try c.finish(16, &.{});
    const t = try TestComplete.runWith(&c, &.{}, mesh_document_entries, .match, false);
    defer t.deinit();
    t.cx.has3d[t.cx.tree.by_off.get(roof).?] = true;
    const L = DxfLayer{};
    const none = [2]f64{ std.math.inf(f64), -std.math.inf(f64) };
    for ([_]usize{ plan, framed }) |off| {
        t.cx.zr = none;
        t.cx.planZ(&L, 49.25, off);
        try std.testing.expectEqual(none, t.cx.zr);
    }
    t.cx.planZ(&L, 49.25, free);
    try std.testing.expectEqual([2]f64{ 49.25, 49.25 }, t.cx.zr);
}

test "complete export: a roof's box is written once when a td5 polygon repeats its corners, and the roof's height grows the z range" {
    for ([_]TestComplete.Hidden{ .archive, .match }) |hidden| {
        var c = TestCensus.init();
        defer c.deinit();
        _ = try c.layer(1, 1);
        const roof = c.ref(try c.s.node(309, 71), 2);
        for ([_][2]f64{ .{ 180, 5000 }, .{ 188, 4000 }, .{ 222, 577.35 }, .{ 230, 1000 } }) |f| c.s.put(roof + @as(usize, @intFromFloat(f[0])), f[1]);
        const b = try c.s.node(188, 3);
        c.s.put(b + 164, 1);
        c.s.put(b + 172, 5000);
        c.s.put(b + 180, 4000);
        const g = try c.s.node(144 + 4 * 16, 5);
        c.s.buf.items[g + 141] = 1;
        std.mem.writeInt(u16, c.s.buf.items[g + 142 ..][0..2], 4, .little);
        c.s.put(g + 104, 4000);
        c.s.put(g + 128, 5000);
        for ([_][2]f64{ .{ 4000, 5000 }, .{ 4000, 0 }, .{ 0, 0 }, .{ 0, 5000 } }, 0..) |yx, v| {
            c.s.put(g + 144 + 16 * v, yx[0]);
            c.s.put(g + 152 + 16 * v, yx[1]);
        }
        try c.s.end();
        try c.s.end();
        try c.finish(16, &.{});
        try std.testing.expect(roofBoxRepeat(c.s.buf.items, &c.tree, g, 5));
        c.s.put(g + 144, 3999);
        try std.testing.expect(!roofBoxRepeat(c.s.buf.items, &c.tree, g, 5));
        c.s.put(g + 144, 4000);
        const t = try TestComplete.runWith(&c, &.{}, mesh_document_entries, hidden, false);
        defer t.deinit();
        const match = hidden == .match;
        try std.testing.expectEqual(@as(usize, 1), TestComplete.count(t.ent.written(), "0\nPOLYLINE\n"));
        if (match) try std.testing.expectEqual(@as(usize, 1), TestComplete.count(t.ent.written(), "\n70\n129\n"));
        try std.testing.expectEqual(@as(f64, 0), t.cx.zr[0]);
        try std.testing.expectApproxEqAbs(@as(f64, 2309.4), t.cx.zr[1], 1e-9);
    }
}

test "complete export: a trim takes the hidden state of its td113 and a trim of another hidden class is omitted" {
    const a = std.testing.allocator;
    var c = TestCensus.init();
    defer c.deinit();
    const hid = c.ref(try c.s.node(class_visibility.record_size, class_visibility.node_type), 50);
    std.mem.writeInt(i16, c.s.buf.items[hid + class_visibility.visibility_at ..][0..2], -1, .little);
    const hl = try c.layer(1, 7);
    std.mem.writeInt(i16, c.s.buf.items[hl + layer_hidden_at ..][0..2], -1, .little);
    const sh = try testTrimmedFlat(&c, 0x200, &test_unit2);
    try c.s.end();
    _ = try c.layer(1, 8);
    const sv = try testTrimmedFlat(&c, 0x300, &test_unit2);
    std.mem.writeInt(u16, c.s.buf.items[sv[1] + 0x20 ..][0..2], 50, .little);
    try c.s.end();
    try c.finish(64, &.{});
    const t = try TestComplete.runClasses(&c, &.{.{ 50, hid, "H" }});
    defer t.deinit();
    const rh = t.row(sh[0]).?;
    try std.testing.expect(rh.hidden);
    const th = t.row(sh[1]).?;
    try std.testing.expectEqual(export_report.Status.fallback, th.status);
    try std.testing.expect(th.hidden);
    const tv = t.row(sv[1]).?;
    try std.testing.expectEqual(export_report.Status.omitted, tv.status);
    try std.testing.expectEqual(export_report.Reason.missing_topology, tv.reason.?);
    const want = try std.fmt.allocPrint(a, "trim of td113 {d}: different_hidden_state", .{sv[0]});
    defer a.free(want);
    try std.testing.expectEqualStrings(want, tv.detail.?);
}

test "help: the short usage fits a screen and names each command, and each command's help starts with its usage and ends with the exit status" {
    var lines: usize = 0;
    var it = std.mem.splitScalar(u8, short_usage, '\n');
    while (it.next()) |_| lines += 1;
    try std.testing.expect(lines <= 30);
    inline for (.{ "info", "strings", "media", "points", "dxf", "sections", "decode", "visible", "solid", "audit", "diff", "digests" }) |c| {
        try std.testing.expect(knownCommand(c));
        try std.testing.expect(std.mem.indexOf(u8, short_usage, "\n  " ++ c ++ " ") != null);
        const h = commandHelp(c);
        try std.testing.expect(std.mem.startsWith(u8, h, "usage: vwx-export " ++ c ++ " "));
        try std.testing.expect(std.mem.endsWith(u8, h, help_footer));
    }
    try std.testing.expectEqualStrings(short_usage, commandHelp("bogus"));
}

test "help: every flag that the dxf and points argument loop reads is in dxf --help or points --help" {
    const src = @embedFile("main.zig");
    const start = std.mem.indexOf(u8, src, "} else if (std.mem.eql(u8, cmd, \"points\") or std.mem.eql(u8, cmd, \"dxf\")) {").?;
    const end = start + std.mem.indexOf(u8, src[start..], "} else if (std.mem.eql(u8, cmd, \"solid\")) {").?;
    var at = start;
    var flags: usize = 0;
    while (std.mem.indexOfPos(u8, src[0..end], at, "\"--")) |q| {
        // A dialog option is named in the help as `<option>=<value>`, so `--vw-fills=0` is found
        // as `fills=0`; any other flag is found by its name up to the `=`.
        const dialog = std.mem.startsWith(u8, src[q + 1 ..], "--vw-");
        var e = q + 1;
        while (e < end and src[e] != '"' and (dialog or src[e] != '=')) e += 1;
        const flag = if (dialog) src[q + 1 + "--vw-".len .. e] else src[q + 1 .. e];
        at = e;
        flags += 1;
        if (std.mem.indexOf(u8, help_dxf, flag) == null and std.mem.indexOf(u8, help_points, flag) == null) {
            std.debug.print("not in dxf or points --help: {s}\n", .{flag});
            return error.TestUnexpectedResult;
        }
    }
    try std.testing.expect(flags >= 15);
}

test "commandArgs: flags in any position come after the paths, in order, and after -- every argument is a path" {
    const a = std.testing.allocator;
    const Case = struct { in: []const []const u8, want: []const []const u8, paths: usize };
    const cases = [_]Case{
        .{ .in = &.{ "in.vwx", "out.dxf", "--match-vectorworks" }, .want = &.{ "in.vwx", "out.dxf", "--match-vectorworks" }, .paths = 2 },
        .{ .in = &.{ "--match-vectorworks", "in.vwx", "out.dxf" }, .want = &.{ "in.vwx", "out.dxf", "--match-vectorworks" }, .paths = 2 },
        .{ .in = &.{ "--a", "in.vwx", "--b", "out.dxf", "--c" }, .want = &.{ "in.vwx", "out.dxf", "--a", "--b", "--c" }, .paths = 2 },
        .{ .in = &.{ "in.vwx", "-o", "out.dxf" }, .want = &.{ "in.vwx", "out.dxf", "-o" }, .paths = 2 },
        .{ .in = &.{ "--x", "--", "-lead.vwx", "--y" }, .want = &.{ "-lead.vwx", "--y", "--x" }, .paths = 2 },
        .{ .in = &.{ "-", "out.dxf" }, .want = &.{ "-", "out.dxf" }, .paths = 2 },
        .{ .in = &.{ "in.vwx", "-o" }, .want = &.{ "in.vwx", "-o" }, .paths = 1 },
        .{ .in = &.{}, .want = &.{}, .paths = 0 },
    };
    for (cases) |c| {
        var it = try commandArgs(a, c.in);
        defer a.free(it.items);
        try std.testing.expectEqual(c.want.len, it.items.len);
        try std.testing.expectEqual(c.paths, it.paths);
        for (c.want[0..c.paths]) |w| try std.testing.expectEqualStrings(w, it.path().?);
        try std.testing.expectEqual(@as(?[]const u8, null), it.path());
        for (c.want[c.paths..]) |w| try std.testing.expectEqualStrings(w, it.next().?);
        try std.testing.expectEqual(@as(?[]const u8, null), it.next());
    }
}

test "lengthFault: a VW token or a 2022-2026 VectorWorks <n> header gets the length check, a pre-2008 or tokenless header does not" {
    const head = struct {
        fn make(comptime token: []const u8, len: u32) [0x100]u8 {
            var d = [_]u8{0} ** 0x100;
            d[0x0D] = ' ';
            @memcpy(d[0x0E..][0..token.len], token);
            std.mem.writeInt(u32, d[0x54..][0..4], len, .big);
            return d;
        }
    };
    // A file of the declared length passes, and the same header on a shorter file is cut.
    for ([_][0x100]u8{ head.make("VectorWorks 217", 0x100), head.make("VectorWorks 228", 0x100), head.make("VW21.0.0 VW21.0.0", 0x100) }) |d| {
        try std.testing.expect(lengthFault(&d) == null);
        const cut = lengthFault(d[0..0xC0]).?;
        try std.testing.expectEqual(@as(u32, 0x100), cut.declared);
    }
    // Bytes appended to a 2023 document.
    const long = head.make("VectorWorks 217", 0xC0);
    try std.testing.expectEqual(@as(u32, 0xC0), lengthFault(&long).?.declared);
    // The pre-2008 layout and a header with no token are not checked.
    for ([_][0x100]u8{ head.make("VectorWorks 9", 0xC0), head.make("VectorWorks 11", 0xC0) }) |pre| {
        try std.testing.expect(lengthFault(&pre) == null);
    }
    const none = head.make("", 0xC0);
    try std.testing.expect(lengthFault(&none) == null);
    try std.testing.expectEqual(@as(u8, 2), exitStatus(error.LengthMismatch));
}

test "describe and knownCommand: file errors name the path and reason, and known commands are recognised" {
    var buf: [512]u8 = undefined;
    try std.testing.expectEqualStrings("missing.vwx: no such file or directory", describe(error.FileNotFound, "missing.vwx", &buf));
    try std.testing.expectEqualStrings("no such file or directory", describe(error.FileNotFound, "", &buf));
    try std.testing.expectEqualStrings("/root/out.dxf: permission denied", describe(error.AccessDenied, "/root/out.dxf", &buf));
    try std.testing.expectEqualStrings("out: is a directory", describe(error.IsDir, "out", &buf));
    try std.testing.expectEqualStrings("a.vwx/b.dxf: not a directory", describe(error.NotDir, "a.vwx/b.dxf", &buf));
    try std.testing.expectEqualStrings("the file is shorter than the 88-byte .vwx header, so it is not a .vwx document", describe(error.FileTooSmall, "stub.vwx", &buf));
    try std.testing.expect(knownCommand("info"));
    try std.testing.expect(knownCommand("dxf"));
    try std.testing.expect(knownCommand("digests"));
    try std.testing.expect(!knownCommand("bogus"));
}

test "cmdInfo, cmdStrings, cmdMedia and cmdPoints reject a file whose declared body start is past its end, and cmdStrings writes strings above 4096 bytes" {
    const gpa = std.testing.allocator;
    const io = std.testing.io;
    var sbuf: [256]u8 = undefined;
    var out = Out{ .io = io, .file = Io.File.stdout(), .buf = &sbuf };
    var bad: [0x100]u8 = @splat('A');
    try std.testing.expectError(error.BodyStartPastEndOfFile, cmdInfo(gpa, &out, &bad));
    try std.testing.expectError(error.BodyStartPastEndOfFile, cmdStrings(gpa, &out, &bad));
    try std.testing.expectError(error.BodyStartPastEndOfFile, cmdMedia(gpa, io, &out, &bad, "unused"));
    try std.testing.expectError(error.BodyStartPastEndOfFile, cmdPoints(gpa, io, &out, &bad, "unused.obj", .{}));
    var box_out: [4]f64 = undefined;
    try std.testing.expectError(error.BodyStartPastEndOfFile, cmdDxf(gpa, io, &out, &bad, "unused.dxf", .{ .extent_out = &box_out }));
    // Below 0x58 bytes (e.g. a 27-byte pre-2008 stub with bodyStart 0), cmdDxf returns
    // FileTooSmall (exit 1), whereas at 0x58 bytes or more it returns DecodeFailed (exit 2).
    var stub27 = [_]u8{0} ** 14 ++ "VectorWorks 9".*;
    try std.testing.expectError(error.FileTooSmall, cmdDxf(gpa, io, &out, &stub27, "unused.dxf", .{ .extent_out = &box_out }));
    try std.testing.expectEqual(@as(u8, 1), exitStatus(error.FileTooSmall));
    var cut88 = [_]u8{0} ** 0x58;
    try std.testing.expectError(error.DecodeFailed, cmdDxf(gpa, io, &out, &cut88, "unused.dxf", .{ .extent_out = &box_out }));
    try std.testing.expectEqual(@as(u8, 2), exitStatus(error.DecodeFailed));

    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();
    var f = try tmp.dir.createFile(io, "out.txt", .{});
    defer f.close(io);
    var doc = [_]u8{0} ** 0x100 ++ [_]u8{'x'} ** 5000;
    std.mem.writeInt(u32, doc[8..12], 148, .big);
    var fbuf: [256]u8 = undefined;
    var fout = Out{ .io = io, .file = f, .buf = &fbuf };
    try cmdStrings(gpa, &fout, &doc);
    try fout.flush();
    const got = try tmp.dir.readFileAlloc(io, "out.txt", gpa, .unlimited);
    defer gpa.free(got);
    try std.testing.expect(got.len > 5000);
}

test "checkOutputPath: a new file in a writable directory and an existing writable file pass; a directory, a missing or file parent, a new path ending in a separator, a read-only file and a read-only directory are refused and named" {
    const io = std.testing.io;
    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();
    const d = tmp.dir;
    (try d.createFile(io, "old.dxf", .{})).close(io);
    try d.createDir(io, "sub", .default_dir);
    try checkOutputPath(d, io, "new.dxf");
    try checkOutputPath(d, io, "sub/new.dxf");
    try checkOutputPath(d, io, "old.dxf");
    // The check creates nothing.
    try std.testing.expectError(error.FileNotFound, d.statFile(io, "new.dxf", .{}));
    try std.testing.expectError(error.FileNotFound, d.statFile(io, "sub/new.dxf", .{}));
    try std.testing.expectError(error.IsDir, checkOutputPath(d, io, "sub"));
    try std.testing.expectEqualStrings("sub", failed_path);
    try std.testing.expectError(error.FileNotFound, checkOutputPath(d, io, "missing/new.dxf"));
    try std.testing.expectEqualStrings("missing", failed_path);
    try std.testing.expectError(error.NotDir, checkOutputPath(d, io, "old.dxf/new.dxf"));
    try std.testing.expectError(error.IsDir, checkOutputPath(d, io, "newdir/"));
    try std.testing.expectEqualStrings("newdir/", failed_path);
    // Root may write anywhere, so the read-only cases hold for other users only.
    if (builtin.os.tag != .linux or std.os.linux.geteuid() == 0) return;
    (try d.createFile(io, "ro.dxf", .{ .permissions = .fromMode(0o444) })).close(io);
    try d.createDir(io, "ro", .fromMode(0o555));
    try std.testing.expectError(error.AccessDenied, checkOutputPath(d, io, "ro.dxf"));
    try std.testing.expectEqualStrings("ro.dxf", failed_path);
    try std.testing.expectError(error.AccessDenied, checkOutputPath(d, io, "ro/new.dxf"));
    try std.testing.expectEqualStrings("ro", failed_path);
}

test "version equals .version in build.zig.zon" {
    // The test reads build.zig.zon from the repository root, where `zig build test` runs; a run
    // from elsewhere that cannot read it skips.
    const a = std.testing.allocator;
    const zon = Dir.cwd().readFileAlloc(std.testing.io, "build.zig.zon", a, .unlimited) catch return error.SkipZigTest;
    defer a.free(zon);
    const key = ".version = \"";
    const at = (std.mem.indexOf(u8, zon, key) orelse return error.TestUnexpectedResult) + key.len;
    const end = std.mem.indexOfScalarPos(u8, zon, at, '"') orelse return error.TestUnexpectedResult;
    try std.testing.expectEqualStrings(zon[at..end], version);
}

