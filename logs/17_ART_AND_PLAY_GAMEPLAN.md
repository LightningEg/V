# 17 · Art, beauty and gameplay: review and gameplan (2026-12-20)

Review of `main` at `92e3b31` (after PR #32, portrait polish). **This is a proposal.** Nothing here is approved until the owner answers §6. It continues [14_AUDIT_AND_GAMEPLAN.md](14_AUDIT_AND_GAMEPLAN.md). That plan's Stages 0–3 (clean the glass, the town runs itself, one game, a spine) are done. Stages 4 (beautiful), 5 (sound) and 6 (phone test) are still open. This file turns Stages 4 and 5 into concrete steps and adds a gameplay track for minutes 30–120.

> **Owner direction (2026-12-20).** Free play: the game must not limit or tell the player how to progress. Art: stay low-poly and beautify it, with no Minecraft or voxel look. **Built the same day (§8):** free play (on by default) and a first low-poly beauty pass (soft paths, green claimed land, wildflowers, swaying grass, cloud shadows, richer grade). With free play on, G2 (peaceful road) and the goal-row parts of B1 no longer apply. The goal row and teaching only return if the player switches free play off.

## 1. Verdict
The engine room is finished. The shop window is not.
- **What works.** Conservation, atomic trades, saves with recovery, two roads to Engineers, Why? chains, dawn card, hiring, traits, Maintain orders and route reports. A non-trading town reaches Settlers in about 20 minutes. The perspective follow camera (FOV 38°, 50° pitch) and the orthographic map are built. The UI kit is consistent (one panel style, icon chips, tabular numbers).
- **What holds it back:**
  1. **It still looks like a tool, not a place.** The ground is one olive plane with flat orange-brown rectangles. The HQ is a grey box. Villages are boxes. There is no water, no height and no visible weather.
  2. **The camera shows a roof, not a town.** On a 540×960 screen the HUD and the bottom controls cover about 48% of the height. The HQ roof fills most of what's left.
  3. **Minute 120 looks like minute 30.** The town stops growing for a player who doesn't trade, and nothing visible changes.
  4. **Silence.** The repository has no audio files, only synthesized beeps.

## 2. What was rendered (desktop xvfb, not a phone)
`tests/audit/audit_play.gd` (legacy reference bot, seed 1, 540×960, Godot 4.4.1 GL Compatibility with software GL). Captures at minutes 0–120, with every sheet at minutes 20, 60 and 120. Views are rebuilt through save → load.

| Minute | People | Homes | Stations | Sections | Coins |
|---|---|---|---|---|---|
| 10 | 5 | 3 | 2 | 2 | 0 |
| 20 | 10 | 6 | 4 | 3 | 60 |
| 30 | 15 | 6 | 4 | 3 | 60 |
| 45–120 | 18 | 6 | 4 | 3 | 60 |

The legacy bot can't trade. The trade bot reaches Engineers at 44–48 minutes (logs/14 §5c), so this flat line is the *peaceful, non-trading* player's experience, not the only one. A real player who doesn't find the trade road still sees this flat line.

## 3. Art and beauty findings
| # | Finding | Evidence |
|---|---|---|
| A-1 | **Screen budget.** Top HUD about 200 px, then the status line, joystick and 5-tab bar about 280 px. The world gets about 480 of 960 px, and the HQ roof fills most of it. | every world shot |
| A-2 | **Ground.** A flat olive plane. Paths and claimed pads are hard-edged saturated orange-brown rectangles. Cobble paving reads as grey confetti. This is the biggest single source of ugliness. | m060/m120 world and overview |
| A-3 | **Placeholders where the eye lands.** HQ L1–L3 (A1 ◐), HQ storage piles (A10 ✗), village houses and stalls (A11–A14 ◐), finds (A18 ✗), river and bridge (A21 ✗), border marker (A22 ✗). The asset list has 12 ✗ and about 10 ◐ rows. | master §8.2 |
| A-4 | **Sparse, flat town.** Sections are large and buildings are small, so the map shows mostly grass. There is no landmark, height or vertical accent apart from the HQ. | m120-overview |
| A-5 | **Crowds at the pad.** Idle people stand on the HQ pad. There's no life elsewhere (benches, doorways, fields). | m060/m120 world |
| A-6 | **Text that never retires.** "SAFE HQ · walk past trees or scrap to gather" is still shown at minute 120. In the capture, the "Map · tap land…" hint stays on screen over the Explore, Build and Trade sheets (verify with real input: the capture opens sheets by script). | m020–m120 |
| A-7 | **Map overview.** Map icons sit on roofs, claimed tiles are saturated brown, and fog reads as scattered blue debris. | m010/m120 overview |
| A-8 | **Two map looks.** The Explore ring is an abstract dark grid. The valley map is a 3D view. | m060-explore |
| A-9 | **No audio assets.** `slice_sound.gd` synthesizes everything (M6-04 todo). | `find assets -name '*.ogg'` is empty |

Already present, so build on these rather than redo them: a gradient sky and depth fog (`backdrop.gd`), a winter snow tint (`look_pass.gd set_winter`), particles (`fx.gd`), scatter (`scatter.gd`), L2/L3 house accents and paving (`town_look.gd`), and carry props (`assets/models/carry`).

## 4. Gameplay findings
| # | Finding | Evidence |
|---|---|---|
| P-1 | **No second act without trade.** The non-trading town plateaus at 18 people, 6 homes and 4 stations from minute 30. Coins stay at 60. The goal row says "visit Ashforge's stall" from minute 20 to 120. | table §2 |
| P-2 | **The hero's mid-game job is thin.** Once Auto jobs and Maintain run the town, the hero deposits and walks to stalls. Clearings, finds and scouting are the hero's natural mid-game work, but Finds (M6-03) is still todo. | tasks/STATUS.md |
| P-3 | **Thin winter buffers.** At minute 60 Facts shows heating for 6 houses at 6 fuel a day, with fuel for 1.0 day, and water for 0.3 days. This can be good tension if forecast early. Otherwise it's a surprise. | m060-facts |
| P-4 | **Facts after Continue.** Wood shows "nothing made or used yet" at minute 60. This is probably because the rate window restarts on load. A returning player sees blank rates. Verify, then keep the rates across saves or say "measuring since you returned". | m060-facts, `facts_data.gd:63` |
| P-5 | **Open owner calls are blocking tuning.** logs/14 Q5–Q12: player type, art direction, music licence, session length, Engineers timing, m7 window, idle target, full-storage carry. | logs/14 §6 |

## 5. Gameplan
Order: **frame, then ground, then buildings and life, then sound. Run the gameplay track alongside.** Each step must keep the existing tests green, add a rendered before/after pair at 540×960 (minutes 0, 20, 60 and 120, noon and dusk), and respect the art budgets (buildings ≤ 1,500 triangles, props ≤ 300, one palette atlas). No new game systems without approval. The approved cards are noted where they exist.

### Beauty track
| Step | Work | Done when | Size, cards |
|---|---|---|---|
| **B1 · Let the town breathe** | Merge the goal row into the HUD as a single line. Retire the status pill after the opening deposits. Collapse the bottom bar to icons with a small label. Fix the hint that lingers over sheets. Retire teaching text once its step is done. Default follow distance about 16 m, framing the hero in the lower third so buildings ahead show their fronts. | At 540×960 the UI covers ≤ 35% of the height at minute 20, the HQ roof never fills more than a third of the view, and no teaching line shows after its step | S. §6.14 clean UI, A-1, A-6 |
| **B2 · Ground and light** | Terrain shader with low-frequency colour noise (2–3 grass tones, dry patches) and per-season tint. Replace dirt rectangles with soft-edged worn paths (vertex or decal blend). Pads use a muted earth tone from the palette. Paving is a real tile texture. Gentle rolling height outside the town with a valley-rim backdrop. Grass tufts, flowers and rocks via `scatter.gd`. A warmer key light and softer shadow at noon, a long golden dusk, lit windows at night. | The before/after set is approved by the owner, and the overview reads as a valley, not a spreadsheet | M. §6.11, §8.1.6, A-2, A-4 |
| **B3 · Water** | One river or stream strip with banks and a 1×3 bridge (A21), placed on a seed so it never blocks the starting routes. Visual only at first. Pathing uses the bridge. | Valley map and follow view both show water, and the routes tests stay green | M. A21 (needs Q-B in §6) |
| **B4 · Buildings that grow** | HQ L1 tent and crates → L2 hall → L3 hall with a radio mast (A1). HQ storage piles that grow with stock (A10). Three village styles (A11–A15). Trading post (A2). Every building gets one tall unique silhouette feature (§8.1.1). | A phone-sized silhouette test identifies every building without colour, and HQ level is readable at a glance | M–L. A1, A2, A10–A15 |
| **B5 · Life** | Idle people spread to doorways, benches and fields instead of the HQ pad. Visible loads on every carrier. Moments N21 (arrival walk-in and wave), N22 (level-up scaffold puff), N25 (dawn chimneys, doors open). Effects V1 smoke, V4/V5 pops, V15 site frames filling. | In a 60-second clip at minute 60, at least 5 distinct visible activities, with no crowd on the pad | M. §8.3, §8.4 |
| **B6 · Map polish** | One map style for the valley and Explore. Icons beside roofs, not on them. Claimed land is a soft tint and edge, not a fill. Fog is a soft mist edge (V10). | One legend serves both views, and no icon covers a building | S–M. A-7, A-8, U12 |
| **B7 · Sound** | 2–3 calm music loops, day and night ambience (birds, wind, crickets), about 10 world sounds (saw, hammer, coins, door, water), soft UI ticks. A mixer with 3 sliders. | No silent stretch in 10 minutes, no alarms on Relaxed, the owner approves the mix | S–M. M6-04, needs Q7 |

### Gameplay track
| Step | Work | Done when | Size, cards |
|---|---|---|---|
| **G1 · Something new every 10 minutes** | Finds (M6-03) on the seed (M6-01), so walking out pays: survivor camp → a recruit, cache → goods, ruin → a blueprint, lookout → reveals land. The starting crew varies by seed (M6-02). | In a 120-minute run every 10-minute window has at least one new visible thing (building, level, find, village level, season) | M. M6-01–M6-03 |
| **G2 · A peaceful second road** | P-1: a player who never trades should still reach Engineers, slower. Make the goal row offer the local Smelter road when the stall road is idle for 10+ minutes, and show which road is shorter now. Uses the existing two roads. No new system. | The legacy and counts bots reach Engineers within 120 minutes without trading, and the trade road stays faster | S–M. M5-09 follow-up |
| **G3 · Give the hero a mid-game** | The hero's work after automation: finds, clearings with strength words, carrying a rush order, opening a village. Each trip ends with a visible reward (coin pop, goods pop, a new map icon). The dawn card suggests one hero trip per day. | In the human-play script, each in-game day offers at least one hero trip worth taking, with a stated reward | S. Uses G1, B5 |
| **G4 · Winter as a plannable event** | Forecast heating and water from Settlers on, in the dawn card and the Facts sheet ("fuel lasts 1 day, winter in 10"). Fix P-4. Small buffer tuning only if the long bots show a stall. | No bot run hits an unforecast shortage, and Facts shows rates after Continue | S. Needs `--long` if tuned |
| **G5 · Phone and people** | 120-minute soak (M6-05), phone test kit (M6-06), owner plays 3 × 15 minutes, fix the top 10 frictions. The frame budget (95th percentile ≤ 33 ms at 24 and 48 people) is checked after every beauty step, not only at the end. | Master §12.1 items checked on a real phone | M. M6-05–M6-07 |

**Suggested order:** B1 → B2 → G2 → (B4 + G1 in parallel) → B5 → G3 → B3 → B6 → G4 → B7 → G5. B1 and B2 change every screenshot after them, so they come first. G2 fixes the worst gameplay hole with little code. Water (B3) waits for the owner's answer.

**Quick wins (each under a day):** retire the "SAFE HQ" line after the opening; fix the lingering map hint; soften path edges and mute the pad colour; spread idle people off the pad; keep Facts rates across Continue.

## 6. Questions for the owner
- **Q6 (open since 12-17) · Art direction.** (a) Warm post-collapse: dusty golds, rust, sage and lamp-lit evenings, matching the current palette. *Recommended.* (b) Bright and cosy, with saturated greens and clean whites. Everything in B2–B5 follows this choice.
- **Q7 (open) · Music.** CC0 or licensed tracks, or original only? B7 waits for this.
- **Q-A · Screen budget.** OK to merge the goal row into the HUD and shrink the bottom bar to icons (B1)?
- **Q-B · Water.** A river is in the asset list (A21) but changes pathing. Visual only with a bridge (*recommended*), or a gameplay feature (fishing, water source), or skip it for R1?
- **Q-C · Peaceful road (G2).** Should a non-trading town reach Engineers within 120 minutes? *Recommended: yes, slower than trading.*
- Q5, Q8–Q12 from logs/14 §6 remain open.

## 7. Evidence and limits
- **Ran:** Godot 4.4.1 `--import`, then `tests/audit/audit_play.gd` under xvfb with software GL, seed 1, legacy bot, 120 minutes, 36 captures at 540×960. No runtime code changed, so the quick gate was not run.
- **Not done:** no phone test, no human playtest, no trade-bot render, no dusk or winter capture, and no frame-time measurement. P-4 and the lingering map hint (A-6) were seen in scripted captures that reload saves and open sheets by script. Confirm both with real input before fixing.

## 8. Built on 2026-12-20 (desktop headless and xvfb, no device)
- **Free play** (`display_profile.free_play`, default on, Menu → Settings): the goal row is hidden unless a fight, a walk or a timed run uses it. Teaching steps never run. The "SAFE HQ · walk past trees…" and "Explore wood, scrap and food clusters." hints are gone. People, Build, Trade, Map and Facts show from the start. Every blueprint building is owned (granted into the save, kept after a reload or switching off). Tests that cover the guided start set `world.free_play = false` before boot. New suite `tests/free_play_tests.gd` (13 checks).
- **Beauty pass** (view only): dirt and worn path cells are soft-edged 3.4 m patches coloured in world space, so neighbours merge into one trail (`world_props.gd` SOFT_PATH). Claimed land is lightly trodden grass instead of brown (worn 0.45 → 0.12). Wildflower drifts (420 stems and heads, muted palette) and grass that sways in a light wind (`scatter.gd`). Slow cloud shadows on the ground (`look_pass.gd`). Saturation 0.92 → 1.0.
- **Side effect measured:** the legacy reference bot (seed 1, 120 minutes, capture run) reached Engineers with 26 people, 8 homes and 9 stations at minute 60. Before free play it held at Settlers with 18 people, 6 homes and 4 stations.

## 9. Built on 2026-12-20, second round: camera, HQ levels, villages (desktop headless and xvfb, no device)
- **Camera:** follow distance 14.5 → 17.5 m (zoom range 9–22 m), pitch 50° → 48°, and the look point 3.0 m ahead of the hero (was 1.3). The hero sits lower on screen, with more of the town ahead. `data/balance.json` camera block. The milestone B check now compares against the rig's own offset.
- **HQ levels** (`scripts/view/look/hq_look.gd`, master A1): Survivors show a timber-and-canvas camp (deck, low plank walls, canvas roof, radio table with a lantern, crates, barrels, flag). Settlers show the concrete post. Engineers and up add a rooftop lookout with windows that light at dusk with the houses, a radio mast with a dish and a red beacon, and a flag. The collider and pad are unchanged.
- **Village styles** (`scripts/view/look/village_look.gd`, master A11–A14): Timberhold has log cabins with stone chimneys, timber stacks, a sawhorse and pines. Greenrow has whitewashed cottages with thatch, shutters and flower boxes, garden beds and a picket fence. Ashforge has dark stone houses with slate roofs, ember-topped chimneys, and a forge with a glowing hearth, anvil and coal. Each stall is striped in its village's colours and shows its goods (logs and planks, baskets of produce, metal bars). Each village is one merged mesh plus one glow mesh. Vertices: Timberhold 7,020, Greenrow 5,028, Ashforge 2,412.
- **Shared tool:** `scripts/view/look/mesh_kit.gd` builds flat-shaded vertex-coloured meshes from boxes, gables and cylinders in one draw call.
- **Tests:** new `tests/look_levels_tests.gd` (12 checks). Capture script `tests/audit/look_levels.gd`.
- **Not done:** HQ storage piles (A10), village traders' outfits (A15), and phone frame time with the new meshes.
