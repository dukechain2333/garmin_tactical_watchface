import Toybox.Lang;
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

//! The second clock: local time shifted by the difference between the two
//! zones, with the number of days it runs ahead or behind.
(:test)
function testElsewhere(logger as Logger) as Boolean {
    // minutes after local midnight, local offset (s), other offset (s),
    // expected minutes there, expected day shift
    var cases = [
        [23 * 60 + 46, -21600, 28800, 13 * 60 + 46, 1],     // Chicago 23:46 -> Beijing 13:46 next day
        [8 * 60, -21600, 28800, 22 * 60, 0],                // 08:00 -> 22:00 the same day
        [9 * 60 + 30, 28800, -21600, 19 * 60 + 30, -1],     // Beijing 09:30 -> Chicago 19:30 the day before
        [12 * 60, 0, 0, 12 * 60, 0],
        [6 * 60, 3600, 20700, 10 * 60 + 45, 0],             // Paris 06:00 -> Kathmandu 10:45
        [23 * 60, -43200, 50400, 60, 2],                    // UTC-12 23:00 -> UTC+14, two days on
        [30, 50400, -43200, 22 * 60 + 30, -2]
    ];
    var ok = true;
    for (var i = 0; i < cases.size(); i++) {
        var c = cases[i];
        var got = Fmt.elsewhere(c[0] as Number, c[1] as Number, c[2] as Number);
        if (got[0] != c[3] || got[1] != c[4]) {
            logger.error("case " + i + ": got " + got + ", expected " + c[3] + " / " + c[4]);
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
