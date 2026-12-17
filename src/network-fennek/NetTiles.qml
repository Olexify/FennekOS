// Fennek OS: the switches of the network panel as tiles under the list, the same as in the action center: violet when on.
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.networkmanagement as PlasmaNM

RowLayout {
    id: tiles

    readonly property bool plane: PlasmaNM.Configuration.airplaneModeEnabled

    spacing: Kirigami.Units.smallSpacing

    PanelTile {
        visible: availableDevices.wirelessDeviceAvailable
        enabled: !tiles.plane && enabledConnections.wirelessHwEnabled
        on: enabled && enabledConnections.wirelessEnabled
        text: i18nd("plasma_applet_org.fennek.actioncenter", "Wi-Fi")
        icon.name: "network-wireless"
        onClicked: handler.enableWireless(!on)
    }
    PanelTile {
        visible: availableDevices.modemDeviceAvailable
        enabled: !tiles.plane && enabledConnections.wwanHwEnabled
        on: enabled && enabledConnections.wwanEnabled
        text: i18nd("plasma_applet_org.fennek.actioncenter", "Mobile data")
        icon.name: "network-mobile-on"
        onClicked: handler.enableWwan(!on)
    }
    PanelTile {
        on: tiles.plane
        text: i18nd("plasma_applet_org.fennek.actioncenter", "Airplane mode")
        icon.name: "network-flightmode-on"
        onClicked: {
            const enable = !on;
            handler.enableAirplaneMode(enable);
            PlasmaNM.Configuration.airplaneModeEnabled = enable;
        }
    }
    PanelTile {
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
