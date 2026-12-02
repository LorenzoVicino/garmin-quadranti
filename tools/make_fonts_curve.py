"""Bitmap fonts (AngelCode BMFont) for the "Curve" watch face.

Slanted, heavier digits for the time, an outline-only variant with the same metrics
(always-on mode), and small upright fonts.

The watch clips every glyph to its advance, and slanted digits lean past it. So for slanted
fonts the .fnt advance is widened to the whole glyph, and the real advances go to
curve/metrics.json: the watch face draws those digits one at a time with the real spacing.

Usage: uv run --with pillow python tools/make_fonts_curve.py fonts-src curve/resources/fonts
"""

import json
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

from curve_geom import AOD_SIZE, INFO_SIZE, SEC_SIZE, TIME_SIZE, VAL_SIZE

SMALL = "".join(chr(c) for c in range(32, 127)) + "°"
DIGITS = "0123456789"
SLANT = 0.2  # horizontal shift per pixel of height, about 11 degrees
RING = 2  # outline thickness in pixels

# id, ttf, pixel size, characters, slant, extra weight in px, style
FONTS = [
    ("time", "Inter-Bold.ttf", TIME_SIZE, DIGITS, SLANT, 2, "fill"),
    ("time_line", "Inter-Bold.ttf", AOD_SIZE, DIGITS, SLANT, 2, "ring"),
    ("sec", "Inter-Bold.ttf", SEC_SIZE, DIGITS, SLANT, 1, "fill"),
    ("info", "Inter-SemiBold.ttf", INFO_SIZE, SMALL, 0, 0, "fill"),
    ("val", "Inter-Bold.ttf", VAL_SIZE, SMALL, 0, 0, "fill"),
]


def glyph(font, ch, slant, weight, style):
    ascent, descent = font.getmetrics()
    m = font.size
    ox, oy = m, m
    img = Image.new("L", (int(font.size * 1.6) + 2 * m, ascent + descent + 2 * m), 0)
    ImageDraw.Draw(img).text((ox, oy), ch, font=font, fill=255,
                             stroke_width=weight, stroke_fill=255)
    if style == "ring":
        img = ImageChops.subtract(img.filter(ImageFilter.MaxFilter(2 * RING + 1)), img)
    if slant:
        base = oy + ascent
        # out_x = in_x + slant * (base - y): everything above the baseline leans right
        img = img.transform(img.size, Image.AFFINE, (1, slant, -slant * base, 0, 1, 0),
                            resample=Image.BICUBIC)
    adv = round(font.getlength(ch)) + weight
    box = img.getbbox()
    if box is None:
        return Image.new("L", (1, 1), 0), 0, 0, adv
    return img.crop(box), box[0] - ox, box[1] - oy, adv


def build(src: Path, out: Path, name, ttf, size, chars, slant, weight, style):
    font = ImageFont.truetype(str(src / ttf), size)
    ascent, descent = font.getmetrics()
    glyphs = [(ch, *glyph(font, ch, slant, weight, style)) for ch in chars]
    width = 512 if size < 60 else 1024
    x = y = row_h = 0
    places = []
    for _, img, *_ in glyphs:
        if x + img.width > width:
            x, y, row_h = 0, y + row_h + 1, 0
        places.append((x, y))
        x += img.width + 1
        row_h = max(row_h, img.height)
    height = y + row_h + 1
    sheet = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    for (_, img, *_), (px, py) in zip(glyphs, places):
        sheet.paste(Image.new("RGBA", img.size, (255, 255, 255, 255)), (px, py), img)
    png = f"{name}.png"
    sheet.save(out / png)
    lines = [
        f'info face="Inter" size={size} bold=0 italic={1 if slant else 0} charset="" unicode=1 '
        f"stretchH=100 smooth=1 aa=1 padding=0,0,0,0 spacing=1,1",
        f"common lineHeight={ascent + descent} base={ascent} scaleW={width} scaleH={height} pages=1 packed=0",
        f'page id=0 file="{png}"',
        f"chars count={len(glyphs)}",
    ]
    for (ch, img, xo, yo, adv), (px, py) in zip(glyphs, places):
        room = max(adv, xo + img.width + 2) if slant else adv
        lines.append(f"char id={ord(ch)} x={px} y={py} width={img.width} height={img.height} "
                     f"xoffset={xo} yoffset={yo} xadvance={room} page=0 chnl=15")
    (out / f"{name}.fnt").write_text("\n".join(lines) + "\n")
    return width, height, {ch: adv for ch, _, _, _, adv in glyphs}, {ch: xo + img.width for ch, img, xo, _, _ in glyphs}


def main():
    src, out = Path(sys.argv[1]), Path(sys.argv[2])
    out.mkdir(parents=True, exist_ok=True)
    metrics = {}
    for name, ttf, size, chars, slant, weight, style in FONTS:
        w, h, adv, right = build(src, out, name, ttf, size, chars, slant, weight, style)
        if slant:
            metrics[name] = [adv[d] for d in DIGITS]
            metrics[name + "_right"] = [right[d] for d in DIGITS]  # pen to the right edge of the glyph
        print(f"{name}: {size}px, {len(chars)} caratteri, atlante {w}x{h}")
    (out.parent.parent / "metrics.json").write_text(json.dumps(metrics, indent=1) + "\n")


if __name__ == "__main__":
    main()
