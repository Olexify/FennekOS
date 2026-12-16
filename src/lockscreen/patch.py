"""Fennek OS lock screen: the sign-in screen's look on KDE's own lock screen. Only what is drawn changes; password,
fingerprint, user switching and the fallback stay KDE's. Usage: patch.py <contents/lockscreen>"""
import os, pathlib, re, shutil, sys

d = pathlib.Path(sys.argv[1])


def patch(name, *changes):
    p = d / name
    s = p.read_text()
    for old, new in changes:
        n = len(re.findall(old, s, re.S))
        assert n == 1, f"lock screen: {name} changed upstream ({n} matches): {old[:60]!r}"
        s = re.sub(old, lambda m: new.replace("\\1", m.group(1) if m.groups() else ""), s, flags=re.S)
    tmp = p.with_name(p.name + ".fennek-new")   # never in place: hard-linked base files can come out padded with zeros
    tmp.write_text(s)
    os.replace(tmp, p)


shutil.copy(pathlib.Path(__file__).with_name("FennekClock.qml"), d)

patch("LockScreenUi.qml",
      (r"\n        Clock \{\n            id: clock\n.*?\n        \}\n", '''
        FennekClock {
            id: clock
            property Item shadow: clockShadow
            resting: !lockScreenRoot.uiVisible
            visible: config.alwaysShowClock
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            anchors.margins: Math.round(parent.height * 0.07)
        }

        // Fennek OS: a personal greeting above the picture (time of day, in English, Ukrainian or German).
        PlasmaComponents3.Label {
            id: fennekGreeting
            // The lock screen starts when the lid closes: a lid closed in the evening mustn't say good evening next morning.
            readonly property int hour: clock.now.getHours()
            readonly property string lang: Qt.locale().name.slice(0, 2)
            readonly property var greetings: ({ uk: ["Доброї ночі", "Доброго ранку", "Добрий день", "Добрий вечір"],
                                                        de: ["Hallo", "Guten Morgen", "Guten Tag", "Guten Abend"] })[lang] || ["Good night", "Good morning", "Good afternoon", "Good evening"]
            parent: mainBlock.userList   // comes, goes and shakes with it
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.top
            anchors.bottomMargin: Kirigami.Units.gridUnit
            opacity: 0.85
            color: "white"
            font.pixelSize: 26
            text: greetings[hour < 5 ? 0 : hour < 12 ? 1 : hour < 18 ? 2 : 3]
        }

        // Without a chosen picture: the first letter in a circle, as on the sign-in screen.
        Rectangle {
            parent: mainBlock.userList
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            width: Kirigami.Units.gridUnit * 7   // UserDelegate's faceSize
            height: width
            radius: width / 2
            visible: kscreenlocker_userImage === ""
            color: "#3b3155"
            border.width: 2
            border.color: Qt.rgba(1, 1, 1, 0.35)
            PlasmaComponents3.Label {
                anchors.centerIn: parent
                text: (kscreenlocker_userName || "?").charAt(0).toUpperCase()
                textFormat: Text.PlainText
                color: "white"
                font.pixelSize: parent.height * 0.44
            }
        }
'''),
      (r'(icon\.name: "system-suspend"\n)', '''\\1                        icon.width: Kirigami.Units.iconSizes.medium
                        icon.height: Kirigami.Units.iconSizes.medium
'''),
      (r'(icon\.name: "system-suspend-hibernate"\n)', '''\\1                        icon.width: Kirigami.Units.iconSizes.medium
                        icon.height: Kirigami.Units.iconSizes.medium
'''),
      (r'(icon\.name: "system-switch-user"\n)', '''\\1                        icon.width: Kirigami.Units.iconSizes.medium
                        icon.height: Kirigami.Units.iconSizes.medium
'''))

# The password box: one frosted pill that also holds the round button.
patch("MainBlock.qml",
      (r"(id: passwordLayout\n\s*Layout\.fillWidth: true\n)", "\\1        spacing: 0\n"),
      (r"(id: passwordBox\n)", '''\\1            implicitHeight: 44
            Kirigami.Theme.inherit: false
            Kirigami.Theme.colorSet: Kirigami.Theme.Complementary
            color: "white"
            placeholderTextColor: Qt.rgba(1, 1, 1, 0.6)
            leftPadding: 18
            background: Item {
                Rectangle {
                    x: passwordBox.LayoutMirroring.enabled ? parent.width - width : 0
                    width: passwordLayout.width
                    height: parent.height
                    radius: height / 2
                    color: Qt.rgba(1, 1, 1, 0.16)
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.3)
                }
            }
'''),
      (r"Layout\.preferredHeight: passwordBox\.implicitHeight\n", '''Layout.preferredHeight: 34
            Layout.margins: 5
            Kirigami.Theme.inherit: false
            Kirigami.Theme.colorSet: Kirigami.Theme.Complementary
            icon.width: 16
            icon.height: 16
            icon.color: "white"
            background: Rectangle {
                radius: height / 2
                color: loginButton.down ? Qt.darker(Kirigami.Theme.highlightColor, 1.2)
                     : loginButton.hovered || loginButton.visualFocus ? Qt.lighter(Kirigami.Theme.highlightColor, 1.15) : Kirigami.Theme.highlightColor
            }
'''))
