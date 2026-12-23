#!/usr/bin/env python3
"""ART SAMPLE: draws rounded, smooth people on the rig the game already has.

Every figure is a handful of parts (skin, hair, jacket, trousers, boots ...). A part is a soft union of balls, capsules
and rounded blocks, turned into a mesh by surface nets, with exact smooth normals, colours and a baked soft shade in
the corners. The skeleton and all 21 clips are taken unchanged from assets/models/characters/source, so
scripts/view/actor_model.gd can play the result as it is. One mesh and one material a figure.

    python3 tools/assets/make_people.py            (needs numpy; writes assets/models/characters/presets/*.glb)
"""
import json
import os
import struct

import numpy as np

from soft_shapes import OUT, ROOT, Glb, V, ball, below, block, both, cut, ease, join, limb, mesh_of, paint, ring

RIG = os.path.join(ROOT, "assets/models/characters/source/%s.glb")


# --- what hangs on which bone ---------------------------------------------------------------------------------------
def weights(p, how):
    """Rows of {bone: weight} as an (n, bones) table. `how`: head, body, legs, or one bone."""
    names = BONES
    w = np.zeros((len(p), len(names)))
    ix = {b: i for i, b in enumerate(names)}
    if how in ix:
        w[:, ix[how]] = 1
        return w
    x, y, z = p[:, 0], p[:, 1], p[:, 2]
    ax = np.abs(x)
    side = np.where(x > 0, 0, 1)

    def put(bone, a):
        for s, e in enumerate((".l", ".r")):
            w[:, ix[bone + e]] += np.where(side == s, a, 0)
    if how == "head":
        t = ease(1.38, 1.50, y)
        w[:, ix["head"]], w[:, ix["chest"]] = t, 1 - t
        return w
    if how == "body":
        arm = ease(0.12, 0.27, ax) * ease(1.02, 1.16, y)
        low = ease(0.34, 0.56, ax) if False else ease(0.38, 0.52, ax)
        wr = ease(0.71, 0.79, ax)
        put("upperarm", arm * (1 - low))
        put("lowerarm", arm * low * (1 - wr))
        put("wrist", arm * wr)
        rest = 1 - arm
        up, mid = ease(1.0, 1.22, y), ease(0.70, 0.90, y)
        # The hem follows the legs a little, or the knees come through it.
        leg = 0.45 * (1 - ease(0.60, 0.80, y)) * ease(0.02, 0.10, ax)
        put("upperleg", rest * (1 - mid) * leg)
        w[:, ix["hips"]] += rest * (1 - mid) * (1 - leg)
        w[:, ix["spine"]] += rest * mid * (1 - up)
        w[:, ix["chest"]] += rest * up
        return w
    if how == "legs":
        leg = (1 - ease(0.66, 0.84, y)) * ease(0.0, 0.07, ax)
        low = 1 - ease(0.30, 0.42, y)
        foot = 1 - ease(0.10, 0.18, y)
        toe = ease(0.03, 0.10, z) * foot
        put("upperleg", leg * (1 - low))
        put("lowerleg", leg * low * (1 - foot))
        put("foot", leg * low * foot * (1 - toe))
        put("toes", leg * low * foot * toe)
        w[:, ix["hips"]] += 1 - leg
        return w
    if how == "hand":
        put("hand", np.ones(len(p)))
        return w
    raise KeyError(how)


BONES = []


# --- the figures ----------------------------------------------------------------------------------------------------
# A part: [shape, lower corner, upper corner, net width, colour, bones]
HEAD = V(0, 1.665, 0.015)


def head_parts(tone, eye="#2b2420", brow="#5a3a26", r=(0.235, 0.235, 0.225), nose=0.034, cheeks=True):
    c = HEAD
    out = [[join(0.04, ball(c, r), limb((0, 1.36, 0), (0, 1.5, 0.0), 0.085, 0.09), both(ball((r[0] - 0.005, c[1] - 0.03, -0.01), (0.036, 0.055, 0.045)))),
            (-0.29, 1.34, -0.26), (0.29, 1.92, 0.28), 0.042, paint(tone), "head"]]
    if nose:
        out.append([ball((0, c[1] - 0.04, c[2] + r[2] + 0.004), (nose, nose * 0.95, nose)), (-0.06, 1.55, 0.18), (0.06, 1.7, 0.31), 0.023, paint(tone) * V(0.96, 0.86, 0.84, 1), "head"])
    out.append([both(ball((0.088, c[1] + 0.012, c[2] + r[2] * 0.935), (0.026, 0.040, 0.020))), (-0.13, 1.6, 0.17), (0.13, 1.74, 0.28), 0.019, paint(eye), "head"])
    if brow:
        out.append([both(limb((0.058, c[1] + 0.088, c[2] + r[2] * 0.93), (0.122, c[1] + 0.078, c[2] + r[2] * 0.86), 0.014, 0.012)), (-0.15, 1.7, 0.16), (0.15, 1.79, 0.28), 0.021, paint(brow), "head"])
    return out


def hair(kind, color):
    c = HEAD
    cap = ball(c + V(0, 0.022, -0.022), (0.262, 0.255, 0.252))
    if kind == "short":
        f = join(0.05, cut(0.03, cap, below(1.70, 0.42, 0.0)), ball((0.07, 1.865, 0.15), (0.12, 0.065, 0.09)), ball((-0.09, 1.875, 0.12), (0.11, 0.06, 0.09)), ball((0.03, 1.935, 0.0), (0.12, 0.05, 0.1)))
        return [f, (-0.3, 1.5, -0.31), (0.3, 2.0, 0.27), 0.040, paint(color), "head"]
    if kind == "bun":
        f = join(0.04, cut(0.03, cap, below(1.69, 0.55, 0.0)), ball((0, 1.965, -0.10), (0.095, 0.085, 0.095)), ball((0.09, 1.85, 0.15), (0.13, 0.055, 0.085)))
        return [f, (-0.3, 1.45, -0.31), (0.3, 2.08, 0.27), 0.040, paint(color), "head"]
    if kind == "back":  # under a hat
        return [cut(0.03, cap, below(1.66, 0.75, 0.0)), (-0.3, 1.45, -0.31), (0.3, 1.95, 0.27), 0.046, paint(color), "head"]
    raise KeyError(kind)


def clothes(coat, trousers, boots, glove, cuff=None, belt=None, wide=1.0, hem=0.60):
    out = [[join(0.09,
                 limb((0, 1.24, -0.005), (0, 0.80, 0), 0.185 * wide, 0.215 * wide, 0.80),
                 limb((0, 0.80, 0), (0, hem + 0.09, 0), 0.215 * wide, 0.225 * wide, 0.80),
                 both(join(0.04, limb((0.10, 1.29, 0), (0.44, 1.312, -0.014), 0.115 * wide, 0.092 * wide), limb((0.44, 1.312, -0.014), (0.73, 1.315, -0.002), 0.092 * wide, 0.080)))),
            (-0.84, hem - 0.14, -0.26), (0.84, 1.46, 0.26), 0.049, paint(coat), "body"],
           [both(join(0.05, limb((0.112, 0.66, 0), (0.121, 0.38, 0.012), 0.118, 0.096), limb((0.121, 0.38, 0.012), (0.121, 0.17, -0.02), 0.096, 0.086), limb((0.02, 0.72, 0), (0.1, 0.72, 0), 0.13, 0.13))),
            (-0.27, 0.05, -0.17), (0.27, 0.88, 0.17), 0.050, paint(trousers), "legs"],
           [both(join(0.05, limb((0.121, 0.24, -0.022), (0.121, 0.10, -0.025), 0.105, 0.100), limb((0.124, 0.082, -0.02), (0.132, 0.072, 0.105), 0.088, 0.086))),
            (-0.25, -0.03, -0.15), (0.25, 0.37, 0.22), 0.045, paint(boots), "legs"],
           [both(join(0.03, ball((0.86, 1.312, 0.0), (0.088, 0.062, 0.078)), limb((0.83, 1.31, 0.05), (0.865, 1.30, 0.092), 0.032, 0.028))),
            (-0.97, 1.22, -0.1), (0.97, 1.40, 0.15), 0.041, paint(glove), "hand"]]
    if cuff:
        out.append([both(limb((0.725, 1.314, 0), (0.768, 1.315, 0), 0.094, 0.094)), (-0.89, 1.2, -0.11), (0.89, 1.43, 0.11), 0.044, paint(cuff), "body"])
    if belt:
        out.append([ring((0, 0.83, 0), 0.218 * wide, 0.034, 0, 0.82, 1.2), (-0.29, 0.76, -0.25), (0.29, 0.9, 0.25), 0.036, paint(belt), "body"])
        out.append([block((0, 0.83, 0.198 * wide), (0.042, 0.038, 0.020), 0.014), (-0.05, 0.78, 0.16), (0.05, 0.88, 0.24), 0.026, paint("#e6c06a"), "body"])
    return out


def scarf(color, tail=True):
    f = ring((0, 1.415, 0.005), 0.118, 0.062, 0.18, 0.95, 0.9)
    if tail:
        f = join(0.04, f, limb((0.07, 1.36, 0.15), (0.09, 1.17, 0.185), 0.045, 0.052, 0.55))
    return [f, (-0.2, 1.08, -0.2), (0.2, 1.5, 0.27), 0.041, paint(color), "chest"]


def hero():
    return "hero_scavenger", head_parts("#f0bd93") + [hair("short", "#8a4b2a")] + clothes("#3f7fae", "#5b6a45", "#6b4228", "#7c4f30", "#f2e4c4", "#6b4228") + [
        scarf("#f3b83c"),
        [both(limb((0.10, 1.40, 0.10), (0.125, 0.98, 0.178), 0.026, 0.026)), (-0.17, 0.9, 0.06), (0.17, 1.46, 0.24), 0.034, paint("#6b4228"), "body"],
        [block((0.17, 0.79, 0.12), (0.055, 0.06, 0.05), 0.025), (0.1, 0.71, 0.05), (0.24, 0.87, 0.19), 0.036, paint("#8d5a34"), "body"]]


def survivor_a():
    hat = join(0.02, ball((0, 1.80, -0.012), (0.268, 0.175, 0.262)), limb((0, 1.76, -0.012), (0, 1.785, -0.012), 0.10, 0.08))
    brim = ball((0, 1.775, 0.02), (0.40, 0.040, 0.40))
    return "survivor_a", head_parts("#e2a878", brow="#4b3322") + [hair("back", "#4b3322")] + clothes("#d9c9a0", "#7a5a40", "#50382a", "#e2a878", None, None) + [
        [join(0.05, cut(0.02, hat, below(1.76)), brim), (-0.42, 1.72, -0.41), (0.42, 1.99, 0.45), 0.046, paint("#e0b45a"), "head"],
        [ring((0, 1.815, -0.01), 0.262, 0.022, 0, 0.98, 1.3), (-0.3, 1.77, -0.3), (0.3, 1.86, 0.3), 0.040, paint("#b5482f"), "head"],
        # dungarees over the shirt
        [cut(0.02, join(0.05, limb((0, 1.06, 0), (0, 0.80, 0), 0.212, 0.232, 0.82), limb((0, 0.80, 0), (0, 0.68, 0), 0.232, 0.242, 0.82)), lambda p: -below(1.07)(p)),
         (-0.27, 0.42, -0.25), (0.27, 1.12, 0.25), 0.049, paint("#6f8a4e"), "body"],
        [both(limb((0.10, 1.41, 0.02), (0.105, 1.10, 0.165), 0.030, 0.030)), (-0.15, 1.0, -0.02), (0.15, 1.46, 0.22), 0.036, paint("#6f8a4e"), "body"],
        [block((0, 1.06, 0.172), (0.075, 0.06, 0.016), 0.012), (-0.09, 0.98, 0.13), (0.09, 1.14, 0.21), 0.030, paint("#5c7440"), "body"]]


def survivor_b():
    return "survivor_b", head_parts("#8a5a3c", brow="#2c1f1a", r=(0.230, 0.232, 0.222)) + [hair("bun", "#33241f")] + clothes("#d0633c", "#4d6273", "#5c3b28", "#8a5a3c", "#e88a5c", None, 0.95) + [
        [ring((0, 1.795, -0.015), 0.247, 0.030, -0.35, 0.98, 1.2), (-0.31, 1.62, -0.31), (0.31, 1.98, 0.3), 0.040, paint("#57b0a2"), "head"],
        # an apron in front
        [join(0.03, block((0, 0.80, 0.165), (0.145, 0.21, 0.035), 0.03, 0, 0.03), block((0, 1.10, 0.145), (0.105, 0.14, 0.03), 0.026, 0, 0.05)), (-0.17, 0.55, 0.08), (0.17, 1.27, 0.24), 0.044, paint("#f0e2bf"), "body"],
        [ring((0, 0.90, 0), 0.198, 0.020, 0, 0.82, 1.3), (-0.26, 0.85, -0.22), (0.26, 0.95, 0.22), 0.036, paint("#f0e2bf"), "body"]]


def trader():
    beard = join(0.04, cut(0.03, ball(HEAD + V(0, -0.065, 0.03), (0.225, 0.20, 0.225)), lambda p: -(p[:, 1] - 1.625 - 0.0)), ball((0, 1.49, 0.13), (0.12, 0.10, 0.09)))
    return "trader", head_parts("#e8b48c", brow="#8a8076") + [
        [beard, (-0.27, 1.33, -0.25), (0.27, 1.72, 0.32), 0.043, paint("#cfc4b2"), "head"],
        [join(0.04, cut(0.02, ball((0, 1.70, -0.01), (0.262, 0.262, 0.255)), below(1.76)), ring((0, 1.765, -0.01), 0.232, 0.042, 0, 0.98, 1.0), ball((0, 1.985, -0.01), 0.055)), (-0.31, 1.68, -0.31), (0.31, 2.08, 0.31), 0.043, paint("#a83d3a"), "head"]] + clothes("#6d5a8c", "#4b4540", "#43302a", "#e8b48c", "#cdb98f", "#4a332a", 1.18) + [
        [both(limb((0.045, 1.38, 0.135), (0.10, 0.62, 0.215), 0.030, 0.034)), (-0.16, 0.55, 0.08), (0.16, 1.44, 0.3), 0.038, paint("#cdb98f"), "body"]]


def shambler():
    tone, rag, shine = "#9a86b4", "#5f6655", "#ff7ad0"
    c = HEAD + V(0, -0.02, 0.02)
    out = [[join(0.05, ball(c, (0.215, 0.225, 0.215)), limb((0, 1.30, -0.02), (0, 1.5, 0.0), 0.10, 0.10), ball((0, 1.50, 0.10), (0.125, 0.085, 0.13)), both(ball((0.21, c[1] - 0.02, -0.01), (0.030, 0.075, 0.045)))),
            (-0.27, 1.2, -0.25), (0.27, 1.90, 0.29), 0.042, paint(tone), "head"],
           [both(ball((0.085, 1.665, 0.215), (0.050, 0.044, 0.034))), (-0.16, 1.58, 0.14), (0.16, 1.74, 0.28), 0.026, paint("#3a2b4a"), "head"],
           [both(ball((0.083, 1.665, 0.238), (0.026, 0.024, 0.018))), (-0.12, 1.62, 0.18), (0.12, 1.71, 0.28), 0.018, paint("#fff08a", 1.0), "head"],
           [ball((0.01, 1.505, 0.205), (0.075, 0.038, 0.040)), (-0.09, 1.44, 0.14), (0.11, 1.56, 0.27), 0.028, paint("#3a1f33"), "head"],
           [join(0.02, limb((-0.03, 1.535, 0.236), (-0.03, 1.515, 0.238), 0.012, 0.009), limb((0.04, 1.535, 0.234), (0.04, 1.51, 0.236), 0.013, 0.009)), (-0.06, 1.48, 0.2), (0.07, 1.57, 0.26), 0.016, paint("#efe6cf"), "head"],
           [join(0.03, ball((0.05, 1.86, -0.06), (0.09, 0.05, 0.10)), ball((-0.12, 1.80, -0.13), (0.07, 0.07, 0.07)), ball((0.15, 1.78, -0.13), (0.05, 0.08, 0.06))), (-0.22, 1.67, -0.25), (0.23, 1.94, 0.1), 0.040, paint("#4a4257"), "head"],
           # the back is bent and one shoulder is swollen
           [join(0.10, limb((0, 1.24, -0.03), (0, 0.80, 0), 0.20, 0.175, 0.82), ball((-0.13, 1.33, -0.09), (0.16, 0.13, 0.15)), both(join(0.04, limb((0.10, 1.29, 0), (0.44, 1.312, -0.014), 0.105, 0.075), limb((0.44, 1.312, -0.014), (0.75, 1.315, 0), 0.080, 0.085)))),
            (-0.87, 0.6, -0.27), (0.87, 1.5, 0.22), 0.049, paint(tone), "body"],
           # torn shirt: its hem is ragged and a sleeve is gone
           [cut(0.02, join(0.08, limb((0, 1.22, -0.03), (0, 0.76, 0), 0.215, 0.225, 0.84), limb((0.10, 1.29, 0), (0.36, 1.312, -0.012), 0.125, 0.115)), lambda p: p[:, 1] - 0.70 - 0.055 * np.sin(p[:, 0] * 30 + 1) - 0.04 * np.sin(p[:, 2] * 33)),
            (-0.27, 0.5, -0.27), (0.50, 1.46, 0.24), 0.046, paint(rag), "body"],
           [both(join(0.05, limb((0.112, 0.68, 0), (0.121, 0.38, 0.012), 0.115, 0.098), limb((0.121, 0.38, 0.012), (0.121, 0.24, 0.0), 0.098, 0.104), limb((0.02, 0.72, 0), (0.1, 0.72, 0), 0.125, 0.125))), (-0.27, 0.12, -0.17), (0.27, 0.88, 0.17), 0.050, paint("#54506b"), "legs"],
           [both(join(0.05, limb((0.121, 0.26, -0.015), (0.121, 0.08, -0.03), 0.075, 0.072), limb((0.124, 0.072, -0.02), (0.138, 0.055, 0.115), 0.070, 0.064))), (-0.25, -0.03, -0.13), (0.25, 0.36, 0.21), 0.043, paint(tone), "legs"],
           [both(join(0.03, ball((0.865, 1.312, 0.0), (0.105, 0.075, 0.095)), limb((0.83, 1.31, 0.06), (0.88, 1.29, 0.12), 0.036, 0.024), limb((0.93, 1.31, 0.03), (1.01, 1.29, 0.045), 0.034, 0.020), limb((0.93, 1.31, -0.04), (1.01, 1.29, -0.05), 0.034, 0.020))), (-1.05, 1.18, -0.13), (1.05, 1.42, 0.17), 0.041, paint("#7f6a9c"), "hand"]]
    for at, r in [((-0.19, 1.43, -0.12), 0.050), ((-0.08, 1.455, -0.15), 0.036), ((-0.235, 1.34, -0.16), 0.034)]:
        out.append([ball(at, r), V(*at) - r, V(*at) + r, 0.030, paint(shine, 0.75), "body"])
    return "shambler", out


# --- putting it together --------------------------------------------------------------------------------------------
def write(kind, parts):
    raw = open(RIG % kind, "rb").read()
    n = struct.unpack("<I", raw[12:16])[0]
    doc, blob = json.loads(raw[20:20 + n]), raw[20 + n + 8:]
    global BONES
    BONES = [doc["nodes"][i]["name"] for i in doc["skins"][0]["joints"]]
    p, nrm, col, tri, part = mesh_of(parts, slack=SLACK)
    w = np.concatenate([weights(p[part == i], row[5]) for i, row in enumerate(parts)])
    out = Glb()

    def keep(i):  # numbers of the old file as they are
        a = doc["accessors"][i]
        v = doc["bufferViews"][a["bufferView"]]
        size = {5120: 1, 5121: 1, 5122: 2, 5123: 2, 5125: 4, 5126: 4}[a["componentType"]] * {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}[a["type"]]
        at = v.get("byteOffset", 0) + a.get("byteOffset", 0)
        out.access.append({**a, "bufferView": out.raw(blob[at:at + size * a["count"]]), "byteOffset": 0})
        return len(out.access) - 1

    best = np.argsort(-w, axis=1)[:, :4]
    ww = np.take_along_axis(w, best, 1)
    ww /= ww.sum(1, keepdims=True)
    prim = out.surface(p, nrm, col, tri, {"JOINTS_0": out.add(best.astype("<u2"), "VEC4", 5123), "WEIGHTS_0": out.add(ww.astype("<f4"), "VEC4", 5126)})
    skinned = {**doc["skins"][0], "inverseBindMatrices": keep(doc["skins"][0]["inverseBindMatrices"])}
    seen, clips = {}, []
    for a in doc["animations"]:
        for s in a["samplers"]:
            for end in ("input", "output"):
                if s[end] not in seen:
                    seen[s[end]] = keep(s[end])
        clips.append({**a, "samplers": [{**s, "input": seen[s["input"]], "output": seen[s["output"]]} for s in a["samplers"]]})
    joints = len(skinned["joints"])
    out.write(os.path.join(OUT, "characters", "presets", kind + ".glb"), {
        "scenes": [{"nodes": [0, joints], "name": kind}], "nodes": doc["nodes"][:joints] + [{"name": kind + "_figure", "mesh": 0, "skin": 0}],
        "meshes": [{"name": kind + "_figure", "primitives": [prim]}], "skins": [skinned], "animations": clips})
    print(kind, len(tri), "triangles", len(p), "corners", len(out.data) // 1024, "KB")


# How far (metres) a figure may differ from its exact shape: decides the triangles (today's figures have 1950).
SLACK = 0.010

if __name__ == "__main__":
    for make in (hero, survivor_a, survivor_b, trader, shambler):
        write(*make())
