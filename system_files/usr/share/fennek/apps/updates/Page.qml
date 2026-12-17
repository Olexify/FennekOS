// Fennek Updates: everything about updates in one calm window. Status (up to date / update ready / behind), check
// and install now, automatic updates on or off, when they run, pausing, Store apps, and going back.
// The page itself: shown inside Settings (Update & Recovery > Updates; fennek-app updates opens it there).
// Settings change through /usr/libexec/fennek-update-settings (pkexec).
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami
import org.kde.ki18n

Item {
    id: root
    KI18nContext { id: tr; translationDomain: "fennek" }   // Fennek's own words in the person's language

    readonly property string helper: "/usr/libexec/fennek-update-settings"
    readonly property string settingsCmd: helper + " get"
    readonly property string statusCmd: "rpm-ostree status --json"
    readonly property string checkCmd: "rpm-ostree upgrade --check"
    readonly property string installCmd: "/usr/libexec/fennek-update-run run"
    readonly property string progressCmd: "/usr/libexec/fennek-update-run progress"
    readonly property string releaseCmd: "cat /usr/lib/os-release"
    readonly property string milestonesCmd: "cat /usr/share/fennek/milestones.json"
    readonly property string tagsCmd: "skopeo list-tags docker://ghcr.io/olexify/fennekos"
    readonly property string graphicsCmd: "/usr/libexec/fennek-graphics-check --json"
    property var graphics: ({ edition: "", nvidia: false, secure_boot: "off" })
    readonly property string switchHelper: "pkexec /usr/libexec/fennek-switch-version "
    property bool switching: false      // installing another build or edition
    property string pendingEdition: ""

    property var release: ({})          // os-release: PRETTY_NAME, IMAGE_VERSION, BUILD_ID
    property var milestones: []
    property var earlier: []            // dated signed builds available (newest first)
    property bool loadingEarlier: false
    readonly property string imageRef: booted ? (booted["container-image-reference"] || "") : ""
    readonly property bool arm: imageRef.indexOf("-arm64") >= 0
    readonly property string runningTag: (imageRef.match(/:([^:/]+)$/) || ["", ""])[1]
    readonly property bool onEarlier: runningTag !== "" && !runningTag.startsWith("latest")

    property var settings: ({ auto: true, schedule: { kind: "default" }, paused_until: "", apps_auto: true })
    property var booted: null          // the running version
    property var staged: null          // a downloaded update waiting for restart
    property string state: "idle"      // idle | checking | available | uptodate | installing | failed
    property string detail: ""
    // Where an install is: stage (checking | downloading | installing | ready), parts done of total, size in MB.
    property var prog: ({ stage: "checking", done: 0, total: 0, size: 0 })
    property bool autoRun: false    // an automatic update is running (started by the system, not this window)
    readonly property int step: root.staged ? 3 : ({ checking: 0, idle: 0, downloading: 1, installing: 2, ready: 3 })[prog.stage] ?? 0
    function size(mb) { return Qt.locale().formattedDataSize(mb * 1000000, mb >= 1000 ? 1 : 0, Locale.DataSizeSIFormat) }
    Timer {
        interval: 1000
        repeat: true
        running: root.state === "installing"
        onTriggered: run.connectSource(root.autoRun ? root.statusCmd : root.progressCmd)
    }
    readonly property int daysOld: booted && booted.timestamp ? Math.floor((Date.now() / 1000 - booted.timestamp) / 86400) : 0
    readonly property var weekdays: ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
    readonly property var weekdayNames: [tr.i18n("Monday"), tr.i18n("Tuesday"), tr.i18n("Wednesday"), tr.i18n("Thursday"), tr.i18n("Friday"), tr.i18n("Saturday"), tr.i18n("Sunday")]

    function day(ts) { return new Date(ts * 1000).toLocaleDateString(Qt.locale(), Locale.LongFormat) }
    function set(args) { run.connectSource("pkexec " + helper + " set " + args) }
    function refresh() {
        run.connectSource(settingsCmd); run.connectSource(statusCmd)
        run.connectSource(releaseCmd); run.connectSource(milestonesCmd); run.connectSource(graphicsCmd)
    }
    // Changing the installed version: a clear question first, then the separate helper (fresh password every time).
    property string pendingTag: ""
    function switchTo(tag) { pendingTag = tag; confirmSwitch.open() }
    Kirigami.PromptDialog {
        parent: QQC2.Overlay.overlay   // over the whole window, also inside Settings
        id: confirmSwitch
        title: root.pendingTag === "latest" ? tr.i18n("Return to the latest version?") : tr.i18n("Install the build from %1?", root.tagDate(root.pendingTag))
        subtitle: root.pendingTag === "latest"
            ? tr.i18n("Fennek OS goes back to the newest version and gets updates again. It takes effect after a restart.")
            : tr.i18n("This earlier build misses newer security fixes and gets no updates until you return to the latest. Your files and apps are kept. It takes effect after a restart.")
        standardButtons: Kirigami.Dialog.Ok | Kirigami.Dialog.Cancel
        onAccepted: { root.switching = true; run.connectSource(root.switchHelper + root.pendingTag) }
    }
    Kirigami.PromptDialog {
        parent: QQC2.Overlay.overlay
        id: confirmEdition
        title: root.pendingEdition === "nvidia" ? tr.i18n("Install the NVIDIA edition?") : tr.i18n("Install the standard edition?")
        subtitle: tr.i18n("It downloads now (a few GB) and takes effect after a restart. Your files, apps and settings are kept, and updates keep coming for the new edition.")
        standardButtons: Kirigami.Dialog.Ok | Kirigami.Dialog.Cancel
        onAccepted: { root.switching = true; run.connectSource(root.switchHelper + "--edition " + root.pendingEdition) }
    }
    function tagDate(t) { return t.slice(0, 4) + "-" + t.slice(4, 6) + "-" + t.slice(6, 8) }

    P5Support.DataSource {
        id: run
        engine: "executable"
        onNewData: (source, data) => {
            const code = data["exit code"]
            if (source === root.settingsCmd) {
                try { root.settings = JSON.parse(data.stdout) } catch (e) {}
            } else if (source === root.statusCmd) {
                try {
                    const d = JSON.parse(data.stdout).deployments
                    root.booted = d.find(x => x.booted) || null
                    root.staged = d.find(x => x.staged) || null
                    // An automatic update already running: show it instead of offering another one.
                    const busy = !!JSON.parse(data.stdout).transaction
                    if (busy && root.state !== "installing") { root.autoRun = true; root.state = "installing" }
                    else if (!busy && root.autoRun) { root.autoRun = false; root.state = "idle" }
                } catch (e) {}
            } else if (source === root.graphicsCmd) {
                try { root.graphics = JSON.parse(data.stdout) } catch (e) {}
            } else if (source.startsWith(root.switchHelper)) {
                root.switching = false
                if (code !== 0) { root.state = "failed"; root.detail = (data.stderr || data.stdout).trim() }
                connectSource(root.statusCmd)
            } else if (source === root.releaseCmd) {
                const r = {}
                data.stdout.split("\n").forEach(l => { const m = l.match(/^(\w+)="?([^"]*)"?$/); if (m) r[m[1]] = m[2] })
                root.release = r
            } else if (source === root.milestonesCmd) {
                try { root.milestones = JSON.parse(data.stdout) } catch (e) {}
            } else if (source === root.tagsCmd) {
                root.loadingEarlier = false
                try {
                    const want = root.arm ? /^20\d{6}-arm64$/ : /^20\d{6}$/
                    root.earlier = JSON.parse(data.stdout).Tags.filter(t => want.test(t)).sort().reverse().slice(0, 30)
                } catch (e) { root.earlier = [] }
            } else if (source === root.checkCmd) {
                root.state = code === 0 ? "available" : code === 77 ? "uptodate" : "failed"
                root.detail = code === 0 || code === 77 ? "" : (data.stderr || data.stdout).trim()
            } else if (source === root.progressCmd) {
                try { root.prog = JSON.parse(data.stdout) } catch (e) {}
            } else if (source === root.installCmd) {
                root.state = code === 0 ? "idle" : "failed"
                root.detail = code === 0 ? "" : (data.stderr || data.stdout).trim()
                connectSource(root.statusCmd)
            } else {   // a settings change
                connectSource(root.settingsCmd)
            }
            disconnectSource(source)
        }
        Component.onCompleted: root.refresh()
    }

    QQC2.ScrollView {
        anchors.fill: parent
        contentWidth: availableWidth
        ColumnLayout {
            width: parent.width
            spacing: Kirigami.Units.largeSpacing * 2

            Item { Layout.preferredHeight: Kirigami.Units.gridUnit }
            RowLayout {
                Layout.leftMargin: Kirigami.Units.gridUnit * 2
                spacing: Kirigami.Units.largeSpacing * 2
                Kirigami.Icon { source: "fennek-set-updates"; Layout.preferredWidth: 48; Layout.preferredHeight: 48 }
                ColumnLayout {
                    spacing: 2
                    Kirigami.Heading { text: root.release.PRETTY_NAME || "Fennek OS"; level: 1; type: Kirigami.Heading.Type.Primary }
                    QQC2.Label {
                        opacity: 0.75
                        text: (root.release.IMAGE_VERSION ? tr.i18n("Version %1", root.release.IMAGE_VERSION) : "")
                              + (root.release.BUILD_ID ? " · " + tr.i18n("build %1", root.release.BUILD_ID) : "")
                              + (root.booted ? " · " + tr.i18n("installed %1", root.day(root.booted.timestamp)) : "")
                    }
                }
            }

            // Status: what matters right now, with the one button for it.
            Rectangle {
                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.gridUnit * 2
                Layout.rightMargin: Kirigami.Units.gridUnit * 2
                implicitHeight: statusRow.implicitHeight + Kirigami.Units.gridUnit * 2
                radius: 10
                color: Qt.rgba(Kirigami.Theme.highlightColor.r, Kirigami.Theme.highlightColor.g, Kirigami.Theme.highlightColor.b, 0.10)
                RowLayout {
                    id: statusRow
                    anchors { fill: parent; margins: Kirigami.Units.gridUnit }
                    spacing: Kirigami.Units.gridUnit
                    Kirigami.Icon {
                        Layout.preferredWidth: 40; Layout.preferredHeight: 40
                        source: root.staged ? "system-reboot" : root.state === "available" ? "update-high"
                              : root.state === "installing" ? "download" : root.state === "checking" ? "view-refresh"
                              : root.state === "failed" ? "dialog-warning" : "checkmark"
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        Kirigami.Heading {
                            level: 3; type: Kirigami.Heading.Type.Primary
                            text: root.staged ? tr.i18n("An update is ready")
                                : root.state === "checking" ? tr.i18n("Checking for updates…")
                                : root.state === "installing" ? (root.autoRun ? tr.i18n("Updating in the background…")
                                    : [tr.i18n("Getting ready…"), tr.i18n("Downloading the update…"), tr.i18n("Installing…"), tr.i18n("Finishing…")][root.step])
                                : root.state === "available" ? tr.i18n("An update is available")
                                : root.state === "failed" ? tr.i18n("That didn't work")
                                : tr.i18n("You're up to date")
                        }
                        QQC2.Label {
                            Layout.fillWidth: true
                            wrapMode: Text.Wrap
                            opacity: 0.8
                            text: root.staged ? tr.i18n("Restart to finish. Your files and apps stay as they are.")
                                : root.state === "available" ? tr.i18n("It downloads in the background; you finish it with a restart.")
                                : root.state === "failed" ? (root.detail || tr.i18n("Check your internet connection and try again."))
                                : root.state === "installing" ? (root.prog.stage === "downloading" && root.prog.total
                                    ? tr.i18n("Part %1 of %2", Math.min(root.prog.done + 1, root.prog.total), root.prog.total)
                                      + (root.prog.size ? " · " + tr.i18n("%1 in total", root.size(root.prog.size)) : "")
                                    : tr.i18n("You can keep working; this window can stay open or be closed."))
                                : root.state === "uptodate" ? tr.i18n("Checked just now.")
                                : root.state === "idle" ? (root.settings.metered_now && !root.settings.on_metered
                                        ? tr.i18n("You're on a metered connection: automatic updates wait. You can still update now.")
                                        : tr.i18n("Updates arrive by themselves; you can also check now.")) : ""
                        }
                        QQC2.ProgressBar {
                            Layout.fillWidth: true
                            Layout.topMargin: Kirigami.Units.smallSpacing
                            visible: root.state === "installing"
                            indeterminate: root.prog.stage !== "downloading" || !root.prog.total
                            from: 0
                            to: Math.max(1, root.prog.total)
                            value: root.prog.done
                        }
                        // The steps: check, download, install, restart (done ones ticked, the current one bold).
                        RowLayout {
                            Layout.topMargin: Kirigami.Units.smallSpacing
                            visible: root.state === "installing" || !!root.staged
                            spacing: Kirigami.Units.smallSpacing
                            Repeater {
                                model: [tr.i18n("Check"), tr.i18n("Download"), tr.i18n("Install"), tr.i18n("Restart")]
                                RowLayout {
                                    required property string modelData
                                    required property int index
                                    spacing: Kirigami.Units.smallSpacing
                                    Rectangle {
                                        implicitWidth: Kirigami.Units.gridUnit
                                        implicitHeight: implicitWidth
                                        radius: width / 2
                                        color: index < root.step ? Kirigami.Theme.positiveTextColor
                                             : index === root.step ? Kirigami.Theme.highlightColor
                                             : Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.2)
                                        QQC2.Label {
                                            anchors.centerIn: parent
                                            text: index < root.step ? "✓" : index + 1
                                            color: index === root.step ? Kirigami.Theme.highlightedTextColor : "white"
                                            font: Kirigami.Theme.smallFont
                                        }
                                    }
                                    QQC2.Label {
                                        text: modelData
                                        font.weight: index === root.step ? Font.DemiBold : Font.Normal
                                        opacity: index <= root.step ? 1 : 0.6
                                    }
                                    Rectangle {
                                        visible: index < 3
                                        implicitWidth: Kirigami.Units.gridUnit * 1.5
                                        implicitHeight: 2
                                        color: Kirigami.Theme.textColor
                                        opacity: index < root.step ? 0.6 : 0.2
                                    }
                                }
                            }
                        }
                    }
                    QQC2.BusyIndicator { visible: root.state === "checking" || root.state === "installing"; running: visible }
                    QQC2.Button {
                        visible: !(root.state === "checking" || root.state === "installing")
                        highlighted: true
                        text: root.staged ? tr.i18n("Restart now") : root.state === "available" ? tr.i18n("Install now") : tr.i18n("Check for updates")
                        QQC2.ToolTip.visible: hovered
                        QQC2.ToolTip.delay: 600
                        QQC2.ToolTip.text: tr.i18n("In a terminal:") + " " + (root.staged ? "systemctl reboot"
                                           : root.state === "available" ? "sudo bootc upgrade" : "sudo bootc upgrade --check")
                        onClicked: {
                            if (root.staged) run.connectSource("systemctl reboot")
                            else if (root.state === "available") {
                                root.prog = { stage: "checking", done: 0, total: 0, size: 0 }
                                root.state = "installing"
                                run.connectSource(root.installCmd)
                            }
                            else { root.state = "checking"; run.connectSource(root.checkCmd) }
                        }
                    }
                }
            }
            Kirigami.InlineMessage {
                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.gridUnit * 2
                Layout.rightMargin: Kirigami.Units.gridUnit * 2
                visible: root.onEarlier
                type: Kirigami.MessageType.Warning
                text: tr.i18n("You're on an earlier build (%1). It gets no updates and misses newer security fixes.", root.tagDate(root.runningTag))
                actions: [ Kirigami.Action { text: tr.i18n("Return to the latest version"); onTriggered: root.switchTo("latest") } ]
            }
            Kirigami.InlineMessage {
                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.gridUnit * 2
                Layout.rightMargin: Kirigami.Units.gridUnit * 2
                visible: !root.staged && root.daysOld > 14
                type: Kirigami.MessageType.Warning
                text: tr.i18np("This PC hasn't been updated for %1 day. Updates bring security fixes: check for updates.", "This PC hasn't been updated for %1 days. Updates bring security fixes: check for updates.", root.daysOld)
            }
            Kirigami.InlineMessage {
                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.gridUnit * 2
                Layout.rightMargin: Kirigami.Units.gridUnit * 2
                visible: root.settings.paused_until !== ""
                type: Kirigami.MessageType.Information
                text: tr.i18n("Automatic updates are paused until %1.", root.settings.paused_until)
                actions: [ Kirigami.Action { text: tr.i18n("Resume"); onTriggered: root.set("resume") } ]
            }

            GridLayout {   // the page's other parts start at the left, and so do these
                columns: 2
                columnSpacing: Kirigami.Units.largeSpacing
                rowSpacing: Kirigami.Units.smallSpacing
                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.gridUnit * 2
                Layout.rightMargin: Kirigami.Units.gridUnit * 2

                Kirigami.Heading { text: tr.i18n("Automatic updates"); level: 2; type: Kirigami.Heading.Type.Primary; Layout.columnSpan: 2 }
                QQC2.Label { text: tr.i18n("Fennek OS:"); Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter }
                QQC2.Switch {
                    Layout.fillWidth: true   // long translations wrap instead of pushing the page wider
                    text: tr.i18n("Download updates by themselves")
                    checked: root.settings.auto
                    onToggled: root.set("auto " + (checked ? "on" : "off"))
                }
                QQC2.Label { text: tr.i18n("When:"); Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter }
                RowLayout {
                    enabled: root.settings.auto
                    QQC2.ComboBox { wheelEnabled: false   // the wheel scrolls the page, never changes a setting
                        id: when
                        model: [tr.i18n("About once a day"), tr.i18n("Every day at"), tr.i18n("Every week on")]
                        currentIndex: root.settings.schedule.kind === "daily" ? 1 : root.settings.schedule.kind === "weekly" ? 2 : 0
                        onActivated: index => index === 0 ? root.set("schedule default")
                                   : index === 1 ? root.set("schedule daily " + hour.currentText)
                                   : root.set("schedule weekly " + root.weekdays[dayBox.currentIndex] + " " + hour.currentText)
                    }
                    QQC2.ComboBox { wheelEnabled: false   // the wheel scrolls the page, never changes a setting
                        id: dayBox
                        visible: when.currentIndex === 2
                        model: root.weekdayNames
                        currentIndex: Math.max(0, root.weekdays.indexOf(root.settings.schedule.day || "Sun"))
                        onActivated: index => root.set("schedule weekly " + root.weekdays[index] + " " + hour.currentText)
                    }
                    QQC2.ComboBox { wheelEnabled: false   // the wheel scrolls the page, never changes a setting
                        id: hour
                        visible: when.currentIndex > 0
                        model: Array.from({ length: 24 }, (_, h) => (h < 10 ? "0" : "") + h + ":00")
                        currentIndex: Math.max(0, model.indexOf(root.settings.schedule.time || "03:00"))
                        onActivated: index => when.currentIndex === 1 ? root.set("schedule daily " + model[index])
                                            : root.set("schedule weekly " + root.weekdays[dayBox.currentIndex] + " " + model[index])
                    }
                }
                QQC2.Label { text: tr.i18n("Pause:"); Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter }
                QQC2.ComboBox { wheelEnabled: false   // the wheel scrolls the page, never changes a setting
                    model: [tr.i18n("Don't pause"), tr.i18n("For 1 week"), tr.i18n("For 2 weeks"), tr.i18n("For 4 weeks")]
                    currentIndex: 0
                    onActivated: index => index === 0 ? root.set("resume") : root.set("pause " + [0, 7, 14, 28][index])
                }
                QQC2.Label { text: tr.i18n("Metered connections:"); Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter }
                QQC2.Switch {
                    Layout.fillWidth: true   // long translations wrap instead of pushing the page wider
                    text: tr.i18n("Download there too (phone hotspot, mobile data)")
                    checked: !!root.settings.on_metered
                    onToggled: root.set("metered " + (checked ? "on" : "off"))
                    QQC2.ToolTip.visible: hovered
                    QQC2.ToolTip.delay: 600
                    QQC2.ToolTip.text: tr.i18n("Off: automatic updates wait for a normal connection. Checking and installing by hand always works. Mark a Wi-Fi as metered in its network settings.")
                }
                QQC2.Label { text: tr.i18n("Store apps:"); Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter }
                QQC2.Switch {
                    Layout.fillWidth: true   // long translations wrap instead of pushing the page wider
                    text: tr.i18n("Update by themselves")
                    checked: root.settings.apps_auto
                    onToggled: root.set("apps " + (checked ? "on" : "off"))
                    QQC2.ToolTip.visible: hovered
                    QQC2.ToolTip.delay: 600
                    QQC2.ToolTip.text: tr.i18n("In a terminal, update them now:") + " flatpak update"
                }
                Item { implicitWidth: 1 }   // under the setting it explains
                QQC2.Label {
                    Layout.fillWidth: true
                    Layout.maximumWidth: Kirigami.Units.gridUnit * 24
                    wrapMode: Text.Wrap
                    opacity: 0.7
                    font: Kirigami.Theme.smallFont
                    text: tr.i18n("Updates download quietly and are installed when you restart; nothing restarts on its own.")
                }

                Kirigami.Heading { text: tr.i18n("Recovery"); level: 2; type: Kirigami.Heading.Type.Primary; Layout.columnSpan: 2; Layout.topMargin: Kirigami.Units.largeSpacing }
                QQC2.Label { text: tr.i18n("Something broke after an update:"); Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter }
                QQC2.Button {
                    icon.name: "edit-undo"
                    text: tr.i18n("Go back to the previous version")
                    onClicked: run.connectSource("fennek-go-back")
                    QQC2.ToolTip.visible: hovered
                    QQC2.ToolTip.delay: 600
                    QQC2.ToolTip.text: tr.i18n("In a terminal:") + " sudo bootc rollback"
                }
                QQC2.Label { text: tr.i18n("Your files:"); Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter }
                QQC2.Button {
                    icon.name: "drive-removable-media"
                    text: tr.i18n("Backup and restore")
                    onClicked: run.connectSource("fennek-app settings backup")
                }
                Item { implicitWidth: 1 }   // under the setting it explains
                QQC2.Label {
                    Layout.fillWidth: true
                    Layout.maximumWidth: Kirigami.Units.gridUnit * 24
                    wrapMode: Text.Wrap
                    opacity: 0.7
                    font: Kirigami.Theme.smallFont
                    text: tr.i18n("An earlier version of one file: right-click it in Files, then Previous versions.")
                }
            }
            // Trails: the milestones of Fennek OS, yours highlighted.
            ColumnLayout {
                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.gridUnit * 2
                Layout.rightMargin: Kirigami.Units.gridUnit * 2
                spacing: Kirigami.Units.largeSpacing
                Kirigami.Heading { text: tr.i18n("Your Fennek trail"); level: 2; type: Kirigami.Heading.Type.Primary }
                QQC2.Label { Layout.fillWidth: true; wrapMode: Text.Wrap; text: tr.i18n("The milestones of Fennek OS, and what each one brought."); opacity: 0.7 }
                Repeater {
                    model: root.milestones
                    delegate: Rectangle {
                        id: stone
                        required property var modelData
                        required property int index
                        readonly property bool current: index === 0
                        Layout.fillWidth: true
                        implicitHeight: card.implicitHeight + Kirigami.Units.gridUnit * 1.5
                        radius: 10
                        color: current ? Qt.rgba(Kirigami.Theme.highlightColor.r, Kirigami.Theme.highlightColor.g, Kirigami.Theme.highlightColor.b, 0.14)
                                       : Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.05)
                        border.width: current ? 1 : 0
                        border.color: Kirigami.Theme.linkColor
                        ColumnLayout {
                            id: card
                            anchors { left: parent.left; right: parent.right; top: parent.top; margins: Kirigami.Units.gridUnit * 0.75 }
                            spacing: 4
                            QQC2.Label {
                                text: (stone.modelData.chapter || "").toUpperCase() + (stone.current ? "  ·  " + tr.i18n("YOU ARE HERE") : "")
                                font: Kirigami.Theme.smallFont
                                opacity: 0.6
                            }
                            Kirigami.Heading { level: 3; type: Kirigami.Heading.Type.Primary; text: stone.modelData.version + " · " + stone.modelData.name }
                            QQC2.Label { text: stone.modelData.tagline; Layout.fillWidth: true; wrapMode: Text.Wrap }
                            QQC2.Label {
                                visible: (stone.modelData.legacy || "") !== ""
                                text: stone.modelData.legacy || ""
                                font.italic: true
                                Layout.fillWidth: true
                                wrapMode: Text.Wrap
                            }
                            Repeater {
                                model: stone.modelData.highlights || []
                                QQC2.Label { required property string modelData; text: "•  " + modelData; opacity: 0.85; Layout.fillWidth: true; wrapMode: Text.Wrap }
                            }
                            QQC2.Label {
                                text: new Date(stone.modelData.date).toLocaleDateString(Qt.locale(), "MMMM yyyy")
                                font: Kirigami.Theme.smallFont
                                opacity: 0.6
                            }
                        }
                    }
                }
            }

            // Graphics: only when the card and the installed edition don't match yet, or Secure Boot's step is open.
            ColumnLayout {
                id: graphicsBox
                readonly property bool needsKey: root.graphics.nvidia && root.graphics.edition === "nvidia" && root.graphics.secure_boot === "needs-key"
                visible: !root.arm && (root.graphics.nvidia !== (root.graphics.edition === "nvidia") || needsKey)
                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.gridUnit * 2
                Layout.rightMargin: Kirigami.Units.gridUnit * 2
                spacing: Kirigami.Units.largeSpacing
                Kirigami.Heading { text: tr.i18n("Graphics"); level: 2; type: Kirigami.Heading.Type.Primary }
                QQC2.Label {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    opacity: 0.8
                    text: graphicsBox.needsKey
                          ? tr.i18n("Secure Boot is on, so this computer first has to trust the NVIDIA driver's signature. It takes a minute and one restart.")
                          : root.graphics.nvidia
                            ? tr.i18n("This computer has an NVIDIA graphics card. The NVIDIA edition of Fennek OS brings NVIDIA's own driver: full speed for games and video apps, NVIDIA Settings and NV Broadcast.")
                            : tr.i18n("This computer has no NVIDIA graphics card, so the standard edition of Fennek OS suits it better.")
                }
                RowLayout {
                    QQC2.Button {
                        enabled: !root.switching
                        text: graphicsBox.needsKey ? tr.i18n("Set it up") : root.graphics.nvidia ? tr.i18n("Install the NVIDIA edition") : tr.i18n("Install the standard edition")
                        onClicked: {
                            if (graphicsBox.needsKey) { run.connectSource("/usr/libexec/fennek-secure-boot-setup"); return }
                            root.pendingEdition = root.graphics.nvidia ? "nvidia" : "standard"
                            confirmEdition.open()
                        }
                    }
                    QQC2.BusyIndicator { visible: root.switching; running: visible }
                    QQC2.Label { Layout.fillWidth: true; wrapMode: Text.Wrap; visible: root.switching; opacity: 0.8; text: tr.i18n("Downloading. This can take a while; you can keep working.") }
                }
            }

            // Advanced: an earlier signed nightly build (last ~30 days). Going back to the latest always works.
            ColumnLayout {
                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.gridUnit * 2
                Layout.rightMargin: Kirigami.Units.gridUnit * 2
                spacing: Kirigami.Units.largeSpacing
                Kirigami.Heading { text: tr.i18n("Advanced: install an earlier version"); level: 2; type: Kirigami.Heading.Type.Primary }
                QQC2.Label {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    opacity: 0.8
                    text: tr.i18n("For when a recent change gets in your way. Earlier builds miss newer security fixes and get no updates until you return to the latest version. Your files and apps are kept; usually Go back to the previous version (above) is all you need.")
                }
                RowLayout {
                    QQC2.Button {
                        text: root.earlier.length ? tr.i18n("Refresh the list") : tr.i18n("Show earlier versions")
                        enabled: !root.loadingEarlier
                        onClicked: { root.loadingEarlier = true; run.connectSource(root.tagsCmd) }
                    }
                    QQC2.BusyIndicator { visible: root.loadingEarlier || root.switching; running: visible }
                }
                Flow {
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.smallSpacing
                    Repeater {
                        model: root.earlier
                        QQC2.Button {
                            required property string modelData
                            text: root.tagDate(modelData)
                            enabled: modelData !== root.runningTag
                            onClicked: root.switchTo(modelData.replace("-arm64", ""))
                        }
                    }
                }
            }
            Item { Layout.preferredHeight: Kirigami.Units.gridUnit }
        }
    }
}
