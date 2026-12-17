import QtQuick
// import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

// import QtQuick.Controls.Styles.Plasma 2.0 as PlasmaStyles

// QQC2.TextField {
PlasmaComponents3.TextField {
	id: searchField
	placeholderText: {
		// Fennek OS: one clean prompt; the old fallback listed internal runner ids ("Search krunner_...").
		if (search.isAppsFilter) {
			return i18n("Search Apps")
		} else if (search.isFileFilter) {
			return i18n("Search Files")
		} else if (search.isBookmarksFilter) {
			return i18n("Search Bookmarks")
		} else {
			return i18n("Type here to search")
		}
	}
	// Fennek OS: a soft pill in the menu's own colours. Nothing lights up while it waits (the box always has the keyboard);
	// once you type, the magnifier takes the accent colour and a small cross to clear appears.
	color: config.menuTextColor
	placeholderTextColor: Qt.alpha(config.menuTextColor, 0.55)
	leftPadding: 44
	rightPadding: 44
	background: Item {
		Rectangle {
			id: box
			anchors { fill: parent; leftMargin: 4; rightMargin: 8; topMargin: 5; bottomMargin: 7 }
			radius: height / 2
			// White on the light menu, a lighter patch on the dark one.
			color: config.menuTextColor.hslLightness < 0.5 ? Qt.rgba(1, 1, 1, searchField.text || searchField.hovered ? 0.85 : 0.6)
				: Qt.alpha(config.menuTextColor, searchField.text || searchField.hovered ? 0.10 : 0.06)
			border.width: 1
			border.color: searchField.text ? Qt.alpha(Kirigami.Theme.linkColor, 0.45) : Qt.alpha(config.menuTextColor, 0.10)
			Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration } }
			Behavior on border.color { ColorAnimation { duration: Kirigami.Units.shortDuration } }
			Kirigami.Icon {
				anchors { left: parent.left; leftMargin: 13; verticalCenter: parent.verticalCenter }
				width: 16
				height: 16
				source: "edit-find-symbolic"
				isMask: true
				color: searchField.text ? Kirigami.Theme.linkColor : config.menuTextColor
				opacity: searchField.text ? 1 : 0.6
			}
		}
	}
	Rectangle {
		visible: searchField.text !== ""
		anchors { right: parent.right; rightMargin: 13; verticalCenter: parent.verticalCenter; verticalCenterOffset: -1 }
		width: 26
		height: 26
		radius: 13
		color: Qt.alpha(config.menuTextColor, clear.containsMouse ? 0.12 : 0)
		Kirigami.Icon {
			anchors.centerIn: parent
			width: 16
			height: 16
			source: "edit-clear-locationbar-rtl"
			isMask: true
			color: config.menuTextColor
			opacity: clear.containsMouse ? 1 : 0.6
		}
		MouseArea {
			id: clear
			anchors.fill: parent
			hoverEnabled: true
			cursorShape: Qt.ArrowCursor
			Accessible.role: Accessible.Button
			Accessible.name: i18n("Clear")
			Accessible.onPressAction: clicked(null)
			onClicked: { searchField.clear(); searchField.forceActiveFocus() }
		}
	}
	property int topMargin: 0
	property int bottomMargin: 0
	property int defaultFontSize: 15 * Screen.devicePixelRatio // Not the same as pointSize=16
	property int styleMaxFontSize: height - topMargin - bottomMargin
	font.pixelSize: Math.min(defaultFontSize, styleMaxFontSize)

	// style: plasmoid.configuration.searchFieldFollowsTheme ? plasmaStyle : redmondStyle
	// Component {
	// 	id: plasmaStyle
	// 	// Creates the following warning when not in use:
	// 	//   file:///usr/lib/x86_64-linux-gnu/qt5/qml/QtQuick/Controls/Styles/Plasma/TextFieldStyle.qml:74: ReferenceError: textField is not defined
	// 	// Caused by:
	// 	//   var actionIconSize = Math.max(textField.height * 0.8, Kirigami.Units.iconSizes.small);
	// 	PlasmaStyles.TextFieldStyle {
	// 		id: style
	// 		Component.onCompleted: {
	// 			searchField.topMargin = Qt.binding(function() {
	// 				return style.padding.top
	// 			})
	// 			searchField.bottomMargin = Qt.binding(function() {
	// 				return style.padding.bottom
	// 			})
	// 		}
	// 	}
	// }
	// Component {
	// 	id: redmondStyle

	// 	// https://github.com/qt/qtquickcontrols/blob/dev/src/controls/Styles/Base/TextFieldStyle.qml
	// 	// https://github.com/qt/qtquickcontrols/blob/dev/src/controls/Styles/Desktop/TextFieldStyle.qml
	// 	QtStyles.TextFieldStyle {
	// 		id: style
			
	// 		background: Rectangle {
	// 			color: "#eee"
	// 		}
	// 		textColor: "#111"
	// 		placeholderTextColor: "#777"

	// 		Component.onCompleted: {
	// 			searchField.topMargin = Qt.binding(function() {
	// 				return style.padding.top
	// 			})
	// 			searchField.bottomMargin = Qt.binding(function() {
	// 				return style.padding.bottom
	// 			})
	// 		}
	// 	}
	// }

	onTextChanged: {
		search.query = text
	}
	Connections {
		target: search
		function onQueryChanged() {
			searchField.text = search.query
		}
	}

	property var listView: searchResultsView.listView
	Keys.onPressed: function(event) {
		if (event.key == Qt.Key_Up) {
			event.accepted = true; listView.goUp()
		} else if (event.key == Qt.Key_Down) {
			event.accepted = true; listView.goDown()
		} else if (event.key == Qt.Key_PageUp) {
			event.accepted = true; listView.pageUp()
		} else if (event.key == Qt.Key_PageDown) {
			event.accepted = true; listView.pageDown()
		} else if (event.key == Qt.Key_Return || event.key == Qt.Key_Enter) {
			event.accepted = true; listView.currentItem.trigger()
		} else if (event.modifiers & Qt.MetaModifier && event.key == Qt.Key_R) {
			event.accepted = true; search.filters = ['krunner_shell']
		} else if (event.key == Qt.Key_Escape) {
			plasmoid.expanded = false
		}
	}

	Component.onCompleted: {
		forceActiveFocus()
	}
}