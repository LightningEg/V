extends RefCounted
## Stage 2 (one combat, master 4.10, cards M5-03 / M5-04): clearing a valley nest is decided by
## preparation and plays by itself. The hero leads it at the nest (the hero is never walked there);
## chosen Guards walk real routes to the nest; the fight starts when they are there (or after
## guard_arrive_seconds: late Guards do not count). The result is decided when the group arrives:
##   group >= safe_ratio * nest  -> cleared, nobody hurt
##   group >= nest               -> cleared, ceil(members / members_per_hurt) people hurt
##   else                        -> the nest loses `group` points for good, same hurt rule
## Strength: an infected is worth ceil(strength_per_infected * hp / walker_hp) points; the hero 2
## (crowbar) or 3 (rifle with ammo) while joining (Auto ON) and inside the nest's leash; each Guard 3.
## Nobody dies: a hurt Guard is injured (heals after a night in bed; the healthy floor may refuse,
## then nobody is hurt for that slot); with no Guard left to take it, a joining hero is knocked out
## and wakes at HQ (at the end of the fight). Nest damage lives in the nests' hp array (saved).
## A clearing itself is not saved: a save taken mid-fight loads as if Retreat had been tapped.
const Rules = preload("res://scripts/core/slice_rules.gd")
const Ledger = preload("res://scripts/core/slice_inventory.gd")
const HeroCombat = preload("res://scripts/sim/sim_hero_combat.gd")
## Guards count as arrived within this distance of the nest centre.
const ARRIVE_RADIUS := 3.0
## Guard slots around the nest centre.
const SLOT_RADIUS := 2.2
## Cosmetic hero swings while joining.
const SWING_SECONDS := 0.8
var _world_ref: WeakRef
var sim:
	get:
		return _world_ref.get_ref() if _world_ref != null else null
var cfg: Dictionary = {}
## "" (none), "gathering" (Guards on the way) or "fighting".
var state := ""
var nest_id := -1
## Guards chosen for this clearing (ids, in slot order).
var chosen: Array = []
## Guards counted when the fight started.
var present: Array = []
## Guards hurt by this clearing (they keep counting for the planned result).
var hurt_ids: Array = []
var hero_joins := true
var wait_left := 0.0
var fight_time := 0.0
## The result decided when the group arrived (predict() at the start).
var plan: Dictionary = {}
var hurt_times: Array = []
var hurt_done := 0
var hero_hurt_pending := false
var dealt_float := 0.0
var dealt_int := 0
var _swing_clock := 0.0
## The last finished clearing (facts for views and tests): {nest, outcome, lost, hurt, cleared, retreat}.
var last: Dictionary = {}

func configure(world) -> void:
	_world_ref = weakref(world)
	cfg = world.config["content"]["nests"]["clearing"]

func active() -> bool:
	return state != ""

func fighting() -> bool:
	return state == "fighting"

## Is this worker walked by the clearing (a chosen Guard while it runs)?
func drives(w) -> bool:
	return state != "" and chosen.has(w.recruit_id)

# --- strength ------------------------------------------------------------------------------
func _nest(id: int) -> Dictionary:
	if id < 0 or id >= sim.nests.nests.size():
		return {}
	return sim.nests.nests[id]

func _hp_per_point() -> int:
	return maxi(1, int(sim.config["combat"]["walker_hp"]) / int(cfg["strength_per_infected"]))

func infected_points(hp: int) -> int:
	if hp <= 0:
		return 0
	return ceili(float(int(cfg["strength_per_infected"]) * hp) / float(int(sim.config["combat"]["walker_hp"])))

func nest_points(nest: Dictionary) -> int:
	var total := 0
	for e in nest.get("enemies", []):
		total += infected_points(int(e.hp))
	return total

func word(points: int) -> String:
	var words: Dictionary = cfg["words"]
	if points <= int(words["small"]):
		return "SMALL"
	if points <= int(words["medium"]):
		return "MEDIUM"
	return "LARGE"

## Strong arm and Drill.
const STRONG_ARM := 2
const DRILL := 1
## Experience: per point dealt, and for a nest that is empty.
const XP_POINT := 10
const XP_NEST := 25

func hero_strength() -> int:
	var strength: Dictionary = cfg["hero_strength"]
	return int(strength["ranged" if sim.strategy.effective_weapon() == "ranged" else "melee"]) + (STRONG_ARM if sim.skills.has("f_arm") else 0)

func hero_weapon_name() -> String:
	return "rifle" if sim.strategy.effective_weapon() == "ranged" else "crowbar"

func guard_strength() -> int:
	return int(cfg["guard_strength"]) + (DRILL if sim.skills.has("f_drill") else 0)

func healthy_guards() -> Array:
	return sim.groups.guard_ids()

## The predicted result for a group (pure; also the rule the fight follows).
func predict(id: int, guards: int, joins: bool) -> Dictionary:
	var nest := _nest(id)
	var nest_value := nest_points(nest)
	var members := maxi(0, guards) + (1 if joins else 0)
	var group := maxi(0, guards) * guard_strength() + (hero_strength() if joins else 0)
	var outcome := "damage"
	var hurt := 0
	if nest_value <= 0:
		outcome = "clear_safe"
	elif float(group) >= float(cfg["safe_ratio"]) * float(nest_value):
		outcome = "clear_safe"
	elif group >= nest_value:
		outcome = "clear_hurt"
		hurt = ceili(float(members) / float(cfg["members_per_hurt"]))
	else:
		hurt = ceili(float(members) / float(cfg["members_per_hurt"])) if group > 0 else 0
	var text := ""
	match outcome:
		"clear_safe":
			text = "Result: cleared, nobody hurt"
		"clear_hurt":
			text = "Result: cleared · %d %s hurt" % [hurt, "person" if hurt == 1 else "people"]
		_:
			text = "Result: the nest loses %d of %d for good · %d %s hurt" % [mini(group, nest_value), nest_value, hurt, "person" if hurt == 1 else "people"]
	return {"group": group, "nest": nest_value, "group_word": word(group), "nest_word": word(nest_value), "outcome": outcome, "hurt": hurt, "members": members, "text": text}

# --- leading ---------------------------------------------------------------------------------
## The nest the hero stands at (context near_nest), -1 when none.
func nest_here() -> int:
	if not bool(sim.context_snapshot().get("near_nest", false)):
		return -1
	var nest: Dictionary = sim.nests.nest_at(sim.settlement.section_of(sim.settlement.cell_at(sim.hero.position)))
	if nest.is_empty() or nest["cleared"]:
		return -1
	return int(nest["id"])

func lead_problem(id: int, guards: int) -> String:
	var nest := _nest(id)
	if nest.is_empty() or nest["cleared"]:
		return "No nest to clear here."
	if active():
		return "A clearing is already running."
	if nest_here() != id:
		return "Walk to the nest to lead."
	if guards < 0 or guards > mini(int(cfg["max_guards"]), healthy_guards().size()):
		return "Pick 0-%d Guards." % mini(int(cfg["max_guards"]), healthy_guards().size())
	return ""

## The Guards a clearing of n would take: Guards on Follow me nearest first, then Home Guards by id.
func pick_guards(id: int, n: int) -> Array:
	var center: Vector3 = _nest(id).get("center", sim.hero.position)
	var followers: Array = sim.groups.followers()
	followers.sort_custom(func(a, b):
		var da: float = Rules.planar_delta(sim.workers[a].position, center).length()
		var db: float = Rules.planar_delta(sim.workers[b].position, center).length()
		return da < db or (is_equal_approx(da, db) and a < b))
	var out: Array = []
	for gid in followers:
		if out.size() < n:
			out.append(gid)
	for gid in healthy_guards():
		if out.size() < n and not out.has(gid):
			out.append(gid)
	return out

func lead(id: int, guards: int) -> Dictionary:
	var problem := lead_problem(id, guards)
	if problem != "":
		return {"ok": false, "reason": problem}
	nest_id = id
	chosen = pick_guards(id, guards)
	present = []
	hurt_ids = []
	hero_joins = true
	plan = {}
	hurt_times = []
	hurt_done = 0
	hero_hurt_pending = false
	dealt_float = 0.0
	dealt_int = 0
	_swing_clock = 0.0
	fight_time = 0.0
	wait_left = float(cfg["guard_arrive_seconds"])
	state = "gathering"
	for gid in chosen:
		sim.workers[gid].route.clear()
	sim.emit_event({"type": "clearing_started", "nest": id, "guards": chosen.size()})
	if chosen.is_empty():
		_start_fight()
	return {"ok": true, "reason": "Clearing %s · %s" % [_nest(id)["name"], "Guards on the way" if not chosen.is_empty() else "fight"]}

## Auto attack = the hero joins the clearing (ON counts the hero's strength and lets the hero be hurt).
func toggle_auto() -> Dictionary:
	if not active():
		return {"ok": false, "reason": "No clearing running."}
	hero_joins = not hero_joins
	if not hero_joins:
		hero_hurt_pending = false
	return {"ok": true, "reason": "Auto ON · you join the fight." if hero_joins else "Auto OFF · you stand back."}

## Retreat: the fight ends now. Damage and hurt so far stay; nobody else is hurt.
func retreat() -> Dictionary:
	if not active():
		return {"ok": false, "reason": "No clearing running."}
	_finish(true)
	return {"ok": true, "reason": "Retreat · everyone heads home."}

## A Guard leaves the Guard job (or is hurt elsewhere): it no longer counts or walks here.
func forget(id: int) -> void:
	chosen.erase(id)
	present.erase(id)

## Where a chosen Guard stands at the nest.
func slot_for(w) -> Vector3:
	var nest := _nest(nest_id)
	if nest.is_empty():
		return Vector3.INF
	var k: int = maxi(0, chosen.find(w.recruit_id))
	var angle := TAU * float(k) / float(maxi(1, chosen.size())) + 0.4
	var c: Vector3 = nest["center"]
	return Vector3(c.x + cos(angle) * SLOT_RADIUS, 0.0, c.z + sin(angle) * SLOT_RADIUS)

func hero_in_leash() -> bool:
	var nest := _nest(nest_id)
	return not nest.is_empty() and Rules.planar_delta(sim.hero.position, nest["center"]).length() <= float(sim.config["content"]["nests"]["leash"])

func _guard_here(gid: int) -> bool:
	var nest := _nest(nest_id)
	if nest.is_empty() or gid < 0 or gid >= sim.workers.size():
		return false
	var w = sim.workers[gid]
	return w.health_status == "healthy" and w.requested_role == "guard" and Rules.planar_delta(w.position, nest["center"]).length() <= ARRIVE_RADIUS

## Strength in the fight right now: Guards that were there at the start (a Guard hurt by this
## clearing keeps counting: its part was planned) plus the hero while joining inside the leash.
func group_now() -> int:
	var count := 0
	for gid in present:
		if hurt_ids.has(gid) or (gid < sim.workers.size() and sim.workers[gid].health_status == "healthy" and sim.workers[gid].requested_role == "guard"):
			count += 1
	return count * guard_strength() + (hero_strength() if hero_joins and hero_in_leash() else 0)

# --- fight -----------------------------------------------------------------------------------
func step(delta: float) -> void:
	if state == "":
		return
	var nest := _nest(nest_id)
	if nest.is_empty() or nest["cleared"]:
		_finish(false)
		return
	# A chosen Guard that stopped being a healthy Guard drops out.
	for gid in chosen.duplicate():
		if gid >= sim.workers.size() or sim.workers[gid].health_status != "healthy" or sim.workers[gid].requested_role != "guard":
			if not hurt_ids.has(gid):
				chosen.erase(gid)
	if state == "gathering":
		wait_left -= delta
		var all_here := true
		for gid in chosen:
			if not _guard_here(gid):
				all_here = false
		if all_here or wait_left <= 0.0:
			_start_fight()
		return
	fight_time += delta
	var fight_seconds := float(cfg["fight_seconds"])
	dealt_float += float(group_now()) * delta / fight_seconds
	var due := floori(dealt_float + 0.000001) - dealt_int
	if fight_time >= fight_seconds - 0.000001:
		due = roundi(dealt_float) - dealt_int
	if due > 0:
		_deal(nest, due)
	while hurt_done < hurt_times.size() and fight_time + 0.000001 >= float(hurt_times[hurt_done]):
		_hurt_one()
	if hero_joins:
		_swing_clock -= delta
		if _swing_clock <= 0.0 and hero_in_leash():
			_swing_clock = SWING_SECONDS
			HeroCombat.swing(sim)
			sim.emit_event({"type": "hero_swing"})
			sim.emit_event({"type": "hero_impact", "fired": false, "kind": "melee" if sim.strategy.effective_weapon() != "ranged" else "ranged", "hits": [], "clearing": true})
	if sim.nests.alive(nest) == 0:
		# Cleared: the remaining planned hurt happens now, then everyone heads home.
		while hurt_done < hurt_times.size():
			_hurt_one()
		_finish(false)
		return
	if fight_time >= fight_seconds - 0.000001:
		while hurt_done < hurt_times.size():
			_hurt_one()
		_finish(false)

func _start_fight() -> void:
	present = []
	for gid in chosen:
		if _guard_here(gid):
			present.append(gid)
	# Late Guards do not count: they go back to what they did.
	var late: Array = []
	for gid in chosen:
		if not present.has(gid):
			late.append(gid)
	chosen = present.duplicate()
	for gid in late:
		sim.groups.release(gid)
	var joins := hero_joins and hero_in_leash()
	plan = predict(nest_id, present.size(), joins)
	hurt_times = []
	var h: int = int(plan["hurt"])
	for k in range(1, h + 1):
		hurt_times.append(float(k) * float(cfg["fight_seconds"]) / float(h + 1))
	hurt_done = 0
	fight_time = 0.0
	dealt_float = 0.0
	dealt_int = 0
	state = "fighting"
	var nest := _nest(nest_id)
	for e in nest["enemies"]:
		e.set_engaged(true)
	sim.emit_event({"type": "clearing_fight", "nest": nest_id, "group": int(plan["group"]), "nest_points": int(plan["nest"]), "outcome": plan["outcome"]})

## Deal points to the infected in order (1 point = walker_hp / strength_per_infected hp).
func _deal(nest: Dictionary, points: int) -> void:
	var per := _hp_per_point()
	for i in range(points):
		var target = null
		for e in nest["enemies"]:
			if e.is_alive():
				target = e
				break
		if target == null:
			break
		var before: int = target.hp
		target.damage(mini(per, target.hp))
		dealt_int += 1
		sim.skills.add_xp("fight", XP_POINT)
		sim.emit_event({"type": "infected_hit", "nest": nest_id, "enemy": target.id, "damage": before - target.hp, "position": target.position, "killed": not target.is_alive()})

## One planned hurt: the lowest-id joining Guard not yet hurt; the healthy floor may refuse (then
## nobody is hurt for this slot). With no Guard left, a joining hero is knocked out at the end.
func _hurt_one() -> void:
	hurt_done += 1
	var candidates: Array = []
	for gid in present:
		if not hurt_ids.has(gid) and gid < sim.workers.size() and sim.workers[gid].health_status == "healthy" and sim.workers[gid].requested_role == "guard":
			candidates.append(gid)
	candidates.sort()
	if not candidates.is_empty():
		var gid: int = candidates[0]
		var w = sim.workers[gid]
		hurt_ids.append(gid)
		if sim.faction.set_casualty(gid, "injured"):
			if w.gather_node != "":
				sim.fields.release(gid)
				w.gather_node = ""
			w.job = {}
			w.casualty("injured")
			sim.emit_event({"type": "worker_injured", "id": gid, "nest": nest_id, "clearing": true})
		return
	if hero_joins and hero_in_leash():
		hero_hurt_pending = true

func _finish(retreated: bool) -> void:
	var nest := _nest(nest_id)
	var cleared := false
	var lost := dealt_int
	if not nest.is_empty():
		for e in nest["enemies"]:
			e.set_engaged(false)
		if not nest["cleared"] and sim.nests.alive(nest) == 0:
			sim.nests._clear(nest)
			sim.skills.add_xp("fight", XP_NEST)
			_reward(nest)
			cleared = true
		elif nest["cleared"]:
			cleared = true
	var hurt := 0
	for gid in hurt_ids:
		if gid < sim.workers.size() and sim.workers[gid].health_status == "injured":
			hurt += 1
	var knocked := false
	if hero_hurt_pending and not retreated and hero_joins:
		knocked = true
		hurt += 1
	last = {"nest": nest_id, "outcome": plan.get("outcome", ""), "lost": lost, "hurt": hurt, "cleared": cleared, "retreat": retreated, "plan": plan.duplicate()}
	var was_chosen := chosen.duplicate()
	var id := nest_id
	state = ""
	chosen = []
	present = []
	hurt_ids = []
	hero_hurt_pending = false
	for gid in was_chosen:
		sim.groups.release(gid)
	if not nest.is_empty() and not cleared and lost > 0:
		sim.emit_event({"type": "nest_damaged", "id": id, "name": nest["name"], "lost": lost})
	sim.emit_event({"type": "clearing_done", "nest": id, "cleared": cleared, "retreat": retreated, "lost": lost, "hurt": hurt})
	if knocked:
		# Knocked out: wake up at HQ (the sim moves the hero; the view follows on the event).
		sim.hero.hp = maxi(1, int(sim.config["player"]["retreat_hp"]))
		sim.hero.reset()
		sim.emit_event({"type": "hero_retreat", "clearing": true})

## The cleared nest's finite reward: HQ storage first, then the backpack, then the cache (its limit
## grows if it must: nothing is ever dropped). Counted in facts as found. Plus friendship with the
## nearest valley village.
func _reward(nest: Dictionary) -> void:
	var given := give(cfg["reward"])
	given.merge(sim.skills.pay_loot())
	var village := _nearest_village(nest["center"])
	if village != "":
		sim.neighbors.add_friendship(village, int(cfg["friendship"]))
	sim.emit_event({"type": "clearing_reward", "nest": int(nest["id"]), "goods": given, "village": village, "friendship": int(cfg["friendship"]) if village != "" else 0})

## Found goods: {good: {stored, carried, cached}}.
func give(goods: Dictionary) -> Dictionary:
	var inv = sim.inventory
	var given := {}
	for good in goods:
		var left := int(goods[good])
		var stored: int = inv.receive_worker(str(good), left, Ledger.HQ_ID)
		left -= stored
		var carried := 0
		if left > 0:
			carried = mini(left, inv.cargo_capacity - inv.cargo_total())
			if carried > 0 and inv.accept_cargo({str(good): carried}):
				left -= carried
			else:
				carried = 0
		var cached := 0
		if left > 0:
			var cache: Dictionary = inv._cache
			cache[str(good)] = int(cache.get(str(good), 0)) + left
			inv.cache_capacity = maxi(inv.cache_capacity, inv.cache_total())
			cached = left
			left = 0
		sim.facts.count_found(str(good), int(goods[good]))
		given[str(good)] = {"stored": stored, "carried": carried, "cached": cached}
	return given

func _nearest_village(center: Vector3) -> String:
	var best := ""
	var best_d := INF
	for vid in sim.neighbors.order:
		if not sim.neighbors.is_valley(vid) or not sim.neighbors.places.has(vid):
			continue
		var d: float = Rules.planar_delta(sim.neighbors.post(vid), center).length()
		if d < best_d:
			best = str(vid)
			best_d = d
	return best

## A save never holds a clearing: loading one taken mid-fight is a Retreat at that instant.
func reset() -> void:
	state = ""
	nest_id = -1
	chosen = []
	present = []
	hurt_ids = []
	plan = {}
	hurt_times = []
	hurt_done = 0
	hero_hurt_pending = false
	hero_joins = true
