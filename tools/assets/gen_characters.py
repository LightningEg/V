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
    "shambler": {"*": {"top": "concrete_dark", "pants": "wood_dark", "leather": "concrete", "accent": "blight_purple",
                       "skin": "concrete_light", "grey": "concrete_dark", "light": "concrete_light",
                       "dark": "blight_purple"},
                 "leg": {"grey": "wood_dark", "light": "concrete"}},
}
HAIR = {"head_01": "wood_dark"}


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
        if n == "concrete_light" and (wave[i] > 0.6 or rng.random() < 0.12):
            p["names"][i] = "blight_glow"
    return p


def blot(p, seed=9):
    """Blight stains on clothing: purple (non-emissive) blotches so the infected read purple at phone size."""
    rng = np.random.default_rng(seed)
    c = p["tris"].mean(1)
    wave = np.sin(c[:, 0] * 13 + c[:, 1] * 9) * np.sin(c[:, 2] * 15 - c[:, 1] * 7)
    for i, n in enumerate(p["names"]):
        if n in ("concrete_dark", "concrete", "wood_dark") and (wave[i] > 0.55 or rng.random() < 0.05):
            p["names"][i] = "blight_purple"
    return p


def bake_body(parts, g):
    """Baked AO in the rest pose (creases, under the chin/belt, between the legs), ~20 cm reach."""
    allt = np.concatenate([p["tris"] for _, p in parts])
    occ = ao.occlusion(allt, n_rays=24, max_dist=0.2 / g)
    k = 0
    for _, p in parts:
        o = ao.smooth_flat_groups(p["tris"], p["names"], occ[k:k + len(p["tris"])])
        k += len(p["tris"])
        p["names"] = ao.shade_names(p["names"], o, t1=0.45, t2=0.72)
        p["emissive"] = np.array([x in ("blight_glow", "lamp_yellow") for x in p["names"]])


def torn(p, seed=5):
    """Torn clothes: punch skin-coloured holes into the shirt and ragged hems."""
    rng = np.random.default_rng(seed)
    c = p["tris"].mean(1)
    lo = np.percentile(c[:, 1], 18)
    for i, n in enumerate(p["names"]):
        if n in ("concrete_dark", "wood_dark", "concrete") and (rng.random() < 0.14 or (c[i, 1] < lo and rng.random() < 0.35)):
            p["names"][i] = "concrete_light"
    return p


def hunch(p, pivot, deg=24.0):
    """Lean the head/shoulders forward-down around the neck (bind-pose sculpt; animations stay shared)."""
    R = quat_to_mat(quat_axis_angle((1, 0, 0), deg))
    T = p["tris"]
    w = np.clip((T[..., 1] - (pivot[1] - 0.15)) / 0.35, 0, 1)[..., None]
    rot = (T - pivot) @ R.T + pivot
    p["tris"] = T * (1 - w) + rot * w
    return p


def body_parts(src, M, prefix, outfit_key, head_name, hair=None, extra=None):
    k = outfit_key
    parts = [
        ("head", build_part(src, f"{prefix}_{head_name}", M, BUDGET["head"], colour_fn(k, "head", True, hair))),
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

    for key in outs:
        bake_body(outs[key], g)
    kw = dict(global_scale=g, atlas=atlas)
    write_character(f"{base}/base/outpost_rig.glb", "outpost_rig", skel, [], slim_src, BASE_ANIMS,
                    hips_ratio=ratio, **kw)
    write_character(f"{base}/parts/head_01.glb", "head_01", skel, [("head_01", outs["survivor_a"][0][1])],
                    slim_src, **kw)
    for key in ("survivor_a", "survivor_b"):
        ps = outs[key]
        write_character(f"{base}/parts/outfit_{key}_slim.glb", f"outfit_{key}_slim", skel,
                        [(f"outfit_{key}_{n}", p) for n, p in ps[1:]], slim_src, **kw)
    write_character(f"{base}/parts/infected_shambler.glb", "infected_shambler", skel,
                    [(f"infected_shambler_{n}", p) for n, p in outs["shambler"]], broad_src, **kw)
    for key, src in (("survivor_a", slim_src), ("survivor_b", slim_src), ("shambler", broad_src)):
        write_character(f"{base}/presets/{key}.glb", key, skel, [(f"{key}_{n}", p) for n, p in outs[key]], src,
                        BASE_ANIMS, hips_ratio=ratio, shadow=shadow_disc(0.4 if key == "shambler" else 0.34), **kw)
        stats[key] = sum(len(p["tris"]) for _, p in outs[key])
    return stats


if __name__ == "__main__":
    print(build(sys.argv[1] if len(sys.argv) > 1 else "."))
