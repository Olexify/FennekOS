#!/usr/bin/python3
"""Fennek OS change to the Printers panel, applied to Fedora's source during the image build (build.sh): every printer on
its own card, the default one in soft violet; the search box only with many printers; with no printer or no print
service a plain message with the way to the settings, instead of "No matches" and a red cross.

If a new Plasma version changed a piece looked for, the build stops here with the piece named.

  patch.py PRINT_MANAGER_SOURCE_DIR
"""
import pathlib, sys

d = pathlib.Path(sys.argv[1]) / "src/plasmoid"


def edit(name, *pairs):
    t = (d / name).read_text(encoding="utf-8")
    for old, new in pairs:
        assert t.count(old) == 1, f"{name}: expected 1 of: {old[:80]!r}"
        t = t.replace(old, new)
    (d / name).write_text(t, encoding="utf-8")


edit("FullRepresentation.qml",
     ("import org.kde.plasma.extras as PlasmaExtras\n", "import org.kde.plasma.plasmoid\nimport org.kde.plasma.extras as PlasmaExtras\n"),
     ("""        PlasmaExtras.SearchField {
            anchors.fill: parent
""", """        visible: printersFilterModel.count > 5 || search.text !== ""
        PlasmaExtras.SearchField {
            id: search
            anchors.fill: parent
"""),
     ("            spacing: Kirigami.Units.smallSpacing\n", "            spacing: Kirigami.Units.smallSpacing * 1.5\n"),
     ("            highlight: PlasmaExtras.Highlight {}\n", """            highlight: Rectangle {
                radius: 10
                color: Qt.alpha(Kirigami.Theme.textColor, 0.06)
            }
"""),
     ("""                    text: fullRep.serverUnavailable ? fullRep.printersModelError || i18n("No printers have been configured or discovered") : i18n("No matches")
                    iconName: fullRep.serverUnavailable ? "dialog-error" : "edit-none"
""", """                    id: message
                    readonly property bool searching: !fullRep.serverUnavailable && search.text !== ""
                    text: searching ? i18n("No matches") : fullRep.serverUnavailable && fullRep.printersModelError || i18n("No printers have been configured or discovered")
                    iconName: searching ? "edit-none" : "printer-symbolic"
                    helpfulAction: Kirigami.Action {
                        readonly property var settings: Plasmoid.internalAction("configure")
                        enabled: !message.searching && settings?.enabled
                        icon.name: "configure"
                        text: settings?.text.replace("&", "") ?? ""
                        onTriggered: settings.trigger()
                    }
"""))
edit("PrinterDelegate.qml",
     ("    icon: delegate.iconName\n", '    icon: "printer-symbolic"\n'),
     ('    iconEmblem: isPaused ? "emblem-pause" : ""\n', ""),   # the line below says it, and Resume
     ("    isBusy: delegate.printerState === 4\n", """    isBusy: delegate.printerState === 4
    // Only on the row under the pointer, the one opened, and while printing or paused.
    defaultActionButtonVisible: ListView.isCurrentItem || expanded || isBusy || isPaused

    Rectangle {   // the card, violet for the default printer
        readonly property color tint: delegate.isDefault ? Kirigami.Theme.linkColor : Kirigami.Theme.textColor
        z: -1
        anchors.fill: parent
        radius: 10
        color: Qt.alpha(tint, delegate.isDefault ? 0.14 : 0.05)
        border.width: 1
        border.color: Qt.alpha(tint, delegate.isDefault ? 0.40 : 0.12)
    }
"""))
