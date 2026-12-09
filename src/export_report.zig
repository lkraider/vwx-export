// SPDX-License-Identifier: Apache-2.0
//! The `vwx-export/1` rows that `vwx-export dxf` writes on stderr for the complete export.
//!
//! Each line is one JSON object whose first member is `"schema":"vwx-export/1"`. Object rows
//! come first in stream order of their source node, then diagnostic rows in the order the walk
//! met them, then parts rows in order of source offset and scope offset, then one summary row. `vwx-export help` names the command.
//! The summary `parts_rows` gives the number of parts rows. A summary without `parts_rows` comes
//! from a binary before the parts rows.

const std = @import("std");

pub const schema = "vwx-export/1";

/// What the export wrote for an outer 3D owner, or for an unmapped graphic node.
/// - `exact`: decoded geometry, as a `3DSOLID` or a 3D `POLYLINE`. A td40 mesh is one `MESH`
///   with its stored vertices and faces, representation `mesh`. A td111 NURBS curve is one
///   `SPLINE` per piece, representation `spline`. A td113 NURBS surface whose mesh lies on the
///   surface within 1e-9 mm by proof is a polyface mesh, representation `surface_mesh`.
/// - `fallback`: the cached 3D wire of the owner, a faceted solid of a curved body, or polyface
///   meshes of its B-surface faces with the cached wire. A td113 with a sampled mesh, or with a
///   proved bound above 1e-9 mm, is a polyface mesh with `missing_dxf_mapping`. A trim td111
///   of a written td113 has representation `trim_of_surface` and writes no entity.
/// - `omitted`: the walk reached the owner and wrote nothing for it. `reason` and `detail` hold the cause.
/// - `alternate`: the owner is in a component group of a symbol definition. The definition's
///   own children draw the same object.
/// - `unreached`: no walk from a design layer reaches the owner, or no walk reaches a td14
///   image on an exported layer or in an exported container. The DXF holds no entity for
///   it. `detail` is `<place> <offset>: <cause>`, or `<place>: <cause>` when the owner has no
///   place node. `<place>` is the `censusPlace` kind. `<cause>` is a `Complete.Unreached` name,
///   for example `definition 250474773: unplaced_definition`. `placements` is 0.
pub const Status = enum { exact, fallback, omitted, alternate, unreached };

/// The cause of a `fallback` or an `omitted` row.
/// - `missing_decoder`: the decoder declines this kind of body. Curved CSG faces and
///   the sweep, multi-extrude and NURBS types are examples. A td40 mesh with a child type that
///   `mesh.decode` does not know has this reason.
/// - `missing_topology`: the stored body is incomplete or inconsistent.
/// - `missing_placement`: the body's own translation record is absent or unreadable.
/// - `missing_dxf_mapping`: the graphic node wrote no DXF entity: its type has no writer, or the
///   writer does not take this node. `detail` says which. A td9 graphic row has
///   `missing_decoder`, because its point coordinates are not verified.
/// - `resource_limit`: the DXF writer maps the body, and a size limit of the export stops it.
///   A `mesh_budget` diagnostic at the same `source_offset` names the limit.
pub const Reason = enum { missing_decoder, missing_topology, missing_placement, missing_dxf_mapping, resource_limit };

/// `object` is an outer 3D owner. `graphic` is a 2D graphic node that wrote no DXF entity.
pub const Kind = enum { object, graphic };

/// - `recursive_block`: an instance places the definition that holds it, or one in its cycle.
/// - `missing_ref`: an instance names no definition through the reference list.
/// - `nonfinite_transform`: an instance matrix or translation holds NaN or infinity.
/// - `degenerate_transform`: an instance matrix has an axis shorter than 1e-9 of its longest
///   axis. A DXF INSERT with a zero scale is invalid, so the placement is left out.
/// - `unrepresentable_transform`: an instance matrix is sheared. A DXF INSERT holds a rotation,
///   a normal and three scales. The placement is left out.
/// - `invalid_scale`: an instance stores a scale type with a factor at or below 0 or nonfinite.
///   The INSERT uses the stored matrix without the scale.
/// - `malformed_node`: an instance or plug-in node is shorter than its placement fields.
/// - `saturated`: a placement count passes 2^64 - 1.
/// - `view_visibility_undecoded`: one row with source_offset 0 and node_type 0. Rows hold the
///   saved document layer and class state. Saved views and viewport class overrides are not
///   decoded.
/// - `class_visibility_unknown`: one row per td94 class record that `class_visibility.decode`
///   refuses, or whose `i16` at +182 holds 2 (gray). `source_offset` is the record. `detail`
///   names the class, the `class_visibility.reason` code and the value. The rows of the class
///   write `"class_hidden":null`.
/// - `layer_visibility_unknown`: one row per td31 Pascal layer record whose `i16` at +268
///   holds a value other than 0 (visible) and -1 (hidden). `source_offset` is the record,
///   `node_type` is 31, and `reason` is null. `detail` names the layer and the +268 value, and
///   says the layer is treated as visible.
/// - `b_surface_refused`: `bspline.zig` refused one B-surface face of the CSG owner at
///   `source_offset`. `reason` is its category. `detail` names the XT face and the code.
/// - `b_surface_mesh_budget`: one B-surface face of the CSG owner at `source_offset` needs
///   more grid points than its budget to reach the mesh tolerance. `reason` is null. The
///   polyface writer maps the face, and the point budget stops it. `detail` names the XT face, the tolerance, the limit and the budget
///   that set it: `face`, `owner` or `document`. The cached wire draws the face edges.
/// - `mesh_budget`: the td40 mesh at `source_offset` holds more vertices, faces or indices than
///   `mesh.Limits`, or more vertices and indices than the export has left of its document
///   budget. `reason` is null. The object row is omitted with `resource_limit`, and
///   `detail` names the limit. A td111 or td113 over `nurbs_nodes.Limits`, or a trimmed td113
///   whose mesh needs more grid points than its face, owner or document budget, gets the same
///   row. The trims of that td113 get one row each, with the detail of their trim row. A td113
///   meshed on a rectangle grid is written instead at the last grid within its budget: its
///   object row is a `fallback`, and this row's `detail` adds the points written and the
///   sampled deviation they reach.
///   `missing_decoder` and `missing_topology` refusals of `nurbs_nodes` get no `mesh_budget` row.
/// - `insert_cycle`: the written INSERTs place a block inside itself. No DXF is written.
/// - `empty_target`: an instance (td15) or plug-in (td86) at `source_offset` whose target draws
///   nothing in this export. No INSERT is written. `detail` is
///   `target <offset> td<n>: <class> td<a>:<count> ...`. `<class>` is one of these:
///   - `unsupported_graphic`: graphic nodes below the target, none of which wrote a DXF entity.
///     The counts are theirs. `reason` is `missing_dxf_mapping`.
///   - `alternate_only`: every graphic node below the target is in a component group. The
///     counts are theirs. `reason` is null.
///   - `records_only`: no graphic node is below the target. No counts follow. `reason` is
///     null.
///   The scan enters the targets of nested instances and plug-ins.
/// - `unsupported_graphic`: one row per graphic node below an `empty_target` target with no DXF
///   writer. `reason` is `missing_decoder` for td9 and `missing_dxf_mapping` for the others.
///   `detail` is the text of an omitted graphic row.
/// - `declined_2d`: a mapped 2D node at `source_offset` that the writer declined. `detail` is
///   the cause: `text_outside_group`, `stale_dimension_text`, `zero_length`, `wall_axis`,
///   `wall_plan`, `unstroked`, `outside_header_box`, `point_size`, `point_nonfinite`,
///   `not_written`, `dimension_leader` or `dimension_arc`. `reason` is `missing_topology` for
///   `outside_header_box`, `point_size`, `point_nonfinite` and `not_written`, and null for the others.
///   The summary `declined_2d` counts these rows. `declined_text` counts the
///   `text_outside_group` and `stale_dimension_text` rows.
/// - `spline_solid_declined`: the spline writer declined the td24 extrude at `source_offset`,
///   and the export wrote its faceted solid. The object row stays `exact`. `reason` is null.
///   `detail` is the decline cause, such as `cubic_vertex`.
/// - `approximated_2d`: the 2D node at `source_offset` wrote its entities in a reduced form. One
///   row per node, whatever the number of scopes that write it. `reason` is null. `detail`:
///   - `curve_as_corners`: a polyline (td21) with a bezier or cubic vertex wrote no SPLINE in its
///     first scope. No spline form takes its vertices, so each vertex is drawn as a corner.
/// - `vw2008_unread`: one row per node type of a Vectorworks 2008 document whose records are
///   not read. `node_type` is the document's own type and `source_offset` the first such
///   record in the decoded stream. `reason` is `missing_dxf_mapping`. `detail` gives the count,
///   and for a type that opens a child list, says that what the lists hold is not read either.
pub const Code = enum {
    recursive_block,
    missing_ref,
    nonfinite_transform,
    degenerate_transform,
    unrepresentable_transform,
    invalid_scale,
    malformed_node,
    saturated,
    view_visibility_undecoded,
    class_visibility_unknown,
    layer_visibility_unknown,
    insert_cycle,
    b_surface_refused,
    b_surface_mesh_budget,
    mesh_budget,
    empty_target,
    unsupported_graphic,
    declined_2d,
    spline_solid_declined,
    vw2008_unread,
    approximated_2d,
};

pub const Row = struct {
    kind: Kind = .object,
    off: usize,
    /// The `u16` at `+0x1a`. 0 is written as null.
    ref: u16 = 0,
    td: u8,
    /// The DXF layer of a model-space row. Null in a block.
    layer: ?[]const u8 = null,
    /// The state the DXF writes. A row is hidden when its design layer is hidden, when its
    /// class or a container class is hidden, or when every INSERT chain that reaches its block
    /// holds a hidden INSERT. The DXF writes the entities of a hidden row on the off layer
    /// `<layer> (hidden)` of their output layer, and a block entity on `0 (hidden)`. The layer
    /// table writes each off layer with a negative colour.
    hidden: bool = false,
    hidden_source: ?HiddenSource = null,
    /// The visibility of the row's own class. Null when the class record is absent or holds a
    /// value other than 0 and -1.
    class_hidden: ?bool = null,
    /// A container above the row in its scope has a hidden class. It is not written.
    class_up: bool = false,
    class: ?[]const u8 = null,
    status: Status,
    reason: ?Reason = null,
    detail: ?[]const u8 = null,
    /// The DXF form of a written row. These values belong to the NURBS nodes, and `xt_faces` to td84 CSG owners.
    /// - `surface_mesh` on a td113: `POLYLINE` polyface meshes of `nurbs_nodes.mesh`. `detail`
    ///   is `td113 <trim kind> <method> <bound> deviation=<d> mm points=<n> triangles=<n>
    ///   dropped=<n>`. The deviation is in mm of the source document, before the DXF unit
    ///   scale. Method `rectangle_grid` meshes the trim rectangle. Its bound `exact` is the
    ///   `bspline.Bound.exact` proof that every surface point in the rectangle lies within the
    ///   deviation of the triangles. Only degree 1x1 non-rational nets get it. Its bound
    ///   `sampled` is the largest difference at 16 interior parameters of each grid cell.
    ///   Points between the samples may deviate more. Method `trim_polygon` triangulates the
    ///   trim loops of an affine patch in (u, v). Its deviation is the sampled chord distance
    ///   of the curved trim pieces, and its bound is `exact` when that distance is 0. The
    ///   deviation measures distance only. The mesh area of a sampled mesh can exceed the
    ///   surface area.
    /// - `xt_faces` on a td84 CSG owner, with `--vw-acis=0`: `3DFACE`s of `sab_mesh.faces`, the
    ///   faces of a body whose curved faces are planes and spheres, or whose B-surface faces the
    ///   B-surface mesher all refuses, within
    ///   `acis_off_face_tol` (0.1 mm). `detail` ends `xt faces as <n> 3DFACE`. The row has no
    ///   `b_surface faces` note and no `deviation`.
    /// - `spline` on a td111: one `SPLINE` per piece with the stored degree, knots, weights
    ///   and control points, in the units of the DXF.
    /// - `trim_of_surface` on a td111: the td111 holds (u, v) parameters of the td113 named in
    ///   `detail`. It is no world curve, so the export writes no entity for it. The boundary of
    ///   the polyface meshes of that td113 stands in for the trim. `detail` is `trim of td113
    ///   <offset>: ` and the detail of the td113 row, so the trim carries the bound and deviation
    ///   of its surface mesh. The summary counts the trim as a `fallback` row. A trim whose td113
    ///   is omitted is omitted with the td113 reason and the detail `trim of td113 <offset>:
    ///   target omitted. <td113 detail>`. A trim whose td113 is in another container, block,
    ///   layer or hidden state is omitted with `missing_topology`.
    representation: ?[]const u8 = null,
    /// The block that holds the row's entities, or null for model space.
    block: ?usize = null,
    /// Model-space placements of the row's entities. `finish` fills it.
    placements: u64 = 0,
    saturated: bool = false,
    /// The `deviation=` of a written td113 `surface_mesh` row and of its `trim_of_surface` rows,
    /// in mm of the source document in the definition frame. A td84 row with meshed B-surface
    /// faces has the `deviation` of its `b_surface faces` note. The note keeps the `exact` or
    /// `sampled` kind of that value. `writeRow` writes `world` for a row that has it.
    deviation: ?f64 = null,
    /// The model-space occurrences of the row's entities. `finish` fills it for a row with a
    /// `deviation`. Null when no INSERT chain from model space places the row's block.
    world: ?World = null,
    /// The largest distance in mm of the source document, in the definition frame, between a
    /// mesh vertex and its DXF text. Each coordinate is written with `polyface_decimals`
    /// decimals in DXF units, so this is the square root of 3 times half a unit of the last
    /// decimal, divided by the unit factor.
    rounding: ?f64 = null,
};

/// The linear maps from the definition frame to model space over every model-space occurrence
/// of a row. A model-space row has one occurrence with the identity map.
/// - `deviation_mm` is the row's `deviation` times `scale_max`. A linear map stretches no
///   distance by more than its largest singular value, so each occurrence deviates from its
///   surface by at most `deviation_mm` mm of the source document. The bound kind in the
///   detail still applies. A `sampled` deviation stays a sampled value.
/// - `scale_min` and `scale_max` are the smallest and largest singular values. With `bound`
///   `composite` they are the values of the composed matrices of the INSERT chains. With
///   `bound` `product` the block has more than `occurrence_cap` distinct composed matrices.
///   `scale_max` is then the largest product of the per-INSERT largest singular values along
///   a chain, and `scale_min` the smallest product of the smallest ones. They bound the
///   composed values from above and below.
/// - `mirrored` counts the occurrences whose composed determinant is negative. Such an
///   occurrence reverses the order of the polyface vertices against the surface normal. The
///   shape is unchanged.
/// - `nonuniform` counts the occurrences whose composed singular values differ by more than
///   1e-9 of the largest. Such an occurrence changes the shape. It is null with `bound`
///   `product`.
/// - `classes` groups the occurrences by determinant sign and by singular values within 1e-9
///   of the first member of the class. Each class carries its own `deviation_mm`. It is null
///   with `bound` `product` and past `class_cap` classes.
/// - `rounding_mm` is the row's `rounding` times `scale_max`.
pub const World = struct {
    scale_min: f64,
    scale_max: f64,
    bound: ScaleBound,
    mirrored: u64,
    nonuniform: ?u64,
    classes: ?[]const Occurrence = null,
};

/// Occurrences of one block that share the determinant sign and the singular values.
pub const Occurrence = struct {
    count: u64,
    mirrored: bool,
    scale_min: f64,
    scale_max: f64,
};

/// The most occurrence classes that `World.classes` lists.
pub const class_cap = 64;

pub const ScaleBound = enum { composite, product };

/// The decimals of the DXF coordinates that `writePolyface` and `nurbs_nodes.writeSplineBody`
/// write. The summary reports them with the rounding in mm of the source document.
pub const polyface_decimals = 6;
pub const spline_decimals = 9;

/// The most distinct composed matrices that `worldOccurrences` keeps per block.
pub const occurrence_cap = 1024;

/// `layer_class` is a row that both causes hide, or a row in a block whose INSERT chains are
/// hidden by layers on some chains and by classes on the others.
pub const HiddenSource = enum { layer, class, layer_class };

pub const Diag = struct {
    code: Code,
    off: usize,
    td: u8,
    /// `missing_placement` for a placement that the export leaves out.
    reason: ?Reason = null,
    detail: ?[]const u8 = null,
};

/// The scope root of a `Parts` row. `design_layer` is a td31 in model space. `definition` is
/// a td16 block. `plugin` is a td86 block. `group` is the block of a td11 group or a td63
/// dimension on a design layer, which src/complete_export.zig `Complete.groupBlock` and
/// `Complete.dimensionBlock` select. `sheet_layer` is a td31 in paper space.
pub const ScopeKind = enum { design_layer, definition, plugin, group, sheet_layer };

/// The entities that the complete export writes for one graphic source node in one scope. Each
/// of them carries `VWX_SOURCE` xdata with this source offset and scope offset. Their parts are
/// 0 to `count` - 1. src/complete_export.zig `Complete.emit` adds the row, so a graphic node that the walk
/// reaches and writes nothing for has `count` 0. A container node and a metadata node have no
/// row.
pub const Parts = struct {
    off: usize,
    td: u8,
    scope: usize,
    scope_kind: ScopeKind,
    count: usize,
};

/// Counts of the walk that the summary row holds beside the row totals.
pub const Counts = struct {
    /// Entities written in model space and in blocks, INSERTs included.
    entities: usize = 0,
    inserts: usize = 0,
    blocks: usize = 0,
    /// 2D leaves, instances and plug-ins in a scope that draws 2D and 3D, or in a component group.
    alternate_2d: usize = 0,
    /// Nodes that are not graphic objects.
    metadata: usize = 0,
    /// Mapped 2D nodes that a writer declined, `declined_text` included. Each has a `declined_2d`
    /// diagnostic.
    declined_2d: usize = 0,
    /// Text nodes outside a chain of groups on a design layer. They are label definitions.
    declined_text: usize = 0,
    /// Instances and plug-ins whose target draws nothing. Each has an `empty_target` diagnostic.
    empty_targets: usize = 0,
    /// Wall children that repeat the wall's group products.
    wall_repeats: usize = 0,
    /// B-surface faces written as polyface meshes.
    surface_faces: usize = 0,
    /// td40 meshes written as one MESH each, with their stored vertices and faces.
    mesh_owners: usize = 0,
    /// td41 faces of the `mesh_owners` meshes.
    mesh_faces: usize = 0,
    /// Model-space placements of the `mesh_owners` meshes, summed over their rows.
    mesh_placements: usize = 0,
    /// Parts rows written before the summary. A run that emits no graphic node writes 0.
    parts_rows: usize = 0,
    /// Records and lists of a Vectorworks 2008 document that are not read, summed over the
    /// `vw2008_unread` rows.
    vw2008_unread: usize = 0,
};

/// `unit_factor` is the DXF units per mm of the source document. `writeSummary` writes the
/// `precision` object from it: the decimals of the polyface and SPLINE coordinates and half a
/// unit of their last decimal in mm of the source document.
pub const Summary = struct {
    counts: Counts,
    input_sha256: [32]u8,
    stream_sha256: [32]u8,
    unit_factor: f64 = 1,
};

/// Write `s` as a JSON string. Bytes above 0x7e are written as `\u00XX`, so the row stays
/// valid UTF-8 for any name bytes.
pub fn writeString(w: *std.Io.Writer, s: []const u8) !void {
    try w.writeByte('"');
    for (s) |c| switch (c) {
        '"' => try w.writeAll("\\\""),
        '\\' => try w.writeAll("\\\\"),
        '\n' => try w.writeAll("\\n"),
        '\r' => try w.writeAll("\\r"),
        '\t' => try w.writeAll("\\t"),
        0...8, 11, 12, 14...0x1f, 0x7f...0xff => try w.print("\\u{x:0>4}", .{c}),
        else => try w.writeByte(c),
    };
    try w.writeByte('"');
}

fn writeOpt(w: *std.Io.Writer, s: ?[]const u8) !void {
    if (s) |v| try writeString(w, v) else try w.writeAll("null");
}

pub fn writeRow(w: *std.Io.Writer, r: Row) !void {
    try w.print("{{\"schema\":\"{s}\",\"kind\":\"{s}\",\"source_offset\":{d},\"source_ref\":", .{ schema, @tagName(r.kind), r.off });
    if (r.ref == 0) try w.writeAll("null") else try w.print("{d}", .{r.ref});
    try w.print(",\"node_type\":{d},\"layer\":", .{r.td});
    try writeOpt(w, r.layer);
    try w.writeAll(",\"class\":");
    try writeOpt(w, r.class);
    try w.print(",\"hidden\":{},\"hidden_source\":", .{r.hidden});
    try writeOpt(w, if (r.hidden_source) |x| @tagName(x) else null);
    try w.writeAll(",\"class_hidden\":");
    if (r.class_hidden) |x| try w.print("{}", .{x}) else try w.writeAll("null");
    try w.print(",\"status\":\"{s}\",\"reason\":", .{@tagName(r.status)});
    try writeOpt(w, if (r.reason) |x| @tagName(x) else null);
    try w.writeAll(",\"detail\":");
    try writeOpt(w, r.detail);
    try w.writeAll(",\"representation\":");
    try writeOpt(w, r.representation);
    try w.writeAll(",\"placements\":");
    if (r.saturated) try w.writeAll("null") else try w.print("{d}", .{r.placements});
    if (r.deviation) |dv| {
        try w.writeAll(",\"world\":");
        if (r.world) |o| {
            try w.print("{{\"deviation_mm\":{e},\"scale_min\":{e},\"scale_max\":{e},\"bound\":\"{s}\",\"mirrored\":", .{ dv * o.scale_max, o.scale_min, o.scale_max, @tagName(o.bound) });
            if (r.saturated) try w.writeAll("null") else try w.print("{d}", .{o.mirrored});
            try w.writeAll(",\"nonuniform\":");
            if (r.saturated or o.nonuniform == null) try w.writeAll("null") else try w.print("{d}", .{o.nonuniform.?});
            try w.writeAll(",\"rounding_mm\":");
            if (r.rounding) |x| try w.print("{e}", .{x * o.scale_max}) else try w.writeAll("null");
            try w.writeAll(",\"classes\":");
            if (r.saturated or o.classes == null) try w.writeAll("null") else {
                try w.writeByte('[');
                for (o.classes.?, 0..) |c, i| {
                    if (i != 0) try w.writeByte(',');
                    try w.print("{{\"count\":{d},\"mirrored\":{},\"scale_min\":{e},\"scale_max\":{e},\"deviation_mm\":{e}}}", .{ c.count, c.mirrored, c.scale_min, c.scale_max, dv * c.scale_max });
                }
                try w.writeByte(']');
            }
            try w.writeAll("}");
        } else try w.writeAll("null");
    }
    try w.writeAll("}\n");
}

pub fn writeDiag(w: *std.Io.Writer, d: Diag) !void {
    try w.print("{{\"schema\":\"{s}\",\"kind\":\"diagnostic\",\"code\":\"{s}\",\"source_offset\":{d},\"node_type\":{d},\"reason\":", .{ schema, @tagName(d.code), d.off, d.td });
    try writeOpt(w, if (d.reason) |x| @tagName(x) else null);
    try w.writeAll(",\"detail\":");
    try writeOpt(w, d.detail);
    try w.writeAll("}\n");
}

pub fn writeParts(w: *std.Io.Writer, p: Parts) !void {
    try w.print("{{\"schema\":\"{s}\",\"kind\":\"parts\",\"source_offset\":{d},\"node_type\":{d},\"emitted_part_count\":{d},\"emitted_scope\":{d},\"emitted_scope_kind\":\"{s}\"}}\n", .{ schema, p.off, p.td, p.count, p.scope, @tagName(p.scope_kind) });
}

/// The summary row. `rows` holds the row of every outer 3D owner and every unmapped graphic node.
/// The `fallback`, `omitted` and `unreached` rows are written as lines. `diags` holds every diagnostic.
pub fn writeSummary(w: *std.Io.Writer, rows: []const Row, diags: []const Diag, s: Summary) !void {
    var by_status = [_]usize{0} ** @typeInfo(Status).@"enum".fields.len;
    var by_td = [_][@typeInfo(Status).@"enum".fields.len]usize{[_]usize{0} ** @typeInfo(Status).@"enum".fields.len} ** 256;
    var graphic: usize = 0;
    for (rows) |r| {
        if (r.kind == .graphic) {
            graphic += 1;
            continue;
        }
        by_status[@intFromEnum(r.status)] += 1;
        by_td[r.td][@intFromEnum(r.status)] += 1;
    }
    try w.print("{{\"schema\":\"{s}\",\"kind\":\"summary\"", .{schema});
    inline for (@typeInfo(Status).@"enum".fields) |f| try w.print(",\"{s}\":{d}", .{ f.name, by_status[f.value] });
    var owners: usize = 0;
    for (by_status) |n| owners += n;
    try w.print(",\"owners\":{d},\"graphic_unmapped\":{d}", .{ owners, graphic });
    inline for (@typeInfo(Counts).@"struct".fields) |f| try w.print(",\"{s}\":{d}", .{ f.name, @field(s.counts, f.name) });
    try w.writeAll(",\"by_node_type\":{");
    var first = true;
    for (by_td, 0..) |st, td| {
        var n: usize = 0;
        for (st) |x| n += x;
        if (n == 0) continue;
        if (!first) try w.writeByte(',');
        first = false;
        try w.print("\"{d}\":{{\"owners\":{d}", .{ td, n });
        inline for (@typeInfo(Status).@"enum".fields) |f| try w.print(",\"{s}\":{d}", .{ f.name, st[f.value] });
        try w.writeByte('}');
    }
    try w.writeAll("},\"diagnostics\":{");
    inline for (@typeInfo(Code).@"enum".fields, 0..) |f, i| {
        var n: usize = 0;
        for (diags) |d| {
            if (@intFromEnum(d.code) == f.value) n += 1;
        }
        if (i != 0) try w.writeByte(',');
        try w.print("\"{s}\":{d}", .{ f.name, n });
    }
    const half = 0.5 / s.unit_factor;
    try w.print("}},\"precision\":{{\"polyface_decimals\":{d},\"polyface_rounding_mm\":{e},\"spline_decimals\":{d},\"spline_rounding_mm\":{e}}}", .{
        polyface_decimals, half * std.math.pow(f64, 10, -@as(f64, polyface_decimals)), spline_decimals, half * std.math.pow(f64, 10, -@as(f64, spline_decimals)),
    });
    try w.print(",\"input_sha256\":\"{x}\",\"stream_sha256\":\"{x}\"}}\n", .{ s.input_sha256, s.stream_sha256 });
}

test "writeString: quotes, backslashes, control bytes and bytes above 0x7e are escaped" {
    var out: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer out.deinit();
    try writeString(&out.writer, "a\"b\\c\nd\x01e\xf6");
    try std.testing.expectEqualStrings("\"a\\\"b\\\\c\\nd\\u0001e\\u00f6\"", out.written());
}

test "writeRow, writeDiag and writeSummary: every line parses, and the summary counts rows by status and node type" {
    const a = std.testing.allocator;
    var out: std.Io.Writer.Allocating = .init(a);
    defer out.deinit();
    const rows = [_]Row{
        .{ .off = 10, .ref = 3, .td = 84, .layer = "L", .class = "C", .status = .exact, .representation = "solid", .placements = 1 },
        .{ .off = 20, .td = 34, .status = .omitted, .reason = .missing_decoder, .detail = "td34", .block = 0, .placements = 4 },
        .{ .off = 30, .td = 84, .status = .unreached },
        .{ .kind = .graphic, .off = 40, .td = 9, .status = .omitted, .reason = .missing_dxf_mapping, .saturated = true },
    };
    for (rows) |r| try writeRow(&out.writer, r);
    const diags = [_]Diag{.{ .code = .missing_ref, .off = 50, .td = 15, .detail = "unresolved" }};
    for (diags) |d| try writeDiag(&out.writer, d);
    try writeSummary(&out.writer, &rows, &diags, .{ .counts = .{ .entities = 7 }, .input_sha256 = @splat(0xab), .stream_sha256 = @splat(1) });
    var lines = std.mem.splitScalar(u8, out.written(), '\n');
    var n: usize = 0;
    var last: ?std.json.Parsed(std.json.Value) = null;
    defer if (last) |*p| p.deinit();
    while (lines.next()) |l| {
        if (l.len == 0) continue;
        try std.testing.expect(std.mem.startsWith(u8, l, "{\"schema\":\"vwx-export/1\""));
        if (last) |*p| p.deinit();
        last = try std.json.parseFromSlice(std.json.Value, a, l, .{});
        n += 1;
    }
    try std.testing.expectEqual(@as(usize, 6), n);
    const s = last.?.value.object;
    try std.testing.expectEqualStrings("summary", s.get("kind").?.string);
    try std.testing.expectEqual(@as(i64, 3), s.get("owners").?.integer);
    try std.testing.expectEqual(@as(i64, 1), s.get("exact").?.integer);
    try std.testing.expectEqual(@as(i64, 1), s.get("graphic_unmapped").?.integer);
    try std.testing.expectEqual(@as(i64, 7), s.get("entities").?.integer);
    try std.testing.expectEqual(@as(i64, 0), s.get("parts_rows").?.integer);
    const t84 = s.get("by_node_type").?.object.get("84").?.object;
    try std.testing.expectEqual(@as(i64, 2), t84.get("owners").?.integer);
    try std.testing.expectEqual(@as(i64, 1), t84.get("unreached").?.integer);
    try std.testing.expectEqual(@as(i64, 1), s.get("diagnostics").?.object.get("missing_ref").?.integer);
    try std.testing.expectEqual(@as(usize, 64), s.get("input_sha256").?.string.len);
}

test "writeRow: a row with a deviation writes its world occurrences" {
    var out: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer out.deinit();
    const w = World{ .scale_min = 0.5, .scale_max = 3, .bound = .composite, .mirrored = 1, .nonuniform = 2, .classes = &.{
        .{ .count = 1, .mirrored = false, .scale_min = 0.5, .scale_max = 1 },
        .{ .count = 1, .mirrored = true, .scale_min = 0.5, .scale_max = 3 },
    } };
    try writeRow(&out.writer, .{ .off = 1, .td = 113, .status = .fallback, .block = 0, .placements = 2, .deviation = 0.25, .rounding = 0.5, .world = w });
    try writeRow(&out.writer, .{ .off = 2, .td = 113, .status = .fallback, .block = 1, .deviation = 0.25 });
    try writeRow(&out.writer, .{ .off = 3, .td = 113, .status = .fallback, .block = 0, .saturated = true, .deviation = 0.25, .world = w });
    try writeRow(&out.writer, .{ .off = 4, .td = 84, .status = .fallback });
    try std.testing.expectEqualStrings(
        \\{"schema":"vwx-export/1","kind":"object","source_offset":1,"source_ref":null,"node_type":113,"layer":null,"class":null,"hidden":false,"hidden_source":null,"class_hidden":null,"status":"fallback","reason":null,"detail":null,"representation":null,"placements":2,"world":{"deviation_mm":7.5e-1,"scale_min":5e-1,"scale_max":3e0,"bound":"composite","mirrored":1,"nonuniform":2,"rounding_mm":1.5e0,"classes":[{"count":1,"mirrored":false,"scale_min":5e-1,"scale_max":1e0,"deviation_mm":2.5e-1},{"count":1,"mirrored":true,"scale_min":5e-1,"scale_max":3e0,"deviation_mm":7.5e-1}]}}
        \\{"schema":"vwx-export/1","kind":"object","source_offset":2,"source_ref":null,"node_type":113,"layer":null,"class":null,"hidden":false,"hidden_source":null,"class_hidden":null,"status":"fallback","reason":null,"detail":null,"representation":null,"placements":0,"world":null}
        \\{"schema":"vwx-export/1","kind":"object","source_offset":3,"source_ref":null,"node_type":113,"layer":null,"class":null,"hidden":false,"hidden_source":null,"class_hidden":null,"status":"fallback","reason":null,"detail":null,"representation":null,"placements":null,"world":{"deviation_mm":7.5e-1,"scale_min":5e-1,"scale_max":3e0,"bound":"composite","mirrored":null,"nonuniform":null,"rounding_mm":null,"classes":null}}
        \\{"schema":"vwx-export/1","kind":"object","source_offset":4,"source_ref":null,"node_type":84,"layer":null,"class":null,"hidden":false,"hidden_source":null,"class_hidden":null,"status":"fallback","reason":null,"detail":null,"representation":null,"placements":0}
        \\
    , out.written());
}

test "writeParts: one line with the part count and the scope of a source node" {
    var out: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer out.deinit();
    try writeParts(&out.writer, .{ .off = 700, .td = 84, .scope = 300, .scope_kind = .definition, .count = 19 });
    try std.testing.expectEqualStrings(
        \\{"schema":"vwx-export/1","kind":"parts","source_offset":700,"node_type":84,"emitted_part_count":19,"emitted_scope":300,"emitted_scope_kind":"definition"}
        \\
    , out.written());
}

test "writeSummary: the precision object gives the decimals and their rounding in source mm" {
    var out: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer out.deinit();
    // A meter document writes 0.001 DXF units per mm. Half of 1e-6 m is 5e-4 mm.
    try writeSummary(&out.writer, &.{}, &.{}, .{ .counts = .{}, .input_sha256 = @splat(0), .stream_sha256 = @splat(0), .unit_factor = 0.001 });
    const p = try std.json.parseFromSlice(std.json.Value, std.testing.allocator, out.written(), .{});
    defer p.deinit();
    const pr = p.value.object.get("precision").?.object;
    try std.testing.expectEqual(@as(i64, 6), pr.get("polyface_decimals").?.integer);
    try std.testing.expectEqual(@as(i64, 9), pr.get("spline_decimals").?.integer);
    try std.testing.expectApproxEqRel(@as(f64, 5e-4), pr.get("polyface_rounding_mm").?.float, 1e-12);
    try std.testing.expectApproxEqRel(@as(f64, 5e-7), pr.get("spline_rounding_mm").?.float, 1e-12);
}

test "Code: every diagnostic code is in the diag_codes list of tests/m3d-complete-export/check.zig" {
    // check.zig fails a summary whose diagnostics object holds a code it does not list, so a new
    // code must be added there too. The test reads check.zig from the repository root, where
    // `zig build test` runs; a run from elsewhere that cannot read it skips.
    const a = std.testing.allocator;
    const text = std.Io.Dir.cwd().readFileAlloc(std.testing.io, "tests/m3d-complete-export/check.zig", a, .unlimited) catch return error.SkipZigTest;
    defer a.free(text);
    const start = std.mem.indexOf(u8, text, "const diag_codes = [_][]const u8{") orelse return error.TestUnexpectedResult;
    const end = std.mem.indexOfScalarPos(u8, text, start, '}') orelse return error.TestUnexpectedResult;
    const list = text[start..end];
    inline for (@typeInfo(Code).@"enum".fields) |f| {
        if (std.mem.indexOf(u8, list, "\"" ++ f.name ++ "\"") == null) {
            std.debug.print("check.zig diag_codes lacks \"{s}\"\n", .{f.name});
            return error.TestUnexpectedResult;
        }
    }
}

