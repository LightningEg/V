extends RefCounted
## THICK HIDES (owner, 2026-12-27: "enemies that can only be damaged by certain type of weapons effectively or a certain
## level like lvl 2 sniper or lvl 2 shotgun"). Each run draws which kinds of infected grow one, when, and what gets
## through: another reason to look at what is coming, and another arm than last time. Nobody is ever safe from a blow:
## the wrong weapon does a third, towers, fire and blasts not quite half. Bosses have none.
## Two things get through each hide, from two chains (2026-12-27, "how it is all connected"): the weapon and `also`,
## another weapon, fire or blasts. So a town of wood or stone has an answer as often as one of scrap.
## They come with the danger level (sim_raids.gd), so the page behind the skull tells of one a level ahead, in time to
## get the weapon; and that kind then comes in greater numbers.
## Worked out from the land's number, so nothing is saved. Land 0 (tests, tools) has none. Figures: combat.json "hides".
const WAYS := ["fire", "blasts"]
var _world_ref: WeakRef
var sim:
	get:
		return _world_ref.get_ref() if _world_ref != null else null
var cfg: Dictionary = {}
var _drawn: Array = []
var _drawn_for := -1
## How many had grown when we last looked (-1: not yet, as after a load: those are no news).
var _known := -1

func configure(world) -> void:
	_world_ref = weakref(world)
	cfg = world.config["content"]["combat"]["hides"]
	_known = -1

static func draw(rule: Dictionary, number: int) -> Array:
	if number == 0:
		return []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([number, "hides"])
	var kinds: Array = rule["kinds"].duplicate()
	var used: Array = []
	var out: Array = []
	for i in int(rule["how_many"][rng.randi() % rule["how_many"].size()]):
		var step: Dictionary = rule["steps"][i]
		var weapons: Array = step["weapons"].filter(func(w): return not used.has(w))
		var weapon := str(weapons[rng.randi() % weapons.size()])
		used.append(weapon)
		out.append({"kind": str(kinds.pop_at(rng.randi() % kinds.size())), "weapon": weapon, "level": int(step["level"]), "from": int(step["from"])})
	rng.seed = hash([number, "hides", "also"]) # apart, so that it changes nothing of the draw above
	for h in out:
		var ways: Array = rule["also"][h["weapon"]]
		h["also"] = str(ways[rng.randi() % ways.size()])
	return out

## All of this run, grown or not: [{kind, weapon, level, from (danger level)}].
func all() -> Array:
	if _drawn_for != sim.settlement.land.number:
		_drawn_for = sim.settlement.land.number
		_drawn = draw(cfg, _drawn_for)
		for h in _drawn: # not before that kind comes at all
			h["from"] = maxi(int(h["from"]), sim.raids.comes_at(h["kind"]))
	return _drawn

## The hide this kind has at that danger level ({} = none).
func of(kind: String, level: int = -1) -> Dictionary:
	if level < 0:
		level = sim.raids.level_in(0.0)
	for h in all():
		if h["kind"] == kind and level >= int(h["from"]):
			return h
	return {}

## What is left of a hit. `weapon`: as in sim_gear.weapon_of; {} = a tower, fire or a blast. `way`: "fire" or "blasts".
func through(kind: String, weapon: Dictionary, way: String = "") -> float:
	var h := of(kind)
	if h.is_empty():
		return 1.0
	if way != "" and way == h["also"]:
		return 1.0
	if weapon.is_empty():
		return float(cfg["others"])
	if not str(weapon.get("kind", "")) in [h["weapon"], h["also"]]:
		return float(cfg["wrong"])
	return 1.0 if sim.gear.mark_of(int(weapon.get("item", 0))) >= int(h["level"]) else float(cfg["below"])

## "Shotgun II", "fire"
func weapon_name(h: Dictionary, part: String = "weapon") -> String:
	if h[part] in WAYS:
		return h[part]
	return str(sim.config["content"]["combat"]["weapons"][h[part]]["name"]) + (" " + sim.gear.roman(int(h["level"])) if int(h["level"]) > 1 else "")

## After a load: what has grown already is no news.
func forget() -> void:
	_known = -1

func looked() -> bool:
	return _known >= 0

func words(kind: String, level: int = -1) -> String:
	var h := of(kind, level)
	return "Thick hide: " + figures(h) if not h.is_empty() else ""

## "Shotgun II and fire do all their harm, other weapons 35%, towers 45%"
func figures(h: Dictionary) -> String:
	return "%s and %s do all their harm, other weapons %d%%, other towers %d%%" % [weapon_name(h), weapon_name(h, "also"), roundi(float(cfg["wrong"]) * 100.0), roundi(float(cfg["others"]) * 100.0)]

func step() -> void:
	var grown := all().filter(func(h): return not of(h["kind"]).is_empty())
	if _known >= 0:
		for h in grown.slice(_known):
			sim.emit_event({"type": "hide_grown", "kind": h["kind"], "name": str(sim.config["content"]["combat"]["enemies"][h["kind"]]["name"]), "text": "%ss grow a thick hide: %s" % [sim.config["content"]["combat"]["enemies"][h["kind"]]["name"], figures(h)]})
	_known = grown.size()

static func problem(rule: Variant, combat: Dictionary) -> String:
	if not rule is Dictionary or not rule.get("kinds") is Array or not rule.get("how_many") is Array or rule["how_many"].is_empty() or not rule.get("steps") is Array:
		return "combat.hides: kinds, how_many and steps"
	if not rule["kinds"].all(func(k): return combat["enemies"].has(k) and not bool(combat["enemies"][k].get("boss", false))):
		return "combat.hides.kinds: known ones, no boss"
	if not rule["how_many"].all(func(n): return (n is float or n is int) and int(n) >= 0 and int(n) <= mini(rule["steps"].size(), rule["kinds"].size())):
		return "combat.hides.how_many: 0 to the number of steps"
	if not (rule.get("many") is float or rule.get("many") is int) or float(rule["many"]) < 1.0:
		return "combat.hides.many: 1 and more"
	for part in ["others", "wrong", "below"]:
		if not (rule.get(part) is float or rule.get(part) is int) or float(rule[part]) < 0.2 or float(rule[part]) > 1.0:
			return "combat.hides.%s: 0.2-1, nobody is safe from a blow" % part
	for step_rule in rule["steps"]:
		for w in step_rule.get("weapons", []):
			var ways: Variant = rule.get("also", {}).get(w)
			if not ways is Array or ways.is_empty() or not ways.all(func(a): return a != w and (a in WAYS or combat["weapons"].has(a))):
				return "combat.hides.also.%s: what else gets through, another weapon, fire or blasts" % w
	var last := 0
	for step_rule in rule["steps"]:
		if not step_rule is Dictionary or not step_rule.get("weapons") is Array or step_rule["weapons"].size() < rule["steps"].size() or not step_rule["weapons"].all(func(w): return combat["weapons"].has(w)) or not (step_rule.get("from") is float or step_rule.get("from") is int) or int(step_rule["from"]) <= last or not int(step_rule.get("level", 0)) in [1, 2, 3]:
			return "combat.hides.steps: weapons (at least one more than there are steps before), rising from, level 1-3"
		last = int(step_rule["from"])
	return ""
