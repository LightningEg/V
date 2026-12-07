"""Contact sheet for an asset batch, rendered from the game camera (orthographic, from +Z, 45 deg above).

Run: python3 tools/assets/contact_sheet.py <repo_root> batch0
Writes docs/asset_review/batch0.png (512 px tiles) and docs/asset_review/batch0_phone.png (same tiles at 128 px,
roughly how big a building appears on a phone in the follow camera).
"""
import io, os, sys, subprocess
import numpy as np
from PIL import Image, ImageDraw, ImageFont
sys.path.insert(0, os.path.dirname(__file__))
from gltf_io import Doc, quat_to_mat, quat_axis_angle
from pose import posed_triangles
from render import render

TILE = 512


def font(sz):
    for p in ("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", "/usr/share/fonts/dejavu/DejaVuSans.ttf"):
        if os.path.exists(p):
            return ImageFont.truetype(p, sz)
    return ImageFont.load_default()


def label(im, text, sub=None):
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, im.width, 30], fill=(40, 40, 38))
    d.text((10, 6), text, fill=(242, 244, 245), font=font(17))
    if sub:
        d.text((10, im.height - 24), sub, fill=(43, 43, 40), font=font(14))
    return im


def tris_of(path, anim=None, t=0.0, yaw=0.0, at=(0, 0, 0)):
    d = Doc(path)
    T, C, E, A = posed_triangles(d, anim, t, skip=lambda n: n.endswith("-colonly"), with_alpha=True)
    if yaw:
        T = T @ quat_to_mat(quat_axis_angle((0, 1, 0), yaw)).T
    return T + np.asarray(at), C, E, d, A


def draw(path, anim=None, t=0.0, size=TILE, he=2.4, center=(0, 0.9, 0)):
    T, C, E, d, A = tris_of(path, anim, t)
    return render(T, C, E, size=size, half_extent=he, center=center, alpha=A), d


def tri_count(d):
    return sum(len(d.prim_data(p)["idx"]) // 3 for n in d.j["nodes"] if "mesh" in n and not n["name"].endswith("-colonly")
               for p in d.j["meshes"][n["mesh"]]["primitives"])


def markers(d):
    return [n["name"] for n in d.j["nodes"] if "mesh" not in n and n["name"] in
            ("door", "input", "output", "deposit", "light") or n["name"].startswith(("op_spot", "bed_", "gather_"))]


def batch0(root):
    M = lambda p: os.path.join(root, "assets/models", p)
    tiles = []
    for lvl, sub in (("l1", "saw bench"), ("l2", "powered saw"), ("l3", "covered sawmill"), ("site_frame", "construction")):
        im, d = draw(M(f"buildings/sawmill_{lvl}.glb"))
        tiles.append(label(im, f"sawmill_{lvl}  ({sub})", f"{tri_count(d)} tris · markers: {', '.join(markers(d))}"))
    for key, sub in (("survivor_a", "slim body · outfit A"), ("survivor_b", "slim body · outfit B"),
                     ("shambler", "broad body · infected")):
        im, d = draw(M(f"characters/presets/{key}.glb"), "idle", 0.2, he=1.15, center=(0, 0.95, 0))
        tiles.append(label(im, f"{key}  (idle)", f"{tri_count(d)} tris · {sub} · 1.75 m"))
    # in-context scale check: two survivors working the L2 sawmill, a Shambler wandering in
    parts = [tris_of(M("buildings/sawmill_l3.glb")),
             tris_of(M("characters/presets/survivor_a.glb"), "operate", 0.3, 180, (0, 0, 0.1)),
             tris_of(M("characters/presets/survivor_b.glb"), "operate", 0.75, 180, (-0.85, 0, 0.05)),
             tris_of(M("characters/presets/shambler.glb"), "walk_shamble", 0.6, 20, (1.15, 0, 1.4))]
    T = np.concatenate([p[0] for p in parts]); C = np.concatenate([p[1] for p in parts])
    E = np.concatenate([p[2] for p in parts]); A = np.concatenate([p[4] for p in parts])
    tiles.append(label(render(T, C, E, size=TILE, half_extent=2.4, center=(0, 0.9, 0.3), alpha=A),
                       "in context: sawmill_l3 + operators", "survivors on op_spot_1/2 · Shambler on walk_shamble"))

    # animation strips (one row per character)
    strip = []
    rows = {"survivor_a": (("idle", 0.5), ("idle_2", 1.07), ("idle_2", 3.2), ("walk", 0.1), ("walk", 0.45),
                           ("operate", 0.25), ("operate", 0.75), ("carry_walk", 0.3)),
            "shambler": (("idle_shamble", 0.95), ("idle_shamble", 2.3), ("walk_shamble", 0.3), ("walk_shamble", 0.8),
                         ("walk_shamble", 1.4), ("walk", 0.45), ("operate", 0.25), ("hit", 0.2))}
    for key, clips in rows.items():
        row = Image.new("RGB", (TILE * 4, TILE // 2), (196, 199, 194))
        for k, (clip, t) in enumerate(clips):
            T, C, E, _, A = tris_of(M(f"characters/presets/{key}.glb"), clip, t)
            im = render(T, C, E, size=TILE // 2, half_extent=1.15, center=(0, 0.95, 0), ss=2, alpha=A)
            ImageDraw.Draw(im).text((6, 6), f"{key} · {clip} @{t:.2f}s", fill=(43, 43, 40), font=font(13))
            row.paste(im, (k * TILE // 2, 0))
        strip.append(row)

    # palette + icons tile
    pal = Image.new("RGB", (TILE, TILE), (236, 234, 228))
    atlas = Image.open(os.path.join(root, "assets/materials/palette_atlas.png")).convert("RGB")
    pal.paste(atlas.crop((0, 0, 256, 32)).resize((512, 64), Image.NEAREST), (0, 40))
    icons = sorted(os.listdir(os.path.join(root, "assets/ui/icons/goods")))
    for k, f in enumerate(icons):
        for s, y in ((96, 150), (48, 280), (24, 360)):
            png = subprocess.run(["rsvg-convert", "-w", str(s), os.path.join(root, "assets/ui/icons/goods", f)],
                                 capture_output=True, check=True).stdout
            ic = Image.open(io.BytesIO(png)).convert("RGBA")
            pal.paste(ic, (30 + k * 120 + (96 - s) // 2, y), ic)
        ImageDraw.Draw(pal).text((30 + k * 120, 400), f[:-4], fill=(43, 43, 40), font=font(15))
    label(pal, "palette_atlas.png (top rows) · goods icons at 96 / 48 / 24 px")

    grid = [tiles[0:4], tiles[4:7] + [tiles[7]]]
    W = TILE * 4
    H = TILE * 2 + sum(r.height for r in strip) + TILE
    sheet = Image.new("RGB", (W, H), (255, 255, 255))
    y = 0
    for row in grid:
        for k, t in enumerate(row):
            sheet.paste(t, (k * TILE, y))
        y += TILE
    for r in strip:
        sheet.paste(r, (0, y)); y += r.height
    sheet.paste(pal, (0, y))
    out = os.path.join(root, "docs/asset_review")
    os.makedirs(out, exist_ok=True)
    sheet.save(os.path.join(out, "batch0.png"), optimize=True)
    phone = Image.new("RGB", (128 * 8, 128 + 22), (255, 255, 255))
    for k, t in enumerate(tiles):
        phone.paste(t.crop((0, 30, TILE, TILE - 26)).resize((128, 128), Image.LANCZOS), (k * 128, 22))
    ImageDraw.Draw(phone).text((6, 3), "phone-size check: each tile at 128 px", fill=(43, 43, 40), font=font(14))
    phone.save(os.path.join(out, "batch0_phone.png"), optimize=True)


def before_after(root, before_root, name="batch0_before_after"):
    """Same renderer, same camera: v1 files (before_root) next to current files."""
    items = [("buildings/sawmill_l1.glb", None, 2.4, (0, 0.9, 0)), ("buildings/sawmill_l2.glb", None, 2.4, (0, 0.9, 0)),
             ("buildings/sawmill_l3.glb", None, 2.4, (0, 0.9, 0)), ("buildings/sawmill_site_frame.glb", None, 2.4, (0, 0.9, 0)),
             ("characters/presets/survivor_a.glb", "idle", 1.15, (0, 0.95, 0)),
             ("characters/presets/shambler.glb", "idle", 1.15, (0, 0.95, 0))]
    S = 384
    sheet = Image.new("RGB", (S * 2, S * len(items)), (255, 255, 255))
    for k, (rel, clip, he, cen) in enumerate(items):
        for j, base in enumerate((before_root, root)):
            im, _ = draw(os.path.join(base, "assets/models", rel), clip, 0.2, size=S, he=he, center=cen)
            label(im, ("BEFORE  " if j == 0 else "AFTER  ") + os.path.basename(rel)[:-4])
            sheet.paste(im, (j * S, k * S))
    sheet.save(os.path.join(root, "docs/asset_review", name + ".png"), optimize=True)


if __name__ == "__main__":
    if len(sys.argv) > 3 and sys.argv[2] == "before_after":
        before_after(sys.argv[1], sys.argv[3]); sys.exit(0)
    {"batch0": batch0}[sys.argv[2] if len(sys.argv) > 2 else "batch0"](sys.argv[1] if len(sys.argv) > 1 else ".")
