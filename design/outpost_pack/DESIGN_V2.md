# Project Outpost — Design V2 ("Frontier & Trade")

Owner brainstorm, December 2026. This file records every decision from the brainstorm and the
small details chosen while building it. Items marked **(detail)** were chosen during the build and
are easy to change: most are one number in a data file (named in brackets).

Design goal: **a calm town builder that mostly runs itself.** You plan the layout, set trade lists
and send expeditions. People staff themselves, carts trade by themselves, the armoury repairs by
itself. Danger only happens where you send it, and you see the odds first.

> **As built on `main` (2026-12-10).** The owner chose these changes when V2 was ported onto `main`.
> Where this file disagrees, this box wins.
> - **No carts.** Traders (people on routes, Trade sheet) do all trading by route. The Market sheet
>   (≡ → More → Market) holds the trading lists, the coin floor, escorts per route and the villages.
> - **Valley routes are safe**: Traders walk around nests. Only a stop beyond the valley (a frontier
>   village, or your own land there) is a trip away, with risk shown per route. On a bad roll **the
>   load is lost** (event + Market log) and **the Trader always walks home**. Each escort halves the
>   risk; two make it safe.
> - **Visitors walk in**: a Friendly village within 6 sections sends a visitor who walks to your
>   storage, trades by the lists, and walks back.
> - **Holdings need a route**: a holding's daily yield waits on the land (at most 3 days of it,
>   `frontier.json holding_days`) until a Trader route stops there and loads it.
> - **Fighters can die** where you send them (expeditions, escorts' wear). Nothing is lost at home.
> - Friendship is `main`'s M4-07 model (points = coins traded; Friendly 150, Trusted 500). Village
>   **growth** (levels 1-4) is separate and comes from coins paid for wanted goods.
> - The coin floor starts at **0**, so existing Traders keep buying until the player sets one.
> - Not ported yet: V2 migrants (left to M5-02, which wires `migrant_days`).

---

## 1. Your role

| Decision | Detail |
|---|---|
| You are the town planner. | You place and upgrade buildings, set trade lists, buy carts, train fighters and send expeditions. |
| **People staff themselves.** | Jobs are rebalanced at dawn, and within 2 s whenever a building, station or person is added or removed (it uses the existing "Balance for me" split). |
| Manual job counts are a hidden **Advanced** option. | People tab → **Automatic jobs: ON/OFF**. Changing any job by hand switches it OFF (Advanced); tapping it again turns it back ON. New games start ON. Headless test runs and the bare sim start OFF, so old tests are unchanged (detail: `balance.json → jobs.auto_staff_new_games`). |
| **Distance is the only layout rule.** | Shorter walks mean more output. No adjacency bonuses or puzzle rules. |
| **No hints.** | No "build X next" advice. The facts screens show numbers only. |
| Idle people are fine. | Unassigned people gather (as today). |

---

## 2. Goods and production chains (18 goods)

| Tier | Raw | Made |
|---|---|---|
| Survivors | wood, scrap, food, water | planks (sawmill), fuel (kiln), ammo (ammo bench) |
| Settlers | **stone** (quarry, hills land), **flax** (flax field, meadow land) | metal, tools, medicine, **cloth** (loom), **bread** (bakery), **gun parts** (gunsmith) |
| Engineers | — | **bricks** (brickworks), **clothes** (tailor), components |

New recipes (data/recipes.json):

| Good | Building | In → out | Cycle | Unlock |
|---|---|---|---|---|
| stone | Quarry (hills only) | nothing → 1 | 30 s | Settlers |
| flax | Flax field (meadow only) | 1 water → 2 | 32 s | Settlers |
| cloth | Loom | 2 flax → 1 | 36 s | Settlers |
| bread | Bakery | 2 food + 1 fuel → 2 | 36 s | Settlers |
| gun parts | Gunsmith | 1 metal + 1 tools → 1 | 56 s | Settlers |
| bricks | Brickworks | 2 stone + 1 fuel → 2 | 40 s | Engineers |
| clothes | Tailor | 2 cloth → 1 | 48 s | Engineers |

* **Hills and meadow land (detail):** hills = Ridge path, Quarry rim, Stump hills and Training grounds. Meadow = Farmland, Creek bend, South meadow and Wild fields (`buildings.json → region_tags`). Frontier holdings on hills or meadow also send stone or flax home.
* **One ammo type (detail).** The ammo bench is unchanged: 2 scrap → 3 rounds, Survivors tier, so the hero can still shoot early. A metal-based recipe was tried and dropped because metal only arrives at Settlers. All ammo sits in the HQ **ammo locker** (as today). The hero and every gunner draw from it. Each **Armoury** adds locker room (+60 at level 1, +120 at level 2).
* All seven new production buildings have **3 levels** like the old stations (1 → 2 → 3 operator spots; level 3 needs bricks, metal and tools).
* **Weapons are not goods.** Training a fighter uses goods directly (see §5), so there is no weapon stockpile to manage.
* Bread, clothes and bricks start as **trade goods**. Villages at higher levels want them (§4), and bricks build level-2 Barracks and level-3 Trading posts. Making bread and clothes house supplies is left for a later balance card: it changes tier pacing and needs its own test run.

---

## 3. Trading post (your side of trade)

### 3.1 Lists
Each good has one row with three modes:

| Mode | Settings | Example |
|---|---|---|
| Off | — | — |
| **Sell** | keep `N`; price rule: *any* / *fair or high* / *high only* | "planks: keep 30, sell the rest, only when fair or high" |
| **Buy** | buy when below `N`, up to `M`; price rule: *any* / *cheap or fair* / *cheap only* | "metal: buy when below 10, up to 30, only cheap or fair" |

* **Price words:** cheap is 90% of the base price or less, high is 115% or more, fair is in between (`trade.json → price_words`).
* **Coin floor:** "keep at least N coins" (default 50). Buying never takes coins below the floor, so nothing breaks and there is no debt.
* Lists apply to **everything**: visiting traders and your carts use the same lists.

### 3.2 Carts (your routes)
* **Bought with coins and planks:** 40 coins and 6 planks for the first cart, then 20 more coins for each cart after that (`trade.json → cart`).
* **Cart limit = the Trading post's route slots:** level 1 holds 2, level 2 holds 4, level 3 holds 6 (needs bricks).
* **A route is one cart going to one village.** On each trip the cart:
  1. loads up to its capacity (20 units, 30 at post level 3) of goods your Sell list allows and the village wants;
  2. travels (20 s per section of distance, each way);
  3. sells at the village's market price, then buys what your Buy list asks for and the village sells;
  4. comes home, unloads, waits 10 s and goes again.
* **Routes beat visitors** because they carry **bigger loads** at **full market price** and can reach **far villages**.
* **Selling a lot to one village lowers its price.** It recovers over the following days (existing stock-based prices).

### 3.3 Visiting traders
* Only **Friendly** villages within 6 sections send traders. Trusted villages send them more often: every 2 days for Friendly, every day for Trusted (`trade.json → visitors`).
* A visitor trades **8 units each way** at the post, using your lists.
* **Convenience cost:** visitors pay 10% less and charge 10% more than going yourself.
* Visitors need a Trading post. They never get lost or attacked.

### 3.4 Route risk (owner: "unescorted can lose cargo")
* **Risk per trip** = distance risk + nest risk, capped at 35%.
  * Distance: 0% for villages up to 4 sections away (the valley), then +2% per section beyond that.
  * Nests: +6% for each uncleared nest within 1 section of the straight line home → village.
* **What can be lost:** on a bad roll the cart **and its load** are lost. You must buy a new cart. People are never lost.
* **Escorts:** assign fighters to a route. Each escort cuts risk by half. **Two or more escorts make the route safe.** Escorts take a little gear wear on risky trips.
* **The route card always shows the risk before you confirm** (e.g. "Risk 14% a trip — escort 2 fighters for 0%"). The roll is seeded, so loading a save never re-rolls it.
* Clearing nests (§5, §6) lowers or removes risk permanently.

---

## 4. Villages

### 4.1 Types
Every village has a type that sets what it sells and what it wants.

| Type | Sells | Wants at level 1 | Wants that climb with level |
|---|---|---|---|
| Lumber town | wood, planks, fuel | scrap, metal, tools | bread → cloth → clothes |
| Forge town | metal, tools, gun parts | scrap, food, fuel | bread → bricks → clothes |
| Farm town | food, water, flax, medicine | planks, tools, fuel | cloth → bread → clothes |
| Quarry town | stone, bricks | food, tools, planks | bread → cloth → components |
| **Frontier fort*** | medicine, metal | food, bread, tools | gun parts → clothes → components |

\*Forts pay well (×1.3) for everything they want. They are your export market for the weapons chain. They get more common further out (+30% weight per ring).

* Each level-up adds the next ladder good to their wants. It starts at stock 0, aims for 10 and they use 2 a day (`trade.json → growth`).

* The three valley villages are hand-made examples: **Timberhold** (lumber), **Ashforge** (forge), **Greenrow** (farm). They are known from the start of the valley as today.
* Frontier villages are generated, start **unopened**, and open when an expedition or the hero reaches them.

### 4.2 Growth (owner: "wants that climb", never shrinks)
* Villages have **levels 1–4.** Growth points come from the coin value of goods **you sell to them** that are on their want list.
* Level thresholds are **400 / 1200 / 3000 growth points** (`trade.json → growth`).
* **Each level adds the next want on the ladder** and **grows the village by 50%.** Its stocks get bigger and it makes more per day, so it buys more, sells more and saturates more slowly.
* **Never shrinks.** If you stop trading, it stays at its level.
* The village model grows visibly (more houses per level). Hooks are in the view notes.

### 4.3 Friendship
* **1 friendship point per 5 coins traded** (buying or selling, through carts, visitors or the hero).
* **Friendly at 150, Trusted at 500** (master §2 numbers kept).

| Level | Unlocks |
|---|---|
| Neutral | Trade with carts and the hero. |
| **Friendly** | **Blueprints for sale** from that village's type. **5% better prices.** **Visiting traders.** |
| **Trusted** | **10% better prices.** **Migrants:** a settler arrives every 3 days if a supplied house has a free bed, on top of the usual wanderers. More frequent visitors. |

* Type blueprints (detail, coins): lumber → Brickworks 90; forge → Gunsmith 120; farm → Loom 70 and Bakery 60; quarry → Brickworks 90; fort → Gunsmith 120. They are bought on the Market sheet once the village is Friendly and you have a Trading post. The valley villages' existing blueprint lists (smelter, electronics lab, farm) are kept.
* **Friendship is never lost.**

### 4.4 How many villages
* **Sparse (detail):** the frontier is cut into 5×5 blocks of sections. Each block holds at most one village (70% chance), placed away from the block edge, so two villages are always at least 3 sections apart. None lies in the first ring around the valley (`frontier.json → village_cell, village_chance, village_edge_gap`). Finding one is an event.

### 4.5 Coins
Coins only come from selling goods (no coins from nothing). They pay for:
* buying goods (auto-buy, routes, the hero at a stall);
* **blueprints** (Friendly villages);
* **claiming land (detail):** outer valley sections cost 30 coins + 20 for each outer section you already own, on top of today's goods cost. Home sections stay free. Frontier holdings cost 60 + 40 per holding (`trade.json → claims`);
* **training fighters** (§5);
* **carts** (§3.2).

---

## 5. Fighters, gear and the Barracks

| Decision | Detail |
|---|---|
| Fighters are **trained at a Barracks** and **do not use your population.** | They don't eat from houses, don't count as people, and never take jobs. |
| **Bunks are the only limit.** No army cap. | Barracks L1 = 4 bunks (10 planks, 8 stone), L2 = 8 bunks (10 bricks, 4 metal). Build as many Barracks as you like; each trains one fighter at a time. |
| Unlock | All fighter types unlock at **Settlers**. |
| **You pick the weapon at training. It's fixed** for that fighter. | |
| **Gear wears only in fights** (and risky escorts). | |
| **The Armoury repairs automatically with metal.** | At dawn, 1 metal restores 25 condition, up to 100 points a day (200 at level 2). It repairs the most worn gear of fighters at home first. One Armoury per town. |
| **Fighters can die,** only in fights you start or send. | Gear is lost with them. |
| **Auto-retreat is always on.** | |
| **You see a prediction before every fight.** | |

### 5.1 Fighter types

| Type | Training cost (goods + coins) | Strength | Weakness |
|---|---|---|---|
| **Brawler** (blade / spear) | 2 metal, 1 planks, 15 coins | Tough, front line | Melee only: takes the first hits |
| **Shotgunner** | 2 gun parts, 1 planks, 25 coins | Short range, strong, **hits up to 3 enemies**, 1 free round as they close in | Uses 1 ammo per round |
| **Rifleman** | 2 gun parts, 1 tools, 25 coins | Long range: **2 free rounds** before contact, single target | Uses 1 ammo per round; weak in melee |
| **Medic** | 2 medicine, 1 cloth, 20 coins | Heals the most hurt ally each round; makes retreat safer | Almost no damage |

Armour is optional and picked at training:
* **Padded:** 2 cloth. Takes 25% less damage.
* **Plated:** 2 cloth + 2 metal. Takes 45% less damage.

Training takes 60 s at a Barracks with a free bunk.

### 5.2 Wear, ammo, healing
* Weapon and armour condition runs 0–100. Each fight round wears gear by 2–3. A worn weapon (condition 0) deals half damage; it never breaks completely.
* Gunners without ammo club for 25% damage. The prediction warns about it.
* Hurt fighters rest in their bunks and heal 50% of max HP at dawn.

### 5.3 Fights
* Fights happen only when **you** send fighters: to a nest, on an expedition, or as escorts.
* **Resolution:**
  * Fights are resolved in rounds from the fighters' and enemies' stats, with a small seeded spread (±15%).
  * Riflemen fire 2 rounds before contact and shotgunners 1 round.
  * Then everyone trades blows. Single-target fighters focus the weakest enemy; shotguns hit the first three in line. Enemies hit the brawlers first, then the most-armoured fighters.
* **Prediction:** before you confirm, the same fight is run 24 times with different seeds. The sheet shows **win chance** and **expected fighters lost** (e.g. "Likely win (88%) · may lose 1"). Nothing about the real fight is hidden or extra.
* **Auto-retreat:** the squad retreats when its total HP falls below 35%. Fighters still standing come home. A medic in the squad lowers the threshold to 25%.
* **Valley nests** can now be cleared by fighters as well as by the hero. A win clears the nest for good, as today.

---

## 6. Exploring and the frontier

### 6.1 The frontier map (endless, ships with a limit)
* The valley stays the walkable home map.
* **Beyond the valley edge is the frontier:** an endless grid of sections generated from the seed, one section at a time. Only changed sections are saved: scouted, cleared, claimed, looted or opened.
* **Shipping limit:** 10 sections out from the valley (`frontier.json → limit`). Raising it later needs no other change.
* Section types: forest, scrap, farm, hills, meadow, ruins, open. Danger grows with distance.

### 6.2 Who explores
* **Both** (owner):
  * **The hero** still walks the valley and lifts fog by hand, as today.
  * **Expeditions** are fighter squads sent from the Explore sheet to any frontier section next to known land, or to a valley nest.

### 6.3 What an expedition does
On arrival the squad does everything that applies, in this order:
1. **Scout:** reveals the section and its neighbours.
2. **Clear a nest** if there is one. The fight prediction is shown before sending; auto-retreat applies.
3. **Collect finds:** coins, goods, and sometimes a **blueprint**. Ruins give the most.
4. **Open a village** if there is one there. It joins your trade list and can receive carts.

Travel takes 30 s per section each way.

### 6.4 Rewards
* **Land with resources (holdings):** a scouted, nest-free frontier section can be claimed for coins. Every dawn it sends its raw yield home. Hills give 6 stone, meadow 6 flax, forest 8 wood, scrap 6 scrap and farm 6 food. Yield stops if storage is full and nothing is wasted.
* **Finds and blueprints.**
* **Villages and trade.**
* Wonders and landmarks: not in this version.

### 6.5 Screens (management tabs)
Three new picture tabs sit after **Trade**, so there are 11 tabs on Relaxed in two rows of six.

| Tab | What is on it |
|---|---|
| **Market** (cart and coin) | Coins and the money you can spend above the floor. Coin floor −10/+10. **Buy a cart** (shows the price, or why not yet). One row per cart: village, state, load, trips, coins in and out, escorts and risk, plus **Village ▸** (next open village), **Esc −/+** and **Stop**. **What to trade:** your saved lines (tap Edit) and a form to pick a good, choose Sell or Buy, set the amounts and price rule, then Save. **Villages:** type, level, standing, friendship, what they sell and want, distance, growth left, and their blueprints (buttons say why they are locked). **Lately:** the last trade lines. |
| **Army** (shield) | Bunks, ready fighters and the ammo locker, plus whether an Armoury is repairing. **Train:** type ▸ (with what it does), armour ▸, cost, Train (or why not). **Fighters:** hp, weapon and armour condition, and what each is doing. **Lately:** fights and repairs. |
| **Explore** (map) | A tappable map of the valley and the frontier around it. Each tile is coloured by land type and marked with the town, villages (gold = trading), nests (red X, grey when cleared), your holdings (gold frame) and outlines for land you can scout next. A card describes the picked tile. Squad size −/+ shows the trip time and the fight prediction. **Send**, and **Claim this land** (price or why not). **Out now** and **Reports**. |
| **People** | New **Automatic jobs: ON/OFF** button. "Balance for me" hides while it is ON. |

Save format is **version 19** and older saves (18) load with V2 defaults. Every new command goes through `sim.apply` (`market`, `army`, `expedition`, `frontier`, plus `jobs/auto`).

---

## 7. Calm rules (updated)

| Rule | Status |
|---|---|
| C1 nothing happens while the game is closed | kept |
| C2 no surprise losses | **changed:** losses only happen where you send fighters or unescorted carts, and you always see the odds first |
| C3 villagers and owned land are always safe | kept |
| C4 no timers that punish | kept: carts, visitors and expeditions just wait if blocked |
| C5 shortages stop growth but never undo it | kept: villages never shrink, friendship never drops |
| C6 the game never acts for you | **changed:** people staffing is automatic (Advanced turns it off) |
| C7 every number explained | kept: risk, predictions and prices are always shown |

---

## 8. What this replaces in the master file (§2 decisions to update)

* Staffing becomes automatic; manual counts become Advanced.
* Guards as a people job stay for the town watch. **Fighters are new trained units**, separate from population.
* 18 goods instead of 11.
* Calm-rule exceptions for gear wear, fighter death and lost carts.
* Trade lists, carts and visiting traders replace Hauler trade routes (M4-04). The old route command still works for saves and tests. Caravans can be removed in M4-08 because visitors take their place.
* Expeditions can open villages, and frontier villages are generated.
* An endless frontier replaces the fixed 20×20 Pioneers frontier (§7.2 of the master).

## 9. Not built yet (next cards)
* House supplies using bread and clothes (balance pass needed).
* 3D models for the new buildings. They use the existing coloured-block fallback with a roof colour (barracks and armoury olive, like the guard post). GLB files named `<id>_l1.glb` … `<id>_l3.glb` in `assets/models/buildings/` are picked up automatically.
* A drawn frontier map. The Explore sheet uses a grid of tappable, colour-coded section tiles.
* Enemies and nests out on the frontier only exist as fight numbers. A later card could show them in 3D when the frontier becomes walkable.
* The topics "enemies and nests" and "progression and tiers" were not brainstormed yet.
