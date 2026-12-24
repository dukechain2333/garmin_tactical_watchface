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

//! Zulu time is the local time minus the zone offset, wrapped into a day.
(:test)
function testZulu(logger as Logger) as Boolean {
    // minutes after local midnight, zone offset in seconds, expected group
    var cases = [
        [22 * 60 + 56, -21600, "0456Z"],     // 22:56 at UTC-6 is 04:56 next day
        [30, 28800, "1630Z"],                // 00:30 at UTC+8 is 16:30 the day before
        [5 * 60 + 45, 20700, "0000Z"],       // 05:45 at UTC+5:45
        [12 * 60, 0, "1200Z"],
        [23 * 60 + 59, -43200, "1159Z"]
    ];
    var ok = true;
    for (var i = 0; i < cases.size(); i++) {
        var got = Fmt.zulu(cases[i][0] as Number, cases[i][1] as Number);
        if (!got.equals(cases[i][2])) {
            logger.error(cases[i][0] + " min at " + cases[i][1] + " s -> " + got + ", expected " + cases[i][2]);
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
