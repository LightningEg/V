"""Architecture kit for Outpost buildings: original low-poly parts (planks, windows, doors, gable roofs, chimneys,
barrels, planters...) in the palette, plus helpers to finish a building file (AO, contact shadow, markers).

Front of every building faces +Z (toward the camera). All sizes in metres. Every part is a kit.Part.
"""
import os
import numpy as np
import kit
from kit import box, merge
import gen_sawmill as saw   # reuses lean_to, ground_patch, chips, octa, string_lights, log, planks, engine_block

lean_to, ground_patch, chips, octa, string_lights = saw.lean_to, saw.ground_patch, saw.chips, saw.octa, saw.string_lights
log, planks_stack, engine_block = saw.log, saw.planks, saw.engine_block


def two_sided(part):
    """Duplicate triangles with reversed winding: for thin single panels (tarps, gable ends, decals)."""
    t = part.tris
    return kit.Part(np.concatenate([t, t[:, ::-1]]), part.names + part.names,
                    np.concatenate([part.emissive, part.emissive]), part.sources)


def tri_part(tris, name):
    t = np.asarray(tris, float)
    return two_sided(kit.Part(t, [name] * len(t)))


def plank_wall_x(x0, x1, z, y0, y1, n=None, thick=0.12, colors=("wood", "wood_light"), seed=0, gaps=0.025):
    """Horizontal planks along X (front/back walls), slight in/out jitter for a handmade look."""
    rng = np.random.default_rng(seed)
    n = n or max(2, int(round((y1 - y0) / 0.32)))
    h = (y1 - y0) / n
    parts = []
    for i in range(n):
        j = rng.uniform(-0.012, 0.012)
        parts.append(box((x0, y0 + i * h, z - thick / 2 + j), (x1, y0 + (i + 1) * h - gaps, z + thick / 2 + j),
                         colors[(i + seed) % len(colors)]))
    parts.append(box((x0 - 0.02, y0, z - thick / 2 - 0.01), (x1 + 0.02, y0 + 0.001, z + thick / 2 + 0.01), "wood_dark"))
    return merge(parts)


def plank_wall_z(z0, z1, x, y0, y1, n=None, thick=0.12, colors=("wood", "wood_light"), seed=0, gaps=0.025):
    rng = np.random.default_rng(seed + 7)
    n = n or max(2, int(round((y1 - y0) / 0.32)))
    h = (y1 - y0) / n
    parts = []
    for i in range(n):
        j = rng.uniform(-0.012, 0.012)
        parts.append(box((x - thick / 2 + j, y0 + i * h, z0), (x + thick / 2 + j, y0 + (i + 1) * h - gaps, z1),
                         colors[(i + seed + 1) % len(colors)]))
    return merge(parts)


def corner_posts(x0, x1, z0, z1, y0, y1, w=0.16, color="wood_dark"):
    return merge([box((x - w / 2, y0, z - w / 2), (x + w / 2, y1, z + w / 2), color) for x in (x0, x1) for z in (z0, z1)])


def window(cx, cy, z, w=0.7, h=0.6, lit=False, shutters=True, frame="cream"):
    """Window on a +Z facing wall: frame, glass (water, or emissive lamp-yellow when lit), sill, shutters."""
    f = 0.07
    glass = "lamp_yellow" if lit else "water"
    parts = [box((cx - w / 2 - f, cy - h / 2 - f, z), (cx + w / 2 + f, cy + h / 2 + f, z + 0.05), frame),
             box((cx - w / 2, cy - h / 2, z + 0.03), (cx + w / 2, cy + h / 2, z + 0.07), glass),
             box((cx - 0.02, cy - h / 2, z + 0.06), (cx + 0.02, cy + h / 2, z + 0.09), frame),
             box((cx - w / 2 - f - 0.04, cy - h / 2 - f - 0.06, z), (cx + w / 2 + f + 0.04, cy - h / 2 - f, z + 0.14),
                 "wood_dark")]
    if shutters:
        for s in (-1, 1):
            x = cx + s * (w / 2 + f + 0.13)
            parts.append(box((x - 0.12, cy - h / 2, z), (x + 0.12, cy + h / 2, z + 0.06), "olive"))
    p = merge(parts)
    p.paint()
    return p


def side_window(x, cy, cz, w=0.6, h=0.55, facing=1):
    """Window on a side wall (facing +X or -X)."""
    f = 0.07
    s = facing
    return merge([box(tuple(sorted((x, x + s * 0.05))[0:1]) + (cy - h / 2 - f, cz - w / 2 - f),
                      tuple(sorted((x, x + s * 0.05))[1:2]) + (cy + h / 2 + f, cz + w / 2 + f), "cream"),
                  box(tuple(sorted((x + s * 0.03, x + s * 0.07))[0:1]) + (cy - h / 2, cz - w / 2),
                      tuple(sorted((x + s * 0.03, x + s * 0.07))[1:2]) + (cy + h / 2, cz + w / 2), "water")])


def door(cx, z, w=0.8, h=1.75, color="wood_dark"):
    return merge([box((cx - w / 2 - 0.08, 0, z), (cx + w / 2 + 0.08, h + 0.08, z + 0.05), "wood"),
                  box((cx - w / 2, 0.02, z + 0.03), (cx + w / 2, h, z + 0.08), color),
                  box((cx + w / 2 - 0.16, h * 0.5, z + 0.07), (cx + w / 2 - 0.08, h * 0.5 + 0.06, z + 0.12), "rust_light")])


def step(cx, z, w=1.1, d=0.35, h=0.14, color="concrete_light"):
    return box((cx - w / 2, 0, z), (cx + w / 2, h, z + d), color)


def gable_roof(x0, x1, z0, z1, eave, ridge, over=0.25, strips=10, colors=("housing_red", "housing_red_lt"),
               gable_color="wood", ridge_color="housing_red_dk"):
    """Gable roof, ridge along X (slopes face the camera and the back): corrugated strips, gable-end planks, cap."""
    zc = (z0 + z1) / 2
    zf, zb = z1 + over, z0 - over
    slope = (ridge - eave) / (zc - z0)
    ef = eave - slope * over
    front = lean_to(x0 - over, x1 + over, zc, zf, ridge, ef, strips, colors, posts=False)
    back = lean_to(x0 - over, x1 + over, zb, zc, ef, ridge, strips, colors, posts=False)
    cap = box((x0 - over - 0.02, ridge - 0.02, zc - 0.12), (x1 + over + 0.02, ridge + 0.12, zc + 0.12), ridge_color)
    ends = [tri_part([[[x, eave, z0], [x, eave, z1], [x, ridge, zc]]], gable_color) for x in (x0 + 0.01, x1 - 0.01)]
    return merge([front, back, cap] + ends)


def chimney(x, z, y0, h, w=0.42, color="concrete", cap="concrete_dark"):
    """Returns (part, smoke point)."""
    return merge([box((x - w / 2, y0, z - w / 2), (x + w / 2, y0 + h, z + w / 2), color),
                  box((x - w / 2 - 0.05, y0 + h, z - w / 2 - 0.05), (x + w / 2 + 0.05, y0 + h + 0.1, z + w / 2 + 0.05),
                      cap)]), (x, y0 + h + 0.2, z)


def barrel(x, z, h=0.8, r=0.28, color="rust", band="concrete_dark", seg=8, lid="wood"):
    """Cheap octagonal barrel (~40 tris instead of the source pack's 240)."""
    a = np.linspace(0, 2 * np.pi, seg + 1)
    tris, names = [], []
    for i in range(seg):
        p0 = (x + np.cos(a[i]) * r, z + np.sin(a[i]) * r)
        p1 = (x + np.cos(a[i + 1]) * r, z + np.sin(a[i + 1]) * r)
        for y0, y1, c in ((0, h * 0.18, color), (h * 0.18, h * 0.24, band), (h * 0.24, h * 0.76, color),
                          (h * 0.76, h * 0.82, band), (h * 0.82, h, color)):
            q = [[p0[0], y0, p0[1]], [p1[0], y0, p1[1]], [p1[0], y1, p1[1]], [p0[0], y1, p0[1]]]
            tris += [[q[0], q[2], q[1]], [q[0], q[3], q[2]]]
            names += [c, c]
        tris.append([[x, h, z], [p1[0], h, p1[1]], [p0[0], h, p0[1]]])
        names.append(lid)
    return kit.Part(np.array(tris), names)


def crate(x, z, s=0.5, y=0.0, color="wood_light", band="wood"):
    return merge([box((x - s / 2, y, z - s / 2), (x + s / 2, y + s, z + s / 2), color),
                  box((x - s / 2 - 0.01, y + s * 0.42, z - s / 2 - 0.01), (x + s / 2 + 0.01, y + s * 0.58, z + s / 2 + 0.01),
                      band)])


def planter(x0, x1, z0, z1, crop="leaf", n=4, seed=0):
    """Raised bed: plank box with soil and little crop clumps (octahedra)."""
    rng = np.random.default_rng(seed)
    parts = [box((x0, 0, z0), (x1, 0.3, z1), "wood"), box((x0 + 0.06, 0.3, z0 + 0.06), (x1 - 0.06, 0.32, z1 - 0.06), "wood_dark")]
    for i in range(n):
        cx = x0 + (i + 0.5) * (x1 - x0) / n
        cz = (z0 + z1) / 2 + rng.uniform(-0.08, 0.08)
        parts.append(octa((cx, 0.45, cz), rng.uniform(0.1, 0.15), crop))
    return merge(parts)


def bedroll(x, z, along_x=True, color="sage", pillow="cream"):
    if along_x:
        return merge([box((x - 0.85, 0, z - 0.33), (x + 0.85, 0.12, z + 0.33), color),
                      box((x - 0.8, 0.12, z - 0.25), (x - 0.45, 0.2, z + 0.25), pillow)])
    return merge([box((x - 0.33, 0, z - 0.85), (x + 0.33, 0.12, z + 0.85), color),
                  box((x - 0.25, 0.12, z - 0.8), (x + 0.25, 0.2, z - 0.45), pillow)])


def campfire(x, z):
    """Stone ring + two logs + emissive flame (cozy, cheap). Returns (part, light point)."""
    parts = []
    for k in range(7):
        a = k / 7 * 2 * np.pi
        parts.append(box((x + np.cos(a) * 0.38 - 0.08, 0, z + np.sin(a) * 0.38 - 0.07),
                         (x + np.cos(a) * 0.38 + 0.08, 0.12, z + np.sin(a) * 0.38 + 0.07), "concrete"))
    parts.append(box((x - 0.3, 0.02, z - 0.06), (x + 0.3, 0.14, z + 0.06), "wood_dark"))
    parts.append(box((x - 0.06, 0.08, z - 0.3), (x + 0.06, 0.2, z + 0.3), "wood"))
    flame = merge([octa((x, 0.26, z), 0.14, "lamp_yellow"), octa((x + 0.06, 0.2, z - 0.04), 0.09, "rust_light")])
    flame.paint()
    p = merge(parts + [flame])
    return p, (x, 0.35, z)


def finish(path, name, body, markers, colonly, atlas, shadow_rects=(), ao_dist=1.2, children=None):
    """Bake AO, add contact-shadow skirt, export with markers and a -colonly box."""
    kit.bake(body, max_dist=ao_dist)
    return kit.export_static(path, name, body, markers=markers, colonly=colonly, atlas=atlas, children=children,
                             shadow=kit.shadow_skirt(list(shadow_rects)) if shadow_rects else None)


def site_frame(w, d, seed=0, wall_h=1.0):
    """Generic construction frame for a w x d metre plot: slab, corner posts, half-built plank walls, a scaffold
    tower, delivered planks and a tarp - reads as 'being built' for any building kind."""
    x0, x1, z0, z1 = -w / 2 + 0.15, w / 2 - 0.15, -d / 2 + 0.15, d / 2 - 0.15
    parts = [box((x0, 0, z0), (x1, 0.12, z1), "concrete_light"),
             corner_posts(x0 + 0.1, x1 - 0.1, z0 + 0.1, z1 - 0.1, 0.12, 1.9),
             plank_wall_x(x0 + 0.1, x1 - 0.1, z0 + 0.1, 0.12, 0.12 + wall_h, seed=seed),
             plank_wall_z(z0 + 0.1, z1 - 0.1, x0 + 0.1, 0.12, 0.12 + wall_h * 0.6, seed=seed + 1),
             box((x0 + 0.1, 1.8, z0 + 0.02), (x1 - 0.1, 1.9, z0 + 0.18), "wood_dark")]
    sx = x1 - 0.35
    parts += [box((sx + dx - 0.04, 0, z0 + 0.2 + dz - 0.04), (sx + dx + 0.04, 2.3, z0 + 0.2 + dz + 0.04), "concrete")
              for dx in (-0.3, 0.3) for dz in (0, 0.6)]
    parts.append(box((sx - 0.36, 1.25, z0 + 0.12), (sx + 0.36, 1.31, z0 + 0.88), "wood_light"))
    parts.append(planks_stack(x0 + 0.55, z1 - 0.45, 0.35).fit((0.45, 0.35, 0.9)))
    tx, tz = (x0 + x1) / 2 + 0.3, z1 - 0.4
    parts.append(tri_part([[[tx - 0.45, 0.02, tz + 0.3], [tx + 0.45, 0.02, tz + 0.3], [tx, 0.45, tz - 0.05]],
                           [[tx - 0.45, 0.02, tz + 0.3], [tx, 0.45, tz - 0.05], [tx - 0.4, 0.02, tz - 0.35]],
                           [[tx + 0.45, 0.02, tz + 0.3], [tx + 0.4, 0.02, tz - 0.35], [tx, 0.45, tz - 0.05]]], "cream"))
    parts.append(ground_patch(0, 0.2, min(w, d) * 0.45, "wood_light", 9, seed + 3, squash=0.8))
    return merge(parts)
