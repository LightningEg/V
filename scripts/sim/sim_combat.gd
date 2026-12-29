extends RefCounted
## FIGHTING, in real time (owner, 2026-12-22): the hero strikes by itself whenever an enemy is in reach, so the
## player's skill is the walking: every enemy has to stop and wind up, and shows what is coming. Walking in circles is no
## answer (owner, 2026-12-24): blows end in a lunge, spits and leaps go where he is heading.
## Whom an enemy goes for ("aggro"): _choose, _angered and _still_worth_it.
## Also here: what attackers go for, guards, guard towers, damage to buildings, healing and who falls.
## On your own land everybody always heals and nobody dies for good; outside, people and guards can die.
## Figures: data/combat.json. Views read units and events only.
const Rules = preload("res://scripts/core/slice_rules.gd")
const Settlement = preload("res://scripts/systems/settlement.gd")
const Valley = preload("res://scripts/core/valley.gd")
const Crust = preload("res://scripts/sim/sim_crust.gd")
const Habits = preload("res://scripts/sim/sim_habits.gd")
const HQ_RECT := Rect2(-2, -3.5, 4, 3)
const BAND_FEAR := 0.2
## Guards: how much faster they run than they walk; the share of their health below which one at home comes back onto
## the land, and the share it needs to go out again.
const RUN := 1.35
const FALL_BACK := 0.35
const GO_OUT := 0.7
## Further away than this nobody spits at a Guard who is healing.
const SPIT_ROOM := 10.0
## The hero stays with whom he fights unless somebody else is this much nearer: no spinning round between two.
const NEARER := 0.5
## Seconds of getting up: the hero at HQ, and the last ones of a Guard or a person who is down.
const GET_UP := 0.5
const RISE := 1.0
const NO_GOAL := ["paving", "wall", "gate", "lamp_post"]
## A way through something solid counts as this many extra metres.
const THROUGH := 9.0
var _world_ref: WeakRef
var sim:
	get:
		return _world_ref.get_ref() if _world_ref != null else null
var cfg: Dictionary = {}
## Damage taken so far: building anchor -> points; the HQ apart.
var hurt: Dictionary = {}
var hq_hurt := 0.0
## HQ fell and is not mended yet: it stands there as a ruin (looks only, it works on).
var hq_down := false
## People: worker id -> health left (absent = full), seconds since hit, and seconds still down.
var person_hp: Dictionary = {}
var person_calm: Dictionary = {}
var person_down: Dictionary = {}
## Worker id -> where they hide (INF while they still look for a place).
var hiding: Dictionary = {}
var hero_calm := 99.0
var hero_heal := 0.0
## Seconds the hero has not fought.
var hero_rest := 99.0
var _hero_target = null
## Knocked out: seconds the hero still lies where he fell, then seconds of getting up at HQ. Never saved: a save made
## meanwhile holds him awake at HQ already.
var hero_down := 0.0
var hero_rise := 0.0
var _towers: Dictionary = {}
## Fire towers: anchor -> bursts left of the fuel burning now.
var charge: Dictionary = {}
## Sharp towers: every second shot costs no ammo.
var _free_shot := false
var _spared_shots := 0.0
## Who with Thick skin still has a part of a blow to come (-1 = the hero, else a Guard's id): blows are whole numbers.
var _soaked := {}
## Bursters that fell and go off in a moment: [{at, left, blast, damage, kind, band}]. Under a second, never saved.
var fuses: Array = []
const FUSE := 0.8
## Puddles of a spit: [{at, left, blast, damage, beat}]. A few seconds, never saved.
var pools: Array = []
## Places where something comes down in a moment, or burns: [middle, radius, hole, way it runs]. Made anew every step.
var _rings: Array = []
var _on_hero := 0
## A shield covers this much of the front (cosine), an unshielded back takes all.
const SHIELD := 0.35
## A Rammer that has run past stands dazed: hits count for so much more.
const DAZED := 1.6
## The last part of a wind-up, in which a blow lunges forward.
const LUNGES := 0.2
## So many go for the hero at once; the others wait their turn.
const MOST_ON_HERO := 3
## Whoever hits one is what it wants for so many seconds, as if they stood so many metres nearer than they do.
const ANGRY := 4.0
const ANGER_PULLS := 6.0
## One that has not come nearer for so long lets it be, and does not look at them again for so long.
const VAIN := 2.4
const BORED := 6.0
const THINKS := 0.4
## How far out of its place an infected of a nest follows whoever hits it from there.
const ANGRY_OUT := 12.0
const LEAP_SPEED := 13.0
const HOOK_WAY := 6.5
## What a spit leaves on the ground hurts so often a second; no more puddles than this at once.
const BURNS := 0.5
const MOST_POOLS := 12
const CHARGE_SPEED := 9.5
const CHARGE_WAY := 9.0
## A howl drives on for so long; a boss that is badly hurt drives itself on.
const FURY := 6.0
const FURY_WALK := 1.35
const FURY_WIND := 0.75
const RAGE := 0.35
var _grid: AStarGrid2D
var _grid_key := -1
var _tick := 0
var _enemies: Array = []
var _solids: Array = []
## Which of them lie in a square of 2 m, in the same order: square -> [[rect, number], ...].
var _solid_at: Dictionary = {}
const NONE: Array = []

func configure(world) -> void:
	_world_ref = weakref(world)
	cfg = world.config["content"]["combat"]

# --- who is there -------------------------------------------------------------------------------------
## Enemies that are awake now.
func enemies() -> Array:
	return _enemies

## Is anybody here still in its crust (sim_crust.gd)?
var _stone := false
func _collect() -> void:
	_enemies = []
	for u in sim.raids.units:
		if u.hp > 0:
			_enemies.append(u)
	# Nearly every nest lies far from everybody who could wake it: one look settles those.
	_wakers = [sim.hero.position]
	for g in sim.guards.units:
		_wakers.append(g.position)
	var far := maxf(maxf(float(sim.nests.data["aggro"]), float(sim.nests.data["leash"])), 16.0) + 0.1
	for nest in sim.nests.nests:
		if nest["cleared"]:
			continue
		# One that slept a moment ago is looked at in every other step.
		if not nest["engaged"] and (int(nest["id"]) + _tick) % 2 == 1 and _asleep.has(nest["id"]):
			continue
		_asleep.erase(nest["id"])
		if not nest["engaged"] and not _somebody(nest["center"], far):
			var asleep := true
			for e in nest["enemies"]:
				if e.active:
					asleep = false
					break
			if asleep:
				_asleep[nest["id"]] = true
				continue
		_wake(nest)
		for e in nest["enemies"]:
			if e.is_alive() and e.active:
				_enemies.append(e)
	for camp in sim.roads.camps.values():
		_wake(camp)
		for e in camp["enemies"]:
			if e.is_alive() and e.active:
				_enemies.append(e)

var _wakers: Array[Vector3] = []
## Nests in which nobody moved when they were last looked at.
var _asleep := {}
func _somebody(c: Vector3, far: float) -> bool:
	for p in _wakers:
		if absf(p.x - c.x) <= far and absf(p.z - c.z) <= far:
			return true
	return false

## A nest (or a raiders' camp on a trade road) wakes when the hero or a guard comes close and goes back when they are gone. It never leaves its place.
func _wake(nest: Dictionary) -> void:
	var c: Vector3 = nest["center"]
	var radius := float(nest.get("aggro", sim.nests.data["aggro"]))
	var from_hero := _gap(sim.hero.position, c)
	var near := from_hero <= radius
	# Those of the rim stroll about: walking into one of them wakes them all.
	if not near and int(nest["level"]) > 0 and from_hero < 16.0:
		var close := float(sim.nests.data["rim"]["wakes_near"])
		near = sim.hero.hp > 0 and nest["enemies"].any(func(e): return e.is_alive() and _gap(sim.hero.position, e.position) <= close)
	# One that was shot from outside may still be up: it goes home and lies down again.
	if not near and not nest["engaged"] and sim.guards.units.is_empty() and not nest["enemies"].any(func(e): return e.active):
		return
	for g in sim.guards.units:
		# Guards at home who run past a nest leave it asleep: a nest is only ever your choice.
		# Those who keep a road wake the camps on it.
		# A squad wakes the one it was sent to.
		var means_it: bool = sim.squads.wakes(g, nest) if g.squad > 0 else (nest.has("road") if g.road != "" else sim.guards.order == "follow")
		near = near or (g.hp > 0 and not g.away and (means_it or sim.trips.has(g.id)) and _gap(g.position, c) <= radius)
	var leash := float(sim.nests.data["leash"])
	if nest.has("pass"):
		near = near or sim.warden.keeps_on(nest)
	var stay: bool = near or (nest["engaged"] and (_gap(sim.hero.position, c) <= leash or sim.guards.units.any(func(g): return g.hp > 0 and not g.away and _gap(g.position, c) <= leash)))
	if stay and not nest["engaged"]:
		sim.emit_event({"type": "nest_awake", "nest": int(nest["id"])})
	nest["engaged"] = stay
	for e in nest["enemies"]:
		if not e.is_alive():
			continue
		if stay:
			e.active = true
		elif e.active and _gap(e.position, e.home) < 0.3:
			e.active = false
			e.state = "idle"
			e.route.clear()

static func _gap(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func enemy_near(p: Vector3, radius: float) -> bool:
	for e in _enemies:
		# A band is no reason to stop the work: people make way for it only when it is really close.
		var most: float = radius * radius * (BAND_FEAR if e.band else 1.0)
		var at: Vector3 = e.position
		if (at.x - p.x) * (at.x - p.x) + (at.z - p.z) * (at.z - p.z) <= most:
			return true
	return false

func inside(p: Vector3) -> bool:
	return sim.settlement.owned.has(sim.settlement.section_of(sim.settlement.cell_at(p)))

## The hero is in a fight now (no gathering, building or machine work meanwhile).
func fighting() -> bool:
	return hero_rest < 0.6

# --- one step -----------------------------------------------------------------------------------------
## Ways looked for in this step. A whole band sets out together and a whole town runs for the houses together: a few
## find their way in each step, the others a moment later. Whoever always comes after the same others gets a sure turn
## once a second.
const WAYS_A_STEP := 4
const SURE_WAY := 10
var ways_found := 0

func _may_search(id: int) -> bool:
	ways_found += 1
	return ways_found <= WAYS_A_STEP or _sure_turn(id)

func _sure_turn(id: int) -> bool:
	return (int(sim.clock.ticks) + id) % SURE_WAY == 0

func step(delta: float) -> void:
	ways_found = 0
	_tick = sim.clock.ticks # the same in a loaded game
	_collect()
	_stone = _enemies.any(func(e): return e.crust > 0)
	hero_calm += delta
	hero_rest += delta
	sim.moves.step(delta)
	_step_hero(delta)
	if not _enemies.is_empty():
		_crowd()
		_on_hero = 0
		for u in _enemies:
			if u.state == "windup" and u.focus.get("type", "") == "hero":
				_on_hero += 1
		ways_found = WAYS_A_STEP / 2 # half the turns are enough for those who walk in one after the other
		_one_look = true
		for u in _enemies:
			_step_enemy(u, delta)
		_one_look = false
		ways_found = 0 # the people who run for cover in the next step have ways of their own
		_step_towers(delta)
	if not fuses.is_empty():
		_step_fuses(delta)
	if not pools.is_empty():
		_step_pools(delta)
	sim.blasts.step(delta)
	_step_guards(delta)
	_step_people(delta)
	_mend(delta)
	_heal(delta)

# --- the hero -----------------------------------------------------------------------------------------
var habits := Habits.new()
func _step_hero(delta: float) -> void:
	var hero = sim.hero
	habits.step(delta, hero.position)
	if hero.down:
		_lie(delta)
		return
	if _enemies.is_empty() and hero.attack_phase == "idle":
		return
	if hero.attack_phase != "idle":
		hero_rest = 0.0
		hero.attack_timer -= delta
		if _hero_target != null and _hero_target.is_alive():
			hero.face(_hero_target.position - hero.position)
		if hero.attack_timer > 0.0001:
			return
		if hero.attack_phase == "windup":
			var used := Crust.hand(sim.gear.weapon(), _hero_target)
			_hero_strike()
			hero.attack_phase = "recovery"
			hero.attack_timer = float(used["recover"]) * float(used.get("habit", {}).get("quick", 1.0)) / ((1.0 + sim.skills.power("f_arm", 1)) * sim.spoils.quick())
			return
		hero.attack_phase = "idle"
		hero.attack_timer = 0.0
	var weapon: Dictionary = sim.gear.weapon()
	_hero_target = _keep_target(_hero_target, float(weapon["reach"]), Crust.near(weapon))
	if _hero_target == null:
		return
	weapon = Crust.hand(weapon, _hero_target)
	hero_rest = 0.0
	hero.face(_hero_target.position - hero.position)
	hero.attack_move_factor = float(weapon.get("walk", sim.config["combat"]["attack_move_factor"]))
	hero.attack_phase = "windup"
	hero.attack_timer = float(weapon["windup"])
	sim.emit_event({"type": "hero_swing", "look": weapon["look"], "kind": weapon["kind"], "reach": float(weapon["reach"]), "arc": float(weapon["arc"]), "windup": hero.attack_timer, "recover": float(weapon["recover"]) * float(weapon.get("habit", {}).get("quick", 1.0)) / ((1.0 + sim.skills.power("f_arm", 1)) * sim.spoils.quick()), "strong": sim.moves.ready(weapon)})

## `stone`: how near one in its crust has to be to count (a gun does nothing to it from further off).
func _nearest_enemy(from: Vector3, reach: float, stone: float = INF):
	var best = null
	var best_d := INF
	for e in _enemies:
		if e.hp <= 0:
			continue
		var at: Vector3 = e.position
		var d: float = Vector2(at.x - from.x, at.z - from.z).length() - e.radius
		if e.crust > 0 and stone < INF:
			if d > stone:
				continue
			d -= Crust.MEANT
		if d <= reach and d < best_d:
			best = e
			best_d = d
	return best

## Whom the hero strikes next: the same one as before while it can be reached and nobody is clearly nearer.
func _keep_target(last, reach: float, stone: float = INF):
	var best = _nearest_enemy(sim.hero.position, reach, stone)
	if best == null or last == null or best == last or not last.is_alive() or not _enemies.has(last) or stone < INF and (best.crust > 0 or last.crust > 0):
		return best
	var far: float = _gap(last.position, sim.hero.position) - last.radius
	return last if far <= reach and far - (_gap(best.position, sim.hero.position) - best.radius) < NEARER else best

var _free_hand := false

## For those who fire: whoever is still in its crust comes last, and only within arm's reach.
func _aim_of(from: Vector3, gun: Dictionary):
	var it = _nearest_enemy(from, float(gun["reach"]), -INF if _stone and Crust.fires(gun["weapon"]) else INF)
	return it if it != null or not _stone else _nearest_enemy(from, float(Crust.BUTT["reach"]))

## Strong arm 3: a blow or shot of the hero also hits those right beside the one it was meant for, half as hard. Not in the
## same blow twice: a slash that reached them already is enough.
const BESIDE := 1.6
func beside(target, struck: Array, amount: int, weapon: Dictionary) -> void:
	if target == null or not sim.skills.has("x_beside"):
		return
	for e in nearest_enemies(target.position, BESIDE, 4):
		if e != target and not struck.has(e):
			hit_enemy(e, maxi(1, roundi(float(amount) * 0.5)), sim.hero.position, float(weapon["push"]) * 0.5, weapon.get("through", false), {"type": "hero"}, weapon)

func _hero_strike() -> void:
	var weapon: Dictionary = Crust.hand(sim.gear.weapon(), _hero_target)
	var amount := int(float(weapon["damage"]) * (1.0 + sim.skills.power("f_arm")) * sim.moves.fury())
	var strong: bool = sim.moves.ready(weapon)
	if int(weapon["ammo"]) > 0:
		_free_hand = not _free_hand and sim.skills.has("x_half") # every second shot costs nothing
		if not _free_hand:
			sim.strategy.take_ammo(int(weapon["ammo"]))
	if int(weapon.get("item", 0)) > 0:
		sim.gear.use(int(weapon["item"]))
	if weapon["look"] == "blast":
		sim.inventory.transact({"powder": int(weapon["powder"])}, {})
	weapon = _load_steel(weapon, sim.hero.position, _hero_target)
	if strong:
		sim.moves.strike(weapon, amount, _hero_target)
		return
	sim.moves.blows += 1
	if weapon["look"] == "blast":
		if _hero_target != null:
			sim.blasts.throw(sim.hero.position, _hero_target, float(weapon["splash"]), amount, float(weapon["push"]), {"type": "hero", "arm": weapon["kind"]}, "grenade")
		return
	var struck := strike_all(sim.hero.position, sim.hero.facing, weapon, amount, float(weapon["reach"]), _hero_target, float(weapon.get("cleave", cfg["hero"]["cleave"])), {"type": "hero"})
	beside(_hero_target, struck, amount, weapon)
	habits.struck(_hero_target if struck.has(_hero_target) else null, weapon)
	sim.emit_event({"type": "hero_impact", "look": weapon["look"], "hits": struck.size(), "aims": struck.map(func(e): return e.position) if weapon.has("shots") else [], "from": sim.hero.position, "to": _hero_target.position if _hero_target != null else sim.hero.position + sim.hero.facing * float(weapon["reach"])})

## Everything a blow or shot reaches. A slash and a spread take all in the arc, a shot one. `cleave`: what a swung
## weapon does to everybody but the one it was meant for. `by`: who strikes, as in a unit's focus.
## Steel rounds (the end of the scrap chain): whoever shoots at one with a shell towards them or a thick hide that stops
## this gun takes one from storage for it, and it goes through. Nobody has to choose them.
func _load_steel(weapon: Dictionary, from: Vector3, target) -> Dictionary:
	if target == null or not target.is_alive() or int(weapon.get("ammo", 0)) <= 0 or weapon.get("through", false) or sim.inventory.available("slugs") < 1 or not _stops(target, weapon, from):
		return weapon
	if not sim.inventory.transact({"slugs": 1}, {}):
		return weapon
	var out := weapon.duplicate()
	out["through"] = true
	return out

func _stops(e, weapon: Dictionary, from: Vector3) -> bool:
	if e == sim.warden.boss:
		return false
	if sim.fits.counts(e): # no steel is spent only because another gun would do better
		if sim.fits.through(e, weapon) > 1.0:
			return false
	elif sim.hides.through(e.kind, weapon) < 1.0:
		return true
	return float(_rule(e).get("front", 1.0)) < 1.0 and not weapon.get("cracks", false) and not (int(weapon.get("ammo", 0)) > 0 and sim.masters.gives("ammo_bench")) and float(weapon.get("push", 0.0)) < 2.0 and e.facing.dot(Vector3(from.x - e.position.x, 0, from.z - e.position.z).normalized()) > SHIELD

## Returns whom it struck.
func strike_all(from: Vector3, facing: Vector3, weapon: Dictionary, amount: int, reach: float, target, cleave: float = 1.0, by: Dictionary = {}) -> Array:
	var struck: Array = []
	if str(weapon["look"]) == "pierce":
		# Straight through everybody in the line, whoever stands behind.
		var line := Vector2(facing.x, facing.z)
		for e in _enemies:
			var to := Vector2(e.position.x - from.x, e.position.z - from.z)
			if e.is_alive() and to.dot(line) > 0.0 and to.length() - e.radius <= reach + 0.5 and absf(line.cross(to)) <= e.radius + 0.25:
				struck.append(e)
	elif str(weapon["look"]) == "shot":
		if target != null and target.is_alive() and _gap(target.position, from) - target.radius <= reach + 0.8:
			struck.append(target)
			for e in nearest_enemies(from, reach, int(weapon["shots"])) if weapon.has("shots") else []: # at several at once
				if e != target and struck.size() < int(weapon["shots"]):
					struck.append(e)
	else:
		var dir := Vector2(facing.x, facing.z)
		for e in _enemies:
			var to := Vector2(e.position.x - from.x, e.position.z - from.z)
			if e.is_alive() and to.length() - e.radius <= reach + 0.15 and (to.length() < 0.6 or absf(dir.angle_to(to)) <= deg_to_rad(float(weapon["arc"])) * 0.5 + 0.001):
				struck.append(e)
	# The Master of the Ammo bench: shots do not care for a shield.
	var cracks: bool = int(weapon.get("ammo", 0)) > 0 and sim.masters.gives("ammo_bench")
	cracks = cracks or weapon.get("cracks", false)
	var own: Dictionary = weapon.get("habit", {}) if str(by.get("type", "")) == "hero" else {} # sim_habits.gd
	for e in struck:
		var hit := amount
		if str(own.get("kind", "")) == "close":
			pass # its own way says how much is left further out
		elif str(weapon["look"]) == "spread": # weaker further out
			hit = maxi(1, int(float(amount) * clampf(1.25 - 0.6 * _gap(e.position, from) / reach, 0.45, 1.0)))
		elif e != target and (str(weapon["look"]) in ["slash", "smash", "thrust"] or (weapon["look"] == "pierce" and weapon.has("cleave"))):
			hit = maxi(1, roundi(float(amount) * float(weapon.get("cleave", cleave))))
		if not own.is_empty():
			hit = maxi(1, roundi(float(hit) * habits.part(e, target, weapon, _gap(e.position, from) - e.radius)))
		var goes: bool = cracks or weapon.get("through", false)
		if e == sim.warden.boss and str(by.get("type", "")) == "hero":
			hit = sim.warden.shot(str(weapon.get("kind", "")), hit)
			goes = goes or sim.warden.chipped(str(weapon.get("kind", "")))
		hit_enemy(e, hit, from, float(weapon["push"]) if str(by.get("type", "")) == "hero" else float(weapon.get("guard_push", weapon["push"])), goes, by, weapon)
		if own.has("stun") and e.is_alive():
			stun(e, float(own["stun"]))
	return struck

## The nearest ones within reach, the nearest first.
func nearest_enemies(from: Vector3, reach: float, many: int) -> Array:
	var out: Array = _enemies.filter(func(e): return e.is_alive() and _gap(e.position, from) - e.radius <= reach)
	out.sort_custom(func(a, b): return _gap(a.position, from) < _gap(b.position, from))
	return out.slice(0, many)

func is_boss(e) -> bool:
	return bool(_rule(e).get("boss", false))

## It stands there for so long and does nothing; what it was about to do is broken off. Half as long for a big one, a boss
## does not care.
func stun(e, seconds: float) -> void:
	if is_boss(e) or e == sim.warden.boss:
		return
	if e.radius >= 0.5:
		seconds *= 0.5
	if e.state == "windup":
		e.state = "chase"
		e.remaining = 0.0
		e.aims = []
	e.stagger = maxf(e.stagger, seconds)
	e.steady = maxf(e.steady, seconds)

## Every Guard who has somebody within reach shoots once more, at once.
func volley(times: float) -> void:
	if sim.skills.has("x_along"): # the towers are ready at once too
		for key in _towers:
			_towers[key] = 0.0
	for g in sim.guards.units:
		if g.away or g.hp <= 0 or g.state == "down":
			continue
		var gun := _gun_now(g)
		var target = _nearest_enemy(g.position, float(gun["reach"]), -INF if Crust.fires(gun["weapon"]) else INF)
		if target != null:
			_fire(g, gun, target, maxi(1, roundi(float(gun["damage"]) * times)))

## `through`: fire and shells do not care for a shield. `by`: whoever did it, so that it can go for them. `with`: the
## weapon in somebody's hand ({}: a tower, fire or a blast), `way` "fire" or "blasts": for thick hides (sim_hides.gd).
func hit_enemy(e, amount: int, from: Vector3, push: float, through := false, by: Dictionary = {}, with: Dictionary = {}, way: String = "") -> void:
	var before: int = e.hp
	var fits: bool = sim.fits.counts(e) # in a nest or camp: the right weapon (sim_fits.gd), else thick hides
	var fit: float = sim.fits.through(e, with, by) if fits else 1.0
	through = through or fit > 1.0
	var front := float(_rule(e).get("front", 1.0))
	if front < 1.0:
		front = lerpf(front, 1.0, sim.skills.power("e_crack"))
	# A shield stops what comes from the front, unless the blow is heavy enough to throw it aside.
	var stopped: bool = front < 1.0 and not through and push < 2.0 and e.is_alive() and e.facing.dot(Vector3(from.x - e.position.x, 0, from.z - e.position.z).normalized()) > SHIELD
	if stopped:
		amount = maxi(1, roundi(float(amount) * front))
		push *= 0.3
	if fit != 1.0:
		amount = maxi(1, roundi(float(amount) * fit))
	var hide: float = 1.0 if fits or with.get("through", false) else sim.hides.through(e.kind, with, way)
	if hide < 1.0:
		amount = maxi(1, roundi(float(amount) * hide))
		stopped = stopped or not with.is_empty()
	var breaks := false
	if e.crust > 0:
		if not e.is_alive():
			return
		amount = Crust.hit(e, amount, with)
		breaks = e.crust == 0
		stopped = true
		push *= 0.3
		if amount == 0: # it bounced off, but it was felt
			if not by.is_empty():
				_angered(e, by)
			sim.emit_event({"type": "infected_hit", "enemy": e.id, "damage": 0, "position": e.position, "killed": false, "stopped": true, "by": str(by.get("type", ""))})
			return
	elif e.open > 0.0:
		amount = roundi(float(amount) * Crust.SOFT)
	if e == sim.warden.boss:
		amount = roundi(float(amount) * sim.warden.weakness(by, with))
	if e == sim.warden.boss and sim.warden.whole():
		amount = sim.warden.through(amount, through or push >= 2.0)
		stopped = sim.warden.whole()
	if _daze(e):
		amount = roundi(float(amount) * DAZED)
	if str(by.get("type", "")) == "hero":
		amount = sim.spoils.finishes(e, amount)
	if not e.damage(amount):
		return
	e.active = e.is_alive()
	if not by.is_empty():
		_angered(e, by)
	if e.radius < 0.5 and e.state != "rush":
		e.shove(e.position - from, float(cfg["hero"]["push"]) * push, float(cfg["hero"]["stagger"]), push >= 2.0)
	if e.id >= sim.raids.ID_BASE and not e.band:
		sim.raids.struck()
	if breaks and e.is_alive():
		e.open = Crust.OPEN
		stun(e, Crust.OPEN)
		sim.emit_event({"type": "crust_broken", "enemy": e.id, "position": e.position, "by": str(by.get("type", ""))})
	sim.emit_event({"type": "infected_hit", "enemy": e.id, "damage": before - e.hp, "position": e.position, "killed": not e.is_alive(), "stopped": stopped, "fit": fit})
	_brood(e)
	if not e.is_alive() and str(by.get("type", "")) == "hero":
		sim.moves.killed(e)
		sim.spoils.killed(e)
	if not e.is_alive() and str(_rule(e).get("attack", "")) == "burst":
		fuses.append({"at": Vector3(e.position.x, 0, e.position.z), "left": FUSE, "blast": float(_rule(e)["blast"]), "damage": e.damage_out, "kind": e.kind, "band": e.band})
	if not e.is_alive() and not e.loot.is_empty():
		_loot_back(e)

func hurt_hero(amount: int, from: Vector3) -> void:
	var hero = sim.hero
	if hero.hp <= 0:
		return
	var id := int(sim.gear.worn["armour"])
	var taken := _soften(-1, maxi(1, int(round(float(amount) * (1.0 - sim.gear.block())))))
	if id > 0:
		sim.gear.use(id)
	if sim.skills.has("x_last") and hero.hp * 4 <= hero.max_hp:
		taken = ceili(taken * 0.5)
	hero.hp = maxi(0, hero.hp - taken)
	hero_calm = 0.0
	hero_rest = 0.0
	sim.emit_event({"type": "hero_hit", "damage": taken, "from": from})
	if hero.hp == 0 and not sim.spoils.second_wind():
		# Knocked out: he lies there for a moment, then wakes at HQ with the bag still full. What was worn has suffered.
		for slot in sim.gear.worn:
			var worn := int(sim.gear.worn[slot])
			if worn > 0:
				sim.gear.use(worn, maxi(1, int(float(sim.gear.most_wear(worn)) * float(cfg["hero"]["wake_wear"]))))
		hero.fall()
		hero_heal = 0.0
		hero_down = float(cfg["hero"]["down_seconds"])
		_hero_target = null
		sim.emit_event({"type": "hero_fell", "from": from})

## On the ground: no walking, no striking, nobody goes for him. Then he stands up at HQ.
func _lie(delta: float) -> void:
	hero_rest = 0.0
	if hero_down > 0.0:
		hero_down -= delta
		if hero_down > 0.0001:
			return
		hero_down = 0.0
		hero_rise = GET_UP
		hero_calm = 0.0
		sim.hero.hp = int(cfg["hero"]["wake_hp"])
		sim.hero.reset()
		sim.hero.down = true
		sim.emit_event({"type": "hero_retreat"})
		return
	hero_rise -= delta
	if hero_rise <= 0.0001:
		hero_rise = 0.0
		sim.hero.down = false

# --- ways for attackers ---------------------------------------------------------------------------------
## Ground nobody can stand on (trees at the start, HQ, the edge of the valley).
func blocked(p: Vector3) -> bool:
	_refresh_grid()
	return not Valley.inside(p, 1.0) or _grid.is_point_solid(sim.settlement.nav_id(p))

## Attackers walk round things when that is short and break through when it is not.
## The map the infected walk by. A building that came or went is put into it or taken out of it; the whole map is made only
## once (it was made anew after every change of the town, a plan or a site too: 5 to 12 ms in a big one).
var _standing := {} # anchor -> rect of what is in the map
var _ground: Array = [] # the fixed things it was made with
func _refresh_grid() -> void:
	if _grid != null and _grid_key == sim.settlement.revision:
		return
	_grid_key = sim.settlement.revision
	if _grid == null or _ground != sim.settlement.obstacles:
		_new_grid()
	var now := {}
	_solids = [{"rect": HQ_RECT, "type": "hq", "anchor": Vector2i.ZERO}]
	for b in sim.settlement.buildings:
		_solids.append({"rect": b["rect"], "type": "building", "anchor": b["anchor"], "kind": b["kind"]})
		now[b["anchor"]] = b["rect"]
	var gone := _standing.keys().filter(func(anchor): return now.get(anchor) != _standing[anchor])
	for anchor in gone:
		_mark(_grid, _standing[anchor], 1.0)
	for anchor in now:
		if _standing.get(anchor) != now[anchor] or gone.any(func(at): return _standing[at].intersects(now[anchor])):
			_mark(_grid, now[anchor], THROUGH)
	_standing = now
	_solid_at = {}
	for i in _solids.size():
		var rect: Rect2 = _solids[i]["rect"]
		for x in range(floori(rect.position.x * 0.5), floori(rect.end.x * 0.5) + 1):
			for y in range(floori(rect.position.y * 0.5), floori(rect.end.y * 0.5) + 1):
				var c := Vector2i(x, y)
				if not _solid_at.has(c):
					_solid_at[c] = []
				_solid_at[c].append([rect, i])

func _new_grid() -> void:
	_ground = sim.settlement.obstacles.duplicate()
	_standing = {}
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(Valley.NAV_LOW, Valley.NAV_SIZE)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	for edge in [Rect2i(Valley.NAV_LOW, Vector2i(Valley.NAV_SIZE.x, 1)), Rect2i(Valley.NAV_LOW, Vector2i(1, Valley.NAV_SIZE.y)), Rect2i(Valley.NAV_LOW.x, Valley.NAV_HIGH.y, Valley.NAV_SIZE.x, 1), Rect2i(Valley.NAV_HIGH.x, Valley.NAV_LOW.y, 1, Valley.NAV_SIZE.y)]:
		grid.fill_solid_region(edge, true)
	for rect in _ground:
		if rect != HQ_RECT:
			_mark(grid, rect.grow(0.25), -1.0)
	_mark(grid, HQ_RECT, THROUGH)
	_grid = grid

func _mark(grid: AStarGrid2D, rect: Rect2, weight: float) -> void:
	for x in range(floori(rect.position.x + 23.5), ceili(rect.end.x + 23.5) + 1):
		for y in range(floori(rect.position.y + 23.5), ceili(rect.end.y + 23.5) + 1):
			var c := Vector2i(x, y)
			if grid.region.has_point(c) and rect.has_point(Vector2(x - 23.5, y - 23.5)):
				if weight < 0.0:
					grid.set_point_solid(c, true)
				elif not grid.is_point_solid(c):
					grid.set_point_weight_scale(c, weight)

func _way(from: Vector3, to: Vector3) -> Array[Vector3]:
	_refresh_grid()
	var out: Array[Vector3] = []
	var a: Vector2i = sim.settlement.nav_id(from)
	var b: Vector2i = sim.settlement.nav_id(to)
	if _grid.is_point_solid(a) or _grid.is_point_solid(b):
		out.append(Vector3(to.x, 0, to.z))
		return out
	var ids := _grid.get_id_path(a, b, true)
	for i in range(1, ids.size()):
		out.append(sim.settlement.nav_point(ids[i]))
	if ids.is_empty() or ids[-1] == b:
		out.append(Vector3(to.x, 0, to.z))
	return out

static func _edge(p: Vector3, rect: Rect2) -> float:
	var q := Vector2(p.x, p.z)
	return q.distance_to(q.clamp(rect.position, rect.end))

## The building (or HQ) that stands right in front, {} when the next metre is free.
func _in_the_way(u, toward: Vector3) -> Dictionary:
	var ahead := Vector3(toward.x - u.position.x, 0, toward.z - u.position.z).limit_length(0.8)
	var q := Vector2(u.position.x + ahead.x, u.position.z + ahead.z)
	for row in _solid_at.get(Vector2i(floori(q.x * 0.5), floori(q.y * 0.5)), NONE):
		if row[0].has_point(q):
			return _solids[row[1]]
	return {}

func _straight(a: Vector3, b: Vector3) -> bool:
	var from := Vector2(a.x, a.z)
	var to := Vector2(b.x, b.z)
	var square := Vector2i(1 << 20, 0)
	var rows: Array = NONE
	for i in range(1, 8):
		var at := from.lerp(to, float(i) / 8.0)
		var c := Vector2i(floori(at.x * 0.5), floori(at.y * 0.5))
		if c != square:
			square = c
			rows = _solid_at.get(c, NONE)
		for row in rows:
			var r: Rect2 = row[0]
			if r.has_point(at) and not (r.has_point(from) or r.has_point(to)): # one of them stands in it: that hides nobody
				return false
	return true

# --- enemies ------------------------------------------------------------------------------------------
## Bodies keep a little apart, so a group looks like a group.
func _crowd() -> void:
	var n := _enemies.size()
	if n < 2:
		return
	var town = sim.settlement
	var xs := PackedFloat32Array()
	var zs := PackedFloat32Array()
	var wide := PackedFloat32Array()
	for u in _enemies:
		xs.append(u.position.x)
		zs.append(u.position.z)
		wide.append(u.radius)
	for i in range(_tick % 2, n, 2):
		var x := xs[i]
		var z := zs[i]
		var own := wide[i] + 0.12
		for j in n:
			var dx := x - xs[j]
			var room := own + wide[j]
			if dx >= room or dx <= -room:
				continue
			var dz := z - zs[j]
			var d2 := dx * dx + dz * dz
			if d2 < room * room and d2 > 0.0001 and j != i:
				var a = _enemies[i]
				var d := sqrt(d2)
				var next := Vector3(a.position.x + dx / d * (room - d) * 0.35, a.position.y, a.position.z + dz / d * (room - d) * 0.35)
				# The crowd never squeezes one into a wall that still stands.
				if not town.occupied.has(town.cell_at(next)) or town.occupied.has(town.cell_at(a.position)):
					a.position = next
					x = next.x
					z = next.z
					xs[i] = x
					zs[i] = z

func _step_enemy(u, delta: float) -> void:
	var stood: Vector3 = u.position
	var acts: bool = u.tick(delta)
	# A hit never pushes one into a wall or a building.
	if u.position != stood and sim.settlement.occupied.has(sim.settlement.cell_at(u.position)) and not sim.settlement.occupied.has(sim.settlement.cell_at(stood)):
		u.position = stood
		u.push = Vector3.ZERO
	if not acts:
		return
	if u.state == "rush":
		_rush(u, delta)
		return
	if u.busy():
		u.remaining -= delta
		if u.lunge > 0.0 and u.state == "windup" and u.remaining < LUNGES - 0.0001:
			_lunge(u, delta)
		if u.remaining > 0.0001:
			return
		if u.state == "windup":
			_blow(u)
			if u.state != "windup": # it burst, or it runs now
				return
			u.state = "recover"
			u.remaining = float(_now(u)["recover"])
			return
		u.state = "chase"
	var nest_unit: bool = u.id < sim.raids.ID_BASE
	if u.think <= 0.0:
		_still_worth_it(u)
		u.think = THINKS + 0.02 * float(u.id % 7)
		u.focus = _choose(u, nest_unit)
	var point := _focus_point(u)
	if not point.is_finite():
		u.focus = {}
		if nest_unit:
			u.state = "chase"
			u.step_to(u.home, delta)
		return
	u.state = "chase"
	var type: String = u.focus["type"]
	if type == "exit":
		if _gap(u.position, point) <= 1.5:
			_got_away(u)
			return
	elif type in ["building", "hq"]:
		var move := _on_walls(u)
		if _edge(u.position, u.focus["rect"]) <= (_reach(u, move) if str(move.get("attack", "")) in FROM_FAR else 0.45 + u.radius):
			_wind_up(u, point, move)
			return
	else:
		var gap := _gap(u.position, point)
		var move := _next_move(u, gap)
		var attack: String = move.get("attack", "")
		var calls: bool = attack == "howl" and _company(u)
		if gap <= (HOWL_FROM if calls else _reach(u, move) + 0.1 + float(move.get("lunge", 0.0)) * 0.85) and (calls or attack in FROM_FAR or _straight(u.position, point)):
			u.closest = gap
			u.vain = 0.0
			if type != "hero":
				_wind_up(u, point, move)
			elif _on_hero < MOST_ON_HERO or bool(move.get("boss", false)):
				_on_hero += 1
				_wind_up(u, point, move)
			else: # its turn comes
				u.face(point - u.position)
			return
	# Walk: straight when the way is free, else along the grid; whatever is in the way gets broken.
	var before := _off_place(u) if nest_unit else 0.0
	if type in ["hero", "guard", "person"] and _straight(u.position, point):
		u.route.clear()
		u.step_to(point, delta, pace(u))
	else:
		if (u.route.is_empty() or u.walk_timer <= 0.0 or not u.walk_goal.is_finite() or _gap(u.walk_goal, point) > 1.5) and _may_search(u.id):
			u.route = _way(u.position, point)
			u.walk_goal = point
			# What stands still is found once; a push may have put it off its way.
			u.walk_timer = 2.0 + 0.1 * float(u.id % 5) + (4.0 if type in ["building", "hq", "exit"] else 0.0)
		if not u.route.is_empty():
			var wall := _in_the_way(u, u.route[0])
			if not wall.is_empty():
				if u.anger <= 0.0 and type in ["hero", "guard", "person"]: # behind a wall and harmless: the town is worth more
					_lets_be(u)
					return
				u.focus = wall.duplicate()
				u.think = 1.6
				_wind_up(u, Vector3(wall["rect"].get_center().x, 0, wall["rect"].get_center().y), _on_walls(u))
				return
		u.walk(delta, pace(u))
	if nest_unit:
		# It stays at its place, but goes after whoever hits it from outside, and walks back by itself.
		var leash: float = u.bounds.size.x * 0.5
		var most: float = leash + ANGRY_OUT if u.anger > 0.0 and u != sim.warden.boss else maxf(leash, before)
		if _off_place(u) > most:
			var c: Vector2 = u.bounds.get_center()
			var off := (Vector2(u.position.x, u.position.z) - c).normalized() * most
			u.position = Vector3(c.x + off.x, 0, c.y + off.y)

func _off_place(u) -> float:
	return Vector2(u.position.x, u.position.z).distance_to(u.bounds.get_center())

func _rule(u) -> Dictionary:
	return cfg["enemies"][u.kind]

## Blows that come from far, over whatever stands between.
const FROM_FAR := ["lob", "charge"]
## Kind -> [everything it can do, what it does to a building]: a row of data/combat.json, a boss's "turns" laid over it.
var _moves := {}

func _moves_of(kind: String) -> Array:
	if not _moves.has(kind):
		var own: Dictionary = cfg["enemies"][kind]
		var all: Array = [own]
		for row in own.get("turns", []):
			var one := own.duplicate()
			for key in ["lunge", "lead", "stays", "shots", "near", "hole"]:
				one.erase(key)
			one.merge(row, true)
			all.append(one)
		var walls := own
		if str(own.get("attack", "")) in ["leap", "hook"]: # they only do that to somebody
			walls = own.duplicate()
			walls["attack"] = ""
		_moves[kind] = [all, walls]
	return _moves[kind]

## What it does next to somebody `gap` metres away: its own blow and its turns one after the other, leaving out what does
## not reach that far and what is only for those who stand near.
func _next_move(u, gap: float) -> Dictionary:
	if u.moves.is_empty():
		u.moves = _moves_of(u.kind)
	var all: Array = u.moves[0]
	if all.size() == 1:
		return all[0]
	for i in all.size():
		var one: Dictionary = all[(u.turn + i) % all.size()]
		if gap <= minf(float(one.get("near", INF)), float(one["reach"]) + float(one.get("lunge", 0.0)) * 0.85 + 0.1):
			return one
	return all[0]

func _on_walls(u) -> Dictionary:
	if u.moves.is_empty():
		u.moves = _moves_of(u.kind)
	return u.moves[1]

## What it does at this moment.
func _now(u) -> Dictionary:
	return u.move if not u.move.is_empty() else _rule(u)

func _reach(u, move: Dictionary) -> float:
	return u.reach if is_same(move, _rule(u)) else float(move["reach"])

func _wind_up(u, point: Vector3, move: Dictionary) -> void:
	u.move = move
	u.turn += 1
	u.route.clear()
	u.state = "windup"
	u.remaining = float(move["windup"]) * (FURY_WIND if furious(u) else 1.0)
	u.aims = []
	var attack := str(move.get("attack", ""))
	var type := str(u.focus.get("type", ""))
	u.lunge = float(move.get("lunge", 0.0)) if type in ["hero", "guard", "person"] and not (attack == "howl" and _company(u)) else 0.0
	if type == "hero" and move.has("lead"):
		# Where he will be if he just walks on.
		var ahead: Vector3 = point + Vector3(sim.hero.velocity.x, 0, sim.hero.velocity.z) * u.remaining * float(move["lead"])
		if Valley.inside(ahead, 1.0) and (attack in FROM_FAR or _straight(point, ahead) and not sim.settlement.occupied.has(sim.settlement.cell_at(ahead))):
			point = ahead
	u.face(point - u.position)
	match attack:
		"slam", "burst", "quake":
			u.aims = [Vector3(u.position.x, 0, u.position.z)]
		"leap":
			var way := Vector3(point.x - u.position.x, 0, point.z - u.position.z).limit_length(_reach(u, move) + 1.5)
			u.aims = [Vector3(u.position.x + way.x, 0, u.position.z + way.z)]
		"hook":
			# A straight line; whoever stands on it when the hook flies is caught.
			for i in roundi(HOOK_WAY):
				var at: Vector3 = u.position + u.facing * (1.0 + float(i))
				u.aims.append(Vector3(at.x, 0, at.z))
		"charge":
			# The whole way it will run, straight past whoever it goes for.
			for i in range(1, 6):
				var at: Vector3 = u.position + u.facing * CHARGE_WAY * float(i) / 5.0
				if Valley.inside(at, 1.5):
					u.aims.append(Vector3(at.x, 0, at.z))
			if u.aims.is_empty():
				u.aims = [Vector3(u.position.x, 0, u.position.z)]
		"lob":
			u.aims = [Vector3(point.x, 0, point.z)]
			var side: Vector3 = Vector3(u.facing.z, 0, -u.facing.x) * float(move["blast"]) * 1.5
			if int(move.get("shots", 1)) > 1:
				u.aims += [u.aims[0] + side, u.aims[0] - side]

## The end of a blow: a jump at whoever steps back too late. Never through a wall.
func _lunge(u, delta: float) -> void:
	var point := _focus_point(u)
	if not point.is_finite():
		return
	var way := Vector3(point.x - u.position.x, 0, point.z - u.position.z)
	var far := way.length()
	var go := minf(minf(u.lunge, float(_now(u)["lunge"]) * delta / LUNGES), far - 0.8)
	if go < 0.01:
		return
	u.lunge -= go
	var next: Vector3 = u.position + way / far * go
	if sim.settlement.occupied.has(sim.settlement.cell_at(next)) or not _straight(u.position, point):
		return
	u.position = next
	u.face(way)

# --- whom it goes for ---------------------------------------------------------------------------------
## The town is what attackers come for. On the way they take whoever is near and can be reached. Whoever hits one draws
## it: nobody strikes an enemy freely while it gnaws at a house. Whom it cannot get at it soon lets be.

## Somebody hit it. A tower only draws those who have nobody to fight.
func _angered(e, by: Dictionary) -> void:
	if not e.is_alive():
		return
	var tower: bool = str(by["type"]) == "building"
	if tower and e.anger > 0.0 and str(e.foe.get("type", "")) != "building":
		return
	e.foe = by if not by.has("arm") else {"type": by["type"]}
	e.anger = ANGRY
	if _same(e.gave_up, by):
		e.gave_up = {}
	if not tower:
		e.vain = 0.0
		if not str(e.focus.get("type", "")) in ["hero", "guard"]:
			e.think = 0.0

static func _same(a: Dictionary, b: Dictionary) -> bool:
	return not a.is_empty() and a.get("type") == b.get("type") and a.get("id", -1) == b.get("id", -1)

func _gives_up_on(u, type: String, id := -1) -> bool:
	return u.bored > 0.0 and u.gave_up.get("type", "") == type and u.gave_up.get("id", -1) == id

## Does it still come nearer to the one it follows? If not for a while, it turns to something else, unless it is angry.
func _still_worth_it(u) -> void:
	if not str(u.focus.get("type", "")) in ["hero", "guard", "person"]:
		u.closest = INF
		u.vain = 0.0
		return
	var point := _focus_point(u)
	if not point.is_finite():
		return
	var gap := _gap(u.position, point)
	# The Warden never tires of whoever is in the pass: it drops them only when they leave.
	if u.anger > 0.0 or gap < u.closest - 0.3 or u == sim.warden.boss:
		u.closest = gap
		u.vain = 0.0
		return
	u.vain += THINKS
	if u.vain >= VAIN:
		_lets_be(u)

func _lets_be(u) -> void:
	u.gave_up = {"type": u.focus["type"], "id": u.focus.get("id", -1)}
	u.bored = BORED
	u.closest = INF
	u.vain = 0.0
	u.think = 0.0
	u.focus = {}
	u.route.clear()

## The one it is angry at, {} when they are gone. (A tower: sim_combat asks for it only when nobody is near.)
func _wants(u, people: bool) -> Dictionary:
	if u.anger <= 0.0 or (str(u.foe["type"]) == "building") == people:
		return {}
	match str(u.foe["type"]):
		"hero":
			return u.foe if sim.hero.hp > 0 else {}
		"guard":
			var g = sim.guards.by_id(int(u.foe["id"]))
			return u.foe if g != null and g.hp > 0 and g.state != "down" and not g.away else {}
	return u.foe if sim.settlement.building_at_anchor(u.foe["anchor"]) >= 0 else {}

## Whoever hit it, then hero, guards and people in sight, a tank before all others; else the town.
func _choose(u, nest_unit: bool) -> Dictionary:
	var foe := _wants(u, true)
	if u.band and u.left <= 0.0 and (foe.is_empty() or not u.loot.is_empty()):
		return _exit(u)
	if str(_rule(u).get("attack", "")) == "grab" and not nest_unit:
		var store := _exit(u) if not u.loot.is_empty() else _store_goal(u)
		if not store.is_empty():
			return store
	var sight := float(sim.nests.data["leash"]) if nest_unit else maxf(float(cfg["raids"]["sight"]), u.reach + 1.0)
	var warden: bool = u == sim.warden.boss
	if warden:
		if not sim.warden.home()["engaged"]:
			return {} # everybody has left: home
		sight = INF
	var best := {}
	var best_d := sight
	if not foe.is_empty():
		best = foe.duplicate()
		best_d = minf(sight, _gap(sim.hero.position if str(foe["type"]) == "hero" else sim.guards.by_id(int(foe["id"])).position, u.position) - ANGER_PULLS)
	if sim.hero.hp > 0 and not _gives_up_on(u, "hero") and not (warden and not sim.warden.minds(sim.hero.position, true)):
		var d := _gap(sim.hero.position, u.position)
		if d < best_d:
			best = {"type": "hero"}
			best_d = d
	for g in sim.guards.units:
		if g.hp <= 0 or g.state == "down" or g.away or _gives_up_on(u, "guard", g.id) or (warden and not sim.warden.minds(g.position, false)):
			continue
		var d := _gap(g.position, u.position) - (3.0 if bool(sim.guards.rule(g.kind).get("draws", false)) else 0.0)
		if d < best_d:
			best = {"type": "guard", "id": g.id}
			best_d = d
	if nest_unit:
		return best
	for w in _people_out():
		var d := _gap(w.position, u.position)
		if d < best_d and w.health_status == "healthy" and not w.sheltered and not w.away and not _gives_up_on(u, "person", w.recruit_id):
			best = {"type": "person", "id": w.recruit_id}
			best_d = d
	if not best.is_empty():
		return best
	var tower := _wants(u, false)
	return tower.duplicate() if not tower.is_empty() else _town_goal(u)

## People who are neither safe behind a door nor hurt nor gone: looked up at most four times a second for all enemies.
var _out_now: Array = []
var _out_at := -99
var _one_look := false
func _people_out() -> Array:
	if _one_look and _tick >= _out_at and _tick - _out_at < 3:
		return _out_now
	_out_at = _tick
	_out_now = []
	for w in sim.workers:
		if not w.sheltered and not w.away and w.health_status == "healthy":
			_out_now.append(w)
	return _out_now

## The nearest thing worth breaking, looked for again when it has come some metres or the town has changed.
func _town_goal(u) -> Dictionary:
	var key := Vector3i(floori(u.position.x * 0.5), floori(u.position.z * 0.5), sim.settlement.revision)
	if u.goal.is_empty() or u.goal_key != key:
		u.goal = _nearest_goal(u.position)
		u.goal_key = key
	return u.goal.duplicate()

func _nearest_goal(p: Vector3) -> Dictionary:
	_refresh_grid()
	var best := {}
	var best_d := INF
	for s in _solids:
		if NO_GOAL.has(str(s.get("kind", ""))):
			continue
		var d := _edge(p, s["rect"])
		if d < best_d:
			best = s
			best_d = d
	return best.duplicate()

func _store_goal(u) -> Dictionary:
	var key := Vector3i(floori(u.position.x * 0.5), floori(u.position.z * 0.5), sim.settlement.revision)
	if u.goal.is_empty() or u.goal_key != key or _worth_taking(_store_of(u.goal)) == "":
		u.goal = _nearest_store(u.position)
		u.goal_key = key
	return u.goal.duplicate()

## Looters: the nearest store that has something to take ({} when there is none).
func _nearest_store(p: Vector3) -> Dictionary:
	_refresh_grid()
	var best := {}
	var best_d := INF
	for s in _solids:
		var id := _store_of(s)
		if id == "" or _worth_taking(id) == "":
			continue
		var d := _edge(p, s["rect"])
		if d < best_d:
			best = s
			best_d = d
	return best.duplicate()

func _store_of(solid: Dictionary) -> String:
	if str(solid["type"]) == "hq":
		return sim.inventory.HQ_ID
	return sim.settlement.holder_id(solid["kind"], solid["anchor"]) if Settlement.HOLDER_KINDS.has(str(solid.get("kind", ""))) else ""

## The dearest good in a store that is neither reserve nor promised to a building site.
func _worth_taking(id: String) -> String:
	var best := ""
	var value := 0
	var stock: Dictionary = sim.inventory.holder_stock(id)
	for good in stock:
		if int(stock[good]) > 0 and sim.inventory.available(good) > 0 and sim.neighbors.base(good) > value:
			best = good
			value = sim.neighbors.base(good)
	return best

## The way they came.
func _exit(u) -> Dictionary:
	return {"type": "exit", "at": u.home}

func _grab(u, id: String) -> bool:
	var room := int(_rule(u).get("grabs", 0))
	while room > 0:
		var good := _worth_taking(id)
		var n: int = sim.inventory.take_from_holder(id, good, room) if good != "" else 0
		if n <= 0:
			break
		u.loot[good] = int(u.loot.get(good, 0)) + n
		room -= n
	if u.loot.is_empty():
		return false
	_count_lost(u.loot)
	u.think = 0.0
	sim.emit_event({"type": "looted", "unit": u.id, "goods": u.loot.duplicate(), "position": u.position})
	return true

## A looter falls: what it carried comes back.
func _loot_back(u) -> void:
	for good in u.loot:
		sim.nests.lost[good] = maxi(0, int(sim.nests.lost.get(good, 0)) - int(u.loot[good]))
	sim.nests.give(u.loot)
	sim.emit_event({"type": "loot_back", "goods": u.loot.duplicate(), "position": u.position})
	u.loot = {}

func _got_away(u) -> void:
	if not u.loot.is_empty():
		sim.emit_event({"type": "loot_gone", "goods": u.loot.duplicate(), "position": u.position})
	u.loot = {}
	u.active = false
	sim.raids.units.erase(u)

func _focus_point(u) -> Vector3:
	if u.focus.is_empty():
		return Vector3.INF
	match str(u.focus["type"]):
		"exit":
			return u.focus["at"]
		"hero":
			return sim.hero.position if sim.hero.hp > 0 else Vector3.INF
		"guard":
			var g = sim.guards.by_id(int(u.focus["id"]))
			return g.position if g != null and g.hp > 0 and not g.away else Vector3.INF
		"person":
			var w = sim.workers[int(u.focus["id"])]
			return w.position if w.health_status == "healthy" and not w.sheltered else Vector3.INF
		"building":
			if sim.settlement.building_at_anchor(u.focus["anchor"]) < 0:
				u.think = 0.0
				return Vector3.INF
	var rect: Rect2 = u.focus["rect"]
	var q := Vector2(u.position.x, u.position.z).clamp(rect.position, rect.end)
	return Vector3(q.x, 0, q.y)

func _blow(u) -> void:
	var move := _now(u)
	var attack := str(move.get("attack", ""))
	if attack in ["lob", "slam", "quake"]:
		_burst(u, attack)
		return
	if attack == "leap":
		u.state = "rush"
		u.flight = clampf(_gap(u.position, u.aims[0]) / LEAP_SPEED, 0.2, 0.6)
		u.remaining = u.flight
		return
	if attack == "hook":
		_hook(u)
		return
	if attack == "burst":
		u.damage(99999)
		_go_off(u.position, float(_rule(u)["blast"]), u.damage_out, u.kind, u.band)
		sim.emit_event({"type": "infected_hit", "enemy": u.id, "damage": 0, "position": u.position, "killed": true, "stopped": false})
		return
	if attack == "charge":
		u.state = "rush"
		u.ran_over = []
		return
	if attack == "howl" and _company(u):
		for e in _enemies:
			if e != u and e.is_alive() and _gap(e.position, u.position) <= float(_rule(u)["blast"]):
				e.fury = FURY
		sim.emit_event({"type": "burst", "look": "howl", "at": u.position, "radius": float(_rule(u)["blast"]), "from": u.position, "kind": u.kind})
		return
	if attack == "grab" and not u.focus.is_empty() and u.loot.is_empty():
		var id := _store_of(u.focus) if str(u.focus["type"]) in ["building", "hq"] else ""
		if id != "" and _focus_point(u).is_finite() and _grab(u, id):
			return
	var point := _focus_point(u)
	if not point.is_finite():
		return
	match str(u.focus["type"]):
		"hero", "guard", "person":
			# Whoever stepped back in time is not hit: this is what makes walking a skill.
			if _gap(u.position, point) > u.reach + 0.3:
				return
			match str(u.focus["type"]):
				"hero":
					hurt_hero(u.damage_out, u.position)
					sim.spoils.struck_by(u, u.damage_out)
				"guard":
					hurt_guard(sim.guards.by_id(int(u.focus["id"])), u.damage_out)
				_:
					hurt_person(sim.workers[int(u.focus["id"])], u.damage_out, u.position)
		"hq":
			hurt_hq(_breaks(u))
		_:
			_strikes_building(u)

## What a blow does to a building: a band only scratches.
func _breaks(u) -> float:
	return float(u.damage_out) * (float(cfg["raids"]["bands"]["breaks"]) if u.band else 1.0)

## Something comes down: hero, Guards and people who still stand there are hit. `hole`: safe in the middle of it.
func _hit_all(at: Vector3, blast: float, amount: int, people: bool, hole: float = 0.0) -> void:
	var d: float = _gap(sim.hero.position, at)
	if sim.hero.hp > 0 and d <= blast and d >= hole:
		hurt_hero(amount, at)
	for g in sim.guards.units.duplicate():
		d = _gap(g.position, at)
		if d <= blast and d >= hole and g.hp > 0 and g.state != "down" and not g.away:
			hurt_guard(g, amount)
	if not people:
		return
	for w in sim.workers:
		d = _gap(w.position, at)
		if d <= blast and d >= hole and w.health_status == "healthy" and not w.away and not w.sheltered:
			hurt_person(w, amount, at)

## A spit or a stomp comes down where it was aimed: everybody still standing there is hit.
func _burst(u, attack: String) -> void:
	var move := _now(u)
	var blast := float(move["blast"])
	var aims: Array = u.aims
	u.aims = []
	for at in aims:
		sim.emit_event({"type": "burst", "look": attack, "at": at, "radius": blast, "from": u.position, "kind": u.kind})
		_hit_all(at, blast, u.damage_out, sim.raids.about(), float(move.get("hole", 0.0)))
		if move.has("stays"):
			pools.append({"at": at, "left": float(move["stays"]), "blast": blast, "damage": int(move["burn"]), "beat": BURNS})
			if pools.size() > MOST_POOLS:
				pools.pop_front()
	if attack == "slam":
		_refresh_grid()
		for s in _solids.duplicate():
			if _edge(u.position, s["rect"]) <= blast * 0.7:
				if str(s["type"]) == "hq":
					hurt_hq(float(u.damage_out))
				else:
					hurt_building(s["anchor"], float(u.damage_out) * 1.5)
				if not sim.raids.here() and u.id >= sim.raids.ID_BASE:
					return # HQ fell: they are gone
	elif not u.focus.is_empty() and str(u.focus["type"]) in ["hq", "building"] and _focus_point(u).is_finite():
		if str(u.focus["type"]) == "hq":
			hurt_hq(_breaks(u))
		else:
			_strikes_building(u)

## Thick walls 3: who strikes a wall, a gate or a tower hurts himself.
func _strikes_building(u) -> void:
	var anchor: Vector2i = u.focus["anchor"]
	var index: int = sim.settlement.building_at_anchor(anchor)
	var wall: bool = index >= 0 and sim.settlement.is_defence(sim.settlement.buildings[index]["kind"])
	hurt_building(anchor, _breaks(u))
	if wall and u.is_alive() and sim.skills.has("x_thorns"):
		hit_enemy(u, maxi(1, roundi(float(u.max_hp) * sim.skills.power("x_thorns"))), u.position, 0.0, true)

## Driven on by a howl, or a boss that is badly hurt: faster on foot, less warning.
func furious(u) -> bool:
	return u.fury > 0.0 or (bool(_rule(u).get("boss", false)) and float(u.hp) <= float(u.max_hp) * RAGE)

func pace(u) -> float:
	return FURY_WALK if furious(u) else 1.0

const HOWL_FROM := 6.0
## A Howler only howls while there is somebody to drive on; alone it fights like the others.
func _company(u) -> bool:
	return _enemies.any(func(e): return e != u and e.is_alive() and str(_rule(e).get("attack", "")) != "howl" and _gap(e.position, u.position) <= float(_rule(u)["blast"]) + 4.0)

func _daze(u) -> bool:
	return u.state == "recover" and str(_now(u).get("attack", "")) == "charge"

## The hook flies: the first one on the line is dragged to the Dragger's feet, into its friends.
func _hook(u) -> void:
	var blast := float(_now(u)["blast"])
	var aims: Array = u.aims
	u.aims = []
	var feet: Vector3 = u.position + u.facing * (u.radius + 0.9)
	for at in aims:
		if not _straight(u.position, at):
			break
		if sim.hero.hp > 0 and _gap(sim.hero.position, at) <= blast:
			_hooked(u, sim.hero.position)
			hurt_hero(u.damage_out, u.position)
			if sim.hero.hp > 0:
				sim.hero.dragged = feet
			return
		for g in sim.guards.units:
			if g.hp > 0 and g.state != "down" and not g.away and _gap(g.position, at) <= blast:
				_hooked(u, g.position)
				hurt_guard(g, u.damage_out)
				if g.hp > 0:
					g.dragged = feet
				return
	_hooked(u, aims[-1])

func _hooked(u, to: Vector3) -> void:
	sim.emit_event({"type": "burst", "look": "hook", "at": Vector3(to.x, 0, to.z), "radius": 0.6, "from": u.position, "kind": u.kind, "unit": u.id})

## Through the air to the place it has shown.
func _fly(u, delta: float) -> void:
	var at: Vector3 = u.aims[0]
	u.position = u.position.lerp(at, clampf(delta / maxf(u.remaining, delta), 0.0, 1.0))
	u.remaining -= delta
	if u.remaining > 0.0001:
		return
	var move := _now(u)
	u.aims = []
	u.state = "recover"
	u.remaining = float(move["recover"])
	sim.emit_event({"type": "burst", "look": "leap", "at": at, "radius": float(move["blast"]), "from": at, "kind": u.kind})
	_hit_all(at, float(move["blast"]), u.damage_out, sim.raids.about())

func _step_pools(delta: float) -> void:
	for p in pools.duplicate():
		p["left"] -= delta
		p["beat"] -= delta
		if p["beat"] <= 0.0001:
			p["beat"] += BURNS
			_hit_all(p["at"], p["blast"], p["damage"], false)
		if p["left"] <= 0.0001:
			pools.erase(p)

## Straight ahead, over everybody and through whatever breaks; what holds stops it.
func _rush(u, delta: float) -> void:
	if str(_now(u).get("attack", "")) == "leap":
		_fly(u, delta)
		return
	var goal: Vector3 = u.aims[-1] if not u.aims.is_empty() else u.position
	var wide := float(_now(u)["blast"])
	var from: Vector3 = u.position
	var ahead := Vector3(goal.x - from.x, 0, goal.z - from.z).limit_length(CHARGE_SPEED * delta)
	u.position = from + ahead
	var stop: bool = _gap(u.position, goal) < 0.05 or not Valley.inside(u.position, 1.0)
	for s in _solids.duplicate():
		if _edge(u.position, s["rect"]) > 0.4:
			continue
		if u.ran_over.has(s["anchor"]):
			continue
		u.ran_over.append(s["anchor"])
		sim.emit_event({"type": "burst", "look": "slam", "at": u.position, "radius": wide, "from": from, "kind": u.kind})
		var gate: bool = str(s["type"]) != "hq"
		if gate:
			hurt_building(s["anchor"], float(u.damage_out) * RAM)
		else:
			hurt_hq(float(u.damage_out) * 1.5)
			if not sim.raids.here() and u.id >= sim.raids.ID_BASE:
				return
		if not gate or sim.settlement.building_at_anchor(s["anchor"]) >= 0:
			u.position = from # it stood: the Rammer is stopped dead
			stop = true
			break
	_refresh_grid()
	if sim.hero.hp > 0 and not u.ran_over.has("hero") and _gap(sim.hero.position, u.position) <= wide:
		u.ran_over.append("hero")
		hurt_hero(u.damage_out, u.position)
	for g in sim.guards.units.duplicate():
		if g.hp > 0 and g.state != "down" and not g.away and not u.ran_over.has(g) and _gap(g.position, u.position) <= wide:
			u.ran_over.append(g)
			hurt_guard(g, u.damage_out)
	for w in sim.workers:
		if w.health_status == "healthy" and not w.away and not w.sheltered and not u.ran_over.has(w) and _gap(w.position, u.position) <= wide:
			u.ran_over.append(w)
			hurt_person(w, u.damage_out, u.position)
	if stop:
		u.aims = []
		u.ran_over = []
		u.state = "recover"
		u.remaining = float(_now(u)["recover"])

const RAM := 4.0

func _step_fuses(delta: float) -> void:
	for f in fuses.duplicate():
		f["left"] -= delta
		if f["left"] <= 0.0001:
			fuses.erase(f)
			_go_off(f["at"], f["blast"], f["damage"], f["kind"], f["band"])

## A Burster goes off: everybody near is hit, its own friends most of all.
func _go_off(at: Vector3, blast: float, amount: int, kind: String, band: bool) -> void:
	sim.emit_event({"type": "burst", "look": "blast", "at": at, "radius": blast, "from": at, "kind": kind})
	_hit_all(at, blast, amount, true)
	for e in _enemies.duplicate():
		if e.is_alive() and _gap(e.position, at) - e.radius <= blast:
			hit_enemy(e, amount * 2, at, 2.0, true)
	_refresh_grid()
	for s in _solids.duplicate():
		if _edge(at, s["rect"]) <= blast * 0.6:
			var strong := float(amount) * (float(cfg["raids"]["bands"]["breaks"]) if band else 1.0)
			if str(s["type"]) == "hq":
				hurt_hq(strong)
			else:
				hurt_building(s["anchor"], strong * 2.0)

## A Brood mother lets some out at every mark of health she falls below.
func _brood(e) -> void:
	var rule: Dictionary = _rule(e).get("brood", {})
	if rule.is_empty() or not e.is_alive():
		return
	while e.broods < rule["at"].size() and float(e.hp) <= float(e.max_hp) * float(rule["at"][e.broods]):
		e.broods += 1
		sim.raids.hatch(e, str(rule["kind"]), int(rule["each"]))
		sim.emit_event({"type": "burst", "look": "brood", "at": e.position, "radius": e.radius * 2.0, "from": e.position, "kind": e.kind})

# --- guards --------------------------------------------------------------------------------------------
func gun_of(g) -> Dictionary:
	var weapon: Dictionary = sim.gear.weapon_of(g.gun)
	var r: Dictionary = sim.guards.rule(g.kind)
	var gunner: bool = int(weapon["ammo"]) > 0
	return {"weapon": weapon, "reach": float(weapon["reach"]) * (float(r["reach"]) if gunner else 1.0), "damage": maxi(1, int(float(weapon["damage"]) * (float(r["damage"]) if gunner else 1.0) * (1.0 + sim.skills.power("f_drill")) * sim.guards.drilled(g) * (1.0 if inside(g.position) else 1.0 + sim.skills.power("c_more"))))}

## The same, kept for half a second: Guard -> [until when, weapon in hand, gun_of].
var _guns := {}
func _gun_now(g) -> Dictionary:
	var row: Array = _guns.get(g, NONE)
	if row.is_empty() or row[0] <= _tick or row[1] != g.gun or absi(row[0] - _tick) > 5:
		row = [_tick + 5, g.gun, gun_of(g)]
		_guns[g] = row
	return row[2]

## The skill Thick skin. The part of a blow that is left over comes with the next one, so small blows get weaker too.
func _soften(who: int, amount: int) -> int:
	var tougher: float = (1.0 + sim.skills.power("f_more")) * (1.0 + sim.spoils.better("plate")) - 1.0
	if tougher <= 0.0:
		return amount
	var exact := float(amount) / (1.0 + tougher) + float(_soaked.get(who, 0.0))
	_soaked[who] = exact - floorf(exact)
	return floori(exact)

## Guards who got up again in this fight (Drill 3); forgotten when nobody is left to fight.
var _rose := {}

func hurt_guard(g, amount: int) -> void:
	if g == null or g.hp <= 0:
		return
	g.damage(_soften(g.id, amount))
	sim.emit_event({"type": "guard_hit", "id": g.id, "position": g.position})
	if g.hp > 0:
		return
	if sim.skills.has("x_rise") and not _rose.has(g.id): # once in every fight
		_rose[g.id] = true
		g.hp = maxi(1, g.max_hp / 2)
		return
	if inside(g.position):
		g.state = "down"
		g.remaining = float(cfg["people"]["down_seconds"])
		return
	if sim.squads.carried(g):
		g.state = "down"
		g.remaining = float(cfg["people"]["down_seconds"])
		sim.emit_event({"type": "guard_carried", "id": g.id, "name": sim.guards.title_of(g)})
		return
	sim.gear.remove(g.gun)
	sim.guards.units.erase(g)
	if g.stay != "": # their own people take them home
		sim.emit_event({"type": "guard_left", "id": g.id})
		return
	sim.emit_event({"type": "guard_died", "id": g.id, "name": sim.guards.title_of(g), "position": g.position})

func _step_guards(delta: float) -> void:
	if _enemies.is_empty() and not _rose.is_empty():
		_rose = {}
	_forget_gone()
	_look_for_rings()
	for g in sim.guards.units:
		if g.state == "down":
			g.remaining -= delta
			if g.remaining <= 0.0:
				g.state = "idle"
				g.hp = maxi(1, g.max_hp / 2)
			continue
		if g.away or not g.tick(delta):
			continue
		if not _rings.is_empty() and g.state != "windup" and _leaves_ring(g, delta):
			if g.state == "recover":
				g.remaining -= delta
				if g.remaining <= 0.0001:
					g.state = "idle"
			continue
		if sim.trips.has(g.id):
			_walk_guard(g, sim.trips.goal(g), delta, RUN if sim.guards.order == "follow" else 1.0)
			continue
		if g.busy():
			g.remaining -= delta
			if g.remaining > 0.0001:
				_keep_off(g, delta)
				continue
			if g.state == "windup":
				_shoot(g)
				continue
			g.state = "idle"
		if _enemies.is_empty():
			_walk_guard(g, sim.guards.post(g), delta, RUN if (g.road != "" and sim.roads.closed(g.road)) or (g.squad > 0 and sim.squads.runs(g)) else (sim.squads.pace() if g.squad > 0 else 1.0))
			continue
		if g.squad > 0 and sim.squads.runs(g):
			_walk_guard(g, sim.guards.post(g), delta, RUN)
			continue
		var gun := _gun_now(g)
		if g.road != "" and sim.roads.resting(g) and not inside(g.position):
			_walk_guard(g, sim.guards.post(g), delta, RUN)
			continue
		var at_home: bool = sim.guards.order == "home" and g.road == "" and g.squad == 0
		if at_home and _falls_back(g) and _walk_guard(g, Settlement.HQ, delta, RUN):
			continue
		var target = _aim_of(g.position, gun)
		if target != null and (_straight(g.position, target.position) or str(gun["weapon"]["look"]) == "shot"):
			g.focus = {"type": "enemy", "unit": target}
			g.face(target.position - g.position)
			g.state = "windup"
			g.remaining = float(gun["weapon"]["windup"])
			g.route.clear()
			continue
		if at_home:
			_to_danger(g, gun, delta)
			continue
		var foe = _nearest_enemy(g.position, float(cfg["guard_sight"]))
		if g.squad > 0:
			var fights: bool = foe != null and sim.squads.goes_for(g, foe)
			_walk_guard(g, foe.position if fights else sim.guards.post(g), delta, RUN if fights else sim.squads.pace())
			continue
		if g.road != "":
			var camp_there: bool = foe != null and foe.id >= sim.roads.ID_BASE and foe.id < sim.raids.ID_BASE and not sim.roads.resting(g)
			_walk_guard(g, foe.position if camp_there else sim.guards.post(g), delta, RUN)
			continue
		# With the hero they go no further than the fight around the hero.
		var home: Vector3 = sim.guards.post(g)
		if foe != null and (inside(foe.position) or _gap(foe.position, home) <= float(cfg["guard_sight"])):
			_walk_guard(g, foe.position, delta, RUN)
		else:
			_walk_guard(g, home, delta, RUN if _gap(g.position, home) > 5.0 else 1.0)

## Guards at home (owner, 2026-12-23: "run at danger to fight"): they run to whoever attacks, wherever that is, and
## fight there. Only when there is no way out do they stand at the wall next to it.
func _to_danger(g, gun: Dictionary, delta: float) -> void:
	var foe = _danger(g)
	if foe == null:
		_walk_guard(g, sim.guards.post(g), delta)
		return
	if not inside(foe.position) and inside(g.position):
		if float(g.hp) < float(g.max_hp) * GO_OUT:
			# Weak ones heal on the land first, out of reach of whoever spits.
			if _nearest_enemy(g.position, SPIT_ROOM) == null:
				g.route.clear()
				g.state = "idle"
			else:
				_walk_guard(g, Settlement.HQ, delta, RUN)
			return
		# A rifle also shoots over a wall: no need to go round it.
		var over := false
		var edge := Vector3.ZERO
		if str(gun["weapon"]["look"]) == "shot" and foe.crust <= 0:
			edge = _edge_near(foe.position)
			over = _gap(edge, foe.position) <= float(gun["reach"]) - 0.5 and not _straight(edge, foe.position)
		if over:
			_walk_guard(g, edge, delta, RUN)
			return
	# Who found no way out looks for one again in a moment, not in every step: that is the longest search of all.
	if int(_no_way.get(g.id, 0)) > _tick or not _walk_guard(g, foe.position, delta, RUN):
		if int(_no_way.get(g.id, 0)) <= _tick:
			_no_way[g.id] = _tick + NO_WAY
			g.walk_timer = 0.0 # look for the other one at once
		_walk_guard(g, _edge_near(foe.position), delta, RUN)

const NO_WAY := 8
var _no_way := {}

## Out there a Guard can die for good, so one who is badly hurt runs back onto the land.
func _falls_back(g) -> bool:
	return float(g.hp) < float(g.max_hp) * FALL_BACK and not inside(g.position)

## Who a Guard at home goes for: the nearest attacker, sooner one who is striking or carrying goods off. Whoever has
## had enough and walks away is let go. The infected of a nest count only where the hero fights them close to home.
func _forget_gone() -> void:
	if _guns.size() > sim.guards.units.size():
		_guns.clear()
	for g in _going.keys():
		if not sim.guards.units.has(g) or not g.is_alive() or g.state == "down" or g.away or not _going[g].is_alive():
			_going.erase(g)

const SAME_BAND := 9.0
const SHARED := 7.0
## Guard -> the enemy it goes for now.
var _going := {}

## Each Guard at home looks round again three times a second, or at once when the one it goes for has fallen.
func _danger(g):
	var now = _going.get(g)
	if now != null and now.hp > 0 and (_tick + g.id) % 3 != 0 and _enemies.has(now):
		return now
	_going.erase(g)
	var it = _look_out(g)
	if it != null:
		_going[g] = it
	return it

func _look_out(g):
	var sight := float(cfg["guard_sight"])
	var best = null
	var best_d := INF
	var taken: Array[Vector3] = [] # where those stand whom the others go for
	for other in _going:
		if other != g and _going[other].hp > 0:
			taken.append(_going[other].position)
	var raids = sim.raids
	for e in _enemies:
		if e.hp <= 0:
			continue
		var d := _gap(e.position, g.position)
		if d - 5.0 >= best_d: # too far, whatever it does
			continue
		if e.id < raids.ID_BASE or raids.is_stray(e):
			if not inside(e.position) and (_gap(e.position, sim.hero.position) > sight or _off_land(e.position) > sight):
				continue
		elif e.band and e.left <= 0.0 and e.loot.is_empty() and d > sight:
			continue
		if e.busy() or not e.loot.is_empty():
			d -= 5.0
		if e.crust > 0: # those a gun can hurt come first
			d += SHARED
		# Those who come from another side are somebody else's: the ones nobody goes for yet come first.
		for p in taken:
			if _gap(p, e.position) < SAME_BAND:
				d += SHARED
		if d < best_d:
			best = e
			best_d = d
	return best

func _off_land(p: Vector3) -> float:
	var best := INF
	for section in sim.settlement.owned:
		best = minf(best, _edge(p, Valley.section_rect(section)))
	return best

## The place on your land nearest to a point outside it.
func _edge_near(p: Vector3) -> Vector3:
	var best := Settlement.HQ
	var far := INF
	for section in sim.settlement.owned:
		var rect: Rect2 = Valley.section_rect(section).grow(-1.6)
		var at := Vector2(p.x, p.z).clamp(rect.position, rect.end)
		var d := at.distance_squared_to(Vector2(p.x, p.z))
		if d < far:
			far = d
			best = Vector3(at.x, 0, at.y)
	return sim.settlement.open_point_near(best)

func _look_for_rings() -> void:
	_rings.clear()
	if sim.guards.units.is_empty():
		return
	for u in _enemies:
		if u.aims.is_empty() or u.hp <= 0:
			continue
		var move := _now(u)
		for at in u.aims:
			_rings.append([at, float(move["blast"]), float(move.get("hole", 0.0)), u.facing])
	for list in [fuses, pools]:
		for row in list:
			_rings.append([row["at"], float(row["blast"]), 0.0, Vector3.ZERO])

## Guards see a ring too, once they have fired: they step out of it, the shortest way. True while they do.
func _leaves_ring(g, delta: float) -> bool:
	var away := Vector3.ZERO
	for ring in _rings:
		var off := Vector3(g.position.x - ring[0].x, 0, g.position.z - ring[0].z)
		var d := off.length()
		var out: float = ring[1] + 0.35 - d
		var hole: float = ring[2]
		if out <= 0.0 or d < hole - 0.35:
			continue
		var along: Vector3 = off / d if d > 0.05 else Vector3(ring[3].z, 0, -ring[3].x)
		if hole > 0.0 and d - hole < out: # the way in is shorter
			along = -along
		elif ring[3] != Vector3.ZERO and absf(along.dot(ring[3])) > 0.9 and d <= ring[1] * 0.6: # a line: to its side
			along = Vector3(ring[3].z, 0, -ring[3].x)
		away += along * out
	if away.length_squared() < 0.0001:
		return false
	away = away.normalized() * 1.2
	for turn in [0.0, 1.1, -1.1]:
		var to: Vector3 = g.position + away.rotated(Vector3.UP, turn)
		if Valley.inside(to, 1.5) and sim.settlement.segment_clear(g.position, to, sim.settlement.nav):
			g.route.clear()
			g.step_to(to, delta, RUN)
			return true
	return false

## Those who shoot from far step back from whoever gets close.
func _keep_off(g, delta: float) -> void:
	if g.state != "recover" or bool(sim.guards.rule(g.kind).get("draws", false)):
		return
	var close = _nearest_enemy(g.position, 2.4)
	if close == null or close.crust > 0:
		return
	var away: Vector3 = g.position + (g.position - close.position).normalized() * 1.2
	# Only where people can walk: from too close to a wall there is no way on.
	if Valley.inside(away, 1.5) and sim.settlement.segment_clear(g.position, away, sim.settlement.nav):
		g.step_to(away, delta, 0.8)
		g.face(close.position - g.position)

func _shoot(g) -> void:
	var gun := gun_of(g)
	var target = g.focus.get("unit")
	if Crust.hand(gun["weapon"], target) == Crust.BUTT:
		gun = {"weapon": Crust.BUTT, "reach": Crust.BUTT["reach"], "damage": Crust.BUTT["damage"]}
	var weapon: Dictionary = gun["weapon"]
	g.state = "recover"
	g.remaining = float(weapon["recover"])
	if target == null or not target.is_alive():
		return
	_fire(g, gun, target, int(gun["damage"]))

func _fire(g, gun: Dictionary, target, amount: int) -> void:
	var weapon: Dictionary = gun["weapon"]
	amount = roundi(float(amount) * sim.spoils.with_hero(g.position))
	g.face(target.position - g.position)
	if int(weapon["ammo"]) > 0:
		sim.strategy.take_ammo(int(weapon["ammo"]))
		weapon = _load_steel(weapon, g.position, target)
	if g.gun > 0 and weapon["kind"] != "butt":
		sim.gear.use(g.gun)
	var struck := strike_all(g.position, g.facing, weapon, amount, float(gun["reach"]), target, 1.0, {"type": "guard", "id": g.id})
	sim.emit_event({"type": "guard_shot", "id": g.id, "aims": struck.map(func(e): return e.position) if weapon.has("shots") else [], "look": weapon["look"], "from": g.position, "to": target.position})

## One step on the way to a place. False: there is no way.
func _walk_guard(g, goal: Vector3, delta: float, pace: float = 1.0) -> bool:
	if not goal.is_finite():
		return false
	if _gap(g.position, goal) <= 0.5:
		g.route.clear()
		g.state = "idle"
		return true
	if g.route.is_empty() and g.walk_timer <= 0.0 or not g.walk_goal.is_finite() or _gap(g.walk_goal, goal) > 1.2 and g.walk_timer <= 0.0:
		g.route = sim.settlement.path(g.position, goal, sim.settlement.nav)
		if g.route.is_empty():
			# The one they go for stands right at a wall: as near as anybody can stand.
			g.route = sim.settlement.path_toward(g.position, goal, sim.settlement.nav)
		g.walk_goal = goal
		g.walk_timer = 0.6
	if g.route.is_empty():
		g.state = "idle"
		return false
	g.state = "chase"
	g.walk(delta, pace)
	return true

# --- guard towers ------------------------------------------------------------------------------------------
## Each has its own shooter, who is nobody of the town and never gets hurt. The tower uses the town's ammo.
const TOWER_ROUND := {"ammo": 1, "push": 0.6}
var _tower_list: Array = []
var _towers_at := -1

func _tower_reach(b: Dictionary, level: Dictionary) -> float:
	return float(level["range"]) * sim.land.reach_factor() * (1.0 + sim.skills.power("e_range")) * (sim.blasts.far() if level.has("near") else 1.0)

## Seconds the towers are roused because somebody struck a wall (Sharp towers with Thick walls).
var _alarm := 0.0

## Somebody it can hurt, sooner than one in its crust.
func _tower_mark(from: Vector3, reach: float):
	var it = _nearest_enemy(from, reach, -INF) if _stone else null
	return it if it != null else _nearest_enemy(from, reach)

func _step_towers(delta: float) -> void:
	_alarm = maxf(0.0, _alarm - delta)
	var two: bool = sim.skills.has("x_two")
	if _towers_at != sim.settlement.revision: # the list changes only when the town does
		_towers_at = sim.settlement.revision
		_tower_list = sim.settlement.buildings.filter(func(b): return sim.settlement.level_spec(b["kind"], int(b.get("level", 1))).has("range"))
	for b in _tower_list:
		var level: Dictionary = sim.settlement.level_spec(b["kind"], int(b.get("level", 1)))
		var key: Vector2i = b["anchor"]
		_towers[key] = float(_towers.get(key, 0.0)) - delta
		if float(_towers[key]) > 0.0:
			continue
		var from := Vector3(b["rect"].get_center().x, 0, b["rect"].get_center().y)
		var target = _tower_mark(from, _tower_reach(b, level)) if not level.has("near") else _thickest(from, float(level["near"]), _tower_reach(b, level), float(level["splash"]))
		if target == null:
			continue
		_towers[key] = float(level["every"]) / sim.trips.tower_speed(key) * (0.5 if _alarm > 0.0 else 1.0)
		_spared_shots += sim.skills.power("f_tower", 1) # this part of all shots takes nothing
		_free_shot = _spared_shots > 0.9999
		_spared_shots -= 1.0 if _free_shot else 0.0
		if not _load_tower(key, level):
			_towers[key] = 2.0
			continue
		var amount := int(float(level["damage"]) * (1.0 + sim.skills.power("f_tower")) * sim.settlement.land.hit_factor())
		_tower_fires(b, level, from, target, amount)
		if two and str(level.get("look", "shot")) != "fire": # fire takes them all as it is
			var near := float(level.get("near", 0.0))
			for e in nearest_enemies(from, _tower_reach(b, level), 6):
				if e != target and e.is_alive() and _gap(e.position, from) >= near:
					_tower_fires(b, level, from, e, amount)
					break

func _tower_fires(b: Dictionary, level: Dictionary, from: Vector3, target, amount: int) -> void:
	var key: Vector2i = b["anchor"]
	var look := str(level.get("look", "shot"))
	var by := {"type": "building", "anchor": key, "rect": b["rect"], "kind": b["kind"]}
	sim.emit_event({"type": "tower_shot", "anchor": key, "from": from, "to": target.position, "look": look, "radius": float(level.get("splash", 0.0))})
	match look:
		"shell":
			blast(target.position, float(level["splash"]), amount, 1.6, by, from)
		"mortar":
			sim.blasts.throw(from, target, float(level["splash"]), amount, 1.8, by, look)
		"fire":
			for e in _enemies:
				if e.is_alive() and _gap(e.position, from) - e.radius <= _tower_reach(b, level):
					hit_enemy(e, amount, from, 0.15, true, by, {}, "fire")
		_:
			var round: Dictionary = _load_steel(TOWER_ROUND, from, target)
			hit_enemy(target, amount, from, 0.6, round.get("through", false), by, round if round.has("through") else {})

## Where a mortar shell does most: the one with most others round it, not closer than `near` (it cannot aim down).
func _thickest(from: Vector3, near: float, reach: float, wide: float):
	var best = null
	var most := 0
	for e in _enemies:
		var d := _gap(e.position, from)
		if not e.is_alive() or d < near or d - e.radius > reach:
			continue
		var many := 0
		for other in _enemies:
			if other.is_alive() and _gap(other.position, e.position) <= wide:
				many += 1
		if many > most:
			most = many
			best = e
	return best

## Everything alive round `at` is hit, less so further out. `from`: where it was thrown, for the push. `asleep`: how much
## harder it is for those of a nest that have not woken. `heavy`: a shield does not help.
func blast(at: Vector3, wide: float, amount: int, push: float, by: Dictionary, from: Vector3 = Vector3.INF, asleep: float = 1.0, heavy: bool = true) -> int:
	var hits := 0
	var back := (at - from).normalized() * -0.3 if from.is_finite() else Vector3.ZERO
	for e in _enemies.duplicate():
		var d: float = _gap(e.position, at)
		if e.is_alive() and d <= wide + e.radius:
			var hit := float(amount) * clampf(1.2 - 0.6 * d / wide, 0.5, 1.0)
			if asleep > 1.0 and e.state == "idle" and e.id < sim.raids.ID_BASE:
				hit *= asleep
			hit_enemy(e, maxi(1, int(hit)), at + back, push, heavy, by, {}, "blasts")
			hits += 1
	return hits

## Rounds from the town's ammo, or fuel from storage (one unit lasts for some bursts). False: nothing to shoot with.
func _load_tower(key: Vector2i, level: Dictionary) -> bool:
	if level.has("bursts"):
		if int(charge.get(key, 0)) <= 0:
			var good := str(level.get("loads", "fuel"))
			if sim.inventory.available(good) < 1 or not sim.inventory.transact({good: 1}, {}):
				return false
			charge[key] = int(level["bursts"])
		if not _free_shot:
			charge[key] = int(charge[key]) - 1
		return true
	var rounds := int(level.get("rounds", 1))
	if _free_shot:
		return true
	if sim.strategy.ammo_total() < rounds:
		return false
	sim.strategy.take_ammo(rounds)
	return true

# --- people --------------------------------------------------------------------------------------------------
func hurt_person(w, amount: int, from: Vector3 = Vector3.INF) -> void:
	if w.health_status != "healthy":
		return
	var full := int(cfg["people"]["hp"])
	var left := int(person_hp.get(w.recruit_id, full)) - amount
	person_calm[w.recruit_id] = 0.0
	if left > 0:
		person_hp[w.recruit_id] = left
		sim.emit_event({"type": "person_hit", "id": w.recruit_id, "position": w.position, "from": from})
		return
	person_hp.erase(w.recruit_id)
	var at: Vector3 = w.position
	_drop_work(w)
	if inside(at) or sim.faction.living_count() <= int(cfg["people"]["keep_alive"]):
		# Down, not dead: they lie where they fell and are back on their feet a little later.
		sim.faction.health[w.recruit_id] = "injured"
		sim.faction.assignments[w.recruit_id] = "unassigned"
		person_down[w.recruit_id] = {"left": float(cfg["people"]["down_seconds"]), "job": w.requested_role}
		w.casualty("injured")
		sim.emit_event({"type": "worker_injured", "id": w.recruit_id, "from": from})
		return
	sim.faction.health[w.recruit_id] = "dead"
	sim.faction.assignments[w.recruit_id] = "unassigned"
	w.cargo = 0
	w.cargo_kind = ""
	w.cargo_protected = 0
	w.casualty("dead")
	sim.housing.refresh()
	sim.emit_event({"type": "person_died", "id": w.recruit_id, "name": w.person_name, "position": at})

func _drop_work(w) -> void:
	if w.gather_node != "":
		sim.fields.release(w.recruit_id)
		w.gather_node = ""
	w.job = {}
	w.route.clear()
	hiding.erase(w.recruit_id)
	w.sheltered = false

func _step_people(delta: float) -> void:
	for id in person_down.keys():
		person_down[id]["left"] = float(person_down[id]["left"]) - delta
		if float(person_down[id]["left"]) > 0.0:
			continue
		var job := str(person_down[id]["job"])
		person_down.erase(id)
		var w = sim.workers[id]
		if w.health_status == "injured":
			sim.faction.health[id] = "healthy"
			w.recover_health()
			if sim.faction.assign(id, job):
				w.request_role(job)
	if _enemies.is_empty() and hiding.is_empty():
		return
	# Most people are far from the whole pack: one look at the box around it is enough for them.
	var pack := Rect2()
	for i in _enemies.size():
		var at := Vector2(_enemies[i].position.x, _enemies[i].position.z)
		pack = Rect2(at, Vector2.ZERO) if i == 0 else pack.expand(at)
	var here: bool = sim.raids.about()
	for w in sim.workers:
		# Everybody looks round five times a second, half of them in each step.
		if (w.recruit_id + _tick) % 2 == 1 and not _enemies.is_empty() or w.health_status != "healthy" or w.away:
			continue
		var scared := hiding.has(w.recruit_id)
		var far := float(cfg["people"]["calm" if scared else "fear"])
		if not here or not pack.grow(far + 0.01).has_point(Vector2(w.position.x, w.position.z)) or not enemy_near(w.position, far):
			if scared:
				hiding.erase(w.recruit_id)
				w.sheltered = false
				_back_to_work(w)
			continue
		if not scared:
			_drop_work(w)
			hiding[w.recruit_id] = Vector3.INF

func _back_to_work(w) -> void:
	w.route.clear()
	if w.cargo > 0:
		w.state = "waiting"
		w._begin_return()
	elif w.requested_role in w.TASK_ROLES:
		# They stand in line for work like everybody else: finding some for the whole town in one step made it stutter.
		w.role = w.requested_role
		w.task = ""
		w.state = "waiting"
	else:
		w._start_role()

func hides(w) -> bool:
	return hiding.has(w.recruit_id)

## One step of somebody running for cover: the nearest door with no attacker at it.
func step_hider(w, delta: float) -> void:
	w.state = "waiting"
	if w.sheltered:
		if not _door_stands(w.position):
			w.sheltered = false
			hiding[w.recruit_id] = Vector3.INF
		return
	var goal: Vector3 = hiding[w.recruit_id]
	if not goal.is_finite() or w.route.is_empty():
		if goal.is_finite() and _gap(w.position, goal) <= 0.6:
			w.sheltered = true
			sim.emit_event({"type": "person_hid", "id": w.recruit_id})
			return
		# Who found no way there looks again once a second, or a few who are shut in would keep all others waiting.
		if goal.is_finite() and not _sure_turn(w.recruit_id) or not _may_search(w.recruit_id):
			return
		goal = _cover_for(w)
		hiding[w.recruit_id] = goal
		if not goal.is_finite():
			return
		w.route.assign(sim.settlement.worker_path(w.position, goal))
		w.route_revision = sim.settlement.revision
		if w.route.is_empty() and _gap(w.position, goal) > 0.6:
			return
	w.speed = float(sim.config["workers"]["speed"]) * 1.15
	w._travel(delta)

## Everybody who hides asks for these every step, so they are kept until something is built, falls or moves.
var _door_list: Array = []
var _doors_of := []
func _doors() -> Array:
	var town = sim.settlement
	if _doors_of.is_empty() or not is_same(_doors_of[0], town.buildings) or _doors_of[1] != town.revision or _doors_of[2] != town.buildings.size():
		_doors_of = [town.buildings, town.revision, town.buildings.size()]
		_door_list = [Settlement.HQ]
		for b in town.buildings:
			if sim.housing.is_house(b):
				_door_list.append(b["access"])
	return _door_list

func _door_stands(p: Vector3) -> bool:
	return _doors().any(func(d): return _gap(d, p) <= 0.8)

func _cover_for(w) -> Vector3:
	var best: Vector3 = Settlement.HQ
	var best_d := INF
	for d in _doors():
		var far := _gap(d, w.position) + (30.0 if enemy_near(d, 3.5) else 0.0)
		if far < best_d:
			best = d
			best_d = far
	return best

# --- buildings ------------------------------------------------------------------------------------------------
func building_most(b: Dictionary) -> float:
	var table: Dictionary = cfg["structures"]
	var most := float(table.get(b["kind"], table["default"])) * (1.0 + float(table["level"]) * float(int(b.get("level", 1)) - 1))
	if int(b.get("base", 0)) > 0: # the wall below it
		most += float(table["wall"]) * (1.0 + float(table["level"]) * float(int(b["base"]) - 1))
	return most * (1.0 + sim.skills.power("e_walls"))

func hq_most() -> float:
	return float(cfg["structures"]["hq"]) * (1.0 + sim.skills.power("e_walls"))

## 0..1: what still stands of it.
func building_left(b: Dictionary) -> float:
	return clampf(1.0 - float(hurt.get(b["anchor"], 0.0)) / building_most(b), 0.0, 1.0)

func hurt_building(anchor: Vector2i, amount: float) -> void:
	var index: int = sim.settlement.building_at_anchor(anchor)
	if index < 0:
		return
	var b: Dictionary = sim.settlement.buildings[index]
	hurt[anchor] = float(hurt.get(anchor, 0.0)) + amount
	if sim.skills.has("d_alarm") and sim.settlement.is_defence(b["kind"]):
		_alarm = 2.0
	sim.emit_event({"type": "building_hit", "anchor": anchor, "left": building_left(b)})
	if float(hurt[anchor]) >= building_most(b):
		_ruin(b)

func hurt_hq(amount: float) -> void:
	hq_hurt += amount
	sim.emit_event({"type": "building_hit", "anchor": Vector2i(-1, -1), "left": clampf(1.0 - hq_hurt / hq_most(), 0.0, 1.0)})
	if hq_hurt < hq_most():
		return
	# HQ is overrun: what it holds is gone, the attackers leave. The run goes on.
	hq_hurt = hq_most() * 0.5
	hq_down = true
	var lost: Dictionary = sim.inventory.lose_holder(sim.inventory.HQ_ID, false)
	_count_lost(lost)
	sim.emit_event({"type": "hq_fell", "lost": lost, "buildings": int(sim.raids.raid.get("lost", 0))})
	sim.raids.leave()

func _count_lost(goods: Dictionary) -> void:
	for good in goods:
		sim.nests.lost[good] = int(sim.nests.lost.get(good, 0)) + int(goods[good])

## A building falls: what was in it is lost, and a plan for the same one stays, so it can come back.
func _ruin(b: Dictionary) -> void:
	var anchor: Vector2i = b["anchor"]
	hurt.erase(anchor)
	_towers.erase(anchor)
	charge.erase(anchor)
	if sim.raids.here():
		sim.raids.raid["lost"] = int(sim.raids.raid["lost"]) + 1
	_count_lost(sim.ruin_building(b))
	sim.emit_event({"type": "building_fell", "kind": b["kind"], "anchor": anchor, "rect": b["rect"]})

## Pieces stand at another place now (sim_borders): {old anchor: new anchor}.
func moved(places: Dictionary) -> void:
	for table in [hurt, charge, _towers]:
		var kept := {}
		for from in places:
			if table.has(from):
				kept[places[from]] = table[from]
				table.erase(from)
		table.merge(kept, true)

## Between attacks everything mends by itself.
func _mend(delta: float) -> void:
	if (hurt.is_empty() and hq_hurt <= 0.0) or (sim.raids.here() and not sim.spoils.has("walls") and not sim.skills.has("x_now")):
		return
	var share: float = float(cfg["structures"]["mend"]) * delta * (1.0 + sim.skills.power("e_mend")) * (1.0 + sim.spoils.power("walls"))
	hq_hurt = maxf(0.0, hq_hurt - hq_most() * share)
	hq_down = hq_down and hq_hurt > 0.0
	for anchor in hurt.keys():
		var index: int = sim.settlement.building_at_anchor(anchor)
		if index >= 0:
			hurt[anchor] = float(hurt[anchor]) - building_most(sim.settlement.buildings[index]) * share
		if index < 0 or float(hurt[anchor]) <= 0.0:
			hurt.erase(anchor)

# --- healing ----------------------------------------------------------------------------------------------------
func _heal(delta: float) -> void:
	var hero = sim.hero
	var slow := float(cfg["hero"]["heal_inside"])
	var fast := float(cfg["hero"]["heal_calm"])
	var care: float = 1.0 + sim.skills.power("w_heal")
	slow *= care
	fast *= care
	var calm_after := float(cfg["hero"]["calm_seconds"])
	if hero.hp < hero.max_hp and hero_down <= 0.0:
		if inside(hero.position):
			hero_heal += (fast if hero_calm >= calm_after else slow) * delta
		for g in sim.guards.units:
			if g.hp > 0 and not g.away and sim.guards.rule(g.kind).has("heals") and _gap(g.position, hero.position) <= 6.0:
				hero_heal += float(sim.guards.rule(g.kind)["heals"]) * delta
		var whole := int(hero_heal)
		hero_heal -= float(whole)
		hero.hp = mini(hero.max_hp, hero.hp + whole)
	if _tick % 5 != 0:
		return
	var half := delta * 5.0
	var everywhere: bool = sim.skills.has("d_heal")
	for g in sim.guards.units:
		if g.hp <= 0 or g.hp >= g.max_hp or g.away:
			continue
		var rate := 0.0
		if everywhere or inside(g.position):
			rate = fast if g.calm >= calm_after else slow
		for m in sim.guards.units:
			if m != g and m.hp > 0 and not m.away and sim.guards.rule(m.kind).has("heals") and _gap(m.position, g.position) <= 6.0:
				rate += float(sim.guards.rule(m.kind)["heals"])
		g.hp = mini(g.max_hp, g.hp + int(ceil(rate * half)) if rate > 0.0 else g.hp)
	for id in person_hp.keys():
		person_calm[id] = float(person_calm.get(id, 0.0)) + half
		if id < sim.workers.size() and inside(sim.workers[id].position):
			person_hp[id] = int(person_hp[id]) + int(ceil((fast if float(person_calm[id]) >= calm_after else slow) * half))
		if int(person_hp[id]) >= int(cfg["people"]["hp"]):
			person_hp.erase(id)
			person_calm.erase(id)

func raid_over() -> void:
	_enemies = _enemies.filter(func(e): return e.id < sim.raids.ID_BASE or e.band)

# --- save -------------------------------------------------------------------------------------------------------
func snapshot() -> Dictionary:
	return {"hurt": hurt.duplicate(), "hq": hq_hurt, "hq_down": hq_down, "people": person_hp.duplicate(), "down": person_down.duplicate(true), "hero": hero_awake()["hp"], "charge": charge.duplicate(), "mines": sim.blasts.mines}

## The hero as a save holds him: whoever lies knocked out is awake at HQ in it, so there is nothing to save halfway.
func hero_awake() -> Dictionary:
	var lies := hero_down > 0.0
	return {"hp": int(cfg["hero"]["wake_hp"]) if lies else sim.hero.hp, "position": sim.hero.spawn if lies else sim.hero.position}

static func valid_data(record: Variant, content: Dictionary, worker_count: int) -> bool:
	if not record is Dictionary or not record.get("hurt") is Dictionary or not record.get("people") is Dictionary or not record.get("down") is Dictionary or not record.get("hq") is float or not is_finite(record["hq"]) or not record.get("hero") is int or record["hero"] < 1 or record["hero"] > 1000:
		return false
	if not record.get("hq_down", false) is bool or not record.get("mines", 0) is int or int(record.get("mines", 0)) < 0 or int(record.get("mines", 0)) > 100:
		return false
	for anchor in record["hurt"]:
		if not anchor is Vector2i or not record["hurt"][anchor] is float or not is_finite(record["hurt"][anchor]) or record["hurt"][anchor] < 0.0:
			return false
	if not record.get("charge", {}) is Dictionary:
		return false
	for anchor in record.get("charge", {}):
		if not anchor is Vector2i or not record["charge"][anchor] is int or record["charge"][anchor] < 0 or record["charge"][anchor] > 1000:
			return false
	for id in record["people"]:
		if not id is int or id < 0 or id >= worker_count or not record["people"][id] is int or record["people"][id] < 1 or record["people"][id] > int(content["people"]["hp"]):
			return false
	for id in record["down"]:
		var row: Variant = record["down"][id]
		if not id is int or id < 0 or id >= worker_count or not row is Dictionary or not row.get("left") is float or not is_finite(row["left"]) or not row.get("job") is String:
			return false
	return true

func restore(record: Dictionary) -> void:
	hurt = record["hurt"].duplicate()
	hq_hurt = record["hq"]
	hq_down = record.get("hq_down", false) and hq_hurt > 0.0
	person_hp = record["people"].duplicate()
	person_down = record["down"].duplicate(true)
	charge = record.get("charge", {}).duplicate()
	sim.hero.hp = mini(record["hero"], sim.hero.max_hp)
	# What only lasts moments starts fresh, however often the same save is loaded.
	person_calm = {}
	hiding = {}
	pools = []
	fuses = []
	sim.blasts.forget()
	sim.blasts.mines = int(record.get("mines", 0))
	_guns = {}
	_asleep = {}
	_out_at = -99
	_towers = {}
	_towers_at = -1
	_free_shot = false
	_spared_shots = 0.0
	_soaked = {}
	_no_way.clear()
	_hero_target = null
	hero_down = 0.0
	hero_rise = 0.0
	sim.hero.down = false
	_enemies = []
	_grid = null
	hero_calm = 99.0
	hero_heal = 0.0
	hero_rest = 99.0
