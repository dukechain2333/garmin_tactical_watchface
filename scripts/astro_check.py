#!/usr/bin/env python3
"""Check the watch face's astronomy against astropy.

source/Astro.mc computes the Moon's phase and the times of sunrise and sunset
with short, low-precision series, in 32-bit floats.  This script mirrors that
code line for line (using numpy.float32 so the rounding matches the watch) and
compares it with astropy's full ephemerides.

    python3 scripts/astro_check.py            # accuracy report
    python3 scripts/astro_check.py --tables   # reference rows for the unit tests

Needs numpy and astropy (pip install numpy astropy).  Not needed to build.
"""
import argparse
import math
import warnings
from datetime import datetime, timedelta, timezone

import numpy as np

f32 = np.float32
J2000_UNIX = 946728000  # 2000-01-01T12:00:00Z


# --------------------------------------------------------------------------
# Mirror of source/Astro.mc
# --------------------------------------------------------------------------
def rad(x):
    return f32(x) * f32(math.pi / 180.0)


def norm360(x):
    x = f32(x)
    return f32(x - f32(360.0) * f32(np.floor(x / f32(360.0))))


def days_since_j2000(unix):
    rel = int(unix) - J2000_UNIX
    whole = rel // 86400
    rest = rel - whole * 86400
    return f32(whole) + f32(rest) / f32(86400.0)


def sun_mean_lon(d):
    return norm360(f32(280.460) + f32(0.9856474) * d)


def sun_lon(d):
    g = rad(norm360(f32(357.528) + f32(0.9856003) * d))
    return norm360(sun_mean_lon(d) + f32(1.915) * np.sin(g) + f32(0.020) * np.sin(f32(2.0) * g))


def moon_lon(d):
    t = d / f32(36525.0)

    def term(amp, a, b):
        return f32(amp) * np.sin(rad(norm360(f32(a) + f32(b) * t)))

    return norm360(f32(218.32) + f32(481267.881) * t
                   + term(6.29, 135.0, 477198.87)
                   - term(1.27, 259.3, -413335.36)
                   + term(0.66, 235.7, 890534.22)
                   + term(0.21, 269.9, 954397.74)
                   - term(0.19, 357.5, 35999.05)
                   - term(0.11, 186.5, 966404.03))


def moon_phase(unix):
    d = days_since_j2000(unix)
    return float(norm360(moon_lon(d) - sun_lon(d))) / 360.0


def sun_event(d, lat, lon, tz_min):
    lam = rad(sun_lon(d))
    eps = rad(f32(23.439) - f32(0.0000004) * d)
    ra = np.degrees(np.arctan2(np.cos(eps) * np.sin(lam), np.cos(lam)))
    dec = np.arcsin(np.sin(eps) * np.sin(lam))
    eot = f32(4.0) * (norm360(sun_mean_lon(d) - f32(ra) + f32(180.0)) - f32(180.0))
    noon = f32(720.0) - f32(4.0) * f32(lon) - eot + f32(tz_min)
    phi = rad(lat)
    cos_h = (f32(-0.014538) - np.sin(phi) * np.sin(dec)) / (np.cos(phi) * np.cos(dec))
    if cos_h > 1.0 or cos_h < -1.0:
        return None
    ha = f32(4.0) * np.degrees(np.arccos(cos_h))
    return float(noon - ha), float(noon + ha)


def sun_times(noon_unix, lat, lon, tz_min):
    d = days_since_j2000(noon_unix)
    e = sun_event(d, lat, lon, tz_min)
    if e is None:
        return None
    rise, sett = e
    r = sun_event(d + f32((rise - 720.0) / 1440.0), lat, lon, tz_min)
    if r is not None:
        rise = r[0]
    s = sun_event(d + f32((sett - 720.0) / 1440.0), lat, lon, tz_min)
    if s is not None:
        sett = s[1]
    return rise, sett


# --------------------------------------------------------------------------
# Reference: astropy
# --------------------------------------------------------------------------
def ref_elongation(times):
    from astropy.coordinates import GeocentricTrueEcliptic, get_body, get_sun
    from astropy.time import Time

    t = Time([x.replace(tzinfo=None) for x in times], scale="utc")
    frame = GeocentricTrueEcliptic(equinox=t)
    moon = get_body("moon", t).transform_to(frame)
    sun = get_sun(t).transform_to(frame)
    return (moon.lon.deg - sun.lon.deg) % 360.0


def ref_sun_events(y, m, d, lat, lon, tz_min):
    """Minutes after local midnight at which the Sun's upper limb crosses the horizon."""
    import astropy.units as u
    from astropy.coordinates import AltAz, EarthLocation, get_sun
    from astropy.time import Time

    midnight = datetime(y, m, d, tzinfo=timezone.utc) - timedelta(minutes=tz_min)
    mins = np.arange(0, 1441, 1.0)
    t = Time([(midnight + timedelta(minutes=float(k))).replace(tzinfo=None) for k in mins], scale="utc")
    loc = EarthLocation(lat=lat * u.deg, lon=lon * u.deg, height=0 * u.m)
    alt = get_sun(t).transform_to(AltAz(obstime=t, location=loc)).alt.deg + 0.833
    rise = sett = None
    for i in range(len(mins) - 1):
        a, b = alt[i], alt[i + 1]
        if a < 0 <= b and rise is None:
            rise = mins[i] - a / (b - a)
        if a >= 0 > b and sett is None:
            sett = mins[i] - a / (b - a)
    return rise, sett


PLACES = [
    ("Beijing", 39.9042, 116.4074, 480),
    ("Urumqi", 43.8256, 87.6168, 480),
    ("Lhasa", 29.6520, 91.1721, 480),
    ("Kathmandu", 27.7172, 85.3240, 345),
    ("London", 51.5074, -0.1278, 0),
    ("Sydney", -33.8688, 151.2093, 600),
    ("Quito", -0.1807, -78.4678, -300),
    ("Anchorage", 61.2181, -149.9003, -540),
    ("Tromso", 69.6492, 18.9553, 60),
]
DATES = [(2026, 12, 23), (2027, 3, 20), (2027, 6, 21), (2027, 9, 23), (2027, 11, 1)]


def noon_unix(y, m, d, tz_min):
    return int((datetime(y, m, d, 12, tzinfo=timezone.utc) - timedelta(minutes=tz_min)).timestamp())


def hhmm(x):
    if x is None:
        return "--:--"
    x = int(round(x)) % 1440
    return "%02d:%02d" % (x // 60, x % 60)


def report():
    start = datetime(2026, 1, 1, tzinfo=timezone.utc)
    times = [start + timedelta(hours=7 * i) for i in range(365 * 3 * 24 // 7)]
    ref = ref_elongation(times)
    err = np.array([(moon_phase(int(t.timestamp())) * 360.0 - r + 180.0) % 360.0 - 180.0 for t, r in zip(times, ref)])
    print("Moon elongation, %d samples over 2026-2028:" % len(err))
    print("  max |error| %.3f deg, rms %.3f deg (%.0f minutes of phase at worst)"
          % (np.abs(err).max(), math.sqrt((err ** 2).mean()), np.abs(err).max() / 360 * 29.53 * 1440))

    print("\nSunrise / sunset (watch algorithm vs astropy):")
    worst = 0.0
    for name, lat, lon, tz in PLACES:
        for (y, m, d) in DATES:
            mine = sun_times(noon_unix(y, m, d, tz), lat, lon, tz)
            rr, rs = ref_sun_events(y, m, d, lat, lon, tz)
            if mine is None or rr is None or rs is None:
                agree = (mine is None) == (rr is None or rs is None)
                print("  %-10s %04d-%02d-%02d  no sunrise/sunset  %s" % (name, y, m, d, "ok" if agree else "MISMATCH"))
                continue
            dr, ds = mine[0] - rr, mine[1] - rs
            worst = max(worst, abs(dr), abs(ds))
            print("  %-10s %04d-%02d-%02d  %s %s   error %+.2f / %+.2f min"
                  % (name, y, m, d, hhmm(mine[0]), hhmm(mine[1]), dr, ds))
    print("  worst error %.2f min" % worst)


def tables():
    cases = [
        ("Beijing", 39.9042, 116.4074, 480, (2026, 12, 23)),
        ("Beijing", 39.9042, 116.4074, 480, (2027, 6, 21)),
        ("Urumqi", 43.8256, 87.6168, 480, (2027, 3, 20)),
        ("London", 51.5074, -0.1278, 60, (2027, 6, 21)),
        ("Sydney", -33.8688, 151.2093, 660, (2026, 12, 23)),
        ("Quito", -0.1807, -78.4678, -300, (2027, 9, 23)),
        ("Anchorage", 61.2181, -149.9003, -540, (2026, 12, 23)),
        ("Kathmandu", 27.7172, 85.3240, 345, (2027, 5, 5)),
        ("Tromso", 69.6492, 18.9553, 60, (2026, 12, 23)),
        ("Tromso", 69.6492, 18.9553, 120, (2027, 6, 21)),
    ]
    print("// lat, lon, UTC offset (min), Unix time of local noon, rise, set")
    for name, lat, lon, tz, (y, m, d) in cases:
        r, s = ref_sun_events(y, m, d, lat, lon, tz)
        print("[%.4f, %.4f, %d, %d, %d, %d],  // %s %04d-%02d-%02d"
              % (lat, lon, tz, noon_unix(y, m, d, tz), -1 if r is None else round(r), -1 if s is None else round(s),
                 name, y, m, d))

    moments = [datetime(2026, 12, 9, 0, 52), datetime(2026, 12, 17, 5, 43), datetime(2026, 12, 24, 1, 28),
               datetime(2026, 12, 30, 18, 59), datetime(2027, 4, 1, 12, 0), datetime(2027, 8, 15, 3, 0),
               datetime(2028, 2, 29, 23, 0), datetime(2030, 6, 15, 6, 0), datetime(2035, 1, 1, 0, 0)]
    moments = [x.replace(tzinfo=timezone.utc) for x in moments]
    print("// Unix time, position in the lunar cycle")
    for x, e in zip(moments, ref_elongation(moments)):
        print("[%d, %.4f],  // %s" % (int(x.timestamp()), e / 360.0, x.strftime("%Y-%m-%d %H:%MZ")))


if __name__ == "__main__":
    warnings.filterwarnings("ignore")
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--tables", action="store_true", help="print reference rows for source/tests/AstroTest.mc")
    args = ap.parse_args()
    if args.tables:
        tables()
    else:
        report()
