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
| M1-13 | Section acceptance: counts and Camps alone reach Settlers | S | M1-12 | [M1_people_and_gathering.md](M1_people_and_gathering.md) | done (9c6b1b5); acceptance NOT MET, see Questions |
| M2-01 | Bottom bar of 5, the ≡ menu, and no legacy tabs on Relaxed | M | M1-12 | [M2_ui_shell.md](M2_ui_shell.md) | todo |
| M2-02 | Sheet container (U8) | M | M2-01 | [M2_ui_shell.md](M2_ui_shell.md) | todo |
| M2-03 | HUD of 4 rows (U20) | M | M2-01 | [M2_ui_shell.md](M2_ui_shell.md) | todo |
| M2-04 | Toasts (U9) and the interaction pill | S | M2-01 | [M2_ui_shell.md](M2_ui_shell.md) | todo |
| M2-05 | Context button | S | M2-01 | [M2_ui_shell.md](M2_ui_shell.md) | todo |
| M2-06 | World icons pass | M | M1-01 | [M2_ui_shell.md](M2_ui_shell.md) | todo |
| M2-07 | Building card (U7, U24) | M | M2-02, M1-03, M1-09 | [M2_ui_shell.md](M2_ui_shell.md) | done (pending hash) |
| M2-08 | Person, house and field cards | S | M2-07 | [M2_ui_shell.md](M2_ui_shell.md) | done (pending hash) |
| M2-09 | Facts sheet: Numbers and Storage (U28) | M | M2-02, M1-09, M1-11 | [M2_ui_shell.md](M2_ui_shell.md) | todo |
| M2-10 | Size pass | S | M2-01 … M2-09 | [M2_ui_shell.md](M2_ui_shell.md) | todo |
| M2-11 | The UI grows with the town | M | M2-03, M2-04 | [M2_ui_shell.md](M2_ui_shell.md) | todo |
| M2-12 | Goal-row teaching for the first 10 minutes | M | M2-11, M1-07 | [M2_ui_shell.md](M2_ui_shell.md) | todo |
| M2-13 | Clean UI rules sweep | S | M2-01 … M2-12 | [M2_ui_shell.md](M2_ui_shell.md) | todo |
| M3-01 | Build sheet: category strip and model cards | M | M2-02 | [M3_build_and_plan.md](M3_build_and_plan.md) | todo |
| M3-02 | Ghost starts at the best spot | S | M3-01 | [M3_build_and_plan.md](M3_build_and_plan.md) | todo |
| M3-03 | "Round trip N s ●" tag, its parts, and a better-spot arrow | M | M3-02 | [M3_build_and_plan.md](M3_build_and_plan.md) | todo |
| M3-04 | Undo placement (I2) | S | M3-01 | [M3_build_and_plan.md](M3_build_and_plan.md) | todo |
| M3-05 | Pause is planning mode (I8) | S | M3-01 | [M3_build_and_plan.md](M3_build_and_plan.md) | todo |
| M3-06 | Planned builds (I1) | M | M3-04 | [M3_build_and_plan.md](M3_build_and_plan.md) | todo |
| M4-01 | Calm nests on Relaxed | M | M0-01 | [M4_valley_and_trade.md](M4_valley_and_trade.md) | todo |
| M4-02 | A village opens on the hero's first visit | S | — | [M4_valley_and_trade.md](M4_valley_and_trade.md) | todo |
| M4-03 | Stall sheet with price words (U4, U26) | M | M2-02, M4-02 | [M4_valley_and_trade.md](M4_valley_and_trade.md) | todo |
| M4-04 | The Trader job runs routes owned by the Trading post | L | M1-01, M4-02 | [M4_valley_and_trade.md](M4_valley_and_trade.md) | todo |
| M4-05 | Route cards (U6-lite, U25) | M | M4-04, M2-02 | [M4_valley_and_trade.md](M4_valley_and_trade.md) | todo |
| M4-06 | Route line on the map (read-only) | S | M4-04 | [M4_valley_and_trade.md](M4_valley_and_trade.md) | todo |
| M4-07 | Friendship 150 / 500 | M | M4-04 | [M4_valley_and_trade.md](M4_valley_and_trade.md) | todo |
| M4-08 | Remove caravans | M | M4-07 | [M4_valley_and_trade.md](M4_valley_and_trade.md) | todo |
| M4-09 | Requests and the wanderer's direction hint | S | M4-07, M4-08 | [M4_valley_and_trade.md](M4_valley_and_trade.md) | todo |
| M4-10 | Value tune | S | M4-04 | [M4_valley_and_trade.md](M4_valley_and_trade.md) | todo |
| M4-11 | Section card and growing claim cost | M | M2-02 | [M4_valley_and_trade.md](M4_valley_and_trade.md) | todo |
| M4-12 | Nearest hub | M | M1-07, M4-11 | [M4_valley_and_trade.md](M4_valley_and_trade.md) | todo |
| M5-01 | Ambitions board (10 templates) | M | M2-03 | [M5_long_game.md](M5_long_game.md) | todo |
| M5-02 | Growth: 1 a day (2 at Engineers), from three sources | M | M0-03, M4-07 | [M5_long_game.md](M5_long_game.md) | todo |
| M5-03 | Nest card and clearing by preparation | L | M4-01, M5-04 | [M5_long_game.md](M5_long_game.md) | todo |
| M5-04 | Guards (count) with orders Home and Follow me | M | M1-01 | [M5_long_game.md](M5_long_game.md) | todo |
| M5-05 | The hero gathers only on tap | S | M1-13 | [M5_long_game.md](M5_long_game.md) | todo |
| M5-06 | Dawn card and season warnings | S | M2-04 | [M5_long_game.md](M5_long_game.md) | todo |
| M5-07 | "Why?" on any waiting icon (I7) | M | M1-09, M2-06 | [M5_long_game.md](M5_long_game.md) | todo |
| M5-08 | Autosave at dawn and on close; Continue opens on the dawn card (I21) | S | M5-06 | [M5_long_game.md](M5_long_game.md) | todo |
| M5-09 | Bot reaches Engineers | M | M5-01 … M5-05 | [M5_long_game.md](M5_long_game.md) | todo |
| M6-01 | Seed in the menu; new game takes a seed | S | M2-01 | [M6_r1_hardening.md](M6_r1_hardening.md) | todo |
| M6-02 | Starting crew | S | M6-01, M1-02 | [M6_r1_hardening.md](M6_r1_hardening.md) | todo |
| M6-03 | Finds | M | M6-01, M5-02 | [M6_r1_hardening.md](M6_r1_hardening.md) | todo |
| M6-04 | Sound pass | S | M2-04 | [M6_r1_hardening.md](M6_r1_hardening.md) | todo |
| M6-05 | 120-minute soak: conservation and save/load at any point | M | M5-09 | [M6_r1_hardening.md](M6_r1_hardening.md) | todo |
| M6-06 | Phone test kit for the owner | S | M6-05 | [M6_r1_hardening.md](M6_r1_hardening.md) | todo |
| M6-07 | R1 docs and release notes | S | M6-01 … M6-06 | [M6_r1_hardening.md](M6_r1_hardening.md) | todo |

## Done outside the cards
- **0a** (valley line becomes the working line): this branch was started from `audit/valley-trade-integrity` `5a3151a`, a fast-forward of `prototype/v0.1` (2026-12-08).

## Found while working
- **M1-01 behaviour changes to know about:** (1) Unassigned people now gather (and only gather: they never haul or build); idle people used to do nothing. Fixtures that count one good keep nobody gathering it. (2) A Maker leaves a station at once for a site that can take work (it only left a stuck station before), and the pin (`jobs staff`) never takes a Maker who is building or has a site waiting. (3) A gatherer delivers straight into a station that asks for the good, so "operator alone cannot fetch inputs" now needs gatherers switched off (their target 0). (4) wood / scrap / food remain directed gatherer roles until M1-05.
- **After the M0-05 retune the reference bot does not reach Engineers in 120 minutes (seed 7) and the hero carries 85% of goods** (before: Engineers 34.0 min, hero 63%). Settlers gate median 22.0 min is fine. Recorded in `logs/09_BOT_BASELINE.md`, not tuned away; M1 (who gathers) and M5-09 (bot reaches Engineers) should revisit it. A later card should check whether metal/tools/medicine production (stock 0 at minute 110) is a bot-plan gap or a station-staffing limit.
_(add defects or ideas outside your card's scope here)_

## Found while working
- **Autonomy "advance" stall window vs the new gather time (M0-05):** `scripts/systems/autonomy.gd` `STALL_SECONDS` is 45 s and `LIMIT_SECONDS` 120 s. With `workers.work_seconds` 6, a Gatherer needs 48 s or more before its first 8-unit load reaches storage, so the advance mode stops with "No objective progress for 45 simulation seconds." in real play. Not changed (safety bound). `p5_tests` and `p6_demo` fixtures keep a 1 s gather interval for their workers, named in the changelog. To decide in M2 when the automation UI is reworked.

## Questions for the owner
- **M1-13 section acceptance not met (2026-12-09): a counts-only town cannot afford its first land claim.** The scripted 30-minute run (seeds 1-3, `tests/r1_m1_run.gd`, bot `mode = "counts"`: only `jobs count`, Camp placements, sawmill/shelter/well/house/depot/kiln placements and land claims; the hero does the opening deposit and gathers nothing after it) does not reach Settlers on any seed: 4 people, 2 houses and shelters, 2 stations, no claim and no Camp after 30 minutes (workers gathered about 180 units, the hero 40 in the opening). Cause: gathering still stops at the legacy production targets, whose defaults (wood 28, scrap 22, food 10) are below what a claim needs above the reserves (30 wood + 10 reserve, 20 scrap + 6, 6 food + 4, i.e. stock of 40/26/10). Stock sits exactly at 28/22/10 and the claim says "needs surplus goods: 30 wood, 20 scrap, 6 food". Not retuned. Options: (a) Gatherers and Unassigned ignore the production targets (days of cover and free storage decide; directed wood/scrap/food roles keep targets), which removes the cap but means about 15 test fixtures that use "target 0" to quiet people need another way to quiet them; (b) raise the default targets above the claim cost (a number change on a hidden control); (c) remove production targets from the sheet and the sim, replaced by Camps and cover. I recommend (a). Until decided the Settlers number for a counts-only town is "not reached" in `logs/09_BOT_BASELINE.md`; the legacy per-person bot (gate median 20.0 min) is unchanged and still drives the pacing gate and the economy audit.
_(none open.)_
_(none open.)_
