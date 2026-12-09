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
# Why the last build() returned None, for the caller to report.
reason = ""


def build(kind):
    """The path of the built "exe" or "lib", or None, with the cause in reason."""
    global reason
    base = os.environ.get("VWX_TMP_DEFAULT")
    zig = os.environ.get("ZIG") or shutil.which("zig")
    reason = ("VWX_TMP_DEFAULT is not set" if not base else "zig not found" if not zig else
              "big-endian host" if sys.byteorder != "little" else
              "%s is missing" % SRC if not os.path.isfile(SRC) else "")
    if reason:
        return None
    with open(SRC, "rb") as fh:
        key = hashlib.sha256(fh.read()).hexdigest()[:16]
    root = os.path.join(base, "cache", "render-raster", key)
    # Windows runs an executable by a name that ends in .exe.
    ext = ".exe" if kind == "exe" and os.name == "nt" else ""
    name = "raster" + ext if kind == "exe" else "libraster" + (".dylib" if sys.platform == "darwin" else ".so")
    out = os.path.join(root, name)
    if os.path.isfile(out):
        return out
    os.makedirs(os.path.dirname(out), exist_ok=True)
    part = "%s.%d%s" % (out[:len(out) - len(ext)], os.getpid(), ext)
    cmd = [zig, "build-exe" if kind == "exe" else "build-lib", SRC, "-O", "ReleaseSafe"]
    if kind != "exe":
        cmd.append("-dynamic")
    env = dict(os.environ, ZIG_GLOBAL_CACHE_DIR=os.path.join(root, "zig-global"),
               ZIG_LOCAL_CACHE_DIR=os.path.join(root, "zig-local"))
    r = subprocess.run(cmd + ["-femit-bin=" + part], cwd=os.path.dirname(out), env=env,
                       stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, check=False)
    if r.returncode != 0 or not os.path.isfile(part):
        err = r.stderr.decode(errors="replace")
        reason = "zig %s of raster.zig failed: %s" % (cmd[1], (err.strip().splitlines() or ["no output"])[0])
        print("raster: zig %s of %s failed, drawing in Python\n%s"
              % (cmd[1], SRC, err), file=sys.stderr)
        return None
    os.replace(part, out)
    return out
