# Trade as a game of its own, and fewer goods: the figures (2026-12-28)
**A plan with measurements, nothing here is built.** Owner: "heavily limit our numbers, make getting one metal worth it make 10 woods worth it / So that trading becimes an actual thing"; "having a run whwre i dumo all in wood branch trading is essential"; then "u cannot make me depend on them to buy something and it is a hassle to buy due to bottlenecks or bad UI like no control". Arbitrage stays out. Belongs to [20](20_DEPTH_AUDIT.md) §1 and replaces its first ideas where they differ.

## What is wrong today (measured, desktop, headless, made-up towns, no attacks)
**Buying** with 100,000 coins at all times, any price, no floor, 10 minutes (5 days of 120 s), seed 1:

| Good | Post level 2, 2 villages | Post level 5, all 6 villages | Of that in the first 2 minutes |
|---|---|---|---|
| Metal | 26 | 238 (seed 2: 238) | 14 / 78 |
| Bricks | 0 | 32 | – / 16 |
| Tools | 10 | 20 | 6 / 12 |
| Food | 0 | 88 | – / 40 |

The first load comes after 12 to 15 s, so the road is not the bottleneck: **the villages are empty.** Ashforge makes 3 metal a day. No village sells steel, bread, cloth, clothes or furniture.

**Selling.** Nobody buys wood, stone or flax (unless a village happens to love it): with endless wood 0 were sold in 10 minutes. So a run on raw wood cannot live from trade.

**Prices.** Work behind a good (raw 10 s, cheapest recipe) against selling at 0.7 and buying at 1.0: one metal by way of planks costs 72 s of work, made at home 31 to 44 s. **Trading costs about twice the work of doing it yourself.** Coins per minute of work also differ from 12 (wood) to 26 (powder).

**Abundance** is not there from the start. What a town makes above 40 of each good in 10 minutes: 6 lands and 14 people 87, 12 lands and 32 people 7,600 to 8,600, 28 lands and 48 people 15,800. The multipliers of machines and lands do it, not the size of the numbers. Dividing everything by ten would change nothing.

**Paying with coins** at once ("Buy for N") exists for skills, gear and Guards, not for buildings, and for skills only up to half of the price.

## The model
40 steps, each 12% dearer than the last, a town that gets 10% better with each; needs drawn at random over four branches; each step puts one level into a branch (all into one, or by turns); a price that climbs with what was traded lately and falls back by half in a minute; 200 draws. Time needed, an even town without trade = 1.00:

| | All in, no trade | All in, with trade |
|---|---|---|
| Today's exchange (2.33 work for 1), +25% a level | 1.46 | 1.13 |
| 1.43 for 1 | 1.46 | 0.92 |
| **1.2 for 1** | 1.46 | **0.84** |
| **1.1 for 1** | 1.46 | **0.81** |

So today going all in is a loss even with trade. At 1.1 to 1.2 it is about a fifth faster than an even town, and without any trade it still gets there, half as slow again. With villages twice as big it becomes too strong. The wait for the next step stays about a minute (48 to 62 s) when prices grow 12% and the town 10%; at 16% it grows to three minutes. The model is small: no walking, no stores, no people who eat. It sets the direction, the game has to confirm it.

## The rules that follow
1. **Never needed.** Everything can be made at home, in every run. Trade is the faster way, not the only one.
2. **Never sold out.** No village stock when buying. The price climbs with each unit and falls back within a minute or two.
3. **Buying is one tap or none.** Traders carry goods out and bring back what lies below its floor (real people, real roads). Coins pay for what is short, at once, wherever a price is shown, buildings too.
4. **Every raw good has a buyer in every run.**
5. **Prices from work:** a good is worth the work in it, the same for every branch. Work traded for work: 1.2 to 1, down to 1.1 with friends and fame.
6. **About one worthwhile thing a minute, from the first minute to the last.** Costs up 12% a step, the town 10%: the multipliers of lands and machines have to come down, the start stays as it is.
7. **10 wood for 1 metal:** more work into metal. By list price it is nearly so today (4 and 24 coins), only that nobody buys the wood.
8. **One branch or many:** each level of a branch +25% without an end. Nothing is forbidden.

## The page
Owner, on the first drawing: "Relook at ui / I want celing and floor to set up". So **one bar for each good, with a floor and a ceiling**, replaces Sell, Buy and "Always have":
- Below the floor **Traders bring it**, by themselves, up to the floor (owner: "Traders bring me goods i want auto"). Above the ceiling Traders sell it. Between them nothing happens.
- Floor off = never buy. Ceiling off = never sell. No other switches, no choice of price.
- The bar shows floor, ceiling and what is there; one word says what happens now ("Buying 3", "Selling 25", "Fine"). A tap opens − and + for both; Auto gives the numbers back to the game.
- **Buy by hand** (owner: "i also can buy u ahow me quotes from diff villages"): how many, then one line for each village that sells it with the price of one, the sum and how long until it is here, cheapest first; a Trader brings it. The last line is "Right now": no waiting, the dearest. So nothing is ever stuck on a road or a busy Trader.
- "Coins never spent" stands below the list. Three tabs: Goods, Contracts, Villages.
- What changes: floors and ceilings exist (`sim_shelf.gd`, set in Storage, as a share of the stores). Today the floor only keeps Traders from selling; it would now buy as well. An automatic floor must not spend coins on goods nobody asked for: buying starts only where the player set a floor.

## Order
1. Buying: coins for what is short in every price, never sold out, "Always have". Buyers for every raw good.
2. The page.
3. Prices from work, then the multipliers; new runs only. Economy runs before and after.
4. Fame, contracts, gifts of villages ([20](20_DEPTH_AUDIT.md)).

**Open for the owner:** step 3 makes late towns poorer than today.
