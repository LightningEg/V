# Eleven mechanics against the game (2026-12-29)
**A check and a list to choose from. Built of it so far: one monster (card 7, "Stoneback").** Owner: "Test this against the game and figure what we xan do", with eleven pages about what makes games fun; and "keep looking at something and adding and refining it, like the system of fighting ... multi-combos inside one fight". The pages were compared with the code and the figures in `data/` as they are today, not with older documents. What the pages say is put in our own words.

Rules that hold for every idea: no attack button, nothing makes attacks harder, no advice, no new button at the bottom, weapons are swapped by hand, a surprise is never sold for money.

## The result
| Card | What it asks for | In the game | |
|---|---|---|---|
| 9 Danger that shows itself | About half a second of warning, a quick blow, an opening after it | Every monster winds up (0.4 to 1.1 s, bosses 1.0 to 1.4 s) and stands open after it (0.5 to 3.2 s); rings and lines on the ground show where it lands | **strong** |
| 7 Hard counters | Three kinds that beat each other, clear shapes, mixed groups | Shield (walk round, hammer, steel rounds), thick hide (the right weapon), now **stone (only close blows)**; packs are mixed; five dangers on trips, each wants its kind of Guard | **strong** |
| 1 Risk and reward | Safe beside risky, about three times the prize, the danger shown first | Four strengths of nests, prize shown on the Map (goods worth 120, 240, 480, 900); trips with stages, the card says who wins; "Bring them now" for coins | **strong** |
| 5 Pick one of three | It changes how you play, the game waits, never three alike | Powers of Deadly nests: one for fighting, one for living, one for the town, twelve in all; it waits as long as you like. Too rare: only from about three nests in a land | good, rare |
| 6 Things that work together | Labels, a third of all upgrades react to others, multiply | 8 pairs among 44 skills. The 12 powers, the two forms of weapons and the parts react to nothing | half |
| 8 One thing, two uses | Scarce, earned by playing well, both uses tempt | Coins (Guards, gear, goods, help), iron rounds, Guards at home or away. Nothing you earn *in* a fight has two uses | half |
| 3 Combo | A short clock that hits refill, a multiplier, a loud streak | Skill "Hot blood": each kill 10 to 24% harder, up to five, 8 s. **The screen shows nothing of it.** The strong move comes with every fourth blow, whatever you do | half, unseen |
| 15 Surprise | Always something, about 1 in 20 is huge, sure after 30, over in a moment | Attacks leave materials; on top of that **half of the time nothing**, else gun parts or a machine part. No big one, nothing sure | half |
| 4 Perfect timing | A small window, three times the effect, ordinary play still works | Nothing. Leaving a ring early or at the last moment is the same | **missing** |
| 10 A short time of power | Rare, ten seconds, enemies run, the last three seconds warn | Nothing. "Blood rush" (35% for 4 s) is small | **missing** |
| 2 Press your luck | A pot that grows, take it any time, lose it all on a slip | Nothing. "Go on or come home" for Guards on trips was offered on 2026-12-28 and not picked | **missing** |

What is missing is all in the same place: **the fight itself pays the same whether you play it well or badly.** Timing, streaks, a big moment.

## Built now: the Stoneback
Shots bounce off, whoever fires. Close blows hurt it and wear its stone down (six of a fist or a gun's butt, three of a weapon made for blows, one strong move and a blow). Then it stands open for 2.6 s and everything hits it half as hard again. So one fight has two halves: go in, break it, step back, let the guns have it.
- Nobody presses or swaps anything: with a gun in hand you strike with its butt when you stand beside one. A weapon made for blows is twice as quick, so changing weapons (by hand) pays.
- Guards shoot the others first and go in when only stone is left.
- Towers, fire and blasts do a fifth of their harm to it and wear the stone down as they go: a town that lives by its towers is not helpless.
- It takes the place of others: the strength of an attack is the same as before. From danger level 4, in some nests of the rim, small groups and on roads.

## What we can do next, the best first
| | Idea | What you would see | Where it lands | Size |
|---|---|---|---|---|
| **A** | **At the last moment** (card 4) | Step out of a ring just before it lands: a flash, and your next blow is the strong move. Stepping out early is as safe as today | `sim_combat.gd` knows who stood in a ring; `sim_moves.gd` makes the next blow the strong one | small |
| **B** | **A streak you can see** (card 3) | A ring round you fills with kills, broken stone and last-moment steps, and empties in a few seconds. The fuller, the harder you hit. The same thing twice counts less. The skill Hot blood makes it longer | grows out of `heat` in `sim_moves.gd` | small to middle |
| **C** | **Ten seconds of power** (card 10) | Now and then a strong attacker leaves something that glows. Walk over it: ten seconds nothing hurts you and small ones run away; it blinks for the last three | once in a big attack at most; `sim_raids.gd`, `sim_moves.gd` | middle |
| **D** | **A big one now and then** (card 15) | Every beaten attack and every trip leaves something, 1 in 20 a great thing, sure after 30. One second, one picture | `raid_leaves` in `sim_spoils.gd`, a count in the save, `won_moment.gd` | small |
| **E** | **Powers that know each other** (card 6) | Among the three powers one often belongs to what you have, and says so ("with Chain blast: ..."). About six pairs | `nests.json` powers, `offers` in `sim_spoils.gd` | middle |
| **F** | **One more nest** (card 2) | What nests give lies on your back until you are home. Each further nest without going home makes the pot half as big again. Fall, and the pot is gone, never what the town has | `sim_nests.gd`, `sim_spoils.gd` | middle, takes something away that is safe today |

A, B and C belong together: the last-moment step feeds the streak, the full streak is the loud moment. D is separate and quick. For card 8 nothing is proposed: a store of "fight points" with two uses would need a button.

**Not proposed, because the owner said no before:** a bigger prize for calling an attack, "go on or come home" for Guards, towers with two forms, a pick of finds with new land, weapons that swap by themselves.

# How it should all be linked (owner, 2026-12-29)
"Eventually we want it all to be linked, how we design weapons matches the monsters / Your early game shapes how you want to progress / Currently i feel like I can fight anyone / But i cannot protect my roads unless I build my walls for example".

## Where links hold today, and where they are loose
| Link | Today | |
|---|---|---|
| **Walls → Guards → roads → trade** | Raiders close a road; only Guards or the hero open it, and a Guard on a road does not stand at home. So walls and towers are what sets Guards free | **holds.** The owner's own example: this is how the others should feel |
| Raw good → weapon | Every chain has its arm: wood the spear, stone the hammer, scrap the guns, powder the grenades; each gets better with goods of its own chain | holds |
| Weapon → monster | Thick hides, but only from danger level 3 on, only one to three kinds, and **drawn at random**: nothing you chose has to do with it. Shield and stone ask for a way to fight, not for a weapon | **loose** |
| Land → monster | The same mix of kinds in every nest of the rim, whatever the land is | **missing** |
| Start → way to play | Everybody begins with the same machete, and it is good enough for nearly everything for a long time | **missing** |
| Monster → weapon | What monsters leave pays for the two forms of a weapon | holds, but not with the monster the weapon is for |

"I can fight anyone" has three reasons in the figures: the first machete does the job, the wrong weapon still does a third even through a hide, and falling costs one walk home and some wear on the gear.

## The chain to aim for
**The land you begin with** gives a raw good, the good gives **a weapon**, the weapon is right for **some monsters**, those live in **some lands**, beating them gives what makes **that weapon** better and the next land. For the monsters you are not made for there are Guards, trade, or a second chain. Then the early game decides the way, and no way is closed.

| | Step | What you would see | Where it lands | Size |
|---|---|---|---|---|
| **L1** | **Every land has its own monsters** | Woods: Leapers and Runners. Open land and rocks: Stonebacks and Stompers. Scrap land: Shield bearers and Draggers. Fields: Spitters and Bursters. The Map shows them, so the land you want tells you what you need | `rim_nest` in `sim_nests.gd`: weights for each kind of land instead of one mix. New runs only | small |
| **L2** | **The right weapon for each monster** | One weapon is made for each kind: half as hard again. The others do clearly less. Only in nests and camps, where you go because you want to; attacks on the town stay as they are | `sim_hides.gd` already does this for hides: a fixed table for nests instead of the draw | small to middle, needs figures |
| **L3** | **Your first weapon is a choice** | At the start one of three: machete, spear or hammer. It fits the monsters of other lands beside yours, and its raw good is the one you want first | start of a run, `sim_gear.gd` | small |
| **L4** | **A monster leaves what its weapon needs** | Stonebacks leave plates, plates make the hammer; Leapers leave sinew, sinew makes the spear | `materials` and `forms` in `data/` | small, only figures |
| **L5** | **Roads and walls, seen** | The road's card says how many Guards home can spare with the walls and towers it has | `sim_guards.gd`, the road card | small |

**Built on 2026-12-29: L1, L2, L3 and L4 (rules in [01](01_GAME_DESIGN.md), last chapter). L5 on 2026-12-30, and more than it says: towers keep raiders off a road.**

L1 with L2 answers "I can fight anyone" without making a single attack harder. L3 then gives the early game its weight. The moments A, B and C above make each of these fights better to play; they do not depend on this chain.
