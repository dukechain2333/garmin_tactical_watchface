import Toybox.Lang;
import Toybox.Test;

// Reference values come from astropy (full-precision ephemerides); run
// scripts/astro_check.py to reproduce them.

//! Sunrise and sunset must land within a minute of the reference at ten
//! places from the equator to beyond the Arctic Circle.
(:test)
function testSunTimes(logger as Logger) as Boolean {
    // lat, lon, UTC offset (min), Unix time of local noon, rise, set
    // (minutes after local midnight; -1 = the Sun does not rise or set)
    var cases = [
        [39.9042, 116.4074, 480, 1797998400, 453, 1013],     // Beijing 2026-12-23
        [39.9042, 116.4074, 480, 1813550400, 286, 1186],     // Beijing 2027-06-21
        [43.8256, 87.6168, 480, 1805515200, 494, 1221],      // Urumqi 2027-03-20
        [51.5074, -0.1278, 60, 1813575600, 283, 1282],       // London 2027-06-21
        [-33.8688, 151.2093, 660, 1797987600, 342, 1206],    // Sydney 2026-12-23
        [-0.1807, -78.4678, -300, 1821718800, 363, 1089],    // Quito 2027-09-23
        [61.2181, -149.9003, -540, 1798059600, 615, 943],    // Anchorage 2026-12-23
        [27.7172, 85.3240, 345, 1809497700, 322, 1120],      // Kathmandu 2027-05-05
        [69.6492, 18.9553, 60, 1798023600, -1, -1],          // Tromso, polar night
        [69.6492, 18.9553, 120, 1813572000, -1, -1]          // Tromso, midnight sun
    ];
    var ok = true;
    for (var i = 0; i < cases.size(); i++) {
        var c = cases[i];
        var t = Astro.sunTimes(c[3] as Number, c[0] as Float, c[1] as Float, (c[2] as Number).toFloat());
        var rise = c[4] as Number;
        var set = c[5] as Number;
        if (rise < 0) {
            if (t != null) {
                logger.error("case " + i + ": expected no sunrise, got " + t);
                ok = false;
            }
        } else if (t == null) {
            logger.error("case " + i + ": expected " + rise + "/" + set + ", got null");
            ok = false;
        } else {
            var dr = t[0] - rise;
            var ds = t[1] - set;
            logger.debug("case " + i + ": " + Fmt.hhmm(t[0]) + " " + Fmt.hhmm(t[1]) + " (off by " + dr + "/" + ds + " min)");
            if (dr > 1 || dr < -1 || ds > 1 || ds < -1) {
                logger.error("case " + i + ": more than a minute off");
                ok = false;
            }
        }
    }
    return ok;
}

//! The lunar cycle position must stay within 0.5 degrees of elongation
//! (about an hour of phase) through 2035.
(:test)
function testMoonPhase(logger as Logger) as Boolean {
    var cases = [
        [1796777520, 0.0000],   // 2026-12-09 00:52Z new moon
        [1797486180, 0.2500],   // 2026-12-17 05:43Z first quarter
        [1798075680, 0.5000],   // 2026-12-24 01:28Z full moon
        [1798657140, 0.7500],   // 2026-12-30 18:59Z last quarter
        [1806580800, 0.8242],   // 2027-04-01 12:00Z
        [1818298800, 0.4341],   // 2027-08-15 03:00Z
        [1835478000, 0.1383],   // 2028-02-29 23:00Z
        [1907733600, 0.4792],   // 2030-06-15 06:00Z
        [2051222400, 0.7368]    // 2035-01-01 00:00Z
    ];
    var ok = true;
    for (var i = 0; i < cases.size(); i++) {
        var c = cases[i];
        var p = Astro.moonPhase(c[0] as Number);
        var err = p - (c[1] as Float);
        // the cycle wraps: 0.999 and 0.001 are neighbours
        if (err > 0.5) { err -= 1.0; }
        if (err < -0.5) { err += 1.0; }
        logger.debug("case " + i + ": phase " + p.format("%.4f") + " (off by " + (err * 360).format("%.2f") + " deg)");
        if (err > 0.0014 || err < -0.0014) {
            logger.error("case " + i + ": more than 0.5 deg off");
            ok = false;
        }
    }
    return ok;
}

//! Illumination follows the cycle position: dark, half, full, half.
(:test)
function testMoonIllumination(logger as Logger) as Boolean {
    var a = Astro.moonIllumination(0.0);
    var b = Astro.moonIllumination(0.25);
    var c = Astro.moonIllumination(0.5);
    var d = Astro.moonIllumination(0.75);
    logger.debug("illumination " + a + " " + b + " " + c + " " + d);
    return a < 0.001 && b > 0.499 && b < 0.501 && c > 0.999 && d > 0.499 && d < 0.501;
}

//! Day numbers must survive the trip through 32-bit floats.
(:test)
function testDayNumber(logger as Logger) as Boolean {
    var d0 = Astro.daysSinceJ2000(946728000);
    var d1 = Astro.daysSinceJ2000(946728000 + 86400 * 9853 + 43200);
    logger.debug("day numbers " + d0 + " " + d1);
    return d0 == 0.0 && d1 > 9853.499 && d1 < 9853.501;
}

//! Event times wrap into a single day and round to the nearest minute.
(:test)
function testWrapMinutes(logger as Logger) as Boolean {
    return Astro.wrapMinutes(-10.4) == 1430
        && Astro.wrapMinutes(1445.6) == 6
        && Astro.wrapMinutes(719.5) == 720
        && Astro.wrapMinutes(0.2) == 0;
}
