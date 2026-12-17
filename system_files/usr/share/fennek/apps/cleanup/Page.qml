// Free up space: what can be cleaned safely in your account, with sizes, each with its own Clean button (Recycle Bin,
// thumbnails, old temporary files, unused app parts); Downloads shown with an Open button, never cleaned for you.
// Behind it: /usr/libexec/fennek-cleanup. Shown inside Settings (fennek-app cleanup opens Settings on it).
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami
import org.kde.ki18n
import ".."

Item {
    id: root
    KI18nContext { id: tr; translationDomain: "fennek" }   // Fennek's own words in the person's language
    signal openSetting(string kcm)

    readonly property string helper: "/usr/libexec/fennek-cleanup"
    readonly property string sizesCmd: helper + " sizes"
    property var items: []
    property bool loaded: false
    property string busy: ""        // the key being cleaned

    function size(b) {
        if (b >= 1024) return Qt.locale().formattedDataSize(b, b >= 1073741824 ? 1 : 0, Locale.DataSizeTraditionalFormat)
        return b > 0 ? tr.i18n("%1 bytes", b) : tr.i18n("Nothing")
    }
    readonly property real total: items.filter(i => i.action === "clean").reduce((a, i) => a + i.bytes, 0)

    P5Support.DataSource {
        id: run
        engine: "executable"
        connectedSources: [root.sizesCmd]
        onNewData: (source, data) => {
            disconnectSource(source)
            if (source === root.sizesCmd) {
                try { root.items = JSON.parse(data.stdout) } catch (e) {}
                root.loaded = true
            } else {
                root.busy = ""
                connectSource(root.sizesCmd)
            }
        }
    }

    QQC2.ScrollView {
        anchors.fill: parent
        contentWidth: availableWidth
        ColumnLayout {
            width: parent.width
            spacing: Kirigami.Units.smallSpacing * 1.5

            StatusCard {
                iconName: !root.loaded ? "view-refresh" : root.total > 0 ? "edit-delete" : "checkmark"
                title: !root.loaded ? tr.i18n("Looking…") : root.total > 0 ? tr.i18n("%1 can be freed", root.size(root.total)) : tr.i18n("Nothing to free up")
                hint: tr.i18n("Only things that are safe to remove. Your own files are never touched here.")
            }

            Repeater {
                model: root.items
                delegate: SettingCard {
                    id: card
                    required property var modelData
                    readonly property bool some: modelData.bytes > 0 || modelData.count > 0
                    iconName: ({ trash: "edit-delete", thumbnails: "view-preview", cache: "document-revert",
                                 apps: "view-list-icons", downloads: "download" })[modelData.key] || "folder"
                    title: tr.i18n(modelData.name)
                    hint: tr.i18n(modelData.desc)
                    QQC2.Label {
                        text: card.modelData.key === "apps"
                              ? (card.modelData.count ? tr.i18np("%1 part", "%1 parts", card.modelData.count) : tr.i18n("Nothing"))
                              : root.size(card.modelData.bytes)
                        opacity: card.some ? 1 : 0.6
                        rightPadding: Kirigami.Units.smallSpacing
                    }
                    QQC2.Button {
                        visible: card.modelData.action === "clean" && card.some
                        text: root.busy === card.modelData.key ? tr.i18n("Cleaning…") : tr.i18n("Clean")
                        enabled: root.busy === ""
                        onClicked: { root.busy = card.modelData.key; run.connectSource(root.helper + " clean " + card.modelData.key) }
                    }
                    QQC2.Button {
                        visible: card.modelData.action === "open"
                        text: tr.i18n("Open")
                        onClicked: run.connectSource("xdg-open \"$(xdg-user-dir DOWNLOAD)\"")
                    }
                }
            }

            SettingCard {
                iconName: "fennek-diskusage"
                title: tr.i18n("See what uses space on your disks…")
                onOpened: run.connectSource("setsid -f filelight >/dev/null 2>&1")
            }
            Item { implicitHeight: Kirigami.Units.gridUnit }
        }
    }
}
