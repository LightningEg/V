"""Remaining building models (Art batch 5): kiln, smelter, workshop, ammo_bench, well, farm, herb_garden,
woodcutter_lodge, scavenger_hut, forager_hut, depot (= warehouse). L1-L3 + construction frame each.

Category colours (ASSET_BRIEF §2.2): stations = rust roofs/accents; huts and the depot = storage blue-grey.
Stations: op_spot_1..N (N = 1/2/3 by level, from data), input, output; piles show the recipe's goods using the
carried-goods props. Huts / depot: deposit + door. Front = +Z. 1x2 plots are authored 4 m wide x 2 m deep.
Run: OUTPOST_SOURCES=<packs> python3 tools/assets/gen_stations.py <repo_root>
"""
import os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(__file__))
import kit
from kit import box, merge, load
import archi as A
from gen_carry import carry, prism
from gen_caravan import canvas
import gen_sawmill as S
for _n in ('log', 'log_pile', 'lean_to', 'ground_patch', 'octa'):
    setattr(A, _n, getattr(S, _n))

ROOF = ("rust", "rust_light")
STORE = ("storage_bluegrey", "storage_bluegrey_lt")


# ------------------------------------------------------------------------------------------------ helpers
def pile(good, x, z, n=3, s=1.6, seed=0):
    """A small heap of a good on the ground, built from its carried-goods prop."""
    rng = np.random.default_rng(seed)
    parts = []
    for i in range(n):
        p = carry(good).ground()
        p.tris = p.tris * s
        p.rot((0, 1, 0), float(rng.uniform(-25, 25)) + (90 if i % 2 else 0))
        p.ground()
        lay = i // 2
        p.at(x + (i % 2 - 0.5) * 0.42 * s * (1 if n > 1 else 0), lay * 0.3 * s, z + rng.uniform(-0.05, 0.05))
        parts.append(p)
    out = merge(parts)
    out.emissive[:] = False
    return out


def bricks(x0, x1, z0, z1, y0, y1, rows=4, colors=("rust_light", "rust")):
    h = (y1 - y0) / rows
    return merge([box((x0 - (i % 2) * 0.02, y0 + i * h, z0 - (i % 2) * 0.02), (x1 + (i % 2) * 0.02, y0 + (i + 1) * h - 0.015,
                       z1 + (i % 2) * 0.02), colors[i % 2]) for i in range(rows)])


def glow(x0, y0, z, x1, y1):
    g = box((x0, y0, z), (x1, y1, z + 0.04), "lamp_yellow")
    g.paint()
    return g


def shed(x0, x1, z0, z1, h, roof=ROOF, door_x=None, window_x=None, lit=False, seed=0, ridge=None):
    """Plank shed with a gable roof; optional door and front window."""
    p = [A.plank_wall_x(x0, x1, z1, 0, h, seed=seed), A.plank_wall_x(x0, x1, z0, 0, h, seed=seed + 1),
         A.plank_wall_z(z0, z1, x0, 0, h, seed=seed + 2), A.plank_wall_z(z0, z1, x1, 0, h, seed=seed + 3),
         A.corner_posts(x0, x1, z0, z1, 0, h + 0.05), A.gable_roof(x0, x1, z0, z1, h, ridge or h + 0.8,
                                                                    strips=8, colors=roof, ridge_color=roof[0] + "_dk")]
    if door_x is not None:
        p.append(A.door(door_x, z1 + 0.06, w=0.7, h=min(1.7, h - 0.4)))
    if window_x is not None:
        p.append(A.window(window_x, h * 0.6, z1 + 0.06, w=0.5, h=0.45, lit=lit, shutters=False))
    out = merge(p)
    out.paint()
    return out


def canopy(x0, x1, zb, zf, hb, hf, roof=ROOF, strips=8):
    return A.lean_to(x0, x1, zb, zf, hb, hf, strips, colors=roof)


def spots2(level):
    """2x2 stations: operators stand along the front edge."""
    return {k: v for k, v in (("op_spot_1", (0.0, 0, 0.35)), ("op_spot_2", (-0.85, 0, 0.3)), ("op_spot_3", (0.85, 0, 0.3)))
            if int(k[-1]) <= level}


def spots1(level):
    return {k: v for k, v in (("op_spot_1", (0.0, 0, 0.62)), ("op_spot_2", (-0.6, 0, 0.45)), ("op_spot_3", (0.6, 0, 0.45)))
            if int(k[-1]) <= level}


IO2 = {"input": (-1.5, 0, 0.6), "output": (1.5, 0, 0.6)}
IO1 = {"input": (-0.7, 0, -0.15), "output": (0.7, 0, -0.15)}


# ------------------------------------------------------------------------------------------------ stations 2x2
def kiln(level):
    """Wood -> fuel (charcoal). Brick dome kiln with a glowing mouth; L2 chimney + lean-to; L3 twin kilns, shed roof."""
    p, smoke = [], None
    def one(cx, cz, s=1.0):
        q = [bricks(cx - 0.6 * s, cx + 0.6 * s, cz - 0.55 * s, cz + 0.55 * s, 0, 0.9 * s, rows=4),
             box((cx - 0.5 * s, 0.9 * s, cz - 0.45 * s), (cx + 0.5 * s, 1.15 * s, cz + 0.45 * s), "rust"),
             box((cx - 0.3 * s, 1.15 * s, cz - 0.25 * s), (cx + 0.3 * s, 1.3 * s, cz + 0.25 * s), "rust_light"),
             box((cx - 0.26 * s, 0.05, cz + 0.55 * s), (cx + 0.26 * s, 0.5 * s, cz + 0.6 * s), "ink"),
             glow(cx - 0.2 * s, 0.08, cz + 0.58 * s, cx + 0.2 * s, 0.4 * s)]
        return merge(q)
    if level == 1:
        p += [one(0, -0.75), A.chimney(0.3, -0.95, 1.1, 0.5, w=0.24)[0]]
        smoke = (0.3, 1.8, -0.95)
    elif level == 2:
        p += [one(0, -0.75, 1.15)]
        ch, smoke = A.chimney(0.35, -1.0, 1.2, 1.1, w=0.3)
        p += [ch, canopy(-1.85, -0.75, -1.85, 0.0, 2.0, 1.75, strips=4)]
    else:
        p += [one(-0.65, -0.8, 0.95), one(0.65, -0.8, 0.95)]
        ch, smoke = A.chimney(0.0, -1.15, 1.2, 1.5, w=0.32)
        p += [ch, canopy(-1.88, 1.88, -1.88, 0.05, 2.6, 2.1, strips=12)]
    p += [pile("wood", -1.4, -0.45, 2 + level), pile("fuel", 1.4, -0.45, 1 + level, s=1.4, seed=3),
          A.ground_patch(0, 0.2, 0.8, "concrete_dark", 8, 61 + level, squash=0.5)]
    body = merge(p)
    body.paint()
    return body, {**spots2(level), **IO2, "fx_smoke": smoke}, ((-0.7, 0, -1.35), (0.7, 1.2, -0.15))


def smelter(level):
    """Scrap + fuel -> metal. Barrel furnace -> brick furnace with bellows -> covered foundry with ingot rack."""
    p = []
    if level == 1:
        p += [A.barrel(0, -0.8, 1.2, 0.45, color="concrete_dark", band="rust"), glow(-0.18, 0.25, -0.38, 0.18, 0.55)]
        ch, smoke = A.chimney(0.0, -0.8, 1.2, 0.7, w=0.22, color="rust")
    else:
        s = 1.0 if level == 2 else 1.15
        p += [bricks(-0.65 * s, 0.65 * s, -1.4, -0.25, 0, 1.3 * s, rows=5, colors=("concrete", "concrete_light")),
              box((-0.3, 0.2, -0.27), (0.3, 0.7, -0.22), "ink"), glow(-0.24, 0.24, -0.24, 0.24, 0.62)]
        ch, smoke = A.chimney(0.35, -1.05, 1.3 * s, 1.0 + 0.3 * level, w=0.34, color="rust")
        p.append(box((0.75, 0.2, -0.95), (1.25, 0.55, -0.55), "wood"))                      # bellows
        p.append(box((0.8, 0.55, -0.9), (1.2, 0.62, -0.6), "wood_dark"))
        if level == 3:
            p += [canopy(-1.88, 1.88, -1.88, 0.05, 2.7, 2.2, strips=12),
                  box((-1.75, 0, 0.55), (-1.05, 0.08, 1.2), "wood_dark")]
            for i in range(3):
                p.append(box((-1.7, 0.08 + i * 0.1, 0.6 + i * 0.02), (-1.1, 0.16 + i * 0.1, 1.15 - i * 0.02),
                             ("concrete_light", "concrete")[i % 2]))
        else:
            p.append(canopy(-0.9, 0.9, -1.85, -0.1, 2.3, 2.0, strips=6))
    p += [ch, pile("scrap", -1.4, -0.4, 1 + level, seed=5), pile("fuel", -1.45, 0.35, 1, s=1.3, seed=6),
          pile("metal", 1.4, -0.4, level, s=1.5, seed=7), A.ground_patch(0, 0.0, 0.85, "concrete_dark", 8, 71 + level, squash=0.6)]
    body = merge(p)
    body.paint()
    return body, {**spots2(level), **IO2, "fx_smoke": smoke}, ((-0.75, 0, -1.4), (0.75, 1.4, -0.2))


def workshop(level):
    """Planks + metal -> tools. Bench under a tarp -> shed with tool wall -> enclosed workshop, lit window, crane."""
    p = []
    bench = merge([load("hex", "pallet").ground().fit((1.8, 0.85, 0.7)).paint({"wood_light": "wood", "rust": "wood", "rust_light": "wood_light"}),
                   box((-0.6, 0.85, -0.15), (-0.35, 1.0, 0.1), "concrete_dark"), box((0.3, 0.85, -0.1), (0.55, 0.92, 0.05), "rust")]).at(0, 0, -0.55)
    wall = merge([box((-1.6, 0.9, -1.55), (1.6, 1.9, -1.45), "wood_dark")] +
                 [box((x - 0.04, 1.05, -1.45), (x + 0.04, 1.6, -1.4), "concrete_light") for x in (-1.1, -0.6, -0.1, 0.4, 0.9, 1.3)])
    p += [bench, wall, A.plank_wall_x(-1.7, 1.7, -1.55, 0, 2.0, seed=81)]
    if level == 1:
        p.append(A.two_sided(canopy(-1.4, 1.4, -1.6, -0.1, 2.1, 1.7, roof=("cream", "cream_dk"), strips=6)))
    else:
        p += [A.plank_wall_z(-1.55, -0.2, -1.7, 0, 2.0, seed=82), A.plank_wall_z(-1.55, -0.2, 1.7, 0, 2.0, seed=83),
              canopy(-1.85, 1.85, -1.85, 0.05, 2.5 + 0.2 * level, 2.0 + 0.2 * level, strips=12)]
        p.append(box((1.1, 0, -0.7), (1.45, 0.75, -0.35), "concrete_dark"))                  # anvil / vise block
        p.append(box((1.05, 0.75, -0.75), (1.5, 0.85, -0.3), "concrete"))
    if level == 3:
        p += [A.window(-1.2, 1.5, -1.43, w=0.5, h=0.4, lit=True, shutters=False),
              box((1.72, 0, 0.55), (1.84, 2.4, 0.67), "rust"), box((0.9, 2.3, 0.55), (1.84, 2.4, 0.67), "rust"),
              box((1.6, 1.9, 0.57), (1.8, 2.3, 0.65), "rust_dk"),
              box((0.98, 1.45, 0.59), (1.02, 2.3, 0.63), "ink"), box((0.86, 1.3, 0.5), (1.14, 1.45, 0.72), "concrete_dark"),
              S.string_lights(-1.7, 1.6, 0.0, 2.15, n=6)]
    p += [pile("planks", -1.4, 0.3, 1 + level, s=1.3, seed=9), pile("metal", -1.0, 0.75, 1, s=1.3, seed=10),
          pile("tools", 1.4, 0.4, level, s=1.4, seed=11), A.ground_patch(0, 0.1, 0.9, "wood_light", 8, 81 + level, squash=0.5)]
    body = merge(p)
    body.paint()
    return body, {**spots2(level), **IO2}, ((-0.95, 0, -0.95), (0.95, 1.0, -0.15))


def herb_garden(level):
    """Water -> medicine. Planter beds + drying rack -> more beds + barrel -> small greenhouse tunnel."""
    p = [A.planter(-1.7, -0.3, -1.6, -1.1, "leaf", 4, seed=1), A.planter(0.3, 1.7, -1.6, -1.1, "sage", 4, seed=2)]
    if level >= 2:
        p += [A.planter(-1.7, -0.3, -0.85, -0.35, "olive", 4, seed=3), A.planter(0.3, 1.7, -0.85, -0.35, "leaf", 4, seed=4),
              A.barrel(-1.65, 0.75, 0.7, 0.25, color="water")]
    rack = merge([box((x - 0.04, 0, -0.05), (x + 0.04, 1.3, 0.05), "wood_dark") for x in (-0.55, 0.55)] +
                 [box((-0.6, 1.25, -0.05), (0.6, 1.3, 0.05), "wood_dark")] +
                 [box((x - 0.06, 0.85, -0.02), (x + 0.06, 1.25, 0.02), c) for x, c in ((-0.35, "sage"), (-0.1, "leaf"), (0.15, "olive"), (0.4, "sage"))])
    p.append(rack.at(0, 0, 0.1 if level < 3 else -0.15))
    if level == 3:
        gh = canvas(-1.8, 1.8, 0.0, 0.62, segs=4, colors=("water", "concrete_light"))
        gh.tris[..., 2] += -1.35
        p.append(gh)
    p += [pile("water", -1.45, 0.4, 1, s=1.3, seed=12), pile("medicine", 1.45, 0.4, level, s=1.4, seed=13),
          A.ground_patch(0, -0.6, 1.1, "wood_dark", 9, 91 + level, squash=0.6)]
    body = merge(p)
    body.paint()
    return body, {**spots2(level), **IO2}, ((-1.75, 0, -1.65), (1.75, 0.35, -1.05))


# ------------------------------------------------------------------------------------------------ stations 1x1
def ammo_bench(level):
    """Scrap -> ammo. Small bench with boxes -> + shelf and lamp -> + canopy and a stacked crate tower."""
    p = [box((-0.6, 0, -0.75), (0.6, 0.75, -0.25), "wood"), box((-0.65, 0.75, -0.8), (0.65, 0.82, -0.2), "wood_light"),
         box((-0.35, 0.82, -0.6), (-0.1, 0.95, -0.4), "concrete_dark"), box((0.1, 0.82, -0.6), (0.4, 0.97, -0.38), "military_olive")]
    if level >= 2:
        p += [box((-0.6, 1.2, -0.85), (0.6, 1.26, -0.65), "wood_dark"),
              box((-0.5, 1.26, -0.82), (-0.2, 1.45, -0.68), "military_olive"), box((0.15, 1.26, -0.82), (0.45, 1.42, -0.68), "military_olive_dk")]
        lamp = merge([box((0.55, 0.82, -0.75), (0.6, 1.4, -0.7), "ink"), A.octa((0.5, 1.4, -0.6), 0.06, "lamp_yellow")])
        p.append(lamp)
    if level == 3:
        p.append(canopy(-0.88, 0.88, -0.88, 0.2, 1.9, 1.65, strips=6))
    p += [pile("scrap", -0.65, 0.2, 1, s=1.0, seed=14), pile("ammo", 0.65, 0.2, level, s=1.0, seed=15)]
    body = merge(p)
    body.paint()
    return body, {**spots1(level), "input": (-0.7, 0, 0.6), "output": (0.7, 0, 0.6)}, ((-0.6, 0, -0.8), (0.6, 0.8, -0.2))


def well(level):
    """Water source. Stone well with crank -> hand pump on a pad with trough -> small water tower with pump."""
    p = []
    if level == 1:
        p += [A.barrel(0, -0.15, 0.55, 0.48, color="concrete", band="concrete_dark", lid="water"),
              box((-0.2, 0.55, 0.12), (0.2, 0.62, 0.36), "wood_light"),
                     box((-0.6, 0, -0.2), (-0.52, 1.3, -0.1), "wood_dark"), box((0.52, 0, -0.2), (0.6, 1.3, -0.1), "wood_dark"),
                     box((-0.62, 1.2, -0.19), (0.62, 1.27, -0.11), "wood"),
                     A.gable_roof(-0.65, 0.65, -0.45, 0.15, 1.3, 1.6, over=0.12, strips=4, colors=ROOF, ridge_color="rust_dk"),
                     box((-0.1, 0.7, -0.2), (0.1, 0.9, -0.1), "wood_light")]
    else:
        p += [box((-0.7, 0, -0.7), (0.7, 0.12, 0.3), "concrete_light"),
              box((-0.08, 0.12, -0.45), (0.08, 1.0, -0.29), "storage_bluegrey"),
              box((-0.05, 0.75, -0.3), (0.05, 0.82, -0.05), "storage_bluegrey"),
              box((0.05, 0.95, -0.4), (0.45, 1.0, -0.34), "concrete_dark"),
              box((-0.55, 0.12, -0.1), (0.55, 0.42, 0.2), "wood"), box((-0.5, 0.36, -0.05), (0.5, 0.4, 0.15), "water")]
        if level == 3:
            tower = load("city", "watertower").ground().fit((None, 2.1, None))
            tower.paint({"concrete": "storage_bluegrey", "concrete_light": "storage_bluegrey_lt", "concrete_dark": "concrete_dark",
                         "rust": "rust", "wood": "wood_dark"})
            tmin, tmax = tower.bounds
            sc = min(1.0, 1.0 / max(tmax[0] - tmin[0], tmax[2] - tmin[2]))
            tower.tris *= np.array([sc, 1, sc])
            tower.at(0.38, 0, -0.45)
            p.append(tower)
    p.append(pile("water", 0.65, 0.55, level, s=0.95, seed=16))
    body = merge(p)
    body.paint()
    return body, {**spots1(level), "input": (-0.7, 0, 0.6), "output": (0.7, 0, 0.6)}, ((-0.6, 0, -0.7), (0.6, 0.6, 0.2))


# ------------------------------------------------------------------------------------------------ farm 3x3
def farm(level):
    """Water -> food. Fenced crop rows + tool shed; scarecrow and rain barrels; L3 irrigation pipes + polytunnel."""
    p = []
    z_start = -2.55 if level < 3 else -1.45
    rows = (4, 6, 5)[level - 1]
    span = 1.75 - z_start
    for i in range(rows):
        z = z_start + i * span / rows
        p.append(box((-2.6, 0, z), (0.95, 0.08, z + 0.3), "wood_dark"))
        for k in range(5):
            x = -2.25 + k * 0.72
            p.append(A.octa((x, 0.22, z + 0.15), 0.16, ("leaf", "olive", "sage")[(i + k) % 3]))
    xs = np.arange(-2.85, 2.86, 0.95)
    fence = [box((x, 0, 2.78), (x + 0.07, 0.5, 2.85), "wood_light") for x in xs] + \
            [box((-2.86, 0.3, 2.77), (2.86, 0.35, 2.86), "wood")] + \
            [box((-2.86, 0, z), (-2.79, 0.5, z + 0.07), "wood_light") for z in xs] + \
            [box((-2.87, 0.3, -2.86), (-2.78, 0.35, 2.86), "wood")] + \
            [box((-2.86, 0.3, -2.87), (1.25, 0.35, -2.78), "wood")]
    p += fence
    p.append(shed(1.3, 2.75, -2.7, -1.4, 1.6, roof=ROOF, door_x=2.0, seed=101, ridge=2.2))
    if level >= 2:
        sc = merge([box((-0.05, 0, -0.05), (0.05, 1.5, 0.05), "wood_dark"), box((-0.45, 1.15, -0.04), (0.45, 1.22, 0.04), "wood_dark"),
                    box((-0.22, 0.75, -0.12), (0.22, 1.2, 0.12), "rust_light"), A.octa((0, 1.4, 0), 0.14, "cream"),
                    box((-0.25, 1.48, -0.25), (0.25, 1.52, 0.25), "wood_light")])
        p += [sc.at(-0.9, 0, 0.2), A.barrel(2.45, -0.95, 0.8, 0.27, color="water", seg=6)]
        if level == 2:
            p.append(A.barrel(2.45, -0.35, 0.8, 0.27, color="water", seg=6))
    if level == 3:
        tunnel = canvas(-2.6, 0.95, 0.0, 0.8, segs=4, colors=("water", "concrete_light"))
        tunnel.tris[..., 2] += -2.1
        pipe = merge([box((-2.6, 0.05, z - 0.03), (1.3, 0.1, z + 0.03), "storage_bluegrey") for z in (-0.55, 0.65)])
        p += [tunnel, pipe]
    p += [pile("water", 1.6, 1.4, 1, s=1.4, seed=17), pile("food", 2.3, 2.2, min(level, 2), s=1.5, seed=18),
          A.ground_patch(1.9, 1.4, 0.9, "wood_light", 8, 111, squash=0.8)]
    body = merge(p)
    body.paint()
    spots = {k: v for k, v in (("op_spot_1", (-0.85, 0, 1.0)), ("op_spot_2", (-1.9, 0, 1.6)), ("op_spot_3", (0.3, 0, 1.6))) if int(k[-1]) <= level}
    return body, {**spots, "input": (1.6, 0, 0.9), "output": (2.4, 0, 1.6)}, ((1.3, 0, -2.7), (2.75, 1.6, -1.4))


# ------------------------------------------------------------------------------------------------ huts and depot (1x2)
def hut(kind, level):
    """Gathering huts: storage hut (blue-grey roof) with the good it collects heaped out front; levels add room."""
    good = {"woodcutter_lodge": "wood", "scavenger_hut": "scrap", "forager_hut": "food"}[kind]
    w = 0.85 + 0.12 * (level - 1)
    p = [shed(-w, w, -0.85, 0.2, 1.5 + 0.12 * level, roof=STORE, door_x=-w * 0.4, window_x=w * 0.45 if level >= 2 else None,
              lit=level == 3, seed=120 + level)]
    p.append(pile(good, -1.45, 0.35, 2 + level, s=1.7, seed=20 + level))          # the heap tells you what the hut collects
    if kind == "woodcutter_lodge":
        p += [A.log_pile(-1.45, -0.55, 2, 1),
              merge([A.log(0.5, 0.42).rot((1, 0, 0), -90).ground().at(1.4, 0, 0.45),
                     box((1.39, 0.5, 0.35), (1.43, 0.85, 0.55), "wood_light"), box((1.33, 0.78, 0.4), (1.5, 0.88, 0.5), "concrete")])]
        if level >= 2:
            p.append(merge([box((1.1, 0, -0.8), (1.8, 0.06, -0.2), "wood_dark")] + [A.log(0.6).at(1.45, 0.06 + 0.3 * i, -0.5) for i in range(level)]))
    elif kind == "scavenger_hut":
        p += [box((1.1, 0, 0.15), (1.75, 0.38, 0.6), "rust"), box((1.15, 0.38, 0.2), (1.7, 0.45, 0.55), "rust_light"),
              box((1.15, 0, -0.7), (1.7, 0.5, -0.15), "concrete_dark")]
        if level >= 2:
            p.append(merge([box((-1.85, 0, -0.75), (-1.78, 1.8, -0.68), "rust"), box((-1.85, 1.75, -0.75), (-1.3, 1.82, -0.68), "rust"),
                            box((-1.4, 1.2, -0.73), (-1.36, 1.75, -0.7), "ink"), box((-1.5, 1.05, -0.8), (-1.25, 1.2, -0.62), "concrete")]))
        if level == 3:
            p.append(A.barrel(1.45, -0.4, 0.7, 0.22, color="rust"))
    else:
        p += [merge([box((x - 0.2, 0, z - 0.18), (x + 0.2, 0.3, z + 0.18), "wood_light"), A.octa((x, 0.36, z), 0.12, c)])
              for (x, z, c) in ((1.25, 0.45, "housing_red"), (1.65, 0.45, "leaf"), (1.45, 0.05, "rust_light"))]
        if level >= 2:
            p.append(merge([box((x - 0.03, 0, -0.8), (x + 0.03, 1.2, -0.74), "wood_dark") for x in (1.1, 1.8)] +
                           [box((1.07, y, -0.81), (1.83, y + 0.05, -0.35), "wood") for y in (0.4, 0.8)] +
                           [A.octa((1.25 + 0.22 * k, 0.9, -0.58), 0.08, ("leaf", "housing_red", "sage")[k % 3]) for k in range(4)]))
        if level == 3:
            p.append(A.barrel(-1.5, -0.5, 0.65, 0.22, color="wood"))
    p.append(A.ground_patch(0, 0.45, 0.9, "wood_light", 7, 130 + level, squash=0.45))
    body = merge(p)
    body.paint()
    return body, {"deposit": (0.45, 0, 0.7), "door": (-w * 0.4, 0, 0.55)}, ((-w, 0, -0.85), (w, 1.6, 0.2))


def depot(level):
    """Warehouse. Pallets under a tarp -> plank store with blue-grey roof -> big store with a roller door and loading bay."""
    p = []
    if level == 1:
        p += [A.two_sided(canopy(-1.85, 1.85, -0.85, 0.5, 1.6, 1.35, roof=("cream", "cream_dk"), strips=6))]
        for x in (-1.2, 0.0, 1.2):
            p += [box((x - 0.5, 0, -0.6), (x + 0.5, 0.12, 0.2), "wood_dark"), A.crate(x - 0.2, -0.25, 0.45, y=0.12),
                  A.crate(x + 0.25, -0.15, 0.4, y=0.12, color="wood")]
        door = (0.0, 0, 0.75)
    elif level == 2:
        p += [shed(-1.6, 1.6, -0.85, 0.35, 1.9, roof=STORE, door_x=-0.8, window_x=0.8, seed=140)]
        p += [A.crate(1.3, 0.65, 0.38), A.barrel(1.7, 0.62, 0.6, 0.2, color="storage_bluegrey")]
        door = (-0.8, 0, 0.7)
    else:
        p += [shed(-1.3, 1.3, -0.85, 0.35, 2.3, roof=STORE, window_x=0.85, lit=True, seed=141, ridge=3.0),
              box((-0.85, 0, 0.36), (0.35, 1.75, 0.44), "storage_bluegrey"),                       # roller door
              merge([box((-0.82, 0.1 + 0.2 * i, 0.43), (0.32, 0.12 + 0.2 * i, 0.46), "storage_bluegrey_dk") for i in range(8)]),
              box((-0.95, 1.75, 0.35), (0.45, 1.9, 0.47), "storage_bluegrey_dk"),
              A.lean_to(1.3, 1.88, -0.8, 0.5, 1.75, 1.5, 3, colors=STORE),                             # loading bay
              A.crate(1.6, -0.35, 0.4), A.crate(1.6, 0.1, 0.36, color="wood"), A.crate(1.6, -0.3, 0.3, y=0.4),
              A.barrel(-1.6, 0.0, 0.7, 0.22, color="storage_bluegrey"), A.barrel(-1.6, -0.5, 0.7, 0.22, color="rust")]
        door = (-0.25, 0, 0.7)
    p.append(A.ground_patch(0, 0.5, 1.2, "concrete_light", 8, 150 + level, squash=0.35))
    body = merge(p)
    body.paint()
    return body, {"deposit": (0.0 if level != 3 else -0.25, 0, 0.75), "door": door}, ((-1.6, 0, -0.85), (1.6, 1.5, 0.35))


SHADOW = {"farm": [(1.3, -2.7, 2.75, -1.4)]}


SIZES = {"kiln": (4, 4), "smelter": (4, 4), "workshop": (4, 4), "herb_garden": (4, 4), "ammo_bench": (2, 2), "well": (2, 2),
         "farm": (6, 6), "woodcutter_lodge": (4, 2), "scavenger_hut": (4, 2), "forager_hut": (4, 2), "depot": (4, 2)}
MAKERS = {"kiln": kiln, "smelter": smelter, "workshop": workshop, "herb_garden": herb_garden, "ammo_bench": ammo_bench,
          "well": well, "farm": farm, "depot": depot,
          "woodcutter_lodge": lambda l: hut("woodcutter_lodge", l), "scavenger_hut": lambda l: hut("scavenger_hut", l),
          "forager_hut": lambda l: hut("forager_hut", l)}


def build(root, only=None):
    out = os.path.join(root, "assets/models/buildings")
    atlas = os.path.join(root, "assets/materials/palette_atlas.png")
    stats, sources = {}, set()
    for kind, make in MAKERS.items():
        if only and kind not in only:
            continue
        w, d = SIZES[kind]
        for level in (1, 2, 3):
            body, markers, col = make(level)
            markers = {k: v for k, v in markers.items() if v is not None}
            bmin, bmax = body.bounds
            # keep every model inside its plot (0.1 m margin): scale down slightly if a prop pokes out
            lim = np.array([w / 2 - 0.1, d / 2 - 0.1])
            ext = np.array([max(-bmin[0], bmax[0]), max(-bmin[2], bmax[2])])
            if (ext > lim).any():
                f = float(np.min(lim / ext))
                body.tris *= np.array([f, 1.0, f])
                markers = {k: (v[0] * f, v[1], v[2] * f) for k, v in markers.items()}
                col = ((col[0][0] * f, col[0][1], col[0][2] * f), (col[1][0] * f, col[1][1], col[1][2] * f))
            sources |= body.sources
            bmin, bmax = body.bounds
            em = np.asarray(body.emissive, bool)
            if em.any() and "light" not in markers:       # night-light anchor at the glowing part, a little in front
                c = body.tris[em].reshape(-1, 3).mean(0)
                markers["light"] = (float(c[0]), float(c[1]), float(min(c[2] + 0.25, d / 2 - 0.15)))
            name = f"{kind}_l{level}"
            stats[name] = A.finish(f"{out}/{name}.glb", name, body, markers, col, atlas,
                                   SHADOW.get(kind, [(bmin[0] * 0.9, bmin[2] * 0.9, bmax[0] * 0.9, bmax[2] * 0.9)]), ao_dist=1.0)
        frame = A.site_frame(w, d, seed=hash(kind) % 1000)
        fname = f"{kind}_site_frame"
        stats[fname] = A.finish(f"{out}/{fname}.glb", fname, frame, {"input": (0.0, 0, d / 2 - 0.2)},
                                ((-w / 2 + 0.3, 0, -d / 2 + 0.3), (w / 2 - 0.3, 1.0, d / 2 - 0.3)), atlas)
    return stats, sorted(sources)


if __name__ == "__main__":
    s, src = build(sys.argv[1] if len(sys.argv) > 1 else ".", sys.argv[2:] or None)
    for k, v in s.items():
        print(f"{k:28s} {v}")
    print("\n".join(src))
