"""Project Outpost palette: single source of truth for the atlas, palette.json and colour remapping.

Run:  python3 tools/assets/palette.py <repo_root>
Writes assets/materials/palette_atlas.png (256x256, 16 px swatches) and assets/materials/palette.json.
"""
import json, os, sys
import numpy as np
from PIL import Image

SW = 16          # swatch size in px
GRID = 16        # swatches per row (256 / 16)

# name, hex, group   (order = atlas order; never reorder, append only, or UVs in shipped models change)
PALETTE = [
    ("olive_dark", "#4A5638", "brief"), ("olive", "#6B7B4B", "brief"), ("sage", "#8A9A5B", "brief"),
    ("leaf", "#7E9A4E", "brief"), ("wood_dark", "#5C3D26", "brief"), ("wood", "#8B5E3C", "brief"),
    ("wood_light", "#A9774F", "brief"), ("rust", "#B5562B", "brief"), ("rust_light", "#C9733A", "brief"),
    ("concrete_dark", "#5E5E5A", "brief"), ("concrete", "#8C8C86", "brief"), ("concrete_light", "#B4B2A9", "brief"),
    ("cream", "#E8DFC8", "brief"), ("water", "#4E8FA3", "brief"), ("snow", "#F2F4F5", "brief"),
    ("lamp_yellow", "#F2C14E", "brief"), ("blight_purple", "#8E3FD1", "brief"), ("blight_glow", "#C77DFF", "brief"),
    # §2.2 category accents
    ("storage_bluegrey", "#5F7482", "brief"), ("housing_red", "#A8463A", "brief"), ("military_olive", "#5B6B3A", "brief"),
    # additions needing owner sign-off (see batch notes): ink = icon outline colour from §7, skin tones for humans
    ("ink", "#2B2B28", "addition"), ("skin_light", "#E3B48E", "addition"), ("skin_mid", "#B77F57", "addition"),
    ("skin_dark", "#7A4E36", "addition"),
]
BASE_NAMES = [p[0] for p in PALETTE]

# Derived shades for baked shading (ambient occlusion / soft gradients). They are computed from the palette, never
# hand-picked, so the look stays on-palette. Atlas cells: base colours row 0-1, then shade rows from cell 32 on.
SHADES = {"dk": 0.80, "dk2": 0.64, "lt": 0.18}   # dk/dk2 multiply, lt lifts toward white
NO_SHADE = ("lamp_yellow", "blight_glow")         # emissive swatches keep a single value


def _hex(rgb):
    return "#%02X%02X%02X" % tuple(int(round(max(0, min(255, c)))) for c in rgb)


def _derive():
    out = []
    for suffix, f in SHADES.items():
        for name, hx, _ in PALETTE:
            if name in NO_SHADE:
                continue
            c = np.array([int(hx[i:i + 2], 16) for i in (1, 3, 5)], float)
            c = c + (255 - c) * f if suffix == "lt" else c * f
            out.append((f"{name}_{suffix}", _hex(c), f"shade of {name}"))
    return out


SHADE_ENTRIES = _derive()
SHADE_START = 32
# Extra single swatches in the free cells 25-31 of row 1 (append-only; never shaded so no other cell moves).
# winter_ground: the olive grass ~45 % toward snow, for code-drawn ground in winter (GDD M4).
EXTRA = [("winter_ground", "#A3AD93", "addition (M4 winter tint)")]
EXTRA_START = 25
NAMES = BASE_NAMES + [e[0] for e in SHADE_ENTRIES] + [e[0] for e in EXTRA]
HEX = {p[0]: p[1] for p in PALETTE + SHADE_ENTRIES + EXTRA}
_SRC = {p[0]: p[2] for p in PALETTE + SHADE_ENTRIES + EXTRA}


def shade(name, level):
    """level: 0 = base, 1 = dk, 2 = dk2, -1 = lt."""
    if level == 0 or name in NO_SHADE or "_" in name and name.rsplit("_", 1)[1] in SHADES:
        return name
    return f"{name}_{ {1: 'dk', 2: 'dk2', -1: 'lt'}[level] }".replace(" ", "")


def rgb(name):
    h = HEX[name].lstrip("#")
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], float)


def _index(name):
    if name in BASE_NAMES:
        return BASE_NAMES.index(name)
    extra = [e[0] for e in EXTRA]
    if name in extra:
        return EXTRA_START + extra.index(name)
    return SHADE_START + [e[0] for e in SHADE_ENTRIES].index(name)


def cell(name):
    i = _index(name)
    return i % GRID, i // GRID


def uv(name):
    """UV at the centre of a swatch (glTF UV: v measured from the top of the image)."""
    c, r = cell(name)
    return np.array([(c * SW + SW / 2) / 256.0, (r * SW + SW / 2) / 256.0])


def nearest(src_rgb, allowed=None):
    """Nearest palette entry in a simple perceptual-weighted RGB metric."""
    allowed = allowed or BASE_NAMES
    P = np.stack([rgb(n) for n in allowed])
    s = np.atleast_2d(src_rgb)
    rmean = (s[:, None, 0] + P[None, :, 0]) / 2
    d = s[:, None, :] - P[None, :, :]
    dist = (2 + rmean / 256) * d[..., 0] ** 2 + 4 * d[..., 1] ** 2 + (2 + (255 - rmean) / 256) * d[..., 2] ** 2
    return [allowed[i] for i in dist.argmin(axis=1)]


def build(root):
    img = np.full((256, 256, 3), 255, np.uint8)  # unused cells stay white
    for name in NAMES:
        c, r = cell(name)
        img[r * SW:(r + 1) * SW, c * SW:(c + 1) * SW] = rgb(name).astype(np.uint8)
    out = os.path.join(root, "assets/materials")
    os.makedirs(out, exist_ok=True)
    Image.fromarray(img).save(os.path.join(out, "palette_atlas.png"))
    data = {"atlas": "palette_atlas.png", "size": 256, "swatch_px": SW,
            "note": "uv = swatch centre, glTF convention (v from top). Emissive swatches: lamp_yellow, blight_glow.",
            "colors": {n: {"hex": HEX[n], "cell": list(cell(n)), "uv": [round(x, 5) for x in uv(n)],
                           "source": _SRC[n]} for n in NAMES}}
    json.dump(data, open(os.path.join(out, "palette.json"), "w"), indent=2)


if __name__ == "__main__":
    build(sys.argv[1] if len(sys.argv) > 1 else ".")
