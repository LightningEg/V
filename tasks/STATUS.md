# Task status board

Update your card's row in the same commit as the work. Status values: `todo`, `doing (<branch>)`, `done (<hash>)`, `blocked (<why>)`.
Pick the first `todo` card whose dependencies are all `done` (see `README.md` §1).

| Card | Title | Size | Depends | File | Status |
|---|---|---|---|---|---|
| M0-01 | Apply PD-18 (longer year) and PD-19 (shortage stops growth, tier stays) | S | — | [M0_foundation.md](M0_foundation.md) | done (ec34a4a, b5fe475) |
| M0-02 | Night is cosmetic; lamp posts retired (PD-20) | M | M0-01 | [M0_foundation.md](M0_foundation.md) | done (871b80e) |
| M0-03 | Remove the population cap | S | M0-01 | [M0_foundation.md](M0_foundation.md) | done (78c2430) |
| M0-04 | Remove the fishery | S | M0-01 | [M0_foundation.md](M0_foundation.md) | done (b71f0b9) |
| M0-05 | Economy retune from the model | M | M0-02, M0-03, M0-04 | [M0_foundation.md](M0_foundation.md) | done (ad847ad) |
| M0-06 | Docs: bring `logs/` in line with the master file | S | — (can run in parallel) | [M0_foundation.md](M0_foundation.md) | done (dc4a7ed) |
| M1-01 | Five jobs + Unassigned in the sim and the save | M | M0-05 | [M1_people_and_gathering.md](M1_people_and_gathering.md) | done (937ce57) |
| M1-02 | Job totals command with trait-based picking | S | M1-01 | [M1_people_and_gathering.md](M1_people_and_gathering.md) | done (c969dcb) |
| M1-03 | Makers go where stock is furthest below its limit; station priority removed | M | M1-01 | [M1_people_and_gathering.md](M1_people_and_gathering.md) | done (a45709a) |
| M1-04 | Unassigned gather where stock is lowest; "Balance for me" | S | M1-02, M1-05 | [M1_people_and_gathering.md](M1_people_and_gathering.md) | done (5a45246) |
| M1-05 | Gather by days of cover | M | M1-01 | [M1_people_and_gathering.md](M1_people_and_gathering.md) | done (d539d55) |
| M1-06 | One Camp replaces the three huts (data + migration) | S | M1-01 | [M1_people_and_gathering.md](M1_people_and_gathering.md) | done (73274be) |
| M1-07 | Camps pull Gatherers | M | M1-05, M1-06 | [M1_people_and_gathering.md](M1_people_and_gathering.md) | done (933d929) |
| M1-08 | Pin a person to a building (hidden extra) | S | M1-01 | [M1_people_and_gathering.md](M1_people_and_gathering.md) | done (b9c1da5) |
| M1-09 | Waiting reasons per job (last day) | M | M1-03, M1-07 | [M1_people_and_gathering.md](M1_people_and_gathering.md) | done (8b3f00a) |
| M1-10 | Capacity next to counts | S | M1-03, M1-07 | [M1_people_and_gathering.md](M1_people_and_gathering.md) | done (b9c1da5) |
| M1-11 | Trip time per good and the wood split (facts) | S | M1-05 | [M1_people_and_gathering.md](M1_people_and_gathering.md) | done (ff86083) |
| M1-12 | People sheet v1 (replaces the faction panel on Relaxed) | M | M1-02, M1-04, M1-08, M1-09, M1-10 | [M1_people_and_gathering.md](M1_people_and_gathering.md) | done (075bb4d) |
| M1-13 | Section acceptance: counts and Camps alone reach Settlers | S | M1-12 | [M1_people_and_gathering.md](M1_people_and_gathering.md) | done (9c6b1b5); acceptance NOT MET, see Found while working |
| M1-13 follow-up | Apply owner decision (a) to undirected gathering | S | M1-13 | [M1_people_and_gathering.md](M1_people_and_gathering.md) | done (b287529) |
| M2-01 | Bottom bar of 5, the ≡ menu, and no legacy tabs on Relaxed | M | M1-12 | [M2_ui_shell.md](M2_ui_shell.md) | done (141429e) |
| M2-02 | Sheet container (U8) | M | M2-01 | [M2_ui_shell.md](M2_ui_shell.md) | done (3387843) |
| M2-03 | HUD of 4 rows (U20) | M | M2-01 | [M2_ui_shell.md](M2_ui_shell.md) | done (5aad9b0) |
| M2-04 | Toasts (U9) and the interaction pill | S | M2-01 | [M2_ui_shell.md](M2_ui_shell.md) | done (659e020) |
| M2-05 | Context button | S | M2-01 | [M2_ui_shell.md](M2_ui_shell.md) | done (bdaf10e) |
| M2-06 | World icons pass | M | M1-01 | [M2_ui_shell.md](M2_ui_shell.md) | done (this commit) |
| M2-07 | Building card (U7, U24) | M | M2-02, M1-03, M1-09 | [M2_ui_shell.md](M2_ui_shell.md) | done (4dea6a4) |
| M2-08 | Person, house and field cards | S | M2-07 | [M2_ui_shell.md](M2_ui_shell.md) | done (4dea6a4) |
| M2-09 | Facts sheet: Numbers and Storage (U28) | M | M2-02, M1-09, M1-11 | [M2_ui_shell.md](M2_ui_shell.md) | done (60499e0) |
| M2-10 | Size pass | S | M2-01 … M2-09 | [M2_ui_shell.md](M2_ui_shell.md) | done (1c20810) |
| M2-11 | The UI grows with the town | M | M2-03, M2-04 | [M2_ui_shell.md](M2_ui_shell.md) | done (6d63c77) |
| M2-12 | Goal-row teaching for the first 10 minutes | M | M2-11, M1-07 | [M2_ui_shell.md](M2_ui_shell.md) | done (a2bd4f0) |
| M2-13 | Clean UI rules sweep | S | M2-01 … M2-12 | [M2_ui_shell.md](M2_ui_shell.md) | done (74694a7) |
| M3-01 | Build sheet: category strip and model cards | M | M2-02 | [M3_build_and_plan.md](M3_build_and_plan.md) | done (40da95a) |
| M3-02 | Ghost starts at the best spot | S | M3-01 | [M3_build_and_plan.md](M3_build_and_plan.md) | done (e19d0be) |
| M3-03 | "Round trip N s ●" tag, its parts, and a better-spot arrow | M | M3-02 | [M3_build_and_plan.md](M3_build_and_plan.md) | done (efd3086) |
| M3-04 | Undo placement (I2) | S | M3-01 | [M3_build_and_plan.md](M3_build_and_plan.md) | done (6c00586) |
| M3-05 | Pause is planning mode (I8) | S | M3-01 | [M3_build_and_plan.md](M3_build_and_plan.md) | done (98ecfae) |
| M3-06 | Planned builds (I1) | M | M3-04 | [M3_build_and_plan.md](M3_build_and_plan.md) | done (52c5faa) |
| M4-01 | Calm nests on Relaxed | M | M0-01 | [M4_valley_and_trade.md](M4_valley_and_trade.md) | done (63dabb5) |
| M4-02 | A village opens on the hero's first visit | S | — | [M4_valley_and_trade.md](M4_valley_and_trade.md) | done (7e2a654) |
| M4-03 | Stall sheet with price words (U4, U26) | M | M2-02, M4-02 | [M4_valley_and_trade.md](M4_valley_and_trade.md) | done (this commit) |
| M4-04 | The Trader job runs routes owned by the Trading post | L | M1-01, M4-02 | [M4_valley_and_trade.md](M4_valley_and_trade.md) | done (this commit) |
| M4-05 | Route cards (U6-lite, U25) | M | M4-04, M2-02 | [M4_valley_and_trade.md](M4_valley_and_trade.md) | done (this commit) |
| M4-06 | Route line on the map (read-only) | S | M4-04 | [M4_valley_and_trade.md](M4_valley_and_trade.md) | done (this commit) |
| M4-07 | Friendship 150 / 500 | M | M4-04 | [M4_valley_and_trade.md](M4_valley_and_trade.md) | done (98c8e0f, 1386ad3) |
| M4-08 | Remove caravans | M | M4-07 | [M4_valley_and_trade.md](M4_valley_and_trade.md) | done (98c8e0f, 1386ad3) |
| M4-09 | Requests and the wanderer's direction hint | S | M4-07, M4-08 | [M4_valley_and_trade.md](M4_valley_and_trade.md) | done (this commit) |
| M4-10 | Value tune | S | M4-04 | [M4_valley_and_trade.md](M4_valley_and_trade.md) | done (this commit) |
| M4-11 | Section card and growing claim cost | M | M2-02 | [M4_valley_and_trade.md](M4_valley_and_trade.md) | done (Stage 3, c405e68; desktop only) |
| V2 | Frontier & Trade port (owner, 2026-12-10): goods/chains, Market, village types and growth, visitors, trips beyond the valley, holdings, army, expeditions, auto jobs; schema 26 | L | M4-10 | [design/outpost_pack/DESIGN_V2.md](../design/outpost_pack/DESIGN_V2.md) | done (this commit) |
| M4-12 | Nearest hub | M | M1-07, M4-11 | [M4_valley_and_trade.md](M4_valley_and_trade.md) | done (Stage 3, c405e68; desktop only) |
| M5-01 | Ambitions board (10 templates) | M | M2-03 | [M5_long_game.md](M5_long_game.md) | done (Stage 3, 458f909; desktop only) |
| M5-02 | Growth: 1 a day (2 at Engineers), from three sources | M | M0-03, M4-07 | [M5_long_game.md](M5_long_game.md) | done (Stage 3, c405e68, save v33; desktop only) |
| M5-03 | Nest card and clearing by preparation | L | M4-01, M5-04 | [M5_long_game.md](M5_long_game.md) | done (Stage 2, 863d10f) |
| M5-04 | Guards (count) with orders Home and Follow me | M | M1-01 | [M5_long_game.md](M5_long_game.md) | done (Stage 2, 863d10f) |
| M5-05 | The hero gathers only on tap | S | M1-13 | [M5_long_game.md](M5_long_game.md) | superseded (owner 2026-12-17: hero keeps automatic gathering) |
| M5-06 | Dawn card and season warnings | S | M2-04 | [M5_long_game.md](M5_long_game.md) | done (Stage 3, 0fa825d, 0fe9a6a; desktop only) |
| M5-07 | "Why?" on any waiting icon (I7) | M | M1-09, M2-06 | [M5_long_game.md](M5_long_game.md) | done (Stage 3, 0fa825d; desktop only) |
| M5-08 | Autosave at dawn and on close; Continue opens on the dawn card (I21) | S | M5-06 | [M5_long_game.md](M5_long_game.md) | done (Stage 3, 0fa825d, bb318a7; desktop only) |
| M5-09 | Bot reaches Engineers | M | M5-01 … M5-05 | [M5_long_game.md](M5_long_game.md) | built (Stage 3, 6a000d5): trade bot reaches Engineers at 45.6 · 44.3 · 47.8 min, target 60–100 missed; owner question (logs/14 §6), not retuned |
| M6-01 | Seed in the menu; new game takes a seed | S | M2-01 | [M6_r1_hardening.md](M6_r1_hardening.md) | todo |
| M6-02 | Starting crew | S | M6-01, M1-02 | [M6_r1_hardening.md](M6_r1_hardening.md) | todo |
| M6-03 | Finds | M | M6-01, M5-02 | [M6_r1_hardening.md](M6_r1_hardening.md) | todo |
| M6-04 | Sound pass | S | M2-04 | [M6_r1_hardening.md](M6_r1_hardening.md) | todo |
| M6-05 | 120-minute soak: conservation and save/load at any point | M | M5-09 | [M6_r1_hardening.md](M6_r1_hardening.md) | todo |
| M6-06 | Phone test kit for the owner | S | M6-05 | [M6_r1_hardening.md](M6_r1_hardening.md) | todo |
| M6-07 | R1 docs and release notes | S | M6-01 … M6-06 | [M6_r1_hardening.md](M6_r1_hardening.md) | todo |

## Done outside the cards
- **M1-13 owner decision (2026-12-09):** Option (a). Gatherers and Unassigned choose by days of cover and available storage. Directed wood, scrap and food workers keep production targets. The owner also approved adjusting the legacy bot’s directed staffing while keeping the economy audit cutoff and the counts-only bot’s plan.
- **0a** (valley line becomes the working line): this branch was started from `audit/valley-trade-integrity` `5a3151a`, a fast-forward of `prototype/v0.1` (2026-12-08).

## Found while working
- ~~**release_tests "optimized raster equals original for every grid cell" fails on the merged prototype/v0.1 head too (30/31, checked 2026-12-10 on a clean worktree).**~~ Fixed 2026-12-17 (Stage 0, B8): stale test. M4-01 (63dabb5) adds calm-nest rings to `worker_nav` (grid meta `calm_nests`); the check now rebuilds them too and a new check pins that the rings are only in the worker grid. 32/32.
- ~~**construction_tests "the carrier returns its cargo, the normal demolition cost is charged and the cells are free" fails on the merged prototype/v0.1 head too (47/48, checked 2026-12-10 on a clean worktree).**~~ Fixed 2026-12-17 (Stage 0, B8): stale test since M3-04 (6c00586). The demolition cost frees 3 storage slots and unassigned foragers fill them with food from the world; the check now accounts for wood + scrap (stock and cargo), the only goods the site touches. 48/48.
- **Counts-only Settlers acceptance remains unmet after the M1-13 follow-up.** No first claim or Settlers in 30 minutes on seeds 1–3. The towns ended with full storage and 10 scrap, 16 below the first claim requirement including reserves. Worker gathering rose from 182/182/180 to 200/212/213. The hero gathered 40 in the opening and zero afterward on every run. See [bot results](../logs/09_BOT_BASELINE.md).
- **M1-01 behaviour changes to know about:** (1) Unassigned people now gather (and only gather: they never haul or build); idle people used to do nothing. Fixtures that count one good keep nobody gathering it. (2) A Maker leaves a station at once for a site that can take work (it only left a stuck station before), and the pin (`jobs staff`) never takes a Maker who is building or has a site waiting. (3) A gatherer delivers straight into a station that asks for the good, so "operator alone cannot fetch inputs" now needs gatherers switched off (their target 0). (4) wood / scrap / food remain directed gatherer roles until M1-05.
- **After the M0-05 retune the reference bot does not reach Engineers in 120 minutes (seed 7) and the hero carries 85% of goods** (before: Engineers 34.0 min, hero 63%). Settlers gate median 22.0 min is fine. Recorded in `logs/09_BOT_BASELINE.md`, not tuned away; M1 (who gathers) and M5-09 (bot reaches Engineers) should revisit it. A later card should check whether metal/tools/medicine production (stock 0 at minute 110) is a bot-plan gap or a station-staffing limit.
- **Stages 1 and 2 built 2026-12-18** ([logs/14](../logs/14_AUDIT_AND_GAMEPLAN.md) §5b): quick gate PASS 46 suites, visual smoke 100/100 (desktop headless). Open: `--long` m7_report legacy Settlers median 11.4 min against its 15–25 window (cause: owner-approved "Founders move in"); `--accept` 13/18 (Settlers ≤ 25 and hero carry pass on every seed; last-day idle 41–66 %, mostly "storage full"); trade bot Trader idle 83–98 % after 2–3 trips; Engineers ~46 min (seeds 1, 3), not reached on seed 2. Each needs an owner decision; no retune made.
- **Stage 0 "Clean the glass" done 2026-12-17** ([logs/14](../logs/14_AUDIT_AND_GAMEPLAN.md) §5a): B1–B4 and B6–B8 are fixed or closed; gate 41 suites 2170/2170; smoke 117/117 at 3 game stages. Follow-up: the guide's first-expedition checklist still lists legacy steps.
- **Audit 2026-12-17 ([logs/14](../logs/14_AUDIT_AND_GAMEPLAN.md) §4).** The ≡ menu renders blank buttons (`slice_hud.gd` `_button` uses `clip_text` with no menu min width). The minimap overlaps the joystick (`mini_navigation.gd`). After Settlers the HUD reaches about 250 px because the goal row appends the Engineers steps (`bootstrap_world.gd` `_update_goal_ribbon`); the smoke test only measures minute 0. "NORTH GATE 100/100" floats on Relaxed. With Automatic jobs ON (the new-game default) and a build-only plan, seeds 1–3 freeze at 4 people by minute 30 with storage 120/120 (planks 30 + water 20 at default stock limits), so the first claim can never be afforded (`tests/audit/auto_jobs_run.gd`). The reference bot on V2 `main` reaches Settlers in 18–20 min but not Engineers in 150 min (seeds 1, 2, 3, 7; hero carry 80%).
_(add defects or ideas outside your card's scope here)_

## Found while working
- **Autonomy "advance" stall window vs the new gather time (M0-05):** `scripts/systems/autonomy.gd` `STALL_SECONDS` is 45 s and `LIMIT_SECONDS` 120 s. With `workers.work_seconds` 6, a Gatherer needs 48 s or more before its first 8-unit load reaches storage, so the advance mode stops with "No objective progress for 45 simulation seconds." in real play. Not changed (safety bound). `p5_tests` and `p6_demo` fixtures keep a 1 s gather interval for their workers, named in the changelog. To decide in M2 when the automation UI is reworked.

## Questions for the owner
- **Audit 2026-12-17: eight design questions in [logs/14](../logs/14_AUDIT_AND_GAMEPLAN.md) §6** (Automatic jobs default, R1 combat and deaths, V2 extras visibility, order of work, player profile, art direction, music, session target). **Answered 2026-12-17:** Q1 jobs off by default plus a "Balance for me" button; Q2 nest clearing only and nobody dies, army and expeditions to R2; Q3 V2 extras hidden until their tier; Q4 loop first (0 → 1 → 2 → 3, camera alongside Stage 1). Q5–8 still open.
- **Auto advance safety window (M2-01):** A full first load can arrive after the 45-second no-progress guard. Should progress toward a physical delivery count for the stall guard, or should progress continue to mean a change in stored stock? The current 45-second stall and 120-second hard limit still apply.
- **M2-13 clean-UI sweep leaves rule conflicts (2026-12-09), see `logs/06_TESTING_RELEASE.md`.** Rule 1 ("no zero counts") conflicts with the People sheet, where the Gatherer/Hauler/Maker/Trader steppers must show 0 for the first person to be assigned; locked Build cards show a reason instead of hiding; Chains goods are two-line rows; the Hero sheet and the Trade form have long rows; world labels like "NORTH GATE 100/100" float over the world (rule 5). Options: (a) accept these as exceptions and amend the rules, (b) hide zero People rows behind one "+ add a job" control and give Build one category at a time (M3-01), (c) leave as is until the device test. I recommend (a) for the People steppers and (b) for Build.
