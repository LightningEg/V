# 19 · Every run its own: proposal (2026-12-27, second version)

**A proposal. Nothing here is built. Open questions: §8.** Second version after the owner's answers (§9): floor and ceiling worked out by the game, land with a purpose, and the frame rate first. Numbers marked *start* are first guesses.

## 1. The game in one line
**Find out what this land is rich in, build the town and the weapons that grow from it, and beat the bosses your way.**

## 2. What is wrong today (measured or read from the data, commit 5ce74fd)
| The owner feels | What is behind it |
|---|---|
| "I had 2 sets of each machine" | A second machine is about five times cheaper than level 4 and gives more. Sawmill: second one 15 wood + 10 scrap (25 raw goods), it starts at the level of the first and doubles the output. Level 4: 21 bricks, 12 metal, 5 tools (about 118 raw goods) for 1.75 times the self-running rate |
| "At level 4 the materials were too much" | Level 3 is about 38 raw goods, level 4 about 118, and bricks, a new chain, come on top |
| "Everything is connected" | From level 4 every machine has the same bill. 11 of the 14 made goods need wood somewhere (all but medicine, cloth and clothes), mostly through fuel |
| "Every run should have its own merit" | Home always has 2 or 3 forests and 2 or 3 scrap lands, both beside HQ. The best land bonus for a yard is 1.5 times; a second yard gives 2 times. So the land never decides anything |
| "What am I building for?" | Powder is made for "the next boss". There is none: the Warden is only in the valley |
| "The second map has no resources" | True by design: no Lumber Yard, Scrap Yard or Trading post there, 5 wood a land |
| "The wagon is slow" | 81 m each way, 106 s a round trip, 40 goods: 45 goods a day each way. A level 5 yard alone is rated at 163 or more a day |
| "Abundance" | Only food, water and fuel are used every day. With nobody building, a town of 36 used about 3 planks, 5 tools and 5 medicine a day, and those stood at their limits |
| "FPS drops heavily" | §2b. A town of 90 buildings draws 584,000 triangles, one of 20 draws 344,000. Buildings are two thirds of it |
| "I sit on mostly empty land" | In two made-up towns (45 buildings on 23 lands, 90 on 32) buildings covered 11 % and 15 % of the ground; 12 and 13 lands had no building at all. After four lands of a kind a further one adds nothing to gathering, but every land makes attacks stronger |

*Measured in made-up towns, 36 people, 8 days, no attacks, nobody playing, one run each, on a desktop without drawing. They hint at causes; they are not a phone and not the owner's town.*

## 2b. Why the frame rate drops
*Measured with the ready-made models of the built app, one picture of each made-up town, 540 x 960, no attack, on a desktop. Triangles and draw calls are exact for that picture; how long a phone takes is not known.*

| | 20 buildings, 15 people | 90 buildings, 36 people |
|---|---|---|
| Triangles in the picture | 344,000 | 584,000 |
| of these for the sun's shadow | 128,000 | 253,000 |
| of these for buildings, shadow included | 190,000 | 389,000 |
| of these for people, shadow included | 5,000 | 33,000 |
| Draw calls in the world | 146 | 243 |
| One step of the simulation | 1.7 to 2.1 ms | 4.0 to 5.2 ms |

- **Warehouses and Houses are the two heaviest models:** 10,000 and 7,000 triangles at level 3 (full model; the app has lighter ones, but at the normal view they save little). They are what the owner builds most.
- **The game makes the drop worse on purpose:** `frame_pacer.gd` goes from 60 to 30 pictures a second when a phone cannot hold about 50, and tries 60 again only after a minute or more. That is probably the sudden drop.
- **Short stops:** a save took 6.4 ms and reading a model ahead up to 11.6 ms in one frame here. On a phone several times slower that is seen.

**What to do, in this order, measured after each:**
1. A small readout in Settings (pictures a second, and whether drawing or thinking takes the time), so the owner's phone tells us instead of guesses.
2. The shadow of a building from a simple shape instead of the whole model.
3. Lighter Houses and Warehouses for the normal view, the full model only close up; buildings of the same look drawn together.
4. Saves and reading ahead in smaller pieces; a softer way down than 60 to 30.

**Goal:** a town of 90 buildings costs no more to draw than one of 20 does today.

## 3. Goods look after themselves: floor and ceiling
**The owner's rule:** floor 50, ceiling 200. Never sell below the floor, sell what is above the ceiling. **The game works both out as a share of all storage.**

- **Ceiling:** the good's share of 80 % of all storage. The last 20 % always stays free, so the stores cannot jam.
- **Floor:** a quarter of the ceiling, as in 50 and 200.
- **Only goods the town uses get a share.** Today the shares of all goods together come to 1.59 times the storage, so a town with everything fills up.
- **It thinks ahead:** if what is being built or waits in line needs 60 bricks, the floor of bricks is at least 60 until then.
- **What the run is rich in is made for sale:** its machines go on past the ceiling as long as somebody buys.

| Storage | Wood | Planks | Metal | Tools |
|---|---|---|---|---|
| 1,000 | 45 / 181 | 24 / 97 | 17 / 70 | 9 / 35 |
| 2,000 | 90 / 362 | **49 / 195** | 35 / 139 | 17 / 70 |
| 3,000 | 136 / 543 | 73 / 292 | 52 / 209 | 26 / 104 |

*(floor / ceiling, for a town that uses 11 goods, with today's shares)*

**The player does nothing.** Whoever wants to can tap a good and move a mark, in %; "Automatic" puts it back.

Every good has one bar with the two marks.

| Stock is | What happens |
|---|---|
| Below the **floor** | Nothing is sold or sent away. Traders buy up to the floor when there are coins to spare |
| Between | Nothing. It is there for use |
| Above the **ceiling** | Traders and the wagon take what is above it, never deeper |

Building and machines use everything, below the floor too. It replaces five numbers in five places: "always kept" (Stock), "Keep" (machine card), "Keep" and "Buy until" (Trade), "keeps" (Convoy).

**One exception, off by default:** a lock "machines stop here too". The owner asked for it on 2026-12-26, because steel ate all the metal. Kept goods from old saves become a floor with the lock on.

## 4. Four families that stand on their own
| Family | Chain | Upgrades paid in | Weapons and defence |
|---|---|---|---|
| **Wood** | Wood, planks, furniture | Planks, then furniture | Spear, bow *(new)*, palisade, fire tower |
| **Scrap** | Scrap, metal, steel, components | Metal, then steel | Hammer, shotgun, rifle, cannon tower |
| **Stone** | Stone, bricks, later sulphur and powder | Bricks, then powder | Thick walls, mortar tower, grenades |
| **Field** | Food, flax, cloth, medicine | Cloth, then clothes | Bigger and tougher squads: bread, armour of cloth, field kits |

- **A machine is only paid in goods of its own family.** A Smelter never asks for bricks or planks.
- **No fuel in the chains.** Fuel stays for winter and lamps. Tools are made of metal alone.
- **What everybody needs can be paid three ways:** houses, stores and walls in planks, bricks or metal. You pay with what you are rich in.
- **One machine of a kind.** It grows to level 8. Each level costs about 1.6 times the last *(start)*, with no wall at level 4. Second machines in old saves stay. Houses, stores, Drop points and defence stay as many as you like.
- **A higher level also means bigger loads,** so people walk less for the same goods.
- One family is enough to win. Two are comfortable. All four are never needed.

## 5. Land with a purpose
**Every land you buy does something from the first minute, and there is no reason to buy one that does not.**

**5a. A land has a job.** When it is bought, the game proposes the best one, and one tap changes it later:

| Job | What happens *(start)* | Good on |
|---|---|---|
| **Work** | Its yard stands there at once and brings in the land's good, about 20 a day, more with each level of the yard | Forest, scrap, farmland, stone |
| **Homes** | Houses there cost a quarter less and hold one person more | Open land, farmland |
| **Stores** | Warehouses there hold half more, and Drop points are free | Open land near a road |
| **Guard** | Towers there shoot further, and attackers go there first | The edge |

- **Raw goods come from lands, made goods from machines.** So "more wood" is one more forest, not a second Lumber Yard, and the number of working lands decides how much there is. This is also the real brake on abundance.
- **Houses and warehouses stay unlimited,** and now they have a place where they are worth more.

**5b. Fewer, dearer, better.** A run is meant to have 10 to 12 lands instead of 23 to 32. The price climbs faster and is paid in what you are rich in.

**5c. You see it before you buy:** what it brings a day, how many Houses or Warehouses still fit, and how much stronger attacks get.

**5d. Old saves:** every land gets its best job by itself. Nothing is taken away.

**5e. The land of the run:**
- **One great land in each run,** seen from the start, one or two claims from home. It gives 3 times as much *(start)* and one thing nobody else has:

| Great land | Gives |
|---|---|
| Ship graveyard | Scrap x3, and some of it is steel |
| Giant forest | Wood x3, and bows shoot further |
| Marble hill | Stone x3, and walls are half price |
| Black valley | Food and flax x3, and one more squad |
| Ruined factory | The machine that stands there works two levels higher |
| Old armoury | Weapons are half price, and one lies inside |

- **Uneven homes:** one family rich, two normal, one poor. "Always a forest and a scrap land beside HQ" goes; what is always there is enough to begin with any family.
- **What is poor is bought,** so trade has a purpose: sell what you are rich in above the ceiling, buy the rest.

## 6. Something to build for
1. **The Warden** can be opened by each family: heavy blows and guns as today, fire, blasts, or a big squad.
2. **Saltmarsh becomes a harbour, not a second town to feed.** Few people, built of stone. Ships buy and sell everything there. It has its own good: sulphur.
3. **A second boss behind Saltmarsh.** Its armour asks for the *third-level* weapon of your family. Powder is one way through, not the only one.
4. **An end:** beating it wins the run. The game shows how you did it and offers a new land, or you play on.
5. **The wagon:** 40 goods to 100, speed 3 to 5 m/s, one more wagon with a level of the Trading post *(start)*: a trip of about 84 s and 142 goods a day for each wagon.

## 7. Order
| Step | What | Why here |
|---|---|---|
| **1** | Frame rate (§2b) | A game that stutters is not fun, whatever the rules. Changes no rules |
| **2** | Floor and ceiling by themselves; the faster wagon | Helps at once, small |
| **3** | Land with a job (§5a to 5d) | The owner's second wish; also decides how much comes in |
| **4** | Families: chains, prices, one machine of a kind, bigger loads | The heart. **Tune the abundance after this** |
| **5** | Great lands and uneven homes | Only means something once the families stand alone |
| **6** | Harbour, second boss, the end of a run | The biggest; needs 4 and 5 to be fun |

**Risks:** steps 3 and 4 change nearly every price, so many tests must be written anew, and old saves need care. A run could be unwinnable with a poor family: each family has to be tried with a bot before it goes out. The frame rate can only be proven on the owner's phone.

## 8. Questions for the owner
**Answered:** floor 50 and ceiling 200, worked out by the game in %. The slowness is the frame rate. Many houses and warehouses are fine.

**Not answered, taken as yes until the owner says otherwise:** only one machine of each kind (step 4); a run ends when the second boss falls (step 6).

**Open:** 10 to 12 lands with a job each, instead of 23 to 32 (step 3)?

## 9. The owner's words (2026-12-27)
> "there is an abundance of resources. I think we probably should tone it down a little bit"
> "I need a unified space where I can say a town should not have less than X ... outside of production, as in like selling"
> "The second map, it's fun to have, but it has no resources ... what am I building for?"
> "I used to have 2 sets of each machine, which I would rather not do. I would rather just keep upgrading the same thing"
> "every run has its own merit. Like sometimes I get more scrap, sometimes I get more wood, sometimes I get a very good tile"
> "wood have its own production chain. It shouldn't be entangled, like the upgrades and weapons"

**Second message:**
> "50 floor and 200 celing"
> "I would rather the game calculqtes this as a % so basically automate it for me"
> "I currently build houses and warehouses a lot which is fine, make the land I purchase make sense or els ei sit on mostly empty land"
> "The game slows as in fps drops heavilt"
