extends RefCounted
const Roles = preload("res://scripts/core/roles.gd")
## Phase D (owner approved 2026-12-08): infected nests in the valley. A few nests are placed once
## from the seed in valley sections (never the town, never a settlement's section). Each holds a
## handful of infected (the arena's walker rules: telegraphed strikes, finite hp). Their section
## cannot be claimed until every infected there is dead; then the nest is cleared for good.
##
## Danger is by choice only. The infected attack only the hero, Guards in a group (follow /
## patrol / escort orders) and Haulers on a trade route that walk near them. A Hauler hit loses
## the one load it carries (bounded) and is injured; a Guard is injured after `guard_hits` hits;
## the hero falls back to HQ at the stop-loss hp like in the arena. Nobody else ever walks there
## (gatherers skip nodes near an uncleared nest). The infected never leave their leash, heal at
## dawn and never respawn once dead. Nothing happens while the game is closed.
const Valley = preload("res://scripts/core/valley.gd")
const Rules = preload("res://scripts/core/slice_rules.gd")
const Enemy = preload("res://scripts/sim/sim_enemy.gd")
## Enemy ids start here so they never clash with the arena walkers (0..2).
const ID_BASE := 100
const ROUTE_MARGIN := 1.0
var _world_ref: WeakRef
var sim:
	get:
		return _world_ref.get_ref() if _world_ref != null else null
var data: Dictionary = {}
## [{id, name, section: Vector2i, center: Vector3, cleared: bool, enemies: [Enemy], engaged: bool}]
var nests: Array = []
## worker id -> hits taken (reset when injured or at dawn)
var wounds: Dictionary = {}
## worker id -> seconds until the next guard strike
var guard_cooldown: Dictionary = {}
## Goods lost to the infected (facts).
var lost: Dictionary = {}

func configure(world) -> void:
	_world_ref = weakref(world)
	data = world.config["content"]["nests"]

## Sections for the nests from the seed: valley land, far from HQ, not a settlement's section,
## not next to another nest. Pure for a given seed and settlement layout.
static func choose_sections(nest_data: Dictionary, seed_value: int, taken: Array) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, "nests"])
	var hq := Valley.section_center(Vector2i(1, 1))
	var pool: Array = []
	for s in Valley.all_sections():
		if Valley.is_home(s) or taken.has(s) or Valley.section_center(s).distance_to(hq) < float(nest_data["min_distance"]):
			continue
		pool.append(s)
	pool.sort()
	var out: Array = []
	for i in range((nest_data["names"] as Array).size()):
		for attempt in range(40):
			if pool.is_empty():
				break
			var s: Vector2i = pool[rng.randi_range(0, pool.size() - 1)]
			var near := false
			for o in out:
				if absi(o.x - s.x) <= 1 and absi(o.y - s.y) <= 1:
					near = true
			if not near:
				out.append(s)
				pool.erase(s)
				break
	return out

static func count_for(nest_data: Dictionary, seed_value: int, index: int) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, "nest_size", index])
	return rng.randi_range(int(nest_data["infected_min"]), int(nest_data["infected_max"]))

func place(seed_value: int) -> void:
	var taken: Array = []
	for id in sim.neighbors.order:
		taken.append(sim.neighbors.places[id]["section"])
	# Older saves may already own valley land: a nest never appears on it.
	taken.append_array(sim.settlement.owned.keys())
	var sections := choose_sections(data, seed_value, taken)
	var sizes: Array = []
	for i in range(sections.size()):
		sizes.append(count_for(data, seed_value, i))
	_build(sections, sizes)

func _build(sections: Array, sizes: Array) -> void:
	nests = []
	var next := ID_BASE
	for i in range(sections.size()):
		var s: Vector2i = sections[i]
		var center: Vector3 = Valley.section_center(s)
		var nest := {"id": i, "name": str(data["names"][i]), "section": s, "center": center, "cleared": false, "enemies": [], "engaged": false}
		var area := float(data["area"])
		for k in range(int(sizes[i])):
			var e := Enemy.new()
			var angle := TAU * float(k) / float(sizes[i])
			e.configure(next, sim.config["combat"], center + Vector3(cos(angle), 0.0, sin(angle)) * 1.6)
			e.stagger = k * 0.16
			e.bounds = Rect2(center.x - float(data["leash"]), center.z - float(data["leash"]), 2.0 * float(data["leash"]), 2.0 * float(data["leash"]))
			nest["enemies"].append(e)
			next += 1
		nests.append(nest)
	_sync_settlement()

## The settlement refuses to claim a section with an uncleared nest.
func _sync_settlement() -> void:
	var blocked := {}
	for nest in nests:
		if not nest["cleared"]:
			blocked[nest["section"]] = nest["name"]
	sim.settlement.nest_sections = blocked
	refresh_worker_rings()

func refresh_worker_rings() -> void:
	var centers: Array[Vector2] = []
	if sim.difficulty == "relaxed":
		for nest in nests:
			if not nest["cleared"]:
				var center: Vector3 = nest["center"]
				centers.append(Vector2(center.x, center.z))
			if nest["engaged"]:
				nest["engaged"] = false
				for enemy in nest["enemies"]:
					enemy.set_engaged(false)
	sim.settlement.set_calm_nest_rings(centers, float(data["aggro"]) + ROUTE_MARGIN if not centers.is_empty() else 0.0)

func alive(nest: Dictionary) -> int:
	var count := 0
	for e in nest["enemies"]:
		if e.is_alive():
			count += 1
	return count

func nest_at(section: Vector2i) -> Dictionary:
	for nest in nests:
		if nest["section"] == section:
			return nest
	return {}

func all_enemies() -> Array:
	var out: Array = []
	for nest in nests:
		out.append_array(nest["enemies"])
	return out

func cleared_count() -> int:
	var count := 0
	for nest in nests:
		if nest["cleared"]:
			count += 1
	return count

## Is this worker exposed to the infected? Only by choice: a group Guard out of town or a trade Hauler.
func exposed(w) -> bool:
	if w.health_status != "healthy":
		return false
	if Roles.job_of(w.requested_role) == "trader" and not sim.neighbors.route_of(w.recruit_id).is_empty():
		return true
	return sim.groups.drives(w)

func hero_exposed() -> bool:
	return not sim.combat_active and not sim.in_safe_zone() and not sim.risk.is_active()

## Engaged infected near the hero (the hero fights back automatically).
func hero_engaged() -> bool:
	if not hero_exposed():
		return false
	for nest in nests:
		if nest["engaged"] and not nest["cleared"] and Rules.planar_delta(sim.hero.position, nest["center"]).length() <= float(data["leash"]):
			return true
	return false

func engaged_enemies() -> Array:
	var out: Array = []
	for nest in nests:
		if nest["engaged"]:
			for e in nest["enemies"]:
				if e.is_alive():
					out.append(e)
	return out

## Is a point within the danger of an uncleared nest? Returns its name ("" = safe).
func danger_at(p: Vector3, margin: float = 0.0) -> String:
	for nest in nests:
		if not nest["cleared"] and Rules.planar_delta(p, nest["center"]).length() <= float(data["aggro"]) + margin:
			return nest["name"]
	return ""

## The first uncleared nest a walking route passes ("" = safe route).
## Pass the current position to check segments of a loaded route as well.
func route_danger(route: Array, origin: Vector3 = Vector3.INF) -> String:
	var previous := Vector2(origin.x, origin.z)
	var radius := float(data["aggro"]) + ROUTE_MARGIN
	for p: Vector3 in route:
		var to := Vector2(p.x, p.z)
		for nest in nests:
			if nest["cleared"]:
				continue
			var center := Vector2(nest["center"].x, nest["center"].z)
			var closest := to if origin == Vector3.INF else Geometry2D.get_closest_point_to_segment(center, previous, to)
			if closest.distance_squared_to(center) <= radius * radius:
				return nest["name"]
		previous = to
	return ""

## Dormant infected can only be targeted by a deliberate hero attack.
func calm_hero_nest() -> Dictionary:
	if sim.difficulty != "relaxed" or not hero_exposed():
		return {}
	for nest in nests:
		if not nest["cleared"] and Rules.planar_delta(sim.hero.position, nest["center"]).length() <= float(data["aggro"]):
			return nest
	return {}

func _targets(nest: Dictionary) -> Array:
	var out: Array = []
	var leash := float(data["leash"])
	if hero_exposed() and Rules.planar_delta(sim.hero.position, nest["center"]).length() <= leash:
		out.append({"who": "hero", "position": sim.hero.position})
	for w in sim.workers:
		if exposed(w) and Rules.planar_delta(w.position, nest["center"]).length() <= leash:
			out.append({"who": w.recruit_id, "position": w.position})
	return out

func step(delta: float) -> void:
	if sim.difficulty == "relaxed":
		for nest in nests:
			if not nest["cleared"] and alive(nest) == 0:
				_clear(nest)
		return
	for nest in nests:
		if nest["cleared"]:
			continue
		var targets := _targets(nest)
		var engaged: bool = nest["engaged"]
		if not engaged:
			for t in targets:
				if Rules.planar_delta(t["position"], nest["center"]).length() <= float(data["aggro"]):
					engaged = true
		if targets.is_empty():
			engaged = false
		if engaged != nest["engaged"]:
			nest["engaged"] = engaged
			for e in nest["enemies"]:
				e.set_engaged(engaged)
			sim.emit_event({"type": "nest_engaged" if engaged else "nest_calm", "id": nest["id"]})
		for e in nest["enemies"]:
			if not e.is_alive():
				continue
			if not engaged:
				e.return_step(delta)
				continue
			var best: Dictionary = {}
			var best_d := INF
			for t in targets:
				var d: float = Rules.planar_delta(e.position, t["position"]).length()
				if d < best_d:
					best = t
					best_d = d
			if best.is_empty():
				continue
			if e.step(delta, best["position"], nest["enemies"]):
				_hit(nest, best["who"])
		_guards_strike(nest, delta)
		if alive(nest) == 0:
			_clear(nest)

func _clear(nest: Dictionary) -> void:
	nest["cleared"] = true
	nest["engaged"] = false
	_sync_settlement()
	sim.emit_event({"type": "nest_cleared", "id": nest["id"], "name": nest["name"]})

func _hit(nest: Dictionary, who: Variant) -> void:
	var dmg := int(sim.config["combat"]["walker_damage"])
	if str(who) == "hero":
		var hero = sim.hero
		if hero.invulnerable():
			return
		var threshold := int(sim.config["player"]["retreat_hp"])
		var previous: int = hero.hp
		hero.hp = maxi(threshold, hero.hp - sim.strategy.damage_taken(dmg))
		sim.emit_event({"type": "hero_hurt", "lost": previous - hero.hp})
		if hero.hp <= threshold:
			for n in nests:
				n["engaged"] = false
				for e in n["enemies"]:
					e.set_engaged(false)
			sim.emit_event({"type": "hero_retreat"})
		return
	var w = sim.workers[int(who)]
	var limit := int(data["guard_hits"]) if sim.groups.drives(w) else int(data["hauler_hits"])
	wounds[w.recruit_id] = int(wounds.get(w.recruit_id, 0)) + 1
	sim.emit_event({"type": "worker_hit", "id": w.recruit_id, "nest": nest["id"]})
	if int(wounds[w.recruit_id]) < limit:
		return
	wounds.erase(w.recruit_id)
	# Bounded loss: the one load this person carries, except its protected part (reserve or site goods a
	# Hauler moves between two holders): that part is never lost and goes back into storage (Stage 1 fix A).
	var exposed: int = maxi(0, w.cargo - w.cargo_protected)
	if exposed > 0:
		lost[w.cargo_kind] = int(lost.get(w.cargo_kind, 0)) + exposed
		sim.emit_event({"type": "cargo_lost", "id": w.recruit_id, "good": w.cargo_kind, "qty": exposed, "nest": nest["id"]})
		w.cargo -= exposed
	if w.cargo == 0:
		w.cargo_kind = ""
		w.cargo_protected = 0
	w.job = {}
	if sim.faction.set_casualty(w.recruit_id, "injured"):
		# Wounded cargo (only protected goods are left) stays with its owner and is stored on recovery.
		w.casualty("injured")
		sim.emit_event({"type": "worker_injured", "id": w.recruit_id, "nest": nest["id"]})
	else:
		# The healthy floor protects the last people: they are only driven off, empty-handed except for
		# protected goods, which they carry back into storage.
		w.route.clear()
		w.state = "waiting"
		if w.cargo > 0:
			w._begin_return()

func _guards_strike(nest: Dictionary, delta: float) -> void:
	if not nest["engaged"]:
		return
	var reach := float(data["guard_reach"])
	var interval := float(sim.config["threats"]["guard_interval"])
	var damage := int(sim.config["threats"]["guard_damage"])
	for w in sim.workers:
		if not sim.groups.drives(w):
			continue
		var cd := float(guard_cooldown.get(w.recruit_id, 0.0)) - delta
		guard_cooldown[w.recruit_id] = maxf(0.0, cd)
		if cd > 0.0:
			continue
		var target = null
		var best := INF
		for e in nest["enemies"]:
			if e.is_alive():
				var d: float = Rules.planar_delta(w.position, e.position).length()
				if d <= reach and d < best:
					target = e
					best = d
		if target != null:
			target.damage(damage)
			guard_cooldown[w.recruit_id] = interval
			sim.emit_event({"type": "guard_strike", "id": w.recruit_id, "enemy": target.id})

## Dawn: survivors heal and go home; dead infected stay dead (progress is kept).
func on_day() -> void:
	wounds.clear()
	if sim.difficulty == "relaxed":
		return
	for nest in nests:
		nest["engaged"] = false
		for e in nest["enemies"]:
			if e.is_alive():
				e.hp = e.max_hp
				e.position = e.home
				e.set_engaged(false)

# --- save ---------------------------------------------------------------------------------
func snapshot() -> Dictionary:
	var list: Array = []
	for nest in nests:
		var hp: Array = []
		for e in nest["enemies"]:
			hp.append(e.hp)
		list.append({"section": nest["section"], "cleared": nest["cleared"], "hp": hp})
	return {"nests": list, "lost": lost.duplicate()}

static func valid_data(record: Variant, nest_data: Dictionary, max_hp: int) -> bool:
	if not record is Dictionary or not record.get("nests") is Array or not record.get("lost") is Dictionary:
		return false
	if record["nests"].size() > (nest_data["names"] as Array).size():
		return false
	var used := {}
	for row in record["nests"]:
		if not row is Dictionary or not row.get("section") is Vector2i or not row.get("cleared") is bool or not row.get("hp") is Array:
			return false
		var s: Vector2i = row["section"]
		if not Valley.valid_section(s) or Valley.is_home(s) or used.has(s):
			return false
		used[s] = true
		if row["hp"].size() < int(nest_data["infected_min"]) or row["hp"].size() > int(nest_data["infected_max"]):
			return false
		var living := 0
		for hp in row["hp"]:
			if not hp is int or int(hp) < 0 or int(hp) > max_hp:
				return false
			if int(hp) > 0:
				living += 1
		if row["cleared"] != (living == 0):
			return false
	for good in record["lost"]:
		if not good is String or not record["lost"][good] is int or int(record["lost"][good]) < 0:
			return false
	return true

func restore(record: Dictionary) -> bool:
	if not valid_data(record, data, int(sim.config["combat"]["walker_hp"])):
		return false
	var sections: Array = []
	var sizes: Array = []
	for row in record["nests"]:
		sections.append(row["section"])
		sizes.append(row["hp"].size())
	_build(sections, sizes)
	for i in range(nests.size()):
		for k in range(nests[i]["enemies"].size()):
			nests[i]["enemies"][k].restore_health(int(record["nests"][i]["hp"][k]))
		nests[i]["cleared"] = record["nests"][i]["cleared"]
	lost = record["lost"].duplicate()
	wounds.clear()
	guard_cooldown.clear()
	_sync_settlement()
	return true
