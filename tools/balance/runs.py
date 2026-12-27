#!/usr/bin/env python3
"""The maths of danger over time, of the Warden, of swaps, and of how much one run differs from another (logs/19 §11-13).
Run:  python3 tools/balance/runs.py [project folder]
Sections A, B and D read the data files. C and E are a model of a PROPOSAL: nothing of it is in the game.
Left out everywhere: walking, food, winter, how well somebody plays."""
import json, sys, os, random, statistics as st
from collections import Counter
ROOT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "../..")
load = lambda n: json.load(open(os.path.join(ROOT, "data", n + ".json")))
C, W, N = load("combat"), load("warden"), load("neighbors"); R, EN = C["raids"], C["enemies"]
VAL = {g["id"]: g["value"] for g in load("goods")["goods"]}
HP = sum(EN[k]["hp"] for p in R["packs"] for k in p["kinds"]) / sum(EN[k]["points"] for p in R["packs"] for k in p["kinds"])
points = lambda m, lands: R["base"] + R["per_minute"] * max(0, m - R["first"] / 60) + R["per_land"] * lands + R["per_land_2"] * lands ** 2
rate = lambda w: w["damage"] / (w["windup"] + w["recover"])
MARK = {1: 1.0, 2: C["marks"][0]["damage"], 3: C["marks"][1]["damage"]}
gun = C["guards"]["shooter"]; shooter = rate(C["weapons"]["rifle"]) * gun["damage"]
def force(mark, guards, weapon="rifle"): return rate(C["weapons"][weapon]) * MARK[mark] + guards * shooter * MARK[mark]

print("A. DANGER TODAY. Health of the big wave (%.0f a point) and the seconds a town needs to shoot it down, half of all shots hitting" % HP)
print("   new kinds of attackers by minute: " + ", ".join("%s %d" % (EN[k]["name"], EN[k]["from"]) for k in sorted((k for k in EN if not EN[k].get("boss")), key=lambda k: EN[k]["from"])))
TOWN = {12: (1, 2), 25: (1, 4), 40: (2, 8), 60: (3, 12), 90: (3, 12)} # minute -> mark, Guards: an ordinary town
for lands in (6, 12):
    print("   %2d lands: " % lands + "  ".join("min %d: %d health, %d s" % (m, points(m, lands) * HP, points(m, lands) * HP / force(*TOWN[m]) / .5) for m in TOWN))

print("\nB. THE WARDEN: %d health; seconds of a fight that hits half the time" % EN["warden"]["hp"])
sh = W["shell"]
def warden(weapon, mark, guards):
    w = C["weapons"][weapon]; own = rate(w) * MARK[mark]; g = guards * shooter * MARK[mark]
    shots = W["guns"].get(weapon, {}).get("shots", 1); deep = W["guns"].get(weapon, {}).get("hurt", 1.0)
    crack = sh["blows"] * shots * (w["windup"] + w["recover"]) / .5
    shut = crack * ((own + g) * .5 * sh["lets"] - sh["heals"]); opened = sh["open"] * (own * deep + g) * .5
    a_round = shut + opened
    return "never" if a_round <= 0 else "%d s" % (EN["warden"]["hp"] / a_round * (crack + sh["open"]))
for w in ("shotgun", "rifle", "hammer"):
    print("   %-8s " % w + "  ".join("mark %d + %d Guards %s" % (m, g, warden(w, m, g)) for m, g in ((1, 0), (1, 4), (2, 0), (2, 4), (2, 6), (3, 6))))

print("\nC. DANGER LEVELS (proposal): one level every 8 minutes while the Warden stands. Tougher = health of everybody, more = size of the wave")
LV = lambda m: 1 + int(m // 8)
tough = lambda l: 1 + .20 * (l - 1); more = lambda l: 1 + .10 * (l - 1)
for lands in (6, 12):
    print("   %2d lands: " % lands + "  ".join("min %d: level %d, %d health, %d s" % (m, LV(m), points(m, lands) * HP * tough(LV(m)) * more(LV(m)), points(m, lands) * HP * tough(LV(m)) * more(LV(m)) / force(*TOWN[m]) / .5) for m in TOWN))
print("   somebody who stops growing at minute 25 (mark 1, 4 Guards, 6 lands): " + "  ".join("min %d: %d s today, %d s then" % (m, points(m, 6) * HP / force(1, 4) / .5, points(m, 6) * HP * tough(LV(m)) * more(LV(m)) / force(1, 4) / .5) for m in (25, 40, 60)))

print("\nD. PLANKS INTO METAL TODAY")
sell = int(2 * VAL["planks"] * N["sell_ratio"]); buy = 2 * VAL["metal"]
print("   1 plank = %d coins, 1 metal = %d coins: %.1f planks (%.1f wood) for 1 metal. A Smelter: 2 scrap + 1 fuel (2 wood)" % (sell, buy, buy / sell, 1.5 * buy / sell))
for v in N["neighbors"]:
    print("   %-11s buys planks: %-3s a day   sells metal: %s a day" % (v["name"], v["wants"].get("planks", {}).get("per_day", "-"), v["sells"].get("metal", {}).get("per_day", "-")))
REC = {next(iter(r["outputs"])): r for r in load("recipes")["recipes"] if r["inputs"] and "replaces" not in r and r["id"] != "components_steel"}
def metal(g):
    if g == "metal": return 1.0
    return sum(metal(i) * n for i, n in REC[g]["inputs"].items()) / REC[g]["outputs"][g] if g in REC else 0.0
want = sum(metal(g) * n for g, n in {"steel": 135, "metal": 124, "components": 92, "tools": 90}.items()) # the rifle way of chains.py, F
print("   a rifle town needs about %d metal in all (what is in its steel, tools and parts included): at 3 a day that is %d days" % (want, want / 3))

print("\nE. TODAY the land decides nothing: a forest and a scrap land lie beside HQ in every run, both make their yard %.1f times as fast, and every way is paid in wood and scrap (chains.py, F)" % 1.5)
print("   PROPOSAL, 10,000 runs. A way to fight costs 4,000 raw goods, 85% of its own family; two yards on level 3 give 142 a day on a normal land")
FAM = ["scrap", "wood", "stone", "field"]; WAY = dict(zip(FAM, ["Guns", "Blades and fire", "Walls", "Big squads"]))
rng = random.Random(1)
CARRY = 180 # raw goods a day that swaps can bring: about what a wagon or two Traders carry
def days(way, rich, deals, weak, plan):
    """Days until this way can beat the Warden. Two yards: 2, 1 or 0 of them on the way's own family, the others on `plan`, swapped."""
    need = 4000 * .85 / (1.35 if weak == way else 1.0)
    if plan == way: return need / (142 * rich[way])
    deal = deals.get((plan, way), .5)                                       # .5 = through coins, at the usual prices
    return need / max(71 * k * rich[way] + min(71 * (2 - k) * rich[plan] * deal, CARRY if (plan, way) in deals else 25) for k in (0, 1))
def one():
    order = FAM[:]; rng.shuffle(order)
    rich = dict(zip(order, [1.6, 1.0, 1.0, .6])); weak = rng.choice(FAM); deals = {}
    for v in range(3):                                                    # three villages near home, one good swap each
        a, b = rng.sample(FAM, 2); deals[(a, b)] = max(deals.get((a, b), 0), rng.choice([.8, 1.0, 1.25]))
    return {(w, p): days(w, rich, deals, weak, p) for w in FAM for p in FAM}
for kind in ("proposal",):
    best, gain, second, spread, swap = Counter(), [], [], [], 0
    fixed = {w: [] for w in FAM}
    for i in range(10000):
        t = one(); k = min(t, key=t.get); best[k] += 1
        per = {w: min(v for (a, p), v in t.items() if a == w) for w in FAM}
        for w in FAM: fixed[w].append(t.get((w, w), per[w]))
        s = sorted(per.values()); second.append(s[1] / s[0]); spread.append(s[3] / s[0]); gain.append(t[k]); swap += k[0] != k[1] 
    ways = Counter()
    for (w, p), n in best.items(): ways[w] += n
    print("   %-9s the worst way is %d%% slower than the best" % (kind, 100 * (st.median(spread) - 1)))
    print("             best way: %s" % ( "  ".join("%s %d%%" % (WAY[w], n / 100) for w, n in ways.most_common())))
    print("             different best plans (what you earn + how you fight): %d; the most common one is best in %d%% of runs" % (len([1 for n in best.values() if n > 100]), max(best.values()) / 100))
    print("             reading the land saves %d%% against always playing the same way; the second best way is %d%% slower; best by swapping: %d%%" % (100 * (1 - st.mean(gain) / min(st.mean(v) for v in fixed.values())), 100 * (st.median(second) - 1), swap / 100))

print("\nF. THREE WAYS TO GROW, TODAY. Worth = goods at their value in goods.json; a coin counts half (2 coins buy worth 1)")
wo = lambda goods: sum(VAL[g] * n for g, n in goods.items())
NE = load("nests"); RIM = NE["rim"]["levels"]
ring, r1, r2 = wo(NE["reward"]), wo(RIM[0]["reward"]), wo(RIM[1]["reward"])
yard = 71 * VAL["wood"]
print("   Produce: one Lumber or Scrap Yard on level 3 = %d a day, every day. As planks (3 wood make 2): %d a day" % (yard, 71 / 1.5 * VAL["planks"]))
print("   Fight:   one nest near home = %d, in the rim %d, at the far edge %d. Once only: it never comes back" % (ring, r1, r2))
print("            all 11 nests near home together = %d, or %.1f days of one yard" % (11 * ring, 11 * ring / yard))
pl = 18 * sell
print("   Trade:   planks to Greenrow, all it takes = %d coins a day = %d worth" % (pl, pl / 2))
for m, l in ((25, 6), (40, 12), (60, 12)):
    p = points(m, l); print("   Buying off the attack of minute %d with %d lands: %d coins, %d with a boss = %.1f to %.1f days of planks. One comes every %.1f days" % (m, l, p * R["pay_per_point"], p * R["pay_per_point"] * R["pay_boss"], p * R["pay_per_point"] / pl, p * R["pay_per_point"] * R["pay_boss"] / pl, R["every"] / 120))
print("   Buying at one village to sell at another: planks cost %d and bring %d, metal costs %d and brings %d: always a loss" % (2 * VAL["planks"], sell, buy, int(2 * VAL["metal"] * N["sell_ratio"])))
