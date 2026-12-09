# Testing, build and release evidence
## Baseline
v0.20 tested source `309553a54e42a3bdb07034a7f974bd0c6f318dce0d6bf457ee588e0d8f597049`; [CI run](https://github.com/LightningEg/V/actions/runs/47774968551), job 146479956445, successful. 684/684 assertions (590 prior nonvisual +31 release +63 rendered).
| Test in tests/ | Checks | Purpose |
|---|---:|---|
| run_tests.gd | 81 | P0/P1 core |
| audit_p1.gd | 16 | recovery, retreat and combat regressions |
| p2_tests.gd | 42 | ledger, market, worker trips |
| live_playtest.gd | 12 | actual physics/input |
| mobile_tests.gd | 14 | touch/input |
| p3_tests.gd | 79 | loadout, build, routing and claims |
| p31_tests.gd | 28 | demolition, locker, reroute |
| p32_tests.gd | 58 | progression, targets, guard, persistence |
| p4_tests.gd | 55 | risk, recovery |
| coherence_tests.gd | 68 | all land and recruit slots peaceful, cumulative loss |
| p5_tests.gd | 71 | policy, speed, bounded run, migration |
| p6_demo.gd | 40 | live starting-stock journey without grants |
| polish_tests.gd | 26 | feedback, navigation and touch |
| release_tests.gd | 31 | adversarial operations, save interruption, balance, profiles |
| visual_smoke.gd | 63 | actual desktop rendered portrait bounds and screenshots |

Release suite: 12,000 deterministic mixed ledger operations, 2,904 rejected invalid operations; 240 seeded first-claim model variants (60 each tool/logistics/recruitment/hauler), 20 simulated minutes workers/policies/repeated checkpoints; huge rewards and nonfinite losses rejected, interrupted save and topology equivalence tested. v0.20 desktop raid sample 433 draw calls/683 objects/22,811 primitives vs v0.11 481/731/35,477. Do not describe this as real phone performance.

## Run
Godot 4.4.1 standard. Open project.godot/F5 or:
```sh
godot --headless --path . --editor --import --quit
godot --headless --path . --script res://tests/run_tests.gd
godot --headless --fixed-fps 60 --path . --script res://tests/p6_demo.gd
godot --headless --path . --script res://tests/release_tests.gd
```
Run every listed suite for release, using exact command/timeout in [workflow](../.github/workflows/p0-smoke.yml). Xvfb/GL Compatibility renders visual smoke at multiple portrait sizes; headless is not a substitute. CI scans for SCRIPT ERROR, Parse Error, ERROR and FAIL as well as process exit. The repository uses SHA-256 object IDs (64 hex chars); workflow checkout initializes the matching object format and fetches the exact ref. Do not replace this with an unverified SHA-1-only checkout. Use the pinned engine and matching export templates.

## Packages and signing
- [Android v0.20](https://github.com/LightningEg/V/actions/runs/47774968551/artifacts/16040082940), ARM64 ZIP 27,344,956 bytes; package com.lightningeg.outpost, versionName 0.20/versionCode 11; APK, install instructions and checksum.
- [Windows preview](https://github.com/LightningEg/V/actions/runs/47774968551/artifacts/16039784553), x64 ZIP 34,361,343 bytes; executable with embedded game data, instructions/checksum.
- [Rendered previews](https://github.com/LightningEg/V/actions/runs/47774968551/artifacts/16039673130).
- [Actual CI logs](https://github.com/LightningEg/V/actions/runs/47774968551/artifacts/16040645172). Artifacts can expire or need GitHub sign-in.
- Debug/test signing certificate SHA256 6f69a4356812116332767fb60e09a6ead4e80cf6b4381f67016a2947d6ac5d7d, matches v0.032 through v0.20; in-place update expected to retain data. Cache eviction/key change can break update. Never commit private keys or credentials; use appropriate secure repository signing configuration. Not production signing or Play Store release. APK signature, package/ABI and ZIP integrity validated; Windows executable exported, not launched on Windows.
- Verify new build artifact name/id/expiration, signatures and logs before sharing. Update versionCode monotonically for Android code changes. Exclude tests, screenshots, Markdown docs and development logs from runtime export; documentation-only commits do not require version bump.

Current device test gaps: actual Android installation/update, physical multitouch, cutout behavior, background/foreground, FPS, memory, heat, battery and human subjective pacing/enjoyment. See [DEMO_PLAYTEST.md](../DEMO_PLAYTEST.md). Do not claim these are verified.

## M2-13 clean UI rules sweep (2026-12-09, master 6.14; desktop/headless + xvfb, not a phone)
Each open sheet was dumped at a fresh start (540x960) and read against the ten rules. Fixed here: Chains no longer lists a good with nothing stored, made or used. Tested (`tests/r1_m2_tests.gd`, 95/95): at most one gold primary button on every sheet (People, Build, Trade, Valley, Facts, Chains, Guards, Hero) and exactly one on the building card; no zero-count row in Facts, Storage or Chains; the Guards row waits for a nest. The rest below is a reading of the dump, not an automated check.

| Rule | People | Build | Trade | Valley | Facts | Chains | Guards | Hero |
|---|---|---|---|---|---|---|---|---|
| 1 Only what exists | steppers for Gatherer/Hauler/Maker/Trader show "0" (needed to give the first person a job): open | locked cards shown with their reason ("needs blueprint", "at Settlers"): open | "Sell: nothing" form rows: open | n/a | pass | pass (fixed) | "0" count and "Group 1 · empty": open | unlock rows: open |
| 2 One primary | pass | pass | pass | pass | pass | pass | pass | pass |
| 3 One line per row | pass | cards are 2 to 3 labels: open | pass | n/a | pass | goods rows are two lines ("Wood 12 / measuring…"): open | pass | long lines: open |
| 4 Words over numbers | pass | cost numbers (icons carry the good) | pass | n/a | "+0 −0 a day" numbers: open | rates as numbers: open | pass | open |
| 5 No numbers in the world | not swept: gate and node labels such as "NORTH GATE 100/100" float in the world | | | | | | | |
| 6 One highlight | pass (tested) | | | | | | | |
| 7 Half-height sheets | by M2-02 (smoke checks the 540x960 half sheet) | | | | | | | |
| 8 At most 5 items | 5 jobs, pass | all groups at once: open (one category at a time is M3-01) | pass | n/a | pass | 10 goods: open | pass | open |
| 9 Icon plus word | bottom bar has words, goods chips have tooltips only | | | | | | | |
| 10 Nothing decorative | not swept | | | | | | | |

Open items go to the owner as design questions (`tasks/STATUS.md`); none was changed without a decision because each one trades a rule against being able to act (for example the zero steppers in People).
