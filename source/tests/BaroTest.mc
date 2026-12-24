import Toybox.Lang;
import Toybox.Math;
import Toybox.Test;

//! Helpers for the tests below; compiled into test builds only.
(:test)
module BaroTestUtil {

    //! A series with the same value in every column.
    function flat(v as Float?) as Array<Float?> {
        var s = new [Baro.BINS] as Array<Float?>;
        for (var i = 0; i < Baro.BINS; i++) {
            s[i] = v;
        }
        return s;
    }
}

//! Reduction to sea level against the standard atmosphere: 898.75 hPa at
//! 1000 m and 794.95 hPa at 2000 m both correspond to 1013.25 hPa.
(:test)
function testSeaLevel(logger as Logger) as Boolean {
    var a = Baro.toSeaLevel(89875.0, 1000.0);
    var b = Baro.toSeaLevel(79495.0, 2000.0);
    var c = Baro.toSeaLevel(101325.0, 0.0);
    logger.debug("sea level " + a + " " + b + " " + c);
    return a > 101295 && a < 101355 && b > 101295 && b < 101355 && c == 101325.0;
}

//! A climb under steady weather must come out flat: the station pressure
//! falls with every metre gained, the reduced pressure does not.
(:test)
function testReduceClimb(logger as Logger) as Boolean {
    var pressure = new [Baro.BINS] as Array<Float?>;
    var height = new [Baro.BINS] as Array<Float?>;
    for (var i = 0; i < Baro.BINS; i++) {
        var h = 200.0 + 20.0 * i;                    // 200 m up to 1080 m
        height[i] = h;
        pressure[i] = 101800.0 * Math.pow(1.0 - 0.0000225577 * h, 5.25588).toFloat();
    }
    var raw = (pressure[0] as Float) - (pressure[Baro.BINS - 1] as Float);
    var ok = Baro.reduce(pressure, height, null);
    var lo = pressure[0] as Float;
    var hi = lo;
    for (var i = 1; i < Baro.BINS; i++) {
        var v = pressure[i] as Float;
        if (v < lo) { lo = v; }
        if (v > hi) { hi = v; }
    }
    logger.debug("raw fall " + raw + " Pa, reduced spread " + (hi - lo) + " Pa");
    return ok && raw > 9000 && (hi - lo) < 20 && lo > 101780 && hi < 101820;
}

//! Gaps in the elevation record are bridged, a missing record falls back
//! on the current altitude, and with neither nothing is touched.
(:test)
function testReduceGaps(logger as Logger) as Boolean {
    var none = BaroTestUtil.flat(null);

    var p = BaroTestUtil.flat(90000.0);
    var touched = Baro.reduce(p, none, null);
    var ok = !touched && p[0] == 90000.0;

    p = BaroTestUtil.flat(90000.0);
    touched = Baro.reduce(p, none, 1000.0);
    var want = Baro.toSeaLevel(90000.0, 1000.0);
    ok = ok && touched && p[0] == want && p[Baro.BINS - 1] == want;

    // elevation known only in the middle: earlier columns use the first
    // known value, later ones the last
    p = BaroTestUtil.flat(90000.0);
    var h = BaroTestUtil.flat(null);
    h[10] = 500.0;
    h[30] = 1500.0;
    touched = Baro.reduce(p, h, null);
    ok = ok && touched
        && p[0] == Baro.toSeaLevel(90000.0, 500.0)
        && p[20] == Baro.toSeaLevel(90000.0, 500.0)
        && p[40] == Baro.toSeaLevel(90000.0, 1500.0);
    return ok;
}

//! The tendency is measured against the column three hours back, the
//! nearest one with data if that is empty, or the oldest if the record is
//! shorter - but never against something under half an hour old.
(:test)
function testReference(logger as Logger) as Boolean {
    var s = new [Baro.BINS] as Array<Float?>;
    for (var i = 0; i < Baro.BINS; i++) {
        s[i] = 100000.0 + i;
    }
    var r = Baro.reference(s);
    var ok = r != null && r[0] == 100022.0 && r[1] == 22 * 480;

    s[22] = null;
    s[21] = null;
    r = Baro.reference(s);
    ok = ok && r != null && r[0] == 100023.0 && r[1] == 21 * 480;

    // only the last 80 minutes recorded
    for (var i = 0; i < 35; i++) {
        s[i] = null;
    }
    r = Baro.reference(s);
    ok = ok && r != null && r[0] == 100035.0 && r[1] == 9 * 480;

    // only the last 24 minutes recorded: too short to call a tendency
    for (var i = 0; i < 42; i++) {
        s[i] = null;
    }
    ok = ok && Baro.reference(s) == null;
    ok = ok && Baro.newest(s) == 100044.0 && Baro.newest(BaroTestUtil.flat(null)) == null;
    return ok;
}

//! Plot scaling: a calm record sits mid-height, a 4 hPa rise fills the
//! height, missing columns are marked.
(:test)
function testPlot(logger as Logger) as Boolean {
    var g = new [Baro.BINS]b;
    Baro.plot(BaroTestUtil.flat(101300.0), g);
    var ok = g[0] == 5 && g[Baro.BINS - 1] == 5;

    var s = new [Baro.BINS] as Array<Float?>;
    for (var i = 0; i < Baro.BINS; i++) {
        s[i] = 101000.0 + 400.0 * i / (Baro.BINS - 1);
    }
    s[7] = null;
    Baro.plot(s, g);
    ok = ok && g[0] == 0 && g[Baro.BINS - 1] == Baro.HEIGHT - 1 && g[7] == Baro.EMPTY && g[22] == 5;

    Baro.plot(BaroTestUtil.flat(null), g);
    ok = ok && g[0] == Baro.EMPTY && g[44] == Baro.EMPTY;

    // no history at all behaves like an empty record
    var empty = Baro.bin(null, 1798000000);
    ok = ok && empty.size() == Baro.BINS && empty[0] == null && empty[44] == null;
    return ok;
}
