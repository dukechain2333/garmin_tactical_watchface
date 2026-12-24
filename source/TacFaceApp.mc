import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

//! Application entry point: the watch face view and its settings menu.
class TacFaceApp extends Application.AppBase {

    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() as [Views] or [Views, InputDelegates] {
        return [ new TacFaceView() ];
    }

    //! The menu behind "Customize" in the watch's watch-face picker.
    function getSettingsView() as [Views] or [Views, InputDelegates] or Null {
        return [ Settings.menu(), new SettingsDelegate() ];
    }
}
