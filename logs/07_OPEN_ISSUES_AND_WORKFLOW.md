> **Superseded (2026-12-08)** by [`../design/outpost_pack/OUTPOST_MASTER.md`](../design/outpost_pack/OUTPOST_MASTER.md) and [`../logs/13_R1_EXECUTION_PLAN.md`](../logs/13_R1_EXECUTION_PLAN.md) where they disagree. Keep this file for history and detail only.

# Next work and AI contribution protocol
## Current release gate
P0–P11 scope is complete, v0.20 release candidate. Do not invent P12 or a broad feature expansion by default. Owner's next useful action is an actual phone session. Technical correctness is strong under tested scenarios but tests cannot establish whether this is fun.

| Remaining issue | Evidence needed | Next action |
|---|---|---|
| Android device performance | sustained FPS, heat, memory, battery under populated/raid scenes | compare Battery/Balanced/Detail on real phone; optimize measured bottleneck |
| Phone input and layout | actual cutouts, two fingers, gestures, focus/background | play on portrait hardware and record reproducible issues |
| Save/update reliability | actual install/update/force close/resume | verify same signing, old save restored, interruption recovery |
| Pacing and engagement | real time to first deposit/depot/claim, satisfying and tedious moments | observe 15–30 min fresh play; adjust provisional tuning after evidence |
| Art quality | screenshot/video review in play, readable silhouettes/feedback | improve original art where it improves clarity or feel, benchmark cost |
| Production distribution | owner decision, production signing and release policy | test package is not public store release; do not merge main or publish automatically |
| Windows compatibility | GUI launch on Windows | secondary smoke session if needed |

## Implementation workflow
1. Fetch branch head; inspect actual code, latest docs and relevant tests. Root docs contain historical proposals; verify current behavior.
2. Define the issue, expected behavior and measurable acceptance test. Preserve owner-approved constraints; ask only for material decisions.
3. Prefer a small focused diff, keep ledger/risk/save model authoritative. Add regression for found defect, not a weak fixture designed to pass. Do not weaken collision, risk or accounting assertions just to make CI green.
4. Run the pinned Godot import and entire CI release gate; include actual graphical rendering when UI/visuals change. For performance report comparable conditions, not guessed FPS. For balance distinguish model fixtures from full live journey and human play.
5. Inspect test failure logs, reproduce/diagnose, correct root cause or fixture as appropriate. Never report a passing expected-bug diagnostic as a fix. Record unresolved cases honestly.
6. Commit non-force on `prototype/v0.1` with expected head; no main merge or force overwrite. Version/package only when appropriate; verify artifact and certificate.
7. Update this knowledge base, root docs and CHANGELOG with date, intent, decisions, actual changes, evidence/commit, limitations, next gate. If no tests ran, say so and link prior verified baseline separately.
8. Keep keys, tokens, user private details, generated build files and raw CI logs out of source. Record asset provenance before import. Do not add third-party dependencies just for convenience.

## Minimum human playtest
Fresh start or preserve existing progress by upgrading matching APK; never uninstall to troubleshoot without explaining data loss. Verify guide and full bag handling, physical gather/deliver, recruit assignment and targets, depot/claim, policy budget and speed cancellation, equipment/finite ammo, map route manual override, optional nest, voluntary raid retreat and recovery, pause/background, local save and restore. Record device and game version plus exact reproduction steps, expected/actual, screenshot/video if useful. See root [DEMO_PLAYTEST.md](../DEMO_PLAYTEST.md).

## What not to do
Do not turn the game into an upkeep/grind/monetization loop, force combat, add offline loss, remove meaningful constraints, copy Last Stronghold assets, introduce free resource grants or unlimited profitable arbitrage. Do not call v0.20 a commercial-ready release, certify actual device FPS from desktop logs, or treat first-claim success as measured equal strategic value.


## Phase 1 status after Milestone A / A6 (merge point)
Done and CI-green: sim core (A), hero as sim unit with movement, hand labor and nest combat (A6a–c). The game plays as v0.20 plus: 1×–16× speed, calendar/difficulty hooks, save v4, dash (Shift).
Not done (see `SONNET_PROMPT_PHASE1.md` / `GAME_DESIGN_DOCUMENT.md` on `main`): raid/patrol combat in the sim and a touch dash button; Milestone B (overview map, delegation objectives, hero perks, selection card); C0 per-holder storage; C job system + stations; D worker construction. Drive asset pack (KayKit CC0 characters, sawmill models, palette) is catalogued but NOT imported: it was only reachable through the Drive connector (base64), so it needs to be committed to the repo before an import step; provenance and licence must go in `04_ASSETS_PROVENANCE.md` at that time.

## Trading valley audit · base 97c4a35, fixes 1aba894

Line numbers in this table refer to the base revision. The first four findings have simulations or staged-save regressions. The usability observations combine code inspection with a desktop 540×960 render.

| Severity | Source and concrete reproduction | Result on audit branch |
|---|---|---|
| High | `scripts/systems/settlement.gd:372`, `scripts/sim/sim_job_runner.gd:122,151`. Walk from HQ to the free nav cell at world (−28.5, 6.5) and back. Also finish an empty Hauler route away from the stall. | Valid westward paths work. Failed trade pickup releases the job. Failed delivery keeps the load. The previous branch rejected the western path and exchanged against an empty path. |
| High | `scripts/sim/sim_job_runner.gd:175,192`. Dispatch scrap to Ashforge. Remove the only post, or replace the route with a Greenrow food purchase before arrival. | Neither village stock nor coins change on refused exchange. Previously an old order could sell and the new order could buy at a different stall on the same tick. |
| Medium | `scripts/sim/sim_job_runner.gd:136`. Book scrap above 20, spend down to 21 while the Hauler is fetching, then load. | One scrap leaves storage. The base runner used the earlier booked amount. |
| Medium | `scripts/core/session_save.gd:194,335`, `scripts/sim/sim_groups.gd:225`, `scripts/sim/sim_world.gd:641`. Set a saved purchase to an unknown village, put a cleared nest on Ashforge, enter “abc” as an escort id, or change only a Guard's wound count before hashing. | Invalid records fail staged decode. The digest changes for different combat or transport states. Normal older records lacking the phase fields still load. |
| Medium | `scripts/sim/sim_groups.gd:42,69`. Create groups through 1000, or reassign a healthy escort member to gathering. | The 1000th group can be created and saved. A former Guard no longer counts as escort staffing. |
| Lower | `scripts/ui/routes_panel.gd:174`, `scripts/ui/field_guide.gd:140`. Inspect a dangerous route before Start, then finish the guide's first claim. | The form now warns about the reference road. The guide still ends in a general invitation. Trade's Start control is below the first screen in the empty 540×960 form. Guards shows its order controls but its introductory text omits the Guard post requirement. |
| Lower | `scripts/sim/sim_groups.gd:203`. Follow a stationary hero for 90 fixed steps from HQ. | A headless counting settlement measured 10 worker-path calls on base and 2 on the fix with the same target (41, 0, 38). This counts requests including cache hits. It is not an Android frame-time measurement. |

**Other audit results**

- Manual buy, sell and blueprint calls validate funds, goods, stock and pack room before committing. A running-sim-day market fixture bought a plank from Timberhold for 5 and sold it to Greenrow for 10. Village stocks moved −1 and +1, and the final pack was empty. This fixture positioned the hero at each stall to isolate pricing. The Phase C journey exercises actual Hauler walking. Selling creates coins, buying goods or blueprints spends them. Trade is open to profitable price differences between markets.
- Injury removes the current job. Both incoming and outgoing reservation totals are derived from that job. The three-person regression injures one Hauler, then hits a second worker with an outstanding reservation. Two people remain healthy and both bookings are released. A reported cargo loss is bounded by the pack. A Guard assigned from afar offers no immediate protection. The current reference-road warning can differ from a path that starts at an outlying holder.
- Claim checks require revelation and orthogonal adjacency. Claiming around an uncleared nest can open a different region while leaving the nest's own region blocked. Clearing it does not pay the claim cost or grant adjacency. The group/target order only exposes designated workers. Changing or cancelling an order can end exposure immediately, including outside town. Whether a withdrawing worker should remain exposed until safe is an owner decision about voluntary risk.
- Reproduce the onboarding gap on seed 41 by following the guide after the first claim. It gives no buyer or next stall. The opening guide's optional nest entry tracks the original training encounter. Valley nests have their own notices, infected and checklist. New-player comprehension remains a handset playtest question.
- Each active nest scans workers for eligible targets. Each living engaged infected scans that local target list. Engaged nests also scan Guards and nearby infected. Group movement queries engaged enemies per active Guard. The HUD refreshes at 10 Hz and Trade/Guards cache row keys. Resource views still refresh per rendered frame. Profile a busy road and open panels on a named low-end handset before changing iteration or pooling.
- `bootstrap_world.gd:180` spans 284 lines of boot wiring and `:2503` spans 161 lines of restore. Clock restore appears twice in that function. Preserve restoration order when extracting a subsystem. The apparent unused methods `_separate_walkers`, `_update_gather` and `_tick_workers` have live test callers. The trivial duplicate village-post wrapper in the route panel was removed.
- Existing nest-count validation permits fewer nests for legacy worlds whose owned land leaves insufficient space. The current save format records surviving infected HP and cleared land but restarts active combat on reload. Separate persisted wear from transient fight state in a future save specification if uninterrupted combat across sessions is desired.

The [valley blueprint](12_VALLEY_BLUEPRINT.md) maps these gaps to implementation briefs, acceptance cases and six owner decisions.

## V2 port: open items (2026-12-10)
- Economy pacing with the 7 new goods and village growth is unmeasured; the reference bot and `econ_tests` were not re-run (owner: long runs only on request).
- V2 migrants are not ported; M5-02 owns migration (it reads `neighbors.migrant_days`).
- The Market, Army and Explore sheets have not been looked at on a phone.
- M4-11 overlaps V2's outer-valley claim cost (30 coins, +20 per section owned); reconcile when M4-11 is picked up.

## Open after the run-based game (2026-12-22)
- Before the gate runs again: write `stage2_trade_tests`, `phaseC_tests` and `r1_m4_tests` anew for the new Trade page, then delete `scripts/ui/route_draft.gd`; correct the suites that pin old numbers.
- Measure a big wave and a fire tower on a real phone; listen to the new sounds (all made louder on 2026-12-23, only measured).

### 2026-12-24 — machines wait for goods that are in storage
Measured in a staged town (45 buildings, 20 and 30 people, storage kept full, 10 game minutes, one Hauler): machines stood 71 to 79 % of the time without goods that were in storage; 6 to 12 waits of over five minutes. Causes in `sim_job_board.gd`: the nearest load always wins (`weight / walk`), an empty machine counts no more than a half full one; one kind of good and 8 pieces a trip; no skill for Haulers. The staged town has a fixed mix of jobs, so real towns may do better.

## Open after the round of 2026-12-24
- The owner picks one of three logos (`tools/assets/make_logo.py` draws all).
- Late runs with 10 to 15 people, prices of copies and of upgrades by kind need play.
- At the final testing: suites that raise single buildings, pin prices of copies, use `g_crew` as a late skill, or expect outlined buttons and cards; regression checks for the carrying order, upgrade by kind, job levels and the first page.

## Open after the big test round (2026-12-24)
- Play on a phone: speed, size of the warnings, length of the crossing, the Warden.
- About 55 suites of the gate fail on old expectations, on `main` as well. Compare line by line with `main` until they are written anew. Not settled whether these show a real fault: `doors_tests` (3), `round2_trade_tests` (planks home again), `automation_tests` (2).
- Not seen yet: the open gate in the valley, mines, the convoy's cart on the road, a squad on its way.

## Open after the speed and land round (2026-12-28)
- **A phone has not measured it.** Wanted: Menu, Settings, Speed line on, a picture of it at the end of a run. All figures so far are from a desktop processor.
- Single long steps that are left: a planned building starts or a building falls (the walking map of the town is made anew, about 10 ms on a desktop), a save (about 5 ms). Next idea: put that map right for one building, as the map of the fight is now.
- "Balance" gives a town of 24 people whose machines run themselves 9 Haulers, 15 Gatherers and no Maker, although the machines have places free. The same before this round; whether that is wanted is the owner's call.
- `speed_tests` "with nobody there it goes on by itself, slower" calls `_room_at`, which is gone; fails on `main` as well.

## Open after the round of strong moves and forks (2026-12-28)
- **Nobody has played it.** To judge: every 4th blow, the strength of the seven moves, Hot blood against Volley, whether a fork feels like a choice, the price of steel rounds, fast against fine.
- Only the path of scrap and guns got the full treatment (chain, moves, skills). Wood, stone and the fields follow in the same way once the owner has played this one. Forks and fast or fine are already in all of them.
- `m6_tests` "save -> load -> continue equals an uninterrupted run": people who stood waiting set off again one step early after a load. It shows or does not show depending on the moment of the save; `main` does the same when the save is taken 3 or 17 steps later. Not harmful, not fixed.


## Open after the round of smarter people, chores and crowds (2026-12-28)
- **Nobody has played it, no phone.** To judge: whether the jobs feel right without touching them, how fast improving goes with many Engineers, whether twice the bodies is fun or noise on a small screen, and the frames in a big attack.
- The gain in goods was measured in made-up towns without attacks (28 to 44 people). In towns of 10 to 14 people it is small (about a fifth), and one of four starting runs reached Settlers later than before (26 → 32 minutes; the others 30 → 22, 20 → 20, 19 → 19).
- A look at the machines that is under way when the game is saved is not saved; after loading the next one begins anew, so people may be moved a little differently than without the save.
- "First" beats everything but the limits of the store, also hunger: that is meant (the player's choice), the page shows what waits for what.
- Offered and not decided: weapon finds from tough nests, visitors at the gate, great works, the full treatment for wood, stone and fields.

## Open after the round of more meaning (2026-12-28)
- **Nobody has played it, no phone.** To judge: whether the times for a fast clear feel fair to a person, whether deeper stages open too fast or too slowly, whether raised lands and joined parts make the late game too rich, and whether the card of a land is too long on a small screen.
- Land levels, parts and marks have no end; only the growing cost holds them. Long games were not played by bots with Engineers who raise land for hours.
- Trips by themselves (off at the start) send every Guard who is free.

## Open after trade by quantity and price, and nests (2026-12-28)
- **Nobody has played it, no phone.** To judge: whether the prizes change where you go first, which powers nobody picks, whether three powers in a run are too few or too many.
- Nests make the hero stronger once more. All of one land's nests give two or three levels of each material and 3 to 11 powers (8 lands measured); no fight was made harder in return.
- Not built: contracts, gifts and fame of villages; smaller numbers for new runs; nests that leave something on the land or go deeper.

## Open after walls in one go and the Stoneback (2026-12-29)
- **Not tried on a phone:** the speed figures are from a desktop without a screen; whether the lag after ordering many walls is gone has to be felt on the phone. Whether the Stoneback is clear without reading, and whether the butt of a gun is fast enough, only a player can say.
- Longest single steps that are left: `tick_workers` 5 to 9 ms at times, saving 3 to 6 ms, the first site that starts or ends once 18 ms (cause not found), models read ahead in the first seconds 10 ms.
- Undo of a Build all of more than 100 pieces was not timed; each piece works out the ways again.
- Build > Plans joins only neighbours of one kind: many single Guard towers are many rows.
- For the owner: which of A to F and L1 to L5 in [22](22_MECHANICS_AUDIT.md).

## Open after linking lands, monsters and weapons (2026-12-29)
- **Not tried on a phone.** Triangles and coloured points were counted on a desktop with software drawing; what it does for the frame rate has to be seen on the phone.
- To judge by playing: whether the three first weapons feel different enough, whether a wrong weapon is too weak (0.65), whether bonuses for the whole town make a big town too rich (the ends are in `sim_land.MOST`).
- The overview map still takes many draw calls (about 850 in a late town): grass, small things and the insides of nests could be left out there.
- Runs begun before this change do not load; a new one begins.
- For the owner: L5 and the ideas A to F in [22](22_MECHANICS_AUDIT.md).
