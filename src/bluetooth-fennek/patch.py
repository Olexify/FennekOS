#!/usr/bin/python3
"""Fennek OS change to the Bluetooth panel, applied to Fedora's source during the image build (build.sh): every device on
its own card, the connected ones in soft violet; the switch and "Pair Device" as tiles below (Toolbar.qml).

If a new Plasma version changed a piece looked for, the build stops here with the piece named.

  patch.py BLUEDEVIL_SOURCE_DIR
"""
import pathlib, re, shutil, sys

d = pathlib.Path(sys.argv[1]) / "src/applet"
here = pathlib.Path(__file__).parent


def edit(name, *pairs):
    t = (d / name).read_text(encoding="utf-8")
    for old, new in pairs:
        assert t.count(old) == 1, f"{name}: expected 1 of: {old[:80]!r}"
        t = t.replace(old, new)
    (d / name).write_text(t, encoding="utf-8")


# Our Toolbar.qml replaces Plasma's: it must be given the same things, and have no new button we'd drop unseen.
old = (d / "qml/Toolbar.qml").read_text(encoding="utf-8")
props = lambda t: set(re.findall(r"^    required property \S+ (\w+)", t, re.M))
assert props(old) == props((here / "Toolbar.qml").read_text(encoding="utf-8")), "Toolbar.qml: is given other things now"
assert set(re.findall(r"id: (\w+(?:Button|Switch))", old)) == {"onSwitch", "addDeviceButton", "moreActionsButton", "configureButton"}, "Toolbar.qml: other buttons now"
shutil.copy(here / "Toolbar.qml", d / "qml/Toolbar.qml")
shutil.copy(here / "../network-fennek/PanelTile.qml", d / "qml/PanelTile.qml")
edit("CMakeLists.txt", ("        qml/Toolbar.qml\n", "        qml/PanelTile.qml\n        qml/Toolbar.qml\n"))
edit("qml/FullRepresentation.qml",
     ("    header: Toolbar {\n", "    footer: Toolbar {\n"),
     ("        visible: BluezQt.Manager.adapters.length > 0\n", "        visible: BluezQt.Manager.adapters.length > 0 || BluezQt.Manager.bluetoothBlocked\n"),
     ("            spacing: Kirigami.Units.smallSpacing\n", "            spacing: Kirigami.Units.smallSpacing * 1.5\n"),
     ("            section.delegate: PlasmaExtras.ListSectionHeader {\n", """            section.delegate: PlasmaComponents3.Label {
                leftPadding: Kirigami.Units.smallSpacing
                topPadding: Kirigami.Units.largeSpacing
                bottomPadding: Kirigami.Units.smallSpacing
                font: Kirigami.Theme.smallFont
                opacity: 0.75
"""),
     ("            highlight: PlasmaExtras.Highlight {}\n", """            highlight: Rectangle {
                radius: 10
                color: Qt.alpha(Kirigami.Theme.textColor, 0.06)
            }
"""))
edit("qml/DeviceItem.qml", ("    icon: model.Icon\n", '    icon: model.Icon + "-symbolic"\n'), ("    customExpandedViewContent: Component {\n", """    // Only on the row under the pointer, the one opened and the connected ones.
    defaultActionButtonVisible: ListView.isCurrentItem || expanded || model.Connected || isBusy

    Rectangle {   // the card, violet while connected
        readonly property color tint: root.model.Connected ? Kirigami.Theme.linkColor : Kirigami.Theme.textColor
        z: -1
        anchors.fill: parent
        radius: 10
        color: Qt.alpha(tint, root.model.Connected ? 0.14 : 0.05)
        border.width: 1
        border.color: Qt.alpha(tint, root.model.Connected ? 0.40 : 0.12)
    }

    customExpandedViewContent: Component {
"""))
