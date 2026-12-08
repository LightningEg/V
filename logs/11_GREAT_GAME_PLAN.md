# Game plan: from sandbox to a great game (draft for owner decision)

Written 2026-12-08 after the owner asked for a bigger map and said the refinement list "does not
scream great game". Nothing here is implemented. It respects the project rules (voluntary danger,
no offline loss, no passive decay, finite capacities, real worker trips) unless a decision below
says otherwise. It needs owner answers in section 7 before work starts.

## 1. Honest diagnosis

The current build is a well-tested **sandbox without a pull**. You can do things, but nothing asks
you to:
- **No destination.** There is no place you want to reach and no reason to expand beyond more storage.
- **No stakes.** Nothing you prepare for and nothing that can go wrong in an interesting way. Days and
  seasons barely matter.
- **No discovery.** The whole map is visible at once and small (48 × 48 m): the first glance shows everything.
- **Logistics without distance.** Everything is a few seconds' walk away, so placement, roads and
  hauling barely matter, even though the game is built to make them matter.
- **No ending.** There is no moment where you win and feel done.

The earlier refinement list polished what exists. A great game needs these five things added, and the
bigger map is the foundation for three of them.

## 2. The pitch

**"Reclaim the valley."** You arrive with three survivors in a small clearing in a large, ruined,
mostly unknown valley. The valley *is* the content: every region has a purpose, a resource, a danger
and a secret. Over one run (about 4–6 hours of play) you explore outward with your hero, claim land,
build production chains across real distances, prepare each year for winter, gather the parts to
restart the **old relay tower**, and defend it on the night you choose to switch it on. Then you win.
Keep playing, or start a new valley from a new seed.

What makes it good, in one line each:
- **Explore → claim → connect → prepare → triumph** gives every session a direction.
- **Distance is the puzzle.** Where you put a depot, a road or a sawmill decides how fast the town runs.
- **Danger is always your choice.** It also guards the best land and the best rewards, so taking it is tempting.
- **Winter is the yearly exam.** Being unprepared stalls you. It never wipes you.
- **Your people are characters.** You rescue them out in the valley; they are not spawned.

## 3. The three time scales (the loop)

| Scale | Length | What you do | What you get |
|---|---|---|---|
| Moment | 1–5 min | Walk out with the hero, gather, find something, place a building, solve a hauling jam | A visible result: a pile delivered, a building up, a new spot revealed |
| Session | 20–40 min | Claim and connect a region, reach a tier, get through a season | A new region, a new chain, a new person, a blueprint |
| Run | 4–6 h | Four regions of tower parts, three winters, the finale | Win screen, valley stats, new seed |

## 4. Pillars and the systems behind them

### P-A. A big valley you discover
- **Map about 4× today's area:** 96 × 96 m, a 6 × 6 grid of regions of 16 m (8 × 8 build cells each).
  Optional 9× (144 m) only if 4× feels small on a phone.
- **Fog of war:** unexplored regions are dark. The hero reveals them by walking. Workers only go where you have been.
- **Region identities** (examples): Forest, Old farm, Scrapyard, Collapsed highway, Flooded quarry,
  Radio hill, Infected hospital, Rail depot. Each has a resource, a natural chain site and one
  **landmark** to find (a ruin to salvage once, a stranded survivor, a blueprint cache, a trader camp).
- **Seeded valleys:** the region layout comes from the seed, so every run looks different, while hand-written region types keep it designed.

### P-B. Expedition and claiming (voluntary danger with a real reason)
- The best regions are **guarded by nests** (they already exist in the arena/raid code). They never attack you.
  You choose to clear one, with your hero and optional guards, and the safe retreat rules stay as they are.
  A cleared region becomes claimable and often holds the landmark.
- **Rescue survivors** at landmarks: population grows from the map, not by waiting.
- Risk scales by distance from HQ. Far regions are harder and richer.

### P-C. Logistics across real distance
- **Walk time shown in build mode** ("Sawmill: 7 s from forest, 11 s to storage").
- **Roads matter more:** path tiers already exist; on a big map they become a network you plan.
- **Outposts:** a depot or lodge in a far region is a drop-off point, and haulers keep a route between outposts and the HQ.
- **Handcart (later):** a hauler upgrade that carries more but needs a road.
- Region bonuses become visible: the claim card and build mode show "+15% wood work here".

### P-D. Seasons with stakes (within the no-passive-decay rule)
- Winter stops farms and berries and slows outdoor work. **Houses need fuel to stay supplied** in winter.
- An unsupplied house drops its people to Survivors (paused, not lost; this already exists), so production
  above Survivors stalls until spring or until you bring fuel. Nothing dies and nothing is deleted.
- Autumn becomes preparation season: stock fuel and food, finish roofs. A winter forecast in the HUD
  ("Winter in 2 days: 14/20 fuel ready") makes it a goal, not a surprise.

### P-E. A goal arc with a finale
- **The relay tower** on Radio hill needs parts from four far regions: generator, cable, antenna
  and battery, each made by a chain that uses that region.
- When the tower is built, **you choose the night to switch it on**. The signal draws a final wave
  (opt-in, as with every danger) that you defend with your guards, lamps and hero. If you lose, you
  retreat safely and can try again after repairs; if you win, the win screen shows.
- After winning: a valley summary (days, people rescued, regions, buildings), keep playing, or new valley.

### P-F. Feel and onboarding
- Sound for every action (chop, drop, build, claim). Satisfying placement. Readable feedback.
- A short guided first 15 minutes that teaches by doing: first deposit, first job, first building, first exploration.
- Phone playtest after every phase. The owner's hands-on feel decides, not the tests.

## 5. Phases (fun is validated early, the big map comes first)

| Phase | What | Why first | Done when |
|---|---|---|---|
| **A. Big valley** | 6×6 regions, fog of war, region types with landmarks, seeded layout, camera/minimap updated, resources per region | The foundation for discovery and distance | Hero can walk out, reveal regions, find a landmark; all tests pass; phone build feels smooth |
| **B. Expedition** | Nests guard regions, opt-in clearing, rescue survivors, blueprint caches, risk by distance | Gives the hero a purpose and exploring a payoff | A run has 3+ "I found something!" moments in the first hour |
| **C. Logistics** | Walk times in build mode, outposts and routes, road network, visible region bonuses | Makes the big map a puzzle instead of a chore | Moving a depot visibly speeds the town (bot measures it) |
| **D. Seasons** | Winter fuel for houses, forecast, farm/berry stop, autumn prep | Gives each year a rhythm and a test | An unprepared winter stalls; a prepared one doesn't; nothing is lost |
| **E. Tower and finale** | Tower parts chains, opt-in finale wave, win screen, new valley | Gives the run an end | Bot (or player) can win in 4–6 h |
| **F. Feel** | Sound, onboarding, juice, balance pass from playtests | Turns a working game into a good one | Owner plays a full run on the phone and wants another |

Each phase ships a phone build for the owner to play before the next phase starts.

## 6. What Phase A changes technically (honest cost)
- The map size is hard-coded in a handful of places: settlement grid (24 cells, ±24 m limit, 48 × 48 nav
  grid), save position validation (±24 m), resource generation, the bot, field art, the autonomy view and
  the camera bounds. They become one config value.
- Many tests use fixed coordinates of the current map. The starting area keeps its coordinates
  (re-centred inside the bigger valley), so most fixtures keep working. Map-edge tests are updated.
- Saves from the current build stay loadable: an old save becomes the centre of a bigger valley.
- Performance risk on Android: path grid 4× larger, about 4× more resource nodes. Mitigations:
  fog hides far regions, MultiMesh for nodes, route cache already exists. This needs a phone check.
- Estimate: Phase A is about the size of Phase 3.

## 7. Decisions for the owner
1. **Map size:** 4× area (96 m, 6×6 regions), recommended, or 9× (144 m)?
2. **Fog of war:** yes (recommended), or a fully visible big map?
3. **Winter with stakes:** "unprepared winter stalls progress, nothing lost" (recommended, within the rules),
   or real losses (that would change a project rule)?
4. **Goal theme:** the relay tower (call for rescue, recommended), restore the dam, or reach the city?
5. **Finale:** an opt-in final defense night when you switch the tower on (recommended), or a peaceful finish?
6. **Order:** Phase A first (recommended), or something else first?
