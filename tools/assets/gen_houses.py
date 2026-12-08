"""Housing (ASSET_BRIEF §5, GDD M3): shelter (1 level, 2 beds) and house L1-L3 (4 beds) + construction frames.

Housing roof colour role: warm red (§2.2). Markers: door, bed_1..bed_n, light (lit levels), fx_smoke (chimneys).
Footprints: house 2x2 cells (4 x 4 m); shelter 1x2 cells, authored with its long side as the front (4 m wide x 2 m
deep) - building_model.gd picks the rotation that fits the plot.
Run: OUTPOST_SOURCES=<packs> python3 tools/assets/gen_houses.py <repo_root>
"""
import os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(__file__))
import kit
from kit import box, merge, load
import archi as A


def house_l1():
    """Settlers: patched plank house, porch step, rain barrel, crates."""
    x0, x1, z0, z1 = -1.45, 1.45, -1.5, 0.7
    p = [A.plank_wall_x(x0, x1, z1, 0, 2.0, seed=1), A.plank_wall_x(x0, x1, z0, 0, 2.0, seed=2),
         A.plank_wall_z(z0, z1, x0, 0, 2.0, seed=3), A.plank_wall_z(z0, z1, x1, 0, 2.0, seed=4),
         A.corner_posts(x0, x1, z0, z1, 0, 2.05),
         A.gable_roof(x0, x1, z0, z1, 2.0, 3.0, strips=10),
         A.door(-0.45, z1 + 0.06), A.window(0.75, 1.2, z1 + 0.06), A.side_window(x1 + 0.06, 1.2, -0.4),
         A.step(-0.45, z1 + 0.06),
         box((0.2, 0.45, z1 + 0.06), (0.62, 0.8, z1 + 0.09), "concrete_light"),        # nailed-on patch
         A.barrel(1.55, 1.2, 0.75, 0.26, color="storage_bluegrey"),
         A.crate(-1.5, 1.25, 0.5), A.crate(-1.55, 1.3, 0.38, y=0.5, color="wood"),
         A.ground_patch(-0.3, 1.25, 0.7, "wood_light", 7, 11, squash=0.5)]
    roof_patch = box((-1.0, 0, 0.0), (-0.5, 0.02, 0.45), "concrete_light")
    for t in roof_patch.tris:   # lie on the front slope
        t[:, 1] += 3.0 - (t[:, 2] - (-0.4)) / 1.1 * 1.0 + 0.09
    p.append(roof_patch)
    beds = {"bed_1": (-0.8, 0, -0.95), "bed_2": (0.8, 0, -0.95), "bed_3": (-0.8, 0, 0.05), "bed_4": (0.8, 0, 0.05)}
    return merge(p), {"door": (-0.45, 0, 1.05), **beds}, ((x0, 0, z0), (x1, 2.0, z1)), [(x0 - 0.05, z0 - 0.05, x1 + 0.05, z1 + 0.1)]


def _two_storey(stone=True, seed=0):
    x0, x1, z0, z1 = -1.45, 1.45, -1.45, 0.75
    lower = [box((x0, 0, z0), (x1, 1.9, z1), "concrete_light"),
             box((x0 - 0.03, 0, z0 - 0.03), (x1 + 0.03, 0.35, z1 + 0.03), "concrete")]
    if stone:   # mortar lines read as block work
        for y in (0.75, 1.15, 1.55):
            lower.append(box((x0 - 0.01, y, z1), (x1 + 0.01, y + 0.03, z1 + 0.012), "concrete"))
    upper = [A.plank_wall_x(x0, x1, z1, 1.9, 3.5, seed=seed + 1), A.plank_wall_x(x0, x1, z0, 1.9, 3.5, seed=seed + 2),
             A.plank_wall_z(z0, z1, x0, 1.9, 3.5, seed=seed + 3), A.plank_wall_z(z0, z1, x1, 1.9, 3.5, seed=seed + 4),
             box((x0 - 0.06, 1.88, z0 - 0.06), (x1 + 0.06, 1.98, z1 + 0.08), "wood_dark")]
    roof = A.gable_roof(x0, x1, z0, z1, 3.5, 4.45, strips=12)
    chim, smoke = A.chimney(0.95, -0.85, 3.0, 1.9)
    return [*lower, *upper, roof, chim], smoke, (x0, x1, z0, z1)


def house_l2():
    """Engineers: two storeys (block ground floor, plank upper floor), chimney, awning over the door."""
    p, smoke, (x0, x1, z0, z1) = _two_storey(seed=10)
    p += [A.door(-0.5, z1 + 0.01), A.step(-0.5, z1 + 0.01), A.window(0.75, 1.15, z1 + 0.01),
          A.window(-0.65, 2.75, z1 + 0.06), A.window(0.75, 2.75, z1 + 0.06), A.side_window(x1 + 0.06, 2.75, -0.35),
          A.lean_to(-1.0, 0.0, z1 + 0.02, z1 + 0.6, 2.15, 1.95, 4, posts=False),
          A.barrel(1.55, 1.25, 0.75, 0.26, color="storage_bluegrey"), A.crate(-1.5, 1.3, 0.5),
          A.ground_patch(-0.3, 1.3, 0.7, "wood_light", 7, 21, squash=0.5)]
    beds = {"bed_1": (-0.8, 0, -0.9), "bed_2": (0.8, 0, -0.9), "bed_3": (-0.8, 0, 0.1), "bed_4": (0.8, 0, 0.1)}
    return merge(p), {"door": (-0.5, 0, 1.05), "fx_smoke": smoke, **beds}, ((x0, 0, z0), (x1, 3.5, z1)), \
        [(x0 - 0.05, z0 - 0.05, x1 + 0.05, z1 + 0.1)]


def house_l3():
    """Pioneers: sturdy home with lit windows, string lights, a solar panel and a fenced garden."""
    p, smoke, (x0, x1, z0, z1) = _two_storey(seed=20)
    lights = A.string_lights(x0 - 0.1, x1 + 0.1, z1 + 0.32, 3.42, n=7, sag=0.1)
    panel = merge([box((0.25, 0, -0.05), (1.25, 0.04, 0.55), "storage_bluegrey"),
                   box((0.2, -0.01, -0.1), (1.3, 0.02, 0.6), "cream")])
    for t in panel.tris:
        t[:, 1] += 4.45 - (t[:, 2] - (-0.35)) / 1.1 * 0.95 + 0.12
    fence = merge([box((x, 0, 1.78), (x + 0.07, 0.45, 1.84), "wood_light") for x in np.arange(-1.85, 1.86, 0.3)] +
                  [box((-1.86, 0.28, 1.76), (1.86, 0.33, 1.86), "wood")])
    p += [A.door(-0.5, z1 + 0.01, color="housing_red_dk"), A.step(-0.5, z1 + 0.01),
          A.window(0.75, 1.15, z1 + 0.01, lit=True), A.window(-0.65, 2.75, z1 + 0.06, lit=True),
          A.window(0.75, 2.75, z1 + 0.06), A.side_window(x1 + 0.06, 2.75, -0.35),
          A.lean_to(-1.0, 0.0, z1 + 0.02, z1 + 0.6, 2.15, 1.95, 4, posts=False),
          lights, panel, fence,
          A.planter(-1.8, -1.05, 1.0, 1.6, "leaf", 3, seed=1), A.planter(0.45, 1.8, 1.0, 1.6, "sage", 4, seed=2),
          load("city", "bush").ground().fit((None, 0.5, None)).at(1.6, 0, -1.6)]
    lpos = lights.tris[lights.emissive].reshape(-1, 3).mean(0)
    beds = {"bed_1": (-0.8, 0, -0.9), "bed_2": (0.8, 0, -0.9), "bed_3": (-0.8, 0, 0.1), "bed_4": (0.8, 0, 0.1)}
    body = merge(p)
    body.paint()
    return body, {"door": (-0.5, 0, 0.95), "fx_smoke": smoke, "light": tuple(np.round(lpos, 3)), **beds}, \
        ((x0, 0, z0), (x1, 3.5, z1)), [(x0 - 0.05, z0 - 0.05, x1 + 0.05, z1 + 0.1)]


def shelter():
    """Tarp and plank lean-to with two bedrolls and a hanging lantern (authored 4 m wide x 2 m deep)."""
    p = [A.plank_wall_x(-1.75, 1.75, -0.78, 0, 1.55, seed=31),
         A.plank_wall_z(-0.78, -0.2, -1.75, 0, 1.3, seed=32), A.plank_wall_z(-0.78, -0.2, 1.75, 0, 1.3, seed=33),
         A.lean_to(-1.85, 1.85, -0.85, 0.05, 1.8, 1.5, 8, colors=("housing_red", "housing_red_lt")),
         A.bedroll(-0.85, 0.25, color="sage"), A.bedroll(0.85, 0.25, color="storage_bluegrey"),
         A.crate(1.55, 0.55, 0.36), load("hex", "sack").ground().fit((0.3, None, None)).at(-1.5, 0, 0.55),
         box((-0.03, 1.15, -0.02), (0.03, 1.45, 0.02), "ink")]
    lantern = A.octa((0.0, 1.08, 0.0), 0.08, "lamp_yellow")
    lantern.paint()
    p.append(lantern)
    p.append(A.ground_patch(0, 0.35, 0.8, "wood_light", 7, 35, squash=0.45))
    body = merge(p)
    body.paint()
    return body, {"door": (0.0, 0, 0.75), "bed_1": (-0.85, 0, 0.25), "bed_2": (0.85, 0, 0.25),
                  "light": (0.0, 1.08, 0.0)}, ((-1.8, 0, -0.85), (1.8, 1.6, -0.6)), [(-1.85, -0.88, 1.85, 0.6)]


def build(root):
    out = os.path.join(root, "assets/models/buildings")
    atlas = os.path.join(root, "assets/materials/palette_atlas.png")
    stats, sources = {}, set()
    for name, fn in (("house_l1", house_l1), ("house_l2", house_l2), ("house_l3", house_l3), ("shelter_l1", shelter)):
        body, markers, col, shadow = fn()
        sources |= body.sources
        stats[name] = A.finish(f"{out}/{name}.glb", name, body, markers, col, atlas, shadow)
    for name, w, d, seed in (("house_site_frame", 4.0, 4.0, 41), ("shelter_site_frame", 4.0, 2.0, 42)):
        frame = A.site_frame(w, d, seed=seed)
        sources |= frame.sources
        stats[name] = A.finish(f"{out}/{name}.glb", name, frame, {"input": (0.0, 0, d / 2 - 0.2)},
                               ((-w / 2 + 0.3, 0, -d / 2 + 0.3), (w / 2 - 0.3, 1.0, d / 2 - 0.3)), atlas)
    return stats, sorted(sources)


if __name__ == "__main__":
    s, src = build(sys.argv[1] if len(sys.argv) > 1 else ".")
    print(s)
    print("\n".join(src))
