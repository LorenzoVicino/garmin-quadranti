import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

class ModulareApp extends Application.AppBase {

    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() {
        return [new ModulareView(), new ModulareDelegate()];
    }
}
