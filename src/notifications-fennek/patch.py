#!/usr/bin/python3
"""Fennek OS change to notification pop-ups, applied to Fedora's source during the image build (build.sh): a rounded
card with its own frame and shadow (branding/make-notification-frame.py), laid out by DelegatePopup.qml next to
this file, with even buttons and closer to the corner of the screen. The volume and brightness pop-up gets the same
card (OsdItem.qml). The taskbar's ^ arrow opens a small grid of icons, as big as its icons need. Removable devices:
every drive on its own card (DriveCard.qml), and "Remove All" with more than one. Media player: a rounded cover, a
round violet Play button, and Shuffle and Repeat smaller than the rest.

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

# Behind the taskbar's ^ arrow: icons only (names on hover), no headline, no empty space. An item opened from there has a way back;
# one opened from the taskbar itself doesn't.
tray = "../systemtray/qml/"
edit(tray + "ExpandedRepresentation.qml",
     ("""    Layout.minimumWidth: Kirigami.Units.gridUnit * 24
    Layout.minimumHeight: Kirigami.Units.gridUnit * 24
""", """    readonly property bool iconsOnly: !systemTrayState.activeApplet
    property bool fromIcons: false
    Layout.minimumWidth: iconsOnly ? hiddenItemsView.wantedWidth : Kirigami.Units.gridUnit * 24
    Layout.minimumHeight: iconsOnly ? hiddenItemsView.wantedHeight : Kirigami.Units.gridUnit * 24
    Layout.maximumWidth: iconsOnly ? hiddenItemsView.wantedWidth : Infinity
    Layout.maximumHeight: iconsOnly ? hiddenItemsView.wantedHeight : Infinity

    Connections {
        target: systemTrayState
        function onExpandedChanged() { popup.fromIcons = systemTrayState.expanded && popup.iconsOnly }
        function onActiveAppletChanged() { if (systemTrayState.expanded && popup.iconsOnly) popup.fromIcons = true }
    }
"""),
     ("        id: plasmoidHeading\n", "        id: plasmoidHeading\n        opacity: 0   // no grey band\n"),
     ("            id: trayHeading\n", "            id: trayHeading\n            visible: !popup.iconsOnly\n"),
     ("systemTrayState.activeApplet.expanded && (popup.hiddenLayout.itemCount > 0)", "systemTrayState.activeApplet.expanded && popup.fromIcons"),
     ("                level: 1\n", "                level: 3\n                font.weight: Font.DemiBold\n"),
     ("            Layout.topMargin: Kirigami.Units.smallSpacing\n            visible: !systemTrayState", "            visible: !systemTrayState"))
edit(tray + "HiddenItemsView.qml",
     ("import org.kde.kirigami as Kirigami\n", "import org.kde.kirigami as Kirigami\nimport org.kde.kitemmodels as KItemModels\n"),
     ("import QtQuick\n", "import QtQuick\nimport QtQuick.Controls as QQC2\n"),
     ("    property alias layout: hiddenTasks\n", """    QQC2.ScrollBar.vertical.policy: hiddenTasks.contentHeight > wantedHeight ? QQC2.ScrollBar.AsNeeded : QQC2.ScrollBar.AlwaysOff   // not for a moment while the window grows
    property alias layout: hiddenTasks
    readonly property int cell: Kirigami.Units.iconSizes.smallMedium * 2
    readonly property int wantedWidth: hiddenTasks.columns * cell
    readonly property int wantedHeight: Math.min(8, Math.max(1, Math.ceil(hiddenTasks.count / hiddenTasks.columns))) * cell
"""),
     ("        readonly property int columns: 2\n", "        readonly property int columns: Math.max(1, Math.min(count, 5, Math.max(3, Math.ceil(Math.sqrt(count * 1.6)))))\n"),
     ("        cellWidth: Math.floor(hiddenTasksView.availableWidth / columns)\n        cellHeight: delegateHeight\n", "        cellWidth: hiddenTasksView.cell\n        cellHeight: hiddenTasksView.cell\n"),
     ("        highlight: PlasmaExtras.Highlight {}\n", """        highlight: Item {
            Rectangle {
                anchors { fill: parent; margins: 2 }
                radius: 8
                color: Qt.alpha(Kirigami.Theme.textColor, 0.12)
            }
        }
"""),
     # The bell next to the clock already lists them.
     ("        model: root.hiddenModel\n", """        model: KItemModels.KSortFilterProxyModel {
            sourceModel: root.hiddenModel
            filterRoleName: "itemId"
            filterRowCallback: (row, parent) => sourceModel.data(sourceModel.index(row, 0, parent), filterRole) !== "org.kde.plasma.notifications"
        }
"""))
edit(tray + "AbstractItem.qml",
     ("root.itemSize : Kirigami.Units.iconSizes.medium\n", "root.itemSize : Kirigami.Units.iconSizes.smallMedium\n"),
     ("            visible: abstractItem.inHiddenLayout\n", "            visible: false   // the name is in the tooltip\n"))
edit(tray + "PlasmoidItem.qml",
     ('mainText: applet && (inVisibleLayout || (applet.toolTipMainText && applet.toolTipMainText != text)) ? applet.toolTipMainText : ""', 'mainText: applet ? (inVisibleLayout ? applet.toolTipMainText : text) : ""'),
     ('subText: applet?.toolTipSubText ?? ""', 'subText: inVisibleLayout ? applet?.toolTipSubText ?? "" : [applet?.toolTipMainText, applet?.toolTipSubText].filter(t => t && t !== text).join("\\n")'),
     ("(systemTrayState.activeApplet !== applet && (text != mainText || subText.length > 0))", "systemTrayState.activeApplet !== applet"))
edit(tray + "StatusNotifierItem.qml",
     ('mainText: inVisibleLayout || (model?.ToolTipTitle !== "" && model?.ToolTipTitle !== text) ? model?.ToolTipTitle ?? "" : ""', 'mainText: inVisibleLayout ? model?.ToolTipTitle ?? "" : model?.ToolTipTitle || text'),
     ("active: inVisibleLayout || text != mainText || subText.length > 0", "active: true"))
edit(tray + "BackgroundAppItem.qml",
     ('mainText: inVisibleLayout ? text : ""', "mainText: text"),
     ("active: inVisibleLayout || text != mainText || subText.length > 0", "active: true"))
edit(tray + "main.qml", ('            objectName: "popupWindow"\n            visualParent: root\n', '            objectName: "popupWindow"\n            visualParent: expandedRepresentation.iconsOnly ? expander : root\n'))
edit(tray + "ExpanderArrow.qml", ("    property bool wasExpanded\n", "    active: !systemTrayState.expanded   // the hint would cover the icons\n    property bool wasExpanded\n"))

# Removable devices: KDE's DeviceItem.qml keeps deciding what a drive says and offers, DriveCard.qml shows it.
drives = "../devicenotifier/"
(d / drives / "qml/DriveCard.qml").write_bytes((pathlib.Path(__file__).parent / "DriveCard.qml").read_bytes())
edit(drives + "CMakeLists.txt", ("        qml/DeviceItem.qml\n", "        qml/DeviceItem.qml\n        qml/DriveCard.qml\n"))
edit(drives + "qml/DeviceItem.qml",
     ("PlasmaExtras.ExpandableListItem {", "DriveCard {"),
     ("    icon: deviceItem.deviceIcon\n", """    driveIcon: deviceItem.deviceIcon
    actions: deviceItem.deviceActions ?? null
    opensOnClick: deviceItem.isFree && deviceItem.deviceMounted && deviceItem.deviceActions?.defaultActionIcon === "media-eject"
    used: deviceItem.deviceMounted && deviceItem.deviceFreeSpace > 0 && deviceItem.deviceSize > 0 ? 1 - deviceItem.deviceFreeSpace / deviceItem.deviceSize : -1
"""),
     # "This device can now be safely removed." was red on a full drive.
     ("        if (deviceItem.deviceFreeSpace > 0 && deviceItem.deviceSize > 0) {\n            if", """        if (deviceItem.hasMessage) {
            return deviceItem.deviceOperationResult === 0 ? Kirigami.Theme.positiveTextColor : Kirigami.Theme.negativeTextColor;
        }
        if (deviceItem.deviceFreeSpace > 0 && deviceItem.deviceSize > 0) {
            if"""),
     ('"emblem-information"', '"emblem-success"'),
     # Only results get a badge: that a drive isn't in use yet is what its Open button says ("Mount and Open" before).
     ("        } else if (!deviceItem.deviceIsBusy && deviceItem.deviceEmblems[0]) {\n            return deviceItem.deviceEmblems[0];\n", ""),
     ("            //if device is not busy then show its emblem\n", ""),
     ('text: deviceItem.deviceActions?.defaultActionText ?? ""', 'text: icon.name === "document-open-folder" ? i18nd("fennek", "Open") : deviceItem.deviceActions?.defaultActionText ?? ""'))
# Its tray icon stays our line icon, like its neighbours; the last drive's coloured tile stood out behind the ^ arrow.
edit(drives + "qml/main.qml", ('        } else if (filterModel.lastUdi !== "" && filterModel.lastIcon !== "kdeconnect") {\n            iconName = filterModel.lastIcon;\n', ""))
edit(drives + "qml/FullRepresentation.qml",
     ("            highlight: PlasmaExtras.Highlight {}\n", "            // the card itself shows the keyboard's place\n"),
     ("            // No topMargin because ListSectionHeader brings its own\n            bottomMargin: Kirigami.Units.largeSpacing\n            leftMargin: Kirigami.Units.largeSpacing\n            rightMargin: Kirigami.Units.largeSpacing\n            spacing: Kirigami.Units.smallSpacing\n",
      """            spacing: Kirigami.Units.smallSpacing * 1.5
            footer: Item {
                width: notifierDialog.width
                height: Kirigami.Units.gridUnit * (removeAll.visible ? 3 : 0.5)
                PlasmaComponents3.Button {
                    id: removeAll
                    anchors { right: parent.right; rightMargin: Kirigami.Units.smallSpacing * 2; verticalCenter: parent.verticalCenter }
                    visible: root.model.unmountableCount > 1
                    icon.name: "media-eject"
                    text: i18n("Remove All")
                    Accessible.description: i18n("Click to safely remove all devices")
                    onClicked: root.model.unmountAllRemovables()
                }
            }
"""),
     ("""                delegate: PlasmaExtras.ListSectionHeader {
                    required property string section
                    width: notifierDialog.width - notifierDialog.leftMargin - notifierDialog.rightMargin
""", """                delegate: PlasmaComponents3.Label {
                    required property string section
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    font.weight: Font.DemiBold
                    opacity: 0.75
                    leftPadding: Kirigami.Units.smallSpacing * 3
                    topPadding: Kirigami.Units.largeSpacing
                    bottomPadding: Kirigami.Units.smallSpacing
"""))

# Media player.
media = "../mediacontroller/"
edit(media + "AlbumArtStackView.qml",
     ("import QtQuick.Controls\n", "import QtQuick.Controls\nimport Qt5Compat.GraphicalEffects\n"),
     ("            Image { // Album Art\n", """            Image { // Album Art
                id: cover
                // Rounded corners; the cover keeps its shape, so the mask follows what is painted.
                layer.enabled: !container.inCompactRepresentation && GraphicsInfo.api !== GraphicsInfo.Software
                layer.effect: OpacityMask {
                    maskSource: Item {
                        width: cover.width
                        height: cover.height
                        Rectangle {
                            anchors.centerIn: parent
                            width: cover.paintedWidth
                            height: cover.paintedHeight
                            radius: 12
                        }
                    }
                }
"""))
small = """                    icon.width: expandedRepresentation.controlSize
                    icon.height: expandedRepresentation.controlSize
                    checked: root."""
edit(media + "ExpandedRepresentation.qml",
     ("id: songTitle\n                    level: 1\n", "id: songTitle\n                    level: 2\n                    font.weight: Font.DemiBold\n"),
     ("visible: root.artist\n                    level: 2\n", "visible: root.artist\n                    level: 4\n                    opacity: 0.9\n"),
     ("                    level: 3\n                    opacity: 0.75\n", "                    level: 5\n                    opacity: 0.7\n"),
     *((small + s, small.replace("controlSize", "controlSize * 0.75") + s) for s in ("shuffle ===", "loopStatus !==")),
     ("""                    id: playPauseButton
                    icon.width: expandedRepresentation.controlSize
                    icon.height: expandedRepresentation.controlSize
""", """                    id: playPauseButton
                    implicitWidth: Kirigami.Units.gridUnit * 2.6
                    implicitHeight: implicitWidth
                    Layout.leftMargin: Kirigami.Units.smallSpacing
                    Layout.rightMargin: Kirigami.Units.smallSpacing
                    opacity: enabled ? 1 : 0.5
                    background: Rectangle {
                        radius: height / 2
                        color: playPauseButton.down ? Qt.darker(Kirigami.Theme.highlightColor, 1.15) : playPauseButton.hovered ? Qt.lighter(Kirigami.Theme.highlightColor, 1.12) : Kirigami.Theme.highlightColor
                        border.width: playPauseButton.visualFocus ? 2 : 0
                        border.color: Kirigami.Theme.textColor
                    }
                    contentItem: Item {
                        Kirigami.Icon {
                            anchors.centerIn: parent
                            width: Kirigami.Units.iconSizes.smallMedium
                            height: width
                            source: playPauseButton.icon.name
                            isMask: true
                            color: Kirigami.Theme.highlightedTextColor
                        }
                    }
"""))
