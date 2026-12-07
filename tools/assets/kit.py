"""Kit-bash helpers: load parts from CC0 source packs, recolour to the palette, transform, assemble, export.

Source packs are NOT committed; they are fetched by tools/assets/fetch_sources.sh into third_party/ (git-ignored),
and recorded in logs/04_ASSETS_PROVENANCE.md.
"""
import glob, os
import numpy as np
import palette as P
from gltf_io import Doc, baked_triangles, GLBWriter, flat_prim, box_tris, quat_axis_angle, quat_to_mat

SRC = os.environ.get("OUTPOST_SOURCES", os.path.join(os.path.dirname(__file__), "third_party"))
PACKS = {"hex": "KayKit-Medieval-Hexagon-Pack-1.0", "city": "KayKit-City-Builder-Bits-1.0",
         "adv": "KayKit-Character-Pack-Adventures-1.0"}
_cache = {}

# default recolour set for buildings/props: everything except skin tones, Blight and emissive yellow
BUILD_SET = [n for n in P.BASE_NAMES if not n.startswith("skin") and n not in
             ("blight_purple", "blight_glow", "lamp_yellow", "snow", "ink", "housing_red", "military_olive",
              "storage_bluegrey", "water")]


def find(pack, name):
    hits = glob.glob(os.path.join(SRC, PACKS[pack], "**", "gltf", "**", name + ".gltf"), recursive=True)
    hits += glob.glob(os.path.join(SRC, PACKS[pack], "**", "gltf", name + ".gltf"), recursive=True)
    if not hits:
        raise FileNotFoundError(f"{pack}:{name}")
    return sorted(hits)[0]


class Part:
    """Triangles (world, metres), palette names per triangle, emissive flags; plus the source file used."""

    def __init__(self, tris, names, emissive=None, sources=()):
        self.tris = np.asarray(tris, float)
        self.names = list(names)
        self.emissive = np.zeros(len(self.tris), bool) if emissive is None else np.asarray(emissive, bool)
        self.sources = set(sources)

    @property
    def bounds(self):
        v = self.tris.reshape(-1, 3)
        return v.min(0), v.max(0)

    def copy(self):
        return Part(self.tris.copy(), list(self.names), self.emissive.copy(), self.sources)

    # --- transforms (all return self for chaining)
    def ground(self):
        """Centre in XZ, rest on y = 0."""
        mn, mx = self.bounds
        self.tris -= np.array([(mn[0] + mx[0]) / 2, mn[1], (mn[2] + mx[2]) / 2])
        return self

    def fit(self, size):
        """Non-uniform scale so the bounding box becomes size=(x,y,z) metres; None keeps that axis proportional."""
        mn, mx = self.bounds
        ext = np.maximum(mx - mn, 1e-9)
        known = [s / e for s, e in zip(size, ext) if s is not None]
        u = float(np.mean(known))
        f = np.array([s / e if s is not None else u for s, e in zip(size, ext)])
        c = np.array([(mn[0] + mx[0]) / 2, mn[1], (mn[2] + mx[2]) / 2])
        self.tris = (self.tris - c) * f + c
        if np.prod(f) < 0:
            self.tris = self.tris[:, ::-1]
        return self

    def rot(self, axis, deg):
        R = quat_to_mat(quat_axis_angle(axis, deg))
        self.tris = self.tris @ R.T
        return self

    def at(self, x=0.0, y=0.0, z=0.0):
        self.tris += np.array([x, y, z])
        return self

    def paint(self, mapping=None, force=None, emissive_names=("lamp_yellow", "blight_glow")):
        """mapping: {old_palette_name: new_palette_name}; force: one palette name for every triangle."""
        if force:
            self.names = [force] * len(self.names)
        elif mapping:
            self.names = [mapping.get(n, n) for n in self.names]
        self.emissive = np.array([n in emissive_names for n in self.names], bool)
        return self

    def paint_where(self, pred, name):
        """Repaint triangles whose centroid satisfies pred(centroid[N,3]) -> bool[N]."""
        sel = pred(self.tris.mean(axis=1))
        for i in np.nonzero(sel)[0]:
            self.names[i] = name
        self.emissive = np.array([n in ("lamp_yellow", "blight_glow") for n in self.names], bool)
        return self


def load(pack, model, nodes=None, allowed=None, overrides=None):
    """Load a source model, bake it, and recolour each triangle to the nearest allowed palette colour.
    overrides: list of (src_rgb_predicate(rgb[N,3]) -> bool[N], palette_name) applied after the nearest match."""
    path = find(pack, model)
    if path not in _cache:
        _cache[path] = Doc(path)
    doc = _cache[path]
    parts = baked_triangles(doc, skip=(lambda n: n not in nodes) if nodes else (lambda n: False))
    tris = np.concatenate([t for t, _ in parts])
    rgb = np.concatenate([c for _, c in parts])
    names = P.nearest(rgb, allowed or BUILD_SET)
    for pred, name in (overrides or []):
        m = pred(rgb)
        names = [name if mm else n for n, mm in zip(names, m)]
    return Part(tris, names, sources=[os.path.relpath(path, SRC)])


def box(cmin, cmax, name):
    t = box_tris(cmin, cmax)
    return Part(t, [name] * len(t))


def merge(parts):
    return Part(np.concatenate([p.tris for p in parts]), sum([p.names for p in parts], []),
                np.concatenate([p.emissive for p in parts]), set().union(*[p.sources for p in parts]))


def bake(part, max_dist=1.2, context=None):
    """Bake AO into the part's face colours (context: extra triangles that occlude but are not shaded)."""
    import ao
    occ = ao.occlusion(part.tris if context is None else np.concatenate([part.tris, context]), max_dist=max_dist)
    occ = ao.smooth_flat_groups(part.tris, part.names, occ[:len(part.tris)])
    part.names = ao.shade_names(part.names, occ)
    return part


def _prims(part):
    uvs = np.stack([P.uv(n) for n in part.names])
    prims = []
    for em in (False, True):
        sel = part.emissive == em
        if sel.any():
            prims.append(flat_prim(part.tris[sel], uvs[sel], emissive=em))
    return prims


def shadow_skirt(rects, steps=((0.0, 0.004), (0.12, 0.008), (0.24, 0.012))):
    """Stepped contact shadow: stacked translucent rectangles (each step shrinks inward), drawn with `shadow`."""
    tris = []
    for (x0, z0, x1, z1) in rects:
        for inset, y in steps:
            a, b, c, d = (x0 + inset, y, z0 + inset), (x1 - inset, y, z0 + inset), (x1 - inset, y, z1 - inset), \
                         (x0 + inset, y, z1 - inset)
            tris += [[a, d, c], [a, c, b]]
    return np.array(tris, float)


def export_static(path, name, part, markers=None, colonly=None, atlas=None, children=None, shadow=None):
    """One mesh node `name` (palette + palette_emissive primitives), a `<name>-colonly` box child, marker empties.
    children: [(node_name, Part with tris relative to pivot, pivot xyz)] e.g. a spinning saw blade.
    shadow: triangles for the contact-shadow skirt (material `shadow`)."""
    w = GLBWriter(atlas)
    prims = _prims(part)
    if shadow is not None:
        prims.append(flat_prim(shadow, np.tile(P.uv("ink"), (len(shadow), 1)), material="shadow"))
    root = w.node(name, mesh=w.mesh(name, prims))
    for cname, cpart, pivot in (children or []):
        w.node(cname, parent=root, mesh=w.mesh(cname, _prims(cpart)), translation=[float(x) for x in pivot])
    if colonly is not None:
        cmin, cmax = colonly
        bt = box_tris(cmin, cmax)
        w.node(name + "-colonly", parent=root,
               mesh=w.mesh(name + "-colonly", [flat_prim(bt, np.tile(P.uv("concrete"), (len(bt), 1)))]))
    for mname, pos in (markers or {}).items():
        w.node(mname, parent=root, translation=[float(x) for x in pos])
    w.save(path)
    return len(part.tris) + sum(len(c[1].tris) for c in (children or [])) + (0 if shadow is None else len(shadow))
