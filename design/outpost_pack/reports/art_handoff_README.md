# Project Outpost — look & animation handoff (from the asset designer)

Base commit: **`9e1dc11`** (`phase1/commander`, "Phase 2 M2 … schema v9"). Five commits, tested together.
The asset designer had read-only repo access, so the work ships as patches + a git bundle.

## Prompt to paste to your coding AI

> Apply the patch series in `patches/` to branch `phase1/commander` of LightningEg/V, following
> `README_FOR_YOUR_AI.md`. Apply **patches 0001–0002 now**. Apply 0003–0005 (art track) **only if the owner says so**
> (the Phase 2 brief keeps placeholder visuals during mechanics milestones). Use `git am --3way`; if the branch has
> moved and a hunk conflicts, resolve it keeping both sides' intent, never by dropping tests. Then run the pinned
> Godot 4.4.1 import, the full gate (`GODOT=… tests/run_gate.sh`) and the rendered visual smoke, and report real
> counts. Push to `phase1/commander` without force. Update `logs/` only where the patches didn't already.

## How to apply

```bash
git fetch origin && git checkout phase1/commander        # must contain 9e1dc11
git am --3way patches/0001-*.patch patches/0002-*.patch  # apply-now set
# owner-approved art track:
git am --3way patches/0003-*.patch patches/0004-*.patch patches/0005-*.patch
```
Alternative: `git fetch outpost-polish.bundle series:outpost-polish` then merge or cherry-pick from `outpost-polish`.

## What each patch does

| # | Apply | What | Verified |
|---|---|---|---|
| 0001 | now | **Visual smoke test was unreliable.** It used the real `user://` save, so results depended on whatever save was on the machine: a stale save gave 6 FAIL + 75 script errors, and a fresh one left the intro guide covering 5 "panel" captures while their checks still passed. It now uses its own save file (cleared before and after) and closes the intro guide. The raid fixture no longer calls `_tick_risk` 75× after `start_raid()` was refused, and `_tick_risk` returns early when no wave is active. | smoke 63/63 on 3 consecutive runs, incl. one with a planted stale save (the real save was left untouched) |
| 0002 | now | **Animation uses the clips the rig already has.** Station workers `operate`, builders `build`, every 3rd idle worker plays `idle_2`, idle phases desync, infected flinch with `hit`. **Feet stay planted:** `ActorModel.locomotion()` sets playback = ground speed ÷ clip speed, using speeds measured from the clips (walk 1.04 m/s, run 3.20 m/s for a 1.75 m figure); workers and the hero switch to `run` when fast. Every billboard `Label3D` gets `no_depth_test` (labels like "WOOD" were hidden behind trees). New `tests/look_tests.gd`, added to `run_gate.sh` and CI. | look_tests 13/13 at this patch |
| 0003 | art | **World colours from the asset palette.** `scripts/view/outpost_palette.gd` mirrors `assets/materials/palette.json`; `snap()` keeps each colour's hue family, so greens stay green. `ENABLED=false` restores the old colours. Warmer sun and cream ambient light. Roofs follow ASSET_BRIEF §2.2 by data role (station rust, holder/hut blue-grey, house red, post olive, lamp cream). The nest boundary is Blight purple. | draw calls 351 → 347; look_tests +7 |
| 0004 | art | **Building models.** `scripts/view/building_model.gd` loads `<kind>_l<level>.glb` and `<kind>_site_frame.glb` (runtime GLTF, like `actor_model.gd`). Buildings with a model hide their placeholder box but keep its collision; kinds without a model keep the procedural look. The sawmill blade spins only while the station is `working`, and a finished upgrade swaps in the new level's model. | rendered in-game L1–L3 (`screenshots/`); look_tests +7 |
| 0005 | art | **Hero and Shambler.** `hero_scavenger` preset with a patched blue-grey jacket and the lamp-yellow scarf (the hero wore `survivor_b`, the same outfit as half the workers). The Shambler is darker and uses the rim-less `palette.tres`: in-engine the rim light made it read white. New `carry_run` clip. Regenerated with `tools/assets/gen_characters.py`; provenance and changelog updated. | asset validator 168/168 incl. Khronos |

**With only 0001–0002 applied:** the full gate is green on 22 scripts (`look_tests` 13/13) and visual smoke passes
63/63. **After all five:** the full gate is green on 22 scripts (`look_tests` 30/30) and visual smoke passes 63/63. All of
this is desktop Godot 4.4.1 under xvfb with the GL Compatibility renderer (llvmpipe), **not a phone**. Phone FPS and
thermals are unmeasured.

**Correction to the earlier audit:** the 75 `'kind'` errors were not a save/restore bug in the game. They came from
the smoke test ticking a raid that had been refused (fixed in 0001).

## Not done (left on purpose)

- **HUD text density.** The top panel is still ~25% of the screen with developer stats (`W0 S0 F0`,
  `Spr D1 · Gate …`). Best done in M6 together with the facts and people panels; see below.
- **Pipe prop / weapon sockets on the hero, and Batch 1 buildings.** Next asset batches.

## Improvements for the next milestones (Phase 2 M3–M7, then Phase 3)

These are suggestions for the owner and the gameplay AI. Each one names what it costs.

**M3 — Houses, tiers, wanderers**
- Model houses with `bed_1…bed_4` markers first (the asset designer will move Shelter + House L1–L3 to the front of
  Batch 1). Until then, place beds from data so the sim and view agree on positions later.
- Show house state with icons, not text: a small "missing supplies" icon over a house and a tier badge. These come
  from the icon set, so they're cheap and readable on a phone.
- Wanderers should visibly walk in along the road (`walk` + `idle_2` on arrival), so growth feels earned (GDD §4.6).

**M4 — Day/night, lamps, seasons**
- Do night as a light lerp (sun energy/colour, ambient), but keep ambient light ≥ ~0.3 so silhouettes stay readable.
- **Don't add one `OmniLight3D` per lamp.** Real lights are the expensive path on GL Compatibility phones. Instance
  `assets/models/props/light_pool.glb` at each `light` marker at night and raise the emissive energy instead.
  Note that the pool is 3 m in radius but `lamp_post.radius` is 6 m: scale it ×2, or ask the asset designer for a 6 m
  version so the glow *is* the gameplay radius.
- `sleep` and `get_up` clips already exist; play them at beds.
- Winter: one tint change plus the `snow` swatch on the ground; snow-cap model variants come later (Batch 3).

**M5 — Logistics**
- **Speed vs. size:** workers move at 3.5 m/s as 1.35 m figures, about 3× a natural walk for their size, so they now
  run everywhere. Pick one: (a) keep running and accept it as the look, or (b) carry speed ≈ 2.2 m/s, which also makes
  backpack and path upgrades feel bigger. This is a design call; with 0002, either looks correct.
- Draw desire paths with the brief's path tiles (dirt / worn / paved, 2×2 m, tileable) as one MultiMesh per tier.
  The asset designer can deliver the tiles early because they're cheap.
- Make carried goods visible on the `back` socket (≤ 80-tri props per good, Batch 1) and show backpack tiers as
  bigger packs. This makes logistics readable without UI.

**M6 — Caravans and facts**
- Rebuild the top HUD around icons: resources + current objective in ≤ 2 lines. Move developer stats into the facts
  panel. Goods, facts and role icons belong in the same asset batch.
- The caravan wagon and trader are in Batch 2 now. Move them earlier, because M6 needs a wagon to walk up to.

**M7 — Reference bot**
- Let the bot also drive **rendered captures** at milestones (first station, Settlers, a winter night, a raid).
  Today's visual smoke only covers the opening; this would give automatic contact sheets of real mid-game states.
- Add a rendered 60 NPC + 40 building scene that records draw calls and primitives (the smoke already prints them).
  Runtime GLTF skips the importer, so there are **no automatic LODs or mesh compression**. If the
  `Parameter "t" is null` import message is the only blocker, consider allow-listing that exact line in CI and using
  the importer for models.

**Phase 3 and art-track ordering**
- Suggested asset order, following the milestones:
  1. M3: shelter, house L1–L3 with bed markers
  2. M4: lamp post, 6 m light pool
  3. M5: path tiles, carried goods, backpacks
  4. M6: all icons, caravan wagon, trader
  5. Then: huts, warehouse, well, farm, kiln, smelter, workshop, HQ L1–L3
  6. Phase 3: Blight tiles, nest, infected variants
- Every new building kind with a `<kind>_l1.glb` shows up automatically through 0004, with no code change.

## Files in this folder

- `patches/0001…0005-*.patch` — `git am` series with binary assets included.
- `outpost-polish.bundle` — the same five commits as a git bundle; needs `9e1dc11` present.
- `screenshots/before_after_in_game.png` — the same smoke captures at `9e1dc11` and after the patches.
- `screenshots/sawmill_L1_L2_L3_in_game.png` — the sawmill models in the running game.
