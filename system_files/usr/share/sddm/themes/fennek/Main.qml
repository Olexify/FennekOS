// Fennek OS sign-in, classic layout: first a lock screen (wallpaper + big clock bottom-left);
// any key or click reveals the sign-in (blurred wallpaper, round picture, name, password with inline arrow,
// power icons bottom-right). SDDM theme API: sddm, userModel, sessionModel, config.
import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import SddmComponents 2.0 as Sddm
import org.kde.plasma.private.keyboardindicator as KeyboardIndicator
import org.kde.plasma.workspace.keyboardlayout as KeyboardLayouts
import org.kde.ki18n

Rectangle {
    id: root
    width: 1920
    height: 1080
    color: "#16122b"

    // SDDM's own keyboard object knows nothing under Wayland: these ask KWin, as the taskbar does.
    KeyboardIndicator.KeyState { id: capsLock; key: Qt.Key_CapsLock }
    KeyboardLayouts.KeyboardLayout { id: keyboardLayout }
    readonly property var layouts: keyboardLayout.layoutsList || []

    property bool signIn: false
    property int userIndex: userModel.lastIndex >= 0 ? userModel.lastIndex : 0
    property string userName: userModel.data(userModel.index(userIndex, 0), Qt.UserRole + 1) || ""
    property string realName: userModel.data(userModel.index(userIndex, 0), Qt.UserRole + 2) || userName
    property string userIcon: userModel.data(userModel.index(userIndex, 0), Qt.UserRole + 4) || ""

    readonly property string lang: Qt.locale().name.slice(0, 2)
    readonly property var greetings: ({ uk: ["Доброї ночі", "Доброго ранку", "Добрий день", "Добрий вечір"],
                                                de: ["Hallo", "Guten Morgen", "Guten Tag", "Guten Abend"] })[lang] || ["Good night", "Good morning", "Good afternoon", "Good evening"]
    // The buttons, the password box and Caps Lock speak every language KDE's own sign-in screen does (its translations).
    readonly property bool english: Qt.locale().name.startsWith("en") || Qt.locale().name === "C"
    KI18nContext { id: kde; translationDomain: "plasma-desktop-sddm-theme" }
    function tr(context, kdeText, ours) { return english ? ours : kde.i18nc(context, kdeText) }
    property int hour: new Date().getHours()
    readonly property string greeting: greetings[hour < 5 ? 0 : hour < 12 ? 1 : hour < 18 ? 2 : 3]
    readonly property string font: "Inter"

    function reveal() {
        if (!signIn) {
            signIn = true
            password.forceActiveFocus()
        }
    }
    function tryLogin() {
        message.text = ""
        sddm.login(userName, password.text, sessionModel.lastIndex >= 0 ? sessionModel.lastIndex : 0)
    }

    Connections {
        target: sddm
        function onLoginFailed() {
            password.text = ""
            message.text = ({ uk: "Неправильний пароль. Спробуйте ще раз.", de: "Das Passwort ist falsch. Versuchen Sie es erneut." })[root.lang]
                           || "The password is incorrect. Try again."
            password.forceActiveFocus()
        }
    }

    Image {
        id: wallpaper
        anchors.fill: parent
        source: config.background
        fillMode: Image.PreserveAspectCrop
        visible: false
    }
    MultiEffect {
        anchors.fill: parent
        source: wallpaper
        blurEnabled: root.signIn
        blur: root.signIn ? 1.0 : 0.0
        blurMax: 48
        brightness: root.signIn ? -0.15 : 0.0
        Behavior on blur { NumberAnimation { duration: 250 } }
    }

    // ---- Lock stage: big clock bottom-left, like the classic desktop ----
    Column {
        visible: !root.signIn
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.margins: Math.round(root.height * 0.07)
        Text {
            id: time
            color: "white"
            font.family: root.font
            font.pixelSize: Math.round(root.height * 0.11)
            font.weight: Font.Light
        }
        Text {
            id: date
            color: "white"
            font.family: root.font
            font.pixelSize: Math.round(root.height * 0.035)
        }
        Text {
            text: root.greeting
            color: "white"
            opacity: 0.85
            font.family: root.font
            font.pixelSize: Math.round(root.height * 0.028)
            topPadding: Math.round(root.height * 0.012)
        }
    }
    Timer {
        interval: 1000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: {
            const now = new Date()
            time.text = Qt.formatTime(now, Qt.locale().timeFormat(Locale.ShortFormat))
            date.text = now.toLocaleDateString(Qt.locale(), "dddd, d MMMM")
            root.hour = now.getHours()
        }
    }

    // ---- Sign-in stage ----
    Column {
        visible: root.signIn
        anchors.centerIn: parent
        spacing: 22

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.greeting
            color: "white"
            opacity: 0.85
            font.family: root.font
            font.pixelSize: 26
        }
        Rectangle {   // round picture
            anchors.horizontalCenter: parent.horizontalCenter
            width: 192; height: 192; radius: 96
            color: "#3b3155"
            border.color: Qt.rgba(1, 1, 1, 0.35)
            border.width: 2
            clip: true
            Image {
                id: face
                anchors.fill: parent
                source: /\/faces\/\.face\.icon$/.test(root.userIcon) ? "" : root.userIcon   // no picture chosen: the first letter
                fillMode: Image.PreserveAspectCrop
                visible: false
            }
            MultiEffect {
                anchors.fill: parent
                source: face
                maskEnabled: true
                maskSource: ShaderEffectSource {
                    sourceItem: Rectangle { width: 192; height: 192; radius: 96 }
                }
                visible: face.status === Image.Ready
            }
            Text {
                anchors.centerIn: parent
                visible: face.status !== Image.Ready
                text: (root.realName || "?").charAt(0).toUpperCase()
                color: "white"
                font.pixelSize: 84
            }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.realName
            color: "white"
            font.family: root.font
            font.weight: Font.DemiBold
            font.pixelSize: 34
        }
        Item {   // rounded frosted password field, arrow inside
            anchors.horizontalCenter: parent.horizontalCenter
            width: 320; height: 44
            Rectangle {   // soft violet glow while typing
                anchors.fill: parent
                anchors.margins: -3
                radius: 25
                color: "transparent"
                border.color: "#9b7be0"
                border.width: 3
                opacity: password.activeFocus ? 0.6 : 0
                Behavior on opacity { NumberAnimation { duration: 150 } }
            }
            TextField {
                id: password
                anchors.fill: parent
                echoMode: TextInput.Password
                placeholderText: root.tr("@info:placeholder in textfield", "Password", "Password")
                leftPadding: 18
                rightPadding: 48
                color: "white"
                font.family: root.font
                font.pixelSize: 16
                placeholderTextColor: Qt.rgba(1, 1, 1, 0.6)
                background: Rectangle { radius: 22; color: Qt.rgba(1, 1, 1, 0.16); border.color: Qt.rgba(1, 1, 1, 0.3); border.width: 1 }
                Keys.onReturnPressed: root.tryLogin()
                Keys.onEnterPressed: root.tryLogin()
            }
            Button {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.rightMargin: 5
                width: 34; height: 34
                text: "→"
                font.pixelSize: 18
                onClicked: root.tryLogin()
                background: Rectangle { radius: 17; color: parent.down ? "#5a3a9c" : "#6d45b8" }
                contentItem: Text { text: parent.text; color: "white"; font: parent.font
                                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
            }
        }
        Text {
            id: message
            anchors.horizontalCenter: parent.horizontalCenter
            color: "white"
            font.pixelSize: 16
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: capsLock.locked
            text: root.tr("@info:status", "Caps Lock is on", "Caps Lock is on")
            color: "#ffd18a"
            font.pixelSize: 14
        }
        // The password's language, with two or more: a click moves to the next one.
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: root.layouts.length > 1
            text: root.layouts[keyboardLayout.layout] ? root.layouts[keyboardLayout.layout].shortName.toUpperCase() : ""
            color: "white"
            font.family: root.font
            font.pixelSize: 14
            MouseArea {
                anchors.fill: parent
                anchors.margins: -8
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    keyboardLayout.layout = (keyboardLayout.layout + 1) % root.layouts.length
                    password.forceActiveFocus()
                }
            }
        }
    }

    // ---- Other users, bottom-left (only when there is more than one) ----
    Column {
        visible: root.signIn && userModel.count > 1
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.margins: 32
        spacing: 6
        Repeater {
            model: userModel
            delegate: Text {
                text: (model.realName || model.name)
                color: index === root.userIndex ? "white" : "#d0c8e0"
                font.pixelSize: 18
                font.bold: index === root.userIndex
                MouseArea { anchors.fill: parent; onClicked: { root.userIndex = index; password.text = ""; password.forceActiveFocus() } }
            }
        }
    }

    // ---- Power, bottom-right ----
    Row {
        visible: root.signIn
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 32
        spacing: 18
        Repeater {
            model: [
                { label: root.tr("@action:button Suspend to RAM", "Sleep", "Sleep"), icon: "system-suspend", enabled: sddm.canSuspend, act: function() { sddm.suspend() } },
                { label: root.tr("@action:button", "Restart", "Restart"), icon: "system-reboot", enabled: sddm.canReboot, act: function() { sddm.reboot() } },
                { label: root.tr("@action:button", "Shut Down", "Shut down"), icon: "system-shutdown", enabled: sddm.canPowerOff, act: function() { sddm.powerOff() } }
            ]
            delegate: Image {
                visible: modelData.enabled
                width: 28; height: 28
                sourceSize: Qt.size(width * Screen.devicePixelRatio, height * Screen.devicePixelRatio)
                source: "file:///usr/share/icons/Fennek-Dark/scalable/actions/" + modelData.icon + ".svg"   // the light copies
                opacity: hover.containsMouse ? 1 : 0.85
                Accessible.role: Accessible.Button
                Accessible.name: modelData.label
                ToolTip.visible: hover.containsMouse
                ToolTip.text: modelData.label
                MouseArea { id: hover; anchors.fill: parent; hoverEnabled: true; onClicked: modelData.act() }
            }
        }
    }

    // Any key or click on the lock stage reveals the sign-in.
    MouseArea {
        anchors.fill: parent
        enabled: !root.signIn
        onClicked: root.reveal()
    }
    focus: true
    Keys.onPressed: event => { if (!root.signIn) { root.reveal(); event.accepted = true } }
    Component.onCompleted: forceActiveFocus()
}
