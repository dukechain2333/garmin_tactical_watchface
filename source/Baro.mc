import Toybox.Lang;
import Toybox.Math;
import Toybox.SensorHistory;

//! Barometer arithmetic: turning the watch's raw histories into a pressure
//! curve and a three-hour tendency that reflect the weather, not the climb.
//!
//! The watch records station pressure and elevation every two minutes and
//! keeps six hours of each.  Station pressure falls about 1 hPa for every
//! 8 m gained, so a walk uphill looks like an approaching storm unless each
//! sample is first reduced to sea level with the elevation recorded beside
//! it.  All series here are GRAPH-sized arrays of column averages, oldest
//! first, with null where the watch has no samples.
module Baro {

    //! Columns in a series: six hours in eight-minute steps.
    const BINS = 45;
    //! Seconds covered by one column.
    const BIN_SEC = 480;
    //! Height of the plotted curve in pixels.
    const HEIGHT = 11;
    //! Plot value of a column without data.
    const EMPTY = 255;
    //! Column that lies three hours back from the newest one.
    const REF_BIN = 22;

    //! Sea-level pressure for a station pressure p measured at h metres
    //! (international barometric formula; same unit out as in).
    function toSeaLevel(p as Float, h as Float) as Float {
        if (h < -500.0) { h = -500.0; }
        if (h > 12000.0) { h = 12000.0; }
        return p * Math.pow(1.0 - 0.0000225577 * h, -5.25588).toFloat();
    }

    //! Average a sensor history into columns by sample age.
    //! @param it  history iterator, any order; may be null
    //! @param now Unix time that the newest column ends at
    function bin(it as SensorHistory.SensorHistoryIterator?, now as Number) as Array<Float?> {
        var sum = new [BINS] as Array<Float>;
        var cnt = new [BINS] as Array<Number>;
        for (var i = 0; i < BINS; i++) {
            sum[i] = 0.0;
            cnt[i] = 0;
        }
        if (it != null) {
            var s = it.next();
            while (s != null) {
                var v = s.data;
                if (v != null) {
                    var i = BINS - 1 - (now - s.when.value()) / BIN_SEC;
                    if (i >= 0 && i < BINS) {
                        sum[i] += v.toFloat();
                        cnt[i] += 1;
                    }
                }
                s = it.next();
            }
        }
        var out = new [BINS] as Array<Float?>;
        for (var i = 0; i < BINS; i++) {
            out[i] = (cnt[i] > 0) ? sum[i] / cnt[i] : null;
        }
        return out;
    }

    //! Reduce a station-pressure series to sea level, in place.
    //! Gaps in the elevation series are bridged with the nearest earlier
    //! value, or the first later one at the start.
    //! @return false, leaving the series untouched, if no elevation is known
    function reduce(pressure as Array<Float?>, elevation as Array<Float?>, fallback as Float?) as Boolean {
        var h = fallback;
        for (var i = 0; i < BINS; i++) {
            var e = elevation[i];
            if (e != null) {
                h = e;
                break;
            }
        }
        if (h == null) {
            return false;
        }
        for (var i = 0; i < BINS; i++) {
            var e = elevation[i];
            if (e != null) {
                h = e;
            }
            var p = pressure[i];
            if (p != null) {
                pressure[i] = toSeaLevel(p, h as Float);
            }
        }
        return true;
    }

    //! The value to measure the tendency against: the column three hours
    //! back, or the nearest one that has data.  With less than three hours
    //! of history the oldest column stands in, as long as it is at least
    //! half an hour old.
    //! @return [value, age in seconds], or null if there is nothing usable
    function reference(series as Array<Float?>) as [Float, Number]? {
        for (var d = 0; d <= 3; d++) {
            for (var k = 0; k < 2; k++) {
                var i = (k == 0) ? REF_BIN - d : REF_BIN + d;
                var v = series[i];
                if (v != null) {
                    return [v, (BINS - 1 - i) * BIN_SEC];
                }
            }
        }
        for (var i = REF_BIN + 4; i <= BINS - 5; i++) {
            var v = series[i];
            if (v != null) {
                return [v, (BINS - 1 - i) * BIN_SEC];
            }
        }
        return null;
    }

    //! Newest value in a series, or null if it is empty.
    function newest(series as Array<Float?>) as Float? {
        for (var i = BINS - 1; i >= 0; i--) {
            var v = series[i];
            if (v != null) {
                return v;
            }
        }
        return null;
    }

    //! Scale a series (in Pa) into plot heights 0..HEIGHT-1.  The vertical
    //! range never shrinks below 2 hPa, so a calm day draws a flat line
    //! instead of amplified sensor noise.
    function plot(series as Array<Float?>, graph as ByteArray) as Void {
        var lo = 0.0;
        var hi = 0.0;
        var any = false;
        for (var i = 0; i < BINS; i++) {
            var v = series[i];
            if (v != null) {
                if (!any || v < lo) { lo = v; }
                if (!any || v > hi) { hi = v; }
                any = true;
            }
        }
        var span = hi - lo;
        if (span < 200.0) {
            lo -= (200.0 - span) / 2;
            span = 200.0;
        }
        for (var i = 0; i < BINS; i++) {
            var v = series[i];
            graph[i] = (v != null) ? Math.round((v - lo) / span * (HEIGHT - 1)).toNumber() : EMPTY;
        }
    }
}
