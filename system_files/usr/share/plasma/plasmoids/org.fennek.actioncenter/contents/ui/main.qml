// Fennek action center: a button at the end of the taskbar. Two tabs: your notifications (newest first, clear one
// or all; snips with a preview) and your clipboard (pick one to paste it, remove, clear). Below, a grid of quick tiles: Wi-Fi, Bluetooth, Airplane mode, Do not disturb, Battery saver,
// Night light, Dark mode, Screenshot, All settings. Notification history is Plasma's own (pop-ups work as before).
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PC3
import org.kde.plasma.extras as PlasmaExtras
import org.kde.plasma.plasma5support as P5Support
import org.kde.notificationmanager as NotificationManager
import org.kde.plasma.private.clipboard as Clip
import org.kde.kquickcontrolsaddons as KQuickAddons
import org.kde.plasma.networkmanagement as PlasmaNM
import org.kde.bluezqt as BluezQt
import org.kde.kcmutils as KCMUtils
import org.kde.kirigami as Kirigami
import org.kde.taskmanager as TaskManager

PlasmoidItem {
    id: root
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    readonly property int unread: history.unreadNotificationsCount || 0
    toolTipMainText: i18n("Action center")
    toolTipSubText: unread > 0 ? i18np("%1 new", "%1 new", unread) : i18n("No new notifications")

    NotificationManager.Settings { id: notifySettings }
    // Clipboard history (the clipboard service's own list: text, links, images and snips).
    Clip.HistoryModel { id: clipHistory }
    // Picking an entry pastes it into the window that had the keyboard before this opened. Not when that was the
    // desktop or nothing: there Ctrl+V would drop the text as a new file.
    TaskManager.TasksModel { id: windows }
    property bool appHadKeyboard: false
    Connections {
        target: windows
        function onActiveTaskChanged() { if (!root.expanded) root.appHadKeyboard = windows.activeTask.valid }
    }
    property string page: "notifications"   // or "clipboard"
    NotificationManager.Notifications {
        id: history
        showExpired: true
        showDismissed: true
        sortMode: NotificationManager.Notifications.SortByDate
        groupMode: NotificationManager.Notifications.GroupDisabled
        urgencies: NotificationManager.Notifications.CriticalUrgency | NotificationManager.Notifications.NormalUrgency
    }
    readonly property bool dndOn: {
        const t = notifySettings.notificationsInhibitedUntil
        return t !== undefined && !isNaN(t) && t.getTime() > Date.now()
    }
    function setDnd(on) {
        notifySettings.notificationsInhibitedUntil = on ? new Date(Date.now() + 365 * 86400000) : new Date(NaN)
        notifySettings.save()
    }

    PlasmaNM.Handler { id: nm }
    PlasmaNM.EnabledConnections { id: nmEnabled }
    PlasmaNM.AvailableDevices { id: nmDevices }

    P5Support.DataSource {
        id: run
        engine: "executable"
        onNewData: (source, data) => {
            if (source === root.profileCmd)
                root.batterySaver = data.stdout.indexOf("power-saver") >= 0
            else if (source === root.lookCmd)
                root.darkMode = /^org\.fennek\.(?!desktop$)/.test(data.stdout.trim())   // Dark and the colour themes are all dark
            else if (source === root.nightCmd)
                root.nightLight = data.stdout.trim() === "true"
            else if (source === "/usr/libexec/fennek-brightness get")
                root.brightness = data.stdout.trim() === "" ? -1 : parseInt(data.stdout)
            disconnectSource(source)
        }
    }
    // Battery saver = the power-saver power profile (same as the battery menu), read when the panel opens.
    readonly property string profileCmd: "busctl --system get-property org.freedesktop.UPower.PowerProfiles "
                                         + "/org/freedesktop/UPower/PowerProfiles org.freedesktop.UPower.PowerProfiles ActiveProfile"
    property bool batterySaver: false
    // Night light = KWin's night colour (warmer screen in the evening), on/off like the settings page.
    readonly property string nightCmd: "kreadconfig6 --file kwinrc --group NightColor --key Active --default false"
    property bool nightLight: false
    // On = warm right now and until switched off (like the classic toggle; KDE's own default only warms the screen
    // from sunset, so "on" did nothing in the daytime). --notify: KWin applies it at once.
    function setNightLight(on) {
        const w = "kwriteconfig6 --notify --file kwinrc --group NightColor --key "
        run.connectSource(on ? w + "Mode Constant && " + w + "Active true" : w + "Active false")
        nightLight = on
    }
    // Dark mode = the Fennek OS Dark look (the same switch as in Settings > Appearance > Themes).
    readonly property string lookCmd: "kreadconfig6 --group KDE --key LookAndFeelPackage"
    property bool darkMode: false
    function setDarkMode(on) {
        run.connectSource("plasma-apply-lookandfeel --apply " + (on ? "org.fennek.dark.desktop" : "org.fennek.desktop"))
        darkMode = on
    }
    // Screen brightness (laptops, monitors with brightness control); -1 = none, slider hidden.
    property int brightness: -1
    Timer { id: setBrightness; interval: 120; onTriggered: run.connectSource("/usr/libexec/fennek-brightness set " + root.brightness) }
    // Super+V (fennek-clipboard-open) asks for the Clipboard tab before it opens this.
    Connections {
        target: Plasmoid.configuration
        function onClipboardRequestChanged() { root.page = "clipboard" }
    }
    onExpandedChanged: if (!expanded) page = "notifications"; else {   // closed: back to Notifications next time
        run.connectSource(profileCmd); run.connectSource(nightCmd); run.connectSource(lookCmd); run.connectSource("/usr/libexec/fennek-brightness get")
    }
    function setProfile(name) {
        run.connectSource("busctl --system set-property org.freedesktop.UPower.PowerProfiles /org/freedesktop/UPower/PowerProfiles "
                          + "org.freedesktop.UPower.PowerProfiles ActiveProfile s " + name)
        batterySaver = name === "power-saver"
    }

    compactRepresentation: MouseArea {
        Layout.minimumWidth: Kirigami.Units.iconSizes.medium + Kirigami.Units.largeSpacing
        hoverEnabled: true
        onClicked: root.expanded = !root.expanded
        Rectangle { anchors.fill: parent; color: Kirigami.Theme.textColor; opacity: parent.containsMouse ? 0.08 : 0; radius: 4 }
        Kirigami.Icon {
            anchors.centerIn: parent
            width: Kirigami.Units.iconSizes.smallMedium; height: width
            source: root.dndOn ? "notifications-disabled" : root.unread > 0 ? "notification-active" : "notification-inactive"
        }
        Rectangle {   // unread count
            visible: root.unread > 0
            anchors { right: parent.right; top: parent.top; margins: 4 }
            width: Math.max(height, count.implicitWidth + 6); height: 16; radius: 8
            color: Kirigami.Theme.highlightColor
            PC3.Label { id: count; anchors.centerIn: parent; text: root.unread > 99 ? "99+" : root.unread
                        color: Kirigami.Theme.highlightedTextColor; font.pixelSize: 10 }
        }
    }

    fullRepresentation: ColumnLayout {
        Layout.preferredWidth: Kirigami.Units.gridUnit * 24
        Layout.preferredHeight: Kirigami.Units.gridUnit * 36
        spacing: Kirigami.Units.smallSpacing

        RowLayout {   // two tabs: Notifications | Clipboard
            Layout.fillWidth: true
            Layout.margins: Kirigami.Units.smallSpacing
            Repeater {
                model: [{ id: "notifications", name: i18n("Notifications") }, { id: "clipboard", name: i18n("Clipboard") }]
                PC3.ToolButton {
                    required property var modelData
                    readonly property bool current: root.page === modelData.id
                    text: modelData.name
                    flat: true
                    font.weight: current ? Font.DemiBold : Font.Normal
                    opacity: current ? 1 : 0.65
                    onClicked: root.page = modelData.id
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        width: parent.width - Kirigami.Units.smallSpacing * 2; height: 2; radius: 1   // as wide as the name
                        color: Kirigami.Theme.highlightColor
                        visible: parent.current
                    }
                }
            }
            Item { Layout.fillWidth: true }
            PC3.ToolButton {
                text: i18n("Clear all")
                visible: root.page === "notifications" ? list.count > 0 : clips.count > 0
                onClicked: root.page === "notifications" ? history.clear(NotificationManager.Notifications.ClearExpired) : clipHistory.clearHistory()
            }
        }

        ListView {
            id: list
            visible: root.page === "notifications"
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.leftMargin: Kirigami.Units.smallSpacing   // in line with the tiles below
            Layout.rightMargin: Kirigami.Units.smallSpacing
            clip: true
            spacing: Kirigami.Units.smallSpacing * 2
            model: root.expanded ? history : null
            delegate: Rectangle {
                id: noteCard
                required property var model
                required property int index
                // An app that doesn't close its own notification would otherwise keep buttons that no longer do anything.
                readonly property int closeAfter: model.resident ? NotificationManager.Notifications.None : NotificationManager.Notifications.Close
                width: ListView.view.width
                height: card.implicitHeight + Kirigami.Units.smallSpacing * 6
                radius: 12
                color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, noteMouse.containsMouse ? 0.12 : 0.06)
                MouseArea {   // a click opens what it's about
                    id: noteMouse
                    anchors.fill: parent
                    enabled: noteCard.model.hasDefaultAction || (noteCard.model.urls || []).length === 1
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (noteCard.model.hasDefaultAction)
                            history.invokeDefaultAction(history.index(noteCard.index, 0), noteCard.closeAfter)
                        else
                            Qt.openUrlExternally(noteCard.model.urls[0])
                        root.expanded = false
                    }
                }
                // Laid out like the pop-up (src/notifications-fennek): icon, small app name, title, text, picture, buttons.
                ColumnLayout {
                    id: card
                    anchors { fill: parent; margins: Kirigami.Units.smallSpacing * 3 }
                    spacing: Kirigami.Units.smallSpacing * 3
                    RowLayout {
                        spacing: Kirigami.Units.smallSpacing * 3
                        Kirigami.Icon {
                            // a square picture is a person or an album: it takes the icon's place
                            source: carried.nativeWidth > 0 && !carried.wide ? model.image : /^battery/.test(model.iconName) ? "fennek-battery-low" : model.applicationIconName || model.iconName || "fennek-set-notifications"
                            Layout.preferredWidth: 36
                            Layout.preferredHeight: 36
                            Layout.alignment: Qt.AlignTop
                            Layout.topMargin: 2
                        }
                        ColumnLayout {
                            spacing: 2
                            Layout.fillWidth: true
                            RowLayout {
                                Layout.preferredHeight: Kirigami.Units.gridUnit   // the cross is taller: it reaches into the card's edge
                                Layout.rightMargin: -Kirigami.Units.smallSpacing * 2
                                PC3.Label { text: model.applicationName || ""; font: Kirigami.Theme.smallFont; opacity: 0.7; Layout.fillWidth: true; elide: Text.ElideRight }
                                PC3.Label {   // when it came: the time today, the date before that
                                    readonly property var when: model.updated || model.created
                                    font: Kirigami.Theme.smallFont
                                    opacity: 0.7
                                    text: !when ? "" : when.toDateString() === new Date().toDateString() ? when.toLocaleTimeString(Qt.locale(), Locale.ShortFormat)
                                                                                                        : when.toLocaleDateString(Qt.locale(), Locale.ShortFormat)
                                }
                                PC3.ToolButton {
                                    icon.color: Kirigami.Theme.textColor   // symbolic icons follow the panel's text colour
                                    icon.name: "dialog-close"
                                    icon.width: 16
                                    icon.height: 16
                                    opacity: hovered || visualFocus ? 1 : 0.6
                                    Accessible.name: i18n("Remove")
                                    onClicked: history.close(history.index(index, 0))
                                }
                            }
                            PC3.Label { text: model.summary || ""; font.weight: Font.DemiBold; Layout.fillWidth: true; wrapMode: Text.Wrap }
                            PC3.Label { text: model.body || ""; visible: text !== ""; opacity: 0.85; Layout.fillWidth: true; wrapMode: Text.Wrap
                                        maximumLineCount: 3; elide: Text.ElideRight; textFormat: Text.StyledText }
                        }
                    }
                    // A saved screenshot (or any picture the notification points to): its preview, like the classic snip toast.
                    Image {
                        readonly property string pic: (model.urls || []).map(String).filter(u => /\.(png|jpe?g|webp)$/i.test(u))[0] || ""
                        visible: pic !== ""
                        source: pic
                        Layout.fillWidth: true
                        Layout.preferredHeight: visible ? Kirigami.Units.gridUnit * 8 : 0
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                        sourceSize.height: Kirigami.Units.gridUnit * 16
                    }
                    // A snip only on the clipboard has no file: the picture the notification itself carries.
                    KQuickAddons.QImageItem {
                        id: carried
                        readonly property bool wide: nativeWidth > nativeHeight * 1.2
                        visible: wide
                        image: noteCard.model.image
                        fillMode: KQuickAddons.QImageItem.PreserveAspectFit
                        Layout.fillWidth: true
                        Layout.preferredHeight: wide ? Math.min(Kirigami.Units.gridUnit * 11, width * nativeHeight / nativeWidth) : 0
                    }
                    RowLayout {   // its buttons (Save, Annotate, ...) stay usable after the pop-up has gone
                        visible: actions.count > 0
                        spacing: Kirigami.Units.smallSpacing * 2
                        uniformCellSizes: actions.count < 4
                        Repeater {
                            id: actions
                            model: noteCard.model.actionNames || []
                            PC3.ToolButton {
                                required property int index
                                required property string modelData
                                text: noteCard.model.actionLabels[index]
                                Layout.fillWidth: true
                                leftPadding: Kirigami.Units.smallSpacing * 3
                                rightPadding: leftPadding
                                topPadding: 0
                                bottomPadding: 0
                                background: Rectangle {
                                    implicitHeight: 34
                                    radius: 8
                                    color: Qt.alpha(Kirigami.Theme.textColor, parent.down ? 0.22 : parent.hovered ? 0.16 : 0.09)
                                    border.width: parent.visualFocus ? 2 : 0
                                    border.color: Kirigami.Theme.focusColor
                                }
                                onClicked: {
                                    history.invokeAction(history.index(noteCard.index, 0), modelData, noteCard.closeAfter)
                                    root.expanded = false
                                }
                            }
                        }
                    }
                }
            }
            PlasmaExtras.PlaceholderMessage {
                anchors.centerIn: parent
                width: parent.width - Kirigami.Units.gridUnit * 4
                visible: list.count === 0
                iconName: "notification-inactive"
                text: i18n("No new notifications")
            }
        }

        ListView {   // clipboard history: click to paste
            id: clips
            visible: root.page === "clipboard"
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.leftMargin: Kirigami.Units.smallSpacing
            Layout.rightMargin: Kirigami.Units.smallSpacing
            clip: true
            spacing: Kirigami.Units.smallSpacing
            model: root.expanded && root.page === "clipboard" ? clipHistory : null
            delegate: Rectangle {
                id: clipCard
                required property var model
                readonly property var uuid: model.uuid !== undefined ? model.uuid : model.UuidRole
                readonly property bool isImage: model.type === 4   // the picture's file is in decoration
                width: ListView.view.width
                height: clipRow.implicitHeight + Kirigami.Units.largeSpacing * 2
                radius: 8
                color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, clipMouse.containsMouse ? 0.12 : 0.06)
                MouseArea {
                    id: clipMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: {
                        clipHistory.moveToTop(clipCard.uuid)
                        const paste = root.appHadKeyboard
                        root.expanded = false
                        // ponytail: a fixed moment for the keyboard to return to that window; wait on it if this misfires.
                        if (paste) run.connectSource("sleep 0.3; /usr/libexec/fennek-paste")
                    }
                }
                RowLayout {
                    id: clipRow
                    anchors { fill: parent; margins: Kirigami.Units.largeSpacing }
                    Image {
                        visible: clipCard.isImage
                        source: clipCard.isImage ? clipCard.model.decoration : ""
                        asynchronous: true
                        cache: false
                        sourceSize.height: Kirigami.Units.gridUnit * 12
                        fillMode: Image.PreserveAspectFit
                        horizontalAlignment: Image.AlignLeft
                        Layout.fillWidth: true
                        Layout.preferredHeight: visible ? Kirigami.Units.gridUnit * 6 : 0
                    }
                    PC3.Label {
                        visible: !clipCard.isImage
                        text: (clipCard.model.display || "").trim()
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        maximumLineCount: 3
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }
                    PC3.ToolButton {
                        icon.color: Kirigami.Theme.textColor
                        icon.name: "dialog-close"
                        Layout.alignment: Qt.AlignTop
                        Accessible.name: i18n("Remove")
                        onClicked: clipHistory.remove(clipCard.uuid)
                    }
                }
            }
            PlasmaExtras.PlaceholderMessage {
                anchors.centerIn: parent
                width: parent.width - Kirigami.Units.gridUnit * 4
                visible: clips.count === 0
                iconName: "klipper-symbolic"
                text: i18n("Nothing copied yet")
                explanation: i18n("Text and pictures you copy, and your snips, show up here")
            }
        }

        GridLayout {   // quick tiles
            Layout.fillWidth: true
            Layout.margins: Kirigami.Units.smallSpacing
            columns: 4
            rowSpacing: Kirigami.Units.smallSpacing
            columnSpacing: Kirigami.Units.smallSpacing
            Repeater {
                model: [
                    { label: i18n("Wi-Fi"), settings: "kcm_networkmanagement", icon: "network-wireless", show: nmDevices.wirelessDeviceAvailable, checkable: true,
                      on: () => nmEnabled.wirelessEnabled, act: () => nm.enableWireless(!nmEnabled.wirelessEnabled) },
                    { label: i18n("Bluetooth"), settings: "kcm_bluetooth", icon: "network-bluetooth", show: BluezQt.Manager.adapters.length > 0, checkable: true,
                      on: () => !BluezQt.Manager.bluetoothBlocked, act: () => BluezQt.Manager.bluetoothBlocked = !BluezQt.Manager.bluetoothBlocked },
                    { label: i18n("Airplane mode"), settings: "kcm_networkmanagement", icon: "network-flightmode-on", show: true, checkable: true,
                      on: () => PlasmaNM.Configuration.airplaneModeEnabled,
                      act: () => { const v = !PlasmaNM.Configuration.airplaneModeEnabled; nm.enableAirplaneMode(v); PlasmaNM.Configuration.airplaneModeEnabled = v } },
                    { label: i18n("Do not disturb"), settings: "kcm_notifications", icon: "notifications-disabled", show: true, checkable: true,
                      on: () => root.dndOn, act: () => root.setDnd(!root.dndOn) },
                    { label: i18n("Battery saver"), settings: "kcm_powerdevilprofilesconfig", icon: "battery-profile-powersave", show: true, checkable: true,
                      on: () => root.batterySaver, act: () => root.setProfile(root.batterySaver ? "balanced" : "power-saver") },
                    { label: i18n("Night light"), settings: "kcm_nightlight", icon: "redshift-status-on", show: true, checkable: true,
                      on: () => root.nightLight, act: () => root.setNightLight(!root.nightLight) },
                    { label: i18n("Dark mode"), settings: "personalize", icon: "fennek-dark-mode-symbolic", show: true, checkable: true,
                      on: () => root.darkMode, act: () => root.setDarkMode(!root.darkMode) },
                    { label: i18n("Screenshot"), icon: "camera-photo", show: true, checkable: false,
                      on: () => false, act: () => { root.expanded = false; run.connectSource("spectacle --region") } },
                    { label: i18n("All settings"), icon: "configure-symbolic", show: true, checkable: false,
                      on: () => false, act: () => { root.expanded = false; run.connectSource("fennek-app settings") } }
                ]
                // Quick tile: filled accent when on, soft grey when off; icon over the label.
                delegate: Rectangle {
                    id: tile
                    readonly property bool on: modelData.checkable && modelData.on()
                    visible: modelData.show
                    Layout.fillWidth: true
                    Layout.preferredHeight: Kirigami.Units.gridUnit * 3.6
                    radius: 8
                    color: on ? Kirigami.Theme.highlightColor
                              : Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b,
                                        tileMouse.containsMouse ? 0.14 : 0.08)
                    Behavior on color { ColorAnimation { duration: 120 } }
                    Accessible.role: modelData.checkable ? Accessible.CheckBox : Accessible.Button
                    Accessible.name: modelData.label
                    Accessible.checked: on
                    activeFocusOnTab: true
                    Keys.onSpacePressed: modelData.act()
                    Keys.onReturnPressed: modelData.act()
                    border.width: activeFocus ? 2 : 0
                    border.color: Kirigami.Theme.focusColor
                    ColumnLayout {
                        anchors.centerIn: parent
                        width: parent.width - Kirigami.Units.smallSpacing * 2
                        spacing: Kirigami.Units.smallSpacing
                        Kirigami.Icon {
                            source: modelData.icon
                            Layout.alignment: Qt.AlignHCenter
                            Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                            Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                            color: tile.on ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
                            isMask: true
                        }
                        PC3.Label {
                            text: modelData.label
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.Wrap   // longer words in other languages take a second line, not "…"
                            maximumLineCount: 2
                            elide: Text.ElideRight
                            font: Kirigami.Theme.smallFont
                            color: tile.on ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
                        }
                    }
                    MouseArea {
                        id: tileMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        // Right-click: straight to the settings behind the tile (like the classic quick actions).
                        onClicked: mouse => {
                            if (mouse.button === Qt.RightButton && modelData.settings) {
                                root.expanded = false
                                run.connectSource("fennek-app settings " + modelData.settings)
                            } else if (mouse.button === Qt.LeftButton) {
                                modelData.act()
                            }
                        }
                    }
                }
            }
        }

        RowLayout {   // brightness, only where the screen supports it
            visible: root.brightness >= 0
            Layout.fillWidth: true
            Layout.margins: Kirigami.Units.largeSpacing
            spacing: Kirigami.Units.largeSpacing
            Kirigami.Icon { source: "brightness-high"; Layout.preferredWidth: 22; Layout.preferredHeight: 22 }
            PC3.Slider {
                Layout.fillWidth: true
                from: 1; to: 100; stepSize: 1
                value: Math.max(1, root.brightness)
                onMoved: { root.brightness = value; setBrightness.restart() }
            }
        }
    }
}
