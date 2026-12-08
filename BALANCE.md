# Provisional balance — Demo v0.10
The owner approved the starting balance defaults on 2026-12-07 (D08 and associated design decisions). Values remain provisional tuning, not final balance. data/balance.json holds values in one place. P1 uses map, movement, gather, physical storage, opening deposit and melee settings. Gold, recruitment, trade, equipment, construction and permanent loss settings remain design inputs for later milestones.

| System | Initial proposal | Rationale |
|---|---|---|
| Movement | 5 m/s, 20m orthographic size, 14m height/14m offset | Compact view, readable movement |
| Map | 48m × 48m test ground; 2m cells, 8×8 section | 16m section, 3×3 territory test bounds |
| Gather | 2m radius, max 3 targets, 1 unit per target per physical 0.75s swing | Positioning efficiency, not more clicks |
| Carry / storage | 20 physical units / 80 shared units, treasury cap 100 | Limited trips and shared capacity |
| Opening stock | 12 wood, 8 scrap, 6 food, 10 gold; 3 recruits | Starting recovery buffer; recruit assignments matter |
| Worker | 3.5m/s, 8 cargo, 1 unit per physical 1s work | Visible gather/carry/deposit cycle |
| Player combat | 100 HP, 20 retreat threshold, melee range 2.4m, 110° arc, 20 damage | Skillful positioning; escape protected |
| Ranged | 6 magazine, 18 reserve, 1 round per attack, 3 rounds/2 scrap | Limited consumable, melee fallback |
| Market | wood buy/sell 3/2, scrap 4/3, food 3/2; 10 units per offer | Finite spread prevents loops |
| Recruitment | 6 food, 8 gold; max 6 at start | Workforce choice, no timers |
| First depot | 12 wood, 6 scrap; +40 storage | Logistics improvement |
| First guard post | 10 wood, 10 scrap | Military vs economic allocation |
| First expansion | 30 wood, 20 scrap, 10 gold + opening objective | Layout and opportunity cost |
| Risk | ≤1 death per encounter, ≤2 until recovered; healthy core ≥2; ≤25 gate damage; ≤20% exposed physical stock loss | Bounded irreversible loss |
| Recovery | reserve wood 10/scrap 6/food 4; safe gathering always reachable; gate max 100 HP | No unrecoverable state |

Balance tests later: compare investment paths at equal initial stock/seed/ticks; measure units per trip, worker uptime, travel distance, guard coverage, time-to-first automation, recovery feasibility. Test trade spread, output capacity, maximal losses, minimum healthy population, no dominant opening, no forced waiting. Any changes go through owner review if they alter the design contract.

## P1 feel tuning (provisional, within approved mechanics)
Melee swing 0.55 s, walker HP 40, speed 2.2 m/s, attack range 1.35m, damage 12, telegraph 0.65 s, recovery 0.9 s; three identical walkers. HQ deposit radius 2.1m, gathering stationary threshold 0.15 m/s. These are editable in data/balance.json. Retreat at approved 20 HP; instant HQ recovery; no permanent damage or resources awarded by combat in this slice. Resource clusters renewable; full shared storage retains cargo. No gold flows or upgrade/recruit buttons until P2/P3.

## P1.1/P2 tuning
Cache 40 physical units; management batches 10. Three idle recruits initially; max six; cost 6 food + 8 gold while respecting reserves; each carries eight, moves 3.5m/s and gathers one per physical second. Buy/sell: wood 3/2, scrap 4/3, food 3/2; 10 buy and 10 sell units per kind, no refresh yet. One contract: 6 wood + 4 scrap → 28 gold (less than buy cost 34). Gold treasury 100. Fixed worker corridors, no guard combat in P2. Values are provisional and configurable; compare trips and role allocation in owner playtest.

P3 provisional values are in data/balance.json (strategy/buildings). Personal tool and worker logistics same cost (10 wood + 8 scrap), 25% shorter interval. Hauler cost 8W+6S, 32 cargo vs 20, 4.2 vs 5m/s, ammo reserve 9 vs 18. Workshop 14W+10S; ranged unlock 6W+12S; armor 4W+10S; guard training 8W+8S; guard radius 6m to 9m. Depot 12W+6S, +40 capacity; guard post 10W+10S. Expansion 30W+20S+10G. Ammo 2 scrap -> 3 rounds. No forced timers.

P3.1 provisional additions: demolition refund 50% material cost rounded down; HQ ammo locker 24. Gold budget audit: 10 initial + 28 one-time contract + up to 70 from finite sales =108 gross gold before buying. Eight claims and three recruits consume 104, leaving 4 without purchases. Interleaved sales and purchases plus recruitment can exhaust gold permanently. P3_REVIEW.md proposes owner-approved recovery contract/milestone offers; no current gold value changes.

P3.2 defaults: recovery cost +1 wood per missing gold, consumed as part of goal (never transferable gold); new territory +5 buy/sell units capped at10; stock targets wood30 scrap24 food10; regional work factors 0.85 for W wood/E scrap/SW food; NW timber and SE scrap clusters; north posts +2m radius; south depot +20 storage; NE 8 gold one-time training reward. Four depots max, one per section, one workshop, max six posts. Production targets and region effects provisional; owner phone pacing review needed. Autosave safe intervals 10s, no offline accrual.

## P5 current defaults
P4 revised initial worker targets W28/S22/F10 (60 combined; 20 headroom in 80 stock). P5 policy defaults off, keep W20/S14/F8 (effective keep never below protected reserve); gold floor10, purchase budget0; repair manual, withdrawal off. Cadence one policy transaction per simulation second; existing market rates and finite quotas unchanged; purchase reserves backpack capacity and incoming healthy worker cargo. Optional withdrawal pressure 2/4/6 seconds; accepted raid still resolves capped losses. Observation 1/2/4×; advance limit120 simulated seconds, stall45. No balance grants or artificial wait. These are provisional, pending phone playtest.

P6 retains P4/P5 mechanical values and protected loss limits. Camera width 13.2m, visual color/contrast and physical route approach changed only for readability and easier navigation; guided walks use existing movement speed. No resource grants, mandatory combat, passive consumption or new market opportunities introduced by P6. Fifteen-minute first expedition is a design goal, not measured human pacing; tuning awaits owner phone playtest.

## P9 simulation evidence (v0.20)
240 deterministic first-claim model scenarios; 60/60 successful for each of tool, logistics, recruitment and hauler opening paths. Numeric defaults unchanged; subjective balance and human time-to-claim require owner playtest. See release notes for CI.
