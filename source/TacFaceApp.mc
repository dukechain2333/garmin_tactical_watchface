import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

//! Application entry point: the watch face view and its settings menu.
class TacFaceApp extends Application.AppBase {

    private var _view as TacFaceView? = null;

    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() as [Views] or [Views, InputDelegates] {
        _view = new TacFaceView();
        return [ _view ];
    }

    //! The face is being closed (the user opened a widget, a menu, ...).
    function onStop(state as Dictionary?) as Void {
        var view = _view;
        if (view != null) {
            view.save();
        }
    }

    //! The menu behind "Customize" in the watch's watch-face picker.
    function getSettingsView() as [Views] or [Views, InputDelegates] or Null {
        return [ Settings.menu(), new SettingsDelegate() ];
    }
}
