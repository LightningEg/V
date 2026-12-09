# Task status board

Update your card's row in the same commit as the work. Status values: `todo`, `doing (<branch>)`, `done (<hash>)`, `blocked (<why>)`.
Pick the first `todo` card whose dependencies are all `done` (see `README.md` §1).

| Card | Title | Size | Depends | File | Status |
|---|---|---|---|---|---|
| M0-01 | Apply PD-18 (longer year) and PD-19 (shortage stops growth, tier stays) | S | — | [M0_foundation.md](M0_foundation.md) | done (ec34a4a, b5fe475) |
| M0-02 | Night is cosmetic; lamp posts retired (PD-20) | M | M0-01 | [M0_foundation.md](M0_foundation.md) | blocked (econ_tests "every house supplied" 7/8 at the minute-70 day boundary; patch v15 in tasks/wip, root cause in Questions) |
| M0-03 | Remove the population cap | S | M0-01 | [M0_foundation.md](M0_foundation.md) | done (78c2430) |
| M0-04 | Remove the fishery | S | M0-01 | [M0_foundation.md](M0_foundation.md) | done (b71f0b9) |
| M0-05 | Economy retune from the model | M | M0-02, M0-03, M0-04 | [M0_foundation.md](M0_foundation.md) | blocked (needs M0-02) |
| M0-06 | Docs: bring `logs/` in line with the master file | S | — (can run in parallel) | [M0_foundation.md](M0_foundation.md) | done (dc4a7ed) |
| M1-01 | Five jobs + Unassigned in the sim and the save | M | M0-05 | [M1_people_and_gathering.md](M1_people_and_gathering.md) | todo |
| M1-02 | Job totals command with trait-based picking | S | M1-01 | [M1_people_and_gathering.md](M1_people_and_gathering.md) | todo |
| M1-03 | Makers go where stock is furthest below its limit; station priority removed | M | M1-01 | [M1_people_and_gathering.md](M1_people_and_gathering.md) | todo |
| M1-04 | Unassigned gather where stock is lowest; "Balance for me" | S | M1-02, M1-05 | [M1_people_and_gathering.md](M1_people_and_gathering.md) | todo |
| M1-05 | Gather by days of cover | M | M1-01 | [M1_people_and_gathering.md](M1_people_and_gathering.md) | todo |
| M1-06 | One Camp replaces the three huts (data + migration) | S | M1-01 | [M1_people_and_gathering.md](M1_people_and_gathering.md) | todo |
| M1-07 | Camps pull Gatherers | M | M1-05, M1-06 | [M1_people_and_gathering.md](M1_people_and_gathering.md) | todo |
| M1-08 | Pin a person to a building (hidden extra) | S | M1-01 | [M1_people_and_gathering.md](M1_people_and_gathering.md) | todo |
| M1-09 | Waiting reasons per job (last day) | M | M1-03, M1-07 | [M1_people_and_gathering.md](M1_people_and_gathering.md) | todo |
| M1-10 | Capacity next to counts | S | M1-03, M1-07 | [M1_people_and_gathering.md](M1_people_and_gathering.md) | todo |
| M1-11 | Trip time per good and the wood split (facts) | S | M1-05 | [M1_people_and_gathering.md](M1_people_and_gathering.md) | todo |
| M1-12 | People sheet v1 (replaces the faction panel on Relaxed) | M | M1-02, M1-04, M1-08, M1-09, M1-10 | [M1_people_and_gathering.md](M1_people_and_gathering.md) | todo |
| M1-13 | Section acceptance: counts and Camps alone reach Settlers | S | M1-12 | [M1_people_and_gathering.md](M1_people_and_gathering.md) | todo |
| M2-01 | Bottom bar of 5, the ≡ menu, and no legacy tabs on Relaxed | M | M1-12 | [M2_ui_shell.md](M2_ui_shell.md) | todo |
| M2-02 | Sheet container (U8) | M | M2-01 | [M2_ui_shell.md](M2_ui_shell.md) | todo |
| M2-03 | HUD of 4 rows (U20) | M | M2-01 | [M2_ui_shell.md](M2_ui_shell.md) | todo |
| M2-04 | Toasts (U9) and the interaction pill | S | M2-01 | [M2_ui_shell.md](M2_ui_shell.md) | todo |
| M2-05 | Context button | S | M2-01 | [M2_ui_shell.md](M2_ui_shell.md) | todo |
| M2-06 | World icons pass | M | M1-01 | [M2_ui_shell.md](M2_ui_shell.md) | todo |
| M2-07 | Building card (U7, U24) | M | M2-02, M1-03, M1-09 | [M2_ui_shell.md](M2_ui_shell.md) | todo |
| M2-08 | Person, house and field cards | S | M2-07 | [M2_ui_shell.md](M2_ui_shell.md) | todo |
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
_(add defects or ideas outside your card's scope here)_

## Questions for the owner
- **M0-02 (night cosmetic) vs `tests/econ_tests.gd` "after 70 minutes every house is supplied" (still blocked, 2026-12-09, second worker).** The patch in `tasks/wip/` is now renumbered to save v15, merged with M0-04, and applies cleanly to this branch head (`r1_m0_tests` 43/43). What I found:
  1. **One real defect, fixed in the patch:** `jobs staff` (the pin) picks the nearest person; at minute ~37 of the seed-7 bot run that was a gatherer stranded in `path blocked` at (-16.8, 19.3), so the Maker role never started. The herb garden had no operator, medicine stayed 0 and the L2 house (needs medicine) was unsupplied for the rest of the run. The pin now skips `path blocked` people (regression test in `r1_m0_tests`, verified to fail without the fix). With it the run is back to 7/8, not 6/8.
  2. **The remaining 7/8 is a timing artifact of where the check samples.** A day is 120 s, so minute 70 is exactly tick 42000, a day boundary. `on_day` has just used one day of supplies, so a house counts as `supplied` only if it held its full two-day buffer before the tick. At minute 70 one house (a water gap) had taken a partial delivery (2 to 3 of 4 water, storage was low at that moment); at 3/4 it is above the 50% request fraction, so nobody tops it up even though storage then holds 9 water, and the tick leaves it at 1 of 2. Minutes 68 and 69 and the other even minutes are fine. HEAD without the patch passes only because all houses happen to be full at that tick; night work does not change station output (well cycles 331 vs 330).
  3. **Tried and rejected (game logic):** (a) houses ask whenever the buffer is below full: econ 3/8, haulers are tied up in top-ups; (b) ask only when storage can fill the whole gap: also 3/8. Both reverted, nothing of them is in the patch.
  Candidate fixes for the owner: (i) change the check as proposed before ("all houses supplied in at least 4 of 5 one-minute samples before minute 70, at most one waiting at minute 70", or sample at a mid-day minute such as 69); (ii) keep the check and change the bot (for example a second Hauler before minute 60); (iii) investigate why any extra top-up traffic collapses the boundary state (3/8), possibly a hauler-count issue the retune in M0-05 would change anyway. I did not change any test or the bot. M0-05 and everything after it waits on this; M1 cards depend on M0-05.
