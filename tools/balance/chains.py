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
for g in ["planks", "fuel", "metal", "tools", "steel", "components", "gun_parts", "ammo", "bricks", "furniture", "cloth", "clothes", "bread", "medicine", "powder"]:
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
sk = lambda ids, upto=3: add(*[l for p in SK if p["id"] in ids for l in ([x["cost"] for x in p["levels"]][:upto] if "levels" in p else [p["cost"]])])
times = lambda c, n: Counter({k: v * n for k, v in c.items()})
tower = lambda k, n: times(add(*[l["cost"] for l in B[k]["levels"][:3]]), n)
WAYS = {
 "Guns (rifles)": [W["rifle"]["cost"], *[m["cost"] for m in M], A["plates"]["cost"], times(add(G["shooter"]["cost"], W["rifle"]["cost"]), 8), {"ammo": 600}, tower("guard_tower", 4), sk(["f_arm", "f_drill", "f_fit", "e_wear", "e_crack", "e_marks"])],
 "Blades (hammer)": [W["hammer"]["cost"], *[m["cost"] for m in M], A["plates"]["cost"], times(add(G["tank"]["cost"], W["shotgun"]["cost"]), 8), {"ammo": 200}, tower("fire_tower", 4), sk(["f_arm", "f_drill", "f_fit", "e_wear", "e_crack", "e_marks"])],
 "Walls and towers": [W["rifle"]["cost"], *[m["cost"] for m in M], times(G["shooter"]["cost"], 4), {"ammo": 600}, tower("guard_tower", 6), tower("cannon_tower", 4), times(add(*[l["cost"] for l in B["wall"]["levels"]]), 40), sk(["f_tower", "e_walls", "e_range", "e_mend"])],
 "Big squads": [W["shotgun"]["cost"], M[0]["cost"], A["vest"]["cost"], times(add(G["tank"]["cost"], W["shotgun"]["cost"]), 6), times(add(G["shooter"]["cost"], W["rifle"]["cost"]), 6), {"ammo": 400}, sk(["c_march", "c_squads", "c_food", "c_size", "c_stripes", "f_drill", "f_fit"])],
 "Powder": [W["launcher"]["cost"], *[m["cost"] for m in M], {"powder": 150}, tower("mortar_tower", 4), times(G["shooter"]["cost"], 4), sk(["p_blast", "p_mill", "p_burn", "p_range", "p_mines"])],
}
for n, parts in WAYS.items():
    c = add(*parts); r, s = bill(c); t = sum(r.values())
    print("%-17s raw %5d  %4.0f min of hands | %s" % (n, t, s / 60, "  ".join("%s %d%%" % (k, 100 * r[k] / t) for k in RAW if r[k] / t >= .02)))
    print("                  goods: " + "  ".join("%s %d" % x for x in c.most_common(12)))

print("\nG. THE SAME WAYS WITH THE FAMILIES OF logs/19 §4 (first numbers, nothing of it is in the game)")
NEW = {"metal": {"scrap": 3}, "steel": {"metal": 3}, "tools": {"metal": 2}, "components": {"metal": 2, "scrap": 2}, "gun_parts": {"metal": 3},
       "furniture": {"planks": 4}, "bricks": {"stone": 3}, "bread": {"food": 3}, "powder": {"sulphur": 2, "stone": 2}, "medicine": {"flax": 2}}
for g, i in NEW.items(): MADE[g] = dict(MADE[g], inputs=i)
def pay(cost, swap):
    """The same bill, each good paid in the family's good of about the same worth."""
    out = Counter()
    for g, n in cost.items():
        t, f = swap.get(g, (g, 1)); out[t] += n * f
    return out
SWAP = {
 "Guns (rifles)": {"planks": ("scrap", 2), "medicine": ("ammo", 8), "cloth": ("metal", 1), "bricks": ("metal", 1), "bread": ("ammo", 6), "clothes": ("steel", .5), "furniture": ("steel", 1)},
 "Blades (hammer)": {"planks": ("scrap", 2), "medicine": ("metal", 1), "cloth": ("metal", 1), "bricks": ("metal", 1), "bread": ("metal", 1), "clothes": ("steel", .5), "ammo": ("scrap", .7)},
 "Walls and towers": {"metal": ("bricks", 2), "steel": ("bricks", 5), "tools": ("bricks", 3), "components": ("bricks", 5), "medicine": ("bricks", 1), "cloth": ("bricks", 1), "clothes": ("bricks", 2), "planks": ("stone", 2), "scrap": ("stone", 1), "furniture": ("bricks", 3), "bread": ("bricks", 1)},
 "Big squads": {"metal": ("cloth", 2), "tools": ("cloth", 3), "steel": ("clothes", 2), "components": ("clothes", 2), "planks": ("cloth", 1), "scrap": ("flax", 1)},
 "Powder": {"metal": ("bricks", 2), "steel": ("powder", 2), "tools": ("bricks", 3), "components": ("powder", 2), "fuel": ("stone", 2), "planks": ("stone", 2)},
}
YARD = lambda lv, land: DAY * ALONE / 10 * [2, 4, 7, 11, 16][lv - 1] * land
print("%-17s %6s  %-46s %s" % ("", "raw", "made of", "days for 2 yards of the main good on good land (x1.5), level 3 | 5   (a day is 2 minutes)"))
for n, parts in WAYS.items():
    for name, c in (("today", None), ("families", pay(add(*parts), SWAP[n]))):
        if c is None:
            continue
        r, s = bill(c); t = sum(r.values()); top = max(r, key=r.get)
        slow = 1.0 if top in ("wood", "scrap") else 10 / 16
        print("%-17s %6d  %-46s %4.0f | %3.0f" % (n, t, "  ".join("%s %d%%" % (k, 100 * r[k] / t) for k in RAW if r[k] / t >= .03), r[top] / (2 * YARD(3, 1.5) * slow), r[top] / (2 * YARD(5, 1.5) * slow)))
        print("                  goods: " + "  ".join("%s %d" % (g, round(v)) for g, v in c.most_common(8)))

print("\nH. ONE MACHINE THAT GROWS: price x1.6 a level against what it brings (planks machine, 2 pairs of hands more a level)")
base = 20.0
print("level      " + " ".join("%6d" % i for i in range(1, 9)))
print("price now  " + " ".join("%6d" % round(sum(bill(l["cost"])[0].values()) * [1, 1, 1.25, 1.4, 1.5, 1.5, 1.5, 1.5][i]) for i, l in enumerate(B["sawmill"]["levels"])))
print("price x1.6 " + " ".join("%6d" % round(base * 1.6 ** i) for i in range(8)))
