// Fennek Search: every file and folder that matches, in a list with columns (Name, Folder, Date modified, Size),
// sortable, like the classic search results. Instant: it asks the running index (fennek-search --ask), never scans
// itself. The chips under the box add a filter; typed ones work too, as in Start: ext:pdf  size:>10mb  path:Work
// Run as fennek-app search [QUERY].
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
    title: query.text ? tr.i18n("Search: %1", query.text) : tr.i18n("Search")
    width: Kirigami.Units.gridUnit * 52
    height: Kirigami.Units.gridUnit * 34
    minimumWidth: Kirigami.Units.gridUnit * 30
    minimumHeight: Kirigami.Units.gridUnit * 18

    readonly property string helper: "/usr/libexec/fennek-search --ask "
    property var rows: []           // {path, name, folder, size, mtime, dir}
    property string sortKey: ""     // "" = best match first
    property bool sortDown: false
    property bool searching: false
    property bool failed: false

    function q(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'" }
    function size(b) {
        return Qt.locale().formattedDataSize(b, b >= 1048576 ? 1 : 0, Locale.DataSizeTraditionalFormat)
    }
    function when(t) { return t ? new Date(t * 1000).toLocaleString(Qt.locale(), Locale.ShortFormat) : "" }
    function tint(a) { return Qt.alpha(Kirigami.Theme.textColor, a) }
    function icon(row) {
        if (row.dir) return "folder"
        const ext = row.name.slice(row.name.lastIndexOf(".") + 1).toLowerCase()
        for (const name in icons) if (icons[name].includes(ext)) return name
        return "text-x-generic"
    }
    readonly property var icons: ({
        "image-x-generic": ["png", "jpg", "jpeg", "gif", "webp", "bmp", "svg", "heic", "tif", "tiff", "raw", "avif"],
        "video-x-generic": ["mp4", "mkv", "webm", "avi", "mov", "wmv", "flv", "m4v"],
        "audio-x-generic": ["mp3", "flac", "ogg", "opus", "wav", "m4a", "aac", "wma"],
        "application-pdf": ["pdf"],
        "x-office-document": ["doc", "docx", "odt", "rtf"],
        "x-office-spreadsheet": ["xls", "xlsx", "ods", "csv"],
        "x-office-presentation": ["ppt", "pptx", "odp"],
        "package-x-generic": ["zip", "7z", "rar", "tar", "gz", "xz", "zst", "bz2", "iso"],
        "application-x-ms-dos-executable": ["exe", "msi"]
    })
    // What is asked for: the typed words and the chips' filters.
    property string kind: ""
    property string age: ""
    property string big: ""
    readonly property string wanted: [query.text.trim(), kind, age, big].filter(s => s !== "").join(" ")
    function shown() {
        if (!sortKey) return rows
        const k = sortKey, dir = sortDown ? -1 : 1
        return rows.slice().sort((a, b) => (a.dir !== b.dir && k === "name" ? b.dir - a.dir
            : (typeof a[k] === "string" ? a[k].localeCompare(b[k]) : a[k] - b[k]) * dir))
    }
    function run() {
        if (wanted === "") { rows = []; searching = false; return }
        searching = true
        ds.connectSource(helper + q(wanted))
    }

    P5Support.DataSource {
        id: ds
        engine: "executable"
        onNewData: (source, data) => {
            disconnectSource(source)
            if (source !== root.helper + root.q(root.wanted)) return   // an older search
            root.searching = false
            root.failed = data["exit code"] !== 0
            const out = []
            for (const line of (data.stdout || "").split("\n")) {
                const f = line.split("\t")
                if (f.length !== 4) continue
                const cut = f[0].lastIndexOf("/")
                out.push({ path: f[0], name: f[0].slice(cut + 1), folder: f[0].slice(0, cut).replace(/^\/var\/home\/[^/]+|^\/home\/[^/]+/, "~"),
                           size: Number(f[1]), mtime: Number(f[2]), dir: f[3] === "1" })
            }
            root.rows = out
        }
    }
    Timer { id: later; interval: 220; onTriggered: root.run() }
    Component.onCompleted: openArguments(Qt.application.arguments)
    function openArguments(args) {
        const start = args.slice(2).join(" ")
        if (start) { query.text = start; run() }
        query.forceActiveFocus()
    }

    onWantedChanged: later.restart()

    // A filter as a pill: click to use it, click again to drop it.
    component Chip: QQC2.AbstractButton {
        id: chip
        property bool on: false
        padding: Kirigami.Units.smallSpacing * 1.5
        leftPadding: Kirigami.Units.largeSpacing * 1.5
        rightPadding: leftPadding
        Accessible.role: Accessible.CheckBox
        Accessible.checked: on
        contentItem: QQC2.Label { text: chip.text; horizontalAlignment: Text.AlignHCenter }
        background: Rectangle {
            radius: height / 2
            color: chip.on ? Qt.alpha(Kirigami.Theme.linkColor, 0.16) : root.tint(chip.hovered ? 0.10 : 0.05)
            border.color: chip.visualFocus ? Kirigami.Theme.focusColor : chip.on ? Qt.alpha(Kirigami.Theme.linkColor, 0.45) : root.tint(0.12)
        }
    }
    // The page without a list: an icon, a heading, a line under it.
    component Notice: ColumnLayout {
        property alias icon: noticeIcon.source
        property alias title: noticeTitle.text
        property alias text: noticeText.text
        anchors.centerIn: parent
        width: Math.min(parent.width - Kirigami.Units.gridUnit * 4, Kirigami.Units.gridUnit * 30)
        spacing: Kirigami.Units.largeSpacing
        Kirigami.Icon { id: noticeIcon; opacity: 0.7; Layout.alignment: Qt.AlignHCenter; Layout.preferredWidth: Kirigami.Units.iconSizes.huge; Layout.preferredHeight: Kirigami.Units.iconSizes.huge }
        Kirigami.Heading { id: noticeTitle; textFormat: Text.PlainText; level: 2; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; Layout.fillWidth: true }
        QQC2.Label { id: noticeText; opacity: 0.7; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; Layout.fillWidth: true }
    }

    component Title: QQC2.Label {
        property string key
        property string label
        text: label + (root.sortKey === key ? (root.sortDown ? " ▾" : " ▴") : "")
        opacity: titleMouse.containsMouse ? 1 : 0.75
        elide: Text.ElideRight
        topPadding: Kirigami.Units.smallSpacing * 2
        bottomPadding: Kirigami.Units.smallSpacing * 2
        MouseArea {
            id: titleMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: { if (root.sortKey === key) root.sortDown = !root.sortDown; else { root.sortKey = key; root.sortDown = key === "mtime" || key === "size" } }
        }
    }
    QQC2.Menu {
        id: menu
        property string path: ""
        QQC2.MenuItem { text: tr.i18n("Open"); icon.name: "document-open"; onTriggered: Qt.openUrlExternally("file://" + menu.path) }
        QQC2.MenuItem { text: tr.i18n("Open file location"); icon.name: "document-open-folder"; onTriggered: ds.connectSource("setsid -f dolphin --select " + root.q(menu.path) + " >/dev/null 2>&1") }
    }

    ColumnLayout {
        anchors { fill: parent; margins: Kirigami.Units.gridUnit; bottomMargin: Kirigami.Units.largeSpacing }
        spacing: Kirigami.Units.largeSpacing * 1.5
        Kirigami.SearchField {
            id: query
            Layout.fillWidth: true
            implicitHeight: Kirigami.Units.gridUnit * 2.3
            font.pixelSize: Kirigami.Theme.defaultFont.pixelSize * 1.15
            placeholderText: tr.i18n("Search your files and folders")
            Keys.onDownPressed: if (list.count) { list.forceActiveFocus(); list.currentIndex = 0 }
            onAccepted: if (list.count) Qt.openUrlExternally("file://" + list.model[0].path)
        }
        Flow {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing * 1.5
            Repeater {
                model: [[tr.i18n("Folders"), "type:folder"], [tr.i18n("Documents"), "type:doc"], [tr.i18n("Pictures"), "type:image"],
                        [tr.i18n("Videos"), "type:video"], [tr.i18n("Music"), "type:audio"], [tr.i18n("Archives"), "type:archive"]]
                Chip {
                    required property var modelData
                    text: modelData[0]
                    on: root.kind === modelData[1]
                    onClicked: root.kind = on ? "" : modelData[1]
                }
            }
            Item { width: Kirigami.Units.largeSpacing; height: 1 }
            Chip { text: tr.i18n("Last 7 days"); on: root.age !== ""; onClicked: root.age = on ? "" : "dm:week" }
            Chip { text: tr.i18n("Over 10 MB"); on: root.big !== ""; onClicked: root.big = on ? "" : "size:>10mb" }
        }
        RowLayout {
            visible: list.count > 0
            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.largeSpacing
            Layout.rightMargin: Kirigami.Units.largeSpacing + Kirigami.Units.gridUnit
            Layout.bottomMargin: -Kirigami.Units.largeSpacing
            spacing: Kirigami.Units.largeSpacing
            Title { key: "name"; label: tr.i18n("Name"); Layout.fillWidth: true; Layout.minimumWidth: Kirigami.Units.gridUnit * 11 }
            Title { key: "folder"; label: tr.i18n("Folder"); Layout.preferredWidth: Kirigami.Units.gridUnit * 15 }
            Title { key: "mtime"; label: tr.i18n("Date modified"); Layout.preferredWidth: Kirigami.Units.gridUnit * 8 }
            Title { key: "size"; label: tr.i18n("Size"); Layout.preferredWidth: Kirigami.Units.gridUnit * 5; horizontalAlignment: Text.AlignRight }
        }
        ListView {
            id: list
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            model: root.shown()
            reuseItems: true
            QQC2.ScrollBar.vertical: QQC2.ScrollBar {}
            Keys.onReturnPressed: if (currentIndex >= 0) Qt.openUrlExternally("file://" + model[currentIndex].path)
            Keys.onUpPressed: currentIndex > 0 ? currentIndex-- : query.forceActiveFocus()
            Keys.onDownPressed: if (currentIndex < count - 1) currentIndex++
            delegate: QQC2.ItemDelegate {
                required property var modelData
                required property int index
                width: ListView.view.width - Kirigami.Units.gridUnit
                leftPadding: Kirigami.Units.largeSpacing
                rightPadding: Kirigami.Units.largeSpacing
                highlighted: ListView.isCurrentItem && list.activeFocus
                onClicked: Qt.openUrlExternally("file://" + modelData.path)
                TapHandler {
                    acceptedButtons: Qt.RightButton
                    onTapped: { menu.path = modelData.path; menu.popup() }
                }
                contentItem: RowLayout {
                    spacing: Kirigami.Units.largeSpacing
                    Kirigami.Icon {
                        source: root.icon(modelData)
                        Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                        Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                    }
                    QQC2.Label { textFormat: Text.PlainText; text: modelData.name; elide: Text.ElideRight; Layout.fillWidth: true; Layout.minimumWidth: Kirigami.Units.gridUnit * 9 }
                    QQC2.Label { textFormat: Text.PlainText; text: modelData.folder; elide: Text.ElideMiddle; opacity: 0.7; Layout.preferredWidth: Kirigami.Units.gridUnit * 15 }
                    QQC2.Label { text: root.when(modelData.mtime); opacity: 0.8; Layout.preferredWidth: Kirigami.Units.gridUnit * 8 }
                    QQC2.Label { text: modelData.dir ? "" : root.size(modelData.size); opacity: 0.8; Layout.preferredWidth: Kirigami.Units.gridUnit * 5; horizontalAlignment: Text.AlignRight }
                }
            }

            Notice {
                visible: root.wanted === "" && list.count === 0
                icon: "system-search-symbolic"
                title: tr.i18n("Find anything on this PC")
                text: tr.i18n("Type to search. Your home folder and plugged-in drives.")
            }
            Notice {
                visible: root.wanted !== "" && !root.searching && !later.running && list.count === 0
                icon: root.failed ? "dialog-information-symbolic" : "system-search-symbolic"
                title: root.failed ? tr.i18n("Search isn't running yet") : tr.i18n("Nothing found")
                text: root.failed ? tr.i18n("It starts with your session; try again in a moment.") : tr.i18n("Try fewer letters, or turn a filter off.")
            }
        }
        QQC2.Label {
            opacity: 0.6
            text: root.searching ? tr.i18n("Searching…")
                : list.count === 0 ? ""
                : list.count >= 500 ? tr.i18n("The first 500 matches. Type more to narrow it down.")
                : tr.i18np("%1 match", "%1 matches", list.count)
        }
    }
}
