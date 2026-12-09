# Project Outpost — game audit (2026-12-08)

**Build tested:** `prototype/v0.1` at `59b4f10`, the same tree as `phase1/commander` at `abe73f5` (Phase 2 M7 plus art batches 0001–0010).
**How:** I used the full CI gate and the visual smoke test at 540×960. The reference bot ran for **120 simulated minutes** on seeds 7 and 3, which is twice the M7 baseline. I also captured real-renderer screenshots at 0, 6, 16, 24, 38 and 26 minutes, at night and in winter. Finally I read the code behind every finding.

## Verdict

The foundations are strong:
- The sim is deterministic and data-driven, and conservation is absolute.
- Logistics are physical: every unit is carried by a person.
- About 1,360 checks across 28 suites, all green.

The game is not "good" yet, and the reason is not the systems. There were three ways the economy could lock up for good. The pacing was set by the calendar rather than by play. And the UI hid the information a player needs to understand any of it. The strategy layer is mostly there; it just can't be seen or steered.

| Area | Grade | One line |
|---|---|---|
| Strategy (decisions) | C → B with patch 0011 | Real choices exist: wood split, storage, staffing, layout. Three soft-locks and calendar pacing undercut them. |
| How everything is linked | C+ → B | The chain graph is good. Four links are wrong or missing: the winter/kiln/tier loop, storage flooding, operator targeting and resource nodes. |
| Animation | B | Locomotion, carry, operate, build, gather, sleep and hit are all wired. Carried goods, backpacks, the trader and night/sleep staging were unused. |
| Looks | B− | The new models and palette read well. The camera is almost top-down, so you see roofs, not buildings. Debug labels and grey legacy boxes cause clutter. |
| Readability / UI | D → C+ with patch 0012 | The HUD was a Phase 1 debug text panel. 6 of 10 goods were invisible, there was no storage warning and no goal. Management only works at HQ. |

## 1. Strategy and links: what the bot exposed

### 1.1 Total freeze after ~55 minutes (fixed in 0011)
`evidence/bot_before_120min_seed7.txt`: from minute 60 to 120 the stock is **identical**:

```
t=60 … t=110: wood 24, scrap 30, food 4, water 64, planks 58, fuel 0
storage 180/180 · gatherers 80–87% idle · kiln "no operator" 100% · every house unsupplied
```

Three locks compound:

1. **The first winter needs fuel, but fuel needs Settlers, and Settlers needs heated houses.** Winter heating starts on day 8 (minute 16). The kiln unlocked at Settlers, and a house without fuel is "not supplied", so Settlers was impossible until spring. **Settlers was 22.0 min on every seed: the first day of spring.** The M7 pacing target was being met by the calendar, not by play. GDD §11.2 describes the first winter with a kiln, before Settlers; the §6 table says the kiln unlocks at Settlers. The data followed §6.
2. **Tier pause traps the cure.** Missing supplies drop residents to Survivors, so they can't operate the station that makes the missing good. In winter nobody could make fuel. The same trap waits at Engineers: when an L2 house runs out of tools, its Engineers can no longer run the workshop or smelter.
3. **Storage floods.** A well needs no input, and the operator role picks whichever station works. So water (64) and planks (58) filled the shared 180 storage. Full storage blocks every gatherer, so food never arrives, and that unsupplies every house. The HUD showed only wood, scrap and food, so a player could not even see why.

**After 0011** (`evidence/bot_after_120min_seed7.txt`): the economy keeps moving for 120 minutes and every house stays supplied. **Settlers is reached by play at 18.0 min.**

### 1.2 Resource nodes never run out (your question: "wood is only 3 trees")
Correct, they never disappear. `sim_world.add_resource_node()` stores only an id, kind and position, with no amount. All wood gatherers walk to one point (`Settlement.GOALS["wood"]`) and gather forever. This misses GDD §18.2/18.3: "nearest free node spot", "gather … until the node is empty", "one gatherer per node spot". It also removes a whole layer of layout strategy:
- forests getting thinner, so huts move
- claims mattering for raw resources
- desire paths that follow the work

→ **WO-06**.

### 1.3 You can't send a person to a specific building
The `operator` role is not tied to a station. `best_operator_station()` picks the highest-weighted workable station, nearest first. The bot "wanted" an operator for fuel, but the operator went to the well instead, which flooded water. GDD §4.2 makes "tap a building → +/− workers" *the main way* to assign. It doesn't exist, and the Faction tab is 12 role dropdowns. → **WO-07, WO-08, WO-15**.

### 1.4 After Settlers there is nothing pulling the economy
At 60–120 min, gatherers sit 55–97% idle and the hero still carries 54% of all goods (GDD target: about 15% at 1 h). Engineers needs a supplied L2 house (tools + medicine). Tools need the smelter and workshop, which only Engineers can operate. So the hero must run them by hand, and nothing in the game says so. The bot never reaches Engineers. → **WO-10**.

### 1.5 Smaller link bugs
- **Population is hard-capped at 12** (`balance.json workers.population_max`, locked in by an m3 test). GDD §20.1 wants 15–25 at 60 min and 25–30 at Engineers. With 18 beds, wanderers still stop at 12. → **WO-11** (your decision).
- **Two caravan offers can never be bought:** Rust Road Traders sells the farm and smelter blueprints, but the starting crate already grants both. → **WO-12**.
- **The caravan wagon spot isn't reserved.** The bot built a house through the wagon (`evidence/before_storage_full_38min.png`). → **WO-13**.
- **GDD drift to fix in the doc:**
  - §5.7 has a leftover table fragment that says "Unmet needs mean slower work", which contradicts no-hunger.
  - HQ 60 (doc) vs 80 (data).
  - Warehouse 2×2 / 60 (doc) vs 1×2 / 40 (data).

## 2. Readability and UI

Before: `evidence/before_hud_16min.png`, `before_build_tab.png`, `before_facts_tab.png`, `before_legacy_auto_tab.png`.

| Problem | Where | Fixed in |
|---|---|---|
| Top bar shows 3 of 10 goods as text, so water, planks and fuel (what fills storage) are invisible | `slice_hud.gd` stock_line | **0012**: icon chip per good, storage meter turns amber at 90% and red "FULL" |
| No goal after the opening; "Next · Set Auto policies or explore" (Phase 1) | world `_update_hud` | **0012**: "Goal · Settlers: 4/5 people in supplied houses" + progress bar; then Engineers |
| Raid/gate line always on ("Gate 100/100 · Healthy 3/3 · SAFE") | `risk_line` | **0012**: hidden while all is well |
| Day/season buried in the raid line; "OUTPOST" brand wastes the top-left | top row | **0012**: "Winter 9 ☾" clock |
| Workers labelled "R4 · W0", "R6 · S0" | `recruit.gd` | **0012**: role icon (wood/scrap/food/transporter/operator/builder…); a name tag only when injured |
| Workers carry a generic crate | `recruit.gd` | **0012**: the actual good on the back socket (carry/*.glb) |
| No in-world sign that a station is stuck | — | **0012**: state icon over stations (no operator / waiting for input / output full) |
| Desire paths are flat coloured boxes | `_refresh_path_tiles` | **0012**: path_dirt / worn / paved tile models |
| Facts don't explain storage | `facts_panel.gd` | **0012**: "Storage 180/180 — FULL: gatherers cannot drop off · most: water 64, planks 58" + stock limits |
| Management (Facts, People, Build) only at the HQ pad | `set_management` `in_safe_zone()` | WO-09 |
| Build = 8×8 grid of letter buttons ("X", "H"…) | `strategy_panel.gd` | WO-16 |
| Faction tab = 12 dropdowns, duplicate "R8" rows | `faction_panel.gd` | WO-15 |
| 7 tabs, 4 of them Phase 1 legacy (Risk, Cache, Auto, Gear) | `slice_hud.gd` | WO-14 |
| Camera nearly top-down: you see roofs, people are 20 px | `_update_camera` | WO-17 |
| Building name labels on every building, always | `_spawn_building` | WO-21 |
| Buttons 40 px (spec ≥ 48); 12–14 px text lines | HUD | WO-22 |

After: `evidence/after_hud_16min.png`, `after_hud_26min.png`.

## 3. Animation
Already good (from the art track): feet-matched walk/run/carry_run, idle desync, gather_chop/pick, operate, build, sleep state, hit/knocked_out, shambler gait.
Missing or unused:
- carried goods (**fixed in 0012**)
- backpack tier visuals on NPCs and the hero (`carry/backpack_8…24.glb`)
- the trader NPC at the wagon (preset `trader.glb` is unused)
- `get_up` in the morning
- people sleep where they stand instead of going indoors
- the lamp pool is a flat disc instead of `props/light_pool.glb`
- lit windows glow all day

→ **WO-18, WO-19, WO-20**.

## 4. What I'd keep exactly as is
- Determinism, conservation, physical delivery, and the strict-in-role NPC rule with a Generalist escape hatch.
- The facts-only Quartermaster (no auto-fix). Stock limits stay a player rule with a data default.
- The data/test discipline: every fix in this pack ships with a regression test, and the bot is the pacing instrument.
