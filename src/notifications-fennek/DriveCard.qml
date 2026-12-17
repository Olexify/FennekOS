// Fennek OS: one drive in the taskbar's removable devices panel, on its own card. A click opens the drive, the button
// removes it safely; anything else it offers is behind the three dots. DeviceItem.qml (KDE's) fills it in.
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.components as PC3
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami

PC3.ItemDelegate {
    id: card

    property int index
    property string driveIcon
    property string iconEmblem
    property string title
    property string subtitle
    property color subtitleColor: Kirigami.Theme.textColor
    property bool subtitleCanWrap
    property bool isBusy
    property real used: -1   // 0..1, below 0: not known
    property var actions: null
    property QQC2.Action defaultActionButtonAction: null
    property Component customExpandedViewContent: null
    property bool opensOnClick   // the drive is in use: the button removes it, a click on the card opens it
    readonly property bool hasMore: customExpandedViewContent !== null && counter.count > (opensOnClick ? 1 : 0)
    property bool expanded

    Instantiator {
        id: counter
        model: card.actions
        delegate: QtObject {}
    }

    function open(): void {
        if (opensOnClick) actions.actionTriggered("openWithFileManager");
        else defaultActionButtonAction?.trigger();
    }

    width: ListView.view.width
    leftInset: Kirigami.Units.smallSpacing * 2
    rightInset: leftInset
    topInset: 0
    bottomInset: 0
    leftPadding: leftInset + Kirigami.Units.largeSpacing
    rightPadding: leftPadding
    topPadding: Kirigami.Units.largeSpacing
    bottomPadding: topPadding
    text: title
    Accessible.description: subtitle
    onClicked: open()
    Keys.onReturnPressed: open()
    Keys.onEnterPressed: open()

    background: Rectangle {
        radius: 10
        color: Qt.alpha(Kirigami.Theme.textColor, card.hovered ? 0.10 : 0.05)
        border.width: 1
        border.color: card.activeFocus ? Kirigami.Theme.focusColor : Qt.alpha(Kirigami.Theme.textColor, 0.12)
        Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration } }
    }

    contentItem: ColumnLayout {
        spacing: Kirigami.Units.smallSpacing * 2

        RowLayout {
            spacing: Kirigami.Units.largeSpacing

            Kirigami.Icon {
                source: card.driveIcon
                implicitWidth: Kirigami.Units.iconSizes.medium
                implicitHeight: implicitWidth
                Kirigami.Icon {
                    anchors { right: parent.right; bottom: parent.bottom }
                    width: Kirigami.Units.iconSizes.small
                    height: width
                    visible: card.iconEmblem !== "" && !card.isBusy
                    source: card.iconEmblem
                }
            }
            ColumnLayout {
                spacing: 0
                PC3.Label {
                    Layout.fillWidth: true
                    text: card.title
                    font.weight: Font.DemiBold
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                }
                PC3.Label {
                    Layout.fillWidth: true
                    visible: text !== ""
                    text: card.subtitle
                    color: card.subtitleColor
                    opacity: Qt.colorEqual(color, Kirigami.Theme.textColor) ? 0.75 : 1
                    font: Kirigami.Theme.smallFont
                    textFormat: Text.PlainText
                    wrapMode: card.subtitleCanWrap ? Text.Wrap : Text.NoWrap
                }
            }
            PC3.BusyIndicator {
                visible: card.isBusy
                implicitWidth: Kirigami.Units.iconSizes.smallMedium
                implicitHeight: implicitWidth
            }
            PC3.ToolButton {
                visible: card.hasMore
                icon.name: "view-more-symbolic"
                display: PC3.AbstractButton.IconOnly
                text: i18ndc("plasma_applet_org.kde.plasma.volume", "@action:button", "More actions")
                checked: card.expanded
                onClicked: card.expanded = !card.expanded
            }
        }
        RowLayout {
            visible: card.used >= 0 || card.defaultActionButtonAction !== null
            spacing: Kirigami.Units.largeSpacing
            Rectangle {   // how full it is
                Layout.fillWidth: true
                implicitHeight: 6
                radius: 3
                opacity: card.used >= 0 ? 1 : 0
                color: Qt.alpha(Kirigami.Theme.textColor, 0.14)
                Rectangle {
                    width: Math.max(parent.height, parent.width * Math.min(1, card.used))
                    height: parent.height
                    radius: parent.radius
                    color: card.used >= 0.95 ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.highlightColor
                }
            }
            PC3.Button {
                id: button
                visible: card.defaultActionButtonAction !== null
                action: card.defaultActionButtonAction
            }
        }
        Loader {
            Layout.fillWidth: true
            active: card.expanded && card.hasMore
            visible: active
            sourceComponent: card.customExpandedViewContent
        }
    }
}
