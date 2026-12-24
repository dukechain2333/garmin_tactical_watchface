# TacFace

A watch face for the Garmin **Instinct 2X Solar / Solar Tactical** (Connect IQ, Monkey C).
One black-and-white 176×176 screen holding only what is useful in the field: time, date,
time zone, a second time zone, sunrise and sunset, moon phase, barometric pressure and
its trend, altitude, battery days and heart rate.

![Wrist raised / asleep](docs/faces.png)

Left: wrist raised (seconds and heart rate appear). Right: asleep. Demo data in the simulator.

## What it shows

![Layout](docs/layout.png)

| Where | What | Notes |
| --- | --- | --- |
| Top left | **Second time zone** | The current time somewhere else, under its UTC offset. When that place is already on another day, its weekday follows the offset (`UTC+8 THU`). The zone is chosen in the settings. |
| Top left | **Sunrise, sunset** | Side by side on one row. Computed for the last known position and the current time zone; `--:--` when no position is known. |
| Sub-window | **Moon phase** | The Moon as it looks tonight (mirrored automatically south of the equator), with the illuminated fraction underneath. |
| Middle | **Time** | Always 24-hour, zero-padded (`07:05`). |
| Middle right | **Weekday, date, time zone** | `WED` / `23 DEC` / `UTC+8`. While the wrist is raised, seconds appear in the top corner and heart rate in the bottom corner. |
| Middle, bottom-right corner | **Heart rate** | Only while the wrist is raised; `--` when the watch is not measuring. It shares a row with the local zone, so a zone label longer than `UTC-6` (two-digit or half-hour offsets) drops its "UTC" and reads `-10` or `+5:45`. |
| Bottom, first row | **Pressure** | Curve of the last six hours, current pressure (hPa), the change over the last three hours and a trend arrow. |
| Bottom, second row | **Altitude, battery** | Altitude follows the watch's unit setting (m / ft). Battery shows days remaining, hours once less than a day is left, and a bolt while charging. |

Trend arrow: `→` for a three-hour change under 0.5 hPa, `↗ ↘` from 0.5 to 1.6, `↑ ↓` beyond 1.6.
A fall of 3.5 hPa or more in three hours is shown reversed, as a warning that the weather
may be turning:

![Fast-falling pressure](docs/face-storm.png)

By default the curve and the change are reduced to sea level. The watch records both
pressure and elevation, and every pressure sample is reduced with the elevation recorded
at the same moment, so climbing a hill or taking the stairs does not read as a change in
the weather.

## Settings

A sideloaded watch face cannot be configured from the phone, so the options live on the
watch: pick the face, then **Customize**.

| Option | Values | Default |
| --- | --- | --- |
| 2nd zone | UTC offset of the second clock: 34 choices from UTC-12 to UTC+14, including +5:30, +5:45 and the like | UTC+8 |
| Theme | Dark (white on black) / Light (black on white) | Dark |
| Pressure | Sea level / Ambient (as measured, no reduction) | Sea level |

The second zone is a fixed offset and does not follow daylight saving time: when the
clocks change there, choose it again.

## Installing on the watch

With the watch connected over USB:

```sh
make install
```

This builds the release version and copies it to `GARMIN/APPS/TACFACE.PRG`. Eject the
watch, unplug it, then hold MENU → Watch Face → **TacFace**.

Without the toolchain, copy a prebuilt `TACFACE.PRG` into the watch's `GARMIN/APPS/`
folder by hand.

## Development

1. Install Garmin's [Connect IQ SDK Manager](https://developer.garmin.com/connect-iq/sdk/),
   sign in, and download an SDK (this project was developed with 9.3.1) and the device
   **Instinct 2X Solar**.
2. A Java runtime is required (`java` on the PATH).
3. Create a signing key before the first build: `make key` (the key is not committed).

Common commands:

| Command | Does |
| --- | --- |
| `make` | Debug build |
| `make run` | Build and run in the simulator |
| `make run-demo` | Run with fixed demo readings (for screenshots) |
| `make test` | Run the unit tests in the simulator |
| `make release` | Release build, `bin/release/TACFACE.PRG` |
| `make install` | Install the release build on the watch |
| `make install-diag` | Install the diagnostic build and enable its log |
| `make log` | Show the watch's log and any crash report |
| `make fonts` / `make icon` | Regenerate the fonts / the launcher icon |

In the simulator, Settings → Display Mode → Always-Active / High Power switches between
asleep and wrist raised, and Settings → Trigger App Settings opens the settings menu.
After a unit-test run the simulator sometimes sits on a blank window; restart it.

## Where the data comes from

A watch face has no access to `Toybox.Sensor`, so everything comes through the
interfaces a face is allowed to use:

| Data | Source | Notes |
| --- | --- | --- |
| Altitude | `Activity.Info.altitude`, else the newest `SensorHistory` sample | |
| Pressure (figure) | `Activity.Info.meanSeaLevelPressure`; `ambientPressure` when Ambient is chosen | Falls back on the newest history sample when the watch offers neither. |
| Pressure (curve, change) | The pressure and elevation histories in `SensorHistory` | This watch keeps six hours of each (180 samples, two minutes apart). Reading one history took about a second on the watch, so both are read only while asleep, at most every 20 minutes; the result is saved when the face closes and reused when it reopens. |
| Battery | `System.getSystemStats().batteryInDays` | Falls back on the percentage on firmware that does not report days. |
| Heart rate | `Activity.Info.currentHeartRate`, else the newest sample in `ActivityMonitor` | Read only while the wrist is raised. |
| Position | Live position during an activity → the newer of the last GPS fix and the phone's weather observation → the last saved position | Used only for sunrise and sunset; stored on the watch. |
| Sunrise, sunset, moon phase | Computed in `source/Astro.mc` | No phone needed. |

The astronomy uses low-precision series in 32-bit floats. `scripts/astro_check.py`
compares it with astropy: over 2026–2028 the lunar elongation is within 0.35°, and
sunrise and sunset are within 0.1 minute at nine places from the equator to inside the
Arctic Circle, with polar day and night recognised correctly. The reference values in
the unit tests come from the same script.

## Layout of the repository

```
manifest.xml            application manifest (target device, permissions)
monkey.jungle           normal build
demo.jungle             demo-data build (screenshots; do not install on a watch)
diag.jungle             diagnostic build (writes a log)
source/
  TacFaceApp.mc         entry point
  TacFaceView.mc        drawing
  FieldData.mc          reading and caching the data
  Astro.mc              sunrise, sunset, moon phase
  Baro.mc               pressure: reduction to sea level, curve, three-hour change
  Fmt.mc                text formatting
  Settings.mc           on-watch settings menu
  Variants.mc           hooks for the demo and diagnostic builds
  tests/                unit tests
resources/              strings, icon, fonts (the fonts are generated)
assets/bdf/             font sources
scripts/                generate the fonts and the icon; check the astronomy
docs/                   screenshots
```

## Fonts

The smallest system font on the Instinct 2X is 23 px tall, too large for this much
content. Small text uses the public-domain X11 misc-fixed bitmap fonts (6x10 and 7x14
bold) plus a few hand-drawn icons, converted to Connect IQ's BMFont format by
`scripts/make_fonts.py`. The time, the day of the month and the second clock use the
system number fonts. See [assets/bdf/README.md](assets/bdf/README.md) for the sources.

## Known limitations

- Laid out for the Instinct 2X Solar only (`instinct2x`, 176×176).
- Weekday and month are English abbreviations (`WED`, `DEC`); there is no localisation.
- No compass. The first version showed one on wrist raise, but logs from the watch showed
  that in watch-face mode the firmware updates the heading only for the first few seconds
  after a wrist raise and then leaves it unchanged for long stretches. A face cannot fix
  that, so the compass was removed.
- The watch's own countdown timers and stopwatch cannot be shown: Connect IQ has no
  interface to them, and a face receives no button presses and cannot vibrate, so it
  cannot provide a timer of its own either.
- Pressure is in hPa only (Connect IQ cannot read the watch's pressure-unit setting).
- The reduction to sea level relies on the watch's own elevation reading. If the watch's
  sensor mode is fixed to "Altimeter", every pressure change is attributed to a change in
  elevation and the three-hour change stays near zero.

## Verification status

- Simulator (Instinct 2X Solar, CIQ 3.4.3): layout, asleep / wrist-raised switching, both
  themes, missing data, and the 19 unit tests all pass. The settings menu and the zone
  list open; storing the choices is covered by unit tests, but the items have not been
  operated by hand in the simulator.
- On the watch: the first version (with the compass) ran on an Instinct 2X Solar Tactical
  without crashing, using about 23.5 kB of memory (limit about 60 kB) and about 165 ms per
  redraw. The current version changed the layout and the pressure arithmetic and has no
  measurements from the watch yet.

## License

[MIT](LICENSE). The bitmap fonts in `assets/bdf/` are in the public domain and stay so.

This project is not affiliated with or endorsed by Garmin. Garmin, Instinct and
Connect IQ are trademarks of Garmin Ltd. or its subsidiaries.
