import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

//! Application entry point: a single watch face view.
class TacFaceApp extends Application.AppBase {

    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() as [Views] or [Views, InputDelegates] {
        return [ new TacFaceView() ];
    }
}
