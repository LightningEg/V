# Project Outpost — Game Blueprint: How Everything Connects

Status: a design proposal for the owner to review. It builds on `DESIGN_DIRECTION.md`. Items marked **[DECISION]** need the owner's call; each has a recommendation.

Owner directives this blueprint obeys:
- Stress-free fun.
- The game practically plays itself.
- No offline simulation.
- The player is a commander, not a worker.
- Increase depth without increasing micromanagement.

---

## 1. The one-sentence game

> *Lead a small band of survivors from a ruined outpost to a thriving settlement that lights the Beacon. You design the system and set the goals; your people and your Governor do the work, and you watch it come alive.*

## 2. Design pillars

1. **Alive at second one.** Workers act on their own from the first frame. The player never has to "start" the economy.
2. **Every decision is a design decision.** The player places, prioritizes, chooses direction and sets goals. They never perform labor.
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

**[DECISION] Currency.** *Recommendation:* drop gold and barter goods for goods with caravans. One fewer abstract number, and trade becomes another use of surplus. The current gold code can become a "trade value" calculator.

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

Goal: the player feels **"I'm in charge, and it's alive"** within 30 seconds, learns about one new idea every 60–90 seconds (each introduced because the game needs it, not via a menu tutorial), and ends with a goal pulling them forward.

| Time | What happens | What the player does | What it teaches |
|---|---|---|---|
| **0:00** | The camera descends on a ruined outpost at dawn. A truck drops **4 survivors** and a few crates. They immediately start gathering wood and scrap and carrying it to the HQ pile. | Watches. Pans and zooms (hint pulse). | It's alive; you don't do the work. |
| **0:30** | **The Quartermaster** (the Governor's voice, a friendly character card) says: *"We need a roof before night. Where should the shelter go?"* | Drags a **Shelter** onto a highlighted green zone. | Placement; construction sites. |
| **1:00** | Workers carry wood to the site, a builder hammers, and a progress ring fills. | Taps a worker: sees "Mara — Builder — carrying 4 wood". | Visible logistics; info card. |
| **2:00** | Shelter done. Two more survivors walk in from the road: *"Heard there was shelter here."* | Nothing required. | Housing = growth. |
| **2:30** | Wood is piling up near HQ, far from the forest. The Quartermaster suggests a **Woodcutter's lodge**, and a heat overlay shows efficiency (greener = closer to trees). | Places the lodge near the forest. | Location affects efficiency. |
| **3:30** | First **focus choice**, three cards: *Food security / Building materials / Scavenging.* It sets Governor priorities and can be changed any time. | Picks one. | Goals steer the Governor. |
| **4:30** | Food dips (forecast arrow shows "food lasts 3 days"). The Quartermaster proposes a **Forager**: *[Build it] / [Let me place it]*. | Accepts, or places manually. | Forecasts; Suggest vs. Auto. |
| **5:30** | **Fast-forward** unlocks: *"Run until the forager is done?"* Time flies, workers zip around. | Taps ×4 / "run until". | Idle feel; time is yours. |
| **6:30** | **Day 3 summary card:** "+3 survivors, 2 buildings. Bottleneck: hauling — 2 workers carry everything." One-tap fix: *assign a hauler.* | Taps fix, or ignores it. | Dashboard and bottlenecks. |
| **7:30** | A **scout tower** blueprint is in the crates. Building it reveals the fog: an old **radio tower ruin** to the east, a scrapyard to the south, and a faint purple haze at the map edge (*"the Blight; it only creeps into land nobody claims"*). | Places the scout tower. | Exploration; the Blight is calm. |
| **8:30** | **Sawmill** is now available. Planks needed for the first real homes. A goal ribbon appears: **"Settlers: 6 plank homes with food and water (0/6)"**. | Places a sawmill (the first production chain: wood → planks). | Chains; tier goals. |
| **9:30** | A **caravan** appears on the road with a 3-day timer: *"10 scrap → seeds (farm blueprint)."* | Optional trade. | Opportunity windows. |
| **10:00** | A season banner: **"Winter in 6 days. Expect +fuel demand, −food."** Quartermaster: *"Want me to prepare for winter?" [Auto-prepare] [I'll plan it].* | Chooses. | Seasons; delegation. |

**State at 10:00:** about 9 survivors, 6 buildings, 1 chain, a visible tier goal, an unexplored ruin, a caravan deal and a winter forecast. That gives three open threads pulling the player forward, all positive and none threatening.

---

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
| Joystick hero, personal backpack, personal-delivery objective | **Remove from the default flow** (see decision below). |
| Gold, market quotas, supply contract | **Become barter caravans** (if barter is chosen). |
| Nest, raids, loss caps | Nest → the first optional Blight clearing. Raids → only on Standard/Challenge. **Keep the loss caps.** |
| Personal gear (hauler bag, ranged, armor) | **Becomes squad equipment** for expeditions. |
| Ammo crafting | **Becomes expedition supplies** (simplified). |

---

## 10. Open decisions (with recommendations)

| # | Decision | Recommendation |
|---|---|---|
| 1 | Hero avatar | Remove from the default flow; delete later if it's never used. |
| 2 | Run length | 4–8 h to the Beacon, then endless. |
| 3 | Expedition style | Auto-resolved but visible: pick team, gear and stance; watch the squad on the map; choice cards at events. No RTS micro. |
| 4 | Complexity | Lean: about 10 goods, 4 tiers. |
| 5 | Currency | Barter (drop gold). |
| 6 | Map | Seeded procedural from hand-made region templates (replayable, still legible). |
| 7 | Tone | Hopeful, cozy post-apocalypse: warm lights, recovering nature, named survivors with tiny personalities. |
| 8 | Governor default | Auto for routine (housing, roles, hauling, winter prep); Suggest for big moves (expansion, expeditions). |
| 9 | Roads | Desire paths emerge automatically; optional paving. |
| 10 | Named survivors | Yes, light: name, role, specialist level, one trait. No needy individual micromanagement. |
