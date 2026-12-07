# tools/assets — Project Outpost asset pipeline

Pure Python (numpy, Pillow, scipy, fast-simplification) — no Blender needed. Every shipped `.glb` is regenerated
from these scripts; change a parameter, re-run, re-check the contact sheet.

```bash
pip install numpy pillow scipy fast-simplification
tools/assets/fetch_sources.sh                     # CC0 KayKit packs -> tools/assets/third_party (git-ignored)
python3 tools/assets/palette.py .                 # assets/materials/palette_atlas.png + palette.json
python3 tools/assets/gen_shared.py .              # Godot .tres materials + props/shadow_blob, light_pool
python3 tools/assets/gen_sawmill.py .             # assets/models/buildings/sawmill_*.glb
python3 tools/assets/gen_characters.py .          # assets/models/characters/{base,parts,presets}/*.glb
python3 tools/assets/contact_sheet.py . batch0    # docs/asset_review/batch0.png + batch0_phone.png
python3 tools/assets/contact_sheet.py . before_after <old_repo_root>   # side-by-side review
npm install gltf-validator                        # optional, enables the Khronos check
python3 tools/assets/validate_assets.py . --khronos ./node_modules
```

| File | Role |
|---|---|
| `palette.py` | single source of truth for colours; atlas layout (16 px swatches, append-only order); derived `_dk`/`_dk2`/`_lt` shades |
| `ao.py` | baked ambient occlusion (ray-cast per face, smoothed over flat groups) -> picks a shade swatch |
| `gen_shared.py` | Godot materials (`palette`, `palette_emissive`, `palette_character` with rim, `shadow`, `glow`) + overlay meshes |
| `gltf_io.py` | glTF 2.0 reader / `.glb` writer (shared `palette` + `palette_emissive` materials) |
| `kit.py` | kit-bash helpers: load a CC0 part, recolour each face to the nearest allowed swatch, transform, export with markers + `-colonly` box |
| `gen_sawmill.py` | sawmill L1/L2/L3 + site frame |
| `rig.py` | shared humanoid: retargets KayKit proportions, decimates, recolours by semantic class, copies/keys animations |
| `gen_characters.py` | survivor (2 outfits) + Shambler, modular parts and assembled presets |
| `pose.py`, `render.py` | animation sampling, skinning and a small software renderer for review images |
| `contact_sheet.py` | game-camera review sheets |
| `validate_assets.py`, `khronos_validate.js` | brief §12 checks + Khronos glTF-Validator |

**Godot import:** models use the material names `palette`, `palette_emissive`, `shadow` (and `glow` on
`light_pool`). In the import dock map each once to the matching `assets/materials/*.tres` (Materials → Use External)
so every model shares one material each; for characters map `palette` → `palette_character.tres` (adds rim light).
Characters: `presets/*.glb` are ready to drop in (skeleton + meshes + all clips). For modular assembly, instance
`base/outpost_rig.glb` and re-target each `parts/*.glb` mesh's skeleton to it — bone names are identical.
