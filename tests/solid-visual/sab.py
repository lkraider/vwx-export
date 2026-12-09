"""Write synthetic SAB bodies and DXF files for tests/solid-visual/test_render.py.

A body is a closed polyhedron: a vertex list and faces as vertex index loops, counter-clockwise
seen from outside. Two encodings are written:

  plane    plane-surface faces and straight-curve edges, the records the exporter writes
  spline   spline-surface faces with a bilinear exact_spl_sur net and intcurve-curve edges
           with a degree-1 exact_int_cur, the records the ODA reference holds
"""
import math
import struct

MAGIC = b"ACIS BinaryFile"


def _sub(a, b): return (a[0] - b[0], a[1] - b[1], a[2] - b[2])
def _dot(a, b): return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
def _cross(a, b): return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def _unit(a):
    n = math.sqrt(_dot(a, a))
    return (a[0] / n, a[1] / n, a[2] / n)


class Enc:
    def __init__(self):
        self.b = bytearray()

    def ptr(self, i): self.b += b"\x0c" + struct.pack("<i", i)
    def long(self, i): self.b += b"\x04" + struct.pack("<i", i)
    def enum(self, i): self.b += b"\x15" + struct.pack("<i", i)
    def dbl(self, d): self.b += b"\x06" + struct.pack("<d", d)
    def pos(self, p): self.b += b"\x13" + struct.pack("<3d", *p)
    def vec(self, p): self.b += b"\x16" + struct.pack("<3d", *p)
    def logical(self, v): self.b += b"\x0a" if v else b"\x0b"
    def ident(self, s): self.b += b"\x0d" + bytes([len(s)]) + s.encode()
    def subident(self, s): self.b += b"\x0e" + bytes([len(s)]) + s.encode()
    def string(self, s): self.b += b"\x07" + bytes([len(s)]) + s.encode()
    def lstring(self, s): self.b += b"\x12" + struct.pack("<I", len(s)) + s.encode()
    def open(self): self.b += b"\x0f"
    def close(self): self.b += b"\x10"
    def end(self): self.b += b"\x11"

    def head(self, name, sub=None, three=True):
        if sub:
            self.subident(sub)
        self.ident(name)
        self.ptr(-1)
        self.long(-1)
        if three:
            self.ptr(-1)


def body(verts, faces, style="plane", surface_override=None, twist=None, transform=None):
    """Return SAB bytes.

    surface_override: {face index: record name} writes that face's surface as a record of
    that name with a plane-surface layout. twist: a face index whose spline net gets one
    control point moved off its plane. transform: (rows, t, scale) written as a transform
    record in the layout the exporter uses, a single string.
    """
    surface_override = surface_override or {}
    # Record indices.
    idx = {"body": 1}
    n = 2
    if transform is not None:
        idx["xform"] = n; n += 1
    idx["lump"] = n; n += 1
    idx["shell"] = n; n += 1
    face_rec = []
    for f in faces:
        face_rec.append((n, n + 1, n + 2))      # face, loop, surface
        n += 3
    edges = {}
    order = []
    for fi, f in enumerate(faces):
        for k in range(len(f)):
            a, b = f[k], f[(k + 1) % len(f)]
            key = (min(a, b), max(a, b))
            if key not in edges:
                edges[key] = None
                order.append(key)
    coedge_rec = {}
    for fi, f in enumerate(faces):
        for k in range(len(f)):
            coedge_rec[(fi, k)] = n
            n += 1
    edge_rec = {}
    for key in order:
        edge_rec[key] = (n, n + 1)              # edge, curve
        n += 2
    vert_rec = {}
    for vi in range(len(verts)):
        vert_rec[vi] = (n, n + 1)               # vertex, point
        n += 2
    first_coedge_of_edge = {}
    for fi, f in enumerate(faces):
        for k in range(len(f)):
            a, b = f[k], f[(k + 1) % len(f)]
            key = (min(a, b), max(a, b))
            first_coedge_of_edge.setdefault(key, coedge_rec[(fi, k)])
    edge_of_vertex = {}
    for key in order:
        edge_of_vertex.setdefault(key[0], edge_rec[key][0])
        edge_of_vertex.setdefault(key[1], edge_rec[key][0])

    e = Enc()
    e.b += MAGIC + struct.pack("<4i", 21800, 0, 1, 0)
    e.string("synthetic")
    e.string("ACIS 218.00 NT")
    e.string("Thu Jan 01 00:00:00 1970")
    e.dbl(1.0); e.dbl(1e-6); e.dbl(1e-10)
    e.ident("asmheader"); e.ptr(-1); e.long(-1); e.string("208.0.4.7009"); e.end()
    e.head("body"); e.ptr(idx["lump"]); e.ptr(-1); e.ptr(idx.get("xform", -1)); e.end()
    if transform is not None:
        rows, t, s = transform
        vals = [x for r in rows for x in r] + list(t) + [s]
        e.head("transform", three=False)
        e.lstring(" ".join(repr(float(x)) for x in vals) + " no_rotate no_reflect no_shear ")
        e.end()
    e.head("lump"); e.ptr(-1); e.ptr(idx["shell"]); e.ptr(1); e.end()
    e.head("shell"); e.ptr(-1); e.ptr(-1); e.ptr(face_rec[0][0] if faces else -1); e.ptr(-1)
    e.ptr(idx["lump"]); e.end()
    for fi, f in enumerate(faces):
        fr, lr, sr = face_rec[fi]
        e.head("face"); e.ptr(face_rec[fi + 1][0] if fi + 1 < len(faces) else -1); e.ptr(lr)
        e.ptr(idx["shell"]); e.ptr(-1); e.ptr(sr); e.logical(False); e.logical(False); e.end()
        e.head("loop"); e.ptr(-1); e.ptr(coedge_rec[(fi, 0)]); e.ptr(fr); e.end()
        pts = [verts[i] for i in f]
        nrm = (0.0, 0.0, 0.0)
        for k in range(len(pts)):
            p, q = pts[k], pts[(k + 1) % len(pts)]
            nrm = (nrm[0] + (p[1] - q[1]) * (p[2] + q[2]), nrm[1] + (p[2] - q[2]) * (p[0] + q[0]),
                   nrm[2] + (p[0] - q[0]) * (p[1] + q[1]))
        nrm = _unit(nrm)
        udir = _unit(_sub(pts[1], pts[0]))
        if style == "spline" and fi not in surface_override:
            vdir = _cross(nrm, udir)
            us = [_dot(_sub(p, pts[0]), udir) for p in pts]
            vs = [_dot(_sub(p, pts[0]), vdir) for p in pts]
            net = []
            for v in (min(vs), max(vs)):
                for u in (min(us), max(us)):
                    net.append(tuple(pts[0][m] + u * udir[m] + v * vdir[m] for m in range(3)))
            if twist == fi:
                net[3] = tuple(net[3][m] + 0.05 * nrm[m] for m in range(3))
            e.head("surface", sub="spline"); e.logical(False); e.open(); e.ident("exact_spl_sur")
            e.long(20900); e.enum(0); e.ident("nubs")
            for x in (1, 1):
                e.long(x)
            for x in (0, 0, 0, 0):
                e.enum(x)
            e.long(2); e.long(2)
            for x in (0.0, 1.0):
                e.dbl(x); e.long(1)
            for x in (0.0, 1.0):
                e.dbl(x); e.long(1)
            for p in net:
                for c in p:
                    e.dbl(c)
            e.close(); e.end()
        else:
            name = surface_override.get(fi, "plane-surface").split("-")
            e.head(name[-1], sub=name[0] if len(name) > 1 else None)
            e.pos(pts[0]); e.vec(nrm); e.vec(udir)
            for _ in range(5):
                e.logical(False)
            e.end()
    for fi, f in enumerate(faces):
        lr = face_rec[fi][1]
        for k in range(len(f)):
            a, b = f[k], f[(k + 1) % len(f)]
            key = (min(a, b), max(a, b))
            cr = coedge_rec[(fi, k)]
            partner = [c for (ffi, kk), c in coedge_rec.items()
                       if c != cr and {faces[ffi][kk], faces[ffi][(kk + 1) % len(faces[ffi])]} == {a, b}]
            e.head("coedge")
            e.ptr(coedge_rec[(fi, (k + 1) % len(f))]); e.ptr(coedge_rec[(fi, (k - 1) % len(f))])
            e.ptr(partner[0] if partner else -1); e.ptr(edge_rec[key][0])
            e.logical(a != key[0]); e.ptr(lr); e.long(0); e.ptr(-1); e.end()
    for key in order:
        er, cr = edge_rec[key]
        p0, p1 = verts[key[0]], verts[key[1]]
        L = math.sqrt(_dot(_sub(p1, p0), _sub(p1, p0)))
        e.head("edge"); e.ptr(vert_rec[key[0]][0]); e.dbl(0.0); e.ptr(vert_rec[key[1]][0])
        e.dbl(L if style == "plane" else 1.0); e.ptr(first_coedge_of_edge[key]); e.ptr(cr)
        e.logical(False); e.string("unknown"); e.end()
        if style == "plane":
            e.head("curve", sub="straight"); e.pos(p0); e.vec(_unit(_sub(p1, p0)))
            e.logical(False); e.logical(False); e.end()
        else:
            e.head("curve", sub="intcurve"); e.logical(False); e.open(); e.ident("exact_int_cur")
            e.long(21500); e.enum(0); e.ident("nubs"); e.long(1); e.enum(0); e.long(2)
            for x in (0.0, 1.0):
                e.dbl(x); e.long(1)
            for p in (p0, p1):
                for c in p:
                    e.dbl(c)
            e.close(); e.end()
    for vi, p in enumerate(verts):
        vr, pr = vert_rec[vi]
        e.head("vertex"); e.ptr(edge_of_vertex.get(vi, -1)); e.ptr(pr); e.end()
        e.head("point"); e.pos(p); e.end()
    e.ident("End-of-ACIS-data"); e.end()
    return bytes(e.b)


def sheet(surface, edges, pcurves=True, closed=(0, 0)):
    """Return SAB bytes of a one-face sheet body on a nubs spline surface.

    surface: (du, dv, uknots, vknots, rows). Knots are (value, multiplicity) pairs as SAB
    stores them, with end multiplicity equal to the degree. rows[j][i] is control point i of
    row j, so u varies fastest.
    edges: one loop, in order. Each edge is (deg, knots, 3D control points, uv control points).
    Its start vertex is its first control point. The uv control points give a degree-1 pcurve
    with knots (0, 1) and (1, 1). pcurves=False writes every coedge with no pcurve.
    closed: (cu, cv) closure flags of the surface (2 for periodic/closed, 0 for open).
    """
    du, dv, uk, vk, rows = surface
    n = len(edges)
    idx = {"body": 1, "lump": 2, "shell": 3, "face": 4, "loop": 5, "surf": 6}
    k = 7
    rec = []
    for _ in edges:
        rec.append({"coedge": k, "pcurve": k + 1 if pcurves else -1})
        k += 2 if pcurves else 1
    for r in rec:
        r.update({"edge": k, "curve": k + 1, "vertex": k + 2, "point": k + 3})
        k += 4
    e = Enc()
    e.b += MAGIC + struct.pack("<4i", 21800, 0, 1, 0)
    e.string("synthetic")
    e.string("ACIS 218.00 NT")
    e.string("Thu Jan 01 00:00:00 1970")
    e.dbl(1.0); e.dbl(1e-6); e.dbl(1e-10)
    e.ident("asmheader"); e.ptr(-1); e.long(-1); e.string("208.0.4.7009"); e.end()
    e.head("body"); e.ptr(idx["lump"]); e.ptr(-1); e.ptr(-1); e.end()
    e.head("lump"); e.ptr(-1); e.ptr(idx["shell"]); e.ptr(1); e.end()
    e.head("shell"); e.ptr(-1); e.ptr(-1); e.ptr(idx["face"]); e.ptr(-1); e.ptr(idx["lump"]); e.end()
    e.head("face"); e.ptr(-1); e.ptr(idx["loop"]); e.ptr(idx["shell"]); e.ptr(-1); e.ptr(idx["surf"])
    e.logical(False); e.logical(False); e.end()
    e.head("loop"); e.ptr(-1); e.ptr(rec[0]["coedge"]); e.ptr(idx["face"]); e.end()
    e.head("surface", sub="spline"); e.logical(False); e.open(); e.ident("exact_spl_sur")
    e.long(20900); e.enum(0); e.ident("nubs"); e.long(du); e.long(dv)
    for x in (closed[0], closed[1], 0, 0):
        e.enum(x)
    e.long(len(uk)); e.long(len(vk))
    for v, m in list(uk) + list(vk):
        e.dbl(v); e.long(m)
    for row in rows:
        for p in row:
            for c in p:
                e.dbl(c)
    e.close(); e.end()
    for j, (deg, knots, cps, uv) in enumerate(edges):
        r = rec[j]
        e.head("coedge"); e.ptr(rec[(j + 1) % n]["coedge"]); e.ptr(rec[(j - 1) % n]["coedge"])
        e.ptr(-1); e.ptr(r["edge"]); e.logical(False); e.ptr(idx["loop"]); e.long(0); e.ptr(r["pcurve"])
        e.end()
        if pcurves:
            e.head("pcurve"); e.long(0); e.logical(False); e.open(); e.ident("exp_par_cur")
            e.ident("nubs"); e.long(1); e.enum(0); e.long(2)
            for v in (0.0, 1.0):
                e.dbl(v); e.long(1)
            for p in uv:
                e.dbl(p[0]); e.dbl(p[1])
            e.dbl(1e-6); e.close(); e.end()
    for j, (deg, knots, cps, uv) in enumerate(edges):
        r = rec[j]
        e.head("edge"); e.ptr(r["vertex"]); e.dbl(knots[0][0]); e.ptr(rec[(j + 1) % n]["vertex"])
        e.dbl(knots[-1][0]); e.ptr(r["coedge"]); e.ptr(r["curve"]); e.logical(False); e.string("unknown")
        e.end()
        e.head("curve", sub="intcurve"); e.logical(False); e.open(); e.ident("exact_int_cur")
        e.long(21500); e.enum(0); e.ident("nubs"); e.long(deg); e.enum(0); e.long(len(knots))
        for v, m in knots:
            e.dbl(v); e.long(m)
        for p in cps:
            for c in p:
                e.dbl(c)
        e.close(); e.end()
        e.head("vertex"); e.ptr(r["edge"]); e.ptr(r["point"]); e.end()
        e.head("point"); e.pos(cps[0]); e.end()
    e.ident("End-of-ACIS-data"); e.end()
    return bytes(e.b)


def box(lo, hi):
    (x0, y0, z0), (x1, y1, z1) = lo, hi
    v = [(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0),
         (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)]
    f = [[0, 3, 2, 1],          # bottom
         [4, 5, 6, 7],          # top
         [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]]
    return v, f


def dxf(path, solids, blocks=(), inserts=(), missing=()):
    """Write a DXF that holds what render.py reads.

    solids:  [(handle, layer, sab bytes)] in ENTITIES
    blocks:  [(name, base, [(handle, layer, sab bytes)])]
    inserts: [(name, (x, y, z), rotation_deg, layer)]
    missing: [(handle, layer)] 3DSOLID records with no ACDSRECORD
    """
    out = []

    def g(code, value):
        out.append("%3d\n%s\n" % (code, value))

    g(0, "SECTION"); g(2, "HEADER"); g(0, "ENDSEC")
    g(0, "SECTION"); g(2, "BLOCKS")
    asm = []
    for name, base, members in blocks:
        g(0, "BLOCK"); g(8, "0"); g(2, name); g(70, 0)
        g(10, base[0]); g(20, base[1]); g(30, base[2])
        for h, layer, blob in members:
            g(0, "3DSOLID"); g(5, h); g(8, layer); g(100, "AcDbModelerGeometry"); g(290, 1)
            asm.append((h, blob))
        g(0, "ENDBLK")
    g(0, "ENDSEC")
    g(0, "SECTION"); g(2, "ENTITIES")
    for h, layer, blob in solids:
        g(0, "3DSOLID"); g(5, h); g(8, layer); g(100, "AcDbModelerGeometry"); g(290, 1)
        asm.append((h, blob))
    for h, layer in missing:
        g(0, "3DSOLID"); g(5, h); g(8, layer)
    for k, (name, at, rot, layer) in enumerate(inserts):
        g(0, "INSERT"); g(5, "%X" % (0x900 + k)); g(8, layer); g(2, name)
        g(10, at[0]); g(20, at[1]); g(30, at[2]); g(50, rot)
    g(0, "ENDSEC")
    g(0, "SECTION"); g(2, "ACDSDATA")
    for h, blob in asm:
        g(0, "ACDSRECORD"); g(2, "AcDbDs::ID"); g(280, 10); g(320, h); g(2, "ASM_Data")
        g(280, 15); g(94, len(blob))
        hx = blob.hex().upper()
        for k in range(0, len(hx), 254):
            g(310, hx[k:k + 254])
    g(0, "ENDSEC")
    g(0, "EOF")
    with open(path, "w", encoding="utf-8") as f:
        f.write("".join(out))
