// The top of a settings page: how things stand, in one look. Icon in a soft circle, a heading, a line under it,
// and at the right the page's main button (as a child). Pages use it with: import ".."
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami

Rectangle {
    property alias iconName: icon.source
    property alias title: heading.text
    property alias hint: line.text
    default property alias controls: row.data

    Layout.fillWidth: true
    Layout.leftMargin: Kirigami.Units.gridUnit * 2
    Layout.rightMargin: Kirigami.Units.gridUnit * 2
    Layout.topMargin: Kirigami.Units.gridUnit
    implicitHeight: row.implicitHeight + Kirigami.Units.gridUnit * 2
    radius: 10
    color: Qt.rgba(Kirigami.Theme.highlightColor.r, Kirigami.Theme.highlightColor.g, Kirigami.Theme.highlightColor.b, 0.10)
    RowLayout {
        id: row
        anchors { fill: parent; margins: Kirigami.Units.gridUnit }
        spacing: Kirigami.Units.gridUnit
        Rectangle {
            Layout.preferredWidth: 44; Layout.preferredHeight: 44
            radius: 22
            color: Qt.rgba(Kirigami.Theme.linkColor.r, Kirigami.Theme.linkColor.g, Kirigami.Theme.linkColor.b, 0.18)
            Kirigami.Icon { id: icon; anchors.centerIn: parent; width: 24; height: 24 }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2
            Kirigami.Heading { id: heading; level: 2; type: Kirigami.Heading.Type.Primary; Layout.fillWidth: true; wrapMode: Text.Wrap }
            QQC2.Label { id: line; visible: text !== ""; opacity: 0.75; Layout.fillWidth: true; wrapMode: Text.Wrap }
        }
    }
}
