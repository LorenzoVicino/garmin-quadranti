import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

// [first colour, second colour, empty part of the bars, seconds] (CurveLayout.mc)
function themeColors(i) as Array<Number> {
    return $.gThemes[i];
}

function buildColorMenu() as WatchUi.Menu2 {
    var menu = new WatchUi.Menu2({:title => WatchUi.loadResource(Rez.Strings.ColorTitle)});
    var names = $.gThemeNames;
    var active = WatchUi.loadResource(Rez.Strings.Active);
    for (var i = 0; i < names.size(); i++) {
        menu.addItem(new WatchUi.MenuItem(names[i], i == $.gTheme ? active : null, i, {}));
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
