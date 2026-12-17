// Fennek OS: the top of the network panel: the search box and, beside it, the QR code scanner (only when it is there) and
// the settings. The switches are tiles at the bottom (NetTiles.qml).
import QtQuick
import QtQuick.Layouts
import org.kde.kcmutils as KCMUtils
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.extras as PlasmaExtras
import org.kde.plasma.networkmanagement as PlasmaNM

RowLayout {
    id: toolbar

    // What the empty list says (ConnectionListPage.qml).
    readonly property bool wifiOn: !displayplaneModeMessage && enabledConnections.wirelessHwEnabled && enabledConnections.wirelessEnabled
    readonly property bool displayWifiOffMessage: availableDevices.wirelessDeviceAvailable && !wifiOn
    readonly property bool displayWifiConnectingMessage: availableDevices.wirelessDeviceAvailable && wifiOn && searchTextField.text.length === 0
    readonly property bool displayWwanMessage: availableDevices.modemDeviceAvailable
        && (displayplaneModeMessage || !enabledConnections.wwanHwEnabled || !enabledConnections.wwanEnabled)
    readonly property bool displayplaneModeMessage: PlasmaNM.Configuration.airplaneModeEnabled && mainWindow.airplaneModeAvailable

    property bool hasConnections
    property alias searchTextField: searchTextField

    spacing: Kirigami.Units.smallSpacing

    PlasmaNM.QrcaHandler {
        id: qrca
    }

    PlasmaExtras.SearchField {
        id: searchTextField

        Layout.fillWidth: true
        Layout.margins: Kirigami.Units.smallSpacing
        enabled: toolbar.hasConnections || text.length > 0
        focus: mainWindow.expanded && !Kirigami.InputMethod.willShowOnActive
        onTextChanged: appletProxyModel.setFilterFixedString(text)
    }

    PlasmaComponents3.ToolButton {
        icon.name: "view-barcode-qr"
        text: i18nc("@action:button", "Scan Wi-Fi QR Code")
        visible: availableDevices.wirelessDeviceAvailable && qrca.available
        display: PlasmaComponents3.ToolButton.IconOnly
        Accessible.description: i18nc("@info:tooltip", "Scan QR Code to connect to a Wi-Fi network")
        onClicked: qrca.launch()

        PlasmaComponents3.ToolTip {
            text: parent.Accessible.description
        }
    }

    PlasmaComponents3.ToolButton {
        visible: mainWindow.kcmAuthorized && !(plasmoid.containmentDisplayHints & PlasmaCore.Types.ContainmentDrawsPlasmoidHeading)
        icon.name: "configure"
        text: i18n("Configure network connections…")
        display: PlasmaComponents3.ToolButton.IconOnly
        onClicked: KCMUtils.KCMLauncher.openSystemSettings(mainWindow.kcm)

        PlasmaComponents3.ToolTip {
            text: parent.text
        }
    }
}
