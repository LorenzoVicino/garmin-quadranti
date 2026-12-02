"""Build AngelCode BMFont (.fnt text + .png) bitmap fonts from Inter for Connect IQ.

Usage: uv run --with pillow python tools/make_fonts.py <fonts-src-dir> <out-dir> [anelli]
"""

import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

SMALL = "".join(chr(c) for c in range(32, 127)) + "°"

# id, ttf, pixel size, characters, outline only
FONTS = [
    ("time", "Inter-Bold.ttf", 116, "0123456789:", False),
    ("time_aod", "Inter-SemiBold.ttf", 108, "0123456789:", True),
    ("date", "Inter-Bold.ttf", 26, SMALL, False),
    ("batt", "Inter-SemiBold.ttf", 20, SMALL, False),
    ("label", "Inter-Bold.ttf", 18, SMALL, False),
    ("value", "Inter-Bold.ttf", 34, SMALL, False),
    ("sub", "Inter-SemiBold.ttf", 16, SMALL, False),
    ("ring", "Inter-Bold.ttf", 24, SMALL, False),
]


def build(src: Path, out: Path, name: str, ttf: str, size: int, chars: str, outline: bool):
    font = ImageFont.truetype(str(src / ttf), size)
    ascent, descent = font.getmetrics()
    line_h = ascent + descent
    pad = 2
    glyphs = []
    for ch in chars:
        l, t, r, b = font.getbbox(ch, stroke_width=2 if outline else 0)
        w, h = max(1, r - l), max(1, b - t)
        img = Image.new("L", (w + 2 * pad, h + 2 * pad), 0)
        d = ImageDraw.Draw(img)
        if outline:
            d.text((pad - l, pad - t), ch, font=font, fill=0, stroke_width=2, stroke_fill=255)
        else:
            d.text((pad - l, pad - t), ch, font=font, fill=255)
        glyphs.append((ch, img, l - pad, t - pad, round(font.getlength(ch))))
    # simple shelf packing
    width = 512 if size < 60 else 1024
    x = y = row_h = 0
    places = []
    for ch, img, *_ in glyphs:
        if x + img.width > width:
            x, y, row_h = 0, y + row_h + 1, 0
        places.append((x, y))
        x += img.width + 1
        row_h = max(row_h, img.height)
    height = y + row_h + 1
    sheet = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    for (ch, img, *_), (px, py) in zip(glyphs, places):
        white = Image.new("RGBA", img.size, (255, 255, 255, 255))
        sheet.paste(white, (px, py), img)
    png = f"{name}.png"
    sheet.save(out / png)
    lines = [
        f'info face="Inter" size={size} bold=0 italic=0 charset="" unicode=1 stretchH=100 smooth=1 aa=1 padding=0,0,0,0 spacing=1,1',
        f"common lineHeight={line_h} base={ascent} scaleW={width} scaleH={height} pages=1 packed=0",
        f'page id=0 file="{png}"',
        f"chars count={len(glyphs)}",
    ]
    for (ch, img, xo, yo, adv), (px, py) in zip(glyphs, places):
        lines.append(f"char id={ord(ch)} x={px} y={py} width={img.width} height={img.height} "
                     f"xoffset={xo} yoffset={yo} xadvance={adv} page=0 chnl=15")
    (out / f"{name}.fnt").write_text("\n".join(lines) + "\n")
    return width, height


# second watch face, "Anelli"
FONTS_ANELLI = [
    ("time", "Inter-Bold.ttf", 86, "0123456789:", False),
    ("time_aod", "Inter-SemiBold.ttf", 86, "0123456789:", True),
    ("date", "Inter-Bold.ttf", 22, SMALL, False),
    ("row", "Inter-Bold.ttf", 21, SMALL, False),
    ("kcal", "Inter-SemiBold.ttf", 16, SMALL, False),
    ("stat", "Inter-Bold.ttf", 19, SMALL, False),
    ("batt", "Inter-SemiBold.ttf", 19, SMALL, False),
]


def main():
    src, out = Path(sys.argv[1]), Path(sys.argv[2])
    fonts = FONTS_ANELLI if len(sys.argv) > 3 and sys.argv[3] == "anelli" else FONTS
    out.mkdir(parents=True, exist_ok=True)
    for name, ttf, size, chars, outline in fonts:
        w, h = build(src, out, name, ttf, size, chars, outline)
        print(f"{name}: {size}px, {len(chars)} caratteri, atlante {w}x{h}")


if __name__ == "__main__":
    main()
