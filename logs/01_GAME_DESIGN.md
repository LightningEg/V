## Sandbox changes • 2026-12-19

- Automatic gatherers leave up to eight slots for missing processed goods in queued plans. Players and Traders can still fill them. Machine cards offer a shared Maintain target per product. Workers prioritize missing ingredients using configured recipes. Manual limits apply and cancelling restores the previous policy. Trade previews show estimated valley deals and reports show recent net coins per travel minute.

[Current control guide and proposed next steps](16_OUTPOST_GAMEPLAN.md). These implemented changes supersede older conflicting instructions.

- **2026-12-22:** Build shows one full-width card per building with its purpose, inputs → output, rate per Maker, cost by name and a More fold (where inputs come from, what the output is for, what each level adds). **Warehouse** is the big store, **Depot** the small one, and a **Drop point** is a small landing whose own cart takes goods to the nearest Warehouse with room (else a Depot or HQ). Facts → **Needs** lists what is stuck with one way out; in free play the most urgent one is a tappable line on the top bar. Tapping a good on the top bar explains it. A full bag names the nearest drop-off and an arrow on the ground points there. People shows what each job does.
- **2026-12-22 (second pass, supersedes older wording below):**
  - **Machines run by themselves.** Level 1 needs a Maker or the hero; level 2 runs alone at half speed; level 3 alone at full speed. A Maker always adds on top.
  - **Only inputs are carried.** What a machine or Camp makes goes into storage by itself (inside every stock limit; with storage full it waits). Haulers bring inputs, house supplies, lamp fuel and building materials, and fetch them from the nearest store that has them, Drop points included.
  - **Drop points** *(superseded 2026-12-26: they hold nothing, see "One stock, kept goods" at the end)* held 40 / 50 / 60, so a second full bag fitted while the cart was away.
  - **Hero:** 4.4 m/s and one swing a second at the start. The better tool brings the old gathering speed back (0.75 s); each rank of Fieldcraft adds 10% gathering and 7% walking.
  - **Hire** always says the one thing that is missing and its button goes there.
  - **Menus show pictures and amounts instead of sentences.** Trade: tap a village, tap what to sell or buy, tap Start. Rules, second village, trader choice and coin floor wait under More. Station cards keep their rare controls on a second page.

- Manual movement allows one unit from every live node in 2 m per swing, nearest first up to capacity. Guided travel and combat suppress harvesting. Personal building work goes to one nearby target. Fetched station supplies stay reserved until used at a machine or explicitly returned to storage.
- Inventory allows confirmed deletion of a chosen quantity from town stock or the backpack outside combat. Protected goods cannot be discarded. Build → Plans shows missing amounts and blocked placement reasons.
- At HQ the hero can train Packing, Fieldcraft and Craftsmanship with surplus goods. The rank costs are 6 wood plus 4 scrap, then 4 planks plus 1 tool. Total bonuses at ranks I and II are 5 and 10 slots or 10% and 20% speed. Crafted packs stack separately.
- People shows Auto jobs, hiring and guard orders. A paid hire costs 4 surplus food and one supplied bed outside the daily cap. The stall shows batch quotes and the discounted blueprint cost. An empty Workshop exposes recipe selection.
- Ordinary construction and machine eligibility no longer depend on population tier. Direct claims bypass introductory tasks and Warehouse checks. Automated claim saving retains its conservative preferences. A funded plan can start without a Maker. Earlier affordable plans take precedence.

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
- **Build mode.** Tapping a building card opens build mode: the camera goes to the overview, owned land shows as a grid (green free, red blocked), and a green/red outline of the building sits on the nearest free spot. Drag the outline or tap the ground to move it, Rotate, Nearest spot, Cancel, or Place. The outline runs the same placement check as the real command and also says when materials are missing; nothing is placed or paid before Place.
- **Take (owner, 2026-12-25: "I need to be able to take out what I want").** The Take button at a store opens a card with everything that lies there; a tap takes 1, 5 or as much as fits. **Take needed** on that card is the older quick way, described next. Since 2026-12-26 it opens on **Needed**: one row for each building site, each upgrade or building in line and each kind of machine, with what it misses and its own Take. Take on something in line opens it at once with what there is.
- **Upgrades in line (owner, 2026-12-26: "I can press on upgrade and it wait for queue").** Upgrade never needs the goods to be there. It starts when all of them are free; what cannot be paid lets the next one pass. The card and Build → Plans show what it waits for and cancel it. The next level can wait while one is being built. Whole wall sides wait the same way.
- **Bringing goods to an upgrade.** Goods he carries go to the upgrade first, then into the machine. Where a kind rises together any building of the kind will do, for the goods and for the work. While there is something to build he builds, else he operates. If he brings goods to something in line, it opens and takes them. Goods picked one by one at a store stay in the bag until he leaves that store.
- **Take for stations.** At HQ or a warehouse the hero can take what stations are short of out of storage (never below the reserve, never past backpack room), carry it on foot and hand it over at the station; the HQ pad does not put those goods straight back.

## Phase 0 of the trading valley: clarity (2026-12-08)
- **Management screen layout (2026-12-09, owner request "simpler, icons instead of words")**: the tabs are one row of picture buttons (People, Build, Facts, Chains, Trade, Guards, Hero, Risk, and Auto/Cache on Standard/Challenge, then ✕ Close; two even rows when there are more than 9) with the open tab's name under the row. While it is open the top bar keeps only the clock, goods, storage and goal (HP/bag, directions, gear and the save line return when it closes; the gear line shows on the Hero tab). The **People tab** (M1-12 data in the simple layout) shows "N people · N unassigned", then one row per job (Unassigned, Gatherer, Hauler, Maker, Trader, and Guard once a nest is revealed): job picture, name with "N pinned", the last day's working/walking/waiting bar (percentages in its tooltip), one short status line ("waiting: <top reason>" in amber, else "3 spots · 1 waiting" / "2 Camp slots" / "1 route slot", hidden at zero), and − count + (the M1-02 count command; Unassigned has no buttons). Then **Balance for me** (jobs balance) and a **More ▾** toggle holding the people list (tap to look, Pin steps through stations and Camps), guard posts, housing, job activity and the stop-gathering targets. No per-person role dropdowns (owner rule, M1-12). It is only as tall as its rows, so the world stays visible below.
- **Build tab (2026-12-09)**: a **Buildings | Land** switch. Buildings shows cards grouped by production chain, each header with the chain's goods as icons: Homes (shelter, house, well), Gathering (camp, farm, herb garden), Wood → planks/fuel (sawmill, kiln), Metal → metal/tools/components (smelter, workshop, electronics lab), Storage & trade (depot, trading post), Defence (guard post, ammo bench). A card shows the name and its cost as good icons with numbers (red when short) and, only when goods are not the problem, two words ("needs blueprint", "at Settlers", "opening first"). Inside a group, ready cards come first. Tapping a card opens the in-world placement as before. Paving and the hand-placed spot grid (section/type pickers, rotate, 8×8 grid, Build/Remove) sit behind **More ▾**. Land shows the 6×6 map, the land card and Claim.
- **Guards tab (2026-12-09)**: "Guards" with − count +: (+) makes one person a Guard on the first free post (Unassigned first, then the largest other job); (−) sends the last Guard back to Unassigned. With every post taken, (+) is off and one line says to build a guard post. Each group is one line ("Group 1 · guard town · names") and a row of order pictures (tower = guard town, footsteps = follow me, loop = patrol, shield + crate = escort; tap again for the next region/Hauler) and ✕ to remove it. The help paragraph is gone; names live in tooltips. Short tabs are only as tall as their content.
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

### M4-01 Relaxed valley nests

Uncleared nests hold their section and block the short road for workers and Traders. The hero can walk inside the ring and use the existing attack control to strike deliberately. Relaxed nests stay still, deal no damage and keep their wounds across dawns. Clearing one removes its claim and routing restrictions. On Standard and Challenge the existing nest combat and dawn healing still apply.

### M4-03 village stall sheet

At a village stall, Trade opens the existing half sheet with a village portrait icon, separate buy and sell columns, and a pack and coin summary. The pill shows the next unit’s coin quote and the stock-driven cheap, fair or high band. Bands use each side’s unrounded price relative to its usual rate, so normal stock reads fair before rounding and the spread. The sell actions only appear for goods the hero carries. Auto-gathering pauses at the stall.

## Good life (2026-12-22)
Houses (not Shelters) enjoy **Bread** (2 a day) and **Clothes** (1 every 3 days). While a House enjoys one, everybody who lives there works 10% faster at gathering, machines and building; both give 20%. It is only ever a bonus: a House without them stays supplied, nobody slows down, leaves or stops growing. Haulers bring them after everything a House needs, and the hero can hand them over. This gives Farm → Bakery and Flax → Loom → Tailor a use at home; before, both ends could only be sold. The House card, the person card and the People sheet show the bonus.

Working machines show it: smoke, sawdust, sparks or drops, and the picture of a finished good pops up.

## Production goals (2026-12-22)
**Feast table** (Build › Homes, 6 planks + 4 wood). The player picks dishes: Bread, Fuel, Cloth, Medicine, Clothes, Components. Haulers bring enough of each for everybody, after everything the town itself needs, and only from what is spare; the hero can lay it too. Feast! eats every full dish: all people work and walk faster for 3 days, more with more dishes (4% to 35%). A feast started during another one follows it. Nothing starts by itself, expires or is taken away. A removed table gives its goods back.

**A choice for each machine** from level 2, free and changeable at any time: machines with inputs are **Fast** (+50% speed) or **Thrifty** (every third batch costs nothing); wells, quarries and fields are Fast or work **Alone** (twice their own rate without people). A machine without a choice works as before.

## Orders, skills and the simpler screen (2026-12-22)
**Village orders** replace the small requests. Every opened valley village always wants one bigger lot (one or two goods), mostly things the town can make. Each unit is paid at once, above the stall price. The last unit brings friendship and the village's gift: Timberhold **acorns**, Ashforge **embers**, Greenrow **sunflowers**. Orders never run out; another one can be asked for every 3 days and keeps what was brought. After **Accept** the town makes the goods and saves them up. A Trader with a route there brings them before anything else, or the hero does (**Order** at a store, **Give** at the stall). The order row says what is in the way and has the button that fixes it: Send, Build, Set the machine, Learn, Auto limit.

**Skills** replace the hero's training. Four trees: **Make, Gather, Fight, Trade**, eight skills each in four rows. Doing the work of a tree raises its level (1 star each, 16 in all); a level opens a row. A skill costs a star, goods, and from row 3 gifts. Linked skills need the one below; the top row is one of two. A skill can be taken back for the star, not the goods. **Steel, Furniture and Herb broth** can each be reached through two trees and open new recipes. The tree with glowing links takes only its structure from games such as Cyberpunk 2077 (owner's reference); names, art and rules are our own.

**Screen.** Mini map top left (tap: Map). Beside it chips: clock, attack, needs, menu; below them the goods of the town. Everything that opens has a red X and goes away with a tap beside it; the Map also has a big Back to town at the bottom. The menu is a grid of pictures: Map, Gear, Trips, Storage, Help, Settings. Help has a page for every building and every good: what it does, the recipe in pictures, what is still missing for it; "?" on a card and "How to get it" in the storage lead there. Health shows only when hurt or fighting, a gold Resume only when paused. Bottom bar, pictures only: People, Build, Trade, Skills, Town. Cards start short, the rest is behind More.

**Walking through.** The hero already passed through all placed buildings. The crate stack, starting trees, scrap piles and village walls no longer stop him either. What stands in front of him turns see-through. Workers still walk around buildings.

## Trips and machine parts (2026-12-22)
**Trips** (People › Guards, or ≡ once there is a Guard): up to six Guards leave the valley for one of five places and bring back **machine parts nobody can make**, plus coins. The sheet shows danger, time, provisions and find, and says before sending whether it is safe, how many get hurt, or that the group is too weak. Same rule as for a nest; nobody dies. A group that is too weak brings nothing but lowers the danger of the place for good. Provisions are goods the town makes; the protected reserve is never touched. One trip at a time. While they walk to the edge of the known land they can be called back with everything they took. A place rests for 3 days after a win and then can be visited again. The next place opens with each cleared nest. Nothing expires and nothing happens while the game is closed.

**Parts:** Motor (1.5× speed), Solar roof (works like one more person, also alone), Fine gauge (every third batch makes one more). One per machine, free to fit, move or take out on the machine's card; a machine that is torn down gives it back. The part stands beside its machine.

**Land.** Each of the four nests has its own ruined place (rotten trunks, burnt tents, a wrecked car, swollen pods). Scrap piles and berry bushes are drawn heaps, trees differ a little in colour, open land has ferns and stones, regions blend into each other, and your border is posts and field stones instead of a cream bar.

## Runs, attacks, gear and guards (2026-12-22, replaces older rules where they differ)
- **A run:** you arrive with a little of everything and never enough. What you spend decides how you survive. No roles, cards, fixed path or end; Start over any time. At first everything is done by hand; after five minutes Auto jobs come on once by themselves, and stay off when switched off. Before that, people without a job gather, carry to an open building site and build it; they never run a machine. When enough is stored they stop gathering ("Enough stored") and wait in scattered places. "Start over" is on the first menu page and shows this run in numbers; nothing carries over.
- **Small groups:** one to three attackers, sometimes from two sides at once, drop by at random every couple of minutes from about minute 4 or 5. They do not grow with time, scratch rather than break, and leave after a minute. One Guard or one tower is enough. People keep working unless one is really close.
- **The big wave** comes at minute 12 and then about every 10 minutes, stronger with time and with some luck in its size. Only the wave is announced: the chip shows the side 90 seconds before. "Bring them now" starts it early for coins. It comes in up to three pushes from the same side, the boss last. A wave nobody hits for a while leaves by itself. It breaks what stands in its way. A fallen building leaves a plan at its place, and building the same one there again costs half, once. When HQ falls its goods are lost except the protected reserve, and the run goes on. HQ stays a smoking ruin until it is mended.
- **New land pushes the defence out:** when you claim land, the walls, gates and towers of that side (plans too) move to its far side with their level and damage. You only add pieces on sides that were open. If something blocks the way they stop earlier or stay.
- **Defence:** walls hold, gates let your own people through, guard towers have their own shooter (nobody of the town) and need ammo. Buildings mend by themselves after the attack.
- **Life:** on your land a person or the hero who is struck down gets up again where they fell and heals. The hero lies for a moment and wakes at HQ. Outside, people can die for good (the last two never do).
- **Hero fight:** strikes by itself in reach, with a wide slash. The machete reaches a little further than the enemies, so stepping back in time avoids every hit. He stays with one target until another is clearly nearer. Guns: shotgun (short, wide), rifle (long); both use ammo.
- **Gear:** weapon, armour and shoes have their own slots on the Gear screen. Items wear out with use and are repaired with goods.
- **A different land every run** (owner: "luck of what I found"). Which sections are forest, scrap, farmland or open changes with every new run. Always fair: a forest and a scrapyard beside HQ, farmland and one stony section at home. Five or six **special places** lie in it (two at home): some work for you while you own the land (metal vein, black soil, stone outcrop, old watchtower, crossroads, soldiers' camp, old foundations), others are opened once by walking there (bunker, wrecked truck, hidden purse, old clinic). A section's card says what its place does. You also **arrive with** a small extra. Nothing is chosen in a menu.
- **Guards** are hired, never made from people, and do not use a bed: Shooter, Tank, and from friendly villages Ranger, Breaker and Medic. They carry only a gun. The first Shooter of a run costs 8 food, 6 scrap and 2 planks, later ones metal and a tool. Order: Defend (they run to whoever attacks the town, its people or you nearby, also outside the land, and come back) or Follow me. Trips take Guards, who then cannot defend.
- **Skills** (Make, Gather, Fight, Trade) are paid with goods, or with coins for what is missing. No levels or stars. Deeper ones need goods of deeper chains.
- **Removed:** feasts, village gifts, home comforts, the Fast or Thrifty choice, the Guard job, hero training. Bread, clothes and furniture are trade goods and prices.
- **Trade** (replaces the trade pages described above): with a Trading post, tap a good to sell it or to buy it. "Keep" and "until" say how much stays or comes. Traders pick the village and walk by themselves. A new post opens the nearest village, first one that buys what the town has; each level opens one more.
- **Trade roads:** raiders settle on roads in use; one robbery, then the road is closed until they are beaten. Guards sent to a road (Map, tap the line; or the Trade page) walk it up and down. Towns further out pay more and are more dangerous. "Keep in town" is what Traders never go below, for all goods or one.
- **Skills** get 5 % dearer with every level owned.
- **Trade as a defence:** pay a wave off, hire fighters for one wave, buy ammo; friendly villages send fighters.
- **Quick strip:** weapon, armour, shoes, backpack and storage sit above the bottom bar, one tap each.

## Second run round (2026-12-23, replaces older rules where they differ)
- **Gathering by hand:** one swing takes a whole tree, bush or scrap pile while you run past. A tree holds 4, a bush and a pile 3; what the bag has no room for stays.
- **Growing:** nothing grows back in place. What is used up grows again some days later on a random empty cell of the same land; home scrap turns up through the day. Where everything is built over nothing grows. The nine starting spots beside HQ are gone.
- **Building:** a building may stand where something grows (it goes, gives nothing, and grows again elsewhere). Cells are closed only by what can be seen, and the reason names it. Automatic spots prefer empty cells and the land a machine likes.
- **The big wave** comes 10 to 15 minutes after the last one, unannounced: no clock, no side, no strength. When it is there: "Something is happening". The Map shows where. Only for the last two attackers an arrow leads the way.
- **Goods strip:** at the top beside the mini map (since 2026-12-24; it stays while a sheet is open), every good with what the town can spend under it (since 2026-12-25 the same number every price goes by; a small grey +N is in store too, but kept for building sites or as reserve) and the backpack's number on an amber mark. What lies in machines and houses is in neither number.
- **Land:** each forest, scrap or farm section owned makes people gather its good 10% faster (at most 60%). Sawmill and Kiln in woods, Smelter, Ammo bench and Gunsmith on scrap land, Farm, Herb garden, Flax field and Bakery on farmland work 25% faster. Open land is room to build.
- **Upgrades instead of copies:** machines, Camps, Depot and Warehouse have five levels. By itself a machine works like 1 / 2 / 3.5 / 5 Makers at level 2 / 3 / 4 / 5. Levels 4 and 5 wear golden pennants.
- **How things lie:** trees, piles and bushes stand alone, in a bending vein of 3 to 6, in a clump, or as one big one that holds three times as much. One swing takes the whole vein or clump, one piece after another with a rising sound; rings show beforehand what the swing will take. A vein taken whole comes back at one time, often as a vein, clump or big one again. What the bag has no room for stays.
- **Walls by side:** Build, Defend, Wall. One side of ONE square of land at a time: every open side is a line on the ground and in the small picture of the land; tap one of them. One tap on Build makes that line, with a gate if none of the squares looking that way has one yet; what cannot start yet waits as plans. One Undo takes the side back. A finished side is raised a level with the same button. An inner corner of uneven land belongs to both sides that meet there: whichever is built first closes it (2026-12-27).
- **Build menu:** lists follow the finger and roll on. After placing, the next one of the same kind is ready. The last used buildings are a row of pictures.
- **Trade by itself:** choose how many Traders, then Sell or Buy per good and Any price, Fair or Good only. Amounts are automatic (behind the cog). Prices move slowly over days; the arrows show above or below usual. A Trader who gets no such price carries the goods home.
- **Trade by quantity and price (2026-12-28, replaces the choice of Any, Fair or Good only above):** for each good, buy when below a number and the price is that good or better; sell when above a number, the same way. Five levels of price. Villages are never sold out, the price climbs instead. Buying by hand: the price of every village, or right now for more. Coins fill what a building site or a plan is missing. Traders do not sell on what was bought. All of it in [21](21_TRADE_AND_SCARCITY.md).

## Edge, towers on walls, growth, chains (2026-12-23, replaces older rules where they differ)
- **The edge of the land is for defence only.** Walls, gates and towers stand on the outermost row of cells where somebody can come in, and nothing else may stand there. Doors never open onto it. What stood elsewhere in an older save stays.
- **New land pushes that side out**, towers and gates included. Corner pieces stay with the sides that go on, so only the two new sides are left to build. The piece of an inner corner that would end up in the middle of the land goes to the nearest open place of the new edge, or comes down and gives its goods back.
- **One piece:** a gate or a tower goes on top of a wall (tap the wall and choose, or place it there), or stands alone at the edge. The wall may stand, be under way or only be planned: then the piece waits and starts by itself when the wall is done; without a wall in the end it is built alone. The wall stands until it is done. Together they have the strength of both, are raised together and move together. The tower stands on a bastion in the wall's material; when it is finished the wall widens and the tower comes down on it.
- **Attackers balance growth:** the land you own makes a wave strong, land claimed in the last six minutes most, time only a little. A claim draws a small group to that side within half a minute; with more land small groups are larger and come more often. The claim card shows a skull with how much stronger a wave gets.
- **No prizes for bosses** (owner).
- **Chains together:** Build, Make shows a frame per raw good (wood, scrap, water, stone, flax) with what it becomes on top and its buildings in that order. There is no Gather tab any more. The goods strip, the backpack and the storage follow the same order.

## Two swings, softer blows, new infected and bosses (2026-12-23, replaces older rules where they differ)
- **Gathering by hand:** the first swing cuts a tree, bush, pile or whole vein (it leans and stays so, also while you are away), the second takes it all. Walking straight through at full speed is enough for both; brushing past only cuts. The Gather skill **Sharp axe** brings it back to one swing.
- **The hero's blows** are weaker, and a swung weapon hits the one it is meant for fully, the others with 60%. Guards and towers hit as hard as before.
- **Shield bearer:** a blow from the front does a fifth. From behind, with a heavy blow (hammer, shotgun), with fire or shells it is hit fully.
- **Burster:** runs up and bursts after a warning ring; where it is struck down it glows for a moment and bursts too. That hurts everybody near by, its own friends twice as much, and sets off other Bursters.
- **Howler:** stays behind and howls. All near it walk a third faster and strike sooner for six seconds. Alone it fights like the others.
- **Rammer (boss):** rings show the way it will run, then it runs it to the end, over people and through walls that break. Afterwards it stands dazed and takes 60% more.
- **Brood mother (boss):** three Walkers crawl out of her at three quarters, half and a quarter of her health.
- Every boss below a third of its health moves and strikes faster. Four bosses take turns; the prize is the same as before.

## Product lines, lands with a character, slower people (2026-12-23, replaces older rules where they differ)
- **No swapping.** A machine has product lines and all of them run at the same time. Level 1 makes the first product, level 3 adds the next one: Sawmill planks + furniture, Kiln fuel + bricks, Smelter metal + steel, Loom cloth + clothes, Farm food + bread. A skill can open the line earlier, on machines of every level. The line needs what the first one makes: it goes straight over. On the card each line is one row; tap it to stop or start it, on every machine of that kind at once (owner, 2026-12-25). A new machine starts like the others of its kind.
- **Bakery, Brickworks and Tailor are gone**; their goods come from the Farm, the Kiln and the Loom. An older save gives back what those buildings cost and what lay in them.
- **Better ways to make the same thing** (slow burn, scrap melt, broth) replace the plain one by themselves once learned.
- **Bigger bag:** sewn on the Workshop's card with goods, one step per Workshop level. It is not a product any more.
- **One machine of a kind is meant to be enough for about four lands.** Raise it instead of building a second.
- **Lands:** woods, scrap, farm and open land look different on the ground, also when they are yours and on the small map. Each land owned makes gathering of its good 25% faster (at most twice as fast) and suits its machines (+25%). On top each land has one thing of its own: old trees or full heaps (twice the units), regrows twice as fast, now and then metal or medicine beside what you gather, fertile (machines there 30% faster), cheaper building, more storage, towers shoot further.
- **People gather far slower than the hero** (9 s a unit, he takes less than a second). Lands, tools and skills are what makes them fast.
- **Guards split up:** attacked from two sides, a guard prefers a group nobody goes for yet.

## Stick and squares (2026-12-23, replaces older rules where they differ)
- **The stick is a square at the lower left and stays there.** Only a touch that begins in it walks; everywhere else a tap is a tap on the world. The thumb may slide out of it.
- **Building:** nothing floats over the squares (the walking time is a line in the bar), an open card closes. A tap picks the square under the finger and the ground stays still; the view moves only when the outline would be off the screen. The outline never jumps by itself: only Best spot looks for a better place. Drag the outline: it goes by whole squares from where it was. Drag the ground or pinch: the view moves, the outline stays.
- A finger that trembles (up to 20 of a screen 540 wide) is a tap, not a drag.
- **No doors (2026-12-23).** People come to any side of a building. One closed in by others still works: they reach over from the nearest free ground (up to 12 m). Buildings always face the player; walls, gates and towers turn to where people come from. Two refusals remain: a building nobody could reach at all, and the last hole in a wall round the whole town ("Nobody could get out: leave a gate").

## Steady supply (2026-12-23, replaces older rules where they differ)
- **Every building that gives a raw good needs no goods and nobody there, from level 1:** Lumber Yard (wood), Scrap Yard (scrap), Farm (food), Well, Quarry, Flax field. No Farm needs water. Food: 6 a minute at level 1, 12, 24, 39, 60 at level 5. Wood and scrap (2026-12-26): 12, 24, 42, 66, 96.
- Lumber Yard on woods, Scrap Yard on scrap land and Farm on farm land run 50% faster.
- **Sawmill:** 3 wood give 2 planks, and it runs slowly by itself from level 1. Upgrades to level 2 and 3 of all buildings need about 40% fewer planks.
- Such a building leaves part of the store free, as people who gather do. Automatic jobs count what it brings, so people move from gathering to machines.
- The stick stands about halfway between the left edge and the middle.

## Bigger valley, deeper skills, late game (2026-12-23, replaces older rules where they differ)
- **64 lands** (8 x 8). Skulls say how dangerous a land is: none for the nine at home, one for the ring round it, two and three further out. The rim holds two or three times the goods, grows back faster and now and then gives metal, steel or components. About 70% of its lands hold a nest with stronger infected, sometimes a sleeping boss; strays come at the hero while he stands on rim land that is not his (never at the town).
- **Rim land costs more** and goods of deeper chains, and makes waves stronger than land near home does.
- **Slower start:** people and machines at 75%, yards that run alone at 85%. Skills win it back and more.
- **Skills:** five trees (Make, Gather, Fight, Trade, Town), 47 skills, most with up to five levels, one endless in every tree. Coins cover at most half of a price (two thirds with Coins will do).
- **Villages tire:** they pay less for what they got lately, never below 35%, and forget half of it in two days. Many different goods sell better than many of one.
- **Houses go to level 6** (8 beds) and enjoy bread, clothes, components, furniture, medicine and cloth: up to 50% faster work. Only ever a bonus.
- **Machines and yards go to level 8.**

## First page, carrying order, kinds, few strong people (2026-12-24, replaces older rules where they differ)
- **First page:** every start shows the logo over your own standing town: Continue (day, people), New town (asks first), Settings. A first start has Start and Settings. After New town the new land opens at once. No morning card on Continue.
- **Carried first:** homes that miss something, machines that stand still, building sites, filling up. The order can be changed (People, "Carried first"); one building can be marked First, Normal or Last.
- **One upgrade for a kind:** an upgrade raises every building of that kind and those built later. Each further copy is dearer. Walls and towers stay individual.
- **Few strong people:** every machine runs alone from level 1, slowly. A job has a level for everybody who does it, bought on the People page. Every further home is dearer.
- **Pages:** plates without outlines; only what is picked has an edge; gold is for what can be done now (an order one can fill, for example).

## New fights and whom they go for (2026-12-24, replaces older rules where they differ)
- **Walking in circles is no answer.** Blows end in a short jump forward. Spits, leaps, hooks and charges come down where the hero is heading. A spit leaves a puddle that burns for four seconds.
- **Three new infected:** the **Stomper** (a ring round itself), the **Leaper** (jumps onto the place you are heading for), the **Dragger** (a hook in a straight line, drags you to its feet). Each shows its place on the ground first.
- **Bosses take turns between two attacks.** The Crusher's second one hits around it but not at its feet.
- **Packs:** waves are made of small groups that help each other, not of a random mix.
- **At most three** go for the hero at once; the others wait for their turn. A boss does not wait.
- **Guards** step out of rings and puddles.
- **Whom they go for:** the town, and on the way whoever is near and can be reached. Whoever is behind a wall or keeps out of reach is let be. Whoever hits them draws them, from a house too; a nest comes out to whoever shoots it from outside and walks home again. A tower only draws those with nobody to fight. All in [18](18_ROAD_TO_THE_SECOND_CITY.md) §3.

## Squads (2026-12-24)
- **Send Guards to a land of the valley** from its card on the Map or from a nest's card: how many go, how it would end (Safe, Risky, Too strong), Send. What they do follows from what is there: look at unseen land, clear a nest, open a find.
- **They walk and fight for real,** with or without the hero. They meet 12 m before a nest, go in together, and wake no other nest on the way.
- **They come home by themselves** when it is done, when a third of their health is left, or when you call them back.
- **It costs** bread (or more plain food) and ammo. Out there a Guard can die for good.
- **Stripes:** whoever wins fights away from home gets tougher and hits harder, three times. Trips beyond the valley count too.
- One squad at a time, up to six Guards. Unseen land must lie next to land you know.

## Better people (2026-12-24)
- **The People page shows the next tier:** what the town needs for it and what it brings.
- **Work:** Settlers do 1.25x, Engineers 1.6x, Pioneers 2x of what a Survivor does. A tier is never lost.
- **Command skills** open with Settlers, **Engineer skills** with Engineers. The other five are open from the start.
- **Masters:** one Engineer or Pioneer looks after all machines of a kind (+30%) and keeps their job. Five kinds bring something of their own: Workshop (weapon marks), Ammo bench (shots go through shields), Smelter (Hard plates), Farm (squads heal on their way), Herb garden (one fallen Guard a trip is carried home).
- **Weapon marks:** each weapon you own can be raised to II, and to III by a Pioneer.
- **Pioneers can be reached now.** Before, the way was closed.

## The Warden (2026-12-24)
- **Stands in the pass** at the southern edge from the first minute, on the Map with four skulls, and never comes to the town. Nobody can own the pass.
- **Its shell** lets a fifth of the damage through and heals it. Three heavy blows (hammer, shotgun, blasts, shots that go through shields) or six rifle shots of the hero break it for 12 seconds. The bar at the top shows the plates that are left, then the time.
- **Two holes** let out Runners and Stompers until the hero, a Guard or a squad stands on them. Several squads may go to the pass; the first two take the holes.
- **Whom it fights:** it wakes at 7 m from the middle of the pass and then stays with whoever is in the pass (the hero up to 15 m from the middle, Guards up to 11 m), however long they keep their distance, and with whoever shoots it from further away. It goes no further than about 11 m itself, a charge a little more.
- **Whoever leaves** sees it walk back to its place, the others to their holes, and finds it whole again after six seconds. Once beaten it stays beaten and the gate is open. No other reward.

## The second city: Saltmarsh (2026-12-24, tested on the desktop, not on a phone)
- **Founding:** once the Warden has fallen, walking into the pass opens a card with what is needed: three Pioneers and a cart of goods. They leave the valley for good.
- **Walking over:** go through the pass and you stand in the other city. The hero keeps health, weapons, backpack, skills and coins. People, Guards, stores and buildings stay where they are.
- **Saltmarsh** has yellow land with sulphur, plus stone and fields. It has no Lumber yard, Scrap yard or Trading post, hardly any wood, no villages and no trips.
- **The city you are not in** goes by its books: every ten seconds it eats and makes what it did on average. It is never attacked. Nothing happens while the game is closed.
- **It grows without you** (2026-12-28): with the switch "the town grows by itself" on (one switch for both cities) it does one thing a day at most. It hires somebody, for food, while a bed is free and there is food for three days; else, and while it waits for that food, it raises its Houses or one kind of machine by a level, whichever is cheapest, from its own goods. It builds nothing new and leaves your own plans alone. When you come back one line says what happened, and the new people walk in.
- **The convoy** is one cart that goes back and forth by itself and **decides by itself** what it carries (2026-12-28): what one city has above its own needs and the other lacks. Needs are three days of use, what is being built, what the town saves up for, and a few of every made good a city does not make. What you keep safe stays. On the Trade page you can still fix a good by hand: tap a city and it goes there, all above the number that stays; tap it again and the good stays where it is; "By itself" gives it back to the cart.
- **Salted fish** (2026-12-28) is made only in Saltmarsh: a Salt pan brings salt by itself on any land there, a Fish house turns it into Salted fish. Homes in both cities take it in place of food and bread, **one for three**, so a big town needs fewer farms and fewer people who carry. Squads take it too. Villages do not buy it.
- **Powder** is made in the Powder mill from sulphur and fuel, in either city. It loads grenades and the Mortar tower, and pays for the Powder skills: bigger blasts, faster mills, a bigger wagon, burning ground, longer throws, breaking nests, a belt of mines, harder blasts.
- Before the city is founded, nothing in the game speaks of sulphur, powder, salt or salted fish.

## One stock, kept goods, one tap for all gear (2026-12-26, tested on the desktop, not on a phone)
This goes over everything older about stores, carts, filters and keep rules per store.
- **One stock.** HQ, Depots and Warehouses share all goods. Whatever store you open, you see and take what the town has. A store adds room, and a nearer door for the people who carry.
- **Drop points hold nothing.** What is left there, or at a Camp, is in storage at once. A Camp still adds its small room. There are no carts in the town. Goods are handed out, to the hero and to Haulers, at HQ, a Depot, a Warehouse or a Drop point (not at a Camp). A Drop point has one level.
- **Storage page** (Town, Storage; also from a store's card and the storage pop-up): all goods in one list. Tap one to choose what is **always kept**, as a number or as a share of all storage, which grows with the stores.
  - Only what is **free** counts. What is promised to building sites and the reserve comes on top: 10 there, 5 promised, keep 10 means 5 more are made.
  - Machines do not use kept goods and Traders, the market and orders carried by Traders do not take them. Below the limit people and machines bring in that good first.
  - Homes, building sites and every price the player pays (upgrades, skills, repairs) may still use them.
  - Without a limit a side product (steel, furniture) leaves half of what the town normally keeps of its goods.
- **Building sites come first.** Goods for a site are carried before anything else. When no Hauler has brought them for 15 seconds, Gatherers and Makers do. A site nobody works at gets one person before the machines do.
- **Gear page.** Small tiles, only the picked one opens. *Repair all* mends everything worn or damaged, worst first, and with too few goods as much as they allow. Guards: *Give out better guns* arms everybody with the best there is.
- **Prices** of further buildings, upgrades and skills rise much more slowly and stop rising (see 02).
- **Goods or coins.** The plain button only takes goods. With goods short a gold button "Buy for N" takes what is there and N coins for the rest.

## Strong moves, forks, steel rounds, fast or fine (2026-12-28, tested on the desktop, not on a phone; replaces older rules where they differ)
- **Strong moves.** Every 4th blow of the hero is the strong move of the weapon in hand. No button: the game does it. It costs no more ammo, powder or wear than a plain blow. Mark II makes it better, mark III changes it (texts and figures in `data/combat.json`, "move" of each weapon):
  Machete **Whirl** (all around; III: a kill brings the next at once) · Spear **Long thrust** (through a line and shields; III stuns) · War hammer **Ground slam** (stuns all around) · Shotgun **Both barrels** (throws a group back; III all around) · Rifle **Rapid fire** (3, 4, 6 shots at as many enemies) · Long rifle **Dead eye** (double, through shells and hides; II ends anyone under a quarter health, III under half) · Grenades **Cluster** (3, 4, 5 for one).
  A stun breaks off a blow. Big ones are stunned half as long, bosses never. The page of a weapon says its move and what the next mark does to it.
- **Forks.** In every branch two skills stand side by side with an "or": learning one closes the other for this run. Make: Big works or Fine works. Gather: Bigger Camps or Quick fingers. Fight: Hot blood or Volley. Trade: Good friends or Great packs. Town: Cheap land or Quick raises. Command: Bigger squads or Long look. Engineer: Shell breaker or Quick repair. Powder: Nest breaker or Mine belt. An older save that has both keeps both.
- **Fight branch.** New: **Practice** (the strong move every 3rd, then every 2nd blow), **Hot blood** (each kill makes the hero's blows harder, five kills count, gone after 8 s without one), **Volley** (Guards who have somebody within reach shoot along with the strong move). **Drill** now also gives the Guards health; Fit Guards is gone (older saves: the higher level counts, its goods come back as coins).
- **Steel rounds**, the end of the scrap chain: scrap, metal, steel, 10 rounds. An Ammo bench of level 3 makes them. The hero, Guards and Guard towers take one from storage by themselves when a shell or a thick hide would stop the shot; it goes through. Never for a shot that needs none.
- **Fast or fine.** On level 5 every kind of machine that uses goods takes one: 40 % faster (and eats as much more), or double from every 3rd batch for the same goods. It holds for all machines of the kind and can be changed at any time.
- **Gather buttons.** Wood, scrap and food each have a button at the right edge, always in sight. Struck through: the hero leaves it. For the hero only.

## People, Engineers, chores, crowds (2026-12-28)
- **Automatic jobs** go by what really holds things up: machines that wait for a raw good, for something that lies in town, or for hands. Once a minute a few people move from the job that brings least to the one that brings most. Below ten people the town reckons from what it needs, as before.
- **A number of your own:** + and − on Gatherers, Haulers or Makers (or a tap on "Auto") set that job; it then says "Yours" and the other jobs go on by themselves. A tap on "Yours" gives it back. A pin, a person's own route or a Trader no longer switches the automatic jobs off; giving a person a job by name still does.
- **Raw goods:** Gatherers go for wood, scrap and food as First, Normal or Last. The limits of the store hold.
- **What waits** stands under each job as a plain fact ("3 wait for scrap", "5 wait for goods in town", "4 free places"). No advice.
- **More Engineers at one kind of machine:** the first is the Master (+30%), each further one +10%, and the further ones go on improving it: +5% for good each time, longer and dearer each time, without an end. They take goods only when the store has them to spare.
- **By itself (all off at the start):** repair worn gear, best guns to the Guards, upgrade machines one at a time, free Engineers find a place. "Always leave of each good" (0 to 200), what is kept safe and what plans wait for are never touched. No coins are spent.
- **Crowds:** from danger level 2 a Walker or Runner of a big attack comes as two (level 5: three, level 8: four) small weak ones, at most 40 bodies in all. Together they have less health and hit less hard than the one did.

## More meaning: weapons, trips and parts, people out on the land (2026-12-28; never in the practice land 0)
Owner: "give more meaning to the items we have", then "i dont know how to use them". So whatever costs nothing or only spare goods happens by itself, each with a switch on People, "By itself", and each card says in one line what a thing does.
- **Fast clears:** the clock of a nest runs while somebody fights there, from the first wound on. In time (written on its card): double goods and the land a quarter cheaper. In twice the time: half as much again. Slower: what it always gave. Not for the Warden.
- **Weapons that gather:** a Machete helps with wood, a War hammer with scrap, a Spear with food: 20% for each mark. It need not be in the hand, but not be worn out.
- **Guns without an end:** Shotgun, Rifle and Long rifle go on past mark III with gun parts: +20% damage and wear for each mark, each dearer than the last.
- **Fuel heats** Smelters and Kilns: half as fast again for one fuel a minute and working machine. Only with fuel to spare, three cold days for the homes left alone.
- **Trips go deeper:** winning the deepest stage of a place opens the next: 4 points stronger, one part more, half the coins more, a quarter more provisions. The stages before stay open. A stage that was too strong is worn down for good, so nobody gets stuck. Marks of guns count. An Engineer along finds one more part, with a Pioneer the place is open again after one day. Both walk the real way there and back; who is hurt is off the trip. Nobody dies on it.
- **Parts join:** two equal ones make the next tier (Motor II, III ...). A Motor also fits in a tower (shoots faster) and in the wagons (Traders faster), a Fine gauge in your weapon (harder strong move). Free parts fit themselves: an empty place first, then they join, then the better one replaces a lesser one the town had put there. What the player fitted or took out stays that way.
- **Settlers live on a land:** one for each square of forest, scrap or farmland. They gather only there and bring four loads at once; when it is bare they gather like the rest. By itself at most every third Gatherer, the farthest land first.
- **Engineers raise a land:** whatever its job gives, it gives more with each level, without an end (reach of towers ends at +60%, their blows go on). Goods and time grow. The level stays when the job changes. By itself only an Engineer without a machine, and only with goods to spare; the town keeps a little more of what the next one takes (an eighth of all storage at most).
- **Pioneers go ahead:** they walk to the edge, are gone for 45 s and come back: the land is seen, 30% cheaper, and its nest has a quarter less health. Once for each land.
- **Neighbours:** two lands of a kind that touch: +10% of its good for the whole town, +100% at most.
- **Guards on trips by themselves** is a switch too, but off: who is away does not defend. It takes only trips that are safe.
- What a cleared nest becomes is chosen with the four jobs that were there (Work, Homes, Stores, Guard). No attack became harder, there is no attack button.

### What nests are worth (2026-12-28)
- **Every nest hides its own prize**, drawn from the seed and shown on the Map and on its card before the fight: a hoard of one good, coins, a machine part, a weapon of a better mark, or people who join as soon as there is a bed (above the daily number). The stronger the nest, the clearly bigger the prize. It comes on top of what its strength pays.
- **Materials:** what lived there leaves Sinew (you walk and strike faster), Thick plate (you and your Guards take less harm) or Burst gland (grenades, mortars and mines). They work by themselves in levels; Gear, "From nests", shows them.
- **Powers:** a bolt on the Map. Deadly nests, and at least the three strongest of every land, let you pick one power of three: one for the fight, one to stay alive, one for the town. It stays for the whole run and goes along to the second city. The choice waits in Gear as long as you like; "Pick a power" stands in the list behind the warning sign.
- The Warden and land 0 give none of it. Nothing about the fights became harder.
- **Bought goods are not sold on**, by the hero either: at a village's stall you sell only what is your own.

### Two forms of a weapon (2026-12-28)
- A weapon of mark III takes one of two forms: **for big ones** (skull) or **for crowds** (people). Machete: Cleaver or Reaper. Spear: Pike or Glaive. War hammer: Maul or Quake hammer. Shotgun: Slug gun or Blunderbuss. Rifle: Heavy rifle or Storm rifle. Long rifle: Giant rifle or Repeater. Grenades: Shells or Fire pots.
- Each is better at one thing and worse at the other than the plain weapon. The strong move stays that of the plain weapon.
- Paid with what nests leave (the levels those give do not fall), what is missing with coins. It can be changed any time for the same price.
- **The player swaps**, the game does not: two weapons of a kind with different forms stand side by side on the strip above the bottom bar, each with its sign.

### The right Guard for the place (2026-12-28; not in the practice land)
- Every place shows its **dangers**: one at stage 1, two from stage 2, three from stage 4. Each is handled by one kind of Guard: Crowd a Shooter, Narrow way a Tank, Shut gate a Breaker, Lookouts a Ranger, Sickness a Medic. A Guard with three stripes handles any one danger, so nothing depends on a village that is not there.
- **All handled: half as much again**, coins too. Not handled: the plain prize, nothing worse. Who wins and who gets hurt still goes by strength alone.
- **The game fills the group:** nobody hurt, as many dangers handled as that allows, no more Guards than it takes. A tap takes a Guard in or out; another stage fills it anew.
- **Each place its own thing:** Bus yard Motors, Glass farm Solar roofs, Old barracks (new) gun parts, Print works Fine gauges, Rail tunnel what monsters leave (sinew, plate, gland), Power dam steel, components and furniture. An Engineer along finds more of it.

### What attackers leave (2026-12-28; not in the practice land)
- A beaten **big attack** leaves what nests leave: Sinew, Thick plate or Burst gland, by who came. About every second one also leaves gun parts or a machine part, a better one the higher the danger.
- **A clean defence** (no building, wall, gate or tower lost): half as much again of everything, coins and what a boss leaves too. Something lost: the plain prize.
- The skull page shows what they leave and whether nothing is broken so far. Paid off, or they walked away: nothing. Small groups leave nothing. No attack is stronger or comes more often for it.

### Fine goods (2026-12-28; not in the practice land)
- From level 3 a machine that uses goods now and then makes a **fine piece**: planks, metal, tools, steel, components, cloth, clothes, bricks, furniture, bread, medicine, powder. More often with a higher level, a Master, what Engineers improved, and with the way "Fine". By count, no luck.
- It is one of the pieces made anyway: same place in the store, no extra goods. Everything uses the plain ones first.
- **Weapons:** with enough fine ones of its dearest good (three at most, a Rifle 2 tools) a weapon starts at II for the same price. The weapon page says how many. Not for armour and shoes.
- **Trade:** fine ones pay double when that good is sold, by Traders or by hand. As many as a weapon needs are kept back. Orders of villages pay as before.
- The machine's card says how often, the Trade page how many there are.

### The town grows by itself (2026-12-28; a switch on the People page, off at the start; not in the practice land)
- **It hires** when a bed is free, **makes Houses better** and **builds new Houses** beside those that stand. Which of the two comes next goes by what it gives for its price. One at a time, at the usual price, never with coins.
- **Where:** beside the Houses that stand. With no room there, or no House yet: the free place on your land farthest from HQ (owner), and the next ones beside that one. Nothing that grows is built over, the edge stays free for walls.
- **It decides:** nobody comes whom the town could not feed for a day; no level that uses goods it has none of; nothing nobody here makes is waited for; nobody new while a good part of the people has nothing to do; not during an attack; not before what the player has in line. What it is short of, the town brings in or makes.
- "Always leave of each good" and what is kept safe hold here too. "Up to so many people": 20 to 150, 60 at the start.
- One line under the switch says what it is doing or what it waits for.

## Skills: fewer, bigger (2026-12-28; replaces what stands above about skills)
- **44 skills instead of 74**, three levels each. The third one also does something new. The top one of every tree goes on after that without an end. One "or" in every tree, as before. What is picked stays picked (owner).
- **Two together:** with both learned (one level each is enough) something extra, at no price; both cards say so.
- Hot blood + Bigger blasts: every tenth kill explodes.
- Strong crew + Good life: gatherers never walk back empty.
- Fine works + Firm price: fine goods sell for three times as much.
- Drill + Old hands: guards heal everywhere, not only at home.
- Strong arm + Light feet: you run while monsters are near.
- Sharp towers + Thick walls: towers shoot faster while walls are struck.
- Well oiled + Fast builders: every finished site gives a tenth back.
- Good friends + Self-starters: finished orders also bring a machine part.
- **Buy for me:** puts the next level of a skill on a list, in the player's order; a second tap takes it off. The town saves up for the first one, buys it when the goods are there, and goes on. Never with coins, never with what is kept safe, and it leaves 20 of food, water, medicine and fuel. Other things the town buys by itself leave those goods alone. Not in the practice land.

| Tree | Level 3 of each |
|---|---|
| Make | **Well oiled**: kilns and Smelters make more from less; **Self-starters**: every Sawmill also makes furniture; **Big works**: new machines start at level 2; **Fine works**: machines of every level make fine pieces; **Careful work**: every Smelter also makes steel; **Skilled hands**: every fifth batch gives double |
| Gather | **Strong crew**: what they gather from lasts a third longer; **Big bag**: on your land your bag empties itself; **Light feet**: one swing takes it, not two; **Bigger Camps**: people at Camps carry twice as much; **Quick fingers**: everything grows back twice as fast; **Rich harvest**: people also find fuel, metal and medicine |
| Fight | **Strong arm**: every blow also hits those beside it; **Drill**: a fallen Guard gets up once every fight; **Sharp towers**: towers shoot at two at once; **Hot blood**: each kill also heals you; **Volley**: towers shoot along too; **Thick skin**: badly hurt, you take only half |
| Trade | **Big packs**: a Trader sells in two villages each trip; **Firm price**: coins pay two thirds of any skill; **Good friends**: choose one of two orders, swap daily; **Great packs**: traders walk twice as fast; **Safe roads**: robbed Traders keep their goods |
| Town | **Full shelves**: two more beds in every home; **Fast builders**: sites go on when nobody is there; **Strong backs**: haulers run when their hands are empty; **Cheap land**: new land brings 40 of its own good; **Quick raises**: upgrades cost a fifth less; **Good life**: herb Gardens make more medicine from less water |
| Command | **Quick march**: cleared nests also give metal and tools; **More squads**: cleared nests bring metal every day; **Bigger squads**: nobody in a squad dies any more; **Long look**: scouts also open what they find; **Old hands**: squads heal while they walk |
| Engineer | **Good steel**: they never break any more; **Thick walls**: whoever strikes a wall gets hurt; **Shell breaker**: your strong move goes through every shell; **Quick repair**: they mend during an attack too; **Ever sharper**: every second shot of yours is free |
| Powder | **Bigger blasts**: every blast leaves a fire behind; **Fine grain**: every batch gives one more powder; **Nest breaker**: every blast stuns whoever it hits; **Mine belt**: new mines are laid during attacks too; **Loud thunder**: every third blast goes off twice |

## Walls in one go, and the Stoneback (2026-12-29)
### Walls
- **Build jumps on.** A tap on Build in the walls bar (or on "To level N") puts the side in line, and the next open side is chosen by itself. One line says what was placed, with Undo.
- **Build all.** Under the row of sides a button builds every open side at once ("Build all 16 sides"), or raises all of them ("All to level 2"), with the whole price on it. Undo takes all of it back. What the store cannot pay yet stands in line and starts by itself.
- **By itself:** a switch on the People page, "New land gets its walls" (off until you turn it on): land you claim gets its walls and a gate, in line behind what you ordered.
### The Stoneback
- **Shots bounce off its stone**, whoever fires. **Close blows** hurt it and wear the stone down: six of a fist or a gun's butt, three of a machete, spear or hammer; a strong move takes twice as much.
- **Broken**, it stands open for 2.6 s, does nothing, and everything hits it half as hard again. The stone does not grow back. So: go in, break it, step back, let the guns have it.
- **No button, no swap by itself:** with a gun in hand you shoot the others and leave the stone ones alone; beside one you strike with the butt, without rounds.
- **Guards** shoot the others first. When only stone is left they go in and use the butt. **Towers** too aim at others first; towers, fire and blasts do a fifth of their harm to it and wear the stone down as they go.
- **Seen:** slabs of rock all over it, a grey bar with a sword over its health (orange while it stands open). One line when the first one is near.
- **Where:** attacks from danger level 4, in the place of others as strong, so attacks are not harder; also small groups, nests of the rim in new lands, raiders on roads. It leaves a Thick plate. It never has a thick hide.

## Lands, monsters and weapons belong together (2026-12-29, replaces older rules where they differ)
### Lands
- **One land is one land.** 8 x 9 tiles (72, before 64), never two squares any more. A land costs 0.7 of the plain price and counts 0.55 for attacks, so a tile costs and draws about what it did.
- **Everything a land gives counts for the whole town and adds up** with every land you own. It does not matter where you build. Each forest: wood 15 % faster, Lumber yard +25 %, Sawmill and Kiln +15 %; the same way for scrap, farms and open land. Its own thing (old trees, stone, ridge ...) works the same way. There is an end to each: machines +150 %, stores +100 %, towers reach +60 % and hit +100 %, 3 beds a house, half price for building.
- **Steps with an end.** At 2, 4, 7, 11, 16 and 22 lands bought everybody works 4 % faster, 24 % at most. The card of a land says which one it would be and what the next step brings. The price of land rises with every four lands, six times at most.
- **Stone and sulphur** that are yours serve all your land: a Quarry then fits anywhere on it.
- **What grows is slow until it is yours.** On land that is not yours everything comes back at the plain pace and holds the plain amount. The moment you claim it, it comes back twice as fast; "young trees" add half of that again for each such land, "old trees", "heaps" and "orchards" fill up at once.
- **A bonus by luck.** About four lands in ten carry one: Work (all machines 10 % faster), Homes (1 bed more in every house, houses 10 % cheaper), Stores (all hold 10 % more), Guard (all towers reach 5 % further, hit 5 % harder, cost 10 % less). It is drawn when the run begins and leans to the ground: woods and scrap mostly Work, fields mostly Homes, open land Stores, Homes or Guard, a ridge always Guard. Nobody picks it. The Map shows its small sign before the claim. Only a land with a bonus brings a building, and only such a land can be raised by an Engineer.
### Haulers in a big town
- A **Hauler** carries twice as much as others (16, before skills), walks 30 % faster with a load to fetch or bring, and serves up to six places on one walk.
- A **further product** of a machine (steel at the Smelter, furniture at the Sawmill) leaves 40 of a good for the rest of the town, or as much as the dearest building takes; no longer half of what the stores want to hold.
### Who lives where, and what is made for them
- **Woods:** Runners and Leapers. **Rocks and open land:** Stompers and Stonebacks. **Scrapyards:** Shield bearers and Draggers. **Fields:** Spitters and Bursters. Walkers, Howlers and Looters live everywhere. The Map shows the face on each nest.
- **The right weapon** does half as much again and no shield stops it; any other a third less: spear and shotgun for Runners and Leapers, hammer and spear for Stompers and Stonebacks, hammer and long rifle for Shield bearers and Draggers, machete, rifle and grenades for Spitters and Bursters. The card of a nest names them. In raiders' camps on roads the right one gains and no other loses.
- **Never in attacks on the town,** small groups or at the pass: nothing there got harder.
### Each weapon wants something else from you
- **Machete:** stay on one, every cut goes deeper, up to double. **Spear:** keep them at the tip, half as hard again; weak up close. **War hammer:** all around and knocks them down, but you hardly walk. **Shotgun:** nearly double right in front, a third at the end of its reach, and it no longer throws anybody across the yard. **Rifle:** one after the other, fast, at full speed on the run. **Long rifle:** stand still for it. **Grenades:** a blast where they stand a moment later.
- Guards and towers fight as before.
### The first weapon
- A new run asks once: machete, spear or war hammer. The card shows on which land each does well and against whom.

## Roads and walls belong together (2026-12-30)
- **Towers keep a road.** Raiders settle nowhere where a tower of yours reaches (its reach and 4 m more). The more of a road is watched, the less often they come: half of it watched, half as often. Watched along all of it, nobody comes and no Guard is needed. Towers stand on walls, so which sides you wall decides which roads are yours; everything that lets towers reach further (levels, ridges, Guard bonus, skills) watches more road.
- **A new tower drives a camp off** that it reaches: the road is free, what they took comes back, without a bounty.
- **Nothing got harder:** a road without towers is as it was.
- **A road of 14 m or less** has no place for a camp. That was so before; now it is told.
- **Guards to spare.** A Guard on a road does not stand at home. The card of a road and the Trade page (Villages) tell how many Guards the next attack takes beside walls and towers, without you, and how many are to spare. It is an estimate, rather too careful than too bold.
- **Seen:** green on the Map where towers watch a road, a tower with a share on each village of the Trade page, and in the walls bar what the towers of the picked side would add ("Road to Greenrow: towers watch 0% → 23%").
