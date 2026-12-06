# P1.1 — Core feel review and refinement proposal

Status: review only, gameplay source unchanged. Owner approval required for material mechanics changes. Baseline P1: Godot 4.4.1, 81/81 headless checks and a Windows export (see TEST_PLAN.md). No Windows graphical playtest yet. This document separates code-derived defects from tuning hypotheses and deliberate P1 scope exclusions.

## Findings (ordered by importance)

| ID | Severity | Evidence | Improvement |
|---|---|---|---|
| R01 | Blocker | 80 HQ cap, initial 26 physical stock, 54 free; renewable gathering; no withdrawal, discard, consumption or reset in-game. Fill 54 food/wood first and 12W+8S objective can become permanently blocked. A full bag with excess resource also prevents correction. | Reversible transfer of surplus to a visible overflow/cache or explicit discard with confirmation; protect initial reserve. Add an in-game restart option as backup, never the sole recovery path. Choose cache policy with owner. |
| R02 | High | bootstrap_world.gd retreat_to_hq resets position and immediately deposits/reheals, including a zero-damage E/R interaction. Cargo can be fast-traveled from arena. | Keep emergency stop-loss instant. For voluntary retreat prefer safe disengage + return on foot or guided automatic return; preserve all cargo, no penalties. Do not make emergency safety conditional on resources. |
| R03 | High | Exiting arena teleports surviving walkers home and preserves inflicted HP. Re-entry can repeatedly reset enemy windup; boundary timing risk exists because world physics runs before player movement. | Define explicit fight/retreat/recovery states; resolve movement before interactions; add leashed, non-attacking retreat state and no damage outside arena. Make re-engage deliberate and no free boundary resets. Owner chooses persistence rule. |
| R04 | High | Walker is Node3D, direct translation, no collider; separation ignores exactly coincident neighbors; overlap allows attacks in any direction at zero offset. | Horizontal collision/separation and deterministic minimum spacing, keep arena traversable. Stagger attack starts and show each telegraph distinctly. Verify no player/enemy overlap traps. |
| R05 | High | F blindly calls attack_once on cooldown even if no enemy is in arc; movement determines last facing. | Auto-melee should choose an eligible nearby target and orient or wait for player-facing target (owner decision). No auto movement/engagement by default. Manual mode remains directional and multi-hit. |
| R06 | Medium | 5m/s player vs 2.2m/s walker; 2.4m reach vs 1.35m; two hits 20+20 kill before 0.65s windup can complete if first swing ready. This is a tuning hypothesis, not playtest evidence. | Preserve safe advantage but make spacing and attack timing matter; tune stagger, small windup/recovery and approach geometry rather than add health grind. Test 1v1 and 1v3, novice and optimal play. |
| R07 | Medium | Hard camera snap, tiny player facing nose, no persistent aiming cue, raw percentage gather message, no animated tool, no sound, no route cues. HUD rebuilds stock snapshots every render frame and may widen as notice changes. | Smooth camera with reset snap, feet/heading indicator, short tool swing and distinct gather/hit FX, floating +resource, health/damage cues, compact anchored HUD, world markers and responsive prompts. |
| R08 | Medium | World code owns generation, input, physics, consent, state, feedback, geometry. Hard-coded arena dimensions live in world and walker; balance config permits spawn inside structures or arena, ties deposit pad to spawn. | Separate world layout, input commands, gather controller, encounter state, and view snapshots. One arena/deposit definition; validate spawn and pad against collision and zones. No giant framework. |
| R09 | Medium | 81 checks largely exercise methods and teleport actors, not genuine movement path, OS input, focus/pause, mixed-resource opening completion, render or exported executable launch. | Add action-based input tests, real physics movement/collision routes, actual gather/deposit loop, objective recovery, arena edge cases, focus/paused behavior, screenshot/Windows smoke where available. |
| R10 | Medium | Gathering only checks velocity; walking into a collider can count as stationary. Highlights precede full/blocked checks, implying resources still actionable. | Use movement intent plus valid in-reach targets; reset cadence on target set change; make blocked/full states obvious and verify actual collected targets. |
| R11 | Low | All resource nodes renewable, infinite source but no per-node lifecycle, no clear arena reward, relaunch only replay. Deliberately a P1 sandbox, not an economy yet. | Keep renewable P1 nodes; expose source behavior and final objective feedback. Add finite resource/market balance only with P2 as needed. No extra progression systems in P1.1. |

## P1.1 implementation order
A. Correct objective softlock and deposit/retrieval rules. Add unit and integration tests: full mixed stock, full cargo, recovery without reset, no creation/overflow, reserve preserved.
B. Fix encounter state and voluntary return; test no cargo teleport exploit, emergency stop-loss safe, no strike after retreat/focus loss, no repeated damage/reset reward.
C. Improve movement and combat feel: input actions, movement-before-combat ordering, heading, target-aware automation, separation, readable staggered telegraphs. Test multi-target manual and auto modes, collision edge cases.
D. Improve legibility: gathering stance/range, tool swing/FX, gain indicators, world navigation, stable HUD and compact prompts, pause/restart, camera smoothing. No imported assets required; verify resolution/readability.
E. Refactor only boundaries necessary for P2. Keep a simple testable inventory contract, data-driven layout/arena, stable command/step phases. Avoid building ledger/workers before P2.
F. Run headless regression, actual input/physics integration, export Windows, playtest. Record measured values and owner feedback.

## Suggested tuning targets (not approved numbers)
- One effective node versus three remains 1:3 per swing. Keep physical 0.75s interval initially.
- Opening objective should be reachable by a normal novice without reset; aim for a brief first active gathering cycle rather than add forced grinding. Current ideal collection time alone is 7 swings = 5.25s (4 wood + 3 scrap), excluding walking.
- Manual combat is directional and skillful. Auto-melee is reliable for safe observation during an accepted encounter, not a universal optimal solution. Preserve 20 HP stop-loss and free safe recovery.
- Avoid increasing time-to-kill purely through HP inflation. Use readable enemy movement and spacing as the difficulty lever.
- Add a short onboarding cue: locate resource -> stop for highlighted nodes -> return to green pad -> objective complete. No long tutorial.

## Owner decisions (only material changes)
I1. Recovery from full HQ: A) recoverable overflow/cache, B) explicitly discard excess (with confirmation), C) reserve room for unmet objectives (less flexible). Recommendation A with explicit confirmed disposal of surplus as last resort when cache is full; cache must be bounded/owned and not circumvent capacity. Reserve floor never lost involuntarily.
I2. Voluntary retreat: A) disengage and return on foot (emergency auto-retreat unchanged), B) safe automated return with physical travel, C) instant teleport remains. Recommendation B with ability to take over.
I3. Auto-melee: A) automatic nearby target facing and attack while stationary, B) attack only if target lies within existing facing arc, C) fully autonomous movement. Recommendation A; manual movement overrides orientation.
I4. Enemy persistence after disengage: A) retain HP/defeats and walk back to home while non-attacking, then new explicit engagement; B) heal living enemies on retreat; C) current instant reset with HP preserved. Recommendation A. No permanent losses in P1.

P1.1 must not add workers, trade, construction, currencies, research, multiplayer or permanent death. P2 remains gated on owner playtest and corrected regressions.

## Executed diagnostic evidence
CI run https://github.com/LightningEg/V/actions/runs/47717534269 (job 146297247025; revision ac985e47c06beeec621cb6967a97ae4e334c89ca65661f21101626a540882917) succeeded. Original regression suite 81/81 passed; the separate audit reproduced 6/6 target cases: HQ full without objective progress, full mixed cargo blocked, E/R cargo teleport, edge reset with HP retained, exact overlap/zero-offset arc, auto swing facing away. Audit is a controlled diagnostic using synthetic actor positions and calls, not a manual playtest or a claim that overlap occurs at a measured frequency. Windows export rebuilt. Logs: https://github.com/LightningEg/V/actions/runs/47717534269/artifacts/16016077938. No game source changed in this review; owner decisions above are pending.
