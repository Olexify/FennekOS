// Fennek OS update for existing desktops (once per user): the media player leaves the ^ arrow. On neither list, it shows
// next to the sound icon while something plays and hides again after.
panels().forEach(function (panel) {
    panel.widgets().forEach(function (w) {
        if (w.type !== "org.kde.plasma.systemtray") return
        w.currentConfigGroup = ["General"]
        var l = w.readConfig("hiddenItems")
        l = typeof l === "string" ? (l ? l.split(",") : []) : (l || [])
        w.writeConfig("hiddenItems", l.filter(function (id) { return id !== "org.kde.plasma.mediacontroller" }))
    })
})
