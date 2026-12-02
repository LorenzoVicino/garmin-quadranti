"""Shared geometry and colours of the "Curve" watch face (390 x 390 screen).

The same numbers are in curve/source/CurveView.mc: change both together.
"""

import math

CORNER = (155, 226)          # shared centre of the three rounded corners
X_END = 196                  # end of the horizontal part of every bar
PEN = 15
HALF = PEN / 2
# vertical x, top y, horizontal y   (inner -> outer: intensity minutes, body battery, steps)
BARS = [(135, 50, 246), (110, 62, 271), (85, 79, 296)]
BARS_BOX = (76, 41, 206, 305)  # left, top, right, bottom of the pre-drawn bars bitmap

HOUR_X, HOUR_BASE = 152, 140
TIME_CAP = 73                # height of the time digits above the baseline
GRAD_TOP = TIME_CAP + 4      # the hours gradient runs from this far above the baseline down to it
MIN_X, MIN_BASE = 214, 222
INFO_X = 148
INFO_ROWS = (174, 198, 222)  # baselines: date, weather, battery
VAL_ICON_X, VAL_X = 204, 230

THEMES = [
    ("Viola e arancio", (181, 140, 255), (255, 122, 26)),
    ("Ciano e verde", (60, 213, 255), (166, 255, 60)),
    ("Rosso e giallo", (255, 59, 78), (255, 214, 10)),
    ("Blu e rosa", (61, 123, 255), (255, 79, 163)),
]
TRACK_GREY = (58, 58, 64)    # empty part of a bar: grey tinted 25 % with the first colour
TRACK_TINT = 0.25


def lerp(c1, c2, t):
    return tuple(round(a + (b - a) * t) for a, b in zip(c1, c2))


def track_color(c1):
    return lerp(TRACK_GREY, c1, TRACK_TINT)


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
