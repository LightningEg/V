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
