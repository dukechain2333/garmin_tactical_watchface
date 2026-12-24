import Toybox.Activity;
import Toybox.Application;
import Toybox.Lang;
import Toybox.Math;
import Toybox.Position;
import Toybox.SensorHistory;
import Toybox.System;
import Toybox.Time;
import Toybox.Weather;

//! Everything the face shows apart from the clock itself.
//!
//! update() is called on every redraw (once a minute asleep, once a second
//! awake) and keeps each reading as fresh as it needs to be: the heading is
//! read every time, the pressure history every few minutes, the Sun once a
//! day.  Every source can be missing, so every field can be null.
class FieldData {

    //! Number of columns in the pressure graph.
    const GRAPH_BINS = 45;
    //! Height of the pressure graph in pixels.
    const GRAPH_H = 11;
    //! Marks a graph column that has no samples.
    const GRAPH_EMPTY = 255;

    //! History window behind the graph, seconds.  The Instinct 2X keeps
    //! 180 samples two minutes apart, i.e. exactly six hours.
    private const GRAPH_SPAN = 21600;
    //! Reference interval for the pressure tendency, seconds.
    private const TREND_SPAN = 10800;

    //! Local time minus UTC, seconds.
    var zone as Number = 0;
    //! Compass heading in radians, clockwise from north; null if unavailable.
    var heading as Float? = null;
    //! Altitude in metres.
    var altitude as Float? = null;
    //! Barometric pressure in hPa (reduced to sea level when the watch offers it).
    var pressure as Float? = null;
    //! Pressure change over the last three hours in hPa; null until there is
    //! at least half an hour of history.
    var trend as Float? = null;
    //! Pressure graph: one byte per column, 0..GRAPH_H-1 or GRAPH_EMPTY.
    var graph as ByteArray;

    //! Battery life left, in days; null on firmware that does not report it.
    var battDays as Float? = null;
    //! Battery charge, percent.
    var battPct as Float = 0.0;
    //! True while on the charger.
    var charging as Boolean = false;

    //! Sunrise / sunset, minutes after local midnight; null without a
    //! position or during polar day or night.
    var sunrise as Number? = null;
    var sunset as Number? = null;
    //! Position in the lunar cycle, 0..1 (0 new, 0.5 full).
    var moon as Float = 0.0;
    //! True when the observer is south of the equator (the Moon looks mirrored).
    var southern as Boolean = false;

    //! Show the pressure as measured instead of reduced to sea level.
    private var _ambient as Boolean = false;

    private var _lat as Float? = null;
    private var _lon as Float? = null;
    private var _savedLat as Float = 999.0;
    private var _savedLon as Float = 999.0;

    private var _sunKey as Number = -1;
    private var _moonAt as Number = 0;
    private var _baroAt as Number = 0;
    private var _locAt as Number = 0;

    function initialize() {
        graph = new [GRAPH_BINS]b;
        clearGraph();
        // the last known position survives restarts so sunrise and sunset
        // are available immediately
        var lat = Application.Storage.getValue("lat");
        var lon = Application.Storage.getValue("lon");
        if (lat instanceof Float && lon instanceof Float) {
            _lat = lat;
            _lon = lon;
            _savedLat = lat;
            _savedLon = lon;
            southern = lat < 0;
        }
    }

    //! Choose between sea-level (false) and ambient (true) pressure.
    function setAmbient(on as Boolean) as Void {
        if (on != _ambient) {
            _ambient = on;
            _baroAt = 0;    // recompute on the next refresh
        }
    }

    //! Refresh whatever is due.
    //! @param now   Unix time, seconds
    //! @param clock the local clock time for the same instant
    function update(now as Number, clock as System.ClockTime) as Void {
        var info = Activity.getActivityInfo();
        zone = clock.timeZoneOffset;

        heading = null;
        var msl = null;
        var amb = null;
        if (info != null) {
            heading = info.currentHeading;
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

        if (due(now, _locAt, 60)) {
            _locAt = now;
            updateLocation(info, now);
            if (altitude == null) {
                altitude = newestElevation();
            }
        }

        // the live reading for the chosen kind of pressure, if the watch has one
        var live = _ambient ? amb : msl;
        if (due(now, _baroAt, 300)) {
            _baroAt = now;
            updateBaro(live, msl, amb);
        } else if (live != null) {
            pressure = live / 100.0;
        }

        if (due(now, _moonAt, 1800)) {
            _moonAt = now;
            moon = Astro.moonPhase(now);
        }

        updateSun(now, clock);
        applyDemo(self, clock);
    }

    //! Pick the freshest position the system will give a watch face.
    private function updateLocation(info as Activity.Info?, now as Number) as Void {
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

    //! Rebuild the pressure graph and the three-hour tendency.
    //! @param live the current reading of the kind being shown, if any
    //! @param msl  sea-level pressure, Pa
    //! @param amb  ambient pressure, Pa
    private function updateBaro(live as Float?, msl as Float?, amb as Float?) as Void {
        trend = null;
        clearGraph();
        var newest = null;
        var reference = null;
        var refAge = 0;

        if ((Toybox has :SensorHistory) && (SensorHistory has :getPressureHistory)) {
            var it = SensorHistory.getPressureHistory({
                :period => new Time.Duration(GRAPH_SPAN),
                :order => SensorHistory.ORDER_NEWEST_FIRST
            });
            var sum = new [GRAPH_BINS] as Array<Float>;
            var cnt = new [GRAPH_BINS] as Array<Number>;
            for (var i = 0; i < GRAPH_BINS; i++) {
                sum[i] = 0.0;
                cnt[i] = 0;
            }
            var t0 = 0;
            var lo = 0.0;
            var hi = 0.0;
            var s = (it != null) ? it.next() : null;
            while (s != null) {
                var p = s.data;
                if (p != null) {
                    var v = p.toFloat();
                    var when = s.when.value();
                    if (newest == null) {
                        newest = v;
                        t0 = when;
                        lo = v;
                        hi = v;
                    }
                    var age = t0 - when;
                    if (age <= TREND_SPAN + 150) {
                        reference = v;
                        refAge = age;
                    }
                    var bin = GRAPH_BINS - 1 - age * GRAPH_BINS / GRAPH_SPAN;
                    if (bin >= 0 && bin < GRAPH_BINS) {
                        sum[bin] += v;
                        cnt[bin] += 1;
                        if (v < lo) { lo = v; }
                        if (v > hi) { hi = v; }
                    }
                }
                s = it.next();
            }

            if (newest != null) {
                // never zoom in past 2 hPa, so a calm day draws a flat line
                var span = hi - lo;
                if (span < 200.0) {
                    lo -= (200.0 - span) / 2;
                    span = 200.0;
                }
                for (var i = 0; i < GRAPH_BINS; i++) {
                    if (cnt[i] > 0) {
                        graph[i] = Math.round((sum[i] / cnt[i] - lo) / span * (GRAPH_H - 1)).toNumber();
                    }
                }
            }
        }

        var now = (live != null) ? live : ((amb != null) ? amb : newest);
        pressure = (now != null) ? now / 100.0 : null;

        if (newest != null && reference != null && refAge >= 1800) {
            var d = (newest - reference) / 100.0;
            // When the history holds station pressure (its newest sample sits
            // nearer the ambient reading than the sea-level one), express the
            // change at sea level so it matches the figure shown beside it.
            if (!_ambient && msl != null && amb != null && amb > 0 && absf(newest - amb) < absf(newest - msl)) {
                d = d * msl / amb;
            }
            trend = d;
        }
    }

    //! Most recent altitude from the on-board history, for when the live
    //! reading is not available.
    private function newestElevation() as Float? {
        if ((Toybox has :SensorHistory) && (SensorHistory has :getElevationHistory)) {
            var it = SensorHistory.getElevationHistory({ :period => 1, :order => SensorHistory.ORDER_NEWEST_FIRST });
            var s = (it != null) ? it.next() : null;
            var v = (s != null) ? s.data : null;
            if (v != null) {
                return v.toFloat();
            }
        }
        return null;
    }

    private function clearGraph() as Void {
        for (var i = 0; i < GRAPH_BINS; i++) {
            graph[i] = GRAPH_EMPTY;
        }
    }

    //! True when at least `period` seconds have passed since `last` - or
    //! when the clock has been set back, which would otherwise stall updates.
    private function due(now as Number, last as Number, period as Number) as Boolean {
        return now - last >= period || now < last;
    }

    private function absf(x as Float) as Float {
        return x < 0 ? -x : x;
    }
}
