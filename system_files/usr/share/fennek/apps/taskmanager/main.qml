// Fennek Task Manager (Ctrl+Shift+Esc), with the classic tabs:
//   Processes    what runs, grouped the way people think about it (Apps, Background services, Desktop, System
//                services), each row opening to show its processes; End task for your apps and background services,
//                End for one process of yours
//   Performance  processor, memory, disk and network: live graphs and the numbers behind them
//   App history  which apps used the processor (and so the battery) and memory lately (the App history page)
//   Startup      the apps that start when you sign in (KDE's Autostart page)
//   Users        who is signed in, and what their processes use
//   Details      every process: PID, status, user, processor, memory, command; End process for yours
//   Services     every service of the computer and of your account: start, stop, restart (the computer's ask
//                for an administrator)
// Data: /usr/libexec/fennek-tasks. Each tab refreshes only while it is shown.
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami
import org.kde.ki18n
import Fennek

QQC2.ApplicationWindow {
    id: root
    visible: true
    title: tr.i18n("Task Manager")
    KI18nContext { id: tr; translationDomain: "fennek" }   // Fennek's own words in the person's language
    // Wide enough for the tabs and the search box on one row, in every language (but never wider than the screen)
    width: Math.min(Screen.desktopAvailableWidth, Math.max(Kirigami.Units.gridUnit * 52, tabs.implicitWidth + Kirigami.Units.gridUnit * 14))
    height: Kirigami.Units.gridUnit * 36
    minimumWidth: Kirigami.Units.gridUnit * 36
    minimumHeight: Kirigami.Units.gridUnit * 22

    readonly property string helper: "/usr/libexec/fennek-tasks"
    readonly property int tab: tabs.currentIndex
    property var data: ({ groups: [], mem_total: 0, mem_used: 0 })
    property var procs: []          // Details
    property var people: []         // Users
    property var units: []          // Services
    property var open: ({})         // unit -> true: Processes rows showing their processes
    property string selected: ""    // Processes: a unit that can end
    property int selectedPid: 0     // Details
    property var selectedService: null
    property string filter: ""
    property string message: ""
    property string sortKey: "cpu"
    property bool sortDown: true

    // Performance: the last minute, one point a second
    property var perfPrev: null
    property var perfNow: ({ cores: 0, cpu_name: "", mem_total: 0, mem_used: 0, mem_cached: 0, swap_total: 0, swap_used: 0,
                             procs: 0, threads: 0, uptime: 0 })
    property real cpuPct: 0
    property real diskRate: 0
    property real diskRead: 0
    property real diskWrite: 0
    property real netRate: 0
    property real netIn: 0
    property real netOut: 0
    property var cpuHist: []
    property var memHist: []
    property var diskHist: []
    property var netHist: []
    property int perfView: 0        // 0 processor, 1 memory, 2 disk, 3 network

    function q(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'" }
    function size(b) {
        if (!(b >= 1024)) return size(1024).replace("1", "0")   // "0 KB" in your language, also before the first reading
        return Qt.locale().formattedDataSize(b, b >= 1073741824 || b >= 1048576 && b < 104857600 ? 1 : 0, Locale.DataSizeTraditionalFormat)
    }
    function rate(b) { return tr.i18n("%1/s", size(b)) }
    function percent(v) { return v.toLocaleString(Qt.locale(), "f", 1) + "%" }
    function upTime(s) {
        const d = Math.floor(s / 86400), h = Math.floor(s % 86400 / 3600), m = Math.floor(s % 3600 / 60)
        return (d ? tr.i18n("%1 d", d) + " " : "") + tr.i18n("%1 h", h) + " " + tr.i18n("%1 min", m)
    }
    function push(list, v) { const l = list.concat([v]); return l.length > 60 ? l.slice(l.length - 60) : l }
    function matches(text) { return root.filter === "" || String(text).toLowerCase().indexOf(root.filter.toLowerCase()) >= 0 }
    function shown(items) {
        return items.filter(i => matches(i.name + " " + i.desc + " " + i.procs.map(p => p.name).join(" ")))
    }
    function sortedProcs() {
        const k = sortKey, dir = sortDown ? -1 : 1
        return procs.filter(p => matches(p.name + " " + p.cmd + " " + p.pid + " " + p.user)).sort((a, b) => {
            const x = a[k], y = b[k]
            return (typeof x === "string" ? x.localeCompare(y) : x - y) * dir
        })
    }
    function shownUnits() {
        const order = { active: 0, activating: 1, deactivating: 1, failed: 2, inactive: 3 }
        return units.filter(u => matches(u.desc + " " + u.unit)).sort((a, b) =>
            (order[a.active] ?? 4) - (order[b.active] ?? 4) || a.desc.localeCompare(b.desc))
    }
    function stateText(u) {
        return u.active === "active" ? (u.sub === "running" ? tr.i18n("Running") : tr.i18n("Done")) : u.active === "failed" ? tr.i18n("Failed")
             : u.active === "activating" ? tr.i18n("Starting") : u.active === "deactivating" ? tr.i18n("Stopping") : tr.i18n("Stopped")
    }
    function ask(what) { if (!run.busy[what]) { const b = Object.assign({}, run.busy); b[what] = true; run.busy = b; run.connectSource(helper + " " + what) } }
    function refresh() {
        if (tab === 0) ask("list")
        else if (tab === 4) ask("users")
        else if (tab === 5) ask("details")
        else if (tab === 6) ask("services")
    }
    function act(args) { root.message = ""; run.connectSource(helper + " " + args) }

    P5Support.DataSource {
        id: run
        property var busy: ({})
        engine: "executable"
        onNewData: (source, data) => {
            disconnectSource(source)
            const what = source.slice(root.helper.length + 1)
            if (what in busy) { const b = Object.assign({}, busy); delete b[what]; busy = b }
            let d = null
            try { d = JSON.parse(data.stdout) } catch (e) {}
            if (what === "list") { if (d) root.data = d }
            else if (what === "details") { if (d) root.procs = d }
            else if (what === "users") { if (d) root.people = d }
            else if (what === "services") { if (d) root.units = d }
            else if (what === "perf") { if (d) root.takePerf(d) }
            else {   // an action: say what went wrong, show what is now
                root.message = data["exit code"] === 0 ? "" : ((data.stderr || "").trim().split("\n").pop() || tr.i18n("That didn't work."))
                root.refresh()
            }
        }
    }
    function takePerf(d) {
        const p = perfPrev
        perfNow = d
        if (p) {
            const dt = Math.max(1, d.cpu[0] - p.cpu[0])
            cpuPct = Math.max(0, Math.min(100, 100 * (1 - (d.cpu[1] - p.cpu[1]) / dt)))
            const secs = perfTimer.interval / 1000
            diskRead = Math.max(0, (d.disk[0] - p.disk[0]) / secs); diskWrite = Math.max(0, (d.disk[1] - p.disk[1]) / secs)
            netIn = Math.max(0, (d.net[0] - p.net[0]) / secs); netOut = Math.max(0, (d.net[1] - p.net[1]) / secs)
            diskRate = diskRead + diskWrite; netRate = netIn + netOut
            cpuHist = push(cpuHist, cpuPct)
            memHist = push(memHist, d.mem_total ? 100 * d.mem_used / d.mem_total : 0)
            diskHist = push(diskHist, diskRate)
            netHist = push(netHist, netRate)
        }
        perfPrev = d
    }
    // The graphs keep going while the window is open (one quick read a second; two while on another tab)
    Timer { id: perfTimer; interval: root.tab === 1 ? 1000 : 2000; running: root.visible; repeat: true; triggeredOnStart: true
            onTriggered: root.ask("perf") }
    Timer { interval: root.tab === 6 || root.tab === 4 ? 5000 : 2000; running: root.visible; repeat: true; triggeredOnStart: true
            onTriggered: root.refresh() }
    property var seen: [0]          // tabs shown so far (their pages are loaded then)
    // fennek-app taskmanager performance|app-history|startup|users|details|services: opens on that tab
    Component.onCompleted: openArguments(Qt.application.arguments)
    function openArguments(args) {
        const i = ["processes", "performance", "app-history", "startup", "users", "details", "services"].indexOf(args[2] || "")
        if (i >= 0) tabs.currentIndex = i
    }
    onTabChanged: { message = ""; if (seen.indexOf(tab) < 0) seen = seen.concat([tab]); refresh() }

    header: QQC2.ToolBar {
        GridLayout {
            anchors.fill: parent
            columnSpacing: Kirigami.Units.largeSpacing
            // The search box goes below when the tabs need the whole width (long languages, a narrow window)
            columns: tabs.implicitWidth + Kirigami.Units.gridUnit * 13 > width ? 1 : 2
            QQC2.TabBar {
                id: tabs
                Layout.fillWidth: true
                clip: true
                Repeater {
                    model: [tr.i18n("Processes"), tr.i18n("Performance"), tr.i18n("App history"), tr.i18n("Startup"), tr.i18n("Users"), tr.i18n("Details"), tr.i18n("Services")]
                    QQC2.TabButton { required property string modelData; text: modelData; width: implicitWidth }
                }
            }
            Kirigami.SearchField {
                visible: root.tab === 0 || root.tab === 5 || root.tab === 6
                Layout.preferredWidth: Kirigami.Units.gridUnit * 12
                Layout.alignment: Qt.AlignRight
                placeholderText: root.tab === 6 ? tr.i18n("Find a service") : tr.i18n("Find an app or process")
                onTextChanged: root.filter = text
            }
        }
    }

    footer: QQC2.ToolBar {
        visible: root.tab === 0 || root.tab === 5 || root.tab === 6
        RowLayout {
            anchors.fill: parent
            QQC2.Label {
                Layout.fillWidth: true
                elide: Text.ElideRight
                textFormat: Text.PlainText
                text: root.message !== "" ? root.message
                    : root.tab === 0 ? tr.i18n("Click a row to see what's inside it.")
                    : root.tab === 5 ? tr.i18np("%1 process", "%1 processes", root.procs.length)
                    : tr.i18n("The computer's services ask for an administrator's password to start or stop.")
                opacity: root.message !== "" ? 1 : 0.6
                color: root.message !== "" ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.textColor
            }
            QQC2.Button {
                visible: root.tab === 0
                text: tr.i18n("Run new task")
                icon.name: "fennek-run"
                onClicked: run.connectSource("setsid -f fennek-app run >/dev/null 2>&1")
            }
            QQC2.Button {
                visible: root.tab === 0
                text: tr.i18n("End task")
                icon.name: "process-stop"
                enabled: root.selected !== ""
                onClicked: { root.act("end " + root.q(root.selected)); root.selected = "" }
            }
            QQC2.Button {
                visible: root.tab === 5
                text: tr.i18n("End process")
                icon.name: "process-stop"
                enabled: root.selectedPid > 0 && !!root.procs.find(p => p.pid === root.selectedPid && p.own)
                onClicked: { root.act("kill " + root.selectedPid); root.selectedPid = 0 }
            }
            Repeater {
                model: root.tab === 6 ? [["start", tr.i18n("Start"), "media-playback-start"], ["stop", tr.i18n("Stop"), "media-playback-stop"],
                                         ["restart", tr.i18n("Restart"), "view-refresh"]] : []
                QQC2.Button {
                    required property var modelData
                    text: modelData[1]
                    icon.name: modelData[2]
                    enabled: !!root.selectedService && (modelData[0] === "start" ? root.selectedService.active !== "active"
                                                                                  : root.selectedService.active === "active")
                    onClicked: root.act("service " + modelData[0] + " " + root.selectedService.scope + " " + root.q(root.selectedService.unit))
                }
            }
        }
    }

    // Right-click on a row: End task / End process / Open file location
    QQC2.Menu {
        id: rowMenu
        property string unit: ""
        property bool canEnd: false
        property int pid: 0
        property bool own: false
        property bool frozen: false
        property bool limited: false
        function openFor(u, c, p, o, f, l) { unit = u; canEnd = c; pid = p; own = o; frozen = !!f; limited = !!l; popup() }
        QQC2.MenuItem {
            text: tr.i18n("End task"); icon.name: "process-stop"
            visible: rowMenu.unit !== ""; height: visible ? implicitHeight : 0
            enabled: rowMenu.canEnd
            onTriggered: root.act("end " + root.q(rowMenu.unit))
        }
        QQC2.MenuItem {
            text: tr.i18n("End process"); icon.name: "process-stop"
            visible: rowMenu.unit === ""; height: visible ? implicitHeight : 0
            enabled: rowMenu.own
            onTriggered: root.act("kill " + rowMenu.pid)
        }
        QQC2.MenuItem {   // paused: every process stops where it is, nothing is lost; Resume goes on
            text: rowMenu.frozen ? tr.i18n("Resume") : tr.i18n("Pause")
            icon.name: rowMenu.frozen ? "media-playback-start" : "media-playback-pause"
            visible: rowMenu.unit !== "" && rowMenu.canEnd; height: visible ? implicitHeight : 0
            onTriggered: root.act((rowMenu.frozen ? "thaw " : "freeze ") + root.q(rowMenu.unit))
        }
        QQC2.MenuItem {   // CPU quota for this run: a busy app can't take the whole computer (or the battery)
            text: rowMenu.limited ? tr.i18n("Remove the processor limit") : tr.i18n("Limit to half the processor")
            icon.name: "speedometer"
            visible: rowMenu.unit !== "" && rowMenu.canEnd; height: visible ? implicitHeight : 0
            onTriggered: root.act((rowMenu.limited ? "unlimit " : "limit ") + root.q(rowMenu.unit))
        }
        QQC2.MenuItem {
            text: tr.i18n("Block internet"); icon.name: "fennek-offline-symbolic"
            enabled: rowMenu.pid > 0
            onTriggered: root.act("block " + rowMenu.pid)
        }
        QQC2.MenuItem {   // only the file's fingerprint goes to VirusTotal, and only on this click
            text: tr.i18n("Check with VirusTotal"); icon.name: "security-medium"
            enabled: rowMenu.pid > 0
            onTriggered: root.act("vt " + rowMenu.pid)
        }
        QQC2.MenuItem {
            text: tr.i18n("Open file location"); icon.name: "folder-open"
            enabled: rowMenu.pid > 0
            onTriggered: root.act("show " + rowMenu.pid)
        }
    }

    // A column title that sorts (Details)
    component SortTitle: QQC2.Label {
        property string key
        property string label
        text: label + (root.sortKey === key ? (root.sortDown ? " ▾" : " ▴") : "")
        opacity: titleMouse.containsMouse ? 1 : 0.75
        elide: Text.ElideRight
        leftPadding: Kirigami.Units.largeSpacing   // the rows' own padding: titles sit over their columns
        topPadding: Kirigami.Units.smallSpacing * 2
        bottomPadding: Kirigami.Units.smallSpacing * 2
        MouseArea {
            id: titleMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: { if (root.sortKey === key) root.sortDown = !root.sortDown; else { root.sortKey = key; root.sortDown = key === "cpu" || key === "mem" } }
        }
    }
    // A line graph of the last minute
    component Graph: Canvas {
        property var values: []
        property real ceiling: 100      // 0: scale to the highest value
        property color lineColor: Kirigami.Theme.linkColor   // the accent made to be read on the window; highlightColor is too dark there
        onValuesChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onLineColorChanged: requestPaint()
        onPaint: {
            const c = getContext("2d"), w = width, h = height
            c.reset()
            c.strokeStyle = Qt.alpha(Kirigami.Theme.textColor, 0.08); c.lineWidth = 1
            // the small ones need no lines
            if (h > 80) for (let i = 1; i < 4; i++) { c.beginPath(); c.moveTo(0, h * i / 4); c.lineTo(w, h * i / 4); c.stroke() }
            if (values.length < 2) return
            const max = ceiling > 0 ? ceiling : Math.max(1024, ...values) * 1.2
            const x = i => w - (values.length - 1 - i) * w / 59, y = v => h - Math.min(1, v / max) * (h - 2) - 1
            c.beginPath(); c.moveTo(x(0), h)
            for (let i = 0; i < values.length; i++) c.lineTo(x(i), y(values[i]))
            c.lineTo(x(values.length - 1), h); c.closePath()
            const fade = c.createLinearGradient(0, y(Math.max(...values)), 0, h)
            fade.addColorStop(0, Qt.alpha(lineColor, 0.40)); fade.addColorStop(1, Qt.alpha(lineColor, 0.04))
            c.fillStyle = fade; c.fill()
            c.beginPath()
            for (let i = 0; i < values.length; i++) i ? c.lineTo(x(i), y(values[i])) : c.moveTo(x(i), y(values[i]))
            c.strokeStyle = lineColor; c.lineWidth = h > 80 ? 2 : 1.5; c.lineJoin = "round"; c.stroke()
        }
    }

    StackLayout {
        anchors.fill: parent
        currentIndex: root.tab

        // ---- Processes ----
        QQC2.ScrollView {
            contentWidth: availableWidth
            ColumnLayout {
                width: parent.width
                spacing: 0
                RowLayout {
                    Layout.fillWidth: true
                    Layout.margins: Kirigami.Units.largeSpacing
                    Layout.bottomMargin: Kirigami.Units.smallSpacing
                    QQC2.Label { text: tr.i18n("Name"); opacity: 0.6; Layout.fillWidth: true }
                    // like the classic columns: the computer's total above its name
                    QQC2.Label { text: Math.round(root.cpuPct) + "%\n" + tr.i18n("Processor"); opacity: 0.6; Layout.preferredWidth: Kirigami.Units.gridUnit * 5; horizontalAlignment: Text.AlignRight }
                    QQC2.Label { text: Math.round(root.perfNow.mem_total ? 100 * root.perfNow.mem_used / root.perfNow.mem_total : 0) + "%\n" + tr.i18n("Memory"); opacity: 0.6; Layout.preferredWidth: Kirigami.Units.gridUnit * 8; horizontalAlignment: Text.AlignRight }
                    QQC2.Label { text: root.rate(root.diskRate) + "\n" + tr.i18n("Disk"); opacity: 0.6; Layout.preferredWidth: Kirigami.Units.gridUnit * 5; horizontalAlignment: Text.AlignRight }
                }
                Repeater {
                    model: root.data.groups
                    delegate: ColumnLayout {
                        id: group
                        required property var modelData
                        readonly property var items: root.shown(modelData.items)
                        Layout.fillWidth: true
                        spacing: 0
                        visible: items.length > 0
                        QQC2.Label {
                            text: tr.i18n(group.modelData.name) + " (" + group.items.length + ")"
                            font.weight: Font.DemiBold
                            Layout.leftMargin: Kirigami.Units.largeSpacing
                            Layout.topMargin: Kirigami.Units.largeSpacing
                            Layout.bottomMargin: Kirigami.Units.smallSpacing
                        }
                        Repeater {
                            model: group.items
                            delegate: ColumnLayout {
                                id: row
                                required property var modelData
                                readonly property bool expanded: !!root.open[modelData.unit]
                                Layout.fillWidth: true
                                spacing: 0
                                QQC2.ItemDelegate {
                                    Layout.fillWidth: true
                                    highlighted: root.selected !== "" && root.selected === row.modelData.unit
                                    TapHandler {
                                        acceptedButtons: Qt.RightButton
                                        onTapped: rowMenu.openFor(row.modelData.unit, row.modelData.can_end,
                                                                  row.modelData.procs.length ? row.modelData.procs[0].pid : 0, false,
                                                                  row.modelData.frozen, row.modelData.limited)
                                    }
                                    onClicked: {
                                        const o = Object.assign({}, root.open)
                                        if (o[row.modelData.unit]) delete o[row.modelData.unit]; else o[row.modelData.unit] = true
                                        root.open = o
                                        root.selected = row.modelData.can_end ? row.modelData.unit : ""
                                    }
                                    contentItem: RowLayout {
                                        spacing: Kirigami.Units.largeSpacing
                                        Kirigami.Icon {
                                            source: row.expanded ? "go-down" : "go-next"
                                            Layout.preferredWidth: 12; Layout.preferredHeight: 12; opacity: 0.5
                                        }
                                        Kirigami.Icon {
                                            source: row.modelData.icon || (group.modelData.key === "system" ? "preferences-system" : "application-x-executable")
                                            Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                                            Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                                        }
                                        ColumnLayout {
                                            spacing: 0
                                            Layout.fillWidth: true
                                            QQC2.Label { textFormat: Text.PlainText; text: row.modelData.name + (row.modelData.frozen ? "  (" + tr.i18n("paused") + ")" : "") + (row.modelData.limited ? "  (" + tr.i18n("limited") + ")" : ""); elide: Text.ElideRight; Layout.fillWidth: true }
                                            QQC2.Label {
                                                textFormat: Text.PlainText
                                                visible: row.modelData.desc !== "" && row.modelData.desc !== row.modelData.name
                                                text: row.modelData.desc + " · " + tr.i18np("%1 process", "%1 processes", row.modelData.procs.length)
                                                opacity: 0.55
                                                font: Kirigami.Theme.smallFont
                                                elide: Text.ElideRight
                                                Layout.fillWidth: true
                                            }
                                        }
                                        QQC2.Label {
                                            text: root.percent(row.modelData.cpu)
                                            Layout.preferredWidth: Kirigami.Units.gridUnit * 5
                                            horizontalAlignment: Text.AlignRight
                                            color: row.modelData.cpu >= 25 ? Kirigami.Theme.neutralTextColor : Kirigami.Theme.textColor
                                        }
                                        QQC2.Label {
                                            text: root.size(row.modelData.mem)
                                            Layout.preferredWidth: Kirigami.Units.gridUnit * 8
                                            horizontalAlignment: Text.AlignRight
                                        }
                                        QQC2.Label {
                                            text: row.modelData.disk ? root.rate(row.modelData.disk) : root.rate(0)
                                            opacity: row.modelData.disk ? 1 : 0.5
                                            Layout.preferredWidth: Kirigami.Units.gridUnit * 5
                                            horizontalAlignment: Text.AlignRight
                                        }
                                    }
                                }
                                // its processes; yours can be ended one by one
                                Repeater {
                                    model: row.expanded ? row.modelData.procs : []
                                    delegate: RowLayout {
                                        required property var modelData
                                        Layout.fillWidth: true
                                        Layout.leftMargin: Kirigami.Units.gridUnit * 3
                                        Layout.rightMargin: Kirigami.Units.largeSpacing
                                        QQC2.Label { textFormat: Text.PlainText; text: modelData.name; opacity: 0.8; Layout.fillWidth: true; elide: Text.ElideRight }
                                        QQC2.Label { text: "PID " + modelData.pid; opacity: 0.45; font: Kirigami.Theme.smallFont }
                                        QQC2.ToolButton {
                                            visible: !!modelData.own
                                            text: tr.i18n("End")
                                            icon.name: "process-stop"
                                            display: QQC2.AbstractButton.TextBesideIcon
                                            onClicked: root.act("kill " + modelData.pid)
                                            QQC2.ToolTip.visible: hovered
                                            QQC2.ToolTip.text: tr.i18n("End just this process")
                                        }
                                        QQC2.Label {
                                            text: root.size(modelData.mem)
                                            opacity: 0.8
                                            Layout.preferredWidth: Kirigami.Units.gridUnit * 8
                                            horizontalAlignment: Text.AlignRight
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // ---- Performance ----
        RowLayout {
            spacing: 0
            // the four, each with its little graph
            ColumnLayout {
                Layout.fillWidth: false
                Layout.preferredWidth: Kirigami.Units.gridUnit * 14
                Layout.fillHeight: true
                Layout.margins: Kirigami.Units.largeSpacing
                spacing: Kirigami.Units.smallSpacing
                Repeater {
                    model: [[tr.i18n("Processor"), root.cpuHist, 100, Math.round(root.cpuPct) + "%"],
                            [tr.i18n("Memory"), root.memHist, 100, tr.i18n("%1 of %2", root.size(root.perfNow.mem_used), root.size(root.perfNow.mem_total))],
                            [tr.i18n("Disk"), root.diskHist, 0, root.rate(root.diskRate)],
                            [tr.i18n("Network"), root.netHist, 0, root.rate(root.netRate)]]
                    QQC2.ItemDelegate {
                        required property var modelData
                        required property int index
                        Layout.fillWidth: true
                        readonly property bool picked: root.perfView === index
                        leftInset: 0; rightInset: 0; topInset: 0; bottomInset: 0
                        leftPadding: 10; rightPadding: 10; topPadding: 9; bottomPadding: 9
                        Accessible.selected: picked
                        onClicked: root.perfView = index
                        background: Rectangle {
                            radius: 10
                            color: parent.picked ? Qt.alpha(Kirigami.Theme.linkColor, 0.16) : Qt.alpha(Kirigami.Theme.textColor, parent.hovered ? 0.08 : 0)
                            border.width: parent.picked || parent.visualFocus ? 1 : 0
                            border.color: Qt.alpha(Kirigami.Theme.linkColor, parent.visualFocus ? 1 : 0.45)
                        }
                        contentItem: RowLayout {
                            spacing: Kirigami.Units.largeSpacing
                            Rectangle {
                                Layout.preferredWidth: Kirigami.Units.gridUnit * 4
                                Layout.preferredHeight: Kirigami.Units.gridUnit * 2.4
                                radius: 6
                                color: Qt.alpha(Kirigami.Theme.textColor, 0.05)
                                border.color: Qt.alpha(Kirigami.Theme.textColor, 0.12)
                                Graph { anchors.fill: parent; anchors.margins: 2; values: modelData[1]; ceiling: modelData[2] }
                            }
                            ColumnLayout {
                                spacing: 0
                                Layout.fillWidth: true
                                QQC2.Label { text: modelData[0]; font.weight: Font.DemiBold; Layout.fillWidth: true; horizontalAlignment: Text.AlignLeft }
                                QQC2.Label { text: modelData[3]; opacity: 0.7; font: Kirigami.Theme.smallFont; Layout.fillWidth: true; horizontalAlignment: Text.AlignLeft }
                            }
                        }
                    }
                }
                Item { Layout.fillHeight: true }
                QQC2.Button {
                    text: tr.i18n("More detail…")
                    icon.name: "utilities-system-monitor"
                    flat: true
                    onClicked: run.connectSource("setsid -f plasma-systemmonitor --page-name overview >/dev/null 2>&1")
                    QQC2.ToolTip.visible: hovered
                    QQC2.ToolTip.text: tr.i18n("KDE's System Monitor: per-core graphs, sensors, history")
                }
            }
            // the one picked, big, with its numbers
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.margins: Kirigami.Units.largeSpacing * 2
                Layout.leftMargin: Kirigami.Units.largeSpacing
                spacing: Kirigami.Units.largeSpacing
                RowLayout {
                    Kirigami.Heading { level: 1; type: Kirigami.Heading.Type.Primary; text: [tr.i18n("Processor"), tr.i18n("Memory"), tr.i18n("Disk"), tr.i18n("Network")][root.perfView] }
                    Item { Layout.fillWidth: true }
                    QQC2.Label {
                        opacity: 0.7
                        elide: Text.ElideRight
                        Layout.maximumWidth: Kirigami.Units.gridUnit * 20
                        text: root.perfView === 0 ? root.perfNow.cpu_name
                            : root.perfView === 1 ? tr.i18n("%1 in all", root.size(root.perfNow.mem_total)) : ""
                    }
                }
                QQC2.Label {
                    opacity: 0.6
                    font: Kirigami.Theme.smallFont
                    text: [tr.i18n("% used, the last 60 seconds"), tr.i18n("% in use, the last 60 seconds"), tr.i18n("Read and write speed, the last 60 seconds"),
                           tr.i18n("Send and receive speed, the last 60 seconds")][root.perfView]
                }
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 12
                    color: Qt.alpha(Kirigami.Theme.textColor, 0.04)
                    border.color: Qt.alpha(Kirigami.Theme.textColor, 0.12)
                    Graph {
                        anchors.fill: parent
                        anchors.margins: 4
                        values: [root.cpuHist, root.memHist, root.diskHist, root.netHist][root.perfView]
                        ceiling: root.perfView < 2 ? 100 : 0
                    }
                }
                Flow {
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.largeSpacing
                    Repeater {
                        model: root.perfView === 0 ? [[tr.i18n("Utilisation"), Math.round(root.cpuPct) + "%"], [tr.i18n("Cores"), root.perfNow.cores],
                                                      [tr.i18n("Processes"), root.perfNow.procs], [tr.i18n("Threads"), root.perfNow.threads],
                                                      [tr.i18n("Up time"), root.upTime(root.perfNow.uptime)]]
                             : root.perfView === 1 ? [[tr.i18n("In use"), root.size(root.perfNow.mem_used)],
                                                      [tr.i18n("Available"), root.size(root.perfNow.mem_total - root.perfNow.mem_used)],
                                                      [tr.i18n("Cached"), root.size(root.perfNow.mem_cached)],
                                                      [tr.i18n("Swap in use"), tr.i18n("%1 of %2", root.size(root.perfNow.swap_used), root.size(root.perfNow.swap_total))]]
                             : root.perfView === 2 ? [[tr.i18n("Read"), root.rate(root.diskRead)], [tr.i18n("Write"), root.rate(root.diskWrite)]]
                             : [[tr.i18n("Receive"), root.rate(root.netIn)], [tr.i18n("Send"), root.rate(root.netOut)]]
                        Rectangle {
                            required property var modelData
                            width: Math.max(Kirigami.Units.gridUnit * 5, fact.implicitWidth + 24)
                            height: fact.implicitHeight + 16
                            radius: 10
                            color: Qt.alpha(Kirigami.Theme.textColor, 0.05)
                            ColumnLayout {
                                id: fact
                                anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
                                spacing: 0
                                QQC2.Label { text: modelData[0]; opacity: 0.6; font: Kirigami.Theme.smallFont }
                                QQC2.Label { text: String(modelData[1]); font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.2; font.weight: Font.DemiBold }
                            }
                        }
                    }
                }
            }
        }

        // ---- App history ----
        Loader { active: root.seen.indexOf(2) >= 0; source: "file:///usr/share/fennek/apps/apphistory/Page.qml" }

        // ---- Startup ----
        Loader {
            active: root.seen.indexOf(3) >= 0   // loaded when first shown
            sourceComponent: KcmView { kcm: "kcm_autostart" }
        }

        // ---- Users ----
        QQC2.ScrollView {
            contentWidth: availableWidth
            ColumnLayout {
                width: parent.width
                spacing: 0
                RowLayout {
                    Layout.fillWidth: true
                    Layout.margins: Kirigami.Units.largeSpacing
                    QQC2.Label { text: tr.i18n("Signed in"); opacity: 0.6; Layout.fillWidth: true }
                    QQC2.Label { text: tr.i18n("Processes"); opacity: 0.6; Layout.preferredWidth: Kirigami.Units.gridUnit * 5; horizontalAlignment: Text.AlignRight }
                    QQC2.Label { text: tr.i18n("Processor"); opacity: 0.6; Layout.preferredWidth: Kirigami.Units.gridUnit * 5; horizontalAlignment: Text.AlignRight }
                    QQC2.Label { text: tr.i18n("Memory"); opacity: 0.6; Layout.preferredWidth: Kirigami.Units.gridUnit * 8; horizontalAlignment: Text.AlignRight }
                }
                Repeater {
                    model: root.people
                    QQC2.ItemDelegate {
                        required property var modelData
                        Layout.fillWidth: true
                        contentItem: RowLayout {
                            spacing: Kirigami.Units.largeSpacing
                            Kirigami.Icon { source: "user-identity"; Layout.preferredWidth: Kirigami.Units.iconSizes.medium; Layout.preferredHeight: Kirigami.Units.iconSizes.medium }
                            QQC2.Label { textFormat: Text.PlainText; text: modelData.name + (modelData.you ? " (" + tr.i18n("you") + ")" : ""); Layout.fillWidth: true; elide: Text.ElideRight }
                            QQC2.Label { text: modelData.procs; Layout.preferredWidth: Kirigami.Units.gridUnit * 5; horizontalAlignment: Text.AlignRight }
                            QQC2.Label { text: root.percent(modelData.cpu); Layout.preferredWidth: Kirigami.Units.gridUnit * 5; horizontalAlignment: Text.AlignRight }
                            QQC2.Label { text: root.size(modelData.mem); Layout.preferredWidth: Kirigami.Units.gridUnit * 8; horizontalAlignment: Text.AlignRight }
                        }
                    }
                }
            }
        }

        // ---- Details ----
        ColumnLayout {
            spacing: 0
            RowLayout {
                Layout.fillWidth: true
                Layout.rightMargin: Kirigami.Units.largeSpacing * 2
                spacing: 0
                SortTitle { key: "name"; label: tr.i18n("Name"); Layout.preferredWidth: Kirigami.Units.gridUnit * 10 }
                SortTitle { key: "pid"; label: "PID"; Layout.preferredWidth: Kirigami.Units.gridUnit * 4 }
                SortTitle { key: "status"; label: tr.i18n("Status"); Layout.preferredWidth: Kirigami.Units.gridUnit * 5 }
                SortTitle { key: "user"; label: tr.i18n("User"); Layout.preferredWidth: Kirigami.Units.gridUnit * 6 }
                SortTitle { key: "cpu"; label: tr.i18n("Processor"); Layout.preferredWidth: Kirigami.Units.gridUnit * 6 }
                SortTitle { key: "mem"; label: tr.i18n("Memory"); Layout.preferredWidth: Kirigami.Units.gridUnit * 8 }
                SortTitle { key: "cmd"; label: tr.i18n("Command"); Layout.fillWidth: true }
            }
            Kirigami.Separator { Layout.fillWidth: true }
            ListView {
                id: detailList
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                model: root.tab === 5 ? root.sortedProcs() : []
                reuseItems: true
                QQC2.ScrollBar.vertical: QQC2.ScrollBar {}
                delegate: QQC2.ItemDelegate {
                    required property var modelData
                    width: ListView.view.width
                    highlighted: root.selectedPid === modelData.pid
                    onClicked: root.selectedPid = modelData.pid
                    // who started it: the program that launched this one (PID 1 / none: started by the system)
                    QQC2.ToolTip.visible: hovered
                    QQC2.ToolTip.delay: 700
                    QQC2.ToolTip.text: modelData.parent ? tr.i18n("Started by %1 (PID %2)", String(modelData.parent).replace(/[<>&]/g, ""), modelData.ppid)
                                                        : tr.i18n("Started by the system")
                    TapHandler {
                        acceptedButtons: Qt.RightButton
                        onTapped: { root.selectedPid = modelData.pid; rowMenu.openFor("", false, modelData.pid, modelData.own) }
                    }
                    contentItem: RowLayout {
                        spacing: 0
                        QQC2.Label { textFormat: Text.PlainText; text: modelData.name; elide: Text.ElideRight; Layout.preferredWidth: Kirigami.Units.gridUnit * 10 }
                        QQC2.Label { text: modelData.pid; Layout.preferredWidth: Kirigami.Units.gridUnit * 4 }
                        QQC2.Label { text: tr.i18n(modelData.status); Layout.preferredWidth: Kirigami.Units.gridUnit * 5 }
                        QQC2.Label { textFormat: Text.PlainText; text: modelData.user; elide: Text.ElideRight; Layout.preferredWidth: Kirigami.Units.gridUnit * 6 }
                        QQC2.Label { text: root.percent(modelData.cpu); Layout.preferredWidth: Kirigami.Units.gridUnit * 6 }
                        QQC2.Label { text: root.size(modelData.mem); Layout.preferredWidth: Kirigami.Units.gridUnit * 8 }
                        QQC2.Label { textFormat: Text.PlainText; text: modelData.cmd; elide: Text.ElideRight; opacity: 0.6; Layout.fillWidth: true }
                    }
                }
            }
        }

        // ---- Services ----
        ColumnLayout {
            spacing: 0
            RowLayout {
                Layout.fillWidth: true
                Layout.margins: Kirigami.Units.largeSpacing
                Layout.bottomMargin: Kirigami.Units.smallSpacing
                QQC2.Label { text: tr.i18n("Service"); opacity: 0.6; Layout.fillWidth: true }
                QQC2.Label { text: tr.i18n("For"); opacity: 0.6; Layout.preferredWidth: Kirigami.Units.gridUnit * 7 }
                QQC2.Label { text: tr.i18n("Status"); opacity: 0.6; Layout.preferredWidth: Kirigami.Units.gridUnit * 5 }
            }
            Kirigami.Separator { Layout.fillWidth: true }
            ListView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                model: root.tab === 6 ? root.shownUnits() : []
                reuseItems: true
                QQC2.ScrollBar.vertical: QQC2.ScrollBar {}
                Kirigami.PlaceholderMessage {
                    anchors.centerIn: parent
                    width: parent.width - Kirigami.Units.gridUnit * 4
                    visible: parent.count === 0
                    text: root.filter !== "" ? tr.i18n("No service matches") : tr.i18n("No services to show")
                    explanation: root.filter !== "" ? "" : tr.i18n("The list of services couldn't be read on this system.")
                }
                delegate: QQC2.ItemDelegate {
                    required property var modelData
                    width: ListView.view.width
                    highlighted: !!root.selectedService && root.selectedService.unit === modelData.unit && root.selectedService.scope === modelData.scope
                    onClicked: root.selectedService = modelData
                    contentItem: RowLayout {
                        spacing: Kirigami.Units.largeSpacing
                        ColumnLayout {
                            spacing: 0
                            Layout.fillWidth: true
                            QQC2.Label { textFormat: Text.PlainText; text: modelData.desc || modelData.unit; elide: Text.ElideRight; Layout.fillWidth: true }
                            QQC2.Label { textFormat: Text.PlainText; text: modelData.unit; opacity: 0.5; font: Kirigami.Theme.smallFont; elide: Text.ElideRight; Layout.fillWidth: true }
                        }
                        QQC2.Label { text: modelData.scope === "user" ? tr.i18n("Your account") : tr.i18n("The computer"); opacity: 0.7; Layout.preferredWidth: Kirigami.Units.gridUnit * 7 }
                        QQC2.Label {
                            text: root.stateText(modelData)
                            Layout.preferredWidth: Kirigami.Units.gridUnit * 5
                            color: modelData.active === "failed" ? Kirigami.Theme.negativeTextColor
                                 : modelData.active === "active" ? Kirigami.Theme.positiveTextColor : Kirigami.Theme.disabledTextColor
                        }
                    }
                }
            }
        }
    }
}
