# 19 · Every run its own: proposal (2026-12-27)

**A proposal. Nothing here is built. It waits for the owner's answers (§8).** Numbers marked *start* are first guesses.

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
| "Slow at 36 people" | People spend their time walking: Gatherers 65 to 81 %, Makers 49 to 64 %, Haulers 83 to 98 % with one set of machines. Computing took 3.7 ms a step with one set at level 3 and 4.2 ms with two |

*Measured in made-up towns, 36 people, 8 days, no attacks, nobody playing, one run each, on a desktop without drawing. They hint at causes; they are not a phone and not the owner's town.*

## 3. One page for goods: two marks
Every good has one bar with two marks.

| Stock is | What happens |
|---|---|
| Below the **floor** | Nothing is sold or sent away. Traders buy up to the floor, when buying is on |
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

## 5. Lands that decide a run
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
5. **The wagon:** 40 goods to 100, speed 3 to 5 m/s, one more wagon with a level of the Trading post *(start)*: a trip of about 82 s and 146 goods a day for each wagon.

## 7. Order
| Step | What | Why here |
|---|---|---|
| **1** | The goods page with two marks; the wagon | Small, helps at once, changes nothing else |
| **2** | Families: chains, prices, one machine of a kind, bigger loads | The heart. Half the machines go, so output falls by itself. **Tune the abundance after this, not before** |
| **3** | Great lands and uneven homes | Only means something once the families stand alone |
| **4** | Harbour, second boss, the end of a run | The biggest; needs 2 and 3 to be fun |

**Risks:** step 2 changes nearly every price, so many tests must be written anew, and old saves need care. A run could be unwinnable with a poor family: each family has to be tried with a bot before it goes out.

## 8. Questions for the owner
1. Floor and ceiling as in §3?
2. Only one machine of each kind?
3. Does a run end when the second boss falls?
4. Slow at 36 people: does the picture stutter, or does everything take too long?

## 9. The owner's words (2026-12-27)
> "there is an abundance of resources. I think we probably should tone it down a little bit"
> "I need a unified space where I can say a town should not have less than X ... outside of production, as in like selling"
> "The second map, it's fun to have, but it has no resources ... what am I building for?"
> "I used to have 2 sets of each machine, which I would rather not do. I would rather just keep upgrading the same thing"
> "every run has its own merit. Like sometimes I get more scrap, sometimes I get more wood, sometimes I get a very good tile"
> "wood have its own production chain. It shouldn't be entangled, like the upgrades and weapons"
