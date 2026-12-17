// Fennek Backup: your folders on a USB drive, refreshed every hour while it is connected, older versions kept
// for a year. A window over fennek-backup (status / drives / use / off / run). Runs as fennek-app backup.
// The page itself, shown inside Settings (fennek-app backup opens Settings on it).
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami
import org.kde.ki18n
import ".."

Item {
    id: root
    KI18nContext { id: tr; translationDomain: "fennek" }   // Fennek's own words in the person's language

    property var status: ({ on: false, label: "", connected: false, last: 0, folder: "" })
    property var drives: []
    property bool busy: false
    property string message: ""
    readonly property string statusCmd: "fennek-backup status --json"
    readonly property string drivesCmd: "fennek-backup drives --json"

    function q(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'" }
    function act(cmd) { busy = true; message = ""; run.connectSource(cmd) }
    function lastText() {
        if (!status.last) return tr.i18n("Not backed up yet")
        return tr.i18n("Last backup: %1", new Date(status.last * 1000).toLocaleString(Qt.locale(), Locale.ShortFormat))
    }

    P5Support.DataSource {
        id: run
        engine: "executable"
        onNewData: (source, data) => {
            if (source === root.statusCmd) {
                try { root.status = JSON.parse(data.stdout) } catch (e) {}
            } else if (source === root.drivesCmd) {
                try { root.drives = JSON.parse(data.stdout) } catch (e) { root.drives = [] }
            } else {
                root.busy = false
                root.message = (data.stdout || data.stderr).trim()
                connectSource(root.statusCmd)
            }
            disconnectSource(source)
        }
        Component.onCompleted: { connectSource(root.statusCmd); connectSource(root.drivesCmd) }
    }
    // Drives come and go: look again every few seconds while the window is open.
    Timer { interval: 4000; repeat: true; running: true; onTriggered: { run.connectSource(root.drivesCmd); run.connectSource(root.statusCmd) } }

    component Section: Kirigami.Heading {
        Layout.leftMargin: Kirigami.Units.gridUnit * 2
        Layout.topMargin: Kirigami.Units.largeSpacing
        level: 3; type: Kirigami.Heading.Type.Primary
    }

    QQC2.ScrollView {
        anchors.fill: parent
        contentWidth: availableWidth
        ColumnLayout {
            width: parent.width
            spacing: Kirigami.Units.smallSpacing * 1.5

            StatusCard {
                iconName: root.status.on ? "document-save" : "device-notifier"
                title: root.status.on ? root.lastText() : tr.i18n("Backup is off.")
                hint: root.busy ? tr.i18n("Backing up… this can take a while the first time.")
                    : root.message !== "" ? root.message
                    : root.status.on ? root.status.label + (root.status.connected ? tr.i18n(" · connected") : tr.i18n(" · not connected"))
                    : tr.i18n("Connect a USB drive to back up to.")
                QQC2.BusyIndicator { visible: root.busy; running: visible }
                QQC2.Button {
                    visible: root.status.on && !root.busy
                    text: tr.i18n("Back up now")
                    icon.name: "view-refresh"
                    enabled: root.status.connected
                    onClicked: root.act("fennek-backup run")
                }
            }

            // On: what you can do with the copy.
            SettingCard {
                visible: root.status.on
                enabled: root.status.connected
                iconName: "document-open-folder"
                title: tr.i18n("Open backup")
                onOpened: run.connectSource("fennek-backup open")
            }
            SettingCard {
                visible: root.status.on
                enabled: !root.busy && root.status.connected
                iconName: "edit-undo"
                title: tr.i18n("Restore files")
                hint: tr.i18n("Brings back what's missing here. Nothing you have now is replaced.")
                onOpened: root.act("fennek-backup restore")
            }

            // Pick a drive (also to switch drives).
            Section { text: root.status.on ? tr.i18n("Back up to another drive") : tr.i18n("Choose a drive") }
            Repeater {
                model: root.drives
                delegate: SettingCard {
                    id: drive
                    required property var modelData
                    readonly property bool used: root.status.on && modelData.uuid === root.status.uuid
                    enabled: !root.busy
                    iconName: "device-notifier"
                    title: modelData.label
                    hint: modelData.path === "" ? Qt.locale().formattedDataSize(modelData.size, 1) : tr.i18n("%1 free of %2", Qt.locale().formattedDataSize(modelData.free, 1), Qt.locale().formattedDataSize(modelData.size, 1))
                    QQC2.Label { visible: drive.used; text: tr.i18n("In use"); opacity: 0.8 }
                    QQC2.Button { visible: !drive.used; text: tr.i18n("Use this drive"); onClicked: root.act("fennek-backup use " + root.q(drive.modelData.uuid)) }
                }
            }
            SettingCard {
                visible: root.drives.length === 0
                iconName: "device-notifier"
                title: tr.i18n("No USB drive connected")
                hint: tr.i18n("It appears here as soon as you connect it.")
                Item {}
            }

            Section { text: tr.i18n("How it works") }
            SettingCard {
                iconName: "document-properties"
                title: tr.i18n("Your own folders")
                hint: tr.i18n("Documents, Pictures, Music, Videos and Desktop are copied to the drive.")
                Item {}
            }
            SettingCard {
                iconName: "view-refresh"
                title: tr.i18n("Every hour")
                hint: tr.i18n("While the drive is connected, the copy is brought up to date.")
                Item {}
            }
            SettingCard {
                iconName: "document-revert"
                title: tr.i18n("Earlier versions for a year")
                hint: tr.i18n("Files you change or delete stay on the drive as they were.")
                Item {}
            }
            SettingCard {
                visible: root.status.on
                iconName: "edit-reset"
                title: tr.i18n("Turn off")
                hint: tr.i18n("The copy on the drive stays.")
                QQC2.Button { text: tr.i18n("Turn off"); enabled: !root.busy; onClicked: root.act("fennek-backup off") }
            }
            Item { implicitHeight: Kirigami.Units.gridUnit }
        }
    }
}
