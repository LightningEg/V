# Provisional balance — P0
The owner approved the starting balance defaults on 2026-12-07 (D08 and associated design decisions). Values remain provisional tuning, not final balance. data/balance.json holds values in one place. Only map and movement values are used by P0. Others are design inputs for P1–P5; don't treat them as live gameplay.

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
