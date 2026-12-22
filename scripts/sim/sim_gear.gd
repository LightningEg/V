extends RefCounted
## ITEMS (owner, 2026-12-22: "Items are durable, but they can be fixed using materials"). Weapons, armour and shoes.
## The hero wears one of each; a guard carries one gun. Every item wears with use. A worn-out item is never lost:
## it works at half strength (weapon) or not at all (armour, shoes) until it is repaired with goods.
## Bought with goods, or with coins for whatever is short. Figures: data/combat.json.
const SLOTS := ["weapon", "armour", "shoes"]
const TABLE := {"weapon": "weapons", "armour": "armour", "shoes": "shoes"}
const MOST := 60
var _world_ref: WeakRef
var sim:
	get:
		return _world_ref.get_ref() if _world_ref != null else null
var cfg: Dictionary = {}
## Item id -> {kind, wear} (wear counts up to the kind's figure).
var items: Dictionary = {}
## Slot -> item id (0 = nothing).
var worn := {"weapon": 0, "armour": 0, "shoes": 0}
var next_id := 1
var _walked := 0.0

func configure(world) -> void:
	_world_ref = weakref(world)
	cfg = world.config["content"]["combat"]
	reset()

func reset() -> void:
	items = {}
	worn = {"weapon": 0, "armour": 0, "shoes": 0}
	next_id = 1
	worn["weapon"] = add("machete")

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

## What is left, 0..1.
func left(id: int) -> float:
	return clampf(1.0 - float(items[id]["wear"]) / float(item_rule(id)["wear"]), 0.0, 1.0) if items.has(id) else 0.0

func broken(id: int) -> bool:
	return items.has(id) and int(items[id]["wear"]) >= int(item_rule(id)["wear"])

func use(id: int, amount: int = 1) -> void:
	if not items.has(id) or broken(id):
		return
	items[id]["wear"] = mini(int(item_rule(id)["wear"]), int(items[id]["wear"]) + amount)
	if broken(id):
		sim.emit_event({"type": "item_broken", "item": id, "name": item_rule(id)["name"]})

# --- what the hero has on ---------------------------------------------------------------------------
## The weapon in hand (a rule of combat.json plus kind). A gun without ammo is a club.
func weapon() -> Dictionary:
	return weapon_of(int(worn["weapon"]))

func weapon_of(id: int) -> Dictionary:
	var out := {"kind": "fists", "look": "slash", "damage": 7, "reach": 1.7, "arc": 110, "windup": 0.12, "recover": 0.4, "ammo": 0, "push": 0.6, "item": 0}
	if not items.has(id):
		return out
	var r := item_rule(id)
	if int(r["ammo"]) > 0 and sim.strategy.ammo_total() <= 0:
		out["kind"] = "club"
		out["damage"] = 9
		return out
	out = r.duplicate()
	out["kind"] = str(items[id]["kind"])
	out["item"] = id
	if broken(id):
		out["damage"] = int(float(r["damage"]) * 0.5)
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
## Goods to pay and coins for what is short: {goods, coins, ok}.
func price(cost: Dictionary, coins: int = 0) -> Dictionary:
	var p: Dictionary = sim.skills.price(cost)
	p["coins"] += coins
	p["ok"] = int(p["coins"]) <= int(sim.neighbors.coins)
	return p

func pay(cost: Dictionary, coins: int = 0) -> bool:
	return sim.skills.pay(price(cost, coins))

func buy(kind: String) -> Dictionary:
	var r := rule(kind)
	if r.is_empty():
		return {"ok": false, "reason": "Unknown item."}
	if items.size() >= MOST:
		return {"ok": false, "reason": "No room for more items."}
	if not pay(r["cost"]):
		return {"ok": false, "reason": "Not enough goods or coins."}
	var id := add(kind)
	var slot := slot_of(cfg, kind)
	if int(worn[slot]) == 0:
		worn[slot] = id
	return {"ok": true, "reason": "%s made." % r["name"], "item": id}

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

func repair(id: int) -> Dictionary:
	if not items.has(id):
		return {"ok": false, "reason": "No such item."}
	if sim.guards.with_gun(id) != null and sim.guards.with_gun(id).stay != "":
		return {"ok": false, "reason": "Their gun is their own."}
	if int(items[id]["wear"]) == 0:
		return {"ok": false, "reason": "It is as good as new."}
	if not pay(repair_cost(id)):
		return {"ok": false, "reason": "Not enough goods or coins."}
	items[id]["wear"] = 0
	return {"ok": true, "reason": "%s repaired." % item_rule(id)["name"]}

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
	return {"ok": true, "reason": "%s in use." % item_rule(id)["name"]}

func take_off(slot: String) -> Dictionary:
	if not slot in ["armour", "shoes"]:
		return {"ok": false, "reason": "Pick another weapon instead."}
	worn[slot] = 0
	return {"ok": true, "reason": ""}

# --- save -------------------------------------------------------------------------------------------
func snapshot() -> Dictionary:
	return {"items": items.duplicate(true), "worn": worn.duplicate(), "next": next_id}

static func valid_data(record: Variant, content: Dictionary) -> bool:
	if not record is Dictionary or not record.get("items") is Dictionary or not record.get("worn") is Dictionary or not record.get("next") is int or record["items"].size() > MOST:
		return false
	for id in record["items"]:
		var row: Variant = record["items"][id]
		if not id is int or id < 1 or id >= int(record["next"]) or not row is Dictionary or not row.get("kind") is String or slot_of(content, row["kind"]) == "" or not row.get("wear") is int or int(row["wear"]) < 0:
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
