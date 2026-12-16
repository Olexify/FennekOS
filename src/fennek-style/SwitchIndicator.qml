// Fennek OS: the toggle of every KDE-style window. A pearl knob in a rounded track that fills with the accent colour;
// the knob stretches a little while you press. Replaces org/kde/desktop/private/SwitchIndicator.qml (build.sh).
import QtQuick
import QtQuick.Templates as T
import org.kde.kirigami as Kirigami

Item {
    id: indicator

    property T.AbstractButton control
    property alias handle: handle
    readonly property real position: control.position ?? (control.checked ? 1 : 0)
    readonly property bool touched: control.enabled && (control.hovered || control.visualFocus || control.pressed)
    readonly property color accent: Kirigami.Theme.highlightColor
    readonly property color ink: Kirigami.Theme.textColor

    implicitWidth: Math.round(implicitHeight * 1.9)
    implicitHeight: Math.round(Kirigami.Units.gridUnit * 1.15)
    opacity: control.enabled ? 1 : 0.45

    Kirigami.Theme.colorSet: Kirigami.Theme.Button
    Kirigami.Theme.inherit: false

    Rectangle {   // off
        anchors.fill: parent
        radius: height / 2
        color: Qt.alpha(indicator.ink, indicator.touched ? 0.20 : 0.13)
        border.width: 1
        border.color: Qt.alpha(indicator.ink, indicator.touched ? 0.45 : 0.28)
    }
    Rectangle {   // on
        anchors.fill: parent
        radius: height / 2
        opacity: indicator.position
        border.width: 1
        border.color: Qt.lighter(indicator.accent, indicator.touched ? 1.35 : 1.15)
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.lighter(indicator.accent, indicator.touched ? 1.16 : 1.06) }
            GradientStop { position: 1; color: Qt.darker(indicator.accent, indicator.touched ? 1.04 : 1.14) }
        }
    }
    Rectangle {   // reached with the keyboard
        anchors.fill: parent
        anchors.margins: -3
        visible: indicator.control.visualFocus
        radius: height / 2
        color: "transparent"
        border.width: 2
        border.color: indicator.accent
    }
    Rectangle {   // the knob's soft shadow
        anchors.fill: handle
        anchors.margins: -1
        anchors.topMargin: 0
        anchors.bottomMargin: -2
        radius: height / 2
        color: Qt.rgba(0, 0, 0, 0.22)
    }
    Rectangle {
        id: handle

        x: 3 + (indicator.control.visualPosition ?? 0) * (parent.width - width - 6)
        y: 3
        height: parent.height - 6
        width: height + (indicator.control.pressed ? 3 : 0)
        radius: height / 2
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.rgba(1, 1, 1, 1) }
            GradientStop { position: 1; color: Qt.rgba(0.89, 0.89, 0.92, 1) }
        }

        Behavior on x {
            enabled: !indicator.control.pressed && Kirigami.Units.shortDuration > 0
            NumberAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic }
        }
        Behavior on width {
            enabled: Kirigami.Units.shortDuration > 0
            NumberAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic }
        }
    }
}
