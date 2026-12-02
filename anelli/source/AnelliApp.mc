import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

class AnelliApp extends Application.AppBase {

    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() {
        return [new AnelliView(), new AnelliDelegate()];
    }
}
