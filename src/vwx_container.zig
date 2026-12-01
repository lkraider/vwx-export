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
/// (rewritten) and the reference list (rewritten).
pub fn vw2008Mapped(t: u8) bool {
    return switch (t) {
        0, 31, 33 => true,
        else => false,
    };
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
/// stored, none does. Types 6, 11, 54, 57, 65 and 78 are also 4
/// bytes shorter in those files, but no field of theirs was checked, so they are
/// left as stored.
const payload_gap_at = 136;

const payload_gap_types = [_]u8{ 3, 21 };

fn detectLayout(stream: []const u8) NodeLayout {
    if (detect2008(stream)) |lay| return lay;
    var hits = [_]usize{0} ** node_header_lens.len;
    var n76: usize = 0;
    var off: usize = 0;
    const floor = node_header_lens[node_header_lens.len - 1];
    while (off + floor <= stream.len) {
        const size = @as(usize, std.mem.readInt(u32, stream[off..][0..4], .little));
        if (size < floor or off + size > stream.len or stream[off + 25] > 127) break;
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
        if (std.mem.indexOfScalar(u8, &payload_gap_types, stream[off + 25]) != null and body.len >= split) {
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
        const at = dst.items.len;
        try dst.appendNTimes(gpa, 0, 80);
        const w = dst.items[at..][0..80];
        @memcpy(w[8..12], n[4..8]);
        std.mem.writeInt(u64, w[16..24], std.mem.readInt(u32, n[8..12], .little), .little);
        w[24] = n[12];
        w[25] = n[13];
        // A type above 127 keeps its byte, so the walk stops there.
        if (n[13] <= 127 and !vw2008Mapped(n[13])) {
            w[4] = n[13];
            w[25] = if (main.isPrGroup(n[13])) vw2008_unread_list else vw2008_unread;
            if (w[25] == vw2008_unread_list) lay.unread_lists += 1 else lay.unread += 1;
        }
        @memcpy(w[26..38], n[14..26]);
        std.mem.writeInt(u64, w[38..46], std.mem.readInt(u32, n[26..30], .little), .little);
        @memcpy(w[46..56], n[30..40]);
        const body = n[h..];
        const count = if (body.len >= 8) std.mem.readInt(u32, body[0..4], .little) else 0;
        if (n[13] == 33 and body.len >= 8 and body.len == 4 + 4 * (@as(usize, count) + 1)) {
            var cb: [4]u8 = undefined;
            std.mem.writeInt(u32, &cb, count + 1, .little);
            try dst.appendSlice(gpa, &cb);
            for (0..count + 1) |r| {
                var e = [_]u8{0} ** 12;
                std.mem.writeInt(u64, e[0..8], std.mem.readInt(u32, body[4 + 4 * r ..][0..4], .little), .little);
                try dst.appendSlice(gpa, &e);
            }
            lay.refs = count + 1;
        } else if (n[13] == 31) {
            try appendLayer2008(gpa, dst, body);
        } else {
            try dst.appendSlice(gpa, body);
        }
        std.mem.writeInt(u32, dst.items[at..][0..4], @intCast(dst.items.len - at), .little);
        lay.widened += 1;
        off += size;
    }
    try dst.appendSlice(gpa, stream[off..]);
}

/// The record of a `vw2008_header` layer, `body` after its header, appended to `dst` as the
/// VW20/VW21 layer record that `findPascalLayerName` reads: the Pascal name at +204, the design
/// kind 1 at `pascal_layer_kind_at`, and zero elsewhere, so the layer is visible at elevation 0.
/// The name is the Pascal string at body +108; its kind and visibility are not read.
fn appendLayer2008(gpa: Allocator, dst: *ArrayList(u8), body: []const u8) !void {
    const at = dst.items.len - 80;
    try dst.appendNTimes(gpa, 0, pascal_layer_record - 80);
    const r = dst.items[at..][0..pascal_layer_record];
    if (body.len > 108) {
        const nl = @min(@as(usize, body[108]), 63, body.len - 109);
        r[pascal_layer_name_at] = @intCast(nl);
        @memcpy(r[pascal_layer_name_at + 1 ..][0..nl], body[109..][0..nl]);
    }
    r[pascal_layer_kind_at] = 1;
}

/// The stream in the 80-byte layout: `stream` itself, or a widened copy that
/// replaces the contents of `dec`. `stream` may be `dec.bytes()`.
pub fn normaliseLayout(gpa: Allocator, stream: []const u8, lay: *NodeLayout, dec: *Decoded) ![]const u8 {
    lay.* = detectLayout(stream);
    if (lay.header == 80) return stream;
    var wide: ArrayList(u8) = .empty;
    errdefer wide.deinit(gpa);
    try widenNodes(gpa, stream, lay, &wide);
    dec.deinit(gpa);
    dec.list = wide;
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

/// The layer scale `f64` of a td31 layer node. One document's design layers read 100.0 and its
/// sheet layers read 1.0. `patternScale` multiplies page-unit hatch spacing by it. The bytes
/// up to +508 are equal in `text2bim-2024` and `text2bim-2025`, and both read 50.0 here.
pub const layer_scale_at = 248;

/// The layer view matrix of a td31 layer node, at a fixed offset like `layer_scale_at`. It is
/// 12 `f64`: a row-major 3x3 matrix M, then the translation t in mm. A reference export that
/// applies it writes a layer point p at p M + t. An identity M with t = 0 is Top/Plan.
const layer_view_at = 360;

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
            .scale = coord(stream, off + layer_scale_at),
            .view = layerView(stream, off + layer_view_at),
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
    if (r[pascal_layer_kind_at] != 1) return null;
    for (r[pascal_layer_zero_run[0]..pascal_layer_zero_run[1]]) |b| if (b != 0) return null;
    return .{
        .bytes = name,
        .utf16 = false,
        .title_len_at = null,
        .kind_byte = r[pascal_layer_kind_at],
        .z = 0.0,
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

test "findLayerName: the VW20/VW21 record is read only as a design layer with zero elevation bytes" {
    var r = [_]u8{0} ** 812;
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

    r[pascal_layer_kind_at] = 2; // the sheet value is unconfirmed in this layout
    try std.testing.expect(findLayerName(&r, 0, r.len) == null);
    r[pascal_layer_kind_at] = 1;
    r[pascal_layer_zero_run[0] + 3] = 0x40; // the elevation offset is unknown
    try std.testing.expect(findLayerName(&r, 0, r.len) == null);
}

test "findLayerName: the scale and view sit at fixed offsets, wherever the name is" {
    for ([_]usize{ 674, 676, 658 }) |q| {
        var r = [_]u8{0} ** 760;
        std.mem.writeInt(u32, r[q..][0..4], 2, .little);
        r[q + 4] = 'L';
        std.mem.writeInt(u64, r[layer_scale_at..][0..8], @bitCast(@as(f64, 50)), .little);
        std.mem.writeInt(u64, r[layer_view_at..][0..8], @bitCast(@as(f64, 0.25)), .little);
        const ln = findLayerName(&r, 0, r.len).?;
        try std.testing.expectEqual(@as(f64, 50), ln.scale);
        try std.testing.expectEqual(@as(f64, 0.25), ln.view.?[0]);
    }
    var r = [_]u8{0} ** 760;
    std.mem.writeInt(u32, r[676..][0..4], 2, .little);
    r[680] = 'L';
    @memcpy(r[layer_scale_at..][0..10], &[_]u8{ 0, 0, 0, 0, 0, 0, 0x49, 0x40, 0xd4, 0x69 });
    const ln = findLayerName(&r, 0, r.len).?;
    try std.testing.expectEqual(@as(f64, 50), ln.scale);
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
    try std.testing.expectEqual(@as(usize, 3), lay.refs);
    try std.testing.expectEqual(@as(usize, 2), lay.unread);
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
    // The rectangle: no marker, every field at its 80-byte offset, the record as stored, and
    // unmapped: `vw2008_unread`, type 3 at +4. The u32 at +8 is the u64 at +16.
    const r = w[208..];
    try std.testing.expectEqual(@as(u32, 80 + 96), std.mem.readInt(u32, r[0..4], .little));
    try std.testing.expectEqualSlices(u8, &[_]u8{ 3, 0, 0, 0, 0, 0, 0, 0 }, r[4..12]);
    try std.testing.expectEqual(@as(u64, 0xa1), std.mem.readInt(u64, r[16..24], .little));
    try std.testing.expectEqualSlices(u8, &[_]u8{ 0xa5, vw2008_unread }, r[24..26]);
    try std.testing.expectEqual(@as(u16, 1), std.mem.readInt(u16, r[26..28], .little));
    try std.testing.expectEqual(@as(u64, 0x16f174e6), std.mem.readInt(u64, r[38..46], .little));
    try std.testing.expectEqual(@as(u8, 0xb1), r[46]);
    try std.testing.expectEqual(@as(u8, 0xb2), r[55]);
    try std.testing.expectEqualSlices(u8, &([_]u8{0} ** 24), r[56..80]);
    try std.testing.expectEqual(@as(u8, 0xc1), r[80]);
    try std.testing.expectEqual(@as(u8, 0xc2), r[80 + 95]);
    // The terminator ends the stream, and the walk reaches it.
    try std.testing.expectEqual(@as(usize, 208 + 176 + 80), w.len);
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

test "widenNodes: a 40-byte layer becomes the Pascal record, and an unmapped list opener keeps its list" {
    const gpa = std.testing.allocator;
    var s: ArrayList(u8) = .empty;
    defer s.deinit(gpa);
    const tag = try testNode2008(gpa, &s, 48, true, 76, 3, 0);
    @memcpy(tag[40..44], "TDMD");
    // A layer with the name "Plan" at body +108, then a group in it holding one line.
    const ly = try testNode2008(gpa, &s, 40 + 588, true, 31, 2, 0);
    ly[19] = 0x41;
    ly[40 + 108] = 4;
    @memcpy(ly[40 + 109 ..][0..4], "Plan");
    _ = try testNode2008(gpa, &s, 40 + 104, true, 11, 4, 0x1000);
    _ = try testNode2008(gpa, &s, 40 + 52, true, 2, 5, 0x2000);
    _ = try testNode2008(gpa, &s, 40, false, 0, 0, 0);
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
    try std.testing.expectEqualStrings("Plan", ln.bytes);
    try std.testing.expectEqual(@as(u8, 1), ln.kind_byte);
    try std.testing.expectEqual(@as(i16, 0), std.mem.readInt(i16, w[lo + layer_hidden_at ..][0..2], .little));
    // The active-layer bit: VW13 +19 lands on +31.
    try std.testing.expectEqual(@as(u8, 1), w[lo + layer_active_at] & 1);
    const g = lo + pascal_layer_record;
    try std.testing.expectEqual(@as(u8, vw2008_unread_list), w[g + 25]);
    try std.testing.expectEqual(@as(u8, 11), ownType(w, g));
    try std.testing.expectEqual(@as(u8, vw2008_unread), w[g + 184 + 25]);
    try std.testing.expectEqual(@as(u8, 2), ownType(w, g + 184));
    try std.testing.expectEqual(@as(usize, 2), lay.unread);
    try std.testing.expectEqual(@as(usize, 1), lay.unread_lists);
    // The lists still balance: the layer and the group each close, and one terminator closes the root.
    var tree = try parseTree(gpa, w);
    defer treeDeinit(&tree, gpa);
    const walk = try walkNodes(w);
    try std.testing.expectEqualStrings("", walk.stopped);
    try std.testing.expectEqual(@as(usize, 1), walk.types[11]);
    try std.testing.expectEqual(@as(usize, 1), walk.types[2]);
}
