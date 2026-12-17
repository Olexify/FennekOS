#!/usr/bin/env python3
"""Fennek OS: the status icons of the taskbar and the action center, drawn as one family of fine lines.
Signal, volume and battery come in levels, so they are drawn here instead of kept as a hundred files.
Usage: icons.py <folder>"""
import math
import pathlib
import sys

HEAD = ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 16 16" width="16" height="16"><defs>'
        '<style type="text/css" id="current-color-scheme">.ColorScheme-Text{color:#232629;}'
        '.ColorScheme-NegativeText{color:#da4453;}.ColorScheme-NeutralText{color:#f67400;}.ColorScheme-PositiveText{color:#27ae60;}.ColorScheme-Highlight{color:#3daee9;}</style></defs>')


def line(d, opacity=1, ink="Text"):
    return (f'<path class="ColorScheme-{ink}" style="fill:none;stroke:currentColor;stroke-opacity:{opacity};stroke-width:1.1;'
            f'stroke-linecap:round;stroke-linejoin:round" d="{d}"/>')


def fill(d, opacity=0.16, ink="Text"):
    return f'<path class="ColorScheme-{ink}" style="fill:currentColor;fill-opacity:{opacity};stroke:none" d="{d}"/>'


def shape(d):
    return fill(d) + line(d)


def circle(x, y, r):
    return f"M{x + r} {y}A{r} {r} 0 1 1 {x - r} {y} {r} {r} 0 0 1 {x + r} {y}Z"


def box(x, y, w, h, r):
    return (f"M{x + r} {y}H{x + w - r}A{r} {r} 0 0 1 {x + w} {y + r}V{y + h - r}A{r} {r} 0 0 1 {x + w - r} {y + h}"
            f"H{x + r}A{r} {r} 0 0 1 {x} {y + h - r}V{y + r}A{r} {r} 0 0 1 {x + r} {y}Z")


DIM = 0.32
CROSS = line("M11.4 10.9 14.2 13.7M14.2 10.9 11.4 13.7")
ALERT = line("M12.9 9.4V12M12.9 14V14.05", ink="NeutralText")
LOCK = fill(box(11, 11.2, 3.8, 3, 0.7), 1) + line("M11.9 11.2V10.4A1 1 0 0 1 13.9 10.4V11.2")
icons = {}


def add(names, body):
    for n in names.split():
        icons[n] = body


# Sound
speaker = shape("M2 6.3H4.3L7.5 3.5V12.5L4.3 9.7H2Z")
waves = ["M9.6 6.5A2.1 2.1 0 0 1 9.6 9.5", "M11.3 4.8A4.5 4.5 0 0 1 11.3 11.2", "M13 3.2A6.8 6.8 0 0 1 13 12.8"]
for n, lit, ink in (("low", 1, "Text"), ("medium", 2, "Text"), ("high", 3, "Text"), ("high-warning", 3, "NeutralText"), ("high-danger", 3, "NegativeText")):
    add(f"audio-volume-{n}", speaker + "".join(line(w, 1 if i < lit else DIM, ink if i < lit else "Text") for i, w in enumerate(waves)))
add("audio-volume-muted", speaker + line("M10.2 6.3 13.6 9.7M13.6 6.3 10.2 9.7"))
capsule, stand = box(5.8, 1.9, 4.4, 7.6, 2.2), line("M3.6 7.6A4.4 4.4 0 0 0 12.4 7.6M8 12V14.1M5.8 14.1H10.2")
for n, o in (("low", 0.12), ("medium", 0.35), ("high", 0.7)):
    add(f"microphone-sensitivity-{n}", fill(capsule, o) + line(capsule) + stand)
add("microphone-sensitivity-muted", line(capsule) + stand + line("M2.6 2.6 13.4 13.4"))


# Networks
def fan(lit, dot=1):
    s = fill(circle(8, 12.6, 1.1), dot)
    for i, r in enumerate((3.4, 6.3, 9.2)):
        a = r * math.sin(math.pi / 4)
        s += line(f"M{8 - a:.2f} {12.6 - a:.2f}A{r} {r} 0 0 1 {8 + a:.2f} {12.6 - a:.2f}", 1 if i < lit else DIM)
    return s


def bars(lit):
    return "".join(fill(box(2 + 3.2 * i, 10.6 - 2.6 * i, 2.2, 2.8 + 2.6 * i, 0.8), 1 if i < lit else DIM) for i in range(4))


for level, arcs, n in ((0, 0, 0), (20, 1, 1), (40, 2, 2), (60, 2, 3), (80, 3, 4), (100, 3, 4)):
    for name in (f"network-wireless-{level}", f"network-wireless-connected-{level:02d}"):
        add(name, fan(arcs))
        add(name + "-limited", fan(arcs) + ALERT)
        add(name + "-locked", fan(arcs) + LOCK)
    add(f"network-mobile-{level}", bars(n))
add("network-wireless network-wireless-on network-wireless-signal-excellent network-wireless-connected-75", fan(3))
add("network-wireless-signal-good network-wireless-signal-ok network-wireless-connected-50", fan(2))
add("network-wireless-signal-weak network-wireless-connected-25 network-wireless-acquiring", fan(1))
add("network-wireless-available network-wireless-signal-none", fan(0, DIM))
add("network-wireless-disconnected network-wireless-off network-offline network-unavailable", fan(0, DIM) + CROSS)
add("network-limited", fan(3) + ALERT)
add("network-wireless-hotspot", fill(circle(8, 8, 1.2), 1) + line("M5.4 5.4A3.7 3.7 0 0 0 5.4 10.6M10.6 5.4A3.7 3.7 0 0 1 10.6 10.6M3.4 3.4A6.5 6.5 0 0 0 3.4 12.6M12.6 3.4A6.5 6.5 0 0 1 12.6 12.6"))
add("network-mobile-on", bars(4))
add("network-mobile-available", bars(0))
add("network-mobile-off", bars(0) + line("M2.6 2.6 6.4 6.4M6.4 2.6 2.6 6.4"))
top, left, right = box(5.8, 2, 4.4, 3.6, 0.9), box(1.9, 10.2, 4.4, 3.6, 0.9), box(9.7, 10.2, 4.4, 3.6, 0.9)
tree = shape(top) + shape(left) + line("M8 5.6V7.9M4.1 10.2V8.7A.8 .8 0 0 1 4.9 7.9H11.1A.8 .8 0 0 1 11.9 8.7V9")
add("network-wired network-wired-activated network-wired-available", tree + shape(right) + line("M11.9 9V10.2"))
add("network-wired-activated-limited", shape(top) + shape(left) + line("M8 5.6V7.9M4.1 10.2V8.7A.8 .8 0 0 1 4.9 7.9H10") + ALERT)
add("network-wired-activated-locked", tree + LOCK)
add("network-wired-disconnected network-wired-unavailable", line(top, 0.5) + line(left, 0.5) + line("M8 5.6V7.9M4.1 10.2V8.7A.8 .8 0 0 1 4.9 7.9H10.6", 0.5) + CROSS)
add("network-flightmode-on network-flightmode-off", shape("M8 1.7C8.8 1.7 9.2 2.6 9.2 3.6V6.2L14.2 9.2V10.7L9.2 9.3V12L10.9 13.2V14.2L8 13.4 5.1 14.2V13.2L6.8 12V9.3L1.8 10.7V9.2L6.8 6.2V3.6C6.8 2.6 7.2 1.7 8 1.7Z"))
rune = "M5 5.4 10.9 10.6 8 13.3V2.7L10.9 5.4 5 10.6"   # slim, even arms, round joints
arcs = "M3.1 6.2A2.6 2.6 0 0 0 3.1 9.8M12.9 6.2A2.6 2.6 0 0 1 12.9 9.8"   # signal on both sides: a device is connected
add("network-bluetooth network-wireless-bluetooth network-bluetooth-symbolic preferences-system-bluetooth-symbolic", line(rune))
add("network-bluetooth-activated preferences-system-bluetooth-activated-symbolic", line(rune) + line(arcs, 0.75, "Highlight"))
add("network-bluetooth-inactive-symbolic preferences-system-bluetooth-inactive-symbolic", line(rune, 0.45) + line("M3 3 13 13"))

globe = circle(8, 8, 6)
lines = "M2 8H14M8 2C10.2 4 10.7 6 10.7 8S10.2 12 8 14C5.8 12 5.3 10 5.3 8S5.8 4 8 2"
add("fennek-online", shape(globe) + line(lines))
add("fennek-offline", line(globe, 0.5) + line(lines, 0.5) + line("M2.4 2.4 13.6 13.6"))
shield = "M8 1.7 13.2 3.6V7.6C13.2 10.9 11.1 13.2 8 14.4 4.9 13.2 2.8 10.9 2.8 7.6V3.6Z"
add("security-high", shape(shield) + line("M5.7 8 7.4 9.7 10.5 6.4", ink="PositiveText"))
add("security-low", shape(shield) + line("M8 5V8.6M8 10.9V10.95", ink="NeutralText"))

# Media buttons: solid shapes with round corners, Shuffle and Repeat as lines
def solid(d):
    return fill(d, 1) + line(d)


add("media-playback-start media-playback-playing", solid("M5.2 3.6 12.2 8 5.2 12.4Z"))
add("media-playback-pause media-playback-paused", solid(box(4.5, 3.8, 1.9, 8.4, 0.6)) + solid(box(9.6, 3.8, 1.9, 8.4, 0.6)))
add("media-playback-stop media-playback-stopped", solid(box(4.2, 4.2, 7.6, 7.6, 1.2)))
add("media-skip-forward", solid("M3.8 4.4 9.4 8 3.8 11.6Z") + line("M12.4 4V12"))
add("media-skip-backward", solid("M12.2 4.4 6.6 8 12.2 11.6Z") + line("M3.6 4V12"))
add("media-seek-forward", solid("M2.6 5 7 8 2.6 11Z") + solid("M8.8 5 13.2 8 8.8 11Z"))
add("media-seek-backward", solid("M13.4 5 9 8 13.4 11Z") + solid("M7.2 5 2.8 8 7.2 11Z"))
add("media-playlist-shuffle", line("M2 4.6H4.2C7.4 4.6 7.8 11.4 11 11.4H13.8M2 11.4H4.2C5.4 11.4 6.2 10.5 6.8 9.4M8.4 6.6C9 5.5 9.8 4.6 11 4.6H13.8M12 2.8 13.8 4.6 12 6.4M12 9.6 13.8 11.4 12 13.2"))
repeat = line("M2.8 7.6V6.6A2 2 0 0 1 4.8 4.6H13.2M11.4 2.8 13.2 4.6 11.4 6.4M13.2 8.4V9.4A2 2 0 0 1 11.2 11.4H2.8M4.6 9.6 2.8 11.4 4.6 13.2")
add("media-playlist-repeat", repeat)
add("media-playlist-repeat-song", repeat + line("M7.3 7.2 8.3 6.6V9.5"))

# Battery
bolt = "M8.6 2.6 4.9 8.6H7.5L6.6 13.4 10.6 7.2H7.9Z"
for level in range(0, 101, 10):
    frame = line(box(1.7, 4.4, 11.4, 7.2, 1.9)) + line("M14.7 7V9")
    ink = "NegativeText" if level <= 10 else "Text"
    charge = box(3, 5.7, max(1.6, 8.8 * level / 100), 4.6, 0.8) if level else ""
    names = f"battery-{level:03d}" + (" battery-full" if level == 100 else "")
    add(names, frame + (fill(charge, 1, ink) if charge else ""))
    add(" ".join(n + "-charging" for n in names.split()), line(box(1.7, 4.4, 11.4, 7.2, 1.9), 0.6) + line("M14.7 7V9", 0.6) + (fill(charge, 0.4) if charge else "") + fill(bolt, 1))
add("battery-profile-powersave power-profile-power-saver-symbolic", fill("M4 11.3C3.2 6.4 6.6 3 13.5 2.7 13.7 9.2 10.4 12.7 5.6 11.6Z") + line("M4 11.3C3.2 6.4 6.6 3 13.5 2.7 13.7 9.2 10.4 12.7 5.6 11.6M2.6 13.8C4 10.3 6.3 8 9.6 6.5"))
add("battery-profile-performance power-profile-performance-symbolic", shape("M9.1 1.8 3.5 9.2H7.6L6.9 14.2 12.5 6.8H8.4Z"))
gauge = "M3.6 12.6A6 6 0 1 1 12.4 12.6"
add("battery-profile-balanced speedometer power-profile-balanced-symbolic", fill(gauge + "Z") + line(gauge + "M8 8.6 10.7 5.9"))

# The action center and the clock
dome = "M3 11.5C4.2 10.4 4.4 9.2 4.4 7.1A3.6 3.6 0 0 1 11.6 7.1C11.6 9.2 11.8 10.4 13 11.5Z"
clapper = line("M6.6 13.5A1.6 1.6 0 0 0 9.4 13.5M8 3.4V2.3")
add("notifications notification-inactive", shape(dome) + clapper)
add("notification-active", fill(dome, 0.4) + line(dome) + clapper + fill(circle(12.6, 3.6, 2), 1, "NegativeText"))
add("notifications-disabled notification-disabled", line(dome) + clapper + line("M2.4 2.6 13.6 13.8"))
moon = "M11.9 10.4A5 5 0 1 1 5.9 4 4.1 4.1 0 0 0 11.9 10.4Z"
add("redshift-status-on", shape(moon) + line("M11.4 2.2V5.4M9.8 3.8H13M13.6 6.6V8M12.9 7.3H14.3"))
add("redshift-status-off", line(moon, 0.5) + line("M2.4 2.6 13.6 13.8"))


def sun(r, rays):
    s = shape(circle(8, 8, r))
    return s + line("".join(f"M{8 + (r + 1.9) * math.cos(k * math.pi / 4):.2f} {8 + (r + 1.9) * math.sin(k * math.pi / 4):.2f}"
                            f"L{8 + (r + 1.9 + rays) * math.cos(k * math.pi / 4):.2f} {8 + (r + 1.9 + rays) * math.sin(k * math.pi / 4):.2f}" for k in range(8)))


add("brightness-high video-display-brightness redshift-status-day", sun(2.9, 1.5))
add("brightness-low", sun(2.2, 0.05))
add("camera-photo", shape("M5.3 4.4 6.3 2.9H9.7L10.7 4.4H12.4A1.7 1.7 0 0 1 14.1 6.1V11.5A1.7 1.7 0 0 1 12.4 13.2H3.6A1.7 1.7 0 0 1 1.9 11.5V6.1A1.7 1.7 0 0 1 3.6 4.4Z") + line(circle(8, 8.7, 2.4)))
add("configure-symbolic", line("M2.2 5H8M12 5H13.8M2.2 11H4M8 11H13.8") + shape(circle(10, 5, 1.9)) + shape(circle(6, 11, 1.9)))
add("klipper-symbolic", shape(box(3.2, 3.2, 9.6, 10.8, 1.7)) + line("M6 3.2V2.9A1 1 0 0 1 7 1.9H9A1 1 0 0 1 10 2.9V3.2A1 1 0 0 1 9 4.4H7A1 1 0 0 1 6 3.2ZM5.8 7.6H10.2M5.8 10.4H8.8"))
add("view-calendar-symbolic", fill("M2.2 6.4H13.8V4.9A1.7 1.7 0 0 0 12.1 3.2H3.9A1.7 1.7 0 0 0 2.2 4.9Z", 0.3) + line(box(2.2, 3.2, 11.6, 10.6, 1.7) + "M2.2 6.6H13.8M5.2 1.9V4.2M10.8 1.9V4.2M5.2 9.2H5.25M8 9.2H8.05M10.8 9.2H10.85M5.2 11.4H5.25M8 11.4H8.05"))
add("preferences-system-time-symbolic", shape(circle(8, 8, 6)) + line("M8 4.4V8L10.4 9.6"))
add("printer-symbolic", line("M4.6 6V2.2H11.4V6M4.6 11.4H3.5A1.4 1.4 0 0 1 2.1 10V7.4A1.4 1.4 0 0 1 3.5 6H12.5A1.4 1.4 0 0 1 13.9 7.4V10A1.4 1.4 0 0 1 12.5 11.4H11.4M11.7 8.2H11.75") + shape("M4.6 9.6H11.4V13.8H4.6Z"))
add("dialog-password", shape(circle(5.2, 10.8, 3)) + line("M7.4 8.6 13.6 2.4M11 5 13 7M12.6 3.4 13.9 4.7"))
add("fennek-activity", shape(box(1.9, 3, 12.2, 10, 1.8)) + line("M4 8.6H5.9L7.3 5.6 9 10.6 10.3 8.6H12"))   # Ctrl+Alt+Del > Task Manager
# The desktop's and the taskbar's right-click menus
add("fennek-display", shape(box(1.9, 2.8, 12.2, 8, 1.7)) + line("M8 10.8V13.4M5.4 13.4H10.6"))
add("fennek-terminal", shape(box(1.9, 2.8, 12.2, 10.4, 1.8)) + line("M4.6 6 6.6 8 4.6 10M8.2 10.2H11.2"))
add("fennek-personalize", shape("M8 1.9A6.1 6.1 0 1 0 8 14.1C9.5 14.1 9.6 12.9 9.1 12.1 8.5 11.1 9.1 10 10.3 10H12A2.1 2.1 0 0 0 14.1 7.9C14.1 4.5 11.4 1.9 8 1.9Z") + line("M5 8.6H5.05M5.7 5.6H5.75M8.5 4.5H8.55M11.1 6.3H11.15"))
add("fennek-lock", shape(box(3.4, 7, 9.2, 6.8, 1.7)) + line("M5.4 7V4.9A2.6 2.6 0 0 1 10.6 4.9V7M8 9.8V11"))
add("device-notifier", shape("M4.6 6.5H11.4V12.3A1.7 1.7 0 0 1 9.7 14H6.3A1.7 1.7 0 0 1 4.6 12.3Z") + line("M5.9 6.5V2.1H10.1V6.5M7.2 4.3H7.25M8.8 4.3H8.85"))
for n in ("kdeconnect-tray", "kdeconnect-tray-symbolic"):
    add(n, shape(box(4.4, 1.6, 7.2, 12.8, 1.7)) + line("M7.2 12.1H8.8"))
# Bluetooth devices and their batteries (Breeze has no battery icon for headphones at all: a blank page), Connect / Disconnect
cups = shape(box(1.9, 8.6, 2.9, 5, 1.3)) + shape(box(11.2, 8.6, 2.9, 5, 1.3)) + line("M2.5 8.7V7.9A5.5 5.5 0 0 1 13.5 7.9V8.7")
for n, body in (("audio-headphones", cups), ("audio-headset", cups + line("M12.7 13.6A2 2 0 0 1 10.7 14.8H8.6")),
                ("input-mouse", shape(box(4, 1.9, 8, 12.2, 4)) + line("M8 4.6V6.6")),
                ("input-keyboard", shape(box(1.5, 4, 13, 8, 1.7)) + line("M4.2 6.7H4.25M6.7 6.7H6.75M9.2 6.7H9.25M11.7 6.7H11.75M5.4 9.5H10.6")),
                ("input-gaming", shape("M4.9 4.4H11.1A3.4 3.4 0 0 1 14.4 7.2L14.8 10.4A1.8 1.8 0 0 1 11.6 11.7L10.5 10.2H5.5L4.4 11.7A1.8 1.8 0 0 1 1.2 10.4L1.6 7.2A3.4 3.4 0 0 1 4.9 4.4Z") + line("M5.5 6.1V8.5M4.3 7.3H6.7M10.2 7.9H10.25M11.7 6.6H11.75")),
                ("phone", shape(box(4.4, 1.6, 7.2, 12.8, 1.7)) + line("M7.2 12.1H8.8")),
                ("tablet", shape(box(2.4, 1.6, 11.2, 12.8, 1.7)) + line("M7.2 12.1H8.8"))):
    add(f"{n}-symbolic {n}-battery", body)
halves = line("M6.4 4.8H5A3.2 3.2 0 0 0 5 11.2H6.4M9.6 4.8H11A3.2 3.2 0 0 1 11 11.2H9.6")
add("network-connect-symbolic", halves + line("M5.8 8H10.2"))
add("network-disconnect-symbolic", halves + line("M6 2.2 10 13.8"))

# Files and menus: Copy, Paste, Delete, New, Open, Save, the views...
board = shape(box(3.2, 3.2, 9.6, 10.8, 1.7)) + line("M6 3.2V2.9A1 1 0 0 1 7 1.9H9A1 1 0 0 1 10 2.9V3.2A1 1 0 0 1 9 4.4H7A1 1 0 0 1 6 3.2Z")
add("edit-paste", board + line("M8 6.8V11.2M6.2 9.6 8 11.4 9.8 9.6"))
add("edit-copy", shape(box(5.4, 5.4, 8.4, 8.4, 1.6)) + line("M3.6 10.6A1.4 1.4 0 0 1 2.2 9.2V3.8A1.6 1.6 0 0 1 3.8 2.2H9.2A1.4 1.4 0 0 1 10.6 3.6"))
add("edit-cut", shape(circle(4.2, 11.9, 1.9)) + shape(circle(11.8, 11.9, 1.9)) + line("M5.2 10.3 10.8 2.2M10.8 10.3 5.2 2.2"))
add("edit-delete", shape("M3.8 4.6H12.2L11.5 12.7A1.5 1.5 0 0 1 10 14H6A1.5 1.5 0 0 1 4.5 12.7Z") + line("M2.4 4.6H13.6M6 4.6V3.2A1.1 1.1 0 0 1 7.1 2.1H8.9A1.1 1.1 0 0 1 10 3.2V4.6M6.7 7.4V11.2M9.3 7.4V11.2"))
add("edit-rename", line("M7.4 4.4H3.5A1.6 1.6 0 0 0 1.9 6V10A1.6 1.6 0 0 0 3.5 11.6H7.4M12.2 4.4H12.5A1.6 1.6 0 0 1 14.1 6V10A1.6 1.6 0 0 1 12.5 11.6H12.2M9.8 2.4V13.6M8.4 2.4H11.2M8.4 13.6H11.2M4.4 8H6.6"))
add("document-edit", shape("M2.9 13.1 3.5 10.3 10.8 3A1.56 1.56 0 0 1 13 5.2L5.7 12.5Z") + line("M9.4 4.4 11.6 6.6"))
add("edit-undo", line("M5.6 2.8 2.8 5.6 5.6 8.4M3 5.6H9.4A3.8 3.8 0 0 1 9.4 13.2H5"))
add("edit-redo", line("M10.4 2.8 13.2 5.6 10.4 8.4M13 5.6H6.6A3.8 3.8 0 0 0 6.6 13.2H11"))
add("edit-select-all", shape(box(2.4, 2.4, 11.2, 11.2, 1.8)) + line("M5.2 8.2 7.2 10.2 10.9 6"))
folder = "M1.9 4.6A1.5 1.5 0 0 1 3.4 3.1H6L7.6 4.7H12.6A1.5 1.5 0 0 1 14.1 6.2V11.4A1.5 1.5 0 0 1 12.6 12.9H3.4A1.5 1.5 0 0 1 1.9 11.4Z"
add("folder-new", shape(folder) + line("M8 6.9V10.7M6.1 8.8H9.9"))
add("document-open document-open-folder", shape("M4.6 7.2H14.4L12.9 12A1.3 1.3 0 0 1 11.7 12.9H2.9Z") + line("M2.9 12.9A1.2 1.2 0 0 1 1.9 11.7V4.6A1.5 1.5 0 0 1 3.4 3.1H6L7.6 4.7H11.1A1.5 1.5 0 0 1 12.6 6.2V7.2"))
page = shape("M3.4 3.4A1.5 1.5 0 0 1 4.9 1.9H9.2L12.6 5.3V12.6A1.5 1.5 0 0 1 11.1 14.1H4.9A1.5 1.5 0 0 1 3.4 12.6Z") + line("M9.2 1.9V4.2A1.1 1.1 0 0 0 10.3 5.3H12.6")
add("document-new", page + line("M8 7.7V11.5M6.1 9.6H9.9"))
add("document-properties", page + line("M5.8 8.2H10.2M5.8 10.8H8.6"))
disk = shape("M2.4 3.9A1.5 1.5 0 0 1 3.9 2.4H10.9L13.6 5.1V12.1A1.5 1.5 0 0 1 12.1 13.6H3.9A1.5 1.5 0 0 1 2.4 12.1Z") + line("M5 2.4V5.6H9.6V2.4M4.8 13.6V9.2H11.2V13.6")
add("document-save", disk)
add("document-save-as", disk + line("M6.7 11.4H9.3"))
add("document-print", icons["printer-symbolic"])
add("document-share", line("M5.6 7.1 10.2 4.5M5.6 8.9 10.2 11.5") + "".join(shape(circle(x, y, 1.8)) for x, y in ((4, 8), (11.8, 3.6), (11.8, 12.4))))
add("bookmark-new bookmarks", shape("M4.4 3.4A1.5 1.5 0 0 1 5.9 1.9H10.1A1.5 1.5 0 0 1 11.6 3.4V14L8 11 4.4 14Z"))
add("pin window-pin", shape("M5.6 2.2H10.4L9.9 6.4 12 9H4L6.1 6.4Z") + line("M8 9V13.8"))
eye = "M1.7 8C3.2 5.2 5.4 3.8 8 3.8S12.8 5.2 14.3 8C12.8 10.8 10.6 12.2 8 12.2S3.2 10.8 1.7 8Z"
add("view-visible", shape(eye) + line(circle(8, 8, 2)))
add("view-hidden", line(eye, 0.6) + line(circle(8, 8, 2), 0.6) + line("M2.6 2.6 13.4 13.4"))
add("document-revert", line("M3.1 10.2A5.6 5.6 0 1 0 3.6 4.6L2.4 6M2.3 2.9V6.1H5.5M8 4.9V8.1L10.3 9.5"))
add("security-medium", shape(shield) + line("M6.5 6.3A1.6 1.6 0 1 1 8.8 7.7C8.2 8 8 8.3 8 8.9M8 11V11.05"))
add("system-run", shape(box(2, 2.8, 12, 10.4, 1.8)) + solid("M6.6 5.6 10.4 8 6.6 10.4Z"))
add("download", line("M8 2.3V9.7M5 6.9 8 9.9 11 6.9M2.6 10.4V12A1.6 1.6 0 0 0 4.2 13.6H11.8A1.6 1.6 0 0 0 13.4 12V10.4"))
add("list-add", line("M8 2.8V13.2M2.8 8H13.2"))
add("view-more-symbolic", "".join(fill(circle(x, 8, 1.1), 1) for x in (3.5, 8, 12.5)))
add("edit-reset", icons["edit-undo"])
add("fennek-diskusage", shape("M7 3.1A5.8 5.8 0 1 0 12.9 9H7Z") + line("M9.4 1.9A5.2 5.2 0 0 1 14.1 6.6H9.4Z"))
crate = shape(box(1.9, 2.6, 12.2, 3.2, 1)) + shape("M3 5.8H13V11.9A1.5 1.5 0 0 1 11.5 13.4H4.5A1.5 1.5 0 0 1 3 11.9Z")
add("archive-insert", crate + line("M6.5 8.4H9.5"))
add("archive-extract", crate + line("M8 11.6V8M6.4 9.4 8 7.8 9.6 9.4"))
add("view-list-icons", "".join(shape(box(x, y, 4.8, 4.8, 1.2)) for x in (2.2, 9) for y in (2.2, 9)))
add("view-list-details", "".join(shape(box(2, y, 2.6, 2.6, 0.7)) + line(f"M7 {y + 1.3}H14") for y in (2.2, 6.7, 11.2)))
add("view-list-tree", shape(box(2, 2, 3, 3, 0.8)) + line("M3.5 5V12.4H6.6M3.5 7.8H6.6M7.4 3.5H14M9 7.8H14M9 12.4H14"))
add("view-preview", shape(box(1.9, 2.8, 12.2, 10.4, 1.7)) + line("M2.4 11.6 5.8 8 8.4 10.6 10.4 8.8 13.6 11.6M10.6 5.8H10.65"))
add("view-sort view-sort-ascending", line("M4.6 3V13M2.6 11 4.6 13 6.6 11M9 4H11M9 8H12.4M9 12H13.8"))
add("view-sort-descending", line("M4.6 3V13M2.6 11 4.6 13 6.6 11M9 4H13.8M9 8H12.4M9 12H11"))
add("go-home", shape("M2.4 7.4 8 2.4 13.6 7.4M3.8 6.2V12.2A1.4 1.4 0 0 0 5.2 13.6H10.8A1.4 1.4 0 0 0 12.2 12.2V6.2") + line("M6.6 13.6V9.6H9.4V13.6"))
window = shape(box(1.9, 2.8, 12.2, 10.4, 1.7))
add("window-new", window + line("M2 5.4H14M8 7.2V11.4M5.9 9.3H10.1"))
add("tab-new", line("M1.9 12.4H14.1") + shape("M3.2 12.4V5.2A1.6 1.6 0 0 1 4.8 3.6H11.2A1.6 1.6 0 0 1 12.8 5.2V12.4") + line("M8 6.1V9.9M6.1 8H9.9"))
glass = shape(circle(6.9, 6.9, 4.7)) + line("M10.4 10.4 13.9 13.9")
add("zoom-in", glass + line("M6.9 5V8.8M5 6.9H8.8"))
add("zoom-out", glass + line("M5 6.9H8.8"))
add("mail-reply-sender", line("M6.4 3.8 2.6 7.6 6.4 11.4M2.6 7.6H9.4A4 4 0 0 1 13.4 11.6V12.4"))
add("dialog-messages", shape("M3.7 2.7H12.3A1.8 1.8 0 0 1 14.1 4.5V9.3A1.8 1.8 0 0 1 12.3 11.1H7.6L4.6 13.8V11.1H3.7A1.8 1.8 0 0 1 1.9 9.3V4.5A1.8 1.8 0 0 1 3.7 2.7Z") + line("M5 5.8H11M5 8.2H9"))

if __name__ == "__main__":
    out = pathlib.Path(sys.argv[1])
    for n, body in icons.items():
        for name in {n, n.removesuffix("-symbolic") + "-symbolic"}:
            (out / f"{name}.svg").write_text(HEAD + body + "</svg>\n", newline="\n")
    print(len(icons), "status icons drawn")
