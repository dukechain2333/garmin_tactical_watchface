import Toybox.Activity;
import Toybox.Application;
import Toybox.Lang;
import Toybox.Math;
import Toybox.Position;
import Toybox.System;
import Toybox.Weather;

// Build variants, selected by the jungle file through excluded annotations:
//
//   monkey.jungle  the real thing: both hooks below are empty
//   demo.jungle    fixed, believable readings for simulator screenshots
//   diag.jungle    live readings, plus a trace written to the watch's log
//                  file (GARMIN/APPS/LOGS/<prg name>.TXT, which must exist)

// ------------------------------------------------------------------ demo

//! Called after every data refresh.  Does nothing in a normal build.
(:nodemo)
function applyDemo(d as FieldData, clock as System.ClockTime) as Void {
}

//! Demo build: Beijing in winter, a slowly falling barometer and a heading
//! that sweeps so the compass can be seen at every angle.
(:demo)
function applyDemo(d as FieldData, clock as System.ClockTime) as Void {
    d.zone = 28800;
    d.moon = 0.36;
    d.heading = Math.toRadians(245 + clock.sec * 3).toFloat();
    d.altitude = 1284.0;
    d.pressure = 1013.4;
    d.trend = -1.3;
    d.battDays = 18.6;
    d.battPct = 64.0;
    d.charging = false;
    d.sunrise = 7 * 60 + 33;
    d.sunset = 16 * 60 + 53;
    for (var i = 0; i < d.GRAPH_BINS; i++) {
        var x = i.toFloat() / (d.GRAPH_BINS - 1);
        var y = 0.85 - 0.75 * x * x + 0.08 * Math.sin(x * 9.0);
        if (y < 0.0) { y = 0.0; }
        if (y > 1.0) { y = 1.0; }
        d.graph[i] = Math.round(y * (d.GRAPH_H - 1)).toNumber();
    }
}

// ------------------------------------------------------------------ diag

//! Called at the start of every redraw.  Does nothing in a normal build.
(:nodiag)
function traceBegin() as Void {
}

//! Called at the end of every redraw.  Does nothing in a normal build.
(:nodiag)
function trace(d as FieldData, awake as Boolean, clock as System.ClockTime) as Void {
}

(:diag) var traceT0 as Number = 0;

(:diag)
function traceBegin() as Void {
    traceT0 = System.getTimer();
}

(:diag) var traceLeft as Number = 0;
(:diag) var traceAwake as Boolean = false;
(:diag) var traceMinute as Number = -1;
(:diag) var traceBudget as Number = -1;

(:diag)
function num(x as Numeric?) as String {
    return (x != null) ? x.format("%.1f") : "-";
}

//! Diagnostic build: a burst of lines after each wake-up (is the heading
//! live? how long does a redraw take?), then one line every ten minutes.  The watch keeps only the last
//! ~10 kB of log, so lines are terse - and the trace stops for good after
//! TRACE_LINES lines, so a forgotten diagnostic build does not keep writing
//! to flash.
(:diag) const TRACE_LINES = 120;

(:diag)
function trace(d as FieldData, awake as Boolean, clock as System.ClockTime) as Void {
    if (traceBudget < 0) {
        var saved = Application.Storage.getValue("dg");
        traceBudget = (saved instanceof Number) ? saved : TRACE_LINES;
        if (traceBudget == TRACE_LINES) {
            traceSources();
        }
    }
    if (traceBudget == 0) {
        return;
    }
    if (awake && !traceAwake) {
        traceLeft = 12;
    }
    traceAwake = awake;
    var due = false;
    if (awake && traceLeft > 0) {
        traceLeft -= 1;
        due = true;
    } else if (!awake && clock.min % 10 == 0 && clock.min != traceMinute) {
        traceMinute = clock.min;
        due = true;
    }
    if (!due) {
        return;
    }
    traceBudget -= 1;
    Application.Storage.setValue("dg", traceBudget);
    var h = d.heading;
    System.println(clock.hour.format("%02d") + clock.min.format("%02d") + clock.sec.format("%02d")
        + (awake ? " A" : " S")
        + " h=" + ((h != null) ? Math.toDegrees(h).format("%.1f") : "-")
        + " a=" + num(d.altitude) + " p=" + num(d.pressure) + " t=" + num(d.trend)
        + " b=" + num(d.battDays) + "/" + d.battPct.format("%.0f")
        + " sr=" + d.sunrise + " ss=" + d.sunset + " z=" + d.zone
        + " ms=" + (System.getTimer() - traceT0)
        + " mem=" + System.getSystemStats().usedMemory);
}

//! One-off report of which position sources this watch offers a face.
(:diag)
function traceSources() as Void {
    var s = System.getDeviceSettings();
    System.println("fw=" + s.firmwareVersion + " ciq=" + s.monkeyVersion + " part=" + s.partNumber);
    var info = Activity.getActivityInfo();
    if (info != null) {
        System.println("act loc=" + (info.currentLocation != null) + " hdg=" + (info.currentHeading != null)
            + " amb=" + num(info.ambientPressure) + " msl=" + num(info.meanSeaLevelPressure)
            + " alt=" + num(info.altitude));
    } else {
        System.println("act=null");
    }
    var pos = Position.getInfo();
    var w = pos.when;
    var p = pos.position;
    var deg = (p != null) ? p.toDegrees() : null;
    System.println("gps acc=" + pos.accuracy + " when=" + ((w != null) ? w.value() : 0)
        + " ll=" + ((deg != null) ? deg[0].format("%.1f") + "," + deg[1].format("%.1f") : "-"));
    if (Toybox has :Weather) {
        var cc = Weather.getCurrentConditions();
        System.println("wx=" + (cc != null) + " loc=" + (cc != null && cc.observationLocationPosition != null));
    }
}
