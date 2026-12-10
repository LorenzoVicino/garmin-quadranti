"""Preview of the "Curve" watch face, built from the same assets the watch uses: the pre-drawn
bars and hour digits, the bitmap fonts, the icons, and the polygons CurveView.mc draws over the
empty part of each bar. Writes design/proposta-curve.png (four colour themes + always-on mode).

Usage: uv run --with pillow python tools/preview_curve.py   (after make_bitmaps_curve.py)
"""

import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

from curve_geom import (AOD_HOUR_BASE, AOD_INFO_BASE, AOD_INFO_GAP, AOD_MIN_BASE, BARS, BARS_BOX, BATT_DY, BATT_H, BATT_TEXT_DX, BATT_W, HALF, HOUR_BASE, HOUR_X,
                        ICON, INFO_ICON_DY, INFO_ROWS, INFO_TEXT_DX, INFO_X, MIN_BASE, MIN_X, SEC_GAP,
                        THEMES, VAL_DY, VAL_ICON_X, VAL_X, band_polygon, circle_polygon, lerp, parts,
                        point, seconds_color, track_color)

ROOT = Path(__file__).resolve().parent.parent
FONTS = ROOT / "curve/resources/fonts"
DRAW = ROOT / "curve/resources/drawables"
ADV = json.loads((ROOT / "curve/metrics.json").read_text())
K = 4  # supersampling for shapes drawn on the watch (polygons, circles)
ERASE = 9.5
WHITE, DIM, BLACK = (255, 255, 255), (142, 142, 147), (0, 0, 0)


class BMFont:
    def __init__(self, name):
        self.chars = {}
        for line in (FONTS / f"{name}.fnt").read_text().splitlines():
            kv = dict(p.split("=", 1) for p in line.split()[1:] if "=" in p)
            if line.startswith("common"):
                self.base = int(kv["base"])
            elif line.startswith("char "):
                self.chars[chr(int(kv["id"]))] = {k: int(kv[k]) for k in
                                                  ("x", "y", "width", "height", "xoffset", "yoffset", "xadvance")}
        self.sheet = Image.open(FONTS / f"{name}.png").getchannel("A")

    def draw(self, img, x, baseline, text, color, adv=None):
        """Pen at x on the baseline; adv = real advances of the digits (slanted fonts)."""
        m = Image.new("L", img.size, 0)
        top = baseline - self.base
        for ch in text:
            g = self.chars[ch]
            glyph = self.sheet.crop((g["x"], g["y"], g["x"] + g["width"], g["y"] + g["height"]))
            m.paste(glyph, (x + g["xoffset"], top + g["yoffset"]), glyph)
            x += adv[int(ch)] if adv else g["xadvance"]
        img.paste(color, (0, 0), m)


class Shapes:
    """Anti-aliased shapes like the watch draws them: each call is one supersampled layer."""

    def __init__(self, img):
        self.img = img

    def draw(self, color, polys=(), circles=()):
        layer = Image.new("L", (390 * K, 390 * K), 0)
        d = ImageDraw.Draw(layer)
        for poly in polys:
            d.polygon([(px * K, py * K) for px, py in poly], fill=255)
        for cx, cy, r in circles:
            d.ellipse([(cx - r) * K, (cy - r) * K, (cx + r) * K, (cy + r) * K], fill=255)
        self.img.paste(color, (0, 0), layer.resize((390, 390), Image.LANCZOS))


def battery(sh, level, color, x, baseline):
    by = baseline - BATT_DY
    w, h = BATT_W, BATT_H / 2
    nub = (BATT_H - 6) / 2
    fill = x + 2 + (w - 4) * level / 100
    outer = [(x, by - h), (x + w, by - h), (x + w, by + h), (x, by + h)]
    inner = [(x + 2, by - h + 2), (x + w - 2, by - h + 2), (x + w - 2, by + h - 2), (x + 2, by + h - 2)]
    sh.draw(color, polys=[outer])
    sh.draw(BLACK, polys=[inner])
    sh.draw(color, polys=[[(x + w, by - nub), (x + w + 2, by - nub), (x + w + 2, by + nub), (x + w, by + nub)],
                          [(x + 2, by - h + 2), (fill, by - h + 2), (fill, by + h - 2), (x + 2, by + h - 2)]])


def face(t, data, aod=False):
    _, c1, c2 = THEMES[t]
    img = Image.new("RGB", (390, 390), BLACK)
    sh = Shapes(img)
    f_time, f_line, f_sec = BMFont("time"), BMFont("time_line"), BMFont("sec")
    f_info, f_val = BMFont("info"), BMFont("val")
    hh, mm, ss = data["time"]

    if aod:
        for s, base in ((hh, AOD_HOUR_BASE), (mm, AOD_MIN_BASE)):
            w = sum(ADV["time_line"][int(c)] for c in s[:-1]) + ADV["time_line_right"][int(s[-1])]
            f_line.draw(img, 195 - w // 2, base, s, DIM, ADV["time_line"])
        texts = [data["date"], data["temp"]]
        level = f"{data['battery']}%"
        width = lambda s: sum(f_info.chars[c]["xadvance"] for c in s)
        total = sum(width(s) + AOD_INFO_GAP for s in texts) + BATT_TEXT_DX + width(level)
        x = 195 - total // 2
        for s in texts:
            f_info.draw(img, x, AOD_INFO_BASE, s, DIM)
            x += width(s) + AOD_INFO_GAP
        battery(sh, data["battery"], DIM, x, AOD_INFO_BASE)
        f_info.draw(img, x + BATT_TEXT_DX, AOD_INFO_BASE, level, DIM)
        return img

    # bars: pre-drawn gradient, then the empty part of each bar drawn over it
    img.paste(Image.open(DRAW / f"bars{t}.png"), BARS_BOX[:2])
    track = track_color(t)
    for bar, frac in zip(BARS, data["fracs"]):
        if frac >= 1:
            continue
        total = parts(bar)[3]
        start = total * frac
        sh.draw(BLACK, [band_polygon(bar, start, total, ERASE, frac == 0, True)])
        sh.draw(track, [band_polygon(bar, start, total, HALF, frac == 0, True)])
        if frac > 0:
            sh.draw(lerp(c1, c2, frac), [circle_polygon(*point(bar, start), HALF)])

    # hours: pre-drawn digits; seconds and minutes from the fonts with the real advances
    gl = (ROOT / "curve/source/CurveGlyphs.mc").read_text()
    dx = json.loads(gl.split("gHourDx = ")[1].split(";")[0])
    dy = json.loads(gl.split("gHourDy = ")[1].split(";")[0])
    pen = HOUR_X
    for ch in hh:
        d = int(ch)
        digit = Image.open(DRAW / f"hours/h{t}_{d}.png")
        img.paste(digit, (pen + dx[d], HOUR_BASE + dy[d]), digit)
        pen += ADV["time"][d]
    f_sec.draw(img, pen + SEC_GAP, HOUR_BASE, ss, seconds_color(t), ADV["sec"])
    f_time.draw(img, MIN_X, MIN_BASE, mm, WHITE, ADV["time"])

    # date, weather, battery
    f_info.draw(img, INFO_X, INFO_ROWS[0], data["date"], WHITE)
    w = Image.open(DRAW / f"{data['weather']}.png")
    img.paste(w, (INFO_X - 1, INFO_ROWS[1] - INFO_ICON_DY), w)
    f_info.draw(img, INFO_X + INFO_TEXT_DX, INFO_ROWS[1], data["temp"], WHITE)
    battery(sh, data["battery"], WHITE, INFO_X, INFO_ROWS[2])
    f_info.draw(img, INFO_X + BATT_TEXT_DX, INFO_ROWS[2], f"{data['battery']}%", WHITE)

    # values at the end of each bar
    for (_, _, hy), icon, text in zip(BARS, ("calories", "energy", "steps"), data["values"]):
        ic = Image.open(DRAW / f"{icon}.png")
        img.paste(ic, (VAL_ICON_X, hy - ICON // 2), ic)
        f_val.draw(img, VAL_X, hy + VAL_DY, text, WHITE)
    return img


def watch(img):
    """Frame a 390 px face like the real watch: round mask, dark bezel."""
    out = Image.new("RGB", (450, 450), (28, 28, 31))
    d = ImageDraw.Draw(out)
    d.ellipse([0, 0, 449, 449], fill=(70, 70, 76))
    d.ellipse([16, 16, 433, 433], fill=(8, 8, 8))
    m = Image.new("L", (390 * K, 390 * K), 0)
    ImageDraw.Draw(m).ellipse([0, 0, 390 * K - 1, 390 * K - 1], fill=255)
    out.paste(img, (30, 30), m.resize((390, 390), Image.LANCZOS))
    return out


def main():
    data = {
        "time": ("12", "50", "15"),
        "date": "MER 02",
        "weather": "partly",
        "temp": "12°",
        "battery": 76,
        "fracs": [1850 / 2540, 64 / 100, 8240 / 10000],
        "values": ["1.850", "64", "8.240"],
    }
    label_font = ImageFont.truetype(str(ROOT / "fonts-src/Inter-SemiBold.ttf"), 24)
    panels = [(THEMES[t][0], watch(face(t, data))) for t in range(len(THEMES))]
    panels.append(("Sempre acceso", watch(face(0, data, aod=True))))
    cols, pw, ph = 4, 450, 500
    rows = -(-len(panels) // cols)
    sheet = Image.new("RGB", (cols * pw + (cols + 1) * 30, rows * (ph + 10) + 50), (28, 28, 31))
    sd = ImageDraw.Draw(sheet)
    for i, (name, p) in enumerate(panels):
        x = 30 + (i % cols) * (pw + 30)
        y = 30 + (i // cols) * (ph + 10)
        sheet.paste(p, (x, y))
        tw = sd.textlength(name, font=label_font)
        sd.text((x + (pw - tw) / 2, y + pw + 10), name, font=label_font, fill=(220, 220, 226))
    out = ROOT / "design/proposta-curve.png"
    sheet.save(out)
    face(0, data).save(ROOT / "design/proposta-curve-viola.png")
    zero = dict(data, fracs=[0, 0.88, 0], values=["0", "88", "0"])
    face(0, zero).resize((780, 780), Image.NEAREST).save(ROOT / "design/proposta-curve-zoom.png")
    print(out)


if __name__ == "__main__":
    main()
