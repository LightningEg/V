"""Tiny software renderer for contact sheets (numpy). Orthographic game camera: from +Z, 45 degrees above.

render(tris, rgb, emissive, size, half_extent, center) -> PIL.Image
Flat shading, one sun with a shadow map, ground plane at y = 0. Good enough to judge silhouettes,
colour coding and readability; it is not a substitute for the in-engine look.
"""
import numpy as np
from PIL import Image

BG = np.array([196, 199, 194], float)
GROUND = np.array([170, 168, 158], float)
SUN = np.array([-0.45, 1.0, 0.55]); SUN /= np.linalg.norm(SUN)


def _basis(pitch_deg=45.0, yaw_deg=0.0):
    p, y = np.radians(pitch_deg), np.radians(yaw_deg)
    f = np.array([-np.sin(y) * np.cos(p), -np.sin(p), -np.cos(y) * np.cos(p)])  # looking from +Z toward -Z, down
    r = np.array([np.cos(y), 0.0, -np.sin(y)])
    u = np.cross(r, f)
    return r, u / np.linalg.norm(u), f


def _raster(scr, depth_vals, W, H, attrs=None):
    """scr: [N,3,2] pixel coords; depth_vals: [N,3]; returns zbuf and triangle-id buffer and bary buffer."""
    zb = np.full((H, W), np.inf)
    tid = np.full((H, W), -1, np.int64)
    bary = np.zeros((H, W, 3))
    for i in range(len(scr)):
        (x0, y0), (x1, y1), (x2, y2) = scr[i]
        area = (x1 - x0) * (y2 - y0) - (x2 - x0) * (y1 - y0)
        if abs(area) < 1e-9:
            continue
        xmin, xmax = int(max(np.floor(min(x0, x1, x2)), 0)), int(min(np.ceil(max(x0, x1, x2)), W - 1))
        ymin, ymax = int(max(np.floor(min(y0, y1, y2)), 0)), int(min(np.ceil(max(y0, y1, y2)), H - 1))
        if xmin > xmax or ymin > ymax:
            continue
        xs, ys = np.meshgrid(np.arange(xmin, xmax + 1) + 0.5, np.arange(ymin, ymax + 1) + 0.5)
        w0 = ((x1 - xs) * (y2 - ys) - (x2 - xs) * (y1 - ys)) / area
        w1 = ((x2 - xs) * (y0 - ys) - (x0 - xs) * (y2 - ys)) / area
        w2 = 1 - w0 - w1
        inside = (w0 >= -1e-6) & (w1 >= -1e-6) & (w2 >= -1e-6)
        if not inside.any():
            continue
        z = w0 * depth_vals[i, 0] + w1 * depth_vals[i, 1] + w2 * depth_vals[i, 2]
        sub = zb[ymin:ymax + 1, xmin:xmax + 1]
        upd = inside & (z < sub)
        sub[upd] = z[upd]
        tid[ymin:ymax + 1, xmin:xmax + 1][upd] = i
        b = bary[ymin:ymax + 1, xmin:xmax + 1]
        b[upd] = np.stack([w0, w1, w2], -1)[upd]
    return zb, tid, bary


def render(tris, rgb, emissive=None, size=512, half_extent=3.0, center=(0, 1, 0), pitch=45.0, yaw=0.0,
           ss=2, ground=True, bg=BG, alpha=None):
    tris = np.asarray(tris, float)
    rgb = np.asarray(rgb, float)
    overlay = None
    if alpha is not None:
        alpha = np.asarray(alpha, float)
        tr = alpha < 0.999
        if tr.any():
            overlay = (tris[tr], rgb[tr], alpha[tr])
            tris, rgb = tris[~tr], rgb[~tr]
            emissive = None if emissive is None else np.asarray(emissive, bool)[~tr]
    emissive = np.zeros(len(tris), bool) if emissive is None else np.asarray(emissive, bool)
    if ground:
        g = half_extent * 3
        gq = np.array([[[-g, 0, -g], [-g, 0, g], [g, 0, g]], [[-g, 0, -g], [g, 0, g], [g, 0, -g]]]) - [0, 0.002, 0]
        gq[..., 0] += center[0]; gq[..., 2] += center[2]
        tris = np.concatenate([tris, gq]); rgb = np.concatenate([rgb, [GROUND, GROUND]])
        emissive = np.concatenate([emissive, [False, False]])
    W = H = size * ss
    r, u, f = _basis(pitch, yaw)
    c = np.asarray(center, float)
    rel = tris - c
    sx = (rel @ r) / half_extent * (W / 2) + W / 2
    sy = -(rel @ u) / half_extent * (H / 2) + H / 2
    zb, tid, bary = _raster(np.stack([sx, sy], -1), rel @ f, W, H)

    # shadow map from the sun
    ls = 1024 * ss
    lf = -SUN
    lr = np.cross(lf, [0, 1, 0]); lr /= np.linalg.norm(lr)
    lu = np.cross(lr, lf)
    ext = half_extent * 2.2
    lx = (rel @ lr) / ext * (ls / 2) + ls / 2
    ly = -(rel @ lu) / ext * (ls / 2) + ls / 2
    szb, _, _ = _raster(np.stack([lx, ly], -1), rel @ lf, ls, ls)

    img = np.tile(bg, (H, W, 1)).astype(float)
    m = tid >= 0
    t = tid[m]
    b = bary[m]
    wp = (rel[t] * b[:, :, None]).sum(1)                       # world pos (relative) per pixel
    px = ((wp @ lr) / ext * (ls / 2) + ls / 2).astype(int).clip(0, ls - 1)
    py = (-(wp @ lu) / ext * (ls / 2) + ls / 2).astype(int).clip(0, ls - 1)
    lit = (wp @ lf) <= szb[py, px] + 0.03 * half_extent / 3
    e1 = tris[:, 1] - tris[:, 0]; e2 = tris[:, 2] - tris[:, 0]
    nrm = np.cross(e1, e2); nrm /= np.maximum(np.linalg.norm(nrm, axis=1, keepdims=True), 1e-12)
    flip = (nrm @ f) > 0
    nrm[flip] *= -1
    ndl = np.clip(nrm[t] @ SUN, 0, 1)
    shade = 0.52 + 0.55 * ndl * lit
    col = rgb[t] * shade[:, None]
    em = emissive[t]
    col[em] = rgb[t][em] * 1.08
    img[m] = col
    if overlay is not None:   # translucent overlays (contact shadows, light pools): depth-tested, no depth write
        ot, oc, oa = overlay
        orel = ot - c
        osx = (orel @ r) / half_extent * (W / 2) + W / 2
        osy = -(orel @ u) / half_extent * (H / 2) + H / 2
        for k in range(len(ot)):
            z1, t1, _ = _raster(np.stack([osx[k:k + 1], osy[k:k + 1]], -1), orel[k:k + 1] @ f, W, H)
            cov = (t1 >= 0) & (z1 <= zb + 1e-3)
            img[cov] = img[cov] * (1 - oa[k]) + oc[k] * oa[k]
    out = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8))
    return out.resize((size, size), Image.LANCZOS) if ss > 1 else out
