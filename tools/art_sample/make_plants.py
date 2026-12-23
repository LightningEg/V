#!/usr/bin/env python3
"""ART SAMPLE: draws rounded trees, bushes, stones and grass, each one mesh with its colours and soft shade in it.

    python3 tools/art_sample/make_plants.py            (needs numpy; writes assets/models/sample/plants/*.glb)
"""
import os

import numpy as np

from soft_shapes import OUT, Glb, V, ball, block, ease, join, limb, mesh_of, paint


def leaves(low, high, y0, y1, sun="#f0e08a"):
    """Dark and cool below, light above, and a little warmer where the sun comes from."""
    a, b, s = paint(low), paint(high), paint(sun)

    def f(p, n):
        t = ease(y0, y1, p[:, 1])[:, None]
        c = a * (1 - t) + b * t
        w = 0.22 * np.clip(n @ (V(0.45, 0.75, 0.48)), 0, 1)[:, None] ** 2
        c = c * (1 - w) + s * w
        c[:, 3] = 1
        return c
    return f


def skirt(y, wide, tall, tip, salt):
    """One tier of a fir: a soft cone whose edge hangs down in seven tongues."""
    def f(p):
        a = np.arctan2(p[:, 2], p[:, 0])
        r = np.hypot(p[:, 0], p[:, 2])
        edge = 1 + 0.10 * np.cos(7 * a + salt) + 0.05 * np.cos(3 * a + salt * 2)
        h = np.clip((p[:, 1] - y) / tall, 0, 1)
        want = (wide * (1 - h) ** 1.15 + tip * h) * edge
        side = (r - want) * 0.72
        under = (y - 0.10 * wide * np.clip(r / wide, 0, 1) ** 2 * edge) - p[:, 1]
        top = p[:, 1] - (y + tall)
        k = 0.10
        d = side
        for e in (under, top):
            q = np.clip(0.5 - 0.5 * (e - d) / k, 0, 1)
            d = e * (1 - q) + d * q + k * q * (1 - q)
        return d
    return f


BARK = paint("#7a5236")


def fir(salt, tall=3.1, wide=0.98):
    top = join(0.05, skirt(0.62, wide, 1.25, 0.18, salt), skirt(1.28, wide * 0.80, 1.05, 0.14, salt + 1.7), skirt(1.88, wide * 0.58, tall - 1.88, 0.05, salt + 3.1))
    return [[top, (-1.2, 0.35, -1.2), (1.2, tall + 0.1, 1.2), 0.11, leaves("#2f6b4a", "#8cc063", 0.6, tall)],
            [limb((0, 0.0, 0), (0, 0.8, 0), 0.17, 0.12), (-0.2, -0.05, -0.2), (0.2, 0.9, 0.2), 0.10, BARK]]


def crown(balls, k, low, high, trunk, step=0.16):
    ys = [c[1] for c, r in balls]
    f = join(k, *[ball(c, r) for c, r in balls])
    y0, y1 = min(ys) - 0.4, max(ys) + 0.55
    return [[f, (-1.4, 0.2, -1.4), (1.4, 3.4, 1.4), step, leaves(low, high, y0, y1)], *trunk]


def broad(salt):
    if salt == 0:
        balls = [((0, 1.95, 0), 0.80), ((-0.55, 1.62, 0.18), 0.52), ((0.55, 1.70, 0.12), 0.55), ((0.10, 1.60, 0.52), 0.50), ((0.02, 1.75, -0.55), 0.52), ((0.12, 2.48, -0.03), 0.52)]
        low, high = "#457a3a", "#a3c257"
    else:
        balls = [((0.02, 1.80, 0), 0.70), ((-0.42, 1.50, 0.25), 0.50), ((0.48, 1.55, -0.12), 0.50), ((-0.12, 2.28, 0.05), 0.48), ((0.05, 1.45, 0.45), 0.40)]
        low, high = "#5c8436", "#c6bf52"
    trunk = [[join(0.08, limb((0, 0, 0), (0, 1.3, 0), 0.17, 0.12), limb((0, 0.85, 0), (0.33, 1.35, 0.05), 0.08, 0.07)), (-0.25, -0.05, -0.25), (0.5, 1.5, 0.25), 0.10, BARK]]
    return crown(balls, 0.10, low, high, trunk)


def bush(berries):
    balls = [((0, 0.30, 0), (0.42, 0.40, 0.42)), ((-0.32, 0.20, 0.14), 0.29), ((0.31, 0.21, 0.13), 0.31), ((0.05, 0.20, -0.30), 0.31), ((0.02, 0.18, 0.34), 0.26)]
    out = [[join(0.06, *[ball(c, r) for c, r in balls]), (-0.7, 0.0, -0.7), (0.7, 0.8, 0.75), 0.09, leaves("#386b40", "#86b056", 0.0, 0.75)]]
    if berries:
        f = out[0][0]
        for i in range(9):
            a, up = 2.4 * i, 0.30 + 0.60 * ((i * 0.37) % 1.0)
            d = V(np.cos(a) * np.cos(up), np.sin(up), np.sin(a) * np.cos(up))
            t = 0.0
            o = V(0, 0.22, 0)
            for _ in range(24):
                t += -float(f((o + d * t)[None])[0])
            c = o + d * (t + 0.02)
            out.append([ball(c, 0.062), c - 0.062, c + 0.062, 0.066, paint("#d8405c")])
    return out


def stone(kind):
    if kind == 0:
        f = join(0.14, block((0, 0.18, 0), (0.48, 0.33, 0.37), 0.21, 0.35, 0.12), block((0.36, 0.08, 0.20), (0.24, 0.20, 0.22), 0.15, -0.6, -0.1))
    else:
        f = join(0.05, block((0, 0.15, 0), (0.30, 0.20, 0.25), 0.12, 0.7, 0.1), ball((-0.26, 0.08, 0.12), (0.15, 0.13, 0.14)))

    def tone(p, n):
        moss = np.clip(n[:, 1] * 1.6 - 0.85, 0, 1)[:, None] * 0.22
        c = paint("#b3ab9b") * (1 - moss) + paint("#8fa35a") * moss
        return c * (0.90 + 0.10 * ease(0, 0.4, p[:, 1])[:, None]) * V(1, 1, 1, 0) + V(0, 0, 0, 1)
    return [[f, (-0.7, 0.0, -0.7), (0.75, 0.75, 0.7), 0.08, tone]]


def grass():
    """Nine soft blades that bend outwards; two-sided by drawing each as a thin fold."""
    p, n, c, t = [], [], [], []
    lo, hi = paint("#5f8a3a"), paint("#b9cf62")
    for i in range(7):
        a = i * 2.4
        out = 0.03 + 0.022 * i
        d, s = V(np.cos(a), 0, np.sin(a)), V(-np.sin(a), 0, np.cos(a))
        tall = 0.30 - 0.022 * i
        rows = [(d * out, 0.035), (d * (out + 0.05) + V(0, tall * 0.6, 0), 0.030), (d * (out + 0.13) + V(0, tall, 0), 0.004)]
        base = len(p)
        for k, (m, w) in enumerate(rows):
            for e in (-1, 1):
                p.append(m + s * w * e)
                n.append((V(0, 1, 0) + d * 0.2) / 1.02)
                c.append(lo * (1 - k / 2) + hi * (k / 2))
        for k in range(2):
            q = base + k * 2
            t += [[q, q + 1, q + 3], [q, q + 3, q + 2]]
    return np.array(p), np.array(n), np.array(c), np.array(t)


def save(name, p, n, c, t):
    out = Glb()
    prim = out.surface(p, n, c, t)
    out.write(os.path.join(OUT, "plants", name + ".glb"), {"scenes": [{"nodes": [0], "name": name}], "nodes": [{"name": name, "mesh": 0}], "meshes": [{"name": name, "primitives": [prim]}]})
    print(name, len(t), "triangles", len(p), "corners", len(out.data) // 1024, "KB")


if __name__ == "__main__":
    for name, parts, reach in [("fir_a", fir(0.3), (0.18, 0.45)), ("fir_b", fir(2.0, 2.6, 0.86), (0.18, 0.45)), ("broad_a", broad(0), (0.2, 0.5)), ("broad_b", broad(1), (0.2, 0.5)),
                               ("bush", bush(False), (0.1, 0.25)), ("bush_berries", bush(True), (0.1, 0.25)), ("stone_a", stone(0), (0.1, 0.25)), ("stone_b", stone(1), (0.08, 0.2))]:
        save(name, *mesh_of(parts, reach, 0.55, {'f': 0.085, 'b': 0.05, 's': 0.025}[name[0]] if name[:4] != 'bush' else 0.03)[:4])
    save("grass", *grass())
