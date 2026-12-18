# 14 · Visual and gameplay audit, and the gameplan to make it good (2026-12-17)

Audit of `main` at `ca36f4a` (V2 Frontier & Trade). This file holds the findings, the staged plan and the owner questions. The illustrated version with screenshots is the private claude.ai page "Outpost audit and gameplan" (https://claude.ai/artifact/HT2mouY9YzVf2dxufabk7y, visible to its owner only).

**Status of this plan:** questions 1–4 were answered by the owner on 2026-12-17 (see the box in §6). Questions 5–8 are still open. **Stage 0 is done (2026-12-17, see §5a).** It does not replace `13_R1_EXECUTION_PLAN.md`. It reorders and adds to it (§5 maps each stage to the cards).

## 1. Verdict
Outpost has strong bones and no spine yet.
- **What works.** The core idea (distance and hands as the economy, calm rules, villages with personalities) is distinct. The engine room is good: conservation, atomic trades, saves with recovery, a deterministic sim and a pacing bot. Settlers lands in 18–20 min on every seed. The Facts sheet has the right voice. The art kit is consistent.
- **What blocks it:**
  - The self-running town stalls.
  - Nothing new happens after Settlers.
  - There are 26 building types, 17 goods, 4 combat models, 2 maps and 2 trade screens before the core loop works.
  - A top-down orthographic camera, floating leftovers and a blank menu make it look like a debug build.

## 2. Measurements (headless/desktop only)
| Measure | Result | Target |
|---|---|---|
| Settlers, reference bot (`m7_report`, 150 min) | seed 1: 20.0 · 2: 18.0 · 3: 20.0 · 7: 18.0 min | 15–25 |
| Engineers, same runs | not reached on any seed | 60–100 min |
| Town after minute ~40 (seed 1) | 18 people, 6 homes (3 houses + 3 shelters), 4 stations, flat until minute 150; metal/tools/medicine 0 throughout | keeps growing |
| Hero share of carrying | 80% on all four seeds (seed 1: 1,646 hero / 403 workers) | under 30% (delegation) |
| Worker idle, seed 1 | Haulers 62%, wood 86%, scrap 92%, food 82%; sawmill "no operator" 88% | — |
| Automatic jobs ON + build-only plan (`tests/audit/auto_jobs_run.gd`, seeds 1–3, 60 min) | frozen by minute 30 on every seed: 4 people, 2 homes, 2 stations, no claim; stock wood 24 / scrap 18 / food 28 for the rest of the hour | reaches Settlers ≤ 25 min |
| Visual smoke 540×960, 450×1000, 480×800 | 97/97 | green |
| HUD height | 144 px at minute 0; about 250 px after Settlers (goal row takes 4 lines) | ≤ 190 px |

The rendered playthrough (`tests/audit/audit_play.gd`) matched the bot. Settlers came at minute 18. People were 6 at minute 10, 16 at 30 and 18 at 120. Stations stayed at 4 from minute 15 to 120. The minute-120 overview looks like minute 30 with worn paths added.

## 3. Gameplay findings
- **G1 · Critical: the self-running town soft-locks.**
  - Storage reaches 120/120 because the default stock limits let planks fill to 30 and water to 20.
  - The first claim needs 30 wood + 20 scrap + 6 food, plus the protected reserve of 10 / 6 / 4. That's 40 / 26 / 10, which no longer fits.
  - Nothing on screen names the blocker.
  - This is the M1-13 "acceptance NOT MET" lock, still open. V2 made Automatic jobs the default on top of it.
- **G2 · Critical: there is no spine after Settlers.**
  - Engineers needs a supplied L2 house, so it needs tools.
  - The goal row points at the slow road: Friendly with Ashforge, then the smelter blueprint. Ashforge also sells tools directly.
  - Both roads are unguided hero trading until a Trading post and a visited village exist.
  - The bot cannot trade, so the post-Settlers pace is unmeasured and these numbers are a lower bound.
- **G3 · High: the hero is still the labourer** (80%). M5-05, "the hero gathers only on tap", is still to do.
- **G4 · High: the hands split is automated away.**
  - The master names three tensions: the wood split, the hands split, and now versus later.
  - V2's default of "people staff themselves" removes the hands split, and does it badly (G1).
  - The teaching step "Set 2 people to gather" becomes meaningless.
  - V2's "no hints" also conflicts with the master's goal-row teaching.
- **G5 · Medium: the first numbers mislead.**
  - The HUD shows 12 wood, but 2 are spendable (10 are reserve). A 10-wood Shelter looks affordable and isn't.
  - The goal row says "wood 0/12" (it counts deposits) while the HUD says 12.
- **G6 · High: system sprawl.**
  - Combat comes in four forms:
    - the hero action fight at the practice nest next to HQ;
    - legacy raids with gate HP and a deaths budget (hidden on Relaxed; the gate label still shows);
    - nests with guard groups;
    - the V2 army (types with hp/damage, armour, barracks, expeditions with deaths).
  - The master's own model, strength words on a nest card (M5-03), is not built.
  - Trade has two surfaces: route cards on Trade, plus lists, coin floor and escorts on Market.
  - There are two maps: the Valley grid and the Explore ring, which has no legend.
  - V2's "fighters can die" conflicts with master calm rule C2.
- **G7 · Medium: speed-up fights the UI.** Opening any sheet cancels fast-forward ("Observation canceled"), which contradicts C5/U8 (watch the effect while changing it).
- **G8 · Medium: coins have little pull.**
  - Raw goods sell for about 1.4 coins (value 2 × sell ratio 0.7).
  - A town that doesn't send the hero trading has 0 coins at minute 120.
  - Coin sinks are spread across blueprints, the army, Market, post upgrades and outer-land claims.

## 4. Visual findings and bugs
- **V1 · Camera.**
  - The camera is orthographic, size 13.2, at 45°: mostly roofs, and the town never fits at 1×.
  - Master §6.11 (perspective, FOV 38°, about 50° pitch) is not built.
  - A test render with only the camera changed shows building fronts and depth. It also exposes V2.
- **V2 · The world** is one flat olive plane with grid lines. Fog is drawn as black slabs, and beyond the walls there's a grey void. There is no height, water, rim or sky.
- **V3 · Leftovers.**
  - "NORTH GATE 100/100" still floats on Relaxed.
  - A practice nest with three infected stands about 13 m from HQ.
  - Every building door has a sage disc.
  - Low-contrast status lines float under the HUD.
  - The "SAFE HQ · automatic deposit and recovery" pill remains.
  - The old WOOD/SCRAP/FOOD words are already icon bubbles (`label_bubbles.gd`).
- **V4 · The HUD exceeds 190 px after Settlers.** The smoke test only measures minute 0.
- **V5 · Layout bugs.**
  - The ≡ menu shows blank buttons.
  - The minimap covers the joystick and gather bar.
  - In overview, the HUD pill, context button and joystick hide the bottom third.
- **V6 · Sheets.**
  - Each opens with an empty header band.
  - People cuts off the Guard row.
  - Trade is nearly empty until late.
  - Explore has no legend.
- **V7 · Little life.** Idle people crowd the HQ pad, and after minute 30 nothing visible changes.
- **V8 · Sound** is synthesized beeps only (M6-04 still to do).
- **V9 · First launch** opens a paused, full-screen "Field guide · DEMO 0.20" with an old checklist. That contradicts §3.1 "no tutorial walls".

| # | Defect | Where |
|---|---|---|
| B1 | ≡ menu buttons render blank (menu unusable) | `scripts/ui/slice_hud.gd:324` `_button` sets `clip_text=true` with no min width; menu anchored at `:261` |
| B2 | Minimap overlaps the joystick and gather bar | `scripts/ui/mini_navigation.gd:15–20` |
| B3 | HUD grows past 190 px after Settlers | `scripts/world/bootstrap_world.gd:1255` appends `_engineers_steps()` to the goal row |
| B4 | "NORTH GATE 100/100" floats on Relaxed | `scripts/world/bootstrap_world.gd:3062` |
| B5 | Storage fills with processed goods; the first claim becomes impossible with no message (G1) | `balance.json jobs.default_max_stock` vs the claim cost + `economy.reserve` |
| B6 | Stock chips include the protected reserve (G5) | `scripts/core/slice_inventory.gd:412` vs the HUD chip |
| B7 | Text size 115%/130% leaves the HUD at 144 px (check intent) | visual smoke log |
| B8 | `construction_tests` 47/48 and `release_tests` 30/31 still red | `tasks/STATUS.md` |

## 5a. Stage 0 result (2026-12-17)
Desktop/headless evidence only, not a phone:
- quick gate 41 suites, 2170/2170;
- visual smoke 117/117 at minute 0, minute 20 (Settlers, 10 people) and minute 60 (18 people).

| Item | Result |
|---|---|
| B1 | Menu keeps 240 px; every caption fits (`slice_hud.gd` `MENU_WIDTH`) |
| B2 | Minimap bottom sits above the joystick ring and the interaction pill slot; hidden if it would reach the top bar (`minimap_clearance()`) |
| B3 | Goal row is one line; the Engineers steps are in the goal card, only under the Engineers goal |
| B4 + world text | Relaxed shows no gate caption, region names, opportunity captions, or floating People/save lines. Village signs show in the overview only; nest signs are danger bubbles. Standard and Challenge keep their signs. Opportunity buttons name the site ("Help survivor", "Meet trader") |
| Door discs | Shown only in build mode |
| First launch | Relaxed starts in the world; Help stays in the menu. "DEMO 0.20" is removed |
| B6 | Chips show spendable stock; the tooltip splits "kept as reserve" from "promised to building sites" |
| B7 | Not a defect: fonts scale 17→22 px inside fixed 144 px rows (pinned by a test) |
| B8 | Both suites were stale (M3-04 foragers; M4-01 calm-nest rings). Tests updated without loosening: construction 48/48, release 32/32 |

Left for later:
- the guide's "YOUR FIRST EXPEDITION" checklist still lists the legacy steps (depot or guard post, economic policy) rather than the teaching steps;
- the "Session restored safely" toast shows after every load;
- the player locator ▼ glyph is the only mark over the world.

## 5. Gameplan
Order: **loop first, then cut, then beauty.** A beautiful stall is still a stall, and every system cut is one fewer to polish. The camera swap is cheap, so it can run alongside Stage 1 once approved.

| Stage | Work | Done when | Existing cards |
|---|---|---|---|
| 0 · Clean the glass (S) | Fix B1–B4, B6–B8. Remove door discs and floating status lines. No paused guide on Relaxed first launch; drop "DEMO 0.20". Extend the visual smoke to minute-20 and minute-60 saves. | Smoke green at 3 game stages; HUD ≤ 190 px; no text over the world except the selection | new cards |
| 1 · The town runs itself (M) | Break the storage lock: stock limits in days of use, raw goods first for a pending claim, claim card names the blocker. Apply Q1. Hero gathers on tap. A bot that trades (stall, Trading post, one route). | 3 seeds × counts and auto bots reach Settlers ≤ 25 min; hero carry < 30%; worker idle < 50% | M1-13 acceptance, M5-05, part of M5-09 |
| 2 · One game (M–L) | One combat (nest strength words + Guards count); retire the arena fight, raids/gate and guard groups; army and expeditions per Q2. One trade surface (routes; Market lists into route cards). One map. V2 extras gated by tier per Q3. Split `bootstrap_world.gd` (3,631 lines) as it's touched. | ≤ 9 player-facing screens on Relaxed; legacy paths deleted; gate green | M5-03, M5-04, new cut cards |
| 3 · A spine for minutes 20–120 (M) | Ambitions, growth from three sources, dawn card, "Why?", autosave. Two roads to Engineers (buy tools or smelter), with the goal row pointing at the shorter. Nearest hub. L2/L3 houses and paving that look different. Something new every ~10 min. | Bot Engineers 60–100 min; minute 120 visibly differs from minute 30 | M5-01, M5-02, M5-06, M5-07, M5-08, M5-09, M4-11, M4-12 |
| 4 · Beautiful (M–L) | Perspective follow camera plus orthographic pinch-out map. Terrain height and colour variation, water, valley-rim backdrop, soft edge fog, sky gradient, season tint. Grid only in build mode. Idle and work animations; dusk walk home with lit windows. | Before/after shot set approved; owner phone ≥ 30 FPS at 24 and 48 people | master §6.11, §8 |
| 5 · Sound and feel (S–M) | 2–3 calm music loops, ambience, about 10 world/UI sounds, the micro-interactions in §6.10 | No silent stretch in 10 minutes; no alarms | M6-04 |
| 6 · Phone test and R1 (M) | 120-min soak, phone test kit, R1 notes; owner plays 3 × 15 min; fix the top 10 frictions | Master §12.1 items checked | M6-05, M6-06, M6-07 |

## 5b. Stage 1 and 2 results (2026-12-18, desktop headless, no device)
| Measure | Before (audit) | Now | Target |
|---|---|---|---|
| Settlers, counts bot (seeds 1–3) | never (auto jobs) / legacy 18–20 | 19.7 · 19.7 · 21.5 min | ≤ 25 ✓ |
| Settlers, Balance bot | — | 20.1 · 20.6 · 20.4 min | ≤ 25 ✓ |
| Hero share of carrying | 80 % | 4 % | < 30 % ✓ |
| Worker idle, last in-game day at 40 min | 62–92 % | 41–66 % (top reason "storage full") | < 50 % ✗ (5 of 6) |
| Trade bot: route / Engineers | no trading | route 33–35 min · Engineers 46 / – / 46 min | route ≤ 40 ✓ · 60–100 ✗ |
| Screens on Relaxed | 26 | 9 | ≤ 9 ✓ |
| Quick gate / visual smoke | 41 suites / 117 | 46 suites PASS / 100/100 | green ✓ |
| Legacy m7 Settlers window | 18.0 median | 11.4 median (founders move in) | 15–25 ✗, owner call |

## 5c. Stage 3 and the playtest pass (2026-12-18, desktop headless and xvfb, no device)
Stage 3 (M5-01 Ambitions, M5-02 growth, M5-06 dawn card, M5-07 Why?, M5-08 dawn autosave, M4-11 section card and claim cost, M4-12 hubs, M5-09 bot to Engineers, town looks L2/L3 and cobble paving) merged on `s3-integrate`, then a playtest pass: `tests/audit/human_play.gd` plays the first minutes with real touch input (thumbstick drags, button taps found by caption) and follows the goal row through the seven first steps.

Defects the playtest found and fixed (each covered by `tests/play_flow_tests.gd`, which fails without the fix):
- **Full storage froze building.** With storage at 80/80 every person waited at the HQ holding a load; the newly named Maker held wood too, so the Shelter site never started and nobody carried its reserved wood. A person whose load cannot be stored now carries it to a site that still lacks that good, like the hero's backpack; the site's reservation shrinks by what it accepts (no goods made or lost).
- **An empty "Build · Nothing here yet" sheet stayed on screen** after a building was placed (a re-layout during the slide-out killed it).
- **A site placed with no Maker** gave no hint; the message and the Undo toast now say "needs a Maker (People)".
- **The last first step was a dead end**: "Trade with a village" with no Trade button until a village is found; it now says "Find a village (⚑ on the Map) and walk to its stall" until one is found.
- Wording: the first goal says the hero carries ("Hero: carry wood & scrap to HQ"), the HQ hint says how gathering works until those deliveries are done, locked buildings say what unlocks them ("set jobs in People first"), newcomers' toast says where to give them jobs, "1 spot", the stall's price dot no longer covers the good's name, and the pack/coins line sits under the stall title.

| Measure | Stage 1+2 | Now | Target |
|---|---|---|---|
| Settlers, counts bot (seeds 1–3) | 19.7 · 19.7 · 21.5 | 20.0 · 19.4 · 21.2 min | ≤ 25 ✓ |
| Settlers, Balance bot | 20.1 · 20.6 · 20.4 | 20.2 · 20.5 · 21.6 min | ≤ 25 ✓ |
| Hero share of carrying | 4 % | 4–5 % | < 30 % ✓ |
| Worker idle, last in-game day | 41–66 % | counts 35 · 54 · 50 %, balance 35 · 72 · 60 % (top reason "storage full") | < 50 % ✗ (4 of 6) |
| Trade bot: route / Engineers (120 min) | route 33–35 · Engineers 46 / – / 46 | route 34.1 (seed 1) · Engineers 45.6 · 44.3 · 47.8 min | route ≤ 40 ✓ · 60–100 ✗ (early) |
| Quick gate / visual smoke | 46 suites / 100 | 50 suites PASS / 119/119 | green ✓ |
| Legacy m7 Settlers window | 11.4 median | 10.9 median (10.5 · 10.9 · 13.4) | 15–25 ✗, owner call |

Playtest walk-through (desktop xvfb, 540×960): with the fixes a person following the goal row places a Shelter and a Sawmill, both built by day 1; House and Well queue as Plans until planks exist and are built by day 4; the walk east completes; the trade step now points to the Map. Not measured: feel, touch on a phone, performance on a phone.

## 6. Questions for the owner
> **Owner answers (2026-12-17).** Q1 (a): Automatic jobs **off** by default, with a prominent "Balance for me" button. Q2 (a): R1 fighting is **nest clearing with strength words only**, and **nobody dies**; the V2 army and expeditions wait for R2. Q3 (a): keep the V2 extras' code, but **hide each until its tier**. Q4 (a): **loop first**: Stages 0 → 1 → 2 → 3, with the perspective-camera swap alongside Stage 1. These supersede the matching V2 "As built" rules (auto-staff default, fighters can die).

> **Owner answers for Stage 1 (2026-12-17).**
> - **The hero keeps automatic gathering** when standing near resources. This supersedes card M5-05 and the master's "auto-gather toggle removed".
> - No button or key may pilot the hero to a place ("like the HQ button that moves me to HQ"): the guided walks go, and Retreat during a fight stays.
> - The automatic deposit at HQ and depots is replaced by a **Deposit** button; healing on the HQ pad stays automatic.
> - The Auto attack button and the automatic hand-over at stations, sites and houses stay.
> - The Automatic jobs switch moves into the People sheet's More section; Balance for me goes to the top.
> - The pending land claim is **derived** (no new mechanic, no save change for it).
> - Defect reported by the owner: the move joystick blocked the station card's Upgrade button. Fixed in 09378d5.
>
> **Owner answers, Stage 1 pacing (2026-12-17).**
> - **Claim saving: houses first.** The town saves for the next claim only once every built house is supplied; until then the claim card says "Saving after houses are stocked". Still derived, with no button. (Measured: always saving put Settlers at 28–29 min for the Balance bot; never saving gave 24–26.)
> - **Founders move in.** The starting crew moves from shelters into free beds in supplied houses and counts toward Settlers. No number changes.
> - **Engineers at 48–50 min with a trade route** (target 60–100): decided in Stage 3 with the "two roads" spine; no retune now.
> - **Testing:** build every round first; one full test pass after all rounds are finished.

1. **Who staffs the town?**
   - (a) Automatic jobs off by default, with a prominent "Balance for me" button. *Recommended.*
   - (b) On by default, as now, once G1 is fixed.
   - (c) On, with the job rows hidden.
2. **Fighting in R1, and can anyone die?**
   - (a) Nest clearing with strength words only; nobody dies; army and expeditions wait for R2. *Recommended.*
   - (b) Keep the V2 army and expeditions, with deaths only beyond the valley.
   - (c) Keep everything, including the hero action fights.
3. **V2 extras** (frontier, Market, 7 goods, 9 buildings):
   - (a) Keep the code, and hide each until its tier. *Recommended.*
   - (b) Visible from the start, as now.
   - (c) Off `main` until R2.
4. **Order of work:**
   - (a) Stages 0 → 1 → 2 → 3, with the camera swap alongside Stage 1. *Recommended.*
   - (b) Looks first (Stages 0 and 4).
5. **Who is the player?** Hands-on or hands-off? This sets the defaults for jobs, the hero and speed.
6. **Art direction.** Bright and cosy, or a warmer post-collapse mood? Low-poly either way.
7. **Music.** Are CC0/licensed tracks OK, or original only?
8. **Session target.** Is it still 10–20 minutes that finish one visible thing (C6)?

**Open after Stage 3 and the playtest pass (2026-12-18):**

9. **Engineers come early.** With the "two roads" spine the trade bot reaches Engineers at 44–48 min (target 60–100). Slow the second road, or move the target to 40–60?
10. **Legacy m7 window.** The legacy bot's Settlers median is 10.9 min (window 15–25) because founders move in. Retire the legacy window (counts and Balance bots pass ≤ 25), or slow Settlers?
11. **Idle target.** The last-day idle is 35–72 % with "storage full" on top. Bigger starting storage, accept a higher idle while storage is full, or measure idle without the storage-full waits?
12. **Full storage and building sites.** The deadlock fix lets a person whose load cannot be stored carry it to a site that needs it, as the hero can. It moves no goods outside the ledger. Keep it?

## 7. Evidence and limits
- **Ran.** Godot 4.4.1 import. Visual smoke 97/97. `tests/audit/audit_play.gd`: a rendered fresh game driven by the reference bot, captured at minutes 0–120 with every sheet at 20, 60 and 120. `m7_report` 150 min on seeds 1, 2, 3 and 7. `tests/audit/auto_jobs_run.gd` on seeds 1–3, 60 min. `tests/audit/cam_preview.gd`, where only the camera changes, in the capture script.
- **Method caveat.** Views were rebuilt through save → load, so some shots show the "Session restored" toast.
- **Not done:**
  - No phone or device test.
  - No quick gate, since no game code changed.
  - No human playtest.
  - The bot cannot trade, so post-Settlers numbers are a lower bound.
