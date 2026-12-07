"""Caravan wagon (ASSET_BRIEF §6, <= 800 tris) for walk-up trading (GDD M6).

Hand-pulled covered cart, long side toward the camera (+Z) with a fold-down counter of goods on display so it reads
as a shop from the game camera. Markers: `trade` (where the hero stands to open the trade), `light` (lantern).
Run: python3 tools/assets/gen_caravan.py <repo_root>
"""
import os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(__file__))
import kit
from kit import box, merge
import archi as A
from gen_carry import prism


def canvas(x0, x1, cy, r, segs=5, colors=("cream", "cream_dk")):
    """Arched canvas cover: half-polygon strips running along X, plus end hoops."""
    a = np.linspace(0, np.pi, segs + 1)
    tris, names = [], []
    for i in range(segs):
        z0, y0 = np.cos(a[i]) * r, cy + np.sin(a[i]) * r
        z1, y1 = np.cos(a[i + 1]) * r, cy + np.sin(a[i + 1]) * r
        q = [[x0, y0, z0], [x1, y0, z0], [x1, y1, z1], [x0, y1, z1]]
        tris += [[q[0], q[2], q[1]], [q[0], q[3], q[2]]]
        names += [colors[i % 2]] * 2
    part = A.two_sided(kit.Part(np.array(tris), names))
    hoops = []
    for x in (x0 + 0.03, x1 - 0.03):
        for i in range(segs):
            z0, y0 = np.cos(a[i]) * (r + 0.03), cy + np.sin(a[i]) * (r + 0.03)
            z1, y1 = np.cos(a[i + 1]) * (r + 0.03), cy + np.sin(a[i + 1]) * (r + 0.03)
            hoops.append(box((x - 0.03, min(y0, y1), min(z0, z1)), (x + 0.03, max(y0, y1) + 0.04, max(z0, z1) + 0.04),
                             "wood_dark"))
    return merge([part] + hoops)


def wagon():
    p = [box((-1.5, 0.45, -0.72), (1.3, 0.62, 0.72), "wood"),                       # bed
         box((-1.52, 0.62, 0.66), (1.32, 0.85, 0.74), "wood_light"),                 # side boards
         box((-1.52, 0.62, -0.74), (1.32, 0.85, -0.66), "wood_light"),
         box((-1.52, 0.62, -0.72), (-1.44, 0.85, 0.72), "wood_light"),
         canvas(-1.4, 1.05, 0.85, 0.7, colors=("cream", "rust_light"))]
    for x in (-1.0, 0.85):                                                          # wheels + axles
        for z in (-0.84, 0.84):
            p.append(prism((x, 0.42, z), "z", 0.12, 0.42, 8, "wood_dark", cap_name="wood"))
            p.append(box((x - 0.07, 0.35, z - 0.08 if z > 0 else z - 0.02), (x + 0.07, 0.49, z + 0.02 if z > 0 else z + 0.08),
                         "concrete_dark"))
        p.append(box((x - 0.05, 0.38, -0.8), (x + 0.05, 0.46, 0.8), "wood_dark"))
    for z in (-0.45, 0.45):                                                         # pull shafts + cross bar
        p.append(box((1.3, 0.5, z - 0.04), (2.25, 0.58, z + 0.04), "wood_dark"))
    p.append(box((2.15, 0.5, -0.5), (2.23, 0.58, 0.5), "wood_dark"))
    # fold-down counter on the camera side with goods on display
    p.append(box((-1.2, 0.78, 0.74), (0.6, 0.84, 1.12), "wood_light"))
    p.append(box((-1.15, 0.45, 1.06), (-1.08, 0.8, 1.12), "wood_dark"))
    p.append(box((0.48, 0.45, 1.06), (0.55, 0.8, 1.12), "wood_dark"))
    for i, (c, h) in enumerate((("rust_light", 0.18), ("water", 0.22), ("leaf", 0.16), ("cream", 0.2), ("concrete_light", 0.14))):
        x = -1.05 + i * 0.32
        p.append(box((x, 0.84, 0.8), (x + 0.22, 0.84 + h, 1.02), c))
    # rear: crates, a barrel, hanging pots; front: lantern on a pole; trader's flag on the roof
    p += [A.crate(-1.25, -0.35, 0.42, y=0.62), A.crate(-1.2, 0.2, 0.34, y=0.62, color="wood"),
          A.barrel(-1.85, -0.3, 0.7, 0.24, color="storage_bluegrey"),
          box((1.0, 0.95, 0.62), (1.18, 1.12, 0.8), "concrete_dark"), box((1.02, 0.85, 0.66), (1.16, 0.95, 0.78), "rust"),
          box((1.18, 0.62, -0.04), (1.24, 1.85, 0.04), "wood_dark"), box((1.24, 1.8, -0.02), (1.5, 1.85, 0.02), "wood_dark")]
    lantern = merge([box((1.4, 1.5, -0.09), (1.58, 1.54, 0.09), "cream"), A.octa((1.49, 1.62, 0.0), 0.08, "lamp_yellow"),
                     box((1.4, 1.71, -0.09), (1.58, 1.75, 0.09), "cream"), box((1.48, 1.75, -0.01), (1.5, 1.8, 0.01), "ink")])
    flag = A.tri_part([[[-0.2, 1.62, 0.0], [-0.2, 2.15, 0.0], [0.35, 1.92, 0.0]]], "rust_light")
    pole = box((-0.24, 1.5, -0.025), (-0.19, 2.2, 0.025), "wood_dark")
    p += [lantern, flag, pole]
    body = merge(p)
    body.paint()
    return body


def build(root):
    atlas = os.path.join(root, "assets/materials/palette_atlas.png")
    body = wagon()
    kit.bake(body, max_dist=0.9)
    n = kit.export_static(os.path.join(root, "assets/models/props/caravan_wagon.glb"), "caravan_wagon", body,
                          markers={"trade": (-0.3, 0, 1.6), "light": (1.49, 1.62, 0.0)},
                          colonly=((-1.55, 0, -0.9), (1.35, 1.6, 0.9)), atlas=atlas,
                          shadow=kit.shadow_skirt([(-1.6, -0.95, 1.4, 0.95)]))
    return {"caravan_wagon": n}


if __name__ == "__main__":
    print(build(sys.argv[1] if len(sys.argv) > 1 else "."))
