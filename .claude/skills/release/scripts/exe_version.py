"""Prints the version a built Kaiji.exe says it is: APP_VERSION of the kaiji_app.config inside it.
That is the version of the working tree when the exe was built, which is not the tree's now if
the exe was built before the version was changed.

    python .claude/skills/release/scripts/exe_version.py dist\\Kaiji\\Kaiji.exe

Needs PyInstaller, which built the exe. Any Python will do, not only the one that built it: the
module is searched as bytes, not loaded.
"""
import re
import sys

from PyInstaller.archive.readers import CArchiveReader

exe = CArchiveReader(sys.argv[1])
modules = exe.open_embedded_archive(next(name for name in exe.toc if name.endswith(".pyz")))
config = modules.extract("kaiji_app.config", raw=True)
found = sorted({version.decode() for version in re.findall(rb"\d+\.\d+\.\d+", config)})
print(" ".join(found) or "no version found")
