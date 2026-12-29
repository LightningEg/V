# 19 · Every run its own (2026-12-27, fourth version)

**Steps 1 and 2 are built (§2b, §3). The rest is still a proposal.** Fifth version: §14 (clues that combine, three ways to grow) is new and changes §11c. Fourth version: §11 (danger and milestones), §12 (what makes a run its own) and §13 (their maths) are new, after the owner's "the first milestone is get stronger to defeat the warden". Third version, after the owner's "Yes but give me more space per land", "I want every choice early in the game to matter and shape the game" and "heavily do the math on the play and chains": §4b, §5b and §10 are new. Numbers marked *start* are first guesses.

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

**Built, and the goal is met on the desktop** (same picture, balanced display; no phone measured yet):

| 90 buildings, 36 people | Before | Now | "Plain" step |
|---|---|---|---|
| Triangles | 575,000 | 224,000 | 144,000 |
| Draw calls in the world | 240 | 189 | 144 |

*(20 buildings before: 344,000 triangles; now 149,000.)* No sun shadows except in Settings, Display, "Detail" (owner: "No shadows if needed"). Grass is drawn in squares, only near ones. Before a slow phone goes down to 30 pictures a second, the game now first draws fewer pixels, then leaves out grass and small things. Settings has a "Speed line" that shows what takes the time. Not done: saves still take about 6 ms in one frame.

## 3. Goods look after themselves: floor and ceiling
**Built** (`sim_shelf.gd`, Storage page). Different from the plan below: Traders do not buy up to the floor by themselves, only what the player picks under Buy; the wagon keeps its own "keeps" number. As soon as a Trading post stands, one Trader looks after what is above the ceiling.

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
*Built 2026-12-27, with the figures of §16. Where the two differ, §16 is what the game does.*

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

## 4b. Early choices that shape the run
**The owner:** "If I choose to go heavy on weapons I need scrap and I need ammo and skill tree." Today that is not so (§10): the Fight branch asks for medicine, clothes and cloth, and a rifle town burns as much wood as scrap.

**No menu of paths.** The first spending is the choice. Three moments, all in the first ten minutes *(start)*:

| Minute | Choice | What it decides |
|---|---|---|
| 1 to 3 | The first yard | Which raw good you have plenty of |
| 4 to 6 | The first land and its job | Where the town grows, and which family gets its second yard |
| 6 to 10 | The first weapon or tower, and the first skill | What the attacks are fought with |

**What makes it stick:** everything you own of a family (yard, machine, working land, skill) makes the next thing of that family 4 % cheaper, up to 30 % *(start)*. So going on is better than starting over, and mixing two families still works.

| You go for | You need | Skills, paid in the same goods | You fight with | Weak at |
|---|---|---|---|---|
| **Guns** | Scrap lands, Smelter, Ammo bench | Fight: metal, ammo, steel | Rifles, shotguns, cannon towers | Eats ammo in every attack: no scrap, no shots |
| **Blades and fire** | Forests, Sawmill, Kiln | Wood branch: planks, fuel, furniture | Spears, bows, fire towers, palisades | Short reach, people get hurt |
| **Walls and powder** | Stone, later Saltmarsh | Engineer: bricks, then powder | Thick walls, mortars, mines | Slow start, poor away from home |
| **Big squads** | Farmland, Loom | Command: bread, cloth, clothes | Many Guards, medics, raids on nests | Many mouths: one bad winter hurts |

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

**5b. More space on each.** One claim takes **two of today's squares**: 128 cells instead of 64 (16 x 32 m). A yard, four Houses, a Warehouse and two towers then fit with room to walk. 12 such lands are 24 squares, as much ground as a big town has today, with half the claims. Four squares a land was looked at and is not proposed: people already spend 49 to 98 % of their time walking, and that would make it worse. Squares bought in old saves stay as they are.

**5b2. Fewer, dearer, better.** A run is meant to have 10 to 12 lands instead of 23 to 32. The price climbs faster and is paid in what you are rich in.

Attack strength then counts lands of double size: 3.5 for each plus 0.25 times lands squared *(start)*. 12 lands at minute 40 make 97; 24 squares today make 158.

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
5. **The wagon (built):** 100 goods instead of 40, 5 m/s instead of 3, 10 s in the other town instead of 30, and 25 more goods with each level of the Trading post (instead of more wagons). A trip takes 64 s: at least 186 goods a day each way instead of 45.

## 7. Order
| Step | What | Why here |
|---|---|---|
| **1** | Frame rate (§2b) | **Built** |
| **2** | Floor and ceiling by themselves; the faster wagon | **Built** |
| **3** | Danger levels and the milestones to the Warden (§11, §15) | **Built** |
| **3½** | Friends grow with how much you trade, luck: who loves what, how many and how tough the nests are, a home of its own, thick hides (§14f) | **Built** |
| **4** | What this run is: the clues (uneven home, few or many nests, moods of the villages, his weak spot) and the three ways to grow (§12, §14, §15) | **Built** |
| **5** | Families: chains and prices (§4, §16) | **Built**, except "one machine of a kind", level 8 for all, and houses paid three ways. **Tune the abundance after playing** |
| **6** | Land with a job and more space (§5, §15) | **Built**, before step 5 |
| **7** | Harbour, second boss, the end of a run (§6) | The biggest |

**Risks:** steps 5 and 6 change nearly every price, so many tests must be written anew, and old saves need care. A run could be unwinnable with a poor family: each family has to be tried with a bot before it goes out. The frame rate can only be proven on the owner's phone.

## 8. Questions for the owner
**Answered:** floor 50 and ceiling 200, worked out by the game in %. The slowness is the frame rate. Many houses and warehouses are fine.

**Not answered, taken as yes until the owner says otherwise:** only one machine of each kind (step 5); a run ends when the second boss falls (step 7).

**Answered too:** fewer lands with a job each, with more space per land (§5b).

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

**Later messages:**
> "Yes but give me more space per land"
> "I want every choice eqrly jn the game to matter and shape the game"
> "If i choose to go heavy on weapons j need scrap and i need ammo and skill tree"
> "I can forgo beauty for speed"
> "Plus heavily do the math on the play and chains"
> "Good frind early can be someone that wants what I can spare, maybe we add a modifier where If we trade a lot it gives more levels / So volume matters"
> "Sometimes I dont have nests, or the map has tough nests make tough nests give me more and colour code them"
> "No hearts and randomise the neighbour because not all runs should have that / Let the magic of randomness hit, like the concept of a god seed"
> "Fjx all but it is fine that warden doesnot announce idc abour decorations or badge"
> "I also open skill trees without know how / Most things in the game i have no idea whats happening"
> "No nots whats happening, how things are triggered / So i can plan ahead"
> "Donot tell me how to play the game remove the hints of what to / Focus on supplying me with information and I wll compile / Anno has input and output"
> "U can even do enemeies that can only be damaged by certain type of weapkns effectively or a certain level like lvl 2 sniper or lvl 2 shotgun"
> "How each run is unique in terms of decision making tied with information like land bonus or resources. So I can get planks sell it to fet metal"
> "Enhance the milestones"
> "A rich experience comes from informstion combination / Scrap and lots of nests means I gocus on fighting to grow / Wood then focus on production then trading then fighting / Good relation early then invest in trading to get coins to buy your way iut"
> "The first milestone is get stronger to defeat the warden / But i also need to get atronger to fight of enemies / As time goes stronger stuff should happen"

## 10. The maths of the chains and of play
*10a to 10e are the game before §16; `tools/balance/chains.py` now prints the game after it.*

*From the data files with `python3 tools/balance/chains.py`. No walking, no waiting, no land bonus, no skills: a real town is slower. "Raw" counts wood, scrap, stone, food, water and flax alike. A day is 2 minutes.*

**10a. What is in one unit today**

| Good | Raw goods | of it wood | Seconds of one pair of hands, all steps |
|---|---|---|---|
| Planks | 1.5 | 1.5 | 8 |
| Metal | 4 | 2 | 31 |
| Tools | 5.5 | 3.5 | 61 |
| Steel | 10 | 6 | 100 |
| Components | 9 | 4 | 92 |
| Bricks | 2 | 1 | 15 |
| Clothes | 4 | 0 | 57 |

Steel, the metal of weapons, is 60 % wood, because fuel is burnt at every step.

**10b. Whatever you do, you pay in wood and scrap.** Five ways to play, each with weapons to mark III, 4 to 12 Guards, its ammo or powder, its defence, and the first three levels of its skills:

| Way | Raw goods in all | Wood | Scrap | Rest |
|---|---|---|---|---|
| Guns | 4,050 | 45 % | 45 % | 10 % |
| Blades | 4,070 | 48 % | 42 % | 10 % |
| Walls and towers | 4,310 | 49 % | 36 % | 15 % |
| Big squads | 2,820 | 35 % | 34 % | 31 % |
| Powder | 3,750 | 54 % | 27 % | 19 % |

**This is why every run feels the same.** Any choice leads to the same two yards.

**10c. The Fight branch does not fit fighting.** All of it costs 400 medicine, 301 clothes and 220 steel, and not one round of ammo. In raw goods: 37 % wood, 29 % scrap, 32 % water and flax.

**10d. A machine that keeps up.** At level 5 without anybody there, in a day:

| | Makes | Eats | One level 5 yard gives |
|---|---|---|---|
| Sawmill | 75 planks | 112 wood | 163 wood |
| Smelter | 32 metal | 64 scrap, 32 fuel (64 wood) | 163 scrap |
| Smelter on steel | 22 steel | 45 metal, 22 fuel | needs 1.4 Smelters on metal |
| Workshop | 26 tools | 26 planks, 26 metal | |

One yard feeds one Sawmill, or two and a half Smelters. So "one machine of a kind" is enough for wood, but **the Smelter must become about twice as fast at high levels**, or steel starves (step 5).

**10e. The wall at level 4.** Raw goods a level costs for a Sawmill, with the raise factor, and the proposed even climb (each level 1.6 times the last):

| Level | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 |
|---|---|---|---|---|---|---|---|---|
| Today | 20 | 12 | 26 | **88** | 171 | 180 | 272 | 438 |
| Proposed | 20 | 32 | 51 | 82 | 131 | 210 | 336 | 537 |

Level 4 is 3.4 times level 3 today. The climb gets even; the top gets a little dearer, which also answers "abundance".

**10f. The same ways once each family stands alone** (metal from 3 scrap, steel from 3 metal, tools from 2 metal, bricks from 3 stone for 2, no fuel in any chain, skills paid in the family's goods):

| Way | Raw goods in all | Main good | Time to earn it, 2 yards at level 3 | at level 5 |
|---|---|---|---|---|
| Guns | 4,140 | scrap 98 % | 38 min | 16 min |
| Blades | 3,890 | scrap 97 % | 36 min | 16 min |
| Walls and towers | 3,540 | stone 87 % | 46 min | 20 min |
| Big squads | 2,760 | flax 81 % | 34 min | 14 min |
| Powder | 2,510 | stone 60 %, sulphur 38 % | 22 min | 10 min |

- **Guns become scrap and ammo, as the owner wants.** Blades are still scrap here, because today's hammer is steel: with a wooden spear and bow they become the wood way (§4b).
- **A whole way costs about 4,000 raw goods and fits a run of 20 to 40 minutes** (the owner's own length), if the yards grow on the way. Two whole ways do not fit, so choosing matters.
- Walls need more stone or lower prices, and powder is too cheap: stone and flax yards give 10 and 12 where wood gives 16. **To do in step 5: all five ways within about 15 % of each other.**

**What this cannot tell:** walking, which takes most of the people's time, food and winter, and whether it is fun. Each way has to be played by a bot before it goes out.

## 11. Danger and milestones: the Warden pulls, the attacks push
**One story:** the Warden sends them. **As long as he stands, they get stronger. Beat him and it gets quieter for a while.**

### 11a. What is wrong today
- **The game gets easier with time.** Seconds a town needs to shoot down the big wave, with 6 lands: 18 at minute 12, 13 at minute 25, 6 at minute 40, **3 at minute 60** (§13a).
- Attacks grow with the land you own and hardly with time: 0.35 points a minute, where one land gives about 4.
- The last new kind of attacker comes at minute 16. After that nothing new ever happens.
- In Free play, the way the game is played, **there are no milestones at all:** the goal line is hidden and the Ambitions board never opens.

### 11b. Danger levels *(start)*
A number on the skull chip, 1 to 10, one more every 8 minutes. The game says one level ahead **what** is coming. When and from where stays a surprise (owner, 2026-12-23). Land still counts as today.

Each level: everybody 20 % tougher, waves 10 % bigger, **and one new thing:**

| Level | Minute | New |
|---|---|---|
| 1 | 0 | Walkers, Runners |
| 2 | 8 | Bursters, Shield bearers |
| 3 | 16 | Stompers, Spitters, the first boss |
| 4 | 24 | Leapers, Howlers |
| 5 | 32 | Looters, Brutes: they go for the stores |
| 6 | 40 | Draggers; waves come from **two sides** |
| 7 | 48 | Some wear armour: the first blows do little |
| 8 | 56 | Two bosses in one wave |
| 9 | 64 | The Warden's guard: a few, each as strong as a boss |
| 10 | 72 | All of it. It does not get worse |

- **The small groups between the waves** grow too, but slowly: a tower and two Guards must stay enough until level 4.
- **When the Warden falls:** the level drops by 3 and then climbs half as fast. That is the prize you feel.
- **Losing is not the end:** a town that lost buildings gets its longer break as today, and its level waits meanwhile.
- **Old saves** begin at level 3 at most and climb from there, so nobody loads into a disaster.

### 11c. Milestones to the Warden *(start)*
One row on the screen: his face, five dots, and a bar **"You / needed"**. The bar is worked out from the real fight: your weapon, its mark, your Guards and his shell. Full means a win in about two minutes if you move well. It never forbids: you can go at any time.

| | Milestone | About minute | Why it helps against him |
|---|---|---|---|
| 1 | **Survive** the first big attack: beat it or pay it off | 12 | You learn what is coming |
| 2 | **Break:** make, buy or find a weapon that cracks his shell | 18 | Without it he heals faster than you hurt him |
| 3 | **Grow your way:** clear 3 nests, *or* a machine on level 4, *or* a village that trusts you | 24 | Your way to grow works (§14) |
| 4 | **Ready:** 6 fighters in two squads, your own or hired | 32 | One squad on each hole |
| 5 | **The Warden** | 35 to 45 | Opens the pass, danger drops by 3 |

After him the same row shows the second boss (step 7).

**Each of the first four gives a choice of one gift out of three, and the choice shapes the run.** One makes what you are rich in stronger, one helps with what you lack, one is for the fight. For example in a wood run with a scrap shortage:
- *Big saw:* your Sawmill works one level higher.
- *Ashforge owes you:* they give twice as much metal for your planks.
- *Fire arrows:* fire towers burn twice as long.

No coins as a gift: coins are the same in every run.

## 12. What makes a run its own
**You are told four things early. Together they say what to do, and no two runs say the same.**

| What you learn | When | What it decides |
|---|---|---|
| **Rich and poor:** one good comes in 1.6 times as fast at home, two as usual, one 0.6 times | At once | What you earn |
| **Village swaps:** each village near home has one good swap this time, "20 planks for 10 metal" | When you find it, minute 3 to 8 | What you can get without making it |
| **The Warden's weak spot:** shots, fire, blasts or many fighters hurt him 35 % more | When you walk up and look at him, or from a friendly village | How you fight |
| **The great land** (§5e), one or two claims from home | From the start, on the Map | Where you grow |

### 12a. "I get planks, sell them, and get metal"
**Today it does not work, and not because of the price.** 3.4 planks for 1 metal is fair. But Ashforge, the only village near home that has metal, **sells 3 a day, and it does not buy planks.** A rifle town needs about 670 metal: 220 days.

**Village swaps** *(start)*: goods for goods, no coins in between.
- "20 planks → 10 metal", as often as you like, up to about 180 raw goods a day (one busy Trader or two).
- Tap it once and a Trader does it by himself, never below the floor (§3).
- Which village swaps what is drawn anew each run. A friendly village gives more for the same.
- Selling for coins stays as it is, for everything else.

### 12b. Three ways to every good
"How to get it" shows them side by side, best first, with real numbers of this town:

| Metal, in a wood run | A day | Needs |
|---|---|---|
| **Swap** at Ashforge | 60 | 120 planks, 1 Trader |
| **Make** | 14 | Smelter, 28 scrap (you are poor in it), 14 fuel |
| **Take** the ship graveyard | +90 scrap | A land, attacks grow by 4 |

*(an example, not measured)*

### 12c. Three runs, three stories
1. **Rich in wood, poor in scrap, Ashforge swaps metal for planks, he fears shots.** Two Lumber Yards, one big Sawmill, no Smelter. A town of planks that fights with rifles it never forged.
2. **Rich in stone, he fears blasts, nobody swaps metal.** Walls and mortars. Slow, and nothing gets through.
3. **Rich in food and flax, he fears many fighters, Timberhold swaps planks for bread.** Three squads by minute 25, and one bad winter can break it.

**No menu asks for a path.** The page "This run" in the Map shows the four facts, unknown ones as "?".

## 13. The maths of §11 and §12
*`python3 tools/balance/runs.py`. No walking, no food, no winter; half of all shots hit.*

**13a. The big wave, in seconds of shooting** *(an ordinary town: 2 Guards at minute 12; 4 at 25; 8 with mark II at 40; 12 with mark III at 60)*

| Minute | 12 | 25 | 40 | 60 | 90 |
|---|---|---|---|---|---|
| Today, 6 lands | 18 | 13 | 6 | 3 | 4 |
| With levels, 6 lands | 24 | 27 | 19 | 16 | 33 |
| Today, 12 lands | 41 | 27 | 12 | 6 | 7 |
| With levels, 12 lands | 54 | 56 | 36 | 27 | 52 |
| **Stopped growing at minute 25**, today | | 13 | 15 | 19 | |
| **Stopped growing at minute 25**, with levels | | 27 | 47 | 78 | |

Who grows stays about even. Who stops gets into trouble. 90 minutes is reckoned at level 12; with 10 as the top it is a little less.

**13b. The Warden: seconds of the fight** (6,000 health, shell and healing included)

| | Mark I, alone | Mark I, 4 Guards | Mark II, 4 Guards | Mark II, 6 Guards | Mark III, 6 Guards |
|---|---|---|---|---|---|
| Shotgun | 563 | 144 | 99 | 73 | 52 |
| Rifle | 1,399 | 194 | 130 | 92 | 66 |
| Hammer | 1,321 | 170 | 116 | 82 | 59 |

Guards count more than the mark. The bots of 2026-12-24 needed 2 to 4 minutes with mark II and 4 Guards, so real fights take up to twice as long as here. Milestone 4 is the right place for "ready".

**13c. How different runs are**
- **Today the land decides nothing.** A forest and a scrap land lie beside HQ in every run, both make their yard 1.5 times as fast, and every way to fight is paid in wood and scrap (§10b).
- **A model of the plan, 10,000 runs:** each of the four ways is best in about 25 % of runs. There are 16 plans (what you earn and how you fight), and the most common one is best in 19 %.
- **Reading the land saves 42 % of the time** against always playing the same way. The second best way is only 18 % slower, so a player can still follow their taste.
- **In 23 % of runs a swap is the best way.** With swaps of half that size it was in none: they have to be big to matter.

**What this cannot tell:** whether it is fun, and how the levels feel with small groups in between. Steps 3 and 4 each need bot runs before they go out.

## 14. Clues that combine, and three ways to grow
**The owner's idea:** one clue says little. **Two clues together say what to do.** Scrap alone means nothing yet; scrap *and* many nests means: arm early and live off the nests.

### 14a. Why this cannot happen today
| Clue | Today |
|---|---|
| Nests | About 24 in every run (24 lands tried): 8 to 12 near home, 11 to 14 far out. "Many nests" does not exist |
| Villages | All start as strangers. "A good friend early" does not exist |
| Land | Always a forest and a scrap land beside HQ (§13c) |

And only one way to grow pays *(worth of goods, §14e)*:

| Way | Brings today |
|---|---|
| **Produce** | One yard on level 3 with its Sawmill: 236 a day, every day |
| **Fight** | A nest near home: 68, once. All 11 of them together: 5.3 days of one yard |
| **Trade** | All the planks Greenrow takes: 126 coins, worth 63. Buying at one village to sell at another is always a loss |

So the right answer is always "produce", whatever you find.

### 14b. Three clues, each with two sides *(start)*
| Clue | It can be | Good for | But |
|---|---|---|---|
| **Land** | Rich in scrap, wood, stone or field | What you pay with | You are poor in something else |
| **Nests near home** | Quiet (4), usual (8), infested (14) | Many nests are many prizes | Left alone they send groups, and grow with the danger level |
| **Neighbours** | A friend near by, strangers, or cold | A friend pays more, takes more, sends fighters | He gets attacked too, and asks for help |

Each run is infested, has a friend, or is quiet; never everything good at once. The Warden's weak spot (§12) is the fourth clue and decides the **end**, not the beginning.

**How you learn them:** the land at once. Nests as smoke on the Map, before you walk there. The neighbour when you reach him, minute 3 to 5. The weak spot last. Clues are always true; what they mean together is for the player to see. The game never says "you should fight".

### 14c. What two clues say together
| | **Infested** | **A friend near by** | **Quiet** |
|---|---|---|---|
| **Scrap** | **Raider:** guns at once, live off nests | **Arms dealer:** sell metal and tools, buy the rest | **Forge:** steel first, fight late and hard |
| **Wood** | **Fire:** fire towers and arrows, burn them out | **Timber trade:** planks for metal | **Factory:** produce, then trade, then fight |
| **Stone** | **Fortress:** let them come, live off what they drop | **Mason:** bricks to everybody, hire the fighters | **Builder:** few people, high levels |
| **Field** | **Horde:** many Guards, three squads | **Feeder:** bread for the villages, their people join you | **Big town:** the most people of all |

The owner's three: Raider; Factory; and "a friend early", which is the whole middle column.

**The same clue turns round:** scrap means "arm yourself" beside nests, "sell arms" beside a friend, and "wait and forge steel" when it is quiet.

### 14d. The three ways, each feeding itself
| | **Fight to grow** | **Produce to grow** | **Trade to grow** |
|---|---|---|---|
| **The circle** | Nest → scrap, ammo, freed people → more Guards → bigger nest | Yard → machine → higher level → more | Buy cheap here, sell dear there → coins → more Traders |
| **Stops when** | Ammo or healthy people run out | Stores are full, or the poor good is missing | A village has enough, or a road is unsafe |
| **Turns into strength by** | It is strength already | Selling the surplus, then weapons all at once | Buying: see below |
| **Has to change** | A nest near home brings about 3 times as much, and every second one a person. In an infested run empty ones fill again | Hardly anything | Prices differ between villages, so carrying pays. A friend pays half more and takes three times as much |

**Buying your way out** *(for the trader)*:
| For coins | Today | Then |
|---|---|---|
| An attack turns round | Yes, 111 to 417 coins. That is only 1 to 3 days of planks | Gets dearer with the danger level, and each time by a quarter as today |
| Guards | Yes, 80 to 120 coins for those of the villages | Stays |
| What you lack | 3 metal a day | Village swaps (§12a) |
| **The Warden** | No | **The villages march with you:** each one that trusts you sends four fighters for about 500 coins |

In all about 3,000 coins until the Warden *(8 Guards 800, three attacks 700, three villages 1,500)*.

**Every way ends at the Warden, in its own time:** the Raider early and thin, about minute 32; the Trader in the middle; the Factory late and heavy, about minute 42, with the danger level already higher.

**Changing your mind is allowed.** A Raider whose nests run dry sells what he found; a Trader whose road is cut builds. The gifts of the milestones (§11c) are the moments for it.

**The goal for the numbers:** with the right clues each way brings about the same; with the wrong ones about half. So reading the run matters, and a stubborn player can still win. **How we know:** three bots (fight, produce, trade) play the same 12 kinds of run. Each must be the best in about a third of them, and each must be able to beat the Warden in every one.

### 14e. The maths
*`python3 tools/balance/runs.py`, section F. A coin counts half, because metal worth 12 costs 24 coins. Walking and lost fights are left out.*

- Nests by strength (since §14f): weak 100, strong 264, tough 549, deadly 974; a Lumber Yard on level 3 brings 142 a day. Before: 68 near home, 184 in the rim, 334 at the far edge. A cleared nest never comes back.
- Attack at minute 25 with 6 lands: 111 coins to turn it round, 167 with a boss. At minute 60 with 12 lands: 278 and 417. One comes about every 6 days.
- Planks cost 10 and bring 7; metal costs 24 and brings 16.
- Everything in §14b to 14d marked *start* or "then" is a first guess. It is not tried.

### 14f. Built 2026-12-27: friends by volume, luck, nests by strength, thick hides
**Asked (owner):** "Good friend early can be someone that wants what I can spare, maybe we add a modifier where if we trade a lot it gives more levels. So volume matters"; "Sometimes I don't have nests, or the map has tough nests, make tough nests give me more and colour code them". Then: "No hearts and randomise the neighbour because not all runs should have that. Let the magic of randomness hit, like the concept of a god seed"; "You can even do enemies that can only be damaged by certain type of weapons effectively or a certain level like lvl 2 sniper or lvl 2 shotgun".

**This turns §14b round:** a run is not balanced any more so that it has one good thing each. Every part is a lot of its own. Most runs are mixed, some are poor, and once in a while all of it falls together.

| Friend | Points | They pay you | You pay them | Loss on a big load won back |
|---|---|---|---|---|
| Known | 0 | ×1 | ×1 | 0 |
| Friendly | 150 | ×1 | ×1 | 8 % |
| Trusted | 500 | ×1.15 | ×0.85 | 15 % |
| **Partner** | 1,200 | ×1.2 | ×0.83 | 25 % |
| **Ally** | 2,500 | ×1.25 | ×0.8 | 35 % |

Shown in words with the points to the next level ("Partner 1300/2500"), no hearts. A village grows at 500, 1,200 and 2,500 coins, each time by 75 % of its size. An Ally of full size has room for 3.25 times as much as at the start and uses twice as much a day. Each level sends one fighter more, up to 4.

**What is drawn, in 1,000 runs:**
| Lot | How it falls |
|---|---|
| **Who loves what** | Each of the six villages has a chance of 1 in 5, for any of 14 goods it does not make. Near home: nobody in 52 % of the runs, one in 40 %, two in 7 %, three in 1 %. It pays 20 % to 150 % more (wood, scrap and food 60 % to 200 %, far towns up to 70 %), mostly little and seldom a lot. Its trade counts half as much again for the friendship. You find out when you find the village |
| **How many nests round home** | In the 6 x 6 lands round home: none to speak of (0 to 4) in 1 run of 9, few (0 to 10) in 2, usual (5 to 15) in 4, many (10 to 19) in 2. All together they pay about 800, 2,600, 5,400 and 7,200 coins' worth, twice that when they are tough |
| **How tough** | One run in 4 has all of them a step stronger, whatever their number |
| **Home** | From 1 to 4 forests, 1 to 3 scrap, 1 to 2 fields. There is always one of each |
| **Special places at home** | One 29 %, two 38 %, three 22 %, five 12 % |
| **Thick hides** | None 11 %, one 33 %, two 33 %, three 23 % |

**The god seed:** a village near home loves what this home has most of in 11 % of the runs; with three special places or more on top in 3.8 %, about 1 in 26. One number is the whole run. "Start over?" shows it as "Seed", and the next run can be given a number: a lucky one can be played again or passed on.

**Nests:** weak green, strong yellow, tough orange, deadly red, worked out from who lives there. They pay 20 scrap, 5 metal · 30 scrap, 10 metal, 2 steel · 16 metal, 6 steel, 3 components · 20 metal, 10 steel, 6 components, 4 tools (200, 528, 1,098 and 1,948 coins' worth). Nests round home show in their colour under the fog.

**Thick hides** (`sim_hides.gd`): a kind of infected (never the plain Walker, never a boss) grows rock on its shoulders. One weapon does all its harm, the same weapon of a lower level 70 %, towers, fire and blasts 60 %, everything else 35 %.
| | From minute | It can be |
|---|---|---|
| First | 12 to 18 | Shotgun, Rifle, Spear |
| Second | 26 to 34 | Shotgun, Rifle, Long rifle, War hammer |
| Third | 42 to 52 | Shotgun II, Rifle II, Long rifle II |

Said once when it happens; also on the attack page and on the card of a nest.

**The numbers looked at again:**
- *A lover near home* brings about 90 to 210 coins a day when you meet it, about 170 to 420 as an Ally, 850 in the luckiest of 1,000 runs. The first numbers let a far town pay 1,009 coins a day for planks at once; now 696 at the very most.
- *Only carrying goods between villages:* about 250 coins a day between strangers, 2,100 between six Allies, 3,300 in the luckiest run.
- *Hides* make attacks last about 11 % longer at minute 15, 19 % at 30 and 22 % at 50 for somebody who never has the right weapon, 4 to 8 % for a town that leaves it to its towers, and nothing for who has it.
- Reckoned from the data, not played.

**Chosen by the assistant, open for play:** all numbers; nests round home show through the fog; the seed on the "Start over?" card; an older game draws its lovers and hides when it is loaded.
**Not built:** the friend asking for help, nests that send groups, empty nests filling again.

## 15. Built 2026-12-27, second part: a run that goes somewhere, and a page that says why
**Asked (owner):** "Fix all but it is fine that warden does not announce, idc about decorations or badge"; then "I also open skill trees without know how. Most things in the game I have no idea what's happening ... how things are triggered, so I can plan ahead". So: no win screen, no badges, no list of past runs. All of it only in real runs; land 0 (tests, tools, bot) is as it was.

| Part | How it works now |
|---|---|
| **Danger levels** | 1 to 10, one more every 8 minutes. Each: everybody 18 % tougher, attacks 8 % larger, a little more harm. New kinds come with a level, not with a minute: 2 Burster, Shield bearer; 3 Stomper, Spitter; 4 Leaper, Howler; 5 Looter, Brute; 6 Dragger and a second side; 8 two bosses; 9 a boss every time. The Warden's fall takes 3 levels off and halves the pace. An older game begins at level 3 at the most |
| **Thick hides** | Come with levels 3, 5 and 7, told one level ahead with the figures (that weapon all its harm, others 35 %); that kind comes 2.5 times as often. Towers, fire and blasts do 45 % (60 % before) |
| **Steps to the Warden** | Beat a big attack; own a weapon that breaks his shell; grow big (3 nests, a machine on level 4 or a Trusted village); 6 Guards; the Warden. The first four each give one of three gifts for the whole run: one for work, one that helps, one for the fight, drawn by lot out of 11 |
| **His weak spot** | Guns, blades, fire and blasts, or Guards: 35 % more harm. Known once you see the pass or a village trusts you |
| **Swaps** | Some villages take much of one good and give much of another at 65 % of its price. One tap sets both. At least one of the six in every run, metal most often |
| **Home** | Only one of the good forest and the good scrapyard is sure to lie beside HQ, the other anywhere at home |
| **Fight skills** | Cost scrap, metal and steel, no longer medicine and clothes (Herb broth and Steel, shared with other branches, stay) |
| **Land with a job** | *(Replaced on 2026-12-29: drawn by lot, on some lands only, for the whole town; see 01.)* Work (machines 30 % faster, things grow back sooner), homes (Houses 25 % cheaper, 1 bed more), stores (half as much again), guard (towers 25 % cheaper, 20 % further). Chosen on the card of the land, can be changed; the building that comes with it comes once |
| **More space** | *(Replaced on 2026-12-29: every land is one of 8 x 9 tiles; see 01.)* Since the evening of 2026-12-27 most lands ARE two squares (16 x 32 m): one name, kind, trait, job, sign on the map and claim, for a quarter more. Woods go with woods first, then with open land; about 20 such lands a run. Villages, the pass and what is left over stay one square; a nest in one half has to be cleared for the whole. A land counts once for the gathering bonus. In a run begun before, a land takes the free square beside it and makes it its own. Each square counts half for the attacks |
| **Town, Plan** | What sets things off and what comes next, with the game's own figures: steps, danger, what the strength of an attack is made of, the next town level, skills, friends, land, winter. When the next attack comes and from where is still not told |
| **Skills page** | Every skill says what it leads to |

**The maths, 250 runs and one course of land (reckoned from the data, not played):**
| Minute | Squares | Level | Attackers | Health all together |
|---|---|---|---|---|
| 12 | 3 | 2 | 7 | 600 |
| 25 | 7 | 4 | 14 | 1,260 |
| 40 | 13 | 6 | 18 | 3,290 |
| 60 | 21 | 8 | 22 | 9,870 |
| 80 | 25 | 10 | 22 | 14,530 |
| 110 | 29 | 10 | 22 | 18,050 |

- The first figures made minute 60 half as strong again (14,250 health); both the levels and the weight of a square were lowered.
- 1 metal costs about 2.7 planks at a village that swaps, up to 30 a day. Before it was 3.4 planks and 3 a day. In 79 of 250 runs one of the three near villages gives metal; the others have to find a far one or take the gift.
- Carrying swapped goods to another village brings 60 coins on a usual day, 661 in the luckiest of 250 runs.
- A forest and a scrapyard both beside HQ: 178 of 250 runs (all before). No forest there: 38, no scrapyard: 34. The first trees and piles beside HQ are there in every run.

### 15b. Information, no advice: in and out
**Asked (owner), while §15 was being built:** "Do not tell me how to play the game, remove the hints of what to. Focus on supplying me with information and I will compile. Anno has input and output."

| Now there | What it shows |
|---|---|
| **Town, In / Out** (was Goods) | Every good: stored, in, out and net a minute, measured over the last three minutes. A tap opens each maker and each user with what it does now and what it can do: machines, gatherers, you, nests, bought; machines, homes, building sites, lamps, sold, and what land, skills, gear and hiring cost |
| **Card of a machine** | What it takes and gives a minute with the people there now, and the same one level higher |
| **Build page** | What a machine makes a minute for each Maker |
| **Town, Needs** | What is stuck, with stored, in and out of the good it lacks |
| **Card of a land** | The figure of each job (+30 %, 1 bed, +50 %, +20 %) |

Gone: "→ do this" under each need, "You could: ..." under Why, "Guards can do this for you", the "Build a Depot" button when all stores are full, "Walk to trees or scrap" at the start, "fits best" on land, and the two skills that "fit now", built the same day. Still there: Help and the pages about a building or a good, which are only seen when they are opened, reasons why something is refused ("Build a Trading post first"), and the guided start, which is off unless it is switched on in the settings.

## 16. How it is all connected (built 2026-12-27)
**Asked (owner):** "More revising for how it is all connected."

**What was wrong:** everything hung on everything. Fuel was in 5 recipes, so steel was 60 % wood. From level 4 every machine cost the same bricks, metal, tools and components. Five ways to play all cost about half wood, half scrap (§10b), so no choice led anywhere.

**The rule now:** a good is made of one raw good, and a machine is raised with the goods of its own chain. The chains meet in three places only: **people** (food, water, and later tools and medicine), **the first building** (wood and scrap, what everybody finds), and **trade** (what you lack is swapped or bought).

| Chain | Makes | Raises | Fights with | Skills it pays |
|---|---|---|---|---|
| **Wood** | planks 3→2, furniture 4 planks→1, fuel 2→1 | Homes, Camp, Trading post, lamps, Sawmill, Lumber Yard | Spear, fire towers | Make |
| **Scrap** | metal 3→1, tools 2 metal→1, steel 3 metal→1, components, ammo | Smelter, Workshop, Lab, Ammo bench, Scrap Yard, Armoury | Guns, armour, gun and cannon towers | Fight, half of Engineer |
| **Stone** | bricks 3→1 | Quarry, Kiln, high levels of stores, Barracks | War hammer, walls, mortars | Town, half of Engineer |
| **Fields** | cloth 2→1, clothes 2 cloth→1, bread 3 food→2, medicine 2 water→1 | Farm, Well, Herb garden, Flax field, Loom | Squads, shoes | Gather, Command |
| **Sulphur** | powder 3→2 | with bricks: Sulphur pit, Powder mill | Grenades, mortars | Powder |

- **Fuel** is for winter, lamps and fire towers. No recipe burns it.
- **A weapon is made better with what it is made of:** Spear II and III planks and furniture, hammer bricks, grenades powder and bricks, guns and the machete steel, tools and components.
- **Trade skills** can be paid with coins alone (others: half). So trade pays for trade.
- **Prices:** levels 2 and 3 weigh what they did, so the start keeps its pace. Level 4 costs a third less (76 raw goods to about 53), level 5 about 80 (was 127), above that as before.
- Quarry, Flax field and Sulphur pit give as much as a Lumber Yard.

**What a way to play is made of** (`python3 tools/balance/chains.py`, section F; before: all about 45 % wood and 45 % scrap):

| Way | Raw goods | Of what |
|---|---|---|
| Guns | 4,270 | scrap 97 % |
| Spears and fire | 2,410 | wood 86 %, scrap 12 % (the Guards' guns) |
| Walls and hammer | 2,810 | stone 71 %, scrap 17 %, wood 9 % |
| Big squads | 2,780 | flax, food, water 64 %, scrap 34 % |
| Powder | 3,640 | stone 52 %, sulphur 45 % |

They are not equally dear: guns cost most and are the surest (see 16b). Whether that is fair has to be played.

**In the game:** Town, Plan, "What pays for what", read from the prices themselves.

**Old games:** goods a machine no longer takes go back to the stores; a building or upgrade that was begun is finished at the price it was begun for. Before this was put right, a save with such an upgrade would not have opened.

### 16b. One more round: the parts to each other
| Link | Was | Now |
|---|---|---|
| **Thick hides and your chain** | One weapon got through, a gun four times out of five; every tower did 45 %. A town of wood or stone had no answer | **Two things get through, from two chains:** the weapon, and one of fire, blasts, Spear, Hammer. "Shotgun II and fire do all their harm, other weapons 35 %, other towers 45 %" |
| **Home land and trade** | Swaps were drawn without looking at the land | What the home land has little of is offered 8 times as often, what it has plenty of is asked for 3 times as often (`trade.json` `lacks`, `rich`). Still a draw |
| **Fighting and its price** | Fight skills were the dearest branch | A fifth cheaper |

Checked over 250 lands with `lacks` 4 (8 now): 39 of 45 lands poor in scrap had a village that gives metal.

**Do they hold?** The same attack on five lands, no player, only what stands there:

| Minute | Danger | With | Held |
|---|---|---|---|
| 12 | 2 | 2 gun towers, 1 Guard | 4 of 5 |
| 24 | 4 | 4 towers, 3 Guards | 5 of 5, gun or fire towers |
| 40 | 6 | 6 towers, 5 Guards | 5 of 5, gun or fire towers |
| 56 | 8 | 8 towers, 8 Guards | 5 of 5, gun or fire towers |
| 24 | 4 | 5 towers on level 2, no Guards | gun 5 of 5, fire 4 of 5 |
| 40 | 6 | 8 towers on level 3, no Guards | gun 5 of 5, fire 4 of 5, about half as long again |

Stone (walls and the War hammer) was not tried: it needs somebody who fights by hand.

## 17. Forks: a run is what you did not take (built 2026-12-28)
Until now a long run ended with every skill learned, and two long runs looked the same. Now every branch has one place where one side closes the other (list in 01, "Strong moves, forks"). The two sides are meant to suit different runs: a lone fighter (Hot blood) or a guarded town (Volley), many cheap machines or few good ones, a bigger land or a quicker one. The page says "or" between them and "You chose …" on the closed one. The same thought is in fast or fine: raw goods in plenty call for fast, scarce ones for fine.
