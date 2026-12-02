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
        // rounded corners: by distance from their shared centre
        if (x < CORNER_X && y >= CORNER_Y && y < HIT_BOTTOM) {
            var dx = CORNER_X - x;
            var dy = y - CORNER_Y;
            var d = Math.sqrt(dx * dx + dy * dy);
            return _bars[d < $.gSplitR[0] ? 0 : (d < $.gSplitR[1] ? 1 : 2)];
        }
        // horizontal parts and values
        if (y >= HIT_ROWS_TOP && y < HIT_BOTTOM && x < HIT_ROWS_RIGHT) {
            return _bars[y < $.gSplitY[0] ? 0 : (y < $.gSplitY[1] ? 1 : 2)];
        }
        // vertical parts
        if (x >= HIT_COLS_LEFT && x < HIT_COLS_RIGHT && y >= HIT_COLS_TOP && y < CORNER_Y) {
            return _bars[x >= $.gSplitX[0] ? 0 : (x >= $.gSplitX[1] ? 1 : 2)];
        }
        // date, weather, battery column
        if (x >= HIT_COLS_RIGHT && x < HIT_INFO_RIGHT) {
            var types = [
                Complications.COMPLICATION_TYPE_CALENDAR_EVENTS,
                Complications.COMPLICATION_TYPE_CURRENT_WEATHER,
                Complications.COMPLICATION_TYPE_BATTERY
            ];
            for (var i = 0; i < types.size(); i++) {
                if (y >= $.gInfoHit[i][0] && y < $.gInfoHit[i][1]) {
                    return types[i];
                }
            }
        }
        return null;
    }
}
