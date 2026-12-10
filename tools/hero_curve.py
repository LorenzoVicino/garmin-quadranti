"""Store hero image for "Curve" (1440 x 720): the face in violet and orange, its name, the four themes.

Usage: uv run --with pillow python tools/hero_curve.py   -> design/hero-curve.png
"""

from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

from curve_geom import THEMES, lerp
from preview_curve import face

ROOT = Path(__file__).resolve().parent.parent
W, H = 1440, 720
K = 3
BG = (12, 12, 14)


def gradient_pill(w, h, c1, c2):
    img = Image.new("RGBA", (w * K, h * K))
    d = ImageDraw.Draw(img)
    for x in range(w * K):
        d.line([(x, 0), (x, h * K)], fill=lerp(c1, c2, x / (w * K - 1)) + (255,))
    mask = Image.new("L", img.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, w * K - 1, h * K - 1], radius=h * K // 2, fill=255)
    img.putalpha(mask)
    return img.resize((w, h), Image.LANCZOS)


def main():
    data = {
        "time": ("10", "08", "38"),
        "date": "MER 02",
        "weather": "partly",
        "temp": "12°",
        "battery": 76,
        "fracs": [1850 / 2540, 64 / 100, 8240 / 10000],
        "values": ["1.850", "64", "8.240"],
    }
    _, c1, c2 = THEMES[0]
    hero = Image.new("RGB", (W, H), BG)

    # soft glow behind the watch
    glow = Image.new("RGB", (W, H), BG)
    gd = ImageDraw.Draw(glow)
    cx, cy, size = 1010, 360, 600
    gd.ellipse([cx - 330, cy - 330, cx + 330, cy + 330], fill=lerp(BG, c1, 0.35))
    gd.ellipse([cx - 120, cy - 40, cx + 360, cy + 380], fill=lerp(BG, c2, 0.30))
    hero = Image.blend(hero, glow.filter(ImageFilter.GaussianBlur(120)), 1.0)

    # the watch: bezel, then the face scaled up
    d = ImageDraw.Draw(hero)
    bezel = Image.new("L", (W * K, H * K), 0)
    bd = ImageDraw.Draw(bezel)
    r = size // 2 + 26
    bd.ellipse([(cx - r) * K, (cy - r) * K, (cx + r) * K, (cy + r) * K], fill=255)
    hero.paste((44, 44, 48), (0, 0), bezel.resize((W, H), Image.LANCZOS))
    f = face(0, data).resize((size, size), Image.LANCZOS)
    m = Image.new("L", (size * K, size * K), 0)
    ImageDraw.Draw(m).ellipse([0, 0, size * K - 1, size * K - 1], fill=255)
    hero.paste(f, (cx - size // 2, cy - size // 2), m.resize((size, size), Image.LANCZOS))

    # name, device, themes
    bold = ImageFont.truetype(str(ROOT / "fonts-src/Inter-Bold.ttf"), 150)
    semi = ImageFont.truetype(str(ROOT / "fonts-src/Inter-SemiBold.ttf"), 40)
    d.text((110, 190), "Curve", font=bold, fill=(255, 255, 255))
    d.text((116, 375), "Forerunner 165", font=semi, fill=(160, 160, 168))
    x = 116
    for _, t1, t2 in THEMES:
        dot = gradient_pill(40, 40, t1, t2)
        hero.paste(dot, (x, 467), dot)
        x += 52

    out = ROOT / "design/hero-curve.png"
    hero.save(out)
    print(out)


if __name__ == "__main__":
    main()
