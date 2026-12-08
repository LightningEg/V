"""Asset validator for Project Outpost (ASSET_BRIEF §3, §4, §7, §12).

Run: python3 tools/assets/validate_assets.py <repo_root> [--khronos <node_modules dir>]
Exit code 0 only if every check passes. Prints one line per check.
"""
import json, os, re, subprocess, sys
import numpy as np
sys.path.insert(0, os.path.dirname(__file__))
import palette as P
from gltf_io import Doc
from pose import posed_triangles

# Footprints, roles and per-level values come from the game's own data (data/buildings.json), so new buildings
# are validated against what the game will place. Models may be authored in either orientation (w x d or d x w).
BUILDINGS = {}


def load_buildings(root):
    path = os.path.join(root, "data/buildings.json")
    if os.path.exists(path):
        for b in json.load(open(path))["buildings"]:
            BUILDINGS[b["id"]] = b
PROP_BUDGET = {"caravan_wagon": 800, "radio_tower": 2500}   # ASSET_BRIEF §6 exceptions
BUDGET = {"buildings": 1500, "characters": 2000, "props": 300, "nodes": 300, "carry": 80}
REQUIRED_BONES = {"hand_r", "back", "head"}
REQUIRED_CLIPS = {"idle", "walk", "operate"}       # Batch 0; the full §4 list is checked as a warning
ALL_CLIPS = {"idle", "walk", "run", "gather_chop", "gather_pick", "carry_idle", "carry_walk", "operate", "build",
             "attack_melee", "attack_ranged", "throw", "hit", "knocked_out", "get_up", "sleep", "cheer"}
ALLOWED_MATERIALS = {"palette", "palette_emissive", "shadow", "glow"}
LOOPING = {"idle", "idle_2", "walk", "run", "operate", "carry_idle", "carry_walk", "carry_run", "sleep", "walk_shamble", "idle_shamble"}
SWATCH_UVS = np.stack([P.uv(n) for n in P.NAMES])

results = []


def check(ok, what, detail=""):
    results.append(ok)
    print(("PASS " if ok else "FAIL ") + what + (f"  [{detail}]" if detail else ""))


def tris_of(d):
    return sum(len(d.prim_data(p)["idx"]) // 3 for n in d.j["nodes"] if "mesh" in n and not n["name"].endswith("-colonly")
               for p in d.j["meshes"][n["mesh"]]["primitives"])


def common(path, d, atlas_bytes):
    rel = os.path.relpath(path)
    mats = {m["name"] for m in d.j.get("materials", [])}
    check(mats <= ALLOWED_MATERIALS, f"{rel}: shared palette materials only", ",".join(sorted(mats)))
    if d.j.get("images"):
        im = d.j["images"][0]
        bv = d.j["bufferViews"][im["bufferView"]]
        data = d.buffers[0][bv.get("byteOffset", 0): bv.get("byteOffset", 0) + bv["byteLength"]]
        # The embedded atlas may predate appended swatches; every swatch the model uses must match today's atlas.
        from PIL import Image
        import io as _io
        emb = np.asarray(Image.open(_io.BytesIO(data)).convert("RGB"))
        cur = np.asarray(Image.open(_io.BytesIO(atlas_bytes)).convert("RGB"))
        used = set()
        for n in d.j["nodes"]:
            if "mesh" in n:
                for pr in d.j["meshes"][n["mesh"]]["primitives"]:
                    for u, w in np.round(d.acc(pr["attributes"]["TEXCOORD_0"]) * 256).astype(int):
                        used.add((min(255, max(0, w)), min(255, max(0, u))))
        same = emb.shape == cur.shape and all((emb[r, c] == cur[r, c]).all() for r, c in used)
        check(len(d.j["images"]) == 1 and same, f"{rel}: only texture is the palette atlas (used swatches match)")
    bad = 0
    for n in d.j["nodes"]:
        if "mesh" not in n:
            continue
        for p in d.j["meshes"][n["mesh"]]["primitives"]:
            uv = d.acc(p["attributes"]["TEXCOORD_0"])
            dist = np.abs(uv[:, None, :] - SWATCH_UVS[None]).max(-1).min(-1)
            bad += int((dist > 1e-4).sum())
    check(bad == 0, f"{rel}: every face maps to a palette swatch", f"{bad} off-palette vertices")


def building(path, d):
    rel = os.path.relpath(path)
    name = os.path.basename(path)[:-4]
    bid = re.sub(r"_(l[123]|site_frame)$", "", name)
    lvl = name[len(bid) + 1:]
    check(tris_of(d) <= BUDGET["buildings"], f"{rel}: triangles <= {BUDGET['buildings']}", str(tris_of(d)))
    T, _, _ = posed_triangles(d, skip=lambda n: n.endswith("-colonly"))
    v = T.reshape(-1, 3)
    spec = BUILDINGS.get(bid, {})
    size = spec.get("size", [1, 1])
    level_n = int(lvl[1:]) if lvl.startswith("l") else 0
    lv = spec.get("levels", [{}])[max(0, min(level_n, len(spec.get("levels", [{}]))) - 1)] if level_n else {}
    check(bool(spec), f"{rel}: building id exists in data/buildings.json", bid)
    check(not level_n or level_n <= len(spec.get("levels", [])), f"{rel}: level exists in data", lvl)
    xs, zs = np.abs(v[:, 0]).max(), np.abs(v[:, 2]).max()
    cw, cd = (size[0], size[1]) if (xs <= size[0] - 0.1 + 1e-6 and zs <= size[1] - 0.1 + 1e-6) else (size[1], size[0])
    hx, hz = cw - 0.1, cd - 0.1                     # half extents: cells*2m/2 - 0.1 m margin
    check(v[:, 1].min() > -0.02 and v[:, 1].min() < 0.05, f"{rel}: sits on y=0", f"min y {v[:, 1].min():.3f}")
    check(np.abs(v[:, 0]).max() <= hx + 1e-6 and np.abs(v[:, 2]).max() <= hz + 1e-6,
          f"{rel}: fits {cw}x{cd} cells with 0.1 m margin (origin = footprint centre)",
          f"x {v[:, 0].min():.2f}..{v[:, 0].max():.2f}, z {v[:, 2].min():.2f}..{v[:, 2].max():.2f}, limit ±{hx}")
    names = [n["name"] for n in d.j["nodes"]]
    check(f"{name}-colonly" in names, f"{rel}: has {name}-colonly box")
    col = next((n for n in d.j["nodes"] if n["name"].endswith("-colonly")), None)
    if col:
        prims = d.j["meshes"][col["mesh"]]["primitives"]
        check(len(prims) == 1 and len(d.prim_data(prims[0])["idx"]) == 36, f"{rel}: collision is a single box")
    markers = {n["name"]: n.get("translation", [0, 0, 0]) for n in d.j["nodes"] if "mesh" not in n}
    role = spec.get("role", "")
    if lvl == "site_frame":
        need = {"input"}
    elif role == "station":
        need = {"input", "output"} | {f"op_spot_{i + 1}" for i in range(int(lv.get("spots", 1)))}
    elif role == "house":
        need = {"door"} | {f"bed_{i + 1}" for i in range(int(lv.get("beds", 0)))}
    elif role in ("holder", "hut"):
        need = {"deposit", "door"}
    elif role == "lamp":
        need = {"light"}
    else:
        need = set()
    if any(m["name"] == "palette_emissive" for m in d.j.get("materials", [])) and lvl != "site_frame":
        need.add("light")
    check(need <= set(markers), f"{rel}: required markers present", ", ".join(sorted(need - set(markers))) or
          ", ".join(sorted(markers)))
    out = [k for k, t in markers.items() if abs(t[0]) > hx or abs(t[2]) > hz]
    check(not out, f"{rel}: markers inside footprint", ",".join(out))


def character(path, d):
    rel = os.path.relpath(path)
    bones = {d.j["nodes"][j]["name"] for s in d.j.get("skins", []) for j in s["joints"]}
    if not bones:
        bones = {n["name"] for n in d.j["nodes"]}
    check(REQUIRED_BONES <= bones, f"{rel}: sockets hand_r / back / head", ",".join(sorted(REQUIRED_BONES - bones)))
    n_tris = tris_of(d)
    if n_tris:
        check(n_tris <= BUDGET["characters"], f"{rel}: triangles <= {BUDGET['characters']}", str(n_tris))
        for n in d.j["nodes"]:
            if "mesh" in n and "skin" in n:
                for p in d.j["meshes"][n["mesh"]]["primitives"]:
                    w = d.acc(p["attributes"]["WEIGHTS_0"]).sum(1)
                    if np.abs(w - 1).max() > 1e-3:
                        check(False, f"{rel}: skin weights normalised", n["name"])
    clips = {a["name"] for a in d.j.get("animations", [])}
    seams = []
    for a in d.j.get("animations", []):
        if a["name"] not in LOOPING:
            continue
        for c in a["channels"]:
            o = d.acc(a["samplers"][c["sampler"]]["output"])
            if c["target"]["path"] == "rotation":
                bad = 1 - abs(float(np.dot(o[0], o[-1]))) > 1e-6
            else:
                bad = np.abs(o[0] - o[-1]).max() > 1e-5
            if bad:
                seams.append(a["name"])
                break
    if clips:
        check(not seams, f"{rel}: looping clips start and end on the same pose", ",".join(sorted(set(seams))))
    if clips or "base" in rel:
        check(REQUIRED_CLIPS <= clips, f"{rel}: Batch 0 clips idle/walk/operate", ",".join(sorted(clips)))
        missing = ALL_CLIPS - clips
        print(f"INFO {rel}: full §4 clip set missing: {', '.join(sorted(missing)) or 'none'}")
    if n_tris and clips:
        T, _, _ = posed_triangles(d, "idle", 0.0)
        h = T[..., 1].max() - T[..., 1].min()
        check(abs(h - 1.75) < 0.06 and abs(T[..., 1].min()) < 0.03, f"{rel}: stands on y=0, ~1.75 m tall", f"{h:.2f} m")
        c = T.reshape(-1, 3).mean(0)
        check(abs(c[0]) < 0.1 and abs(c[2]) < 0.15, f"{rel}: origin under the feet", f"centroid x {c[0]:.2f} z {c[2]:.2f}")


def icon(path):
    rel = os.path.relpath(path)
    s = open(path).read()
    check('viewBox="0 0 64 64"' in s, f"{rel}: 64x64 viewBox")
    check("<text" not in s, f"{rel}: no text")
    check('stroke="#2B2B28"' in s and 'stroke-width="2"' in s and 'stroke-linejoin="round"' in s,
          f"{rel}: 2 px rounded #2B2B28 outline")
    fills = {f.upper() for f in re.findall(r'(?:fill|stroke)="(#[0-9A-Fa-f]{6})"', s)}
    allowed = {h.upper() for h in P.HEX.values()}
    check(fills <= allowed, f"{rel}: palette colours only", ",".join(sorted(fills - allowed)))
    png = subprocess.run(["rsvg-convert", "-w", "24", path], capture_output=True)
    check(png.returncode == 0 and len(png.stdout) > 100, f"{rel}: renders at 24 px")


def main(root, khronos=None):
    load_buildings(root)
    atlas = open(os.path.join(root, "assets/materials/palette_atlas.png"), "rb").read()
    pj = json.load(open(os.path.join(root, "assets/materials/palette.json")))
    check(set(pj["colors"]) == set(P.NAMES), "palette.json matches palette.py")
    from PIL import Image
    check(Image.open(os.path.join(root, "assets/materials/palette_atlas.png")).size == (256, 256), "atlas is 256x256")
    glbs = sorted(os.path.join(dp, f) for dp, _, fs in os.walk(os.path.join(root, "assets/models")) for f in fs
                  if f.endswith(".glb"))
    for g in glbs:
        d = Doc(g)
        common(g, d, atlas)
        if "/buildings/" in g:
            building(g, d)
        elif "/characters/" in g:
            character(g, d)
        elif "/props/" in g:
            lim = PROP_BUDGET.get(os.path.basename(g)[:-4], BUDGET["props"])
            check(tris_of(d) <= lim, f"{os.path.relpath(g)}: triangles <= {lim}", str(tris_of(d)))
        elif "/carry/" in g:
            lim = 150 if os.path.basename(g).startswith("backpack_") else BUDGET["carry"]
            check(tris_of(d) <= lim, f"{os.path.relpath(g)}: triangles <= {lim}", str(tris_of(d)))
            T, _, _ = posed_triangles(d)
            v = T.reshape(-1, 3)
            check(v[:, 2].max() <= 0.01 and abs(v[:, 0]).max() <= 0.35, f"{os.path.relpath(g)}: sits behind the back socket",
                  f"z max {v[:, 2].max():.2f}, |x| {abs(v[:, 0]).max():.2f}")
        elif "/paths/" in g:
            check(tris_of(d) <= BUDGET["props"], f"{os.path.relpath(g)}: triangles <= {BUDGET['props']}", str(tris_of(d)))
            T, _, _ = posed_triangles(d)
            v = T.reshape(-1, 3)
            edges = all(abs(abs(x) - 1.0) < 1e-4 for x in (v[:, 0].min(), v[:, 0].max(), v[:, 2].min(), v[:, 2].max()))
            check(edges and v[:, 1].max() < 0.05 and v[:, 1].min() >= 0.0, f"{os.path.relpath(g)}: flat 2x2 m tile with straight edges")
        used = {m["name"] for m in d.j.get("materials", [])}
        missing = [m for m in used if not os.path.exists(os.path.join(root, "assets/materials", m + ".tres"))]
        check(not missing, f"{os.path.relpath(g)}: every material has a shared .tres", ",".join(missing))
    for dp, _, fs in os.walk(os.path.join(root, "assets/ui/icons")):
        for f in sorted(fs):
            if f.endswith(".svg"):
                icon(os.path.join(dp, f))
    if khronos:
        env = dict(os.environ, NODE_PATH=khronos)
        out = subprocess.run(["node", os.path.join(os.path.dirname(__file__), "khronos_validate.js"), *glbs],
                             capture_output=True, text=True, env=env).stdout
        for line in out.strip().splitlines():
            r = json.loads(line)
            check(r["errors"] == 0 and r["warnings"] == 0, f"{os.path.relpath(r['file'])}: Khronos glTF-Validator",
                  f"{r['errors']} errors, {r['warnings']} warnings")
    print(f"\n{sum(results)}/{len(results)} checks passed")
    return all(results)


if __name__ == "__main__":
    args = sys.argv[1:]
    k = None
    if "--khronos" in args:
        i = args.index("--khronos"); k = args[i + 1]; del args[i:i + 2]
    sys.exit(0 if main(args[0] if args else ".", k) else 1)
