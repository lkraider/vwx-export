// SPDX-License-Identifier: Apache-2.0
//! Document class visibility from a Vectorworks class definition node (td94).
//!
//! The node starts with its u32 size word. The node type is the byte at +25. The class ref is the
//! u16 at +0x1a. The class visibility is the little-endian i16 at +182. Every td94 node of the four
//! corpus documents is 188 bytes.
//!
//! The decoder reads 0 as visible, -1 and 255 as hidden, and 2 as gray. The corpus holds 0 and -1
//! only.
//! No native capture or corpus record holds 2.
//!
//! Vectorworks 2027 (format `0x9E0`) writes 255 (`ff 00`) for a hidden class. Each of the 11
//! hidden classes of the rosetta sources holds 255, and each visible class holds 0. The intent
//! of each rosetta case names the classes its script hides (`ledger/intent.json`, rosetta
//! `aa22ea1`).
//!
//! Evidence:
//! - A document of 103 classes: all 103 equal the native state after a fresh open; 1 is hidden.
//! - A document of 20 classes: all 20 equal; 2 are hidden.
//! - A document of 15 classes: all 15 equal; 2 are hidden.
//! - A document of 18 classes: all 18 equal; all are visible.
//!
//! The value is the document state. A saved view and a sheet-layer viewport each store their own
//! class visibility. This module reads neither of them.

const std = @import("std");

pub const node_type: u8 = 94;
pub const record_size: usize = 188;
pub const type_at: usize = 25;
pub const ref_at: usize = 0x1a;
pub const visibility_at: usize = 182;

pub const Visibility = enum(i16) {
    visible = 0,
    hidden = -1,
    /// No corpus record holds it.
    gray = 2,
};

pub const Error = error{
    /// The slice is shorter than the size word.
    RecordShort,
    /// The size word differs from the slice length.
    SizeMismatch,
    /// The byte at +25 is not 94.
    NotClassDef,
    /// The record is a td94 node of a size other than 188. Its layout is not measured.
    RecordSize,
    /// The i16 at +182 is not -1, 0, 2 or 255.
    VisibilityValue,
};

pub const Class = struct {
    ref: u16,
    visibility: Visibility,
};

/// Decode one td94 node. `node` is the node from its size word to its end.
/// Each error means the visibility of that class is unknown. The caller reports it as unknown
/// and keeps the class content with no visibility claim.
pub fn decode(node: []const u8) Error!Class {
    if (node.len < 4) return error.RecordShort;
    const size = std.mem.readInt(u32, node[0..4], .little);
    if (size > node.len) return error.RecordShort;
    if (size != node.len) return error.SizeMismatch;
    if (node.len <= type_at or node[type_at] != node_type) return error.NotClassDef;
    if (node.len != record_size) return error.RecordSize;
    const v = std.mem.readInt(i16, node[visibility_at..][0..2], .little);
    return .{
        .ref = std.mem.readInt(u16, node[ref_at..][0..2], .little),
        .visibility = switch (v) {
            0 => .visible,
            -1, 255 => .hidden,
            2 => .gray,
            else => return error.VisibilityValue,
        },
    };
}

/// The raw i16 at +182, for a diagnostic. Null when the node is shorter than 184 bytes.
pub fn raw(node: []const u8) ?i16 {
    if (node.len < visibility_at + 2) return null;
    return std.mem.readInt(i16, node[visibility_at..][0..2], .little);
}

pub fn reason(e: anyerror) []const u8 {
    return switch (e) {
        error.RecordShort => "class_record_short",
        error.SizeMismatch => "class_record_size_mismatch",
        error.NotClassDef => "class_record_not_td94",
        error.RecordSize => "class_record_size_unmeasured",
        error.VisibilityValue => "class_visibility_value_unknown",
        else => @errorName(e),
    };
}

const testing = std.testing;

fn hex(comptime s: []const u8) [s.len / 2]u8 {
    @setEvalBranchQuota(10_000);
    var out: [s.len / 2]u8 = undefined;
    _ = std.fmt.hexToBytes(&out, s) catch unreachable;
    return out;
}

// Corpus records: each td94 node in hex, with its stream offset.
const Record = struct { ref: u16, want: Visibility, node: [record_size]u8 };

const corpus = [_]Record{
    // td94 at stream 0x27e6b150, native visible.
    .{ .ref = 757, .want = .visible, .node = hex("bc00000000000000a42c7905000000000000000000000000005ef5020000004100000000000040b8a4a30a000000001100000000000000007f9b875a8e3c4dacb5a64d8914ca86430000000000000000600001010001010100010200000002000000000000646400000000080f2202000000000000080f2202000000000000009a9999999999b93f9a9999999999a93f0000000000b0734001014b000000000000000000000000000000000000000000000000000000000000000000") },
    // td94 at stream 0x27e6d6f6, native hidden.
    .{ .ref = 788, .want = .hidden, .node = hex("bc00000000000000a42c7905000000000000000000000000005e14030000004100000000000040b8a4a30a00000000110000000000000000a4a699c9394546b2933a517d304372bb0000000000000000e00001010001010100010200000002000000000000646400000000080f2202000000000000080f2202000000000000009a9999999999b93f9a9999999999a93f0000000000b0734001014b000000000000000000000000000000000000000000000000000000ffff00000000") },
    // td94 at stream 0x11acd13, native visible.
    .{ .ref = 2, .want = .visible, .node = hex("bc00000000000000a42c7905000000008053ec7add010000005e02000000004100000000000040a8f47add01000000110000000000000000e61f2e44373c491c8d6a316295de9b6a0000000000000000400001010001010100010200000002000100000000646400000000080f2202000000000000080f2202000000000000009a9999999999b93f9a9999999999a93f0000000000b0734001014b000000000000000000000000000000000000000000000000000000000000000000") },
    // td94 at stream 0x11c8f0c, native hidden.
    .{ .ref = 68, .want = .hidden, .node = hex("bc00000000000000a42c7905000000000000000000000000005e44000000004100000000000040a8f47add0100000011000000000000000038e95eb8acb74f8b9f7e1212d401bcba0000000000000000400001010001010100010200000002000100000000646400000000080f2202000000000000080f2202000000000000009a9999999999b93f9a9999999999a93f0000000000b0734001014b000000000000000000000000000000000000000000000000000000ffff00000000") },
    // td94 at stream 0x11c8fc8, native hidden.
    .{ .ref = 69, .want = .hidden, .node = hex("bc00000000000000a42c7905000000000000000000000000005e45000000004100000000000040a8f47add010000001100000000000000001ff517458c0c46589873c166c25c25a10000000000000000400001010001010100010200000002000100000000646400000000080f2202000000000000080f2202000000000000009a9999999999b93f9a9999999999a93f0000000000b0734001014b000000000000000000000000000000000000000000000000000000ffff00000000") },
    // td94 at stream 0x98cdc0, native hidden.
    .{ .ref = 118, .want = .hidden, .node = hex("bc00000000000000a42c7905000000000000000000000000005e760000000041000000000000a8938e5d1302000000110000000000000000b892d13f27804d4d800d2eb349d27f680020d50f15020000800001010001010100010000000000000000000000000000000000080f2202000000000000080f2202000000000000009a9999999999b93f9a9999999999a93f0000000000b0734001014b000000000000000000000000000000000000000000000000000000ffff00000000") },
    // td94 at stream 0x98d984, native hidden.
    .{ .ref = 755, .want = .hidden, .node = hex("bc00000000000000a42c7905000000000000000000000000005ef30200000041000000000000a8938e5d13020000002100000000000000002f44a2876a5e40da811738e9a96b5f670000000000000000400001010001010100010200000002000100000000646400000000080f2202000000000000080f2202000000000000009a9999999999b93f9a9999999999a93f0000000000b0734001014b000000000000000000000000000000000000000000000000000000ffff00000000") },
    // td94 at stream 0x993018, native visible.
    .{ .ref = 1438, .want = .visible, .node = hex("bc00000000000000a42c7905000000000000000000000000005e9e0500000041000000000000a8938e5d1302000000210000000000000000b56812fdc2614dd1949ea4d92aaa93bf0000000000000000400001010001010100010200000002000100000000646400000000080f2202000000000000080f2202000000000000009a9999999999b93f9a9999999999a93f0000000000b0734001014b000000000000000000000000000000000000000000000000000000000000000000") },
    // td94 at stream 0xd7d1a10, native visible.
    .{ .ref = 990, .want = .visible, .node = hex("bc00000000000000a42c7905000000000000000000000000005ede0300000041000000000000c0dcfad80600000000110000000000000000406d53bcabc14629a479c0895eafe1980000000000000000400000010001eb04000123fcffff0200000000000064640000008f070f220200000000008f070f2202000000000000009a9999999999b93f9a9999999999a93f0000000000b0734001014b000000000000000000000000000000000000000000000000000000000000000000") },
};

// Rosetta records. `vwx-export decode --dump` writes the stream, and each td94 node is printed in hex.
const rosetta = [_]Record{
    // resource.class.visibility td94 at stream 0x2a7a7, 'Rosetta-Class-Ä1', hidden in ledger/intent.json.
    .{ .ref = 9, .want = .hidden, .node = hex("bc00000000000000a42c790500000000007e246400600000005e090000000041000000000000009c693201000000006100000000000000003d6639f2ebd4492ba244ae67c6e5635c0000000000000000400001010001010100010200000002000100000000646400000000080f2202000000000000080f2202000000000000009a9999999999b93f9a9999999999a93f0000000000b0734001014b000000000000000000000000000000000000000000000000000000ff0000000000") },
    // resource.class.visibility td94 at stream 0x2a8dc, 'Rosetta-Class-B2', visible in ledger/intent.json.
    .{ .ref = 11, .want = .visible, .node = hex("bc00000000000000a42c7905000000000028246400600000005e0b0000000041000000000000009c69320100000000510000000000000000d9eeb50592464619828da5764bc0d67f0000000000000000400001010001010100010200000002000100000000646400000000080f2202000000000000080f2202000000000000009a9999999999b93f9a9999999999a93f0000000000b0734001014b000000000000000000000000000000000000000000000000000000000000000000") },
};

test "corpus records decode to their native state" {
    for (corpus ++ rosetta) |c| {
        const got = try decode(&c.node);
        try testing.expectEqual(c.ref, got.ref);
        try testing.expectEqual(c.want, got.visibility);
    }
}

test "each corpus record holds ff ff or 00 00 at +182" {
    // Each hidden record holds ff ff at +182, and each visible record holds 00 00.
    for (corpus) |c| {
        const want: [2]u8 = if (c.want == .hidden) .{ 0xff, 0xff } else .{ 0, 0 };
        try testing.expectEqualSlices(u8, &want, c.node[visibility_at..][0..2]);
    }
    for (rosetta) |c| {
        const want: [2]u8 = if (c.want == .hidden) .{ 0xff, 0 } else .{ 0, 0 };
        try testing.expectEqualSlices(u8, &want, c.node[visibility_at..][0..2]);
    }
}

test "the validation errors and the gray value" {
    var n = corpus[0].node;
    try testing.expectError(error.RecordShort, decode(n[0..3]));
    try testing.expectError(error.RecordShort, decode(n[0..100]));
    var long: [record_size + 4]u8 = @splat(0);
    @memcpy(long[0..record_size], &n);
    try testing.expectError(error.SizeMismatch, decode(&long));
    std.mem.writeInt(u32, long[0..4], record_size + 4, .little);
    try testing.expectError(error.RecordSize, decode(&long));
    n[type_at] = 55;
    try testing.expectError(error.NotClassDef, decode(&n));
    n[type_at] = node_type;
    std.mem.writeInt(i16, n[visibility_at..][0..2], 1, .little);
    try testing.expectError(error.VisibilityValue, decode(&n));
    try testing.expectEqual(@as(?i16, 1), raw(&n));
    try testing.expectEqual(@as(?i16, null), raw(n[0..183]));
    std.mem.writeInt(i16, n[visibility_at..][0..2], 2, .little);
    try testing.expectEqual(Visibility.gray, (try decode(&n)).visibility);
    try testing.expectEqualStrings("class_visibility_value_unknown", reason(error.VisibilityValue));
    try testing.expectEqualStrings("OutOfMemory", reason(error.OutOfMemory));
}
