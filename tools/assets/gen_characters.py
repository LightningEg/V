"""Batch 0 characters: survivor (slim body, 2 outfits) and Shambler (broad body), on the shared Outpost rig.

Source: KayKit Character Pack: Adventurers 1.0 (CC0) - Rogue (slim) and Barbarian (broad) bodies + animations.
Run: OUTPOST_SOURCES=<dir> python3 tools/assets/gen_characters.py <repo_root>
"""
import os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(__file__))
import kit
from rig import CharacterSource, retarget, deform_matrices, build_part, write_character, ANIM_MAP, DEFORM, shadow_disc
import ao
from gltf_io import quat_to_mat, quat_axis_angle

CH = os.path.join(kit.SRC, kit.PACKS["adv"], "addons/kaykit_character_pack_adventures/Characters/gltf")
BUDGET = {"head": 560, "body": 560, "arm": 200, "leg": 200}            # = 1,920 tris per character
BASE_ANIMS = ANIM_MAP                                                   # all mapped clips ship on the rig

# semantic class -> palette swatch, per body part ("*" = any part). KayKit's Rogue: tan = boots/pads,
# dark leather = trousers/gloves/belt/hair.
OUTFITS = {
    "survivor_a": {"*": {"top": "sage", "pants": "wood", "leather": "wood_dark", "accent": "rust",
                         "skin": "skin_light", "grey": "concrete", "light": "cream", "dark": "ink"},
                   "leg": {"leather": "storage_bluegrey", "pants": "wood_dark"},
                   "arm": {"pants": "cream"}},
    "survivor_b": {"*": {"top": "rust", "pants": "wood", "leather": "wood_dark", "accent": "storage_bluegrey",
                         "skin": "skin_light", "grey": "concrete", "light": "cream", "dark": "ink"},
                   "leg": {"leather": "sage", "pants": "wood_dark"},
                   "arm": {"pants": "storage_bluegrey"}},
    # Hero tier 1 (Scavenger, ASSET_BRIEF §4.1): patched blue-grey jacket, dark trousers, lamp-yellow scarf
    # (scarf added as geometry). Distinct from every survivor outfit so the player finds the hero at a glance.
    "hero_scavenger": {"*": {"top": "storage_bluegrey", "pants": "wood", "leather": "wood_dark", "accent": "rust",
                             "skin": "skin_light", "grey": "concrete", "light": "cream", "dark": "ink"},
                       "leg": {"leather": "olive_dark", "pants": "wood_dark"},
                       "arm": {"pants": "cream"}},
    # Darker than v2: in-engine light + rim made the pale skin read white; purple now carries the read.
    "shambler": {"*": {"top": "concrete_dark", "pants": "wood_dark", "leather": "concrete_dark", "accent": "blight_purple",
                       "skin": "concrete", "grey": "concrete_dark", "light": "concrete",
                       "dark": "blight_purple"},
                 "leg": {"grey": "wood_dark", "light": "concrete"}},
}
HAIR = {"head_01": "wood_dark", "hero": "wood"}


def colour_fn(outfit_key, part, is_head=False, hair=None):
    o = dict(OUTFITS[outfit_key]["*"])
    o.update(OUTFITS[outfit_key].get(part, {}))

    def f(cls, rgb, c):
        if is_head and cls in ("leather", "pants", "accent") and hair:
            return hair
        return o.get(cls, "concrete")
    return f


def prepare(src_file, kind):
    src = CharacterSource(os.path.join(CH, src_file))
    skel, scale = retarget(src, kind)
    M = deform_matrices(src, skel, scale)
    return src, skel, scale, M


def finish(src, skel, part_sets, ref_set):
    """Ground the feet at y=0 (using the reference body) and return the global scale to 1.75 m + hips ratio.
    Every body shares the skeleton, so the same offset/scale is applied to all part sets."""
    allv = np.concatenate([p["tris"].reshape(-1, 3) for _, p in ref_set])
    miny, maxy = allv[:, 1].min(), allv[:, 1].max()
    hi = DEFORM.index("hips")
    skel.t[hi, 1] -= miny
    for ps in part_sets:
        for _, p in ps:
            p["tris"][..., 1] -= miny
    return 1.75 / (maxy - miny), skel.t[hi, 1] / src.skel.t[hi, 1]


def veins(p, seed=3):
    """Paint glowing Blight veins over the skin: thin bands from a deterministic wave pattern + random flecks."""
    rng = np.random.default_rng(seed)
    c = p["tris"].mean(1)
    wave = np.sin(c[:, 1] * 23 + np.sin(c[:, 0] * 17) * 2.2) + np.sin(c[:, 2] * 19 + c[:, 0] * 11)
    for i, n in enumerate(p["names"]):
        if n in ("concrete_light", "concrete") and (wave[i] > 0.6 or rng.random() < 0.12):
            p["names"][i] = "blight_glow"
    return p


def blot(p, seed=9):
    """Blight stains on clothing: purple (non-emissive) blotches so the infected read purple at phone size."""
    rng = np.random.default_rng(seed)
    c = p["tris"].mean(1)
    wave = np.sin(c[:, 0] * 13 + c[:, 1] * 9) * np.sin(c[:, 2] * 15 - c[:, 1] * 7)
    for i, n in enumerate(p["names"]):
        if n in ("concrete_dark", "wood_dark") and (wave[i] > 0.4 or rng.random() < 0.06):
            p["names"][i] = "blight_purple"
    return p


def patches(p, seed=11):
    """Patched jacket: a few cream/rust squares sewn onto the top (deterministic)."""
    rng = np.random.default_rng(seed)
    for i, n in enumerate(p["names"]):
        if n == "storage_bluegrey" and rng.random() < 0.07:
            p["names"][i] = "cream" if rng.random() < 0.6 else "rust"
    return p


def scarf(skel, head_part, g, seg=6):
    """Lamp-yellow scarf (the hero's signature, ASSET_BRIEF §4.1): a low ring round the neck plus two tails
    down the back, skinned to the chest. ~60 tris. Uses the palette swatch but the NON-emissive material."""
    W = skel.world()
    neck = W[DEFORM.index("head")][:3, 3]
    chest = DEFORM.index("chest")
    v = head_part["tris"].reshape(-1, 3)
    near = v[np.abs(v[:, 1] - neck[1]) < 0.06 / g]
    r = float(np.median(np.linalg.norm((near - neck)[:, [0, 2]], axis=1))) if len(near) else 0.06 / g
    ro, ri, y0, y1 = r * 1.35, r * 0.9, neck[1] - 0.07 / g, neck[1] + 0.015 / g
    a = np.linspace(0, 2 * np.pi, seg + 1)
    P = lambda rad, ang, y: neck + np.array([np.cos(ang) * rad, y - neck[1], np.sin(ang) * rad])
    tris = []
    for i in range(seg):
        o0b, o1b, o0t, o1t = P(ro, a[i], y0), P(ro, a[i + 1], y0), P(ro, a[i], y1), P(ro, a[i + 1], y1)
        i0t, i1t, i0b, i1b = P(ri, a[i], y1), P(ri, a[i + 1], y1), P(ri, a[i], y0), P(ri, a[i + 1], y0)
        tris += [[o0b, o1t, o1b], [o0b, o0t, o1t], [o0t, i1t, o1t], [o0t, i0t, i1t], [o0b, o1b, i1b], [o0b, i1b, i0b]]
    for dx, length in ((-0.025 / g, 0.26 / g), (0.035 / g, 0.2 / g)):
        z = neck[2] - ro - 0.005 / g
        x0, x1 = neck[0] + dx - 0.03 / g, neck[0] + dx + 0.03 / g
        b = np.array([[x0, y0 - length, z - 0.012 / g], [x1, y0 - length, z - 0.012 / g], [x1, y0 + 0.02 / g, z - 0.012 / g],
                      [x0, y0 + 0.02 / g, z - 0.012 / g], [x0, y0 - length, z], [x1, y0 - length, z],
                      [x1, y0 + 0.02 / g, z], [x0, y0 + 0.02 / g, z]])
        f = [(0, 2, 1), (0, 3, 2), (4, 5, 6), (4, 6, 7), (0, 1, 5), (0, 5, 4), (3, 7, 6), (3, 6, 2), (0, 4, 7),
             (0, 7, 3), (1, 2, 6), (1, 6, 5)]
        tris += [[b[x], b[y], b[z_]] for x, y, z_ in f]
    T = np.array(tris)
    n = len(T)
    joints = np.zeros((n, 3, 4), np.int64)
    joints[..., 0] = chest
    weights = np.zeros((n, 3, 4))
    weights[..., 0] = 1.0
    names = ["lamp_yellow"] * n
    # the tails' lower ends a shade darker so the scarf reads as cloth, not a light
    for k in range(seg * 6, n):
        if T[k].mean(0)[1] < y0 - 0.1 / g:
            names[k] = "wood_light_lt"
    return {"tris": T, "names": names, "joints": joints, "weights": weights, "emissive": np.zeros(n, bool)}


def bake_body(parts, g):
    """Baked AO in the rest pose (creases, under the chin/belt, between the legs), ~20 cm reach."""
    allt = np.concatenate([p["tris"] for _, p in parts])
    occ = ao.occlusion(allt, n_rays=24, max_dist=0.2 / g)
    k = 0
    for _, p in parts:
        o = ao.smooth_flat_groups(p["tris"], p["names"], occ[k:k + len(p["tris"])])
        k += len(p["tris"])
        p["names"] = ao.shade_names(p["names"], o, t1=0.45, t2=0.72)
        p["emissive"] = np.array([x == "blight_glow" or (x == "lamp_yellow" and not p.get("cloth")) for x in p["names"]])


def torn(p, seed=5):
    """Torn clothes: punch skin-coloured holes into the shirt and ragged hems."""
    rng = np.random.default_rng(seed)
    c = p["tris"].mean(1)
    lo = np.percentile(c[:, 1], 18)
    for i, n in enumerate(p["names"]):
        if n in ("concrete_dark", "wood_dark", "concrete") and (rng.random() < 0.14 or (c[i, 1] < lo and rng.random() < 0.35)):
            p["names"][i] = "concrete"
    return p


def hunch(p, pivot, deg=24.0):
    """Lean the head/shoulders forward-down around the neck (bind-pose sculpt; animations stay shared)."""
    R = quat_to_mat(quat_axis_angle((1, 0, 0), deg))
    T = p["tris"]
    w = np.clip((T[..., 1] - (pivot[1] - 0.15)) / 0.35, 0, 1)[..., None]
    rot = (T - pivot) @ R.T + pivot
    p["tris"] = T * (1 - w) + rot * w
    return p


def body_parts(src, M, prefix, outfit_key, head_name, hair=None, extra=None, head_budget=None):
    k = outfit_key
    parts = [
        ("head", build_part(src, f"{prefix}_{head_name}", M, head_budget or BUDGET["head"],
                            colour_fn(k, "head", True, hair))),
        ("body", build_part(src, f"{prefix}_Body", M, BUDGET["body"], colour_fn(k, "body"))),
        ("arm_l", build_part(src, f"{prefix}_ArmLeft", M, BUDGET["arm"], colour_fn(k, "arm"))),
        ("arm_r", build_part(src, f"{prefix}_ArmRight", M, BUDGET["arm"], colour_fn(k, "arm"))),
        ("leg_l", build_part(src, f"{prefix}_LegLeft", M, BUDGET["leg"], colour_fn(k, "leg"))),
        ("leg_r", build_part(src, f"{prefix}_LegRight", M, BUDGET["leg"], colour_fn(k, "leg"))),
    ]
    if extra:
        extra(parts)
    for _, p in parts:
        p["emissive"] = np.array([n in ("blight_glow", "lamp_yellow") for n in p["names"]])
    return parts


def build(root):
    atlas = os.path.join(root, "assets/materials/palette_atlas.png")
    base = os.path.join(root, "assets/models/characters")
    stats = {}
    slim_src, skel, slim_scale, M_slim = prepare("Rogue.glb", "slim")
    broad_src, _, broad_scale, _ = prepare("Barbarian.glb", "broad")
    M_broad = deform_matrices(broad_src, skel, broad_scale)          # broad mesh onto the SAME skeleton

    outs = {k: body_parts(slim_src, M_slim, "Rogue", k, "Head", hair=HAIR["head_01"])
            for k in ("survivor_a", "survivor_b")}
    outs["hero_scavenger"] = body_parts(slim_src, M_slim, "Rogue", "hero_scavenger", "Head", hair=HAIR["hero"],
                                        head_budget=BUDGET["head"] - 40)
    patches(dict(outs["hero_scavenger"])["body"])

    def infect(parts):
        for n, p in parts:
            if n in ("body", "leg_l", "leg_r", "arm_l", "arm_r"):
                torn(p)
            veins(p)
            blot(p)
            if n == "head":   # purple eyes glow
                p["names"] = ["blight_glow" if x == "blight_purple" else x for x in p["names"]]
    outs["shambler"] = body_parts(broad_src, M_broad, "Barbarian", "shambler", "Head", extra=infect)
    g, ratio = finish(slim_src, skel, list(outs.values()), outs["survivor_a"])
    neck = skel.world()[DEFORM.index("head")][:3, 3]
    for n, p in outs["shambler"]:
        if n in ("head", "body"):
            hunch(p, neck, 26 if n == "head" else 12)
        p["emissive"] = np.array([x in ("blight_glow", "lamp_yellow") for x in p["names"]])

    sc = scarf(skel, outs["hero_scavenger"][0][1], g)
    sc["cloth"] = True
    outs["hero_scavenger"].append(("scarf", sc))
    for key in outs:
        bake_body(outs[key], g)
    kw = dict(global_scale=g, atlas=atlas)
    write_character(f"{base}/base/outpost_rig.glb", "outpost_rig", skel, [], slim_src, BASE_ANIMS,
                    hips_ratio=ratio, **kw)
    write_character(f"{base}/parts/head_01.glb", "head_01", skel, [("head_01", outs["survivor_a"][0][1])],
                    slim_src, **kw)
    for key in ("survivor_a", "survivor_b", "hero_scavenger"):
        ps = outs[key]
        write_character(f"{base}/parts/outfit_{key}_slim.glb", f"outfit_{key}_slim", skel,
                        [(f"outfit_{key}_{n}", p) for n, p in ps[1:]], slim_src, **kw)
    write_character(f"{base}/parts/infected_shambler.glb", "infected_shambler", skel,
                    [(f"infected_shambler_{n}", p) for n, p in outs["shambler"]], broad_src, **kw)
    for key, src in (("survivor_a", slim_src), ("survivor_b", slim_src), ("hero_scavenger", slim_src),
                     ("shambler", broad_src)):
        write_character(f"{base}/presets/{key}.glb", key, skel, [(f"{key}_{n}", p) for n, p in outs[key]], src,
                        BASE_ANIMS, hips_ratio=ratio, shadow=shadow_disc(0.4 if key == "shambler" else 0.34), **kw)
        stats[key] = sum(len(p["tris"]) for _, p in outs[key])
    return stats


if __name__ == "__main__":
    print(build(sys.argv[1] if len(sys.argv) > 1 else "."))
