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
//! right, so only rows 75..133 are full width:
//!
//!   top-left    a second clock for another time zone; sunrise and sunset
//!   sub-window  the Moon as it looks tonight, and how much of it is lit
//!   middle band time (24 h) | weekday, date, time zone - and, while the
//!               wrist is raised, seconds and heart rate
//!   bottom      pressure curve + figure + 3 h tendency
//!               altitude, battery days
class TacFaceView extends WatchUi.WatchFace {

    private const DAYS = ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"];
    private const MONTHS = ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"];

    private const LEFT = Graphics.TEXT_JUSTIFY_LEFT;
    private const RIGHT = Graphics.TEXT_JUSTIFY_RIGHT;
    private const CENTER = Graphics.TEXT_JUSTIFY_CENTER;

    // Text-box top of the two bottom rows.  The custom fonts put their 10 px
    // capitals on rows y+4 .. y+13 (the 7 px ones on y+3 .. y+9), so these
    // rows sit at 140-149 and 155-164.
    private const ROW1 = 136;
    private const ROW2 = 151;

    //! A pressure fall of this many hPa in three hours is flagged.
    private const STORM = -3.5;

    private var _data as FieldData;
    private var _awake as Boolean = true;
    //! UTC offset of the second clock, minutes.
    private var _zone2 as Number = 480;

    private var _lbl as FontResource;   // 6x10, units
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
        _zone2 = Settings.secondZone();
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

    //! The face is closing: keep what was expensive to work out.
    function save() as Void {
        _data.save();
    }

    function onUpdate(dc as Dc) as Void {
        traceBegin();
        var clock = System.getClockTime();
        var now = Time.now();
        var d = _data;
        d.update(now.value(), clock, _awake);
        traceMark();

        dc.setColor(_bg, _bg);
        dc.clear();
        dc.setColor(_fg, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(0, 75, 176, 75);
        dc.drawLine(0, 133, 176, 133);

        var date = Gregorian.info(now, Time.FORMAT_SHORT);
        drawElsewhere(dc, clock, date);
        drawSun(dc);
        drawMoon(dc);
        drawClock(dc, clock, date);
        drawGround(dc);
        trace(d, _awake, clock);
    }

    // ---------------------------------------------------------- elsewhere

    //! Top-left, upper part: the time in a second zone, under its UTC
    //! offset - and its weekday, whenever that differs from the local one.
    private function drawElsewhere(dc as Dc, clock as System.ClockTime, date as Gregorian.Info) as Void {
        var offset = _zone2 * 60;
        var there = Fmt.elsewhere(clock.hour * 60 + clock.min, _data.zone, offset);

        var label = Fmt.zone(offset);
        if (there[1] != 0) {
            var day = DAYS[((date.day_of_week as Number) - 1 + there[1] + 7) % 7];
            // the row is narrow up here: a long offset gives up its "UTC"
            if (dc.getTextWidthInPixels(label, _val) > 42) {
                label = label.substring(3, label.length());
            }
            label = label + " " + day;
        }
        dc.drawText(63, 6, _val, label, CENTER);
        dc.drawText(63, 14, Graphics.FONT_NUMBER_MILD, Fmt.hhmm(there[0]), CENTER);
    }

    // ---------------------------------------------------------------- sun

    //! Top-left, lower part: sunrise and sunset side by side.
    private function drawSun(dc as Dc) as Void {
        var d = _data;
        dc.drawText(5, 51, _ico, "A", LEFT);
        dc.drawText(20, 51, _val, Fmt.hhmm(d.sunrise), LEFT);
        dc.drawText(57, 51, _ico, "B", LEFT);
        dc.drawText(72, 51, _val, Fmt.hhmm(d.sunset), LEFT);
    }

    // --------------------------------------------------------------- moon

    //! Sub-window: the Moon as it looks in the sky, with the lit fraction.
    private function drawMoon(dc as Dc) as Void {
        var d = _data;
        var phase = d.moon;
        var cx = _sx;
        var cy = _sy - 6;
        var r = _sr - 11;

        // +1 at new moon, 0 at the quarters, -1 at full
        var k = Math.cos(phase * 2 * Math.PI);
        var waxing = phase < 0.5;
        if (d.southern) {
            waxing = !waxing;
        }

        // A bright disc; then the half away from the Sun goes dark (the same
        // circle again, clipped to that half, so the limb matches exactly);
        // then the terminator, half an ellipse, either eats into the bright
        // half (crescent) or bulges into the dark one (gibbous).  The Moon
        // is a dark disc with a bright part whatever the theme.
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(cx, cy, r);
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
        dc.setClip(waxing ? cx - r : cx + 1, cy - r, r, 2 * r + 1);
        dc.fillCircle(cx, cy, r);
        dc.clearClip();
        var lit = Astro.moonIllumination(phase);
        var a = Math.round(r * (k < 0 ? -k : k)).toNumber();
        // A hair-thin crescent, or the last dark edge before full, would
        // vanish into the outline at this size: keep it three pixels wide.
        if (a > r - 3 && lit > 0.02 && lit < 0.98) {
            a = r - 3;
        }
        if (a > 0) {
            dc.setColor(k > 0 ? Graphics.COLOR_BLACK : Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.fillEllipse(cx, cy, a, r);
        }
        dc.setColor(_fg, Graphics.COLOR_TRANSPARENT);
        dc.drawCircle(cx, cy, r);

        dc.drawText(cx, _sy + 13, _val, Math.round(lit * 100).toNumber().format("%d") + "%", CENTER);
    }

    // -------------------------------------------------------------- clock

    //! Middle band: the time, with weekday, date and time zone beside it;
    //! seconds and heart rate join them while the wrist is raised.
    private function drawClock(dc as Dc, clock as System.ClockTime, g as Gregorian.Info) as Void {
        dc.drawText(2, 74, Graphics.FONT_NUMBER_THAI_HOT,
            clock.hour.format("%02d") + ":" + clock.min.format("%02d"), LEFT);

        dc.drawText(108, 76, _val, DAYS[(g.day_of_week as Number) - 1], LEFT);
        if (_awake) {
            dc.drawText(173, 76, _val, ":" + clock.sec.format("%02d"), RIGHT);
        }
        var day = g.day.format("%02d");
        dc.drawText(107, 83, Graphics.FONT_NUMBER_MILD, day, LEFT);
        var dx = 107 + dc.getTextWidthInPixels(day, Graphics.FONT_NUMBER_MILD) + 4;
        dc.drawText(dx, 100, _val, MONTHS[(g.month as Number) - 1], LEFT);

        // Last row: the local zone on the left and, while the wrist is
        // raised, heart rate in the corner.  An offset too long to share the
        // row gives up its "UTC" - always, so that the label does not change
        // shape every time the watch wakes.
        var zone = Fmt.zone(_data.zone);
        if (dc.getTextWidthInPixels(zone, _val) > 35) {
            zone = zone.substring(3, zone.length());
        }
        dc.drawText(108, 114, _val, zone, LEFT);
        if (_awake) {
            var hr = _data.heartRate;
            var beats = (hr != null) ? hr.format("%d") : "--";
            dc.drawText(174, 114, _val, beats, RIGHT);
            dc.drawText(166 - dc.getTextWidthInPixels(beats, _val), 114, _ico, "J", LEFT);
        }
    }

    // ------------------------------------------------------------- ground

    //! Bottom block: pressure on the first row, altitude and battery on the
    //! second.
    private function drawGround(dc as Dc) as Void {
        var d = _data;

        // six-hour pressure curve, oldest on the left; columns of equal
        // height are drawn as one rectangle
        var bins = d.graph;
        var n = bins.size();
        var i = 0;
        while (i < n) {
            var h = bins[i];
            var j = i + 1;
            while (j < n && bins[j] == h) {
                j++;
            }
            if (h != Baro.EMPTY) {
                dc.fillRectangle(11 + i, ROW1 + 13 - h, j - i, h + 1);
            }
            i = j;
        }

        var x = 60;
        var p = d.pressure;
        var text = (p != null) ? Math.round(p).toNumber().format("%d") : "----";
        dc.drawText(x, ROW1, _val, text, LEFT);
        x += dc.getTextWidthInPixels(text, _val) + 2;
        dc.drawText(x, ROW1 + 4, _lbl, "hPa", LEFT);
        x += 22;
        var t = d.trend;
        if (t != null) {
            text = t.format("%+.1f");
            if (t <= STORM) {
                // falling fast: reverse the tendency so it cannot be missed
                dc.fillRectangle(x - 2, ROW1 + 3, 15 + dc.getTextWidthInPixels(text, _val), 12);
                dc.setColor(_bg, Graphics.COLOR_TRANSPARENT);
            }
            dc.drawText(x, ROW1, _ico, Fmt.trendIcon(t), LEFT);
            dc.drawText(x + 12, ROW1, _val, text, LEFT);
            dc.setColor(_fg, Graphics.COLOR_TRANSPARENT);
        }

        // second row: altitude and battery, measured first, then centred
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

        var altW = 14 + width(dc, altText, altUnit);
        var batW = 21 + width(dc, batText, batUnit) + (d.charging ? 8 : 0);
        x = 88 - (altW + 14 + batW) / 2;
        dc.drawText(x, ROW2, _ico, "C", LEFT);
        x = pair(dc, x + 14, ROW2, altText, altUnit) + 14;

        // battery gauge, then time remaining
        dc.drawRectangle(x, ROW2 + 5, 15, 9);
        dc.fillRectangle(x + 15, ROW2 + 8, 2, 3);
        dc.fillRectangle(x + 2, ROW2 + 7, Math.round(11 * d.battPct / 100.0).toNumber(), 5);
        x = pair(dc, x + 21, ROW2, batText, batUnit);
        if (d.charging) {
            dc.drawText(x + 2, ROW2, _ico, "I", LEFT);
        }
    }

    //! Width of a figure followed by its unit.
    private function width(dc as Dc, value as String, unit as String) as Number {
        return dc.getTextWidthInPixels(value, _val) + 2 + dc.getTextWidthInPixels(unit, _lbl);
    }

    //! Draw a figure followed by its unit on a shared baseline.
    //! @return the x just past the unit
    private function pair(dc as Dc, x as Number, y as Number, value as String, unit as String) as Number {
        dc.drawText(x, y, _val, value, LEFT);
        x += dc.getTextWidthInPixels(value, _val) + 2;
        dc.drawText(x, y + 4, _lbl, unit, LEFT);
        return x + dc.getTextWidthInPixels(unit, _lbl);
    }
}
