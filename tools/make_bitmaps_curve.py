"""Pre-drawn bitmaps for the "Curve" watch face, one set per colour theme:

- bars<t>.png: the three bars completely filled, smooth gradient along each bar, soft edges;
  the watch face covers the empty part with the grey track.
- hours/h<t>_<d>.png: each hour digit with its top-to-bottom gradient and white outline.

The gradients are dithered to the 16-bit colours of the screen, so they show no bands.
Also writes resources/drawables/bitmaps.xml, source/CurveGlyphs.mc (offsets, advances, ids) and
source/CurveLayout.mc (the numbers of curve_geom.py for the watch face and its touch areas).

Usage: uv run --with pillow python tools/make_bitmaps_curve.py   (after make_fonts_curve.py)
"""

import json
import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

import curve_geom as g
from curve_geom import (BARS, BARS_BOX, GRAD_TOP, HALF, THEMES, TIME_SIZE, band_polygon, lerp, parts, point,
                        seconds_color, track_color)
from make_fonts_curve import DIGITS, SLANT, glyph

ROOT = Path(__file__).resolve().parent.parent
CURVE = ROOT / "curve"
DRAW = CURVE / "resources/drawables"
K = 4


def dither565(img):
    """Floyd-Steinberg to 5/6/5 bits per channel; transparent pixels are left alone."""
    w, h = img.size
    rgba = img.mode == "RGBA"
    src = list(img.get_flattened_data() if hasattr(img, "get_flattened_data") else img.getdata())
    buf = [[float(c) for c in p[:3]] for p in src]
    levels = (31, 63, 31)
    out = []
    for i in range(w * h):
        x, y = i % w, i // w
        if rgba and src[i][3] == 0:
            continue
        old = buf[i]
        new = [round(min(255.0, max(0.0, old[k])) * levels[k] / 255) * 255 / levels[k] for k in range(3)]
        buf[i] = new
        for dx, dy, f in ((1, 0, 7 / 16), (-1, 1, 3 / 16), (0, 1, 5 / 16), (1, 1, 1 / 16)):
            xx, yy = x + dx, y + dy
            if 0 <= xx < w and yy < h:
                j = yy * w + xx
                if not (rgba and src[j][3] == 0):
                    for k in range(3):
                        buf[j][k] += (old[k] - new[k]) * f
    for i, p in enumerate(src):
        rgb = tuple(round(v) for v in buf[i])
        out.append(rgb + (p[3],) if rgba else rgb)
    res = Image.new(img.mode, img.size)
    res.putdata(out)
    return res


def bars_bitmap(c1, c2):
    big = Image.new("RGB", (390 * K, 390 * K), (0, 0, 0))
    d = ImageDraw.Draw(big)
    step = 0.5
    for bar in BARS:
        total = parts(bar)[3]
        h = HALF
        for i in range(math.ceil(total / step)):
            s0, s1 = i * step, min(total, (i + 1) * step + 0.25)
            col = lerp(c1, c2, (s0 + step / 2) / total)
            d.polygon([(px * K, py * K) for px, py in band_polygon(bar, s0, s1, h)], fill=col)
        for s, col in ((0, c1), (total, c2)):
            px, py = point(bar, s)
            d.ellipse([(px - h) * K, (py - h) * K, (px + h) * K, (py + h) * K], fill=col)
    small = big.resize((390, 390), Image.LANCZOS)
    return dither565(small.crop(BARS_BOX))


def hour_digit(font, ch, c1, c2):
    ascent = font.getmetrics()[0]
    fill, fx, fy, adv = glyph(font, ch, SLANT, 2, "fill")
    ring, rx, ry, _ = glyph(font, ch, SLANT, 2, "ring")
    x0, y0 = min(fx, rx), min(fy, ry)
    x1 = max(fx + fill.width, rx + ring.width)
    y1 = max(fy + fill.height, ry + ring.height)
    w, h = x1 - x0, y1 - y0
    fmask = Image.new("L", (w, h), 0)
    fmask.paste(fill, (fx - x0, fy - y0))
    rmask = Image.new("L", (w, h), 0)
    rmask.paste(ring, (rx - x0, ry - y0))
    img = Image.new("RGBA", (w, h))
    fp, rp = fmask.load(), rmask.load()
    px = img.load()
    for y in range(h):
        rel = (y0 + y) - ascent              # pixels from the baseline, negative above it
        col = lerp(c1, c2, min(1.0, max(0.0, (rel + GRAD_TOP) / GRAD_TOP)))
        for x in range(w):
            a_f, a_r = fp[x, y] / 255, rp[x, y] / 255
            a = a_r + (1 - a_r) * a_f
            if a <= 0:
                px[x, y] = (0, 0, 0, 0)
                continue
            rgb = tuple(round((255 * a_r + c * (1 - a_r) * a_f) / a) for c in col)
            px[x, y] = rgb + (round(a * 255),)
    return dither565(img), x0, y0 - ascent, adv


def main():
    font = ImageFont.truetype(str(ROOT / "fonts-src/Inter-Bold.ttf"), TIME_SIZE)
    (DRAW / "hours").mkdir(parents=True, exist_ok=True)
    xml = ["<drawables>"]
    dx = dy = None
    for t, (name, c1, c2) in enumerate(THEMES):
        bars_bitmap(c1, c2).save(DRAW / f"bars{t}.png")
        xml.append(f'    <bitmap id="Bars{t}" filename="bars{t}.png" dithering="none"/>')
        offs = []
        for ch in DIGITS:
            img, ox, oy, _ = hour_digit(font, ch, c1, c2)
            img.save(DRAW / f"hours/h{t}_{ch}.png")
            xml.append(f'    <bitmap id="H{t}_{ch}" filename="hours/h{t}_{ch}.png" dithering="none"/>')
            offs.append((ox, oy))
        dx, dy = [o[0] for o in offs], [o[1] for o in offs]
        print(name)
    xml.append("</drawables>")
    (DRAW / "bitmaps.xml").write_text("\n".join(xml) + "\n")

    adv = json.loads((CURVE / "metrics.json").read_text())
    ids = ",\n        ".join("[" + ", ".join(f"Rez.Drawables.H{t}_{d}" for d in DIGITS) + "]"
                             for t in range(len(THEMES)))
    bars = ", ".join(f"Rez.Drawables.Bars{t}" for t in range(len(THEMES)))
    (CURVE / "source/CurveGlyphs.mc").write_text(f"""// Generated by tools/make_bitmaps_curve.py: do not edit by hand.
import Toybox.Lang;

// real advances of the slanted digits 0-9 (the fonts give each glyph more room so it is not clipped)
var gTimeAdv = {adv["time"]};
var gSecAdv = {adv["sec"]};
// outlined digits of the always-on mode: advances, and from the pen to the right edge of each digit
var gLineAdv = {adv["time_line"]};
var gLineRight = {adv["time_line_right"]};
// position of each hour digit bitmap: from the pen x, and from the baseline
var gHourDx = {dx};
var gHourDy = {dy};
const BARS_LEFT = {BARS_BOX[0]};
const BARS_TOP = {BARS_BOX[1]};

function hourBitmapId(theme, digit) {{
    var ids = [
        {ids}
    ];
    return ids[theme][digit];
}}

function barsBitmapId(theme) {{
    return [{bars}][theme];
}}
""")

    write_layout()


def hexc(c):
    return "0x%02X%02X%02X" % c


def write_layout():
    xs = [b[0] for b in BARS]
    hys = [b[2] for b in BARS]
    radii = [g.CORNER[0] - x for x in xs]
    mid = lambda v: [(v[i] + v[i + 1]) / 2 for i in range(len(v) - 1)]
    pitch = g.INFO_ROWS[1] - g.INFO_ROWS[0]
    below = g._len(6)
    hit_bottom = math.ceil(max(hys) + HALF) + 2
    consts = [
        ("CORNER_X", g.CORNER[0], "shared centre of the three rounded corners"),
        ("CORNER_Y", g.CORNER[1], None),
        ("X_END", g.X_END, "end of the horizontal part of every bar"),
        ("HALF", HALF, "half the bar width"),
        ("ERASE", HALF + 2, "half width used to wipe the pre-drawn gradient, soft edges included"),
        ("HOUR_X", g.HOUR_X, None), ("HOUR_BASE", g.HOUR_BASE, None),
        ("SEC_GAP", g.SEC_GAP, None),
        ("MIN_X", g.MIN_X, None), ("MIN_BASE", g.MIN_BASE, None),
        ("INFO_X", g.INFO_X, None),
        ("INFO_ICON_DY", g.INFO_ICON_DY, "top of the weather icon above the baseline"),
        ("INFO_TEXT_DX", g.INFO_TEXT_DX, None),
        ("BATT_W", g.BATT_W, "battery outline"), ("BATT_H", g.BATT_H, None), ("BATT_R", g.BATT_R, None),
        ("BATT_DY", g.BATT_DY, None), ("BATT_TEXT_DX", g.BATT_TEXT_DX, None),
        ("ICON", g.ICON, "side of the small icons"),
        ("VAL_ICON_X", g.VAL_ICON_X, None), ("VAL_X", g.VAL_X, None),
        ("VAL_DY", g.VAL_DY, "baseline of a value below the centre line of its bar"),
        # touch areas
        ("HIT_BOTTOM", hit_bottom, "touch areas"),
        ("HIT_ROWS_TOP", math.floor(min(hys) - (hys[1] - hys[0]) / 2), None),
        ("HIT_ROWS_RIGHT", g._x(300), None),
        ("HIT_COLS_LEFT", math.floor(min(xs) - HALF) - 1, None),
        ("HIT_COLS_RIGHT", math.ceil(max(xs) + HALF) + 1, None),
        ("HIT_COLS_TOP", math.floor(min(b[1] for b in BARS) - HALF) - 2, None),
        ("HIT_INFO_RIGHT", g.MIN_X - 2, None),
        ("AOD_HOUR_BASE", g.AOD_HOUR_BASE, "always-on mode"),
        ("AOD_MIN_BASE", g.AOD_MIN_BASE, None),
        ("AOD_INFO_BASE", g.AOD_INFO_BASE, None),
        ("AOD_INFO_GAP", g.AOD_INFO_GAP, None),
    ]
    out = ["// Generated by tools/make_bitmaps_curve.py from tools/curve_geom.py: do not edit by hand.",
           "import Toybox.Lang;", ""]
    for name, value, note in consts:
        if note:
            out.append(f"// {note}")
        out.append(f"const {name} = {value};")
    arr = lambda v: "[" + ", ".join(str(x) for x in v) + "]"
    out += [
        "",
        "// vertical x, top y, horizontal y   (inner -> outer: intensity minutes, body battery, steps)",
        "var gBars = [" + ", ".join(arr(b) for b in BARS) + "];",
        "// baselines: date, weather, battery",
        f"var gInfoRows = {arr(g.INFO_ROWS)};",
        "// touch: limits between the bars (corner radius, row y, column x) and the rows of the date column",
        f"var gSplitR = {arr(mid(radii))};",
        f"var gSplitY = {arr(mid(hys))};",
        f"var gSplitX = {arr(mid(xs))};",
        "var gInfoHit = [" + ", ".join(arr([r - pitch + below, r + below]) for r in g.INFO_ROWS) + "];",
        "",
        "// colour themes: first colour (top of the bars and hours), second colour (end of the bars),",
        "// empty part of the bars, seconds",
        "var gThemes = [" + ", ".join(arr(hexc(c) for c in (c1, c2, track_color(t), seconds_color(t)))
                                    for t, (_, c1, c2) in enumerate(THEMES)) + "];",
        "var gThemeNames = [" + ", ".join(f'"{name}"' for name, _, _ in THEMES) + "];",
    ]
    (CURVE / "source/CurveLayout.mc").write_text("\n".join(out) + "\n")


if __name__ == "__main__":
    main()
