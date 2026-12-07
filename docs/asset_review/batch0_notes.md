# Batch 0 — style sample (for owner approval) · v2 "cheap polish" pass

**Contents:** `sawmill_l1/l2/l3` + `sawmill_site_frame`; one survivor in 2 outfits + 1 Shambler on the shared rig with
the full §4 clip set + 3 optional variety clips; palette atlas (+ derived shades); shared Godot materials;
2 reusable overlay meshes; 4 goods icons.
**Review:** `batch0.png` (game camera), `batch0_before_after.png` (v1 vs v2, same renderer), `batch0_phone.png`
(128 px readability), `batch0_validation.txt` (150/150 checks incl. Khronos glTF-Validator: 0 errors, 0 warnings).

| Asset | Tris (v1 → v2) | Markers / notes |
|---|---|---|
| sawmill_l1 — saw bench | 782 → 826 | op_spot_1, input, output, fx_sawdust; child `saw_blade` |
| sawmill_l2 — powered saw | 1,204 → 1,176 | + op_spot_2, fx_smoke; scrap engine block replaces the barrel |
| sawmill_l3 — covered sawmill | 1,414 → 1,416 | + op_spot_3, `light`; string lights replace the street lamp |
| sawmill_site_frame | 1,024 → 1,121 | input, fx_dust; scaffold tower, scrap sheet, tarp |
| survivor_a / survivor_b / shambler | 1,918 → 1,948 (incl. 30-tri contact shadow) | sockets `hand_r`, `back`, `head` |

## What the v2 pass changed (all cheap)

**Zero runtime cost (baked into the files, same one material)**
- **Baked ambient occlusion.** Each face casts 24–32 rays against the model and the ground at build time; enclosed
  faces (under benches, between logs, under the roof, armpits, under belts) pick a darker swatch. Smoothed over flat
  surfaces so quads never show a diagonal seam.
- **Derived shade swatches** (`<colour>_dk`, `_dk2`, `_lt`) computed from the palette (×0.80, ×0.64, +18 % toward
  white), appended to the atlas from cell 32. Base colours keep their cells, so no UVs moved.
- **Sawmill dressing:** sawdust patches and wood chips (flat triangles), a scrap engine with exhaust pipe at L2/L3,
  cozy string lights under the L3 roof (emissive), a scaffold tower and scrap sheet on the construction site.
- **Stronger Blight read on the Shambler:** denser glowing veins, purple stains on clothes, glowing eyes.
- **Two-tone icons:** a darker palette shade on each icon's lower/back side.

**Nearly free (a node, a marker or a few translucent triangles)**
- **Spinning saw:** the blade is a separate child node `saw_blade` with its pivot at the axle. Rotate it about its
  local **Z** while the station is staffed (one transform per frame).
- **FX markers:** `fx_sawdust` (blade), `fx_smoke` (engine exhaust), `fx_dust` (site) for particle emitters.
- **Contact shadows:** stepped translucent skirts under buildings and discs under characters (material `shadow`,
  ~30 tris, unshaded). They ground everything without real-time shadows, which are costly on phones.
- **`props/light_pool.glb`:** a 3 m additive warm pool. Show it at `light` markers at night instead of real lights.
- **`props/shadow_blob.glb`:** the same contact shadow for props and nodes.
- **`assets/materials/*.tres`:** shared materials, including `palette_character.tres` with a soft **rim light** so
  people pop off the ground at phone size. Map them on import (see `tools/assets/README.md`).

**Animation**
- **`operate` is richer:** hips dip and shift into each push, shoulders twist, head follows the hands.
- **`carry_*`:** heavier stance under a load.
- **New optional clips (data only, same rig):**
  - `idle_2`: a slow look-around with a weight shift. Mixing it with `idle` stops crowds from breathing in sync.
  - `walk_shamble`: hunched, head lolling, one arm hanging limp.
  - `idle_shamble`: hunched sway with sudden head twitches.
- **Seamless loops:** looping clips are forced to end on their first pose (the source loops were already within
  0.05°; this guards the keyed ones). The validator now checks it.
- **Smaller files:** constant tracks are stored as 2 keys instead of every frame.

## Deviations from the brief (and why)

1. **Adapted CC0 assets instead of modelling from scratch** (owner instruction). Sources: KayKit packs by Kay
   Lousberg, CC0, verified on the official itch.io pages; see `logs/04_ASSETS_PROVENANCE.md`. Bodies and faces are
   recognisably KayKit-derived; KayKit is a popular free pack used by other indie games.
2. **No Blender:** pure-Python pipeline (Blender couldn't be installed here). Outputs match §3; scripts in
   `tools/assets/`, and a fresh fetch + rebuild reproduces every file byte-for-byte.
3. **Palette additions (need sign-off):** skin tones `skin_light/mid/dark`, `ink #2B2B28` (the §7 outline colour),
   `military_olive` (§2.2), and the derived `_dk/_dk2/_lt` shades used for baked shading.
4. **Extra materials:** `shadow` and `glow` (translucent, unlit, still sampling the atlas). The brief allows one
   shared material plus an emissive one; these two are tiny overlay materials.
5. **Extra nodes/markers** beyond §3.1: `saw_blade`, `fx_sawdust`, `fx_smoke`, `fx_dust`, `<character>_shadow`.
6. **Proportions:** chibi source (head ≈ 1/2.3) retargeted to ≈ 1/5.4 (measured, hair included). One skeleton for all;
   slim/broad bodies are mesh-only variants.
7. **Keyed and placeholder clips:** `operate`, `carry_idle`, `carry_walk` and the 3 variety clips are keyed by script.
   Mapped placeholders to review: `build` = 1H stab, `gather_chop` = 1H chop, `gather_pick` = PickUp,
   `knocked_out` = Death_A, `sleep` = Lie_Idle. Looping is set in Godot (glTF has no loop flag).
8. **Shambler:** the hunch is sculpted into the mesh so the clips stay shared; the slow pace comes from playback speed.
9. **Extra folders:** `characters/presets/` (assembled, animated) and `models/props/` (overlay meshes).
10. **Collision:** one box per building, over the saw bench.
11. **Not tested inside Godot here** (no Godot in this environment). The `.glb` files pass the Khronos validator, but
    the `.tres` files (and rim light under the GL Compatibility renderer) still need a quick check on import.
12. **`back` socket** (0, 0.14, −0.17 m from the chest) is an estimate; check it with a carried prop.
13. **Repo:** delivered as a zip; not yet committed to `assets/v1`.

## Questions for approval
- Is the style the direction (warm wood, rust roofs, faceted people at ≈1/5.4 heads, purple-only danger)?
- OK to add the skin tones, `ink` and the derived shades to the palette?
- Shambler: is the purple strength right now, or too busy?
