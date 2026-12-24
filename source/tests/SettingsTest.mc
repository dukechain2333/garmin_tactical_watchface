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

//! The menu offers the second zone and both switches, each reflecting what
//! is stored.
(:test)
function testSettingsMenu(logger as Logger) as Boolean {
    Application.Storage.setValue(Settings.LIGHT, true);
    Application.Storage.deleteValue(Settings.AMBIENT);
    Application.Storage.setValue(Settings.ZONE2, 330);
    var menu = Settings.menu();
    var light = menu.getItem(menu.findItemById(Settings.LIGHT));
    var ambient = menu.getItem(menu.findItemById(Settings.AMBIENT));
    var zone = menu.getItem(menu.findItemById(Settings.ZONE2));
    Application.Storage.deleteValue(Settings.LIGHT);
    Application.Storage.deleteValue(Settings.ZONE2);
    return (light instanceof WatchUi.ToggleMenuItem) && light.isEnabled()
        && (ambient instanceof WatchUi.ToggleMenuItem) && !ambient.isEnabled()
        && zone != null && "UTC+5:30".equals(zone.getSubLabel());
}

//! The second zone is UTC+8 until chosen, ignores junk in storage, and the
//! list offers every offset under its usual name.
(:test)
function testSecondZone(logger as Logger) as Boolean {
    Application.Storage.deleteValue(Settings.ZONE2);
    var ok = Settings.secondZone() == 480;

    Application.Storage.setValue(Settings.ZONE2, "junk");
    ok = ok && Settings.secondZone() == 480;

    Settings.setSecondZone(-210);
    ok = ok && Settings.secondZone() == -210;

    var list = Settings.zoneMenu();
    var pick = list.getItem(list.findItemById(-210));
    var last = list.getItem(Settings.OFFSETS.size() - 1);
    ok = ok && pick != null && "UTC-3:30".equals(pick.getLabel())
        && last != null && "UTC+14".equals(last.getLabel());

    Application.Storage.deleteValue(Settings.ZONE2);
    return ok;
}

//! The list of offsets runs west to east without repeats, stays inside the
//! range real zones use, and contains the default.
(:test)
function testOffsets(logger as Logger) as Boolean {
    var o = Settings.OFFSETS;
    var ok = o[0] >= -720 && o[o.size() - 1] <= 840 && o.indexOf(480) >= 0 && o.indexOf(0) >= 0;
    for (var i = 1; i < o.size(); i++) {
        if (o[i] <= o[i - 1] || o[i] % 15 != 0) {
            logger.error("bad offset at " + i + ": " + o[i]);
            ok = false;
        }
    }
    return ok;
}
