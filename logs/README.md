# Outpost — AI developer knowledge base
**Snapshot:** Demo v0.20, 2026-12-07. Repository LightningEg/V, working branch `prototype/v0.1`. Verified gameplay revision `309553a54e42a3bdb07034a7f974bd0c6f318dce0d6bf457ee588e0d8f597049`. P0–P11 implemented; 684/684 automated checks passed. Not a production release or hardware-certified build.

This folder is a curated handoff, not a raw chat transcript. Read these files in order:
| File | Purpose |
|---|---|
| [00_START_HERE.md](00_START_HERE.md) | Fast context, project goals, constraints, current status |
| [01_GAME_DESIGN.md](01_GAME_DESIGN.md) | Full player-facing mechanics and progression |
| [02_ECONOMY_BALANCE.md](02_ECONOMY_BALANCE.md) | Quantities, strategic trade-offs, invariants, regional benefits |
| [03_ARCHITECTURE.md](03_ARCHITECTURE.md) | Source map, command flow, simulation and save ownership |
| [04_ASSETS_PROVENANCE.md](04_ASSETS_PROVENANCE.md) | Asset sources, creation methods, visual language and licensing rules |
| [05_DECISIONS_HISTORY.md](05_DECISIONS_HISTORY.md) | Approved decisions, milestone history, superseded behavior |
| [06_TESTING_RELEASE.md](06_TESTING_RELEASE.md) | Reproducible tests, CI, artifacts, signing and evidence |
| [07_OPEN_ISSUES_AND_WORKFLOW.md](07_OPEN_ISSUES_AND_WORKFLOW.md) | Remaining work, safe change process, acceptance checklist |
| [09_BOT_BASELINE.md](09_BOT_BASELINE.md) | Reference bot baseline report (Phase 2 M7) |
| [10_GAMEPLAN.md](10_GAMEPLAN.md) | Proposed Phase 3 plan (grid placement, scattered resources, economy fixes) and the road to a full game |
| [11_GREAT_GAME_PLAN.md](11_GREAT_GAME_PLAN.md) | Draft "trading valley" plan: clear production, neighbor settlements with traits, automated trade routes, combat that matters, big valley with fog (owner decisions pending) |
| [12_VALLEY_BLUEPRINT.md](12_VALLEY_BLUEPRINT.md) | Seed-41 region map, gameplay flow, implementation briefs, acceptance cases and owner proposals |
| [13_R1_EXECUTION_PLAN.md](13_R1_EXECUTION_PLAN.md) | **Current plan (2026-12-08):** R1 scope decisions and milestones M0–M6; cards in [`../tasks/`](../tasks/README.md) |
| [14_AUDIT_AND_GAMEPLAN.md](14_AUDIT_AND_GAMEPLAN.md) | **Audit of `main` (2026-12-17):** visual and gameplay findings with bot evidence, bug list, staged gameplan (loop → cut → beauty) and owner questions. A proposal until the owner answers |
| [CHANGELOG.md](CHANGELOG.md) | Append-only handoff entries for future AI developers |
| [15_SANDBOX_GAMEPLAN.md](15_SANDBOX_GAMEPLAN.md) | Sandbox proposal, opening probe, interaction defects, milestones and playtest criteria. |
| [16_OUTPOST_GAMEPLAN.md](16_OUTPOST_GAMEPLAN.md) | Current field guide, active and automatic play, production economics, proposed completion tests. |
| [17_ART_AND_PLAY_GAMEPLAN.md](17_ART_AND_PLAY_GAMEPLAN.md) | **Review of `main` (2026-12-20):** art, beauty and gameplay findings from a rendered 120-minute run; beauty track (frame, ground, water, buildings, life, map, sound) and gameplay track (finds, peaceful road, hero mid-game, winter, phone). A proposal until the owner answers its §6 |
| [18_ROAD_TO_THE_SECOND_CITY.md](18_ROAD_TO_THE_SECOND_CITY.md) | **Newest gameplan (2026-12-24), approved:** fights that make the player move (step 1, built), squads to send, what each tier gives, a boss at the pass, a second city close to home. Order of work in §8, how it is made in code in §11 |
| [19_EVERY_RUN_ITS_OWN.md](19_EVERY_RUN_ITS_OWN.md) | What makes runs differ: lands, luck, nests, villages, the Warden |
| [20_DEPTH_AUDIT.md](20_DEPTH_AUDIT.md) | **Newest plan (2026-12-28), trading and nests are partly built:** depth for every section, one at a time; trading and nests so far |
| [21_TRADE_AND_SCARCITY.md](21_TRADE_AND_SCARCITY.md) | **Trade by quantity and price (2026-12-28, built)**, the figures behind it, and what is still a plan: fewer goods, prices from work |
| [22_MECHANICS_AUDIT.md](22_MECHANICS_AUDIT.md) | **Newest plan (2026-12-29):** eleven mechanics that make games fun against ours, what to build next (A to F), and how lands, monsters, weapons and the early game should be linked (L1 to L5). Built: the Stoneback and L1 to L4 |

## Which source wins?
**Design (2026-12-08 on):** owner's latest message → [13_R1_EXECUTION_PLAN.md](13_R1_EXECUTION_PLAN.md) → [`design/outpost_pack/OUTPOST_MASTER.md`](../design/outpost_pack/OUTPOST_MASTER.md) Part A → everything else here. Files 10–12 and older design docs are superseded where they disagree.

Current executable source and `data/balance.json` determine actual behavior. The current owner-approved design contract constrains changes. This knowledge base summarizes both as of the snapshot; when a discrepancy is discovered, investigate and record it instead of silently overriding the owner's intent. Root [DESIGN.md](../DESIGN.md), [DECISIONS.md](../DECISIONS.md), [ARCHITECTURE.md](../ARCHITECTURE.md), [BALANCE.md](../BALANCE.md), [ROADMAP.md](../ROADMAP.md), [TEST_PLAN.md](../TEST_PLAN.md), [ASSET_CREDITS.md](../ASSET_CREDITS.md), [P3_REVIEW.md](../P3_REVIEW.md), [POLISH_REVIEW.md](../POLISH_REVIEW.md) and [DEMO_PLAYTEST.md](../DEMO_PLAYTEST.md) provide deeper history; older milestone text can be superseded by later implementation. Do not assume a historical proposed feature exists.

After each substantive change, update the affected current-state file(s), append a dated changelog entry with actual commit/test evidence, and maintain the root README. Do not include private chat history, personal details, secrets, raw signing keys, or giant generated logs here. Link to actual CI artifacts instead.
