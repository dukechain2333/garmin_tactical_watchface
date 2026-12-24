import Toybox.Lang;
import Toybox.Math;

//! Low-precision solar and lunar positions.
//!
//! Everything here runs in 32-bit floats (Monkey C's native Float) and is
//! deliberately small: the series are the "low precision" ones from the
//! Astronomical Almanac.  Checked against astropy over 2026-2028 the Moon's
//! elongation is within 0.35 degrees and sunrise/sunset within one minute.
module Astro {

    //! Unix time of the J2000.0 epoch (2000-01-01 12:00:00 UTC).
    const J2000_UNIX = 946728000;

    //! Reduce an angle in degrees to [0, 360).
    function norm360(x as Float) as Float {
        return x - 360.0 * Math.floor(x / 360.0).toFloat();
    }

    //! Days since J2000.0.  The split into whole days and a remainder is done
    //! in integers first because a Float cannot hold a Unix time exactly.
    function daysSinceJ2000(unix as Number) as Float {
        var rel = unix - J2000_UNIX;
        var whole = rel / 86400;
        var rest = rel - whole * 86400;
        return whole.toFloat() + rest.toFloat() / 86400.0;
    }

    //! Mean longitude of the Sun in degrees.
    function sunMeanLon(d as Float) as Float {
        return norm360(280.460 + 0.9856474 * d);
    }

    //! Ecliptic longitude of the Sun in degrees.
    function sunLon(d as Float) as Float {
        var g = Math.toRadians(norm360(357.528 + 0.9856003 * d));
        return norm360(sunMeanLon(d) + 1.915 * Math.sin(g).toFloat() + 0.020 * Math.sin(2.0 * g).toFloat());
    }

    //! One periodic term of the lunar longitude series.
    function term(amp as Float, a as Float, b as Float, t as Float) as Float {
        return amp * Math.sin(Math.toRadians(norm360(a + b * t))).toFloat();
    }

    //! Ecliptic longitude of the Moon in degrees.
    function moonLon(d as Float) as Float {
        var t = d / 36525.0;
        return norm360(218.32 + 481267.881 * t
            + term(6.29, 135.0, 477198.87, t)
            - term(1.27, 259.3, -413335.36, t)
            + term(0.66, 235.7, 890534.22, t)
            + term(0.21, 269.9, 954397.74, t)
            - term(0.19, 357.5, 35999.05, t)
            - term(0.11, 186.5, 966404.03, t));
    }

    //! Position in the lunar cycle: 0 = new, 0.25 = first quarter,
    //! 0.5 = full, 0.75 = last quarter.
    function moonPhase(unix as Number) as Float {
        var d = daysSinceJ2000(unix);
        return norm360(moonLon(d) - sunLon(d)) / 360.0;
    }

    //! Illuminated fraction of the lunar disc (0..1) for a cycle position.
    function moonIllumination(phase as Float) as Float {
        return (1.0 - Math.cos(phase * 2.0 * Math.PI).toFloat()) / 2.0;
    }

    //! Sunrise and sunset for the Sun as it stands at day number d.
    //! @return [rise, set] in minutes after local midnight, or null when the
    //!         Sun does not cross the horizon (polar day or polar night)
    function sunEvent(d as Float, lat as Float, lon as Float, tzMin as Float) as Array<Float>? {
        var lam = Math.toRadians(sunLon(d));
        var eps = Math.toRadians(23.439 - 0.0000004 * d);
        var sinLam = Math.sin(lam).toFloat();
        var ra = Math.toDegrees(Math.atan2(Math.cos(eps).toFloat() * sinLam, Math.cos(lam))).toFloat();
        var dec = Math.asin(Math.sin(eps).toFloat() * sinLam).toFloat();

        // equation of time, minutes
        var eot = 4.0 * (norm360(sunMeanLon(d) - ra + 180.0) - 180.0);
        var noon = 720.0 - 4.0 * lon - eot + tzMin;

        // -0.014538 = cos(90.833 deg): refraction plus the solar semi-diameter
        var phi = Math.toRadians(lat);
        var cosH = (-0.014538 - Math.sin(phi).toFloat() * Math.sin(dec).toFloat())
            / (Math.cos(phi).toFloat() * Math.cos(dec).toFloat());
        if (cosH > 1.0 || cosH < -1.0) {
            return null;
        }
        var ha = 4.0 * Math.toDegrees(Math.acos(cosH)).toFloat();
        return [noon - ha, noon + ha] as Array<Float>;
    }

    //! Today's sunrise and sunset.
    //! @param noonUnix Unix time of local noon on the day of interest
    //! @param lat      latitude in degrees, north positive
    //! @param lon      longitude in degrees, east positive
    //! @param tzMin    local time minus UTC, in minutes
    //! @return [rise, set] as whole minutes after local midnight (0..1439),
    //!         or null during polar day / polar night
    function sunTimes(noonUnix as Number, lat as Float, lon as Float, tzMin as Float) as Array<Number>? {
        var d = daysSinceJ2000(noonUnix);
        var e = sunEvent(d, lat, lon, tzMin);
        if (e == null) {
            return null;
        }
        // refine once: evaluate the Sun at the event times rather than at noon
        var rise = e[0];
        var set = e[1];
        var r = sunEvent(d + (rise - 720.0) / 1440.0, lat, lon, tzMin);
        if (r != null) {
            rise = r[0];
        }
        var s = sunEvent(d + (set - 720.0) / 1440.0, lat, lon, tzMin);
        if (s != null) {
            set = s[1];
        }
        return [wrapMinutes(rise), wrapMinutes(set)] as Array<Number>;
    }

    //! Round to the nearest minute and wrap into a single day.
    function wrapMinutes(m as Float) as Number {
        var n = Math.round(m).toNumber() % 1440;
        if (n < 0) {
            n += 1440;
        }
        return n;
    }
}
