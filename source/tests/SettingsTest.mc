import Toybox.Application;
import Toybox.Lang;
import Toybox.Test;
import Toybox.WatchUi;

//! A switch is off until set, follows the menu item, and ignores junk.
(:test)
function testSettingsSwitch(logger as Logger) as Boolean {
    var key = Settings.LIGHT;
    Application.Storage.deleteValue(key);
    var ok = !Settings.isOn(key);

    var item = new WatchUi.ToggleMenuItem("Theme", null, key, true, null);
    var delegate = new SettingsDelegate();
    delegate.onSelect(item);
    ok = ok && Settings.isOn(key);

    item.setEnabled(false);
    delegate.onSelect(item);
    ok = ok && !Settings.isOn(key);

    Application.Storage.setValue(key, 5);
    ok = ok && !Settings.isOn(key);

    Application.Storage.deleteValue(key);
    return ok;
}

//! The menu offers every switch, each reflecting what is stored.
(:test)
function testSettingsMenu(logger as Logger) as Boolean {
    Application.Storage.setValue(Settings.LIGHT, true);
    Application.Storage.deleteValue(Settings.AMBIENT);
    Application.Storage.deleteValue(Settings.ZULU);
    var menu = Settings.menu();
    var light = menu.getItem(menu.findItemById(Settings.LIGHT));
    var ambient = menu.getItem(menu.findItemById(Settings.AMBIENT));
    var zulu = menu.getItem(menu.findItemById(Settings.ZULU));
    Application.Storage.deleteValue(Settings.LIGHT);
    return (light instanceof WatchUi.ToggleMenuItem) && light.isEnabled()
        && (ambient instanceof WatchUi.ToggleMenuItem) && !ambient.isEnabled()
        && (zulu instanceof WatchUi.ToggleMenuItem) && !zulu.isEnabled();
}
