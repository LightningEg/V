extends RefCounted
## ITEMS (owner, 2026-12-22: "Items are durable, but they can be fixed using materials"). Weapons, armour and shoes.
## The hero wears one of each; a guard carries one gun. Every item wears with use. A worn-out item is never lost:
## it works at half strength (weapon) or not at all (armour, shoes) until it is repaired with goods.
## Bought with goods, or with coins for whatever is short. Figures: data/combat.json.
const Content = preload("res://scripts/core/content.gd")
const SLOTS := ["weapon", "armour", "shoes"]
const TABLE := {"weapon": "weapons", "armour": "armour", "shoes": "shoes"}
const MOST := 60
var _world_ref: WeakRef
var sim:
	get:
		return _world_ref.get_ref() if _world_ref != null else null
var cfg: Dictionary = {}
## Item id -> {kind, wear, mark?} (wear counts up to the kind's figure; mark 2 and 3 are better weapons).
var items: Dictionary = {}
## Slot -> item id (0 = nothing).
var worn := {"weapon": 0, "armour": 0, "shoes": 0}
var next_id := 1
var _walked := 0.0

func configure(world) -> void:
	_world_ref = weakref(world)
	cfg = world.config["content"]["combat"]
	reset()

## THE FIRST WEAPON is yours to choose (owner, 2026-12-29: "Your early game shapes how you want to progress"): one of
## combat.json "fits" "first", in the first moment of a run. Until then it is the machete.
var picking := false
func pick_first(kind: String) -> Dictionary:
	if not picking:
		return {"ok": false, "reason": "You have chosen already"}
	if not cfg["fits"]["first"].has(kind):
		return {"ok": false, "reason": "Not one of the first weapons"}
	picking = false
	var had := int(worn["weapon"])
	if items.has(had) and items[had]["kind"] != kind:
		items[had] = {"kind": kind, "wear": 0}
	sim.emit_event({"type": "first_weapon", "kind": kind, "name": str(rule(kind)["name"])})
	return {"ok": true, "reason": ""}

func reset() -> void:
	items = {}
	worn = {"weapon": 0, "armour": 0, "shoes": 0}
	next_id = 1
	worn["weapon"] = add("machete")
	picking = false

static func slot_of(content: Dictionary, kind: String) -> String:
	for slot in SLOTS:
		if content[TABLE[slot]].has(kind):
			return slot
	return ""

func rule(kind: String) -> Dictionary:
	var slot := slot_of(cfg, kind)
	return cfg[TABLE[slot]][kind] if slot != "" else {}

func add(kind: String) -> int:
	items[next_id] = {"kind": kind, "wear": 0}
	next_id += 1
	return next_id - 1

func remove(id: int) -> void:
	items.erase(id)
	for slot in SLOTS:
		if int(worn[slot]) == id:
			worn[slot] = 0

func item_rule(id: int) -> Dictionary:
	return rule(str(items[id]["kind"])) if items.has(id) else {}

# --- marks (owner, 2026-12-24: a higher tier "unlocks something like a weapon") -----------------------------------
func mark_of(id: int) -> int:
	return int(items[id].get("mark", 1)) if items.has(id) else 1

const MOST_MARK := 99
## 4 = "IV".
static func roman(n: int) -> String:
	var out := ""
	for row in [[90, "XC"], [50, "L"], [40, "XL"], [10, "X"], [9, "IX"], [5, "V"], [4, "IV"], [1, "I"]]:
		while n >= int(row[0]):
			out += str(row[1])
			n -= int(row[0])
	return out

## "Rifle", "Rifle II", "Rifle III".
func name_of(id: int) -> String:
	var name := str(form_rule(id, form_of(id)).get("name", item_rule(id).get("name", "")))
	return "%s %s" % [name, roman(mark_of(id))] if mark_of(id) > 1 else name

# --- forms ----------------------------------------------------------------------------------------------------
## TWO FORMS (owner, 2026-12-28: "Two forms per weapon", "Give and take plus I swap weapons depending on situation",
## and to change it later "for a price"). A weapon of mark III can take one of two: "big" for the big ones, "crowd" for
## crowds. Each is better at the one and worse at the other than the plain weapon. Which one to carry is up to the player.
## Paid with what monsters leave (sim_spoils.gd), missing ones with coins. Figures: combat.json, "forms" of each weapon:
## damage, reach, windup, recover and splash are factors, "move" one for the strong move, the rest takes the place of the
## plain figure ("move" itself stays the plain weapon's).
const FORMS := {"big": ["skull", "For big ones"], "crowd": ["users", "For crowds"]}
const FACTORS := ["damage", "reach", "windup", "recover", "splash"]

func form_of(id: int) -> String:
	return str(items[id].get("form", "")) if items.has(id) else ""

func form_rule(id: int, form: String) -> Dictionary:
	return item_rule(id).get("forms", {}).get(form, {})

static func formed(plain: Dictionary, form: Dictionary) -> Dictionary:
	var out := plain.duplicate()
	for key in form:
		if key in FACTORS:
			out[key] = float(plain[key]) * float(form[key])
		elif not key in ["name", "text", "cost", "move"]:
			out[key] = form[key]
	if form.has("damage"): # the strong move is never harder than that of the plain weapon
		out["move_part"] = minf(1.0, 1.0 / float(form["damage"])) * float(form.get("move", 1.0))
	return out

## {pays: {material: units}, missing, coins, own (nothing is missing), ok (the coins are there)}
func form_price(id: int, form: String) -> Dictionary:
	var out := {"pays": {}, "missing": 0, "coins": 0}
	var cost: Dictionary = form_rule(id, form).get("cost", {})
	for what in cost:
		var there := mini(sim.spoils.unspent(what), int(cost[what]))
		out["pays"][what] = there
		out["missing"] += int(cost[what]) - there
	out["coins"] = int(out["missing"]) * int(cfg["forms"]["coins"])
	out["own"] = out["missing"] == 0
	out["ok"] = int(out["coins"]) <= int(sim.neighbors.coins)
	return out

func take_form(id: int, form: String, buy_missing: bool = false) -> Dictionary:
	if form_rule(id, form).is_empty():
		return {"ok": false, "reason": "It has no such form."}
	if mark_of(id) < int(cfg["forms"]["mark"]):
		return {"ok": false, "reason": "First: mark %s." % roman(int(cfg["forms"]["mark"]))}
	if form_of(id) == form:
		return {"ok": false, "reason": "It has that form."}
	if sim.guards.with_gun(id) != null and sim.guards.with_gun(id).stay != "":
		return {"ok": false, "reason": "Their gun is their own."}
	var asked := form_price(id, form)
	if not asked["own"] and not (buy_missing and asked["ok"]):
		return {"ok": false, "reason": "Not enough coins." if buy_missing else "Not enough from monsters."}
	sim.spoils.spend(asked["pays"])
	sim.neighbors.coins -= int(asked["coins"])
	items[id]["form"] = form
	return {"ok": true, "reason": "%s ready." % name_of(id)}

## A figure of its mark: 1.0 for a plain one. Guns go on past the third with gun parts, by the same step every time.
func _of_mark(id: int, what: String) -> float:
	if mark_of(id) <= 1:
		return 1.0
	var known: int = cfg["marks"].size() + 1
	return float(cfg["marks"][mini(mark_of(id), known) - 2][what]) + float(cfg["marks_on"][what]) * maxi(0, mark_of(id) - known)

## WEAPONS THAT GATHER (owner, 2026-12-28: "give more meaning to the items we have"): whoever owns a machete cuts wood
## faster, a hammer breaks scrap, a spear brings down food; more with every mark. It need not be in the hand, but not
## be worn out. 0.4 = 40% faster. Never in land 0.
func gathers(good: String) -> float:
	var best := 0.0
	if sim.settlement.land.number == 0:
		return best
	for id in items:
		var each := float(item_rule(id).get("gathers", {}).get(good, 0.0))
		if each > 0.0 and not broken(id):
			best = maxf(best, each * mark_of(id))
	return best

## How many times the damage of a plain one, with the Engineer skills.
func sharp(id: int) -> float:
	return (_of_mark(id, "damage") + (sim.skills.power("e_marks") if mark_of(id) > 1 else 0.0)) * (1.0 + sim.skills.power("e_more"))

## How much use it stands.
func most_wear(id: int) -> int:
	return int(float(item_rule(id)["wear"]) * _of_mark(id, "wear") * (1.0 + sim.skills.power("e_wear")))

## What the next mark costs ({} = there is none).
func improve_cost(id: int) -> Dictionary:
	if not items.has(id) or slot_of(cfg, str(items[id]["kind"])) != "weapon" or mark_of(id) >= MOST_MARK:
		return {}
	if mark_of(id) > cfg["marks"].size():
		var on: Dictionary = cfg["marks_on"]
		if not on["weapons"].has(items[id]["kind"]):
			return {}
		var out := {}
		for good in on["cost"]:
			out[good] = ceili(float(on["cost"][good]) * pow(float(on["dearer"]), mark_of(id) - cfg["marks"].size() - 1))
		return out
	return mark_cost(str(items[id]["kind"]), mark_of(id) - 1)

## A weapon that is made of the goods of one chain is made better with them too ("marks" of its own, 2026-12-27).
func mark_cost(kind: String, at: int) -> Dictionary:
	return rule(kind)["marks"][at] if rule(kind).has("marks") else cfg["marks"][at]["cost"]

## Who has to be Master of the Workshop for the next mark ("" = all is well).
func improve_problem(id: int) -> String:
	if improve_cost(id).is_empty():
		return "It cannot get any better."
	var need := str(cfg["marks"][mini(mark_of(id), cfg["marks"].size()) - 1].get("rank", sim.masters.cfg["from"]))
	return "" if sim.masters.rank("workshop") >= Content.tier_rank(need) else "First: %s as Master of the Workshop." % need.capitalize().trim_suffix("s")

func improve(id: int, buy_missing: bool = false) -> Dictionary:
	var why := improve_problem(id)
	if why != "":
		return {"ok": false, "reason": why}
	if sim.guards.with_gun(id) != null and sim.guards.with_gun(id).stay != "":
		return {"ok": false, "reason": "Their gun is their own."}
	if not pay(improve_cost(id), 0, buy_missing):
		return {"ok": false, "reason": not_enough(buy_missing)}
	items[id]["mark"] = mark_of(id) + 1
	items[id]["wear"] = 0
	return {"ok": true, "reason": "%s ready." % name_of(id)}

## What is left, 0..1.
func left(id: int) -> float:
	return clampf(1.0 - float(items[id]["wear"]) / float(most_wear(id)), 0.0, 1.0) if items.has(id) else 0.0

func broken(id: int) -> bool:
	return items.has(id) and int(items[id]["wear"]) >= most_wear(id)

func use(id: int, amount: int = 1) -> void:
	if not items.has(id) or broken(id):
		return
	items[id]["wear"] = mini(most_wear(id) - (1 if sim.skills.has("x_whole") else 0), int(items[id]["wear"]) + amount)
	if broken(id):
		sim.emit_event({"type": "item_broken", "item": id, "name": name_of(id)})

# --- what the hero has on ---------------------------------------------------------------------------
## The weapon in hand (a rule of combat.json plus kind). A gun without ammo is a club.
func weapon() -> Dictionary:
	return weapon_of(int(worn["weapon"]))

func weapon_of(id: int) -> Dictionary:
	var out := {"kind": "fists", "look": "slash", "damage": 5, "reach": 1.7, "arc": 110, "windup": 0.12, "recover": 0.4, "ammo": 0, "push": 0.6, "item": 0}
	if not items.has(id):
		return out
	var r := item_rule(id)
	if int(r["ammo"]) > 0 and sim.strategy.ammo_total() <= 0:
		out["kind"] = "club"
		out["damage"] = 7
		return out
	if r.has("powder") and sim.inventory.available("powder") < int(r["powder"]):
		out["kind"] = "club"
		return out
	r = formed(r, form_rule(id, form_of(id)))
	if int(r["ammo"]) > int(item_rule(id)["ammo"]) and sim.strategy.ammo_total() < int(r["ammo"]): # the last rounds
		r["ammo"] = sim.strategy.ammo_total()
	out = r.duplicate()
	out["kind"] = str(items[id]["kind"])
	out["item"] = id
	if out["look"] == "blast":
		out["reach"] = float(r["reach"]) * sim.blasts.far()
	var hits := float(r["damage"]) * sharp(id)
	out["damage"] = int(hits * 0.5) if broken(id) else roundi(hits)
	return out

func block() -> float:
	var id := int(worn["armour"])
	return float(item_rule(id)["block"]) if items.has(id) and not broken(id) else 0.0

func speed_factor() -> float:
	var id := int(worn["shoes"])
	return float(item_rule(id)["speed"]) if items.has(id) and not broken(id) else 1.0

## Shoes wear by the way walked: one point every ten metres.
func walked(metres: float) -> void:
	if int(worn["shoes"]) == 0:
		return
	_walked += metres
	if _walked >= 10.0:
		_walked -= 10.0
		use(int(worn["shoes"]))

func wearer(id: int) -> String:
	for slot in SLOTS:
		if int(worn[slot]) == id:
			return "hero"
	for g in sim.guards.units:
		if g.gun == id:
			return "guard"
	return ""

# --- commands ---------------------------------------------------------------------------------------
## Goods to pay and coins for what is short: {goods, coins, missing, ok, own}. `coins` is a fee that is always paid in
## coins, `missing` the coins for short goods. ok: payable with coins for those; own: payable without.
func price(cost: Dictionary, coins: int = 0) -> Dictionary:
	var p: Dictionary = sim.skills.price(cost)
	p["missing"] = int(p["coins"])
	p["coins"] += coins
	p["ok"] = int(p["coins"]) <= int(sim.neighbors.coins)
	p["own"] = p["ok"] and int(p["missing"]) == 0
	return p

## Owner, 2026-12-26: "it is hard to know if i am using materials or coins". Coins only stand in for goods when that was
## asked for (`buy`): every price has a button for goods and another one for coins.
func pay(cost: Dictionary, coins: int = 0, buy_missing: bool = false) -> bool:
	var asked := price(cost, coins)
	return (buy_missing or bool(asked["own"])) and sim.skills.pay(asked)

static func not_enough(buy_missing: bool) -> String:
	return "Not enough coins." if buy_missing else "Not enough goods."

func buy(kind: String, buy_missing: bool = false) -> Dictionary:
	var r := rule(kind)
	if r.is_empty():
		return {"ok": false, "reason": "Unknown item."}
	if r.has("after") and not sim.cities.founded():
		return {"ok": false, "reason": "First: a town beyond the pass."}
	if r.has("master") and not sim.masters.gives(str(r["master"])):
		return {"ok": false, "reason": "First: a Master of the %s." % str(r["master"]).capitalize()}
	if items.size() >= MOST:
		return {"ok": false, "reason": "No room for more items."}
	var fine: bool = sim.fine.enough_for(kind) # looked at before the goods are gone
	if not pay(r["cost"], 0, buy_missing):
		return {"ok": false, "reason": not_enough(buy_missing)}
	var id := add(kind)
	if fine:
		sim.fine.used_for(kind)
		items[id]["mark"] = 2
	var slot := slot_of(cfg, kind)
	if int(worn[slot]) == 0:
		worn[slot] = id
	return {"ok": true, "reason": "%s made." % name_of(id), "item": id}

## Repairing costs goods in step with the wear, at most half of a new one.
func repair_cost(id: int) -> Dictionary:
	var out := {}
	if not items.has(id) or int(items[id]["wear"]) == 0:
		return out
	for good in item_rule(id)["cost"]:
		var n := ceili(float(item_rule(id)["cost"][good]) * float(cfg["repair_share"]) * (1.0 - left(id)))
		if n > 0:
			out[good] = n
	return out

func repair(id: int, buy_missing: bool = false) -> Dictionary:
	if not items.has(id):
		return {"ok": false, "reason": "No such item."}
	if sim.guards.with_gun(id) != null and sim.guards.with_gun(id).stay != "":
		return {"ok": false, "reason": "Their gun is their own."}
	if int(items[id]["wear"]) == 0:
		return {"ok": false, "reason": "It is as good as new."}
	if not pay(repair_cost(id), 0, buy_missing):
		return {"ok": false, "reason": not_enough(buy_missing)}
	items[id]["wear"] = 0
	return {"ok": true, "reason": "%s repaired." % name_of(id)}

## REPAIR ALL (owner, 2026-12-26: "repair all of the weapons"). What is worn or broken, in the order it matters: what you
## wear, the guns of your guards, then the spare things; in each the most worn first. A borrowed gun is left alone.
func damaged() -> Array:
	var out: Array = []
	for id in items:
		var g = sim.guards.with_gun(id)
		if int(items[id]["wear"]) > 0 and (g == null or g.stay == ""):
			out.append(id)
	var rank := {"hero": 0, "guard": 1, "": 2}
	out.sort_custom(func(a, b):
		var ra: int = rank[wearer(a)]
		var rb: int = rank[wearer(b)]
		return ra < rb if ra != rb else (left(a) < left(b) if left(a) != left(b) else a < b))
	return out

## What can be paid of that: {ids, cost, coins, all}. Something too dear is passed over, the next may still be paid.
func repair_plan(buy_missing: bool = false) -> Dictionary:
	var ids: Array = []
	var cost := {}
	var coins := 0
	var want := damaged()
	for id in want:
		var with := cost.duplicate()
		var one := repair_cost(id)
		for good in one:
			with[good] = int(with.get(good, 0)) + int(one[good])
		var asked := price(with)
		if asked["ok" if buy_missing else "own"]:
			ids.append(id)
			cost = with
			coins = int(asked["coins"])
	return {"ids": ids, "cost": cost, "coins": coins, "all": want.size()}

func repair_all(buy_missing: bool = false) -> Dictionary:
	var plan := repair_plan(buy_missing)
	if plan["all"] == 0:
		return {"ok": false, "reason": "Everything is as good as new."}
	if plan["ids"].is_empty() or not pay(plan["cost"], 0, buy_missing):
		return {"ok": false, "reason": not_enough(buy_missing)}
	for id in plan["ids"]:
		items[id]["wear"] = 0
	var rest: int = plan["all"] - plan["ids"].size()
	return {"ok": true, "reason": "%d repaired." % plan["ids"].size() + (" %d wait for goods." % rest if rest > 0 else "")}

## How good a gun is in a guard's hands: what it hits for in a second, half of that when it is broken.
func _guard_worth(id: int) -> float:
	var r := formed(item_rule(id), form_rule(id, form_of(id)))
	return float(r["damage"]) * sharp(id) / (float(r["windup"]) + float(r["recover"])) * (0.5 if broken(id) else 1.0)

## The best spare guns go to the guards with the worst ones: [[guard, item], ...]. Your own weapon stays yours.
func arm_plan() -> Array:
	var spare: Array = items.keys().filter(func(id): return bool(item_rule(id).get("guard", false)) and wearer(id) == "")
	spare.sort_custom(func(a, b): return _guard_worth(a) > _guard_worth(b) if _guard_worth(a) != _guard_worth(b) else a < b)
	var hands: Array = sim.guards.own().map(func(g): return [_guard_worth(g.gun) if items.has(g.gun) else 0.0, g.id])
	hands.sort()
	var out: Array = []
	for i in mini(spare.size(), hands.size()):
		if _guard_worth(spare[i]) > float(hands[i][0]) + 0.01:
			out.append([hands[i][1], spare[i]])
	return out

func arm_best() -> Dictionary:
	var plan := arm_plan()
	for row in plan:
		wear_item(row[1], row[0])
	return {"ok": not plan.is_empty(), "reason": "%d better guns handed out." % plan.size() if not plan.is_empty() else "Everybody has the best gun there is."}

## Put an item on the hero (guard 0) or into a guard's hands. Whoever had it takes what this one carried.
func wear_item(id: int, guard_id: int = 0) -> Dictionary:
	if not items.has(id):
		return {"ok": false, "reason": "No such item."}
	var slot := slot_of(cfg, str(items[id]["kind"]))
	var to = sim.guards.by_id(guard_id) if guard_id > 0 else null
	if guard_id > 0 and (to == null or slot != "weapon" or not bool(item_rule(id)["guard"])):
		return {"ok": false, "reason": "Guards only carry guns."}
	var old: int = to.gun if to != null else int(worn[slot])
	if old == id:
		return {"ok": true, "reason": ""}
	var from = sim.guards.with_gun(id)
	if (from != null and from.stay != "") or (to != null and to.stay != ""):
		return {"ok": false, "reason": "Their gun is their own."}
	if (from != null or to != null) and not (old == 0 or bool(item_rule(old).get("guard", false))) and from != null:
		return {"ok": false, "reason": "A guard uses it, and guards only carry guns."}
	if from != null and old == 0:
		return {"ok": false, "reason": "A guard uses it."}
	if to != null and int(worn["weapon"]) == id:
		worn["weapon"] = old
	if from != null:
		from.gun = old
	if to != null:
		to.gun = id
	else:
		worn[slot] = id
	return {"ok": true, "reason": "%s in use." % name_of(id)}

func take_off(slot: String) -> Dictionary:
	if not slot in ["armour", "shoes"]:
		return {"ok": false, "reason": "Pick another weapon instead."}
	worn[slot] = 0
	return {"ok": true, "reason": ""}

# --- save -------------------------------------------------------------------------------------------
func snapshot() -> Dictionary:
	var out := {"items": items.duplicate(true), "worn": worn.duplicate(), "next": next_id}
	if picking:
		out["picking"] = true
	return out

static func valid_data(record: Variant, content: Dictionary) -> bool:
	if not record is Dictionary or not record.get("items") is Dictionary or not record.get("worn") is Dictionary or not record.get("next") is int or record["items"].size() > MOST or not record.get("picking", false) is bool:
		return false
	for id in record["items"]:
		var row: Variant = record["items"][id]
		if not id is int or id < 1 or id >= int(record["next"]) or not row is Dictionary or not row.get("kind") is String or slot_of(content, row["kind"]) == "" or not row.get("wear") is int or int(row["wear"]) < 0 or not row.get("mark", 1) is int or int(row.get("mark", 1)) < 1 or not row.get("form", "") is String or (row.has("form") and (int(row.get("mark", 1)) < int(content["forms"]["mark"]) or not content[TABLE[slot_of(content, row["kind"])]][row["kind"]].get("forms", {}).has(row["form"]))) or int(row.get("mark", 1)) > (MOST_MARK if content["marks_on"]["weapons"].has(row["kind"]) else 3):
			return false
	for slot in SLOTS:
		var id: Variant = record["worn"].get(slot)
		if not id is int or (id != 0 and (not record["items"].has(id) or slot_of(content, record["items"][id]["kind"]) != slot)):
			return false
	return record["worn"].size() == SLOTS.size()

func restore(record: Dictionary) -> void:
	items = record["items"].duplicate(true)
	worn = record["worn"].duplicate()
	next_id = int(record["next"])
	picking = record.get("picking", false)
