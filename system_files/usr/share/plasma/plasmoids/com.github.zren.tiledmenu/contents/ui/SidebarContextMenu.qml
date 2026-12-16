import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// Fennek OS: the lists behind the name and the power button of the left strip: a soft card in the menu's own colours.
QQC2.Popup {
	id: card
	required property Item visualParent
	required property var model
	property var skip: []          // icon names of entries shown elsewhere
	property string extraText: ""  // one more entry, at the top
	property string extraIcon: ""
	signal extraClicked()
	readonly property bool darkMenu: config.menuTextColor.hslLightness > 0.5

	function toggleOpen() {
		if (opened) {
			close()
		} else {
			open()
		}
	}

	parent: visualParent
	x: visualParent.LayoutMirroring.enabled ? -width - 6 : visualParent.width + 6
	y: visualParent.height - height
	margins: 6
	padding: 6
	focus: true
	closePolicy: QQC2.Popup.CloseOnEscape | QQC2.Popup.CloseOnPressOutsideParent
	onOpened: column.nextItemInFocusChain(true).forceActiveFocus()
	onClosed: searchView.searchField.forceActiveFocus()
	Connections {
		target: widget
		function onExpandedChanged() { card.close() }
	}

	enter: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Kirigami.Units.shortDuration } }
	exit: Transition { NumberAnimation { property: "opacity"; from: 1; to: 0; duration: Kirigami.Units.shortDuration } }

	background: Kirigami.ShadowedRectangle {
		radius: 12
		color: card.darkMenu ? "#2b2733" : "#fcfbfe"
		border.width: 1
		border.color: Qt.alpha(config.menuTextColor, 0.12)
		shadow.size: 18
		shadow.yOffset: 4
		shadow.color: Qt.rgba(0, 0, 0, 0.35)
	}

	component Entry: QQC2.AbstractButton {
		id: entry
		property string iconName
		Layout.fillWidth: true
		implicitWidth: Math.max(200, implicitContentWidth + leftPadding + rightPadding)
		implicitHeight: 40
		leftPadding: 12
		rightPadding: 16
		hoverEnabled: true
		Keys.onReturnPressed: clicked()
		Keys.onEnterPressed: clicked()
		Keys.onUpPressed: nextItemInFocusChain(false).forceActiveFocus()
		Keys.onDownPressed: nextItemInFocusChain(true).forceActiveFocus()
		onHoveredChanged: if (hovered) forceActiveFocus()   // one highlight for mouse and keyboard
		background: Rectangle {
			radius: 8
			color: entry.pressed ? Qt.darker(Kirigami.Theme.highlightColor, 1.2) : entry.activeFocus ? Kirigami.Theme.highlightColor : "transparent"
		}
		contentItem: RowLayout {
			spacing: 14
			Kirigami.Icon {
				source: entry.iconName
				isMask: true
				color: label.color
				implicitWidth: 22
				implicitHeight: 22
			}
			Text {
				id: label
				text: entry.text
				textFormat: Text.PlainText
				color: entry.activeFocus || entry.pressed ? Kirigami.Theme.highlightedTextColor : config.menuTextColor
				font.family: Kirigami.Theme.defaultFont.family
				font.pointSize: Kirigami.Theme.defaultFont.pointSize + 0.5
				Layout.fillWidth: true
			}
		}
	}

	contentItem: FocusScope {
		implicitWidth: column.implicitWidth
		implicitHeight: column.implicitHeight
		ColumnLayout {
			id: column
			anchors.fill: parent
			spacing: 2
			Entry {
				visible: card.extraText !== ""
				text: card.extraText
				iconName: card.extraIcon
				onClicked: { card.close(); card.extraClicked() }
			}
			Repeater {
				model: card.model
				delegate: Entry {
					required property int index
					required property var model
					visible: !model.disabled && card.skip.indexOf(model.iconName) < 0
					text: model.name || ""
					iconName: (model.iconName || "") + "-symbolic"
					onClicked: { card.close(); card.model.triggerIndex(index) }
				}
			}
		}
	}
}
