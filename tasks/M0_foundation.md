# M0 · Foundation

Land the work that is already written, remove what the owner cut, and retune the economy, all before the jobs rewrite. Master §7 Section 0; plan `logs/13` §2.

---

### M0-01 · Apply PD-18 (longer year) and PD-19 (shortage stops growth, tier stays)
Size S · Depends — · Master 0b, 0c, §4.1, §4.3 · Save change no (verify)

**Goal:** bring the two finished commits onto this line and prove them with the gate.

**Where:**
- `design/outpost_pack/patches/repo_commits/0002-PD-18-…patch`
- `design/outpost_pack/patches/repo_commits/0003-PD-19-…patch`

**Do:**
- `git am --3way` 0002 then 0003, in order. **Skip 0001** (docs superseded by the master file).
- Keep the patch authorship. Add a follow-up commit only if the gate needs a fix.
- 0003 adds several `.uid` files: keep them if Godot regenerates the same ones, and don't add unrelated ones.

**Acceptance:**
- Calendar test reads 23-day years (`clock.season_days` = [6,6,5,6]).
- Residents of an unsupplied house keep their tier, and there are no newcomers or promotions there (the patch's own tests in `econ_tests`/`m3_tests`).
- Full gate green.

**Don't:** rewrite the patches by hand if `git am --3way` succeeds.

---

### M0-02 · Night is cosmetic; lamp posts retired (PD-20)
Size M · Depends M0-01 · Master 0d · Save change **yes**

**Goal:** night changes only the look. Nobody sleeps, output per day is the same, and lamp posts are gone (refunded in old saves).

**Where:**
- `design/outpost_pack/patches/PD-20_night_cosmetic_UNCOMMITTED_UNTESTED.patch` (applies cleanly but has **never been run**)
- `scripts/sim/sim_daynight.gd`
- `data/buildings.json` (`lamp_post`)
- `scripts/ui/strategy_panel.gd`
- `scripts/core/session_save.gd`

**Do:**
- Apply the patch with `git apply --3way`, then review every hunk.
- Make sure old saves holding `lamp_post` buildings or sites load: remove each one and refund its full build cost into storage.
- If storage is full, the refund goes to HQ as a dropped pile, or over the cap with a fact line. **Never delete it.**
- Bump the save version and add a migration test.

**Acceptance:**
- Total goods produced over 3 in-game days are equal with night on vs night forced off (same seed).
- A v13 save with a lamp post loads: the lamp is gone and its cost is refunded (conservation check).
- No `lamp` entry in the build list.
- Gate green.

**Don't:**
- leave lit-window glow on during the day
- touch lamp code paths in Standard/Challenge raid logic without checking `threats.gd` still works.

---

### M0-03 · Remove the population cap
Size S · Depends M0-01 · Master 0e, §4.3 · Save change no

**Goal:** beds in supplied houses are the only limit. **No crowd LOD and no FPS work:** the owner will report lag if any.

**Where:**
- `data/balance.json` `workers.population_max`
- `scripts/core/balance_config.gd`
- `scripts/systems/faction_economy.gd`
- tests that lock the cap: `tests/wo_tests.gd` (WO-11 "cap stays 12") and `tests/m3_tests.gd`

**Do:**
- Remove the key and every check against it; keep `workers.max` only if it means something else (verify).
- Update the tests that assert the cap. **This is an owner rule change:** say so in the commit message.

**Acceptance:**
- With 30 free beds in supplied houses and enough days, population passes 24 (sim fixture).
- Arrivals still need a free bed in a supplied house.
- Gate green.

**Don't:** add a replacement cap "for safety".

---

### M0-04 · Remove the fishery
Size S · Depends M0-01 · Master §2 (owner: no fishery) · Save change **yes**

**Goal:** the fishery building and the fish recipe are gone; food comes from gathering and farms.

**Where:**
- `data/buildings.json`, `data/recipes.json`, `data/tiers.json`
- `scripts/ui/strategy_panel.gd`
- `scripts/world/bootstrap_world.gd`
- `scripts/core/session_save.gd`

**Do:**
- Remove the data entries and any special-case code.
- Migrate old saves: remove fishery buildings and sites with a full cost refund (same rule as M0-02), and return any stock they held to storage.

**Acceptance:**
- No `fishery` id in data or the build list.
- An old save with a fishery loads and goods are conserved.
- Gate green.

---

### M0-05 · Economy retune from the model
Size M · Depends M0-02, M0-03, M0-04 · Master 0f, §0.1 · Save change no

**Goal:** stations are no longer 8–10× faster than houses need, so people have real work.

**Where:**
- `data/recipes.json` (`work_seconds`) and `data/balance.json` (`workers.work_seconds`)
- the **Changes** tab of `design/outpost_pack/economy/Outpost_economy_model.xlsx` (read it with openpyxl)

**Do:**
1. **Before you change anything,** run the bot report (gate mode and `--minutes=120 --seed=7`) and save the output.
2. Set station cycles: planks 24, fuel 24, metal 40, tools 48, medicine 40, food_farm 32, components 64, water 24.
3. Set `workers.work_seconds` 1 → 6.
4. Keep the L1 house at 4 food + 2 water.
5. Run the bot report again.
6. Add a table to `logs/09_BOT_BASELINE.md`, before vs after: Settlers minute, Engineers minute, hero carry %, gatherer idle %, storage fill.
7. If Settlers falls outside 15–25 min on the gate median, **do not tune other numbers**. Record it and add a question to `STATUS.md`.

**Acceptance:**
- Data test asserting each new value.
- `m7_report` gate result recorded honestly.
- Tests that hard-code old timings are updated and named in the commit.

**Don't:**
- tune anything not on the Changes tab
- hide a pacing miss.

---

### M0-06 · Docs: bring `logs/` in line with the master file
Size S (docs only) · Depends — (can run in parallel) · Save change no

**Goal:** no future agent reads a stale rule as current.

**Where:**
- `logs/01_GAME_DESIGN.md`, `logs/02_ECONOMY_BALANCE.md`, `logs/05_DECISIONS_HISTORY.md`, `logs/07_OPEN_ISSUES_AND_WORKFLOW.md`
- `logs/10_GAMEPLAN.md`, `logs/11_GREAT_GAME_PLAN.md`, `logs/12_VALLEY_BLUEPRINT.md`
- root `GAME_DESIGN_DOCUMENT.md`, `DESIGN*.md`, `ROADMAP.md`

**Do:**
- Add to each superseded doc a top banner: "Superseded by `design/outpost_pack/OUTPOST_MASTER.md` and `logs/13` where they disagree."
- In `01` and `02`, replace the rules the owner changed with a short "Current rule (2026-12-08)" list and a pointer to the master section:
  - cap removed
  - caravans and fishery removed
  - lamp posts removed
  - five jobs
  - year 46 min
  - shortage stops growth, tier stays
  - calm rules C1–C7
  - no spoilage ever (I11).
- In `05`, append the owner decisions from master §2 with their date.

**Acceptance:** `grep -n "population_max\|cap stays 12\|caravan" logs/01* logs/02*` only shows lines marked historical.

**Don't:** delete history; mark it instead.
