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

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Kirigami.Units.largeSpacing * 2
        spacing: Kirigami.Units.largeSpacing
        Repeater {
            model: [
                ["autohide", tr.i18n("Automatically hide the taskbar"), tr.i18n("It comes back when the pointer reaches the bottom of the screen")],
                ["small", tr.i18n("Small taskbar buttons"), tr.i18n("A thinner taskbar, more room for your windows")],
                ["combine", tr.i18n("Combine taskbar buttons"), tr.i18n("One button for all the windows of an app. Off: a button for each window")],
                ["peek", tr.i18n("Peek at a window"), tr.i18n("Pointing at a button's preview shows that window for a moment")]
            ]
            delegate: RowLayout {
                required property var modelData
                Layout.fillWidth: true
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    QQC2.Label { text: modelData[1]; font.weight: Font.DemiBold; Layout.fillWidth: true; wrapMode: Text.Wrap }
                    QQC2.Label { text: modelData[2]; opacity: 0.7; Layout.fillWidth: true; wrapMode: Text.Wrap }
                }
                QQC2.Switch {
                    enabled: root.loaded
                    checked: !!root.conf[modelData[0]]
                    onToggled: root.set(modelData[0], checked)
                }
            }
        }
        RowLayout {
            visible: root.conf.displays > 1
            Layout.fillWidth: true
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                QQC2.Label { text: tr.i18n("Show taskbar on all displays"); font.weight: Font.DemiBold; Layout.fillWidth: true; wrapMode: Text.Wrap }
                QQC2.Label { text: tr.i18n("Off: only the main display has one"); opacity: 0.7; Layout.fillWidth: true; wrapMode: Text.Wrap }
            }
            QQC2.Switch {
                checked: !!root.conf.all_displays
                onToggled: root.set("all_displays", checked)
            }
        }
        QQC2.Button {
            text: tr.i18n("Move and arrange what's on the taskbar")
            icon.name: "document-edit"
            onClicked: run.connectSource("gdbus call --session --dest org.kde.plasmashell --object-path /PlasmaShell --method org.kde.PlasmaShell.setEditMode true")
        }
        Item { Layout.fillHeight: true }
    }
}
