"""The arrows, stars and marks the texts use and the text fonts (Fredoka, Lilita One) do not have, cut out of DejaVu Sans (free licence, see
assets/look/fonts/LICENSE-DejaVu.txt). Without them the engine looks through the fonts of the phone for each such text:
1.5-2 ms a label. Needs: pip install fonttools brotli.
Run: python3 tools/assets/make_signs_font.py /usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"""
import sys
from fontTools import subset
from fontTools.ttLib import TTFont

SIGNS = "→←↑↓↔✦✓✔✗✕✖▾▴▸◂▼▲►◄●○◆◇■□⚔⚑⚐≈≠≤≥∞➤✚★☆☠▓░▒█⟳❄☀☾⚠⚡♥♦⚙☂⌂−×·•…–—’“”°½¼¾"
font = TTFont(sys.argv[1])
o = subset.Options()
o.layout_features = []
o.hinting = False
s = subset.Subsetter(o)
s.populate(text=SIGNS)
s.subset(font)
for record in font["name"].names:
    if record.nameID in (1, 3, 4, 6, 16):
        record.string = "OutpostSigns" if record.nameID == 6 else "Outpost Signs"
font.flavor = "woff2"
font.save("assets/look/fonts/outpost-signs.woff2")
print(len(font.getBestCmap()), "signs")
