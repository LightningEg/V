# Reference-player bot: baseline report (Phase 2 M7)

Produced by `tests/m7_report.gd` driving `scripts/tools/reference_bot.gd` (commands + hero steering only, no sim writes). Desktop headless Godot 4.4.1, deterministic sim, seed 7, 60 simulated minutes, default map. Run: `godot --headless --script res://tests/m7_report.gd -- --minutes=60 --seed=7`. Targets are measurements of this bot, never pacing gates.

```
=== Reference bot report: seed 7, 60 simulated minutes ===
first_station: 1.1 min
first_claim: 7.0 min
settlers: 22.0 min
engineers: not reached
people: 12, houses: 6, stations: 3, tier: settlers
  0.4 min: placed sawmill
  0.4 min: placed shelter
  0.7 min: placed depot
  1.1 min: placed shelter
  1.3 min: placed well
  2.4 min: placed house
  3.2 min: placed house
  7.0 min: claimed (1, 2)
  7.3 min: placed depot
  7.6 min: placed shelter
  22.3 min: placed kiln
  22.3 min: placed house
carry share: hero 314 / workers 341 (hero 47%)
t=10 min  stock { "wood": 54, "scrap": 31, "food": 13, "water": 11, "planks": 18, "fuel": 0, "metal": 0, "tools": 0, "medicine": 0, "components": 0 }  people 6  tier survivors
t=20 min  stock { "wood": 58, "scrap": 31, "food": 24, "water": 11, "planks": 18, "fuel": 0, "metal": 0, "tools": 0, "medicine": 0, "components": 0 }  people 8  tier survivors
t=30 min  stock { "wood": 46, "scrap": 30, "food": 16, "water": 72, "planks": 16, "fuel": 0, "metal": 0, "tools": 0, "medicine": 0, "components": 0 }  people 12  tier settlers
t=40 min  stock { "wood": 14, "scrap": 30, "food": 4, "water": 74, "planks": 58, "fuel": 0, "metal": 0, "tools": 0, "medicine": 0, "components": 0 }  people 12  tier settlers
t=50 min  stock { "wood": 22, "scrap": 30, "food": 4, "water": 66, "planks": 58, "fuel": 0, "metal": 0, "tools": 0, "medicine": 0, "components": 0 }  people 12  tier settlers
roles (working / walking / idle):
  builder x1  4% / 2% / 93%
  transporter x3  3% / 26% / 72%
  operator x1  49% / 14% / 36%
  wood x3  2% / 18% / 80%
  scrap x2  1% / 16% / 83%
  food x2  2% / 22% / 76%
houses:
  house_10_18 residents 2 supplied false buffer 4
  house_8_10 residents 4 supplied false buffer 4
  house_9_8 residents 2 supplied false buffer 4
  shelter_10_16 residents 0 supplied false buffer 4
  shelter_8_14 residents 2 supplied false buffer 0
  shelter_9_14 residents 2 supplied false buffer 1
stations:
  kiln fuel: no_operator 100%
  sawmill planks: working 8%, waiting_input 3%, output_full 3%, no_operator 85%
  well water: working 13%, output_full 27%, no_operator 61%
settlers window 15-25 min: OK
M7 reference bot: 1/1 checks passed
```

## Reading the baseline
- Settlers at 22 min (seeds 1-4: 22.0 each) after one data tune; before it, 26 min. Acceptance window 15-25 min met.
- Engineers: NOT reached in 60 min. After Settlers the bot has no fuel/tools plan: Engineers need a supplied level-2 house (tools + medicine), a chain of kiln -> smelter -> workshop run by the hero (NPC operators are below tier), and 10 housed Settlers. The bot's later plan stalls in the first winter after Settlers (fuel starves houses, planks and water overproduce). This is a bot limitation, not a measured Engineers time; the 1.5 h target is untested.
- Hero carries about half of all gathered goods by 30-60 min (47%); early minutes are hero-heavy (80%+) because the crew is builder/transporter/operator first.
- Findings the bot exposed (data fixes made): the well was locked behind Settlers although level-1 houses need water for Settlers (deadlock) -> well unlock is now `start`; Settlers needs 5 (was 6) people in supplied houses (pace tune). Owner may revert either.
- Open design observations: the first winter (days 8-10) freezes arrivals because fuel needs a Settlers-tier kiln; only one wanderer arrives per day so population grows with days, not effort; storage fills with side products (planks/water) unless production is staffed down, because stations do not stop on their own.
