import Toybox.Lang;
import Toybox.Math;

//! Small pure formatting helpers, kept apart from the view so they can be
//! unit tested.
module Fmt {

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

    //! UTC ("Zulu") time as a military time group, e.g. "0456Z".
    //! @param local  minutes after local midnight
    //! @param offset local time minus UTC, seconds
    function zulu(local as Number, offset as Number) as String {
        var m = (local - offset / 60) % 1440;
        if (m < 0) {
            m += 1440;
        }
        return (m / 60).format("%02d") + (m % 60).format("%02d") + "Z";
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
