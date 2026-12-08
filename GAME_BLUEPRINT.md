# Project Outpost — Game Blueprint: How Everything Connects

> **SUPERSEDED** by [GAME_DESIGN_DOCUMENT.md](GAME_DESIGN_DOCUMENT.md) (v2.0, complete). Kept for history and reasoning only; where they differ, the GDD wins.

**Status: FINAL PLAN v1.0, approved by the owner.** This is the authoritative design document. Where `DESIGN_DIRECTION.md` or older repo docs disagree, this document wins.

Owner directives this blueprint obeys:
- **From hands to command:** the player starts by gathering by hand (Last Stronghold-style hero) and progresses to full autonomy. The hero stays fun but is never required after the opening.
- Stress-free fun.
- The game practically plays itself.
- No offline simulation.
- **Last Stronghold-style core gameplay: you always control your own character, moving through the world with the joystick, gathering, hauling, building and fighting.** The settlement's autonomy grows *around* your hero; it never replaces them.
- Increase depth without increasing micromanagement.

---

## 1. The one-sentence game

> *Walk your own hero through a ruined world, gathering and fighting Last Stronghold-style, while a growing band of survivors turns a ruined outpost into a thriving settlement that lights the Beacon. You design the system and set the goals; each job you once did by hand gets a person who automates it; you go wherever the action is.*

## 2. Design pillars

1. **Your hero is always on the field and moves freely.** Like Last Stronghold, you play as a character you move with the joystick: stop near a node to auto-gather, haul to HQ, auto-attack enemies, help build. The camera follows your hero. Each recruit takes a chore off your hands, so over time you move from doing every job yourself to walking around a settlement that runs itself. You choose where to go and what to do; nothing requires grinding.
2. **Strategy on top, not instead.** The strategic layer (placement, priorities, chains, expansion, goals) sits on top of the hero gameplay. After the opening, hand labor is optional: the hero's time goes to whatever the player finds fun or valuable (gathering a rare node, exploring, joining a fight, helping a build).
3. **Problems, not threats.** Tension comes from bottlenecks your own setup creates, seasons and expansion choices that are interesting to solve. Doing nothing means slower growth, never collapse.
4. **Visible cause and effect.** Every number has a physical source you can see: a worker carrying planks, a queue at the smelter, a cold house in winter.
5. **No remote events.** Everything happens at a place in the world. Management (placing buildings, roles, priorities, goals) uses menus, but *participation* (exploring, trading, fighting, rescuing, helping) always means the hero physically going there or sending people who physically go.
6. **Fewer, deeper systems.** About 10 goods, 4 tiers, about 15 buildings. Each one connects to at least three others.

---

## 2b. The mirror rule: every hero activity gets an NPC role (owner rule)

Imagine the game with no NPCs: the hero does everything alone. **Every activity the hero can do has an NPC role that automates exactly that activity.** That's the whole automation model. There is no abstract autopilot.

| Hero activity | NPC role | What the NPC automates |
|---|---|---|
| Gather at a node | **Gatherer** | Harvests an assigned node or area and carries loads to the nearest storage, or to a station's input if one is assigned. |
| Carry goods around | **Transporter** | Moves goods between storage, stations and construction sites. Serves requests by priority, or follows routes the player draws ("wood: Lodge → Sawmill"). |
| Work a station or machine | **Operator** | Stands at a station (sawmill, kiln, smelter, workshop…) and runs it. **A station only produces while someone operates it.** |
| Build and repair | **Builder** | Works construction sites and repairs damage. |
| Fight | **Fighter** | Follows standing orders: clear, protect, patrol, follow (see §7b). |
| Scout (later) | **Scout** | Walks into the fog and reveals the map. |

The hero can do every one of these at any time: stand at a sawmill to operate it, carry planks to a site, help build, gather, fight. The hero is simply the best and most flexible worker; NPCs take over whatever the player assigns.

### Production emerges from your setup (the designer never decides your bottleneck)

There are no fixed production rates. Output comes only from people physically doing work:
- **Stations** have an input buffer, an output buffer and 1–3 operator spots. A production cycle is a few seconds of operator work, and only runs when inputs are present.
- **Throughput** depends entirely on the player's setup: how many gatherers feed the chain, how many operators run each station, how many transporters move goods, and **how far apart everything is**.
- So the bottleneck is whatever **your** layout and staffing make it: a sawmill idle because wood arrives too slowly, a transporter walking too far, a smelter waiting for fuel. Move a building closer, reassign two people, add a storage point, and it shifts.
- The game **reports facts only**: "Sawmill: idle 60%, waiting for wood"; "Transporters: 70% of time walking". It never picks a "correct" answer or auto-fixes.

## 2c. No time-gating (owner rule)

- **Nothing takes a fixed amount of real time.** There are no "1 hour to produce X", no build timers, no research timers, no upgrade countdowns.
- Every bit of progress (production, construction, repair, gathering) comes from **work actions performed by units**, the hero or NPCs. Each action is short (about 1–5 seconds of work per unit of output).
- To go faster, add hands or improve the layout. Fast-forward simply plays the same work at higher speed.
- The world's rhythms (seasons, caravans passing through) are not gates. They're conditions and opportunities you plan around, and they never block progress.

## 3. System map

```mermaid
flowchart LR
  POP[Population & Tiers] -->|labor| JOBS[Jobs & Roles]
  JOBS --> PROD[Production Chains]
  JOBS --> LOG[Logistics & Hauling]
  PROD -->|goods| STORE[Storage]
  LOG --- STORE
  STORE -->|needs met| POP
  STORE -->|materials| BUILD[Construction]
  BUILD --> PROD
  BUILD --> LOG
  MAP[Territory & Regions] -->|resource nodes, bonuses| PROD
  MAP -->|distance| LOG
  BLIGHT[The Blight] -->|shrinks unclaimed land| MAP
  EXP[Scouting & Expeditions] -->|clear| BLIGHT
  EXP -->|reveal, claim| MAP
  EXP -->|blueprints, survivors, salvage| KNOW[Blueprints]
  KNOW -->|unlock| PROD
  POP -->|volunteers| EXP
  SEASON[Seasons] -->|modify output & demand| PROD
  SEASON -->|heating need| POP
  TRADE[Caravans] <-->|barter| STORE
  HERO[Hero] -->|can do every job| JOBS
  QM[Quartermaster advisor] -.reports facts.-> JOBS
  GOV -.automates.-> BUILD
  STORE -->|all tiers' goods| BEACON[The Beacon]
  BEACON --> END[Run victory → Doctrines]
```

### What each system takes and gives

| System | Takes | Gives | Main tension it creates |
|---|---|---|---|
| **Population and tiers** | food, water, housing, tier goods | labor, unlocks, growth | Higher tiers won't do basic labor, so you need a mix. |
| **Jobs and roles** | workers (and the hero) | gathering, transporting, operating stations, building, fighting | Every person carrying, fighting or exploring isn't producing. |
| **Production chains** | raw goods, labor, fuel | processed goods | Shared inputs: wood goes to planks or fuel? |
| **Logistics** | transporters, storage, paths | throughput | Distance costs labor; space near resources is limited. |
| **Construction** | materials, builders | buildings | Building now means less stockpile for winter. |
| **Territory and regions** | expansion, clearing | nodes, bonuses, space | Which direction to grow; every region specializes differently. |
| **Seasons** | time | rhythm: summer surplus, winter demand | Plan ahead; stockpile vs. expand. |
| **The Blight** | time (only while you expand) | lost unclaimed land; salvage when cleared | Expand in its direction before it closes off, or clear it later. |
| **Scouting and expeditions** | volunteers, gear, supplies | map, blueprints, survivors, salvage, cleared land | Your best workers leave the economy for a while. |
| **Blueprints** | expeditions | new buildings and chains | Exploration directly drives the tech path (no research grind). |
| **Caravans** | surplus goods | rare goods, survivors | Keep slack capacity to seize windows. |
| **Quartermaster** | sim data | facts: idle stations, walking time, forecasts | Information only; the player decides. |
| **The Beacon** | goods from every tier, a cleared site | victory | The final sink that ties the whole economy together. |

---

## 4. Content (lean and mobile-readable)

### Goods (10)

| Raw | Processed |
|---|---|
| **Wood** (forest) | **Planks** (Sawmill: wood) |
| **Scrap** (ruins, scrapyard) | **Metal** (Smelter: scrap + fuel) |
| **Food** (forage → farms → fishing) | **Fuel** (Charcoal kiln: wood; later salvage oil) |
| **Water** (well, pump) | **Tools** (Workshop: planks + metal) |
| | **Medicine** (Herbalist: herbs from farmland + water) |
| | **Components** (Salvage lab: metal + Blight salvage) |

**Currency (DECIDED):** drop gold and barter goods for goods with caravans. One fewer abstract number, and trade becomes another use of surplus. The current gold code can become a "trade value" calculator.

### Tiers

| Tier | Needs | Works at | Unlocked by |
|---|---|---|---|
| **Survivors** | food, shelter | gathering, hauling, building | start |
| **Settlers** | + water, plank houses | sawmill, farms, kiln | 6 plank homes with needs met |
| **Engineers** | + tools, medicine, heating fuel | smelter, workshop, salvage lab, expedition leaders | blueprint "Workshop" + 10 Settler homes |
| **Pioneers** | + components, a gathering hall | Beacon works, advanced lab | blueprint "Radio" + 8 Engineer homes |

A house promotes when its needs are met, and demotes softly when they aren't (no deaths, only productivity loss). You always need lower tiers for raw labor, so the population pyramid is a design puzzle.

### Buildings (about 15)

HQ (immutable), Shelter → House (tiers), Woodcutter, Scavenger hut, Forager → Farm → Fishery, Well, Depot, Sawmill, Kiln, Smelter, Workshop, Herbalist, Clinic, Scout tower, Barracks, Salvage lab, Gathering hall, Purifier outpost, Beacon (4 stages).

### Emergent features with zero micromanagement

- **Desire paths become roads.** Tiles that workers walk often turn into dirt paths, then gravel (faster movement). Your layout literally wears roads into the ground. The player can pay to pave any path. This is a visible reward for good layout.
- **Specialists:** workers gain experience in their role (e.g. Woodcutter 2 → 10% faster). Moving people around has a gentle cost, so stable designs pay off.
- **Region identity:** each region has a bonus plus a unique node (e.g. Scrapyard: rich scrap + a car-wreck salvage node).

---

## 5. Strategic tensions (where the 20% thinking lives)

1. **Wood split:** planks (growth) vs. fuel (winter, metal). A woodland claim or an oil salvage site resolves it, which is a reason to expand.
2. **Population pyramid:** promote fast for better goods, or keep Survivors for raw output.
3. **Expedition timing:** sending Engineers out pauses the tool chain. Send in summer when demand is low.
4. **Expansion direction:** toward the Blight (claim before it closes, salvage later) or toward a calm region (easier growth).
5. **Space vs. distance:** houses near work (short commutes) vs. clustering industry near resources (short hauls).
6. **Hero time:** your own hands are your most flexible worker. Operate the bottleneck station, run supplies, fight, or explore?

Each tension has at least two viable answers. The run summary shows which strategy you played.

---

## 6. The first 10 minutes (minute by minute)

Goal: the player feels **"my hands built this"** in the first minutes, then the thrill of **"now they do it for me"** before minute 10. One new idea every 60–90 seconds, introduced because the game needs it.

| Time | What happens | What the player does | What it teaches |
|---|---|---|---|
| **0:00** | A truck drops **you (the hero)** at a ruined outpost at dawn, with a few crates. Follow-cam. A note on the HQ board: *"Others will come if there's shelter."* | Moves with the joystick; stops at a tree → auto-gathers into the backpack. | The Last Stronghold feel: satisfying hand gathering. |
| **0:45** | Backpack full; a glowing HQ pad. | Walks back, deposits (a juicy resource-flow animation). | The deposit loop; storage. |
| **1:30** | Enough wood: place a **Shelter**. You help build it by standing at the site (build ring speeds up). | Places, helps build. | Construction; the hero helps. |
| **2:30** | Shelter done → **the first survivor (Mara) walks in.** Quartermaster card: *"Mara can gather wood for you."* | Assigns Mara to wood (one tap). Watches her work beside you. | **The first hand-off.** |
| **3:30** | Scrap needed. You gather scrap while Mara does wood. A second survivor arrives. | Assigns them to scrap; notices you're now free. | Delegation frees you. |
| **4:30** | Wood piles up far from the forest. A **Woodcutter's lodge** with an efficiency overlay. | Places it near the trees. | Location affects efficiency. |
| **5:30** | **Pinch out → overview map unlocks** (Quartermaster: *"Step back and see the whole outpost"*); pinch in returns to the follow-cam on your hero, which stays the default. Fast-forward unlocks: *"Run until the lodge is done?"* | Zooms out, taps ×4, walks on. | The idle feel; the outpost works around you. |
| **6:30** | Food forecast: "food lasts 3 days". A Forager hut becomes available. Two more survivors walk in. | Places the forager, assigns one survivor as a gatherer there and one as a **transporter**. | Roles mirror what you did yourself. |
| **7:30** | **Day 3 summary (facts only):** "You carried 40% of everything; your people carried 60%. Gatherers spent 55% of their time walking." | Decides on their own whether to move the storage point closer or add a transporter. | Your layout makes your bottlenecks; the hand-off shown as a number. |
| **8:30** | Scout tower blueprint: fog lifts to reveal the **radio tower ruin**, a scrapyard, and the calm Blight at the edge. **Sawmill** available, the first **station**: it only runs while someone operates it. Goal ribbon **"Settlers: 6 plank homes (0/6)"**. | Places the sawmill, stands at it to operate it by hand (planks pop out), then assigns an **operator** and walks away. | Stations, operators, chains, tier goals. |
| **9:30** | A **caravan** stops on the road outside town for 3 days, barter: *10 scrap → seeds (farm blueprint)*. | Optionally walks over and trades at the wagon. | Opportunity windows; barter; things happen in the world. |
| **10:00** | **"Winter in 6 days. Expect more fuel use and less food."** The Quartermaster shows the forecast and current output, with no auto button. | Plans: more wood gatherers, or a second forager. | Seasons; planning your own setup. |

**State at 10:00:** you plus about 6 survivors, 6 buildings, 1 chain, a tier goal, an unexplored ruin, a caravan deal and a winter forecast. The player has gone from carrying everything to carrying almost nothing, and can choose to keep gathering for fun.

### Your hero for the whole game (Last Stronghold-style)
The hero is the player's permanent presence in the world, not a tutorial tool:
- **Free movement, physical participation (owner rule):** the hero can go anywhere on the revealed map at any time. **Taking part in anything means walking there.** There are no "Join" buttons and no event menus that resolve things remotely. A ruin is explored by walking into it, a caravan is traded with by walking up to it, a fight is joined by running into it, a neighbor is helped by going to their settlement. Things simply happen where they are in the world, and the hero's presence changes the outcome.
- **Follow-cam by default,** with walk-up interaction everywhere: deposit pads, building pads, caravans, ruins, survivors on the road.
- **Gather:** stop near any node to auto-gather; rare or distant nodes are worth a personal trip.
- **Fight:** auto-attack (melee and ranged, finite ammo, as in v0.20) by physically entering an opt-in fight: walking into a nest or Blight patch, running alongside a squad, arriving at a neighbor under attack. Squads still fight on their own when the hero isn't there (automatic and visible); the hero running in simply adds their strength.
- **Inspire aura:** nearby workers work a bit faster.
- **Builder:** standing at a construction site speeds it up.
- **Expedition leader:** expeditions are squads that physically walk to a destination. If the hero walks with them, the squad follows the hero's lead (moves at the hero's pace, fights alongside, searches with them); if not, they go on their own. The town runs on autopilot meanwhile.
- **Gear progression:** tool, bag, weapon and armor upgrades stay (personal power vs. settlement investment remains an opportunity cost).
- **Idle behavior:** if you put the phone down, the hero auto-gathers near HQ or rests. Fast-forward works wherever the hero is.

## 7. The first hour

| Time | Phase | Key moments | Player decisions |
|---|---|---|---|
| **10–20 min** | **First winter** | Snow falls (visual treat). Fuel demand appears and the Kiln is introduced. Food output drops. If stocks run low, people are cold and slower but fine. Settlers tier reached around 18 min, with celebration and new house models. | Planks vs. fuel split; whether to trust Auto-prepare. |
| **20–30 min** | **First expedition** | Scouts report the radio tower ruin. You walk there yourself, optionally with 2–3 volunteers who follow you. Inside: rooms to search (stand still to auto-search, like gathering), a few infected to fight with auto-attack, and loot to carry back. Or send the volunteers alone and watch them on the map. Return: **Workshop blueprint**, 2 survivors, salvage. | Go yourself or send a squad; who goes (production dip). |
| **30–40 min** | **First expansion** | Claim a second section; it's the big fork: **Woodland** (fuel and plank surplus) vs. **Scrapyard** (metal path) vs. **Farmland** (food and herbs → medicine). Distance creates the first real logistics problem; the dashboard flags "Haulers saturated". Desire paths appear. | Region choice (shapes the run); depot placement. |
| **40–50 min** | **The tools chain** | Smelter (scrap + fuel → metal) and Workshop (planks + metal → tools). Tools boost every gatherer. The Blight has crept around one unclaimed rich node: optional **first clearing**: run in with the hero and/or send a small squad (visible danger level, walk away anytime, no settlement risk in Relaxed). | Clear now or later; go yourself or send a squad; who to arm. |
| **50–60 min** | **The signal** | The repaired radio picks up a voice: *"…any outpost… Beacon protocol…"*. **The Beacon is revealed** with a Stage 1 recipe. Engineers tier is in sight. Your NPCs now cover every activity you've set up; you mostly redesign, expand and go where the action is. | Long-term goal; specialization path. |

**State at 60:00:** about 20–25 people, 2–3 sections, 3 chains (planks, fuel, metal/tools), Settlers going on Engineers, one expedition done, and the Beacon revealed. The player's role has shifted from placing buildings to setting direction.

### Rest of the run (about 4–8 hours)

- **Hours 1–3:** Engineers. Medicine chain, clinic, more expeditions, region specialization, clearing Blight for salvage → Components. Beacon Stages 1–2.
- **Hours 3–6:** Pioneers. Gathering hall, salvage lab, large-scale logistics optimization, Blight heartland expedition for the Beacon site. Stage 3.
- **Final:** Stage 4. The Beacon lights, with a night-sky cinematic. Run summary and doctrine unlock. Choose: continue endless, or found a new outpost.

### Decisions per hour (anti-micromanagement budget)

| Period | Meaningful decisions per hour | Typical kind |
|---|---|---|
| First 10 min | 8–10 | placement, first goals |
| Rest of hour 1 | about 20 | chains, region, expedition |
| Hours 2+ | 8–15 | goals, expansion, expeditions, overrides |

If playtests show more taps than this for routine upkeep, the fix is a better NPC rule or layout tool, never more taps.

---

## 7b. Fighter orders: routes and behaviors (owner request, Phase 3)

Fighters (guards and squads) take **standing orders** that they carry out on their own, automatically and visibly. The player draws them on the overview map; it's management, so a menu or map gesture is fine. The hero still takes part only by physically going there.

| Order | How you give it | What fighters do |
|---|---|---|
| **Clear area** | Draw or tap a zone (a Blight patch, nest, ruin) | Walk there, fight until the zone is clear, then return home or move to their next order. |
| **Protect area** | Tap a building, zone or caravan road | Hold position nearby and engage anything hostile within a radius. |
| **Patrol route** | Place 2–6 waypoints (loop or back-and-forth) | Walk the route continuously and engage threats they meet. Patrols keep roads and Blight edges safe. |
| **Escort** (later) | Tap workers, a caravan or an expedition | Follow and protect them. |
| **Follow hero** | Tap the hero portrait | The squad follows wherever you walk, fighting alongside you. |

Behavior settings per squad (simple, 3 options each):
- **Stance:** Cautious (retreat early) / Balanced / Bold (hold longer).
- **Engage:** Defensive (only when attacked) / Normal / Hunt (chase within the zone).
- **Retreat:** they automatically fall back home to heal at a set health threshold. Losses stay capped as in all risk rules.

Orders persist and queue (e.g. "clear the north patch, then patrol the north road"). The Quartermaster can point out facts ("the east road has no patrol"), but fighters never start fights except under a standing order the player gave. Order status shows on the map: routes as dotted lines, zones as tinted areas, squads as icons with health bars.

These orders connect to everything else:
- Patrols keep trade roads open, so caravans arrive more often.
- Protecting a worksite at the Blight edge lets workers gather rich nodes there.
- Clearing zones opens claimable land and salvage for Components.
- Fighters on duty are workers not producing, so every order has a labor cost.

## 8. Screens and UI (portrait)

1. **World view** (90% of time): the follow-cam on your hero, with the floating joystick, contextual action buttons, and tap to inspect. Pinch out for the overview map (pan, zoom, tap to inspect); pinch in to return. Top bar: 4 key goods with trend arrows, day and season, and speed controls.
2. **Goals ribbon:** current tier goal and Beacon stage.
3. **Flow dashboard (facts only):** one row per good showing produced / consumed / trend / "runs out in"; per station, % working / waiting for input / output full / no operator; per role, % working vs. walking. Tap a row to jump the camera there.
4. **People panel:** role counts (gatherer, transporter, operator, builder, fighter, scout), with assignment by tapping a building or node; transporter routes and priorities.
5. **Map:** regions, Blight front, expeditions in progress.
6. **Build drawer:** buildings grouped by tier, with an efficiency overlay while placing.

---

## 9. What happens to the current demo (v0.20)

| Current feature | Fate |
|---|---|
| Ledger, reserves, atomic transactions, save recovery | **Keep.** It's the foundation. |
| Regions with bonuses, claim adjacency | **Keep and expand.** |
| Depots, guard posts, physical hauling | **Keep;** they become part of logistics and squads. |
| Production targets, policies | **Become simple NPC rules** the player sets (e.g. a gatherer stops at a target stock; a transporter keeps X at HQ). |
| Joystick hero, personal backpack, auto-gather, hero combat | **Keep (owner decision): core gameplay for the whole game.** The personal-delivery objective stays only in the opening; later goals can be met by workers or the hero. |
| Gold, market quotas, supply contract | **Become barter caravans** (if barter is chosen). |
| Nest, raids, loss caps | Nest → the first optional Blight clearing. Raids → only on Standard/Challenge. **Keep the loss caps.** |
| Personal gear (hauler bag, ranged, armor) | **Keep for the hero;** the same item types also equip squads. |
| Ammo crafting | **Becomes expedition supplies** (simplified). |

---

## 10. Open decisions (with recommendations)

| # | Decision | Recommendation |
|---|---|---|
| 1 | Hero avatar | **DECIDED:** Last Stronghold-style hero you always control; autonomy grows around them; hand labor optional after the opening. |
| 2 | Run length | **DECIDED:** endless sandbox; the Beacon is a milestone (about 4–8 h). |
| 3 | Expedition style | **DECIDED:** Squads physically walk out and fight automatically and visibly. The hero takes part only by physically going there (squads follow the hero's lead when together). No Join buttons, no event menus, no RTS micro. |
| 4 | Complexity | **DECIDED:** Lean: about 10 goods, 4 tiers. |
| 5 | Currency | **DECIDED:** Barter (drop gold). |
| 6 | Map | **DECIDED:** constrained procedural (see §11); seeded procedural from hand-made region templates (replayable, still legible). |
| 7 | Tone | **DECIDED:** Hopeful, cozy post-apocalypse: warm lights, recovering nature, named survivors with tiny personalities. |
| 8 | Automation model | **DECIDED (replaces the Governor):** the mirror rule. Every hero activity has an NPC role; production emerges from the player's staffing and layout; the Quartermaster only reports facts. No time-gating. |
| 9 | Roads | Desire paths emerge automatically; optional paving. |
| 10 | Named survivors | Yes, light: name, role, specialist level, one trait. No needy individual micromanagement. |

## 11. World generation: what "random" means (proposal)

**Owner decisions:**
- Sandbox like Minecraft: the game never ends. The **Beacon is a milestone** (like defeating the dragon), not a finish line.
- Procedural maps, so every run is different, **but within limits**.
- Hopeful, cozy tone.
- Automation comes from NPC roles mirroring hero activities (no autopilot Governor).

### Approach: constrained procedural generation ("rules first, then dice")

A **seed** drives everything, so a map can be replayed and shared. Generation runs in layers. A validator then checks hard guarantees and rerolls the parts that fail, so the player never gets a broken or unfair map.

| Layer | What's random | Limits that keep it fair and readable |
|---|---|---|
| 1. **World traits** | 1–2 traits per run, e.g. *Riverlands* (water everywhere, scarce scrap), *Long Winters*, *Old Highway* (rich scrap, fewer trees), *Wildwood* | Each trait has a matching upside and downside. Never two harsh traits together on Relaxed. |
| 2. **Biome layout** | Where forest, scrapyard, farmland, river, hills and ruined town sit | Biome patches have minimum and maximum sizes. Natural adjacency (river next to farmland, not desert next to swamp). Smooth, readable borders. |
| 3. **Start site** | Where HQ lands | **Guaranteed:** trees, scrap and food within a short walk (the hand-gathering opening always works); water within 2 sections; flat buildable space; a Blight edge at least 3 sections away. |
| 4. **Resources** | Node placement and richness | Every one of the 10 goods is obtainable within a set distance band. Richer nodes sit farther out, to reward expansion. |
| 5. **Points of interest** | Ruins, wrecks, caravan roads, landmarks | **Story beats are guaranteed by distance band:** a radio ruin within 2–3 sections (first expedition), a workshop blueprint early, Beacon site intel later. Which ruin holds what varies. |
| 6. **The Blight** | Origin points and spread direction | Starts far from home; the spread is calm by default; at least two expansion directions are always Blight-free early. |
| 7. **People and events** | Survivor names, traits, arrival order; caravan offers and timing | Events are paced by rules (no two big events at once; quiet time after a winter). |

**Validator checks** (reroll on failure): everything reachable, no worker traps, every good obtainable, story beats present, start-site guarantees met, and an expected time to Settlers within a target window (estimated by a quick headless simulation of a simple scripted staffing plan; the Phase 1 sim makes this possible).

**What is never random:** tiers, goods, buildings, safety rules, the tutorial beats of the first 10 minutes, and the Beacon's structure (its exact recipe can vary slightly with the world traits).

**Start screen:** shows the seed, the world traits and a small preview map. *[Start] [Reroll] [Enter seed]*.

### Sandbox: what keeps it going after the Beacon (DECIDED)

**Owner decisions:**
- Runs are **noticeably different** from each other.
- The world is **large and finite** (about 7×7 regions, revealed by scouting) and **expands after the Beacon**.
- World traits are **random, with reroll**.

After the Beacon, three things keep the game going:

1. **Outer ring of new land.** The lit Beacon reveals land beyond the ridge: new biomes, Blight heartlands and new points of interest, generated from the same seed.
2. **Friendly settlements.** Neighbors appear. You can supply them, trade with them, send builders, and help them grow (cozy cooperation, no war between settlements).
3. **Building and fighting** (DECIDED: opt-in, auto-resolved):
   - **Building:** large constructions after the Beacon, such as fortifications (walls, towers, purifier networks), wonders and big infrastructure (bridges, rail carts between regions). Free-form layouts with real logistics.
   - **Fighting:** bigger, opt-in combat against the Blight. Squads fight automatically and visibly; the hero takes part by physically running into the fight:
     - **Heartland assaults:** multi-squad campaigns into Blight cores, with Blight "titans" as boss fights.
     - **Defending neighbors:** a friendly settlement under a Blight surge sends a runner and puts up a flare. Help by walking there with the hero and/or sending squads; ignore it and they hold on their own (no penalty to you).
     - **Fortress play:** fortifications you built hold the line, so the building and fighting tie together.
   - **Owner decision:** fighting is opt-in. Squads fight automatically; the hero joins by moving there, never via a Join button. Combat is always chosen, your home stays protected (Relaxed rules), and losses are capped and recoverable.

Not chosen for now (possible later): a Minecraft-style milestone list, and decorating/beautifying.


## 12. Roadmap

| Phase | Content | Status |
|---|---|---|
| **1. Foundation** | Deterministic sim core (hero, workers and enemies as sim units), follow-cam plus overview map, job system with mirror roles (gatherer, transporter, operator, builder, fighter), first station with an operator, workers build construction sites by work actions (no timers), calendar and difficulty hooks | In progress (`phase1/commander`) |
| **2. Economy and stations** | Stations with operators, production chains (lean 10 goods), transporter routes, population tiers and needs, housing, seasons, barter caravans, facts-only flow dashboard, Quartermaster advisor | Next |
| **3. World and Blight** | Constrained procedural world generation (about 7×7 regions, traits, reroll, validator), scouting, the Blight, expeditions and squads (automatic and visible; the hero participates by walking there), **fighter orders: clear area, protect area, patrol route, follow hero, with stance and engage behaviors**, hero gear for squads | |
| **4. The Beacon milestone** | Radio story beat, 4 Beacon stages, run summary, doctrines, new-outpost seeds | |
| **5. Post-Beacon sandbox** | Outer ring, friendly settlements, large building projects and fortifications, opt-in heartland assaults and titans, defending neighbors | |
| **6. Content and feel** | Region variety, events, CC0 low-poly art pass, audio, Android performance on real devices | Ongoing |

Every phase starts with a brief written from this blueprint and ends with an owner playtest on a phone.
