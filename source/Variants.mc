import Toybox.Activity;
import Toybox.Application;
import Toybox.Lang;
import Toybox.Math;
import Toybox.Position;
import Toybox.System;
import Toybox.Weather;

// Build variants, selected by the jungle file through excluded annotations:
//
//   monkey.jungle  the real thing: every hook below is empty
//   demo.jungle    fixed, believable readings for simulator screenshots
//   diag.jungle    live readings, plus a trace written to the watch's log
//                  file (GARMIN/APPS/LOGS/<prg name>.TXT, which must exist)

// ------------------------------------------------------------------ demo

//! Called after every data refresh.  Does nothing in a normal build.
(:nodemo)
function applyDemo(d as FieldData, clock as System.ClockTime) as Void {
}

//! Whether readings may be saved for the next start.  Not in a demo build:
//! its made-up pressure curve must not leak into a real one.
(:nodemo)
function keepsState() as Boolean {
    return true;
}

(:demo)
function keepsState() as Boolean {
    return false;
}

//! Demo build: a fixed scene for screenshots.  Every 20 seconds of real
//! time it steps on: an ordinary day, a fast-falling barometer, and a
//! watch that has no readings at all yet.
(:demo)
function applyDemo(d as FieldData, clock as System.ClockTime) as Void {
    var scene = clock.sec / 20;
    d.zone = -21600;
    d.moon = (scene == 1) ? 0.08 : 0.36;
    d.battPct = 64.0;
    d.charging = false;
    d.heartRate = (scene == 1) ? 128 : 62;
    for (var i = 0; i < Baro.BINS; i++) {
        d.graph[i] = Baro.EMPTY;
    }
    if (scene == 2) {
        d.heartRate = null;
        d.altitude = null;
        d.pressure = null;
        d.trend = null;
        d.battDays = null;
        d.sunrise = null;
        d.sunset = null;
        return;
    }
    d.altitude = 1284.0;
    d.pressure = (scene == 1) ? 1004.8 : 1013.4;
    d.trend = (scene == 1) ? -4.2 : -1.3;
    d.battDays = 18.6;
    d.sunrise = 7 * 60 + 33;
    d.sunset = 16 * 60 + 53;
    for (var i = 0; i < Baro.BINS; i++) {
        var x = i.toFloat() / (Baro.BINS - 1);
        var y = 0.85 - 0.75 * x * x + 0.08 * Math.sin(x * 9.0);
        if (y < 0.0) { y = 0.0; }
        if (y > 1.0) { y = 1.0; }
        d.graph[i] = Math.round(y * (Baro.HEIGHT - 1)).toNumber();
    }
}

// ------------------------------------------------------------------ diag

//! Called at the start of every redraw.  Does nothing in a normal build.
(:nodiag)
function traceBegin() as Void {
}

//! Called once the readings are in, before any drawing.  Does nothing in a
//! normal build.
(:nodiag)
function traceMark() as Void {
}

//! Called at the end of every redraw.  Does nothing in a normal build.
(:nodiag)
function trace(d as FieldData, awake as Boolean, clock as System.ClockTime) as Void {
}

(:diag) var traceT0 as Number = 0;
(:diag) var traceT1 as Number = 0;
(:diag) var traceLeft as Number = 0;
(:diag) var traceAwake as Boolean = false;
(:diag) var traceMinute as Number = -1;
(:diag) var traceBudget as Number = -1;

(:diag)
function traceBegin() as Void {
    traceT0 = System.getTimer();
}

(:diag)
function traceMark() as Void {
    traceT1 = System.getTimer();
}

(:diag)
function num(x as Numeric?) as String {
    return (x != null) ? x.format("%.1f") : "-";
}

//! Diagnostic build: a few lines after each wake-up, then one line every
//! ten minutes.  Each gives the cost of the redraw in milliseconds, split
//! into reading the sensors (u) and drawing (d), then the readings.  The
//! watch keeps only the last ~10 kB of log, so lines are terse - and the
//! trace stops for good after TRACE_LINES lines, so a forgotten diagnostic
//! build does not keep writing to flash.
(:diag) const TRACE_LINES = 120;

(:diag)
function trace(d as FieldData, awake as Boolean, clock as System.ClockTime) as Void {
    var t2 = System.getTimer();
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
        traceLeft = 4;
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
    System.println(clock.hour.format("%02d") + clock.min.format("%02d") + clock.sec.format("%02d")
        + (awake ? " A" : " S")
        + " u=" + (traceT1 - traceT0) + " d=" + (t2 - traceT1)
        + " mem=" + System.getSystemStats().usedMemory + " hr=" + d.heartRate
        + " a=" + num(d.altitude) + " p=" + num(d.pressure) + " t=" + num(d.trend)
        + " b=" + num(d.battDays) + "/" + d.battPct.format("%.0f")
        + " sr=" + d.sunrise + " ss=" + d.sunset + " z=" + d.zone);
}

//! One-off report of what this watch offers a face.
(:diag)
function traceSources() as Void {
    var s = System.getDeviceSettings();
    System.println("fw=" + s.firmwareVersion + " ciq=" + s.monkeyVersion + " part=" + s.partNumber
        + " metric=" + (s.elevationUnits == System.UNIT_METRIC));
    var info = Activity.getActivityInfo();
    if (info != null) {
        System.println("act loc=" + (info.currentLocation != null)
            + " amb=" + num(info.ambientPressure) + " msl=" + num(info.meanSeaLevelPressure)
            + " alt=" + num(info.altitude));
    } else {
        System.println("act=null");
    }
    var pos = Position.getInfo();
    var w = pos.when;
    System.println("gps acc=" + pos.accuracy + " fix=" + (pos.position != null) + " when=" + ((w != null) ? w.value() : 0));
    if (Toybox has :Weather) {
        var cc = Weather.getCurrentConditions();
        System.println("wx=" + (cc != null) + " loc=" + (cc != null && cc.observationLocationPosition != null));
    }
}
