// SPDX-License-Identifier: Apache-2.0
//! The 2D DXF writer of the export. It reaches main.zig's names through the aliases below.

const std = @import("std");
const main = @import("main.zig");
const Allocator = main.Allocator;
const ArrayList = main.ArrayList;
const Decoded = main.Decoded;
const DefWalk = main.DefWalk;
const DimText = main.DimText;
const Dir = main.Dir;
const Io = main.Io;
const NODE_MAGIC = main.NODE_MAGIC;
const NodeLayout = main.NodeLayout;
const SnappyStats = main.SnappyStats;
const TestBody = main.TestBody;
const TestCensus = main.TestCensus;
const TestStream = main.TestStream;
const TestWalk = main.TestWalk;
const TestWire = main.TestWire;
const Tree = main.Tree;
const Z = main.Z;
const writeExtrusion = main.writeExtrusion;
const arialWidth = main.arialWidth;
const bsa = main.bsa;
const cc = main.cc;
const csg_tree_node = main.csg_tree_node;
const curved_max_points = main.curved_max_points;
const decodeChain = main.decodeChain;
const det3 = main.det3;
const dxf_read = main.dxf_read;
const emit3dSolidPen = main.emit3dSolidPen;
const emitLwPolyline = main.emitLwPolyline;
const emitModelFills = main.emitModelFills;
const emitPolyline = main.emitPolyline;
const fillPattern = main.fillPattern;
const holeContour = main.holeContour;
const linetype_gen = main.linetype_gen;
const matchSolidPen = main.matchSolidPen;
const min_node_size = main.min_node_size;
const normaliseLayout = main.normaliseLayout;
const nurbs_nodes = main.nurbs_nodes;
const objectLocus = main.objectLocus;
const onWorkingPlane = main.onWorkingPlane;
const parseTree = main.parseTree;
const readXtCurvedShells = main.readXtCurvedShells;
const readXtShells = main.readXtShells;
const rewriteShift = main.rewriteShift;
const solidFill = main.solidFill;
const testArcNode = main.testArcNode;
const testCsgNode = main.testCsgNode;
const testCurvedStream = main.testCurvedStream;
const testCylinder = main.testCylinder;
const testF64s = main.testF64s;
const testFilledPolygon = main.testFilledPolygon;
const testFreeTree = main.testFreeTree;
const testHalfCylinder = main.testHalfCylinder;
const testMul = main.testMul;
const testMultiPrism = main.testMultiPrism;
const testPlace = main.testPlace;
const testRbox = main.testRbox;
const testReadCurved = main.testReadCurved;
const testRot = main.testRot;
const testSabBox = main.testSabBox;
const testSabSurfaceAt = main.testSabSurfaceAt;
const testWireNode = main.testWireNode;
const testXt = main.testXt;
const testXtSab = main.testXtSab;
const test_plate = main.test_plate;
const test_tri = main.test_tri;
const test_wire = main.test_wire;
const unsup_nodes = main.unsup_nodes;
const writeObjects = main.writeObjects;
const writePolyface = main.writePolyface;
const writePolyline = main.writePolyline;

/// Decode the document body to the node stream.
///
/// Why this had to be written: `dxf` used to hand the **raw compressed** file to
/// `findDoubleRuns` and write whatever runs of doubles it found there. That is why
/// its output was noise on every real document - the geometry only exists after the
/// Snappy decode, and the encoder destroyed the alignment the old scanner depended
/// on. `cmdDecode` detects the same two framings inline; this is the same logic in
/// one place, and the two are compared by the golden files.
///
/// A document in the `vw2008_header` layout returns `error.Vw2008Layout`: its records are
/// shorter than the ones the readers measure. `decodeBodyLayout` returns its stream.
pub fn decodeBody(gpa: Allocator, d: []const u8, st: *SnappyStats, dec: *Decoded) ![]const u8 {
    var lay = NodeLayout{};
    const stream = try decodeBodyLayout(gpa, d, st, dec, &lay);
    if (lay.header == main.vw2008_header) return error.Vw2008Layout;
    return stream;
}

/// `decodeBody` for any layout, with the layout in `lay`.
pub fn decodeBodyLayout(gpa: Allocator, d: []const u8, st: *SnappyStats, dec: *Decoded, lay: *NodeLayout) ![]const u8 {
    st.start = main.bodyStart(d);
    if (st.start > d.len) {
        st.reason = "body start is past end of file";
        return error.BodyStartPastEndOfFile;
    }
    if (main.rawNodes(d, st.start)) {
        st.end = d.len;
        st.decoded = d.len - st.start;
        return normaliseLayout(gpa, d[st.start..], lay, dec);
    }
    try decodeChain(gpa, d, st, dec);
    return normaliseLayout(gpa, dec.bytes(), lay, dec);
}

/// A double at an arbitrary offset.
///
/// Coordinates sit at an **even** offset inside a node, not an 8-byte-aligned one:
/// the records are packed to 2 bytes, and node sizes are frequently odd. So this is a byte read, and code that
/// assumes alignment silently misses half the geometry.
pub fn coord(s: []const u8, off: usize) f64 {
    return @bitCast(std.mem.readInt(u64, s[off..][0..8], .little));
}

/// The most characters a DXF layer name keeps. A longer derived name, such as one made from a
/// class name, is cut; on ASCII names this is the earlier 64-byte cut.
pub const layer_name_chars = 64;

/// Room for `layer_name_chars` characters of up to 4 UTF-8 bytes each.
pub const layer_name_bytes = 4 * layer_name_chars;

/// A layer as the exporter needs it: the name to write, and the address that its
/// direct children carry in their `+0x26` owner field.
///
/// The name is UTF-8, converted from the stream's UTF-16LE, because DXF group 2 wants
/// bytes. A name keeps at most `layer_name_chars` characters, cut between characters.
/// The document's layer names are at most 64 UTF-16 units, so they always fit whole.
pub const DxfLayer = struct {
    buf: [layer_name_bytes]u8 = undefined,
    len: usize = 0,
    /// The document's name, kept only when `dxfName` changed it.
    raw_buf: [layer_name_bytes]u8 = undefined,
    raw_len: usize = 0,
    /// The address this layer's direct children carry in their `+0x26` owner field.
    ///
    /// It is a heap address out of the original dump, not an offset into the decoded
    /// stream, which is why anything positional has to come from the scan instead;
    /// see `z`. The walk works from it because the edge table is keyed the same way.
    addr: u64 = 0,
    /// The stream offset of the layer node. A derived layer holds 0.
    node: usize = 0,
    handle: u32 = 0,
    written: usize = 0,
    /// The layer's elevation, the `f64` at `+526` of the layer node when the name is
    /// at `+674`; see `layer_z_before_name`.
    ///
    /// Read during the layer scan, which is the only place the node's *stream* offset
    /// is known. That distinction cost a debugging round: reading `+526` from `addr`
    /// returned 0 for every layer, and the address looked plausible enough that the
    /// zero read as a real elevation.
    ///
    /// Text (td10) does not store its own elevation and DXF's group 30 wants one.
    /// A drawn text in a reference sits at its layer's elevation: z 4200 mm on a 4200 mm
    /// layer and 13000 mm on a 13000 mm one.
    z: f64 = 0,
    /// What produced this layer's entities, counted by node type.
    ///
    /// A per-layer total says that a layer over-emits but not what from, and the
    /// surplus is the thing being chased, so the counts are kept per type. Per layer
    /// rather than global because the interesting question is always what is different
    /// about THIS layer, and 128 counters is 1 KB against a 234 MB stream.
    types: [128]usize = [_]usize{0} ** 128,
    /// A negative colour in the DXF layer table turns the layer off.
    /// A design layer reads it with `layerHidden`. A derived layer is hidden when every
    /// entity on it comes from a hidden design layer.
    hidden: bool = false,
    from_hidden: bool = false,
    from_visible: bool = false,
    /// An off layer, `<layer> (hidden)`. It holds the objects that Vectorworks leaves out,
    /// and it is off in the layer table.
    off: bool = false,
    /// The class layer of a hidden class in the match export with `--classes-as-layers`. The
    /// layer table writes it frozen, 70=1.
    frozen: bool = false,
    /// The layer view matrix, `LayerName.view`.
    view: ?[12]f64 = null,
    /// The line type of a class layer whose class has a dash style, with `--classes-as-layers`
    /// (`classLineType`). Null writes Continuous.
    ltype: ?[]const u8 = null,
    /// The colour of a class layer with `--classes-as-layers`: its class's pen, as Vectorworks
    /// writes it (`classPen`). Null writes 7.
    colour: ?Pen = null,

    pub fn name(self: *const DxfLayer) []const u8 {
        return self.buf[0..self.len];
    }

    /// The state the complete export writes in the layer table. A design layer stays off when
    /// it is hidden and holds no entity from a visible design layer. A derived layer is off
    /// when every entity on it comes from a hidden design layer.
    pub fn tableHidden(self: *const DxfLayer, derived: bool) bool {
        return (if (derived) self.from_hidden else self.hidden) and !self.from_visible;
    }

    /// The document's name for this layer.
    pub fn rawName(self: *const DxfLayer) []const u8 {
        return if (self.raw_len != 0) self.raw_buf[0..self.raw_len] else self.name();
    }

    /// Set the name from the document's `raw`, made valid for DXF. `raw` is kept when
    /// that changed it, so the report can show both.
    pub fn setName(self: *DxfLayer, raw: []const u8) void {
        const c = dxfName(&self.buf, raw, layer_name_chars);
        self.len = c.len;
        if (self.len == 0) {
            self.buf[0] = '_';
            self.len = 1;
        }
        const n = utf8Prefix(raw, self.raw_buf.len, layer_name_chars);
        if (!std.mem.eql(u8, self.name(), raw[0..n])) {
            @memcpy(self.raw_buf[0..n], raw[0..n]);
            self.raw_len = n;
        }
    }
};

/// Move the design layers the complete export lists to the front of `layers` and return their
/// count. Vectorworks lists no hidden design layer. Its objects are left out or on its off
/// layer, so it holds only the entities that `LayerRule` moved there from visible design layers.
/// A hidden design layer that holds an entity stays. The default mode and the match mode list the same
/// visible layers.
pub fn listedLayers(layers: []DxfLayer) usize {
    var kept: usize = 0;
    for (layers) |L| if (!L.tableHidden(false) or L.written != 0) {
        layers[kept] = L;
        kept += 1;
    };
    return kept;
}

/// True when an earlier layer has `L`'s DXF name, without case, and a different
/// document name, and `dxfName` changed one of the two names.
fn layerRenamedLike(layers: []const DxfLayer, L: *const DxfLayer) bool {
    for (layers) |*E| {
        if (E.raw_len == 0 and L.raw_len == 0) continue;
        if (std.ascii.eqlIgnoreCase(E.name(), L.name()) and !std.mem.eql(u8, E.rawName(), L.rawName())) return true;
    }
    return false;
}

/// Give `L` the name `raw`. Two layers whose different names `dxfName` makes equal are not
/// meant to merge, so a name that `layerRenamedLike` finds in `a` or `b` takes a suffix.
pub fn nameLayer(L: *DxfLayer, raw: []const u8, a: []const DxfLayer, b: []const DxfLayer) void {
    L.setName(raw);
    const stem = utf8Prefix(L.name(), L.buf.len, layer_name_chars - 11);
    var suffix: u32 = 0;
    while (layerRenamedLike(a, L) or layerRenamedLike(b, L)) {
        suffix += 1;
        L.len = stem + (std.fmt.bufPrint(L.buf[stem..], "_{d}", .{suffix}) catch break).len;
        if (L.raw_len == 0) {
            const n = utf8Prefix(raw, L.raw_buf.len, layer_name_chars);
            @memcpy(L.raw_buf[0..n], raw[0..n]);
            L.raw_len = n;
        }
    }
}

/// True when a layer in `layers` has the DXF name `name`, without case.
fn layerNamed(layers: []const DxfLayer, name: []const u8) bool {
    for (layers) |*E| if (std.ascii.eqlIgnoreCase(E.name(), name)) return true;
    return false;
}

fn layerIn(layers: []const DxfLayer, L: *const DxfLayer) bool {
    return @intFromPtr(L) >= @intFromPtr(layers.ptr) and @intFromPtr(L) < @intFromPtr(layers.ptr + layers.len);
}

/// Characters a DXF symbol name may not hold. A leading `*` marks an anonymous block
/// (`*U`, `*D`) to AutoCAD, so a name from the document gets no `*` anywhere. The ODA
/// audit renames a block whose name holds `,` to `$TD_AUDIT_GENERATED_<handle>`.
const dxf_name_forbidden = "<>/\\\":;?*|=`,";

/// Copy `raw` into `dst` as a valid DXF symbol name: spaces and tabs trimmed from both
/// ends, and each forbidden character written as `_`. The result depends on `raw`
/// alone, so every site that writes a name writes the same one.
///
/// A document can hold names DXF cannot carry, such as a symbol name with a `:` in a time
/// of day. A `?` can also come from `readNameEntries`, which writes `?` for every
/// character above 0x7E: `Möbel` reads as `M?bel`.
pub fn dxfName(dst: []u8, raw: []const u8, max_chars: usize) struct { len: usize, replaced: usize } {
    const t = std.mem.trim(u8, raw, " \t");
    const n = utf8Prefix(t, dst.len, max_chars);
    var replaced: usize = 0;
    for (t[0..n], dst[0..n]) |ch, *o| {
        if (std.mem.indexOfScalar(u8, dxf_name_forbidden, ch) != null) {
            o.* = '_';
            replaced += 1;
        } else o.* = ch;
    }
    return .{ .len = n, .replaced = replaced };
}

/// The byte length of the longest start of the UTF-8 text `s` that has at most `max_bytes`
/// bytes and `max_chars` characters, and does not split a character. On ASCII it is
/// `@min(s.len, max_bytes, max_chars)`.
pub fn utf8Prefix(s: []const u8, max_bytes: usize, max_chars: usize) usize {
    var n: usize = 0;
    var chars: usize = 0;
    while (n < s.len and chars < max_chars) : (chars += 1) {
        var end = n + 1;
        while (end < s.len and s[end] & 0xC0 == 0x80) end += 1;
        if (end > max_bytes) break;
        n = end;
    }
    return n;
}

/// Class (td94). Its ref, the `u16` at `+0x1a`, names it in the name table, and a
/// drawable node carries that ref at `+0x20`.
pub const class_def_node: u8 = 94;

/// The layer an entity is written on.
///
/// The design layer, except when the entity's class is named `<design layer>-X`,
/// compared without case. Then the entity goes on layer `X`. A DWG import into
/// Vectorworks can give one design layer, such as `PLAN`, and classes such as
/// `Plan-Rig` and `Plan-Stage` that name the layers of the imported drawing.
/// This naming scheme is fitted to one such import. The design layer alone would put
/// all of that import's entities on `PLAN`, and the class alone would fail documents
/// whose classes cross design layers.
pub const LayerRule = struct {
    classes: *const std.AutoHashMap(u16, []const u8),
    design: []DxfLayer,
    /// The layers named by a class, in first-use order. Their handles are taken after
    /// the walk, so a document where the rule never fires keeps every handle it had.
    derived: ArrayList(DxfLayer) = .empty,
    /// While true, `target` returns the off layer of the layer it would return.
    off: bool = false,
    /// While true and `off` is false, `target` returns the 3D layer of the layer it would return.
    three_d: bool = false,
    /// `--classes-as-layers`: the derived name is the whole class name, `None` included.
    by_class: bool = false,
    /// While true and `freeze_class` is set, `target` returns the frozen layer of that class,
    /// the hidden class that `Complete.hiddenClass` finds.
    freeze: bool = false,
    freeze_class: ?[]const u8 = null,

    /// The class-derived name of `e`, or null when the rule does not apply.
    pub fn derive(self: *const LayerRule, stream: []const u8, e: Edge, L: *const DxfLayer) ?[]const u8 {
        if (e.size < 0x22) return null;
        const ref = std.mem.readInt(u16, stream[e.off + 0x20 ..][0..2], .little);
        const cn = self.classes.get(ref) orelse return null;
        if (self.by_class) return cn;
        // The class name holds the document's layer name, which `dxfName` can change.
        const ln = L.rawName();
        if (cn.len <= ln.len + 1 or cn[ln.len] != '-') return null;
        if (!std.ascii.eqlIgnoreCase(cn[0..ln.len], ln)) return null;
        const x = cn[ln.len + 1 ..];
        // `None` is the class of an unclassed node, ref 2. A class `PLAN-None` would
        // otherwise put entities on a layer named `None`.
        if (std.ascii.eqlIgnoreCase(x, "None")) return null;
        return x;
    }

    /// The layer `e` is written on. The pointer is valid until the next call.
    pub fn target(self: *LayerRule, gpa: Allocator, stream: []const u8, e: Edge, L: *DxfLayer) !*DxfLayer {
        if (self.off and self.three_d) return self.offLayer(gpa, self.derive(stream, e, L) orelse L.rawName(), " (3D) (hidden)");
        if (self.off) return self.archive(gpa, self.derive(stream, e, L) orelse L.rawName());
        if (self.three_d) return self.offLayer(gpa, self.derive(stream, e, L) orelse L.rawName(), " (3D)");
        if (self.freeze) if (self.freeze_class) |fc| return self.frozenLayer(gpa, fc);
        return self.named(gpa, self.derive(stream, e, L) orelse return L);
    }

    /// The layer of hidden class `cn`, frozen unless it is a design layer.
    pub fn frozenLayer(self: *LayerRule, gpa: Allocator, cn: []const u8) !*DxfLayer {
        const T = try self.named(gpa, cn);
        if (!layerIn(self.design, T)) T.frozen = true;
        return T;
    }

    /// The layer of the class of the block node at stream offset `off` with
    /// `--classes-as-layers`, or null when the rule does not apply. Vectorworks writes block
    /// content on its class layer, `None` included, as in the block of
    /// container.symbol.def_instance. Content of class `None` in a plug-in goes on the class
    /// layer of the plug-in at offset `plugin`: plugin.combined.01 holds the 'Tubular Rivet
    /// (DIN)' parts on layer `pio-Tubular Rivet (DIN)`.
    pub fn blockTarget(self: *LayerRule, gpa: Allocator, stream: []const u8, off: usize, plugin: ?usize) !?*DxfLayer {
        if (!self.by_class) return null;
        const cn = self.classAt(stream, off) orelse return null;
        if (std.ascii.eqlIgnoreCase(cn, "None")) if (plugin) |p| if (self.classAt(stream, p)) |pc| return try self.named(gpa, pc);
        return try self.named(gpa, cn);
    }

    pub fn classAt(self: *const LayerRule, stream: []const u8, off: usize) ?[]const u8 {
        if (off + 0x22 > stream.len or std.mem.readInt(u32, stream[off..][0..4], .little) < 0x22) return null;
        return self.classes.get(std.mem.readInt(u16, stream[off + 0x20 ..][0..2], .little));
    }

    /// The design or derived layer with document name `x`, added when there is none.
    pub fn named(self: *LayerRule, gpa: Allocator, x: []const u8) !*DxfLayer {
        // DXF layer names match without case, so `x` joins any layer whose document
        // name differs from it only in case. A layer keeps 64 characters of its name.
        const xk = x[0..utf8Prefix(x, @as(DxfLayer, .{}).raw_buf.len, layer_name_chars)];
        for (self.design) |*E| if (std.ascii.eqlIgnoreCase(E.rawName(), xk)) return E;
        for (self.derived.items) |*E| if (!E.off and std.ascii.eqlIgnoreCase(E.rawName(), xk)) return E;
        return self.add(gpa, x, false);
    }

    /// The off layer `<raw> (hidden)` of the layer with document name `raw`. The name keeps
    /// the suffix when `raw` is longer than a layer name holds.
    pub fn archive(self: *LayerRule, gpa: Allocator, raw: []const u8) !*DxfLayer {
        return self.offLayer(gpa, raw, " (hidden)");
    }

    /// The off layer `<raw><suffix>` of the layer with document name `raw`. The name keeps
    /// the suffix when `raw` is longer than a layer name holds.
    pub fn offLayer(self: *LayerRule, gpa: Allocator, raw: []const u8, suffix: []const u8) !*DxfLayer {
        var buf: [@as(DxfLayer, .{}).raw_buf.len]u8 = undefined;
        const stem = utf8Prefix(raw, buf.len - suffix.len, layer_name_chars - suffix.len);
        @memcpy(buf[0..stem], raw[0..stem]);
        @memcpy(buf[stem..][0..suffix.len], suffix);
        const x = buf[0 .. stem + suffix.len];
        for (self.derived.items) |*E| if (E.off and std.ascii.eqlIgnoreCase(E.rawName(), x)) return E;
        return self.add(gpa, x, true);
    }

    /// A new derived layer with document name `x`.
    pub fn add(self: *LayerRule, gpa: Allocator, x: []const u8, off: bool) !*DxfLayer {
        var D = DxfLayer{ .off = off };
        D.setName(x);
        // A DXF name already taken belongs to a different document name here.
        const stem = utf8Prefix(D.name(), D.buf.len, layer_name_chars - 11);
        var suffix: u32 = 0;
        while (layerNamed(self.design, D.name()) or layerNamed(self.derived.items, D.name())) {
            suffix += 1;
            D.len = stem + (std.fmt.bufPrint(D.buf[stem..], "_{d}", .{suffix}) catch break).len;
            if (D.raw_len == 0) {
                const n = utf8Prefix(x, D.raw_buf.len, layer_name_chars);
                @memcpy(D.raw_buf[0..n], x[0..n]);
                D.raw_len = n;
            }
        }
        try self.derived.append(gpa, D);
        return &self.derived.items[self.derived.items.len - 1];
    }

    /// Count one entity written on `T` from design layer `L`.
    pub fn wrote(self: *LayerRule, T: *DxfLayer, L: *const DxfLayer, td: u8) void {
        _ = self;
        T.written += 1;
        T.types[td] += 1;
        source(T, L);
    }

    /// Record that `T` holds an entity from design layer `L`.
    pub fn source(T: *DxfLayer, L: *const DxfLayer) void {
        if (L.hidden) T.from_hidden = true else T.from_visible = true;
    }
};

/// One node's owner edge: which address claims it, and what it is. Carrying the type
/// and size here avoids a second lookup for every child. `frame_at` is the stream offset of
/// the node's plane frame (see `planeFrameAt`), or 0 for a node that stores world points.
/// `polygonVertices` and the td5 path of `emitNode` read it. For a box (td3) it is the offset
/// of a `tiltedFrameAt` frame, read by `boxPlane`.
pub const Edge = struct { owner: u64, off: usize, td: u8, size: usize, frame_at: usize = 0 };

/// The point (x, y) of a node with plane frame `frame_at` in world coordinates: Mᵀ·(x, y, 0) + t.
/// A `frame_at` of 0 gives (x, y).
fn framePoint(stream: []const u8, frame_at: usize, x: f64, y: f64) [2]f64 {
    if (frame_at == 0) return .{ x, y };
    return .{
        coord(stream, frame_at) * x + coord(stream, frame_at + 24) * y + coord(stream, frame_at + 72),
        coord(stream, frame_at + 8) * x + coord(stream, frame_at + 32) * y + coord(stream, frame_at + 80),
    };
}

pub fn edgeLess(_: void, a: Edge, b: Edge) bool {
    return a.owner < b.owner;
}

/// The nodes whose owner is `addr`, as a half-open range. `edges` is sorted by owner
/// so this is two binary searches; a linear scan would cost a full pass over all
/// 31k nodes for every node in a layer's subtree.
pub fn childrenOf(edges: []const Edge, addr: u64) []const Edge {
    var lo: usize = 0;
    var hi: usize = edges.len;
    while (lo < hi) {
        const mid = lo + (hi - lo) / 2;
        if (edges[mid].owner < addr) lo = mid + 1 else hi = mid;
    }
    const start = lo;
    hi = edges.len;
    while (lo < hi) {
        const mid = lo + (hi - lo) / 2;
        if (edges[mid].owner <= addr) lo = mid + 1 else hi = mid;
    }
    return edges[start..lo];
}

/// A node's own saved address, from its reference number at `+0x1a` through the
/// reference list. This indirection is the whole reason attribution was hard: the
/// address appears nowhere in the object that owns it.
///
/// Ref zero is not an address. Most nodes leave the `u16` at `+0x1a` at zero - only
/// the ones something else refers to get a number - and slot zero of the reference
/// list holds a real address belonging to another record. Resolving ref zero would
/// therefore hand a walk a live address that is not its own, which is how a symbol
/// definition's subtree blew up into tens of thousands of unrelated entities. So ref
/// zero gives null: a node with no ref has no children.
pub fn addrOf(stream: []const u8, rl: usize, entries: usize, off: usize) ?u64 {
    if (off + 0x1c > stream.len) return null;
    const ref = @as(usize, std.mem.readInt(u16, stream[off + 0x1a ..][0..2], .little));
    if (ref == 0 or ref >= entries) return null;
    if (rl + 84 + ref * 12 + 8 > stream.len) return null;
    return std.mem.readInt(u64, stream[rl + 84 + ref * 12 ..][0..8], .little);
}

/// `bulge` is DXF group 42 for the segment that starts at this point. It is the
/// tangent of a quarter of the arc's included angle, and it is positive for a
/// counter-clockwise arc.
pub const Pt = struct { x: f64, y: f64, bulge: f64 = 0 };

/// The most vertices one polyline may have. Real ones are tens; this is a
/// corruption guard, and exceeding it is counted rather than truncated so that a
/// dropped entity is visible instead of silently shorter.
pub const max_verts = 1 << 16;

pub fn bboxGrow(b: *[4]f64, x: f64, y: f64) void {
    if (x < b[0]) b[0] = x;
    if (y < b[1]) b[1] = y;
    if (x > b[2]) b[2] = x;
    if (y > b[3]) b[3] = y;
}

pub fn bboxGrowBox(b: *[4]f64, o: [4]f64) void {
    if (o[0] > o[2]) return;
    bboxGrow(b, o[0], o[1]);
    bboxGrow(b, o[2], o[3]);
}

pub fn box3Grow(b: *[6]f64, q: [3]f64) void {
    for (0..3) |i| {
        if (q[i] < b[i]) b[i] = q[i];
        if (q[i] > b[i + 3]) b[i + 3] = q[i];
    }
}

/// Grow the 3D box of the definition being walked by `q`, or in model space the drawing's XY
/// box and its z range.
pub fn grow3(ctx: *const DefWalk, q: [3]f64) void {
    if (ctx.box3) |b3| return box3Grow(b3, q);
    bboxGrow(ctx.bbox, q[0], q[1]);
    growZ(ctx, q[2]);
}

pub fn growZ(ctx: *const DefWalk, z: f64) void {
    if (ctx.box3 != null) return;
    const r = ctx.zr orelse return;
    r[0] = @min(r[0], z);
    r[1] = @max(r[1], z);
}

/// A drawn primitive of a block definition in block coordinates. `headerExtents` maps it
/// through the written INSERTs. The 2D entities lie in the plane z = 0.
pub const ExtPrim = union(enum) {
    /// A written vertex.
    pt: [3]f64,
    /// A circle or an arc. The angles are in degrees, counterclockwise from +x.
    arc: struct { cx: f64, cy: f64, r: f64, start: f64, sweep: f64 },
    /// A full ellipse `c + a cos t + b sin t`.
    ell: struct { c: [2]f64, a: [2]f64, b: [2]f64 },
};

/// The written primitives of the block definitions, in walk order. `BlockDef.ext_lo` and
/// `BlockDef.ext_hi` delimit the primitives of one definition.
pub const ExtRec = struct {
    gpa: Allocator,
    prims: std.ArrayList(ExtPrim) = .empty,
};

pub fn extAdd(ext: ?*ExtRec, p: ExtPrim) !void {
    if (ext) |e| try e.prims.append(e.gpa, p);
}

/// Grow `b` by the polyline `emitPolyline` writes for `pts`: its vertices, and the arc of
/// each segment with a bulge.
pub fn growPolyline(b: *[4]f64, ext: ?*ExtRec, pts: []const Pt, closed: bool) !void {
    for (pts, 0..) |p, i| {
        try growRec(b, ext, p.x, p.y);
        if (p.bulge == 0 or (!closed and i + 1 == pts.len)) continue;
        const a = bulgeArc(p, pts[(i + 1) % pts.len]) orelse continue;
        arcBbox(b, a);
        try extAdd(ext, .{ .arc = .{ .cx = a.cx, .cy = a.cy, .r = a.r, .start = a.start, .sweep = @mod(a.end - a.start, 360.0) } });
    }
}

/// The arc a DXF bulge draws from `p0` to `p1`. The bulge is tan(sweep / 4) and a positive
/// bulge turns counterclockwise. A zero-length chord draws no arc.
pub fn bulgeArc(p0: Pt, p1: Pt) ?Arc {
    const dx = p1.x - p0.x;
    const dy = p1.y - p0.y;
    const len = std.math.hypot(dx, dy);
    if (!(len > 0)) return null;
    const b = p0.bulge;
    // The centre lies on the chord's perpendicular bisector, at (1 - b²) / (4 b) chord lengths
    // to the left of the chord.
    const h = (1 - b * b) / (4 * b);
    const cx = (p0.x + p1.x) / 2 - h * dy;
    const cy = (p0.y + p1.y) / 2 + h * dx;
    const r = std.math.hypot(p0.x - cx, p0.y - cy);
    const a0 = std.math.radiansToDegrees(std.math.atan2(p0.y - cy, p0.x - cx));
    const a1 = std.math.radiansToDegrees(std.math.atan2(p1.y - cy, p1.x - cx));
    // A counterclockwise arc runs from p0 to p1. A clockwise one is the same arc from p1 to p0.
    const start = if (b > 0) a0 else a1;
    const end = if (b > 0) a1 else a0;
    return .{ .cx = cx, .cy = cy, .r = r, .start = @mod(start, 360.0), .end = @mod(end, 360.0), .full = false };
}

/// `bboxGrow`, and the vertex for `ext` when the caller walks a block definition.
pub fn growRec(b: *[4]f64, ext: ?*ExtRec, x: f64, y: f64) !void {
    bboxGrow(b, x, y);
    try extAdd(ext, .{ .pt = .{ x, y, 0 } });
}

/// Handle allocation for the AC1032 dialect. Every record carries a unique handle and
/// owner links are back-references, so the skeleton's handles are reserved before the
/// entities that point at them.
pub const HandleGen = struct {
    // The base is 0x3000, not 0x1000. LibreDWG's importer allocates some of its own
    // objects in the 0x1000 range, and a collision there surfaces only as
    // `Found non-unique entity handle #...` in the middle of an otherwise successful
    // conversion, which is easy to miss and hard to attribute.
    next: u32 = 0x3000,

    pub fn take(self: *HandleGen) u32 {
        const h = self.next;
        self.next += 1;
        return h;
    }
};

// Fixed handles for the skeleton. These are constants rather than generated because
// the table records cross-reference one another by handle.
pub const H_ROOT: u32 = 0x1;

pub const H_GROUP: u32 = 0x2;

pub const H_PLOTSTYLE_DICT: u32 = 0x3;

pub const H_PLOTSTYLE_NORMAL: u32 = 0x4;

pub const H_WIPEOUT_VARS: u32 = 0x5;

pub const H_VAR_DICT: u32 = 0x6;

pub const H_VAR_WIPEOUTFRAME: u32 = 0x7;

pub const H_IMAGE_DICT: u32 = 0x8;

pub const H_IMAGE_VARS: u32 = 0x9;

const H_VPORT_TABLE: u32 = 0x10;

pub const H_VPORT: u32 = 0x11;

pub const H_LTYPE_TABLE: u32 = 0x20;

pub const H_LTYPE_BYBLOCK: u32 = 0x21;

pub const H_LTYPE_BYLAYER: u32 = 0x22;

pub const H_LTYPE_CONTINUOUS: u32 = 0x23;

pub const H_LAYER_TABLE: u32 = 0x30;

pub const H_LAYER_0: u32 = 0x31;

pub const H_STYLE_TABLE: u32 = 0x40;

pub const H_STYLE: u32 = 0x41;

const H_VIEW_TABLE: u32 = 0x50;

pub const H_UCS_TABLE: u32 = 0x60;

pub const H_APPID_TABLE: u32 = 0x70;

const H_APPID: u32 = 0x71;

pub const H_APPID_SOURCE: u32 = 0x72;

pub const H_DIMSTYLE_TABLE: u32 = 0x80;

pub const H_DIMSTYLE: u32 = 0x81;

pub const H_BLOCKRECORD_TABLE: u32 = 0x90;

pub const H_BR_MODEL: u32 = 0x91;

pub const H_BR_PAPER: u32 = 0x92;

pub const H_BLK_PAPER: u32 = 0x93;

pub const H_EBLK_PAPER: u32 = 0x94;

pub const H_LAYOUT_DICT: u32 = 0xA0;

pub const H_LAYOUT_MODEL: u32 = 0xA1;

pub const H_LAYOUT_PAPER: u32 = 0xA2;

pub const H_VIEWPORT_PAPER: u32 = 0xA3;

/// The largest text node this will write, in characters. The corpus's largest is
/// the 1,088-character ReadMe, so this is a corruption guard and not a real limit.
const max_text_chars = 4096;

/// DXF `MTEXT` puts its insertion point at the top-left of the first line measured
/// at the cap height, while text (td10) stores the top-left of the *text box*. The
/// two differ by `(ascent - cap height) * size`, and neither ratio is in the file, so this
/// is a stated constant with an override (`--text-ascent=`) rather than a decoded field.
///
/// 21 of the 22 drawn texts in the rosetta references fit 0.900 exactly, from 10 pt to
/// 1000 pt, and so does the one drawn text of another measured document. A third measured
/// document fits 0.905 on all 9 of its drawn texts, 2 ULP out. No known field picks one or
/// the other: the document needing 0.905 declares format VW23, the one needing 0.900 VW24,
/// and the rosetta files are saved as 2023 with no VW token. The box *height* is in the
/// file, but `(box_top - box_bottom) / size` is the ascent plus the descent, and the split
/// is not recoverable from one equation.
pub const text_ascent_default = 0.900;

/// The cap-height ratio DXF wants in group 40, as a fraction of the world text size.
/// 183/256, exact on the 10 drawn texts of the two documents above.
const text_cap_ratio = 183.0 / 256.0;

/// The `MTEXT` attachment of a td10 text and the offset of its insertion point from the stored
/// origin, in em along the text's up direction. Byte +232 holds the vertical alignment and +233 the
/// horizontal alignment. The origin at +168 is the alignment point, so x
/// needs no offset. 113 of the 116 drawn texts of the rosetta references with a node fit this to
/// 1e-3 em, and so do the drawing-label numbers of a site plan. The rule is null for top baseline (2),
/// which no reference holds, and for a justified text (4).
const TextAnchor = struct { attach: u8, dy: f64 };

fn textAnchor(stream: []const u8, off: usize, cap_ratio: f64, ascent: f64) ?TextAnchor {
    const col: u8 = switch (stream[off + 233]) {
        1...3 => |h| h,
        else => return null,
    };
    return switch (stream[off + 232]) {
        1 => .{ .attach = col, .dy = cap_ratio - ascent },
        3 => .{ .attach = 3 + col, .dy = 0 },
        4 => .{ .attach = 6 + col, .dy = -0.21 },
        5 => .{ .attach = 6 + col, .dy = 0.03 },
        else => null,
    };
}

test "textAnchor: the alignment bytes give the attachment and the offset, and an unseen alignment gives null" {
    var node = [_]u8{0} ** 234;
    for ([_]struct { u8, u8, ?u8, f64 }{
        .{ 1, 1, 1, text_cap_ratio - 0.9 },
        .{ 1, 3, 3, text_cap_ratio - 0.9 },
        .{ 3, 1, 4, 0 },
        .{ 4, 2, 8, -0.21 },
        .{ 5, 2, 8, 0.03 },
        .{ 2, 1, null, 0 },
        .{ 1, 4, null, 0 },
    }) |tc| {
        const v, const h, const attach, const dy = tc;
        node[232] = v;
        node[233] = h;
        const a = textAnchor(&node, 0, text_cap_ratio, 0.9);
        try std.testing.expectEqual(attach, if (a) |x| x.attach else null);
        if (a) |x| try std.testing.expectApproxEqAbs(dy, x.dy, 1e-12);
    }
}

test "decodeDashStyle: a type 96 node's segment ends in inches give Vectorworks' elements in mm" {
    // resource.linetype.dashed's ref 9: 4 segments, the pattern 0.22 in, ends 0.1, 0.15, 0.17, 0.22.
    var n = [_]u8{0} ** (98 + 8 * 5);
    n[97] = 4;
    for ([_]f64{ 0.22, 0.1, 0.15, 0.17, 0.22 }, 0..) |v, i| std.mem.writeInt(u64, n[98 + 8 * i ..][0..8], @bitCast(v), .little);
    const t = decodeDashStyle(&n, 0, n.len, "Rosetta-Dash").?;
    try std.testing.expectEqualStrings("Rosetta-Dash", t.name());
    try std.testing.expectEqual(@as(usize, 4), t.n);
    // A name with a character a DXF table name cannot hold takes '_' for it, as a layer name does.
    try std.testing.expectEqualStrings("Dash_1_2", decodeDashStyle(&n, 0, n.len, "Dash/1:2").?.name());
    try std.testing.expectApproxEqAbs(@as(f64, 5.588), t.total, 1e-9);
    for ([_]f64{ 2.54, -1.27, 0.508, -1.27 }, t.el[0..4]) |want, got| try std.testing.expectApproxEqAbs(want, got, 1e-9);
    // A count of 0, ends that go back, or a last end short of the pattern decode to nothing.
    n[97] = 0;
    try std.testing.expect(decodeDashStyle(&n, 0, n.len, "x") == null);
    n[97] = 4;
    std.mem.writeInt(u64, n[98 + 8 * 2 ..][0..8], @bitCast(@as(f64, 0.05)), .little);
    try std.testing.expect(decodeDashStyle(&n, 0, n.len, "x") == null);
    std.mem.writeInt(u64, n[98 + 8 * 2 ..][0..8], @bitCast(@as(f64, 0.15)), .little);
    std.mem.writeInt(u64, n[98 + 8 * 4 ..][0..8], @bitCast(@as(f64, 0.2)), .little);
    try std.testing.expect(decodeDashStyle(&n, 0, n.len, "x") == null);
}

test "lineTypeOf: an own dash style names its line type; a class one is ByLayer on a class layer, and named otherwise" {
    const gpa = std.testing.allocator;
    // A node at 0 of class 5, and the class record at 0x60 with line style -9 at +90.
    var s = [_]u8{0} ** 0xc0;
    std.mem.writeInt(u16, s[0x20..0x22], 5, .little);
    std.mem.writeInt(i32, s[0x60 + 90 ..][0..4], -9, .little);
    var classes = std.AutoHashMap(u16, usize).init(gpa);
    defer classes.deinit();
    try classes.put(5, 0x60);
    var lt = LineTypes{ .by_ref = std.AutoHashMap(u16, LineType).init(gpa), .classes = &classes, .class_layers = false, .ltscale = 50 };
    defer lt.by_ref.deinit();
    try lt.by_ref.put(9, LineType.named("Rosetta-Dash", 5.588, 0));
    main.line_types = &lt;
    defer main.line_types = null;
    const e = Edge{ .owner = 0, .off = 0, .td = 3, .size = 0x60 };
    // Own style 2 (solid): no line type. Own style -9: the dash.
    std.mem.writeInt(i32, s[0x50..0x54], 2, .little);
    try std.testing.expect(lineTypeOf(&s, e) == null);
    std.mem.writeInt(i32, s[0x50..0x54], -9, .little);
    try std.testing.expectEqualStrings("Rosetta-Dash", lineTypeOf(&s, e).?);
    // The style from the class (flag 0x20): named, or ByLayer when the class is the layer.
    std.mem.writeInt(i32, s[0x50..0x54], 2, .little);
    std.mem.writeInt(u16, s[0x24..0x26], flag_line_style_class, .little);
    try std.testing.expectEqualStrings("Rosetta-Dash", lineTypeOf(&s, e).?);
    lt.class_layers = true;
    try std.testing.expectEqualStrings("ByLayer", lineTypeOf(&s, e).?);
    try std.testing.expectEqualStrings("Rosetta-Dash", classLineType(&s, 0x60).?);
    try std.testing.expect(lt.by_ref.get(9).?.used);
    // A ref with no decoded style: nothing.
    std.mem.writeInt(i32, s[0x60 + 90 ..][0..4], -10, .little);
    try std.testing.expect(classLineType(&s, 0x60) == null);
}

test "emitNode: a closed polyline with arc vertices and hidden segments is cut into its drawn runs, as plugin.combined.11's HVAC Splitter" {
    const gpa = std.testing.allocator;
    // x, y, flag byte 16, vertex type, radius: 2 arcs and 3 hidden segments (after 0, 4 and 8).
    const vs = [_]struct { f64, f64, u8, u8, f64 }{
        .{ 228.6, 0, 0, vt_corner, 0 },      .{ -228.6, 0, 0x80, vt_corner, 0 },       .{ -228.6, 152.4, 0x80, vt_corner, 0 },
        .{ -228.6, 304.8, 0x80, vt_arc, 152.4 }, .{ -381, 304.8, 0, vt_corner, 0 },    .{ -381, 609.6, 0x80, vt_corner, 0 },
        .{ -135.63, 609.6, 0x80, vt_arc, 457.2 }, .{ 0, 405.13, 0x80, vt_corner, 0 },   .{ -76.2, 762, 0, vt_corner, 0 },
        .{ 228.6, 762, 0x80, vt_corner, 0 }, .{ 228.6, 0, 0x80, vt_corner, 0 },
    };
    var s = [_]u8{0} ** (144 + 36 * vs.len);
    std.mem.writeInt(u16, s[142..144], vs.len, .little);
    std.mem.writeInt(i32, s[0x50..0x54], 2, .little);
    for (vs, 0..) |v, i| {
        const base = 144 + 36 * i;
        std.mem.writeInt(u64, s[base..][0..8], @bitCast(v[1]), .little);
        std.mem.writeInt(u64, s[base + 8 ..][0..8], @bitCast(v[0]), .little);
        s[base + 16] = v[2];
        s[base + 17] = v[3];
        std.mem.writeInt(u64, s[base + 20 ..][0..8], @bitCast(v[4]), .little);
    }
    const e = Edge{ .owner = 0, .off = 0, .td = 21, .size = s.len };
    var out: std.Io.Writer.Allocating = .init(gpa);
    defer out.deinit();
    var points: [64]Pt = undefined;
    var nn: usize = 0;
    var bbox = [4]f64{ std.math.inf(f64), std.math.inf(f64), -std.math.inf(f64), -std.math.inf(f64) };
    var size_bad = [_]usize{0} ** 128;
    var curve_bad: usize = 0;
    var gen = HandleGen{};
    try std.testing.expect(try emitNode(&out.writer, &s, e, null, "0", -3, null, true, &points, &nn, &bbox, null, &size_bad, &curve_bad, &gen, 1, text_ascent_default, 0, 0x40, false));
    const t = out.written();
    // v1..v4 and v5..v8 with a bulge each, and v9..v10 as a LINE; nothing closes back to v0.
    try std.testing.expectEqual(@as(usize, 2), std.mem.count(u8, t, "0\nLWPOLYLINE\n"));
    try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, t, "0\nLINE\n"));
    try std.testing.expectEqual(@as(usize, 2), std.mem.count(u8, t, "\n42\n"));
}

test "emitNode: a line with a dash style writes its line type, and the line after it its own default" {
    const gpa = std.testing.allocator;
    var s = [_]u8{0} ** 140;
    std.mem.writeInt(i32, s[0x50..0x54], -9, .little);
    std.mem.writeInt(u64, s[128..136], @bitCast(@as(f64, 10)), .little);
    var classes = std.AutoHashMap(u16, usize).init(gpa);
    defer classes.deinit();
    var lt = LineTypes{ .by_ref = std.AutoHashMap(u16, LineType).init(gpa), .classes = &classes, .class_layers = false, .ltscale = 1 };
    defer lt.by_ref.deinit();
    try lt.by_ref.put(9, LineType.named("Rosetta-Dash", 5.588, 0));
    main.line_types = &lt;
    defer main.line_types = null;
    const e = Edge{ .owner = 0, .off = 0, .td = 2, .size = s.len };
    for ([_]struct { i32, []const u8 }{ .{ -9, "\n6\nRosetta-Dash\n" }, .{ 2, "\n6\nByLayer\n" } }) |c| {
        std.mem.writeInt(i32, s[0x50..0x54], c[0], .little);
        var out: std.Io.Writer.Allocating = .init(gpa);
        defer out.deinit();
        var points: [4]Pt = undefined;
        var nn: usize = 0;
        var bbox = [4]f64{ std.math.inf(f64), std.math.inf(f64), -std.math.inf(f64), -std.math.inf(f64) };
        var size_bad = [_]usize{0} ** 128;
        var curve_bad: usize = 0;
        var gen = HandleGen{};
        try std.testing.expect(try emitNode(&out.writer, &s, e, null, "0", -3, null, false, &points, &nn, &bbox, null, &size_bad, &curve_bad, &gen, 1, text_ascent_default, 0, 0x40, false));
        try std.testing.expect(std.mem.indexOf(u8, out.written(), c[1]) != null);
        try std.testing.expect(main.cur_ltype == null);
    }
}

test "emitNode: a plug-in's middle-centre text turned past 90 degrees is written upright, and a user's text and a left-aligned one keep their angle" {
    const gpa = std.testing.allocator;
    // A td10 of one character and one style: size 262 + 38 + 10.
    var s = [_]u8{0} ** 310;
    std.mem.writeInt(u16, s[258..260], 1, .little);
    std.mem.writeInt(u16, s[166..168], 1, .little);
    std.mem.writeInt(u64, s[262 + 22 ..][0..8], @bitCast(@as(f64, 10)), .little);
    s[308] = '1';
    const e = Edge{ .owner = 0, .off = 0, .td = 10, .size = s.len };
    for ([_]struct { bool, u8, f64, f64, []const u8 }{
        // upright, horizontal alignment, sin, cos, the direction written
        .{ true, 2, 1.2e-16, -1, "\n11\n1.000000000\n21\n0.000000000\n" },
        .{ true, 2, -1, 0, "\n11\n0.000000000\n21\n1.000000000\n" },
        .{ true, 2, 1, 0, "\n11\n0.000000000\n21\n1.000000000\n" },
        .{ false, 2, 1.2e-16, -1, "\n11\n-1.000000000\n21\n0.000000000\n" },
        .{ true, 1, 1.2e-16, -1, "\n11\n-1.000000000\n21\n0.000000000\n" },
    }) |tc| {
        const upright, const col, const sn, const cs, const want = tc;
        s[232] = 3;
        s[233] = col;
        std.mem.writeInt(u64, s[184..192], @bitCast(sn), .little);
        std.mem.writeInt(u64, s[192..200], @bitCast(cs), .little);
        var out: std.Io.Writer.Allocating = .init(gpa);
        defer out.deinit();
        var points: [4]Pt = undefined;
        var nn: usize = 0;
        var bbox = [4]f64{ std.math.inf(f64), std.math.inf(f64), -std.math.inf(f64), -std.math.inf(f64) };
        var size_bad = [_]usize{0} ** 128;
        var curve_bad: usize = 0;
        var gen = HandleGen{};
        const text: ?DimText = if (upright) DimText{ .upright = true } else null;
        try std.testing.expect(try emitNode(&out.writer, &s, e, text, "0", -3, null, true, &points, &nn, &bbox, null, &size_bad, &curve_bad, &gen, 1, text_ascent_default, 0, 0x40, false));
        try std.testing.expect(std.mem.indexOf(u8, out.written(), want) != null);
    }
}

test "emitNode: Helvetica Neue uses its measured cap-height and ascent ratios, and --text-ascent applies to Arial" {
    const gpa = std.testing.allocator;
    // Font table (td74) with 2 entries: 0 = Arial, 1 = Helvetica Neue.
    var ft = [_]u8{0} ** (82 + 2 * 518);
    ft[25] = 74;
    std.mem.writeInt(u32, ft[0..4], ft.len, .little);
    std.mem.writeInt(u32, ft[80..84], 2, .little);
    for ("Arial", 0..) |c, i| std.mem.writeInt(u16, ft[86 + 2 * i ..][0..2], c, .little);
    for ("Helvetica Neue", 0..) |c, i| std.mem.writeInt(u16, ft[86 + 518 + 2 * i ..][0..2], c, .little);
    main.text_font_table = &ft;
    main.text_styles_used = 0;
    defer main.text_font_table = null;

    // A top-aligned td10 at (317.5, -50.8) with size 635.0 / 3.0 (211.666667 mm), as in
    // plugin.combined.11's Welding Symbol - Misc (AWS).
    var s = [_]u8{0} ** 310;
    std.mem.writeInt(u16, s[258..260], 1, .little);
    std.mem.writeInt(u16, s[166..168], 1, .little);
    std.mem.writeInt(u64, s[168..176], @bitCast(@as(f64, -50.8)), .little);
    std.mem.writeInt(u64, s[176..184], @bitCast(@as(f64, 317.5)), .little);
    std.mem.writeInt(u64, s[192..200], @bitCast(@as(f64, 1.0)), .little);
    s[232] = 1;
    s[233] = 1;
    std.mem.writeInt(u64, s[262 + 22 ..][0..8], @bitCast(@as(f64, 635.0 / 3.0)), .little);
    s[308] = '2';
    const e = Edge{ .owner = 0, .off = 0, .td = 10, .size = s.len };

    for ([_]struct { u16, f64, f64, f64, []const u8 }{
        .{ 0, text_ascent_default, -89.991406, 151.308594, "\n7\nArial\n" },
        .{ 0, 0.905, -91.049740, 151.308594, "\n7\nArial\n" },
        .{ 1, text_ascent_default, -101.125955, 150.757378, "\n7\nHelvetica Neue\n" },
        .{ 1, 0.905, -101.125955, 150.757378, "\n7\nHelvetica Neue\n" },
    }) |tc| {
        const fi, const asc, const want_y, const want_h, const want_style = tc;
        std.mem.writeInt(u16, s[262 + 16 ..][0..2], fi, .little);
        var out: std.Io.Writer.Allocating = .init(gpa);
        defer out.deinit();
        var points: [4]Pt = undefined;
        var nn: usize = 0;
        var bbox = [4]f64{ std.math.inf(f64), std.math.inf(f64), -std.math.inf(f64), -std.math.inf(f64) };
        var size_bad = [_]usize{0} ** 128;
        var curve_bad: usize = 0;
        var gen = HandleGen{};
        try std.testing.expect(try emitNode(&out.writer, &s, e, null, "0", -3, null, true, &points, &nn, &bbox, null, &size_bad, &curve_bad, &gen, 1, asc, 0, 0x40, false));
        try std.testing.expectApproxEqAbs(want_y, try main.testGroup(out.written(), "20"), 1e-6);
        try std.testing.expectApproxEqAbs(want_h, try main.testGroup(out.written(), "40"), 1e-6);
        try std.testing.expect(std.mem.indexOf(u8, out.written(), want_style) != null);
    }
}

/// The longest run of text DXF puts in one group-1/3 value before continuing in
/// another group. The DXF reference gives 250 characters per chunk.
const mtext_chunk = 250;

/// Escape one code point into DXF `MTEXT` syntax.
///
/// MTEXT is not plain text: `\\` starts a formatting code, and `{` and `}` group
/// runs of it, so all three have to be escaped or the reader sees formatting that
/// was never written. A paragraph break is `\\P`, which matters because a raw newline
/// in a DXF value would end the value and corrupt every group after it.
///
/// With `caret_lf`, a LF goes out as `^J` and a CR as `\\P`. The references write a text made
/// with `\r` as `\\P` and one made with `\n` as `^J`, in annotation.text.multiline_styled and
/// annotation.text.asym. Without it both go out as `\\P`.
///
/// Returns the bytes written, or 0 when the code point is dropped (a control
/// character other than a line break) or does not fit, in which case the caller
/// treats the whole text as unwritable rather than writing a truncated string.
fn mtextEscape(cp: u21, out: []u8, caret_lf: bool) usize {
    switch (cp) {
        '\\', '{', '}' => {
            if (out.len < 2) return 0;
            out[0] = '\\';
            out[1] = @intCast(cp);
            return 2;
        },
        '\r', '\n' => {
            if (out.len < 2) return 0;
            if (caret_lf and cp == '\n') {
                out[0..2].* = "^J".*;
            } else {
                out[0..2].* = "\\P".*;
            }
            return 2;
        },
        else => {
            if (cp < 0x20) return 0;
            var tmp: [4]u8 = undefined;
            const n = std.unicode.utf8Encode(cp, &tmp) catch return 0;
            if (out.len < n) return 0;
            @memcpy(out[0..n], tmp[0..n]);
            return n;
        },
    }
}

/// Decode `n` UTF-16LE units into an escaped DXF `MTEXT` string.
///
/// The result is written into `out` and its length returned. Zero means it did not
/// fit or held a character that cannot be represented, and the caller declines the
/// entity: a silently truncated label is worse than a missing one because it looks
/// like a successful read.
fn utf16ToMText(out: []u8, raw: []const u8, caret_lf: bool) usize {
    var w: usize = 0;
    var i: usize = 0;
    while (i + 2 <= raw.len) {
        var cp: u21 = std.mem.readInt(u16, raw[i..][0..2], .little);
        i += 2;
        // A surrogate pair is two units and one code point, so it has to be joined
        // before encoding or the output is not valid UTF-8.
        if (cp >= 0xD800 and cp <= 0xDBFF and i + 2 <= raw.len) {
            const lo = std.mem.readInt(u16, raw[i..][0..2], .little);
            if (lo >= 0xDC00 and lo <= 0xDFFF) {
                cp = 0x10000 + ((cp - 0xD800) << 10) + (lo - 0xDC00);
                i += 2;
            }
        }
        const n = mtextEscape(cp, out[w..], caret_lf);
        if (n == 0) {
            // A dropped control character is not a failure; anything else is.
            if (cp < 0x20) continue;
            return 0;
        }
        w += n;
    }
    return w;
}

test "utf16ToMText: with caret_lf, LF goes out as ^J and CR as \\P" {
    const raw = std.unicode.utf8ToUtf16LeStringLiteral("a\rb\nc{");
    var buf: [32]u8 = undefined;
    const bytes = std.mem.sliceAsBytes(raw);
    try std.testing.expectEqualStrings("a\\Pb^Jc\\{", buf[0..utf16ToMText(&buf, bytes, true)]);
    try std.testing.expectEqualStrings("a\\Pb\\Pc\\{", buf[0..utf16ToMText(&buf, bytes, false)]);
}

/// The text styles the references name in MTEXT group 7, with the font file, the `ACAD`
/// xdata of their STYLE rows, and the cap-height and ascent ratios of the font. The document
/// holds the font name only. The three Helvetica Neue texts of plugin.combined.11 (Welding
/// Symbol - Misc (AWS)) measure cap_ratio 1094/1536 and ascent 0.950.
const TextStyle = struct {
    name: []const u8,
    file: []const u8,
    family: []const u8,
    flags: u32,
    cap_ratio: f64 = text_cap_ratio,
    ascent: ?f64 = null,
};

pub const text_styles = [_]TextStyle{
    .{ .name = "Arial", .file = "Arial.ttf", .family = "Arial", .flags = 0 },
    .{ .name = "Arial (bold)", .file = "Arial Bold.ttf", .family = "Arial", .flags = 0x2000000 },
    .{ .name = "Arial (italic)", .file = "Arial Italic.ttf", .family = "Arial", .flags = 0x1000000 },
    .{ .name = "Helvetica Neue", .file = "HelveticaNeue.ttc", .family = "Helvetica Neue", .flags = 0, .cap_ratio = 1094.0 / 1536.0, .ascent = 0.950 },
};

/// The td74 node: n at +80, then n entries of 518 bytes from +82. Entry i holds a u16 id at
/// +84 + 518i and a nul-ended UTF-16 name at +86 + 518i. n is read as a u32, so the size
/// check also needs the first two bytes of entry 0 to be zero.
pub fn findFontTable(stream: []const u8) ?[]const u8 {
    var off: usize = 0;
    while (off + min_node_size <= stream.len) {
        const size = @as(usize, std.mem.readInt(u32, stream[off..][0..4], .little));
        if (size < min_node_size or off + size > stream.len or stream[off + 25] > 127) return null;
        if (stream[off + 25] == 74) {
            if (size < 84 or size != 82 + 518 * @as(usize, std.mem.readInt(u32, stream[off + 80 ..][0..4], .little))) return null;
            return stream[off..][0..size];
        }
        off += size;
    }
    return null;
}

fn fontNameIs(raw: []const u8, name: []const u8) bool {
    if (raw.len < 2 * name.len + 2) return false;
    for (name, 0..) |c, i| if (std.mem.readInt(u16, raw[2 * i ..][0..2], .little) != c) return false;
    return std.mem.readInt(u16, raw[2 * name.len ..][0..2], .little) == 0;
}

/// The `text_styles` index of a 38-byte td10 style record: u16 font table entry at +16, u16
/// face at +18 (1 bold, 2 italic, 4 underline). Underline does not change the style. Null
/// for a font or face no reference shows, bold italic among them.
fn textStyle(table: []const u8, rec: []const u8) ?u2 {
    const fi = std.mem.readInt(u16, rec[16..18], .little);
    const face = std.mem.readInt(u16, rec[18..20], .little) & ~@as(u16, 4);
    if (fi >= std.mem.readInt(u32, table[80..84], .little)) return null;
    const name = table[86 + 518 * @as(usize, fi) ..][0..514];
    if (fontNameIs(name, "Arial")) return switch (face) {
        0 => 0,
        1 => 1,
        2 => 2,
        else => null,
    };
    if (fontNameIs(name, "Helvetica Neue") and face == 0) return 3;
    return null;
}

/// `utf16ToMText` with the td10 style runs written as MTEXT codes, as Vectorworks writes them.
///
/// `styles` holds the 38-byte style records and `runs` the 4-byte run records (u16 first
/// character, u16 style index). Style 0 names the text style, and its underline wraps the
/// whole text in `{\L...}`. A run that differs from style 0 in size alone is written
/// `{\H<ratio>x;...}`, in font or face alone `{\f<family>|b<0/1>|i<0/1>|c0|p0;...}`, and in
/// underline alone `{\L...}`. Any other run, and a run that holds a line break, is written
/// plain: no reference shows them. Zero means the text did not fit, as for `utf16ToMText`.
fn utf16ToMTextStyled(out: []u8, raw: []const u8, table: []const u8, styles: []const u8, runs: []const u8, caret_lf: bool) usize {
    const n = raw.len / 2;
    const nr = runs.len / 4;
    if (styles.len < 38) return utf16ToMText(out, raw, caret_lf);
    const s0 = styles[0..38];
    const face0 = std.mem.readInt(u16, s0[18..20], .little);
    for (0..nr) |j| {
        const start = std.mem.readInt(u16, runs[4 * j ..][0..2], .little);
        const end = if (j + 1 < nr) std.mem.readInt(u16, runs[4 * j + 4 ..][0..2], .little) else n;
        const s = @as(usize, std.mem.readInt(u16, runs[4 * j + 2 ..][0..2], .little)) * 38;
        if ((j == 0 and start != 0) or start > end or end > n or s + 38 > styles.len) return utf16ToMText(out, raw, caret_lf);
    }
    var w: usize = 0;
    if (face0 & 4 != 0) {
        if (out.len < 4) return 0;
        @memcpy(out[0..3], "{\\L");
        w = 3;
    }
    for (0..@max(nr, 1)) |j| {
        const start = if (nr == 0) 0 else std.mem.readInt(u16, runs[4 * j ..][0..2], .little);
        const end = if (j + 1 < nr) std.mem.readInt(u16, runs[4 * j + 4 ..][0..2], .little) else n;
        const part = raw[2 * start .. 2 * end];
        const st = if (nr == 0) s0 else styles[@as(usize, std.mem.readInt(u16, runs[4 * j + 2 ..][0..2], .little)) * 38 ..][0..38];
        const face = std.mem.readInt(u16, st[18..20], .little);
        const sized = !std.mem.eql(u8, st[0..16], s0[0..16]) or !std.mem.eql(u8, st[22..30], s0[22..30]);
        const fonted = !std.mem.eql(u8, st[16..18], s0[16..18]) or (face ^ face0) & 3 != 0;
        const lined = (face ^ face0) & 4 != 0;
        const other = !std.mem.eql(u8, st[20..22], s0[20..22]) or !std.mem.eql(u8, st[30..38], s0[30..38]) or (face ^ face0) & ~@as(u16, 7) != 0;
        var hb: [64]u8 = undefined;
        const head: ?[]const u8 = blk: {
            if (other or @as(u2, @intFromBool(sized)) + @intFromBool(fonted) + @intFromBool(lined) != 1) break :blk null;
            var c: usize = 0;
            while (c < part.len) : (c += 2) if (part[c + 1] == 0 and (part[c] == '\r' or part[c] == '\n')) break :blk null;
            if (sized) {
                const ratio = coord(st, 22) / coord(s0, 22);
                if (!(ratio > 0) or !std.math.isFinite(ratio)) break :blk null;
                break :blk std.fmt.bufPrint(&hb, "{{\\H{d}x;", .{@round(ratio * 1e6) / 1e6}) catch null;
            }
            if (fonted) {
                const t = text_styles[textStyle(table, st) orelse break :blk null];
                break :blk std.fmt.bufPrint(&hb, "{{\\f{s}|b{d}|i{d}|c0|p0;", .{ t.family, face & 1, face >> 1 & 1 }) catch null;
            }
            break :blk if (face & 4 != 0) "{\\L" else null;
        };
        if (head) |h| {
            if (out.len - w < h.len) return 0;
            @memcpy(out[w..][0..h.len], h);
            w += h.len;
        }
        const m = utf16ToMText(out[w..], part, caret_lf);
        if (m == 0 and part.len > 0) return 0;
        w += m;
        if (head != null) {
            if (w >= out.len) return 0;
            out[w] = '}';
            w += 1;
        }
    }
    if (face0 & 4 != 0) {
        if (w >= out.len) return 0;
        out[w] = '}';
        w += 1;
    }
    return w;
}

fn testFontTable(buf: []u8, names: []const []const u8) []const u8 {
    const size = 82 + 518 * names.len;
    @memset(buf[0..size], 0);
    std.mem.writeInt(u32, buf[0..4], @intCast(size), .little);
    buf[25] = 74;
    std.mem.writeInt(u32, buf[80..84], @intCast(names.len), .little);
    for (names, 0..) |nm, i| for (nm, 0..) |c, j| std.mem.writeInt(u16, buf[86 + 518 * i + 2 * j ..][0..2], c, .little);
    return buf[0..size];
}

test "textStyle: the pc11 font table names Arial and Helvetica Neue" {
    var tb: [82 + 518 * 2]u8 = undefined;
    const t = findFontTable(testFontTable(&tb, &.{ "Arial", "Helvetica Neue" })) orelse return error.TestUnexpectedResult;
    const room_name = [_]u8{ 0, 0, 0, 0, 0, 0, 0x2c, 0x40, 0, 0, 0, 0, 0, 0, 0x2c, 0x40, 0, 0, 4, 0, 1, 1, 0xe4, 0x38, 0x8e, 0xe3, 0x38, 0xde, 0x6e, 0x40, 0, 0, 0, 0, 0, 0, 0x80, 0x3f };
    try std.testing.expectEqual(@as(?u2, 0), textStyle(t, &room_name));
    var r = room_name;
    r[16] = 1;
    r[18] = 0;
    try std.testing.expectEqual(@as(?u2, 3), textStyle(t, &r));
    r[16] = 0;
    for ([_]u8{ 1, 2, 3 }, [_]?u2{ 1, 2, null }) |face, want| {
        r[18] = face;
        try std.testing.expectEqual(want, textStyle(t, &r));
    }
    r[16] = 2;
    r[18] = 0;
    try std.testing.expectEqual(@as(?u2, null), textStyle(t, &r));
}

test "utf16ToMTextStyled: annotation.text.multiline_styled and the pc11 underline" {
    var tb: [82 + 518]u8 = undefined;
    const t = testFontTable(&tb, &.{"Arial"});
    var styles: [114]u8 = undefined;
    _ = try std.fmt.hexToBytes(&styles, "000000000000284000000000000028400000000001015555555555756a40000000000000803f" ++
        "000000000000284000000000000028400000010001015555555555756a40000000000000803f" ++
        "000000000000384000000000000038400000000001015555555555757a40000000000000803f");
    var runs: [20]u8 = undefined;
    _ = try std.fmt.hexToBytes(&runs, "000000000c000200100000001500010019000000");
    var raw: [72]u8 = undefined;
    for ("Rosetta one\rline two bold\rline three", 0..) |c, i| std.mem.writeInt(u16, raw[2 * i ..][0..2], c, .little);
    var out: [256]u8 = undefined;
    try std.testing.expectEqualStrings("Rosetta one\\P{\\H2x;line} two {\\fArial|b1|i0|c0|p0;bold}\\Pline three", out[0..utf16ToMTextStyled(&out, &raw, t, &styles, &runs, true)]);
    var room: [38]u8 = undefined;
    _ = try std.fmt.hexToBytes(&room, "0000000000002c400000000000002c40000004000101e4388ee338de6e40000000000000803f");
    var name: [18]u8 = undefined;
    for ("Room Name", 0..) |c, i| std.mem.writeInt(u16, name[2 * i ..][0..2], c, .little);
    try std.testing.expectEqualStrings("{\\LRoom Name}", out[0..utf16ToMTextStyled(&out, &name, t, &room, &.{ 0, 0, 0, 0 }, true)]);
}

/// Write an escaped MTEXT string as group 1, with any overflow in group 3.
///
/// DXF carries long MTEXT in 250-character chunks, all but the last in group 3 and
/// the last in group 1. Chunks are cut on a UTF-8 boundary so a multi-byte
/// character is never split across two values.
fn writeMTextText(w: anytype, s: []const u8) !void {
    if (s.len <= mtext_chunk) {
        try w.print("  1\n{s}\n", .{s});
        return;
    }
    var start: usize = 0;
    while (s.len - start > mtext_chunk) {
        var end = start + mtext_chunk;
        while (end > start and (s[end] & 0xC0) == 0x80) end -= 1;
        try w.print("  3\n{s}\n", .{s[start..end]});
        start = end;
    }
    try w.print("  1\n{s}\n", .{s[start..]});
}

/// Emit one node as a DXF entity, returning whether an entity was written.
///
/// The records below follow the AC1032 dialect exactly: handle (5), owner (330), then
/// the `100 AcDbEntity` marker and the per-type marker. Those three things are not
/// decoration - they are the difference between a file the DWG converter accepts and
/// one it silently drops on the floor, which is measured, not assumed.
///
/// Only the types whose layout is confirmed by an exact size rule are handled
/// here. Anything else returns false and is counted by the caller, because emitting a
/// plausible-looking wrong entity is worse than emitting nothing: it would be
/// indistinguishable from success in a count-based comparison.
pub fn emitNode(
    w: anytype,
    stream: []const u8,
    e: Edge,
    /// The string a text (td10) writes in place of its stored one. See `dimensionText`.
    text: ?DimText,
    layer: []const u8,
    /// DXF group 370 for every entity this node writes. See `nodeLineweight`.
    lw: i16,
    /// The reference colour of the node's pen, or null for ByLayer. See `nodePen`.
    pen: ?Pen,
    /// `writeStyle` in the order of `--match-vectorworks`.
    match: bool,
    points: []Pt,
    nn: *usize,
    bbox: *[4]f64,
    /// Receives the drawn primitives when the caller walks a block definition. Null in model space.
    ext: ?*ExtRec,
    size_bad: *[128]usize,
    /// Polylines (td21) with a vertex that `polylineArcs` does not decode.
    curve_bad: *usize,
    gen: *HandleGen,
    k: f64,
    /// The ascent ratio for the drawn-text baseline shift; see `text_ascent_default`.
    ascent: f64,
    /// The owning layer's elevation, which text (td10) does not store and DXF's group
    /// 30 needs. It is the `f64` at `+526` of the layer node, scaled like any length.
    layer_z: f64,
    /// Group 330: `*Model_Space` in ENTITIES, the block's own BLOCK_RECORD in BLOCKS.
    owner: u32,
    /// True for `plainPolylineKey`, which keys a td5 or td21 on its plain form: a polyline
    /// without break or bulge handling, a circular oval as CIRCLE, no td17 locus, and text with
    /// neither the anchor nor the frame of the full form.
    plain: bool,
) !bool {
    const full = !plain;
    const z = Z{ .v = if (match and !onWorkingPlane(stream, e.off)) layer_z else 0 };
    // The node's dash style reaches each writer below through `main.cur_ltype`.
    const saved_ltype = main.cur_ltype;
    main.cur_ltype = lineTypeOf(stream, e);
    defer main.cur_ltype = saved_ltype;
    switch (e.td) {
        // Line (td2): size 140, start (y,x) at +104, end (y,x) at +120.
        2 => {
            if (e.size != 140) {
                size_bad[2] += 1;
                return false;
            }
            const x0 = coord(stream, e.off + 112) * k;
            const y0 = coord(stream, e.off + 104) * k;
            const x1 = coord(stream, e.off + 128) * k;
            const y1 = coord(stream, e.off + 120) * k;
            try w.print("0\nLINE\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\n{s}\n6\n{s}\n370\n{d}\n", .{ gen.take(), owner, layer, ltOr("ByLayer"), lw });
            try writePen(w, pen);
            try w.print("100\nAcDbLine\n10\n{d:.6}\n20\n{d:.6}\n30\n{f}\n11\n{d:.6}\n21\n{d:.6}\n31\n{f}\n", .{ x0, y0, z, x1, y1, z });
            try growRec(bbox, ext, x0, y0);
            try growRec(bbox, ext, x1, y1);
            return true;
        },
        // Rectangle (td3): size 188. A rectangle, given as one corner at +140, a unit vector
        // at +156, and two lengths at +172 and +180. The long edge runs along the unit
        // vector and the short one along its perpendicular, so the four corners are
        // rebuilt rather than read - there are only two stored coordinates, not eight.
        //
        // The unit vector's pair is (dy, dx), not (dx, dy), which is the same (y, x)
        // convention the raw points use. Deriving the other three corners this way
        // reproduces reference polylines exactly: in one document, 101 of the 644 boxes
        // rebuild a reference POLYLINE's vertex set to 0.1 mm, on the same layer, and
        // they include every polyline of two of its layers.
        3 => {
            if (e.size != 188) {
                size_bad[3] += 1;
                return false;
            }
            if (e.frame_at != 0) {
                const pl = boxPlane(stream, e, k, points[0..4]) orelse {
                    size_bad[3] += 1;
                    return false;
                };
                boxOrder(stream, e.off, points[0..4]);
                for (pl.xy) |p| try growRec(bbox, ext, p.x, p.y);
                try writePolyline(w, layer, lw, pen, match, points[0..4], if (match) linetype_gen | 1 else 1, .{ .v = pl.elev, .n = pl.n }, gen, nn, owner);
                return true;
            }
            if (!boxOutline(stream, e.off, k, points[0..4])) {
                size_bad[3] += 1;
                return false;
            }
            for (points[0..4]) |p| try growRec(bbox, ext, p.x, p.y);
            // planar.rect.asym: the match reference writes a box as `POLYLINE` 70 129.
            try writePolyline(w, layer, lw, pen, match, points[0..4], if (match) linetype_gen | 1 else 1, z, gen, nn, owner);
            return true;
        },

        // 2D locus (td17): size 120, one (y, x) pair at +104. Vectorworks writes one POINT per locus
        // in a plan block, as in the '(2D)' blocks of door.free and plugin.combined.11.
        17 => {
            if (!full or objectLocus(stream, e)) return false;
            if (e.size != 120) {
                size_bad[17] += 1;
                return false;
            }
            const x = coord(stream, e.off + 112) * k;
            const y = coord(stream, e.off + 104) * k;
            if (!std.math.isFinite(x) or !std.math.isFinite(y)) {
                size_bad[17] += 1;
                return false;
            }
            try w.print("0\nPOINT\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\n{s}\n6\nByLayer\n370\n{d}\n", .{ gen.take(), owner, layer, lw });
            try writePen(w, pen);
            try w.print("100\nAcDbPoint\n10\n{d:.6}\n20\n{d:.6}\n30\n{d:.6}\n", .{ x, y, layer_z });
            try growRec(bbox, ext, x, y);
            return true;
        },
        // Oval (td4): size 188, the layout of a rectangle (td3). The oval fills the box. See `ovalGeom`.
        // Vectorworks writes a circular oval as ELLIPSE with ratio 1, as Rosetta-Sym-2D in
        // container.symbol.hidden_class_2d shows.
        4 => {
            const o = (if (e.size == 188) ovalGeom(stream, e.off, k) else null) orelse {
                size_bad[4] += 1;
                return false;
            };
            const circle = !full and o.circle();
            try w.print("0\n{s}\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\n{s}\n6\n{s}\n370\n{d}\n", .{
                if (circle) "CIRCLE" else "ELLIPSE", gen.take(), owner, layer, ltOr("ByLayer"), lw,
            });
            try writePen(w, pen);
            if (circle) {
                try w.print("100\nAcDbCircle\n10\n{d:.6}\n20\n{d:.6}\n30\n{f}\n40\n{d:.6}\n", .{ o.c.x, o.c.y, z, std.math.hypot(o.a.x, o.a.y) });
            } else {
                const major, const minor = if (std.math.hypot(o.a.x, o.a.y) >= std.math.hypot(o.b.x, o.b.y)) .{ o.a, o.b } else .{ o.b, o.a };
                try w.print("100\nAcDbEllipse\n10\n{d:.6}\n20\n{d:.6}\n30\n{f}\n11\n{d:.6}\n21\n{d:.6}\n31\n0.0\n210\n0.0\n220\n0.0\n230\n1.0\n40\n{d:.9}\n41\n0.0\n42\n{d:.9}\n", .{
                    o.c.x, o.c.y, z, major.x, major.y, std.math.hypot(minor.x, minor.y) / std.math.hypot(major.x, major.y), 2 * std.math.pi,
                });
            }
            // ix.planar.08a344dc9f96: the reference extent of a turned oval is the box of its
            // turned bounding rectangle, wider than the oval itself.
            const hx = @abs(o.a.x) + @abs(o.b.x);
            const hy = @abs(o.a.y) + @abs(o.b.y);
            bboxGrow(bbox, o.c.x - hx, o.c.y - hy);
            bboxGrow(bbox, o.c.x + hx, o.c.y + hy);
            try extAdd(ext, .{ .ell = .{ .c = .{ o.c.x, o.c.y }, .a = .{ o.a.x, o.a.y }, .b = .{ o.b.x, o.b.y } } });
            return true;
        },

        // Arc (td6): size 210 or 206, see `arcGeom`. Vectorworks writes a sweep of 360 as
        // CIRCLE and any other sweep as ARC: full circles match a reference's CIRCLEs, and
        // 12 sector arcs match the 12 ARCs of the DWG they were imported from.
        6 => {
            const a = arcGeom(stream, e.off, e.size, k) orelse {
                size_bad[6] += 1;
                return false;
            };
            try w.print("0\n{s}\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\n{s}\n6\n{s}\n370\n{d}\n", .{
                if (a.full) "CIRCLE" else "ARC", gen.take(), owner, layer, ltOr("ByLayer"), lw,
            });
            try writePen(w, pen);
            try w.print("100\nAcDbCircle\n10\n{d:.6}\n20\n{d:.6}\n30\n{f}\n40\n{d:.6}\n", .{ a.cx, a.cy, z, a.r });
            if (!a.full) try w.print("100\nAcDbArc\n50\n{d:.9}\n51\n{d:.9}\n", .{ a.start, a.end });
            arcBbox(bbox, a);
            try extAdd(ext, .{ .arc = .{ .cx = a.cx, .cy = a.cy, .r = a.r, .start = a.start, .sweep = if (a.full) 360.0 else @mod(a.end - a.start, 360.0) } });
            return true;
        },

        // Polygon (td5): size == 144 + 16n, closed flag at +141, vertices at +144.
        // Polyline (td21): size == 144 + 36n, vertices at +144 and 36 bytes apart.
        //
        // The count is derived from the size rather than read from +142, because the
        // size is the stronger check: if the two disagree the record is not what we
        // think it is, and that is counted as a failed size rule.
        5, 21 => {
            const step: usize = if (e.td == 5) 16 else 36;
            if (e.size < 144 or (e.size - 144) % step != 0) {
                size_bad[e.td] += 1;
                return false;
            }
            const n = (e.size - 144) / step;
            if (n < 2 or n > max_verts or e.off + e.size > stream.len) {
                size_bad[e.td] += 1;
                return false;
            }
            const declared = @as(usize, std.mem.readInt(u16, stream[e.off + 142 ..][0..2], .little));
            if (declared != n) {
                size_bad[e.td] += 1;
                return false;
            }
            var i: usize = 0;
            while (i < n) : (i += 1) {
                const base = e.off + 144 + step * i;
                const g = framePoint(stream, e.frame_at, coord(stream, base + 8), coord(stream, base));
                points[i] = Pt{ .x = g[0] * k, .y = g[1] * k };
            }
            if (e.td == 5) {
                const closed = (stream[e.off + 141] & 1) != 0;
                if (match) {
                    try writePolyline(w, layer, lw, pen, true, points[0..n], linetype_gen | @intFromBool(closed), z, gen, nn, owner);
                } else {
                    try emitPolyline(w, layer, lw, pen, match, points[0..n], closed, z, gen, nn, owner);
                }
                try growPolyline(bbox, ext, points[0..n], closed);
                // ix.planar.76a55dfa0e99: the reference extent of a framed polygon is its
                // header box, which is in frame coordinates, carried into the world.
                if (e.frame_at != 0) for ([_][2]usize{ .{ 112, 104 }, .{ 128, 104 }, .{ 112, 120 }, .{ 128, 120 } }) |c| {
                    const g = framePoint(stream, e.frame_at, coord(stream, e.off + c[0]), coord(stream, e.off + c[1]));
                    try growRec(bbox, ext, g[0] * k, g[1] * k);
                };
                return true;
            }
            const m = polylineArcs(stream, e.off, n, k, points) orelse {
                curve_bad.* += 1;
                return false;
            };
            const closed = polylineClosed(stream, e.off, n);
            if ((match or full) and m == n and n < points.len and polylineBreaks(stream, e.off, n)) {
                var start: usize = 0;
                for (0..n) |v| {
                    if (v + 1 < n and vertexByte(stream, e.off, v, 16) & 0x80 != 0) continue;
                    var end = v + 1;
                    if (v + 1 == n and closed) {
                        points[n] = points[0];
                        end += 1;
                    }
                    if (end - start >= 2) try emitLwPolyline(w, layer, lw, pen, match, points[start..end], false, z, gen, nn, owner);
                    start = v + 1;
                }
            } else if ((match or full) and m < points.len and arcPolylineBreaks(stream, e.off, n) and arcBreaksFound(stream, e, n, k, points[0..m])) {
                // The same pieces with arc vertices: each corner is found in order among the
                // written points, and a piece runs from one corner to the next cut.
                var j: usize = 0;
                var start: usize = 0;
                for (0..n) |v| {
                    if (vertexByte(stream, e.off, v, 17) != vt_corner) continue;
                    j = cornerAt(stream, e, v, k, points[0..m], j).?;
                    if (v + 1 < n and vertexByte(stream, e.off, v, 16) & 0x80 != 0) continue;
                    var end = j + 1;
                    // A last vertex on the first closes nothing more.
                    if (v + 1 == n and closed and !samePoint(points[j], points[0])) {
                        points[m] = points[0];
                        end = m + 1;
                    }
                    if (end - start >= 2) try emitLwPolyline(w, layer, lw, pen, match, points[start..end], false, z, gen, nn, owner);
                    start = j + 1;
                    if (v + 1 < n) start = cornerAt(stream, e, v + 1, k, points[0..m], j).?;
                }
            } else if (match or full) {
                try emitLwPolyline(w, layer, lw, pen, match, points[0..m], closed, z, gen, nn, owner);
            } else {
                try emitPolyline(w, layer, lw, pen, match, points[0..m], closed, z, gen, nn, owner);
            }
            // The written vertices. A radius vertex is replaced by its two tangent points, and
            // the corner it replaced is not drawn.
            try growPolyline(bbox, ext, points[0..m], closed);
            return true;
        },

        // Text (td10): size == 262 + 2L + 38S + 4R + 10T + 10n. The variable part is the
        // line starts, the style records, the run records, the tab stops, `n`
        // per-character advance widths, and finally the string as `n` UTF-16LE units
        // with no length prefix, no BOM and no terminator.
        //
        // That last point is why the size rule has to hold before the string is
        // trusted: the text can only be found by counting back from the end of the
        // record, so a wrong size reads text out of the middle of the advance widths.
        // It is checked rather than assumed (docs/format/text-attributes.md, "The text
        // node").
        10 => {
            const nl = @as(usize, std.mem.readInt(u16, stream[e.off + 256 ..][0..2], .little));
            const ns = @as(usize, std.mem.readInt(u16, stream[e.off + 258 ..][0..2], .little));
            const nr = @as(usize, std.mem.readInt(u16, stream[e.off + 260 ..][0..2], .little));
            const nt = @as(usize, std.mem.readInt(u16, stream[e.off + 164 ..][0..2], .little));
            const n = @as(usize, std.mem.readInt(u16, stream[e.off + 166 ..][0..2], .little));
            if (e.off + e.size > stream.len or n == 0 or n > max_text_chars) {
                size_bad[10] += 1;
                return false;
            }
            const want = 262 + 2 * nl + 38 * ns + 4 * nr + 10 * nt + 10 * n;
            if (e.size != want) {
                size_bad[10] += 1;
                return false;
            }
            // Style 0's world size at +22 within its 38-byte record.
            const style_size = coord(stream, e.off + 262 + 2 * nl + 22);
            if (!(style_size > 0) or !std.math.isFinite(style_size)) {
                size_bad[10] += 1;
                return false;
            }
            const styles = stream[e.off + 262 + 2 * nl ..][0 .. 38 * ns];
            const style = if (main.text_font_table) |t| if (ns > 0) textStyle(t, styles[0..38]) else null else null;
            if (style) |i| main.text_styles_used |= @as(u4, 1) << i;
            const style_name = if (style) |i| text_styles[i].name else "Standard";
            const cap_ratio = if (style) |i| text_styles[i].cap_ratio else text_cap_ratio;
            const asc = if (style) |i| text_styles[i].ascent orelse ascent else ascent;
            const oy = coord(stream, e.off + 168) * k;
            const ox = coord(stream, e.off + 176) * k;
            // The unit direction of the baseline, stored as (sin, cos).
            const sn = coord(stream, e.off + 184);
            const cs = coord(stream, e.off + 192);
            // The record holds the point that `textAnchor` names. With top box alignment, and
            // in the plain form, it is the box top. DXF attachment 1 wants the
            // cap-height line, and the difference is a font metric: see `text_ascent_default`.
            const anchor = if (full) textAnchor(stream, e.off, cap_ratio, asc) else null;
            const drop = -(if (anchor) |a| a.dy else cap_ratio - asc) * style_size * k;
            const text_start = e.off + e.size - 2 * n;
            const stored = stream[text_start..][0 .. 2 * n];
            const em = style_size * k;
            const measured = if (text) |t| t.measured else null;
            const shift = if (measured) |m| (rewriteShift(stored, m) orelse 0) * em else 0;
            const x = ox + shift * cs + drop * sn;
            const y = oy + shift * sn - drop * cs;
            const height = cap_ratio * em;
            // The references of the *D blocks put the middle centre 0.01 em plus half the Arial
            // width right of the line start, and 0.57 em above the bottom of the stored frame.
            // x fits to 1e-5 in em over the horizontal linear dimensions of the references of
            // annotation.dimension, document.units and document.layer_scale.
            const centre: ?[2]f64 = blk: {
                const s0 = (text orelse break :blk null).start orelse break :blk null;
                const wd = (if (measured) |m| arialWidth("", m) else arialWidth(stored, "")) orelse break :blk null;
                var q: [5]Pt = undefined;
                const f = textFrame(stream, e, k, &q, full) orelse break :blk null;
                var bottom = f[0].y;
                for (f[1..4]) |p| bottom = @min(bottom, p.y);
                break :blk .{ s0 + (0.01 + wd / 2) * em, bottom + 0.57 * em };
            };
            const place = if (text) |t| t.place else null;
            const at = if (place) |pl| pl.at else centre orelse .{ x, y };
            const attach: u8 = if (centre != null or place != null) 5 else if (anchor) |a| a.attach else 1;
            // A plug-in's middle-centre text turned past 90 degrees is written turned by 180 less,
            // about its centre, so it reads upright (`DimText.upright`).
            const flip = attach == 5 and (if (text) |t| t.upright else false) and (cs < -1e-9 or (@abs(cs) <= 1e-9 and sn < 0));
            // A stored 1.2e-16 turned negative would print as -0.000000000.
            const dcs = if (place) |pl| pl.dir[0] else if (!flip) cs else if (@abs(cs) < 1e-12) 0 else -cs;
            const dsn = if (place) |pl| pl.dir[1] else if (!flip) sn else if (@abs(sn) < 1e-12) 0 else -sn;
            // The references write the height unrounded: 3.530533854166658 in
            // annotation.dimension.units_1_1.mm. The plain form keeps 4 decimals.
            var hb: [32]u8 = undefined;
            const hs = if (match or full) try std.fmt.bufPrint(&hb, "{d}", .{height}) else try std.fmt.bufPrint(&hb, "{d:.4}", .{height});
            var buf: [max_text_chars * 6 + 1024]u8 = undefined;
            const styled = if (style != null and !(if (text) |t| t.rewrites() else false)) utf16ToMTextStyled(&buf, stored, main.text_font_table.?, styles, stream[e.off + 262 + 2 * nl + 38 * ns ..][0 .. 4 * nr], full) else 0;
            const len = if (styled > 0) styled else utf16ToMText(&buf, stored, full);
            if (len == 0) {
                size_bad[10] += 1;
                return false;
            }
            // The text of a `*D` block is ByBlock, 62 0, as Vectorworks writes everything in one.
            const colour: u16 = if (text) |t| if (t.by_block) 0 else 256 else 256;
            try w.print("0\nMTEXT\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\n{s}\n6\nByLayer\n370\n-3\n62\n{d}\n" ++
                "100\nAcDbMText\n10\n{d:.6}\n20\n{d:.6}\n30\n{d:.6}\n40\n{s}\n41\n0.0\n" ++
                // The rotation goes out as the direction vector and *not* as group
                // 50. Group 50 is what a reader expects for a text angle, but
                // LibreDWG's `dxf2dwg` rejects the file outright - "Invalid DXF code
                // 50 for MTEXT" - and loses the whole drawing, not just the angle. The
                // direction vector loses nothing: it is how the reference DWG itself
                // stores the angle (dwgread reports `x_axis_dir` and no `rotation` for
                // MTEXT), and ezdxf derives the same angle from it. So the round trip
                // is exact and the reference is represented the way it is written.
                "71\n{d}\n72\n1\n7\n{s}\n" ++
                "11\n{d:.9}\n21\n{d:.9}\n31\n0.0\n210\n0.0\n220\n0.0\n230\n1.0\n", .{
                gen.take(), owner,  layer,      colour, at[0], at[1], layer_z,
                hs,         attach, style_name, dcs,    dsn,
            });
            const body = if (text) |t| t.text orelse buf[0..len] else buf[0..len];
            if (text != null and text.?.aligned) {
                var pre: [buf.len + 4]u8 = undefined;
                try writeMTextText(w, try std.fmt.bufPrint(&pre, "\\A1;{s}", .{body}));
            } else try writeMTextText(w, body);
            try growRec(bbox, ext, x, y);
            // Vectorworks counts the frame of a rewritten text in its extent, and the frame
            // starts where the new text starts. document.units.cm takes its $EXTMAX y from it.
            // The text of a `*D` block writes no WIPEOUT, and its frame stays in the extent:
            // annotation.dimension.radial takes its $EXTMAX y from it.
            if (if (text) |t| t.rewrites() else false) {
                var q: [5]Pt = undefined;
                if (textFrame(stream, e, k, &q, full)) |f| for (f, 0..) |p, i| {
                    const s = if (i == 0 or i == 3) shift else 0;
                    try growRec(bbox, ext, p.x + s * cs, p.y + s * sn);
                };
            }
            return true;
        },

        else => return false,
    }
}

/// A polyline (td21) vertex holds its type at +17. Bit 7 of +16 is set when the segment that starts at the
/// vertex is drawn. The last vertex has it set in all 92 polylines of one document that the
/// reference writes closed, and clear in all 24 that it writes open.
pub const vt_corner = 0;

pub const vt_bezier = 1;

pub const vt_radius = 4;

pub fn vertexByte(stream: []const u8, off: usize, i: usize, at: usize) u8 {
    return stream[off + 144 + 36 * i + at];
}

pub fn polylineClosed(stream: []const u8, off: usize, n: usize) bool {
    return vertexByte(stream, off, n - 1, 16) & 0x80 != 0;
}

/// Whether the polyline (td21) at `off` has only corner vertices and a hidden segment before its
/// last vertex. Vectorworks writes such a polyline as one open piece per run of drawn segments,
/// cut at each hidden segment and at the first vertex: the 29 vertices of
/// building.curtain_wall.straight become 5 LWPOLYLINEs and 7 LINEs, and the closed square of
/// document.polybreak with one hidden side becomes a LINE and an LWPOLYLINE of 3 vertices.
fn polylineBreaks(stream: []const u8, off: usize, n: usize) bool {
    var hidden = false;
    for (0..n) |i| {
        if (vertexByte(stream, off, i, 17) != vt_corner) return false;
        if (i + 1 < n and vertexByte(stream, off, i, 16) & 0x80 == 0) hidden = true;
    }
    return hidden;
}

/// `polylineBreaks` for a polyline with arc vertices (`vt_arc`). Each arc lies between two
/// corners and two drawn segments, and the first and last vertices are corners, so every hidden
/// segment runs between two corners that the written points keep. plugin.combined.11's HVAC
/// Splitter holds 11 vertices, 2 of them arcs and 3 segments hidden. Vectorworks writes it as
/// 2 LWPOLYLINEs that carry the arcs as bulges, and a LINE.
fn arcPolylineBreaks(stream: []const u8, off: usize, n: usize) bool {
    var hidden = false;
    var arcs = false;
    for (0..n) |i| {
        const t = vertexByte(stream, off, i, 17);
        if (t == vt_arc) {
            if (i == 0 or i + 1 == n) return false;
            if (vertexByte(stream, off, i - 1, 17) != vt_corner or vertexByte(stream, off, i + 1, 17) != vt_corner) return false;
            if (vertexByte(stream, off, i - 1, 16) & 0x80 == 0 or vertexByte(stream, off, i, 16) & 0x80 == 0) return false;
            arcs = true;
        } else if (t != vt_corner) return false;
        if (i + 1 < n and vertexByte(stream, off, i, 16) & 0x80 == 0) hidden = true;
    }
    return hidden and arcs;
}

/// The index of corner vertex `v` among the written points `pts`, from index `from` on, or null.
fn cornerAt(stream: []const u8, e: Edge, v: usize, k: f64, pts: []const Pt, from: usize) ?usize {
    const base = e.off + 144 + 36 * v;
    const g = framePoint(stream, e.frame_at, coord(stream, base + 8), coord(stream, base));
    const p = Pt{ .x = g[0] * k, .y = g[1] * k };
    for (from..pts.len) |j| if (samePoint(pts[j], p)) return j;
    return null;
}

/// Whether `cornerAt` finds every corner vertex of the polyline at `e`, in order.
fn arcBreaksFound(stream: []const u8, e: Edge, n: usize, k: f64, pts: []const Pt) bool {
    var j: usize = 0;
    for (0..n) |v| {
        if (vertexByte(stream, e.off, v, 17) != vt_corner) continue;
        j = cornerAt(stream, e, v, k, pts, j) orelse return false;
    }
    return true;
}

/// Rewrite the vertices `pts[0..n]` of a polyline (td21) in place for DXF and return how
/// many remain, or null when a radius vertex lacks a corner on each side. `pts.len` is the
/// room for the rewritten vertices. `scale` is the factor from stream units to the units of
/// `pts`, and it applies to the stored radius at +20.
///
/// A `vt_radius` vertex lies on an arc from the vertex before it to the vertex after
/// it. The circle through the three points gives the stored radius at +20 to 1e-6 in
/// 1548 of the 1629 radius vertices of the corpus that sit between two corners and
/// store a nonzero radius. A reference DWG draws each such arc as one bulge on the
/// vertex before and drops the radius vertex. On 19 reference polylines with arcs
/// whose vertices match our export, every bulge agrees with the bulge from the three
/// points to 4.9e-10.
///
/// A radius vertex needs a corner on each side. At either end of an open polyline
/// it has no second neighbour. A `vt_arc` vertex becomes the two tangent points of its
/// fillet arc, as `arcFillet` gives them. Bezier and cubic vertices (types 1 and 2) are
/// written as corners.
pub fn polylineArcs(stream: []const u8, off: usize, n: usize, scale: f64, pts: []Pt) ?usize {
    const closed = polylineClosed(stream, off, n);
    var radius: usize = 0;
    var arcs: usize = 0;
    for (0..n) |i| {
        if (vertexByte(stream, off, i, 17) == vt_arc) arcs += 1;
        if (vertexByte(stream, off, i, 17) != vt_radius) continue;
        radius += 1;
        if (!closed and (i == 0 or i == n - 1)) return null;
        const a = (i + n - 1) % n;
        const b = (i + 1) % n;
        if (vertexByte(stream, off, a, 17) != vt_corner or vertexByte(stream, off, b, 17) != vt_corner) return null;
    }
    // Each arc vertex may write two points. The input moves to the end of `pts`, and the
    // output is written from the front. A polyline that does not fit keeps its arc vertices
    // as corners.
    const fit = arcs > 0 and pts.len >= 2 * n + 1;
    if (radius == 0 and !fit) return n;
    // Bulges first, while every index still names its source vertex.
    for (0..n) |i| {
        if (vertexByte(stream, off, i, 17) != vt_radius) continue;
        pts[(i + n - 1) % n].bulge = arcBulge(pts[(i + n - 1) % n], pts[i], pts[(i + 1) % n]);
    }
    if (!fit) {
        var m: usize = 0;
        for (0..n) |i| {
            if (vertexByte(stream, off, i, 17) == vt_radius) continue;
            pts[m] = pts[i];
            m += 1;
        }
        return m;
    }
    const src = pts.len - n;
    std.mem.copyBackwards(Pt, pts[src..], pts[0..n]);
    // Before vertex i is read the output fills pts[0..2i], and its neighbours lie at
    // src + i - 1 and later, with src >= n + 1. Vertex 0 is overwritten first, so it is
    // kept here for the last vertex of a closed polyline.
    const first = pts[src];
    var m: usize = 0;
    // A fillet that uses a whole edge puts its tangent point on the corner at the far end.
    // The reference writes that point once, with the bulge of the arc that starts there.
    var fillet_last = false;
    var fillet_first = false;
    for (0..n) |i| {
        const t = vertexByte(stream, off, i, 17);
        if (t == vt_radius) continue;
        const v = pts[src + i];
        if (t == vt_arc and (closed or (i != 0 and i != n - 1))) {
            const ia = (i + n - 1) % n;
            const ib = (i + 1) % n;
            const a = if (ia == 0) first else pts[src + ia];
            const b = if (ib == 0) first else pts[src + ib];
            const r = coord(stream, off + 144 + 36 * i + 20) * scale;
            if (arcFillet(a, vertexByte(stream, off, ia, 17), v, r, b, vertexByte(stream, off, ib, 17))) |f| {
                if (m > 0 and samePoint(pts[m - 1], f[0]) and pts[m - 1].bulge == 0) m -= 1;
                pts[m] = f[0];
                pts[m + 1] = f[1];
                m += 2;
                fillet_last = true;
                if (i == 0) fillet_first = true;
                continue;
            }
        }
        if (fillet_last and samePoint(pts[m - 1], v)) m -= 1;
        pts[m] = v;
        m += 1;
        fillet_last = false;
    }
    if (closed and (fillet_last or fillet_first) and m > 1 and pts[m - 1].bulge == 0 and samePoint(pts[m - 1], pts[0])) m -= 1;
    return m;
}

/// Whether two points are equal to the rounding of a coordinate of their size.
fn samePoint(a: Pt, b: Pt) bool {
    const tol = 1e-9 * (1 + @max(@abs(a.x), @abs(a.y)));
    return @abs(a.x - b.x) <= tol and @abs(a.y - b.y) <= tol;
}

const vt_arc = 3;

/// The fillet of a `vt_arc` vertex `v` between neighbours `a` and `b` of types `ta` and `tb`.
/// The arc is tangent to both edges at the two returned points, and the first carries the bulge.
///
/// An edge to a corner neighbour is used whole. An edge to a bezier, cubic or arc
/// neighbour is used to its midpoint. A stored radius `r` puts each tangent point at
/// r / tan(theta) from `v`, where theta is half the angle between the edges, up to the shorter
/// usable edge length. Radius 0 puts both tangent points there. Null for a
/// straight or folded vertex, a radius neighbour, or a tangent length of 0. The vertex is
/// then written as a corner.
fn arcFillet(a: Pt, ta: u8, v: Pt, r: f64, b: Pt, tb: u8) ?[2]Pt {
    const share = struct {
        pub fn of(t: u8) ?f64 {
            return switch (t) {
                vt_corner => 1.0,
                vt_bezier, vt_cubic, vt_arc => 0.5,
                else => null,
            };
        }
    }.of;
    const sa = share(ta) orelse return null;
    const sb = share(tb) orelse return null;
    const la = std.math.hypot(a.x - v.x, a.y - v.y);
    const lb = std.math.hypot(b.x - v.x, b.y - v.y);
    if (!(la > 0) or !(lb > 0) or !std.math.isFinite(r)) return null;
    const ua = Pt{ .x = (a.x - v.x) / la, .y = (a.y - v.y) / la };
    const ub = Pt{ .x = (b.x - v.x) / lb, .y = (b.y - v.y) / lb };
    const angle = std.math.atan2(@abs(ua.x * ub.y - ua.y * ub.x), ua.x * ub.x + ua.y * ub.y);
    const theta = angle / 2;
    if (!(theta > 1e-12) or !(theta < std.math.pi / 2.0 - 1e-12)) return null;
    const t = @min(sa * la, sb * lb, if (r == 0) std.math.inf(f64) else @abs(r) / @tan(theta));
    if (!(t > 0) or !std.math.isFinite(t)) return null;
    // The arc turns through pi minus the angle between the edges, to the left when the
    // path a -> v -> b turns left.
    const turn = (v.x - a.x) * (b.y - v.y) - (v.y - a.y) * (b.x - v.x);
    const q = @tan((std.math.pi - angle) / 4);
    return .{
        .{ .x = v.x + ua.x * t, .y = v.y + ua.y * t, .bulge = if (turn > 0) q else -q },
        .{ .x = v.x + ub.x * t, .y = v.y + ub.y * t },
    };
}

/// The bulge of the arc from `a` through `p` to `b`. The inscribed angle at `p` is
/// pi minus half the arc's included angle, so a quarter of that angle is
/// (pi - angle apb) / 2. Collinear points with `p` between give 0.
fn arcBulge(a: Pt, p: Pt, b: Pt) f64 {
    const ax = a.x - p.x;
    const ay = a.y - p.y;
    const bx = b.x - p.x;
    const by = b.y - p.y;
    const apb = std.math.atan2(@abs(ax * by - ay * bx), ax * bx + ay * by);
    const side = (b.x - a.x) * (p.y - a.y) - (b.y - a.y) * (p.x - a.x);
    const t = @tan((std.math.pi - apb) / 2);
    return if (side > 0) -t else t;
}

/// The four corners of a rectangle (td3, size 188) in perimeter order, in the
/// output unit. The direction at +156 is not scaled by k. The corner and the two
/// lengths scale.
///
/// An axis-aligned box may store a zero vector. Its lengths then describe nothing, and
/// the function returns false.
/// An arc (td6) as DXF wants it: centre, radius, and angles in degrees counter-clockwise
/// from +x. `full` is a circle.
pub const Arc = struct { cx: f64, cy: f64, r: f64, start: f64, end: f64, full: bool };

/// Read an arc (td6). Two sizes occur. The 210-byte node has an f64 at +136.
/// The 206-byte node, written by format versions 0x8A8 and 0x9C0, has 4 bytes there,
/// so every later field sits 4 bytes earlier. From +144 (or +140), all (y, x): the
/// point P1, the point P2 and the centre C. Then the angle of P2 about C, measured from
/// +y towards +x, and the sweep from P2 to P1 in the same sense, both in degrees. A
/// sweep of 360 is a full circle. In DXF terms the arc runs counter-clockwise from P1
/// to P2. Each field holds on 921 of 921 nodes measured.
///
/// The radius is not stored. It is read as |P2 - C| and must equal |P1 - C|. A node
/// where the two differ is refused, and the caller counts it in `size_bad[6]`.
pub fn arcGeom(stream: []const u8, off: usize, size: usize, k: f64) ?Arc {
    if (size != 210 and size != 206) return null;
    if (off + size > stream.len) return null;
    const b: usize = if (size == 210) off + 4 else off;
    const p1y = coord(stream, b + 140);
    const p1x = coord(stream, b + 148);
    const p2y = coord(stream, b + 156);
    const p2x = coord(stream, b + 164);
    const cy = coord(stream, b + 172);
    const cx = coord(stream, b + 180);
    const a_end = coord(stream, b + 188);
    const sweep = coord(stream, b + 196);
    const r = std.math.hypot(p2x - cx, p2y - cy);
    const r1 = std.math.hypot(p1x - cx, p1y - cy);
    if (!(r > 0) or !std.math.isFinite(r) or !std.math.isFinite(a_end)) return null;
    if (@abs(r1 - r) > 1e-7 * @max(1.0, r)) return null;
    if (!(sweep > 0 and sweep <= 360)) return null;
    const end = @mod(90.0 - a_end, 360.0);
    return .{
        .cx = cx * k,
        .cy = cy * k,
        .r = r * k,
        .start = @mod(end - sweep, 360.0),
        .end = end,
        .full = sweep == 360.0,
    };
}

/// The point P1 of the arc (td6) at `off` of `size`, as (x, y) in stream units. See `arcGeom`.
fn arcP1(stream: []const u8, off: usize, size: usize) [2]f64 {
    const b: usize = if (size == 210) off + 4 else off;
    return .{ coord(stream, b + 148), coord(stream, b + 140) };
}

/// Grow `b` by the arc itself: its two ends and every axis crossing inside the sweep.
pub fn arcBbox(b: *[4]f64, a: Arc) void {
    const sweep = if (a.full) 360.0 else @mod(a.end - a.start, 360.0);
    const ends = [_]f64{ a.start, a.start + sweep };
    for (ends) |deg| {
        const t = std.math.degreesToRadians(deg);
        bboxGrow(b, a.cx + a.r * @cos(t), a.cy + a.r * @sin(t));
    }
    var q: f64 = 0;
    while (q < 720) : (q += 90) {
        if (q > a.start and q < a.start + sweep) {
            const t = std.math.degreesToRadians(q);
            bboxGrow(b, a.cx + a.r * @cos(t), a.cy + a.r * @sin(t));
        }
    }
}

/// One end marker of a td2 or td6, from a 10-byte group of the td125 that follows the object as
/// its next sibling. The td125 is 100 bytes, with the group of the beginning at +80 and the
/// group of the end at +90. In a group, byte 0 is the style, the u16 at +2 the length and the
/// u16 at +8 the width, both in 1/16384 in on the page, byte 4 the angle in degrees, and byte 7
/// is 1 when the marker shows; 0 and 255 leave it out (the seating section's line holds 255 at
/// its beginning, where nothing is drawn). Styles 0, 1 and 2 are drawn: an arrow with straight
/// sides, as entertainment.seating_section.single writes it, and the arrow with curved sides and
/// the stadium centred on the end that option.markers writes. Lengths are in mm on the page.
const EndMarker = struct { style: u8, length: f64, width: f64, angle: f64 };

pub fn endMarkers(stream: []const u8, tree: *const Tree, off: usize) ?[2]?EndMarker {
    const i = tree.by_off.get(off) orelse return null;
    const m = tree.next_sibling[i];
    if (m == Tree.no_node or tree.td[m] != 125) return null;
    const mo = tree.off[m];
    if (mo + 100 > stream.len or std.mem.readInt(u32, stream[mo..][0..4], .little) != 100) return null;
    var out: [2]?EndMarker = .{ null, null };
    for (&out, 0..) |*o, j| {
        const g = stream[mo + 80 + 10 * j ..][0..10];
        if (g[0] > 2 or g[7] == 0 or g[7] == 255) continue;
        const inch = 25.4 / 16384.0;
        o.* = .{
            .style = g[0],
            .length = @as(f64, @floatFromInt(std.mem.readInt(u16, g[2..4], .little))) * inch,
            .width = @as(f64, @floatFromInt(std.mem.readInt(u16, g[8..10], .little))) * inch,
            .angle = @floatFromInt(g[4]),
        };
    }
    if (out[0] == null and out[1] == null) return null;
    return out;
}

const marker_steps = 32;

/// The outline of `m` with its end at the origin, +x into the object and +y to its left. The
/// arrow runs from the end of one side to the tip and out along the other side. Each side is a
/// quadratic Bezier from the tip whose control point option.markers places at 0.532352 of the
/// length and 0.0494 of the half width. The straight arrow is its three corners, from one side
/// through the tip. The stadium is closed and starts on its axis, its caps as wide as the marker.
fn markerOutline(m: EndMarker, out: *[4 * marker_steps + 5]Pt) []Pt {
    const steps: f64 = @floatFromInt(marker_steps);
    if (m.style == 0) {
        const h = m.length * @tan(std.math.degreesToRadians(m.angle));
        out[0..3].* = .{ .{ .x = m.length, .y = -h }, .{ .x = 0, .y = 0 }, .{ .x = m.length, .y = h } };
        return out[0..3];
    }
    if (m.style == 1) {
        const l = m.length;
        const h = l * @tan(std.math.degreesToRadians(m.angle));
        for (out[0 .. 2 * marker_steps + 1], 0..) |*p, i| {
            const side: f64 = if (i < marker_steps) -1 else 1;
            const u = @as(f64, @floatFromInt(if (i < marker_steps) marker_steps - i else i - marker_steps)) / steps;
            const b = 2 * u * (1 - u);
            p.* = .{ .x = b * 0.532352 * l + u * u * l, .y = side * (b * 0.0494 * h + u * u * h) };
        }
        return out[0 .. 2 * marker_steps + 1];
    }
    const r = m.width / 2;
    const c = m.length / 2 - r;
    var n: usize = 0;
    for (0..4) |q| {
        const cu: f64 = if (q == 0 or q == 3) c else -c;
        for (@as(usize, if (q == 2) 1 else 0)..marker_steps + 1) |j| {
            const t = -std.math.pi / 2.0 * (@as(f64, @floatFromInt(q)) + @as(f64, @floatFromInt(j)) / steps);
            out[n] = .{ .x = cu + r * @cos(t), .y = r * @sin(t) };
            n += 1;
        }
        if (q == 0 or q == 2) {
            out[n] = .{ .x = 0, .y = if (q == 0) -r else r };
            n += 1;
        }
    }
    out[n - 1] = out[0];
    return out[0..n];
}

/// Where the markers of `e` sit, beginning first, with the direction into the object in
/// radians, in stream units. A td6 begins at its DXF end, which Vectorworks stores as P2.
///
/// On an arc, a marker of length `lens[i]` (stream units) lies along the chord from its end to
/// the point of the arc's circle that length away, so its base sits on the circle: asin(L / 2r)
/// off the tangent, towards the centre. plugin.combined.12's arrow, 126.969 long on an arc of
/// radius 685.8, runs at -5.311 (written -5). A line is the limit of a large radius.
/// No point of the circle is that far from the end when the marker is longer than the circle's
/// diameter. Such a marker turns atan(1/2), 26.565 degrees, off the tangent towards the centre.
/// That is a fit to one arc: option.markers' two arrows, 158.75 long on a radius of 11.75, run
/// 26.5 and 26.75 degrees off the tangent before `wholeDegree`. 26.625, half the sweep less 45,
/// fits them too.
const MarkerEnd = struct { x: f64, y: f64, dir: f64 };

fn markerEnds(stream: []const u8, e: Edge, lens: [2]f64) ?[2]MarkerEnd {
    if (e.td == 2) {
        if (e.size != 140 or e.off + e.size > stream.len) return null;
        const x0 = coord(stream, e.off + 112);
        const y0 = coord(stream, e.off + 104);
        const x1 = coord(stream, e.off + 128);
        const y1 = coord(stream, e.off + 120);
        if (x0 == x1 and y0 == y1) return null;
        const d = std.math.atan2(y1 - y0, x1 - x0);
        return .{ .{ .x = x0, .y = y0, .dir = d }, .{ .x = x1, .y = y1, .dir = d + std.math.pi } };
    }
    const a = arcGeom(stream, e.off, e.size, 1) orelse return null;
    if (a.full) return null;
    const t1 = std.math.degreesToRadians(a.end);
    const t0 = std.math.degreesToRadians(a.start);
    return .{
        .{ .x = a.cx + a.r * @cos(t1), .y = a.cy + a.r * @sin(t1), .dir = t1 - std.math.pi / 2.0 - chordTurn(lens[0], a.r) },
        .{ .x = a.cx + a.r * @cos(t0), .y = a.cy + a.r * @sin(t0), .dir = t0 + std.math.pi / 2.0 + chordTurn(lens[1], a.r) },
    };
}

/// The angle between an arc's tangent at an end and the chord from that end to the circle
/// point `len` away, for a circle of radius `r`; atan(1/2) when no point is that far (see
/// `MarkerEnd`), and 0 for no marker.
fn chordTurn(len: f64, r: f64) f64 {
    const s = len / (2 * r);
    if (s > 1) return std.math.atan(@as(f64, 0.5));
    return if (s > 0) std.math.asin(s) else 0;
}

/// `dir` (radians) turned to a whole degree towards zero, taken as a signed angle in
/// [-180, 180), and returned in [0, 360). The line arrows of plugin.combined.11 and .12 run at
/// 5, 2, 1 and 0 degrees where their lines run at 5.44, 2.51, 1.53 and 0.89, and option.markers'
/// arrow fits this within 0.0002. The arc arrow of plugin.combined.12 runs at -5 where its chord
/// runs at -5.311: towards zero, not down. So a fractional direction between 180 and 360
/// degrees turns one degree up. No reference holds a line arrow there.
fn wholeDegree(dir: f64) f64 {
    const deg = @mod(std.math.radiansToDegrees(dir) + 180.0, 360.0) - 180.0;
    return std.math.degreesToRadians(@mod(@trunc(deg + std.math.copysign(@as(f64, 1e-9), deg)), 360.0));
}

/// Write each marker of `ms` as a closed POLYLINE and a solid HATCH over it, in the pen of the
/// object. `scale` is the layer scale, which takes page mm to stream units. Vectorworks leaves
/// the markers out of the drawing extent, so they do not grow it. Returns the entities written.
pub fn writeEndMarkers(w: anytype, stream: []const u8, e: Edge, ms: [2]?EndMarker, layer: []const u8, lw: i16, pen: ?Pen, match: bool, k: f64, scale: f64, z: Z, gen: *HandleGen, nn: *usize, owner: u32) !usize {
    if (!(scale > 0) or !std.math.isFinite(scale)) return 0;
    var lens: [2]f64 = .{ 0, 0 };
    for (ms, &lens) |mo, *l| if (mo) |m| {
        l.* = m.length * scale;
    };
    const ends = markerEnds(stream, e, lens) orelse return 0;
    const fill: FillColour = .{ .vw = 0, .aci = if (pen) |p| p.aci else 7, .rgb = if (pen) |p| p.rgb orelse 0 else 0 };
    var buf: [4 * marker_steps + 5]Pt = undefined;
    var n: usize = 0;
    for (ms, ends) |mo, at| {
        const m = mo orelse continue;
        const q = markerOutline(m, &buf);
        // An arrow turns to a whole degree (`wholeDegree`). option.markers' stadium keeps the
        // exact direction: turned, it lands 2.08 off against 0.68.
        const dir = if (m.style == 2) at.dir else wholeDegree(at.dir);
        const ca = @cos(dir) * scale;
        const sa = @sin(dir) * scale;
        for (q) |*p| {
            const x = p.x;
            const y = p.y;
            p.* = .{ .x = (at.x + x * ca - y * sa) * k, .y = (at.y + x * sa + y * ca) * k };
        }
        try writePolyline(w, layer, lw, pen, match, q, linetype_gen | 1, z, gen, nn, owner);
        const outline = if (m.style == 2) q else blk: {
            buf[q.len] = q[0];
            break :blk buf[0 .. q.len + 1];
        };
        try emitHatch(w, layer, outline, z.v, fill, gen, owner);
        n += 2;
    }
    return n;
}

test "writeEndMarkers: the straight arrow at the end of a line, as entertainment.seating_section.single writes it" {
    const gpa = std.testing.allocator;
    // A td2 from (3000, 4000) to (3000, 5000), with y before x at +104 and +120; the marker is
    // 2048/16384 in long at 15 degrees on a 1:50 layer.
    var st = [_]u8{0} ** 140;
    for ([4]f64{ 4000, 3000, 5000, 3000 }, 0..) |v, i| std.mem.writeInt(u64, st[104 + 8 * i ..][0..8], @bitCast(v), .little);
    const m: EndMarker = .{ .style = 0, .length = 2048 * 25.4 / 16384.0, .width = 0, .angle = 15 };
    var out: std.Io.Writer.Allocating = .init(gpa);
    defer out.deinit();
    var gen = HandleGen{};
    var nn: usize = 0;
    const n = try writeEndMarkers(&out.writer, &st, .{ .owner = 0, .off = 0, .td = 2, .size = 140 }, .{ null, m }, "0", 5, null, false, 1, 50, .{ .v = 0 }, &gen, &nn, 0);
    try std.testing.expectEqual(@as(usize, 2), n);
    const text = out.written();
    // The reference's three corners, side, tip and side, and a 3-edge solid HATCH.
    for ([_][]const u8{ "2957.463066\n20\n4841.250000", "3000.000000\n20\n5000.000000", "3042.536934\n20\n4841.250000" }) |v|
        try std.testing.expect(std.mem.indexOf(u8, text, v) != null);
    try std.testing.expect(std.mem.indexOf(u8, text, "\n93\n3\n") != null);
}

/// A 210-byte td6 with centre (cx, cy), radius r, from P1 at `start` to P2 at `end` degrees,
/// counter-clockwise, in the layout `arcGeom` reads.
fn testArc(cx: f64, cy: f64, r: f64, start: f64, end: f64) [210]u8 {
    var st = [_]u8{0} ** 210;
    const s = std.math.degreesToRadians(start);
    const t = std.math.degreesToRadians(end);
    const v = [_]f64{ cy + r * @sin(s), cx + r * @cos(s), cy + r * @sin(t), cx + r * @cos(t), cy, cx, 90.0 - end, @mod(end - start, 360.0) };
    for (v, 0..) |x, i| std.mem.writeInt(u64, st[4 + 140 + 8 * i ..][0..8], @bitCast(x), .little);
    return st;
}

test "writeEndMarkers: the arrow at the end of an arc lies on the chord to the circle point its length away, as plugin.combined.12 writes it" {
    const gpa = std.testing.allocator;
    // A half circle of radius 685.8 about the origin from 270 to 90 degrees; the arrow at its
    // end (90 degrees, the td6's beginning) is 1638/16384 in long at 30 degrees on a 1:50 layer.
    const st = testArc(0, 0, 685.8, 270, 90);
    const e = Edge{ .owner = 0, .off = 0, .td = 6, .size = 210 };
    const m: EndMarker = .{ .style = 0, .length = 1638 * 25.4 / 16384.0, .width = 0, .angle = 30 };
    const ends = markerEnds(&st, e, .{ m.length * 50, 0 }).?;
    // asin(126.969 / 1371.6) off the tangent (0 degrees), towards the centre.
    try std.testing.expectApproxEqAbs(-5.3115, std.math.radiansToDegrees(ends[0].dir), 1e-4);
    try std.testing.expectApproxEqAbs(355.0, std.math.radiansToDegrees(wholeDegree(ends[0].dir)), 1e-9);
    var out: std.Io.Writer.Allocating = .init(gpa);
    defer out.deinit();
    var gen = HandleGen{};
    var nn: usize = 0;
    try std.testing.expectEqual(@as(usize, 2), try writeEndMarkers(&out.writer, &st, e, .{ m, null }, "0", 5, null, false, 1, 50, .{ .v = 0 }, &gen, &nn, 0));
    // The reference's side corners, to 1e-3: (120.0968, 601.7073) and (132.8748, 747.7606).
    const text = out.written();
    for ([_][]const u8{ "120.096", "601.707", "132.874", "747.760" }) |v| try std.testing.expect(std.mem.indexOf(u8, text, v) != null);
}

test "wholeDegree: towards zero on the signed angle, so a fractional negative direction turns up" {
    const cases = [_][2]f64{ .{ 5.44, 5 }, .{ 0.89, 0 }, .{ 19.67, 19 }, .{ -5.311, 355 }, .{ -2.862, 358 }, .{ -0.5, 0 }, .{ 270, 270 }, .{ -90, 270 }, .{ 180, 180 }, .{ 4.9999999999, 5 } };
    for (cases) |c| try std.testing.expectApproxEqAbs(c[1], std.math.radiansToDegrees(wholeDegree(std.math.degreesToRadians(c[0]))), 1e-9);
}

test "markerEnds: a marker longer than the circle's diameter turns atan(1/2) towards the centre, as option.markers' arrows" {
    // option.markers' arc: radius 11.75 about (33.5, 41.25), 17.5 to 160.75 degrees; its arrows
    // are 158.75 long, more than the 23.5 diameter. The reference writes them at 44 and 134
    // degrees, the tangents 70.75 and 107.5 turned by 26.565 and taken to the whole degree.
    const st = testArc(33.5, 41.25, 11.75, 17.5, 160.75);
    const ends = markerEnds(&st, .{ .owner = 0, .off = 0, .td = 6, .size = 210 }, .{ 158.75, 158.75 }).?;
    const half = std.math.radiansToDegrees(std.math.atan(@as(f64, 0.5)));
    try std.testing.expectApproxEqAbs(70.75 - half, std.math.radiansToDegrees(ends[0].dir), 1e-9);
    try std.testing.expectApproxEqAbs(107.5 + half, std.math.radiansToDegrees(ends[1].dir), 1e-9);
    try std.testing.expectApproxEqAbs(44, std.math.radiansToDegrees(wholeDegree(ends[0].dir)), 1e-9);
    try std.testing.expectApproxEqAbs(134, std.math.radiansToDegrees(wholeDegree(ends[1].dir)), 1e-9);
    // With 10 units, the turn is asin(10 / 23.5) towards the centre at each end.
    const near = markerEnds(&st, .{ .owner = 0, .off = 0, .td = 6, .size = 210 }, .{ 10, 10 }).?;
    const turn = std.math.radiansToDegrees(std.math.asin(@as(f64, 10.0 / 23.5)));
    try std.testing.expectApproxEqAbs(70.75 - turn, std.math.radiansToDegrees(near[0].dir), 1e-9);
    try std.testing.expectApproxEqAbs(107.5 + turn, std.math.radiansToDegrees(near[1].dir), 1e-9);
    // No marker, no turn.
    const none = markerEnds(&st, .{ .owner = 0, .off = 0, .td = 6, .size = 210 }, .{ 0, 0 }).?;
    try std.testing.expectApproxEqAbs(70.75, std.math.radiansToDegrees(none[0].dir), 1e-9);
}

test "markerOutline: the arrow and the stadium of option.markers" {
    var buf: [4 * marker_steps + 5]Pt = undefined;
    const arrow = markerOutline(.{ .style = 1, .length = 3.175, .width = 0, .angle = 15 }, &buf);
    try std.testing.expectEqual(@as(usize, 65), arrow.len);
    try std.testing.expectEqual(Pt{ .x = 0, .y = 0 }, arrow[32]);
    const t = 3.175 * @tan(std.math.degreesToRadians(15.0));
    try std.testing.expectApproxEqAbs(-t, arrow[0].y, 1e-12);
    try std.testing.expectApproxEqAbs(t, arrow[64].y, 1e-12);
    const a = std.math.degreesToRadians(19.0);
    const x0 = 4.5 + (arrow[0].x * @cos(a) - arrow[0].y * @sin(a)) * 50;
    const y0 = 6.25 + (arrow[0].x * @sin(a) + arrow[0].y * @cos(a)) * 50;
    try std.testing.expectApproxEqAbs(168.4497450722002, x0, 1e-6);
    try std.testing.expectApproxEqAbs(17.71448299185022, y0, 1e-6);
    const x8 = 4.5 + (arrow[8].x * @cos(a) - arrow[8].y * @sin(a)) * 50;
    const y8 = 6.25 + (arrow[8].x * @sin(a) + arrow[8].y * @cos(a)) * 50;
    try std.testing.expectApproxEqAbs(126.9432225444527, x8, 1e-3);
    try std.testing.expectApproxEqAbs(22.27164160226643, y8, 1e-3);

    const stadium = markerOutline(.{ .style = 2, .length = 4.7625, .width = 3.175, .angle = 1 }, &buf);
    try std.testing.expectEqual(@as(usize, 133), stadium.len);
    try std.testing.expectEqual(stadium[0], stadium[132]);
    try std.testing.expectApproxEqAbs(4.7625 / 2.0, stadium[0].x, 1e-12);
    try std.testing.expectApproxEqAbs(-1.5875, stadium[33].y, 1e-12);
    try std.testing.expectApproxEqAbs(1.5875, stadium[99].y, 1e-12);
}

/// An oval: centre `c` and the two half axes `a` and `b`, in drawing units.
const Oval = struct {
    c: Pt,
    a: Pt,
    b: Pt,

    pub fn circle(o: Oval) bool {
        const ra = std.math.hypot(o.a.x, o.a.y);
        return @abs(ra - std.math.hypot(o.b.x, o.b.y)) <= 1e-9 * @max(1.0, ra);
    }

    /// The point at angle `t` in radians from half axis `a` towards `b`.
    pub fn at(o: Oval, t: f64) Pt {
        return .{ .x = o.c.x + o.a.x * @cos(t) + o.b.x * @sin(t), .y = o.c.y + o.a.y * @cos(t) + o.b.y * @sin(t) };
    }
};

/// The oval of an oval node (td4). Its record has the rectangle (td3) layout, and `boxCorners`
/// rebuilds the box the oval is inscribed in. A table plug-in's td 4 table top with
/// lengths 609.6 x 609.6 and header box -304.8..304.8 is drawn by Vectorworks as a
/// 609.6 mm circle.
fn ovalGeom(stream: []const u8, off: usize, k: f64) ?Oval {
    var q: [4]Pt = undefined;
    if (off + 188 > stream.len or !boxCorners(stream, off, k, &q)) return null;
    const o = Oval{
        .c = .{ .x = (q[0].x + q[2].x) / 2, .y = (q[0].y + q[2].y) / 2 },
        .a = .{ .x = (q[1].x - q[0].x) / 2, .y = (q[1].y - q[0].y) / 2 },
        .b = .{ .x = (q[3].x - q[0].x) / 2, .y = (q[3].y - q[0].y) / 2 },
    };
    const ra = std.math.hypot(o.a.x, o.a.y);
    const rb = std.math.hypot(o.b.x, o.b.y);
    if (!(ra > 0) or !(rb > 0) or !std.math.isFinite(ra) or !std.math.isFinite(rb) or !std.math.isFinite(o.c.x) or !std.math.isFinite(o.c.y)) return null;
    return o;
}

pub fn boxCorners(stream: []const u8, off: usize, k: f64, q: *[4]Pt) bool {
    if (!boxRing(stream, off, k, q)) return false;
    const t = boxShift(stream, off, k, q);
    for (q) |*p| p.* = .{ .x = p.x + t.x, .y = p.y + t.y };
    return true;
}

/// The four corners of a box as stored, before `boxShift`.
fn boxRing(stream: []const u8, off: usize, k: f64, q: *[4]Pt) bool {
    const y0 = coord(stream, off + 140) * k;
    const x0 = coord(stream, off + 148) * k;
    // The pair is a direction and is divided by its length. 36 boxes in door plug-ins
    // store (0, 90). Divided, all 49 non-unit pairs measured rebuild their header box at
    // +104 to 0.01 mm.
    const n = @sqrt(coord(stream, off + 156) * coord(stream, off + 156) + coord(stream, off + 164) * coord(stream, off + 164));
    if (n == 0 or !std.math.isFinite(n)) return false;
    const dy = coord(stream, off + 156) / n;
    const dx = coord(stream, off + 164) / n;
    const l1 = coord(stream, off + 172) * k;
    const l2 = coord(stream, off + 180) * k;
    q[0] = .{ .x = x0, .y = y0 };
    q[1] = .{ .x = x0 + l1 * dx, .y = y0 + l1 * dy };
    q[2] = .{ .x = x0 + l1 * dx - l2 * dy, .y = y0 + l1 * dy + l2 * dx };
    q[3] = .{ .x = x0 - l2 * dy, .y = y0 + l2 * dx };
    return true;
}

/// A box in a tilted plane frame, in the object coordinate system (OCS) of the frame's plane:
/// the extrusion `n`, the elevation along it, and each corner's plan point (x, y) in `xy`.
pub const BoxPlane = struct { n: [3]f64, elev: f64, xy: [4]Pt };

/// The box (td3) whose `e.frame_at` is a `tiltedFrameAt` frame (F, f), with its four corners in
/// the OCS of the frame's plane in `q`. A corner (x, y) of the box lies at Fᵀ(x, y, 0) + f, as a
/// framed td14 image does (`unsup_nodes.planeFrame`). The extrusion is F's third row, the OCS
/// axes follow from it by the arbitrary-axis rule (`main.arbitraryAxis`), and the elevation is
/// f along it. The header box at +104 holds the plan projection, so no `boxShift` applies.
/// Vectorworks writes a box in a vertical frame this way, outline and fill: on one plan, 16 boxes
/// in frame (0, -1, 0) match its POLYLINE and HATCH vertices, extrusion and elevation.
pub fn boxPlane(stream: []const u8, e: Edge, k: f64, q: *[4]Pt) ?BoxPlane {
    if (e.td != 3 or e.frame_at == 0 or e.size != 188 or !boxRing(stream, e.off, 1, q)) return null;
    var f: [12]f64 = undefined;
    for (&f, 0..) |*x, j| x.* = coord(stream, e.frame_at + 8 * j);
    const n = [3]f64{ f[6], f[7], f[8] };
    const axes = main.arbitraryAxis(n);
    var r = BoxPlane{ .n = n, .elev = (f[9] * n[0] + f[10] * n[1] + f[11] * n[2]) * k, .xy = undefined };
    for (q, &r.xy) |*p, *g| {
        const v = [3]f64{ p.x * f[0] + p.y * f[3] + f[9], p.x * f[1] + p.y * f[4] + f[10], p.x * f[2] + p.y * f[5] + f[11] };
        g.* = .{ .x = v[0] * k, .y = v[1] * k };
        p.* = .{
            .x = (v[0] * axes[0][0] + v[1] * axes[0][1] + v[2] * axes[0][2]) * k,
            .y = (v[0] * axes[1][0] + v[1] * axes[1][1] + v[2] * axes[1][2]) * k,
        };
    }
    return r;
}

/// The corners of a box node in the order of a box POLYLINE. Vectorworks writes a box
/// clockwise. `boxCorners` builds the ring counter-clockwise when the lengths at +172 and
/// +180 have the same sign, so the ring is reversed then. 104 of the 113 box POLYLINEs of
/// one reference have that sign.
/// SOLID and `fillOutline` read `boxCorners` directly and keep its order.
fn boxOutline(stream: []const u8, off: usize, k: f64, q: *[4]Pt) bool {
    if (!boxCorners(stream, off, k, q)) return false;
    boxOrder(stream, off, q);
    return true;
}

fn boxOrder(stream: []const u8, off: usize, q: *[4]Pt) void {
    if (coord(stream, off + 172) * coord(stream, off + 180) > 0) std.mem.reverse(Pt, q);
}

/// The translation that moves the rebuilt corners `q` onto the header box at +104, or
/// zero. It is applied only when both corners of the header box are the same translation
/// of the rebuilt box. In one document, 114 boxes need none, 13 red boxes need
/// (0, -95.944 mm) and a masked box needs (160.879 mm, 0). The reference draws all 14 on
/// the header box to 1e-6 m. 19 other boxes have a header box of another size, and are
/// left as rebuilt.
fn boxShift(stream: []const u8, off: usize, k: f64, q: *const [4]Pt) Pt {
    const top = coord(stream, off + 104) * k;
    const left = coord(stream, off + 112) * k;
    const bot = coord(stream, off + 120) * k;
    const right = coord(stream, off + 128) * k;
    var lo = q[0];
    var hi = q[0];
    for (q[1..]) |p| {
        lo = .{ .x = @min(lo.x, p.x), .y = @min(lo.y, p.y) };
        hi = .{ .x = @max(hi.x, p.x), .y = @max(hi.y, p.y) };
    }
    const tol = 1e-6 * @max(k, hi.x - lo.x, hi.y - lo.y);
    const t = Pt{ .x = @min(left, right) - lo.x, .y = @min(top, bot) - lo.y };
    const u = Pt{ .x = @max(left, right) - hi.x, .y = @max(top, bot) - hi.y };
    if (!std.math.isFinite(t.x) or !std.math.isFinite(t.y)) return .{ .x = 0, .y = 0 };
    if (@abs(t.x - u.x) > tol or @abs(t.y - u.y) > tol) return .{ .x = 0, .y = 0 };
    if (@abs(t.x) <= tol and @abs(t.y) <= tol) return .{ .x = 0, .y = 0 };
    return t;
}

/// A line (td2) shorter than the 1e-6 the LINE is written to comes out with two equal
/// ends and draws a dot. Each of 23 such lines measured, 17 on layers and 6 in blocks,
/// sits on a vertex of another entity on its layer or in its block, so the dot is
/// already drawn. Where the document was imported from a DWG, that DWG holds a
/// two-vertex zero-length POLYLINE at each one.
pub fn zeroLine(stream: []const u8, e: Edge, k: f64) bool {
    return e.td == 2 and e.size == 140 and
        @abs(coord(stream, e.off + 104) - coord(stream, e.off + 120)) * k < 5e-7 and
        @abs(coord(stream, e.off + 112) - coord(stream, e.off + 128)) * k < 5e-7;
}

/// Whether every vertex of a polygon (td5) or polyline (td21) lies inside the box its
/// header holds at +104..+128 as (top y, left x, bottom y, right x). A node whose vertices
/// are in a rotated plane-local frame fails, and a frame of the plane-frame table maps them
/// onto the reference SPLINE (byte +53 = 0x80, frame index at +50: `planeFrameAt`, applied
/// by `bezierSpline`). Other failing nodes have world vertices and a wrong header box.
/// Each lies on geometry the exporter keeps. A node with unique geometry and a wrong
/// header box would be lost here, and the corpus holds none.
/// A record whose size rule fails passes here and is counted by `emitNode`.
pub fn verticesInHeaderBox(stream: []const u8, e: Edge) bool {
    const step: usize = if (e.td == 5) 16 else 36;
    if (e.size < 144 or (e.size - 144) % step != 0 or e.off + e.size > stream.len) return true;
    const top = coord(stream, e.off + 104);
    const left = coord(stream, e.off + 112);
    const bot = coord(stream, e.off + 120);
    const right = coord(stream, e.off + 128);
    const lo_y = @min(top, bot);
    const hi_y = @max(top, bot);
    const lo_x = @min(left, right);
    const hi_x = @max(left, right);
    const tol = 1e-6 * @max(1.0, hi_x - lo_x, hi_y - lo_y) + 1e-3;
    var i: usize = 0;
    while (i < (e.size - 144) / step) : (i += 1) {
        const base = e.off + 144 + step * i;
        const y = coord(stream, base);
        const x = coord(stream, base + 8);
        if (x < lo_x - tol or x > hi_x + tol or y < lo_y - tol or y > hi_y + tol) return false;
    }
    return true;
}

/// Whether the node at `off` is the plane-frame table: a td-76 record tagged `TDMD` at +80
/// and `NDPD` at +86. It holds a `u32` count at +120 and that many 96-byte frames from
/// +130, each a row-major 3x3 `f64` matrix M and an `f64` translation (x, y, z) in
/// millimetres. Documents measured hold one each, of 4 to 36 frames.
pub fn isPlaneTable(stream: []const u8, off: usize, size: usize) bool {
    if (stream[off + 25] != 76 or size < 130 or off + size > stream.len) return false;
    if (!std.mem.eql(u8, stream[off + 80 ..][0..4], "TDMD") or !std.mem.eql(u8, stream[off + 86 ..][0..4], "NDPD")) return false;
    const n = @as(usize, std.mem.readInt(u32, stream[off + 120 ..][0..4], .little));
    return 130 + 96 * n <= size;
}

/// The offset of the plane frame of the node at `off`, or null. Byte +53 is 0x80 and the
/// `u16` at +50 indexes a frame of `plane_table` (see `isPlaneTable`). Only a frame whose
/// third row is (0, 0, 1) is taken.
pub fn planeFrameAt(stream: []const u8, plane_table: ?usize, off: usize) ?usize {
    const at = frameAt(stream, plane_table, off) orelse return null;
    for ([_]usize{ 2, 5, 6, 7 }) |j| if (coord(stream, at + 8 * j) != 0) return null;
    if (coord(stream, at + 64) != 1) return null;
    return at;
}

/// The offset of the plane frame of the node at `off` when the frame is one `planeFrameAt`
/// does not take, and orthonormal (`unsup_nodes.planeFrame`), or null. A box (td3) keeps it in
/// `Edge.frame_at`, and `boxPlane` writes the box in the frame's plane.
pub fn tiltedFrameAt(stream: []const u8, plane_table: ?usize, off: usize) ?usize {
    const at = frameAt(stream, plane_table, off) orelse return null;
    if (planeFrameAt(stream, plane_table, off) != null) return null;
    _ = unsup_nodes.planeFrame(stream, plane_table.?, off) orelse return null;
    return at;
}

fn frameAt(stream: []const u8, plane_table: ?usize, off: usize) ?usize {
    const table = plane_table orelse return null;
    if (stream[off + 53] != 0x80) return null;
    const i = @as(usize, std.mem.readInt(u16, stream[off + 50 ..][0..2], .little));
    if (i >= std.mem.readInt(u32, stream[table + 120 ..][0..4], .little)) return null;
    return table + 130 + 96 * i;
}

/// A B-spline of degree 2 over `ctrl`, at elevation `z`. With `spans` false the knot vector
/// is clamped uniform. With `spans` true, `ctrl` is a chain of quadratic spans that share
/// their end points. Each shared point is a double knot, the knots are spaced by the chord of
/// each span, and the `bulge` field of each point holds its weight.
const Spline = struct { ctrl: []const Pt, closed: bool, z: f64, spans: bool = false };

/// The SPLINE of a polyline (td21) of corner and bezier vertices, in drawing units, or null.
///
/// A node whose byte +53 is 0x80 stores its vertices in the plane of frame `i`, the `u16`
/// at +50 of the table `isPlaneTable` finds. The world point is `Mᵀ·(x, y, 0) + t`. In one
/// document with 16 such nodes and 4 frames, frame 1 is the (0, -95.944 mm) that `boxShift`
/// measures on its 13 red boxes, and frame 3 the (160.879 mm, 0) of its masked box.
/// Only a frame whose third row is (0, 0, 1) is taken, so the curve lies in a plane at
/// height `t.z`. A node whose byte +53 is 0 stores world points.
///
/// A bezier vertex (type 1) is the control point of a quadratic from the vertex before it
/// to the vertex after it. Each end is the neighbour when that is a corner and the
/// midpoint to it when it is a bezier vertex.
/// That is a quadratic B-spline with uniform knots, clamped at the corners. Two forms are
/// taken: closed with one corner, and open with a corner at each end. The closed form
/// starts at the corner and repeats it at the end. For a closed curve of this form, the
/// reference SPLINE has the same 12 control points to 5.7e-9 m, degree 2 and knots
/// 0, 0, 0, 0.1 .. 0.9, 1, 1, 1.
///
/// Bit 0x80 of vertex byte 16 is set when the edge to the next vertex is drawn. An elliptical
/// arc is an open node whose vertex 0 is the ellipse centre, with its edge to vertex 1 hidden.
/// The arc is the curve from vertex 1 on. planar.arc.asym holds one. Its reference SPLINE has
/// the 10 control points of vertices 1 to 10.
///
/// The placed vertices must lie in the node's header box, which holds world coordinates.
pub fn bezierSpline(stream: []const u8, plane_table: ?usize, e: Edge, k: f64, points: []Pt) ?Spline {
    if (e.td != 21 or e.size < 144 or (e.size - 144) % 36 != 0 or e.off + e.size > stream.len) return null;
    const n_all = (e.size - 144) / 36;
    if (n_all < 3 or n_all + 1 > points.len) return null;
    if (std.mem.readInt(u16, stream[e.off + 142 ..][0..2], .little) != n_all) return null;
    var m = [12]f64{ 1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0 };
    switch (stream[e.off + 53]) {
        0 => {},
        0x80 => {
            const at = planeFrameAt(stream, plane_table, e.off) orelse return null;
            for (&m, 0..) |*v, j| v.* = coord(stream, at + 8 * j);
        },
        else => return null,
    }

    const closed = polylineClosed(stream, e.off, n_all);
    const skip: usize = if (!closed and vertexByte(stream, e.off, 0, 16) & 0x80 == 0) 1 else 0;
    const n = n_all - skip;
    if (n < 3) return null;
    var corners: usize = 0;
    var first: usize = 0;
    for (skip..n_all) |j| switch (vertexByte(stream, e.off, j, 17)) {
        vt_corner => {
            if (corners == 0) first = j - skip;
            corners += 1;
        },
        vt_bezier => {},
        else => return null,
    };
    if (closed and corners != 1) return null;
    if (!closed and (corners != 2 or vertexByte(stream, e.off, skip, 17) != vt_corner or
        vertexByte(stream, e.off, n_all - 1, 17) != vt_corner)) return null;

    const top = coord(stream, e.off + 104);
    const left = coord(stream, e.off + 112);
    const bot = coord(stream, e.off + 120);
    const right = coord(stream, e.off + 128);
    const tol = 1e-6 * @max(1.0, @abs(right - left), @abs(top - bot)) + 1e-3;
    for (0..n) |j| {
        const base = e.off + 144 + 36 * (skip + (first + j) % n);
        const y = coord(stream, base);
        const x = coord(stream, base + 8);
        const wx = m[0] * x + m[3] * y + m[9];
        const wy = m[1] * x + m[4] * y + m[10];
        if (wx < @min(left, right) - tol or wx > @max(left, right) + tol or
            wy < @min(top, bot) - tol or wy > @max(top, bot) + tol) return null;
        points[j] = .{ .x = wx * k, .y = wy * k };
    }
    var len = n;
    if (closed) {
        points[n] = points[0];
        len = n + 1;
    }
    return .{ .ctrl = points[0..len], .closed = closed, .z = m[11] * k };
}

pub const vt_cubic = 2;

/// The SPLINE of a closed, unframed polyline (td21) whose vertices are all cubic (type 2),
/// in drawing units, or null.
///
/// The curve is the periodic uniform quadratic B-spline whose span j has vertex j at its
/// middle: v_j = (D_{j-1} + 6 D_j + D_{j+1}) / 8, indices mod n. The written SPLINE is
/// clamped. It starts and ends at (D_n + D_1) / 2, the knot before vertex 0, and holds
/// D_1 .. D_n between, so n + 2 control points over n spans. For a tree canopy symbol with a
/// 9-vertex and a 13-vertex node, the reference SPLINEs have 11 and 15 control points, equal
/// to these to 7.5e-5 m. The reference curve itself misses the vertices by up to 4.4e-5 m.
///
/// `points` must hold 2n + 2 points. The vertices are kept in its upper half while the
/// Gauss-Seidel sweeps solve the system. The iteration matrix has norm 1/3, so 64 sweeps
/// reach the f64 rounding floor.
pub fn cubicSpline(stream: []const u8, e: Edge, k: f64, points: []Pt) ?Spline {
    if (e.td != 21 or e.size < 144 or (e.size - 144) % 36 != 0 or e.off + e.size > stream.len) return null;
    if (stream[e.off + 53] != 0) return null;
    const n = (e.size - 144) / 36;
    if (n < 3 or 2 * n + 2 > points.len) return null;
    if (std.mem.readInt(u16, stream[e.off + 142 ..][0..2], .little) != n) return null;
    if (!polylineClosed(stream, e.off, n)) return null;
    for (0..n) |j| if (vertexByte(stream, e.off, j, 17) != vt_cubic) return null;
    const v = points[n + 2 .. 2 * n + 2];
    for (v, 0..) |*p, j| {
        const base = e.off + 144 + 36 * j;
        p.* = .{ .x = coord(stream, base + 8) * k, .y = coord(stream, base) * k };
    }
    return periodicQuadratic(v, points[0 .. n + 2]);
}

/// Solve `cubicSpline`'s system for the vertices `v` into `ctrl`, which holds `v.len + 2`
/// points and must not overlap `v`.
fn periodicQuadratic(v: []const Pt, ctrl: []Pt) Spline {
    const n = v.len;
    const d = ctrl[1 .. n + 1];
    @memcpy(d, v);
    for (0..64) |_| {
        for (0..n) |j| {
            const a = d[(j + n - 1) % n];
            const b = d[(j + 1) % n];
            d[j] = .{ .x = (8 * v[j].x - a.x - b.x) / 6, .y = (8 * v[j].y - a.y - b.y) / 6 };
        }
    }
    ctrl[0] = .{ .x = (d[n - 1].x + d[0].x) / 2, .y = (d[n - 1].y + d[0].y) / 2 };
    ctrl[n + 1] = ctrl[0];
    return .{ .ctrl = ctrl, .closed = true, .z = 0 };
}

/// The SPLINE of an open polyline (td21) with a corner at each end and only cubic vertices
/// between, in drawing units, or null.
///
/// Each cubic vertex stores the curve's control point at its bytes +20 (y) and +28 (x). The
/// curve is the clamped uniform quadratic B-spline over the first corner, those points and
/// the last corner: n control points for n vertices. Reference SPLINEs of a 13-vertex and a
/// 61-vertex node hold 15 and 109 control points: the same curve with knots inserted, which
/// it matches to 3.2e-4 mm.
///
/// `points` must hold n points.
pub fn openCubicSpline(stream: []const u8, e: Edge, k: f64, points: []Pt) ?Spline {
    if (e.td != 21 or e.size < 144 or (e.size - 144) % 36 != 0 or e.off + e.size > stream.len) return null;
    if (stream[e.off + 53] != 0) return null;
    const n = (e.size - 144) / 36;
    if (n < 3 or n > points.len) return null;
    if (std.mem.readInt(u16, stream[e.off + 142 ..][0..2], .little) != n) return null;
    if (polylineClosed(stream, e.off, n)) return null;
    for (0..n) |j| {
        const want: u8 = if (j == 0 or j == n - 1) vt_corner else vt_cubic;
        if (vertexByte(stream, e.off, j, 17) != want) return null;
        if (j + 1 < n and vertexByte(stream, e.off, j, 16) & 0x80 == 0) return null;
        const base = e.off + 144 + 36 * j;
        const at: usize = if (want == vt_cubic) 20 else 0;
        points[j] = .{ .x = coord(stream, base + at + 8) * k, .y = coord(stream, base + at) * k };
    }
    return .{ .ctrl = points[0..n], .closed = false, .z = 0 };
}

/// The SPLINE of a polyline (td21) of corner, arc and bezier vertices with at least one bezier
/// vertex, in drawing units, or null. `bezierSpline` takes the forms with no arc vertex and
/// one corner at each end, or one corner in all, and the frames that byte +53 = 0x80 names.
/// Byte +53 here is 0 or 0xff, which both store world points: a closed polyline of 0xff
/// inside a group writes its vertices where the reference's SPLINE has its control points.
///
/// The curve is a chain of quadratic spans in a `Spline` with `spans` set. A bezier vertex
/// is the control point of a span between the ends `bezierSpline` gives it. An arc vertex is
/// the fillet `arcFillet` gives it: a rational span from one tangent point to the other, with
/// the vertex as control point at weight cos(sweep / 2). An arc vertex at an end of an open
/// polyline, or one with no fillet, is a corner. A line span with its midpoint as control
/// point joins each pair of span ends that differ. A closed polyline needs a corner: its
/// chain starts at its first corner and ends there.
///
/// planar.polyline.asym holds one, of vertices corner, arc, bezier, corner, corner. Its
/// reference SPLINE draws the same curve. Its knots are spaced by span chord on the spans
/// before the bezier span. It joins the line from the arc into the bezier span with a single
/// knot, so it holds 10 control points where this one holds 11. A closed one of 7 corners
/// and 1 bezier vertex has the 15 control points of its reference SPLINE, which is closed
/// and periodic.
///
/// `points` must hold 5n + 6 points for n vertices. The vertices, from the first corner of
/// a closed polyline and back to it, are kept in its last n (n + 1 when closed).
pub fn polylineSpanSpline(stream: []const u8, e: Edge, k: f64, points: []Pt) ?Spline {
    if (e.td != 21 or e.size < 144 or (e.size - 144) % 36 != 0 or e.off + e.size > stream.len) return null;
    if (stream[e.off + 53] != 0 and stream[e.off + 53] != 0xff) return null;
    const n = (e.size - 144) / 36;
    if (n < 3 or 5 * n + 6 > points.len) return null;
    if (std.mem.readInt(u16, stream[e.off + 142 ..][0..2], .little) != n) return null;
    const closed = polylineClosed(stream, e.off, n);
    var beziers: usize = 0;
    for (0..n) |i| {
        if ((closed or i + 1 < n) and vertexByte(stream, e.off, i, 16) & 0x80 == 0) return null;
        switch (vertexByte(stream, e.off, i, 17)) {
            vt_corner, vt_arc => {},
            vt_bezier => {
                if (!closed and (i == 0 or i == n - 1)) return null;
                beziers += 1;
            },
            else => return null,
        }
    }
    if (beziers == 0) return null;
    // Chain vertex j is polyline vertex (r + j) mod n.
    const r: usize = if (!closed) 0 else for (0..n) |i| {
        if (vertexByte(stream, e.off, i, 17) == vt_corner) break i;
    } else return null;
    const nv = if (closed) n + 1 else n;
    const Ty = struct {
        s: []const u8,
        off: usize,
        n: usize,
        r: usize,
        pub fn at(c: @This(), j: usize) u8 {
            return vertexByte(c.s, c.off, (c.r + j) % c.n, 17);
        }
    };
    const ty: Ty = .{ .s = stream, .off = e.off, .n = n, .r = r };

    const top = coord(stream, e.off + 104);
    const left = coord(stream, e.off + 112);
    const bot = coord(stream, e.off + 120);
    const right = coord(stream, e.off + 128);
    const tol = 1e-6 * @max(1.0, @abs(right - left), @abs(top - bot)) + 1e-3;
    const v = points[points.len - nv ..];
    for (v, 0..) |*p, j| {
        const base = e.off + 144 + 36 * ((r + j) % n);
        const y = coord(stream, base);
        const x = coord(stream, base + 8);
        if (x < @min(left, right) - tol or x > @max(left, right) + tol or
            y < @min(top, bot) - tol or y > @max(top, bot) + tol) return null;
        p.* = .{ .x = x * k, .y = y * k, .bulge = 1 };
    }

    const mid = struct {
        pub fn of(a: Pt, b: Pt) Pt {
            return .{ .x = (a.x + b.x) / 2, .y = (a.y + b.y) / 2, .bulge = 1 };
        }
    }.of;
    var m: usize = 1;
    points[0] = v[0];
    for (1..nv) |i| {
        const t = ty.at(i);
        var span: ?[3]Pt = null;
        if (t == vt_bezier) {
            const ta = ty.at(i - 1);
            const tb = ty.at(i + 1);
            span = .{
                if (ta == vt_corner) v[i - 1] else mid(v[i - 1], v[i]),
                v[i],
                if (tb == vt_corner) v[i + 1] else mid(v[i], v[i + 1]),
            };
        } else if (t == vt_arc and i + 1 < nv) {
            const rad = coord(stream, e.off + 144 + 36 * ((r + i) % n) + 20) * k;
            if (arcFillet(v[i - 1], ty.at(i - 1), v[i], rad, v[i + 1], ty.at(i + 1))) |f| {
                const q = f[0].bulge * f[0].bulge;
                span = .{ f[0], .{ .x = v[i].x, .y = v[i].y, .bulge = (1 - q) / (1 + q) }, f[1] };
            }
        }
        const start = if (span) |s| s[0] else v[i];
        if (!samePoint(points[m - 1], start)) {
            points[m] = mid(points[m - 1], start);
            points[m + 1] = .{ .x = start.x, .y = start.y, .bulge = 1 };
            m += 2;
        }
        if (span) |s| {
            points[m] = s[1];
            points[m + 1] = .{ .x = s[2].x, .y = s[2].y, .bulge = 1 };
            m += 2;
        }
    }
    var j: usize = 0;
    while (j + 2 < m) : (j += 2) {
        if (!(std.math.hypot(points[j + 2].x - points[j].x, points[j + 2].y - points[j].y) > 0)) return null;
    }
    return .{ .ctrl = points[0..m], .closed = closed, .z = 0, .spans = true };
}

/// A `SPLINE` in the reference's encoding of a closed quadratic curve: planar (70 bit 8),
/// closed and periodic (bits 1 and 2) when the curve is closed, degree 2, and knots
/// 0, 0, 0, 1/s, .., (s-1)/s, 1, 1, 1 over the s = len - 2 spans. A `Spline` with `spans`
/// set takes its own knots, and rational (70 bit 4) with weights when any weight is not 1, as
/// planar.polyline.asym's reference writes it.
pub fn emitSpline(w: anytype, layer: []const u8, lw: i16, pen: ?Pen, sp: Spline, gen: *HandleGen, owner: u32) !void {
    const nc = sp.ctrl.len;
    const spans = nc - 2;
    var rational = false;
    if (sp.spans) for (sp.ctrl) |p| {
        if (p.bulge != 1) rational = true;
    };
    const flags: u8 = (if (sp.closed) @as(u8, 11) else 8) | (if (rational) @as(u8, 4) else 0);
    try w.print("0\nSPLINE\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\n{s}\n6\n{s}\n370\n{d}\n", .{ gen.take(), owner, layer, ltOr("ByLayer"), lw });
    try writePen(w, pen);
    try w.print("100\nAcDbSpline\n210\n0.0\n220\n0.0\n230\n1.0\n70\n{d}\n71\n2\n72\n{d}\n73\n{d}\n74\n0\n" ++
        "42\n0.000000001\n43\n0.0000000000001\n", .{ flags, nc + 3, nc });
    if (sp.spans) {
        var total: f64 = 0;
        var j: usize = 0;
        while (j + 2 < nc) : (j += 2) total += std.math.hypot(sp.ctrl[j + 2].x - sp.ctrl[j].x, sp.ctrl[j + 2].y - sp.ctrl[j].y);
        try w.writeAll("40\n0\n40\n0\n40\n0\n");
        var at: f64 = 0;
        j = 0;
        while (j + 4 < nc) : (j += 2) {
            at += std.math.hypot(sp.ctrl[j + 2].x - sp.ctrl[j].x, sp.ctrl[j + 2].y - sp.ctrl[j].y);
            try w.print("40\n{d}\n40\n{d}\n", .{ at / total, at / total });
        }
        try w.writeAll("40\n1\n40\n1\n40\n1\n");
    } else for (0..nc + 3) |j| {
        const t = if (j < 3) 0 else if (j >= nc) 1 else @as(f64, @floatFromInt(j - 2)) / @as(f64, @floatFromInt(spans));
        try w.print("40\n{d}\n", .{t});
    }
    for (sp.ctrl) |p| {
        try w.print("10\n{d:.9}\n20\n{d:.9}\n30\n{d:.6}\n", .{ p.x, p.y, sp.z });
        if (rational) try w.print("41\n{d}\n", .{p.bulge});
    }
}

/// A closed planar degree 2 SPLINE with knots `knots` and control points `ctrl` times `k` at
/// height `z`. `emitSpline` writes uniform knots. A td13 rounded rectangle takes
/// `unsupported_nodes.native_knots`, the knots of the reference SPLINEs of such rectangles.
pub fn emitSplineKnots(w: anytype, layer: []const u8, lw: i16, pen: ?Pen, ctrl: []const [2]f64, k: f64, knots: []const f64, z: f64, gen: *HandleGen, owner: u32) !void {
    try w.print("0\nSPLINE\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\n{s}\n6\n{s}\n370\n{d}\n", .{ gen.take(), owner, layer, ltOr("ByLayer"), lw });
    try writePen(w, pen);
    try w.print("100\nAcDbSpline\n210\n0.0\n220\n0.0\n230\n1.0\n70\n11\n71\n2\n72\n{d}\n73\n{d}\n74\n0\n" ++
        "42\n0.000000001\n43\n0.0000000000001\n", .{ knots.len, ctrl.len });
    for (knots) |t| try w.print("40\n{d}\n", .{t});
    for (ctrl) |p| try w.print("10\n{d:.9}\n20\n{d:.9}\n30\n{d:.6}\n", .{ p[0] * k, p[1] * k, z });
}

/// A filled quadrilateral. DXF's `SOLID` takes its third and fourth points in the
/// order of a Z, so a perimeter `q0 q1 q2 q3` goes out as `q0 q1 q3 q2`. Written the
/// other way round it draws two triangles that cross.
pub fn emitSolid(w: anytype, layer: []const u8, lw: i16, aci: u16, q: *const [4]Pt, z: f64, gen: *HandleGen, owner: u32) !void {
    try w.print("0\nSOLID\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\n{s}\n6\nByLayer\n370\n{d}\n62\n{d}\n" ++
        "100\nAcDbTrace\n10\n{d:.6}\n20\n{d:.6}\n30\n{d:.6}\n11\n{d:.6}\n21\n{d:.6}\n31\n{d:.6}\n" ++
        "12\n{d:.6}\n22\n{d:.6}\n32\n{d:.6}\n13\n{d:.6}\n23\n{d:.6}\n33\n{d:.6}\n", .{
        gen.take(), owner,  layer,  lw,
        aci,        q[0].x, q[0].y, z,
        q[1].x,     q[1].y, z,      q[3].x,
        q[3].y,     z,      q[2].x, q[2].y,
        z,
    });
}

/// The chords of a circle's `WIPEOUT` outline.
pub const circle_chords: usize = 64;

/// The fill colour that makes the reference write a `WIPEOUT`: `u16` 0x0100, white.
pub const mask_fill: u16 = 0x0100;

/// The outline of a node that the reference masks, in drawing units and closed by
/// repeating the first vertex, or null. The node's own fill colour is the `u16` at `+0x58` and its own fill
/// pattern is the `i32` at `+0x50`. The class record holds the same two at `+84` and
/// `+90`. Flag 0x40 at `+0x24` takes the colour from the class and flag 0x80 takes the
/// pattern. A class whose flags at `+80` hold 0x80 supplies both. Red boxes with colour
/// 0x04ea and flags 0x07b8 are drawn by the reference as a red HATCH. The pattern must be 2. A dash style, a
/// negative value, counts as 2: the desk-visible plug-in of plugin.hidden_class holds 2 white
/// boxes with own pattern -20, and the reference masks both. A node with fill pattern 0 has
/// no fill, and the reference writes no WIPEOUT for it: a dashed box that takes fill pattern 0
/// from its class is drawn as its dashed outline alone. A line style that flag 0x80 takes
/// from the class masks whatever the node's own line style is, in walls and outside them: 14
/// wall polygons with own line style 0, flags 0x00c0 and class line style 2 are all masked by
/// their reference. In the Vectorworks exports of two real plans, 91 white polygons, boxes and
/// polylines outside walls with own line style 0, flag 0x80 and class line style 2 or a dash
/// style each have a WIPEOUT at their outline. White
/// circles (td 6) and polylines (td 21) are masked inside blocks, and the rosetta references
/// of planar.circle.asym and planar.rrect.asym mask a white circle and a white rounded
/// rectangle (td 13) in model space.
/// A text (td10) is masked by its text frame, whose pattern is 0.
/// Any index whose RGB in `colours`, or else in the document colour table (`main.fill_table`), is
/// FFFFFF masks too: 14 section-elevation line circles with fill 0x0105, white, are each masked
/// by their reference, and so are 5 polylines with fill 0x0106, white in their document's table,
/// in a group block of another document's default export.
/// A node with own line style 0, its own fill pattern and fill pattern 1 takes both line style
/// tests from `nodeLineStyle`. The 2 boxes of resource.class.attributes hold flags 0x38, line
/// style 0 at `+0x50` and fill pattern 1, and the reference masks both. When `nodeLineStyle`
/// gives 0 too, the node is masked with no line style test: building.window.free's td5 317307
/// and 345740 hold line style 0, no class line style and fill pattern 1, and the match reference
/// writes a WIPEOUT and no outline for each.
pub fn maskOutline(stream: []const u8, e: Edge, k: f64, classes: *const std.AutoHashMap(u16, usize), colours: ?ColourTable, q: []Pt) ?[]Pt {
    if (holeContour(stream, e)) return null;
    switch (e.td) {
        3, 4, 5, 6, 10, 21, unsup_nodes.rbox_type => {},
        else => return null,
    }
    // A foreground fill paints the foreground colour, so its background colour masks nothing.
    if (foregroundFill(stream, e) != null) return null;
    var f = nodeFill(stream, e, classes) orelse return null;
    var unlined = false;
    if (f.own_pattern == 0 and !f.class_pattern and solidFill(stream, e.off, classes)) {
        f.own_pattern = nodeLineStyle(stream, e, classes) orelse 0;
        f.pattern = f.own_pattern;
        unlined = f.pattern == 0;
    }
    if (f.colour != mask_fill and !(if (colours orelse main.fill_table) |t| t.rgb(f.colour) == 0xFFFFFF else false)) return null;
    if (e.td != 10 and !unlined and !drawnLine(f.pattern)) return null;
    if (e.td != 10 and fillPattern(stream, e.off, classes) == 0) return null;
    if (e.td != 10 and bitmapPattern(stream, e.off, classes)) return null;
    if (e.td == 5) {
        const n = polygonVertices(stream, e, k, q, true) orelse return null;
        q[n] = q[0];
        return q[0 .. n + 1];
    }
    if (e.td == 10 and textFrame(stream, e, k, q, true) != null) {
        q[4] = q[0];
        return q[0..5];
    }
    return fillOutline(stream, e, k, q) orelse curveOutline(stream, e, k, q) orelse openCornerOutline(stream, e, k, q);
}

/// The `WIPEOUT` outline of an open polyline (td 21) of corner vertices: its vertices closed
/// back to the first, and without the last one when it repeats the first. The references of 9
/// of 9 open, white-filled corner polylines mask them this way: 4 open vertices, or 5 whose ends
/// meet, give a clip of 5. Null for any other node.
pub fn openCornerOutline(stream: []const u8, e: Edge, k: f64, q: []Pt) ?[]Pt {
    if (e.td != 21 or e.size < 144 or (e.size - 144) % 36 != 0 or e.off + e.size > stream.len) return null;
    var n = (e.size - 144) / 36;
    if (n < 3 or n + 1 > q.len or polylineClosed(stream, e.off, n)) return null;
    for (0..n) |i| {
        if (vertexByte(stream, e.off, i, 17) != vt_corner) return null;
        const base = e.off + 144 + 36 * i;
        q[i] = .{ .x = coord(stream, base + 8) * k, .y = coord(stream, base) * k };
    }
    if (q[n - 1].x == q[0].x and q[n - 1].y == q[0].y) n -= 1;
    if (n < 3) return null;
    q[n] = q[0];
    return q[0 .. n + 1];
}

/// Node type 120, the gradient resource. Ref 9 of option.fill.gradient_applied is a td 120 named
/// Rosetta-Gradient. Its stops are white at 0, yellow at 0.3125 and black at 1. The reference
/// HATCH holds the first two, groups 421 16777215 and 16776960.
pub const gradient_node = 120;

/// The stream offset of the resource of node type `td` that the fill pattern of the node at
/// `off` names: a td 120 gradient or a td 119 image fill.
pub fn fillResource(stream: []const u8, tree: *const Tree, off: usize, classes: *const std.AutoHashMap(u16, usize), td: u8) ?usize {
    const pat = fillPattern(stream, off, classes) orelse return null;
    if (pat >= 0 or pat < -0xffff) return null;
    const i = tree.by_ref.get(@intCast(-pat)) orelse return null;
    return if (tree.td[i] == td) tree.off[i] else null;
}

/// The RGB of the first two stops of the td 120 at `off`. The u16 at +0x52 is the stop
/// count. Each stop is 24 bytes from +0x54: f64 position, f64 midpoint, u16 red, green and
/// blue from 0 to 255, and u16 opacity.
pub fn gradientColours(stream: []const u8, off: usize) ?[2]u24 {
    if (off + 0x54 + 24 * 2 > stream.len) return null;
    if (std.mem.readInt(u16, stream[off + 0x52 ..][0..2], .little) < 2) return null;
    if (std.mem.readInt(u32, stream[off..][0..4], .little) < 0x54 + 24 * 2) return null;
    var c: [2]u24 = undefined;
    for (&c, 0..) |*rgb, i| {
        rgb.* = 0;
        for (0..3) |j| {
            const v = std.mem.readInt(u16, stream[off + 0x54 + 24 * i + 16 + 2 * j ..][0..2], .little);
            if (v > 255) return null;
            rgb.* = rgb.* << 8 | @as(u24, @intCast(v));
        }
    }
    return c;
}

/// Node type 121, the fill transform. It follows the node it fills in the stream. +0x50 holds
/// the start of the gradient axis and +0x60 its end, each y before x.
pub const fill_transform_node = 121;

pub fn gradientAxis(stream: []const u8, e: Edge, k: f64) ?[2]Pt {
    const o = e.off + e.size;
    if (o + 0x70 > stream.len or stream[o + 25] != fill_transform_node) return null;
    if (!std.mem.eql(u8, stream[o + 8 .. o + 12], &NODE_MAGIC) or std.mem.readInt(u32, stream[o..][0..4], .little) < 0x70) return null;
    return .{ .{ .x = coord(stream, o + 0x58) * k, .y = coord(stream, o + 0x50) * k }, .{ .x = coord(stream, o + 0x68) * k, .y = coord(stream, o + 0x60) * k } };
}

/// The frame of an image fill in the td 121 after `e`, in drawing units: the image origin
/// at +0x50, the end of its bottom edge at +0x60 and the end of its left edge at +0x70, each
/// y before x. In option.fill.image_applied the reference IMAGE has that origin, and the
/// edges span its 23 by 17 pixels.
pub fn imageFillFrame(stream: []const u8, e: Edge, k: f64) ?[3]Pt {
    const o = e.off + e.size;
    if (o + 0x80 > stream.len or stream[o + 25] != fill_transform_node) return null;
    if (!std.mem.eql(u8, stream[o + 8 .. o + 12], &NODE_MAGIC) or std.mem.readInt(u32, stream[o..][0..4], .little) < 0x80) return null;
    var f: [3]Pt = undefined;
    for (&f, 0..) |*p, i| p.* = .{ .x = coord(stream, o + 0x58 + 16 * i) * k, .y = coord(stream, o + 0x50 + 16 * i) * k };
    for (f) |p| if (!std.math.isFinite(p.x) or !std.math.isFinite(p.y)) return null;
    return f;
}

/// Writes the gradient fill of outline `q` as a HATCH from colour `c[0]` at the axis start to
/// `c[1]` at its end. The reference of option.fill.gradient_applied writes its td 120 with
/// gradient type CYLINDER and the axis start as the ACAD XDATA point. No other gradient
/// type is measured.
pub fn emitGradientHatch(w: anytype, layer: []const u8, lw: i16, q: []const Pt, z: Z, c: [2]u24, axis: [2]Pt, gen: *HandleGen, owner: u32) !void {
    try w.print("0\nHATCH\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\n{s}\n6\nContinuous\n440\n33554687\n370\n{d}\n" ++
        "100\nAcDbHatch\n10\n0.0\n20\n0.0\n30\n{f}\n210\n0.0\n220\n0.0\n230\n1.0\n2\nSOLID\n70\n1\n71\n0\n91\n1\n92\n1\n", .{ gen.take(), owner, layer, lw, z });
    try hatchPath(w, q);
    try w.print("75\n0\n76\n1\n98\n0\n450\n1\n451\n0\n460\n{d:.9}\n461\n0.0\n452\n0\n462\n0.0\n453\n2\n" ++
        "463\n0.0\n63\n{d}\n421\n{d}\n463\n1.0\n63\n{d}\n421\n{d}\n470\nCYLINDER\n1001\nACAD\n1010\n{d:.9}\n1020\n{d:.9}\n1030\n{f}\n", .{
        std.math.atan2(axis[1].y - axis[0].y, axis[1].x - axis[0].x), nearestAci(c[0]), c[0], nearestAci(c[1]), c[1], axis[0].x, axis[0].y, z,
    });
}

fn drawnLine(pattern: i32) bool {
    return pattern == 2 or pattern < 0;
}

/// A node's fill as drawn: colour and pattern after the class flags described at
/// `maskOutline`, and the node's own pattern.
/// The app pairs the `i32` at `+0x50` with the line style, not the fill pattern. The
/// line style the app reports equals the node's `+0x50` on 606 of 606 paired objects with flag 0x20
/// clear, and the fill pattern it reports equals the `i32` at `+0x64` on 599 of 599 paired objects with flag 0x80 clear. The class's `i32` at `+90` is the class line style. `pattern` and `own_pattern`
/// therefore hold line styles. The fill rules below were measured against them and are kept.
const Fill = struct { colour: u16, pattern: i32, own_pattern: i32, class_pattern: bool };

/// Flag 0x20 at `+0x24` takes the line style from the class.
const flag_line_style_class: u16 = 0x20;

/// A dash style (a resource node of type 96) as a DXF line type: its name and its elements in
/// mm, a dash positive and a gap negative. The node holds a u8 segment count at `+97`, then f64
/// lengths in inches from `+98`: the pattern length, then the end of each segment from the pattern
/// start, dash and gap in turn. resource.linetype.dashed's ref 9 holds 4 segments, 0.22, then 0.1,
/// 0.15, 0.17 and 0.22; Vectorworks writes it as `Rosetta-Dash`, 2.54, -1.27, 0.508 and -1.27 mm.
pub const LineType = struct {
    /// The name, made a valid DXF table name as a layer name is (`dxfName`).
    name_buf: [layer_name_bytes]u8 = undefined,
    name_len: usize = 0,
    total: f64,
    n: usize,
    el: [max_dash_elements]f64,
    used: bool = false,
    /// The LTYPE record's handle, taken after the walk for a used line type.
    handle: u32 = 0,

    pub fn name(self: *const LineType) []const u8 {
        return self.name_buf[0..self.name_len];
    }

    /// A line type named `n` (made a DXF table name), for the tests.
    pub fn named(n: []const u8, total: f64, count: usize) LineType {
        var t = LineType{ .total = total, .n = count, .el = undefined };
        t.name_len = dxfName(&t.name_buf, n, layer_name_chars).len;
        return t;
    }
};

pub const max_dash_elements = 12;

/// The dash style of type 96 node `off` named `name`, or null when its segments do not decode: a
/// count from 1 to `max_dash_elements`, finite ends that do not go back, and a last end equal to
/// the pattern length.
pub fn decodeDashStyle(stream: []const u8, off: usize, size: usize, name: []const u8) ?LineType {
    if (size < 98 or off + size > stream.len) return null;
    var nb: [layer_name_bytes]u8 = undefined;
    const nl = dxfName(&nb, name, layer_name_chars).len;
    if (nl == 0) return null;
    const n: usize = stream[off + 97];
    if (n == 0 or n > max_dash_elements or 98 + 8 * (n + 1) > size) return null;
    const total = coord(stream, off + 98);
    if (!(total > 0) or !std.math.isFinite(total)) return null;
    var t = LineType{ .name_buf = nb, .name_len = nl, .total = total * 25.4, .n = n, .el = undefined };
    var prev: f64 = 0;
    for (0..n) |i| {
        const end = coord(stream, off + 106 + 8 * i);
        if (!std.math.isFinite(end) or end < prev) return null;
        const len = (end - prev) * 25.4;
        t.el[i] = if (i % 2 == 0) len else -len;
        prev = end;
    }
    if (@abs(prev - total) > 1e-9 * total) return null;
    return t;
}

/// The dash styles of the document an export writes, by the ref a negative line style names, and
/// what the export needs to place them. `exportDxf` sets `main.line_types` for the length of the export.
pub const LineTypes = struct {
    by_ref: std.AutoHashMap(u16, LineType),
    classes: *const std.AutoHashMap(u16, usize),
    /// `--classes-as-layers`: a dash style taken from the class goes on the class layer, and the
    /// entity is ByLayer, as resource.class.attributes's `Rosetta-Blue` is written.
    class_layers: bool,
    /// `$LTSCALE`: the layer scale in the drawing unit, as Vectorworks writes it (50 in a mm
    /// document at 1:50, 50 / 25.4 in an inch one). The elements stay in mm.
    ltscale: f64,
};

/// Set `main.cur_ltype` to node `e`'s line type and return the value it held, for a writer that
/// draws a node outside `emitNode`: `main.cur_ltype = setLineType(stream, e)` before, and the
/// returned value put back after.
pub fn setLineType(stream: []const u8, e: Edge) ?[]const u8 {
    const saved = main.cur_ltype;
    main.cur_ltype = lineTypeOf(stream, e);
    return saved;
}

/// `main.cur_ltype`, or `d` when it is null.
pub fn ltOr(d: []const u8) []const u8 {
    return main.cur_ltype orelse d;
}

/// The group 6 value Vectorworks writes for node `e`, or null for a solid or no line style. A dash
/// style names its line type. One taken from the class (flag 0x20) is ByLayer with
/// `--classes-as-layers`, since its class layer carries it.
pub fn lineTypeOf(stream: []const u8, e: Edge) ?[]const u8 {
    const lt = main.line_types orelse return null;
    const style = nodeLineStyle(stream, e, lt.classes) orelse return null;
    if (style >= 0 or style < -0xffff) return null;
    const t = lt.by_ref.getPtr(@intCast(-style)) orelse return null;
    const by_class = std.mem.readInt(u16, stream[e.off + 0x24 ..][0..2], .little) & flag_line_style_class != 0;
    if (by_class and lt.class_layers) return "ByLayer";
    t.used = true;
    return t.name();
}

/// The line type of class record `co`'s dash style, or null for a solid one: a class layer
/// takes it with `--classes-as-layers`.
pub fn classLineType(stream: []const u8, co: usize) ?[]const u8 {
    const lt = main.line_types orelse return null;
    if (co + 94 > stream.len) return null;
    const style = std.mem.readInt(i32, stream[co + 90 ..][0..4], .little);
    if (style >= 0 or style < -0xffff) return null;
    const t = lt.by_ref.getPtr(@intCast(-style)) orelse return null;
    t.used = true;
    return t.name();
}

/// A node's line style, as the app reports it: the class's `i32` at `+90` when flag 0x20 at
/// `+0x24` is set, and the node's own `i32` at `+0x50` otherwise. 0 draws no outline, 2 a
/// solid one, and a negative value a dash style. The own field equals the app's line style on 647 of 647
/// objects measured with flag 0x20 clear, and the class field on 230 of 230 with flag 0x20
/// set. A class holding -989 at `+90` gives -989 for its 3 boxes with flag 0x20.
fn nodeLineStyle(stream: []const u8, e: Edge, classes: *const std.AutoHashMap(u16, usize)) ?i32 {
    if (e.off + 0x54 > stream.len) return null;
    if (std.mem.readInt(u16, stream[e.off + 0x24 ..][0..2], .little) & flag_line_style_class == 0)
        return std.mem.readInt(i32, stream[e.off + 0x50 ..][0..4], .little);
    const co = classes.get(std.mem.readInt(u16, stream[e.off + 0x20 ..][0..2], .little)) orelse return null;
    if (co + 94 > stream.len) return null;
    return std.mem.readInt(i32, stream[co + 90 ..][0..4], .little);
}

/// Whether a box, polygon or polyline has line style 0, so Vectorworks draws no outline.
/// A reference writes a box with own line style 0 and flags 0x0598 as a HATCH with no
/// POLYLINE, and 73 other block fills of its document (flag 0x20, class line style 2) with
/// one. It writes no POLYLINE after 14 wall masks, which hold line style 0.
/// The walks skip the outline only after writing the node's HATCH or WIPEOUT. Polygons of
/// line style 0 whose fill is not written keep their outline; no reference covers them.
/// Whether a LINE has line style 0, so Vectorworks draws nothing for it: the radius LINE of
/// an oval (td 2, own style 0, flags 0) is absent from Vectorworks' own drawing.
pub fn unstrokedLine(stream: []const u8, e: Edge, classes: *const std.AutoHashMap(u16, usize)) bool {
    if (e.td != 2) return false;
    return (nodeLineStyle(stream, e, classes) orelse return false) == 0;
}

pub fn unstroked(stream: []const u8, e: Edge, classes: *const std.AutoHashMap(u16, usize)) bool {
    if (e.td != 3 and e.td != 4 and e.td != 5 and e.td != 21) return false;
    return (nodeLineStyle(stream, e, classes) orelse return false) == 0;
}

/// What Vectorworks draws of a box, oval, polygon or polyline whose line style is not 0 and
/// whose line weight (`rawLineweight`) is 0: no outline. `fill` for a filled one (fill pattern
/// not 0): the fill alone, as in plugin.combined.13's `obj-11 (2D)`; a caller that writes no fill
/// for it keeps the outline. `nothing` for an unfilled
/// one, as in building.door.free's `door-a (2D)`; `--match-vectorworks` leaves it out, and the
/// default export keeps its outline. Null for every other node.
pub const Weightless = enum { fill, nothing };

pub fn weightless(stream: []const u8, e: Edge, classes: *const std.AutoHashMap(u16, usize)) ?Weightless {
    if (e.td != 3 and e.td != 4 and e.td != 5 and e.td != 21) return null;
    if (e.off + 0x68 > stream.len) return null;
    if ((nodeLineStyle(stream, e, classes) orelse return null) == 0) return null;
    if ((rawLineweight(stream, e, classes) orelse return null) != 0) return null;
    const by_class = std.mem.readInt(u16, stream[e.off + 0x24 ..][0..2], .little) & 0x80 != 0;
    const pattern = if (by_class) pat: {
        const co = classes.get(std.mem.readInt(u16, stream[e.off + 0x20 ..][0..2], .little)) orelse return null;
        if (co + 100 > stream.len) return null;
        break :pat std.mem.readInt(i32, stream[co + 96 ..][0..4], .little);
    } else std.mem.readInt(i32, stream[e.off + 0x64 ..][0..4], .little);
    return if (pattern != 0) .fill else .nothing;
}

pub fn nodeFill(stream: []const u8, e: Edge, classes: *const std.AutoHashMap(u16, usize)) ?Fill {
    if (e.off + 0x5a > stream.len) return null;
    const co = classes.get(std.mem.readInt(u16, stream[e.off + 0x20 ..][0..2], .little)) orelse return null;
    if (co + 94 > stream.len) return null;
    const flags = std.mem.readInt(u16, stream[e.off + 0x24 ..][0..2], .little);
    const forced = stream[co + 80] & 0x80 != 0;
    return .{
        .colour = std.mem.readInt(u16, stream[(if (forced or flags & 0x40 != 0) co + 84 else e.off + 0x58)..][0..2], .little),
        .pattern = std.mem.readInt(i32, stream[(if (forced or flags & 0x80 != 0) co + 90 else e.off + 0x50)..][0..4], .little),
        .own_pattern = std.mem.readInt(i32, stream[e.off + 0x50 ..][0..4], .little),
        .class_pattern = forced or flags & 0x80 != 0,
    };
}

/// DXF group 370 for a node: the node's own line weight, or its class's when flag 0x08 at
/// `+0x24` is set. The node holds the weight in mils as a `u16` at `+0x54`, and the class
/// record holds it at `+94`. The decoded weight agrees with the line weight the app reports per node type
/// wherever both walks reach the same objects. A node whose class has no record gives -3,
/// DEFAULT, because the document does not state its weight. A value above
/// `max_lineweight_mils` also gives -3. A document can hold 0x6005 at `+0x54` on 46
/// polylines, and 0x4000, 0x6000, 0x9400, 0xE302, 0xF600 and 0x0100 on 22 other nodes, while
/// the app reports a line weight of 0 to 28 mils on every object, so these values are not weights in
/// mils. What their bits mean is not known.
pub fn nodeLineweight(stream: []const u8, e: Edge, classes: *const std.AutoHashMap(u16, usize)) i16 {
    return dxfLineweight(rawLineweight(stream, e, classes) orelse return -3);
}

pub fn rawLineweight(stream: []const u8, e: Edge, classes: *const std.AutoHashMap(u16, usize)) ?u16 {
    if (e.off + 0x56 > stream.len) return null;
    if (std.mem.readInt(u16, stream[e.off + 0x24 ..][0..2], .little) & 0x08 == 0)
        return std.mem.readInt(u16, stream[e.off + 0x54 ..][0..2], .little);
    const co = classes.get(std.mem.readInt(u16, stream[e.off + 0x20 ..][0..2], .little)) orelse return null;
    if (co + 96 > stream.len) return null;
    return std.mem.readInt(u16, stream[co + 94 ..][0..2], .little);
}

/// 2.11 mm, the heaviest DXF lineweight, in mils. Every value on the corpus is either 28 or
/// less, or 256 or more.
pub const max_lineweight_mils: u16 = 83;

/// The lineweights a DXF reader accepts in group 370, in 1/100 mm.
const dxf_lineweights = [_]i16{ 0, 5, 9, 13, 15, 18, 20, 25, 30, 35, 40, 50, 53, 60, 70, 80, 90, 100, 106, 120, 140, 158, 200, 211 };

/// The DXF lineweight nearest to `mils` thousandths of an inch. 2, 4, 7 and 10 mils give 5,
/// 9, 18 and 25, the values the reference writes.
fn dxfLineweight(mils: u16) i16 {
    if (mils > max_lineweight_mils) return -3;
    const want = @as(f64, @floatFromInt(mils)) * 2.54;
    var best = dxf_lineweights[0];
    for (dxf_lineweights) |v| {
        if (@abs(@as(f64, @floatFromInt(v)) - want) < @abs(@as(f64, @floatFromInt(best)) - want)) best = v;
    }
    return best;
}

/// The fill colour of 29 boxes a reference draws as SOLID. Their class supplies it at +84, the byte
/// `filled_classes` tests.
const solid_fill: u16 = 0x0101;

/// A VW fill colour and the colour the reference writes for it. The VW index-to-RGB
/// mapping is undecoded, so each row comes from a reference fill.
const FillColour = struct { vw: u16, aci: u8, rgb: u24 };

/// Fill 0x04ea (red boxes): the reference writes `62 20`, `420 16727871`.
/// Fill 0x0515 (a closed curve): the reference writes `62 7`, `420 15331839`. The app's
/// index-to-RGB conversion gives 1258 as ff3f3f and 1301 as e8f0fe in that document (8-bit
/// values from the 16-bit ones).
/// Fills 0x04ec, 0x04ed and 0x04ee (boxes and polygons in group blocks): the reference writes
/// `62 63` `420 12508024`, `62 254` `420 14867651` and `62 253` `420 11776947`. The app gives
/// bedb78, e2dcc3 and b2b2b2 for 1260, 1261 and 1262.
/// Fill 0x04e8 (a tree canopy): the reference writes `62 63`, `420 11450499`. The app gives
/// aeb883 for 1256.
/// Index 285 is a brown fill. The app gives its 16-bit RGB components as 42597, 27872 and
/// 14199. Group 420 uses their high bytes.
const fill_colours = [_]FillColour{
    .{ .vw = 285, .aci = 7, .rgb = 0xA66C37 },
    // The app converts index 340 to (48059,48059,48059).
    .{ .vw = 340, .aci = 7, .rgb = 0xBBBBBB },
    .{ .vw = 0x04e8, .aci = 63, .rgb = 0xAEB883 },
    .{ .vw = 0x04ea, .aci = 20, .rgb = 0xFF3F3F },
    .{ .vw = 0x04ec, .aci = 63, .rgb = 0xBEDB78 },
    .{ .vw = 0x04ed, .aci = 254, .rgb = 0xE2DCC3 },
    .{ .vw = 0x04ee, .aci = 253, .rgb = 0xB3B3B3 },
    .{ .vw = 0x0515, .aci = 7, .rgb = 0xE9F1FF },
};

/// A VW pen colour index and the colour the reference writes for it. `rgb` is null where the
/// reference writes group 62 alone: black as 7 and white as 255.
pub const Pen = struct { vw: u16, aci: u8, rgb: ?u24 };

/// The reference colour of each pen index decoded. The app's index-to-RGB conversion gives
/// indices from 1000 per document: 888888 for 1259 and 1265 in one document, dfdac1 and dbd8bd in
/// another. The file's table for them is not found, so each row comes from a reference
/// entity. 1259 and 1265: 11 circles and the linework of four layers write `62 252`,
/// `420 8947848`. 1263: 5 boxes write `62 253`, `420 11184810`. 256: a spline writes
/// `62 255`, and 256 is also the white of `mask_fill`.
const pen_colours = [_]Pen{
    .{ .vw = 285, .aci = 7, .rgb = 0xA66C37 },
    .{ .vw = 256, .aci = 255, .rgb = null },
    .{ .vw = 262, .aci = 255, .rgb = null },
    .{ .vw = 1259, .aci = 252, .rgb = 0x888888 },
    .{ .vw = 1263, .aci = 253, .rgb = 0xAAAAAA },
    .{ .vw = 1265, .aci = 252, .rgb = 0x888888 },
};

/// The `pen_colours` row for a node's pen, or null. The pen is the class's `u16` at `+86`
/// when flag 0x10 at `+0x24` is set, and the node's own `u16` at `+0x5a` otherwise. Flag
/// 0x10 is a hypothesis. On 11 circles of one document it selects 1259 on the 10 with flags
/// 0x07fc and 1265 on the one with flags 0.
pub fn nodePen(stream: []const u8, e: Edge, classes: *const std.AutoHashMap(u16, usize)) ?Pen {
    return penAt(stream, e.off, classes);
}

/// The stored pen index `penAt` looks up, or null when the node or its class record is
/// short or missing.
pub fn penIndex(stream: []const u8, off: usize, classes: *const std.AutoHashMap(u16, usize)) ?u16 {
    if (off + 0x5c > stream.len) return null;
    if (std.mem.readInt(u16, stream[off + 0x24 ..][0..2], .little) & 0x10 != 0) {
        const co = classes.get(std.mem.readInt(u16, stream[off + 0x20 ..][0..2], .little)) orelse return null;
        if (co + 88 > stream.len) return null;
        return std.mem.readInt(u16, stream[co + 86 ..][0..2], .little);
    }
    return std.mem.readInt(u16, stream[off + 0x5a ..][0..2], .little);
}

/// Pen rows that only `--match-vectorworks` reads, for `Complete.meshOwner`. Each comes from a
/// polyface (td40) in a site model block of a reference. 288 writes `62 31`,
/// `420 14732189`. 6373 writes `62 8`, `420 7959393`.
/// With a `ColourTable`, a row gives only group 62. Without one, the row gives both groups in
/// every document.
const match_pen_colours = [_]Pen{
    .{ .vw = 288, .aci = 31, .rgb = 0xE0CB9D },
    .{ .vw = 6373, .aci = 8, .rgb = 0x797361 },
};

pub fn matchPenAt(stream: []const u8, off: usize, classes: *const std.AutoHashMap(u16, usize), colours: ?ColourTable) ?Pen {
    if (penAt(stream, off, classes)) |c| return c;
    const idx = penIndex(stream, off, classes) orelse return null;
    var row: ?Pen = null;
    for (match_pen_colours) |c| {
        if (c.vw == idx) row = c;
    }
    const table = colours orelse return row;
    return tablePen(table, idx) orelse row;
}

/// The pen of index `idx` in `table`, or null when the table has no colour for it.
fn tablePen(table: ColourTable, idx: u16) ?Pen {
    const rgb = table.rgb(idx) orelse return null;
    // The rosetta references write black as `62 7` and white as `62 255`, with no group 420.
    if (rgb == 0x000000) return .{ .vw = idx, .aci = 7, .rgb = null };
    if (rgb == 0xFFFFFF) return .{ .vw = idx, .aci = 255, .rgb = null };
    for (match_pen_colours) |c| {
        if (c.vw == idx) return .{ .vw = idx, .aci = c.aci, .rgb = rgb };
    }
    return .{ .vw = idx, .aci = nearestAci(rgb), .rgb = rgb };
}

/// The document colour table of indices from 256: the td76 node tagged `TDMD` at +80 and
/// `NDCD` at +86. Indices 0-255 are in the td80 palette node. At +96 a directory of
/// (`u16` section, `u32` offset from +96) entries ends at section 0. A section starts with a
/// `u16` type and a `u32` count. Sections 2 to 5 hold one `f32` per index for C, M, Y and K,
/// and the count is the table capacity. A new document has capacity 1250. On a document with
/// 656 used indices, the table agrees with the app's conversion on all of them.
pub const ColourTable = struct {
    stream: []const u8,
    /// The data offsets of the C, M, Y and K arrays.
    cmyk: [4]usize,
    count: usize,

    /// The 8-bit RGB of index `idx`: each channel is `65535 (1 - X)(1 - K)` rounded, then
    /// divided by 257 and rounded. A reference writes index 308 as A6FF4E, where
    /// the app's conversion truncates to A5FF4E.
    pub fn rgb(t: ColourTable, idx: u16) ?u24 {
        if (idx < 256 or idx >= t.count) return null;
        var v: [4]f32 = undefined;
        for (&v, t.cmyk) |*x, at| x.* = @bitCast(std.mem.readInt(u32, t.stream[at + 4 * @as(usize, idx) ..][0..4], .little));
        var out: u24 = 0;
        for (v[0..3]) |x| {
            const c16 = @round(65535 * (1 - @as(f64, x)) * (1 - @as(f64, v[3])));
            if (!(c16 >= 0 and c16 <= 65535)) return null;
            out = out << 8 | @as(u24, @intFromFloat(@round(c16 / 257)));
        }
        return out;
    }
};

pub fn findColourTable(stream: []const u8) ?ColourTable {
    var off: usize = 0;
    while (off + min_node_size <= stream.len) {
        const size = @as(usize, std.mem.readInt(u32, stream[off..][0..4], .little));
        if (size < min_node_size or off + size > stream.len or stream[off + 25] > 127) return null;
        if (stream[off + 25] == 76 and size > 96 and std.mem.eql(u8, stream[off + 80 ..][0..4], "TDMD") and std.mem.eql(u8, stream[off + 86 ..][0..4], "NDCD"))
            return colourSections(stream[0 .. off + size], off + 96);
        off += size;
    }
    return null;
}

fn colourSections(node: []const u8, base: usize) ?ColourTable {
    var t = ColourTable{ .stream = node, .cmyk = @splat(0), .count = std.math.maxInt(usize) };
    var found: u4 = 0;
    var at = base;
    while (at + 6 <= node.len) : (at += 6) {
        const id = std.mem.readInt(u16, node[at..][0..2], .little);
        if (id == 0) break;
        if (id < 2 or id > 5) continue;
        const sec = base + std.mem.readInt(u32, node[at + 2 ..][0..4], .little);
        if (sec + 6 > node.len) return null;
        const n = std.mem.readInt(u32, node[sec + 2 ..][0..4], .little);
        if (sec + 6 + 4 * @as(usize, n) > node.len) return null;
        t.cmyk[id - 2] = sec + 6;
        t.count = @min(t.count, n);
        found |= @as(u4, 1) << @intCast(id - 2);
    }
    return if (found == 0xf) t else null;
}

/// The RGB of each ACI index 1-255. 10-249 step the hue by 15 degrees per ten indices. The
/// digit is twice the value level (255, 204, 153, 127, 76), plus 1 for half saturation. These
/// are the levels of the AutoCAD palette. The
/// grays 250-255 match the references: Vectorworks writes 888888 as 252 and AAAAAA as 253.
const aci_rgb = blk: {
    var p: [256][3]u8 = undefined;
    p[0] = .{ 0, 0, 0 };
    const fixed = [_][3]u8{ .{ 255, 0, 0 }, .{ 255, 255, 0 }, .{ 0, 255, 0 }, .{ 0, 255, 255 }, .{ 0, 0, 255 }, .{ 255, 0, 255 }, .{ 255, 255, 255 }, .{ 128, 128, 128 }, .{ 192, 192, 192 } };
    for (fixed, 1..) |c, i| p[i] = c;
    const levels = [_]f64{ 255, 204, 153, 127, 76 };
    for (10..250) |i| {
        const v = levels[(i % 10) / 2];
        const lo = if (i % 2 == 0) 0 else v / 2;
        const h = @as(f64, @floatFromInt(i / 10 - 1)) / 4;
        const sextant: usize = @intFromFloat(@floor(h));
        const f = h - @floor(h);
        const up = lo + (v - lo) * f;
        const down = v - (v - lo) * f;
        const c: [3]f64 = switch (sextant) {
            0 => .{ v, up, lo },
            1 => .{ down, v, lo },
            2 => .{ lo, v, up },
            3 => .{ lo, down, v },
            4 => .{ up, lo, v },
            else => .{ v, lo, down },
        };
        for (0..3) |j| p[i][j] = @intFromFloat(@floor(c[j]));
    }
    for ([_]u8{ 0x33, 0x5b, 0x84, 0xad, 0xd6, 0xff }, 250..) |g, i| p[i] = @splat(g);
    break :blk p;
};

/// The ACI index 1-255 nearest to `rgb` in RGB distance, the lowest index on a tie. It gives
/// the group 62 of the colour pairs in the rosetta references and the pen rows, and the
/// `62 35` of A66C37 3DSOLIDs in a reference.
pub fn nearestAci(rgb: u24) u8 {
    const c = [3]i32{ @intCast(rgb >> 16), @intCast(rgb >> 8 & 0xff), @intCast(rgb & 0xff) };
    var best: u8 = 1;
    var best_d: i32 = std.math.maxInt(i32);
    for (1..256) |i| {
        var d: i32 = 0;
        for (0..3) |j| {
            const e = c[j] - @as(i32, aci_rgb[i][j]);
            d += e * e;
        }
        if (d < best_d) {
            best_d = d;
            best = @intCast(i);
        }
    }
    return best;
}

pub fn penAt(stream: []const u8, off: usize, classes: *const std.AutoHashMap(u16, usize)) ?Pen {
    const idx = penIndex(stream, off, classes) orelse return null;
    if (main.pen_table) |t| if (tablePen(t, idx)) |c| return c;
    for (pen_colours) |c| {
        if (c.vw == idx) return c;
    }
    return null;
}

/// The pen of class record `co`, its `u16` at `+86`, in colour table `table`, or null when the
/// record is short or the table has no colour for it. With `--classes-as-layers` Vectorworks
/// gives each class layer this colour: resource.class.attributes's class layers `Rosetta-Red`
/// and `Rosetta-Blue` write `62 1`, `420 16711680` and `62 5`, `420 255`, while every other
/// class layer of the corpus has a black pen and writes 7.
pub fn classPen(stream: []const u8, co: usize, table: ColourTable) ?Pen {
    if (co + 88 > stream.len) return null;
    return tablePen(table, std.mem.readInt(u16, stream[co + 86 ..][0..2], .little));
}

/// Group 62, and group 420 for a true colour. A null pen writes 256, ByLayer.
pub fn writePen(w: anytype, pen: ?Pen) !void {
    const c = pen orelse return w.writeAll("62\n256\n");
    try w.print("62\n{d}\n", .{c.aci});
    if (c.rgb) |rgb| try w.print("420\n{d}\n", .{rgb});
}

/// Groups 6, 62, 420 and 370 of a `POLYLINE`, its `VERTEX` and `SEQEND` rows, or a `3DSOLID`.
/// With `match`, the groups are in the order of the Vectorworks export: `6 Continuous`, the
/// pen, `440 33554687` (opaque), then 370. Every `POLYLINE` and `3DSOLID` of the rosetta
/// references writes them so.
pub fn writeStyle(w: anytype, lw: i16, pen: ?Pen, match: bool) !void {
    if (!match) {
        try w.print("6\n{s}\n370\n{d}\n", .{ ltOr("ByLayer"), lw });
        return writePen(w, pen);
    }
    try w.print("6\n{s}\n", .{ltOr("Continuous")});
    try writePen(w, pen);
    try w.print("440\n33554687\n370\n{d}\n", .{lw});
}

const HatchFill = struct { q: []Pt, colour: ?FillColour };

/// The fill colour of a node whose own fill pattern, the `i32` at `+0x64` with flag 0x80
/// clear, is 2: a solid fill in the foreground fill colour, the `u16` at `+0x56`. Pattern 1
/// fills in the background colour at `+0x58`. Null for every other node, and under flag 0x40,
/// whose class colour is not measured for this pattern. The rosetta corpus holds 6 such nodes,
/// each with foreground 0x0101 (black) and background 0x0100 (white), and the reference fills
/// each black: 3 boxes, a polygon and 2 arcs in plug-in objects.
pub fn foregroundFill(stream: []const u8, e: Edge) ?u16 {
    if (e.off + 0x68 > stream.len) return null;
    if (std.mem.readInt(u16, stream[e.off + 0x24 ..][0..2], .little) & 0xc0 != 0) return null;
    if (std.mem.readInt(i32, stream[e.off + 0x64 ..][0..4], .little) != 2) return null;
    return std.mem.readInt(u16, stream[e.off + 0x56 ..][0..2], .little);
}

/// The colour of a node's own one-colour fill: its `foregroundFill`, or under fill pattern 1 the
/// background colour at `+0x58`. Null under flag 0x40 or 0x80, and for every other pattern.
fn ownFill(stream: []const u8, e: Edge) ?u16 {
    if (foregroundFill(stream, e)) |c| return c;
    if (e.off + 0x68 > stream.len) return null;
    if (std.mem.readInt(u16, stream[e.off + 0x24 ..][0..2], .little) & 0xc0 != 0) return null;
    if (std.mem.readInt(i32, stream[e.off + 0x64 ..][0..4], .little) != 1) return null;
    return std.mem.readInt(u16, stream[e.off + 0x58 ..][0..2], .little);
}

/// Whether `ownFill` is black: index 257, or a table colour of RGB 000000. The rosetta
/// references fill every black or coloured fill of pattern 1 that they draw, 6 of 6. A sheet's
/// reference writes such a black box as a SOLID.
pub fn blackForeground(stream: []const u8, e: Edge) bool {
    const c = ownFill(stream, e) orelse return false;
    if (c == solid_fill) return true;
    const t = main.fill_table orelse return false;
    return (t.rgb(c) orelse return false) == 0x000000;
}

/// The colour of a black `blackForeground` fill. The references write group 62 7.
pub const black_fill = FillColour{ .vw = solid_fill, .aci = 7, .rgb = 0x000000 };

/// The box (td 3) that the reference writes as one `SOLID` of colour 7 in place of its
/// outline: a `blackForeground` box. Its 4 corners go to `q`. plugin.combined.07 holds 2 and
/// plugin.combined.11 one, and each reference writes a SOLID alone.
pub fn foregroundBox(stream: []const u8, e: Edge, k: f64, q: *[4]Pt) bool {
    if (e.td != 3 or e.size != 188 or !blackForeground(stream, e)) return false;
    return boxCorners(stream, e.off, k, q);
}

/// The arc (td 6) whose `blackForeground` fill the reference writes as a pie `HATCH`
/// (`emitPieHatch`) before the arc: plugin.combined.12 holds 2.
pub fn foregroundArc(stream: []const u8, e: Edge, k: f64) ?Arc {
    if (e.td != 6 or !blackForeground(stream, e)) return null;
    const a = arcGeom(stream, e.off, e.size, k) orelse return null;
    return if (a.full) null else a;
}

/// The outline and colour of a solid-filled box or closed polygon whose fill is a colour
/// other than white, closed like `maskOutline`'s. A reference draws each of 13 red boxes
/// (td 3, flags 0x07b8, own colour 0x04ea, pattern 2) as a SOLID `HATCH` over the box's
/// POLYLINE. Colour `solid_fill` is excluded: a reference draws it as SOLID, and 96 polygons
/// with it are white in Vectorworks' own plot of their document. `colour` is null for a
/// colour outside `fill_colours` in a default export. The caller then writes no fill, because
/// a ByLayer fill paints in the linework's colour: a 363 m2 site fill would hide 3718
/// colour-7 entities that way. An open polygon is filled as if closed. The option.pen_fill_colour
/// reference writes a SOLID `HATCH` for its open polygon, whose POLYLINE has flag 128 only.
pub fn hatchOutline(stream: []const u8, e: Edge, k: f64, classes: *const std.AutoHashMap(u16, usize), q: []Pt) ?HatchFill {
    if (holeContour(stream, e)) return null;
    if (blackForeground(stream, e)) {
        if (e.td != 5) return null;
        const n = polygonVertices(stream, e, k, q, true) orelse return null;
        q[n] = q[0];
        return .{ .q = q[0 .. n + 1], .colour = black_fill };
    }
    if (e.td == 6 or e.td == 21) {
        if (!solidFill(stream, e.off, classes) and !bitmapPattern(stream, e.off, classes)) return null;
    } else if (e.td != 3 and e.td != 5) return null;
    const colour = hatchColour(stream, e, classes) orelse return null;
    if (e.td == 5) {
        const n = polygonVertices(stream, e, k, q, true) orelse return null;
        q[n] = q[0];
        return .{ .q = q[0 .. n + 1], .colour = colour };
    }
    const outline = fillOutline(stream, e, k, q) orelse return null;
    return .{ .q = outline, .colour = colour };
}

/// Whether the fill pattern of the node at `off` (`fillPattern`) is one of the bitmap patterns,
/// 3 to 71. Vectorworks writes a white fill of such a pattern as a solid `HATCH` of colour 255,
/// not as a `WIPEOUT`: on two plans, 3 polylines and boxes whose class gives pattern 43 and
/// a box whose class gives pattern 50, while each of the 135 white fills that their references
/// mask has pattern 1.
pub fn bitmapPattern(stream: []const u8, off: usize, classes: *const std.AutoHashMap(u16, usize)) bool {
    const p = fillPattern(stream, off, classes) orelse return false;
    return p >= 3 and p <= 71;
}

/// The colour of a white `bitmapPattern` fill: group 62 255, white, with no true colour.
pub const white_pattern_fill = FillColour{ .vw = mask_fill, .aci = 255, .rgb = 0xFFFFFF };

/// The fill of a node that `hatchOutline` or `splineHatch` writes: null when the node has no
/// solid colour fill, `.{ null }` when its colour is outside `fill_colours`. The pattern is 2
/// from the node, or from its class through flag 0x80. A box with own pattern 0, flags
/// 0x0598, class pattern 2 and colour 0x04ec is filled by its reference. A complete export also fills a colour of the document colour table
/// other than black and white. The option.pen_fill_colour and option.opacity references write a
/// SOLID `HATCH` for each such box and polygon.
pub fn hatchColour(stream: []const u8, e: Edge, classes: *const std.AutoHashMap(u16, usize)) ??FillColour {
    const f = nodeFill(stream, e, classes) orelse return null;
    // Fill pattern 0 draws no fill. The pattern the app reports is the node's +0x64, or the
    // class record's +96 when `nodeFill` takes the pattern from the class. A reference writes a
    // closed curve of pattern 2 at +0x50 and 0 at +0x64 as its SPLINE alone.
    const shown: ?i32 = if (f.class_pattern) cp: {
        const co = classes.get(std.mem.readInt(u16, stream[e.off + 0x20 ..][0..2], .little)) orelse break :cp null;
        if (co + 100 > stream.len) break :cp null;
        break :cp std.mem.readInt(i32, stream[co + 96 ..][0..4], .little);
    } else fillPattern(stream, e.off, classes);
    if (shown == 0) return null;
    if (bitmapPattern(stream, e.off, classes) and (f.colour == mask_fill or if (main.fill_table) |t| t.rgb(f.colour) == 0xFFFFFF else false))
        return @as(?FillColour, white_pattern_fill);
    if (f.colour == mask_fill or f.colour == solid_fill or f.pattern != 2 or (f.own_pattern != 2 and !f.class_pattern)) return null;
    for (fill_colours) |c| {
        if (c.vw == f.colour) return @as(?FillColour, c);
    }
    if (main.fill_table) |t| if (tablePen(t, f.colour)) |p| if (p.rgb) |rgb| return @as(?FillColour, .{ .vw = f.colour, .aci = p.aci, .rgb = rgb });
    return @as(?FillColour, null);
}

/// Line samples per knot span of a filled SPLINE's `HATCH` boundary. A reference samples a
/// closed quadratic curve at 8 points per span, to 7.5e-9 m.
const spline_hatch_samples = 8;

/// The outline of a closed `bezierSpline` or `polylineSpanSpline` curve, sampled at
/// `spline_hatch_samples` equal parameter steps per knot span (per span of a chain of spans)
/// from its first control point, and closed by repeating that point. Null when the curve is
/// open or `q` is too small.
pub fn splineHatch(sp: Spline, q: []Pt) ?[]Pt {
    if (!sp.closed) return null;
    if (sp.spans) {
        // Span j is the rational quadratic of control points 2j, 2j + 1 and 2j + 2, with the
        // middle one's weight in its bulge.
        const ns = (sp.ctrl.len - 1) / 2;
        const n = spline_hatch_samples * ns;
        if (n + 1 > q.len) return null;
        for (0..ns) |j| for (0..spline_hatch_samples) |i| {
            const t = @as(f64, @floatFromInt(i)) / spline_hatch_samples;
            const a = sp.ctrl[2 * j];
            const b = sp.ctrl[2 * j + 1];
            const c = sp.ctrl[2 * j + 2];
            const wa = (1 - t) * (1 - t);
            const wb = 2 * t * (1 - t) * b.bulge;
            const wc = t * t;
            const d = wa + wb + wc;
            q[j * spline_hatch_samples + i] = .{ .x = (wa * a.x + wb * b.x + wc * c.x) / d, .y = (wa * a.y + wb * b.y + wc * c.y) / d };
        };
        q[n] = q[0];
        return q[0 .. n + 1];
    }
    const spans = sp.ctrl.len - 2;
    const n = spline_hatch_samples * spans;
    if (n + 1 > q.len) return null;
    for (0..n) |j| q[j] = splinePoint(sp, @as(f64, @floatFromInt(j)) / @as(f64, @floatFromInt(n)));
    q[n] = q[0];
    return q[0 .. n + 1];
}

/// The point at parameter `t` in [0, 1] of the degree-2 clamped uniform B-spline that
/// `emitSpline` writes, by de Boor's algorithm.
fn splinePoint(sp: Spline, t: f64) Pt {
    const nc = sp.ctrl.len;
    const s: f64 = @floatFromInt(nc - 2);
    const knot = struct {
        pub fn at(j: usize, spans: f64) f64 {
            return std.math.clamp((@as(f64, @floatFromInt(j)) - 2) / spans, 0, 1);
        }
    }.at;
    const span = @min(@as(usize, @intFromFloat(@floor(t * s))) + 2, nc - 1);
    var d = [3]Pt{ sp.ctrl[span - 2], sp.ctrl[span - 1], sp.ctrl[span] };
    for (1..3) |r| {
        var j: usize = 2;
        while (j >= r) : (j -= 1) {
            const lo = knot(j + span - 2, s);
            const a = (t - lo) / (knot(j + 1 + span - r, s) - lo);
            d[j] = .{ .x = (1 - a) * d[j - 1].x + a * d[j].x, .y = (1 - a) * d[j - 1].y + a * d[j].y };
            if (j == r) break;
        }
    }
    return d[2];
}

/// Writes the vertices of the td 5 polygon `e` to `q` and returns their count. With `open`
/// false, an open polygon (bit 0 of +141 clear) gives null. The reference masks an
/// open filled polygon along its vertices and back to the first: the planar.polygon.from_polyline
/// WIPEOUT holds its 19 vertices and the first again.
fn polygonVertices(stream: []const u8, e: Edge, k: f64, q: []Pt, open: bool) ?usize {
    if (e.size < 144 or (e.size - 144) % 16 != 0 or e.off + e.size > stream.len) return null;
    const n = (e.size - 144) / 16;
    if (n < 3 or n + 1 > q.len or (!open and stream[e.off + 141] & 1 == 0)) return null;
    for (0..n) |i| {
        const base = e.off + 144 + 16 * i;
        const g = framePoint(stream, e.frame_at, coord(stream, base + 8), coord(stream, base));
        q[i] = .{ .x = g[0] * k, .y = g[1] * k };
    }
    return n;
}

/// The four corners of a text frame, from the top-left corner along the baseline and down. The
/// baseline direction is at +184 (sin, cos). The two side lengths come from the header box, which
/// is the frame's axis-aligned extent: W = a·|cos| + b·|sin| and H = a·|sin| + b·|cos|. With
/// `centred`, the frame is centred on the header box. Without it, the top-left corner is the point
/// at +168 (y,x). That point is the alignment point that `textAnchor` names, so it is the top-left
/// corner only for top left alignment.
fn textFrame(stream: []const u8, e: Edge, k: f64, q: []Pt, centred: bool) ?[]Pt {
    if (e.size < 200 or q.len < 5) return null;
    const w_box = @abs(coord(stream, e.off + 128) - coord(stream, e.off + 112)) * k;
    const h_box = @abs(coord(stream, e.off + 104) - coord(stream, e.off + 120)) * k;
    const sn = coord(stream, e.off + 184);
    const cs = coord(stream, e.off + 192);
    const det = cs * cs - sn * sn;
    if (@abs(det) < 1e-6) return null;
    const a = (w_box * @abs(cs) - h_box * @abs(sn)) / det;
    const b = (h_box * @abs(cs) - w_box * @abs(sn)) / det;
    const o: Pt = if (centred) .{
        .x = ((coord(stream, e.off + 112) + coord(stream, e.off + 128)) * k - a * cs - b * sn) / 2,
        .y = ((coord(stream, e.off + 120) + coord(stream, e.off + 104)) * k - a * sn + b * cs) / 2,
    } else .{ .x = coord(stream, e.off + 176) * k, .y = coord(stream, e.off + 168) * k };
    q[0] = o;
    q[1] = .{ .x = o.x + a * cs, .y = o.y + a * sn };
    q[2] = .{ .x = o.x + a * cs + b * sn, .y = o.y + a * sn - b * cs };
    q[3] = .{ .x = o.x + b * sn, .y = o.y - b * cs };
    return q[0..4];
}

test "textFrame: a rotated right-aligned frame is centred on the header box" {
    const a: f64 = 10;
    const b: f64 = 4;
    const t: f64 = std.math.degreesToRadians(30.0);
    const cs = @cos(t);
    const sn = @sin(t);
    const c = Pt{ .x = 100, .y = 50 };
    const tl = Pt{ .x = c.x - (a * cs + b * sn) / 2, .y = c.y - (a * sn - b * cs) / 2 };
    const want = [4]Pt{ tl, .{ .x = tl.x + a * cs, .y = tl.y + a * sn }, .{ .x = tl.x + a * cs + b * sn, .y = tl.y + a * sn - b * cs }, .{ .x = tl.x + b * sn, .y = tl.y - b * cs } };
    const w_box = a * cs + b * sn;
    const h_box = a * sn + b * cs;
    var node = [_]u8{0} ** 200;
    for ([_]struct { usize, f64 }{
        .{ 104, c.y + h_box / 2 }, .{ 112, c.x - w_box / 2 }, .{ 120, c.y - h_box / 2 }, .{ 128, c.x + w_box / 2 },
        .{ 168, want[1].y },       .{ 176, want[1].x },       .{ 184, sn },              .{ 192, cs },
    }) |f| std.mem.writeInt(u64, node[f[0]..][0..8], @bitCast(f[1]), .little);
    const e = Edge{ .owner = 0, .off = 0, .td = 10, .size = node.len };
    var q: [5]Pt = undefined;
    for (want, (textFrame(&node, e, 1, &q, true) orelse return error.TestUnexpectedResult)) |w, g| {
        try std.testing.expectApproxEqAbs(w.x, g.x, 1e-9);
        try std.testing.expectApproxEqAbs(w.y, g.y, 1e-9);
    }
    const kept = textFrame(&node, e, 1, &q, false) orelse return error.TestUnexpectedResult;
    try std.testing.expectApproxEqAbs(want[1].x, kept[0].x, 1e-9);
    try std.testing.expectApproxEqAbs(want[1].y, kept[0].y, 1e-9);
}

pub fn fillOutline(stream: []const u8, e: Edge, k: f64, q: []Pt) ?[]Pt {
    var n: usize = 0;
    switch (e.td) {
        // A box in a tilted frame has no outline in the plan. `emitBlockHatch` fills it in the
        // frame's plane (`boxPlane`).
        3 => {
            if (e.size != 188 or e.frame_at != 0 or !boxCorners(stream, e.off, k, q[0..4])) return null;
            n = 4;
        },
        5 => n = polygonVertices(stream, e, k, q, false) orelse return null,
        // An oval with `circle_chords` chords. No reference export holds a masked oval.
        4 => {
            const o = (if (e.size == 188) ovalGeom(stream, e.off, k) else null) orelse return null;
            if (circle_chords + 1 > q.len) return null;
            for (0..circle_chords) |i| q[i] = o.at(2 * std.math.pi * @as(f64, @floatFromInt(i)) / circle_chords);
            n = circle_chords;
        },
        // A full circle only. The reference masks one with 64 chords, clockwise from the
        // circle's end angle. 10 of 10 symbol circles measured have 65 clip vertices.
        6 => {
            const a = arcGeom(stream, e.off, e.size, k) orelse return null;
            if (!a.full or circle_chords + 1 > q.len) return null;
            for (0..circle_chords) |i| {
                const t = std.math.degreesToRadians(a.end - 360.0 * @as(f64, @floatFromInt(i)) / circle_chords);
                q[i] = .{ .x = a.cx + a.r * @cos(t), .y = a.cy + a.r * @sin(t) };
            }
            n = circle_chords;
        },
        // A rounded rectangle. The reference writes each corner as `circle_chords` chords of
        // its ellipse quarter at a uniform parameter step, clockwise from the top tangent
        // point (x1 - rx, y1). planar.rrect.asym holds 4·65 + 1 clip vertices.
        unsup_nodes.rbox_type => {
            const r = switch (unsup_nodes.decodeAt(stream, e.off, .{})) {
                .rounded_rect => |r| r,
                else => return null,
            };
            if (4 * (circle_chords + 1) + 1 > q.len) return null;
            const centres = [4][2]f64{ .{ r.x1 - r.rx, r.y1 - r.ry }, .{ r.x1 - r.rx, r.y0 + r.ry }, .{ r.x0 + r.rx, r.y0 + r.ry }, .{ r.x0 + r.rx, r.y1 - r.ry } };
            for (centres, 0..) |c, j| {
                for (0..circle_chords + 1) |i| {
                    const t = std.math.pi / 2.0 * (1.0 - @as(f64, @floatFromInt(j)) - @as(f64, @floatFromInt(i)) / circle_chords);
                    q[n] = .{ .x = (c[0] + r.rx * @cos(t)) * k, .y = (c[1] + r.ry * @sin(t)) * k };
                    n += 1;
                }
            }
        },
        // A closed polyline of corner vertices only. `curveOutline` masks the curved ones.
        21 => {
            if (e.size < 144 or (e.size - 144) % 36 != 0 or e.off + e.size > stream.len) return null;
            n = (e.size - 144) / 36;
            if (n < 3 or n + 1 > q.len or !polylineClosed(stream, e.off, n)) return null;
            for (0..n) |i| {
                if (vertexByte(stream, e.off, i, 17) != vt_corner) return null;
                const base = e.off + 144 + 36 * i;
                q[i] = .{ .x = coord(stream, base + 8) * k, .y = coord(stream, base) * k };
            }
        },
        else => n = (textFrame(stream, e, k, q, false) orelse return null).len,
    }
    q[n] = q[0];
    return q[0 .. n + 1];
}

/// The closed outline of a hole (`OwnedPolygons`): `fillOutline` for corner vertices, and
/// `curveOutline`'s chords for curved ones, as the mask of a polygon reads its own outline.
pub fn holeRing(stream: []const u8, e: Edge, k: f64, q: []Pt) ?[]Pt {
    return fillOutline(stream, e, k, q) orelse curveOutline(stream, e, k, q);
}

/// The chords of each curved piece of a polyline's `WIPEOUT` outline.
const curve_chords: usize = 8;

/// The `WIPEOUT` outline of an open arc (td 6) or of a polyline (td 21) with bezier or arc
/// vertices, closed by repeating the first vertex, or null.
///
/// An open arc is masked as its pie: `circle_chords` chords clockwise from the end angle,
/// then the centre. planar.arc.true holds 67 clip vertices.
///
/// A polyline outline starts at vertex 0 and closes back to it, open or closed. A corner is
/// one point. A bezier vertex is the quadratic from its start to its end, the neighbour when
/// that is a corner and the midpoint to it otherwise, at `curve_chords` equal parameter
/// steps. Its start point is not written, so the outline goes straight from an arc fillet to
/// the first step. An arc vertex is its `arcFillet` arc at `curve_chords` equal angle steps.
/// planar.arc.asym holds 67 clip vertices and planar.polyline.asym 20, both to 7e-7.
/// A radius vertex, between two corners, is the arc through it from the corner before to the
/// corner after, as `polylineArcs` writes it. The arc is split into equal pieces of at most 90
/// degrees, and each piece gives the `curve_chords - 1` points inside it at equal angle steps;
/// the corners are the arc's ends. In one document's reference, 48 of the 55 clips of white
/// polylines with such arcs hold these points, to 1e-4 of the clip's size once repeated points
/// are merged. No reference holds a masked cubic vertex.
fn curveOutline(stream: []const u8, e: Edge, k: f64, q: []Pt) ?[]Pt {
    var m: usize = 0;
    switch (e.td) {
        6 => {
            const a = arcGeom(stream, e.off, e.size, k) orelse return null;
            if (a.full or circle_chords + 3 > q.len) return null;
            const sweep = @mod(a.end - a.start, 360.0);
            for (0..circle_chords + 1) |i| {
                const t = std.math.degreesToRadians(a.end - sweep * @as(f64, @floatFromInt(i)) / circle_chords);
                q[i] = .{ .x = a.cx + a.r * @cos(t), .y = a.cy + a.r * @sin(t) };
            }
            q[circle_chords + 1] = .{ .x = a.cx, .y = a.cy };
            m = circle_chords + 2;
        },
        21 => {
            if (e.size < 144 or (e.size - 144) % 36 != 0 or e.off + e.size > stream.len) return null;
            const n = (e.size - 144) / 36;
            if (n < 3) return null;
            const closed = polylineClosed(stream, e.off, n);
            var curved = false;
            var radius: usize = 0;
            for (0..n) |i| switch (vertexByte(stream, e.off, i, 17)) {
                vt_corner => {},
                vt_bezier, vt_arc, vt_radius => |t| {
                    if (!closed and (i == 0 or i == n - 1)) return null;
                    if (t == vt_radius) {
                        if (vertexByte(stream, e.off, (i + n - 1) % n, 17) != vt_corner or vertexByte(stream, e.off, (i + 1) % n, 17) != vt_corner) return null;
                        radius += 1;
                    }
                    curved = true;
                },
                else => return null,
            };
            if (!curved) return null;
            // A radius arc of up to 360 degrees is 4 pieces of `curve_chords - 1` points.
            if ((curve_chords + 1) * n + 4 * curve_chords * radius + 1 > q.len) return null;
            const at = struct {
                pub fn v(s: []const u8, off: usize, i: usize, scale: f64) Pt {
                    const base = off + 144 + 36 * i;
                    return .{ .x = coord(s, base + 8) * scale, .y = coord(s, base) * scale };
                }
            }.v;
            for (0..n) |i| {
                const ia = (i + n - 1) % n;
                const ib = (i + 1) % n;
                const v = at(stream, e.off, i, k);
                const a = at(stream, e.off, ia, k);
                const b = at(stream, e.off, ib, k);
                const ta = vertexByte(stream, e.off, ia, 17);
                const tb = vertexByte(stream, e.off, ib, 17);
                switch (vertexByte(stream, e.off, i, 17)) {
                    vt_bezier => {
                        const s = if (ta == vt_corner) a else midPoint(a, v);
                        const f = if (tb == vt_corner) b else midPoint(v, b);
                        for (1..curve_chords + 1) |j| {
                            const t = @as(f64, @floatFromInt(j)) / curve_chords;
                            const u = 1 - t;
                            m = pushPoint(q, m, .{ .x = u * u * s.x + 2 * t * u * v.x + t * t * f.x, .y = u * u * s.y + 2 * t * u * v.y + t * t * f.y });
                        }
                    },
                    vt_arc => {
                        const r = coord(stream, e.off + 144 + 36 * i + 20) * k;
                        const f = arcFillet(a, ta, v, r, b, tb) orelse {
                            m = pushPoint(q, m, v);
                            continue;
                        };
                        const dx = f[1].x - f[0].x;
                        const dy = f[1].y - f[0].y;
                        const h = (1 - f[0].bulge * f[0].bulge) / (4 * f[0].bulge);
                        const c = Pt{ .x = (f[0].x + f[1].x) / 2 - dy * h, .y = (f[0].y + f[1].y) / 2 + dx * h };
                        const rr = std.math.hypot(f[0].x - c.x, f[0].y - c.y);
                        const a0 = std.math.atan2(f[0].y - c.y, f[0].x - c.x);
                        const sweep = 4 * std.math.atan(f[0].bulge);
                        m = pushPoint(q, m, .{ .x = f[0].x, .y = f[0].y });
                        for (1..curve_chords) |j| {
                            const t = a0 + sweep * @as(f64, @floatFromInt(j)) / curve_chords;
                            m = pushPoint(q, m, .{ .x = c.x + rr * @cos(t), .y = c.y + rr * @sin(t) });
                        }
                        m = pushPoint(q, m, f[1]);
                    },
                    vt_radius => {
                        const bulge = arcBulge(a, v, b);
                        if (bulge == 0) continue;
                        const dx = b.x - a.x;
                        const dy = b.y - a.y;
                        const h = (1 - bulge * bulge) / (4 * bulge);
                        const c = Pt{ .x = (a.x + b.x) / 2 - dy * h, .y = (a.y + b.y) / 2 + dx * h };
                        const rr = std.math.hypot(a.x - c.x, a.y - c.y);
                        const a0 = std.math.atan2(a.y - c.y, a.x - c.x);
                        const sweep = 4 * std.math.atan(bulge);
                        const pieces = @max(1, @ceil(@abs(sweep) / (std.math.pi / 2.0) - 1e-9));
                        var piece: f64 = 0;
                        while (piece < pieces) : (piece += 1) {
                            for (1..curve_chords) |j| {
                                const t = a0 + sweep * (piece + @as(f64, @floatFromInt(j)) / curve_chords) / pieces;
                                m = pushPoint(q, m, .{ .x = c.x + rr * @cos(t), .y = c.y + rr * @sin(t) });
                            }
                        }
                    },
                    else => m = pushPoint(q, m, v),
                }
            }
            if (m > 1 and samePoint(q[m - 1], q[0])) m -= 1;
        },
        else => return null,
    }
    if (m < 3) return null;
    q[m] = q[0];
    return q[0 .. m + 1];
}

fn midPoint(a: Pt, b: Pt) Pt {
    return .{ .x = (a.x + b.x) / 2, .y = (a.y + b.y) / 2 };
}

/// Append `p` to `q[0..m]` unless it repeats the last point, and return the new length.
fn pushPoint(q: []Pt, m: usize, p: Pt) usize {
    if (m > 0 and samePoint(q[m - 1], p)) return m;
    q[m] = p;
    return m + 1;
}

/// `emitWipeout` for the mask of node `e`: it takes the node's dash style, as Vectorworks writes
/// a masked box's WIPEOUT with the box's line type (resource.linetype.dashed).
pub fn emitNodeWipeout(w: anytype, stream: []const u8, e: Edge, layer: []const u8, lw: i16, q: []const Pt, z: Z, gen: *HandleGen, owner: u32) !bool {
    const saved = main.cur_ltype;
    main.cur_ltype = lineTypeOf(stream, e);
    defer main.cur_ltype = saved;
    return emitWipeout(w, layer, lw, q, z, gen, owner);
}

/// A polygonal `WIPEOUT` over the closed outline `q`, in the reference's encoding: the
/// insertion point is the outline's lower-left corner and `u`, `v` span a square of the
/// outline's larger side. The clip vertices are in that square's unit frame, centred on
/// 0, with y pointing down. The world point is `insert + u·(cx + 0.5) + v·(0.5 − cy)`.
pub fn emitWipeout(w: anytype, layer: []const u8, lw: i16, q: []const Pt, z: Z, gen: *HandleGen, owner: u32) !bool {
    var lo = Pt{ .x = q[0].x, .y = q[0].y };
    var hi = lo;
    for (q) |p| {
        lo = .{ .x = @min(lo.x, p.x), .y = @min(lo.y, p.y) };
        hi = .{ .x = @max(hi.x, p.x), .y = @max(hi.y, p.y) };
    }
    const s = @max(hi.x - lo.x, hi.y - lo.y);
    if (!(s > 0)) return false;
    try w.print("0\nWIPEOUT\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\n{s}\n6\n{s}\n62\n255\n440\n33554687\n370\n{d}\n" ++
        "100\nAcDbWipeout\n90\n0\n10\n{d:.6}\n20\n{d:.6}\n30\n{f}\n11\n{d:.6}\n21\n0.0\n31\n0.0\n" ++
        "12\n0.0\n22\n{d:.6}\n32\n0.0\n13\n1.0\n23\n1.0\n340\n0\n70\n7\n280\n1\n281\n50\n282\n50\n283\n0\n360\n0\n" ++
        "71\n2\n91\n{d}\n", .{ gen.take(), owner, layer, ltOr("Continuous"), lw, lo.x, lo.y, z, s, s, q.len });
    for (q) |p| try w.print("14\n{d:.9}\n24\n{d:.9}\n", .{ (p.x - lo.x) / s - 0.5, 0.5 - (p.y - lo.y) / s });
    try w.writeAll("290\n0\n");
    return true;
}

/// The edges of the closed outline `q` that have length. A polygon that repeats its
/// first vertex at the end has one edge without.
fn hatchEdges(q: []const Pt) usize {
    var n: usize = 0;
    for (q[0 .. q.len - 1], q[1..]) |a, b| {
        if (a.x != b.x or a.y != b.y) n += 1;
    }
    return n;
}

/// A solid `HATCH` over the closed outline `q`, in the reference's encoding: one external
/// path of line edges, not associative, in colour `c`, at elevation `z`. A box's fill is
/// written at z 0, the elevation of the POLYLINE outline over it. The reference's own
/// fills also name their POLYLINE (group 97) and the POLYLINE names the fill back
/// through a reactor. An editor uses that link to refill a moved outline. It adds nothing
/// to the drawing.
pub fn emitHatch(w: anytype, layer: []const u8, q: []const Pt, z: f64, c: FillColour, gen: *HandleGen, owner: u32) !void {
    try emitHatchHoles(w, layer, q, &.{}, z, c, gen, owner);
}

/// `emitHatch` with one more boundary path per outline in `holes`, flag 0 after the external
/// path. Hatch style 0 (group 75) fills by odd parity, so each such path is a hole.
pub fn emitHatchHoles(w: anytype, layer: []const u8, q: []const Pt, holes: []const []const Pt, z: f64, c: FillColour, gen: *HandleGen, owner: u32) !void {
    try emitHatchIn(w, layer, q, holes, .{ .v = z }, c, gen, owner);
}

/// `emitHatchHoles` in the OCS of extrusion `z.n` at elevation `z.v`.
pub fn emitHatchIn(w: anytype, layer: []const u8, q: []const Pt, holes: []const []const Pt, z: Z, c: FillColour, gen: *HandleGen, owner: u32) !void {
    try w.print("0\nHATCH\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\n{s}\n6\nByLayer\n370\n-3\n62\n{d}\n", .{ gen.take(), owner, layer, c.aci });
    // ByBlock (62 0) takes the colour of the INSERT, so it writes no true colour: group 420 would
    // override it with black, as the arrows of every dimension were drawn before. White (62 255)
    // writes none either, as the references write a white HATCH.
    if (c.aci != 0 and c.aci != 255) try w.print("420\n{d}\n", .{c.rgb});
    try w.print("100\nAcDbHatch\n10\n0.0\n20\n0.0\n30\n{d:.6}\n", .{z.v});
    try writeExtrusion(w, z.n orelse .{ 0, 0, 1 });
    try w.print("2\nSOLID\n70\n1\n71\n0\n91\n{d}\n92\n1\n", .{holes.len + 1});
    try hatchPath(w, q);
    for (holes) |h| {
        try w.writeAll("92\n0\n");
        try hatchPath(w, h);
    }
    try w.writeAll("75\n0\n76\n1\n98\n0\n");
}

/// A solid `HATCH` over the pie of arc `a`, in plugin.combined.12's encoding: one boundary path
/// of 3 edges, the arc counter-clockwise from its start (group 51 is the start plus the sweep,
/// so 360 rather than 0), a line from its end to the centre, and a line from the centre to its
/// start.
pub fn emitPieHatch(w: anytype, layer: []const u8, a: Arc, z: f64, c: FillColour, gen: *HandleGen, owner: u32) !void {
    try w.print("0\nHATCH\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\n{s}\n6\nByLayer\n370\n-3\n62\n{d}\n", .{ gen.take(), owner, layer, c.aci });
    if (c.aci != 0 and c.aci != 255) try w.print("420\n{d}\n", .{c.rgb});
    const sweep = @mod(a.end - a.start, 360.0);
    const s = std.math.degreesToRadians(a.start);
    const t = std.math.degreesToRadians(a.start + sweep);
    try w.print("100\nAcDbHatch\n10\n0.0\n20\n0.0\n30\n{d:.6}\n210\n0.0\n220\n0.0\n230\n1.0\n2\nSOLID\n70\n1\n71\n0\n91\n1\n92\n1\n93\n3\n" ++
        "72\n2\n10\n{d:.9}\n20\n{d:.9}\n40\n{d:.9}\n50\n{d:.9}\n51\n{d:.9}\n73\n1\n" ++
        "72\n1\n10\n{d:.9}\n20\n{d:.9}\n11\n{d:.9}\n21\n{d:.9}\n" ++
        "72\n1\n10\n{d:.9}\n20\n{d:.9}\n11\n{d:.9}\n21\n{d:.9}\n97\n0\n75\n0\n76\n1\n98\n0\n", .{
        z,
        a.cx,                  a.cy,                  a.r,  a.start, a.start + sweep,
        a.cx + a.r * @cos(t), a.cy + a.r * @sin(t), a.cx, a.cy,
        a.cx,                  a.cy,                  a.cx + a.r * @cos(s), a.cy + a.r * @sin(s),
    });
}

/// The edge count, the line edges and the empty source object list of one boundary path.
pub fn hatchPath(w: anytype, q: []const Pt) !void {
    try w.print("93\n{d}\n", .{hatchEdges(q)});
    for (q[0 .. q.len - 1], q[1..]) |a, b| {
        if (a.x == b.x and a.y == b.y) continue;
        // A bulge is an arc edge. Clockwise (73 0), its angles are measured clockwise from +x,
        // as the references write a quarter ring's inner arc: 360 to 450 for 0 to -90 degrees.
        if (a.bulge != 0) if (bulgeArc(a, b)) |c| {
            const sweep = @mod(c.end - c.start, 360.0);
            const from = if (a.bulge > 0) c.start else 360.0 - c.end;
            try w.print("72\n2\n10\n{d:.9}\n20\n{d:.9}\n40\n{d:.9}\n50\n{d:.9}\n51\n{d:.9}\n73\n{d}\n", .{ c.cx, c.cy, c.r, from, from + sweep, @intFromBool(a.bulge > 0) });
            continue;
        };
        try w.print("72\n1\n10\n{d:.9}\n20\n{d:.9}\n11\n{d:.9}\n21\n{d:.9}\n", .{ a.x, a.y, b.x, b.y });
    }
    try w.writeAll("97\n0\n");
}

/// DXF readers resolve `WIPEOUT` and the frame-off objects through these class records.
/// Their flags (90, 280, 281) are the reference's.
const wipeout_classes = "0\nCLASS\n1\nWIPEOUT\n2\nAcDbWipeout\n" ++
    "3\nWipeOut|AutoCAD Express Tool|expresstools@autodesk.com\n90\n127\n91\n0\n280\n0\n281\n1\n" ++
    "0\nCLASS\n1\nWIPEOUTVARIABLES\n2\nAcDbWipeoutVariables\n" ++
    "3\nWipeOut|AutoCAD Express Tool|expresstools@autodesk.com\n90\n0\n91\n0\n280\n0\n281\n0\n" ++
    "0\nCLASS\n1\nDICTIONARYVAR\n2\nAcDbDictionaryVar\n3\nObjectDBX Classes\n90\n0\n91\n0\n280\n0\n281\n0\n";

/// The class records of `IMAGE` and its objects. Their flags (90, 280, 281) are those of the
/// annotation.bitmap references.
const image_classes = "0\nCLASS\n1\nRASTERVARIABLES\n2\nAcDbRasterVariables\n3\nISM\n90\n0\n91\n0\n280\n0\n281\n0\n" ++
    "0\nCLASS\n1\nIMAGEDEF\n2\nAcDbRasterImageDef\n3\nISM\n90\n0\n91\n0\n280\n0\n281\n0\n" ++
    "0\nCLASS\n1\nIMAGE\n2\nAcDbRasterImage\n3\nISM\n90\n127\n91\n0\n280\n0\n281\n1\n" ++
    "0\nCLASS\n1\nIMAGEDEF_REACTOR\n2\nAcDbRasterImageDefReactor\n3\nISM\n90\n1\n91\n0\n280\n0\n281\n0\n";

/// The CLASSES section, when the drawing holds a `WIPEOUT` or an `IMAGE`.
pub fn writeClasses(w: anytype, masks: bool, images: bool) !void {
    if (!masks and !images) return;
    try w.writeAll("0\nSECTION\n2\nCLASSES\n");
    if (masks) try w.writeAll(wipeout_classes);
    if (images) try w.writeAll(image_classes);
    try w.writeAll("0\nENDSEC\n");
}

/// The IMAGEs of the complete export and the raster files beside the DXF. `writeObjects`
/// writes the image dictionary, one IMAGEDEF per raster file and one IMAGEDEF_REACTOR per
/// IMAGE.
pub const Images = struct {
    io: Io = undefined,
    /// The DXF goes to a regular file or to a path that does not exist yet. Otherwise the
    /// export writes no raster file and no IMAGE.
    on: bool = false,
    /// The directory of the DXF. Null in the extent run of `exportDxf`, which writes no file.
    dir: ?Dir = null,
    own_dir: bool = false,
    defs: std.ArrayList(ImageDef) = .empty,
    uses: std.ArrayList(ImageUse) = .empty,
    /// The reason of each td14 that decodes and has no IMAGE, by stream offset.
    why: std.AutoHashMapUnmanaged(usize, []const u8) = .empty,

    pub const ImageDef = struct {
        name: [64]u8,
        len: usize,
        bytes: []const u8,
        px: [2]u32,
        handle: u32,
    };

    pub const ImageUse = struct { def: u32, image: u32, reactor: u32 };

    /// The images of an export to `outpath`. `dxf_capture` turns them off.
    pub fn open(io: Io, outpath: []const u8, extent_run: bool) Images {
        var im = Images{ .io = io };
        if (dxf_read.dxf_capture != null) return im;
        if (Dir.cwd().statFile(io, outpath, .{})) |st| {
            if (st.kind != .file) return im;
        } else |err| if (err != error.FileNotFound) return im;
        if (!extent_run) {
            if (std.fs.path.dirname(outpath)) |parent| {
                im.dir = Dir.cwd().openDir(io, parent, .{}) catch return im;
                im.own_dir = true;
            } else im.dir = Dir.cwd();
        }
        im.on = true;
        return im;
    }

    pub fn deinit(im: *Images, gpa: Allocator) void {
        if (im.own_dir) im.dir.?.close(im.io);
        im.defs.deinit(gpa);
        im.uses.deinit(gpa);
        im.why.deinit(gpa);
    }

    /// The index in `defs` of the raster `bytes`, added on first use. Its file is `stem`.jpg
    /// or .png in `dir`, created exclusively, with each character other than a letter, a
    /// digit, `-`, `_` or a space made `_`. With no `stem`, or one too long for the name,
    /// it is `Bitmap<crc32 of bytes>`. A file of that name that holds the same bytes is used
    /// as it is. Returns the decline reason when the export is off, when the file holds
    /// other bytes, or when the file cannot be written.
    pub fn def(im: *Images, gpa: Allocator, gen: *HandleGen, bytes: []const u8, format: unsup_nodes.RasterFormat, px: [2]u32, stem: ?[]const u8) !union(enum) { def: u32, declined: []const u8 } {
        if (!im.on) return .{ .declined = "raster_file_off: the DXF goes to a stream or a device" };
        var d = ImageDef{ .name = undefined, .len = 0, .bytes = bytes, .px = px, .handle = 0 };
        const ext = if (format == .png) "png" else "jpg";
        // One `_` per character, not per byte: a UTF-8 name gives the name its ASCII reading gave.
        var chars: usize = 0;
        if (stem) |st| for (st) |sc| {
            if (sc & 0xC0 != 0x80) chars += 1;
        };
        d.len = if (stem) |st| if (chars > 0 and chars + 1 + ext.len <= d.name.len) blk: {
            var n: usize = 0;
            for (st) |sc| {
                if (sc & 0xC0 == 0x80) continue;
                d.name[n] = if (std.ascii.isAlphanumeric(sc) or sc == '-' or sc == '_' or sc == ' ') sc else '_';
                n += 1;
            }
            break :blk (std.fmt.bufPrint(d.name[n..], ".{s}", .{ext}) catch unreachable).len + n;
        } else 0 else 0;
        if (d.len == 0) d.len = (std.fmt.bufPrint(&d.name, "Bitmap{d}.{s}", .{ std.hash.Crc32.hash(bytes), ext }) catch unreachable).len;
        const name = d.name[0..d.len];
        for (im.defs.items, 0..) |*e, i| if (std.mem.eql(u8, e.name[0..e.len], name)) {
            if (!std.mem.eql(u8, e.bytes, bytes)) return .{ .declined = "raster_file_differs: two rasters of one name" };
            return .{ .def = @intCast(i) };
        };
        if (im.dir) |dir| {
            if (dir.createFile(im.io, name, .{ .exclusive = true })) |file| {
                const ok = if (file.writeStreamingAll(im.io, bytes)) true else |_| false;
                file.close(im.io);
                if (!ok) {
                    dir.deleteFile(im.io, name) catch {};
                    return .{ .declined = "raster_file_error: the raster file write failed" };
                }
            } else |err| switch (err) {
                error.PathAlreadyExists => {
                    const got = dir.readFileAlloc(im.io, name, gpa, .limited(bytes.len + 1)) catch |e| switch (e) {
                        error.OutOfMemory => return e,
                        error.StreamTooLong => return .{ .declined = "raster_file_differs: a file of that name holds other bytes" },
                        else => return .{ .declined = "raster_file_error: the raster file read failed" },
                    };
                    defer gpa.free(got);
                    if (!std.mem.eql(u8, got, bytes)) return .{ .declined = "raster_file_differs: a file of that name holds other bytes" };
                },
                else => return .{ .declined = "raster_file_error: the raster file create failed" },
            }
        }
        d.handle = gen.take();
        try im.defs.append(gpa, d);
        return .{ .def = @intCast(im.defs.items.len - 1) };
    }

    /// The image dictionary, the raster variables, the IMAGEDEFs and their reactors, in the
    /// fields of the annotation.bitmap references.
    pub fn writeObjects(im: *const Images, w: anytype) !void {
        try w.print("0\nDICTIONARY\n5\n{X}\n102\n{{ACAD_REACTORS\n330\n{X}\n102\n}}\n330\n{X}\n100\nAcDbDictionary\n281\n1\n", .{ H_IMAGE_DICT, H_ROOT, H_ROOT });
        for (im.defs.items) |d| try w.print("3\n{s}\n350\n{X}\n", .{ std.fs.path.stem(d.name[0..d.len]), d.handle });
        try w.print("0\nRASTERVARIABLES\n5\n{X}\n102\n{{ACAD_REACTORS\n330\n{X}\n102\n}}\n330\n{X}\n" ++
            "100\nAcDbRasterVariables\n90\n0\n70\n0\n71\n1\n72\n1\n", .{ H_IMAGE_VARS, H_ROOT, H_ROOT });
        for (im.defs.items, 0..) |d, i| {
            try w.print("0\nIMAGEDEF\n5\n{X}\n102\n{{ACAD_REACTORS\n330\n{X}\n", .{ d.handle, H_IMAGE_DICT });
            for (im.uses.items) |u| if (u.def == i) try w.print("330\n{X}\n", .{u.reactor});
            // The references write 1/width in group 21 too, for a 23 × 17 image.
            const unit = 1.0 / @as(f64, @floatFromInt(d.px[0]));
            try w.print("102\n}}\n330\n{X}\n100\nAcDbRasterImageDef\n90\n0\n1\n{s}\n10\n{d:.1}\n20\n{d:.1}\n11\n{d}\n21\n{d}\n280\n1\n281\n0\n", .{
                H_IMAGE_DICT, d.name[0..d.len], @as(f64, @floatFromInt(d.px[0])), @as(f64, @floatFromInt(d.px[1])), unit, unit,
            });
        }
        for (im.uses.items) |u| try w.print("0\nIMAGEDEF_REACTOR\n5\n{X}\n330\n{X}\n100\nAcDbRasterImageDefReactor\n90\n2\n330\n{X}\n", .{ u.reactor, u.image, u.image });
    }
};

/// One IMAGE of `px` pixels. `p` is the lower-left corner of the image, `u` one pixel along a
/// row and `v` one pixel up a column. With no `clip` the clip is the whole image, as in
/// annotation.bitmap.asym. A `clip` is a closed polygon in pixels, as in
/// annotation.bitmap.rotated_cropped.
pub fn emitImage(w: anytype, layer: []const u8, owner: u32, use: Images.ImageUse, def: u32, p: [3]f64, u: [2]f64, v: [2]f64, px: [2]u32, clip: ?[]const [2]f64) !void {
    const pw: f64 = @floatFromInt(px[0]);
    const ph: f64 = @floatFromInt(px[1]);
    try w.print("0\nIMAGE\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\n{s}\n440\n33554687\n100\nAcDbRasterImage\n90\n0\n" ++
        "10\n{d:.6}\n20\n{d:.6}\n30\n{d:.6}\n11\n{d}\n21\n{d}\n31\n0.0\n12\n{d}\n22\n{d}\n32\n0.0\n13\n{d:.1}\n23\n{d:.1}\n" ++
        "340\n{X}\n70\n7\n280\n{d}\n281\n50\n282\n50\n283\n0\n360\n{X}\n", .{
        use.image, owner, layer, p[0], p[1], p[2], u[0], u[1], v[0], v[1], pw, ph, def, @intFromBool(clip != null), use.reactor,
    });
    if (clip) |c| {
        try w.print("71\n2\n91\n{d}\n", .{c.len});
        for (c) |q| try w.print("14\n{d}\n24\n{d}\n", .{ q[0], q[1] });
    } else try w.print("71\n1\n91\n2\n14\n-0.5\n24\n-0.5\n14\n{d:.1}\n24\n{d:.1}\n", .{ pw - 0.5, ph - 0.5 });
    try w.writeAll("290\n0\n");
}

/// The vertices of the crop circle of a td14, in its outline and in its IMAGE clip.
pub const crop_points = 64;

/// The crop of the td14 at tree index `paint`. It is the td11 group after the td76 `niap`
/// record that follows the td14. The group holds one td6 full circle, in the image's own
/// (u, v), and td76 records. annotation.bitmap.rotated_cropped holds such a crop. Null for
/// every other crop.
pub fn cropCircle(stream: []const u8, tree: *const Tree, paint: u32) ?struct { group: u32, arc: Arc } {
    const rec = tree.next_sibling[paint];
    if (!niapRecord(stream, tree, rec)) return null;
    const g = tree.next_sibling[rec];
    if (g == Tree.no_node or tree.td[g] != 11) return null;
    var arc: ?Arc = null;
    var it = tree.children(g);
    while (it.next_()) |j| switch (tree.td[j]) {
        0, 76 => {},
        6 => {
            if (arc != null) return null;
            const o = tree.off[j];
            const a = arcGeom(stream, o, std.mem.readInt(u32, stream[o..][0..4], .little), 1) orelse return null;
            if (!a.full) return null;
            arc = a;
        },
        else => return null,
    };
    return .{ .group = g, .arc = arc orelse return null };
}

/// Vertex `i` of the crop circle `a` in (u, v), clockwise from local angle 0, as the outline
/// and the clip of annotation.bitmap.rotated_cropped run.
pub fn cropPoint(a: Arc, i: usize) [2]f64 {
    const t = -std.math.degreesToRadians(@as(f64, @floatFromInt(i)) * 360.0 / crop_points);
    return .{ a.cx + a.r * @cos(t), a.cy + a.r * @sin(t) };
}

/// Whether tree node `i` is a td76 `niap` record.
fn niapRecord(stream: []const u8, tree: *const Tree, i: u32) bool {
    if (i == Tree.no_node or tree.td[i] != 76) return false;
    const o = tree.off[i];
    return o + 90 <= stream.len and std.mem.eql(u8, stream[o + 80 ..][0..4], "TDMD") and std.mem.eql(u8, stream[o + 86 ..][0..4], "niap");
}

/// The IMAGE clip of the td14 at tree index `paint` whose crop is a box: its 4 corners in
/// pixels, from the corner of least column and row along the row first, and the first again,
/// as Vectorworks clips the cropped images of a sheet and its title block. The crop is a td11
/// group next to the td14 and its td76 `niap` record, in either order. The group holds one
/// td3 box, in the image's own (u, v) as the circle of `cropCircle`, beside td76 and td101
/// records. Null for every other crop and for a box turned in the image.
pub fn cropBox(stream: []const u8, tree: *const Tree, paint: u32, pl: unsup_nodes.PaintPlacement, px: [2]u32) ?[5][2]f64 {
    const a = tree.next_sibling[paint];
    if (a == Tree.no_node) return null;
    const g = if (niapRecord(stream, tree, a)) tree.next_sibling[a] else if (tree.td[a] == 11 and niapRecord(stream, tree, tree.next_sibling[a])) a else return null;
    if (g == Tree.no_node or tree.td[g] != 11) return null;
    var box: ?[4]Pt = null;
    var it = tree.children(g);
    while (it.next_()) |j| switch (tree.td[j]) {
        0, 76, 101 => {},
        3 => {
            if (box != null or tree.off[j] + 188 > stream.len) return null;
            var q: [4]Pt = undefined;
            if (!boxCorners(stream, tree.off[j], 1, &q)) return null;
            box = q;
        },
        else => return null,
    };
    const q = box orelse return null;
    var lo = [2]f64{ std.math.inf(f64), std.math.inf(f64) };
    var hi = [2]f64{ -std.math.inf(f64), -std.math.inf(f64) };
    for (q) |c| {
        const p = cropPixel(pl, px, .{ c.x, c.y });
        if (!std.math.isFinite(p[0]) or !std.math.isFinite(p[1])) return null;
        lo = .{ @min(lo[0], p[0]), @min(lo[1], p[1]) };
        hi = .{ @max(hi[0], p[0]), @max(hi[1], p[1]) };
    }
    // A box along the image axes has every corner on its pixel bounds.
    const tol = 1e-6 * @max(hi[0] - lo[0], hi[1] - lo[1]);
    for (q) |c| {
        const p = cropPixel(pl, px, .{ c.x, c.y });
        if (@min(@abs(p[0] - lo[0]), @abs(p[0] - hi[0])) > tol or @min(@abs(p[1] - lo[1]), @abs(p[1] - hi[1])) > tol) return null;
    }
    return .{ lo, .{ hi[0], lo[1] }, hi, .{ lo[0], hi[1] }, lo };
}

/// The image point `q` in (u, v) as a clip point of an image of `px` pixels. Pixel centres
/// count from 0 at the left and from 0 at the bottom row.
pub fn cropPixel(pl: unsup_nodes.PaintPlacement, px: [2]u32, q: [2]f64) [2]f64 {
    const pw: f64 = @floatFromInt(px[0]);
    const ph: f64 = @floatFromInt(px[1]);
    return .{ q[0] * pw / pl.width - 0.5, ph - 0.5 - (q[1] + pl.height) * ph / pl.height };
}

test "cropPoint and cropPixel: the first outline vertex and clip point of annotation.bitmap.rotated_cropped" {
    const c = 0.8660254037844387;
    const s = 0.49999999999999994;
    const pl = unsup_nodes.PaintPlacement{ .rot = .{ c, s, 0, -s, c, 0, 0, 0, 1 }, .origin = .{ -237.82161452774233, 19.107788782755527 }, .width = 405.69444444444446, .height = 299.8611111111111, .rect_dev = 0, .rect_inside = true };
    const a = Arc{ .cx = 12.5, .cy = -7.25, .r = 2.75, .start = 0, .end = 0, .full = true };
    const q = cropPoint(a, 0);
    const g = pl.toWorld(q[0], q[1]);
    try std.testing.expectApproxEqAbs(-220.9897271200296, g[0], 1e-9);
    try std.testing.expectApproxEqAbs(20.45410460531835, g[1], 1e-9);
    const p = cropPixel(pl, .{ 23, 17 }, q);
    try std.testing.expectApproxEqAbs(0.3645669291338596, p[0], 1e-9);
    try std.testing.expectApproxEqAbs(-0.0889763779527533, p[1], 1e-9);
    const q1 = cropPoint(a, 1);
    try std.testing.expect(q1[1] < q[1]);
}

/// A td14, its td76 `niap` record and its crop group with one td3 box from (u, v) `lo`
/// along the direction `d` for `l` by `l2`, the group before the record when
/// `group_first`. The tree index of the td14 is `c.tree.by_off.get(paint)`.
fn testCropStream(c: *TestCensus, group_first: bool, lo: [2]f64, d: [2]f64, l: [2]f64) !usize {
    _ = try c.layer(1, 1);
    const paint = try c.s.node(256, 14);
    var i: usize = 0;
    while (i < 2) : (i += 1) {
        if ((i == 0) != group_first) {
            const rec = try c.s.node(96, 76);
            @memcpy(c.s.buf.items[rec + 80 ..][0..4], "TDMD");
            @memcpy(c.s.buf.items[rec + 86 ..][0..4], "niap");
        } else {
            _ = try c.s.node(256, 11);
            const b = try c.s.node(188, 3);
            const hi = [2]f64{ lo[0] + l[0] * d[0] - l[1] * d[1], lo[1] + l[0] * d[1] + l[1] * d[0] };
            for ([_]f64{ @max(lo[1], hi[1]), @min(lo[0], hi[0]), @min(lo[1], hi[1]), @max(lo[0], hi[0]), lo[1], lo[0], d[1], d[0], l[0], l[1] }, [_]usize{ 104, 112, 120, 128, 140, 148, 156, 164, 172, 180 }) |v, at| c.s.put(b + at, v);
            try c.s.end();
        }
    }
    try c.finish(16, &.{});
    return paint;
}

test "cropBox: a box crop in either order beside its niap record is a 5-point pixel clip from its least column and row, and a turned box is none" {
    const pl = unsup_nodes.PaintPlacement{ .rot = .{ 1, 0, 0, 0, 1, 0, 0, 0, 1 }, .origin = .{ -237.82161452774233, 19.107788782755527 }, .width = 405.69444444444446, .height = 299.8611111111111, .rect_dev = 0, .rect_inside = true };
    const px = [2]u32{ 23, 17 };
    const a0 = cropPixel(pl, px, .{ 40, -250 });
    const a1 = cropPixel(pl, px, .{ 340, -100 });
    const want = [5][2]f64{ .{ a0[0], a1[1] }, .{ a1[0], a1[1] }, .{ a1[0], a0[1] }, .{ a0[0], a0[1] }, .{ a0[0], a1[1] } };
    for ([_]bool{ false, true }) |group_first| {
        var c = TestCensus.init();
        defer c.deinit();
        const paint = try testCropStream(&c, group_first, .{ 40, -250 }, .{ 1, 0 }, .{ 300, 150 });
        const clip = cropBox(c.s.buf.items, &c.tree, c.tree.by_off.get(paint).?, pl, px) orelse return error.TestUnexpectedResult;
        for (want, clip) |p, q| {
            try std.testing.expectApproxEqAbs(p[0], q[0], 1e-9);
            try std.testing.expectApproxEqAbs(p[1], q[1], 1e-9);
        }
    }
    var c = TestCensus.init();
    defer c.deinit();
    const paint = try testCropStream(&c, false, .{ 40, -250 }, .{ std.math.sqrt1_2, std.math.sqrt1_2 }, .{ 100, 100 });
    try std.testing.expect(cropBox(c.s.buf.items, &c.tree, c.tree.by_off.get(paint).?, pl, px) == null);
}

test "Images.def: a raster file is created once, reused with equal bytes, and declined with other bytes" {
    const gpa = std.testing.allocator;
    const io = std.testing.io;
    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();
    var gen = HandleGen{};
    var im = Images{ .io = io, .on = true, .dir = tmp.dir };
    defer im.deinit(gpa);
    try std.testing.expectEqual(@as(u32, 0), (try im.def(gpa, &gen, "abc", .jpeg, .{ 23, 17 }, null)).def);
    try std.testing.expectEqual(@as(u32, 0), (try im.def(gpa, &gen, "abc", .jpeg, .{ 23, 17 }, null)).def);
    var name: [32]u8 = undefined;
    const jpg = try std.fmt.bufPrint(&name, "Bitmap{d}.jpg", .{std.hash.Crc32.hash("abc")});
    const got = try tmp.dir.readFileAlloc(io, jpg, gpa, .unlimited);
    defer gpa.free(got);
    try std.testing.expectEqualStrings("abc", got);
    try std.testing.expectEqual(@as(usize, 1), im.defs.items.len);

    var again = Images{ .io = io, .on = true, .dir = tmp.dir };
    defer again.deinit(gpa);
    try std.testing.expectEqual(@as(u32, 0), (try again.def(gpa, &gen, "abc", .jpeg, .{ 23, 17 }, null)).def);
    var png_buf: [32]u8 = undefined;
    const png = try std.fmt.bufPrint(&png_buf, "Bitmap{d}.png", .{std.hash.Crc32.hash("xyz")});
    try tmp.dir.writeFile(io, .{ .sub_path = png, .data = "other" });
    try std.testing.expect((try again.def(gpa, &gen, "xyz", .png, .{ 1, 1 }, null)) == .declined);
    const kept = try tmp.dir.readFileAlloc(io, png, gpa, .unlimited);
    defer gpa.free(kept);
    try std.testing.expectEqualStrings("other", kept);

    var off = Images{ .io = io };
    defer off.deinit(gpa);
    try std.testing.expect((try off.def(gpa, &gen, "abc", .jpeg, .{ 23, 17 }, null)) == .declined);
    var dry = Images{ .io = io, .on = true };
    defer dry.deinit(gpa);
    try std.testing.expectEqual(@as(u32, 0), (try dry.def(gpa, &gen, "new", .png, .{ 1, 1 }, null)).def);
}

test "Images.def: a UTF-8 name takes one _ per character, as its ASCII reading did" {
    const gpa = std.testing.allocator;
    const io = std.testing.io;
    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();
    var gen = HandleGen{};
    var im = Images{ .io = io, .on = true, .dir = tmp.dir };
    defer im.deinit(gpa);
    _ = try im.def(gpa, &gen, "abc", .png, .{ 1, 1 }, "M\u{F6}bel \u{8A2D}");
    _ = try im.def(gpa, &gen, "def", .png, .{ 1, 1 }, "M?bel ?");
    try std.testing.expectEqualStrings("M_bel _.png", im.defs.items[0].name[0..im.defs.items[0].len]);
    try std.testing.expectEqual(@as(usize, 1), im.defs.items.len);
    // 59 two-byte characters (118 bytes) fit as 59 underscores: the characters decide, not the bytes.
    var long = Images{ .io = io, .on = true, .dir = tmp.dir };
    defer long.deinit(gpa);
    _ = try long.def(gpa, &gen, "ghi", .png, .{ 1, 1 }, "\u{E9}" ** 59);
    try std.testing.expectEqualStrings("_" ** 59 ++ ".png", long.defs.items[0].name[0..long.defs.items[0].len]);
}

test "Images.def: a named raster file takes the name made file-safe, and a long name takes the CRC name" {
    const gpa = std.testing.allocator;
    const io = std.testing.io;
    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();
    var gen = HandleGen{};
    var im = Images{ .io = io, .on = true, .dir = tmp.dir };
    defer im.deinit(gpa);
    _ = try im.def(gpa, &gen, "abc", .jpeg, .{ 23, 17 }, "Rosetta-Image");
    _ = try im.def(gpa, &gen, "def", .png, .{ 1, 1 }, "a/b:c.d");
    _ = try im.def(gpa, &gen, "ghi", .jpeg, .{ 1, 1 }, "x" ** 61);
    var crc: [32]u8 = undefined;
    for ([_][]const u8{ "Rosetta-Image.jpg", "a_b_c_d.png", try std.fmt.bufPrint(&crc, "Bitmap{d}.jpg", .{std.hash.Crc32.hash("ghi")}) }, im.defs.items) |want, d| {
        try std.testing.expectEqualStrings(want, d.name[0..d.len]);
        const got = try tmp.dir.readFileAlloc(io, want, gpa, .unlimited);
        gpa.free(got);
    }
}

test "emitImage and Images.writeObjects: the IMAGE, IMAGEDEF and reactor fields of annotation.bitmap.asym" {
    const gpa = std.testing.allocator;
    var im = Images{ .io = std.testing.io, .on = true };
    defer im.deinit(gpa);
    var gen = HandleGen{};
    const di = (try im.def(gpa, &gen, "abc", .jpeg, .{ 23, 17 }, null)).def;
    const use = Images.ImageUse{ .def = di, .image = 0x66, .reactor = 0x67 };
    try im.uses.append(gpa, use);
    var out: std.Io.Writer.Allocating = .init(gpa);
    defer out.deinit();
    const s = 405.69444444444446 / 23.0;
    try emitImage(&out.writer, "None", H_BR_MODEL, use, im.defs.items[di].handle, .{ -191.1059829059829, -159.12378917378913, 0 }, .{ s, 0 }, .{ 0, 299.8611111111111 / 17.0 }, .{ 23, 17 }, null);
    try im.writeObjects(&out.writer);
    const t = out.written();
    try std.testing.expect(std.mem.indexOf(u8, t, "0\nIMAGE\n5\n66\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, t, "\n10\n-191.105983\n20\n-159.123789\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, t, "\n13\n23.0\n23\n17.0\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, t, "\n280\n0\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, t, "\n71\n1\n91\n2\n14\n-0.5\n24\n-0.5\n14\n22.5\n24\n16.5\n290\n0\n") != null);
    var clipped: std.Io.Writer.Allocating = .init(gpa);
    defer clipped.deinit();
    try emitImage(&clipped.writer, "None", H_BR_MODEL, use, im.defs.items[di].handle, .{ 0, 0, 0 }, .{ s, 0 }, .{ 0, s }, .{ 23, 17 }, &.{ .{ 1, 2 }, .{ 3.5, 4 }, .{ 1, 2 } });
    try std.testing.expect(std.mem.indexOf(u8, clipped.written(), "\n280\n1\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, clipped.written(), "\n71\n2\n91\n3\n14\n1\n24\n2\n14\n3.5\n24\n4\n14\n1\n24\n2\n290\n0\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, t, "\n360\n67\n") != null);
    const name = try std.fmt.allocPrint(gpa, "3\nBitmap{d}\n350\n{X}\n", .{ std.hash.Crc32.hash("abc"), im.defs.items[di].handle });
    defer gpa.free(name);
    try std.testing.expect(std.mem.indexOf(u8, t, name) != null);
    try std.testing.expect(std.mem.indexOf(u8, t, "330\n8\n330\n67\n102\n}\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, t, "0\nIMAGEDEF_REACTOR\n5\n67\n330\n66\n") != null);
}

/// td42: the vertex lattice an extrusion caches. docs/format/3d-geometry.md has the layout.
pub const lattice_node: u8 = 42;

/// One extrusion as a closed prism in drawing units. `v[2c]` is the bottom and `v[2c + 1]`
/// the top of lattice column `c`, placed as `k·(Mᵀ·p + t)`.
pub const Prism = struct {
    v: []const [3]f64,
    cols: usize,
};

/// Why an extrusion was not written as a `3DSOLID`, counted per cause. `readPrism` returns
/// `several_lattices` to its callers, which then run `readMultiPrism`. The causes from
/// `lattice_first` on are `readMultiPrism`'s.
pub const PrismDecline = enum {
    no_lattice,
    several_lattices,
    not_two_rows,
    bad_size,
    not_prism,
    degenerate,
    /// A `42` comes before every profile child.
    lattice_first,
    /// The lattices of one profile do not split into detail levels of equal piece count.
    uneven_levels,
    /// A lattice coordinate is NaN or infinite.
    nonfinite,
    /// A bottom row leaves the plane of the first bottom point by more than 1e-6 mm.
    not_planar,
    /// Two pieces share an edge in the same direction, or the uncancelled edges meet
    /// at a vertex used twice.
    open_region,
    /// Two boundary edges cross, touch or overlap away from a shared vertex.
    crossing_region,
    /// The hole loops do not number the profiles that have no lattice.
    unmatched_holes,
    /// More than `max_multi_lattices` lattices or `max_multi_points` bottom points.
    excessive,
};

/// Read the one `42` lattice under an extrude (td24) and place it.
///
/// Only an owner with exactly one lattice of two rows is taken. `readMultiPrism` reads an
/// owner with several. The owner's
/// matrix at `+204` is applied as `Mᵀ`. Applied as `M` it turns the profile the other way,
/// and 8 of 18 extents measured miss by 0.77 to 2.25 m. The translation is at `+276`.
pub fn readPrism(gpa: Allocator, stream: []const u8, tree: *const Tree, off: usize, k: f64, why: *PrismDecline) !?Prism {
    const idx = tree.by_off.get(off) orelse {
        why.* = .no_lattice;
        return null;
    };
    var lat: ?usize = null;
    var children = tree.children(idx);
    while (children.next_()) |ci| {
        if (tree.td[ci] != lattice_node) continue;
        if (lat != null) {
            why.* = .several_lattices;
            return null;
        }
        lat = tree.off[ci];
    }
    const lo = lat orelse {
        why.* = .no_lattice;
        return null;
    };
    return prismFromLattice(gpa, stream, off, lo, k, why);
}

/// Place the `42` lattice at `lo` by the extrude (td24) at `off`. See `readPrism`.
pub fn prismFromLattice(gpa: Allocator, stream: []const u8, off: usize, lo: usize, k: f64, why: *PrismDecline) !?Prism {
    if (lo + 114 > stream.len or off + 300 > stream.len) {
        why.* = .bad_size;
        return null;
    }
    const size = std.mem.readInt(u32, stream[lo..][0..4], .little);
    const cols: usize = std.mem.readInt(u16, stream[lo + 108 ..][0..2], .little);
    const rows: usize = std.mem.readInt(u16, stream[lo + 110 ..][0..2], .little);
    const n: usize = std.mem.readInt(u16, stream[lo + 112 ..][0..2], .little);
    if (rows != 2) {
        why.* = .not_two_rows;
        return null;
    }
    if (n != cols * rows or size != 114 + 24 * n or lo + size > stream.len) {
        why.* = .bad_size;
        return null;
    }
    var m: [9]f64 = undefined;
    for (&m, 0..) |*x, i| x.* = coord(stream, off + 204 + 8 * i);
    const t = [3]f64{ coord(stream, off + 276), coord(stream, off + 284), coord(stream, off + 292) };
    // Consecutive coincident columns would give a zero-length ACIS edge, and a closing
    // column equal to the first would give a zero-width side face. Both are dropped.
    const v = try gpa.alloc([3]f64, n);
    errdefer gpa.free(v);
    var kept: usize = 0;
    for (0..cols) |c| {
        var pair: [2][3]f64 = undefined;
        for (0..2) |r| {
            const p = lo + 114 + 24 * (c * rows + r);
            const q = [3]f64{ coord(stream, p), coord(stream, p + 8), coord(stream, p + 16) };
            for (0..3) |i| pair[r][i] = k * (m[i] * q[0] + m[3 + i] * q[1] + m[6 + i] * q[2] + t[i]);
        }
        if (kept > 0 and dist3(pair[0], v[2 * (kept - 1)]) < 1e-9) continue;
        v[2 * kept] = pair[0];
        v[2 * kept + 1] = pair[1];
        kept += 1;
    }
    if (kept > 1 and dist3(v[0], v[2 * (kept - 1)]) < 1e-9) kept -= 1;
    if (kept < 3) {
        gpa.free(v);
        why.* = .degenerate;
        return null;
    }
    // A prism's top row is its bottom row moved by one vector. A lattice that is not
    // would need non-planar side faces, which this writer does not make.
    const d = sub3(v[1], v[0]);
    for (0..kept) |c| {
        if (dist3(sub3(v[2 * c + 1], v[2 * c]), d) > 1e-6 * @max(1.0, len3(d))) {
            gpa.free(v);
            why.* = .not_prism;
            return null;
        }
    }
    if (len3(d) < 1e-9) {
        gpa.free(v);
        why.* = .degenerate;
        return null;
    }
    // The callers free `v`, so it is returned at the length it is allocated at.
    return .{ .v = if (2 * kept == n) v else try gpa.realloc(v, 2 * kept), .cols = kept };
}

/// The faces of the ring meshes stored under the sweep (td34) at `off`, for a sweep with no
/// CSG result. Each `42` lattice with more than two rows is one mesh: a column is a vertex of
/// the profile and a row is one turn, with point (c, r) at `lo + 114 + 24 (c · rows + r)` as in
/// `prismFromLattice`. A cell joins columns c, c + 1 and rows r, r + 1. The last column joins
/// the first only when the profile (td21) before the lattice is closed (`polylineClosed`).
/// The points are placed by the owner's matrix at `+204` as `Mᵀ` and its translation at `+276`,
/// scaled by `k`, as `prismFromLattice` places them. A cell with 3 distinct corners repeats its
/// third as its fourth; a cell with fewer has no area and is left out. Vectorworks writes the
/// cells of plugin.combined.02's rivet as 3DFACEs on the same 649 points. Null when the owner has
/// no such lattice or a lattice's size does not hold.
pub fn sweepLatticeCells(gpa: Allocator, stream: []const u8, tree: *const Tree, off: usize, k: f64) !?[][4][3]f64 {
    const idx = tree.by_off.get(off) orelse return null;
    if (off + 300 > stream.len) return null;
    var m: [9]f64 = undefined;
    for (&m, 0..) |*x, i| x.* = coord(stream, off + 204 + 8 * i);
    const t = [3]f64{ coord(stream, off + 276), coord(stream, off + 284), coord(stream, off + 292) };
    var cells: std.ArrayList([4][3]f64) = .empty;
    errdefer cells.deinit(gpa);
    var closed = false;
    var children = tree.children(idx);
    while (children.next_()) |ci| {
        const lo = tree.off[ci];
        if (tree.td[ci] == 21) {
            const size = std.mem.readInt(u32, stream[lo..][0..4], .little);
            closed = size >= 144 + 36 and (size - 144) % 36 == 0 and polylineClosed(stream, lo, (size - 144) / 36);
            continue;
        }
        if (tree.td[ci] != lattice_node or lo + 114 > stream.len) continue;
        const size = std.mem.readInt(u32, stream[lo..][0..4], .little);
        const cols: usize = std.mem.readInt(u16, stream[lo + 108 ..][0..2], .little);
        const rows: usize = std.mem.readInt(u16, stream[lo + 110 ..][0..2], .little);
        const n: usize = std.mem.readInt(u16, stream[lo + 112 ..][0..2], .little);
        if (rows <= 2) continue;
        if (cols < 2 or n != cols * rows or size != 114 + 24 * n or lo + size > stream.len) {
            cells.deinit(gpa);
            return null;
        }
        const pts = try gpa.alloc([3]f64, n);
        defer gpa.free(pts);
        for (pts, 0..) |*o, j| {
            const p = lo + 114 + 24 * j;
            const q = [3]f64{ coord(stream, p), coord(stream, p + 8), coord(stream, p + 16) };
            for (0..3) |i| o[i] = k * (m[i] * q[0] + m[3 + i] * q[1] + m[6 + i] * q[2] + t[i]);
        }
        const bands = if (closed) cols else cols - 1;
        for (0..bands) |c| for (0..rows - 1) |r| {
            const c1 = (c + 1) % cols;
            const q = [4][3]f64{ pts[c * rows + r], pts[c1 * rows + r], pts[c1 * rows + r + 1], pts[c * rows + r + 1] };
            var d: [4][3]f64 = undefined;
            var nd: usize = 0;
            for (q) |p| {
                if (nd > 0 and dist3(p, d[nd - 1]) < 1e-9) continue;
                d[nd] = p;
                nd += 1;
            }
            if (nd > 1 and dist3(d[0], d[nd - 1]) < 1e-9) nd -= 1;
            if (nd < 3) continue;
            if (nd == 3) d[3] = d[2];
            try cells.append(gpa, d);
        };
    }
    if (cells.items.len == 0) {
        cells.deinit(gpa);
        return null;
    }
    return try cells.toOwnedSlice(gpa);
}

/// What `extrudeSab` makes of an extrusion: one body per shell, nothing to gain, or the reason
/// it declines.
const ExtrudeSab = union(enum) {
    /// Every profile side is straight, so the plane faces of `prismFaces` are exact already.
    straight,
    bodies: struct { bodies: []const SabBody, off: f64 },
    declined: []const u8,
};

/// The most a shell point may lie off the profile, in stream units. An extrusion with
/// radius-11 slot ends has cached points 0.0033 off them.
const extrude_lattice_tol = 1e-2;

/// The extrusion `off` as bodies with exact curved sides, placed as `readPrism` places its
/// lattices. Its profiles are its polyline, polygon, circle and oval children, in the frame
/// of the lattices at the z of their bottom row. `polylineArcs` turns radius and arc vertices
/// into bulges, and `bezierLoop` turns bezier vertices into quadratics. A side over a bulge is
/// a rational quadratic spline in u and linear in v. Its u at the knots is the angle from the
/// arc's start, and v is the distance along the extrusion. A side over a quadratic is the same
/// with weights 1, and its u runs to the length of its control polygon. Every other side and
/// the caps are planes.
///
/// A profile inside an odd count of others is a hole of the smallest one around it. Each other
/// profile is the outer loop of one body, as `readMultiPrism` makes one shell of it.
///
/// The lattices are detail levels of the profiles, and every column must rise by the same
/// vector. `vs` holds the points of the shells the default export writes, from the finest
/// level. Each must lie within `extrude_lattice_tol` of a profile at the bottom or the top, and
/// each profile vertex on one of them. A coarser level may cut a hole along a chord, so its
/// points can lie off the profile. `bodies.off` is the largest distance, in stream units.
pub fn extrudeSab(a: Allocator, stream: []const u8, tree: *const Tree, off: usize, k: f64, vs: []const []const [3]f64) !ExtrudeSab {
    const idx = tree.by_off.get(off) orelse return .{ .declined = "no_lattice" };
    if (off + 300 > stream.len) return .{ .declined = "bad_size" };
    var profiles = std.ArrayList(struct { off: usize, td: u8 }).empty;
    var lats = std.ArrayList(usize).empty;
    var it = tree.children(idx);
    while (it.next_()) |ci| {
        if (tree.td[ci] == lattice_node) try lats.append(a, tree.off[ci]);
        if (isProfileNode(tree.td[ci])) try profiles.append(a, .{ .off = tree.off[ci], .td = tree.td[ci] });
    }
    var curved = false;
    var other: ?u8 = null;
    for (profiles.items) |pr| switch (pr.td) {
        21 => {
            const o = pr.off;
            const size: usize = std.mem.readInt(u32, stream[o..][0..4], .little);
            if (size < 144 + 72 or (size - 144) % 36 != 0 or o + size > stream.len) return .{ .declined = "profile_size" };
            const n = (size - 144) / 36;
            if (n > max_verts) return .{ .declined = "profile_size" };
            for (0..n) |i| switch (vertexByte(stream, o, i, 17)) {
                vt_corner => {},
                vt_radius, vt_arc, vt_bezier => curved = true,
                vt_cubic => return .{ .declined = "cubic_vertex" },
                else => return .{ .declined = "vertex_type" },
            };
        },
        4, 6 => curved = true,
        5 => {},
        else => other = pr.td,
    };
    if (!curved) return .straight;
    if (other) |td| return .{ .declined = try std.fmt.allocPrint(a, "profile_td{d}", .{td}) };

    const loops = try a.alloc([]ProfilePt, profiles.items.len);
    for (profiles.items, loops) |pr, *lp| {
        const o = pr.off;
        const size: usize = std.mem.readInt(u32, stream[o..][0..4], .little);
        const n = if (size >= 144) (size - 144) / 36 else 0;
        var room: []ProfilePt = undefined;
        var kept: usize = 0;
        if (pr.td == 6) {
            const arc = arcGeom(stream, o, size, 1) orelse return .{ .declined = "arc_size" };
            if (!arc.full) return .{ .declined = "arc_profile" };
            // A circle is two half circles counterclockwise.
            room = try a.dupe(ProfilePt, &.{ .{ .x = arc.cx + arc.r, .y = arc.cy, .bulge = 1 }, .{ .x = arc.cx - arc.r, .y = arc.cy, .bulge = 1 } });
            kept = 2;
        } else if (pr.td == 4) {
            const ov = (if (size == 188) ovalGeom(stream, o, 1) else null) orelse return .{ .declined = "oval_size" };
            if (ov.circle()) {
                const p0 = ov.at(0);
                const p1 = ov.at(std.math.pi);
                const turn: f64 = if (ov.a.x * ov.b.y - ov.a.y * ov.b.x > 0) 1 else -1;
                room = try a.dupe(ProfilePt, &.{ .{ .x = p0.x, .y = p0.y, .bulge = turn }, .{ .x = p1.x, .y = p1.y, .bulge = turn } });
                kept = 2;
            } else {
                // An ellipse is four quarters. Each is a rational quadratic over the corner of the
                // parallelogram its half axes span, with weight cos 45°.
                room = try a.alloc(ProfilePt, 4);
                for (room, 0..) |*q, j| {
                    const t = std.math.pi / 2.0 * @as(f64, @floatFromInt(j));
                    const p0 = ov.at(t);
                    const p1 = ov.at(t + std.math.pi / 2.0);
                    q.* = .{ .x = p0.x, .y = p0.y, .ctrl = .{ p0.x + p1.x - ov.c.x, p0.y + p1.y - ov.c.y }, .w = std.math.sqrt1_2 };
                }
                kept = 4;
            }
        } else if (pr.td == 5) {
            if (size < 144 + 48 or (size - 144) % 16 != 0 or o + size > stream.len or (size - 144) / 16 > max_verts) return .{ .declined = "profile_size" };
            if (stream[o + 141] & 1 == 0) return .{ .declined = "open_profile" };
            kept = (size - 144) / 16;
            room = try a.alloc(ProfilePt, kept);
            for (room, 0..) |*p, i| p.* = .{ .x = coord(stream, o + 144 + 16 * i + 8), .y = coord(stream, o + 144 + 16 * i) };
        } else if (!polylineClosed(stream, o, n)) {
            return .{ .declined = "open_profile" };
        } else if (for (0..n) |i| {
            if (vertexByte(stream, o, i, 17) == vt_bezier) break true;
        } else false) {
            room = bezierLoop(a, stream, o, n) catch |err| switch (err) {
                error.MixedBezier => return .{ .declined = "bezier_mixed" },
                else => |e| return e,
            };
            kept = room.len;
        } else {
            const pts = try a.alloc(Pt, 2 * n + 1);
            for (pts[0..n], 0..) |*p, i| p.* = .{ .x = coord(stream, o + 144 + 36 * i + 8), .y = coord(stream, o + 144 + 36 * i) };
            kept = polylineArcs(stream, o, n, 1, pts) orelse return .{ .declined = "radius_vertex" };
            room = try a.alloc(ProfilePt, kept);
            for (room, pts[0..kept]) |*r, p| r.* = .{ .x = p.x, .y = p.y, .bulge = p.bulge };
        }
        // Drop a vertex on the next one. The closing vertex on the first is dropped too.
        var m: usize = 0;
        for (room[0..kept], 0..) |p, i| {
            if (!std.math.isFinite(p.x) or !std.math.isFinite(p.y) or !std.math.isFinite(p.bulge)) return .{ .declined = "nonfinite" };
            if (p.ctrl) |c| if (!std.math.isFinite(c[0]) or !std.math.isFinite(c[1])) return .{ .declined = "nonfinite" };
            const nx = room[(i + 1) % kept];
            if (samePoint(.{ .x = p.x, .y = p.y }, .{ .x = nx.x, .y = nx.y })) {
                if (p.bulge != 0 or p.ctrl != null) return .{ .declined = "zero_arc" };
                continue;
            }
            room[m] = p;
            m += 1;
        }
        if (m < 2) return .{ .declined = "degenerate" };
        lp.* = room[0..m];
    }

    // The lattices rise by one vector. The shell points of the default export, mapped back to
    // the profile frame, lie on the profiles.
    if (lats.items.len == 0) return .{ .declined = "no_lattice" };
    var why: PrismDecline = undefined;
    for (lats.items) |lat| _ = multiLattice(stream, lat, &why) orelse return .{ .declined = @tagName(why) };
    const z0 = latticePoint(stream, lats.items[0], 0, 0)[2];
    const dl = sub3(latticePoint(stream, lats.items[0], 0, 1), latticePoint(stream, lats.items[0], 0, 0));
    for (lats.items) |lat| for (0..multiLattice(stream, lat, &why).?) |c| {
        const q = latticePoint(stream, lat, c, 0);
        if (!finite3(q)) return .{ .declined = "nonfinite" };
        if (dist3(sub3(latticePoint(stream, lat, c, 1), q), dl) > 1e-6 * @max(1.0, len3(dl))) return .{ .declined = "not_prism" };
    };
    var m: [9]f64 = undefined;
    for (&m, 0..) |*x, i| x.* = coord(stream, off + 204 + 8 * i);
    const t = [3]f64{ coord(stream, off + 276), coord(stream, off + 284), coord(stream, off + 292) };
    const place = ExtrudePlace{ .m = m, .t = t, .k = k, .z = z0 };
    var d: [3]f64 = undefined;
    for (0..3) |i| d[i] = k * (m[i] * dl[0] + m[3 + i] * dl[1] + m[6 + i] * dl[2]);
    for (m ++ t ++ d) |x| if (!std.math.isFinite(x)) return .{ .declined = "nonfinite" };
    if (!(len3(d) > 1e-9)) return .{ .declined = "degenerate" };
    const inv = place.inverse() orelse return .{ .declined = "degenerate" };
    var worst: f64 = 0;
    const hit = try a.alloc([]bool, loops.len);
    for (hit, loops) |*h, lp| {
        h.* = try a.alloc(bool, lp.len);
        @memset(h.*, false);
    }
    for (vs) |v| for (v) |p| {
        var q = inv.at(p);
        // A top point moves down by the rise first.
        if (@abs(q[2] - z0 - dl[2]) < @abs(q[2] - z0)) q = sub3(q, dl);
        var near = std.math.inf(f64);
        for (loops, hit) |lp, h| for (lp, 0..) |pp, i| {
            near = @min(near, profileSideDist(pp, lp[(i + 1) % lp.len], .{ q[0], q[1] }));
            if (std.math.hypot(q[0] - pp.x, q[1] - pp.y) <= extrude_lattice_tol) h[i] = true;
        };
        const best = @max(near, @abs(q[2] - z0));
        worst = @max(worst, best);
    };
    if (!(worst <= extrude_lattice_tol)) return .{ .declined = "lattice_off_profile" };
    // The two vertices of a circle are placed here, so they need no shell point.
    for (hit, profiles.items) |h, pr| if (pr.td != 4 and pr.td != 6) for (h) |x| if (!x) return .{ .declined = "vertex_off_lattice" };

    // Nesting, from a point of each profile against the outline of every other.
    const outline = try a.alloc([][2]f64, loops.len);
    for (loops, outline) |lp, *ol| {
        ol.* = try a.alloc([2]f64, 9 * lp.len);
        for (lp, 0..) |p, i| for (0..9) |s| {
            ol.*[9 * i + s] = profileSidePoint(p, lp[(i + 1) % lp.len], @as(f64, @floatFromInt(s)) / 9);
        };
    }
    const parent = try a.alloc(?usize, loops.len);
    const depth = try a.alloc(usize, loops.len);
    for (loops, 0..) |lp, i| {
        const q = arcMid(lp[0], lp[1 % lp.len]);
        depth[i] = 0;
        parent[i] = null;
        var least = std.math.inf(f64);
        for (outline, 0..) |ol, j| {
            if (j == i or !insidePlan(ol, q)) continue;
            depth[i] += 1;
            const area = @abs(planArea2(ol));
            if (area < least) {
                least = area;
                parent[i] = j;
            }
        }
    }
    // Outer loops run counterclockwise seen from where the extrusion points, holes clockwise.
    // Reversed, side i runs from vertex i + 1 to vertex i with the negated bulge.
    var nrm: ?[3]f64 = null;
    for (loops, 0..) |lp, i| {
        var area = [3]f64{ 0, 0, 0 };
        for (lp, 0..) |p, s| {
            const b = lp[(s + 1) % lp.len];
            const mid = arcMid(p, b);
            const pm = place.at(mid[0], mid[1]);
            area = add3(area, add3(cross3(place.at(p.x, p.y), pm), cross3(pm, place.at(b.x, b.y))));
        }
        if (depth[i] % 2 == 0 and nrm == null) nrm = unit3(if (dot3(area, d) < 0) scale3(area, -1) else area);
        if ((dot3(area, d) < 0) == (depth[i] % 2 == 0)) {
            std.mem.reverse(ProfilePt, lp);
            const b0 = lp[0].bulge;
            const c0 = lp[0].ctrl;
            const w0 = lp[0].w;
            for (0..lp.len - 1) |s| {
                lp[s].bulge = -lp[s + 1].bulge;
                lp[s].ctrl = lp[s + 1].ctrl;
                lp[s].w = lp[s + 1].w;
            }
            lp[lp.len - 1].bulge = -b0;
            lp[lp.len - 1].ctrl = c0;
            lp[lp.len - 1].w = w0;
        }
    }
    const up = nrm orelse return .{ .declined = "no_outer_loop" };
    // Vectorworks writes a circle as one side face with one seam edge, its vertex at the top of
    // the circle: solid.extrude.circle has 3 faces, 3 edges and 2 vertices. The seam vertex of a
    // td 6 circle is opposite its start point P1 instead, as in the pin bodies of plugin.combined.02,
    // .06, .08 and .09.
    for (loops, profiles.items) |*lp, pr| {
        if (lp.len != 2 or lp.*[0].ctrl != null or lp.*[1].ctrl != null or @abs(lp.*[0].bulge) != 1 or lp.*[1].bulge != lp.*[0].bulge) continue;
        const c = [2]f64{ (lp.*[0].x + lp.*[1].x) / 2, (lp.*[0].y + lp.*[1].y) / 2 };
        const r = std.math.hypot(lp.*[0].x - c[0], lp.*[0].y - c[1]);
        var seam = [2]f64{ c[0], c[1] + r };
        if (pr.td == 6) {
            const p1 = arcP1(stream, pr.off, std.mem.readInt(u32, stream[pr.off..][0..4], .little));
            const ang = std.math.atan2(p1[1] - c[1], p1[0] - c[0]) + std.math.pi;
            seam = .{ c[0] + r * @cos(ang), c[1] + r * @sin(ang) };
        }
        lp.* = try a.dupe(ProfilePt, &.{.{ .x = seam[0], .y = seam[1], .bulge = lp.*[0].bulge, .centre = c }});
    }
    for (loops) |*lp| lp.* = try joinArcRuns(a, lp.*);
    if (!(dot3(up, d) > 1e-6 * len3(d))) return .{ .declined = "degenerate" };

    var bodies = std.ArrayList(SabBody).empty;
    for (loops, 0..) |_, i| {
        if (depth[i] % 2 != 0) continue;
        var group = std.ArrayList([]const ProfilePt).empty;
        try group.append(a, loops[i]);
        for (loops, 0..) |hole, j| if (depth[j] % 2 == 1 and parent[j] == i) try group.append(a, hole);
        switch (try extrudeBody(a, group.items, place, d, up)) {
            .body => |b| try bodies.append(a, b),
            .declined => |dw| return .{ .declined = dw },
        }
    }
    return .{ .bodies = .{ .bodies = bodies.items, .off = worst } };
}

/// The affine map from the profile frame at height `z` to export units, as `readPrism` places
/// a lattice.
const ExtrudePlace = struct {
    m: [9]f64,
    t: [3]f64,
    k: f64,
    z: f64,

    pub fn at(s: ExtrudePlace, x: f64, y: f64) [3]f64 {
        var r: [3]f64 = undefined;
        for (0..3) |i| r[i] = s.k * (s.m[i] * x + s.m[3 + i] * y + s.m[6 + i] * s.z + s.t[i]);
        return r;
    }

    /// The map from export units back to the profile frame, or null when the frame is flat.
    pub fn inverse(s: ExtrudePlace) ?ExtrudeUnplace {
        // The placed point is k (A q + t) with column j of A = row j of m. The rows of A⁻¹ are
        // the cross products of the columns of A over the determinant.
        const c0 = [3]f64{ s.m[0], s.m[1], s.m[2] };
        const c1 = [3]f64{ s.m[3], s.m[4], s.m[5] };
        const c2 = [3]f64{ s.m[6], s.m[7], s.m[8] };
        const det = dot3(c0, cross3(c1, c2));
        if (!(@abs(det) > 1e-12) or !(s.k > 0)) return null;
        return .{ .r = .{ scale3(cross3(c1, c2), 1 / det), scale3(cross3(c2, c0), 1 / det), scale3(cross3(c0, c1), 1 / det) }, .t = s.t, .k = s.k };
    }
};

/// `ExtrudePlace.inverse`: rows `r` of A⁻¹, the translation `t` and the unit factor `k`.
const ExtrudeUnplace = struct {
    r: [3][3]f64,
    t: [3]f64,
    k: f64,

    pub fn at(v: ExtrudeUnplace, p: [3]f64) [3]f64 {
        const q = sub3(scale3(p, 1 / v.k), v.t);
        return .{ dot3(v.r[0], q), dot3(v.r[1], q), dot3(v.r[2], q) };
    }
};

/// The body of the outer profile `loops[0]` with holes `loops[1..]`, each oriented by
/// `extrudeSab`, swept along `d`. `up` is the unit normal of the top cap.
///
/// Edges: bottom side i is i, top side i is N + i, the vertical at vertex i is 2N + i, for N
/// sides in all. Coedges: side face i holds 4i to 4i + 3, the bottom cap 4N to 5N - 1, the top
/// cap 5N to 6N - 1. Vertex i is the bottom of vertex i, N + i its top.
fn extrudeBody(a: Allocator, loops: []const []const ProfilePt, place: ExtrudePlace, d: [3]f64, up: [3]f64) !union(enum) { body: SabBody, declined: []const u8 } {
    var N: usize = 0;
    for (loops) |lp| N += lp.len;
    const L = loops.len;
    const h = len3(d);
    const dn = scale3(d, 1 / h);
    const points = try a.alloc([3]f64, 2 * N);
    const faces = try a.alloc(SabBody.Face, N + 2);
    const sab_loops = try a.alloc(SabBody.Loop, N + 2 * L);
    const coedges = try a.alloc(SabBody.Coedge, 6 * N);
    const edges = try a.alloc(SabBody.Bedge, 3 * N);
    var base: usize = 0;
    for (loops) |lp| {
        for (lp, 0..) |p, r| {
            points[base + r] = place.at(p.x, p.y);
            points[N + base + r] = add3(points[base + r], d);
        }
        base += lp.len;
    }
    base = 0;
    for (loops, 0..) |lp, l| {
        const nl = lp.len;
        for (lp, 0..) |p, r| {
            const i = base + r;
            const j = base + (r + 1) % nl;
            const prev = base + (r + nl - 1) % nl;
            const pa = points[i];
            const pb = points[j];
            const cap = 4 * N + base + (nl - 1 - r);
            edges[2 * N + i] = .{ .v = .{ i, N + i }, .t = .{ 0, h }, .coedge = 4 * i + 3, .curve = .{ .line = .{ .p = pa, .d = dn } } };
            sab_loops[i] = .{ .face = i, .first = 4 * i, .end = 4 * i + 4 };
            if (p.bulge == 0 and p.ctrl == null) {
                const x = unit3(sub3(pb, pa));
                const len = dist3(pa, pb);
                edges[i] = .{ .v = .{ i, j }, .t = .{ 0, len }, .coedge = 4 * i, .curve = .{ .line = .{ .p = pa, .d = x } } };
                edges[N + i] = .{ .v = .{ N + i, N + j }, .t = .{ 0, len }, .coedge = 4 * i + 2, .curve = .{ .line = .{ .p = points[N + i], .d = x } } };
                faces[i] = .{ .surface = .{ .plane = .{ .p = pa, .n = unit3(cross3(x, d)), .x = x } }, .reversed = false, .loops = .{ i, i + 1 } };
                coedges[4 * i ..][0..4].* = .{
                    .{ .partner = cap, .edge = i, .reversed = false, .loop = i },
                    .{ .partner = 4 * j + 3, .edge = 2 * N + j, .reversed = false, .loop = i },
                    .{ .partner = 5 * N + i, .edge = N + i, .reversed = true, .loop = i },
                    .{ .partner = 4 * prev + 1, .edge = 2 * N + i, .reversed = true, .loop = i },
                };
                continue;
            }
            const arc = if (p.ctrl) |c| try quadSpline(a, p, c, lp[(r + 1) % nl], place) else try arcRunSpline(a, p, lp[(r + 1) % nl], place);
            const nu = arc.points.len;
            const net = try a.alloc([3]f64, 2 * nu);
            const ws = try a.alloc(f64, 2 * nu);
            const top = try a.alloc([3]f64, nu);
            for (arc.points, arc.weights, 0..) |q, wt, s| {
                net[2 * s] = q;
                net[2 * s + 1] = add3(q, d);
                top[s] = add3(q, d);
                ws[2 * s] = wt;
                ws[2 * s + 1] = wt;
            }
            const kv = try a.dupe(f64, &.{ 0, 0, h, h });
            const sf = SabSurface{ .n = .{ nu, 2 }, .degree = .{ 2, 1 }, .knots = .{ arc.knots, kv }, .points = net, .weights = if (p.ctrl == null or p.w != 1) ws else null, .closed = .{ p.centre != null, false } };
            const lp_sf = if (p.centre != null) SabLoop{} else sabLoop(sf);
            if (lp_sf.declined) |dw| return .{ .declined = try std.fmt.allocPrint(a, "surface_{s}", .{dw}) };
            const ue = arc.knots[arc.knots.len - 1];
            edges[i] = .{ .v = .{ i, j }, .t = .{ 0, ue }, .coedge = 4 * i, .curve = .{ .spline = .{ .degree = 2, .knots = arc.knots, .points = arc.points, .weights = arc.weights, .face = i } } };
            edges[N + i] = .{ .v = .{ N + i, N + j }, .t = .{ 0, ue }, .coedge = 4 * i + 2, .curve = .{ .spline = .{ .degree = 2, .knots = arc.knots, .points = top, .weights = arc.weights, .face = i } } };
            faces[i] = .{ .surface = .{ .spline = .{ .sf = sf, .singular = lp_sf.singular } }, .reversed = false, .loops = .{ i, i + 1 } };
            coedges[4 * i ..][0..4].* = .{
                .{ .partner = cap, .edge = i, .reversed = false, .loop = i, .pcurve = .{ .line = .{ .{ 0, 0 }, .{ ue, 0 } } } },
                .{ .partner = 4 * j + 3, .edge = 2 * N + j, .reversed = false, .loop = i, .pcurve = .{ .line = .{ .{ ue, 0 }, .{ ue, h } } } },
                .{ .partner = 5 * N + i, .edge = N + i, .reversed = true, .loop = i, .pcurve = .{ .line = .{ .{ 0, h }, .{ ue, h } } } },
                .{ .partner = 4 * prev + 1, .edge = 2 * N + i, .reversed = true, .loop = i, .pcurve = .{ .line = .{ .{ 0, 0 }, .{ 0, h } } } },
            };
        }
        // The bottom cap runs each loop backwards, so its normal points against the extrusion.
        sab_loops[N + l] = .{ .face = N, .first = 4 * N + base, .end = 4 * N + base + nl };
        sab_loops[N + L + l] = .{ .face = N + 1, .first = 5 * N + base, .end = 5 * N + base + nl };
        for (0..nl) |r| {
            coedges[4 * N + base + r] = .{ .partner = 4 * (base + nl - 1 - r), .edge = base + nl - 1 - r, .reversed = true, .loop = N + l };
            coedges[5 * N + base + r] = .{ .partner = 4 * (base + r) + 2, .edge = N + base + r, .reversed = false, .loop = N + L + l };
        }
        base += nl;
    }
    const x0 = if (loops[0][0].centre) |c| unit3(sub3(points[0], place.at(c[0], c[1]))) else unit3(sub3(points[1], points[0]));
    faces[N] = .{ .surface = .{ .plane = .{ .p = points[0], .n = scale3(up, -1), .x = x0 } }, .reversed = false, .loops = .{ N, N + L } };
    faces[N + 1] = .{ .surface = .{ .plane = .{ .p = points[N], .n = up, .x = x0 } }, .reversed = false, .loops = .{ N + L, N + 2 * L } };
    return .{ .body = .{ .faces = faces, .loops = sab_loops, .coedges = coedges, .edges = edges, .points = points } };
}

/// A profile vertex for `extrudeSab`. The side to the next vertex is the quadratic Bezier with
/// control point `ctrl` of weight `w` when that is set, otherwise the arc of `bulge` as in `Pt`.
/// A loop of one vertex with `centre` set is the full circle about `centre`, counterclockwise
/// for a positive `bulge`. The arc of `bulge` continues through each vertex of `more` with its
/// own bulge, as one side.
const ProfilePt = struct { x: f64, y: f64, bulge: f64 = 0, ctrl: ?[2]f64 = null, w: f64 = 1, centre: ?[2]f64 = null, more: []const ProfilePt = &.{} };

/// The loop `lp` with each run of arcs that meet tangentially folded into one side, as
/// Vectorworks writes it: the pio-Roller Chain plates of plugin.combined.08 have 12 arcs and 6
/// lines, and 12 side faces. A loop whose arcs all meet tangentially is returned as it is.
fn joinArcRuns(a: Allocator, lp: []ProfilePt) ![]ProfilePt {
    const n = lp.len;
    const join = try a.alloc(bool, n);
    var joins: usize = 0;
    for (join, 0..) |*j, k| {
        const p = lp[(k + n - 1) % n];
        const q = lp[k];
        const r = lp[(k + 1) % n];
        j.* = isPlainArc(p) and isPlainArc(q) and samePoint(arcTangent(p, q, 1), arcTangent(q, r, 0));
        joins += @intFromBool(j.*);
    }
    if (joins == 0 or joins == n) return lp;
    const s = std.mem.indexOfScalar(bool, join, false).?;
    var out = std.ArrayList(ProfilePt).empty;
    var more = std.ArrayList(ProfilePt).empty;
    for (0..n) |c| {
        const k = (s + c) % n;
        if (join[k]) {
            try more.append(a, lp[k]);
            continue;
        }
        if (out.items.len > 0) out.items[out.items.len - 1].more = try more.toOwnedSlice(a);
        try out.append(a, lp[k]);
    }
    out.items[out.items.len - 1].more = try more.toOwnedSlice(a);
    return out.items;
}

fn isPlainArc(p: ProfilePt) bool {
    return p.bulge != 0 and p.ctrl == null and p.centre == null;
}

/// The unit tangent of the arc of `p.bulge` from `p` to `b`, at its start for `end` 0 and at its
/// end for 1.
fn arcTangent(p: ProfilePt, b: ProfilePt, end: u1) Pt {
    const turn = 2 * std.math.atan(p.bulge) * (if (end == 1) @as(f64, 1) else -1);
    const ch = std.math.atan2(b.y - p.y, b.x - p.x) + turn;
    return .{ .x = @cos(ch), .y = @sin(ch) };
}

/// The vertices of the closed polyline (td21) at `o`, whose `n` vertices are corners and bezier
/// vertices. A bezier vertex is the control point of a quadratic from the vertex before it to
/// the vertex after it, each end taken as in `bezierSpline`.
fn bezierLoop(a: Allocator, stream: []const u8, o: usize, n: usize) ![]ProfilePt {
    var out = std.ArrayList(ProfilePt).empty;
    for (0..n) |i| {
        const ty = vertexByte(stream, o, i, 17);
        if (ty != vt_corner and ty != vt_bezier) return error.MixedBezier;
    }
    const v = struct {
        pub fn at(s: []const u8, off: usize, i: usize) [2]f64 {
            return .{ coord(s, off + 144 + 36 * i + 8), coord(s, off + 144 + 36 * i) };
        }
    }.at;
    for (0..n) |i| {
        const nx = (i + 1) % n;
        const pv = (i + n - 1) % n;
        const p = v(stream, o, i);
        if (vertexByte(stream, o, i, 17) == vt_corner) {
            // A corner before a bezier vertex starts that vertex's quadratic.
            if (vertexByte(stream, o, nx, 17) == vt_corner) try out.append(a, .{ .x = p[0], .y = p[1] });
            continue;
        }
        const q = v(stream, o, pv);
        const s = if (vertexByte(stream, o, pv, 17) == vt_bezier) [2]f64{ (q[0] + p[0]) / 2, (q[1] + p[1]) / 2 } else q;
        try out.append(a, .{ .x = s[0], .y = s[1], .ctrl = p });
    }
    return out.items;
}

/// The point at parameter `s` of the quadratic Bezier from `p` over `c`, of weight `p.w`, to `b`.
fn quadPoint(p: ProfilePt, c: [2]f64, b: ProfilePt, s: f64) [2]f64 {
    const u = 1 - s;
    const wm = 2 * u * s * p.w;
    const den = u * u + wm + s * s;
    return .{ (u * u * p.x + wm * c[0] + s * s * b.x) / den, (u * u * p.y + wm * c[1] + s * s * b.y) / den };
}

/// The point at fraction `s` along side `p` to `b` of a profile: on the quadratic by parameter,
/// on the arc of `p.bulge` by angle, or on the chord.
fn profileSidePoint(p: ProfilePt, b: ProfilePt, s: f64) [2]f64 {
    if (p.ctrl) |c| return quadPoint(p, c, b, s);
    if (p.bulge == 0) return .{ p.x + s * (b.x - p.x), p.y + s * (b.y - p.y) };
    const c = arcCentre(p, b);
    const r = std.math.hypot(p.x - c[0], p.y - c[1]);
    const ang = std.math.atan2(p.y - c[1], p.x - c[0]) + s * 4 * std.math.atan(p.bulge);
    return .{ c[0] + r * @cos(ang), c[1] + r * @sin(ang) };
}

/// The point halfway along side `p` to `b`: on the quadratic, on the arc of `p.bulge`, or the
/// chord's middle.
fn arcMid(p: ProfilePt, b: ProfilePt) [2]f64 {
    if (p.ctrl) |c| return quadPoint(p, c, b, 0.5);
    const mx = (p.x + b.x) / 2;
    const my = (p.y + b.y) / 2;
    // A positive bulge turns counterclockwise, so the arc lies right of the chord by the
    // sagitta, bulge times half the chord.
    return .{ mx + p.bulge * (b.y - p.y) / 2, my - p.bulge * (b.x - p.x) / 2 };
}

/// The distance from `q` to side `p` to `b` of a profile: to the quadratic, to the segment, or
/// to the arc of `p.bulge`.
fn profileSideDist(p: ProfilePt, b: ProfilePt, q: [2]f64) f64 {
    if (p.ctrl) |c| {
        // The nearest of 33 samples, then a ternary search over the samples beside it.
        var at: f64 = 0;
        var best = std.math.inf(f64);
        for (0..33) |i| {
            const s = @as(f64, @floatFromInt(i)) / 32;
            const x = quadPoint(p, c, b, s);
            const dq = std.math.hypot(q[0] - x[0], q[1] - x[1]);
            if (dq < best) {
                best = dq;
                at = s;
            }
        }
        var lo = @max(0, at - 1.0 / 32.0);
        var hi = @min(1, at + 1.0 / 32.0);
        for (0..60) |_| {
            const s1 = lo + (hi - lo) / 3;
            const s2 = hi - (hi - lo) / 3;
            const x1 = quadPoint(p, c, b, s1);
            const x2 = quadPoint(p, c, b, s2);
            if (std.math.hypot(q[0] - x1[0], q[1] - x1[1]) < std.math.hypot(q[0] - x2[0], q[1] - x2[1])) hi = s2 else lo = s1;
        }
        const x = quadPoint(p, c, b, (lo + hi) / 2);
        return @min(best, std.math.hypot(q[0] - x[0], q[1] - x[1]));
    }
    const dx = b.x - p.x;
    const dy = b.y - p.y;
    if (p.bulge == 0) {
        const l2 = dx * dx + dy * dy;
        const s = if (l2 > 0) std.math.clamp(((q[0] - p.x) * dx + (q[1] - p.y) * dy) / l2, 0, 1) else 0;
        return std.math.hypot(q[0] - p.x - s * dx, q[1] - p.y - s * dy);
    }
    const c = arcCentre(p, b);
    const r = std.math.hypot(p.x - c[0], p.y - c[1]);
    const sweep = 4 * std.math.atan(p.bulge);
    const a0 = std.math.atan2(p.y - c[1], p.x - c[0]);
    const aq = std.math.atan2(q[1] - c[1], q[0] - c[0]);
    if (@mod(std.math.sign(sweep) * (aq - a0), 2 * std.math.pi) <= @abs(sweep)) return @abs(std.math.hypot(q[0] - c[0], q[1] - c[1]) - r);
    return @min(std.math.hypot(q[0] - p.x, q[1] - p.y), std.math.hypot(q[0] - b.x, q[1] - b.y));
}

/// The centre of the arc of side `p` to `b`, whose bulge is nonzero.
fn arcCentre(p: ProfilePt, b: ProfilePt) [2]f64 {
    // The centre lies on the chord's bisector, (1 - bulge²) / (4 bulge) chords left of its middle.
    const f = (1 - p.bulge * p.bulge) / (4 * p.bulge);
    return .{ (p.x + b.x) / 2 - f * (b.y - p.y), (p.y + b.y) / 2 + f * (b.x - p.x) };
}

/// The arc of side `p` to `b` placed by `place.at`: a rational quadratic B-spline with at most
/// 90° per span. Its parameter at the knots is the angle from `p`. The place is affine, so the
/// placed control points and the same weights give the placed arc.
fn arcSpline(a: Allocator, p: ProfilePt, b: ProfilePt, place: anytype) !SideSpline {
    const c = p.centre orelse arcCentre(p, b);
    const r = std.math.hypot(p.x - c[0], p.y - c[1]);
    const sweep = if (p.centre != null) std.math.copysign(@as(f64, 2 * std.math.pi), p.bulge) else 4 * std.math.atan(p.bulge);
    const a0 = std.math.atan2(p.y - c[1], p.x - c[0]);
    const m: usize = @intFromFloat(@max(1, @ceil(@abs(sweep) / (std.math.pi / 2.0) - 1e-9)));
    const da = sweep / @as(f64, @floatFromInt(m));
    const w = @cos(da / 2);
    const pts = try a.alloc([3]f64, 2 * m + 1);
    const ws = try a.alloc(f64, 2 * m + 1);
    for (0..2 * m + 1) |i| {
        const ang = a0 + da * @as(f64, @floatFromInt(i)) / 2;
        const wt: f64 = if (i % 2 == 1) w else 1;
        // The ends are the profile vertices themselves, so neighbouring sides share them.
        pts[i] = if (i == 0) place.at(p.x, p.y) else if (i == 2 * m) place.at(b.x, b.y) else place.at(c[0] + r / wt * @cos(ang), c[1] + r / wt * @sin(ang));
        ws[i] = wt;
    }
    const knots = try a.alloc(f64, 2 * m + 4);
    knots[0] = 0;
    for (0..m + 1) |j| {
        const kk = if (j == m) @abs(sweep) else @abs(da) * @as(f64, @floatFromInt(j));
        knots[2 * j + 1] = kk;
        knots[2 * j + 2] = kk;
    }
    knots[2 * m + 3] = @abs(sweep);
    return .{ .knots = knots, .points = pts, .weights = ws };
}

const SideSpline = struct { knots: []const f64, points: []const [3]f64, weights: []const f64 };

/// The arcs from `p` through `p.more` to `b` as one spline, each arc as `arcSpline` writes it,
/// joined with a knot of multiplicity 2.
fn arcRunSpline(a: Allocator, p: ProfilePt, b: ProfilePt, place: anytype) !SideSpline {
    if (p.more.len == 0) return arcSpline(a, p, b, place);
    var knots = std.ArrayList(f64).empty;
    var pts = std.ArrayList([3]f64).empty;
    var ws = std.ArrayList(f64).empty;
    var from = p;
    for (0..p.more.len + 1) |s| {
        const to = if (s < p.more.len) p.more[s] else b;
        const piece = try arcSpline(a, from, to, place);
        if (s == 0) {
            try knots.appendSlice(a, piece.knots);
            try pts.appendSlice(a, piece.points);
            try ws.appendSlice(a, piece.weights);
        } else {
            const shift = knots.pop().?;
            for (piece.knots[3..]) |kk| try knots.append(a, kk + shift);
            try pts.appendSlice(a, piece.points[1..]);
            try ws.appendSlice(a, piece.weights[1..]);
        }
        from = to;
    }
    return .{ .knots = knots.items, .points = pts.items, .weights = ws.items };
}

/// The quadratic of side `p` to `b` with control point `c` of weight `p.w`, placed by
/// `place.at`: one Bezier span. Its parameter runs to the length of the placed control polygon.
fn quadSpline(a: Allocator, p: ProfilePt, c: [2]f64, b: ProfilePt, place: anytype) !SideSpline {
    const pts = try a.dupe([3]f64, &.{ place.at(p.x, p.y), place.at(c[0], c[1]), place.at(b.x, b.y) });
    const len = dist3(pts[0], pts[1]) + dist3(pts[1], pts[2]);
    return .{ .knots = try a.dupe(f64, &.{ 0, 0, 0, len, len, len }), .points = pts, .weights = try a.dupe(f64, &.{ 1, p.w, 1 }) };
}

/// The profile node types a `42` lattice follows.
fn isProfileNode(td: u8) bool {
    return switch (td) {
        3, 4, 5, 6, 13, 21 => true,
        else => false,
    };
}

/// The most lattices `readMultiPrism` takes under one owner.
pub const max_multi_lattices = 4096;

/// The most bottom points `readMultiPrism` reads, over the levels it takes.
const max_multi_points = 1 << 16;

/// The most edge pairs `multiCrossing` compares.
const max_multi_pairs = 1 << 26;

/// Lattice points closer than this in plan, in mm, are one vertex.
const weld_mm = 1e-6;

/// A lattice whose first bottom point is closer than this in plan, in mm, to the first
/// bottom point of the profile's first lattice starts a detail level. Over every td24
/// measured, rosetta included, level starts lie up to 0.016 mm from it, and the nearest
/// other lattice start lies 4.68 mm from it.
const level_mm = 0.05;

/// The column count of the two-row lattice at `lo`, after the `prismFromLattice` size checks.
fn multiLattice(stream: []const u8, lo: usize, why: *PrismDecline) ?usize {
    if (lo + 114 > stream.len) {
        why.* = .bad_size;
        return null;
    }
    const size = std.mem.readInt(u32, stream[lo..][0..4], .little);
    const cols: usize = std.mem.readInt(u16, stream[lo + 108 ..][0..2], .little);
    const rows: usize = std.mem.readInt(u16, stream[lo + 110 ..][0..2], .little);
    const n: usize = std.mem.readInt(u16, stream[lo + 112 ..][0..2], .little);
    if (rows != 2) {
        why.* = .not_two_rows;
        return null;
    }
    if (cols == 0 or n != cols * rows or size != 114 + 24 * n or lo + size > stream.len) {
        why.* = .bad_size;
        return null;
    }
    return cols;
}

/// Point `r` of column `c` of the two-row lattice at `lo`, in the profile frame in mm.
fn latticePoint(stream: []const u8, lo: usize, c: usize, r: usize) [3]f64 {
    const p = lo + 114 + 24 * (2 * c + r);
    return .{ coord(stream, p), coord(stream, p + 8), coord(stream, p + 16) };
}

fn finite3(p: [3]f64) bool {
    return std.math.isFinite(p[0]) and std.math.isFinite(p[1]) and std.math.isFinite(p[2]);
}

fn plan2(a: [2]f64, b: [2]f64) f64 {
    return @max(@abs(a[0] - b[0]), @abs(a[1] - b[1]));
}

/// Twice the signed area of the closed plan outline `q`. Positive when `q` turns
/// counter-clockwise.
fn planArea2(q: []const [2]f64) f64 {
    var s: f64 = 0;
    for (q, 0..) |a, i| {
        const b = q[(i + 1) % q.len];
        s += a[0] * b[1] - b[0] * a[1];
    }
    return s;
}

/// Whether `p` lies inside the closed plan outline `q`, by odd parity.
fn insidePlan(q: []const [2]f64, p: [2]f64) bool {
    var in = false;
    for (q, 0..) |a, i| {
        const b = q[(i + 1) % q.len];
        if ((a[1] > p[1]) != (b[1] > p[1]) and p[0] < a[0] + (p[1] - a[1]) * (b[0] - a[0]) / (b[1] - a[1])) in = !in;
    }
    return in;
}

/// The sign of `orient(a, b, p)`, 0 when `p` is within `weld_mm` of the line through `a`, `b`.
fn orientSign(a: [2]f64, b: [2]f64, p: [2]f64) i2 {
    const o = (b[0] - a[0]) * (p[1] - a[1]) - (b[1] - a[1]) * (p[0] - a[0]);
    const tol = weld_mm * @sqrt((b[0] - a[0]) * (b[0] - a[0]) + (b[1] - a[1]) * (b[1] - a[1]));
    return if (o > tol) 1 else if (o < -tol) -1 else 0;
}

/// Whether `p`, on the line through `a`, `b`, lies within the segment's extent.
fn onPlanSegment(a: [2]f64, b: [2]f64, p: [2]f64) bool {
    const l2 = (b[0] - a[0]) * (b[0] - a[0]) + (b[1] - a[1]) * (b[1] - a[1]);
    const t = (p[0] - a[0]) * (b[0] - a[0]) + (p[1] - a[1]) * (b[1] - a[1]);
    const tol = weld_mm * @sqrt(l2);
    return t >= -tol and t <= l2 + tol;
}

/// Whether boundary edges `e` and `f`, as welded vertex ids into `pts`, meet anywhere but at
/// one shared end. Two edges from one shared vertex meet when they run along one line in
/// the same direction.
fn edgesMeet(pts: []const [2]f64, e: [2]u32, f: [2]u32) bool {
    const shared: ?[2]u32 = if (e[0] == f[0]) .{ e[1], f[1] } else if (e[0] == f[1]) .{ e[1], f[0] } else if (e[1] == f[0]) .{ e[0], f[1] } else if (e[1] == f[1]) .{ e[0], f[0] } else null;
    if (shared) |o| {
        if (o[0] == o[1]) return true;
        const s = if (e[0] == f[0] or e[0] == f[1]) e[0] else e[1];
        const u = pts[o[0]];
        const w = pts[o[1]];
        const p = pts[s];
        const dot = (u[0] - p[0]) * (w[0] - p[0]) + (u[1] - p[1]) * (w[1] - p[1]);
        return dot > 0 and (orientSign(p, u, w) == 0 or orientSign(p, w, u) == 0);
    }
    const a = pts[e[0]];
    const b = pts[e[1]];
    const c = pts[f[0]];
    const d = pts[f[1]];
    const s1 = orientSign(a, b, c);
    const s2 = orientSign(a, b, d);
    const s3 = orientSign(c, d, a);
    const s4 = orientSign(c, d, b);
    if (@as(i4, s1) * s2 < 0 and @as(i4, s3) * s4 < 0) return true;
    return (s1 == 0 and onPlanSegment(a, b, c)) or (s2 == 0 and onPlanSegment(a, b, d)) or
        (s3 == 0 and onPlanSegment(c, d, a)) or (s4 == 0 and onPlanSegment(c, d, b));
}

/// Whether two of the boundary `edges` meet by `edgesMeet`. Edges are compared when their
/// plan boxes overlap, in order of their least x. Null after `max_multi_pairs` comparisons.
fn multiCrossing(arena: Allocator, pts: []const [2]f64, edges: []const [2]u32) !?bool {
    const ord = try arena.alloc(u32, edges.len);
    for (ord, 0..) |*o, i| o.* = @intCast(i);
    const Ctx = struct {
        pts: []const [2]f64,
        edges: []const [2]u32,
        pub fn minx(c: @This(), i: u32) f64 {
            return @min(c.pts[c.edges[i][0]][0], c.pts[c.edges[i][1]][0]);
        }
        pub fn less(c: @This(), a: u32, b: u32) bool {
            return c.minx(a) < c.minx(b);
        }
    };
    const ctx = Ctx{ .pts = pts, .edges = edges };
    std.mem.sort(u32, ord, ctx, Ctx.less);
    var pairs: usize = 0;
    for (ord, 0..) |i, at| {
        const e = edges[i];
        const hix = @max(pts[e[0]][0], pts[e[1]][0]) + weld_mm;
        const loy = @min(pts[e[0]][1], pts[e[1]][1]) - weld_mm;
        const hiy = @max(pts[e[0]][1], pts[e[1]][1]) + weld_mm;
        for (ord[at + 1 ..]) |j| {
            if (ctx.minx(j) > hix) break;
            const f = edges[j];
            if (@max(pts[f[0]][1], pts[f[1]][1]) < loy or @min(pts[f[0]][1], pts[f[1]][1]) > hiy) continue;
            pairs += 1;
            if (pairs > max_multi_pairs) return null;
            if (edgesMeet(pts, e, f)) return true;
        }
    }
    return false;
}

/// Read an extrusion with several `42` lattices as one closed shell per component, in
/// drawing units, placed as `readPrism` places one lattice.
///
/// Each lattice belongs to the nearest profile child before it. The lattices of one
/// profile are detail levels of one or more pieces each. A level starts at each lattice
/// whose first bottom point is within `level_mm` of the first bottom point of the profile's
/// first lattice. The level with the most columns is read, as the solid-mesh
/// specification step 3 picks the finest. The pieces of that level are turned
/// counter-clockwise, and a bottom edge that another piece holds in the opposite
/// direction is a cut between them and is dropped. The other edges close into loops. A
/// counter-clockwise loop is an outer boundary, and a clockwise loop is a hole of the
/// smallest outer loop around it. Each outer loop with its holes is one shell, so two
/// profiles give two shells, as the XT cache of such an extrusion holds one body per
/// profile.
///
/// A profile with no lattice after it adds no geometry. An extrusion with 21 such profiles
/// has 21 hole loops, so the count of hole loops must equal the count of such profiles.
pub fn readMultiPrism(gpa: Allocator, stream: []const u8, tree: *const Tree, off: usize, k: f64, why: *PrismDecline) !?[]CsgShell {
    var arena_state = std.heap.ArenaAllocator.init(gpa);
    defer arena_state.deinit();
    const arena = arena_state.allocator();
    const idx = tree.by_off.get(off) orelse {
        why.* = .no_lattice;
        return null;
    };
    if (off + 300 > stream.len) {
        why.* = .bad_size;
        return null;
    }
    var groups = std.ArrayList(std.ArrayList(usize)).empty;
    var bare: usize = 0;
    var lattices: usize = 0;
    var children = tree.children(idx);
    while (children.next_()) |ci| {
        const td = tree.td[ci];
        if (isProfileNode(td)) {
            if (groups.items.len > 0 and groups.items[groups.items.len - 1].items.len == 0) bare += 1;
            try groups.append(arena, .empty);
        } else if (td == lattice_node) {
            if (groups.items.len == 0) {
                why.* = .lattice_first;
                return null;
            }
            lattices += 1;
            if (lattices > max_multi_lattices) {
                why.* = .excessive;
                return null;
            }
            try groups.items[groups.items.len - 1].append(arena, tree.off[ci]);
        }
    }
    if (groups.items.len > 0 and groups.items[groups.items.len - 1].items.len == 0) bare += 1;
    if (lattices == 0) {
        why.* = .no_lattice;
        return null;
    }
    var m: [9]f64 = undefined;
    for (&m, 0..) |*x, i| x.* = coord(stream, off + 204 + 8 * i);
    const t = [3]f64{ coord(stream, off + 276), coord(stream, off + 284), coord(stream, off + 292) };
    for (m) |x| if (!std.math.isFinite(x)) {
        why.* = .nonfinite;
        return null;
    };
    if (!finite3(t)) {
        why.* = .nonfinite;
        return null;
    }

    // The extrusion vector and the bottom plane, from the first lattice.
    var d: [3]f64 = undefined;
    var z0: f64 = undefined;
    var have_d = false;
    var points: usize = 0;
    var holes: usize = 0;
    var out = std.ArrayList(CsgShell).empty;
    var done = false;
    defer if (!done) {
        for (out.items) |*s| {
            gpa.free(s.v);
            s.fs.deinit(gpa);
        }
        out.deinit(gpa);
    };
    for (groups.items) |g| {
        if (g.items.len == 0) continue;
        const cols = try arena.alloc(usize, g.items.len);
        for (g.items, cols) |lo, *c| c.* = multiLattice(stream, lo, why) orelse return null;
        const f0 = latticePoint(stream, g.items[0], 0, 0);
        var levels: usize = 0;
        for (g.items) |lo| {
            const p = latticePoint(stream, lo, 0, 0);
            if (!finite3(p)) {
                why.* = .nonfinite;
                return null;
            }
            if (plan2(.{ p[0], p[1] }, .{ f0[0], f0[1] }) < level_mm) levels += 1;
        }
        const per = g.items.len / levels;
        if (per * levels != g.items.len) {
            why.* = .uneven_levels;
            return null;
        }
        var best: usize = 0;
        var best_cols: usize = 0;
        for (0..levels) |l| {
            for (g.items[l * per + 1 .. (l + 1) * per]) |lo| {
                const p = latticePoint(stream, lo, 0, 0);
                if (plan2(.{ p[0], p[1] }, .{ f0[0], f0[1] }) < level_mm) {
                    why.* = .uneven_levels;
                    return null;
                }
            }
            var s: usize = 0;
            for (cols[l * per .. (l + 1) * per]) |c| s += c;
            if (s > best_cols) {
                best = l;
                best_cols = s;
            }
        }
        points += best_cols;
        if (points > max_multi_points) {
            why.* = .excessive;
            return null;
        }

        // The pieces of the chosen level as plan outlines, counter-clockwise.
        var pts = std.ArrayList([2]f64).empty;
        var piece_start = std.ArrayList(usize).empty;
        try piece_start.append(arena, 0);
        for (g.items[best * per .. (best + 1) * per], cols[best * per .. (best + 1) * per]) |lo, nc| {
            const first = pts.items.len;
            for (0..nc) |c| {
                const b = latticePoint(stream, lo, c, 0);
                const top = latticePoint(stream, lo, c, 1);
                if (!finite3(b) or !finite3(top)) {
                    why.* = .nonfinite;
                    return null;
                }
                if (!have_d) {
                    d = sub3(top, b);
                    z0 = b[2];
                    have_d = true;
                }
                if (@abs(b[2] - z0) > weld_mm) {
                    why.* = .not_planar;
                    return null;
                }
                if (dist3(sub3(top, b), d) > 1e-6 * @max(1.0, len3(d))) {
                    why.* = .not_prism;
                    return null;
                }
                const q = [2]f64{ b[0], b[1] };
                if (pts.items.len > first and plan2(q, pts.items[pts.items.len - 1]) < weld_mm) continue;
                try pts.append(arena, q);
            }
            if (pts.items.len - first > 1 and plan2(pts.items[first], pts.items[pts.items.len - 1]) < weld_mm) _ = pts.pop();
            const piece = pts.items[first..];
            if (piece.len < 3 or @abs(planArea2(piece)) < weld_mm * weld_mm) {
                why.* = .degenerate;
                return null;
            }
            if (planArea2(piece) < 0) std.mem.reverse([2]f64, piece);
            try piece_start.append(arena, pts.items.len);
        }
        if (len3(d) < 1e-9) {
            why.* = .degenerate;
            return null;
        }

        // Weld the piece points into vertex ids.
        const np = pts.items.len;
        const ord = try arena.alloc(u32, np);
        for (ord, 0..) |*o, i| o.* = @intCast(i);
        const ByX = struct {
            pub fn less(p: []const [2]f64, a: u32, b: u32) bool {
                return p[a][0] < p[b][0];
            }
        };
        std.mem.sort(u32, ord, @as([]const [2]f64, pts.items), ByX.less);
        const id = try arena.alloc(u32, np);
        var vp = std.ArrayList([2]f64).empty;
        for (ord, 0..) |i, at| {
            var j = at;
            const found: ?u32 = while (j > 0) {
                j -= 1;
                const o = ord[j];
                if (pts.items[i][0] - pts.items[o][0] > weld_mm) break null;
                if (plan2(pts.items[i], pts.items[o]) < weld_mm) break id[o];
            } else null;
            id[i] = found orelse blk: {
                try vp.append(arena, pts.items[i]);
                break :blk @intCast(vp.items.len - 1);
            };
        }

        // Directed bottom edges. An edge held in both directions is a cut between pieces.
        var dir = std.AutoHashMap(u64, [2]u32).init(arena);
        for (piece_start.items[0 .. piece_start.items.len - 1], piece_start.items[1..]) |s, e| {
            for (s..e) |i| {
                const a = id[i];
                const b = id[if (i + 1 == e) s else i + 1];
                if (a == b) continue;
                const key = @as(u64, @min(a, b)) << 32 | @max(a, b);
                const gop = try dir.getOrPut(key);
                if (!gop.found_existing) gop.value_ptr.* = .{ 0, 0 };
                gop.value_ptr.*[if (a < b) 0 else 1] += 1;
            }
        }
        const next = try arena.alloc(u32, vp.items.len);
        const has_in = try arena.alloc(bool, vp.items.len);
        @memset(next, std.math.maxInt(u32));
        @memset(has_in, false);
        var edges = std.ArrayList([2]u32).empty;
        var it = dir.iterator();
        while (it.next()) |en| {
            const c = en.value_ptr.*;
            if (c[0] == 1 and c[1] == 1) continue;
            if (c[0] + c[1] != 1) {
                why.* = .open_region;
                return null;
            }
            const lo_id: u32 = @intCast(en.key_ptr.* >> 32);
            const hi_id: u32 = @truncate(en.key_ptr.*);
            const a, const b = if (c[0] == 1) .{ lo_id, hi_id } else .{ hi_id, lo_id };
            if (next[a] != std.math.maxInt(u32) or has_in[b]) {
                why.* = .open_region;
                return null;
            }
            next[a] = b;
            has_in[b] = true;
            try edges.append(arena, .{ a, b });
        }
        for (next, has_in) |n, h| if ((n == std.math.maxInt(u32)) != !h) {
            why.* = .open_region;
            return null;
        };
        // Sort the edges so that the loops and the crossing test do not depend on hash order.
        std.mem.sort([2]u32, edges.items, {}, struct {
            pub fn less(_: void, a: [2]u32, b: [2]u32) bool {
                return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]);
            }
        }.less);
        switch ((try multiCrossing(arena, vp.items, edges.items)) orelse {
            why.* = .excessive;
            return null;
        }) {
            true => {
                why.* = .crossing_region;
                return null;
            },
            false => {},
        }

        // Chain the edges into loops, each from its least vertex id.
        var loops = std.ArrayList([][2]f64).empty;
        const seen = try arena.alloc(bool, vp.items.len);
        @memset(seen, false);
        for (edges.items) |e| {
            if (seen[e[0]]) continue;
            var lp = std.ArrayList([2]f64).empty;
            var v = e[0];
            while (!seen[v]) : (v = next[v]) {
                seen[v] = true;
                try lp.append(arena, vp.items[v]);
            }
            if (v != e[0] or lp.items.len < 3) {
                why.* = .open_region;
                return null;
            }
            try loops.append(arena, lp.items);
        }
        var outers = std.ArrayList(usize).empty;
        for (loops.items, 0..) |l, i| if (planArea2(l) > 0) try outers.append(arena, i);
        // The holes of each outer loop.
        const owner_of = try arena.alloc(?usize, loops.items.len);
        for (loops.items, owner_of) |l, *ow| {
            ow.* = null;
            if (planArea2(l) > 0) continue;
            holes += 1;
            var best_area = std.math.inf(f64);
            for (outers.items) |oi| {
                const a = planArea2(loops.items[oi]);
                if (a < best_area and insidePlan(loops.items[oi], l[0])) {
                    best_area = a;
                    ow.* = oi;
                }
            }
            if (ow.* == null) {
                why.* = .open_region;
                return null;
            }
        }
        for (outers.items) |oi| {
            var ring = std.ArrayList([][2]f64).empty;
            try ring.append(arena, loops.items[oi]);
            for (loops.items, owner_of) |l, ow| if (ow == oi) try ring.append(arena, l);
            try out.ensureUnusedCapacity(gpa, 1);
            out.appendAssumeCapacity(try extrudeRings(gpa, ring.items, z0, d, m, t, k));
        }
    }
    if (holes != bare) {
        why.* = .unmatched_holes;
        return null;
    }
    const shells = try out.toOwnedSlice(gpa);
    done = true;
    return shells;
}

/// One closed shell over the plan `rings`, the outer ring first and counter-clockwise, its
/// holes clockwise, from the plane `z0` along `d`, each point `p` placed at `k·(Mᵀ·p + t)`. The faces
/// are the bottom cap, the top cap, then one side quad per ring edge. All loops are
/// reversed when the signed volume comes out negative, as in `prismFaces`.
fn extrudeRings(gpa: Allocator, rings: []const []const [2]f64, z0: f64, d: [3]f64, m: [9]f64, t: [3]f64, k: f64) !CsgShell {
    const place = struct {
        pub fn at(mm: [9]f64, tt: [3]f64, kk: f64, q: [3]f64) [3]f64 {
            var r: [3]f64 = undefined;
            for (0..3) |i| r[i] = kk * (mm[i] * q[0] + mm[3 + i] * q[1] + mm[6 + i] * q[2] + tt[i]);
            return r;
        }
    }.at;
    var nv: usize = 0;
    for (rings) |r| nv += r.len;
    const v = try gpa.alloc([3]f64, 2 * nv);
    errdefer gpa.free(v);
    const idx = try gpa.alloc(usize, 6 * nv);
    errdefer gpa.free(idx);
    const start = try gpa.alloc(usize, 2 * rings.len + nv + 1);
    errdefer gpa.free(start);
    const loop_start = try gpa.alloc(usize, nv + 3);
    errdefer gpa.free(loop_start);
    var base: usize = 0;
    for (rings) |r| {
        for (r, 0..) |q, i| {
            const b = [3]f64{ q[0], q[1], z0 };
            v[2 * (base + i)] = place(m, t, k, b);
            v[2 * (base + i) + 1] = place(m, t, k, .{ b[0] + d[0], b[1] + d[1], b[2] + d[2] });
        }
        base += r.len;
    }
    var at: usize = 0;
    var l: usize = 0;
    start[0] = 0;
    for (0..2) |cap| {
        loop_start[cap] = l;
        base = 0;
        for (rings) |r| {
            for (0..r.len) |i| {
                idx[at] = if (cap == 0) 2 * (base + r.len - 1 - i) else 2 * (base + i) + 1;
                at += 1;
            }
            l += 1;
            start[l] = at;
            base += r.len;
        }
    }
    base = 0;
    var f: usize = 2;
    for (rings) |r| {
        for (0..r.len) |i| {
            const c = base + i;
            const c1 = base + (i + 1) % r.len;
            idx[at..][0..4].* = .{ 2 * c, 2 * c1, 2 * c1 + 1, 2 * c + 1 };
            at += 4;
            loop_start[f] = l;
            f += 1;
            l += 1;
            start[l] = at;
        }
        base += r.len;
    }
    loop_start[f] = l;
    var fs = Faces{ .idx = idx, .start = start, .loop_start = loop_start, .volume = 0 };
    const o = v[0];
    for (0..l) |li| {
        const q = fs.loop(li);
        var i: usize = 1;
        while (i + 1 < q.len) : (i += 1)
            fs.volume += dot3(sub3(v[q[0]], o), cross3(sub3(v[q[i]], o), sub3(v[q[i + 1]], o))) / 6.0;
    }
    if (fs.volume < 0) {
        for (0..l) |li| std.mem.reverse(usize, idx[start[li]..start[li + 1]]);
        fs.volume = -fs.volume;
    }
    return .{ .v = v, .fs = fs };
}

/// The centre of the box around `v`, which `writeSab` stores as the body's translation.
pub fn boxCenter(v: []const [3]f64) [3]f64 {
    var lo = v[0];
    var hi = v[0];
    for (v) |p| for (0..3) |i| {
        lo[i] = @min(lo[i], p[i]);
        hi[i] = @max(hi[i], p[i]);
    };
    return .{ (lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2, (lo[2] + hi[2]) / 2 };
}

pub fn sub3(a: [3]f64, b: [3]f64) [3]f64 {
    return .{ a[0] - b[0], a[1] - b[1], a[2] - b[2] };
}

pub fn add3(a: [3]f64, b: [3]f64) [3]f64 {
    return .{ a[0] + b[0], a[1] + b[1], a[2] + b[2] };
}

pub fn scale3(a: [3]f64, k: f64) [3]f64 {
    return .{ a[0] * k, a[1] * k, a[2] * k };
}

pub fn cross3(a: [3]f64, b: [3]f64) [3]f64 {
    return .{ a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0] };
}

pub fn dot3(a: [3]f64, b: [3]f64) f64 {
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
}

pub fn len3(a: [3]f64) f64 {
    return @sqrt(dot3(a, a));
}

pub fn dist3(a: [3]f64, b: [3]f64) f64 {
    return len3(sub3(a, b));
}

pub fn unit3(a: [3]f64) [3]f64 {
    const l = len3(a);
    return .{ a[0] / l, a[1] / l, a[2] / l };
}

/// The faces of a prism as vertex indices into `Prism.v`, where column `c` row `r` is
/// `2c + r`: bottom cap, top cap, then one side quad per profile edge. Face `f` is
/// `idx[start[f]..start[f + 1]]`.
///
/// The lattice does not say which way its profile winds, so the faces are built for a
/// counter-clockwise profile and all reversed when the signed volume comes out
/// negative. ACIS takes a face's outward side from its loop order.
pub const Faces = struct {
    idx: []usize,
    /// Loop `l` is `idx[start[l]..start[l + 1]]`.
    start: []usize,
    /// Face `f` holds loops `loop_start[f]..loop_start[f + 1]`, the outer loop first.
    /// Null when every face has one loop, so that face `f` is loop `f`.
    loop_start: ?[]usize = null,
    /// In drawing units cubed, positive once the faces are oriented.
    volume: f64,

    pub fn loop(self: *const Faces, l: usize) []const usize {
        return self.idx[self.start[l]..self.start[l + 1]];
    }
    pub fn count(self: *const Faces) usize {
        return if (self.loop_start) |ls| ls.len - 1 else self.start.len - 1;
    }
    pub fn loops(self: *const Faces, f: usize) [2]usize {
        return if (self.loop_start) |ls| .{ ls[f], ls[f + 1] } else .{ f, f + 1 };
    }
    pub fn deinit(self: *Faces, gpa: Allocator) void {
        gpa.free(self.idx);
        gpa.free(self.start);
        if (self.loop_start) |ls| gpa.free(ls);
    }
};

pub fn prismFaces(gpa: Allocator, p: Prism) !Faces {
    const n = p.cols;
    const idx = try gpa.alloc(usize, 2 * n + 4 * n);
    errdefer gpa.free(idx);
    const start = try gpa.alloc(usize, n + 3);
    var at: usize = 0;
    start[0] = 0;
    for (0..n) |i| idx[at + i] = 2 * (n - 1 - i);
    at += n;
    start[1] = at;
    for (0..n) |i| idx[at + i] = 2 * i + 1;
    at += n;
    start[2] = at;
    for (0..n) |c| {
        const c1 = (c + 1) % n;
        idx[at..][0..4].* = .{ 2 * c, 2 * c1, 2 * c1 + 1, 2 * c + 1 };
        at += 4;
        start[3 + c] = at;
    }
    var fs = Faces{ .idx = idx, .start = start, .volume = 0 };
    const o = p.v[0];
    for (0..fs.count()) |f| {
        const q = fs.loop(f);
        var i: usize = 1;
        while (i + 1 < q.len) : (i += 1)
            fs.volume += dot3(sub3(p.v[q[0]], o), cross3(sub3(p.v[q[i]], o), sub3(p.v[q[i + 1]], o))) / 6.0;
    }
    if (fs.volume < 0) {
        for (0..fs.count()) |f| std.mem.reverse(usize, idx[start[f]..start[f + 1]]);
        fs.volume = -fs.volume;
    }
    return fs;
}

/// A binary ACIS (SAB) stream, version 21800, as AutoCAD 2013 and later store a
/// `3DSOLID`. The record and field order follows ezdxf's `acis` writer (MIT), whose
/// output the ODA converter reads back.
const Sab = struct {
    b: *std.ArrayList(u8),
    gpa: Allocator,

    pub fn raw(s: Sab, bytes: []const u8) !void {
        try s.b.appendSlice(s.gpa, bytes);
    }
    pub fn tag(s: Sab, t: u8) !void {
        try s.b.append(s.gpa, t);
    }
    pub fn int(s: Sab, t: u8, v: i32) !void {
        try s.tag(t);
        var x: [4]u8 = undefined;
        std.mem.writeInt(i32, &x, v, .little);
        try s.raw(&x);
    }
    pub fn ptr(s: Sab, v: i64) !void {
        try s.int(0x0c, @intCast(v));
    }
    pub fn f64_(s: Sab, v: f64) !void {
        var x: [8]u8 = undefined;
        std.mem.writeInt(u64, &x, @bitCast(v), .little);
        try s.raw(&x);
    }
    pub fn double(s: Sab, v: f64) !void {
        try s.tag(0x06);
        try s.f64_(v);
    }
    pub fn str(s: Sab, t: u8, v: []const u8) !void {
        try s.tag(t);
        try s.b.append(s.gpa, @intCast(v.len));
        try s.raw(v);
    }
    pub fn vec(s: Sab, t: u8, v: [3]f64) !void {
        try s.tag(t);
        for (v) |x| try s.f64_(x);
    }
    /// `plane-surface` is written as the sub-type `plane` then the type `surface`.
    pub fn entityType(s: Sab, name: []const u8) !void {
        var it = std.mem.splitScalar(u8, name, '-');
        var part = it.next().?;
        while (it.next()) |next| {
            try s.str(0x0e, part);
            part = next;
        }
        try s.str(0x0d, part);
    }
    /// Every record but `asmheader` and `transform` opens with an attribute pointer,
    /// an id and a third null pointer.
    pub fn begin(s: Sab, name: []const u8) !void {
        try s.entityType(name);
        try s.ptr(-1);
        try s.int(0x04, -1);
        try s.ptr(-1);
    }
    pub fn end(s: Sab) !void {
        try s.tag(0x11);
    }
    pub fn boolean(s: Sab, v: bool) !void {
        try s.tag(if (v) 0x0a else 0x0b);
    }
};

/// Write the header and records 0 to 4 of a SAB body of one lump and one shell: asmheader,
/// body, transform, lump and shell. The shell's first face is record 5. The transform
/// carries `center`.
fn sabStart(s: Sab, center: [3]f64) !void {
    try sabStartLumps(s, center, -1);
}

/// `sabStart` with `next_lump` as the record of the second lump.
fn sabStartLumps(s: Sab, center: [3]f64, next_lump: i64) !void {
    try s.raw("ACIS BinaryFile");
    for ([_]i32{ 21800, 0, 2, 12 }) |x| {
        var y: [4]u8 = undefined;
        std.mem.writeInt(i32, &y, x, .little);
        try s.raw(&y);
    }
    try s.str(0x07, "vwx-export ACIS Builder");
    try s.str(0x07, "ACIS 218.00 NT");
    // A fixed date keeps the export byte-reproducible.
    try s.str(0x07, "Thu Jan 01 00:00:00 1970");
    try s.double(1.0);
    try s.double(1e-6);
    try s.double(1e-10);

    try s.entityType("asmheader");
    try s.ptr(-1);
    try s.int(0x04, -1);
    try s.str(0x07, "208.0.4.7009");
    try s.end();

    try s.begin("body");
    try s.ptr(3);
    try s.ptr(-1);
    try s.ptr(2);
    try s.end();

    try s.entityType("transform");
    try s.ptr(-1);
    try s.int(0x04, -1);
    var tbuf: [256]u8 = undefined;
    const tr = try std.fmt.bufPrint(&tbuf, "1 0 0 0 1 0 0 0 1 {d} {d} {d} 1 no_rotate no_reflect no_shear ", .{ center[0], center[1], center[2] });
    try s.tag(0x12);
    {
        var y: [4]u8 = undefined;
        std.mem.writeInt(u32, &y, @intCast(tr.len), .little);
        try s.raw(&y);
    }
    try s.raw(tr);
    try s.end();

    try sabLump(s, 3, next_lump, 5);
}

/// The lump record at `at`, then its shell at `at + 1` whose first face is `face`.
fn sabLump(s: Sab, at: i64, next: i64, face: i64) !void {
    try s.begin("lump");
    try s.ptr(next);
    try s.ptr(at + 1);
    try s.ptr(1);
    try s.end();

    try s.begin("shell");
    try s.ptr(-1);
    try s.ptr(-1);
    try s.ptr(face);
    try s.ptr(-1);
    try s.ptr(at);
    try s.end();
}

/// Write one closed planar polyhedron as a SAB body.
///
/// Records: 0 asmheader, 1 body, 2 transform, 3 lump, 4 shell, then per face a face,
/// its loops and its plane, then the coedges, then per edge the edge and its line,
/// then per vertex the vertex and its point. The geometry is stored relative to
/// `center` and the transform carries `center`, because drawing coordinates can reach
/// 1.1e7 and ACIS positions are resolved to 1e-6 absolute.
pub fn writeSab(gpa: Allocator, b: *std.ArrayList(u8), v: []const [3]f64, fs: *const Faces, center: [3]f64) !void {
    const s = Sab{ .b = b, .gpa = gpa };
    const nf = fs.count();
    const nl = fs.start.len - 1;
    const nc = fs.idx.len;
    // Each edge is the unordered vertex pair of its two coedges.
    var edge_of = std.AutoHashMap(u64, usize).init(gpa);
    defer edge_of.deinit();
    const coedge_edge = try gpa.alloc(usize, nc);
    defer gpa.free(coedge_edge);
    var edges = std.ArrayList([2]usize).empty; // (lo, hi) vertex indices
    defer edges.deinit(gpa);
    var edge_coedges = std.ArrayList([2]usize).empty;
    defer edge_coedges.deinit(gpa);
    for (0..nl) |l| {
        const q = fs.loop(l);
        for (q, 0..) |a, i| {
            const bb = q[(i + 1) % q.len];
            const key = @as(u64, @min(a, bb)) << 32 | @max(a, bb);
            const ci = fs.start[l] + i;
            const gop = try edge_of.getOrPut(key);
            if (!gop.found_existing) {
                gop.value_ptr.* = edges.items.len;
                try edges.append(gpa, .{ @min(a, bb), @max(a, bb) });
                try edge_coedges.append(gpa, .{ ci, ci });
            } else edge_coedges.items[gop.value_ptr.*][1] = ci;
            coedge_edge[ci] = gop.value_ptr.*;
        }
    }
    const ne = edges.items.len;
    const vertex_edge = try gpa.alloc(usize, v.len);
    defer gpa.free(vertex_edge);
    const vertex_refs = try gpa.alloc(i32, v.len);
    defer gpa.free(vertex_refs);
    @memset(vertex_edge, std.math.maxInt(usize));
    @memset(vertex_refs, 0);
    for (edges.items, 0..) |e, ei| for (e) |x| {
        if (vertex_edge[x] == std.math.maxInt(usize)) vertex_edge[x] = ei;
        vertex_refs[x] += 1;
    };
    // Face `f` is record `F0 + 2f + loops(f)[0]`, its loop `l` is `F0 + 2f + l + 1`,
    // and its plane follows its last loop.
    const F0: i64 = 5;
    const C0: i64 = F0 + 2 * @as(i64, @intCast(nf)) + @as(i64, @intCast(nl));
    const E0: i64 = C0 + @as(i64, @intCast(nc));
    const V0: i64 = E0 + 2 * @as(i64, @intCast(ne));
    const local = struct {
        pub fn at(vv: []const [3]f64, c: [3]f64, i: usize) [3]f64 {
            return sub3(vv[i], c);
        }
    };

    try sabStart(s, center);

    for (0..nf) |f| {
        const ls = fs.loops(f);
        const fi = F0 + 2 * @as(i64, @intCast(f)) + @as(i64, @intCast(ls[0]));
        const pi = F0 + 2 * @as(i64, @intCast(f)) + @as(i64, @intCast(ls[1])) + 1;
        try s.begin("face");
        try s.ptr(if (f + 1 < nf) pi + 1 else -1);
        try s.ptr(fi + 1);
        try s.ptr(4);
        try s.ptr(-1);
        try s.ptr(pi);
        try s.boolean(false); // forward: the face normal is the plane normal
        try s.boolean(false); // single-sided: the body is a closed solid
        try s.end();

        // Newell's normal is exact for a planar polygon and robust for a concave one.
        // Summed over the loops it is the normal of the face with its holes, because a
        // hole winds the other way.
        var nrm = [3]f64{ 0, 0, 0 };
        for (ls[0]..ls[1]) |l| {
            const q = fs.loop(l);
            try s.begin("loop");
            try s.ptr(if (l + 1 < ls[1]) fi + @as(i64, @intCast(l - ls[0])) + 2 else -1);
            try s.ptr(C0 + @as(i64, @intCast(fs.start[l])));
            try s.ptr(fi);
            try s.end();
            for (q, 0..) |a, i| {
                const pa = local.at(v, center, a);
                const pb = local.at(v, center, q[(i + 1) % q.len]);
                nrm[0] += (pa[1] - pb[1]) * (pa[2] + pb[2]);
                nrm[1] += (pa[2] - pb[2]) * (pa[0] + pb[0]);
                nrm[2] += (pa[0] - pb[0]) * (pa[1] + pb[1]);
            }
        }
        const q = fs.loop(ls[0]);
        const o = local.at(v, center, q[0]);
        try s.begin("plane-surface");
        try s.vec(0x13, o);
        try s.vec(0x14, unit3(nrm));
        try s.vec(0x14, unit3(sub3(local.at(v, center, q[1]), o)));
        try s.boolean(false); // forward_v
        for (0..4) |_| try s.boolean(false); // unbounded u and v
        try s.end();
    }

    for (0..nf) |f| {
        const ls = fs.loops(f);
        for (ls[0]..ls[1]) |l| {
            const q = fs.loop(l);
            const base = fs.start[l];
            for (q, 0..) |a, i| {
                const ci = base + i;
                const ei = coedge_edge[ci];
                const pair = edge_coedges.items[ei];
                const partner = if (pair[0] == ci) pair[1] else pair[0];
                try s.begin("coedge");
                try s.ptr(C0 + @as(i64, @intCast(base + (i + 1) % q.len)));
                try s.ptr(C0 + @as(i64, @intCast(base + (i + q.len - 1) % q.len)));
                try s.ptr(C0 + @as(i64, @intCast(partner)));
                try s.ptr(E0 + 2 * @as(i64, @intCast(ei)));
                // Reversed when the coedge runs from the edge's higher vertex to its lower.
                try s.boolean(a != edges.items[ei][0]);
                try s.ptr(F0 + 2 * @as(i64, @intCast(f)) + @as(i64, @intCast(l)) + 1);
                try s.int(0x04, 0);
                try s.ptr(-1);
                try s.end();
            }
        }
    }

    for (edges.items, 0..) |e, ei| {
        const pa = local.at(v, center, e[0]);
        const pb = local.at(v, center, e[1]);
        try s.begin("edge");
        try s.ptr(V0 + 2 * @as(i64, @intCast(e[0])));
        try s.double(0);
        try s.ptr(V0 + 2 * @as(i64, @intCast(e[1])));
        try s.double(dist3(pa, pb));
        try s.ptr(C0 + @as(i64, @intCast(edge_coedges.items[ei][0])));
        try s.ptr(E0 + 2 * @as(i64, @intCast(ei)) + 1);
        try s.boolean(false);
        try s.str(0x07, "unknown");
        try s.end();

        try s.begin("straight-curve");
        try s.vec(0x13, pa);
        try s.vec(0x14, unit3(sub3(pb, pa)));
        try s.boolean(false);
        try s.boolean(false);
        try s.end();
    }

    for (0..v.len) |i| {
        try s.begin("vertex");
        try s.ptr(E0 + 2 * @as(i64, @intCast(vertex_edge[i])));
        try s.int(0x04, vertex_refs[i]);
        try s.ptr(V0 + 2 * @as(i64, @intCast(i)) + 1);
        try s.end();

        try s.begin("point");
        try s.vec(0x13, local.at(v, center, i));
        try s.end();
    }
    try s.entityType("End-of-ASM-data");
}

/// A clamped B-spline surface for `writeSabSurface`, in export units. `points` holds the
/// cartesian net at i·n[1] + j, so v varies fastest, as `nurbs_nodes.Surface` stores it.
/// `knots` holds the expanded knots of u and v. `weights` is null for a polynomial net.
pub const SabSurface = struct {
    n: [2]usize,
    degree: [2]usize,
    knots: [2][]const f64,
    points: []const [3]f64,
    weights: ?[]const f64,
    /// Closed in u and in v: the opposite boundary curves of the net coincide.
    closed: [2]bool = .{ false, false },

    /// The net index of the m-th control point of the boundary curve `c` of `sab_sides`.
    pub fn at(sf: SabSurface, c: SabSide, m: usize) usize {
        const far = [2]usize{ sf.n[0] - 1, sf.n[1] - 1 };
        return if (c.dir == 0) m * sf.n[1] + c.end * far[1] else c.end * far[0] * sf.n[1] + m;
    }
    pub fn weight(sf: SabSurface, i: usize) f64 {
        return if (sf.weights) |w| w[i] else 1;
    }
};

/// One boundary curve of a `SabSurface`. `dir` is the direction it runs in, 0 for u. `end`
/// is 1 at the far end of the other direction. A reversed coedge runs against the curve.
const SabSide = struct { dir: u1, end: u1, reversed: bool, from: u2, to: u2 };

/// The loop of a sheet face counterclockwise in (u, v), as the rosetta streams write it.
/// Corner 0 is S(u0, v0), 1 is S(u1, v0), 2 is S(u1, v1) and 3 is S(u0, v1). `from` and
/// `to` are the corners at the start and end of the curve.
pub const sab_sides = [4]SabSide{
    .{ .dir = 1, .end = 0, .reversed = true, .from = 0, .to = 3 },
    .{ .dir = 0, .end = 0, .reversed = false, .from = 0, .to = 1 },
    .{ .dir = 1, .end = 1, .reversed = false, .from = 1, .to = 2 },
    .{ .dir = 0, .end = 1, .reversed = true, .from = 3, .to = 2 },
};

/// The fit tolerance of a spline subtype that is the exact geometry. ACIS reads it as the
/// distance between the spline and the exact geometry it approximates. A fitted curve states
/// its measured deviation in `SabBody`.
pub const sab_fitol = 1e-6;

/// The knots of a clamped expanded knot vector as ACIS stores them: the vector without its
/// first and last knot, as (value, multiplicity) pairs. Returns the pair count, and writes
/// the pairs when `s` is not null.
fn sabKnots(s: ?Sab, k: []const f64) !i32 {
    var count: i32 = 0;
    var i: usize = 1;
    while (i + 1 < k.len) {
        var j = i + 1;
        while (j + 1 < k.len and k[j] == k[i]) j += 1;
        if (s) |w| {
            try w.double(k[i]);
            try w.int(0x04, @intCast(j - i));
        }
        count += 1;
        i = j;
    }
    return count;
}

/// Whether each corner of `sab_sides` sits at the far end of u and of v.
pub const sab_corner_uv = [4][2]bool{ .{ false, false }, .{ true, false }, .{ true, true }, .{ false, true } };

/// The loop of the sheet face of a `SabSurface`. A side of `sab_sides` whose control
/// points all lie within 1e-6 export units of each other, ACIS's resabs, collapses to a
/// point. ACIS marks it as a singular end of the surface and the loop skips it, as on the
/// poles of the rosetta case solid.sphere.offset. A surface that collapses at v0 and v1
/// has the u0 and u1 sides as its loop.
pub const SabLoop = struct {
    /// The kept sides as indices of `sab_sides`, in loop order.
    sides: [4]usize = undefined,
    n: usize = 0,
    /// The vertex of each corner. Corners on a collapsed side share it.
    vertex: [4]usize = undefined,
    nv: usize = 0,
    /// The ACIS singularity of u and of v: 1 at the low end, 2 at the high end, 3 at both.
    singular: [2]i32 = .{ 0, 0 },
    /// The reason the loop cannot be written, or null.
    declined: ?[]const u8 = null,
};

/// The reason ACIS cannot read the knots of `sf`, or null. ACIS reads only clamped knots
/// here: each end knot has multiplicity degree + 1 and each inner knot at most degree.
pub fn sabKnotsDeclined(sf: SabSurface) ?[]const u8 {
    for (0..2) |d| {
        const k = sf.knots[d];
        const p = sf.degree[d];
        if (p == 0 or k.len != sf.n[d] + p + 1) return "knot_count";
        for (0..p + 1) |i| if (k[i] != k[0] or k[k.len - 1 - i] != k[k.len - 1]) return "unclamped_knots";
        if (!(k[k.len - 1] > k[0])) return "empty_knot_range";
        var i: usize = p + 1;
        while (i < k.len - p - 1) {
            var j = i;
            while (j < k.len - p - 1 and k[j] == k[i]) j += 1;
            if (j - i > p) return "inner_knot_multiplicity";
            i = j;
        }
    }
    return null;
}

/// The net P00, P01, P10, P11 of a 2x2 degree 1x1 patch whose full rectangle is the face of
/// `s`, when `s` is an affine 2x2 net trimmed by one counterclockwise convex loop of four
/// straight sides. Corner 0 of `sab_sides` is the loop's first point. On an affine patch the
/// four corners lie in the surface's plane, so the patch is the trimmed face exactly.
pub fn polygonQuad(s: *const nurbs_nodes.Surface) ?[4][3]f64 {
    if (!s.affine or s.n[0] != 2 or s.n[1] != 2 or s.loops.len != 1 or s.trim == null) return null;
    const l = s.loops[0];
    if (!(l.area > 0)) return null;
    var uv: [4][2]f64 = undefined;
    var m: usize = 0;
    for (s.trim.?.pieces[l.first..][0..l.count]) |p| {
        if (p.degree != 1 or p.weights != null or p.points.len < 2) return null;
        for (p.points[0 .. p.points.len - 1]) |q| {
            if (m == 4) return null;
            uv[m] = .{ q[0], q[1] };
            m += 1;
        }
    }
    if (m != 4) return null;
    for (0..4) |i| {
        const a = uv[i];
        const b = uv[(i + 1) % 4];
        const c = uv[(i + 2) % 4];
        if (!((b[0] - a[0]) * (c[1] - b[1]) - (b[1] - a[1]) * (c[0] - b[0]) > 0)) return null;
    }
    const ku = s.knots[0];
    const kv = s.knots[1];
    var q: [4][3]f64 = undefined;
    for (&q, uv) |*o, t| {
        const a = (t[0] - ku[0]) / (ku[ku.len - 1] - ku[0]);
        const b = (t[1] - kv[0]) / (kv[kv.len - 1] - kv[0]);
        for (0..3) |d| o[d] = (1 - a) * (1 - b) * s.points[0][d] + (1 - a) * b * s.points[1][d] + a * (1 - b) * s.points[2][d] + a * b * s.points[3][d];
    }
    return .{ q[0], q[3], q[1], q[2] };
}

/// The loop of `sf`, whose knots must pass `sabKnotsDeclined`. A face needs two kept sides or
/// more, each between two vertices, with every pair of vertices more than resabs apart.
pub fn sabLoop(sf: SabSurface) SabLoop {
    var lp = SabLoop{};
    if (sabKnotsDeclined(sf)) |d| return .{ .declined = d };
    var root = [4]usize{ 0, 1, 2, 3 };
    for (sab_sides, 0..) |c, ci| {
        const first = sf.points[sf.at(c, 0)];
        const point = for (1..sf.n[c.dir]) |m| {
            if (dist3(sf.points[sf.at(c, m)], first) > 1e-6) break false;
        } else true;
        if (!point) {
            lp.sides[lp.n] = ci;
            lp.n += 1;
            continue;
        }
        // The low end of the side's other direction is 1, its high end 2.
        lp.singular[1 - @as(usize, c.dir)] |= @as(i32, 1) << c.end;
        const a = root[c.from];
        const b = root[c.to];
        for (&root) |*r| if (r.* == b) {
            r.* = a;
        };
    }
    if (lp.n < 2) return .{ .declined = "collapsed" };
    var first_corner: [4]usize = undefined;
    for (0..4) |k| {
        lp.vertex[k] = for (0..lp.nv) |v| {
            if (root[first_corner[v]] == root[k]) break v;
        } else blk: {
            first_corner[lp.nv] = k;
            lp.nv += 1;
            break :blk lp.nv - 1;
        };
    }
    for (lp.sides[0..lp.n]) |ci| if (lp.vertex[sab_sides[ci].from] == lp.vertex[sab_sides[ci].to]) return .{ .declined = "closed_boundary" };
    for (0..lp.nv) |a| for (a + 1..lp.nv) |b| {
        if (dist3(sf.points[sabCornerAt(sf, first_corner[a])], sf.points[sabCornerAt(sf, first_corner[b])]) <= 1e-6) return .{ .declined = "corners_meet" };
    };
    return lp;
}

/// Write `sf` as a `spline-surface` record with an `exact_spl_sur` subtype, with the ACIS
/// singularity `singular` of `SabLoop`. A closed direction is written as 2, as the rosetta
/// Vectorworks streams write every closed surface. The record layout follows the ACIS 223
/// streams of the rosetta cases nurbs.surface.rational and nurbs.from_conversion.extrude.
fn sabSplineSurface(s: Sab, sf: SabSurface, singular: [2]i32, center: [3]f64) !void {
    const nurbs = if (sf.weights) |w| for (w) |x| {
        if (x != 1) break true;
    } else false else false;
    try s.begin("spline-surface");
    try s.boolean(false);
    try s.tag(0x0f);
    try s.str(0x0d, "exact_spl_sur");
    try s.int(0x04, 20900);
    try s.int(0x15, 0);
    try s.str(0x0d, if (nurbs) "nurbs" else "nubs");
    try s.int(0x04, @intCast(sf.degree[0]));
    try s.int(0x04, @intCast(sf.degree[1]));
    if (nurbs) try s.str(0x0d, "both");
    try s.int(0x15, if (sf.closed[0]) 2 else 0);
    try s.int(0x15, if (sf.closed[1]) 2 else 0);
    try s.int(0x15, singular[0]);
    try s.int(0x15, singular[1]);
    try s.int(0x04, try sabKnots(null, sf.knots[0]));
    try s.int(0x04, try sabKnots(null, sf.knots[1]));
    _ = try sabKnots(s, sf.knots[0]);
    _ = try sabKnots(s, sf.knots[1]);
    // ACIS stores the net with u varying fastest.
    for (0..sf.n[1]) |j| for (0..sf.n[0]) |i| {
        const q = i * sf.n[1] + j;
        for (sub3(sf.points[q], center)) |x| try s.double(x);
        if (nurbs) try s.double(sf.weight(q));
    };
    try s.double(sab_fitol);
    for (0..6) |_| try s.int(0x04, 0);
    // Every rosetta surface ends with these fields, whatever its knot range.
    try s.boolean(false);
    for ([_]f64{ 1, 0, 1, 0 }) |x| {
        try s.boolean(true);
        try s.double(x);
    }
    try s.int(0x15, 0);
    try s.tag(0x10);
    for (0..4) |_| try s.boolean(false);
    try s.end();
}

/// Write an `intcurve-curve` record with an `exact_int_cur` subtype: the clamped B-spline of
/// expanded knots `knots`, control points `pts` and weights `ws`. Its form is closed when
/// `closed`, as the rosetta case nurbs.surface.revolved writes a circle, else open. Its
/// surface is subtype `surface` of the stream. Its range is the knot domain.
fn sabIntcurve(s: Sab, degree: usize, knots: []const f64, pts: []const [3]f64, ws: []const f64, closed: bool, fitol: f64, surface: i32, center: [3]f64) !void {
    const nurbs = for (ws) |x| {
        if (x != 1) break true;
    } else false;
    try s.begin("intcurve-curve");
    try s.boolean(false);
    try s.tag(0x0f);
    try s.str(0x0d, "exact_int_cur");
    try s.int(0x04, 21500);
    try s.int(0x15, 0);
    try s.str(0x0d, if (nurbs) "nurbs" else "nubs");
    try s.int(0x04, @intCast(degree));
    try s.int(0x15, @intFromBool(closed));
    try s.int(0x04, try sabKnots(null, knots));
    _ = try sabKnots(s, knots);
    for (pts, ws) |p, wt| {
        for (sub3(p, center)) |x| try s.double(x);
        if (nurbs) try s.double(wt);
    }
    try s.double(fitol);
    try s.str(0x0d, "spline");
    try s.boolean(false);
    try s.tag(0x0f);
    try s.str(0x0d, "ref");
    try s.int(0x04, surface);
    try s.tag(0x10);
    for (0..4) |_| try s.boolean(false);
    try s.str(0x0d, "null_surface");
    try s.str(0x0d, "nullbs");
    try s.str(0x0d, "nullbs");
    try s.boolean(false);
    try s.boolean(false);
    for (0..4) |_| try s.int(0x04, 0);
    for ([2]f64{ knots[degree], knots[knots.len - 1 - degree] }) |x| {
        try s.boolean(true);
        try s.double(x);
    }
    try s.int(0x15, 4);
    try s.int(0x15, 4);
    try s.tag(0x10);
    try s.boolean(false);
    try s.boolean(false);
    try s.end();
}

/// Write a `pcurve` record with an `exp_par_cur` subtype on surface subtype `surface`: the
/// pcurve `pc` over its edge's parameter range `t`. The pcurve runs with the coedge, so a
/// reversed coedge's pcurve runs over the negated range.
fn sabPcurve(s: Sab, t: [2]f64, reversed: bool, pc: SabBody.Pcurve, surface: i32) !void {
    const line_knots = [4]f64{ t[0], t[0], t[1], t[1] };
    const degree: usize, const knots: []const f64, const n = switch (pc) {
        .line => .{ 1, &line_knots, 2 },
        .spline => |sp| .{ sp.degree, sp.knots, sp.points.len },
    };
    try s.begin("pcurve");
    try s.int(0x04, 0);
    try s.boolean(false);
    try s.tag(0x0f);
    try s.str(0x0d, "exp_par_cur");
    try s.str(0x0d, "nubs");
    try s.int(0x04, @intCast(degree));
    try s.int(0x15, 0);
    const ks = try s.gpa.alloc(f64, knots.len);
    defer s.gpa.free(ks);
    for (ks, 0..) |*q, m| q.* = if (reversed) -knots[knots.len - 1 - m] else knots[m];
    try s.int(0x04, try sabKnots(null, ks));
    _ = try sabKnots(s, ks);
    for (0..n) |m| {
        const q = if (reversed) n - 1 - m else m;
        const uv = switch (pc) {
            .line => |l| l[q],
            .spline => |sp| sp.points[q],
        };
        for (uv) |x| try s.double(x);
    }
    try s.double(switch (pc) {
        .line => sab_fitol,
        .spline => |sp| sp.fitol,
    });
    try s.str(0x0d, "spline");
    try s.boolean(false);
    try s.tag(0x0f);
    try s.str(0x0d, "ref");
    try s.int(0x04, surface);
    try s.tag(0x10);
    for (0..4) |_| try s.boolean(false);
    try s.tag(0x10);
    try s.double(0);
    try s.double(0);
    try s.end();
}

/// A solid of one shell per lump for `writeSabBody`, in export units.
pub const SabBody = struct {
    faces: []const Face,
    /// The first face of each lump after the first, increasing.
    lumps: []const usize = &.{},
    /// A face is a whole horn torus, its major radius equal to its minor (solid.sweep.circle).
    /// The acis-off export writes such a body's faces where its wire sections are missing.
    horn: bool = false,
    loops: []const Loop,
    coedges: []const Coedge,
    edges: []const Bedge,
    points: []const [3]f64,

    pub const Surface = union(enum) {
        /// A plane through `p` with unit normal `n` and unit u direction `x`.
        plane: struct { p: [3]f64, n: [3]f64, x: [3]f64 },
        spline: struct { sf: SabSurface, singular: [2]i32 },
    };
    pub const Face = struct {
        surface: Surface,
        /// The face normal is the negated surface normal.
        reversed: bool,
        /// The face's loops as a range of `loops`.
        loops: [2]usize,
    };
    /// The coedges of loop `l` are `coedges[first..end]` in loop order.
    pub const Loop = struct { face: usize, first: usize, end: usize };
    pub const Coedge = struct {
        /// Null on a boundary edge of a sheet.
        partner: ?usize,
        edge: usize,
        reversed: bool,
        loop: usize,
        /// On a spline face: the curve in (u, v) under the edge, over the edge's parameter range.
        pcurve: ?Pcurve = null,
    };
    pub const Pcurve = union(enum) {
        /// The line from the (u, v) of the edge's start vertex to that of its end vertex.
        line: [2][2]f64,
        /// A clamped non-rational B-spline with expanded knots, cubic unless `degree` says.
        /// `fitol` is the largest distance between its surface point and the edge curve.
        spline: struct { knots: []const f64, points: []const [2]f64, fitol: f64 = sab_fitol, degree: usize = 3 },
    };
    /// An edge from vertex `v[0]` at curve parameter `t[0]` to `v[1]` at `t[1]`, along its
    /// curve. `coedge` is one of its coedges.
    pub const Bedge = struct { v: [2]usize, t: [2]f64, coedge: usize, curve: Curve };
    pub const Curve = union(enum) {
        /// A straight line through `p` along the unit vector `d`. The parameter is the
        /// distance from `p`.
        line: struct { p: [3]f64, d: [3]f64 },
        /// A clamped B-spline with expanded knots, lying on the spline surface of face `face`.
        /// `fitol` is the largest distance of a fitted curve from the surfaces it lies on.
        /// `closed` is set when its ends meet.
        spline: struct { degree: usize, knots: []const f64, points: []const [3]f64, weights: []const f64, face: usize, fitol: f64 = sab_fitol, closed: bool = false },
    };
};

/// `body` turned by the rotation whose rows `r` are the images of the axes, then moved by `o`,
/// as `unsup_nodes.SolidResult.toWorld` places a point.
pub fn sabMove(a: Allocator, body: SabBody, r: [3][3]f64, o: [3]f64) !SabBody {
    const T = struct {
        r: [3][3]f64,
        o: [3]f64,
        pub fn dir(t: @This(), d: [3]f64) [3]f64 {
            return add3(add3(scale3(t.r[0], d[0]), scale3(t.r[1], d[1])), scale3(t.r[2], d[2]));
        }
        pub fn pt(t: @This(), p: [3]f64) [3]f64 {
            return add3(t.o, t.dir(p));
        }
        pub fn pts(t: @This(), al: Allocator, ps: []const [3]f64) ![]const [3]f64 {
            const out = try al.alloc([3]f64, ps.len);
            for (out, ps) |*q, p| q.* = t.pt(p);
            return out;
        }
    };
    const t = T{ .r = r, .o = o };
    const faces = try a.dupe(SabBody.Face, body.faces);
    for (faces) |*f| switch (f.surface) {
        .plane => |*pl| pl.* = .{ .p = t.pt(pl.p), .n = t.dir(pl.n), .x = t.dir(pl.x) },
        .spline => |*sp| sp.sf.points = try t.pts(a, sp.sf.points),
    };
    const edges = try a.dupe(SabBody.Bedge, body.edges);
    for (edges) |*e| switch (e.curve) {
        .line => |*l| l.* = .{ .p = t.pt(l.p), .d = t.dir(l.d) },
        .spline => |*sp| sp.points = try t.pts(a, sp.points),
    };
    var out = body;
    out.faces = faces;
    out.edges = edges;
    out.points = try t.pts(a, body.points);
    return out;
}

/// Write `body` as a SAB stream.
///
/// Records: 0 to 4 as `sabStart`, then per face the face, its surface and its loops, then
/// per coedge the coedge and its pcurve when it has one, then per edge the edge and its
/// curve, then per vertex the vertex and its point. A `ref N` names the N-th subtype of the
/// stream in write order, nested subtypes included, as in the rosetta case
/// solid.generic.from_csg. Each spline surface is written in full once, so its edge curves
/// and pcurves name it by `ref`. The geometry is stored relative to `center`, as in `writeSab`.
pub fn writeSabBody(gpa: Allocator, b: *std.ArrayList(u8), body: SabBody, center: [3]f64) !void {
    const s = Sab{ .b = b, .gpa = gpa };
    const face_rec = try gpa.alloc(i64, body.faces.len);
    defer gpa.free(face_rec);
    const surface_sub = try gpa.alloc(i32, body.faces.len);
    defer gpa.free(surface_sub);
    const coedge_rec = try gpa.alloc(i64, body.coedges.len);
    defer gpa.free(coedge_rec);
    const edge_refs = try gpa.alloc(i32, body.points.len);
    defer gpa.free(edge_refs);
    const vertex_edge = try gpa.alloc(usize, body.points.len);
    defer gpa.free(vertex_edge);
    const lump_rec = try gpa.alloc(i64, body.lumps.len + 1);
    defer gpa.free(lump_rec);
    const face_lump = try gpa.alloc(usize, body.faces.len);
    defer gpa.free(face_lump);
    lump_rec[0] = 3;
    for (body.lumps, 0..) |l, i| std.debug.assert(l > (if (i == 0) 0 else body.lumps[i - 1]) and l < body.faces.len);
    var r: i64 = 5;
    var sub: i32 = 0;
    var lump: usize = 0;
    for (body.faces, face_rec, surface_sub, face_lump, 0..) |f, *fr, *ss, *fl, fi| {
        // Each lump after the first writes its lump and shell before its first face.
        if (lump < body.lumps.len and body.lumps[lump] == fi) {
            lump += 1;
            lump_rec[lump] = r;
            r += 2;
        }
        fl.* = lump;
        fr.* = r;
        r += 2 + @as(i64, @intCast(f.loops[1] - f.loops[0]));
        ss.* = -1;
        if (f.surface == .spline) {
            ss.* = sub;
            sub += 1;
        }
    }
    for (body.coedges, coedge_rec) |c, *cr| {
        cr.* = r;
        r += if (c.pcurve != null) 2 else 1;
    }
    const E0 = r;
    const V0 = E0 + 2 * @as(i64, @intCast(body.edges.len));
    @memset(edge_refs, 0);
    for (body.edges, 0..) |e, ei| for (e.v, 0..) |v, end| {
        if (end == 1 and v == e.v[0]) continue;
        if (edge_refs[v] == 0) vertex_edge[v] = ei;
        edge_refs[v] += 1;
    };
    const loop_rec = struct {
        pub fn at(bd: SabBody, frs: []const i64, l: usize) i64 {
            const f = bd.loops[l].face;
            return frs[f] + 2 + @as(i64, @intCast(l - bd.faces[f].loops[0]));
        }
    }.at;

    try sabStartLumps(s, center, if (body.lumps.len > 0) lump_rec[1] else -1);

    for (body.faces, 0..) |f, fi| {
        const fl = face_lump[fi];
        if (fl > 0 and body.lumps[fl - 1] == fi) try sabLump(s, lump_rec[fl], if (fl < body.lumps.len) lump_rec[fl + 1] else -1, face_rec[fi]);
        try s.begin("face");
        try s.ptr(if (fi + 1 < body.faces.len and face_lump[fi + 1] == fl) face_rec[fi + 1] else -1);
        try s.ptr(face_rec[fi] + 2);
        try s.ptr(lump_rec[fl] + 1);
        try s.ptr(-1);
        try s.ptr(face_rec[fi] + 1);
        try s.boolean(f.reversed);
        try s.boolean(false); // single-sided, as the rosetta solids and sheets
        try s.end();

        switch (f.surface) {
            .plane => |pl| {
                try s.begin("plane-surface");
                try s.vec(0x13, sub3(pl.p, center));
                try s.vec(0x14, pl.n);
                try s.vec(0x14, pl.x);
                try s.boolean(false); // forward_v
                for (0..4) |_| try s.boolean(false); // unbounded u and v
                try s.end();
            },
            .spline => |sp| try sabSplineSurface(s, sp.sf, sp.singular, center),
        }

        for (f.loops[0]..f.loops[1]) |l| {
            try s.begin("loop");
            try s.ptr(if (l + 1 < f.loops[1]) loop_rec(body, face_rec, l + 1) else -1);
            try s.ptr(coedge_rec[body.loops[l].first]);
            try s.ptr(face_rec[fi]);
            try s.end();
        }
    }

    for (body.loops, 0..) |lp, l| {
        const n = lp.end - lp.first;
        for (lp.first..lp.end) |ci| {
            const c = body.coedges[ci];
            const k = ci - lp.first;
            try s.begin("coedge");
            try s.ptr(coedge_rec[lp.first + (k + 1) % n]);
            try s.ptr(coedge_rec[lp.first + (k + n - 1) % n]);
            try s.ptr(if (c.partner) |p| coedge_rec[p] else -1);
            try s.ptr(E0 + 2 * @as(i64, @intCast(c.edge)));
            try s.boolean(c.reversed);
            try s.ptr(loop_rec(body, face_rec, l));
            try s.int(0x04, 0);
            try s.ptr(if (c.pcurve != null) coedge_rec[ci] + 1 else -1);
            try s.end();
            if (c.pcurve) |pc| {
                try sabPcurve(s, body.edges[c.edge].t, c.reversed, pc, surface_sub[lp.face]);
            }
        }
    }

    for (body.edges, 0..) |e, ei| {
        try s.begin("edge");
        try s.ptr(V0 + 2 * @as(i64, @intCast(e.v[0])));
        try s.double(e.t[0]);
        try s.ptr(V0 + 2 * @as(i64, @intCast(e.v[1])));
        try s.double(e.t[1]);
        try s.ptr(coedge_rec[e.coedge]);
        try s.ptr(E0 + 2 * @as(i64, @intCast(ei)) + 1);
        try s.boolean(false);
        try s.str(0x07, "unknown");
        try s.end();

        switch (e.curve) {
            .line => |ln| {
                try s.begin("straight-curve");
                try s.vec(0x13, sub3(ln.p, center));
                try s.vec(0x14, ln.d);
                try s.boolean(false);
                try s.boolean(false);
                try s.end();
            },
            .spline => |sp| try sabIntcurve(s, sp.degree, sp.knots, sp.points, sp.weights, sp.closed, sp.fitol, surface_sub[sp.face], center),
        }
    }

    for (body.points, 0..) |p, v| {
        try s.begin("vertex");
        try s.ptr(E0 + 2 * @as(i64, @intCast(vertex_edge[v])));
        try s.int(0x04, edge_refs[v]);
        try s.ptr(V0 + 2 * @as(i64, @intCast(v)) + 1);
        try s.end();

        try s.begin("point");
        try s.vec(0x13, sub3(p, center));
        try s.end();
    }
    try s.entityType("End-of-ASM-data");
}

/// The sheet body of the band `r` of `sf`, the net of `sb` scaled by `k` to export
/// units. `sf` is closed in exactly one direction c, which the band spans. The band runs over
/// [a, b] of the other direction o. Its face lies on the full net, as in the rosetta case
/// nurbs.surface.revolved. Its loop is the seam edge from o = a to o = b at the low end of c,
/// used by two partner coedges, and the closed edges at o = a and o = b along c. A band end on
/// a net boundary that collapses to a point is a singular end of the surface and has no edge,
/// as the apex of that case. Returns null and sets `why` when it cannot write the band.
pub fn sabBand(a: Allocator, sb: bsa.Surface, r: bsa.Rect, sf: SabSurface, k: f64, why: *[]const u8) !?SabBody {
    if (sabKnotsDeclined(sf)) |d| {
        why.* = d;
        return null;
    }
    if (sb.h.len != sf.points.len or !std.mem.eql(f64, sb.bu.u, sf.knots[0]) or !std.mem.eql(f64, sb.bv.u, sf.knots[1])) {
        why.* = "band_net";
        return null;
    }
    const c: usize = if (sf.closed[0]) 0 else 1;
    const o = 1 - c;
    const d = sb.domain();
    const lo = [2]f64{ d.u0, d.v0 };
    const hi = [2]f64{ d.u1, d.v1 };
    const band = [2][2]f64{ .{ r.u0, r.u1 }, .{ r.v0, r.v1 } };
    if (band[c][0] != lo[c] or band[c][1] != hi[c]) {
        why.* = "closed";
        return null;
    }
    const uvAt = struct {
        pub fn f(dir: usize, along: f64, across: f64) [2]f64 {
            var q: [2]f64 = undefined;
            q[dir] = along;
            q[1 - dir] = across;
            return q;
        }
    }.f;

    var rings: [2][]const [3]f64 = undefined;
    var ring_ws: [2][]const f64 = undefined;
    var kept = [2]bool{ true, true };
    var singular = [2]i32{ 0, 0 };
    for (0..2) |e| {
        const h = try a.alloc([4]f64, sf.n[c]);
        sb.isoNet(o == 0, band[o][e], h) catch {
            why.* = "band_ring";
            return null;
        };
        const pts = try a.alloc([3]f64, h.len);
        const ws = try a.alloc(f64, h.len);
        for (h, pts, ws) |q, *p, *wt| {
            p.* = .{ k * q[0] / q[3], k * q[1] / q[3], k * q[2] / q[3] };
            wt.* = if (sf.weights == null) 1 else q[3];
        }
        rings[e] = pts;
        ring_ws[e] = ws;
        for (pts[1..]) |p| {
            if (dist3(p, pts[0]) > 1e-6) break;
        } else {
            if (band[o][e] != (if (e == 0) lo[o] else hi[o])) {
                why.* = "collapsed";
                return null;
            }
            kept[e] = false;
            singular[o] |= @as(i32, 1) << @intCast(e);
        }
    }
    if (dist3(rings[0][0], rings[1][0]) <= 1e-6) {
        why.* = "corners_meet";
        return null;
    }

    const seam_side = SabSide{ .dir = @intCast(o), .end = 0, .reversed = false, .from = 0, .to = 0 };
    const seam_pts = try a.alloc([3]f64, sf.n[o]);
    const seam_ws = try a.alloc(f64, sf.n[o]);
    for (seam_pts, seam_ws, 0..) |*p, *wt, m| {
        p.* = sf.points[sf.at(seam_side, m)];
        wt.* = sf.weight(sf.at(seam_side, m));
    }
    var coedges: [4]SabBody.Coedge = undefined;
    var edges: [3]SabBody.Bedge = undefined;
    var seam: [2]usize = undefined;
    var nc: usize = 0;
    var ne: usize = 1;
    for (sab_sides) |side| {
        const e: usize = side.end;
        if (side.dir == o) {
            const at = if (e == 0) lo[c] else hi[c];
            coedges[nc] = .{ .partner = null, .edge = 0, .reversed = side.reversed, .loop = 0, .pcurve = .{ .line = .{ uvAt(o, band[o][0], at), uvAt(o, band[o][1], at) } } };
            seam[e] = nc;
        } else {
            if (!kept[e]) continue;
            edges[ne] = .{ .v = .{ e, e }, .t = .{ lo[c], hi[c] }, .coedge = nc, .curve = .{ .spline = .{ .degree = sf.degree[c], .knots = sf.knots[c], .points = rings[e], .weights = ring_ws[e], .face = 0, .closed = true } } };
            coedges[nc] = .{ .partner = null, .edge = ne, .reversed = side.reversed, .loop = 0, .pcurve = .{ .line = .{ uvAt(o, band[o][e], lo[c]), uvAt(o, band[o][e], hi[c]) } } };
            ne += 1;
        }
        nc += 1;
    }
    coedges[seam[0]].partner = seam[1];
    coedges[seam[1]].partner = seam[0];
    edges[0] = .{ .v = .{ 0, 1 }, .t = band[o], .coedge = seam[0], .curve = .{ .spline = .{ .degree = sf.degree[o], .knots = sf.knots[o], .points = seam_pts, .weights = seam_ws, .face = 0 } } };
    const faces = try a.alloc(SabBody.Face, 1);
    faces[0] = .{ .surface = .{ .spline = .{ .sf = sf, .singular = singular } }, .reversed = false, .loops = .{ 0, 1 } };
    const loops = try a.alloc(SabBody.Loop, 1);
    loops[0] = .{ .face = 0, .first = 0, .end = nc };
    return .{
        .faces = faces,
        .loops = loops,
        .coedges = try a.dupe(SabBody.Coedge, coedges[0..nc]),
        .edges = try a.dupe(SabBody.Bedge, edges[0..ne]),
        .points = try a.dupe([3]f64, &.{ rings[0][0], rings[1][0] }),
    };
}

/// The net index of corner `k` of `sab_sides`.
pub fn sabCornerAt(sf: SabSurface, k: usize) usize {
    const i = if (sab_corner_uv[k][0]) sf.n[0] - 1 else 0;
    const j = if (sab_corner_uv[k][1]) sf.n[1] - 1 else 0;
    return i * sf.n[1] + j;
}

/// The sheet body of `sf`, closed in direction `d` and open in the other: one face whose loop
/// runs as `sab_sides` does. The two boundary curves that coincide are one seam edge of two
/// partner coedges, and each of the other two runs from a vertex back to it on a closed
/// curve, as the rosetta case spatial.extrude_along_path.single writes its tube. The seam's
/// curve is the boundary curve at the low end of `d`. It declines when the knots fail
/// `sabKnotsDeclined`, when the two seam curves' control points lie more than resabs apart or
/// their weights differ, or when a boundary curve collapses to a point.
pub fn sabSeamBody(a: Allocator, sf: SabSurface, d: u1) !union(enum) { body: SabBody, declined: []const u8 } {
    if (sabKnotsDeclined(sf)) |why| return .{ .declined = why };
    const range = [2][2]f64{
        .{ sf.knots[0][0], sf.knots[0][sf.knots[0].len - 1] },
        .{ sf.knots[1][0], sf.knots[1][sf.knots[1].len - 1] },
    };
    // The seam runs along the open direction. Its two sides are the low and the high end of d.
    const seam_dir: u1 = 1 - d;
    const low = for (sab_sides, 0..) |c, ci| {
        if (c.dir == seam_dir and c.end == 0) break ci;
    } else unreachable;
    const high = for (sab_sides, 0..) |c, ci| {
        if (c.dir == seam_dir and c.end == 1) break ci;
    } else unreachable;
    for (0..sf.n[seam_dir]) |m| {
        const i = sf.at(sab_sides[low], m);
        const j = sf.at(sab_sides[high], m);
        if (dist3(sf.points[i], sf.points[j]) > 1e-6 or sf.weight(i) != sf.weight(j)) return .{ .declined = "seam_gap" };
    }
    for (sab_sides) |c| {
        const first = sf.points[sf.at(c, 0)];
        for (1..sf.n[c.dir]) |m| {
            if (dist3(sf.points[sf.at(c, m)], first) > 1e-6) break;
        } else return .{ .declined = "closed_singular" };
    }
    // The corners at the low end of the seam are vertex 0, those at its high end vertex 1.
    var vertex: [4]usize = undefined;
    for (&vertex, 0..) |*v, k| v.* = @intFromBool(sab_corner_uv[k][seam_dir]);
    const points = try a.dupe([3]f64, &.{ sf.points[sabCornerAt(sf, sab_sides[low].from)], sf.points[sabCornerAt(sf, sab_sides[low].to)] });
    if (dist3(points[0], points[1]) <= 1e-6) return .{ .declined = "corners_meet" };

    const edges = try a.alloc(SabBody.Bedge, 3);
    const coedges = try a.alloc(SabBody.Coedge, 4);
    var next_edge: usize = 1;
    for (sab_sides, 0..) |c, ci| {
        const seam = ci == low or ci == high;
        const ei = if (seam) 0 else next_edge;
        if (!seam) next_edge += 1;
        const uv = [2][2]f64{
            .{ range[0][@intFromBool(sab_corner_uv[c.from][0])], range[1][@intFromBool(sab_corner_uv[c.from][1])] },
            .{ range[0][@intFromBool(sab_corner_uv[c.to][0])], range[1][@intFromBool(sab_corner_uv[c.to][1])] },
        };
        coedges[ci] = .{
            .partner = if (ci == low) high else if (ci == high) low else null,
            .edge = ei,
            .reversed = c.reversed,
            .loop = 0,
            .pcurve = .{ .line = uv },
        };
        if (ci == high) continue;
        const n = sf.n[c.dir];
        const pts = try a.alloc([3]f64, n);
        const ws = try a.alloc(f64, n);
        for (pts, ws, 0..) |*p, *wt, m| {
            p.* = sf.points[sf.at(c, m)];
            wt.* = sf.weight(sf.at(c, m));
        }
        edges[ei] = .{
            .v = .{ vertex[c.from], vertex[c.to] },
            .t = range[c.dir],
            .coedge = ci,
            .curve = .{ .spline = .{ .degree = sf.degree[c.dir], .knots = sf.knots[c.dir], .points = pts, .weights = ws, .face = 0, .closed = !seam } },
        };
    }
    return .{ .body = .{
        .faces = try a.dupe(SabBody.Face, &.{.{ .surface = .{ .spline = .{ .sf = sf, .singular = .{ 0, 0 } } }, .reversed = false, .loops = .{ 0, 1 } }}),
        .loops = try a.dupe(SabBody.Loop, &.{.{ .face = 0, .first = 0, .end = 4 }}),
        .coedges = coedges,
        .edges = edges,
        .points = points,
    } };
}

/// The sheet body of the affine 2x2 degree 1x1 td113 `s`, whose net in export units is `sf`,
/// trimmed by one loop of one closed non-rational piece: one face on `sf` whose loop is one
/// edge from a vertex back to it on a closed curve, as the rosetta case
/// spatial.extrude_along_path.single writes its caps. The pcurve is the trim piece, and the
/// edge curve is the trim piece's control points mapped through the net. The net must be an
/// exact parallelogram, so that the map is affine and the edge curve lies on the face. A
/// loop clockwise in (u, v) reverses the face.
pub fn sabTrimmedPatch(a: Allocator, s: *const nurbs_nodes.Surface, sf: SabSurface) !union(enum) { body: SabBody, declined: []const u8 } {
    if (!s.affine or s.n[0] != 2 or s.n[1] != 2 or s.degree[0] != 1 or s.degree[1] != 1) return .{ .declined = "curved_net" };
    if (!std.mem.eql(f64, &s.twist, &.{ 0, 0, 0 })) return .{ .declined = "curved_twist" };
    const tr = s.trim orelse return .{ .declined = "curved_no_trim" };
    if (s.loops.len != 1 or s.loops[0].count != 1) return .{ .declined = "curved_loops" };
    const p = tr.pieces[s.loops[0].first];
    if (p.weights != null) return .{ .declined = "curved_rational" };
    if (!p.closed()) return .{ .declined = "curved_open" };
    const kn = p.knots;
    for (0..p.degree + 1) |i| if (kn[i] != kn[0] or kn[kn.len - 1 - i] != kn[kn.len - 1]) return .{ .declined = "unclamped_knots" };
    if (!(kn[kn.len - 1] > kn[0])) return .{ .declined = "empty_knot_range" };
    const ku = s.knots[0];
    const kv = s.knots[1];
    const uv = try a.alloc([2]f64, p.points.len);
    const xyz = try a.alloc([3]f64, p.points.len);
    const ws = try a.alloc(f64, p.points.len);
    for (uv, xyz, ws, p.points) |*t, *q, *wt, c| {
        t.* = .{ c[0], c[1] };
        const fu = (c[0] - ku[0]) / (ku[ku.len - 1] - ku[0]);
        const fv = (c[1] - kv[0]) / (kv[kv.len - 1] - kv[0]);
        for (0..3) |d| q[d] = (1 - fu) * (1 - fv) * sf.points[0][d] + (1 - fu) * fv * sf.points[1][d] + fu * (1 - fv) * sf.points[2][d] + fu * fv * sf.points[3][d];
        wt.* = 1;
    }
    return .{ .body = .{
        .faces = try a.dupe(SabBody.Face, &.{.{ .surface = .{ .spline = .{ .sf = sf, .singular = .{ 0, 0 } } }, .reversed = s.loops[0].area < 0, .loops = .{ 0, 1 } }}),
        .loops = try a.dupe(SabBody.Loop, &.{.{ .face = 0, .first = 0, .end = 1 }}),
        .coedges = try a.dupe(SabBody.Coedge, &.{.{ .partner = null, .edge = 0, .reversed = false, .loop = 0, .pcurve = .{ .spline = .{ .knots = kn, .points = uv, .degree = p.degree } } }}),
        .edges = try a.dupe(SabBody.Bedge, &.{.{ .v = .{ 0, 0 }, .t = .{ kn[0], kn[kn.len - 1] }, .coedge = 0, .curve = .{ .spline = .{ .degree = p.degree, .knots = kn, .points = xyz, .weights = ws, .face = 0, .closed = true } } }}),
        .points = try a.dupe([3]f64, &.{xyz[0]}),
    } };
}

/// Write the B-spline surface `sf` as a SAB sheet body of one face, with the loop `lp` on
/// the boundary of its parameter rectangle. `lp.declined` must be null.
///
/// Records: 0 to 4 as `sabStart`, 5 face, 6 spline-surface, 7 loop, then per kept side c
/// the coedge 8 + 4c, edge 9 + 4c, intcurve 10 + 4c and pcurve 11 + 4c, then per vertex v
/// the vertex V0 + 2v and its point. The record layouts follow the ACIS 223 streams of the
/// rosetta cases nurbs.surface.rational and nurbs.from_conversion.extrude. Each edge curve
/// is the boundary row or column of the net with the knots of its direction. Each pcurve
/// is the line in (u, v) under its edge, parameterized like the edge curve. A reversed
/// coedge's pcurve runs over the negated range. The geometry is stored relative to
/// `center`, as in `writeSab`.
pub fn writeSabSurface(gpa: Allocator, b: *std.ArrayList(u8), sf: SabSurface, lp: SabLoop, center: [3]f64) !void {
    const s = Sab{ .b = b, .gpa = gpa };
    const range = [2][2]f64{
        .{ sf.knots[0][0], sf.knots[0][sf.knots[0].len - 1] },
        .{ sf.knots[1][0], sf.knots[1][sf.knots[1].len - 1] },
    };
    const nk: i64 = @intCast(lp.n);
    const V0: i64 = 8 + 4 * nk;

    try sabStart(s, center);

    try s.begin("face");
    try s.ptr(-1);
    try s.ptr(7);
    try s.ptr(4);
    try s.ptr(-1);
    try s.ptr(6);
    try s.boolean(false); // forward: the face normal is Su x Sv
    try s.boolean(false); // single-sided, as the rosetta sheets
    try s.end();

    // Subtype 0 of the stream. Each `ref 0` below names it.
    try sabSplineSurface(s, sf, lp.singular, center);

    try s.begin("loop");
    try s.ptr(-1);
    try s.ptr(8);
    try s.ptr(5);
    try s.end();

    for (lp.sides[0..lp.n], 0..) |side, kc| {
        const c = sab_sides[side];
        const r: i64 = 8 + 4 * @as(i64, @intCast(kc));
        const t = range[c.dir];
        try s.begin("coedge");
        try s.ptr(8 + 4 * @as(i64, @intCast((kc + 1) % lp.n)));
        try s.ptr(8 + 4 * @as(i64, @intCast((kc + lp.n - 1) % lp.n)));
        try s.ptr(-1);
        try s.ptr(r + 1);
        try s.boolean(c.reversed);
        try s.ptr(7);
        try s.int(0x04, 0);
        try s.ptr(r + 3);
        try s.end();

        try s.begin("edge");
        try s.ptr(V0 + 2 * @as(i64, @intCast(lp.vertex[c.from])));
        try s.double(t[0]);
        try s.ptr(V0 + 2 * @as(i64, @intCast(lp.vertex[c.to])));
        try s.double(t[1]);
        try s.ptr(r);
        try s.ptr(r + 2);
        try s.boolean(false);
        try s.str(0x07, "unknown");
        try s.end();

        const n = sf.n[c.dir];
        const pts = try gpa.alloc([3]f64, n);
        defer gpa.free(pts);
        const ws = try gpa.alloc(f64, n);
        defer gpa.free(ws);
        for (pts, ws, 0..) |*p, *wt, m| {
            p.* = sf.points[sf.at(c, m)];
            wt.* = sf.weight(sf.at(c, m));
        }
        try sabIntcurve(s, sf.degree[c.dir], sf.knots[c.dir], pts, ws, false, sab_fitol, 0, center);

        const uv = [2][2]f64{
            .{ range[0][@intFromBool(sab_corner_uv[c.from][0])], range[1][@intFromBool(sab_corner_uv[c.from][1])] },
            .{ range[0][@intFromBool(sab_corner_uv[c.to][0])], range[1][@intFromBool(sab_corner_uv[c.to][1])] },
        };
        try sabPcurve(s, t, c.reversed, .{ .line = uv }, 0);
    }

    for (0..lp.nv) |v| {
        const k = std.mem.indexOfScalar(usize, &lp.vertex, v).?;
        // The first kept side that starts or ends at vertex v.
        const kc = for (lp.sides[0..lp.n], 0..) |side, kc| {
            const c = sab_sides[side];
            if (lp.vertex[c.from] == v or lp.vertex[c.to] == v) break kc;
        } else unreachable;
        try s.begin("vertex");
        try s.ptr(9 + 4 * @as(i64, @intCast(kc)));
        try s.int(0x04, 2);
        try s.ptr(V0 + 2 * @as(i64, @intCast(v)) + 1);
        try s.end();

        try s.begin("point");
        try s.vec(0x13, sub3(sf.points[sabCornerAt(sf, k)], center));
        try s.end();
    }
    try s.entityType("End-of-ASM-data");
}

/// A composite surface (td114). The first child of a CSG tree (td84) is one, and it caches
/// the evaluated boolean as a Parasolid XT stream.
pub const composite_node: u8 = 114;

/// One field of an XT node type: its type letter and its element count. The count is
/// 0 for a scalar and `xt_var` for the variable-length field that ends a layout.
const XtField = struct { t: u8, n: u16 };

const xt_var: u16 = std.math.maxInt(u16);

/// The field types of XT schema 13006 by node type, from the public XT Format
/// Reference (2006). BODY has the extra `nom_geom_state`, and LIST has the layout the
/// streams copy. A stream edits these per
/// type on the first node of that type.
const xt_base = [_]struct { u16, []const u8 }{
    .{ 29, "d p p p p v" },
    .{ 83, "f[]" },
    .{ 30, "d p p p p p c v v" },
    .{ 31, "d p p p p p c v v v f" },
    // The sense field `c` sits where CIRCLE has it. Without it two CSG results stop
    // parsing at their first ELLIPSE, and with it both ELLIPSE rings lie on their curves
    // within 1e-3 mm.
    .{ 32, "d p p p p p c v v v f f" },
    .{ 134, "d p p p p p c p p" },
    .{ 136, "n d n d u l l l u p p p" },
    .{ 45, "f[]" },
    .{ 128, "f[]" },
    .{ 127, "n[]" },
    .{ 135, "u p" },
    // The helical forms of a B-surface (163, after SURFACE_DATA) and of a B-curve (184, after
    // CURVE_DATA), which the 2006 reference does not list: axis point, axis direction, (184: a
    // point on the helix,) hand, turns [start, end], pitch, (163: a null real,) tolerance.
    // The streams write them with the base flag and no description. On plugin.combined.07's
    // springs and worm the pitch times the turns is the coil length, and the 184 points lie on
    // the thread radii.
    .{ 163, "v v c f f f f f" },
    .{ 184, "v v v c f f f f" },
    .{ 38, "d p p p p p c p[2] p p p" },
    .{ 40, "f f d f f f[2] h[]" },
    .{ 41, "c h[]" },
    .{ 133, "d p p p p p c p v v f f" },
    .{ 130, "d p p p p p c c p p p[]" },
    .{ 122, "p p p" },
    .{ 121, "d p p" },
    .{ 137, "d p p p p p c p p p f" },
    .{ 50, "d p p p p p c v v v" },
    .{ 51, "d p p p p p c v v f v" },
    .{ 52, "d p p p p p c v v f f f v" },
    .{ 53, "d p p p p p c v f v v" },
    .{ 54, "d p p p p p c v v f f v" },
    .{ 56, "d p p p p p c c p[2] p f[2] f[2] p[2] p p" },
    .{ 59, "d p p p p p c n p" },
    .{ 60, "d p p p p p c c l p f f" },
    .{ 124, "d p p p p p c p p" },
    .{ 126, "l l n n d d u u d d l l l u n p p p p p" },
    .{ 125, "i i i i u c c c c c c c c c c c c p p p p" },
    .{ 67, "d p p p p p c p v f" },
    .{ 68, "d p p p p p c p v v v v f f v f" },
    .{ 120, "d p p p p p c c p p p[]" },
    .{ 100, "d p p p f[9] v f d v" },
    .{ 141, "p p p p" },
    .{ 101, "p p p p p p p l p d d" },
    .{ 10, "d p p p p p p p f f p p p u p u p" },
    .{ 102, "c[]" },
    .{ 11, "d p u p p p p p p p" },
    .{ 12, "d p p p p p p f f p p p u p u u p p p p p p p" },
    .{ 19, "d p p p p p c" },
    .{ 13, "d p p p p p p p p" },
    .{ 14, "d p f p p p p p c p p p p p" },
    .{ 15, "d p p p p" },
    .{ 17, "p p p p p p p p p c" },
    .{ 18, "d p p p p p f p" },
    .{ 16, "d p f p p p p p p p" },
    .{ 70, "d p p p d d d d p" },
    .{ 74, "d p p[]" },
    .{ 79, "c[]" },
    .{ 80, "p p d u[8] p l[14] u[]" },
    .{ 81, "d p p p p p p p[]" },
    .{ 82, "d[]" },
    .{ 84, "c[]" },
    .{ 98, "w[]" },
    .{ 85, "v[]" },
    .{ 86, "v[]" },
    .{ 89, "v[]" },
    .{ 87, "v[]" },
    .{ 88, "t[]" },
    .{ 90, "d p p p p u p" },
    .{ 91, "d p p p p p p" },
};

/// A parsed XT neutral binary stream: big-endian, pointers coded in one or two
/// 16-bit words. Nodes keep the stream offset of each of their fields, and fields
/// are read on demand.
pub const Xt = struct {
    b: []const u8,
    at: usize = 0,
    /// Indexed by node type.
    layout: []?Layout,
    nodes: std.AutoHashMapUnmanaged(u32, Node) = .empty,
    /// Node indices in stream order.
    order: std.ArrayList(u32) = .empty,

    pub const max_type = 512;
    /// `base[i]` is the position of base-schema field `i` in `fields`, or null when the
    /// stream deleted it. Field indices in the readers below are base-schema indices,
    /// so a field the stream inserts leaves them valid.
    pub const Layout = struct { fields: []XtField, base: []?u16 };
    /// `n` is the element count of a variable-length last field.
    pub const Node = struct { t: u16, off: []u32, n: usize = 0 };
    pub const Error = error{ XtTruncated, XtBad };

    pub fn need(x: *Xt, n: usize) Error!void {
        if (x.at + n > x.b.len) return error.XtTruncated;
    }
    pub fn byte(x: *Xt) Error!u8 {
        try x.need(1);
        x.at += 1;
        return x.b[x.at - 1];
    }
    pub fn short(x: *Xt) Error!i16 {
        try x.need(2);
        x.at += 2;
        return std.mem.readInt(i16, x.b[x.at - 2 ..][0..2], .big);
    }
    pub fn long(x: *Xt) Error!i32 {
        try x.need(4);
        x.at += 4;
        return std.mem.readInt(i32, x.b[x.at - 4 ..][0..4], .big);
    }
    /// A pointer or count: one word `r`, or `-r` then `q`, for `q·32767 + r - 1`.
    /// The null pointer is 0.
    pub fn ptr(x: *Xt) Error!u32 {
        var r: i32 = try x.short();
        var q: i32 = 0;
        if (r < 0) {
            q = try x.short();
            r = -r;
        }
        const v = q * 32767 + r - 1;
        if (v < 0) return error.XtBad;
        return @intCast(v);
    }
    pub fn str(x: *Xt) Error![]const u8 {
        const n = try x.byte();
        try x.need(n);
        x.at += n;
        return x.b[x.at - n .. x.at];
    }
    pub fn skip(x: *Xt, t: u8) Error!void {
        const n: usize = switch (t) {
            'p' => {
                _ = try x.ptr();
                return;
            },
            'u', 'c', 'l' => 1,
            'n', 'w' => 2,
            'd' => 4,
            'f' => 8,
            'i' => 16,
            'v', 'h' => 24,
            'b' => 48,
            else => return error.XtBad,
        };
        try x.need(n);
        x.at += n;
    }
    /// A field description inside an embedded schema.
    pub fn fieldDesc(x: *Xt) Error!XtField {
        _ = try x.str();
        const class = try x.short();
        const n = try x.ptr();
        const t: u8 = if (class != 0) 'p' else blk: {
            const s = try x.str();
            if (s.len == 0) return error.XtBad;
            break :blk s[0];
        };
        // n = 1 marks the variable-length field, and only that field carries a
        // transmit flag. The stream holds a variable-length field whatever the flag says.
        if (n == 1) _ = try x.byte();
        return .{ .t = t, .n = if (n == 1) xt_var else @intCast(@min(n, xt_var - 1)) };
    }

    pub fn parse(arena: Allocator, b: []const u8) !Xt {
        var last: ?u16 = null;
        return parseNoting(arena, b, &last);
    }

    /// `parse`, setting `last` to the type of the node it is reading, so a refused stream
    /// names the node type it stopped at.
    pub fn parseNoting(arena: Allocator, b: []const u8, last: *?u16) !Xt {
        var x = Xt{ .b = b, .layout = try arena.alloc(?Layout, max_type) };
        @memset(x.layout, null);
        var base: [max_type]?[]const u8 = @splat(null);
        for (xt_base) |e| base[e[0]] = e[1];
        if (b.len < 4 or !std.mem.eql(u8, b[0..4], "PS\x00\x00")) return error.XtBad;
        x.at = 4;
        const ml = try x.short();
        if (ml < 0) return error.XtBad;
        try x.need(@intCast(ml));
        x.at += @intCast(ml);
        const sl = try x.long();
        if (sl < 0) return error.XtBad;
        try x.need(@intCast(sl));
        if (!std.mem.endsWith(u8, b[x.at..][0..@intCast(sl)], "_13006")) return error.XtBad;
        x.at += @intCast(sl);
        _ = try x.short(); // highest node type
        _ = try x.long(); // user field size
        while (true) {
            const ts = try x.short();
            if (ts == 1) {
                if (try x.short() != 1) return error.XtBad;
                break;
            }
            if (ts < 0 or ts >= max_type) return error.XtBad;
            const t: u16 = @intCast(ts);
            last.* = t;
            if (x.layout[t] == null) x.layout[t] = try x.readLayout(arena, base[t]);
            const lay = x.layout[t].?;
            const var_len = lay.fields.len > 0 and lay.fields[lay.fields.len - 1].n == xt_var;
            const count: usize = if (var_len) blk: {
                const c = try x.long();
                if (c < 0) return error.XtBad;
                break :blk @intCast(c);
            } else 0;
            const idx = try x.ptr();
            const off = try arena.alloc(u32, lay.fields.len);
            for (lay.fields, off) |f, *o| {
                o.* = @intCast(x.at);
                const n: usize = if (f.n == xt_var) count else @max(f.n, 1);
                for (0..n) |_| try x.skip(f.t);
            }
            const gop = try x.nodes.getOrPut(arena, idx);
            if (gop.found_existing) return error.XtBad;
            gop.value_ptr.* = .{ .t = t, .off = off, .n = count };
            try x.order.append(arena, idx);
        }
        return x;
    }

    /// The schema block after a type's first node header: 0xFF for the base layout,
    /// else the field count and a run of edits (C copy, D delete, I insert, A append,
    /// Z end). A type the
    /// base does not know carries its whole description.
    pub fn readLayout(x: *Xt, arena: Allocator, codes: ?[]const u8) !Layout {
        var base_fields = std.ArrayList(XtField).empty;
        if (codes) |c| {
            var it = std.mem.tokenizeScalar(u8, c, ' ');
            while (it.next()) |tok| {
                const n: u16 = if (tok.len == 1) 0 else if (std.mem.eql(u8, tok[1..], "[]")) xt_var else std.fmt.parseInt(u16, tok[2 .. tok.len - 1], 10) catch unreachable;
                try base_fields.append(arena, .{ .t = tok[0], .n = n });
            }
        }
        const map = try arena.alloc(?u16, base_fields.items.len);
        @memset(map, null);
        const flag = try x.byte();
        // 0xFF on a type the base does not know: its fields are unknown, so the rest of the
        // stream cannot be read.
        if (codes == null and flag == 0xFF) return error.XtBad;
        if (codes == null) {
            _ = try x.str();
            _ = try x.str();
            var fields = std.ArrayList(XtField).empty;
            for (0..flag) |_| try fields.append(arena, try x.fieldDesc());
            return .{ .fields = fields.items, .base = map };
        }
        if (flag == 0xFF) {
            for (map, 0..) |*m, i| m.* = @intCast(i);
            return .{ .fields = base_fields.items, .base = map };
        }
        var fields = std.ArrayList(XtField).empty;
        var bi: usize = 0;
        while (true) {
            switch (try x.byte()) {
                'Z' => break,
                'C' => {
                    if (bi >= base_fields.items.len) return error.XtBad;
                    map[bi] = @intCast(fields.items.len);
                    try fields.append(arena, base_fields.items[bi]);
                    bi += 1;
                },
                'D' => {
                    if (bi >= base_fields.items.len) return error.XtBad;
                    bi += 1;
                },
                'I', 'A' => try fields.append(arena, try x.fieldDesc()),
                else => return error.XtBad,
            }
        }
        if (bi != base_fields.items.len) return error.XtBad;
        return .{ .fields = fields.items, .base = map };
    }

    /// Node `idx` when it has type `t`.
    pub fn get(x: *const Xt, idx: u32, t: u16) ?Node {
        const n = x.nodes.get(idx) orelse return null;
        return if (n.t == t) n else null;
    }
    pub fn fieldAt(x: *const Xt, n: Node, bi: usize) Error!usize {
        const lay = x.layout[n.t].?;
        if (bi >= lay.base.len) return error.XtBad;
        return n.off[lay.base[bi] orelse return error.XtBad];
    }
    pub fn ptrField(x: *const Xt, n: Node, bi: usize) Error!u32 {
        var r = Xt{ .b = x.b, .at = try x.fieldAt(n, bi), .layout = &.{} };
        return r.ptr();
    }
    pub fn charField(x: *const Xt, n: Node, bi: usize) Error!u8 {
        return x.b[try x.fieldAt(n, bi)];
    }
    pub fn realField(x: *const Xt, n: Node, bi: usize) Error!f64 {
        return @bitCast(std.mem.readInt(u64, x.b[try x.fieldAt(n, bi)..][0..8], .big));
    }
    pub fn vecField(x: *const Xt, n: Node, bi: usize) Error![3]f64 {
        const o = try x.fieldAt(n, bi);
        var v: [3]f64 = undefined;
        for (&v, 0..) |*c, i| c.* = @bitCast(std.mem.readInt(u64, x.b[o + 8 * i ..][0..8], .big));
        return v;
    }
};

/// Why a CSG tree was not written as `3DSOLID`s, counted per cause.
pub const CsgDecline = enum { wall_body, no_result, bad_sections, no_translation, bad_translation, xt_unreadable, curved_face, curved_edge, dummy_fin, open_loop, inverted, wireframe_mismatch, no_solid, curved_wire, curved_trim, curved_param, curved_sense, curved_open, curved_excess };

/// One solid shell of a CSG result, in drawing units. `curved` is true when
/// `readXtCurvedShells` built the shell.
pub const CsgShell = struct { v: [][3]f64, fs: Faces, curved: bool = false };

pub fn freeCsg(gpa: Allocator, shells: []CsgShell) void {
    for (shells) |*s| {
        gpa.free(s.v);
        s.fs.deinit(gpa);
    }
    gpa.free(shells);
}

/// XT node types and fields by base-schema index, as the XT Format Reference numbers
/// them.
pub const xt_t = struct {
    pub const shell = 13;
    pub const face = 14;
    pub const loop = 15;
    pub const edge = 16;
    pub const fin = 17;
    pub const vertex = 18;
    pub const region = 19;
    pub const point = 29;
    pub const line = 30;
    pub const plane = 50;
    pub const trimmed_curve = 133;
    pub const circle = 31;
    pub const ellipse = 32;
    pub const cylinder = 51;
    pub const cone = 52;
    pub const sphere = 53;
    pub const torus = 54;
    /// SWEPT_SURF: field 7 is the section curve, 8 the unit sweep direction and 9 the scale.
    pub const swept_surf = 67;
    /// OFFSET_SURF: field 9 is the base surface and 10 the offset distance.
    pub const offset_surf = 60;
    /// SPUN_SURF: field 7 is the profile curve, 8 a point on the spin axis and 9 its direction.
    pub const spun_surf = 68;
};

pub const xt_f = struct {
    pub const face_loop = 5;
    pub const face_shell = 6;
    pub const face_surface = 7;
    pub const loop_fin = 2;
    pub const loop_next = 4;
    pub const fin_loop = 1;
    pub const loop_face = 3;
    pub const fin_forward = 2;
    pub const fin_backward = 3;
    pub const fin_vertex = 4;
    pub const fin_edge = 6;
    pub const vertex_point = 5;
    pub const edge_curve = 6;
    pub const trimmed_basis = 7;
    pub const shell_region = 7;
    pub const region_type = 6;
    pub const point_pvec = 5;
    pub const face_sense = 8;
    pub const fin_other = 5;
    pub const fin_sense = 9;
    pub const edge_fin = 3;
    pub const edge_tolerance = 2;
    pub const geom_sense = 6;
    pub const line_pvec = 7;
    pub const line_direction = 8;
    pub const conic_centre = 7;
    pub const conic_normal = 8;
    pub const conic_x_axis = 9;
    pub const conic_major = 10;
    pub const conic_minor = 11;
    pub const plane_pvec = 7;
    pub const plane_normal = 8;
    pub const plane_x_axis = 9;
    pub const trimmed_parm_1 = 10;
    pub const trimmed_parm_2 = 11;
    pub const cylinder_pvec = 7;
    pub const cylinder_axis = 8;
    pub const cylinder_radius = 9;
    pub const cylinder_x_axis = 10;
    pub const cone_radius = 9;
    pub const cone_sin_half_angle = 10;
    pub const cone_cos_half_angle = 11;
    pub const cone_x_axis = 12;
    pub const sphere_radius = 8;
    pub const sphere_axis = 9;
    pub const sphere_x_axis = 10;
    pub const torus_major_radius = 9;
    pub const torus_minor_radius = 10;
    pub const torus_x_axis = 11;
    pub const fin_curve = 7;
};

/// The section directory of a composite surface (td114) at `ro`.
///
/// The 186-byte head holds 15 entries of (u16 id, u32 offset) at `+90`, offsets from `+96`,
/// id 0xFFFF unused. Entry 0 points at the node's last 6 bytes on all 11606 td114 nodes
/// measured, and its id is 1, 3, 4 or 14. The sections are entries 1 to 14. A section runs to
/// the next section start, or to the trailer.
pub const CsgDir = struct {
    /// The absolute start of sections 0 to 19, or null.
    at: [20]?usize = @splat(null),
    /// Every section start, ids above 19 included, for `next`.
    starts: [14]usize = undefined,
    n: usize = 0,
    /// The start of the 6-byte trailer.
    trailer: usize,
    node_end: usize,

    pub const head = 186;

    pub fn next(d: *const CsgDir, a: usize) usize {
        var z = d.trailer;
        for (d.starts[0..d.n]) |s| if (s > a and s < z) {
            z = s;
        };
        return z;
    }

    /// Section 18: `(tx, ty, tz, 1.0)`. Zero when the section is absent.
    /// `error.TranslationShort` when fewer than 32 bytes lie before the next section or the
    /// trailer. `error.TranslationValue` for a nonfinite value or a fourth value other than 1.0.
    pub fn translation(d: *const CsgDir, stream: []const u8) error{ TranslationShort, TranslationValue }![3]f64 {
        const a = d.at[18] orelse return .{ 0, 0, 0 };
        if (d.next(a) < a + 32) return error.TranslationShort;
        const t = [3]f64{ coord(stream, a), coord(stream, a + 8), coord(stream, a + 16) };
        for (t) |c| if (!std.math.isFinite(c)) return error.TranslationValue;
        if (coord(stream, a + 24) != 1.0) return error.TranslationValue;
        return t;
    }
};

const DirError = error{ PastStream, ShortNode, EntryZero, SectionOutside, SectionTwice };

/// Read the directory of the td114 node at `ro`. The errors name the refusal:
/// a node past the stream, a node shorter than the head, an entry 0 that misses the trailer,
/// a section that starts before the end of the head or after the trailer, and a section id
/// that occurs twice.
pub fn csgDirectory(stream: []const u8, ro: usize) DirError!CsgDir {
    if (ro + 4 > stream.len) return error.PastStream;
    const size = std.mem.readInt(u32, stream[ro..][0..4], .little);
    if (size < CsgDir.head) return error.ShortNode;
    if (size > stream.len - ro) return error.PastStream;
    var d = CsgDir{ .trailer = ro + size - 6, .node_end = ro + size };
    if (ro + 96 + std.mem.readInt(u32, stream[ro + 92 ..][0..4], .little) != d.trailer) return error.EntryZero;
    var ids: [14]u16 = undefined;
    for (1..15) |i| {
        const id = std.mem.readInt(u16, stream[ro + 90 + 6 * i ..][0..2], .little);
        if (id == 0xFFFF) continue;
        const a = ro + 96 + @as(usize, std.mem.readInt(u32, stream[ro + 92 + 6 * i ..][0..4], .little));
        if (a < ro + CsgDir.head or a > d.trailer) return error.SectionOutside;
        for (ids[0..d.n]) |x| if (x == id) return error.SectionTwice;
        ids[d.n] = id;
        d.starts[d.n] = a;
        d.n += 1;
        if (id < d.at.len) d.at[id] = a;
    }
    return d;
}

/// Whether the shells and `wire`, the section 0 points, have the same extent within 1e-3 mm,
/// and every shell vertex lies within 1e-3 mm of a wire point. A body mirrored or turned 180
/// degrees inside its box keeps the extent. On 11 of 15 solids measured, one such transform
/// moves a vertex off the wireframe.
fn wireAgrees(wire: []const u8, shells: []const CsgShell) bool {
    var lo = [3]f64{ std.math.inf(f64), std.math.inf(f64), std.math.inf(f64) };
    var hi = [3]f64{ -std.math.inf(f64), -std.math.inf(f64), -std.math.inf(f64) };
    for (shells) |sh| for (sh.v) |p| for (0..3) |i| {
        lo[i] = @min(lo[i], p[i]);
        hi[i] = @max(hi[i], p[i]);
    };
    var wlo = lo;
    var whi = hi;
    var w: usize = 0;
    while (w + 24 <= wire.len) : (w += 24) {
        for (0..3) |i| {
            const c = coord(wire, w + 8 * i);
            wlo[i] = if (w == 0) c else @min(wlo[i], c);
            whi[i] = if (w == 0) c else @max(whi[i], c);
        }
    }
    for (0..3) |i| if (@abs(wlo[i] - lo[i]) > 1e-3 or @abs(whi[i] - hi[i]) > 1e-3) return false;
    for (shells) |sh| for (sh.v) |p| {
        var i: usize = 0;
        while (i + 24 <= wire.len) : (i += 24) {
            const q = [3]f64{ coord(wire, i), coord(wire, i + 8), coord(wire, i + 16) };
            if (@abs(q[0] - p[0]) <= 1e-3 and @abs(q[1] - p[1]) <= 1e-3 and @abs(q[2] - p[2]) <= 1e-3) break;
        } else return false;
    };
    return true;
}

/// The section 0 points of a curved CSG result that `wireAgrees` compares with its shells.
/// Section 14 polylines use section 0 points after the last section 13 point. They sit at the
/// cylinder extremes, up to 0.009489 mm outside the section 13 facets. 350 of 362 curved
/// bodies measured have such points, and 48 fail `wireAgrees` with them. A point after the
/// last section 13 point is left out when a section 14 record holds it.
fn curvedAgreeWire(arena: Allocator, wire: []const u8, recs13: []const u8, recs14: []const u8) ![]const u8 {
    const npts = wire.len / 24;
    var used: usize = 0;
    var at: usize = 0;
    while (at + 6 <= recs13.len) : (at += 6) {
        const n = std.mem.readInt(u16, recs13[at..][0..2], .little);
        used = @max(used, std.mem.readInt(u32, recs13[at + 2 ..][0..4], .little) + @as(usize, n));
    }
    if (used >= npts) return wire;
    const held = try arena.alloc(bool, npts - used);
    @memset(held, false);
    at = 0;
    while (at + 6 <= recs14.len) : (at += 6) {
        const n: usize = std.mem.readInt(u16, recs14[at..][0..2], .little);
        const first: usize = std.mem.readInt(u32, recs14[at + 2 ..][0..4], .little);
        const lo = @max(first, used);
        const hi = @min(first + n, npts);
        if (lo < hi) @memset(held[lo - used .. hi - used], true);
    }
    var keep = try std.ArrayList(u8).initCapacity(arena, wire.len);
    keep.appendSliceAssumeCapacity(wire[0 .. 24 * used]);
    for (held, used..) |h, p| if (!h) keep.appendSliceAssumeCapacity(wire[24 * p ..][0..24]);
    return keep.items;
}

/// Read the boolean result a CSG tree (td84) caches and return one closed polyhedron
/// per shell of a solid region.
///
/// The result is the first composite surface (td114) child. It is the first child on 14
/// of 21 owners measured and follows one `76` on the other 7. Its section directory at
/// `+90` holds 15 entries of (u16 id, u32 offset), offsets from `+96`. Section 0 is the
/// result's wireframe as little-endian points in drawing mm, ending where section 13
/// starts. Section 18 holds a translation `t` and 1.0. Section 19 is the XT stream,
/// which runs to the end of the node. `csgDirectory` reads the directory. A vertex `p` of
/// the XT body is at `p·1e4 - t` mm. Section 18 is present only on results with a
/// coordinate beyond 1e6 mm, and `t` is 0 when it is absent. With that placement every XT
/// vertex lies on a wireframe point within 1e-3 mm on 351 of 358 results with vertices in
/// one document, and on every such result in three others. `wireAgrees` checks the
/// wireframe against the shells here on every owner, with or without section 18. A CSG tree (td84)
/// owner's matrix is not applied, because its XT vertices are already in drawing axes.
/// A sweep (td34) result is in the sweep's own axes, and `sweepFrame` places the shells.
///
/// A body with any face that is not a PLANE or any edge that is not a LINE is declined
/// whole. The faces are written with the XT loop order. 25 of 25 shells measured have
/// positive volume with that order, and every face's loop normal agrees with its
/// plane normal and senses.
pub fn readCsg(gpa: Allocator, stream: []const u8, tree: *const Tree, off: usize, k: f64, why: *CsgDecline) !?[]CsgShell {
    const idx = tree.by_off.get(off) orelse {
        why.* = .no_result;
        return null;
    };
    var children = tree.children(idx);
    const ri = while (children.next_()) |ci| {
        if (tree.td[ci] == composite_node) break ci;
    } else {
        why.* = .no_result;
        return null;
    };
    const ro = tree.off[ri];
    const dir = csgDirectory(stream, ro) catch {
        why.* = .bad_sections;
        return null;
    };
    const wire = dir.at[0] orelse 0;
    const xt0 = dir.at[19] orelse 0;
    if (dir.at[0] == null or dir.at[13] == null or dir.at[19] == null or dir.at[13].? != dir.next(wire)) {
        why.* = .bad_sections;
        return null;
    }
    const wire_end = dir.at[13].?;
    const end = dir.node_end;
    if (wire >= wire_end or (wire_end - wire) % 24 != 0) {
        why.* = .bad_sections;
        return null;
    }
    const t = dir.translation(stream) catch {
        why.* = .bad_translation;
        return null;
    };

    var arena_state = std.heap.ArenaAllocator.init(gpa);
    defer arena_state.deinit();
    const arena = arena_state.allocator();
    const x = Xt.parse(arena, stream[xt0..end]) catch |e| switch (e) {
        error.OutOfMemory => return e,
        else => {
            why.* = .xt_unreadable;
            return null;
        },
    };
    var out = std.ArrayList(CsgShell).empty;
    errdefer {
        for (out.items) |*s| {
            gpa.free(s.v);
            s.fs.deinit(gpa);
        }
        out.deinit(gpa);
    }
    var r = readXtShells(gpa, arena, &x, t, &out) catch |e| switch (e) {
        error.OutOfMemory => return e,
        else => @as(?CsgDecline, .xt_unreadable),
    };
    // The section 0 points `wireAgrees` compares with the shells.
    var agree: []const u8 = stream[wire..wire_end];
    if (r == .curved_face or r == .curved_edge) {
        for (out.items) |*s| {
            gpa.free(s.v);
            s.fs.deinit(gpa);
        }
        out.clearRetainingCapacity();
        const s13 = dir.at[13].?;
        const recs = stream[s13..dir.next(s13)];
        r = readXtCurvedShells(gpa, arena, &x, t, stream[wire..wire_end], recs, &out) catch |e| switch (e) {
            error.OutOfMemory => return e,
            else => @as(?CsgDecline, .curved_param),
        };
        const recs14: []const u8 = if (dir.at[14]) |s14| stream[s14..dir.next(s14)] else &.{};
        agree = try curvedAgreeWire(arena, agree, recs, recs14);
    }
    if (r) |d| {
        for (out.items) |*s| {
            gpa.free(s.v);
            s.fs.deinit(gpa);
        }
        out.deinit(gpa);
        why.* = d;
        return null;
    }
    if (out.items.len == 0) {
        out.deinit(gpa);
        why.* = .no_solid;
        return null;
    }

    if (!wireAgrees(agree, out.items)) {
        for (out.items) |*s| {
            gpa.free(s.v);
            s.fs.deinit(gpa);
        }
        out.deinit(gpa);
        why.* = .wireframe_mismatch;
        return null;
    }
    const frame = sweepFrame(stream, tree, off, k);
    for (out.items) |*s| {
        for (s.v) |*p| {
            for (p) |*c| c.* *= k;
            if (frame) |f| p.* = f.pt(p.*);
        }
        s.fs.volume *= k * k * k;
    }
    return try out.toOwnedSlice(gpa);
}

/// Why `readCsgWire` refused the cached wireframe of a CSG result. From `past_stream` to
/// `translation_value` the order is the order of the checks.
pub const WireDecline = enum {
    no_result,
    past_stream,
    short_node,
    entry_zero,
    section_outside,
    section_twice,
    section_absent,
    bad_points,
    nonfinite,
    record_area,
    bad_record,
    edge_count,
    translation_short,
    translation_value,
    xt_unreadable,
};

/// One polyline of a cached wireframe: `n` points from `first`.
const WireLine = struct { first: u32, n: u16 };

/// The cached wireframe of a CSG result in drawing units, in the owner's parent frame. A
/// CSG tree (td84) caches it with its matrix at `+204` and translation at `+276` already
/// applied. A sweep (td34) caches it
/// in its own axes, and `readCsgWire` places it by `sweepFrame`.
pub const CsgWire = struct {
    pts: [][3]f64,
    /// The section 13 records, then the section 14 records.
    lines: []WireLine,
    /// The count of section 13 records.
    edges: usize,
    /// Section 18 metadata in mm.
    t: [3]f64 = .{ 0, 0, 0 },

    pub fn deinit(self: *CsgWire, gpa: Allocator) void {
        gpa.free(self.pts);
        gpa.free(self.lines);
    }
};

/// The result a CSG tree (td84) at `off` caches: its first composite surface (td114) child.
pub fn csgResult(tree: *const Tree, off: usize) ?usize {
    const idx = tree.by_off.get(off) orelse return null;
    var children = tree.children(idx);
    while (children.next_()) |ci| {
        if (tree.td[ci] == composite_node) return tree.off[ci];
    }
    return null;
}

/// The frame of the sweep (td34) at `off`: rows `r` of the rotation at `+204`, the images of
/// the axes, and the translation at `+276` scaled by `k` as `o`. A sweep caches its CSG
/// result in its own axes, the revolve axis along y. Placed by this frame, 20 sweep bodies of
/// plugin.combined.01 and .06 to .10 have the vertex box of the Vectorworks export.
/// Null for any other owner and for a frame that is not a rotation. A mirror would turn the
/// shells and the SAB faces inside out; plugin.combined.06's Torsion Spring has one.
const SweepFrame = struct {
    r: [3][3]f64,
    o: [3]f64,

    pub fn pt(f: SweepFrame, p: [3]f64) [3]f64 {
        return add3(f.o, add3(add3(scale3(f.r[0], p[0]), scale3(f.r[1], p[1])), scale3(f.r[2], p[2])));
    }
};

pub fn sweepFrame(stream: []const u8, tree: *const Tree, off: usize, k: f64) ?SweepFrame {
    const idx = tree.by_off.get(off) orelse return null;
    if (tree.td[idx] != 34 or off + 300 > stream.len) return null;
    var m: [9]f64 = undefined;
    for (&m, 0..) |*x, i| x.* = coord(stream, off + 204 + 8 * i);
    const t = [3]f64{ coord(stream, off + 276), coord(stream, off + 284), coord(stream, off + 292) };
    for (m ++ t) |x| if (!std.math.isFinite(x)) return null;
    if (!(@abs(det3(m) - 1) < 1e-9)) return null;
    return .{ .r = .{ m[0..3].*, m[3..6].*, m[6..9].* }, .o = scale3(t, k) };
}

/// Read sections 0, 13 and 14 of the td114 node at `ro`, scaled by `k`.
///
/// Section 0 is little-endian f64 `(x, y, z)` points in mm. Sections 13 and 14 are 6-byte
/// records (u16 count, u32 first point), one polyline each. Section 13 holds one record per
/// XT edge. Section 14 holds the extra polylines Vectorworks' plan view draws.
/// Records may share points or leave points unreferenced.
/// Each record must contain at least two points and stay within section 0.
pub fn readWireSections(gpa: Allocator, stream: []const u8, ro: usize, k: f64, why: *WireDecline) !?CsgWire {
    const dir = csgDirectory(stream, ro) catch |e| {
        why.* = switch (e) {
            error.PastStream => .past_stream,
            error.ShortNode => .short_node,
            error.EntryZero => .entry_zero,
            error.SectionOutside => .section_outside,
            error.SectionTwice => .section_twice,
        };
        return null;
    };
    const p0 = dir.at[0] orelse {
        why.* = .section_absent;
        return null;
    };
    if (dir.at[13] == null) {
        why.* = .section_absent;
        return null;
    }
    const p1 = dir.next(p0);
    if ((p1 - p0) % 24 != 0) {
        why.* = .bad_points;
        return null;
    }
    const npts = (p1 - p0) / 24;
    const pts = try gpa.alloc([3]f64, npts);
    errdefer gpa.free(pts);
    for (pts, 0..) |*q, i| for (q, 0..) |*c, j| {
        const v = coord(stream, p0 + 24 * i + 8 * j);
        if (!std.math.isFinite(v)) {
            gpa.free(pts);
            why.* = .nonfinite;
            return null;
        }
        c.* = k * v;
    };
    var lines = std.ArrayList(WireLine).empty;
    errdefer lines.deinit(gpa);
    var edges: usize = 0;
    const read = blk: for ([_]u16{ 13, 14 }) |id| {
        const a = dir.at[id] orelse continue;
        const z = dir.next(a);
        if ((z - a) % 6 != 0) {
            why.* = .record_area;
            break :blk false;
        }
        var r = a;
        while (r < z) : (r += 6) {
            const n = std.mem.readInt(u16, stream[r..][0..2], .little);
            const first = std.mem.readInt(u32, stream[r + 2 ..][0..4], .little);
            if (n < 2 or @as(usize, first) + n > npts) {
                why.* = .bad_record;
                break :blk false;
            }
            try lines.append(gpa, .{ .first = first, .n = n });
        }
        if (id == 13) edges = lines.items.len;
    } else true;
    if (!read) {
        gpa.free(pts);
        lines.deinit(gpa);
        return null;
    }
    const t = dir.translation(stream) catch |e| {
        gpa.free(pts);
        lines.deinit(gpa);
        why.* = if (e == error.TranslationShort) .translation_short else .translation_value;
        return null;
    };
    return .{ .pts = pts, .lines = try lines.toOwnedSlice(gpa), .edges = edges, .t = t };
}

/// The node type at which `Xt.parse` refuses the XT body of the CSG result of the tree at
/// `off`, or null when it reads the body, the stopping type is unknown or there is no body.
pub fn csgXtStop(gpa: Allocator, stream: []const u8, tree: *const Tree, off: usize) !?u16 {
    const ro = csgResult(tree, off) orelse return null;
    const dir = csgDirectory(stream, ro) catch return null;
    const xt0 = dir.at[19] orelse return null;
    if (xt0 > dir.node_end) return null;
    var arena_state = std.heap.ArenaAllocator.init(gpa);
    defer arena_state.deinit();
    var last: ?u16 = null;
    _ = Xt.parseNoting(arena_state.allocator(), stream[xt0..dir.node_end], &last) catch |e| switch (e) {
        error.OutOfMemory => return e,
        else => return last,
    };
    return null;
}

/// The count of EDGE nodes in an XT stream, or null for a stream `Xt.parse` refuses.
fn xtEdgeCount(gpa: Allocator, b: []const u8) !?usize {
    var arena_state = std.heap.ArenaAllocator.init(gpa);
    defer arena_state.deinit();
    const x = Xt.parse(arena_state.allocator(), b) catch |e| switch (e) {
        error.OutOfMemory => return e,
        else => return null,
    };
    var n: usize = 0;
    for (x.order.items) |ni| {
        if (x.nodes.get(ni).?.t == xt_t.edge) n += 1;
    }
    return n;
}

/// The cached wireframe of the CSG tree (td84) at `off`, checked against the result's own XT
/// body: the section 13 record count must equal its EDGE count. That ties the wireframe to the
/// boolean result. A first operand or an intermediate result has a different body.
pub fn readCsgWire(gpa: Allocator, stream: []const u8, tree: *const Tree, off: usize, k: f64, why: *WireDecline) !?CsgWire {
    const ro = csgResult(tree, off) orelse {
        why.* = .no_result;
        return null;
    };
    var wire = try readWireSections(gpa, stream, ro, k, why) orelse return null;
    const dir = csgDirectory(stream, ro) catch unreachable;
    const xt0 = dir.at[19] orelse {
        wire.deinit(gpa);
        why.* = .xt_unreadable;
        return null;
    };
    const edges = try xtEdgeCount(gpa, stream[xt0..dir.node_end]) orelse {
        wire.deinit(gpa);
        why.* = .xt_unreadable;
        return null;
    };
    if (edges != wire.edges) {
        wire.deinit(gpa);
        why.* = .edge_count;
        return null;
    }
    if (sweepFrame(stream, tree, off, k)) |f| for (wire.pts) |*p| {
        p.* = f.pt(p.*);
    };
    return wire;
}

test "arcGeom: both node sizes, the angle convention, and a node whose radii disagree" {
    var buf: [210]u8 = undefined;
    // clock-stepper_mount_sketch, from the public clock-club repository: the 206-byte node
    // at 169337 of its decoded stream.
    testArcNode(&buf, 206, .{ -11.630303330333028, 63.79333333333333 }, .{ -12.461039282499673, 63.35 }, .{ -12.461039282499673, 64.35000000000001 }, -90.0, 56.17441246410794);
    const a = arcGeom(&buf, 0, 206, 1.0).?;
    try std.testing.expect(!a.full);
    try std.testing.expectApproxEqAbs(@as(f64, 1.0), a.r, 1e-12);
    try std.testing.expectApproxEqAbs(@as(f64, 123.82558753589206), a.start, 1e-9);
    try std.testing.expectApproxEqAbs(@as(f64, 180.0), a.end, 1e-9);
    // The point at the start angle is P1, the point at the end angle is P2.
    const t = std.math.degreesToRadians(a.start);
    try std.testing.expectApproxEqAbs(@as(f64, 63.79333333333333), a.cx + a.r * @cos(t), 1e-9);
    try std.testing.expectApproxEqAbs(@as(f64, -11.630303330333028), a.cy + a.r * @sin(t), 1e-9);

    // A 210-byte node: a quarter arc from +x to +y about C.
    testArcNode(&buf, 210, .{ 50.000000000000114, 334.5 }, .{ 719.0, -334.49999999999983 }, .{ 50.000000000000114, -334.4999999999999 }, 0.0, 90.0);
    const q = arcGeom(&buf, 0, 210, 0.1).?;
    try std.testing.expectApproxEqAbs(@as(f64, 66.9), q.r, 1e-9);
    try std.testing.expectApproxEqAbs(@as(f64, 0.0), q.start, 1e-9);
    try std.testing.expectApproxEqAbs(@as(f64, 90.0), q.end, 1e-9);
    var box = [4]f64{ std.math.inf(f64), std.math.inf(f64), -std.math.inf(f64), -std.math.inf(f64) };
    arcBbox(&box, q);
    try std.testing.expectApproxEqAbs(@as(f64, -33.45), box[0], 1e-9);
    try std.testing.expectApproxEqAbs(@as(f64, 71.9), box[3], 1e-9);

    // P2 moved off the circle: the node is refused.
    testArcNode(&buf, 210, .{ 50.0, 334.5 }, .{ 700.0, -334.5 }, .{ 50.0, -334.5 }, 0.0, 90.0);
    try std.testing.expect(arcGeom(&buf, 0, 210, 1.0) == null);
    try std.testing.expect(arcGeom(&buf, 0, 208, 1.0) == null);
}

test "nodePen: flag 0x10 takes the class pen, and only a pen_colours index gives a colour" {
    var classes = std.AutoHashMap(u16, usize).init(std.testing.allocator);
    defer classes.deinit();
    // A 210-byte node at 0 naming class 7, and the class record at 256.
    var buf = [_]u8{0} ** 360;
    std.mem.writeInt(u16, buf[0x20..][0..2], 7, .little);
    std.mem.writeInt(u16, buf[0x5a..][0..2], 257, .little);
    std.mem.writeInt(u16, buf[256 + 86 ..][0..2], 1259, .little);
    try classes.put(7, 256);
    const e = Edge{ .owner = 0, .off = 0, .td = 6, .size = 210 };
    try std.testing.expect(nodePen(&buf, e, &classes) == null);
    std.mem.writeInt(u16, buf[0x24..][0..2], 0x07fc, .little);
    try std.testing.expectEqual(@as(?u24, 0x888888), nodePen(&buf, e, &classes).?.rgb);
    std.mem.writeInt(u16, buf[0x24..][0..2], 0, .little);
    std.mem.writeInt(u16, buf[0x5a..][0..2], 1265, .little);
    try std.testing.expectEqual(@as(u8, 252), nodePen(&buf, e, &classes).?.aci);
}

test "unstrokedLine: a LINE of line style 0 draws nothing, and other nodes are left to unstroked" {
    var classes = std.AutoHashMap(u16, usize).init(std.testing.allocator);
    defer classes.deinit();
    var buf = [_]u8{0} ** 128;
    const line = Edge{ .owner = 0, .off = 0, .td = 2, .size = 128 };
    try std.testing.expect(unstrokedLine(&buf, line, &classes));
    std.mem.writeInt(i32, buf[0x50..][0..4], 2, .little);
    try std.testing.expect(!unstrokedLine(&buf, line, &classes));
    std.mem.writeInt(i32, buf[0x50..][0..4], 0, .little);
    const box = Edge{ .owner = 0, .off = 0, .td = 3, .size = 128 };
    try std.testing.expect(!unstrokedLine(&buf, box, &classes));
}

test "unstroked: own line style 0 drops the outline, and flag 0x20 takes the class style" {
    var classes = std.AutoHashMap(u16, usize).init(std.testing.allocator);
    defer classes.deinit();
    // A 188-byte box at 0 naming class 949, and the class record at 256. The bytes are
    // a box of a group block and its class: own style 0, flags 0x0598, class style 2.
    var buf = [_]u8{0} ** 360;
    std.mem.writeInt(u16, buf[0x20..][0..2], 949, .little);
    std.mem.writeInt(u16, buf[0x24..][0..2], 0x0598, .little);
    std.mem.writeInt(i32, buf[256 + 90 ..][0..4], 2, .little);
    try classes.put(949, 256);
    const box = Edge{ .owner = 0, .off = 0, .td = 3, .size = 188 };
    try std.testing.expectEqual(@as(?i32, 0), nodeLineStyle(&buf, box, &classes));
    try std.testing.expect(unstroked(&buf, box, &classes));
    // Its siblings: flags 0x07b8 take the class's solid style.
    std.mem.writeInt(u16, buf[0x24..][0..2], 0x07b8, .little);
    try std.testing.expectEqual(@as(?i32, 2), nodeLineStyle(&buf, box, &classes));
    try std.testing.expect(!unstroked(&buf, box, &classes));
    // A class style of 0 drops an inherited outline.
    std.mem.writeInt(i32, buf[256 + 90 ..][0..4], 0, .little);
    try std.testing.expect(unstroked(&buf, box, &classes));
    // Own style 2 with flag 0x20 clear draws the outline whatever the class holds.
    std.mem.writeInt(u16, buf[0x24..][0..2], 0x0598, .little);
    std.mem.writeInt(i32, buf[0x50..][0..4], 2, .little);
    try std.testing.expect(!unstroked(&buf, box, &classes));
    // A dash style, a class at -989, draws.
    std.mem.writeInt(i32, buf[0x50..][0..4], -989, .little);
    try std.testing.expect(!unstroked(&buf, box, &classes));
    // Line style 0 on a type outside box, polygon and polyline leaves it to emitNode.
    std.mem.writeInt(i32, buf[0x50..][0..4], 0, .little);
    try std.testing.expect(!unstroked(&buf, .{ .owner = 0, .off = 0, .td = 6, .size = 210 }, &classes));
    // Flag 0x20 with no class record gives no style, and the outline stays.
    std.mem.writeInt(u16, buf[0x24..][0..2], 0x07b8, .little);
    classes.clearRetainingCapacity();
    try std.testing.expectEqual(@as(?i32, null), nodeLineStyle(&buf, box, &classes));
    try std.testing.expect(!unstroked(&buf, box, &classes));
}

test "weightless: flag 0x08 takes the class weight and flag 0x80 the class fill pattern" {
    var classes = std.AutoHashMap(u16, usize).init(std.testing.allocator);
    defer classes.deinit();
    // A 188-byte box at 0 naming class 7, and the class record at 256. Own line style 2, own
    // weight 3 mils and own pattern 0; the class has weight 0 and pattern 1.
    var buf = [_]u8{0} ** 360;
    std.mem.writeInt(u16, buf[0x20..][0..2], 7, .little);
    std.mem.writeInt(i32, buf[0x50..][0..4], 2, .little);
    std.mem.writeInt(u16, buf[0x54..][0..2], 3, .little);
    std.mem.writeInt(i32, buf[256 + 96 ..][0..4], 1, .little);
    try classes.put(7, 256);
    const box = Edge{ .owner = 0, .off = 0, .td = 3, .size = 188 };
    try std.testing.expect(weightless(&buf, box, &classes) == null);
    // Flag 0x08: the class weight 0 applies; the own pattern 0 leaves it unfilled.
    std.mem.writeInt(u16, buf[0x24..][0..2], 0x08, .little);
    try std.testing.expectEqual(@as(?Weightless, .nothing), weightless(&buf, box, &classes));
    // Flag 0x80 as well: the class pattern 1 makes it filled.
    std.mem.writeInt(u16, buf[0x24..][0..2], 0x88, .little);
    try std.testing.expectEqual(@as(?Weightless, .fill), weightless(&buf, box, &classes));
    // A class pattern of 0 leaves it unfilled whatever the own pattern holds.
    std.mem.writeInt(i32, buf[0x64..][0..4], 1, .little);
    std.mem.writeInt(i32, buf[256 + 96 ..][0..4], 0, .little);
    try std.testing.expectEqual(@as(?Weightless, .nothing), weightless(&buf, box, &classes));
    // A class weight other than 0 draws the outline.
    std.mem.writeInt(u16, buf[256 + 94 ..][0..2], 2, .little);
    try std.testing.expect(weightless(&buf, box, &classes) == null);
}

test "writePen: a true colour writes 62 and 420, black and white write 62 alone, null writes ByLayer" {
    var buf: [64]u8 = undefined;
    var w = std.Io.Writer.fixed(&buf);
    try writePen(&w, null);
    try writePen(&w, Pen{ .vw = 1259, .aci = 252, .rgb = 0x888888 });
    try writePen(&w, Pen{ .vw = 256, .aci = 255, .rgb = null });
    try std.testing.expectEqualStrings("62\n256\n62\n252\n420\n8947848\n62\n255\n", w.buffered());
}

test "LayerRule.target: --classes-as-layers puts each entity on its whole class name, None included" {
    const gpa = std.testing.allocator;
    var classes = std.AutoHashMap(u16, []const u8).init(gpa);
    defer classes.deinit();
    try classes.put(2, "None");
    try classes.put(7, "Plan-Rig");
    var design = [_]DxfLayer{.{}};
    design[0].setName("Plan");
    var lr = LayerRule{ .classes = &classes, .design = &design, .by_class = true };
    defer lr.derived.deinit(gpa);
    var stream = [_]u8{0} ** 0x22;
    const e = Edge{ .owner = 1, .off = 0, .td = 2, .size = stream.len };
    for ([_]struct { u16, []const u8 }{ .{ 2, "None" }, .{ 7, "Plan-Rig" }, .{ 2, "None" } }) |c| {
        std.mem.writeInt(u16, stream[0x20..0x22], c[0], .little);
        try std.testing.expectEqualStrings(c[1], (try lr.target(gpa, &stream, e, &design[0])).name());
    }
    try std.testing.expectEqual(@as(usize, 2), lr.derived.items.len);
}

test "LayerRule.target: hidden content goes on '<layer> (hidden)', and its 3D on '<layer> (3D) (hidden)'" {
    const gpa = std.testing.allocator;
    var classes = std.AutoHashMap(u16, []const u8).init(gpa);
    defer classes.deinit();
    var design = [_]DxfLayer{.{}};
    design[0].setName("Plan");
    var lr = LayerRule{ .classes = &classes, .design = &design };
    defer lr.derived.deinit(gpa);
    var stream = [_]u8{0} ** 0x22;
    const e = Edge{ .owner = 1, .off = 0, .td = 2, .size = stream.len };
    lr.three_d = true;
    try std.testing.expectEqualStrings("Plan (3D)", (try lr.target(gpa, &stream, e, &design[0])).name());
    lr.off = true;
    const hidden_3d = try lr.target(gpa, &stream, e, &design[0]);
    try std.testing.expectEqualStrings("Plan (3D) (hidden)", hidden_3d.name());
    try std.testing.expect(hidden_3d.off);
    lr.three_d = false;
    const hidden = try lr.target(gpa, &stream, e, &design[0]);
    try std.testing.expectEqualStrings("Plan (hidden)", hidden.name());
    try std.testing.expect(hidden.off);
}

test "LayerRule.target: freeze marks only the layer of the hidden class frozen, and never a design layer" {
    const gpa = std.testing.allocator;
    var classes = std.AutoHashMap(u16, []const u8).init(gpa);
    defer classes.deinit();
    try classes.put(7, "Rosetta-F-Hidden");
    try classes.put(8, "Plan");
    var design = [_]DxfLayer{.{}};
    design[0].setName("Plan");
    var lr = LayerRule{ .classes = &classes, .design = &design, .by_class = true };
    defer lr.derived.deinit(gpa);
    var stream = [_]u8{0} ** 0x22;
    const e = Edge{ .owner = 1, .off = 0, .td = 2, .size = stream.len };
    std.mem.writeInt(u16, stream[0x20..0x22], 7, .little);
    try std.testing.expect(!(try lr.target(gpa, &stream, e, &design[0])).frozen);
    lr.freeze = true;
    try std.testing.expect(!(try lr.target(gpa, &stream, e, &design[0])).frozen);
    std.mem.writeInt(u16, stream[0x20..0x22], 2, .little);
    lr.freeze_class = "Rosetta-F-Hidden";
    const T = try lr.target(gpa, &stream, e, &design[0]);
    try std.testing.expectEqualStrings("Rosetta-F-Hidden", T.name());
    try std.testing.expect(T.frozen);
    lr.freeze_class = "Plan";
    try std.testing.expect(!(try lr.target(gpa, &stream, e, &design[0])).frozen);
}

test "LayerRule.blockTarget: a block entity goes on its class layer only with --classes-as-layers" {
    const gpa = std.testing.allocator;
    var classes = std.AutoHashMap(u16, []const u8).init(gpa);
    defer classes.deinit();
    try classes.put(2, "None");
    try classes.put(7, "Rosetta-2D");
    try classes.put(8, "pio-Nut (DIN)");
    var design = [_]DxfLayer{.{}};
    design[0].setName("Design Layer-1");
    var lr = LayerRule{ .classes = &classes, .design = &design };
    defer lr.derived.deinit(gpa);
    var stream = [_]u8{0} ** 0x44;
    std.mem.writeInt(u32, stream[0..4], 0x22, .little);
    std.mem.writeInt(u16, stream[0x20..0x22], 7, .little);
    std.mem.writeInt(u32, stream[0x22..0x26], 0x22, .little);
    std.mem.writeInt(u16, stream[0x42..0x44], 8, .little);
    try std.testing.expectEqual(@as(?*DxfLayer, null), try lr.blockTarget(gpa, &stream, 0, null));
    lr.by_class = true;
    try std.testing.expectEqualStrings("Rosetta-2D", (try lr.blockTarget(gpa, &stream, 0, null)).?.name());
    try std.testing.expectEqualStrings("Rosetta-2D", (try lr.blockTarget(gpa, &stream, 0, 0x22)).?.name());
    std.mem.writeInt(u16, stream[0x20..0x22], 2, .little);
    try std.testing.expectEqualStrings("None", (try lr.blockTarget(gpa, &stream, 0, null)).?.name());
    try std.testing.expectEqualStrings("pio-Nut (DIN)", (try lr.blockTarget(gpa, &stream, 0, 0x22)).?.name());
    std.mem.writeInt(u16, stream[0x20..0x22], 99, .little);
    try std.testing.expectEqual(@as(?*DxfLayer, null), try lr.blockTarget(gpa, &stream, 0, null));
    try std.testing.expectEqual(@as(usize, 3), lr.derived.items.len);
}

test "LayerRule.derive: the class prefix must be the entity's own design layer" {
    const gpa = std.testing.allocator;
    var classes = std.AutoHashMap(u16, []const u8).init(gpa);
    defer classes.deinit();
    try classes.put(2, "None");
    try classes.put(7, "Plan-Rig");
    try classes.put(8, "Plan-None");
    try classes.put(9, "Plan-");
    try classes.put(10, "Datum-Grid");
    var design = [_]DxfLayer{ .{}, .{} };
    for ([_][]const u8{ "PLAN", "Datum" }, &design) |n, *L| {
        @memcpy(L.buf[0..n.len], n);
        L.len = n.len;
    }
    const lr = LayerRule{ .classes = &classes, .design = &design };
    var stream = [_]u8{0} ** 0x22;
    const e = Edge{ .owner = 1, .off = 0, .td = 2, .size = stream.len };
    const cases = [_]struct { ref: u16, layer: usize, want: ?[]const u8 }{
        .{ .ref = 7, .layer = 0, .want = "Rig" }, // prefix `Plan-` against layer `PLAN`
        .{ .ref = 7, .layer = 1, .want = null }, // a `Plan-` class on layer `Datum` stays
        .{ .ref = 10, .layer = 1, .want = "Grid" },
        .{ .ref = 10, .layer = 0, .want = null },
        .{ .ref = 2, .layer = 0, .want = null },
        .{ .ref = 8, .layer = 0, .want = null }, // derives `None`
        .{ .ref = 9, .layer = 0, .want = null }, // derives the empty name
        .{ .ref = 0, .layer = 0, .want = null }, // no classDef has ref 0
        .{ .ref = 99, .layer = 0, .want = null },
    };
    for (cases) |c| {
        std.mem.writeInt(u16, stream[0x20..0x22], c.ref, .little);
        const got = lr.derive(&stream, e, &design[c.layer]);
        if (c.want) |w| try std.testing.expectEqualStrings(w, got.?) else try std.testing.expect(got == null);
    }
    // A node too short to hold the class field.
    try std.testing.expect(lr.derive(&stream, .{ .owner = 1, .off = 0, .td = 2, .size = 0x21 }, &design[0]) == null);
}

test "ColourTable: the CMYK of 288 and 6373 give the reference RGB, and in match mode penAt and matchSolidPen take the table colour" {
    const gpa = std.testing.allocator;
    const cap = 6400;
    const sec_len = 6 + 4 * cap;
    const size = 96 + 6 * 5 + 4 * sec_len;
    const s = try gpa.alloc(u8, size);
    defer gpa.free(s);
    @memset(s, 0);
    std.mem.writeInt(u32, s[0..4], size, .little);
    s[25] = 76;
    @memcpy(s[80..84], "TDMD");
    @memcpy(s[86..90], "NDCD");
    for (0..4) |c| {
        std.mem.writeInt(u16, s[96 + 6 * c ..][0..2], @intCast(c + 2), .little);
        std.mem.writeInt(u32, s[98 + 6 * c ..][0..4], @intCast(6 * 5 + c * sec_len), .little);
        std.mem.writeInt(u32, s[96 + 30 + c * sec_len + 2 ..][0..4], cap, .little);
    }
    const put = struct {
        pub fn f(b: []u8, idx: usize, cmyk: [4]u32) void {
            for (cmyk, 0..) |v, c| std.mem.writeInt(u32, b[96 + 30 + c * sec_len + 6 + 4 * idx ..][0..4], v, .little);
        }
    }.f;
    put(s, 257, .{ 0, 0, 0, 0x3f800000 });
    put(s, 288, .{ 0, 0x3dbfffff, 0x3e992492, 0x3df8f8f8 });
    put(s, 6373, .{ 0, 0x3d4b1b7f, 0x3e4b1b7f, 0x3f068686 });
    put(s, 308, .{ 0x3eb36308, 0, 0x3f3184ac, 0 });
    const t = findColourTable(s).?;
    try std.testing.expectEqual(@as(?u24, 0xFFFFFF), t.rgb(256));
    try std.testing.expectEqual(@as(?u24, 0x000000), t.rgb(257));
    try std.testing.expectEqual(@as(?u24, 0xE0CB9D), t.rgb(288));
    try std.testing.expectEqual(@as(?u24, 0x797361), t.rgb(6373));
    try std.testing.expectEqual(@as(?u24, 0xA6FF4E), t.rgb(308));
    try std.testing.expectEqual(@as(?u24, null), t.rgb(255));
    try std.testing.expectEqual(@as(?u24, null), t.rgb(cap));

    var node = [_]u8{0} ** 0x5c;
    const classes = std.AutoHashMap(u16, usize).init(gpa);
    for ([_]struct { idx: u16, aci: u8, rgb: ?u24 }{
        .{ .idx = 288, .aci = 31, .rgb = 0xE0CB9D },
        .{ .idx = 6373, .aci = 8, .rgb = 0x797361 },
        .{ .idx = 257, .aci = 7, .rgb = null },
        .{ .idx = 261, .aci = 255, .rgb = null },
    }) |c| {
        std.mem.writeInt(u16, node[0x5a..0x5c], c.idx, .little);
        const pen = matchPenAt(&node, 0, &classes, t).?;
        try std.testing.expectEqual(c.aci, pen.aci);
        try std.testing.expectEqual(c.rgb, pen.rgb);
    }
    try std.testing.expectEqual(@as(u8, 8), nearestAci(0x797361));

    put(s, 262, .{ 0, 0, 0, 0x3f800000 });
    const e: Edge = .{ .owner = 0, .off = 0, .td = 0, .size = node.len };
    std.mem.writeInt(u16, node[0x5a..0x5c], 262, .little);
    try std.testing.expectEqual(@as(u8, 255), penAt(&node, 0, &classes).?.aci);
    try std.testing.expectEqual(@as(?Pen, null), matchSolidPen(&node, e, &classes));
    main.pen_table = findColourTable(s).?;
    defer main.pen_table = null;
    for ([_]struct { idx: u16, aci: u8, rgb: ?u24 }{
        .{ .idx = 262, .aci = 7, .rgb = null },
        .{ .idx = 6373, .aci = 8, .rgb = 0x797361 },
        .{ .idx = 308, .aci = nearestAci(0xA6FF4E), .rgb = 0xA6FF4E },
    }) |c| {
        std.mem.writeInt(u16, node[0x5a..0x5c], c.idx, .little);
        for ([_]Pen{ penAt(&node, 0, &classes).?, matchSolidPen(&node, e, &classes).? }) |pen| {
            try std.testing.expectEqual(c.aci, pen.aci);
            try std.testing.expectEqual(c.rgb, pen.rgb);
        }
    }
    // A class record's pen, its u16 at +86, takes the table's colour: the class layer colour.
    var class_rec = [_]u8{0} ** 88;
    std.mem.writeInt(u16, class_rec[86..88], 6373, .little);
    const cp = classPen(&class_rec, 0, main.pen_table.?).?;
    try std.testing.expectEqual(@as(u8, 8), cp.aci);
    try std.testing.expectEqual(@as(?u24, 0x797361), cp.rgb);
    try std.testing.expectEqual(@as(?Pen, null), classPen(class_rec[0..87], 0, main.pen_table.?));
    // The box is its own class record, of class 0, at offset 0.
    var box = [_]u8{0} ** 0x60;
    var own_class = std.AutoHashMap(u16, usize).init(gpa);
    defer own_class.deinit();
    try own_class.put(0, 0);
    const be: Edge = .{ .owner = 0, .off = 0, .td = 3, .size = box.len };
    std.mem.writeInt(i32, box[0x50..0x54], 2, .little);
    std.mem.writeInt(u16, box[0x58..0x5a], 6373, .little);
    main.fill_table = main.pen_table;
    defer main.fill_table = null;
    const fill = hatchColour(&box, be, &own_class).?.?;
    try std.testing.expectEqual(@as(u8, 8), fill.aci);
    try std.testing.expectEqual(@as(u24, 0x797361), fill.rgb);
    std.mem.writeInt(u16, box[0x58..0x5a], 262, .little);
    try std.testing.expectEqual(@as(?FillColour, null), hatchColour(&box, be, &own_class).?);
    main.fill_table = null;
    std.mem.writeInt(u16, box[0x58..0x5a], 6373, .little);
    try std.testing.expectEqual(@as(?FillColour, null), hatchColour(&box, be, &own_class).?);
}

test "hatchColour: a node of shown fill pattern 0, its own or its class's, has no HATCH fill" {
    var classes = std.AutoHashMap(u16, usize).init(std.testing.allocator);
    defer classes.deinit();
    try classes.put(0, 0);
    // The node is its own class record, of class 0, at offset 0.
    var node = [_]u8{0} ** 0x68;
    const e: Edge = .{ .owner = 0, .off = 0, .td = 21, .size = node.len };
    std.mem.writeInt(i32, node[0x50..0x54], 2, .little);
    std.mem.writeInt(u16, node[0x58..0x5a], 0x04e8, .little);
    std.mem.writeInt(i32, node[0x64..0x68], 1, .little);
    try std.testing.expectEqual(@as(u8, 63), hatchColour(&node, e, &classes).?.?.aci);
    std.mem.writeInt(i32, node[0x64..0x68], 0, .little);
    try std.testing.expectEqual(@as(??FillColour, null), hatchColour(&node, e, &classes));
    // A forced class (+80 bit 0x80) gives its pattern 2, colour and shown pattern (+96), whatever
    // the node's +0x64.
    node[80] = 0x80;
    std.mem.writeInt(i32, node[90..94], 2, .little);
    std.mem.writeInt(u16, node[84..86], 0x04e8, .little);
    std.mem.writeInt(i32, node[96..100], 1, .little);
    try std.testing.expectEqual(@as(u8, 63), hatchColour(&node, e, &classes).?.?.aci);
    std.mem.writeInt(i32, node[96..100], 0, .little);
    std.mem.writeInt(i32, node[0x64..0x68], 1, .little);
    try std.testing.expectEqual(@as(??FillColour, null), hatchColour(&node, e, &classes));
}

test "nearestAci: the reference grays and hues" {
    for ([_]struct { rgb: u24, aci: u8 }{
        .{ .rgb = 0x888888, .aci = 252 },
        .{ .rgb = 0xAAAAAA, .aci = 253 },
        .{ .rgb = 0xDDDDDD, .aci = 254 },
        .{ .rgb = 0xFFFFFF, .aci = 7 },
        .{ .rgb = 0xEE3311, .aci = 20 },
        .{ .rgb = 0x22BB66, .aci = 112 },
        .{ .rgb = 0xFF9CFF, .aci = 211 },
        .{ .rgb = 0x336633, .aci = 89 },
        .{ .rgb = 0x008000, .aci = 96 },
        .{ .rgb = 0x4433DD, .aci = 182 },
    }) |c| try std.testing.expectEqual(c.aci, nearestAci(c.rgb));
}

test "polylineArcs: each radius vertex becomes a bulge on the vertex before it" {
    // A closed circle of radius 1 stored as corner (1,0), radius (0,1), corner (-1,0),
    // radius (0,-1). Both halves run counterclockwise, so both bulges are +1.
    var s = [_]u8{0} ** (144 + 36 * 4);
    const types = [_]u8{ vt_corner, vt_radius, vt_corner, vt_radius };
    for (types, 0..) |t, i| {
        s[144 + 36 * i + 16] = 0x80;
        s[144 + 36 * i + 17] = t;
    }
    var pts = [_]Pt{ .{ .x = 1, .y = 0 }, .{ .x = 0, .y = 1 }, .{ .x = -1, .y = 0 }, .{ .x = 0, .y = -1 } };
    try std.testing.expect(polylineClosed(&s, 0, pts.len));
    try std.testing.expectEqual(@as(?usize, 2), polylineArcs(&s, 0, pts.len, 1, &pts));
    try std.testing.expectEqual(@as(f64, 1), pts[0].x);
    try std.testing.expectEqual(@as(f64, -1), pts[1].x);
    try std.testing.expectApproxEqAbs(@as(f64, 1), pts[0].bulge, 1e-12);
    try std.testing.expectApproxEqAbs(@as(f64, 1), pts[1].bulge, 1e-12);

    // Open, the last radius vertex has no vertex after it.
    s[144 + 36 * 3 + 16] = 0;
    var open = [_]Pt{ .{ .x = 1, .y = 0 }, .{ .x = 0, .y = 1 }, .{ .x = -1, .y = 0 }, .{ .x = 0, .y = -1 } };
    try std.testing.expectEqual(@as(?usize, null), polylineArcs(&s, 0, open.len, 1, &open));
}

test "joinArcRuns: two quarter arcs that meet tangentially become one side" {
    // (0,0) to (1,0), a quarter arc about (1,1) to (2,1), another to (1,2), then (0,2).
    const q = @tan(std.math.pi / 8.0);
    var lp = [_]ProfilePt{ .{ .x = 0, .y = 0 }, .{ .x = 1, .y = 0, .bulge = q }, .{ .x = 2, .y = 1, .bulge = q }, .{ .x = 1, .y = 2 }, .{ .x = 0, .y = 2 } };
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const out = try joinArcRuns(a, &lp);
    try std.testing.expectEqual(@as(usize, 4), out.len);
    const arc = for (out) |p| {
        if (p.bulge != 0) break p;
    } else unreachable;
    try std.testing.expectEqual(@as(usize, 1), arc.more.len);
    try std.testing.expectEqual(@as(f64, 2), arc.more[0].x);
    const place = ExtrudePlace{ .m = .{ 1, 0, 0, 0, 1, 0, 0, 0, 1 }, .t = .{ 0, 0, 0 }, .k = 1, .z = 0 };
    const sp = try arcRunSpline(a, arc, .{ .x = 1, .y = 2 }, place);
    try std.testing.expectEqual(@as(usize, 5), sp.points.len);
    try std.testing.expectEqual(sp.points.len + 3, sp.knots.len);
    try std.testing.expectApproxEqAbs(std.math.pi, sp.knots[sp.knots.len - 1], 1e-12);
    try std.testing.expectApproxEqAbs(@as(f64, 2), sp.points[2][0], 1e-12);

    // A corner between the arcs keeps them apart.
    lp[2].bulge = -q;
    try std.testing.expectEqual(@as(usize, 5), (try joinArcRuns(a, &lp)).len);
}

test "polylineArcs: an arc vertex of radius 0 between corners becomes a quarter-circle fillet" {
    // The Hardscape oval's quarter pie: centre (0,0), corner (0,1), arc vertex (1,1) with
    // radius 0, corner (1,0). The fillet runs from (0,1) to (1,0) clockwise, bulge -tan(pi/8).
    var s = [_]u8{0} ** (144 + 36 * 4);
    const types = [_]u8{ vt_corner, vt_corner, vt_arc, vt_corner };
    for (types, 0..) |t, i| {
        s[144 + 36 * i + 16] = 0x80;
        s[144 + 36 * i + 17] = t;
    }
    var pts: [9]Pt = undefined;
    const in = [_]Pt{ .{ .x = 0, .y = 0 }, .{ .x = 0, .y = 1 }, .{ .x = 1, .y = 1 }, .{ .x = 1, .y = 0 } };
    @memcpy(pts[0..4], &in);
    // Each tangent point falls on a corner, and each corner is written once.
    try std.testing.expectEqual(@as(?usize, 3), polylineArcs(&s, 0, 4, 1, &pts));
    const want = [_]Pt{ .{ .x = 0, .y = 0 }, .{ .x = 0, .y = 1 }, .{ .x = 1, .y = 0 } };
    for (want, 0..) |p, i| {
        try std.testing.expectApproxEqAbs(p.x, pts[i].x, 1e-12);
        try std.testing.expectApproxEqAbs(p.y, pts[i].y, 1e-12);
    }
    try std.testing.expectApproxEqAbs(-@tan(std.math.pi / 8.0), pts[1].bulge, 1e-12);
    try std.testing.expectEqual(@as(f64, 0), pts[0].bulge);
    try std.testing.expectEqual(@as(f64, 0), pts[2].bulge);
    // The arc's midpoint lies on the unit circle about the centre vertex.
    const a = bulgeArc(pts[1], pts[2]).?;
    try std.testing.expectApproxEqAbs(@as(f64, 0), a.cx, 1e-12);
    try std.testing.expectApproxEqAbs(@as(f64, 0), a.cy, 1e-12);
    try std.testing.expectApproxEqAbs(@as(f64, 1), a.r, 1e-12);

    // A stored radius of 0.5 puts the tangent points 0.5 from the vertex.
    @memcpy(pts[0..4], &in);
    std.mem.writeInt(u64, s[144 + 36 * 2 + 20 ..][0..8], @bitCast(@as(f64, 0.5)), .little);
    try std.testing.expectEqual(@as(?usize, 5), polylineArcs(&s, 0, 4, 1, &pts));
    try std.testing.expectApproxEqAbs(@as(f64, 0.5), pts[2].x, 1e-12);
    try std.testing.expectApproxEqAbs(@as(f64, 1), pts[2].y, 1e-12);
    try std.testing.expectApproxEqAbs(@as(f64, 1), pts[3].x, 1e-12);
    try std.testing.expectApproxEqAbs(@as(f64, 0.5), pts[3].y, 1e-12);

    // The stored radius is in stream units: 15 (mm) for a fillet of 0.015 m,
    // and `scale` 0.001 converts it to the units of the points.
    std.mem.writeInt(u64, s[144 + 36 * 2 + 20 ..][0..8], @bitCast(@as(f64, 500)), .little);
    @memcpy(pts[0..4], &in);
    try std.testing.expectEqual(@as(?usize, 5), polylineArcs(&s, 0, 4, 0.001, &pts));
    try std.testing.expectApproxEqAbs(@as(f64, 0.5), pts[2].x, 1e-12);
    try std.testing.expectApproxEqAbs(@as(f64, 0.5), pts[3].y, 1e-12);

    // An arc neighbour shares the edge at its midpoint. Two arc vertices with radius 0 at
    // (1,1) and (1,0) of a 1 x 1 square each use half of the edge between them.
    std.mem.writeInt(u64, s[144 + 36 * 2 + 20 ..][0..8], 0, .little);
    s[144 + 36 * 3 + 17] = vt_arc;
    @memcpy(pts[0..4], &in);
    // The two fillets meet at (1, 0.5), which is written once.
    try std.testing.expectEqual(@as(?usize, 5), polylineArcs(&s, 0, 4, 1, &pts));
    try std.testing.expectApproxEqAbs(@as(f64, 0.5), pts[2].x, 1e-12);
    try std.testing.expectApproxEqAbs(@as(f64, 1), pts[3].x, 1e-12);
    try std.testing.expectApproxEqAbs(@as(f64, 0.5), pts[3].y, 1e-12);
    try std.testing.expectApproxEqAbs(@as(f64, 0.5), pts[4].x, 1e-12);
    try std.testing.expectApproxEqAbs(@as(f64, 0), pts[4].y, 1e-12);
    try std.testing.expect(pts[2].bulge != 0 and pts[3].bulge != 0);

    // A stored radius of 0.8 reaches past the midpoint of the shared edge, so both fillets stop
    // there, as with radius 0.
    for ([_]usize{ 2, 3 }) |i| std.mem.writeInt(u64, s[144 + 36 * i + 20 ..][0..8], @bitCast(@as(f64, 0.8)), .little);
    @memcpy(pts[0..4], &in);
    try std.testing.expectEqual(@as(?usize, 5), polylineArcs(&s, 0, 4, 1, &pts));
    try std.testing.expectApproxEqAbs(@as(f64, 1), pts[3].x, 1e-12);
    try std.testing.expectApproxEqAbs(@as(f64, 0.5), pts[3].y, 1e-12);
    for ([_]usize{ 2, 3 }) |i| std.mem.writeInt(u64, s[144 + 36 * i + 20 ..][0..8], 0, .little);

    // Without room for the fillet points the arc vertices stay corners.
    var tight = in;
    try std.testing.expectEqual(@as(?usize, 4), polylineArcs(&s, 0, 4, 1, &tight));
    try std.testing.expectEqual(@as(f64, 1), tight[2].x);
    try std.testing.expectEqual(@as(f64, 1), tight[2].y);

    // Vertex 0 as the arc vertex: its first tangent point equals the last corner, which
    // the closed polyline then drops.
    s[144 + 36 * 3 + 17] = vt_corner;
    s[144 + 36 * 2 + 17] = vt_corner;
    s[144 + 36 * 0 + 17] = vt_arc;
    const square = [_]Pt{ .{ .x = 1, .y = 1 }, .{ .x = 1, .y = 0 }, .{ .x = 0, .y = 0 }, .{ .x = 0, .y = 1 } };
    @memcpy(pts[0..4], &square);
    try std.testing.expectEqual(@as(?usize, 3), polylineArcs(&s, 0, 4, 1, &pts));
    try std.testing.expectApproxEqAbs(@as(f64, 0), pts[0].x, 1e-12);
    try std.testing.expectApproxEqAbs(@as(f64, 1), pts[0].y, 1e-12);
    try std.testing.expect(pts[0].bulge != 0);
    try std.testing.expectApproxEqAbs(@as(f64, 1), pts[1].x, 1e-12);
    try std.testing.expectApproxEqAbs(@as(f64, 0), pts[1].y, 1e-12);
    try std.testing.expectApproxEqAbs(@as(f64, 0), pts[2].x, 1e-12);
    try std.testing.expectApproxEqAbs(@as(f64, 0), pts[2].y, 1e-12);
    s[144 + 36 * 0 + 17] = vt_corner;
    s[144 + 36 * 3 + 17] = vt_arc;

    // At the end of an open polyline an arc vertex has one edge and stays a corner.
    s[144 + 36 * 3 + 16] = 0;
    s[144 + 36 * 2 + 17] = vt_corner;
    @memcpy(pts[0..4], &in);
    try std.testing.expectEqual(@as(?usize, 4), polylineArcs(&s, 0, 4, 1, &pts));
    try std.testing.expectEqual(@as(f64, 1), pts[3].x);
    try std.testing.expectEqual(@as(f64, 0), pts[3].y);
}

test "splineHatch: 8 samples per span, from the first control point, closed" {
    // Six control points give four spans. Span 2 is uniform, so its midpoint is
    // (c2 + 6 c3 + c4) / 8.
    const ctrl = [_]Pt{
        .{ .x = 0, .y = 0 },  .{ .x = 4, .y = 0 },  .{ .x = 8, .y = 8 },
        .{ .x = 0, .y = 16 }, .{ .x = -8, .y = 8 }, .{ .x = 0, .y = 0 },
    };
    const sp = Spline{ .ctrl = &ctrl, .closed = true, .z = 0 };
    const mid = splinePoint(sp, 0.625);
    try std.testing.expectApproxEqAbs(@as(f64, (8 + 6 * 0 - 8) / 8.0), mid.x, 1e-12);
    try std.testing.expectApproxEqAbs(@as(f64, (8 + 6 * 16 + 8) / 8.0), mid.y, 1e-12);
    var q: [40]Pt = undefined;
    const out = splineHatch(sp, &q).?;
    try std.testing.expectEqual(@as(usize, 33), out.len);
    try std.testing.expectEqual(ctrl[0], out[0]);
    try std.testing.expectEqual(ctrl[0], out[32]);
    try std.testing.expectEqual(@as(usize, 32), hatchEdges(out));
    try std.testing.expect(splineHatch(.{ .ctrl = &ctrl, .closed = false, .z = 0 }, &q) == null);
    try std.testing.expect(splineHatch(sp, q[0..32]) == null);
}

test "bezierSpline: a closed bezier polyline in a rotated frame becomes a clamped SPLINE" {
    // A frame table of one frame, rotation 90 degrees and t = (1000, 2000, -1300) mm, then
    // a closed polyline (td21) of corner (0,0), bezier (1,0), (1,1), (0,1) in that frame.
    const tbl = 130 + 96;
    var s = [_]u8{0} ** (tbl + 144 + 36 * 4);
    s[25] = 76;
    @memcpy(s[80..84], "TDMD");
    @memcpy(s[86..90], "NDPD");
    std.mem.writeInt(u32, s[120..124], 1, .little);
    const m = [12]f64{ 0, 1, 0, -1, 0, 0, 0, 0, 1, 1000, 2000, -1300 };
    for (m, 0..) |v, j| std.mem.writeInt(u64, s[130 + 8 * j ..][0..8], @bitCast(v), .little);
    try std.testing.expect(isPlaneTable(&s, 0, tbl));

    const o = tbl;
    s[o + 25] = 21;
    s[o + 53] = 0x80;
    std.mem.writeInt(u16, s[o + 142 ..][0..2], 4, .little);
    const box = [4]f64{ 2001, 999, 2000, 1000 };
    for (box, 0..) |v, j| std.mem.writeInt(u64, s[o + 104 + 8 * j ..][0..8], @bitCast(v), .little);
    const local = [4][2]f64{ .{ 0, 0 }, .{ 0, 1 }, .{ 1, 1 }, .{ 1, 0 } }; // (y, x)
    for (local, 0..) |v, i| {
        const b = o + 144 + 36 * i;
        std.mem.writeInt(u64, s[b..][0..8], @bitCast(v[0]), .little);
        std.mem.writeInt(u64, s[b + 8 ..][0..8], @bitCast(v[1]), .little);
        s[b + 16] = 0x80;
        s[b + 17] = if (i == 0) vt_corner else vt_bezier;
    }
    var pts: [8]Pt = undefined;
    const e = Edge{ .owner = 0, .off = o, .td = 21, .size = 144 + 36 * 4 };
    const sp = bezierSpline(&s, 0, e, 1e-3, &pts).?;
    try std.testing.expect(sp.closed);
    try std.testing.expectEqual(@as(usize, 5), sp.ctrl.len);
    try std.testing.expectApproxEqAbs(@as(f64, 1.0), sp.ctrl[1].x, 1e-12);
    try std.testing.expectApproxEqAbs(@as(f64, 2.001), sp.ctrl[1].y, 1e-12);
    try std.testing.expectApproxEqAbs(@as(f64, 0.999), sp.ctrl[2].x, 1e-12);
    try std.testing.expectEqual(sp.ctrl[0], sp.ctrl[4]);
    try std.testing.expectApproxEqAbs(@as(f64, -1.3), sp.z, 1e-12);

    var out: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer out.deinit();
    var gen = HandleGen{};
    try emitSpline(&out.writer, "L", -3, null, sp, &gen, H_BR_MODEL);
    const txt = out.written();
    try std.testing.expect(std.mem.indexOf(u8, txt, "70\n11\n71\n2\n72\n8\n73\n5\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, txt, "40\n0\n40\n0\n40\n0\n40\n0.3333333333333333\n40\n0.6666666666666666\n40\n1\n40\n1\n40\n1\n") != null);

    // Two corners in a closed polyline is a form the reference does not show.
    s[o + 144 + 36 * 2 + 17] = vt_corner;
    try std.testing.expect(bezierSpline(&s, 0, e, 1e-3, &pts) == null);
    s[o + 144 + 36 * 2 + 17] = vt_bezier;
    // A vertex outside the header box after placement means the frame is not this node's.
    std.mem.writeInt(u64, s[o + 104 ..][0..8], @bitCast(@as(f64, 2000.5)), .little);
    try std.testing.expect(bezierSpline(&s, 0, e, 1e-3, &pts) == null);
}

test "bezierSpline: an elliptical arc drops its centre vertex and becomes an open SPLINE" {
    // planar.arc.asym's td21 in mm, (x, y): the centre with its edge hidden, a corner, 3 bezier
    // vertices of the 8, and the end corner with no edge after it.
    const xy = [_][2]f64{ .{ 42.5, 30.75 }, .{ 33.186239, 10.688108 }, .{ 26.249963, 12.510159 }, .{ 13.330615, 31.570140 }, .{ 42.300995, 52.706385 }, .{ 69.442504, 37.139998 } };
    const n = xy.len;
    var s = [_]u8{0} ** (144 + 36 * n);
    s[25] = 21;
    std.mem.writeInt(u16, s[142..144], n, .little);
    const box = [4]f64{ 52.706385, 13.330615, 10.688108, 69.442504 };
    for (box, 0..) |v, j| std.mem.writeInt(u64, s[104 + 8 * j ..][0..8], @bitCast(v), .little);
    for (xy, 0..) |v, i| {
        const b = 144 + 36 * i;
        std.mem.writeInt(u64, s[b..][0..8], @bitCast(v[1]), .little);
        std.mem.writeInt(u64, s[b + 8 ..][0..8], @bitCast(v[0]), .little);
        s[b + 16] = if (i == 0 or i == n - 1) 0 else 0x80;
        s[b + 17] = if (i <= 1 or i == n - 1) vt_corner else vt_bezier;
    }
    var pts: [8]Pt = undefined;
    const e = Edge{ .owner = 0, .off = 0, .td = 21, .size = 144 + 36 * n };
    const sp = bezierSpline(&s, null, e, 1, &pts).?;
    try std.testing.expect(!sp.closed);
    try std.testing.expectEqual(@as(usize, n - 1), sp.ctrl.len);
    for (sp.ctrl, xy[1..]) |p, v| {
        try std.testing.expectEqual(v[0], p.x);
        try std.testing.expectEqual(v[1], p.y);
    }
    // With the centre's edge drawn, the open form needs a corner at each end and 2 corners in
    // all, and this node has 3.
    s[144 + 16] = 0x80;
    try std.testing.expect(bezierSpline(&s, null, e, 1, &pts) == null);
}

test "polylineSpanSpline: corner, arc, bezier, corner, corner gives the curve of the reference SPLINE" {
    // planar.polyline.asym's td21 in mm, (x, y). The arc vertex stores radius 7.5 at +20.
    const xy = [_][2]f64{ .{ 5.5, 3.25 }, .{ 44, 9.75 }, .{ 38.25, 31 }, .{ 12.75, 24.5 }, .{ -2.5, 14 } };
    const types = [_]u8{ vt_corner, vt_arc, vt_bezier, vt_corner, vt_corner };
    const n = xy.len;
    var s = [_]u8{0} ** (144 + 36 * n);
    s[25] = 21;
    std.mem.writeInt(u16, s[142..144], n, .little);
    const box = [4]f64{ 31, -2.5, 3.25, 44 };
    for (box, 0..) |v, j| std.mem.writeInt(u64, s[104 + 8 * j ..][0..8], @bitCast(v), .little);
    for (xy, 0..) |v, i| {
        const b = 144 + 36 * i;
        std.mem.writeInt(u64, s[b..][0..8], @bitCast(v[1]), .little);
        std.mem.writeInt(u64, s[b + 8 ..][0..8], @bitCast(v[0]), .little);
        s[b + 16] = if (i == n - 1) 0 else 0x80;
        s[b + 17] = types[i];
    }
    std.mem.writeInt(u64, s[144 + 36 + 20 ..][0..8], @bitCast(@as(f64, 7.5)), .little);
    var pts: [5 * n + 6]Pt = undefined;
    const e = Edge{ .owner = 0, .off = 0, .td = 21, .size = 144 + 36 * n };
    try std.testing.expect(bezierSpline(&s, null, e, 1, &pts) == null);
    const sp = polylineSpanSpline(&s, e, 1, &pts).?;
    // The reference's control points, with (41.125, 20.375) added after its 6th: the midpoint
    // of the arc and bezier vertices, where the line from the arc meets the bezier span. The
    // reference's 6th lies on that line where its single knot puts it.
    const ref = [_][3]f64{
        .{ 5.5, 3.25, 1 },                            .{ 20.67503653831229, 5.812019155818958, 1 },
        .{ 35.8500730766246, 8.374038311637918, 1 },  .{ 44.00000000000001, 9.750000000000004, 0.6719918105024462 },
        .{ 41.84115412991889, 17.72834343290845, 1 }, .{ 41.48307706495945, 19.05167171645422, 1 },
        .{ 41.125, 20.375, 1 },                       .{ 38.25, 31.0, 1 },
        .{ 12.75, 24.49999999999999, 1 },             .{ 5.125000000000001, 19.25, 1 },
        .{ -2.5, 14.0, 1 },
    };
    try std.testing.expectEqual(ref.len, sp.ctrl.len);
    for (sp.ctrl, ref, 0..) |p, r, i| {
        if (i == 5) continue;
        try std.testing.expectApproxEqAbs(r[0], p.x, 1e-9);
        try std.testing.expectApproxEqAbs(r[1], p.y, 1e-9);
        try std.testing.expectApproxEqAbs(r[2], p.bulge, 1e-9);
    }
    // The line from the arc to the bezier span has its midpoint as control point.
    try std.testing.expectApproxEqAbs((ref[4][0] + ref[6][0]) / 2, sp.ctrl[5].x, 1e-12);

    var out: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer out.deinit();
    var gen = HandleGen{};
    try emitSpline(&out.writer, "L", -3, null, sp, &gen, H_BR_MODEL);
    const txt = out.written();
    try std.testing.expect(std.mem.indexOf(u8, txt, "70\n12\n71\n2\n72\n14\n73\n11\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, txt, "41\n0.6719918105024") != null);
    // The reference's first two inner knots, 0.4137682375694212 and 0.5630975615688414, are
    // spaced by span chord. Their ratio holds here.
    var knots: [14]f64 = undefined;
    var it = std.mem.splitScalar(u8, txt, '\n');
    var nk: usize = 0;
    while (it.next()) |c| if (std.mem.eql(u8, c, "40") and nk < knots.len) {
        knots[nk] = try std.fmt.parseFloat(f64, it.next().?);
        nk += 1;
    };
    try std.testing.expectEqual(@as(usize, 14), nk);
    try std.testing.expectEqual(knots[3], knots[4]);
    try std.testing.expectApproxEqAbs(0.4137682375694212 / 0.5630975615688414, knots[3] / knots[5], 1e-12);

    // A bezier vertex at an end has no neighbour on one side.
    s[144 + 36 * 4 + 17] = vt_bezier;
    try std.testing.expect(polylineSpanSpline(&s, e, 1, &pts) == null);
    s[144 + 36 * 4 + 17] = vt_corner;
    // A polyline with no bezier vertex keeps its bulges.
    s[144 + 36 * 2 + 17] = vt_corner;
    try std.testing.expect(polylineSpanSpline(&s, e, 1, &pts) == null);
}

test "polylineSpanSpline: a closed polyline of 3 corners and a bezier vertex is a closed chain from its first corner" {
    // A square of side 20 mm, (x, y), whose corner at the origin is a bezier vertex. Byte +53 is
    // 0xff, as on the nodes of this form in a group.
    const xy = [_][2]f64{ .{ 0, 0 }, .{ 20, 0 }, .{ 20, 20 }, .{ 0, 20 } };
    const types = [_]u8{ vt_bezier, vt_corner, vt_corner, vt_corner };
    const n = xy.len;
    var s = [_]u8{0} ** (144 + 36 * n);
    s[25] = 21;
    s[53] = 0xff;
    std.mem.writeInt(u16, s[142..144], n, .little);
    const box = [4]f64{ 20, 0, 0, 20 };
    for (box, 0..) |v, j| std.mem.writeInt(u64, s[104 + 8 * j ..][0..8], @bitCast(v), .little);
    for (xy, 0..) |v, i| {
        const b = 144 + 36 * i;
        std.mem.writeInt(u64, s[b..][0..8], @bitCast(v[1]), .little);
        std.mem.writeInt(u64, s[b + 8 ..][0..8], @bitCast(v[0]), .little);
        s[b + 16] = 0x80;
        s[b + 17] = types[i];
    }
    var pts: [5 * n + 6]Pt = undefined;
    const e = Edge{ .owner = 0, .off = 0, .td = 21, .size = 144 + 36 * n };
    try std.testing.expect(bezierSpline(&s, null, e, 1, &pts) == null);
    const sp = polylineSpanSpline(&s, e, 1, &pts) orelse return error.TestUnexpectedResult;
    try std.testing.expect(sp.closed and sp.spans);
    // Two line spans with their midpoints, then the bezier span from (0, 20) over the vertex
    // back to the first corner.
    const want = [_][2]f64{ .{ 20, 0 }, .{ 20, 10 }, .{ 20, 20 }, .{ 10, 20 }, .{ 0, 20 }, .{ 0, 0 }, .{ 20, 0 } };
    try std.testing.expectEqual(want.len, sp.ctrl.len);
    for (sp.ctrl, want) |p, w| {
        try std.testing.expectEqual(w[0], p.x);
        try std.testing.expectEqual(w[1], p.y);
    }

    var out: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer out.deinit();
    var gen = HandleGen{};
    try emitSpline(&out.writer, "L", -3, null, sp, &gen, H_BR_MODEL);
    // Closed, periodic and planar, degree 2, 10 knots, 7 control points.
    try std.testing.expect(std.mem.indexOf(u8, out.written(), "70\n11\n71\n2\n72\n10\n73\n7\n") != null);

    // The fill follows the curve: the middle of the bezier span is (5, 5).
    var q: [32]Pt = undefined;
    const h = splineHatch(sp, &q) orelse return error.TestUnexpectedResult;
    try std.testing.expectEqual(@as(usize, 3 * spline_hatch_samples + 1), h.len);
    try std.testing.expectApproxEqAbs(@as(f64, 5), h[2 * spline_hatch_samples + spline_hatch_samples / 2].x, 1e-12);
    try std.testing.expectApproxEqAbs(@as(f64, 5), h[2 * spline_hatch_samples + spline_hatch_samples / 2].y, 1e-12);

    // A framed node (0x80) is not this form.
    s[53] = 0x80;
    try std.testing.expect(polylineSpanSpline(&s, e, 1, &pts) == null);
}

test "cubicSpline: a closed polyline of cubic vertices passes through each vertex mid-span" {
    // A closed polyline (td21) of 5 cubic vertices, stored (y, x) in mm, read at k = 1e-3.
    const n = 5;
    const xy = [n][2]f64{ .{ 0, 0 }, .{ 4000, 500 }, .{ 5000, 3000 }, .{ 2000, 4500 }, .{ -1000, 2500 } };
    var s = [_]u8{0} ** (144 + 36 * n);
    s[25] = 21;
    std.mem.writeInt(u16, s[142..144], n, .little);
    for (xy, 0..) |v, i| {
        const b = 144 + 36 * i;
        std.mem.writeInt(u64, s[b..][0..8], @bitCast(v[1]), .little);
        std.mem.writeInt(u64, s[b + 8 ..][0..8], @bitCast(v[0]), .little);
        s[b + 16] = 0x80;
        s[b + 17] = vt_cubic;
    }
    const e = Edge{ .owner = 0, .off = 0, .td = 21, .size = s.len };
    var pts: [2 * n + 2]Pt = undefined;
    const sp = cubicSpline(&s, e, 1e-3, &pts).?;
    try std.testing.expect(sp.closed);
    try std.testing.expectEqual(@as(usize, n + 2), sp.ctrl.len);
    try std.testing.expectEqual(sp.ctrl[0], sp.ctrl[n + 1]);
    try std.testing.expectApproxEqAbs((sp.ctrl[n].x + sp.ctrl[1].x) / 2, sp.ctrl[0].x, 1e-12);
    for (0..n) |j| {
        const p = splinePoint(sp, (@as(f64, @floatFromInt(j)) + 0.5) / n);
        try std.testing.expectApproxEqAbs(xy[j][0] * 1e-3, p.x, 1e-12);
        try std.testing.expectApproxEqAbs(xy[j][1] * 1e-3, p.y, 1e-12);
    }
    // The fill boundary: 8 samples per span, so sample 4 is vertex 0.
    var q: [8 * n + 1]Pt = undefined;
    const h = splineHatch(sp, &q).?;
    try std.testing.expectEqual(@as(usize, 8 * n + 1), h.len);
    try std.testing.expectApproxEqAbs(@as(f64, 0), h[4].x, 1e-12);
    try std.testing.expectApproxEqAbs(@as(f64, 0), h[4].y, 1e-12);

    // Buffer too small for the vertices kept beside the control points.
    try std.testing.expect(cubicSpline(&s, e, 1e-3, pts[0 .. 2 * n + 1]) == null);
    // One corner vertex: the rule is measured on all-cubic nodes only.
    s[144 + 36 * 2 + 17] = vt_corner;
    try std.testing.expect(cubicSpline(&s, e, 1e-3, &pts) == null);
    s[144 + 36 * 2 + 17] = vt_cubic;
    // Open: the last vertex's segment is not drawn.
    s[144 + 36 * (n - 1) + 16] = 0;
    try std.testing.expect(cubicSpline(&s, e, 1e-3, &pts) == null);
    s[144 + 36 * (n - 1) + 16] = 0x80;
    // A framed node goes to `bezierSpline`.
    s[53] = 0x80;
    try std.testing.expect(cubicSpline(&s, e, 1e-3, &pts) == null);
}

test "openCubicSpline: an open polyline of cubic vertices between two corners takes each vertex's stored point" {
    // Corner, 2 cubic vertices, corner, stored (y, x) in mm, read at k = 1e-3. Each cubic
    // vertex's control point at +20/+28 lies off the vertex itself.
    const n = 4;
    const xy = [n][2]f64{ .{ 0, 0 }, .{ 1000, 800 }, .{ 2000, -800 }, .{ 3000, 0 } };
    const cp = [n][2]f64{ .{ 0, 0 }, .{ 1200, 1600 }, .{ 1800, -1600 }, .{ 0, 0 } };
    var s = [_]u8{0} ** (144 + 36 * n);
    s[25] = 21;
    std.mem.writeInt(u16, s[142..144], n, .little);
    for (0..n) |i| {
        const b = 144 + 36 * i;
        std.mem.writeInt(u64, s[b..][0..8], @bitCast(xy[i][1]), .little);
        std.mem.writeInt(u64, s[b + 8 ..][0..8], @bitCast(xy[i][0]), .little);
        s[b + 16] = if (i + 1 < n) 0x80 else 0;
        s[b + 17] = if (i == 0 or i == n - 1) vt_corner else vt_cubic;
        std.mem.writeInt(u64, s[b + 20 ..][0..8], @bitCast(cp[i][1]), .little);
        std.mem.writeInt(u64, s[b + 28 ..][0..8], @bitCast(cp[i][0]), .little);
    }
    const e = Edge{ .owner = 0, .off = 0, .td = 21, .size = s.len };
    var pts: [n]Pt = undefined;
    const sp = openCubicSpline(&s, e, 1e-3, &pts).?;
    try std.testing.expect(!sp.closed and !sp.spans);
    try std.testing.expectEqual(@as(usize, n), sp.ctrl.len);
    const want = [n][2]f64{ .{ 0, 0 }, .{ 1.2, 1.6 }, .{ 1.8, -1.6 }, .{ 3, 0 } };
    for (want, sp.ctrl) |p, c| {
        try std.testing.expectApproxEqAbs(p[0], c.x, 1e-12);
        try std.testing.expectApproxEqAbs(p[1], c.y, 1e-12);
    }
    // Clamped uniform knots 0 0 0 0.5 1 1 1 over 4 control points.
    var out: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer out.deinit();
    var gen = HandleGen{};
    try emitSpline(&out.writer, "L", -3, null, sp, &gen, H_BR_MODEL);
    try std.testing.expect(std.mem.indexOf(u8, out.written(), "70\n8\n71\n2\n72\n7\n73\n4\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, out.written(), "40\n0\n40\n0\n40\n0\n40\n0.5\n40\n1\n40\n1\n40\n1\n") != null);
    // Open: no fill.
    var q: [64]Pt = undefined;
    try std.testing.expect(splineHatch(sp, &q) == null);

    // Buffer too small.
    try std.testing.expect(openCubicSpline(&s, e, 1e-3, pts[0 .. n - 1]) == null);
    // A cubic vertex at an end.
    s[144 + 17] = vt_cubic;
    try std.testing.expect(openCubicSpline(&s, e, 1e-3, &pts) == null);
    s[144 + 17] = vt_corner;
    // A corner between: the rule is measured on cubic runs only.
    s[144 + 36 + 17] = vt_corner;
    try std.testing.expect(openCubicSpline(&s, e, 1e-3, &pts) == null);
    s[144 + 36 + 17] = vt_cubic;
    // Closed: `cubicSpline`'s case.
    s[144 + 36 * (n - 1) + 16] = 0x80;
    try std.testing.expect(openCubicSpline(&s, e, 1e-3, &pts) == null);
    s[144 + 36 * (n - 1) + 16] = 0;
    // A framed node.
    s[53] = 0x80;
    try std.testing.expect(openCubicSpline(&s, e, 1e-3, &pts) == null);
}

test "periodicQuadratic: a 9-vertex tree canopy gives the reference SPLINE's control points" {
    // The vertices are ours. The control points are the reference SPLINE's.
    const v = [_]Pt{
        .{ .x = 0.186425, .y = 2.647929 },   .{ .x = -1.718568, .y = 2.455565 },  .{ .x = -2.693575, .y = 1.293079 },
        .{ .x = -2.806075, .y = -1.181921 }, .{ .x = -1.718575, .y = -2.183688 }, .{ .x = 0.681425, .y = -2.756921 },
        .{ .x = 2.481425, .y = -1.031921 },  .{ .x = 2.607463, .y = 1.068079 },   .{ .x = 1.423925, .y = 2.320579 },
    };
    const ref = [_]Pt{
        .{ .x = 0.8550541942580072, .y = 2.570607374574351 },  .{ .x = 0.3328329822821514, .y = 2.694778355883877 },
        .{ .x = -1.882713031128698, .y = 2.567974698591 },     .{ .x = -2.784994617494658, .y = 1.542107545306689 },
        .{ .x = -2.955881223861836, .y = -1.475988178519124 }, .{ .x = -1.928403344923509, .y = -2.141602905970386 },
        .{ .x = 0.7777743691717548, .y = -3.143885431839813 }, .{ .x = 2.713128053311171, .y = -1.050479482496922 },
        .{ .x = 2.794883810351346, .y = 1.191445377309517 },   .{ .x = 1.377275406233863, .y = 2.446436393264825 },
        .{ .x = 0.8550541942580072, .y = 2.570607374574351 },
    };
    var ctrl: [v.len + 2]Pt = undefined;
    const sp = periodicQuadratic(&v, &ctrl);
    for (ref, sp.ctrl) |r, c| {
        try std.testing.expectApproxEqAbs(r.x, c.x, 1e-4);
        try std.testing.expectApproxEqAbs(r.y, c.y, 1e-4);
    }
}

test "boxOutline: a box POLYLINE is clockwise for every sign of its lengths" {
    // A 188-byte box node at the origin with direction (dy, dx) = (0, 1). The header box is
    // zero, so `boxShift` moves nothing.
    var s = [_]u8{0} ** 188;
    s[25] = 3;
    std.mem.writeInt(u64, s[164..172], @bitCast(@as(f64, 1)), .little);
    const lengths = [_][2]f64{ .{ 2000, 1000 }, .{ 2000, -1000 }, .{ -2000, 1000 }, .{ -2000, -1000 } };
    for (lengths) |l| {
        std.mem.writeInt(u64, s[172..180], @bitCast(l[0]), .little);
        std.mem.writeInt(u64, s[180..188], @bitCast(l[1]), .little);
        var q: [4]Pt = undefined;
        try std.testing.expect(boxOutline(&s, 0, 1e-3, &q));
        var area2: f64 = 0;
        for (0..4) |i| area2 += q[i].x * q[(i + 1) % 4].y - q[(i + 1) % 4].x * q[i].y;
        try std.testing.expectApproxEqAbs(@as(f64, -4), area2, 1e-12);
        // The SOLID corners keep the order `boxCorners` builds.
        var c: [4]Pt = undefined;
        try std.testing.expect(boxCorners(&s, 0, 1e-3, &c));
        const reversed = l[0] * l[1] > 0;
        for (0..4) |i| try std.testing.expectEqual(c[if (reversed) 3 - i else i], q[i]);
    }
}

test "emitNode: a box is a POLYLINE with group 70 129 in match mode and 1 in the default export" {
    const gpa = std.testing.allocator;
    var s = [_]u8{0} ** 188;
    s[25] = 3;
    std.mem.writeInt(u64, s[164..172], @bitCast(@as(f64, 1)), .little);
    std.mem.writeInt(u64, s[172..180], @bitCast(@as(f64, 2000)), .little);
    std.mem.writeInt(u64, s[180..188], @bitCast(@as(f64, 1000)), .little);
    for ([_]bool{ false, true }) |match| {
        var out: std.Io.Writer.Allocating = .init(gpa);
        defer out.deinit();
        var points: [4]Pt = undefined;
        var nn: usize = 0;
        var bbox = [4]f64{ std.math.inf(f64), std.math.inf(f64), -std.math.inf(f64), -std.math.inf(f64) };
        var size_bad = [_]usize{0} ** 128;
        var curve_bad: usize = 0;
        var gen = HandleGen{};
        const e = Edge{ .owner = 0, .off = 0, .td = 3, .size = 188 };
        try std.testing.expect(try emitNode(&out.writer, &s, e, null, "0", -3, null, match, &points, &nn, &bbox, null, &size_bad, &curve_bad, &gen, 1, text_ascent_default, 0, 0x40, false));
        try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, out.written(), if (match) "\n70\n129\n" else "\n70\n1\n"));
        try std.testing.expectEqual(@as(usize, 4), nn);
    }
}

test "emitNode: a box in a vertical plane frame is a POLYLINE in the frame's OCS, and has no plan fill outline" {
    // A plane table of 3 frames: 0 is a vertical plane, the rows (1, 0, 0), (0, 0, 1) and
    // (0, -1, 0) moved by (914.4, -508.1285, 0); 1 is flat; 2 is not orthonormal. The box is the
    // first of the 16 measured: Vectorworks writes it with extrusion (0, -1, 0), elevation
    // 508.1285 and the vertices below. Its header box holds the plan projection.
    const gpa = std.testing.allocator;
    const tbl = 130 + 96 * 3;
    var s = [_]u8{0} ** (tbl + 188);
    s[25] = 76;
    @memcpy(s[80..84], "TDMD");
    @memcpy(s[86..90], "NDPD");
    std.mem.writeInt(u32, s[120..124], 3, .little);
    const frames = [3][12]f64{
        .{ 1, 0, 0, 0, 0, 1, 0, -1, 0, 914.4, -508.1285, 0 },
        .{ 1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0 },
        .{ 1, 0, 0, 0, 0, 2, 0, -1, 0, 0, 0, 0 },
    };
    for (frames, 0..) |f, i| for (f, 0..) |v, j| std.mem.writeInt(u64, s[130 + 96 * i + 8 * j ..][0..8], @bitCast(v), .little);
    const b = tbl;
    s[b + 25] = 3;
    s[b + 53] = 0x80;
    for ([_]struct { usize, f64 }{
        .{ 104, -508.1285 }, .{ 112, 479.6548316157435 }, .{ 120, -508.1285 },       .{ 128, 553.3975097656248 },
        .{ 140, 258.2399905649746 }, .{ 148, -434.7451683842565 }, .{ 164, 1 },
        .{ 172, 73.7426781498813 }, .{ 180, 38.7700195312501 },
    }) |fv| std.mem.writeInt(u64, s[b + fv[0] ..][0..8], @bitCast(fv[1]), .little);
    // Only frame 0 is a tilted frame.
    for ([_]u16{ 0, 1, 2, 3 }, [_]?usize{ 130, null, null, null }) |i, want| {
        std.mem.writeInt(u16, s[b + 50 ..][0..2], i, .little);
        try std.testing.expectEqual(want, tiltedFrameAt(&s, 0, b));
    }
    std.mem.writeInt(u16, s[b + 50 ..][0..2], 0, .little);
    const e = Edge{ .owner = 0, .off = b, .td = 3, .size = 188, .frame_at = tiltedFrameAt(&s, 0, b).? };
    var out: std.Io.Writer.Allocating = .init(gpa);
    defer out.deinit();
    var points: [5]Pt = undefined;
    var nn: usize = 0;
    var bbox = [4]f64{ std.math.inf(f64), std.math.inf(f64), -std.math.inf(f64), -std.math.inf(f64) };
    var size_bad = [_]usize{0} ** 128;
    var curve_bad: usize = 0;
    var gen = HandleGen{};
    try std.testing.expect(try emitNode(&out.writer, &s, e, null, "0", -3, null, true, &points, &nn, &bbox, null, &size_bad, &curve_bad, &gen, 1, text_ascent_default, 0, 0x40, false));
    const t = out.written();
    try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, t, "\n41\n0.0\n210\n0.000000000000000\n220\n-1.000000000000000\n230\n0.000000000000000\n"));
    try std.testing.expectEqual(@as(usize, 5), std.mem.count(u8, t, "\n30\n508.128500\n"));
    const vw = [4]Pt{ .{ .x = 479.6548316157435, .y = 297.0100100962247 }, .{ .x = 553.3975097656248, .y = 297.0100100962247 }, .{ .x = 553.3975097656248, .y = 258.2399905649746 }, .{ .x = 479.6548316157435, .y = 258.2399905649746 } };
    for (vw) |v| {
        var hit = false;
        for (points[0..4]) |p| hit = hit or (@abs(p.x - v.x) < 1e-9 and @abs(p.y - v.y) < 1e-9);
        try std.testing.expect(hit);
    }
    // The plan extent is the projection: y is the plane's -508.1285.
    try std.testing.expectApproxEqAbs(@as(f64, -508.1285), bbox[1], 1e-9);
    try std.testing.expectApproxEqAbs(@as(f64, -508.1285), bbox[3], 1e-9);
    try std.testing.expect(fillOutline(&s, e, 1, &points) == null);
}

test "emitNode: a td5 on a plane frame is placed through the frame and grows the extent by its framed header box" {
    // ix.planar.76a55dfa0e99: frame 0 is a mirror with t = (-576/65, 72/65), and the polygon
    // and its header box are in frame coordinates.
    const gpa = std.testing.allocator;
    const tbl = 130 + 96;
    const local = [5][2]f64{ .{ 3.5, -2.25 }, .{ 41, 5.75 }, .{ 29.5, 27 }, .{ 8.25, 19.5 }, .{ -6, 11.25 } };
    var s = [_]u8{0} ** (tbl + 144 + 16 * local.len);
    s[25] = 76;
    @memcpy(s[80..84], "TDMD");
    @memcpy(s[86..90], "NDPD");
    std.mem.writeInt(u32, s[120..124], 1, .little);
    const m = [12]f64{ -63.0 / 65.0, 16.0 / 65.0, 0, 16.0 / 65.0, 63.0 / 65.0, 0, 0, 0, 1, -576.0 / 65.0, 72.0 / 65.0, 0 };
    for (m, 0..) |v, j| std.mem.writeInt(u64, s[130 + 8 * j ..][0..8], @bitCast(v), .little);
    const o = tbl;
    s[o + 25] = 5;
    s[o + 53] = 0x80;
    s[o + 141] = 1;
    std.mem.writeInt(u16, s[o + 142 ..][0..2], local.len, .little);
    const box = [4]f64{ 27, -6, -2.25, 41 };
    for (box, 0..) |v, j| std.mem.writeInt(u64, s[o + 104 + 8 * j ..][0..8], @bitCast(v), .little);
    for (local, 0..) |v, i| {
        std.mem.writeInt(u64, s[o + 144 + 16 * i ..][0..8], @bitCast(v[1]), .little);
        std.mem.writeInt(u64, s[o + 152 + 16 * i ..][0..8], @bitCast(v[0]), .little);
    }
    const at = planeFrameAt(&s, 0, o).?;
    for ([_]usize{ at, 0 }) |frame_at| {
        var out: std.Io.Writer.Allocating = .init(gpa);
        defer out.deinit();
        var points: [8]Pt = undefined;
        var nn: usize = 0;
        var bbox = [4]f64{ std.math.inf(f64), std.math.inf(f64), -std.math.inf(f64), -std.math.inf(f64) };
        var size_bad = [_]usize{0} ** 128;
        var curve_bad: usize = 0;
        var gen = HandleGen{};
        const e = Edge{ .owner = 0, .off = o, .td = 5, .size = 144 + 16 * local.len, .frame_at = frame_at };
        try std.testing.expect(try emitNode(&out.writer, &s, e, null, "0", -3, null, true, &points, &nn, &bbox, null, &size_bad, &curve_bad, &gen, 1, text_ascent_default, 0, 0x40, false));
        if (frame_at == 0) {
            try std.testing.expectEqual(Pt{ .x = 3.5, .y = -2.25 }, points[0]);
            try std.testing.expectEqual([4]f64{ -6, -2.25, 41, 27 }, bbox);
            continue;
        }
        try std.testing.expectApproxEqAbs(@as(f64, -832.5 / 65.0), points[0].x, 1e-12);
        try std.testing.expectApproxEqAbs(@as(f64, -13.75 / 65.0), points[0].y, 1e-12);
        const want = [4]f64{ -3195.0 / 65.0, -165.75 / 65.0, 234.0 / 65.0, 2429.0 / 65.0 };
        for (want, bbox) |a, b| try std.testing.expectApproxEqAbs(a, b, 1e-12);
    }
    s[o + 53] = 0;
    try std.testing.expect(planeFrameAt(&s, 0, o) == null);
}

test "emitNode: a turned oval grows the extent by its turned bounding rectangle" {
    // A 4 x 2 oval turned by 30 degrees about (0, 0). Its rectangle box has the half sizes
    // 2 cos 30 + 1 sin 30 and 2 sin 30 + 1 cos 30.
    const gpa = std.testing.allocator;
    var s = [_]u8{0} ** 188;
    s[25] = 4;
    const c = @cos(std.math.pi / 6.0);
    const n = @sin(std.math.pi / 6.0);
    const hx = 2 * c + n;
    const hy = 2 * n + c;
    for ([_]f64{ hy, -hx, -hy, hx }, 0..) |v, j| std.mem.writeInt(u64, s[104 + 8 * j ..][0..8], @bitCast(v), .little);
    for ([_]f64{ -2 * n - c, -2 * c + n, n, c, 4, 2 }, 0..) |v, j| std.mem.writeInt(u64, s[140 + 8 * j ..][0..8], @bitCast(v), .little);
    var out: std.Io.Writer.Allocating = .init(gpa);
    defer out.deinit();
    var points: [4]Pt = undefined;
    var nn: usize = 0;
    var bbox = [4]f64{ std.math.inf(f64), std.math.inf(f64), -std.math.inf(f64), -std.math.inf(f64) };
    var size_bad = [_]usize{0} ** 128;
    var curve_bad: usize = 0;
    var gen = HandleGen{};
    const e = Edge{ .owner = 0, .off = 0, .td = 4, .size = 188 };
    try std.testing.expect(try emitNode(&out.writer, &s, e, null, "0", -3, null, true, &points, &nn, &bbox, null, &size_bad, &curve_bad, &gen, 1, text_ascent_default, 0, 0x40, false));
    for ([4]f64{ -hx, -hy, hx, hy }, bbox) |want, got| try std.testing.expectApproxEqAbs(want, got, 1e-12);
}

test "dxfName: forbidden characters become `_`, and the ends are trimmed" {
    var buf: [128]u8 = undefined;
    const cases = [_]struct { raw: []const u8, want: []const u8, replaced: usize }{
        .{ .raw = "{Shadow 9:00 AM}", .want = "{Shadow 9_00 AM}", .replaced = 1 },
        .{ .raw = "Large Corner Desk   ", .want = "Large Corner Desk", .replaced = 0 },
        .{ .raw = " Concrete <Hatch> ", .want = "Concrete _Hatch_", .replaced = 2 },
        .{ .raw = "*U1", .want = "_U1", .replaced = 1 },
        .{ .raw = "<>/\\\":;?*|=`", .want = "____________", .replaced = 12 },
        .{ .raw = "M?bel_2", .want = "M_bel_2", .replaced = 1 },
        .{ .raw = "Canopy, green", .want = "Canopy_ green", .replaced = 1 },
    };
    for (cases) |c| {
        const r = dxfName(&buf, c.raw, buf.len);
        try std.testing.expectEqualStrings(c.want, buf[0..r.len]);
        try std.testing.expectEqual(c.replaced, r.replaced);
    }
}

test "layerRenamedLike: a renamed layer never merges with a different document name" {
    var a = DxfLayer{};
    a.setName("A/B");
    var b = DxfLayer{};
    b.setName("a_b");
    var c = DxfLayer{};
    c.setName("A/B");
    var d = DxfLayer{};
    d.setName("WALLS");
    const earlier = [_]DxfLayer{a};
    try std.testing.expectEqualStrings("A_B", a.name());
    try std.testing.expectEqualStrings("A/B", a.rawName());
    try std.testing.expect(layerRenamedLike(&earlier, &b));
    // The same document name twice is one layer, as before.
    try std.testing.expect(!layerRenamedLike(&earlier, &c));
    // Names that differ only in case, neither renamed, keep their earlier behaviour.
    var e = DxfLayer{};
    e.setName("Walls");
    try std.testing.expect(!layerRenamedLike(&[_]DxfLayer{d}, &e));
}

test "LayerRule: the class prefix and the derived name match the document's layer names" {
    const gpa = std.testing.allocator;
    var classes = std.AutoHashMap(u16, []const u8).init(gpa);
    defer classes.deinit();
    try classes.put(7, "A/B-Walls");
    try classes.put(8, "Plan -Walls");
    try classes.put(9, "X-a_b");
    try classes.put(10, "X-A/B");
    try classes.put(11, "X-a:b");
    var design = [_]DxfLayer{ .{}, .{}, .{}, .{} };
    design[0].setName("A/B");
    design[1].setName("Plan ");
    design[2].setName("X");
    // `a_b` after `A/B`: the scan in cmdDxf writes it as `a_b_1`.
    design[3].setName("a_b");
    @memcpy(design[3].raw_buf[0..3], "a_b");
    design[3].raw_len = 3;
    @memcpy(design[3].buf[0..5], "a_b_1");
    design[3].len = 5;
    var lr = LayerRule{ .classes = &classes, .design = &design };
    defer lr.derived.deinit(gpa);
    var stream = [_]u8{0} ** 0x22;
    const e = Edge{ .owner = 1, .off = 0, .td = 2, .size = stream.len };
    std.mem.writeInt(u16, stream[0x20..0x22], 7, .little);
    try std.testing.expectEqualStrings("Walls", lr.derive(&stream, e, &design[0]).?);
    std.mem.writeInt(u16, stream[0x20..0x22], 8, .little);
    try std.testing.expectEqualStrings("Walls", lr.derive(&stream, e, &design[1]).?);
    // A derived name joins the design layer with that document name.
    std.mem.writeInt(u16, stream[0x20..0x22], 9, .little);
    try std.testing.expect(try lr.target(gpa, &stream, e, &design[2]) == &design[3]);
    std.mem.writeInt(u16, stream[0x20..0x22], 10, .little);
    try std.testing.expect(try lr.target(gpa, &stream, e, &design[2]) == &design[0]);
    // `a:b` is a third document name. It takes a suffix past both DXF names.
    std.mem.writeInt(u16, stream[0x20..0x22], 11, .little);
    const t = try lr.target(gpa, &stream, e, &design[2]);
    try std.testing.expectEqualStrings("a_b_2", t.name());
    try std.testing.expectEqualStrings("a:b", t.rawName());
    // A derived name past 64 bytes joins its own earlier layer.
    try classes.put(12, "X-" ++ "L" ** 70);
    std.mem.writeInt(u16, stream[0x20..0x22], 12, .little);
    const l1 = try lr.target(gpa, &stream, e, &design[2]);
    const l1_name = l1.name();
    try std.testing.expectEqual(@as(usize, 64), l1_name.len);
    const count = lr.derived.items.len;
    _ = try lr.target(gpa, &stream, e, &design[2]);
    try std.testing.expectEqual(count, lr.derived.items.len);
}

test "Xt.parse: a field the stream inserts leaves base-schema indices valid" {
    // A stream can insert a pointer into REGION before its type byte. Base field 6 then
    // reads the type.
    const b = "PS\x00\x00" ++ "\x00\x01x" ++ "\x00\x00\x00\x0dSCH_1_2_13006" ++ "\x00\x13" ++ "\x00\x00\x00\x00" ++
        "\x00\x13" ++ "\x08" ++ "CCCCCC" ++ "I\x02pp\x00\x01\x00\x01" ++ "CZ" ++
        "\x00\x03" ++ "\x00\x00\x00\x07" ++ "\x00\x01" ** 6 ++ "S" ++
        "\x00\x1d" ++ "\xff" ++ "\xff\xfb\x00\x01" ++ "\x00\x00\x00\x00" ++ "\x00\x01" ** 4 ++ "\x3f\xf0" ++ "\x00" ** 22 ++
        "\x00\x01\x00\x01";
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const x = try Xt.parse(arena.allocator(), b);
    const reg = x.get(2, xt_t.region).?;
    try std.testing.expectEqual(@as(usize, 8), reg.off.len);
    try std.testing.expectEqual(@as(u8, 'S'), try x.charField(reg, xt_f.region_type));
    // A two-word pointer: -5 then 1 is 1·32767 + 5 - 1.
    const pt = x.get(32771, xt_t.point).?;
    try std.testing.expectEqual(@as(f64, 1.0), (try x.vecField(pt, xt_f.point_pvec))[0]);
}

test "dxfLineweight: a weight above 83 mils is DEFAULT, as are the raw values a document can hold at +0x54" {
    try std.testing.expectEqual(@as(i16, 0), dxfLineweight(0));
    try std.testing.expectEqual(@as(i16, 5), dxfLineweight(2));
    try std.testing.expectEqual(@as(i16, 25), dxfLineweight(10));
    try std.testing.expectEqual(@as(i16, 70), dxfLineweight(28));
    try std.testing.expectEqual(@as(i16, 211), dxfLineweight(83));
    for ([_]u16{ 84, 0x0100, 0x4000, 0x6000, 0x6005, 0x9400, 0xE302, 0xF600 }) |v|
        try std.testing.expectEqual(@as(i16, -3), dxfLineweight(v));
}

test "readMultiPrism: two profiles give two shells placed by the transposed owner matrix" {
    const a = std.testing.allocator;
    var s = TestStream{};
    defer s.deinit();
    const ex = try s.extrude(.{ 0, 0, 0 });
    // Row-major M = [0 1 0; -1 0 0; 0 0 1].
    for ([9]f64{ 0, 1, 0, -1, 0, 0, 0, 0, 1 }, 0..) |x, i| s.put(ex + 204 + 8 * i, x);
    s.put(ex + 276, 100);
    _ = try s.profile(&test_tri);
    _ = try s.lattice(&.{ .{ 0, 0, 0 }, .{ 10, 0, 0 }, .{ 10, 10, 0 }, .{ 0, 10, 0 } }, .{ 0, 0, 5 });
    _ = try s.profile(&test_tri);
    _ = try s.lattice(&.{ .{ 0, 10, 0 }, .{ 10, 10, 0 }, .{ 10, 30, 0 }, .{ 0, 30, 0 } }, .{ 0, 0, 5 });
    try s.end();
    var why: PrismDecline = undefined;
    const shells = (try testMultiPrism(a, s.buf.items, ex, &why)).?;
    defer freeCsg(a, shells);
    try std.testing.expectEqual(@as(usize, 2), shells.len);
    try std.testing.expectApproxEqAbs(@as(f64, 500), shells[0].fs.volume, 1e-9);
    try std.testing.expectApproxEqAbs(@as(f64, 1000), shells[1].fs.volume, 1e-9);
    for (shells) |sh| {
        try std.testing.expectEqual(@as(usize, 8), sh.v.len);
        try std.testing.expectEqual(@as(usize, 6), sh.fs.count());
    }
    // Mᵀ·p + t puts the first square at x 90..100, y 0..10. M·p + t would put it at x 100..110, y -10..0.
    var lo = shells[0].v[0];
    var hi = shells[0].v[0];
    for (shells[0].v) |p| for (0..3) |i| {
        lo[i] = @min(lo[i], p[i]);
        hi[i] = @max(hi[i], p[i]);
    };
    try std.testing.expectEqualSlices(f64, &.{ 90, 0, 0 }, &lo);
    try std.testing.expectEqualSlices(f64, &.{ 100, 10, 5 }, &hi);
}

test "sweepLatticeCells: a sweep's ring mesh gives its cells of 3 or 4 corners, closing to the first column only for a closed profile" {
    const a = std.testing.allocator;
    // Profile (2, 0), (2, 5), (0, 5) turned about the y axis in rows of 90 degrees. Rows 4 and 5
    // repeat row 0, so the cells between them have no area. Column 2 lies on the axis, so the
    // cells beside it have 3 corners.
    const prof = [_][2]f64{ .{ 2, 0 }, .{ 2, 5 }, .{ 0, 5 } };
    const rows = 6;
    for ([_]bool{ false, true }) |closed| {
        var s = TestStream{};
        defer s.deinit();
        const sw = try s.node(300, 34);
        // Row-major M = [0 1 0; -1 0 0; 0 0 1], applied as Mᵀ, then t.
        for ([9]f64{ 0, 1, 0, -1, 0, 0, 0, 0, 1 }, 0..) |x, i| s.put(sw + 204 + 8 * i, x);
        s.put(sw + 276, 100);
        const pl = try s.profile(&.{ .{ 2, 0, 0 }, .{ 2, 5, 0 }, .{ 0, 5, 0 } });
        if (!closed) s.buf.items[pl + 144 + 36 * 2 + 16] = 0;
        const n = prof.len * rows;
        const lo = try s.node(114 + 24 * n, lattice_node);
        std.mem.writeInt(u16, s.buf.items[lo + 108 ..][0..2], prof.len, .little);
        std.mem.writeInt(u16, s.buf.items[lo + 110 ..][0..2], rows, .little);
        std.mem.writeInt(u16, s.buf.items[lo + 112 ..][0..2], n, .little);
        for (prof, 0..) |p, c| for (0..rows) |r| {
            const th = std.math.pi / 2.0 * @as(f64, @floatFromInt(@min(r, 4) % 4));
            const q = [3]f64{ p[0] * @cos(th), p[1], p[0] * @sin(th) };
            for (0..3) |i| s.put(lo + 114 + 24 * (c * rows + r) + 8 * i, q[i]);
        };
        try s.end();
        var tree = try parseTree(a, s.buf.items);
        defer testFreeTree(&tree);
        const cells = (try sweepLatticeCells(a, s.buf.items, &tree, sw, 1)).?;
        defer a.free(cells);
        // Open: 4 quads and 4 triangles. Closed: 4 more triangles from column 2 back to column 0.
        try std.testing.expectEqual(@as(usize, if (closed) 12 else 8), cells.len);
        var tris: usize = 0;
        for (cells) |c| tris += @intFromBool(dist3(c[2], c[3]) < 1e-9);
        try std.testing.expectEqual(@as(usize, if (closed) 8 else 4), tris);
        // Point (2, 0, 0) placed as Mᵀ·p + t.
        for (0..3) |i| try std.testing.expectApproxEqAbs(([3]f64{ 100, 2, 0 })[i], cells[0][0][i], 1e-12);
    }
}

test "readMultiPrism: the detail level with the most columns is read" {
    const a = std.testing.allocator;
    var s = TestStream{};
    defer s.deinit();
    const ex = try s.extrude(.{ 0, 0, 0 });
    const sq4 = [_][3]f64{ .{ 0, 0, 0 }, .{ 10, 0, 0 }, .{ 10, 10, 0 }, .{ 0, 10, 0 } };
    const sq8 = [_][3]f64{ .{ 0, 0, 0 }, .{ 5, 0, 0 }, .{ 10, 0, 0 }, .{ 10, 5, 0 }, .{ 10, 10, 0 }, .{ 5, 10, 0 }, .{ 0, 10, 0 }, .{ 0, 5, 0 } };
    _ = try s.profile(&test_tri);
    _ = try s.lattice(&sq4, .{ 0, 0, 3 });
    _ = try s.lattice(&sq8, .{ 0, 0, 3 });
    try s.end();
    var why: PrismDecline = undefined;
    const shells = (try testMultiPrism(a, s.buf.items, ex, &why)).?;
    defer freeCsg(a, shells);
    try std.testing.expectEqual(@as(usize, 1), shells.len);
    try std.testing.expectEqual(@as(usize, 16), shells[0].v.len);
    try std.testing.expectApproxEqAbs(@as(f64, 300), shells[0].fs.volume, 1e-9);
}

test "readMultiPrism: a level that starts 0.016 mm from the first level is a level" {
    const a = std.testing.allocator;
    var s = TestStream{};
    defer s.deinit();
    const ex = try s.extrude(.{ 0, 0, 0 });
    _ = try s.profile(&test_tri);
    _ = try s.lattice(&.{ .{ 0, 0, 0 }, .{ 5, 0, 0 }, .{ 5, 10, 0 }, .{ 0, 10, 0 } }, .{ 0, 0, 3 });
    _ = try s.lattice(&.{ .{ 5, 0, 0 }, .{ 10, 0, 0 }, .{ 10, 10, 0 }, .{ 5, 10, 0 } }, .{ 0, 0, 3 });
    _ = try s.lattice(&.{ .{ 0.016, 0, 0 }, .{ 5, 0, 0 }, .{ 5, 5, 0 }, .{ 5, 10, 0 }, .{ 0, 10, 0 } }, .{ 0, 0, 3 });
    _ = try s.lattice(&.{ .{ 5, 0, 0 }, .{ 10, 0, 0 }, .{ 10, 10, 0 }, .{ 5, 10, 0 }, .{ 5, 5, 0 } }, .{ 0, 0, 3 });
    try s.end();
    var why: PrismDecline = undefined;
    const shells = (try testMultiPrism(a, s.buf.items, ex, &why)) orelse return error.TestUnexpectedResult;
    defer freeCsg(a, shells);
    try std.testing.expectEqual(@as(usize, 1), shells.len);
    try std.testing.expectApproxEqAbs(@as(f64, 3 * (100 - 0.5 * 0.016 * 10)), shells[0].fs.volume, 1e-9);
}

test "extrudeSab: a radius vertex and a bezier hole give exact spline sides, and a shell point off the profile declines" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var s = TestStream{};
    defer s.deinit();
    const ex = try s.extrude(.{ 0, 0, 0 });
    // A 20 x 10 rectangle with a half circle of radius 5 on its right side, and a hole of four
    // bezier vertices on the corners of the square 8..12 x 3..7.
    _ = try s.profile(&.{ .{ 0, 0, vt_corner }, .{ 20, 0, vt_corner }, .{ 25, 5, vt_radius }, .{ 20, 10, vt_corner }, .{ 0, 10, vt_corner } });
    _ = try s.profile(&.{ .{ 8, 3, vt_bezier }, .{ 12, 3, vt_bezier }, .{ 12, 7, vt_bezier }, .{ 8, 7, vt_bezier } });
    var outer = std.ArrayList([3]f64).empty;
    try outer.appendSlice(a, &.{ .{ 0, 0, 0 }, .{ 20, 0, 0 } });
    for (1..8) |i| {
        const ang = -std.math.pi / 2.0 + std.math.pi * @as(f64, @floatFromInt(i)) / 8;
        try outer.append(a, .{ 20 + 5 * @cos(ang), 5 + 5 * @sin(ang), 0 });
    }
    try outer.appendSlice(a, &.{ .{ 20, 10, 0 }, .{ 0, 10, 0 } });
    var hole = std.ArrayList([3]f64).empty;
    const ctrl = [_][2]f64{ .{ 12, 3 }, .{ 12, 7 }, .{ 8, 7 }, .{ 8, 3 } };
    for (ctrl, 0..) |c, i| {
        const p = ctrl[(i + 3) % 4];
        const b = ctrl[(i + 1) % 4];
        const p0 = ProfilePt{ .x = (p[0] + c[0]) / 2, .y = (p[1] + c[1]) / 2 };
        const p1 = ProfilePt{ .x = (c[0] + b[0]) / 2, .y = (c[1] + b[1]) / 2 };
        for (0..4) |j| {
            const q = quadPoint(p0, c, p1, @as(f64, @floatFromInt(j)) / 4);
            try hole.append(a, .{ q[0], q[1], 0 });
        }
    }
    _ = try s.lattice(outer.items, .{ 0, 0, 4 });
    _ = try s.lattice(hole.items, .{ 0, 0, 4 });
    try s.end();
    var shell = std.ArrayList([3]f64).empty;
    for ([_][]const [3]f64{ outer.items, hole.items }) |lat| for (lat) |p| try shell.appendSlice(a, &.{ p, add3(p, .{ 0, 0, 4 }) });
    var tree = try parseTree(std.testing.allocator, s.buf.items);
    defer testFreeTree(&tree);

    const got = try extrudeSab(a, s.buf.items, &tree, ex, 1, &.{shell.items});
    try std.testing.expect(got == .bodies);
    try std.testing.expect(got.bodies.off < 1e-9);
    try std.testing.expectEqual(@as(usize, 1), got.bodies.bodies.len);
    const body = got.bodies.bodies[0];
    // 4 outer sides, 4 hole sides and 2 caps. The arc and the 4 quadratics are spline faces.
    try std.testing.expectEqual(@as(usize, 10), body.faces.len);
    var arcs: usize = 0;
    var quads: usize = 0;
    for (body.faces) |f| if (f.surface == .spline) {
        const sf = f.surface.spline.sf;
        if (sf.weights == null) {
            quads += 1;
            try std.testing.expectEqual(@as(usize, 3), sf.n[0]);
        } else {
            arcs += 1;
            // Two 90° spans. The middle control point is the far end of the half circle.
            try std.testing.expectEqual(@as(usize, 5), sf.n[0]);
            try std.testing.expectApproxEqAbs(@as(f64, 25), sf.points[2 * 2][0], 1e-12);
            try std.testing.expectApproxEqAbs(@as(f64, 5), sf.points[2 * 2][1], 1e-12);
            try std.testing.expectApproxEqAbs(@sqrt(0.5), sf.weights.?[2 * 1], 1e-12);
        }
    };
    try std.testing.expectEqual(@as(usize, 1), arcs);
    try std.testing.expectEqual(@as(usize, 4), quads);

    shell.items[2][1] += 0.1;
    const off_profile = try extrudeSab(a, s.buf.items, &tree, ex, 1, &.{shell.items});
    try std.testing.expectEqualStrings("lattice_off_profile", off_profile.declined);
}

test "extrudeSab: an ellipse oval gives four rational quadratic sides on the ellipse" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var s = TestStream{};
    defer s.deinit();
    const ex = try s.extrude(.{ 0, 0, 0 });
    // The oval of the box 0..20 x 0..10: centre (10, 5), half axes 10 and 5.
    const ov = try s.node(188, 4);
    s.put(ov + 164, 1);
    s.put(ov + 172, 20);
    s.put(ov + 180, 10);
    var lat = std.ArrayList([3]f64).empty;
    for (0..32) |i| {
        const t = 2 * std.math.pi * @as(f64, @floatFromInt(i)) / 32;
        try lat.append(a, .{ 10 + 10 * @cos(t), 5 + 5 * @sin(t), 0 });
    }
    _ = try s.lattice(lat.items, .{ 0, 0, 3 });
    try s.end();
    var shell = std.ArrayList([3]f64).empty;
    for (lat.items) |p| try shell.appendSlice(a, &.{ p, add3(p, .{ 0, 0, 3 }) });
    var tree = try parseTree(std.testing.allocator, s.buf.items);
    defer testFreeTree(&tree);

    const got = try extrudeSab(a, s.buf.items, &tree, ex, 1, &.{shell.items});
    try std.testing.expect(got == .bodies);
    try std.testing.expect(got.bodies.off < 1e-9);
    const body = got.bodies.bodies[0];
    try std.testing.expectEqual(@as(usize, 6), body.faces.len);
    var sides: usize = 0;
    for (body.faces) |f| if (f.surface == .spline) {
        sides += 1;
        const sf = f.surface.spline.sf;
        try std.testing.expectEqual(@as(usize, 3), sf.n[0]);
        try std.testing.expectApproxEqAbs(std.math.sqrt1_2, sf.weights.?[2 * 1], 1e-12);
        const ku = sf.knots[0];
        for (0..17) |i| {
            const u = ku[0] + (ku[ku.len - 1] - ku[0]) * @as(f64, @floatFromInt(i)) / 16;
            const q = testSabSurfaceAt(sf, u, 0);
            try std.testing.expectApproxEqAbs(@as(f64, 1), (q[0] - 10) * (q[0] - 10) / 100 + (q[1] - 5) * (q[1] - 5) / 25, 1e-12);
        }
    };
    try std.testing.expectEqual(@as(usize, 4), sides);
}

test "extrudeSab: a circle gives one closed side face, one seam edge and two vertices at its top" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var s = TestStream{};
    defer s.deinit();
    const ex = try s.extrude(.{ 0, 0, 0 });
    // The oval of the box 0..10 x 0..10: centre (5, 5), radius 5.
    const ov = try s.node(188, 4);
    s.put(ov + 164, 1);
    s.put(ov + 172, 10);
    s.put(ov + 180, 10);
    var lat = std.ArrayList([3]f64).empty;
    for (0..32) |i| {
        const t = 2 * std.math.pi * @as(f64, @floatFromInt(i)) / 32;
        try lat.append(a, .{ 5 + 5 * @cos(t), 5 + 5 * @sin(t), 0 });
    }
    _ = try s.lattice(lat.items, .{ 0, 0, 3 });
    try s.end();
    var shell = std.ArrayList([3]f64).empty;
    for (lat.items) |p| try shell.appendSlice(a, &.{ p, add3(p, .{ 0, 0, 3 }) });
    var tree = try parseTree(std.testing.allocator, s.buf.items);
    defer testFreeTree(&tree);

    const got = try extrudeSab(a, s.buf.items, &tree, ex, 1, &.{shell.items});
    try std.testing.expect(got == .bodies);
    const body = got.bodies.bodies[0];
    try std.testing.expectEqual(@as(usize, 3), body.faces.len);
    try std.testing.expectEqual(@as(usize, 3), body.edges.len);
    try std.testing.expectEqual(@as(usize, 2), body.points.len);
    try std.testing.expectEqual(@as(usize, 6), body.coedges.len);
    for ([_][3]f64{ .{ 5, 10, 0 }, .{ 5, 10, 3 } }, body.points) |want, p| for (0..3) |i| try std.testing.expectApproxEqAbs(want[i], p[i], 1e-12);
    const sf = body.faces[0].surface.spline.sf;
    try std.testing.expect(sf.closed[0]);
    const ku = sf.knots[0];
    for (0..17) |i| {
        const u = ku[0] + (ku[ku.len - 1] - ku[0]) * @as(f64, @floatFromInt(i)) / 16;
        const q = testSabSurfaceAt(sf, u, 0);
        try std.testing.expectApproxEqAbs(@as(f64, 5), std.math.hypot(q[0] - 5, q[1] - 5), 1e-12);
    }
    // The seam edge is the vertical, and both its coedges are in the side loop.
    try std.testing.expectEqual(body.edges[0].v[0], body.edges[0].v[1]);
    try std.testing.expectEqual([2]usize{ 0, 1 }, body.edges[2].v);
    try std.testing.expectEqual(@as(?usize, 3), body.coedges[1].partner);
    try std.testing.expectEqual(@as(?usize, 1), body.coedges[3].partner);
}

test "csgDirectory: sections from entry 1, refused for a truncated head or stream, a stray entry 0, an outside or repeated section" {
    const a = std.testing.allocator;
    const pts = testF64s(6, .{ 0, 0, 0, 1, 2, 3 });
    const rec = [_]u8{ 2, 0, 0, 0, 0, 0 };
    var buf = std.ArrayList(u8).empty;
    defer buf.deinit(a);
    const ro = try testCsgNode(&buf, &.{ .{ 0, &pts }, .{ 13, &rec }, .{ 19, "xt" } });
    const d = try csgDirectory(buf.items, ro);
    try std.testing.expectEqual(ro + CsgDir.head, d.at[0].?);
    try std.testing.expectEqual(d.at[13].?, d.next(d.at[0].?));
    try std.testing.expectEqual(d.trailer, d.next(d.at[19].?));
    try std.testing.expect(d.at[18] == null);

    // The stream ends inside the node.
    try std.testing.expectError(error.PastStream, csgDirectory(buf.items[0 .. buf.items.len - 1], ro));
    // A node shorter than the 186-byte head.
    var short = try a.dupe(u8, buf.items);
    defer a.free(short);
    std.mem.writeInt(u32, short[0..4], CsgDir.head - 1, .little);
    try std.testing.expectError(error.ShortNode, csgDirectory(short, ro));
    // Entry 0 that misses the trailer.
    var stray = try a.dupe(u8, buf.items);
    defer a.free(stray);
    std.mem.writeInt(u32, stray[92..96], std.mem.readInt(u32, stray[92..96], .little) - 1, .little);
    try std.testing.expectError(error.EntryZero, csgDirectory(stray, ro));
    // A section past the trailer.
    var outside = try a.dupe(u8, buf.items);
    defer a.free(outside);
    std.mem.writeInt(u32, outside[92 + 6 * 3 ..][0..4], @intCast(buf.items.len), .little);
    try std.testing.expectError(error.SectionOutside, csgDirectory(outside, ro));
    // Section 13 twice.
    var twice = try a.dupe(u8, buf.items);
    defer a.free(twice);
    std.mem.writeInt(u16, twice[90 + 6 * 3 ..][0..2], 13, .little);
    try std.testing.expectError(error.SectionTwice, csgDirectory(twice, ro));
    // Entry 0 names a section count or 14, and is no section. Read as one, an id of 13 would
    // repeat section 13.
    var entry0 = try a.dupe(u8, buf.items);
    defer a.free(entry0);
    std.mem.writeInt(u16, entry0[90..92], 13, .little);
    try std.testing.expectEqual(d.at[13], (try csgDirectory(entry0, ro)).at[13]);
}

test "wireAgrees: a mirrored body inside the same box, a vertex off the wire, or another extent is refused" {
    // An L in the z = 0 plane. Mirrored in x it keeps its box and loses the vertex (0, 2, 0).
    var l = [_][3]f64{ .{ 0, 0, 0 }, .{ 2, 0, 0 }, .{ 2, 1, 0 }, .{ 1, 1, 0 }, .{ 1, 2, 0 }, .{ 0, 2, 0 } };
    var buf: [6 * 24]u8 = undefined;
    for (l, 0..) |p, i| for (p, 0..) |c, j| std.mem.writeInt(u64, buf[24 * i + 8 * j ..][0..8], @bitCast(c), .little);
    const shell = [_]CsgShell{.{ .v = &l, .fs = undefined }};
    try std.testing.expect(wireAgrees(&buf, &shell));
    var mirrored = l;
    for (&mirrored) |*p| p[0] = 2 - p[0];
    try std.testing.expect(!wireAgrees(&buf, &.{.{ .v = &mirrored, .fs = undefined }}));
    var near = l;
    near[5][2] += 9e-4;
    try std.testing.expect(wireAgrees(&buf, &.{.{ .v = &near, .fs = undefined }}));
    near[5][2] += 2e-4;
    try std.testing.expect(!wireAgrees(&buf, &.{.{ .v = &near, .fs = undefined }}));
    // Every vertex is on the wire, but the wire reaches x = 3.
    var wide: [7 * 24]u8 = undefined;
    @memcpy(wide[0 .. 6 * 24], &buf);
    for ([3]f64{ 3, 0, 0 }, 0..) |c, j| std.mem.writeInt(u64, wide[6 * 24 + 8 * j ..][0..8], @bitCast(c), .little);
    try std.testing.expect(!wireAgrees(&wide, &shell));
}

test "CsgDir.translation: zero without section 18, its value with it, refused when short, nonfinite or not closed by 1.0" {
    const a = std.testing.allocator;
    const pts = testF64s(3, .{ 1, 2, 3 });
    const Case = struct { sec: ?[]const u8, want: ?[3]f64 };
    const world = testF64s(4, .{ 2e6, -3e6, 5, 1 });
    const bad_w = testF64s(4, .{ 2e6, -3e6, 5, 0.5 });
    const nan = testF64s(4, .{ std.math.nan(f64), 0, 0, 1 });
    const cases = [_]Case{
        // A local result: its wireframe and XT vertices share the owner's parent frame.
        .{ .sec = null, .want = .{ 0, 0, 0 } },
        // A world result with coordinates beyond 1e6 mm.
        .{ .sec = &world, .want = .{ 2e6, -3e6, 5 } },
        .{ .sec = world[0..24], .want = null },
        .{ .sec = &bad_w, .want = null },
        .{ .sec = &nan, .want = null },
    };
    for (cases) |c| {
        var buf = std.ArrayList(u8).empty;
        defer buf.deinit(a);
        const ro = if (c.sec) |b|
            try testCsgNode(&buf, &.{ .{ 0, &pts }, .{ 18, b }, .{ 19, "xt" } })
        else
            try testCsgNode(&buf, &.{ .{ 0, &pts }, .{ 19, "xt" } });
        const d = try csgDirectory(buf.items, ro);
        if (c.want) |w| {
            try std.testing.expectEqualSlices(f64, &w, &(try d.translation(buf.items)));
        } else try std.testing.expect(std.meta.isError(d.translation(buf.items)));
    }
}

test "xtEdgeCount: EDGE nodes after an ELLIPSE with its sense field" {
    const a = std.testing.allocator;
    for ([_]usize{ 0, 1, 3 }) |n| for ([_]bool{ false, true }) |el| {
        var buf = std.ArrayList(u8).empty;
        defer buf.deinit(a);
        try testXt(&buf, n, el);
        try std.testing.expectEqual(@as(?usize, n), try xtEdgeCount(a, buf.items));
    };
    try std.testing.expectEqual(@as(?usize, null), try xtEdgeCount(a, "PS\x00\x00"));
}

test "Xt.parse: the helical forms 163 and 184 in the base layout, and the node type of a body it refuses" {
    const a = std.testing.allocator;
    const head = "PS\x00\x00" ++ "\x00\x01x" ++ "\x00\x00\x00\x0dSCH_1_2_13006" ++ "\x00\xb8" ++ "\x00\x00\x00\x00";
    const be = struct {
        fn f(comptime r: f64) [8]u8 {
            return @bitCast(std.mem.nativeToBig(u64, @bitCast(r)));
        }
        fn v(comptime x: f64, comptime y: f64, comptime z: f64) [24]u8 {
            return f(x) ++ f(y) ++ f(z);
        }
    };
    // A coil about +y: axis point, axis, hand, turns 0..8, pitch 0.9e-3, the XT null real,
    // tolerance. The 184 form adds a point on the helix at radius 1e-3.
    const s163 = "\x00\xa3\xff" ++ "\x00\x02" ++ be.v(0, 2e-4, 0) ++ be.v(0, 1, 0) ++ "+" ++ be.f(0) ++ be.f(8) ++ be.f(0.9e-3) ++ be.f(-3.14158e13) ++ be.f(1e-5);
    const s184 = "\x00\xb8\xff" ++ "\x00\x03" ++ be.v(0, 2e-4, 0) ++ be.v(0, 1, 0) ++ be.v(1e-3, 2e-4, 0) ++ "+" ++ be.f(0) ++ be.f(8) ++ be.f(0.9e-3) ++ be.f(1e-5);
    const edge = "\x00\x10\xff" ++ "\x00\x04" ++ "\x00\x00\x00\x00" ++ "\x00\x01" ++ be.f(1e-5) ++ "\x00\x01" ** 7;
    const end = "\x00\x01\x00\x01";
    // Read with their layouts, the EDGE after them is the next node.
    try std.testing.expectEqual(@as(?usize, 1), try xtEdgeCount(a, head ++ s163 ++ s184 ++ edge ++ end));
    var arena = std.heap.ArenaAllocator.init(a);
    defer arena.deinit();
    const x = try Xt.parse(arena.allocator(), head ++ s163 ++ s184 ++ edge ++ end);
    // The index word 2 codes node 1 (`ptr` reads r - 1).
    const n = x.get(1, 163).?;
    try std.testing.expectEqual(@as(f64, 0.9e-3), @as(f64, @bitCast(std.mem.readInt(u64, x.b[try x.fieldAt(n, 5)..][0..8], .big))));
    // A type with no base layout, written with the base flag, is refused at its flag with
    // XtBad. Read as a described type, the 0xFF after the flag would be a name 255 bytes long,
    // past the end of the stream: XtTruncated.
    var last: ?u16 = null;
    const unknown = "\x01\x2c\xff" ++ "\xff" ++ "\x00\x05";
    try std.testing.expectError(error.XtBad, Xt.parseNoting(arena.allocator(), head ++ s163 ++ unknown, &last));
    try std.testing.expectEqual(@as(?u16, 300), last);
}

test "readWireSections: sections 13 then 14 in order, scaled, and refused for a bad point or record" {
    const a = std.testing.allocator;
    {
        var buf = std.ArrayList(u8).empty;
        defer buf.deinit(a);
        const ro = try testWireNode(&buf, test_wire);
        var why: WireDecline = undefined;
        var w = (try readWireSections(a, buf.items, ro, 10, &why)).?;
        defer w.deinit(a);
        try std.testing.expectEqual(@as(usize, 7), w.pts.len);
        try std.testing.expectEqual(@as(usize, 2), w.edges);
        try std.testing.expectEqual(@as(usize, 3), w.lines.len);
        try std.testing.expectEqual(WireLine{ .first = 4, .n = 3 }, w.lines[2]);
        try std.testing.expectEqualSlices(f64, &.{ 100, 200, -50 }, &w.pts[3]);
    }
    const nan = std.math.nan(f64);
    const Case = struct { wire: TestWire, why: WireDecline };
    const cases = [_]Case{
        .{ .wire = .{ .pts = &.{ .{ 0, 0, 0 }, .{ nan, 0, 0 } }, .s13 = &.{.{ 2, 0 }} }, .why = .nonfinite },
        .{ .wire = .{ .pts = &.{ .{ 0, 0, 0 }, .{ 1, 0, 0 }, .{ 2, 0, 0 } }, .s13 = &.{.{ 2, 0 }}, .cut = 8 }, .why = .bad_points },
        .{ .wire = .{ .pts = &.{ .{ 0, 0, 0 }, .{ 1, 0, 0 } }, .s13 = &.{.{ 3, 0 }} }, .why = .bad_record },
        .{ .wire = .{ .pts = &.{ .{ 0, 0, 0 }, .{ 1, 0, 0 } }, .s13 = &.{ .{ 1, 0 }, .{ 1, 1 } } }, .why = .bad_record },
    };
    for (cases, 0..) |c, i| {
        var buf = std.ArrayList(u8).empty;
        defer buf.deinit(a);
        const ro = try testWireNode(&buf, c.wire);
        var why: WireDecline = .no_result;
        const got = try readWireSections(a, buf.items, ro, 1, &why);
        std.testing.expect(got == null) catch |err| {
            std.debug.print("case {d}\n", .{i});
            return err;
        };
        try std.testing.expectEqual(c.why, why);
    }
}

test "readWireSections: accepted Python shared and unreferenced point records" {
    const a = std.testing.allocator;
    const cases = [_]TestWire{
        .{ .pts = &.{ .{ 0, 0, 0 }, .{ 10, 0, 0 }, .{ 10, 20, 0 }, .{ 0, 20, 0 } }, .s13 = &.{ .{ 2, 0 }, .{ 2, 1 }, .{ 2, 2 } } },
        .{ .pts = &.{ .{ 0, 0, 0 }, .{ 1, 0, 0 }, .{ 2, 0, 0 } }, .s13 = &.{.{ 2, 1 }} },
        .{ .pts = &.{ .{ 0, 0, 0 }, .{ 1, 0, 0 }, .{ 2, 0, 0 } }, .s13 = &.{.{ 2, 0 }} },
        .{ .pts = test_wire.pts, .s13 = test_wire.s13, .s14 = &.{.{ 2, 4 }} },
        .{ .pts = &.{ .{ 0, 0, 0 }, .{ 1, 0, 0 }, .{ 2, 0, 0 }, .{ 3, 0, 0 }, .{ 4, 0, 0 } }, .s13 = &.{ .{ 2, 1 }, .{ 3, 2 } } },
    };
    for (cases) |c| {
        var buf = std.ArrayList(u8).empty;
        defer buf.deinit(a);
        const ro = try testWireNode(&buf, c);
        var why: WireDecline = .no_result;
        var wire = (try readWireSections(a, buf.items, ro, 1, &why)).?;
        defer wire.deinit(a);
        try std.testing.expectEqual(c.pts.len, wire.pts.len);
        for (c.pts, wire.pts) |want, got| try std.testing.expectEqualSlices(f64, &want, &got);
        try std.testing.expectEqual(c.s13.len, wire.edges);
        try std.testing.expectEqual(c.s13.len + c.s14.len, wire.lines.len);
        for (c.s13, 0..) |rec, i| try std.testing.expectEqual(WireLine{ .first = rec[1], .n = @intCast(rec[0]) }, wire.lines[i]);
        for (c.s14, 0..) |rec, i| try std.testing.expectEqual(WireLine{ .first = rec[1], .n = @intCast(rec[0]) }, wire.lines[c.s13.len + i]);
    }
}

test "readWireSections: optional translation metadata is validated without moving cached points" {
    const a = std.testing.allocator;
    for ([_]?[4]f64{ null, .{ 5e9, 1e10, -3, 1 } }) |translation| {
        var buf = std.ArrayList(u8).empty;
        defer buf.deinit(a);
        var fixture = test_wire;
        fixture.t = translation;
        const ro = try testWireNode(&buf, fixture);
        var why: WireDecline = .no_result;
        var wire = (try readWireSections(a, buf.items, ro, 1, &why)).?;
        defer wire.deinit(a);
        const want: [3]f64 = if (translation) |t| .{ t[0], t[1], t[2] } else .{ 0, 0, 0 };
        try std.testing.expectEqualSlices(f64, &want, &wire.t);
        for (test_wire.pts, wire.pts) |point, got| try std.testing.expectEqualSlices(f64, &point, &got);
    }
    for ([_][4]f64{ .{ 5e9, 1e10, -3, 2 }, .{ std.math.nan(f64), 0, 0, 1 }, .{ 0, std.math.inf(f64), 0, 1 } }) |translation| {
        var buf = std.ArrayList(u8).empty;
        defer buf.deinit(a);
        var fixture = test_wire;
        fixture.t = translation;
        const ro = try testWireNode(&buf, fixture);
        var why: WireDecline = .no_result;
        try std.testing.expect((try readWireSections(a, buf.items, ro, 1, &why)) == null);
        try std.testing.expectEqual(WireDecline.translation_value, why);
    }
}

test "readCsgWire: the first td114 child, checked against its XT edge count" {
    const a = std.testing.allocator;
    const other = TestWire{ .pts = &.{ .{ 5, 5, 5 }, .{ 6, 6, 6 } }, .s13 = &.{.{ 2, 0 }} };
    for ([_]?usize{ null, 3 }) |xt_edges| {
        var s = TestStream{};
        defer s.deinit();
        const owner = try s.node(300, csg_tree_node);
        var first = test_wire;
        first.xt_edges = xt_edges;
        _ = try testWireNode(&s.buf, first);
        _ = try testWireNode(&s.buf, other);
        try s.end();
        var tree = try parseTree(a, s.buf.items);
        defer testFreeTree(&tree);
        var why: WireDecline = .no_result;
        var got = try readCsgWire(a, s.buf.items, &tree, owner, 1, &why);
        if (xt_edges == null) {
            defer got.?.deinit(a);
            try std.testing.expectEqual(@as(usize, 7), got.?.pts.len);
        } else {
            try std.testing.expect(got == null);
            try std.testing.expectEqual(WireDecline.edge_count, why);
        }
    }
}

test "hatchOutline: a measured solid coloured circle writes its fill and rejects an unfilled or partial arc" {
    var stream: [384]u8 = undefined;
    testArcNode(&stream, 210, .{ 3, 14 }, .{ 3, 14 }, .{ 3, 4 }, -90, 360);
    std.mem.writeInt(u16, stream[0x20..][0..2], 7, .little);
    std.mem.writeInt(i32, stream[0x50..][0..4], 2, .little);
    std.mem.writeInt(u16, stream[0x58..][0..2], 285, .little);
    std.mem.writeInt(u16, stream[0x5a..][0..2], 285, .little);
    std.mem.writeInt(i32, stream[0x64..][0..4], 1, .little);
    var classes = std.AutoHashMap(u16, usize).init(std.testing.allocator);
    defer classes.deinit();
    try classes.put(7, 256);
    const e = Edge{ .owner = 0, .off = 0, .td = 6, .size = 210 };
    var points: [65]Pt = undefined;
    for ([_]f64{ 1, 0.001 }) |k| {
        const h = hatchOutline(&stream, e, k, &classes, &points).?;
        try std.testing.expectEqual(@as(usize, 65), h.q.len);
        try std.testing.expectEqual(@as(u24, 0xA66C37), h.colour.?.rgb);
        try std.testing.expectEqual(h.q[0], h.q[64]);
        for (h.q) |p| try std.testing.expectApproxEqAbs(10 * k, std.math.hypot(p.x - 4 * k, p.y - 3 * k), 1e-12);
    }
    const pen = nodePen(&stream, e, &classes).?;
    try std.testing.expectEqual(@as(?u24, 0xA66C37), pen.rgb);
    var body = std.Io.Writer.Allocating.init(std.testing.allocator);
    defer body.deinit();
    var gen = HandleGen{};
    var bbox = [4]f64{ std.math.inf(f64), std.math.inf(f64), -std.math.inf(f64), -std.math.inf(f64) };
    var masked: usize = 0;
    var hatched: usize = 0;
    var declined: usize = 0;
    try std.testing.expectEqual(@as(usize, 1), try emitModelFills(&body.writer, &stream, e, 1, &classes, "test", &points, &bbox, &gen, &masked, &hatched, &declined, null, null, .{ .v = 0 }));
    try std.testing.expectEqual(@as(usize, 1), hatched);
    try std.testing.expectEqual(@as(usize, 0), masked);
    try std.testing.expectEqual(@as(usize, 0), declined);
    try std.testing.expect(std.mem.indexOf(u8, body.written(), "0\nHATCH\n") != null);
    var rgb_text: [32]u8 = undefined;
    const rgb_group = try std.fmt.bufPrint(&rgb_text, "420\n{d}\n", .{@as(u24, 0xA66C37)});
    try std.testing.expect(std.mem.indexOf(u8, body.written(), rgb_group) != null);
    try std.testing.expectApproxEqAbs(@as(f64, -6), bbox[0], 1e-12);
    try std.testing.expectApproxEqAbs(@as(f64, -7), bbox[1], 1e-12);
    try std.testing.expectApproxEqAbs(@as(f64, 14), bbox[2], 1e-12);
    try std.testing.expectApproxEqAbs(@as(f64, 13), bbox[3], 1e-12);
    try std.testing.expect(hatchOutline(&stream, e, 1, &classes, points[0..64]) == null);
    std.mem.writeInt(i32, stream[0x64..][0..4], 0, .little);
    try std.testing.expect(hatchOutline(&stream, e, 1, &classes, &points) == null);
    std.mem.writeInt(i32, stream[0x64..][0..4], 1, .little);
    std.mem.writeInt(u64, stream[200..][0..8], @bitCast(@as(f64, 90)), .little);
    try std.testing.expect(hatchOutline(&stream, e, 1, &classes, &points) == null);
    std.mem.writeInt(u64, stream[200..][0..8], @bitCast(@as(f64, 360)), .little);
    std.mem.writeInt(u16, stream[0x58..][0..2], mask_fill, .little);
    try std.testing.expect(hatchOutline(&stream, e, 1, &classes, &points) == null);
}

test "hatchOutline: an open polygon is filled as if closed" {
    var stream = [_]u8{0} ** 384;
    std.mem.writeInt(u16, stream[0x20..][0..2], 7, .little);
    std.mem.writeInt(i32, stream[0x50..][0..4], 2, .little);
    std.mem.writeInt(u16, stream[0x58..][0..2], 285, .little);
    std.mem.writeInt(i32, stream[0x64..][0..4], 1, .little);
    for ([_][2]f64{ .{ 0, 0 }, .{ 4, 0 }, .{ 4, 3 } }, 0..) |v, i| {
        std.mem.writeInt(u64, stream[144 + 16 * i ..][0..8], @bitCast(v[1]), .little);
        std.mem.writeInt(u64, stream[152 + 16 * i ..][0..8], @bitCast(v[0]), .little);
    }
    var classes = std.AutoHashMap(u16, usize).init(std.testing.allocator);
    defer classes.deinit();
    try classes.put(7, 256);
    const e = Edge{ .owner = 0, .off = 0, .td = 5, .size = 192 };
    var points: [8]Pt = undefined;
    for ([_]u8{ 0, 1 }) |closed| {
        stream[141] = closed;
        const h = hatchOutline(&stream, e, 1, &classes, &points).?;
        try std.testing.expectEqual(@as(u24, 0xA66C37), h.colour.?.rgb);
        try std.testing.expectEqualSlices(Pt, &.{ .{ .x = 0, .y = 0 }, .{ .x = 4, .y = 0 }, .{ .x = 4, .y = 3 }, .{ .x = 0, .y = 0 } }, h.q);
    }
}

test "maskOutline: a white td21 is masked in model space, and a td13 in model space and in a block" {
    var s = TestStream{};
    defer s.deinit();
    _ = try s.node(128, 31);
    var classes = std.AutoHashMap(u16, usize).init(std.testing.allocator);
    defer classes.deinit();
    try classes.put(0, 0);
    const off = try testFilledPolygon(&s, 21, test_plate, mask_fill, 0, 0);
    const pl = Edge{ .owner = 0, .off = off, .td = 21, .size = std.mem.readInt(u32, s.buf.items[off..][0..4], .little) };
    const rb = try s.node(unsup_nodes.rbox_size, unsup_nodes.rbox_type);
    for ([_]struct { usize, f64 }{
        .{ 104, 20 }, .{ 112, -50 }, .{ 120, -20 }, .{ 128, 50 }, .{ 140, -20 }, .{ 148, -50 },
        .{ 156, 0 },  .{ 164, 1 },   .{ 172, 100 }, .{ 180, 40 }, .{ 188, 10 },  .{ 196, 30 },
    }) |f| s.put(rb + f[0], f[1]);
    std.mem.writeInt(i32, s.buf.items[rb + 0x50 ..][0..4], 2, .little);
    std.mem.writeInt(u16, s.buf.items[rb + 0x58 ..][0..2], mask_fill, .little);
    std.mem.writeInt(i32, s.buf.items[rb + 0x64 ..][0..4], 1, .little);
    const rr = Edge{ .owner = 0, .off = rb, .td = unsup_nodes.rbox_type, .size = unsup_nodes.rbox_size };
    var q: [4 * (circle_chords + 1) + 1]Pt = undefined;
    try std.testing.expect(maskOutline(s.buf.items, pl, 1, &classes, null, &q) != null);
    try std.testing.expectEqual(@as(usize, 261), maskOutline(s.buf.items, rr, 1, &classes, null, &q).?.len);
}

test "openCornerOutline: an open corner polyline closes back to its first vertex, without a repeated end" {
    const corners = [_][2]f64{ .{ 0, 203.2 }, .{ 914.4, 203.2 }, .{ 914.4, -203.2 }, .{ 0, -203.2 }, .{ 0, 203.2 } };
    var q: [16]Pt = undefined;
    // 4 open vertices, and 5 whose last repeats the first, as plugin.combined.11's duct.
    for ([_]usize{ 4, 5 }) |n| {
        var pl = [_]u8{0} ** (144 + 36 * corners.len);
        for (corners[0..n], 0..) |c, i| {
            const base = 144 + 36 * i;
            std.mem.writeInt(u64, pl[base..][0..8], @bitCast(c[1]), .little);
            std.mem.writeInt(u64, pl[base + 8 ..][0..8], @bitCast(c[0]), .little);
            if (i % 2 == 0 and i + 1 < n) pl[base + 16] = 0x80;
            pl[base + 17] = vt_corner;
        }
        const e = Edge{ .owner = 0, .off = 0, .td = 21, .size = 144 + 36 * n };
        try std.testing.expect(fillOutline(&pl, e, 1, &q) == null);
        const o = openCornerOutline(&pl, e, 1, &q).?;
        try std.testing.expectEqual(@as(usize, 5), o.len);
        for (0..4) |i| {
            try std.testing.expectEqual(corners[i][0], o[i].x);
            try std.testing.expectEqual(corners[i][1], o[i].y);
        }
        try std.testing.expectEqual(o[0], o[4]);
        // Closed, it is `fillOutline`'s.
        pl[144 + 36 * (n - 1) + 16] = 0x80;
        try std.testing.expect(openCornerOutline(&pl, e, 1, &q) == null);
    }
}

test "maskOutline: an open white corner polyline is masked" {
    var s = TestStream{};
    defer s.deinit();
    _ = try s.node(128, 31);
    var classes = std.AutoHashMap(u16, usize).init(std.testing.allocator);
    defer classes.deinit();
    try classes.put(0, 0);
    const off = try testFilledPolygon(&s, 21, test_plate, mask_fill, 0, 0);
    s.buf.items[off + 144 + 36 * 3 + 16] = 0;
    const pl = Edge{ .owner = 0, .off = off, .td = 21, .size = std.mem.readInt(u32, s.buf.items[off..][0..4], .little) };
    var q: [16]Pt = undefined;
    try std.testing.expectEqual(@as(usize, 5), maskOutline(s.buf.items, pl, 1, &classes, null, &q).?.len);
}

test "curveOutline: a radius vertex between two corners is its arc, in pieces of at most 90 degrees of 7 inner points" {
    // Closed: corner (0, 0), corner (10, 0), radius vertex on the circle of centre (10, 10) and
    // radius 10 at -45 degrees, corner (20, 10), corner (0, 10): a quarter arc.
    const h = 10.0 * @sqrt(0.5);
    const quarter = [_]struct { f64, f64, u8 }{ .{ 0, 0, vt_corner }, .{ 10, 0, vt_corner }, .{ 10 + h, 10 - h, vt_radius }, .{ 20, 10, vt_corner }, .{ 0, 10, vt_corner } };
    // Closed: corner (0, 0), corner (10, 0), radius vertex (15, 5), corner (10, 10): a half circle.
    const half = [_]struct { f64, f64, u8 }{ .{ 0, 0, vt_corner }, .{ 10, 0, vt_corner }, .{ 15, 5, vt_radius }, .{ 10, 10, vt_corner } };
    var q: [256]Pt = undefined;
    inline for (.{ quarter, half }, .{ 2 + 7 + 2 + 1, 2 + 14 + 1 + 1 }) |verts, want| {
        var pl = [_]u8{0} ** (144 + 36 * verts.len);
        for (verts, 0..) |v, i| {
            const base = 144 + 36 * i;
            std.mem.writeInt(u64, pl[base..][0..8], @bitCast(v[1]), .little);
            std.mem.writeInt(u64, pl[base + 8 ..][0..8], @bitCast(v[0]), .little);
            pl[base + 16] = 0x80;
            pl[base + 17] = v[2];
        }
        const e = Edge{ .owner = 0, .off = 0, .td = 21, .size = pl.len };
        const o = curveOutline(&pl, e, 1, &q).?;
        try std.testing.expectEqual(@as(usize, want), o.len);
        try std.testing.expectEqual(o[0], o[o.len - 1]);
        if (verts.len == 5) {
            // Inner point 4 of 7 is the arc's middle: the radius vertex.
            try std.testing.expectApproxEqAbs(10 + h, o[2 + 3].x, 1e-9);
            try std.testing.expectApproxEqAbs(10 - h, o[2 + 3].y, 1e-9);
            try std.testing.expectApproxEqAbs(@as(f64, 20), o[2 + 7].x, 1e-9);
        } else {
            // Two pieces of 90 degrees; the piece end (15, 5) is not written, its neighbours are.
            const t = std.math.pi / 16.0;
            try std.testing.expectApproxEqAbs(10 + 5 * @cos(-std.math.pi / 2.0 + 7 * t), o[2 + 6].x, 1e-9);
            try std.testing.expectApproxEqAbs(10 + 5 * @cos(-std.math.pi / 2.0 + 9 * t), o[2 + 7].x, 1e-9);
            for (o) |p| try std.testing.expect(!(@abs(p.x - 15) < 1e-9 and @abs(p.y - 5) < 1e-9));
        }
        // A radius vertex next to another radius vertex has no corner on that side.
        pl[144 + 36 * 1 + 17] = vt_radius;
        try std.testing.expect(curveOutline(&pl, e, 1, &q) == null);
    }
}

test "curveOutline: planar.polyline.asym and planar.arc.true as their reference clips" {
    // corner, arc of radius 7.5, bezier, corner, corner; open.
    const verts = [_]struct { f64, f64, u8, f64 }{
        .{ 5.5, 3.25, vt_corner, 0 },   .{ 44, 9.75, vt_arc, 7.5 },  .{ 38.25, 31, vt_bezier, 0 },
        .{ 12.75, 24.5, vt_corner, 0 }, .{ -2.5, 14, vt_corner, 0 },
    };
    var pl = [_]u8{0} ** (144 + 36 * verts.len);
    for (verts, 0..) |v, i| {
        const base = 144 + 36 * i;
        std.mem.writeInt(u64, pl[base..][0..8], @bitCast(v[1]), .little);
        std.mem.writeInt(u64, pl[base + 8 ..][0..8], @bitCast(v[0]), .little);
        if (i + 1 < verts.len) pl[base + 16] = 0x80;
        pl[base + 17] = v[2];
        std.mem.writeInt(u64, pl[base + 20 ..][0..8], @bitCast(v[3]), .little);
    }
    var q: [128]Pt = undefined;
    const o = curveOutline(&pl, .{ .owner = 0, .off = 0, .td = 21, .size = pl.len }, 1, &q).?;
    try std.testing.expectEqual(@as(usize, 20), o.len);
    for ([_]struct { usize, f64, f64 }{
        .{ 1, 35.850073, 8.374038 },   .{ 5, 40.917218, 11.724406 },  .{ 9, 41.841154, 17.728343 },
        .{ 10, 40.052734, 22.763672 }, .{ 16, 18.771484, 25.857422 }, .{ 17, 12.75, 24.5 },
        .{ 18, -2.5, 14 },
    }) |c| {
        try std.testing.expectApproxEqAbs(c[1], o[c[0]].x, 1e-6);
        try std.testing.expectApproxEqAbs(c[2], o[c[0]].y, 1e-6);
    }

    // Centre (31.25, 18.5), radius 12.75, counter-clockwise from 17.5 to 250.75 degrees.
    var arc = [_]u8{0} ** 210;
    const deg = std.math.degreesToRadians;
    for ([_]struct { usize, f64 }{
        .{ 144, 18.5 + 12.75 * @sin(deg(17.5)) },   .{ 152, 31.25 + 12.75 * @cos(deg(17.5)) },
        .{ 160, 18.5 + 12.75 * @sin(deg(250.75)) }, .{ 168, 31.25 + 12.75 * @cos(deg(250.75)) },
        .{ 176, 18.5 },                             .{ 184, 31.25 },
        .{ 192, -160.75 },                          .{ 200, 233.25 },
    }) |f| std.mem.writeInt(u64, arc[f[0]..][0..8], @bitCast(f[1]), .little);
    const w = curveOutline(&arc, .{ .owner = 0, .off = 0, .td = 6, .size = arc.len }, 1, &q).?;
    try std.testing.expectEqual(@as(usize, 67), w.len);
    for ([_]struct { usize, f64, f64 }{ .{ 0, 27.046444, 6.462865 }, .{ 64, 43.409891, 22.333999 }, .{ 65, 31.25, 18.5 } }) |c| {
        try std.testing.expectApproxEqAbs(c[1], w[c[0]].x, 1e-6);
        try std.testing.expectApproxEqAbs(c[2], w[c[0]].y, 1e-6);
    }
}

test "fill patterns 1 and 2: a black fill hatches a polygon, makes a box a SOLID and masks nothing" {
    var s = TestStream{};
    defer s.deinit();
    _ = try s.node(128, 31);
    var classes = std.AutoHashMap(u16, usize).init(std.testing.allocator);
    defer classes.deinit();
    try classes.put(0, 0);
    // As plugin.combined.11's "N": background 0x0100 (white), foreground 0x0101 (black).
    const poly = try testFilledPolygon(&s, 5, test_plate, mask_fill, 0, 0);
    const box = try s.node(188, 3);
    for ([_]struct { usize, f64 }{ .{ 156, 0 }, .{ 164, 1 }, .{ 172, 40 }, .{ 180, 360 } }) |f| s.put(box + f[0], f[1]);
    std.mem.writeInt(i32, s.buf.items[box + 0x50 ..][0..4], 2, .little);
    std.mem.writeInt(u16, s.buf.items[box + 0x58 ..][0..2], mask_fill, .little);
    for ([_]usize{ poly, box }) |off| {
        std.mem.writeInt(u16, s.buf.items[off + 0x56 ..][0..2], solid_fill, .little);
        std.mem.writeInt(i32, s.buf.items[off + 0x64 ..][0..4], 2, .little);
    }
    const pe = Edge{ .owner = 0, .off = poly, .td = 5, .size = std.mem.readInt(u32, s.buf.items[poly..][0..4], .little) };
    const be = Edge{ .owner = 0, .off = box, .td = 3, .size = 188 };
    var q: [16]Pt = undefined;
    const h = hatchOutline(s.buf.items, pe, 1, &classes, &q).?;
    try std.testing.expectEqual(@as(usize, 5), h.q.len);
    try std.testing.expectEqual(@as(u8, 7), h.colour.?.aci);
    try std.testing.expect(maskOutline(s.buf.items, pe, 1, &classes, null, &q) == null);
    var corners: [4]Pt = undefined;
    try std.testing.expect(foregroundBox(s.buf.items, be, 1, &corners));
    try std.testing.expect(hatchOutline(s.buf.items, be, 1, &classes, &q) == null);
    // Pattern 1 fills in the background colour: the polygon is a white mask, the box no SOLID.
    for ([_]usize{ poly, box }) |off| std.mem.writeInt(i32, s.buf.items[off + 0x64 ..][0..4], 1, .little);
    try std.testing.expect(maskOutline(s.buf.items, pe, 1, &classes, null, &q) != null);
    try std.testing.expect(!foregroundBox(s.buf.items, be, 1, &corners));
    // A black background of pattern 1, as the title-block box of a sheet: a SOLID and a black fill.
    for ([_]usize{ poly, box }) |off| std.mem.writeInt(u16, s.buf.items[off + 0x58 ..][0..2], solid_fill, .little);
    try std.testing.expect(foregroundBox(s.buf.items, be, 1, &corners));
    const hb = hatchOutline(s.buf.items, pe, 1, &classes, &q);
    try std.testing.expect(hb != null and hb.?.colour != null and hb.?.colour.?.aci == 7);
    try std.testing.expect(maskOutline(s.buf.items, pe, 1, &classes, null, &q) == null);
    // A class pattern (flag 0x80) or any pattern but 1 leaves +0x58 out.
    std.mem.writeInt(u16, s.buf.items[box + 0x24 ..][0..2], 0x80, .little);
    try std.testing.expect(!blackForeground(s.buf.items, be));
    std.mem.writeInt(u16, s.buf.items[box + 0x24 ..][0..2], 0, .little);
    for ([_]i32{ 0, 3 }) |pat| {
        std.mem.writeInt(i32, s.buf.items[box + 0x64 ..][0..4], pat, .little);
        try std.testing.expect(!blackForeground(s.buf.items, be));
    }
    std.mem.writeInt(i32, s.buf.items[box + 0x64 ..][0..4], 1, .little);
    try std.testing.expect(blackForeground(s.buf.items, be));
    for ([_]usize{ poly, box }) |off| std.mem.writeInt(u16, s.buf.items[off + 0x58 ..][0..2], mask_fill, .little);
    // Flag 0x40 takes the colour from the class, which is not measured for pattern 2.
    std.mem.writeInt(i32, s.buf.items[box + 0x64 ..][0..4], 2, .little);
    std.mem.writeInt(u16, s.buf.items[box + 0x24 ..][0..2], 0x40, .little);
    try std.testing.expect(foregroundFill(s.buf.items, be) == null);
}

test "emitPieHatch: plugin.combined.12's quarter pie, as its reference HATCH" {
    var out: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer out.deinit();
    var gen = HandleGen{};
    try emitPieHatch(&out.writer, "0", .{ .cx = -6.35, .cy = 0, .r = 158.75, .start = 90, .end = 180, .full = false }, 0, black_fill, &gen, 0x1f);
    const t = out.written();
    try std.testing.expect(std.mem.indexOf(u8, t, "\n93\n3\n72\n2\n10\n-6.350000000\n20\n0.000000000\n40\n158.750000000\n50\n90.000000000\n51\n180.000000000\n73\n1\n") != null);
    // The arc's end, then the centre, then its start.
    try std.testing.expect(std.mem.indexOf(u8, t, "\n72\n1\n10\n-165.100000000\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, t, "\n11\n-6.350000000\n21\n158.750000000\n97\n0\n") != null);
    // An arc ending at 0 degrees writes 360.
    out.clearRetainingCapacity();
    try emitPieHatch(&out.writer, "0", .{ .cx = -6.35, .cy = 0, .r = 158.75, .start = 270, .end = 0, .full = false }, 0, black_fill, &gen, 0x1f);
    try std.testing.expect(std.mem.indexOf(u8, out.written(), "\n50\n270.000000000\n51\n360.000000000\n") != null);
}

test "maskOutline: a white box with fill pattern 0 gets no mask" {
    var s = TestStream{};
    defer s.deinit();
    _ = try s.node(128, 31);
    var classes = std.AutoHashMap(u16, usize).init(std.testing.allocator);
    defer classes.deinit();
    try classes.put(0, 0);
    const off = try testFilledPolygon(&s, 5, test_plate, mask_fill, 0, 0);
    const e = Edge{ .owner = 0, .off = off, .td = 5, .size = std.mem.readInt(u32, s.buf.items[off..][0..4], .little) };
    var q: [8]Pt = undefined;
    try std.testing.expect(maskOutline(s.buf.items, e, 1, &classes, null, &q) != null);
    std.mem.writeInt(i32, s.buf.items[off + 0x64 ..][0..4], 0, .little);
    try std.testing.expect(maskOutline(s.buf.items, e, 1, &classes, null, &q) == null);
    // A dashed box: flag 0x80 takes line style -989 and fill pattern 0 from its class.
    std.mem.writeInt(i32, s.buf.items[off + 0x64 ..][0..4], 1, .little);
    std.mem.writeInt(u16, s.buf.items[off + 0x24 ..][0..2], 0x80, .little);
    std.mem.writeInt(i32, s.buf.items[90..94], -989, .little);
    std.mem.writeInt(i32, s.buf.items[96..100], 1, .little);
    try std.testing.expect(maskOutline(s.buf.items, e, 1, &classes, null, &q) != null);
    std.mem.writeInt(i32, s.buf.items[96..100], 0, .little);
    try std.testing.expect(maskOutline(s.buf.items, e, 1, &classes, null, &q) == null);
}

test "maskOutline: a white polygon whose line style 2 comes from its class through flag 0x80 is masked with own line style 0" {
    var s = TestStream{};
    defer s.deinit();
    _ = try s.node(128, 31);
    var classes = std.AutoHashMap(u16, usize).init(std.testing.allocator);
    defer classes.deinit();
    try classes.put(0, 0);
    const off = try testFilledPolygon(&s, 5, test_plate, mask_fill, 0, 0);
    const e = Edge{ .owner = 0, .off = off, .td = 5, .size = std.mem.readInt(u32, s.buf.items[off..][0..4], .little) };
    var q: [8]Pt = undefined;
    // As the white floor polygons of a real plan: own line style 0, flag 0x80, class line
    // style 2 and class fill pattern 1. Its Vectorworks export masks each one.
    std.mem.writeInt(i32, s.buf.items[off + 0x50 ..][0..4], 0, .little);
    std.mem.writeInt(u16, s.buf.items[off + 0x24 ..][0..2], 0x80, .little);
    std.mem.writeInt(i32, s.buf.items[90..94], 2, .little);
    std.mem.writeInt(i32, s.buf.items[96..100], 1, .little);
    try std.testing.expectEqual(@as(usize, 5), maskOutline(s.buf.items, e, 1, &classes, null, &q).?.len);
    // A class line style 0 draws no line, and the class fill alone is not masked.
    std.mem.writeInt(i32, s.buf.items[90..94], 0, .little);
    try std.testing.expect(maskOutline(s.buf.items, e, 1, &classes, null, &q) == null);
}

test "a white fill of a bitmap pattern is a white HATCH, not a WIPEOUT" {
    var s = TestStream{};
    defer s.deinit();
    _ = try s.node(128, 31);
    var classes = std.AutoHashMap(u16, usize).init(std.testing.allocator);
    defer classes.deinit();
    try classes.put(0, 0);
    const off = try testFilledPolygon(&s, 5, test_plate, mask_fill, 0, 0);
    const e = Edge{ .owner = 0, .off = off, .td = 5, .size = std.mem.readInt(u32, s.buf.items[off..][0..4], .little) };
    var q: [8]Pt = undefined;
    // Flag 0x80 takes line style 2 and the fill pattern from the class. Pattern 1 is masked.
    std.mem.writeInt(u16, s.buf.items[off + 0x24 ..][0..2], 0x80, .little);
    std.mem.writeInt(i32, s.buf.items[90..94], 2, .little);
    std.mem.writeInt(i32, s.buf.items[96..100], 1, .little);
    try std.testing.expect(maskOutline(s.buf.items, e, 1, &classes, null, &q) != null);
    try std.testing.expect(hatchOutline(s.buf.items, e, 1, &classes, &q) == null);
    // Bitmap pattern 43, as the class of a real plan's white polylines: a white HATCH, no mask.
    std.mem.writeInt(i32, s.buf.items[96..100], 43, .little);
    try std.testing.expect(maskOutline(s.buf.items, e, 1, &classes, null, &q) == null);
    const h = hatchOutline(s.buf.items, e, 1, &classes, &q).?;
    try std.testing.expectEqual(@as(usize, 5), h.q.len);
    try std.testing.expectEqual(white_pattern_fill, h.colour.?);
    var out: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer out.deinit();
    var gen = HandleGen{};
    try emitHatch(&out.writer, "0", h.q, 0, h.colour.?, &gen, 0x1f);
    try std.testing.expect(std.mem.indexOf(u8, out.written(), "\n62\n255\n100\nAcDbHatch\n") != null);
    // Pattern 72 is past the bitmap patterns: masked as before.
    std.mem.writeInt(i32, s.buf.items[96..100], 72, .little);
    try std.testing.expect(maskOutline(s.buf.items, e, 1, &classes, null, &q) != null);
    try std.testing.expect(hatchOutline(s.buf.items, e, 1, &classes, &q) == null);
}

test "maskOutline: an index that the document colour table makes white is masked, another colour is not" {
    var s = TestStream{};
    defer s.deinit();
    _ = try s.node(128, 31);
    var classes = std.AutoHashMap(u16, usize).init(std.testing.allocator);
    defer classes.deinit();
    try classes.put(0, 0);
    const off = try testFilledPolygon(&s, 5, test_plate, 0x0106, 0, 0);
    const e = Edge{ .owner = 0, .off = off, .td = 5, .size = std.mem.readInt(u32, s.buf.items[off..][0..4], .little) };
    var q: [8]Pt = undefined;
    // No table: 0x0106 is not white.
    try std.testing.expect(maskOutline(s.buf.items, e, 1, &classes, null, &q) == null);
    // A table of indices to 262, C, M, Y and K all 0 for 262: FFFFFF, masked with no table passed.
    var table = [_]u8{0} ** (4 * 263 * 4);
    main.fill_table = .{ .stream = &table, .cmyk = .{ 0, 263 * 4, 2 * 263 * 4, 3 * 263 * 4 }, .count = 263 };
    defer main.fill_table = null;
    try std.testing.expectEqual(@as(usize, 5), maskOutline(s.buf.items, e, 1, &classes, null, &q).?.len);
    // K 1 makes it black: not masked.
    std.mem.writeInt(u32, table[(3 * 263 + 262) * 4 ..][0..4], @bitCast(@as(f32, 1.0)), .little);
    try std.testing.expect(maskOutline(s.buf.items, e, 1, &classes, null, &q) == null);
}

test "maskOutline: a white solid fill with own line style 0 takes the class line style under flag 0x20, and is masked with line style 0" {
    var s = TestStream{};
    defer s.deinit();
    _ = try s.node(128, 31);
    var classes = std.AutoHashMap(u16, usize).init(std.testing.allocator);
    defer classes.deinit();
    try classes.put(0, 0);
    const off = try testFilledPolygon(&s, 5, test_plate, mask_fill, 0, 0);
    const e = Edge{ .owner = 0, .off = off, .td = 5, .size = std.mem.readInt(u32, s.buf.items[off..][0..4], .little) };
    var q: [8]Pt = undefined;
    std.mem.writeInt(i32, s.buf.items[off + 0x50 ..][0..4], 0, .little);
    std.mem.writeInt(i32, s.buf.items[90..94], 2, .little);
    // Flag 0x20 clear: the line style is the node's own 0, and the fill alone is masked.
    try std.testing.expect(maskOutline(s.buf.items, e, 1, &classes, null, &q) != null);
    std.mem.writeInt(u16, s.buf.items[off + 0x24 ..][0..2], 0x38, .little);
    try std.testing.expect(maskOutline(s.buf.items, e, 1, &classes, null, &q) != null);
    std.mem.writeInt(i32, s.buf.items[90..94], -9, .little);
    try std.testing.expect(maskOutline(s.buf.items, e, 1, &classes, null, &q) != null);
    std.mem.writeInt(i32, s.buf.items[90..94], 2, .little);
    std.mem.writeInt(i32, s.buf.items[off + 0x64 ..][0..4], 0, .little);
}

test "readCsg: a cylinder of two ring edges reads as one closed shell in any record order and placement" {
    const a = std.testing.allocator;
    const n = 64;
    const r = 10.0;
    const h = 20.0;
    // The inscribed 64-gon prism.
    const want = 0.5 * n * r * r * @sin(2 * std.math.pi / @as(f64, n)) * h;
    const tilt = testMul(testRot(0, 0.5), testRot(2, 0.3));
    const Case = struct { m: [9]f64, o: [3]f64, t: [3]f64, order: []const usize, flip: []const bool };
    const cases = [_]Case{
        .{ .m = testRot(2, 0), .o = .{ 0, 0, 0 }, .t = .{ 0, 0, 0 }, .order = &.{ 0, 1 }, .flip = &.{ false, false } },
        // Section 13 in the other order, one ring reversed.
        .{ .m = testRot(2, 0), .o = .{ 0, 0, 0 }, .t = .{ 0, 0, 0 }, .order = &.{ 1, 0 }, .flip = &.{ true, false } },
        // A tilted axis away from the origin, and a section 18 translation.
        .{ .m = tilt, .o = .{ 100, -50, 7 }, .t = .{ 2e6, -3e6, 5 }, .order = &.{ 1, 0 }, .flip = &.{ false, true } },
    };
    for (cases) |c| {
        var tc = try testCylinder(c.m, c.o, c.t, r, h, n);
        defer tc.deinit();
        var why: CsgDecline = .no_result;
        const shells = (try testReadCurved(a, tc.body, c.order, c.flip, &.{}, &why)) orelse {
            std.debug.print("declined {s}\n", .{@tagName(why)});
            return error.TestUnexpectedResult;
        };
        defer freeCsg(a, shells);
        try std.testing.expectEqual(@as(usize, 1), shells.len);
        try std.testing.expectEqual(@as(usize, 2 * n), shells[0].v.len);
        // Two caps and 2n band triangles.
        try std.testing.expectEqual(@as(usize, 2 + 2 * n), shells[0].fs.count());
        try std.testing.expectApproxEqRel(want, shells[0].fs.volume, 1e-9);
        try std.testing.expect(try cc.closedShell(a, shells[0].fs.idx, shells[0].fs.start));
        // Every band triangle faces away from the axis.
        const z = testPlace(c.m, .{ 0, 0, 0 }, .{ 0, 0, 1 });
        for (2..shells[0].fs.count()) |f| {
            const q = shells[0].fs.loop(f);
            const p = shells[0].v;
            const nrm = cross3(sub3(p[q[1]], p[q[0]]), sub3(p[q[2]], p[q[0]]));
            const mid = sub3(p[q[0]], c.o);
            const radial = sub3(mid, .{ dot3(mid, z) * z[0], dot3(mid, z) * z[1], dot3(mid, z) * z[2] });
            try std.testing.expect(dot3(nrm, radial) > 0);
        }
    }
}

test "readCsg: section 14 points beyond the section 13 polylines leave a curved body readable" {
    const a = std.testing.allocator;
    // The hexagon's samples reach y = 8.66 mm. The section 14 points lie on the circle at
    // y = 10 and y = -10 mm, as pipe silhouettes do.
    var tc = try testCylinder(testRot(2, 0), .{ 0, 0, 0 }, .{ 0, 0, 0 }, 10, 20, 6);
    defer tc.deinit();
    var why: CsgDecline = .no_result;
    const shells = (try testReadCurved(a, tc.body, &.{ 0, 1 }, &.{ false, false }, &.{ .{ 0, 10, 0 }, .{ 0, -10, 20 } }, &why)).?;
    freeCsg(a, shells);
}

test "readCsg: a curved body with more section 0 points than curved_max_points declines as curved_excess" {
    const a = std.testing.allocator;
    var tc = try testCylinder(testRot(2, 0), .{ 0, 0, 0 }, .{ 0, 0, 0 }, 10, 20, 8);
    defer tc.deinit();
    const extra = try a.alloc([3]f64, curved_max_points);
    defer a.free(extra);
    @memset(extra, .{ 0, 0, 0 });
    var why: CsgDecline = .no_result;
    try std.testing.expect(try testReadCurved(a, tc.body, &.{ 0, 1 }, &.{ false, false }, extra, &why) == null);
    try std.testing.expectEqual(CsgDecline.curved_excess, why);
}

test "readCsg: every allocation failure in the curved reader frees what it holds" {
    var tc = try testCylinder(testRot(2, 0), .{ 0, 0, 0 }, .{ 0, 0, 0 }, 10, 20, 8);
    defer tc.deinit();
    var half = try testHalfCylinder(testRot(2, 0), .{ 0, 0, 0 }, .{ 0, 0, 0 }, 10, 20, 8);
    defer half.deinit();
    for ([_]TestBody{ tc.body, half.body }) |body| {
        var s = TestStream{};
        defer s.deinit();
        const order = [_]usize{ 0, 1, 2, 3, 4, 5 };
        const flip = [_]bool{ false, true, false, true, false, true };
        const owner = try testCurvedStream(&s, body, order[0..body.e.len], flip[0..body.e.len], &.{});
        var tree = try parseTree(std.testing.allocator, s.buf.items);
        defer testFreeTree(&tree);
        try std.testing.checkAllAllocationFailures(std.testing.allocator, struct {
            pub fn f(a: Allocator, stream: []const u8, t: *const Tree, off: usize) !void {
                var why: CsgDecline = .no_result;
                const shells = (try readCsg(a, stream, t, off, 1, &why)) orelse return error.TestUnexpectedResult;
                freeCsg(a, shells);
            }
        }.f, .{ s.buf.items, &tree, owner });
    }
}

test "emitNode: a 120-byte td17 in a block writes one POINT, none in the plain form, another size counts in size_bad[17], and an objectLocus (+16 set, ref 0) writes none" {
    const gpa = std.testing.allocator;
    var stream = [_]u8{0} ** 120;
    std.mem.writeInt(u64, stream[104..112], @bitCast(@as(f64, 20)), .little);
    std.mem.writeInt(u64, stream[112..120], @bitCast(@as(f64, 10)), .little);
    var out: std.Io.Writer.Allocating = .init(gpa);
    defer out.deinit();
    var points: [4]Pt = undefined;
    var nn: usize = 0;
    var bbox = [4]f64{ std.math.inf(f64), std.math.inf(f64), -std.math.inf(f64), -std.math.inf(f64) };
    var ext = ExtRec{ .gpa = gpa };
    defer ext.prims.deinit(gpa);
    var size_bad = [_]usize{0} ** 128;
    var curve_bad: usize = 0;
    var gen = HandleGen{};
    const e = Edge{ .owner = 0, .off = 0, .td = 17, .size = 120 };
    try std.testing.expect(try emitNode(&out.writer, &stream, e, null, "0", -3, null, false, &points, &nn, &bbox, &ext, &size_bad, &curve_bad, &gen, 1, text_ascent_default, 0, 0x40, false));
    try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, out.written(), "\nPOINT\n"));
    try std.testing.expect(std.mem.indexOf(u8, out.written(), "\n10\n10.000000\n20\n20.000000\n30\n0.000000\n") != null);
    try std.testing.expectEqual(@as(usize, 0), size_bad[17]);
    try std.testing.expectEqual(@as(usize, 1), ext.prims.items.len);
    var short = e;
    short.size = 112;
    try std.testing.expect(!try emitNode(&out.writer, &stream, short, null, "0", -3, null, false, &points, &nn, &bbox, &ext, &size_bad, &curve_bad, &gen, 1, text_ascent_default, 0, 0x40, false));
    try std.testing.expectEqual(@as(usize, 1), size_bad[17]);
    try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, out.written(), "\nPOINT\n"));
    try std.testing.expect(!try emitNode(&out.writer, &stream, e, null, "0", -3, null, false, &points, &nn, &bbox, &ext, &size_bad, &curve_bad, &gen, 1, text_ascent_default, 0, 0x40, true));
    try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, out.written(), "\nPOINT\n"));
    try std.testing.expectEqual(@as(usize, 1), size_bad[17]);
    try std.testing.expect(!objectLocus(&stream, e));
    std.mem.writeInt(u64, stream[16..24], 0x600000000000, .little);
    try std.testing.expect(objectLocus(&stream, e));
    try std.testing.expect(!try emitNode(&out.writer, &stream, e, null, "0", -3, null, false, &points, &nn, &bbox, &ext, &size_bad, &curve_bad, &gen, 1, text_ascent_default, 0, 0x40, false));
    try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, out.written(), "\nPOINT\n"));
    std.mem.writeInt(u16, stream[0x1a..0x1c], 9, .little);
    try std.testing.expect(!objectLocus(&stream, e));
    try std.testing.expect(try emitNode(&out.writer, &stream, e, null, "0", -3, null, false, &points, &nn, &bbox, &ext, &size_bad, &curve_bad, &gen, 1, text_ascent_default, 0, 0x40, false));
    try std.testing.expectEqual(@as(usize, 2), std.mem.count(u8, out.written(), "\nPOINT\n"));
}

test "complete export: listedLayers drops an empty hidden design layer and keeps a visible one and one that holds an entity" {
    var layers = [_]DxfLayer{
        .{ .hidden = true, .handle = 1 },
        .{ .handle = 2 },
        .{ .hidden = true, .from_visible = true, .written = 2, .handle = 3 },
        .{ .hidden = true, .handle = 4 },
    };
    const n = listedLayers(&layers);
    try std.testing.expectEqual(@as(usize, 2), n);
    try std.testing.expectEqual(@as(u32, 2), layers[0].handle);
    try std.testing.expectEqual(@as(u32, 3), layers[1].handle);
}

test "fillOutline: a td13 is 4 corner quarters of 65 points from the top tangent point, closed" {
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    const rb = try testRbox(&c, 10, 30);
    try c.s.end();
    var q: [4 * (circle_chords + 1) + 1]Pt = undefined;
    const e = Edge{ .owner = 0, .off = rb, .td = unsup_nodes.rbox_type, .size = unsup_nodes.rbox_size };
    const o = fillOutline(c.s.buf.items, e, 2, &q).?;
    try std.testing.expectEqual(@as(usize, 261), o.len);
    const want = [_]struct { usize, f64, f64 }{ .{ 0, 70, 40 }, .{ 64, 100, 30 }, .{ 65, 100, -30 }, .{ 130, -70, -40 }, .{ 195, -100, 30 }, .{ 260, 70, 40 } };
    for (want) |x| {
        try std.testing.expectApproxEqAbs(x[1], o[x[0]].x, 1e-9);
        try std.testing.expectApproxEqAbs(x[2], o[x[0]].y, 1e-9);
    }
    const mid = o[32];
    try std.testing.expectApproxEqAbs(@as(f64, 1), std.math.hypot((mid.x - 70) / 30, (mid.y - 30) / 10), 1e-12);
    try std.testing.expect(mid.x > 70 and mid.y > 30);
}

test "writeStyle: the match export writes 6 Continuous, the pen, 440 and 370 on POLYLINE and 3DSOLID" {
    const a = std.testing.allocator;
    var s = TestStream{};
    defer s.deinit();
    _ = try s.node(min_node_size, 0);
    var tree = try parseTree(a, s.buf.items);
    defer testFreeTree(&tree);
    var tw = TestWalk.init();
    defer tw.deinit();
    var ctx = tw.walk(s.buf.items, &tree, &.{}, &.{});
    const pen = Pen{ .vw = 288, .aci = 31, .rgb = 0xE0CB9D };
    const pts = [_][3]f64{ .{ 0, 0, 0 }, .{ 1, 0, 0 }, .{ 0, 1, 0 } };
    const tris = [_][3]u32{.{ 0, 1, 2 }};
    const line = [_]Pt{ .{ .x = 0, .y = 0 }, .{ .x = 1, .y = 0 } };
    for ([_]bool{ false, true }) |match| {
        var out: std.Io.Writer.Allocating = .init(a);
        defer out.deinit();
        ctx.match = match;
        _ = try writePolyface(&out.writer, &ctx, &pts, &tris, 5, pen, 0x10);
        try emitPolyline(&out.writer, "L", 5, pen, match, &line, false, .{ .v = 0 }, ctx.gen, ctx.nn, 0x10);
        try emit3dSolidPen(&out.writer, "L", 5, null, match, 0x20, 0x10);
        try emit3dSolidPen(&out.writer, "L", 5, .{ .vw = 285, .aci = 7, .rgb = 0xA66C37 }, match, 0x21, 0x10);
        const text = out.written();
        try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, text, "\n62\n35\n420\n10906679\n"));
        try std.testing.expectEqual(@as(usize, 0), std.mem.count(u8, text, "\n62\n7\n"));
        const style = if (match) "\n6\nContinuous\n62\n31\n420\n14732189\n440\n33554687\n370\n5\n100\n" else "\n6\nByLayer\n370\n5\n62\n31\n420\n14732189\n100\n";
        const solid = if (match) "\n6\nContinuous\n62\n256\n440\n33554687\n370\n5\n100\nAcDbModelerGeometry\n" else "\n6\nByLayer\n370\n5\n62\n256\n100\nAcDbModelerGeometry\n";
        // The polyface, the POLYLINE and its 2 VERTEX rows. The SEQEND is followed by group 0.
        try std.testing.expectEqual(@as(usize, 4), std.mem.count(u8, text, style));
        try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, text, solid));
        try std.testing.expectEqual(@as(usize, if (match) 7 else 0), std.mem.count(u8, text, "\n440\n"));
    }
}

test "writeSabSurface: a rational 3x3 net is one face of four edges, each with its curve and pcurve" {
    const gpa = std.testing.allocator;
    var pts: [9][3]f64 = undefined;
    for (0..3) |i| for (0..3) |j| {
        pts[i * 3 + j] = .{ @floatFromInt(10 * i), @floatFromInt(10 * j), @floatFromInt(i * j) };
    };
    var ws = [_]f64{1} ** 9;
    ws[4] = 0.625;
    const k = [_]f64{ 0, 0, 0, 1, 1, 1 };
    const sf = SabSurface{ .n = .{ 3, 3 }, .degree = .{ 2, 2 }, .knots = .{ &k, &k }, .points = &pts, .weights = &ws };
    const lp = sabLoop(sf);
    try std.testing.expectEqual(@as(?[]const u8, null), lp.declined);
    try std.testing.expectEqualSlices(usize, &.{ 0, 1, 2, 3 }, lp.sides[0..lp.n]);
    try std.testing.expectEqual(@as(usize, 4), lp.nv);
    try std.testing.expectEqual([2]i32{ 0, 0 }, lp.singular);
    var b: std.ArrayList(u8) = .empty;
    defer b.deinit(gpa);
    try writeSabSurface(gpa, &b, sf, lp, .{ 10, 10, 2 });
    try std.testing.expect(std.mem.startsWith(u8, b.items, "ACIS BinaryFile"));
    // The header names the program that wrote the body, then the ACIS version: each a string
    // tag 0x07, a length byte and the text.
    const producer = std.mem.indexOf(u8, b.items, "vwx-export ACIS Builder").?;
    try std.testing.expectEqualSlices(u8, &.{ 0x07, 23 }, b.items[producer - 2 .. producer]);
    try std.testing.expectEqualSlices(u8, &[_]u8{ 0x07, 14 } ++ "ACIS 218.00 NT", b.items[producer + 23 ..][0..16]);
    try std.testing.expect(std.mem.endsWith(u8, b.items, "data"));
    try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, b.items, "exact_spl_sur"));
    try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, b.items, "\x05nurbs"));
    try std.testing.expectEqual(@as(usize, 4), std.mem.count(u8, b.items, "exact_int_cur"));
    try std.testing.expectEqual(@as(usize, 4), std.mem.count(u8, b.items, "exp_par_cur"));
    // The boundary curves carry weight 1 only, so each is polynomial.
    try std.testing.expectEqual(@as(usize, 8), std.mem.count(u8, b.items, "\x04nubs"));
}

test "sabBand: a band of a closed pyramid is a seam edge used twice and a closed edge at each end that is no apex" {
    const gpa = std.testing.allocator;
    var arena_state = std.heap.ArenaAllocator.init(gpa);
    defer arena_state.deinit();
    const a = arena_state.allocator();
    const ring = [5][3]f64{ .{ 10, 0, 0 }, .{ 0, 10, 0 }, .{ -10, 0, 0 }, .{ 0, -10, 0 }, .{ 10, 0, 0 } };
    var pts: [10][3]f64 = undefined;
    for (0..5) |j| {
        pts[j] = .{ 0, 0, 10 };
        pts[5 + j] = ring[j];
    }
    const sb = try bsa.Surface.init(gpa, .{
        .u_degree = 1,
        .v_degree = 1,
        .n_u = 2,
        .n_v = 5,
        .vertex_dim = 3,
        .rational = false,
        .v_closed = true,
        .vertices = @as(*const [30]f64, @ptrCast(&pts)),
        .u_mult = &.{ 2, 2 },
        .v_mult = &.{ 2, 1, 1, 1, 2 },
        .u_knots = &.{ 0, 1 },
        .v_knots = &.{ 0, 0.25, 0.5, 0.75, 1 },
    });
    defer sb.deinit(gpa);
    const ku = [_]f64{ 0, 0, 1, 1 };
    const kv = [_]f64{ 0, 0, 0.25, 0.5, 0.75, 1, 1 };
    const sf = SabSurface{ .n = .{ 2, 5 }, .degree = .{ 1, 1 }, .knots = .{ &ku, &kv }, .points = &pts, .weights = null, .closed = .{ false, true } };
    var why: []const u8 = "";

    const apex = (try sabBand(a, sb, .{ .u0 = 0, .u1 = 0.5, .v0 = 0, .v1 = 1 }, sf, 1, &why)).?;
    try std.testing.expectEqual([2]i32{ 1, 0 }, apex.faces[0].surface.spline.singular);
    try std.testing.expectEqual(@as(usize, 2), apex.edges.len);
    try std.testing.expectEqual(@as(usize, 3), apex.coedges.len);
    try std.testing.expectEqual([2]f64{ 0, 0.5 }, apex.edges[0].t);
    try std.testing.expect(apex.edges[1].curve.spline.closed);
    for (apex.edges[1].curve.spline.points, ring) |p, q| try std.testing.expect(dist3(p, .{ q[0] / 2, q[1] / 2, 5 }) < 1e-12);
    for (apex.coedges, [_]bool{ false, false, true }, [_]?usize{ 2, null, 0 }) |c, rev, partner| {
        try std.testing.expectEqual(rev, c.reversed);
        try std.testing.expectEqual(partner, c.partner);
    }
    try std.testing.expectEqual([3]f64{ 0, 0, 10 }, apex.points[0]);

    const mid = (try sabBand(a, sb, .{ .u0 = 0.25, .u1 = 0.75, .v0 = 0, .v1 = 1 }, sf, 1, &why)).?;
    try std.testing.expectEqual([2]i32{ 0, 0 }, mid.faces[0].surface.spline.singular);
    try std.testing.expectEqual(@as(usize, 3), mid.edges.len);
    try std.testing.expectEqual(@as(usize, 4), mid.coedges.len);
    var b: std.ArrayList(u8) = .empty;
    defer b.deinit(gpa);
    try writeSabBody(gpa, &b, mid, .{ 0, 0, 5 });
    try std.testing.expectEqual(@as(usize, 3), std.mem.count(u8, b.items, "exact_int_cur"));
    try std.testing.expectEqual(@as(usize, 4), std.mem.count(u8, b.items, "exp_par_cur"));

    try std.testing.expect(try sabBand(a, sb, .{ .u0 = 0, .u1 = 0.5, .v0 = 0, .v1 = 0.5 }, sf, 1, &why) == null);
    try std.testing.expectEqualStrings("closed", why);
}

test "writeSabBody: a body of three lumps writes a lump and a shell before the first face of each" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const r = try testXtSab(a, testSabBox(10));
    var b = r.body;
    b.lumps = &.{ 2, 5 };
    var sab: std.ArrayList(u8) = .empty;
    defer sab.deinit(std.testing.allocator);
    try writeSabBody(std.testing.allocator, &sab, b, .{ 0, 0, 0 });
    try std.testing.expectEqual(@as(usize, 3), std.mem.count(u8, sab.items, "\x04lump"));
    try std.testing.expectEqual(@as(usize, 3), std.mem.count(u8, sab.items, "\x05shell"));
    try std.testing.expectEqual(@as(usize, 6), std.mem.count(u8, sab.items, "\x04face"));
    var one: std.ArrayList(u8) = .empty;
    defer one.deinit(std.testing.allocator);
    try writeSabBody(std.testing.allocator, &one, r.body, .{ 0, 0, 0 });
    try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, one.items, "\x04lump"));
}

test "sabLoop: a side whose control points meet is a singular end, and the loop skips it" {
    // A plant surface: two cubic curves in u0 and u1 that meet at both ends.
    var pts: [18][3]f64 = undefined;
    for (0..2) |i| for (0..9) |j| {
        const t: f64 = @floatFromInt(j);
        const bulge: f64 = if (j == 0 or j == 8) 0 else if (i == 0) 5 else -5;
        pts[i * 9 + j] = .{ bulge, 10 * t, 0 };
    };
    const ku = [_]f64{ 0, 0, 1, 1 };
    const kv = [_]f64{ 0, 0, 0, 0, 0.25, 0.5, 0.75, 0.875, 0.9375, 1, 1, 1, 1 };
    const sf = SabSurface{ .n = .{ 2, 9 }, .degree = .{ 1, 3 }, .knots = .{ &ku, &kv }, .points = &pts, .weights = null };
    const lp = sabLoop(sf);
    try std.testing.expectEqual(@as(?[]const u8, null), lp.declined);
    try std.testing.expectEqualSlices(usize, &.{ 0, 2 }, lp.sides[0..lp.n]);
    try std.testing.expectEqual(@as(usize, 2), lp.nv);
    try std.testing.expectEqual([2]i32{ 0, 3 }, lp.singular);

    const gpa = std.testing.allocator;
    var b: std.ArrayList(u8) = .empty;
    defer b.deinit(gpa);
    try writeSabSurface(gpa, &b, sf, lp, .{ 0, 40, 0 });
    try std.testing.expectEqual(@as(usize, 2), std.mem.count(u8, b.items, "exact_int_cur"));
}

test "sabLoop: unclamped knots and corners that meet decline" {
    var pts: [4][3]f64 = .{ .{ 0, 0, 0 }, .{ 0, 1, 0 }, .{ 1, 0, 0 }, .{ 1, 1, 0 } };
    const clamped = [_]f64{ 0, 0, 1, 1 };
    const uniform = [_]f64{ 0, 1, 2, 3, 4 };
    const sf = SabSurface{ .n = .{ 2, 2 }, .degree = .{ 1, 1 }, .knots = .{ &clamped, &clamped }, .points = &pts, .weights = null };
    try std.testing.expectEqual(@as(?[]const u8, null), sabLoop(sf).declined);
    var bad = sf;
    bad.degree = .{ 2, 1 };
    bad.knots = .{ &uniform, &clamped };
    bad.n = .{ 2, 2 };
    try std.testing.expectEqualStrings("unclamped_knots", sabLoop(bad).declined.?);
    // S(u1, v1) on S(u0, v0): two corners meet, and no side between them collapses.
    pts[3] = pts[0];
    try std.testing.expectEqualStrings("corners_meet", sabLoop(sf).declined.?);
}

test "sabSeamBody: a tube closed in u is one face of a seam edge and two end edges, and a seam gap declines" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    // A square tube along z: u runs around the square back to its start, v along the tube.
    const ring = [5][2]f64{ .{ 1, 0 }, .{ 0, 1 }, .{ -1, 0 }, .{ 0, -1 }, .{ 1, 0 } };
    var pts: [10][3]f64 = undefined;
    for (ring, 0..) |q, i| for (0..2) |j| {
        pts[i * 2 + j] = .{ q[0], q[1], @floatFromInt(4 * j) };
    };
    const ku = [_]f64{ 0, 0, 1, 2, 3, 4, 4 };
    const kv = [_]f64{ 0, 0, 1, 1 };
    const sf = SabSurface{ .n = .{ 5, 2 }, .degree = .{ 1, 1 }, .knots = .{ &ku, &kv }, .points = &pts, .weights = null, .closed = .{ true, false } };
    const bd = switch (try sabSeamBody(a, sf, 0)) {
        .body => |b| b,
        .declined => |why| return std.testing.expectEqualStrings("", why),
    };
    try std.testing.expectEqual(@as(usize, 1), bd.faces.len);
    try std.testing.expectEqual(@as(usize, 3), bd.edges.len);
    try std.testing.expectEqual(@as(usize, 4), bd.coedges.len);
    try std.testing.expectEqualSlices([3]f64, &.{ .{ 1, 0, 0 }, .{ 1, 0, 4 } }, bd.points);
    try std.testing.expectEqual([2]usize{ 0, 1 }, bd.edges[0].v);
    try std.testing.expectEqual([2]usize{ 0, 0 }, bd.edges[1].v);
    try std.testing.expectEqual([2]usize{ 1, 1 }, bd.edges[2].v);
    try std.testing.expectEqual(@as(?usize, 2), bd.coedges[0].partner);
    try std.testing.expectEqual(@as(?usize, 0), bd.coedges[2].partner);
    try std.testing.expectEqual(bd.coedges[0].edge, bd.coedges[2].edge);
    try std.testing.expectEqual(@as(?usize, null), bd.coedges[1].partner);
    try std.testing.expect(!bd.edges[0].curve.spline.closed and bd.edges[1].curve.spline.closed and bd.edges[2].curve.spline.closed);
    var sab = std.ArrayList(u8).empty;
    defer sab.deinit(std.testing.allocator);
    try writeSabBody(std.testing.allocator, &sab, bd, .{ 0, 0, 2 });

    pts[9][0] += 1e-3;
    try std.testing.expectEqualStrings("seam_gap", (try sabSeamBody(a, sf, 0)).declined);
}

test "polygonQuad: a counterclockwise convex quad maps through a skewed net, and other loops decline" {
    var net = [4]nurbs_nodes.V3{ .{ 0, 0, 0 }, .{ 1, 2, 0.5 }, .{ 4, 1, 1 }, .{ 5, 3, 1.5 } };
    var ku = [_]f64{ 0, 0, 2, 2 };
    var kv = [_]f64{ 0, 0, 1, 1 };
    var line_knots = [_]f64{ 0, 0, 1, 2, 3, 4, 4 };
    var ccw = [5]nurbs_nodes.V3{ .{ 0.5, 0.25, 0 }, .{ 1.5, 0.25, 0 }, .{ 1.5, 0.75, 0 }, .{ 0.5, 0.75, 0 }, .{ 0.5, 0.25, 0 } };
    var pieces = [1]nurbs_nodes.Spline{.{ .degree = 1, .knots = &line_knots, .points = &ccw, .weights = null }};
    var loops = [1]nurbs_nodes.Loop{.{ .first = 0, .count = 1, .area = 0.5 }};
    var s: nurbs_nodes.Surface = undefined;
    s.affine = true;
    s.n = .{ 2, 2 };
    s.knots = .{ &ku, &kv };
    s.points = &net;
    s.trim = .{ .pieces = &pieces, .rect = undefined, .rect_matches = true };
    s.loops = &loops;
    try std.testing.expectEqual([4][3]f64{ .{ 1.25, 0.75, 0.375 }, .{ 1.75, 1.75, 0.625 }, .{ 3.25, 1.25, 0.875 }, .{ 3.75, 2.25, 1.125 } }, polygonQuad(&s).?);

    var cw = ccw;
    std.mem.reverse(nurbs_nodes.V3, &cw);
    pieces[0].points = &cw;
    loops[0].area = -0.5;
    try std.testing.expectEqual(@as(?[4][3]f64, null), polygonQuad(&s));

    var five = [6]nurbs_nodes.V3{ .{ 0.5, 0.25, 0 }, .{ 1.5, 0.25, 0 }, .{ 1.75, 0.5, 0 }, .{ 1.5, 0.75, 0 }, .{ 0.5, 0.75, 0 }, .{ 0.5, 0.25, 0 } };
    var five_knots = [_]f64{ 0, 0, 1, 2, 3, 4, 5, 5 };
    pieces[0] = .{ .degree = 1, .knots = &five_knots, .points = &five, .weights = null };
    loops[0].area = 0.5625;
    try std.testing.expectEqual(@as(?[4][3]f64, null), polygonQuad(&s));
}

test "sabTrimmedPatch: a parallelogram trimmed by one closed degree-2 loop is one face of one edge on the net, and a twisted net declines" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var net = [4]nurbs_nodes.V3{ .{ 0, 0, 0 }, .{ 1, 2, 0 }, .{ 4, 0, 0 }, .{ 5, 2, 0 } };
    var kn = [_]f64{ 0, 0, 1, 1 };
    var loop_knots = [_]f64{ 0, 0, 0, 1, 2, 3, 3, 3 };
    var ring = [5]nurbs_nodes.V3{ .{ 0.25, 0.25, 0 }, .{ 0.75, 0.25, 0 }, .{ 0.75, 0.75, 0 }, .{ 0.25, 0.75, 0 }, .{ 0.25, 0.25, 0 } };
    var pieces = [1]nurbs_nodes.Spline{.{ .degree = 2, .knots = &loop_knots, .points = &ring, .weights = null }};
    var loops = [1]nurbs_nodes.Loop{.{ .first = 0, .count = 1, .area = 0.25 }};
    var s: nurbs_nodes.Surface = undefined;
    s.affine = true;
    s.twist = .{ 0, 0, 0 };
    s.n = .{ 2, 2 };
    s.degree = .{ 1, 1 };
    s.knots = .{ &kn, &kn };
    s.points = &net;
    s.trim = .{ .pieces = &pieces, .rect = undefined, .rect_matches = true };
    s.loops = &loops;
    const sf = SabSurface{ .n = .{ 2, 2 }, .degree = .{ 1, 1 }, .knots = .{ &kn, &kn }, .points = &net, .weights = null };
    const bd = switch (try sabTrimmedPatch(a, &s, sf)) {
        .body => |b| b,
        .declined => |why| return std.testing.expectEqualStrings("", why),
    };
    try std.testing.expectEqual(@as(usize, 1), bd.edges.len);
    try std.testing.expectEqual(@as(usize, 1), bd.coedges.len);
    try std.testing.expectEqual([2]usize{ 0, 0 }, bd.edges[0].v);
    try std.testing.expect(!bd.faces[0].reversed);
    // S(u, v) = u (4, 0, 0) + v (1, 2, 0) on this net.
    try std.testing.expectEqualSlices([3]f64, &.{.{ 1.25, 0.5, 0 }}, bd.points);
    try std.testing.expectEqual([3]f64{ 3.75, 1.5, 0 }, bd.edges[0].curve.spline.points[2]);
    try std.testing.expectEqual([2]f64{ 0, 3 }, bd.edges[0].t);
    try std.testing.expect(bd.edges[0].curve.spline.closed);
    var sab = std.ArrayList(u8).empty;
    defer sab.deinit(std.testing.allocator);
    try writeSabBody(std.testing.allocator, &sab, bd, .{ 2.5, 1, 0 });

    s.twist = .{ 0, 0, 1e-3 };
    try std.testing.expectEqualStrings("curved_twist", (try sabTrimmedPatch(a, &s, sf)).declined);
}
