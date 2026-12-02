"""Shared geometry and colours of the "Curve" watch face (390 x 390 screen).

The base layout below is scaled by S and moved by T so that it fills the round screen.
make_bitmaps_curve.py writes the resulting numbers to curve/source/CurveLayout.mc.
"""

import math

S = 1.16
T = (-30, -20)


def _x(v):
    return round(v * S + T[0])


def _y(v):
    return round(v * S + T[1])


def _len(v):
    return round(v * S)


CORNER = (_x(155), _y(226))  # shared centre of the three rounded corners
X_END = _x(196)              # end of the horizontal part of every bar
PEN = _len(15)
HALF = PEN / 2
# vertical x, top y, horizontal y   (inner -> outer: intensity minutes, body battery, steps)
BARS = [(x, _y(top), CORNER[1] + CORNER[0] - x) for x, top in ((_x(135), 50), (_x(110), 62), (_x(85), 79))]
# left, top, right, bottom of the pre-drawn bars bitmap
BARS_BOX = (math.floor(min(b[0] for b in BARS) - HALF) - 1, math.floor(min(b[1] for b in BARS) - HALF) - 1,
            math.ceil(X_END + HALF) + 2, math.ceil(max(b[2] for b in BARS) + HALF) + 2)

TIME_SIZE, SEC_SIZE, INFO_SIZE, VAL_SIZE = _len(96), _len(34), _len(18), _len(21)  # font pixel sizes
ICON = _len(22)              # side of the small icons
HOUR_X, HOUR_BASE = _x(152), _y(140)
TIME_CAP = _len(73)          # height of the time digits above the baseline
GRAD_TOP = TIME_CAP + _len(4)  # the hours gradient runs from this far above the baseline down to it
SEC_GAP = _len(6)            # space between the hours and the seconds
MIN_X, MIN_BASE = _x(214), _y(222)
INFO_X = _x(148)
INFO_ROWS = tuple(_y(v) for v in (174, 198, 222))  # baselines: date, weather, battery
INFO_ICON_DY = _len(17)      # top of the weather icon above the baseline
INFO_TEXT_DX = _len(24)      # temperature: right of its icon
BATT_TEXT_DX = _len(26)      # battery level: right of the battery outline
VAL_ICON_X, VAL_X = _x(204), _x(230)
VAL_DY = _len(8)             # baseline of a value below the centre line of its bar
# battery outline: width, height, corner radius, distance of its centre line above the baseline
BATT_W, BATT_H, BATT_R, BATT_DY = _len(19), _len(10), 2, _len(7)

# always-on mode: big outlined hours above the minutes, centred, then date, weather, battery in a row
AOD_SIZE = 150
AOD_CAP = round(TIME_CAP * AOD_SIZE / TIME_SIZE)
AOD_GAP = 15                 # between the hours and the minutes
AOD_HOUR_BASE = (390 - (2 * AOD_CAP + AOD_GAP) - 30) // 2 + 4 + AOD_CAP
AOD_MIN_BASE = AOD_HOUR_BASE + AOD_GAP + AOD_CAP
AOD_INFO_BASE = AOD_MIN_BASE + 34
AOD_INFO_GAP = 18            # between date, temperature and battery

THEMES = [
    ("Viola e arancio", (181, 140, 255), (255, 122, 26)),
    ("Ciano e verde", (60, 213, 255), (166, 255, 60)),
    ("Rosso e giallo", (255, 59, 78), (255, 214, 10)),
    ("Blu e rosa", (61, 123, 255), (255, 79, 163)),
    ("Bosco e oliva", (60, 140, 90), (130, 170, 80)),
    ("Fondente e cacao", (84, 48, 30), (150, 96, 62)),
    ("Bianco e argento", (255, 255, 255), (160, 162, 170)),
    ("Navy e azzurro", (44, 72, 160), (130, 190, 255)),
    ("Bordeaux e rosso", (120, 22, 44), (235, 64, 72)),
    ("Oro e bronzo", (255, 212, 110), (176, 108, 46)),
]
TRACK_GREY = (58, 58, 64)    # empty part of a bar: grey tinted 25 % with the first colour
TRACK_TINT = 0.25
# darker empty part for themes whose colours are too close to the usual one
TRACK_OVERRIDE = {"Fondente e cacao": (40, 34, 32), "Navy e azzurro": (34, 38, 52),
                  "Bordeaux e rosso": (44, 30, 34)}
# seconds in the second colour when the first one is too dark to read
SECONDS_IN_SECOND_COLOUR = {"Fondente e cacao", "Navy e azzurro", "Bordeaux e rosso"}


def lerp(c1, c2, t):
    return tuple(round(a + (b - a) * t) for a, b in zip(c1, c2))


def seconds_color(t):
    name, c1, c2 = THEMES[t]
    return c2 if name in SECONDS_IN_SECOND_COLOUR else c1


def track_color(t):
    name, c1, _ = THEMES[t]
    return TRACK_OVERRIDE.get(name) or lerp(TRACK_GREY, c1, TRACK_TINT)


def parts(bar):
    """radius of the corner, length of the vertical part, of the corner, total length"""
    x, top, _ = bar
    r = CORNER[0] - x
    lv = CORNER[1] - top
    la = math.pi * r / 2
    return r, lv, la, lv + la + (X_END - CORNER[0])


def point(bar, s):
    x, top, hy = bar
    r, lv, la, _ = parts(bar)
    if s <= lv:
        return x, top + s
    if s <= lv + la:
        a = math.pi + (s - lv) / la * math.pi / 2
        return CORNER[0] + r * math.cos(a), CORNER[1] - r * math.sin(a)
    return CORNER[0] + (s - lv - la), hy


ARC_STEPS = 16   # segments for the whole rounded corner
CAP_STEPS = 10   # segments for a round end


def offset(bar, s, d):
    """Point at length s, moved d to the outer side of the bar (negative d: inner side)."""
    x, top, hy = bar
    r, lv, la, _ = parts(bar)
    if s <= lv:
        return x - d, top + s
    if s <= lv + la:
        a = math.pi + (s - lv) / la * math.pi / 2
        return CORNER[0] + (r + d) * math.cos(a), CORNER[1] - (r + d) * math.sin(a)
    return CORNER[0] + (s - lv - la), hy + d


def band_polygon(bar, s0, s1, h, cap_start=False, cap_end=False):
    """One polygon (at most 64 points, like on the watch) covering the bar from length s0 to s1
    with half width h, optionally with round ends. Same algorithm as CurveView.mc."""
    _, lv, la, _ = parts(bar)
    samples = [s0]
    if s0 < lv < s1:
        samples.append(lv)
    a, b = max(s0, lv), min(s1, lv + la)
    if a < b:
        n = max(1, math.ceil(ARC_STEPS * (b - a) / la))
        samples += [a + (b - a) * i / n for i in range(1, n)]
    if s0 < lv + la < s1:
        samples.append(lv + la)
    samples.append(s1)
    pts = [offset(bar, s, h) for s in samples]
    if cap_end:                         # ends on the horizontal part, travelling right
        cx, cy = offset(bar, s1, 0)
        pts += [(cx + h * math.cos(math.radians(90 - 180 * i / CAP_STEPS)),
                 cy + h * math.sin(math.radians(90 - 180 * i / CAP_STEPS))) for i in range(1, CAP_STEPS)]
    pts += [offset(bar, s, -h) for s in reversed(samples)]
    if cap_start:                       # starts on the vertical part, travelling down
        cx, cy = offset(bar, s0, 0)
        pts += [(cx + h * math.cos(math.radians(-180 * i / CAP_STEPS)),
                 cy + h * math.sin(math.radians(-180 * i / CAP_STEPS))) for i in range(1, CAP_STEPS)]
    return pts


def circle_polygon(cx, cy, r, n=32):
    return [(cx + r * math.cos(2 * math.pi * i / n), cy + r * math.sin(2 * math.pi * i / n)) for i in range(n)]
