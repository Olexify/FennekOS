#!/usr/bin/python3
"""Fennek OS change to the first-run wizard (Plasma Setup), applied to Fedora's source during the image build (build.sh):
its first screen says "Welcome to Fennek OS", with the fox and Fennek's night wallpaper. The stock one welcomes to
"Plasma Desktop" and looks for a picture this system doesn't have there.

The sentence keeps its own translations: only the name inside is swapped. If a new version changed a piece looked for,
the build stops here with the piece named.

  patch.py PLASMA_SETUP_SOURCE_DIR      (the unpacked source package lies next to it)
"""
import pathlib, re, subprocess, sys

src = pathlib.Path(sys.argv[1])
for p in re.findall(r"^Patch\d*:\s*(\S+)", (src.parent / "plasma-setup.spec").read_text(encoding="utf-8"), re.M):
    with open(src.parent / p.rsplit("/", 1)[-1], "rb") as f:
        subprocess.run(["patch", "-p1", "--no-backup-if-mismatch", "-d", str(src)], stdin=f, check=True)

page = src / "src/qml/LandingComponent.qml"
t = page.read_text(encoding="utf-8")


def change(pattern, new):
    global t
    t, n = re.subn(pattern, lambda m: new, t, flags=re.S | re.M)
    assert n == 1, f"LandingComponent.qml: expected 1 of: {pattern!r}, found {n}"


change(r"^        source: \{\n.*?^        \}\n",
       '        source: "file:///usr/share/wallpapers/Fennek/contents/images_dark/3840x2160.jpg"\n')
change(r'i18n\("Welcome to<br/><b>Plasma Desktop</b>"\)',
       'i18n("Welcome to<br/><b>Plasma Desktop</b>").replace("Plasma Desktop", InitialStartUtil.distroName)')
change(r"^            Label \{\n(?=                Layout\.fillWidth: true\n                text: Kirigami\.Settings\.isMobile)",
       """            Kirigami.Icon {
                source: "fennek"
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: Kirigami.Units.gridUnit * 7
                Layout.preferredHeight: Kirigami.Units.gridUnit * 7
            }

            Label {
""")
change(r'^                icon\.name: "plasma-symbolic"\n', "")
change(r"^                id: poweredBy\n", "                id: poweredBy\n                visible: false   // the name stands above already\n")
page.write_text(t, encoding="utf-8")
