import Toybox.Lang;
import Toybox.Math;

//! Small pure formatting helpers, kept apart from the view so they can be
//! unit tested.
module Fmt {

    const POINTS = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"];

    //! Minutes after midnight as HH:MM, or dashes when unknown.
    function hhmm(m as Number?) as String {
        if (m == null) {
            return "--:--";
        }
        return (m / 60).format("%02d") + ":" + (m % 60).format("%02d");
    }

    //! UTC offset in seconds as "UTC+8", "UTC-3:30", "UTC+0", ...
    function zone(offset as Number) as String {
        var m = offset / 60;
        var sign = "+";
        if (m < 0) {
            sign = "-";
            m = -m;
        }
        var s = "UTC" + sign + (m / 60).format("%d");
        if (m % 60 != 0) {
            s += ":" + (m % 60).format("%02d");
        }
        return s;
    }

    //! Heading in radians (any range) as whole degrees 0..359.
    function degrees(heading as Float) as Number {
        var deg = Math.round(Math.toDegrees(heading)).toNumber() % 360;
        if (deg < 0) {
            deg += 360;
        }
        return deg;
    }

    //! Eight-point compass name for a heading in whole degrees 0..359.
    function point(deg as Number) as String {
        return POINTS[((deg * 2 + 45) / 90) % 8];
    }

    //! Icon-font glyph for a three-hour pressure change in hPa: level below
    //! 0.5, sloped up to 1.6, vertical beyond that.
    function trendIcon(t as Float) as String {
        if (t >= 1.6) { return "D"; }
        if (t >= 0.5) { return "E"; }
        if (t > -0.5) { return "F"; }
        if (t > -1.6) { return "G"; }
        return "H";
    }

    //! Battery life for display, as [figure, unit]: whole days capped at two
    //! digits, or whole hours once less than a day is left.
    function battery(d as Float) as Array<String> {
        if (d >= 100.0) {
            return ["99+", "d"];
        }
        if (d >= 1.0) {
            return [Math.floor(d).toNumber().format("%d"), "d"];
        }
        return [Math.floor(d * 24).toNumber().format("%d"), "h"];
    }
}
