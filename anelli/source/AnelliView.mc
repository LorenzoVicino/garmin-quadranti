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
const C_ORANGE = 0xFF9F0A;
const C_YELLOW = 0xFFD60A;
const C_GREEN = 0xA6FF3C;
const C_CYAN = 0x3CD5FF;
// dark versions of the ring colours, for the empty part of each ring
const C_GREEN_DIM = 0x24380D;
const C_CYAN_DIM = 0x0D2F38;
const C_ORANGE_DIM = 0x3A2302;

// Three 270 degree arcs open at the bottom, digital time in the middle.
// Layout for a 390 x 390 round screen; coordinates are scaled by _s.
class AnelliView extends WatchUi.WatchFace {

    private var _fTime, _fTimeAod, _fDate, _fRow, _fKcal, _fStat, _fBatt;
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
        _fRow = WatchUi.loadResource(Rez.Fonts.Row);
        _fKcal = WatchUi.loadResource(Rez.Fonts.Kcal);
        _fStat = WatchUi.loadResource(Rez.Fonts.Stat);
        _fBatt = WatchUi.loadResource(Rez.Fonts.Batt);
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
            var shift = _aodShift[clock.min % _aodShift.size()];
            dc.setColor(C_DIM, Graphics.COLOR_TRANSPARENT);
            dc.drawText(dc.getWidth() / 2 + shift[0] * _s, dc.getHeight() / 2 + shift[1] * _s, _fTimeAod, timeStr,
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            return;
        }
        var cx = dc.getWidth() / 2;

        var am = ActivityMonitor.getInfo();
        var steps = am.steps;
        var goal = am.stepGoal;
        var bb = lastSample(:body);
        var stress = lastSample(:stress);

        drawRing(dc, 176, (steps != null && goal != null && goal > 0) ? steps.toFloat() / goal : 0.0, C_GREEN, C_GREEN_DIM);
        drawRing(dc, 155, bb != null ? bb / 100.0 : 0.0, C_CYAN, C_CYAN_DIM);
        drawRing(dc, 134, stress != null ? stress / 100.0 : 0.0, C_ORANGE, C_ORANGE_DIM);

        var info = Gregorian.info(Time.now(), Time.FORMAT_SHORT);
        var dateStr = _days[info.day_of_week - 1] + " " + info.day.format("%d") + " " + _months[info.month - 1];
        dc.setColor(C_ORANGE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, 104 * _s, _fDate, dateStr, Graphics.TEXT_JUSTIFY_CENTER);

        dc.setColor(C_TEXT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, 202 * _s - Graphics.getFontAscent(_fTime), _fTime, timeStr, Graphics.TEXT_JUSTIFY_CENTER);

        // weather and calories
        var row = [];
        var w = weatherNow();
        if (w != null) {
            row.add([w.format("%d") + "°", _fRow, C_YELLOW, 16]);
        }
        var kcal = am.calories;
        row.add([kcal != null ? thousands(kcal) : "--", _fRow, C_TEXT, 3]);
        row.add(["kcal", _fKcal, C_DIM, 0]);
        drawGroup(dc, cx, 246, row);

        // the three ring values, in ring colours
        drawGroup(dc, cx, 280, [
            [steps != null ? stepsText(steps) : "--", _fStat, C_GREEN, 18],
            [bb != null ? bb.format("%d") : "--", _fStat, C_CYAN, 18],
            [stress != null ? stress.format("%d") : "--", _fStat, C_ORANGE, 0]
        ]);

        var battery = System.getSystemStats().battery;
        dc.setColor(C_DIM, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, 330 * _s, _fBatt, battery.format("%d") + "%", Graphics.TEXT_JUSTIFY_CENTER);
    }

    // ---- drawing ----

    // 270 degree arc from bottom left, clockwise, with round ends
    private function drawRing(dc as Graphics.Dc, radius, frac as Float, color as Number, track as Number) as Void {
        var c = dc.getWidth() / 2;
        var r = radius * _s;
        var pen = 17 * _s;
        dc.setPenWidth(pen);
        dc.setColor(track, Graphics.COLOR_TRANSPARENT);
        dc.drawArc(c, c, r, Graphics.ARC_CLOCKWISE, 225, 315);
        cap(dc, c, r, 225, pen);
        cap(dc, c, r, 315, pen);
        if (frac > 0) {
            if (frac > 1.0) {
                frac = 1.0;
            }
            var end = 225 - 270 * frac;
            if (end < 0) {
                end += 360;
            }
            dc.setColor(color, Graphics.COLOR_TRANSPARENT);
            dc.drawArc(c, c, r, Graphics.ARC_CLOCKWISE, 225, end);
            cap(dc, c, r, 225, pen);
            cap(dc, c, r, end, pen);
        }
        dc.setPenWidth(1);
    }

    private function cap(dc as Graphics.Dc, c, r, deg, pen) as Void {
        var a = Math.toRadians(deg);
        dc.fillCircle(c + r * Math.cos(a), c - r * Math.sin(a), pen / 2.0);
    }

    // parts: [text, font, colour, gap after], centred as one line on a shared baseline
    private function drawGroup(dc as Graphics.Dc, cx, baseline, parts as Array) as Void {
        var total = 0;
        for (var i = 0; i < parts.size(); i++) {
            total += dc.getTextWidthInPixels(parts[i][0], parts[i][1]) + parts[i][3] * _s;
        }
        var x = cx - total / 2;
        for (var i = 0; i < parts.size(); i++) {
            var p = parts[i];
            dc.setColor(p[2], Graphics.COLOR_TRANSPARENT);
            dc.drawText(x, baseline * _s - Graphics.getFontAscent(p[1]), p[1], p[0], Graphics.TEXT_JUSTIFY_LEFT);
            x += dc.getTextWidthInPixels(p[0], p[1]) + p[3] * _s;
        }
    }

    // ---- data ----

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
        return Math.round(t).toNumber();
    }

    private function lastSample(kind as Symbol) {
        if (!(Toybox has :SensorHistory)) {
            return null;
        }
        var opts = {:period => 1, :order => SensorHistory.ORDER_NEWEST_FIRST};
        var it = null;
        if (kind == :body) {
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
