> **Superseded (2026-12-08)** by [`design/outpost_pack/OUTPOST_MASTER.md`](../design/outpost_pack/OUTPOST_MASTER.md) and [`13_R1_EXECUTION_PLAN.md`](13_R1_EXECUTION_PLAN.md) wherever they disagree. Kept as history.

# Game plan — Phase 3 (proposed 2026-12-08, awaiting owner approval)
Status: **Phase 3 (P1–P3) implemented 2026-12-08** on the owner's answers below; P4 (playtest build from CI) pending. Written after the owner's first hands-on play of the Phase 2.5 build.

## 1. Owner request (cleaned up)
> I played the game. It feels fairly smooth. Here is what I want next:
>
> 1. **Grid-based building with free placement.** The map should be laid out as a visible grid of blocks. Right now I tap a building and the game picks the spot for me. I want a build mode where I choose exactly where each building goes, anywhere the grid allows.
> 2. **A fuller, explorable map.** The map feels empty. Resources are three fixed spots where people stand and gather forever. I want many individual trees and scrap piles spread around the map, so that I (and my people) move around, explore and pick them up.
> 3. **The next phase.** Tell me what it takes to turn what we have into a proper, finished game.
> 4. **Strategy and economy review.** I haven't checked how the economy works. Check it and tell me what's wrong.
>
> (Dropped by the owner: "buildings should not block the character".)

## 2. What the code does today (verified 2026-12-08 on `69d027c`)
- A grid already exists: 2 m build cells, 8 per side in each 16 m section, 3×3 sections, validated placement (`scripts/systems/settlement.gd`). It is not shown in the world.
- The Build tab's cards call `place_near`, which drops a site on the nearest free cell to HQ (`settlement.nearest_valid_cell`). The old manual picker is a small grid inside the panel, not on the map.
- The starting map has **9 resource nodes in total**: 3 trees, 3 scrap piles, 3 food bushes, each group 1.35 m apart (`bootstrap_world.gd` ~line 220). Two claimed sections add one cluster each. Gathering draws from one finite pool per cluster (`sim_fields.gd`: wood 260 +40/day, scrap 300 never regrows, food 160 +40/day). Workers walk to the cluster point and stand there.

## 3. Economy and strategy review — findings
Evidence: reference bot report (`logs/09_BOT_BASELINE.md`, 120 simulated min), `data/*.json`.

| # | Finding | Severity | Why it matters |
|---|---|---|---|
| E1 | **Tool deadlock at Settlers.** Engineers needs a supplied L2 house. An L2 house costs 1 tool to build and uses 1 tool per day (a day is 2 real minutes). Tools come from the workshop, which only Engineers can operate. Before Engineers the only sources are the hero standing at the station by hand, or the Tinkers caravan (3 metal → 1 tool, stock 2, a visit every ~12 min). | Critical | The bot never reaches Engineers in 150 min. A player will hit the same wall: the mid-game stops at Settlers. |
| E2 | **The economy goes flat after ~30 min.** Stock barely moves from minute 30 to 110; population sits at the cap of 12. Nothing new to want or build. | High | No goals after the first half hour = no reason to keep playing. |
| E3 | **Workers idle 80–95% of the time** while stations sit at 88–98% "no operator". Builders 93% idle, scrap gatherers 94% idle. | High | You have the people; the job system doesn't move them to the work that's needed. Automation feels broken. |
| E4 | **The hero carries 79% of all goods.** | High | The design promise is "start by hand, then delegate". Right now delegation doesn't pay off. |
| E5 | **Caravan prices are a value sink, not a lifeline.** A tool via caravans costs 12 planks = 24 wood. Fine as a capped side option, but it is currently the *main* early tool source. | Medium | Feels like a tax rather than a choice. |
| E6 | **Storage is tiny** (HQ 80 total across 10 goods). Earlier runs froze at 180/180. Stock limits (Phase 2.5) helped. | Medium | Full storage silently stops all gathering. |
| E7 | **Scrap never regrows** and only 2 fields exist on the map. | Medium | Fine for "claim land to get scrap", but with scattered pickups it needs a clear rule (see P2). |
| E8 | **Docs drift.** `02_ECONOMY_BALANCE.md` still lists gold, a market and old claim costs. | Low | Misleads future agents. Fix in the same pass. |

What works: atomic transactions, no free goods, finite caravan offers capped at 85% value return, short recipe chains (tool = 4 wood + 2 scrap of raw input), seasons as soft modifiers, no upkeep punishment beyond pausing a tier.

**Recommended economy fixes (need owner OK on numbers):**
- **E1:** let **Settlers operate the smelter and workshop for tools only** (metal and tools recipes `min_tier: settlers`; components stay Engineers). Alternative: the L2 house costs no tool, only uses them daily. Either breaks the deadlock; the first keeps the tier ladder meaningful.
- **E3/E4:** workers re-evaluate jobs when their role has nothing to do (gatherer with target met → transporter/operator for a request that is waiting); the hero can take station inputs out of storage.
- **E2:** add something to want after Settlers (see Phase 4 content), and re-run the bot to target Engineers at ~60–90 min.
- **E6:** HQ storage +40 at Settlers, so the warehouse isn't the only answer.

## 4. Phase 3 plan — the owner's two features + economy fixes
Order chosen so each step is playable and testable on its own.

### P1. Free grid placement (build mode) — ~1 session
1. Tap a building card → **build mode**: the world shows the grid over owned land (green free cells, red blocked, grey not owned), and a **ghost** of the building appears at the nearest free spot.
2. **Drag the ghost** (or tap a cell) to move it; it snaps to cells. Ghost turns red with the reason when invalid ("overlaps", "blocks the road", "not your land").
3. Buttons: **Rotate**, **Place** (✓), **Cancel** (✕). Placing creates the normal construction site; nothing is charged before ✓, and the existing validation runs again at commit.
4. "Quick place" (today's one-tap nearest spot) stays as a long-press or secondary button.
5. Camera switches to overview while in build mode; the joystick is hidden so a drag can't move the hero.
- Uses existing APIs: `settlement.can_place`/`place`, `strategy_command("place", …)`. No sim change.
- Tests: ghost validity matches commit validity on every cell; cancel leaves the ledger unchanged; rotate; drag on touch. Rendered screenshot in build mode.

### P2. Scattered, explorable resources — ~2 sessions
1. **Many small nodes instead of 3 clusters:** ~40–60 trees, ~25–35 scrap piles, ~20–30 berry bushes across the map, placed by a seeded generator (same map every new game for a seed; saved). Each node holds a few units (tree 6 wood, scrap pile 5, bush 4).
2. **Depletion is visible:** a tree becomes a stump, a scrap pile disappears, a bush loses its berries.
3. **Regrowth on the day tick (world rhythm, never offline):** stumps regrow into trees after N days, bushes refill; scrap does not regrow but new piles appear in newly claimed land and in finite "salvage spots" you find by exploring. Totals per section stay capped so it can't be farmed into infinite wealth.
4. **Workers roam:** a gatherer picks the nearest reachable node with stock (reserved so two workers don't walk to the same tree), walks there on a real route, gathers, then moves to the next one until full, then walks back. Huts/depots near resource-rich areas pay off (strategy!).
5. **Nodes occupy cells:** you can't build on a tree until it's cut (clearing land becomes a reason to gather). *Owner decision, see §6.*
6. **Hero:** auto-gather already works per node; it now just has more nodes to walk between.
7. Fields (`sim_fields.gd`) are replaced by per-node amounts; save schema bump with migration (old saves get a freshly generated map, their stock kept).
- Tests: conservation (units taken = units added to cargo), reservation (no two workers on one node), regrowth only on day tick and never past the cap, determinism (same seed = same map, save/load identical), 16× = 1×, workers never path into the nest, bot baseline re-run.
- Performance: nodes drawn with MultiMesh per kind (a few draw calls), as paths already are.

### P3. Economy fixes — ~1 session
E1, E3, E4, E6 as recommended above, then re-run the bot (seeds 1–3) and report time to Settlers / Engineers, idle shares and hero carry share before vs after. E8 docs fixed.

### P4. A playtest build
Android APK + Windows ZIP from CI, owner plays 20–30 min, we collect notes before going further.

## 5. The next phase after that: from prototype to a proper game
Today Outpost is a deep, well-tested **systems prototype**: lots of mechanics, little "game" around them (no clear long-term goal, placeholder presentation, not tested on a real phone). Proposed phases:

| Phase | Goal | Main work | Done when |
|---|---|---|---|
| **4. Core loop & goals** | Every 5–10 min the player has something to want | A clear progression arc Survivors → Settlers → Engineers → Pioneers with a final goal (e.g. light the radio beacon and call the convoy = "run complete", keep playing after); unlock moments with a reveal; 3–5 map regions that look and play differently; the optional danger (nest, raids) tied to rewards you actually want | A fresh player plays 60+ min and can say what they're working toward |
| **5. First-time experience** | The first 10 minutes teach everything without walls of text | Guided first goals, fewer tabs at start (unlock UI as needed), one-thumb controls polished, readable icons over text | 3 outside testers get to their first house without help |
| **6. Look, sound, feel** | It looks and sounds like a real game | Consistent art style pass (map ground, props, buildings already modelled), animations, VFX for gather/build/finish, music + ambient + UI sounds, juicy feedback on every action, a title screen, settings | Screenshots/video you'd post on a store page |
| **7. Device quality** | Runs well on mid-range Android | Real phone FPS/heat/battery measurements, fix measured bottlenecks, cutouts, background/resume, save safety under kill | 30 FPS stable on a mid-range phone for 30 min |
| **8. Release prep** | Shippable | Production signing (key kept outside the repo), Play Console internal test track, privacy policy, store listing, icon, crash reporting decision, version policy | Internal testers install from Play |

What to cut or hide for a proper game: tabs and systems a new player doesn't need yet (cache, autonomy, risk panels) stay hidden until unlocked; anything that adds stress without fun.

## 6. Owner decisions (answered 2026-12-08)
- E1: recommended (Settlers make metal/tools). Trees block building: yes. Scrap: never regrows, **new piles appear randomly**. Final goal for Phase 4: recommended (win moment, keep playing). Order: **do everything** (P1, P2, P3).
- New request: **narrow the roles and make assigning easier** → four jobs (Gatherer, Hauler, Maker, Auto) with Balance for me / Unassigned → Auto (see `01_GAME_DESIGN.md` Phase 3).

### Original questions
1. **E1 fix:** Settlers can make metal/tools (recommended), *or* L2 houses cost no tool to build?
2. **Trees block building** until cut (recommended: yes, it makes clearing land part of the game)?
3. **Scrap:** never regrows, new piles only from claimed land and exploration (recommended), *or* slow regrowth?
4. **Final goal for Phase 4:** a "win" moment (beacon/convoy) and keep playing after — OK?
5. Start with **P1 (grid placement)** first, or **P2 (scattered resources)** first? Recommended: P1, it's smaller and you'll feel it immediately.

### Owner follow-up (2026-12-08): trees move, resources by region
- "Make trees disappear and appear somewhere else, concentrated in the forest grid so I can build a chain nearby." Done: a cut tree is removed and a new one sprouts at a random free cell of the Timber reserve / Woodland after 3 days; scrap only in the Scrapyard / Salvage yard; berries on Farmland. Other regions are open land. The three starting trees keep growing back in place (their trunks are solid world objects).
