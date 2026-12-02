import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

// colour theme in use, saved on the watch
var gTheme = 0;

class CurveApp extends Application.AppBase {

    function initialize() {
        AppBase.initialize();
    }

    function onStart(state) {
        var saved = Application.Storage.getValue("theme");
        if (saved instanceof Number && saved >= 0 && saved < $.gThemes.size()) {
            $.gTheme = saved;
        }
    }

    function getInitialView() {
        return [new CurveView(), new CurveDelegate()];
    }

    // watch face menu on the watch: choose the colour
    function getSettingsView() {
        return [buildColorMenu(), new CurveColorDelegate()];
    }
}
