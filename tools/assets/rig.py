"""Outpost humanoid: retarget a KayKit (CC0) rigged character to Outpost proportions, decimate, recolour, export.

What it does to the CC0 source:
  * keeps only the deform skeleton (23 bones) + adds the `back` socket; renames handslot.r/.l -> hand_r / hand_l
  * re-proportions the chibi body: head scaled down, spine/arms/legs stretched along their bones
    (vertices follow via linear-blend skinning with per-bone scale), then everything scaled to 1.75 m
  * decimates each body part to a triangle budget and recolours every face to a palette swatch by semantic class
  * copies the bone rotations of the chosen animations verbatim (they are local rotations, so proportion changes
    don't break them) and rescales the hips translation track
"""
import colorsys, os
import numpy as np
import fast_simplification
from scipy.spatial import cKDTree
import palette as P
from gltf_io import Doc, GLBWriter, flat_prim, quat_to_mat, quat_axis_angle, quat_mul
from pose import world_mats, sample
from scipy.spatial.transform import Rotation as Rot

# arms hang closer to the (now slimmer) body than on the chibi source: rotate upper arms toward the torso
ARM_FIX = {"upperarm.l": -11.0, "upperarm.r": 11.0}


def source_clip(src, name):
    """{(bone, path): (times, values)} for the deform bones of a source clip (rotations + hips translation)."""
    d = src.doc
    a = next(x for x in d.j["animations"] if x["name"] == name)
    out = {}
    for c in a["channels"]:
        nn = d.j["nodes"][c["target"]["node"]].get("name")
        cp = c["target"]["path"]
        if nn not in DEFORM or cp == "scale" or (cp == "translation" and nn != "hips"):
            continue
        s = a["samplers"][c["sampler"]]
        out[(nn, cp)] = (d.acc(s["input"]), d.acc(s["output"]))
    return out


def _rest_dir(src, bone, child):
    """Direction of `bone` (towards `child`) expressed in the bone's PARENT frame at rest."""
    i, c = DEFORM.index(bone), DEFORM.index(child)
    p = src.skel.parents[i]
    Wp = src.src_world[p][:3, :3]
    Wp = Wp / np.linalg.norm(Wp, axis=0)
    v = src.src_world[c][:3, 3] - src.src_world[i][:3, 3]
    return Wp.T @ (v / np.linalg.norm(v))


def custom_clip(src, key, fps=24):
    """Keyed clips that the CC0 set lacks. '@operate': working at a bench (two-handed push-pull), 1.0 s loop,
    layered on the Idle clip for breathing/weight shift."""
    d = src.doc
    base_clip = {"@operate": "Idle", "@carry_idle": "Idle", "@carry_walk": "Walking_A", "@carry_run": "Running_A"}[key]
    carry = key != "@operate"
    idle = next(x for x in d.j["animations"] if x["name"] == base_clip)
    idle_len = max(float(d.acc(idle["samplers"][c["sampler"]]["input"]).max()) for c in idle["channels"])
    loop = idle_len if carry else 1.0
    times = np.linspace(0, loop, fps + 1)
    nodes = {DEFORM[i]: src.node_of[DEFORM[i]] for i in range(len(DEFORM))}
    rest_q = {n: Rot.from_quat(src.skel.r[DEFORM.index(n)]) for n in DEFORM}
    tracks = {(n, "rotation"): [] for n in DEFORM}
    tracks[("hips", "translation")] = []
    for t in times:
        ph = 2 * np.pi * t / loop
        smp = sample(d, idle, t * idle_len / loop)
        for n in DEFORM:
            q = smp.get(nodes[n], {}).get("rotation", src.skel.r[DEFORM.index(n)])
            R = Rot.from_quat(q)
            if n == "spine":
                R = Rot.from_rotvec([np.radians((6 if carry else 7) + 2 * np.sin(ph)), 0, 0]) * R
                if not carry:   # shoulders twist a little with each push
                    R = Rot.from_rotvec([0, np.radians(4 * np.sin(ph + 0.6)), 0]) * R
            if n == "chest" and not carry:
                R = Rot.from_rotvec([np.radians(3 * np.sin(ph)), 0, 0]) * R
            if n == "head":
                R = Rot.from_rotvec([np.radians((-4 if carry else 12) - (0 if carry else 4 * np.sin(ph))), 0, 0]) * R
            if carry and n in ("upperarm.l", "upperarm.r", "lowerarm.l", "lowerarm.r"):
                # both hands grip the pack straps at the chest; weight leans the torso forward
                side = 1 if n.endswith(".l") else -1
                up = n.startswith("upper")
                target = np.array([0.22 * side, -0.95, 0.2]) if up else np.array([-0.35 * side, 0.8, 0.5])
                child = ("lowerarm" if up else "wrist") + n[-2:]
                rd = _rest_dir(src, n, child)
                if up:
                    delta, _ = Rot.align_vectors([target / np.linalg.norm(target)], [rd])
                    R = delta * rest_q[n]
                    tracks[("_up", n)] = R
                else:
                    Ru = tracks[("_up", "upperarm" + n[-2:])]
                    delta, _ = Rot.align_vectors([Ru.inv().apply(target / np.linalg.norm(target))], [rd])
                    R = delta * rest_q[n]
                tracks[(n, "rotation")].append(R.as_quat())
                continue
            if n in ("upperarm.l", "upperarm.r"):
                side = 1 if n.endswith(".l") else -1
                a = np.radians(52 + 9 * np.sin(ph))
                target = np.array([0.16 * side, -np.sin(a), np.cos(a)])
                rd = _rest_dir(src, n, "lowerarm" + n[-2:])
                delta, _ = Rot.align_vectors([target / np.linalg.norm(target)], [rd])
                R = delta * rest_q[n]
                tracks[("_up", n)] = R
            if n in ("lowerarm.l", "lowerarm.r"):
                side = 1 if n.endswith(".l") else -1
                Ru = tracks[("_up", "upperarm" + n[-2:])]
                b = np.radians(18 - 16 * np.sin(ph))
                target = np.array([-0.12 * side, -np.sin(b), np.cos(b)])
                rd = _rest_dir(src, n, "wrist" + n[-2:])
                local_target = Ru.inv().apply(target / np.linalg.norm(target))
                delta, _ = Rot.align_vectors([local_target], [rd])
                R = delta * rest_q[n]
            if n in ("wrist.l", "wrist.r", "hand.l", "hand.r"):
                R = rest_q[n]
            tracks[(n, "rotation")].append(R.as_quat())
        ht = np.array(smp.get(nodes["hips"], {}).get("translation", src.skel.t[DEFORM.index("hips")]), float)
        hy = src.skel.t[DEFORM.index("hips"), 1]
        if not carry:   # weight goes into each push: hips dip and shift forward with the arms
            ht = ht + np.array([0.0, -0.018 * hy * (1 + np.sin(ph)), 0.03 * hy * np.sin(ph)])
        else:           # heavier, bouncier step under a load
            ht = ht + np.array([0.0, -0.025 * hy, 0.0])
        tracks[("hips", "translation")].append(ht)
    out = {}
    for k, v in tracks.items():
        if k[0] == "_up":
            continue
        out[k] = (times, np.array(v))
    # keyed arm targets already account for posture: exempt them from the splay fix
    out[("upperarm.l", "rotation")] = (times, np.stack([quat_mul(quat_axis_angle((0, 0, 1), 11.0), q)
                                                        for q in out[("upperarm.l", "rotation")][1]]))
    out[("upperarm.r", "rotation")] = (times, np.stack([quat_mul(quat_axis_angle((0, 0, 1), -11.0), q)
                                                        for q in out[("upperarm.r", "rotation")][1]]))
    return out

def _slerp_q(a, b, t):
    from pose import _slerp
    return _slerp(np.asarray(a, float), np.asarray(b, float), t)


def variant_clip(src, key, fps=24):
    """Cheap variety layered on CC0 clips (data only, no new bones):
    '@idle_2'       idle with a slow look-around and weight shift (4 idle cycles) - breaks crowd sync
    '@walk_shamble' infected walk: hunched, head lolling, right arm hanging limp (2 walk cycles)
    '@idle_shamble' infected idle: hunched sway with sudden head twitches (3 idle cycles)"""
    d = src.doc
    base, cycles = {"@idle_2": ("Idle", 4), "@walk_shamble": ("Walking_A", 2), "@idle_shamble": ("Idle", 3)}[key]
    anim = next(x for x in d.j["animations"] if x["name"] == base)
    L = max(float(d.acc(anim["samplers"][c["sampler"]]["input"]).max()) for c in anim["channels"])
    loop = L * cycles
    times = np.linspace(0, loop, int(round(fps * loop)) + 1)
    nodes = {n: src.node_of[n] for n in DEFORM}
    rest = {n: Rot.from_quat(src.skel.r[DEFORM.index(n)]) for n in DEFORM}
    hy = src.skel.t[DEFORM.index("hips"), 1]

    def hang(n):
        side = 1 if n.endswith(".l") else -1
        tgt = np.array([0.08 * side, -1.0, 0.06])
        delta, _ = Rot.align_vectors([tgt / np.linalg.norm(tgt)], [_rest_dir(src, n, "lowerarm" + n[-2:])])
        return (delta * rest[n]).as_quat()

    tracks = {(n, "rotation"): [] for n in DEFORM}
    tracks[("hips", "translation")] = []
    for t in times:
        u = t / loop
        ph = 2 * np.pi * u
        smp = sample(d, anim, t % L if t < loop else 0.0)
        for n in DEFORM:
            q = np.array(smp.get(nodes[n], {}).get("rotation", src.skel.r[DEFORM.index(n)]), float)
            R = Rot.from_quat(q)
            if key == "@idle_2":
                look = np.sin(ph)
                if n == "head":
                    R = Rot.from_rotvec([np.radians(-3), np.radians(30 * look), 0]) * R
                if n == "spine":
                    R = Rot.from_rotvec([0, np.radians(7 * look), 0]) * R
            elif key == "@walk_shamble":
                if n == "spine":
                    R = Rot.from_rotvec([np.radians(13), 0, np.radians(4 * np.sin(ph))]) * R
                if n == "head":
                    R = Rot.from_rotvec([np.radians(10), 0, np.radians(14 * np.sin(ph))]) * R
                if n == "upperarm.r":
                    R = Rot.from_quat(_slerp_q(q, hang(n), 0.8))
                if n == "upperarm.l":
                    R = Rot.from_quat(_slerp_q(q, hang(n), 0.45))
                if n in ("lowerarm.r", "lowerarm.l"):
                    R = Rot.from_quat(_slerp_q(q, src.skel.r[DEFORM.index(n)], 0.6))
            elif key == "@idle_shamble":
                twitch = 16 * np.exp(-((u - 0.3) / 0.025) ** 2) - 11 * np.exp(-((u - 0.72) / 0.02) ** 2)
                if n == "spine":
                    R = Rot.from_rotvec([np.radians(11 + 2 * np.sin(ph)), 0, np.radians(3 * np.sin(ph))]) * R
                if n == "head":
                    R = Rot.from_rotvec([np.radians(12), np.radians(twitch * 0.4), np.radians(twitch)]) * R
                if n in ("upperarm.r", "upperarm.l"):
                    R = Rot.from_quat(_slerp_q(q, hang(n), 0.65))
            tracks[(n, "rotation")].append(R.as_quat())
        ht = np.array(smp.get(nodes["hips"], {}).get("translation", src.skel.t[DEFORM.index("hips")]), float)
        if key == "@idle_2":
            ht = ht + np.array([0.04 * hy * np.sin(ph), 0, 0])
        elif key != "@idle_2":
            ht = ht + np.array([0, -0.03 * hy, 0])
        tracks[("hips", "translation")].append(ht)
    return {k: (times, np.array(v)) for k, v in tracks.items()}


LOOPING = {"idle", "idle_2", "walk", "run", "operate", "carry_idle", "carry_walk", "carry_run", "sleep",
           "walk_shamble", "idle_shamble"}


def tidy(name, ti, vo, cpath):
    """Seamless loops (last key = first key) and constant-track compression (one key)."""
    ti = np.asarray(ti, float).copy()
    vo = np.asarray(vo, float).copy()
    if cpath == "rotation":   # keep quaternions in one hemisphere so interpolation never flips
        for k in range(1, len(vo)):
            if np.dot(vo[k], vo[k - 1]) < 0:
                vo[k] = -vo[k]
    if name in LOOPING and len(vo) > 2:
        vo[-1] = vo[0] if cpath != "rotation" or np.dot(vo[0], vo[-2]) >= 0 else -vo[0]
    if len(vo) > 2 and np.abs(vo - vo[0]).max() < 1e-5:
        return ti[[0, -1]], vo[[0, 0]]          # two keys keep the clip length explicit
    return ti, vo


DEFORM = ["root", "hips", "spine", "chest", "head",
          "upperarm.l", "lowerarm.l", "wrist.l", "hand.l", "handslot.l",
          "upperarm.r", "lowerarm.r", "wrist.r", "hand.r", "handslot.r",
          "upperleg.l", "lowerleg.l", "foot.l", "toes.l",
          "upperleg.r", "lowerleg.r", "foot.r", "toes.r"]
RENAME = {"handslot.r": "hand_r", "handslot.l": "hand_l"}

# ONE shared skeleton: per-bone scale in the bone's local frame (y = along the bone), tuned for head ~ 1/5.5 of height.
BONES = {"head": (0.45, 0.45, 0.45), "spine": (1.0, 1.45, 1.0), "chest": (1.0, 1.4, 1.0),
         "upperarm": (0.85, 1.75, 0.85), "lowerarm": (0.85, 1.75, 0.85), "wrist": (0.85, 0.85, 0.85),
         "hand": (0.85, 0.85, 0.85), "upperleg": (0.85, 2.4, 0.85), "lowerleg": (0.85, 2.4, 0.85),
         "foot": (0.8, 0.8, 0.8), "toes": (0.8, 0.8, 0.8)}
# body types are mesh-only multipliers on top of BONES (bone lengths never change between bodies)
BODY = {"slim": {"spine": (0.95, 1, 0.95), "chest": (0.93, 1, 0.95)},
        "broad": {"spine": (1.12, 1, 1.08), "chest": (1.12, 1, 1.08), "upperarm": (1.15, 1, 1.15),
                  "lowerarm": (1.15, 1, 1.15), "upperleg": (1.12, 1, 1.12), "lowerleg": (1.1, 1, 1.1),
                  "hand": (1.1, 1.1, 1.1), "wrist": (1.1, 1.1, 1.1)}}

ANIM_MAP = {  # outpost name -> KayKit Adventurers animation
    "idle": "Idle", "walk": "Walking_A", "operate": "@operate", "carry_idle": "@carry_idle", "carry_walk": "@carry_walk", "carry_run": "@carry_run", "run": "Running_A",
    "gather_chop": "1H_Melee_Attack_Chop", "gather_pick": "PickUp", "build": "1H_Melee_Attack_Stab",
    "attack_melee": "1H_Melee_Attack_Slice_Diagonal", "attack_ranged": "1H_Ranged_Shoot", "throw": "Throw",
    "hit": "Hit_A", "knocked_out": "Death_A", "get_up": "Lie_StandUp", "sleep": "Lie_Idle", "cheer": "Cheer",
    # optional variety (not required by the brief): play instead of idle/walk for some people/infected
    "idle_2": "@idle_2", "walk_shamble": "@walk_shamble", "idle_shamble": "@idle_shamble",
}


def bone_key(name):
    return name.split(".")[0]


class Skeleton:
    def __init__(self, names, parents, local_t, local_r):
        self.names, self.parents, self.t, self.r = names, parents, local_t, local_r

    def world(self):
        W = []
        for i, _ in enumerate(self.names):
            m = np.eye(4)
            m[:3, :3] = quat_to_mat(self.r[i])
            m[:3, 3] = self.t[i]
            W.append(W[self.parents[i]] @ m if self.parents[i] >= 0 else m)
        return np.stack(W)


def classify(rgb):
    """Semantic class of a KayKit texture colour."""
    r, g, b = rgb / 255.0
    h, s, v = colorsys.rgb_to_hsv(r, g, b)
    h *= 360
    if v > 0.85 and 0.15 < s < 0.55 and 10 <= h <= 40:
        return "skin"
    if s < 0.2:
        return "light" if v > 0.75 else ("grey" if v > 0.35 else "dark")
    if 120 <= h <= 260:
        return "top"
    if v < 0.2:
        return "dark"
    if 10 <= h <= 45 and v >= 0.66 and s < 0.6:
        return "pants"
    if h < 10 or h > 330:
        return "accent"
    return "leather"


class CharacterSource:
    def __init__(self, path):
        self.doc = Doc(path)
        d = self.doc
        idx = {n.get("name"): i for i, n in enumerate(d.j["nodes"])}
        self.node_of = {nm: idx[nm] for nm in DEFORM}
        W = world_mats(d)
        parents = {}
        for i, n in enumerate(d.j["nodes"]):
            for c in n.get("children", []):
                parents[c] = i
        self.src_world = np.stack([W[self.node_of[n]] for n in DEFORM])
        par = []
        for nm in DEFORM:
            p = parents.get(self.node_of[nm])
            pn = d.j["nodes"][p]["name"] if p is not None else None
            par.append(DEFORM.index(pn) if pn in DEFORM else -1)
        # root may sit under an armature node: fold that into the root's local transform
        lt, lr = [], []
        for i, nm in enumerate(DEFORM):
            if par[i] < 0:
                m = self.src_world[i]
            else:
                m = np.linalg.inv(self.src_world[par[i]]) @ self.src_world[i]
            lt.append(m[:3, 3].copy())
            from scipy.spatial.transform import Rotation
            lr.append(Rotation.from_matrix(m[:3, :3] / np.linalg.norm(m[:3, :3], axis=0)).as_quat())
        self.skel = Skeleton(DEFORM, par, np.array(lt), np.array(lr))
        sk = d.j["skins"][0]
        self.skin_joint_names = [d.j["nodes"][j]["name"] for j in sk["joints"]]
        self.ibm = d.acc(sk["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1)

    def part(self, mesh_node_name):
        d = self.doc
        n = next(x for x in d.j["nodes"] if x.get("name") == mesh_node_name)
        pr = d.j["meshes"][n["mesh"]]["primitives"][0]
        x = d.prim_data(pr)
        tri = x["idx"].reshape(-1, 3)
        rgb = d.sample_color(pr, x["uv"][tri].mean(1))
        # map skin joints -> DEFORM indices (unknown/non-deform -> nearest deform ancestor not needed: weights are deform)
        jm = np.array([DEFORM.index(nm) if nm in DEFORM else 0 for nm in self.skin_joint_names])
        ibm = self.ibm
        return {"pos": x["pos"], "tri": tri, "rgb": rgb, "joints": jm[x["joints"]], "weights": x["weights"],
                "src_joints": x["joints"], "ibm": ibm}


def retarget(src, kind, height=1.75):
    """Shared skeleton (local t/r, bone lengths from BONES) + per-bone mesh scale for body `kind`."""
    sk = src.skel
    bone = np.array([BONES.get(bone_key(n), (1, 1, 1)) for n in DEFORM], float)
    mesh = bone * np.array([BODY[kind].get(bone_key(n), (1, 1, 1)) for n in DEFORM], float)
    t = sk.t.copy()
    for i in range(len(DEFORM)):
        p = sk.parents[i]
        if p >= 0:
            t[i] = t[i] * bone[p]
    return Skeleton(DEFORM, sk.parents, t, sk.r.copy()), mesh


def deform_matrices(src, new, scale):
    Wn = new.world()
    Ws = src.src_world
    return np.stack([Wn[i] @ np.diag([*scale[i], 1.0]) @ np.linalg.inv(Ws[i]) for i in range(len(DEFORM))])


def skin_points(pos, joints, weights, M):
    v = np.c_[pos, np.ones(len(pos))]
    vm = np.einsum("nk,nkij->nij", weights, M[joints])
    return np.einsum("nij,nj->ni", vm, v)[:, :3]


def decimate(pos, tri, target):
    if len(tri) <= target:
        return pos, tri
    # weld coincident vertices so UV seams don't block collapses
    key = np.round(pos, 5)
    uniq, inv = np.unique(key, axis=0, return_inverse=True)
    inv = inv.ravel()
    f = inv[tri]
    f = f[(f[:, 0] != f[:, 1]) & (f[:, 1] != f[:, 2]) & (f[:, 0] != f[:, 2])]
    reduction = 1 - target / len(f)
    p2, f2 = fast_simplification.simplify(uniq.astype(np.float32), f.astype(np.int32), target_reduction=reduction,
                                          agg=7)
    return p2.astype(float), f2.astype(np.int64)


def build_part(src, name, M, target, colour_of, tweak=None):
    """Returns dict with tris (new rest pose), palette names, emissive flags, per-vertex joints/weights (N,3,4)."""
    p = src.part(name)
    rest = skin_points(p["pos"], p["joints"], p["weights"], M)
    tris_src = rest[p["tri"]]
    cent_src = tris_src.mean(1)
    cls = [classify(c) for c in p["rgb"]]
    pos, tri = decimate(rest, p["tri"], target)
    T = pos[tri]
    cent = T.mean(1)
    face_tree = cKDTree(cent_src)
    _, fi = face_tree.query(cent)
    vert_tree = cKDTree(rest)
    _, vi = vert_tree.query(T.reshape(-1, 3))
    joints = p["joints"][vi].reshape(-1, 3, 4)
    weights = p["weights"][vi].reshape(-1, 3, 4)
    names = [colour_of(cls[i], p["rgb"][i], cent[k]) for k, i in enumerate(fi)]
    out = {"tris": T, "names": names, "joints": joints, "weights": weights, "src_rgb": p["rgb"][fi],
           "cls": [cls[i] for i in fi]}
    if tweak:
        tweak(out)
    out["emissive"] = np.array([n in ("blight_glow", "lamp_yellow") for n in out["names"]])
    return out


def shadow_disc(radius=0.36, seg=10, steps=((1.0, 0.004), (0.76, 0.008), (0.52, 0.012))):
    """Stepped contact shadow (metres, at the character origin) drawn with the translucent `shadow` material."""
    tris = []
    for f, y in steps:
        a = np.linspace(0, 2 * np.pi, seg + 1)
        for i in range(seg):
            tris.append([[0, y, 0], [np.cos(a[i + 1]) * radius * f, y, np.sin(a[i + 1]) * radius * f],
                         [np.cos(a[i]) * radius * f, y, np.sin(a[i]) * radius * f]])
    return np.array(tris)


def write_character(path, name, skel, parts, src, anims=None, kind="slim", hips_ratio=1.0, global_scale=1.0,
                    atlas=None, shadow=None):
    """parts: list of (node_name, part dict). Writes skeleton (+ `back` socket), skinned meshes, animations."""
    w = GLBWriter(atlas)
    names = [RENAME.get(n, n) for n in DEFORM] + ["back"]
    par = list(skel.parents) + [DEFORM.index("chest")]
    t = np.vstack([skel.t * global_scale, [[0.0, 0.14, -0.17]]])  # `back` socket, metres, chest space
    r = np.vstack([skel.r, [[0, 0, 0, 1]]])
    # skeleton root and skinned meshes are scene roots (glTF: parent transforms don't apply to skinned meshes);
    # Godot wraps them in one scene root named after the file.
    w.j["scenes"][0]["name"] = name
    jnodes = []
    for i, nm in enumerate(names):
        parent = jnodes[par[i]] if par[i] >= 0 else None
        jnodes.append(w.node(nm, parent=parent, translation=[float(x) for x in t[i]],
                             rotation=[float(x) for x in r[i]]))
    # world rest of joints (relative to character root) for inverse bind matrices
    sk2 = Skeleton(names, par, t, r)
    Wr = sk2.world()
    ibm = np.stack([np.linalg.inv(m) for m in Wr])
    ibm_acc = w.accessor(ibm.transpose(0, 2, 1).reshape(-1, 16), 5126, "MAT4")
    w.j["skins"] = [{"name": name + "_skin", "joints": jnodes, "inverseBindMatrices": ibm_acc, "skeleton": jnodes[0]}]
    for nn, pd in parts:
        T = pd["tris"] * global_scale
        uvs = np.stack([P.uv(n) for n in pd["names"]])
        prims = []
        for em in (False, True):
            sel = pd["emissive"] == em
            if sel.any():
                wt = pd["weights"][sel].astype(float)
                wt = wt / np.maximum(wt.sum(-1, keepdims=True), 1e-9)
                prims.append(flat_prim(T[sel], uvs[sel], emissive=em, tri_joints=pd["joints"][sel].astype(np.uint16),
                                       tri_weights=wt))
        w.node(nn, mesh=w.mesh(nn, prims), skin=0)
    if shadow is not None:   # not skinned: stays flat on the ground under the character
        w.node(name + "_shadow", mesh=w.mesh(name + "_shadow", [flat_prim(shadow, np.tile(P.uv("ink"), (len(shadow), 1)),
                                                                          material="shadow")]))
    if anims:
        d = src.doc
        hips_i = DEFORM.index("hips")
        hips_rest_src = src.skel.t[hips_i]
        w.j["animations"] = []
        for out_name, src_name in anims.items():
            if src_name in ("@idle_2", "@walk_shamble", "@idle_shamble"):
                tracks = variant_clip(src, src_name)
            elif src_name.startswith("@"):
                tracks = custom_clip(src, src_name)
            else:
                tracks = source_clip(src, src_name)
            end = max(float(np.max(ti)) for ti, _ in tracks.values())
            chans, samps = [], []
            for (bone, cpath), (ti, vo) in tracks.items():
                ti, vo = tidy(out_name, ti, vo, cpath)
                if cpath == "translation":
                    vo = ((vo - hips_rest_src) * hips_ratio + skel.t[hips_i]) * global_scale
                elif bone in ARM_FIX:
                    q = quat_axis_angle((0, 0, 1), ARM_FIX[bone])
                    vo = np.stack([quat_mul(q, v) for v in vo])
                ia = w.accessor(np.asarray(ti, np.float32), 5126, "SCALAR", minmax=True)
                oa = w.accessor(np.asarray(vo, np.float32), 5126, "VEC3" if cpath == "translation" else "VEC4")
                samps.append({"input": ia, "output": oa, "interpolation": "LINEAR"})
                chans.append({"sampler": len(samps) - 1, "target": {"node": jnodes[DEFORM.index(bone)], "path": cpath}})
            w.j["animations"].append({"name": out_name, "channels": chans, "samplers": samps})
    w.save(path)
