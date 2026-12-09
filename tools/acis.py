#!/usr/bin/env python3
"""Extract ACIS solid geometry from a DXF's ACDSDATA section.

DXF R2007+ keeps B-rep modeler data out of the entity tree entirely: the
`ACDSDATA` section holds `ACDSSCHEMA` definitions (`AcDb3DSolid_ASM_Data` for
solids) followed by `ACDSRECORD` entries whose group code 310 chunks are the
ACIS stream, hex encoded.  LibreDWG never surfaces these, and it is why
`dwgread -O JSON` reports an empty `acis_data` and `dwg2dxf` an empty
`AcDbModelerGeometry` - but ODA File Converter writes them, so a DWG converted
with it can be reduced to real solid geometry.

The default mode scans the ACIS payload for position vectors and prints a
vertex cloud and bounding box. Each body's points are placed by its SAB transform
record (sab_transform), so the bbox, --obj and --json are in drawing coordinates. A
body whose transform record cannot be read keeps body-local points; the output says
how many. Two limits remain: a body inside a block definition is in that block's
coordinates (its INSERT places it, and this tool reads no INSERT), and the scan takes
every position token, the root points of surface records included, not only vertices.  Scanned points are filtered by the caller's
coordinate window so the primitive's own parameter values (radii, angles) do
not pollute the cloud.

--check parses every record of every stream (read_sab, check_sab).  It prints
each byte, field, pointer or back pointer it cannot account for, and then exits
1 if it printed any.  It accepts a DXF or a raw .sab file such as --dump-sab
writes.  It reads the record types of the exporter's planar solids and of the
Vectorworks spline solids in the rosetta corpus.  It checks no geometry: a
control point moved far away still passes.

Usage:
    acis.py <file.dxf> [--obj out.obj] [--json out.json]
            [--max-coord 1e6] [--dump-sab dir]
    acis.py --check <file.dxf|file.sab>...
"""
import json
import math
import re
import struct
import sys


def file_lines(f, block=1 << 18):
    """Yield the lines of the binary file f as data.replace('\r\n', '\n').split('\n')
    gives them, decoded as latin-1. It holds one block of the file at a time."""
    rest = ''
    while True:
        data = f.read(block)
        if not data:
            yield rest
            return
        text = rest + data.decode('latin-1')
        # A '\r' that ends the block may pair with a '\n' in the next one.
        hold = text.endswith('\r')
        lines = (text[:-1] if hold else text).replace('\r\n', '\n').split('\n')
        rest = lines.pop() + ('\r' if hold else '')
        yield from lines


def parse_groups(lines):
    """Yield (code, value) for every DXF group.

    DXF is a strict sequence of code/value line pairs, and a *value* line may
    be empty, so pairs must be consumed two at a time rather than by scanning
    for numeric lines (which desynchronises on empty values).
    """
    it = iter(lines)
    line = next((x for x in it if x.strip()), None)
    while line is not None:
        value = next(it, None)
        if value is None:
            return
        try:
            code = int(line.strip())
        except ValueError:
            line = value
            continue
        yield code, value
        line = next(it, None)


def collect_asm_records(groups):
    """Yield one dict per solid ACIS stream found in the ACDSDATA section.

    The section has two halves: `ACDSSCHEMA` definitions (each opening with a
    90 ordinal and a 1 name) and then the data, where every record opens with
    `0 ACDSRECORD`, names its property with group 2, gives the payload length
    with 94, the owning object handle with 320, and carries the payload as a
    run of group 310 hex chunks.  Only the `ASM_Data` property of the
    `AcDb3DSolid_ASM_Data` schema is a B-rep stream; the thumbnail schema also
    stores binary data, hence the name check.
    """
    groups = iter(groups)
    for code, value in groups:
        if code == 2 and value.strip() == 'ACDSDATA':
            break

    current = None
    expecting_schema_name = False

    def done():
        return current is not None and current['name'] == 'ASM_Data' and current['data']

    for code, value in groups:
        v = value.strip()
        if code == 0:
            if v == 'ENDSEC':
                if done():
                    yield current
                break
            if v == 'ACDSSCHEMA':
                if done():
                    yield current
                current = None
                expecting_schema_name = True
                continue
            if v == 'ACDSRECORD':
                if done():
                    yield current
                current = {'name': None, 'handle': None, 'length': None,
                           'schema': None, 'data': bytearray()}
                continue
            continue
        if expecting_schema_name:
            if code == 1:
                expecting_schema_name = False
            continue
        if current is None:
            continue
        if code == 2:
            current['name'] = v
        elif code == 320:
            current['handle'] = v
        elif code == 94:
            current['length'] = int(v)
        elif code == 95:
            current['schema'] = v
        elif code == 310:
            try:
                current['data'] += bytes.fromhex(v)
            except ValueError:
                pass


POSITION_PATTERN = re.compile(rb'\x0c\xff\xff\xff\xff\x13')


def sab_transform(blob):
    """The transform record of a SAB stream as (r, t, scale), or None.

    vwx-export writes each body's points relative to a centre and puts the centre in the
    body's `transform` record, as the text token
    `a b c d e f g h i tx ty tz scale no_rotate no_reflect no_shear`
    (tag 0x12, u32 length, text). The rows (a b c), (d e f), (g h i) are the images of
    the x, y and z axes, so a body point p goes to scale * (p.x*row0 + p.y*row1 + p.z*row2) + t.
    A stream whose transform record is not in that form returns None, and its points
    stay body-local.
    """
    i = blob.find(b'transform')
    if i < 0:
        return None
    j = blob.find(b'\x12', i)
    if j < 0 or j + 5 > len(blob):
        return None
    n = struct.unpack_from('<I', blob, j + 1)[0]
    try:
        f = [float(x) for x in blob[j + 5:j + 5 + n].decode('latin-1').split()[:13]]
    except ValueError:
        return None
    if len(f) < 13:
        return None
    return [f[0:3], f[3:6], f[6:9]], f[9:12], f[12]


def apply_transform(pts, tr):
    """The points `pts` placed by the transform `tr` of sab_transform, or `pts` for None."""
    if tr is None:
        return pts
    r, t, s = tr
    return [tuple(s * (x * r[0][k] + y * r[1][k] + z * r[2][k]) + t[k] for k in range(3)) for x, y, z in pts]


def scan_points(blob, max_coord):
    """Return the position vectors in a SAB stream.

    Positions are stored as the token sequence `0C FFFFFFFF 13` followed by
    three little-endian doubles.  Matching that prefix rather than every `0x13`
    byte avoids the false positives that decoding arbitrary offsets produces
    (the previous offset-agnostic scan returned a bounding box a million units
    across for a building a few thousand units wide).

    The coordinates are body-local: `asmheader` bodies carry their own
    placement, so points from different solids are only comparable per solid
    until the transform is resolved.
    """
    pts = []
    for m in POSITION_PATTERN.finditer(blob):
        off = m.end()
        if off + 24 > len(blob):
            break
        x, y, z = struct.unpack_from('<3d', blob, off)
        if not all(map(math.isfinite, (x, y, z))):
            continue
        if max(abs(x), abs(y), abs(z)) > max_coord:
            continue
        pts.append((x, y, z))
    return pts


SAB_FIXED = {0x01: 1, 0x02: 1, 0x03: 2, 0x04: 4, 0x05: 4, 0x06: 8, 0x0a: 0, 0x0b: 0, 0x0c: 4,
             0x0f: 0, 0x10: 0, 0x11: 0, 0x13: 24, 0x14: 24, 0x15: 4, 0x16: 24, 0x17: 8}
# The tag of a string token, and the byte width of its length.
SAB_COUNTED = {0x07: 1, 0x08: 2, 0x09: 4, 0x0d: 1, 0x0e: 1, 0x12: 4}
SAB_MAGIC = (b'ACIS BinaryFile', b'ASM BinaryFile4')


# The SAB reader behind --check.

class SabError(Exception):
    def __init__(self, offset, msg):
        super().__init__(f'byte {offset}: {msg}')
        self.offset = offset


def sab_tokens(blob, p):
    """Yield (offset, tag, value) for each token from byte p to the end of blob.

    A pointer, int or enum is an int. A double is a float. A position or direction is a
    3-tuple. A string is a str. A logical is True or False. The subtype brackets and the
    record end carry None.
    """
    while p < len(blob):
        at, t = p, blob[p]
        p += 1
        if t in SAB_FIXED:
            n = SAB_FIXED[t]
            if p + n > len(blob):
                raise SabError(at, f'tag {t:#04x} needs {n} bytes, {len(blob) - p} left')
            raw = blob[p:p + n]
            p += n
            if t in (0x04, 0x0c, 0x15):
                v = struct.unpack('<i', raw)[0]
            elif t in (0x06, 0x17):
                v = struct.unpack('<d', raw)[0]
            elif t in (0x13, 0x14, 0x16):
                v = struct.unpack('<3d', raw)
            elif t in (0x0a, 0x0b):
                v = t == 0x0a
            elif t in (0x01, 0x02):
                v = raw[0]
            elif t == 0x03:
                v = struct.unpack('<h', raw)[0]
            elif t == 0x05:
                v = struct.unpack('<f', raw)[0]
            else:
                v = None
        elif t in SAB_COUNTED:
            w = SAB_COUNTED[t]
            if p + w > len(blob):
                raise SabError(at, f'string tag {t:#04x} has no length')
            n = int.from_bytes(blob[p:p + w], 'little')
            p += w
            if p + n > len(blob):
                raise SabError(at, f'string of {n} bytes runs past the end')
            v = blob[p:p + n].decode('latin-1')
            p += n
        else:
            raise SabError(at, f'unknown tag {t:#04x}')
        yield at, t, v


class SabRecord:
    def __init__(self, index, name, offset, fields):
        self.index, self.name, self.offset, self.fields = index, name, offset, fields


def read_sab(blob):
    """Return (header, records) of a SAB stream. Raise SabError on any byte it cannot place.

    The header is the magic, four raw int32s, three strings and three doubles. A record is
    its name tokens, its fields and a 0x11 terminator. The `End-of-ACIS-data` or
    `End-of-ASM-data` record has no terminator and must end the stream.
    """
    blob = bytes(blob)
    if not blob.startswith(SAB_MAGIC):
        raise SabError(0, f'magic {blob[:15]!r}')
    if len(blob) < 31:
        raise SabError(15, 'header shorter than four int32s')
    head = dict(zip(('version', 'records', 'bodies', 'flags'), struct.unpack_from('<4i', blob, 15)))
    toks = sab_tokens(blob, 31)
    for key, tag in (('product', 0x07), ('acis', 0x07), ('date', 0x07),
                     ('units', 0x06), ('resabs', 0x06), ('resnor', 0x06)):
        at, t, v = next(toks, (len(blob), None, None))
        if t != tag:
            raise SabError(at, f'header {key}: tag {t} where {tag:#04x} belongs')
        head[key] = v
    records, name, fields, start, depth = [], [], [], None, 0
    for at, t, v in toks:
        if start is None:
            start = at
        if t in (0x0d, 0x0e) and not fields:
            name.append(v)
            if t == 0x0e:
                continue
            full = '-'.join(name)
            if full in ('End-of-ACIS-data', 'End-of-ASM-data'):
                end = at + 2 + len(v)
                if end != len(blob):
                    raise SabError(end, f'{len(blob) - end} bytes after {full}')
                return head, records
            fields.append((at, 0x00, full))
            continue
        if not fields:
            raise SabError(at, f'record opens with tag {t:#04x}, not a name')
        if t == 0x0f:
            depth += 1
        elif t == 0x10:
            depth -= 1
            if depth < 0:
                raise SabError(at, 'subtype close without an open')
        elif t == 0x11:
            if depth:
                raise SabError(at, 'record ends inside a subtype')
            records.append(SabRecord(len(records), fields[0][2], start, fields[1:]))
            name, fields, start = [], [], None
            continue
        fields.append((at, t, v))
    raise SabError(len(blob), 'no End-of-ACIS-data record')


# The fields of each record type after its name. A word is a pointer: `-` to a record that
# is null, `face` to a face, `face?` to a face or null. `*surface` matches every record whose
# name ends in `-surface`. A capital is a value: I int, D double, B logical, S string,
# L long string, V position, N direction, X one subtype in braces. Most records open with
# an attribute pointer, an int and a null pointer. asmheader and transform open with the
# attribute pointer and the int.
_HEAD = ['attrib?', 'I', '-']
SAB_LAYOUT = {
    'asmheader': ['-', 'I', 'S'],
    'transform': ['-', 'I', 'L'],
    'body': _HEAD + ['lump', 'wire?', 'transform?'],
    'lump': _HEAD + ['lump?', 'shell', 'body'],
    'shell': _HEAD + ['shell?', 'subshell?', 'face', 'wire?', 'lump'],
    'face': _HEAD + ['face?', 'loop', 'shell', 'subshell?', '*surface', 'B', 'B'],
    'loop': _HEAD + ['loop?', 'coedge', 'face'],
    'coedge': _HEAD + ['coedge', 'coedge', 'coedge?', 'edge', 'B', 'loop', 'I', 'pcurve?'],
    'edge': _HEAD + ['vertex', 'D', 'vertex', 'D', 'coedge', '*curve', 'B', 'S'],
    'vertex': _HEAD + ['edge', 'I', 'point'],
    'point': _HEAD + ['V'],
    'plane-surface': _HEAD + ['V', 'N', 'N', 'B', 'B', 'B', 'B', 'B'],
    'straight-curve': _HEAD + ['V', 'N', 'B', 'B'],
    'spline-surface': _HEAD + ['B', 'X', 'B', 'B', 'B', 'B'],
    'intcurve-curve': _HEAD + ['B', 'X', 'B', 'B'],
    'pcurve': _HEAD + ['I', 'B', 'X', 'D', 'D'],
}
_VALUE_TAG = {'I': (0x04,), 'D': (0x06,), 'B': (0x0a, 0x0b), 'S': (0x07,), 'L': (0x12,),
              'V': (0x13,), 'N': (0x14, 0x16)}


def _kind_ok(kind, target):
    if kind.startswith('*'):
        return target.endswith('-' + kind[1:])
    return target == kind


def check_sab(records):
    """Return (record index, message) for each fault in the records of one stream.

    It checks each record against SAB_LAYOUT, the type of each pointer target, the back
    pointers between body, lump, shell, face, loop and coedge, the coedge rings and
    partners, and each subtype in braces (see _subtype).
    """
    faults = []
    n = len(records)
    ptrs = {}
    subtypes = []
    for r in records:
        spec = SAB_LAYOUT.get(r.name)
        if spec is None:
            faults.append((r.index, f'{r.name}: no layout for this record type'))
            continue
        f, i, got = r.fields, 0, []
        for want in spec:
            if i >= len(f):
                faults.append((r.index, f'{r.name}: ends before field {len(got)} ({want})'))
                break
            at, t, v = f[i]
            if want == 'X':
                if t != 0x0f:
                    faults.append((r.index, f'{r.name}: field {len(got)} is tag {t:#04x}, not a subtype'))
                    break
                try:
                    i = _subtype(f, i, subtypes)
                except SabError as e:
                    faults.append((r.index, f'{r.name}: {e}'))
                    break
                got.append(None)
                continue
            if want in _VALUE_TAG:
                if t not in _VALUE_TAG[want]:
                    faults.append((r.index, f'{r.name}: field {len(got)} is tag {t:#04x}, wants {want}'))
                    break
                got.append(v)
                i += 1
                continue
            if t != 0x0c:
                faults.append((r.index, f'{r.name}: field {len(got)} is tag {t:#04x}, wants a pointer to {want}'))
                break
            if v == -1:
                if not (want == '-' or want.endswith('?')):
                    faults.append((r.index, f'{r.name}: field {len(got)} is null, wants {want}'))
            elif want == '-':
                faults.append((r.index, f'{r.name}: field {len(got)} points to {v}, wants null'))
            elif not 0 <= v < n:
                faults.append((r.index, f'{r.name}: field {len(got)} points to {v}, outside 0..{n - 1}'))
            elif not _kind_ok(want.rstrip('?'), records[v].name):
                faults.append((r.index, f'{r.name}: field {len(got)} points to {v} {records[v].name}, wants {want}'))
            got.append(v)
            i += 1
        else:
            if i != len(f):
                faults.append((r.index, f'{r.name}: {len(f) - i} tokens after the last field'))
            ptrs[r.index] = got
    faults += _topology(records, ptrs)
    return faults


def _topology(records, ptrs):
    """The back pointers and coedge rings that a loader follows."""
    faults = []

    def p(i, k):
        g = ptrs.get(i)
        return g[k] if g is not None and k < len(g) else None

    # (record type, field of the child pointer, child type, field of the child's owner)
    owners = [('body', 3, 'lump', 5), ('lump', 4, 'shell', 7), ('shell', 5, 'face', 5),
              ('face', 4, 'loop', 5), ('loop', 4, 'coedge', 8)]
    nexts = {'lump': 3, 'shell': 3, 'face': 3, 'loop': 3}
    for parent, down, child, up in owners:
        reached = set()
        for r in records:
            if r.name != parent or r.index not in ptrs:
                continue
            c, seen = p(r.index, down), set()
            while c is not None and 0 <= c < len(records) and c not in seen and records[c].name == child:
                seen.add(c)
                if p(c, up) != r.index:
                    faults.append((c, f'{child}: owner is {p(c, up)}, but {parent} {r.index} lists it'))
                if child == 'coedge':
                    c = p(c, 3)
                    if c == p(r.index, down):
                        break
                else:
                    c = p(c, nexts[child])
            if c in seen and child != 'coedge':
                faults.append((r.index, f'{parent}: its {child} list loops'))
            reached |= seen
        for r in records:
            if r.name == child and r.index not in reached:
                faults.append((r.index, f'{child}: no {parent} list reaches it'))
    for r in records:
        if r.name != 'coedge' or r.index not in ptrs:
            continue
        nx, pv, pa, ed = p(r.index, 3), p(r.index, 4), p(r.index, 5), p(r.index, 6)
        if p(nx, 4) != r.index:
            faults.append((r.index, f'coedge: next {nx} has previous {p(nx, 4)}'))
        if pa not in (None, -1) and p(pa, 5) != r.index:
            faults.append((r.index, f'coedge: partner {pa} has partner {p(pa, 5)}'))
        if pa not in (None, -1) and p(pa, 6) != ed:
            faults.append((r.index, f'coedge: partner {pa} is on edge {p(pa, 6)}, this one on {ed}'))
    for r in records:
        if r.name == 'edge' and r.index in ptrs:
            c = p(r.index, 7)
            if p(c, 6) != r.index:
                faults.append((r.index, f'edge: its coedge {c} is on edge {p(c, 6)}'))
        if r.name == 'vertex' and r.index in ptrs:
            e = p(r.index, 3)
            if r.index not in (p(e, 3), p(e, 5)):
                faults.append((r.index, f'vertex: its edge {e} ends at {p(e, 3)} and {p(e, 5)}'))
    return faults


# The fields that follow the control net in each subtype, as the record of tags and names
# that rosetta's Vectorworks streams hold. `{}` is a nested subtype. See _subtype.
SAB_TAILS = {
    'exact_spl_sur': {'06 04 04 04 04 04 04 0b 0a 06 0a 06 0a 06 0a 06 15'},
    'exact_int_cur': {
        '06 spline 0b {} 0b 0b 0b 0b spline 0b {} 0b 0b 0b 0b nullbs nullbs 0b 0b 04 04 04 04 0a 06 0a 06 15 15',
        '06 spline 0b {} 0b 0b 0b 0b null_surface nullbs nullbs 0b 0b 04 04 04 04 0a 06 0a 06 15 15',
    },
    'exp_par_cur': {'06 spline 0b {} 0b 0b 0b 0b'},
}

def _take(f, i, tags, what):
    if i >= len(f):
        raise SabError(f[-1][0] if f else 0, f'{what}: the record ends')
    at, t, v = f[i]
    if t not in tags:
        raise SabError(at, f'{what}: tag {t:#04x}')
    return v, i + 1


def _net(f, i, dims, surface):
    """Read a B-spline net. Return the index after its last control point.

    The form is `nurbs` (each point carries a weight), `nubs` or `nullbs` (no net). The
    knots are (value, multiplicity) pairs. ACIS stores the end knots with multiplicity
    `degree`, so a direction holds sum(multiplicity) - degree + 1 control points.
    """
    form, i = _take(f, i, (0x0d,), 'spline form')
    if form == 'nullbs':
        return i
    if form not in ('nurbs', 'nubs'):
        raise SabError(f[i - 1][0], f'spline form {form!r}')
    dirs = 2 if surface else 1
    deg = []
    for _ in range(dirs):
        d, i = _take(f, i, (0x04,), 'degree')
        deg.append(d)
    if surface and form == 'nurbs':
        _, i = _take(f, i, (0x0d,), 'rational directions')
    for _ in range(2 * dirs if surface else 1):
        _, i = _take(f, i, (0x15,), 'closure or singularity')
    nk = []
    for _ in range(dirs):
        k, i = _take(f, i, (0x04,), 'knot count')
        nk.append(k)
    count = 1
    for d, k in zip(deg, nk):
        total, last = 0, None
        for _ in range(k):
            x, i = _take(f, i, (0x06,), 'knot')
            m, i = _take(f, i, (0x04,), 'knot multiplicity')
            if last is not None and x < last:
                raise SabError(f[i - 2][0], f'knot {x} after {last}')
            if not 1 <= m <= d + 1:
                raise SabError(f[i - 1][0], f'multiplicity {m} for degree {d}')
            total, last = total + m, x
        count *= total - d + 1
    per = dims + (form == 'nurbs')
    for _ in range(count * per):
        _, i = _take(f, i, (0x06,), 'control point')
    return i


def _subtype(f, i, subtypes):
    """Read the subtype that opens at f[i]. Return the index after its close.

    `ref N` names subtype N of this stream, counted in order of opening. exact_spl_sur
    holds a 3D net with two directions, exact_int_cur a 3D curve net and exp_par_cur a 2D
    curve net. The fields after the net must match a layout in SAB_TAILS.
    """
    _, i = _take(f, i, (0x0f,), 'subtype open')
    name, i = _take(f, i, (0x0d,), 'subtype name')
    if name == 'ref':
        n, i = _take(f, i, (0x04,), 'ref')
        if not 0 <= n < len(subtypes):
            raise SabError(f[i - 1][0], f'ref {n} with {len(subtypes)} subtypes before it')
        _, i = _take(f, i, (0x10,), 'ref close')
        return i
    subtypes.append(name)
    if name == 'exact_spl_sur':
        _, i = _take(f, i, (0x04,), 'exact_spl_sur int')
        _, i = _take(f, i, (0x15,), 'exact_spl_sur enum')
        i = _net(f, i, 3, True)
    elif name == 'exact_int_cur':
        _, i = _take(f, i, (0x04,), 'exact_int_cur int')
        _, i = _take(f, i, (0x15,), 'exact_int_cur enum')
        i = _net(f, i, 3, False)
    elif name == 'exp_par_cur':
        i = _net(f, i, 2, False)
    else:
        raise SabError(f[i - 1][0], f'subtype {name!r}')
    sig = []
    while True:
        if i >= len(f):
            raise SabError(f[-1][0], f'{name}: no close')
        at, t, v = f[i]
        if t == 0x10:
            i += 1
            break
        if t == 0x0f:
            i = _subtype(f, i, subtypes)
            sig.append('{}')
            continue
        sig.append(v if t in (0x0d, 0x0e) else '%02x' % t)
        i += 1
    sig = ' '.join(sig)
    if sig not in SAB_TAILS.get(name, ()):
        raise SabError(f[i - 1][0], f'{name}: unknown layout after the net: {sig}')
    return i


def check(paths):
    """Print each fault of each stream in paths and a total per file. Return 1 on any fault."""
    bad = 0
    for path in paths:
        f = open(path, 'rb')
        if path.endswith('.sab'):
            data = f.read()
            streams = [{'handle': None, 'length': len(data), 'data': data}]
        else:
            streams = collect_asm_records(parse_groups(file_lines(f)))
        nrec = nfault = nstream = 0
        for rec in streams:
            nstream += 1
            where = path if rec['handle'] is None else f'{path}: stream {rec["handle"]}'
            faults = []
            if rec['length'] is not None and rec['length'] != len(rec['data']):
                faults.append(f'group 94 says {rec["length"]} bytes, the stream holds {len(rec["data"])}')
            try:
                _, records = read_sab(rec['data'])
            except SabError as e:
                faults.append(str(e))
            else:
                nrec += len(records)
                faults += [f'record {i} {m}' for i, m in check_sab(records)]
            for m in faults:
                print(f'{where}: {m}')
            nfault += len(faults)
        f.close()
        print(f'{path}: {nstream} streams, {nrec} records, {nfault} faults')
        bad += nfault
    return 1 if bad else 0


def main():
    args = sys.argv[1:]
    if not args:
        print(__doc__)
        return 2
    if args[0] == '--check':
        return check(args[1:])
    path = args[0]
    out_obj = out_json = dump_dir = None
    max_coord = 1e6
    for i, a in enumerate(args):
        if a == '--obj':
            out_obj = args[i + 1]
        elif a == '--json':
            out_json = args[i + 1]
        elif a == '--dump-sab':
            dump_dir = args[i + 1]
        elif a == '--max-coord':
            max_coord = float(args[i + 1])

    with open(path, 'rb') as f:
        asm = list(collect_asm_records(parse_groups(file_lines(f))))
    print(f'{path}: {len(asm)} ASM records, '
          f'{sum(len(r["data"]) for r in asm)} bytes of ACIS')

    all_pts = []
    per_blob = []
    for i, rec in enumerate(asm):
        blob = rec['data']
        tr = sab_transform(blob)
        pts = apply_transform(scan_points(blob, max_coord), tr)
        per_blob.append({'index': i, 'handle': rec['handle'], 'bytes': len(blob),
                         'declared': rec['length'], 'points': len(pts),
                         'placed': tr is not None})
        all_pts.extend(pts)
        if dump_dir:
            import os
            os.makedirs(dump_dir, exist_ok=True)
            open(f'{dump_dir}/solid_{i:03d}_{rec["handle"]}.sab', 'wb').write(blob)

    if all_pts:
        xs = [p[0] for p in all_pts]
        ys = [p[1] for p in all_pts]
        zs = [p[2] for p in all_pts]
        bbox = [[min(xs), min(ys), min(zs)], [max(xs), max(ys), max(zs)]]
        print(f'points: {len(all_pts)}')
        local = sum(1 for b in per_blob if not b['placed'])
        if local:
            print(f'note: {local} of {len(per_blob)} bodies have no readable transform record; '
                  'their points are body-local, so the bbox mixes frames')
        print(f'bbox min: {bbox[0]}')
        print(f'bbox max: {bbox[1]}')
        print(f'extent:   {[round(b - a, 3) for a, b in zip(*bbox)]}')
    else:
        bbox = None
        print('points: 0')

    if out_obj:
        with open(out_obj, 'w', encoding='utf-8') as f:
            for x, y, z in all_pts:
                f.write(f'v {x:.6f} {y:.6f} {z:.6f}\n')
        print(f'wrote {out_obj}')
    if out_json:
        json.dump({'source': path, 'records': len(asm), 'points': len(all_pts),
                   'bbox': bbox, 'per_blob': per_blob},
                  open(out_json, 'w', encoding='utf-8'), indent=1)
        print(f'wrote {out_json}')
    return 0


if __name__ == '__main__':
    sys.exit(main())
