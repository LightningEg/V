> **Superseded (2026-12-08)** by [`design/outpost_pack/OUTPOST_MASTER.md`](design/outpost_pack/OUTPOST_MASTER.md) and [`logs/13_R1_EXECUTION_PLAN.md`](logs/13_R1_EXECUTION_PLAN.md) where they disagree. Keep this file for history and detail only.

# Project Outpost — Development roadmap
Status: v0.20 P0–P11 implemented; 684/684 checks passed, Android and Windows exports verified. Physical device playtest and owner acceptance remain.
Owner: game design and playtest decisions (user). Implementation: coding agent.
Target: a complete, replayable, low-stress 3D strategy/automation prototype. Godot 4 + GDScript; Android-first portrait mobile experience; Windows is a secondary preview.

## Non-negotiable product rules
- Strategy and optimization are central; visible automation is the reward. Action is optional but skillful.
- Shared resources fund personal, economic and military investment. Limited concurrent capacity means money alone cannot eliminate trade-offs.
- Four primary economic resources: wood, scrap, food, gold. Ammunition is a manufactured consumable. Population is capacity.
- Limited carrying capacity, ammunition, recruits, building space, storage and equipment slots. No passive starvation or weapon durability.
- No artificial waiting, construction/research/recruitment countdowns, energy gates or monetized acceleration. Simulation time for physical actions is acceptable. Free pause and acceleration.
- Hybrid construction (owner approved): predefined adjacent territory sections can be claimed; buildings may be placed on a grid within owned sections. Layout must matter for travel and defense.
- Injuries, gate damage, bounded recruit death and resource loss are meaningful. HQ, technology, essential survivors and recovery reserves protected. No cumulative death spiral; no permanent losses when safely observing or offline.
- Randomness creates opportunities and tactical variation, not arbitrary punishment. High-risk encounters require deliberate commitment.
- Use free, commercially usable assets (Quaternius/Kenney candidates); verify each pack and retain license/provenance. Placeholders first; never require owner to rig models or manually assemble scenes.

## Work protocol
Each milestone: define rules -> implement smallest vertical slice -> run headless/unit/integration tests -> launch and playtest if runtime available -> record evidence and known defects -> obtain owner review before progressing. No claims of testing unless actually executed. Use separate branch prototype/v0.1, small logical commits, no merge into main without approval. Never silently change core game mechanics. Ask owner about consequential gameplay, visual, scope or risk decisions; implement routine technical choices independently. Maintain DESIGN.md, ARCHITECTURE.md, BALANCE.md, TEST_PLAN.md and milestone status in this file. Record unresolved decisions rather than guessing. Balance values provisional and editable. If runtime or asset import unavailable, report the blocker, deliver partial work and provide exact launch steps.

## Milestone 0 — Design lock and technical bootstrap
Status: complete; P0 bootstrap validated in P1 headless CI (77/77 combined checks, Godot 4.4.1). Desktop graphical feel remains a P1 review item.
Deliverables:
- One-page game identity, first-session loop, scope boundaries and player controls.
- Economy resource ledger specification, capacity model, combat/recovery invariants and construction rules.
- Decide camera orientation, active/idle combat activation, loadout mechanics, first objectives, grid size and expansion costs with owner where materially unresolved.
- Repository structure, Godot project, generated test scene, version-pinned toolchain, desktop run instructions, test runner and optional CI.
- Asset manifest with source, license, import path and placeholder fallback.
Exit gate: agreed scope and decisions; clean project boots; headless smoke test passes (or explicit runtime blocker); no manual scene assembly.

## Milestone 1 — Core feel / vertical slice (v0.01)
Status: P1.1 refinements approved and implemented, regressions and live physics tests passed. Owner graphical playtest still pending; owner explicitly authorized proceeding to P2.
Goal: prove movement, gathering and combat are fun without an economy.
Deliverables:
- Small fixed top-down 3D map, HQ, resource cluster, obstacle and enemy zone; camera and keyboard input.
- Character movement/facing, multi-target gathering, tool hit feedback and inventory capacity; automatic HQ deposit.
- Directional area melee attack, one infected AI, attack telegraph and simple retreat.
- Immediate feedback: highlights, impacts, animations or placeholder effects, HUD.
Acceptance:
- Positioning to gather 3 nodes is demonstrably better than gathering 1 with the same tool.
- One attack can damage several enemies inside its arc, not outside.
- Inventory never exceeds capacity; full storage retains undeposited cargo.
- Player can disengage and return safely; no arbitrary timers.
- Owner playtests movement, camera, controls and feel before expanding.

## Milestone 2 — Faction and basic economy (v0.02)
Status: implementation and automated verification complete; Windows playtest build exported. Owner review required before P3.
Goal: prove delegation removes chores and workforce allocation matters.
Deliverables:
- Central ledger for wood/scrap/food/gold; transaction validation, bounded storage.
- Three starting recruits; wood, scrap, food and guard roles; visible gather/carry/deposit cycle.
- Basic recruitment, instant marketplace (fixed buy/sell spread, finite quantities), trade contract.
- Worker target selection, storage routing, no blocked-worker deadlock. No passive consumption.
Acceptance:
- Recruit can repeatedly gather and deposit without player input.
- A recruit cannot produce and guard simultaneously; reassignment preserves carried cargo.
- Transactions conserve resources; no negative balances, infinite arbitrage or overflow loss.
- At least two viable ways of acquiring a needed resource, via gathering and trading.
- Owner approves pacing and first automation payoff.

## Milestone 3 — Strategy, loadouts and hybrid construction (v0.03)
Status: implementation and headless verification complete; signed APK exported. Owner review pending before P4.
Goal: demonstrate persistent trade-offs that cannot be solved by waiting.
Deliverables:
- Personal vs faction economic vs military upgrade options paid from shared ledger.
- Two weapon profiles (melee/ranged), finite ammo crafted from scrap, automatic reload/fallback, two backpack profiles; preview capacity costs.
- HQ plus workshop, guard post and depot; fixed territory sections with grid placement, validation of occupancy/bounds; claim adjacent sections through achievements + materials.
- Storage placement affects worker travel; guard post placement affects coverage; expand perimeter.
Acceptance:
- At least two opening builds with distinct benefits/costs and no obvious universally dominant choice in test scenarios.
- Ammo per attack charged once; hitting multiple targets yields better efficiency.
- Loadout/stock caps cannot be bypassed; no negative ammo.
- Placement rejects unowned/occupied cells before debiting; expansion adds usable cells and persists.
- Owner approves trade-offs, placement UX and expansion rules.

## Milestone 4 — Combat, risk and random opportunities (v0.04)
Status: implemented and automated verification complete; owner review pending.
Goal: make threats meaningful without stress.
Deliverables:
- Infected nest, roaming encounter, one opt-in counterattack against gate, optional challenge/reward.
- Guards, gate HP, injury, limited casualties, automatic retreat and safe HQ.
- Finite seeded opportunities: supply caches, rescue, trade offer; visible risk estimates and explicit acceptance.
- Loss caps per encounter and across consecutive defeats; protected reserve and core healthy population; recovery lock until player chooses to re-engage.
- Instant repairs and recovery routes.
Acceptance:
- Weak defenses can lose gate HP and bounded exposed resources; casualties never exceed agreed limits or reduce healthy core below floor.
- Retreat resolves encounter; no further destructive attack during recovery or protected observation.
- Two or more recovery approaches remain feasible after worst-case loss; no grinding gate.
- Same seed reproduces opportunity placements; different seeds vary opportunities.
- Owner approves stress level and stop-loss rules.

## Milestone 5 — Autonomy and no-wait controls (v0.05)
Status: implemented and verified; owner review pending.
Goal: settlement can operate safely without constant player input.
Deliverables:
- Automatic surplus sales, purchases with gold budget, repair policy, reserve rules, guard retreat policy.
- Safe observation mode; pause, 2x/4x, bounded fast-forward to objective (stops if target reached, blocked, market exhausted, decision needed or safety condition).
- Clear feedback for idle/blocked workers and economic bottlenecks.
- Local versioned saves with inventory, recruit state, buildings, territory, upgrades, seed and opportunity state. Safe load/reset. No offline accrual required in first alpha.
Acceptance:
- Run automated economy for multiple simulated cycles without manual input, deadlocks or reserve violation.
- No unbounded trading or free resource grants; acceleration uses same simulation rules as normal speed.
- Stop conditions prevent infinite fast-forward; save/load round trip preserves state.
- No permanent damage while protected observation/offline.
- Owner verifies that watching automation is enjoyable and that constraints remain meaningful.

## Milestone 6 — Alpha and mobile release candidate (v0.10)
Status: implementation and v0.11 deep polish verification complete. Owner physical-device and subjective review outstanding.
Goal: cohesive first playable experience, approximately 15 minutes of meaningful initial progression (design target, not a timer).
Deliverables:
- Replace placeholders selectively with consistent licensed assets; animations, sound, readable mobile UI, optional touch joystick.
- Tutorial through interaction, explain choices and bottlenecks; no lengthy scripted tutorial.
- Windows executable and Android test build when export tools available; resolution/input checks, profiling, bug fixes.
- Full integration regression suite, test report, documented limitations and build instructions.
Acceptance:
- New player can gather -> delegate -> trade/invest -> choose challenge -> fight or retreat -> recover -> expand -> automate.
- No critical softlocks, resource duplication, save corruption, unexpected permanent loss, or mandatory waiting in tested paths.
- Performance assessed on target hardware; no claims of mobile readiness without device tests.
- Owner approves alpha before adding further content.

## Post-alpha (not part of first draft)
Factories and production chains, electricity, conveyors, vehicles, rival factions, procedural regions, expanded tech tree, advanced tools. Add individually only when they deepen trade-offs or remove repetitive work. Multiplayer, backend and monetization excluded.

## Milestone tracker
| Milestone | Status | Review evidence |
|---|---|---|
| 0: Pre-production | Complete | D01–D08 approved; checkout fixed and bootstrap validated in P1 CI |
| 1: Core feel | P1.1 implemented and verified | 81 base + 16 refinement checks; owner authorized P2 before graphical review |
| 2: Faction economy | Playtest ready | 42 economy + 12 live physics checks; [Windows v0.02](https://github.com/LightningEg/V/actions/runs/47718991051/artifacts/16016881349) |
| 3: Strategy & construction | P3.2 playtest ready | 350/350 checks, [Android v0.032](https://github.com/LightningEg/V/actions/runs/47727590093/artifacts/16020730037), [rendered previews](https://github.com/LightningEg/V/actions/runs/47727590093/artifacts/16020505553) |
| 4: Threat & recovery | Playtest ready | 55 risk + 68 coherence checks; [verified build](https://github.com/LightningEg/V/actions/runs/47731090992) |
| 5: Autonomy | Playtest ready | 71 P5 checks; [Android v0.05](https://github.com/LightningEg/V/actions/runs/47733134292/artifacts/16022741386) |
| 6: Alpha | Demo ready | 612/612 combined checks; [Android v0.10](https://github.com/LightningEg/V/actions/runs/47735887837/artifacts/16024545005) |

## Decision log
- Approved: C — hybrid construction (predefined territory sections + free grid placement).
- Established direction: Godot/GDScript, AI-built, Windows prototype before Android, low-poly 3D, stress-free controlled risk, strategy/automation.
- Approved 2026-12-07: D01–D08 in DECISIONS.md, no changes. Numeric defaults are tunable after playtesting; material mechanic changes require owner review.
- Runtime gate history: P0 checkout failed because the repository uses SHA-256. P1 corrected object format; initial combined headless suite passed 77/77. Owner desktop playtest remains required.

## Mobile-first revision (P2m)
Owner directed Android and Last Stronghold-style interaction. Portrait, floating thumb joystick, contextual explicit combat engagement defaults to auto-melee, compact top HUD and HQ management overlay. Original game rules, maps, ledger and assets remain original. Android signed debug APK CI gate before P3. Device playtest remains necessary.

P2m implementation and automated verification complete: 165/165 checks, signed ARM64 debug APK and package validation passed. [Android build](https://github.com/LightningEg/V/actions/runs/47721242334/artifacts/16017817237). Real-device playtest, safe-area and visual refinement pending; P3 follows review. Android is the primary target, Windows secondary.

P3 verification: https://github.com/LightningEg/V/actions/runs/47723308894 — all 244 checks passed. Grid footprint, route clearance, depot logistics, gear, ammo, expansion and mobile tabs verified. Device playtest and actual guard combat remain open (P4). Durable saves remain P5.

## P3.1 / proposed P3.2 gate
See P3_REVIEW.md. P3.1 fixes demolition, cargo-preserving reroutes, worker safe routes, ammo locker and management feedback. P3.2 proposed: close gold exhaustion, refine territory value and guard assignments, minimal durable saves before P4, verify full economy playthrough and Android UX. Owner approval required for material changes. No P4 implementation started.

## P3.2 completion
Owner approved all P3 review recommendations. Implemented non-transferable gold shortfall recovery, milestone offers, eight distinct region benefits, stock targets, explicitly staffed guard posts, bounded construction, opt-in practice and one finite reward, versioned local saves with backup, portrait safe-area handling and rendered UI checks. Three starting-stock progression paths reach first claim without grants. 350/350 automated assertions met; CI https://github.com/LightningEg/V/actions/runs/47727590093. P4 subsequently implemented at owner request; actual phone playtesting remains outstanding. P5 now extends existing save schema and adds policy automation rather than introducing first persistence.

## P4 completion and whole-game coherence review
Verified revision b17e6cef4ff3a155064036f48ff6cd9501b148feffdc8ea90e2aa6b5cbe8dec4, https://github.com/LightningEg/V/actions/runs/47731090992. 483/483 automated assertions (350 prior, +55 risk, +68 coherence, +10 additional rendered checks). All nine territories and six recruits reachable without accepting threats or minting gold. Default worker targets leave backpack headroom; role changes honor new targets; cross-section construction cannot bypass limits. Three finite opt-in raids, seeded opportunities, actual guard coverage, bounded losses, two independent repair routes, treatment and replacement, explicit recovery, schema-2 migration and paused active-wave restore. Third consecutive failed raid without full replacement injures instead of killing; healthy floor blocks both death and injury. Android signing cache reused with identical v0.032 certificate. Remaining: real-device touch/performance, subjective pacing, final assets, P5 automation. No main merge. [Android](https://github.com/LightningEg/V/actions/runs/47731090992/artifacts/16022085051) · [Windows](https://github.com/LightningEg/V/actions/runs/47731090992/artifacts/16021407699) · [Previews](https://github.com/LightningEg/V/actions/runs/47731090992/artifacts/16020809166) · [Logs](https://github.com/LightningEg/V/actions/runs/47731090992/artifacts/16020974652).

## P5 verified completion
Source 86cdf72e9b96a6bec7e806606063ce1324734caf2c1483c3fcff6e9c72e34377, https://github.com/LightningEg/V/actions/runs/47733134292: 558/558 assertions (483 previous +71 autonomy +4 additional rendered checks). Safe HQ opt-in economic policies, finite offers, explicit purchase allowance and gold floor, keep-protected auto repair, optional raid withdrawal, 1×/2×/4× worker-only simulation, goal-based runs with 45s stall and 120s total limits, schema 3 policy persistence with schema 1/2 migration. Goal attainment pauses; management/movement cancels acceleration. No offline accrual or automatic threats. [Android](https://github.com/LightningEg/V/actions/runs/47733134292/artifacts/16022741386) · [Windows](https://github.com/LightningEg/V/actions/runs/47733134292/artifacts/16022393658) · [Rendered previews](https://github.com/LightningEg/V/actions/runs/47733134292/artifacts/16023125456) · [Test logs](https://github.com/LightningEg/V/actions/runs/47733134292/artifacts/16022018746). Same Android signing certificate as v0.032 and v0.04. P6 remains; physical phone performance, touch behavior, actual pacing and visual quality are not certified.

## Final demo verification
Verified gameplay source 5ee03c9877ba52e0f4d57ea14eb6266508af8e8af56cebd53dedb6a568c55f48; CI https://github.com/LightningEg/V/actions/runs/47735887837. 524 prior non-rendered checks +40 fresh-session demo journey +48 rendered portrait checks = **612/612**. Original world/character geometry and walking animation, consistent UI theme, compact responsive management panels, map/field guide, physically guided resource trips and safe nest approach, contextual HUD, simultaneous move/attack input and raid auto-toggle fixed. Final screenshots visually inspected; improved contrast and label overlap, restored objective and interaction text height and added regression checks. Full journey begins with actual starting stock and uses real physical gathering, worker routes, building, contract/claim, automation, optional nest combat, accepted raid withdrawal and save/load without resource grants. Android ARM64 signed export and Windows export verified. Same Android certificate as v0.05. No production signing; physical device performance/feel and owner acceptance outstanding. No main merge. [Android](https://github.com/LightningEg/V/actions/runs/47735887837/artifacts/16024545005) · [Windows](https://github.com/LightningEg/V/actions/runs/47735887837/artifacts/16024280331) · [Screenshots](https://github.com/LightningEg/V/actions/runs/47735887837/artifacts/16023578583) · [Logs](https://github.com/LightningEg/V/actions/runs/47735887837/artifacts/16023439600). Further features are post-demo, subject to owner review.

## Deep polish v0.11
Owner requested deep polish after P6. Two visual/interaction passes, real rendered screenshot inspection and targeted edge-case tests. Verified 7484d9242295215c623918a3493b584d8b212b9750411077af753392cd3e6eba, CI https://github.com/LightningEg/V/actions/runs/47768776130: 564 existing nonvisual +26 polish +60 rendered =650/650. [Android](https://github.com/LightningEg/V/actions/runs/47768776130/artifacts/16037176991) · [Windows](https://github.com/LightningEg/V/actions/runs/47768776130/artifacts/16036524399) · [Previews](https://github.com/LightningEg/V/actions/runs/47768776130/artifacts/16036663266) · [Logs](https://github.com/LightningEg/V/actions/runs/47768776130/artifacts/16037796764). Feature freeze retained. No main merge or device certification.

## v0.20 — P7–P11 release-candidate pass
Verified source: 309553a54e42a3bdb07034a7f974bd0c6f318dce0d6bf457ee588e0d8f597049; successful CI: https://github.com/LightningEg/V/actions/runs/47774968551.
[Android](https://github.com/LightningEg/V/actions/runs/47774968551/artifacts/16040082940) · [Windows](https://github.com/LightningEg/V/actions/runs/47774968551/artifacts/16039784553) · [Rendered previews](https://github.com/LightningEg/V/actions/runs/47774968551/artifacts/16039673130) · [Logs](https://github.com/LightningEg/V/actions/runs/47774968551/artifacts/16040645172) · [CI](https://github.com/LightningEg/V/actions/runs/47774968551)

- P7: batched static meshes, simplified decorative ground geometry, equivalent navigation-grid calculation and bounded route caching with topology invalidation. Persistent battery/balanced/detail rendering profiles; presentation-only settings.
- P8: 12,000 seeded mixed ledger operations (2,904 invalid operations rejected); bounded arithmetic, atomic failure, save-validation and interrupted-write recovery; committed primary/backup preferred over validated staged files. Protect recovered staged data before replacement. Twenty simulated minutes of workforce and policy operation with repeated checkpoints.
- P9: 240 seeded first-claim model scenarios, 60/60 each for tool, logistics, recruitment and hauler openings. Defaults retained pending physical playtest; simulations do not establish subjective enjoyment or real-time human pacing.
- P10: original equipment-aware player visuals, melee fallback, recruit role colors and retained procedural artwork, interface and feedback polish. No new game rules or third-party assets.
- P11: Android ARM64 and Windows ZIP exports with versioned build, clean runtime content, installation notes and SHA-256 checksums. Android version code 11, package com.lightningeg.outpost, same debug signing certificate as v0.032 onward; not production signing.

**684/684 automated checks passed** (590 existing nonvisual +31 release +63 rendered). Desktop raid sample: 433 draw calls / 683 objects / 22,811 primitives versus v0.11 481 / 731 / 35,477. Desktop rendering evidence only, not a measured Android frame-rate or thermal improvement. Android ZIP 27,344,956 bytes; Windows ZIP 34,361,343 bytes. Physical Android installation, touch/cutouts, FPS, thermals, player enjoyment and owner acceptance remain outstanding; Windows export was not launched on Windows. Prototype branch only; main unchanged.
