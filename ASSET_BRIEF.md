# Asset Brief: Project Outpost

**You are the asset designer for Project Outpost,** an Android-first, portrait, low-poly 3D settlement game built in **Godot 4.4 (GL Compatibility renderer)**. Your job is to design and produce the game's 3D models, character outfits and UI icons, following this brief exactly. Gameplay code is written by a separate team; you deliver files they can drop in.

- Repository: https://github.com/LightningEg/V
- Design source of truth: `GAME_DESIGN_DOCUMENT.md` on the `main` branch (read §1, §3, §4, §6, §9.2, §13). This brief is the asset-specific spec; the GDD wins on game design.
- Your branch: create `assets/v1` from `prototype/v0.1`. Commit only asset files (see §7). Never force-push; never merge into other branches.

---

## 1. The game in 30 seconds (why the assets look the way they do)

You walk a hero through a **hopeful, cozy, recovering post-apocalyptic world**. You gather wood and scrap by hand, then hand each job to survivors, who visibly gather, carry goods, operate machines, build and fight. The camera is an **elevated, orthographic-style view from behind and above** on a phone screen, so everything must read clearly at small size from about 45° above. The only threat is the **Blight**, a purple infection, and its infected people.

**Design priorities for assets, in order:**
1. **Readability at phone size:** silhouettes, color coding, visible props.
2. **Consistency:** one palette, one style, one character rig.
3. **Performance:** low triangle counts, one shared material where possible.
4. **Charm:** warm, handmade, a little whimsical, never grim or gory.

---

## 2. Style guide

- **Low-poly, flat-shaded** (or soft-shaded with very simple normals). No photo textures, no PBR texture sets, no normal maps.
- **Chunky, slightly stylized proportions.** Buildings are a bit taller and rounder than real; characters' heads are about 1/5.5 of body height, hands slightly oversized.
- **Post-apocalyptic but cozy:** patched corrugated roofs, planks over holes, tarps, string lights, plants growing through concrete, rust. **No** gore, skulls, blood or bleak horror.
- **The Blight:** glowing purple veins and crystal-like growths. It's the only saturated "danger" color in the game.
- **Do not copy** any existing game's assets or recognisable designs (in particular *Last Stronghold*). Everything must be original or properly licensed (§8).

### 2.1 Palette (use these colors; put them in one palette atlas)
| Name | Hex | Use |
|---|---|---|
| Olive dark | `#4A5638` | foliage shadows, military |
| Olive | `#6B7B4B` | grass, foliage |
| Sage | `#8A9A5B` | light foliage, cloth |
| Leaf | `#7E9A4E` | leaves, crops |
| Wood dark | `#5C3D26` | beams, trunks |
| Wood | `#8B5E3C` | planks |
| Wood light | `#A9774F` | fresh-cut wood, crates |
| Rust | `#B5562B` | metal, production roofs |
| Rust light | `#C9733A` | highlights |
| Concrete dark | `#5E5E5A` | ruins, shadows |
| Concrete | `#8C8C86` | walls, rocks |
| Concrete light | `#B4B2A9` | slabs, paths |
| Cream | `#E8DFC8` | cloth, signs, trims |
| Water | `#4E8FA3` | water, glass |
| Snow | `#F2F4F5` | winter variants |
| Lamp yellow | `#F2C14E` | lights, "good" highlights (emissive) |
| Blight purple | `#8E3FD1` | Blight base |
| Blight glow | `#C77DFF` | Blight emissive |

### 2.2 Roof and accent colors by building category (a readability rule)
| Category | Roof / accent |
|---|---|
| Production (stations) | rust `#B5562B` |
| Storage (HQ, warehouse, huts) | blue-grey `#5F7482` |
| Housing | warm red `#A8463A` |
| Military | olive `#5B6B3A` |
| Infrastructure (well, lamp, flag, tower) | cream `#E8DFC8` trims |
| Blight | purple + glow |

Add `#5F7482` and `#A8463A` to the atlas too.

---

## 3. Technical specs (follow exactly)

| Item | Spec |
|---|---|
| Format | **glTF 2.0 binary (`.glb`)**, one asset per file |
| Units and axes | 1 unit = 1 meter; **Y up**; the front of every asset faces **+Z** (toward the camera) |
| Origin | at ground level (y = 0), at the **center of the footprint** |
| Grid | gameplay grid cell = **2 m × 2 m**. A building's footprint must fit inside its cells (§5), leaving a 0.1 m margin per side |
| Material | **one shared material** using the palette atlas (a 256×256 PNG of flat color swatches); UVs map faces onto swatches. Emissive (lamps, Blight) may use a second shared emissive material. No other textures. |
| Triangle budgets | buildings ≤ 1,500 per level; characters ≤ 2,000 (body + outfit); props and nodes ≤ 300; carried-goods props ≤ 80; Beacon stages ≤ 3,000 |
| Collision | add a simple box mesh child named `<name>-colonly` (Godot imports it as static collision); boxes only, roughly matching the solid part |
| Gameplay markers | add **empty nodes** (no mesh) named exactly as in §3.1 so the code can find interaction points |
| Naming | `snake_case`; buildings `<id>_l1.glb`, `<id>_l2.glb`, `<id>_l3.glb`; construction stages `<id>_site_frame.glb` |
| Normals | flat shading (split normals per face) unless noted |
| Scale check | a door is 2.0 m tall; an average character is 1.75 m |

### 3.1 Marker empties (required where they apply)
| Marker name | Meaning |
|---|---|
| `door` | where people enter or exit (usually the +Z side) |
| `op_spot_1`, `op_spot_2`, `op_spot_3` | where an operator stands to work a station (one per operator spot at that level) |
| `input` | where goods are delivered to a station or site |
| `output` | where finished goods are picked up |
| `deposit` | the storage drop-off point (HQ, warehouse, huts) |
| `bed_1` … `bed_4` | sleeping spots (houses) |
| `light` | position of the light source (lamps, lit buildings) |
| `gather_1` … `gather_n` | spots where a gatherer stands at a resource node |

---

## 4. Characters: all human, one shared rig

**Every character is human on one shared humanoid skeleton:** the hero, survivors, fighters, traders, and every enemy (Blight-infected people). One animation set covers the whole game.

- **Base rig and animations:** use a **CC0** rigged humanoid and **CC0** animation set (for example, KayKit Character Animations, CC0). Verify the license (§8). Don't use assets whose license forbids redistribution in a game repository (e.g. raw Mixamo downloads).
- **You design everything on top as modular meshes skinned to the same skeleton:** bodies (2 proportions: broad and slim), heads and hair (6), outfits, role props, gear tiers and infected variants.
- **Required animations** (names exactly):
  - `idle`, `walk`, `run`
  - `gather_chop`, `gather_pick` (scrap and berries), `carry_idle`, `carry_walk`
  - `operate` (working at a bench), `build` (hammering)
  - `attack_melee`, `attack_ranged`, `throw`
  - `hit`, `knocked_out`, `get_up`, `sleep`, `cheer`

  If the base set lacks one, retarget or make a simple keyed version and note it.
- **Attachment bones/sockets:** `hand_r` (tools and weapons), `back` (carried goods), `head` (hats).

### 4.1 Character variants
| Group | Variants |
|---|---|
| **Hero** | 3 gear tiers: Scavenger (patched jacket, pipe) → Ranger (vest, machete or pistol) → Warden (plated coat, axe or rifle). Distinct scarf color: lamp yellow. |
| **Survivors** | 6 casual outfits (mix of cream, sage, rust and blue-grey clothes); random hair and heads |
| **Role props** (shown in hand or on the back) | gatherer: axe or sack · transporter: big back-frame · operator: apron + gloves · builder: hammer + hard hat · fighter: armor vest + weapon · scout: binoculars + hood · medic: cross armband |
| **Fighter armor** | 2 tiers (padding, plates), olive |
| **Trader** | wide hat, scarf, pack |
| **Infected** (all human, same rig) | **Shambler** (torn clothes, purple veins, hunched) · **Runner** (thin, ragged, glowing eyes) · **Brute** (scaled 1.35×, crystal growths on shoulders) · **Spitter** (swollen cheeks, glowing throat) · **Titan** (scaled 3×, large crystals; tri budget 3,000) |

### 4.2 Carried goods (props attached to `back`, ≤ 80 tris each)
Log bundle, scrap sack, food basket, water jugs, plank stack, fuel sack, metal bars, tool crate, medicine box, component crate, ammo box.

---

## 5. Buildings (each at L1, L2, L3 unless noted)

Footprints are in grid cells (1 cell = 2 m). Every building also needs:
- a **construction frame** stage (`<id>_site_frame.glb`: scaffolding plus a partial structure, same footprint)
- a shared generic **ghost/foundation** (one asset per footprint size: 1×1, 1×2, 2×2, 3×3, 4×4)

Levels must look **visibly bigger or better** (an extra floor, more machinery, a better roof) while keeping the same footprint.

| id | Footprint | Category | Notes per level |
|---|---|---|---|
| `hq` | 3×3 | storage | central ruined outpost building with a deposit pad (`deposit`), flag; L2/L3 repaired, bigger |
| `shelter` | 1×2 | housing | tarp and plank lean-to, 2 beds (single level) |
| `house` | 2×2 | housing | L1 plank house (Settlers), L2 two-story with chimney (Engineers), L3 sturdy home with lights and garden (Pioneers); `bed_1`–`bed_4` |
| `warehouse` | 2×2 | storage | open crates → shed → big hangar |
| `woodcutter_lodge` | 1×2 | storage | small hut with a log pile and axe stump |
| `scavenger_hut` | 1×2 | storage | junk-built hut with a scrap pile |
| `forager_hut` | 1×2 | storage | hut with baskets |
| `well` | 1×1 | infrastructure | stone well → hand pump → water tower (small) |
| `fishery` | 1×2 | production | wooden pier hut (placed at shore) |
| `farm` | 3×3 | production | fenced crop field + shed; crops visible |
| `sawmill` | 2×2 | production | saw bench → powered saw → covered sawmill; `op_spot_1..3` |
| `kiln` | 2×2 | production | brick kiln with smoke stack |
| `smelter` | 2×2 | production | furnace with chimney, glowing mouth (emissive) |
| `workshop` | 2×2 | production | workbench under a roof, tools on the wall |
| `ammo_bench` | 1×1 | production | small bench with boxes |
| `herb_garden` | 2×2 | production | planter beds and drying racks |
| `clinic` | 2×2 | production | tent with a cross → small building |
| `electronics_lab` | 2×2 | production | shack with antennas and screens (emissive) |
| `scout_tower` | 1×1 | infrastructure | wooden lookout, tall |
| `barracks` | 2×2 | military | bunk house with a weapon rack |
| `guard_tower` | 1×1 | military | raised platform with a railing |
| `wall` | 1×1 | military | modular segment: plank → scrap → stone (straight, corner, gate variants) |
| `lamp_post` | 1×1 | infrastructure | lamp with `light` marker; emissive bulb |
| `claim_flag` | 1×1 | infrastructure | pole with a cloth flag (single level) |
| `purifier` | 2×2 | infrastructure | machine with a glowing cream/yellow core (pushes back purple) |
| `gathering_hall` | 3×3 | housing | community hall with lights (single level) |
| `beacon` | 4×4 | infrastructure | **4 stages** instead of levels: foundation → tower frame → powered tower → lit beacon (beam emissive) |

**Stations** need at least `op_spot_1` at L1, with more spots added at L2 and L3, plus `input` and `output` markers.

---

## 6. World pieces, nodes and props

| Group | Items |
|---|---|
| **Resource nodes** | trees ×3 (pine, broadleaf, dead), berry bush, junk piles ×3, car wrecks ×2, truck wreck, rock, salvage node (purple-tinged machinery), fish spot marker (all with `gather_n` markers) |
| **Ruins (modular)** | wall straight/corner/broken, floor slab, roof piece, doorway, window, stairs, radio tower (large, ≤ 2,500 tris), rubble piles |
| **Props** | crates, barrels, tarp, fence segments, campfire, caravan wagon (≤ 800), road sign, string lights, bench, cart (decorative only) |
| **Paths** | flat decal-like tiles for dirt path, worn road and paved road (2×2 m, tileable edges) |
| **Blight** | ground patch tiles (tileable), veins, crystal clusters (3 sizes), **nest** (central growth, ≤ 1,200 tris, emissive) |
| **Effects meshes** (simple) | spit glob projectile, gather chips, build dust puff (low-poly sprites or meshes) |

---

## 7. UI icons (SVG)

- **Format:** SVG, 64×64 viewBox, flat style, 2 px rounded outline in `#2B2B28`, palette fills, no text. Legible at 24 px.
- **Sets:**
  - **goods** (11): wood, scrap, food, water, planks, fuel, metal, tools, medicine, components, ammo
  - **roles** (8): gatherer, transporter, operator, builder, fighter, scout, medic, generalist
  - **buildings:** one per id in §5
  - **facts:** working, waiting for input, output full, no operator, night, idle, walking, injured
  - **time:** day, night, spring, summer, autumn, winter
  - **UI:** speed 1× / fast-forward, pause, overview map, people, quartermaster, build, upgrade, demolish

---

## 8. Licensing and provenance (mandatory)

- Prefer **making things yourself.** Third-party files are allowed **only if CC0** (or a license explicitly allowing commercial use *and* redistribution in a game repo). Verify on the creator's official page, not a mirror.
- For every third-party file, add an entry to `logs/04_ASSETS_PROVENANCE.md`: name, creator, official URL, license, date checked, files used, changes made.
- Generated assets: keep the **generator script** (e.g. Blender Python) in `tools/assets/` so anything can be regenerated by changing parameters. Record "original, generated by script X" in provenance.
- No AI image-generator output used as textures, and no traced copies of other games' art.

---

## 9. Recommended pipeline

1. **Blender (headless) with Python scripts:** one script per asset family that builds meshes from parameters (footprint, level, palette swatch), applies the atlas UVs, adds marker empties and `-colonly` boxes, and exports `.glb`.
2. **Contact sheets:** a script that renders each asset from the game's camera angle (about 45° above, from +Z) on a neutral background, at 512×512, and assembles a grid image per batch into `docs/asset_review/<batch>.png`.
3. **Validation script:** checks triangle budgets, the origin at the footprint center, that the footprint fits its cells, required markers present, one material, `.glb` loads.

If you work in another tool, keep the same outputs, specs and review images.

---

## 10. Folder layout (commit only these)

```
assets/models/buildings/<id>_l1.glb … _l3.glb, <id>_site_frame.glb
assets/models/foundations/foundation_<WxH>.glb
assets/models/characters/base/…  (rig, body, animations)
assets/models/characters/parts/…  (heads, hair, outfits, props, gear, infected)
assets/models/carry/<good>.glb
assets/models/nodes/…  assets/models/ruins/…  assets/models/props/…
assets/models/blight/…  assets/models/paths/…
assets/materials/palette_atlas.png  (256×256)  + palette.json (name → hex → UV cell)
assets/ui/icons/<set>/<name>.svg
tools/assets/*.py           (generators, contact-sheet renderer, validator)
docs/asset_review/*.png     (contact sheets)
logs/04_ASSETS_PROVENANCE.md (append entries)
```

Don't modify game code, scenes or data files. The gameplay team wires assets in.

---

## 11. Delivery order (stop for owner approval after Batch 0)

| Batch | Contents | Why first |
|---|---|---|
| **0. Style sample** | `sawmill` L1/L2/L3 + site frame; one survivor in 2 outfits + 1 Shambler, with `idle`, `walk`, `operate`; the palette atlas; 4 goods icons | locks the style; **wait for owner approval** before continuing |
| **1. Economy** (needed first by the game) | foundations; hq, shelter, house, warehouse, the 3 huts, well, fishery, farm, kiln, smelter, workshop, ammo bench, herb garden, lamp post (all levels + frames); resource nodes; carried goods; all survivor outfits and role props; the hero tier 1; goods, roles, buildings, facts, time and UI icons; path tiles | matches development Phase 2 |
| **2. World and combat** | ruins kit, radio tower, caravan wagon, props; scout tower, barracks, guard tower, walls, claim flag, clinic; Blight tiles, veins, crystals, nest; infected Shambler, Runner, Brute and Spitter; hero tiers 2–3; fighter armor; trader | matches Phase 3 |
| **3. Late game** | electronics lab, purifier, gathering hall, Beacon 4 stages, Titan, salvage node, winter snow-cap variants (optional) | matches Phases 4–5 |

**For each batch, deliver:**
- the files
- the contact sheet
- validator output (all checks pass)
- provenance entries
- a short note listing anything that deviates from this brief, and why

---

## 12. Acceptance checklist (every asset)

- [ ] Palette atlas colors only (plus emissive where specified)
- [ ] Within the triangle budget
- [ ] Origin at the footprint center, y = 0; faces +Z; 1 unit = 1 m
- [ ] Footprint fits its grid cells with a 0.1 m margin
- [ ] Required marker empties present and named exactly
- [ ] `-colonly` collision box present (buildings, nodes, large props)
- [ ] Levels are visibly distinct with the same footprint
- [ ] Reads clearly in the contact sheet at game angle and small size
- [ ] Original, or CC0 with a provenance entry; generator script committed
