extends RefCounted
## STRONG MOVES (owner, 2026-12-28: "better fighting", and "I still want auto fighting. Again, like, make it easier for
## me"). Every fourth blow of the hero is the strong move of the weapon in hand. It comes by itself, there is no button:
## the hero walks, the game strikes. Every weapon has its own, mark II makes it better and mark III changes it, so
## another weapon is another way to fight. A strong move takes no more ammo or wear than a plain blow.
## Two skills of the Fight branch hang on it, and only one of them can be had: Hot blood (every kill makes the blows of the
## hero harder) and Volley (Guards shoot along). Figures: combat.json, "move" of each weapon.
## All of it lasts moments and is not saved.
const Crust = preload("res://scripts/sim/sim_crust.gd")
const HEAT_MOST := 5
const HEAT_SECONDS := 8.0
const BOOM := 2.2
var _world_ref: WeakRef
var sim:
	get:
		return _world_ref.get_ref() if _world_ref != null else null
## Blows since the last strong move.
var blows := 0
## Kills that still heat the blood, and for how long.
var heat := 0
var _heat_left := 0.0
var _rules := {} # [kind, mark] -> the move

func configure(world) -> void:
	_world_ref = weakref(world)
	_rules = {}
	reset()

func reset() -> void:
	blows = 0
	heat = 0
	_heat_left = 0.0

## The move of a weapon at a mark ({} = it has none): each mark changes some figures of the one before.
func of(kind: String, mark: int = 1) -> Dictionary:
	var key := [kind, mark]
	if not _rules.has(key):
		_rules[key] = made(sim.config["content"]["combat"]["weapons"].get(kind, {}), mark)
	return _rules[key]

static func made(weapon: Dictionary, mark: int) -> Dictionary:
	if not weapon.has("move"):
		return {}
	var out: Dictionary = weapon["move"].duplicate()
	out.erase("marks")
	for i in mini(mark - 1, weapon["move"]["marks"].size()):
		out.merge(weapon["move"]["marks"][i], true)
	return out

## Which blow is the strong one: the fourth, sooner with Practice.
func every() -> int:
	return maxi(2, (int(sim.skills.power("f_quick")) if sim.skills.has("f_quick") else int(sim.config["content"]["combat"]["hero"]["move_every"])) - int(sim.spoils.power("echo")))

## Is the blow that comes now the strong one?
func ready(weapon: Dictionary) -> bool:
	return blows + 1 >= every() and not of(str(weapon["kind"])).is_empty()

func step(delta: float) -> void:
	if heat > 0:
		_heat_left -= delta
		if _heat_left <= 0.0:
			heat = 0

## How many times harder the blows of the hero are for the last kills.
func fury() -> float:
	return 1.0 + sim.skills.power("f_blood") * heat

## The hero killed one: it heats the blood, and with Hot blood 3 it heals him. With Bigger blasts beside it every tenth goes off.
var _tenth := 0
func killed(e) -> void:
	var hero = sim.hero
	if sim.skills.has("x_drink") and hero.hp > 0:
		hero.hp = mini(hero.max_hp, hero.hp + maxi(1, roundi(float(hero.max_hp) * sim.skills.power("x_drink"))))
	if sim.skills.has("d_boom"):
		_tenth = (_tenth + 1) % 10
		if _tenth == 0: # a moment later, so that one blast does not set off the next within itself
			var at := Vector3(e.position.x, 0, e.position.z)
			sim.blasts.shells.append({"at": at, "left": 0.05, "wide": BOOM * sim.blasts.wide(), "amount": maxi(1, roundi(float(sim.gear.weapon()["damage"]) * 2.0 * sim.blasts.might())), "push": 1.6, "by": {}, "from": at, "look": "grenade"})
	if sim.skills.has("f_blood"):
		heat = mini(heat + 1, HEAT_MOST)
		_heat_left = HEAT_SECONDS

## The strong move. `weapon` and `amount` as for a plain blow. How many it struck.
func strike(weapon: Dictionary, amount: int, target) -> int:
	blows = 0
	var combat = sim.combat
	var hero = sim.hero
	var by := {"type": "hero"}
	if weapon["look"] == "blast":
		by["arm"] = weapon["kind"]
	var move := of(str(weapon["kind"]), sim.gear.mark_of(int(weapon.get("item", 0))))
	var arm := weapon.duplicate()
	arm["look"] = str(sim.gear.rule(str(weapon["kind"])).get("look", weapon["look"])) # the move of the plain weapon, whatever its form
	arm["strong"] = true
	arm.erase("cleave")
	arm.erase("shots") # a form that shoots at several; the move has its own number
	arm["reach"] = float(weapon["reach"]) * float(move.get("reach", 1.0))
	arm["arc"] = float(move.get("arc", weapon["arc"]))
	arm["push"] = float(move.get("push", weapon["push"]))
	if move.get("through", false) or sim.skills.has("x_split"):
		arm["through"] = true
	var hit := maxi(1, roundi(float(amount) * float(move["damage"]) * float(weapon.get("move_part", 1.0)) * sim.trips.move_factor()))
	var shots := int(move.get("shots", 1))
	var struck: Array = []
	var aims: Array = []
	var at: Vector3 = target.position if target != null else hero.position + hero.facing * float(arm["reach"])
	if weapon["look"] == "blast" or shots > 1:
		# At as many different ones as there are, then again at the first.
		var all: Array = combat.nearest_enemies(hero.position, float(arm["reach"]), shots)
		if target != null and all.has(target):
			all.erase(target)
			all.push_front(target)
		for i in shots if not all.is_empty() else 0:
			var one = all[i % all.size()]
			if not one.is_alive():
				continue
			aims.append(one.position)
			if weapon["look"] == "blast":
				sim.blasts.throw(hero.position, one, float(weapon["splash"]), hit, float(arm["push"]), by, "grenade")
			else:
				struck.append_array(combat.strike_all(hero.position, hero.facing, arm, hit, float(arm["reach"]), one, 1.0, by))
	else:
		aims.append(at)
		struck = combat.strike_all(hero.position, hero.facing, arm, hit, float(arm["reach"]), target, 1.0, by)
	if weapon["look"] != "blast":
		combat.beside(target, struck, hit, arm)
	var stun := float(move.get("stun", 0.0))
	var ends := float(move.get("ends", 0.0))
	var fell := false
	for e in struck:
		if e.crust > 0 and Crust.fires(weapon): # it bounced off
			continue
		if e.is_alive() and float(e.hp) <= float(e.max_hp) * ends and not combat.is_boss(e):
			combat.hit_enemy(e, e.hp, hero.position, 0.0, true, by, {"kind": weapon["kind"], "item": weapon.get("item", 0), "through": true})
		if e.is_alive() and stun > 0.0:
			combat.stun(e, stun)
		fell = fell or not e.is_alive()
	if fell and move.get("again", false):
		blows = every() - 1
	sim.emit_event({"type": "hero_move", "look": arm["look"], "kind": weapon["kind"], "from": hero.position, "to": at, "aims": aims, "hits": struck.size(), "reach": float(arm["reach"]), "arc": float(arm["arc"]), "stun": stun})
	var volley: float = sim.skills.power("f_volley")
	if volley > 0.0:
		combat.volley(volley)
	return struck.size()

# --- for the screen --------------------------------------------------------------------------------------------
## What a mark brings, in words.
func text(kind: String, mark: int) -> String:
	return str(of(kind, mark).get("text", ""))

# --- data ------------------------------------------------------------------------------------------------------
const FIGURES := {"damage": [0.5, 10], "arc": [0, 360], "reach": [0.5, 3], "push": [0, 8], "stun": [0, 4], "shots": [1, 8], "ends": [0, 0.6]}
static func problem(weapon: Dictionary) -> String:
	var move: Variant = weapon.get("move")
	if not move is Dictionary or not move.get("name") is String or not move.get("marks") is Array or move["marks"].size() != 2 or not move["marks"].all(func(m): return m is Dictionary and m.get("text") is String) or not move.has("damage"):
		return "move: a name, damage, and what its two marks change"
	for mark in [1, 2, 3]:
		var row := made(weapon, mark)
		if not row.get("text") is String or row["text"].is_empty() or row["text"].split(" ", false).size() > 12:
			return "move: a text of 12 words at most"
		for key in row:
			if key in ["name", "text"] or (key in ["through", "again"] and row[key] is bool):
				continue
			if not FIGURES.has(key) or not (row[key] is float or row[key] is int) or float(row[key]) < FIGURES[key][0] or float(row[key]) > FIGURES[key][1]:
				return "move: " + str(key)
	return ""
