// Fennek OS: a switch in a taskbar panel, the same tile as in the action center: violet when on. Network and Bluetooth panels.
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

PlasmaComponents3.AbstractButton {
    id: tile

    property bool on
    property string hint
    property bool toggle: true   // false: a plain button

    Layout.fillWidth: true
    Layout.preferredWidth: 1   // all equally wide
    Layout.preferredHeight: Kirigami.Units.gridUnit * 3.6
    opacity: enabled ? 1 : 0.5
    hoverEnabled: true
    Accessible.role: toggle ? Accessible.CheckBox : Accessible.Button
    Accessible.checkable: toggle
    Accessible.checked: on
    Accessible.description: hint

    readonly property color ink: on ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor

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
                source: tile.icon.name
                isMask: true
                color: tile.ink
            }
            PlasmaComponents3.Label {
                Layout.fillWidth: true
                text: tile.text
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
                font: Kirigami.Theme.smallFont
                color: tile.ink
            }
        }
    }
    PlasmaComponents3.ToolTip {
        text: tile.hint
        visible: tile.hovered && text !== ""
    }
}
