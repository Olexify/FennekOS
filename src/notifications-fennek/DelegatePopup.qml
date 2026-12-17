/*
    SPDX-FileCopyrightText: 2018-2019 Kai Uwe Broulik <kde@privat.broulik.de>
    SPDX-FileCopyrightText: 2024 Marco Martin <mart@kde.org>

    SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL

    Fennek OS: the notification card. Icon on the left, the app's name small, title, text, then a wide picture, the
    buttons, and the time left as a thin line at the bottom.
*/

import QtQuick
import QtQuick.Layouts

import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import org.kde.kquickcontrolsaddons as KQuickControlsAddons

import org.kde.notificationmanager as NotificationManager
import plasma.applet.org.kde.plasma.notifications as Notifications

import "../components" as Components


BaseDelegate {
    id: delegateRoot

    property real shadowExtent   // given from Plasma 6.8.4 on; the card has its space inside

    readonly property bool critical: modelInterface.urgency === NotificationManager.Notifications.CriticalUrgency
    // A wide picture (a screenshot) gets its own place; a square one (a person's photo) takes the icon's.
    readonly property bool widePicture: picture.nativeWidth > picture.nativeHeight * 1.2

    Layout.preferredWidth: (footerLoader.item as Item)?.implicitWidth ?? -1

    body: bodyLabel
    icon: icon
    footer: footerLoader.item as Item
    columns: 2
    columnSpacing: Kirigami.Units.smallSpacing * 3

    Accessible.role: Accessible.Notification

    Components.Icon {
        id: icon
        Layout.row: 0
        Layout.column: 0
        Layout.rowSpan: 3
        Layout.topMargin: 2
        Layout.preferredWidth: 40
        Layout.preferredHeight: 40
        source: {
            const i = (!delegateRoot.widePicture && delegateRoot.modelInterface.icon)
                || delegateRoot.modelInterface.applicationIconSource || "fennek-set-notifications";
            return /^battery/.test(i) ? "fennek-battery-low" : i;   // not the taskbar's thin line icon
        }
        visible: true
        modelInterface: delegateRoot.modelInterface
    }

    RowLayout {
        Layout.row: 0
        Layout.column: 1
        Layout.fillWidth: true
        Layout.preferredHeight: Kirigami.Units.gridUnit   // the buttons are taller: they reach into the card's edge
        Layout.rightMargin: -Kirigami.Units.smallSpacing * 2

        PlasmaComponents3.Label {
            Layout.fillWidth: true
            text: delegateRoot.modelInterface.applicationName
                  + (delegateRoot.modelInterface.originName ? " · " + delegateRoot.modelInterface.originName : "")
            textFormat: Text.PlainText
            elide: Text.ElideRight
            font: Kirigami.Theme.smallFont
            color: delegateRoot.critical ? Kirigami.Theme.neutralTextColor : Kirigami.Theme.textColor
            opacity: delegateRoot.critical ? 1 : 0.7
        }
        Components.HeadingButtons {
            opacity: 0.8
            modelInterface: delegateRoot.modelInterface
        }
    }

    Components.Summary {
        id: summary
        Layout.row: 1
        Layout.column: 1
        Layout.topMargin: 4
        Layout.fillWidth: true
        modelInterface: delegateRoot.modelInterface

        KQuickControlsAddons.MouseEventListener {
            anchors.fill: parent
            visible: delegateRoot.modelInterface.hasDefaultAction && !delegateRoot.hasBodyText
            onClicked: delegateRoot.modelInterface.defaultActionInvoked();
        }
    }

    KQuickControlsAddons.MouseEventListener {
        Layout.row: 2
        Layout.column: 1
        Layout.topMargin: 2
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.maximumHeight: Kirigami.Units.gridUnit * delegateRoot.modelInterface.maximumLineCount
        // The body doesn't need to influence the implicit width in any way, this avoids a binding loop
        implicitWidth: -1
        implicitHeight: scroll.implicitHeight
        visible: delegateRoot.hasBodyText
        opacity: 0.85
        onClicked: {
            if (delegateRoot.modelInterface.hasDefaultAction && !delegateRoot.hoveredLink) {
                delegateRoot.modelInterface.defaultActionInvoked();
            }
        }
        PlasmaComponents3.ScrollView {
            id: scroll
            anchors.fill: parent
            contentWidth: bodyLabel.width

            // This avoids a binding loop
            PlasmaComponents3.ScrollBar.vertical.visible: delegateRoot.modelInterface.maximumLineCount > 0 && bodyLabel.implicitHeight > parent.Layout.maximumHeight
            PlasmaComponents3.ScrollBar.horizontal.visible: false

            Components.Body {
                id: bodyLabel
                width: scroll.width - scroll.PlasmaComponents3.ScrollBar.vertical.width
                modelInterface: delegateRoot.modelInterface
                Accessible.ignored: true // ignore HTML body in favor of Accessible.description on delegateRoot
            }
        }
    }

    KQuickControlsAddons.QImageItem {
        id: picture
        Layout.row: 3
        Layout.column: 0
        Layout.columnSpan: 2
        Layout.topMargin: Kirigami.Units.smallSpacing * 3
        Layout.fillWidth: true
        Layout.preferredHeight: nativeWidth > 0 ? Math.min(Kirigami.Units.gridUnit * 11, width * nativeHeight / nativeWidth) : 0
        visible: delegateRoot.widePicture
        image: typeof delegateRoot.modelInterface.icon === "string" ? undefined : delegateRoot.modelInterface.icon
        fillMode: KQuickControlsAddons.QImageItem.PreserveAspectFit
        smooth: true
    }

    Components.FooterLoader {
        id: footerLoader
        Layout.row: 4
        Layout.column: 0
        Layout.columnSpan: 2
        Layout.topMargin: Kirigami.Units.smallSpacing * 3
        Layout.fillWidth: true
        modelInterface: delegateRoot.modelInterface
        iconContainerItem: icon
    }

    // The time left; a full line in the warning colour when the notification stays until it's dealt with.
    Item {
        Layout.row: 5
        Layout.column: 0
        Layout.columnSpan: 2
        Layout.topMargin: Kirigami.Units.smallSpacing * 2
        Layout.bottomMargin: -Kirigami.Units.smallSpacing * 2
        Layout.fillWidth: true
        implicitHeight: 3
        visible: delegateRoot.critical || Notifications.Globals.notificationSettings.showPopupTimeout

        Rectangle {
            readonly property real share: delegateRoot.critical ? 1
                : delegateRoot.modelInterface.timeout > 0 ? delegateRoot.modelInterface.remainingTime / delegateRoot.modelInterface.timeout : 0
            height: parent.height
            width: Math.round(parent.width * share)
            radius: height / 2
            color: delegateRoot.critical ? Kirigami.Theme.neutralTextColor : Kirigami.Theme.highlightColor
        }
    }
}
