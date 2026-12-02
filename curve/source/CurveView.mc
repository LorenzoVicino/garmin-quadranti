import Toybox.ActivityMonitor;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.SensorHistory;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.Weather;
import Toybox.WatchUi;

const C_TEXT = 0xFFFFFF;
const C_DIM = 0x8E8E93;
const C_TRACK_GREY = 0x3A3A40;

// Geometry for the 390 x 390 screen of the Forerunner 165 (same numbers as tools/curve_geom.py).
const CORNER_X = 155;      // shared centre of the three rounded corners
const CORNER_Y = 226;
const X_END = 196;         // end of the horizontal part of every bar
const HALF = 7.5;          // half the bar width
const ERASE = 9.5;         // half width used to wipe the pre-drawn gradient, soft edges included
const ARC_STEPS = 16;      // segments for the whole rounded corner
const CAP_STEPS = 10;      // segments for a round end
const HOUR_X = 152;
const HOUR_BASE = 140;
const MIN_X = 214;
const MIN_BASE = 222;
const INFO_X = 148;
const VAL_ICON_X = 204;
const VAL_X = 230;

// Three bars bending from the top left into rows at the bottom, big slanted time on the right.
// The filled bars and the hour digits are pre-drawn bitmaps (tools/make_bitmaps_curve.py); the
// empty part of each bar is drawn here over the bitmap with polygons.
class CurveView extends WatchUi.WatchFace {

    private var _fTime, _fTimeLine, _fSec, _fInfo, _fVal;
    private var _icons, _weatherIcons;
    private var _barsBmp = null;
    private var _barsTheme = -1;
    private var _hourBmps = [];
    private var _hourKey = "";
    private var _sleeping = false;
    // vertical x, top y, horizontal y   (inner -> outer: intensity minutes, body battery, steps)
    private var _bars = [[135, 50, 246], [110, 62, 271], [85, 79, 296]];
    private var _infoRows = [174, 198, 222];
    private var _days = ["DOM", "LUN", "MAR", "MER", "GIO", "VEN", "SAB"];
    private var _aodShift = [[0, 0], [6, 4], [-6, 4], [6, -4], [-6, -4]];

    function initialize() {
        WatchFace.initialize();
    }

    function onLayout(dc as Graphics.Dc) as Void {
        _fTime = WatchUi.loadResource(Rez.Fonts.Time);
        _fTimeLine = WatchUi.loadResource(Rez.Fonts.TimeLine);
        _fSec = WatchUi.loadResource(Rez.Fonts.Sec);
        _fInfo = WatchUi.loadResource(Rez.Fonts.Info);
        _fVal = WatchUi.loadResource(Rez.Fonts.Val);
        _icons = [
            WatchUi.loadResource(Rez.Drawables.Intensity),
            WatchUi.loadResource(Rez.Drawables.Energy),
            WatchUi.loadResource(Rez.Drawables.Steps)
        ];
        _weatherIcons = [
            WatchUi.loadResource(Rez.Drawables.Sun),
            WatchUi.loadResource(Rez.Drawables.Partly),
            WatchUi.loadResource(Rez.Drawables.Cloud),
            WatchUi.loadResource(Rez.Drawables.Rain)
        ];
    }

    function onEnterSleep() as Void {
        _sleeping = true;
        WatchUi.requestUpdate();
    }

    function onExitSleep() as Void {
        _sleeping = false;
        WatchUi.requestUpdate();
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();
        if (dc has :setAntiAlias) {
            dc.setAntiAlias(true);
        }
        var clock = System.getClockTime();
        var hh = hourText(clock);
        var mm = clock.min.format("%02d");
        var temp = weatherNow();
        var battery = System.getSystemStats().battery;

        if (_sleeping) {
            // always on: outlined time, date, temperature, battery, moved a little every minute
            var sh = _aodShift[clock.min % _aodShift.size()];
            var dx = sh[0];
            var dy = sh[1];
            dc.setColor(C_DIM, Graphics.COLOR_TRANSPARENT);
            digits(dc, HOUR_X + dx, HOUR_BASE + dy, _fTimeLine, hh, $.gTimeAdv);
            digits(dc, MIN_X + dx, MIN_BASE + dy, _fTimeLine, mm, $.gTimeAdv);
            text(dc, INFO_X + dx, _infoRows[0] + dy, _fInfo, dateText());
            if (temp != null) {
                text(dc, INFO_X + dx, _infoRows[1] + dy, _fInfo, temp[0].format("%d") + "°");
            }
            drawBattery(dc, dx, dy, battery, C_DIM);
            return;
        }

        var theme = $.gTheme;
        var colors = themeColors(theme);
        var c1 = colors[0];
        var c2 = colors[1];

        // bars: the pre-drawn full gradient, then the empty part of each bar over it
        if (_barsTheme != theme) {
            _barsBmp = null;
            _barsBmp = WatchUi.loadResource(barsBitmapId(theme));
            _barsTheme = theme;
        }
        dc.drawBitmap(BARS_LEFT, BARS_TOP, _barsBmp);

        var am = ActivityMonitor.getInfo();
        var steps = am.steps;
        var stepGoal = am.stepGoal;
        var im = null;
        var imGoal = null;
        if (am has :activeMinutesWeek && am.activeMinutesWeek != null) {
            im = am.activeMinutesWeek.total;
        }
        if (am has :activeMinutesWeekGoal) {
            imGoal = am.activeMinutesWeekGoal;
        }
        var bb = lastBodyBattery();

        var fracs = [
            (im != null && imGoal != null && imGoal > 0) ? im.toFloat() / imGoal : 0.0,
            bb != null ? bb / 100.0 : 0.0,
            (steps != null && stepGoal != null && stepGoal > 0) ? steps.toFloat() / stepGoal : 0.0
        ];
        var values = [
            im != null ? im.format("%d") : "--",
            bb != null ? bb.format("%d") : "--",
            steps != null ? thousands(steps) : "--"
        ];
        var track = mix(C_TRACK_GREY, c1, 0.25);
        for (var i = 0; i < _bars.size(); i++) {
            var bar = _bars[i];
            emptyPart(dc, bar, fracs[i], c1, c2, track);
            dc.drawBitmap(VAL_ICON_X, bar[2] - 11, _icons[i]);
            dc.setColor(C_TEXT, Graphics.COLOR_TRANSPARENT);
            text(dc, VAL_X, bar[2] + 8, _fVal, values[i]);
        }

        // hours: pre-drawn gradient digits with their outline
        var key = theme.format("%d") + hh;
        if (!key.equals(_hourKey)) {
            _hourBmps = [];
            var chars = hh.toCharArray();
            for (var i = 0; i < chars.size(); i++) {
                var d = chars[i].toNumber() - 48;
                _hourBmps.add([d, WatchUi.loadResource(hourBitmapId(theme, d))]);
            }
            _hourKey = key;
        }
        var pen = HOUR_X;
        for (var i = 0; i < _hourBmps.size(); i++) {
            var d = _hourBmps[i][0];
            dc.drawBitmap(pen + $.gHourDx[d], HOUR_BASE + $.gHourDy[d], _hourBmps[i][1]);
            pen += $.gTimeAdv[d];
        }
        dc.setColor(c1, Graphics.COLOR_TRANSPARENT);
        digits(dc, pen + 6, HOUR_BASE, _fSec, clock.sec.format("%02d"), $.gSecAdv);
        dc.setColor(C_TEXT, Graphics.COLOR_TRANSPARENT);
        digits(dc, MIN_X, MIN_BASE, _fTime, mm, $.gTimeAdv);

        // date, weather, battery
        text(dc, INFO_X, _infoRows[0], _fInfo, dateText());
        if (temp != null) {
            dc.drawBitmap(INFO_X - 1, _infoRows[1] - 17, _weatherIcons[temp[1]]);
            dc.setColor(C_TEXT, Graphics.COLOR_TRANSPARENT);
            text(dc, INFO_X + 24, _infoRows[1], _fInfo, temp[0].format("%d") + "°");
        } else {
            text(dc, INFO_X, _infoRows[1], _fInfo, "--°");
        }
        drawBattery(dc, 0, 0, battery, C_TEXT);
    }

    // ---- drawing ----

    // text with its left end at x and its baseline at y
    private function text(dc as Graphics.Dc, x, baseline, font, str as String) as Void {
        dc.drawText(x, baseline - Graphics.getFontAscent(font), font, str, Graphics.TEXT_JUSTIFY_LEFT);
    }

    // slanted digits one at a time, spaced by their real advances
    private function digits(dc as Graphics.Dc, x, baseline, font, str as String, adv as Array) as Void {
        var y = baseline - Graphics.getFontAscent(font);
        var chars = str.toCharArray();
        for (var i = 0; i < chars.size(); i++) {
            dc.drawText(x, y, font, chars[i].toString(), Graphics.TEXT_JUSTIFY_LEFT);
            x += adv[chars[i].toNumber() - 48];
        }
    }

    // Covers the part of a bar beyond its value: wipe the gradient, draw the grey track, then a
    // round end on the filled part.
    private function emptyPart(dc as Graphics.Dc, bar as Array, frac as Float, c1 as Number, c2 as Number,
            track as Number) as Void {
        if (frac >= 1.0) {
            return;
        }
        if (frac < 0) {
            frac = 0.0;
        }
        var g = barParts(bar);
        var total = g[3];
        var from = total * frac;

        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon(bandPolygon(bar, g, from, total, ERASE, frac == 0));
        dc.setColor(track, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon(bandPolygon(bar, g, from, total, HALF, frac == 0));
        if (frac > 0) {
            var p = offset(bar, g, from, 0);
            dc.setColor(mix(c1, c2, frac), Graphics.COLOR_TRANSPARENT);
            var pts = [];
            for (var i = 0; i < 32; i++) {
                var a = Math.PI * i / 16;
                pts.add([p[0] + HALF * Math.cos(a), p[1] + HALF * Math.sin(a)]);
            }
            dc.fillPolygon(pts);
        }
    }

    // Point at length s along the bar, moved d to the outer side (negative d: inner side).
    private function offset(bar as Array, g as Array, s, d) as Array {
        var r = g[0];
        var lv = g[1];
        var la = g[2];
        if (s <= lv) {
            return [bar[0] - d, bar[1] + s];
        }
        if (s <= lv + la) {
            var a = Math.PI + (s - lv) / la * Math.PI / 2;
            return [CORNER_X + (r + d) * Math.cos(a), CORNER_Y - (r + d) * Math.sin(a)];
        }
        return [CORNER_X + (s - lv - la), bar[2] + d];
    }

    // One polygon (at most 64 points) covering the bar from length s0 to the end with half width h:
    // round end on the right, round start at the top when capStart. Same as tools/curve_geom.py.
    private function bandPolygon(bar as Array, g as Array, s0, s1, h, capStart as Boolean) as Array {
        var lv = g[1];
        var la = g[2];
        var samples = [s0];
        if (s0 < lv && lv < s1) {
            samples.add(lv);
        }
        var a = s0 > lv ? s0 : lv;
        var b = s1 < lv + la ? s1 : lv + la;
        if (a < b) {
            var n = Math.ceil(ARC_STEPS * (b - a) / la).toNumber();
            if (n < 1) {
                n = 1;
            }
            for (var i = 1; i < n; i++) {
                samples.add(a + (b - a) * i / n);
            }
        }
        if (s0 < lv + la && lv + la < s1) {
            samples.add(lv + la);
        }
        samples.add(s1);

        var pts = [];
        for (var i = 0; i < samples.size(); i++) {
            pts.add(offset(bar, g, samples[i], h));
        }
        // round end, travelling right: from below, round the front, to above
        var c = offset(bar, g, s1, 0);
        for (var i = 1; i < CAP_STEPS; i++) {
            var t = Math.toRadians(90 - 180.0 * i / CAP_STEPS);
            pts.add([c[0] + h * Math.cos(t), c[1] + h * Math.sin(t)]);
        }
        for (var i = samples.size() - 1; i >= 0; i--) {
            pts.add(offset(bar, g, samples[i], -h));
        }
        if (capStart) {
            // round start, travelling down: from the right, over the top, to the left
            c = offset(bar, g, s0, 0);
            for (var i = 1; i < CAP_STEPS; i++) {
                var t = Math.toRadians(-180.0 * i / CAP_STEPS);
                pts.add([c[0] + h * Math.cos(t), c[1] + h * Math.sin(t)]);
            }
        }
        return pts;
    }

    // [corner radius, vertical length, corner length, total length]
    private function barParts(bar as Array) as Array {
        var r = CORNER_X - bar[0];
        var lv = (CORNER_Y - bar[1]).toFloat();
        var la = Math.PI * r / 2.0;
        return [r, lv, la, lv + la + (X_END - CORNER_X)];
    }

    private function drawBattery(dc as Graphics.Dc, dx, dy, level, color as Number) as Void {
        var x = INFO_X + dx;
        var by = _infoRows[2] - 7 + dy;
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(2);
        dc.drawRoundedRectangle(x, by - 5, 19, 10, 2);
        dc.setPenWidth(1);
        dc.fillRectangle(x + 19, by - 2, 2, 4);
        dc.fillRectangle(x + 2, by - 3, 15 * level / 100, 6);
        text(dc, x + 26, _infoRows[2] + dy, _fInfo, level.format("%d") + "%");
    }

    // ---- data ----

    private function hourText(clock) as String {
        var h = clock.hour;
        if (!System.getDeviceSettings().is24Hour) {
            h = h % 12;
            if (h == 0) {
                h = 12;
            }
            return h.format("%d");
        }
        return h.format("%02d");
    }

    private function dateText() as String {
        var info = Gregorian.info(Time.now(), Time.FORMAT_SHORT);
        return _days[info.day_of_week - 1] + " " + info.day.format("%02d");
    }

    // [temperature, icon index] or null
    private function weatherNow() {
        if (!(Toybox has :Weather)) {
            return null;
        }
        var cc = Weather.getCurrentConditions();
        if (cc == null || cc.temperature == null) {
            return null;
        }
        var t = cc.temperature;
        if (System.getDeviceSettings().temperatureUnits == System.UNIT_STATUTE) {
            t = t * 9.0 / 5.0 + 32;
        }
        return [Math.round(t).toNumber(), weatherIcon(cc.condition)];
    }

    // 0 sun, 1 sun and cloud, 2 cloud, 3 rain
    private function weatherIcon(c) as Number {
        if (c == null) {
            return 2;
        }
        if (c == Weather.CONDITION_CLEAR || c == Weather.CONDITION_MOSTLY_CLEAR || c == Weather.CONDITION_FAIR) {
            return 0;
        }
        if (c == Weather.CONDITION_PARTLY_CLOUDY || c == Weather.CONDITION_PARTLY_CLEAR
                || c == Weather.CONDITION_THIN_CLOUDS) {
            return 1;
        }
        var wet = [Weather.CONDITION_RAIN, Weather.CONDITION_LIGHT_RAIN, Weather.CONDITION_HEAVY_RAIN,
            Weather.CONDITION_DRIZZLE, Weather.CONDITION_SHOWERS, Weather.CONDITION_LIGHT_SHOWERS,
            Weather.CONDITION_HEAVY_SHOWERS, Weather.CONDITION_SCATTERED_SHOWERS,
            Weather.CONDITION_CHANCE_OF_SHOWERS, Weather.CONDITION_THUNDERSTORMS,
            Weather.CONDITION_SCATTERED_THUNDERSTORMS, Weather.CONDITION_CHANCE_OF_THUNDERSTORMS,
            Weather.CONDITION_CLOUDY_CHANCE_OF_RAIN, Weather.CONDITION_FREEZING_RAIN,
            Weather.CONDITION_UNKNOWN_PRECIPITATION];
        return wet.indexOf(c) >= 0 ? 3 : 2;
    }

    private function lastBodyBattery() {
        if (!(Toybox has :SensorHistory) || !(SensorHistory has :getBodyBatteryHistory)) {
            return null;
        }
        var it = SensorHistory.getBodyBatteryHistory({:period => 1, :order => SensorHistory.ORDER_NEWEST_FIRST});
        if (it == null) {
            return null;
        }
        var sample = it.next();
        if (sample == null || sample.data == null || sample.data < 0) {
            return null;
        }
        return Math.round(sample.data).toNumber();
    }

    private function thousands(n as Number) as String {
        if (n < 1000) {
            return n.format("%d");
        }
        return (n / 1000).format("%d") + "." + (n % 1000).format("%03d");
    }

    // colour between a and b, t from 0 to 1
    private function mix(a as Number, b as Number, t) as Number {
        var ar = (a >> 16) & 0xFF;
        var ag = (a >> 8) & 0xFF;
        var ab = a & 0xFF;
        var r = (ar + (((b >> 16) & 0xFF) - ar) * t + 0.5).toNumber();
        var g = (ag + (((b >> 8) & 0xFF) - ag) * t + 0.5).toNumber();
        var bl = (ab + ((b & 0xFF) - ab) * t + 0.5).toNumber();
        return (r << 16) | (g << 8) | bl;
    }
}
