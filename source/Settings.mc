import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

//! On-watch settings.  A sideloaded face cannot be configured from the
//! phone, so the few choices it offers live in a menu on the watch itself
//! (Watch Face > TacFace > Customize) and are kept in Application.Storage.
module Settings {

    //! Storage key: true for black-on-white instead of white-on-black.
    const LIGHT = "light";
    //! Storage key: true to show the pressure as measured rather than
    //! reduced to sea level.
    const AMBIENT = "amb";

    //! Storage key: true to show UTC ("Zulu") time in place of the UTC offset.
    const ZULU = "zulu";

    //! Read a switch; anything not stored yet counts as off.
    function isOn(key as String) as Boolean {
        var v = Application.Storage.getValue(key);
        return (v instanceof Boolean) && v;
    }

    //! Build the settings menu.
    function menu() as WatchUi.Menu2 {
        var m = new WatchUi.Menu2({ :title => "TacFace" });
        m.addItem(new WatchUi.ToggleMenuItem("Theme",
            { :enabled => "Light", :disabled => "Dark" }, LIGHT, isOn(LIGHT), null));
        m.addItem(new WatchUi.ToggleMenuItem("Pressure",
            { :enabled => "Ambient", :disabled => "Sea level" }, AMBIENT, isOn(AMBIENT), null));
        m.addItem(new WatchUi.ToggleMenuItem("Zone line",
            { :enabled => "Zulu time", :disabled => "UTC offset" }, ZULU, isOn(ZULU), null));
        return m;
    }
}

//! Stores each switch as soon as it is flipped.
class SettingsDelegate extends WatchUi.Menu2InputDelegate {

    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        if (item instanceof WatchUi.ToggleMenuItem) {
            Application.Storage.setValue(item.getId() as String, item.isEnabled());
        }
    }
}
