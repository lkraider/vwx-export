// SPDX-License-Identifier: Apache-2.0
//! The file container: the header, the scanning helpers and the decode chain. It reaches main.zig's names through the
//! aliases below.

const std = @import("std");
const builtin = @import("builtin");
const main = @import("main.zig");
const Allocator = main.Allocator;
const ArrayList = main.ArrayList;
const Dir = main.Dir;
const DxfLayer = main.DxfLayer;
const Io = main.Io;
const Out = main.Out;
const Timings = main.Timings;
const Tree = main.Tree;
const Unit = main.Unit;
const coord = main.coord;
const eprint = main.eprint;
const layer_name_bytes = main.layer_name_bytes;
const nameLayer = main.nameLayer;
const parseTree = main.parseTree;
const run = main.run;
const treeDeinit = main.treeDeinit;
const utf16ToUtf8 = main.utf16ToUtf8;
const utf8Prefix = main.utf8Prefix;

pub const Header = struct {
    /// The u32 BE at 0: the size of record 1, which follows the preamble. It is not a version
    /// marker (docs/format/container.md); the version is the token at 0x0E.
    record1_size: u32,
    header_size: u32,
    version_string: []const u8,
    build: []const u8,
    /// The document's unit name as ASCII, decoded at parse time because its encoding
    /// changes between versions. Empty when the header has no unit block.
    unit_name: [40]u8,
    unit_name_len: usize,
    /// `unitsPerInch` from the same block, 0 when the header has no unit block.
    units_per_inch: f64,
    /// True for an inch document that shows lengths in feet and inches. Its display format
    /// is 2 and every other document of the corpus stores 0. Its unit name can read
    /// "Millimeters".
    feet_inches: bool = false,

    pub fn parse(d: []const u8) !Header {
        if (d.len < 0x100) return error.FileTooSmall;
        var h = Header{
            .record1_size = readU32(d, 0),
            .header_size = readU32(d, 8),
            .version_string = readLenPrefixed(d, 12),
            .build = readBuild(d),
            .unit_name = [_]u8{0} ** 40,
            .unit_name_len = 0,
            .units_per_inch = 0,
        };
        if (findUnitBlock(d)) |ub| {
            h.unit_name = ub.name;
            h.unit_name_len = ub.name_len;
            h.units_per_inch = ub.upi;
            h.feet_inches = ub.format == 2 and ub.upi == 1.0;
        }
        return h;
    }

    /// The document's unit, or null when the header carries no unit block or names a
    /// unit this exporter cannot write. Both fall back to millimetres, and the caller
    /// tells the two apart with `unit_name_len` rather than reporting that the file
    /// had no opinion.
    ///
    /// Both this and `unitName` take `*const Header` rather than `Header`, because
    /// `unitName` returns a slice into the struct and a by-value parameter is a
    /// temporary that dies on return - it printed stack garbage until that was found.
    pub fn unit(self: *const Header) ?Unit {
        return Unit.fromUnitsPerInch(self.units_per_inch);
    }

    pub fn unitName(self: *const Header) []const u8 {
        return self.unit_name[0..self.unit_name_len];
    }
};

/// Where the body starts: the preamble length at 0x08 plus record 1's size at 0x00, both
/// u32 BE (docs/format/container.md). 0 for a file too short to hold them. The fields come
/// straight from the file, so the result can lie past its end, and then the file is not a
/// document.
pub fn bodyStart(d: []const u8) usize {
    if (d.len < 12) return 0;
    return @as(usize, std.mem.readInt(u32, d[8..][0..4], .big)) + @as(usize, std.mem.readInt(u32, d[0..][0..4], .big));
}

/// u32 read big-endian, as used by the file header block. Returns 0 when the field
/// is absent, so a header stub shorter than the field being read produces a report
/// rather than a panic.
pub fn readU32(d: []const u8, off: usize) u32 {
    if (off + 4 > d.len) return 0;
    return std.mem.readInt(u32, d[off..][0..4], .big);
}

/// `[u16 len][len bytes]` big-endian string, as used by the file header block.
fn readLenPrefixed(d: []const u8, off: usize) []const u8 {
    if (off + 2 > d.len) return "";
    const len = std.mem.readInt(u16, d[off..][0..2], .big);
    if (off + 2 + @as(usize, len) > d.len) return "";
    const raw = d[off + 2 ..][0..len];
    const end = std.mem.indexOfScalar(u8, raw, 0) orelse raw.len;
    return raw[0..end];
}

/// The format version tokens measured (docs/format/versions.md): the `VW` tokens of the
/// measured documents and the rosetta sources, and the `VectorWorks <n>` of documents that
/// Vectorworks 2027 saved for 2022 to 2026.
const known_formats = [_][]const u8{
    "VW20.0.2",        "VW21.0.6",        "VW23.0.2",        "VW23.0.3",        "VW23.0.6", "VW24.0.0",
    "VectorWorks 214", "VectorWorks 217", "VectorWorks 220", "VectorWorks 223", "VectorWorks 228",
};

/// Whether the header's version string starts with a measured format token, followed by a
/// space or the end. The layout is read from the content, so another token can still
/// decode; a caller warns that it has not been measured.
pub fn knownFormat(version_string: []const u8) bool {
    for (known_formats) |k| {
        if (!std.mem.startsWith(u8, version_string, k)) continue;
        if (version_string.len == k.len or version_string[k.len] == ' ') return true;
    }
    return false;
}

test "knownFormat: a measured token is known, and a changed or longer one is not" {
    try std.testing.expect(knownFormat("VW24.0.0 VW32.1.0"));
    try std.testing.expect(knownFormat("VectorWorks 228"));
    try std.testing.expect(!knownFormat("VW99.0.0 VW32.1.0"));
    try std.testing.expect(!knownFormat("XX24.0.0 VW32.1.0"));
    try std.testing.expect(!knownFormat("VW24.0.01 VW32.1.0"));
    try std.testing.expect(!knownFormat("VectorWorks 2280"));
    try std.testing.expect(!knownFormat(""));
}

pub fn readBuild(d: []const u8) []const u8 {
    const needle = "BUILD: ";
    const at = std.mem.indexOf(u8, d[0..@min(d.len, 512)], needle) orelse return "";
    const rest = d[at + needle.len ..];
    const end = std.mem.indexOfScalar(u8, rest, 0) orelse 0;
    return rest[0..end];
}

/// A located document unit block.
const UnitBlock = struct { upi: f64, name: [40]u8, name_len: usize, format: u8 };

/// Locate the document unit block: `f64 unitsPerInch`, an area factor, a volume
/// factor, a `u16` display-format enum, then a unit name.
///
/// The block moves between versions, so candidates are validated rather than one
/// offset trusted:
///
///   0x1ac  VW23.0.2, VW24.0.0
///   0x1a0  VW23.0.6
///   0x190  VW20, VW21, VW23.0.3
///
/// `unitsPerInch` alone is not proof - it is one double among thousands - so a
/// decodable name must follow it. Every document from VW20 to VW24 has one, and a
/// name that agrees with the value is preferred over one that does not, because the
/// name is sometimes a display format rather than a unit: VW23.0.6 stores 1.0
/// (inches) beside the name "Feet & Inches".
///
/// A unit the exporter cannot write is still returned, so that "the document says
/// Furlongs" stays a different answer from "the file does not say". Only the latter,
/// and a block whose name cannot be decoded at all, fall back silently.
///
/// The area and volume factors are deliberately not checked. They hold the *display*
/// unit's factors, not the base unit's: an inches document stores 1/144 and 1/1728
/// (square and cubic feet), while a millimetres document stores 0.0254^2 and 0.0254^3.
/// They do not follow from `unitsPerInch`, so they cannot validate it.
fn findUnitBlock(d: []const u8) ?UnitBlock {
    const candidates = [_]usize{ 0x1ac, 0x1a0, 0x190 };
    var unconfirmed: ?UnitBlock = null;
    for (candidates) |off| {
        if (off + 0x40 > d.len) continue;
        const upi = readDouble(d, off);
        if (!std.math.isFinite(upi) or upi <= 0) continue;
        const nm = readUnitName(d, off + 0x1a);
        if (nm.len < 2) continue;
        const block = UnitBlock{ .upi = upi, .name = nm.buf, .name_len = nm.len, .format = d[off + 0x18] };
        if (Unit.fromUnitsPerInch(upi)) |u| {
            if (u.nameMatches(nm.buf[0..nm.len])) return block;
        }
        if (unconfirmed == null) unconfirmed = block;
    }
    return unconfirmed;
}

/// The unit name at `off`, as ASCII. The encoding changes with the version: VW23.0.6
/// and later write UTF-16LE with a NUL terminator, VW20 to VW23.0.3 write a
/// length-prefixed ASCII string. Both sit at the same offset, so both are tried.
fn readUnitName(d: []const u8, off: usize) struct { buf: [40]u8, len: usize } {
    var buf: [40]u8 = [_]u8{0} ** 40;
    var n: usize = 0;
    if (off + 2 > d.len) return .{ .buf = buf, .len = 0 };
    const first = d[off];
    const second = d[off + 1];
    if (second == 0 and first >= 32) {
        // UTF-16LE: a printable low byte with a zero high byte.
        var i: usize = 0;
        while (off + i + 2 <= d.len and n < buf.len) : (i += 2) {
            const cu = std.mem.readInt(u16, d[off + i ..][0..2], .little);
            if (cu == 0) break;
            buf[n] = if (cu < 128) @intCast(cu) else '?';
            n += 1;
        }
    } else if (first >= 2 and first <= buf.len and second >= 32 and second < 127) {
        // Length-prefixed ASCII: the first byte is the count.
        const len: usize = first;
        if (off + 1 + len <= d.len) {
            var i: usize = 0;
            while (i < len and n < buf.len) : (i += 1) {
                buf[n] = d[off + 1 + i];
                n += 1;
            }
        }
    }
    return .{ .buf = buf, .len = n };
}

pub const Sub = struct { start: usize, end: usize, grid: u3 = 0 };

pub fn findAll(gpa: Allocator, d: []const u8, needle: []const u8) !ArrayList(usize) {
    var list: ArrayList(usize) = .empty;
    var i: usize = 0;
    while (std.mem.indexOfPos(u8, d, i, needle)) |at| {
        try list.append(gpa, at);
        i = at + 1;
    }
    return list;
}

const Stats = struct {
    png_offsets: ArrayList(usize) = .empty,
    zlib_hits: usize = 0,
    modeller_count: usize = 0,
    modeller_version: []const u8 = "",
    vw_strings: ArrayList(Sub) = .empty,
    utf16_fragments: usize = 0,
    ascii: ArrayList(Sub) = .empty,
    double_runs: ArrayList(Sub) = .empty,

    pub fn deinit(self: *Stats, gpa: Allocator) void {
        self.png_offsets.deinit(gpa);
        self.vw_strings.deinit(gpa);
        self.ascii.deinit(gpa);
        self.double_runs.deinit(gpa);
    }
};

pub fn scan(gpa: Allocator, d: []const u8) !Stats {
    var st = Stats{};
    errdefer st.deinit(gpa);

    st.png_offsets = try findAll(gpa, d, "\x89PNG\r\n\x1a\n");

    st.zlib_hits = countOf(d, "\x78\x01") + countOf(d, "\x78\x9c") + countOf(d, "\x78\xda");

    const mod = "TRANSMIT FILE created by modeller version ";
    st.modeller_count = countOf(d, mod);
    if (std.mem.indexOf(u8, d, mod)) |at| {
        const rest = d[at + mod.len ..];
        var n: usize = 0;
        while (n < rest.len and rest[n] >= '0' and rest[n] <= '9') n += 1;
        st.modeller_version = rest[0..n];
    }

    try scanVwStrings(gpa, d, &st.vw_strings);
    st.utf16_fragments = countUtf16Fragments(d);
    try scanAscii(gpa, d, &st.ascii);
    st.double_runs = try findDoubleRuns(gpa, d, 24);
    return st;
}

fn countOf(d: []const u8, needle: []const u8) usize {
    var n: usize = 0;
    var i: usize = 0;
    while (std.mem.indexOfPos(u8, d, i, needle)) |at| {
        n += 1;
        i = at + 1;
    }
    return n;
}

/// Document strings are stored as `[u32 LE byteCount][FF FE][UTF-16LE][0000]`,
/// where byteCount covers the BOM, the characters and the terminator. Most
/// document text (layer, class and sheet names, object keys) uses this form.
fn scanVwStrings(gpa: Allocator, d: []const u8, out_list: *ArrayList(Sub)) !void {
    var i: usize = 0;
    while (std.mem.indexOfPos(u8, d, i, "\xff\xfe")) |p| {
        i = p + 1;
        if (p < 4) continue;
        const n = std.mem.readInt(u32, d[p - 4 ..][0..4], .little);
        if (n < 6 or n > 8192 or n % 2 != 0) continue;
        const end = p + n;
        if (end > d.len) continue;
        if (d[end - 2] != 0 or d[end - 1] != 0) continue;
        const chars = d[p + 2 .. end - 2];
        if (!isAsciiUtf16(chars)) continue;
        try out_list.append(gpa, .{ .start = p + 2, .end = end - 2 });
    }
}

fn isAsciiUtf16(b: []const u8) bool {
    if (b.len == 0 or b.len % 2 != 0) return false;
    var i: usize = 0;
    while (i < b.len) : (i += 2) {
        if (b[i + 1] != 0 or b[i] < 0x20 or b[i] >= 0x7f) return false;
    }
    return true;
}

/// Bunches of ASCII-looking UTF-16LE code units that are not part of a
/// well-formed document string (fragments inside compressed or stale regions).
fn countUtf16Fragments(d: []const u8) usize {
    const min_units = 6;
    var count: usize = 0;
    var i: usize = 0;
    while (i + 8 <= d.len) {
        if (isPrintable(d[i]) and d[i + 1] == 0) {
            var units: usize = 0;
            while (i + 2 <= d.len and isPrintable(d[i]) and d[i + 1] == 0) : (i += 2) units += 1;
            if (units >= min_units) count += 1;
        } else {
            i += 1;
        }
    }
    return count;
}

fn scanAscii(gpa: Allocator, d: []const u8, out_list: *ArrayList(Sub)) !void {
    const min_len = 8;
    var i: usize = 0;
    while (i < d.len) {
        if (isPrintable(d[i])) {
            const start = i;
            while (i < d.len and isPrintable(d[i])) i += 1;
            if (i - start >= min_len) try out_list.append(gpa, .{ .start = start, .end = i });
        } else {
            i += 1;
        }
    }
}

fn isPrintable(c: u8) bool {
    return c >= 0x20 and c < 0x7f;
}

pub fn decodeUtf16Ascii(gpa: Allocator, s: []const u8) ![]u8 {
    const buf = try gpa.alloc(u8, s.len / 2);
    for (buf, 0..) |*c, k| c.* = s[k * 2];
    return buf;
}

/// A double whose high byte is one of these has a finite, non-tiny magnitude
/// (roughly 1e-3 .. 1e8). Cheap prefilter before doing real float work.
fn plausibleHighByte(hb: u8) bool {
    return switch (hb) {
        0x3f, 0x40, 0x41, 0xbf, 0xc0, 0xc1 => true,
        else => false,
    };
}

/// Vectorworks stores geometry as plain (uncompressed) arrays of IEEE-754
/// doubles on an 8-byte grid, but the grid origin is not always 0, so all 8
/// alignments have to be tried. Returns byte ranges of runs of >= min_doubles
/// consecutive plausible doubles, with nearby runs merged.
pub fn findDoubleRuns(gpa: Allocator, d: []const u8, min_doubles: usize) !ArrayList(Sub) {
    var raw: ArrayList(Sub) = .empty;
    defer raw.deinit(gpa);

    var a: usize = 0;
    while (a < 8) : (a += 1) {
        if (d.len < a + 8) continue;
        const count = (d.len - a - 7) / 8;
        var i: usize = 0;
        while (i < count) {
            if (!plausibleHighByte(d[a + i * 8 + 7])) {
                i += 1;
                continue;
            }
            const first = i;
            while (i < count and plausibleHighByte(d[a + i * 8 + 7])) i += 1;
            if (i - first >= min_doubles) {
                try raw.append(gpa, .{ .start = a + first * 8, .end = a + i * 8, .grid = @intCast(a) });
            }
        }
    }

    // Runs belonging to different byte alignments must not be merged: they are
    // different (mis)readings of the same bytes. Merge within an alignment, then
    // keep the longest reading where several overlap.
    std.mem.sort(Sub, raw.items, {}, struct {
        pub fn lt(_: void, x: Sub, y: Sub) bool {
            if (x.grid != y.grid) return x.grid < y.grid;
            return x.start < y.start;
        }
    }.lt);

    var merged: ArrayList(Sub) = .empty;
    defer merged.deinit(gpa);
    for (raw.items) |r| {
        if (merged.items.len > 0) {
            const last = &merged.items[merged.items.len - 1];
            if (last.grid == r.grid and r.start <= last.end + 64) {
                if (r.end > last.end) last.end = r.end;
                continue;
            }
        }
        try merged.append(gpa, r);
    }

    // Longest-first greedy dedup of overlapping readings.
    std.mem.sort(Sub, merged.items, {}, struct {
        pub fn gt(_: void, x: Sub, y: Sub) bool {
            return (x.end - x.start) > (y.end - y.start);
        }
    }.gt);

    var kept: ArrayList(Sub) = .empty;
    errdefer kept.deinit(gpa);
    for (merged.items) |r| {
        var overlaps = false;
        for (kept.items) |k| {
            if (r.start < k.end and k.start < r.end) {
                overlaps = true;
                break;
            }
        }
        if (!overlaps) try kept.append(gpa, r);
    }
    std.mem.sort(Sub, kept.items, {}, struct {
        pub fn lt(_: void, x: Sub, y: Sub) bool {
            return x.start < y.start;
        }
    }.lt);
    return kept;
}

pub fn readDouble(d: []const u8, off: usize) f64 {
    return @bitCast(std.mem.readInt(u64, d[off..][0..8], .little));
}

/// The first `VW<digits>[.<digits>[.<digits>]]` token at or after `from`. Two of
/// these sit in the preamble and they are independent: a document can be written
/// by an application newer than the format version it declares, which is why both
/// are reported.
pub fn findVersionToken(d: []const u8, from: usize) ?[]const u8 {
    const end = @min(d.len, from + 64);
    var i = from;
    while (i + 3 < end) : (i += 1) {
        if (d[i] != 'V' or d[i + 1] != 'W') continue;
        if (d[i + 2] < '0' or d[i + 2] > '9') continue;
        var j = i + 2;
        while (j < end and ((d[j] >= '0' and d[j] <= '9') or d[j] == '.')) j += 1;
        return d[i..j];
    }
    return null;
}

pub const SnappyStats = struct {
    start: usize = 0,
    blocks: usize = 0,
    decoded: usize = 0,
    end: usize = 0,
    reason: []const u8 = "",
};

/// Decode one raw Snappy block (no framing header, no magic). Returns the number
/// of input bytes consumed; appends the output to `dst`.
fn snappyBlock(gpa: Allocator, src: []const u8, dst: *ArrayList(u8)) !usize {
    var pos: usize = 0;
    var expected: usize = 0;
    var shift: u6 = 0;
    while (true) {
        if (pos >= src.len) return error.TruncatedVarint;
        const b = src[pos];
        pos += 1;
        expected |= @as(usize, b & 0x7f) << shift;
        if ((b & 0x80) == 0) break;
        if (shift > 28) return error.VarintTooLong;
        shift += 7;
    }
    const base = dst.items.len;
    while (dst.items.len - base < expected) {
        if (pos >= src.len) return error.TruncatedElement;
        const tag = src[pos];
        pos += 1;
        const kind = tag & 3;
        if (kind == 0) {
            const n: usize = tag >> 2;
            var length: usize = n + 1;
            if (n >= 60) {
                const extra: usize = n - 59;
                if (pos + extra > src.len) return error.TruncatedLiteralLen;
                var v: usize = 0;
                var i: usize = 0;
                while (i < extra) : (i += 1) v |= @as(usize, src[pos + i]) << @intCast(8 * i);
                length = v + 1;
                pos += extra;
            }
            if (pos + length > src.len) return error.TruncatedLiteral;
            try dst.appendSlice(gpa, src[pos .. pos + length]);
            pos += length;
        } else {
            var length: usize = 0;
            var offset: usize = 0;
            if (kind == 1) {
                length = @as(usize, (tag >> 2) & 7) + 4;
                if (pos >= src.len) return error.TruncatedCopy;
                offset = (@as(usize, tag >> 5) << 8) | @as(usize, src[pos]);
                pos += 1;
            } else if (kind == 2) {
                length = @as(usize, tag >> 2) + 1;
                if (pos + 2 > src.len) return error.TruncatedCopy;
                offset = std.mem.readInt(u16, src[pos..][0..2], .little);
                pos += 2;
            } else {
                length = @as(usize, tag >> 2) + 1;
                if (pos + 4 > src.len) return error.TruncatedCopy;
                offset = std.mem.readInt(u32, src[pos..][0..4], .little);
                pos += 4;
            }
            const produced = dst.items.len - base;
            if (offset == 0 or offset > produced) return error.BadCopyOffset;
            var i: usize = 0;
            while (i < length) : (i += 1) try dst.append(gpa, dst.items[dst.items.len - offset]);
        }
    }
    if (dst.items.len - base != expected) return error.LengthMismatch;
    return pos;
}

/// The decoded body. `map` is a read-only private mapping of the file that `decodeChain` wrote
/// under `decode_spill`. The file is deleted once mapped, so its pages are file-backed and clean,
/// and the kernel can drop them under memory pressure.
pub const Decoded = struct {
    list: ArrayList(u8) = .empty,
    map: ?[]align(std.heap.page_size_min) const u8 = null,

    pub fn bytes(self: *const Decoded) []const u8 {
        return self.map orelse self.list.items;
    }

    pub fn deinit(self: *Decoded, gpa: Allocator) void {
        if (builtin.os.tag != .windows) if (self.map) |m| std.posix.munmap(m);
        self.list.deinit(gpa);
        self.* = .{};
    }
};

/// The directory `decodeChain` writes the decoded body to. Null keeps the body on the heap.
pub var decode_spill: ?struct { io: Io, dir: []const u8 } = null;

const Spill = struct {
    file: Io.File,
    io: Io,
};

fn openSpill(io: Io, dir: []const u8) ?Spill {
    var name: [std.fs.max_path_bytes]u8 = undefined;
    var tries: usize = 0;
    while (tries < 8) : (tries += 1) {
        var r: [8]u8 = undefined;
        io.random(&r);
        const path = std.fmt.bufPrint(&name, "{s}/vwx-decode-{x}.bin", .{ dir, std.mem.readInt(u64, &r, .little) }) catch return null;
        const file = Dir.cwd().createFile(io, path, .{ .read = true, .exclusive = true }) catch |err| switch (err) {
            error.PathAlreadyExists => continue,
            else => return null,
        };
        Dir.cwd().deleteFile(io, path) catch {
            file.close(io);
            return null;
        };
        return .{ .file = file, .io = io };
    }
    return null;
}

pub fn decodeChain(gpa: Allocator, d: []const u8, st: *SnappyStats, dec: *Decoded) !void {
    if (d.len < 0x5c) {
        st.reason = "file too small to hold a preamble";
        return;
    }
    const preamble = @as(usize, std.mem.readInt(u32, d[0x08..][0..4], .big));
    const record1 = @as(usize, std.mem.readInt(u32, d[0x00..][0..4], .big));
    st.start = preamble + record1;
    if (st.start >= d.len) {
        st.reason = "chain start is past end of file";
        return;
    }
    if (decode_spill) |s| if (openSpill(s.io, s.dir)) |f| {
        defer f.file.close(f.io);
        const fresh = st.*;
        if (spillChain(gpa, d, st, f)) |map| {
            dec.map = map;
            return;
        } else |_| st.* = fresh;
    };
    _ = try decodeBlocks(gpa, d, st, &dec.list, null);
    st.decoded = dec.list.items.len;
}

/// Decodes the chain into `f` and maps it. A failed write or map, such as a full disk, returns
/// the error, and `decodeChain` decodes again into the heap.
fn spillChain(gpa: Allocator, d: []const u8, st: *SnappyStats, f: Spill) !?[]align(std.heap.page_size_min) const u8 {
    var block: ArrayList(u8) = .empty;
    defer block.deinit(gpa);
    const written = try decodeBlocks(gpa, d, st, &block, f);
    st.decoded = written;
    if (written == 0) return null;
    if (builtin.os.tag == .windows) return error.Unsupported; // no posix mmap; main never sets a spill there
    return try std.posix.mmap(null, written, .{ .READ = true }, .{ .TYPE = .PRIVATE }, f.file.handle, 0);
}

/// Decodes the blocks from `st.start` into `dst`. With `sink`, each block is written to it and
/// `dst` is cleared, and the return value is the number of bytes written.
fn decodeBlocks(gpa: Allocator, d: []const u8, st: *SnappyStats, dst: *ArrayList(u8), sink: ?Spill) !usize {
    var written: usize = 0;
    var pos = st.start;
    while (pos + 4 <= d.len) {
        const clen = @as(usize, std.mem.readInt(u32, d[pos..][0..4], .little));
        if (clen == 0) {
            st.reason = "zero-length block prefix";
            break;
        }
        if (pos + 4 + clen > d.len) {
            st.reason = "block runs past end of file";
            break;
        }
        const before = dst.items.len;
        const used = snappyBlock(gpa, d[pos + 4 .. pos + 4 + clen], dst) catch |err| {
            dst.shrinkRetainingCapacity(before);
            st.reason = @errorName(err);
            break;
        };
        if (used != clen) {
            dst.shrinkRetainingCapacity(before);
            st.reason = "block did not consume its declared length";
            break;
        }
        if (sink) |f| {
            try f.file.writeStreamingAll(f.io, dst.items);
            written += dst.items.len;
            dst.clearRetainingCapacity();
        }
        st.blocks += 1;
        pos += 4 + clen;
    }
    st.end = pos;
    return written;
}

test "decodeChain: a spill directory gives the same bytes as the heap, from a mapping of a deleted file, and a missing one falls back to the heap" {
    var d = [_]u8{0} ** 0x60 ++ [_]u8{ 6, 0, 0, 0, 4, 0x0C, 'a', 'b', 'c', 'd', 6, 0, 0, 0, 4, 0x0C, 'e', 'f', 'g', 'h', 0, 0, 0, 0 };
    std.mem.writeInt(u32, d[0x08..][0..4], 0x60, .big);
    var tmp = std.testing.tmpDir(.{ .iterate = true });
    defer tmp.cleanup();
    var path: [64]u8 = undefined;
    const dir = try std.fmt.bufPrint(&path, ".zig-cache/tmp/{s}", .{tmp.sub_path});
    var missing_buf: [96]u8 = undefined;
    const missing = try std.fmt.bufPrint(&missing_buf, "{s}/missing", .{dir});
    defer decode_spill = null;
    for ([_]?[]const u8{ null, dir, missing }) |spill_dir| {
        // On Windows the chain is never mapped, so every case decodes into the heap.
        const spill = builtin.os.tag != .windows and spill_dir != null and spill_dir.?.ptr == dir.ptr;
        decode_spill = if (spill_dir) |sd| .{ .io = std.testing.io, .dir = sd } else null;
        var st = SnappyStats{};
        var dec: Decoded = .{};
        defer dec.deinit(std.testing.allocator);
        try decodeChain(std.testing.allocator, &d, &st, &dec);
        try std.testing.expectEqualStrings("abcdefgh", dec.bytes());
        try std.testing.expectEqual(spill, dec.map != null);
        try std.testing.expectEqual(@as(usize, 2), st.blocks);
        try std.testing.expectEqualStrings("zero-length block prefix", st.reason);
    }
    var it = tmp.dir.iterate();
    try std.testing.expect(try it.next(std.testing.io) == null);
}

const TreeStats = struct {
    candidates: usize = 0,
    rejected: usize = 0,
    strings: usize = 0,
    depth: usize = 0,
    /// Trees rejected only because they nest deeper than `max_group_depth`. This
    /// counts a crafted file rather than a real one, which is the point of having it.
    too_deep: usize = 0,
};

const Endian = enum { le, be };

/// Reject a tree nested deeper than this. `parseGroup` recurses once per child
/// group and the nesting depth is attacker-controlled: a crafted 2 MB file of
/// nested groups segfaults the process without a limit. The deepest real document
/// reaches depth 6, so this rejects nothing a writer produces.
const max_group_depth = 64;

/// Read a length or chunk size in the given byte order. Both orders occur in one
/// document, so the caller passes the order.
fn rdSized(d: []const u8, p: usize, e: Endian) usize {
    return if (e == .le)
        @as(usize, std.mem.readInt(u32, d[p..][0..4], .little))
    else
        @as(usize, std.mem.readInt(u32, d[p..][0..4], .big));
}

const TreeSummary = struct {
    validated: usize = 0,
    top: usize = 0,
    bytes: usize = 0,
    strings: usize = 0,
    depth: usize = 0,
};

/// Count the top-level trees in `ranges` - the ones not nested inside another -
/// with the figures that go with them, appending them to `tops`. Nested groups
/// validate too; counting them as well would overstate the coverage.
fn summarise(gpa: Allocator, d: []const u8, ranges: *ArrayList(Range), e: Endian, tops: *ArrayList(Range)) !TreeSummary {
    var s = TreeSummary{};
    s.validated = ranges.items.len;
    std.mem.sort(Range, ranges.items, {}, rangeLess);
    // A range is nested when some earlier-starting range reaches at least as far
    // as it does, so the whole test is one running maximum over the sorted array.
    //
    // The previous version asked the question directly - scan backwards from each
    // range - which is quadratic in the number of validated groups. On the
    // reference document that is ~74k ranges and 2.7e9 comparisons, and it was
    // 24.3 s, or 97% of `decode`, while the per-byte scan it was supposed to be
    // measuring took well under a second.
    //
    // Ranges with an equal start cannot contain each other, because containment
    // needs a strictly smaller start, so each run of equal starts is decided as a
    // group against the maximum from the strictly-earlier starts.
    var best_end: usize = 0;
    var i: usize = 0;
    while (i < ranges.items.len) {
        const start = ranges.items[i].start;
        var group_max: usize = 0;
        var j = i;
        while (j < ranges.items.len and ranges.items[j].start == start) : (j += 1) {
            const r = ranges.items[j];
            if (r.end > group_max) group_max = r.end;
            if (best_end >= r.end) continue;
            try tops.append(gpa, r);
            s.top += 1;
            s.bytes += r.end - r.start;
            var ts = TreeStats{};
            _ = parseGroup(d, r.start, r.end - r.start, 0, &ts, e);
            s.strings += ts.strings;
            if (ts.depth > s.depth) s.depth = ts.depth;
        }
        if (group_max > best_end) best_end = group_max;
        i = j;
    }
    return s;
}

/// Where the chain of back-to-back valid groups that starts at an offset stops
/// (the first offset on it that is not a valid group), and how many groups the
/// chain passes before that.
const GroupRun = struct { stop: usize, count: usize };

/// Value steps a walk takes before it switches to the cached walk.
const cached_walk_after = 16;

/// Every offset of `d` where `parseGroup(d, p, rdSized(d, p + 2, e), ...)` is
/// true, found in one right-to-left pass. A child starts after its parent, so
/// its result is known when the parent needs it and nothing recurses.
const GroupScan = struct {
    d: []const u8,
    e: Endian,
    /// Bit `p` is set iff a valid group starts at `p`. Nested groups and groups
    /// whose first value is longer than 0x10000 bytes are included, because
    /// either can be the child of another group.
    valid: std.DynamicBitSetUnmanaged,
    /// For each set bit of `valid`, where its run of siblings stops. The children
    /// loop of parseGroup starting at `q` succeeds iff the group end is on that
    /// run, so a run that stops before the end rejects the parent at once. On the
    /// reference document the groups at 0x35eefb2 and 0x36197bc each hold 17,408
    /// back-to-back 36-byte children. Every false offset whose value list ended
    /// among them walked the rest of them, 152M child steps in total.
    runs: std.AutoHashMapUnmanaged(usize, GroupRun) = .empty,
    /// Where the value list read from a position ends, with no group end
    /// applied. Only positions that a walk reaches after `cached_walk_after`
    /// steps are stored. False offsets inside one long value list join the same
    /// list, and each of its positions is then walked once.
    value_ends: std.AutoHashMapUnmanaged(usize, usize) = .empty,
    path: ArrayList(usize) = .empty,

    pub const none = std.math.maxInt(usize);

    pub fn init(gpa: Allocator, d: []const u8, e: Endian) !GroupScan {
        return .{ .d = d, .e = e, .valid = try .initEmpty(gpa, d.len + 1) };
    }

    pub fn deinit(s: *GroupScan, gpa: Allocator) void {
        s.valid.deinit(gpa);
        s.runs.deinit(gpa);
        s.value_ends.deinit(gpa);
        s.path.deinit(gpa);
    }

    pub fn run(s: *GroupScan, gpa: Allocator) !void {
        const d = s.d;
        var p: usize = if (d.len >= 10) d.len - 9 else 0;
        while (p > 0) {
            p -= 1;
            const chunk = rdSized(d, p + 2, s.e);
            if (chunk < 10 or p + chunk > d.len) continue;
            const end = p + chunk;
            var q = try s.valueListEnd(gpa, p + 6, end);
            if (q == none) continue;
            if (q < end) {
                const r = s.runAt(q);
                if (r.stop < end) continue;
                if (r.stop == end) {
                    if (r.count > 100000) continue;
                } else {
                    // The end falls inside the run: walk it as parseGroup does.
                    var children: usize = 0;
                    while (q < end) {
                        if (q + 6 > end or !s.valid.isSet(q)) break;
                        q += rdSized(d, q + 2, s.e);
                        children += 1;
                        if (children > 100000) break;
                    }
                    if (q != end or children > 100000) continue;
                }
            }
            s.valid.set(p);
            const r = s.runAt(end);
            try s.runs.put(gpa, p, .{ .stop = r.stop, .count = r.count + 1 });
        }
    }

    pub fn runAt(s: *GroupScan, q: usize) GroupRun {
        if (!s.valid.isSet(q)) return .{ .stop = q, .count = 0 };
        return s.runs.get(q).?;
    }

    /// The position after the `u32 0` that ends the value list at `q`, or
    /// `none` if the list does not end inside `end`.
    pub fn valueListEnd(s: *GroupScan, gpa: Allocator, q0: usize, end: usize) !usize {
        var q = q0;
        var steps: usize = 0;
        while (true) {
            if (q + 4 > end) return none;
            const n = rdSized(s.d, q, s.e);
            q += 4;
            if (n == 0) return q;
            if (q + n > end) return none;
            q += n;
            steps += 1;
            if (steps == cached_walk_after) break;
        }
        // The walk only moves forward, so each bounds check above holds iff
        // the list ends at or before `end`.
        const t = try s.cachedValueListEnd(gpa, q);
        return if (t <= end) t else none;
    }

    pub fn cachedValueListEnd(s: *GroupScan, gpa: Allocator, q: usize) !usize {
        s.path.clearRetainingCapacity();
        var at = q;
        const t = while (true) {
            if (s.value_ends.get(at)) |t| break t;
            if (at + 4 > s.d.len) break none;
            const n = rdSized(s.d, at, s.e);
            if (n == 0) break at + 4;
            try s.path.append(gpa, at);
            at += 4 + n;
            if (at > s.d.len) break none;
        };
        for (s.path.items) |x| try s.value_ends.put(gpa, x, t);
        return t;
    }
};

/// Every offset where a group validates, in ascending order: LE where LE
/// validates, else BE. A top-level group whose first value is longer than
/// 0x10000 bytes is rejected. Nested groups are exempt from that test.
fn scanTrees(gpa: Allocator, stream: []const u8, le_ranges: *ArrayList(Range), be_ranges: *ArrayList(Range)) !void {
    var le: GroupScan = try .init(gpa, stream, .le);
    defer le.deinit(gpa);
    try le.run(gpa);
    var be: GroupScan = try .init(gpa, stream, .be);
    defer be.deinit(gpa);
    try be.run(gpa);
    var p: usize = 0;
    while (p + 10 <= stream.len) : (p += 1) {
        if (le.valid.isSet(p) and rdSized(stream, p + 6, .le) <= 0x10000) {
            try le_ranges.append(gpa, .{ .start = p, .end = p + rdSized(stream, p + 2, .le) });
        } else if (be.valid.isSet(p) and rdSized(stream, p + 6, .be) <= 0x10000) {
            try be_ranges.append(gpa, .{ .start = p, .end = p + rdSized(stream, p + 2, .be) });
        }
    }
}

/// Parse one serialized group at `p` declared to be `chunk` bytes long
/// (chunk includes the 6-byte header). Returns true only if it consumes exactly
/// that many bytes - a false positive elsewhere in the stream must not count.
fn parseGroup(d: []const u8, p: usize, chunk: usize, depth: usize, st: *TreeStats, e: Endian) bool {
    if (chunk < 6 or p + chunk > d.len) return false;
    if (depth > max_group_depth) {
        st.too_deep += 1;
        return false;
    }
    const end = p + chunk;
    var q = p + 6;
    var values: usize = 0;
    while (true) {
        if (q + 4 > end) return false;
        const n = rdSized(d, q, e);
        q += 4;
        if (n == 0) break;
        if (q + n > end) return false;
        // A swapped tree has its payload bytes swapped too, so a UTF-16 marker
        // only means a string in the little-endian reading.
        if (e == .le and n >= 4 and (n & 1) == 0 and d[q] == 0xff and d[q + 1] == 0xfe) st.strings += 1;
        q += n;
        values += 1;
    }
    if (depth > st.depth) st.depth = depth;
    var children: usize = 0;
    while (q < end) {
        if (q + 6 > end) return false;
        const cchunk = rdSized(d, q + 2, e);
        if (!parseGroup(d, q, cchunk, depth + 1, st, e)) return false;
        q += cchunk;
        children += 1;
        if (children > 100000) return false;
    }
    return q == end;
}

const Range = struct { start: usize, end: usize };

fn rangeLess(_: void, a: Range, b: Range) bool {
    return a.start < b.start;
}

/// True if `off` falls inside one of the disjoint top-level trees in `ranges`.
pub fn covered(ranges: []const Range, off: usize) bool {
    var lo: usize = 0;
    var hi: usize = ranges.len;
    while (lo < hi) {
        const mid = lo + (hi - lo) / 2;
        if (ranges[mid].start <= off) lo = mid + 1 else hi = mid;
    }
    if (lo == 0) return false;
    const r = ranges[lo - 1];
    return off >= r.start and off < r.end;
}

/// The node model's smallprint, in one place, because the number below was wrong
/// for a while in a way that was invisible on the document the rest of this file
/// was developed against.
///
/// A node is a `u32` size at +0 covering the whole node, then an **80-byte**
/// header: the marker at +8, the node type at +25, a UUID at +56. The smallest node
/// in the four-document corpus is 80 bytes, and only 7 nodes of 84,817 are below
/// 84 - three td123 at 80 bytes and four td124 at 82.
///
/// A bound of `size >= 84` fits td76, the only type whose minimum is exactly 84 because
/// it appends a 4-byte OSType code to the header. Type 76 is 28% of one document's
/// nodes, and one document holds no node below 84 at all. The bound is not sound in
/// general: it truncates the walk of two other documents to 35 nodes of 35,142 and
/// 13 of 18,240, and because the walk stops early it hides
/// **every** layer record in both documents - 6 and 24 of them.
pub const min_node_size = 80;

/// The marker at +8 of most node headers. Present on 66-85% of nodes depending on
/// the document, so it identifies a header usefully but is not a requirement for
/// one; the marker's value is that a body starting with it is a plain node chain
/// rather than Snappy.
pub const NODE_MAGIC = [4]u8{ 0xa4, 0x2c, 0x79, 0x05 };

/// Whether the body at `start` of file `d` is an uncompressed node chain: its first node has
/// `NODE_MAGIC` at +8, as the 80-, 72- and 56-byte headers place it, or at +4, as the
/// `vw2008_header` places it. Otherwise the body is a chain of Snappy blocks.
pub fn rawNodes(d: []const u8, start: usize) bool {
    if (start > d.len or d.len - start < 12) return false;
    return std.mem.eql(u8, d[start + 8 .. start + 12], &NODE_MAGIC) or std.mem.eql(u8, d[start + 4 .. start + 8], &NODE_MAGIC);
}

/// Node header lengths seen in the corpus, longest first. Every type offset in this
/// file is measured on the 80-byte header. The 72-byte header has no 8 zero bytes at
/// +72, and the 56-byte header also has no 16-byte UUID at +56. Everything after the
/// header is the same: a line (td2) is 140, 132 and 116 bytes, and its `(y, x)`
/// pairs sit at the same distance from the header end in all three. The six clock
/// documents, from the public clock-club repository, are the only ones with a shorter
/// header: 72 when a VW23 writer saved them, 56 for VW20/VW21.
const node_header_lens = [_]usize{ 80, 72, 56 };

/// The node header that Vectorworks 2008 (VW13.0) writes, measured on 15 public documents. It
/// holds the same fields as the 80-byte header in another order, with a 32-bit owner address:
///
/// | field | 40-byte | 80-byte |
/// |---|---|---|
/// | size, u32 | +0 | +0 |
/// | `NODE_MAGIC` or other 4 bytes | +4 | +8 |
/// | (unknown) | +8, 5 bytes | +12, 13 bytes |
/// | type | +13 | +25 |
/// | ref, u16, then 10 bytes | +14 | +26 |
/// | owner address | +26, u32 | +38, u64 |
/// | (unknown) | +30, 10 bytes | +46, 10 bytes |
/// | UUID and 8 zero bytes | absent | +56 |
///
/// Its records are shorter than the 80-byte layout's: a rectangle (td3) is 96 bytes after the
/// header, against 108 in VW24, and a layer name is ASCII. `widenNodes` moves the header fields
/// and the reference list into the 80-byte layout, and leaves every other record as stored, so
/// the commands that read records refuse this layout (`error.Vw2008Layout`).
pub const vw2008_header = 40;

/// A header-length test that the chain cannot run: every size link is the same under
/// every header length, so a walk reaches EOF or stops at the same node under all
/// three. The header length is read from the content instead. A td76 node
/// puts a 4-byte printable OSType code (`NCVS`, `NCLS`) right after the header, so
/// the header length is the largest candidate at which every type-76 node has one.
/// In the 80-byte layout +72 is zero and +56 is the UUID, so the smaller candidates
/// fail there.
pub const NodeLayout = struct {
    header: usize = 80,
    tagged: usize = 0,
    type76: usize = 0,
    /// Nodes widened to the 80-byte header, zero when the stream is already in it.
    widened: usize = 0,
    /// Nodes that also got the 4 bytes of `payload_gap_at`.
    gap_filled: usize = 0,
    /// The references of a `vw2008_header` reference list that `widenNodes` rewrote.
    refs: usize = 0,
    /// The `vw2008_empty` nodes that `widenNodes` left out.
    dropped: usize = 0,
    /// The `skipNode` nodes that `normaliseLayout` left out of an 80-byte stream.
    skipped: usize = 0,
    /// The `vw2008_unread` and `vw2008_unread_list` nodes that `widenNodes` wrote.
    unread: usize = 0,
    unread_lists: usize = 0,
};

/// The type of a header-only node that some `vw2008_header` documents hold right after a rectangle
/// (type 3). It is 40 bytes, all zero apart from its size, its type and 0x40 at +19, in each of the
/// 214 measured. The rectangle before it, and only such a rectangle, holds a u32 at +8 that no
/// reference or owner of the document names. Its purpose is not read. `widenNodes` leaves it out of
/// the stream and counts it; any other node type above 127 stops the walk.
const vw2008_empty = 0x80;

/// A header-only node of type 128 in the 80-byte layout: 80 bytes and no node marker at +8. Bodies
/// that Vectorworks 2022 to 2025 save hold such nodes between objects; apart from the size, the type and
/// 0x40 at +31, only +56..+71 are set. No reference or owner points at one. `normaliseLayout` leaves
/// it out of the stream and counts it; any other node type above 127 stops the walk.
pub fn skipNode(stream: []const u8, off: usize, size: usize) bool {
    return size == min_node_size and off + min_node_size <= stream.len and stream[off + 25] == vw2008_empty and
        !std.mem.eql(u8, stream[off + 8 .. off + 12], &NODE_MAGIC);
}

/// The exporter's own node types, not Vectorworks' (no measured document of any layout holds
/// either). `widenNodes` gives one to every `vw2008_header` record whose payload is not mapped
/// to the 80-byte layout (`vw2008Mapped`), and keeps the document's own type in header +4,
/// which is zero in every node of the other layouts. No reader handles these types, so an
/// unmapped payload is never read at 80-byte offsets. `vw2008_unread_list` is the one for a
/// type that opens a child list (`isPrGroup`), so the tree keeps its shape; the export skips it
/// and what it holds.
pub const vw2008_unread = 126;
pub const vw2008_unread_list = 117;

/// The `vw2008_header` record types whose payloads `widenNodes` maps: the terminator, the layer
/// (rewritten), the reference list (rewritten), the record format and record (rewritten), the
/// resource folders (54, 92), the name table (rewritten), the font table (rewritten), the
/// attached tag record (76, widened when `gtap` or `gorp`), the class definition (rewritten),
/// the end-marker record (125), and the graphic and container records of `vw2008PrefixType`.
pub fn vw2008Mapped(t: u8) bool {
    return switch (t) {
        0, 31, 33, 47, 48, 54, 55, 74, 76, 92, 94, 125 => true,
        else => vw2008PrefixType(t),
    };
}

/// The graphic and container records whose `vw2008_header` payload starts with the 16-byte
/// attribute prefix (`widenPrefix2008`): line (2), rectangle (3), polygon (5), arc (6), text
/// (10), group (11), rounded rectangle (13), symbol instance (15), symbol definition (16), 2D
/// locus (17), polyline (21), extrude (24), lattice (42) and plug-in object (86).
fn vw2008PrefixType(t: u8) bool {
    return switch (t) {
        2, 3, 5, 6, 10, 11, 13, 15, 16, 17, 21, 24, 42, 86 => true,
        else => false,
    };
}

/// Whether `body`, the payload of a `vw2008_header` polygon (type 5, `step = 16`) or polyline
/// (type 21, `step = 36`) after its header, has the measured `52 + step × n` layout.
fn validPoly2008(body: []const u8, step: usize) bool {
    if (body.len < 52 + step) return false;
    const n = @as(usize, std.mem.readInt(u16, body[50..52], .little));
    return n > 0 and body.len == 52 + step * n;
}

/// The 2008 and 80-byte fixed-area widths of a record format (type 47) whose `body` after the
/// 40-byte header has `count` 28-byte fields from `+12`, or null when a field offset disagrees.
const FormatWidths2008 = struct { count: u32, w2008: u16, w80: u16 };

fn formatWidths2008(body: []const u8) ?FormatWidths2008 {
    if (body.len < 12) return null;
    const count = std.mem.readInt(u32, body[0..4], .little);
    if (count > 1024 or body.len < 12 + 28 * @as(usize, count)) return null;
    var w2008: usize = 0;
    var w80: usize = 0;
    for (0..@as(usize, count)) |k| {
        const fb = body[12 + 28 * k ..][0..28];
        const style = std.mem.readInt(u16, fb[0..2], .little);
        const fo = @as(usize, std.mem.readInt(u16, fb[2..4], .little));
        if (fo != w2008 or fb[6] > 20) return null;
        const step80: usize = switch (style) {
            27 => 1,
            2, 28 => 2,
            3, 7, 10, 11, 20, 21, 22 => 10,
            4, 8, 9, 14, 18, 19 => 8,
            else => 4,
        };
        w2008 += if (step80 == 8) 4 else step80;
        w80 += step80;
    }
    if (w2008 > 0xffff or w80 > 0xffff) return null;
    return .{ .count = count, .w2008 = @intCast(w2008), .w80 = @intCast(w80) };
}

/// Whether `body`, the payload of a `vw2008_header` record (type 48) after its header, matches
/// the format `fw` of its format ref at `+0`, with every text slice inside `body`.
fn validRecord2008(body: []const u8, fmt_body: []const u8, fw: FormatWidths2008) bool {
    if (body.len < 6 + @as(usize, fw.w2008)) return false;
    for (0..@as(usize, fw.count)) |k| {
        const fb = fmt_body[12 + 28 * k ..][0..28];
        const style = std.mem.readInt(u16, fb[0..2], .little);
        const fo = @as(usize, std.mem.readInt(u16, fb[2..4], .little));
        switch (style) {
            4, 8, 9, 14, 18, 19 => {
                const ln = @as(usize, std.mem.readInt(u16, body[6 + fo ..][0..2], .little));
                const so = @as(usize, std.mem.readInt(u16, body[6 + fo + 2 ..][0..2], .little));
                if (so < fw.w2008 or 6 + so + ln > body.len) return false;
            },
            else => {},
        }
    }
    return true;
}

/// Whether `body`, the payload of a `vw2008_header` lattice node (type 42) after its header, has
/// the measured `24 + 24 × cols × rows` layout.
fn validLattice2008(body: []const u8) bool {
    if (body.len < 24) return false;
    const cols = @as(usize, std.mem.readInt(u16, body[20..22], .little));
    const rows = @as(usize, std.mem.readInt(u16, body[22..24], .little));
    return cols > 0 and rows > 0 and cols * rows <= 0xffff and body.len == 24 + 24 * cols * rows;
}

/// Whether `body`, the payload of a `vw2008_header` text node (type 10) after its header, has the
/// measured `166 + 2L + 18S + 4R + 10T + 10n` layout.
fn validText2008(body: []const u8) bool {
    if (body.len < 166) return false;
    const nt = @as(usize, std.mem.readInt(u16, body[72..74], .little));
    const n = @as(usize, std.mem.readInt(u16, body[74..76], .little));
    const nl = @as(usize, std.mem.readInt(u16, body[160..162], .little));
    const ns = @as(usize, std.mem.readInt(u16, body[162..164], .little));
    const nr = @as(usize, std.mem.readInt(u16, body[164..166], .little));
    if (n == 0 or n > 4096) return false;
    return body.len == 166 + 2 * nl + 18 * ns + 4 * nr + 10 * nt + 10 * n;
}

/// The 24-byte attribute prefix of an 80-byte graphic record from the 16-byte one `p` of a
/// `vw2008_header` record. Measured over the 1,719 lines, loci, rectangles and arcs of 15
/// documents, each field matches the one the readers take at 80-byte offsets:
///
/// | field | 16-byte | 24-byte |
/// |---|---|---|
/// | line style (0 none, 2 solid) | `+0`, i8 | `+0`, i32 (`+0x50`) |
/// | line weight in mils (2 to 39) | `+1`, u8 | `+4`, u16 (`+0x54`) |
/// | colours and pen, `64 64` | `+2`, 10 bytes | `+6`, 10 bytes (`+0x56` to `+0x5f`) |
/// | fill pattern (0 or 1) | `+12`, i16 | `+20`, i32 (`+0x64`) |
/// | zero in every record | `+14`, 2 bytes | `+16`, 4 bytes (`+0x60`) |
fn widenPrefix2008(p: *const [16]u8, o: *[24]u8) void {
    @memset(o, 0);
    std.mem.writeInt(i32, o[0..4], @as(i8, @bitCast(p[0])), .little);
    std.mem.writeInt(u16, o[4..6], p[1], .little);
    @memcpy(o[6..16], p[2..12]);
    @memcpy(o[16..18], p[14..16]);
    std.mem.writeInt(i32, o[20..24], std.mem.readInt(i16, p[12..14], .little), .little);
}

/// The document's own type of the node at `off`: header +4 for a `vw2008_unread` or
/// `vw2008_unread_list` node, else the type at +25.
pub fn ownType(stream: []const u8, off: usize) u8 {
    const t = stream[off + 25];
    return if (t == vw2008_unread or t == vw2008_unread_list) stream[off + 4] else t;
}

/// Whether `n`, the node after one of type `prev`, is a `vw2008_empty` node.
fn isVw2008Empty(n: []const u8, prev: u8) bool {
    if (n.len != vw2008_header or prev != 3 or n[13] != vw2008_empty or n[19] != 0x40) return false;
    for (n[4..], 4..) |b, i| if (i != 13 and i != 19 and b != 0) return false;
    return true;
}

/// A VW20..VW23 rectangle (td3) and polyline (td21) lack the 4 bytes that VW24+
/// holds at +136, after the bounding box. Those bytes are zero in all 756 boxes and
/// 976 polylines of three documents. A fourth holds nonzero bytes there in 93 of its 5558
/// polylines and 8 of its 891 boxes. With 4
/// zero bytes inserted there, all 96 old polylines satisfy `size == 144 + 36n` with
/// `n` at +142, and all 3 old boxes are 188 bytes with a unit vector at +156. As
/// stored, none does. A plug-in object (td86) under the 56-byte header is 348
/// bytes where VW24 holds 433: with 4 zero bytes at +136, its 16-byte block, its 80 bytes of
/// boxes, the `ffffffff` word and the 9×f64 matrix and 3×f64 translation sit where VW24 holds
/// them (`+140`, `+156`, `+236`, `+240`, `+312`) in all 8 plug-ins of one VW21 document. No
/// 72-byte header document here holds a plug-in, and VW23 plug-ins under the 80-byte header
/// already hold the 4 bytes, so `payload_gap_56_types` takes it for the 56-byte header only.
/// Types 6, 11, 54, 57, 65 and 78 are also 4 bytes shorter in those files, but no field of
/// theirs was checked, so they are left as stored.
const payload_gap_at = 136;

const payload_gap_types = [_]u8{ 3, 21 };
const payload_gap_56_types = [_]u8{86};

fn detectLayout(stream: []const u8) NodeLayout {
    if (detect2008(stream)) |lay| return lay;
    var hits = [_]usize{0} ** node_header_lens.len;
    var n76: usize = 0;
    var off: usize = 0;
    const floor = node_header_lens[node_header_lens.len - 1];
    while (off + floor <= stream.len) {
        const size = @as(usize, std.mem.readInt(u32, stream[off..][0..4], .little));
        if (size < floor or off + size > stream.len) break;
        if (skipNode(stream, off, size)) {
            off += size;
            continue;
        }
        if (stream[off + 25] > 127) break;
        if (stream[off + 25] == 76) {
            n76 += 1;
            for (node_header_lens, 0..) |h, i| {
                if (h + 4 <= size and isPrintableTag(stream[off + h ..][0..4])) hits[i] += 1;
            }
        }
        off += size;
    }
    for (node_header_lens, 0..) |h, i| {
        if (n76 != 0 and hits[i] == n76) return .{ .header = h, .tagged = hits[i], .type76 = n76 };
    }
    // No candidate is unanimous: keep the 80-byte reading, which is what this reader
    // did before it knew of other layouts, and report the counts for the 80 test.
    return .{ .header = 80, .tagged = hits[0], .type76 = n76 };
}

/// The `vw2008_header` layout, chosen when the first node has `NODE_MAGIC` at +4 and not at +8,
/// and every type-76 node of the chain, its type read at +13, has a printable tag at +40.
fn detect2008(stream: []const u8) ?NodeLayout {
    const h = vw2008_header;
    if (stream.len < 12 or !std.mem.eql(u8, stream[4..8], &NODE_MAGIC) or std.mem.eql(u8, stream[8..12], &NODE_MAGIC)) return null;
    var n76: usize = 0;
    var tagged: usize = 0;
    var off: usize = 0;
    while (off + h <= stream.len) {
        const size = @as(usize, std.mem.readInt(u32, stream[off..][0..4], .little));
        if (size < h or off + size > stream.len) break;
        if (stream[off + 13] == 76) {
            n76 += 1;
            if (h + 4 <= size and isPrintableTag(stream[off + h ..][0..4])) tagged += 1;
        }
        off += size;
    }
    if (n76 == 0 or tagged != n76) return null;
    return .{ .header = h, .tagged = tagged, .type76 = n76 };
}

fn isPrintableTag(b: *const [4]u8) bool {
    for (b) |c| if (c < 0x20 or c > 0x7e) return false;
    return true;
}

/// Rewrite a stream with a shorter header into the 80-byte layout: zero bytes go in
/// at the end of each header and the size at +0 grows by the same count. Saved
/// addresses (`+0x26`, the ref list) are memory addresses, and header fields below
/// +56 are the same in every layout, so nothing else needs changing. Where the chain
/// stops, the rest is copied unchanged, so the walk stops at the same node and says
/// why.
fn widenNodes(gpa: Allocator, stream: []const u8, lay: *NodeLayout, dst: *ArrayList(u8)) !void {
    if (lay.header == vw2008_header) return widen2008(gpa, stream, lay, dst);
    const pad = 80 - lay.header;
    var off: usize = 0;
    while (off + lay.header <= stream.len) {
        const size = @as(usize, std.mem.readInt(u32, stream[off..][0..4], .little));
        if (size < lay.header or off + size > stream.len or stream[off + 25] > 127) break;
        const at = dst.items.len;
        try dst.appendSlice(gpa, stream[off .. off + lay.header]);
        try dst.appendNTimes(gpa, 0, pad);
        const body = stream[off + lay.header .. off + size];
        var grow = pad;
        const split = payload_gap_at - 80;
        const gap = std.mem.indexOfScalar(u8, &payload_gap_types, stream[off + 25]) != null or
            (lay.header == 56 and std.mem.indexOfScalar(u8, &payload_gap_56_types, stream[off + 25]) != null);
        if (gap and body.len >= split) {
            try dst.appendSlice(gpa, body[0..split]);
            try dst.appendNTimes(gpa, 0, 4);
            try dst.appendSlice(gpa, body[split..]);
            grow += 4;
            lay.gap_filled += 1;
        } else {
            try dst.appendSlice(gpa, body);
        }
        std.mem.writeInt(u32, dst.items[at..][0..4], @intCast(size + grow), .little);
        lay.widened += 1;
        off += size;
    }
    try dst.appendSlice(gpa, stream[off..]);
}

/// `widenNodes` for the `vw2008_header`: each header's fields go to their 80-byte offsets, with
/// zero bytes in the gaps. The u32 at +8, nonzero where a `vw2008_empty` node follows, becomes
/// the u64 at +16 that is nonzero where attached nodes follow, and the byte at +12 goes to +24.
/// The owner address becomes a u64. A layer record is rewritten by `appendLayer2008`. A record
/// that `vw2008Mapped` does not take gets `vw2008_unread` or `vw2008_unread_list`. The reference list (td33) holds a u32 count
/// n, then n + 1 u32 addresses from reference 0. It becomes the 80-byte list, a u32 count of
/// n + 1, then per reference its address as a u64 and 4 zero bytes, so that reference r sits at
/// +84 + 12r. A `vw2008_empty` node is left out. Every other record is copied as stored.
fn widen2008(gpa: Allocator, stream: []const u8, lay: *NodeLayout, dst: *ArrayList(u8)) !void {
    const h = vw2008_header;
    var off: usize = 0;
    var prev: u8 = 0;
    // The open child lists, innermost last: whether each was opened by a `vw2008_unread_list`
    // node, and how many of those are open. Everything inside one is unread too.
    var lists: std.ArrayList(bool) = .empty;
    defer lists.deinit(gpa);
    var unread_open: usize = 0;
    const ExtrudeState = struct {
        z: [16]u8,
        pending_rect: ?usize = null,
    };
    var extrudes: std.ArrayList(?ExtrudeState) = .empty;
    defer extrudes.deinit(gpa);
    const FormatState = struct {
        body: []const u8,
        fw: FormatWidths2008,
    };
    var formats = std.AutoHashMap(u16, FormatState).init(gpa);
    defer formats.deinit();
    {
        var sc: usize = 0;
        var sprev: u8 = 0;
        while (sc + h <= stream.len) {
            const sz = @as(usize, std.mem.readInt(u32, stream[sc..][0..4], .little));
            if (sz < h or sc + sz > stream.len) break;
            const sn = stream[sc .. sc + sz];
            if (isVw2008Empty(sn, sprev)) {
                sprev = vw2008_empty;
                sc += sz;
                continue;
            }
            sprev = sn[13];
            if (sn[13] == 47) {
                const ref = std.mem.readInt(u16, sn[14..16], .little);
                if (ref != 0 and !formats.contains(ref)) if (formatWidths2008(sn[h..])) |fw| {
                    try formats.put(ref, .{ .body = sn[h..], .fw = fw });
                };
            }
            sc += sz;
        }
    }
    while (off + h <= stream.len) {
        const size = @as(usize, std.mem.readInt(u32, stream[off..][0..4], .little));
        if (size < h or off + size > stream.len) break;
        const n = stream[off .. off + size];
        if (isVw2008Empty(n, prev)) {
            lay.dropped += 1;
            prev = vw2008_empty;
            off += size;
            continue;
        }
        prev = n[13];
        if (extrudes.items.len > 0) if (extrudes.items[extrudes.items.len - 1]) |*ex| {
            if (ex.pending_rect) |ro| {
                if (n[13] == 42 and validLattice2008(n[h..])) {
                    ex.pending_rect = null;
                } else if (n[13] == 0 or n[13] == 3) {
                    try appendSyntheticLattice2008(gpa, dst, ro, ex.z);
                    ex.pending_rect = null;
                }
            }
        };
        const at = dst.items.len;
        try dst.appendNTimes(gpa, 0, 80);
        const w = dst.items[at..][0..80];
        @memcpy(w[8..12], n[4..8]);
        std.mem.writeInt(u64, w[16..24], std.mem.readInt(u32, n[8..12], .little), .little);
        w[24] = n[12];
        w[25] = n[13];
        // A type above 127 keeps its byte, so the walk stops there.
        const count = if (n.len >= h + 8) std.mem.readInt(u32, n[h..][0..4], .little) else 0;
        const fcount = if (n.len >= h + 4) std.mem.readInt(u16, n[h..][0..2], .little) else 0;
        const fmt47 = if (n[13] == 47) formatWidths2008(n[h..]) else null;
        const rec48_fmt = if (n[13] == 48 and n.len >= h + 6 and count <= 0xffff) formats.get(@intCast(count)) else null;
        const bad_table = (n[13] == 47 and fmt47 == null) or
            (n[13] == 48 and (rec48_fmt == null or !validRecord2008(n[h..], rec48_fmt.?.body, rec48_fmt.?.fw))) or
            (n[13] == 54 and n.len != h + 56) or
            (n[13] == 55 and (n.len < h + 4 + 68 or n.len != h + 4 + 68 * (@as(usize, count) + 1))) or
            (n[13] == 74 and (n.len < h + 2 + 262 or n.len != h + 2 + 262 * @as(usize, fcount) or std.mem.readInt(u16, n[h + 2 ..][0..2], .little) != 0)) or
            (n[13] == 76 and !(n.len == h + 4 and (std.mem.eql(u8, n[h..][0..4], "gtap") or std.mem.eql(u8, n[h..][0..4], "gorp")))) or
            (n[13] == 92 and n.len != h + 56) or
            (n[13] == 94 and n.len != h + 68) or
            (n[13] == 125 and (n.len != h + 20 or unread_open != 0));
        const short = vw2008PrefixType(n[13]) and (n.len < h + 16 or unread_open != 0 or
            (n[13] == 5 and !validPoly2008(n[h..], 16)) or
            (n[13] == 10 and !validText2008(n[h..])) or
            (n[13] == 11 and n.len != h + 104) or
            (n[13] == 13 and n.len != h + 112) or
            (n[13] == 15 and n.len != h + 162) or
            (n[13] == 16 and n.len != h + 242) or
            (n[13] == 21 and !validPoly2008(n[h..], 36)) or
            (n[13] == 24 and n.len != h + 224) or
            (n[13] == 42 and !validLattice2008(n[h..])) or
            (n[13] == 86 and n.len != h + 252));
        const opens = main.isPrGroup(n[13]);
        if (n[13] != 0 and n[13] <= 127 and (!vw2008Mapped(n[13]) or bad_table or short)) {
            w[4] = n[13];
            w[25] = if (opens) vw2008_unread_list else vw2008_unread;
            if (opens) lay.unread_lists += 1 else lay.unread += 1;
        }
        if (n[13] == 0) {
            if (lists.pop()) |was| unread_open -= @intFromBool(was);
            _ = extrudes.pop();
        } else if (opens) {
            try lists.append(gpa, w[25] == vw2008_unread_list);
            unread_open += @intFromBool(w[25] == vw2008_unread_list);
            try extrudes.append(gpa, if (w[25] == 24) .{ .z = n[h + 204 ..][0..16].* } else null);
        }
        @memcpy(w[26..38], n[14..26]);
        std.mem.writeInt(u64, w[38..46], std.mem.readInt(u32, n[26..30], .little), .little);
        @memcpy(w[46..56], n[30..40]);
        const body = n[h..];
        // A retyped record is copied as stored: nothing reads it.
        const kept = w[25] == n[13];
        if (kept and n[13] == 33 and body.len >= 8 and body.len == 4 + 4 * (@as(usize, count) + 1)) {
            var cb: [4]u8 = undefined;
            std.mem.writeInt(u32, &cb, count + 1, .little);
            try dst.appendSlice(gpa, &cb);
            for (0..count + 1) |r| {
                var e = [_]u8{0} ** 12;
                std.mem.writeInt(u64, e[0..8], std.mem.readInt(u32, body[4 + 4 * r ..][0..4], .little), .little);
                try dst.appendSlice(gpa, &e);
            }
            lay.refs = count + 1;
        } else if (kept and n[13] == 31) {
            try appendLayer2008(gpa, dst, body);
        } else if (kept and n[13] == 47) {
            try appendRecordFormat2008(gpa, dst, body, fmt47.?);
        } else if (kept and n[13] == 48) {
            try appendRecord2008(gpa, dst, body, rec48_fmt.?.body, rec48_fmt.?.fw);
        } else if (kept and n[13] == 55) {
            try appendNameTable2008(gpa, dst, body, count);
        } else if (kept and n[13] == 74) {
            try appendFontTable2008(gpa, dst, body, fcount);
        } else if (kept and n[13] == 94) {
            try appendClass2008(gpa, dst, body[0..68]);
        } else if (kept and n[13] == 10) {
            try appendText2008(gpa, dst, body);
            lay.gap_filled += 1;
        } else if (kept and n[13] == 15) {
            try appendSymbolInstance2008(gpa, dst, body[0..162]);
            lay.gap_filled += 1;
        } else if (kept and n[13] == 16) {
            try appendSymbolDef2008(gpa, dst, body[0..242]);
            lay.gap_filled += 1;
        } else if (kept and n[13] == 24) {
            try appendExtrude2008(gpa, dst, body[0..224]);
            lay.gap_filled += 1;
        } else if (kept and n[13] == 42) {
            try appendLattice2008(gpa, dst, body);
        } else if (kept and n[13] == 86) {
            try appendPlugin2008(gpa, dst, body[0..252]);
            lay.gap_filled += 1;
        } else if (kept and vw2008PrefixType(n[13])) {
            var pre: [24]u8 = undefined;
            widenPrefix2008(body[0..16], &pre);
            try dst.appendSlice(gpa, &pre);
            const split = payload_gap_at - 80 - 24 + 16;
            if ((n[13] == 3 or n[13] == 5 or n[13] == 11 or n[13] == 13 or n[13] == 21) and body.len >= split) {
                try dst.appendSlice(gpa, body[16..split]);
                try dst.appendNTimes(gpa, 0, 4);
                try dst.appendSlice(gpa, body[split..]);
                lay.gap_filled += 1;
            } else try dst.appendSlice(gpa, body[16..]);
        } else {
            try dst.appendSlice(gpa, body);
        }
        std.mem.writeInt(u32, dst.items[at..][0..4], @intCast(dst.items.len - at), .little);
        if (kept and n[13] == 3 and dst.items.len - at == 188 and extrudes.items.len > 0) {
            if (extrudes.items[extrudes.items.len - 1]) |*ex| ex.pending_rect = at;
        }
        lay.widened += 1;
        off += size;
    }
    try dst.appendSlice(gpa, stream[off..]);
}

/// The record of a `vw2008_header` layer, `body` after its header, appended to `dst` as the
/// VW20/VW21 layer record that `findPascalLayerName` reads: the Pascal name at +204
/// (`body + 108`), the hidden i16 from `body + 172` at +268 (`pascal_layer_hidden_at`) and the
/// layer scale from `body + 204` at +300 (`pascal_layer_scale_at`) with `pascal_layer_scale_mark`
/// at +4, the layer kind at `pascal_layer_kind_at` (+614, `body + 518`: 1 design, 2 sheet), and
/// zero elsewhere, so the elevation is 0.
fn appendLayer2008(gpa: Allocator, dst: *ArrayList(u8), body: []const u8) !void {
    const at = dst.items.len - 80;
    try dst.appendNTimes(gpa, 0, pascal_layer_record - 80);
    const r = dst.items[at..][0..pascal_layer_record];
    if (body.len > 108) {
        const nl = @min(@as(usize, body[108]), 63, body.len - 109);
        r[pascal_layer_name_at] = @intCast(nl);
        @memcpy(r[pascal_layer_name_at + 1 ..][0..nl], body[109..][0..nl]);
    }
    if (body.len >= 174) {
        const hid = std.mem.readInt(i16, body[172..174], .little);
        if (hid == 0 or hid == -1) @memcpy(r[pascal_layer_hidden_at..][0..2], body[172..174]);
    }
    if (body.len >= 212) {
        r[4] = pascal_layer_scale_mark;
        @memcpy(r[pascal_layer_scale_at..][0..8], body[204..212]);
    }
    r[pascal_layer_kind_at] = if (body.len > 518 and (body[518] == 1 or body[518] == 2)) body[518] else 1;
}

/// The name table (type 55) of a `vw2008_header` document, `body` after its header, appended to
/// `dst` as the 80-byte layout that `parseNameTable` reads. In all 15 documents `body` has length
/// `4 + 68(count + 1)`: a `u32` entry count at `+0`, a 68-byte zero slot at `+4`, and `count`
/// 68-byte slots from `+72`, each holding a `u32` ref at `+0` and a Pascal string of up to 63
/// bytes at `+4`. The 80-byte record holds `count + 1` at `+88`, then from `+92` one `(u32 ref,
/// u32 byte_len, utf16le, u16 0)` entry per slot, padded to at least 104 bytes.
fn appendNameTable2008(gpa: Allocator, dst: *ArrayList(u8), body: []const u8, count: u32) !void {
    const at = dst.items.len - 80;
    try dst.appendNTimes(gpa, 0, 12);
    std.mem.writeInt(u32, dst.items[at + 88 ..][0..4], count + 1, .little);
    for (1..@as(usize, count) + 1) |k| {
        const slot = body[4 + 68 * k ..][0..68];
        const nl = @min(@as(usize, slot[4]), 63);
        var head: [8]u8 = undefined;
        @memcpy(head[0..4], slot[0..4]);
        std.mem.writeInt(u32, head[4..8], @intCast(2 * (nl + 1)), .little);
        try dst.appendSlice(gpa, &head);
        for (slot[5..][0..nl]) |c| {
            const u = [2]u8{ c, 0 };
            try dst.appendSlice(gpa, &u);
        }
        try dst.appendNTimes(gpa, 0, 2);
    }
    if (dst.items.len - at < 104) try dst.appendNTimes(gpa, 0, 104 - (dst.items.len - at));
}

/// The class definition (type 94) of a `vw2008_header` document, `body` of 68 bytes after its
/// header, appended to `dst` as the 188-byte record that `class_visibility` and `writer2d` read.
/// Measured over all 226 class records in the 15 documents:
///
/// | field | 68-byte body | 188-byte node |
/// |---|---|---|
/// | use-at-creation (`0x80` bit) | `+0`, u8 | `+80`, u8 |
/// | fill foreground & background | `+2`, 2×u16 | `+82`, 2×u16 |
/// | pen foreground & background | `+6`, 2×u16 | `+86`, 2×u16 |
/// | line style (2 solid, <0 dash) | `+10`, i8 | `+90`, i32 |
/// | line weight in mils (2 to 20) | `+11`, u8 | `+94`, u16 |
/// | fill pattern (0, 1, 2) | `+12`, i16 | `+96`, i32 |
/// | visibility (0 visible, -1 hidden) | `+66`, i16 | `+182`, i16 |
fn appendClass2008(gpa: Allocator, dst: *ArrayList(u8), body: *const [68]u8) !void {
    const at = dst.items.len - 80;
    try dst.appendNTimes(gpa, 0, main.class_visibility.record_size - 80);
    const r = dst.items[at..][0..main.class_visibility.record_size];
    r[80] = body[0];
    @memcpy(r[82..90], body[2..10]);
    std.mem.writeInt(i32, r[90..94], @as(i8, @bitCast(body[10])), .little);
    std.mem.writeInt(u16, r[94..96], body[11], .little);
    std.mem.writeInt(i32, r[96..100], std.mem.readInt(i16, body[12..14], .little), .little);
    @memcpy(r[main.class_visibility.visibility_at..][0..2], body[66..68]);
}

/// The font table (type 74) of a `vw2008_header` document, `body` after its header, appended to
/// `dst` as the `82 + 518 × count` layout that `findFontTable` reads. In all 15 documents `body`
/// has length `2 + 262 × count`: a `u16` entry count at `+0`, then `count` 262-byte entries from
/// `+2`, each holding `u16 0` at `+0`, a `u16` font id at `+2`, and a Pascal font name at `+4`.
fn appendFontTable2008(gpa: Allocator, dst: *ArrayList(u8), body: []const u8, count: u16) !void {
    try dst.appendSlice(gpa, body[0..2]);
    for (0..@as(usize, count)) |i| {
        const slot = body[2 + 262 * i ..][0..262];
        var e = [_]u8{0} ** 518;
        @memcpy(e[0..4], slot[0..4]);
        const nl = @min(@as(usize, slot[4]), 255);
        for (slot[5..][0..nl], 0..) |c, j| std.mem.writeInt(u16, e[4 + 2 * j ..][0..2], c, .little);
        try dst.appendSlice(gpa, &e);
    }
}

/// A text record (type 10) of a `vw2008_header` document, `body` after its header, appended to
/// `dst` as the `262 + 2L + 38S + 4R + 10T + 10n` layout that `emitNode` reads. Measured over all
/// 422 text records in the 15 documents:
/// - `body[0..16]` is the 16-byte attribute prefix (`widenPrefix2008` -> `+80..+104`);
/// - `body[16..48]` is the 4×f64 header box (`+104..+136`), followed by the 4-byte gap at `+136`;
/// - `body[48..140]` is the 24 zero bytes, `u16` tab count `T`, `u16` char count `n`, `(y, x)`
///   alignment point, `(sin, cos)` baseline unit vector, and 28 frame bytes (`+140..+232`);
/// - `body[140]` and `body[141]` are the vertical (1, 3, 5) and horizontal (1, 2, 3) alignment
///   bytes (`+232`, `+233`);
/// - `body[160..166]` holds the `u16` counts `L`, `S`, `R` (`+256..+262`);
/// - from `body[166]`: `2L` line starts, `18S` style records (each holding `u16` font index at
///   `+4`, `u8` face bits at `+6`, and `f64` world text size at `+10`, widened to 38 bytes with
///   font at `+16`, face at `+18`, and size at `+22`), `4R` style runs, `10T` tab stops, `8n`
///   advance widths, and `2n` UTF-16LE units.
fn appendText2008(gpa: Allocator, dst: *ArrayList(u8), body: []const u8) !void {
    var pre: [24]u8 = undefined;
    widenPrefix2008(body[0..16], &pre);
    try dst.appendSlice(gpa, &pre);
    try dst.appendSlice(gpa, body[16..48]);
    try dst.appendNTimes(gpa, 0, 4);
    try dst.appendSlice(gpa, body[48..140]);
    try dst.appendSlice(gpa, body[140..160]);
    try dst.appendNTimes(gpa, 0, 4);
    try dst.appendSlice(gpa, body[160..166]);
    const nl = @as(usize, std.mem.readInt(u16, body[160..162], .little));
    const ns = @as(usize, std.mem.readInt(u16, body[162..164], .little));
    const st_at = 166 + 2 * nl;
    try dst.appendSlice(gpa, body[166..st_at]);
    for (0..ns) |s| {
        const sr = body[st_at + 18 * s ..][0..18];
        var w = [_]u8{0} ** 38;
        @memcpy(w[16..18], sr[4..6]);
        w[18] = sr[6];
        @memcpy(w[20..22], sr[8..10]);
        @memcpy(w[22..30], sr[10..18]);
        try dst.appendSlice(gpa, &w);
    }
    try dst.appendSlice(gpa, body[st_at + 18 * ns ..]);
}

/// An extrude record (type 24) of a `vw2008_header` document, `body` of 224 bytes after its
/// header, appended to `dst` as the 324-byte record that `readPrism` and `readMultiPrism` read.
/// Measured over all 241 extrude records in the 15 documents:
/// - `body[0..16]` is the 16-byte attribute prefix (`widenPrefix2008` -> `+80..+104`);
/// - `body[16..48]` is the 4×f64 header box (`+104..+136`), followed by the 4-byte gap at `+136`;
/// - `body[48..104]` is the 8-byte link and 6×f64 3D box (`+140..+196`), followed by an 8-byte
///   gap at `+196..+204`;
/// - `body[104..176]` is the 9×f64 rotation matrix `M` (`+204..+276`) and `body[176..200]` is the
///   3×f64 translation `t` (`+276..+300`);
/// - `body[200..224]` holds `u32 0`, `f64 z0`, `f64 z1` and `i32 -1` (`+300..+324`).
fn appendExtrude2008(gpa: Allocator, dst: *ArrayList(u8), body: *const [224]u8) !void {
    var pre: [24]u8 = undefined;
    widenPrefix2008(body[0..16], &pre);
    try dst.appendSlice(gpa, &pre);
    try dst.appendSlice(gpa, body[16..48]);
    try dst.appendNTimes(gpa, 0, 4);
    try dst.appendSlice(gpa, body[48..104]);
    try dst.appendNTimes(gpa, 0, 8);
    try dst.appendSlice(gpa, body[104..224]);
}

/// A vertex lattice record (type 42) of a `vw2008_header` document, `body` after its header,
/// appended to `dst` as the `114 + 24n` layout that `prismFromLattice` and `multiLattice` read.
/// Measured over all 107 lattice records in the 15 documents: `body[0..16]` is the 16-byte
/// attribute prefix (`+80..+104`), `body[16..20]` holds 4 flag bytes (`+104..+108`), `body[20..22]`
/// holds the `u16` column count `c` (`+108`), `body[22..24]` holds the `u16` row count `r` (`+110`),
/// and `body[24..]` holds `c × r` 3D points `(x, y, z)`; the 80-byte layout inserts `u16 n = c × r`
/// at `+112`.
fn appendLattice2008(gpa: Allocator, dst: *ArrayList(u8), body: []const u8) !void {
    var pre: [24]u8 = undefined;
    widenPrefix2008(body[0..16], &pre);
    try dst.appendSlice(gpa, &pre);
    try dst.appendSlice(gpa, body[16..24]);
    const cols = std.mem.readInt(u16, body[20..22], .little);
    const rows = std.mem.readInt(u16, body[22..24], .little);
    var nb: [2]u8 = undefined;
    std.mem.writeInt(u16, &nb, cols * rows, .little);
    try dst.appendSlice(gpa, &nb);
    try dst.appendSlice(gpa, body[24..]);
}

/// A synthetic 4×2 vertex lattice node (type 42, 306 bytes) appended to `dst` for the widened
/// rectangle (type 3) at `rect_off` inside a `vw2008_header` extrude whose `z0, z1` bytes are `z`,
/// when the document omitted the cached lattice child after that rectangle (156 of the 241
/// extrudes in the 15 documents). When a stored lattice is present (107 of 107), its 4 columns are
/// `q[3], q[2], q[1], q[0]` of `boxCorners` at `z0` and `z1`.
fn appendSyntheticLattice2008(gpa: Allocator, dst: *ArrayList(u8), rect_off: usize, z: [16]u8) !void {
    var q: [4]main.Pt = undefined;
    if (!main.boxCorners(dst.items, rect_off, 1.0, &q)) return;
    const at = dst.items.len;
    try dst.appendNTimes(gpa, 0, 114 + 24 * 8);
    const node = dst.items[at..][0 .. 114 + 24 * 8];
    std.mem.writeInt(u32, node[0..4], 114 + 24 * 8, .little);
    @memcpy(node[8..12], &NODE_MAGIC);
    node[25] = 42;
    @memcpy(node[38..46], dst.items[rect_off + 38 ..][0..8]);
    @memcpy(node[80..104], dst.items[rect_off + 80 ..][0..24]);
    node[107] = 0x0c;
    std.mem.writeInt(u16, node[108..110], 4, .little);
    std.mem.writeInt(u16, node[110..112], 2, .little);
    std.mem.writeInt(u16, node[112..114], 8, .little);
    for ([_]usize{ 3, 2, 1, 0 }, 0..) |qi, c| {
        for (0..2) |r| {
            const p = node[114 + 24 * (2 * c + r) ..][0..24];
            std.mem.writeInt(u64, p[0..8], @bitCast(q[qi].x), .little);
            std.mem.writeInt(u64, p[8..16], @bitCast(q[qi].y), .little);
            @memcpy(p[16..24], z[8 * r ..][0..8]);
        }
    }
}

/// A symbol instance record (type 15) of a `vw2008_header` document, `body` of 162 bytes after
/// its header, appended to `dst` as the 280-byte record that `symbolDefAddr` and
/// `instancePlacement` read. Measured over all 4 instances in the 15 documents: `body[0..16]` is
/// the 16-byte attribute prefix (`+80..+104`), `body[16..48]` is the 4×f64 header box
/// (`+104..+136`), followed by the 4-byte gap at `+136`, `body[48..50]` is `u16 0` (`+140..+142`),
/// `body[50..54]` is the `u32` definition ref (`+142..+146`), `body[54..58]` is `u32 0`
/// (`+146..+150`), `body[58..130]` is the 9×f64 matrix `M` (`+150..+222`), `body[130..154]` is the
/// 3×f64 translation `t` (`+222..+246`), `body[154..162]` sits at `+246..+254`, and `+254..+280`
/// holds scale type 1 (unit scale).
fn appendSymbolInstance2008(gpa: Allocator, dst: *ArrayList(u8), body: *const [162]u8) !void {
    var pre: [24]u8 = undefined;
    widenPrefix2008(body[0..16], &pre);
    try dst.appendSlice(gpa, &pre);
    try dst.appendSlice(gpa, body[16..48]);
    try dst.appendNTimes(gpa, 0, 4);
    try dst.appendSlice(gpa, body[48..162]);
    var sc = [_]u8{0} ** 26;
    std.mem.writeInt(u16, sc[0..2], 1, .little);
    try dst.appendSlice(gpa, &sc);
}

/// A symbol definition record (type 16) of a `vw2008_header` document, `body` of 242 bytes after
/// its header, appended to `dst` as the 372-byte record that `attdefPoint` reads. `body[0..16]`
/// is the 16-byte attribute prefix (`+80..+104`), `body[16..48]` is the 4×f64 header box
/// (`+104..+136`), followed by the 4-byte gap at `+136`, and `body[48..242]` is padded to 372
/// bytes.
fn appendSymbolDef2008(gpa: Allocator, dst: *ArrayList(u8), body: *const [242]u8) !void {
    var pre: [24]u8 = undefined;
    widenPrefix2008(body[0..16], &pre);
    try dst.appendSlice(gpa, &pre);
    try dst.appendSlice(gpa, body[16..48]);
    try dst.appendNTimes(gpa, 0, 4);
    try dst.appendSlice(gpa, body[48..242]);
    try dst.appendNTimes(gpa, 0, 38);
}

/// A plug-in object record (type 86) of a `vw2008_header` document, `body` of 252 bytes after its
/// header, appended to `dst` as the 352-byte record that `writePluginInsert`, `pluginNestedKey`
/// and `calloutLeader` read. Measured over all 20 plug-in records in the 15 documents:
/// `body[0..16]` is the 16-byte attribute prefix (`+80..+104`), `body[16..48]` is the 4×f64
/// header box (`+104..+136`), followed by the 4-byte gap at `+136`, `body[48..140]` is the 3D box
/// and local box (`+140..+232`), followed by an 8-byte gap at `+232..+240`, `body[140..212]` is
/// the 9×f64 matrix `M` (`+240..+312`), `body[212..236]` is the 3×f64 translation `t`
/// (`+312..+336`), and `body[236..252]` sits at `+336..+352`.
fn appendPlugin2008(gpa: Allocator, dst: *ArrayList(u8), body: *const [252]u8) !void {
    var pre: [24]u8 = undefined;
    widenPrefix2008(body[0..16], &pre);
    try dst.appendSlice(gpa, &pre);
    try dst.appendSlice(gpa, body[16..48]);
    try dst.appendNTimes(gpa, 0, 4);
    try dst.appendSlice(gpa, body[48..140]);
    try dst.appendNTimes(gpa, 0, 8);
    try dst.appendSlice(gpa, body[140..252]);
}

/// A record format (type 47) of a `vw2008_header` document, `body` after its header, appended to
/// `dst` as the `96 + 136N` layout that `parseRecordFormats` reads. Measured over all 146 record
/// formats in the 15 documents: `body[0..4]` is the `u32` field count `N` (`+80`), `body[8..10]`
/// is the `u16` parameter flag (`+88`), and `body[12 + 28k ..][0..28]` is field `k`, holding the
/// `u16` style at `+0`, the `u16` 2008 body offset at `+2`, the 2 number-format bytes at `+4..+6`,
/// and a Pascal field name of up to 20 bytes at `+6`. Each text-like field (styles 4, 8, 9, 14,
/// 18, 19) grows from 4 bytes (`u16 len, u16 off`) to 8 bytes (`u32 len, u32 off`) in the record
/// body, so the field's offset in the widened format is shifted accordingly.
fn appendRecordFormat2008(gpa: Allocator, dst: *ArrayList(u8), body: []const u8, fw: FormatWidths2008) !void {
    try dst.appendSlice(gpa, body[0..12]);
    try dst.appendNTimes(gpa, 0, 4);
    var fo80: u16 = 0;
    for (0..@as(usize, fw.count)) |k| {
        const fb = body[12 + 28 * k ..][0..28];
        const style = std.mem.readInt(u16, fb[0..2], .little);
        var f = [_]u8{0} ** 136;
        @memcpy(f[0..2], fb[0..2]);
        std.mem.writeInt(u16, f[2..4], fo80, .little);
        @memcpy(f[6..8], fb[4..6]);
        const nl = @min(@as(usize, fb[6]), 20);
        for (fb[7..][0..nl], 0..) |c, j| std.mem.writeInt(u16, f[8 + 2 * j ..][0..2], c, .little);
        try dst.appendSlice(gpa, &f);
        fo80 += switch (style) {
            27 => 1,
            2, 28 => 2,
            3, 7, 10, 11, 20, 21, 22 => 10,
            4, 8, 9, 14, 18, 19 => 8,
            else => 4,
        };
    }
}

/// A record (type 48) of a `vw2008_header` document, `body` after its header, appended to `dst`
/// as the 80-byte layout that `recordBody` and `fieldValue` read, using its format's `fmt_body`
/// and `fw`. Measured over all 254 records in the 15 documents: `body[0..4]` is the `u32` format
/// ref (`+80`), `body[4..6]` is `u16 0` (`+82`), `+84..+86` holds `u16 0` (`n = 0`), fixed-width
/// fields copy unchanged, and each text-like field (`u16 len, u16 off` from `body + 6`) becomes
/// `u32 byte_len, u32 byte_off` into the UTF-16LE string area appended after `fw.w80`.
fn appendRecord2008(gpa: Allocator, dst: *ArrayList(u8), body: []const u8, fmt_body: []const u8, fw: FormatWidths2008) !void {
    try dst.appendSlice(gpa, body[0..6]);
    try dst.appendNTimes(gpa, 0, 2);
    const fixed_at = dst.items.len;
    try dst.appendNTimes(gpa, 0, fw.w80);
    var fo80: usize = 0;
    for (0..@as(usize, fw.count)) |k| {
        const fb = fmt_body[12 + 28 * k ..][0..28];
        const style = std.mem.readInt(u16, fb[0..2], .little);
        const fo2008 = @as(usize, std.mem.readInt(u16, fb[2..4], .little));
        switch (style) {
            4, 8, 9, 14, 18, 19 => {
                const ln = @as(usize, std.mem.readInt(u16, body[6 + fo2008 ..][0..2], .little));
                const so = @as(usize, std.mem.readInt(u16, body[6 + fo2008 + 2 ..][0..2], .little));
                const str_off: u32 = @intCast(dst.items.len - fixed_at);
                std.mem.writeInt(u32, dst.items[fixed_at + fo80 ..][0..4], @intCast(2 * ln), .little);
                std.mem.writeInt(u32, dst.items[fixed_at + fo80 + 4 ..][0..4], str_off, .little);
                for (body[6 + so ..][0..ln]) |c| {
                    const u = [2]u8{ c, 0 };
                    try dst.appendSlice(gpa, &u);
                }
                fo80 += 8;
            },
            else => {
                const w: usize = switch (style) {
                    27 => 1,
                    2, 28 => 2,
                    3, 7, 10, 11, 20, 21, 22 => 10,
                    else => 4,
                };
                @memcpy(dst.items[fixed_at + fo80 ..][0..w], body[6 + fo2008 ..][0..w]);
                fo80 += w;
            },
        }
    }
}

/// The stream in the 80-byte layout: `stream` itself, or a widened copy that
/// replaces the contents of `dec`. `stream` may be `dec.bytes()`.
pub fn normaliseLayout(gpa: Allocator, stream: []const u8, lay: *NodeLayout, dec: *Decoded) ![]const u8 {
    lay.* = detectLayout(stream);
    if (lay.header == 80) return dropSkipNodes(gpa, stream, lay, dec);
    var wide: ArrayList(u8) = .empty;
    errdefer wide.deinit(gpa);
    try widenNodes(gpa, stream, lay, &wide);
    dec.deinit(gpa);
    dec.list = wide;
    return dec.list.items;
}

/// `stream` in the 80-byte layout without its `skipNode` nodes, counted in `lay.skipped`: `stream` itself
/// when it holds none, else a copy that replaces the contents of `dec`. The copy keeps the chain from
/// where it breaks unchanged, so every walk stops at the same node as before.
fn dropSkipNodes(gpa: Allocator, stream: []const u8, lay: *NodeLayout, dec: *Decoded) ![]const u8 {
    var off: usize = 0;
    var first: ?usize = null;
    while (off + min_node_size <= stream.len) {
        const size = @as(usize, std.mem.readInt(u32, stream[off..][0..4], .little));
        if (size < min_node_size or off + size > stream.len) break;
        if (skipNode(stream, off, size)) {
            first = off;
            break;
        }
        if (stream[off + 25] > 127) break;
        off += size;
    }
    const start = first orelse return stream;
    var kept: ArrayList(u8) = .empty;
    errdefer kept.deinit(gpa);
    try kept.appendSlice(gpa, stream[0..start]);
    off = start;
    while (off + min_node_size <= stream.len) {
        const size = @as(usize, std.mem.readInt(u32, stream[off..][0..4], .little));
        if (size < min_node_size or off + size > stream.len) break;
        if (skipNode(stream, off, size)) {
            lay.skipped += 1;
        } else {
            if (stream[off + 25] > 127) break;
            try kept.appendSlice(gpa, stream[off .. off + size]);
        }
        off += size;
    }
    try kept.appendSlice(gpa, stream[off..]);
    dec.deinit(gpa);
    dec.list = kept;
    return dec.list.items;
}

/// Where the layer name's `u32` byte length sits inside a td31 layer record. The
/// offset moves with the writer's build and is not ordered by year: +674 in four
/// documents, one of them VW31.6, +676 in
/// `text2bim-2025` (VW30.5, from the public Text2BIM repository), and
/// +658 in `text2bim-2024` (VW29.0). Reading a wrong offset gives a length far too
/// large (`text2bim-2025`: 1835008 at +674, `text2bim-2024`: 4980768 at +674), and in
/// all 113 records of the corpus exactly one candidate decodes. +654 is the three VW23
/// clock documents after `widenNodes`. It is
/// tried last, so a record that decodes at an earlier offset reads as before.
pub const layer_name_offsets = [_]usize{ 674, 676, 658, 654 };

/// The design/sheet byte sits this many bytes before the name's `u32` length: `1`
/// for a design layer and `2` for a sheet layer, in all 113 records. It is +0x24c
/// only when the name is at +674, and the exporter once read it at the fixed +0x24c.
/// That read gave 0 on both `text2bim` documents, so they exported no layer at all
/// while `decode` reported one.
pub const layer_kind_before_name = 86;

/// Bit 0x01 of the byte at this offset of a td31 layer node is set on the layer that was
/// active at save, and clear on every other layer. The byte does not move with the layout:
/// exactly one layer per document has it in every rosetta source (name at +674, 186 of 186),
/// in 150 of the 155 copies saved for 2022 to 2026 (name at +658 and +676), and in every
/// other document of the corpus (+674, +676, +658, and the VW23 clocks, which hold one layer
/// each). It agrees with the reference `$CLAYER` on the rosetta corpus.
const layer_active_at = 31;

/// The `i16` at this offset of a td31 layer node is -1 on a hidden layer and 0 on a visible one.
/// The 13 design layers and 12 sheets of a native capture of one document match it.
/// No other byte pair separates the two groups.
pub const layer_hidden_at = 216;

/// Whether the td31 layer node at `off` is saved hidden (`i16 == -1`). A widened Pascal layer
/// record (VW20/VW21 or a widened `vw2008_header` record, where `findPascalLayerName` decodes the
/// name at `+204` and no UTF-16LE name decodes at `layer_name_offsets`) stores that `i16` at
/// `pascal_layer_hidden_at` (+268), right after the 64-byte Pascal name slot (+204..+268); every
/// other layer record holds it at `layer_hidden_at` (+216).
pub fn layerHidden(stream: []const u8, off: usize) bool {
    if (off + 4 > stream.len) return false;
    const size = @min(@as(usize, std.mem.readInt(u32, stream[off..][0..4], .little)), stream.len - off);
    const at: usize = if (findLayerName(stream, off, size)) |ln| if (ln.utf16) layer_hidden_at else pascal_layer_hidden_at else layer_hidden_at;
    return off + at + 2 <= stream.len and std.mem.readInt(i16, stream[off + at ..][0..2], .little) == -1;
}

/// The `i16` at `pascal_layer_hidden_at` (+268) of the td31 layer record at `off` when it is a
/// Pascal layer record and holds a value other than `0` (visible) and `-1` (hidden); null
/// otherwise. `layerHidden` treats such a layer as visible, and `Complete.unknownLayers` writes a
/// `layer_visibility_unknown` diagnostic row for it.
pub fn pascalLayerUnknownVisibility(stream: []const u8, off: usize) ?i16 {
    if (off + pascal_layer_hidden_at + 2 > stream.len) return null;
    const size = @min(@as(usize, std.mem.readInt(u32, stream[off..][0..4], .little)), stream.len - off);
    const ln = findLayerName(stream, off, size) orelse return null;
    if (ln.utf16) return null;
    const v = std.mem.readInt(i16, stream[off + pascal_layer_hidden_at ..][0..2], .little);
    return if (v == 0 or v == -1) null else v;
}

/// The distance from the name back to the layer elevation that `layerZAt` takes for a name
/// position it does not list. It is right when the name is at +674.
pub const layer_z_before_name = 148;

/// The layer elevation `f64` of a td31 layer node, by where its name sits. Bytes are
/// inserted on both sides of the elevation between layouts, so no single distance from the
/// name holds:
/// - name +674 (2026, 2027): +526. The 9 elevated layers of the rosetta sources read their
///   recipe's elevation there (1250.5, 975.25, 640.75), every other layer 0.0.
/// - name +676 (2025): +526. A 2025 copy's record equals its 2027 source byte for byte up to
///   +542, and only then shifts by 2, so the elevation has not moved.
/// - name +658 (2022 to 2024): +508. The same 9 layers read their elevations there in the
///   2023 copies, 150 bytes before the name; 148 bytes before it reads denormals (3.5e-310).
/// - name +654 (VW23, after `widenNodes`): +506, by the alignment of the VW23 record with
///   the VW20/VW21 one (`pascal_layer_zero_run`). No elevated VW23 layer exists to check it.
pub fn layerZAt(name_at: usize) usize {
    return switch (name_at) {
        674, 676 => 526,
        658 => 508,
        654 => 506,
        else => name_at - layer_z_before_name,
    };
}

/// The layer scale `f64` of a td31 layer node whose name is at +674, +676 or +658; see
/// `layerScaleAt`. One document's design layers read 100.0 and its sheet layers read 1.0. It
/// sets `$LTSCALE`, the size of page-unit hatches, dimension markers and end markers. The bytes
/// up to +508 are equal in `text2bim-2024` and `text2bim-2025`, and both read 50.0 here.
pub const layer_scale_at = 248;

/// The layer view matrix of a td31 layer node whose name is at +674, +676 or +658; see
/// `layerViewAt`. It is 12 `f64`: a row-major 3x3 matrix M, then the translation t in mm. A
/// reference export that applies it writes a layer point p at p M + t. An identity M with t = 0
/// is Top/Plan.
const layer_view_at = 360;

/// The offset of the layer scale, by where the name sits. A record whose name is at +654 (the
/// 72-byte node header that Vectorworks 2018 and 2019 write, after `widenNodes`) holds it 4 bytes
/// earlier, at +244: the 4 such records of the corpus read 1, 1, 1 and 50 there and values such as
/// 1.3e289 at +248. Every other layout holds it at `layer_scale_at`.
pub fn layerScaleAt(name_at: usize) usize {
    return if (name_at == 654) layer_scale_at - 4 else layer_scale_at;
}

/// The offset of the layer view matrix, by where the name sits: +356 when the name is at +654,
/// where the 4 records of the corpus hold the identity with t = 0 and +360 reads denormals
/// (5.3e-315), else `layer_view_at`.
pub fn layerViewAt(name_at: usize) usize {
    return if (name_at == 654) layer_view_at - 4 else layer_view_at;
}

/// The layer scale of the td31 layer node at `off`: `findLayerName`'s, read at `layerScaleAt`,
/// for a record with a UTF-16 name. A Pascal record and a node with no name read
/// `layer_scale_at`, and 1 when that lies past the stream.
pub fn layerScale(stream: []const u8, off: usize) f64 {
    if (off + 4 <= stream.len) {
        const size = @min(@as(usize, std.mem.readInt(u32, stream[off..][0..4], .little)), stream.len - off);
        if (findLayerName(stream, off, size)) |ln| if (ln.utf16) return ln.scale;
    }
    return if (off + layer_scale_at + 8 <= stream.len) coord(stream, off + layer_scale_at) else 1;
}

const LayerKind = enum { design, sheet, other };

/// A layer name inside a td31 layer record: the name bytes, where the `u32` length
/// of the text that follows it starts (the sheet title, empty for a design layer),
/// and the record's design/sheet byte. Null when no candidate offset holds a
/// plausible name.
const LayerName = struct {
    /// UTF-16LE, or 8-bit when `utf16` is false.
    bytes: []const u8,
    utf16: bool = true,
    /// Null in the VW20/VW21 layout, where the title's place is unknown.
    title_len_at: ?usize,
    kind_byte: u8,
    /// False in the Pascal layout, where its place is unknown. See `layer_active_at`.
    active: bool = false,
    /// The elevation, at `layerZAt`.
    z: f64,
    /// The layer scale. 0 in the Pascal layout, where its place is unknown.
    scale: f64 = 0,
    /// The layer view matrix, M then t. Null in the Pascal layout, where its place is unknown.
    view: ?[12]f64 = null,

    /// The one classification `decode` and `dxf` both use.
    pub fn kind(ln: LayerName) LayerKind {
        return switch (ln.kind_byte) {
            1 => .design,
            2 => .sheet,
            else => .other,
        };
    }

    pub fn len(ln: LayerName) usize {
        return if (ln.utf16) ln.bytes.len / 2 else ln.bytes.len;
    }

    /// The low byte of character `i`: the character itself for an ASCII name.
    pub fn char(ln: LayerName, i: usize) u8 {
        return if (ln.utf16) ln.bytes[2 * i] else ln.bytes[i];
    }

    /// The name as UTF-8 in `buf`, cut at a character boundary when `buf` is full. An ASCII
    /// name gives the same bytes as `char` did, character by character.
    pub fn utf8(ln: LayerName, buf: []u8) []const u8 {
        if (ln.utf16) return utf16ToUtf8(buf, ln.bytes);
        const n = @min(ln.bytes.len, buf.len);
        @memcpy(buf[0..n], ln.bytes[0..n]);
        return buf[0..n];
    }

    /// The sheet title is present, which is the older test for a sheet layer. It is
    /// kept as a cross-check on `kind`: the two agree on all 113 records.
    pub fn hasTitle(ln: LayerName, stream: []const u8) ?bool {
        const at = ln.title_len_at orelse return null;
        const tl = @as(usize, std.mem.readInt(u32, stream[at..][0..4], .little));
        return tl % 2 == 0 and tl > 0 and tl <= 256;
    }
};

/// The VW20/VW21 td31 layer record is 788 bytes, 812 after `widenNodes`. It holds
/// the name as an 8-bit Pascal string at +204. Its bytes +508..+559 and +576..+683
/// equal the VW23 record's +452..+503 and +530..+637, except for one byte at +577.
/// The VW23 kind byte at +568 maps to
/// +614 by that alignment. All three records hold 1 there, and each is the one
/// layer of its document. The sheet value is unconfirmed, so only 1 is accepted.
/// The size of that record after `widenNodes`.
const pascal_layer_record = 812;
const pascal_layer_name_at = 204;
const pascal_layer_hidden_at = 268;
const pascal_layer_scale_at = 300;
const pascal_layer_scale_mark = 31;

const pascal_layer_kind_at = 614;

/// The VW23 elevation at +506 lies between the two aligned ranges, where VW23 has
/// 26 bytes and VW20/VW21 has 16 (+560..+575). Its VW20/VW21 offset is unknown.
/// The record is accepted only when all 16 bytes are zero, so the elevation reads
/// 0.0 at every offset in them.
const pascal_layer_zero_run = [2]usize{ 560, 576 };

pub fn findLayerName(stream: []const u8, off: usize, size: usize) ?LayerName {
    for (layer_name_offsets) |q| {
        if (q + 8 > size) continue;
        const nl = @as(usize, std.mem.readInt(u32, stream[off + q ..][0..4], .little));
        // A name is at least one UTF-16 unit, at most 64 of them, and whole units, and holds
        // no control character. Any other character is accepted: a layer can be named in
        // any script, and the name is written to the DXF as UTF-8.
        if (nl < 2 or nl > 128 or nl % 2 != 0) continue;
        if (q + 4 + nl + 4 > size) continue;
        const name = stream[off + q + 4 .. off + q + 4 + nl];
        var ok = true;
        var i: usize = 0;
        while (i < nl) : (i += 2) {
            const cu = std.mem.readInt(u16, name[i..][0..2], .little);
            if (cu < 0x20 or cu == 0x7f or (cu >= 0x80 and cu < 0xa0)) {
                ok = false;
                break;
            }
        }
        if (!ok) continue;
        return .{
            .bytes = name,
            .title_len_at = off + q + 4 + nl,
            .kind_byte = stream[off + q - layer_kind_before_name],
            .active = stream[off + layer_active_at] & 1 != 0,
            .z = coord(stream, off + layerZAt(q)),
            .scale = coord(stream, off + layerScaleAt(q)),
            .view = layerView(stream, off + layerViewAt(q)),
        };
    }
    return findPascalLayerName(stream, off, size);
}

fn layerView(stream: []const u8, at: usize) [12]f64 {
    var v: [12]f64 = undefined;
    for (&v, 0..) |*x, i| x.* = coord(stream, at + 8 * i);
    return v;
}

fn findPascalLayerName(stream: []const u8, off: usize, size: usize) ?LayerName {
    if (size < pascal_layer_zero_run[1] or size <= pascal_layer_kind_at) return null;
    const r = stream[off .. off + size];
    const nl: usize = r[pascal_layer_name_at];
    if (nl < 1 or nl > 63) return null;
    const name = r[pascal_layer_name_at + 1 .. pascal_layer_name_at + 1 + nl];
    for (name) |c| if (c < 0x20 or c >= 0x7f) return null;
    const is_2008 = r[4] == pascal_layer_scale_mark;
    const kb = r[pascal_layer_kind_at];
    if (kb != 1 and !(is_2008 and kb == 2)) return null;
    for (r[pascal_layer_zero_run[0]..pascal_layer_zero_run[1]]) |b| if (b != 0) return null;
    return .{
        .bytes = name,
        .utf16 = false,
        .title_len_at = null,
        .kind_byte = kb,
        .active = is_2008 and r[layer_active_at] & 1 != 0,
        .z = 0.0,
        .scale = if (is_2008) coord(r, pascal_layer_scale_at) else 0,
    };
}

fn printUtf16(out: *Out, bytes: []const u8) void {
    var i: usize = 0;
    while (i + 1 < bytes.len) : (i += 2) {
        const c = bytes[i];
        if (bytes[i + 1] == 0 and c >= 0x20 and c < 0x7f) {
            out.print("{c}", .{c}) catch {};
        } else {
            out.print(".", .{}) catch {};
        }
    }
}

const NodeWalk = struct {
    nodes: usize = 0,
    with_magic: usize = 0,
    types: [128]usize = [_]usize{0} ** 128,
    layers: usize = 0,
    sheets: usize = 0,
    end: usize = 0,
    stopped: []const u8 = "",
    /// Every td31 layer node seen, so that `named` can be reported as a ratio over
    /// what was actually there.
    layer_nodes: usize = 0,
    /// td31 layer nodes whose name decoded.
    named: usize = 0,
    /// Named records whose kind byte is design or sheet and agrees with the title test.
    kind_title_agree: usize = 0,
    /// Named records whose title field is at a known offset.
    titled: usize = 0,
};

/// Where the node chain from `from` breaks, or null when it ends exactly at the end
/// of the stream. The floor is the walk's 80 bytes. `detectLayout` leaves a 56- or
/// 72-byte body unwidened when one type-76 tag is damaged, and the walk of that
/// body stops early and exports nothing after the stop.
pub fn chainBreak(stream: []const u8, from: usize) ?usize {
    var off = from;
    while (off < stream.len) {
        if (off + min_node_size > stream.len) return off;
        const size = @as(usize, std.mem.readInt(u32, stream[off..][0..4], .little));
        if (size < min_node_size or size > stream.len - off or stream[off + 25] > 127) return off;
        off += size;
    }
    return null;
}

/// Walk the document's node chain: each node starts with a u32 size that covers
/// itself, so the next node is at `offset + size`. The marker `a4 2c 79 05` sits
/// at +8 and the node type at +25; see `min_node_size` for why the floor is 80 and
/// not 84. The walk stops rather than guessing when a link does not fit.
fn walkNodes(stream: []const u8) !NodeWalk {
    var w = NodeWalk{};
    var off: usize = 0;
    while (off + min_node_size <= stream.len) {
        const size = @as(usize, std.mem.readInt(u32, stream[off..][0..4], .little));
        if (size < min_node_size) {
            w.stopped = "node size below 80";
            break;
        }
        if (off + size > stream.len) {
            w.stopped = "node runs past end of stream";
            break;
        }
        const t = stream[off + 25];
        if (t > 127) {
            w.stopped = "node type out of range";
            break;
        }
        if (std.mem.eql(u8, stream[off + 8 .. off + 12], &NODE_MAGIC)) w.with_magic += 1;
        w.types[ownType(stream, off) & 0x7f] += 1;
        w.nodes += 1;
        // A layer (td31): a length-prefixed UTF-16LE name, then a second length and
        // text which is the sheet title (empty for a design layer). See
        // layer_name_offsets for why the name's offset is version-dependent.
        if (t == 31) {
            w.layer_nodes += 1;
            if (findLayerName(stream, off, size)) |ln| {
                w.named += 1;
                switch (ln.kind()) {
                    .design => w.layers += 1,
                    .sheet => w.sheets += 1,
                    .other => {},
                }
                if (ln.hasTitle(stream)) |titled| {
                    w.titled += 1;
                    if (ln.kind() != .other and titled == (ln.kind() == .sheet)) w.kind_title_agree += 1;
                }
            }
        }
        off += size;
    }
    w.end = off;
    return w;
}

/// One layer's ownership record, as resolved through the ref list.
const LayerOwner = struct {
    node_off: usize = 0,
    addr: u64 = 0,
    objects: usize = 0,
    sheet: bool = false,
};

/// The largest layer table this will attribute. A real document has tens of
/// layers, so this is a sanity bound and not a limit anyone reaches.
const max_layers = 512;

/// The single td33 node, which holds the saved address of every live
/// reference number as a u64 at `84 + 12*ref`. It precedes the layer records in
/// all four documents seen, so following the chain finds it first. Null when a
/// document has no such node, which is the signal that attribution is not
/// available rather than a reason to guess.
fn findRefList(stream: []const u8) ?struct { off: usize, size: usize } {
    var off: usize = 0;
    while (off + min_node_size <= stream.len) {
        const size = @as(usize, std.mem.readInt(u32, stream[off..][0..4], .little));
        if (size < min_node_size or off + size > stream.len) return null;
        if (stream[off + 25] > 127) return null;
        if (stream[off + 25] == 33 and size >= 84 + 12) return .{ .off = off, .size = size };
        off += size;
    }
    return null;
}

/// Which layer owns which node.
///
/// A node's u64 at +0x26 is the saved address of its owner: for a top-level
/// object that is its layer, for a nested one it is the parent object. A layer
/// record does **not** contain its own address; it carries only its reference
/// number, the u16 at +0x1a. The address is only in the ref list, which is what
/// made this the last piece of the attribution problem - searching the stream for
/// a layer's UUID finds its own record and nothing else.
///
/// Two derivations are therefore available and they are independent: this one
/// follows the address, and the chain position says a node belongs to whichever
/// layer record precedes it. On four documents spanning VW23 to 2026 they agree
/// for all 55 layers, with every node carrying a layer's address lying inside that
/// layer's record-to-record segment. That agreement is the evidence; the address
/// on its own would not be. Nodes whose owner is another object stay
/// unattributed here and are placed by chain containment later.
fn attributeLayers(out: *Out, stream: []const u8, print_each: bool) !usize {
    const rl = findRefList(stream) orelse return 0;
    var owners: [max_layers]LayerOwner = undefined;
    var n: usize = 0;
    var records: usize = 0;
    var off: usize = 0;
    while (off + min_node_size <= stream.len and n < max_layers) {
        const size = @as(usize, std.mem.readInt(u32, stream[off..][0..4], .little));
        if (size < min_node_size or off + size > stream.len or stream[off + 25] > 127) break;
        if (stream[off + 25] == 31) {
            records += 1;
            if (findLayerName(stream, off, size)) |ln| {
                const ref = @as(usize, std.mem.readInt(u16, stream[off + 0x1a ..][0..2], .little));
                const pos = rl.off + 84 + ref * 12;
                if (pos + 8 <= rl.off + rl.size) {
                    owners[n] = .{
                        .node_off = off,
                        .addr = std.mem.readInt(u64, stream[pos..][0..8], .little),
                        .sheet = ln.kind() == .sheet,
                    };
                    n += 1;
                }
            }
        }
        off += size;
    }

    var attributed: usize = 0;
    off = 0;
    while (off + min_node_size <= stream.len) {
        const size = @as(usize, std.mem.readInt(u32, stream[off..][0..4], .little));
        if (size < min_node_size or off + size > stream.len or stream[off + 25] > 127) break;
        // A layer is not owned by a layer.
        if (stream[off + 25] != 31) {
            const owner = std.mem.readInt(u64, stream[off + 0x26 ..][0..8], .little);
            for (owners[0..n]) |*o| {
                if (o.addr == owner) {
                    o.objects += 1;
                    attributed += 1;
                    break;
                }
            }
        }
        off += size;
    }

    try out.print("  layerref ref-list 0x{x:0>8} {d} bytes  resolved {d}/{d}  direct children {d}\n", .{
        rl.off, rl.size, n, records, attributed,
    });
    if (print_each) {
        for (owners[0..n]) |o| {
            const size = @as(usize, std.mem.readInt(u32, stream[o.node_off..][0..4], .little));
            if (findLayerName(stream, o.node_off, size)) |ln| {
                try out.print("    {s} 0x{x:0>8}  ", .{ if (o.sheet) "sheet" else "layer", o.node_off });
                var nb: [256]u8 = undefined;
                try out.print("{s}", .{ln.utf8(&nb)});
                try out.print("  objects {d}\n", .{o.objects});
            }
        }
    }
    return n;
}

/// The node stream of a document, widened to the 80-byte header layout, with the Snappy statistics
/// and the layout figures that `decode` prints.
const BodyStream = struct {
    stream: []const u8,
    /// The body's length before any widening; `stream.len` is larger for a short-header document.
    body_len: usize,
    raw_nodes: bool,
};

/// Null when the declared body start is past the end of the file, which is not a document.
fn bodyStream(
    gpa: Allocator,
    d: []const u8,
    dec: *Decoded,
    st: *SnappyStats,
    lay: *NodeLayout,
) !?BodyStream {
    // The body is either an uncompressed node chain or a chain of Snappy blocks.
    // Older and smaller documents (the VW21/VW23 clock files) keep their nodes
    // uncompressed; the marker at +8 distinguishes the two cases.
    const starts = d.len >= 12;
    st.start = bodyStart(d);
    // The declared body start is two fields read straight out of the file, so it can
    // be past the end - a stub, a truncated file or anything that is not a .vwx at
    // all. It has to be checked before it is used in arithmetic: subtracting it from
    // the file size panics on overflow, which is how a 12-byte file used to crash
    // this command instead of reporting that it is not a document.
    if (starts and st.start > d.len) return null;
    const usable = starts;
    const raw_nodes = usable and rawNodes(d, st.start);
    // The Snappy decode is not a phase of its own. The mark that used to be created here was never
    // stopped, so the phase never reached the report; a mark created inside this function would be
    // counted twice, once as "snappy" and once inside the command's own total.
    if (raw_nodes) {
        st.end = d.len;
        st.decoded = d.len - st.start;
    } else {
        try decodeChain(gpa, d, st, dec);
    }
    const body: []const u8 = if (raw_nodes) d[st.start..] else dec.bytes();
    const body_len = body.len;
    const stream = if (usable) try normaliseLayout(gpa, body, lay, dec) else body;
    return .{ .stream = stream, .body_len = body_len, .raw_nodes = raw_nodes };
}

/// `vwx-export visible <file>`: the nodes a viewer draws, and where they sit, by the export's own walk.
/// It takes seconds on a document of 1,227,307 nodes.
///
/// `--count` prints the number alone.
pub fn cmdVisible(gpa: Allocator, out: *Out, d: []const u8, count_only: bool) !void {
    var st = SnappyStats{};
    var dec: Decoded = .{};
    defer dec.deinit(gpa);
    var lay = NodeLayout{};
    const opened = (try bodyStream(gpa, d, &dec, &st, &lay)) orelse
        return error.BodyStartPastEndOfFile;
    if (lay.header == vw2008_header) return error.Vw2008Layout;
    var tree = try parseTree(gpa, opened.stream);
    defer treeDeinit(&tree, gpa);
    // A node is placed if its outermost container is a layer. Design layers are drawn, sheet layers
    // and the symbol library are not, and a node inside any other container counts nowhere. That is
    // what the Python count computes, over the tree that its outline builder makes from the
    // same stream; a test script compares the two over every fixture, so the two
    // implementations are held equal rather than asserted equal here.
    var count = [_]u32{0} ** 128;
    var order = std.ArrayList(u8).empty;
    defer order.deinit(gpa);
    var sheets: u32 = 0;
    var resources: u32 = 0;
    var placed: u32 = 0;
    for (0..tree.off.len) |i| {
        const t = tree.td[i];
        if (!visibleDrawable(t)) continue;
        var top: u32 = @intCast(i);
        while (tree.parent[top] != Tree.no_node) top = tree.parent[top];
        const top_type = tree.td[top];
        if (top_type == 31) {
            const off = tree.off[top];
            const size = std.mem.readInt(u32, opened.stream[off..][0..4], .little);
            const kind = if (findLayerName(opened.stream, off, size)) |ln| ln.kind() else .other;
            if (kind == .design) {
                if (count[t] == 0) try order.append(gpa, t);
                count[t] += 1;
                placed += 1;
            } else sheets += 1;
        } else if (top_type == 54 or top_type == 57) {
            resources += 1;
        }
    }
    if (count_only) {
        try out.print("{d}\n", .{placed});
        return;
    }
    // The detail line is one `type:count` per type, most first, ties in the order the walk met
    // them: that is Python's `sorted(items, key=-count)` on a dict, which is stable.
    var list: [128]u8 = undefined;
    const many = order.items.len;
    @memcpy(list[0..many], order.items);
    var i: usize = 1;
    while (i < many) : (i += 1) {
        const x = list[i];
        var j = i;
        while (j > 0 and count[list[j - 1]] < count[x]) : (j -= 1) list[j] = list[j - 1];
        list[j] = x;
    }
    try out.print("{d}", .{placed});
    if (many == 0) {
        try out.print(" (nothing placed on a design layer)", .{});
    } else {
        for (list[0..many]) |t| try out.print(" {d}:{d}", .{ t, count[t] });
    }
    try out.print("\n", .{});
    try out.print("# design layers: {d}; sheet layers: {d}; symbol library and resources: {d}\n", .{
        placed, sheets, resources,
    });
}

/// The types the Python outline builder calls drawable, less the two subrecords 41 (a mesh
/// face) and 42 (a vertex lattice): those are children of a line or a polyline and are not
/// objects of their own.
fn visibleDrawable(t: u8) bool {
    return switch (t) {
        2, 3, 5, 6, 10, 11, 12, 13, 15, 17, 21, 24, 25, 34, 40 => true,
        else => false,
    };
}

pub fn cmdDecode(gpa: Allocator, io: Io, out: *Out, d: []const u8, list: bool, tm: *Timings) !void {
    var st = SnappyStats{};
    var dec: Decoded = .{};
    defer dec.deinit(gpa);
    var lay = NodeLayout{};
    const opened = try bodyStream(gpa, d, &dec, &st, &lay);
    if (opened == null) {
        st.reason = "body start is past end of file";
        try out.print("decode\n", .{});
        try out.print("  body     declared start 0x{x:0>8} is past end 0x{x:0>8}\n", .{ st.start, d.len });
        try out.print("  self-check body-ends-at-EOF FAIL\n", .{});
        return error.BodyStartPastEndOfFile;
    }
    const raw_nodes = opened.?.raw_nodes;
    const body_len = opened.?.body_len;
    const stream = opened.?.stream;
    out.print("decode\n", .{}) catch {};
    if (st.start != 0) {
        try out.print("  body     {s}  start 0x{x:0>8}  bytes {d}  end 0x{x:0>8}\n", .{
            if (raw_nodes) "nodes (uncompressed)" else "snappy", st.start, body_len, st.end,
        });
        if (!raw_nodes) try out.print("  snappy   blocks {d}  decoded {d}\n", .{ st.blocks, st.decoded });
    }
    // Printed only for a shorter header, so the report of an 80-byte document is
    // unchanged. Every offset below is in the widened stream.
    if (lay.header != 80) {
        try out.print("  layout   header {d} bytes  type-76 tag at +{d} {d}/{d}  widened {d} nodes to 80  +4 at +{d} in {d}  stream {d} bytes\n", .{
            lay.header, lay.header, lay.tagged, lay.type76, lay.widened, payload_gap_at, lay.gap_filled, stream.len,
        });
        if (lay.header == vw2008_header) try out.print("  layout   fields moved to the 80-byte header; reference list {d} references; {d} empty type-128 nodes after rectangles left out; {d} records and {d} lists of other types not read\n", .{ lay.refs, lay.dropped, lay.unread, lay.unread_lists });
    }
    if (lay.skipped != 0) try out.print("  layout   {d} header-only type-128 nodes left out; every offset below is in the stream without them\n", .{lay.skipped});
    try out.print("  file     size 0x{x:0>8}\n", .{d.len});
    const at_eof = st.end == d.len;
    try out.print("  self-check body-ends-at-EOF {s}\n", .{if (at_eof) "ok" else "FAIL"});
    // A document that does not decode is a failure, not a report with a FAIL line in
    // it: printing FAIL and exiting 0 makes the command useless to a caller that only
    // reads the exit status.
    if (!at_eof or st.reason.len != 0) {
        if (st.reason.len != 0) {
            try out.print("  chain    stopped: {s}\n", .{st.reason});
            // Show what is actually there, so the failure is diagnosable rather than
            // just reported.
            if (st.start + 24 <= d.len) {
                try out.print("  body     ", .{});
                for (d[st.start .. st.start + 24]) |b| try out.print("{x:0>2} ", .{b});
                try out.print("\n", .{});
            }
        }
        try out.flush();
        tm.report(d.len);
        // Below 0x58 bytes the file cannot hold its own length, so nothing says that
        // it was ever longer. That is a stub and exits 1, as `info` and `dxf` do.
        return if (d.len < 0x58) error.FileTooSmall else error.DecodeFailed;
    }

    var le_ranges: ArrayList(Range) = .empty;
    defer le_ranges.deinit(gpa);
    var be_ranges: ArrayList(Range) = .empty;
    defer be_ranges.deinit(gpa);
    var scratch = TreeStats{};
    var mscan = tm.mark("  scan", stream.len);
    // The scan is not a per-offset loop any more. It runs right to left so that a
    // child is decided before its parent, which makes the whole thing one pass with
    // no recursion - see GroupScan. `candidates` is kept for the report.
    scratch.candidates = if (stream.len >= 10) stream.len - 9 else 0;
    try scanTrees(gpa, stream, &le_ranges, &be_ranges);
    mscan.stop();

    // Keep only top-level trees: nested groups validate too, and counting them
    // twice would overstate how much of the document the trees account for.
    var top: ArrayList(Range) = .empty;
    defer top.deinit(gpa);
    var top_be: ArrayList(Range) = .empty;
    defer top_be.deinit(gpa);
    // `summarise` sorts the validated groups and sweeps them, then re-parses each
    // top-level tree for its string and depth figures. Timed per byte order
    // because the two are not comparable in size: LE validates ~71k groups here
    // and BE ~2.9k.
    var mle = tm.mark("  treeLE", stream.len);
    const le = try summarise(gpa, stream, &le_ranges, .le, &top);
    mle.stop();
    var mbe = tm.mark("  treeBE", stream.len);
    const be = try summarise(gpa, stream, &be_ranges, .be, &top_be);
    mbe.stop();

    try out.print("  trees LE {d} top-level from {d} validated  bytes {d}  strings {d}  depth {d}\n", .{
        le.top, le.validated, le.bytes, le.strings, le.depth,
    });
    try out.print("  trees BE {d} top-level from {d} validated  bytes {d}  strings {d}  depth {d}\n", .{
        be.top, be.validated, be.bytes, be.strings, be.depth,
    });
    try out.print("  trees candidates {d}  rejected {d}\n", .{
        scratch.candidates, scratch.candidates - le.validated - be.validated,
    });
    var ms = tm.mark("strings", stream.len);
    // How much of the document the trees do not account for, and where the
    // FF FE string markers fall relative to them.
    var ff: usize = 0;
    var ff_in: usize = 0;
    var q: usize = 0;
    while (q + 2 <= stream.len) : (q += 1) {
        if (stream[q] == 0xff and stream[q + 1] == 0xfe) {
            ff += 1;
            if (covered(top.items, q)) ff_in += 1;
        }
    }
    try out.print("  strings  FF FE markers {d}  inside a tree {d}\n", .{ ff, ff_in });
    ms.stop();

    // The document's node chain. This is the structural backbone: the string and
    // tree scans only approximate it, so the chain is walked explicitly. It was
    // previously scanned on the *compressed* bytes, which is why the node counts
    // were so low - the nodes live in the decoded stream.
    var mn = tm.mark("nodes", 0);
    const nw = try walkNodes(stream);
    mn.stop();
    try out.print("  nodes    {d} walked  {d} with the +8 marker  end 0x{x:0>8}", .{
        nw.nodes, nw.with_magic, nw.end,
    });
    if (nw.stopped.len != 0) try out.print("  stopped: {s}", .{nw.stopped});
    try out.print("\n  nodetype", .{});
    var t: usize = 0;
    while (t < 128) : (t += 1) {
        if (nw.types[t] != 0) try out.print(" {d}:{d}", .{ t, nw.types[t] });
    }
    try out.print("\n", .{});

    // The layer inventory for 1.2: a layer (td31) carries a length-prefixed name, and a
    // second text holds the sheet title (empty for a design layer). Counted as
    // records parsed over records seen, because that is an invariant of any
    // document, unlike the fixture-name check below which only means anything on
    // the benchmark file - "0/11" there is not a failure on any other document.
    // Design and sheet come from the kind byte, which `dxf` also uses.
    try out.print("  layernode {d} records  {d} design  {d} sheet\n", .{
        nw.layer_nodes, nw.layers, nw.sheets,
    });
    try out.print("  self-check layer-records-parsed {d}/{d}\n", .{
        nw.named, nw.layer_nodes,
    });
    try out.print("  self-check layer-kind-matches-title {d}/{d}\n", .{
        nw.kind_title_agree, nw.titled,
    });
    var ml = tm.mark("layers", stream.len);
    // Always reported: its ratio says whether layer attribution worked on a new
    // document. It is two chain
    // walks over data already in cache, so it shares the layers phase rather than
    // reporting a throughput of its own.
    _ = try attributeLayers(out, stream, list);
    ml.stop();

    if (list) {
        try out.print("  trees list (first 20)\n", .{});
        for (top.items[0..@min(top.items.len, 20)]) |r| {
            var s = TreeStats{};
            _ = parseGroup(stream, r.start, r.end - r.start, 0, &s, .le);
            const id = std.mem.readInt(u16, stream[r.start..][0..2], .little);
            try out.print("    0x{x:0>8}  id {d}  chunk {d}  strings {d}  depth {d}\n", .{
                r.start, id, r.end - r.start, s.strings, s.depth,
            });
        }
    }
    // On stderr, so that stdout stays comparable with the committed expectations.
    if (chainBreak(stream, nw.end)) |at| {
        eprint(io, "vwx-export: decode: the node chain breaks at 0x{x:0>8} of 0x{x:0>8}\n", .{ at, stream.len });
        return error.NodeChainBroken;
    }
}

test "findLayerName: the VW20/VW21 record is read only as a design layer with zero elevation bytes, and layerHidden reads +268" {
    var r = [_]u8{0} ** 812;
    std.mem.writeInt(u32, r[0..4], r.len, .little);
    const name = "Design Layer-1";
    r[pascal_layer_name_at] = name.len;
    @memcpy(r[pascal_layer_name_at + 1 ..][0..name.len], name);
    r[pascal_layer_kind_at] = 1;
    const ln = findLayerName(&r, 0, r.len).?;
    try std.testing.expect(!ln.utf16);
    try std.testing.expectEqual(LayerKind.design, ln.kind());
    try std.testing.expectEqual(name.len, ln.len());
    try std.testing.expectEqual(@as(u8, 'D'), ln.char(0));
    try std.testing.expectEqual(@as(?bool, null), ln.hasTitle(&r));
    // A VW20/VW21 Pascal layer holds its visibility i16 at literal +268, right after the
    // 64-byte name slot (+204..+268), and its scale f64 at literal +300.
    try std.testing.expect(!layerHidden(&r, 0));
    try std.testing.expectEqual(@as(?i16, null), pascalLayerUnknownVisibility(&r, 0));
    std.mem.writeInt(i16, r[268..270], -1, .little);
    try std.testing.expect(layerHidden(&r, 0));
    try std.testing.expectEqual(@as(?i16, null), pascalLayerUnknownVisibility(&r, 0));
    // Any other i16 at +268 is treated as visible and reported by `pascalLayerUnknownVisibility`.
    std.mem.writeInt(i16, r[268..270], 2, .little);
    try std.testing.expect(!layerHidden(&r, 0));
    try std.testing.expectEqual(@as(?i16, 2), pascalLayerUnknownVisibility(&r, 0));
    std.mem.writeInt(i16, r[268..270], 0, .little);
    // An 80-byte UTF-16LE layer record with -1 at literal +216 and 0 at +268 is still hidden.
    var r80 = [_]u8{0} ** 720;
    std.mem.writeInt(u32, r80[0..4], r80.len, .little);
    r80[674 - layer_kind_before_name] = 1;
    std.mem.writeInt(u32, r80[674..678], 2, .little);
    r80[678] = 'L';
    std.mem.writeInt(i16, r80[216..218], -1, .little);
    std.mem.writeInt(i16, r80[268..270], 7, .little);
    try std.testing.expect(layerHidden(&r80, 0));
    try std.testing.expectEqual(@as(?i16, null), pascalLayerUnknownVisibility(&r80, 0));
    // Without `pascal_layer_scale_mark` at +4, a VW20/VW21 layer keeps scale 0.
    std.mem.writeInt(u64, r[300..308], @bitCast(@as(f64, 1.0)), .little);
    try std.testing.expectEqual(@as(f64, 0), findLayerName(&r, 0, r.len).?.scale);
    r[4] = pascal_layer_scale_mark;
    std.mem.writeInt(u64, r[300..308], @bitCast(@as(f64, 8.0)), .little);
    try std.testing.expectEqual(@as(f64, 8.0), findLayerName(&r, 0, r.len).?.scale);
    // `layerScale`, which the complete export reads by node, keeps +248 for a Pascal record.
    std.mem.writeInt(u64, r[248..256], @bitCast(@as(f64, 3.0)), .little);
    try std.testing.expectEqual(@as(f64, 3.0), layerScale(&r, 0));
    std.mem.writeInt(u64, r[248..256], 0, .little);
    r[4] = 0;

    r[pascal_layer_kind_at] = 2; // the sheet value is unconfirmed in this layout
    try std.testing.expect(findLayerName(&r, 0, r.len) == null);
    r[pascal_layer_kind_at] = 1;
    r[pascal_layer_zero_run[0] + 3] = 0x40; // the elevation offset is unknown
    try std.testing.expect(findLayerName(&r, 0, r.len) == null);
}

test "findLayerName and layerScale: the scale and view are at +248 and +360, and at +244 and +356 when the name is at +654" {
    for ([_]usize{ 674, 676, 658, 654 }) |q| {
        var r = [_]u8{0} ** 760;
        std.mem.writeInt(u32, r[0..4], 760, .little);
        std.mem.writeInt(u32, r[q..][0..4], 2, .little);
        r[q + 4] = 'L';
        // The other place of each field holds what the 72-byte records hold there.
        const s_at: usize = if (q == 654) 244 else 248;
        const v_at: usize = if (q == 654) 356 else 360;
        const other_s: usize = if (q == 654) 248 else 244;
        std.mem.writeInt(u64, r[other_s..][0..8], @bitCast(@as(f64, 1.3e289)), .little);
        std.mem.writeInt(u64, r[s_at..][0..8], @bitCast(@as(f64, 50)), .little);
        std.mem.writeInt(u64, r[v_at..][0..8], @bitCast(@as(f64, 0.25)), .little);
        try std.testing.expectEqual(s_at, layerScaleAt(q));
        try std.testing.expectEqual(v_at, layerViewAt(q));
        const ln = findLayerName(&r, 0, r.len).?;
        try std.testing.expectEqual(@as(f64, 50), ln.scale);
        try std.testing.expectEqual(@as(f64, 0.25), ln.view.?[0]);
        try std.testing.expectEqual(@as(f64, 50), layerScale(&r, 0));
    }
    var r = [_]u8{0} ** 760;
    std.mem.writeInt(u32, r[676..][0..4], 2, .little);
    r[680] = 'L';
    @memcpy(r[layer_scale_at..][0..10], &[_]u8{ 0, 0, 0, 0, 0, 0, 0x49, 0x40, 0xd4, 0x69 });
    const ln = findLayerName(&r, 0, r.len).?;
    try std.testing.expectEqual(@as(f64, 50), ln.scale);
}

test "layerScale: a node with no layer name reads +248, and 1 when +248 lies past the stream" {
    var r = [_]u8{0} ** 760;
    std.mem.writeInt(u32, r[0..4], 760, .little);
    std.mem.writeInt(u64, r[248..][0..8], @bitCast(@as(f64, 2.5)), .little);
    try std.testing.expectEqual(@as(f64, 2.5), layerScale(&r, 0));
    try std.testing.expectEqual(@as(f64, 1), layerScale(r[0..250], 0));
}

test "findLayerName: the active flag is bit 0x01 of the byte at +31 wherever the name is" {
    for ([_]usize{ 674, 676, 658, 654 }) |q| {
        for ([_]u8{ 65, 64, 192, 0 }, [_]bool{ true, false, false, false }) |b, want| {
            var r = [_]u8{0} ** 760;
            std.mem.writeInt(u32, r[q..][0..4], 2, .little);
            r[q + 4] = 'L';
            r[layer_active_at] = b;
            try std.testing.expectEqual(want, findLayerName(&r, 0, r.len).?.active);
        }
    }
}

test "findLayerName: the elevation is at +526 for names at +674 and +676, +508 at +658, +506 at +654" {
    for ([_]usize{ 674, 676, 658, 654 }, [_]usize{ 526, 526, 508, 506 }) |q, at| {
        var r = [_]u8{0} ** 760;
        std.mem.writeInt(u32, r[q..][0..4], 2, .little);
        r[q + 4] = 'L';
        std.mem.writeInt(u64, r[at..][0..8], @bitCast(@as(f64, 1250.5)), .little);
        const ln = findLayerName(&r, 0, r.len).?;
        try std.testing.expectEqual(@as(f64, 1250.5), ln.z);
    }
}

test "findLayerName: a non-ASCII layer name is read, and its DXF layer name is UTF-8" {
    // "Ébène 2" as UTF-16LE: a layer named in any script must export, not stop the walk.
    const name = [_]u16{ 0xC9, 'b', 0xE8, 'n', 'e', ' ', '2' };
    for ([_]usize{ 674, 676, 658, 654 }) |q| {
        var r = [_]u8{0} ** 760;
        std.mem.writeInt(u32, r[q..][0..4], 2 * name.len, .little);
        for (name, 0..) |cu, i| std.mem.writeInt(u16, r[q + 4 + 2 * i ..][0..2], cu, .little);
        r[q - layer_kind_before_name] = 1;
        const ln = findLayerName(&r, 0, r.len) orelse return error.TestUnexpectedResult;
        try std.testing.expectEqual(LayerKind.design, ln.kind());
        var buf: [64]u8 = undefined;
        try std.testing.expectEqualStrings("\u{C9}b\u{E8}ne 2", ln.utf8(&buf));
        var L = DxfLayer{ .node = 0 };
        nameLayer(&L, ln.utf8(&buf), &.{}, &.{});
        try std.testing.expectEqualStrings("\u{C9}b\u{E8}ne 2", L.name());
    }
    // A control character still rejects the name at that offset.
    var r = [_]u8{0} ** 760;
    std.mem.writeInt(u32, r[674..][0..4], 4, .little);
    std.mem.writeInt(u16, r[678..][0..2], 'A', .little);
    std.mem.writeInt(u16, r[680..][0..2], 0x09, .little);
    try std.testing.expect(findLayerName(&r, 0, r.len) == null);
}

test "findLayerName: the longest non-ASCII layer name keeps every character, and a cut ends between characters" {
    // 64 UTF-16 units, the longest name, is up to 192 bytes of UTF-8, and keeps every character.
    for ([_]u16{ 0xE9, 0x8A2D }, [_]usize{ 128, 192 }) |cu, bytes| {
        var r = [_]u8{0} ** 820;
        std.mem.writeInt(u32, r[674..][0..4], 128, .little);
        for (0..64) |i| std.mem.writeInt(u16, r[678 + 2 * i ..][0..2], cu, .little);
        r[674 - layer_kind_before_name] = 1;
        const ln = findLayerName(&r, 0, r.len) orelse return error.TestUnexpectedResult;
        var buf: [layer_name_bytes]u8 = undefined;
        const u = ln.utf8(&buf);
        try std.testing.expectEqual(bytes, u.len);
        try std.testing.expectEqual(@as(usize, 64), try std.unicode.utf8CountCodepoints(u));
        var L = DxfLayer{ .node = 0 };
        nameLayer(&L, u, &.{}, &.{});
        try std.testing.expectEqualStrings(u, L.name());
        // A buffer too small for the name gets the characters that fit, and no part of one.
        var small: [64]u8 = undefined;
        try std.testing.expect(std.unicode.utf8ValidateSlice(ln.utf8(&small)));
    }
    // Names that differ past a 64-byte prefix stay two layers.
    const set = "\u{8A2D}" ** 22;
    var A = DxfLayer{ .node = 0 };
    nameLayer(&A, set, &.{}, &.{});
    var B = DxfLayer{ .node = 0 };
    nameLayer(&B, set ++ "\u{8A2D}", &.{}, &.{});
    try std.testing.expect(!std.mem.eql(u8, A.name(), B.name()));
    // A name that takes a suffix keeps 53 whole characters before it, as an ASCII name does.
    const euro = "\u{20AC}" ** 62;
    var E = DxfLayer{ .node = 0 };
    nameLayer(&E, "/a" ++ euro, &.{}, &.{});
    var L = DxfLayer{ .node = 0 };
    nameLayer(&L, "_a" ++ euro, &.{E}, &.{});
    try std.testing.expectEqualStrings("_a" ++ "\u{20AC}" ** 51 ++ "_1", L.name());
    // A name of 4-byte characters keeps 64 of them.
    var F = DxfLayer{ .node = 0 };
    nameLayer(&F, "\u{1F600}" ** 70, &.{}, &.{});
    try std.testing.expectEqualStrings("\u{1F600}" ** 64, F.name());
    try std.testing.expectEqual(@as(usize, 1), utf8Prefix("a\u{E9}b", 2, 9));
    try std.testing.expectEqual(@as(usize, 2), utf8Prefix("abc", 2, 9));
    try std.testing.expectEqual(@as(usize, 2), utf8Prefix("abc", 9, 2));
    try std.testing.expectEqual(@as(usize, 3), utf8Prefix("a\u{E9}", 9, 9));
    try std.testing.expectEqual(@as(usize, 3), utf8Prefix("a\u{E9}b", 9, 2));
}

/// A `vw2008_header` node of `size` bytes: `NODE_MAGIC` at +4 when `magic`, type `t` at +13, ref
/// `ref` at +14 and owner `owner` at +26.
fn testNode2008(gpa: Allocator, s: *ArrayList(u8), size: usize, magic: bool, t: u8, ref: u16, owner: u32) ![]u8 {
    const at = s.items.len;
    try s.appendNTimes(gpa, 0, size);
    const n = s.items[at..][0..size];
    std.mem.writeInt(u32, n[0..4], @intCast(size), .little);
    if (magic) @memcpy(n[4..8], &NODE_MAGIC);
    n[8] = 0xa1;
    n[12] = 0xa5;
    n[13] = t;
    std.mem.writeInt(u16, n[14..16], ref, .little);
    std.mem.writeInt(u32, n[26..30], owner, .little);
    n[30] = 0xb1;
    n[39] = 0xb2;
    return n;
}

test "widenNodes: a 56-byte header plug-in object (td86) gets the 4 bytes at +136, so its matrix and translation sit at +240 and +312; a 72-byte header one keeps its bytes" {
    const gpa = std.testing.allocator;
    for ([_]usize{ 56, 72 }) |h| {
        var s: ArrayList(u8) = .empty;
        defer s.deinit(gpa);
        // A type-76 node tagged TDMD, which makes the layout detectable, then a plug-in whose
        // body, from the header end, holds as VW21 stores it: the 4×f64 box at +24, the 16-byte
        // block at +56, 80 bytes of boxes at +72, ffffffff at +152, the matrix at +156 and the
        // translation (y, x, z) at +228, 268 bytes in all.
        try s.appendNTimes(gpa, 0, h + 4);
        std.mem.writeInt(u32, s.items[0..4], @intCast(h + 4), .little);
        @memcpy(s.items[8..12], &NODE_MAGIC);
        s.items[25] = 76;
        @memcpy(s.items[h..][0..4], "TDMD");
        const at = s.items.len;
        try s.appendNTimes(gpa, 0, h + 268);
        const n = s.items[at..];
        std.mem.writeInt(u32, n[0..4], @intCast(h + 268), .little);
        @memcpy(n[8..12], &NODE_MAGIC);
        n[25] = 86;
        const b = n[h..];
        @memset(b[152..156], 0xff);
        for ([_]usize{ 0, 4, 8 }) |i| std.mem.writeInt(u64, b[156 + 8 * i ..][0..8], @bitCast(@as(f64, 1.0)), .little);
        std.mem.writeInt(u64, b[228..][0..8], @bitCast(@as(f64, -23.25)), .little);
        std.mem.writeInt(u64, b[236..][0..8], @bitCast(@as(f64, -44.5)), .little);

        var dec: Decoded = .{};
        defer dec.deinit(gpa);
        var lay = NodeLayout{};
        const w = try normaliseLayout(gpa, s.items, &lay, &dec);
        try std.testing.expectEqual(h, lay.header);
        const p = 80 + 4;
        try std.testing.expectEqual(@as(u8, 86), w[p + 25]);
        if (h == 72) {
            try std.testing.expectEqual(@as(usize, 0), lay.gap_filled);
            try std.testing.expectEqual(@as(u32, 348), std.mem.readInt(u32, w[p..][0..4], .little));
            continue;
        }
        try std.testing.expectEqual(@as(usize, 1), lay.gap_filled);
        try std.testing.expectEqual(@as(u32, 352), std.mem.readInt(u32, w[p..][0..4], .little));
        try std.testing.expectEqualSlices(u8, &[_]u8{ 0, 0, 0, 0 }, w[p + 136 ..][0..4]);
        try std.testing.expectEqualSlices(u8, &[_]u8{ 0xff, 0xff, 0xff, 0xff }, w[p + 236 ..][0..4]);
        for ([_]usize{ 0, 4, 8 }) |i| try std.testing.expectEqual(@as(f64, 1.0), @as(f64, @bitCast(std.mem.readInt(u64, w[p + 240 + 8 * i ..][0..8], .little))));
        try std.testing.expectEqual(@as(f64, -23.25), @as(f64, @bitCast(std.mem.readInt(u64, w[p + 312 ..][0..8], .little))));
        try std.testing.expectEqual(@as(f64, -44.5), @as(f64, @bitCast(std.mem.readInt(u64, w[p + 320 ..][0..8], .little))));
    }
}

test "widenNodes: a 40-byte header moves to its 80-byte offsets and the reference list widens to u64" {
    const gpa = std.testing.allocator;
    var s: ArrayList(u8) = .empty;
    defer s.deinit(gpa);
    // A reference list of n = 2: references 0, 1 and 2.
    const rl = try testNode2008(gpa, &s, 40 + 4 + 4 * 3, true, 33, 0, 0);
    std.mem.writeInt(u32, rl[40..44], 2, .little);
    std.mem.writeInt(u32, rl[48..52], 0x16f174e6, .little);
    std.mem.writeInt(u32, rl[52..56], 0x16f17770, .little);
    const tag = try testNode2008(gpa, &s, 48, true, 76, 3, 0x16f174e6);
    @memcpy(tag[40..44], "TDMD");
    const rect = try testNode2008(gpa, &s, 40 + 96, false, 3, 1, 0x16f174e6);
    rect[40] = 0xc1;
    rect[40 + 95] = 0xc2;
    _ = try testNode2008(gpa, &s, 40, true, 0, 0, 0);
    const lay2008 = detectLayout(s.items);
    try std.testing.expectEqual(@as(usize, 40), lay2008.header);
    try std.testing.expect(rawNodes(s.items, 0));

    var dec: Decoded = .{};
    defer dec.deinit(gpa);
    var lay = NodeLayout{};
    const w = try normaliseLayout(gpa, s.items, &lay, &dec);
    try std.testing.expectEqual(@as(usize, 4), lay.widened);
    try std.testing.expectEqual(@as(usize, 1), lay.gap_filled);
    try std.testing.expectEqual(@as(usize, 3), lay.refs);
    try std.testing.expectEqual(@as(usize, 1), lay.unread);
    try std.testing.expectEqual(@as(usize, 0), lay.unread_lists);
    // The reference list: 80 + count + 3 entries of 12 bytes.
    try std.testing.expectEqual(@as(u32, 80 + 4 + 36), std.mem.readInt(u32, w[0..4], .little));
    try std.testing.expectEqual(@as(u8, 33), w[25]);
    try std.testing.expectEqualSlices(u8, &NODE_MAGIC, w[8..12]);
    try std.testing.expectEqual(@as(u32, 3), std.mem.readInt(u32, w[80..84], .little));
    try std.testing.expectEqual(@as(u64, 0), std.mem.readInt(u64, w[84..92], .little));
    try std.testing.expectEqual(@as(u64, 0x16f174e6), std.mem.readInt(u64, w[84 + 12 ..][0..8], .little));
    try std.testing.expectEqual(@as(u64, 0x16f17770), std.mem.readInt(u64, w[84 + 24 ..][0..8], .little));
    try std.testing.expectEqual(@as(u32, 0), std.mem.readInt(u32, w[84 + 32 ..][0..4], .little));
    // The type-76 node: unmapped, so it reads as `vw2008_unread` with its own type at +4. Its tag
    // follows the 80-byte header.
    const t76 = w[120..];
    try std.testing.expectEqual(@as(u32, 88), std.mem.readInt(u32, t76[0..4], .little));
    try std.testing.expectEqual(@as(u8, vw2008_unread), t76[25]);
    try std.testing.expectEqual(@as(u8, 76), t76[4]);
    try std.testing.expectEqual(@as(u8, 76), ownType(w, 120));
    try std.testing.expectEqualSlices(u8, "TDMD", t76[80..84]);
    // The rectangle: no marker, every field at its 80-byte offset, its 16-byte prefix widened to 24
    // and the 4 zero bytes of `payload_gap_at` inserted (80 + 96 + 8 + 4 = 188 bytes).
    const r = w[208..];
    try std.testing.expectEqual(@as(u32, 188), std.mem.readInt(u32, r[0..4], .little));
    try std.testing.expectEqualSlices(u8, &[_]u8{ 0, 0, 0, 0, 0, 0, 0, 0 }, r[4..12]);
    try std.testing.expectEqual(@as(u64, 0xa1), std.mem.readInt(u64, r[16..24], .little));
    try std.testing.expectEqualSlices(u8, &[_]u8{ 0xa5, 3 }, r[24..26]);
    try std.testing.expectEqual(@as(u16, 1), std.mem.readInt(u16, r[26..28], .little));
    try std.testing.expectEqual(@as(u64, 0x16f174e6), std.mem.readInt(u64, r[38..46], .little));
    try std.testing.expectEqual(@as(u8, 0xb1), r[46]);
    try std.testing.expectEqual(@as(u8, 0xb2), r[55]);
    try std.testing.expectEqualSlices(u8, &([_]u8{0} ** 24), r[56..80]);
    try std.testing.expectEqual(@as(i32, -63), std.mem.readInt(i32, r[80..84], .little));
    try std.testing.expectEqual(@as(u8, 0xc2), r[187]);
    // The terminator ends the stream, and the walk reaches it.
    try std.testing.expectEqual(@as(usize, 208 + 188 + 80), w.len);
    const walk = try walkNodes(w);
    try std.testing.expectEqual(@as(usize, 4), walk.nodes);
    try std.testing.expectEqual(@as(usize, 3), walk.with_magic);

    // A first node with the marker at +8 is not this layout, and neither is a chain whose type-76
    // node has no tag at +40.
    var s80 = try s.clone(gpa);
    defer s80.deinit(gpa);
    @memcpy(s80.items[8..12], &NODE_MAGIC);
    try std.testing.expect(detect2008(s80.items) == null);
    var untagged = try s.clone(gpa);
    defer untagged.deinit(gpa);
    @memset(untagged.items[56 + 40 ..][0..4], 0);
    try std.testing.expect(detect2008(untagged.items) == null);
}

test "widenNodes: an empty type-128 node right after a rectangle is left out and counted; any other stops the walk" {
    const gpa = std.testing.allocator;
    // A chain of: type-76 tag node, rectangle, an empty type-128 node, terminator. `bad` sets one more
    // byte of the type-128 node; `after` is the type of the node before it.
    const Case = struct { bad: bool, after: u8, dropped: usize };
    for ([_]Case{ .{ .bad = false, .after = 3, .dropped = 1 }, .{ .bad = true, .after = 3, .dropped = 0 }, .{ .bad = false, .after = 6, .dropped = 0 } }) |c| {
        var s: ArrayList(u8) = .empty;
        defer s.deinit(gpa);
        const tag = try testNode2008(gpa, &s, 48, true, 76, 3, 0x16f174e6);
        @memcpy(tag[40..44], "TDMD");
        _ = try testNode2008(gpa, &s, 40 + 96, true, c.after, 1, 0x16f174e6);
        const at = s.items.len;
        try s.appendNTimes(gpa, 0, 40);
        std.mem.writeInt(u32, s.items[at..][0..4], 40, .little);
        s.items[at + 13] = 0x80;
        s.items[at + 19] = 0x40;
        if (c.bad) s.items[at + 30] = 1;
        _ = try testNode2008(gpa, &s, 40, true, 0, 0, 0);
        var dec: Decoded = .{};
        defer dec.deinit(gpa);
        var lay = NodeLayout{};
        const w = try normaliseLayout(gpa, s.items, &lay, &dec);
        try std.testing.expectEqual(@as(usize, 40), lay.header);
        try std.testing.expectEqual(c.dropped, lay.dropped);
        const walk = try walkNodes(w);
        if (c.dropped == 1) {
            try std.testing.expectEqual(@as(usize, 3), walk.nodes);
            try std.testing.expectEqualStrings("", walk.stopped);
        } else {
            try std.testing.expectEqual(@as(usize, 2), walk.nodes);
            try std.testing.expectEqualStrings("node type out of range", walk.stopped);
        }
    }
}

test "normaliseLayout: an 80-byte type-128 node with no marker is left out and counted; type 129, a marker or another size stops the walk" {
    const gpa = std.testing.allocator;
    // A chain of: rectangle, the type-128 node, polygon, terminator, every node but the type-128 one with the
    // marker; the rectangle and the polygon name owner address 0x1000.
    const Case = struct { td: u8, marker: bool, size: usize, skipped: usize };
    for ([_]Case{
        .{ .td = 128, .marker = false, .size = 80, .skipped = 1 },
        .{ .td = 129, .marker = false, .size = 80, .skipped = 0 },
        .{ .td = 128, .marker = true, .size = 80, .skipped = 0 },
        .{ .td = 128, .marker = false, .size = 88, .skipped = 0 },
    }) |c| {
        var s: ArrayList(u8) = .empty;
        defer s.deinit(gpa);
        const Node = struct { size: usize, td: u8, marker: bool, owner: u64 };
        for ([_]Node{
            .{ .size = 188, .td = 3, .marker = true, .owner = 0x1000 },
            .{ .size = c.size, .td = c.td, .marker = c.marker, .owner = 0 },
            .{ .size = 144, .td = 5, .marker = true, .owner = 0x1000 },
            .{ .size = 80, .td = 0, .marker = true, .owner = 0 },
        }) |n| {
            const at = s.items.len;
            try s.appendNTimes(gpa, 0, n.size);
            std.mem.writeInt(u32, s.items[at..][0..4], @intCast(n.size), .little);
            if (n.marker) @memcpy(s.items[at + 8 .. at + 12], &NODE_MAGIC);
            s.items[at + 25] = n.td;
            std.mem.writeInt(u64, s.items[at + 0x26 ..][0..8], n.owner, .little);
            if (n.td >= 128) {
                s.items[at + 31] = 0x40;
                @memset(s.items[at + 56 ..][0..16], 0xa5);
            }
        }
        var dec: Decoded = .{};
        defer dec.deinit(gpa);
        try dec.list.appendSlice(gpa, s.items);
        var lay = NodeLayout{};
        const w = try normaliseLayout(gpa, dec.list.items, &lay, &dec);
        try std.testing.expectEqual(@as(usize, 80), lay.header);
        try std.testing.expectEqual(c.skipped, lay.skipped);
        if (c.skipped == 1) {
            try std.testing.expectEqual(s.items.len - 80, w.len);
            try std.testing.expect(chainBreak(w, 0) == null);
            // The polygon follows the rectangle and keeps its bytes, its owner address among them.
            try std.testing.expectEqualSlices(u8, s.items[188 + 80 ..][0..144], w[188..][0..144]);
            try std.testing.expectEqual(@as(u64, 0x1000), std.mem.readInt(u64, w[188 + 0x26 ..][0..8], .little));
        } else {
            try std.testing.expectEqualSlices(u8, s.items, w);
            try std.testing.expectEqual(@as(?usize, 188), chainBreak(w, 0));
        }
    }
}

test "widenNodes: a 40-byte layer becomes the Pascal record, and an unmapped list opener keeps its list" {
    const gpa = std.testing.allocator;
    var s: ArrayList(u8) = .empty;
    defer s.deinit(gpa);
    const tag = try testNode2008(gpa, &s, 48, true, 76, 3, 0);
    @memcpy(tag[40..44], "TDMD");
    // A layer with the 14-character name "Design Layer-1" at body +108, then a hidden design layer "ICONS - K times roman" (21 characters), a sheet layer "A200-FIRST FLOOR PLAN" (21 characters), and an unmapped list opener (td65) holding one line.
    const ly = try testNode2008(gpa, &s, 40 + 588, true, 31, 2, 0);
    ly[19] = 0x41;
    const name0 = "Design Layer-1";
    ly[40 + 108] = name0.len;
    @memcpy(ly[40 + 109 ..][0..name0.len], name0);
    std.mem.writeInt(u64, ly[40 + 204 ..][0..8], @bitCast(@as(f64, 8.0)), .little);
    ly[40 + 518] = 1;
    _ = try testNode2008(gpa, &s, 40 + 56, true, 65, 4, 0x1000);
    _ = try testNode2008(gpa, &s, 40 + 52, true, 2, 5, 0x2000);
    _ = try testNode2008(gpa, &s, 40, false, 0, 0, 0);
    _ = try testNode2008(gpa, &s, 40, false, 0, 0, 0);
    const ly_hid = try testNode2008(gpa, &s, 40 + 588, true, 31, 6, 0);
    ly_hid[19] = 0x40;
    const name_hid = "ICONS - K times roman";
    ly_hid[40 + 108] = name_hid.len;
    @memcpy(ly_hid[40 + 109 ..][0..name_hid.len], name_hid);
    std.mem.writeInt(i16, ly_hid[40 + 172 ..][0..2], -1, .little);
    std.mem.writeInt(u64, ly_hid[40 + 204 ..][0..8], @bitCast(@as(f64, 1.0)), .little);
    ly_hid[40 + 518] = 1;
    _ = try testNode2008(gpa, &s, 40, false, 0, 0, 0);
    const ly_sht = try testNode2008(gpa, &s, 40 + 588, true, 31, 7, 0);
    ly_sht[19] = 0x40;
    const name_sht = "A200-FIRST FLOOR PLAN";
    ly_sht[40 + 108] = name_sht.len;
    @memcpy(ly_sht[40 + 109 ..][0..name_sht.len], name_sht);
    std.mem.writeInt(u64, ly_sht[40 + 204 ..][0..8], @bitCast(@as(f64, 1.0)), .little);
    ly_sht[40 + 518] = 2;
    _ = try testNode2008(gpa, &s, 40, false, 0, 0, 0);
    _ = try testNode2008(gpa, &s, 40, false, 0, 0, 0);
    var dec: Decoded = .{};
    defer dec.deinit(gpa);
    var lay = NodeLayout{};
    const w = try normaliseLayout(gpa, s.items, &lay, &dec);
    try std.testing.expectEqual(@as(usize, 40), lay.header);
    const lo = 88;
    try std.testing.expectEqual(@as(u32, pascal_layer_record), std.mem.readInt(u32, w[lo..][0..4], .little));
    try std.testing.expectEqual(@as(u8, 31), w[lo + 25]);
    const ln = findLayerName(w, lo, pascal_layer_record).?;
    try std.testing.expectEqualStrings(name0, ln.bytes);
    try std.testing.expectEqual(@as(f64, 8.0), ln.scale);
    try std.testing.expectEqual(@as(u8, 1), ln.kind_byte);
    try std.testing.expect(ln.active);
    try std.testing.expect(!layerHidden(w, lo));
    // The active-layer bit: VW13 +19 lands on +31.
    try std.testing.expectEqual(@as(u8, 1), w[lo + layer_active_at] & 1);
    const g = lo + pascal_layer_record;
    try std.testing.expectEqual(@as(u8, vw2008_unread_list), w[g + 25]);
    try std.testing.expectEqual(@as(u8, 65), ownType(w, g));
    try std.testing.expectEqual(@as(u8, vw2008_unread), w[g + 136 + 25]);
    try std.testing.expectEqual(@as(u8, 2), ownType(w, g + 136));
    const lo_hid = g + 136 + 132 + 80 + 80;
    const ln_hid = findLayerName(w, lo_hid, pascal_layer_record).?;
    try std.testing.expectEqualStrings(name_hid, ln_hid.bytes);
    try std.testing.expectEqual(@as(u8, 1), ln_hid.kind_byte);
    try std.testing.expect(!ln_hid.active);
    try std.testing.expect(layerHidden(w, lo_hid));
    try std.testing.expectEqual(@as(i16, -1), std.mem.readInt(i16, w[lo_hid + 268 ..][0..2], .little));
    try std.testing.expectEqual(@as(f64, 8.0), @as(f64, @bitCast(std.mem.readInt(u64, w[lo + 300 ..][0..8], .little))));
    const lo_sht = lo_hid + pascal_layer_record + 80;
    const ln_sht = findLayerName(w, lo_sht, pascal_layer_record).?;
    try std.testing.expectEqualStrings(name_sht, ln_sht.bytes);
    try std.testing.expectEqual(@as(u8, 2), ln_sht.kind_byte);
    try std.testing.expect(!ln_sht.active);
    try std.testing.expect(!layerHidden(w, lo_sht));
    try std.testing.expectEqual(@as(usize, 2), lay.unread);
    try std.testing.expectEqual(@as(usize, 1), lay.unread_lists);
    // The lists still balance: the layers and the list each close, and one terminator closes the root.
    var tree = try parseTree(gpa, w);
    defer treeDeinit(&tree, gpa);
    const walk = try walkNodes(w);
    try std.testing.expectEqualStrings("", walk.stopped);
    try std.testing.expectEqual(@as(usize, 2), walk.layers);
    try std.testing.expectEqual(@as(usize, 1), walk.sheets);
    try std.testing.expectEqual(@as(usize, 1), walk.types[65]);
    try std.testing.expectEqual(@as(usize, 1), walk.types[2]);
}

test "widen2008: lines, loci, rectangles and arcs widen their 16-byte prefix and export as 2D entities" {
    const gpa = std.testing.allocator;
    var s: ArrayList(u8) = .empty;
    defer s.deinit(gpa);
    const rl = try testNode2008(gpa, &s, 40 + 4 + 4 * 7, true, 33, 0, 0);
    std.mem.writeInt(u32, rl[40..44], 6, .little);
    for (1..7) |r| std.mem.writeInt(u32, rl[44 + 4 * r ..][0..4], @intCast(0x1000 * r), .little);
    const tag = try testNode2008(gpa, &s, 48, true, 76, 6, 0);
    @memcpy(tag[40..44], "TDMD");
    const ly = try testNode2008(gpa, &s, 40 + 588, true, 31, 1, 0);
    ly[40 + 108] = 4;
    @memcpy(ly[40 + 109 ..][0..4], "Plan");
    // Line (td2, 52-byte payload): (y0, x0) = (2, 1), (y1, x1) = (4, 3).
    const ln = try testNode2008(gpa, &s, 40 + 52, true, 2, 2, 0x1000);
    ln[40] = 2;
    ln[41] = 10;
    for ([_]f64{ 2, 1, 4, 3 }, 0..) |v, i| std.mem.writeInt(u64, ln[40 + 16 + 8 * i ..][0..8], @bitCast(v), .little);
    // Locus (td17, 32-byte payload): (y, x) = (6, 5).
    const loc = try testNode2008(gpa, &s, 40 + 32, true, 17, 3, 0x1000);
    loc[40] = 2;
    loc[41] = 5;
    for ([_]f64{ 6, 5 }, 0..) |v, i| std.mem.writeInt(u64, loc[40 + 16 + 8 * i ..][0..8], @bitCast(v), .little);
    // Rectangle (td3, 96-byte payload): bbox (10, 0, 0, 20), corner (0, 0), dir (0, 1), lengths (20, 10).
    const rc = try testNode2008(gpa, &s, 40 + 96, true, 3, 4, 0x1000);
    rc[40] = 2;
    rc[41] = 7;
    for ([_]f64{ 10, 0, 0, 20, 0, 0, 0, 1, 20, 10 }, 0..) |v, i| std.mem.writeInt(u64, rc[40 + 16 + 8 * i ..][0..8], @bitCast(v), .little);
    // Arc (td6, 118-byte payload): quarter circle r=10 from P1=(0, 10) to P2=(10, 0) about C=(0, 0), a_end=0, sweep=90.
    const ar = try testNode2008(gpa, &s, 40 + 118, true, 6, 5, 0x1000);
    ar[40] = 2;
    ar[41] = 12;
    for ([_]f64{ 10, 0, 0, 10 }, 0..) |v, i| std.mem.writeInt(u64, ar[40 + 16 + 8 * i ..][0..8], @bitCast(v), .little);
    for ([_]f64{ 0, 10, 10, 0, 0, 0, 0, 90 }, 0..) |v, i| std.mem.writeInt(u64, ar[40 + 52 + 8 * i ..][0..8], @bitCast(v), .little);
    _ = try testNode2008(gpa, &s, 40, false, 0, 0, 0);
    _ = try testNode2008(gpa, &s, 40, false, 0, 0, 0);

    var dec: Decoded = .{};
    defer dec.deinit(gpa);
    var lay = NodeLayout{};
    const w = try normaliseLayout(gpa, s.items, &lay, &dec);
    try std.testing.expectEqual(@as(usize, 40), lay.header);
    try std.testing.expectEqual(@as(usize, 1), lay.gap_filled);
    try std.testing.expectEqual(@as(usize, 1), lay.unread);

    const b_line = 168 + 88 + pascal_layer_record;
    const b_loc = b_line + 140;
    const b_rect = b_loc + 120;
    const b_arc = b_rect + 188;
    try std.testing.expectEqual(@as(u32, 140), std.mem.readInt(u32, w[b_line..][0..4], .little));
    try std.testing.expectEqual(@as(u32, 120), std.mem.readInt(u32, w[b_loc..][0..4], .little));
    try std.testing.expectEqual(@as(u32, 188), std.mem.readInt(u32, w[b_rect..][0..4], .little));
    try std.testing.expectEqual(@as(u32, 206), std.mem.readInt(u32, w[b_arc..][0..4], .little));
    var q: [4]main.Pt = undefined;
    try std.testing.expect(main.boxCorners(w, b_rect, 1.0, &q));
    const ag = main.arcGeom(w, b_arc, 206, 1.0).?;
    try std.testing.expectApproxEqAbs(@as(f64, 10.0), ag.r, 1e-9);
    try std.testing.expectApproxEqAbs(@as(f64, 0.0), ag.start, 1e-9);
    try std.testing.expectApproxEqAbs(@as(f64, 90.0), ag.end, 1e-9);
}

test "widen2008: the name table (type 55) and class records (type 94) widen to the 80-byte layout" {
    const gpa = std.testing.allocator;
    var s: ArrayList(u8) = .empty;
    defer s.deinit(gpa);
    const tag = try testNode2008(gpa, &s, 48, true, 76, 1, 0);
    @memcpy(tag[40..44], "TDMD");
    // Name table (type 55): count = 2, one 68-byte zero slot + two 68-byte entries (refs 2 and 3).
    const nt = try testNode2008(gpa, &s, 40 + 4 + 3 * 68, true, 55, 0, 0);
    std.mem.writeInt(u32, nt[40..44], 2, .little);
    const s1 = nt[40 + 4 + 68 ..][0..68];
    std.mem.writeInt(u32, s1[0..4], 2, .little);
    s1[4] = 4;
    @memcpy(s1[5..9], "None");
    const s2 = nt[40 + 4 + 2 * 68 ..][0..68];
    std.mem.writeInt(u32, s2[0..4], 3, .little);
    s2[4] = 10;
    @memcpy(s2[5..15], "Demolition");
    // Visible class 2 ("None"): use-at-creation 0x40, line style 2, weight 5 mils, fill pattern 1, vis 0.
    const c2 = try testNode2008(gpa, &s, 40 + 68, true, 94, 2, 0);
    c2[40 + 0] = 0x40;
    c2[40 + 10] = 2;
    c2[40 + 11] = 5;
    std.mem.writeInt(i16, c2[40 + 12 ..][0..2], 1, .little);
    // Class 3 ("Demolition") inside an unmapped resource-list container (td57), as in all 15 VW2008 documents.
    _ = try testNode2008(gpa, &s, 40 + 16, true, 57, 0, 0);
    const c3 = try testNode2008(gpa, &s, 40 + 68, true, 94, 3, 0);
    c3[40 + 0] = 0xc0;
    std.mem.writeInt(u16, c3[40 + 2 ..][0..2], 0x04de, .little);
    std.mem.writeInt(u16, c3[40 + 6 ..][0..2], 0x04de, .little);
    c3[40 + 10] = 0xfe;
    c3[40 + 11] = 10;
    std.mem.writeInt(i16, c3[40 + 12 ..][0..2], 1, .little);
    std.mem.writeInt(i16, c3[40 + 66 ..][0..2], -1, .little);
    _ = try testNode2008(gpa, &s, 40, false, 0, 0, 0);
    // A class node of any other size stays unread.
    _ = try testNode2008(gpa, &s, 40 + 60, true, 94, 4, 0);
    _ = try testNode2008(gpa, &s, 40, false, 0, 0, 0);

    var dec: Decoded = .{};
    defer dec.deinit(gpa);
    var lay = NodeLayout{};
    const w = try normaliseLayout(gpa, s.items, &lay, &dec);
    try std.testing.expectEqual(@as(usize, 40), lay.header);
    try std.testing.expectEqual(@as(usize, 2), lay.unread);
    try std.testing.expectEqual(@as(usize, 1), lay.unread_lists);

    const off_nt = 88;
    const sz_nt = @as(usize, std.mem.readInt(u32, w[off_nt..][0..4], .little));
    var parsed = (try main.parseNameTable(gpa, undefined, w, off_nt, sz_nt, false, true)).?;
    defer parsed.deinit(gpa);
    try std.testing.expectEqual(@as(u32, 2), parsed.entries);
    try std.testing.expectEqualStrings("None", parsed.get(2).?);
    try std.testing.expectEqualStrings("Demolition", parsed.get(3).?);

    const off_c2 = off_nt + sz_nt;
    const off_57 = off_c2 + 188;
    const off_c3 = off_57 + 96;
    const off_c4 = off_c3 + 188 + 80;
    const d2 = try main.class_visibility.decode(w[off_c2 .. off_c2 + 188]);
    try std.testing.expectEqual(@as(u16, 2), d2.ref);
    try std.testing.expectEqual(main.class_visibility.Visibility.visible, d2.visibility);
    try std.testing.expectEqual(@as(i32, 2), std.mem.readInt(i32, w[off_c2 + 90 ..][0..4], .little));
    try std.testing.expectEqual(@as(u16, 5), std.mem.readInt(u16, w[off_c2 + 94 ..][0..2], .little));

    const d3 = try main.class_visibility.decode(w[off_c3 .. off_c3 + 188]);
    try std.testing.expectEqual(@as(u16, 3), d3.ref);
    try std.testing.expectEqual(main.class_visibility.Visibility.hidden, d3.visibility);
    try std.testing.expectEqual(@as(u8, 0xc0), w[off_c3 + 80]);
    try std.testing.expectEqual(@as(u16, 0x04de), std.mem.readInt(u16, w[off_c3 + 82 ..][0..2], .little));
    try std.testing.expectEqual(@as(u16, 0x04de), std.mem.readInt(u16, w[off_c3 + 86 ..][0..2], .little));
    try std.testing.expectEqual(@as(i32, -2), std.mem.readInt(i32, w[off_c3 + 90 ..][0..4], .little));
    try std.testing.expectEqual(@as(u16, 10), std.mem.readInt(u16, w[off_c3 + 94 ..][0..2], .little));
    try std.testing.expectEqual(@as(i32, 1), std.mem.readInt(i32, w[off_c3 + 96 ..][0..4], .little));
    try std.testing.expectEqual(@as(u8, vw2008_unread), w[off_c4 + 25]);
    try std.testing.expectEqual(@as(u8, 94), ownType(w, off_c4));
}

test "widen2008: the font table (type 74) and text records (type 10) widen to the 80-byte layout and emit MTEXT" {
    const gpa = std.testing.allocator;
    var s: ArrayList(u8) = .empty;
    defer s.deinit(gpa);
    const tag = try testNode2008(gpa, &s, 48, true, 76, 1, 0);
    @memcpy(tag[40..44], "TDMD");
    // Font table (type 74): 2 entries ("Times New Roman", "Arial"), 2 + 2 * 262 bytes.
    const ft = try testNode2008(gpa, &s, 40 + 2 + 2 * 262, true, 74, 0, 0);
    std.mem.writeInt(u16, ft[40..42], 2, .little);
    const f0 = ft[42..][0..262];
    std.mem.writeInt(u16, f0[2..4], 245, .little);
    f0[4] = 15;
    @memcpy(f0[5..20], "Times New Roman");
    const f1 = ft[42 + 262 ..][0..262];
    std.mem.writeInt(u16, f1[2..4], 4, .little);
    f1[4] = 5;
    @memcpy(f1[5..10], "Arial");
    // Text (type 10): L=1, S=1, R=1, T=0, n=2 ("Hi"), style 0 uses font index 1 ("Arial") bold (face 1), size 10 mm.
    const tx_body_len = 166 + 2 * 1 + 18 * 1 + 4 * 1 + 10 * 2;
    const tx = try testNode2008(gpa, &s, 40 + tx_body_len, true, 10, 2, 0);
    const b = tx[40..];
    b[0] = 2;
    b[1] = 5;
    for ([_]f64{ 10, 0, 0, 20 }, 0..) |v, i| std.mem.writeInt(u64, b[16 + 8 * i ..][0..8], @bitCast(v), .little);
    std.mem.writeInt(u16, b[74..76], 2, .little);
    for ([_]f64{ 10, 0, 0, 1 }, 0..) |v, i| std.mem.writeInt(u64, b[76 + 8 * i ..][0..8], @bitCast(v), .little);
    b[140] = 3;
    b[141] = 2;
    std.mem.writeInt(u16, b[160..162], 1, .little);
    std.mem.writeInt(u16, b[162..164], 1, .little);
    std.mem.writeInt(u16, b[164..166], 1, .little);
    const sr = b[168..][0..18];
    std.mem.writeInt(u16, sr[4..6], 1, .little);
    sr[6] = 1;
    std.mem.writeInt(u64, sr[10..18], @bitCast(@as(f64, 10.0)), .little);
    std.mem.writeInt(u16, b[tx_body_len - 4 ..][0..2], 'H', .little);
    std.mem.writeInt(u16, b[tx_body_len - 2 ..][0..2], 'i', .little);
    // A malformed text record stays unread.
    _ = try testNode2008(gpa, &s, 40 + 200, true, 10, 3, 0);
    _ = try testNode2008(gpa, &s, 40, false, 0, 0, 0);

    var dec: Decoded = .{};
    defer dec.deinit(gpa);
    var lay = NodeLayout{};
    const w = try normaliseLayout(gpa, s.items, &lay, &dec);
    try std.testing.expectEqual(@as(usize, 40), lay.header);
    try std.testing.expectEqual(@as(usize, 1), lay.gap_filled);
    try std.testing.expectEqual(@as(usize, 2), lay.unread);

    main.text_font_table = main.findFontTable(w);
    main.text_styles_used = 0;
    defer main.text_font_table = null;
    try std.testing.expect(main.text_font_table != null);

    const off_ft = 88;
    const sz_ft = @as(usize, std.mem.readInt(u32, w[off_ft..][0..4], .little));
    try std.testing.expectEqual(@as(usize, 82 + 2 * 518), sz_ft);
    const off_tx = off_ft + sz_ft;
    const sz_tx = @as(usize, std.mem.readInt(u32, w[off_tx..][0..4], .little));
    try std.testing.expectEqual(@as(usize, 262 + 2 + 38 + 4 + 20), sz_tx);

    var out: std.Io.Writer.Allocating = .init(gpa);
    defer out.deinit();
    var points: [4]main.Pt = undefined;
    var nn: usize = 0;
    var bbox = [4]f64{ std.math.inf(f64), std.math.inf(f64), -std.math.inf(f64), -std.math.inf(f64) };
    var size_bad = [_]usize{0} ** 128;
    var curve_bad: usize = 0;
    var gen = main.HandleGen{};
    const e = main.Edge{ .owner = 0, .off = off_tx, .td = 10, .size = sz_tx };
    try std.testing.expect(try main.emitNode(&out.writer, w, e, null, "0", -3, null, false, &points, &nn, &bbox, null, &size_bad, &curve_bad, &gen, 1, main.text_ascent_default, 0, 0x40, false));
    try std.testing.expect(std.mem.indexOf(u8, out.written(), "\n0\nMTEXT\n") == 0 or std.mem.startsWith(u8, out.written(), "0\nMTEXT\n"));
    try std.testing.expect(std.mem.indexOf(u8, out.written(), "\n71\n5\n72\n1\n7\nArial (bold)\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, out.written(), "\n  1\nHi\n") != null);
}

test "widen2008: extrudes (type 24) and lattices (type 42) widen to the 80-byte layout, and a lattice-less rectangle extrude gets a synthetic lattice" {
    const gpa = std.testing.allocator;
    var s: ArrayList(u8) = .empty;
    defer s.deinit(gpa);
    const tag = try testNode2008(gpa, &s, 48, true, 76, 1, 0);
    @memcpy(tag[40..44], "TDMD");
    // Extrude 1: with an explicit 4x2 lattice child (40 + 216 bytes).
    const ex1 = try testNode2008(gpa, &s, 40 + 224, true, 24, 2, 0);
    for ([_]usize{ 0, 4, 8 }) |i| std.mem.writeInt(u64, ex1[40 + 104 + 8 * i ..][0..8], @bitCast(@as(f64, 1.0)), .little);
    std.mem.writeInt(u64, ex1[40 + 212 ..][0..8], @bitCast(@as(f64, 50.0)), .little);
    const rc1 = try testNode2008(gpa, &s, 40 + 96, true, 3, 3, 0);
    for ([_]f64{ 10, 0, 0, 20, 0, 0, 0, 1, 20, 10 }, 0..) |v, i| std.mem.writeInt(u64, rc1[40 + 16 + 8 * i ..][0..8], @bitCast(v), .little);
    const lt1 = try testNode2008(gpa, &s, 40 + 216, true, 42, 4, 0);
    std.mem.writeInt(u16, lt1[40 + 20 ..][0..2], 4, .little);
    std.mem.writeInt(u16, lt1[40 + 22 ..][0..2], 2, .little);
    for ([_][2]f64{ .{ 0, 10 }, .{ 20, 10 }, .{ 20, 0 }, .{ 0, 0 } }, 0..) |xy, c| {
        for ([_]f64{ 0, 50 }, 0..) |z, r| {
            const p = lt1[40 + 24 + 24 * (2 * c + r) ..][0..24];
            std.mem.writeInt(u64, p[0..8], @bitCast(xy[0]), .little);
            std.mem.writeInt(u64, p[8..16], @bitCast(xy[1]), .little);
            std.mem.writeInt(u64, p[16..24], @bitCast(z), .little);
        }
    }
    _ = try testNode2008(gpa, &s, 40, false, 0, 0, 0);
    // Extrude 2: with a rectangle child and no lattice child (synthesized from z0=0, z1=50).
    const ex2 = try testNode2008(gpa, &s, 40 + 224, true, 24, 5, 0);
    for ([_]usize{ 0, 4, 8 }) |i| std.mem.writeInt(u64, ex2[40 + 104 + 8 * i ..][0..8], @bitCast(@as(f64, 1.0)), .little);
    std.mem.writeInt(u64, ex2[40 + 212 ..][0..8], @bitCast(@as(f64, 50.0)), .little);
    const rc2 = try testNode2008(gpa, &s, 40 + 96, true, 3, 6, 0);
    for ([_]f64{ 10, 0, 0, 20, 0, 0, 0, 1, 20, 10 }, 0..) |v, i| std.mem.writeInt(u64, rc2[40 + 16 + 8 * i ..][0..8], @bitCast(v), .little);
    _ = try testNode2008(gpa, &s, 40, false, 0, 0, 0);
    _ = try testNode2008(gpa, &s, 40, false, 0, 0, 0);

    var dec: Decoded = .{};
    defer dec.deinit(gpa);
    var lay = NodeLayout{};
    const w = try normaliseLayout(gpa, s.items, &lay, &dec);
    var tree = try parseTree(gpa, w);
    defer treeDeinit(&tree, gpa);

    const off_ex1 = 88;
    const off_ex2 = off_ex1 + 324 + 188 + 306 + 80;
    var why: main.PrismDecline = undefined;
    const pr1 = (try main.readPrism(gpa, w, &tree, off_ex1, 1.0, &why)).?;
    defer gpa.free(pr1.v);
    const pr2 = (try main.readPrism(gpa, w, &tree, off_ex2, 1.0, &why)).?;
    defer gpa.free(pr2.v);
    try std.testing.expectEqual(@as(usize, 4), pr1.cols);
    try std.testing.expectEqual(@as(usize, 4), pr2.cols);
    for (pr1.v, pr2.v) |a, b| for (0..3) |i| try std.testing.expectApproxEqAbs(a[i], b[i], 1e-9);
}

test "widen2008: groups (11), polygons (5), polylines (21), rounded rectangles (13), symbols (15/16), plug-ins (86) and records (47/48) widen to the 80-byte layout" {
    const gpa = std.testing.allocator;
    var s: ArrayList(u8) = .empty;
    defer s.deinit(gpa);
    const tag = try testNode2008(gpa, &s, 48, true, 76, 1, 0);
    @memcpy(tag[40..44], "TDMD");
    // Name table (type 55): 1 entry, ref 10 -> "Callout".
    const nt = try testNode2008(gpa, &s, 40 + 4 + 2 * 68, true, 55, 0, 0);
    std.mem.writeInt(u32, nt[40..44], 1, .little);
    const slot = nt[40 + 4 + 68 ..][0..68];
    std.mem.writeInt(u32, slot[0..4], 10, .little);
    slot[4] = 7;
    @memcpy(slot[5..12], "Callout");
    // Record format (type 47, ref 10): 2 fields: style 4 (text, offset 0, "Tag") and style 7 (real, offset 4, "Width"), parameter flag 1.
    const rf = try testNode2008(gpa, &s, 40 + 12 + 2 * 28, true, 47, 10, 0);
    std.mem.writeInt(u32, rf[40..44], 2, .little);
    std.mem.writeInt(u16, rf[48..50], 1, .little);
    const f0 = rf[52..80];
    std.mem.writeInt(u16, f0[0..2], 4, .little);
    std.mem.writeInt(u16, f0[2..4], 0, .little);
    f0[6] = 3;
    @memcpy(f0[7..10], "Tag");
    const f1 = rf[80..108];
    std.mem.writeInt(u16, f1[0..2], 7, .little);
    std.mem.writeInt(u16, f1[2..4], 4, .little);
    f1[6] = 5;
    @memcpy(f1[7..12], "Width");
    // Symbol folder (54 -> 92 -> 16 -> 0 -> 0 -> 0).
    _ = try testNode2008(gpa, &s, 40 + 56, true, 54, 0, 0);
    _ = try testNode2008(gpa, &s, 40 + 56, true, 92, 0, 0);
    _ = try testNode2008(gpa, &s, 40 + 242, true, 16, 15, 0);
    _ = try testNode2008(gpa, &s, 40, false, 0, 0, 0);
    _ = try testNode2008(gpa, &s, 40, false, 0, 0, 0);
    _ = try testNode2008(gpa, &s, 40, false, 0, 0, 0);
    // Plug-in object (type 86): matrix identity, translation (100, 200, 0), holding a record (48), a gtap group (11 -> 76), a polygon (5), a polyline (21), a rounded rect (13) and a symbol instance (15).
    const pi = try testNode2008(gpa, &s, 40 + 252, true, 86, 20, 0);
    for ([_]usize{ 0, 4, 8 }) |i| std.mem.writeInt(u64, pi[40 + 140 + 8 * i ..][0..8], @bitCast(@as(f64, 1.0)), .little);
    std.mem.writeInt(u64, pi[40 + 212 ..][0..8], @bitCast(@as(f64, 100.0)), .little);
    std.mem.writeInt(u64, pi[40 + 220 ..][0..8], @bitCast(@as(f64, 200.0)), .little);
    // Record (type 48): fmt_ref = 10, fixed area = 4 + 10 = 14 bytes, string "A1" (2 bytes at offset 14).
    const rc = try testNode2008(gpa, &s, 40 + 6 + 14 + 2, true, 48, 0, 0);
    std.mem.writeInt(u32, rc[40..44], 10, .little);
    std.mem.writeInt(u16, rc[46..48], 2, .little);
    std.mem.writeInt(u16, rc[48..50], 14, .little);
    std.mem.writeInt(u64, rc[50..58], @bitCast(@as(f64, 25.0)), .little);
    @memcpy(rc[60..62], "A1");
    // Data group (11 -> 76 "gtap" -> 0).
    _ = try testNode2008(gpa, &s, 40 + 104, true, 11, 0, 0);
    const gt = try testNode2008(gpa, &s, 40 + 4, true, 76, 0, 0);
    @memcpy(gt[40..44], "gtap");
    _ = try testNode2008(gpa, &s, 40, false, 0, 0, 0);
    // Polygon (type 5, 3 vertices: 52 + 48 = 100 bytes).
    const pg = try testNode2008(gpa, &s, 40 + 52 + 3 * 16, true, 5, 0, 0);
    pg[40 + 49] = 1;
    std.mem.writeInt(u16, pg[40 + 50 ..][0..2], 3, .little);
    // Polyline (type 21, 2 vertices: 52 + 72 = 124 bytes).
    const pl = try testNode2008(gpa, &s, 40 + 52 + 2 * 36, true, 21, 0, 0);
    std.mem.writeInt(u16, pl[40 + 50 ..][0..2], 2, .little);
    // Rounded rectangle (type 13, 112 bytes).
    const rr = try testNode2008(gpa, &s, 40 + 112, true, 13, 0, 0);
    for ([_]f64{ 10, 0, 0, 20, 0, 0, 0, 1, 20, 10, 2, 2 }, 0..) |v, i| std.mem.writeInt(u64, rr[40 + 16 + 8 * i ..][0..8], @bitCast(v), .little);
    // Symbol instance (type 15, 162 bytes): def_ref = 15, identity matrix, translation (50, 60, 0).
    const inst = try testNode2008(gpa, &s, 40 + 162, true, 15, 0, 0);
    std.mem.writeInt(u32, inst[40 + 50 ..][0..4], 15, .little);
    for ([_]usize{ 0, 4, 8 }) |i| std.mem.writeInt(u64, inst[40 + 58 + 8 * i ..][0..8], @bitCast(@as(f64, 1.0)), .little);
    std.mem.writeInt(u64, inst[40 + 130 ..][0..8], @bitCast(@as(f64, 50.0)), .little);
    std.mem.writeInt(u64, inst[40 + 138 ..][0..8], @bitCast(@as(f64, 60.0)), .little);
    _ = try testNode2008(gpa, &s, 40, false, 0, 0, 0);
    _ = try testNode2008(gpa, &s, 40, false, 0, 0, 0);

    var dec: Decoded = .{};
    defer dec.deinit(gpa);
    var lay = NodeLayout{};
    const w = try normaliseLayout(gpa, s.items, &lay, &dec);
    try std.testing.expectEqual(@as(usize, 1), lay.unread);
    try std.testing.expectEqual(@as(usize, 0), lay.unread_lists);
    var tree = try parseTree(gpa, w);
    defer treeDeinit(&tree, gpa);

    var parsed_nt = (try main.parseNameTable(gpa, undefined, w, 88, std.mem.readInt(u32, w[88..92], .little), false, true)).?;
    defer parsed_nt.deinit(gpa);
    var fmts = try main.parseRecordFormats(gpa, w, &parsed_nt);
    defer fmts.arena.deinit();
    const fmt = fmts.get(10).?;
    try std.testing.expectEqualStrings("Callout", fmt.name);
    try std.testing.expect(fmt.parameters);
    try std.testing.expectEqual(@as(usize, 2), fmt.fields.len);
    try std.testing.expectEqual(@as(u16, 0), fmt.fields[0].offset);
    try std.testing.expectEqual(@as(u16, 8), fmt.fields[1].offset);

    // Find the widened plug-in, record, rounded rect and instance in the tree.
    var pi_idx: u32 = 0;
    var rr_off: usize = 0;
    var inst_off: usize = 0;
    for (tree.td, tree.off, 0..) |t, o, idx| {
        if (t == 86) pi_idx = @intCast(idx);
        if (t == 13) rr_off = o;
        if (t == 15) inst_off = o;
    }
    var b = main.BlockDef{ .addr = 1 };
    @memcpy(b.name_buf[0..10], "VW_BLOCK_1");
    b.name_len = 10;
    main.typeNameBlock(&.{}, &.{}, w, &tree, &fmts, pi_idx, &b);
    try std.testing.expectEqualStrings("Callout", b.name());
    switch (main.unsup_nodes.decodeAt(w, rr_off, .{})) {
        .rounded_rect => |r| try std.testing.expectApproxEqAbs(@as(f64, 20.0), r.x1, 1e-9),
        else => return error.TestUnexpectedResult,
    }
    var inv: usize = 0;
    const pl_inst = main.instancePlacement(w, inst_off, 1.0, &inv);
    try std.testing.expectEqual(@as(usize, 0), inv);
    try std.testing.expectApproxEqAbs(@as(f64, 50.0), pl_inst.t[0], 1e-9);
    try std.testing.expectApproxEqAbs(@as(f64, 60.0), pl_inst.t[1], 1e-9);
}

test "widen2008: an end-marker record (type 125) widens to 100 bytes and draws the line's arrow" {
    const gpa = std.testing.allocator;
    var s: ArrayList(u8) = .empty;
    defer s.deinit(gpa);
    const tag = try testNode2008(gpa, &s, 48, true, 76, 1, 0);
    @memcpy(tag[40..44], "TDMD");
    const ly = try testNode2008(gpa, &s, 40 + 588, true, 31, 2, 0);
    ly[40 + 108] = 4;
    @memcpy(ly[40 + 109 ..][0..4], "Plan");
    // Line (type 2): from (0, 0) to (100, 0).
    const ln = try testNode2008(gpa, &s, 40 + 52, true, 2, 3, 0);
    ln[40] = 2;
    ln[41] = 5;
    std.mem.writeInt(u64, ln[40 + 16 + 24 ..][0..8], @bitCast(@as(f64, 100.0)), .little);
    // End-marker record (type 125, 20-byte payload): end group at +10 has style 0, length 0x0f08, angle 15, show 1, width 0x0202.
    const mk = try testNode2008(gpa, &s, 40 + 20, true, 125, 0, 0);
    mk[40 + 10 + 0] = 0;
    std.mem.writeInt(u16, mk[40 + 10 + 2 ..][0..2], 0x0f08, .little);
    mk[40 + 10 + 4] = 15;
    mk[40 + 10 + 7] = 1;
    std.mem.writeInt(u16, mk[40 + 10 + 8 ..][0..2], 0x0202, .little);
    // A malformed td125 stays unread.
    _ = try testNode2008(gpa, &s, 40 + 12, true, 125, 0, 0);
    _ = try testNode2008(gpa, &s, 40, false, 0, 0, 0);
    _ = try testNode2008(gpa, &s, 40, false, 0, 0, 0);

    var dec: Decoded = .{};
    defer dec.deinit(gpa);
    var lay = NodeLayout{};
    const w = try normaliseLayout(gpa, s.items, &lay, &dec);
    try std.testing.expectEqual(@as(usize, 2), lay.unread);
    var tree = try parseTree(gpa, w);
    defer treeDeinit(&tree, gpa);

    const ln_off = 88 + pascal_layer_record;
    const ms = main.endMarkers(w, &tree, ln_off).?;
    try std.testing.expect(ms[0] == null);
    try std.testing.expect(ms[1] != null);
    var out: std.Io.Writer.Allocating = .init(gpa);
    defer out.deinit();
    var gen = main.HandleGen{};
    var nn: usize = 0;
    const n = try main.writeEndMarkers(&out.writer, w, .{ .owner = 0, .off = ln_off, .td = 2, .size = 140 }, ms, "0", 5, null, false, 1.0, 1.0, .{ .v = 0 }, &gen, &nn, 0x40);
    try std.testing.expectEqual(@as(usize, 2), n);
    try std.testing.expect(std.mem.indexOf(u8, out.written(), "0\nPOLYLINE\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, out.written(), "0\nHATCH\n") != null);
}





