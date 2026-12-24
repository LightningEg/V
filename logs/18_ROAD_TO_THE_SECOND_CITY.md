# 18 · The road to the second city: gameplan (2026-12-24)

**All five steps (§3 to §7) are built and were tested on the desktop on 2026-12-24 (evidence: CHANGELOG, "The big test round"). None was played on a phone.** Written from the owner's notes of 2026-12-24 (§9). Numbers marked *start* are first guesses, to be tuned in play. How it is made in code: §11.

## 1. The game in one line
**Better people open better weapons, better weapons and a trained team beat the boss at the pass, and the pass opens a second city with goods, weapons and skills the first one can never have.**

```
 homes ──► SETTLERS ──► Command skills ──► squads clear the rim ──► steel, components
                                                                        │
 PIONEERS ◄── pass opens ◄── THE WARDEN ◄── heavy weapons + squad ◄── ENGINEERS
    │
    └──► found the second city ──► powder ──► blast weapons + Powder skills ──► the next boss
```

Every arrow gives something new to *do*, not only a bigger number. Nobody is told to walk this road: a player may stay in the valley for ever (free play stays).

## 2. What the game does today
| Finding | Evidence |
|---|---|
| **Walking in circles beats everything.** With the first weapon, without ever reacting to a warning, the hero takes no damage from 10 of the 12 kinds of infected, the bosses Crusher and Spewer among them | §3, measured |
| **A boss falls to the first weapon** in 25 to 43 seconds | §3, measured |
| **Better weapons are hardly better.** Damage per second on one enemy: machete 22, spear 23, rifle 25, hammer 28, long rifle 32 (shotgun 16, but on many) | `data/combat.json`: damage / (windup + recover) |
| **Troops cannot be sent.** All Guards share one order, Defend or Follow me. The five trips beyond the valley are decided by adding up strength; nobody sees a fight | `sim_guards.gd`, `sim_trips.gd` |
| **Tiers give nearly nothing.** Engineers bring a second newcomer a day, a bigger HQ store and a new HQ look. Every person may do every job. Pioneers cannot be reached: they need a radio blueprint that does not exist | `sim_growth.gd`, `sim_station.eligible`, `sim_housing.update_settlement_tier` |
| **An old army and frontier lie hidden in the code**, with fights decided by dice | `sim_army.gd`, `sim_expeditions.gd`, `sim_frontier.gd` |

## 3. Fighting: make the player move with a purpose
**Built 2026-12-24, not yet played on a phone.** No boss can guard a city while circling beats it.

### Why circling worked
An enemy stood still for its whole blow and aimed at where the hero *was*. The hero walks 4.4 m/s, 3.1 while striking; all but the Runner were slower than that. So every blow landed behind him. The Crusher was harder because its ring is around itself: that is the kind to have more of.

### Two rules that fix it (built 2026-12-24)
1. **Lunge:** a melee enemy jumps forward in the last 0.2 s of its blow (0.8 to 1.6 m). It never goes through a wall.
2. **Lead:** spits, leaps, hooks and charges aim at where you are going. Changing direction beats them.

The rings also grew: Crusher 2.6 to 3.4 m (wider than the machete reaches), Spitter 1.1 to 1.6, Spewer 1.4 to 1.9, Rammer 1.15 to 1.5.

Damage taken in one fight (the hero has 100 health; average of 4 fights of at most 60 s, starting machete):

| Against | Circling, before | Circling, now | Reading the warnings, now |
|---|---|---|---|
| Crusher | 0 | 252 | 0 |
| Spewer | 0 | 145 | 0 |
| Rammer | 2 | 190 | 0 |
| Brood mother | 42 | 493 | 74 |
| 3 Walkers + 3 Runners | 0 | 27 | 9 |
| 8 mixed | 18 | 99 | 15 |
| 7 mixed + Crusher | 60 | 342 | 18 |
| 2 Stompers, 2 Leapers, 2 others | – | 126 | 9 |

*Desktop, simulation only.* "Reading" is a bot that steps away 0.2 s after a warning begins; a person on a phone is slower. Both bots won every fight in the table. With the spear: Crusher 378 circling and 0 reading; the Rammer costs the reader 51 and is not always beaten in 60 s. **Short of the goal:** six weak ones (3 Walkers + 3 Runners) take only a quarter of the health of somebody who circles. Probe: `tests/audit/kite_probe.gd`.

### Each enemy asks for a different move
| Enemy | What it does | What you do |
|---|---|---|
| Walker, Brute *(changed)* | Lunges | Step back |
| Runner *(changed)* | Faster than you, short jump | Turn and hit it |
| Spitter *(changed)* | Aims ahead and leaves a puddle for 4 s | Change direction, lose that ground |
| Shield bearer | Stops blows from the front | Get behind it, or hit it hard |
| **Stomper** *(new)* | A small Crusher: a ring around itself | Get out, then back in |
| **Leaper** *(new)* | Jumps onto where you are heading | Turn round |
| **Dragger** *(new)* | A line on the ground, then a hook drags you into the crowd | Step sideways |

- **Small packs instead of a random mix:** Dragger + Stomper, Bearer + Spitter, Howler + Runners. Waves stay unannounced.
- **Bosses take turns between two attacks.** The Crusher adds an outer ring, so sometimes the safe place is close to it. Spewer and Rammer stamp when you stand at their feet, the Brood mother spits from afar.
- **At most three strike the hero at once**, so a phone screen stays readable.
- **Guards leave rings and puddles.** Without this the new blows would wipe out squads.
- **No dodge button for now.** Walking alone was enough in the test. Add one only if play on the phone asks for it.

### Whom they go for (built 2026-12-24)
1. **The town is the biggest target.** On the way they take whoever is near *and can be reached*.
2. **Whom they cannot get at they let be.** Somebody behind a wall, at once; somebody they follow for 2.4 s without coming nearer, for the next 6 s. Then they go for the town.
3. **Whoever hits them draws them,** hero or Guard, also from beyond their sight and while they gnaw at a house, for 4 s after the last hit. Then they come through the wall too. So nobody is hit for free.
4. **A tower** only draws those who have nobody to fight.
5. **A nest** comes out up to 12 m to whoever shoots it from outside, and walks home afterwards.
6. A Looter with your goods only runs.

### Weapons that matter (step 3)
Every weapon gets marks: **I, II (1.6 times the damage), III (2.5 times)** *(start)*. Marks come from Engineers and Pioneers (§5), not from a drop. Heavy blows (hammer, shotgun, long rifle, cannon tower) also **crack shells** (§6).

**Done when:** blind circling costs at least half the hero's health against every boss and against groups of six or more; the reading bot loses less than half against the same ones; the owner finds it harder but fair on the phone. *(Bots: yes, but for the weakest group of six and the Rammer with a spear. Phone: open.)*

## 4. Troops: send a squad
**Built 2026-12-24, tested on the desktop, not on a phone.** On "Safe" a squad won every one of the test runs with nobody lost; two Guards on "risky" won as well (one run each), so the guess is careful. The Warden, the roads and the trips beyond the valley keep their own cards.

**Tap a land on the Map, choose how many go, tap Send.** The strongest go first. What they do follows from what is there:

| There is | The squad | Brings back |
|---|---|---|
| Unseen land | **Scouts** it and its neighbours | What lies there, how strong the nest is |
| A nest | **Clears** it | Steel, metal, components; the land can be claimed |
| A special place | **Fetches** what is there | The find |
| A trade road | **Guards** it (exists today) | Open trade |
| The Warden | **Fights beside you** | The pass |
| A place beyond the valley | The five trips of today, on the same card | Machine parts |

- **They really walk and really fight,** with the same rules as beside the hero. You can watch, join in or stay at home.
- **Before you send:** Safe, Risky or Too strong, and what it costs. The word comes from what a scout saw; without one it says Unknown.
- **On the way:** a small picture on the Map with their health, and one button: Come home. They turn back by themselves at a third of their health.
- **It costs** 2 bread for each Guard (4 plain food while there is no bread) and the ammo they shoot, so the farm and the ammo bench feed the army.
- **Stakes:** outside, a Guard can die for good (rule of today). One who comes back from fights earns up to three stripes (after 1, 3 and 6 won fights), +10 % health and damage each *(start)*. Who defends the town while they are gone is your choice.
- **Size:** 12 Guards as today. One squad at first, up to three with Command skills.

**In code:** Guards who keep a road already have an order of their own (`g.road`); a squad order follows that pattern, and a nest wakes for whoever is sent to it. The hidden army with its dice fights comes out before step 5, when saves change anyway.

**Done when:** a squad of four clears a near nest while the hero stays at home; "Safe" loses nobody in 9 of 10 tries; a save in the middle of a mission goes on the same.

## 5. People: what each tier gives you
**Built 2026-12-24, tested on the desktop, not on a phone.** Each tier brings **stronger hands, a new branch, and something only they can do.**

| Tier | Their home wants | Work | Opens | Only they can |
|---|---|---|---|---|
| **Survivors** | Food | 1x | The town of today | – |
| **Settlers** | + water, House | 1.25x | **Command** skills: more and bigger squads, scouting, stripes | – |
| **Engineers** | + tools, medicine, clothes | 1.6x | **Engineer** skills: lasting gear, thicker walls, towers that reach further, better marks | Be **Master** of one kind of building |
| **Pioneers** | + components | 2x | Weapon mark III | **Found the second city** (step 5) |

*Work factors are a start. Shortage never takes a tier away (rule of today).*

**Masters** fit "10 or 15 people and specialise them": one Engineer looks after all buildings of a kind. They work faster, and he adds one thing nobody else can make:

| Master of | Adds |
|---|---|
| Workshop | Weapons of mark II (1.4x damage), with a Pioneer mark III (1.9x) |
| Ammo bench | Rounds that crack shells |
| Smelter | Hard plates: the best armour |
| Farm | Field rations: a squad heals on its way |
| Herb garden | Field kits: a Guard who falls outside is carried home, once per trip |

You will have more kinds of buildings than Engineers. That is the choice. The game picks the best person; you only pick the building.

**The way there:** 6 people in supplied Houses, then 8 with one House of level 2, then 6 in Houses of level 2 with one of level 3 that has components.

**Left out:** the scouting post for Settlers. The Map already says Safe, Risky or Too strong to everybody.

**Tiers open only new things.** No building, skill or good of today gets locked.

**Done when:** the player can say in one sentence why they want the next tier; a town of 15 people reaches Engineers and Pioneers.

## 6. The Warden: the boss at the pass
*(Built 2026-12-24, tested on the desktop, not on a phone.)* Stands at the far edge of the valley from the first minute, on the Map with four skulls. It never comes to the town. You can walk up early, and you will lose.

**Hard without weapons and a team, but never locked** *(all numbers start)*:

| Its trick | What it asks for |
|---|---|
| **A shell** lets one fifth of the damage through. Three heavy blows, three shots of a shotgun or six of a rifle break it for 12 s; then it grows again | **Weapons** |
| **Heals 15 health a second** while the shell is whole | Machete through the shell: 22 x 0.2 = 4 a second. The first weapon can never win |
| **Two holes** left and right let out Runners and Stompers until somebody stands on them | **A team:** one squad on each side |
| **Rings, a charge and hooks in turn** | **Moving well** (§3) |
| **Gets all its health back** when everybody has left (6 s; it walks home meanwhile) | One good try, no wearing down over days |

6,000 health. A hero with a mark II weapon and six good Guards should need two to three minutes. First win at about 60 to 90 minutes of a run.

**What you get:** the pass opens. Bosses of the waves still give no prizes (owner, 2026-12-23); only a boss at a pass opens something.

**Tried with a bot that reads the warnings (100 health, 4 fights each):** machete alone 0 of 4; hammer alone 0 of 4; hammer III with skills, alone 1 of 4; hammer II with skills and 4 Guards 4 of 4 in 2 to 3 minutes; grenades and 6 Guards 2 of 4. **Guns work on him (owner, 2026-12-24):** the hero's shots crack the shell and go deeper while it is broken (`data/warden.json` `guns`). With skills and 4 Guards: rifle II 3 of 4 in about 2 minutes, shotgun II 4 of 4 in 2 to 4 minutes, long rifle II 3 of 4 in 1.5 minutes (before this change). A gun without a team never won (0 of 4 each, also mark III).

**Done when:** the machete alone never wins; a bot with mark II and six Guards wins at least 7 of 10; without Guards at most 1 of 10.

## 7. The second city: Saltmarsh
**Built 2026-12-24, tested on the desktop, not on a phone.** What differs from the plan: Guards do not ride along with the convoy and nothing attacks it; mines come with a skill of the Powder branch, not as an item.

**Three Pioneers and a cart of goods go through the pass and found a harbour town.** It lies right behind the pass, close to home (owner). You walk there; no loading screen, no second game. The same building rules, a different problem:

| | The valley | Saltmarsh |
|---|---|---|
| Has plenty of | Wood, scrap, food | **Sulphur**, stone, water |
| Lacks | Sulphur | Scrap, and nearly all wood |
| Makes | Planks, steel, tools, clothes | **Powder** |
| Needs from the other | Powder | Steel, planks, clothes |

**Powder is what the expansion is for:**
- **Weapons:** a grenade launcher, mines, and a mortar tower for both cities.
- **A sixth skill branch, Powder:** bigger blasts, burning ground, breaking nests from outside.
- Without powder nobody beats the boss of the next pass.

**Convoys** carry goods both ways through the pass. You set what goes and how much stays, as in Trade today. Guards can ride along.

**What is out of sight is not worked out (owner: "what minecraft does").** Yes, that works, and it is the reason the game can stay fast with two cities. With one difference: in Minecraft a far place stands still, and then a second city would be worth nothing while you are away.
- **The city you are in** is played in full, as today.
- **The other one goes by its books:** every ten seconds a few sums instead of ten steps a second for everybody in it. It makes and uses what it did on average over its last three days, never more than its stores hold, and only while the game is open. It is not attacked and does not grow (approved by the owner).
- **The pass is where it changes over:** a gorge some seconds long, from which you see neither town. The books are closed and the people stand at their work before you come out.

*This bends one rule:* goods are carried by people you can see. In the city you are not in, they are counted. Approved by the owner on 2026-12-24.

**Later, the same pattern once more:** a pass, a boss, one land with one good of its own, one kind of weapon, one skill branch. For example the Heights: copper, power, machines without fuel. Not planned in detail before Saltmarsh is fun.

**Done when:** both cities need each other for 30 minutes of play; goods are never lost or made up between them; a save holds both; the frame time is that of one city.

## 8. Order of work
Each step can be played on its own. The owner tests once, at the end (2026-12-24), so the steps follow each other without a pause.

| Step | What | Why here |
|---|---|---|
| **1. The fight** *(built)* | Lunge, lead, puddles, whom they go for, Guards leave rings; Stomper, Leaper, Dragger, packs | Everything later rests on it. Smallest step, felt at once |
| **2. Squads** *(built)* | Send, scout, clear, fetch, come home; stripes | Gives the rim a purpose and trains the team |
| **3. Tiers** *(built)* | Work factors, Command, Engineering, Masters, weapon marks, Pioneers can be reached | Now there is something to spend better people on |
| **4. The Warden** *(built)* | The boss, his shell, the holes, the gate | Puts 1, 2 and 3 to the test together |
| **5. Saltmarsh** *(built)* | Second map, books, convoys, powder, the Powder branch | The biggest step; worth it only if 1 to 4 are fun |

**Biggest risks**
- **The phone.** No speed has been measured on one. Step 1 changes how much happens in a fight, so measure it there.
- **Tests.** The gate was red on `main` before this work and still is: about 40 suites expect old prices, three levels or the hidden army. Until they are written anew, a new fault is found only by comparing with `main`.
- **Screens.** Squads, tiers and convoys all want buttons. Rule: no new button at the bottom. Squads live on the Map, tiers and Masters in People, convoys in Trade.

**Left out on purpose:** decorations (owner); prizes from wave bosses (owner); unlocks from run to run, events with choices and music, which were in the review and got no answer. They can come later without changing this plan.

## 9. The owner's words (2026-12-24)
> "for destination, you can unlock weapons, or another city like anno 1800, getting stronger allows me to expand, but the other expansion needs to unlock something like a weapon or a skill branch"
> "I need to develop the mechanism of sending troops out for exploration or clearing"
> "the people point is good, what does each tier do for me? better people mean faster production but what also? maybe they give me something or access to something like a skill branch"
> "I dont care about decorations now"
> "I like having a boss that is very hard to defeat early without good weapons and a team that unlocks a new city"
> "currently I can run circles around the enemies and space them, i only struggled with the boss that dead aoe dmg around him, so maybe more enemies where they force you to manuever"

After the plan:
> "yes build the new fights, and your suggestion for the second city"
> "enemies should also ignore me if they cannot reach me, lets say they drop aggro if they cannot hit me and switch targets with the city being the biggest, but they should attack whoever is attack them, so that they arenot on a building and me hitting them freely, they need an aggro system"
> "I kinda wish the second city to be close to the base, maybe we can do what minecraft does, nothing computes if it is out of sight, would that work for optimsiation"
> "I want a lightning fast game"
> "do not focus on testing, we test once when I tell you at the end. architect and build, donot test again after this round"

Chosen by the assistant, open for change: all names and numbers, Masters, the tricks of the Warden, Saltmarsh and powder, the order of work.

## 10. Questions for the owner
Both answered on 2026-12-24: the city you are not in runs by its books, safe and without growing; the fight is built. Nothing open.

## 11. The blueprint in code
**One save, two towns, one of them asleep.** A whole town was already one saved record, and loading a save already builds every picture from it. So a city that is away *is* a saved record, packed into a few bytes, plus a small book of its stores. Nothing of it exists in the running game: no people, no pictures, no steps.

| Piece | Where | What it does |
|---|---|---|
| Which city this is | `sim_land.gd` `city` ("" = the valley) | Lands, what grows, where the pass lies, what cannot be built. Saved with the land |
| The other city | `sim_cities.gd` | Packed record, its books, what each side keeps back, the convoy. Optional save field `cities` |
| Founding | `sim_cities.found()` | Three Pioneers and the goods leave; a fresh town with its own land is made and packed |
| Crossing | `world_cities.gd` | Dark for a moment: this town becomes a record (checked before anything is given up), the hero's things move over, the books are entered, the other record is loaded like a save |
| Books | `sim_cities.step()` | Every ten seconds: homes eat, machines turn what is there into what they made on average in the last three days. Whole units only, never more than fits |
| Convoy | `sim_cities.step()` | One cart on the real road to the pass. In the city you are in you see it; beyond the pass it is a few seconds and the books |

- **What goes with the hero:** health, weapons, what he wears and carries, skills, coins, the time of day, the town's tier and plans.
- **What stays:** people, Guards, stores, buildings, nests, attacks to come, villages.
- **Nothing is made or lost at the pass:** what finds no room stays on the cart.
- **If the other town cannot be read**, nobody goes anywhere and this town plays on.

The old hidden army, expeditions and frontier code stays in for now: taking it out touches old saves and forty checks, and that is for the round when the tests may run again.
