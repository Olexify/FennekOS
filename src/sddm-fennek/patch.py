#!/usr/bin/python3
"""Fennek OS change to the sign-in screen's program (SDDM's greeter), applied to Fedora's source during the image build
(build.sh): it no longer quits by itself the moment a sign-in succeeds. Quitting took its compositor down in the same
instant as the switch to the desktop's screen; now and then that switch got lost, the desktop waited 30 seconds, and
60 seconds later the person was signed out again. SDDM itself stops the greeter 5 seconds after the desktop started.

The line is SDDM's own fix (commit da0b64d, not in a release yet); this goes when Fedora's package has it.
The greeter also needs Fedora's patches (Qt 6), so they're applied first, as in the package.

  patch.py SDDM_SOURCE_DIR      (the unpacked source package lies next to it)
"""
import pathlib, re, subprocess, sys

src = pathlib.Path(sys.argv[1])
for p in re.findall(r"^Patch\d*:\s*(\S+)", (src.parent / "sddm.spec").read_text(encoding="utf-8"), re.M):
    with open(src.parent / p.rsplit("/", 1)[-1], "rb") as f:
        subprocess.run(["patch", "-p1", "--no-backup-if-mismatch", "-d", str(src)], stdin=f, check=True)


def change(name, old, new):
    p = src / name
    t = p.read_text(encoding="utf-8")
    assert t.count(old) == 1, f"{name}: expected 1 of: {old!r}"
    p.write_text(t.replace(old, new), encoding="utf-8")


assert "setQuitOnLastWindowClosed" not in (src / "src/greeter/GreeterApp.cpp").read_text(encoding="utf-8"), \
    "SDDM has the fix now: remove src/sddm-fennek and its line in build.sh"
change("src/greeter/GreeterApp.cpp", "    QGuiApplication app(argc, argv);\n",
       "    QGuiApplication app(argc, argv);\n    app.setQuitOnLastWindowClosed(false);\n")
change("CMakeLists.txt", 'option(BUILD_WITH_QT6 "Build with Qt 6" OFF)', 'option(BUILD_WITH_QT6 "Build with Qt 6" ON)')
