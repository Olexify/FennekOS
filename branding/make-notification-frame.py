#!/usr/bin/python3
"""The card behind notification pop-ups: rounded, finely outlined, with a soft shadow (a KSvg frame).
Only pop-ups use it (src/notifications-fennek). It lies in Plasma's fallback theme, so every theme finds it, in its
own colours.   python branding/make-notification-frame.py [system_files]"""
import pathlib, sys

R, C, M = 12, 13, 14          # corner radius, corner piece, space inside the card
E, DY, A = 24, 6, 0.32        # the shadow: how far, how much lower, how dark
T, W = E + R, 32              # a shadow piece also reaches under the rounded corner; W = the middle pieces
FILL = 'class="ColorScheme-Background" fill="currentColor"'
LINE = 'class="ColorScheme-Text" fill="currentColor" fill-opacity="0.14"'
out, defs = [], []


def rect(x, y, w, h, style, id=""):
    return f'<rect {id and f"id={chr(34)}{id}{chr(34)} "}x="{x}" y="{y}" width="{w}" height="{h}" {style}/>'


for v, y, sy in (("top", 0, 1), ("bottom", 2 * C + W, -1)):      # corners, mirrored from the top left one
    for h, x, sx in (("left", 0, 1), ("right", 2 * C + W, -1)):
        p = lambda a, b: f"{x + sx * a},{y + sy * b}"
        s, t = (0, 1) if sx * sy > 0 else (1, 0)
        full = f"M{p(C, 0)} L{p(R, 0)} A{R},{R} 0 0 {s} {p(0, R)} L{p(0, C)} L{p(C, C)} Z"
        ring = f"M{p(C, 0)} L{p(R, 0)} A{R},{R} 0 0 {s} {p(0, R)} L{p(0, C)} L{p(1, C)} L{p(1, R)} A{R-1},{R-1} 0 0 {t} {p(R, 1)} L{p(C, 1)} Z"
        out += [f'<g id="{v}{h}"><path d="{full}" {FILL}/><path d="{ring}" {LINE}/></g>', f'<path id="mask-{v}{h}" d="{full}"/>']
far = C + W
for n, box, line in (("top", (C, 0, W, C), (C, 0, W, 1)), ("bottom", (C, far, W, C), (C, far + C - 1, W, 1)),
                     ("left", (0, C, C, W), (0, C, 1, W)), ("right", (far, C, C, W), (far + C - 1, C, 1, W))):
    out += [f'<g id="{n}">{rect(*box, FILL)}{rect(*line, LINE)}</g>', rect(*box, "", "mask-" + n)]
out += [rect(C, C, W, W, FILL, "center"), rect(C, C, W, W, "", "mask-center")]

S = 100                       # the shadow pieces lie below the card in the file
stops = ""
for i in range(13):           # full under the card, gone at the far edge, without a visible end
    s = 1 - i / 12
    stops += f'<stop offset="{i / 12:.3f}" stop-color="#000" stop-opacity="{A * s * s * (3 - 2 * s):.4f}"/>'
a, b, c, d = T, T + W, S + T, S + T + W     # where the middle starts and ends
for n, box, at in (("topleft", (0, S), (a, c)), ("topright", (b, S), (b, c)), ("bottomleft", (0, d), (a, d)), ("bottomright", (b, d), (b, d))):
    defs.append(f'<radialGradient id="g-{n}" gradientUnits="userSpaceOnUse" cx="{at[0]}" cy="{at[1]}" r="{T}">{stops}</radialGradient>')
    out.append(rect(*box, T, T, f'fill="url(#g-{n})"', "shadow-" + n))
for n, box, v in (("top", (a, S, W, T), (0, c, 0, S)), ("bottom", (a, d, W, T), (0, d, 0, d + T)),
                  ("left", (0, c, T, W), (a, 0, 0, 0)), ("right", (b, c, T, W), (b, 0, b + T, 0))):
    defs.append(f'<linearGradient id="g-{n}" gradientUnits="userSpaceOnUse" x1="{v[0]}" y1="{v[1]}" x2="{v[2]}" y2="{v[3]}">{stops}</linearGradient>')
    out.append(rect(*box, f'fill="url(#g-{n})"', "shadow-" + n))
out.append(rect(a, c, W, W, f'fill="#000" fill-opacity="{A}"', "shadow-center"))
for n, w, h in (("top", 2, M), ("bottom", 2, M), ("left", M, 2), ("right", M, 2)):
    out.append(rect(200, 0, w, h, "", f"hint-{n}-margin"))
for n, w, h in (("top", 2, E - DY), ("bottom", 2, E + DY), ("left", E, 2), ("right", E, 2)):
    out.append(rect(240, 0, w, h, "", f"shadow-hint-{n}-margin"))

f = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else "system_files") / "usr/share/plasma/desktoptheme/default/fennek/notification.svg"
f.parent.mkdir(parents=True, exist_ok=True)
f.write_text(f'''<svg xmlns="http://www.w3.org/2000/svg" width="300" height="{d + T}" viewBox="0 0 300 {d + T}">
<!-- made by branding/make-notification-frame.py -->
<defs><style type="text/css" id="current-color-scheme">.ColorScheme-Text {{ color:#232629; }} .ColorScheme-Background {{ color:#eff0f1; }}</style>
{chr(10).join(defs)}</defs>
{chr(10).join(out)}
</svg>
''', encoding="utf-8", newline="\n")
print("notification frame ok")
