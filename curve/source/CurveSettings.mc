import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

// first colour (top of the bars, hours, seconds) and second colour (end of the bars)
function themeColors(i) as Array<Number> {
    if (i == 1) {
        return [0x3CD5FF, 0xA6FF3C];
    }
    if (i == 2) {
        return [0xFF3B4E, 0xFFD60A];
    }
    if (i == 3) {
        return [0x3D7BFF, 0xFF4FA3];
    }
    return [0xB58CFF, 0xFF7A1A];
}

function buildColorMenu() as WatchUi.Menu2 {
    var menu = new WatchUi.Menu2({:title => WatchUi.loadResource(Rez.Strings.ColorTitle)});
    var names = [Rez.Strings.Theme0, Rez.Strings.Theme1, Rez.Strings.Theme2, Rez.Strings.Theme3];
    var active = WatchUi.loadResource(Rez.Strings.Active);
    for (var i = 0; i < names.size(); i++) {
        menu.addItem(new WatchUi.MenuItem(WatchUi.loadResource(names[i]), i == $.gTheme ? active : null, i, {}));
    }
    menu.setFocus($.gTheme);
    return menu;
}

class CurveColorDelegate extends WatchUi.Menu2InputDelegate {

    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId();
        if (id instanceof Number) {
            $.gTheme = id;
            Application.Storage.setValue("theme", id);
        }
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
}
