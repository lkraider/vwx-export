// SPDX-License-Identifier: Apache-2.0
//! Polygon mesh geometry from a Vectorworks mesh node (td40) and its face children
//! (td41).
//!
//! Layout. Each offset is from the node's size word. The records are packed to 2 bytes.
//! - td40. `+104` a 2D box (top, left, bottom, right). `+156` a 3D box (right, top, front,
//!   left, bottom, back), which is (max x, max y, max z, min x, min y, min z). `+208` u32 vertex
//!   count n. `+212` n vertices of 28 bytes. A vertex is x, y, z as f64 in millimetres,
//!   in that order, then 4 undecoded bytes. The node size is `212 + 28·n`.
//! - td41. `+156` the 3D box of the face, or ±DBL_MAX when the cache is empty. `+204` u16 index
//!   count m. `+206` m u32 vertex indices, 1-based. The node size is `206 + 4·m`.
//!
//! Evidence, from the four corpus documents:
//! - The size rules hold for 21193 of 21193 td40 nodes and every td41 node.
//! - The td40 cube equals the extent of its decoded vertices in 21193 of 21193 meshes.
//! - In one corpus document, the face cubes equal the extent of the 1-based vertices in 18840 of
//!   18840 non-empty cubes. The 0-based reading matches none of them.
//!
//! The vertices are in the frame of the node's container. The node holds no transform of its
//! own. The caller places the mesh with the container transforms of the instance.
//! A td76 child tagged `tomx` holds one 3x4 matrix. Its use is undecoded, and `decode` leaves
//! the vertices unchanged by it. The td40 cube equals the raw vertex extent.

const std = @import("std");
const Allocator = std.mem.Allocator;

pub const node_type: u8 = 40;
pub const face_type: u8 = 41;
pub const type_at: usize = 25;
pub const rect_at: usize = 104;
pub const cube_at: usize = 156;
pub const count_at: usize = 208;
pub const vertex_at: usize = 212;
pub const vertex_size: usize = 28;
pub const face_cube_at: usize = 156;
pub const face_count_at: usize = 204;
pub const face_index_at: usize = 206;

/// Upper bounds on one decoded mesh. The corpus maximum is 11818 faces and 44228 vertices in
/// one mesh.
pub const Limits = struct {
    max_vertices: usize = 1 << 22,
    max_faces: usize = 1 << 22,
    max_face_vertices: usize = 1 << 12,
    max_indices: usize = 1 << 24,
};

pub const Error = error{
    OutOfMemory,
    /// The td40 slice is shorter than its header or its size word.
    RecordShort,
    /// The td40 size word differs from the slice length.
    SizeMismatch,
    /// The byte at +25 is not 40.
    NotMesh,
    /// The td40 size differs from `212 + 28·n` for the count n at +208.
    VertexCount,
    /// A td41 child is shorter than its header or its size word.
    FaceShort,
    /// A td41 size differs from `206 + 4·m` for the count m at +204.
    FaceCount,
    /// A td41 face has fewer than 3 indices.
    FaceDegree,
    /// A face index is 0 or above the vertex count.
    IndexRange,
    /// A vertex coordinate is NaN or infinite.
    NonFinite,
    /// The mesh has vertices and no td41 child.
    NoFaces,
    /// The mesh has a vertex count of 0.
    NoVertices,
    /// A child has a node type other than 0, 41, 48, 76, 91 or 121.
    UnknownChild,
    VertexLimit,
    FaceLimit,
    FaceVertexLimit,
    IndexLimit,
};

/// A stable code for each error, for export report rows.
pub fn reason(e: Error) []const u8 {
    return switch (e) {
        error.OutOfMemory => "out_of_memory",
        error.RecordShort => "record_short",
        error.SizeMismatch => "size_mismatch",
        error.NotMesh => "not_mesh",
        error.VertexCount => "vertex_count",
        error.FaceShort => "face_short",
        error.FaceCount => "face_count",
        error.FaceDegree => "face_degree",
        error.IndexRange => "index_range",
        error.NonFinite => "non_finite",
        error.NoFaces => "no_faces",
        error.NoVertices => "no_vertices",
        error.UnknownChild => "unknown_child",
        error.VertexLimit => "vertex_limit",
        error.FaceLimit => "face_limit",
        error.FaceVertexLimit => "face_vertex_limit",
        error.IndexLimit => "index_limit",
    };
}

/// Edge closure of the faces after `weld`. `closed` means each undirected edge between two
/// distinct points is used by exactly two faces in opposite directions.
pub const Closure = enum { closed, open };

pub const Mesh = struct {
    /// Millimetres, x y z, in the container frame.
    positions: [][3]f64,
    /// Face f uses `indices[face_start[f]..face_start[f + 1]]`. Length is faces + 1.
    face_start: []u32,
    /// 0-based indices into `positions`, in stored order.
    indices: []u32,
    /// The value byte of the `cmsh` (closed mesh) tagged data child, or null when the mesh has
    /// none. The corpus holds 0 only.
    cmsh: ?u8 = null,
    /// Whether the td40 cube at +156 equals the vertex extent within 1e-6 mm.
    cube_matches: bool = false,
    /// Children with node type 0, 48, 76, 91 or 121. They hold no geometry.
    other_children: usize = 0,

    pub fn deinit(self: *Mesh, gpa: Allocator) void {
        gpa.free(self.positions);
        gpa.free(self.face_start);
        gpa.free(self.indices);
        self.* = undefined;
    }

    pub fn faceCount(self: *const Mesh) usize {
        return self.face_start.len - 1;
    }

    pub fn face(self: *const Mesh, f: usize) []const u32 {
        return self.indices[self.face_start[f]..self.face_start[f + 1]];
    }

    /// A copy whose positions are unique by exact bit pattern, with faces remapped. Every
    /// mesh of the corpus repeats a position once per face that uses it. `-0.0` and `0.0` are
    /// one position.
    pub fn weld(self: *const Mesh, gpa: Allocator) Allocator.Error!Mesh {
        var map: std.AutoHashMapUnmanaged([3]u64, u32) = .empty;
        defer map.deinit(gpa);
        const remap = try gpa.alloc(u32, self.positions.len);
        defer gpa.free(remap);
        var pos: std.ArrayList([3]f64) = .empty;
        errdefer pos.deinit(gpa);
        for (self.positions, 0..) |p, i| {
            const key = [3]u64{ @bitCast(p[0] + 0.0), @bitCast(p[1] + 0.0), @bitCast(p[2] + 0.0) };
            const g = try map.getOrPut(gpa, key);
            if (!g.found_existing) {
                g.value_ptr.* = @intCast(pos.items.len);
                try pos.append(gpa, p);
            }
            remap[i] = g.value_ptr.*;
        }
        const idx = try gpa.alloc(u32, self.indices.len);
        errdefer gpa.free(idx);
        for (self.indices, idx) |a, *b| b.* = remap[a];
        const fs = try gpa.dupe(u32, self.face_start);
        errdefer gpa.free(fs);
        return .{
            .positions = try pos.toOwnedSlice(gpa),
            .face_start = fs,
            .indices = idx,
            .cmsh = self.cmsh,
            .cube_matches = self.cube_matches,
            .other_children = self.other_children,
        };
    }

    /// Unique undirected edges between consecutive distinct face indices, each as (low, high).
    /// Call it on a welded mesh to get the wire of the mesh with shared edges once.
    pub fn edges(self: *const Mesh, gpa: Allocator) Allocator.Error![][2]u32 {
        var set: std.AutoArrayHashMapUnmanaged([2]u32, void) = .empty;
        defer set.deinit(gpa);
        for (0..self.faceCount()) |f| {
            const v = self.face(f);
            for (v, 0..) |a, k| {
                const b = v[(k + 1) % v.len];
                if (a == b) continue;
                try set.put(gpa, .{ @min(a, b), @max(a, b) }, {});
            }
        }
        return gpa.dupe([2]u32, set.keys());
    }

    /// Edge closure by index. Call it on a welded mesh.
    pub fn closure(self: *const Mesh, gpa: Allocator) Allocator.Error!Closure {
        var dir: std.AutoHashMapUnmanaged([2]u32, u32) = .empty;
        defer dir.deinit(gpa);
        for (0..self.faceCount()) |f| {
            const v = self.face(f);
            for (v, 0..) |a, k| {
                const b = v[(k + 1) % v.len];
                if (a == b) continue;
                const g = try dir.getOrPut(gpa, .{ a, b });
                if (!g.found_existing) g.value_ptr.* = 0;
                g.value_ptr.* += 1;
            }
        }
        if (dir.count() == 0) return .open;
        var it = dir.iterator();
        while (it.next()) |e| {
            if (e.value_ptr.* != 1) return .open;
            if ((dir.get(.{ e.key_ptr[1], e.key_ptr[0] }) orelse 0) != 1) return .open;
        }
        return .closed;
    }
};

fn f64At(s: []const u8, off: usize) f64 {
    return @bitCast(std.mem.readInt(u64, s[off..][0..8], .little));
}

/// The value byte of a `cmsh` tagged data node, or null for any other td76 node. The node is
/// 121 bytes: `TDMD` at +80, the tag bytes `hsmc` at +86, the u16 data type 1 (byte array)
/// at +108, the u32 count 1 at +110 and the byte at +114. The 6 bytes after it are 0 in the
/// corpus. The `tomx` node has the same layout with type 18 and 96 data bytes.
pub fn cmshValue(child: []const u8) ?u8 {
    if (child.len != 121 or child[type_at] != 76) return null;
    if (!std.mem.eql(u8, child[80..84], "TDMD") or !std.mem.eql(u8, child[86..90], "hsmc")) return null;
    if (std.mem.readInt(u16, child[108..110], .little) != 1) return null;
    if (std.mem.readInt(u32, child[110..114], .little) != 1) return null;
    return child[114];
}

fn nodeSize(s: []const u8) ?usize {
    if (s.len < 4) return null;
    return std.mem.readInt(u32, s[0..4], .little);
}

/// Decode one td40 node and its children. `node` is the td40 node from its size word to its
/// end. `children` are its direct child nodes in stream order, each from its size word to its
/// end. The caller owns the result and frees it with `Mesh.deinit`.
pub fn decode(gpa: Allocator, node: []const u8, children: []const []const u8, limits: Limits) Error!Mesh {
    const size = nodeSize(node) orelse return error.RecordShort;
    if (size > node.len or node.len < vertex_at) return error.RecordShort;
    if (size != node.len) return error.SizeMismatch;
    if (node[type_at] != node_type) return error.NotMesh;
    const nv: usize = std.mem.readInt(u32, node[count_at..][0..4], .little);
    if (nv > limits.max_vertices) return error.VertexLimit;
    if ((node.len - vertex_at) % vertex_size != 0 or (node.len - vertex_at) / vertex_size != nv) return error.VertexCount;
    if (nv == 0) return error.NoVertices;

    var faces: usize = 0;
    var total: usize = 0;
    var cmsh: ?u8 = null;
    var other: usize = 0;
    for (children) |c| {
        if (c.len <= type_at) return error.FaceShort;
        switch (c[type_at]) {
            face_type => {
                const cs = nodeSize(c) orelse return error.FaceShort;
                if (cs != c.len or c.len < face_index_at) return error.FaceShort;
                const m: usize = std.mem.readInt(u16, c[face_count_at..][0..2], .little);
                if (c.len != face_index_at + 4 * m) return error.FaceCount;
                if (m < 3) return error.FaceDegree;
                if (m > limits.max_face_vertices) return error.FaceVertexLimit;
                faces += 1;
                total += m;
                if (faces > limits.max_faces) return error.FaceLimit;
                if (total > limits.max_indices) return error.IndexLimit;
            },
            76 => {
                if (cmshValue(c)) |v| cmsh = v;
                other += 1;
            },
            0, 48, 91, 121 => other += 1,
            else => return error.UnknownChild,
        }
    }
    if (faces == 0) return error.NoFaces;

    const positions = try gpa.alloc([3]f64, nv);
    errdefer gpa.free(positions);
    var lo = [3]f64{ std.math.inf(f64), std.math.inf(f64), std.math.inf(f64) };
    var hi = [3]f64{ -std.math.inf(f64), -std.math.inf(f64), -std.math.inf(f64) };
    for (positions, 0..) |*p, k| {
        for (0..3) |a| {
            const x = f64At(node, vertex_at + vertex_size * k + 8 * a);
            if (!std.math.isFinite(x)) return error.NonFinite;
            p[a] = x;
            lo[a] = @min(lo[a], x);
            hi[a] = @max(hi[a], x);
        }
    }
    const cube = [6]f64{ hi[0], hi[1], hi[2], lo[0], lo[1], lo[2] };
    var cube_ok = true;
    for (cube, 0..) |v, j| {
        if (!(@abs(f64At(node, cube_at + 8 * j) - v) <= 1e-6)) cube_ok = false;
    }

    const face_start = try gpa.alloc(u32, faces + 1);
    errdefer gpa.free(face_start);
    const indices = try gpa.alloc(u32, total);
    errdefer gpa.free(indices);
    var f: usize = 0;
    var at: usize = 0;
    for (children) |c| {
        if (c[type_at] != face_type) continue;
        const m: usize = std.mem.readInt(u16, c[face_count_at..][0..2], .little);
        face_start[f] = @intCast(at);
        for (0..m) |q| {
            const ix = std.mem.readInt(u32, c[face_index_at + 4 * q ..][0..4], .little);
            if (ix == 0 or ix > nv) return error.IndexRange;
            indices[at] = ix - 1;
            at += 1;
        }
        f += 1;
    }
    face_start[faces] = @intCast(at);
    return .{
        .positions = positions,
        .face_start = face_start,
        .indices = indices,
        .cmsh = cmsh,
        .cube_matches = cube_ok,
        .other_children = other,
    };
}

/// One DXF polyface face record: 1-based vertex indices, negative for an invisible edge that
/// starts at that vertex, 0 for an unused slot.
pub const FaceRecord = [4]i32;

pub const Polyface = struct {
    records: []FaceRecord,
    /// Faces of more than 4 indices that were left out. Each is nonplanar beyond the
    /// tolerance or failed ear clipping. The caller writes them as MESH faces or as wire.
    refused: []u32,

    pub fn deinit(self: *Polyface, gpa: Allocator) void {
        gpa.free(self.records);
        gpa.free(self.refused);
        self.* = undefined;
    }
};

/// Polyface face records for `m`. A face of 3 or 4 indices is one record as stored. A 4-index
/// face is kept when it is nonplanar. 8414 of 21750 quads in one document are nonplanar by up to
/// 0.72 mm. A face of more than 4 indices is ear clipped when every vertex lies within `tol`
/// mm of its Newell plane, with its inner edges invisible. Any other face goes in `refused`.
pub fn polyface(gpa: Allocator, m: *const Mesh, tol: f64) Allocator.Error!Polyface {
    var recs: std.ArrayList(FaceRecord) = .empty;
    errdefer recs.deinit(gpa);
    var refused: std.ArrayList(u32) = .empty;
    errdefer refused.deinit(gpa);
    var tris: std.ArrayList([3]u32) = .empty;
    defer tris.deinit(gpa);
    for (0..m.faceCount()) |f| {
        const v = m.face(f);
        if (v.len <= 4) {
            var r = FaceRecord{ 0, 0, 0, 0 };
            for (v, 0..) |ix, k| r[k] = @intCast(ix + 1);
            try recs.append(gpa, r);
            continue;
        }
        tris.clearRetainingCapacity();
        if (!try earClip(gpa, m.positions, v, tol, &tris)) {
            try refused.append(gpa, @intCast(f));
            continue;
        }
        for (tris.items) |t| {
            var r = FaceRecord{ 0, 0, 0, 0 };
            for (t, 0..) |k, j| {
                const next = t[(j + 1) % 3];
                // An edge between outline neighbours is visible. Every other edge is a diagonal.
                const boundary = (k + 1) % v.len == next or (next + 1) % v.len == k;
                const one: i32 = @intCast(v[k] + 1);
                r[j] = if (boundary) one else -one;
            }
            try recs.append(gpa, r);
        }
    }
    return .{ .records = try recs.toOwnedSlice(gpa), .refused = try refused.toOwnedSlice(gpa) };
}

/// Ear clip a planar simple polygon. Writes local triangle indices into `out`. Returns false
/// when a vertex lies more than `tol` from the Newell plane, the plane normal is zero, or no
/// ear is found, which happens for a self-intersecting outline.
pub fn earClip(gpa: Allocator, pts: []const [3]f64, v: []const u32, tol: f64, out: *std.ArrayList([3]u32)) Allocator.Error!bool {
    var n = [3]f64{ 0, 0, 0 };
    var c = [3]f64{ 0, 0, 0 };
    for (v, 0..) |ia, k| {
        const a = pts[ia];
        const b = pts[v[(k + 1) % v.len]];
        n[0] += (a[1] - b[1]) * (a[2] + b[2]);
        n[1] += (a[2] - b[2]) * (a[0] + b[0]);
        n[2] += (a[0] - b[0]) * (a[1] + b[1]);
        for (0..3) |x| c[x] += a[x];
    }
    for (&c) |*x| x.* /= @floatFromInt(v.len);
    const len = @sqrt(n[0] * n[0] + n[1] * n[1] + n[2] * n[2]);
    if (!(len > 0)) return false;
    for (&n) |*x| x.* /= len;
    for (v) |ia| {
        const a = pts[ia];
        if (@abs((a[0] - c[0]) * n[0] + (a[1] - c[1]) * n[1] + (a[2] - c[2]) * n[2]) > tol) return false;
    }
    // Project on the plane of the two axes other than the dominant normal component. The
    // projected outline is counter-clockwise when the dropped component of n is positive.
    const drop: usize = if (@abs(n[0]) >= @abs(n[1]) and @abs(n[0]) >= @abs(n[2])) 0 else if (@abs(n[1]) >= @abs(n[2])) 1 else 2;
    const ax: usize = (drop + 1) % 3;
    const ay: usize = (drop + 2) % 3;
    const sign: f64 = if (n[drop] > 0) 1 else -1;
    const p2 = try gpa.alloc([2]f64, v.len);
    defer gpa.free(p2);
    for (v, p2) |ia, *q| q.* = .{ pts[ia][ax], sign * pts[ia][ay] };
    var ring: std.ArrayList(u32) = .empty;
    defer ring.deinit(gpa);
    for (0..v.len) |k| try ring.append(gpa, @intCast(k));
    while (ring.items.len > 3) {
        const r = ring.items;
        var found = false;
        for (0..r.len) |k| {
            const a = r[(k + r.len - 1) % r.len];
            const b = r[k];
            const d = r[(k + 1) % r.len];
            if (cross(p2[a], p2[b], p2[d]) <= 0) continue;
            var inside = false;
            for (r) |o| {
                if (o == a or o == b or o == d) continue;
                if (inTri(p2[o], p2[a], p2[b], p2[d])) {
                    inside = true;
                    break;
                }
            }
            if (inside) continue;
            try out.append(gpa, .{ a, b, d });
            _ = ring.orderedRemove(k);
            found = true;
            break;
        }
        if (!found) return false;
    }
    const r = ring.items;
    if (cross(p2[r[0]], p2[r[1]], p2[r[2]]) <= 0) return false;
    try out.append(gpa, .{ r[0], r[1], r[2] });
    return true;
}

fn cross(a: [2]f64, b: [2]f64, c: [2]f64) f64 {
    return (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0]);
}

fn inTri(p: [2]f64, a: [2]f64, b: [2]f64, c: [2]f64) bool {
    return cross(a, b, p) >= 0 and cross(b, c, p) >= 0 and cross(c, a, p) >= 0;
}

/// Write the `AcDbSubDMesh` groups of a DXF MESH entity for `m`, from subclass marker 100 to
/// the end. The caller writes `0 MESH`, the handle, owner, `AcDbEntity` and layer groups
/// before it. MESH keeps every face with its stored index count and order. Coordinates are
/// multiplied by `k`, the millimetre to drawing unit factor, after `place` maps each point.
pub fn writeSubDMesh(w: anytype, m: *const Mesh, k: f64, place: ?*const [12]f64) !void {
    try w.print("100\nAcDbSubDMesh\n71\n2\n72\n0\n91\n0\n92\n{d}\n", .{m.positions.len});
    for (m.positions) |p| {
        const q = apply(place, p);
        try w.print("10\n{d}\n20\n{d}\n30\n{d}\n", .{ k * q[0], k * q[1], k * q[2] });
    }
    try w.print("93\n{d}\n", .{m.indices.len + m.faceCount()});
    for (0..m.faceCount()) |f| {
        const v = m.face(f);
        try w.print("90\n{d}\n", .{v.len});
        for (v) |ix| try w.print("90\n{d}\n", .{ix});
    }
    try w.print("94\n0\n95\n0\n90\n0\n", .{});
}

/// `place` is a row-major 3x3 matrix M then a translation t. The point is `M·p + t`.
pub fn apply(place: ?*const [12]f64, p: [3]f64) [3]f64 {
    const t = place orelse return p;
    return .{
        t[0] * p[0] + t[1] * p[1] + t[2] * p[2] + t[9],
        t[3] * p[0] + t[4] * p[1] + t[5] * p[2] + t[10],
        t[6] * p[0] + t[7] * p[1] + t[8] * p[2] + t[11],
    };
}

// ---------------------------------------------------------------------------------------------
// Synthetic controls. Each record is built with the layout above.

const T = struct {
    fn meshNode(gpa: Allocator, verts: []const [3]f64) ![]u8 {
        const size = vertex_at + vertex_size * verts.len;
        const s = try gpa.alloc(u8, size);
        @memset(s, 0);
        std.mem.writeInt(u32, s[0..4], @intCast(size), .little);
        s[type_at] = node_type;
        std.mem.writeInt(u32, s[count_at..][0..4], @intCast(verts.len), .little);
        var lo = [3]f64{ std.math.inf(f64), std.math.inf(f64), std.math.inf(f64) };
        var hi = [3]f64{ -std.math.inf(f64), -std.math.inf(f64), -std.math.inf(f64) };
        for (verts, 0..) |p, k| for (0..3) |a| {
            std.mem.writeInt(u64, s[vertex_at + vertex_size * k + 8 * a ..][0..8], @bitCast(p[a]), .little);
            lo[a] = @min(lo[a], p[a]);
            hi[a] = @max(hi[a], p[a]);
        };
        const cube = [6]f64{ hi[0], hi[1], hi[2], lo[0], lo[1], lo[2] };
        for (cube, 0..) |v, j| std.mem.writeInt(u64, s[cube_at + 8 * j ..][0..8], @bitCast(v), .little);
        return s;
    }

    fn faceNode(gpa: Allocator, ids1: []const u32) ![]u8 {
        const size = face_index_at + 4 * ids1.len;
        const s = try gpa.alloc(u8, size);
        @memset(s, 0);
        std.mem.writeInt(u32, s[0..4], @intCast(size), .little);
        s[type_at] = face_type;
        std.mem.writeInt(u16, s[face_count_at..][0..2], @intCast(ids1.len), .little);
        for (ids1, 0..) |ix, q| std.mem.writeInt(u32, s[face_index_at + 4 * q ..][0..4], ix, .little);
        return s;
    }

    fn cmshNode(gpa: Allocator, v: u8) ![]u8 {
        const s = try gpa.alloc(u8, 121);
        @memset(s, 0);
        std.mem.writeInt(u32, s[0..4], 121, .little);
        s[type_at] = 76;
        @memcpy(s[80..84], "TDMD");
        @memcpy(s[86..90], "hsmc");
        std.mem.writeInt(u16, s[108..110], 1, .little);
        std.mem.writeInt(u32, s[110..114], 1, .little);
        s[114] = v;
        return s;
    }

    /// A unit cube as 8 positions repeated per face, 6 quads wound outward.
    const cube_pts = [8][3]f64{ .{ 0, 0, 0 }, .{ 1, 0, 0 }, .{ 1, 1, 0 }, .{ 0, 1, 0 }, .{ 0, 0, 1 }, .{ 1, 0, 1 }, .{ 1, 1, 1 }, .{ 0, 1, 1 } };
    const cube_faces = [6][4]u32{ .{ 0, 3, 2, 1 }, .{ 4, 5, 6, 7 }, .{ 0, 1, 5, 4 }, .{ 1, 2, 6, 5 }, .{ 2, 3, 7, 6 }, .{ 3, 0, 4, 7 } };

    const Built = struct {
        node: []u8,
        kids: [][]u8,
        fn deinit(b: *Built, gpa: Allocator) void {
            gpa.free(b.node);
            for (b.kids) |k| gpa.free(k);
            gpa.free(b.kids);
        }
        fn slices(b: *const Built, buf: [][]const u8) [][]const u8 {
            for (b.kids, 0..) |k, i| buf[i] = k;
            return buf[0..b.kids.len];
        }
    };

    /// Unit cube with per-face duplicated vertices, as the corpus stores them.
    fn unitCube(gpa: Allocator, drop_face: bool) !Built {
        var verts: [24][3]f64 = undefined;
        const nf: usize = if (drop_face) 5 else 6;
        const kids = try gpa.alloc([]u8, nf + 1);
        for (0..nf) |f| {
            var ids: [4]u32 = undefined;
            for (cube_faces[f], 0..) |c, j| {
                verts[4 * f + j] = cube_pts[c];
                ids[j] = @intCast(4 * f + j + 1);
            }
            kids[f] = try faceNode(gpa, &ids);
        }
        kids[nf] = try cmshNode(gpa, 0);
        return .{ .node = try meshNode(gpa, verts[0 .. 4 * nf]), .kids = kids };
    }
};

test "decode: 1-based indices, positions in x y z order, cube check" {
    const gpa = std.testing.allocator;
    var b = try T.unitCube(gpa, false);
    defer b.deinit(gpa);
    var buf: [8][]const u8 = undefined;
    var m = try decode(gpa, b.node, b.slices(&buf), .{});
    defer m.deinit(gpa);
    try std.testing.expectEqual(@as(usize, 24), m.positions.len);
    try std.testing.expectEqual(@as(usize, 6), m.faceCount());
    try std.testing.expectEqualSlices(u32, &.{ 0, 1, 2, 3 }, m.face(0));
    try std.testing.expectEqual([3]f64{ 0, 1, 0 }, m.positions[m.face(0)[1]]);
    try std.testing.expect(m.cube_matches);
    try std.testing.expectEqual(@as(?u8, 0), m.cmsh);
    try std.testing.expectEqual(@as(usize, 1), m.other_children);
}

test "weld, edges and closure: a closed cube and an open box" {
    const gpa = std.testing.allocator;
    var buf: [8][]const u8 = undefined;
    for ([_]bool{ false, true }) |drop| {
        var b = try T.unitCube(gpa, drop);
        defer b.deinit(gpa);
        var m = try decode(gpa, b.node, b.slices(&buf), .{});
        defer m.deinit(gpa);
        try std.testing.expectEqual(Closure.open, try m.closure(gpa));
        var wm = try m.weld(gpa);
        defer wm.deinit(gpa);
        try std.testing.expectEqual(@as(usize, 8), wm.positions.len);
        try std.testing.expectEqual(if (drop) Closure.open else Closure.closed, try wm.closure(gpa));
        const e = try wm.edges(gpa);
        defer gpa.free(e);
        try std.testing.expectEqual(@as(usize, 12), e.len);
    }
}

test "decode: explicit errors for bad records" {
    const gpa = std.testing.allocator;
    const tri = [_][3]f64{ .{ 0, 0, 0 }, .{ 1, 0, 0 }, .{ 0, 1, 0 } };
    const node = try T.meshNode(gpa, &tri);
    defer gpa.free(node);
    const ok = try T.faceNode(gpa, &.{ 1, 2, 3 });
    defer gpa.free(ok);
    const e = std.testing.expectError;

    try e(error.NoFaces, decode(gpa, node, &.{}, .{}));
    try e(error.RecordShort, decode(gpa, node[0..100], &.{ok}, .{}));
    try e(error.RecordShort, decode(gpa, node[0 .. node.len - 1], &.{ok}, .{}));
    const long = try gpa.alloc(u8, node.len + 1);
    defer gpa.free(long);
    @memcpy(long[0..node.len], node);
    try e(error.SizeMismatch, decode(gpa, long, &.{ok}, .{}));

    const zero = try T.faceNode(gpa, &.{ 0, 1, 2 });
    defer gpa.free(zero);
    try e(error.IndexRange, decode(gpa, node, &.{zero}, .{}));
    const high = try T.faceNode(gpa, &.{ 1, 2, 4 });
    defer gpa.free(high);
    try e(error.IndexRange, decode(gpa, node, &.{high}, .{}));
    const two = try T.faceNode(gpa, &.{ 1, 2 });
    defer gpa.free(two);
    try e(error.FaceDegree, decode(gpa, node, &.{two}, .{}));

    try e(error.FaceShort, decode(gpa, node, &.{ok[0 .. ok.len - 1]}, .{}));
    const bad_count = try gpa.dupe(u8, ok);
    defer gpa.free(bad_count);
    std.mem.writeInt(u16, bad_count[face_count_at..][0..2], 4, .little);
    try e(error.FaceCount, decode(gpa, node, &.{bad_count}, .{}));

    const bad_nv = try gpa.dupe(u8, node);
    defer gpa.free(bad_nv);
    std.mem.writeInt(u32, bad_nv[count_at..][0..4], 4, .little);
    try e(error.VertexCount, decode(gpa, bad_nv, &.{ok}, .{}));

    const nan = try gpa.dupe(u8, node);
    defer gpa.free(nan);
    std.mem.writeInt(u64, nan[vertex_at + 8 ..][0..8], @bitCast(std.math.nan(f64)), .little);
    try e(error.NonFinite, decode(gpa, nan, &.{ok}, .{}));

    const not_mesh = try gpa.dupe(u8, node);
    defer gpa.free(not_mesh);
    not_mesh[type_at] = 24;
    try e(error.NotMesh, decode(gpa, not_mesh, &.{ok}, .{}));

    const odd = try gpa.dupe(u8, ok);
    defer gpa.free(odd);
    odd[type_at] = 24;
    try e(error.UnknownChild, decode(gpa, node, &.{odd}, .{}));

    try e(error.VertexLimit, decode(gpa, node, &.{ok}, .{ .max_vertices = 2 }));
    try e(error.FaceLimit, decode(gpa, node, &.{ ok, ok }, .{ .max_faces = 1 }));
    try e(error.FaceVertexLimit, decode(gpa, node, &.{ok}, .{ .max_face_vertices = 2 }));
    try e(error.IndexLimit, decode(gpa, node, &.{ ok, ok }, .{ .max_indices = 5 }));

    const empty = try T.meshNode(gpa, &.{});
    defer gpa.free(empty);
    try e(error.NoVertices, decode(gpa, empty, &.{ok}, .{}));
}

test "decode: a stale cube is reported and the vertices are kept" {
    const gpa = std.testing.allocator;
    const tri = [_][3]f64{ .{ 245.7, 0, 356.5 }, .{ 271.3, 4.49, 358.6 }, .{ 250, 2, 357 } };
    const node = try T.meshNode(gpa, &tri);
    defer gpa.free(node);
    std.mem.writeInt(u64, node[cube_at..][0..8], @bitCast(@as(f64, 31.5)), .little);
    const f = try T.faceNode(gpa, &.{ 3, 1, 2 });
    defer gpa.free(f);
    var m = try decode(gpa, node, &.{f}, .{});
    defer m.deinit(gpa);
    try std.testing.expect(!m.cube_matches);
    try std.testing.expectEqual(tri[2], m.positions[m.face(0)[0]]);
}

test "polyface: quads kept, planar n-gons clipped, nonplanar n-gons refused" {
    const gpa = std.testing.allocator;
    // An L-shaped planar hexagon in z = 5, concave at vertex 4, then a nonplanar pentagon.
    const pts = [_][3]f64{
        .{ 0, 0, 5 },   .{ 2, 0, 5 }, .{ 2, 1, 5 }, .{ 1, 1, 5 }, .{ 1, 2, 5 }, .{ 0, 2, 5 },
        .{ 0, 0, 0 },   .{ 1, 0, 0 }, .{ 1, 1, 0 }, .{ 0, 1, 0.5 }, .{ -1, 0.5, 0 },
    };
    const node = try T.meshNode(gpa, &pts);
    defer gpa.free(node);
    const hex = try T.faceNode(gpa, &.{ 1, 2, 3, 4, 5, 6 });
    defer gpa.free(hex);
    const quad = try T.faceNode(gpa, &.{ 7, 8, 9, 10 });
    defer gpa.free(quad);
    const pent = try T.faceNode(gpa, &.{ 7, 8, 9, 10, 11 });
    defer gpa.free(pent);
    var m = try decode(gpa, node, &.{ hex, quad, pent }, .{});
    defer m.deinit(gpa);
    var pf = try polyface(gpa, &m, 1e-6);
    defer pf.deinit(gpa);
    try std.testing.expectEqualSlices(u32, &.{2}, pf.refused);
    // 4 triangles for the hexagon, then the quad as stored.
    try std.testing.expectEqual(@as(usize, 5), pf.records.len);
    try std.testing.expectEqual(FaceRecord{ 7, 8, 9, 10 }, pf.records[4]);
    // The triangles cover the hexagon area of 3 and no triangle spans the notch.
    var area: f64 = 0;
    var visible: usize = 0;
    for (pf.records[0..4]) |r| {
        var p: [3][3]f64 = undefined;
        for (0..3) |j| {
            p[j] = pts[@as(usize, @abs(r[j])) - 1];
            if (r[j] > 0) visible += 1;
        }
        const c = cross(.{ p[0][0], p[0][1] }, .{ p[1][0], p[1][1] }, .{ p[2][0], p[2][1] });
        try std.testing.expect(c > 0);
        area += c / 2;
    }
    try std.testing.expectApproxEqAbs(@as(f64, 3), area, 1e-12);
    try std.testing.expectEqual(@as(usize, 6), visible);
}

test "polyface: a clockwise planar n-gon is clipped with its winding kept" {
    const gpa = std.testing.allocator;
    const pts = [_][3]f64{ .{ 0, 0, 1 }, .{ 0, 2, 1 }, .{ 1, 3, 1 }, .{ 2, 2, 1 }, .{ 2, 0, 1 } };
    const node = try T.meshNode(gpa, &pts);
    defer gpa.free(node);
    const pent = try T.faceNode(gpa, &.{ 1, 2, 3, 4, 5 });
    defer gpa.free(pent);
    var m = try decode(gpa, node, &.{pent}, .{});
    defer m.deinit(gpa);
    var pf = try polyface(gpa, &m, 1e-6);
    defer pf.deinit(gpa);
    try std.testing.expectEqual(@as(usize, 0), pf.refused.len);
    try std.testing.expectEqual(@as(usize, 3), pf.records.len);
    for (pf.records) |r| {
        var p: [3][3]f64 = undefined;
        for (0..3) |j| p[j] = pts[@as(usize, @abs(r[j])) - 1];
        try std.testing.expect(cross(.{ p[0][0], p[0][1] }, .{ p[1][0], p[1][1] }, .{ p[2][0], p[2][1] }) < 0);
    }
}

test "writeSubDMesh: face list with counts and 0-based indices, transform applied" {
    const gpa = std.testing.allocator;
    const tri = [_][3]f64{ .{ 0, 0, 0 }, .{ 1000, 0, 0 }, .{ 0, 1000, 0 } };
    const node = try T.meshNode(gpa, &tri);
    defer gpa.free(node);
    const f = try T.faceNode(gpa, &.{ 1, 2, 3 });
    defer gpa.free(f);
    var m = try decode(gpa, node, &.{f}, .{});
    defer m.deinit(gpa);
    // A quarter turn about z then a shift of 10 mm in z.
    const place = [12]f64{ 0, -1, 0, 1, 0, 0, 0, 0, 1, 0, 0, 10 };
    var out: std.Io.Writer.Allocating = .init(gpa);
    defer out.deinit();
    try writeSubDMesh(&out.writer, &m, 0.001, &place);
    try std.testing.expectEqualStrings(
        "100\nAcDbSubDMesh\n71\n2\n72\n0\n91\n0\n92\n3\n" ++
            "10\n0\n20\n0\n30\n0.01\n10\n0\n20\n1\n30\n0.01\n10\n-1\n20\n0\n30\n0.01\n" ++
            "93\n4\n90\n3\n90\n0\n90\n1\n90\n2\n94\n0\n95\n0\n90\n0\n",
        out.written(),
    );
}
