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
    //! Storage key: UTC offset of the second clock, in minutes.
    const ZONE2 = "tz2";

    //! Offsets on offer for the second clock, in minutes, west to east.
    //! They are fixed offsets: a place that observes daylight saving time
    //! has to be re-chosen when its clocks change.
    const OFFSETS = [-720, -660, -600, -540, -480, -420, -360, -300, -240, -210, -180, -120, -60,
                     0, 60, 120, 180, 210, 240, 270, 300, 330, 345, 360, 390, 420, 480, 540, 570,
                     600, 660, 720, 780, 840];

    //! Read a switch; anything not stored yet counts as off.
    function isOn(key as String) as Boolean {
        var v = Application.Storage.getValue(key);
        return (v instanceof Boolean) && v;
    }

    //! UTC offset of the second clock in minutes; UTC+8 until one is chosen.
    function secondZone() as Number {
        var v = Application.Storage.getValue(ZONE2);
        return (v instanceof Number) ? v : 480;
    }

    //! Choose the second clock's UTC offset, in minutes.
    function setSecondZone(minutes as Number) as Void {
        Application.Storage.setValue(ZONE2, minutes);
    }

    //! Build the settings menu.
    function menu() as WatchUi.Menu2 {
        var m = new WatchUi.Menu2({ :title => "TacFace" });
        m.addItem(new WatchUi.MenuItem("2nd zone", Fmt.zone(secondZone() * 60), ZONE2, null));
        m.addItem(new WatchUi.ToggleMenuItem("Theme",
            { :enabled => "Light", :disabled => "Dark" }, LIGHT, isOn(LIGHT), null));
        m.addItem(new WatchUi.ToggleMenuItem("Pressure",
            { :enabled => "Ambient", :disabled => "Sea level" }, AMBIENT, isOn(AMBIENT), null));
        return m;
    }

    //! Build the list of offsets for the second clock, opened on the
    //! current choice.
    function zoneMenu() as WatchUi.Menu2 {
        var current = secondZone();
        var m = new WatchUi.Menu2({ :title => "2nd zone" });
        for (var i = 0; i < OFFSETS.size(); i++) {
            var o = OFFSETS[i];
            m.addItem(new WatchUi.MenuItem(Fmt.zone(o * 60), null, o, null));
            if (o == current) {
                m.setFocus(i);
            }
        }
        return m;
    }
}

//! Handles the settings menu: switches are stored as they are flipped, and
//! the second-zone entry opens the list of offsets.
class SettingsDelegate extends WatchUi.Menu2InputDelegate {

    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId();
        if (item instanceof WatchUi.ToggleMenuItem) {
            Application.Storage.setValue(id as String, item.isEnabled());
        } else if (Settings.ZONE2.equals(id)) {
            WatchUi.pushView(Settings.zoneMenu(), new ZoneDelegate(item), WatchUi.SLIDE_LEFT);
        }
    }
}

//! Handles the list of offsets: stores the one picked, shows it on the
//! entry that opened the list, and goes back.
class ZoneDelegate extends WatchUi.Menu2InputDelegate {

    private var _entry as WatchUi.MenuItem;

    //! @param entry the settings-menu item whose sub-label shows the choice
    function initialize(entry as WatchUi.MenuItem) {
        Menu2InputDelegate.initialize();
        _entry = entry;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId();
        if (id instanceof Number) {
            Settings.setSecondZone(id);
            _entry.setSubLabel(Fmt.zone(id * 60));
        }
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
}
