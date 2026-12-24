import Toybox.Lang;
import Toybox.Math;
import Toybox.Test;

(:test)
function testZone(logger as Logger) as Boolean {
    var cases = [
        [28800, "UTC+8"], [0, "UTC+0"], [-21600, "UTC-6"], [19800, "UTC+5:30"],
        [20700, "UTC+5:45"], [-12600, "UTC-3:30"], [50400, "UTC+14"], [-43200, "UTC-12"]
    ];
    var ok = true;
    for (var i = 0; i < cases.size(); i++) {
        var got = Fmt.zone(cases[i][0] as Number);
        if (!got.equals(cases[i][1])) {
            logger.error(cases[i][0] + " -> " + got + ", expected " + cases[i][1]);
            ok = false;
        }
    }
    return ok;
}

(:test)
function testHhmm(logger as Logger) as Boolean {
    return Fmt.hhmm(null).equals("--:--") && Fmt.hhmm(0).equals("00:00")
        && Fmt.hhmm(453).equals("07:33") && Fmt.hhmm(1439).equals("23:59");
}

//! Headings arrive in radians and may be negative (-pi..pi) or beyond 2*pi.
(:test)
function testDegrees(logger as Logger) as Boolean {
    var cases = [[0.0, 0], [1.5708, 90], [3.14159, 180], [-1.5708, 270], [-0.0087, 0], [6.2831, 0], [-3.1, 182], [7.0, 41]];
    var ok = true;
    for (var i = 0; i < cases.size(); i++) {
        var got = Fmt.degrees(cases[i][0] as Float);
        if (got != cases[i][1]) {
            logger.error(cases[i][0] + " rad -> " + got + ", expected " + cases[i][1]);
            ok = false;
        }
    }
    return ok;
}

//! Each compass point owns the 45 degrees centred on it.
(:test)
function testPoint(logger as Logger) as Boolean {
    var cases = [[0, "N"], [22, "N"], [23, "NE"], [45, "NE"], [67, "NE"], [68, "E"], [90, "E"], [135, "SE"],
                 [180, "S"], [225, "SW"], [270, "W"], [292, "W"], [293, "NW"], [337, "NW"], [338, "N"], [359, "N"]];
    var ok = true;
    for (var i = 0; i < cases.size(); i++) {
        var got = Fmt.point(cases[i][0] as Number);
        if (!got.equals(cases[i][1])) {
            logger.error(cases[i][0] + " deg -> " + got + ", expected " + cases[i][1]);
            ok = false;
        }
    }
    return ok;
}

(:test)
function testTrendIcon(logger as Logger) as Boolean {
    return Fmt.trendIcon(3.0).equals("D") && Fmt.trendIcon(1.6).equals("D")
        && Fmt.trendIcon(1.0).equals("E") && Fmt.trendIcon(0.5).equals("E")
        && Fmt.trendIcon(0.2).equals("F") && Fmt.trendIcon(0.0).equals("F") && Fmt.trendIcon(-0.4).equals("F")
        && Fmt.trendIcon(-0.5).equals("G") && Fmt.trendIcon(-1.5).equals("G")
        && Fmt.trendIcon(-1.6).equals("H") && Fmt.trendIcon(-9.0).equals("H");
}

(:test)
function testBattery(logger as Logger) as Boolean {
    var cases = [[18.6, "18", "d"], [1.0, "1", "d"], [99.9, "99", "d"], [100.0, "99+", "d"], [4000.0, "99+", "d"],
                 [0.99, "23", "h"], [0.4, "9", "h"], [0.0, "0", "h"]];
    var ok = true;
    for (var i = 0; i < cases.size(); i++) {
        var got = Fmt.battery(cases[i][0] as Float);
        if (!got[0].equals(cases[i][1]) || !got[1].equals(cases[i][2])) {
            logger.error(cases[i][0] + " days -> " + got + ", expected " + cases[i][1] + cases[i][2]);
            ok = false;
        }
    }
    return ok;
}
