"""Path of the ODA File Converter executable, and a call that runs it one at a time.

$ODA names the executable. The default is $HOME/bin/oda, for a wrapper that runs ODA File Converter
under `xvfb-run -a` on a machine without a display.

run() holds an exclusive lock on $VWX_TMP_DEFAULT/oda.lock (or the temp folder) while ODA runs.
Callers may run ODA from several processes at once, and `xvfb-run -a` can pick one display for two
calls that start together, after which one of them fails.
"""
import os
import subprocess
import tempfile


def converter():
    return os.environ.get("ODA") or os.path.join(os.path.expanduser("~"), "bin", "oda")


def run(args, **kwargs):
    """subprocess.run([converter()] + args, **kwargs), with no other ODA call running."""
    import fcntl  # POSIX only; importing this module must work on Windows, where ODA is not run

    lock = os.path.join(os.environ.get("VWX_TMP_DEFAULT") or tempfile.gettempdir(), "oda.lock")
    with open(lock, "a", encoding="utf-8") as fh:
        fcntl.flock(fh, fcntl.LOCK_EX)
        return subprocess.run([converter()] + list(args), **kwargs)
