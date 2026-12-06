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

## P1 verification (v0.01)
- P0 retry run https://github.com/LightningEg/V/actions/runs/47715010053 failed at checkout: `fatal: mismatched algorithms: client sha1; server sha256`. Godot never ran. P1 workflow initializes a Git repository matching the event SHA length and checks out the exact event revision. This corrects the identified mismatch; not yet verified.
- P1 test runner extends P0 checks: balance validation, geometry, nearest unique targets, 1 vs 3 gathering, capacity, partial/full deposit conservation, immutable snapshots, scene boot, collision setup, camera, opt-in, directional multi-hit, cooldown, telegraph/dodge/recovery, exit/disengage, automatic stop-loss, clear/no respawn. The first P1 run executed all 77 checks successfully (see evidence below). Local environment has no Godot and cannot resolve GitHub; CI provides execution evidence.
- Manual owner playtest: walk against HQ and obstacle; stop at a cluster edge then center and compare gather cadence; fill and deposit, check visible objective; fill HQ and confirm remainder; enter arena without E (safe), engage and face multiple walkers, dodge telegraphs, try F and R, leave arena, intentionally trigger low-HP retreat. Assess readability and enjoyment. No graphical test executed here. P2 gated on runtime evidence and owner review.

### Verified CI evidence — 2026-12-07 Cairo time
- https://github.com/LightningEg/V/actions/runs/47716005073 (job 146292277018, commit 13e58f3564f0a2008d5a563b9366a7ee5aa207b09139d1a51447349e8edece6b): matching-format checkout succeeded, Godot 4.4.1-stable installed, headless import passed, actual scene booted, and **77/77 checks passed**. Logs reported no script/parse errors. P0 bootstrap runtime blocker is resolved for headless Linux.
- Subsequent revision adds four checks (moving vs stationary cadence and deposit counter), improves partial-swing feedback, and adds a Windows x86-64 export preset + CI artifact. Re-run required for this revision. Windows binary export is distinct from Windows graphical testing; no desktop playtest claimed.
