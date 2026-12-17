// Super+X: the classic quick-link menu at the bottom-left (same links as Start's right-click menu).
// Click one or use the arrow keys; press Escape or click elsewhere to close. The fennekwinx KWin script puts it above Start.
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
    height: list.implicitHeight + 12
    color: "transparent"   // the card below has round corners

    property bool hasWindows: false
    P5Support.DataSource {
        engine: "executable"
        connectedSources: ["test -e /run/fennek/has-windows"]
        onNewData: (source, data) => { root.hasWindows = data["exit code"] === 0; disconnectSource(source) }
    }
    readonly property var links: [
        [tr.i18n("Installed apps"), "fennek-set-defaultapps", "fennek-app installedapps"],
        [tr.i18n("Power options"), "fennek-set-power", "fennek-app settings kcm_powerdevilprofilesconfig"],
        [tr.i18n("System"), "fennek-settings-system", "kinfocenter"],
        [tr.i18n("Network connections"), "fennek-settings-network", "fennek-app settings kcm_networkmanagement"],
        [tr.i18n("Storage"), "filelight", "filelight"],
        [tr.i18n("Disk management"), "drive-harddisk", "partitionmanager"],
        [],
        [tr.i18n("Terminal"), "utilities-terminal", "konsole"],
        [tr.i18n("Task Manager"), "fennek-taskmanager", "fennek-app taskmanager"],
        [tr.i18n("Settings"), "fennek-settings", "fennek-app settings"],
        [tr.i18n("File Explorer"), "file-manager", "dolphin"],
        [tr.i18n("Launch"), "fennek-run", "fennek-app run"],
        [],
        ...(hasWindows ? [[tr.i18n("Restart to Windows"), "system-reboot", "fennek-reboot-windows"]] : []),
        [tr.i18n("Shut down or sign out"), "system-shutdown", "dbus-send --session --dest=org.kde.LogoutPrompt --type=method_call /LogoutPrompt org.kde.LogoutPrompt.promptAll"],
        [tr.i18n("Desktop"), "user-desktop", "dbus-send --session --dest=org.kde.kglobalaccel --type=method_call /component/kwin org.kde.kglobalaccel.Component.invokeShortcut string:'Fennek Show Desktop'"]
    ]

    // Started detached, so it keeps running after this menu closes.
    P5Support.DataSource { id: run; engine: "executable"; onNewData: source => { disconnectSource(source); Qt.quit() } }
    function open(cmd) { root.visible = false; bye.start(); run.connectSource("setsid -f " + cmd + " >/dev/null 2>&1") }
    Timer { id: bye; interval: 2000; onTriggered: Qt.quit() }   // never lingers hidden

    property bool wasActive: false   // closes when you click elsewhere (after it had the focus once)
    onActiveChanged: { if (active) wasActive = true; else if (wasActive && visible) Qt.quit() }
    Shortcut { sequences: ["Escape", "Meta+X"]; onActivated: Qt.quit() }

    Rectangle {
        anchors.fill: parent
        radius: 12
        color: Kirigami.Theme.backgroundColor
        border.color: Qt.alpha(Kirigami.Theme.textColor, 0.16)
    }
    ColumnLayout {
        id: list
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 6 }
        spacing: 0
        focus: true   // nothing is marked until the mouse or an arrow key picks a row
        Keys.onDownPressed: nextItemInFocusChain(true).forceActiveFocus()
        Keys.onUpPressed: nextItemInFocusChain(false).forceActiveFocus()
        Repeater {
            model: root.links
            delegate: Loader {
                required property var modelData
                Layout.fillWidth: true
                sourceComponent: modelData.length ? item : separator
                Component {
                    id: separator
                    Item {
                        implicitHeight: 9
                        Rectangle { anchors { fill: parent; margins: 4; leftMargin: 10; rightMargin: 10 } color: Qt.alpha(Kirigami.Theme.textColor, 0.14) }
                    }
                }
                Component {
                    id: item
                    QQC2.AbstractButton {
                        id: link
                        text: modelData[0]
                        implicitHeight: 36
                        leftPadding: 10
                        rightPadding: 10
                        hoverEnabled: true
                        onHoveredChanged: if (hovered) forceActiveFocus()   // one mark for mouse and keyboard
                        onClicked: root.open(modelData[2])
                        Keys.onReturnPressed: clicked()
                        Keys.onEnterPressed: clicked()
                        Keys.onDownPressed: nextItemInFocusChain(true).forceActiveFocus()
                        Keys.onUpPressed: nextItemInFocusChain(false).forceActiveFocus()
                        background: Rectangle {
                            radius: 8
                            color: link.pressed ? Qt.darker(Kirigami.Theme.highlightColor, 1.2) : link.activeFocus ? Kirigami.Theme.highlightColor : "transparent"
                        }
                        contentItem: RowLayout {
                            spacing: 12
                            Kirigami.Icon {
                                source: modelData[1]
                                isMask: modelData[1].startsWith("system-")   // the line icons; the others have their own colours
                                color: isMask ? label.color : "transparent"
                                implicitWidth: 22
                                implicitHeight: 22
                            }
                            QQC2.Label {
                                id: label
                                text: link.text
                                color: link.activeFocus ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }
                    }
                }
            }
        }
    }
}
