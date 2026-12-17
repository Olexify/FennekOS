// Fennek OS: the Bluetooth panel's switch and "Pair Device..." as tiles under the list, like the network panel's.
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.extras as PlasmaExtras
import org.kde.plasma.plasmoid

PlasmaExtras.PlasmoidHeading {
    id: root

    required property PlasmoidItem plasmoidItem
    required property PlasmaCore.Action addDeviceAction
    required property PlasmaCore.Action toggleBluetoothAction
    required property PlasmaCore.Action toggleBadgeAction
    required property PlasmaCore.Action configureAction

    readonly property alias onSwitch: onSwitch

    position: PlasmaExtras.PlasmoidHeading.Footer
    topPadding: Kirigami.Units.smallSpacing * 2
    bottomPadding: Kirigami.Units.smallSpacing * 2
    leftPadding: Kirigami.Units.smallSpacing * 2
    rightPadding: Kirigami.Units.smallSpacing * 2

    contentItem: RowLayout {
        spacing: Kirigami.Units.smallSpacing

        PanelTile {
            id: onSwitch
            on: root.toggleBluetoothAction.checked
            enabled: root.toggleBluetoothAction.visible
            focus: root.plasmoidItem.expanded
            text: i18n("Bluetooth")
            icon.name: "network-bluetooth-symbolic"
            onClicked: root.toggleBluetoothAction.trigger()
        }
        PanelTile {
            toggle: false
            enabled: root.addDeviceAction.visible
            text: root.addDeviceAction.text
            icon.name: root.addDeviceAction.icon.name
            onClicked: root.addDeviceAction.trigger()
        }
    }
}
