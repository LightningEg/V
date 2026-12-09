> **Superseded (2026-12-08)** by [`design/outpost_pack/OUTPOST_MASTER.md`](design/outpost_pack/OUTPOST_MASTER.md) and [`logs/13_R1_EXECUTION_PLAN.md`](logs/13_R1_EXECUTION_PLAN.md) where they disagree. Keep this file for history and detail only.

# Project Outpost — Design Direction: Pressure, Time and Endgame

> **SUPERSEDED** by [GAME_DESIGN_DOCUMENT.md](GAME_DESIGN_DOCUMENT.md) (v2.0, complete). Kept for history and reasoning only; where they differ, the GDD wins.

> **Note:** `GAME_BLUEPRINT.md` (FINAL PLAN v1.0) is authoritative. This document gives the detailed reasoning for pressure, time and endgame. Where they differ, the blueprint wins: the game is an endless sandbox with the Beacon as a milestone; the Last Stronghold-style hero is always player-controlled; currency is barter.

Status: proposed by the AI design partner. The owner delegated the pressure design ("do what you think is best"), decided **no offline simulation**, and left the endgame open. This document is the reference for Phase 2+ work. Phase 1 (`SONNET_PROMPT_PHASE1.md`) only needs to leave room for it.

---

## 1. Design goal

**Owner directive (overrides anything below): the game's sole purpose is stress-free fun, and it should practically play itself.** Pressure exists only as *interesting problems to optimize*, never as threat or anxiety. By default nothing bad happens to a player who does nothing: the settlement just grows more slowly than it could.

Good planning must be worth more than simply waiting. Pressure should come from **visible, forecastable forces the player plans around**, not from surprise punishment. The setting stays relaxing: every bad outcome is bounded and recoverable, and nothing happens while the game is closed.

Test for every pressure system: *Can the player see it coming? Can a better plan beat it? Is the worst case recoverable?* If any answer is no, redesign it.

---

## 2. Time model (owner decision: no offline progress)

- The simulation runs **only while the app is open and unpaused**. Backgrounding the app pauses it. On restore, it resumes paused (existing behavior).
- **No offline accrual and no offline loss**, ever.
- The idle-game feel comes from fast-forward instead: 1×–16× (Phase 1), plus **"run until…" orders** (until winter, until stock X, until the build finishes, until something needs me). The player can watch at high speed or let it run on a charging phone.
- All pressure clocks below count **simulated time**, so fast-forward speeds them up equally. The player can always pause to think: pausing is never punished.

---

## 3. Pressure: four layers

Ordered by importance. Layers 1–2 are the backbone; 3 adds strategic tension; 4 adds texture.

### Layer 1 — Population needs and tiers (economic pressure, Anno-style)

Survivors climb tiers by having their needs met:

| Tier | Example needs | Unlocks |
|---|---|---|
| Survivors | food, shelter | basic gathering, depot |
| Settlers | + planks-built housing, water, clinic | workshops, first production chains |
| Engineers | + tools, medicine, power | advanced buildings, expeditions |
| Pioneers | + components, fuel, morale goods | megaproject stages (§4) |

- **Unmet needs never kill anyone.** They reduce productivity (e.g. −10% to −40%) and stop growth and promotion. Pressure comes from wanting to grow, not fear of collapse.
- Each tier multiplies demand, so a design that worked at 20 workers breaks at 60. This is the main "find the bottleneck, redesign" loop.
- Workforce split: higher tiers produce better goods but won't do basic labor. That forces you to keep a balanced population, which is a real opportunity cost.

### Layer 2 — Seasons (time pressure you can plan for)

- A seasonal cycle in simulated time (tunable, e.g. 12–15 sim-minutes per year).
- **Winter:** gathering of food and wood is slower, there is heating demand (wood, later fuel), and outdoor build speed is reduced.
- **Summer:** a surplus window, the best time for expeditions and big builds.
- **Always forecast:** a timeline shows the next season, and the dashboard shows "stock will run out in X days at current consumption".
- Worst case for a bad winter: needs unmet ⇒ productivity drop and maybe injuries (treatable). No deaths from cold in normal difficulty.
- Why: it creates a rhythm (*stockpile → endure → expand*) and makes production planning matter without timers that feel arbitrary.

### Layer 3 — The Blight (strategic/military pressure, StarCraft-style)

An infected zone that slowly spreads from the map edges in simulated time. It is **map control pressure, not an attack on your home.**

- Blighted tiles block resource nodes, trade routes and claimable land. The longer you ignore it, the less of the map is available. It never enters your **core territory** (HQ plus starting section, and any section with walls).
- You push it back with military expeditions (squads with equipment and ammo), **purifier outposts** (buildings that need supply and hold ground), and scouting to reveal nests and growth fronts.
- **Frontier surges:** forecast at least one sim-minute ahead with a visible warning. Surges can hit **frontier outposts only** (never the HQ or core), under the existing loss caps: bounded building damage, at most one casualty per event, two healthy survivors always protected, recovery always possible. Guards, walls and positioning reduce or prevent losses, so planning visibly pays off.
- Strategy: invest in military early to keep the map open, or turtle and specialize. Both are viable; the map gets smaller if you turtle.

**Difficulty (owner decision: stress-free by default):**
- **Relaxed (default):** the Blight never attacks anything; it only slowly claims unowned land, and stops spreading entirely when the player isn't expanding. Combat is fully opt-in (the current "no automatic raids" rule stays). Clearing it is a satisfying optional project.
- **Standard (opt-in):** forecast surges on frontier outposts only, never the HQ or core, with the existing loss caps.
- **Challenge (opt-in):** faster spread, larger surges, same hard floors (core protected, recovery guaranteed).

### Layer 4 — Opportunity windows (choice pressure)

Timed events that expire: caravans with rare goods, survivor groups seeking shelter, salvage sites, contracts ("deliver 40 planks by next winter for a blueprint"). **Missing one costs nothing but the opportunity.** They make you keep slack capacity and judge what's worth taking (the existing field opportunities evolve into this).

---

## 3b. Automation: the mirror rule (replaces the earlier Governor idea)

**Owner decision:** there is no autopilot Governor. Automation works like this: every activity the hero can do (gathering, transporting, operating a station, building, fighting, scouting) has an NPC role that automates exactly that activity. Production and bottlenecks emerge from the player's own staffing and layout; the designer never fixes them. The **Quartermaster** only reports facts and forecasts. Once set up, the settlement runs itself because the people the player assigned keep working. No time-gating: progress comes only from work actions. See `GAME_BLUEPRINT.md` §2b–2c.

## 4. How the game ends

Recommended structure: **runs with a win condition, followed by optional endless play, and a light meta layer that adds options, not raw power.**

### Win condition: the Beacon (a megaproject)

- To win a run, build the **Beacon**, a multi-stage megaproject (e.g. 4 stages) that restores contact with the outside world.
- Each stage needs the output of a higher tier and its production chains (stage 1 planks and scrap … stage 4 components, fuel, and a cleared Blight zone for the site).
- It's the long-term goal that every system feeds into: economy, logistics, the military clearing the site, and the climb through tiers.
- Target length: about **4–8 hours** of active play at mixed speeds on Standard.
- Victory screen: a run summary (time, peak population, efficiency, Blight cleared, losses) as a score you can try to beat.

### After victory

- **Continue in endless mode** on the same map (sandbox, harder Blight waves optional), or
- **Found a new outpost:** a new seeded map with different region modifiers, starting conditions and Blight behavior.

### Meta layer: Commander Doctrines (light prestige)

- Finishing runs, or hitting milestones in them, unlocks **doctrines**: choices that add strategic options, not flat multipliers. Examples: "Logistics Corps — haulers can carry two resource types", "Militia — any worker can hold a post in a surge", "Frugal — buildings refund 75% instead of 50%".
- At the start of a run you pick 1–3 doctrines. Variety, not grind; a new run is never mandatory.
- **Scenario maps** (hand-tuned goals and constraints, e.g. "island with no scrap", "Blight from three sides") give replayability later.

### Failure

**There is no game over** under normal difficulty. The worst case is a smaller map, stalled growth and a slower Beacon. An optional "Ironman" mode could add a losable condition for players who want one.

---

## 5. Implementation order (roadmap after Phase 1)

1. **Phase 1** (in progress): sim core, hero follow-cam plus overview map, job system, worker construction. Must add: a sim **game clock with calendar** (day/season), a `difficulty` field in the sim config (default `relaxed`), and keep everything in simulated time.
2. **Phase 2 — Economy depth and stations:** production chains (planks, tools, medicine…), population tiers and needs, housing, seasons, the bottleneck/forecast dashboard, stations with operators, transporter routes, and the facts-only Quartermaster.
3. **Phase 3 — The Blight and military:** spread model, scouting, squads and expeditions, purifier outposts, frontier surges with difficulty settings, a larger map.
4. **Phase 4 — Endgame:** Beacon stages, run summary, new-outpost seeds, doctrines.
5. **Phase 5 — Content and feel:** region variety, opportunity events, art pass with CC0 low-poly assets, scenario maps.

Each phase starts with an owner review of this document.
