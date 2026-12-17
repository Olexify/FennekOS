// One setting as a card: icon, title, hint, and at the right a switch, your own controls, or an arrow.
// Anything with one action works with a click on the whole card. Pages use it with: import ".."
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami

QQC2.ItemDelegate {
    id: card
    property string iconName
    property string iconFallback: "application-x-executable"   // when the theme has no icon by that name
    property string title
    property string hint
    property bool isSwitch: false
    property bool on: false                     // the saved value; the switch follows it
    default property alias controls: own.data   // your own controls: the card itself then does nothing
    readonly property bool plain: own.children.length > 0
    signal switched(bool value)
    signal opened()

    Layout.fillWidth: true
    Layout.leftMargin: Kirigami.Units.gridUnit * 2
    Layout.rightMargin: Kirigami.Units.gridUnit * 2
    // each side by name: the style sets them one by one, which wins over "padding"
    leftPadding: Kirigami.Units.largeSpacing * 2; rightPadding: leftPadding
    topPadding: Kirigami.Units.largeSpacing * 1.25; bottomPadding: topPadding
    leftInset: 0; rightInset: 0; topInset: 0; bottomInset: 0
    hoverEnabled: !plain
    focusPolicy: plain || isSwitch ? Qt.NoFocus : Qt.StrongFocus
    Accessible.name: title
    onClicked: if (isSwitch) switched(!on); else opened()   // a card with own controls may still listen
    background: Rectangle {
        radius: 10
        color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, card.hovered ? 0.10 : 0.05)
        border.width: card.visualFocus ? 1 : 0
        border.color: Kirigami.Theme.focusColor
    }
    contentItem: RowLayout {
        spacing: Kirigami.Units.largeSpacing * 1.5
        Kirigami.Icon { source: card.iconName; fallback: card.iconFallback; opacity: 0.85; Layout.preferredWidth: 22; Layout.preferredHeight: 22 }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            QQC2.Label { text: card.title; textFormat: Text.PlainText; font.weight: Font.DemiBold; Layout.fillWidth: true; wrapMode: Text.Wrap }
            QQC2.Label { visible: text !== ""; text: card.hint; textFormat: Text.PlainText; opacity: 0.7; Layout.fillWidth: true; wrapMode: Text.Wrap }
        }
        RowLayout { id: own; visible: card.plain; spacing: Kirigami.Units.smallSpacing }
        QQC2.Switch {
            visible: card.isSwitch
            checked: card.on
            Accessible.name: card.title
            onToggled: { card.switched(checked); checked = Qt.binding(() => card.on) }
        }
        Kirigami.Icon { visible: !card.isSwitch && !card.plain; source: "go-next-symbolic"; opacity: 0.5; Layout.preferredWidth: 16; Layout.preferredHeight: 16 }
    }
}
