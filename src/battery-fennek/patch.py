#!/usr/bin/python3
"""Fennek OS change to the battery panel, applied to Fedora's source during the image build (build.sh): the battery
first with its charge in big figures, then the power modes as tiles (PowerTiles.qml) instead of a slider, then the
switch that keeps the PC awake, each on its own rounded card.

If a new Plasma version changed a piece looked for, the build stops here with the piece named.

  patch.py POWERDEVIL_SOURCE_DIR
"""
import pathlib, shutil, sys

d = pathlib.Path(sys.argv[1]) / "applets/batterymonitor"
here = pathlib.Path(__file__).parent


def edit(name, *pairs):
    t = (d / name).read_text(encoding="utf-8")
    for old, new in pairs:
        assert t.count(old) == 1, f"{name}: expected 1 of: {old[:80]!r}"
        t = t.replace(old, new)
    (d / name).write_text(t, encoding="utf-8")


def cut(name, start, end, new):
    """Replace from start up to (not including) end."""
    t = (d / name).read_text(encoding="utf-8")
    assert t.count(start) == 1 and t.count(end) == 1, f"{name}: no single {start[:60]!r} … {end[:60]!r}"
    a, b = t.index(start), t.index(end)
    assert a < b, f"{name}: {start[:60]!r} comes after {end[:60]!r}"
    (d / name).write_text(t[:a] + new + t[b:], encoding="utf-8")


shutil.copy(here / "PowerTiles.qml", d / "PowerTiles.qml")
edit("CMakeLists.txt", ("        PowerProfileItem.qml\n", "        PowerProfileItem.qml\n        PowerTiles.qml\n"))

for f in ("BatteryItem.qml", "PowerProfileItem.qml", "InhibitionItem.qml"):   # the card
    edit(f, ("    background.visible: highlighted\n", """    leftInset: Kirigami.Units.smallSpacing * 2
    rightInset: leftInset
    topInset: 0
    bottomInset: 0
    leftPadding: leftInset + Kirigami.Units.largeSpacing
    rightPadding: leftPadding
    topPadding: Kirigami.Units.largeSpacing
    bottomPadding: topPadding
    background: Rectangle {
        radius: 10
        color: Qt.alpha(Kirigami.Theme.textColor, 0.05)
        border.width: 1
        border.color: root.highlighted ? Kirigami.Theme.focusColor : Qt.alpha(Kirigami.Theme.textColor, 0.12)
    }
"""))

edit("BatteryItem.qml", ("""                    id: percentLabel
""", """                    id: percentLabel
                    font.pointSize: Kirigami.Theme.defaultFont.pointSize * (root.batteryIsPowerSupply ? 1.6 : 1)
                    font.weight: root.batteryIsPowerSupply ? Font.DemiBold : Font.Normal
"""))

cut("PowerProfileItem.qml", "        PlasmaComponents3.Slider {\n", "        // NOTE Only one of these will be visible", """        PowerTiles {
            id: tiles
            visible: root.profilesAvailable
            Layout.columnSpan: grid.columns
            Layout.fillWidth: true
            Layout.topMargin: Kirigami.Units.smallSpacing
            modes: root.profileData
            active: root.activeProfile
            inhibited: root.inhibited
            onPicked: profile => root.activateProfileRequested(profile)

            Connections {
                target: root
                function onActiveProfileErrorChanged() {
                    if (root.activeProfileError !== "") {
                        powerProfileError.text = i18n("Failed to activate %1 mode", root.activeProfileError);
                        powerProfileError.sendEvent();
                        root.activeProfileError = "";
                    }
                }
            }
        }

""")
cut("PowerProfileItem.qml", "        Kirigami.Icon {\n            source: \"speedometer\"\n", "        PlasmaComponents3.Label {\n            Layout.fillWidth: true\n            Layout.columnSpan: grid.columns - 2\n", "")
t = (d / "PowerProfileItem.qml").read_text(encoding="utf-8")   # no icon column any more: the tiles say it
assert "grid.columns - 2" in t and "grid.columns - 3" not in t
t = t.replace("columnSpan: grid.columns - 1\n", "columnSpan: grid.columns\n").replace("columnSpan: grid.columns - 2\n", "columnSpan: grid.columns - 1\n")
(d / "PowerProfileItem.qml").write_text(t, encoding="utf-8")
edit("PowerProfileItem.qml",
     ("    Keys.forwardTo: [slider]\n", "    Keys.forwardTo: [tiles]\n"),
     ("            id: activeProfileLabel\n", "            id: activeProfileLabel\n            visible: !root.profilesAvailable   // the violet tile says it\n"))

# Batteries first: the modes move from above the list to below it, over the switch.
edit("PopupDialog.qml",
     ("    KeyNavigation.down: batteryRepeater.headerItem\n", "    KeyNavigation.down: batteryRepeater.count > 0 ? batteryRepeater.itemAtIndex(0) : batteryRepeater.footerItem.modes\n"),
     ("            header: Column {\n                width: scrollView.availableWidth\n\n                PowerProfileItem {\n", """            header: Item { height: batteryRepeater.spacing }   // not topMargin: the scroll bar then loops
            footer: Column {
                property alias modes: modes
                width: scrollView.availableWidth
                spacing: batteryRepeater.spacing
                topPadding: batteryRepeater.count > 0 ? spacing : 0
                bottomPadding: spacing

                PowerProfileItem {
                    id: modes
"""),
     ("                    KeyNavigation.up: batteryRepeater.footerItem\n                    KeyNavigation.down: batteryRepeater.count > 0 ? batteryRepeater.itemAtIndex(0) : batteryRepeater.footerItem\n",
      "                    KeyNavigation.up: batteryRepeater.count > 0 ? batteryRepeater.itemAtIndex(batteryRepeater.count - 1) : null\n                    KeyNavigation.down: awake\n"),
     ("batteryRepeater.itemAtIndex(index + 1) : batteryRepeater.footerItem\n", "batteryRepeater.itemAtIndex(index + 1) : batteryRepeater.footerItem.modes\n"))
t = (d / "PopupDialog.qml").read_text(encoding="utf-8")
a = t.index("            footer: InhibitionItem {\n")
b = t.index("\n            }\n", a) + len("\n            }\n")
awake = t[a:b].replace("footer: InhibitionItem {\n", "InhibitionItem {\n                id: awake\n").replace("KeyNavigation.up: batteryRepeater.itemAtIndex(batteryRepeater.count - 1)\n", "KeyNavigation.up: modes\n")
assert "up: modes" in awake
t = t[:a].rstrip() + "\n" + t[b:]
mark = "onActiveFocusChanged: if (activeFocus) scrollView.positionViewAtItem(this)\n                }\n            }\n\n            delegate:"
assert t.count(mark) == 1, "PopupDialog.qml: end of the modes item moved"
t = t.replace(mark, mark.replace("                }\n            }\n", "                }\n\n" + awake + "            }\n"))
(d / "PopupDialog.qml").write_text(t, encoding="utf-8")
