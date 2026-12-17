// Ctrl+Alt+Del, the classic way: the screen dims and offers Lock, Switch user, Sign out, Change a password and
// Task Manager; the power button at the bottom-right sleeps, shuts down or restarts. Cancel or Escape goes back.
// The fennekwinx KWin script keeps it above everything.
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami
import org.kde.ki18n
import org.kde.coreaddons as KCoreAddons

QQC2.ApplicationWindow {
    id: root
    KI18nContext { id: tr; translationDomain: "fennek" }   // Fennek's own words in the person's language
    visible: true
    visibility: Window.FullScreen
    flags: Qt.FramelessWindowHint
    title: tr.i18n("Security options")
    color: "transparent"
    background: Rectangle {
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.rgba(0.08, 0.05, 0.16, 0.88) }
            GradientStop { position: 1; color: Qt.rgba(0.03, 0.03, 0.06, 0.95) }
        }
    }
    KCoreAddons.KUser { id: user }
    component Line: Text { color: "white"; textFormat: Text.PlainText; renderType: Text.QtRendering }   // smooth on the see-through screen (no colour fringes)

    readonly property string ksm: "dbus-send --session --type=method_call --dest=org.kde.Shutdown /Shutdown org.kde.Shutdown."
    readonly property var actions: [
        [tr.i18n("Lock"), "loginctl lock-session", "system-lock-screen"],
        [tr.i18n("Switch user"), "dbus-send --session --type=method_call --dest=org.kde.ksmserver /KSMServer org.kde.KSMServerInterface.openSwitchUserDialog", "system-switch-user"],
        [tr.i18n("Sign out"), ksm + "logout", "system-log-out"],
        [tr.i18n("Change a password"), "fennek-app settings kcm_users", "dialog-password"],
        [tr.i18n("Task Manager"), "fennek-app taskmanager", "fennek-activity"]
    ]

    property bool hasWindows: false
    P5Support.DataSource {
        engine: "executable"
        connectedSources: ["test -e /run/fennek/has-windows"]
        onNewData: (source, data) => { root.hasWindows = data["exit code"] === 0; disconnectSource(source) }
    }
    // Started detached, so it keeps running after this screen closes.
    P5Support.DataSource { id: run; engine: "executable"; onNewData: source => { disconnectSource(source); Qt.quit() } }
    function open(cmd) { root.visible = false; bye.start(); run.connectSource("setsid -f " + cmd + " >/dev/null 2>&1") }
    Timer { id: bye; interval: 2000; onTriggered: Qt.quit() }   // never lingers hidden
    Shortcut { sequences: ["Escape"]; onActivated: Qt.quit() }

    ColumnLayout {
        anchors.centerIn: parent
        spacing: 4

        // Who is signed in: the picture, or the first letter, as on the sign-in and lock screens.
        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: 96
            implicitHeight: 96
            radius: 48
            color: "#3b3155"
            border.width: 2
            border.color: Qt.rgba(1, 1, 1, 0.35)
            Line {
                anchors.centerIn: parent
                visible: picture.status !== Image.Ready
                text: (user.fullName || user.loginName || "?").charAt(0).toUpperCase()
                font.pixelSize: 42
            }
            Kirigami.ShadowedImage {
                id: picture
                anchors { fill: parent; margins: 2 }
                radius: width / 2
                color: "transparent"
                source: user.faceIconUrl
                sourceSize: Qt.size(192, 192)
                fillMode: Image.PreserveAspectCrop
            }
        }
        Line {
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: 10
            Layout.bottomMargin: 22
            text: user.fullName || user.loginName
            font { pixelSize: 24; weight: Font.DemiBold }
        }

        Repeater {
            model: root.actions
            delegate: QQC2.AbstractButton {
                id: action
                required property var modelData
                required property int index
                focus: index === 0
                text: modelData[0]
                Layout.preferredWidth: 320
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: Math.max(320, implicitContentWidth + leftPadding + rightPadding)
                implicitHeight: 48
                leftPadding: 18
                rightPadding: 18
                onClicked: root.open(modelData[1])
                Keys.onReturnPressed: clicked()
                Keys.onEnterPressed: clicked()
                Keys.onUpPressed: nextItemInFocusChain(false).forceActiveFocus()
                Keys.onDownPressed: nextItemInFocusChain(true).forceActiveFocus()
                background: Rectangle {
                    radius: 10
                    color: action.pressed ? "#5a3a9c" : action.activeFocus ? "#6d45b8" : Qt.rgba(1, 1, 1, action.hovered ? 0.16 : 0.07)
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, action.activeFocus ? 0.3 : 0.08)
                    Behavior on color { ColorAnimation { duration: 90 } }
                }
                contentItem: RowLayout {
                    spacing: 16
                    Kirigami.Icon { source: action.modelData[2]; isMask: true; color: "white"; implicitWidth: 22; implicitHeight: 22 }
                    Line { text: action.text; font.pixelSize: 17; Layout.fillWidth: true }
                }
            }
        }
    }

    QQC2.AbstractButton {
        id: cancel
        text: tr.i18n("Cancel")
        anchors { right: power.left; rightMargin: 12; verticalCenter: power.verticalCenter }
        leftPadding: 24
        rightPadding: 24
        implicitHeight: 40
        onClicked: Qt.quit()
        Keys.onReturnPressed: clicked()
        Keys.onEnterPressed: clicked()
        background: Rectangle {
            radius: height / 2
            color: Qt.rgba(1, 1, 1, cancel.pressed ? 0.26 : cancel.hovered ? 0.2 : 0.12)
            border.width: cancel.activeFocus ? 2 : 1
            border.color: cancel.activeFocus ? "#9b7be0" : Qt.rgba(1, 1, 1, 0.25)
        }
        contentItem: Line { text: cancel.text; font.pixelSize: 15; verticalAlignment: Text.AlignVCenter }
    }
    QQC2.RoundButton {
        id: power
        icon.name: "system-shutdown"
        icon.color: "white"
        icon.width: 24
        icon.height: 24
        text: tr.i18n("Power")
        display: QQC2.AbstractButton.IconOnly
        flat: true
        anchors { right: parent.right; bottom: parent.bottom; margins: Kirigami.Units.gridUnit * 2 }
        QQC2.ToolTip.text: text
        QQC2.ToolTip.visible: hovered
        onClicked: powerMenu.opened ? powerMenu.close() : powerMenu.open()
        component PowerItem: QQC2.MenuItem {
            id: item
            implicitWidth: Math.max(210, implicitContentWidth + leftPadding + rightPadding)
            height: visible ? 44 : 0
            leftPadding: 14
            rightPadding: 18
            background: Rectangle { radius: 8; color: item.pressed ? "#5a3a9c" : item.highlighted ? "#6d45b8" : "transparent" }
            contentItem: RowLayout {
                spacing: 14
                Kirigami.Icon { source: item.icon.name; isMask: true; color: "white"; implicitWidth: 22; implicitHeight: 22 }
                Line { text: item.text; font.pixelSize: 15; Layout.fillWidth: true }
            }
        }
        QQC2.Menu {
            id: powerMenu
            x: power.width - width
            y: -height - 10
            padding: 6
            closePolicy: QQC2.Popup.CloseOnEscape | QQC2.Popup.CloseOnPressOutsideParent
            background: Rectangle { implicitWidth: 222; radius: 12; color: "#2b2733"; border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.14) }
            PowerItem { text: tr.i18n("Sleep"); icon.name: "system-suspend"; onTriggered: root.open("systemctl suspend") }
            PowerItem { text: tr.i18n("Shut down"); icon.name: "system-shutdown"; onTriggered: root.open(root.ksm + "logoutAndShutdown") }
            PowerItem { text: tr.i18n("Restart"); icon.name: "system-reboot"; onTriggered: root.open(root.ksm + "logoutAndReboot") }
            PowerItem { visible: root.hasWindows; text: tr.i18n("Restart to Windows"); icon.name: "system-reboot"; onTriggered: root.open("fennek-reboot-windows") }
        }
    }
}
