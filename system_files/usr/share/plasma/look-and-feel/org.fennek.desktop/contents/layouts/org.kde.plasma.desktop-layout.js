// Classic taskbar: full width, docked at the bottom, 40 px, no virtual-desktop pager.
var panel = new Panel
panel.location = "bottom"
panel.floating = false   // docked to the screen edge, never floating
panel.hiding = "none"    // always visible
panel.height = 40
panel.opacity = "translucent"   // the wallpaper shows softly through (blurred)

// Classic Start menu (Tiled Menu): left rail, A-Z list with "Recently added", tile groups.
var start = panel.addWidget("com.github.zren.tiledmenu")
start.currentConfigGroup = ["General"]
start.writeConfig("icon", "fennek")
// Clean, theme-matched Start: icons in the left strip and the search box follow the system colours (so Power
// and the user picture are always visible), soft violet tiles, app names without descriptions.
start.writeConfig("sidebarFollowsTheme", true)
start.writeConfig("searchFieldFollowsTheme", true)
start.writeConfig("defaultTileColor", "#406d45b8")   // translucent accent violet (AARRGGBB), light and dark
start.writeConfig("showRecentApps", false)           // clean A-Z list, no "Most used" block
start.writeConfig("appDescription", "hidden")
start.writeConfig("hideSearchField", true)
start.writeConfig("popupHeight", 760)   // big by default: room for many tiles; resizable from its edge
start.writeConfig("favGridCols", 8)                 // just start typing; the field appears then
start.writeConfig("sidebarShortcuts", ["xdg:DOCUMENTS", "xdg:DOWNLOAD", "xdg:PICTURES", "xdg:VIDEOS", "fennek-settings.desktop"])
// Default tiles, classic: named groups, big and small tiles (base64 JSON, Tiled Menu's format;
// test.sh checks every tile points to an installed app). Groups: Fennek, Safety, Tools.
start.writeConfig("tileModel", "W3sieCI6MCwieSI6MCwidyI6NiwiaCI6MSwidGlsZVR5cGUiOiJncm91cCIsImxhYmVsIjoiRmVubmVrIn0seyJ4IjowLCJ5IjoxLCJ3IjoyLCJoIjoyLCJ1cmwiOiJvcmcubW96aWxsYS5maXJlZm94LmRlc2t0b3AiLCJsYWJlbCI6IkZpcmVmb3gifSx7IngiOjIsInkiOjEsInciOjIsImgiOjIsInVybCI6Im9yZy5rZGUuZG9scGhpbi5kZXNrdG9wIiwibGFiZWwiOiJGaWxlcyJ9LHsieCI6NCwieSI6MSwidyI6MSwiaCI6MSwidXJsIjoiZmVubmVrLXNldHRpbmdzLmRlc2t0b3AiLCJsYWJlbCI6IlNldHRpbmdzIn0seyJ4Ijo1LCJ5IjoxLCJ3IjoxLCJoIjoxLCJ1cmwiOiJvcmcua2RlLmRpc2NvdmVyLmRlc2t0b3AiLCJsYWJlbCI6IlN0b3JlIn0seyJ4Ijo0LCJ5IjoyLCJ3IjoxLCJoIjoxLCJ1cmwiOiJvcmcua2RlLmtvbnNvbGUuZGVza3RvcCIsImxhYmVsIjoiVGVybWluYWwifSx7IngiOjUsInkiOjIsInciOjEsImgiOjEsInVybCI6Im9yZy5rZGUua3dyaXRlLmRlc2t0b3AiLCJsYWJlbCI6IlRleHQgRWRpdG9yIn0seyJ4IjowLCJ5IjozLCJ3Ijo2LCJoIjoxLCJ0aWxlVHlwZSI6Imdyb3VwIiwibGFiZWwiOiJTYWZldHkifSx7IngiOjAsInkiOjQsInciOjIsImgiOjIsInVybCI6Im9yZy5rZGUucGxhc21hLXN5c3RlbW1vbml0b3IuZGVza3RvcCIsImxhYmVsIjoiVGFzayBNYW5hZ2VyIn0seyJ4IjoyLCJ5Ijo0LCJ3IjoyLCJoIjoyLCJ1cmwiOiJmZW5uZWstcXVhcmFudGluZS5kZXNrdG9wIiwibGFiZWwiOiJRdWFyYW50aW5lIn0seyJ4IjowLCJ5Ijo2LCJ3Ijo2LCJoIjoxLCJ0aWxlVHlwZSI6Imdyb3VwIiwibGFiZWwiOiJUb29scyJ9LHsieCI6MCwieSI6NywidyI6MiwiaCI6MiwidXJsIjoib3JnLmtkZS5zcGVjdGFjbGUuZGVza3RvcCIsImxhYmVsIjoiU2NyZWVuc2hvdCJ9LHsieCI6MiwieSI6NywidyI6MiwiaCI6MiwidXJsIjoib3JnLmtkZS5maWxlbGlnaHQuZGVza3RvcCIsImxhYmVsIjoiU3RvcmFnZSJ9LHsieCI6NCwieSI6NywidyI6MiwiaCI6MiwidXJsIjoib3JnLmtkZS5hcmsuZGVza3RvcCIsImxhYmVsIjoiQXJjaGl2ZXMifV0=")
start.writeConfig("favoriteApps", ["preferred://browser", "org.kde.dolphin.desktop", "fennek-settings.desktop",
                                   "org.kde.konsole.desktop", "org.kde.discover.desktop"])

// Classic order: Start, search icon, then the app icons (window overview: Super+Tab).
panel.addWidget("org.fennek.searchbox")
var tasks = panel.addWidget("org.kde.plasma.icontasks")
tasks.currentConfigGroup = ["General"]   // pinned: Fennek Settings (not KDE's full settings window), Store, Files, browser
tasks.writeConfig("launchers", ["applications:fennek-settings.desktop", "applications:org.kde.discover.desktop",
                                "preferred://filemanager", "preferred://browser"])
// A click on a stacked app shows its windows side by side, not the next one; pointing at a preview peeks at that window.
tasks.writeConfig("groupedTaskVisualization", 1)
tasks.writeConfig("highlightWindows", true)
panel.addWidget("org.kde.plasma.marginsseparator")
// Tray: network, sound and battery always visible; everything else behind the ^ arrow. The lists are the tray widget's
// own settings. Notifications must stay loaded: that item shows the pop-ups (the action center only lists them).
var tray = panel.addWidget("org.kde.plasma.systemtray")
tray.currentConfigGroup = ["General"]
var shown = ["org.kde.plasma.networkmanagement", "org.kde.plasma.volume", "org.kde.plasma.battery"]
var hidden = ["org.kde.plasma.notifications", "org.kde.plasma.clipboard", "org.kde.plasma.devicenotifier", "org.kde.kdeconnect",
              "org.kde.plasma.bluetooth", "org.kde.plasma.printmanager",
              "org.kde.plasma.cameraindicator", "org.kde.plasma.manage-inputmethod",
              "org.kde.plasma.keyboardindicator"]
tray.writeConfig("shownItems", shown)
tray.writeConfig("hiddenItems", hidden)
// Exactly these tray items exist: the stock language indicator never loads (Fennek's sits next to the clock),
// nor Brightness & Color (brightness, Night light and Dark mode are in the action center). A new tray has just enabled
// every stock item and marked it known, so this takes the others out and they stay out at the next sign-in.
// The media player is on neither list: it shows next to the sound icon while something plays, and hides again after.
tray.writeConfig("extraItems", shown.concat(hidden, ["org.kde.plasma.mediacontroller"]))
// Input language (ENG, УКР) next to the clock, like the classic taskbar; hidden with only one language.
panel.addWidget("org.fennek.keyboard")
// Clock: time with the date underneath; click for the calendar panel.
panel.addWidget("org.fennek.clock")
panel.addWidget("org.fennek.actioncenter").globalShortcut = "Meta+A"   // notifications + quick tiles; Super+A
panel.addWidget("org.fennek.showdesktop")   // thin strip at the very end, no icon

var desktopsArray = desktopsForActivity(currentActivity());
for (var j = 0; j < desktopsArray.length; j++) {
    desktopsArray[j].wallpaperPlugin = 'org.kde.image';
}
