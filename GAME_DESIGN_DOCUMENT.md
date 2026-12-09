> **Superseded (2026-12-08)** by [`design/outpost_pack/OUTPOST_MASTER.md`](design/outpost_pack/OUTPOST_MASTER.md) and [`logs/13_R1_EXECUTION_PLAN.md`](logs/13_R1_EXECUTION_PLAN.md) where they disagree. Keep this file for history and detail only.

# Project Outpost — Game Design Document (GDD)

**Version 2.0, complete. Approved direction from the owner, 2026-12-07.**

This is the single authoritative design document. It supersedes `GAME_BLUEPRINT.md` and `DESIGN_DIRECTION.md` (kept only as history and reasoning). Where older repo docs (`logs/`, root docs on `prototype/v0.1`) disagree, this document wins for *design*; the repo's safety and engineering rules still apply unless a section here explicitly changes them.

All numbers are **starting values for tuning**, not final balance.

---

## Contents

1. Vision and owner rules
2. Core loops
3. The hero
4. People (NPCs)
5. Economy: goods, storage, stations, transport
6. Buildings
7. Progression
8. The world
9. Combat and the Blight
10. Difficulty and safety
11. Pacing: first 10 minutes → endless sandbox
12. Controls, UI and information
13. Art, audio and assets
14. Platform, saves and performance
15. Technical architecture
16. Development workflow and roadmap
17. Decision log

**Part B — Detailed systems:** 18. NPC behaviour rules · 19. Layout (distance only) · 20. Balance targets and tuning model · 21. Screen layouts · 22. Content lists

---

## 1. Vision and owner rules

### One sentence
> Walk your own hero through a cozy, recovering post-apocalyptic world, gathering, building and fighting Last Stronghold-style, while every job you once did by hand is taken over by survivors you assign, until your outpost runs itself and lights the Beacon.

### The feeling
Stress-free fun. First, "my hands built this". Then "now they do it for me". Then "look at it all running". The thinking is in how *you* design your settlement: who does what, and where everything stands.

### Owner rules (non-negotiable)

| # | Rule |
|---|---|
| R1 | **Stress-free.** The game's sole purpose is relaxing fun. Doing nothing means slower growth, never collapse. |
| R2 | **Last Stronghold-style hero.** You always control your own character with a joystick. The hero moves freely anywhere on the revealed map. |
| R3 | **Physical participation.** Taking part in anything (exploring, trading, fighting, rescuing, helping) means physically going there. No "Join" buttons, no remotely resolved events. Menus are only for management (placing, assigning, ordering). |
| R4 | **Mirror rule.** Every activity the hero can do has an NPC role that automates exactly that activity. There is no abstract autopilot. |
| R5 | **Your setup makes your bottlenecks.** Output emerges only from staffing, layout and distance. The game reports facts; it never decides or auto-fixes. |
| R6 | **No time-gating.** No timers for production, construction, research or upgrades. All progress comes from short work actions by units. |
| R7 | **No offline simulation.** The game runs only while open. Backgrounding pauses. No offline gains or losses. |
| R8 | **Endless sandbox.** The Beacon is a milestone, not an ending. |
| R9 | **No monetization,** no ads, no forced waiting, no forced combat. |
| R10 | **Keep it simple.** Lean content (about 10 goods, 4 tiers), transport on foot, minimal story. |

### Design pillars
1. **Alive and hands-on.** Satisfying hand gathering from second one; the world visibly works.
2. **Delegation is the progression.** Each new person takes a chore off your hands.
3. **Strategy is your layout and your staffing.** Fewer, deeper systems that interconnect.
4. **Everything is physical and visible.** Every number has a person carrying it somewhere.
5. **Problems, not threats.** Bottlenecks, seasons and expansion choices are puzzles, not dangers.

---

## 2. Core loops

| Loop | Time scale | Content |
|---|---|---|
| **Moment** | seconds | Walk → stop at a node → auto-gather → carry → deposit. Fight with auto-attack. Stand at a station or site to work it. |
| **Delegation** | minutes | Do a job yourself → a survivor arrives → assign them to it → you're free for the next thing. |
| **Optimization** | 5–15 min | Watch → the Quartermaster facts show idle stations or long walks → move buildings, add storage, rebalance roles → output rises. |
| **Expansion** | 15–30 min | Scout → walk to an adjacent region → plant a claim flag → new nodes, region bonus, more space → new chains. |
| **Growth** | 20–60 min | Meet needs → upgrade houses → reach the next tier → new stations and goods → new needs. |
| **Season** | about 22 min per year | Summer surplus → autumn stockpile → winter (more fuel use, less food) → spring. |
| **Milestone** | 4–8 h | Beacon stages 1–4 → the world opens up → endless sandbox. |

**The 80/20 shape:** after the opening, roughly 80% of time is watching your hero and people work, wandering, gathering for fun and exploring; 20% is design decisions (placement, staffing, expansion, orders).

---

## 3. The hero

### Controls and movement
- Floating thumbstick (portrait, one thumb). Follow-cam behind and above the hero by default.
- **Pinch out → overview map** (free pan, zoom, tap to select or assign). Pinch in, or tap the hero portrait, to snap back. Unlocks around minute 5.
- **Dash button** (bottom right, 2 s cooldown) for combat spacing (§9.3).
- Contextual action button(s) only where needed (e.g. *Place*, *Pick up loot bag*). Most interaction is automatic by standing still.
- Windows: WASD to move, wheel to zoom, mouse drag to pan in overview.

### What the hero does (mirror activities)
| Activity | How |
|---|---|
| **Gather** | Stop near a node to auto-gather into the backpack. |
| **Transport** | Carry goods in the backpack. Walk onto a warehouse, station input or construction site to auto-deposit what it accepts. |
| **Operate** | Stand at a station's operator spot to run it by hand (the hero counts as one operator). |
| **Build and repair** | Stand at a site to add work. |
| **Fight** | Auto-attack the nearest enemy in range (melee or ranged). |
| **Scout** | Walking reveals fog around the hero. |
| **Claim** | Walk to an adjacent region and place a claim flag site there (§7.4). |
| **Trade** | Walk up to a caravan wagon to open its barter list. |
| **Rescue** | Walk to a survivor camp; survivors follow you home. |

### Hero presence bonuses (small)
- **Inspire:** workers within 6 m work 10% faster.
- **Lead:** fighters on "Follow hero" fight beside you (§9.4).

### Progression: gear plus small perks
**Gear** (crafted at the Workshop; equipped at HQ):

| Slot | Tiers | Effect |
|---|---|---|
| Tool | Basic → Iron → Fine | gather speed 1.0 / 1.25 / 1.5× |
| Backpack | 20 → 30 → 45 → 60 | carrying capacity |
| Weapon | Melee (pipe → machete → axe), Ranged (pistol → rifle; finite ammo from the Ammo bench) | damage and range |
| Armor | Padding → Plates | damage taken ×0.85 / 0.7 |

**Perks:** earned automatically by doing an activity (counts of actions), 3 ranks each, each small:

| Perk | Earned by | Per rank |
|---|---|---|
| Gatherer | units gathered | +10% gather speed |
| Packmule | units delivered | +5 backpack |
| Craftsman | station cycles operated | +10% operating speed |
| Builder | work units built | +10% build work |
| Fighter | enemies defeated | +8% damage |

### Defeat (owner decision)
- At 0 HP the hero is **knocked out** and **wakes at HQ** after a brief fade (no timer to wait out).
- Backpack contents drop as a **loot bag** where the hero fell. It never despawns; walk back to collect it. Gear is kept. Nothing else is lost.
- The v0.20 emergency auto-retreat is replaced by this rule. The hero can always simply walk away from a fight.

### Idle behavior
If the player stops giving input for 20 s, the hero walks to a nearby node and auto-gathers, or rests at HQ (a setting). Fast-forward works wherever the hero is.

---

## 4. People (NPCs)

### 4.1 Roles (mirror rule)
| Role | Automates | Notes |
|---|---|---|
| **Gatherer** | harvesting a node or area | carries to the nearest storage that accepts it, or to an assigned station input |
| **Transporter** | moving goods between storages, stations and sites | serves requests by priority, or follows player routes |
| **Operator** | running a station | the station only works while staffed |
| **Builder** | construction, upgrades, repairs | serves sites by priority |
| **Fighter** | standing orders (clear, protect, patrol, follow) | equipped at the Barracks |
| **Scout** | walking into fog, revealing POIs | unlocks with the Scout tower |
| **Medic** (an operator at the Clinic) | treating injured people | uses medicine |

Anyone can do any role their tier allows (§7.1). Higher-tier people can always do lower-tier jobs.

### 4.2 Assigning people (management, so menus are fine)
- **Tap a building or node → "+ / −" workers** of the matching role. This is the main way.
- **People panel:** role counts, unassigned survivors, priorities per role category (drag to reorder).
- **Transporter routes:** in the overview, drag from a source to a destination and pick goods ("wood: Lodge → Sawmill"). Unrouted transporters serve requests automatically by priority.
- **Simple rules per assignment:** "gather until warehouse has X", "keep X at HQ". These replace v0.20's production targets and policies.
- No per-person micromanagement is required, but you can tap any person to see their card and reassign them.

### 4.3 Daily life (owner decision: day/night with light needs)
- **Day/night:** 1 day = 2 min at 1× (90 s day, 30 s night).
- At night, people go home to sleep, so fewer work. **Lamp posts** (they burn fuel) let a lit area keep working at night. The hero can act at night (darker, cozy lighting).
- **No hunger (owner decision).** People never eat individually, and nobody works slower from lack of food. Food is a **household supply** delivered to houses (§5.7).
- **Housing:** people sleep in assigned houses. Without a bed, they sleep at HQ and work 15% slower.

### 4.4 Injury, never death (owner decision)
- NPCs **never die**. A defeated fighter (or anyone hit) is **knocked out**, then gets up and limps home.
- **Healing:** rest in their bed overnight heals for free; the Clinic heals immediately (a medic does short work and uses 1 medicine).
- While injured they don't work. The cost is labor and maybe medicine, never a person.
- This replaces the v0.20 death caps. The other loss caps (building damage, exposed stock) stay as described in §10.

### 4.5 Identity
Each survivor has a name, a look (random from the character models), a role history and one trait:

| Trait | Effect |
|---|---|
| Strong | +4 carrying |
| Quick | +10% move speed |
| Handy | +10% build and operate |
| Brave | +10% fight, retreats later |
| Early bird | works into the first part of the night |
| Green thumb | +15% at farms and herb gardens |

**Specialists:** after 200 work actions in one role, a person gets +10% in that role. Moving people around has a gentle cost, so stable designs pay off.

### 4.6 Growth (owner decision: housing plus rescues)
- **Wanderers:** each day, if there's a free bed and food in storage, 1 wanderer walks in along the road (at most 1 per day).
- **Rescues:** survivor camps in ruins and the wild (2–4 people each). Walk there with the hero, or send fighters; survivors follow their rescuer home.
- **Caravans** sometimes offer a survivor in a barter.
- **Cap:** total population ≤ beds + 2 (sleeping at HQ).

---

## 5. Economy

### 5.1 Goods (10 + ammo)
| Raw (gathered) | Source |
|---|---|
| **Wood** | trees (forest, woodland) |
| **Scrap** | junk piles, wrecks, scrapyard |
| **Food** | berry bushes (Forager), farms, fish (Fishery) |
| **Water** | well, river pump |

| Processed (stations) | Recipe | Work per cycle (at 1×) |
|---|---|---|
| **Planks** | Sawmill: 2 wood → 1 planks | 3 s |
| **Fuel** | Kiln: 2 wood → 1 fuel | 3 s |
| **Metal** | Smelter: 2 scrap + 1 fuel → 1 metal | 5 s |
| **Tools** | Workshop: 1 planks + 1 metal → 1 tools | 6 s |
| **Medicine** | Herb garden (farmland only): 2 water → 1 medicine | 5 s |
| **Components** | Electronics lab: 2 metal + 1 scrap → 1 component; also found at rare salvage nodes in cleared Blight | 8 s |
| **Ammo** | Ammo bench: 2 scrap → 3 rounds | 3 s |

There's no currency: **barter** only (§5.6).

### 5.2 Storage (owner decision: warehouses plus station buffers)
Everything is physical; there is no global pool.

| Holder | Capacity (starting) | Notes |
|---|---|---|
| **HQ** | 60 mixed | heals the hero; gear changes; always exists |
| **Warehouse** L1/L2/L3 | 60 / 120 / 200 mixed | optional per-good filters ("only wood + planks") |
| **Gathering huts** (lodge, scavenger hut, forager) | 20 of their good | local drop-off near nodes |
| **Station input / output buffers** | 6–12 each | full output = the station stops (a fact shown) |
| **Construction site** | exactly its material need | |
| **Hero backpack** | 20 → 60 | |
| **NPC carry** | 8 (+4 Strong, + backpack upgrades) | |

- The UI shows **settlement totals** (the sum of all storage) for convenience. Spending always needs goods to physically reach the site or station.
- **Protected reserves** (from v0.20) stay: a small amount of each household-supply good stays reserved for house deliveries and isn't taken by stations or sites.
- **Conservation** (from v0.20) is absolute: no unit is created or destroyed except by recipes, household consumption, or bounded losses; full storage blocks deposits instead of deleting goods.

### 5.3 Stations
- Each station has an input buffer, an output buffer, **1–3 operator spots** (by level), and a recipe.
- **A cycle runs only while at least one operator is present and inputs are in the buffer.** Each operator spot works its own cycle.
- **Fact states** (shown on the station and in the dashboard): *Working · Waiting for input · Output full · No operator · Night (unlit)*.
- The hero can operate any station.

### 5.4 Transport (owner decision: on foot only)
- People carry goods on foot. There are no carts, trucks or conveyors.
- **Scaling transport** means more transporters, **backpack upgrades** (Workshop crafts NPC packs: 8 → 12 → 16 → 24, assigned per role), more storage points closer to the work, and better layout.
- **Desire paths:** tiles walked often become dirt paths (+10% speed), then worn roads (+20%). Your layout literally draws your roads. Paving a road costs planks and scrap plus builder work (+30%).
- **Requests:** stations and sites post requests (inputs wanted, outputs ready). Transporters take the highest-priority, nearest request. Player routes override this for assigned transporters.

### 5.5 Production and bottlenecks: the facts
- No fixed rates exist anywhere. Output = work actions performed, which depends on staffing, carrying, distances and night lighting.
- The **Quartermaster** (a friendly character portrait; minimal story) only reports:
  - per good: produced / consumed per day, trend, "runs out in X days"
  - per station: % Working / Waiting for input / Output full / No operator
  - per role: % working vs. walking vs. idle
  - forecasts for the season and the population's needs
- Tap any fact to jump the camera there. **There is never an auto-fix button.**

### 5.6 Barter caravans
- Caravans travel the road; each stops outside town for 3 days, then leaves.
- Walk up to the wagon to trade. Each caravan has 3–5 offers (goods ↔ goods, blueprints, a survivor, backpack upgrades).
- Offers are finite per caravan. Buying is always costlier than selling (no infinite arbitrage).
- **Patrolled roads** (fighters on patrol) bring caravans more often: every 4 days instead of 6.

### 5.7 Household supplies (no hunger; owner decision)
Each house has a small **supply buffer** per needed good, filled by transporters through normal requests (or by the hero walking in with goods). Houses use supplies once per day:

| House | People | Daily supplies |
|---|---|---|
| Shelter | 2 | 2 food |
| House L1 (Settlers) | 4 | 4 food, 2 water |
| House L2 (Engineers) | 4 | 4 food, 2 water, 1 tools, 1 medicine |
| House L3 (Pioneers) | 4 | 4 food, 2 water, 1 tools, 1 medicine, 1 component |
| **Winter heating** | — | +1 fuel per house per day |

**When supplies are missing** (no work slowdown, ever):
- the house can't be promoted
- it doesn't attract new wanderers
- its residents' **tier status is paused** (e.g. Engineers can't operate Engineer stations) until supplied again

Houses never downgrade, and nobody leaves or dies.

---|---|
| Survivor | 1 food |
| Settler | 1 food, 1 water |
| Engineer | 1 food, 1 water, 0.2 tools, 0.2 medicine |
| Pioneer | 1 food, 1 water, 0.2 tools, 0.2 medicine, 0.2 components |
| **Winter heating** | +1 fuel per house per day |

Unmet needs mean slower work and no promotion. Nobody dies, and houses never downgrade below Shelter.

---

## 6. Buildings

All buildings are placed on owned grid cells (2 m cells), need materials **delivered** and **builder work** (no timers), and can be upgraded **L1 → L2 → L3** (owner decision) the same way. Upgrades add operator spots, buffer size, capacity or range. Demolition refunds 50% into nearby storage (the v0.20 rule; it fails cleanly if there's no room).

| Building | Size | Function | L2 / L3 adds | Unlock |
|---|---|---|---|---|
| **HQ** | 3×3 | storage 60, hero healing, gear | storage 100 / 150, inspire radius | start |
| **Shelter** | 1×2 | 2 beds (Survivors) | → House | start |
| **House** | 2×2 | L1: 4 beds, Settler tier; L2: Engineer; L3: Pioneer | — | Shelter + planks |
| **Warehouse** | 2×2 | storage 60 | 120 / 200, filters | start |
| **Woodcutter lodge** | 1×2 | gatherer hub, stores 20 wood | gatherer +1 slot each level | start |
| **Scavenger hut** | 1×2 | gatherer hub, stores 20 scrap | same | start |
| **Forager hut** | 1×2 | gatherer hub, stores 20 food | same | start |
| **Well** | 1×1 | water node | more draw spots | Settlers |
| **Fishery** | 1×2 | food node (shore) | same | Settlers |
| **Farm** | 3×3 | station: 1 water → 2 food | more operator spots | blueprint (seeds) |
| **Sawmill** | 2×2 | station | spots 2 / 3 | start (in crates) |
| **Kiln** | 2×2 | station | spots | Settlers |
| **Smelter** | 2×2 | station | spots | Engineers blueprint (Workshop ruin) |
| **Workshop** | 2×2 | station: tools; crafts gear and backpacks | spots, gear tiers | blueprint (radio ruin) |
| **Ammo bench** | 1×1 | station | spots | Workshop |
| **Herb garden** | 2×2 (farmland) | station: medicine | spots | Settlers |
| **Clinic** | 2×2 | medic station: heals injured | beds | Settlers |
| **Electronics lab** | 2×2 | station: components | spots | blueprint (Engineers) |
| **Scout tower** | 1×1 | reveals radius; scouts' home | radius | start (in crates) |
| **Barracks** | 2×2 | fighter beds, gear rack, squads | squads 2 / 3 | Settlers |
| **Guard tower** | 1×1 | a fighter posted here defends a radius | range | Barracks |
| **Wall segment** | 1×1 | blocks enemies (fortification) | stone wall | Engineers |
| **Lamp post** | 1×1 | lights a radius at night; burns fuel | radius | Settlers |
| **Claim flag** | 1×1 | claims a region | — | start |
| **Purifier** | 2×2 | pushes back the Blight around it; needs an operator and fuel | radius | Engineers blueprint |
| **Gathering hall** | 3×3 | Pioneer need (social) | — | Pioneers |
| **The Beacon** | 4×4 | 4 stages (§7.5) | — | radio signal |

---

## 7. Progression

### 7.1 Tiers (house levels plus needs met)
| Tier | Reached when | Unlocks |
|---|---|---|
| **Survivors** | start | gather, transport, build, fight; Sawmill operated by anyone |
| **Settlers** | 6 people living in House L1 with food and water met | Kiln, Well, Fishery, Herb garden, Clinic, Barracks, Lamp post; Settlers can operate all basic stations |
| **Engineers** | 10 Settlers + Workshop blueprint found + House L2 with tools and medicine met | Smelter, Workshop and Electronics lab (operators must be Engineers), walls, purifier (blueprint) |
| **Pioneers** | 8 Engineers + Radio blueprint + House L3 with components met + Gathering hall | Beacon stages 3–4, post-Beacon buildings |

### 7.2 Blueprints (owner decision: tiers plus found blueprints)
Basic buildings unlock with tiers. **Special buildings come from blueprints found physically** in ruins (search rooms by standing in them), rescued camps and caravans. The world generator guarantees the key blueprints at the right distances (§8).

### 7.3 Building upgrades
L1 → L3 for every building, via materials delivered plus builder work. Upgrades are often better than building more (space is limited).

### 7.4 Territory (owner decision: walk there and plant a flag)
- The map is made of regions (about 16×16 m each). You start owning the HQ region.
- To claim an **adjacent** region: **the hero walks there** and places a **Claim flag** site. Builders bring materials and build it. Starting cost: 15 wood + 10 planks + 5 scrap, rising +50% per claim.
- **Blighted regions must be cleared first** (§9).
- Each region has a biome bonus and unique nodes (§8.2).

### 7.5 The Beacon (the milestone)
Revealed by a short radio message once the radio ruin is explored (minimal story).

| Stage | Needs (delivered + builder work) |
|---|---|
| 1 Foundation | 60 planks, 40 metal |
| 2 Tower | 40 metal, 30 tools, a cleared Blight site nearby |
| 3 Power | 30 components, 60 fuel |
| 4 Light | 40 components, 20 medicine (to staff a crew), Pioneer operators |

Lighting it plays a night-sky moment, shows a run summary (time, peak population, % Blight cleared, how much you carried vs. your people) and **opens the outer ring** (§8.5). Play continues.

### 7.6 Meta (light)
**Doctrines:** finishing a Beacon unlocks a doctrine you can pick at the start of future runs, adding options rather than power. Examples: *Packmules* (NPC backpacks +4), *Night shift* (lamps cost half fuel), *Militia* (any worker can hold a guard tower). New runs are always optional.

---

## 8. The world

### 8.1 Generation: constrained procedural (owner decision)
A **seed** generates the map in layers, and a **validator** rerolls any part that breaks the guarantees. Runs feel **noticeably different**.

| Layer | Random | Guaranteed |
|---|---|---|
| World traits | 1–2 per run, random (reroll at start) | each has an upside and a downside; never two harsh ones on Relaxed |
| Biomes | layout of forest, woodland, scrapyard, farmland, river, hills, ruined town | natural adjacency; minimum and maximum patch sizes |
| Start | HQ position | trees, scrap and food within 15 m; water within 2 regions; flat space; Blight ≥ 3 regions away |
| Resources | node placement and richness | all goods obtainable; rich nodes farther out |
| POIs | ruins, camps, wrecks, caravan road | **key blueprints by distance band:** Workshop/radio ruin within 2–3 regions; Smelter early; Electronics lab and Radio mid-distance |
| Blight | origins and spread direction | 2+ Blight-free expansion directions early |
| People | names, traits, arrival order | — |

The validator also checks reachability, no worker traps, and an estimated time to Settlers (from a quick headless simulation).

**Start screen:** the seed, the traits and a mini-map preview. *[Start] [Reroll] [Enter seed]*, plus a difficulty choice.

### 8.2 Size and regions
- **Main map:** about **7×7 regions** (112×112 m), revealed by scouting.
- **Outer ring** after the Beacon: one more ring of regions around it (9×9 total).
- Region bonuses (examples): Woodland (wood gathering +15%), Scrapyard (scrap +15%), Farmland (farms and herb gardens allowed, +15%), Riverside (fishery, pump), Hills (wind-sheltered: −25% winter heating), Ruined town (blueprints, salvage, camps).

### 8.3 World traits (examples)
*Riverlands* (water everywhere, little scrap) · *Long Winters* (winter +1 day, richer autumn harvest) · *Old Highway* (rich scrap, frequent caravans, fewer trees) · *Wildwood* (dense forest, little farmland) · *Quiet Blight* (slow spread, fewer salvage nodes) · *Scattered Camps* (more rescues, smaller start).

### 8.4 Seasons and time
- 1 day = 2 min. A year = 11 days ≈ 22 min: Spring 3 days, Summer 3, Autumn 2, Winter 3.
- **Summer:** +15% gathering. **Autumn:** farms +25%. **Winter:** food gathering −30%, building work outdoors −15%, +1 fuel per house per day. Snow visuals.
- Seasons are forecast; they're conditions, never blockers.

### 8.5 After the Beacon
- **Outer ring:** new biomes, Blight heartlands, titans, rich salvage.
- **Friendly settlements** (2–3) appear: walk there to trade, deliver goods to help them grow (they gift blueprints and survivors back), and help defend them when they put up a flare (optional, physical).
- **Big building:** walls and fortifications, purifier networks, paved road networks.

---

## 9. Combat and the Blight

### 9.1 The Blight
- A purple, glowing infection on unclaimed land. It spreads one tile at a time into **unclaimed** land only, and **only while the player is expanding** on Relaxed (it never touches owned land).
- It blocks nodes and claims, and holds nests. **Clearing** a Blighted region (defeating its nest) makes it claimable and reveals **salvage nodes** (components).
- **Purifiers** (staffed, burning fuel) push it back and keep it away permanently.

### 9.2 Enemies: all human (owner decision)
**Every character in the game is a human on one shared humanoid skeleton:** the hero, survivors, fighters, traders and every enemy. One rig and one animation set (idle, walk, run, gather, carry, operate, build, attack melee, attack ranged, throw, hit, knocked out, get up, sleep, cheer) cover everything. That keeps animation simple, consistent and cheap. Enemies are **Blight-infected people**: the same bodies with ragged outfits, a purple glow and changed timing.

| Enemy | Basis (same humanoid rig) | Behavior |
|---|---|---|
| **Shambler** | infected human, slow walk cycle | slow, basic melee |
| **Runner** | thin infected human, fast run cycle | fast, fragile; chases |
| **Brute** | infected human scaled 1.35×, heavy armor-like growths | slow, tough, heavy hits |
| **Spitter** | infected human, throw animation + Blight glob projectile | keeps distance, ranged |
| **Nest** | static procedural Blight growth (no animation) | spawns a fixed, finite number of enemies; destroy it to clear the region |
| **Titan** (post-Beacon) | infected human scaled 3×, Blight crystals | boss of a heartland |

There are no animals or non-human creatures. Variety comes from scale, outfit, glow, timing and behavior.

### 9.3 Combat model: spacing (owner decision)
The goal is smooth one-thumb combat whose skill is **spacing**: step in, swing, step out.

**Targeting and hits**
- **Auto-attack with sticky auto-targeting:** the hero attacks the nearest enemy in a forward cone and stays locked on until it's defeated or out of range. Tapping an enemy makes it the priority target (optional).
- **Attacks resolve at the impact frame:** every attack (hero, fighter or enemy) has *wind-up → impact → recovery*. At impact, the hit lands only if the target is still within reach and arc. There's no tracking after the wind-up starts beyond a small turn rate.
- **Hero melee hits are sure** if the target is in reach at impact (no manual aim).
- **Hero and fighter ranged attacks** are effectively instant (a visible tracer) with finite ammo.
- **Enemy ranged attacks** (the Spitter) are **slow visible projectiles** (about 6 m/s) that can be sidestepped.

**Movement**
- **Move while attacking:** the hero keeps moving at 70% speed during wind-up and recovery, so attacking and backing off is one motion.
- **Dash:** a dodge button. A quick 3 m dash with brief invulnerability (0.2 s) and a **2 s cooldown**, for escaping a wind-up or closing in.

**Telegraphs:** enemy wind-ups are clearly visible (a raised arm, a purple glow building up, a sound cue). Leaving their reach during the wind-up makes the attack miss.

**Starting values**
| | Reach | Wind-up | Recovery | Notes |
|---|---|---|---|---|
| Hero: pipe | 2.4 m | 0.15 s | 0.35 s | fast, short |
| Hero: machete | 2.6 m | 0.2 s | 0.4 s | balanced |
| Hero: axe | 2.8 m | 0.3 s | 0.55 s | long reach, slow, high damage |
| Hero: pistol / rifle | 5.2 / 7 m | 0.1 s | 0.6 / 0.9 s | instant, finite ammo |
| Shambler | 1.35 m | 0.65 s | 0.9 s | outranged by every hero weapon |
| Runner | 1.2 m | 0.4 s | 0.5 s | fast mover, punishes sloppy spacing |
| Brute | 2.0 m, wide arc | 1.0 s | 1.2 s | big tell; dash out |
| Spitter | 6 m (projectile) | 0.8 s | 1.0 s | sidestep the glob |

**Weapon choice is a spacing choice:** reach vs. speed vs. damage, and melee (free, skill) vs. ranged (safe, costs scrap for ammo).

**Fighters** use the same rules; their **stance** decides how carefully they space (Cautious backs out of every telegraph; Bold trades hits).

**Other rules**
- **Participation is physical:** walk into a nest area, run alongside a squad, arrive at a neighbor's flare.
- Defeat → wake at HQ, loot bag left behind (§3).

### 9.4 Fighters and standing orders (owner request)
Fighters are NPCs in the Fighter role, equipped at the Barracks with crafted weapons and armor (the same item types as the hero's).

| Order | Given by | Behavior |
|---|---|---|
| **Clear area** | drawing or tapping a zone in the overview | go there, fight until clear, then return or take the next order |
| **Protect area** | tapping a building, zone or road | hold nearby; engage hostiles within a radius |
| **Patrol route** | 2–6 waypoints (loop or back-and-forth) | walk continuously; engage threats met; patrolled roads bring more caravans |
| **Follow hero** | tapping the hero portrait | follow the hero anywhere and fight alongside |
| **Escort** (later) | tapping workers or a caravan | follow and protect them |

**Behaviors per squad:**
- **Stance:** Cautious / Balanced / Bold (retreat threshold 60% / 35% / 15% HP)
- **Engage:** Defensive / Normal / Hunt

Orders queue. Fighters never start fights except under a standing order the player gave. Knocked-out fighters limp home (§4.4).

### 9.5 Surges (difficulty-dependent)
- **Relaxed:** none.
- **Standard:** about once per year, forecast 1 day ahead, hits **frontier regions only** (never the HQ region or a region with walls all around).
- **Challenge:** more often and larger, with the same floors.

---

## 10. Difficulty and safety

| Setting | Relaxed (default) | Standard | Challenge |
|---|---|---|---|
| Blight | spreads only while you expand; never attacks | spreads slowly; surges on the frontier | faster spread; bigger surges |
| Surges | off | frontier only, forecast | frontier only, forecast, more often |
| Missing supplies | tier status paused, no slowdown | same | same |
| NPC loss | injury only | injury only | injury only |

**Hard floors on every difficulty** (they carry v0.20's safety model forward):
- The HQ region is never attacked.
- NPCs never die; the hero never loses gear.
- Surge damage per event is capped: at most 25% of one building's HP per building, at most 20% of goods in exposed frontier storage, and never protected reserves.
- Every damaged thing is repairable by builders; every injury heals with rest for free.
- No offline loss; nothing happens while closed.
- Accepted-risk (opt-in) fights are always escapable by walking away.

---

## 11. Pacing

### 11.1 First 10 minutes
| Time | Event | Player action | Teaches |
|---|---|---|---|
| 0:00 | Truck drops the hero at a ruined outpost; crates hold a Sawmill and Scout tower kit. Follow-cam. | Walks, stops at a tree, auto-gathers. | Hand gathering. |
| 0:45 | Backpack full. | Walks to HQ and deposits (resource-flow animation). | Storage. |
| 1:30 | Enough wood for a **Shelter**. | Places it, carries wood to the site, stands there to build. | Delivery + work = construction (no timer). |
| 2:30 | **Mara** walks in from the road. | Taps a tree cluster → +1 gatherer. Watches her work. | **First hand-off.** |
| 3:30 | Scrap needed. A second survivor arrives. | Assigns them to scrap; places a Scavenger hut near the junk. | Delegation; local drop-off. |
| 4:30 | Mara walks far to HQ. | Places a Woodcutter lodge by the trees. | Layout matters. |
| 5:30 | **Overview map** and **fast-forward** unlock. | Pinches out; taps ×4. | The outpost works around you. |
| 6:30 | Food forecast "lasts 3 days". Two more survivors. | Places a Forager hut, a gatherer and a **transporter**. | Roles mirror your actions. |
| 7:30 | Sawmill from the crate: the first **station**. | Places it, **stands at it** (planks pop out), then assigns an **operator** and walks away. | Stations need operators. |
| 8:30 | Quartermaster facts: "Sawmill waiting for wood 50%." | Moves the lodge or adds a gatherer. | Your setup = your bottleneck. |
| 9:00 | Scout tower built: reveals a radio ruin, a scrapyard, a far purple haze. | Walks a little way to look. | Exploration. |
| 9:30 | A caravan stops on the road. | Walks over; barters scrap for seeds. | Barter; things happen in places. |
| 10:00 | First night falls; lamps glow; people go home. Goal ribbon: **"Settlers: 6 people in houses (2/6)"**. | Watches the night (or fast-forwards). | Day/night, tier goal. |

### 11.2 First hour
| Time | Phase | Highlights |
|---|---|---|
| 10–16 min | **Settling** | Houses, well, more wanderers; the sawmill chain grows; first desire paths appear. |
| 16–22 min | **First winter** | Snow, Kiln for fuel, heating; the wood split between planks and fuel becomes the first real puzzle. Settlers reached around 20 min. |
| 22–35 min | **The radio ruin** | Walk there (optionally with Follow-hero fighters); search rooms; fight a few shamblers; find the **Workshop blueprint**; rescue a camp of 3. |
| 35–45 min | **First claim** | Walk to an adjacent region and plant a flag; choose Woodland, Scrapyard or Farmland. A distant warehouse, transporter routes. |
| 45–60 min | **Tools and the signal** | Smelter + Workshop chain; first gear and backpack upgrades; the repaired radio plays a brief message: **the Beacon is revealed**. |

**At 60 min:** 15–25 people, 2–3 regions, 3 chains, Settlers moving to Engineers, the hero's role shifted from doing everything to wandering, exploring and choosing.

### 11.3 Hours 1–8 (to the Beacon)
- **1–3 h:** Engineers, medicine, clinic, barracks, the first Blight clearings with squads and patrols, salvage → components. Beacon stages 1–2.
- **3–6 h:** Pioneers, Electronics lab, gathering hall, large logistics redesigns, purifiers. Stage 3.
- **6–8 h:** Stage 4. The Beacon lights, the outer ring opens, and play continues.

### 11.4 Endless sandbox
Outer ring exploration, titans, friendly settlements, fortifications, purifier networks, optimizing a large settlement. New runs with new seeds and doctrines.

### 11.5 Decision budget
- First 10 minutes: 8–10 meaningful decisions.
- Rest of hour 1: about 20.
- Later: 8–15 per hour.

Routine upkeep must not need taps. If it does, the fix is a better NPC rule.

---

## 12. Controls, UI and information

**Portrait, one-thumb, 540×960 design viewport, touch targets ≥ 48 px.**

1. **World view (default):** follow-cam, floating joystick, contextual button, hero HP and backpack, and a top bar with 4 key totals (trend arrows), day and season, and speed (1×/2×/4×/8×/16×).
2. **Overview map:** pinch out. Pan, zoom, tap buildings and people, assign workers, draw transporter routes and fighter orders, place buildings.
3. **Build drawer:** buildings by tier, with an efficiency overlay while placing (distance to inputs and storage).
4. **People panel:** role counts, unassigned survivors, priorities, injured list.
5. **Quartermaster facts:** goods, stations, roles, forecasts. Tap → jump to it.
6. **Hero panel (at HQ):** gear, backpack, perks.
7. **Goals ribbon:** next tier, Beacon stage.

Pausing is always allowed and free. The Map/overview never resolves events remotely.

---

## 13. Art, audio and assets

### 13.1 Art direction (style guide)
- **Tone (owner decision):** hopeful, cozy post-apocalypse. Warm lamplight, nature reclaiming ruins, soft dusk, snow in winter. **Purple Blight glow is the only "danger color".**
- **Style:** low-poly, flat or soft-shaded, chunky readable silhouettes, slightly stylized proportions (heads about 1/5.5 of body height, readable from an elevated camera on a phone).
- **Palette:** muted olive greens, warm wood browns, rust oranges, concrete greys, cream; accents of lamp yellow (good, life) and Blight purple (danger). One shared palette texture (a 256×256 color atlas) for nearly all models, so they're cheap to render and consistent.
- **Readability rules:** every building has a unique silhouette and roof color by category (production = rust roof, storage = blue-grey, housing = warm red, military = olive, Blight = purple). Every role has a visible tool or prop (axe, sack, hammer, apron, rifle). Goods carried are visible on backs (log bundle, scrap sack, crate).

### 13.2 Who makes the assets (owner request: Claude designs assets)
**Yes, Claude designs and generates the assets,** as code-driven, reproducible models rather than hand sculpting:

| Asset group | How it's made | Source of truth |
|---|---|---|
| **Buildings** (about 25 types × 3 levels), props, nodes, construction-site stages, roads and paths | Claude writes **Blender Python scripts** (headless) that build low-poly meshes from parameters, apply the palette atlas, and export **glTF**. Claude renders preview images to check, and iterates. | `tools/assets/*.py` → `assets/models/*.glb` |
| **Blight**, nests, purifier effects, Beacon light, desire-path decals | Godot procedural meshes, shaders and particles (extending the existing in-house `field_art.gd` style) | `scripts/view/` |
| **Humans** (one shared rig) | **Base:** a CC0 rigged humanoid with a CC0 animation set (e.g. KayKit Character Animations, CC0). **Claude designs** the outfits, hair, accessories, role props, Blight-infected variants and a body-scale system as modular attachments, generated by script. | `tools/assets/characters/` |
| **Nature** (trees, rocks, bushes, snow variants) | Claude-generated by script, or Kenney/Quaternius CC0 packs re-tinted to the palette | either |
| **UI icons** (goods, roles, buildings, facts) | Claude-made **SVG** in one icon style | `assets/ui/icons/*.svg` |
| **Audio** | the existing generated audio pipeline, extended (gather, deposit, build, station loops, seasonal ambience) | `scripts/ui/slice_sound.gd` |

**Why humans use a CC0 rig and animations as the base:** convincing skeletal animation is the one thing code can't generate reliably well. Everything else (shapes, outfits, buildings, props, effects, icons) Claude can design and iterate on directly. With all characters human, one animation set covers the whole game.

**Rules:**
- Every third-party file is license-checked and recorded in `logs/04_ASSETS_PROVENANCE.md` before import.
- Generated assets keep their generator script in the repo, so any asset can be regenerated or restyled by changing parameters.
- Each asset batch gets a contact-sheet render reviewed by the owner before it's wired in.
- Budget: buildings ≤ 1,500 triangles, characters ≤ 2,000, props ≤ 300; one material using the palette atlas where possible.

### 13.3 Asset list (first pass)
- **Characters:** 1 base body (male and female proportions); outfits for hero (3 gear tiers), survivor (6 casual variants), role props (axe, sack, hammer, apron, lantern, rifle, pipe), fighter armor (2 tiers), trader, infected (4 types + titan).
- **Buildings:** everything in §6, each at L1/L2/L3, plus construction-site stages (ghost → frame → finished) and winter snow variants (shader).
- **Nodes:** trees (3), dead trees, berry bushes, junk piles (3), wrecks (2 cars, 1 truck), rock, well, fish spot, salvage node.
- **World:** ruin pieces (walls, floors, roofs, radio tower), roads, fences, lamp posts, crates, barrels, campfire, caravan wagon, claim flag.
- **Effects:** gather sparks, deposit flow, build dust, station work loops, lamp glow, snow, Blight spread, purifier pulse, Beacon beam.
- **UI:** 11 goods icons, 7 role icons, about 25 building icons, fact-state icons, season and day icons.

### 13.4 Audio
Soft acoustic and ambient music that changes by season; satisfying gather and deposit sounds; station work loops; gentle combat sounds. The Quartermaster speaks in text only.

## 14. Platform, saves and performance

- **Android first** (portrait); Windows secondary.
- **Engine:** Godot 4.x (currently 4.4.1, GL Compatibility). Planned review between Phase 1 and Phase 2: upgrade to the newest stable 4.x and test the Mobile renderer on a real phone.
- **Saves:** local, versioned, checksummed, with backup and temp recovery (v0.20 system); autosave every in-game day and on backgrounding; restore paused. **No offline simulation.**
- **Performance budget:** 60 NPCs + 40 buildings + 20 enemies at 16× fast-forward on a mid-range phone, 30 FPS render cap with the sim on a per-frame step budget; MultiMesh/batching for nature and repeated props.

---

## 15. Technical architecture

- **Deterministic sim core** (`scripts/sim/`, Phase 1): plain data on a fixed tick. The hero, NPCs and enemies are all sim units. One `apply(command)` entry point. Views (3D, UI) only display and send commands.
- **Data-driven content:** goods, recipes, buildings, levels, roles, traits, enemies, tiers and world traits live in JSON under `data/`, validated at load.
- **Order model:** a unit's behavior comes from its current order and stance. Orders reference a zone, waypoints, a station, a site or a target unit, and can queue. Jobs (gather, transport, operate, build, guard) are orders.
- **Storage model:** per-holder inventories (HQ, warehouses, huts, station buffers, sites, backpacks), with a derived totals view; conservation is tested.
- **World generator:** seed → layers → validator; deterministic and testable headless.
- **Tests:** headless CI covering determinism, conservation, save/load, generator guarantees, emergent throughput and hero-feel regressions.

---

## 16. Development workflow and roadmap

### 16.1 Who does what
| Role | Who | Responsibility |
|---|---|---|
| Owner | you | vision, decisions, phone playtests, approving merges |
| Design partner | Claude (Opus) | GDD, phase briefs, reviews, decision log, asset design specs and contact-sheet reviews |
| Implementer | Claude (Sonnet), one session per phase | code, tests, CI, `logs/` updates, milestone reports |
| Asset designer | **separate person or session, chosen by the owner** | builds the assets following §13 and **`ASSET_BRIEF.md`** (full spec and prompt) |

### 16.2 Branches
- `main`: the plan (this GDD and phase briefs).
- `prototype/v0.1`: the game.
- `phaseN/<name>`: work branches cut from `prototype/v0.1`, merged into it after owner approval.

### 16.3 Per-phase cycle
1. **Brief:** the design partner writes `PHASE_N_BRIEF.md` from this GDD (scope, milestones, acceptance tests, out of scope).
2. **Build:** the implementer works milestone by milestone, keeps CI green, and reports after each milestone.
3. **Review:** the design partner reviews the code, tests and evidence and checks them against the GDD.
4. **Playtest:** the owner plays a build on a phone for 15–30 minutes and notes what's fun and what isn't.
5. **Adjust:** the GDD and balance are updated, then merge into `prototype/v0.1`.
6. **Log:** decisions go in §17 and `logs/CHANGELOG.md`.

### 16.3b Pending asset task (owner: to be done by someone else)
**Asset style sample:** the Sawmill at L1/L2/L3 and one survivor in 2 outfits plus 1 infected variant, made with the §13 pipeline (scripted Blender → glTF, palette atlas), with a contact-sheet render. Its purpose is to lock the art style before Phase 2's art pass. The owner reviews and approves it; the asset designer then proceeds with the §13.3 asset list.

### 16.4 Roadmap
| Phase | Scope | Exit criteria |
|---|---|---|
| **1. Foundation** (in progress) | sim core; hero as a sim unit; follow-cam + overview; job/order model with mirror roles; first station (ammo bench) with operators; worker construction with work units; **per-holder storage**; calendar and difficulty hooks | all v0.20 hero feel intact; CI green; delegation tests pass |
| **2. Economy (mechanics only)** | data-driven goods, recipes and buildings; barter replaces gold; all stations and chains; warehouses, huts and buffers; houses, household supplies, tiers and wanderers; day/night and sleep; lamps; seasons and heating; building levels L1–L3; transporter routes and storage rules; desire paths and paving; NPC backpacks; walk-up barter caravans; Quartermaster facts; reference-player bot | the first hour of §11.2 (minus exploration) playable with placeholder visuals; the bot hits the Settlers target |
| **3. World** | procedural generator + validator; 7×7 regions; infected human variants and nest art; traits; claim flags; scouting; POIs, ruins, blueprints, rescues; the Blight; the enemy roster; hero combat and defeat rules; fighters, Barracks and standing orders; injury and clinic; hero gear and perks | a full run to Engineers on random seeds |
| **4. Beacon** | radio beat; 4 Beacon stages; Pioneers; Electronics lab; purifiers; run summary; doctrines; start screen | a full run to the Beacon |
| **5. Sandbox** | outer ring; titans; friendly settlements; walls and fortifications; surges on Standard and Challenge | endless play stays interesting for 2+ hours after the Beacon |
| **Art track (parallel, separate asset designer)** | style sample, then the §13.3 asset list, wired in only after mechanics are stable | owner approves contact sheets |
| **6. Release polish** | audio, UI polish, accessibility, real-device performance, Android signing and store prep (owner decision) | release candidate |

---

## 17. Decision log (owner decisions, 2026-12-07)

| Topic | Decision |
|---|---|
| Engine | Keep Godot (upgrade review after Phase 1) |
| Purpose | Stress-free fun; plays itself once set up |
| Hero | Last Stronghold-style, always player-controlled, moves freely |
| Participation | Physical; no Join buttons or remote events |
| Automation | Mirror rule: every hero activity has an NPC role |
| Bottlenecks | Emerge from staffing and layout; facts only |
| Time | No time-gating; no offline simulation |
| Pressure | Needs, seasons, calm Blight, opportunities; Relaxed default |
| Ending | Endless sandbox; Beacon milestone |
| Map | Constrained procedural, 7×7 + outer ring, noticeably different runs, random traits with reroll |
| Economy | Lean: about 10 goods, 4 tiers, barter (no gold) |
| Storage | Warehouses plus limited station buffers (physical, per holder) |
| Transport | On foot only; backpack upgrades |
| Hero growth | Gear + small perks |
| Hero defeat | Wake at HQ; loot bag left where you fell |
| Daily life | Day/night and sleeping; **no hunger** (food is a household supply; missing supplies only pause tier status and growth) |
| NPC loss | Injured, never die |
| Population | Housing draws wanderers + physical rescues |
| Claiming | Hero walks there and plants a flag; builders build it |
| Unlocks | Tiers + found blueprints |
| Buildings | Upgrade levels L1–L3 |
| Expeditions and fighting | Opt-in; squads fight automatically and visibly; hero joins physically |
| Combat | Spacing model: sticky auto-target; hits resolve at impact (reach check); telegraphed enemy wind-ups miss if you step out; move while attacking; slow dodgeable enemy projectiles; instant hero ranged with finite ammo; dash button (2 s cooldown) |
| Fighter orders | Clear, protect, patrol, follow (+ escort later); stance and engage behaviors |
| Post-Beacon | Outer ring, friendly settlements, building and fighting |
| Story | Minimal |
| Enemies | All human: Blight-infected people on the shared humanoid rig (shambler, runner, brute, spitter, titan) + static nests |
| Characters | All characters human, one shared rig and animation set |
| Assets | Claude designs and generates them: scripted Blender models (glTF), procedural effects, SVG icons; CC0 humanoid rig and animations as the base for characters |
| Tone | Hopeful, cozy post-apocalypse |
| Priorities | **Mechanics before decorations:** phases build mechanics with placeholder visuals; art and cozy extras come later on a separate track |
| Layout | Distance only; no neighbourhood bonuses (lamp light radius kept as a lighting rule, removable) |
| Idle NPCs | Strictly stay in role and wait; the Generalist role is the flexible option |
| Pace (Relaxed) | Settlers ≈ 20 min, Engineers ≈ 1.5 h, Pioneers ≈ 4 h, Beacon ≈ 6 h |

---

# Part B — Detailed systems

## 18. NPC behaviour rules

These rules define exactly what each person does. They run inside the deterministic sim; ties are always broken by unit id.

### 18.1 Decision order (checked whenever a person finishes an action)
1. **Knocked out** → limp home (or to the Clinic if it has medicine and a free bed).
2. **Night, and the workplace is unlit** → walk home and sleep. People with *Early bird* keep working for the first third of the night.
3. **Carrying goods that don't belong to the current job** → deliver them to the nearest holder that accepts them first. Cargo is never dropped or lost.
4. **Do the role's job** (§18.2).
5. **Nothing to do** → **stay at the workplace and wait (owner decision: strictly in role).** It shows as *Idle* in the facts. Idle people never wander off to other jobs. The **Generalist** role exists for people the player wants to be flexible.

### 18.2 Role behaviour
| Role | Loop | Notes |
|---|---|---|
| **Gatherer** | Walk to the nearest free node spot in the assigned area → gather until the carry is full or the node is empty → deliver → repeat. | **Drop-off order:** a construction site or station input that requests this good (within 1.5× the distance to the hut) → the assigned hut → the nearest storage that accepts it. Optional rule: "stop when storage has X". |
| **Transporter** | Take the best open request → walk to the source → pick up → deliver → repeat. | **Requests:** house supply buffer below 50%; station input below 50%; station output at 50% or more; site missing materials; hut at 75% or more; storage rules ("keep X at HQ"). **Score** = priority weight ÷ (walk to source + walk source → destination). One good per trip, as much as fits. Quantities in transit are reserved, so two transporters never fetch the same units. **Routed** transporters only serve their routes, in a loop. |
| **Operator** | Walk to the assigned station spot → run cycles while inputs are present → wait at the spot when they're not. | Never fetches inputs (strictly in role); the waiting time shows as *Waiting for input*. |
| **Builder** | Take the highest-priority site that has enough delivered materials for the next work step → work → repeat. | Up to 3 builders per site. Never carries materials (that's transporters' or gatherers' work, or the hero's). Repairs count as sites. |
| **Generalist** | Each time, do the highest-priority available job among gather / transport / build. | The flexible early-game role. It never operates stations or fights. |
| **Fighter** | Follow the current order queue (§9.4). | With no order: protect the HQ area. |
| **Scout** | Walk to the nearest unrevealed tile in or next to owned regions → reveal → repeat; return home at night. | Avoids Blight unless escorted. |
| **Medic** | Operate the Clinic: treat an injured person (short work + 1 medicine). | |

### 18.3 Priorities and reservations
- **Player priorities:** a drag-ordered list of job categories (housing, food, construction, production, storage rules), plus a per-building priority (low / normal / high = weight 0.5 / 1 / 2).
- **Reservations:**
  - one gatherer per node spot
  - request quantities in transit
  - one person per operator spot
  - up to 3 builders per site
  - one bed per person
- **Movement:** grid A* pathfinding; desire paths and roads lower path cost; people pass through each other (no traffic jams), so layout matters through distance, not congestion.

### 18.4 What the facts track
Each person's time in: *Working · Walking loaded · Walking empty · Waiting · Idle · Sleeping · Injured*. Each station's time in: *Working · Waiting for input · Output full · No operator · Night*.

---

## 19. Layout: distance only (owner decision)

There are **no neighbourhood bonuses or penalties** between buildings. Layout matters through:
1. **Walking distance:** between nodes, huts, storage, stations, sites and homes. This is the main lever.
2. **Path speed:** desire paths (+10%), worn roads (+20%), paved roads (+30%) form where people walk.
3. **Storage placement:** huts and warehouses near work cut walking.
4. **Buffers:** station buffer sizes (by level) decide how far transporters can fall behind before a station waits.
5. **Space:** each region has 8×8 build cells, and buildings take 1–16 cells, so space near rich nodes is precious.
6. **Night lighting:** lamp posts keep a lit radius working at night. This is a lighting rule rather than a building-to-building bonus; the owner can remove it if it feels too fiddly.
7. **Regions:** biome bonuses apply per region, not per neighbour.

**Placement aid:** while placing, an overlay shows the walking distance (in seconds) to the nearest input source, output destination and storage, so the player can judge a spot without math.

---

## 20. Balance targets and tuning model

### 20.1 Milestone targets (Relaxed, typical player, owner decision)
| Milestone | Target play time | Population | Notes |
|---|---|---|---|
| First hand-off (first survivor) | 2–3 min | 2 | |
| First station operated | 7–8 min | 5 | |
| **Settlers** | **≈ 20 min** | 10–12 | first winter around 16–22 min |
| First claim | 35–45 min | 14–18 | |
| **Engineers** | **≈ 1.5 h** | 25–30 | |
| **Pioneers** | **≈ 4 h** | 45–55 | |
| **Beacon lit** | **≈ 6 h** | 55–65 | |

"Typical player" means a mix of 1× and fast-forward. These are measured two ways: by a scripted **reference-player bot** in the headless sim (a reasonable but non-optimal staffing plan), and by human playtests. A skilled optimizer should be about 30% faster. A player who barely touches the setup should still reach the Beacon in about 10 h.

### 20.2 Hand-off curve (how much the hero carries)
| Time | Share of goods moved by the hero |
|---|---|
| 0–2 min | 100% |
| 10 min | about 40% |
| 1 h | about 15% |
| 3 h+ | under 5% (optional, for fun) |

### 20.3 Throughput model (used for tuning)
A gatherer's output per working minute:

```
units/min = 60 × C / (2·d/v + C·g + h)
  C = carry (8), d = distance to drop-off (m), v = speed (3.5 m/s),
  g = gather time per unit (2 s), h = drop-off handling (1 s)
```

Example: d = 15 m gives 60×8 / (8.6 + 16 + 1) ≈ 19 units/min, about 28 per in-game workday (90 s). At d = 40 m it falls to about 14 units/min. That's why distance matters.

**Target ratios** (values in §5 are calibrated to hit these, at moderate distances):
| Relationship | Target |
|---|---|
| Food gatherers : people (Survivor tier) | 1 : 8 |
| Wood gatherers per sawmill operator | 2 |
| Transporters per 6 producers (medium layout) | 1–2 |
| Fuel per winter (10 houses) | ≈ 30, from 1 kiln operator over the autumn |
| Builders per active site | 1–3; a shelter ≈ 20 work units (one builder ≈ 30 s) |

### 20.4 Tuning rules
- Tune with the bot first, then confirm with humans.
- Never tune by adding timers (R6) or by making every option equal.
- Keep a recorded baseline per release: time to each milestone, plus idle and walking shares per role.

---

## 21. Screen layouts (portrait 540×960)

```
MAIN VIEW (default)                     OVERVIEW MAP (pinch out)
┌──────────────────────────────┐        ┌──────────────────────────────┐
│ 🪵42↑ ⚙18→ 🍎30↓ 💧12↑ ☀D6 Sum│        │ ⟵ Hero    Build  People  QM  │
│ ▶1× ⏩            [≡ menu]    │        │                              │
│ Goal: Settlers 2/6 ━━━━──    │        │   [regions, buildings,       │
│                              │        │    people dots, routes,      │
│         (3D follow-cam       │        │    fighter orders, Blight]   │
│           on the hero)       │        │                              │
│                              │        │  tap = select / assign       │
│                              │        │  drag = route or order       │
│ ♥▮▮▮▮▮▯  🎒 14/20            │        │                              │
│                       [Act]  │        │ [Selected: Sawmill L1      ] │
│    (floating joystick)       │        │ [Working 62% · +1 operator ] │
└──────────────────────────────┘        └──────────────────────────────┘

BUILDING CARD (tap a building)          PEOPLE PANEL
┌──────────────────────────────┐        ┌──────────────────────────────┐
│ Sawmill · L1      [Upgrade]  │        │ People 14   Unassigned 1     │
│ Recipe: 2 wood → 1 planks    │        │ Gatherer    5  [−][+]        │
│ In  ▮▮▮▯▯▯ 3/6  Out ▮▯▯▯ 1/6 │        │ Transporter 2  [−][+]        │
│ Operators: Mara ●  ○  (+)    │        │ Operator    3  [−][+]        │
│ Last day: Working 62%        │        │ Builder     2  [−][+]        │
│   Waiting for input 30%      │        │ Fighter     1  [−][+]        │
│   Output full 8%             │        │ Generalist  1  [−][+]        │
│ Priority: low [normal] high  │        │ Priorities: Food ≡ Build ≡ … │
│ [Move] [Demolish]            │        │ Injured: 0                   │
└──────────────────────────────┘        └──────────────────────────────┘

QUARTERMASTER FACTS                     CARAVAN (walk up to the wagon)
┌──────────────────────────────┐        ┌──────────────────────────────┐
│ Goods    made/used  trend    │        │ Rust Road Traders · 2 days   │
│ Wood     +48/-40   ↑         │        │ 10 scrap  → seeds blueprint  │
│ Food     +22/-26   ↓ 4 days  │        │ 8 planks  → 1 survivor       │
│ Stations                     │        │ 6 food    → backpack +4      │
│ Sawmill  wait input 30%  ▸   │        │ 12 wood   → 4 metal          │
│ Kiln     no operator     ▸   │        │                              │
│ Roles   working/walking/idle │        │ [Trade] uses goods in your   │
│ Gatherer   48% / 47% / 5%  ▸ │        │  backpack + HQ               │
│ Winter in 3 days: fuel 12/30 │        │                              │
└──────────────────────────────┘        └──────────────────────────────┘
```

Rows marked ▸ jump the camera to the thing. There are no auto-fix buttons anywhere.

Other screens: Hero panel (at HQ: gear slots, backpack, perk ranks); Build drawer (buildings by tier, costs, distance overlay while placing); Start screen (seed, traits, mini-map, difficulty, *[Start] [Reroll] [Enter seed]*).

---

## 22. Content lists

### 22.1 Ruins (explored physically: walk in, search rooms by standing, fight, carry loot)
| Ruin | Where (distance band) | Guaranteed find | Also |
|---|---|---|---|
| **Radio tower** | 2–3 regions | Workshop blueprint; radio (the Beacon reveal once repaired) | scrap, 1 camp nearby |
| **Garage** | 2–4 | Smelter blueprint | metal, tools |
| **Farmstead** | 1–3 (farmland) | Farm blueprint (seeds) | food, 2–3 survivors |
| **Clinic ruin** | 3–4 | Clinic upgrade L2 | medicine |
| **Electronics store** | 4–5 | Electronics lab blueprint | components |
| **Water works** | 3–5 (river) | Purifier blueprint | water pump |
| **Bunker** | 5–6 | Radio blueprint (Pioneers) | rare gear |
| **Power station** | 5–6 | Beacon stage 3 intel | components, a nest guard |

### 22.2 Rescue camps
| Camp | People | Condition |
|---|---|---|
| Roadside tent | 2 | none; walk there |
| Ruin holdouts | 3 | clear the few infected nearby |
| Stranded workers | 2–3 Settlers | bring 6 food when you arrive |
| Blight-surrounded camp | 4 | clear the surrounding Blight patch |

### 22.3 Caravans
| Caravan | Typical offers |
|---|---|
| **Rust Road Traders** | scrap ↔ wood, metal, blueprints (farm, lamp) |
| **Green Hands** | food, seeds, herbs, a survivor with *Green thumb* |
| **Tinkers** | backpack upgrades, tools, ammo, components (rare) |
| **Wanderers** | survivors (for food and housing goods), stories |

Each caravan brings 3–5 finite offers. Buying always costs more than selling.

### 22.4 World traits (1–2 per run)
| Trait | Upside | Downside |
|---|---|---|
| Riverlands | water everywhere, fisheries | little scrap |
| Long Winters | richer autumn harvest | winter +1 day |
| Old Highway | rich scrap, caravans every 4 days | fewer trees |
| Wildwood | dense forest | little farmland |
| Quiet Blight | slow spread | fewer salvage nodes |
| Scattered Camps | more rescues | smaller starting crate |
| Fertile Valley | farms +20% | Blight starts 1 region closer |
| Old Town | many ruins and blueprints | less open building space |
| Windy Hills | heating −25% in hills | gathering −10% in winter |
| Sunny Summers | summer +1 day | spring −1 day |

### 22.5 Doctrines (unlocked by lighting the Beacon; pick 1–3 per new run)
| Doctrine | Effect |
|---|---|
| Packmules | NPC backpacks +4 |
| Night Shift | lamps burn half the fuel |
| Militia | any worker can hold a guard tower |
| Stocked Pantries | houses use 25% less food |
| Quick Hands | builders +15% |
| Scavenger's Eye | ruins have 1 extra loot room |
| Road Builders | desire paths form twice as fast |
| Big Family | +1 wanderer every 3 days if beds are free |
| Steady Hands | operators +10% |
| Pathfinder | the hero reveals a 50% larger radius |

### 22.6 Blueprint sources (summary)
| Blueprint | Source |
|---|---|
| Farm | Farmstead ruin, or Green Hands caravan |
| Workshop | Radio tower |
| Smelter | Garage |
| Electronics lab | Electronics store |
| Purifier | Water works |
| Radio (Pioneers) | Bunker |
| Lamp post | start (Settlers), or Rust Road caravan earlier |
