"""Shared Godot materials (.tres) and small reusable overlay meshes.

  assets/materials/palette.tres            opaque palette material (map glTF material `palette` to it on import)
  assets/materials/palette_emissive.tres   lamps / Blight glow (`palette_emissive`)
  assets/materials/palette_character.tres  palette + soft rim light, for people and infected (phone readability)
  assets/materials/shadow.tres             translucent unshaded contact shadows (`shadow`)
  assets/materials/glow.tres               additive light pool under lamps at night (`glow`)
  assets/models/props/shadow_blob.glb      stepped contact shadow for props / nodes / anything without one (12 x 3 tris)
  assets/models/props/light_pool.glb       stepped warm light pool, 6 m radius (= lamp_post L1 gameplay radius); scale by
                                           radius / 6 for higher lamp levels; instance at `light` markers at night

Run: python3 tools/assets/gen_shared.py <repo_root>
"""
import os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(__file__))
import palette as P
from gltf_io import GLBWriter, flat_prim


def col(hexs, a):
    h = hexs.lstrip("#")
    r, g, b = (int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))
    return f"Color({r:.4f}, {g:.4f}, {b:.4f}, {a})"


TEX = '[ext_resource type="Texture2D" path="res://assets/materials/palette_atlas.png" id="1_atlas"]\n\n'
COMMON = ("albedo_texture = ExtResource(\"1_atlas\")\ntexture_filter = 2\nroughness = 1.0\nmetallic_specular = 0.2\n")
TRES = {
    "palette": ("[gd_resource type=\"StandardMaterial3D\" load_steps=2 format=3]\n\n" + TEX +
                "[resource]\nresource_name = \"palette\"\n" + COMMON),
    "palette_emissive": ("[gd_resource type=\"StandardMaterial3D\" load_steps=2 format=3]\n\n" + TEX +
                         "[resource]\nresource_name = \"palette_emissive\"\n" + COMMON +
                         "emission_enabled = true\nemission = Color(1, 1, 1, 1)\n"
                         "emission_energy_multiplier = 1.4\nemission_texture = ExtResource(\"1_atlas\")\n"),
    "palette_character": ("[gd_resource type=\"StandardMaterial3D\" load_steps=2 format=3]\n\n" + TEX +
                          "[resource]\nresource_name = \"palette_character\"\n" + COMMON +
                          "rim_enabled = true\nrim = 0.45\nrim_tint = 0.35\n"),
    "shadow": ("[gd_resource type=\"StandardMaterial3D\" format=3]\n\n[resource]\nresource_name = \"shadow\"\n"
               "transparency = 1\nshading_mode = 0\nalbedo_color = " + col(P.HEX["ink"], 0.16) + "\n"),
    "glow": ("[gd_resource type=\"StandardMaterial3D\" format=3]\n\n[resource]\nresource_name = \"glow\"\n"
             "transparency = 1\nblend_mode = 1\nshading_mode = 0\nalbedo_color = " + col(P.HEX["lamp_yellow"], 0.22) +
             "\n"),
}


def stepped_disc(radius, seg, steps):
    tris = []
    a = np.linspace(0, 2 * np.pi, seg + 1)
    for f, y in steps:
        for i in range(seg):
            tris.append([[0, y, 0], [np.cos(a[i + 1]) * radius * f, y, np.sin(a[i + 1]) * radius * f],
                         [np.cos(a[i]) * radius * f, y, np.sin(a[i]) * radius * f]])
    return np.array(tris)


def build(root):
    mats = os.path.join(root, "assets/materials")
    os.makedirs(mats, exist_ok=True)
    for name, text in TRES.items():
        open(os.path.join(mats, f"{name}.tres"), "w").write(text)
    atlas = os.path.join(mats, "palette_atlas.png")
    props = os.path.join(root, "assets/models/props")
    for name, swatch, mat, r, seg, steps in (
            ("shadow_blob", "ink", "shadow", 0.5, 12, ((1.0, 0.004), (0.76, 0.008), (0.52, 0.012))),
            ("light_pool", "lamp_yellow", "glow", 6.0, 20, ((1.0, 0.02), (0.72, 0.024), (0.45, 0.028)))):
        w = GLBWriter(atlas)
        t = stepped_disc(r, seg, steps)
        w.node(name, mesh=w.mesh(name, [flat_prim(t, np.tile(P.uv(swatch), (len(t), 1)), material=mat)]))
        w.save(os.path.join(props, f"{name}.glb"))


if __name__ == "__main__":
    build(sys.argv[1] if len(sys.argv) > 1 else ".")
