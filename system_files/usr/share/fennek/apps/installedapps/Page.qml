// Installed apps: what you installed, how big it is, one button to remove it. Behind it: /usr/libexec/fennek-installed-apps.
// Shown inside Settings (fennek-app installedapps opens Settings on it).
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami
import org.kde.ki18n

Item {
    id: root
    KI18nContext { id: tr; translationDomain: "fennek" }   // Fennek's own words in the person's language

    readonly property string helper: "/usr/libexec/fennek-installed-apps"
    readonly property string listCmd: helper + " list"
    property var apps: []
    property bool loaded: false
    property string busy: ""        // the app being removed
    property string error: ""
    property string search: ""
    property string sortBy: "name"
    property var pending: null

    function size(b) {
        return b > 0 ? Qt.locale().formattedDataSize(Math.max(b, 1000), b >= 1000000000 ? 1 : 0, Locale.DataSizeSIFormat) : ""
    }
    readonly property var shown: {
        const q = search.trim().toLowerCase()
        const out = apps.filter(a => q === "" || a.name.toLowerCase().indexOf(q) >= 0)
        return sortBy === "size" ? out.sort((a, b) => (b.size + (b.data || 0)) - (a.size + (a.data || 0))) : out
    }
    function quoted(s) { return "'" + s.replace(/'/g, "'\\''") + "'" }
    function remove(app, withData) {
        busy = app.id
        error = ""
        run.connectSource(helper + " uninstall " + app.kind + " " + quoted(app.id) + (withData ? " --data" : ""))
    }

    P5Support.DataSource {
        id: run
        engine: "executable"
        connectedSources: [root.listCmd]
        onNewData: (source, data) => {
            disconnectSource(source)
            if (source === root.listCmd) {
                try { root.apps = JSON.parse(data.stdout) } catch (e) {}
                root.loaded = true
            } else {
                if (data["exit code"] !== 0) root.error = tr.i18n("It wasn't removed.") + " " + (data.stderr || "").trim()
                root.busy = ""
                connectSource(root.listCmd)
            }
        }
    }

    Kirigami.PromptDialog {
        id: confirm
        parent: QQC2.Overlay.overlay
        title: root.pending ? tr.i18n("Remove %1?", root.pending.name.replace(/[<>]/g, "")) : ""
        subtitle: !root.pending ? ""
            : root.pending.kind === "classic" ? tr.i18n("Its own files and settings go. What you saved from inside it stays, in its folder under Sandbox.")
            : root.pending.kind === "trusted" ? tr.i18n("Its own uninstaller runs. Close any other classic programs first: it waits for them.")
            : root.pending.kind === "store" && root.pending.data > 0 ? tr.i18n("It takes up %1, and its saved data %2.", root.size(root.pending.size), root.size(root.pending.data))
            : tr.i18n("This takes it off the computer.")
        standardButtons: Kirigami.Dialog.Cancel
        customFooterActions: [
            Kirigami.Action {
                text: tr.i18n("Remove")
                icon.name: "edit-delete"
                onTriggered: { confirm.close(); root.remove(root.pending, deleteData.checked) }
            }
        ]
        QQC2.CheckBox {
            id: deleteData
            visible: !!root.pending && root.pending.kind === "store" && root.pending.data > 0
            text: tr.i18n("Also delete its settings and saved data")
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: Kirigami.Units.largeSpacing

        ColumnLayout {
            Layout.margins: Kirigami.Units.gridUnit * 2
            Layout.topMargin: Kirigami.Units.gridUnit
            Layout.bottomMargin: 0
            spacing: Kirigami.Units.smallSpacing
            Kirigami.Heading {
                text: !root.loaded ? tr.i18n("Looking…") : tr.i18np("%1 app", "%1 apps", root.apps.length)
                level: 1; type: Kirigami.Heading.Type.Primary
            }
            QQC2.Label { text: tr.i18n("Apps you added. What Fennek OS itself needs doesn't show here and can't be removed by accident."); opacity: 0.7; wrapMode: Text.Wrap; Layout.fillWidth: true }
            QQC2.Label { visible: root.error !== ""; text: root.error; color: Kirigami.Theme.negativeTextColor; wrapMode: Text.Wrap; Layout.fillWidth: true }
        }

        RowLayout {
            Layout.leftMargin: Kirigami.Units.gridUnit * 2
            Layout.rightMargin: Kirigami.Units.gridUnit * 2
            Kirigami.SearchField {
                Layout.fillWidth: true
                placeholderText: tr.i18n("Find an app")
                onTextChanged: root.search = text
            }
            QQC2.ComboBox {
                model: [tr.i18n("Sort by name"), tr.i18n("Sort by size")]
                onActivated: index => root.sortBy = index === 1 ? "size" : "name"
            }
            QQC2.Button {
                text: tr.i18n("Get more apps")
                icon.name: "plasmadiscover"
                onClicked: run.connectSource("setsid -f plasma-discover >/dev/null 2>&1")
            }
        }

        QQC2.ScrollView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: availableWidth
            ColumnLayout {
                width: parent.width
                spacing: Kirigami.Units.smallSpacing
                Repeater {
                    model: root.shown
                    delegate: QQC2.Pane {
                        id: row
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.leftMargin: Kirigami.Units.gridUnit * 2
                        Layout.rightMargin: Kirigami.Units.gridUnit * 2
                        padding: Kirigami.Units.largeSpacing
                        background: Rectangle { radius: 10; color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.05) }
                      contentItem: RowLayout {
                        spacing: Kirigami.Units.largeSpacing
                        Kirigami.Icon {
                            source: row.modelData.icon
                            fallback: "application-x-executable"
                            Layout.preferredWidth: Kirigami.Units.iconSizes.medium
                            Layout.preferredHeight: Kirigami.Units.iconSizes.medium
                        }
                        ColumnLayout {
                            spacing: 0
                            Layout.fillWidth: true
                            QQC2.Label { textFormat: Text.PlainText; text: row.modelData.name; font.weight: Font.DemiBold; elide: Text.ElideRight; Layout.fillWidth: true }
                            QQC2.Label {
                                text: row.modelData.kind === "classic" ? tr.i18n("Classic program, in its sandbox") : row.modelData.kind === "trusted" ? tr.i18n("Classic program, trusted") : row.modelData.kind === "extra" ? tr.i18n("Added by Fennek OS on request") : tr.i18n("From the Store")
                                opacity: 0.6
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }
                        QQC2.Label { text: root.size(row.modelData.size + (row.modelData.data || 0)); opacity: 0.85 }
                        QQC2.Button {
                            text: root.busy === row.modelData.id ? tr.i18n("Removing…") : tr.i18n("Remove")
                            enabled: root.busy === ""
                            onClicked: { deleteData.checked = false; root.pending = row.modelData; confirm.open() }
                        }
                      }
                    }
                }
                Kirigami.PlaceholderMessage {
                    visible: root.loaded && root.shown.length === 0
                    Layout.fillWidth: true
                    Layout.margins: Kirigami.Units.gridUnit * 2
                    icon.name: "fennek-set-defaultapps"
                    text: root.search === "" ? tr.i18n("No apps added yet") : tr.i18n("No app by that name")
                }
            }
        }
    }
}
