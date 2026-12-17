// Taskbar: the classic switches, saved at once, also while the taskbar is locked. Behind it: /usr/libexec/fennek-taskbar.
// Shown inside Settings (fennek-app taskbar opens Settings on it; the taskbar's right-click menu leads here).
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami
import org.kde.ki18n

Item {
    id: root
    KI18nContext { id: tr; translationDomain: "fennek" }   // Fennek's own words in the person's language

    readonly property string helper: "/usr/libexec/fennek-taskbar"
    readonly property string getCmd: helper + " get"
    property var conf: ({})   // not "state": every Item has its own
    property bool loaded: false

    function set(key, on) {
        const s = Object.assign({}, conf)
        s[key] = on
        conf = s
        run.connectSource(helper + " set " + key + (on ? " on" : " off"))
    }

    P5Support.DataSource {
        id: run
        engine: "executable"
        connectedSources: [root.getCmd]
        onNewData: (source, data) => {
            disconnectSource(source)
            if (source === root.getCmd) {
                try { root.conf = JSON.parse(data.stdout); root.loaded = true } catch (e) {}
            }
        }
    }

    // One switch, or one thing to open, as a card: the whole card can be clicked
    component Card: QQC2.ItemDelegate {
        id: card
        property string iconName
        property string title
        property string hint
        property string key            // the setting it switches; none: it opens something
        Layout.fillWidth: true
        // each side by name: the style sets them one by one, which wins over "padding"
        leftPadding: Kirigami.Units.largeSpacing * 2; rightPadding: leftPadding
        topPadding: Kirigami.Units.largeSpacing * 1.25; bottomPadding: topPadding
        leftInset: 0; rightInset: 0; topInset: 0; bottomInset: 0
        onClicked: if (key) root.set(key, !root.conf[key])
        background: Rectangle {
            radius: 10
            color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, card.hovered ? 0.10 : 0.05)
        }
        contentItem: RowLayout {
            spacing: Kirigami.Units.largeSpacing * 1.5
            Kirigami.Icon { source: card.iconName; opacity: 0.85; Layout.preferredWidth: 22; Layout.preferredHeight: 22 }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                QQC2.Label { text: card.title; font.weight: Font.DemiBold; Layout.fillWidth: true; wrapMode: Text.Wrap }
                QQC2.Label { visible: text !== ""; text: card.hint; opacity: 0.7; Layout.fillWidth: true; wrapMode: Text.Wrap }
            }
            QQC2.Switch {
                visible: card.key !== ""
                checked: !!root.conf[card.key]
                Accessible.name: card.title
                onToggled: { root.set(card.key, checked); checked = Qt.binding(() => !!root.conf[card.key]) }
            }
            Kirigami.Icon { visible: card.key === ""; source: "go-next-symbolic"; opacity: 0.5; Layout.preferredWidth: 16; Layout.preferredHeight: 16 }
        }
    }

    QQC2.ScrollView {
        anchors.fill: parent
        contentWidth: availableWidth
        ColumnLayout {
            width: parent.width
            spacing: Kirigami.Units.smallSpacing * 1.5
            enabled: root.loaded
            Item { implicitHeight: Kirigami.Units.largeSpacing }
            Repeater {
                model: [
                    ["autohide", "window-minimize-symbolic", tr.i18n("Automatically hide the taskbar"), tr.i18n("It comes back when the pointer reaches the bottom of the screen")],
                    ["small", "zoom-out-symbolic", tr.i18n("Small taskbar buttons"), tr.i18n("A thinner taskbar, more room for your windows")],
                    ["combine", "window-duplicate-symbolic", tr.i18n("Combine taskbar buttons"), tr.i18n("One button for all the windows of an app. Off: a button for each window")],
                    ["peek", "view-visible-symbolic", tr.i18n("Peek at a window"), tr.i18n("Pointing at a button's preview shows that window for a moment")],
                    ["all_displays", "view-fullscreen", tr.i18n("Show taskbar on all displays"), tr.i18n("Off: only the main display has one")]
                ]
                delegate: Card {
                    required property var modelData
                    Layout.leftMargin: Kirigami.Units.gridUnit * 2
                    Layout.rightMargin: Kirigami.Units.gridUnit * 2
                    visible: modelData[0] !== "all_displays" || root.conf.displays > 1
                    key: modelData[0]; iconName: modelData[1]; title: modelData[2]; hint: modelData[3]
                }
            }
            Card {
                Layout.leftMargin: Kirigami.Units.gridUnit * 2
                Layout.rightMargin: Kirigami.Units.gridUnit * 2
                Layout.topMargin: Kirigami.Units.largeSpacing
                iconName: "document-edit-symbolic"
                title: tr.i18n("Move and arrange what's on the taskbar")
                onClicked: run.connectSource("gdbus call --session --dest org.kde.plasmashell --object-path /PlasmaShell --method org.kde.PlasmaShell.setEditMode true")
            }
            Item { implicitHeight: Kirigami.Units.largeSpacing }
        }
    }
}
