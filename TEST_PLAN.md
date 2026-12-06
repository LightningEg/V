# P0 test plan and evidence

## Commands
Using Godot 4.4.1 stable standard executable, from project root:
1. `godot --headless --path . --editor --import --quit` — import and parse
2. `godot --headless --path . --script res://tests/run_tests.gd` — deterministic smoke suite, exit 0 success, 1 failure
3. `godot --path .` — graphical desktop test; WASD/arrows, reset R, camera follows, collision against HQ/obstacle/perimeter, markers visible, no manual scene assembly.

GitHub Actions runs 1 and 2 on the prototype branch and PRs. It downloads pinned Godot 4.4.1-stable Linux standard binary; no secrets. A green Linux run is not proof of Windows playability. CI fails on import/runtime script errors logged even when Godot reports exit 0.

## Acceptance matrix
| Gate | Evidence required | Status |
|---|---|---|
| Design identity, boundaries, invariants | DESIGN.md, BALANCE.md, DECISIONS.md | Written; owner approved D01–D08 on 2026-12-07 |
| Pinned toolchain and launch | project.godot, README, workflow | Written |
| Scene load, config validation | headless tests with passing exit status | Blocked by checkout; not executed |
| Scene builds player/HQ/markers/camera/collision | headless assertions | Blocked by checkout; not executed |
| Movement normalized, reset, camera/physics | automated checks + graphical desktop test | Blocked by checkout; not executed |
| No manual asset assembly | scene generation and manifest | Implemented, runtime unverified |
| Owner review | explicit decision approval | Passed — D01–D08, no changes |

## Evidence / limitations
P0 authoring environment has no Godot executable and cannot reach GitHub directly over network; repository changes use GitHub connector. Therefore no local Godot import, headless run, graphical playtest, export or performance test was executed. CI is configured but must actually pass before claiming headless success. The roadmap allows explicit runtime blocker at P0; desktop feel remains a P1 gate. No functional gather, combat, worker, trading, placement or saving tests at P0, because those systems are not implemented. Future milestone tests are listed in ROADMAP.md.

## CI run 1 — 2026-12-07 Cairo time
- Run: https://github.com/LightningEg/V/actions/runs/47713931015
- Job 146285722303: failure in actions/checkout@v4. Git returned exit 128: `fatal: couldn't find remote ref 23f4bd61ac18bb00c388fb9e7cbf735c22accbef34aa26956f84c1b9c9fcd4f5` after three attempts. Godot installation, import and smoke steps were skipped. No test failures or successes can be inferred from this.
- Local environment: no Godot executable, GitHub DNS lookup fails. Workflow retry uses explicit event branch ref on push rather than SHA lookup, prints actual checked-out revision, and otherwise preserves pull-request checkout behavior. This is an attempted infrastructure fix, not a verified one.
- P0 design and source delivery closed under the roadmap's explicit runtime-blocker exception. P1 must run import and smoke suite successfully (locally or in CI) before building upon it. Desktop visual and collision playtest remains required.
