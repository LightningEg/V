# Project Outpost · Valley Blueprint and polish direction

*Combined 2026-12-08: the owner's Valley Blueprint and strategy brief, plus the polish direction agreed with the owner the same day. This file wins over older docs on the topics below. Implementation lives in small cards: `docs/work_orders/` (start with its README). Test findings: `logs/14_DEEP_DIVE.md`.*

## 1. North star

**Anno's connected production and trade, at Last Stronghold's pace, with StarCraft's question "grow now or secure the road?". Waiting is never punished.** The feeling: time to think, then satisfaction watching a plan execute.

**Design target.** A player can point at a person on the road and say "That's my Hauler taking spare planks to Greenrow. I need the food they'll bring back." Make that journey understandable before expanding the economy. The valley stays playable as an open-ended town for someone who never clears a nest.

## 2. Owner decisions (dated 2026-12-08)

| Topic | Decision |
|---|---|
| Long-term goal | **Open-ended sandbox.** No finish line; motivation comes from goals the player picks (section 6). |
| Nests on Relaxed | **They only block.** Never grow, spread or attack. They block the short road and land claims. |
| Staffing | **Town totals + optional pin.** The player sets worker/Hauler counts town-wide; the town assigns people. Optionally pin one person to a building. No supplier links, no drawn routes. |
| Layout | The player places buildings. Placement is the main strategic lever. |
| App closed | **Pause** (unchanged). Foreground sim runs the same orders with or without touch input. |
| Motivation | Pick-your-own ambitions, village friendship, a town that looks grown, land to uncover. |
| Prices | Gentle drift, shown as words: **cheap / fair / high** next to the coin number. |
| Hero | Hands-on until Settlers, then **explorer and leader**: opens villages, trades in person, finds things, leads clearings. |
| Caravans | **Caravans = village traders.** One trade system, not two. |
| Nest clearance | Opens a shorter safe road. A longer safe road always exists before it. |
| Branches | The valley line is the main line; polish happens on it. |

**Mechanics decisions (same day, round 2):**

| Mechanic | Decision |
|---|---|
| Seasons | **Longer year: ~45 min**, winter ~12 min (data: `clock.season_days`). One winter per session; heating still needs fuel. |
| Gathering | **Fully automatic** ("whatever is lowest"). The player's levers are layout, staffing counts and trade. |
| Shortages | **Growth stops, tier stays.** A house missing a supply blocks newcomers and promotions until fixed; residents keep their tier and skills. Replaces the tier pause (GDD 5.7). |
| Night | **Cosmetic only.** No sleep downtime; night is lighting and mood. |
| Lamps | **Removed** as a building (no gameplay job left). A purely decorative lantern may exist as a decoration. |
| Growth | **All four:** wanderers (current), village migrants (friendship), rescues found in the valley, and a bigger cap once the phone FPS test allows it. |
| Nest clearing | **The hero leads, the fight plays itself.** The player chooses when to go, who joins and when to retreat; attacks are automatic. |
| Fighters | **A Fighter count in town staffing.** No guard posts or groups on Relaxed. |
| Hero gear | **Explorer gear** replaces combat upgrades: boots (speed), bigger pack, lantern (fog sight), trader's ledger (better prices in person). |
| Storage | **Keep the shared limit** (HQ + warehouses). Full storage is a visible fact to fix. |
| Tiers | **New buildings** (current); no extra ceremony. |
| Speed | **Keep up to 16×.** |

## 3. The calm rules (check every change against these)

- **C1 Danger never comes to you.** It exists only where the player sends people. On Relaxed, workers never path through a nest's danger area. With no safe road, a route waits and says why.
- **C2 Losses are small and visible:** at most one load or one injury. Never the town, never a building.
- **C3 No clocks on the player.** No expiring requests or countdowns. Day rhythm (restock, regrowth, wanderers) is fine because it never punishes.
- **C4 Every number has a person carrying it.**
- **C5 One change, then watch.** Changing one thing (a building, a count, a route) shows its effect within 1–3 minutes.
- **C6 A session closes a loop.** 10–20 minutes finishes at least one visible thing.
- **C7 Facts, never nagging.** Problems show as facts with icons; nothing auto-fixes. "Balance for me" style buttons are fine because the player presses them.

## 4. The valley (seed 41 reference)

![Seed 41](valley-seed-41.svg)

- **Map:** 6×6 sections of 16 m (96 m). The town is the middle 3×3 and starts revealed. HQ is owned; walking reveals the rest. Villages, nests and resources depend on the seed; region names and types are fixed (`scripts/core/valley.gd`). Never show the developer map in the new-game guide.
- **Stalls and posts:** each village has a permanent stall on the south side of its footprint, where goods change hands. A player-built Trading post opens route slots (2 at L1, 4 at L2). Each route = one Hauler, one village, an optional sell and an optional buy.
- **Nests** block claims in their region. On Standard, a nest beside a road threatens travellers in range.

| Village | Buys from the player | Sells to the player | Blueprints |
|---|---|---|---|
| Timberhold | scrap, metal, tools | wood, planks, fuel | — |
| Ashforge | scrap, food, fuel | metal, tools, components | smelter 60, electronics lab 140 |
| Greenrow | planks, tools, fuel | food, water, medicine | farm 45 |

**Prices** (`sim_neighbors.gd`): base = 2 × good value; factor = 1 + 0.5 × (1 − stock/target); the player receives 70% when selling. Stocks restock at dawn. Prices move per unit, so profitable trips shrink as stock moves; that is not a duplication bug.

**Worked journey (test fixture).** First coin: carry scrap to Timberhold and tap **Sell 1** (2 coins at initial stock). First production route: discover Greenrow, make planks at a staffed sawmill, and let a Hauler take surplus planks there (7 coins per plank; food costs 4). Controlled demo:
- Setup: 11 planks, sell floor 10, one free slot, a healthy Hauler, a buy target one food above stock.
- Result: one trip leaves 10 planks, adds 1 food and nets 3 coins.
- Seed-41 headless check: Xan reached Greenrow on tick 151 and traded at 0.0 m from the stall. At tick 292 the town held 10 planks, +1 food and 3 coins.

## 5. The thinking: four decisions with visible payoffs

| Decision | What the player sees |
|---|---|
| **Where to build** | Walking seconds to the source, storage and export route, shown while placing. Count loads, not only metres: 2 wood make 1 plank, Hauler packs are finite. |
| **What to make with wood** | Planks or fuel: local use vs. which found buyer pays more. |
| **Who to sell to** | Each route card shows net per trip ("+3 coins, +1 food") and trip seconds. |
| **Whether to clear a nest** | "Uses 3 people for ~2 min. Greenrow trip 94 s → 61 s." Pulling people from production costs output now. |

The core loop is 2–5 minutes: **notice a need → change one thing → watch carriers solve it.**

**Staffing example:** with 6 people, set 4 workers / 2 Haulers. If planks pile up at the sawmill, move one to Haulers (3/3) and watch the pile. The sim picks the person and finishes any carried delivery first.

## 6. The four pulls (why come back)

1. **Ambitions board:** 3 optional projects drawn from the town's current state. They never expire; swap one per day. Rewards are one-time: friendship, a blueprint, a decoration or coins.
2. **Village friendship:** 3 levels from trade value with that village, including its traders at the HQ wagon. L2 unlocks a new good or blueprint; L3 moves prices one band in the player's favour and enables optional requests (no expiry). Friendship never decays.
3. **A town that looks grown:** tier houses, paving where people walk, plus cosmetic decorations bought with coins (benches, flags, gardens, a decorative lantern).
4. **Land to uncover:** each outer region holds 0–1 find, triggered when the hero walks in: a ruin with a blueprint, a survivor, a cache, or a scenic spot.

## 7. Engineering rules (unchanged)

- The sim owns all mutations, in 0.1 s steps. UI reads snapshots and emits existing commands.
- Keep stock, reserved stock, packs, payment and delivery distinct. Pausing, closing and opening panels never move goods.
- Any new currency source, remote transport or compulsory fight needs an owner decision.
- A save representation change needs a version bump, a migration that stages old data before replacing the live world, and a test.
- Every runtime commit: Godot 4.4.1, fresh import, `GODOT=godot tests/run_gate.sh`, visual smoke under xvfb, and a `logs/CHANGELOG.md` entry stating what ran and what is unverified.

## 8. Still open for the owner

1. Friendship thresholds and each village's L2 unlock (proposal: Timberhold = kiln upgrade + wood cart; Greenrow = farm + richer seeds; Ashforge = smelter + tools).
2. The first 20 ambition templates.
3. Standard/Challenge: keep today's raids or a gentler version.
4. The new population cap number (raise is approved; the number waits for the device FPS test).
5. Migrant rate per friendship level and the rescue share of finds.
6. Later proposals from the earlier blueprint: wagon vehicles with their own capacity, multi-stop routes, weapons and armour, Guards independent of posts, an explicit valley attack button.
