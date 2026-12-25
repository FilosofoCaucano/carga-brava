"""Cuts Overpass down to the letters the game writes: python tools/font.py <Overpass-Variable.ttf>  (needs fonttools)

The full font (all alphabets, small caps, fractions) weighs 319 KB; Spanish, English and Portuguese need 71.
"""
import subprocess
import sys
from pathlib import Path

LETTERS = "U+0020-007E,U+00A0-00FF,U+0131,U+0152-0153,U+2013-2014,U+2018-201A,U+201C-201E,U+2022,U+2026,U+2039-203A,U+20AC,U+2190-2193,U+2212,U+25CF"
OUT = Path(__file__).parent.parent / "assets/fonts/Overpass.ttf"

subprocess.run([sys.executable, "-m", "fontTools.subset", sys.argv[1], f"--unicodes={LETTERS}",
                "--layout-features=kern,mark,mkmk,ccmp,locl", f"--output-file={OUT}"], check=True)
print(OUT, OUT.stat().st_size, "bytes")
