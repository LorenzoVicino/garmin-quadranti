import Toybox.Complications;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.WatchUi;

// Hold to launch: touching and holding a value opens the matching Garmin screen.
class AnelliDelegate extends WatchUi.WatchFaceDelegate {

    private var _s = 1.0;

    function initialize() {
        WatchFaceDelegate.initialize();
        _s = System.getDeviceSettings().screenWidth / 390.0;
    }

    function onPress(clickEvent as WatchUi.ClickEvent) as Boolean {
        if (!(Toybox has :Complications)) {
            return false;
        }
        var xy = clickEvent.getCoordinates();
        var type = targetAt(xy[0] / _s, xy[1] / _s);
        if (type == null) {
            return false;
        }
        try {
            Complications.exitTo(new Complications.Id(type));
            return true;
        } catch (e) {
            return false;
        }
    }

    private function targetAt(x, y) {
        var dx = x - 195;
        var dy = 195 - y;
        var d = Math.sqrt(dx * dx + dy * dy);
        // the rings, outside the open bottom gap
        var deg = Math.toDegrees(Math.atan2(dy, dx));
        var inGap = deg < -45 && deg > -135;
        if (!inGap) {
            if (d >= 164) {
                return Complications.COMPLICATION_TYPE_STEPS;
            }
            if (d >= 144) {
                return Complications.COMPLICATION_TYPE_BODY_BATTERY;
            }
            if (d >= 124) {
                return Complications.COMPLICATION_TYPE_STRESS;
            }
        }
        if (y >= 96 && y < 132) {
            return Complications.COMPLICATION_TYPE_CALENDAR_EVENTS;
        }
        if (y >= 226 && y < 256) {
            return x < 195 ? Complications.COMPLICATION_TYPE_CURRENT_WEATHER : Complications.COMPLICATION_TYPE_CALORIES;
        }
        if (y >= 258 && y < 292) {
            if (x < 165) {
                return Complications.COMPLICATION_TYPE_STEPS;
            }
            return x > 225 ? Complications.COMPLICATION_TYPE_STRESS : Complications.COMPLICATION_TYPE_BODY_BATTERY;
        }
        if (y >= 320) {
            return Complications.COMPLICATION_TYPE_BATTERY;
        }
        return null;
    }
}
