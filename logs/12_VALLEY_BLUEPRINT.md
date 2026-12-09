> **Superseded (2026-12-08)** by [`design/outpost_pack/OUTPOST_MASTER.md`](../design/outpost_pack/OUTPOST_MASTER.md) and [`13_R1_EXECUTION_PLAN.md`](13_R1_EXECUTION_PLAN.md) wherever they disagree. Kept as history.

# Project Outpost · A working trading valley

**Design target.** A player can point at a person on the road and say “That’s my Hauler taking spare planks to Greenrow. I need the food they’ll bring back.” Make that journey understandable before expanding the economy. Keep the valley playable as an open-ended town even for someone who never clears a nest.

**Read this map as a developer.** This is an actual seed-41 layout queried from Godot 4.4.1. The region names and terrain are fixed. The villages, nests and resource placements depend on the seed. The player sees nine town regions at the start, owns HQ alone, and uncovers the rest by walking. Never show the developer map in the new-game guide.

![All 36 sections of seed 41, starting HQ, village stalls and initial infected counts](valley-seed-41.svg)

On this seed, walking north from HQ toward North woods reveals Timberhold. Walking east toward Orchard ruins reveals Greenrow. Ashforge stands farther east in Quarry rim. Visit the stall on the south side of each village footprint. A stall and a player-built Trading post serve different purposes. The stall is where goods change hands. The town post opens route slots. A player can visit a stall before building a town post. Nest regions block claims. A nest beside a road threatens exposed travellers within range, including travellers in a neighbouring region. The coloured squares describe terrain and ownership rules, not guaranteed safe paths.

## How a session fits together

```mermaid
flowchart TD
  HQ["HQ · deposit 12 wood and 8 scrap"] --> People["People · give a survivor a job"]
  People --> Local["Build a Warehouse or Guard post · claim adjacent land"]
  People --> Explore["Walk beyond town · reveal the valley"]
  Explore --> Village["Discover a stall · see what its village wants"]
  Village --> Manual["Carry wanted goods to the stall · sell from pack"]
  Manual --> Spend["Buy supplies for the return walk, or save for a blueprint"]
  Village --> Chains["Chains · find a good the town can supply"]
  Chains --> Mill["Feed a station · staff it · collect its output"]
  Mill --> Manual
  Mill --> Route["Build Trading post · assign Hauler · set stock lines"]
  Route --> Road{"Road passes an active nest?"}
  Road -->|Choose another buyer| Village
  Road -->|Accept the trip| Walk["Hauler walks to stall · sells · buys · carries goods home"]
  Road -->|Choose protection| Guards["Staff a Guard post · group Guards · Escort the Hauler"]
  Guards --> Walk
  Road -->|Choose to clear| Fight["Approach with hero · Follow group helps · retreat is available"]
  Fight --> Land["Last infected falls · land can now meet the claim checklist"]
  Land --> Local
  Walk --> Observe["Inspect stock, prices and idle reasons · adjust one rule"]
  Observe --> Chains
```

**Worked journey.** Seed 41 gives a player two easy-to-explain businesses. For the first coin, carry gathered scrap past the HQ deposit pad to Timberhold and tap **Sell 1** at the stall. At initial stock it pays 2 coins. For the first production route, discover Greenrow, turn two wood into a plank at a staffed sawmill, then let a Hauler take surplus planks there. At starting stocks a plank earns 7 coins and one food costs 4. The return load goes into the Hauler’s pack before it reaches storage. These are first-unit examples. Prices move per unit and dawn changes local stock.

For a controlled demonstration, use 11 planks in storage, a sell floor of 10, one free route slot, a healthy Hauler, spare holder room, and a buy target one food above current stock. Keep other workers from moving those two goods while observing. With unchanged initial village stocks and no injury, the trip leaves 10 planks at home, adds one food on return and nets 3 coins. After that the Hauler waits. A disabled route or blocked path must leave goods traceable to a holder, a pack, a village stock, or a recorded nest loss.

**Observed in the headless sim.** In that seed-41 fixture, Xan reached Greenrow on tick 151. Both trade events occurred at distance 0.0 m from the stall. At tick 292 the town held 10 planks, one extra food and 3 coins, and Xan’s pack was empty. The fixture supplied the post and stock to isolate the trip. It does not measure how long a new player takes to reach this point.

## Strategy brief for the owner

The owner wants StarCraft’s tension between economic growth and military commitment, the ease of watching a town work in Last Stronghold, and Anno 1800’s connected production and trade. The intended feeling is having time to think and satisfaction in watching a plan execute.

**Owner direction.** The player places buildings and sets town-wide counts for workers and Haulers. These are the controls for shaping the supply network. The town assigns people, picks deliveries and walks the routes. A nest clearance should open a shorter safe trade road, with a longer safe alternative available beforehand. Foreground simulation follows the same orders with or without touch input. Ordinary pause, app backgrounding and loading keep their existing behaviour.

**First layout decision.** Put the sawmill near the wood source to shorten the incoming haul, or near storage and the export route to shorten the outgoing haul. A meaningful comparison counts loads as well as metres: two wood produce one plank, Hauler capacity is finite, and delivering from a distant holder can erase the apparent advantage of a nearby station. Show the real source, destination, carried quantity and waiting reason. Let the player decide where to build next.

**First expedition decision.** Let the player establish a productive route on the safe detour. Show a prospective shorter road and the active nest near it. Pulling people from production to clear the nest costs current output and can reduce future round-trip time. Re-evaluate path safety on the return leg and after changes to holders or the layout. Never infer consent from a period without touch input.

**Implementation gap.** The current worker pathfinder avoids the arena and respects obstacles and path weights. Valley trading currently warns about nests and exposes Haulers. Guaranteed safe detours require work on map generation and route choice. The model must prove an actual worker can walk a safe round trip for every served village, including around the full enemy threat area. If access is temporarily blocked, keep the cargo accounted for and show why the route waits. Preview the shorter path only when revealing it respects fog. Do not promise faster trips until measured with the actual endpoints and terrain.

**Staffing example.** With six available people, the player can set four workers and two Haulers in one town panel. If planks pile up at the sawmill, moving one place from workers to Haulers makes the target three and three. The sim picks an eligible person, finishes any carried delivery, then takes the next hauling job. The player can watch how the change affects the pile. Setting up a productive town requires zero individual assignments, supplier links or drawn routes.

## After the first shipment

| Player decision | Existing systems to connect | Visible payoff |
|---|---|---|
| “Should I make fuel or planks?” | The kiln and sawmill compete for wood. Two buyers want fuel. Greenrow also wants planks. The same goods have local uses. | Compare found buyers, local consumption and storage reserves. Let the player change one existing route rule and watch the next load. |
| “Can trading replace a missing chain?” | Earn coins by selling. Buy metal from Ashforge or save 60 coins for its smelter blueprint. The smelter also needs scrap, fuel, staffing and its required tier. | The player can buy a batch now or invest in making the good locally. Chains should make the dependency visible before a blueprint purchase. |
| “Is this road worth protecting?” | An escort consumes a real Guard who could defend town. The hero can approach with followers, retreat, or leave the nest alone. | Compare a protected run, a different buyer and an optional clearance. A cleared region can still need adjacent land and materials. |
| “What should I do tomorrow?” | Found buyers replenish supplies and consume wanted goods at dawn. Houses, production tiers, finite storage and route limits already compete for labour and materials. | Choose another buyer, fix a bottleneck or save for a blueprint. A future request can suggest a shipment while leaving these choices intact. |

## What exists and what the player still needs

| Moment | Working today | What should be apparent on a portrait screen |
|---|---|---|
| First five minutes | Guide tracks deposits, assignment, construction and a claim. The player can gather, deposit, delegate and pause. | After the first claim, give one concrete invitation to explore beyond a named, already visible town edge. Keep free walking available. |
| Discovery and first sale | Fog lifts, village appears on the map, notice names it, stall trades from the pack. | The discovery notice should explain one thing this buyer wants and how to reach its stall. An empty pack should suggest a good the player can actually get. |
| Production | Gatherers bring raw goods, Haulers move inputs and outputs, Makers work stations, Auto delegates. Chains exposes recipes, uses and rates. | Selecting planks should connect the sawmill, a found buyer, and the amount that can leave town after reserves. Unknown buyers stay hidden. |
| Automation | A built Trading post has 2 slots at level 1 and 4 at level 2. Each route has one Hauler, one village, an optional sell and an optional buy. | Before Start, show a single readable intention, the limiting prerequisite and road risk. After Start, distinguish a sale at the stall from goods delivered home. |
| Optional combat | Guard town, Follow, Patrol and Escort are real orders. Hero auto-strikes. Infected stay near their nests. Dawn heals surviving infected. Losses are bounded to the load and existing casualty rules. | Explain which Hauler a Guard is escorting, whether the Guard has caught up, and what remains in a nest. Give a clear choice to approach or leave. |
| Land | Adjacent revealed claims need opening progress, infrastructure, affordable surplus and a cleared local nest. Checks run again on claim. | Present the first actionable blocker and keep the whole checklist available. Clearing a nest opens eligibility. Claim costs and adjacency still apply. |
| Long play | Houses, tiers, blueprints, packs, lamps, ammo, paths, visiting caravans and opt-in risk already give goods other uses. | Use a found village’s demand to choose the next production investment. Introduce optional requests after the player can complete and explain a normal trade. |

### Economy reference for implementers

| Village | Buys from the player | Sells to the player | One-time blueprint purchases |
|---|---|---|---|
| Timberhold | Scrap, metal, tools | Wood, planks, fuel | None |
| Ashforge | Scrap, food, fuel | Metal, tools, components | Smelter 60 coins, electronics lab 140 |
| Greenrow | Planks, tools, fuel | Food, water, medicine | Farm 45 coins |

Trace real recipes from `data/recipes.json`. Two wood become one plank at the sawmill or one fuel at the kiln. Two scrap and one fuel become one metal at the smelter. One plank and one metal become one tool at the workshop. The well supplies water, farms turn water into food, and herb gardens turn water into medicine. The electronics lab uses metal and scrap for components. The ammo bench, fishery and pack recipes have their own outputs. Show only the selected good’s immediate chain on the phone. The broader graph belongs in Chains.

The economy deliberately changes during play. At maximum Timberhold plank stock and zero Greenrow plank stock, buying the first plank costs 5 and selling it at Greenrow pays 10. Repeating this consumes finite village supplies, decreases the spread and takes a real walk. Recheck both inventories, pack room, prices and elapsed simulation time before describing a profitable trip as a duplication bug. Prices and stock advance only in the running sim.

## The bridge · one small-model assignment at a time

Land these in order. Each row can be given to a fresh implementation model with this file, AGENTS.md and the named tests. Estimates below are developer effort, including regressions, before hardware playtesting. The interface changes in this table are proposed polish.

| Work order | Files to read first | Smallest change | Acceptance and regression |
|---|---|---|---|
| 0. Set town staffing · 2–3 days | `scripts/ui/faction_panel.gd`, `scripts/sim/sim_commands.gd`, `sim_job_board.gd`, `tests/jobs_tests.gd` | Give the player one town staffing control for worker and Hauler totals. Reuse the existing assignment commands and job board. Derive initial counts from existing assignments on load. | In a six-person fixture, change 4 workers / 2 Haulers to 3 / 3 in one action. No person or building link is selected. Respect available people, protected jobs, finite packs and in-progress deliveries. Verify save/load and repeat the edit while a Hauler carries goods. |
| 1. Connect the guide to discovery · 0.5–1 day | `scripts/ui/field_guide.gd`, `field_map.gd`, `scripts/sim/sim_neighbors.gd`, `tests/phaseB_tests.gd` | After opening goals, derive a next action from revealed land and found buyers. Give a player with a found village a stall direction and one wanted good. Label the optional training nest separately from valley nests. | Fresh seed shows zero hidden village names. Walk across discovery boundary, reopen guide, and see one actual buyer. Reopen an older game and derive the same hint. |
| 2. Connect Chains to a buyer · 0.5–1 day, after 1 | `scripts/core/production_map.gd`, `scripts/ui/chains_panel.gd`, `tests/phase0_tests.gd` | Add a “Found buyers” line for the selected good. Use village wants and discovery state. Give current unit price and remaining room. | For planks, Greenrow appears only after discovery. A full buyer shows its constraint. Opening the panel leaves stock, coins and state digest unchanged. |
| 3. Make the first route readable · 1–2 days, after 1–2 | `scripts/ui/routes_panel.gd`, `scripts/sim/sim_job_board.gd`, `sim_job_runner.gd`, `tests/phaseC_tests.gd` | Reuse the existing form. Show the worker, sale floor, buy target and next reason in one sentence. The audit branch adds a pre-Start warning for the reference road from town. Next, use the selected Hauler’s actual source and worker path for the estimate. | Exercise the worked Greenrow trip. Start with zero coins, a full buyer, a full destination and a changed route in separate fixtures. Verify accurate reasons and all account deltas. Keep previews read-only. |
| 3b. Prove the safe detour · 2–4 days for a prototype, after 3 | `scripts/systems/settlement.gd`, `scripts/sim/sim_nests.gd`, `sim_groups.gd`, `tests/phaseC_tests.gd`, `tests/phaseD_tests.gd` | Demonstrate a longer safe path and a shorter path after clearance in one controlled map. Inspect full path segments against the engagement and attack ranges. Extend to multiple seeds and holder locations before promising safe routes in general. | A Hauler completes outbound and return legs without entering danger, including while the hero has engaged a nearby nest. Clearing the selected nest makes a measured round trip shorter in the demonstration. Alter a building, invalidate the path and recheck safety before departure. |
| 4. Connect danger, Guards and land · 1–2 days, after 3 | `scripts/ui/groups_panel.gd`, `strategy_panel.gd`, `scripts/sim/sim_groups.gd`, `sim_nests.gd`, `tests/phaseD_tests.gd` | Show “Escorting [person]” and “catching up” when applicable. A revealed nest card shows living count, auto-fight on approach, and what clearing unlocks. Link back to the existing claim checklist. | Select a Guard who is far away, then injured, then reassigned. The road still shows danger. Clear a nest on a non-adjacent region and read the remaining blocker. Never auto-accept a dangerous journey. |
| 5. Verify portrait comprehension · 0.5–1 day plus device time, after 1–4 | `tests/visual_smoke.gd`, `scripts/world/bootstrap_world.gd`, `logs/06_TESTING_RELEASE.md` | Fix only the first observed confusing control or unreadable state per iteration. Use one primary action within thumb reach and preserve scrolling at 540×960. | Ask a new player to find a buyer, earn one coin, run one route, explain a waiting Hauler, and elect to clear or avoid a nest. Record completion, wrong turns and requests for help. Record actual handset, build, renderer, thermal state and frame times separately. |
| 6. Add a reason for the next shipment · owner approval, after 5 | Phase E proposal below, `data/neighbors.json`, `scripts/core/content.gd`, `session_save.gd` | First write a separate request lifecycle spec with reward accounting, save migration and repeated-submission cases. Build only after the owner accepts the rules. | A player can ignore or decline every request and keep the existing town running. Check expiry only on sim time. On restore, goods and rewards settle exactly once. |

### Copyable assignment for a smaller model

> Implement work order **[number]** only, on a new branch of the tested audit revision. Read the named files and trace one normal player action through the UI, command, model and view. State the reproducible symptom and expected result before editing. Use a fixture from the existing phase suite. Add the failing assertion, make the smallest production change, run that suite, then run the full gate and visual check. Append what ran and what remains unverified to the changelog. Return the commit, before/after evidence and the next work order’s dependencies.

The sim owns all mutations and runs in 0.1 s steps. UI code reads snapshots and emits existing commands. Reuse content validation for any approved data change. Before changing a save representation, specify what an old save lacks and how decode will stage it before replacing the live world. Keep stock, reserved stock, packs, payment and delivery distinct. A Hauler can finish carrying home a purchased load after its route is stopped. Pausing, closing the game and opening panels cannot move goods. Any new currency source, remote transport or compulsory fight needs an owner decision.

For each runtime commit, use Godot 4.4.1, import on a fresh clone, and run the repository commands:

```sh
godot --headless --editor --import --path .
GODOT=godot tests/run_gate.sh
mkdir -p screenshots
xvfb-run -a -s "-screen 0 1280x1024x24" godot --path . --rendering-driver opengl3 --script res://tests/visual_smoke.gd
```

## Decisions for the owner

| Proposal | Player benefit | Rough cost | Main risk / decision |
|---|---|---:|---|
| Phase E requests board | A discovered village asks for one visible good, giving an existing chain a short optional goal. | 3–5 days | Decide whether an ordinary paid delivery can also satisfy a request. Duplicate payout, expiry during pause and save retries need explicit rules. |
| Wagon model | An original visual model makes a trading Hauler recognizable from the overview. | 1–2 days | Start with the same path, pack and speed. Separate vehicle capacity would need another decision. Check readability and draw calls on a phone. |
| Multi-stop routes | Deliver at Greenrow, buy for Ashforge, then walk home with one driver. | 5–8 days | Define what to do with unsold cargo, a full stall, injury or a stopped route. Mid-leg save migration and editor complexity dominate. |
| Weapons and armour | A forge shipment can equip a named Guard and support a chosen clearance. | 5–8 days | Scarce equipment must have a finite owner. Decide what injury does to it and preserve the hero’s retreat floor. |
| Guards independent of posts | Let the player gather a larger expedition while posts retain their local defensive purpose. | 2–4 days | Decide how many people remain available for economic work and how town coverage is calculated. Old assignments must stay valid. |
| Valley attack button | Give an exploring hero an explicit strike with visible range and cooldown. | 1–3 days | Decide how the tap interacts with auto-strike and retreat. A second thumb action may obscure movement at 540×960. |

Start with work order 0 and the first trade journey in work orders 1–3. The first decision after a successful handset walkthrough should be whether a player who understands one trade wants a reason to make the next shipment. That result informs the Phase E investment.
