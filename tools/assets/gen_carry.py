"""Carried goods (one per good, <= 80 tris) and backpack tiers for the `back` socket, plus path tiles.

Carry props: origin = the rig's `back` socket, character front = +Z, so loads sit behind the origin (z < 0).
Sizes are for the 1.75 m rig; they inherit the figure's scale in game.
Backpacks: backpack_8 / _12 / _16 / _24 match the NPC backpack capacities (GDD: 8 -> 12 -> 16 -> 24).
Path tiles: 2 x 2 m, origin at the tile centre, flat decals 1-2 cm high; edges are straight and identical on all
sides so tiles butt together in any rotation (paving joints repeat every 1 m).
Run: python3 tools/assets/gen_carry.py <repo_root>
"""
import os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(__file__))
import kit
from kit import box, merge
import archi as A

GOODS = ["wood", "scrap", "food", "water", "planks", "fuel", "metal", "tools", "medicine", "components", "ammo"]


def prism(center, axis, length, r, sides, name, caps=True, cap_name=None):
    """n-sided prism along 'x', 'y' or 'z' (cheap logs, jugs, cans)."""
    a = np.linspace(0, 2 * np.pi, sides + 1)
    c = np.asarray(center, float)
    def pt(ang, t):
        u, v = np.cos(ang) * r, np.sin(ang) * r
        return c + {"x": [t, u, v], "y": [u, t, v], "z": [u, v, t]}[axis]
    tris, names = [], []
    for i in range(sides):
        p0, p1, p2, p3 = pt(a[i], -length / 2), pt(a[i + 1], -length / 2), pt(a[i + 1], length / 2), pt(a[i], length / 2)
        tris += [[p0, p1, p2], [p0, p2, p3]]
        names += [name, name]
    if caps:
        for t in (-length / 2, length / 2):
            mid = c + {"x": [t, 0, 0], "y": [0, t, 0], "z": [0, 0, t]}[axis]
            for i in range(1, sides - 1):
                tris.append([pt(a[0], t), pt(a[i], t), pt(a[i + 1], t)] if t > 0 else [pt(a[0], t), pt(a[i + 1], t), pt(a[i], t)])
                names.append(cap_name or name)
    return kit.Part(np.array(tris), names)


def strap(w=0.42, z=-0.02, y0=-0.05, y1=0.05):
    return box((-w / 2, y0, z - 0.03), (w / 2, y1, z), "wood_dark")


def carry(good):
    if good == "wood":         # log bundle: three logs + strap
        p = [prism((0, -0.02 + dy, -0.14 + dz), "x", 0.62, 0.075, 5, "wood", cap_name="wood_light") for dy, dz in
             ((0, 0), (0, -0.15), (0.13, -0.075))] + [box((-0.05, -0.1, -0.3), (0.05, 0.2, -0.02), "wood_dark")]
    elif good == "scrap":      # sack with metal sticking out
        p = [box((-0.18, -0.18, -0.3), (0.18, 0.12, -0.02), "wood_light"),
             A.octa((0, 0.16, -0.16), 0.15, "wood_light"),
             box((-0.12, 0.1, -0.2), (-0.04, 0.34, -0.17), "concrete").rot((0, 0, 1), 12),
             box((0.04, 0.08, -0.14), (0.16, 0.26, -0.12), "rust")]
    elif good == "food":       # basket of produce
        p = [box((-0.2, -0.16, -0.32), (0.2, 0.06, -0.02), "wood_light"),
             box((-0.21, 0.04, -0.33), (0.21, 0.08, -0.01), "wood"),
             A.octa((-0.09, 0.12, -0.12), 0.08, "housing_red"), A.octa((0.08, 0.12, -0.2), 0.08, "leaf"),
             A.octa((0.0, 0.14, -0.1), 0.07, "lamp_yellow")]
    elif good == "water":      # two jugs
        p = [prism((x, -0.02, -0.15), "y", 0.36, 0.1, 6, "water", cap_name="cream") for x in (-0.11, 0.11)] + \
            [box((x - 0.03, 0.16, -0.18), (x + 0.03, 0.21, -0.12), "cream") for x in (-0.11, 0.11)]
    elif good == "planks":     # plank stack
        p = [box((-0.14, -0.2 + i * 0.075, -0.28), (0.14, -0.14 + i * 0.075, -0.03), ("wood_light", "wood")[i % 2])
             .rot((0, 0, 1), 0) for i in range(4)]
        p = [q.at(0, 0, 0) for q in p] + [box((-0.05, -0.22, -0.3), (0.05, 0.12, -0.01), "wood_dark")]
        p = [merge(p).fit((0.3, 0.32, 0.7)).rot((1, 0, 0), 90).ground().at(0, -0.2, -0.16)]
    elif good == "fuel":       # jerrycan
        p = [box((-0.16, -0.2, -0.24), (0.16, 0.18, -0.03), "rust"), box((-0.16, -0.05, -0.245), (0.16, 0.0, -0.02), "rust_dk"),
             box((-0.06, 0.18, -0.16), (0.06, 0.22, -0.1), "ink"), box((0.04, 0.18, -0.08), (0.12, 0.26, -0.05), "concrete_dark")]
    elif good == "metal":      # three ingots
        p = [box((-0.2, -0.16 + i * 0.1, -0.26), (0.2, -0.08 + i * 0.1, -0.06), ("concrete_light", "concrete")[i % 2])
             for i in range(3)] + [strap()]
    elif good == "tools":      # tool crate with a handle sticking out
        p = [A.crate(0, -0.16, 0.3, y=-0.17, color="wood_light"), box((0.06, 0.1, -0.2), (0.1, 0.34, -0.16), "wood"),
             box((0.0, 0.3, -0.2), (0.16, 0.36, -0.16), "concrete_dark")]
    elif good == "medicine":   # white box with a red cross
        p = [box((-0.16, -0.16, -0.26), (0.16, 0.14, -0.04), "cream"),
             box((-0.03, -0.09, -0.275), (0.03, 0.07, -0.26), "housing_red"),     # cross on the outward face
             box((-0.08, -0.04, -0.275), (0.08, 0.02, -0.26), "housing_red"),
             box((-0.03, 0.14, -0.2), (0.03, 0.145, -0.1), "housing_red")]
    elif good == "components": # blue-grey crate with a circuit board on top
        p = [box((-0.17, -0.16, -0.28), (0.17, 0.1, -0.03), "storage_bluegrey"),
             box((-0.12, 0.1, -0.22), (0.12, 0.13, -0.08), "leaf"), box((-0.04, 0.13, -0.17), (0.04, 0.16, -0.12), "ink")]
    elif good == "ammo":       # olive ammo box with brass latch
        p = [box((-0.19, -0.14, -0.24), (0.19, 0.1, -0.03), "military_olive"),
             box((-0.2, 0.1, -0.25), (0.2, 0.13, -0.02), "military_olive_dk"),
             box((-0.04, 0.0, -0.255), (0.04, 0.06, -0.24), "rust_light"),       # brass latch, outward face
             box((-0.15, -0.02, -0.25), (0.15, 0.0, -0.24), "military_olive_dk")]
    p = merge(p)
    p.paint()
    p.emissive[:] = False      # carried goods never glow
    return p


def backpack(cap):
    """8: satchel; 12: rucksack; 16: big rucksack + bedroll; 24: hauler frame pack with a tall load."""
    if cap == 8:
        p = [box((-0.14, -0.22, -0.16), (0.14, 0.02, -0.02), "wood"), box((-0.15, -0.02, -0.17), (0.15, 0.02, -0.01), "wood_dark")]
    elif cap == 12:
        p = [box((-0.18, -0.28, -0.24), (0.18, 0.16, -0.02), "sage"), box((-0.14, -0.24, -0.27), (0.14, -0.06, -0.24), "sage_dk"),
             box((-0.19, 0.12, -0.25), (0.19, 0.18, -0.01), "olive_dark")]
    elif cap == 16:
        p = [box((-0.2, -0.32, -0.28), (0.2, 0.22, -0.02), "storage_bluegrey"),
             box((-0.16, -0.28, -0.31), (0.16, -0.06, -0.28), "storage_bluegrey_dk"),
             prism((0, 0.3, -0.15), "x", 0.46, 0.09, 6, "sage", cap_name="cream")]
    else:
        frame = [box((x - 0.025, -0.45, -0.06), (x + 0.025, 0.55, -0.02), "wood_dark") for x in (-0.2, 0.2)] + \
                [box((-0.22, y - 0.025, -0.07), (0.22, y + 0.025, -0.02), "wood_dark") for y in (-0.4, 0.5)]
        load = [box((-0.2, -0.38, -0.36), (0.2, 0.08, -0.06), "cream"), box((-0.18, 0.08, -0.32), (0.18, 0.46, -0.08), "wood_light"),
                box((-0.21, 0.2, -0.33), (0.21, 0.25, -0.07), "rust")]
        p = frame + load
    p = merge(p)
    p.paint()
    p.emissive[:] = False
    return p


def path_tile(kind):
    """Flat 2 x 2 m decal with straight edges (tiles butt together); detail stays inside or repeats per metre."""
    y0, y1 = 0.004, 0.012
    rng = np.random.default_rng({"dirt": 1, "worn": 2, "paved": 3}[kind])
    if kind == "dirt":
        p = [box((-1, y0, -1), (1, y1, 1), "wood_light_dk")]
        for _ in range(9):          # pebbles and lighter dust, kept off the edges
            x, z = rng.uniform(-0.8, 0.8, 2)
            s = rng.uniform(0.05, 0.11)
            p.append(box((x - s, y1, z - s * 0.7), (x + s, y1 + 0.006, z + s * 0.7), rng.choice(["wood_light", "concrete"])))
    elif kind == "worn":
        p = [box((-1, y0, -1), (1, y1, 1), "concrete_light_dk")]
        for x in (-0.45, 0.45):     # wheel ruts run edge to edge along Z so they continue into the next tile
            p.append(box((x - 0.12, y1, -1), (x + 0.12, y1 + 0.004, 1), "concrete_dk"))
        for _ in range(5):
            x, z = rng.uniform(-0.75, 0.75), rng.uniform(-0.8, 0.8)
            p.append(box((x - 0.06, y1, z - 0.05), (x + 0.06, y1 + 0.006, z + 0.05), "wood_light_dk"))
    else:
        p = [box((-1, y0, -1), (1, y1, 1), "concrete")]   # joints show through between slabs
        for row in range(4):        # 0.5 m rows, half-offset every other row: pattern repeats every 1 m
            z0 = -1 + row * 0.5
            off = 0.25 if row % 2 else 0.0
            xs = np.arange(-1 - off, 1.01, 0.5)
            for x in xs:
                a, b = max(-1, x + 0.02), min(1, x + 0.48)
                if b - a > 0.05:
                    c = ("concrete_light", "concrete_light_dk")[(row + int(round((x + 1) * 2))) % 2 == 0 and row % 3 == 0]
                    p.append(box((a, y1, z0 + 0.02), (b, y1 + 0.008, z0 + 0.48), c))
    return merge(p)


def build(root):
    atlas = os.path.join(root, "assets/materials/palette_atlas.png")
    stats = {}
    for g in GOODS:
        stats[g] = kit.export_static(os.path.join(root, f"assets/models/carry/{g}.glb"), f"carry_{g}", carry(g), atlas=atlas)
    for cap in (8, 12, 16, 24):
        stats[f"backpack_{cap}"] = kit.export_static(os.path.join(root, f"assets/models/carry/backpack_{cap}.glb"),
                                                     f"backpack_{cap}", backpack(cap), atlas=atlas)
    for kind in ("dirt", "worn", "paved"):
        stats[f"path_{kind}"] = kit.export_static(os.path.join(root, f"assets/models/paths/path_{kind}.glb"),
                                                  f"path_{kind}", path_tile(kind), atlas=atlas)
    return stats


if __name__ == "__main__":
    print(build(sys.argv[1] if len(sys.argv) > 1 else "."))
