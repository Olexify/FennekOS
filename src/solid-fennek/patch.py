#!/usr/bin/python3
"""Fennek OS change to Solid (KDE's list of drives), applied to Fedora's source during the image build (build.sh): the
system's own read-only layer, mounted at /, isn't listed as a drive. It stood in Files' sidebar without a name and
always full; the disk your files live on is "Local Disk" on the Home page.

If a new Solid changed the piece looked for, the build stops here with the piece named.

  patch.py SOLID_SOURCE_DIR
"""
import pathlib, sys

p = pathlib.Path(sys.argv[1]) / "src/solid/devices/backends/fstab/fstabstorageaccess.cpp"
t = p.read_text(encoding="utf-8")
old = """(fsIsOverlay && m_filePath != QLatin1String("/") && !inUserPath)"""
assert t.count(old) == 1, f"fstabstorageaccess.cpp: expected 1 of: {old!r}"
p.write_text(t.replace(old, "(fsIsOverlay && !inUserPath)"), encoding="utf-8")
