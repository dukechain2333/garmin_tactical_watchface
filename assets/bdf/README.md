# Font sources

These are the X11 "misc-fixed" bitmap fonts, taken from Markus Kuhn's
`ucs-fonts` distribution (https://www.cl.cam.ac.uk/~mgk25/ucs-fonts.html) and
cut down to ASCII plus Latin-1 so they stay small.

They are in the public domain; each file carries the notice
`COPYRIGHT "Public domain terminal emulator font.  Share and enjoy."`

`scripts/make_fonts.py` reads two of them:

| File | Used for |
| --- | --- |
| `6x10.bdf` | units and captions (`hPa`, `m`, `d`) |
| `7x14B.bdf` | every value on the face except the time, the day number and the heading |

The other sizes are kept so the choice can be revisited without downloading
anything again.
