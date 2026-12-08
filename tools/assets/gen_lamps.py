"""Lamp post L1-L3 + construction frame (1x1 cell, infrastructure: cream trims, emissive lamp-yellow bulbs).

Gameplay radius grows 6 / 8 / 10 m by level (data/buildings.json); the light pool prop is authored at 6 m, so the game
scales `props/light_pool.glb` by radius / 6 at the `light` marker. Levels read as: wooden post with a hanging lantern
-> metal post with a street head -> twin-head post with a small solar panel and battery box.
Run: OUTPOST_SOURCES=<packs> python3 tools/assets/gen_lamps.py <repo_root>
"""
import os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(__file__))
import kit
from kit import box, merge, load
import archi as A

H = 0.9  # half extent of a 1x1 plot (2 m) minus the 0.1 m margin


def base_stones(r=0.32, n=6):
    parts = []
    for k in range(n):
        a = k / n * 2 * np.pi
        parts.append(box((np.cos(a) * r - 0.09, 0, np.sin(a) * r - 0.07), (np.cos(a) * r + 0.09, 0.13, np.sin(a) * r + 0.07),
                         "concrete"))
    return merge(parts)


def lamp_l1():
    post = box((-0.07, 0, -0.07), (0.07, 2.45, 0.07), "wood_dark")
    arm = merge([box((-0.05, 2.25, -0.05), (0.05, 2.33, 0.62), "wood"),
                 box((-0.04, 1.95, 0.0), (0.04, 2.27, 0.08), "wood")])          # brace
    chain = box((-0.012, 1.98, 0.55), (0.012, 2.25, 0.58), "ink")
    lantern = merge([box((-0.12, 1.72, 0.44), (0.12, 1.76, 0.68), "cream"), box((-0.12, 1.98, 0.44), (0.12, 2.02, 0.68), "cream"),
                     A.octa((0, 1.87, 0.56), 0.1, "lamp_yellow")])
    lantern.paint()
    can = box((0.22, 0, -0.3), (0.42, 0.32, -0.12), "rust")
    body = merge([post, arm, chain, lantern, base_stones(), can, A.ground_patch(0, 0.15, 0.45, "wood_light", 6, 51, squash=0.8)])
    body.paint()
    return body, {"light": (0.0, 1.87, 0.56)}, ((-0.1, 0, -0.1), (0.1, 2.45, 0.1))


def lamp_l2():
    post = merge([box((-0.08, 0, -0.08), (0.08, 2.85, 0.08), "concrete_dark"),
                  box((-0.2, 0, -0.2), (0.2, 0.35, 0.2), "concrete")])
    arm = merge([box((-0.05, 2.75, -0.05), (0.05, 2.83, 0.55), "concrete_dark"),
                 box((-0.04, 2.45, 0.0), (0.04, 2.77, 0.07), "concrete_dark")])
    head = merge([box((-0.21, 2.74, 0.37), (0.21, 2.8, 0.79), "cream"),           # cap
                  box((-0.16, 2.48, 0.42), (0.16, 2.74, 0.74), "lamp_yellow"),     # glowing glass, visible from above
                  box((-0.18, 2.44, 0.4), (0.18, 2.48, 0.76), "cream")])
    head.paint()
    tank = merge([A.barrel(0.42, -0.35, 0.5, 0.17, color="rust"), box((0.25, 0.25, -0.1), (0.35, 0.3, -0.02), "ink")])
    body = merge([post, arm, head, tank, A.ground_patch(0, 0.15, 0.5, "concrete_light", 7, 52, squash=0.8)])
    body.paint()
    return body, {"light": (0.0, 2.6, 0.58)}, ((-0.2, 0, -0.2), (0.2, 2.85, 0.2))


def lamp_l3():
    post = merge([box((-0.09, 0, -0.09), (0.09, 3.2, 0.09), "concrete_dark"),
                  box((-0.24, 0, -0.24), (0.24, 0.4, 0.24), "concrete")])
    parts = [post]
    heads = []
    for s in (-1, 1):
        parts.append(box((min(0, s * 0.62), 3.05, -0.05), (max(0, s * 0.62), 3.13, 0.05), "concrete_dark"))
        hx = s * 0.55
        parts.append(box((hx - 0.2, 3.04, -0.2), (hx + 0.2, 3.1, 0.2), "cream"))
        parts.append(box((hx - 0.15, 2.78, -0.15), (hx + 0.15, 3.04, 0.15), "lamp_yellow"))
        parts.append(box((hx - 0.17, 2.74, -0.17), (hx + 0.17, 2.78, 0.17), "cream"))
        heads.append((hx, 2.9, 0.0))
    panel = merge([box((-0.36, 0, -0.24), (0.36, 0.04, 0.24), "storage_bluegrey"),
                   box((-0.4, -0.03, -0.28), (0.4, 0.0, 0.28), "cream")])
    for t in panel.tris:   # tilt toward the sun/camera, resting on the post top
        t[:, 1] += 3.3 - t[:, 2] * 0.35
    panel = merge([panel, box((-0.03, 3.2, -0.03), (0.03, 3.3, 0.03), "concrete_dark")])
    battery = merge([box((0.2, 0.0, -0.55), (0.6, 0.45, -0.25), "storage_bluegrey"),
                     box((0.25, 0.45, -0.5), (0.33, 0.5, -0.45), "rust"), box((0.47, 0.45, -0.5), (0.55, 0.5, -0.45), "ink")])
    body = merge(parts + [panel, battery, A.ground_patch(0, 0.1, 0.6, "concrete_light", 8, 53, squash=0.8)])
    body.paint()
    c = np.mean(heads, axis=0)
    return body, {"light": tuple(np.round(c, 3))}, ((-0.24, 0, -0.24), (0.24, 3.2, 0.24))


def build(root):
    out = os.path.join(root, "assets/models/buildings")
    atlas = os.path.join(root, "assets/materials/palette_atlas.png")
    stats = {}
    for name, fn in (("lamp_post_l1", lamp_l1), ("lamp_post_l2", lamp_l2), ("lamp_post_l3", lamp_l3)):
        body, markers, col = fn()
        bmin, bmax = body.bounds
        assert np.abs([bmin[0], bmax[0], bmin[2], bmax[2]]).max() <= H, (name, bmin, bmax)
        stats[name] = A.finish(f"{out}/{name}.glb", name, body, markers, col, atlas, [(-0.3, -0.3, 0.3, 0.3)], ao_dist=0.8)
    frame = merge([A.site_frame(2.0, 2.0, seed=54, wall_h=0.5)])
    stats["lamp_post_site_frame"] = A.finish(f"{out}/lamp_post_site_frame.glb", "lamp_post_site_frame", frame,
                                             {"input": (0.0, 0, 0.75)}, ((-0.6, 0, -0.6), (0.6, 0.6, 0.6)), atlas)
    return stats


if __name__ == "__main__":
    print(build(sys.argv[1] if len(sys.argv) > 1 else "."))
