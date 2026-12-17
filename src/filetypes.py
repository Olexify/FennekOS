#!/usr/bin/env python3
"""Fennek OS: icons for kinds of files: a coloured page with a folded corner and a white sign, so files read differently
from apps (rounded tiles) and folders. Each kind is drawn once; every file type name KDE's icon set knows is linked to
its kind. The colours follow the folders: pictures violet, music pink, videos orange, documents blue.
Usage: filetypes.py <KDE's mimetypes folder> <Fennek's scalable folder>"""
import pathlib
import re
import sys

PAGE = "M18 4h21l14 14v36a6 6 0 0 1-6 6H18a6 6 0 0 1-6-6V10a6 6 0 0 1 6-6z"
LINES = '<path d="M22 31h20M22 39h20M22 47h12"/>'
# kind: (top colour, bottom colour, sign, the type names it stands for). The first that matches wins.
KINDS = {
    "pdf": ("#ff7d72", "#d93a3a", '<path d="M19.500 46V31h3a4 4 0 0 1 0 8.500h-3M29.500 31v15h1.500a7.500 7.500 0 0 0 0-15zM44.500 31h-5v15M39.500 38.500h4"/>', r"-pdf|viewpdf|postscript|viewps|djvu|dvi$"),
    "sheet": ("#4fce8b", "#1f9a5c", '<path class="s" d="M21 29h22v20H21z"/><path d="M21 36h22M21 42.500h22M29 29v20"/>', r"excel|spreadsheet|calc|xls|xlt|gnumeric|\.chart|quattro|applix-s|text-csv|siag"),
    "slides": ("#ffb454", "#ea7f1c", '<path class="s" d="M20 28h24v15H20z"/><path d="M32 43v6M26 50h12M28 38v-3M32 38v-6M36 38v-4"/>', r"powerpoint|presentation|impress|\.p[po]tx?$"),
    "font": ("#8794ac", "#55617a", '<path d="M22 49l10-22 10 22M25.500 42h13"/>', r"font"),
    "key": ("#3fc7bd", "#16897f", '<circle class="s" cx="27" cy="43" r="5.500"/><path d="M31 39l11-11M37 33l4 4"/>', r"pgp|pkcs|pkix|certificate|x509|pem-key|encrypted|kleopatra|vpn"),
    "calendar": ("#ff8b7a", "#e0503f", '<path class="s" d="M21 30h22v19H21z"/><path d="M21 36h22M27 26.500v5M37 26.500v5"/>', r"calendar"),
    "contact": ("#4cc3d9", "#1b87a6", '<circle class="s" cx="32" cy="33" r="5"/><path d="M22 49c1-6 5-8 10-8s9 2 10 8"/>', r"vcard|contact|address-book|text-directory"),
    "mail": ("#6db3ff", "#3272de", '<path class="s" d="M20 30h24v18H20z"/><path d="M20 31l12 9 12-9"/>', r"^message|mail|outlook|news"),
    "subtitles": ("#8794ac", "#55617a", '<path class="s" d="M20 29h24v19H20z"/><path d="M25 37h5M34 37h5M25 43h9M38 43h1"/>', r"subrip|-srt|microdvd|mpsub|subviewer|text-x-ssa|vtt|sami"),
    "book": ("#c99a78", "#8d5a3a", '<path class="s" d="M32 31c-3-3-7-3-12-3v18c5 0 9 0 12 3 3-3 7-3 12-3V28c-5 0-9 0-12 3zM32 31v18"/>', r"epub|fictionbook|fb2|-chm|mobipocket|audiobook"),
    "document": ("#6aa9ff", "#2f6fe0", LINES, r"word|writer|office.*text|opendocument\.text|libreoffice-.*(text|master)|abiword|rtf|office-document|\.do[ct]x?$|lyx|scribus|publisher|onenote|infopath|sxw|mswrite|formula|\.math|kontour|xmind|^odf|text-master"),
    "image": ("#b48cff", "#7a4be0", '<path class="s" d="M20 28h24v21H20z"/><circle cx="27" cy="34.500" r="2"/><path d="M21 47l8-7 5 4 4-4 6 6"/>', r"^image|drawing|graphics|illustrator|krita|\.draw|visio|wmf|-tgif|dicom|marble"),
    "audio": ("#ff86b3", "#df4382", '<path d="M28 46V30l13-3v16"/><circle class="s" cx="24.500" cy="46" r="3.500"/><circle class="s" cx="37.500" cy="43" r="3.500"/>', r"^audio|podcast|application-ogg|x-cda|audacity|lilypond|text-xmcd|vnd\.abc"),
    "video": ("#ff9c6b", "#e65a35", '<path class="s" d="M26 28.500v19a1 1 0 0 0 1.500.9l15-9.500a1 1 0 0 0 0-1.700l-15-9.600a1 1 0 0 0-1.500.9z"/>', r"^video|realmedia|flash|mplayer|kdenlive|^uri-"),
    "package": ("#a893ff", "#6a4fe0", '<path class="s" d="M32 26l11 5.500v12L32 49l-11-5.500v-12z"/><path d="M21 31.500L32 37l11-5.500M32 37v12"/>', r"debian|x-deb|rpm$|flatpak|appimage|snap$|android|xpinstall|extension|extpack|fonts-package|app-bundle"),
    "archive": ("#e0b978", "#b07a34", '<path class="s" d="M21 28h22v6H21z"/><path d="M23 34v15h18V34M29 40h6"/>', r"zip|-tar|rar$|7z|compress|archive|lha|lzop|arj|x-ace|x-arc$|x-ar$|zoo|cpio|-tzo|-jar|package-x|squashfs|binhex|macbinary|xz-pkg|ms-wim|x-pak|tarz"),
    "disk": ("#a5aebd", "#6d7889", '<circle class="s" cx="32" cy="38" r="11"/><circle cx="32" cy="38" r="3"/>', r"disk|-iso|-cue$|k3b|^virtualbox|[-.]rom$|it87"),
    "database": ("#4cc3d9", "#1b87a6", '<path class="s" d="M22 31v14c0 2.500 4.500 4.500 10 4.500s10-2 10-4.500V31"/><ellipse cx="32" cy="31" rx="10" ry="4"/><path d="M22 38c0 2.500 4.500 4.500 10 4.500S42 40.500 42 38"/>', r"sql|database|access|kexi"),
    "web": ("#5cc8ff", "#2587d8", '<circle class="s" cx="32" cy="38" r="11"/><path d="M21 38h22M32 27c-7 7-7 15 0 22M32 27c7 7 7 15 0 22"/>', r"html|-atom|rss|web-template|wap\.wml|mswinurl|mimearchive|opml|kml"),
    "download": ("#5fd08a", "#22a05a", '<path d="M32 27v15M25.500 36l6.500 6.500 6.500-6.500M22 49h20"/>', r"bittorrent|partial|kgetlist|-nzb|metalink"),
    "shortcut": ("#8fa8ff", "#5570e0", '<path d="M24 47c0-8 5-12 16-12M34 28.500l7 6.500-7 6.500"/>', r"ms-shortcut|x-desktop$|shortcut"),
    "script": ("#5f6b82", "#333c4f", '<path d="M22 31l7 6-7 6M33 46h9"/>', r"script$|perl|python|ruby|x-tcl|x-lua|x-awk|-php|gdscript|dockerfile|makefile|cmake|-m4$"),
    "code": ("#7f8cf5", "#4b55c4", '<path d="M27 31l-7 7 7 7M37 31l7 7-7 7"/>', r"json|xml|xsl|toml|java|src$|hdr$|-css|s[ac]ss|rust|csharp|x-go$|haskell|kotlin|scala|pascal|-nim|-qml|-r$|-sql|-po$|gettext|linguist|xliff|patch|diff|fortran|-tex$|texinfo|bibtex|sgml|-dtd|relaxng|rdf|adasrc|hex|ldif|designer|qt\.resource|godot|spec$|install|xsd|typst|theme|plasma|kcsrc"),
    "program": ("#8794ac", "#55617a", '<circle class="s" cx="32" cy="38" r="5"/><path d="M32 27v5M32 44v5M21 38h5M38 38h5M24.500 30.500l3 3M36.500 42.500l3 3M39.500 30.500l-3 3M27.500 42.500l-3 3"/>', r"executable|sharedlib|x-object|x-core|octet-stream|bytecode|nsplugin|msdownload"),
    "text": ("#9fb0c9", "#64779a", LINES, r"^text|troff|zerosize"),
    "file": ("#b4bdcb", "#7b8799", "", r"."),
}
# Not a file, or drawn elsewhere.
SKIP = r"^inode|^none$|x-smb-"


def svg(top, bottom, sign):
    return f'''<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64"><defs><linearGradient id="t" x1=".15" y1="0" x2=".85" y2="1"><stop offset="0" stop-color="{top}"/><stop offset="1" stop-color="{bottom}"/></linearGradient><linearGradient id="rim" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity=".5"/><stop offset=".4" stop-color="#fff" stop-opacity=".06"/><stop offset="1" stop-color="#000" stop-opacity=".14"/></linearGradient></defs><path d="{PAGE}" transform="translate(0 1.200)" fill-opacity=".16"/><path d="{PAGE}" fill="url(#t)"/><path d="{PAGE}" fill="none" stroke="url(#rim)"/><path d="M39 4l14 14H43a4 4 0 0 1-4-4z" fill="#fff" fill-opacity=".5"/><g fill="none" stroke="#fff" stroke-width="3" stroke-linecap="round" stroke-linejoin="round">{sign.replace('class="s"', 'fill="#fff" fill-opacity=".28"')}</g></svg>
'''.replace(".500", ".5").replace(".200", ".2").replace(".600", ".6").replace(".700", ".7")


def kind(name):
    return next(k for k, v in KINDS.items() if re.search(v[3], name))


def main(names_from, scalable):
    out = pathlib.Path(scalable, "mimetypes")
    out.mkdir(parents=True, exist_ok=True)
    for k, (top, bottom, sign, _) in KINDS.items():
        (out / f"fennek-file-{k}.svg").write_text(svg(top, bottom, sign))
    drawn = {p.name for d in ("apps", "devices", "places") for p in pathlib.Path(scalable, d).glob("*.svg")}
    for p in sorted(pathlib.Path(names_from).glob("*.svg")):
        if p.name in drawn or re.search(SKIP, p.stem) or p.stem.endswith("-symbolic"):
            continue
        link = out / p.name
        link.unlink(missing_ok=True)
        link.symlink_to(f"fennek-file-{kind(p.stem)}.svg")


if __name__ == "__main__":
    main(*sys.argv[1:])
