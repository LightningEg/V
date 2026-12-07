"""Minimal glTF 2.0 reader/writer for the Project Outpost asset pipeline (pure Python + numpy).

Reads .gltf (+ external .bin/.png) and .glb; writes .glb with the shared palette materials.
No Blender required, so the whole pipeline runs headless on any machine with Python 3 + numpy + Pillow.
"""
import base64, io, json, os, struct
import numpy as np
from PIL import Image

CT = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
NC = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


# ----------------------------------------------------------------------------- math
def quat_to_mat(q):
    x, y, z, w = q
    return np.array([
        [1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
        [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
        [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


def trs(t=(0, 0, 0), r=(0, 0, 0, 1), s=(1, 1, 1)):
    m = np.eye(4)
    m[:3, :3] = quat_to_mat(r) * np.asarray(s)[None, :]
    m[:3, 3] = t
    return m


def node_local(n):
    if "matrix" in n:
        return np.array(n["matrix"], dtype=float).reshape(4, 4).T
    return trs(n.get("translation", (0, 0, 0)), n.get("rotation", (0, 0, 0, 1)), n.get("scale", (1, 1, 1)))


def quat_axis_angle(axis, deg):
    a = np.radians(deg) / 2
    ax = np.asarray(axis, float)
    ax = ax / np.linalg.norm(ax)
    return np.array([*(ax * np.sin(a)), np.cos(a)])


def quat_mul(a, b):
    x1, y1, z1, w1 = a
    x2, y2, z2, w2 = b
    return np.array([w1 * x2 + x1 * w2 + y1 * z2 - z1 * y2,
                     w1 * y2 - x1 * z2 + y1 * w2 + z1 * x2,
                     w1 * z2 + x1 * y2 - y1 * x2 + z1 * w2,
                     w1 * w2 - x1 * x2 - y1 * y2 - z1 * z2])


# ----------------------------------------------------------------------------- reading
class Doc:
    """A loaded glTF file: raw json plus decoded accessors and images."""

    def __init__(self, path):
        self.path = path
        self.dir = os.path.dirname(path)
        if path.endswith(".glb"):
            b = open(path, "rb").read()
            _, _, ln = struct.unpack("<4sII", b[:12])
            off, self.bin = 12, None
            while off < ln:
                cl, ctp = struct.unpack("<II", b[off:off + 8])
                d = b[off + 8: off + 8 + cl]
                if ctp == 0x4E4F534A:
                    self.j = json.loads(d)
                else:
                    self.bin = d
                off += 8 + cl
            self.buffers = [self.bin]
        else:
            self.j = json.load(open(path))
            self.buffers = []
            for buf in self.j.get("buffers", []):
                uri = buf["uri"]
                if uri.startswith("data:"):
                    self.buffers.append(base64.b64decode(uri.split(",", 1)[1]))
                else:
                    self.buffers.append(open(os.path.join(self.dir, uri), "rb").read())
        self._img = {}

    def acc(self, i):
        a = self.j["accessors"][i]
        n, comps, dt = a["count"], NC[a["type"]], CT[a["componentType"]]
        if "bufferView" not in a:
            return np.zeros((n, comps) if comps > 1 else n, dtype=dt)
        bv = self.j["bufferViews"][a["bufferView"]]
        buf = self.buffers[bv.get("buffer", 0)]
        start = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
        isz = np.dtype(dt).itemsize
        stride = bv.get("byteStride", comps * isz)
        if stride == comps * isz:
            arr = np.frombuffer(buf, dtype=dt, count=n * comps, offset=start).reshape(n, comps)
        else:
            arr = np.stack([np.frombuffer(buf, dtype=dt, count=comps, offset=start + k * stride) for k in range(n)])
        arr = arr.astype(np.float64) if dt == np.float32 else arr
        if a.get("normalized") and dt != np.float32:
            arr = arr.astype(np.float64) / np.iinfo(dt).max
        return arr if comps > 1 else arr[:, 0]

    def image(self, tex_index):
        if tex_index in self._img:
            return self._img[tex_index]
        src = self.j["textures"][tex_index]["source"]
        im = self.j["images"][src]
        if "uri" in im:
            data = open(os.path.join(self.dir, im["uri"]), "rb").read()
        else:
            bv = self.j["bufferViews"][im["bufferView"]]
            data = self.buffers[bv.get("buffer", 0)][bv.get("byteOffset", 0): bv.get("byteOffset", 0) + bv["byteLength"]]
        arr = np.asarray(Image.open(io.BytesIO(data)).convert("RGB"))
        self._img[tex_index] = arr
        return arr

    def prim_data(self, prim):
        at = prim["attributes"]
        d = {"pos": self.acc(at["POSITION"])}
        if "TEXCOORD_0" in at:
            d["uv"] = self.acc(at["TEXCOORD_0"])
        if "JOINTS_0" in at:
            d["joints"] = self.acc(at["JOINTS_0"]).astype(np.int64)
            d["weights"] = self.acc(at["WEIGHTS_0"])
        d["idx"] = self.acc(prim["indices"]).astype(np.int64) if "indices" in prim else np.arange(len(d["pos"]))
        d["material"] = prim.get("material")
        return d

    def sample_color(self, prim, uv):
        """Base colour (0-255 RGB) of a primitive at the given UVs (nearest texel; factor applied)."""
        mat = self.j["materials"][prim["material"]] if prim.get("material") is not None else {}
        pbr = mat.get("pbrMetallicRoughness", {})
        fac = np.array(pbr.get("baseColorFactor", [1, 1, 1, 1])[:3])
        if "baseColorTexture" in pbr:
            img = self.image(pbr["baseColorTexture"]["index"])
            h, w, _ = img.shape
            u = np.clip((uv[:, 0] % 1.0) * w, 0, w - 1).astype(int)
            v = np.clip((uv[:, 1] % 1.0) * h, 0, h - 1).astype(int)
            return img[v, u].astype(float) * fac[None, :]
        return np.tile(fac * 255.0, (len(uv), 1))

    def world_matrices(self):
        out = {}
        parents = {}
        for i, n in enumerate(self.j["nodes"]):
            for c in n.get("children", []):
                parents[c] = i

        def wm(i):
            if i in out:
                return out[i]
            m = node_local(self.j["nodes"][i])
            if i in parents:
                m = wm(parents[i]) @ m
            out[i] = m
            return m
        for i in range(len(self.j["nodes"])):
            wm(i)
        return out, parents


def baked_triangles(doc, skip=lambda name: False):
    """All static mesh triangles of a file in world space: returns list of (tri_pos[N,3,3], tri_rgb[N,3]).
    Colour is sampled at each triangle's UV centroid, so flat-coloured faces keep their colour."""
    wms, _ = doc.world_matrices()
    out = []
    for i, n in enumerate(doc.j["nodes"]):
        if "mesh" not in n or skip(n.get("name", "")):
            continue
        for prim in doc.j["meshes"][n["mesh"]]["primitives"]:
            d = doc.prim_data(prim)
            p = (wms[i] @ np.c_[d["pos"], np.ones(len(d["pos"]))].T).T[:, :3]
            tri = d["idx"].reshape(-1, 3)
            uvc = d["uv"][tri].mean(axis=1) if "uv" in d else np.zeros((len(tri), 2))
            rgb = doc.sample_color(prim, uvc)
            out.append((p[tri], rgb))
    return out


# ----------------------------------------------------------------------------- writing
class GLBWriter:
    def __init__(self, atlas_png_path):
        self.j = {"asset": {"version": "2.0", "generator": "Project Outpost tools/assets (python)"},
                  "scene": 0, "scenes": [{"nodes": []}], "nodes": [], "meshes": [], "accessors": [],
                  "bufferViews": [], "buffers": [], "materials": [], "textures": [], "images": [], "samplers": []}
        self.bin = bytearray()
        self.atlas_png_path = atlas_png_path
        self.mat_index = {}

    def _view(self, data, target=None):
        while len(self.bin) % 4:
            self.bin += b"\0"
        v = {"buffer": 0, "byteOffset": len(self.bin), "byteLength": len(data)}
        if target:
            v["target"] = target
        self.bin += data
        self.j["bufferViews"].append(v)
        return len(self.j["bufferViews"]) - 1

    def accessor(self, arr, ctype, atype, target=None, minmax=False, normalized=False):
        arr = np.ascontiguousarray(arr, dtype=CT[ctype])
        bv = self._view(arr.tobytes(), target)
        a = {"bufferView": bv, "componentType": ctype, "count": int(arr.shape[0]), "type": atype}
        if normalized:
            a["normalized"] = True
        if minmax:
            a2 = arr.reshape(arr.shape[0], -1)
            a["min"] = [float(x) for x in a2.min(axis=0)]
            a["max"] = [float(x) for x in a2.max(axis=0)]
        self.j["accessors"].append(a)
        return len(self.j["accessors"]) - 1

    def _atlas_texture(self):
        if self.j["textures"]:
            return 0
        png = open(self.atlas_png_path, "rb").read()
        bv = self._view(png)
        self.j["images"].append({"name": "palette_atlas", "mimeType": "image/png", "bufferView": bv})
        # nearest magnification keeps swatch edges crisp; mipmapped minification for distance
        self.j["samplers"].append({"magFilter": 9728, "minFilter": 9987, "wrapS": 33071, "wrapT": 33071})
        self.j["textures"].append({"source": 0, "sampler": 0})
        return 0

    # translucent unlit overlays share the atlas too: `shadow` (contact shadows), `glow` (fake light pools)
    OVERLAYS = {"shadow": [1.0, 1.0, 1.0, 0.16], "glow": [1.0, 1.0, 1.0, 0.22]}

    def material(self, emissive=False, name=None):
        key = name or ("palette_emissive" if emissive else "palette")
        if key in self.mat_index:
            return self.mat_index[key]
        t = self._atlas_texture()
        m = {"name": key, "pbrMetallicRoughness": {"baseColorTexture": {"index": t}, "metallicFactor": 0.0,
                                                    "roughnessFactor": 1.0}}
        if key == "palette_emissive":
            m["emissiveTexture"] = {"index": t}
            m["emissiveFactor"] = [1.0, 1.0, 1.0]
        if key in self.OVERLAYS:
            m["pbrMetallicRoughness"]["baseColorFactor"] = self.OVERLAYS[key]
            m["alphaMode"] = "BLEND"
            m["extensions"] = {"KHR_materials_unlit": {}}
            self.j.setdefault("extensionsUsed", [])
            if "KHR_materials_unlit" not in self.j["extensionsUsed"]:
                self.j["extensionsUsed"].append("KHR_materials_unlit")
        self.j["materials"].append(m)
        self.mat_index[key] = len(self.j["materials"]) - 1
        return self.mat_index[key]

    def mesh(self, name, prims):
        """prims: list of dicts with pos[N,3], nrm[N,3], uv[N,2], idx[M], emissive bool, optional joints[N,4], weights[N,4]."""
        out = []
        for p in prims:
            if len(p["idx"]) == 0:
                continue
            attrs = {"POSITION": self.accessor(p["pos"], 5126, "VEC3", 34962, minmax=True),
                     "NORMAL": self.accessor(p["nrm"], 5126, "VEC3", 34962),
                     "TEXCOORD_0": self.accessor(p["uv"], 5126, "VEC2", 34962)}
            if "joints" in p:
                attrs["JOINTS_0"] = self.accessor(p["joints"], 5123, "VEC4", 34962)
                attrs["WEIGHTS_0"] = self.accessor(p["weights"], 5126, "VEC4", 34962)
            ict = 5125 if len(p["pos"]) > 65535 else 5123
            out.append({"attributes": attrs, "indices": self.accessor(p["idx"], ict, "SCALAR", 34963),
                        "material": self.material(p.get("emissive", False), p.get("material"))})
        self.j["meshes"].append({"name": name, "primitives": out})
        return len(self.j["meshes"]) - 1

    def node(self, name, parent=None, **kw):
        n = {"name": name}
        n.update({k: v for k, v in kw.items() if v is not None})
        self.j["nodes"].append(n)
        i = len(self.j["nodes"]) - 1
        if parent is None:
            self.j["scenes"][0]["nodes"].append(i)
        else:
            self.j["nodes"][parent].setdefault("children", []).append(i)
        return i

    def save(self, path):
        if not self.j["textures"]:
            for k in ("textures", "images", "samplers"):
                self.j.pop(k)
        for k in ("materials", "animations", "skins", "meshes", "accessors", "bufferViews"):
            if k in self.j and not self.j[k]:
                self.j.pop(k)
        while len(self.bin) % 4:
            self.bin += b"\0"
        self.j["buffers"] = [{"byteLength": len(self.bin)}]
        js = json.dumps(self.j, separators=(",", ":")).encode()
        while len(js) % 4:
            js += b" "
        total = 12 + 8 + len(js) + 8 + len(self.bin)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "wb") as f:
            f.write(struct.pack("<4sII", b"glTF", 2, total))
            f.write(struct.pack("<II", len(js), 0x4E4F534A) + js)
            f.write(struct.pack("<II", len(self.bin), 0x004E4942) + bytes(self.bin))


def flat_prim(tri_pos, tri_uv, emissive=False, tri_joints=None, tri_weights=None, material=None):
    """Flat-shaded primitive: every triangle gets its own 3 vertices and face normal."""
    tri_pos = np.asarray(tri_pos, float)
    n = len(tri_pos)
    e1 = tri_pos[:, 1] - tri_pos[:, 0]
    e2 = tri_pos[:, 2] - tri_pos[:, 0]
    nr = np.cross(e1, e2)
    ln = np.linalg.norm(nr, axis=1, keepdims=True)
    nr = np.where(ln > 1e-12, nr / np.maximum(ln, 1e-12), np.array([0, 1, 0]))
    p = {"pos": tri_pos.reshape(-1, 3), "nrm": np.repeat(nr, 3, axis=0),
         "uv": np.repeat(np.asarray(tri_uv, float), 3, axis=0) if np.asarray(tri_uv).ndim == 2 else np.asarray(tri_uv).reshape(-1, 2),
         "idx": np.arange(n * 3), "emissive": emissive, "material": material}
    if tri_joints is not None:
        p["joints"] = tri_joints.reshape(-1, 4)
        p["weights"] = tri_weights.reshape(-1, 4)
    return p


def box_tris(cmin, cmax):
    """12 triangles of an axis-aligned box (outward winding)."""
    x0, y0, z0 = cmin
    x1, y1, z1 = cmax
    v = np.array([[x0, y0, z0], [x1, y0, z0], [x1, y1, z0], [x0, y1, z0],
                  [x0, y0, z1], [x1, y0, z1], [x1, y1, z1], [x0, y1, z1]])
    f = [(0, 2, 1), (0, 3, 2), (4, 5, 6), (4, 6, 7), (0, 1, 5), (0, 5, 4),
         (3, 7, 6), (3, 6, 2), (0, 4, 7), (0, 7, 3), (1, 2, 6), (1, 6, 5)]
    return v[np.array(f)]
