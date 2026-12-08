# Deep dive: gameplay and UI on the valley line (2026-12-08)

**Build:** `audit/valley-trade-integrity` at `5a3151a`.
**Tests:** full gate green (37 suites) and visual smoke 75/75.
**Method:**
- reference bot for 120 simulated minutes, seed 7
- a scripted 540×960 journey: new game, every tab, all three stalls, a nest, the overview, and the town at 20 min
- a read of the price, recipe and tier data

Desktop + xvfb only; no device measurements.

## 1. What works

- **Economy holds.** It ran 120 minutes with no freeze and every house supplied. Settlers came at 18.0 min (by play), Engineers at 34.0 min.
- **Town staffing exists:** People shows Gatherer / Hauler / Maker / Auto with −/+.
- **The goal ribbon has sub-steps.**
- **The stall panel is clear:** buy and sell rows with prices and stock.
- **The valley reads as a place:** forests, scrap fields, a visible nest with infected, fog.

## 2. Gameplay findings

### 2.1 Coins have little to do, and the higher chains don't pay
Using good values, the sell price at fair stock is ~1.4 × value:

| Recipe | Inputs' value | Output value | Value added |
|---|---|---|---|
| planks | 2 wood = 4 | 5 | +1 |
| metal | 2 scrap + 1 fuel = 9 | 12 | +3 |
| **tools** | 1 plank + 1 metal = 17 | **18** | **+1** (longest chain, almost no gain) |
| medicine | 2 water = 2 | 10 | +8, **but no village buys medicine** |
| components | 2 metal + 1 scrap = 26 | 35 | +9, **but no village buys components** |

The best goods to make have no buyer, and the hardest chain (tools) adds almost nothing. Coin sinks are 2 blueprints (45, 60) plus goods. → **WO PD-07** (data tune, owner OK needed).

### 2.2 The hero is still the main labourer
The bot's hero carried **67%** of all goods. The hero auto-gathers within reach of any node ("AUTO-GATHER 2 nodes"), including while standing at a stall, so the backpack fills with wood while you're trying to trade. This contradicts "hero becomes explorer after Settlers". → **PD-05, PD-12**.

### 2.3 Nothing new after ~40 minutes
- Engineers at 34 min, then the town plateaus: 12 people (hard cap `workers.population_max = 12`), stock steady, coins 0.
- The bot never trades, so the valley is invisible to the pacing test.
- The valley trade loop has to become the post-Engineers engine. → **PD-09** (friendship), **PD-10** (ambitions), **PD-13** (pacing, owner decision), and the bot needs a trade plan (**PD-08** acceptance).

### 2.4 Combat is front and centre on Relaxed
New games default to Relaxed (`clock.default_difficulty`), but the player still meets combat first:
- The first guide screen offers "Nest approach (safe)".
- The HUD shows "standard · melee · Ammo 0 + 0", which is the hero's bag and weapon loadout.
- The Hero tab is a weapons and armour loadout, and the Risk and Guards tabs are always shown.
- `sim_nests.gd` has no difficulty switch, so valley nests threaten exposed travellers on every difficulty.

This conflicts with C1 and C7. → **PD-01, PD-02, PD-04**.

### 2.5 Opening confusion
The HUD shows 12 wood in storage while the objective says "Wood 0/12" (it counts what the hero delivers by hand). → **PD-04**.

## 3. UI findings (540×960)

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

## 4. Evidence
Screenshots from the journey script are in the improvement pack (`evidence/valley/`), not committed. Bot output: `m7_report --minutes=120 --seed=7`.

```
settlers 18.0 · engineers 34.0 · people 12 · houses 8 · stations 6 · hero carry 67% · coins 0
```
