# Trade as a game of its own, and fewer goods: the figures (2026-12-28)
**Built on 2026-12-28: buying, buyers, the page ("What is built" below). Still a plan: prices from work, smaller numbers, contracts, gifts, fame.** Owner: "heavily limit our numbers, make getting one metal worth it make 10 woods worth it / So that trading becimes an actual thing"; "having a run whwre i dumo all in wood branch trading is essential"; then "u cannot make me depend on them to buy something and it is a hassle to buy due to bottlenecks or bad UI like no control". Arbitrage stays out. Belongs to [20](20_DEPTH_AUDIT.md) §1 and replaces its first ideas where they differ.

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

## What is built
Owner: "So i can say buy at any point this item when it is below this level of number and also matches this price range or better"; "So quantity and price / Same for sell". The first drawing with a floor and a ceiling and no choice of price is replaced by this.

**Two rules for each good** (`sim_dealer.says`, `floors`, `tops`):
- **Buy** when below **N** and the price is **X or better**. **Sell** when above **N** and the price is **X or better**. Each can be off. Traders do both by themselves, unit by unit: they stop when the price leaves the range.
- What nobody touched: buying off (no coins for what nobody asked for), selling above the automatic ceiling at any price. Buying begins at 10 and "Normal". The two numbers never cross.
- **Five levels.** Selling: Very low, Low, Normal, High, Amazing. Buying: Very high, High, Normal, Low, Amazing. The last is always the best for the player. A level compares with what *that village* asks or pays on a usual day, so the word says now or later, and the coins say here or there. Against one list price a far village would always be "Amazing". Bounds: `data/trade.json` "levels".

| Share of the time (3 seeds, 60 days, nobody trading) | 1 | 2 | 3 | 4 | 5 |
|---|---|---|---|---|---|
| They ask (buying) | 1 % | 19 % | 50 % | 16 % | 14 % |
| They pay (selling) | 0 % | 30 % | 41 % | 16 % | 12 % |

- **Never sold out.** The price climbs with each unit and falls back by half in about a minute. **Every raw good has a buyer:** wood, stone, flax and sulphur were added.
- Villages begin with 30 % of what they want. With full stores every price of the first two days was "Very low".
- **Buying by hand:** how many, then one line for each village with the price of one, the level, the sum and about how long; a Trader brings it, paid at once. "Right now" has no waiting and is dearest. Without a Trading post the coins come back.
- **Coins for what is missing**, on a building site's card and in Build > Plans.
- **No arbitrage** (owner: "Donot do arbitrage"): Traders do not sell on what was bought; what the town uses comes off the bought goods first. Without this rule planks bought at 5 and sold far away at 21 made 500 coins into 1980 in six days; with it nothing. A village's order may still be filled with bought goods, and what the hero carries to a stall is the hero's own.

**The page** (`trade_goods.gd` in `routes_panel.gd`), tabs Goods and Villages: one bar for each good, yellow below the one number, green above the other, a dark mark for the store; under it both prices with their word; at the right what happens now. A tap opens the two rules and buying by hand.

**Seen in runs:** one Trader carries 8 units in 20 to 60 s. A town of ten people that has nothing but wood sold 72 in ten minutes for 690 coins, orders included. "High or better" sells little (10 to 17 planks in twelve days in a small town), because every sale lowers the price: this is the choice between much and dear.

## Order
1. Done: buying, buyers for every raw good, five levels. Coins for what is short at sites and plans, not yet in every price on screen.
2. Done: the page.
3. Prices from work, then the multipliers; new runs only. Economy runs before and after.
4. Fame, contracts, gifts of villages ([20](20_DEPTH_AUDIT.md)).

**Open for the owner:** step 3 makes late towns poorer than today.
