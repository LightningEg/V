"""Animation sampling + linear-blend skinning for glTF docs (used by the contact-sheet renderer and the rig tools)."""
import numpy as np
from gltf_io import quat_to_mat


def _slerp(q0, q1, a):
    d = np.dot(q0, q1)
    if d < 0:
        q1, d = -q1, -d
    if d > 0.9995:
        q = q0 + a * (q1 - q0)
    else:
        th = np.arccos(d)
        q = (np.sin((1 - a) * th) * q0 + np.sin(a * th) * q1) / np.sin(th)
    return q / np.linalg.norm(q)


def sample(doc, anim, t):
    """{node_index: {'translation'|'rotation'|'scale': value}} for animation `anim` (dict) at time t (looped)."""
    out = {}
    tmax = max(float(doc.acc(anim["samplers"][c["sampler"]]["input"]).max()) for c in anim["channels"])
    t = t % tmax if tmax > 0 else 0
    for c in anim["channels"]:
        s = anim["samplers"][c["sampler"]]
        ti = doc.acc(s["input"])
        vo = doc.acc(s["output"])
        path = c["target"]["path"]
        if path == "weights":
            continue
        k = np.searchsorted(ti, t, side="right") - 1
        if k < 0:
            v = vo[0]
        elif k >= len(ti) - 1:
            v = vo[-1]
        else:
            a = (t - ti[k]) / max(ti[k + 1] - ti[k], 1e-9)
            v = _slerp(vo[k], vo[k + 1], a) if path == "rotation" else vo[k] * (1 - a) + vo[k + 1] * a
        out.setdefault(c["target"]["node"], {})[path] = np.asarray(v, float)
    return out


def world_mats(doc, overrides=None):
    nodes = doc.j["nodes"]
    parents = {}
    for i, n in enumerate(nodes):
        for c in n.get("children", []):
            parents[c] = i
    loc = {}
    for i, n in enumerate(nodes):
        o = (overrides or {}).get(i, {})
        if "matrix" in n and not o:
            loc[i] = np.array(n["matrix"], float).reshape(4, 4).T
            continue
        t = o.get("translation", n.get("translation", [0, 0, 0]))
        r = o.get("rotation", n.get("rotation", [0, 0, 0, 1]))
        s = o.get("scale", n.get("scale", [1, 1, 1]))
        m = np.eye(4)
        m[:3, :3] = quat_to_mat(r) * np.asarray(s)[None, :]
        m[:3, 3] = t
        loc[i] = m
    W = {}

    def w(i):
        if i not in W:
            W[i] = w(parents[i]) @ loc[i] if i in parents else loc[i]
        return W[i]
    for i in range(len(nodes)):
        w(i)
    return W


def posed_triangles(doc, anim_name=None, t=0.0, skip=lambda name: False, with_alpha=False):
    """Triangles of every mesh node, skinned to the pose; returns tris[N,3,3], rgb[N,3], emissive[N]."""
    ov = None
    if anim_name:
        anim = next(a for a in doc.j["animations"] if a["name"] == anim_name)
        ov = sample(doc, anim, t)
    W = world_mats(doc, ov)
    T, C, E, A = [], [], [], []
    for i, n in enumerate(doc.j["nodes"]):
        if "mesh" not in n or skip(n.get("name", "")):
            continue
        for pr in doc.j["meshes"][n["mesh"]]["primitives"]:
            d = doc.prim_data(pr)
            v = np.c_[d["pos"], np.ones(len(d["pos"]))]
            if "skin" in n and "joints" in d:
                sk = doc.j["skins"][n["skin"]]
                ibm = doc.acc(sk["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1)
                M = np.stack([W[j] @ ibm[k] for k, j in enumerate(sk["joints"])])
                vm = np.einsum("nk,nkij->nij", d["weights"], M[d["joints"]])
                p = np.einsum("nij,nj->ni", vm, v)[:, :3]
            else:
                p = (W[i] @ v.T).T[:, :3]
            tri = d["idx"].reshape(-1, 3)
            T.append(p[tri])
            C.append(doc.sample_color(pr, d["uv"][tri].mean(1)) if "uv" in d else np.full((len(tri), 3), 200.0))
            m = doc.j["materials"][pr["material"]] if pr.get("material") is not None else {}
            E.append(np.full(len(tri), m.get("name") == "palette_emissive"))
            a = m.get("pbrMetallicRoughness", {}).get("baseColorFactor", [1, 1, 1, 1])[3] \
                if m.get("alphaMode") == "BLEND" else 1.0
            A.append(np.full(len(tri), a))
    out = (np.concatenate(T), np.concatenate(C), np.concatenate(E))
    return out + (np.concatenate(A),) if with_alpha else out
