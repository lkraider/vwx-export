#!/usr/bin/env python3
"""Feed malformed inputs to every vwx-export command and record how each one ends.

usage: fuzz.py <vwx-export binary> <tag> --raw F --snappy F [--unpacked F] [--intact F ...]
               [--cut-layer N] [--owner-cycle N] [--flips N] [--check] [--out DIR]

--raw names a document whose body is raw nodes, --snappy one whose body is not. --unpacked
names a raw-node copy of a Snappy document (unpack.py makes one). --intact names one more
document that must exit 0 from every command, and may repeat.

Inputs, all written under out/fuzz-<tag>/:
  - a missing path, a directory, an empty file, 1/12/147/148-byte prefixes
  - truncations of the two seeds at fixed fractions of their length
  - N copies of each seed with 16 random bytes overwritten in the body (seed 1)
  - N copies of the unpacked document with one node header corrupted: its size
    field, its type byte, or 8 bytes at +0x26 (the owner address) replaced by
    random values
Every run gets a 60 s timeout. A return code below 0 is a signal: a crash.
With a ReleaseSafe binary a Zig safety check prints "panic" on stderr and
aborts (SIGABRT); with ReleaseFast the same fault is undefined behaviour.
Writes raw/fuzz-<tag>.tsv, one row per run, and prints a summary.

--check adds `list` (decode --list) and `dump` (decode --dump=F) to the commands, compares every exit status
with expected() below, adds `expected` and `verdict` columns, prints each
mismatch and exits 1 on any. It also runs the seeds, the unpacked document and
each --intact document, which must exit 0 from every command, and the cases
below. It needs --unpacked, and fails without it.
  - raw-untagged, torn-layer: from the raw seed (see untagged() and torn_layer())
  - <seed>-append: each seed with 16 bytes appended
  - cut-layer, with --cut-layer N: the Snappy seed with bit 5 of byte N flipped,
    a byte after which dxf reads a layer record with no name (see cut_layer())
  - owner-cycle, with --owner-cycle N: the Snappy seed with bit 5 of byte N
    flipped, a byte after which a node names an address its own owner chain holds
--out DIR moves the work tree and the TSV under DIR.
"""
import collections, os, random, subprocess, sys

HERE = os.path.dirname(os.path.abspath(__file__))
CMDS = ["info", "sections", "decode", "dxf"]
# `list` is `decode --list` and `dump` is `decode --dump=F`.
CHECK_CMDS = CMDS + ["list", "dump"]
BODY_CMDS = ("decode", "list", "dump", "dxf")


def header_len(d, start):
    """The node header length vwx-export reads the body at `start` with, as `detectLayout`
    finds it: the longest of 80, 72 and 56 at which every type-76 node carries a
    printable 4-byte tag, else 80."""
    hits = {80: 0, 72: 0, 56: 0}
    n76 = 0
    off = start
    while off + 56 <= len(d):
        size = int.from_bytes(d[off:off + 4], "little")
        if size < 56 or off + size > len(d) or d[off + 25] > 127:
            break
        if d[off + 25] == 76:
            n76 += 1
            for h in hits:
                if h + 4 <= size and all(0x20 <= c <= 0x7e for c in d[off + h:off + h + 4]):
                    hits[h] += 1
        off += size
    return next((h for h in (80, 72, 56) if n76 and hits[h] == n76), 80)


def chain_breaks(d):
    """Whether a raw-node body fails the rule in `vwx-export --help`. vwx-export widens each node
    to the 80-byte header and walks with an 80-byte floor. On the file as stored
    that is a floor of header_len(). Every node must be at least that long, fit in
    the body and have a type byte below 128, and the last node must end at the end
    of the file. None when the body is not raw nodes."""
    if len(d) < 12:
        return None
    start = int.from_bytes(d[8:12], "big") + int.from_bytes(d[0:4], "big")
    if start + 12 > len(d) or d[start + 8:start + 12] != bytes.fromhex("a42c7905"):
        return None
    floor = header_len(d, start)
    off = start
    while off < len(d):
        size = int.from_bytes(d[off:off + 4], "little")
        if off + floor > len(d) or size < floor or off + size > len(d) or d[off + 25] > 127:
            return True
        off += size
    return False


def untagged(d):
    """The raw-node document `d` with one type-76 node's OSType tag broken at every
    header length vwx-export knows (56, 72, 80). The size chain is unchanged. vwx-export widens a
    56- or 72-byte layout only when every type-76 node carries the tag, so it walks
    this body with the 80-byte floor. The walk stops at the first node below 80
    bytes, and every command that reads the body must exit 2."""
    b = bytearray(d)
    off = int.from_bytes(d[8:12], "big") + int.from_bytes(d[0:4], "big")
    while off + 26 <= len(d):
        size = int.from_bytes(d[off:off + 4], "little")
        if size < 26:
            break
        if d[off + 25] == 76:
            for h in (56, 72, 80):
                if h < size:
                    b[off + h] = 0
            return bytes(b)
        off += size
    return None


def flip5(d, at):
    """`d` with bit 5 of byte `at` flipped. For cut-layer, the caller picks a byte
    after which the node chain breaks and a layer record (td31) before the
    break has no name: dxf stops on the layer record, and it must exit 2 for
    the broken chain. For owner-cycle, a byte after which a node names an address
    its own owner chain holds: dxf leaves that node out and exits 2."""
    b = bytearray(d)
    b[at] ^= 0x20
    return bytes(b)


def torn_layer(d):
    """The raw-node document `d` zero-filled from 30 bytes into its first layer
    record (td31) to the end of the file. The length at 0x54 is unchanged.
    The chain breaks after that record, and the record has no readable name."""
    off = int.from_bytes(d[8:12], "big") + int.from_bytes(d[0:4], "big")
    while off + 26 <= len(d):
        size = int.from_bytes(d[off:off + 4], "little")
        if size < 26:
            break
        if d[off + 25] == 31:
            return d[:off + 30] + bytes(len(d) - off - 30)
        off += size
    return None


def expected(kind, path):
    """The allowed exit statuses per command for one input, as a dict of sets.

    missing, directory, empty     1 everywhere
    a cut below 0x58 bytes        1 everywhere: the length field is not in the file.
                                  sections 0 from 24 bytes, its own minimum
    a cut at 0x58 bytes or more   2 everywhere: the length at 0x54 is the seed's
    length intact, raw-node body  info, sections 0. decode, list, dump, dxf 2 when
                                  chain_breaks(), else decode, list, dump 0 and
                                  dxf 0 or 1 (1: the td33 list is damaged)
    length intact, other body     info, sections 0. decode, list, dump 0 or 2,
                                  dxf 0, 1 or 2, and agree() must hold
    cut-layer, torn-layer         info, sections 0. decode, list, dump, dxf 2
    owner-cycle                   info, sections 0, dxf 2. decode, list, dump 0 or 2:
                                  they read the chain, not the owner addresses
    a seed with 16 bytes appended 2 everywhere: the length at 0x54 is the seed's
    """
    if kind == "intact":
        return {c: {0} for c in CHECK_CMDS}
    if kind in ("missing", "directory", "empty"):
        return {c: {1} for c in CHECK_CMDS}
    d = open(path, "rb").read()
    if kind.endswith("-append"):
        return {c: {2} for c in CHECK_CMDS}
    if kind.endswith("-trunc"):
        if len(d) >= 0x58:
            return {c: {2} for c in CHECK_CMDS}
        return {c: {0} if c == "sections" and len(d) >= 24 else {1} for c in CHECK_CMDS}
    want = {"info": {0}, "sections": {0}}
    if kind in ("cut-layer", "torn-layer"):
        want.update({c: {2} for c in BODY_CMDS})
        return want
    if kind == "owner-cycle":
        want.update({"decode": {0, 2}, "list": {0, 2}, "dump": {0, 2}, "dxf": {2}})
        return want
    broken = chain_breaks(d)
    if broken is True:
        want.update({c: {2} for c in BODY_CMDS})
    elif broken is False:
        want.update({"decode": {0}, "list": {0}, "dump": {0}, "dxf": {0, 1}})
    else:
        want.update({"decode": {0, 2}, "list": {0, 2}, "dump": {0, 2}, "dxf": {0, 1, 2}})
    return want


def agree(got):
    """decode, list and dump read the same body, so they exit alike, and dxf exits
    2 exactly when decode does."""
    if "decode" not in got:
        return True
    return (got["decode"] == got["list"] == got["dump"]
            and (got["dxf"] == 2) == (got["decode"] == 2))


def opt(name, default=None):
    return sys.argv[sys.argv.index(name) + 1] if name in sys.argv else default


def main():
    binary, tag = sys.argv[1], sys.argv[2]
    if not opt("--raw") or not opt("--snappy"):
        sys.exit("fuzz: --raw and --snappy name the seeds; see the usage at the top of fuzz.py")
    seeds = {"raw": opt("--raw"), "snappy": opt("--snappy")}
    intact = list(dict.fromkeys(list(seeds.values()) + [sys.argv[i + 1] for i, a in enumerate(sys.argv) if a == "--intact"]))
    flips = int(sys.argv[sys.argv.index("--flips") + 1]) if "--flips" in sys.argv else 40
    check = "--check" in sys.argv
    base = sys.argv[sys.argv.index("--out") + 1] if "--out" in sys.argv else None
    cmds = CHECK_CMDS if check else CMDS
    work = os.path.join(base or os.path.join(HERE, "out"), f"fuzz-{tag}")
    os.makedirs(work, exist_ok=True)
    cases = [("missing", os.path.join(work, "does-not-exist.vwx")), ("directory", work)]
    empty = os.path.join(work, "empty.vwx")
    open(empty, "wb").close()
    cases.append(("empty", empty))
    rng = random.Random(1)
    for kind, seed in seeds.items():
        d = open(seed, "rb").read()
        cuts = [1, 12, 23, 24, 60, 87, 147, 148, 200, 2600] + [int(len(d) * f) for f in (0.01, 0.1, 0.25, 0.5, 0.75, 0.9, 0.99)] + [len(d) - 4, len(d) - 1]
        for c in cuts:
            p = os.path.join(work, f"{kind}-trunc-{c}.vwx")
            open(p, "wb").write(d[:c])
            cases.append((f"{kind}-trunc", p))
        for i in range(flips):
            b = bytearray(d)
            for _ in range(16):
                b[rng.randrange(0xa00, len(b))] = rng.randrange(256)
            p = os.path.join(work, f"{kind}-flip-{i}.vwx")
            open(p, "wb").write(b)
            cases.append((f"{kind}-flip", p))
    unpacked = opt("--unpacked", "")
    if check:
        cases += [("intact", p) for p in dict.fromkeys(intact + [unpacked])]
        p = os.path.join(work, "raw-untagged.vwx")
        open(p, "wb").write(untagged(open(seeds["raw"], "rb").read()))
        cases.append(("raw-untagged", p))
        for kind in ("cut-layer", "owner-cycle"):
            if opt("--" + kind):
                p = os.path.join(work, kind + ".vwx")
                open(p, "wb").write(flip5(open(seeds["snappy"], "rb").read(), int(opt("--" + kind))))
                cases.append((kind, p))
        p = os.path.join(work, "torn-layer.vwx")
        open(p, "wb").write(torn_layer(open(seeds["raw"], "rb").read()))
        cases.append(("torn-layer", p))
        for kind, seed in seeds.items():
            p = os.path.join(work, f"{kind}-append.vwx")
            open(p, "wb").write(open(seed, "rb").read() + bytes(16))
            cases.append((f"{kind}-append", p))
    if check and not os.path.exists(unpacked):
        sys.exit("fuzz: --check needs --unpacked, a raw-node copy of a Snappy document; unpack.py makes one")
    if os.path.exists(unpacked):
        d = open(unpacked, "rb").read()
        start = int.from_bytes(d[8:12], "big") + int.from_bytes(d[0:4], "big")
        nodes, off = [], start
        while off + 26 <= len(d):
            size = int.from_bytes(d[off:off + 4], "little")
            if size < 26 or off + size > len(d):
                break
            nodes.append(off)
            off += size
        for i in range(flips):
            b = bytearray(d)
            at = rng.choice(nodes)
            field = ("size", "type", "owner")[i % 3]
            if field == "size":
                b[at:at + 4] = rng.choice([0, 1, 25, 26, 79, 80, 0xffffffff, rng.randrange(1 << 32)]).to_bytes(4, "little")
            elif field == "type":
                b[at + 25] = rng.randrange(256)
            else:
                b[at + 0x26:at + 0x2e] = rng.randbytes(8)
            p = os.path.join(work, f"node-{field}-{i}.vwx")
            open(p, "wb").write(b)
            cases.append((f"node-{field}", p))
    rows = []
    bad = []
    for kind, p in cases:
        got = {}
        want = expected(kind, p) if check else {}
        for cmd in cmds:
            argv = [binary, cmd, p] + ([os.path.join(work, "o.dxf")] if cmd == "dxf" else [])
            if cmd == "list":
                argv = [binary, "decode", p, "--list"]
            if cmd == "dump":
                argv = [binary, "decode", p, "--dump=" + os.path.join(work, "o.bin")]
            try:
                r = subprocess.run(argv, capture_output=True, timeout=60)
                rc, err = r.returncode, r.stderr.decode("utf-8", "replace")
            except subprocess.TimeoutExpired:
                rc, err = "timeout", ""
            first = next((l for l in err.splitlines() if "panic" in l or l.startswith("vwx-export:")), "")
            if rc == 0:
                outcome = "ok"
            elif rc == "timeout":
                outcome = "timeout"
            elif rc < 0:
                outcome = f"signal{-rc}"
            else:
                outcome = f"exit{rc}"
            row = (kind, os.path.basename(p), cmd, outcome, first.strip()[:160])
            if check:
                got[cmd] = rc
                ok = rc in want[cmd]
                row += ("/".join(map(str, sorted(want[cmd]))), "ok" if ok else "MISMATCH")
                if not ok:
                    bad.append(row)
            rows.append(row)
        if check and kind != "owner-cycle" and not agree(got):
            row = (kind, os.path.basename(p), "agree", str(got), "", "decode, list and dxf disagree", "MISMATCH")
            bad.append(row)
            rows.append(row)
    tsv = os.path.join(base, f"fuzz-{tag}.tsv") if base else os.path.join(HERE, "raw", f"fuzz-{tag}.tsv")
    with open(tsv, "w", encoding="utf-8") as f:
        f.write("kind\tinput\tcmd\toutcome\tmessage" + ("\texpected\tverdict" if check else "") + "\n")
        for r in rows:
            f.write("\t".join(map(str, r)) + "\n")
    summ = collections.Counter((r[0], r[2], r[3]) for r in rows)
    for k in sorted(summ):
        print(*k, summ[k], sep="\t")
    msgs = collections.Counter((r[2], r[4]) for r in rows if "panic" in r[4] or r[3].startswith("signal"))
    for (cmd, m), n in msgs.most_common():
        print("crash", cmd, n, m, sep="\t")
    if check:
        for r in bad:
            print("MISMATCH", *r[:5], "expected " + r[5], sep="\t")
        print(f"fuzz: {len(rows) - len(bad)} of {len(rows)} runs as expected, {len(bad)} mismatched")
        sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
