// Fennek welcome: opens once at a new user's first login (and from Start any time). Five calm pages:
// greeting, pick your look (applied right away), what keeps you safe, get your apps, a few tips. Runs as
// fennek-app welcome (see fennek-welcome.desktop).
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasma5support as P5Support
import org.kde.coreaddons as KCoreAddons
import org.kde.kirigami as Kirigami
import org.kde.ki18n

QQC2.ApplicationWindow {
    visible: true
    title: tr.i18n("Welcome")
    width: Kirigami.Units.gridUnit * 44
    height: Kirigami.Units.gridUnit * 30
    minimumWidth: Kirigami.Units.gridUnit * 28
    minimumHeight: Kirigami.Units.gridUnit * 20
    id: root
    property int page: 0
    readonly property string name: {
        const n = kuser.fullName || kuser.loginName || ""
        return n.charAt(0).toUpperCase() + n.slice(1)
    }
    KI18nContext { id: tr; translationDomain: "fennek" }

    KCoreAddons.KUser { id: kuser }
    P5Support.DataSource { id: run; engine: "executable"; onNewData: source => disconnectSource(source) }
    property bool encrypted: false
    P5Support.DataSource {
        engine: "executable"
        connectedSources: ["/usr/libexec/fennek-encryption --device"]
        onNewData: (source, data) => { root.encrypted = data.stdout.trim() !== ""; disconnectSource(source) }
    }

    // Looked up when the apps page opens: the old system's drive can open a little after sign-in.
    property var oldAccounts: []
    onPageChanged: if (page === 3) oldFiles.connectSource("/usr/libexec/fennek-bring-files --found")
    P5Support.DataSource {
        id: oldFiles
        engine: "executable"
        onNewData: (source, data) => { root.oldAccounts = data.stdout.trim().split("\n").filter(n => n); disconnectSource(source) }
    }

    QQC2.Page {
        anchors.fill: parent

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Kirigami.Units.gridUnit * 2.5
            spacing: Kirigami.Units.gridUnit

            StackLayout {
                currentIndex: root.page
                Layout.fillWidth: true
                Layout.fillHeight: true

                // 1. Greeting
                ColumnLayout {
                    spacing: Kirigami.Units.gridUnit
                    Item { Layout.fillHeight: true; Layout.fillWidth: true }   // wide, or the page is only as wide as its text
                    Kirigami.Icon { source: "fennek"; Layout.preferredWidth: 128; Layout.preferredHeight: 128; Layout.alignment: Qt.AlignHCenter }
                    Kirigami.Heading {
                        Layout.alignment: Qt.AlignHCenter
                        text: tr.i18n("Welcome to Fennek OS") + (root.name ? ", " + root.name : "")
                        level: 1; type: Kirigami.Heading.Type.Primary
                    }
                    QQC2.Label {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.maximumWidth: Kirigami.Units.gridUnit * 30
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.Wrap
                        opacity: 0.8
                        text: tr.i18n("Your desktop is ready. A familiar place, private by default, and built to keep you safe. Let's set it up the way you like.")
                    }
                    Item { Layout.fillHeight: true }
                }

                // 2. Look
                ColumnLayout {
                    spacing: Kirigami.Units.gridUnit
                    Kirigami.Heading { text: tr.i18n("Pick your look"); level: 2; type: Kirigami.Heading.Type.Primary }
                    QQC2.Label { text: tr.i18n("You can change it later in Settings."); opacity: 0.7 }
                    RowLayout {
                        spacing: Kirigami.Units.gridUnit * 2
                        Layout.alignment: Qt.AlignHCenter
                        Layout.topMargin: Kirigami.Units.gridUnit
                        Repeater {
                            model: [
                                { label: tr.i18n("Light"), lnf: "org.fennek.desktop", auto: false, top: "#f4f2f8", bar: "#eceaf2" },
                                { label: tr.i18n("Dark"), lnf: "org.fennek.dark.desktop", auto: false, top: "#26232e", bar: "#18161d" },
                                // Light by day, dark at night (the same switch as "Automatic" in KDE's Quick Settings).
                                { label: tr.i18n("Day & Night"), lnf: "", auto: true, top: "#8c88a0", bar: "#3a3644" }
                            ]
                            delegate: ColumnLayout {
                                spacing: Kirigami.Units.largeSpacing
                                QQC2.Button {
                                    Layout.preferredWidth: Kirigami.Units.gridUnit * 10
                                    Layout.preferredHeight: Kirigami.Units.gridUnit * 8
                                    onClicked: run.connectSource(modelData.auto
                                        ? "kwriteconfig6 --file kdeglobals --group KDE --key AutomaticLookAndFeel true"
                                        : "sh -c 'kwriteconfig6 --file kdeglobals --group KDE --key AutomaticLookAndFeel false; plasma-apply-lookandfeel --apply " + modelData.lnf + "'")
                                    contentItem: Item {
                                        Rectangle {   // a tiny desktop preview: window + taskbar
                                            anchors.fill: parent
                                            anchors.margins: 4
                                            radius: 6
                                            gradient: Gradient {
                                                GradientStop { position: 0; color: "#2a1f4a" }
                                                GradientStop { position: 1; color: "#c8743a" }
                                            }
                                            Rectangle {
                                                x: parent.width * 0.15; y: parent.height * 0.15
                                                width: parent.width * 0.6; height: parent.height * 0.55
                                                radius: 4; color: modelData.top
                                            }
                                            Rectangle {
                                                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                                                height: parent.height * 0.12
                                                color: modelData.bar
                                            }
                                        }
                                    }
                                }
                                QQC2.Label { text: modelData.label; Layout.alignment: Qt.AlignHCenter }
                            }
                        }
                    }
                    Item { Layout.fillHeight: true; Layout.fillWidth: true }
                }

                // 3. Safety
                ColumnLayout {
                    spacing: Kirigami.Units.largeSpacing
                    Kirigami.Heading { text: tr.i18n("What keeps you safe"); level: 2; type: Kirigami.Heading.Type.Primary }
                    // Encrypted: nothing else opens the files if that password is forgotten, and the installer doesn't make a key.
                    RowLayout {
                        visible: root.encrypted
                        spacing: Kirigami.Units.gridUnit
                        Layout.fillWidth: true
                        Kirigami.Icon { source: "fennek-settings-privacy"; Layout.preferredWidth: 40; Layout.preferredHeight: 40 }
                        ColumnLayout {
                            spacing: 0
                            Layout.fillWidth: true
                            QQC2.Label { text: tr.i18n("Make your recovery key now"); font.weight: Font.DemiBold }
                            QQC2.Label {
                                text: tr.i18n("Your files are encrypted. If you forget that password, only this key can open them.")
                                opacity: 0.75; wrapMode: Text.Wrap; Layout.fillWidth: true
                            }
                        }
                        QQC2.Button {
                            highlighted: true
                            text: tr.i18n("Make a key")
                            onClicked: run.connectSource("/usr/libexec/fennek-encryption")
                        }
                    }
                    Repeater {
                        model: [
                            { icon: "fennek-settings-privacy", title: tr.i18n("No telemetry"),
                              text: tr.i18n("Nothing about you is sent anywhere."), cmd: "" },
                            { icon: "fennek-firewall", title: tr.i18n("Firewall"),
                              text: tr.i18n("Nobody on the network can connect in. Choose which apps may use the internet."),
                              cmd: "fennek-app settings firewall" },
                            { icon: "fennek-quarantine", title: tr.i18n("Download guard"),
                              text: tr.i18n("New downloads are checked; threats go to quarantine."), cmd: "fennek-quarantine" },
                            { icon: "folder-documents", title: tr.i18n("Earlier versions of your files"),
                              text: tr.i18n("Kept every hour. Right-click a file: Restore previous versions."), cmd: "" }
                        ]
                        delegate: RowLayout {
                            spacing: Kirigami.Units.gridUnit
                            Layout.fillWidth: true
                            Kirigami.Icon { source: modelData.icon; Layout.preferredWidth: 40; Layout.preferredHeight: 40 }
                            ColumnLayout {
                                spacing: 0
                                Layout.fillWidth: true
                                QQC2.Label { text: modelData.title; font.weight: Font.DemiBold }
                                QQC2.Label { text: modelData.text; opacity: 0.75; wrapMode: Text.Wrap; Layout.fillWidth: true }
                            }
                            QQC2.Button {
                                visible: modelData.cmd !== ""
                                text: tr.i18n("Open")
                                onClicked: run.connectSource(modelData.cmd)
                            }
                        }
                    }
                    Item { Layout.fillHeight: true }
                }

                // 4. Your apps: the ones people bring with them, one click to their Store page (Install is there).
                ColumnLayout {
                    spacing: Kirigami.Units.largeSpacing
                    Kirigami.Heading { text: tr.i18n("Get your apps"); level: 2; type: Kirigami.Heading.Type.Primary }
                    RowLayout {
                        visible: root.oldAccounts.length > 0
                        spacing: Kirigami.Units.gridUnit
                        Layout.fillWidth: true
                        Kirigami.Icon { source: "fennek-set-bringfiles"; Layout.preferredWidth: 40; Layout.preferredHeight: 40 }
                        ColumnLayout {
                            spacing: 0
                            Layout.fillWidth: true
                            QQC2.Label { text: tr.i18n("Bring your files from your old system"); font.weight: Font.DemiBold }
                            QQC2.Label {
                                text: tr.i18n("Found: %1. Copies folders and bookmarks; the old system keeps everything.", root.oldAccounts.join(", "))
                                textFormat: Text.PlainText
                                opacity: 0.75; wrapMode: Text.Wrap; Layout.fillWidth: true
                            }
                        }
                        QQC2.Button {
                            highlighted: true
                            text: tr.i18n("Choose")
                            onClicked: run.connectSource("setsid -f /usr/libexec/fennek-bring-files >/dev/null 2>&1")
                        }
                    }
                    QQC2.Label {
                        visible: root.oldAccounts.length === 0
                        text: tr.i18n("Coming from another system? Sign in to your browser and your bookmarks and passwords come along. If you kept that system, its files are on the Home page in Files.")
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }
                    QQC2.Label {
                        text: tr.i18n("Opens the app in the Store; click Install there. More apps: Store in Start.")
                        opacity: 0.7
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }
                    GridLayout {
                        columns: 3
                        columnSpacing: Kirigami.Units.largeSpacing
                        rowSpacing: Kirigami.Units.smallSpacing
                        Layout.fillWidth: true
                        Repeater {
                            model: [
                                ["Steam", "fennek-get-steam", "com.valvesoftware.Steam"],
                                ["Heroic", "fennek-get-games", "com.heroicgameslauncher.hgl"],
                                ["Lutris", "fennek-get-games", "net.lutris.Lutris"],
                                ["Discord", "discord", "com.discordapp.Discord"],
                                ["Spotify", "spotify-client", "com.spotify.Client"],
                                ["Google Chrome", "google-chrome", "com.google.Chrome"],
                                ["Microsoft Edge", "microsoft-edge", "com.microsoft.Edge"],
                                ["VLC", "vlc", "org.videolan.VLC"],
                                ["OBS Studio", "com.obsproject.Studio", "com.obsproject.Studio"],
                                ["Telegram", "telegram", "org.telegram.desktop"],
                                ["Zoom", "Zoom", "us.zoom.Zoom"],
                                ["GIMP", "gimp", "org.gimp.GIMP"],
                                ["VS Code", "vscode", "com.visualstudio.code"],
                                ["Leonote", "fennek-get-leonote", "", "xdg-open https://leonote.app"],
                                ["MPV Player", "fennek-get-mpv", "", "/usr/libexec/fennek-get-mpv"],
                                ["LibreOffice", "fennek-get-office", "", "/usr/libexec/fennek-get-app org.libreoffice.LibreOffice LibreOffice fennek-get-libreoffice"],
                                ["Thunderbird", "fennek-get-mail", "", "/usr/libexec/fennek-get-app org.mozilla.Thunderbird Thunderbird fennek-get-thunderbird"]
                            ]
                            delegate: QQC2.ItemDelegate {
                                required property var modelData
                                Layout.fillWidth: true
                                onClicked: run.connectSource(modelData[2]
                                    ? "plasma-discover --application appstream://" + modelData[2]
                                    : "setsid -f " + modelData[3] + " >/dev/null 2>&1")
                                contentItem: RowLayout {
                                    spacing: Kirigami.Units.largeSpacing
                                    Kirigami.Icon {
                                        source: modelData[1]
                                        fallback: "plasmadiscover"
                                        Layout.preferredWidth: Kirigami.Units.iconSizes.medium
                                        Layout.preferredHeight: Layout.preferredWidth
                                    }
                                    QQC2.Label { text: modelData[0]; Layout.fillWidth: true; elide: Text.ElideRight }
                                    QQC2.Label { text: tr.i18n("Get"); color: Kirigami.Theme.linkColor }
                                }
                            }
                        }
                    }
                    Item { Layout.fillHeight: true }
                }

                // 5. Tips
                ColumnLayout {
                    spacing: Kirigami.Units.largeSpacing
                    Kirigami.Heading { text: tr.i18n("You're all set"); level: 2; type: Kirigami.Heading.Type.Primary }
                    Repeater {
                        model: [
                            ["Super + E", tr.i18n("Files")],
                            ["Super + I", tr.i18n("Settings")],
                            ["Ctrl + Shift + Esc", tr.i18n("Task Manager")],
                            ["Super + Shift + S", tr.i18n("Screenshot of a part of the screen")],
                            ["Super + Tab", tr.i18n("All open windows")],
                            ["Super + A", tr.i18n("Notifications and quick settings")],
                            ["Super + R", tr.i18n("Launch: an app, a file or a command")],
                            [tr.i18n("Double-click a .exe"),
                             tr.i18n("Unknown programs run in a safe sandbox")]
                        ]
                        delegate: RowLayout {
                            spacing: Kirigami.Units.gridUnit
                            QQC2.Label {
                                text: modelData[0]
                                font.weight: Font.DemiBold
                                Layout.preferredWidth: Kirigami.Units.gridUnit * 11
                            }
                            QQC2.Label { text: modelData[1]; opacity: 0.8 }
                        }
                    }
                    Item { Layout.fillHeight: true }
                    // Fennek OS is free, built by one person: where to say hi or help (opens only when clicked).
                    QQC2.Label {
                        text: tr.i18n("Fennek OS is free, with no ads and no tracking, made by one person and a fox.")
                        opacity: 0.7
                        wrapMode: Text.Wrap
                        Layout.fillWidth: true
                    }
                    RowLayout {
                        spacing: Kirigami.Units.smallSpacing
                        Repeater {
                            model: [[tr.i18n("Support it"), "fennek-set-support", ""],
                                    ["Discord", "im-user", "https://discord.gg/UpmNHxT7PF"],
                                    [tr.i18n("Website"), "internet-web-browser", "https://fennekos.org"]]
                            delegate: QQC2.Button {
                                required property var modelData
                                text: modelData[0]
                                icon.name: modelData[1]
                                flat: true
                                onClicked: modelData[2] ? Qt.openUrlExternally(modelData[2]) : run.connectSource("fennek-app settings support")
                            }
                        }
                    }
                }
            }

            RowLayout {   // page dots + navigation
                Layout.fillWidth: true
                Row {
                    spacing: 8
                    Repeater {
                        model: 5
                        Rectangle {
                            width: 8; height: 8; radius: 4
                            color: Kirigami.Theme.linkColor
                            opacity: index === root.page ? 1 : 0.3
                        }
                    }
                }
                Item { Layout.fillWidth: true }
                QQC2.Button {
                    text: tr.i18n("Back")
                    visible: root.page > 0
                    onClicked: root.page--
                }
                QQC2.Button {
                    highlighted: true
                    text: root.page < 4 ? tr.i18n("Next") : tr.i18n("Start using Fennek OS")
                    onClicked: root.page < 4 ? root.page++ : Qt.quit()
                }
            }
        }
    }
}
