"""Sawmill L1/L2/L3 + construction frame (2x2 cells = 4 m x 4 m, production -> rust roof).

Kit-bashed from KayKit CC0 parts (recoloured to the Outpost palette) - see logs/04_ASSETS_PROVENANCE.md.
Run: OUTPOST_SOURCES=<dir with packs> python3 tools/assets/gen_sawmill.py <repo_root>
"""
import os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(__file__))
import kit
from kit import load, merge, box, export_static

ID = "sawmill"
HALF = 1.9  # 2x2 cells minus 0.1 m margin


def bench(width=1.9):
    """Trestle workbench (a stretched KayKit pallet) + the lumbermill's circular saw as a SEPARATE part,
    so the game can spin `saw_blade` around its local Z axis while the station runs."""
    top = load("hex", "pallet").ground().fit((width, 0.85, 0.8)).paint({"wood_light": "wood", "rust_light": "wood_light",
                                                                        "rust": "wood"})
    saw = load("hex", "building_lumbermill_red", nodes=["building_lumbermill_saw_red"]).ground()
    saw.rot((0, 1, 0), 90).fit((None, 0.8, None)).ground().at(0.15, 0.85 - 0.36, 0)
    saw.paint({"concrete": "concrete_light", "concrete_dark": "concrete"})
    return top, saw


def log(length=0.95, dia=0.36):
    return load("hex", "tree_single_B_cut").ground().fit((dia, length, dia)).rot((1, 0, 0), 90).ground() \
        .paint({"rust": "wood", "rust_light": "wood_light"})


def log_pile(x, z, n_bottom=3, n_top=2):
    logs = [log().at(x + (i - (n_bottom - 1) / 2) * 0.32, 0, z) for i in range(n_bottom)]
    logs += [log(0.85).at(x + (i - (n_top - 1) / 2) * 0.32, 0.29, z) for i in range(n_top)]
    return merge(logs)


def planks(x, z, h=0.45):
    return load("hex", "resource_lumber").ground().rot((0, 1, 0), 90).fit((0.7, h, 1.1)).at(x, 0, z) \
        .paint({"rust": "wood_light", "wood": "wood_light", "wood_dark": "wood", "rust_light": "wood_light"})


def lean_to(x0, x1, zb, zf, hb, hf, strips, colors=("rust", "rust_light"), posts=True):
    """Corrugated lean-to roof (alternating raised strips read as corrugation) on four timber posts."""
    parts = []
    w = (x1 - x0) / strips
    for i in range(strips):
        xa, xb = x0 + i * w, x0 + (i + 1) * w
        lift = 0.035 if i % 2 else 0.0
        b = box((xa, 0, zb), (xb, 0.05, zf), colors[i % 2])
        z = b.tris[..., 2]
        b.tris[..., 1] += hb + (z - zb) / (zf - zb) * (hf - hb) + lift
        parts.append(b)
    if posts:
        for px in (x0 + 0.1, x1 - 0.1):
            for pz, ph in ((zf - 0.12, hf), (zb + 0.12, hb)):
                parts.append(box((px - 0.07, 0, pz - 0.07), (px + 0.07, ph, pz + 0.07), "wood_dark"))
    return merge(parts)


def engine_block(x, z, size=(0.75, 0.7, 0.55)):
    """Scrap engine: a KayKit dumpster reshaped as a rusty block, dark cylinder head, exhaust pipe.
    Returns (part, exhaust tip position) - the tip is the `fx_smoke` marker."""
    blk = load("city", "dumpster").ground().fit(size).at(x, 0, z).paint(force="rust")
    blk.paint_where(lambda c: c[:, 1] > size[1] * 0.8, "concrete")
    pipe_x = x + size[0] / 2 - 0.12
    pipe = merge([box((pipe_x - 0.05, size[1] - 0.05, z - 0.05), (pipe_x + 0.05, size[1] + 0.45, z + 0.05),
                      "concrete_dark"),
                  box((pipe_x - 0.08, size[1] + 0.45, z - 0.08), (pipe_x + 0.08, size[1] + 0.52, z + 0.08), "ink")])
    return merge([blk, pipe]), (pipe_x, size[1] + 0.55, z)


def ground_patch(cx, cz, r, colour, n=7, seed=0, y=0.006, squash=1.0):
    """Irregular flat patch (sawdust, trampled dirt): n triangles, no texture, sits just above the ground."""
    rng = np.random.default_rng(seed)
    ang = np.sort(rng.uniform(0, 2 * np.pi, n))
    rad = r * rng.uniform(0.6, 1.0, n)
    pts = np.stack([cx + np.cos(ang) * rad, np.full(n, y), cz + np.sin(ang) * rad * squash], -1)
    c = np.array([cx, y, cz])
    t = np.array([[c, pts[(i + 1) % n], pts[i]] for i in range(n)])
    return kit.Part(t, [colour] * n)


def chips(cx, cz, spread, n, colour, seed=1):
    """Scattered wood chips: tiny flat triangles."""
    rng = np.random.default_rng(seed)
    out = []
    for _ in range(n):
        p = np.array([cx + rng.normal(0, spread), 0.01, cz + rng.normal(0, spread * 0.6)])
        a = rng.uniform(0, np.pi)
        s = rng.uniform(0.05, 0.09)
        out.append([p, p + [np.cos(a) * s, 0, np.sin(a) * s], p + [np.cos(a + 2) * s * 0.6, 0, np.sin(a + 2) * s * 0.6]])
    return kit.Part(np.array(out), [colour] * n)


def octa(c, r, name):
    c = np.asarray(c, float)
    v = [c + d for d in ([r, 0, 0], [-r, 0, 0], [0, r * 1.3, 0], [0, -r * 1.3, 0], [0, 0, r], [0, 0, -r])]
    f = [(0, 2, 4), (4, 2, 1), (1, 2, 5), (5, 2, 0), (4, 3, 0), (1, 3, 4), (5, 3, 1), (0, 3, 5)]
    return kit.Part(np.array([[v[a], v[b], v[cc]] for a, b, cc in f]), [name] * 8)


def string_lights(x0, x1, z, y, n=6, sag=0.12):
    """Cozy string lights hanging under the roof's front edge: thin wire + emissive bulbs."""
    parts = [box((x0, y - 0.015, z - 0.015), (x1, y + 0.015, z + 0.015), "ink")]
    for i in range(n):
        t = (i + 0.5) / n
        px = x0 + (x1 - x0) * t
        py = y - sag * 4 * t * (1 - t) - 0.08
        parts.append(octa((px, py, z), 0.055, "lamp_yellow"))
    p = merge(parts)
    p.paint()  # refresh emissive flags
    return p


def bake_all(main, blade, dist=1.1):
    """AO for the building (the blade occludes it); the blade itself stays bright, unshaded metal so it reads."""
    kit.bake(main, max_dist=dist, context=blade.tris)


def build(root):
    out = os.path.join(root, "assets/models/buildings")
    atlas = os.path.join(root, "assets/materials/palette_atlas.png")
    stats = {}
    BZ = -0.75                                   # bench centre z: work area is the open front strip
    table, blade = bench()
    table.at(0, 0, BZ); blade.at(0, 0, BZ)
    bmin, bmax = table.bounds
    smin, smax = blade.bounds
    pivot = (smin + smax) / 2
    pivot[2] = BZ
    col = ((bmin[0], 0.0, bmin[2]), (bmax[0], 0.9, bmax[2]))
    spots = {"op_spot_1": (0.0, 0, 0.1), "op_spot_2": (-0.85, 0, 0.05), "op_spot_3": (0.85, 0, 0.05)}
    io = {"input": (-1.45, 0, 0.05), "output": (1.45, 0, 0.05)}
    fx_dust = (pivot[0] + 0.25, 0.95, BZ + 0.2)

    def floor_dressing(seed):
        return merge([ground_patch(0.2, BZ + 0.45, 0.6, "wood_light", 8, seed, squash=0.55),
                      ground_patch(0.35, BZ + 0.5, 0.25, "cream", 6, seed + 1, y=0.009, squash=0.6),
                      chips(-1.2, 0.15, 0.25, 7, "wood_light", seed + 2), chips(0.4, 0.2, 0.3, 5, "cream", seed + 3)])

    shadow_rects = [(bmin[0] - 0.05, bmin[2] - 0.05, bmax[0] + 0.05, bmax[2] + 0.08),
                    (-1.88, -1.18, -0.86, -0.5), (1.08, -1.38, 1.82, -0.22)]

    def blade_local():
        b2 = blade.copy()
        b2.tris = b2.tris - pivot
        return b2

    # L1: open-air saw bench; log pile in (left), plank stack out (right), sawdust under the blade
    l1 = merge([table, log_pile(-1.36, -0.85), planks(1.45, -0.8), floor_dressing(10)])
    bl = blade.copy(); bake_all(l1, bl)
    bl.tris -= pivot
    stats["l1"] = export_static(f"{out}/{ID}_l1.glb", f"{ID}_l1", l1,
                                markers={"op_spot_1": spots["op_spot_1"], **io, "fx_sawdust": fx_dust},
                                colonly=col, atlas=atlas, children=[("saw_blade", bl, pivot)],
                                shadow=kit.shadow_skirt(shadow_rects))

    # L2: powered saw - scrap engine block with exhaust behind the bench, corrugated lean-to, bigger stacks
    eng2, smoke2 = engine_block(0.55, -1.55)
    belt2 = box((0.12, 0.62, -1.32), (0.2, 0.7, -0.98), "ink")
    l2 = merge([table, log_pile(-1.36, -0.85), log(0.85).at(-1.36, 0.57, -0.85), planks(1.45, -0.8, 0.62),
                eng2, belt2, lean_to(-1.15, 1.15, -1.85, -0.25, 1.95, 2.3, 8), floor_dressing(20)])
    bl = blade.copy(); bake_all(l2, bl)
    bl.tris -= pivot
    stats["l2"] = export_static(f"{out}/{ID}_l2.glb", f"{ID}_l2", l2,
                                markers={k: spots[k] for k in ("op_spot_1", "op_spot_2")} | io |
                                {"fx_sawdust": fx_dust, "fx_smoke": smoke2},
                                colonly=col, atlas=atlas, children=[("saw_blade", bl, pivot)],
                                shadow=kit.shadow_skirt(shadow_rects + [(0.12, -1.88, 0.98, -1.22)]))

    # L3: covered sawmill - full-width patched roof, plank back wall, big engine + belt, sawdust bin,
    # string lights under the roof edge (emissive; `light` marker at their centre)
    wall = merge([box((-1.8, 0.1 + i * 0.36, -1.86), (1.8, 0.4 + i * 0.36, -1.74 + (i % 2) * 0.03),
                      ("wood", "wood_light")[i % 2]) for i in range(4)])
    eng3, smoke3 = engine_block(0.35, -1.42, (0.95, 1.05, 0.6))
    belt3 = box((0.12, 0.84, -1.12), (0.2, 1.0, -0.8), "ink")
    bin_ = load("hex", "crate_long_empty").ground().fit((0.8, 0.35, 0.4)).at(-0.5, 0, 0.75) \
        .paint({"rust": "wood", "rust_light": "wood_light"})
    dust = box((-0.82, 0.18, 0.62), (-0.18, 0.3, 0.88), "cream")
    roof = lean_to(-1.88, 1.88, -1.88, 0.0, 2.1, 2.7, 12)
    patches = merge([box((-1.2, 0, -1.2), (-0.62, 0.02, -0.7), "concrete_light"),
                     box((0.7, 0, -0.65), (1.15, 0.02, -0.3), "cream")])
    for p in patches.tris:  # lay patches on the roof slope
        p[:, 1] += 2.1 + (p[:, 2] + 1.88) / 1.88 * 0.6 + 0.09
    lights = string_lights(-1.7, 1.7, -0.02, 2.6)
    l3 = merge([table, log_pile(-1.36, -0.85), log(0.85).at(-1.36, 0.57, -0.85), planks(1.45, -0.8, 0.62),
                eng3, belt3, wall, roof, patches, bin_, dust, lights, floor_dressing(30)])
    bl = blade.copy(); bake_all(l3, bl, dist=1.3)
    bl.tris -= pivot
    lpos = lights.tris[lights.emissive].reshape(-1, 3).mean(0)
    stats["l3"] = export_static(f"{out}/{ID}_l3.glb", f"{ID}_l3", l3,
                                markers=dict(spots) | io | {"light": tuple(np.round(lpos, 3)), "fx_sawdust": fx_dust,
                                                            "fx_smoke": smoke3},
                                colonly=col, atlas=atlas, children=[("saw_blade", bl, pivot)],
                                shadow=kit.shadow_skirt(shadow_rects + [(-0.15, -1.8, 0.85, -1.08),
                                                                        (-0.92, 0.52, -0.08, 0.98)]))

    # construction frame: KayKit construction stage re-dressed as a scrap build site - concrete blocks, timber frame,
    # scaffold poles + plank walkway, a rust scrap sheet and a cream tarp over delivered materials
    site = load("hex", "building_stage_B").ground().fit((3.3, None, None))
    smn, smx = site.bounds
    if smx[2] - smn[2] > 2 * HALF - 0.1:
        site.fit((None, None, 2 * HALF - 0.1))
    site.paint({"rust": "wood", "rust_light": "wood_light", "wood_light": "wood_light",
                "concrete_light": "concrete_light", "concrete_dark": "concrete_dark"})
    site.at(0, 0, -0.35)
    smn, smx = site.bounds
    if smn[2] < -HALF + 0.02:
        site.at(0, 0, -HALF + 0.02 - smn[2])
    ladder = load("hex", "ladder").ground().fit((0.5, 2.2, None)).rot((1, 0, 0), -15).ground().at(-1.45, 0, 1.2) \
        .paint({"rust": "wood_light", "wood": "wood_light"})
    scaff = merge([box((x - 0.05, 0, z - 0.05), (x + 0.05, 2.3, z + 0.05), "concrete")
                   for x in (1.15, 1.8) for z in (-1.75, -0.6)] +
                  [box((1.08, 1.2, -1.82), (1.87, 1.26, -0.53), "wood_light"),
                   box((1.1, 2.1, -1.79), (1.85, 2.14, -1.71), "rust")])
    sheet = box((-0.45, 0, -0.03), (0.45, 0.6, 0.03), "rust").rot((1, 0, 0), -20).at(0.55, 0.0, 1.62)
    tx, tz = -0.55, 1.35   # cream tarp pulled over a stack of delivered material
    tarp = kit.Part(np.array([[[tx - 0.5, 0.02, tz + 0.4], [tx + 0.5, 0.02, tz + 0.4], [tx, 0.55, tz]],
                              [[tx - 0.5, 0.02, tz + 0.4], [tx, 0.55, tz], [tx - 0.45, 0.02, tz - 0.4]],
                              [[tx + 0.5, 0.02, tz + 0.4], [tx + 0.45, 0.02, tz - 0.4], [tx, 0.55, tz]],
                              [[tx - 0.45, 0.02, tz - 0.4], [tx, 0.55, tz], [tx + 0.45, 0.02, tz - 0.4]]]),
                    ["cream"] * 4)
    frame = merge([site, log().at(1.35, 0, 1.3), ladder.at(-0.05, 0, 0.0), scaff, sheet, tarp,
                   ground_patch(0.1, 1.0, 1.0, "wood_light", 9, 5, squash=0.7)])
    kit.bake(frame, max_dist=1.2)
    fmin, fmax = frame.bounds
    stats["site_frame"] = export_static(f"{out}/{ID}_site_frame.glb", f"{ID}_site_frame", frame,
                                        markers={"input": (0.0, 0, 1.6), "fx_dust": (0.0, 0.3, 0.6)},
                                        colonly=((fmin[0] * 0.75, 0, fmin[2] * 0.75), (fmax[0] * 0.75, 1.2, fmax[2] * 0.75)),
                                        atlas=atlas)
    srcs = sorted(set().union(l1.sources, l2.sources, l3.sources, frame.sources, blade.sources))
    return stats, srcs


if __name__ == "__main__":
    s, src = build(sys.argv[1] if len(sys.argv) > 1 else ".")
    print(s)
    print("\n".join(src))
