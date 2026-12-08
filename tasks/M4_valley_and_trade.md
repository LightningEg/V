# M4 · Valley and trade

This milestone covers the coin and route loop, calm nests and land claims. It follows master §7 Section 3, §4.8, §4.9 and §4.10 (Relaxed rules), with the trims in `logs/13` §2:
- route cards plus a read-only map line (drawing routes on the map moves to R2)
- nearest-hub only (no hub balancing).

Mockups: `Trade.png`, `Route.png`, `Stall.png`, `Valley.png`.

**What exists today (verify before relying on it):**
- three settlements with stalls, a `found()` state set by the fog, and prices that drift with stock (`scripts/sim/sim_neighbors.gd`, `data/neighbors.json`)
- Trading post slots (`trade_slots`)
- per-worker trade routes on Haulers: `route_def = {trade, sell, sell_above, buy, buy_below}`, run through `sim_job_board.trade_job` / `trade_buy_job`
- a Trade tab (`trade_panel.gd`, `routes_panel.gd`)
- caravans (`sim_caravans.gd`, `data/caravans.json`)
- nests that hit exposed travellers (`sim_nests.gd`), and guard groups (`sim_groups.gd`).

---

### M4-01 · Calm nests on Relaxed
Size: M · Depends on: M0-01 · Master: 3a, §4.10, C1 · Save change: no

**Do:**
- On Relaxed, nests never attack, never chase and never grow. They only block claims in their section and the short road past them.
- Worker and Trader paths avoid nest danger rings (`danger_at`, `route_danger`). A safe, longer road must always exist.
- The hero can still walk in. Fighting happens only when the hero leads a clearing (M5-03) or attacks on purpose.
- Standard and Challenge keep today's behaviour.

**Acceptance:**
- In a 120-minute Relaxed run, no worker takes damage from a nest.
- A route with a nest on the short road takes the long road.
- Standard behaviour is unchanged (existing phaseD tests stay green).

---

### M4-02 · A village opens on the hero's first visit
Size: S · Depends on: — · Master: 3b, §4.9 · Save change: **yes** (if a new field is needed)

**Do:**
- Being found in the fog makes a village visible. A village is **opened** only once the hero has stood at its stall.
- Routes, requests and friendship only work with opened villages. Today `route_problem` only checks `found()`.
- When migrating an old save, treat every village the save has already traded with as opened.

**Acceptance:**
- A route to a found but unopened village is refused with "Visit the stall first."
- After the hero visits the stall, the route is accepted.

---

### M4-03 · Stall sheet with price words (U4, U26)
Size: M · Depends on: M2-02, M4-02 · Master: 3c, §4.9, U26 · Save change: no

**Where:** `trade_panel.gd`

**Do:**
- Opens as a half sheet when the hero is at a stall (through the context button "Trade").
- Header: village name, portrait placeholder, friendship pips (pips arrive in M4-07; hide them until then).
- Two columns of price pills: *They sell* and *They buy*. Each pill reads like "Planks · high · 7". Price bands: below 0.85 × base is cheap, 0.85–1.15 is fair, above 1.15 is high.
- Sell buttons appear only for goods the hero carries. No auto-gathering at stalls.

**Acceptance:**
- The band function is tested at its thresholds.
- Sell buttons are hidden for goods not carried.
- The sheet opens from the context button.

---

### M4-04 · The Trader job runs routes owned by the Trading post
Size: L — split into a and b · Depends on: M1-01, M4-02 · Master: 3d, §4.9 · Save change: **yes**

**M4-04a (sim):**
- Routes become objects in `sim_neighbors`, no longer per-worker data. A route is `{id, stops:[{village|home, load:[{good, up_to}], unload:[{good, keep}]}], trader_id}`.
- Trading post L1 holds 2 routes with 1 village stop each. L2 holds 4 routes with up to 2 village stops, chained (e.g. home → Timberhold → Ashforge → home).
- Each route has one Trader. A Trader on a route walks the stops in order, sells what is set to unload, buys what is set to load, and comes home.
- The Trader trait gives +5% on that person's sales and −5% on their buys.
- Haulers never leave town.
- Migrate each old Hauler `route_def` into a one-stop route, and move that worker to the Trader job.

**M4-04b (read-out):**
- Each route reports a one-line sentence, e.g. "Home → Greenrow: sell planks above 10, buy food up to 40".
- It also reports per-trip coins and goods, and the round-trip seconds, measured over the last 3 trips.

**Acceptance:**
- A one-stop and a two-stop route both complete trips and conserve coins and goods.
- A Trader with the trait gets +5% (numeric test).
- A route without a Trader shows "no Trader".
- An old save with a Hauler route loads as a Trader route.
- Haulers never leave owned land.

**Don't:** let Traders path through nest rings (reuse the M4-01 pathing).

---

### M4-05 · Route cards (U6-lite, U25)
Size: M · Depends on: M4-04, M2-02 · Master: 3d, U25 · Save change: no

**Do:**
- In the Trade sheet:
  - one card per route, showing the sentence, the payoff line and the round trip
  - [+ New route] opens a stop picker: a list of opened villages, the first stop, and an optional second stop on L2
  - a stop card per stop, with load and unload slots: a good picker plus a keep / up-to stepper (U1)
  - a Trader count stepper.
- Tapping a route card shows that Trader in the world.

**Acceptance:**
- A UI test builds a two-stop route through the cards and the sim receives it.
- Invalid choices show the reason line from the sim.

---

### M4-06 · Route line on the map (read-only)
Size: S · Depends on: M4-04 · Master: 3d, §6.4 · Save change: no

**Do:**
- Draw a dotted line along the Trader's real path, with a moving dot for the Trader. It shows while the Trade sheet is open or the Trader is selected.
- The line bends around known nests, because it is the real path.
- It also shows in the overview camera.

**Acceptance:**
- A look test confirms the line points follow the path (not a straight line) when a nest is in the way.

---

### M4-07 · Friendship 150 / 500
Size: M · Depends on: M4-04 · Master: 3f, §4.9 · Save change: **yes**

**Do:**
- Friendship points equal the coin value traded with that village, counting the hero, Traders and requests.
- Levels:
  - Known (0)
  - Friendly (150): Timberhold gives the lumber cart (+50% Trader pack on its routes); Greenrow gives the farm blueprint and seed stock (farms +20%); Ashforge gives the smelter blueprint at half price and puts tools on sale; migrants start every 4 days (wired in M5-02).
  - Trusted (500): prices one band better; migrants every 2 days.
- Show pips (U5) and points on village rows, the stall header and route cards.
- Raise a toast when a level is reached.

**Acceptance:**
- Points accrue per trade, by coin value.
- Each unlock applies exactly once.
- Save and load keep the points.

---

### M4-08 · Remove caravans
Size: M · Depends on: M4-07 · Master: §2 (caravans removed), 3g · Save change: **yes**

**Where:**
- `scripts/sim/sim_caravans.gd`, `data/caravans.json`
- caravan code in `sim_world.gd`, `sim_commands.gd`, `settlement.gd` (the WO-13 wagon reserve), `autonomy.gd`, `reference_bot.gd`, `strategy_panel.gd`, `chains_panel.gd`, `trade_panel.gd`, `content.gd`

**Do:**
- Delete caravan sim, data and UI.
- The farm and smelter blueprints now come from friendship (M4-07). The starting crate stays as master §3 describes; check `content.gd`.
- Migration: drop caravan state. Any goods in a caravan trade are returned to storage. Free the wagon cells.
- Remove or update the caravan tests (WO-12, WO-13) and name them in the commit message.

**Acceptance:**
- `grep -ri caravan scripts data` is empty, apart from migration code.
- An old save that has a caravan present loads with goods conserved.
- The gate is green.

---

### M4-09 · Requests and the wanderer's direction hint
Size: S · Depends on: M4-07, M4-08 · Master: 3g, §4.9 · Save change: **yes**

**Do:**
- Each Friendly village has one open request at a time, with no expiry, e.g. "Greenrow would love 10 planks: +40 friendship, +30 coins". It is fulfilled by the hero at the stall or by a Trader unloading there. A new request appears at the next dawn.
- Before the first village is opened, a wanderer arriving at HQ gives a direction hint, e.g. "I came from the east. Farmers live there.", as a toast plus a soft arrow on the Valley map pointing to the nearest unopened village.

**Acceptance:**
- A request is completed once, atomically.
- The hint points at the nearest unopened village (seeded fixture).

---

### M4-10 · Value tune
Size: S · Depends on: M4-04 · Master: 3h, §4.4 · Save change: no

**Do:**
- Tools value 18 → 26.
- Ashforge buys medicine; Timberhold buys components (`data/neighbors.json`, `data/goods.json`).
- L2 houses use tools 1 and medicine 1 every 2 days (`houses.*` data; check what the data says today).
- Add a data test for the rule: every output is worth at least its inputs + 1, and every craftable good has a buyer or a local use.

**Acceptance:** the data test passes and the gate is green.

---

### M4-11 · Section card and growing claim cost
Size: M · Depends on: M2-02 · Master: 3i, §4.8, U11 · Save change: no

**Do:**
- Tapping a revealed section on the Valley map opens a section card. It shows:
  - rounded contents, e.g. "Pine forest · ~120 wood · regrows", "Scrap field · 6 piles", "Meadow", plus any find, the road toward a village, or a nearby nest
  - the claim cost
  - a checklist with the first blocker on top
  - "Far from storage: goods will be slow" if the section is more than ~30 s walk from the nearest hub.
- Claim cost: 30 wood + 20 scrap + 6 food, plus 5 wood and 3 scrap for every 4 sections owned (so the 13th claim costs 45 wood, 29 scrap, 6 food).

**Acceptance:**
- Cost formula tested at 1, 4, 8 and 13 sections owned.
- The far flag is computed from path time.
- Checklist order is tested.

---

### M4-12 · Nearest hub
Size: M · Depends on: M1-07, M4-11 · Master: §4.6 rule 1 only (R1 trim) · Save change: no

**Do:**
- HQ and every warehouse/depot is a hub.
- Every Camp, station, house and Trading post drops off at, and picks up from, its nearest hub by walk time. Today goods may route through HQ; verify in `holder_with_room` and `station_dropoff`.
- If the nearest hub is full or lacks the good, fall back to the next nearest.
- The storage limit stays one shared number.
- The hub card shows what the hub holds and which buildings use it.

**Acceptance:**
- A Camp next to a far warehouse delivers there, not to HQ.
- When that warehouse is full, the fallback works.
- Conservation holds.

**Don't:** add the 2-day local-need balancing. It is R2.
