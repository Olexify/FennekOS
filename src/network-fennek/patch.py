#!/usr/bin/python3
"""Fennek OS change to the network panel, applied to Fedora's source during the image build (build.sh): the networks on
top under a search box (Toolbar.qml), Wi-Fi, airplane mode and hotspot as tiles below them (NetTiles.qml), the network
in use on a soft violet card.

If a new Plasma version changed a piece looked for, the build stops here with the piece named.

  patch.py PLASMA_NM_SOURCE_DIR
"""
import pathlib, re, shutil, sys

d = pathlib.Path(sys.argv[1]) / "applet"
here = pathlib.Path(__file__).parent


def edit(name, *pairs):
    t = (d / name).read_text(encoding="utf-8")
    for old, new in pairs:
        assert t.count(old) == 1, f"{name}: expected 1 of: {old[:80]!r}"
        t = t.replace(old, new)
    (d / name).write_text(t, encoding="utf-8")


# Our Toolbar.qml replaces Plasma's: it must offer the same things, and have no new button we'd drop unseen.
old = (d / "Toolbar.qml").read_text(encoding="utf-8")
new = (here / "Toolbar.qml").read_text(encoding="utf-8")
names = re.findall(r"^    (?:readonly )?property \w+ (\w+)", old, re.M)
assert set(names) <= set(re.findall(r"property \w+ (\w+)", new)), f"Toolbar.qml: offers other things now: {names}"
assert set(re.findall(r"id: (\w+Button)", old)) == {"wifiSwitchButton", "wwanSwitchButton", "planeModeSwitchButton", "hotspotButton", "openEditorButton"}, "Toolbar.qml: other buttons now"
for f in ("Toolbar.qml", "NetTiles.qml", "PanelTile.qml"):
    shutil.copy(here / f, d / f)
edit("CMakeLists.txt", ("        PopupDialog.qml\n", "        NetTiles.qml\n        PanelTile.qml\n        PopupDialog.qml\n"))
edit("PopupDialog.qml", ("import org.kde.plasma.components as PlasmaComponents3\n", "import org.kde.kirigami as Kirigami\nimport org.kde.plasma.components as PlasmaComponents3\n"), ("    Connections {\n        target: full.nmHandler\n", """    footer: PlasmaExtras.PlasmoidHeading {
        position: PlasmaExtras.PlasmoidHeading.Footer
        visible: stack.depth === 1 && mainWindow.airplaneModeAvailable
        contentItem: NetTiles {}
        topPadding: Kirigami.Units.smallSpacing * 2
        bottomPadding: Kirigami.Units.smallSpacing * 2
        leftPadding: Kirigami.Units.smallSpacing * 2
        rightPadding: Kirigami.Units.smallSpacing * 2
    }

    Connections {
        target: full.nmHandler
"""))
edit("ConnectionListPage.qml", ("            section.delegate: PlasmaExtras.ListSectionHeader {\n", """            section.delegate: PlasmaComponents3.Label {
                leftPadding: Kirigami.Units.smallSpacing
                topPadding: Kirigami.Units.largeSpacing
                bottomPadding: Kirigami.Units.smallSpacing
                font: Kirigami.Theme.smallFont
                opacity: 0.75
"""), ("            highlight: PlasmaExtras.Highlight { }\n", """            highlight: Rectangle {
                radius: 10
                color: Qt.alpha(Kirigami.Theme.textColor, 0.08)
            }
"""))
edit("ConnectionItem.qml", ("    customExpandedViewContent: detailsComponent\n\n", """    customExpandedViewContent: detailsComponent
    // Only on the row under the pointer, the one opened and the network in use.
    defaultActionButtonVisible: ListView.isCurrentItem || expanded || model.ConnectionState !== PlasmaNM.Enums.Deactivated

    // The network in use.
    Rectangle {
        z: -1
        anchors.fill: parent
        visible: connectionItem.model.ConnectionState === PlasmaNM.Enums.Activated
        radius: 10
        color: Qt.alpha(Kirigami.Theme.linkColor, 0.14)
        border.width: 1
        border.color: Qt.alpha(Kirigami.Theme.linkColor, 0.40)
    }

"""))
