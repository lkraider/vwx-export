// SPDX-License-Identifier: Apache-2.0
//! The sections, info, strings, media and points commands. It reaches main.zig's names through the aliases below.

const std = @import("std");
const main = @import("main.zig");
const Allocator = main.Allocator;
const ArrayList = main.ArrayList;
const Dir = main.Dir;
const Header = main.Header;
const Io = main.Io;
const Out = main.Out;
const PointOptions = main.PointOptions;
const Timings = main.Timings;
const Vec3 = main.Vec3;
const decodeUtf16Ascii = main.decodeUtf16Ascii;
const eprint = main.eprint;
const findAll = main.findAll;
const findDoubleRuns = main.findDoubleRuns;
const findVersionToken = main.findVersionToken;
const readBuild = main.readBuild;
const readDouble = main.readDouble;
const readU32 = main.readU32;
const scan = main.scan;
const writeFileChunked = main.writeFileChunked;

/// A bitmap attribute field. `scanBitmaps` matches the 6-byte signature
/// (`u32 72`, `u16 72`), which sits 24 bytes into the 72-byte header, so the
/// header starts at `sig_off - 24` and the payload at `sig_off + 48`.
/// Layout and evidence: docs/format/container.md.
const BitmapField = struct {
    sig_off: usize,
    name: []const u8,
    width: u16,
    height: u16,
    payload_len: u32,
    magic_ok: bool,

    pub fn headerOff(self: BitmapField) usize {
        return self.sig_off - 24;
    }
    pub fn payloadOff(self: BitmapField) usize {
        return self.sig_off + 48;
    }
};

fn bitmapMagic(name: []const u8) ?[]const u8 {
    if (std.mem.eql(u8, name, "PNG")) return "\x89PNG\r\n\x1a\n";
    if (std.mem.eql(u8, name, "Photo - JPEG")) return "\xff\xd8\xff";
    if (std.mem.eql(u8, name, "Foto - JPEG")) return "\xff\xd8\xff";
    return null;
}

fn isAsciiText(s: []const u8) bool {
    for (s) |c| if (c < 0x20 or c > 0x7e) return false;
    return true;
}

/// NUL-terminated string within `max` bytes, as used by the version/licence field
/// at 0x0E (a 32-byte block holding both strings back to back).
fn readCStr(d: []const u8, off: usize, max: usize) []const u8 {
    if (off >= d.len) return "";
    const end = @min(d.len, off + max);
    const raw = d[off..end];
    const n = std.mem.indexOfScalar(u8, raw, 0) orelse raw.len;
    return raw[0..n];
}

fn readU32Le(d: []const u8, off: usize) u32 {
    if (off + 4 > d.len) return 0;
    return std.mem.readInt(u32, d[off..][0..4], .little);
}

fn scanBitmaps(gpa: Allocator, d: []const u8) !ArrayList(BitmapField) {
    var list: ArrayList(BitmapField) = .empty;
    const sig = [_]u8{ 0x48, 0x00, 0x00, 0x00, 0x48, 0x00 };
    var from: usize = 24;
    while (std.mem.indexOfPos(u8, d, from, &sig)) |p| {
        from = p + 1;
        if (p + 48 > d.len) break;
        if (std.mem.readInt(u16, d[p + 10 ..][0..2], .little) != 1) continue;
        const nlen: usize = d[p + 12];
        if (nlen == 0 or nlen > 24 or p + 13 + nlen > d.len) continue;
        const name = d[p + 13 ..][0..nlen];
        if (!isAsciiText(name)) continue;
        const magic = bitmapMagic(name) orelse continue;
        const plen = std.mem.readInt(u32, d[p + 6 ..][0..4], .little);
        const poff = p + 48;
        const magic_ok = plen >= magic.len and
            poff + magic.len <= d.len and
            poff + plen <= d.len and
            std.mem.eql(u8, d[poff..][0..magic.len], magic);
        try list.append(gpa, .{
            .sig_off = p,
            .name = name,
            .width = std.mem.readInt(u16, d[p - 6 ..][0..2], .little),
            .height = std.mem.readInt(u16, d[p - 4 ..][0..2], .little),
            .payload_len = plen,
            .magic_ok = magic_ok,
        });
    }
    return list;
}

/// Byte coverage map, so "classified" and "unclassified" are counted rather than
/// asserted.
const Coverage = struct {
    bits: []u8,
    n: usize,

    pub fn init(gpa: Allocator, n: usize) !Coverage {
        const b = try gpa.alloc(u8, (n + 7) / 8);
        @memset(b, 0);
        return .{ .bits = b, .n = n };
    }
    pub fn deinit(self: Coverage, gpa: Allocator) void {
        gpa.free(self.bits);
    }
    pub fn mark(self: Coverage, from: usize, to: usize) void {
        var i: usize = @min(from, self.n);
        const hi: usize = @min(to, self.n);
        while (i < hi) : (i += 1) self.bits[i >> 3] |= @as(u8, 1) << @intCast(i & 7);
    }
    pub fn count(self: Coverage) usize {
        var total: usize = 0;
        for (self.bits) |b| total += @as(usize, @popCount(b));
        return total;
    }
};

/// The printable ASCII run at `off`, stopping at the first byte outside 0x20..0x7E
/// or after `max` bytes. The pre-2008 layout puts a product string here
/// ("VectorWorks 9") where the modern one puts a `VW<version>` token, so a reader
/// that only matches `VW` sees nothing at all on those files.
fn readAsciiAt(d: []const u8, off: usize, max: usize) []const u8 {
    if (off >= d.len) return "";
    const end = @min(d.len, off + max);
    var i = off;
    while (i < end and d[i] >= 0x20 and d[i] <= 0x7e) i += 1;
    return d[off..i];
}

pub fn cmdSections(gpa: Allocator, out: *Out, d: []const u8, list_fields: bool, tm: *Timings) !void {
    if (d.len < 24) return error.FileTooSmall;

    const preamble_len = readU32(d, 8);
    const declared_size = readU32(d, 0x54);
    const build_num = readU32(d, 0x50);
    const tok1 = findVersionToken(d, 14) orelse "";
    const tok2 = findVersionToken(d, 14 + tok1.len + 1) orelse "";
    const licence = readCStr(d, 0x20, 16);
    const build_str = readBuild(d);

    // The preamble states three things that can be checked against the file itself.
    const build_digits = blk: {
        var i: usize = 0;
        while (i < build_str.len and (build_str[i] < '0' or build_str[i] > '9')) i += 1;
        var v: u32 = 0;
        while (i < build_str.len and build_str[i] >= '0' and build_str[i] <= '9') : (i += 1) {
            v = v * 10 + (build_str[i] - '0');
        }
        break :blk v;
    };
    const rec1_off = preamble_len;
    const rec1_size = readU32Le(d, rec1_off);
    const rec2_off = rec1_off + rec1_size;
    const rec2_size = readU32Le(d, rec2_off);
    const stream_off = rec2_off + rec2_size;
    const has_footer = d.len >= 4 and readU32Le(d, d.len - 4) == 0;
    const stream_end = if (has_footer) d.len - 4 else d.len;
    const hdr_magic = readU32(d, 0);

    // A file shorter than its own preamble plus record 1's size field is a header
    // stub, not a broken document: the PRONOM/DROID samples are exactly this, and
    // calling them malformed would be wrong. So is a file whose declared preamble is
    // not a plausible length, which is what the pre-2008 MiniCAD-era layout looks
    // like from a reader that assumes the modern one.
    const preamble_plausible = preamble_len >= 24 and preamble_len <= d.len;
    const has_records = preamble_plausible and d.len >= @as(usize, preamble_len) + 4;

    try out.print("file             {d} bytes\n", .{d.len});
    try out.print("format version   {s}\n", .{if (tok1.len > 0) tok1 else "(none)"});
    try out.print("writer version   {s}\n", .{if (tok2.len > 0) tok2 else "(none)"});
    if (tok1.len == 0) {
        const pre2008 = readAsciiAt(d, 14, 24);
        if (pre2008.len > 0) try out.print("pre-2008 name string  \"{s}\" at offset 14 (pre-2008 layout)\n", .{pre2008});
    }
    try out.print("licence          {s}\n", .{licence});
    try out.print("build            {d} (from the \"BUILD: \" string)\n", .{build_num});

    if (!has_records) {
        try out.print("preamble         {d} bytes declared\n", .{preamble_len});
        if (!preamble_plausible) {
            try out.print("\nheader stub, not a document: {d} bytes cannot declare a {d}-byte\n", .{ d.len, preamble_len });
            try out.print("preamble. There is no record 1, no object stream, nothing to classify.\n", .{});
        } else {
            try out.print("\nheader stub, not a document: the file ends {d} bytes before\n", .{@as(usize, preamble_len) + 4 - d.len});
            try out.print("record 1's size field, so there is no record 1, no object stream,\n", .{});
            try out.print("and nothing to classify.\n", .{});
        }
        return;
    }

    try out.print("preamble         {d} bytes{s}\n", .{ preamble_len, if (preamble_len == 148) "" else " (not the 148-byte variant)" });

    try out.print("\nchecks (stated by the preamble, verified against the file):\n", .{});
    try out.print("  u32 at 0x54 == file length       {s}\n", .{if (declared_size == d.len) "yes" else "NO"});
    try out.print("  u32 at 0x50 == digits of build   {s}\n", .{if (build_num == build_digits and build_digits != 0) "yes" else "NO"});
    try out.print("  u32 at 0x00 == record 1 size     {s}\n", .{if (hdr_magic == rec1_size) "yes" else "NO"});

    try out.print("\nregion           offset        end           size\n", .{});
    try out.print("preamble         0x{X:0>8}    0x{X:0>8}    {d}\n", .{ @as(usize, 0), preamble_len, preamble_len });
    try out.print("record 1         0x{X:0>8}    0x{X:0>8}    {d}\n", .{ rec1_off, rec2_off, rec1_size });
    try out.print("record 2         0x{X:0>8}    0x{X:0>8}    {d}\n", .{ rec2_off, stream_off, rec2_size });
    try out.print("object stream    0x{X:0>8}    0x{X:0>8}    {d}\n", .{ stream_off, stream_end, stream_end -| stream_off });
    if (has_footer) try out.print("footer           0x{X:0>8}    0x{X:0>8}    {d}\n", .{ stream_end, d.len, d.len - stream_end });

    var cov = try Coverage.init(gpa, d.len);
    defer cov.deinit(gpa);
    cov.mark(0, preamble_len);
    cov.mark(rec1_off, rec2_off);
    cov.mark(rec2_off, stream_off);
    if (has_footer) cov.mark(stream_end, d.len);

    var mf = tm.mark("bitmaps", d.len);
    var fields = try scanBitmaps(gpa, d);
    mf.stop();
    defer fields.deinit(gpa);

    var payload_bytes: usize = 0;
    var ok_count: usize = 0;
    for (fields.items) |f| {
        payload_bytes += f.payload_len;
        if (f.magic_ok) ok_count += 1;
        cov.mark(f.headerOff(), f.payloadOff() + @as(usize, f.payload_len));
    }

    var mx = tm.mark("xt", d.len);
    var xt = try findAll(gpa, d, "TRANSMIT FILE created by modeller version");
    mx.stop();
    defer xt.deinit(gpa);

    var mc = tm.mark("coverage", d.len);
    const classified = cov.count();
    mc.stop();
    try out.print("\nbitmap fields    {d} located by template, {d} with the declared format's magic\n", .{ fields.items.len, ok_count });
    try out.print("  header bytes   {d} ({d} x 72)\n", .{ fields.items.len * 72, fields.items.len });
    try out.print("  payload bytes  {d} ({d}% of file)\n", .{ payload_bytes, payload_bytes * 100 / d.len });
    try out.print("  mismatching    {d} (payload does not start with the declared format's magic)\n", .{fields.items.len - ok_count});
    try out.print("Parasolid XT     {d} transmit blocks (extent not delimited by any verified rule)\n", .{xt.items.len});
    try out.print("\nclassified       {d} bytes ({d}% of file)\n", .{ classified, classified * 100 / d.len });
    try out.print("unclassified     {d} bytes ({d}% of file)\n", .{ d.len - classified, (d.len - classified) * 100 / d.len });

    if (list_fields) {
        try out.print("\n  header       signature    size      format          payload     magic\n", .{});
        for (fields.items) |f| {
            try out.print("  0x{X:0>8}   0x{X:0>8}   {d:>4}x{d:<4} {s:>14}  {d:>9}   {s}\n", .{
                f.headerOff(),
                f.sig_off,
                f.width,
                f.height,
                f.name,
                f.payload_len,
                if (f.magic_ok) "ok" else "MISMATCH",
            });
        }
    }
}

pub fn cmdInfo(gpa: Allocator, out: *Out, d: []const u8) !void {
    if (d.len >= 12 and main.bodyStart(d) > d.len) return error.BodyStartPastEndOfFile;
    var st = try scan(gpa, d);
    defer st.deinit(gpa);

    const h = try Header.parse(d);
    try out.print("file            {d} bytes\n", .{d.len});
    try out.print("record 1 size   {d} bytes\n", .{h.record1_size});
    try out.print("header size     {d}\n", .{h.header_size});
    try out.print("version string  {s}\n", .{h.version_string});
    try out.print("build           {s}\n", .{h.build});
    const uname = h.unitName();
    if (h.unit()) |u| {
        try out.print("document unit   {s} ({d} per inch) -> $INSUNITS {d}\n", .{ uname, h.units_per_inch, u.insunits() });
    } else if (uname.len > 0) {
        try out.print("document unit   {s} ({d} per inch), not writable; dxf writes millimetres\n", .{ uname, h.units_per_inch });
    } else {
        try out.print("document unit   none in the header; dxf writes millimetres\n", .{});
    }
    try out.print("\n", .{});
    try out.print("embedded PNG    {d}\n", .{st.png_offsets.items.len});
    try out.print("zlib streams    ~{d} (heuristic: 78 01 / 78 9c / 78 da)\n", .{st.zlib_hits});
    try out.print("Parasolid XT    {d} transmit blocks (modeller {s})\n", .{
        st.modeller_count,
        if (st.modeller_version.len > 0) st.modeller_version else "?",
    });
    try out.print("doc strings     {d} (well-formed), {d} UTF-16 fragments\n", .{ st.vw_strings.items.len, st.utf16_fragments });
    try out.print("ASCII strings   {d}\n", .{st.ascii.items.len});

    var dbl_bytes: usize = 0;
    for (st.double_runs.items) |r| dbl_bytes += r.end - r.start;
    try out.print("double runs     {d} runs, {d} bytes ({d}% of file)\n", .{
        st.double_runs.items.len,
        dbl_bytes,
        dbl_bytes * 100 / d.len,
    });

    try out.print("largest double runs (candidate geometry):\n", .{});
    const items = st.double_runs.items;
    // report the 12 largest without allocating: simple selection
    var shown: [12]usize = @splat(0);
    var shown_n: usize = 0;
    for (items, 0..) |r, idx| {
        const len = r.end - r.start;
        if (shown_n == shown.len and len <= (items[shown[shown_n - 1]].end - items[shown[shown_n - 1]].start)) continue;
        var k: usize = 0;
        while (k < shown_n and (items[shown[k]].end - items[shown[k]].start) >= len) k += 1;
        var j = @min(shown_n, shown.len - 1);
        while (j > k) : (j -= 1) shown[j] = shown[j - 1];
        shown[k] = idx;
        if (shown_n < shown.len) shown_n += 1;
    }
    for (shown[0..shown_n]) |idx| {
        const r = items[idx];
        const nd = (r.end - r.start) / 8;
        try out.print("  0x{X:0>8}..0x{X:0>8}  {d:>8} doubles  {d:>7} triples\n", .{
            r.start, r.end, nd, nd / 3,
        });
    }
}

pub fn cmdStrings(gpa: Allocator, out: *Out, d: []const u8) !void {
    if (d.len >= 12 and main.bodyStart(d) > d.len) return error.BodyStartPastEndOfFile;
    var st = try scan(gpa, d);
    defer st.deinit(gpa);

    try out.print("# document strings ({d})\n", .{st.vw_strings.items.len});
    for (st.vw_strings.items) |r| {
        const s = try decodeUtf16Ascii(gpa, d[r.start..r.end]);
        defer gpa.free(s);
        try out.print("0x{X:0>8}  ", .{r.start});
        try out.write(s);
        try out.write("\n");
    }
    try out.print("\n# ASCII strings ({d})\n", .{st.ascii.items.len});
    for (st.ascii.items) |r| {
        try out.print("0x{X:0>8}  ", .{r.start});
        try out.write(d[r.start..r.end]);
        try out.write("\n");
    }
}

/// Walk PNG chunks from a signature to IEND and return the total byte length.
fn pngLength(d: []const u8, off: usize) ?usize {
    var p = off + 8;
    while (p + 8 <= d.len) {
        const len = readU32(d, p);
        if (len > (1 << 26)) return null;
        if (p + 12 + len > d.len) return null;
        const typ = d[p + 4 ..][0..4];
        p += 12 + len;
        if (std.mem.eql(u8, typ, "IEND")) return p - off;
    }
    return null;
}

pub fn cmdMedia(gpa: Allocator, io: Io, out: *Out, d: []const u8, outdir: []const u8) !void {
    if (d.len >= 12 and main.bodyStart(d) > d.len) return error.BodyStartPastEndOfFile;
    var offsets = try findAll(gpa, d, "\x89PNG\r\n\x1a\n");
    defer offsets.deinit(gpa);

    main.failed_path = outdir;
    try Dir.cwd().createDirPath(io, outdir);

    var written: usize = 0;
    var total: usize = 0;
    const name_buf = try gpa.alloc(u8, 1024);
    defer gpa.free(name_buf);

    for (offsets.items, 0..) |off, idx| {
        const len = pngLength(d, off) orelse {
            continue;
        };
        const name = try std.fmt.bufPrint(name_buf, "{s}/resource_{d:0>4}.png", .{ outdir, idx });
        main.failed_path = name;
        try Dir.cwd().writeFile(io, .{ .sub_path = name, .data = d[off..][0..len] });
        written += 1;
        total += len;
    }
    try out.print("extracted {d}/{d} PNG resources, {d} bytes -> {s}/\n", .{
        written, offsets.items.len, total, outdir,
    });
}

pub fn cmdPoints(gpa: Allocator, io: Io, out: *Out, d: []const u8, outpath: []const u8, opts: PointOptions) !void {
    if (d.len >= 12 and main.bodyStart(d) > d.len) return error.BodyStartPastEndOfFile;
    var runs = try findDoubleRuns(gpa, d, opts.min_run);
    defer runs.deinit(gpa);

    var aw: std.Io.Writer.Allocating = .init(gpa);
    defer aw.deinit();
    const w = &aw.writer;

    var total_verts: usize = 0;
    var emitted_runs: usize = 0;
    var skipped_unit: usize = 0;
    var skipped_wild: usize = 0;
    var skipped_scattered: usize = 0;

    var index_base: usize = 1;
    for (runs.items, 0..) |r, run_idx| {
        const triples = (r.end - r.start) / 24;
        if (triples < 8) continue;

        // Classify: unit-scale arrays are normals/uv, wildly large values are
        // usually misaligned hits.
        var max_abs: f64 = 0;
        var wild = false;
        for (0..triples) |k| {
            const off = r.start + k * 24;
            const p = Vec3{
                .x = readDouble(d, off),
                .y = readDouble(d, off + 8),
                .z = readDouble(d, off + 16),
            };
            inline for (.{ p.x, p.y, p.z }) |v| {
                const a = @abs(v);
                if (a > max_abs) max_abs = a;
                if (!std.math.isFinite(v) or a > 1.0e6) wild = true;
            }
        }
        if (wild) {
            skipped_wild += 1;
            continue;
        }
        if (max_abs < 2.0 and !opts.include_unit) {
            skipped_unit += 1;
            continue;
        }

        // Locality check. A real point array is a continuous curve or surface:
        // consecutive points are close together. Misaligned float noise produces
        // huge jumps and stale data produces huge extents. Measured on the
        // reference document, real arrays have extent <= ~3e3 and step sizes are
        // <= 0.5, while junk runs jump by thousands of units.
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
            skipped_scattered += 1;
            continue;
        }

        try w.print("# run {d}: 0x{X:0>8}..0x{X:0>8}, {d} triples\n", .{ run_idx, r.start, r.end, triples });
        try w.print("g run_{d}\n", .{run_idx});
        for (0..triples) |k| {
            const off = r.start + k * 24;
            try w.print("v {d:.6} {d:.6} {d:.6}\n", .{
                readDouble(d, off),
                readDouble(d, off + 8),
                readDouble(d, off + 16),
            });
        }
        if (opts.lines and triples >= 2) {
            try w.writeAll("l");
            for (0..triples) |k| try w.print(" {d}", .{index_base + k});
            try w.writeAll("\n");
        }
        index_base += triples;
        total_verts += triples;
        emitted_runs += 1;
    }

    eprint(io, "runs: {d} total, {d} emitted ({d} vertices); skipped {d} unit-scale, {d} wild, {d} scattered\n", .{
        runs.items.len, emitted_runs, total_verts, skipped_unit, skipped_wild, skipped_scattered,
    });
    if (total_verts == 0) {
        eprint(io, "nothing to write\n", .{});
        return;
    }
    try writeFileChunked(io, outpath, aw.written());
    try out.print("wrote {d} vertices from {d} runs -> {s} ({d} bytes)\n", .{
        total_verts, emitted_runs, outpath, aw.written().len,
    });
}
