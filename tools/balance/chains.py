#!/usr/bin/env python3
"""The maths of every production chain and of the ways to play, from the data files (logs/19 §10).
Run:  python3 tools/balance/chains.py [project folder]
Only what the data says: no walking, no waiting, no land bonus, no skills. Real towns are slower (people mostly walk)."""
import json, sys, os
from collections import Counter
ROOT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "../..")
load = lambda n: json.load(open(os.path.join(ROOT, "data", n + ".json")))
REC = {r["id"]: r for r in load("recipes")["recipes"]}
B = {b["id"]: b for b in load("buildings")["buildings"]}
SK = load("skills")["perks"]; C = load("combat"); BAL = load("balance")
DAY = BAL["clock"]["day_seconds"]; PACE = BAL["start_pace"]["machines"]; ALONE = BAL["start_pace"]["alone"]
RAW = ["wood", "scrap", "stone", "food", "water", "flax", "sulphur"]
MADE = {next(iter(r["outputs"])): r for r in REC.values() if r["inputs"] and "replaces" not in r and r["id"] != "components_steel"}
AUTO = [.5, 1, 2, 3.5, 5]

def raw(good):
    if good in RAW: return Counter({good: 1.0})
    r = MADE[good]; out = Counter()
    for g, n in r["inputs"].items():
        for k, v in raw(g).items(): out[k] += v * n / r["outputs"][good]
    return out
def secs(good):
    """Seconds of one pair of hands at a machine, all steps before it included."""
    if good in RAW: return 0.0
    r = MADE[good]
    return (r["work_seconds"] / PACE + sum(secs(g) * n for g, n in r["inputs"].items())) / r["outputs"][good]
def bill(cost):
    out = Counter(); s = 0.0
    for g, n in cost.items():
        if g == "ammo_": continue
        for k, v in raw(g).items(): out[k] += v * n
        s += secs(g) * n
    return out, s
def show(c): return "  ".join("%s %d" % (k, round(c[k])) for k in RAW if c[k] >= .5)
def add(*costs):
    out = Counter()
    for c in costs:
        for g, n in c.items(): out[g] += n
    return out

print("A. ONE UNIT: raw goods in it, and seconds of one pair of hands\n%-11s %6s %7s  %s" % ("good", "raw", "seconds", "made of"))
for g in ["planks", "fuel", "metal", "tools", "steel", "slugs", "components", "gun_parts", "ammo", "bricks", "furniture", "cloth", "clothes", "bread", "medicine", "powder"]:
    c = raw(g); print("%-11s %6.1f %7.0f  %s" % (g, sum(c.values()), secs(g), "  ".join("%s %.1f" % (k, c[k]) for k in RAW if c[k] > .05)))

print("\nB. A MACHINE BY ITSELF, units a day, level 1-5  |  raw goods it eats a day at level 5")
for g, r in MADE.items():
    d = [DAY * PACE / r["work_seconds"] * a * r["outputs"][g] for a in AUTO]
    eats = {k: DAY * PACE / r["work_seconds"] * 5 * n for k, n in r["inputs"].items()}
    print("%-11s %s  | %s" % (g, " ".join("%5.0f" % x for x in d), "  ".join("%s %.0f" % (k, v) for k, v in eats.items())))
print("   raw goods, level 1-5 (one yard):")
for r in REC.values():
    if r.get("source"): print("%-11s %s" % (next(iter(r["outputs"])), " ".join("%5.0f" % (DAY * ALONE / r["work_seconds"] * a) for a in r["alone"])))

print("\nC. A MACHINE TO LEVEL 5 (raise x copy left out; upgrades cost x1.25-1.5 more in play)")
raised = BAL.get("by_kind", {}).get("raise", [1, 1.25, 1.4, 1.5])
print("%-15s" % "machine", "raw goods for level 1..8")
for k in ["sawmill", "kiln", "smelter", "workshop", "loom", "herb_garden", "gunsmith", "electronics_lab", "lumber_yard", "scrap_yard", "farm", "quarry"]:
    print("%-15s %s" % (k, " ".join("%5.0f" % sum(bill(l["cost"])[0].values()) for l in B[k]["levels"])))

print("\nD. SKILL BRANCHES: everything in them, in goods and in raw goods")
for br in ["make", "gather", "fight", "trade", "town", "command", "engineer", "powder"]:
    first, all_ = Counter(), Counter()
    for p in SK:
        if p["branch"] != br: continue
        ls = [l["cost"] for l in p["levels"]] if "levels" in p else [p["cost"]]
        first = add(first, ls[0]); all_ = add(all_, *ls)
    for n, c in (("first levels", first), ("everything", all_)):
        r, s = bill(c); t = sum(r.values())
        print("%-9s %-12s raw %6d  %4.0f min of hands | %s" % (br, n, t, s / 60, "  ".join("%s %d%%" % (k, 100 * r[k] / t) for k in RAW if r[k] / t >= .02)))
        if n == "everything": print("          goods: " + "  ".join("%s %d" % x for x in c.most_common()))

print("\nE. ATTACKS: strength of the big wave by minute and lands")
R = C["raids"]
for m in (12, 25, 40, 60, 90):
    print("minute %3d: " % m + "  ".join("%d lands %3.0f" % (l, R["base"] + R["per_minute"] * m + R["per_land"] * l + R["per_land_2"] * l * l) for l in (4, 8, 12, 20, 30)))

print("\nF. WAYS TO PLAY: weapons to mark III, 8 fighters, ammo or powder, defence, the skills named")
W, A, M = C["weapons"], C["armour"], C["marks"]; G = C["guards"]
marks = lambda k: W[k].get("marks", [m["cost"] for m in M])
sk = lambda ids, upto=3: add(*[l for p in SK if p["id"] in ids for l in ([x["cost"] for x in p["levels"]][:upto] if "levels" in p else [p["cost"]])])
times = lambda c, n: Counter({k: v * n for k, v in c.items()})
tower = lambda k, n: times(add(*[l["cost"] for l in B[k]["levels"][:3]]), n)
WAYS = {
 "Guns": [W["rifle"]["cost"], *marks("rifle"), A["plates"]["cost"], times(add(G["shooter"]["cost"], W["rifle"]["cost"]), 8), {"ammo": 600}, tower("guard_tower", 4), tower("cannon_tower", 2), sk(["f_arm", "f_drill", "f_fit", "e_wear", "e_crack", "e_marks"])],
 "Spears and fire": [W["spear"]["cost"], *marks("spear"), times(add(G["shooter"]["cost"], W["rifle"]["cost"]), 4), {"ammo": 200, "fuel": 200}, tower("fire_tower", 8), sk(["m_pace", "m_crew", "m_early", "m_care"])],
 "Walls and hammer": [W["hammer"]["cost"], *marks("hammer"), times(add(G["shooter"]["cost"], W["rifle"]["cost"]), 4), {"ammo": 200}, tower("guard_tower", 4), times(add(*[l["cost"] for l in B["wall"]["levels"]]), 40), sk(["e_walls", "e_range", "e_mend", "w_store", "w_build", "w_raise"])],
 "Big squads": [W["shotgun"]["cost"], M[0]["cost"], times(add(G["tank"]["cost"], W["shotgun"]["cost"]), 6), times(add(G["shooter"]["cost"], W["rifle"]["cost"]), 6), {"ammo": 400, "bread": 200, "medicine": 60}, sk(["c_march", "c_squads", "c_food", "c_size", "c_stripes", "g_crew", "g_quick"])],
 "Powder": [W["launcher"]["cost"], *marks("launcher"), {"powder": 300}, tower("mortar_tower", 4), times(G["shooter"]["cost"], 4), sk(["p_blast", "p_mill", "p_burn", "p_range", "p_mines"])],
}
for n, parts in WAYS.items():
    c = add(*parts); r, s = bill(c); t = sum(r.values())
    print("%-17s raw %5d  %4.0f min of hands | %s" % (n, t, s / 60, "  ".join("%s %d%%" % (k, 100 * r[k] / t) for k in RAW if r[k] / t >= .02)))
    print("                  goods: " + "  ".join("%s %d" % x for x in c.most_common(12)))

print("\nH. ONE MACHINE THAT GROWS: price x1.6 a level against what it brings (planks machine, 2 pairs of hands more a level)")
base = 20.0
print("level      " + " ".join("%6d" % i for i in range(1, 9)))
print("price now  " + " ".join("%6d" % round(sum(bill(l["cost"])[0].values()) * [1, 1, 1.25, 1.4, 1.5, 1.5, 1.5, 1.5][i]) for i, l in enumerate(B["sawmill"]["levels"])))
print("price x1.6 " + " ".join("%6d" % round(base * 1.6 ** i) for i in range(8)))
