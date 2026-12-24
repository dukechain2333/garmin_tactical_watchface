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

    //! The time of day in another zone.
    //! @param local minutes after local midnight
    //! @param zone  local time minus UTC, seconds
    //! @param other the other zone's time minus UTC, seconds
    //! @return [minutes after midnight there, days ahead (+) or behind (-)]
    function elsewhere(local as Number, zone as Number, other as Number) as [Number, Number] {
        var m = local + (other - zone) / 60;
        var days = 0;
        while (m >= 1440) {
            m -= 1440;
            days += 1;
        }
        while (m < 0) {
            m += 1440;
            days -= 1;
        }
        return [m, days];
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
