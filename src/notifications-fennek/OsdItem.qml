// Fennek OS: the pop-up for volume, brightness and the like. A slim rounded card: icon, a soft bar that glides to
// the new value, the number. Replaces Plasma's file of the same name (patch.py).
import QtQuick
import QtQuick.Layouts

import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami

RowLayout {
    id: root

    property int timeout: 1800              // how long it stays, in ms
    property var osdValue                   // a number for the bar, or a text
    property int osdMaxValue: 100
    property string osdAdditionalText: ""   // above the bar: which display, which player
    property string icon
    property bool showingProgress: false

    readonly property real level: showingProgress ? Number(osdValue) || 0 : 0
    // Louder than the sound itself: amber, then red, as on the volume slider.
    readonly property color tint: level > 125 ? Kirigami.Theme.negativeTextColor : level > 100 ? Kirigami.Theme.neutralTextColor : Kirigami.Theme.highlightColor

    function formatPercent(number) {
        return i18nc("Percentage value", "%1%", number);
    }

    spacing: Kirigami.Units.smallSpacing * 3

    Kirigami.Icon {
        Layout.preferredWidth: 28
        Layout.preferredHeight: 28
        source: root.icon + (Application.layoutDirection === Qt.RightToLeft ? "-rtl" : "")
        visible: valid
    }

    ColumnLayout {
        spacing: Kirigami.Units.smallSpacing * 2

        PlasmaComponents3.Label {
            Layout.fillWidth: true
            Layout.minimumHeight: root.showingProgress ? 0 : 28
            verticalAlignment: Text.AlignVCenter
            textFormat: Text.PlainText
            elide: Text.ElideRight
            font.weight: Font.DemiBold
            text: (root.showingProgress ? root.osdAdditionalText : root.osdValue) ?? ""
            visible: text !== ""
        }

        RowLayout {
            visible: root.showingProgress
            spacing: Kirigami.Units.smallSpacing * 3

            Rectangle {
                id: track
                Layout.fillWidth: true
                implicitHeight: 6
                radius: 3
                color: Qt.alpha(Kirigami.Theme.textColor, 0.15)

                Rectangle {
                    anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
                    width: root.level > 0 ? Math.max(height, track.width * Math.min(1, root.level / root.osdMaxValue)) : 0
                    radius: 3
                    color: root.tint
                    Behavior on width { NumberAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
                }
            }

            PlasmaComponents3.Label {
                id: percent
                // as wide as the widest number, so the bar keeps its length
                Layout.preferredWidth: Math.ceil(widest.advanceWidth)
                horizontalAlignment: Text.AlignRight
                textFormat: Text.PlainText
                font.weight: Font.DemiBold
                font.features: ({ "tnum": 1 })
                text: root.formatPercent(root.level)
                color: root.level > 100 ? root.tint : Kirigami.Theme.textColor

                TextMetrics {
                    id: widest
                    font: percent.font
                    text: root.formatPercent(Math.max(100, root.osdMaxValue))
                }
            }
        }
    }
}
