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

const C_BG = 0x000000;
const C_TEXT = 0xFFFFFF;
const C_DIM = 0x8E8E93;
const C_TRACK = 0x2C2C2E;
const C_TILE = 0x1C1C1E;
const C_SEP = 0x3A3A3C;
const C_ORANGE = 0xFF9F0A;
const C_YELLOW = 0xFFD60A;
const C_RED = 0xFF375F;
const C_GREEN = 0xA6FF3C;
const C_CYAN = 0x3CD5FF;

// Layout for a 390 x 390 round screen; every coordinate is scaled by _s on other sizes.
class ModulareView extends WatchUi.WatchFace {

    private var _fTime, _fTimeAod, _fDate, _fBatt, _fLabel, _fValue, _fSub, _fRing;
    private var _s = 1.0;
    private var _sleeping = false;
    private var _days = ["DOM", "LUN", "MAR", "MER", "GIO", "VEN", "SAB"];
    private var _months = ["GEN", "FEB", "MAR", "APR", "MAG", "GIU", "LUG", "AGO", "SET", "OTT", "NOV", "DIC"];
    private var _aodShift = [[0, 0], [6, 4], [-6, 4], [6, -4], [-6, -4]];

    function initialize() {
        WatchFace.initialize();
    }

    function onLayout(dc as Graphics.Dc) as Void {
        _s = dc.getWidth() / 390.0;
        _fTime = WatchUi.loadResource(Rez.Fonts.Time);
        _fTimeAod = WatchUi.loadResource(Rez.Fonts.TimeAod);
        _fDate = WatchUi.loadResource(Rez.Fonts.Date);
        _fBatt = WatchUi.loadResource(Rez.Fonts.Batt);
        _fLabel = WatchUi.loadResource(Rez.Fonts.Label);
        _fValue = WatchUi.loadResource(Rez.Fonts.Value);
        _fSub = WatchUi.loadResource(Rez.Fonts.Sub);
        _fRing = WatchUi.loadResource(Rez.Fonts.Ring);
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
        dc.setColor(C_BG, C_BG);
        dc.clear();
        if (dc has :setAntiAlias) {
            dc.setAntiAlias(true);
        }
        var clock = System.getClockTime();
        var timeStr = timeText(clock);
        if (_sleeping) {
            drawAod(dc, timeStr, clock.min);
            return;
        }
        var cx = dc.getWidth() / 2;

        var battery = System.getSystemStats().battery;
        text(dc, cx, 16, _fBatt, battery.format("%d") + "%", C_DIM, Graphics.TEXT_JUSTIFY_CENTER);

        var info = Gregorian.info(Time.now(), Time.FORMAT_SHORT);
        var dateStr = _days[info.day_of_week - 1] + " " + info.day.format("%d") + " " + _months[info.month - 1];
        text(dc, cx, 42, _fDate, dateStr, C_ORANGE, Graphics.TEXT_JUSTIFY_CENTER);

        onBaseline(dc, cx, 170, _fTime, timeStr, C_TEXT, Graphics.TEXT_JUSTIFY_CENTER);

        drawTile(dc);
        drawRings(dc);
    }

    // ---- top half ----

    private function timeText(clock) as String {
        var h = clock.hour;
        if (!System.getDeviceSettings().is24Hour) {
            h = h % 12;
            if (h == 0) {
                h = 12;
            }
            return h.format("%d") + ":" + clock.min.format("%02d");
        }
        return h.format("%02d") + ":" + clock.min.format("%02d");
    }

    private function drawAod(dc as Graphics.Dc, timeStr as String, minute as Number) as Void {
        var shift = _aodShift[minute % _aodShift.size()];
        dc.setColor(C_DIM, Graphics.COLOR_TRANSPARENT);
        dc.drawText(dc.getWidth() / 2 + shift[0] * _s, dc.getHeight() / 2 + shift[1] * _s, _fTimeAod, timeStr,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // ---- weather and calories tile ----

    private function drawTile(dc as Graphics.Dc) as Void {
        dc.setColor(C_TILE, C_TILE);
        dc.fillRoundedRectangle(47 * _s, 192 * _s, 296 * _s, 86 * _s, 20 * _s);
        dc.setColor(C_SEP, C_SEP);
        dc.fillRectangle(194 * _s, 206 * _s, 2 * _s, 58 * _s);

        text(dc, 63 * _s, 200, _fLabel, "Meteo", C_YELLOW, Graphics.TEXT_JUSTIFY_LEFT);
        var w = weather();
        if (w != null) {
            drawWeatherIcon(dc, 63 * _s, 226 * _s, w[3]);
            onBaseline(dc, 98 * _s, 251, _fValue, w[0].format("%d") + "°", C_TEXT, Graphics.TEXT_JUSTIFY_LEFT);
            if (w[1] != null && w[2] != null) {
                onBaseline(dc, 63 * _s, 270, _fSub, w[1].format("%d") + "° / " + w[2].format("%d") + "°", C_DIM, Graphics.TEXT_JUSTIFY_LEFT);
            }
        } else {
            onBaseline(dc, 63 * _s, 251, _fValue, "--", C_DIM, Graphics.TEXT_JUSTIFY_LEFT);
        }

        text(dc, 211 * _s, 200, _fLabel, "Calorie", C_RED, Graphics.TEXT_JUSTIFY_LEFT);
        var kcal = ActivityMonitor.getInfo().calories;
        onBaseline(dc, 211 * _s, 251, _fValue, kcal != null ? thousands(kcal) : "--", C_TEXT, Graphics.TEXT_JUSTIFY_LEFT);
        onBaseline(dc, 211 * _s, 270, _fSub, "kcal oggi", C_DIM, Graphics.TEXT_JUSTIFY_LEFT);
    }

    // [temperature, low, high, condition] in the user's units, or null
    private function weather() {
        if (!(Toybox has :Weather)) {
            return null;
        }
        var cc = Weather.getCurrentConditions();
        if (cc == null || cc.temperature == null) {
            return null;
        }
        var f = System.getDeviceSettings().temperatureUnits == System.UNIT_STATUTE;
        return [toUnit(cc.temperature, f), toUnit(cc.lowTemperature, f), toUnit(cc.highTemperature, f), cc.condition];
    }

    private function toUnit(c, fahrenheit as Boolean) {
        if (c == null) {
            return null;
        }
        return fahrenheit ? Math.round(c * 9.0 / 5.0 + 32).toNumber() : Math.round(c).toNumber();
    }

    private function drawWeatherIcon(dc as Graphics.Dc, x, y, cond) as Void {
        var kind = weatherKind(cond);
        dc.setColor(C_YELLOW, Graphics.COLOR_TRANSPARENT);
        if (kind == :sun) {
            dc.fillCircle(x + 14 * _s, y + 11 * _s, 7 * _s);
            dc.setPenWidth(2 * _s);
            for (var i = 0; i < 8; i++) {
                var a = Math.toRadians(i * 45);
                dc.drawLine(x + 14 * _s + 10 * _s * Math.cos(a), y + 11 * _s + 10 * _s * Math.sin(a),
                    x + 14 * _s + 13 * _s * Math.cos(a), y + 11 * _s + 13 * _s * Math.sin(a));
            }
            dc.setPenWidth(1);
            return;
        }
        if (kind == :partly) {
            dc.fillCircle(x + 20 * _s, y + 6 * _s, 6 * _s);
        }
        // cloud
        dc.fillCircle(x + 9 * _s, y + 13 * _s, 6 * _s);
        dc.fillCircle(x + 17 * _s, y + 10 * _s, 8 * _s);
        dc.fillCircle(x + 24 * _s, y + 14 * _s, 5 * _s);
        dc.fillRoundedRectangle(x + 3 * _s, y + 13 * _s, 26 * _s, 7 * _s, 3 * _s);
        if (kind == :rain) {
            dc.setPenWidth(2 * _s);
            for (var i = 0; i < 3; i++) {
                dc.drawLine(x + (9 + i * 7) * _s, y + 23 * _s, x + (7 + i * 7) * _s, y + 28 * _s);
            }
            dc.setPenWidth(1);
        } else if (kind == :snow) {
            for (var i = 0; i < 3; i++) {
                dc.fillCircle(x + (9 + i * 7) * _s, y + 26 * _s, 1.5 * _s);
            }
        } else if (kind == :storm) {
            dc.fillPolygon([[x + 17 * _s, y + 20 * _s], [x + 12 * _s, y + 28 * _s], [x + 16 * _s, y + 28 * _s], [x + 14 * _s, y + 34 * _s], [x + 21 * _s, y + 25 * _s], [x + 17 * _s, y + 25 * _s]]);
        }
    }

    private function weatherKind(cond) as Symbol {
        if (cond == null) {
            return :cloud;
        }
        var sun = [0, 23, 40];
        var partly = [1, 22, 52];
        var rain = [3, 11, 14, 15, 24, 25, 26, 27, 31, 45, 49];
        var snow = [4, 7, 16, 17, 18, 19, 21, 34, 43, 44, 46, 47, 48, 50, 51];
        var storm = [6, 12, 28];
        if (sun.indexOf(cond) >= 0) { return :sun; }
        if (partly.indexOf(cond) >= 0) { return :partly; }
        if (rain.indexOf(cond) >= 0) { return :rain; }
        if (snow.indexOf(cond) >= 0) { return :snow; }
        if (storm.indexOf(cond) >= 0) { return :storm; }
        return :cloud;
    }

    // ---- rings ----

    private function drawRings(dc as Graphics.Dc) as Void {
        var am = ActivityMonitor.getInfo();
        var steps = am.steps;
        var goal = am.stepGoal;
        var stepFrac = (steps != null && goal != null && goal > 0) ? steps.toFloat() / goal : 0.0;
        drawRing(dc, 102, stepFrac, C_GREEN, steps != null ? stepsText(steps) : "--", :steps);

        var bb = lastSample(:getBodyBatteryHistory);
        drawRing(dc, 195, bb != null ? bb / 100.0 : 0.0, C_CYAN, bb != null ? bb.format("%d") : "--", :energy);

        var stress = lastSample(:getStressHistory);
        drawRing(dc, 288, stress != null ? stress / 100.0 : 0.0, C_ORANGE, stress != null ? stress.format("%d") : "--", :stress);
    }

    private function drawRing(dc as Graphics.Dc, x0, frac as Float, color as Number, label as String, icon as Symbol) as Void {
        var x = x0 * _s;
        var y = 324 * _s;
        var r = 33 * _s;
        dc.setPenWidth(7 * _s);
        dc.setColor(C_TRACK, Graphics.COLOR_TRANSPARENT);
        dc.drawCircle(x, y, r);
        if (frac > 0) {
            if (frac > 1.0) {
                frac = 1.0;
            }
            dc.setColor(color, Graphics.COLOR_TRANSPARENT);
            if (frac >= 0.999) {
                dc.drawCircle(x, y, r);
            } else {
                var end = 90 - 360 * frac;
                if (end < 0) {
                    end += 360;
                }
                dc.drawArc(x, y, r, Graphics.ARC_CLOCKWISE, 90, end);
                cap(dc, x, y, r, 90);
                cap(dc, x, y, r, end);
            }
        }
        dc.setPenWidth(1);
        drawIcon(dc, x, 307 * _s, icon, color);
        onBaseline(dc, x, 344, _fRing, label, C_TEXT, Graphics.TEXT_JUSTIFY_CENTER);
    }

    private function cap(dc as Graphics.Dc, x, y, r, deg) as Void {
        var a = Math.toRadians(deg);
        dc.fillCircle(x + r * Math.cos(a), y - r * Math.sin(a), 3.5 * _s);
    }

    private function drawIcon(dc as Graphics.Dc, x, y, icon as Symbol, color as Number) as Void {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        if (icon == :steps) {
            dc.fillEllipse(x - 3 * _s, y - 2 * _s, 2.5 * _s, 4 * _s);
            dc.fillEllipse(x + 3 * _s, y + 2 * _s, 2.5 * _s, 4 * _s);
        } else if (icon == :energy) {
            dc.fillPolygon([[x + 1 * _s, y - 8 * _s], [x - 5 * _s, y + 1 * _s], [x - 1 * _s, y + 1 * _s],
                [x - 2 * _s, y + 8 * _s], [x + 5 * _s, y - 2 * _s], [x + 1 * _s, y - 2 * _s]]);
        } else {
            dc.setPenWidth(2 * _s);
            var px = x - 8 * _s;
            var py = y;
            for (var i = 1; i <= 8; i++) {
                var nx = x - 8 * _s + i * 2 * _s;
                var ny = y + Math.sin(i * Math.PI / 2.0) * 3 * _s;
                dc.drawLine(px, py, nx, ny);
                px = nx;
                py = ny;
            }
            dc.setPenWidth(1);
        }
    }

    private function lastSample(method as Symbol) {
        if (!(Toybox has :SensorHistory)) {
            return null;
        }
        var opts = {:period => 1, :order => SensorHistory.ORDER_NEWEST_FIRST};
        var it = null;
        if (method == :getBodyBatteryHistory) {
            if (SensorHistory has :getBodyBatteryHistory) {
                it = SensorHistory.getBodyBatteryHistory(opts);
            }
        } else if (SensorHistory has :getStressHistory) {
            it = SensorHistory.getStressHistory(opts);
        }
        if (it == null) {
            return null;
        }
        var sample = it.next();
        if (sample == null || sample.data == null || sample.data < 0) {
            return null;
        }
        return Math.round(sample.data).toNumber();
    }

    // ---- text helpers ----

    private function text(dc as Graphics.Dc, x, top, font, str as String, color as Number, justify) as Void {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, top * _s, font, str, justify);
    }

    private function onBaseline(dc as Graphics.Dc, x, baseline, font, str as String, color as Number, justify) as Void {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, baseline * _s - Graphics.getFontAscent(font), font, str, justify);
    }

    private function thousands(n as Number) as String {
        if (n < 1000) {
            return n.format("%d");
        }
        return (n / 1000).format("%d") + "." + (n % 1000).format("%03d");
    }

    private function stepsText(steps as Number) as String {
        if (steps < 1000) {
            return steps.format("%d");
        }
        if (steps >= 10000) {
            return (steps / 1000).format("%d") + "k";
        }
        var tenths = steps / 100;
        return (tenths / 10).format("%d") + "," + (tenths % 10).format("%d") + "k";
    }
}
