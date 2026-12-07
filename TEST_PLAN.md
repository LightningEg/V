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
| Scene load, config validation | headless tests with passing exit status | Passed in combined P0/P1 CI (see evidence below) |
| Scene builds player/HQ/markers/camera/collision | headless assertions | Passed in combined P0/P1 CI (see evidence below) |
| Movement normalized, reset, camera/physics | automated checks + graphical desktop test | Headless passed; graphical desktop pending |
| No manual asset assembly | scene generation and manifest | Passed in combined headless scene boot |
| Owner review | explicit decision approval | Passed — D01–D08, no changes |

## Evidence / limitations
P0 authoring environment has no Godot executable and cannot reach GitHub directly over network; repository changes use GitHub connector. Therefore no local Godot import, headless run, graphical playtest, export or performance test was executed. CI later passed; see evidence below. The roadmap allows explicit runtime blocker at P0; desktop feel remains a P1 gate. No functional gather, combat, worker, trading, placement or saving tests at P0, because those systems are not implemented. Future milestone tests are listed in ROADMAP.md.

## CI run 1 — 2026-12-07 Cairo time
- Run: https://github.com/LightningEg/V/actions/runs/47713931015
- Job 146285722303: failure in actions/checkout@v4. Git returned exit 128: `fatal: couldn't find remote ref 23f4bd61ac18bb00c388fb9e7cbf735c22accbef34aa26956f84c1b9c9fcd4f5` after three attempts. Godot installation, import and smoke steps were skipped. No test failures or successes can be inferred from this.
- Local environment: no Godot executable, GitHub DNS lookup fails. Workflow retry uses explicit event branch ref on push rather than SHA lookup, prints actual checked-out revision, and otherwise preserves pull-request checkout behavior. This is an attempted infrastructure fix, not a verified one.
- P0 design and source delivery closed under the roadmap's explicit runtime-blocker exception. P1 must run import and smoke suite successfully (locally or in CI) before building upon it. Desktop visual and collision playtest remains required.

## P1 verification (v0.01)
- P0 retry run https://github.com/LightningEg/V/actions/runs/47715010053 failed at checkout: `fatal: mismatched algorithms: client sha1; server sha256`. Godot never ran. P1 workflow initializes a Git repository matching the event SHA length and checks out the exact event revision. The correction was verified in P1 CI.
- P1 test runner extends P0 checks: balance validation, geometry, nearest unique targets, 1 vs 3 gathering, capacity, partial/full deposit conservation, immutable snapshots, scene boot, collision setup, camera, opt-in, directional multi-hit, cooldown, telegraph/dodge/recovery, exit/disengage, automatic stop-loss, clear/no respawn. The first P1 run executed all 77 checks successfully (see evidence below). Local environment has no Godot and cannot resolve GitHub; CI provides execution evidence.
- Manual owner playtest: walk against HQ and obstacle; stop at a cluster edge then center and compare gather cadence; fill and deposit, check visible objective; fill HQ and confirm remainder; enter arena without E (safe), engage and face multiple walkers, dodge telegraphs, try F and R, leave arena, intentionally trigger low-HP retreat. Assess readability and enjoyment. No graphical test executed here. P2 gated on runtime evidence and owner review.

### Verified CI evidence — 2026-12-07 Cairo time
- https://github.com/LightningEg/V/actions/runs/47716005073 (job 146292277018, commit 13e58f3564f0a2008d5a563b9366a7ee5aa207b09139d1a51447349e8edece6b): matching-format checkout succeeded, Godot 4.4.1-stable installed, headless import passed, actual scene booted, and **77/77 checks passed**. Logs reported no script/parse errors. P0 bootstrap runtime blocker is resolved for headless Linux.
- Subsequent revision adds four checks (moving vs stationary cadence and deposit counter), improves partial-swing feedback, and adds a Windows x86-64 export preset + CI artifact. Follow-up verification below. Windows binary export is distinct from Windows graphical testing; no desktop playtest claimed.

### P1 final automated verification and Windows artifact
- Run https://github.com/LightningEg/V/actions/runs/47716205759, job 146292926793, tested source commit 022c43350ddf13dfaa850190a76099788b574ff0347e2597165cca9b18edc88e: checkout, pinned Godot installation, import, **81/81 checks**, Windows template installation, Windows release export, artifact upload — all succeeded.
- Windows file identified by runner as PE32+ GUI x86-64 executable. Artifact: https://github.com/LightningEg/V/actions/runs/47716205759/artifacts/16015790981; ZIP size 34,144,140 bytes; retention 90 days. Test logs: https://github.com/LightningEg/V/actions/runs/47716205759/artifacts/16015477363.
- Owner graphical review is the remaining P1 gate. No Windows executable launch, rendering performance, or subjective feel is claimed from Linux headless verification. This evidence-only commit does not change tested game source.

## P1.1 + P2 verification — 2026-12-07 Cairo time
- Owner approved all P1.1 recommendations and explicitly requested P2. P1.1 source run https://github.com/LightningEg/V/actions/runs/47718196070 passed 81+16 checks. Initial P2 run https://github.com/LightningEg/V/actions/runs/47718630983 passed 81+16+38 checks and exported Windows.
- Expanded test run https://github.com/LightningEg/V/actions/runs/47718918172 failed one conservation assertion: the test had explicitly discarded one wood then expected the undiscarded total. Corrected setup by moving that wood to cache instead; no production-code change for this correction.
- Final tested revision 208a7c152f7dada0f01eabb737ef5889c5e1194015b2c986cce8e53eac1ddb9e; run https://github.com/LightningEg/V/actions/runs/47718991051, job 146301919255: **81/81 baseline, 16/16 P1.1, 42/42 P2, 12/12 live physics = 151/151**. Import and export succeeded. Live input tests actually move player through colliders, collect and deposit, pause/resume worker, and travel the guided route; not just synthetic position checks. P2 tests confirm finite offers, atomic transactions, reserve protection, repeated worker cycles, blocked recovery, and cargo-preserving role changes. No gameplay changes in evidence-only commit.
- Windows artifact https://github.com/LightningEg/V/actions/runs/47718991051/artifacts/16016881349 (34,188,801 bytes, 90-day retention), logs https://github.com/LightningEg/V/actions/runs/47718991051/artifacts/16017175199. Export success is not a Windows graphical launch. Owner must assess camera, HUD readability, audio, combat feel, pacing and worker animation. Fixed safe corridors and guard positioning are intentionally limited until P3/P4. No claim of Android readiness or general dynamic obstacle navigation.

## P2m Android evidence — 2026-12-07
- Owner requested Android and Last Stronghold as interaction reference. Portrait controls, compact HUD and HQ management overlay implemented; no imported game assets. First run 47720866385 passed 165/165 tests but export configuration failed because ETC2/ASTC import setting was absent. Retry 47721061698 reached APK signing but strict error scan rejected missing project icon; original SVG icon added.
- Tested revision 2407ea671d5b32f72a7600ac87b2618373f801145e8c29e06bb91cd734f3894f, CI https://github.com/LightningEg/V/actions/runs/47721242334 (job 146309151392). Godot import and 81 core + 16 P1.1 + 42 P2 + 12 live + 14 mobile = 165/165 passed. Android export, apksigner verification, package identifier/ARM64 ABI and ZIP integrity validation and artifact upload succeeded. [APK](https://github.com/LightningEg/V/actions/runs/47721242334/artifacts/16017817237) (ZIP artifact 26,968,641 bytes). Debug-signed with ephemeral key, not production-signed. No Android device installation, graphical/manual testing, performance benchmark or store publication claimed.

## P3 strategy and construction — 2026-12-07
- Initial run 47722651997 failed parse due to CanvasLayer inherited rotation member conflict; renamed widget. Run 47722742619 revealed a depot test attempted a protected food cell, and test errored accessing absent building. Test revised to assert rejection, choose clear cells and avoid nil access. Run 47723175694 showed an actual entrance snapping bug: 1.05m face offsets could round onto a solid nav cell; corrected search to sample progressively farther reachable points outside clearance and reject arena entrances. Added gate route check and strict depot travel improvement check. No weakening of reserve or placement protection.
- Final tested revision f2e1270c377bda9fb718cf5aab79cdd3d16c4dc0144a5a8ee4c38bbab373834a; run https://github.com/LightningEg/V/actions/runs/47723308894, job 146315729285. 81 core + 16 P1.1 + 42 P2 + 12 live + 14 mobile + 79 P3 = **244/244 passed**. Godot import and Android/Windows export successful. P3 checks verify purchase gating, shared budget choice, cargo/ammo overflow rejection, one round per multi-hit, armor, protected/unowned/occupied cell rejection, valid construction, cardinal claims, route connectivity, shorter depot route, mobile build/gear tabs and worker operation after construction. Tests include controlled fixtures with funded ledger; not an owner pacing assessment.
- APK https://github.com/LightningEg/V/actions/runs/47723308894/artifacts/16018338297 (27,007,211 byte ZIP artifact, signed ARM64, package com.lightningeg.outpost v0.03 versionCode 4, apksigner and aapt/ZIP checks passed). Logs https://github.com/LightningEg/V/actions/runs/47723308894/artifacts/16017419647. No Android hardware launch or graphical playtest; guard coverage is positional only, no damage/raids until P4; no save until P5. Ephemeral debug signing may require reinstall. P3 balance and layout UX are provisional; P4 gated by owner review.

## P3.1 refinement — 2026-12-07
Tested revision 54a358f3871f19b9c81c171e8ba59937cab560e817347976ec1f4ae397763911, CI https://github.com/LightningEg/V/actions/runs/47724599271, job 146319802540. Previous 244 checks passed, P3.1 27/27 assertions met (26 correctness checks + 1 expected diagnostic of gold exhaustion). Exact conservation on ammo locker, cap-safe removal and 50% refund, no repeat refund, blocked destination handling, worker rerouting after removed depot, idle return, scene building collider/label/entry removal, held touch attack reset. Gold sequence fixture is controlled with ample material stock; not a full opening playthrough. Arena route assertion presently checks vertices, not actual full traversal; expand next suite. Android signed ARM64 export and package/version/ABI checks succeeded; ZIP artifact https://github.com/LightningEg/V/actions/runs/47724599271/artifacts/16019361819 (27,018,980 bytes). Logs https://github.com/LightningEg/V/actions/runs/47724599271/artifacts/16019216690. Windows export succeeded. No device install or visual test. Source fixes and open risks in P3_REVIEW.md. P4 not started.
