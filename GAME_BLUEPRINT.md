# Project Outpost — Game Blueprint: How Everything Connects

Status: a design proposal for the owner to review. It builds on `DESIGN_DIRECTION.md`. Items marked **[DECISION]** need the owner's call; each has a recommendation.

Owner directives this blueprint obeys:
- **From hands to command:** the player starts by gathering by hand (Last Stronghold-style hero) and progresses to full autonomy. The hero stays fun but is never required after the opening.
- Stress-free fun.
- The game practically plays itself.
- No offline simulation.
- The player is a commander, not a worker.
- Increase depth without increasing micromanagement.

---

## 1. The one-sentence game

> *Arrive alone with your own two hands, then lead a growing band of survivors from a ruined outpost to a thriving settlement that lights the Beacon. You design the system and set the goals; your people and your Governor do the work, and you watch it come alive.*

## 2. Design pillars

1. **From hands to command.** You start as the only worker: gathering by hand feels great (stop near a node, auto-gather, haul back). Each recruit takes a job off your hands, until you're steering a settlement that runs itself. You can always grab the hero and gather for fun; you never have to.
2. **Every later decision is a design decision.** Once the opening is done, the player places, prioritizes, chooses direction and sets goals; labor is optional.
3. **Problems, not threats.** Tension comes from bottlenecks, seasons and expansion choices that are interesting to solve. Doing nothing means slower growth, never collapse.
4. **Visible cause and effect.** Every number has a physical source you can see: a worker carrying planks, a queue at the smelter, a cold house in winter.
5. **Fewer, deeper systems.** About 10 goods, 4 tiers, about 15 buildings. Each one connects to at least three others.

---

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
  GOV[Governor] -.automates.-> JOBS
  GOV -.automates.-> BUILD
  STORE -->|all tiers' goods| BEACON[The Beacon]
  BEACON --> END[Run victory → Doctrines]
```

### What each system takes and gives

| System | Takes | Gives | Main tension it creates |
|---|---|---|---|
| **Population and tiers** | food, water, housing, tier goods | labor, unlocks, growth | Higher tiers won't do basic labor, so you need a mix. |
| **Jobs and roles** | workers | gathering, hauling, building, guarding | Every worker hauling or on an expedition isn't producing. |
| **Production chains** | raw goods, labor, fuel | processed goods | Shared inputs: wood goes to planks or fuel? |
| **Logistics** | haulers, depots, paths | throughput | Distance costs labor; space near resources is limited. |
| **Construction** | materials, builders | buildings | Building now means less stockpile for winter. |
| **Territory and regions** | expansion, clearing | nodes, bonuses, space | Which direction to grow; every region specializes differently. |
| **Seasons** | time | rhythm: summer surplus, winter demand | Plan ahead; stockpile vs. expand. |
| **The Blight** | time (only while you expand) | lost unclaimed land; salvage when cleared | Expand in its direction before it closes off, or clear it later. |
| **Scouting and expeditions** | volunteers, gear, supplies | map, blueprints, survivors, salvage, cleared land | Your best workers leave the economy for a while. |
| **Blueprints** | expeditions | new buildings and chains | Exploration directly drives the tech path (no research grind). |
| **Caravans** | surplus goods | rare goods, survivors | Keep slack capacity to seize windows. |
| **Governor** | player goals | automated routine decisions | Auto is good; a planning player is better. |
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
6. **Governor vs. manual:** trust the autopilot, or override to chase a faster Beacon.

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
| **5:30** | **Pinch out → commander view unlocks** (Quartermaster: *"Step back and see the whole outpost"*). Fast-forward unlocks: *"Run until the lodge is done?"* | Zooms out, taps ×4. | The idle feel; your role is changing. |
| **6:30** | **Focus card choice:** *Food security / Building materials / Scavenging* (Governor priorities). Food forecast: "lasts 3 days" → Forager suggested *[Build it] / [Let me place it]*. | Picks a focus; accepts or places. | Goals steer the Governor. |
| **7:30** | **Day 3 summary:** "+3 survivors, 4 buildings. Bottleneck: hauling. You carried 40% of everything; they carried 60%." One-tap fix: *assign a hauler.* | Taps fix. | Dashboard and bottlenecks; the hand-off shown as a number. |
| **8:30** | Scout tower blueprint: fog lifts to reveal the **radio tower ruin**, a scrapyard, and the calm Blight at the edge. **Sawmill** available; goal ribbon **"Settlers: 6 plank homes (0/6)"**. | Places the scout tower and sawmill. | Exploration; chains; tier goals. |
| **9:30** | A **caravan** on the road (3-day timer), barter: *10 scrap → seeds (farm blueprint)*. | Optional trade. | Opportunity windows; barter. |
| **10:00** | **"Winter in 6 days."** Quartermaster: *"Want me to prepare for winter?" [Auto-prepare] [I'll plan it].* | Chooses. | Seasons; delegation. |

**State at 10:00:** you plus about 6 survivors, 6 buildings, 1 chain, a tier goal, an unexplored ruin, a caravan deal and a winter forecast. The player has gone from carrying everything to carrying almost nothing, and can choose to keep gathering for fun.

### The hero after the opening (always optional)
- **Inspire aura:** nearby workers work a bit faster, so walking around the busy part of town is rewarding, not required.
- **Builder:** helping at a site speeds construction.
- **Expedition leader:** the hero can lead an expedition (better event-card options), leaving the town on autopilot.
- **Gather for fun:** hand gathering stays as satisfying as at minute one.
- **Idle behavior:** if you put the phone down, the hero auto-gathers near HQ or rests.

## 7. The first hour

| Time | Phase | Key moments | Player decisions |
|---|---|---|---|
| **10–20 min** | **First winter** | Snow falls (visual treat). Fuel demand appears and the Kiln is introduced. Food output drops. If stocks run low, people are cold and slower but fine. Settlers tier reached around 18 min, with celebration and new house models. | Planks vs. fuel split; whether to trust Auto-prepare. |
| **20–30 min** | **First expedition** | Scouts report the radio tower ruin. Form a team (3 volunteers, pick supplies); the team walks out and is visible on the map. Ruin event (a choice card): *search carefully (slow, safe) / search fast (more loot, minor injury chance)*. Return: **Workshop blueprint**, 2 survivors, salvage. | Who goes (production dip), risk appetite (safe default). |
| **30–40 min** | **First expansion** | Claim a second section; it's the big fork: **Woodland** (fuel and plank surplus) vs. **Scrapyard** (metal path) vs. **Farmland** (food and herbs → medicine). Distance creates the first real logistics problem; the dashboard flags "Haulers saturated". Desire paths appear. | Region choice (shapes the run); depot placement. |
| **40–50 min** | **The tools chain** | Smelter (scrap + fuel → metal) and Workshop (planks + metal → tools). Tools boost every gatherer. The Blight has crept around one unclaimed rich node: optional **first clearing** (small squad, pre-shown odds, retreat anytime, no settlement risk in Relaxed). | Clear now or later; who to arm. |
| **50–60 min** | **The signal** | The repaired radio picks up a voice: *"…any outpost… Beacon protocol…"*. **The Beacon is revealed** with a Stage 1 recipe. Engineers tier is in sight. The Governor now runs most routine work; the player mostly sets goals. | Long-term goal; specialization path. |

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

If playtests show more taps than this for routine upkeep, the Governor should absorb that work.

---

## 8. Screens and UI (portrait)

1. **World view** (90% of time): pan, zoom, tap to inspect. Top bar: 4 key goods with trend arrows, day and season, and speed controls.
2. **Goals ribbon:** current tier goal, Beacon stage, active Governor focus.
3. **Flow dashboard:** one row per good showing produced / consumed / trend / "runs out in"; the top 3 bottlenecks, each with a one-tap fix.
4. **Governor panel:** each category (housing, production, logistics, roles, trade, winter) set to Manual / Suggest / Auto.
5. **Map:** regions, Blight front, expeditions in progress.
6. **Build drawer:** buildings grouped by tier, with an efficiency overlay while placing.

---

## 9. What happens to the current demo (v0.20)

| Current feature | Fate |
|---|---|
| Ledger, reserves, atomic transactions, save recovery | **Keep.** It's the foundation. |
| Regions with bonuses, claim adjacency | **Keep and expand.** |
| Depots, guard posts, physical hauling | **Keep;** they become part of logistics and squads. |
| Production targets, policies | **Fold into the Governor.** |
| Joystick hero, personal backpack, auto-gather | **Keep (owner decision).** It's the opening's core feel, and it becomes the optional hero later. The personal-delivery objective stays only in the opening. |
| Gold, market quotas, supply contract | **Become barter caravans** (if barter is chosen). |
| Nest, raids, loss caps | Nest → the first optional Blight clearing. Raids → only on Standard/Challenge. **Keep the loss caps.** |
| Personal gear (hauler bag, ranged, armor) | **Becomes squad equipment** for expeditions. |
| Ammo crafting | **Becomes expedition supplies** (simplified). |

---

## 10. Open decisions (with recommendations)

| # | Decision | Recommendation |
|---|---|---|
| 1 | Hero avatar | **DECIDED:** keep; hands-on start → autonomy; hero optional after the opening. |
| 2 | Run length | **DECIDED:** endless sandbox; the Beacon is a milestone (about 4–8 h). |
| 3 | Expedition style | **DECIDED:** Auto-resolved but visible: pick team, gear and stance; watch the squad on the map; choice cards at events. No RTS micro. |
| 4 | Complexity | **DECIDED:** Lean: about 10 goods, 4 tiers. |
| 5 | Currency | **DECIDED:** Barter (drop gold). |
| 6 | Map | **DECIDED:** constrained procedural (see §11); seeded procedural from hand-made region templates (replayable, still legible). |
| 7 | Tone | **DECIDED:** Hopeful, cozy post-apocalypse: warm lights, recovering nature, named survivors with tiny personalities. |
| 8 | Governor default | **DECIDED:** Auto for routine (housing, roles, hauling, winter prep); Suggest for big moves (expansion, expeditions). |
| 9 | Roads | Desire paths emerge automatically; optional paving. |
| 10 | Named survivors | Yes, light: name, role, specialist level, one trait. No needy individual micromanagement. |

## 11. World generation: what "random" means (proposal)

**Owner decisions:**
- Sandbox like Minecraft: the game never ends. The **Beacon is a milestone** (like defeating the dragon), not a finish line.
- Procedural maps, so every run is different, **but within limits**.
- Hopeful, cozy tone.
- The Governor runs routine work automatically and suggests big moves.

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

**Validator checks** (reroll on failure): everything reachable, no worker traps, every good obtainable, story beats present, start-site guarantees met, and an expected time to Settlers within a target window (estimated by a quick headless simulation of a simple Governor; the Phase 1 sim makes this possible).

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
   - **Fighting:** bigger, opt-in combat against the Blight, still auto-resolved but visible:
     - **Heartland assaults:** multi-squad campaigns into Blight cores, with Blight "titans" as boss fights.
     - **Defending neighbors:** friendly settlements can ask for help against a surge; you accept or decline.
     - **Fortress play:** fortifications you built hold the line, so the building and fighting tie together.
   - **Owner decision:** fighting is opt-in and auto-resolved. Combat is always chosen, your home stays protected (Relaxed rules), and losses are capped and recoverable.

Not chosen for now (possible later): a Minecraft-style milestone list, and decorating/beautifying.

