extends RefCounted
## Hero and enemy combat on the sim tick (nest encounter). Every attack is a timed
## state: wind-up -> impact -> recovery, and the hit is checked at the impact tick:
## the target must still be within reach and arc. Results are returned as events
## (hero_swing, hero_impact, hero_hurt, hero_retreat, arena_cleared) for views.
const Rules = preload("res://scripts/core/slice_rules.gd")
const Layout = preload("res://scripts/core/world_layout.gd")
## Sticky targets are dropped beyond reach plus this slack.
const LOCK_SLACK := 0.4

static func windup_for(sim) -> float:
	var c: Dictionary = sim.config["combat"]
	return float(c["hero_ranged_windup"]) if sim.strategy.effective_weapon() == "ranged" else float(c["hero_melee_windup"])

static func recovery_for(sim) -> float:
	var profile: Dictionary = sim.strategy.profile()
	return maxf(0.05, float(profile["cooldown"]) - windup_for(sim)) if profile["kind"] == "ranged" else float(sim.config["combat"]["hero_melee_recovery"])

static func can_fight(sim) -> bool:
	return (sim.combat_active and Layout.inside_arena(sim.hero.position)) or sim.nests.hero_engaged()

## Every enemy the hero can hit now: arena walkers and engaged valley nest infected (Phase D).
static func foes(sim) -> Array:
	var out: Array = sim.enemies.duplicate() if sim.combat_active else []
	out.append_array(sim.nests.engaged_enemies())
	var calm_nest: Dictionary = sim.nests.calm_hero_nest()
	if not calm_nest.is_empty():
		out.append_array(calm_nest["enemies"])
	return out

static func _by_id(sim, id: int):
	for e in foes(sim):
		if e.id == id:
			return e
	return null

## Start an attack if allowed. The swing resolves at the impact tick.
static func begin_attack(sim) -> bool:
	var hero = sim.hero
	if hero.attack_cooldown > 0.0 or (not can_fight(sim) and sim.nests.calm_hero_nest().is_empty()):
		return false
	var windup := windup_for(sim)
	hero.attack_phase = "windup"
	hero.attack_timer = windup
	hero.attack_cooldown = windup + recovery_for(sim)
	sim.emit_event({"type": "hero_swing"})
	return true

## Resolve the hit now. Returns the number of enemies hit.
static func impact(sim) -> int:
	var hero = sim.hero
	var profile: Dictionary = sim.strategy.profile()
	var fired: bool = sim.strategy.consume_attack()
	var hits: Array = []
	for enemy in foes(sim):
		if enemy.is_alive() and Rules.in_arc(hero.position, hero.facing, enemy.position, float(profile["reach"]), float(profile["arc"])):
			var previous: int = enemy.hp
			if enemy.damage(int(profile["damage"])):
				hits.append({"id": enemy.id, "position": enemy.position, "damage": previous - enemy.hp})
	hero.attack_phase = "recovery"
	hero.attack_timer = recovery_for(sim)
	sim.emit_event({"type": "hero_impact", "fired": fired, "kind": profile["kind"], "hits": hits})
	if sim.combat_active and sim.alive_enemies() == 0:
		hero.target_id = -1
		sim.combat_active = false
		sim.emit_event({"type": "arena_cleared"})
	return hits.size()

## Fixture/compat entry: begin and resolve in one call (no wind-up delay).
static func attack_now(sim) -> int:
	if not begin_attack(sim):
		return 0
	return impact(sim)

## Sticky target: keep the lock until defeated or out of range, else the nearest in reach.
static func acquire_target(sim) -> int:
	var hero = sim.hero
	var reach := float(sim.strategy.profile()["reach"])
	if hero.target_id >= 0:
		var locked = _by_id(sim, hero.target_id)
		if locked != null and locked.is_alive() and Rules.planar_delta(hero.position, locked.position).length() <= reach + LOCK_SLACK:
			return hero.target_id
		hero.target_id = -1
	var best := -1
	var best_distance := INF
	for enemy in foes(sim):
		if not enemy.is_alive():
			continue
		var distance: float = Rules.planar_delta(hero.position, enemy.position).length()
		if distance > 0.001 and distance <= reach and distance < best_distance:
			best = enemy.id
			best_distance = distance
	hero.target_id = best
	return best

static func take_damage(sim, amount: int) -> bool:
	var hero = sim.hero
	if not can_fight(sim) or sim.in_safe_zone() or amount <= 0:
		return false
	if hero.invulnerable():
		return true # consumed by the dash: no damage, but the strike was spent
	var threshold := int(sim.config["player"]["retreat_hp"])
	var previous: int = hero.hp
	hero.hp = maxi(threshold, hero.hp - sim.strategy.damage_taken(amount))
	sim.emit_event({"type": "hero_hurt", "lost": previous - hero.hp})
	if hero.hp <= threshold:
		sim.combat_active = false
		sim.emit_event({"type": "hero_retreat"})
	return true

static func tick(sim, delta: float) -> void:
	var hero = sim.hero
	hero.attack_cooldown = maxf(0.0, hero.attack_cooldown - delta)
	if hero.attack_phase == "windup":
		hero.attack_timer -= delta
		if hero.attack_timer <= 0.0:
			impact(sim)
	elif hero.attack_phase == "recovery":
		hero.attack_timer -= delta
		if hero.attack_timer <= 0.0:
			hero.attack_phase = "idle"
	var valley: bool = not sim.combat_active and sim.nests.hero_engaged()
	if not sim.combat_active and not valley:
		if hero.attack_held and hero.attack_phase == "idle" and not sim.nests.calm_hero_nest().is_empty():
			begin_attack(sim)
		return
	if sim.combat_active:
		sim.separate_enemies(delta)
	if hero.attack_phase == "idle" and hero.attack_cooldown <= 0.0 and can_fight(sim):
		if hero.attack_held:
			begin_attack(sim)
		elif hero.auto_attack or valley:
			# Valley nests: the hero always fights back on its own (walk away to retreat).
			var id := acquire_target(sim)
			if id >= 0:
				var enemy = _by_id(sim, id)
				var moving: bool = hero.direction.length_squared() > 0.001
				if not moving:
					hero.face(Rules.planar_delta(hero.position, enemy.position))
				if not moving or Rules.in_arc(hero.position, hero.facing, enemy.position, float(sim.strategy.profile()["reach"]), float(sim.strategy.profile()["arc"])):
					begin_attack(sim)
	if valley:
		return
	for enemy in sim.enemies:
		if enemy.step(delta, hero.position, sim.enemies):
			take_damage(sim, int(sim.config["combat"]["walker_damage"]))
		if not sim.combat_active:
			break
