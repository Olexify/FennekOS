// Super+X: the classic quick-link menu at the bottom-left (same links as Start's right-click menu).
// Click one, or press Escape / click elsewhere to close. The fennekwinx KWin script puts it above Start.
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami
import org.kde.ki18n

QQC2.ApplicationWindow {
    id: root
    KI18nContext { id: tr; translationDomain: "fennek" }   // Fennek's own words in the person's language
    visible: true
    title: tr.i18n("Quick links")
    flags: Qt.FramelessWindowHint | Qt.Tool
    width: Kirigami.Units.gridUnit * 15
    height: list.implicitHeight + Kirigami.Units.smallSpacing * 2
    color: Kirigami.Theme.backgroundColor

    property bool hasWindows: false
    P5Support.DataSource {
        engine: "executable"
        connectedSources: ["test -e /run/fennek/has-windows"]
        onNewData: (source, data) => { root.hasWindows = data["exit code"] === 0; disconnectSource(source) }
    }
    readonly property var links: [
        [tr.i18n("Installed apps"), "fennek-set-defaultapps", "fennek-app installedapps"],
        [tr.i18n("Power options"), "preferences-system-power-management", "fennek-app settings kcm_powerdevilprofilesconfig"],
        [tr.i18n("System"), "hwinfo", "kinfocenter"],
        [tr.i18n("Network connections"), "network-wired", "fennek-app settings kcm_networkmanagement"],
        [tr.i18n("Storage"), "drive-harddisk", "filelight"],
        [tr.i18n("Disk management"), "partitionmanager", "partitionmanager"],
        [],
        [tr.i18n("Terminal"), "utilities-terminal", "konsole"],
        [tr.i18n("Task Manager"), "fennek-taskmanager", "fennek-app taskmanager"],
        [tr.i18n("Settings"), "fennek-settings", "fennek-app settings"],
        [tr.i18n("File Explorer"), "system-file-manager", "dolphin"],
        [tr.i18n("Launch"), "system-search", "fennek-app run"],
        [],
        ...(hasWindows ? [[tr.i18n("Restart to Windows"), "system-reboot", "fennek-reboot-windows"]] : []),
        [tr.i18n("Shut down or sign out"), "system-shutdown", "dbus-send --session --dest=org.kde.LogoutPrompt --type=method_call /LogoutPrompt org.kde.LogoutPrompt.promptAll"],
        [tr.i18n("Desktop"), "user-desktop", "dbus-send --session --dest=org.kde.kglobalaccel --type=method_call /component/kwin org.kde.kglobalaccel.Component.invokeShortcut string:'Fennek Show Desktop'"]
    ]

    // Started detached, so it keeps running after this menu closes.
    P5Support.DataSource { id: run; engine: "executable"; onNewData: source => { disconnectSource(source); Qt.quit() } }
    function open(cmd) { root.visible = false; bye.start(); run.connectSource("setsid -f " + cmd) }
    Timer { id: bye; interval: 2000; onTriggered: Qt.quit() }   // never lingers hidden

    property bool wasActive: false   // closes when you click elsewhere (after it had the focus once)
    onActiveChanged: { if (active) wasActive = true; else if (wasActive && visible) Qt.quit() }
    Shortcut { sequences: ["Escape", "Meta+X"]; onActivated: Qt.quit() }

    Rectangle {   // thin frame
        anchors.fill: parent
        color: "transparent"
        border.color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.15)
    }
    ColumnLayout {
        id: list
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: Kirigami.Units.smallSpacing }
        spacing: 0
        Repeater {
            model: root.links
            delegate: Loader {
                required property var modelData
                Layout.fillWidth: true
                sourceComponent: modelData.length ? item : separator
                Component {
                    id: separator
                    Kirigami.Separator { Layout.fillWidth: true; Layout.margins: Kirigami.Units.smallSpacing }
                }
                Component {
                    id: item
                    QQC2.ItemDelegate {
                        text: modelData[0]
                        icon.name: modelData[1]
                        onClicked: root.open(modelData[2])
                    }
                }
            }
        }
    }
}
