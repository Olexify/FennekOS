// Fennek Launch (Super+R): a calm card in the middle of the screen. Type a program, a classic command (calc,
// notepad, ncpa.cpl…), a file or folder, or a web address. Below the box: what you can run (what you ran before, the
// classic commands), then files and folders on this PC that match (the fennek-search index, over D-Bus). Options:
// as administrator, in a terminal. Browse picks a file. Enter opens, Escape closes. The fennekwinx KWin script
// centres it. Runs through fennek-run-command.
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import QtQuick.Dialogs
import QtCore
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami
import org.kde.ki18n

QQC2.ApplicationWindow {
    id: root
    visible: true
    title: tr.i18n("Launch")
    KI18nContext { id: tr; translationDomain: "fennek" }   // Fennek's own words in the person's language
    flags: Qt.FramelessWindowHint | Qt.Dialog
    color: "transparent"
    width: Kirigami.Units.gridUnit * 37
    height: card.implicitHeight + Kirigami.Units.gridUnit * 2

    readonly property string helper: "/usr/libexec/fennek-run-command"
    // the classic commands (fennek-classic-command): what each one opens, and its icon
    readonly property var classic: ({
        "calc": [tr.i18n("Calculator"), "org.kde.kcalc"], "notepad": [tr.i18n("Text editor"), "org.kde.kwrite"],
        "mspaint": [tr.i18n("Drawing"), "org.kde.kolourpaint"], "explorer": [tr.i18n("Files"), "org.kde.dolphin"],
        "cmd": [tr.i18n("Terminal"), "org.kde.konsole"], "control": [tr.i18n("Settings"), "fennek-settings"],
        "taskmgr": [tr.i18n("Task Manager"), "fennek-taskmanager"], "snippingtool": [tr.i18n("Screenshots"), "org.kde.spectacle"],
        "msinfo32": [tr.i18n("About this computer"), "fennek-set-about"], "winver": [tr.i18n("About this computer"), "fennek-set-about"],
        "appwiz.cpl": [tr.i18n("Installed apps"), "fennek-set-defaultapps"], "diskmgmt.msc": [tr.i18n("Disk management"), "fennek-set-storage"],
        "firewall.cpl": [tr.i18n("Firewall"), "fennek-firewall"], "wf.msc": [tr.i18n("Firewall"), "fennek-firewall"], "ncpa.cpl": [tr.i18n("Network connections"), "fennek-set-wifi"],
        "timedate.cpl": [tr.i18n("Date & time"), "fennek-set-clock"], "mmsys.cpl": [tr.i18n("Sound"), "fennek-set-sound"],
        "powercfg.cpl": [tr.i18n("Power & battery"), "fennek-set-power"], "main.cpl": [tr.i18n("Mouse"), "fennek-set-mouse"],
        "desk.cpl": [tr.i18n("Display"), "fennek-set-display"]
    })
    property var past: []
    property var apps: []    // installed apps: [name, id, icon, English name]
    property var files: []   // matching files and folders on this PC: [path, name, folder it is in, icon]
    property string error: ""
    readonly property var commands: {
        const q = field.text.trim().toLowerCase()
        if (q === "") return []
        const seen = {}
        return past.concat(Object.keys(classic)).filter(s => {
            const k = s.toLowerCase()
            if (seen[k] || !k.startsWith(q) || k === q) return false
            seen[k] = true
            return true
        }).slice(0, 5)
    }
    // Installed apps whose name starts with (then contains) what you typed.
    readonly property var appMatches: {
        const q = field.text.trim().toLowerCase()
        if (q === "") return []
        const names = a => [a[0].toLowerCase(), a[3].toLowerCase()]
        const starts = apps.filter(a => names(a).some(n => n.startsWith(q)))
        const has = q.length < 2 ? [] : apps.filter(a => starts.indexOf(a) < 0 && names(a).some(n => n.indexOf(q) >= 0))
        return starts.concat(has).slice(0, 4)
    }
    // One list: apps and commands first, then (under their own heading) files.
    readonly property var suggestions: appMatches.map(a => ({ kind: "Run", text: a[0], sub: "", path: "", app: a[1], icon: a[2] }))
        .concat(commands.map(c => { const k = classic[c.toLowerCase()] || ["", ""]; return { kind: "Run", text: c, sub: k[0], path: "", icon: k[1] } }))
        .concat(files.map(f => ({ kind: "On this PC", text: f[1], sub: f[2], path: f[0], icon: f[3] })))
    readonly property string findCmd: "busctl --user --json=short call org.fennek.Search /runner org.kde.krunner1 Match s "
    function find() {
        const t = field.text.trim()
        if (t.length < 2 || /^[a-z]+:\/\//i.test(t)) { files = []; return }
        run.connectSource(findCmd + q(t))
    }
    Timer { id: findLater; interval: 180; onTriggered: root.find() }
    function pick(s) {
        if (s.app) { run.connectSource(helper + " --app " + q(s.app)); return }
        if (s.path) { root.visible = false; run.connectSource("setsid -f >/dev/null 2>&1 " + (s.path.startsWith("all:")   // "See all results": the Search window
            ? "fennek-app search " + q(s.path.slice(4)) : "xdg-open " + q(s.path))); bye.start() }
        else { field.text = s.text; go() }
    }
    Timer { id: bye; interval: 1500; onTriggered: Qt.quit() }

    function q(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'" }
    function go() {
        if (field.text.trim() === "") return
        error = ""
        const opts = (admin.checked ? " --admin" : "") + (terminal.checked ? " --terminal" : "")
        run.connectSource(helper + opts + " -- " + q(field.text))
    }

    P5Support.DataSource {
        id: run
        engine: "executable"
        onNewData: (source, data) => {
            disconnectSource(source)
            if (source.startsWith(root.findCmd)) {
                if (source !== root.findCmd + root.q(field.text.trim())) return   // typed on meanwhile
                try {
                    const home = String(StandardPaths.writableLocation(StandardPaths.HomeLocation)).replace("file://", "")
                    root.files = JSON.parse(data.stdout).data[0].slice(0, 6).map(m =>
                        m[0].startsWith("all:") ? [m[0], m[1], "", m[2]] : [m[0], m[1], m[0].slice(0, m[0].length - m[1].length - 1).replace(home, "~") || "/", m[2]])
                } catch (e) { root.files = [] }
                return
            }
            if (source === root.helper + " --apps") {
                try { root.apps = JSON.parse(data.stdout) } catch (e) {}
                return
            }
            if (source === root.helper + " --history") {
                try { root.past = JSON.parse(data.stdout) } catch (e) {}
                if (root.past.length) { field.text = root.past[0]; field.selectAll() }   // like the classic box
            } else if (data["exit code"] === 0) {
                Qt.quit()
            } else {
                root.error = data["exit code"] === 3 ? tr.i18n("Nothing is called “%1” here. Check the name and try again.", field.text.trim()) : tr.i18n("That didn't open.")
            }
        }
        Component.onCompleted: { connectSource(root.helper + " --history"); connectSource(root.helper + " --apps") }
    }

    FileDialog {
        id: browse
        title: tr.i18n("Browse")
        onAccepted: field.text = selectedFile.toString().replace(/^file:\/\//, "")
    }

    Shortcut { sequences: ["Escape"]; onActivated: Qt.quit() }
    // Clicking elsewhere closes it (once it had the focus; not while Browse is open).
    property bool wasActive: false
    onActiveChanged: { if (active) wasActive = true; else if (wasActive && !browse.visible) Qt.quit() }

    Rectangle {
        id: card
        anchors { fill: parent; margins: Kirigami.Units.gridUnit }
        implicitHeight: body.implicitHeight + foot.height + Kirigami.Units.gridUnit * 2.4
        radius: 16
        color: Kirigami.Theme.backgroundColor
        border.color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.14)
        border.width: 1

        ColumnLayout {
            id: body
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: Kirigami.Units.gridUnit * 1.2 }
            spacing: Kirigami.Units.gridUnit * 0.9

            RowLayout {
                spacing: Kirigami.Units.largeSpacing * 1.5
                Kirigami.Icon {
                    source: "fennek-run"
                    Layout.preferredWidth: Kirigami.Units.gridUnit * 2.6
                    Layout.preferredHeight: Layout.preferredWidth
                }
                ColumnLayout {
                    spacing: 2
                    Kirigami.Heading { text: tr.i18n("Launch"); level: 2; type: Kirigami.Heading.Type.Primary }
                    QQC2.Label { text: tr.i18n("A program, a file or folder on this PC, or a web address."); opacity: 0.7; Layout.fillWidth: true; wrapMode: Text.Wrap }
                }
            }

            RowLayout {
                spacing: Kirigami.Units.largeSpacing
                QQC2.TextField {
                    id: field
                    Layout.fillWidth: true
                    implicitHeight: Kirigami.Units.gridUnit * 2.4
                    leftPadding: 12
                    rightPadding: 12
                    font.pixelSize: Kirigami.Theme.defaultFont.pixelSize * 1.15
                    placeholderText: "calc, notepad, ~/Documents, kitsumi.org…"
                    focus: true
                    onAccepted: root.go()
                    onTextEdited: { root.error = ""; findLater.restart() }
                    Keys.onDownPressed: if (root.suggestions.length) { suggestionsList.currentIndex = 0; suggestionsList.forceActiveFocus() }
                }
                QQC2.Button {
                    Layout.preferredHeight: field.height
                    Layout.preferredWidth: field.height
                    icon.name: "document-open"
                    display: QQC2.AbstractButton.IconOnly
                    text: tr.i18n("Browse…")
                    onClicked: browse.open()
                    QQC2.ToolTip.visible: hovered
                    QQC2.ToolTip.delay: 600
                    QQC2.ToolTip.text: text
                }
            }

            // Suggestions: what you can run (what you ran before, the classic commands), then files and folders on this
            // PC (click, or arrow keys + Enter).
            ListView {
                id: suggestionsList
                Layout.fillWidth: true
                Layout.preferredHeight: contentHeight
                visible: root.suggestions.length > 0
                interactive: false
                model: root.suggestions
                // not interactive (no flicking) also turns off its arrow keys: handled here
                Keys.onReturnPressed: root.pick(root.suggestions[currentIndex])
                Keys.onEnterPressed: root.pick(root.suggestions[currentIndex])
                Keys.onUpPressed: currentIndex > 0 ? currentIndex-- : field.forceActiveFocus()
                Keys.onDownPressed: if (currentIndex < count - 1) currentIndex++
                // typing while in the list goes on in the box
                Keys.onPressed: event => {
                    if (event.text.length === 1 && event.text >= " " && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier))) {
                        field.forceActiveFocus(); field.insert(field.cursorPosition, event.text); findLater.restart(); event.accepted = true
                    }
                }
                section.property: "kind"
                section.delegate: ColumnLayout {
                    required property string section
                    width: ListView.view.width
                    spacing: 0
                    QQC2.Label {
                        visible: section !== "Run"
                        text: section === "On this PC" ? tr.i18n("On this PC") : section
                        opacity: 0.6
                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                        font.weight: Font.DemiBold
                        Layout.topMargin: Kirigami.Units.largeSpacing
                        Layout.bottomMargin: Kirigami.Units.smallSpacing
                        Layout.leftMargin: 12
                    }
                }
                delegate: QQC2.ItemDelegate {
                    required property var modelData
                    required property int index
                    width: ListView.view.width
                    highlighted: ListView.isCurrentItem && suggestionsList.activeFocus
                    height: 38
                    leftInset: 0; rightInset: 0; topInset: 1; bottomInset: 1
                    topPadding: 0; bottomPadding: 0; leftPadding: 12; rightPadding: 12
                    background: Rectangle {
                        radius: 8
                        color: parent.highlighted ? Kirigami.Theme.highlightColor
                            : Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, parent.down ? 0.14 : parent.hovered ? 0.08 : 0)
                    }
                    contentItem: RowLayout {
                        spacing: Kirigami.Units.largeSpacing
                        Kirigami.Icon {
                            source: modelData.icon ? modelData.icon
                                : modelData.path || modelData.app ? "application-x-executable"
                                : (root.past.indexOf(modelData.text) >= 0 ? "document-open-recent" : "system-run")
                            Layout.preferredWidth: 22
                            Layout.preferredHeight: 22
                        }
                        QQC2.Label { textFormat: Text.PlainText; color: parent.parent.highlighted ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor; text: modelData.text; elide: Text.ElideRight; Layout.fillWidth: !modelData.sub }   // file names: never markup
                        QQC2.Label { textFormat: Text.PlainText; color: parent.parent.highlighted ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor; visible: !!modelData.sub; text: modelData.sub; opacity: 0.55; elide: Text.ElideMiddle; Layout.fillWidth: true; horizontalAlignment: Text.AlignRight }
                    }
                    onClicked: root.pick(modelData)
                }
            }

            Kirigami.InlineMessage {
                Layout.fillWidth: true
                visible: root.error !== ""
                type: Kirigami.MessageType.Warning
                text: root.error
            }
        }

        // The foot: how to open it, and the buttons.
        Rectangle {
            id: foot
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 1 }
            height: Kirigami.Units.gridUnit * 3.4
            bottomLeftRadius: card.radius - 1
            bottomRightRadius: card.radius - 1
            color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.04)
            RowLayout {
                anchors { fill: parent; leftMargin: Kirigami.Units.gridUnit * 1.2; rightMargin: Kirigami.Units.gridUnit * 1.2 }
                spacing: Kirigami.Units.largeSpacing
                QQC2.CheckBox {
                    id: admin
                    text: tr.i18n("As administrator")
                    QQC2.ToolTip.visible: hovered
                    QQC2.ToolTip.delay: 600
                    QQC2.ToolTip.text: tr.i18n("Runs the command with administrator rights in a terminal (asks for your password).")
                }
                QQC2.CheckBox {
                    id: terminal
                    text: tr.i18n("In a terminal")
                    QQC2.ToolTip.visible: hovered
                    QQC2.ToolTip.delay: 600
                    QQC2.ToolTip.text: tr.i18n("Shows the command's output in a terminal that stays open.")
                }
                Item { Layout.fillWidth: true }
                QQC2.Button { text: tr.i18n("Cancel"); onClicked: Qt.quit() }
                QQC2.Button { text: tr.i18n("Open"); highlighted: true; enabled: field.text.trim() !== ""; onClicked: root.go() }
            }
        }
    }
}
