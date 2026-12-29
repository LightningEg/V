extends RefCounted
## THE RIGHT WEAPON (owner, 2026-12-29: "Eventually we want it all to be linked, how we design weapons matches the
## monsters"). Each kind of land has monsters of its own (nests.json "homes"), each kind of monster two or three weapons
## made for it (combat.json "fits"), and it leaves what those weapons need for their form (nests.json "materials").
## Only where the player goes by choice: in nests the right weapon does half as much again and no shield stops it, any
## other one a third less. In a raiders' camp, where all kinds sit together, the right one gains and none loses.
## Attacks on the town, small groups, the pass and land 0 know nothing of it. It stands in for the thick hides there
## (sim_hides.gd): two rules at once nobody could read. Towers, fire, mines and bare hands are as they were.
const NESTS := 100
const PASS := 600
const CAMPS := 700
const ATTACKS := 1000
var _world_ref: WeakRef
var sim:
	get:
		return _world_ref.get_ref() if _world_ref != null else null
var cfg: Dictionary = {}

func configure(world) -> void:
	_world_ref = weakref(world)
	cfg = world.config["content"]["combat"]["fits"]

func counts(e) -> bool:
	return sim.settlement.land.number != 0 and e.id >= NESTS and e.id < ATTACKS and (e.id < PASS or e.id >= CAMPS)

## The weapons made for this kind ([] = all alike).
func weapons(kind: String) -> Array:
	return cfg["kinds"].get(kind, [])

## The kinds this weapon is made for.
func prey(weapon: String) -> Array:
	return cfg["kinds"].keys().filter(func(kind): return cfg["kinds"][kind].has(weapon))

## Kinds of land where most of those live that this weapon is made for: ["forest", ...].
func lands(weapon: String) -> Array:
	var homes: Dictionary = sim.nests.data["rim"]["homes"]
	return homes.keys().filter(func(type): return homes[type]["kinds"].keys().any(func(kind): return not cfg["everywhere"].has(kind) and weapons(kind).has(weapon)))

## How much of its harm this weapon does to that kind in a nest or, `camp`, among raiders.
func part(kind: String, weapon: String, camp: bool = false) -> float:
	if weapons(kind).is_empty() or not sim.config["content"]["combat"]["weapons"].has(weapon):
		return 1.0
	if weapons(kind).has(weapon):
		return float(cfg["right"])
	return 1.0 if camp or cfg["everywhere"].has(kind) else float(cfg["wrong"])

## The same for a blow at this one. `with`: the weapon in somebody's hand, `by`: who strikes ("arm": what was thrown).
func through(e, with: Dictionary, by: Dictionary = {}) -> float:
	var goes := part(e.kind, str(with.get("kind", by.get("arm", ""))), e.id >= CAMPS)
	return 1.0 if goes < 1.0 and (with.get("through", false) or e.open > 0.0) else goes

## Those of a nest or camp worth a word, the most frequent first: [[kind, how many]].
func special(enemies: Array) -> Array:
	var many := {}
	for e in enemies:
		if e.is_alive():
			many[e.kind] = int(many.get(e.kind, 0)) + 1
	var out: Array = many.keys().filter(func(kind): return not weapons(kind).is_empty()).map(func(kind): return [kind, many[kind]])
	out.sort_custom(func(a, b): return a[1] * (1 if cfg["everywhere"].has(a[0]) else 10) > b[1] * (1 if cfg["everywhere"].has(b[0]) else 10))
	return out

## "Spear, Shotgun"
func names(kind: String) -> String:
	return ", ".join(PackedStringArray(weapons(kind).map(func(w): return str(sim.config["content"]["combat"]["weapons"][w]["name"]))))

static func problem(rule: Variant, combat: Dictionary) -> String:
	if not rule is Dictionary or not rule.get("kinds") is Dictionary or not rule.get("everywhere") is Array:
		return "combat.fits: kinds and everywhere"
	for key in {"right": [1.0, 2.0], "wrong": [0.5, 1.0]}:
		var span: Array = {"right": [1.0, 2.0], "wrong": [0.5, 1.0]}[key]
		if not (rule.get(key) is float or rule.get(key) is int) or float(rule[key]) < span[0] or float(rule[key]) > span[1]:
			return "combat.fits.%s: %s to %s" % [key, span[0], span[1]]
	var used := {}
	for kind in rule["kinds"]:
		var arms: Variant = rule["kinds"][kind]
		if not combat["enemies"].has(kind) or bool(combat["enemies"][kind].get("boss", false)) or not arms is Array or arms.is_empty() or not arms.all(func(w): return combat["weapons"].has(w)):
			return "combat.fits.kinds.%s: known weapons for a known kind, no boss" % kind
		for w in arms:
			used[w] = true
	for w in combat["weapons"]:
		if not used.has(w):
			return "combat.fits: %s is made for nobody" % w
	if not rule["everywhere"].all(func(kind): return rule["kinds"].has(kind)):
		return "combat.fits.everywhere: kinds of the table"
	if not rule.get("first") is Array or rule["first"].size() < 2 or not rule["first"].all(func(w): return combat["weapons"].has(w) and int(combat["weapons"][w]["ammo"]) == 0 and not combat["weapons"][w].has("powder")):
		return "combat.fits.first: weapons that need no ammo"
	return ""
