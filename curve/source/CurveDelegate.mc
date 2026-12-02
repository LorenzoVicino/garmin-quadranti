import Toybox.Complications;
import Toybox.Lang;
import Toybox.Math;
import Toybox.WatchUi;

// Hold to launch: touching and holding a bar, a value or a line of the date column opens
// the matching Garmin screen.
class CurveDelegate extends WatchUi.WatchFaceDelegate {

    private var _bars = [
        Complications.COMPLICATION_TYPE_INTENSITY_MINUTES,
        Complications.COMPLICATION_TYPE_BODY_BATTERY,
        Complications.COMPLICATION_TYPE_STEPS
    ];

    function initialize() {
        WatchFaceDelegate.initialize();
    }

    function onPress(clickEvent as WatchUi.ClickEvent) as Boolean {
        if (!(Toybox has :Complications)) {
            return false;
        }
        var xy = clickEvent.getCoordinates();
        var type = targetAt(xy[0], xy[1]);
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
        // rounded corners: by distance from their shared centre (radii 20, 45, 70)
        if (x < CORNER_X && y >= CORNER_Y && y < 306) {
            var dx = CORNER_X - x;
            var dy = y - CORNER_Y;
            var d = Math.sqrt(dx * dx + dy * dy);
            return _bars[d < 32.5 ? 0 : (d < 57.5 ? 1 : 2)];
        }
        // horizontal parts and values (rows at 246, 271, 296)
        if (y >= 233 && y < 306 && x < 300) {
            return _bars[y < 258.5 ? 0 : (y < 283.5 ? 1 : 2)];
        }
        // vertical parts (x 135, 110, 85)
        if (x >= 76 && x < 144 && y >= 40 && y < CORNER_Y) {
            return _bars[x >= 122.5 ? 0 : (x >= 97.5 ? 1 : 2)];
        }
        // date, weather, battery column
        if (x >= 144 && x < 212) {
            if (y >= 156 && y < 180) {
                return Complications.COMPLICATION_TYPE_CALENDAR_EVENTS;
            }
            if (y >= 180 && y < 204) {
                return Complications.COMPLICATION_TYPE_CURRENT_WEATHER;
            }
            if (y >= 204 && y < 228) {
                return Complications.COMPLICATION_TYPE_BATTERY;
            }
        }
        return null;
    }
}
