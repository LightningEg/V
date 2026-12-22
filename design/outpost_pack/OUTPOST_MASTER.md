# Project Outpost — MASTER FILE

**Everything in one place (2026-12-08).** Owner: El Feki. Repo: LightningEg/V (Godot 4.4.1, Android portrait).

| Part | What it is | Use it for |
|---|---|---|
| **A** | The current design (authoritative) | Building the game. Where Parts B–D disagree with Part A, **Part A wins**. |
| **B** | The findings that led here: the game audit, the valley deep dive, the economy model | Why each decision was made; evidence |
| **C** | Status of every earlier work order (WO-06…27, PD-00…23) | Knowing what is done, what moved into the build plan, and what was dropped |
| **D** | Code and pack state | Where the code is today |

**Files in this pack:** economy model `economy/Outpost_economy_model.xlsx` · UI mockups `mockups/index.html` (screenshots in `mockups/png/`) · earlier reports in `reports/` · code patches in `patches/` · art in `art/`. See `README.md`.

---

# PART A · CURRENT DESIGN

> **Run-based game (owner, 2026-12-22, save schema 36).** This replaces every older line here that says nobody dies, no enemy enters your land, danger is only by choice, or that feasts, village gifts, home comforts, training levels or Guard jobs exist. Rules: logs/01 "Runs, attacks, gear and guards"; quotes: logs/05.



*Compiled 2026-12-08 from the Valley Blueprint, the gameplay and UI design, the master plan and the art/animation/UI spec, plus a final review pass. **This single file replaces `logs/12`, `15`, `16` and `17` and the PD work-order cards.** Where older repo docs (GDD, briefs) disagree with this file, this file wins.*

### 0 · How to use this file
1. Read sections 1–3 once: what the game is and why.
2. Build in the order of **section 7 (build plan)**: Section 0 → 8, steps 0a, 0b, … in order. One step = one commit.
3. For each step, look up its details in section 4 (systems), 6 (UI) and 8 (art/animation/effects).
4. Every step: write its acceptance check as a test first, make the smallest change, run the full gate plus visual smoke, and append `logs/CHANGELOG.md` with what ran and what is unverified.
5. Items in section 10 are proposals. Build them only after the owner approves (those marked **(owner)**), or when their section is reached (P1).
6. Stop and ask the owner for anything listed in section 11.

---

### 0.1 · Review round of 2026-12-08 (read this first)

All findings from this round, in one place. The sections below are already updated; this list says what changed and where.

**Tools made this round**
- **Economy model:** `economy/Outpost_economy_model.xlsx`. Every chain, people needed per town size, winter fuel, trade income, pacing. Yellow cells are inputs. Its **Changes** tab lists each tuned number with its data key.
- **UI mockups:** `mockups/index.html` (open in any browser) and `mockups/png/`. World view + HUD, People, Build + placement, Trade, Route builder + stop card, Village stall, Goal card, Valley map. Shared HUD and bottom bar parts.

**Economy findings → step 0f**
- Stations were 8–10× faster than houses needed: an Engineers town used only ~9% of its people. Fixed: station cycles ×8, gathering 6 s per unit. Now ~46% of people on gathering, making and hauling (55% in winter), with Traders, Guards and builders on top.
- One Gatherer filled HQ storage in ~1 day; now 4–5 days.
- Trade income was far above anything else; with real route distances it's capped by what the town makes. Check route distances on the real map (open item 3).
- House supplies: the game data (L1 = 4 food + 2 water) is kept; 4.3 updated.
- Arbitrage at fair prices loses money; only overstock-vs-empty pairs pay. The limit works.
- Pacing: Settlers ~6 min of growth, Engineers ~10 (growth only; building and supplies set the real pace). No population cap any more (see below).

**New decisions**
- **Trade routes drawn on the map** (Anno style), in R1: tap stops, a stop card with load/unload slots, multi-stop from Trading post L2 (3d, 4.9, 6.5, U6).
- **No decorations, festivals or celebrations** (owner): ambition rewards are coins or friendship; scenic finds become lookouts that reveal nearby land. *Exception (owner, 2026-12-22): the Feast table, a production goal that changes work speed.*
- **Sandbox placement, no fishery** (owner): any building on any owned land; the fishery is removed.
- **Hub flow rule** (4.6): every building uses its nearest hub; each hub keeps 2 days of what its neighbourhood uses; extra drifts to HQ; short hubs get topped up; nothing to set.
- **First 10 minutes and a cleaner UI** (3.1, 6.14, 2m): no tutorial walls; the goal row teaches one step at a time; bottom-bar buttons and HUD items appear only when first needed; 10 clean-UI rules.
- **Town map view** (6.11, 2l): pinch out to see land, hubs and their reach, far-from-storage land, routes and the squad.
- **Claiming land is the core decision** (4.8, 3i): section cards show what you gain, cost grows with size, far land wants a warehouse hub.
- **Moving buildings** in R1 (2k). Run modifiers and signpost travel declined.
- **Guards and the squad** (4.10a, owner request 2026-12-08): the Fighter job becomes **Guards**, each with a role (**Fighter, Tank, Medic, Carrier**) and an order (**Home, Follow me, Patrol, Escort**). Supersedes the earlier "road patrols removed" cut.
- **Clearing a nest is a preparation decision** (4.10, 6c): strength words for the nest and your group, Guards and medicine steppers, a predicted result; failed or retreated tries keep their damage. Fights still play themselves.
- **Release scope** (section 12): R1 "The Valley", R2 "Living Valley", R3 "Pioneers".
- **Weapons and route art** added (A48–A57, N28–N36, V16–V19). Scavenged, low-poly; no blood; weapons on the back unless fighting.

**Simplification pass** (rule: a change must add a decision, not a rule; when in doubt, remove)

| Part | Removed or merged | What's left |
|---|---|---|
| People | **Auto job** | 5 jobs; unassigned people gather where stock is lowest; "Balance for me" stays. Pins become a hidden extra |
| Gathering | **3 hut kinds** | One **Camp**: gathers whatever is in its reach |
| Production | **Station priority** | Stock limit is the only station knob |
| Storage | **Worn-path speed bonus** | Worn paths are looks only; paving is the only speed tool |
| Layout | **Three numbers on the placement tag** | One number, "Round trip 23 s ●"; tap for parts; a ground arrow to a better spot |
| Trading | **Caravans**; daily wishes merged into requests | 3 ways to trade: hero at a stall, Traders on routes, requests (from Friendly) |
| Fighting | (patrols restored by the owner, see Guards and the squad) | Guards with four roles and four orders (4.10a) |
| Hero | **Lantern, ledger, auto-gather toggle** | Boots and big pack; the hero gathers on tap |
| Tiers | **Per-person station limits** | Once the town reaches a tier, anyone can run its stations |
| Seasons | **Spring/summer/autumn bonuses**, winter food and building penalties | Only winter changes a rule: 1 fuel per house a day |
| Ambitions | **Swap once a day** | Swap any card any time |

---

### 1 · Vision

**Anno's connected production and trade, at Last Stronghold's pace, with StarCraft's question "grow now or secure the road?" Waiting is never punished.** The feeling: time to think, then satisfaction watching a plan execute.

**The player's fantasy:** you brought a handful of survivors into a quiet valley. You don't fight the world; you **arrange** it. You decide where things go and how many hands do what, then watch people carry planks down a path you made, to a village that now greets you by name. Each run is a different valley; late game opens a large frontier to explore.

**Never in the game (Relaxed):** attacks on your land, hunger, deaths, countdowns, expiring offers, spoilage, losing buildings, a fail state.

**Where the thinking comes from:**
1. **Distance:** everything is carried, so placement is the main lever.
2. **Scarce hands:** a fixed number of people split across six jobs.
3. **Shared wood:** planks vs fuel vs construction.
4. **Changing demand:** villages want different things, restock at dawn, prices drift, and seasons shift demand.
5. **One optional investment at a time:** clear a nest, upgrade a house, open a route, found an outpost.

#### 1.1 Calm rules (check every change against these)
- **C1 Danger never enters your land.** Enemies (Drifters) roam only the wilds and turn back at your border. Nests never act on Relaxed.
- **C2 Losses are small:** a dropped load (it stays on the ground, so you can pick it up) or an injury that heals in a bed. Never a building, never a person.
- **C3 No countdowns,** no expiring offers, no spoilage.
- **C4 Every number has a person carrying it.**
- **C5 One change, then watch:** the effect shows within 1–3 minutes.
- **C6 A session closes a loop:** 10–20 minutes finishes something visible.
- **C7 Facts, never nagging:** icons and one sentence; no alarms, no auto-fixes.

---

### 2 · Owner decisions (all 2026-12-08)

| Topic | Decision |
|---|---|
| Claiming land | Section card shows what you gain; cost +5 wood / +3 scrap per 4 sections owned; far land (> ~30 s from storage) wants a warehouse hub |
| Building placement | **Sandbox:** any building on any owned land; no land-type limits. **No fishery** (removed, owner 2026-12-08); food comes from gathering and farms |
| **Goal of the game** | **Expansion** (no population cap; 10×10 valley in R1; Past towns gallery, nothing carries over). No final goal or finish line: you grow until you're satisfied with your town, then start a new run (owner, 2026-12-08). No Great Hall-style end project |
| Long-term shape | Open-ended sandbox; Pioneers opens a large frontier (Minecraft-like in **exploration**, **no block building, no terrain editing**) |
| Difficulty default | Relaxed |
| Nests (Relaxed) | Only block claims and the short road; never grow, spread or attack |
| Drifters | Random wandering enemies in the wilds, **also on Relaxed** (rare, slow, max 2 small groups); never enter owned land |
| Staffing | Town totals for **five jobs** (Gatherer, Hauler, Maker, **Trader**, Guard) + optional pin (Auto job removed 2026-12-08; unassigned people help where stock is lowest); the town picks people by trait |
| Gathering | Fully automatic; Gatherers chase what runs out soonest; **Camps pull Gatherers**, so you steer gathering by placing Camps (confirmed; one Camp replaces the three hut kinds, 2026-12-08) |
| Year | ~46 min (seasons 6/6/5/6 days of 2 min); winter ~12 min needs fuel |
| Night | Cosmetic only; **lamp posts removed** |
| Shortages | Growth stops, tiers never drop |
| Growth | Wanderers + village migrants + rescues; 1/day, 2/day at Engineers; **no population cap**: beds in supplied houses are the only limit (owner, 2026-12-08) |
| Storage | Keep the shared limit (HQ + warehouses) |
| Tiers | Unlock buildings (current) |
| Speed | Up to 16× |
| App closed | Pause |
| Prices | Drift per unit; shown as **cheap / fair / high** + number |
| Arbitrage | Allowed |
| Coins piling up | Fine |
| Villages | Opened by the hero's first visit; friendship **150 / 500**; L2 unlocks as in 4.9; migrants L2 every 4 days, L3 every 2 |
| Caravans | **Removed** (2026-12-08); a wanderer's line gives the direction hint |
| Value tune | Tools 26; Ashforge buys medicine; Timberhold buys components; L2 houses use tools and medicine every 2 days |
| Guards | One job; roles Fighter / Tank / Medic / Carrier (Workshop kits); orders Home / Follow me (R1), Patrol / Escort (R2); squad up to 6 follows the hero |
| Clearing a nest | Hero leads, fights play themselves; **you decide the preparation** (approved 2026-12-08): strength words for the nest and your group, Guards and medicine brought, Retreat keeps progress. Reward: 10 scrap + a fragment + 50 friendship with the nearest village |
| Fragments | 3 = a **random** blueprint you don't own (confirmed) |
| Finds | ~60% of outer sections; 25 / 20 / 35 / 20 (survivor / ruin / cache / lookout) |
| Hero | Explorer and leader after Settlers; explorer gear: **boots and big pack only** (lantern, ledger and the auto-gather toggle removed 2026-12-08) |
| Trader trait | Yes (+5% prices on that person's routes) |
| Ambitions | The 20 in 4.13; rewards are coins or friendship only |
| Decorations, festivals, celebrations | **Removed** (owner, 2026-12-08): no decorations, no festivals, no tier celebration. Only things that affect play. The Feast table (owner, 2026-12-22) does |
| Valley type | The player picks at new game, or Random |
| Frontier | A fixed 20×20-section ring, streamed |
| Navigation | Bottom bar of 5 + sheets |
| Branches | The valley line is the main line |
| Trade routes | **Drawn on the map, Anno style**, in R1: tap stops, a cargo card per stop; multi-stop from Trading post L2. The sentence is the read-out only |
| Moving buildings | Yes (I4), in R1 |
| Run modifiers, signpost travel | No (I13, I23 declined) |
| Release scope | R1 as in 12.1 (no Drifters, events or valley types; goals end at Engineers) |

---

### 3 · The story of a playthrough

**Minutes 0–5 · Hands in the dirt.**
- You start at a small HQ with three survivors (random names and traits), in the valley type you picked.
- You carry 12 wood and 8 scrap to HQ yourself; then your people can work.
- You set two Gatherers and one Maker and build a sawmill. The placement tag says "wood: 6 s".
- Planks appear, and you can see each one carried.

**Minutes 5–18 · A real village.**
- Shelters become houses; houses want food and water; a well and berries cover it.
- Supplied houses make Settlers, and newcomers walk up the road when there's a bed.
- A tip points past your land: you find the first village (Timberhold in seed 41) and sell scrap for your first coins.
- You claim land. Around minute 18: **Settlers** (farms, herb gardens, smelter), and three ambitions appear.

**Minutes 18–45 · First winter, first route.**
- "Winter in 2 days · fuel for 4 days." Wood must split between planks and fuel, and nearby trees are thinning.
- You claim a forest and put a Camp there, so wood now comes from the new forest.
- You find Greenrow, build a Trading post and draw a route on the map: home → Greenrow, unload planks (keep 10), load food. Dov the Trader starts walking it.
- You watch the trip and see "+7 coins, +1 food per trip". Winter passes calmly because you prepared.

**Minutes 45–90 · The valley opens.**
- The hero stops hauling and explores. Finds turn up: a survivor joins, a ruin holds a blueprint, a cache, a lookout that reveals nearby land.
- Tracks hint at Drifters near a road, so you set a Guard to escort your Trader.
- You find Ashforge. A nest blocks the short road; its card says "112 s → 71 s per trip".
- You set Guards to 5, lead the clearing, and watch it play out. Rewards: land, the short road, a cache and gratitude.
- Greenrow becomes Friendly: farm blueprint, richer seeds and migrants.

**Hours 1.5–3 · Engineers.**
- A level 2 house needs tools and medicine every other day. You chain smelter → workshop and herb garden → medicine, running the workshop by hand until Engineers exist.
- **Engineers**: two newcomers a day. You run three or four routes, adjust them as prices move, place warehouses, and juggle hands.

**Hours 3+ · Pioneers and the frontier.**
- Radio tower: "Someone answered." The valley's edge fades into a large frontier: rocky hills, clay flats, lakes, snow peaks.
- New materials and stations; a walled outpost far away, supplied by Trader routes.
- Landmarks built in stages: a windmill, a lighthouse, an observatory.

**Every session:** open the game to the dawn card → notice one thing → change one thing → watch it work → finish an ambition → close. Nothing attacks your land, nobody starves, nothing expires.

#### 3.1 The first 10 minutes (owner, 2026-12-09)

**Principles**
- **No tutorial walls.** Nothing pauses the game, nothing must be read. The goal row teaches one step at a time, only when that step is useful.
- **One highlight at a time.** At most one button or spot pulses, softly. It stops when tapped or after 10 s.
- **The UI grows with the town.** Bottom-bar buttons and HUD items appear only when they first matter (table below). A new button slides in with a one-line toast ("New: Trade").
- **Every step can be skipped** by just doing something else; the goal row moves on when its step is done, in any order.

| Minute | Goal row says | What appears / pulses | Player learns |
|---|---|---|---|
| 0 | "Place a Camp by the trees" | **Build** button pulses; the Camp card is first; its ghost lands at the forest edge with "Round trip 9 s ●" | Placing; the Camp gathers what's near it |
| 1 | "Set 2 people to gather" | **People** button appears and pulses; Gatherer [+] pulses once | Jobs are counts, not people |
| 2–3 | "Build a shelter" (10 wood) | Wood chip in the HUD counts up as Gatherers deliver | Goods are carried in, visibly |
| 4 | "Build a sawmill" | Sawmill card first in Build | Stations turn goods into goods; stock limit shown on its card |
| 6 | "Build a house and a well" | Food and water chips appear in the HUD; house shows a supply icon until stocked | Houses need supplies; supplied houses grow the town |
| 8 | "Walk east to explore" | **Valley** button appears; a soft arrow at the town edge | The hero explores; fog lifts |
| ~10 | "Trade with Timberhold" | Village found → **Trade** button appears; coins chip appears in the HUD; the stall sheet opens on arrival | Villages buy and sell; price words |
| ~12 | Goal row switches to **Settlers** (tier checklist) | **Facts** button appears the first time anything waits | Why things wait |
| After | Goal row = next tier only; ambitions (3 cards) appear | Nothing else is taught; everything else is found by tapping | — |

**What the screen shows at minute 0:** the clock, three goods (wood, scrap, food: only those you have), the goal row, the joystick, and two bottom-bar buttons (Build, People). Nothing else.

**What waits until needed:**

| Element | Appears when |
|---|---|
| Bag/HP row in the HUD | The hero first carries something |
| Each goods chip | That good is first stored |
| Coins chip | First village found |
| Storage meter | Storage passes 50% |
| Valley button | Minute ~8, or when the hero walks out of town |
| Trade button | First village found |
| Facts button | Something first waits (no input, storage full, no Maker) |
| Ambitions | Goal row reaches the first tier step |
| Guards row in People | First nest revealed |

---


---

### 4 · Systems

Each system lists its purpose, the rules the player sees, numbers, feedback and links.

#### 4.1 Time
- **Purpose:** rhythm without pressure.
- **Rules:**
  - A day is 2 minutes; a year is 23 days (~46 min). Seasons run 6 / 6 / 5 / 6 days.
  - Night is scenery only: 30 s of darker light, lit windows, stars. Nothing stops.
  - Speeds 1× / 2× / 4× / 8× / 16×, plus pause. Pause when the app closes.
- **Season effects (simplified 2026-12-08):** only **winter** changes the rules: every house needs **1 fuel a day**. Nothing else changes speed or output in any season. Spring, summer and autumn change the look (blossom, sun, leaves) and the mood only.
- **Feedback:** the HUD clock shows season, day and a ☾ at night. Two days before winter, a toast: "Winter in 2 days · 6 houses will burn 6 fuel a day · you have 22 fuel."
- **Links:** heating (2.3), fields (4.5), farms (2.4).

#### 4.2 People and staffing
- **Purpose:** the main budget. Hands are the scarce resource.
- **Player control is town totals:**

| Job | What they do automatically | Notes |
|---|---|---|
| **Gatherer** | Wood, scrap, food: whatever **runs out soonest** (days of cover = stock ÷ daily use) | Fully automatic; works from a Camp when one is near (4.5) |
| **Hauler** | Moves inputs to stations, outputs to storage and supplies to houses, inside your land | Never leaves town |
| **Trader** | Runs trade routes (one Trader per route) | Separate from Haulers; shown as "Traders 2 · 2 route slots" |
| **Maker** | Builds sites, operates stations | Goes to the station whose stock is furthest below its stock limit; the **stock limit is the only station knob** (priority removed 2026-12-08) |
| **Guard** | Each Guard has a **role** (Fighter, Tank, Medic, Carrier) and an **order** (Home, Follow me, Patrol, Escort). Guards on Home help gather until called | Full rules: 4.10a. Fights play themselves; Retreat always available |

- The People panel shows the totals with −/+, plus **unassigned**. **Unassigned people are never idle:** they gather whatever runs out soonest, like a Gatherer, but are the first taken when you press + on another job. A **[Balance for me]** button sets a sensible split (the player presses it; nothing auto-changes).
- **Pin (optional, hidden extra):** not shown in the job rows or the tutorial. Tap a person → [Pin to a building] → pick a building. Pinned people show a 📌 in their row and never leave it. The panel shows "2 pinned" under the job.
- **Traits** (one each, visible on the person card): Strong (+4 carry), Quick (+10% speed), Handy (+10% build/operate), Green thumb (+15% farm), Brave (+10% fight), Trader (+5% prices on routes, **new, proposal**). Traits are flavour plus small bonuses; never required.
- **Tiers are permanent**: Survivor → Settler → Engineer → Pioneer. Once the town reaches a tier, **anyone** can run its stations (per-person station limits removed 2026-12-08; a person's tier is a badge and counts toward the next tier).
- **Feedback:**
  - A role icon over every head.
  - The People panel shows per job: working / walking / waiting with a reason (e.g. "waiting: storage full").
  - Idle reasons are always named: *target met, storage full, no free spot, no input*.

#### 4.3 Houses, supplies and growth
- **Purpose:** the reason the economy exists. People need homes; homes need supplies; supplied homes grow the town.
- **Houses:**

| Building | Beds | Daily use per house | Grants |
|---|---|---|---|
| Shelter | 2 | food 2 | — |
| House L1 | 4 | food 4, water 2 (game data kept, 2026-12-08) | Settler |
| House L2 | 4 | food 4, water 2, tools 1 (every 2 days), medicine 1 (every 2 days) | Engineer |
| House L3 | 4 | + components 1 every 3 days | Pioneer |
| Winter | — | + fuel 1 per house | — |

- **Shortage rule:** a house missing anything shows a 🔸 icon. No newcomers move in, nobody there gets promoted, and its people don't count toward the next tier. **Nobody loses anything.**
- **Growth sources** (shared daily limit, **1 per day (approved: 2 per day once Engineers)**):

| Source | Condition | Arrives as |
|---|---|---|
| Wanderer | Free bed in a supplied house + 1 food | Walks up the south road |
| Village migrant | Friendship L2+ with that village | Walks in from that village's direction; notice names the village |
| Rescue (find) | Hero discovers a survivor find | Follows the hero home; waits at HQ if there's no bed |

- **No population cap** (owner, 2026-12-08). The only limit is beds in supplied houses, so the town grows as far as you expand it.
- **Performance rule (engineering, not a game rule):** the town must stay smooth at any size. People far from the camera are simulated without full animation (crowd LOD), and people beyond what the phone can draw are simulated but shown as fewer figures. Measure on the test phone at 24, 48 and 80 people.
- **Feedback:**
  - Tier badge (shield) or 🔸 over each house; a tap shows the supply buffer bars.
  - The goal ribbon counts toward the next tier.
  - A newcomer arrival: toast + their name.

#### 4.4 Production chains
- **Purpose:** connected production (the Anno pillar). Every chain is short and visible.

| Station | In → Out | Tier to operate | Purpose |
|---|---|---|---|
| Sawmill | 2 wood → 1 planks | Survivor | Building, houses, export |
| Kiln | 2 wood → 1 fuel | Survivor | Winter heat, smelting, export |
| Well | — → water | Survivor | Houses, farms, gardens |
| Farm | 1 water → 2 food | Settler | Big food source |
| Herb garden | 2 water → 1 medicine | Settler | L2 houses, export |
| Smelter | 2 scrap + 1 fuel → 1 metal | Settler | Tools, export |
| Workshop | 1 planks + 1 metal → 1 tools | Engineer | L2 houses, upgrades, export |
| Electronics lab | 2 metal + 1 scrap → 1 components | Pioneer | L3 houses, export |

- **Value tune (approved):** tools value 18 → **26**; Ashforge buys medicine; Timberhold buys components. Rule: every output is worth ≥ inputs + 1, and every craftable good has a buyer or a local use.
- **Stock limits** ("make until stored"): each output has a keep level (defaults: planks 30, water 20, fuel 30, metal 20, tools/medicine/components 10). At the limit, the station shows ⏸ "stock reached" and its Maker moves on. The player changes limits on the building card.
- **Feedback:**
  - A station icon only when NOT working: no input, output full, no Maker, stock reached.
  - The station card shows its last day as a bar: working / waiting / idle.

#### 4.5 Fields (raw resources)
- **Purpose:** finite nearby supply pushes expansion; layout around fields matters.
- **Rules:**

| Node | Units | Regrowth | Look when empty |
|---|---|---|---|
| Tree | 10 | full in 3 days (spring faster) | Stump with a sapling |
| Bush | 6 | full in 2 days | Bare bush |
| Scrap pile | 8 | none; 3 new piles a day appear in scrap regions (max 34) | Gone |

- One gatherer per node; gatherers choose the nearest non-empty node in owned land.
- **Camps steer gathering.** One building, the **Camp** (8 wood; levels 1/2/3 = 1/2/3 Gatherer slots, store 20/30/40). Its Gatherers collect **whatever is within its reach** (a 12 m ring), choosing the good that runs out soonest among what's there. A Camp at the forest brings wood; at the scrap field, scrap; among bushes, food; on mixed ground, a mix. Drop-off at the Camp, and Haulers bring it in. **Build a Camp where you want goods to come from.** Upgrading adds slots. The ring shows while placing, with the goods inside it listed ("In reach: 14 trees, 3 bushes").
- **Feedback:** fields fade visibly as they empty. The field card says "Wood field · 64/120 · full again in ~2 days". When the town's fields can't keep up, a fact appears: "Wood is coming in slower than it's used. Claim a forest or build a Camp nearer the trees."

#### 4.6 Storage and logistics
- **Purpose:** physical economy (C4).
- **Rules:**
  - One shared storage limit (HQ 80 + warehouses 40 / 80 / 140). Camps hold their own small stock.
  - Haulers move goods inside your land: station inputs, outputs, house supplies. Traders carry goods on routes.
- **Hubs and the flow between them (owner, 2026-12-08).** HQ and every warehouse is a **hub**. The player never sets up the flow; one rule runs it:
  1. **Nearest hub:** every Camp, station, house and Trading post uses its nearest hub (by walk time) to drop off and pick up.
  2. **Each hub keeps what its neighbourhood uses:** its **local need** per good = what the buildings that use it consume in 2 days (house supplies, station inputs, winter fuel). Worked out automatically each dawn.
  3. **Extra goes home:** anything above local need + 10 drifts to **HQ**.
  4. **Short goes out:** a hub below its local need is topped up from HQ (or from the nearest hub with extra, if closer).
  5. **Local work first:** Haulers only make trips between hubs when nothing nearby is waiting. One trip = one Hauler with up to 8 of one good.
  - The **storage limit stays one shared number** (HQ + all warehouses). Stock limits stay town-wide.
  - **Hub card** (tap a hub, or on the town map): "Keeps here: wood 20 · food 12 · fuel 6" · "Sending 12 wood to HQ" · "Waiting for 6 food from HQ". Nothing to set.
- **Feedback:**
  - HUD storage meter: amber at 90%, red FULL.
  - Full storage is a fact naming the top 3 goods, never an alarm sound.
- **Desire paths (looks only, 2026-12-08):** walked cells become dirt (40 walks), then worn (160). No speed bonus; they show where people walk, which hints where to pave.
- **Paving is the only speed tool:** planks 2 + scrap 1 per cell, +30% walk speed, player-placed. Walk times change only when the player changes something.

#### 4.7 Layout and building
- **Purpose:** the main strategic lever.
- **Rules:**
  - Buildings sit on a 2 m grid inside owned sections. Each building stays in one section.
  - Trees, scrap and bushes must be gathered before you can build on them.
  - Roads are reserved.
- **While placing, the tag shows one number** (2026-12-08): **"Round trip 23 s ●"** = walk to its input + walk to storage, computed from actual worker paths. The dot compares it with the best spot nearby: green = best or within 2 s, amber = within 8 s, red = worse.
- **Tap the tag** to see the three parts: walk to input, walk to storage, walk to the Trading post (only if a route uses this good).
- **A better spot nearby** shows as a small arrow on the ground pointing to it. No text.
- **Construction:** Builders (Makers) carry materials to the site. The hero can help (1.5× speed).
- **Upgrades** happen in place (L1 → L3); demolishing refunds by the existing rule.

#### 4.8 Land
- **Purpose:** steady expansion, each claim a small decision.
- **Rules (existing):** a section must be revealed, touch your land, have no nest, and you need a Warehouse (Guard post on Standard).
- **Claiming is the core decision (owner, 2026-12-08)** — expansion is the goal of the game, so every claim is a choice of direction:
  - **Section card shows what you gain:** tap any revealed section → "Pine forest · ~120 wood · regrows", "Scrap field · 6 piles", "Meadow · good for farms", plus any find, the road toward a village, or a nest next to it. Numbers are rounded; no exact yields.
  - **Cost grows gently with size:** base 30 wood + 20 scrap + 6 food; **+5 wood and +3 scrap for every 4 sections you own** (e.g. the 13th claim costs 45 wood, 29 scrap, 6 food). Early claims are cheap; later ones need a real economy behind them.
  - **Far land needs a hub:** a section more than ~30 s walk from the nearest storage (HQ or a warehouse) shows **"Far from storage: goods will be slow"** on its card and a soft amber edge on the map. A warehouse placed out there becomes a local drop-off: Camps, stations and houses nearby use it, and Haulers move goods between hubs. Expanding means growing neighbourhoods around hubs, not one blob around HQ.
  - No new buildings or resources: warehouses and Camps already exist.
- **UI:** the Valley map shows claimable sections with a ＋. Tapping one shows the **section card**: what's in it, the claim cost, "Far from storage" if it applies, and a checklist with the **first actionable blocker on top**.

#### 4.9 The valley: villages, prices, routes, friendship
- **Villages:** Timberhold (wood people), Greenrow (farmers), Ashforge (smiths). Each has a stall, a personality line and a portrait trader.
- **Opening a village:** the hero must visit its stall once. Then it appears in Trade and friendship starts.
- **Prices:** shown as a word plus a number ("Planks · **high** · 7"). Bands: < 0.85 × base = cheap, 0.85–1.15 = fair, > 1.15 = high. Stock restocks at dawn, so prices drift back each day.
- **Routes** (Trading post L1: 2 slots, L2: 4): one **Trader** per route, **drawn on the map** (3d). L1: one village; L2: up to two villages in a chain. Each stop has load and unload slots ("planks, keep 10 at home"; "food, up to 40").
- **Friendship (approved):**

| Level | Points (coin value traded) | Unlocks |
|---|---|---|
| 1 Known | 0 | Basic lists |
| 2 Friendly | **150** | Timberhold: **lumber cart blueprint** (Hauler pack +50% on its routes). Greenrow: **farm blueprint** (moved here from coins) + **seed stock** (farms +20%). Ashforge: **smelter blueprint** at half price + **tools on sale**. Migrants start (1 every **4** days). |
| 3 Trusted | **500** | Prices one band better; migrants every **2** days |

- *Replaced by big village orders (owner, 2026-12-22, see logs/01).* **Requests (from Friendly, optional, no expiry):** "Greenrow would love 10 planks: +40 friendship, +30 coins." One open request per village. Ignore freely. (Daily wishes merged into this, 2026-12-08.)
- **Three ways to trade:** the hero at a stall, Traders on routes, village requests. Caravans removed.
- **Direction hint:** before a village is found, a wanderer arriving at HQ says where one lies ("I came from the east. Farmers live there.") as a toast and a soft arrow on the Valley map.

#### 4.10 Nests and clearing
- **Rules (Relaxed):**
  - Nests never act; they block claims in their section and the short road past them.
  - Workers never path into danger. A safe longer road always exists. Wandering **Drifters** are covered in 7, Section 5.
- **Clearing:** tap a nest → **nest card** (see UI). [Lead a clearing] walks the hero there; Guards follow; attacks are automatic; [Retreat] is always available. Injured people heal overnight in a bed.
- **Preparation is the decision (approved 2026-12-08).** The fight plays itself; what you choose is *who goes, what they carry and which nest first*. Two levers, each doing one thing:
  - **Strength** comes from people and weapons. **Medicine** prevents injuries. Nothing else counts.

| Side | Strength | Other effect |
|---|---|---|
| Nest | 2 per infected | 4 infected = 8 |
| Hero | crowbar 2 · machete 3 · rifle 3 (needs ammo) · fire axe 4 | Best weapon the hero owns |
| Guard · **Fighter** | 3 | — |
| Guard · **Tank** | 2 | Takes the first hit: **−1 injury per Tank** |
| Guard · **Medic** | 1 | Each Medic patches up to 2 injuries in the field (uses 1 medicine each): patched people keep working |
| Guard · **Carrier** | 1 | Carries the squad's ammo and medicine (12 slots) and brings loot home; without a Carrier the squad can bring at most 2 medicine and the rifle has only the hero's own ammo |

  - Injuries are worked out in this order: the result gives a number hurt → each Tank removes one → each Medic patches up to two (medicine permitting) → anything left is hurt and heals overnight.
  - **Strength words** (same scale for both sides): **small** ≤ 5 · **medium** 6–10 · **large** 11+. The card shows both with the number: "Your group: **medium** (9) · Nest: **medium** (8)".
  - **Result**, decided when the group arrives, played out by the automatic fight:
    - Group ≥ 1.25 × nest: cleared, **nobody hurt**.
    - Group ≥ nest: cleared, **1 person hurt per 2 squad members** (rounded up), before Tanks and Medics.
    - Group < nest: the nest **loses points equal to the group's strength, for good** (it never regrows on Relaxed); everyone walks home; 1 person hurt per 2 squad members, before Tanks and Medics. The next try is easier.
  - **Medicine** is used by Medics only (above); the Carrier brings it. Unused medicine comes back.
  - **Injured** people walk home (limp) and work again after one night in a bed. No one dies.
  - **Retreat** at any time: everyone comes home, nobody else gets hurt, damage done so far stays.
  - **Which nest first:** every nest card lists what clearing opens (land to claim, a shorter road with the measured seconds saved, a find), so the choice is about payoff, not only odds.
- **Reward for clearing:**
  - the section becomes claimable
  - the short road opens (measured route time saved, shown in advance)
  - a cache in the nest (approved: 10 scrap + 1 blueprint fragment)
  - +50 friendship with the nearest village ("they're grateful")

#### 4.10a Guards and the squad (owner request 2026-12-08)
- **Purpose:** protect your trade, explore with company, and clear nests as a team you put together. Still calm: fights play themselves, nobody dies, your land is never attacked (C1).
- **Guards** is one job on the People sheet (−/+ like the others). Each Guard then has **one role** and **one order**.

**Roles** (set on the Guard's card; a role needs its kit, made once at the Workshop and kept)

| Role | Kit (Workshop, one-time per person) | In a fight | Outside a fight |
|---|---|---|---|
| **Fighter** | Pipe spear: 1 metal + 1 planks | Strength 3 | — |
| **Tank** | Sheet-metal shield: 2 metal | Strength 2, −1 injury | Walks in front of the squad |
| **Medic** | Medic satchel: 1 tools + 2 medicine | Strength 1, patches 2 injuries (1 medicine each) | Heals one injured person at home each dawn, so they skip the night in bed |
| **Carrier** | Big pack: 4 planks + 1 tools | Strength 1 | 12 slots: carries ammo and medicine for the squad, the hero's overflow, and loot or finds home |

- A Guard without a kit is a **Fighter with strength 1** until the kit is made. Changing role is free once the kit for the new role exists.
- **Traits help:** Brave → Fighter or Tank (+1 strength), Handy → Medic (patches 3), Strong → Carrier (+4 slots). The + button picks by trait, like other jobs.

**Orders** (set per Guard, or for all Guards at once)

| Order | What they do | Release |
|---|---|---|
| **Home** | Help gather near town; come when called | R1 |
| **Follow me** | Join the hero's **squad** (up to 6) and walk behind the hero everywhere: exploring, at stalls, into clearings. A Carrier in the squad holds what the hero can't | R1 |
| **Patrol** | Walk one road (HQ → a village) or one stretch of border, back and forth. Known Drifters keep away from a patrolled road; Traders on it are never caught. The road shows a soft safe band on the map | R2 (with Drifters) |
| **Escort** | Walk beside one Trader on one route; if Drifters come, the escort fights while the Trader carries on | R2 (with Drifters) |

**The squad (Follow me)**
- Called from the hero sheet or the context button: **[Squad: 4 ▸]** opens the list: who's following, their roles, the squad's strength word and what the Carrier holds.
- **[Call squad]** sends the chosen Guards from Home to the hero (they walk there); **[Send home]** returns them.
- The squad follows in a loose line: Tank first, then hero, Fighters, Medic, Carrier last.
- At a nest, the nest card fills from the squad automatically; steppers adjust who joins.
- The squad's **ammo**: the rifle uses 1 ammo per fight round; ammo comes from the Carrier first, then the hero's pack. Ammo is a Workshop recipe: 1 metal + 1 fuel → 6 ammo.

**Why it stays simple:** one job, four roles, four orders; strength is one number with one word; Tanks and Medics only change how many get hurt; the Carrier only changes what you can bring. No health bars, no positioning, no deaths.

#### 4.11 The hero
- **Role arc:** carries and builds by hand until Settlers. Then the guide stops asking for labour and points at the valley. The hero gathers only when you tap a node (no auto-gather setting).
- **Hero-only actions:** open villages (first stall visit), trade in person, discover finds, lead clearings, help build.
- **Explorer gear** (one level each, bought at HQ):

| Item | Effect | Cost (approved) |
|---|---|---|
| Boots | +15% walk speed | 6 planks + 4 scrap |
| Big pack | Pack 20 → 32 | 8 planks + 2 tools |

#### 4.12 Finds
- About 60% of outer sections hold one find, chosen by the seed, never in a nest section.

| Find | Share (approved) | Reward |
|---|---|---|
| Survivor | 25% | A new person (waits at HQ if no bed) |
| Ruin | 20% | One blueprint you don't own |
| Cache | 35% | 5–12 of one raw good, or 20 coins |
| Lookout | 20% | A named high point: reveals the sections around it (radius 2) |

- Shown as "?" on the map only after the section is revealed. Collected finds keep a small marker.

#### 4.13 Ambitions
- **Rules:** always 3 cards, drawn from templates whose requirements are met. They never expire; **swap any card at any time**; each pays once.
- **First 20 templates (approved):**

| # | Ambition | Requires | Reward |
|---|---|---|---|
| 1 | Build a sawmill near the trees (≤ 10 s walk) | start | 10 coins |
| 2 | Shelter 6 people | start | 15 coins |
| 3 | Make 20 planks | sawmill | 15 coins |
| 4 | Find your first village | start | 20 coins |
| 5 | Sell 10 goods at a stall | 1 village found | +30 friendship there |
| 6 | Claim a forest section | first claim done | 20 coins |
| 7 | Reach Settlers | start | 30 coins |
| 8 | Open a trade route | Trading post | 25 coins |
| 9 | Keep every house supplied for 3 days | 2 houses | 30 coins |
| 10 | Get through a winter with fuel to spare | autumn | 30 coins |
| 11 | Pave the road from HQ to the Trading post | Trading post | 25 coins |
| 12 | Find 3 places in the valley | 1 find | 25 coins |
| 13 | Reach Friendly with any village | 100 friendship | 40 coins |
| 14 | Make 10 tools | workshop | +50 friendship with Timberhold |
| 15 | Clear a nest | nest revealed | 50 coins |
| 16 | House 20 people | 16 people | 50 coins |
| 17 | Reach Engineers | Settlers | 60 coins |
| 18 | Run 3 routes at once | Trading post L2 | +50 friendship with each village on them |
| 19 | Be Friendly with all three villages | all found | +50 friendship with each |
| 20 | Reach Trusted with one village | Friendly | 80 coins |

#### 4.14 Coins
- **Sources:** selling at stalls and on routes; requests; ambitions; caches.
- **Sinks:** buying goods, blueprints, requests (indirectly), and the Trading post L2 (approved: + 60 coins).
- **Rule:** coins never decay and are always shown on the HUD.


---

#### 4.16 Randomness (summary)
Every run comes from a seed and is repeatable. The player picks the valley type (Green / Rust / Orchard / Highland) or Random. Also seeded: a generated valley, the starting crew, an extra want and sell per village, the finds, gentle daily events, daily village wishes, and random blueprints from 3 fragments. Full steps: 7, Section 4.

#### 4.17 Drifters (summary)
Small random groups of wandering infected in the wilds, more at night and farther out. **They turn back at your border.** Traders route around known ones; a caught Trader drops a recoverable load. Guards escort or hunt. Full steps: 7, Section 5.

#### 4.18 Pioneers (summary)
Radio tower → a 20×20-section frontier ring streamed around the valley, six biomes, stone/clay/sand/crystal, new stations, outposts with supply routes, stone roads, bridges, walls, and five multi-stage landmarks. **No block building and no terrain editing.** Full steps: 7, Section 7.


---

### 5 · How the systems connect

```
          ┌──────────── wood ────────────┐
 fields ──┤                              ├─► sawmill ─► planks ─┬─► buildings / houses
          │                              └─► kiln ───► fuel ────┼─► winter heat
          └─ scrap ─► smelter ◄── fuel ──────────────────────────┘
                        │
                      metal ─► workshop ◄─ planks ─► tools ─┐
 well ─► water ─┬─► farm ─► food ───────────────────────────┼─► HOUSES ─► supplied ─► growth + tiers
                └─► herb garden ─► medicine ────────────────┘                │
                                                                              ▼
 any surplus ─► Trading post ─► Trader route ─► village ─► coins + goods + friendship
                                                       │
                                     friendship ─► migrants, blueprints, better prices
 hero ─► explore ─► villages, finds (people, blueprints) ─► nests ─► clear ─► land + short road
```

**Three tensions to keep visible:**
1. **Wood split:** planks (growth) vs fuel (winter, metal) vs export. Facts show "wood: 40% to planks, 30% fuel, 30% buildings".
2. **Hands split:** Gatherers vs Haulers vs Makers vs Guards. People shows each job's waiting share; a high "waiting: no Hauler" share means move someone.
3. **Now vs later:** clearing a nest or upgrading a house costs people and materials today for speed or growth tomorrow. Cards show both sides in numbers.

---


---

### 6 · UI

#### 6.1 Principles
1. **One thumb.** Portrait. Everything important sits in the bottom 60% of the screen; the world shows in the top.
2. **The world is the main UI.** Icons over things, carriers with visible goods, route lines. Panels are for changing, not for reading.
3. **Four HUD rows, never more** (clock, resources, bars, goal).
4. **Facts with icons.** Every problem is an icon in the world plus one sentence on tap. No nag pop-ups, no alarm sounds.
5. **Every number has a source.** A tap on any number opens what made it.
6. **Touch targets ≥ 48 px; text ≥ 15 px; icons 24 px** (HUD) or 32 px (world). Contrast ≥ 4.5:1.

#### 6.2 Screen structure

```
┌──────────────────────────────┐
│ HUD (4 rows, ≤190px)         │  clock · speed · pause · menu
│                              │  resources + storage + coins
│                              │  HP | bag
│                              │  goal ▸ ████░░
├──────────────────────────────┤
│                              │
│        WORLD VIEW            │  icons over stations/houses/people
│                              │  toasts appear here (top-centre)
│                              │
│                              │
├──────────────────────────────┤
│ [joystick]        [context]  │  context = Build/Trade/Lead/Return
│ [People][Build][Trade][Valley][Facts] │ bottom bar (Hero opens from HP bar)
└──────────────────────────────┘
```

- **Bottom bar instead of top tabs:** five big icon buttons, always visible. The hero opens from the HP/bag bar.
- **Sheets:** each bottom-bar button opens a **bottom sheet** (half height; drag up for full). The world stays visible above a half sheet, so you can see the effect of a change while making it (C5).
- **Context button** (bottom right): changes with where the hero is: *Return to HQ*, *Trade* at a stall, *Lead clearing* near a nest, *Build here* in edit mode.
- **No management lock:** every sheet opens anywhere (trading and hero gear stay physical).

#### 6.3 The HUD

```
┌──────────────────────────────────────────────┐
│ ❄ Winter 3 ☾        [1×] [⏸] [≡]            │
│ 🪵42 🔩18 🍎25 💧12 🪚9 🔥6     142/180  🪙37 │
│ ♥ HP 100 ███████████  🎒 Bag 6/20 ███░░░░░   │
│ Goal · Settlers 4/5 people in supplied houses ▸ │
│ ██████████████░░░░                            │
└──────────────────────────────────────────────┘
```
- **Resources:** the four basics always; others once stored. A tap shows made/used per day and who holds it.
- **Storage:** amber at 90%, red FULL. A tap opens Facts → Storage.
- **Coins:** always shown once the first village is found.
- **Goal row:** the current step only. ▸ opens the goal card (all steps + 3 ambitions).
- **Menu ≡:** settings, sound, save, help, difficulty info, More (Auto policies, cache, restart).

#### 6.4 World layer (the main UI)

| Thing | Shows | When |
|---|---|---|
| Worker | Role icon (good icon for gatherers) + carried good on back | Always (icon small, 32 px at default zoom) |
| Worker | Name tag | Selected or injured |
| Station | State icon: no input / output full / no Maker / stock reached | Only when not working |
| House | Tier shield or 🔸 missing supply | Always |
| Field | Fill level visible in the models (stumps, bare bushes) | Always |
| Route | Dotted line from the Trading post to the village; a moving dot for the Hauler | When the Trade sheet is open or the Hauler is selected |
| Nest | Red ring of its danger area | When revealed |
| Find | "?" marker | Revealed, not yet found |
| Building name | — | Only when selected or in overview |

- **Tap anything** → a **card** slides up (half sheet) for that thing.

#### 6.5 Sheets and cards

**People sheet**
```
PEOPLE  · 11 people · 2 unassigned · 1 injured
┌─────────────────────────────────────────────┐
│ 🌲 Gatherers      4   [−][+]   ▓▓▓▓░ 80% working │
│ 📦 Haulers        3   [−][+]   ▓▓░░░ waiting: no input │
│ 🪙 Traders        1   [−][+]   1/2 route slots │
│ 🔨 Makers         2   [−][+]   ▓▓▓▓▓ │
│ ⚔ Guards          4   [−][+]   2 home · 2 with you │
│ [Balance for me]                             │
├─────────────────────────────────────────────┤
│ ▸ Everyone (tap a row: name, trait, tier, pin) │
└─────────────────────────────────────────────┘
```
- The bar on each row = last day's working / walking / waiting, with the top waiting reason as text.

**Build sheet**
```
BUILD
[Homes] [Food & water] [Materials] [Storage] [Trade]
┌────────┐ ┌────────┐ ┌────────┐ ┌────────┐ →
│ (model)│ │ (model)│ │ (model)│ │ 🔒      │
│ Sawmill│ │ Kiln   │ │ Well   │ │ Smelter│
│🪵12 🔩8 │ │🪵10 🔩10│ │🪵6 🔩4  │ │Settlers│
└────────┘ └────────┘ └────────┘ └────────┘
```
- Tap a card → **placement mode:** the ghost appears at the nearest good spot, the sheet shrinks to a strip: `[↻ Rotate] [✓ Place] [✕]`.
  - The ghost carries one number on a floating tag: "Round trip 23 s ●" (4.7). Tap it for the three parts.
  - Green = valid; red = the reason ("A tree is in the way").
- Locked cards show the reason ("Settlers" / "Blueprint: Greenrow L2").

**Building card** (tap a building)
```
SAWMILL · L1                         [Upgrade ▸]
2 🪵 → 1 🪚        Stock limit: 30 planks [−][+]
In  ▓▓▓░░ 6/10 wood     Out ▓░░░░ 2/10 planks
Makers: Dov (Handy)  [+]
Yesterday: ▓▓▓▓▓▓▓░░░ 70% working · 20% waiting for wood
[📌 Pin someone]                       [Demolish]
```

**Trade sheet**
```
TRADE · 🪙 37 · Trading post L1 (2 routes)
┌─────────────────────────────────────────────┐
│ Dov takes planks (keep 10) to Greenrow,      │
│ brings back food (up to 40).                  │
│ +7 🪙 +1 🍎 per trip · 94 s round trip · ▶ walking │
│ Greenrow ●●○ Friendly            [Edit] [Stop] │
├─────────────────────────────────────────────┤
│ [+ New route]  (1 free)                      │
└─────────────────────────────────────────────┘
VILLAGES  Timberhold ●○○ · Greenrow ●●○ · Ashforge ? (not found)
```
- **Route editor = drawn on the map** (see 3d). The card above is the read-out: once a route exists, the Trade sheet shows it as a sentence with the payoff line.
- [+ New route] switches the Valley map to **route mode**: the Trading post is stop 0 (home); tap villages to add stops; each tap draws the dotted line with its trip time. Tap a stop marker → the **stop card**.

**Stop card** (tap a stop in route mode)
```
STOP 1 · GREENROW ●●○                     [Remove stop]
UNLOAD here                LOAD here
[🪚 Planks · keep 10 at home ▾]   [🍎 Food · up to 40 ▾]
[ + slot ]                 [ + slot ]
Price here: planks high · food cheap
Trip so far: 94 s · about +7 🪙 +1 🍎 per trip
[Trader: Dov ▾]                         [Start route]
```
- Slots per stop: 2 load + 2 unload at Trading post L1, 3 + 3 at L2.
- "Keep N at home" applies to goods leaving the town; "up to N" caps what comes back.

**Stall sheet** (at a stall)
```
GREENROW · Farmers · ●●○ Friendly (210/500)
They sell                        They buy
🍎 Food  4 · cheap  [1][5]       🪚 Planks 7 · high  [1][all]
💧 Water 2 · fair   [1][5]       🔨 Tools 25 · fair  [−]
💊 Medicine 20 · high [1][5]     🔥 Fuel 7 · fair    [−]
Your pack: 🪚 6   🪙 37
```
- It sits in the bottom half; the stall stays visible above. Sell buttons only show for goods you carry.

**Valley sheet**
```
VALLEY            [Map] [Villages] [Finds]
┌──── 10×10 map, pinch to zoom, full width ────┐
│ icons: 🏠 yours · ＋ claimable · ⚑ village · ☠ nest · ? find · fog │
└───────────────────────────────────────────────┘
Tap a cell → section card: contents, claim cost, far-from-storage flag, first blocker / action
```

**Nest card**
```
ASHPIT NEST · 4 infected · strength MEDIUM (8)
Clearing it opens:  • East pines for claiming
                    • A shorter road to Ashforge: 112 s → 71 s per trip
Squad: Tank · Fighter · Fighter · Medic · Carrier   [Edit ▸]
Your group: hero (rifle 3) + 2+3+3+1+1 = LARGE (13)
Result: cleared, nobody hurt
Carrier holds: 12 ammo · 2 medicine
[Lead a clearing]                 [Leave it]
```

**Facts sheet**
```
FACTS            [Numbers] [Chains] [Storage]
Wood   🪵 42  made 25/day · used 18/day ▲   (tap → who makes, who uses)
Food   🍎 25  made 10 · used 11 ▼ · lasts 22 days
...
Stations: Sawmill ▓▓▓▓░ · Kiln ▓░░░░ waiting for wood (tap → card)
```

**Hero sheet** (tap the HP bar)
```
YOU · explorer
Pack 6/20 · speed ×1.0 · fog sight 1
Gear: [Boots ✓] [Big pack 8🪚 2🔨]
```

**Goal card** (tap the goal row)
```
NEXT TIER · Engineers
✓ 8 Settlers in supplied houses
✗ A supplied L2 house (needs 1 tools)   → tip: run the workshop yourself
AMBITIONS (pick any)                [⟳ swap]
• Open a trade route         25🪙
• Make 20 planks  ▓▓▓▓░ 16/20  15🪙
• Find your first village    flag
```

**Dawn card** (optional, top, auto-hides after 6 s)
```
☀ Day 14 · yesterday: +42 🪵 · +18 🪚 · 3 trades (+21 🪙) · Ada moved in
```

**Toasts:** one at a time, top centre, 4 s. Arrivals, discoveries, tier reached, ambition done, winter coming.

#### 6.6 Key flows (tap counts)

| Flow | Taps | Steps |
|---|---|---|
| Place a sawmill | 3 | Build → Sawmill card → ✓ Place (ghost already at the best spot) |
| Move one person to Haulers | 2 | People → Hauler [+] (takes from unassigned or the biggest job, shown first) |
| Start the first route | 5 | Trade → New route → pick good → pick village → Start |
| Sell at a stall | 1–2 | Walk in → [all] on a row |
| Clear a nest | 3 | Tap nest → Lead a clearing → (fight plays) → done or Retreat |
| Change a stock limit | 2 | Tap building → [+] |
| See why something waits | 1 | Tap its icon |

#### 6.7 Visual language
- **State colours:**
  - working = no icon
  - waiting = amber
  - blocked by the player's plan = red outline (never flashing)
  - good news = green
  - friendship = gold pips
- **Icons:** the existing set (goods, roles, facts, tiers), plus new ones: coin, friendship pip, price band dots (cheap ○, fair ◐, high ●), pin, season glyphs, find "?", nest ☠, claim ＋.
- **Type:** 15 px body, 17 px headers, 20 px sheet titles; numbers in tabular figures.
- **Motion:** sheets slide in 150 ms; toasts fade in 200 ms; nothing bounces or shakes.
- **Sound:** soft chimes for good news only. No alarms on Relaxed.

---

#### 6.8 Look
- **Panels:** dark forest green (#1A2B22, 92% opacity), 2 px sage border (#A9B895), 12 px corners. One style everywhere.
- **Text:** cream (#E7E7DB) body, gold (#E8C681) headers and key numbers, muted sage (#A9B895) for secondary lines.

| Text | Size |
|---|---|
| Body | 15 px |
| Labels | 13 px (minimum; only on icons) |
| Section headers | 17 px |
| Sheet titles | 20 px |
| HUD numbers | 16 px, tabular figures |

- **State colours:** amber (#F0C776) for waiting, coral (#EF8F78) for "your plan is blocked", green (#8BAF83) for good news, gold for friendship and coins. Nothing flashes.
- **Buttons:** 48 px minimum height. Primary = gold fill with dark text; secondary = outline; danger (demolish) = coral outline. Pressed state darkens 10%.

#### 6.9 Components (build once, use everywhere)

| ID | Component | Used in |
|---|---|---|
| U1 | **Stepper** [−] 4 [+] with capacity text | People jobs, stock limits, route keep/up-to |
| U2 | **State bar** (stacked: working / walking / waiting) + reason line | People jobs, building card, Facts |
| U3 | **Goods chip** (icon + number, optional ▲▼) | HUD, cards, routes, stall |
| U4 | **Price pill** (number + cheap/fair/high dot) | Stall, routes, Chains |
| U5 | **Friendship pips** ●●○ + points | Village rows, stall header, route card |
| U6 | **Route builder** (map route mode, stop markers, dotted line with trip time) + **stop card** (load/unload slots with good picker and keep/up-to stepper) | Trade routes, later outpost supply lines |
| U7 | **Card** (title, level badge, body, action row) | Building, person, nest, find, village |
| U8 | **Sheet** (half/full, drag handle, title, segmented toggle) | All bottom-bar sections |
| U9 | **Toast** (icon + one line, 4 s) | Events, arrivals, tier, winter |
| U10 | **Progress row** (label, bar, x/y) | Goal, ambitions, landmarks, fragments |
| U11 | **Checklist** (✓ ✗ rows, first blocker on top) | Claims, tiers, landmarks |
| U12 | **Map cell** (icon, owner tint, fog) | Valley and frontier map |

#### 6.10 Micro-interactions
- **Stepper:** the number ticks with a 100 ms scale bump; a person in the world visibly changes job within 1 s (camera nudges toward them if on screen).
- **Placing:** the ghost snaps with a soft click; the walk-time tag updates live; valid = green outline, invalid = coral with the reason.
- **Stock changes:** HUD chips count up and down (200 ms tween), never jump.
- **Toasts** slide down 200 ms, stay 4 s, slide up. A queue of max 3, merged when similar ("+3 newcomers today").
- **Sheets** slide 150 ms; the world dims 10% behind a full sheet, not at all behind a half sheet.
- **Selection:** a tapped thing gets a soft ring on the ground plus a lift (scale 1.03) for 150 ms.

#### 6.11 Camera (big visual win)
- **Follow cam:** perspective, FOV 38°, ~50° pitch, ~13 m from the hero. Fronts of buildings and faces of people become visible (today's near-top-down view shows mostly roofs).
- **Overview = the town map view** (owner, 2026-12-08): pinch out past the town to an orthographic top-down map. It is a working tool, not decoration. It shows, on one screen:
  - **your land** (tinted) and **unclaimed land** around it, with a small icon for what each section holds (trees, scrap, meadow, find, nest) and ＋ on claimable ones
  - **hubs**: HQ and each warehouse, with a soft ring for its ~30 s reach; land outside every ring is edged amber ("far from storage")
  - **routes** as dotted lines with a moving dot per Trader; Guard patrols (R2) as a solid line
  - **Guards on Follow me** as a small group marker with the hero
  - Tap a section → its section card (4.8). Tap a hub → its storage card. Pinch back in to return to the town at that spot.
- **Smoothness:** 0.2 s ease on zoom; the camera leads slightly in the walking direction.
- **Moments:** a gentle 1 s pan to an arrival, a new tier or a new discovery, only if the player isn't touching the screen.

#### 6.12 Screen polish list (per sheet)

| ID | Screen | Polish |
|---|---|---|
| U20 | HUD | Exactly 4 rows; season glyph tints the clock (spring green, summer gold, autumn orange, winter blue) |
| U21 | People | Job rows with role icons, U1 steppers, U2 bars; "Everyone" list with portraits (head render), trait chip, tier shield, pin |
| U22 | Build | Category strip with icons; model thumbnails (pre-rendered 128 px from the glbs); cost chips greyed when short; lock reason under locked cards |
| U23 | Placement | Ghost + one-number tag ("Round trip 23 s ●", tap for parts); a ground arrow to a better spot when one exists; Place/Rotate/Cancel strip |
| U24 | Building card | Level badge, recipe line with icons, in/out bars, operator faces, stock limit stepper, yesterday bar, Upgrade (with cost chips) |
| U25 | Trade | Route cards as sentences with the payoff line (read-out); [+ New route] opens map route mode; route lines in the world while open; village rows with pips |
| U26 | Stall | Village header with portrait + pips; two columns (they sell / they buy) of price pills |
| U27 | Valley | Full-width map (U12); segmented toggle Map / Villages / Finds / Fragments |
| U28 | Facts | Numbers / Chains / Storage; each row tappable; the wood split bar; trip times per good |
| U29 | Hero | Portrait, pack, two gear cards with icons |
| U30 | Goal card | Tier checklist (U11) + 3 ambition cards (U10), each with a swap button |
| U31 | Dawn card | One line, top, auto-hide 6 s, tap for details |
| U32 | New game | Valley type picker: 4 illustrated cards + Random; seed field (optional); starting crew preview (3 portraits with traits); **Past towns** gallery (cards with snapshot, name, days, people, land) |
| U33 | Pause / menu | Resume, Settings (sound, quality, dawn card on/off), Seed (copy), Help, Quit |

#### 6.13 Accessibility
- Every state has **icon + colour + word**, never colour alone.
- Text scaling option (100 / 115 / 130%).
- Reduced motion option: no camera moments, instant sheets.
- Left-handed option: mirror the joystick and context button.


#### 6.14 Clean UI rules (owner, 2026-12-09: "make sure the UI is cleaner")
1. **Show only what exists.** No empty rows, no locked tabs, no zero counts. A row, chip or button appears the first time it has something in it (3.1 table).
2. **One primary button per sheet.** Gold fill is used once per screen; everything else is an outline or plain text.
3. **One line per row.** If a row needs a second line, it's a card you tap into instead.
4. **Words over numbers, numbers over bars.** "Medium (9)", "high · 7", "lasts 4 days". Bars only where a fill level is the point (storage, goal, ambition progress).
5. **No numbers floating in the world** except short-lived pops (+7 coins). World icons only appear when something is not working.
6. **One highlight at a time**, never flashing, gone after 10 s.
7. **Sheets open half height**, so the world stays visible; full height only when dragged up.
8. **Max 5 items** in any list before it scrolls or groups (People shows 5 jobs; Build shows one category at a time).
9. **Icons always come with a word** the first time they appear; after that the icon may stand alone in the HUD.
10. **Nothing decorative:** no panels, frames or animations that don't carry information (owner: no decorations or festivals).

---


---

### 7 · Build plan (do in this order)

#### Section 0 · Foundation (before anything new)

| Step | What | Done when |
|---|---|---|
| **0a** | Merge `audit/valley-trade-integrity` into `prototype/v0.1`; branch `polish/valley` | Gate green on the merged line |
| **0b** | Longer year: `clock.season_days` = [6, 6, 5, 6] (~46 min, winter ~12 min) | Calendar test reads 23-day years |
| **0c** | A shortage stops growth; tier stays (tiers never drop) | Residents of an unsupplied house keep their tier; no newcomers or promotions there |
| **0d** | Night is cosmetic (nobody sleeps); lamp posts retired, refunded in old saves | Same output per day with and without night |
| **0e** | **Remove the population cap** (`workers.population_max`); add crowd LOD for people far from the camera | Growth continues past 24 while beds exist; FPS logged on the test phone at 24 / 48 / 80 people |
| **0f** | Economy retune from the economy model (Changes tab): station cycles ×8 (planks 24 s, fuel 24, metal 40, tools 48, medicine 40, farm 32, components 64, water 24; fishery removed); `workers.work_seconds` 1 → 6; L1 house keeps 4 food + 2 water | Engineers town uses 45–60% of people on gathering, making and hauling; one Gatherer fills HQ storage in 4–5 days |



---

#### Section 1 · People and gathering (the core loop)

**Goal:** you control **how many hands do what** and **where they work**. The town handles who and when.

| Step | What | Detail |
|---|---|---|
| **1a** | **Five jobs** with town totals | Gatherer · Hauler · Maker · **Trader** · Guard, plus Unassigned (who gather where stock is lowest). −/+ on each. Traders only run trade routes; Haulers only move goods in town. |
| **1b** | **Smart picking by trait** | Pressing + picks the best fit: Strong/Quick → Hauler, Handy → Maker, Trader trait → Trader, Green thumb → Maker at farms, Brave → Guard. Never asks you to pick a person. |
| **1c** | **Optional pin** | Tap a person → [Pin to building]. A pinned person never leaves; the job row shows "2 pinned". |
| **1d** | **Gather by days of cover** | Each good has "lasts N days" (stock ÷ daily use). Gatherers choose the good that runs out soonest, at the nearest non-empty node in owned land. |
| **1e** | **Camps pull Gatherers** | One Camp building (replaces woodcutter/scavenger/forager huts). N slots make up to N Gatherers work *from it*, collecting whatever is in its 12 m reach (soonest-to-run-out first); drop-off at the Camp, Haulers bring it in. Upgrading adds slots. Old saves: existing huts become Camps of the same level. |
| **1f** | **Capacity next to counts** | "Makers 6 · 5 spots (1 waiting)" · "Traders 2 · 2 route slots" |
| **1g** | **Waiting reasons per job** | Last-day bar per job: working / walking / waiting, plus the top reason in words ("Haulers: 40% waiting for input"). |
| **1h** | **Trip time per good** | Facts: "Wood trip 9 s → 22 s (forest near HQ is thin)". This is the cue to claim land or build a Camp. |
| **1i** | **Wood split bar** | Facts: "Wood · 45% planks · 30% fuel · 25% construction". You change it with staffing and stock limits. |

**Acceptance for the section:** a scripted 30-minute run where the only player actions are counts and Camp placements reaches Settlers. Each job's waiting reason is correct in fixtures.

---

#### Section 2 · UI shell

**Goal:** a one-thumb portrait UI where the world stays visible.

| Step | What |
|---|---|
| **2a** | **Bottom bar:** People · Build · Trade · Valley · Facts. Hero opens from the HP bar; ≡ menu for settings and More. Old tabs removed on Relaxed. |
| **2b** | **Sheets:** half height by default, drag up for full; the world stays visible above. |
| **2c** | **HUD of 4 rows:** clock · resources + storage + coins · HP/bag · goal row + bar. |
| **2d** | **Toasts** (one at a time, 4 s) replace HUD notice lines; the interaction pill sits above the joystick. |
| **2e** | **Context button** (bottom right): Return / Trade / Lead clearing / Place. |
| **2f** | **World icons:** role icon over heads; carried goods on backs; station icons only when not working; house shield or 🔸; route lines while trading. |
| **2g** | **Cards on tap:** building card (level, recipe, in/out bars, Makers, stock limit, pin, upgrade, yesterday bar), person card, field card, house card. |
| **2h** | **Build sheet + placement:** category strip of model cards. Tap a card and a ghost appears at the best spot; the floating tag shows one number, "Round trip 23 s ●" (tap for input / storage / export parts); a ground arrow points to a better spot if one exists. |
| **2i** | **Facts sheet:** Numbers / Chains / Storage toggles; each row tappable to its source. |
| **2j** | **Size pass:** touch ≥ 48 px, text ≥ 15 px, HUD ≤ 190 px at 540×960. |
| **2k** | **Move a building (I4):** building card → [Move] → the same placement ghost and walk tag as building. On ✓, the building appears at the new spot after a short build (one Maker visit); its stock is carried over by Haulers; cost 25% of its L1 cost. Workers keep their jobs. Cancel is free. |
| **2l** | **Town map view:** pinch out to the overview map with owned / unclaimed land, section content icons, claim ＋, hub reach rings with amber far-from-storage edges, routes and the squad marker; taps open section and hub cards (6.11). |
| **2m** | **First 10 minutes + clean UI:** progressive bottom bar and HUD (3.1 tables: Build and People at start; Valley, Trade, Facts, coins, storage meter, Guards row appear when first needed, each with a one-line "New: …" toast); goal-row teaching with one soft highlight at a time; clean UI rules 6.14 applied to every sheet. |

---

#### Section 3 · Valley and trade

| Step | What | Detail |
|---|---|---|
| **3a** | **Calm nests** | On Relaxed, nests never act, only block claims and the short road. Workers never path into danger. |
| **3b** | **Opening a village** | The hero must visit its stall once before routes or traders work with it. |
| **3c** | **Stall sheet** | Bottom half of the screen; price word + number ("Planks · high · 7"); Sell buttons only for goods you carry; no auto-gathering at stalls. |
| **3d** | **Traders run routes** | Trading post L1: 2 routes, L2: 4. Each route = 1 Trader. **Routes are drawn on the map** (Anno style): tap stops (L1: 1 village; L2: up to 2 villages, so chains like Timberhold → Ashforge → home), then set each stop's load/unload slots on its stop card. Lines bend around known nests. The Trade sheet shows each route as a one-line sentence with per-trip coins and goods plus round-trip seconds. |
| **3e** | **Arbitrage allowed** | Buying on one route and selling on another is fine. Per-unit prices and dawn restock limit it. |
| **3f** | **Friendship** | 150 points for L2, 500 for L3 (coin value traded). L2: Timberhold lumber cart (+50% Trader pack on its routes); Greenrow farm blueprint + seed stock (farms +20%); Ashforge half-price smelter + tools for sale; migrants every 4 days. L3: one price band better, optional requests, migrants every 2 days. |
| **3g** | **Requests + direction hint** | One open request per found village from Friendly (no expiry). Before any discovery, a wanderer's toast and map arrow point to the nearest village. (Caravans removed.) |
| **3h** | **Value tune** | Tools 26; Ashforge buys medicine; Timberhold buys components; L2 houses use tools and medicine every 2 days. |
| **3i** | **Expansion as the core decision** | Section card with rounded contents (wood / scrap / meadow / find / village road / nest nearby); claim cost scales +5 wood / +3 scrap per 4 owned sections; "Far from storage" flag at > ~30 s walk; warehouses act as local hubs, with the hub flow rule in 4.6 (nearest hub; each hub keeps 2 days of local need; extra drifts to HQ; shortfalls topped up; local work first); hub card. See 4.8. |

---

#### Section 4 · Randomness (every run different)

**Goal:** the same rules, a different story each time. Everything comes from the run's **seed** (shown in the menu, shareable), so it's fair and repeatable.

| Step | What | Detail |
|---|---|---|
| **4a** | **Generated valley** | **10×10 sections** (was 6×6; owner, 2026-12-08), so expansion has room in R1. Region types are shuffled by rules: the home 3×3 in the middle is always town; the rest gets a balanced mix (at least 12 forest, 12 scrap, 8 farm), spread so each direction has some of each. The 3 villages are placed randomly at least 3 sections from home and from each other. Nests: 6–9, never next to home, denser toward the edges. Finds scale with the map. River or lake: 0–1, as a new terrain feature with bridges later. |
| **4b** | **Valley type** | One per run. **The player picks it at new game, or taps Random:** **Green valley** (more forest), **Rust valley** (more scrap, fewer trees), **Orchard valley** (more food, less scrap), **Highland** (more stone later, longer walks). This changes the opening strategy. |
| **4c** | **Starting crew** | 3 survivors with random names and traits (never two of the same trait); one random starting blueprint from a small list. |
| **4d** | **Village personalities** | Each village keeps its core identity but rolls **one extra want and one extra sell** per run from a list, plus a random name from a pool (Timberhold could be "Oakhollow"). |
| **4e** | **Finds** | ~60% of outer sections, mix 25 / 20 / 35 / 20 (survivor / ruin / cache / lookout), placed by seed. |
| **4f** | **Blueprint fragments** | Drop from nests, Drifter groups and some caches. **3 fragments = a random blueprint you don't own**, shown as a 3-slot bar on the Valley sheet. |
| **4g** | **Gentle random events** | At most 1 per day, never harmful, ignorable, never expiring before the day ends. Examples: a **Wandering merchant** (one rare good for coins, today only); **Good weather** (farms +25% today); **Rain** (gathering −10%, fields regrow +1 day); **Market day at Greenrow** (their prices one band better today); a **Lost traveller** (rescue them to gain a person); **Supply crate** (a crate appears in the wilds; the first to reach it gets it); **Migrating herd** (food nodes appear in one section for 2 days). A toast + map marker. |

**Acceptance:** two different seeds give different maps, villages, crews and events; the same seed gives byte-identical results.

---

#### Section 5 · Wandering enemies (Drifters)

**Goal:** a little tension and a reason for Guards, **without ever touching your land** (C1).

| Step | What | Detail |
|---|---|---|
| **5a** | **Drifters** | Small groups (1–3) of infected that **spawn at random** in unclaimed, revealed or unrevealed wild sections, never in or next to owned land. More at night and farther from HQ. Spawn chance and group size by difficulty (Relaxed: rare, slow, max 2 groups alive; Standard: more). Seeded. |
| **5b** | **Wandering** | They drift slowly between wild sections and **turn back at your border**: owned land repels them, shown as a soft glow line when one gets close. They despawn after 1–2 days if nobody meets them. |
| **5c** | **Visible danger** | Drifters show on the map once seen (by the hero, a Trader or a Guard). Their small danger ring shows in the world. |
| **5d** | **Traders route around them** | Before each leg, a Trader's path avoids known Drifter rings (+ margin). If they're caught anyway: they **drop their load** (it stays on the ground as a pile, tappable to collect), get injured, walk home and heal overnight. No goods vanish. |
| **5e** | **Guard orders with Drifters** | **Patrol** a road or border stretch (Drifters keep away; Traders on it are never caught) and **Escort** a Trader (4.10a). Fights play themselves; Retreat is always available. |
| **5f** | **Rewards** | A defeated Drifter group drops a little scrap and sometimes a blueprint fragment. Hunting them is optional, never required. |
| **5g** | **Nests vs Drifters** | Nests are permanent blockers you choose to clear. Drifters are random wanderers that come and go. Clearing a nest also **reduces Drifter spawns** in that region. |

**Acceptance:**
- in a 120-min Relaxed run, no Drifter ever enters owned land
- every dropped load is recoverable (conservation)
- an escorted route loses ≤ half the loads of an unescorted one in a fixture with a Drifter on the road

---

#### Section 6 · The long game to Engineers

| Step | What |
|---|---|
| **6a** | **Ambitions board:** 3 cards from the 20 templates, swap any time, never expire, rewards coins or friendship. |
| **6b** | **Growth:** 1 newcomer/day (2 at Engineers) from wanderers, village migrants and rescues. |
| **6c** | **Nest card + clearing:** living count, what clearing opens (measured road saving), **strength words (small / medium / large) for nest and group, Guard and medicine steppers, a one-line predicted result** (4.10 table); damage from a failed or retreated try stays; reward = 10 scrap + fragment + 50 friendship with the nearest village. |
| **6c2** | **Guards and the squad** (4.10a): Guards job; roles Fighter / Tank / Medic / Carrier with Workshop kits; orders Home and Follow me; squad list on the hero sheet; ammo recipe. Patrol and Escort come in R2 with Drifters. |
| **6d** | **Hero as explorer:** gathers only on tap; explorer gear (boots, big pack). |
| **6f** | **Dawn card** (yesterday in one line) and season warnings ("Winter in 2 days · fuel for 4 days"). |
| **6g** | **Bot update:** the reference bot trades, sets Traders, places Camps, reaches Engineers. Targets: Settlers 15–25 min; Engineers 60–100 min; at least one route by 40 min. |

---

#### Section 7 · Pioneers: the Minecraft-like end game

**Goal:** after Engineers, the game opens into **exploration of a big random world**: new biomes, materials, outposts and landmarks. It feels like Minecraft in the *wandering into the unknown* sense; buildings stay normal Outpost buildings.

##### 7.1 Reaching Pioneers

| Step | What |
|---|---|
| **7a** | **Requirement:** 8 Engineers in supplied L3 houses + the **radio blueprint** (Ashforge Trusted, a ruin, or fragments) + build the **Radio tower** (planks 20, metal 12, components 4). |
| **7b** | **The moment:** the radio crackles, a toast reads "Someone answered. The frontier is open." The valley's outer border fades and the map zooms out. |

##### 7.2 The Frontier (20×20 ring)

| Step | What | Detail |
|---|---|---|
| **7c** | **Frontier ring** | A large **fixed ring of 20×20 sections** around the valley (owner decision), generated from the run seed and **streamed in as you explore**. Only sections near the hero and your outposts are fully loaded; the rest keep a summary (resources, finds, ownership). |
| **7d** | **Biomes** | Forest, **Rocky hills** (stone), **Clay flats** (clay), **Lake shore** (sand), **Snow peaks** (crystal, cold: no farms), **Rust plains** (scrap). Each has its own look and node types. |
| **7e** | **New raw materials** | **Stone** (quarry nodes), **clay** (clay pits), **sand** (shores), **crystal** (rare, snow peaks). |
| **7f** | **New stations** | **Quarry** (stone), **Brickworks** (2 clay + 1 fuel → 2 bricks), **Glassworks** (2 sand + 1 fuel → 1 glass), **Carpenter** (planks → furniture for L3 houses), **Crystal lab** (crystal + components → light crystals). |
| **7g** | **Frontier finds and landmarks** | Bigger finds: abandoned towns (a cache of goods + survivors), old towers (map reveal), wrecks (blueprints), and **wonders** (rare sites with a one-time reward: a big cache, several survivors, or a blueprint set). |
| **7h** | **Drifters in the frontier** | More common and in bigger groups farther out. Your land stays safe (C1). |

##### 7.3 Outposts

| Step | What | Detail |
|---|---|---|
| **7i** | **Found an outpost** | In a far frontier section, build an **Outpost camp** (needs the hero there + goods). It has its own small storage, beds and a drop-off. Your land now has two islands. |
| **7j** | **Supply lines** | Traders run routes between your HQ and outposts, just like village routes. The same map route builder. |
| **7k** | **Staffing per site** | The People sheet gets a site switch: [Main town] [Outpost: Stone hill]. Each site has its own job totals. |

##### 7.4 Landmarks and roads

| Step | What | Detail |
|---|---|---|
| **7l** | **Stone roads** | Paving with stone: +40% walk speed. Placed cell by cell like today's paving. |
| **7m** | **Bridges** | A normal 1×3 building over rivers and lake edges; opens shorter paths. |
| **7n** | **Walls** | A normal straight building piece (wood → stone → brick levels); Drifters can't cross them, so a walled frontier outpost is safe. |
| **7o** | **Landmarks** | Big multi-stage buildings with a long build and a visible milestone per stage: **Lighthouse** (reveals coast sections), **Windmill** (farms +10% nearby), **Observatory** (reveals the frontier map in a radius). |

##### 7.5 What keeps Pioneers going
- **Exploration:** the frontier never ends; each biome has finds and wonders.
- **Landmarks:** long multi-stage projects give long goals.
- **Logistics:** outposts and supply lines across distance, with Drifters on the roads.
- **Expansion:** more land, more outposts, more people, until you're satisfied.

**Acceptance for Section 7 (staged, test each):**
- 7c streams the 20×20 ring with a steady frame time on a phone (measure first, build second)
- walls stop Drifters
- landmarks conserve goods across stages and saves
- the same seed generates the same frontier

---

#### Section 8 · Finish and feel

| Step | What |
|---|---|
| **8a** | Art: village styles, traders, Drifters, frontier biomes, bridges, walls, landmarks, new icons (coin, friendship pip, price dots, pin, fragment, event). Claude's art track can supply these. |
| **8b** | Sound: soft chimes for good news; ambience per biome and season; no alarms on Relaxed. |
| **8c** | Device pass: FPS, heat and memory at 24 / 48 / 80 people + frontier streaming; quality presets. |
| **8d** | New-player test on a phone: find a village, earn a coin, run a route, explain a waiting Trader, choose to clear or avoid a nest. Fix the first confusing thing each round. |

---

#### Order at a glance

```
0 Foundation ─► 1 People & gathering ─► 2 UI shell ─► 3 Valley & trade
                                                     │
                     4 Randomness ◄──────────────────┘
                          │
                     5 Drifters ─► 6 Long game ─► 7 Pioneers (7.1 → 7.2 → 7.3 → 7.4) ─► 8 Finish
```

**Why this order:**
- the core loop and UI come before content
- randomness comes before Drifters, because spawns use the seed system
- Drifters before the long game, because Guards and escorts feed into clearings
- Pioneers last, because it builds on everything else

---


---

### 8 · Art, animation and effects

*IDs: A = art, N = animation, V = effects, U = UI. "§3" etc. means **build-plan Section 3** (section 7 of this file). Claude's art track can make the A items.*

#### 8.1 Art direction (rules every asset follows)

1. **Read at phone distance.** Every building must be recognisable from its silhouette alone at the default zoom. One tall, unique feature per building: the sawmill blade, kiln chimney, well roof, smelter stack, windmill sails.
2. **Colour has a job.**

| Role | Colour family | Used on |
|---|---|---|
| Homes | Housing red roofs | Shelter, house, village homes |
| Making | Rust roofs | All stations |
| Storage / gathering | Blue-grey roofs | Camps, warehouse |
| Trade | Cream + rust stripes | Trading post, stalls |
| Danger | Desaturated purple-grey + sickly green | Nests, Drifters (never used elsewhere) |
| Good news | Lamp yellow | Lit windows, coins |
| Nature | Leaf / sage / olive | Fields, crops |

3. **Levels look like growth:** L1 = tarp and timber, L2 = planks and a proper roof, L3 = stone or metal details and a lit window.
4. **Villages each have their own style:** Timberhold = log cabins and stacked timber; Greenrow = whitewash, thatch and gardens; Ashforge = dark stone, chimneys and embers.
5. **Budgets:** buildings ≤ 1,500 triangles, props ≤ 300, characters ≤ 2,000. One shared palette atlas. Baked AO and a soft contact shadow under everything.
6. **Seasons change the world, not just the light:** spring blossom on bushes, summer full green, autumn orange trees, winter ground tint and snow caps on roofs (a vertex-colour swap, no new models).

---

#### 8.2 Asset list

**Status:** ✓ exists · ◐ placeholder (box or stand-in) · ✗ missing.

##### Town (§0–§3)

| ID | Asset | Status | Notes |
|---|---|---|---|
| A1 | HQ L1–L3 | ◐ | HQ should grow with tiers: tent+crates → hall → hall with radio mast. Sets the town's "level" at a glance. |
| A2 | Trading post L1–L2 | ◐ box | Cream/rust awning, scales, crates; L2 adds a second counter and a cart bay |
| A4 | Clinic | ✗ | Small white building with a green cross banner (healing faster than overnight) |
| A5 | Guard post (Standard) | ✗ | Lookout tower with a flag |
| A6 | Electronics lab L1–L3 | ✗ | Antennas, cables, a glowing screen |
| A7 | Paving (stone, later) | ✓ dirt/worn/paved | Add stone road tile for §7 |
| A8 | Retire lamp post | ✓ → remove | Remove the model |
| A9 | Shelter L1 | ✓ | Add a level-up morph into house L1 (N22) |
| A10 | HQ storage piles | ✗ | Visible goods piles at HQ that grow with stock (wood stack, scrap heap, crates). Makes storage *visible* (C4). |

##### Valley (§3–§5)

| ID | Asset | Status | Notes |
|---|---|---|---|
| A11 | Timberhold: 4 cabins, sawpit, stall | ◐ boxes | Log style |
| A12 | Greenrow: 4 cottages, garden plots, stall | ◐ boxes | Whitewash, thatch |
| A13 | Ashforge: 4 stone houses, forge, stall | ◐ boxes | Dark stone, glowing forge |
| A14 | Village stall (one per style) | ◐ box | Goods on display match what they sell |
| A15 | Village traders ×3 | ◐ (one trader preset) | Recolour + hat per village: Timberhold plaid and axe, Greenrow straw hat and basket, Ashforge apron and goggles |
| A16 | Nest (3 sizes by count) | ◐ | Purple-grey mound, ribs, fungal glow; shrinks as infected fall; becomes a "cleared" scorch mark with a small flower after clearing |
| A17 | Drifter variants ×3 | ◐ (shambler) | Same rig: hunched, lanky and bulky silhouettes, same danger palette |
| A18 | Finds ×4 | ✗ | Survivor camp (bedroll + fire), ruin (broken arch + chest), cache (tarp-covered crates), lookout (small wooden tower); each with a "?" glow until found |
| A19 | Event props | ✗ | Wandering merchant cart, supply crate (parachute), herd (3 deer) |
| A20 | Valley terrain dressing | ◐ | Rocks, logs, fences, signposts at region borders; ruined road pieces for the old highway |
| A21 | River and lake + bridge | ✗ | Flat water strip with banks; bridge 1×3 |
| A22 | Border marker | ✗ | Small cairns or flags at your land's edge; the glow line Drifters turn back at |

##### Frontier and Pioneers (§7)

| ID | Asset | Notes |
|---|---|---|
| A23 | Biome kits ×6 | Forest, rocky hills, clay flats, lake shore, snow peaks, rust plains: 6–10 props each (trees, rocks, reeds, snow pines, wrecks) |
| A24 | Resource nodes | Stone outcrop, clay pit, sand patch, crystal cluster (with depleted states) |
| A25 | Stations | Quarry, brickworks, glassworks, carpenter, crystal lab (L1–L3 each) |
| A26 | Outpost camp L1–L3 | A smaller HQ with a flag in the colony colour |
| A27 | Walls ×3 | Wood, stone, brick (straight, corner, gate) |
| A28 | Radio tower | Tall lattice mast, red light on top: visible from anywhere |
| A29 | Landmarks ×3 (3 stages each) | Lighthouse, windmill, observatory; scaffolding stages included |
| A30 | Frontier finds | Abandoned town (3 ruined houses), old tower, wreck, wonders ×6 (giant tree, waterfall, crashed plane, stone circle, hot spring, old dam) |

##### Characters (§6)

| ID | Asset | Notes |
|---|---|---|
| A41 | Villager presets ×6 | Non-player villagers (2 per village) idling at their homes, so villages feel lived in |
| A42 | Hero gear visuals | Boots (different shoes), big pack (backpack_24 on the hero), no other gear |

##### Weapons (§5–§6; replaces the code-built boxes in `bootstrap_player.gd`)

Today the hero's melee and ranged weapons are boxes built in code, floating beside the hero; Guards and Drifters hold nothing. The rig already has `attack_melee`, `attack_ranged`, `hit`, `knocked_out` and a `hand_r` socket (`actor_model.gd`), and `ammo.glb` exists. Only models and attaching are missing.

| ID | Asset | Notes |
|---|---|---|
| A48 | Crowbar | Hero melee, start. Scavenged steel, rust-orange tint |
| A49 | Machete | Hero melee upgrade (workshop) |
| A50 | Fire axe | Hero melee top tier; red head, wood handle |
| A51 | Hunting rifle | Hero ranged; uses the existing ammo. Old wood stock, taped barrel |
| A52 | Pipe spear | Fighters (Guard role); a pipe with a lashed blade |
| A53 | Sheet-metal shield | Tanks; round, riveted, painted with the town's colour |
| A58 | Medic satchel | Medics; canvas bag with a green cross patch, worn at the hip |
| A59 | Carrier pack | Carriers; `backpack_24.glb` with `ammo.glb` strapped on top |

**Style:** low-poly, 150–400 triangles each, the town palette (no chrome, no black-ops look). Scavenged and handmade, matching the calm tone. Drifters stay **unarmed** (torn clothes, empty hands).

**How they are carried:**
- **In the right hand** (`hand_r` socket) only while fighting, aiming or leading a clearing.
- **On the back** otherwise (a `back` socket offset beside the pack), so working and walking people never look armed.
- Guards carry the shield on the left forearm while fighting, on the back otherwise.
- Swap hand ↔ back with a 0.3 s blend (N28).

**Code change:** `bootstrap_player.gd` `_create_equipment()` loads A48–A51 into the sockets instead of `Art.box`; `set_equipment()` keeps its current keys (`melee` / `ranged`) and picks the model by the hero's unlocked tier.

##### Trade route assets (3d)

| ID | Asset | Notes |
|---|---|---|
| A54 | Stop markers | Numbered flags 1–3 on village markers; a home marker on the Trading post |
| A55 | Trader with backpack | Trading post L1; the good on top shows what's carried |
| A56 | Hand cart | Trading post L2; +50% load |
| A57 | Donkey cart | Timberhold L2 lumber cart unlock; dust trail (V3) |

Village stalls (A11–A13) show stock as crate piles: a full pile = cheap, one crate = high.

##### Icons (U items use these)

| ID | Icons | Status |
|---|---|---|
| A44 | Goods ×11, roles ×8, facts ×9, tiers ×3 | ✓ |
| A45 | **New:** coin, friendship pip (empty/full), price dots (cheap/fair/high), pin, fragment, event, find "?", nest, Drifter, claim ＋, trader role, season ×4, camp, stock limit ⏸, storage, arrival | ✗ |
| A46 | New goods: stone, clay, sand, bricks, glass, crystal | ✗ |
| A47 | Bottom bar ×5 + hero + menu | ✗ (large, 40 px, two-tone) |

---

#### 8.3 Animation

##### What the rig has (21 clips)
idle, idle_2, walk, run, carry_idle, carry_walk, carry_run, operate, gather_chop, gather_pick, build, attack_melee, attack_ranged, throw, hit, knocked_out, get_up, sleep, cheer, walk_shamble, idle_shamble.

##### State → clip map (what plays when)

| Person state | Clip | Notes |
|---|---|---|
| Idle (waiting) | idle ↔ idle_2 every 6–12 s | Already desynced per person |
| Walking empty | walk / run by speed | Speed-matched feet (exists) |
| Walking carrying | carry_walk / carry_run | Good on the back (exists) |
| Gathering wood | gather_chop | Facing the tree |
| Gathering food/scrap | gather_pick | Crouched |
| Building | build | Facing the site |
| Operating | operate | Per-station variant (N8) |
| Trading at a stall | **trade** (new N1) | Hand over / take goods |
| Injured walking home | **limp** (new N2) | Slow walk |
| Fighting (auto) | attack_melee / attack_ranged | Auto-timed; weapon drawn from the back first (N28), stowed after |
| Knocked down | knocked_out → get_up | Then limp home |
| Arriving newcomer | walk → **wave** (new N3) at the door | |

##### New clips (N)

| ID | Clip | Use | Priority |
|---|---|---|---|
| N1 | trade (handover, 1.2 s) | Stall trades, route arrivals | High |
| N2 | limp (walk variant) | Injured | High |
| N3 | wave | Newcomers, villagers greeting the hero, Traders arriving | High |
| N4 | talk (gesture loop) | Two idle people near each other chat; villagers at stalls | Medium |
| N5 | sit (campfire) | Idle people sit at the HQ fire | Low |
| N6 | look_around (hand over eyes) | The hero entering fog or new sections; Drifters sniffing at your border before turning back | Medium |
| N7 | push_cart | Traders with the lumber cart (friendship L2) | Medium |
| N8 | operate variants: saw, hammer, stir, pump, dig | Per station: sawmill / workshop / kiln and smelter / well / farm | Medium |
| N9 | carry_heavy (two-hand box) | Building materials to sites | Low |
| N10 | retreat_run (look-back run) | Guards and hero on Retreat | Low |
| N11 | drifter_lurch, drifter_turn_back | Wandering and the border turn | Medium |

##### Life moments (cheap, big feel)

| ID | Moment | How |
|---|---|---|
| N21 | **Newcomer arrival** | The newcomer walks up the road; the nearest person waves; a name toast. |
| N22 | **Level-up morph** | The building briefly shows scaffolding (site frame), a puff of dust, then the new level. 1 s. |
| N23 | **First trade at a village** | Villagers at the stall wave; a coin pops over the stall. |
| N24 | **Winter arrival** | Snow drifts in over 5 s, roofs whiten, people put on scarves (outfit swap). |
| N25 | **Dawn** | Chimneys start smoking, doors open, people stretch (idle_2) before work. |
| N26 | **Nest cleared** | The mound collapses into a scorch mark, a flower grows; Guards cheer. |
| N27 | **Drifter turns back** | At the border it stops, looks around (N6/N11), and shuffles away: proof your land is safe. |

##### Weapon moments

| ID | Moment | What plays |
|---|---|---|
| N28 | **Draw / stow** | Back → hand when a fight or clearing starts, hand → back 1 s after it ends. 0.3 s upper-body blend over walk. |
| N29 | **Melee swing** | `attack_melee`, timed to `hero_melee_windup`; the weapon trail (V16) shows on the swing only. |
| N30 | **Rifle shot** | `attack_ranged`; a small muzzle puff (V17), a soft "pok" sound, no screen shake. Reload = a short `operate` on the rifle when the magazine is empty. |
| N31 | **Shield block** | Guards raise the shield (upper-body pose) when hit; the hit spark (V18) shows on the shield. |
| N37 | **Medic patch** | Kneel beside an injured squad member (`operate` low), a small green cross pops (V5 style); they stand and carry on. 1.5 s. |
| N38 | **Squad follow** | Loose line behind the hero; Tank in front; they stop and look around (`idle_2`) when the hero stops. |
| N32 | **Retreat** | Weapons stow at once; everyone turns and jogs home. |

##### Trade routes (map builder, 3d)

| ID | Moment | What plays |
|---|---|---|
| N33 | **Route draw** | The dotted line draws from stop to stop in 0.4 s; the trip time fades in after. |
| N34 | **At a stop** | ~1.5 s: the Trader sets crates down (`build` pose), picks new ones up (`carry_idle`); the good on the back swaps; a coin pop (V4) drifts toward the coin counter. |
| N35 | **Route paused** | The Trader sits on a crate at the Trading post (`idle_2`). |
| N36 | **Friendship level up** | A gold pip fills with a soft glow on the village marker and stall. |

##### Transition rules
- **Blend time:** 0.15 s between clips, 0.25 s into and out of carry.
- **Never pop:** a goods prop attaches at the pick-up frame and detaches at the drop-off frame.
- **Desync:** every looping clip starts at a random phase per person (exists).
- **Facing:** turn toward the target over 0.2 s before working.
- **Crowds:** beyond 30 m or 40 people, idle variations stop and look_at is skipped (performance).

---

#### 8.4 Effects (V)

| ID | Effect | Where | Cost |
|---|---|---|---|
| V1 | Chimney smoke | Kiln, smelter, houses in winter, HQ | Particles, 8 max each |
| V2 | Sawdust puff | Sawmill while working | Exists (marker fx_sawdust) |
| V3 | Dust trail | Running people, carts | 3-particle puffs |
| V4 | **Coin pop** | Sales at stalls and route arrivals: "+7" floats up | Label3D tween |
| V5 | **Goods pop** | Deliveries at storage: small icon pops (+2 🪵) | Label3D tween, max 3 at once |
| V6 | Leaves / blossom | Spring and autumn trees | Shader wiggle, no particles |
| V7 | Snow | Winter, light screen-space flakes | Cheap overlay |
| V8 | Rain | Rain event | Screen overlay + darker light |
| V9 | Embers | Ashforge forge, kiln mouth | 6 particles |
| V10 | Fog edge | Fog of war boundary: a soft moving mist | Shader on the fog plane |
| V11 | Nest glow | A pulsing fungal light | Emission pulse |
| V12 | Border glow | When a Drifter nears: a soft line on the border | Decal |
| V13 | Find sparkle | "?" finds before discovery | 4 particles |
| V15 | Build progress | Site frames fill with planks visibly (stages by %) | Model swap by progress |
| V16 | Swing trail | Melee swings only | Short ribbon, 0.15 s, pale cream; no blood ever |
| V17 | Muzzle puff | Rifle shot | 4 grey smoke particles |
| V18 | Hit spark | Hits on infected, shields | 5 particles, warm white |
| V19 | Route line | Map and world while the Trade sheet is open | Dashed decal; gold = running, grey = paused; trip-time label |

---

#### 8.5 Art/animation/effects/UI order by build section

| Master plan section | Art | Animation | Effects | UI |
|---|---|---|---|---|
| §0–§1 | A10 HQ piles | N8 operate variants, N22 level-up | V4 coin pop, V5 goods pop, V15 build progress | U1, U2, U3, U21 |
| §2 | A47 bar icons, A45 icons | — | — | U8, U9, U20, U22–U24, U28–U31, 5.3, 5.4 camera |
| §3 | A2, A11–A15 villages, stalls, traders | N1 trade, N3 wave, N23 | V9 embers | U4–U7, U25–U27 |
| §4 | A18–A21 finds, events, river | N6 look_around | V10 fog edge, V13 sparkle, V8 rain | U12, U32 |
| §3 (routes) | A54 stop markers, A55–A57 Trader packs and carts | N33–N36 | V19 | U6 route builder + stop card |
| §5 | A16 nests, A17 Drifters, A22 border, A52–A53 Guard gear | N11, N27, N10, N31 | V11, V12, V18 | — |
| §6 | A41 villagers, A42 hero gear; A48–A51 hero weapons (R1: A48 + A51 for clearings) | N2, N4, N5, N21, N24–N26, N28–N30, N32 | V1, V6, V7, V16, V17 | U10, U11 |
| §7 | A23–A30 frontier, stations, walls, landmarks | N7 cart | — | Frontier map |
| §8 | Final pass | Crowd LOD rules | Quality presets | U33, 5.6 accessibility |

---

### 9 · Reference

#### 9.1 The valley (seed 41 reference)

![Seed 41](logs/valley-seed-41.svg)

- **Map (today's code; the design moves to 10×10, step 4a):** 6×6 sections of 16 m (96 m). The town is the middle 3×3 and starts revealed. HQ is owned; walking reveals the rest. Villages, nests and resources depend on the seed; region names and types are fixed (`scripts/core/valley.gd`). Never show the developer map in the new-game guide.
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

#### 9.2 Engineering rules

- The sim owns all mutations, in 0.1 s steps. UI reads snapshots and emits existing commands.
- Keep stock, reserved stock, packs, payment and delivery distinct. Pausing, closing and opening panels never move goods.
- Any new currency source, remote transport or compulsory fight needs an owner decision.
- A save representation change needs a version bump, a migration that stages old data before replacing the live world, and a test.
- Every runtime commit: Godot 4.4.1, fresh import, `GODOT=godot tests/run_gate.sh`, visual smoke under xvfb, and a `logs/CHANGELOG.md` entry stating what ran and what is unverified.


---

### 10 · Further improvements (proposed 2026-12-08, not yet approved)

Found in the last review pass. None of these changes an owner decision. Each is marked **[P1]** (do with its section), **[P2]** (after its section) or **[P3]** (nice to have), plus the section it belongs to. Items marked **(owner)** need a yes first.

#### 10.1 Planning and control: the calm Anno feel
| ID | Improvement | Why | Section |
|---|---|---|---|
| I1 | **Planned builds** [P1]: place a building even when you can't afford it. It becomes a "planned" ghost that waits; Makers build it when goods arrive. Drag to reorder the plan queue. | You plan the town in one sitting, then watch it come true. This is the core "plan, then watch" feeling. | §2 |
| I2 | **Undo placement** [P1]: full refund until construction starts. | Mistakes cost nothing, so the game is less stressful. | §2 |
| I3 | **Copy building** [P2]: "Copy" on the building card starts placement of the same kind and level. | Fewer taps for repeat builds | §2 |
| I4 | **Move building** [P2] **(approved 2026-12-08 → step 2k, R1)**: relocate a finished building. Its stock is carried over by Haulers, and it costs 25% of L1 again. | Layout is the main strategy, so let players fix it. | §2 |
| I5 | **Map overlays** [P1]: toggle in the Valley sheet and the placement mode. **Traffic** (where people walk most: where to pave or move things), **Walk time from HQ**, **Camp reach** (circles), **Danger** (nest and Drifter rings). | Makes layout thinking visible | §2 |
| I6 | **History graphs** [P2]: a small 10-day sparkline per good in Facts | "Is it getting better?" at a glance | §2 |
| I7 | **"Why?" on any waiting icon** [P1]: one tap shows the chain ("Kiln waiting → no wood → wood trip 22 s → forest thin") and the levers (claim a forest, build a lodge, more Gatherers). Facts only, no auto-fix. | Teaches the game without a tutorial | §2 |
| I8 | **Pause is planning mode** [P1]: while paused, everything can be placed, planned, staffed and edited. Shown as "Planning (paused)". | Thinking without time pressure | §2 |

#### 10.2 Economy depth without stress
| ID | Improvement | Why | Section |
|---|---|---|---|
| I9 | **Seasonal village demand** [P2]: villages want more fuel in winter, Greenrow sells more food in autumn, and Timberhold sells more wood in spring. Shown as a season tag on the price pill. | A reason to adjust routes each season: light, predictable thinking | §3 |
| I10 | **Market mood** [P3]: each village shows "busy" or "quiet" depending on how fast it restocks | Explains price drift in one word | §3 |
| I11 | **No spoilage, ever** [P1]: write it into the rules, so no AI adds it later. | Protects the calm | §0 |
| I12 | **Route presets** [P2]: "Sell surplus" (sell anything above its keep level) and "Fetch what we lack" (buy whatever runs out soonest) as one-tap route templates | Smooth for players who don't want to tune routes | §3 |

#### 10.3 Randomness and attachment
| ID | Improvement | Why | Section |
|---|---|---|---|
| I13 | **Run modifiers** [P2] **(declined 2026-12-08)**: at a new game, optionally pick 0–2 from a list (Gentle winter, Rich soil, Busy roads, Scarce scrap, Friendly valley, Restless wilds). Or Random. | More variety per run beyond the valley type | §4 |
| I14 | **People with a line of story** [P2]: each person gets one seeded line ("Ada, former carpenter, hates the cold"), shown on the person card | You care about your people | §4 |
| I15 | **Colony journal** [P2]: an automatic timeline of firsts and milestones ("Day 3 · Ada finished the first sawmill"; "Day 18 · Timberhold became Friendly") | The sandbox gets a story you wrote by playing | §6 |
| I16 | **End-of-year card** [P2]: every ~46 min, a short summary of the year (people, goods made, trades, places found) plus journal highlights | A natural pause point; good for sessions | §6 |
| I17 | **Shareable seed + valley type** [P3]: "Try my valley: GREEN-41-RX7" | Replay and sharing | §4 |

#### 10.4 Drifter fairness
| ID | Improvement | Why | Section |
|---|---|---|---|
| I18 | **Tracks before Drifters** [P1]: a day before a group spawns in a section next to a route, footprints appear there (a map icon + a fact line) | Warning, not surprise (C7) | §5 |
| I19 | **Traders wait instead of walking into danger** [P1]: if a known Drifter sits on the road, the Trader waits at the village (or home) and says so on the route card | Small losses become rare, by design | §5 |
| I20 | **Escort shown as a pair** [P2]: the escorting Guard walks beside the Trader, with a small linked icon | Easy to read | §5 |

#### 10.5 Session flow and comfort
| ID | Improvement | Why | Section |
|---|---|---|---|
| I21 | **Autosave every dawn and on close** [P1]; "Continue" opens with the dawn card | No lost progress; a soft re-entry | §2 |
| I22 | **Optional auto-slow** [P3]: speed drops to 1× when something new happens (arrival, discovery, Drifter seen). Off by default. | Fast-forward without missing moments | §2 |
| I23 | **Signpost travel** [P2] **(declined 2026-12-08)**: late game, the hero can travel instantly between owned warehouses and outposts with a signpost (a 2 s walk animation + fade) | Long walks get tedious in a big frontier | §7 |
| I24 | **Five tips, ever** [P1]: five small contextual tips (first stall, first full storage, first route, first Drifter, first winter), each shown once, dismissible | Onboarding without a tutorial | §2 |

#### 10.6 Readability at scale
| ID | Improvement | Why | Section |
|---|---|---|---|
| I25 | **Zoom-based detail** [P1]: at far zoom, people become dots in their role colour, and buildings show only their state icon | Large towns stay readable and fast | §2 / §8 |
| I26 | **Group icons** [P2]: when several stations wait for the same thing, one grouped icon ("3 waiting for wood") | Less icon clutter | §2 |
| I27 | **Colony colour** [P3]: pick a flag colour at the start; used on HQ, outposts, your Traders' hats and border markers | Ownership at a glance | §4 |

---

### 11 · Still open for the owner

1. Crowd LOD numbers after the device test (no cap; performance only).
2. Tuning numbers the builder may set with the bot: gear costs, Trading post L2 cost, Drifter spawn rates per difficulty.
3. Route distances on the real map (the economy model assumes 150 m one way).



---

### 12 · Release scope (what ships first)

**Rule:** a release ships only when it is a complete, calm game on its own. Every cut below leaves a working game; nothing in a later release is needed to finish an earlier one.

#### 12.1 R1 · "The Valley" (first release)

**The promise:** start with 3 survivors, grow a town by staffing jobs and placing Camps, find the three villages, run trade routes, clear nests you choose to clear, and reach Engineers. About 60–100 minutes to Engineers, then free play in the same valley.

| Build section | In R1 | Moved later |
|---|---|---|
| 0 Foundation | 0a–0f, all | — |
| 1 People and gathering | 1a–1i, all (this is the game) | — |
| 2 UI shell | 2a–2h, 2j, 2k, 2l, 2m; 2i with **Numbers** and **Storage** only | 2i **Chains** view → R2 |
| 3 Valley and trade | 3a–3i, all; 3d with map-drawn routes | — |
| 4 Randomness | 4a seeded valley, 4c starting crew, 4e finds, seed in menu | 4b valley types, 4d village personalities, 4f fragments, 4g events → R2 |
| 5 Drifters | — | All of 5 → R2 (R1 has no enemies that move; nests only block) |
| 6 Long game | 6a with **10** ambition templates, 6b, 6c (reward without the fragment), 6c2 (Home and Follow me), 6f, 6g | 6d explorer gear → R2 |
| 7 Pioneers | — | All of 7 → R3 |
| 8 Finish and feel | 8b, 8c, 8d for the R1 content | 8a frontier art → R3 |

**R1 assets (only these):**
- Town: today's buildings + the Camp (3 levels), trading post L1–L2, HQ by tier (Survivors, Settlers, Engineers).
- Valley: 3 village stalls in their colours, nest models, find "?" markers, region ground tints.
- Characters: worker roles (role icon + carried good), Trader with backpack (A55) and hand cart (A56), infected (static at nests), the hero with crowbar (A48) and hunting rifle (A51), Guards with roles: spear (A52), shield (A53), medic satchel (A58), carrier pack (A59); orders Home and Follow me.
- Trade routes: stop markers (A54), route line (V19), N33–N36.
- UI: the 12 components U1–U12, icons for goods, roles, coin, friendship pips, price dots, pin, tier shields.

**R1 animations:** walk/carry/work/idle per role, the hero fight loop for clearings, building placement thud, toasts, sheet slides, HUD count-up. No life moments beyond "moved in" and "tier reached".

**Why these cuts:**
- **Drifters** are the biggest new system and the only one that can create stress. R1 proves the calm loop first.
- **Randomness extras** (types, personalities, events) multiply content and tests. The seed system goes in now so R2 adds content, not plumbing.
- **Explorer gear** is a nice reward but not needed for the loop.
- **Pioneers** is a second game's worth of work and depends on everything else.

**R1 is done when:**
1. A new player on a phone reaches Settlers in 15–25 minutes without help text beyond toasts.
2. The bot reaches Engineers in 60–100 minutes and opens a trade route by minute 40.
3. Every waiting reason shows in words; nothing flashes or alarms.
4. A 120-minute run conserves all goods and saves/loads cleanly at any point.
5. A steady frame rate on the test phone at 48 people (crowd LOD on).

#### 12.2 R2 · "Living Valley"
Drifters with Guard Patrol and Escort orders (all of 5) · valley types and village personalities (4b, 4d) · gentle events (4g) · blueprint fragments (4f) · explorer gear (6d) · Chains view (2i) · all 20 ambition templates.

**R2 is done when:** no Drifter ever enters owned land in a 120-minute Relaxed run; two seeds play clearly differently; every dropped load is recoverable.

#### 12.3 R3 · "Pioneers"
All of Section 7 (radio tower, frontier ring, biomes, new materials and stations, outposts and supply lines, stone roads, bridges, walls, landmarks) plus 8a frontier art.

**Before starting R3:** measure frontier streaming on the test phone first (7c acceptance). If the 20×20 ring can't hold a steady frame rate, ship a smaller ring (10×10) rather than delay.

#### 12.4 After Engineers: keep expanding
The game has no finish line (owner, 2026-12-08). After Engineers the goal is the same as before, only bigger: **claim more land, house more people, open more routes**, until you're happy with your town and start a new run. Decided (owner, 2026-12-08):
- **No population cap:** beds in supplied houses are the only limit.
- **A bigger valley in R1:** 10×10 sections (step 4a), so there's land to claim for a long time; nests further out guard the best land.
- **Each run stands alone:** nothing carries over. Finishing a run adds it to a **Past towns** gallery on the new-game screen: town name, valley seed, days played, people, land claimed, villages befriended, nests cleared, and a snapshot of the town. Every new run starts equal.
- **Ending a run:** Menu → [Start a new run] asks once, saves the town to Past towns, and opens the new-game screen.
# PART B · FINDINGS (EVIDENCE)

Each report is kept as written, with a **Status now** box on top. Fixes they mention are either done or folded into Part A.

## B1 · Game audit of `prototype/v0.1` (2026-12-08)

> **Status now**
> - The three economy soft-locks (winter/kiln/tier loop, tier-pause trap, storage flood) are **fixed** by patch 0011, merged on the valley line (commit `c54e66d`).
> - The readability fixes (icon resource bar, storage warning, goal ribbon, role/state icons, carried goods) are **done** by patch 0012 (`1f8dea1`).
> - Finite resource nodes (1.2) are **done** on the valley line (`gather.nodes` data: trees 10 units / 3-day regrowth, bushes 6 / 2 days, scrap piles 8, +3 a day).
> - Assigning people to a building (1.3) is **replaced** by town job totals + optional pin (A §4.2).
> - Population cap 12 (1.5) is **decided**: 24 (step 0e).
> - Caravan offers and the wagon stop (1.5) are **moot**: caravans were removed.
> - The UI table's remaining items are all in Part A's build Section 2. The night and sleep items are superseded: night is scenery only.


**Build tested:** `prototype/v0.1` at `59b4f10`, the same tree as `phase1/commander` at `abe73f5` (Phase 2 M7 plus art batches 0001–0010).
**How:** I used the full CI gate and the visual smoke test at 540×960. The reference bot ran for **120 simulated minutes** on seeds 7 and 3, which is twice the M7 baseline. I also captured real-renderer screenshots at 0, 6, 16, 24, 38 and 26 minutes, at night and in winter. Finally I read the code behind every finding.

#### Verdict

The foundations are strong:
- The sim is deterministic and data-driven, and conservation is absolute.
- Logistics are physical: every unit is carried by a person.
- About 1,360 checks across 28 suites, all green.

The game is not "good" yet, and the reason is not the systems. There were three ways the economy could lock up for good. The pacing was set by the calendar rather than by play. And the UI hid the information a player needs to understand any of it. The strategy layer is mostly there; it just can't be seen or steered.

| Area | Grade | One line |
|---|---|---|
| Strategy (decisions) | C → B with patch 0011 | Real choices exist: wood split, storage, staffing, layout. Three soft-locks and calendar pacing undercut them. |
| How everything is linked | C+ → B | The chain graph is good. Four links are wrong or missing: the winter/kiln/tier loop, storage flooding, operator targeting and resource nodes. |
| Animation | B | Locomotion, carry, operate, build, gather, sleep and hit are all wired. Carried goods, backpacks, the trader and night/sleep staging were unused. |
| Looks | B− | The new models and palette read well. The camera is almost top-down, so you see roofs, not buildings. Debug labels and grey legacy boxes cause clutter. |
| Readability / UI | D → C+ with patch 0012 | The HUD was a Phase 1 debug text panel. 6 of 10 goods were invisible, there was no storage warning and no goal. Management only works at HQ. |

#### 1. Strategy and links: what the bot exposed

##### 1.1 Total freeze after ~55 minutes (fixed in 0011)
`evidence/bot_before_120min_seed7.txt`: from minute 60 to 120 the stock is **identical**:

```
t=60 … t=110: wood 24, scrap 30, food 4, water 64, planks 58, fuel 0
storage 180/180 · gatherers 80–87% idle · kiln "no operator" 100% · every house unsupplied
```

Three locks compound:

1. **The first winter needs fuel, but fuel needs Settlers, and Settlers needs heated houses.** Winter heating starts on day 8 (minute 16). The kiln unlocked at Settlers, and a house without fuel is "not supplied", so Settlers was impossible until spring. **Settlers was 22.0 min on every seed: the first day of spring.** The M7 pacing target was being met by the calendar, not by play. GDD §11.2 describes the first winter with a kiln, before Settlers; the §6 table says the kiln unlocks at Settlers. The data followed §6.
2. **Tier pause traps the cure.** Missing supplies drop residents to Survivors, so they can't operate the station that makes the missing good. In winter nobody could make fuel. The same trap waits at Engineers: when an L2 house runs out of tools, its Engineers can no longer run the workshop or smelter.
3. **Storage floods.** A well needs no input, and the operator role picks whichever station works. So water (64) and planks (58) filled the shared 180 storage. Full storage blocks every gatherer, so food never arrives, and that unsupplies every house. The HUD showed only wood, scrap and food, so a player could not even see why.

**After 0011** (`evidence/bot_after_120min_seed7.txt`): the economy keeps moving for 120 minutes and every house stays supplied. **Settlers is reached by play at 18.0 min.**

##### 1.2 Resource nodes never run out (your question: "wood is only 3 trees")
Correct, they never disappear. `sim_world.add_resource_node()` stores only an id, kind and position, with no amount. All wood gatherers walk to one point (`Settlement.GOALS["wood"]`) and gather forever. This misses GDD §18.2/18.3: "nearest free node spot", "gather … until the node is empty", "one gatherer per node spot". It also removes a whole layer of layout strategy:
- forests getting thinner, so huts move
- claims mattering for raw resources
- desire paths that follow the work

→ **WO-06**.

##### 1.3 You can't send a person to a specific building
The `operator` role is not tied to a station. `best_operator_station()` picks the highest-weighted workable station, nearest first. The bot "wanted" an operator for fuel, but the operator went to the well instead, which flooded water. GDD §4.2 makes "tap a building → +/− workers" *the main way* to assign. It doesn't exist, and the Faction tab is 12 role dropdowns. → **WO-07, WO-08, WO-15**.

##### 1.4 After Settlers there is nothing pulling the economy
At 60–120 min, gatherers sit 55–97% idle and the hero still carries 54% of all goods (GDD target: about 15% at 1 h). Engineers needs a supplied L2 house (tools + medicine). Tools need the smelter and workshop, which only Engineers can operate. So the hero must run them by hand, and nothing in the game says so. The bot never reaches Engineers. → **WO-10**.

##### 1.5 Smaller link bugs
- **Population is hard-capped at 12** (`balance.json workers.population_max`, locked in by an m3 test). GDD §20.1 wants 15–25 at 60 min and 25–30 at Engineers. With 18 beds, wanderers still stop at 12. → **WO-11** (your decision).
- **Two caravan offers can never be bought:** Rust Road Traders sells the farm and smelter blueprints, but the starting crate already grants both. → **WO-12**.
- **The caravan wagon spot isn't reserved.** The bot built a house through the wagon (`evidence/before_storage_full_38min.png`). → **WO-13**.
- **GDD drift to fix in the doc:**
  - §5.7 has a leftover table fragment that says "Unmet needs mean slower work", which contradicts no-hunger.
  - HQ 60 (doc) vs 80 (data).
  - Warehouse 2×2 / 60 (doc) vs 1×2 / 40 (data).

#### 2. Readability and UI

Before: `evidence/before_hud_16min.png`, `before_build_tab.png`, `before_facts_tab.png`, `before_legacy_auto_tab.png`.

| Problem | Where | Fixed in |
|---|---|---|
| Top bar shows 3 of 10 goods as text, so water, planks and fuel (what fills storage) are invisible | `slice_hud.gd` stock_line | **0012**: icon chip per good, storage meter turns amber at 90% and red "FULL" |
| No goal after the opening; "Next · Set Auto policies or explore" (Phase 1) | world `_update_hud` | **0012**: "Goal · Settlers: 4/5 people in supplied houses" + progress bar; then Engineers |
| Raid/gate line always on ("Gate 100/100 · Healthy 3/3 · SAFE") | `risk_line` | **0012**: hidden while all is well |
| Day/season buried in the raid line; "OUTPOST" brand wastes the top-left | top row | **0012**: "Winter 9 ☾" clock |
| Workers labelled "R4 · W0", "R6 · S0" | `recruit.gd` | **0012**: role icon (wood/scrap/food/transporter/operator/builder…); a name tag only when injured |
| Workers carry a generic crate | `recruit.gd` | **0012**: the actual good on the back socket (carry/*.glb) |
| No in-world sign that a station is stuck | — | **0012**: state icon over stations (no operator / waiting for input / output full) |
| Desire paths are flat coloured boxes | `_refresh_path_tiles` | **0012**: path_dirt / worn / paved tile models |
| Facts don't explain storage | `facts_panel.gd` | **0012**: "Storage 180/180 — FULL: gatherers cannot drop off · most: water 64, planks 58" + stock limits |
| Management (Facts, People, Build) only at the HQ pad | `set_management` `in_safe_zone()` | WO-09 |
| Build = 8×8 grid of letter buttons ("X", "H"…) | `strategy_panel.gd` | WO-16 |
| Faction tab = 12 dropdowns, duplicate "R8" rows | `faction_panel.gd` | WO-15 |
| 7 tabs, 4 of them Phase 1 legacy (Risk, Cache, Auto, Gear) | `slice_hud.gd` | WO-14 |
| Camera nearly top-down: you see roofs, people are 20 px | `_update_camera` | WO-17 |
| Building name labels on every building, always | `_spawn_building` | WO-21 |
| Buttons 40 px (spec ≥ 48); 12–14 px text lines | HUD | WO-22 |

After: `evidence/after_hud_16min.png`, `after_hud_26min.png`.

#### 3. Animation
Already good (from the art track): feet-matched walk/run/carry_run, idle desync, gather_chop/pick, operate, build, sleep state, hit/knocked_out, shambler gait.
Missing or unused:
- carried goods (**fixed in 0012**)
- backpack tier visuals on NPCs and the hero (`carry/backpack_8…24.glb`)
- the trader NPC at the wagon (preset `trader.glb` is unused)
- `get_up` in the morning
- people sleep where they stand instead of going indoors
- the lamp pool is a flat disc instead of `props/light_pool.glb`
- lit windows glow all day

→ **WO-18, WO-19, WO-20**.

#### 4. What I'd keep exactly as is
- Determinism, conservation, physical delivery, and the strict-in-role NPC rule with a Generalist escape hatch.
- The facts-only Quartermaster (no auto-fix). Stock limits stay a player rule with a data default.
- The data/test discipline: every fix in this pack ships with a regression test, and the bot is the pacing instrument.


## B2 · Deep dive of the valley line (2026-12-08)

> **Status now**
> - 2.1 chains don't pay → **approved value tune** (tools 26; Ashforge buys medicine; Timberhold buys components), step 3h.
> - 2.2 hero is the main labourer → hero gathers **only on tap**; explorer gear (boots, big pack), step 6d.
> - 2.3 nothing new after ~40 min → friendship, ambitions, growth to 24, nest clearings, and the economy retune (step 0f), which makes Engineers take 60–100 min instead of 34.
> - 2.4 combat up front on Relaxed → calm nests (3a), bottom bar without combat tabs (2a), Drifters only in R2.
> - 2.5 opening confusion → first-session story (A §3.1) and goal row (2c).
> - UI U1–U10 → bottom bar (2a), 4-row HUD (2c), map-drawn routes (3d), stall sheet (3c), map readability (2j, U27). U10 (save failed in xvfb) still needs a device check.


**Build:** `audit/valley-trade-integrity` at `5a3151a`.
**Tests:** full gate green (37 suites) and visual smoke 75/75.
**Method:**
- reference bot for 120 simulated minutes, seed 7
- a scripted 540×960 journey: new game, every tab, all three stalls, a nest, the overview, and the town at 20 min
- a read of the price, recipe and tier data

Desktop + xvfb only; no device measurements.

#### 1. What works

- **Economy holds.** It ran 120 minutes with no freeze and every house supplied. Settlers came at 18.0 min (by play), Engineers at 34.0 min.
- **Town staffing exists:** People shows Gatherer / Hauler / Maker / Auto with −/+.
- **The goal ribbon has sub-steps.**
- **The stall panel is clear:** buy and sell rows with prices and stock.
- **The valley reads as a place:** forests, scrap fields, a visible nest with infected, fog.

#### 2. Gameplay findings

##### 2.1 Coins have little to do, and the higher chains don't pay
Using good values, the sell price at fair stock is ~1.4 × value:

| Recipe | Inputs' value | Output value | Value added |
|---|---|---|---|
| planks | 2 wood = 4 | 5 | +1 |
| metal | 2 scrap + 1 fuel = 9 | 12 | +3 |
| **tools** | 1 plank + 1 metal = 17 | **18** | **+1** (longest chain, almost no gain) |
| medicine | 2 water = 2 | 10 | +8, **but no village buys medicine** |
| components | 2 metal + 1 scrap = 26 | 35 | +9, **but no village buys components** |

The best goods to make have no buyer, and the hardest chain (tools) adds almost nothing. Coin sinks are 2 blueprints (45, 60) plus goods. → **WO PD-07** (data tune, owner OK needed).

##### 2.2 The hero is still the main labourer
The bot's hero carried **67%** of all goods. The hero auto-gathers within reach of any node ("AUTO-GATHER 2 nodes"), including while standing at a stall, so the backpack fills with wood while you're trying to trade. This contradicts "hero becomes explorer after Settlers". → **PD-05, PD-12**.

##### 2.3 Nothing new after ~40 minutes
- Engineers at 34 min, then the town plateaus: 12 people (hard cap `workers.population_max = 12`), stock steady, coins 0.
- The bot never trades, so the valley is invisible to the pacing test.
- The valley trade loop has to become the post-Engineers engine. → **PD-09** (friendship), **PD-10** (ambitions), **PD-13** (pacing, owner decision), and the bot needs a trade plan (**PD-08** acceptance).

##### 2.4 Combat is front and centre on Relaxed
New games default to Relaxed (`clock.default_difficulty`), but the player still meets combat first:
- The first guide screen offers "Nest approach (safe)".
- The HUD shows "standard · melee · Ammo 0 + 0", which is the hero's bag and weapon loadout.
- The Hero tab is a weapons and armour loadout, and the Risk and Guards tabs are always shown.
- `sim_nests.gd` has no difficulty switch, so valley nests threaten exposed travellers on every difficulty.

This conflicts with C1 and C7. → **PD-01, PD-02, PD-04**.

##### 2.5 Opening confusion
The HUD shows 12 wood in storage while the objective says "Wood 0/12" (it counts what the hero delivers by hand). → **PD-04**.

#### 3. UI findings (540×960)

| # | Finding | Card |
|---|---|---|
| U1 | **10 tabs** (People, Build, Facts, Chains, Trade, Guards, Hero, Risk, Close, …) in a 4-column grid that pushes content halfway down | PD-02 |
| U2 | **HUD is 6–8 text lines** (objective, "SAFE HQ · automatic deposit…", "standard · melee · Ammo…", "Saved locally", notices), taking a third of the screen before any panel | PD-03 |
| U3 | Goal sub-steps truncate: "2 Tools: run the smelter + workshop yourself (stand at the…" | PD-03 |
| U4 | Guide map is a 6×6 grid with ~9 px labels; the overview's region names are tiny | PD-17 |
| U5 | Build tab land grid truncates names ("Watc+", "Traini") | PD-17 |
| U6 | Trade route form is cycle buttons ("Hauler: Dov", "Village: Ashforge", "Sell: nothing", −5/+5) with no single readable intention or payoff | PD-08 |
| U7 | Stall rows for goods you don't carry still show disabled Sell buttons; no cheap/fair/high | PD-05 |
| U8 | The stall panel covers the village itself; you never see the stall you're trading at | PD-05 |
| U9 | Guards tab explains four orders and groups before you have a single Guard | PD-02 |
| U10 | "Save failed · previous file retained" appeared in the xvfb run (probably the sandboxed user dir; check on device) | PD-03 (verify only) |

#### 4. Evidence
Screenshots from the journey script are in the improvement pack (`evidence/valley/`), not committed. Bot output: `m7_report --minutes=120 --seed=7`.

```
settlers 18.0 · engineers 34.0 · people 12 · houses 8 · stations 6 · hero carry 67% · coins 0
```


## B3 · Economy model (2026-12-08)

The model is `economy/Outpost_economy_model.xlsx`. Its findings and the retune are in **A §0.1** and step **0f**. In short:
- Before: an Engineers town needed ~9% of its people; one Gatherer filled HQ storage in ~1 day; trade paid far more than anything else.
- After (stations ×8 slower, gathering 6 s per unit): ~46% of people on gathering, making and hauling (55% in winter); HQ fills in 4–5 days; trade is capped by what the town makes.
- Still to check: route distances on the real map.


---

# PART C · STATUS OF EVERY EARLIER WORK ORDER

Legend: **Done** = in the code on the valley line · **→ step** = folded into Part A's build plan · **Superseded** = replaced by a later decision · **Dropped** = removed.

## C1 · Improvement pack work orders (WO-06 … WO-27)

| WO | Title | Status now |
|---|---|---|
| WO-06 | Finite resource fields | Done (valley line); Camps steer gathering → step 1e |
| WO-07 | Assign people to a building | Superseded: town job totals + optional pin (1a, 1c) |
| WO-08 | Building card | → step 2g (U24); priority removed, stock limit only |
| WO-09 | Management anywhere | → step 2a (no management lock) |
| WO-10 | Findable Engineers path | Done (bot reached Engineers); goal card tip → 6.5 Goal card |
| WO-11 | Population cap | Decided: 24 → step 0e (confirm on a phone) |
| WO-12 | Buyable caravan offers | Superseded: caravans removed |
| WO-13 | Reserve the wagon stop | Superseded: caravans removed |
| WO-14 | Retire Phase 1 legacy UI | → step 2a (bottom bar of 5) |
| WO-15 | People panel | → step 1a / U21 (5 jobs) |
| WO-16 | Build drawer + in-world placement | → step 2h (one-number tag) |
| WO-17 | Follow camera | → A §6.11 |
| WO-18 | Trader and backpacks on show | → art A55–A57, N34 |
| WO-19 | Night and sleep staging | Superseded: night is scenery only (0d) |
| WO-20 | Night light that reads | Superseded: lamp posts removed (0d); lit windows only |
| WO-21 | Fewer floating labels | → A §6.4 (names only when selected) |
| WO-22 | Phone-size pass | → step 2j |
| WO-23 | Facts with icons and bars | → step 2i |
| WO-24 | Idle reasons | → step 1g |
| WO-25 | Combat spacing | Later: fights play themselves; Drifters in R2 |
| WO-26 | Device performance | → step 8c and 0e |
| WO-27 | GDD cleanup | Done in this file (Part A replaces the GDD for this work) |

## C2 · Valley polish cards (PD-00 … PD-23)

| Card | Title | Status now |
|---|---|---|
| PD-00 | Valley line becomes the main line | → step 0a |
| PD-01 | Calm Relaxed nests | → step 3a |
| PD-02 | Six tabs on Relaxed | Superseded: bottom bar of 5 + sheets (2a) |
| PD-03 | HUD diet, four lines | → step 2c |
| PD-04 | Calm first five minutes | → A §3.1 and step 2c |
| PD-05 | Stall panel with price words | → step 3c |
| PD-06 | Caravans become village traders | Superseded: caravans removed; wanderer gives the direction hint (3g) |
| PD-07 | Make long chains pay | Approved value tune → step 3h |
| PD-08 | Route card as one sentence + trading bot | Superseded: routes drawn on the map (3d); sentence is the read-out; trading bot → 6g |
| PD-09 | Village friendship | → step 3f (150 / 500) |
| PD-10 | Ambitions board | → step 6a (swap any time; 10 templates in R1) |
| PD-11 | Finds in the fog | → step 4e |
| PD-12 | Hero becomes explorer | → step 6d (gathers only on tap) |
| PD-13 | Pacing after Engineers | → steps 0e, 0f, 6b |
| PD-14 | Nest card + shorter road | → step 6c (strength words proposed, open item 4) |
| PD-15 | Dawn summary | → step 6f |
| PD-16 | Decorations | → step 6e (R2) |
| PD-17 | Map and label readability | → step 2j, U27 |
| PD-18 | Longer year | **Done**: commit `b2ccecf` |
| PD-19 | Shortage stops growth, tier stays | **Done**: commit `8befb06` |
| PD-20 | Night cosmetic, lamp posts removed | Written on `valley-polish`, **uncommitted and untested** |
| PD-21 | Village migrants and rescues | → step 6b |
| PD-22 | Guards as a count; hero-led clearings | → steps 5e, 6c (road patrols removed) |
| PD-23 | Explorer gear | → step 6d (boots and big pack only) |


---

# PART D · CODE AND PACK STATE

| Item | State |
|---|---|
| Main design line | `audit/valley-trade-integrity` at `5a3151a` (includes patches 0011 `c54e66d` and 0012 `1f8dea1`) |
| Working branch | `valley-polish`: `2f71770` docs, `b2ccecf` PD-18, `8befb06` PD-19; PD-20 uncommitted |
| Last full test (valley line) | Gate green, 37 suites; visual smoke 75/75; 120-min bot: Settlers 18.0, Engineers 34.0, hero carry 67%, coins 0 (before the retune in 0f) |
| Packs delivered | `Outpost_Improvement_Pack.zip` (audit, WO-06…27, patches 0011–0012, bot evidence) · `Outpost_Valley_Polish.zip` (blueprint, deep dive, PD cards, docs patch) · `Outpost_Handoff_for_AI.zip` (art and animation patches 0001–0005, bundle) · art batches 0006–0010 · Batch 0 assets |
| Superseded documents | `logs/12_VALLEY_BLUEPRINT.md`, `logs/14_DEEP_DIVE.md`, `docs/work_orders/PD-*`, the WO list, 15/16/17 design files: all folded into this file |
