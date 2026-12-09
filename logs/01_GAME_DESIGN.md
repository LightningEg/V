> **Superseded (2026-12-08)** by [`../design/outpost_pack/OUTPOST_MASTER.md`](../design/outpost_pack/OUTPOST_MASTER.md) and [`../logs/13_R1_EXECUTION_PLAN.md`](../logs/13_R1_EXECUTION_PLAN.md) where they disagree. Keep this file for history and detail only.

# Current game design — v0.20

## Current rule (2026-12-08)
Where this file disagrees with the list below, the list wins (details in `design/outpost_pack/OUTPOST_MASTER.md`).
- **Population cap removed** (master §2 Growth, §4.3): beds in supplied houses are the only limit; no replacement cap.
- **Caravans removed** (master §2, §4.9): trade is by villages, Traders and routes; blueprints come from fragments and finds.
- **Fishery removed** (master §2 Building placement): food comes from gathering and farms.
- **Lamp posts removed; night is cosmetic** (master §2 Night, §4.1): nobody sleeps, output per day is unchanged.
- **Five jobs** (master §4.2): Gatherer, Hauler, Maker, Trader, Guard, plus an optional pin; unassigned people help where stock is lowest.
- **Year ~46 min** (master §4.1): seasons of 6/6/5/6 days of 2 minutes; winter about 12 minutes and needs fuel.
- **Shortage stops growth, the tier stays** (master §4.3): an unsupplied house keeps its tier and takes no newcomers.
- **Calm rules C1–C7** (master §1.1): danger never enters your land; losses are small; no countdowns or spoilage; every number has a person carrying it; one change then watch; a session closes a loop; facts, never nagging.
- **No spoilage, ever** (proposal I11, accepted into R1): goods never expire.

## World and controls
48×48m ground, X/Z plane with Y up; 3×3 sections, each 16×16m and eight 2m construction cells per side. Central HQ is initially owned. Wood, scrap and food clusters outside HQ are safe renewable starter sources. Optional infected nest and seeded field opportunities are separate. Elevated fixed orthographic camera follows the player, portrait 540×960 design viewport expanded to display. Floating thumbstick; separate attack finger; contextual buttons; Map/Field Guide pauses the world. Keyboard: WASD/arrows, Space attack, E engage, F auto, R retreat/return, M map, Esc pause/close map. Map guidance walks physically using validated routes and breadcrumbs, not teleportation; manual intent cancels. Nest guidance stops outside danger. Passive minimap and locator are read-only presentation.

## Opening progression
1. Start at HQ with basic melee tool, three recruits, shared starter stock and empty bag. Approach resource nodes and stop; automatic gathering collects nearby unique targets until bag fills.
2. Walk to HQ deposit pad; partial deposit if capacity is limited. Only HQ heals. A depot can also deposit but does not heal. Track 12 wood and 8 scrap personally delivered; initial stock, worker deposits and trade do not count.
3. Assign at least one recruit at HQ. Build a depot or guard post after opening objective; then claim a cardinal-adjacent section. No mandatory combat to expand.
4. Choose personal tool/hauler, faction logistics, military, construction or recruits using shared surplus. Explore different region benefits. Delegate recurring tasks and optionally enable policies/fast-forward.
5. Explore finite opportunities or opt into challenges; recover and reinvest. Entire map and workforce can be reached peacefully.

## Economy and automation
Goods (Phase 2 M1): wood, scrap, food, water, planks, fuel, metal, tools, medicine, components (data/goods.json); ammo is a crafted consumable kept in the locker. There is no currency. HQ and depots use a single physical stock ledger; bag, worker cargo and cache are separate bounded pools. Protected floors limit spending/loss. Full storage blocks transfers rather than destroying cargo. Cache is reversible; confirmed discard only for surplus. Worker states include idle, outbound, gathering, returning, blocked, target met, going_home, guarding, injured/dead and path blocked. Workers carry physical cargo, choose reachable dropoff, preserve it on role changes and demolition; shared targets include in-flight units. Guard assignments are exclusive to named posts (or HQ watch), actual ready healthy guards provide coverage on arrival. Empty posts do not defend.

Gold, the treasury, the market, the supply contract and the gold-recovery purchases were removed in Phase 2 M1. Claims, recruits, raid/patrol rewards and the trader site are priced in goods (see 02). Barter happens at caravans from Phase 2 M6 (finite offers, value return ≤ 85%, validated at load). *[historical: superseded by "Current rule (2026-12-08)" above]*

## Gear and construction
One equipped weapon, one bag, optional armor. Standard and hauler profiles trade cargo, speed and ammo reserve. Melee fallback always available when ranged ammo is exhausted; auto reload and crafting are bounded. HQ ammo locker preserves rounds when changing bags. Personal tool and faction logistics compete for same cost; workshop unlocks ranged and armor, guard post unlocks training. All purchases and equipment changes are at safe HQ.

Build within owned cells. Footprints come from data/buildings.json (depot/warehouse 1×2 rotatable, workshop 2×2, guard post 1×1, ammo bench 1×1, sawmill/kiln/smelter/herb garden/lab 2×2, farm 3×3, huts 1×2, well 1×1, fishery 1×2). Buildings have levels L1–L3 (upgrade = a site on the building: delivered materials + builder work). Blueprint-gated buildings (workshop, farm, smelter, herb garden) come from the starting crate for now; the electronics lab stays locked until Pioneers; herb garden/farm need farmland, the fishery needs shore (placeholder map tags in data). Do not cross section boundaries, overlap occupied/protected areas, obstruct entrance/resource/gate routes, or trap actors. Preview and final commit validate again before charging. Depots add shared capacity and shorter routes, one per section, max four. Max one workshop, six guard posts. Confirm demolition; recover 50% rounded down only if new capacity plus refund fits. HQ is immutable; invalidated routes and guard assignments are reconciled. Claim only cardinal adjacency, not diagonal jumps. *[historical: superseded by "Current rule (2026-12-08)" above]*

## Risk and recovery
Nest: explicitly opt in, enemies preserve HP on disengagement; optional practice after clearance, a one-time reward if training region claimed. Field: seeded supply cache, stranded survivor, traveling trader, infected patrol; finite opportunities and finite rewards. Settlement: three raids unlocked after cleared nest and land milestones 2/4/6; explicitly accept with warning and risk preview. Guards fire only when staffed/ready, in range/line of sight; player can fight or retreat. A raid outcome resolves once, with serial/idempotent persistence. Risk is never initiated by a policy or timer. Loss caps per accepted raid: maximum 25 gate HP, 20% exposed physical stock (respect reserve), one recruit death; at most two deaths before full replacement/recovery and always two healthy survivors. Subsequent losses can injure instead, never violate healthy floor. Player emergency retreat at 20 HP. HQ, owned territory, upgrades, cache, cargo, treasury protected. Nest/patrol retreat does not cost settlement resources. Treat injury (food/wood), repair gate (wood/scrap), replace recruits, manually release recovery lock. Do not automatically release recovery or start another raid.

## P5 autonomy
Default off. Keep level (wood/scrap/food) never bypasses reserve. Buy/sell modes were removed with the market in Phase 2 M1. Repair policy uses configured surplus material above keep. Optional raid withdrawal at pressure threshold (2/4/6 seconds) only ends already accepted combat; same loss caps. Safe HQ, no motion and closed management required for economic policy execution. Repeat identical worker physics steps at 1×/2×/4×; no global speed scaling or accelerated combat. Objective runs: stock/gold/all targets/gate; pause on success, blockage, decision, 45s stall or 120 simulated seconds. Movement, danger, management and pause cancel acceleration.

## Onboarding, persistence, feel
Guide suggests resource/return based on deposited + carried stock and storage constraints. Open map to pause, navigate safely and inspect goals. Feedback reflects applied gain/damage/heal/transfer, not nominal values. Independent bounded audio voices with mute; mobile safe area, scrollable panels. Local autosaves save ledger, positions, workers, layout, gear, opportunities, active risk, loss history, policy budgets; paused restore, no offline accrual. Separate display preference (battery/balanced/detail) changes only presentation. Explicit restart erases save after confirmation.


## Phase 1 Milestone A additions (simulation core; no gameplay change)
- The sim keeps a calendar in simulated time: day = 60 sim-s, 3 days per season, 4 seasons (spring→winter), year = 12 sim-minutes. The HUD risk line shows season abbreviation and day of year (read-only). Nothing reads the season yet; it is a Phase 2 hook.
- `difficulty` (`relaxed` default / `standard` / `challenge`) is stored in the sim and in saves. Nothing reads it yet (Phase 3 hook).
- Observation speed cycles 1× → 2× → 4× → 8× → 16× → 1×. Safety rules unchanged: acceleration only at safe HQ with the hero idle and management closed, never auto-starts risk, accepted combat/raids force 1×, objective runs still stop after 120 sim-s. (The brief's "anywhere except combat" and removal of the HQ/avatar requirement belong to Milestone B and are not done.)
- Sim runs only while the app is open and unpaused; backgrounding pauses; restore is paused. No offline accrual or loss.


## Phase 3 (2026-12-08, owner request after the first hands-on play)
- **Resources by region** (owner, 2026-12-08, revised the same day). The map holds about 70 resource nodes generated from the sim seed (same seed, same map), each kind concentrated in its own region so a production chain can be built next to it: trees in the Timber reserve and the Woodland (the forest), scrap piles in the Scrapyard and the Salvage yard, berry bushes on the outer half of the Farmland (the half next to town stays free for farms and herb gardens; plus two in the Woodland), plus the nine starting nodes beside HQ. The HQ section, Watch ridge, Training grounds and Warehouse district stay open building land. Each node holds a few units (starting nodes 20/20/15, others wood 10, scrap 8, food 6). Gatherers walk to a node, empty it and walk on to the next one within 9 m before carrying the load home; two gatherers prefer different nodes. **A cut tree is gone** (its cell can be built on at once) and a new tree sprouts at a random free spot inside the forest regions 3 days later (seeded by day), so the forest keeps its size but moves; the three starting trees beside HQ have solid trunks and grow back in place. A picked bush refills after 2 days, an empty scrap pile disappears and 3 new scrap piles turn up at random free spots in the scrap regions each day, at most 34 live piles. Live nodes block building on their cell ("A tree is in the way. Gather it first."). No growth or loss happens while the app is closed.
- **Four jobs.** The People panel offers Gatherer (collects whichever raw good is lowest compared with its target), Hauler (the transporter), Maker (builds sites and runs stations) and Auto (the generalist), plus Guard on posts. Older roles (wood, scrap, food, operator, builder) still work and fold into these groups in the panel. **Balance for me** suggests a split (Makers for free station spots and open sites, about a quarter Haulers, the rest Gatherers) and keeps people who already fit; **Unassigned → Auto** puts everyone without a job to work. A Gatherer with nothing to gather, or a Maker with nothing to build or run, carries a waiting delivery instead of standing idle. A pinned Maker always runs its station.
- **Build mode.** Tapping a building card opens build mode: the camera goes to the overview, owned land shows as a grid (green free, red blocked), and a green/red outline of the building sits on the nearest free spot. Drag the outline or tap the ground to move it, Rotate, Nearest spot, Cancel, or Place. The outline runs the same placement check as the real command and also says when materials or the opening goal are missing; nothing is placed or paid before Place.
- **Take for stations.** At HQ or a warehouse the hero can take what stations are short of out of storage (never below the reserve, never past backpack room), carry it on foot and hand it over at the station; the HQ pad does not put those goods straight back.

## Phase 0 of the trading valley: clarity (2026-12-08)
- **Chains tab** (management): one button per good with its stock and live **made / used per minute** (measured over the last few minutes of play, "measuring…" for the first minute and after a load). Tapping a good shows **Made by** (gathered, or "Sawmill turns 2 Wood into 1 Planks", with the operator tier when it is not Survivors), **Used for** (recipes, building costs, house daily supplies, winter heating, lamps), the **full chain** from raw goods up, and every station that makes or uses it with its current reason; tapping a station row looks at it.
- **Station card**: the recipe as a flow ("2 Wood → 1 Planks · 6 s per batch · Settlers operator"), what the product is used for, then **one reason line** (▶) saying what is happening and the single most useful fix: give someone the Maker job, which tier is needed, storage has the input but no Hauler brings it, no input anywhere and where it comes from, the stock limit was reached (Limit +), storage is full, or nobody carries the output away. Buffers now list the goods they hold.
- **Carry props** were already in place: people carry a prop of the good on their back (`assets/models/carry/*.glb`).
- Read only: none of this changes the simulation, saves or balance.

## Phase A: the big valley (2026-12-08)
- The map is a valley of 6 × 6 regions (96 m), four times the old map; the starting town is the 3 × 3 middle-west part and is unchanged. The 27 new regions (forests, scrap fields, farmland, open land) start under **fog**. Walking within about 6 m of a region lifts its fog for good and shows "Discovered <name> · <what it holds>".
- Valley regions hold their own trees, scrap and bushes; they grow back where they stand. People only gather in explored land, so exploring opens new resources.
- **Claiming land**: Build tab → LAND (at the top). Tap a square: gold is yours, + can be claimed next, ? is unexplored. The card lists exactly what is missing (✗ explore it, ✗ must touch your land, ✗ finish the opening goal, ✗ build a Warehouse or Guard post, ✗ goods needed) or "✓ Ready". Claimed valley land can be built on like town land.

## Phase B: neighbors and coins (2026-12-08)
- Three settlements live in the valley for good: **Timberhold** (wood), **Ashforge** (metal and weapons), **Greenrow** (farmers). Explore to find them; each has a stall (trading post).
- **Coins** come only from selling. Carry goods there in your backpack and sell what they want; buy their specialty (into your backpack) or blueprints (Ashforge: smelter, electronics lab; Greenrow: farm). Prices move with their stock: the more you sell, the less they pay; they make their specialty and use their wants each day.

## Phase C: trade routes (2026-12-08)
- Build a **Trading post** (2 routes; level 2: 4 routes). Owner answers: the driver is just a **Hauler**; simple rules; no risk on the road for now.
- **Trade tab**: pick a Hauler, a village you have found, one good to **sell** (keep at least N at home) and one good to **buy** (until storage has N), then Start route. The Hauler fetches the surplus from storage, walks the real path to the village post, sells it for coins, buys with the town's coins if storage is below the line, walks home and stores it. With nothing to do it waits and says why. Stop frees the slot.

## Phase D: nests and guard groups (2026-12-08)
- Owner answers: infected nests block land; clearing gives safe, claimable land; Haulers can be hurt, "better to assign a guard to traders"; fighters can guard, follow or patrol, in groups; groups are **not capped**.
- Four **infected nests** sit in valley regions (from the seed; never the town or a settlement). Their region cannot be claimed until every infected there is dead. Walk up and they attack; the hero strikes back on their own; walk away to retreat (at low health the hero falls back to HQ, as in the arena). Survivors heal at dawn; dead infected stay dead; a cleared nest is gone for good.
- **Guards tab**: make as many groups as you like, put Guards in them (each Guard still needs a guard post) and give each group an order: **Guard town**, **Follow me**, **Patrol** an explored region (tap again for the next), **Escort** a Hauler (tap again for the next). Group Guards walk real paths and fight infected they meet.
- **Danger only by choice**: the infected only attack the hero, Guards on a follow/patrol/escort order and Haulers on a trade route. An unescorted trade Hauler that is hit loses the one load it carries and is injured (a bed heals it overnight). The Trade tab warns when a village's road passes a nest. Gatherers never go near an uncleared nest.


## Trading valley audit · 2026-12-08

A Hauler must reach its source and destination to trade. Stopping the route, replacing the buyer or removing the last Trading post prevents an outstanding sale. The worker keeps undelivered goods for a physical return trip. The sell floor is checked when loading. The Trade form previews nest danger on the reference path from town before Start. An escort fights only once in range. Changing a healthy group member to another role removes it from the displayed Guard count.

The developer map, current gameplay journey and proposed work orders are in the [valley blueprint](12_VALLEY_BLUEPRINT.md).
