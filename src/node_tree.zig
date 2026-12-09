// SPDX-License-Identifier: Apache-2.0
//! The container tree: Tree, the child lists, the graphic owners and the wall helpers. It reaches main.zig's names
//! through the aliases below.

const std = @import("std");
const main = @import("main.zig");
const Allocator = main.Allocator;
const Edge = main.Edge;
const Pt = main.Pt;
const boxCorners = main.boxCorners;
const bitmapPattern = main.bitmapPattern;
const bulgeArc = main.bulgeArc;
const componentGroup = main.componentGroup;
const containerKind = main.containerKind;
const coord = main.coord;
const csg_tree_node = main.csg_tree_node;
const extrude_node = main.extrude_node;
const fillOutline = main.fillOutline;
const fillPattern = main.fillPattern;
const instanceTarget = main.instanceTarget;
const mask_fill = main.mask_fill;
const min_node_size = main.min_node_size;
const nodeFill = main.nodeFill;
const parametric_node = main.parametric_node;
const polylineArcs = main.polylineArcs;
const polylineClosed = main.polylineClosed;
const rawLineweight = main.rawLineweight;
const treeClassify = main.treeClassify;
const vertexByte = main.vertexByte;
const vt_corner = main.vt_corner;
const vt_radius = main.vt_radius;

/// The node types that open a child list.
///
/// Each of these opens a child list, and a terminator (type 0) closes the
/// innermost one. Measured: with this list, every child list closes in all 186 rosetta
/// sources, and one extra terminator closes the document root (docs/format/nodes.md,
/// "The tree"). On a large document, 1,129 lists open against 1,130 terminators. 117 is the
/// exporter's own `vw2008_unread_list`.
pub fn isPrGroup(td: u8) bool {
    return switch (td) {
        11, 16, 24, 31, 32, 34, 38, 40, 51, 54, 57, 63, 65, 68, 71, 78, 83, 84, 86, 89, 92, 117, 118 => true,
        else => false,
    };
}

/// Whether a node is a 3D body whose children build it: extrude 24, sweep 34, multi-extrude 38,
/// mesh 40 and CSG tree 84, each of which opens a child list. A 2D child of one is a profile, path
/// or operand in the body's own frame. Several symbol definitions of one document each hold a td34
/// sweep whose td21 profile spans 325 × 570 mm, and the native instance box equals the scaled td6
/// arc alone.
pub fn solidGroup(td: u8) bool {
    return switch (td) {
        extrude_node, 34, 38, 40, csg_tree_node => true,
        else => false,
    };
}

/// A group directly under a symbol definition that Vectorworks writes as an anonymous
/// `Group-N` block, placed by an `INSERT` at the origin.
///
/// A definition also holds component groups: one with a wrapped copy of the 2D drawing,
/// an empty one, and the other views. The low nibble of `+0x2f` is 2 on those. It
/// agrees with the presence of a 156-byte td76 child on all 413 such groups in
/// four documents. The nibble is 2 on 13,765 nodes of other types, so it is read only on
/// a group under a definition.
///
/// A group that holds only 3D content (a car or a bicycle symbol's) is absent from the
/// reference, which writes the 2D component of a hybrid symbol. The search stops at
/// solids. An instance or a plug-in makes the group drawn when `containerKind` finds 2D in
/// it.
///
/// The search reads the linked objects, so a group whose 2D objects are all hidden writes no
/// block.
///
/// With `plane_3d`, a 2D object on a working plane (`onWorkingPlane`) is 3D content: Vectorworks
/// draws it with the symbol's 3D part, in its own plane, and leaves it out of the 2D component,
/// so a group whose 2D objects all lie on working planes writes no 2D block. An export that
/// writes a symbol as one block passes false and keeps the group.
pub fn drawnDefinitionGroup(stream: []const u8, tree: *const Tree, off: usize, plane_3d: bool) bool {
    if (off + 0x30 > stream.len or stream[off + 0x2f] & 0xf == 2) return false;
    const root = tree.by_off.get(off) orelse return false;
    var it = tree.walk(root);
    while (it.next_()) |ci| switch (tree.td[ci]) {
        2, 3, 4, 5, 6, 8, 10, 13, 14, 17, 21, 22 => if (!plane_3d or !onWorkingPlane(stream, tree.off[ci])) return true,
        15 => {
            it.skip();
            if (instanceTarget(tree, stream, ci)) |d| {
                if (containerKind(tree, d) & 1 != 0) return true;
            }
        },
        parametric_node => {
            it.skip();
            if (containerKind(tree, ci) & 1 != 0) return true;
        },
        24, 25, 34, 38, 40, 84, 111, 113, 114 => it.skip(),
        else => {},
    };
    return false;
}

/// The node types the export treats as drawing. A record run ends where one of
/// them starts.
pub fn isGraphic(td: u8) bool {
    return switch (td) {
        2, 3, 4, 5, 6, 8, 9, 10, 11, 13, 14, 15, 17, 21, 22, 24, 25, 34, 38, 40, 41, 56, 63, 67, 68, 71, 81, 82, 83, 84, 85, 86, 89, 95, 111, 113, 122 => true,
        else => false,
    };
}

/// The document's node tree: one entry per node, in stream order.
///
/// This is the second of the two structures the body has, and the two are not the
/// same graph. `+0x26` is an owner *address*, which the export walks to find geometry
/// and which is the only thing that places a node on a layer. The child lists closed by
/// a terminator (type 0) are the containment tree, and a container's own records hang off a group
/// *inside* it rather than off the container's address; that is why a definition's
/// owner-linked children and its tree children are different sets (13 against 13, 45
/// against 68, 24 against 36 on three definitions of one document) and why attributes have to be
/// read from this one.
///
/// The geometry does not need it: over every definition in that document the two agree on
/// `LINE`, rectangle (td3), polygon (td5), text (td10) and symbol instance (td15) children,
/// differing by a single polyline (td21). So the owner walk stays as it is, and only records come from
/// here.
pub const Tree = struct {
    off: []usize,
    td: []u8,
    /// The enclosing container, or `no_node` at the root.
    parent: []u32,
    first_child: []u32,
    next_sibling: []u32,
    /// The child links before `hideClasses` unlinked the hidden objects, or empty when it
    /// unlinked none. `all` reads them.
    all_first_child: []u32 = &.{},
    all_next_sibling: []u32 = &.{},
    /// Nodes by their `+0x1a` ref number, which is how a definition is reached from
    /// an instance's `+142`.
    by_ref: std.AutoHashMapUnmanaged(u32, u32) = .empty,
    /// Nodes by stream offset, which is how an instance met during the geometry walk
    /// becomes the index its siblings are found from.
    by_off: std.AutoHashMapUnmanaged(usize, u32) = .empty,
    /// Per node, the strongly connected component of a symbol definition (td16), or `no_node`
    /// for every other node. `treeClassify` fills it.
    scc: []u32 = &.{},
    /// Per container (td16 or td86), its class under the hybrid visibility rule, as bits: 1 for
    /// 2D, 2 for 3D. Bit 4 marks a 3D node in the container's own drawn list. 0 for every other
    /// node. `treeClassify` fills it.
    kind: []u8 = &.{},
    /// The lists still open when the stream ends.
    open_lists: u32 = 0,
    /// The terminators with no list to close. A whole document has exactly 1: its last
    /// node, which closes the document root (nodes.md).
    root_closes: u32 = 0,

    pub const no_node = std.math.maxInt(u32);

    /// Whether the child lists balance: every list closes, and one terminator closes the
    /// document root. A changed type byte that opens or closes a list breaks it.
    pub fn balanced(self: *const Tree) bool {
        return self.open_lists == 0 and self.root_closes == 1;
    }

    pub fn children(self: *const Tree, i: u32) ChildIter {
        return .{ .sibling = self.next_sibling, .next = self.first_child[i] };
    }

    /// The children of `i` with the objects of hidden classes included. The hybrid visibility
    /// rule's class reads every object, so the decisions that classify a container read these.
    pub fn all(self: *const Tree, i: u32) ChildIter {
        if (self.all_first_child.len == 0) return self.children(i);
        return .{ .sibling = self.all_next_sibling, .next = self.all_first_child[i] };
    }

    pub const ChildIter = struct {
        sibling: []const u32,
        next: u32,
        pub fn next_(self: *ChildIter) ?u32 {
            const i = self.next;
            if (i == no_node) return null;
            self.next = self.sibling[i];
            return i;
        }
    };

    /// The nodes under `root` in depth-first order, through the `children` links.
    pub fn walk(self: *const Tree, root: u32) Walk {
        return .{ .root = root, .parent = self.parent, .first = self.first_child, .sibling = self.next_sibling, .at = root };
    }

    /// `walk` through the `all` links.
    pub fn walkAll(self: *const Tree, root: u32) Walk {
        if (self.all_first_child.len == 0) return self.walk(root);
        return .{ .root = root, .parent = self.parent, .first = self.all_first_child, .sibling = self.all_next_sibling, .at = root };
    }

    /// A depth-first walk that returns to a parent through `parent`, so it holds no stack and
    /// reaches every node at any depth and any sibling count. `skip` leaves out the children of
    /// the node that `next_` returned last.
    pub const Walk = struct {
        root: u32,
        parent: []const u32,
        first: []const u32,
        sibling: []const u32,
        at: u32,
        enter: bool = true,

        pub fn next_(self: *Walk) ?u32 {
            var i = self.at;
            if (self.enter and self.first[i] != no_node) {
                self.at = self.first[i];
                return self.at;
            }
            self.enter = true;
            while (i != self.root) : (i = self.parent[i]) {
                if (self.sibling[i] != no_node) {
                    self.at = self.sibling[i];
                    return self.at;
                }
            }
            self.at = self.root;
            self.enter = false;
            return null;
        }

        pub fn skip(self: *Walk) void {
            self.enter = false;
        }
    };
};

/// The deepest nesting `parseTree` accepts. The deepest measured document nests 21 lists
/// (nodes.md). Walks up the parent chain cost the depth for every node, so a stream nested
/// far deeper is refused rather than walked.
pub const max_depth = 1000;

/// Build the tree in one pass, tracking the open lists on a stack.
pub fn parseTree(gpa: Allocator, stream: []const u8) !Tree {
    var offs = std.ArrayList(usize).empty;
    var tds = std.ArrayList(u8).empty;
    errdefer offs.deinit(gpa);
    errdefer tds.deinit(gpa);
    var off: usize = 0;
    while (off + min_node_size <= stream.len) {
        const size = @as(usize, std.mem.readInt(u32, stream[off..][0..4], .little));
        if (size < min_node_size or off + size > stream.len) break;
        try offs.append(gpa, off);
        try tds.append(gpa, stream[off + 25]);
        off += size;
    }
    const n = offs.items.len;
    const parent = try gpa.alloc(u32, n);
    errdefer gpa.free(parent);
    const first_child = try gpa.alloc(u32, n);
    errdefer gpa.free(first_child);
    const next_sibling = try gpa.alloc(u32, n);
    errdefer gpa.free(next_sibling);
    for (first_child) |*x| x.* = Tree.no_node;
    for (next_sibling) |*x| x.* = Tree.no_node;
    var stack = std.ArrayList(u32).empty;
    defer stack.deinit(gpa);
    var last = std.ArrayList(u32).empty;
    defer last.deinit(gpa);
    var root_closes: u32 = 0;
    for (0..n) |j| {
        const td = tds.items[j];
        const p: u32 = if (stack.items.len > 0) stack.items[stack.items.len - 1] else Tree.no_node;
        parent[j] = p;
        if (p != Tree.no_node) {
            const lvl = stack.items.len - 1;
            if (last.items[lvl] == Tree.no_node) {
                first_child[p] = @intCast(j);
            } else {
                next_sibling[last.items[lvl]] = @intCast(j);
            }
            last.items[lvl] = @intCast(j);
        }
        if (td == 0) {
            // The document root's terminator has no list to close; that one underflow
            // is expected, and `Tree.balanced` counts it.
            if (stack.items.len > 0) {
                _ = stack.pop();
                _ = last.pop();
            } else root_closes += 1;
        } else if (isPrGroup(td)) {
            if (stack.items.len >= max_depth) return error.NestingTooDeep;
            try stack.append(gpa, @intCast(j));
            try last.append(gpa, Tree.no_node);
        }
    }
    var tree = Tree{
        .off = try offs.toOwnedSlice(gpa),
        .td = try tds.toOwnedSlice(gpa),
        .parent = parent,
        .first_child = first_child,
        .next_sibling = next_sibling,
        .open_lists = @intCast(stack.items.len),
        .root_closes = root_closes,
    };
    for (0..n) |j| {
        try tree.by_off.put(gpa, tree.off[j], @intCast(j));
        if (j + 0x1c <= stream.len) {
            const r = std.mem.readInt(u16, stream[tree.off[j] + 0x1a ..][0..2], .little);
            if (r != 0) try tree.by_ref.put(gpa, r, @intCast(j));
        }
    }
    try treeClassify(gpa, &tree, stream, null);
    return tree;
}

/// Unlink from its container each object whose class ref (`+0x20`) is in `refs`, and put its
/// offset and the offsets of the nodes under it in `gone`. Returns the count of hidden
/// objects. The caller names the hidden classes. A container is a symbol definition, a plug-in, a group or a
/// layer. `tree.all` keeps the unlinked objects for the decisions that classify a container.
///
/// A hidden group stays linked and goes in `inline_groups`. The hybrid visibility rule gives the
/// group `omitted-hidden-class` and still walks its children from `drawn`, so the export
/// writes the children in the block of the group's container. A component group is outside
/// `drawn` and keeps its `component-group` verdict. A group placed on a layer keeps its INSERT,
/// because the rule walks symbol definitions and plug-ins alone.
pub fn hideClasses(gpa: Allocator, tree: *Tree, stream: []const u8, refs: []const u16, gone: *std.AutoHashMapUnmanaged(usize, void), inline_groups: *std.AutoHashMapUnmanaged(usize, void)) !usize {
    if (refs.len == 0) return 0;
    if (tree.all_first_child.len == 0) {
        tree.all_first_child = try gpa.dupe(u32, tree.first_child);
        tree.all_next_sibling = try gpa.dupe(u32, tree.next_sibling);
    }
    var n: usize = 0;
    for (0..tree.off.len) |j| {
        const p = tree.parent[j];
        if (p == Tree.no_node) continue;
        // A parent comes before its children in the stream, so its entry is already made.
        if (gone.contains(tree.off[p])) {
            try gone.put(gpa, tree.off[j], {});
            continue;
        }
        switch (tree.td[p]) {
            11, 16, 31, parametric_node => {},
            else => continue,
        }
        switch (tree.td[j]) {
            0, 16, 31 => continue,
            else => {},
        }
        const off = tree.off[j];
        if (off + 0x30 > stream.len) continue;
        if (std.mem.indexOfScalar(u16, refs, std.mem.readInt(u16, stream[off + 0x20 ..][0..2], .little)) == null) continue;
        if (tree.td[j] == 11) {
            if (tree.td[p] == 31 or componentGroup(stream, off)) continue;
            try inline_groups.put(gpa, off, {});
            n += 1;
            continue;
        }
        try gone.put(gpa, off, {});
        n += 1;
        if (tree.first_child[p] == j) {
            tree.first_child[p] = tree.next_sibling[j];
            continue;
        }
        var c = tree.first_child[p];
        while (c != Tree.no_node and tree.next_sibling[c] != j) c = tree.next_sibling[c];
        if (c != Tree.no_node) tree.next_sibling[c] = tree.next_sibling[j];
    }
    return n;
}

pub fn treeDeinit(self: *Tree, gpa: Allocator) void {
    gpa.free(self.off);
    gpa.free(self.td);
    gpa.free(self.parent);
    gpa.free(self.first_child);
    gpa.free(self.next_sibling);
    if (self.all_first_child.len != 0) gpa.free(self.all_first_child);
    if (self.all_next_sibling.len != 0) gpa.free(self.all_next_sibling);
    self.by_ref.deinit(gpa);
    self.by_off.deinit(gpa);
    if (self.scc.len != 0) gpa.free(self.scc);
    if (self.kind.len != 0) gpa.free(self.kind);
}

/// Whether a layer node sits inside a layer (31), a symbol definition (16) or a plug-in
/// (86) in the containment tree. The visibility check takes a node's layer from its top container, so
/// it never counts what such a layer holds.
pub fn layerNested(tree: *const Tree, layer_off: usize) bool {
    const li = tree.by_off.get(layer_off) orelse return false;
    var p = tree.parent[li];
    while (p != Tree.no_node) : (p = tree.parent[p]) {
        switch (tree.td[p]) {
            31, 16, parametric_node => return true,
            else => {},
        }
    }
    return false;
}

/// Counts of graphic nodes by their nearest layer (31) or symbol definition (16)
/// ancestor in the containment tree.
const GraphicOwners = struct {
    under_layer: usize = 0,
    under_symdef: usize = 0,
    under_neither: usize = 0,
};

/// Classify every graphic node by its nearest layer or symbol-definition ancestor. The
/// result depends only on `td` and `parent`, so a definition that no instance places
/// still counts its contents under `under_symdef`. `parseTree` always gives a parent a
/// lower index than its child. A parent index outside `td`, or a walk longer than
/// `td.len` steps, ends the walk and counts the node under neither.
pub fn graphicOwners(td: []const u8, parent: []const u32) GraphicOwners {
    var r = GraphicOwners{};
    for (td, 0..) |t, i| {
        if (!isGraphic(t)) continue;
        var p = parent[i];
        var steps: usize = 0;
        while (p < td.len and steps < td.len and td[p] != 31 and td[p] != 16) : (steps += 1) p = parent[p];
        if (p >= td.len or steps >= td.len) {
            r.under_neither += 1;
        } else if (td[p] == 31) {
            r.under_layer += 1;
        } else {
            r.under_symdef += 1;
        }
    }
    return r;
}

/// Whether a node sits inside a wall (68) in the containment tree.
pub fn underWall(tree: *const Tree, off: usize) bool {
    const i = tree.by_off.get(off) orelse return false;
    var p = tree.parent[i];
    while (p != Tree.no_node) : (p = tree.parent[p]) {
        if (tree.td[p] == 68) return true;
    }
    return false;
}

/// Whether a wall has the paired 2D products that the DWG writer preserves as
/// anonymous blocks. The discriminator is the polygon group. Walls of other documents
/// have line-wrapper caches too, but no polygon product. `wallLineWrapper` places their
/// wrapper.
pub fn wallHasGroupProducts(tree: *const Tree, wall_off: usize) bool {
    const wi = tree.by_off.get(wall_off) orelse return false;
    var groups = tree.children(wi);
    while (groups.next_()) |gi| {
        if (tree.td[gi] != 11) continue;
        var children = tree.children(gi);
        while (children.next_()) |ci| if (tree.td[ci] == 5) return true;
    }
    return false;
}

/// Whether td11 `group_off` directly in a wall holds a group. That group wraps the wall's
/// line representation. The references of building.wall.straight, curved and joined_l_t
/// place it as one INSERT after the wall's direct lines. A reference of 27 walls places 27
/// such INSERTs, one for each wall.
pub fn wallLineWrapper(tree: *const Tree, group_off: usize) bool {
    const gi = tree.by_off.get(group_off) orelse return false;
    var children = tree.children(gi);
    while (children.next_()) |ci| if (tree.td[ci] == 11) return true;
    return false;
}

/// Whether a td5 or td21 directly in a wall is the wall's whole outline. Bit 0x02 of +0x63
/// hides it at the medium detail level, as `hiddenAtMedium` reads for td2 and td3. A wall
/// stores its outline with 6 there and each component polygon with 1. The references of
/// building.wall.straight, curved and joined_l_t write only the component. One reference
/// writes one SOLID where each of its 27 walls holds both.
pub fn wallOutline(stream: []const u8, e: Edge) bool {
    if (e.td != 5 and e.td != 21) return false;
    return e.off + 0x64 <= stream.len and stream[e.off + 0x63] & 0x02 != 0;
}

/// The WIPEOUT outline of a wall component polygon with white fill and fill pattern 1, or
/// null. The component of building.wall.straight holds line style 0, colour 0x0100 and
/// fill pattern 1, and its reference writes one WIPEOUT and no POLYLINE for it.
pub fn wallMask(stream: []const u8, e: Edge, k: f64, classes: *const std.AutoHashMap(u16, usize), q: []Pt) ?[]Pt {
    if (e.td != 5 and e.td != 21) return null;
    const f = nodeFill(stream, e, classes) orelse return null;
    if (f.colour != mask_fill or (fillPattern(stream, e.off, classes) orelse return null) != 1) return null;
    return fillOutline(stream, e, k, q) orelse wallArcOutline(stream, e, k, q);
}

/// The corners of a white td5 wall component whose fill is a pattern, or null. The second
/// component of resource.wall_style.named holds colour 0x0100 and fill pattern 3, and its
/// reference writes one SOLID of colour 255 for it.
pub fn wallPatternSolid(stream: []const u8, e: Edge, k: f64, classes: *const std.AutoHashMap(u16, usize), q: []Pt) ?*const [4]Pt {
    if (e.td != 5) return null;
    const f = nodeFill(stream, e, classes) orelse return null;
    if (f.colour != mask_fill or !((fillPattern(stream, e.off, classes) orelse return null) > 1)) return null;
    const o = fillOutline(stream, e, k, q) orelse return null;
    return if (o.len == 5) o[0..4] else null;
}

/// The closed outline of a white wall component whose fill is a bitmap pattern (3 to 71) and
/// that `wallPatternSolid` does not take, or null: a td5 of other than 4 corners, or a closed
/// td21 of corners and radius vertices, each arc kept as the bulge of the vertex it starts at.
/// Vectorworks writes such a component as a solid HATCH of colour 255: a 5-corner polygon on one
/// plan, and on another two quarter rings whose HATCH boundaries hold the arcs as arc edges.
pub fn wallPatternHatch(stream: []const u8, e: Edge, k: f64, classes: *const std.AutoHashMap(u16, usize), q: []Pt) ?[]Pt {
    if (e.td != 5 and e.td != 21) return null;
    const f = nodeFill(stream, e, classes) orelse return null;
    if (f.colour != mask_fill or !bitmapPattern(stream, e.off, classes)) return null;
    if (e.td == 5) {
        const o = fillOutline(stream, e, k, q) orelse return null;
        return if (o.len == 5) null else o;
    }
    if (e.size < 144 or (e.size - 144) % 36 != 0 or e.off + e.size > stream.len) return null;
    const n = (e.size - 144) / 36;
    if (n < 3 or n + 1 > q.len or !polylineClosed(stream, e.off, n)) return null;
    for (0..n) |i| {
        const t = vertexByte(stream, e.off, i, 17);
        if (t != vt_corner and t != vt_radius) return null;
        const base = e.off + 144 + 36 * i;
        q[i] = .{ .x = coord(stream, base + 8) * k, .y = coord(stream, base) * k };
    }
    const m = polylineArcs(stream, e.off, n, k, q[0..n]) orelse return null;
    if (m + 1 > q.len) return null;
    q[m] = .{ .x = q[0].x, .y = q[0].y };
    return q[0 .. m + 1];
}

/// The fill entity of a wall component, a td5 or td21 that `wallOutline` marks or whose line
/// style is 0. Its outline is never drawn.
pub const WallPiece = union(enum) {
    /// A `WIPEOUT` of a white component with fill pattern 1 (`wallMask`).
    mask: []Pt,
    /// A `SOLID` of colour 255 of a white component with a fill pattern (`wallPatternSolid`).
    solid: *const [4]Pt,
    /// A white `HATCH` of a component with a bitmap pattern (`wallPatternHatch`).
    hatch: []Pt,
    /// No entity: the outline itself, an export without fills, or a fill none of the three take.
    none,
};

/// The `WallPiece` of node `e` in a wall, or null when it is no wall component. `q` holds the
/// points of the piece.
pub fn wallComponent(stream: []const u8, e: Edge, k: f64, classes: *const std.AutoHashMap(u16, usize), q: []Pt, fills: bool) ?WallPiece {
    if ((e.td != 5 and e.td != 21) or !(wallOutline(stream, e) or main.unstroked(stream, e, classes))) return null;
    if (!fills or wallOutline(stream, e)) return .none;
    if (wallMask(stream, e, k, classes, q)) |m| return .{ .mask = m };
    if (wallPatternSolid(stream, e, k, classes, q)) |c| return .{ .solid = c };
    if (wallPatternHatch(stream, e, k, classes, q)) |h| return .{ .hatch = h };
    return .none;
}

/// Whether a line directly in a wall has line weight 0, which Vectorworks does not draw.
/// resource.wall_style.named holds 10 such lines, 4 of them with weight 0, and its reference
/// writes the other 6.
pub fn wallWeightless(stream: []const u8, e: Edge, classes: *const std.AutoHashMap(u16, usize)) bool {
    return e.td == 2 and rawLineweight(stream, e, classes) == 0;
}

/// The clip of a closed td21 wall component whose vertices are corners and radius vertices.
/// Each arc becomes chords of `wall_arc_step`. The building.wall.curved reference masks
/// each 90 degree arc of its component with 8 chords.
pub fn wallArcOutline(stream: []const u8, e: Edge, k: f64, q: []Pt) ?[]Pt {
    if (e.td != 21 or e.size < 144 or (e.size - 144) % 36 != 0 or e.off + e.size > stream.len) return null;
    var v: [64]Pt = undefined;
    const n = (e.size - 144) / 36;
    if (n < 3 or n > v.len or !polylineClosed(stream, e.off, n)) return null;
    for (0..n) |i| {
        const t = vertexByte(stream, e.off, i, 17);
        if (t != vt_corner and t != vt_radius) return null;
        const base = e.off + 144 + 36 * i;
        v[i] = .{ .x = coord(stream, base + 8) * k, .y = coord(stream, base) * k };
    }
    const m = polylineArcs(stream, e.off, n, k, v[0..n]) orelse return null;
    var o: usize = 0;
    for (v[0..m], 0..) |p, i| {
        if (o + 1 >= q.len) return null;
        q[o] = .{ .x = p.x, .y = p.y };
        o += 1;
        if (p.bulge == 0) continue;
        const nx = v[(i + 1) % m];
        const a = bulgeArc(p, nx) orelse continue;
        const sweep = 4 * std.math.atan(p.bulge);
        const chords: usize = @intFromFloat(@max(1, @ceil(@abs(sweep) / wall_arc_step - 1e-9)));
        if (o + chords >= q.len) return null;
        const a0 = std.math.atan2(p.y - a.cy, p.x - a.cx);
        for (1..chords) |j| {
            const t = a0 + sweep * @as(f64, @floatFromInt(j)) / @as(f64, @floatFromInt(chords));
            q[o] = .{ .x = a.cx + a.r * @cos(t), .y = a.cy + a.r * @sin(t) };
            o += 1;
        }
    }
    q[o] = q[0];
    return q[0 .. o + 1];
}

const wall_arc_step = std.math.pi / 16.0;

/// Of a qualifying wall's four cached groups, the reference places the polygon
/// product and the wrapper around the nested line group. The raw line cache and the
/// 3D cache remain implementation detail.
pub fn isWallGroupProduct(tree: *const Tree, group_off: usize) bool {
    const gi = tree.by_off.get(group_off) orelse return false;
    var children = tree.children(gi);
    while (children.next_()) |ci| {
        if (tree.td[ci] == 5 or tree.td[ci] == 11) return true;
    }
    return false;
}

/// True when node `off` lies on a working plane of the plane table: +53 is 0x80 and +50 is
/// its index. The ix.planar.76a55dfa0e99 reference writes such a td5 at z 0 on a design
/// layer at 1250.5.
pub fn onWorkingPlane(stream: []const u8, off: usize) bool {
    return off + 54 <= stream.len and stream[off + 53] == 0x80;
}

/// Whether td5 polygon `off` directly in a roof (td71) repeats the box of an earlier td3
/// sibling, corner for corner in any order. building.roof_face.single and spatial.floor.legacy
/// each hold a td3 box and a td5 polygon with the same 4 corners in a td71. The reference
/// writes one POLYLINE there, in the corner order of the box.
pub fn roofBoxRepeat(stream: []const u8, tree: *const Tree, off: usize, td: u8) bool {
    if (td != 5 or off + 144 + 4 * 16 > stream.len) return false;
    if (std.mem.readInt(u32, stream[off..][0..4], .little) != 144 + 4 * 16) return false;
    const i = tree.by_off.get(off) orelse return false;
    const ri = tree.parent[i];
    if (ri == Tree.no_node or tree.td[ri] != 71) return false;
    var sib = tree.children(ri);
    while (sib.next_()) |si| {
        if (si == i) return false;
        const b_off = tree.off[si];
        if (tree.td[si] != 3 or std.mem.readInt(u32, stream[b_off..][0..4], .little) != 188) continue;
        var q: [4]Pt = undefined;
        if (!boxCorners(stream, b_off, 1, &q)) continue;
        var hit: usize = 0;
        for (0..4) |v| {
            const y = coord(stream, off + 144 + 16 * v);
            const x = coord(stream, off + 152 + 16 * v);
            for (q) |c| {
                if (@abs(c.x - x) <= 1e-6 * @max(1, @abs(x)) and @abs(c.y - y) <= 1e-6 * @max(1, @abs(y))) {
                    hit += 1;
                    break;
                }
            }
        }
        if (hit == 4) return true;
    }
    return false;
}

/// Whether the layer walk skips a line, polygon or polyline that sits directly under a wall
/// with group products. It skips the node when a product group holds a node of the same
/// type with the same geometry, when an earlier direct child of the wall that draws (not a
/// `wallOutline`) has that geometry, or when the node is a line whose ends lie on the wall's
/// centreline. A wall can store each component twice, as an outline that draws nothing and
/// then as its fill; the fill is the one Vectorworks writes.
/// In one document, 14 product walls hold 14 polygons with a product twin and 14 1 mm lines on the
/// centreline, so every inline node there is skipped. Two component walls of another
/// document keep the component polygons and the lines between components only as direct
/// children. Their products hold the end caps and the two outer lines.
pub fn wallInlineRepeat(stream: []const u8, tree: *const Tree, off: usize, td: u8) bool {
    const i = tree.by_off.get(off) orelse return true;
    const wi = tree.parent[i];
    if (wi == Tree.no_node or tree.td[wi] != 68) return true;
    var groups = tree.children(wi);
    while (groups.next_()) |gi| {
        if (tree.td[gi] != 11 or !isWallGroupProduct(tree, tree.off[gi])) continue;
        var ch = tree.walk(gi);
        while (ch.next_()) |ci| {
            if (tree.td[ci] == td and sameWallGeometry(stream, off, tree.off[ci], td)) return true;
            if (tree.td[ci] != 11) ch.skip();
        }
    }
    var sib = tree.children(wi);
    while (sib.next_()) |si| {
        if (si == i) break;
        if (tree.td[si] == td and !wallOutline(stream, .{ .owner = 0, .off = tree.off[si], .td = td, .size = 0 }) and sameWallGeometry(stream, off, tree.off[si], td)) return true;
    }
    if (td == 2) {
        var axes = tree.children(wi);
        while (axes.next_()) |ai| {
            const a_off = tree.off[ai];
            if (tree.td[ai] != 21 or std.mem.readInt(u32, stream[a_off..][0..4], .little) != 144 + 2 * 36) continue;
            if (onSegment(stream, a_off + 144, a_off + 180, off + 104) and onSegment(stream, a_off + 144, a_off + 180, off + 120)) return true;
        }
    }
    return false;
}

/// Lines compare their two (y, x) ends in either order. Polygons and polylines compare
/// their vertex bytes from +144.
fn sameWallGeometry(stream: []const u8, a: usize, b: usize, td: u8) bool {
    if (td == 2) {
        const p = stream[a + 104 .. a + 136];
        const q = stream[b + 104 .. b + 136];
        return std.mem.eql(u8, p, q) or
            (std.mem.eql(u8, p[0..16], q[16..32]) and std.mem.eql(u8, p[16..32], q[0..16]));
    }
    const za = std.mem.readInt(u32, stream[a..][0..4], .little);
    const zb = std.mem.readInt(u32, stream[b..][0..4], .little);
    if (za != zb or za < 144) return false;
    return std.mem.eql(u8, stream[a + 144 .. a + za], stream[b + 144 .. b + zb]);
}

/// Whether the (y, x) point at `p` lies within 1e-3 document units of the line through
/// the (y, x) points at `a` and `b`.
fn onSegment(stream: []const u8, a: usize, b: usize, p: usize) bool {
    const ay = coord(stream, a);
    const ax = coord(stream, a + 8);
    const dy = coord(stream, b) - ay;
    const dx = coord(stream, b + 8) - ax;
    const len = @sqrt(dx * dx + dy * dy);
    if (!(len > 0)) return false;
    const dist = @abs((coord(stream, p + 8) - ax) * dy - (coord(stream, p) - ay) * dx) / len;
    return dist <= 1e-3;
}

test "solidGroup: the types that open a child list and are 3D but not 2D" {
    for (0..256) |i| {
        const td: u8 = @intCast(i);
        const want = switch (td) {
            24, 34, 38, 40, 84 => true,
            else => false,
        };
        try std.testing.expectEqual(want, solidGroup(td));
        // Each one opens a child list.
        if (want) try std.testing.expect(isPrGroup(td));
    }
}

test "graphicOwners: each graphic node counts under its nearest layer or symbol definition" {
    const none = Tree.no_node;
    // 0 layer, 1 line on it, 2 group on the layer, 3 box in the group,
    // 4 definition no instance places, 5 group in it, 6 polygon in that group,
    // 7 a non-graphic container (type 32) at the root, 8 text in it.
    const td = [_]u8{ 31, 2, 11, 3, 16, 11, 5, 32, 10 };
    const parent = [_]u32{ none, 0, 0, 2, none, 4, 5, none, 7 };
    const g = graphicOwners(&td, &parent);
    // The groups (type 11) are graphic too: 2 under the layer, 5 under the definition.
    try std.testing.expectEqual(@as(usize, 3), g.under_layer);
    try std.testing.expectEqual(@as(usize, 2), g.under_symdef);
    try std.testing.expectEqual(@as(usize, 1), g.under_neither);
}

test "graphicOwners: the nearest owner wins through nested containers" {
    const none = Tree.no_node;
    // A layer holding a definition holding a group: the line counts under the definition.
    // A definition holding a layer holding a group: the box counts under the layer.
    const td = [_]u8{ 31, 16, 11, 2, 16, 31, 11, 3 };
    const parent = [_]u32{ none, 0, 1, 2, none, 4, 5, 6 };
    const g = graphicOwners(&td, &parent);
    try std.testing.expectEqual(@as(usize, 2), g.under_layer); // nodes 6, 7
    try std.testing.expectEqual(@as(usize, 2), g.under_symdef); // nodes 2, 3
    try std.testing.expectEqual(@as(usize, 0), g.under_neither);
}

test "graphicOwners: a parent outside the tree or a parent cycle counts under neither" {
    const none = Tree.no_node;
    // 1 points past the end. 2 and 3 point at each other. 4 is its own parent.
    // 5 is a layer that is its own parent, and 6 under it still finds it.
    const td = [_]u8{ 0, 2, 11, 3, 5, 31, 2 };
    const parent = [_]u32{ none, 99, 3, 2, 4, 5, 5 };
    const g = graphicOwners(&td, &parent);
    try std.testing.expectEqual(@as(usize, 1), g.under_layer);
    try std.testing.expectEqual(@as(usize, 0), g.under_symdef);
    try std.testing.expectEqual(@as(usize, 4), g.under_neither);
}

test "graphicOwners: parseTree output classifies a layer and a definition from stream bytes" {
    // Each node is min_node_size bytes with its type at +25. The terminator (type 0)
    // closes the open list.
    const gpa = std.testing.allocator;
    const tds = [_]u8{ 31, 2, 0, 16, 3, 0, 5 };
    var stream = [_]u8{0} ** (min_node_size * tds.len);
    for (tds, 0..) |t, k| {
        std.mem.writeInt(u32, stream[k * min_node_size ..][0..4], min_node_size, .little);
        stream[k * min_node_size + 25] = t;
    }
    var tree = try parseTree(gpa, &stream);
    defer treeDeinit(&tree, gpa);
    try std.testing.expectEqual(tds.len, tree.td.len);
    const g = graphicOwners(tree.td, tree.parent);
    try std.testing.expectEqual(@as(usize, 1), g.under_layer);
    try std.testing.expectEqual(@as(usize, 1), g.under_symdef);
    try std.testing.expectEqual(@as(usize, 1), g.under_neither);
}

/// A stream of `min_node_size` nodes of types `tds`, for the `parseTree` tests.
fn testTypeStream(gpa: Allocator, tds: []const u8) ![]u8 {
    const stream = try gpa.alloc(u8, min_node_size * tds.len);
    @memset(stream, 0);
    for (tds, 0..) |t, k| {
        std.mem.writeInt(u32, stream[k * min_node_size ..][0..4], min_node_size, .little);
        stream[k * min_node_size + 25] = t;
    }
    return stream;
}

test "parseTree: the lists balance when each closes and one terminator closes the root, and a changed type byte breaks it" {
    const gpa = std.testing.allocator;
    // A layer (31) with a box, a definition (16) with a polygon, and the root's terminator.
    const Case = struct { tds: []const u8, open: u32, root: u32, balanced: bool };
    for ([_]Case{
        .{ .tds = &.{ 31, 2, 0, 16, 3, 0, 0 }, .open = 0, .root = 1, .balanced = true },
        // The definition's terminator made a group (11): its list and the definition's stay
        // open, and the root's terminator closes one of them.
        .{ .tds = &.{ 31, 2, 0, 16, 3, 11, 0 }, .open = 1, .root = 0, .balanced = false },
        // The definition's type made a box: its terminator closes the root early.
        .{ .tds = &.{ 31, 2, 0, 2, 3, 0, 0 }, .open = 0, .root = 2, .balanced = false },
        // The stream ends inside the definition.
        .{ .tds = &.{ 31, 2, 0, 16, 3 }, .open = 1, .root = 0, .balanced = false },
    }) |c| {
        const stream = try testTypeStream(gpa, c.tds);
        defer gpa.free(stream);
        var tree = try parseTree(gpa, stream);
        defer treeDeinit(&tree, gpa);
        try std.testing.expectEqual(c.open, tree.open_lists);
        try std.testing.expectEqual(c.root, tree.root_closes);
        try std.testing.expectEqual(c.balanced, tree.balanced());
    }
}

test "parseTree: nesting up to max_depth parses, and one level deeper is refused" {
    const gpa = std.testing.allocator;
    for ([_]usize{ max_depth, max_depth + 1 }) |depth| {
        var tds = std.ArrayList(u8).empty;
        defer tds.deinit(gpa);
        try tds.appendNTimes(gpa, 11, depth);
        try tds.appendNTimes(gpa, 0, depth + 1);
        const stream = try testTypeStream(gpa, tds.items);
        defer gpa.free(stream);
        if (depth > max_depth) {
            try std.testing.expectError(error.NestingTooDeep, parseTree(gpa, stream));
        } else {
            var tree = try parseTree(gpa, stream);
            defer treeDeinit(&tree, gpa);
            try std.testing.expect(tree.balanced());
        }
    }
}
