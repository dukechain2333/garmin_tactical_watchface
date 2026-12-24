#!/usr/bin/env python3
"""Generate the 1-bit launcher icon (a compass reticle) for the watch face.

Usage: python3 scripts/make_icon.py
Writes resources/drawables/launcher_icon.png (62x62, the Instinct 2X icon size).
"""
import math
import os
from PIL import Image, ImageDraw

SIZE = 62
SCALE = 8  # supersample, then threshold back down to a crisp 1-bit image


def main():
    n = SIZE * SCALE
    img = Image.new("L", (n, n), 0)
    d = ImageDraw.Draw(img)
    c = n / 2.0

    # outer ring
    r_out = 29 * SCALE
    r_in = 26 * SCALE
    d.ellipse([c - r_out, c - r_out, c + r_out, c + r_out], fill=255)
    d.ellipse([c - r_in, c - r_in, c + r_in, c + r_in], fill=0)

    # cardinal ticks (E, S, W) and intercardinal dots
    for deg in (90, 180, 270):
        a = math.radians(deg)
        x1, y1 = c + math.sin(a) * 19 * SCALE, c - math.cos(a) * 19 * SCALE
        x2, y2 = c + math.sin(a) * 26 * SCALE, c - math.cos(a) * 26 * SCALE
        d.line([x1, y1, x2, y2], fill=255, width=3 * SCALE)
    for deg in (45, 135, 225, 315):
        a = math.radians(deg)
        x, y = c + math.sin(a) * 22 * SCALE, c - math.cos(a) * 22 * SCALE
        d.ellipse([x - 1.5 * SCALE, y - 1.5 * SCALE, x + 1.5 * SCALE, y + 1.5 * SCALE], fill=255)

    # needle: solid north half, outlined south half
    north = [(c, c - 22 * SCALE), (c - 7 * SCALE, c), (c + 7 * SCALE, c)]
    south = [(c, c + 22 * SCALE), (c - 7 * SCALE, c), (c + 7 * SCALE, c)]
    d.polygon(north, fill=255)
    d.polygon(south, fill=255)
    inner = [(c, c + 16 * SCALE), (c - 4 * SCALE, c + 2 * SCALE), (c + 4 * SCALE, c + 2 * SCALE)]
    d.polygon(inner, fill=0)

    # pivot
    d.ellipse([c - 2.5 * SCALE, c - 2.5 * SCALE, c + 2.5 * SCALE, c + 2.5 * SCALE], fill=0)

    small = img.resize((SIZE, SIZE), Image.LANCZOS).point(lambda v: 255 if v >= 128 else 0)
    out = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 255))
    out.paste(Image.new("RGBA", (SIZE, SIZE), (255, 255, 255, 255)), (0, 0), small)

    here = os.path.dirname(os.path.abspath(__file__))
    dest = os.path.join(here, "..", "resources", "drawables", "launcher_icon.png")
    out.save(os.path.normpath(dest))
    print("wrote", os.path.normpath(dest))


if __name__ == "__main__":
    main()
