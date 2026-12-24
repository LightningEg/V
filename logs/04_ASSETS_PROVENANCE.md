# Assets, origins and licensing — v0.20
## Current asset provenance
**Updated 2026-12-07:** a CC0 KayKit-derived asset pack (Batch 0) is now in the repo; see "Asset pipeline v1" at the end of this file. Everything else below remains original procedural content or Godot engine-provided primitives/default font. No downloaded third-party textures, models, audio, fonts, asset packs or code dependencies are recorded in [ASSET_CREDITS.md](../ASSET_CREDITS.md). Last Stronghold is inspiration for UX, not a source of graphics, sound, maps, models, branding or extracted files. The current game does not require Blender/manual rigging.

| Asset category | Origin / location | Method |
|---|---|---|
| Player, recruit, infected models | scripts/view/field_art.gd + scripts/actors/*.gd | primitive mesh combinations, original stylized figures and poses |
| Tools, weapon, backpacks, armor | field_art.gd / bootstrap_player.gd | procedural equipment geometry, changes with actual effective loadout |
| HQ, depot, workshop, guard posts | field_art.gd + world/bootstrap_world.gd | procedural building detail on separate authoritative colliders; solar panels, crates, roofs |
| Trees, food, scrap, salvage | field_art.gd | original low-poly mesh combinations |
| Terrain, patches, region decorations | field_art.gd | deterministic procedural decoration; MultiMesh and batched static meshes |
| Locator, breadcrumbs, feedback | bootstrap_world.gd / field_feedback.gd | world markers and reusable labels |
| Map and minimap | scripts/ui/field_map.gd / mini_navigation.gd | code-drawn actual topology, original markers |
| UI | scripts/view/look/ui_theme.gd, scripts/ui/kit.gd | original theme and programmatically constructed controls |
| UI fonts (2026-12-24) | assets/look/fonts/ | Fredoka 500 and 600 (The Fredoka Project Authors) and Lilita One 400 (Juan Montoreano), Latin subsets from the npm packages of Fontsource (fredoka 5.3.1, lilita-one), unchanged, SIL OFL 1.1, licence texts beside them. The Barlow files were removed: nothing uses them any more |
| UI pictures in colour (2026-12-24) | assets/ui/icons/color/ (84 SVG) | original drawings, made by tools/assets/make_color_icons.py |
| Launcher icon, logo | assets/outpost_icon.svg, assets/ui/logo/ | original vector shapes (tools/assets/make_logo.py); the word is set in Lilita One, SIL OFL 1.1, as outlines |
| Sound effects | scripts/ui/slice_sound.gd | original generated PCM tones, independent bounded audio voices |
| Engine | Godot 4.4.1 standard | engine built-in meshes/font/renderer and official export templates |

## Visual direction
Muted olive greens, warm earth/sand, dark industrial HQ, amber caution, readable silhouettes and clear separation of safe/dangerous areas. Fixed elevated orthographic mobile view, portrait. Character equipment and worker role colors communicate actual state. Avoid decorative clutter masking interactions. Keep visual geometry separate from colliders/nav, preserve player locator, readable labels and contrast.

## If using external assets in future
Kenney (https://kenney.nl/assets) and Quaternius (https://quaternius.com/) were candidate sources only; **not downloaded or license-verified for this project**. Before import, verify the exact pack's license and rights (commercial use, modification, distribution), record URL/version/author/license/date/checksum and attribution, retain license text, store originals under assets/source/<pack> and wrappers under assets/wrappers/<pack>, test export and mobile performance. No extracting competitor assets, unverified free packs or copyrighted music. Do not invent a project license or claim ownership of engine assets. Consult owner before paid assets or material art-direction changes. Update both this file and ASSET_CREDITS.md with actual provenance, not guesses.


---

## Asset pipeline v1 — Batch 0 (style sample), 2026-12-07

Original files are kit-bashed and re-proportioned from three CC0 packs by **Kay Lousberg** (KayKit). The packs are
not committed; `tools/assets/fetch_sources.sh` fetches them at the pinned commits below. CC0 text kept at
`assets/models/LICENSE_KayKit_CC0.txt`. License verified 2026-12-07 on the creator's official itch.io page
(https://kaylousberg.itch.io/kaykit-adventurers — "Asset license: Creative Commons Zero v1.0 Universal"; the
creator asks not to resell unmodified copies) and in each pack's `LICENSE.txt` ("License: (Creative Commons Zero,
CC0)", created/distributed by Kay Lousberg). Downloads came from the KayKit-Game-Assets GitHub organisation (the
packs' Godot Asset Library distribution), not a third-party mirror.

| Pack (version, commit) | Official page | License | Files used | Changes made |
|---|---|---|---|---|
| KayKit Medieval Hexagon Pack 1.0 (`84fa4e9`) | https://kaylousberg.itch.io/kaykit-medieval-hexagon | CC0 1.0 | `pallet`, `building_lumbermill_red` (saw node only), `tree_single_B_cut`, `resource_lumber`, `crate_long_empty`, `ladder`, `building_stage_B` (.gltf) | rescaled/rotated, recoloured face-by-face to the Outpost palette atlas, baked ambient occlusion, combined with original geometry (corrugated roofs, posts, plank wall, roof patches, belts, exhaust pipes, string lights, scaffold, sawdust/chips, contact-shadow skirts), markers + collision added — `tools/assets/gen_sawmill.py` |
| KayKit City Builder Bits 1.0 (`6397691`) | https://kaylousberg.itch.io/city-builder-bits | CC0 1.0 | `dumpster` (.gltf) | reshaped/recoloured as the L2/L3 scrap engine block (exhaust pipe added) |
| KayKit Character Pack: Adventurers 1.0 (`672074b`) | https://kaylousberg.itch.io/kaykit-adventurers | CC0 1.0 | `Rogue.glb` (body, head, arms, legs), `Barbarian.glb` (same), and 15 of their animation clips | skeleton cut to 23 deform bones + `back` socket, `handslot.*` renamed `hand_r`/`hand_l`; proportions retargeted (head 0.45×, legs 2.4×, arms 1.75×, torso 1.4×), scaled to 1.75 m; meshes decimated to ≤ 1,920 tris; all faces recoloured to palette swatches with baked AO (new outfits, infected look: veins, stains, tears, hunch); clips renamed to Outpost names, arm-splay correction, constant tracks compressed; `operate`, `carry_idle`, `carry_walk`, `idle_2`, `walk_shamble`, `idle_shamble` are new keyed clips layered on Idle/Walk — `tools/assets/rig.py`, `gen_characters.py` |

Original, generated by script (no third-party input): `assets/materials/palette_atlas.png` + `palette.json`
(`tools/assets/palette.py`, shade swatches derived from the palette); `assets/materials/*.tres`,
`assets/models/props/shadow_blob.glb`, `light_pool.glb` (`tools/assets/gen_shared.py`); goods icons `assets/ui/icons/goods/{wood,scrap,food,water}.svg` (hand-written SVG).
No AI image-generator output, no traced art from other games.

### 2026-12-07 — asset patch (hero, Shambler, carry_run)
Same CC0 sources and pinned commits as Batch 0 (KayKit Adventurers 1.0, `Rogue.glb`/`Barbarian.glb` and their
clips); no new third-party files. Regenerated with `tools/assets/gen_characters.py`:
`presets/hero_scavenger.glb` + `parts/outfit_hero_scavenger_slim.glb` (patched blue-grey jacket, original
lamp-yellow scarf geometry, 1,938 tris), darker `shambler` / `infected_shambler`, and a keyed `carry_run` clip
(carry arm pose layered on `Running_A`) in every rig file. Asset validator 168/168 incl. Khronos glTF-Validator.

### 2026-12-07 — art batch M3 (housing)
`shelter_l1`, `house_l1..l3`, `house_site_frame`, `shelter_site_frame`: original geometry from
`tools/assets/archi.py` + `gen_houses.py` (plank walls, windows, doors, gable roofs, chimneys, planters, barrels),
dressed with CC0 KayKit props already listed above (City Builder `bush`; Medieval Hexagon `sack`, `resource_lumber`).
Icons `ui/icons/facts/missing_supplies.svg`, `ui/icons/tiers/{settlers,engineers,pioneers}.svg`: original SVG.

### 2026-12-07 — art batch M4 (lamps, night, winter)
`lamp_post_l1..l3`, `lamp_post_site_frame`: original geometry (`tools/assets/gen_lamps.py`). `props/light_pool.glb`
regenerated at 6 m radius (`gen_shared.py`). Palette swatch `winter_ground #A3AD93` appended in atlas cell 25
(no existing cell moved). No third-party input.

### 2026-12-07 — art batch M5 (logistics)
`carry/<good>.glb` (11 goods), `carry/backpack_8|12|16|24.glb`, `paths/path_dirt|worn|paved.glb`: original geometry
(`tools/assets/gen_carry.py`). No third-party input.

### 2026-12-07 — art batch M6 (caravan, trader, icons)
`props/caravan_wagon.glb`: original geometry (`tools/assets/gen_caravan.py`). `characters/presets/trader.glb` +
`parts/outfit_trader_broad.glb`: KayKit Adventurers `Barbarian.glb` (CC0, same pinned commit) re-proportioned and
recoloured, with original hat/scarf/pack geometry (`gen_characters.py`). Icons `ui/icons/goods` (7 new),
`ui/icons/roles` (8), `ui/icons/facts` (8 new): original SVG from `tools/assets/gen_icons.py`.

### 2026-12-07 — art batch 5 (remaining building models)
`buildings/{kiln,smelter,workshop,herb_garden,ammo_bench,well,farm,woodcutter_lodge,scavenger_hut,forager_hut,depot}_l1..l3.glb`
+ `_site_frame.glb`: original geometry from `tools/assets/gen_stations.py` (archi.py / gen_sawmill.py helpers, carried-goods
props for the input/output piles), plus three CC0 KayKit parts re-coloured to the palette: Medieval Hexagon `pallet.gltf`
(workshop bench), `tree_single_B_cut.gltf` (logs), City Builder Bits `watertower.gltf` (well L3), same pinned commits.

### 2026-12-09 — management tab icons
`assets/ui/icons/tabs/{people,build,facts,chains,trade,guards,hero,auto,risk,cache,close}.svg`: original hand-written SVG
(64×64, the existing icon outline colour #2B2B28 and palette fills), made in this repository for the icon tab bar. No third-party source.
`assets/ui/icons/orders/{guard,follow,patrol,escort}.svg` (Guards tab orders): original hand-written SVG, same style, 2026-12-09.

### 2026-12-10 · Build card thumbnails

The transparent 128 px thumbnails in `assets/ui/thumbs/` render Outpost's existing level-one GLBs and the current procedural meshes for buildings without a GLB. Regenerate with `tools/assets/render_build_thumbnails.gd` in Godot GL Compatibility with a display or Xvfb. All geometry and materials come from this repository.

### 2026-12-22 · Warehouse, Drop point, cart and missing thumbnails

The Warehouse hall, the Drop point landing, the cart and the signs on Loom, Bakery, Brickworks, Tailor, Quarry and Flax field are original procedural meshes in `scripts/view/field_art.gd` and `scripts/view/cart_view.gd`. Eight new thumbnails come from `tools/assets/render_build_thumbnails.gd`. No third-party source.

### 2026-12-22 · Fifteen buildings drawn in code, three icons

Warehouse, Drop point, Camp, Trading post, Electronics lab, Gunsmith, Quarry, Brickworks, Flax field, Loom, Tailor, Barracks, Armoury, Bakery and the Feast table are original low-poly meshes made in code (`scripts/view/look/buildings/`). They replace the plain boxes with signs in `field_art.gd`. The icons `zap`, `leaf` and `cog` in `assets/ui/icons/ui/` were drawn for this project. Thumbnails were rendered again with `tools/assets/render_build_thumbnails.gd`. No third-party source.

### 2026-12-22 · Gift, goods, skill and screen icons

`assets/ui/icons/gifts/`, `goods/steel.svg` and `goods/furniture.svg` were drawn for this project. The icons in `assets/ui/icons/skills/` and the new ones in `assets/ui/icons/ui/` are from Lucide (lucide-static 1.89.0, ISC, license text in `assets/ui/icons/LICENSE-lucide.txt`), as the earlier interface icons.

### 2026-12-22 · Trips, nests and land

The nests, the trip camp, the three machine parts, scrap piles, bushes, border stones, ferns and boulders are original low-poly meshes made in code (`scripts/view/look/`, `scripts/view/resource_field_view.gd`). New icons in `assets/ui/icons/ui/` (bus, clock, compass, fan, gauge, printer, sprout, sun, swords, tower, train) are from Lucide (lucide-static 1.89.0, ISC, license text in `assets/ui/icons/LICENSE-lucide.txt`).

### 2026-12-22 · Special places of a run

The eleven landmarks (`scripts/view/look/landmarks.gd`) are original low-poly meshes made in code. The icons gem, mountain, signpost and truck in `assets/ui/icons/ui/` are from Lucide (lucide-static 1.89.0, ISC, same license text).

### 2026-12-22 · Weapons, fire tower and cannon tower

The spear, war hammer, long rifle and the new shotgun and rifle (`scripts/view/look/hand_tools.gd`), the fire tower and cannon tower (`scripts/view/look/buildings/`), and the streaks, dust rings, flames and shells (`scripts/view/arms_fx.gd`) are original low-poly shapes made in code. The sounds for the smash, long rifle, cannon and fire are generated in `scripts/ui/slice_sound.gd`. The icons `machete`, `spear`, `war-hammer`, `shotgun`, `rifle`, `long-rifle`, `hit-arc`, `hit-line`, `hit-around`, `hit-fan` and `hit-through` in `assets/ui/icons/ui/` were drawn for this project. The two pictures in `assets/ui/thumbs/` are renders of the game's own models (`tools/assets/render_build_thumbnails.gd`). No third-party source.

### 2026-12-23 · Shield bearer, Burster, Howler, Rammer, Brood mother

What they wear (`scripts/view/look/foe_look.gd`) and their marks on the ground are original low-poly shapes made in code. Their five icons in `assets/ui/icons/enemies/` were drawn for this project. The howl is generated in `scripts/ui/slice_sound.gd`. The skill icon `axe` is from Lucide (lucide-static 1.89.0, ISC, same license text).

### 2026-12-23 · What lies about on each land

Logs, toadstools, tyres, plates, hay, fences, flat stones and cairns (`scripts/view/look/land_dress.gd`) and the four ground patterns (`look_pass.gd`) are original, made in code.

### 2026-12-23 · Lumber Yard and Scrap Yard
Original, made in code (`scripts/view/look/round_kit.gd`, `buildings/lumber_yard.gd`, `buildings/scrap_yard.gd`).

### 2026-12-23 · The rounded look is in the game
The sample below moved into the game: people in `assets/models/characters/presets/`, plants in `assets/models/plants/`, generators in `tools/assets/` (`make_people.py`, `make_plants.py`, `soft_shapes.py`). The older bodies are kept in `assets/models/characters/source/` (`.gdignore`, not in the build): the generator takes rig and clips from them. 84 files of old building models were deleted; list and licences in `assets/models/LICENSES_new_look.md`.

### 2026-12-23 · Art sample (as it was made)
Bodies, plants, buildings and ground are original, made by the scripts in `tools/art_sample/`. Rig and clips are our KayKit files (CC0). Details in `assets/models/sample/LICENSES.md`.

### 2026-12-23 — raiders' camp and rim towns
`scripts/view/look/raider_camp_look.gd` and the towers in `village_look.gd`: original geometry built in code. No new files from others.

### 2026-12-24 — all buildings, villages, camps, nests, places; signs font
Models: original geometry built in code (`scripts/view/look/`). `assets/look/fonts/outpost-signs.woff2`: 67 signs cut out of DejaVu Sans and renamed (`tools/assets/make_signs_font.py`), licence in `assets/look/fonts/LICENSE-DejaVu.txt`.
