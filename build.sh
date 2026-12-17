#!/usr/bin/env bash
set -euo pipefail
files=${1:?usage: build.sh SYSTEM_FILES_DIR}   # the shipped tree, used as the list for permission fixes

arch=$(uname -m)   # x86_64 (PCs) or aarch64 (ARM laptops, Macs via a VM; native Macs later)
# Downloads during this build only: fastest mirror, parallel, and give up on a mirror slower than 100 KB/s
# (a stalled mirror once ate a whole build). Restored at the end.
cp /etc/dnf/dnf.conf /tmp/dnf.conf.orig
printf '\n# Fennek image build (temporary)\nfastestmirror=True\nmax_parallel_downloads=10\nminrate=100k\ntimeout=60\n' \
    >> /etc/dnf/dnf.conf
# The base's SELinux policy stays: 44.12 (2026-11-24) labels a new account's folder under /var/home default_t, so creating
# an account is refused. ponytail: lift this when a newer policy passes the home-folder check in test.sh.
echo 'excludepkgs=selinux-policy*' >> /etc/dnf/dnf.conf
# Every build starts from Fedora's latest packages, even when the base image is a day or two behind: security fixes
# arrive the night they're out, and the source packages patched below match what's installed. (The tools installed
# later would drag these upgrades in anyway, over edits already made.) The kernel and its modules stay the base's, they
# belong together. An upgrade can overwrite files we ship, so ours go back on top.
dnf -y upgrade --exclude='kernel*' --exclude='*nvidia*' --exclude='kmod-*' --exclude='akmod*'
cp -a --no-preserve=ownership "$files"/. /
# OpenSnitch (per-app firewall engine) isn't in Fedora repos: pinned upstream RPM per architecture, checksummed.
OSN_VER=1.8.0
declare -A OSN_SHA256=([x86_64]=e06e9119daf764e56455b61c319e496274c0274bb53bb94a0ff1ab72967fea7d
                       [aarch64]=3a8896a0697a4c6cfae522b6be0713d293118f03cc63c4c61cef41ea7db606e9)
OSN_RPM=/tmp/opensnitch.rpm
curl -fsSL -o "$OSN_RPM" \
    "https://github.com/evilsocket/opensnitch/releases/download/v${OSN_VER}/opensnitch-${OSN_VER}-1.${arch}.rpm"
echo "${OSN_SHA256[$arch]}  ${OSN_RPM}" | sha256sum -c -
extra=(libnetfilter_queue)
if [ "$arch" = x86_64 ]; then
    # umu-launcher (Proton outside Steam) isn't in Fedora repos; pinned upstream RPM, checksum-verified.
    UMU_VER=1.4.4
    UMU_SHA256=f38dfe05c109a0ebeaecacad2ebe2e60fddc1fb2e50f7755023553ad256f8b32
    UMU_RPM=/tmp/umu-launcher.rpm
    curl -fsSL -o "$UMU_RPM" \
        "https://github.com/Open-Wine-Components/umu-launcher/releases/download/${UMU_VER}/umu-launcher-${UMU_VER}.fc44.x86_64.rpm"
    echo "${UMU_SHA256}  ${UMU_RPM}" | sha256sum -c -
    extra+=("$UMU_RPM")
else
    # ARM64: x86-64 programs run through FEX (an x86-64 emulator for ARM Linux); muvm runs them in a small VM
    # where the host's memory page size differs (Apple Silicon). .exe support on ARM comes with Proton on FEX.
    extra+=(fex-emu muvm)
fi

# Firefox as a regular app: the base leaves the browser out, but a fresh install needs one from the first
# minute, and the system privacy policy in /etc/firefox applies to it.
dnf -y install \
    firefox \
    rsms-inter-fonts cascadia-mono-fonts \
    flatpak-kcm \
    zsh zsh-autosuggestions zsh-syntax-highlighting \
    snapper \
    clamav clamav-freshclam inotify-tools \
    rsync wl-clipboard dbus-tools util-linux-script wsdd fuse-libs \
    "${extra[@]}"
# Thumbnails in Files like the classic Explorer: videos (a frame from the film), PDFs, photos from cameras (RAW),
# besides pictures. Big files too (a film is GBs; only a few frames are read).
dnf -y install ffmpegthumbs kdegraphics-thumbnailers
# Battery: videos decoded by the graphics chip, not the processor. The base has the driver for newer Intel chips only;
# these add AMD and NVIDIA's open driver (mesa) and the older Intel chips (up to about 2016) that many classic laptops have.
dnf -y install mesa-va-drivers
[ "$(uname -m)" = x86_64 ] && dnf -y install intel-vaapi-driver
kwriteconfig6 --file /etc/xdg/kdeglobals --group PreviewSettings --key MaximumSize 4294967296
# On a network share each file is copied whole for its picture: phone and camera photos, not a folder of RAW files.
kwriteconfig6 --file /etc/xdg/kdeglobals --group PreviewSettings --key MaximumRemoteSize 26214400
# Printers page in Settings + print queue in the tray (KDE's printer manager; renamed in newer Plasma).
dnf -y install plasma-print-manager || dnf -y install print-manager
# Games: MangoHud, the in-game overlay (FPS, frame times, GPU/CPU load and temperatures), for every game incl. the
# classic programs run through Proton (MANGOHUD=1, or Shift+F12 to show/hide in a game that has it on).
dnf -y install mangohud
# NVIDIA edition: NVIDIA's own control panel (GPU info, clocks, temperatures, power mode) in Start.
if [ "${FENNEK_EDITION:-}" = nvidia ]; then
    rpm -q nvidia-settings >/dev/null || dnf -y install nvidia-settings
    d=$(ls /usr/share/applications/*nvidia-settings*.desktop 2>/dev/null | head -1)
    [ -n "$d" ] || { echo "nvidia-settings has no Start entry: revisit"; exit 1; }
    sed -i -e 's/^Name=.*/Name=NVIDIA Settings/' -e '/^Name\[/d' -e '/^NoDisplay=/d' "$d"
    # GPU Control (LACT): fan curves, power limit, clocks. Not in Fedora: pinned upstream RPM, checksummed. Its system
    # service stays off until someone opens GPU Control and agrees (fennek-gpu-control).
    LACT_VER=0.10.1
    LACT_SHA256=a5d91090ec1dc4333bf70d889f0af8484b77b104038db860b9d424c4bdd15b30
    curl -fsSL -o /tmp/lact.rpm "https://github.com/ilya-zlobintsev/LACT/releases/download/v${LACT_VER}/lact-${LACT_VER}-0.x86_64.fedora-44.rpm"
    echo "${LACT_SHA256}  /tmp/lact.rpm" | sha256sum -c -
    dnf -y install /tmp/lact.rpm && rm /tmp/lact.rpm
    d=/usr/share/applications/io.github.ilya_zlobintsev.LACT.desktop
    [ -f "$d" ] || { echo "GPU Control has no Start entry: revisit"; exit 1; }
    sed -i -e 's/^Name=.*/Name=GPU Control/' -e '/^Name\[/d' -e 's|^Exec=.*|Exec=/usr/libexec/fennek-gpu-control|' \
        -e 's/^Keywords=.*/Keywords=GPU;graphics;NVIDIA;fan;clock;overclock;undervolt;power limit;/' "$d"
    # NV Broadcast (on request: Start > NV Broadcast, fennek-get-nvbroadcast) needs these from the system: a virtual
    # camera (v4l2loopback, set up below), its window (GTK 4, libadwaita, GStreamer, Python GObject), the tray icon
    # and PipeWire's tools for the virtual microphone. The app itself and its GPU libraries go in the user's home.
    dnf -y install v4l-utils gtk4 libadwaita gstreamer1-plugins-base gstreamer1-plugins-good gstreamer1-plugins-bad-free \
        python3-gobject python3-cairo libayatana-appindicator-gtk3 psmisc pulseaudio-utils pipewire-utils
    # The virtual camera's kernel module isn't in Fedora: CI puts Universal Blue's prebuilt one (from their signed akmods
    # image, built for this exact kernel) in akmods/; the kernel-version requirement makes a mismatch fail here.
    find /usr/lib/modules -name 'v4l2loopback.ko*' | grep -q . || dnf -y install --exclude='kernel*' "$files"/../akmods/*v4l2loopback*.rpm
    printf 'options v4l2loopback devices=1 video_nr=10 card_label="NV Broadcast Camera" exclusive_caps=1 max_buffers=4\n' \
        > /etc/modprobe.d/fennek-vcam.conf
    echo v4l2loopback > /etc/modules-load.d/fennek-vcam.conf
else
    rm -f /usr/share/applications/fennek-get-nvbroadcast.desktop   # NV Broadcast: the NVIDIA edition only
fi
# OpenSnitch's scripts only enable+start the daemon (and fail in a container); we want it off until something
# is blocked, so install without them. Its one dependency came with the main install above.
dnf -y install --setopt=tsflags=noscripts "$OSN_RPM"
rm -f "$OSN_RPM" /tmp/umu-launcher.rpm

# Mouse pointer: Fennek's own (classic shapes, sharp, soft shadow; rendered further down), Breeze Light behind it.
# Default for everyone: KDE, GTK/X11 apps (icons/default), the sign-in screen (SDDM config below).
kwriteconfig6 --file /etc/xdg/kcminputrc --group Mouse --key cursorTheme Fennek-Cursors
mkdir -p /usr/share/icons/default
printf '[Icon Theme]\nInherits=Fennek-Cursors\n' > /usr/share/icons/default/index.theme

# No-telemetry: umu contacts Valve on every launch even with UMU_RUNTIME_UPDATE=0. Make "0" fully offline
# when the runtime is already installed (fennek-run-exe allows update checks at most once a day).
[ "$arch" = x86_64 ] && python3 - <<'EOF'
import glob, os, pathlib
def replace_file(p, text):
    """New file + atomic rename, never an in-place write: in-place edits of (hardlinked) base-image files can
    come out as old bytes padded with zeros on some overlay storage (seen with podman-in-docker)."""
    tmp = p.with_name(p.name + ".fennek-new")
    tmp.write_text(text)
    os.chmod(tmp, p.stat().st_mode & 0o7777)
    os.replace(tmp, p)
p = pathlib.Path(glob.glob("/usr/lib/python3*/site-packages/umu/umu_runtime.py")[0])
old = '    """Install or update the runtime for the current user."""\n'
new = old + ('    # Fennek OS patch: no network at all when updates are off and the runtime is present.\n'
             '    if os.environ.get("UMU_RUNTIME_UPDATE") == "0" and has_runtime_installed(local):\n'
             '        return\n')
s = p.read_text()
assert s.count(old) == 1, "umu changed upstream: revisit the Fennek OS no-telemetry patch"
replace_file(p, s.replace(old, new))
for pyc in glob.glob(str(p.parent / "__pycache__" / "umu_runtime.*.pyc")):
    os.remove(pyc)
EOF

# --- Fennek OS branding ---
# Name + logo. ID stays "fedora" so Fedora repos and tooling keep working.
sed -i -e 's/^NAME=.*/NAME="Fennek OS"/' \
       -e 's/^PRETTY_NAME=.*/PRETTY_NAME="Fennek OS (Fedora 44 base)"/' \
       -e 's/^LOGO=.*/LOGO=fennek/' \
       -e 's/^DEFAULT_HOSTNAME=.*/DEFAULT_HOSTNAME="fennek"/' /usr/lib/os-release
# Fennek version (Trails): "Fennek OS 1.0 · First Light", version 1.0.12, build id. VERSION_ID stays Fedora's (44):
# package tools read it. Milestone names come from /usr/share/fennek/milestones.json (newest first).
fv=${FENNEK_VERSION:-0.0.0}; fb=${FENNEK_BUILD:-local}
# Edition: "" (the main one) or "nvidia" (NVIDIA graphics: its updates come from ghcr.io/olexify/fennekos-nvidia).
case ${FENNEK_EDITION:-} in "" | nvidia) ;; *) echo "unknown edition: $FENNEK_EDITION"; exit 1 ;; esac
printf '%s\n' "${FENNEK_EDITION:-}" > /usr/share/fennek/edition
fname=$(python3 -c 'import json; print(json.load(open("/usr/share/fennek/milestones.json"))[0]["name"])')
fmajor=${fv%.*}
sed -i -e "s/^PRETTY_NAME=.*/PRETTY_NAME=\"Fennek OS $fmajor · $fname\"/" -e "s/^VERSION=.*/VERSION=\"$fv · $fname\"/" \
       -e '/^IMAGE_ID=/d' -e '/^IMAGE_VERSION=/d' -e '/^BUILD_ID=/d' /usr/lib/os-release
printf 'IMAGE_ID=fennek\nIMAGE_VERSION=%s\nBUILD_ID=%s\n' "$fv" "$fb" >> /usr/lib/os-release
if rpm -q plasma-welcome-fedora >/dev/null; then dnf -y remove plasma-welcome-fedora; fi   # "Fedora loves KDE" pages
# Wallpaper, generated at build time (no binaries in the repo).
# The fox as an icon (Start button, windows), one picture per size: the logo is a 512-pixel drawing, and the desktop shrinks
# that so coarsely that its edges went jagged. No scalable copy beside them: it would win over these.
for n in 16 22 24 32 48 64 96 128 256; do
    mkdir -p "/usr/share/icons/hicolor/${n}x$n/apps"
    magick -background none -density 384 /usr/share/fennek/fennek.svg -filter Lanczos -resize "${n}x$n" "/usr/share/icons/hicolor/${n}x$n/apps/fennek.png"
done
gtk-update-icon-cache -f -t /usr/share/icons/hicolor 2>/dev/null || true
mkdir -p /usr/share/wallpapers/Fennek/contents/images
# Wallpaper: the desert at dusk under a crescent moon (branding/wallpaper.py), rendered from its vector source to 4K.
# All wallpapers ship as high-quality JPEG (a fraction of a PNG: a few MB each instead of 7-10).
WALLJPG="-background '#000' -flatten -quality 95 -sampling-factor 4:4:4 -strip"   # full colour detail: thin lines stay crisp
magick -background none /usr/share/fennek/wallpaper.svg $WALLJPG /usr/share/wallpapers/Fennek/contents/images/3840x2160.jpg
# Night version: the same desert, darker, under a full moon (wallpaper-night.svg, same generator). Plasma shows
# images_dark/ while the dark look is on and switches right away with it; a wallpaper the user picked is never touched.
mkdir -p /usr/share/wallpapers/Fennek/contents/images_dark
magick -background none /usr/share/fennek/wallpaper-night.svg $WALLJPG /usr/share/wallpapers/Fennek/contents/images_dark/3840x2160.jpg
# Fennek's wallpaper first on the Background page: it lists the packages at the top of each wallpaper folder before
# those in subfolders, so the stock pictures (KDE's, Fedora's) move one level down, still there to pick.
mkdir -p /usr/share/wallpapers/More
ls -la /usr/share/wallpapers
for w in /usr/share/wallpapers/*; do
    case ${w##*/} in
        Fennek | More) ;;
        *) if [ -L "$w" ]; then rm -f "$w"; else mv "$w" /usr/share/wallpapers/More/; fi ;;   # links: aliases of pictures now in More
    esac
done
# Extra wallpapers and theme backgrounds (Fennek Classic, Leonote, Amber, Sakura, Royal, Arcade) are
# not part of the system: github.com/Olexify/FennekWallpapers renders them from these same sources, and Personalize
# fetches one when it is picked (fennek-wallpaper-get, pinned commit + SHA-256 in /usr/share/fennek/wallpapers.json).
# Noto Serif stays: a typeface choice in Personalize.
dnf -y install google-noto-serif-vf-fonts || echo "Noto Serif missing"
# Right-click > New > Word document / Excel spreadsheet / Presentation (blank files, KDE templates).
python3 "$files/../branding/office-templates.py" /usr/share/templates
# Look-and-feel: Fedora's as base; our metadata + taskbar layout (from system_files) win.
lnf=/usr/share/plasma/look-and-feel/org.fennek.desktop
cp -an /usr/share/plasma/look-and-feel/org.fedoraproject.fedora.desktop/contents/. "$lnf/contents/"
sed -i 's/^Image=.*/Image=Fennek/' "$lnf/contents/defaults"
sed -i 's/^LookAndFeelPackage=.*/LookAndFeelPackage=org.fennek.desktop/' \
    /usr/share/kde-settings/kde-profile/default/xdg/kdeglobals
# /etc/xdg comes first in the lookup: Universal Blue's own default there silently won before (the VM showed
# KDE's stock panel, Kickoff and wallpaper). Merge our value into it (kwriteconfig6 writes new file + rename).
kwriteconfig6 --file /etc/xdg/kdeglobals --group KDE --key LookAndFeelPackage org.fennek.desktop
# Fennek icons (classic folders, own app icons; the rest inherits Breeze), also set by both Fennek themes.
kwriteconfig6 --file /etc/xdg/kdeglobals --group Icons --key Theme Fennek
# Fonts: Inter for the interface (crisp, modern), Cascadia Mono for the Terminal and code. Both OFL. 11 points:
# easy to read (Settings > Personalize changes size and typeface; fennek-text writes the same keys).
for key in font menuFont toolBarFont; do
    kwriteconfig6 --file /etc/xdg/kdeglobals --group General --key "$key" "Inter,11,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
done
kwriteconfig6 --file /etc/xdg/kdeglobals --group General --key smallestReadableFont "Inter,9,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
kwriteconfig6 --file /etc/xdg/kdeglobals --group WM --key activeFont "Inter,11,-1,5,500,0,0,0,0,0,0,0,0,0,0,1"
# Snappy: every animation (menus, pop-ups, windows) at half its length.
kwriteconfig6 --file /etc/xdg/kdeglobals --group KDE --key AnimationDurationFactor 0.5
# Dragging files: moves on the same drive without a question, the classic way (Settings > Appearance > Animation speed has "Always ask").
kwriteconfig6 --file /etc/xdg/kdeglobals --group KDE --key DndBehavior MoveIfSameDevice
# Widget style "Fennek" (src/fennek-style): Breeze with Fennek's own buttons and drop-downs; the wheel scrolls the page
# instead of changing a drop-down or slider under the pointer. Both themes use it.
kwriteconfig6 --file /etc/xdg/kdeglobals --group KDE --key widgetStyle Fennek
# Splash after signing in: Fennek's (contents/splash), not KDE's Plasma one (its default without this).
kwriteconfig6 --file /etc/xdg/ksplashrc --group KSplash --key Engine KSplashQML
kwriteconfig6 --file /etc/xdg/ksplashrc --group KSplash --key Theme org.fennek.desktop
printf '\n[ksplashrc][KSplash]\nEngine=KSplashQML\nTheme=org.fennek.desktop\n' >> "$lnf/contents/defaults"
printf '\n[kdeglobals][KDE]\nwidgetStyle=Fennek\n' >> "$lnf/contents/defaults"
kwriteconfig6 --file /etc/xdg/kdeglobals --group General --key fixed "Cascadia Mono,11,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
# Sizes like the classic file manager: KB, MB, GB (powers of 1024) instead of KiB, MiB.
kwriteconfig6 --file /etc/xdg/kdeglobals --group Locale --key BinaryUnitDialect 1
# No AccentColor here: the violet is in the colour schemes themselves (below). An accent on top of them made KDE blend the
# selection colour with the background at every change of look, and painted Amber, Sakura... violet.
printf '\n[kdeglobals][Icons]\nTheme=Fennek\n' >> "$lnf/contents/defaults"
printf '\n[kcminputrc][Mouse]\ncursorTheme=Fennek-Cursors\n' >> "$lnf/contents/defaults"
# Panels: the light look is fully light (Fennek Light panel theme), the dark look fully dark (Fennek Dark).
# Panel theme "Fennek Dark": KDE's Breeze Dark plus Fennek's taskbar buttons (widgets/tasks.svg from
# branding/make-taskbar-svg.py: line under running apps, soft background on the focused one).
dt=/usr/share/plasma/desktoptheme
cp -an "$dt/breeze-dark/." "$dt/fennek-dark/"
python3 - "$dt/fennek-dark" <<'EOF'
import json, pathlib, sys
d = pathlib.Path(sys.argv[1]); m = d / "metadata.json"
assert m.exists(), "Breeze Dark has no metadata.json any more: revisit the Fennek panel theme"
j = json.loads(m.read_text())
j["KPlugin"].update(Id="fennek-dark", Name="Fennek Dark", Description="Breeze Dark with Fennek taskbar buttons")
j["KPlugin"] = {k: v for k, v in j["KPlugin"].items() if not k.startswith(("Name[", "Description["))}
m.write_text(json.dumps(j, indent=2, ensure_ascii=False))
EOF
# Its colours: Fennek violet instead of Breeze blue for highlights, focus, links (taskbar lines, Start selection).
c=$dt/fennek-dark/colors
grep -q "^\[Colors:Selection\]" "$c" || { echo "Breeze Dark colours changed: revisit the Fennek accent"; exit 1; }
sed -i "s/29,153,243/160,130,230/g; s/30,87,116/70,50,110/g" "$c"   # links, alternate selection
for g in Button Complementary Header View Window Tooltip Selection; do
    kwriteconfig6 --file "$c" --group "Colors:$g" --key DecorationFocus 138,99,210
    kwriteconfig6 --file "$c" --group "Colors:$g" --key DecorationHover 138,99,210
done
kwriteconfig6 --file "$c" --group Colors:Selection --key BackgroundNormal 109,69,184
# Pop-ups (Start, the tray's panels, tooltips) in the dark look: KDE's frame draws a 1-pixel edge over each side, which shows
# as a grey line around them. Fennek Dark gets its own copy of the frame without that line; the shadow still sets them apart.
python3 - "$dt/default/dialogs/background.svgz" "$dt/fennek-dark/dialogs/background.svgz" <<'EOF'
import gzip, os, re, sys
src = gzip.open(sys.argv[1]).read().decode()
out, changed = src, 0
for e in ("top", "bottom", "left", "right"):
    g = re.search(r'<g\s[^>]*id="%s"[^>]*>.*?</g>' % e, out, re.S)
    assert g, f"the pop-up frame has no {e} piece any more: revisit"
    piece, n = re.subn(r'(<path\b[^>]*?style=")opacity:0\.5;', r"\1opacity:0;", g.group(0), count=1)
    changed += n
    out = out[:g.start()] + piece + out[g.end():]
assert changed == 4, f"the pop-up frame's edge line moved ({changed} of 4 found): revisit"
os.makedirs(os.path.dirname(sys.argv[2]), exist_ok=True)
with gzip.open(sys.argv[2], "wb") as f:
    f.write(out.encode())
EOF
# Panel theme "Fennek Light" for the light look (fully light: taskbar, Start, pop-ups): KDE's light Breeze panel
# theme, the same Fennek taskbar buttons (they take their colours from the scheme) and the violet accent.
lt=$dt/fennek-light
base=$dt/breeze-light; [ -d "$base" ] || base=$dt/default
cp -an "$base/." "$lt/"
# Both also carry the panels' sliders, switches, round selectors and progress bars (branding/make-controls-svg.py).
mkdir -p "$lt/widgets" && cp "$dt/fennek-dark/widgets/"*.svg "$lt/widgets/"
python3 - "$lt" <<'EOF'
import json, pathlib, sys
d = pathlib.Path(sys.argv[1]); m = d / "metadata.json"
assert m.exists(), "Breeze light panel theme has no metadata.json any more: revisit Fennek Light"
j = json.loads(m.read_text())
j["KPlugin"].update(Id="fennek-light", Name="Fennek Light", Description="Breeze (light) with Fennek taskbar buttons")
j["KPlugin"] = {k: v for k, v in j["KPlugin"].items() if not k.startswith(("Name[", "Description["))}
m.write_text(json.dumps(j, indent=2, ensure_ascii=False))
EOF
if [ -f "$lt/colors" ]; then   # its own colours (else it follows the Fennek Light scheme, violet already)
    sed -i "s/61,174,233/109,69,184/g; s/29,153,243/109,69,184/g; s/41,128,185/109,69,184/g" "$lt/colors"
    for g in Button Complementary Header View Window Tooltip Selection; do
        kwriteconfig6 --file "$lt/colors" --group "Colors:$g" --key DecorationFocus 109,69,184
        kwriteconfig6 --file "$lt/colors" --group "Colors:$g" --key DecorationHover 109,69,184
    done
fi
kwriteconfig6 --file "$lnf/contents/defaults" --group plasmarc --group Theme --key name fennek-light
kwriteconfig6 --file /etc/xdg/plasmarc --group Theme --key name fennek-light
# Scroll bars in the panels: without KDE's line between the list and the bar.
python3 - "$dt" <<'EOF'
import gzip, os, sys
dt = sys.argv[1]
t = gzip.open(f"{dt}/default/widgets/scrollbar.svgz", "rt").read()
assert t.count("private-hint-show-separator") == 1, "the scroll bar's line is switched another way now: revisit"
for look in ("fennek-dark", "fennek-light"):
    os.makedirs(f"{dt}/{look}/widgets", exist_ok=True)
    with gzip.open(f"{dt}/{look}/widgets/scrollbar.svgz", "wt") as f:
        f.write(t.replace("private-hint-show-separator", "no-separator"))
EOF
python3 "$files/../src/icons.py" /usr/share/icons/Fennek/scalable/actions   # sound, network, battery...
# The power icons (shut down, restart, sleep, lock...) under both names programs ask for.
for f in /usr/share/icons/Fennek/scalable/actions/system-*.svg; do cp "$f" "${f%.svg}-symbolic.svg"; done
python3 "$files/../src/filetypes.py" /usr/share/icons/breeze/mimetypes/64 /usr/share/icons/Fennek/scalable   # documents, pictures, archives...
gtk-update-icon-cache -f -t /usr/share/icons/Fennek 2>/dev/null || true
# Colour schemes "Fennek Light" / "Fennek Dark": Breeze with Fennek violet where Breeze has its blue (selection,
# focus, hover, links). Apps read colours, not the accent setting, so the violet has to be in the scheme itself.
python3 - <<'EOF'
import re, pathlib
cs = pathlib.Path("/usr/share/color-schemes")
for src, dst, name, swap in (
        ("BreezeLight", "FennekLight", "Fennek Light",
         {"61,174,233": "109,69,184", "41,128,185": "109,69,184", "29,153,243": "109,69,184", "163,212,250": "205,190,236"}),
        ("BreezeDark", "FennekDark", "Fennek Dark",
         {"61,174,233": "138,99,210", "29,153,243": "160,130,230", "30,87,116": "70,50,110"})):
    s = (cs / f"{src}.colors").read_text()
    assert "61,174,233" in s, f"{src} lost Breeze blue: revisit the Fennek colour schemes"
    for a, b in swap.items():
        s = s.replace(a, b)
    s = re.sub(r"^Name\[[^\]]+\]=.*\n", "", s, flags=re.M)
    s = re.sub(r"^Name=.*$", f"Name={name}", s, count=1, flags=re.M)
    if dst == "FennekDark":   # a touch deeper under white text: contrast 4.5
        s, n = re.subn(r"(\[Colors:Selection\][^\[]*?BackgroundNormal=)138,99,210", r"\g<1>134,95,206", s)
        assert n == 1, "Breeze Dark's selection colours moved: revisit"
    (cs / f"{dst}.colors").write_text(s)
EOF
# New users: the light scheme's colours as the system default (apps read kdeglobals), and in the Fennek theme.
python3 - <<'EOF'
import configparser, subprocess
cp = configparser.ConfigParser(interpolation=None, strict=False); cp.optionxform = str
cp.read("/usr/share/color-schemes/FennekLight.colors")
for sec in cp.sections():
    if sec.startswith(("Colors:", "WM")):
        for k, v in cp[sec].items():
            subprocess.run(["kwriteconfig6", "--file", "/etc/xdg/kdeglobals", *sum((["--group", g] for g in sec.split("][")), []),
                            "--key", k, v], check=True)
EOF
# Time zone map (clock settings, region choosing): Crimea drawn as part of Ukraine. Its own zone stays in the list.
python3 - <<'EOF'
import json
p = "/usr/share/timezonefiles/timezones.json"
d = json.load(open(p))
feats = d.get("features", []) if isinstance(d, dict) else []
tz = lambda f: next((v for v in f.get("properties", {}).values() if isinstance(v, str) and v.startswith("Europe/")), "")
crimea = [f for f in feats if tz(f) == "Europe/Simferopol"]
kyiv = next((f for f in feats if tz(f) in ("Europe/Kyiv", "Europe/Kiev")), None)
if crimea and kyiv:
    polys = lambda g: [g["coordinates"]] if g["type"] == "Polygon" else g["coordinates"]
    kyiv["geometry"] = {"type": "MultiPolygon", "coordinates": polys(kyiv["geometry"]) + sum((polys(f["geometry"]) for f in crimea), [])}
    d["features"] = [f for f in feats if f not in crimea]
    json.dump(d, open(p, "w"), separators=(",", ":"))
else:
    print("time zone map: format changed, Crimea not merged:", str(d)[:300])
EOF
kwriteconfig6 --file /etc/xdg/kdeglobals --group General --key ColorScheme FennekLight
sed -i '/^ColorScheme=/d' "$lnf/contents/defaults"
printf '\n[kdeglobals][General]\nColorScheme=FennekLight\n' >> "$lnf/contents/defaults"
# Lock screen: the installed one (password, fingerprint, user switching stay KDE's own) with the look of the sign-in
# screen (src/lockscreen), on the Fennek wallpaper. It is read from the shell package, not from the global theme.
python3 "$files/../src/lockscreen/patch.py" /usr/share/plasma/shells/org.kde.plasma.desktop/contents/lockscreen
kwriteconfig6 --file /etc/xdg/kscreenlockerrc --group Greeter --group Wallpaper --group org.kde.image --group General \
    --key Image "file:///usr/share/wallpapers/Fennek/"
# Locks by itself after 30 minutes without use (KDE: 5), and on waking from sleep.
kwriteconfig6 --file /etc/xdg/kscreenlockerrc --group Daemon --key Timeout 30
kwriteconfig6 --file /etc/xdg/kscreenlockerrc --group Daemon --key LockOnResume true
# Fennek OS Dark: same taskbar/Start layout, dark colors. Fedora's global themes go: picking one replaces the
# Fennek taskbar and Start menu with Fedora's layout (looks like the desktop got "erased").
dark=/usr/share/plasma/look-and-feel/org.fennek.dark.desktop
cp -a "$lnf/contents/." "$dark/contents/"
{ sed -e '/^ColorScheme=/d' -e 's/^Theme=Fennek$/Theme=Fennek-Dark/' -e 's/^name=fennek-light$/name=fennek-dark/' "$lnf/contents/defaults"; printf '\n[kdeglobals][General]\nColorScheme=FennekDark\n'; } \
    > "$dark/contents/defaults"
# Colour themes (Settings > Themes, next to Fennek OS and Fennek OS Dark): Amber, Sakura, Royal, Arcade, each borrowing
# a palette from one of Olexify's apps (Leonote, Kitsumi, Olexify, Rook Paper Scissors). Each is Fennek OS Dark (same
# taskbar, Start, icons) with its own accent colour, tinted backgrounds and a wallpaper of pure art
# (branding/theme-wallpapers.py). Leonote's own wallpapers stay as extra choices.
# Their wallpapers come from FennekWallpapers when picked; only a small preview of each is made here.
for v in amber sakura royal arcade; do
    magick -background none "/usr/share/fennek/theme-$v.svg" -background '#000' -flatten -resize 960x540 "/tmp/theme-$v.png"
done
python3 - <<'EOF'
import json, pathlib, re, shutil, subprocess
cs = pathlib.Path("/usr/share/color-schemes")
lf = pathlib.Path("/usr/share/plasma/look-and-feel")
dark = lf / "org.fennek.dark.desktop"
# id, name, wallpaper, accent, lighter accent, deep accent, background tint
THEMES = [("amber", "Amber", "Amber", "224,168,74", "240,192,104", "104,76,30", (34, 30, 28), "Leonote's"),
          ("sakura", "Sakura", "Sakura", "240,150,180", "250,190,210", "110,60,90", (26, 32, 74), "Kitsumi's"),
          ("royal", "Royal", "Royal", "217,164,65", "236,192,104", "100,74,28", (38, 26, 58), "Olexify's"),
          ("arcade", "Arcade", "Arcade", "169,112,255", "196,160,255", "78,50,126", (30, 22, 50), "Rook Paper Scissors'")]
base = (cs / "BreezeDark.colors").read_text()
assert "61,174,233" in base, "Breeze Dark lost its blue: revisit the app themes"


def tint(m, target):
    rgb = [int(x) for x in m.group(2).split(",")]
    if max(rgb) > 90:          # only the dark backgrounds
        return m.group(0)
    mix = [round(c * .55 + t * .45) for c, t in zip(rgb, target)]
    return f"{m.group(1)}{mix[0]},{mix[1]},{mix[2]}"


for key, name, wall, accent, light, deep, bg, muse in THEMES:
    s = base.replace("61,174,233", accent).replace("29,153,243", light).replace("30,87,116", deep)
    s = re.sub(r"^((?:BackgroundNormal|BackgroundAlternate|activeBackground|inactiveBackground)=)(\d+,\d+,\d+)",
               lambda m: tint(m, bg), s, flags=re.M)
    s = re.sub(r"^Name\[[^\]]+\]=.*\n", "", s, flags=re.M)
    # Dark text on these bright selections (white on amber was unreadable).
    s, n = re.subn(r"\[Colors:Selection\][^\[]*", lambda m: re.sub(r"^(Foreground(?:Normal|Active|Inactive))=.*$", r"\1=24,20,28", m[0], flags=re.M), s)
    assert n == 1, "Breeze Dark's selection colours moved: revisit the app themes"
    scheme = "Fennek" + re.sub(r"\W", "", name)
    s = re.sub(r"^Name=.*$", f"Name=Fennek OS · {name}", s, count=1, flags=re.M)
    (cs / f"{scheme}.colors").write_text(s)

    pkg = lf / f"org.fennek.{key}.desktop"
    shutil.copytree(dark, pkg, dirs_exist_ok=True, symlinks=True)
    meta = json.loads((dark / "metadata.json").read_text())
    meta["KPlugin"].update({"Id": f"org.fennek.{key}.desktop", "Name": f"Fennek OS · {name}",
                            "Description": f"Dark, with {muse} colours and its own wallpaper (same taskbar and Start menu)"})
    (pkg / "metadata.json").write_text(json.dumps(meta, indent=4, ensure_ascii=False) + "\n")
    d = (dark / "contents/defaults").read_text()
    d = re.sub(r"^ColorScheme=.*$", f"ColorScheme={scheme}", d, flags=re.M)
    d = re.sub(r"^Image=.*$", f"Image={wall}", d, flags=re.M)
    (pkg / "contents/defaults").write_text(d)
    # The Themes page and Personalize show the theme by a small picture of its wallpaper.
    prev = pkg / "contents/previews"
    prev.mkdir(parents=True, exist_ok=True)
    for old in prev.glob("fullscreenpreview.*"):
        old.unlink()
    subprocess.run(["magick", f"/tmp/theme-{key}.png", "-resize", "480x270", "-strip", str(prev / "preview.png")], check=True)
print("app themes ok")
EOF
rm -f /tmp/theme-*.png
# Icons for the dark theme: the same Fennek icons, with KDE's light-on-dark Breeze Dark behind them (plain
# Breeze draws dark symbols, unreadable on dark windows and panels).
fni=/usr/share/icons/Fennek; fdi=/usr/share/icons/Fennek-Dark
# Folder icons Fennek doesn't draw itself (cloud, games, code...): without a link the lookup stops at Fennek's plain folder.
for f in /usr/share/icons/breeze/places/64/folder-*.svg; do
    n=${f##*/}; [ "${n%-symbolic.svg}" != "$n" ] || [ -e "$fni/scalable/places/$n" ] || ln -s "../../../breeze/places/64/$n" "$fni/scalable/places/$n"
done
mkdir -p "$fdi/scalable/places"
for d in apps devices mimetypes; do ln -s "../../Fennek/scalable/$d" "$fdi/scalable/$d"; done
cp -r "$fni/scalable/actions" "$fdi/scalable/actions"
sed -i 's/color:#232629/color:#fcfcfc/' "$fdi"/scalable/actions/*.svg   # for programs that don't recolour them
for f in "$fni"/scalable/places/*.svg; do
    n=${f##*/}
    if [ "${n%-symbolic.svg}" != "$n" ]; then sed 's/color:#232629/color:#fcfcfc/' "$f" > "$fdi/scalable/places/$n"
    else ln -s "../../../Fennek/scalable/places/$n" "$fdi/scalable/places/$n"; fi
done
sed -e 's/^Name=Fennek$/Name=Fennek Dark/' -e 's/^Inherits=breeze,hicolor$/Inherits=breeze-dark,hicolor/' "$fni/index.theme" > "$fdi/index.theme"
gtk-update-icon-cache -f -t "$fdi" 2>/dev/null || true
rm -rf /usr/share/plasma/look-and-feel/org.fedoraproject.*
# KDE's own global themes leave every theme list (Quick Settings lists all packages, whatever they hold; picking
# one swapped in KDE's frame, taskbar and Start menu). The screens Fennek's themes took from Breeze as a fallback
# (log out, on-screen notices, window switcher...) are copied into each of them first, so nothing relies on Breeze.
for t in /usr/share/plasma/look-and-feel/org.fennek.*desktop; do
    cp -an /usr/share/plasma/look-and-feel/org.kde.breeze.desktop/contents/. "$t/contents/"
done
ls -d /usr/share/plasma/look-and-feel/*/
rm -rf /usr/share/plasma/look-and-feel/org.kde.*
kwriteconfig6 --file /etc/xdg/kdeglobals --group KDE --key DefaultLightLookAndFeel org.fennek.desktop
kwriteconfig6 --file /etc/xdg/kdeglobals --group KDE --key DefaultDarkLookAndFeel org.fennek.dark.desktop
# Window frame per theme: Fennek Classic (white title bar) / Fennek Classic Dark, generated from it by color swap.
fc=/usr/share/aurorae/themes/FennekClassic; fcd=/usr/share/aurorae/themes/FennekClassicDark
mkdir -p "$fcd"
for f in decoration minimize maximize restore close; do
    # title/background white -> near black; glyphs black -> white; hover/pressed grays darker. Close stays red.
    sed -e 's/fill="#fff"/fill="#202020"/g' -e 's/stroke="#000000"/stroke="#ffffff"/g' \
        -e 's/fill="#e5e5e5"/fill="#3a3a3a"/g' -e 's/fill="#cccccc"/fill="#505050"/g' "$fc/$f.svg" > "$fcd/$f.svg"
done
sed -e 's/^ActiveTextColor=.*/ActiveTextColor=255,255,255,255/' "$fc/FennekClassicrc" > "$fcd/FennekClassicDarkrc"
sed -e 's/^Name=.*/Name=Fennek Classic Dark/' -e 's/^X-KDE-PluginInfo-Name=.*/X-KDE-PluginInfo-Name=FennekClassicDark/' \
    "$fc/metadata.desktop" > "$fcd/metadata.desktop"
lf=/usr/share/plasma/look-and-feel
for t in "$lnf:FennekClassic" "$dark:FennekClassicDark" "$lf/org.fennek.amber.desktop:FennekClassicDark"          "$lf/org.fennek.sakura.desktop:FennekClassicDark" "$lf/org.fennek.royal.desktop:FennekClassicDark"          "$lf/org.fennek.arcade.desktop:FennekClassicDark"; do   # the app themes are dark too
    printf '\n[kwinrc][org.kde.kdecoration2]\nlibrary=org.kde.kwin.aurorae.v2\ntheme=__aurorae__svg__%s\n' "${t#*:}" \
        >> "${t%%:*}/contents/defaults"
done
# Comfort: the mouse wheel scrolls the page; it never changes a dropdown, number box or slider you happen to
# pass over (KDE's default). Values change by click, drag or keyboard only. Patches KDE's control style.
python3 - "$files/../src/fennek-style/SwitchIndicator.qml" <<'EOF'
import glob, os, pathlib, sys
def replace_file(p, text):
    """New file + atomic rename, never an in-place write: in-place edits of (hardlinked) base-image files can
    come out as old bytes padded with zeros on some overlay storage (seen with podman-in-docker)."""
    tmp = p.with_name(p.name + ".fennek-new")
    tmp.write_text(text)
    os.chmod(tmp, p.stat().st_mode & 0o7777)
    os.replace(tmp, p)
d = pathlib.Path(glob.glob("/usr/lib*/qt6/qml/org/kde/desktop")[0])
for name in ("ComboBox.qml", "SpinBox.qml", "DoubleSpinBox.qml"):
    p = d / name
    if name == "DoubleSpinBox.qml" and not p.exists():   # newer KDE dropped it; the other two are required
        continue
    s = p.read_text()
    assert s.count("    wheelEnabled: true\n") == 1, f"{name} changed upstream: revisit the Fennek wheel patch"
    replace_file(p, s.replace("    wheelEnabled: true\n", "    wheelEnabled: false  // Fennek OS: wheel scrolls the page\n"))
p = d / "Slider.qml"; s = p.read_text()
old = "onWheel: wheel => {\n"
assert s.count(old) == 1, "Slider.qml changed upstream: revisit the Fennek wheel patch"
replace_file(p, s.replace(old, old + "                wheel.accepted = false; return;  // Fennek OS: wheel scrolls the page\n"))
# Switches: KDE's knob has the window's own colour, so in the dark look on and off were hard to tell apart. Fennek's own
# (src/fennek-style/SwitchIndicator.qml): a track that fills with the accent colour and a pearl knob.
p = d / "private/SwitchIndicator.qml"; s = p.read_text()
for used in ("    property T.AbstractButton control\n", "    property alias handle: handle\n"):
    assert s.count(used) == 1, "SwitchIndicator.qml changed upstream: revisit Fennek's switch"
replace_file(p, pathlib.Path(sys.argv[1]).read_text())
# List rows: with a tick box or radio button in front, the patch under the pointer ran out of the list on that side.
p = d / "private/DefaultListItemBackground.qml"; s = p.read_text()
for side in ("left", "right"):
    old = f"background.control.{side}Padding - background.control.{side}Inset)"
    assert s.count(f"-({old}") == 1, "DefaultListItemBackground.qml changed upstream: revisit the Fennek list rows"
    s = s.replace(f"-({old}", f"-Math.min(Kirigami.Units.smallSpacing, {old}")
replace_file(p, s)
# Drop-down lists and menus: rounder, a softer shadow, more room per line, the line under the pointer as a soft patch.
for name, changes in (
    ("Menu.qml", (("radius: Kirigami.Units.cornerRadius\n", "radius: 9  // Fennek OS\n"), ("shadow.yOffset: 2\n", "shadow.yOffset: 4\n"),
                  ("shadow.size: 8\n", "shadow.size: 18\n"))),
    ("MenuItem.qml", (("hasTransientTouchInput ? 8 : 4 ", "hasTransientTouchInput ? 8 : 7 "), ("border.width: 1\n", "border.width: 0  // Fennek OS\n"),
                      ("    hoverEnabled: !Kirigami.Settings.isMobile\n", "    hoverEnabled: !Kirigami.Settings.isMobile\n    topInset: 1; bottomInset: 1  // Fennek OS: rows stay apart\n"),
                      ("radius: Kirigami.Units.cornerRadius\n", "radius: 6\n"))),
    ("ComboBox.qml", (("        y: controlRoot.height\n", "        y: controlRoot.height + 4\n        width: Math.max(implicitWidth, controlRoot.width)\n"),
                      ("        highlighted: controlRoot.highlightedIndex === index\n", '''        highlighted: controlRoot.highlightedIndex === index
        arrow: Kirigami.Icon {  // Fennek OS: a tick at the current choice
            x: parent.mirrored ? 10 : parent.width - width - 10
            y: (parent.height - height) / 2
            width: Kirigami.Units.iconSizes.small
            height: width
            visible: controlRoot.currentIndex === parent.index
            source: "dialog-ok-apply"
            color: Kirigami.Theme.backgroundColor.hslLightness < 0.5 ? Qt.lighter(Kirigami.Theme.highlightColor, 1.35) : Kirigami.Theme.highlightColor
            isMask: true
        }
'''))),
):
    p = d / name; s = p.read_text()
    for old, new in changes:
        assert s.count(old) == 1, f"{name} changed upstream: revisit the Fennek menus: " + old
        s = s.replace(old, new)
    replace_file(p, s)
# The button a window wants you to press (highlighted: true) is filled with the accent colour: the Fennek style paints it
# like a dialog's default button.
p = d / "Button.qml"; s = p.read_text()
old = 'activeControl: controlRoot.Accessible.defaultButton ? "default" : ""\n'
assert s.count(old) == 1, "Button.qml changed upstream: revisit the filled button"
replace_file(p, s.replace(old, 'activeControl: controlRoot.highlighted || controlRoot.Accessible.defaultButton ? "default" : ""  // Fennek OS\n'))
# The style also carries compiled copies of these files, and its qmldir says to prefer them: then the patched files
# above would never be used (dropdowns still changed on the wheel). Without "prefer", Qt loads the files on disk.
for q in (d / "qmldir", d / "private/qmldir"):
    replace_file(q, "".join(l for l in q.read_text().splitlines(True) if not l.startswith("prefer ")))
EOF

# familiar shortcuts, added to KDE's own: Ctrl+Shift+Esc = Task Manager (System Monitor, renamed), Super+R = Run,
# Super+E = File Explorer.
python3 - <<'EOF'
import os, pathlib, re
def replace_file(p, text):
    tmp = p.with_name(p.name + ".fennek-new"); tmp.write_text(text); os.chmod(tmp, 0o644); os.replace(tmp, p)
def add_shortcut(name, shortcut, rename=None):
    # Plasma 6 keeps global-shortcut owners in kglobalaccel/, launchable apps in applications/.
    found = [p for d in ("/usr/share/kglobalaccel", "/usr/share/applications") if (p := pathlib.Path(d, name)).exists()]
    assert found, f"{name} missing: revisit the Fennek shortcuts patch"
    for p in found:
        _add(p, shortcut, rename)
def _add(p, shortcut, rename):
    head, sep, rest = p.read_text().partition("\n[Desktop Action")   # only touch the main [Desktop Entry] group
    m = re.search(r"^X-KDE-Shortcuts=(.*)$", head, re.M)
    if m:
        keys = [k for k in m.group(1).split(",") if k]
        if shortcut not in keys:
            head = head[:m.start()] + "X-KDE-Shortcuts=" + ",".join([shortcut] + keys) + head[m.end():]
    else:
        head = head.replace("[Desktop Entry]\n", f"[Desktop Entry]\nX-KDE-Shortcuts={shortcut}\n", 1)
    if rename:
        head = re.sub(r"^Name=.*$", f"Name={rename}", head, count=1, flags=re.M)
    replace_file(p, head + sep + rest)
add_shortcut("org.kde.plasma-systemmonitor.desktop", "Ctrl+Shift+Esc", rename="Task Manager")
# ...which opens Fennek's Task Manager (fennek-app taskmanager: apps, background services, system services, each
# with its processes). "Performance" (fennek-performance.desktop) opens its Performance tab; KDE's monitor is one click further (More detail).
for d in ("/usr/share/kglobalaccel", "/usr/share/applications"):
    p = pathlib.Path(d, "org.kde.plasma-systemmonitor.desktop")
    if p.exists():
        head, sep, rest = p.read_text().partition("\n[Desktop Action")
        head = re.sub(r"^Exec=.*$", "Exec=fennek-app taskmanager", head, count=1, flags=re.M)
        head = re.sub(r"^Icon=.*$", "Icon=fennek-taskmanager", head, count=1, flags=re.M)
        head = re.sub(r"^(DBusActivatable|X-DBUS-ServiceName|SingleMainWindow)=.*\n", "", head, flags=re.M)
        replace_file(p, head + sep + rest)
add_shortcut("org.kde.dolphin.desktop", "Meta+E")
# Super+Shift+S = snip a screen region (Spectacle's region action; its own Meta+Shift+Print stays).
p = pathlib.Path("/usr/share/applications/org.kde.spectacle.desktop")
t, n = re.subn(r"(^\[Desktop Action RectangularRegionScreenShot\]\n(?:(?!\[Desktop ).*\n)*?X-KDE-Shortcuts=)(.*)$",
               lambda m: m.group(1) + ",".join(["Meta+Shift+S"] + [k for k in m.group(2).split(",") if k and k != "Meta+Shift+S"]),
               p.read_text(), count=1, flags=re.M)
assert n == 1, "Spectacle region action changed: revisit Super+Shift+S"
# ...through fennek-snip: a click without a box cancels instead of taking the whole screen; the box goes to the clipboard.
t, n = re.subn(r"(^\[Desktop Action RectangularRegionScreenShot\]\n(?:(?!\[Desktop ).*\n)*?)Exec=.*$",
               lambda m: m.group(1) + "Exec=/usr/libexec/fennek-snip", t, count=1, flags=re.M)
assert n == 1, "Spectacle region action has no Exec line: revisit fennek-snip"
# PrtSc / Alt+PrtSc / Super+PrtSc go to fennek-printscreen (copy the screen / the window, save the screen).
for section, key in (("Desktop Entry", "Print"), ("Desktop Action ActiveWindowScreenShot", "Meta+Print")):
    t, n = re.subn(r"(^\[" + re.escape(section) + r"\]\n(?:(?!\[Desktop ).*\n)*?X-KDE-Shortcuts=)(.*)$",
                   lambda m: m.group(1) + ",".join(k for k in m.group(2).split(",") if k and k != key),
                   t, count=1, flags=re.M)
    assert n == 1, f"Spectacle {section} shortcut changed: revisit fennek-printscreen"
replace_file(p, t)
# Super+R belongs to the Run box (fennek-run.desktop) only: any other app's claim on it goes (KDE's screenshot app
# uses it for screen recording; whichever registers first would win).
for p in pathlib.Path("/usr/share/applications").glob("*.desktop"):
    if p.name == "fennek-run.desktop" or p.is_symlink():
        continue
    t = p.read_text(errors="replace")
    def drop(m):
        keys = [k for k in m.group(2).split(",") if k and k != "Meta+R"]
        return m.group(1) + ",".join(keys)
    n = re.sub(r"^(X-KDE-Shortcuts=)(.*)$", drop, t, flags=re.M)
    if n != t:
        print("Super+R taken back from", p.name)
        replace_file(p, n)
# Super+I opens Fennek Settings (fennek-settings.desktop) instead of KDE's System Settings.
for name in ("systemsettings.desktop",):
    for d in ("/usr/share/kglobalaccel", "/usr/share/applications"):
        p = pathlib.Path(d, name)
        if p.exists():
            t = p.read_text()
            t = re.sub(r"^(X-KDE-Shortcuts=.*)$", lambda m: m.group(1).replace("Meta+I", "").replace(",,", ",").rstrip(",").replace("=,", "="), t, flags=re.M)
            replace_file(p, t)
EOF

# First-run wizard: click Ukrainian, Greek or the like and no Latin layout is left, and the next page's account name takes
# only Latin letters. So those come with us first (Alt+Shift switches, see fennekarrows).
python3 - <<'EOF'
import pathlib
p = pathlib.Path("/usr/share/plasma/packages/org.kde.plasmasetup.keyboard/contents/ui/main.qml")
s = p.read_text()
old = "            KeyboardUtil.layoutName = shortName;\n            KeyboardUtil.layoutVariant = variantName;\n"
assert s.count(old) == 1, "the wizard's keyboard page changed upstream: revisit the Fennek patch"
p.write_text(s.replace(old, '''            const noLatin = /^(am|ara|bd|bg|by|ge|gr|il|in|ir|kg|kz|la|lk|mk|mm|mn|np|pk|rs|ru|th|tj|ua|uz)$/.test(shortName); // Fennek OS
            KeyboardUtil.layoutName = noLatin ? "us," + shortName : shortName;
            KeyboardUtil.layoutVariant = noLatin ? "," + variantName : variantName;
'''))
EOF

# Its last page: the fox. And no light/dark page: it switches to looks that aren't ours, and Welcome asks right after.
python3 - <<'EOF'
import pathlib
d = pathlib.Path("/usr/share/plasma/packages/org.kde.plasmasetup.finished/contents/ui")
p = d / "main.qml"
s = p.read_text()
old = 'source: "konqi-calling.png"'
assert s.count(old) == 1, "the wizard's last page changed upstream: revisit the Fennek patch"
p.write_text(s.replace(old, '''source: "file:///usr/share/icons/hicolor/256x256/apps/fennek.png"'''))
(d / "konqi-calling.png").unlink()
EOF
rm -rf /usr/share/plasma/packages/org.kde.plasmasetup.prepare

# One Settings: KDE's applets open a page with `systemsettings kcm_NAME`, which lands in Fennek's. With nothing else asked,
# it's KDE's window ("All KDE settings"). kinfocenter is the same program under another name: it stays that.
mkdir -p /usr/libexec/fennek
mv /usr/bin/systemsettings /usr/libexec/fennek/systemsettings
ln -sf /usr/libexec/fennek/systemsettings /usr/bin/kinfocenter
install -m755 /usr/libexec/fennek-systemsettings /usr/bin/systemsettings
rm /usr/libexec/fennek-systemsettings

# Alt+Space is the window's menu, so "Defaults" in Settings can't hand it back to the search bar. Ctrl+F4 also closes tabs and
# documents in KDE's programs.
sed -i '/^X-KDE-Shortcuts=/s/Alt+Space,\?//' /usr/share/kglobalaccel/org.kde.krunner.desktop
kwriteconfig6 --file /etc/xdg/kdeglobals --group Shortcuts --key Close "Ctrl+W; Ctrl+F4"

# Start list without admin clutter: these still open from Settings and Start's right-click menu.
# (Admin and developer tools, duplicates of Fennek's own Settings/Firewall/Welcome/search, the emoji window
# that Super+. opens anyway.)
for app in org.kde.kmenuedit systemsettings kdesystemsettings org.kde.khelpcenter org.kde.kinfocenter firewall-config \
           org.kde.drkonqi.coredump.gui org.kde.kdebugsettings org.kde.kjournaldbrowser org.kde.kwalletmanager \
           org.kde.partitionmanager org.kde.plasma-welcome org.kde.plasma.emojier org.kde.kcharselect org.kde.kfind \
           org.kde.kdeconnect.nonplasma org.kde.kdeconnect.sms htop nvtop fcitx5-configtool kbd-layout-viewer5 org.kde.kate; do
    f=/usr/share/applications/$app.desktop
    [ -f "$f" ] && sed -i -e '/^NoDisplay=/d' -e '0,/^\[Desktop Entry\]$/s//[Desktop Entry]\nNoDisplay=true/' "$f"
done
# Plain names in the Start list, in English, Ukrainian and German (other translations keep their own).
for names in "org.kde.dolphin:Dolphin:Files:Файли:Dateien" "org.kde.spectacle:Spectacle:Screenshot:Знімок екрана:Bildschirmfoto" \
             "org.kde.filelight:Filelight:Storage:Сховище:Speicher" "org.kde.discover:Discover:Store:Магазин:Store" \
             "org.kde.konsole:Konsole:Terminal:Термінал:Terminal" "org.kde.kwrite:KWrite:Text Editor:Текстовий редактор:Texteditor" \
             "org.kde.ark:Ark:Archives:Архіви:Archive" "org.kde.kdeconnect.app:KDE Connect:Phone:Телефон:Telefon" \
             "org.kde.krfb:Krfb:Desktop Sharing:Спільний екран:Bildschirmfreigabe"; do
    IFS=: read -r app old new uk de <<<"$names"
    # English variants (en_GB "Konsole", "Wastebin"...) go too, so every English shows the plain name. Only the app's own name, not its actions'.
    sed -i -e '/^Name\[en_[A-Za-z@]*\]=/d' -e '1,/^\[Desktop Action/{/^Name\[\(uk\|de\)\]=/d' \
        -e "s/^Name=$old\$/Name=$new\nName[uk]=$uk\nName[de]=$de/" -e '}' "/usr/share/applications/$app.desktop" 2>/dev/null || true
done
python3 - /usr/share/plasma/plasmoids/org.kde.kdeconnect/metadata.json <<'EOF'   # the same name in the taskbar
import json, pathlib, sys
p = pathlib.Path(sys.argv[1])
d = json.loads(p.read_text())
k = d["KPlugin"]
assert k["Name"] == "KDE Connect", "the phone item's name moved"
k.update({n: "Phone" for n in k if n == "Name" or n.startswith("Name[en")} | {"Name[uk]": "Телефон", "Name[de]": "Telefon"})
p.write_text(json.dumps(d, ensure_ascii=False, indent=4))
EOF
python3 "$files/../src/phone-fennek/patch.py" /usr/share/plasma/plasmoids/org.kde.kdeconnect   # its panel: cards and tiles
# Toolbar layouts. KDE apps compile their menu/toolbar layout (KXMLGUI .rc) into the program; take that copy,
# change only a toolbar and install it with a higher version (KXMLGUI loads the newest), so the menus always
# stay the ones the installed app ships.
#   Files: Back, Forward, Up, address bar, search.
#   Terminal: no "New tab / Split view / Copy / Paste" toolbars; tabs on top like a classic terminal app.
cat > /tmp/xmlgui.py <<'PYEOF'
import pathlib, re, sys, zlib
component, guiname, rcfile, edit, *binaries = sys.argv[1:]
gui = rf'<gui name="{re.escape(guiname)}" version="(\d+)"'.encode()
def candidates(raw):
    data = memoryview(raw)  # slices without copying
    try:
        from compression import zstd
        for m in re.finditer(rb"\x28\xb5\x2f\xfd", data):
            try: yield zstd.ZstdDecompressor().decompress(data[m.start():m.start() + 4_000_000])
            except Exception: pass
    except ImportError:
        pass
    for m in re.finditer(rb"\x78[\x01\x5e\x9c\xda]", data):
        try: yield zlib.decompressobj().decompress(data[m.start():m.start() + 4_000_000])
        except zlib.error: pass
    m = re.search(gui, raw)
    if m: yield raw[raw.rfind(b"<?xml", 0, m.start()):raw.find(b"</gui>", m.start()) + 6]
# Some apps also embed a phone layout (lower version): the desktop one has the highest version.
found = [c for b in binaries for c in candidates(pathlib.Path(b).read_bytes()) if re.search(gui, c) and b"</gui>" in c]
assert found, f"{component} layout ({rcfile}) not found in {binaries}"
rc = max(found, key=lambda c: int(re.search(gui, c).group(1)))
s = rc[:rc.find(b"</gui>") + 6].decode()
if edit == "files-toolbar":
    m = re.search(r'(<ToolBar[^>]*name="mainToolBar"[^>]*>\s*<text[^<]*</text>)(.*?)(\s*</ToolBar>)', s, re.S)
    assert m and 'name="go_back"' in m.group(2), "Files main toolbar changed upstream"
    # Then the classic View tools: view mode, sort, hidden files, details pane (the filter: Ctrl+I; search sits up top).
    acts = ("go_back", "go_forward", "go_up", "url_navigators", "toggle_search", "-",
            "view_mode", "sort", "show_hidden_files", "show_information_panel")
    s = s[:m.start(2)] + "".join("\n        <Separator />" if a == "-" else f'\n        <Action name="{a}" />' for a in acts) + s[m.end(2):]
    # F3 searches, as it always has. Split view gives the key up, or the two would cancel each other out; it stays in the View menu.
    # Into the block that's there: only the first one counts.
    assert 'name="edit_find" shortcut' not in s and 'name="split_view_menu" shortcut' not in s, "Files shortcuts changed upstream"
    s, n = re.subn(r'(<ActionProperties[^>]*>)', r'\1\n    <Action name="edit_find" shortcut="Ctrl+F; F3"/>\n    <Action name="split_view_menu" shortcut=""/>', s, count=1)
    assert n == 1, "Files has no shortcut block any more"
elif edit in ("hide-toolbars", "terminal-session"):
    s, n = re.subn(r'<ToolBar(?![^>]*hidden=)', '<ToolBar hidden="true"', s)
    assert n, f"no toolbar in {rcfile}"
    if edit == "terminal-session":   # Ctrl+V pastes too (Ctrl+Shift+V keeps working)
        assert 'name="edit_paste"' in s and "<ActionProperties" not in s, "Terminal paste action changed upstream"
        s = s.replace("</gui>", '<ActionProperties scheme="Default">\n'
                      '    <Action name="edit_paste" shortcut="Ctrl+Shift+V; Ctrl+V; Shift+Ins"/>\n</ActionProperties>\n</gui>')
else:
    sys.exit(f"unknown edit {edit}")
s, n = re.subn(r'(<gui[^>]*\bversion=")(\d+)', lambda v: v.group(1) + str(int(v.group(2)) + 1000), s, count=1)
assert n == 1, f"{rcfile}: version not found"
out = pathlib.Path("/usr/share/kxmlgui5", component, rcfile)
out.parent.mkdir(parents=True, exist_ok=True)
out.write_text(s)
PYEOF
python3 /tmp/xmlgui.py dolphin dolphin dolphinui.rc files-toolbar /usr/bin/dolphin
konsole_bins=(/usr/bin/konsole /usr/lib64/libkonsole*.so.*)
python3 /tmp/xmlgui.py konsole konsole konsoleui.rc hide-toolbars "${konsole_bins[@]}"
python3 /tmp/xmlgui.py konsole session sessionui.rc terminal-session "${konsole_bins[@]}"
rm /tmp/xmlgui.py
# Login screen wallpaper.
sed -i 's|/usr/share/wallpapers/Fedora/|/usr/share/wallpapers/Fennek/|g' /usr/lib/plasmalogin/defaults.conf
# Boot splash watermark (bgrt theme reads spinner's images). rm first: the file is hardlinked.
wm=/usr/share/plymouth/themes/spinner/watermark.png
(cd /tmp && magick -background none -density 384 /usr/share/fennek/fennek.svg -resize 72x72 l.png &&
    magick -background none -fill white -font Noto-Sans-Medium -pointsize 44 label:"Fennek OS" t.png &&
    rm -f "$wm" && magick l.png t.png -background none -gravity center +smush 18 +repage -depth 8 "$wm" && rm l.png t.png)
# The splash lives in the initramfs, so rebuild it.
# The newest kernel (a base update can leave an older modules folder next to it).
KVER=$(ls -d /usr/lib/modules/*/vmlinuz | xargs -n1 dirname | xargs -n1 basename | sort -V | tail -1)
for k in /usr/lib/modules/*; do [ "${k##*/}" = "$KVER" ] || [ -e "$k/vmlinuz" ] || rm -rf "$k"; done   # leftovers only
dracut --no-hostonly --kver "$KVER" --reproducible --add ostree -f "/usr/lib/modules/$KVER/initramfs.img"
chmod 0600 "/usr/lib/modules/$KVER/initramfs.img"

# Permissions: everything we ship is 644, except our programs.
(cd "$files" && find . -type f) | while read -r f; do [ -e "/${f#./}" ] || continue; chmod 644 "/${f#./}"; chown root:root "/${f#./}"; done
# Belt and braces: everything we ship belongs to root (a build-context owner would be a local root hole).
(cd "$files" && find . -mindepth 1 -type d) | while read -r d; do chown root:root "/${d#./}"; done
chmod 755 /usr/bin/fennek-* /usr/libexec/fennek-* /usr/lib/NetworkManager/dispatcher.d/90-fennek-everyday-apps /usr/lib/NetworkManager/dispatcher.d/90-fennek-sharing /usr/lib/NetworkManager/dispatcher.d/90-fennek-network-drives
# KWin's data folder: newer releases load scripts from kwin/ again (kwin-wayland/ before). Ours follow KDE's own.
if [ -d /usr/share/kwin/scripts/minimizeall ] && [ ! -d /usr/share/kwin-wayland/scripts/minimizeall ]; then
    for d in /usr/share/kwin-wayland/scripts/fennek*; do
        mv "$d" /usr/share/kwin/scripts/ && ln -s "/usr/share/kwin/scripts/${d##*/}" "$d"
    done
fi

# Hourly home snapshots (ransomware undo), set up on first boot.
systemctl enable fennek-home-snapshots.service snapper-timeline.timer snapper-cleanup.timer

# Firewall: incoming blocked except what the desktop needs (Fedora's default zone opens ports 1025-65535).
sed -i 's/^DefaultZone=.*/DefaultZone=FennekOS/' /etc/firewalld/firewalld.conf

# Sharing a folder: nothing but what you share. Without [homes], a sharing password doesn't open the whole home folder.
# After the include: every share asks for that password (a guest share would need none).
cat >/etc/samba/smb.conf <<'EOF'
[global]
	workgroup = WORKGROUP
	security = user
	passdb backend = tdbsam
	load printers = no
	disable spoolss = yes
	include = /etc/samba/usershares.conf
	usershare allow guests = no
EOF
systemctl enable fennek-sharing-zone.path

# Antivirus: daily definitions, every user's Downloads scanned on arrival.
systemctl enable clamav-freshclam-once.timer
systemctl --global enable fennek-download-guard.service

# Battery: switch to the power-saver profile when unplugged (back to balanced on AC), dim and turn the screen
# off sooner on battery. System-wide PowerDevil defaults, merged (kwriteconfig6), users can still change them.
# Power profiles need a provider (Fedora's default is tuned-ppd); add it if the base has none.
rpm -q tuned-ppd >/dev/null || rpm -q power-profiles-daemon >/dev/null || dnf -y install tuned-ppd
# Screen reader (Super+Ctrl+Enter, like the classic Narrator; Super+Alt+S too): Orca, if the base hasn't got it.
rpm -q orca >/dev/null || dnf -y install orca
pd() { kwriteconfig6 --file /etc/xdg/powerdevilrc --group "$1" --group "$2" --key "$3" "$4"; }
for p in Battery LowBattery; do
    pd "$p" Performance PowerProfile power-saver
    pd "$p" Display DimDisplayWhenIdle true
    pd "$p" Display DimDisplayIdleTimeoutSec 120
    pd "$p" Display TurnOffDisplayWhenIdle true
    pd "$p" Display TurnOffDisplayIdleTimeoutSec 300
done
pd AC Performance PowerProfile balanced
pd AC Display TurnOffDisplayWhenIdle true
pd AC Display TurnOffDisplayIdleTimeoutSec 600
# The power button sleeps, as on a classic laptop (fennek-shortcuts-update: other computers shut down). Held: the full choice.
for p in AC Battery LowBattery; do pd "$p" SuspendAndShutdown PowerButtonAction 1; done
# Critical battery: sleep (open work stays; plug in and continue) instead of shutting down. No hibernation:
# Fedora has no swap partition to hibernate into.
kwriteconfig6 --file /etc/xdg/powerdevilrc --group BatteryManagement --key BatteryCriticalAction 1

# Sign-in screen like the classic desktop. Plasma Login Manager's screens are compiled into the program; SDDM (KDE's
# long-standing login manager) takes QML themes: /usr/share/sddm/themes/fennek. Wayland greeter via KWin.
dnf -y install sddm sddm-wayland-plasma
systemctl disable plasmalogin.service 2>/dev/null || true
systemctl enable -f sddm.service
mkdir -p /etc/sddm.conf.d
cat >/etc/sddm.conf.d/10-fennek.conf <<'EOF'
[Theme]
Current=fennek
CursorTheme=Fennek-Cursors
EOF

# Dual boot: "Restart to Windows" appears when a Windows boot entry exists.
systemctl enable fennek-boot-guard.service fennek-boot-guard-vet.path
systemctl enable fennek-detect-windows.service fennek-windows-scan.service fennek-essential-apps.service fennek-greeter-lang.service

# Instant file search feeds the Start menu / KRunner.
systemctl --global enable fennek-search.service fennek-windows-drives.service fennek-network-drives.service fennek-graphics-check.service fennek-exe-entries.service fennek-taskbars.service fennek-usage.service fennek-update-ready.service fennek-update-ready.path fennek-shortcuts-update.service fennek-app-names.service fennek-backup.timer fennek-power-feedback.service fennek-new-apps.path fennek-new-apps.service

# Classic command names (calc, notepad, control, taskmgr, ncpa.cpl...) for the Run box and the terminal.
for c in $(sed -n 's/^    \([a-z0-9.| ]*\)) .*/\1/p' /usr/libexec/fennek-classic-command | tr -d ' ' | tr '|' ' '); do
    [ -e "/usr/bin/$c" ] || ln -s ../libexec/fennek-classic-command "/usr/bin/$c"
done
# zsh is the default shell for new users, with suggestions + highlighting + Fennek OS aliases.
sed -i 's|^SHELL=.*|SHELL=/bin/zsh|' /etc/default/useradd
# New file + rename, not an in-place append (see replace_file above).
{ cat /etc/zshrc; cat <<'EOF'

# Fennek OS
source /etc/profile.d/fennek-aliases.sh
source /usr/share/fennek/zsh-history.zsh
source /usr/share/fennek/zsh-prompt.zsh
source /usr/share/fennek/zsh-familiar.zsh
source /usr/share/zsh-autosuggestions/zsh-autosuggestions.zsh
source /usr/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
EOF
} > /etc/zshrc.fennek-new && chmod 644 /etc/zshrc.fennek-new && mv /etc/zshrc.fennek-new /etc/zshrc

# Updates: only accept Fennek images signed with our key (public key: /etc/pki/containers/fennek-cosign.pub).
python3 - <<'EOF'
import json, os, pathlib
p = pathlib.Path("/etc/containers/policy.json")
policy = json.loads(p.read_text())
for repo in ("ghcr.io/olexify/fennekos", "ghcr.io/olexify/fennekos-nvidia"):   # both editions, one key
    policy.setdefault("transports", {}).setdefault("docker", {})[repo] = [{
        "type": "sigstoreSigned",
        "keyPath": "/etc/pki/containers/fennek-cosign.pub",
        "signedIdentity": {"type": "matchRepository"},
    }]
tmp = p.with_name(p.name + ".fennek-new")      # new file + rename, never in place
tmp.write_text(json.dumps(policy, indent=2) + "\n")
os.chmod(tmp, 0o644)
os.replace(tmp, p)
EOF

# No telemetry: Fedora's weekly anonymous "countme" install counting (rpm-ostree timer + repo flag).
systemctl mask rpm-ostree-countme.timer rpm-ostree-countme.service
# Daily Fedora repo metadata download (unused on an atomic system: updates come as images) and the
# DNSSEC root-anchor refresh for unbound (not Fennek's resolver): needless connections, battery.
systemctl disable dnf-makecache.timer unbound-anchor.timer 2>/dev/null || true
sed -i 's/^countme=1/countme=0/' /etc/yum.repos.d/*.repo
# Passes other apps' menus to a menu bar at the top of the screen. Fennek has none, and it woke up as often as the
# whole window manager.
systemctl --global mask plasma-gmenudbusmenuproxy.service

# Updates download + stage in background, apply on next normal reboot. Never forced.
systemctl enable rpm-ostreed-automatic.timer
# Store apps update daily too. The x86 base brings this timer; the plain Fedora base (ARM) doesn't: same name here,
# so the pause / metered drop-in (flatpak-system-update.service.d) applies on both.
if [ ! -e /usr/lib/systemd/system/flatpak-system-update.timer ]; then
    cat >/usr/lib/systemd/system/flatpak-system-update.service <<'EOF'
[Unit]
Description=Update Store apps (system-wide Flatpaks)
Wants=network-online.target
After=network-online.target

[Service]
Type=oneshot
ExecStart=/usr/bin/flatpak --system update --noninteractive --assumeyes
EOF
    cat >/usr/lib/systemd/system/flatpak-system-update.timer <<'EOF'
[Unit]
Description=Update Store apps daily

[Timer]
OnBootSec=15min
OnUnitInactiveSec=1d
RandomizedDelaySec=30min
Persistent=true

[Install]
WantedBy=timers.target
EOF
fi
systemctl enable flatpak-system-update.timer

# Fennek's compiled plugins (src/): classic taskbar and desktop right-click menus, Home page for Files.
# Compiled here; the build tools are removed again.
tools=(cmake extra-cmake-modules gcc-c++ libplasma-devel kf6-kcoreaddons-devel kf6-kconfig-devel kf6-kwindowsystem-devel kf6-kdbusaddons-devel
       kf6-kpackage-devel kf6-kservice-devel kf6-kirigami-devel kf6-kio-devel kf6-kcmutils-devel qt6-qtbase-devel qt6-qtdeclarative-devel
       rust cargo 'rust-zbus+default-devel' 'rust-inotify+default-devel' librsvg2-tools xcursorgen cpio patch dnf5-plugins
       wayland-devel plasma-wayland-protocols)
missing=(); for p in "${tools[@]}"; do rpm -q "$p" >/dev/null 2>&1 || missing+=("$p"); done
dnf -y install "${missing[@]}"
for plugin in taskbar-menu desktop-menu ui-scale thispc fennek-app fennek-style fennek-kcm; do
    cmake -S "$files/../src/$plugin" -B "/tmp/$plugin" -DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_BUILD_TYPE=Release
    cmake --build "/tmp/$plugin" -j"$(nproc)"
    cmake --install "/tmp/$plugin"
    rm -rf "/tmp/$plugin"
done
# Rust programs: compiled offline from Fedora's packaged crates (signed RPMs), never from crates.io.
mkdir -p /tmp/cargo-home
cat > /tmp/cargo-home/config.toml <<'EOF'
[source.crates-io]
replace-with = "fedora"
[source.fedora]
directory = "/usr/share/cargo/registry"
[net]
offline = true
EOF
for prog in fennek-search fennek-download-guard fennek-usage; do
    cp -r "$files/../src/$prog" "/tmp/$prog"        # the source mount is read-only; cargo writes Cargo.lock
    rm -f "/tmp/$prog/Cargo.lock"                     # resolve against Fedora's crate versions
    CARGO_HOME=/tmp/cargo-home cargo build --release --manifest-path "/tmp/$prog/Cargo.toml" --target-dir "/tmp/$prog/target"
    dest=/usr/libexec; [ "$prog" = fennek-usage ] && dest=/usr/bin   # usage has a user command
    install -m 755 "/tmp/$prog/target/release/$prog" "$dest/$prog"
    rm -rf "/tmp/$prog"
done
rm -rf /tmp/cargo-home
# The .exe sandbox's system-call filter (src/sandbox-seccomp/make-filter.py): written once here, loaded by
# fennek-run-exe for every sandboxed program. Its generator goes again; the filter is a plain file.
dnf -y install libseccomp-python
python3 "$files/../src/sandbox-seccomp/make-filter.py" /usr/share/fennek/sandbox-seccomp.bpf
dnf -y remove libseccomp-python
# The Clipboard tab's paste (src/fennek-paste): Ctrl+V for the window that had the keyboard.
wayland-scanner client-header /usr/share/plasma-wayland-protocols/fake-input.xml /tmp/fake-input.h
wayland-scanner private-code /usr/share/plasma-wayland-protocols/fake-input.xml /tmp/fake-input.c
gcc -O2 -Wall -I/tmp -o /usr/libexec/fennek-paste "$files/../src/fennek-paste/paste.c" /tmp/fake-input.c -lwayland-client
rm -f /tmp/fake-input.h /tmp/fake-input.c
# Fennek's changes to KDE programs, built from Fedora's own source package of the installed version (signature
# checked); only the changed files are replaced. Their build tools go again right after.
#   from_source PACKAGE PATCHER INSTALLED-FILE:CMAKE-TARGET...
from_source() (
    set -e
    pkg=$1 patcher=$2; shift 2
    first=${1%%:*}
    [ -f "$first" ] || { echo "$pkg: $first moved: revisit $patcher"; exit 1; }
    v=$(rpm -qf --qf '%{VERSION}-%{RELEASE}' "$first")
    rpm -qa --qf '%{NAME}\n' | sort -u > /tmp/rpms-before   # names: an upgrade pulled in by the tools is not "new"
    mkdir -p "/tmp/src-$pkg" && cd "/tmp/src-$pkg"
    # The installed version's source; a fresh update's source may still sit in the testing repo only.
    dnf -y download --srpm "$pkg-$v" || true
    ls "$pkg"-*.src.rpm >/dev/null 2>&1 || dnf -y download --srpm --enablerepo=updates-testing-source "$pkg-$v" || true
    # Or the base is a little behind and the repos only hold a newer one: Fedora's build system keeps every release
    # (signed copies by key id), so nightly security updates don't wait. The signature check below still decides.
    if ! ls "$pkg"-*.src.rpm >/dev/null 2>&1; then
        koji=https://kojipkgs.fedoraproject.org/packages/$pkg/${v%-*}/${v##*-}/data/signed
        for key in $(curl -fsSL --max-time 60 "$koji/" | grep -oE 'href="[0-9a-f]{8}/"' | cut -d'"' -f2); do
            curl -fsSL --max-time 300 -o "$pkg-$v.src.rpm" "$koji/${key}src/$pkg-$v.src.rpm" && break || rm -f "$pkg-$v.src.rpm"
        done
    fi
    srpm=$(ls "$pkg"-*.src.rpm 2>/dev/null) || { echo "$pkg: no source package for the installed $v (revisit when it reaches the repos)"; exit 1; }
    rpm -K "$srpm" | grep -q 'signatures OK' || { echo "$pkg source package: signature not OK"; exit 1; }
    dnf -y builddep "./$srpm"
    rpm2cpio "$srpm" | cpio -idm --quiet
    tar xf "$({ ls ./*.tar.xz 2>/dev/null || ls ./*.tar.gz; } | head -1)"   # .gz only without .xz: plasma-desktop has both
    srcdir=$(find . -maxdepth 1 -mindepth 1 -type d | head -1)
    python3 "$patcher" "$srcdir"
    cmake -S "$srcdir" -B build -DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=OFF
    for ft in "$@"; do
        file=${ft%%:*} target=${ft#*:}
        [ -f "$file" ] || { echo "$pkg: $file moved: revisit $patcher"; exit 1; }
        cmake --build build -j"$(nproc)" --target "$target"
        built=$(find build -name "${file##*/}" -type f | head -1)
        [ -n "$built" ] || { echo "$pkg: patched ${file##*/} not built"; exit 1; }
        install -m 755 "$built" "$file"
    done
    rpm -qa --qf '%{NAME}\n' | sort -u > /tmp/rpms-after
    added=$(comm -13 /tmp/rpms-before /tmp/rpms-after)
    [ -z "$added" ] || dnf -y remove $added
    cd / && rm -rf "/tmp/src-$pkg" /tmp/rpms-before /tmp/rpms-after
)
# Files (Dolphin), src/dolphin-fennek/patch.py: no separator lines between groups, a click on a group's name folds
# it, Home as the start page, details only on purpose (the view library, from dolphin-libs), and the name Files in
# window titles (the program).
sed -i 's/^Icon=.*filelight.*/Icon=fennek-diskusage/' $(grep -lE '^Icon=.*filelight' /usr/share/kio/servicemenus/*.desktop)   # Files' menu: a line icon like its neighbours
from_source dolphin "$files/../src/dolphin-fennek/patch.py" "$(ls /usr/lib64/libdolphinprivate.so.*.* 2>/dev/null | head -1):dolphinprivate" /usr/bin/dolphin:dolphin
# Archives (Ark), src/ark-fennek/patch.py: zip first, a password zip can use ZipCrypto (every computer opens it), and old
# Cyrillic zips (CP866 names) show their real names on a Ukrainian, Russian or Belarusian desktop.
from_source ark "$files/../src/ark-fennek/patch.py" "$(ls /usr/lib64/libkerfuffle.so.*.* 2>/dev/null | head -1):kerfuffle" /usr/lib64/qt6/plugins/kerfuffle/kerfuffle_libzip.so:kerfuffle_libzip /usr/lib64/qt6/plugins/kf6/kfileitemaction/compressfileitemaction.so:compressfileitemaction
# Taskbar, src/taskmanager-fennek/patch.py: "App permissions" in a taskbar button's right-click menu.
from_source plasma-desktop "$files/../src/taskmanager-fennek/patch.py" /usr/lib64/qt6/plugins/plasma/applets/org.kde.plasma.taskmanager.so:org.kde.plasma.taskmanager
# Notification pop-ups, src/notifications-fennek/patch.py: a rounded card with its own frame, even buttons; the volume
# and brightness pop-up is the same card; the taskbar's ^ arrow opens a small grid of icons; USB drives: a card each (DriveCard.qml);
# media player: rounded cover, round Play button.
from_source plasma-workspace "$files/../src/notifications-fennek/patch.py" /usr/lib64/qt6/plugins/plasma/applets/org.kde.plasma.notifications.so:org.kde.plasma.notifications /usr/lib64/qt6/plugins/plasma/applets/org.kde.plasma.systemtray.so:org.kde.plasma.systemtray /usr/lib64/qt6/qml/org/kde/plasma/workspace/osd/libplasmashell_osd.so:plasmashell_osd /usr/lib64/qt6/plugins/plasma/applets/org.kde.plasma.devicenotifier.so:org.kde.plasma.devicenotifier /usr/lib64/qt6/plugins/plasma/applets/org.kde.plasma.mediacontroller.so:org.kde.plasma.mediacontroller
# Network panel, src/network-fennek/patch.py: the networks under a search box, the switches as tiles below them.
from_source plasma-nm "$files/../src/network-fennek/patch.py" /usr/lib64/qt6/plugins/plasma/applets/org.kde.plasma.networkmanagement.so:org.kde.plasma.networkmanagement
# Battery panel: the battery first, the power modes as tiles.
from_source powerdevil "$files/../src/battery-fennek/patch.py" /usr/lib64/qt6/plugins/plasma/applets/org.kde.plasma.battery.so:org.kde.plasma.battery
# Sound panel: every device and app on its own card, the one in use in violet.
from_source plasma-pa "$files/../src/sound-fennek/patch.py" /usr/lib64/qt6/plugins/plasma/applets/org.kde.plasma.volume.so:org.kde.plasma.volume
# Bluetooth panel: a card per device, the switch and "Pair Device" as tiles.
from_source bluedevil "$files/../src/bluetooth-fennek/patch.py" /usr/lib64/qt6/plugins/plasma/applets/org.kde.plasma.bluetooth.so:org.kde.plasma.bluetooth
# Printers panel: a card per printer, the default one in violet; a way to the settings when there's none.
from_source plasma-print-manager "$files/../src/printers-fennek/patch.py" /usr/lib64/qt6/plugins/plasma/applets/org.kde.plasma.printmanager.so:org.kde.plasma.printmanager
# Opening an .exe: always through fennek-run-exe, whichever way it's opened and wherever it lies (src/kio-fennek).
from_source kf6-kio "$files/../src/kio-fennek/patch.py" "$(ls /usr/lib64/libKF6KIOGui.so.*.* 2>/dev/null | head -1):KF6KIOGui"
# Files' sidebar, src/solid-fennek/patch.py: the system's read-only layer isn't a drive (it had no name and was "full").
from_source kf6-solid "$files/../src/solid-fennek/patch.py" "$(ls /usr/lib64/libKF6Solid.so.*.* 2>/dev/null | head -1):KF6Solid"
# Sign-in screen, src/sddm-fennek/patch.py: no more sign-ins that hang for 30 seconds and end a minute later.
from_source sddm "$files/../src/sddm-fennek/patch.py" /usr/bin/sddm-greeter-qt6:sddm-greeter-qt6
# First-run wizard, src/setup-fennek/patch.py: it welcomes to Fennek OS, with its fox and wallpaper.
from_source plasma-setup "$files/../src/setup-fennek/patch.py" /usr/libexec/plasma-setup:plasma-setup
# Start speaks the languages its translations cover (they come as .po, which Plasma can't read): compiled here.
command -v msgfmt >/dev/null || { dnf -y install gettext; added_gettext=1; }
for po in /usr/share/plasma/plasmoids/com.github.zren.tiledmenu/translate/*.po; do
    lang=$(basename "$po" .po)
    mkdir -p "/usr/share/locale/$lang/LC_MESSAGES"
    msgfmt -o "/usr/share/locale/$lang/LC_MESSAGES/plasma_applet_com.github.zren.tiledmenu.mo" "$po"
done
# Fennek's own panel widgets (src/po/<widget>/<lang>.po): each widget's i18n() reads plasma_applet_org.fennek.<widget>.
for po in "$files"/../src/po/*/*.po; do
    widget=$(basename "$(dirname "$po")") lang=$(basename "$po" .po)
    mkdir -p "/usr/share/locale/$lang/LC_MESSAGES"
    msgfmt --check -o "/usr/share/locale/$lang/LC_MESSAGES/plasma_applet_org.fennek.$widget.mo" "$po"
done
# Fennek's own windows (src/po-fennek/<lang>.po): one catalog, "fennek", read through KI18nContext in each window.
for po in "$files"/../src/po-fennek/*.po; do
    lang=$(basename "$po" .po)
    mkdir -p "/usr/share/locale/$lang/LC_MESSAGES"
    msgfmt --check -o "/usr/share/locale/$lang/LC_MESSAGES/fennek.mo" "$po"
done
# Settings in Start search (fennek-search's /settings runner): Settings' catalog as a plain list, only pages that
# exist in this image (optional KDE pages may be missing, e.g. on ARM). One list per language, with the names
# Settings shows (KDE's own for its pages); the English words stay searchable in every list.
python3 - <<'EOF'
import configparser, gettext, glob, json, os, re
src = open("/usr/share/fennek/apps/settings/catalog.js", encoding="utf-8").read()
cats = json.loads(src[src.index("["):src.rindex("]") + 1])
kcms = {os.path.basename(p)[:-3] for p in glob.glob("/usr/lib64/qt6/plugins/plasma/kcms/**/*.so", recursive=True)}
clean = lambda x: re.sub(r"[\t\n]", " ", str(x))

def entry(kcm):
    f = configparser.RawConfigParser(strict=False, delimiters=("=",))
    f.optionxform = str
    f.read(f"/usr/share/applications/{kcm}.desktop", encoding="utf-8")
    return f["Desktop Entry"] if f.has_section("Desktop Entry") else {}

for lang in ("", "uk", "de"):
    tr = gettext.translation("fennek", "/usr/share/locale", [lang]).gettext if lang else str
    rows, kde = [], 0
    for c in cats:
        for i in c["items"]:
            name, desc, keys = i["name"], i.get("desc", ""), i.get("keys", "")
            if "kcm" in i:
                if i.get("optional") and i["kcm"] not in kcms:
                    continue
                target = i["kcm"]
            elif "page" in i:
                target = i["page"]
            else:
                target = "cmd:" + i["cmd"]
            if lang:
                e = entry(i["kcm"]) if "kcm" in i else {}
                keys = " ".join((name, desc, c["name"], keys, e.get(f"X-KDE-Keywords[{lang}]", "")))
                kde += f"Name[{lang}]" in e
                name = e.get(f"Name[{lang}]") or tr(name)
                # KDE's descriptions aren't in these files: the category then, rather than English.
                desc = e.get(f"Comment[{lang}]") or (tr(desc) if desc and tr(desc) != desc else tr(c["name"]))
            rows.append("\t".join(clean(x) for x in (name, target, i.get("icon", ""), desc, tr(c["name"]), keys)))
    open(f"/usr/share/fennek/settings-index{lang and '.' + lang}.tsv", "w", encoding="utf-8").write("\n".join(rows) + "\n")
    print(lang or "en", len(rows), "settings searchable from Start,", kde, "named by KDE")
    if lang and kde < 40:
        raise SystemExit(f"{lang}: KDE's page names not found (moved?)")
EOF
# The compiled parts (right-click menus, Home page) read it too: every word they show must be in it.
python3 - "$files/../src" <<'EOF'
import gettext, pathlib, re, sys
words = {w for f in pathlib.Path(sys.argv[1]).glob("*/*.cpp") for w in re.findall(r'fennekText\("([^"]+)"\)', f.read_text())}
missing = [(lang, w) for lang in ("uk", "de") for w in words
           if w not in gettext.translation("fennek", "/usr/share/locale", [lang])._catalog]
assert len(words) > 12 and not missing, (len(words), missing)
EOF
# Fennek's entries in Start (names, descriptions, search words) come from the same catalog. The English search words stay.
python3 - <<'EOF'
import gettext, pathlib, re
cats = {p.parts[4]: gettext.GNUTranslations(p.open("rb")) for p in sorted(pathlib.Path("/usr/share/locale").glob("*/LC_MESSAGES/fennek.mo"))}
def line(m):
    out = m.group(0)
    for lang, c in cats.items():
        s = c.gettext(m.group(2))
        if s != m.group(2):
            out += f"\n{m.group(1)}[{lang}]={s}" + (m.group(2) if m.group(1) == "Keywords" else "")
    return out
for p in pathlib.Path("/usr/share/applications").glob("fennek-*.desktop"):
    p.write_text(re.sub(r"^(Name|GenericName|Comment|Keywords)=(.+)$", line, p.read_text(encoding="utf-8"), flags=re.M), encoding="utf-8")
EOF
[ -n "${added_gettext:-}" ] && dnf -y remove gettext
# The gettext command stays: Fennek's alerts and update notices (shell and Rust) read the catalog through it.
command -v gettext >/dev/null || dnf -y install gettext-runtime
command -v secret-tool >/dev/null || dnf -y install libsecret   # network drives keep their passwords in the wallet
command -v mount.cifs >/dev/null || dnf -y install cifs-utils
# The time zone map (setup wizard, Date & Time): its background drawn from Natural Earth's Ukraine-view country borders
# (public domain), so Crimea is Ukraine. KDE's own built-in tiles draw it otherwise. src/timezone-map/render.py.
ne=https://raw.githubusercontent.com/nvkelso/natural-earth-vector/ca96624a56bd078437bca8184e78163e5039ad19/geojson/ne_10m_admin_0_countries_ukr.geojson
curl -fsSL --retry 3 --max-time 300 -o /tmp/countries.geojson "$ne"
echo "28a1a17d7327cad576083d5122b867843f957468b1bb11168ded23fd5aea342e  /tmp/countries.geojson" | sha256sum -c -
python3 -c 'import PIL' 2>/dev/null || { dnf -y install python3-pillow; added_pillow=1; }
python3 "$files/../src/timezone-map/render.py" /tmp/countries.geojson /usr/share/fennek/timezone-tiles
[ -n "${added_pillow:-}" ] && dnf -y remove python3-pillow
rm -f /tmp/countries.geojson
python3 - <<'EOF'
import glob, os, pathlib
d = pathlib.Path(glob.glob("/usr/lib*/qt6/qml/org/kde/plasma/workspace/timezoneselector")[0])
p = d / "TimezoneSelector.qml"
s = p.read_text()
old = 'value: ":/plasma-workspace/timezone/offline_tiles"'
assert s.count(old) == 1, "TimezoneSelector.qml changed upstream: revisit the Fennek map tiles"
def put(p, text):
    tmp = p.with_name(p.name + ".fennek-new"); tmp.write_text(text); os.chmod(tmp, p.stat().st_mode & 0o7777); os.replace(tmp, p)
put(p, s.replace(old, 'value: "/usr/share/fennek/timezone-tiles"  // Fennek OS: drawn from Ukraine-view borders'))
# The module also carries a compiled copy and its qmldir prefers it: without "prefer", Qt loads the file above.
q = d / "qmldir"
put(q, "".join(l for l in q.read_text().splitlines(True) if not l.startswith("prefer ")))
EOF
# Syntax check of every Fennek QML file while Qt's tools are here: a typo fails the build, not the desktop.
qmlformat=$(command -v qmlformat || echo /usr/lib64/qt6/bin/qmlformat)
for f in /usr/share/plasma/plasmoids/org.fennek.*/contents/ui/*.qml /usr/share/plasma/plasmoids/com.github.zren.tiledmenu/contents/ui/*.qml /usr/share/fennek/apps/*/*.qml /usr/share/plasma/wallpapers/org.fennek.live/contents/ui/*.qml /usr/share/sddm/themes/fennek/*.qml \
         /usr/share/plasma/look-and-feel/org.fennek.desktop/contents/splash/Splash.qml; do
    "$qmlformat" "$f" >/dev/null || { echo "QML syntax error in $f"; exit 1; }
done
# Fennek pointers (branding/make-cursors.py): rendered at 10 sizes (24 to 96 px, the size list in pointer settings) into the pointer theme Fennek-Cursors;
# shapes it does not draw come from Breeze Light.
csrc=/usr/share/fennek/cursor-src; ctheme=/usr/share/icons/Fennek-Cursors
mkdir -p "$ctheme/cursors" /tmp/cur
while read -r name hx hy frames aliases; do
    : > "/tmp/cur/$name.cfg"
    for size in 24 28 32 36 40 48 56 64 72 96; do
        x=$(awk -v h="$hx" -v s="$size" 'BEGIN { printf "%d", h * s / 32 + 0.5 }')
        y=$(awk -v h="$hy" -v s="$size" 'BEGIN { printf "%d", h * s / 32 + 0.5 }')
        if [ "$frames" = 0 ]; then
            rsvg-convert -w "$size" -h "$size" "$csrc/$name.svg" -o "/tmp/cur/$name-$size.png"
            echo "$size $x $y /tmp/cur/$name-$size.png" >> "/tmp/cur/$name.cfg"
        else
            for i in $(seq -w 0 $((frames - 1))); do
                rsvg-convert -w "$size" -h "$size" "$csrc/$name-$i.svg" -o "/tmp/cur/$name-$size-$i.png"
                echo "$size $x $y /tmp/cur/$name-$size-$i.png 50" >> "/tmp/cur/$name.cfg"
            done
        fi
    done
    xcursorgen "/tmp/cur/$name.cfg" "$ctheme/cursors/$name"
    for a in $aliases; do ln -sf "$name" "$ctheme/cursors/$a"; done
done < "$csrc/cursors.txt"
printf '[Icon Theme]\nName=Fennek\nComment=Fennek OS pointers: the classic shapes, sharp and clean\nInherits=Breeze_Light\n' > "$ctheme/index.theme"
# Pointer settings list Fennek first and alone: the stock pointer themes stay installed (rare shapes and apps that
# ask for them by name still find them) but are hidden from the list, which sorts alphabetically.
for d in /usr/share/icons/*/cursors; do
    t=${d%/cursors}; [ "$t" = "$ctheme" ] && continue
    [ -f "$t/index.theme" ] && ! grep -q '^Hidden=' "$t/index.theme" && sed -i '/^\[Icon Theme\]/a Hidden=true' "$t/index.theme"
done
rm -rf /tmp/cur
[ ${#missing[@]} -eq 0 ] || dnf -y remove "${missing[@]}"
# Home page groups (Drives / Folders / Frequent folders) are MIME types.
# An AppImage counts as a program only by this line, and a program is started without asking anyone what opens it.
for t in vnd.appimage x-iso9660-appimage; do
    sed -i "/<mime-type type=\"application\/$t\">/,/<\/mime-type>/{/<sub-class-of type=\"application\/x-executable\"\/>/d}" /usr/share/mime/packages/freedesktop.org.xml
done
update-mime-database /usr/share/mime
# Panels use it instead of Plasma's own panel menu (new file + rename, see replace_file).
shell=/usr/share/plasma/shells/org.kde.plasma.desktop/contents/defaults
python3 - "$shell" <<'EOF'
import os, sys
p = sys.argv[1]; s = open(p).read()
old = "[Panel][ContainmentActions]\nRightButton;NoModifier=org.kde.contextmenu"
assert old in s, "Plasma shell defaults changed: revisit the taskbar menu"
s = s.replace(old, "[Panel][ContainmentActions]\nRightButton;NoModifier=org.fennek.taskbarmenu")
# Desktop: the classic right-click menu (src/desktop-menu); Ctrl + mouse wheel = the whole display bigger / smaller
# (src/ui-scale).
desk = "[Desktop][ContainmentActions]\nRightButton;NoModifier=org.kde.contextmenu\n"
assert desk in s, "Plasma shell defaults changed: revisit the desktop menu and Ctrl+wheel"
s = s.replace(desk, "[Desktop][ContainmentActions]\nRightButton;NoModifier=org.fennek.desktopmenu\nwheel:Vertical;ControlModifier=org.fennek.uiscale\n")
open(p + ".fennek-new", "w").write(s)
os.chmod(p + ".fennek-new", 0o644); os.replace(p + ".fennek-new", p)
EOF

# Taskbar look: no line over an open button (Start, tray). App buttons: see the Fennek Dark panel theme.
python3 - <<'EOF'
import os
def patch(p, pairs):
    s = open(p).read()
    for old, new in pairs:
        assert s.count(old) == 1, f"{p}: '{old[:50]}' changed: revisit the Fennek taskbar look"
        s = s.replace(old, new)
    open(p + ".fennek-new", "w").write(s); os.chmod(p + ".fennek-new", 0o644); os.replace(p + ".fennek-new", p)

patch("/usr/share/plasma/shells/org.kde.plasma.desktop/contents/applet/CompactApplet.qml", [
    ("opacity: root.plasmoidItem.expanded ? 1 : 0", "opacity: 0   // Fennek OS: no line over an open button"),
])
EOF

# Leave no dnf state behind (bootc lint), and the download settings as the base had them.
dnf clean all
cp /tmp/dnf.conf.orig /etc/dnf/dnf.conf && rm /tmp/dnf.conf.orig
rm -rf /run/dnf /var/log/dnf5.log /var/lib/dnf /var/cache/libdnf5 /var/cache/ldconfig
