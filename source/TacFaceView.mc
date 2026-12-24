import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.WatchUi;

//! The watch face.
//!
//! Screen map (176 x 176, 1-bit).  The visible area is a circle of radius
//! ~100 clipped to the square, with the round sub-window cut out of the top
//! right, so only rows 75..134 are full width:
//!
//!   top-left    sunrise, sunset, moon-phase bar
//!   sub-window  compass while awake (wrist raised), moon disc while asleep
//!   middle band time (24 h) | weekday, seconds, date, time zone
//!   bottom      pressure graph + value + 3 h tendency, altitude, battery days
class TacFaceView extends WatchUi.WatchFace {

    private const DAYS = ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"];
    private const MONTHS = ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"];

    private const LEFT = Graphics.TEXT_JUSTIFY_LEFT;
    private const RIGHT = Graphics.TEXT_JUSTIFY_RIGHT;
    private const CENTER = Graphics.TEXT_JUSTIFY_CENTER;

    private var _data as FieldData;
    private var _awake as Boolean = true;

    private var _lbl as FontResource;   // 6x10, units and captions
    private var _val as FontResource;   // 7x14 bold, values
    private var _ico as FontResource;   // icons

    // sub-window centre and radius; replaced by the real values in onLayout()
    private var _sx as Number = 144;
    private var _sy as Number = 31;
    private var _sr as Number = 31;

    private var _fg as Number = Graphics.COLOR_WHITE;
    private var _bg as Number = Graphics.COLOR_BLACK;

    function initialize() {
        WatchFace.initialize();
        _data = new FieldData();
        _lbl = WatchUi.loadResource(Rez.Fonts.Lbl) as FontResource;
        _val = WatchUi.loadResource(Rez.Fonts.Val) as FontResource;
        _ico = WatchUi.loadResource(Rez.Fonts.Ico) as FontResource;
    }

    function onLayout(dc as Dc) as Void {
        // ask the watch where its sub-window is rather than assuming
        if (WatchUi has :getSubscreen) {
            var box = WatchUi.getSubscreen();
            if (box != null) {
                var x = box.x;
                var y = box.y;
                var w = box.width;
                if (x != null && y != null && w != null) {
                    _sr = w / 2;
                    _sx = x + _sr;
                    _sy = y + _sr;
                }
            }
        }
    }

    //! Shown, or shown again after the settings menu: pick up the settings.
    function onShow() as Void {
        var light = Settings.isOn(Settings.LIGHT);
        _fg = light ? Graphics.COLOR_BLACK : Graphics.COLOR_WHITE;
        _bg = light ? Graphics.COLOR_WHITE : Graphics.COLOR_BLACK;
        _data.setAmbient(Settings.isOn(Settings.AMBIENT));
    }

    //! Wrist raised: the system now redraws once a second for a few seconds.
    function onExitSleep() as Void {
        _awake = true;
        WatchUi.requestUpdate();
    }

    //! Back to one redraw a minute.
    function onEnterSleep() as Void {
        _awake = false;
        WatchUi.requestUpdate();
    }

    function onUpdate(dc as Dc) as Void {
        traceBegin();
        var clock = System.getClockTime();
        var now = Time.now();
        var d = _data;
        d.update(now.value(), clock);

        dc.setColor(_bg, _bg);
        dc.clear();
        dc.setColor(_fg, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(0, 76, 176, 76);
        dc.drawLine(0, 134, 176, 134);

        drawSky(dc);
        drawClock(dc, clock, now);
        drawGround(dc);

        // The compass is only worth showing while the display is live and
        // the watch is actually reporting a heading.
        var heading = d.heading;
        if (_awake && heading != null) {
            drawCompass(dc, heading);
        } else {
            drawMoon(dc, _sx, _sy, 22, d.moon, d.southern);
        }
        trace(d, _awake, clock);
    }

    // ---------------------------------------------------------------- sky

    //! Top-left block: sunrise, sunset and the moon-phase bar.
    private function drawSky(dc as Dc) as Void {
        var d = _data;
        dc.drawText(30, 11, _ico, "A", LEFT);
        dc.drawText(47, 11, _val, Fmt.hhmm(d.sunrise), LEFT);
        dc.drawText(30, 26, _ico, "B", LEFT);
        dc.drawText(47, 26, _val, Fmt.hhmm(d.sunset), LEFT);

        // Moon: a bar that fills over one lunation - new moon at both ends,
        // full moon in the middle - with the four phases marked underneath
        // and the illuminated fraction beside it.
        var x = 7;
        var y = 46;
        var w = 64;
        dc.drawRectangle(x, y, w + 1, 7);
        dc.fillRectangle(x + 2, y + 2, Math.round((w - 3) * d.moon).toNumber(), 3);
        // Glyphs J K L M are ring, right half, disc, left half.  "Lit" must
        // be the light colour, so the set is swapped on the light theme, and
        // mirrored south of the equator.
        var marks;
        if (_fg == Graphics.COLOR_WHITE) {
            marks = d.southern ? "JMLKJ" : "JKLMJ";
        } else {
            marks = d.southern ? "LKJML" : "LMJKL";
        }
        for (var i = 0; i < 5; i++) {
            var mx = x + i * w / 4;
            dc.drawLine(mx, y + 7, mx, y + 9);
            dc.drawText(mx - 3, y + 7, _ico, marks.substring(i, i + 1), LEFT);
        }
        var pct = Math.round(Astro.moonIllumination(d.moon) * 100).toNumber();
        dc.drawText(x + w + 4, y - 4, _val, pct.format("%d") + "%", LEFT);
    }

    // -------------------------------------------------------------- clock

    //! Middle band: the time, with weekday, date and time zone beside it.
    private function drawClock(dc as Dc, clock as System.ClockTime, now as Time.Moment) as Void {
        dc.drawText(2, 75, Graphics.FONT_NUMBER_THAI_HOT,
            clock.hour.format("%02d") + ":" + clock.min.format("%02d"), LEFT);

        var g = Gregorian.info(now, Time.FORMAT_SHORT);
        dc.drawText(108, 78, _val, DAYS[(g.day_of_week as Number) - 1], LEFT);
        if (_awake) {
            dc.drawText(173, 78, _val, ":" + clock.sec.format("%02d"), RIGHT);
        }
        var day = g.day.format("%02d");
        dc.drawText(107, 84, Graphics.FONT_NUMBER_MILD, day, LEFT);
        var dx = 107 + dc.getTextWidthInPixels(day, Graphics.FONT_NUMBER_MILD) + 4;
        dc.drawText(dx, 103, _val, MONTHS[(g.month as Number) - 1], LEFT);
        dc.drawText(108, 117, _val, Fmt.zone(_data.zone), LEFT);
    }

    // ------------------------------------------------------------- ground

    //! Bottom block: pressure on the first row, altitude and battery on the second.
    private function drawGround(dc as Dc) as Void {
        var d = _data;

        // six-hour pressure graph, oldest on the left
        var bins = d.graph;
        for (var i = 0; i < bins.size(); i++) {
            var h = bins[i];
            if (h != d.GRAPH_EMPTY) {
                dc.fillRectangle(11 + i, 148 - h, 1, h + 1);
            }
        }

        var x = 60;
        var p = d.pressure;
        var text = (p != null) ? Math.round(p).toNumber().format("%d") : "----";
        dc.drawText(x, 137, _val, text, LEFT);
        x += dc.getTextWidthInPixels(text, _val) + 2;
        dc.drawText(x, 141, _lbl, "hPa", LEFT);
        var t = d.trend;
        if (t != null) {
            dc.drawText(x + 22, 137, _ico, Fmt.trendIcon(t), LEFT);
            dc.drawText(x + 34, 137, _val, t.format("%+.1f"), LEFT);
        }

        // second row: measured first, then centred as a whole
        var metric = System.getDeviceSettings().elevationUnits == System.UNIT_METRIC;
        var alt = d.altitude;
        var altText = "----";
        if (alt != null) {
            altText = Math.round(metric ? alt : alt * 3.28084).toNumber().format("%d");
        }
        var altUnit = metric ? "m" : "ft";

        var days = d.battDays;
        var batText;
        var batUnit;
        if (days != null) {
            var b = Fmt.battery(days);
            batText = b[0];
            batUnit = b[1];
        } else {
            batText = Math.round(d.battPct).toNumber().format("%d");
            batUnit = "%";
        }

        var altW = 14 + dc.getTextWidthInPixels(altText, _val) + 2 + dc.getTextWidthInPixels(altUnit, _lbl);
        var batW = 21 + dc.getTextWidthInPixels(batText, _val) + 2 + dc.getTextWidthInPixels(batUnit, _lbl);
        if (d.charging) {
            batW += 8;
        }
        x = 88 - (altW + 14 + batW) / 2;

        dc.drawText(x, 152, _ico, "C", LEFT);
        x += 14;
        dc.drawText(x, 152, _val, altText, LEFT);
        x += dc.getTextWidthInPixels(altText, _val) + 2;
        dc.drawText(x, 156, _lbl, altUnit, LEFT);
        x += dc.getTextWidthInPixels(altUnit, _lbl) + 14;

        // battery gauge, then days remaining
        dc.drawRectangle(x, 155, 15, 9);
        dc.fillRectangle(x + 15, 158, 2, 3);
        dc.fillRectangle(x + 2, 157, Math.round(11 * d.battPct / 100.0).toNumber(), 5);
        x += 21;
        dc.drawText(x, 152, _val, batText, LEFT);
        x += dc.getTextWidthInPixels(batText, _val) + 2;
        dc.drawText(x, 156, _lbl, batUnit, LEFT);
        if (d.charging) {
            dc.drawText(x + dc.getTextWidthInPixels(batUnit, _lbl) + 2, 152, _ico, "I", LEFT);
        }
    }

    // --------------------------------------------------------- sub-window

    //! Compass card: a pointer that stays on north, marks for the other
    //! seven points, and the heading in degrees.  Drawn inverted so that a
    //! live compass is unmistakable at a glance.
    //! @param h heading in radians, clockwise from north
    private function drawCompass(dc as Dc, h as Float) as Void {
        var cx = _sx;
        var cy = _sy;
        dc.fillCircle(cx, cy, _sr);
        dc.setColor(_bg, Graphics.COLOR_TRANSPARENT);

        // where north sits on the dial, clockwise from 12 o'clock
        var a = -h;
        var s = Math.sin(a);
        var c = Math.cos(a);
        dc.fillPolygon([
            [cx + 31 * s, cy - 31 * c],
            [cx + 24 * s - 5 * c, cy - 24 * c - 5 * s],
            [cx + 24 * s + 5 * c, cy - 24 * c + 5 * s]
        ]);
        for (var k = 1; k < 8; k++) {
            var b = a + k * Math.PI / 4;
            var px = Math.round(cx + 28 * Math.sin(b)).toNumber();
            var py = Math.round(cy - 28 * Math.cos(b)).toNumber();
            if (k % 2 == 0) {
                dc.fillRectangle(px - 1, py - 1, 3, 3);
            } else {
                dc.fillRectangle(px, py, 2, 2);
            }
        }

        var deg = Fmt.degrees(h);
        dc.drawText(cx, cy - 23, Graphics.FONT_GLANCE_NUMBER, deg.format("%03d"), CENTER);
        dc.drawText(cx, cy + 3, _val, Fmt.point(deg), CENTER);
        dc.setColor(_fg, Graphics.COLOR_TRANSPARENT);
    }

    //! Draw the Moon as it looks in the sky.
    //! @param phase    position in the cycle, 0..1
    //! @param southern mirror for observers south of the equator
    private function drawMoon(dc as Dc, cx as Number, cy as Number, r as Number, phase as Float, southern as Boolean) as Void {
        // the Moon is a dark disc with a bright part whatever the theme
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(cx, cy, r);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        var k = Math.cos(phase * 2 * Math.PI);
        var waxing = phase < 0.5;
        if (southern) {
            waxing = !waxing;
        }
        for (var dy = 1 - r; dy < r; dy++) {
            // the lit limb is half a circle, the terminator half an ellipse
            var w = Math.sqrt(r * r - dy * dy);
            var edge = Math.round(w * k).toNumber();
            var limb = Math.round(w).toNumber();
            var x0 = waxing ? edge : -limb;
            var x1 = waxing ? limb : -edge;
            if (x1 > x0) {
                dc.fillRectangle(cx + x0, cy + dy, x1 - x0 + 1, 1);
            }
        }
        dc.setColor(_fg, Graphics.COLOR_TRANSPARENT);
        dc.drawCircle(cx, cy, r);
    }
}
