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
| Design identity, boundaries, invariants | DESIGN.md, BALANCE.md, DECISIONS.md | Written; decisions awaiting approval |
| Pinned toolchain and launch | project.godot, README, workflow | Written |
| Scene load, config validation | headless tests with passing exit status | Pending execution |
| Scene builds player/HQ/markers/camera/collision | headless assertions | Pending execution |
| Movement normalized, reset, camera/physics | automated checks + graphical desktop test | Pending execution |
| No manual asset assembly | scene generation and manifest | Implemented, runtime unverified |
| Owner review | explicit decision approval | Pending |

## Evidence / limitations
P0 authoring environment has no Godot executable and cannot reach GitHub directly over network; repository changes use GitHub connector. Therefore no local Godot import, headless run, graphical playtest, export or performance test was executed. CI is configured but must actually pass before claiming headless success. The roadmap allows explicit runtime blocker at P0; desktop feel remains a P1 gate. No functional gather, combat, worker, trading, placement or saving tests at P0, because those systems are not implemented. Future milestone tests are listed in ROADMAP.md.
