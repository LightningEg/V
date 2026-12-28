# Depth audit: every section of the game (started 2026-12-28)
**A plan. Built of it so far: trade by quantity and price ([21](21_TRADE_AND_SCARCITY.md)) and the first part of nests.** Every section starts with how good games do it (owner: "Always get how good games do this part"). Owner: "How can we make trading a core of the game", "We will got through each section of the game and do this depth audit / Tell me with your nest ideas what other popular games do", "Donot do arbitrage". Kept or dropped is only what the owner said; everything else is a proposal until answered.

For each section: what it does today, what popular games do, ideas, where it lands in our code. All of it is planned first and built after, because the sections feed each other.

| # | Section | State |
|---|---|---|
| 1 | Trading | first part built, see [21](21_TRADE_AND_SCARCITY.md); contracts, gifts, fame proposed; arbitrage (buy in one village, sell in another) **dropped by the owner** |
| 2 | Nests | prizes, materials and powers built; what a nest leaves on the land and going deeper are open |
| 3 | Weapons and hero | two forms for each weapon built; carrying two that swap by themselves **dropped by the owner** (swaps by hand); armour that does something: offered, not taken |
| 4 | Guards and trips | dangers and the right Guard, group filled by the game, own thing for each place: built |
| 5 | Attacks and defence | what attackers leave, more for a clean defence: built; towers and walls stay as they are (owner) |
| 6 | Production chains | fine goods: built; craft, second recipes and neighbours not wanted (owner) |
| 7 | People and houses | the town hires, upgrades and builds homes by itself (switch): built; no talents, no kinds of houses (owner) |
| 8 | Land and the Map | asked: stays as it is (owner) |
| 9 | Skills | fewer and bigger, a new thing at level 3, pairs, a list the town buys from: built; nothing is taken back (owner) |
| 10 | The second city | the cart decides by itself, the city you are not in grows, Salted fish: built |

## Rules for every idea
Nothing makes attacks harder. No attack button. No advice, no badges. What costs nothing runs by itself, with a switch. No new button at the bottom of the screen. One plain line where a thing is met. Routes and prices stay automatic.

## The one new system: special goods
Villages, nests and trips all give things nobody can make. Instead of three systems there is one, grown out of the machine parts (`sim_trips.gd` `parts`): **a special good makes one kind of thing you own better, without an end.** They take no room in the stores, lie on one shelf in Gear, and are used by themselves (switch in People, By itself).

| Special good | Comes from | Makes better |
|---|---|---|
| Machine parts | trips (built) | machines, towers, wagons |
| Hard oak | Timberhold | houses and stores |
| Blue steel | Ashforge | guns |
| Fine seed | Greenrow | farms and food |
| Runner sinew | nests with Runners | shoes and quick weapons |
| Thick plate | nests with Stompers | armour, walls |
| Burst gland | nests with Bursters | grenades and the Mortar |

Names, amounts and what the three far villages give are open. To settle first: a weapon can already be raised with gun parts, so blue steel must add to that and not replace it.

## 1. Trading
**Today:** Traders take what is over to one village and bring back what is short. Villages have levels 1 to 4 by coins paid (`trade.json` growth) and friendship by volume; they pay less for what they got lately (`tired`).
**Others:** Civilization VI: small states give steps of bonuses and one of their own. Against the Storm: standing grows with trade and pays better. Anno 1800: specialise, swap for what you lack. Northgard: enough trade makes a lasting ally.

| Idea | What the player sees | Where it lands |
|---|---|---|
| **Villages grow into what you feed them** | The village card says what it is becoming and its gift to the town | `sim_neighbors.gd` growth: count by good as well as by coins; levels go on past 4 |
| **Famous for a good** | "Famous for bread: every village pays 12% more" | a count for each good sold, a factor in `_sell_factor`. It works against `tired`, so one good sold a lot becomes a real choice |
| **Special goods of villages** | A Trader comes home with it | on the way back of an ordinary trip (`sim_trader.gd`), one for so many coins of trade |
| Big deals, one of three (later) | the orders of today, with a machine, people or land as the prize | `sim_orders.gd`; no time limit |
| Real wagons (later) | | `sim_trader.gd` |
| A village joins you (last) | | needs its own plan |

### The best part of each game, and ours (proposal, first figures)
| Game | Its best part | In ours |
|---|---|---|
| Civilization VI | Steps of gifts, one ally is the closest | Each village has one gift that grows with its level; the player names one Best friend, whose gift counts twice |
| Against the Storm | Every trade raises standing | One bar for each village, filled by every sale. It replaces today's two (friendship by points, growth by coins) |
| Anno 1800 | Be good at one thing | Famous good: +1% price in every village for each 100 sold, no end |
| Bannerlord | Workshops in other towns (not its buying and selling between towns: dropped) | A workshop of yours in a village: it works with what your Traders sell there, they bring home what it made |
| Northgard | Enough trade makes an ally for good | At the top level the village joins: its land, people and gift are yours |
| Hades | The reward is shown before | Three deals with a picture of the prize, take one, no time limit |
| Valheim | A power that stays | The gift stays for the whole run, also when trade stops |
| Monster Hunter | Gear of what was won | Hard oak, blue steel, fine seed go into houses, guns, farms |

Gifts: Timberhold builds 20% faster; Ashforge weapons 15% harder; Greenrow farms 30% faster; Stonewatch walls and towers 30% stronger; Highfort Guards cost half; Lastport Traders carry half as much again.

## 2. Nests
**Today:** four strengths, cleared once, stronger gives more of the same (metal, steel, components), a bonus for speed, then the land.
**Others:** Hades shows the reward on the door. In Valheim each boss gives a lasting power and opens the next stage. In Monster Hunter gear is made from what was beaten.

**Looked up again before building (2026-12-28):** Hades puts the prize on the door and keeps a room short. Heroes III: a place with a known treasure, more guards, more gold (10 Nagas 4000, 15 Nagas 6000). Northgard: the den belongs to the tile you want. Valheim: a boss leaves a power for good. Against the Storm: better glades are more dangerous, and players skip those whose content they cannot see. So: everything shown before, clearly more for a stronger nest, something that stays.

| Idea | What the player sees | Where it lands |
|---|---|---|
| **Every nest its own prize** | A picture of it on the Map and on the nest's card | rolled once from the seed, `reward_of` in `sim_nests.gd`; `map_layer.gd`, `nest_card.gd` |
| **Monster materials** | They fly up like other goods | special goods, by the kinds in the nest |
| **A power from a Deadly nest** | Pick one of three, kept for the run | the choice stays open until made; effects through the figures the skills already use |
| It leaves something on the land (later) | | `places` in `land.json` already do this (metal vein, black soil) |
| Going deeper (later) | | as the stages of trips |

## 3. Weapons and hero
**Before:** seven weapons, each with a strong move by itself; a better mark was mostly more damage; one in hand, swapped by hand.
**Others:** Hades lets you pick one of three changes to how a weapon works. Vampire Survivors: a full weapon and the right thing become a new one. Brotato: several weapons at once. Monster Hunter: each monster's parts open a path of their own.
**Asked and answered by the owner:** forms yes; "Give and take plus I swap weapons depending on situation"; changing a form for a price, yes. Two weapons that swap by themselves and armour that does something were not picked.

## 4. Guards and trips
**Before:** a trip added up strength; any Guards would do; five places, all with the same three machine parts.
**Others:** WoW garrisons: a mission shows its threats, followers counter them, the table shows the chance before sending. XCOM: a promotion is a choice of two abilities. Fallout Shelter: the longer someone stays out, the better the finds and the greater the danger. Darkest Dungeon: who goes matters more than how strong they are.
**Asked and answered by the owner:** see 05.

## 5. Attacks and defence
**Before:** a beaten attack paid coins, a boss a few goods; levels make towers stronger, never different.
**Others:** Kingdom Rush: the last upgrade of a tower is a choice of two, and a wave called early pays. RimWorld: raiders carry loot, more with a bigger raid. Orcs Must Die: traps that help each other. They Are Billions: layers of walls at narrow places. Thronefall: a choice at every tower upgrade.
**Asked and answered by the owner:** see 05.

## 6. Production chains
**Before:** every good has one way to be made and every piece is the same.
**Others:** Factorio: machines make pieces of higher quality now and then. Satisfactory and Against the Storm: several recipes for one good. Anno 1800: specialists swap what a building uses.
**Asked and answered by the owner:** see 05.

## 7. People and houses
**Before:** jobs run by themselves; hiring, better homes and new homes were all by hand.
**Others:** Dawn of Man: rules for what is kept, the people do the rest. Dwarf Fortress: a manager's orders with conditions. Timberborn: places filled by priority. RimWorld, Fallout Shelter: people with talents of their own. Anno 1800: homes that ask for more with every level.
**Asked and answered by the owner:** see 05.

## 8. Land and the Map
**Today:** 64 lands, each with one small gain, four jobs, special places, nests with a prize of their own; claimed by hand.
**Others:** Northgard: land is looked at first, dearer each time, the special ones are guarded. Civilization VI: natural wonders make a place worth planning for. Against the Storm: a glade is opened for a risk and a pick. Dorfromantik: what matches its neighbours pays.
**Asked and answered by the owner:** nothing of it, see 05.

## 9. Skills
**Before:** 74 skills with one to five levels, most of them a few percent more of something.
**Others:** Hades: few upgrades that each change how you play, and boons of two gods that only come together. Game Maker's Toolkit on skill trees: percentages are dull, new abilities are not. Frostpunk's Book of Laws: a choice closes another for good. Civilization VI: policies that work better beside each other.
**Asked and answered by the owner:** see 05.

## 10. The second city
**Before:** one cart you had to set up good by good; the other city stood still; only sulphur and powder were its own.
**Others:** Anno 1800: each region makes what the other cannot, and people at home want it. Factorio Space Age: a platform brings by itself what is asked for. Oxygen Not Included: the second colony is lively, but looking after two at once tires people. Frostpunk 2: a colony goes on by itself and sends its goods home.
**Asked and answered by the owner:** see 05.

## How it all turns
Clear a nest: material, prize, land. The land makes goods. Goods go to a village: it grows, the good gets famous, a special good comes back. Special goods make weapons, machines and lands better. Better weapons clear stronger nests.

## Order of building (proposal)
1. The shelf for special goods, with the machine parts moved onto it.
2. Nests: prizes on the Map, materials, powers.
3. Villages: growing by what they get, fame, their special goods.
4. The later ideas, once the owner has played 1 to 3.

**To watch:** late towns already make 40 to 50% more since the last round ([02](02_ECONOMY_BALANCE.md)). Gifts and special goods rather than coins; measure late towns before and after each step.
