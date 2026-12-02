import Toybox.Complications;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

// Hold to launch: touching and holding a value opens the matching Garmin screen.
// Regions use the same 390 x 390 layout as ModulareView.
class ModulareDelegate extends WatchUi.WatchFaceDelegate {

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
            // the watch has no screen for this value: let the system handle the press
            return false;
        }
    }

    private function targetAt(x, y) {
        if (y < 40) {
            return Complications.COMPLICATION_TYPE_BATTERY;
        }
        if (y < 72) {
            return Complications.COMPLICATION_TYPE_CALENDAR_EVENTS;
        }
        if (y >= 192 && y <= 278 && x >= 47 && x <= 343) {
            return x < 195 ? Complications.COMPLICATION_TYPE_CURRENT_WEATHER : Complications.COMPLICATION_TYPE_CALORIES;
        }
        if (near(x, y, 102)) {
            return Complications.COMPLICATION_TYPE_STEPS;
        }
        if (near(x, y, 195)) {
            return Complications.COMPLICATION_TYPE_BODY_BATTERY;
        }
        if (near(x, y, 288)) {
            return Complications.COMPLICATION_TYPE_STRESS;
        }
        return null;
    }

    // inside one of the rings centred on (cx, 324), with some margin for the finger
    private function near(x, y, cx) as Boolean {
        var dx = x - cx;
        var dy = y - 324;
        return dx * dx + dy * dy <= 46 * 46;
    }
}
