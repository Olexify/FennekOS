// App permissions: what each app may do outside its own box, in plain switches. Store apps (Flatpak) and classic
// programs (.exe, run by fennek-run-exe) on one page. Changes are saved at once and count from the app's next start.
// Behind it: /usr/libexec/fennek-permissions. Shown inside Settings (fennek-app permissions opens Settings on it).
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami
import org.kde.ki18n

Item {
    id: root
    KI18nContext { id: tr; translationDomain: "fennek" }   // Fennek's own words in the person's language
    signal openSetting(string kcm)

    readonly property string helper: "/usr/libexec/fennek-permissions"
    readonly property string listCmd: helper + " list"
    property var apps: []
    property var programs: []
    property bool loaded: false
    // the app whose switches are shown; opened from a taskbar button: fennek-app settings permissions fennek-permissions:ID
    property string open: String(Qt.application.arguments[3] || "").replace(/^fennek-permissions:/, "")

    // [key, label, explanation]
    readonly property var appSwitches: [
        ["network", tr.i18n("Internet"), tr.i18n("Can go online")],
        ["sound", tr.i18n("Sound and microphone"), tr.i18n("Can play sound and hear the microphone")],
        ["devices", tr.i18n("Camera, controllers and other devices"), tr.i18n("Webcam, game controllers, USB devices")],
        ["launch", tr.i18n("Start other programs on this PC"), tr.i18n("For launchers: find and start emulators, games and tools outside its box")]
    ]
    readonly property var folders: [["documents", tr.i18n("Documents")], ["downloads", tr.i18n("Downloads")], ["pictures", tr.i18n("Pictures")],
                                    ["music", tr.i18n("Music")], ["videos", tr.i18n("Videos")], ["home", tr.i18n("Everything in your home")],
                                    ["host", tr.i18n("The whole computer")]]
    readonly property var runModes: [["ask", tr.i18n("Ask each time")], ["sandbox", tr.i18n("In a sandbox")],
                                     ["sandbox-sound", tr.i18n("In a sandbox, with sound")], ["trusted", tr.i18n("Without a sandbox (you trust it)")]]

    function q(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'" }
    function act(args) { run.connectSource(helper + " " + args) }
    function summary(p) {
        const parts = []
        if (p.network) parts.push(tr.i18n("Internet"))
        if (p.host) parts.push(tr.i18n("Whole computer"))
        else if (p.home) parts.push(tr.i18n("Your home"))
        else root.folders.slice(0, 5).forEach(f => { if (p[f[0]]) parts.push(f[1]) })
        if (p.sound) parts.push(tr.i18n("Sound"))
        if (p.devices) parts.push(tr.i18n("Devices"))
        if (p.launch) parts.push(tr.i18n("Starts programs"))
        if (p.other && p.other.length) parts.push(tr.i18n("More (see below)"))
        return parts.length ? parts.join(" · ") : tr.i18n("Nothing outside its box")
    }

    P5Support.DataSource {
        id: run
        engine: "executable"
        connectedSources: [root.listCmd]
        onNewData: (source, data) => {
            disconnectSource(source)
            if (source === root.listCmd) {
                try {
                    const d = JSON.parse(data.stdout)
                    root.apps = d.apps
                    root.programs = d.programs
                } catch (e) {}
                root.loaded = true
            } else {
                connectSource(root.listCmd)   // a change: read back what really applies
            }
        }
    }

    // What a list says while it's empty
    component EmptyCard: QQC2.Pane {
        property string iconName
        property string text
        Layout.fillWidth: true
        Layout.leftMargin: Kirigami.Units.gridUnit * 2
        Layout.rightMargin: Kirigami.Units.gridUnit * 2
        padding: Kirigami.Units.largeSpacing * 1.5
        background: Rectangle { radius: 10; color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.05) }
        contentItem: RowLayout {
            spacing: Kirigami.Units.largeSpacing * 1.5
            Kirigami.Icon { source: iconName; Layout.preferredWidth: Kirigami.Units.iconSizes.medium; Layout.preferredHeight: Kirigami.Units.iconSizes.medium }
            QQC2.Label { text: parent.parent.text; opacity: 0.75; wrapMode: Text.Wrap; Layout.fillWidth: true }
        }
    }

    QQC2.ScrollView {
        anchors.fill: parent
        contentWidth: availableWidth
        ColumnLayout {
            width: parent.width
            spacing: Kirigami.Units.largeSpacing

            QQC2.Label {
                Layout.fillWidth: true
                Layout.margins: Kirigami.Units.gridUnit * 2
                Layout.topMargin: Kirigami.Units.gridUnit
                Layout.bottomMargin: 0
                wrapMode: Text.Wrap
                opacity: 0.75
                text: tr.i18n("Apps run in their own box. Here you choose what each one may reach outside it. "
                    + "Changes are saved at once and count from the app's next start.")
            }

            // ---- Store apps ----
            Kirigami.Heading { text: tr.i18n("Apps"); level: 2; type: Kirigami.Heading.Type.Primary; Layout.leftMargin: Kirigami.Units.gridUnit * 2 }
            EmptyCard {
                visible: root.loaded && root.apps.length === 0
                iconName: "plasmadiscover"
                text: tr.i18n("No apps from the Store yet.")
            }
            Repeater {
                model: root.apps
                delegate: QQC2.Pane {
                    id: appRow
                    required property var modelData
                    readonly property bool expanded: root.open === modelData.id
                    Layout.fillWidth: true
                    Layout.leftMargin: Kirigami.Units.gridUnit * 2
                    Layout.rightMargin: Kirigami.Units.gridUnit * 2
                    padding: Kirigami.Units.smallSpacing
                    background: Rectangle { radius: 10; color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.05) }
                  contentItem: ColumnLayout {
                    spacing: 0
                    QQC2.ItemDelegate {
                        Layout.fillWidth: true
                        background: Rectangle { radius: 8; color: parent.hovered ? Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.07) : "transparent" }
                        onClicked: root.open = appRow.expanded ? "" : appRow.modelData.id
                        contentItem: RowLayout {
                            spacing: Kirigami.Units.largeSpacing
                            Kirigami.Icon {
                                source: appRow.modelData.id
                                fallback: "application-x-executable"
                                Layout.preferredWidth: Kirigami.Units.iconSizes.medium
                                Layout.preferredHeight: Kirigami.Units.iconSizes.medium
                            }
                            ColumnLayout {
                                spacing: 0
                                Layout.fillWidth: true
                                QQC2.Label { textFormat: Text.PlainText; text: appRow.modelData.name; font.weight: Font.DemiBold; elide: Text.ElideRight; Layout.fillWidth: true }
                                QQC2.Label { text: root.summary(appRow.modelData.perms); opacity: 0.65; elide: Text.ElideRight; Layout.fillWidth: true }
                            }
                            Kirigami.Icon { source: appRow.expanded ? "go-up" : "go-down"; Layout.preferredWidth: 16; Layout.preferredHeight: 16; opacity: 0.6 }
                        }
                    }
                    ColumnLayout {   // its switches
                        visible: appRow.expanded
                        Layout.fillWidth: true
                        Layout.leftMargin: Kirigami.Units.gridUnit * 3
                        Layout.rightMargin: Kirigami.Units.largeSpacing
                        Layout.bottomMargin: Kirigami.Units.largeSpacing
                        spacing: Kirigami.Units.smallSpacing
                        Repeater {
                            model: root.appSwitches
                            delegate: RowLayout {
                                required property var modelData
                                Layout.fillWidth: true
                                ColumnLayout {
                                    spacing: 0
                                    Layout.fillWidth: true
                                    QQC2.Label { text: modelData[1] }
                                    QQC2.Label { text: modelData[2]; opacity: 0.6; font: Kirigami.Theme.smallFont; wrapMode: Text.Wrap; Layout.fillWidth: true }
                                }
                                QQC2.Switch {
                                    checked: !!appRow.modelData.perms[modelData[0]]
                                    onToggled: root.act("app " + root.q(appRow.modelData.id) + " " + modelData[0] + (checked ? " on" : " off"))
                                }
                            }
                        }
                        QQC2.Label { text: tr.i18n("Files it can see"); Layout.topMargin: Kirigami.Units.smallSpacing }
                        Flow {
                            Layout.fillWidth: true
                            spacing: Kirigami.Units.smallSpacing
                            Repeater {
                                model: root.folders
                                delegate: QQC2.CheckBox {
                                    required property var modelData
                                    readonly property var p: appRow.modelData.perms
                                    // a wider choice already covers the folder: shown ticked, changed there
                                    readonly property bool covered: !!((modelData[0] !== "host" && p.host) || (modelData[0] !== "home" && modelData[0] !== "host" && p.home))
                                    text: modelData[1]
                                    checked: !!p[modelData[0]] || covered
                                    enabled: !covered
                                    onToggled: root.act("app " + root.q(appRow.modelData.id) + " " + modelData[0] + (checked ? " on" : " off"))
                                }
                            }
                        }
                        // Anything beyond these switches, named plainly (change it in the detailed page)
                        QQC2.Label {
                            visible: (appRow.modelData.perms.other || []).length > 0
                            Layout.fillWidth: true
                            wrapMode: Text.Wrap
                            textFormat: Text.PlainText
                            text: tr.i18n("Also: %1", (appRow.modelData.perms.other || []).join("; "))
                            color: Kirigami.Theme.neutralTextColor
                        }
                        QQC2.Button {
                            visible: appRow.modelData.changed
                            text: tr.i18n("Back to the app's own settings")
                            icon.name: "edit-undo"
                            flat: true
                            onClicked: root.act("reset " + root.q(appRow.modelData.id))
                        }
                    }
                  }
                }
            }

            // ---- Classic programs ----
            Kirigami.Heading {
                text: tr.i18n("Classic programs")
                level: 2; type: Kirigami.Heading.Type.Primary
                Layout.topMargin: Kirigami.Units.largeSpacing
                Layout.leftMargin: Kirigami.Units.gridUnit * 2
            }
            QQC2.Label {
                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.gridUnit * 2
                Layout.rightMargin: Kirigami.Units.gridUnit * 2
                wrapMode: Text.Wrap
                opacity: 0.7
                visible: root.programs.length > 0
                text: tr.i18n("Programs (.exe) you have run. In a sandbox they see only their own folder in Sandbox.")
            }
            EmptyCard {
                visible: root.loaded && root.programs.length === 0
                iconName: "application-x-executable"
                text: tr.i18n("Programs (.exe) appear here after you run them once.")
            }
            Repeater {
                model: root.programs
                delegate: QQC2.Pane {
                    id: progRow
                    required property var modelData
                    readonly property bool boxed: modelData.run === "sandbox" || modelData.run === "sandbox-sound"
                    Layout.fillWidth: true
                    Layout.leftMargin: Kirigami.Units.gridUnit * 2
                    Layout.rightMargin: Kirigami.Units.gridUnit * 2
                    padding: Kirigami.Units.largeSpacing * 1.5
                    background: Rectangle { radius: 10; color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.05) }
                  contentItem: ColumnLayout {
                    spacing: Kirigami.Units.smallSpacing
                  RowLayout {
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.largeSpacing
                    Kirigami.Icon { source: "application-x-ms-dos-executable"; fallback: "application-x-executable"; Layout.preferredWidth: Kirigami.Units.iconSizes.medium; Layout.preferredHeight: Kirigami.Units.iconSizes.medium }
                    ColumnLayout {
                        spacing: 0
                        Layout.fillWidth: true
                        QQC2.Label { textFormat: Text.PlainText; text: progRow.modelData.name; font.weight: Font.DemiBold; elide: Text.ElideMiddle; Layout.fillWidth: true }
                        QQC2.Label { textFormat: Text.PlainText; text: progRow.modelData.path.replace(/^\/(var\/)?home\/[^\/]+/, "~"); opacity: 0.6; elide: Text.ElideMiddle; Layout.fillWidth: true; visible: text !== "" }
                    }
                    QQC2.ComboBox {
                        model: root.runModes.map(m => m[1])
                        currentIndex: Math.max(0, root.runModes.findIndex(m => m[0] === progRow.modelData.run))
                        onActivated: index => root.act("program " + progRow.modelData.sha256 + " run " + root.runModes[index][0])
                    }
                  }
                  RowLayout {   // its switches, on a row of their own: the name keeps its room
                    Layout.leftMargin: Kirigami.Units.iconSizes.medium + Kirigami.Units.largeSpacing
                    spacing: Kirigami.Units.gridUnit
                    QQC2.Switch {
                        text: tr.i18n("Internet")
                        visible: progRow.modelData.run === "sandbox" || progRow.modelData.run === "sandbox-sound"
                        checked: progRow.modelData.internet
                        onToggled: root.act("program " + progRow.modelData.sha256 + " internet " + (checked ? "on" : "off"))
                    }
                    QQC2.Switch {   // the in-game overlay: frames per second, frame times, processor and graphics load
                        text: tr.i18n("Frame rate")
                        checked: progRow.modelData.hud
                        onToggled: root.act("program " + progRow.modelData.sha256 + " hud " + (checked ? "on" : "off"))
                    }
                  }
                    // Your folders it may also see, besides its own one in Sandbox (sandboxed programs only)
                    Flow {
                        visible: progRow.boxed
                        Layout.fillWidth: true
                        Layout.leftMargin: Kirigami.Units.iconSizes.medium + Kirigami.Units.largeSpacing
                        spacing: Kirigami.Units.smallSpacing
                        QQC2.Label { text: tr.i18n("Also sees:"); opacity: 0.7; height: implicitHeight; topPadding: Kirigami.Units.smallSpacing }
                        Repeater {
                            model: root.folders.slice(0, 5)
                            delegate: QQC2.CheckBox {
                                required property var modelData
                                text: modelData[1]
                                checked: progRow.modelData.folders.indexOf(modelData[0]) >= 0
                                onToggled: root.act("program " + progRow.modelData.sha256 + " folder " + modelData[0] + (checked ? " on" : " off"))
                            }
                        }
                    }
                  }
                }
            }

            QQC2.Button {
                Layout.margins: Kirigami.Units.gridUnit * 2
                text: tr.i18n("Every permission, in detail…")
                icon.name: "configure"
                onClicked: root.openSetting("kcm_app-permissions")
            }
        }
    }
}
