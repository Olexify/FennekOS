# Fennek icons: squircle app tiles with a soft gradient + white glyph; refined yellow folders.
# Regenerates the SVGs:  python branding/make-icons.py system_files
import math, re, sys
base = sys.argv[1] + "/usr/share/icons/Fennek/scalable"
hicolor = sys.argv[1] + "/usr/share/icons/hicolor/scalable/apps"
SQ = "M4 32C4 9.6 9.6 4 32 4s28 5.6 28 28-5.6 28-28 28S4 54.4 4 32z"


def tone(glyph):
    """The second tone: closed shapes are filled with see-through white under their outline."""
    def fill(m):
        shut = m[1] != "path" or re.search(r'[zZ]"', m[0])
        return m[0] if "fill=" in m[0] or not shut else m[0].replace(f"<{m[1]}", f'<{m[1]} fill="#fff" fill-opacity=".28"', 1)
    return re.sub(r"<(path|rect|circle)\b[^>]*>", fill, glyph)


def app(top, bottom, glyph, shape=SQ):
    return ('<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64"><defs>'
            f'<linearGradient id="t" x1=".15" y1="0" x2=".85" y2="1"><stop offset="0" stop-color="{top}"/><stop offset="1" stop-color="{bottom}"/></linearGradient>'
            '<radialGradient id="hl" cx=".25" cy=".05" r=".9"><stop offset="0" stop-color="#fff" stop-opacity=".34"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></radialGradient>'
            '<linearGradient id="rim" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity=".5"/><stop offset=".4" stop-color="#fff" stop-opacity=".06"/><stop offset="1" stop-color="#000" stop-opacity=".14"/></linearGradient>'
            '<filter id="sh" x="-20%" y="-20%" width="140%" height="140%"><feDropShadow dx="0" dy="1.2" stdDeviation="1.2" flood-opacity=".26"/></filter>'
            '</defs>'
            f'<path d="{shape}" fill="url(#t)" filter="url(#sh)"/><path d="{shape}" fill="url(#hl)"/>'
            f'<path d="{shape}" fill="none" stroke="url(#rim)" stroke-width="1"/>'
            f'<g fill="none" stroke="#fff" stroke-width="2.7" stroke-linecap="round" stroke-linejoin="round">{tone(glyph)}</g></svg>\n')


def dot(x, y, r=1.6, ink="#fff"):
    return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{ink}" stroke="none"/>'


def cog(r, deep, n=8):
    """A gear: n teeth with slanted sides."""
    p = [(32 + q * math.sin(a), 32 - q * math.cos(a)) for k in range(n)
         for q, a in (((r - deep, (k - .36) * 2 * math.pi / n), (r, (k - .2) * 2 * math.pi / n), (r, (k + .2) * 2 * math.pi / n), (r - deep, (k + .36) * 2 * math.pi / n)))]
    return '<path d="M' + "L".join(f"{x:.1f} {y:.1f}" for x, y in p) + 'z"/>'


shield = '<path d="M32 17l12 4.5v9c0 8-5.2 13.6-12 16.5-6.8-2.9-12-8.5-12-16.5v-9z"/>'
trash = ('<path d="M23 25.5l1.5 17.2a3 3 0 0 0 3 2.8h9a3 3 0 0 0 3-2.8L41 25.5z"/><path d="M19.5 25.5h25M27.5 25.5v-2.6a3 3 0 0 1 3-3h3a3 3 0 0 1 3 3v2.6"/>')
bell = ('<path d="M32 18.5c-5.4 0-9 4-9 9.2v4.1c0 1.6-.5 3-1.4 4.3l-1.3 1.9c-.8 1.2 0 2.8 1.5 2.8h20.4c1.5 0 2.3-1.6 1.5-2.8l-1.3-1.9a7.6 7.6 0 0 1-1.4-4.3v-4.1c0-5.2-3.6-9.2-9-9.2z"/>'
        '<path d="M28.6 45a3.8 3.8 0 0 0 6.8 0"/>'
        '<circle cx="41" cy="22" r="5.2" fill="#ffc94d" stroke="#6a3fd8" stroke-width="2.2"/>')
pad = ('<path d="M22 24h20a7 7 0 0 1 6.6 9.3l-2.6 8a4 4 0 0 1-6.7 1.4L36 39H28l-3.3 3.7a4 4 0 0 1-6.7-1.4l-2.6-8A7 7 0 0 1 22 24z"/><path d="M24 29v6M21 32h6" stroke-width="2.4"/>'
       + dot(40, 30.5) + dot(43, 34.5))
glyphs = {
    "files": ("#5aa9f8", "#1f6fd6", '<path d="M18 23a3 3 0 0 1 3-3h7l3 3h12a3 3 0 0 1 3 3v15a3 3 0 0 1-3 3H21a3 3 0 0 1-3-3z"/>'),
    "settings": ("#9aa3b0", "#5d6674", cog(14.5, 3.6) + '<circle cx="32" cy="32" r="4.6" fill="#fff" fill-opacity=".9" stroke="none"/>'),
    "firewall": ("#ff9b55", "#e2561f", shield + '<path d="M26 32h12M32 26v12" stroke-width="3"/>'),
    "quarantine": ("#a77bf3", "#6a35c9", shield + '<rect x="27" y="30.5" width="10" height="8" rx="1.5" fill="#fff" stroke="none"/><path d="M29 30.5v-2.5a3 3 0 0 1 6 0v2.5" stroke-width="2.6"/>'),
    # Launch (Win+R): an arrow leaving its box, on the Fennek violet
    "run": ("#9d8cff", "#5b3fd9", '<path d="M33 20h-10a3 3 0 0 0-3 3v18a3 3 0 0 0 3 3h18a3 3 0 0 0 3-3V31"/><path d="M30 34l15-15M37 19h8v8"/>'),
    "taskmanager": ("#4ad07f", "#15985a", '<rect x="17" y="19" width="30" height="26" rx="4.5"/><path d="M21.5 33h4l3.2-7 4.8 12.5 3.3-5.5h5.7"/>'),
    "terminal": ("#4a5160", "#1e222b", '<rect x="16.5" y="19" width="31" height="26" rx="4.5"/><path d="M22.5 27l5 5-5 5M31.5 37.5h8"/>'),
    "store": ("#b38af7", "#7543d6", '<path d="M21 26h22l-2 18H23z"/><path d="M27 26v-2a5 5 0 0 1 10 0v2"/>'),
    "notepad": ("#ffd36b", "#f0a91e", '<rect x="20" y="18" width="24" height="28" rx="4"/><path d="M26 26h12M26 32h12M26 38h7" stroke-width="2.4"/>'),
    "calculator": ("#ffa64d", "#f07316", '<rect x="20.5" y="17" width="23" height="30" rx="4"/><rect x="25" y="21.5" width="14" height="6" rx="1.8" fill="#fff" stroke="none"/>' + "".join(dot(x, y) for y in (34, 40.5) for x in (26.6, 32, 37.4))),
    "photos": ("#6ec6ff", "#2b86e8", '<rect x="18" y="21" width="28" height="22" rx="4"/><path d="M18 39l8-7 6 5 5-4 9 7" stroke-width="3"/><circle cx="39" cy="27.5" r="2.2" fill="#fff" stroke="none"/>'),
    "screenshot": ("#7d8cff", "#4655e0", '<path d="M19 26v-4a3 3 0 0 1 3-3h4M38 19h4a3 3 0 0 1 3 3v4M45 38v4a3 3 0 0 1-3 3h-4M26 45h-4a3 3 0 0 1-3-3v-4"/><circle cx="32" cy="32" r="5"/>'),
    "trash": ("#c3cad4", "#8b95a3", trash),
    "trashfull": ("#c3cad4", "#8b95a3", trash.replace('<path d="M23', '<path fill="#fff" fill-opacity=".85" d="M23', 1)),
    "drive": ("#9aa3b0", "#5d6674", '<rect x="17" y="25" width="30" height="16" rx="4"/><circle cx="40" cy="33" r="1.8" fill="#fff" stroke="none"/>'),
    "disc": ("#9aa3b0", "#5d6674", '<circle cx="32" cy="32" r="14"/><circle cx="32" cy="32" r="4" stroke-width="3"/>'),
    "usbstick": ("#9aa3b0", "#5d6674", '<rect x="24" y="27" width="16" height="20" rx="3.5"/><path d="M27 27v-9h10v9"/>'),
    "card": ("#9aa3b0", "#5d6674", '<path d="M22 20a3 3 0 0 1 3-3h10l8 8v19a3 3 0 0 1-3 3H25a3 3 0 0 1-3-3z"/><path d="M28 24v4M34 24v4" stroke-width="3"/>'),
    "pc": ("#5aa9f8", "#1f6fd6", '<rect x="17" y="20" width="30" height="19" rx="3"/><path d="M27 45h10M32 39v6"/>'),
    "archives": ("#d2ab82", "#916b4c", '<path d="M18 20h28v6H18z"/><path d="M20 26h24v16a3 3 0 0 1-3 3H23a3 3 0 0 1-3-3z"/><path d="M29 32h6"/>'),
    "storage": ("#43d0c2", "#159a8f", '<circle cx="32" cy="32" r="12"/><path d="M32 20v12h12"/>'),
    "phone": ("#6fd36f", "#2f9e46", '<rect x="24" y="17" width="16" height="30" rx="3.5"/><path d="M30 42h4"/>'),
    "sharing": ("#7c8cf8", "#4352d6", '<rect x="17" y="20" width="30" height="19" rx="3"/><path d="M27 45h10M32 39v6"/><path d="M28 30l4-4 4 4M32 26v8" stroke-width="3"/>'),
    "pdf": ("#ff7a6b", "#d93a2b", '<path d="M24 17h12l8 8v19a3 3 0 0 1-3 3H24a3 3 0 0 1-3-3V20a3 3 0 0 1 3-3z"/><path d="M36 17v8h8"/><path d="M26 34h12M26 39h8" stroke-width="3"/>'),
    "media": ("#ff6aa0", "#d62f6b", '<path d="M27 22l15 10-15 10z" fill="#fff" stroke="none"/>'),
    "music": ("#ff8a65", "#e8503a", '<path d="M30 42V24l12-3v17"/><circle cx="26.5" cy="42" r="3.5"/><circle cx="38.5" cy="38" r="3.5"/>'),
    "paint": ("#ffb74d", "#f57c00", '<path d="M40 18l6 6-14 14-6-6z"/><path d="M26 32c-4 0-6 3-6 6 0 2-1 4-3 5 5 1 12 0 14-5"/>'),
    "search": ("#8f86a8", "#4d4565", '<circle cx="29" cy="29" r="9.5"/><path d="M36 36l8 8"/>'),
    "apphistory": ("#ffc35a", "#e8901e", '<path d="M19 32a13 13 0 1 0 4-9.4"/><path d="M18 18v6h6"/><path d="M32 25v8l5 3"/>'),
    "encrypted": ("#9aa3b0", "#5d6674", '<rect x="16" y="20" width="32" height="15" rx="4"/><path d="M36 41v-2.5a3.5 3.5 0 0 1 7 0V41"/><rect x="33.5" y="41" width="12" height="7.5" rx="2" fill="#fff" stroke="none"/>' + dot(41, 27.5)),
    "camera": ("#7fdc6a", "#2f9e3a", '<rect x="16" y="22" width="21" height="20" rx="4.5"/><path d="M37 30l8.5-5a1.2 1.2 0 0 1 1.8 1v12a1.2 1.2 0 0 1-1.8 1L37 34z"/>'),
    "games": ("#5fd59a", "#1f9d5c", pad), "steam": ("#6b8fb8", "#2c4a70", pad),
    "mail": ("#58c7ff", "#1688d8", '<rect x="17" y="21" width="30" height="22" rx="4"/><path d="M18.5 24l11.2 8.6a3.8 3.8 0 0 0 4.6 0L45.5 24"/>'),
    "mpv": ("#a98bff", "#6040d8", '<circle cx="32" cy="32" r="13.5"/><path d="M29 26l9 6-9 6z" fill="#fff" stroke-width="1.5"/>'),
    "office": ("#5aa9ff", "#1f6fd1", '<path d="M24 17h11l7 7v20a3 3 0 0 1-3 3H25a3 3 0 0 1-3-3V19a2 2 0 0 1 2-2z"/><path d="M35 17v7h7M28 32h8M28 38h8"/>'),
    "recorder": ("#ff8a7a", "#d8402f", '<circle cx="32" cy="32" r="13.5"/>' + dot(32, 32, 6)),
    "bell": ("#a98bff", "#5b34cf", bell),
    "battery": ("#ff9a7a", "#dc3f4a", '<rect x="16" y="24" width="28" height="16" rx="4.5"/><path d="M48 30v4"/><rect x="20" y="28" width="5" height="8" rx="1.5" fill="#fff" stroke="none"/>'),
    # A program without an icon of its own: a plain window
    "program": ("#a9b4c6", "#66738a", '<rect x="16.5" y="19" width="31" height="26" rx="4.5"/><path d="M16.5 27h31" stroke-width="2.4"/>' + dot(21.8, 23.1, 1.3) + dot(26, 23.1, 1.3)),
    # Classic programs: .exe a window ready to start, .msi a box to unpack, .bat a page of commands
    "exe": ("#6f9dff", "#3a53d6", '<rect x="15.5" y="18" width="33" height="28" rx="5"/><path d="M15.5 26h33" stroke-width="2.4"/>' + dot(20.9, 22.1, 1.3) + dot(25.1, 22.1, 1.3) + '<path d="M29.2 31.2v9.6l8-4.8z" fill="#fff" stroke-width="1.8"/>'),
    "msi": ("#55d0c4", "#168a92", '<path d="M18.5 31v11.5a3.5 3.5 0 0 0 3.5 3.5h20a3.5 3.5 0 0 0 3.5-3.5V31z"/><path d="M18.5 31l-3-5.5M45.5 31l3-5.5"/><path d="M32 16.5v20M26.6 31.4l5.4 5.4 5.4-5.4"/>'),
    "bat": ("#8a94a8", "#465066", '<path d="M24 16h11.5l8 8v21a3 3 0 0 1-3 3H24a3 3 0 0 1-3-3V19a3 3 0 0 1 3-3z"/><path d="M35.5 16v8h8"/><path d="M26 31l4 4-4 4M33 40h5.5" stroke-width="2.5"/>'),
    "scanner": ("#90a4ae", "#546e7a", '<rect x="17" y="30" width="30" height="12" rx="3"/><path d="M20 30l4-8h20"/><path d="M23 36h12" stroke-width="3"/>'),
}
names = {
    "files": ["apps/org.kde.dolphin", "apps/system-file-manager", "apps/file-manager"],
    "settings": ["apps/fennek-settings", "apps/preferences-system", "apps/systemsettings"],
    "firewall": ["apps/fennek-firewall"], "quarantine": ["apps/fennek-quarantine"],
    "run": ["apps/fennek-run"],
    "taskmanager": ["apps/fennek-taskmanager", "apps/org.kde.plasma-systemmonitor", "apps/utilities-system-monitor", "apps/ksysguard"],
    "terminal": ["apps/org.kde.konsole", "apps/utilities-terminal", "apps/konsole"],
    "store": ["apps/plasmadiscover", "apps/org.kde.discover", "apps/system-software-install"],
    "notepad": ["apps/org.kde.kwrite", "apps/kwrite", "apps/accessories-text-editor", "apps/org.kde.kate"],
    "calculator": ["apps/org.kde.kcalc", "apps/accessories-calculator", "apps/kcalc"],
    "photos": ["apps/org.kde.gwenview", "apps/gwenview", "apps/image-viewer"],
    "screenshot": ["apps/org.kde.spectacle", "apps/spectacle", "apps/applets-screenshooter"],
    "trash": ["places/user-trash", "places/trash-empty"], "trashfull": ["places/user-trash-full", "places/trash-full"],
    "drive": ["devices/drive-harddisk", "devices/drive-harddisk-root"],
    "disc": ["devices/" + n for n in ("drive-optical", "media-optical", "media-optical-data", "media-optical-audio", "media-optical-video",
             "media-optical-mixed-cd", "media-optical-recordable", "media-optical-dvd", "media-optical-dvd-video", "media-optical-blu-ray",
             "application-vnd.efi.iso", "application-vnd.efi.img", "application-x-cd-image", "application-x-raw-disk-image")],   # an opened disc image shows its file's icon
    "usbstick": ["devices/" + n for n in ("drive-removable-media", "drive-removable-media-usb", "drive-removable-media-usb-pendrive")],
    "card": ["devices/" + n for n in ("media-flash", "media-flash-sd-mmc", "media-flash-memory-stick", "media-flash-smart-media")],
    "encrypted": ["devices/drive-harddisk-encrypted"],
    "camera": ["apps/fennek-get-camera", "devices/camera-web"],
    "games": ["apps/fennek-get-games"], "steam": ["apps/fennek-get-steam"], "mail": ["apps/fennek-get-mail"], "mpv": ["apps/fennek-get-mpv"],
    "office": ["apps/fennek-get-office"], "recorder": ["apps/fennek-get-recorder"],
    "bell": ["apps/preferences-desktop-notification", "apps/preferences-desktop-notification-bell"],
    "battery": ["apps/fennek-battery-low"],   # notifications show it instead of the taskbar's line icon
    "pc": ["devices/computer", "places/computer"],
    "archives": ["apps/org.kde.ark", "apps/ark", "apps/utilities-file-archiver"],
    "storage": ["apps/org.kde.filelight", "apps/filelight"],
    "phone": ["apps/org.kde.kdeconnect.app", "apps/kdeconnect", "apps/kdeconnect-app"],
    "sharing": ["apps/org.kde.krfb", "apps/krfb", "apps/preferences-desktop-remote-desktop"],
    "pdf": ["apps/org.kde.okular", "apps/okular"],
    "media": ["apps/org.kde.haruna", "apps/haruna", "apps/multimedia-video-player"],
    "music": ["apps/org.kde.elisa", "apps/elisa"],
    "paint": ["apps/org.kde.kolourpaint", "apps/kolourpaint"],
    "search": ["apps/fennek-search"],
    "apphistory": ["apps/fennek-apphistory"],
    "scanner": ["apps/org.kde.skanpage", "apps/skanpage"],
    "program": ["apps/application-x-executable"],
    "exe": ["apps/" + n for n in ("application-x-ms-dos-executable", "application-vnd.microsoft.portable-executable", "application-x-msdownload")],
    "msi": ["apps/application-x-msi"], "bat": ["apps/application-x-bat"],
}
for k, ns in names.items():
    s = app(*glyphs[k])
    for n in ns:
        open(f"{base}/{n}.svg", "w", newline="\n").write(s)
# Drives with a usage bar for This PC (fennek-drive-used-0 ... -100): amber from 75 % full, red from 90 %.
for pct in range(0, 101, 10):
    # Thick bar on a bright track: amber from 75 % full, red from 90 % (time to free space), white below.
    fill = "#ff5a5a" if pct >= 90 else "#ffc247" if pct >= 75 else "#fff"
    track = '<rect x="14" y="39" width="36" height="8" rx="4" fill="#fff" fill-opacity=".38" stroke="none"/>'
    bar = track + (f'<rect x="14" y="39" width="{max(8, 36 * pct / 100):.1f}" height="8" rx="4" fill="{fill}" stroke="none"/>' if pct else "")
    glyph = '<rect x="17" y="17" width="30" height="15" rx="4"/><circle cx="40" cy="24.5" r="1.8" fill="#fff" stroke="none"/>' + bar
    open(f"{base}/devices/fennek-drive-used-{pct}.svg", "w", newline="\n").write(app("#9aa3b0", "#5d6674", glyph))

# This PC's main folders, in the app-tile style (each its own colour and symbol).
special = {
    "desktop":   ("#46c6d3", "#1d8a9c", '<rect x="18" y="20" width="28" height="18" rx="3"/><path d="M27 45h10M32 38v7"/>'),
    "documents": ("#5aa0ff", "#2f6fe0", '<path d="M24 16h11l7 7v22a3 3 0 0 1-3 3H24a3 3 0 0 1-3-3V19a3 3 0 0 1 3-3z"/><path d="M35 16v7h7M27 32h10M27 38h7"/>'),
    "downloads": ("#4fd08a", "#1e9c58", '<path d="M32 17v20M24 30l8 8 8-8M20 46h24"/>'),
    "music":     ("#ff7eae", "#df4483", '<path d="M29 42V22l13-3v18"/><circle cx="25.5" cy="42" r="3.5"/><circle cx="38.5" cy="37" r="3.5"/>'),
    "pictures":  ("#ad8cfb", "#6c45e3", '<rect x="17" y="20" width="30" height="24" rx="4"/><circle cx="26" cy="28" r="3"/><path d="M19 41l9-8 6 5 4-3 8 6"/>'),
    "videos":    ("#ff8f6a", "#e3523c", '<rect x="16" y="21" width="32" height="22" rx="4"/><path d="M29 27l8 5-8 5z" fill="#fff"/>'),
    "public":    ("#ffc35a", "#e8901e", '<circle cx="26" cy="26" r="5"/><path d="M16.5 44c0-5.5 4-9 9.5-9s9.5 3.5 9.5 9"/><path d="M37 21.5a5 5 0 0 1 0 9M40.5 35.5c4.3 1 7 4.2 7 8.5"/>'),
    "templates": ("#a9b4c4", "#68748a", '<rect x="25" y="17" width="20" height="23" rx="3"/><path d="M39 40v4a3 3 0 0 1-3 3H22a3 3 0 0 1-3-3V27a3 3 0 0 1 3-3h3"/><path d="M31 25h8M31 31h8" stroke-width="3"/>'),
}
for k, (top, bot, g) in special.items():
    open(f"{base}/places/fennek-folder-{k}.svg", "w", newline="\n").write(app(top, bot, g))
for n in ("fennek-firewall", "fennek-quarantine", "fennek-settings", "fennek-apphistory"):
    open(f"{hicolor}/{n}.svg", "w", newline="\n").write(open(f"{base}/apps/{n}.svg").read())

DEFS = ('<defs><linearGradient id="b" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#f2b43a"/><stop offset="1" stop-color="#df9a1e"/></linearGradient>'
        '<linearGradient id="f" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ffd76e"/><stop offset="1" stop-color="#ffc23d"/></linearGradient>'
        '<filter id="sh" x="-10%" y="-10%" width="120%" height="130%"><feDropShadow dx="0" dy="1" stdDeviation="1" flood-opacity=".22"/></filter></defs>')
BACK = '<path d="M6 15a4 4 0 0 1 4-4h12.5l5 5H54a4 4 0 0 1 4 4v29a4 4 0 0 1-4 4H10a4 4 0 0 1-4-4z" fill="url(#b)"/>'
FRONT = ('<path d="M6 23a4 4 0 0 1 4-4h44a4 4 0 0 1 4 4v26a4 4 0 0 1-4 4H10a4 4 0 0 1-4-4z" fill="url(#f)" filter="url(#sh)"/>'
         '<path d="M10 20h44" stroke="#fff" stroke-opacity=".55" stroke-width="1.2"/>')
OPEN = '<path d="M12 23a4 4 0 0 1 3.8-3h42a2.4 2.4 0 0 1 2.3 3l-5 27a4 4 0 0 1-4 3H9.8A2.4 2.4 0 0 1 7.5 50z" fill="url(#f)" filter="url(#sh)"/>'
fn = {"documents": ["folder-documents"], "download": ["folder-download", "folder-downloads"],
      "pictures": ["folder-pictures", "folder-image", "folder-images"], "music": ["folder-music", "folder-sound"],
      "videos": ["folder-videos", "folder-video"], "desktop": ["folder-desktop", "user-desktop"],
      "home": ["user-home", "folder-home"], "public": ["folder-publicshare", "folder-public"], "templates": ["folder-templates"]}
# Home, in Files and in Settings: a house in the Fennek violet, with an arched door.
HOME = ("#b39bff", "#6d3fe0", '<path d="M17.5 31.5L32 19.5l14.5 12"/><path d="M22 28v15.5h20V28"/><path d="M28.5 43.5v-5.5a3.5 3.5 0 0 1 7 0v5.5"/>')
svg = lambda b: f'<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64">{DEFS}{b}</svg>\n'
for n in ("folder", "inode-directory"):
    open(f"{base}/places/{n}.svg", "w", newline="\n").write(svg(BACK + FRONT))
open(f"{base}/places/folder-open.svg", "w", newline="\n").write(svg(BACK + OPEN))
# Folder colours to pick with "Change icon": the same folder, other paint (back top/bottom, front top/bottom).
for n, (b1, b2, f1, f2) in {"red": ("#e0564f", "#b93a35", "#ff8f86", "#f0655c"), "orange": ("#ee8a35", "#cf6a18", "#ffb778", "#fb9440"),
                            "yellow": ("#f2b43a", "#df9a1e", "#ffd76e", "#ffc23d"), "green": ("#3fae6a", "#278a4e", "#82dba0", "#52c27c"),
                            "cyan": ("#2fa8b8", "#1d8494", "#7fdde6", "#45bfcd"), "blue": ("#3f86e0", "#2766ba", "#8cc0ff", "#5a9ff2"),
                            "violet": ("#7d58d8", "#5f3cb6", "#b9a0ff", "#9272ee"), "magenta": ("#d35494", "#ad3873", "#ff9fca", "#ee70ab"),
                            "brown": ("#936a4b", "#735036", "#c9a07e", "#ad8060"), "grey": ("#7d8796", "#626b79", "#b9c1cd", "#98a2b1"),
                            "black": ("#3a404b", "#272c35", "#6a7280", "#4d545f"), "white": ("#c3cad4", "#a9b1bd", "#f4f6f9", "#dfe4ea")}.items():
    c = svg(BACK + FRONT).replace("#f2b43a", b1).replace("#df9a1e", b2).replace("#ffd76e", f1).replace("#ffc23d", f2)
    open(f"{base}/places/folder-{n}.svg", "w", newline="\n").write(c)
# The main folders look the same everywhere (sidebar, file dialogs, the home folder) as on This PC.
same = {"documents": "documents", "download": "downloads", "pictures": "pictures", "music": "music", "videos": "videos",
        "desktop": "desktop", "public": "public", "templates": "templates"}
for k, ns in fn.items():
    for n in ns:
        icon = (open(f"{base}/places/fennek-folder-{same[k]}.svg").read() if k in same
                # Home: the violet house, the same as Settings' Home.
                else app(*HOME))
        open(f"{base}/places/{n}.svg", "w", newline="\n").write(icon)
print("ok")

# Settings home categories (own names, so system-wide icons like the tray's Wi-Fi stay untouched).
settings = {
    "system": ("#5aa9f8", "#1f6fd6", '<rect x="17" y="20" width="30" height="19" rx="3"/><path d="M27 45h10M32 39v6"/>'),
    "devices": ("#9aa3b0", "#5d6674", '<rect x="18" y="20" width="16" height="24" rx="3"/><path d="M38 26h8v18h-8z"/>'),
    "network": ("#4fc3f7", "#1e88e5", '<path d="M19 29a19 19 0 0 1 26 0M23.5 34a12.5 12.5 0 0 1 17 0M28 39a6 6 0 0 1 8 0"/><circle cx="32" cy="43.5" r="1.6" fill="#fff" stroke="none"/>'),
    "appearance": ("#ff8fb1", "#e04883", '<path d="M32 18a14 14 0 1 0 0 28c2 0 3-1.5 3-3s-1-2.2-1-3.6c0-1.6 1.3-2.4 3-2.4h3a6 6 0 0 0 6-6c0-7.4-6.3-13-14-13z"/><circle cx="25" cy="30" r="1.6" fill="#fff" stroke="none"/><circle cx="31" cy="25" r="1.6" fill="#fff" stroke="none"/><circle cx="38" cy="27" r="1.6" fill="#fff" stroke="none"/>'),
    "apps": ("#b38af7", "#7543d6", '<rect x="19" y="19" width="10" height="10" rx="2.5"/><rect x="35" y="19" width="10" height="10" rx="2.5"/><rect x="19" y="35" width="10" height="10" rx="2.5"/><rect x="35" y="35" width="10" height="10" rx="2.5"/>'),
    "accounts": ("#ffb84d", "#f08a16", '<circle cx="32" cy="27" r="6"/><path d="M21 45c1.5-6 6-9 11-9s9.5 3 11 9"/>'),
    "time": ("#4ad07f", "#15985a", '<circle cx="32" cy="32" r="13"/><path d="M32 24v8l5 4"/>'),
    "accessibility": ("#5aa9f8", "#1f6fd6", '<circle cx="32" cy="20" r="2.5" fill="#fff" stroke="none"/><path d="M21 26l11 2 11-2M32 28v8l-5 9M32 36l5 9"/>'),
    "privacy": ("#a77bf3", "#6a35c9", '<path d="M32 17l12 4.5v9c0 8-5.2 13.6-12 16.5-6.8-2.9-12-8.5-12-16.5v-9z"/><path d="M27 32l4 4 7-8"/>'),
    "update": ("#5cc8ff", "#1f78e0", '<path d="M44.6 27.5A13.5 13.5 0 1 0 45 36"/><path d="M45.5 19.5v8.2h-8.2"/><path d="M32 25.5v11.5M27.2 32.6l4.8 4.8 4.8-4.8"/>'),
    "home": HOME,
}
for k, g in settings.items():
    s = app(*g)
    for d in (f"{base}/apps", hicolor):
        open(f"{d}/fennek-settings-{k}.svg", "w", newline="\n").write(s)
print("settings icons ok")

# Settings: one icon per setting (fennek-set-NAME), same tile style, each its own colour and symbol.
setting_icons = {
    "support": ("#ff8fb1", "#e0457f", '<path d="M32 44s-12-7.2-12-15.3A6.7 6.7 0 0 1 32 25a6.7 6.7 0 0 1 12 3.7C44 36.8 32 44 32 44z"/>'),
    "display": ("#5aa9f8", "#1f6fd6", '<rect x="17" y="20" width="30" height="19" rx="3"/><path d="M27 45h10M32 39v6"/>'),
    "nightlight": ("#7c8cf8", "#4251d6", '<path d="M38 20a12 12 0 1 0 6 18 10 10 0 0 1-6-18z"/>'),
    "sound": ("#46c6d3", "#1d8a9c", '<path d="M20 28h6l8-7v22l-8-7h-6z"/><path d="M39 26a8 8 0 0 1 0 12M43 22a14 14 0 0 1 0 20"/>'),
    "notifications": ("#a98bff", "#5b34cf", bell),
    "multitasking": ("#5aa9f8", "#1f6fd6", '<rect x="17" y="20" width="20" height="15" rx="2.5"/><rect x="27" y="29" width="20" height="15" rx="2.5"/>'),
    "desktops": ("#b38af7", "#7543d6", '<rect x="18" y="19" width="12" height="11" rx="2"/><rect x="34" y="19" width="12" height="11" rx="2"/><rect x="18" y="34" width="12" height="11" rx="2"/><rect x="34" y="34" width="12" height="11" rx="2"/>'),
    "switcher": ("#7c8cf8", "#4251d6", '<rect x="22" y="24" width="20" height="16" rx="2.5"/><path d="M18 36V22a2 2 0 0 1 2-2h18M46 28v14a2 2 0 0 1-2 2H26"/>'),
    "edges": ("#46c6d3", "#1d8a9c", '<path d="M19 27v-6a2 2 0 0 1 2-2h6M45 37v6a2 2 0 0 1-2 2h-6"/><rect x="25" y="25" width="14" height="14" rx="2.5"/>'),
    "power": ("#4ad07f", "#15985a", '<path d="M32 18v12M24 23a12 12 0 1 0 16 0"/>'),
    "storage": ("#9aa3b0", "#5d6674", '<rect x="17" y="24" width="30" height="16" rx="4"/><circle cx="40" cy="32" r="1.8" fill="#fff" stroke="none"/><path d="M22 32h10"/>'),
    "removable": ("#ffb84d", "#f08a16", '<rect x="25" y="25" width="14" height="20" rx="2.5"/><path d="M28 25v-6h8v6M30 21h1M33 21h1"/>'),
    "about": ("#5aa9f8", "#1f6fd6", '<circle cx="32" cy="32" r="13"/><path d="M32 30v9"/><circle cx="32" cy="25" r="1.6" fill="#fff" stroke="none"/>'),
    "bluetooth": ("#5aa9f8", "#1f6fd6", '<path d="M25 25l14 13-7 6V20l7 6-14 13"/>'),
    "printer": ("#9aa3b0", "#5d6674", '<path d="M24 26v-7h16v7"/><rect x="18" y="26" width="28" height="12" rx="3"/><path d="M24 34h16v10H24z"/>'),
    "mouse": ("#9aa3b0", "#5d6674", '<rect x="24" y="17" width="16" height="30" rx="8"/><path d="M32 17v9"/>'),
    "touchpad": ("#9aa3b0", "#5d6674", '<rect x="17" y="20" width="30" height="24" rx="4"/><path d="M17 38h30M32 38v6"/>'),
    "keyboard": ("#9aa3b0", "#5d6674", '<rect x="15" y="23" width="34" height="19" rx="3"/><path d="M20 29h2M26 29h2M32 29h2M38 29h2M44 29h0M20 34h2M44 34h0M26 37h12"/>'),
    "gamepad": ("#7c8cf8", "#4251d6", '<path d="M22 24h20a7 7 0 0 1 6.6 9.3l-2.6 8a4 4 0 0 1-6.7 1.4L36 39H28l-3.3 3.7a4 4 0 0 1-6.7-1.4l-2.6-8A7 7 0 0 1 22 24z"/><path d="M24 30v6M21 33h6"/><circle cx="40" cy="31" r="1.5" fill="#fff" stroke="none"/><circle cx="43" cy="35" r="1.5" fill="#fff" stroke="none"/>'),
    "tablet": ("#ff8fb1", "#e04883", '<path d="M40 18l6 6-18 18-8 2 2-8z"/><path d="M36 22l6 6"/>'),
    "touchscreen": ("#46c6d3", "#1d8a9c", '<rect x="20" y="16" width="24" height="32" rx="4"/><circle cx="32" cy="32" r="4"/>'),
    "thunderbolt": ("#ffd45c", "#e8a512", '<path d="M35 16L22 35h9l-2 13 13-19h-9z"/>'),
    "wifi": ("#5aa9f8", "#1f6fd6", '<path d="M19 29a19 19 0 0 1 26 0M23.5 34a12.5 12.5 0 0 1 17 0M28 39a6 6 0 0 1 8 0"/><circle cx="32" cy="43.5" r="1.6" fill="#fff" stroke="none"/>'),
    "proxy": ("#46c6d3", "#1d8a9c", '<circle cx="32" cy="32" r="13"/><path d="M19 32h26M32 19c4 4 5 9 5 13s-1 9-5 13c-4-4-5-9-5-13s1-9 5-13z"/>'),
    "phone": ("#4ad07f", "#15985a", '<rect x="24" y="16" width="16" height="32" rx="4"/><path d="M30 43h4"/>'),
    "background": ("#ff8fb1", "#e04883", '<rect x="17" y="20" width="30" height="24" rx="4"/><circle cx="26" cy="28" r="3"/><path d="M19 41l9-8 6 5 4-3 8 6"/>'),
    "themes": ("#b38af7", "#7543d6", '<circle cx="32" cy="32" r="13"/><path d="M32 19a13 13 0 0 1 0 26z" fill="#fff"/>'),
    "colors": ("#ff8fb1", "#e04883", '<path d="M32 18a14 14 0 1 0 0 28c2 0 3-1.5 3-3s-1-2.2-1-3.6c0-1.6 1.3-2.4 3-2.4h3a6 6 0 0 0 6-6c0-7.4-6.3-13-14-13z"/><circle cx="25" cy="30" r="1.6" fill="#fff" stroke="none"/><circle cx="31" cy="25" r="1.6" fill="#fff" stroke="none"/><circle cx="38" cy="27" r="1.6" fill="#fff" stroke="none"/>'),
    "fonts": ("#ffb84d", "#f08a16", '<path d="M19 44l9-24 9 24M22.5 36h11M38 44V33a5 5 0 0 1 9 0v11M38 38h9"/>'),
    "icons": ("#5aa9f8", "#1f6fd6", '<rect x="19" y="19" width="10" height="10" rx="3"/><circle cx="40" cy="24" r="5"/><path d="M19 45l5-9 5 9z"/><rect x="35" y="35" width="10" height="10" rx="5"/>'),
    "appstyle": ("#7c8cf8", "#4251d6", '<rect x="17" y="20" width="30" height="24" rx="3"/><path d="M17 27h30M21 23.5h0M25 23.5h0M23 34h10M23 39h6"/>'),
    "windowframes": ("#5aa9f8", "#1f6fd6", '<rect x="17" y="20" width="30" height="24" rx="3"/><path d="M17 27h30M37 23.5h1M41 23.5h1"/>'),
    "effects": ("#b38af7", "#7543d6", '<path d="M32 17l3 8 8 3-8 3-3 8-3-8-8-3 8-3z"/><path d="M43 37l1.5 4 4 1.5-4 1.5-1.5 4-1.5-4-4-1.5 4-1.5z"/>'),
    "animation": ("#46c6d3", "#1d8a9c", '<path d="M18 40c6 0 6-16 14-16s8 16 14 16"/><circle cx="32" cy="24" r="2" fill="#fff" stroke="none"/>'),
    "splash": ("#ffb84d", "#f08a16", '<circle cx="32" cy="32" r="13" stroke-opacity=".4"/><path d="M32 19a13 13 0 0 1 13 13"/>' + dot(32, 32, 4)),
    "lockscreen": ("#7c8cf8", "#4251d6", '<rect x="21" y="29" width="22" height="16" rx="3"/><path d="M26 29v-4a6 6 0 0 1 12 0v4"/><path d="M32 35v4"/>'),
    "signin": ("#b38af7", "#7543d6", '<circle cx="32" cy="32" r="14.5"/><circle cx="32" cy="28" r="4.6"/><path d="M23.4 43c1.3-4.6 4.6-6.7 8.6-6.7s7.3 2.1 8.6 6.7"/>'),
    "pointer": ("#9aa3b0", "#5d6674", '<path d="M24 17v26l7-6 5 10 4-2-5-10h9z"/>'),
    "defaultapps": ("#ffd45c", "#e8a512", '<path d="M32 17l4.4 9 9.6 1.4-7 6.8 1.7 9.6L32 39.3l-8.7 4.5 1.7-9.6-7-6.8 9.6-1.4z"/>'),
    "filetypes": ("#5aa9f8", "#1f6fd6", '<path d="M24 16h11l7 7v22a3 3 0 0 1-3 3H24a3 3 0 0 1-3-3V19a3 3 0 0 1 3-3z"/><path d="M35 16v7h7M26 36l4 4 8-8"/>'),
    "startup": ("#4ad07f", "#15985a", '<circle cx="32" cy="32" r="13"/><path d="M29 26l9 6-9 6z" fill="#fff"/>'),
    "bringfiles": ("#4ad07f", "#15985a", '<path d="M17 24a3 3 0 0 1 3-3h7l4 4h13a3 3 0 0 1 3 3v14a3 3 0 0 1-3 3H20a3 3 0 0 1-3-3z"/><path d="M32 29v10M27.5 35l4.5 4.5 4.5-4.5"/>'),
    "windowrules": ("#9aa3b0", "#5d6674", '<rect x="17" y="20" width="30" height="24" rx="3"/><path d="M17 27h30M23 33h18M23 38h12"/>'),
    "spellcheck": ("#4ad07f", "#15985a", '<path d="M18 36l6-16 6 16M20 31h8"/><path d="M33 38l5 5 9-12"/>'),
    "search": ("#46c6d3", "#1d8a9c", '<circle cx="29" cy="29" r="9"/><path d="M36 36l9 9"/>'),
    "users": ("#ffb84d", "#f08a16", '<circle cx="27" cy="26" r="5"/><path d="M18 43c1.2-5 4.6-7.5 9-7.5s7.8 2.5 9 7.5"/><circle cx="39" cy="24" r="4"/><path d="M38 33c4 0 7 2 8 6"/>'),
    "online": ("#5aa9f8", "#1f6fd6", '<path d="M24 41h17a8 8 0 0 0 1-16 11 11 0 0 0-21 3 7 7 0 0 0 3 13z"/>'),
    "passwords": ("#ffd45c", "#e8a512", '<circle cx="25" cy="32" r="7"/><path d="M32 32h15M42 32v6M46 32v4"/>'),
    "clock": ("#4ad07f", "#15985a", '<circle cx="32" cy="32" r="13"/><path d="M32 24v8l5 4"/>'),
    "region": ("#46c6d3", "#1d8a9c", '<circle cx="32" cy="32" r="13"/><path d="M19 32h26M32 19c4 4 5 9 5 13s-1 9-5 13c-4-4-5-9-5-13s1-9 5-13z"/>'),
    "access": ("#5aa9f8", "#1f6fd6", '<circle cx="32" cy="20" r="2.5" fill="#fff" stroke="none"/><path d="M21 26l11 2 11-2M32 28v8l-5 9M32 36l5 9"/>'),
    "shortcuts": ("#9aa3b0", "#5d6674", '<rect x="15.5" y="24" width="15.5" height="15.5" rx="4"/><rect x="33.5" y="24" width="15.5" height="15.5" rx="4"/><path d="M23.2 35.2v-6.4M20.4 31.2l2.8-2.7 2.8 2.7M38.5 31.8h5.5" stroke-width="2.4"/>'),
    "activities": ("#b38af7", "#7543d6", '<circle cx="24" cy="24" r="5"/><circle cx="40" cy="24" r="5"/><circle cx="24" cy="40" r="5"/><circle cx="40" cy="40" r="5"/>'),
    "firewall": ("#ff8a80", "#e04848", '<path d="M17 22h30v20H17zM17 29h30M17 36h30M27 22v7M37 29v7M27 36v6"/>'),
    "quarantine": ("#b38af7", "#7543d6", '<path d="M32 17l12 4.5v9c0 8-5.2 13.6-12 16.5-6.8-2.9-12-8.5-12-16.5v-9z"/><path d="M27 29l10 10M37 29L27 39"/>'),
    "permissions": ("#7c8cf8", "#4251d6", '<rect x="21" y="29" width="22" height="16" rx="3"/><path d="M26 29v-4a6 6 0 0 1 11.5-2.5"/>'),
    "recent": ("#46c6d3", "#1d8a9c", '<path d="M20 32a12 12 0 1 0 4-9"/><path d="M19 20v6h6M32 25v7l5 3"/>'),
    "signout": ("#ff8a80", "#e04848", '<path d="M30 20h-8a3 3 0 0 0-3 3v18a3 3 0 0 0 3 3h8"/><path d="M28 32h18M40 26l6 6-6 6"/>'),
    "privacypolicy": ("#b38af7", "#7543d6", '<path d="M24 16h11l7 7v22a3 3 0 0 1-3 3H24a3 3 0 0 1-3-3V19a3 3 0 0 1 3-3z"/><path d="M35 16v7h7M26 32h12M26 37h12M26 42h7"/>'),
    "updates": ("#5cc8ff", "#1f78e0", '<path d="M44.6 27.5A13.5 13.5 0 1 0 45 36"/><path d="M45.5 19.5v8.2h-8.2"/><path d="M32 25.5v11.5M27.2 32.6l4.8 4.8 4.8-4.8"/>'),
    "storeupdates": ("#b38af7", "#7543d6", '<path d="M22 26h20l-2 18H24z"/><path d="M27 26a5 5 0 0 1 10 0M32 32v7M29 36l3 3 3-3"/>'),
    "goback": ("#ffb84d", "#f08a16", '<path d="M24 26h13a8 8 0 0 1 0 16h-9"/><path d="M29 20l-6 6 6 6"/>'),
    "backup": ("#4ad07f", "#15985a", '<rect x="17" y="30" width="30" height="14" rx="4"/><path d="M32 16v12M27 23l5 5 5-5M23 37h6"/>'),
    "restore": ("#ff8fb1", "#e04883", '<rect x="17" y="34" width="30" height="10" rx="3"/><path d="M24 30V18h16v12M28 24h8"/>'),
    "apphistory": ("#ffb84d", "#f08a16", '<path d="M18 44V22M18 44h28M24 38v-8M31 38V26M38 38v-5"/>'),
}
for k, (top, bot, g) in setting_icons.items():
    s = app(top, bot, g)
    for d in (f"{base}/apps", hicolor):
        open(f"{d}/fennek-set-{k}.svg", "w", newline="\n").write(s)
print("setting icons ok")

# Messages (notifications and questions): the outline tells the kind, a triangle warns, a circle informs.
ROUND = "M32 5a27 27 0 1 0 0 54a27 27 0 1 0 0-54z"
WARN = "M26.5 9.5a6.4 6.4 0 0 1 11 0L58.3 46.5A6.4 6.4 0 0 1 52.7 56H11.3A6.4 6.4 0 0 1 5.7 46.5z"
for n, shape, top, bot, g in (
        ("dialog-information", ROUND, "#6db8ff", "#2467dd", '<path d="M32 30v14" stroke-width="4"/>' + dot(32, 21, 2.8)),
        ("dialog-question", ROUND, "#a98bff", "#5b34cf", '<path d="M25.5 25.5a6.6 6.6 0 1 1 9.6 5.9c-2 1-3.1 2.3-3.1 4.6" stroke-width="3.8"/>' + dot(32, 44, 2.6)),
        ("dialog-error", ROUND, "#ff8d86", "#d4323f", '<path d="M24 24l16 16M40 24L24 40" stroke-width="4"/>'),
        ("dialog-warning", WARN, "#ffcf57", "#ee8f14", '<path d="M32 24v13" stroke-width="4"/>' + dot(32, 46, 2.7))):
    open(f"{base}/apps/{n}.svg", "w", newline="\n").write(app(top, bot, g, shape))
open(f"{base}/apps/system-software-update.svg", "w", newline="\n").write(app(*setting_icons["updates"]))
print("message icons ok")
