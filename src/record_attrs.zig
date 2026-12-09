// SPDX-License-Identifier: Apache-2.0
//! Record formats (td47), records (td48) and the attributes written from them. It reaches main.zig's names through
//! the aliases below.

const std = @import("std");
const main = @import("main.zig");
const Allocator = main.Allocator;
const BlockDef = main.BlockDef;
const Complete = main.Complete;
const DxfLayer = main.DxfLayer;
const Edge = main.Edge;
const ExtRec = main.ExtRec;
const FullPlacement = main.FullPlacement;
const HandleGen = main.HandleGen;
const NameEntry = main.NameEntry;
const NameTable = main.NameTable;
const Pen = main.Pen;
const Placement = main.Placement;
const PlanDecline = main.PlanDecline;
const PlanMode = main.PlanMode;
const PlanStats = main.PlanStats;
const Pt = main.Pt;
const TestCensus = main.TestCensus;
const TestStream = main.TestStream;
const TestWalk = main.TestWalk;
const Tree = main.Tree;
const arbitraryAxis = main.arbitraryAxis;
const arcGeom = main.arcGeom;
const bboxGrow = main.bboxGrow;
const coord = main.coord;
const decompose = main.decompose;
const decomposeFull = main.decomposeFull;
const dxfName = main.dxfName;
const emitHatch = main.emitHatch;
const growRec = main.growRec;
const isGraphic = main.isGraphic;
const keepsPlan = main.keepsPlan;
const len3 = main.len3;
const linetype_gen = main.linetype_gen;
const min_node_size = main.min_node_size;
const parametric_node = main.parametric_node;
const parseTree = main.parseTree;
const placementOf = main.placementOf;
const testDxfPoint = main.testDxfPoint;
const testFreeTree = main.testFreeTree;
const testFromNormal = main.testFromNormal;
const testMul = main.testMul;
const testPlace = main.testPlace;
const testRot = main.testRot;
const test_identity = main.test_identity;
const treeEdge = main.treeEdge;
const unit3 = main.unit3;
const utf8Prefix = main.utf8Prefix;
const writePen = main.writePen;
const writePolyline = main.writePolyline;

test "attributeRecords: --vw-records=0 gives an instance no record" {
    const a = std.testing.allocator;
    var s = TestStream{};
    defer s.deinit();
    const def = try s.node(min_node_size, 16);
    std.mem.writeInt(u16, s.buf.items[def + 0x1a ..][0..2], 5, .little);
    const rec = try s.node(84, 48);
    std.mem.writeInt(u32, s.buf.items[rec + 80 ..][0..4], 7, .little);
    try s.end();
    const inst = try s.node(280, 15);
    try s.end();
    var tree = try parseTree(a, s.buf.items);
    defer testFreeTree(&tree);
    var formats = Formats{ .arena = std.heap.ArenaAllocator.init(a) };
    defer formats.arena.deinit();
    defer formats.map.deinit(a);
    try formats.map.put(a, 7, .{ .name = "Door", .fields = &.{.{ .style = 0, .offset = 0, .name = "Width" }} });
    var missing: usize = 0;
    for ([_]bool{ true, false }) |attributes| {
        formats.attributes = attributes;
        var recs = try attributeRecords(a, s.buf.items, &tree, &formats, tree.by_off.get(def).?, tree.by_off.get(inst).?, &missing, false);
        defer recs.deinit(a);
        try std.testing.expectEqual(@as(usize, if (attributes) 1 else 0), recs.items.len);
    }
    try std.testing.expectEqual(@as(usize, 0), missing);
}

test "attributeRecords: an attached record replaces the definition's record of its format, and a record of another format writes nothing" {
    const a = std.testing.allocator;
    var s = TestStream{};
    defer s.deinit();
    _ = try s.node(128, 31);
    const def = try s.node(min_node_size, 16);
    std.mem.writeInt(u16, s.buf.items[def + 0x1a ..][0..2], 5, .little);
    const rec = try s.node(84, 48);
    std.mem.writeInt(u32, s.buf.items[rec + 80 ..][0..4], 7, .little);
    try s.end();
    const inst = try s.node(280, 15);
    const own = try s.node(84, 48);
    std.mem.writeInt(u32, s.buf.items[own + 80 ..][0..4], 7, .little);
    const other = try s.node(84, 48);
    std.mem.writeInt(u32, s.buf.items[other + 80 ..][0..4], 8, .little);
    try s.end();
    try s.end();
    var tree = try parseTree(a, s.buf.items);
    defer testFreeTree(&tree);
    var formats = Formats{ .arena = std.heap.ArenaAllocator.init(a), .attributes = true };
    defer formats.arena.deinit();
    defer formats.map.deinit(a);
    try formats.map.put(a, 7, .{ .name = "Door", .fields = &.{.{ .style = 0, .offset = 0, .name = "Width" }} });
    try formats.map.put(a, 8, .{ .name = "Rosetta-Occ", .fields = &.{.{ .style = 4, .offset = 0, .name = "Tag" }} });
    var missing: usize = 0;
    var recs = try attributeRecords(a, s.buf.items, &tree, &formats, tree.by_off.get(def).?, tree.by_off.get(inst).?, &missing, false);
    defer recs.deinit(a);
    try std.testing.expectEqualSlices(u32, &.{tree.by_off.get(own).?}, recs.items);
    try std.testing.expectEqual(@as(usize, 0), missing);
}

test "attributeRecords: a plug-in with every set skips the records of a symbol instance child" {
    const a = std.testing.allocator;
    var s = TestStream{};
    defer s.deinit();
    const pi = try s.node(336, parametric_node);
    const own = try s.node(84, 48);
    std.mem.writeInt(u32, s.buf.items[own + 80 ..][0..4], 7, .little);
    _ = try s.node(280, 15);
    _ = try s.node(min_node_size, 76);
    const seat = try s.node(84, 48);
    std.mem.writeInt(u32, s.buf.items[seat + 80 ..][0..4], 8, .little);
    _ = try s.node(min_node_size, 10);
    _ = try s.node(280, 15);
    for (0..2) |_| {
        const lamp = try s.node(84, 48);
        std.mem.writeInt(u32, s.buf.items[lamp + 80 ..][0..4], 8, .little);
    }
    try s.end();
    var tree = try parseTree(a, s.buf.items);
    defer testFreeTree(&tree);
    var formats = Formats{ .arena = std.heap.ArenaAllocator.init(a), .attributes = true };
    defer formats.arena.deinit();
    defer formats.map.deinit(a);
    try formats.map.put(a, 7, .{ .name = "NNA_TIfcFurnishingElement", .fields = &.{.{ .style = 4, .offset = 0, .name = "IFC_UUID" }} });
    try formats.map.put(a, 8, .{ .name = "Event Planning Record", .fields = &.{.{ .style = 4, .offset = 0, .name = "Type" }} });
    var missing: usize = 0;
    const i = tree.by_off.get(pi).?;
    var recs = try attributeRecords(a, s.buf.items, &tree, &formats, i, i, &missing, true);
    defer recs.deinit(a);
    try std.testing.expectEqualSlices(u32, &.{tree.by_off.get(own).?}, recs.items);
}

test "attributeRecords: a symbol with every set stops at its first drawing child" {
    const a = std.testing.allocator;
    var s = TestStream{};
    defer s.deinit();
    const sym = try s.node(min_node_size, 16);
    const own = try s.node(84, 48);
    std.mem.writeInt(u32, s.buf.items[own + 80 ..][0..4], 7, .little);
    _ = try s.node(min_node_size, 11);
    try s.end();
    const second = try s.node(84, 48);
    std.mem.writeInt(u32, s.buf.items[second + 80 ..][0..4], 9, .little);
    _ = try s.node(188, 5);
    const nested = try s.node(84, 48);
    std.mem.writeInt(u32, s.buf.items[nested + 80 ..][0..4], 8, .little);
    try s.end();
    var tree = try parseTree(a, s.buf.items);
    defer testFreeTree(&tree);
    var formats = Formats{ .arena = std.heap.ArenaAllocator.init(a), .attributes = true };
    defer formats.arena.deinit();
    defer formats.map.deinit(a);
    try formats.map.put(a, 7, .{ .name = "NNA_4IfcSanitaryTerminalType", .fields = &.{.{ .style = 4, .offset = 0, .name = "IFC_UUID" }} });
    try formats.map.put(a, 9, .{ .name = "NNA_IfcSanitaryTerminalType", .fields = &.{.{ .style = 4, .offset = 0, .name = "IFC_UUID" }} });
    try formats.map.put(a, 8, .{ .name = "NNA_IfcDiscreteAccessory", .fields = &.{.{ .style = 4, .offset = 0, .name = "IFC_UUID" }} });
    var missing: usize = 0;
    const i = tree.by_off.get(sym).?;
    var recs = try attributeRecords(a, s.buf.items, &tree, &formats, i, i, &missing, true);
    defer recs.deinit(a);
    try std.testing.expectEqualSlices(u32, &.{ tree.by_off.get(own).?, tree.by_off.get(second).? }, recs.items);
}

/// The height of an attribute's text, in millimetres.
///
/// Not read, and not readable: it is 0.18 mm in a document stored in metres and in one
/// stored in centimetres, over 1,056 attribute definitions and 2,417 attributes, so it is
/// a constant of Vectorworks' DWG writer and not a property of anything in the .vwx.
/// Writing the reference's own value keeps the attributes as invisible here as they are
/// there; it is a presentation constant, and the 0.18 mm is measured, not chosen.
pub const attrib_height_mm = 0.18;

/// One field of a record format (td47): what a record (td48) field holds and where it sits.
pub const RecordField = struct {
    style: u16,
    offset: u16,
    /// The field's name. An `ATTRIB`'s tag is this with the trailing spaces stripped
    /// and every remaining space changed to an underscore.
    name: []const u8,
    /// The value is `name` itself. `plantRecord` sets it for a field of
    /// `plant_record_fields` that the document's format does not hold.
    fixed: bool = false,
    /// Bytes +6 and +7 of the field slot. `realValue` reads them as the number format and,
    /// for format 1, the decimal places.
    number: [2]u8 = .{ 0, 0 },
};

/// The 'Plant Record' tags in the order that the design-layers and top-plan references of one
/// document write them. Each plant block there holds this list. That 'Plant Record' format holds
/// 106 other fields, and the 30 names from 'Landscape Use' on occur nowhere in the document. No
/// rosetta reference holds a plant tag.
const plant_record_fields = [_][]const u8{
    "ID",                      "Quantity",               "Latin Name",       "Common Name",
    "Plantlist Name",          "Category",               "Spread",           "Height",
    "Spacing",                 "Scheduled Size",         "SKU",              "Price",
    "Extended Price",          "Notes",                  "Nursery Schedule Comments",
    "Class Code",              "Landscape Use",          "Growth Habit",     "Mature Height",
    "Mature Spread",           "Flower Characteristics", "Floral Color",     "Blooms Begin",
    "Foliage Characteristics", "Foliage Color",          "Fall Colors",      "Fruit Characteristics",
    "Fruit Color",             "Persistence",            "Tolerances",       "Water Range",
    "Soil Range",              "pH Range",               "Light Range",      "Plant Zone",
    "Favorite",                "Project Numbers",        "Supplier",         "Comment 1",
    "Comment 2",               "Comment 3",              "Image Plant Form", "Image Detail",
    "Image Misc",              "Custom Image",
};

/// The fields of `plant_record_fields`, each one the document's field of that name or `fixed`.
fn plantRecord(a: Allocator, have: []const RecordField) ![]const RecordField {
    const out = try a.alloc(RecordField, plant_record_fields.len);
    for (out, plant_record_fields) |*f, nm| {
        f.* = .{ .style = 0, .offset = 0, .name = nm, .fixed = true };
        for (have) |h| if (std.mem.eql(u8, h.name, nm)) {
            f.* = h;
            break;
        };
    }
    return out;
}

/// A record format (td47): the shape of one kind of record (td48).
pub const RecordFormat = struct {
    /// The format's own name from the td55 name table, as in
    /// `NNA_IfcFurnitureType`. Which records become attributes is decided by this name
    /// and by the first field's, so it is load-bearing rather than a label.
    name: []const u8 = "",
    fields: []const RecordField = &.{},
    /// The u16 at +88 is 1 for the parameter format of a plug-in, as a Stake Object's,
    /// and 0 for its other records, as Stake Record and the NNA_ IFC formats.
    parameters: bool = false,
};

/// Every record format (td47) in the stream, keyed by its own ref number.
///
/// A record names its format by ref, so the table has to be built before any record is
/// read. Field names and arrays live in the arena so a format stays valid for the walk
/// without a free per format.
pub const Formats = struct {
    map: std.AutoHashMapUnmanaged(u32, RecordFormat) = .empty,
    /// The names of parameter formats with more than 64 fields, which `map` leaves out.
    /// Only `pluginTypeName` reads them. A 'Plant' format holds 210 fields.
    wide: std.AutoHashMapUnmanaged(u32, []const u8) = .empty,
    /// The 'Plant Record' format with the fields of `plantRecord`. Only `get` with `match`
    /// set returns it.
    plant: ?struct { ref: u32, format: RecordFormat } = null,
    arena: std.heap.ArenaAllocator,
    /// `--vw-records=0` sets it false, and `attributeRecords` returns no record.
    attributes: bool = true,
    /// `--match-vectorworks` on the complete export.
    match: bool = false,
    /// The input file's name, for `recordValue`. Empty leaves the stored value.
    doc_name: []const u8 = "",

    pub fn get(self: *const Formats, ref: u32) ?RecordFormat {
        if (self.match) if (self.plant) |p| if (p.ref == ref) return p.format;
        return self.map.get(ref);
    }
};

/// Read every record format (td47) in the stream.
///
/// The walk is the linear node scan and not the tree walk: a format is a definition that
/// records elsewhere point at by ref number, and where it sits in the tree says nothing
/// about which records use it.
pub fn parseRecordFormats(gpa: Allocator, stream: []const u8, name_table: ?*const NameTable) !Formats {
    var out = Formats{ .arena = std.heap.ArenaAllocator.init(gpa) };
    errdefer out.arena.deinit();
    const a = out.arena.allocator();
    var off: usize = 0;
    while (off + min_node_size <= stream.len) {
        const size = @as(usize, std.mem.readInt(u32, stream[off..][0..4], .little));
        if (size < min_node_size or off + size > stream.len) break;
        if (stream[off + 25] == 47) {
            const n = @as(usize, std.mem.readInt(u32, stream[off + 80 ..][0..4], .little));
            // The size rule, `96 + 136N`. Three nodes in the corpus hold one slot and a
            // count of zero in 232 bytes; this admits them because `96 + 0` is still
            // inside the node, and the count is what the loop runs over.
            if (n <= 64 and 96 + 136 * n <= size) {
                const ref = @as(u32, std.mem.readInt(u16, stream[off + 0x1a ..][0..2], .little));
                if (ref != 0 and !out.map.contains(ref)) {
                    const fields = try a.alloc(RecordField, n);
                    for (fields, 0..) |*f, k| {
                        const base = off + 96 + 136 * k;
                        f.* = .{
                            .style = std.mem.readInt(u16, stream[base..][0..2], .little),
                            .offset = std.mem.readInt(u16, stream[base + 2 ..][0..2], .little),
                            .name = try fieldName(a, stream, base + 8),
                            .number = stream[base + 6 ..][0..2].*,
                        };
                    }
                    var nm: []const u8 = "";
                    if (name_table) |nt| {
                        if (nt.get(ref)) |x| nm = try a.dupe(u8, x);
                    }
                    try out.map.put(a, ref, .{ .name = nm, .fields = fields, .parameters = std.mem.readInt(u16, stream[off + 88 ..][0..2], .little) != 0 });
                }
            } else if (96 + 136 * n <= size and std.mem.readInt(u16, stream[off + 88 ..][0..2], .little) != 0) {
                const ref = @as(u32, std.mem.readInt(u16, stream[off + 0x1a ..][0..2], .little));
                if (ref != 0) if (name_table) |nt| if (nt.get(ref)) |x| if (!out.wide.contains(ref)) try out.wide.put(a, ref, try a.dupe(u8, x));
            } else if (96 + 136 * n <= size and out.plant == null) {
                const ref = @as(u32, std.mem.readInt(u16, stream[off + 0x1a ..][0..2], .little));
                const nm = if (name_table) |nt| nt.get(ref) orelse "" else "";
                if (ref != 0 and std.mem.eql(u8, nm, "Plant Record")) {
                    const have = try a.alloc(RecordField, n);
                    for (have, 0..) |*f, k| {
                        const base = off + 96 + 136 * k;
                        f.* = .{
                            .style = std.mem.readInt(u16, stream[base..][0..2], .little),
                            .offset = std.mem.readInt(u16, stream[base + 2 ..][0..2], .little),
                            .name = try fieldName(a, stream, base + 8),
                            .number = stream[base + 6 ..][0..2].*,
                        };
                    }
                    out.plant = .{ .ref = ref, .format = .{ .name = "Plant Record", .fields = try plantRecord(a, have) } };
                }
            }
        }
        off += size;
    }
    return out;
}

/// A field name as ASCII: 64 UTF-16LE units up to the first NUL unit.
///
/// The NUL and not the slot ends the name; the bytes after it are stale and would read
/// as part of the name if the whole 128-byte slot were taken.
fn fieldName(a: Allocator, stream: []const u8, at: usize) ![]const u8 {
    var len: usize = 0;
    while (len < 64) : (len += 1) {
        const u = std.mem.readInt(u16, stream[at + 2 * len ..][0..2], .little);
        if (u == 0 or u > 0x7f) break;
    }
    const out = try a.alloc(u8, len);
    for (out, 0..) |*c, i| c.* = stream[at + 2 * i];
    return out;
}

/// The fixed-size width of a field, from its `EFieldStyle`.
///
/// Every style that occurs in the corpus has exactly one width, measured as the gap to
/// the next field's offset, so these are readings and not guesses. A style that never
/// occurs falls back to four, which matters only for finding a later field in the same
/// body - its value is not printed either way.
fn fieldWidth(style: u16) usize {
    return switch (style) {
        27 => 1,
        2, 28 => 2,
        3, 7, 10, 11, 20, 21, 22 => 10,
        4, 8, 9, 14, 18, 19 => 8,
        else => 4,
    };
}

/// True for the styles that hold a `u32` byte length and a `u32` offset into the body
/// instead of a value.
fn isTextLike(style: u16) bool {
    return switch (style) {
        4, 8, 9, 14, 18, 19 => true,
        else => false,
    };
}

/// Copy `raw` as UTF-16LE into `out` as UTF-8, dropping control characters.
///
/// This is the plain conversion and not `utf16ToMText`: an `ATTRIB` value is literal
/// text, so escaping it the way `MTEXT` is escaped would put backslashes into the data.
pub fn utf16ToUtf8(out: []u8, raw: []const u8) []const u8 {
    var w: usize = 0;
    var i: usize = 0;
    while (i + 2 <= raw.len) {
        var cp: u21 = std.mem.readInt(u16, raw[i..][0..2], .little);
        i += 2;
        if (cp >= 0xD800 and cp <= 0xDBFF and i + 2 <= raw.len) {
            const lo = std.mem.readInt(u16, raw[i..][0..2], .little);
            if (lo >= 0xDC00 and lo <= 0xDFFF) {
                cp = 0x10000 + ((cp - 0xD800) << 10) + (lo - 0xDC00);
                i += 2;
            }
        }
        if (cp < 0x20) continue;
        // Stop at the last whole character that fits: `utf8Encode` assumes room for one.
        const len = std.unicode.utf8CodepointSequenceLength(cp) catch return out[0..w];
        if (w + len > out.len) return out[0..w];
        w += std.unicode.utf8Encode(cp, out[w..]) catch return out[0..w];
    }
    return out[0..w];
}

/// One field's value, as the `ATTRIB` carries it, written into `buf`.
///
/// Null for a style this reader cannot print. A value it guessed at would be
/// indistinguishable from a value it read, so anything it cannot read is counted and left
/// out rather than invented. A Boolean (style 2) prints `True` or `False`, and a text value
/// ends at its first NUL, as the reference writes them.
fn fieldValue(stream: []const u8, body: usize, end: usize, f: RecordField, buf: []u8, match: bool) ?[]const u8 {
    if (f.fixed) return f.name;
    const at = body + f.offset;
    if (at + fieldWidth(f.style) > end) return null;
    if (isTextLike(f.style)) {
        const len = @as(usize, std.mem.readInt(u32, stream[at..][0..4], .little));
        const off = @as(usize, std.mem.readInt(u32, stream[at + 4 ..][0..4], .little));
        const start = body + off;
        // The strings are laid end to end after the fixed-size area and are bounded by
        // the node, so a length that runs past the end is a misread and not a truncation.
        if (start > end or len > end - start) return null;
        // The value ends at its first NUL. A pop-up field (style 8) stores its chosen value,
        // then a NUL, then its list of choices, and Vectorworks writes the chosen value alone.
        var raw = stream[start .. start + len];
        var k: usize = 0;
        while (k + 2 <= raw.len) : (k += 2) if (raw[k] == 0 and raw[k + 1] == 0) {
            raw = raw[0..k];
            break;
        };
        return utf16ToUtf8(buf, raw);
    }
    return switch (f.style) {
        1, 12, 13, 16, 17, 23, 24, 25, 26, 29, 30 => std.fmt.bufPrint(buf, "{d}", .{std.mem.readInt(i32, stream[at..][0..4], .little)}) catch null,
        // A Boolean, as Vectorworks writes it.
        2 => if (std.mem.readInt(u16, stream[at..][0..2], .little) != 0) "True" else "False",
        28 => std.fmt.bufPrint(buf, "{d}", .{std.mem.readInt(u16, stream[at..][0..2], .little)}) catch null,
        27 => std.fmt.bufPrint(buf, "{d}", .{stream[at]}) catch null,
        // The default export prints a Real with two decimals.
        3, 7, 10, 11, 20, 21, 22 => if (match) realValue(coord(stream, at), f, buf) else std.fmt.bufPrint(buf, "{d:.2}", .{coord(stream, at)}) catch null,
        else => null,
    };
}

/// A Real as the measured Vectorworks references print it, with a decimal comma. Number format 5 is a
/// dimension and prints with 0 decimals: a 'Length' of 7000.0 is `7000`. Every measured
/// reference with format 5 fields is in mm, so the value is not converted. Format 1 prints
/// `f.number[1]` decimals: a 'Cost' or 'Price' field of format 1 with 2 places prints `0,00`.
/// Format 0 prints the shortest form: a 'Factor' of 0.1 prints `0,1`. Style 20 is an angle and
/// ends in `%%d`.
fn realValue(v: f64, f: RecordField, buf: []u8) ?[]const u8 {
    const x = v + 0.0;
    const s = switch (f.number[0]) {
        5 => std.fmt.bufPrint(buf, "{d:.0}", .{x}),
        1 => std.fmt.bufPrint(buf, "{[x]d:.[p]}", .{ .x = x, .p = f.number[1] }),
        else => std.fmt.bufPrint(buf, "{d}", .{x}),
    } catch return null;
    std.mem.replaceScalar(u8, s, '.', ',');
    if (f.style != 20) return s;
    if (s.len + 3 > buf.len) return null;
    @memcpy(buf[s.len..][0..3], "%%d");
    return buf[0 .. s.len + 3];
}

/// Whether field `fl` of format `f` is a title block's 'File Name' and `formats` holds the
/// input's name. The record keeps the name the document had when the title block last
/// updated, such as `Untitled 4`. Vectorworks writes the document's file name there when it
/// exports, extension included: `annotation.title_block.single.vwx`, and the same in a second
/// measured reference.
fn fileNameField(formats: *const Formats, f: RecordFormat, fl: RecordField) bool {
    return formats.doc_name.len != 0 and std.mem.eql(u8, f.name, "Title Block Project Data") and std.mem.eql(u8, fl.name, "File Name");
}

/// Copy `name` into `out` as text a DXF group value can hold: a control character (below 0x20, or
/// 0x7f) is dropped, since a newline would end the value and start a new group, and a byte that
/// is not valid UTF-8 becomes U+FFFD. A file name on Linux can hold both. It stops at the last
/// whole character that fits.
fn printableUtf8(out: []u8, name: []const u8) []const u8 {
    var w: usize = 0;
    var i: usize = 0;
    while (i < name.len) {
        const n = std.unicode.utf8ByteSequenceLength(name[i]) catch 0;
        const decoded: ?u21 = if (n != 0 and i + n <= name.len) std.unicode.utf8Decode(name[i..][0..n]) catch null else null;
        // An invalid byte is replaced alone, and decoding resumes at the next byte.
        i += if (decoded != null) n else 1;
        const cp = decoded orelse 0xFFFD;
        if (cp < 0x20 or cp == 0x7f) continue;
        const len = std.unicode.utf8CodepointSequenceLength(cp) catch return out[0..w];
        if (w + len > out.len) return out[0..w];
        w += std.unicode.utf8Encode(cp, out[w..]) catch return out[0..w];
    }
    return out[0..w];
}

/// The value of field `fl` of record `rec` with format `f`. In the match export an empty field
/// of a plug-in's record takes its value from the plug-in in two cases, as the design-layers
/// reference writes it. 'EntEquipUniversal' 'Device Type' takes the name of the parameter
/// format, `Light Position Obj`. 'Rigging Object Info' 'Total Hung Weight' takes the
/// 'TotalHungWeight' parameter, `0.00 kg`. The Lighting Pipe has no such parameter, and its
/// reference value stays empty.
fn recordValue(stream: []const u8, tree: *const Tree, formats: *const Formats, rec: u32, f: RecordFormat, fl: RecordField, rb: RecordBody, buf: []u8) ?[]const u8 {
    if (fileNameField(formats, f, fl)) return printableUtf8(buf, formats.doc_name);
    const v = fieldValue(stream, rb.body, rb.end, fl, buf, formats.match) orelse return null;
    if (!formats.match or v.len != 0) return v;
    const owner = tree.parent[rec];
    if (owner == Tree.no_node or tree.td[owner] != parametric_node) return v;
    const param = if (std.mem.eql(u8, f.name, "EntEquipUniversal") and std.mem.eql(u8, fl.name, "Device Type"))
        ""
    else if (std.mem.eql(u8, f.name, "Rigging Object Info") and std.mem.eql(u8, fl.name, "Total Hung Weight"))
        "TotalHungWeight"
    else
        return v;
    var it = tree.children(owner);
    while (it.next_()) |j| {
        if (tree.td[j] != 48) continue;
        const ref = std.mem.readInt(u32, stream[tree.off[j] + 80 ..][0..4], .little);
        const pf = formats.get(ref) orelse {
            if (formats.wide.get(ref)) |nm| if (param.len == 0) return nm;
            continue;
        };
        if (!pf.parameters) continue;
        if (param.len == 0) return pf.name;
        const pb = recordBody(stream, tree.off[j]) orelse return v;
        for (pf.fields) |p| if (std.mem.eql(u8, p.name, param)) return fieldValue(stream, pb.body, pb.end, p, buf, true) orelse v;
        return v;
    }
    return v;
}

/// An `ATTRIB`'s or `ATTDEF`'s tag: the field name with trailing spaces stripped, and each
/// remaining space and `/` turned into an underscore. `Rental Company ` becomes
/// `Rental_Company`, and plugin.combined.10's `Phase / Pole` becomes `Phase___Pole`, as its
/// reference writes it. None of the 36,663 ATTRIB and ATTDEF tags of the measured reference
/// DXFs holds a space or a `/`.
fn attributeTag(out: []u8, name: []const u8) []const u8 {
    const t = std.mem.trimEnd(u8, name, " ");
    const n = @min(t.len, out.len);
    for (t[0..n], 0..) |c, i| out[i] = if (c == ' ' or c == '/') '_' else c;
    return out[0..n];
}

test "attributeTag: spaces and slashes become underscores, trailing spaces go" {
    var buf: [64]u8 = undefined;
    try std.testing.expectEqualStrings("Rental_Company", attributeTag(&buf, "Rental Company "));
    try std.testing.expectEqualStrings("Phase___Pole", attributeTag(&buf, "Phase / Pole"));
    try std.testing.expectEqualStrings("V.A.___Watts", attributeTag(&buf, "V.A. / Watts"));
    try std.testing.expectEqualStrings("Unit#-1", attributeTag(&buf, "Unit#-1"));
}

/// Where a record's fields live: the body, the end of the node, and `n`.
const RecordBody = struct { body: usize, end: usize, n: usize };

fn recordBody(stream: []const u8, off: usize) ?RecordBody {
    const size = @as(usize, std.mem.readInt(u32, stream[off..][0..4], .little));
    if (size < min_node_size or off + size > stream.len) return null;
    const n = @as(usize, std.mem.readInt(u16, stream[off + 84 ..][0..2], .little));
    const body = off + 86 + n;
    if (body > off + size) return null;
    return .{ .body = body, .end = off + size, .n = n };
}

/// True when a format's records become `ATTRIB`s.
///
/// A format with fields becomes attributes when its first field is `IFC_UUID`, or when
/// its name does not carry the `NNA` prefix. Two groups drop out that way: the empty
/// formats, and the `NNAMaxon` shader records.
fn keepsAttributes(f: RecordFormat) bool {
    if (f.fields.len == 0) return false;
    if (std.mem.eql(u8, f.fields[0].name, "IFC_UUID")) return true;
    return !std.mem.startsWith(u8, f.name, "NNA");
}

/// The attribute records one instance carries, as node indices, in `ATTRIB` order.
///
/// Two sources, and the order is what the rule is about. The definition's own records
/// come first, in the definition's order, as its first run of record (td48) children.
/// Then the instance's attached records: an attached record whose format the definition
/// already used *replaces* it where it stands, which is how an instance overrides one
/// property set without reordering the rest. On the complete export, an attached record of a
/// format the definition does not carry anywhere among its children writes no ATTRIB, because
/// its block holds no ATTDEF for it. The three instances of ix.mech.repeated-shared-distinct-metadata carry such
/// a record, and the VW 2027 reference writes no ATTRIB for them. In two other measured
/// documents every ATTRIB has an ATTDEF.
///
/// The order is not cosmetic. Reading the attached records in stream order instead of
/// substituting them into the definition's order reproduces the same *set* of attributes
/// and the same count, so it looks right in a summary - and it agrees with the reference
/// on only 518 of 1,004 values. It is the one mistake this function has made.
///
/// Both come from the tree and not from the owner addresses. A container's records hang
/// off a group inside it, so an owner-address walk from the definition finds a different
/// set: on one document it disagrees with the tree on 42 of the 43 instances that carry records.
/// The tree reading is the one that reproduces the reference exactly - 1,004 model and
/// 1,413 block attributes, tag for tag and value for value - so it is the reading used.
///
/// A definition with `every` set takes every record child whose format is not a
/// parameter format. A design-layers reference writes the 'Plant Record' and
/// IFC records of each 'Plant' plug-in as ATTRIBs on its (3D) INSERT, and omits a template
/// 'Plant Record' on a symbol definition (`!plugin`). Those records follow the
/// plug-in's `11 76` children. It writes both IFC records of a cooker hood symbol
/// definition, 64 tags. A record that directly follows a symbol instance child is the record
/// of that instance, not of the plug-in: entertainment.seating_section.single holds 60 seats,
/// each followed by its Event Planning Record, and the reference writes only the plug-in's 2
/// IFC tags. The records of an instance run on through td76 nodes and further records: each seat
/// of a seating section is `15 76 48 10`, and each lighting device holds
/// its lamp as `15 48 48 10`. A Vectorworks DWG export writes the seat records on the seat
/// INSERTs inside the section's block, not on the section's INSERT. A symbol's own records come
/// before its first child that is not a record, a group (td11), a td76 or a td119. A table
/// symbol holds 9 chair instances, each followed by its Event Planning Record, and another
/// symbol holds IFC Discrete Accessory records after its drawing. The reference writes the
/// records of neither.
/// With `inst_idx` equal to `def_idx` the records are the definition's alone.
pub fn attributeRecords(
    gpa: Allocator,
    stream: []const u8,
    tree: *const Tree,
    formats: *const Formats,
    def_idx: u32,
    inst_idx: u32,
    missing_format: *usize,
    every: bool,
) !std.ArrayList(u32) {
    var out = std.ArrayList(u32).empty;
    if (!formats.attributes) return out;
    errdefer out.deinit(gpa);
    var fmt_of = std.AutoHashMapUnmanaged(u32, u32){};
    defer fmt_of.deinit(gpa);

    // Without `every`, the definition's own records are its first run of record (td48)
    // children. The run does not have to start at the first child - a definition's
    // children open with other kinds of node, and in one document they do for every
    // attribute-carrying definition, which is why the run is found by skipping ahead
    // rather than by stopping at the first child that is not a record. Once the run has
    // started, the first child that is not a record does end it. A plug-in's run starts
    // at its first child. Its parameter record follows its `11 76 76 76 76` children, and
    // the reference of plugin.combined.10 writes no ATTRIB for it. With `every`, a symbol
    // skips only td11, td76 and td119 children; those are the nodes that open the
    // attribute-carrying symbols of the documents measured.
    const plugin = tree.td[def_idx] == parametric_node;
    const all = every;
    var started = false;
    var after_instance = false;
    var it = tree.children(def_idx);
    while (it.next_()) |j| {
        const of_instance = after_instance;
        after_instance = tree.td[j] == 15 or (after_instance and (tree.td[j] == 48 or tree.td[j] == 76));
        if (tree.td[j] != 48) {
            if (all) switch (tree.td[j]) {
                11, 76, 119 => continue,
                else => if (plugin) continue else break,
            };
            if (started or plugin) break;
            continue;
        }
        started = true;
        const ref = std.mem.readInt(u32, stream[tree.off[j] + 80 ..][0..4], .little);
        if (!plugin) if (formats.plant) |p| if (p.ref == ref) continue;
        if (all and (of_instance or formats.wide.contains(ref))) continue;
        const f = formats.get(ref) orelse {
            missing_format.* += 1;
            continue;
        };
        if (all and f.parameters) continue;
        if (!keepsAttributes(f)) continue;
        try out.append(gpa, j);
        try fmt_of.put(gpa, j, ref);
    }
    const from_def = out.items.len;
    if (inst_idx == def_idx) return out;

    var sib = tree.next_sibling[inst_idx];
    while (sib != Tree.no_node) : (sib = tree.next_sibling[sib]) {
        const td = tree.td[sib];
        // A record run ends where the next drawing object or the list's terminator
        // begins. Anything else in between is another kind of record and is skipped.
        if (td == 0 or isGraphic(td)) break;
        if (td != 48) continue;
        const ref = std.mem.readInt(u32, stream[tree.off[sib] + 80 ..][0..4], .little);
        if (!plugin) if (formats.plant) |p| if (p.ref == ref) continue;
        const f = formats.get(ref) orelse {
            missing_format.* += 1;
            continue;
        };
        if (!keepsAttributes(f)) continue;
        var replaced = false;
        for (out.items[0..from_def], 0..) |ex, i| {
            if (fmt_of.get(ex) == ref) {
                out.items[i] = sib;
                replaced = true;
                break;
            }
        }
        if (!replaced and carriesFormat(stream, tree, def_idx, ref)) {
            try out.append(gpa, sib);
            try fmt_of.put(gpa, sib, ref);
        }
    }
    return out;
}

/// Whether definition `def_idx` has a record child of format `ref` anywhere among its children.
/// `blockAttdefs` writes an ATTDEF for each such record.
fn carriesFormat(stream: []const u8, tree: *const Tree, def_idx: u32, ref: u32) bool {
    var it = tree.children(def_idx);
    while (it.next_()) |j| {
        if (tree.td[j] == 48 and tree.off[j] + 84 <= stream.len and std.mem.readInt(u32, stream[tree.off[j] + 80 ..][0..4], .little) == ref) return true;
    }
    return false;
}

/// Whether group `gi` carries records of its own: its first child after the leading `76` children
/// is a record. A record that follows a drawn member belongs to that member. In one
/// document, 'Stair (3D)' holds the one group whose records come first, and its reference writes 38 ATTRIBs
/// on that group's INSERT. The 14 groups of its 'Section-Elevation Line' plug-ins hold records
/// only after a td5 and a td6 member, and the reference writes no ATTRIB for them.
pub fn groupOwnsRecords(tree: *const Tree, gi: u32) bool {
    var it = tree.children(gi);
    while (it.next_()) |j| {
        if (tree.td[j] != 76) return tree.td[j] == 48;
    }
    return false;
}

test "groupOwnsRecords: a record right after the leading 76 children is the group's, and a record after a member is not" {
    var off = [_]usize{0} ** 5;
    var td = [_]u8{ 11, 76, 48, 5, 48 };
    var parent = [_]u32{ Tree.no_node, 0, 0, 0, 0 };
    var first = [_]u32{ 1, Tree.no_node, Tree.no_node, Tree.no_node, Tree.no_node };
    var next = [_]u32{ Tree.no_node, 2, 3, 4, Tree.no_node };
    const tree = Tree{ .off = &off, .td = &td, .parent = &parent, .first_child = &first, .next_sibling = &next };
    try std.testing.expect(groupOwnsRecords(&tree, 0));
    next[1] = 3;
    try std.testing.expect(!groupOwnsRecords(&tree, 0));
    first[0] = Tree.no_node;
    try std.testing.expect(!groupOwnsRecords(&tree, 0));
}

/// What one instance's attributes produced.
pub const AttribStats = struct { written: usize = 0, unprinted: usize = 0 };

/// Write one `ATTRIB` per field of every record the instance carries.
///
/// The tag and the value are the exact part: for one document this reproduces the reference's
/// 1,004 model-space and 1,413 block attributes, tag for tag and value for value, in
/// order.
///
/// Every attribute of one instance goes at the point `tx`, `ty`, `tz` with a height of
/// 0.18 mm. The export passes `attribAnchor`. The height is not stored: it is the same
/// in a metre document and a centimetre one.
pub fn writeAttribs(
    w: anytype,
    stream: []const u8,
    tree: *const Tree,
    recs: []const u32,
    formats: *const Formats,
    insert_handle: u32,
    layer: []const u8,
    tx: f64,
    ty: f64,
    tz: f64,
    height: f64,
    gen: *HandleGen,
    stats: *AttribStats,
) !void {
    var buf: [4096]u8 = undefined;
    for (recs) |rec| {
        const off = tree.off[rec];
        const f = formats.get(std.mem.readInt(u32, stream[off + 80 ..][0..4], .little)) orelse continue;
        const rb = recordBody(stream, off) orelse continue;
        for (f.fields) |fl| {
            var tagbuf: [64]u8 = undefined;
            const tag = attributeTag(&tagbuf, fl.name);
            if (tag.len == 0) continue;
            const v = recordValue(stream, tree, formats, rec, f, fl, rb, &buf) orelse {
                stats.unprinted += 1;
                continue;
            };
            // An attribute is on layer 0 in the reference - all 2,417 of them, whatever
            // layer their instance is on. With `--classes-as-layers` it is on the layer of its
            // INSERT: all 1,276 ATTRIBs of the rosetta references exported that way.
            // Group 70 = 1 is the invisible flag. Vectorworks draws no record field, and
            // its DWGs flag all 15,321 ATTRIBs of the corpus with 1.
            try w.print("0\nATTRIB\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\n{s}\n100\nAcDbText\n" ++
                "10\n{d:.6}\n20\n{d:.6}\n30\n{d:.6}\n40\n{d:.6}\n1\n{s}\n7\nStandard\n" ++
                "100\nAcDbAttribute\n2\n{s}\n70\n1\n73\n0\n", .{
                gen.take(), insert_handle, layer, tx, ty, tz, height, v, tag,
            });
            stats.written += 1;
        }
    }
}

/// Write the `ATTDEF`s of block `b` from the records of definition `di[0]` and instance `di[1]`.
/// They share the lower-left corner of the definition's 2D box at +112 and +120. A lamp
/// symbol with an empty box there holds its point at +180 and +188.
pub fn blockAttdefs(w: anytype, gpa: Allocator, stream: []const u8, tree: *const Tree, formats: *const Formats, missing_format: *usize, b: *const BlockDef, di: [2]u32, layer: []const u8, k: f64, gen: *HandleGen) !usize {
    const inst = if (tree.td[di[0]] == parametric_node) di[1] else di[0];
    var recs = try attributeRecords(gpa, stream, tree, formats, di[0], inst, missing_format, true);
    defer recs.deinit(gpa);
    const p = attdefPoint(stream, tree, di[0]) orelse return 0;
    return writeAttdefs(w, stream, tree, recs.items, formats, b.record_handle, layer, p[0] * k, p[1] * k, attrib_height_mm * k, gen);
}

fn attdefPoint(stream: []const u8, tree: *const Tree, def: u32) ?[2]f64 {
    const off = tree.off[def];
    if (off + 196 > stream.len) return null;
    const p = [2]f64{ coord(stream, off + 112), coord(stream, off + 120) };
    if (@abs(p[0]) < 1e300 and @abs(p[1]) < 1e300) return p;
    return .{ coord(stream, off + 180), coord(stream, off + 188) };
}

/// The ATTDEF point of definition `def` placed by `pl`, in export units. All 1,320 ATTRIBs of
/// the rosetta references and all 2,417 of one larger document sit at this point of their INSERT.
pub fn attribAnchor(stream: []const u8, tree: *const Tree, def: ?u32, pl: Placement) [3]f64 {
    const a = (if (def) |d| attdefPoint(stream, tree, d) else null) orelse [2]f64{ 0, 0 };
    var p: [3]f64 = undefined;
    for (0..3) |j| p[j] = (pl.t[j] + a[0] * pl.m[j] + a[1] * pl.m[3 + j]) * pl.k;
    return p;
}

test "attribAnchor: the ATTDEF point of the definition goes through the rotated, scaled placement and k, and a null definition gives the insertion point" {
    var stream = [_]u8{0} ** 400;
    std.mem.writeInt(u64, stream[112..][0..8], @bitCast(@as(f64, 3)), .little);
    std.mem.writeInt(u64, stream[120..][0..8], @bitCast(@as(f64, 5)), .little);
    std.mem.writeInt(u64, stream[200 + 112 ..][0..8], @bitCast(std.math.inf(f64)), .little);
    std.mem.writeInt(u64, stream[200 + 180 ..][0..8], @bitCast(@as(f64, 1)), .little);
    std.mem.writeInt(u64, stream[200 + 188 ..][0..8], @bitCast(@as(f64, 1)), .little);
    var off = [_]usize{ 0, 200 };
    var td = [_]u8{ 16, 16 };
    var links = [_]u32{Tree.no_node} ** 2;
    const tree = Tree{ .off = &off, .td = &td, .parent = &links, .first_child = &links, .next_sibling = &links };
    const pl = Placement{ .parent = null, .child = 0, .m = .{ 0, 2, 0, -2, 0, 0, 0, 0, 2 }, .t = .{ 10, 20, 1 }, .k = 10 };
    try std.testing.expectEqual([3]f64{ 0, 260, 10 }, attribAnchor(&stream, &tree, 0, pl));
    try std.testing.expectEqual([3]f64{ 80, 220, 10 }, attribAnchor(&stream, &tree, 1, pl));
    try std.testing.expectEqual([3]f64{ 100, 200, 10 }, attribAnchor(&stream, &tree, null, pl));
}

/// The ATTDEF point of definition `def` in the OCS of an INSERT with fields `f`, in export
/// units, at the INSERT's elevation. One reference writes all 233 model-space ATTRIBs
/// there; each of their INSERTs is on a turned layer, with a tilted extrusion normal.
pub fn attribOcsPoint(stream: []const u8, tree: *const Tree, def: ?u32, f: FullPlacement, k: f64) [3]f64 {
    const a = (if (def) |d| attdefPoint(stream, tree, d) else null) orelse [2]f64{ 0, 0 };
    const r = f.rot_deg * std.math.pi / 180.0;
    const x = f.s[0] * a[0] * k;
    const y = f.s[1] * a[1] * k;
    return .{ f.ins[0] + @cos(r) * x - @sin(r) * y, f.ins[1] + @sin(r) * x + @cos(r) * y, f.ins[2] };
}

/// Write one `ATTDEF` per field of `recs` on `layer` at `x`, `y`, and return the count. A
/// design-layers reference writes the same tags as the `ATTRIB`s of every `INSERT` of the block,
/// in all 191 blocks of one document that hold `ATTDEF`s. The default value is the field value of the instance,
/// and colour 0 is ByBlock.
fn writeAttdefs(w: anytype, stream: []const u8, tree: *const Tree, recs: []const u32, formats: *const Formats, owner: u32, layer: []const u8, x: f64, y: f64, height: f64, gen: *HandleGen) !usize {
    var buf: [4096]u8 = undefined;
    var n: usize = 0;
    for (recs) |rec| {
        const off = tree.off[rec];
        const f = formats.get(std.mem.readInt(u32, stream[off + 80 ..][0..4], .little)) orelse continue;
        const rb = recordBody(stream, off) orelse continue;
        for (f.fields) |fl| {
            var tagbuf: [64]u8 = undefined;
            const tag = attributeTag(&tagbuf, fl.name);
            if (tag.len == 0) continue;
            const v = recordValue(stream, tree, formats, rec, f, fl, rb, &buf) orelse continue;
            try w.print("0\nATTDEF\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\n{s}\n62\n0\n100\nAcDbText\n" ++
                "10\n{d:.6}\n20\n{d:.6}\n30\n0.0\n40\n{d:.6}\n1\n{s}\n" ++
                "100\nAcDbAttributeDefinition\n3\n\n2\n{s}\n70\n1\n280\n0\n71\n1\n72\n0\n11\n0.0\n21\n0.0\n31\n0.0\n", .{
                gen.take(), owner, layer, x, y, height, v, tag,
            });
            n += 1;
        }
    }
    return n;
}

/// The `INSERT` of a plug-in object. A plug-in object (td86) stores the same matrix and
/// translation as a symbol instance (td15), 90 bytes later, as measured on the corpus.
pub fn writePluginInsert(w: anytype, stream: []const u8, off: usize, b: *const BlockDef, layer: []const u8, gen: *HandleGen, k: f64, owner: u32, plan: *PlanStats) !?u32 {
    return writeSymbolInsert(w, placementOf(stream, off + 240, off + 312, k), b, layer, gen, false, owner, plan);
}

pub fn writeInsertPlaced(
    w: anytype,
    p: Placement,
    block: []const u8,
    layer: []const u8,
    gen: *HandleGen,
    has_attribs: bool,
    owner: u32,
) !u32 {
    var d = decompose(p.m);
    d.rot_deg = positiveDegrees(d.rot_deg, 6);
    // The insertion point is a length and scales; the matrix-derived rotation and
    // scale factors are not and must not.
    const tx = p.t[0] * p.k;
    const ty = p.t[1] * p.k;
    const tz = p.t[2] * p.k;
    // 43 is the length of the z row. A z scale within 1e-9 of 1 keeps the text `1.0` that
    // every instance without a stored scale writes. Any other z scale is written in full,
    // because 6 decimals turn 1 + 5e-8 into 1.000000 and move a point at z = 1e4 by 5e-4.
    var sz_buf: [32]u8 = undefined;
    const sz_len = len3(p.m[6..9].*);
    const sz = if (@abs(sz_len - 1) <= 1e-9) "1.0" else std.fmt.bufPrint(&sz_buf, "{d}", .{sz_len}) catch "1.0";
    const handle = gen.take();
    // Group 66 declares that ATTRIB records follow before SEQEND, so it is written only when
    // they follow: 66 without the records makes the file unreadable, and ezdxf rejects the
    // whole document with "Expected DXF entity INSERT or SEQEND".
    if (has_attribs) {
        try w.print("0\nINSERT\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\n{s}\n6\nByLayer\n370\n-3\n62\n256\n" ++
            "100\nAcDbBlockReference\n66\n1\n2\n{s}\n10\n{d:.6}\n20\n{d:.6}\n30\n{d:.6}\n" ++
            "41\n{d:.6}\n42\n{d:.6}\n43\n{s}\n50\n{d:.6}\n", .{
            handle, owner, layer, block, tx, ty, tz, d.sx, d.sy, sz, d.rot_deg,
        });
    } else {
        try w.print("0\nINSERT\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\n{s}\n6\nByLayer\n370\n-3\n62\n256\n" ++
            "100\nAcDbBlockReference\n2\n{s}\n10\n{d:.6}\n20\n{d:.6}\n30\n{d:.6}\n" ++
            "41\n{d:.6}\n42\n{d:.6}\n43\n{s}\n50\n{d:.6}\n", .{
            handle, owner, layer, block, tx, ty, tz, d.sx, d.sy, sz, d.rot_deg,
        });
    }
    return handle;
}

/// `deg` in [0, 360) as it prints with `decimals` places, as every reference writes an INSERT's
/// rotation: atan2 gives -180 to 180, and the references write 212.5 where that is -147.5. A
/// value from -1e-9 to 0, negative zero included, is 0 (it would
/// otherwise print -0.000000), and a result that would print as 360 is 0.
fn positiveDegrees(deg: f64, comptime decimals: u8) f64 {
    const r = if (deg < -1e-9) deg + 360 else if (deg <= 0) 0 else deg;
    return if (r >= 360 - 0.5 * std.math.pow(f64, 10, -@as(f64, decimals))) 0 else r;
}

/// The `INSERT` of an instance of a block on the `full` plan path, with the extrusion normal
/// and OCS insertion point of `f`. The rotation is written in [0, 360) (`positiveDegrees`).
pub fn writeInsertFull(
    w: anytype,
    f: FullPlacement,
    block: []const u8,
    layer: []const u8,
    gen: *HandleGen,
    has_attribs: bool,
    owner: u32,
) !u32 {
    const handle = gen.take();
    const rot = positiveDegrees(f.rot_deg, 12);
    try w.print("0\nINSERT\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\n{s}\n6\nByLayer\n370\n-3\n62\n256\n" ++
        "100\nAcDbBlockReference\n", .{ handle, owner, layer });
    if (has_attribs) try w.writeAll("66\n1\n");
    try w.print("2\n{s}\n10\n{d:.9}\n20\n{d:.9}\n30\n{d:.9}\n41\n{d:.12}\n42\n{d:.12}\n43\n{d:.12}\n50\n{d:.12}\n" ++
        "210\n{d:.15}\n220\n{d:.15}\n230\n{d:.15}\n", .{
        block, f.ins[0], f.ins[1], f.ins[2], f.s[0], f.s[1], f.s[2], rot, f.n[0], f.n[1], f.n[2],
    });
    return handle;
}

/// The DIMENSION kinds of a td63 dimension header, by the u16 at +156.
const DimensionKind = enum(u16) { linear = 0, radial = 3, diameter = 4, angular = 5 };

/// The kind of td63 `e`, or null for a kind the writer leaves to its group.
pub fn dimensionKind(stream: []const u8, e: Edge) ?DimensionKind {
    if (e.size < 198) return null;
    return std.enums.fromInt(DimensionKind, std.mem.readInt(u16, stream[e.off + 156 ..][0..2], .little));
}

/// The arc that an angular td63 measures: its vertex, its radius, and the measured side as a
/// start angle and a sweep, in degrees counter-clockwise from +x.
const Angular = struct {
    v: [2]f64,
    r: f64,
    start: f64,
    sweep: f64,

    /// The point at distance `d` from the vertex, halfway along the measured side.
    pub fn mid(a: Angular, d: f64) [2]f64 {
        const t = std.math.degreesToRadians(a.start + a.sweep / 2);
        return .{ a.v[0] + d * @cos(t), a.v[1] + d * @sin(t) };
    }
};

/// The `Angular` of td63 `i`, or null when it is no angular dimension or its children do not
/// give one. The record stores no vertex: its td6 arcs must share a centre, which is the vertex,
/// and a radius equal to the f64 at +190. The td10 text picks the measured side, from p1 to p2
/// or from p2 to p1 counter-clockwise, and must match exactly one of them. The cached arcs do
/// not draw that side: annotation.dimension.angular caches 296.8 to 90 and 206.8 to 0 degrees,
/// while its text and reference measure 270 degrees from 90 to 0.
pub fn angularDimension(stream: []const u8, tree: *const Tree, i: u32, k: f64) ?Angular {
    const off = tree.off[i];
    if (dimensionKind(stream, .{ .owner = 0, .off = off, .td = 63, .size = std.mem.readInt(u32, stream[off..][0..4], .little) }) != .angular) return null;
    const r = coord(stream, off + 190);
    var v: ?[2]f64 = null;
    var text: ?DegreesText = null;
    var it = tree.walk(i);
    while (it.next_()) |c| {
        const o = tree.off[c];
        const size = std.mem.readInt(u32, stream[o..][0..4], .little);
        switch (tree.td[c]) {
            6 => {
                const a = arcGeom(stream, o, size, 1) orelse return null;
                if (!sameCoord(a.r, r)) return null;
                if (v) |p| {
                    if (!sameCoord(p[0], a.cx) or !sameCoord(p[1], a.cy)) return null;
                } else v = .{ a.cx, a.cy };
            },
            10 => {
                if (text != null) return null;
                text = degreesText(stream, .{ .owner = 0, .off = o, .td = 10, .size = size }) orelse return null;
            },
            else => {},
        }
    }
    const c = v orelse return null;
    const t = text orelse return null;
    const a1 = std.math.radiansToDegrees(std.math.atan2(coord(stream, off + 158) - c[1], coord(stream, off + 166) - c[0]));
    const a2 = std.math.radiansToDegrees(std.math.atan2(coord(stream, off + 174) - c[1], coord(stream, off + 182) - c[0]));
    const s = @mod(a2 - a1, 360.0);
    if (!(s > 0)) return null;
    const forward = t.matches(s);
    if (forward == t.matches(360 - s)) return null;
    return .{
        .v = .{ c[0] * k, c[1] * k },
        .r = r * k,
        .start = @mod(if (forward) a1 else a2, 360.0),
        .sweep = if (forward) s else 360 - s,
    };
}

/// A number of degrees that a td10 text states: digits with at most one decimal separator,
/// and an optional degree sign at the end.
const DegreesText = struct {
    value: f64,
    decimals: usize,

    pub fn matches(d: DegreesText, deg: f64) bool {
        const half = 0.5 * std.math.pow(f64, 10, -@as(f64, @floatFromInt(d.decimals)));
        return @abs(d.value - deg) <= half * (1 + 1e-9);
    }
};

fn degreesText(stream: []const u8, text: Edge) ?DegreesText {
    if (text.size < 262 or text.off + text.size > stream.len) return null;
    var n = @as(usize, std.mem.readInt(u16, stream[text.off + 166 ..][0..2], .little));
    if (n == 0 or n > 32 or text.size < 262 + 2 * n) return null;
    const chars = text.off + text.size - 2 * n;
    if (std.mem.readInt(u16, stream[chars + 2 * (n - 1) ..][0..2], .little) == 0xb0) n -= 1;
    var buf: [32]u8 = undefined;
    var decimals: ?usize = null;
    for (0..n) |j| {
        const ch = std.mem.readInt(u16, stream[chars + 2 * j ..][0..2], .little);
        switch (ch) {
            '0'...'9' => {
                buf[j] = @intCast(ch);
                if (decimals) |*d| d.* += 1;
            },
            '.', ',' => {
                if (decimals != null) return null;
                decimals = 0;
                buf[j] = '.';
            },
            else => return null,
        }
    }
    const value = std.fmt.parseFloat(f64, buf[0..n]) catch return null;
    return .{ .value = value, .decimals = decimals orelse 0 };
}

/// The DIMENSION of td63 at `off`, drawn by block `block`. The record stores the points y
/// first: p1 at +158, p2 at +174, and the offset of a linear dimension line at +190. A
/// linear dimension measures along x, as every linear td63 of the corpus does. The text
/// point 11 is the middle of the dimension line. An angular dimension puts 10 halfway along its
/// arc, and 11 beyond it by the text gap at +230.
pub fn writeDimension(w: anytype, stream: []const u8, tree: *const Tree, off: usize, block: []const u8, k: f64, layer: []const u8, gen: *HandleGen, owner: u32) !u32 {
    const kind = dimensionKind(stream, .{ .owner = 0, .off = off, .td = 63, .size = 198 }).?;
    const d = struct {
        pub fn at(s: []const u8, o: usize) f64 {
            return @bitCast(std.mem.readInt(u64, s[o..][0..8], .little));
        }
    }.at;
    const p1 = [2]f64{ d(stream, off + 166) * k, d(stream, off + 158) * k };
    const p2 = [2]f64{ d(stream, off + 182) * k, d(stream, off + 174) * k };
    const ang = if (kind == .angular) angularDimension(stream, tree, tree.by_off.get(off).?, k).? else null;
    const p10 = if (ang) |a| a.mid(a.r) else dimensionLinePoint(stream, off, k);
    const p11: [2]f64 = if (ang) |a| a.mid(a.r + d(stream, off + 230) * k) else .{ (p10[0] + p2[0]) / 2, if (kind == .linear) p10[1] else (p1[1] + p2[1]) / 2 };
    const handle = gen.take();
    try w.print("0\nDIMENSION\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\n{s}\n6\nByLayer\n370\n-3\n62\n256\n" ++
        "100\nAcDbDimension\n280\n0\n2\n{s}\n", .{ handle, owner, layer, block });
    const flags: u16 = switch (kind) {
        .linear => 160,
        .radial => 164,
        .diameter => 163,
        .angular => 165,
    };
    const length = if (ang) |a| std.math.degreesToRadians(a.sweep) else dimensionLength(stream, off, k).?;
    try w.print("10\n{d:.9}\n20\n{d:.9}\n30\n0.0\n11\n{d:.9}\n21\n{d:.9}\n31\n0.0\n70\n{d}\n71\n5\n42\n{d:.9}\n3\nStandard\n", .{
        p10[0], p10[1], p11[0], p11[1], flags, length,
    });
    switch (kind) {
        .linear => try w.print("100\nAcDbAlignedDimension\n13\n{d:.9}\n23\n{d:.9}\n33\n0.0\n14\n{d:.9}\n24\n{d:.9}\n34\n0.0\n100\nAcDbRotatedDimension\n", .{ p2[0], p2[1], p1[0], p1[1] }),
        .radial, .diameter => try w.print("100\n{s}\n15\n{d:.9}\n25\n{d:.9}\n35\n0.0\n40\n0.0\n", .{ if (kind == .radial) "AcDbRadialDimension" else "AcDbDiametricDimension", p2[0], p2[1] }),
        .angular => try w.print("100\nAcDb3PointAngularDimension\n13\n{d:.9}\n23\n{d:.9}\n33\n0.0\n14\n{d:.9}\n24\n{d:.9}\n34\n0.0\n15\n{d:.9}\n25\n{d:.9}\n35\n0.0\n", .{ p1[0], p1[1], p2[0], p2[1], ang.?.v[0], ang.?.v[1] }),
    }
    return handle;
}

/// Point 10 of the DIMENSION of td63 at `off`: p1, moved by the offset of a linear dimension line.
fn dimensionLinePoint(stream: []const u8, off: usize, k: f64) [2]f64 {
    const p1 = [2]f64{ coord(stream, off + 166) * k, coord(stream, off + 158) * k };
    if (dimensionKind(stream, .{ .owner = 0, .off = off, .td = 63, .size = 198 }) != .linear) return p1;
    return .{ p1[0], p1[1] + coord(stream, off + 190) * k };
}

/// The POINTs on layer Defpoints that the reference `*D` blocks hold: 13, 14 and 10 of a
/// linear dimension, 15 and 10 of a radial or diameter one, and 15, 14, 13 and 10 of an angular
/// one. Point 14 holds $EXTMIN y of annotation.dimension.linear.
pub fn writeDefpoints(w: anytype, stream: []const u8, tree: *const Tree, off: usize, k: f64, gen: *HandleGen, owner: u32, bbox: *[4]f64, ext: ?*ExtRec, world: *[4]f64) !usize {
    const kind = dimensionKind(stream, .{ .owner = 0, .off = off, .td = 63, .size = 198 }) orelse return 0;
    const p1 = [2]f64{ coord(stream, off + 166) * k, coord(stream, off + 158) * k };
    const p2 = [2]f64{ coord(stream, off + 182) * k, coord(stream, off + 174) * k };
    const p10 = dimensionLinePoint(stream, off, k);
    const linear = [_][2]f64{ p2, p1, p10 };
    const radial = [_][2]f64{ p2, p10 };
    var angular: [4][2]f64 = undefined;
    const pts: []const [2]f64 = switch (kind) {
        .linear => &linear,
        .radial, .diameter => &radial,
        .angular => blk: {
            const a = angularDimension(stream, tree, tree.by_off.get(off) orelse return 0, k) orelse return 0;
            angular = .{ a.v, p2, p1, a.mid(a.r) };
            break :blk &angular;
        },
    };
    for (pts) |q| {
        try w.print("0\nPOINT\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\nDefpoints\n62\n0\n100\nAcDbPoint\n10\n{d:.9}\n20\n{d:.9}\n30\n0.0\n", .{ gen.take(), owner, q[0], q[1] });
        try growRec(bbox, ext, q[0], q[1]);
        bboxGrow(world, q[0], q[1]);
    }
    return pts.len;
}

/// The marker block that Vectorworks writes at each end of a linear dimension line, by the
/// dimension standard in byte 586 of td63. The byte is 1 in every reference with VW_SLASH and 5
/// in annotation.dimension.standard, which writes VW_FILLEDARROW. `size` is the marker's size in
/// mm at layer scale 1: 1/8 in, times 181/256 for the slash. `insert` is the ratio of the INSERT
/// scale to it: VW_SLASH is inserted at its size, and the block of VW_FILLEDARROW is 256/181
/// long, so its INSERT takes 181/256 of the size and the arrow is drawn `size` long.
const DimMarker = struct { name: []const u8, size: f64, insert: f64 = 1 };

/// The length of the VW_FILLEDARROW block as the references of the slash standard define it.
/// A document whose first dimension with markers uses the arrow standard defines it 1 long
/// instead: annotation.dimension.standard writes the arrow (-1, ±0.267949) inserted at 158.75,
/// where the others write (-1.414365, ±0.378978) at 112.2412. The drawn arrow is the same, so
/// each INSERT takes the drawn length over the block's length (`arrowScale`).
pub const filled_arrow_length = 256.0 / 181.0;

/// The INSERT scale that draws a VW_FILLEDARROW `drawn` long from a block `body` long.
pub fn arrowScale(drawn: f64, body: f64) f64 {
    return drawn / body;
}

pub fn dimensionMarker(stream: []const u8, off: usize) ?DimMarker {
    if (std.mem.readInt(u32, stream[off..][0..4], .little) < 590) return null;
    return switch (stream[off + 586]) {
        1 => .{ .name = "VW_SLASH", .size = 3.175 * 181.0 / 256.0 },
        5 => .{ .name = "VW_FILLEDARROW", .size = 3.175, .insert = 181.0 / 256.0 },
        else => null,
    };
}

/// The markers of a horizontal linear td63, in stream units. `s` is the marker size at the
/// layer scale. With `outside` the markers sit outside the line and point in. The references
/// put them outside for a length of 41.5 and 40 at s 112.24, and inside for 381 at s 2.24 and
/// for 2000 at s 112.24. The rule `length < 2 s` is a guess that fits these cases.
pub const DimEnds = struct {
    marker: DimMarker,
    s: f64,
    p1: f64,
    p2: f64,
    y: f64,
    outside: bool,
    /// A radial or diameter td63: one arrow at p2 pointing to p1, and one line out from p2 + s.
    /// See `radialEnds`.
    radial: bool = false,
};

/// The marker and line of a horizontal radial or diameter td63. Whatever its marker byte, the
/// reference of annotation.dimension.radial writes one VW_FILLEDARROW at the arc point p2,
/// pointing to p1, at the slash size: its two td63 store marker 1, and both *D blocks insert the
/// arrow at 112.2412, 3.175 x 181/256 x layer scale 50. The dimension line then starts at p2 + s.
/// The text and the line's far end are not placed as the reference does: two cases do not give
/// the rule for the text box.
pub fn radialEnds(stream: []const u8, off: usize, layer_scale: f64) ?DimEnds {
    _ = dimensionMarker(stream, off) orelse return null;
    if (!(layer_scale > 0) or !std.math.isFinite(layer_scale)) return null;
    const y = coord(stream, off + 158);
    if (!sameCoord(y, coord(stream, off + 174))) return null;
    const m = DimMarker{ .name = "VW_FILLEDARROW", .size = 3.175 * 181.0 / 256.0 };
    return .{ .marker = m, .s = m.size * layer_scale, .p1 = coord(stream, off + 166), .p2 = coord(stream, off + 182), .y = y, .outside = true, .radial = true };
}

pub fn dimensionEnds(stream: []const u8, off: usize, layer_scale: f64) ?DimEnds {
    const m = dimensionMarker(stream, off) orelse return null;
    if (!(layer_scale > 0) or !std.math.isFinite(layer_scale)) return null;
    const p1 = coord(stream, off + 166);
    const p2 = coord(stream, off + 182);
    const s = m.size * layer_scale;
    return .{ .marker = m, .s = s, .p1 = p1, .p2 = p2, .y = coord(stream, off + 158) + coord(stream, off + 190), .outside = @abs(p2 - p1) < 2 * s };
}

/// What a td2 of a dimension with markers writes. The dimension line runs from p1 to p2.
/// Vectorworks trims it by `s` at each end when the markers sit inside. A leader is collinear
/// and runs out from p1 or p2. Vectorworks drops it when the markers sit inside. Otherwise it
/// writes it from s to 2 s out from its end.
const DimLine = union(enum) { keep, drop, x: [2]f64 };

pub fn dimensionLine(stream: []const u8, e: Edge, d: DimEnds) DimLine {
    if (e.td != 2 or e.size != 140) return .keep;
    if (!sameCoord(coord(stream, e.off + 104), d.y) or !sameCoord(coord(stream, e.off + 120), d.y)) return .keep;
    const x = [2]f64{ coord(stream, e.off + 112), coord(stream, e.off + 128) };
    const dir: f64 = if (d.p2 >= d.p1) 1 else -1;
    if (d.radial) {
        // The short stored piece that ends at p2 goes; a piece out beyond p2 starts at p2 + s.
        for (0..2) |i| if (sameCoord(x[i], d.p2)) return .drop;
        if ((x[0] - d.p2) * dir <= 0 or (x[1] - d.p2) * dir <= 0) return .keep;
        var t = x;
        const near: usize = if ((x[0] - x[1]) * dir < 0) 0 else 1;
        t[near] = d.p2 + dir * d.s;
        return .{ .x = t };
    }
    if ((sameCoord(x[0], d.p1) and sameCoord(x[1], d.p2)) or (sameCoord(x[0], d.p2) and sameCoord(x[1], d.p1))) {
        if (d.outside) return .keep;
        var t = x;
        for (&t) |*v| v.* += if (sameCoord(v.*, d.p1)) dir * d.s else -dir * d.s;
        return .{ .x = t };
    }
    for ([2]f64{ d.p1, d.p2 }, [2]f64{ -dir, dir }) |p, out| {
        for (0..2) |i| {
            if (!sameCoord(x[i], p) or (x[1 - i] - p) * out <= 0) continue;
            if (!d.outside) return .drop;
            var t: [2]f64 = undefined;
            t[i] = p + out * d.s;
            t[1 - i] = p + out * 2 * d.s;
            return .{ .x = t };
        }
    }
    return .keep;
}

/// The INSERTs of the markers of `d`, at p2 first as the references write them. The references
/// put them on the class layer of the dimension, as its line and text.
/// `arrow_body` is the length of the document's VW_FILLEDARROW block.
pub fn writeDimensionMarkers(w: anytype, d: DimEnds, layer: []const u8, k: f64, arrow_body: f64, gen: *HandleGen, owner: u32) !void {
    const dir: f64 = if (d.p2 >= d.p1) 1 else -1;
    const away_p2 = dir > 0;
    const sc = if (std.mem.eql(u8, d.marker.name, "VW_FILLEDARROW"))
        arrowScale(d.s * k * d.marker.insert * filled_arrow_length, arrow_body)
    else
        d.s * k * d.marker.insert;
    for ([2]f64{ d.p2, d.p1 }, [2]bool{ away_p2, !away_p2 }, 0..) |p, right, i| {
        if (d.radial and i == 1) break;
        const rot0 = right != d.outside;
        try w.print("0\nINSERT\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\n{s}\n62\n0\n100\nAcDbBlockReference\n2\n{s}\n" ++
            "10\n{d:.9}\n20\n{d:.9}\n30\n0.0\n41\n{d:.9}\n42\n{d:.9}\n43\n{d:.9}\n", .{ gen.take(), owner, layer, d.marker.name, p * k, d.y * k, sc, sc, sc });
        if (!rot0) try w.writeAll("50\n180.0\n");
    }
}

/// The arc of angular dimension `a` on its measured side: from `start` through `sweep`, about the
/// vertex at the dimension's radius. The arcs the dimension stores do not draw that side:
/// annotation.dimension.angular stores 296.8 to 90 and 206.8 to 0 degrees, the 90 degrees between
/// its lines, while its text measures 270. Its reference draws three arcs, 90.0016 to 270.0008,
/// 179.9992 to 359.9984 and 90 to 0, whose union is this one arc, 90 to 0. It is ByBlock, 62 0, as
/// everything in a `*D` block.
pub fn writeAngularArc(w: anytype, a: Angular, layer: []const u8, lw: i16, gen: *HandleGen, owner: u32) !void {
    try w.print("0\nARC\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\n{s}\n6\nByLayer\n370\n{d}\n", .{ gen.take(), owner, layer, lw });
    try writePen(w, by_block);
    try w.print("100\nAcDbCircle\n10\n{d:.6}\n20\n{d:.6}\n30\n0.0\n40\n{d:.6}\n100\nAcDbArc\n50\n{d:.9}\n51\n{d:.9}\n", .{
        a.v[0], a.v[1], a.r, @mod(a.start, 360.0), @mod(a.start + a.sweep, 360.0),
    });
}

/// The two arrows of angular dimension `a`, VW_FILLEDARROW at `scale`, at the ends of the
/// measured arc, from its start. Each points out along the radius, rotated by its end point's
/// angle. A one-case fit: the reference of annotation.dimension.angular, a td63 of marker 1,
/// writes them at (0, 25) and (25, 0), scale 112.2412 (the slash size, as for a radial
/// td63), rotated 90.000405 and 359.999595 degrees. The 0.000405 degrees are not written: no
/// rule for them is known.
pub fn writeAngularMarkers(w: anytype, a: Angular, scale: f64, layer: []const u8, gen: *HandleGen, owner: u32) !void {
    for ([2]f64{ a.start, a.start + a.sweep }) |deg| {
        // From the angle in [0, 360): sin 360 degrees is -2.4e-16, which writes y -0.000000.
        const rot = @mod(deg, 360.0);
        const t = std.math.degreesToRadians(rot);
        try w.print("0\nINSERT\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\n{s}\n62\n0\n100\nAcDbBlockReference\n2\nVW_FILLEDARROW\n" ++
            "10\n{d:.9}\n20\n{d:.9}\n30\n0.0\n41\n{d:.9}\n42\n{d:.9}\n43\n{d:.9}\n", .{ gen.take(), owner, layer, a.v[0] + a.r * @cos(t), a.v[1] + a.r * @sin(t), scale, scale, scale });
        if (rot != 0) try w.print("50\n{d:.9}\n", .{rot});
    }
}

/// The pen of everything in a marker block: ByBlock, 62 0, as the references write the slash and
/// the arrow, so a marker takes the colour of its INSERT.
const by_block = Pen{ .vw = 0, .aci = 0, .rgb = null };

/// The body of marker block `name`, as the references define it. The slash is a stroke at 45
/// degrees over a tick of the dimension line. The arrow is a closed triangle with a solid fill,
/// `arrow_body` long and 15 degrees to each side: 256/181 as annotation.dimension.units_1_1.mm
/// writes it, or 1 as annotation.dimension.standard does (`filled_arrow_length`).
pub fn writeMarkerBody(w: anytype, name: []const u8, arrow_body: f64, gen: *HandleGen, owner: u32) !void {
    var nn: usize = 0;
    if (std.mem.eql(u8, name, "VW_SLASH")) {
        try w.print("0\nLINE\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\n0\n6\nByBlock\n62\n0\n370\n-2\n100\nAcDbLine\n" ++
            "10\n{d:.16}\n20\n0.0\n30\n0.0\n11\n-1.0\n21\n0.0\n31\n0.0\n", .{ gen.take(), owner, 128.0 / 181.0 });
        const c = 128.0 / 181.0 * std.math.sqrt1_2;
        try writePolyline(w, "0", 20, by_block, true, &.{ .{ .x = c, .y = c }, .{ .x = -c, .y = -c } }, linetype_gen, .{ .v = 0 }, gen, &nn, owner);
        return;
    }
    const l = arrow_body;
    const t = l * @tan(std.math.degreesToRadians(15.0));
    const q = [_]Pt{ .{ .x = -l, .y = t }, .{ .x = 0, .y = 0 }, .{ .x = -l, .y = -t }, .{ .x = -l, .y = t } };
    try writePolyline(w, "0", 5, by_block, true, q[0..3], linetype_gen | 1, .{ .v = 0 }, gen, &nn, owner);
    try emitHatch(w, "0", &q, 0, .{ .vw = 0, .aci = 0, .rgb = 0 }, gen, owner);
}

pub fn sameCoord(a: f64, b: f64) bool {
    return @abs(a - b) <= 1e-9 * @max(1, @abs(a), @abs(b));
}

/// The value that td63 at `off` measures, in document units: the x distance of a linear
/// dimension, or the p1-p2 distance of a radial or diameter one. An angular one gives null.
fn dimensionLength(stream: []const u8, off: usize, k: f64) ?f64 {
    const kind = dimensionKind(stream, .{ .owner = 0, .off = off, .td = 63, .size = std.mem.readInt(u32, stream[off..][0..4], .little) }) orelse return null;
    if (kind == .angular) return null;
    const dx = (coord(stream, off + 182) - coord(stream, off + 166)) * k;
    const dy = (coord(stream, off + 174) - coord(stream, off + 158)) * k;
    return if (kind == .linear) @abs(dx) else std.math.hypot(dx, dy);
}

/// The decimals of td10 `text` in td63 `dim` when it is a decimal number that differs from the
/// measured value at the precision of the text, and null when the text holds. Vectorworks writes the text again from the value in document
/// units. The stored text keeps the value of the units it was drawn in: every
/// annotation.dimension.units_1_1 variant stores "381", the length in mm. A linear td63 counts
/// only when `Complete.horizontalDimension` holds, because `dimensionLength` measures x alone.
/// A text that matches the length with its separator read as a thousands separator is kept.
/// `sep` is the decimal separator of the stored text.
fn staleDimensionText(stream: []const u8, tree: *const Tree, dim: usize, text: Edge, k: f64) ?struct { decimals: usize, sep: u8 } {
    const di = tree.by_off.get(dim) orelse return null;
    const kind = dimensionKind(stream, .{ .owner = 0, .off = dim, .td = 63, .size = std.mem.readInt(u32, stream[dim..][0..4], .little) }) orelse return null;
    if (kind == .linear and !Complete.horizontalDimension(stream, tree, di)) return null;
    const length = dimensionLength(stream, dim, k) orelse return null;
    if (text.size < 262 or text.off + text.size > stream.len) return null;
    const n = @as(usize, std.mem.readInt(u16, stream[text.off + 166 ..][0..2], .little));
    if (n == 0 or n > 32 or text.size < 262 + 2 * n) return null;
    const chars = text.off + text.size - 2 * n;
    var buf: [32]u8 = undefined;
    var decimals: ?usize = null;
    var sep: u8 = '.';
    for (0..n) |i| {
        const c = std.mem.readInt(u16, stream[chars + 2 * i ..][0..2], .little);
        switch (c) {
            '0'...'9' => {
                buf[i] = @intCast(c);
                if (decimals) |*d| d.* += 1;
            },
            '.', ',' => {
                if (decimals != null) return null;
                decimals = 0;
                sep = @intCast(c);
                buf[i] = '.';
            },
            else => return null,
        }
    }
    const v = std.fmt.parseFloat(f64, buf[0..n]) catch return null;
    const half = 0.5 * std.math.pow(f64, 10, -@as(f64, @floatFromInt(decimals orelse 0)));
    if (decimals == 3 and @abs(v * 1000 - length) <= 0.5 * (1 + 1e-9)) return null;
    return if (@abs(v - length) > half * (1 + 1e-9)) .{ .decimals = decimals orelse 0, .sep = sep } else null;
}

/// A dimension text that Vectorworks writes again. `measured` is the string whose width places
/// it. In a feet-and-inches document that is the length in inches: the 1'-3" of
/// annotation.dimension.units_1_1.feet_inch and document.units.feet_inch both centre on the
/// width of 15". The text writes no WIPEOUT. Its stored frame fits the stored text, and the
/// reference *D1 of annotation.dimension.units_1_1.cm masks no text.
///
/// `start` is the left end of the line of a horizontal linear dimension with
/// `--match-vectorworks`. `emitNode` then centres the text on its Arial width from there. The
/// references of annotation.dimension.units_1_1, layer_scale and document.units place it so.
///
/// `aligned` puts the MTEXT code `\A1;` before the text, as every reference writes the text of a
/// `*D` block.
pub const DimText = struct {
    text: ?[]const u8 = null,
    measured: ?[]const u8 = null,
    start: ?f64 = null,
    aligned: bool = false,
    /// Set by `emitPluginDefinition` for the text a plug-in object generates. `emitNode` writes
    /// such a text upright when it is middle-centre and turned by more than 90 and at most 270
    /// degrees, as Vectorworks writes a Section-Elevation Marker's number. A user's own text keeps
    /// its angle: it can be meant upside down, and no corpus document tests one.
    upright: bool = false,
    /// The text of a dimension's `*D` block, which Vectorworks writes ByBlock (62 0), as every
    /// entity in such a block (annotation.dimension.linear).
    by_block: bool = false,
    /// The middle centre and direction (cos, sin) of the text of an angular dimension. See
    /// `angularTextPlace`.
    place: ?TextPlace = null,

    /// Whether it rewrites or places the stored text, as a dimension's does.
    pub fn rewrites(d: DimText) bool {
        return d.text != null or d.measured != null or d.start != null or d.aligned or d.place != null;
    }
};

pub const TextPlace = struct { at: [2]f64, dir: [2]f64 };

/// Where Vectorworks puts the text of angular td63 `dim`: its middle centre at the DIMENSION's
/// text point, halfway along the measured arc and beyond it by the text gap (`writeDimension`),
/// along the tangent there, turned so that it reads left to right. The reference of
/// annotation.dimension.angular measures 270 degrees from 90 and writes its text centred at
/// (-73.804, -73.804), along (0.7071, -0.7071). The stored text sits elsewhere: (-56.46, -221.02),
/// turned 90 degrees.
fn angularTextPlace(stream: []const u8, tree: *const Tree, dim: usize, k: f64) ?TextPlace {
    const i = tree.by_off.get(dim) orelse return null;
    const a = angularDimension(stream, tree, i, k) orelse return null;
    const gap = coord(stream, dim + 230) * k;
    if (!std.math.isFinite(gap)) return null;
    const t = std.math.degreesToRadians(a.start + a.sweep / 2);
    // The tangent, a quarter turn from the radius, the way that runs left to right; straight
    // up when the tangent is vertical.
    var dir = [2]f64{ -@sin(t), @cos(t) };
    if (dir[0] < -1e-12 or (@abs(dir[0]) <= 1e-12 and dir[1] < 0)) dir = .{ -dir[0], -dir[1] };
    return .{ .at = a.mid(a.r + gap), .dir = dir };
}

/// The text that Vectorworks writes for td10 `text` in td63 `dim`: its string and placement where
/// they differ from the stored ones, and always ByBlock.
pub fn dimensionText(buf: *[64]u8, stream: []const u8, tree: *const Tree, dim: usize, text: Edge, k: f64, feet_inches: bool, match: bool) ?DimText {
    var d = rewrittenText(buf, stream, tree, dim, text, k, feet_inches) orelse DimText{};
    d.by_block = true;
    d.place = angularTextPlace(stream, tree, dim, k);
    if (match) {
        d.start = dimensionStart(stream, tree, dim, k);
        d.aligned = true;
    }
    return d;
}

fn dimensionStart(stream: []const u8, tree: *const Tree, dim: usize, k: f64) ?f64 {
    const di = tree.by_off.get(dim) orelse return null;
    if (dimensionKind(stream, .{ .owner = 0, .off = dim, .td = 63, .size = std.mem.readInt(u32, stream[dim..][0..4], .little) }) != .linear) return null;
    if (!Complete.horizontalDimension(stream, tree, di)) return null;
    return @min(coord(stream, dim + 166), coord(stream, dim + 182)) * k;
}

/// The measured value at the decimals of the stored text, when `staleDimensionText` holds.
fn rewrittenText(buf: *[64]u8, stream: []const u8, tree: *const Tree, dim: usize, text: Edge, k: f64, feet_inches: bool) ?DimText {
    const st = staleDimensionText(stream, tree, dim, text, k) orelse return null;
    const length = dimensionLength(stream, dim, k).?;
    const t = dimensionValue(buf[0..32], length, st.decimals, feet_inches, st.sep) orelse return null;
    if (!feet_inches) return .{ .text = t, .measured = t };
    const m = std.fmt.bufPrint(buf[32..], "{d:.[1]}\"", .{ length, st.decimals }) catch return null;
    std.mem.replaceScalar(u8, m, '.', st.sep);
    return .{ .text = t, .measured = m };
}

/// How far, in em along the baseline, a rewritten dimension text moves so that it ends where
/// the stored text `old` (UTF-16LE) ends. The header extents of annotation.dimension.units_1_1
/// cm, m, inch and feet_inch hold the end of the stored text fixed. The widths are Arial's.
/// Null for a character outside the table.
pub fn rewriteShift(old: []const u8, new: []const u8) ?f64 {
    return (arialWidth(old, "") orelse return null) - (arialWidth("", new) orelse return null);
}

/// The Arial width in em of `utf16` (UTF-16LE) followed by `ascii`.
pub fn arialWidth(utf16: []const u8, ascii: []const u8) ?f64 {
    var d: f64 = 0;
    for (0..utf16.len / 2) |i| d += arialAdvance(std.mem.readInt(u16, utf16[2 * i ..][0..2], .little)) orelse return null;
    for (ascii) |c| d += arialAdvance(c) orelse return null;
    return d;
}

/// The advance in em of Arial character `c`, in its 2048 units per em.
fn arialAdvance(c: u16) ?f64 {
    const u: f64 = switch (c) {
        '0'...'9' => 1139,
        '.', ',', ' ' => 569,
        '-' => 682,
        '\'' => 391,
        '"' => 727,
        else => return null,
    };
    return u / 2048;
}

/// `length` at `decimals`, with decimal separator `sep`. A feet-and-inches document writes feet
/// and inches: document.units.feet_inch writes 1'-3" for 15 inches. The reference of
/// annotation.dimension.linear, a document with a decimal comma, writes 41,5.
fn dimensionValue(buf: *[32]u8, length: f64, decimals: usize, feet_inches: bool, sep: u8) ?[]const u8 {
    const t = if (!feet_inches) std.fmt.bufPrint(buf, "{d:.[1]}", .{ length, decimals }) catch return null else blk: {
        const p = std.math.pow(f64, 10, @floatFromInt(decimals));
        const total = @round(length * p) / p;
        const feet = @floor(total / 12);
        break :blk std.fmt.bufPrint(buf, "{d}'-{d:.[2]}\"", .{ feet, total - 12 * feet, decimals }) catch return null;
    };
    std.mem.replaceScalar(u8, t, '.', sep);
    return t;
}

/// The `INSERT` of a symbol instance (td15) or a plug-in placed at `p`. A block on the `full` or `wire`
/// plan path is placed by its full 3D transform, and so is a tilted instance of a
/// `full_parent` block. Every other instance goes through `writeInsertPlaced`.
/// `definitionPlanMode` accepts the `full` path only when every tilted instance decomposes, so
/// the fallback counts a matrix that a plane frame changed after that check. For a
/// `full_parent` block the fallback counts a shear.
///
/// Returns null and writes nothing for a full-transform instance whose matrix or scaled
/// translation has a NaN or infinite component. `PlanStats.nonfinite_inserts` counts them.
/// The caller skips the instance's attributes and its placement.
pub fn writeSymbolInsert(w: anytype, p: Placement, b: *const BlockDef, layer: []const u8, gen: *HandleGen, has_attribs: bool, owner: u32, plan: *PlanStats) !?u32 {
    const tilted_parent = b.full_parent and !keepsPlan(p.m);
    if (b.plan_mode == .full or b.plan_mode == .wire or tilted_parent) {
        var why: PlanDecline = undefined;
        if (decomposeFull(p.m, .{ p.t[0] * p.k, p.t[1] * p.k, p.t[2] * p.k }, &why)) |f| {
            if (tilted_parent) plan.parent_inserts += 1 else if (b.plan_mode == .full) plan.full_inserts += 1 else plan.wire_inserts += 1;
            return try writeInsertFull(w, f, b.name(), layer, gen, has_attribs, owner);
        }
        if (why == .nonfinite_matrix or why == .nonfinite_translation) {
            plan.nonfinite_inserts += 1;
            return null;
        }
        plan.full_fallback += 1;
    }
    return try writeInsertPlaced(w, p, b.name(), layer, gen, has_attribs, owner);
}

/// The placement that the INSERT from `writeSymbolInsert(p, b)` applies to its block, rebuilt
/// from the INSERT's groups as the DXF text holds them.
///
/// The full path writes the fields of `decomposeFull`. A reader places a block point q at
/// `B (Rz(rot) S q + ins)`, where B holds the OCS axes of the normal 210/220/230 scaled to unit
/// length. `writeInsertPlaced` writes the z rotation and the scales of `decompose` and 43 as the
/// length of the z row, so the drawn block lies at `Rz(rot) S(sx, sy, sz) q + k t`. A tilt or a
/// shear on that path is dropped from the drawing. The return value drops it too, so the header
/// extents bound the block where the INSERT draws it. The rotation in degrees carries 6
/// decimals on that path, and a rounding of 5e-7 degrees moves a point 3000 mm from the
/// insertion point by 2.6e-5 mm.
pub fn writtenPlacement(p: Placement, b: *const BlockDef) Placement {
    const tilted_parent = b.full_parent and !keepsPlan(p.m);
    if (b.plan_mode == .full or b.plan_mode == .wire or tilted_parent) {
        var why: PlanDecline = undefined;
        if (decomposeFull(p.m, .{ p.t[0] * p.k, p.t[1] * p.k, p.t[2] * p.k }, &why)) |f| {
            // The formats of `writeInsertFull`.
            var n: [3]f64 = undefined;
            var ins: [3]f64 = undefined;
            var sc: [3]f64 = undefined;
            for (0..3) |i| {
                n[i] = printedAs("{d:.15}", f.n[i]);
                ins[i] = printedAs("{d:.9}", f.ins[i]);
                sc[i] = printedAs("{d:.12}", f.s[i]);
            }
            n = unit3(n);
            const axes = arbitraryAxis(n);
            const a = printedAs("{d:.12}", f.rot_deg) * std.math.pi / 180.0;
            const c = @cos(a);
            const s = @sin(a);
            var q = Placement{ .parent = p.parent, .child = p.child, .m = undefined, .t = undefined, .k = 1 };
            for (0..3) |i| {
                q.m[i] = sc[0] * (c * axes[0][i] + s * axes[1][i]);
                q.m[3 + i] = sc[1] * (-s * axes[0][i] + c * axes[1][i]);
                q.m[6 + i] = sc[2] * n[i];
                q.t[i] = ins[0] * axes[0][i] + ins[1] * axes[1][i] + ins[2] * n[i];
            }
            return q;
        }
    }
    const m = p.m;
    // The values as `writeInsertPlaced` prints them, with 6 decimals. 43 keeps the full value.
    const d = decompose(m);
    const a = printed6(d.rot_deg) * std.math.pi / 180.0;
    const sx = printed6(d.sx);
    const sy = printed6(d.sy);
    const sz_len = len3(m[6..9].*);
    const c = @cos(a);
    const s = @sin(a);
    return .{
        .parent = p.parent,
        .child = p.child,
        .m = .{ sx * c, sx * s, 0, -sy * s, sy * c, 0, 0, 0, if (@abs(sz_len - 1) <= 1e-9) 1 else sz_len },
        .t = .{ printed6(p.t[0] * p.k), printed6(p.t[1] * p.k), printed6(p.t[2] * p.k) },
        .k = 1,
    };
}

/// `x` after a round trip through the `{d:.6}` text of the DXF writers.
fn printed6(x: f64) f64 {
    return printedAs("{d:.6}", x);
}

/// `x` after a round trip through the text that `fmt` writes.
fn printedAs(comptime fmt: []const u8, x: f64) f64 {
    var buf: [400]u8 = undefined;
    const t = std.fmt.bufPrint(&buf, fmt, .{x}) catch return x;
    return std.fmt.parseFloat(f64, t) catch x;
}

/// A zero-origin INSERT used for anonymous group containers. Their children already
/// carry world coordinates, and the source group stores no transform of its own.
pub fn writeOriginInsert(w: anytype, block: []const u8, layer: []const u8, pen: ?Pen, gen: *HandleGen, owner: u32) !u32 {
    const handle = gen.take();
    try w.print("0\nINSERT\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\n{s}\n6\nByLayer\n370\n-3\n", .{ handle, owner, layer });
    try writePen(w, pen);
    try w.print("100\nAcDbBlockReference\n2\n{s}\n10\n0.0\n20\n0.0\n30\n0.0\n" ++
        "41\n1.0\n42\n1.0\n43\n1.0\n50\n0.0\n", .{block});
    return handle;
}

/// The `SEQEND` that closes an `INSERT`'s attributes, on the `INSERT`'s layer. The
/// reference does this for each model-space instance with attributes, 16 in one document.
pub fn writeSeqend(w: anytype, layer: []const u8, insert_handle: u32, gen: *HandleGen) !void {
    try w.print("0\nSEQEND\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\n{s}\n", .{ gen.take(), insert_handle, layer });
}

/// A unique DXF block name for a definition.
///
/// The document can name two definitions identically, and a DXF block name is a key
/// that may not repeat, so a colliding name gets a numeric suffix. The suffix is
/// derived from the definition's address rather than from an order, so the output
/// stays byte-stable even if a different number of definitions is used. `also` holds the
/// blocks of another writer whose blocks go into the same DXF.
pub fn blockName(
    blocks: []const BlockDef,
    also: []const BlockDef,
    name_table: ?*const NameTable,
    stream: []const u8,
    def_off: usize,
    def_addr: u64,
    out: *BlockDef,
) void {
    var clean: [128]u8 = undefined;
    var base: []const u8 = "";
    if (name_table) |nt| {
        const ref = std.mem.readInt(u16, stream[def_off + 0x1a ..][0..2], .little);
        // Some symbol names end in spaces, for example `Chair 01   `. The
        // ODA audit renames any block whose name ends in a space to
        // `$TD_AUDIT_GENERATED_<handle>`. `dxfName` trims them.
        if (nt.get(ref)) |nm| {
            const c = dxfName(&clean, nm, clean.len);
            base = clean[0..c.len];
            if (c.replaced != 0) out.raw = nm;
            out.trail = @intCast(@min(nm.len - std.mem.trimEnd(u8, nm, " ").len, 8));
        }
    }
    var n: usize = 0;
    if (base.len == 0) {
        const s: []u8 = std.fmt.bufPrint(&out.name_buf, "VW_BLOCK_{X}", .{def_addr}) catch out.name_buf[0..0];
        n = s.len;
    } else {
        const take = @min(base.len, out.name_buf.len);
        @memcpy(out.name_buf[0..take], base[0..take]);
        n = take;
    }
    out.name_len = n;
    uniqueName(blocks, also, base, out, '_');
}

/// Parameter format names of plug-in objects whose Vectorworks block name differs from the
/// format name.
const plugin_type_names = [_][2][]const u8{
    .{ "Cabinets", "Cabinet" }, // design layers
    .{ "Stake Object", "Stake" }, // design layers
    .{ "Site Modifiers", "Site Modifier" }, // design layers
    .{ "RetainingModifier", "Retaining Wall Site Modifier" }, // design layers
    .{ "Section Line2", "Section-Elevation Line" }, // design layers
    .{ "Railing2", "Railing" }, // top plan
    .{ "Railing CW", "Parametric Object" }, // top plan
    .{ "Plant", "Parametric Object" }, // top plan
    .{ "Existing Tree", "Parametric Object" }, // top plan
    .{ "Landscape Area", "Parametric Object" }, // design layers
    .{ "Laubwerk Plant", "Maxon Plant" }, // top plan
    .{ "Stairs CW", "Stair" }, // top plan
    .{ "Grade CW", "Grade" }, // top plan
    .{ "SiteModelOpacityContainer", "Site Model Opacity Container" }, // building.site_model.points.dxf
    .{ "Light Position Obj", "Parametric Object" }, // design layers
    .{ "Lighting Pipe", "Parametric Object" }, // design layers
    .{ "Soft Goods", "Parametric Object" }, // design layers
    .{ "SurveyPoint", "Survey Point" }, // design layers, top plan
};

/// The block name of plug-in `ci` from its first record whose format is a parameter format:
/// the `plugin_type_names` name, or else the format name.
fn pluginTypeName(stream: []const u8, tree: *const Tree, formats: *const Formats, ci: u32) ?[]const u8 {
    var it = tree.children(ci);
    while (it.next_()) |j| {
        if (tree.td[j] != 48) continue;
        const ref = std.mem.readInt(u32, stream[tree.off[j] + 80 ..][0..4], .little);
        const name = if (formats.get(ref)) |f| (if (f.parameters) f.name else "") else formats.wide.get(ref) orelse "";
        if (name.len == 0) continue;
        for (plugin_type_names) |p| if (std.mem.eql(u8, name, p[0])) return p[1];
        return name;
    }
    return null;
}

/// The leader of Callout plug-in `e` as its left x, right x and y in the plug-in frame. The td86
/// box at `+104` is the leader alone: top, left, bottom, right. Only a level leader with an
/// unturned placement qualifies, because the box gives no direction for any other.
pub fn calloutLeader(stream: []const u8, tree: *const Tree, formats: *const Formats, e: Edge, k: f64) ?[3]f64 {
    if (e.size < 336) return null;
    const ci = tree.by_off.get(e.off) orelse return null;
    const name = pluginTypeName(stream, tree, formats, ci) orelse return null;
    if (!std.mem.eql(u8, name, "Callout")) return null;
    const pl = placementOf(stream, e.off + 240, e.off + 312, k);
    if (!std.mem.eql(f64, pl.m[0..9], &.{ 1, 0, 0, 0, 1, 0, 0, 0, 1 })) return null;
    const top = coord(stream, e.off + 104);
    const left = coord(stream, e.off + 112);
    const bottom = coord(stream, e.off + 120);
    const right = coord(stream, e.off + 128);
    if (!(top == bottom and right > left)) return null;
    return .{ (left - pl.t[0]) * k, (right - pl.t[0]) * k, (top - pl.t[1]) * k };
}

/// Names the block `b` of plug-in `ci` by `pluginTypeName` when `blockName` gave it a
/// `VW_BLOCK_` name. A repeated name takes '-1', '-2' and on, as a reference
/// writes `Image Prop-1` and `Section-Elevation Line-1`.
pub fn typeNameBlock(blocks: []const BlockDef, also: []const BlockDef, stream: []const u8, tree: *const Tree, formats: *const Formats, ci: u32, b: *BlockDef) void {
    if (!std.mem.startsWith(u8, b.name(), "VW_BLOCK_")) return;
    const nm = pluginTypeName(stream, tree, formats, ci) orelse return;
    var clean: [128]u8 = undefined;
    const base = clean[0..dxfName(&clean, nm, clean.len).len];
    const n = @min(base.len, b.name_buf.len);
    @memcpy(b.name_buf[0..n], base[0..n]);
    b.name_len = n;
    uniqueName(blocks, also, base, b, '-');
}

/// Appends `sep` and 1, 2, ... to `base` until no block of `blocks` or `also` other than `out`
/// holds the name of `out`. DXF matches block names without case, and `dxfName` maps distinct
/// names to one: one document holds a cabinet symbol name with zero, one
/// and two trailing spaces.
fn uniqueName(blocks: []const BlockDef, also: []const BlockDef, base: []const u8, out: *BlockDef, sep: u8) void {
    out.base_len = out.name_len;
    out.sep = sep;
    var suffix: u32 = 0;
    while (true) {
        var taken = false;
        for ([_][]const BlockDef{ blocks, also }) |list| for (list) |*b| {
            if (b != out and std.ascii.eqlIgnoreCase(b.name(), out.name())) taken = true;
        };
        if (!taken) return;
        suffix += 1;
        const s: []u8 = std.fmt.bufPrint(&out.name_buf, "{s}{c}{d}", .{ base[0..utf8Prefix(base, 96, std.math.maxInt(usize))], sep, suffix }) catch return;
        out.name_len = s.len;
    }
}

/// Names `b` '<name> (2D)', the name Vectorworks gives the plan block of a hybrid symbol.
/// A plug-in type name takes its number after the suffix, as 'Slab (2D)-1'. The trailing
/// spaces of the name stay before the suffix, as in 'Chair 01    (2D)', as `threeDName`
/// keeps them before ' (3D)'.
pub fn planBlockName(blocks: []const BlockDef, b: *BlockDef) void {
    if (b.sep == '-') b.name_len = b.base_len;
    var sfx: [13]u8 = @splat(' ');
    @memcpy(sfx[b.trail..][0..5], " (2D)");
    suffixBlockName(blocks, &.{}, b, sfx[0 .. b.trail + 5], b.sep);
}

/// Names `b` `<layer> (view)`, the block of a layer's view. A layer name can be longer than
/// the block name holds; it is cut between characters to leave room for the suffix.
pub fn viewBlockName(b: *BlockDef, layer: []const u8) void {
    const stem = layer[0..utf8Prefix(layer, b.name_buf.len - " (view)".len, std.math.maxInt(usize))];
    b.name_len = (std.fmt.bufPrint(&b.name_buf, "{s} (view)", .{stem}) catch unreachable).len;
}

/// Appends `sfx` to the name of `b`, then makes the name unique against `blocks` and `also`
/// with `sep`.
pub fn suffixBlockName(blocks: []const BlockDef, also: []const BlockDef, b: *BlockDef, sfx: []const u8, sep: u8) void {
    const stem = utf8Prefix(b.name(), b.name_buf.len - sfx.len, std.math.maxInt(usize));
    @memcpy(b.name_buf[stem..][0..sfx.len], sfx);
    b.name_len = stem + sfx.len;
    var base: [128]u8 = undefined;
    @memcpy(base[0..b.name_len], b.name());
    uniqueName(blocks, also, base[0..b.name_len], b, sep);
}

/// Names `b` '<name> (3D)'. A repeated name takes its number after the suffix, as
/// 'Curb (3D)-1'. The trailing spaces of the name stay, as in 'Fridge 01   (3D)'.
pub fn threeDName(blocks: []const BlockDef, also: []const BlockDef, b: *BlockDef) void {
    b.name_len = b.base_len;
    var sfx: [13]u8 = @splat(' ');
    @memcpy(sfx[b.trail..][0..5], " (3D)");
    suffixBlockName(blocks, also, b, sfx[0 .. b.trail + 5], '-');
}

/// The design layer whose td31 holds reference number `ref` in its u16 at `+0x1a`.
pub fn linkedLayer(stream: []const u8, layers: []DxfLayer, ref: u32) ?*DxfLayer {
    for (layers) |*L| {
        if (L.node == 0 or L.node + 0x1c > stream.len) continue;
        if (std.mem.readInt(u16, stream[L.node + 0x1a ..][0..2], .little) == ref) return L;
    }
    return null;
}

test "linkedLayer: the layer whose td31 holds the reference number at +0x1a" {
    var stream = [_]u8{0} ** 96;
    stream[0x40 + 0x1a] = 9;
    var layers = [_]DxfLayer{ .{ .node = 0 }, .{ .node = 0x20 }, .{ .node = 0x40 } };
    try std.testing.expectEqual(@as(?*DxfLayer, &layers[2]), linkedLayer(&stream, &layers, 9));
    try std.testing.expectEqual(@as(?*DxfLayer, null), linkedLayer(&stream, &layers, 11));
}

pub fn ensureContainerBlock(
    gpa: Allocator,
    blocks: *std.ArrayList(BlockDef),
    container_index: *std.AutoHashMap(usize, usize),
    name_table: ?*const NameTable,
    stream: []const u8,
    off: usize,
    gen: *HandleGen,
) !usize {
    if (container_index.get(off)) |bi| return bi;
    var b = BlockDef{ .addr = @intCast(off), .container = true };
    b.record_handle = gen.take();
    b.block_handle = gen.take();
    b.end_handle = gen.take();
    // Anonymous groups have ref zero and therefore use the established address-style
    // fallback, with the decoded offset as the only stable source address they own.
    blockName(blocks.items, &.{}, name_table, stream, off, @intCast(off), &b);
    const bi = blocks.items.len;
    try container_index.put(off, bi);
    try blocks.append(gpa, b);
    return bi;
}

/// The block of a plug-in object, keyed by its stream offset like a group container.
/// 89 of 198 design-layer plug-ins in one document have no ref-list address, so the address
/// cannot be the key.
pub fn ensurePluginBlock(
    gpa: Allocator,
    blocks: *std.ArrayList(BlockDef),
    container_index: *std.AutoHashMap(usize, usize),
    name_table: ?*const NameTable,
    stream: []const u8,
    off: usize,
    gen: *HandleGen,
) !usize {
    const bi = try ensureContainerBlock(gpa, blocks, container_index, name_table, stream, off, gen);
    blocks.items[bi].parametric = true;
    return bi;
}

pub fn writeBlockDef(w: anytype, b: *const BlockDef, br_owner: u32) !void {
    try w.print("0\nBLOCK_RECORD\n5\n{X}\n330\n{X}\n100\nAcDbSymbolTableRecord\n" ++
        "100\nAcDbBlockTableRecord\n2\n{s}\n70\n0\n280\n1\n281\n0\n", .{
        b.record_handle, br_owner, b.name(),
    });
}

pub fn writeBlockHeader(w: anytype, b: *const BlockDef) !void {
    try w.print("0\nBLOCK\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\n0\n100\nAcDbBlockBegin\n" ++
        "2\n{s}\n70\n{d}\n10\n0.0\n20\n0.0\n30\n0.0\n3\n{s}\n1\n\n", .{
        b.block_handle, b.record_handle, b.name(), @intFromBool(std.mem.startsWith(u8, b.name(), "*")), b.name(),
    });
}

pub fn writeBlockEnd(w: anytype, b: *const BlockDef) !void {
    try w.print("0\nENDBLK\n5\n{X}\n330\n{X}\n100\nAcDbEntity\n8\n0\n100\nAcDbBlockEnd\n", .{ b.end_handle, b.record_handle });
}

test "blockName: names that dxfName makes equal get a suffix, compared without case and across both lists" {
    // A name table with one entry per ref, built the way readNameEntries stores it.
    const gpa = std.testing.allocator;
    var nt = NameTable{ .index = std.AutoHashMap(u32, NameEntry).init(gpa) };
    defer nt.deinit(gpa);
    const names = [_][]const u8{ "a:b", "A_B", "a/b " };
    for (names, 1..) |n, ref| {
        const s: u32 = @intCast(nt.bytes.items.len);
        try nt.bytes.appendSlice(gpa, n);
        try nt.index.put(@intCast(ref), .{ .off = s, .len = @intCast(n.len) });
    }
    var stream = [_]u8{0} ** 0x1c;
    var blocks: [3]BlockDef = undefined;
    const want = [_][]const u8{ "a_b", "A_B_1", "a_b_2" };
    for (&blocks, 1..) |*b, ref| {
        b.* = .{ .addr = ref };
        std.mem.writeInt(u16, stream[0x1a..0x1c], @intCast(ref), .little);
        blockName(blocks[0 .. ref - 1], &.{}, &nt, &stream, 0, ref, b);
        try std.testing.expectEqualStrings(want[ref - 1], b.name());
    }
    try std.testing.expectEqualStrings("a:b", blocks[0].raw);
    try std.testing.expectEqualStrings("", blocks[1].raw);
    var other: BlockDef = .{ .addr = 4 };
    std.mem.writeInt(u16, stream[0x1a..0x1c], 1, .little);
    blockName(&.{}, blocks[0..2], &nt, &stream, 0, 4, &other);
    try std.testing.expectEqualStrings("a_b_2", other.name());
}

test "threeDName: a repeated name takes '-N' after ' (3D)' and keeps its trailing spaces" {
    const gpa = std.testing.allocator;
    var nt = NameTable{ .index = std.AutoHashMap(u32, NameEntry).init(gpa) };
    defer nt.deinit(gpa);
    const names = [_][]const u8{ "Stake", "Stake", "Stake", "KFN  " };
    for (names, 1..) |n, ref| {
        const s: u32 = @intCast(nt.bytes.items.len);
        try nt.bytes.appendSlice(gpa, n);
        try nt.index.put(@intCast(ref), .{ .off = s, .len = @intCast(n.len) });
    }
    var stream = [_]u8{0} ** 0x1c;
    var blocks: [4]BlockDef = undefined;
    const want = [_][]const u8{ "Stake", "Stake (3D)", "Stake (3D)-1", "KFN   (3D)" };
    for (&blocks, 1..) |*b, ref| {
        b.* = .{ .addr = ref };
        std.mem.writeInt(u16, stream[0x1a..0x1c], @intCast(ref), .little);
        blockName(blocks[0 .. ref - 1], &.{}, &nt, &stream, 0, ref, b);
        if (ref > 1) threeDName(blocks[0 .. ref - 1], &.{}, b);
        try std.testing.expectEqualStrings(want[ref - 1], b.name());
    }
}

test "planBlockName: the ' (2D)' name of a hybrid symbol gets a suffix when another block holds it" {
    var blocks: [2]BlockDef = .{ .{ .addr = 1 }, .{ .addr = 2 } };
    for (&blocks, [_][]const u8{ "foo (2d)", "Foo" }) |*b, n| {
        @memcpy(b.name_buf[0..n.len], n);
        b.name_len = n.len;
    }
    planBlockName(&blocks, &blocks[1]);
    try std.testing.expectEqualStrings("Foo (2D)_1", blocks[1].name());
    planBlockName(&blocks, &blocks[0]);
    try std.testing.expectEqualStrings("foo (2d) (2D)", blocks[0].name());
}

test "planBlockName: a symbol name that ends in spaces keeps them before ' (2D)', and no name ends in a space" {
    var blocks: [2]BlockDef = .{ .{ .addr = 1, .trail = 3 }, .{ .addr = 2 } };
    for (&blocks, [_][]const u8{ "Chair 01", "Lamp" }) |*b, n| {
        @memcpy(b.name_buf[0..n.len], n);
        b.name_len = n.len;
    }
    planBlockName(&blocks, &blocks[0]);
    try std.testing.expectEqualStrings("Chair 01    (2D)", blocks[0].name());
    planBlockName(&blocks, &blocks[1]);
    try std.testing.expectEqualStrings("Lamp (2D)", blocks[1].name());
    for (blocks) |b| try std.testing.expect(!std.mem.endsWith(u8, b.name(), " "));
}

test "writeSymbolInsert: native points p M + k t equal the DXF INSERT's points for each kind of matrix" {
    const a = std.testing.allocator;
    // The matrix of a tilted leaf symbol instance.
    const leaf = [9]f64{ -0.979133157, -0.142938511, 0.144453602, 0.122290528, -0.982147448, -0.142938511, 0.162306154, -0.122290528, 0.979133157 };
    const mirror_y = [9]f64{ 1, 0, 0, 0, -1, 0, 0, 0, 1 };
    const scale = [9]f64{ 2, 0, 0, 0, 3, 0, 0, 0, 0.5 };
    const Case = struct { m: [9]f64, t: [3]f64, k: f64 = 1 };
    const b64 = 1.0 / 64.0;
    const cases = [_]Case{
        // Positive scale with a rotation about z.
        .{ .m = testMul(scale, testRot(2, 0.7)), .t = .{ 100, -40, 7 } },
        // Unit factors of inches to millimetres and millimetres to metres.
        .{ .m = testMul(testRot(0, 0.5), testRot(2, 0.2)), .t = .{ 10, 20, 30 }, .k = 25.4 },
        .{ .m = testMul(testRot(1, -0.5), testRot(2, 1.2)), .t = .{ 10000, 20000, 3000 }, .k = 0.001 },
        // Normals on both sides of the arbitrary-axis limit 1/64, and between 1/64 and 1/16.
        .{ .m = testFromNormal(b64 * (1 + 1e-9), 0), .t = .{ 1, 2, 3 } },
        .{ .m = testFromNormal(b64 * (1 - 1e-9), 0), .t = .{ 1, 2, 3 } },
        .{ .m = testFromNormal(0.03, 0), .t = .{ 1, 2, 3 } },
        .{ .m = testFromNormal(0, -0.05), .t = .{ 1, 2, 3 } },
        .{ .m = testFromNormal(0.9 * b64, 0.9 * b64), .t = .{ 1, 2, 3 } },
        // Negative scale: a mirror of y under a tilt.
        .{ .m = testMul(mirror_y, testMul(testRot(0, 0.4), testRot(2, -1.1))), .t = .{ -12, 30, 820 } },
        // Rotation about x, about y, and 90 degrees about y (normal along x).
        .{ .m = testRot(0, 0.5), .t = .{ 3080.91202, 31.0323031, 688.080389 } },
        .{ .m = testRot(1, -0.8), .t = .{ 5, 6, 7 } },
        .{ .m = testRot(1, std.math.pi / 2.0), .t = .{ 1, 2, 3 } },
        // The arbitrary-axis near-z branch: |n.x| and |n.y| below 1/64, and n.z < 0.
        .{ .m = testMul(testRot(0, std.math.pi - 0.01), testRot(2, 0.3)), .t = .{ 10, 20, 30 } },
        // A normal of (0, 0, -1).
        .{ .m = testRot(0, std.math.pi), .t = .{ 10, 20, 30 } },
        // An arbitrary normal, the measured leaf matrix.
        .{ .m = leaf, .t = .{ 3080.91202, 31.0323031, 688.080389 } },
    };
    const pts = [_][3]f64{ .{ -85, -85, 0 }, .{ 85, -85, 0 }, .{ 85, 85, 40 }, .{ 0, 0, -300 } };
    const block = BlockDef{ .addr = 1, .plan_mode = .full };
    for (cases) |cs| {
        var out: std.Io.Writer.Allocating = .init(a);
        defer out.deinit();
        var gen = HandleGen{};
        var plan = PlanStats{};
        const p = Placement{ .parent = null, .child = 0, .m = cs.m, .t = cs.t, .k = cs.k };
        _ = (try writeSymbolInsert(&out.writer, p, &block, "0", &gen, false, 0, &plan)) orelse return error.TestUnexpectedNull;
        try std.testing.expectEqual(@as(usize, 1), plan.full_inserts);
        for (pts) |q| {
            const want = testPlace(cs.m, .{ cs.k * cs.t[0], cs.k * cs.t[1], cs.k * cs.t[2] }, q);
            const got = try testDxfPoint(out.written(), q);
            for (0..3) |i| try std.testing.expectApproxEqAbs(want[i], got[i], 1e-6);
        }
    }
    // Nested: the leaf INSERT inside a plug-in INSERT inside a trellis INSERT, a
    // chain one document holds. The two outer matrices keep plan and are written by
    // `writeInsertPlaced`, whose rotation and scales place a point as in its own test.
    const plugin_t = [3]f64{ -1906.06686, -107.95, 0 };
    const trellis = [9]f64{ -1, 0, 0, 0, -1, 0, 0, 0, 1 };
    const trellis_t = [3]f64{ 8237.20129, 912.679193, 820 };
    var why: PlanDecline = undefined;
    const f = decomposeFull(leaf, .{ 3080.91202, 31.0323031, 688.080389 }, &why).?;
    var out: std.Io.Writer.Allocating = .init(a);
    defer out.deinit();
    var gen = HandleGen{};
    _ = try writeInsertFull(&out.writer, f, "B", "0", &gen, false, 0);
    const d = decompose(trellis);
    const r = d.rot_deg * std.math.pi / 180.0;
    for (pts) |q| {
        const want = testPlace(trellis, trellis_t, testPlace(.{ 1, 0, 0, 0, 1, 0, 0, 0, 1 }, plugin_t, testPlace(leaf, .{ 3080.91202, 31.0323031, 688.080389 }, q)));
        const inner = try testDxfPoint(out.written(), q);
        const mid = [3]f64{ inner[0] + plugin_t[0], inner[1] + plugin_t[1], inner[2] + plugin_t[2] };
        const got = [3]f64{
            @cos(r) * d.sx * mid[0] - @sin(r) * d.sy * mid[1] + trellis_t[0],
            @sin(r) * d.sx * mid[0] + @cos(r) * d.sy * mid[1] + trellis_t[1],
            mid[2] + trellis_t[2],
        };
        for (0..3) |i| try std.testing.expectApproxEqAbs(want[i], got[i], 1e-6);
    }
}

test "writeSymbolInsert: a full block instance with a nonfinite scaled translation writes nothing" {
    const a = std.testing.allocator;
    const tilt = testRot(0, 0.5);
    const big = std.math.floatMax(f64);
    const Case = struct { t: [3]f64, k: f64 };
    const cases = [_]Case{
        .{ .t = .{ std.math.nan(f64), 0, 0 }, .k = 1 },
        .{ .t = .{ 0, std.math.inf(f64), 0 }, .k = 1 },
        .{ .t = .{ 0, 0, -std.math.inf(f64) }, .k = 1 },
        // Finite in the file, infinite in millimetres.
        .{ .t = .{ big / 2, 0, 0 }, .k = 25.4 },
        .{ .t = .{ 0, 0, -big / 10 }, .k = 25.4 },
    };
    for ([_]PlanMode{ .full, .wire }) |mode| {
        const block = BlockDef{ .addr = 1, .plan_mode = mode };
        for (cases) |cs| {
            var out: std.Io.Writer.Allocating = .init(a);
            defer out.deinit();
            var gen = HandleGen{};
            var plan = PlanStats{};
            const p = Placement{ .parent = null, .child = 0, .m = tilt, .t = cs.t, .k = cs.k };
            try std.testing.expect((try writeSymbolInsert(&out.writer, p, &block, "0", &gen, false, 0, &plan)) == null);
            try std.testing.expectEqual(@as(usize, 0), out.written().len);
            try std.testing.expectEqual(@as(usize, 1), plan.nonfinite_inserts);
            try std.testing.expectEqual(@as(usize, 0), plan.full_fallback + plan.full_inserts + plan.wire_inserts);
        }
    }
}

test "writeInsertPlaced: the insertion point is k t in all three axes, and 43 is the z scale in full" {
    const Case = struct { z: f64, sz: []const u8 };
    for ([_]Case{
        .{ .z = 1, .sz = "\n43\n1.0\n" },
        .{ .z = 1 + 5e-10, .sz = "\n43\n1.0\n" },
        .{ .z = 1 + 5e-8, .sz = "\n43\n1.00000005\n" },
        .{ .z = 0.7, .sz = "\n43\n0.7\n" },
    }) |c| {
        var out: std.Io.Writer.Allocating = .init(std.testing.allocator);
        defer out.deinit();
        var gen = HandleGen{};
        const p = Placement{ .parent = null, .child = 0, .m = .{ 1, 0, 0, 0, 1, 0, 0, 0, c.z }, .t = .{ 1, 2, 10 }, .k = 25.4 };
        _ = try writeInsertPlaced(&out.writer, p, "B", "0", &gen, false, 0);
        try std.testing.expect(std.mem.indexOf(u8, out.written(), "\n10\n25.400000\n20\n50.800000\n30\n254.000000\n") != null);
        try std.testing.expect(std.mem.indexOf(u8, out.written(), c.sz) != null);
    }
}

test "writeSymbolInsert: a full child under a tilted full parent lands on p Mc + tc, then Mp + k tp" {
    const a = std.testing.allocator;
    // A synthetic case: P = Rx(0.5) at
    // (10, 20, 30) holds C = Ry(0.3) Rz(0.4) at (5, 6, 7). writeInsertPlaced missed it by 9.634.
    const mc = testMul(testRot(1, 0.3), testRot(2, 0.4));
    const tc = [3]f64{ 5, 6, 7 };
    const tp = [3]f64{ 10, 20, 30 };
    const mirror_y = [9]f64{ 1, 0, 0, 0, -1, 0, 0, 0, 1 };
    const Case = struct { m: [9]f64, k: f64 = 1 };
    const cases = [_]Case{
        .{ .m = testRot(0, 0.5) },
        .{ .m = testRot(0, 0.5), .k = 25.4 },
        // Nonuniform scale under the tilt.
        .{ .m = testMul(.{ 2, 0, 0, 0, 3, 0, 0, 0, 0.5 }, testRot(0, 0.5)) },
        // A mirror of y under the tilt.
        .{ .m = testMul(mirror_y, testMul(testRot(0, 0.5), testRot(2, -1.1))) },
    };
    const pts = [_][3]f64{ .{ -85, -85, 0 }, .{ 85, -85, 0 }, .{ 85, 85, 40 } };
    const child = BlockDef{ .addr = 1, .plan_mode = .full };
    const parent = BlockDef{ .addr = 2, .full_parent = true };
    for (cases) |cs| {
        var gen = HandleGen{};
        var plan = PlanStats{};
        var ci: std.Io.Writer.Allocating = .init(a);
        defer ci.deinit();
        var pi: std.Io.Writer.Allocating = .init(a);
        defer pi.deinit();
        _ = (try writeSymbolInsert(&ci.writer, .{ .parent = 1, .child = 0, .m = mc, .t = tc, .k = cs.k }, &child, "0", &gen, false, 0, &plan)) orelse return error.TestUnexpectedNull;
        _ = (try writeSymbolInsert(&pi.writer, .{ .parent = null, .child = 1, .m = cs.m, .t = tp, .k = cs.k }, &parent, "0", &gen, false, 0, &plan)) orelse return error.TestUnexpectedNull;
        try std.testing.expectEqual(@as(usize, 1), plan.parent_inserts);
        for (pts) |q| {
            const in_p = testPlace(mc, .{ cs.k * tc[0], cs.k * tc[1], cs.k * tc[2] }, q);
            const want = testPlace(cs.m, .{ cs.k * tp[0], cs.k * tp[1], cs.k * tp[2] }, in_p);
            const got = try testDxfPoint(pi.written(), try testDxfPoint(ci.written(), q));
            for (0..3) |i| try std.testing.expectApproxEqAbs(want[i], got[i], 1e-6);
        }
    }

    // A parent placed flat keeps writeInsertPlaced, a shear falls back to it and is counted, and
    // a NaN translation writes nothing.
    const shear = [9]f64{ 1, 0, 0, 0.3, 1, 0.2, 0, 0, 1 };
    const Flat = struct { m: [9]f64, t: [3]f64, insert: bool, fallback: usize };
    for ([_]Flat{
        .{ .m = testRot(2, 0.7), .t = tp, .insert = true, .fallback = 0 },
        .{ .m = shear, .t = tp, .insert = true, .fallback = 1 },
        .{ .m = testRot(0, 0.5), .t = .{ std.math.nan(f64), 0, 0 }, .insert = false, .fallback = 0 },
    }) |c| {
        var gen = HandleGen{};
        var plan = PlanStats{};
        var out: std.Io.Writer.Allocating = .init(a);
        defer out.deinit();
        const h = try writeSymbolInsert(&out.writer, .{ .parent = null, .child = 1, .m = c.m, .t = c.t, .k = 1 }, &parent, "0", &gen, false, 0, &plan);
        try std.testing.expectEqual(c.insert, h != null);
        try std.testing.expectEqual(c.fallback, plan.full_fallback);
        try std.testing.expectEqual(@as(usize, 0), plan.parent_inserts);
        try std.testing.expect(std.mem.indexOf(u8, out.written(), "\n210\n") == null);
    }
}

test "calloutLeader: the leader of a Callout plug-in with a level box and an unturned placement, and of no other" {
    for ([_][]const u8{ "Callout", "Stake Object" }) |name| for ([_]bool{ false, true }) |turned| for ([_]f64{ 10, 12 }) |bottom| {
        var c = TestCensus.init();
        defer c.deinit();
        _ = try c.layer(1, 1);
        const pi = try c.s.node(336, parametric_node);
        for ([_]f64{ 10, 20, bottom, 26.35 }, 0..) |v, i| c.s.put(pi + 104 + 8 * i, v);
        for (test_identity, 0..) |x, i| c.s.put(pi + 240 + 8 * i, x);
        if (turned) c.s.put(pi + 248, 0.5);
        for ([_]f64{ 20, 10, 0 }, 0..) |v, i| c.s.put(pi + 312 + 8 * i, v);
        const rec = try c.s.node(96, 48);
        std.mem.writeInt(u32, c.s.buf.items[rec + 80 ..][0..4], 9, .little);
        try c.s.end();
        try c.finish(16, &.{});
        var tw = TestWalk.init();
        defer tw.deinit();
        try tw.formats.map.put(tw.formats.arena.allocator(), 9, .{ .name = name, .fields = &.{}, .parameters = true });
        const stream = c.s.buf.items;
        const got = calloutLeader(stream, &c.tree, &tw.formats, treeEdge(&c.tree, stream, c.tree.by_off.get(pi).?), 1);
        if (std.mem.eql(u8, name, "Callout") and !turned and bottom == 10) {
            for ([3]f64{ 0, 6.35, 0 }, got.?) |want, v| try std.testing.expectApproxEqAbs(want, v, 1e-12);
        } else try std.testing.expectEqual(@as(?[3]f64, null), got);
    };
}

test "dimensionValue: a feet-and-inches document writes feet and inches" {
    var buf: [32]u8 = undefined;
    try std.testing.expectEqualStrings("1'-3\"", dimensionValue(&buf, 15, 0, true, '.').?);
    try std.testing.expectEqualStrings("2'-0\"", dimensionValue(&buf, 23.8, 0, true, '.').?);
    try std.testing.expectEqualStrings("15", dimensionValue(&buf, 15, 0, false, '.').?);
    try std.testing.expectEqualStrings("38", dimensionValue(&buf, 38.1, 0, false, '.').?);
}

test "dimensionValue: the decimals take the separator of the stored text" {
    var buf: [32]u8 = undefined;
    try std.testing.expectEqualStrings("41,5", dimensionValue(&buf, 41.5, 1, false, ',').?);
    try std.testing.expectEqualStrings("41.5", dimensionValue(&buf, 41.5, 1, false, '.').?);
    try std.testing.expectEqualStrings("1'-3,25\"", dimensionValue(&buf, 15.25, 2, true, ',').?);
}

test "dimensionLine: the line and leaders of annotation.dimension.units_1_1.mm and annotation.dimension.linear" {
    var dim = [_]u8{0} ** 848;
    std.mem.writeInt(u32, dim[0..4], 848, .little);
    dim[586] = 1;
    var line = [_]u8{0} ** 140;
    const T = struct {
        pub fn put(b: []u8, at: usize, v: f64) void {
            std.mem.writeInt(u64, b[at..][0..8], @bitCast(v), .little);
        }
        pub fn set(b: []u8, y: f64, x0: f64, x1: f64) Edge {
            put(b, 104, y);
            put(b, 112, x0);
            put(b, 120, y);
            put(b, 128, x1);
            return .{ .owner = 0, .off = 0, .td = 2, .size = 140 };
        }
    };
    for ([_]struct { usize, f64 }{ .{ 158, 50.8 }, .{ 166, 25.4 }, .{ 182, 406.4 }, .{ 190, -25.4 } }) |f| T.put(&dim, f[0], f[1]);
    const mm = dimensionEnds(&dim, 0, 1).?;
    try std.testing.expect(!mm.outside);
    try std.testing.expectEqualStrings("VW_SLASH", mm.marker.name);
    try std.testing.expectApproxEqAbs(@as(f64, 2.24482421875), mm.s, 1e-12);
    const trimmed = dimensionLine(&line, T.set(&line, 25.4, 406.4, 25.4), mm).x;
    try std.testing.expectApproxEqAbs(@as(f64, 404.15517578125), trimmed[0], 1e-9);
    try std.testing.expectApproxEqAbs(@as(f64, 27.64482421875), trimmed[1], 1e-9);
    try std.testing.expectEqual(DimLine.drop, dimensionLine(&line, T.set(&line, 25.4, 25.4, 17.78), mm));
    try std.testing.expectEqual(DimLine.keep, dimensionLine(&line, T.set(&line, 26, 25.4, 17.78), mm));
    for ([_]struct { usize, f64 }{ .{ 158, 3.25 }, .{ 166, 5.5 }, .{ 182, 47 }, .{ 190, 6.5 } }) |f| T.put(&dim, f[0], f[1]);
    const lin = dimensionEnds(&dim, 0, 50).?;
    try std.testing.expect(lin.outside);
    try std.testing.expectEqual(DimLine.keep, dimensionLine(&line, T.set(&line, 9.75, 47, 5.5), lin));
    const left = dimensionLine(&line, T.set(&line, 9.75, 5.5, -375.5), lin).x;
    try std.testing.expectApproxEqAbs(@as(f64, -106.7412109375), left[0], 1e-9);
    try std.testing.expectApproxEqAbs(@as(f64, -218.982421875), left[1], 1e-9);
    const right = dimensionLine(&line, T.set(&line, 9.75, 428, 47), lin).x;
    try std.testing.expectApproxEqAbs(@as(f64, 271.482421875), right[0], 1e-9);
    try std.testing.expectApproxEqAbs(@as(f64, 159.2412109375), right[1], 1e-9);
    var out: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer out.deinit();
    var gen = HandleGen{};
    try writeDimensionMarkers(&out.writer, lin, "0", 1, filled_arrow_length, &gen, 0x40);
    const at47 = std.mem.indexOf(u8, out.written(), "10\n47.000000000\n").?;
    const at5 = std.mem.indexOf(u8, out.written(), "10\n5.500000000\n").?;
    try std.testing.expect(at47 < at5);
    try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, out.written(), "50\n180.0\n"));
    try std.testing.expect(std.mem.indexOf(u8, out.written()[at47..at5], "50\n180.0\n") != null);
    dim[586] = 2;
    try std.testing.expect(dimensionEnds(&dim, 0, 50) == null);
}

test "writeDimensionMarkers and writeMarkerBody: the arrow standard's arrow is 1 long and inserted at its drawn length" {
    // annotation.dimension.standard: marker byte 5 at layer scale 50 draws a 158.75 arrow. Its
    // reference defines VW_FILLEDARROW as (-1, ±0.267949) and inserts it at 158.75; the slash
    // documents define it 256/181 long and insert it at 112.2412 for the same drawn arrow.
    var dim = [_]u8{0} ** 600;
    std.mem.writeInt(u32, dim[0..4], 600, .little);
    dim[586] = 5;
    for ([_]struct { usize, f64 }{ .{ 158, 3.25 }, .{ 166, 5.5 }, .{ 182, 47 }, .{ 190, 6.5 } }) |f| std.mem.writeInt(u64, dim[f[0]..][0..8], @bitCast(f[1]), .little);
    const ends = dimensionEnds(&dim, 0, 50).?;
    try std.testing.expectEqualStrings("VW_FILLEDARROW", ends.marker.name);
    var gen = HandleGen{};
    for ([_]struct { f64, []const u8 }{ .{ 1, "41\n158.750000000\n" }, .{ filled_arrow_length, "41\n112.241210938\n" } }) |c| {
        var out: std.Io.Writer.Allocating = .init(std.testing.allocator);
        defer out.deinit();
        try writeDimensionMarkers(&out.writer, ends, "0", 1, c[0], &gen, 0x40);
        try std.testing.expectEqual(@as(usize, 2), std.mem.count(u8, out.written(), c[1]));
    }
    var body: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer body.deinit();
    try writeMarkerBody(&body.writer, "VW_FILLEDARROW", 1, &gen, 0x40);
    // The outline's vertices, 6 decimals: the base corners at (-1, ±tan 15°).
    try std.testing.expect(std.mem.indexOf(u8, body.written(), "10\n-1.000000\n20\n0.267949\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, body.written(), "10\n-1.000000\n20\n-0.267949\n") != null);
}

test "rewriteShift: a rewritten dimension text ends where the stored text ends" {
    const old = std.mem.sliceAsBytes(&[_]u16{ '3', '8', '1' });
    try std.testing.expectApproxEqAbs(@as(f64, 1139.0 / 2048.0), rewriteShift(old, "38").?, 1e-12);
    try std.testing.expectApproxEqAbs(@as(f64, (3.0 * 1139 - 2 * 1139 - 727) / 2048.0), rewriteShift(old, "15\"").?, 1e-12);
    try std.testing.expectApproxEqAbs(@as(f64, -(569.0 + 2 * 1139) / 2048.0), rewriteShift(old, "381.00").?, 1e-12);
    try std.testing.expectEqual(@as(?f64, null), rewriteShift(old, "38mm"));
}

test "parseRecordFormats: a parameter format with more than 64 fields keeps only its name" {
    const gpa = std.testing.allocator;
    var nt = NameTable{ .index = std.AutoHashMap(u32, NameEntry).init(gpa) };
    defer nt.deinit(gpa);
    for ([_][]const u8{ "Plant", "Plant Record" }, 1..) |n, ref| {
        const at: u32 = @intCast(nt.bytes.items.len);
        try nt.bytes.appendSlice(gpa, n);
        try nt.index.put(@intCast(ref), .{ .off = at, .len = @intCast(n.len) });
    }
    var s = TestStream{};
    defer s.deinit();
    for ([_]u16{ 1, 2 }, [_]u16{ 1, 0 }) |ref, parameters| {
        const f = try s.node(96 + 136 * 65, 47);
        std.mem.writeInt(u16, s.buf.items[f + 0x1a ..][0..2], ref, .little);
        std.mem.writeInt(u32, s.buf.items[f + 80 ..][0..4], 65, .little);
        std.mem.writeInt(u16, s.buf.items[f + 88 ..][0..2], parameters, .little);
    }
    var formats = try parseRecordFormats(gpa, s.buf.items, &nt);
    defer formats.arena.deinit();
    try std.testing.expect(formats.get(1) == null);
    try std.testing.expectEqualStrings("Plant", formats.wide.get(1).?);
    try std.testing.expect(formats.wide.get(2) == null);
}

test "realValue: a Real prints in the number format of its field slot, with a decimal comma" {
    var buf: [64]u8 = undefined;
    const f = RecordField{ .style = 3, .offset = 0, .name = "x" };
    try std.testing.expectEqualStrings("0,1", realValue(0.1, f, &buf).?);
    try std.testing.expectEqualStrings("0", realValue(-0.0, f, &buf).?);
    var g = f;
    g.number = .{ 1, 2 };
    try std.testing.expectEqualStrings("0,00", realValue(0, g, &buf).?);
    g.number = .{ 5, 0 };
    try std.testing.expectEqualStrings("7000", realValue(7000, g, &buf).?);
    const a = RecordField{ .style = 20, .offset = 0, .name = "segment angle" };
    try std.testing.expectEqualStrings("0%%d", realValue(0, a, &buf).?);
}

test "parseRecordFormats: --match-vectorworks reads a 'Plant Record' format as plant_record_fields" {
    const gpa = std.testing.allocator;
    var nt = NameTable{ .index = std.AutoHashMap(u32, NameEntry).init(gpa) };
    defer nt.deinit(gpa);
    try nt.bytes.appendSlice(gpa, "Plant Record");
    try nt.index.put(2, .{ .off = 0, .len = 12 });
    var s = TestStream{};
    defer s.deinit();
    const f = try s.node(96 + 136 * 106, 47);
    std.mem.writeInt(u16, s.buf.items[f + 0x1a ..][0..2], 2, .little);
    std.mem.writeInt(u32, s.buf.items[f + 80 ..][0..4], 106, .little);
    std.mem.writeInt(u16, s.buf.items[f + 96 ..][0..2], 4, .little);
    std.mem.writeInt(u16, s.buf.items[f + 98 ..][0..2], 16, .little);
    for ("Latin Name", 0..) |ch, i| s.buf.items[f + 104 + 2 * i] = ch;
    var formats = try parseRecordFormats(gpa, s.buf.items, &nt);
    defer formats.arena.deinit();
    try std.testing.expect(formats.get(2) == null);
    formats.match = true;
    const fields = formats.get(2).?.fields;
    try std.testing.expectEqual(@as(usize, 45), fields.len);
    try std.testing.expectEqualStrings("Latin Name", fields[2].name);
    try std.testing.expect(!fields[2].fixed);
    try std.testing.expectEqual(@as(u16, 16), fields[2].offset);
    try std.testing.expectEqualStrings("Landscape Use", fields[16].name);
    var buf: [32]u8 = undefined;
    try std.testing.expectEqualStrings("Landscape Use", fieldValue(s.buf.items, 0, 0, fields[16], &buf, true).?);
}

test "fieldValue: a Boolean prints True or False, and a pop-up value ends at its first NUL" {
    var stream = [_]u8{0} ** 64;
    std.mem.writeInt(u16, stream[0..2], 1, .little);
    std.mem.writeInt(u16, stream[2..4], 0, .little);
    var buf: [32]u8 = undefined;
    try std.testing.expectEqualStrings("True", fieldValue(&stream, 0, 64, .{ .style = 2, .offset = 0, .name = "b" }, &buf, false).?);
    try std.testing.expectEqualStrings("False", fieldValue(&stream, 0, 64, .{ .style = 2, .offset = 2, .name = "b" }, &buf, true).?);
    // Style 8 at +8: u32 length 10 bytes, u32 offset 24 from the body; "AB", NUL, "CD".
    std.mem.writeInt(u32, stream[8..12], 10, .little);
    std.mem.writeInt(u32, stream[12..16], 24, .little);
    for ("AB\x00CD", 0..) |ch, i| stream[24 + 2 * i] = ch;
    try std.testing.expectEqualStrings("AB", fieldValue(&stream, 0, 64, .{ .style = 8, .offset = 8, .name = "p" }, &buf, false).?);
}

test "recordValue: a title block's File Name is the input's name, and without one the stored value" {
    var stream = [_]u8{0} ** 64;
    // Style 4 text at +0: u32 length 4 bytes, u32 offset 16 from the body; "U4".
    std.mem.writeInt(u32, stream[0..4], 4, .little);
    std.mem.writeInt(u32, stream[4..8], 16, .little);
    for ("U4", 0..) |ch, i| stream[16 + 2 * i] = ch;
    var off = [_]usize{ 0, 0 };
    var td = [_]u8{ 86, 48 };
    var parent = [_]u32{ Tree.no_node, 0 };
    var first = [_]u32{ 1, Tree.no_node };
    var next = [_]u32{ Tree.no_node, Tree.no_node };
    const tree = Tree{ .off = &off, .td = &td, .parent = &parent, .first_child = &first, .next_sibling = &next };
    var formats = Formats{ .arena = std.heap.ArenaAllocator.init(std.testing.allocator) };
    defer formats.arena.deinit();
    const fl = RecordField{ .style = 4, .offset = 0, .name = "File Name" };
    const f = RecordFormat{ .name = "Title Block Project Data", .fields = &.{fl} };
    var buf: [32]u8 = undefined;
    try std.testing.expectEqualStrings("U4", recordValue(&stream, &tree, &formats, 1, f, fl, .{ .body = 0, .end = 64, .n = 1 }, &buf).?);
    formats.doc_name = "plan.vwx";
    try std.testing.expectEqualStrings("plan.vwx", recordValue(&stream, &tree, &formats, 1, f, fl, .{ .body = 0, .end = 64, .n = 1 }, &buf).?);
    formats.doc_name = "evil\n0\nLINE\x7f.vwx";
    try std.testing.expectEqualStrings("evil0LINE.vwx", recordValue(&stream, &tree, &formats, 1, f, fl, .{ .body = 0, .end = 64, .n = 1 }, &buf).?);
    formats.doc_name = "pl\xffan-\xc3\xa9.vwx";
    try std.testing.expectEqualStrings("pl\u{FFFD}an-\u{E9}.vwx", recordValue(&stream, &tree, &formats, 1, f, fl, .{ .body = 0, .end = 64, .n = 1 }, &buf).?);
    const other = RecordFormat{ .name = "Other", .fields = &.{fl} };
    try std.testing.expectEqualStrings("U4", recordValue(&stream, &tree, &formats, 1, other, fl, .{ .body = 0, .end = 64, .n = 1 }, &buf).?);
}

test "pluginTypeName: a plug-in takes its parameter format name, mapped through plugin_type_names, and a repeated type name takes -1 after its (2D)" {
    var c = TestCensus.init();
    defer c.deinit();
    _ = try c.layer(1, 1);
    const pi = try c.s.node(336, parametric_node);
    for ([_]u32{ 7, 8 }) |ref| {
        const r = try c.s.node(96, 48);
        std.mem.writeInt(u32, c.s.buf.items[r + 80 ..][0..4], ref, .little);
    }
    try c.s.end();
    const other = try c.s.node(336, parametric_node);
    const r = try c.s.node(96, 48);
    std.mem.writeInt(u32, c.s.buf.items[r + 80 ..][0..4], 7, .little);
    try c.s.end();
    try c.s.end();
    try c.finish(16, &.{});
    var formats = Formats{ .arena = .init(std.testing.allocator) };
    defer formats.arena.deinit();
    defer formats.map.deinit(std.testing.allocator);
    try formats.map.put(std.testing.allocator, 7, .{ .name = "Stake Record" });
    try formats.map.put(std.testing.allocator, 8, .{ .name = "Stake Object", .parameters = true });
    try formats.map.put(std.testing.allocator, 9, .{ .name = "Hardscape", .parameters = true });
    const s = c.s.buf.items;
    try std.testing.expectEqualStrings("Stake", pluginTypeName(s, &c.tree, &formats, c.tree.by_off.get(pi).?).?);
    try std.testing.expect(pluginTypeName(s, &c.tree, &formats, c.tree.by_off.get(other).?) == null);
    std.mem.writeInt(u32, c.s.buf.items[r + 80 ..][0..4], 9, .little);
    try std.testing.expectEqualStrings("Hardscape", pluginTypeName(s, &c.tree, &formats, c.tree.by_off.get(other).?).?);
    defer formats.wide.deinit(std.testing.allocator);
    try formats.wide.put(std.testing.allocator, 10, "Railing2");
    std.mem.writeInt(u32, c.s.buf.items[r + 80 ..][0..4], 10, .little);
    try std.testing.expectEqualStrings("Railing", pluginTypeName(s, &c.tree, &formats, c.tree.by_off.get(other).?).?);
    try formats.wide.put(std.testing.allocator, 11, "Plant");
    std.mem.writeInt(u32, c.s.buf.items[r + 80 ..][0..4], 11, .little);
    try std.testing.expectEqualStrings("Parametric Object", pluginTypeName(s, &c.tree, &formats, c.tree.by_off.get(other).?).?);
    try formats.wide.put(std.testing.allocator, 12, "Landscape Area");
    std.mem.writeInt(u32, c.s.buf.items[r + 80 ..][0..4], 12, .little);
    try std.testing.expectEqualStrings("Parametric Object", pluginTypeName(s, &c.tree, &formats, c.tree.by_off.get(other).?).?);
    try formats.wide.put(std.testing.allocator, 13, "Light Position Obj");
    std.mem.writeInt(u32, c.s.buf.items[r + 80 ..][0..4], 13, .little);
    try std.testing.expectEqualStrings("Parametric Object", pluginTypeName(s, &c.tree, &formats, c.tree.by_off.get(other).?).?);
    try formats.wide.put(std.testing.allocator, 14, "SurveyPoint");
    std.mem.writeInt(u32, c.s.buf.items[r + 80 ..][0..4], 14, .little);
    try std.testing.expectEqualStrings("Survey Point", pluginTypeName(s, &c.tree, &formats, c.tree.by_off.get(other).?).?);
    std.mem.writeInt(u32, c.s.buf.items[r + 80 ..][0..4], 13, .little);

    var blocks = [2]BlockDef{ .{ .addr = 0 }, .{ .addr = 1 } };
    for (&blocks, 0..) |*b, i| b.name_len = (try std.fmt.bufPrint(&b.name_buf, "VW_BLOCK_{d}", .{i})).len;
    for (&blocks) |*b| typeNameBlock(&blocks, &.{}, s, &c.tree, &formats, c.tree.by_off.get(other).?, b);
    try std.testing.expectEqualStrings("Parametric Object", blocks[0].name());
    try std.testing.expectEqualStrings("Parametric Object-1", blocks[1].name());
    for (&blocks) |*b| planBlockName(&blocks, b);
    try std.testing.expectEqualStrings("Parametric Object (2D)", blocks[0].name());
    try std.testing.expectEqualStrings("Parametric Object (2D)-1", blocks[1].name());
}

test "attributeRecords: a plug-in takes the records of its leading run only" {
    const a = std.testing.allocator;
    var s = TestStream{};
    defer s.deinit();
    _ = try s.node(128, 31);
    const p1 = try s.node(min_node_size, parametric_node);
    const ifc = try s.node(84, 48);
    std.mem.writeInt(u32, s.buf.items[ifc + 80 ..][0..4], 1, .little);
    _ = try s.node(min_node_size, 76);
    _ = try s.node(min_node_size, 11);
    try s.end();
    const par1 = try s.node(84, 48);
    std.mem.writeInt(u32, s.buf.items[par1 + 80 ..][0..4], 2, .little);
    try s.end();
    const p2 = try s.node(min_node_size, parametric_node);
    _ = try s.node(min_node_size, 76);
    _ = try s.node(min_node_size, 11);
    try s.end();
    const par2 = try s.node(84, 48);
    std.mem.writeInt(u32, s.buf.items[par2 + 80 ..][0..4], 2, .little);
    try s.end();
    try s.end();
    var tree = try parseTree(a, s.buf.items);
    defer testFreeTree(&tree);
    var formats = Formats{ .arena = std.heap.ArenaAllocator.init(a) };
    defer formats.arena.deinit();
    const fa = formats.arena.allocator();
    try formats.map.put(fa, 1, .{ .name = "IFC", .fields = &.{ .{ .style = 0, .offset = 0, .name = "IFC_UUID" }, .{ .style = 0, .offset = 0, .name = "instanceID" } } });
    try formats.map.put(fa, 2, .{ .name = "Duct", .fields = &.{.{ .style = 0, .offset = 0, .name = "size" }} });
    var missing: usize = 0;
    const n1 = tree.by_off.get(p1).?;
    var r1 = try attributeRecords(a, s.buf.items, &tree, &formats, n1, n1, &missing, false);
    defer r1.deinit(a);
    try std.testing.expectEqualSlices(u32, &.{tree.by_off.get(ifc).?}, r1.items);
    const n2 = tree.by_off.get(p2).?;
    var r2 = try attributeRecords(a, s.buf.items, &tree, &formats, n2, n2, &missing, false);
    defer r2.deinit(a);
    try std.testing.expectEqual(@as(usize, 0), r2.items.len);
    try std.testing.expectEqual(@as(usize, 0), missing);
}

test "attributeRecords: formats.plant is kept on a plug-in and skipped on a symbol definition and its instances" {
    const a = std.testing.allocator;
    var s = TestStream{};
    defer s.deinit();
    _ = try s.node(128, 31);
    const sym = try s.node(min_node_size, 16);
    const sym_plant = try s.node(84, 48);
    std.mem.writeInt(u32, s.buf.items[sym_plant + 80 ..][0..4], 131, .little);
    const sym_ifc = try s.node(84, 48);
    std.mem.writeInt(u32, s.buf.items[sym_ifc + 80 ..][0..4], 1, .little);
    try s.end();
    const inst = try s.node(280, 15);
    const inst_plant = try s.node(84, 48);
    std.mem.writeInt(u32, s.buf.items[inst_plant + 80 ..][0..4], 131, .little);
    const inst_ifc = try s.node(84, 48);
    std.mem.writeInt(u32, s.buf.items[inst_ifc + 80 ..][0..4], 1, .little);
    const plug = try s.node(min_node_size, parametric_node);
    const plug_plant = try s.node(84, 48);
    std.mem.writeInt(u32, s.buf.items[plug_plant + 80 ..][0..4], 131, .little);
    const plug_ifc = try s.node(84, 48);
    std.mem.writeInt(u32, s.buf.items[plug_ifc + 80 ..][0..4], 1, .little);
    try s.end();
    try s.end();
    var tree = try parseTree(a, s.buf.items);
    defer testFreeTree(&tree);
    var formats = Formats{ .arena = std.heap.ArenaAllocator.init(a), .match = true };
    defer formats.arena.deinit();
    const fa = formats.arena.allocator();
    try formats.map.put(fa, 1, .{ .name = "IFC", .fields = &.{ .{ .style = 0, .offset = 0, .name = "IFC_UUID" }, .{ .style = 0, .offset = 0, .name = "instanceID" } } });
    formats.plant = .{ .ref = 131, .format = .{ .name = "Plant Record", .fields = &.{.{ .style = 4, .offset = 0, .name = "ID" }} } };
    var missing: usize = 0;
    const sym_i = tree.by_off.get(sym).?;
    const inst_i = tree.by_off.get(inst).?;
    const plug_i = tree.by_off.get(plug).?;
    var r_sym = try attributeRecords(a, s.buf.items, &tree, &formats, sym_i, sym_i, &missing, true);
    defer r_sym.deinit(a);
    try std.testing.expectEqualSlices(u32, &.{tree.by_off.get(sym_ifc).?}, r_sym.items);
    var r_inst = try attributeRecords(a, s.buf.items, &tree, &formats, sym_i, inst_i, &missing, true);
    defer r_inst.deinit(a);
    try std.testing.expectEqualSlices(u32, &.{tree.by_off.get(inst_ifc).?}, r_inst.items);
    var r_plug = try attributeRecords(a, s.buf.items, &tree, &formats, plug_i, plug_i, &missing, true);
    defer r_plug.deinit(a);
    try std.testing.expectEqualSlices(u32, &.{ tree.by_off.get(plug_plant).?, tree.by_off.get(plug_ifc).? }, r_plug.items);
    try std.testing.expectEqual(@as(usize, 0), missing);
}

test "writeInsertPlaced: a rotation of -147.5 is written as 212.5" {
    const r = std.math.degreesToRadians(-147.5);
    const p = Placement{ .parent = null, .child = 0, .m = .{ @cos(r), @sin(r), 0, -@sin(r), @cos(r), 0, 0, 0, 1 }, .t = .{ 0, 0, 0 }, .k = 1 };
    {
        var out: std.Io.Writer.Allocating = .init(std.testing.allocator);
        defer out.deinit();
        var gen = HandleGen{};
        _ = try writeInsertPlaced(&out.writer, p, "B", "0", &gen, false, 0);
        try std.testing.expect(std.mem.indexOf(u8, out.written(), "\n50\n212.500000\n") != null);
    }
    try std.testing.expectEqual(@as(f64, 0), positiveDegrees(-1e-12, 6));
    try std.testing.expectEqual(@as(f64, 0), positiveDegrees(-0.0, 6));
    try std.testing.expect(!std.math.signbit(positiveDegrees(-0.0, 6)));
    try std.testing.expectEqual(@as(f64, 0), positiveDegrees(-1e-7, 6));
    try std.testing.expectApproxEqAbs(@as(f64, 359.9999999), positiveDegrees(-1e-7, 12), 1e-9);
    try std.testing.expectEqual(@as(f64, 270), positiveDegrees(-90, 6));
    try std.testing.expectEqual(@as(f64, 180), positiveDegrees(180, 6));
}
