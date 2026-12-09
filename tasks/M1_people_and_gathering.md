# M1 · People and gathering (the core loop)

The player controls **how many hands do what** and **where gathering happens**; the town handles who and when. Master §7 Section 1, §4.2, §4.5; mockup `design/outpost_pack/mockups/png/People.png`.

**Role mapping used by every card below** (old id → new job):

| Old | New |
|---|---|
| `gatherer` | **Gatherer** |
| `transporter` doing in-town hauling | **Hauler** |
| `transporter` doing trade routes | **Trader** (the sim side of Traders lands in M4-04; until then Haulers keep running routes) |
| `operator` + `builder` | **Maker** (operates stations and builds sites) |
| `fighter` | **Guard** |
| `generalist`, or no role | **Unassigned** (gathers whatever runs out soonest; first taken when + is pressed) |

---

### M1-01 · Five jobs + Unassigned in the sim and the save
Size M · Depends M0-05 · Master 1a, §4.2 · Save change **yes**

**Goal:** the sim knows five jobs plus Unassigned; old saves migrate.

**Where:**
- `data/roles.json`
- `scripts/sim/sim_worker.gd`, `scripts/sim/sim_job_runner.gd`, `scripts/sim/sim_job_board.gd` (`generalist_choice`, `gatherer_choice`, `maker_choice`, `best_operator_station`, `best_build_site`)
- `scripts/systems/faction_economy.gd`
- `scripts/core/session_save.gd`

**Do:**
- Replace the role ids with `gatherer`, `hauler`, `maker`, `trader`, `guard` and `unassigned`.
- A Maker picks construction sites first when any wait, otherwise a station (station choice changes in M1-03).
- Until M4-04 lands, a `trader` behaves like today's route-running transporter.
- Migrate saves using the mapping table above; keep pins (`pinned_station`).
- Remove the old ids from data; UI dropdowns may break, and M1-12 replaces them. For now keep `faction_panel.gd` working with the new ids minimally.

**Acceptance:**
- Each old-role worker loads into the mapped job.
- A Maker with a waiting site builds it.
- A Maker with no site operates a station.
- Unassigned people gather.
- Conservation unchanged.
- Gate green (update tests naming old roles and list them in the commit).

**Don't:** change gathering targets or station choice here (M1-03, M1-05).

---

### M1-02 · Job totals command with trait-based picking
Size S · Depends M1-01 · Master 1a, 1b · Save change no

**Goal:** the player sets counts; the town picks the people.

**Where:** `scripts/sim/sim_commands.gd` (the `jobs` command family) and `data/roles.json` `traits`.

**Do:**
- Add `{cmd:"jobs", action:"count", job, delta:+1|-1}`.
- **+1:** take an Unassigned person first, else the person in the largest other job. Prefer a trait fit: Strong/Quick → Hauler, Handy → Maker, Trader trait → Trader, Green thumb → Maker, Brave → Guard.
- **−1:** return the worst fit to Unassigned. Never move a pinned person.
- Add the **Trader** and **Green thumb** traits to data if they are missing (Trader: +5% prices on that person's routes, applied in M4-04).
- Return `{ok, reason}`, e.g. "nobody free".

**Acceptance:**
- +1 Hauler picks the Strong person over a Handy one.
- −1 never takes a pinned person.
- Counts in the snapshot match.
- Deterministic for a seed.

---

### M1-03 · Makers go where stock is furthest below its limit; station priority removed
Size M · Depends M1-01 · Master §4.2, §4.4, §0.1 · Save change **yes** (drop priority)

**Goal:** the stock limit is the only station control.

**Where:**
- `sim_job_board.gd` (`priority_order`, `category_weight`, `building_weight`, `station_weight`, `best_operator_station`, `max_stock`)
- `sim_commands.gd` (the `set_priority_order` path)
- `data/balance.json` `jobs.default_max_stock`

**Do:**
- Score each workable station by `(limit − stock_of_output) / limit`, then by distance. Skip stations at their limit; they show "stock reached".
- Remove the priority order command, state and save field (migration drops it).
- Default limits: planks 30, water 20, fuel 30, metal 20, tools/medicine/components 10.

**Acceptance:**
- With planks 29/30 and fuel 2/30, a free Maker goes to the kiln.
- At the limit, the station state is `stock_reached` and its Maker moves on.
- Old saves with a priority order load.

**Don't:** keep priority as a hidden fallback.

---

### M1-04 · Unassigned gather where stock is lowest; "Balance for me"
Size S · Depends M1-02, M1-05 · Master §4.2 · Save change no

**Do:**
- Unassigned people use the Gatherer choice from M1-05.
- Add `{cmd:"jobs", action:"balance"}`: a one-shot split based on what the town needs now.
  - Makers = workable stations below their limit, capped by free people.
  - Haulers ≈ 1 per 3 stations + houses.
  - Traders = active routes.
  - The rest gather.
- The game never changes the split by itself.

**Acceptance:**
- Nobody is idle with Unassigned > 0 while any field is non-empty.
- Balance is deterministic and only acts when the command is sent.

---

### M1-05 · Gather by days of cover
Size M · Depends M1-01 · Master 1d, §4.5 · Save change no

**Goal:** Gatherers bring in whatever runs out soonest, from the nearest non-empty node in owned land.

**Where:** `sim_job_board.gd` (`gatherer_choice`, `gather_open`), `scripts/sim/sim_fields.gd`, `scripts/sim/sim_facts.gd`.

**Do:**
- Days of cover per raw good = stock ÷ daily use, where daily use is the measured last-day consumption (house supplies, station inputs, construction), with a minimum of 1.
- Choose the lowest cover whose field has amount > 0 within owned land; tie-break by distance.
- Expose `cover_days` per good in the facts snapshot.

**Acceptance:**
- With wood 5 days and food 1 day of cover, a free Gatherer picks food.
- An empty field is skipped.
- Valley nodes outside owned land are never chosen.

---

### M1-06 · One Camp replaces the three huts (data + migration)
Size S · Depends M1-01 · Master 1e, §4.5 · Save change **yes**

**Where:**
- `data/buildings.json` (`woodcutter_lodge`, `scavenger_hut`, `forager_hut`)
- `scripts/core/content.gd`, `scripts/systems/settlement.gd`, `scripts/ui/strategy_panel.gd`
- art: reuse the lodge model at L1–L3 until A-art arrives.

**Do:**
- Add a `camp` building: cost 8 wood; levels 1/2/3 = 1/2/3 Gatherer slots and store 20/30/40; reach 12 m.
- Migrate the three huts into Camps of the same level, keeping their stock.
- Remove the old ids.

**Acceptance:**
- Old save with a scavenger hut L2 → Camp L2 with the same stock.
- Build list shows Camp and not the huts.
- Gate green.

---

### M1-07 · Camps pull Gatherers
Size M · Depends M1-05, M1-06 · Master 1e, §4.5 · Save change no

**Goal:** you steer gathering by where you place Camps.

**Do:**
- Each Camp has N slots. Free Gatherers (nearest first) fill the slots, and while slotted they gather only nodes within the Camp's 12 m reach, still choosing by days of cover among what is in reach.
- Drop-off goes into the Camp's own store. Haulers move Camp stock to storage (it is a normal transport source).
- When the Camp store is full, its Gatherers wait with the reason "camp full".
- Gatherers not in a Camp behave as in M1-05.
- Add `camp_reach_contents(camp_id)` → counts of trees, bushes and piles, for the UI.

**Acceptance:**
- A Camp placed at a scrap field with 1 slot makes 1 Gatherer bring only scrap there.
- Haulers empty the Camp.
- Conservation over a 10-day fixture.

**Don't:** let slotted Gatherers walk to nodes outside the ring.

---

### M1-08 · Pin a person to a building (hidden extra)
Size S · Depends M1-01 · Master 1c · Save change no (existing field)

**Where:** existing WO-07 workplace pin (`{cmd:"jobs", action:"workplace"}`, `pinned_station`, `pin_problem`).

**Do:**
- Keep the pin, generalized so any building with a work spot (station, Camp) can be pinned.
- A pinned person never leaves it.
- The snapshot gives `pinned` counts per job.
- Keep existing pin tests green.

**Acceptance:**
- Pinned person stays through `balance` and count changes.
- The snapshot shows "pinned 1" under that job.

---

### M1-09 · Waiting reasons per job (last day)
Size M · Depends M1-03, M1-07 · Master 1g, §4.2 · Save change no

**Do:**
- Per worker, accumulate seconds in `working`, `walking` and `waiting:<reason>` over a rolling last in-game day.
- Reasons, from a fixed list: `target met`, `storage full`, `no free spot`, `no input`, `camp full`, `no route`, `nothing to build`.
- Aggregate per job: percentages plus the top waiting reason.
- Put it in the facts snapshot as `jobs_activity`.

**Acceptance:** fixtures that force each reason produce that top reason ("Haulers: 40% waiting for input").

---

### M1-10 · Capacity next to counts
Size S · Depends M1-03, M1-07 · Master 1f · Save change no

**Do:** the snapshot carries per-job capacity: Makers vs station spots plus open sites, Gatherers vs Camp slots (with free gathering noted), and Traders vs route slots.

**Acceptance:** "Makers 6 · 5 spots (1 waiting)" can be built from the snapshot alone (test the numbers).

---

### M1-11 · Trip time per good and the wood split (facts)
Size S · Depends M1-05 · Master 1h, 1i · Save change no

**Do:**
- Trip seconds per raw good = the median round-trip time over the last day, plus the value from 3 days ago, for comparison.
- Wood split = last-day shares of wood into planks, fuel and construction.
- Both go in the facts snapshot.

**Acceptance:**
- When the near field is emptied in a fixture, wood trip time rises and is reported.
- The split sums to 100%.

---

### M1-12 · People sheet v1 (replaces the faction panel on Relaxed)
Size M · Depends M1-02, M1-04, M1-08, M1-09, M1-10 · Master §6.5 (People), U21; mockup `People.png` · Save change no

**Goal:** the jobs are playable before the full UI shell exists.

**Where:**
- `scripts/ui/faction_panel.gd` (12 dropdowns today)
- `scripts/ui/slice_hud.gd` (tabs)

**Do:**
- One row per job: icon, name, count with − / +, capacity text (M1-10), the activity bar and top reason (M1-09), and "N pinned".
- An Unassigned row and a [Balance for me] button.
- Tap a person in an expandable list → look at them.
- Pinning goes through the person row → [Pin to building].
- The Guards row appears only once a nest has been revealed.
- Built as a plain panel now; M2-02 moves it into a sheet.

**Acceptance:**
- UI test: +/− sends the count command and the label updates.
- Touch sizes pass.
- Visual smoke capture "people" shows the five rows.

**Don't:** keep per-person role dropdowns.

---

### M1-13 · Section acceptance: counts and Camps alone reach Settlers
Size S · Depends M1-12 · Master §7 Section 1 acceptance · Save change no

**Do:**
- Add a scripted 30-minute run (sim only, seeds 1–3) whose only actions are job counts, Camp placements and the building placements needed for houses and sawmill. No hero gathering after the opening deposit.
- Update `scripts/tools/reference_bot.gd` to use counts and Camps instead of per-person roles.
- Record bot numbers in `logs/09_BOT_BASELINE.md`.

**Acceptance:** Settlers is reached within 30 min on the median seed. If it isn't, record the numbers and add a question to `STATUS.md`. **Do not retune.**

### M1-13 follow-up · Apply the owner’s production target decision

Size: S · Depends on: M1-13 · Master: §4.2 · Save change: no

- Gatherers and Unassigned choose available fields by days of cover and gather while storage has room. Directed wood, scrap and food roles honor the legacy targets.
- Verify actual gathering with zero targets, the directed stop, and the full-storage rule. Give fixtures that need quiet workers explicit directed assignments.
- Run all gate suites and record the new 30-minute counts-only results in [the bot baseline](../logs/09_BOT_BASELINE.md).
