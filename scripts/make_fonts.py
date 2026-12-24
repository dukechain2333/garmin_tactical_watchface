#!/usr/bin/env python3
"""Build the watch face's bitmap fonts.

The Instinct 2X has a 1-bit 176x176 display and its smallest system font is
23 px tall, which is far too large for a ten-field layout.  This script turns
the public-domain X11 "misc-fixed" bitmap fonts (assets/bdf/*.bdf) plus a few
hand-drawn icons into the BMFont (.fnt + .png) pairs the Connect IQ resource
compiler expects.

Usage:  python3 scripts/make_fonts.py [--preview out.png]

Outputs resources/fonts/{lbl,val,ico}.{fnt,png} and resources/fonts/fonts.xml.
"""
import argparse
import os

from PIL import Image

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
BDF_DIR = os.path.join(ROOT, "assets", "bdf")
OUT_DIR = os.path.join(ROOT, "resources", "fonts")


# --------------------------------------------------------------------------
# BDF reader
# --------------------------------------------------------------------------
class Glyph:
    """One glyph: a tight bitmap plus placement relative to the line box."""

    def __init__(self, code, rows, xoff, yoff, adv):
        self.code = code
        self.rows = rows          # list of strings of '#'/'.'
        self.xoff = xoff          # pixels right of the pen position
        self.yoff = yoff          # pixels below the top of the line box
        self.adv = adv            # pen advance

    @property
    def w(self):
        return len(self.rows[0]) if self.rows else 0

    @property
    def h(self):
        return len(self.rows)


def read_bdf(path):
    """Return (ascent, descent, {code: Glyph}) with glyph bitmaps cropped tight."""
    ascent = descent = 0
    glyphs = {}
    cur = None
    in_bitmap = False
    with open(path, "r", encoding="latin-1") as f:
        for line in f:
            p = line.split()
            if not p:
                continue
            k = p[0]
            if k == "FONT_ASCENT":
                ascent = int(p[1])
            elif k == "FONT_DESCENT":
                descent = int(p[1])
            elif k == "STARTCHAR":
                cur = {"rows": []}
                in_bitmap = False
            elif cur is not None and k == "ENCODING":
                cur["code"] = int(p[1])
            elif cur is not None and k == "DWIDTH":
                cur["adv"] = int(p[1])
            elif cur is not None and k == "BBX":
                cur["bbx"] = [int(v) for v in p[1:5]]
            elif k == "BITMAP":
                in_bitmap = True
            elif k == "ENDCHAR":
                w, h, xo, yo = cur["bbx"]
                rows = []
                for hexrow in cur["rows"]:
                    bits = bin(int(hexrow, 16))[2:].zfill(len(hexrow) * 4)[:w]
                    rows.append("".join("#" if b == "1" else "." for b in bits))
                top = ascent - (yo + h)
                glyphs[cur["code"]] = crop(Glyph(cur["code"], rows, xo, top, cur["adv"]))
                cur = None
                in_bitmap = False
            elif in_bitmap and cur is not None:
                cur["rows"].append(k)
    return ascent, descent, glyphs


def crop(g):
    """Trim empty rows/columns so the atlas and the runtime copy stay small."""
    rows = g.rows
    if not rows or not any("#" in r for r in rows):
        return Glyph(g.code, [], 0, 0, g.adv)
    top = 0
    while "#" not in rows[top]:
        top += 1
    bottom = len(rows)
    while "#" not in rows[bottom - 1]:
        bottom -= 1
    rows = rows[top:bottom]
    left = min(r.index("#") for r in rows if "#" in r)
    right = max(r.rindex("#") for r in rows if "#" in r) + 1
    rows = [r[left:right] for r in rows]
    return Glyph(g.code, rows, g.xoff + left, g.yoff + top, g.adv)


# --------------------------------------------------------------------------
# Hand-drawn icons.  Each icon is addressed by a plain ASCII letter so the
# Monkey C side can draw it with dc.drawText(..., "A", ...).
# The icon font shares the value font's metrics (14 px line, 10 px caps that
# start 2 px below the top of the line box), so icons sit on the same baseline.
# --------------------------------------------------------------------------
ICON_LINE_HEIGHT = 14
ICON_BASE = 12
ICON_CAP_TOP = 2

ICONS = {
    # sunrise: sun on the horizon, arrow up
    "A": """
......#......
.....###.....
....#.#.#....
......#......
.............
....#####....
...#######...
..#########..
.............
#############
""",
    # sunset: sun on the horizon, arrow down
    "B": """
......#......
....#.#.#....
.....###.....
......#......
.............
....#####....
...#######...
..#########..
.............
#############
""",
    # altitude: mountain with a second, lower peak
    "C": """
....#......
...###.....
...###.....
..#####.#..
..####.###.
.####.####.
.###.#####.
###.#######
##.########
###########
""",
    # pressure tendency arrows
    "D": """
....#....
...###...
..#####..
.#######.
#########
...###...
...###...
...###...
...###...
""",
    "E": """
..#######
...######
....#####
...######
..###.###
.###...##
###.....#
##.......
#........
""",
    "F": """
....#....
....##...
....###..
########.
#########
########.
....###..
....##...
....#....
""",
    "G": """
#........
##.......
###.....#
.###...##
..###.###
...######
....#####
...######
..#######
""",
    "H": """
...###...
...###...
...###...
...###...
#########
.#######.
..#####..
...###...
....#....
""",
    # charging bolt
    "I": """
...##
..##.
.##..
#####
..##.
.##..
##...
#....
""",
    # legend under the moon-phase bar: new, first quarter, full, last quarter
    "J": """
..###..
.#...#.
#.....#
#.....#
#.....#
.#...#.
..###..
""",
    "K": """
..###..
.#.###.
#..####
#..####
#..####
.#.###.
..###..
""",
    "L": """
..###..
.#####.
#######
#######
#######
.#####.
..###..
""",
    "M": """
..###..
.###.#.
####..#
####..#
####..#
.###.#.
..###..
""",
}


def icon_glyphs():
    out = {}
    for ch, art in ICONS.items():
        rows = [r for r in art.strip("\n").split("\n")]
        width = max(len(r) for r in rows)
        rows = [r.ljust(width, ".") for r in rows]
        # centre the icon vertically on the 10 px cap box
        yoff = ICON_CAP_TOP + (10 - len(rows)) // 2
        out[ord(ch)] = Glyph(ord(ch), rows, 0, yoff, width + 2)
    return out


# --------------------------------------------------------------------------
# BMFont writer
# --------------------------------------------------------------------------
def write_bmfont(name, line_height, base, glyphs):
    """Pack glyphs into a single-row-wrapped atlas and write name.fnt / name.png."""
    atlas_w = 128
    x = y = 0
    row_h = 0
    placed = []
    for code in sorted(glyphs):
        g = glyphs[code]
        w, h = max(g.w, 1), max(g.h, 1)
        if x + w > atlas_w:
            x = 0
            y += row_h + 1
            row_h = 0
        placed.append((g, x, y))
        x += w + 1
        row_h = max(row_h, h)
    atlas_h = 1
    while atlas_h < y + row_h + 1:
        atlas_h *= 2

    img = Image.new("L", (atlas_w, atlas_h), 0)
    px = img.load()
    for g, gx, gy in placed:
        for r, row in enumerate(g.rows):
            for c, bit in enumerate(row):
                if bit == "#":
                    px[gx + c, gy + r] = 255
    img.save(os.path.join(OUT_DIR, name + ".png"))

    lines = [
        'info face="%s" size=%d bold=0 italic=0 charset="" unicode=1 stretchH=100 smooth=0 aa=1 '
        "padding=0,0,0,0 spacing=1,1 outline=0" % (name, line_height),
        "common lineHeight=%d base=%d scaleW=%d scaleH=%d pages=1 packed=0 alphaChnl=1 redChnl=0 "
        "greenChnl=0 blueChnl=0" % (line_height, base, atlas_w, atlas_h),
        'page id=0 file="%s.png"' % name,
        "chars count=%d" % len(placed),
    ]
    for g, gx, gy in placed:
        lines.append(
            "char id=%d x=%d y=%d width=%d height=%d xoffset=%d yoffset=%d xadvance=%d page=0 chnl=15"
            % (g.code, gx, gy, max(g.w, 1), max(g.h, 1), g.xoff, g.yoff, g.adv)
        )
    with open(os.path.join(OUT_DIR, name + ".fnt"), "w") as f:
        f.write("\n".join(lines) + "\n")
    return len(placed), atlas_w, atlas_h


def tighten(glyphs, chars, side=1):
    """Give narrow punctuation a proportional advance instead of a full cell."""
    for ch in chars:
        g = glyphs.get(ord(ch))
        if g is None:
            continue
        if g.w == 0:                       # space
            g.adv = side * 2 + 2
        else:
            g.xoff = side
            g.adv = g.w + side * 2


def subset(glyphs, chars):
    return {ord(c): glyphs[ord(c)] for c in chars if ord(c) in glyphs}


ASCII_UPPER = "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
DIGITS = "0123456789"

# label font: units and captions (6x10, 7 px caps)
LBL_CHARS = " " + DIGITS + ASCII_UPPER + "abcdefghijklmnopqrstuvwxyz" + "+-.:%/<>" + "\u00b0"
# value font: the numbers people actually read (7x14 bold, 10 px caps)
VAL_CHARS = " " + DIGITS + ASCII_UPPER + "+-.:%/<>" + "\u00b0"


def build():
    os.makedirs(OUT_DIR, exist_ok=True)
    report = []

    asc, desc, g = read_bdf(os.path.join(BDF_DIR, "6x10.bdf"))
    lbl = subset(g, LBL_CHARS)
    tighten(lbl, " .:")
    report.append(("lbl",) + write_bmfont("lbl", asc + desc, asc, lbl))

    asc, desc, g = read_bdf(os.path.join(BDF_DIR, "7x14B.bdf"))
    val = subset(g, VAL_CHARS)
    tighten(val, " .:")
    report.append(("val",) + write_bmfont("val", asc + desc, asc, val))

    report.append(("ico",) + write_bmfont("ico", ICON_LINE_HEIGHT, ICON_BASE, icon_glyphs()))

    with open(os.path.join(OUT_DIR, "fonts.xml"), "w") as f:
        f.write(
            "<!-- Generated by scripts/make_fonts.py - do not edit by hand. -->\n"
            "<fonts>\n"
            '    <font id="Lbl" filename="lbl.fnt" />\n'
            '    <font id="Val" filename="val.fnt" />\n'
            '    <font id="Ico" filename="ico.fnt" />\n'
            "</fonts>\n"
        )
    for name, count, w, h in report:
        print("%s: %d glyphs, atlas %dx%d" % (name, count, w, h))
    return {"lbl": lbl, "val": val, "ico": icon_glyphs()}


def preview(fonts, path):
    """Render a specimen sheet (4x) so glyph edits can be checked by eye."""
    scale = 4
    samples = [
        ("lbl", "UTC+8 hPa m ft d MOON 0123456789 99% 275\u00b0"),
        ("val", "07:33 16:53 WED 23 DEC 1013 -1.2 +0.4 1234"),
        ("ico", "ABCDEFGHIJKLM"),
    ]
    width = 330
    img = Image.new("L", (width, 60), 0)
    px = img.load()
    y = 2
    for name, text in samples:
        x = 2
        for ch in text:
            g = fonts[name].get(ord(ch))
            if g is None:
                continue
            for r, row in enumerate(g.rows):
                for c, bit in enumerate(row):
                    if bit == "#" and 0 <= x + g.xoff + c < width and 0 <= y + g.yoff + r < 60:
                        px[x + g.xoff + c, y + g.yoff + r] = 255
            x += g.adv
        y += 18
    img.resize((width * scale, 60 * scale), Image.NEAREST).save(path)
    print("preview:", path)


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--preview", help="also write a 4x specimen sheet to this PNG path")
    args = ap.parse_args()
    built = build()
    if args.preview:
        preview(built, args.preview)
