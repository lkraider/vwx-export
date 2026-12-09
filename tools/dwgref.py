#!/usr/bin/env python3
"""Read reference geometry straight from a DWG, via `dwgread -O JSON`.

Why this exists rather than converting the reference to DXF first: the only
DWG->DXF writer available here is LibreDWG's, and it drops most block
definitions. On one test drawing it emits **4** `BLOCK` records for
the **83** `BLOCK_HEADER`s in the file, reports 182 polylines where the DWG holds
337, and 57 `INSERT`s where the DWG holds 111. Measuring our exporter against
that output measures LibreDWG's writer, not our exporter - and it fails in the
direction that looks like our bug: the missing reference geometry reads as our
surplus.

`dwgread -O JSON` reads the DWG itself, so this module is the baseline with no
conversion in between.
It exposes the same shapes as `compare.py`'s DXF readers, so either can be a
reference and neither has to know which it got.

Every entity is placed in one of two scopes. An entity owned by the
`*Model_Space` block header is the drawing; an entity owned by any other block
header is that block's definition. Block contents are reported separately
because DXF convention puts them on layer 0, which is not a drawing layer, and
mixing the two invents a layer that does not exist.
"""

import collections
import hashlib
import json
import math
import os
import subprocess
import sys
import tempfile

MODEL_SPACE = "*Model_Space"


def _dwg_json_path(path):
    """The cache file of a DWG: keyed by its real path, mtime and size."""
    st = os.stat(path)
    tag = f"{os.path.realpath(path)}:{st.st_mtime_ns}:{st.st_size}".encode()
    return os.path.join(tempfile.gettempdir(),
                        "dwgref-" + hashlib.sha1(tag).hexdigest()[:16] + ".json")


def _dwg_json_build(path):
    """Run `dwgread -O JSON` into the cache file of `path` and return it.

    The output goes to a temporary name in the same folder and is renamed into place only when
    dwgread exits 0, so a missing or failing dwgread leaves no cache file behind. Either failure
    exits with a message.
    """
    out = _dwg_json_path(path)
    fd, part = tempfile.mkstemp(prefix=os.path.basename(out) + ".", dir=os.path.dirname(out))
    try:
        with os.fdopen(fd, "wb") as fh:
            try:
                r = subprocess.run(["dwgread", "-O", "JSON", path], stdout=fh,
                                   stderr=subprocess.PIPE)
            except FileNotFoundError:
                raise SystemExit(f"dwgread is not on PATH; cannot read {path}")
        if r.returncode != 0:
            raise SystemExit(f"dwgread failed on {path}: "
                             f"{r.stderr.decode(errors='replace')[-400:]}")
        os.replace(part, out)
    finally:
        if os.path.exists(part):
            os.remove(part)
    return out


def _dwg_to_json(path):
    """`dwgread -O JSON` into a cache keyed by the DWG's path and mtime.

    Reading a 700 KB DWG takes about 0.2s, which is cheap but not free, and a
    comparison reads it several times for different entity kinds.
    """
    out = _dwg_json_path(path)
    if not os.path.exists(out):
        _dwg_json_build(path)
    return out


def handle(h):
    """The absolute value of a DWG handle reference.

    LibreDWG writes handles as `[code, size, absolute, relative]`, and shorter
    `[code, size, absolute]` for a field that is its own handle. The absolute
    value is the third element in both, and the fourth repeats it for
    references, so index 2 is the one that always works.
    """
    if not h:
        return None
    return h[2] if len(h) >= 3 else h[-1]


class Dwg:
    def __init__(self, path):
        self.path = path
        src = _dwg_to_json(path)
        try:
            with open(src, encoding="utf-8") as fh:
                self.doc = json.load(fh)
        except ValueError:
            # A cache file that does not parse, such as the empty one an older dwgref.py left
            # when dwgread was missing, is a miss: read the DWG again. A JSON file that a caller
            # passed in (compare.py replaces _dwg_to_json with the identity) is not a cache file,
            # and its error is reported as it is.
            if src != _dwg_json_path(path):
                raise
            with open(_dwg_json_build(path), encoding="utf-8") as fh:
                self.doc = json.load(fh)
        self.objects = self.doc["OBJECTS"]
        self.by_handle = {}
        for o in self.objects:
            h = handle(o.get("handle"))
            if h is not None:
                self.by_handle[h] = o

        self.layer_names = {}
        for o in self.objects:
            if o.get("object") == "LAYER" and "name" in o:
                self.layer_names[handle(o["handle"])] = o["name"]

        self.block_names = {}
        for o in self.objects:
            if o.get("object") == "BLOCK_HEADER":
                self.block_names[handle(o["handle"])] = o.get("name", "")

        # Every entity is placed by its owner. The dump does not interleave a
        # BLOCK with its contents - all 83 BLOCK/ENDBLK pairs are written before
        # the entities they enclose - so walking BLOCK..ENDBLK in file order
        # reports the whole drawing as model space and disagrees with ownership on
        # 1780 entities. Ownership is the field that means something and the walk is
        # the thing that only looks like it does.
        #
        # Three scopes, not two: *Model_Space is the drawing, *Paper_Space is the
        # sheet layout, and every other block header is a symbol definition.
        # Folding paper space into blocks would hide it, and folding it into model
        # space would credit the drawing with the layout's geometry.
        #
        # The owner chain is followed all the way up and not just one step. A `VERTEX_2D`
        # is owned by a `POLYLINE_2D` and an `ATTRIB` by an `INSERT`, so one step stops
        # on an object that is not a `BLOCK_HEADER` and files the whole block's contents
        # in model space: all 2,417 of one drawing's `ATTRIB`s and every block `VERTEX_2D` were
        # reported there, which inflates model space and empties the blocks in the same
        # motion. Two steps reach the `INSERT`'s own owner, which is the block header.
        def owner_of(o):
            return handle(o.get("ownerhandle"))

        def scope_of(o):
            seen = 0
            cur = owner_of(o)
            while cur is not None and seen < 32:
                name = self.block_names.get(cur)
                if name is not None:
                    if name.startswith("*Model_Space"):
                        return "model"
                    if name.startswith("*Paper_Space"):
                        return "paper"
                    return f"block:{name}"
                nxt = self.by_handle.get(cur)
                if nxt is None:
                    break
                cur = owner_of(nxt)
                seen += 1
            return None

        self.scope = {}      # entity index -> "model" | "paper" | "block:<name>"
        self.no_owner = collections.Counter()
        for o in self.objects:
            t = o.get("entity")
            if t is None:
                continue
            s = scope_of(o)
            if s is None:
                # Nothing in the chain is a block header and the chain does not end at
                # one, so ownership cannot place this entity. It is counted rather than
                # guessed at, and left in model space, which is where a drawing's own
                # geometry belongs.
                self.scope[o["index"]] = "model"
                self.no_owner[t] += 1
            else:
                self.scope[o["index"]] = s

    # -- entities -----------------------------------------------------------

    def entities(self, scope):
        """Objects in one scope, in file order.

        `scope` is "model", "paper", or "blocks" (anything that is a symbol
        definition rather than a drawing surface).
        """
        if scope == "blocks":
            return [o for o in self.objects
                    if o.get("entity")
                    and self.scope.get(o["index"], "model").startswith("block:")]
        return [o for o in self.objects
                if o.get("entity")
                and self.scope.get(o["index"], "model") == scope]

    def layer_of(self, o):
        return self.layer_names.get(handle(o.get("layer")), "0")

    def points(self, o):
        """3D coordinates a geometry reader needs, as (x, y) pairs where flat."""
        return [p[:2] for p in o.get("points", [])]

    def polylines(self, scope):
        """`{"layer", "closed", "vs"}` for every POLYLINE_2D and LWPOLYLINE.

        `closed` is informational; the comparison matches vertex sets, since a
        polyline's direction and closure say nothing about whether the same
        shape was drawn.

        The closure bit is read per entity type, not from one constant. LibreDWG
        puts a LWPOLYLINE's closed flag at bit 512 and a POLYLINE_2D's at bit 1, so
        `flag & 1` reported every closed lightweight polyline as open - which is
        all of them in these drawings, since a drawing tool writes a rectangle as a
        closed LWPOLYLINE. Nothing consumed the value, which is why it survived;
        it is fixed rather than deleted because a field that is quietly wrong is
        worse than an absent one.
        """
        out = []
        for o in self.entities(scope):
            t = o["entity"]
            if t == "POLYLINE_2D":
                vs = []
                for ref in o.get("vertex", []):
                    v = self.by_handle.get(handle(ref))
                    if v is not None and "point" in v:
                        vs.append((v["point"][0], v["point"][1]))
                if len(vs) >= 2:
                    out.append({"layer": self.layer_of(o),
                                "closed": bool(o.get("flag", 0) & 1),
                                "vs": vs})
            elif t == "LWPOLYLINE":
                vs = self.points(o)
                if len(vs) >= 2:
                    out.append({"layer": self.layer_of(o),
                                "closed": bool(o.get("flag", 0) & 512),
                                "vs": vs})
        return out

    def lines(self, scope):
        out = []
        for o in self.entities(scope):
            if o["entity"] == "LINE" and "start" in o and "end" in o:
                out.append((self.layer_of(o),
                            (o["start"][0], o["start"][1]),
                            (o["end"][0], o["end"][1])))
        return out

    def inserts(self, scope):
        out = []
        for o in self.entities(scope):
            if o["entity"] != "INSERT":
                continue
            pt = o.get("ins_pt", [0.0, 0.0, 0.0])
            sc = o.get("scale", [1.0, 1.0, 1.0])
            name = self.block_names.get(handle(o.get("block_header")), "")
            out.append((self.layer_of(o), name, (pt[0], pt[1], pt[2]),
                        o.get("rotation", 0.0), sc[0], sc[1]))
        return out

    def attrib_groups(self, scope):
        """`(owner, [(tag, value)])` per instance that carries attributes.
        """
        owners = {handle(o["handle"]): o for o in self.entities(scope)
                  if o["entity"] == "INSERT"}
        out, order = {}, []
        for o in self.entities(scope):
            if o["entity"] != "ATTRIB":
                continue
            i = owners.get(handle(o.get("ownerhandle")))
            if i is None:
                continue
            # Keyed by the block and where the instance sits, because that is what
            # survives the two files spelling the same instance differently. The tag
            # and the value are kept in file order: an instance's attributes are a
            # sequence, and a set of pairs cannot tell a substituted record from an
            # appended one.
            pt = i.get("ins_pt", [0.0, 0.0, 0.0])
            k = (self.block_names.get(handle(i.get("block_header")), ""),
                 self.layer_of(i), round(pt[0], 6), round(pt[1], 6))
            if k not in out:
                out[k] = []
                order.append(k)
            v = o.get("text_value", "")
            if isinstance(v, list):
                v = "".join(str(x) for x in v)
            out[k].append((o.get("tag"), str(v)))
        return [(k, out[k]) for k in order]

    def texts(self, scope):
        """`{"layer", "text", "at", "h", "rect_w", "rot"}` per MTEXT and TEXT."""
        out = []
        for o in self.entities(scope):
            if o["entity"] not in ("MTEXT", "TEXT"):
                continue
            body = o.get("text", o.get("text_value", ""))
            if isinstance(body, list):
                body = "".join(str(b) for b in body)
            at = o.get("ins_pt", o.get("insertion_pt", [0.0, 0.0, 0.0]))
            # An MTEXT records no `rotation`; its angle is the direction of
            # `x_axis_dir`. Reading `rotation` alone returned 0 for all nine of the
            # benchmark's texts and read their real angles as a 66.31 degree error.
            ax = o.get("x_axis_dir")
            rot = o.get("rotation", 0.0)
            if ax and (ax[0] or ax[1]):
                rot = math.degrees(math.atan2(ax[1], ax[0]))
            out.append({"layer": self.layer_of(o),
                        "text": str(body),
                        "at": (at[0], at[1], at[2] if len(at) > 2 else 0.0),
                        "h": o.get("text_height", o.get("height", 0.0)),
                        "rect_w": o.get("rect_width", 0.0),
                        "rot": rot})
        return out

    def blocks_defined(self):
        return [n for n in self.block_names.values() if not n.startswith("*")]

    def tally(self, scope):
        return collections.Counter(o["entity"] for o in self.entities(scope))


_cache = {}


def load(path):
    key = os.path.realpath(path)
    if key not in _cache:
        _cache[key] = Dwg(path)
    return _cache[key]


def main():
    for path in sys.argv[1:]:
        d = load(path)
        print(f"{path}")
        print(f"  layers {len(d.layer_names)}: "
              f"{', '.join(sorted(d.layer_names.values()))}")
        print(f"  blocks {len(d.block_names)} ({len(d.blocks_defined())} named)")
        for scope in ("model", "paper", "blocks"):
            t = d.tally(scope)
            print(f"  {scope}: {sum(t.values())} entities  {dict(t.most_common(10))}")
        if d.no_owner:
            print(f"  no ownerhandle, left in model space: {dict(d.no_owner)}")


if __name__ == "__main__":
    main()
