# Reference-player bot: baseline report (Phase 2 M7, updated by Phase 2.5)

Produced by `tests/m7_report.gd` driving `scripts/tools/reference_bot.gd` (commands + hero steering only, no sim writes). Desktop headless Godot 4.4.1, deterministic sim, seed 1, 120 simulated minutes, default map. Full report: `godot --headless --script res://tests/m7_report.gd -- --minutes=120 --seed=1`. Gate mode (no arguments) runs seeds 1-3 for up to 30 minutes and requires the **median** Settlers time in 15-25 min. Targets are measurements of this bot, never pacing gates.

```
=== Reference bot report: seed 1, 120 simulated minutes ===
first_station: 1.1 min
first_claim: 5.3 min
settlers: 18.0 min
engineers: not reached
people: 12, houses: 5, stations: 4, tier: settlers
  0.4 min: placed sawmill
  0.4 min: placed shelter
  0.7 min: placed depot
  1.1 min: placed shelter
  1.4 min: placed well
  5.3 min: claimed (1, 2)
  5.3 min: placed house
  5.3 min: placed house
  6.2 min: placed depot
  6.6 min: placed shelter
  6.8 min: placed kiln
  8.3 min: placed house
  8.8 min: claimed (0, 2)
  9.1 min: placed depot
  12.0 min: traded rr3
  12.1 min: traded rr3
  12.3 min: traded rr3
  12.3 min: traded rr5
  18.2 min: placed herb_garden
  19.4 min: claimed (2, 1)
  19.9 min: placed depot
  20.8 min: placed smelter
carry share: hero 1278 / workers 334 (hero 79%)
t=10 min  stock { "wood": 30, "scrap": 26, "food": 20, "water": 10, "planks": 14, "fuel": 5, "metal": 0, "tools": 0, "medicine": 0, "components": 0 }  people 6  tier survivors
t=20 min  stock { "wood": 36, "scrap": 26, "food": 31, "water": 3, "planks": 16, "fuel": 6, "metal": 0, "tools": 0, "medicine": 1, "components": 0 }  people 11  tier settlers
t=30 min  stock { "wood": 40, "scrap": 30, "food": 40, "water": 10, "planks": 16, "fuel": 7, "metal": 0, "tools": 0, "medicine": 7, "components": 0 }  people 12  tier settlers
t=40 min  stock { "wood": 56, "scrap": 30, "food": 26, "water": 7, "planks": 16, "fuel": 7, "metal": 0, "tools": 0, "medicine": 7, "components": 0 }  people 12  tier settlers
t=50 min  stock { "wood": 60, "scrap": 30, "food": 26, "water": 8, "planks": 16, "fuel": 6, "metal": 0, "tools": 0, "medicine": 7, "components": 0 }  people 12  tier settlers
t=60 min  stock { "wood": 60, "scrap": 30, "food": 40, "water": 6, "planks": 16, "fuel": 6, "metal": 0, "tools": 0, "medicine": 7, "components": 0 }  people 12  tier settlers
t=70 min  stock { "wood": 50, "scrap": 30, "food": 40, "water": 8, "planks": 16, "fuel": 8, "metal": 0, "tools": 0, "medicine": 7, "components": 0 }  people 12  tier settlers
t=80 min  stock { "wood": 50, "scrap": 30, "food": 27, "water": 9, "planks": 16, "fuel": 8, "metal": 0, "tools": 0, "medicine": 7, "components": 0 }  people 12  tier settlers
t=90 min  stock { "wood": 52, "scrap": 30, "food": 30, "water": 9, "planks": 16, "fuel": 10, "metal": 0, "tools": 0, "medicine": 7, "components": 0 }  people 12  tier settlers
t=100 min  stock { "wood": 52, "scrap": 30, "food": 42, "water": 6, "planks": 16, "fuel": 10, "metal": 0, "tools": 0, "medicine": 7, "components": 0 }  people 12  tier settlers
t=110 min  stock { "wood": 54, "scrap": 30, "food": 24, "water": 8, "planks": 16, "fuel": 7, "metal": 0, "tools": 0, "medicine": 7, "components": 0 }  people 12  tier settlers
roles (working / walking / idle):
  builder x2  3% / 4% / 93%
  transporter x3  2% / 41% / 57%
  wood x3  4% / 15% / 81%
  scrap x2  0% / 6% / 94%
  food x2  2% / 16% / 82%
houses:
  house_10_16 residents 4 supplied true buffer 8
  house_14_16 residents 3 supplied true buffer 8
  shelter_8_14 residents 2 supplied true buffer 4
  shelter_9_10 residents 1 supplied true buffer 3
  shelter_9_14 residents 2 supplied true buffer 4
stations:
  herb_garden medicine: working 1%, no_operator 98%
  kiln fuel: working 4%, waiting_input 1%, no_operator 95%
  sawmill planks: working 2%, no_operator 98%
  well water: working 12%, no_operator 88%
settlers window 15-25 min: OK
M7 reference bot: 1/1 checks passed
```

## Reading the baseline (2026-12-08)
- Settlers: seeds 1-3 give 18, 18, 22 min (median 18) with the GDD value restored (6 people in supplied houses). The M7 tune to 5 is reverted: with the improved bot it gave 14 min, below the window, and the economy audit's own test (`econ_tests`) passes with 6 once the bot pins operators.
- The bot now: pins one operator per station that is short (jobs/staff), keeps a builder and two transporters first, buys metal then the smelter blueprint from the first Rust Road Traders visit (day 6; `rr3` stock raised 2 -> 3 so the 3 metal for `rr5` are buyable), claims the farmland section for the herb garden, builds depots per section, steers the hero to the smelter/workshop while tools are short, upgrades one house to L2 when a tool exists, and un-sticks the hero when it stops moving (the worker grid is coarser than the hero's collision rectangles).
- Engineers: NOT reached in 120 min. Observed blockers: (1) only 12 people (population cap) and the founders keep three shelter beds, so at most 9 people live in houses while Engineers need 10 Settlers in supplied houses (owner decision WO-11; retiring shelters shrinks the cap and was rejected); (2) transport throughput: with 12 people the 22 open transport jobs are served by two or three carriers, so construction sites wait for planks; (3) the hero does ~80% of the carrying. The Engineers time (target about 1.5 h) is therefore unmeasured.
- Bug found by the 120-min run and fixed: `SimJobRunner` assigned an untyped array to `worker.route` when the settlement changed under a travelling worker (script error in rare timing); now `route.assign(...)`.
- Open design observations: one wanderer per day makes Settlers day-count bound (about day 7-9 at the earliest); storage fills with side products unless production is pinned down; the first winter (days 8-10) briefly un-supplies houses until fuel arrives.
