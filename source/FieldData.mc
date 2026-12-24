import Toybox.Activity;
import Toybox.ActivityMonitor;
import Toybox.Application;
import Toybox.Lang;
import Toybox.Position;
import Toybox.SensorHistory;
import Toybox.System;
import Toybox.Time;
import Toybox.Weather;

//! Everything the face shows apart from the clock itself.
//!
//! update() is called on every redraw - once a minute asleep, once a second
//! for a few seconds after the wrist is raised - and keeps each reading as
//! fresh as it needs to be.  Cheap readings are taken every time.  The two
//! sensor histories behind the pressure curve take about two seconds to
//! read on the watch, so that is left for a moment when nobody is looking
//! (a redraw while asleep, at most every 20 minutes), and the result is
//! saved when the face closes so it is there again the moment it reopens.
//! Every source can be missing, so every field can be null.
class FieldData {

    //! Seconds between reads of the sensor histories.
    private const HISTORY_EVERY = 1200;
    //! A pressure curve older than this is not worth showing.
    private const HISTORY_STALE = 3600;

    //! Local time minus UTC, seconds.
    var zone as Number = 0;

    //! Altitude in metres.
    var altitude as Float? = null;
    //! Barometric pressure in hPa: sea level by default, ambient if chosen.
    var pressure as Float? = null;
    //! Pressure change over the last three hours in hPa; null until there
    //! is at least half an hour of history.
    var trend as Float? = null;
    //! Six-hour pressure curve: one byte per column, oldest first, each
    //! 0..Baro.HEIGHT-1 or Baro.EMPTY.
    var graph as ByteArray;

    //! Battery life left, in days; null on firmware that does not report it.
    var battDays as Float? = null;
    //! Battery charge, percent.
    var battPct as Float = 0.0;
    //! True while on the charger.
    var charging as Boolean = false;

    //! Heart rate in beats per minute; null when the watch is not reading
    //! one.  Kept current only while awake, which is when it is shown.
    var heartRate as Number? = null;

    //! Sunrise / sunset, minutes after local midnight; null without a
    //! position or during polar day or night.
    var sunrise as Number? = null;
    var sunset as Number? = null;
    //! Position in the lunar cycle, 0..1 (0 new, 0.5 full).
    var moon as Float = 0.0;
    //! True when the observer is south of the equator (the Moon looks mirrored).
    var southern as Boolean = false;

    private var _lat as Float? = null;
    private var _lon as Float? = null;
    private var _savedLat as Float = 999.0;
    private var _savedLon as Float = 999.0;

    //! Show the pressure as measured instead of reduced to sea level.
    private var _ambient as Boolean = false;
    //! True if the curve and its reference hold sea-level values.
    private var _reduced as Boolean = false;
    //! Pressure three hours ago in Pa, and how old that reference really is.
    private var _ref as Float? = null;
    private var _refAge as Number = 0;
    //! Newest value of the curve in Pa, for when there is no live reading.
    private var _last as Float? = null;

    private var _bootAt as Number = 0;
    private var _histAt as Number = 0;
    private var _minuteAt as Number = 0;
    private var _pulseAt as Number = 0;
    private var _moonAt as Number = 0;
    private var _sunKey as Number = -1;

    function initialize() {
        graph = new [Baro.BINS]b;
        clearHistory();
        restore();
    }

    //! Choose between sea-level (false) and ambient (true) pressure.
    function setAmbient(on as Boolean) as Void {
        if (on != _ambient) {
            _ambient = on;
            clearHistory();
        }
    }

    //! Refresh whatever is due.
    //! @param now   Unix time, seconds
    //! @param clock the local clock time for the same instant
    //! @param awake true during the once-a-second redraws after a wrist raise
    function update(now as Number, clock as System.ClockTime, awake as Boolean) as Void {
        zone = clock.timeZoneOffset;
        if (_bootAt == 0) {
            _bootAt = now;
        }

        var info = Activity.getActivityInfo();
        var msl = null;
        var amb = null;
        var hr = null;
        if (info != null) {
            hr = info.currentHeartRate;
            if (info.altitude != null) {
                altitude = info.altitude;
            }
            if (info has :meanSeaLevelPressure) {
                msl = info.meanSeaLevelPressure;
            }
            if (info has :ambientPressure) {
                amb = info.ambientPressure;
            }
        }

        var stats = System.getSystemStats();
        battPct = stats.battery;
        charging = (stats has :charging) && stats.charging;
        battDays = (stats has :batteryInDays) ? stats.batteryInDays : null;

        if (due(now, _minuteAt, 60)) {
            _minuteAt = now;
            updateLocation(info);
            if (altitude == null) {
                altitude = newestElevation();
            }
        }
        // Heart rate is only shown while awake.  The live reading when
        // there is one; otherwise the newest recorded sample, looked up on
        // waking and every ten seconds after that.
        if (hr != null) {
            heartRate = hr;
        } else if (awake && due(now, _pulseAt, 10)) {
            _pulseAt = now;
            heartRate = lastHeartRate();
        }

        // Asleep: reread the histories every 20 minutes.  Awake: only if
        // there is still nothing to show a while after start-up, or the
        // curve has gone stale - a redraw that stalls is worse than a
        // curve that is a few minutes old.
        var wait = HISTORY_EVERY;
        if (awake) {
            wait = (_histAt == 0) ? 15 : HISTORY_STALE;
        }
        if (due(now, (_histAt == 0) ? _bootAt : _histAt, wait) || (!awake && _histAt == 0)) {
            _histAt = now;
            loadHistory(now);
        }
        updatePressure(msl, amb);

        if (due(now, _moonAt, 1800)) {
            _moonAt = now;
            moon = Astro.moonPhase(now);
        }
        updateSun(now, clock);
        applyDemo(self, clock);
    }

    // ------------------------------------------------------------ pressure

    //! Derive the figure and the tendency from the live readings.
    private function updatePressure(msl as Float?, amb as Float?) as Void {
        var alt = altitude;
        var reducedNow = (amb != null && alt != null) ? Baro.toSeaLevel(amb, alt) : null;

        // the current value built the same way as the curve, so that its
        // difference to the three-hour reference means something
        var cur = _reduced ? reducedNow : amb;
        if (cur == null) {
            cur = _last;
        }
        var ref = _ref;
        trend = (cur != null && ref != null && _refAge >= 1800) ? (cur - ref) / 100.0 : null;

        // the figure: the watch's own sea-level value when it offers one
        var shown = cur;
        if (!_ambient) {
            if (msl != null) {
                shown = msl;
            } else if (!_reduced && reducedNow != null) {
                shown = reducedNow;
            }
        }
        pressure = (shown != null) ? shown / 100.0 : null;
    }

    //! Rebuild the pressure curve and the tendency reference from the
    //! watch's six hours of history.
    private function loadHistory(now as Number) as Void {
        if (!(Toybox has :SensorHistory) || !(SensorHistory has :getPressureHistory)) {
            return;
        }
        var span = new Time.Duration(Baro.BINS * Baro.BIN_SEC);
        var series = Baro.bin(SensorHistory.getPressureHistory({ :period => span }), now);
        _reduced = false;
        if (!_ambient && (SensorHistory has :getElevationHistory)) {
            var heights = Baro.bin(SensorHistory.getElevationHistory({ :period => span }), now);
            _reduced = Baro.reduce(series, heights, altitude);
        }
        Baro.plot(series, graph);
        _last = Baro.newest(series);
        var ref = Baro.reference(series);
        if (ref != null) {
            _ref = ref[0];
            _refAge = ref[1];
        } else {
            _ref = null;
            _refAge = 0;
        }
    }

    private function clearHistory() as Void {
        for (var i = 0; i < Baro.BINS; i++) {
            graph[i] = Baro.EMPTY;
        }
        _ref = null;
        _refAge = 0;
        _last = null;
        _reduced = false;
        _histAt = 0;
    }

    //! Most recent heart-rate sample, for when there is no live reading.
    private function lastHeartRate() as Number? {
        var s = ActivityMonitor.getHeartRateHistory(1, true).next();
        var hr = (s != null) ? s.heartRate : null;
        return (hr != null && hr != ActivityMonitor.INVALID_HR_SAMPLE) ? hr : null;
    }

    //! Most recent altitude from the on-board history, for when the live
    //! reading is not available.
    private function newestElevation() as Float? {
        if ((Toybox has :SensorHistory) && (SensorHistory has :getElevationHistory)) {
            var it = SensorHistory.getElevationHistory({ :period => 1 });
            var s = (it != null) ? it.next() : null;
            var v = (s != null) ? s.data : null;
            if (v != null) {
                return v.toFloat();
            }
        }
        return null;
    }

    // ------------------------------------------------------- sun and place

    //! Pick the freshest position the system will give a watch face.
    private function updateLocation(info as Activity.Info?) as Void {
        var loc = null;
        var stamp = 0;
        if (info != null && info.currentLocation != null) {
            loc = info.currentLocation;
        } else {
            // the last GPS fix, however old
            var pos = Position.getInfo();
            if (pos.position != null && pos.accuracy != Position.QUALITY_NOT_AVAILABLE) {
                loc = pos.position;
                var w = pos.when;
                stamp = (w != null) ? w.value() : 1;
            }
            // the phone's weather report, which may be newer than that fix
            if (Toybox has :Weather) {
                var cc = Weather.getCurrentConditions();
                if (cc != null && cc.observationLocationPosition != null) {
                    var t = cc.observationTime;
                    var ts = (t != null) ? t.value() : 1;
                    if (loc == null || ts > stamp) {
                        loc = cc.observationLocationPosition;
                    }
                }
            }
        }
        if (loc == null) {
            return;
        }
        var deg = loc.toDegrees();
        var lat = deg[0].toFloat();
        var lon = deg[1].toFloat();
        // an unset position is reported as 180/180 (or 0/0) rather than null
        if (lat > 90.0 || lat < -90.0 || lon > 180.0 || lon < -180.0 || (lat == 0.0 && lon == 0.0)) {
            return;
        }
        _lat = lat;
        _lon = lon;
        southern = lat < 0;
        // persist only after a real move, to spare the flash
        if (absf(lat - _savedLat) > 0.05 || absf(lon - _savedLon) > 0.05) {
            _savedLat = lat;
            _savedLon = lon;
            Application.Storage.setValue("lat", lat);
            Application.Storage.setValue("lon", lon);
            _sunKey = -1;
        }
    }

    //! Recompute sunrise and sunset when the day, zone or place changes.
    private function updateSun(now as Number, clock as System.ClockTime) as Void {
        var lat = _lat;
        var lon = _lon;
        if (lat == null || lon == null) {
            sunrise = null;
            sunset = null;
            return;
        }
        var tz = zone;
        var key = (now + tz) / 86400 * 97 + tz / 900;
        if (key == _sunKey) {
            return;
        }
        _sunKey = key;
        var noon = now - (clock.hour * 3600 + clock.min * 60 + clock.sec) + 43200;
        var t = Astro.sunTimes(noon, lat, lon, tz / 60.0);
        if (t != null) {
            sunrise = t[0];
            sunset = t[1];
        } else {
            sunrise = null;
            sunset = null;
        }
    }

    // --------------------------------------------------------- persistence

    //! Keep the pressure curve across restarts.  The system stops a watch
    //! face whenever the user leaves it; reading the histories again on
    //! every return would stall the first frame.
    function save() as Void {
        if (_histAt > 0 && keepsState()) {
            Application.Storage.setValue("baro", [_histAt, _ambient, _reduced, _ref, _refAge, _last]);
            Application.Storage.setValue("curve", graph);
        }
    }

    private function restore() as Void {
        // the last known position, so sunrise and sunset are there at once
        var lat = Application.Storage.getValue("lat");
        var lon = Application.Storage.getValue("lon");
        if (lat instanceof Float && lon instanceof Float) {
            _lat = lat;
            _lon = lon;
            _savedLat = lat;
            _savedLon = lon;
            southern = lat < 0;
        }

        var b = Application.Storage.getValue("baro");
        var c = Application.Storage.getValue("curve");
        if (!(b instanceof Array) || b.size() != 6 || !(c instanceof ByteArray) || c.size() != Baro.BINS) {
            return;
        }
        var at = b[0];
        var amb = b[1];
        var red = b[2];
        var ref = b[3];
        var age = b[4];
        var last = b[5];
        if (!(at instanceof Number) || !(amb instanceof Boolean) || !(red instanceof Boolean) || !(age instanceof Number)) {
            return;
        }
        var now = Time.now().value();
        if (now - at > HISTORY_STALE || now < at) {
            return;
        }
        // an empty curve is not worth keeping: better to read the history again
        var empty = true;
        for (var i = 0; i < Baro.BINS; i++) {
            if (c[i] != Baro.EMPTY) {
                empty = false;
                break;
            }
        }
        if (empty) {
            return;
        }
        graph = c;
        _histAt = at;
        _ambient = amb;
        _reduced = red;
        _refAge = age;
        _ref = (ref instanceof Float) ? ref : null;
        _last = (last instanceof Float) ? last : null;
    }

    // -------------------------------------------------------------- helpers

    //! True when at least `period` seconds have passed since `last` - or
    //! when the clock has been set back, which would otherwise stall updates.
    private function due(now as Number, last as Number, period as Number) as Boolean {
        return now - last >= period || now < last;
    }

    private function absf(x as Float) as Float {
        return x < 0 ? -x : x;
    }
}
