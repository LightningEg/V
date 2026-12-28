extends RefCounted
## GUARDS (owner, 2026-12-22: "guards are completely different than people. People cannot be guards. Guards come in
## different varieties"). Hired fighters: no bed, no food, no job. Each kind has its own body (toughness, pace, reach)
## and carries one gun from the item pool (sim_gear). Two kinds are hired at home, one in each valley village.
## One order for all: home (they run to whoever attacks the town, its people or the hero near it, and come back) or
## follow (they go with the hero).
const Unit = preload("res://scripts/sim/sim_unit.gd")
const Settlement = preload("res://scripts/systems/settlement.gd")
const Rules = preload("res://scripts/core/slice_rules.gd")
const Valley = preload("res://scripts/core/valley.gd")
const NAMES := ["Ash", "Bryn", "Cole", "Dara", "Eli", "Fenn", "Gale", "Hart", "Iris", "Jory", "Kit", "Lark", "Moss", "Nell", "Oren", "Pike", "Quill", "Reed", "Sage", "Tarn"]
const SPOT := Vector3(3.5, 0, -5.5)
var _world_ref: WeakRef
var sim:
	get:
		return _world_ref.get_ref() if _world_ref != null else null
var cfg: Dictionary = {}
var units: Array = []
var order := "home"
var next_id := 1
## The first Shooter of a run costs what a town of five minutes has (rule "first_cost"), once: a gun stays when its
## Guard is let go, so a price that came back would be a cheap way to rifles.
var first_done := false

func configure(world) -> void:
	_world_ref = weakref(world)
	cfg = world.config["content"]["combat"]
	units = []
	first_done = false

func rule(kind: String) -> Dictionary:
	return cfg["guards"].get(kind, {})

func by_id(id: int):
	for g in units:
		if g.id == id:
			return g
	return null

func with_gun(item: int):
	for g in units:
		if g.gun == item:
			return g
	return null

## Those who can fight or leave now.
func ready() -> Array:
	return units.filter(func(g): return g.hp > 0 and g.state != "down" and not g.away and g.stay == "" and g.squad == 0 and not sim.trips.has(g.id))

## Your own: those lent for one attack do not count.
func own() -> Array:
	return units.filter(func(g): return g.stay == "")

func strength(g) -> int:
	return int(rule(g.kind)["strength"]) + int(sim.skills.power("f_drill", 1)) + stripes(g)

## Up to three stripes for the fights it came back from (data/squads.json): each makes it tougher and hit harder.
func stripes(g) -> int:
	var out := 0
	for need in sim.squads.cfg["stripes"]:
		out += int(g.fights >= int(need))
	return out

func drilled(g) -> float:
	return 1.0 + (float(sim.squads.cfg["stripe_gain"]) + sim.skills.power("c_stripes")) * float(stripes(g))

## It won a fight away from home.
func fought(g) -> void:
	var before := stripes(g)
	g.fights += 1
	if stripes(g) > before:
		var had: int = g.max_hp
		_shape(g)
		g.hp += g.max_hp - had # tougher, not hurt
		sim.emit_event({"type": "guard_stripe", "id": g.id, "name": title_of(g), "stripes": stripes(g)})

func title_of(g) -> String:
	return "%s · %s" % [g.title, rule(g.kind)["name"]]

func _shape(g) -> void:
	var r := rule(g.kind)
	g.max_hp = int(round(float(r["hp"]) * (1.0 + sim.skills.power("f_drill", 2)) * drilled(g)))
	g.hp = mini(g.hp, g.max_hp)
	g.speed = float(r["speed"])

func reshape() -> void:
	for g in units:
		_shape(g)

# --- hiring ----------------------------------------------------------------------------------------
## Goods and coins one costs now: less with a soldiers' camp on your land.
func hire_goods(kind: String) -> Dictionary:
	var out := {}
	var full: Dictionary = rule(kind).get("cost" if first_done else "first_cost", rule(kind).get("cost", {}))
	for good in full:
		out[good] = maxi(1, roundi(float(full[good]) * sim.land.guard_share(sim.settlement)))
	return out

func hire_coins(kind: String) -> int:
	return ceili(float(rule(kind).get("coins", 0)) * sim.land.guard_share(sim.settlement))

func hire_problem(kind: String, buy_missing: bool = false) -> String:
	var r := rule(kind)
	if r.is_empty():
		return "Unknown guard."
	if r.has("from") and not sim.neighbors.found(str(r["from"])):
		return "Find %s first." % sim.neighbors.def(str(r["from"]))["name"]
	if own().size() >= int(cfg["guard_cap"]):
		return "No more than %d guards." % int(cfg["guard_cap"])
	if sim.gear.items.size() >= sim.gear.MOST:
		return "No room for more items."
	var asked: Dictionary = sim.gear.price(hire_goods(kind), hire_coins(kind))
	if not asked["ok" if buy_missing else "own"]:
		return "Not enough goods." if int(asked["missing"]) > 0 and not buy_missing else "Not enough coins."
	return ""

func hire(kind: String, buy_missing: bool = false) -> Dictionary:
	var reason := hire_problem(kind, buy_missing)
	if reason == "" and not sim.gear.pay(hire_goods(kind), hire_coins(kind), buy_missing):
		reason = sim.gear.not_enough(buy_missing)
	if reason != "":
		return {"ok": false, "reason": reason}
	first_done = first_done or rule(kind).has("first_cost")
	var g = add(kind)
	return {"ok": true, "reason": "%s joined." % title_of(g), "guard": g.id}

func add(kind: String):
	var g := Unit.new()
	g.id = next_id
	next_id += 1
	g.kind = kind
	g.title = NAMES[(g.id * 7 + int(sim.seed_value)) % NAMES.size()]
	g.configure(g.id, {"hp": rule(kind)["hp"], "speed": rule(kind)["speed"]}, Settlement.HQ)
	g.position = sim.settlement.open_point_near(Settlement.HQ + Vector3(1.5, 0, 0.5))
	units.append(g)
	_shape(g)
	g.hp = g.max_hp
	g.gun = sim.gear.add(str(rule(kind)["gun"]))
	sim.emit_event({"type": "guard_joined", "id": g.id})
	return g

## Fighters for one attack: "hired" with coins or a "friend" from a village. They bring their gun and take it home.
func lend(kind: String, stay: String) -> void:
	if units.size() >= 2 * int(cfg["guard_cap"]) or sim.gear.items.size() >= sim.gear.MOST:
		return
	add(kind).stay = stay

func send_home() -> void:
	for g in units.duplicate():
		if g.stay != "":
			sim.gear.remove(g.gun)
			units.erase(g)
			sim.emit_event({"type": "guard_left", "id": g.id})

## Let one go. The gun stays.
func dismiss(id: int) -> Dictionary:
	var g = by_id(id)
	if g == null or g.stay != "" or g.squad > 0 or sim.trips.has(id):
		return {"ok": false, "reason": "Not now."}
	units.erase(g)
	sim.emit_event({"type": "guard_left", "id": id})
	return {"ok": true, "reason": "%s left." % g.title}

func set_order(value: String) -> Dictionary:
	if not value in ["home", "follow"]:
		return {"ok": false, "reason": "Guards: Home or Follow me."}
	order = value
	for g in units:
		if g.road != "" or g.squad > 0:
			continue
		g.focus = {}
		g.route.clear()
	return {"ok": true, "reason": "Guards: %s." % ("Follow me" if value == "follow" else "Defend the town")}

## Where one stands when there is nobody to fight.
func post(g) -> Vector3:
	if g.squad > 0:
		return sim.squads.goal(g)
	if g.road != "":
		return sim.roads.goal(g)
	var k := units.find(g)
	if order == "follow":
		var angle := 2.4 + float(k) * 1.1
		return sim.hero.position + Vector3(cos(angle), 0.0, sin(angle)) * (1.7 + 0.5 * float(k / 6))
	var gates := _gates()
	if not gates.is_empty():
		return gates[k % gates.size()] + Vector3(float(k / gates.size()) * 0.9, 0.0, 0.0)
	return SPOT + Vector3(float(k % 4) * 0.9 - 1.3, 0.0, -float(k / 4) * 0.9)

## Just inside each gate: Guards at home stand there, so they move out with the wall (sim_borders).
var _gate_spots: Array = []
var _gates_of: Array = []
func _gates() -> Array:
	var town = sim.settlement
	var now := [town.get_instance_id(), town.revision]
	if now != _gates_of:
		_gates_of = now
		_gate_spots = []
		for b in town.buildings:
			if b["kind"] != "gate":
				continue
			var c: Vector2 = b["rect"].get_center()
			var home: Vector3 = Valley.section_center(town.section_of(b["anchor"]))
			var inward := Vector3(home.x - c.x, 0, home.z - c.y)
			inward = Vector3(signf(inward.x), 0, 0) if absf(inward.x) > absf(inward.z) else Vector3(0, 0, signf(inward.z))
			_gate_spots.append(town.open_point_near(Vector3(c.x, 0, c.y) + inward * 2.4))
	return _gate_spots

func snapshot_view() -> Dictionary:
	var here := ready().size()
	return {"total": own().size(), "ready": here, "away": sim.trips.trip.get("members", []).size(), "roads": units.filter(func(g): return g.road != "").size(), "order": order}

# --- save -------------------------------------------------------------------------------------------
func snapshot() -> Dictionary:
	return {"order": order, "next": next_id, "first_done": first_done, "units": units.map(func(g): return {"id": g.id, "kind": g.kind, "title": g.title, "hp": g.hp, "gun": g.gun, "position": g.position, "away": g.away, "stay": g.stay, "road": g.road, "fights": g.fights, "down": g.remaining if g.state == "down" else 0.0})}

static func valid_data(record: Variant, content: Dictionary, items: Dictionary) -> bool:
	if not record is Dictionary or not record.get("order") in ["home", "follow"] or not record.get("next") is int or not record.get("units") is Array or record["units"].size() > 2 * int(content["guard_cap"]):
		return false
	if not record.get("first_done", false) is bool:
		return false
	var seen := {}
	var guns := {}
	for row in record["units"]:
		if not row is Dictionary or not row.get("id") is int or seen.has(row["id"]) or row["id"] < 1 or row["id"] >= record["next"] or not content["guards"].has(row.get("kind")) or not row.get("title") is String or not row.get("hp") is int or row["hp"] < 0 or not row.get("position") is Vector3 or not row["position"].is_finite() or not row.get("away") is bool or not row.get("down") is float or not is_finite(row["down"]):
			return false
		if not row.get("stay", "") in ["", "hired", "friend"] or not row.get("road", "") is String or str(row.get("road", "")).length() > 40:
			return false
		if not row.get("fights", 0) is int or row.get("fights", 0) < 0 or row.get("fights", 0) > 1000000:
			return false
		var gun: Variant = row.get("gun")
		if not gun is int or guns.has(gun) or (gun != 0 and (not items.has(gun) or not bool(content["weapons"].get(items[gun]["kind"], {}).get("guard", false)))):
			return false
		seen[row["id"]] = true
		if gun != 0:
			guns[gun] = true
	return true

func restore(record: Dictionary) -> void:
	units = []
	order = str(record["order"])
	next_id = int(record["next"])
	first_done = bool(record.get("first_done", next_id > 1)) # older games: whoever had a Guard paid the full price
	for row in record["units"]:
		var g := Unit.new()
		g.kind = row["kind"]
		g.configure(int(row["id"]), {"hp": rule(g.kind)["hp"], "speed": rule(g.kind)["speed"]}, row["position"])
		g.title = row["title"]
		g.gun = row["gun"]
		g.away = row["away"]
		g.stay = row.get("stay", "")
		g.road = row.get("road", "") # one that is no village any more is dropped by sim_roads
		g.fights = row.get("fights", 0)
		units.append(g)
		_shape(g)
		g.hp = clampi(int(row["hp"]), 0, g.max_hp)
		if float(row["down"]) > 0.0 or g.hp == 0:
			g.hp = 0
			g.state = "down"
			g.remaining = maxf(1.0, float(row["down"]))
