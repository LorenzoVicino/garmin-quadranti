"""Small PNG icons for the "Curve" watch face, drawn on a 22 x 22 grid at 4x and scaled down to
ICON pixels for smooth edges.

Usage: uv run --with pillow python tools/make_icons_curve.py curve/resources/drawables
"""

import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw

from curve_geom import ICON

K = 4  # supersampling factor
WHITE = (255, 255, 255, 255)
YELLOW = (255, 214, 10, 255)
CLOUD = (225, 225, 232, 255)
BLUE = (100, 190, 255, 255)


def canvas(w, h):
    img = Image.new("RGBA", (w * K, h * K), (0, 0, 0, 0))
    return img, ImageDraw.Draw(img)


def done(img, w, h):
    return img.resize((w, h), Image.LANCZOS)


def s(*v):
    return [x * K for x in v]


def steps():
    img, d = canvas(22, 22)
    # two shoe prints, the right one a step ahead
    for x0, y0 in ((2, 7), (12, 1)):
        d.ellipse(s(x0, y0, x0 + 8, y0 + 10), fill=WHITE)
        d.ellipse(s(x0 + 1, y0 + 11, x0 + 7, y0 + 15), fill=WHITE)
    return done(img, ICON, ICON)


def energy():
    img, d = canvas(22, 22)
    d.polygon(s(13, 1, 4, 12.5, 10, 12.5, 8, 21, 18, 9, 12, 9, 14, 1), fill=WHITE)
    return done(img, ICON, ICON)


def calories():
    img, d = canvas(22, 22)
    # flame: round base, a tall tip and a smaller tongue on the left, with the inner flame cut out
    pts = arc(11, 15.2, 6.2, 18)
    pts += [(4.8, 12.6), (4.6, 9.8), (5.4, 6.4), (7.0, 8.6), (7.8, 9.4),
            (8.6, 6.4), (10.4, 3.4), (12.8, 0.4),
            (13.4, 3.0), (15.2, 5.6), (17.0, 8.8), (17.4, 12.6), (17.2, 15.2)]
    d.polygon([(x * K, y * K) for x, y in pts], fill=WHITE)
    inner = arc(11, 17.0, 2.6, 10)
    inner += [(8.5, 15.0), (9.6, 12.6), (11.4, 10.6), (11.8, 12.8), (13.3, 14.6), (13.6, 17.0)]
    d.polygon([(x * K, y * K) for x, y in inner], fill=(0, 0, 0, 0))
    return done(img, ICON, ICON)


def arc(cx, cy, r, steps):
    """Lower half circle, right to left."""
    return [(cx + r * math.cos(math.pi * i / steps), cy + r * math.sin(math.pi * i / steps))
            for i in range(steps + 1)]


def sun_shape(d, cx, cy, r, rays=True):
    d.ellipse(s(cx - r, cy - r, cx + r, cy + r), fill=YELLOW)
    if rays:
        for i in range(8):
            a = i * math.pi / 4
            d.line(s(cx + (r + 2) * math.cos(a), cy + (r + 2) * math.sin(a),
                     cx + (r + 4.2) * math.cos(a), cy + (r + 4.2) * math.sin(a)),
                   fill=YELLOW, width=int(1.8 * K))


def cloud_shape(d, x, y, col=CLOUD):
    d.ellipse(s(x, y + 5, x + 9, y + 14), fill=col)
    d.ellipse(s(x + 5, y, x + 16, y + 11), fill=col)
    d.ellipse(s(x + 11, y + 5, x + 20, y + 14), fill=col)
    d.rectangle(s(x + 4.5, y + 8, x + 15.5, y + 14), fill=col)


def sun():
    img, d = canvas(22, 22)
    sun_shape(d, 11, 11, 5)
    return done(img, ICON, ICON)


def partly():
    img, d = canvas(22, 22)
    sun_shape(d, 8, 8, 4.5)
    cloud_shape(d, 2, 7)
    return done(img, ICON, ICON)


def cloud():
    img, d = canvas(22, 22)
    cloud_shape(d, 1, 4)
    return done(img, ICON, ICON)


def rain():
    img, d = canvas(22, 22)
    cloud_shape(d, 1, 0)
    for x in (6, 11, 16):
        d.line(s(x, 16, x - 2, 21), fill=BLUE, width=int(2 * K))
    return done(img, ICON, ICON)


def launcher():
    """54 x 54 icon: the three bars, violet to orange."""
    img, d = canvas(54, 54)
    c1, c2 = (181, 140, 255), (255, 122, 26)
    corner = (30, 26)
    for x, top in ((22, 6), (15, 10), (8, 15)):
        r = corner[0] - x
        pts = [(x, top + i) for i in range(corner[1] - top)]
        pts += [(corner[0] - r * math.cos(a / 20 * math.pi / 2), corner[1] + r * math.sin(a / 20 * math.pi / 2))
                for a in range(21)]
        pts += [(corner[0] + i, corner[1] + r) for i in range(14)]
        for i, (px, py) in enumerate(pts):
            t = i / (len(pts) - 1)
            col = tuple(round(a + (b - a) * t) for a, b in zip(c1, c2)) + (255,)
            d.ellipse(s(px - 2.4, py - 2.4, px + 2.4, py + 2.4), fill=col)
    return done(img, 54, 54)


def main():
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    for name, fn in (("steps", steps), ("energy", energy), ("calories", calories), ("sun", sun),
                     ("partly", partly), ("cloud", cloud), ("rain", rain), ("launcher_icon", launcher)):
        fn().save(out / f"{name}.png")
        print(name)


if __name__ == "__main__":
    main()
