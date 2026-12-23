"""Prints what Kaiji.exe is built from on this PC, each with its version: Python, the packages of
Kaiji.Windows/requirements.txt with everything they bring along on this Python, PyInstaller, and
the libraries inside them that THIRD_PARTY_NOTICES.md names too (Qt, libpq, OpenSSL).

    python .claude/skills/release/scripts/built_with.py

A package that is not installed is listed as MISSING: a build without it leaves it out of the exe.
Needs the packaging package, which comes with PyInstaller.
"""
import pathlib
import platform
import re
import ssl
from importlib import metadata

from packaging.requirements import Requirement
from packaging.utils import canonicalize_name

ROOT = pathlib.Path(__file__).resolve().parents[4]      # from .claude/skills/release/scripts


def packages():
    """{name: version, or None when it isn't installed} of requirements.txt's packages and all
    that those need here: a package may need others only on Windows, or only on an older Python."""
    lines = (ROOT / "Kaiji.Windows" / "requirements.txt").read_text(encoding="utf-8").splitlines()
    queue = [Requirement(line.split("#")[0]) for line in lines if line.split("#")[0].strip()]
    found, seen = {}, set()
    while queue:
        need = queue.pop()
        key = (canonicalize_name(need.name), frozenset(need.extras))
        if key in seen:
            continue
        seen.add(key)
        try:
            package = metadata.distribution(need.name)
        except metadata.PackageNotFoundError:
            found[need.name] = None
            continue
        found[package.metadata["Name"]] = package.version
        for text in package.requires or []:
            needed = Requirement(text)
            if needed.marker is None or any(needed.marker.evaluate({"extra": e}) for e in need.extras or {""}):
                queue.append(needed)
    return found


def libraries():
    """(name, version) of the libraries inside the packages, for those that are installed."""
    yield "OpenSSL, Python's own", ssl.OPENSSL_VERSION.split()[1]
    try:
        from PySide6.QtCore import qVersion
        yield "Qt", qVersion()
    except ImportError:
        pass
    try:
        import psycopg
        import psycopg_binary
    except ImportError:
        return
    number = psycopg.pq.version()                        # 180004 is 18.4
    yield "libpq", f"{number // 10000}.{number % 10000}"
    folder = pathlib.Path(psycopg_binary.__file__).parent.parent / "psycopg_binary.libs"
    for library in folder.glob("libcrypto*.dll"):        # it says its version in itself
        version = re.search(rb"OpenSSL (\d+\.\d+\.\d+)", library.read_bytes())
        yield "OpenSSL, psycopg-binary's", version[1].decode() if version else "?"


def main():
    rows = [("Python", platform.python_version())]
    rows += sorted(packages().items(), key=lambda row: row[0].lower())
    try:
        rows.append(("pyinstaller", metadata.version("pyinstaller")))
    except metadata.PackageNotFoundError:
        rows.append(("pyinstaller", None))
    rows += libraries()
    for name, version in rows:
        print(f"{name:<30}{version or 'MISSING'}")
    return 1 if any(version is None for _, version in rows) else 0


if __name__ == "__main__":
    raise SystemExit(main())
