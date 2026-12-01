"""Build raster.zig on first use, under $VWX_TMP_DEFAULT/cache/render-raster/<sha256 of the source>.

tools/render-dxf.py runs the executable. tools/lib/solid-visual/render.py loads the shared
library through ctypes. With VWX_TMP_DEFAULT unset, or without zig, build() returns None and
both draw in Python.
"""
import hashlib
import os
import shutil
import subprocess
import sys

SRC = os.path.join(os.path.dirname(os.path.abspath(__file__)), "raster.zig")


def build(kind):
    """The path of the built "exe" or "lib", or None."""
    base = os.environ.get("VWX_TMP_DEFAULT")
    zig = os.environ.get("ZIG") or shutil.which("zig")
    if not base or not zig or sys.byteorder != "little" or not os.path.isfile(SRC):
        return None
    with open(SRC, "rb") as fh:
        key = hashlib.sha256(fh.read()).hexdigest()[:16]
    root = os.path.join(base, "cache", "render-raster", key)
    name = "raster" if kind == "exe" else "libraster" + (".dylib" if sys.platform == "darwin" else ".so")
    out = os.path.join(root, name)
    if os.path.isfile(out):
        return out
    os.makedirs(os.path.dirname(out), exist_ok=True)
    part = "%s.%d" % (out, os.getpid())
    cmd = [zig, "build-exe" if kind == "exe" else "build-lib", SRC, "-O", "ReleaseSafe"]
    if kind != "exe":
        cmd.append("-dynamic")
    env = dict(os.environ, ZIG_GLOBAL_CACHE_DIR=os.path.join(root, "zig-global"),
               ZIG_LOCAL_CACHE_DIR=os.path.join(root, "zig-local"))
    r = subprocess.run(cmd + ["-femit-bin=" + part], cwd=os.path.dirname(out), env=env,
                       stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, check=False)
    if r.returncode != 0 or not os.path.isfile(part):
        print("raster: zig %s of %s failed, drawing in Python\n%s"
              % (cmd[1], SRC, r.stderr.decode(errors="replace")), file=sys.stderr)
        return None
    os.replace(part, out)
    return out
