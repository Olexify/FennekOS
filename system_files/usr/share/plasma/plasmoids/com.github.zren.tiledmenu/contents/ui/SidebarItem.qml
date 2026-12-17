import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

FlatButton {
	id: sidebarItem
	Layout.fillWidth: true
	Layout.minimumWidth: expanded ? config.sidebarMinOpenWidth : implicitWidth
	property var sidebarMenu: parent.parent // Column.SidebarMenu
	expanded: sidebarMenu ? sidebarMenu.open : false
	labelVisible: expanded
	property bool closeOnClick: true
	property bool listOpen: false // no name tag over an open list

	QQC2.ToolTip {
		id: control
		visible: sidebarItem.hovered && !sidebarItem.expanded && !sidebarItem.listOpen
		text: sidebarItem.text
		delay: 0
		x: parent.width + rightPadding
		y: (parent.height - height) / 2
	}

	// Fennek OS: quiet at rest; a soft rounded patch under the pointer, for the keyboard and while its list is open.
	readonly property bool lit: hovered || down || checked || listOpen || visualFocus
	contentOpacity: lit ? 1 : 0.8
	background: Rectangle {
		x: 4
		y: 4
		width: sidebarItem.width - 8
		height: sidebarItem.height - 8
		radius: 10
		color: Qt.alpha(config.menuTextColor, sidebarItem.down || sidebarItem.listOpen ? 0.16 : sidebarItem.lit ? 0.09 : 0)
		border.width: sidebarItem.visualFocus ? 1 : 0
		border.color: Kirigami.Theme.highlightColor
		Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration } }
	}
}
