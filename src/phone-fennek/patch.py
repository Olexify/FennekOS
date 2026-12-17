#!/usr/bin/python3
"""Fennek OS change to the Phone panel, applied to the installed files during the image build (build.sh): every connected
device on its own card, and what it can do (send a file, ring it, browse it...) as tiles instead of in a small menu.

If a new version changed a piece looked for, the build stops here with the piece named.

  patch.py /usr/share/plasma/plasmoids/org.kde.kdeconnect
"""
import pathlib, shutil, sys

d = pathlib.Path(sys.argv[1]) / "contents/ui"
shutil.copy(pathlib.Path(__file__).parent / "../network-fennek/PanelTile.qml", d / "PanelTile.qml")


def edit(name, *pairs):
    t = (d / name).read_text(encoding="utf-8")
    for old, new in pairs:
        assert t.count(old) == 1, f"{name}: expected 1 of: {old[:80]!r}"
        t = t.replace(old, new)
    (d / name).write_text(t, encoding="utf-8")


def between(name, start, end):
    t = (d / name).read_text(encoding="utf-8")
    assert t.count(start) == 1 and t.count(end) == 1, f"{name}: {start[:60]!r} or {end[:60]!r} changed"
    return t[t.index(start):t.index(end)]


f = "DeviceDelegate.qml"
menu = between(f, "    PlasmaExtras.Menu {\n", "    DropArea {\n")
assert menu.count("PlasmaExtras.MenuItem {") == menu.count("onClicked:") == 5, "the phone's menu has other entries now: give them a tile"
display = between(f, "                    // Remote screen icon\n", "                    RowLayout {\n                        id: connectionInformation")
more = between(f, "                    PlasmaComponents.ToolButton {\n                        id: overflowMenu", "                // Notifications Header\n")


tip = between(f, "            // ToolTipArea covering entire header area\n", "            // Real device header\n")   # it would lie over the tiles


def tile(shown, icon, text, clicked, toggle="toggle: false"):
    return f"""            PanelTile {{
                {toggle}
                visible: {shown}
                icon.name: "{icon}"
                text: i18n("{text}")
                onClicked: {clicked}
            }}
"""


tiles = """        GridLayout {   // what the device can do
            Layout.fillWidth: true
            columns: 3
            rowSpacing: Kirigami.Units.smallSpacing
            columnSpacing: Kirigami.Units.smallSpacing

""" + tile("share.available", "document-send-symbolic", "Share file", "fileDialog.open()",
           'toggle: false\n                hint: i18n("Drop a file to transfer it onto your phone.")') \
    + tile("sftp.available", "folder-symbolic", "Browse this device", "sftp.browse()") \
    + tile("findmyphone.available", "notifications-symbolic", "Ring my phone", "findmyphone.ring()") \
    + tile("sms.available", "dialog-messages-symbolic", "SMS Messages", "sms.plugin.launchApp()") \
    + tile("clipboard.clipboard?.isAutoShareDisabled ?? false", "edit-paste-symbolic", "Send Clipboard", "clipboard.sendClipboard()") \
    + tile("virtualmonitor.available", "video-display-symbolic", "Virtual Display", """{
                    if (virtualmonitor.plugin.active) {
                        virtualmonitor.plugin.stop();
                        prompt.visible = false;
                    } else {
                        virtualmonitor.plugin.requestVirtualMonitor();
                        prompt.subtitle = virtualmonitor.plugin.lastError;
                        prompt.visible = prompt.subtitle.length > 0;
                    }
                }""", "on: visible && !!virtualmonitor.plugin?.active") + "        }\n\n"

edit(f, (menu, ""), (display, ""), (tip, ""), (more, "                }\n\n" + tiles),
     ("            Layout.topMargin: Kirigami.Units.smallSpacing\n            Layout.preferredHeight: root.notificationsExpanded",
      "            Layout.topMargin: root.notificationsExpanded ? Kirigami.Units.smallSpacing : 0\n            Layout.preferredHeight: root.notificationsExpanded"),
     ("    background: Item {}\n\n    padding: Kirigami.Units.smallSpacing\n", """    background: Rectangle {
        radius: 10
        color: Qt.alpha(Kirigami.Theme.textColor, 0.05)
        border.width: 1
        border.color: Qt.alpha(Kirigami.Theme.textColor, 0.12)
    }

    padding: Kirigami.Units.largeSpacing
"""),
     ("                    // Device name\n                    Kirigami.Heading {\n", """                    Kirigami.Icon {
                        source: ({desktop: "computer-symbolic", laptop: "computer-laptop-symbolic", tablet: "tablet-symbolic", tv: "video-television-symbolic"})[root.device.type] ?? "phone-symbolic"
                        fallback: "phone-symbolic"
                        Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                        Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                    }

                    // Device name
                    Kirigami.Heading {
                        Layout.fillWidth: true   // a long name gets dots instead of pushing the battery out
"""))
edit("FullRepresentation.qml",
     ("            clip: true\n", """            clip: true
            spacing: Kirigami.Units.smallSpacing * 1.5
            topMargin: Kirigami.Units.smallSpacing * 2
            bottomMargin: Kirigami.Units.smallSpacing * 2
            leftMargin: Kirigami.Units.smallSpacing * 2
            rightMargin: Kirigami.Units.smallSpacing * 2
"""),
     ('pairedDevicesModel.count === 0 ? "edit-none" : "network-disconnect"', '"phone-symbolic"'))
