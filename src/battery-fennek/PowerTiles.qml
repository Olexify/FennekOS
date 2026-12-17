// Fennek OS: the power modes of the battery panel as tiles, the same as in the action center: violet for the one in use.
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

RowLayout {
    id: tiles

    required property var modes   // PowerProfileItem's profileData
    required property string active
    required property bool inhibited

    readonly property var icons: ({
        "power-saver": "battery-profile-powersave-symbolic",
        "balanced": "speedometer-symbolic",
        "performance": "battery-profile-performance-symbolic"
    })

    signal picked(string profile)

    function step(by: int): void {
        const to = modes[modes.findIndex(m => m.profile === active) + by];
        if (to && !(to.canBeInhibited && inhibited)) {
            picked(to.profile);
        }
    }

    Keys.onLeftPressed: step(mirrored ? 1 : -1)
    Keys.onRightPressed: step(mirrored ? -1 : 1)
    readonly property bool mirrored: LayoutMirroring.enabled

    spacing: Kirigami.Units.smallSpacing

    Repeater {
        model: tiles.modes

        PlasmaComponents3.AbstractButton {
            id: tile

            required property var modelData
            readonly property bool on: modelData.profile === tiles.active
            readonly property color ink: on ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor

            Layout.fillWidth: true
            Layout.preferredWidth: 1   // all equally wide
            Layout.preferredHeight: Kirigami.Units.gridUnit * 3.6
            enabled: !(modelData.canBeInhibited && tiles.inhibited)
            opacity: enabled ? 1 : 0.5
            hoverEnabled: true
            text: modelData.label
            Accessible.role: Accessible.RadioButton
            Accessible.checkable: true
            Accessible.checked: on
            onClicked: tiles.picked(modelData.profile)

            background: Rectangle {
                radius: 8
                color: tile.on ? Kirigami.Theme.highlightColor : Qt.alpha(Kirigami.Theme.textColor, tile.hovered ? 0.14 : 0.08)
                border.width: tile.visualFocus ? 2 : 0
                border.color: Kirigami.Theme.focusColor
                Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration } }
            }
            contentItem: Item {
                ColumnLayout {
                    anchors.centerIn: parent
                    width: parent.width - Kirigami.Units.smallSpacing * 2
                    spacing: Kirigami.Units.smallSpacing
                    Kirigami.Icon {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                        Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                        source: tiles.icons[tile.modelData.profile]
                        isMask: true
                        color: tile.ink
                    }
                    PlasmaComponents3.Label {
                        Layout.fillWidth: true
                        text: tile.text
                        textFormat: Text.PlainText
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                        font: Kirigami.Theme.smallFont
                        color: tile.ink
                    }
                }
            }
        }
    }
}
