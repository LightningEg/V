"""Baked ambient occlusion: per-face occlusion by ray casting against the model itself and the ground plane.

Zero runtime cost: the result only chooses which palette shade (base / _dk / _dk2) a face samples.
"""
import numpy as np
import palette as P


def _hemisphere(n_rays, seed=7):
    rng = np.random.default_rng(seed)
    u, v = rng.random(n_rays), rng.random(n_rays)
    r, th = np.sqrt(u), 2 * np.pi * v                     # cosine-weighted
    return np.stack([r * np.cos(th), r * np.sin(th), np.sqrt(1 - u)], -1)


def _frames(n):
    a = np.where(np.abs(n[:, 0:1]) < 0.9, np.array([[1.0, 0, 0]]), np.array([[0, 1.0, 0]]))
    t = np.cross(n, a)
    t /= np.linalg.norm(t, axis=1, keepdims=True)
    b = np.cross(n, t)
    return t, b


def occlusion(tris, n_rays=32, max_dist=1.2, ground=True, chunk=4096):
    """Fraction (0..1) of cosine-weighted hemisphere rays from each face centroid that hit geometry within max_dist."""
    tris = np.asarray(tris, float)
    e1 = tris[:, 1] - tris[:, 0]
    e2 = tris[:, 2] - tris[:, 0]
    n = np.cross(e1, e2)
    ln = np.linalg.norm(n, axis=1, keepdims=True)
    n = n / np.maximum(ln, 1e-12)
    c = tris.mean(1) + n * 0.004
    t, b = _frames(n)
    H = _hemisphere(n_rays)
    dirs = (H[None, :, 0:1] * t[:, None] + H[None, :, 1:2] * b[:, None] + H[None, :, 2:3] * n[:, None])
    O = np.repeat(c, n_rays, 0)
    D = dirs.reshape(-1, 3)
    hit = np.zeros(len(O), bool)
    v0, E1, E2 = tris[:, 0], e1, e2
    for s in range(0, len(O), chunk):
        o, d = O[s:s + chunk], D[s:s + chunk]
        p = np.cross(d[:, None, :], E2[None])                       # R x T
        det = (E1[None] * p).sum(-1)
        ok = np.abs(det) > 1e-9
        inv = np.where(ok, 1.0 / np.where(ok, det, 1), 0)
        tv = o[:, None, :] - v0[None]
        u = (tv * p).sum(-1) * inv
        q = np.cross(tv, E1[None])
        v = (d[:, None, :] * q).sum(-1) * inv
        tt = (E2[None] * q).sum(-1) * inv
        h = ok & (u >= 0) & (v >= 0) & (u + v <= 1) & (tt > 1e-4) & (tt < max_dist)
        hit[s:s + chunk] = h.any(1)
    if ground:
        with np.errstate(divide="ignore", invalid="ignore"):
            tg = -O[:, 1] / D[:, 1]
        hit |= (D[:, 1] < -1e-6) & (tg > 0) & (tg < max_dist)
    return hit.reshape(-1, n_rays).mean(1)


def shade_names(names, occ, t1=0.38, t2=0.62, skip=P.NO_SHADE):
    out = []
    for nm, o in zip(names, occ):
        if nm in skip:
            out.append(nm)
        else:
            out.append(P.shade(nm, 2 if o >= t2 else (1 if o >= t1 else 0)))
    return out


def smooth_flat_groups(tris, names, occ):
    """Average occlusion over connected, coplanar, same-colour triangles (area-weighted) so a quad never gets two
    different shades split along its diagonal."""
    tris = np.asarray(tris, float)
    n = len(tris)
    e1 = tris[:, 1] - tris[:, 0]
    e2 = tris[:, 2] - tris[:, 0]
    cr = np.cross(e1, e2)
    area = np.linalg.norm(cr, axis=1) / 2
    nrm = cr / np.maximum(np.linalg.norm(cr, axis=1, keepdims=True), 1e-12)
    plane = np.round(np.c_[nrm, (nrm * tris[:, 0]).sum(1)] * [50, 50, 50, 100]).astype(int)
    parent = list(range(n))

    def find(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a
    owner = {}
    vk = np.round(tris * 1000).astype(np.int64)
    for i in range(n):
        key_base = (tuple(plane[i]), names[i])
        for v in vk[i]:
            k = key_base + (tuple(v),)
            if k in owner:
                ra, rb = find(owner[k]), find(i)
                if ra != rb:
                    parent[ra] = rb
            else:
                owner[k] = i
    roots = np.array([find(i) for i in range(n)])
    out = np.asarray(occ, float).copy()
    for r in np.unique(roots):
        m = roots == r
        if m.sum() > 1:
            out[m] = (occ[m] * area[m]).sum() / max(area[m].sum(), 1e-12)
    return out
