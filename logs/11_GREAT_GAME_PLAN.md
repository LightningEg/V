> **Superseded (2026-12-08)** by [`design/outpost_pack/OUTPOST_MASTER.md`](../design/outpost_pack/OUTPOST_MASTER.md) and [`13_R1_EXECUTION_PLAN.md`](13_R1_EXECUTION_PLAN.md) wherever they disagree. Kept as history.

# Game plan: a trading valley (draft for owner decision)

Written 2026-12-08, revised the same day after the owner described how they want to play.
Nothing below is implemented except the Risk-tab fix in section 2. It keeps the project rules
(danger only by choice, no offline loss, no passive decay, finite capacities, real trips) unless a
decision in section 8 says otherwise.

## 1. What the owner wants (cleaned up)
> I want to explore and eventually reach **other settlements** I can interact with, and set up
> **trade routes** with them. Settlements **appear at random** and each has **different traits**:
> one is great at wood, another makes weapons and asks for scrap, and so on. I want **deeper
> automation**. Today the **production chains are not clear** to me, the mechanics don't feel
> polished as a concept yet, and **combat isn't there**.

## 2. Honest diagnosis
- **Chains are invisible.** No screen shows "wood → sawmill → planks → houses". A building card shows its own buffers, but not where its goods come from, where they go, or why it is idle.
- **Chains are pointless.** Most goods have one weak use. Metal only makes tools; tools only upgrade a house. Nothing asks for more, so making more feels like nothing.
- **Combat was unreachable (fixed now).** Hero attacks, the infected nest and opt-in raids are all in the code. But the game starts on Relaxed difficulty, an earlier change (WO-14) hid the Risk tab on Relaxed, and there is no difficulty picker. **Fix in this commit:** the Risk tab shows on every difficulty. Combat is still shallow, though: there is little reason to fight and little to fight with.
- **No world beyond your walls.** There is no one to meet, sell to or buy from, apart from visiting caravans with fixed offers.

**The root cause is demand.** A production game is fun when someone wants what you make. Other settlements with traits give every chain a buyer, a price and a reason to automate.

## 3. The game in one paragraph
**Build the valley's trade network.** You start with three survivors in a big, mostly hidden valley.
Exploring reveals other settlements, each with a specialty and needs: Pinewood cuts timber and wants
tools; Ironhold forges weapons and wants scrap and fuel; Greenfield grows food and wants planks. You
trade by hand at first, then build a trading post and wagons and set up **trade routes** that run on
their own: "Every day: 20 planks to Greenfield, bring back food; sell metal above 30 to Ironhold." Your
town specialises, the routes carry the valley's economy, and the weapons you buy or make arm your guards
to clear the nests and bandit camps that block the roads to new settlements, always when you decide.
Settlements grow, change their needs, move away, and new ones appear somewhere else, so the network
keeps changing.

## 4. The loop
**Gather → Make → Trade → Grow → Explore → (fight to open the way) → repeat.**

| Scale | What you do | What you get |
|---|---|---|
| Minutes | Fix a jam, place a building, make one trade, clear a path | A visible flow starts moving |
| Session (20–40 min) | Find a settlement, open a route, add a chain step | A new buyer/seller, a new good, a new person |
| Long play (hours) | Become the valley's hub, reach every settlement, specialise your town | An ever-growing trade network (open-ended, no win screen) |

## 5. Systems

### S1. Clear production (first, small, fixes "I don't get the chains")
- **Production map:** a screen that draws every good you can make as a tree: what makes it, from what, and what uses it, with live rates ("planks +6/min, used −4/min"). Tap a good to see who wants it, including other settlements.
- **Building card in/out:** inputs on the left, outputs on the right, a live arrow, and **one clear reason** when idle ("No wood: nobody is hauling to me", "Output full: build storage or sell planks").
- **"Used for" on every good:** planks → buildings, tools, Greenfield wants it.
- **World flow:** small icons over haulers show what they carry and where it is going.

### S2. Neighbor settlements (the heart)
- **Found by exploring** the big valley (see S5). Each has:
  - **Traits** (1–2 from a list): Lumber town, Forge, Farm village, Salvagers, Fishers, Herbalists, Tinkerers, Trading hub.
  - **Offers** (what it makes cheaply) and **wants** (what it pays well for).
  - **Stock and prices** that move with supply: sell them too much wood and wood gets cheap there.
  - **Relationship level:** trading raises it and unlocks better prices, rare goods (weapons, blueprints, specialists to recruit) and requests.
  - **A life:** settlements grow and change their wants with the seasons. They are **permanent** (owner decision): placed when the valley is generated and found by exploring.
- **A currency** (owner decision): one valley coin, earned only by selling goods and spent buying them; prices move with each settlement's stock.
- **Visiting:** your hero walks there to meet them and trade by hand. That's the first, manual step.

### S3. Trade routes (deeper automation)
- **Trading post** building plus **wagons** (driven by a person). Wagons really travel the roads; travel time depends on distance and road quality.
- **Route editor:** stops (your post → Greenfield → Pinewood → back), what to load and unload at each stop, and simple rules: "sell if we have more than 30", "buy until we have 20", "only if the price is at least …".
- **Route board:** each route's last trips, what it moved and whether it is stuck (and why).
- Works together with today's haulers: haulers feed the trading post, wagons feed the world.

### S4. Combat that matters
- **A reason to fight:** nests and bandit camps sit on the roads to settlements and good regions. They **never attack** (project rule): a blocked road just waits until you choose to clear it.
- **Something to fight with:** weapons and armour as goods (made with a forge chain or bought from a Forge settlement); guards equip them; the hero gets gear and two or three abilities (dash exists, plus e.g. a heavy swing and a rally).
- **Escorts (optional):** a valuable contract can ask for an escorted wagon. You accept or decline.
- **Readable fights:** clear enemy types (fast, tough, ranged), health bars, a retreat that stays safe.

### S5. A bigger valley with fog
- About **4× today's area** (6 × 6 regions), unexplored regions dark until the hero walks there.
- Region types with a resource, a chain site and sometimes a settlement or a blocker (nest/camp).
- Layout from the seed: every valley differs.

### S6. Requests (no game goal)
- Settlements post **requests** ("Ironhold needs 40 scrap within 3 days → reward: guard armour blueprint").
  These give short goals without forced pressure: missing one only costs the reward.
- **No valley goal** (owner decision): the game is open-ended. Requests are optional short goals only.

## 6. Phases (each ends with a phone build for the owner to play)

| Phase | What | Done when |
|---|---|---|
| **0. Clarity** — *built 2026-12-08, awaiting owner play* | Production map (Chains tab with live rates), in/out building cards with one reason line, "used for", carry props (already existed), Risk tab fix | The owner can explain every chain after 10 minutes of play |
| **A. Big valley** — *built 2026-12-08, awaiting owner play* | 6×6 regions, fog, region types, seeded layout, camera/minimap, land claiming explained | Walking out and revealing regions feels good on the phone |
| **B. Settlements** — *built 2026-12-08 (3 permanent settlements, coins, carry-to-trade, blueprints), awaiting owner play* | Settlement generator with traits, offers/wants, moving prices, relationships, visits, manual barter, random appearance/departure | Meeting a new settlement is a highlight; trades change its prices |
| **C. Trade routes** — *built 2026-12-08 (Trading post slots, Haulers run one sell + one buy rule to a found village, no road risk), awaiting owner play* | Trading post, wagons, route editor with rules, route board | A town runs a 3-stop route for an hour without help, and the owner tweaks rules to improve it |
| **D. Combat** — *built 2026-12-08 (4 seeded infected nests that block their land until cleared, hero auto-fights them, guard groups without a cap: guard / follow / patrol / escort; trade Haulers at risk unless escorted), awaiting owner play* | Weapons/armour chain and trade, guard gear, hero abilities, nests and bandit camps blocking roads, escorts | Clearing a camp to reach a Forge town feels earned |
| **E. Requests** | Requests board with optional contracts from settlements (no win screen: open-ended, owner decision) | Requests give a steady stream of short, optional goals |
| **F. Feel** | Sound, onboarding, balance from playtests | The owner wants to start a second valley |

Recommended order: **0 → A → B → C → D → E → F**. Phase 0 is small and fixes the confusion now; B and C
are the core of the owner's vision; D can start earlier if combat is the priority.

## 7. Fit with the project rules
- Real trips: wagons physically travel; no remote magic trades.
- Danger only by choice: blockers never attack; escorts are optional; a route through an uncleared
  region simply doesn't run.
- No offline loss or growth: settlements, prices and routes only change while the game runs.
- Finite capacities: wagons, the post and settlement stocks are finite; a full post stops routes instead of deleting goods.
- Departing settlements never take your goods: a wagon on the way turns back.
- This is a set of **new material systems**: it needs the owner's approval (section 8).

## 8. Owner decisions (answered 2026-12-08)
- Direction "trading valley": **approved**. Order **0 → A → B → C → D → E → F**: **approved**; Phase 0 started.
- Trade: **a currency** (not barter only). Design: one valley coin; settlements buy and sell goods for coins at prices that move with their stock; coins are a finite ledger good (never minted from nothing: they come from selling goods), shown in the HUD.
- Settlements: **permanent** (they do not leave or appear at random). They are placed when the valley is generated (from the seed) and found by exploring; they grow and change what they want, but stay.
- Goal: **no game goal**: an open-ended sandbox. Phase E becomes "requests" only (optional short contracts from settlements); no win screen.
- Map: **4× today's area** (6 × 6 regions, 96 m).

## 8a. Original questions (kept for the record)
1. **Direction:** approve "trading valley" (S1–S6) as the game's core?
2. **Order:** 0 → A → B → C → D → E → F, or combat (D) earlier?
3. **Trade:** barter only (recommended, fits today), or add a valley currency?
4. **Settlements leaving and appearing at random:** yes (your idea, recommended), and how often? (Suggested: a new one every ~2 in-game weeks, one may leave each season.)
5. **Valley goal:** "hub of the valley" (routes to every settlement), "unite the valley" (max relationships), or the relay tower?
6. **Map size:** 4× today's area (recommended) or 9×?
