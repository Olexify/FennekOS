#!/usr/bin/python3
"""Fennek OS change to the sound panel, applied to Fedora's source during the image build (build.sh): every device and
app on its own rounded card, the device in use on a violet one, a click anywhere on a card picks that device, Devices
and Applications as a soft pill instead of an underline, no lines between the groups.

If a new Plasma version changed a piece looked for, the build stops here with the piece named.

  patch.py PLASMA_PA_SOURCE_DIR
"""
import pathlib, sys

d = pathlib.Path(sys.argv[1]) / "applet"


def edit(name, *pairs):
    t = (d / name).read_text(encoding="utf-8")
    for old, new, *n in pairs:
        n = n[0] if n else 1
        assert t.count(old) == n, f"{name}: expected {n} of: {old[:80]!r}"
        t = t.replace(old, new)
    (d / name).write_text(t, encoding="utf-8")


edit("ListItemBase.qml",
     ("    background.visible: highlighted\n", """    readonly property bool inUse: defaultButton.visible && defaultButton.checked
    leftInset: Kirigami.Units.smallSpacing * 2
    rightInset: leftInset
    topInset: 0
    bottomInset: 0
    leftPadding: leftInset + Kirigami.Units.smallSpacing * 2
    rightPadding: leftPadding
    topPadding: Kirigami.Units.smallSpacing * 1.5
    bottomPadding: topPadding
    background: Rectangle {
        objectName: "fennekSoundCard"
        radius: 10
        color: item.inUse || item.highlighted ? Qt.alpha(Kirigami.Theme.linkColor, 0.15)
            : Qt.alpha(Kirigami.Theme.textColor, item.hovered && defaultButton.visible ? 0.10 : 0.05)
        border.width: 1
        border.color: item.activeFocus ? Kirigami.Theme.focusColor
            : item.inUse || item.highlighted ? Qt.alpha(Kirigami.Theme.linkColor, 0.42) : Qt.alpha(Kirigami.Theme.textColor, 0.12)
        Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration } }
    }
    onClicked: if (defaultButton.visible) setAsDefault()
"""),
     # The name above, the slider below it over the card's whole width (was indented under the round button).
     ("""                    Layout.leftMargin: (item.ListView.view.otherViewHasRadioButtons && !item.isStream)
                        ? (defaultButton.Layout.leftMargin - Layout.margins) + defaultButton.indicator.width + defaultButton.spacing
                        : Layout.margins
""", "                    Layout.leftMargin: Math.round((muteButton.width - muteButton.iconSize) / 2)\n"),
     ("""                    Layout.leftMargin:  (defaultButton.visible  ||  (item.ListView.view.otherViewHasRadioButtons && !item.isStream))
                        ? defaultButton.indicator.width + defaultButton.spacing : Layout.margins
""", ""))

t = (d / "main.qml").read_text(encoding="utf-8")   # the line between one output and one input: the cards part them
a = t.index('                    KSvg.SvgItem {\n                        imagePath: "widgets/line"\n')
b = t.index("                    PlasmaExtras.ListSectionHeader {\n                        id: lowerSectionHeader\n")
assert a < b and b - a < 900, "main.qml: the line between the lists moved"
(d / "main.qml").write_text(t[:a] + t[b:], encoding="utf-8")

edit("main.qml",
     ("                    PlasmaExtras.ListSectionHeader {\n", """                    PC3.Label {
                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                        font.weight: Font.DemiBold
                        opacity: 0.75
                        bottomPadding: Kirigami.Units.smallSpacing
""", 2),
     ("                        topPadding: Kirigami.Units.mediumSpacing\n", "                        topPadding: Kirigami.Units.largeSpacing\n"),
     ("                        topPadding: Kirigami.Units.smallSpacing\n", "                        topPadding: Kirigami.Units.largeSpacing\n"),
     ("                        leftPadding: !mirrored ? 2 * Kirigami.Units.smallSpacing : padding // extra spacing to align with icon/label/radiobutton\n", "                        leftPadding: Kirigami.Units.smallSpacing * 3\n", 2),
     ("                        rightPadding: mirrored ? 2 * Kirigami.Units.smallSpacing : padding\n", "                        rightPadding: leftPadding\n", 2),
     ("                        interactive: false\n", "                        interactive: false\n                        spacing: Kirigami.Units.smallSpacing * 1.5\n", 2),
     ("""                        highlight: PlasmaExtras.Highlight {
                            visible: upperSection.activeFocus
                        }
""", "                        // the card itself shows the keyboard's place\n"),
     ("""                        highlight: PlasmaExtras.Highlight {
                            visible: lowerSection.activeFocus
                        }
""", ""),
     ("                    id: layout\n                    width: parent.width\n", "                    id: layout\n                    width: parent.width\n                    y: upperSectionHeader.visible || lowerSectionHeader.visible ? 0 : Kirigami.Units.smallSpacing * 2\n"),
     ("                contentHeight: layout.implicitHeight\n", "                contentHeight: layout.y + layout.implicitHeight + Kirigami.Units.smallSpacing * 2\n"),
     # Tabs
     ("            // Allow tabbar to touch the header's bottom border\n            bottomPadding: -bottomInset\n", "            bottomPadding: Kirigami.Units.smallSpacing\n"),
     ("""                    id: tabBar
                    Layout.fillWidth: true
                    Layout.fillHeight: true
""", """                    id: tabBar
                    Layout.fillWidth: true
                    Layout.leftMargin: Kirigami.Units.smallSpacing * 2
                    Layout.rightMargin: Kirigami.Units.smallSpacing * 2
                    padding: 2
                    background: Rectangle {
                        radius: height / 2
                        color: Qt.alpha(Kirigami.Theme.textColor, 0.07)
                    }
                    contentItem: ListView {
                        model: tabBar.contentModel
                        currentIndex: tabBar.currentIndex
                        orientation: ListView.Horizontal
                        interactive: false
                        highlightMoveDuration: Kirigami.Units.longDuration
                        highlightResizeDuration: 0
                        highlight: Rectangle {
                            radius: height / 2
                            color: Qt.alpha(Kirigami.Theme.linkColor, 0.18)
                            border.width: 1
                            border.color: Qt.alpha(Kirigami.Theme.linkColor, 0.45)
                        }
                    }
"""))
