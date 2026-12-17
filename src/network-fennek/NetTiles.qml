// Fennek OS: the switches of the network panel as tiles under the list, the same as in the action center: violet when on.
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.networkmanagement as PlasmaNM

RowLayout {
    id: tiles

    readonly property bool plane: PlasmaNM.Configuration.airplaneModeEnabled

    spacing: Kirigami.Units.smallSpacing

    component Tile: PlasmaComponents3.AbstractButton {
        id: tile

        property bool on
        property string hint

        Layout.fillWidth: true
        Layout.preferredWidth: 1   // all equally wide
        Layout.preferredHeight: Kirigami.Units.gridUnit * 3.6
        opacity: enabled ? 1 : 0.5
        hoverEnabled: true
        Accessible.role: Accessible.CheckBox
        Accessible.checkable: true
        Accessible.checked: on
        Accessible.description: hint

        readonly property color ink: on ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor

        background: Rectangle {
            radius: 8
            color: tile.on ? Kirigami.Theme.highlightColor : Qt.alpha(Kirigami.Theme.textColor, tile.hovered ? 0.14 : 0.08)
            border.width: tile.visualFocus ? 2 : 0
            border.color: Kirigami.Theme.focusColor
            Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration } }
        }
        contentItem: Item {
            ColumnLayout {
                anchors.centerIn: parent
                width: parent.width - Kirigami.Units.smallSpacing * 2
                spacing: Kirigami.Units.smallSpacing
                Kirigami.Icon {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                    Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                    source: tile.icon.name
                    isMask: true
                    color: tile.ink
                }
                PlasmaComponents3.Label {
                    Layout.fillWidth: true
                    text: tile.text
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    font: Kirigami.Theme.smallFont
                    color: tile.ink
                }
            }
        }
        PlasmaComponents3.ToolTip {
            text: tile.hint
            visible: tile.hovered && text !== ""
        }
    }

    Tile {
        visible: availableDevices.wirelessDeviceAvailable
        enabled: !tiles.plane && enabledConnections.wirelessHwEnabled
        on: enabled && enabledConnections.wirelessEnabled
        text: i18nd("plasma_applet_org.fennek.actioncenter", "Wi-Fi")
        icon.name: "network-wireless"
        onClicked: handler.enableWireless(!on)
    }
    Tile {
        visible: availableDevices.modemDeviceAvailable
        enabled: !tiles.plane && enabledConnections.wwanHwEnabled
        on: enabled && enabledConnections.wwanEnabled
        text: i18nd("plasma_applet_org.fennek.actioncenter", "Mobile data")
        icon.name: "network-mobile-on"
        onClicked: handler.enableWwan(!on)
    }
    Tile {
        on: tiles.plane
        text: i18nd("plasma_applet_org.fennek.actioncenter", "Airplane mode")
        icon.name: "network-flightmode-on"
        onClicked: {
            const enable = !on;
            handler.enableAirplaneMode(enable);
            PlasmaNM.Configuration.airplaneModeEnabled = enable;
        }
    }
    Tile {
        visible: availableDevices.wirelessDeviceAvailable
        enabled: handler.hotspotSupported || on
        on: handler.hotspotActive
        text: i18n("Hotspot")
        icon.name: "network-wireless-hotspot"
        hint: {
            if (on) {
                return i18nc("@info:tooltip", "Disable Hotspot");
            }
            if (tiles.plane || !enabledConnections.wirelessEnabled) {
                return i18nc("@info:tooltip", "Cannot create a hotspot because Wi-Fi is disabled.");
            }
            return enabled ? i18nc("@info:tooltip", "Create Hotspot")
                : i18nc("@info:tooltip", "Cannot create a hotspot because all wireless radios are in use. Disconnect from the current Wi-Fi network or connect another wireless radio.");
        }
        onClicked: {
            if (PlasmaNM.Configuration.hotspotConnectionPath) {
                handler.stopHotspot();
            } else {
                handler.createHotspot();
            }
        }
    }
}
