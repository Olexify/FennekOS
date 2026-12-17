#!/usr/bin/python3
"""Fennek OS change to notification pop-ups, applied to Fedora's source during the image build (build.sh): a rounded
card with its own frame and shadow (branding/make-notification-frame.py), laid out by DelegatePopup.qml next to
this file, with even buttons and closer to the corner of the screen. The volume and brightness pop-up gets the same
card (OsdItem.qml).

If a new Plasma version changed a piece looked for, the build stops here with the piece named.

  patch.py PLASMA_WORKSPACE_SOURCE_DIR
"""
import pathlib, re, sys

d = pathlib.Path(sys.argv[1]) / "applets" / "notifications"


def edit(name, *pairs):
    t = (d / name).read_text(encoding="utf-8")
    for old, new in pairs:
        assert t.count(old) == 1, f"{name}: expected 1 of: {old[:80]!r}"
        t = t.replace(old, new)
    (d / name).write_text(t, encoding="utf-8")


# The card replaces Plasma's: what it is given and what it uses must still be there.
old = (d / "delegates/DelegatePopup.qml").read_text(encoding="utf-8")
assert set(re.findall(r"required property (.+)", old)) <= {"real shadowExtent"}, "DelegatePopup.qml: is given other things now"
uses = (d / "components/ModelInterface.qml").read_text(encoding="utf-8")
new = (pathlib.Path(__file__).parent / "DelegatePopup.qml").read_text(encoding="utf-8")
for p in set(re.findall(r"delegateRoot\.modelInterface\.(\w+)", new)):
    assert re.search(rf"(property .*|signal )\b{p}\b", uses), f"ModelInterface.qml: no {p} any more"
(d / "delegates/DelegatePopup.qml").write_text(new, encoding="utf-8")

edit("notificationwindow.cpp", ("    : PlasmaQuick::PlasmaWindow()\n", '    : PlasmaQuick::PlasmaWindow(QStringLiteral("fennek/notification"))\n'))
# The card has its space on all four sides (Plasma's close button touched the top edge).
edit("NotificationPopup.qml", ("topMargin: notificationPopup.modelInterface.closable || notificationPopup.modelInterface.dismissable || notificationPopup.modelInterface.configurable ? -notificationPopup.topPadding : 0", "topMargin: 0"))
edit("global/Globals.qml",
     (": Kirigami.Units.gridUnit * 18\n", ": Kirigami.Units.gridUnit * 20\n"),
     ("property int popupEdgeDistance: Kirigami.Units.gridUnit * 2\n", "property int popupEdgeDistance: Kirigami.Units.largeSpacing * 2\n"),
     ("Kirigami.Units.smallSpacing : Kirigami.Units.gridUnit\n", "Kirigami.Units.smallSpacing : Kirigami.Units.smallSpacing * 3\n"))
# Buttons: one even row over the whole card.
edit("components/ActionContainer.qml",
     ("""        spacing: 0

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
        }
""", """        spacing: Kirigami.Units.smallSpacing * 2
        uniformCellSizes: actionRepeater.count < 4
"""),
     ("""                Layout.maximumWidth: implicitWidth
                Layout.leftMargin: index > 0 ? Kirigami.Units.smallSpacing : 0

                flat: false
""", """
                leftPadding: Kirigami.Units.smallSpacing * 3
                rightPadding: leftPadding
                topPadding: 0
                bottomPadding: 0
                background: Rectangle {
                    implicitHeight: 34
                    radius: 8
                    color: Qt.alpha(Kirigami.Theme.textColor, parent.down ? 0.22 : parent.hovered ? 0.16 : 0.09)
                    border.width: parent.visualFocus ? 2 : 0
                    border.color: Kirigami.Theme.focusColor
                }
"""))
# The preview of a file lies on a rounded plate; Plasma's blurred copy of it ran to the card's square edges.
t = (d / "components/ThumbnailStrip.qml").read_text(encoding="utf-8")
t, n = re.subn(r"    FastBlur \{\n        id: previewBackground\n.*?\n    \}\n", """    Rectangle {
        id: previewBackground
        anchors.fill: parent
        radius: 8
        color: Qt.alpha(Kirigami.Theme.textColor, 0.07)
    }
""", t, count=1, flags=re.S)
assert n == 1, "ThumbnailStrip.qml: the blurred background moved"
(d / "components/ThumbnailStrip.qml").write_text(t, encoding="utf-8")

# Volume, brightness and the like.
osd = pathlib.Path(sys.argv[1]) / "shell"
new = (pathlib.Path(__file__).parent / "OsdItem.qml").read_text(encoding="utf-8")
asked = set(re.findall(r"osd\.(\w+)\n", (osd / "qml/Osd.qml").read_text(encoding="utf-8")))
assert {"osdValue", "icon"} <= asked, "Osd.qml: passes things on another way now"
for p in asked:
    assert re.search(rf"property \w+ {p}\b", new), f"OsdItem.qml: no {p}, Plasma sets it now"
(osd / "qml/OsdItem.qml").write_text(new, encoding="utf-8")
edit("../../shell/osdwindow.cpp", ("OsdWindow::OsdWindow()\n{", 'OsdWindow::OsdWindow()\n    : PlasmaQuick::PlasmaWindow(QStringLiteral("fennek/notification"))\n{'))
