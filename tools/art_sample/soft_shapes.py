"""ART SAMPLE: soft shapes. A shape is a function that gives the distance to its surface; shapes flow into each other
(`join`) and become a mesh by surface nets with exact smooth normals and a baked soft shade in the corners.
Used by make_people.py and make_plants.py. Needs numpy only."""
import heapq
import json
import os
import struct

import numpy as np

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
OUT = os.path.join(ROOT, "assets/models/sample")


# --- shapes: functions of points (n, 3) that give the distance to a surface -----------------------------------------
def V(*a):
    return np.array(a, float)


def ball(c, r):
    """An ellipsoid; r = one radius or three."""
    c, r = V(*c), np.broadcast_to(np.array(r, float), 3)

    def f(p):
        q = (p - c) / r
        k0 = np.linalg.norm(q, axis=1)
        k1 = np.linalg.norm(q / r, axis=1)
        return np.where(k1 > 1e-9, k0 * (k0 - 1.0) / np.maximum(k1, 1e-9), -r.min())
    return f


def limb(a, b, ra, rb, flat=1.0):
    """A capsule whose radius goes from ra to rb; flat < 1 presses it from front to back."""
    a, b = V(*a), V(*b)
    a, b = a / V(1, 1, flat), b / V(1, 1, flat)

    def f(p):
        p = p / V(1, 1, flat)
        ab = b - a
        t = np.clip((p - a) @ ab / (ab @ ab), 0, 1)
        return (np.linalg.norm(p - a - t[:, None] * ab, axis=1) - (ra + (rb - ra) * t)) * flat
    return f


def ring(c, big, small, tilt=0.0, flat=1.0, tall=1.0):
    """A lying ring; tilt lowers its front."""
    c = V(*c)
    s, k = np.sin(tilt), np.cos(tilt)

    def f(p):
        q = p - c
        y = q[:, 1] * k + q[:, 2] * s
        z = (-q[:, 1] * s + q[:, 2] * k) / flat
        return (np.hypot(np.hypot(q[:, 0], z) - big, y / tall) - small) * min(flat, 1.0)
    return f


def block(c, half, r, yaw=0.0, lean=0.0):
    c, half = V(*c), V(*half)
    cy, sy, cx, sx = np.cos(yaw), np.sin(yaw), np.cos(lean), np.sin(lean)
    m = np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]]) @ np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]])

    def f(p):
        q = np.abs((p - c) @ m) - (half - r)
        return np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(q.max(axis=1), 0) - r
    return f


def join(k, *fs):
    """Soft union: the parts flow into each other over about k metres."""
    def f(p):
        d = fs[0](p)
        for g in fs[1:]:
            e = g(p)
            h = np.clip(0.5 + 0.5 * (e - d) / k, 0, 1)
            d = e * (1 - h) + d * h - k * h * (1 - h)
        return d
    return f


def cut(k, f, g):
    """f without g."""
    def o(p):
        d, e = f(p), -g(p)
        h = np.clip(0.5 - 0.5 * (e - d) / k, 0, 1)
        return e * (1 - h) + d * h + k * h * (1 - h)
    return o


def below(y, lean=0.0, z0=0.0):
    """Everything under a plane at height y, that rises by lean for every metre forward."""
    return lambda p: (p[:, 1] - y - lean * (p[:, 2] - z0)) / np.hypot(1, lean)


def both(make):
    """The same on the left and on the right (made for x > 0)."""
    def f(p):
        q = p.copy()
        q[:, 0] = np.abs(q[:, 0])
        return make(q)
    return f


# --- surface nets ---------------------------------------------------------------------------------------------------
def grad(f, p, e=0.004):
    g = np.stack([f(p + V(e, 0, 0)) - f(p - V(e, 0, 0)), f(p + V(0, e, 0)) - f(p - V(0, e, 0)), f(p + V(0, 0, e)) - f(p - V(0, 0, e))], 1)
    return g / np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-9)


def skin(f, lo, hi, step):
    lo, hi = V(*lo) - step * 1.5, V(*hi) + step * 1.5
    # A net that lies the same on both sides of the middle.
    nx = int(np.ceil(max(-lo[0], hi[0]) / step)) if lo[0] < 0 < hi[0] else 0
    if nx:
        xs = np.arange(-nx, nx + 1) * step
        if xs[0] < lo[0] - step or xs[-1] > hi[0] + step:
            xs = xs[(xs >= lo[0] - step) & (xs <= hi[0] + step)]
    else:
        xs = np.arange(lo[0], hi[0] + step, step)
    ys, zs = np.arange(lo[1], hi[1] + step, step), np.arange(lo[2], hi[2] + step, step)
    n = (len(xs), len(ys), len(zs))
    pts = np.stack(np.meshgrid(xs, ys, zs, indexing="ij"), -1)
    d = f(pts.reshape(-1, 3)).reshape(n)
    cells = np.zeros(np.array(n) - 1, int) - 1
    s = d < 0
    c = np.zeros(np.array(n) - 1, int)
    total = np.zeros(tuple(np.array(n) - 1) + (3,))
    many = np.zeros(np.array(n) - 1)
    corner = [(i, j, k) for i in (0, 1) for j in (0, 1) for k in (0, 1)]

    def at(a, o):
        return a[o[0]:n[0] - 1 + o[0], o[1]:n[1] - 1 + o[1], o[2]:n[2] - 1 + o[2]]
    for o in corner:
        c += at(s, o)
    for o in corner:
        for ax in range(3):
            if o[ax] == 0:
                q = list(o)
                q[ax] = 1
                a, b = at(d, o), at(d, q)
                x = (a < 0) != (b < 0)
                t = np.where(x, a / np.where(a == b, 1, a - b), 0)[..., None]
                total += np.where(x[..., None], at(pts, o) * (1 - t) + at(pts, q) * t, 0)
                many += x
    use = (c > 0) & (c < 8)
    cells[use] = np.arange(use.sum())
    v = total[use] / many[use][:, None]
    for _ in range(3):  # onto the exact surface
        v = v - np.clip(f(v), -step, step)[:, None] * grad(f, v)
    quads = []
    for ax in range(3):
        u, w = (ax + 1) % 3, (ax + 2) % 3
        i = np.argwhere(np.diff(s, axis=ax))
        i = i[(i[:, u] > 0) & (i[:, w] > 0)]
        q = []
        for du, dw in ((0, 0), (-1, 0), (-1, -1), (0, -1)):
            j = i.copy()
            j[:, u] += du
            j[:, w] += dw
            q.append(cells[j[:, 0], j[:, 1], j[:, 2]])
        quads.append(np.stack(q, 1))
    q = np.concatenate(quads)
    q = q[(q >= 0).all(1)]
    # The shorter diagonal of every field.
    p = v[q]
    a = np.linalg.norm(p[:, 0] - p[:, 2], axis=1) <= np.linalg.norm(p[:, 1] - p[:, 3], axis=1)
    tri = np.concatenate([q[a][:, [0, 1, 2]], q[a][:, [0, 2, 3]], q[~a][:, [0, 1, 3]], q[~a][:, [1, 2, 3]]])
    m = grad(f, v)
    face = np.cross(v[tri[:, 1]] - v[tri[:, 0]], v[tri[:, 2]] - v[tri[:, 0]])
    turn = (face * m[tri].sum(1)).sum(1) < 0
    tri[turn] = tri[turn][:, ::-1]
    return v, m, tri


def thin(v, t, slack):
    """Takes corners away as long as the shape stays within about `slack` metres of what it was (edges are drawn
    together, the cheapest first). Flat places end up with few triangles, tight curves keep theirs."""
    v = [np.array(q) for q in v]
    faces = [list(q) for q in t]
    round_ = [set() for _ in v]
    quad = [np.zeros((4, 4)) for _ in v]

    def normal(f, i=None, p=None):
        a, b, c = [p if j == i else v[j] for j in f]
        return np.cross(b - a, c - a)
    for k, f in enumerate(faces):
        n = normal(f)
        size = np.linalg.norm(n)
        if size < 1e-14:
            continue
        n = n / size
        e = np.append(n, -n @ v[f[0]])
        for i in f:
            round_[i].add(k)
            quad[i] += np.outer(e, e)
    stamp = [0] * len(v)
    heap = []

    def offer(i, j):
        q = quad[i] + quad[j]
        best = None
        spots = [(v[i] + v[j]) / 2, v[i], v[j]]
        try:
            if abs(np.linalg.det(q[:3, :3])) > 1e-4:
                x = np.linalg.solve(q[:3, :3], -q[:3, 3])
                if np.linalg.norm(x - spots[0]) < np.linalg.norm(v[i] - v[j]):
                    spots.insert(0, x)
        except np.linalg.LinAlgError:
            pass
        for p in spots:
            h = np.append(p, 1)
            cost = h @ q @ h
            if best is None or cost < best[0]:
                best = (cost, p)
        long = np.linalg.norm(v[i] - v[j])
        heapq.heappush(heap, (max(best[0], 0) + 1e-3 * slack * long, i, j, stamp[i], stamp[j], tuple(best[1])))
    for i, j in {tuple(sorted((f[a], f[a - 1]))) for f in faces for a in range(3)}:
        offer(i, j)
    alive = [True] * len(faces)
    limit = slack * slack
    while heap:
        cost, i, j, si, sj, p = heapq.heappop(heap)
        if cost > limit:
            break
        if stamp[i] != si or stamp[j] != sj:
            continue
        p = np.array(p)
        ni = {x for k in round_[i] for x in faces[k]} - {i}
        nj = {x for k in round_[j] for x in faces[k]} - {j}
        if j not in ni or len(ni & nj) != 2:
            continue
        both_ = round_[i] & round_[j]
        ok = True
        for a, others in ((i, round_[i] - both_), (j, round_[j] - both_)):
            for k in others:
                n0, n1 = normal(faces[k]), normal(faces[k], a, p)
                if n0 @ n1 < 0.55 * np.linalg.norm(n0) * np.linalg.norm(n1) or np.linalg.norm(n1) < 1e-10:
                    ok = False
        if not ok:
            continue
        for k in both_:
            alive[k] = False
            for x in faces[k]:
                round_[x].discard(k)
        for k in round_[j]:
            faces[k] = [i if x == j else x for x in faces[k]]
        round_[i] |= round_[j]
        round_[j] = set()
        v[i] = p
        quad[i] = quad[i] + quad[j]
        stamp[i] += 1
        stamp[j] = -1
        for x in {x for k in round_[i] for x in faces[k]} - {i}:
            offer(i, x)
    t = np.array([f for f, a in zip(faces, alive) if a])
    return np.array(v), t


def paint(hexa, glow=0.0):
    """The same bend as RoundKit.paint: the colour about as it is seen. Alpha under 1 = it shines by itself."""
    c = [int(hexa[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    return V(c[0] ** 1.5, c[1] ** 1.5, c[2] ** 1.5, 1.0 - glow)

def ease(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mesh_of(parts, reach=(0.05, 0.12), dark=0.48, slack=0.004):
    """[corners, normals, colours, triangles, part of every corner] of [shape, low, high, net width, colour, ...] rows.
    A colour may be a function of the points and normals."""
    fs = [q[0] for q in parts]
    P, N, C, T, K = [], [], [], [], []
    first = 0

    def whole(p):
        return np.min([f(p) for f in fs], axis=0)
    for i, row in enumerate(parts):
        f, lo, hi, step, color = row[:5]
        v, n, t = skin(f, lo, hi, step)
        v, t = thin(v, t, slack if step > 0.07 else min(slack, 0.25 * step))  # small things keep their shape
        v = v - np.clip(f(v), -step, step)[:, None] * grad(f, v)
        n = grad(f, v)
        # What lies well inside another part is never seen (looked at in seven places of every triangle).
        if len(parts) > 1:
            q = v[t]
            looks = np.stack([q[:, 0], q[:, 1], q[:, 2], q.mean(1), q[:, :2].mean(1), q[:, 1:].mean(1), q[:, ::2].mean(1)], 1)
            deep = np.min([g(looks.reshape(-1, 3)) for j, g in enumerate(fs) if j != i], axis=0).reshape(-1, 7) < -0.010
            t = t[~deep.all(1)]
        used = np.unique(t)
        new = np.zeros(len(v), int)
        new[used] = np.arange(len(used))
        v, n, t = v[used], n[used], new[t]
        near = np.ones(len(v))
        for s in reach:
            near *= 0.45 + 0.55 * np.clip(whole(v + n * s) / s, 0, 1)
        shade = np.clip(1 - dark + dark * near, 0, 1) * (0.92 + 0.10 * n[:, 1])
        c = color(v, n) if callable(color) else np.tile(color, (len(v), 1))
        lit = c[:, 3] < 0.99
        s = np.where(lit, 1.0, shade)
        c[:, :3] *= s[:, None]
        c[:, 2] *= 0.92 + 0.08 * s  # the shade is warm, not grey
        P.append(v), N.append(n), C.append(np.clip(c, 0, 1)), T.append(t + first), K.append(np.full(len(v), i))
        first += len(v)
    return [np.concatenate(a) for a in (P, N, C, T, K)]


class Glb:
    """Collects numbers and writes them as one .glb file."""

    def __init__(self):
        self.views, self.access, self.data = [], [], bytearray()

    def raw(self, b, view=None):
        while len(self.data) % 4:
            self.data.append(0)
        self.views.append({"buffer": 0, "byteOffset": len(self.data), "byteLength": len(b), **(view or {})})
        self.data.extend(b)
        return len(self.views) - 1

    def add(self, a, kind, comp, target=34962, bounds=False):
        acc = {"bufferView": self.raw(a.tobytes(), {"target": target}), "componentType": comp, "count": len(a), "type": kind}
        if bounds:
            acc["min"], acc["max"] = a.min(0).tolist(), a.max(0).tolist()
        self.access.append(acc)
        return len(self.access) - 1

    def surface(self, p, n, c, tri, more=None):
        return {"attributes": {"POSITION": self.add(p.astype("<f4"), "VEC3", 5126, bounds=True), "NORMAL": self.add(n.astype("<f4"), "VEC3", 5126),
                               "COLOR_0": self.add(c.astype("<f4"), "VEC4", 5126), **(more or {})},
                "indices": self.add(tri.astype("<u4").reshape(-1), "SCALAR", 5125, 34963), "material": 0}

    def write(self, path, doc):
        while len(self.data) % 4:
            self.data.append(0)
        doc = {"asset": {"version": "2.0", "generator": "Project Outpost tools/art_sample"}, "scene": 0,
               "materials": [{"name": "soft", "pbrMetallicRoughness": {"metallicFactor": 0.0, "roughnessFactor": 1.0}}],
               **doc, "accessors": self.access, "bufferViews": self.views, "buffers": [{"byteLength": len(self.data)}]}
        text = json.dumps(doc, separators=(",", ":")).encode()
        text += b" " * (-len(text) % 4)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "wb") as f:
            f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(text) + len(self.data)))
            f.write(struct.pack("<II", len(text), 0x4E4F534A) + text + struct.pack("<II", len(self.data), 0x004E4942) + bytes(self.data))
