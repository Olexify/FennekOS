#!/usr/bin/python3
"""Sliders, switches, round selectors and progress bars in the taskbar's panels (sound, network, battery...), drawn
like the app style's (src/fennek-style): a 6-pixel track, a white knob, a clear ring around what isn't chosen.
build.sh copies them into the light panel theme too; both take their colours from the theme. The violet is the focus
colour: the selection colour turns pale in the light look once somebody has switched looks.
  python branding/make-controls-svg.py [system_files]"""
import pathlib, sys

OUT = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else "system_files") / "usr/share/plasma/desktoptheme/fennek-dark/widgets"
HEAD = """<svg xmlns="http://www.w3.org/2000/svg" width="{0}" height="{1}" viewBox="0 0 {0} {1}">
<!-- made by branding/make-controls-svg.py -->
<defs><style type="text/css" id="current-color-scheme">.ColorScheme-Text{{color:#fcfcfc}}.ColorScheme-ButtonFocus{{color:#8a63d2}}.ColorScheme-HighlightedText{{color:#ffffff}}</style>
<linearGradient id="pearl" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff"/><stop offset="1" stop-color="#e4e4ea"/></linearGradient></defs>
"""


def ink(a, c="Text"):
    return f'class="ColorScheme-{c}" fill="currentColor" fill-opacity="{a}"'


def line(a, w, c="Text"):
    return f'class="ColorScheme-{c}" fill="none" stroke="currentColor" stroke-opacity="{a}" stroke-width="{w}"'


def bar(prefix, x, y, style, r=3, m=4):
    """A round-ended track in the nine pieces a KSvg frame wants."""
    a, b, e = r, r + m, 2 * r + m
    p = {"topleft": f"M{a},{a}V0A{r},{r} 0 0 0 0,{a}Z", "topright": f"M{b},{a}H{e}A{r},{r} 0 0 0 {b},0Z",
         "bottomright": f"M{b},{b}V{e}A{r},{r} 0 0 0 {e},{b}Z", "bottomleft": f"M{a},{b}H0A{r},{r} 0 0 0 {a},{e}Z",
         "top": f"M{a},0h{m}v{r}h-{m}Z", "bottom": f"M{a},{b}h{m}v{r}h-{m}Z", "left": f"M0,{a}h{r}v{m}h-{r}Z",
         "right": f"M{b},{a}h{r}v{m}h-{r}Z", "center": f"M{a},{a}h{m}v{m}h-{m}Z"}
    return "".join(f'<path id="{prefix}-{n}" transform="translate({x},{y})" d="{d}" {style}/>\n' for n, d in p.items())


def part(id, x, size, body):
    """A round piece; the empty square keeps its middle where the control puts it."""
    h = size / 2
    return f'<g id="{id}" transform="translate({x},40)"><rect width="{size}" height="{size}" fill="#000" fill-opacity="0"/>{body.replace("@", f"{chr(34)}{h}{chr(34)}")}</g>\n'


def hint(id, w, h):
    return f'<rect id="{id}" x="0" y="80" width="{w}" height="{h}" fill="#000" fill-opacity="0"/>\n'


def knob(r, dot=0):
    return f'<circle cx=@ cy=@ r="{r}" fill="url(#pearl)"/>' + (f'<circle cx=@ cy=@ r="{dot}" {ink(1, "ButtonFocus")}/>' if dot else "")


def ring(r, w, a=1, c="ButtonFocus"):
    return f'<circle cx=@ cy=@ r="{r}" {line(a, w, c)}/>'


def shade(r, h):
    return "".join(f'<circle cx=@ cy="{h + 0.8}" r="{r + g}" fill="#000" fill-opacity="0.2"/>' for g in (1, 0.4))


def write(name, w, body):
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / name).write_text(HEAD.format(w, 110) + body + "</svg>\n", encoding="utf-8", newline="\n")


TRACK, DONE = ink(0.2), ink(1, "ButtonFocus")
s = bar("groove", 0, 0, TRACK) + bar("groove-highlight", 20, 0, DONE) + hint("hint-tile-center", 4, 4) + hint("hint-handle-size", 18, 18)
for i, way in enumerate(("horizontal", "vertical")):
    for j, (n, body) in enumerate((("handle", knob(8, 3.6)), ("shadow", shade(8, 12)), ("hover", ring(9.5, 3, 0.4)), ("focus", ring(10, 2)))):
        s += part(f"{way}-slider-{n}", (i * 4 + j) * 30, 24, body)
write("slider.svg", 240, s)

write("bar_meter_horizontal.svg", 60, bar("bar-inactive", 0, 0, TRACK) + bar("bar-active", 20, 0, DONE) + hint("hint-tile-center", 4, 4) + hint("hint-bar-size", 6, 6))

s = hint("hint-bar-size", 42, 22) + hint("hint-stretch-borders", 4, 4)
R = 11
L, M = f"M{R},0A{R},{R} 0 0 0 {R},{2 * R}", f"M{R},0.5A{R - 0.5},{R - 0.5} 0 0 0 {R},{2 * R - 0.5}"
for k, (n, fill, edge) in enumerate((("inactive", ink(0.12), 0.45), ("active", DONE, 0))):
    for side, at in (("left", f"translate({k * 60},0)"), ("right", f"translate({k * 60 + 2 * R + 4},0) scale(-1,1)")):
        s += f'<g id="{n}-{side}" transform="{at}"><path d="{L}Z" {fill}/>' + (f'<path d="{M}" {line(edge, 1)}/>' if edge else "") + "</g>\n"
    s += f'<g id="{n}-center" transform="translate({k * 60 + R},0)"><rect width="4" height="{2 * R}" {fill}/>' + (
        f'<rect width="4" height="1" {ink(edge)}/><rect y="{2 * R - 1}" width="4" height="1" {ink(edge)}/>' if edge else "") + "</g>\n"
for j, (n, body) in enumerate((("handle", knob(7)), ("handle-hover", knob(7.6)), ("handle-pressed", knob(6.6)), ("handle-shadow", shade(7, 12)), ("handle-focus", ring(9, 2, 1, "Text")))):
    s += part(n, j * 30, 24, body)
write("switch.svg", 160, s)

s = hint("hint-size", 18, 18)
for j, (n, body) in enumerate((("normal", f'<circle cx=@ cy=@ r="7.5" {ink(0.06)}/>' + ring(7.5, 1.4, 0.6, "Text")), ("shadow", ""),
                               ("checked", f'<circle cx=@ cy=@ r="8.2" {DONE}/>'), ("symbol", f'<circle cx=@ cy=@ r="3.2" {ink(1, "HighlightedText")}/>'),
                               ("hover", ring(8.4, 1.6)), ("focus", ring(10, 1.6)))):
    s += part(n, j * 30, 24, body)
write("radiobutton.svg", 180, s)
print("panel controls ok")
