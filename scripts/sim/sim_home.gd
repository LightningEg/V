extends RefCounted
## HOW MANY GUARDS HOME CAN SPARE (owner, 2026-12-29: "i cannot protect my roads unless I build my walls for example";
## 2026-12-30: "Now link the roads and walls too"). A Guard on a road does not stand at home, so what sets Guards free
## is what holds without them: towers, and walls that keep the attackers under them. This looks at the next attack and
## tells how many Guards the town needs beside its towers and walls, without its leader. It only tells, it changes nothing.
## The figures are held against real attacks by tests/audit/home_probe.gd.
const Valley = preload("res://scripts/core/valley.gd")
## Metres a second an attacker comes closer, and how much of the harm of a tower arrives.
const PACE := 2.6
const ARRIVES := 0.7
## A shell or a flame takes more than one.
const SEVERAL := 2.0
## So much stronger than one push of the attackers the Guards should be.
const SAFE := 1.4
var _world_ref: WeakRef
var sim:
	get:
		return _world_ref.get_ref() if _world_ref != null else null
var _seen := {}
var _seen_of := []

func configure(world) -> void:
	_world_ref = weakref(world)
	_seen = {}
	_seen_of = []

## {needs, here, spare, points}: Guards the next attack takes, those at home, and how many of them are too many.
func view() -> Dictionary:
	var here: Array = sim.roads.free_guards()
	var need := needs()
	return {"needs": need, "here": here.size(), "spare": maxi(0, here.size() - need), "points": sim.raids.next_points() if sim.raids.enabled else 0}

func needs() -> int:
	if not sim.raids.enabled:
		return 0
	var town = sim.settlement
	var now := [town.get_instance_id(), town.revision, sim.raids.count, sim.raids.side, sim.raids.here(), int(sim.raids.wait) / 5, sim.guards.units.size(), sim.roads.tops()]
	if now != _seen_of:
		_seen_of = now
		_seen = _look()
	return _seen["needs"]

func _look() -> Dictionary:
	var raids = sim.raids
	var party: Dictionary = raids.coming()
	var faces: Dictionary = raids.faces(party)
	var rule: Dictionary = sim.squads.cfg["guess"]
	var harm := 0.0
	var health := 0.0
	for kind in party:
		var e: Dictionary = raids.cfg["enemies"][kind]
		harm += float(party[kind]) * float(faces[kind]["damage"]) / (float(e["windup"]) + float(e["recover"])) * float(rule["boss_hits"] if bool(e.get("boss", false)) else rule["foe_hits"])
		health += float(party[kind]) * float(faces[kind]["hp"])
	if health <= 0.0:
		return {"needs": 0, "left": 0.0}
	# They come push after push, so the towers have each push to themselves, and so have the Guards.
	var pushes := float(raids.in_pushes(_list(party))["pushes"].size())
	var left := maxf(0.0, 1.0 - _towers(harm / pushes) * pushes / health)
	return {"needs": ceili(SAFE * sqrt(harm * health) / pushes * left / _one() + (0.25 if left > 0.0 else 0.0)), "left": left}

static func _list(party: Dictionary) -> Array:
	var out: Array = []
	for kind in party:
		for i in int(party[kind]):
			out.append(kind)
	return out

## What the towers of that side do to one push before anybody is through: on the way there, and while they stand at the wall.
func _towers(harm: float) -> float:
	var from: Vector3 = sim.raids.spawn_point()
	var to: Vector3 = sim.settlement.HQ
	var long := Vector2(to.x - from.x, to.z - from.z).length()
	var edge := from
	var n := 0
	while n < int(long) and not sim.settlement.owned.has(Valley.section_at(edge)):
		n += 1
		edge = from.lerp(to, float(n) / long)
	var wall := 0.0
	for b in sim.settlement.buildings:
		if b["kind"] in ["wall", "gate"] and absf(b["rect"].get_center().x - edge.x) <= 5.0 and absf(b["rect"].get_center().y - edge.z) <= 5.0:
			wall = maxf(wall, float(sim.combat.building_most(b)))
	var held: float = wall / maxf(1.0, harm)
	var out := 0.0
	for b in sim.settlement.buildings:
		var level: Dictionary = sim.settlement.level_spec(b["kind"], int(b.get("level", 1)))
		if not level.has("range"):
			continue
		var c: Vector2 = b["rect"].get_center()
		var reach: float = sim.combat._tower_reach(b, level)
		var seconds := 0.0
		for i in range(0, mini(int(long), n + 8)):
			var p := from.lerp(to, float(i) / long)
			if Vector2(p.x, p.z).distance_to(c) <= reach:
				seconds += 1.0 / PACE
		if Vector2(edge.x, edge.z).distance_to(c) <= reach:
			seconds += held
		out += float(level["damage"]) * (1.0 + sim.skills.power("f_tower")) * sim.land.hit_factor() / float(level["every"]) * seconds * ARRIVES * (SEVERAL if str(level.get("look", "shot")) != "shot" else 1.0)
	return out

## What one Guard is worth: the middle of yours, or of a Tank and a Shooter as long as you have none.
func _one() -> float:
	var crew: Array = sim.guards.own().filter(func(g): return g.hp > 0)
	var harm := 0.0
	var health := 0.0
	for g in crew: # how they would be when they are well: a wound changes nothing about how many are needed
		var gun: Dictionary = sim.combat.gun_of(g)
		harm += float(gun["damage"]) / (float(gun["weapon"]["windup"]) + float(gun["weapon"]["recover"]))
		health += float(g.max_hp) * (1.0 + sim.skills.power("f_more"))
	if crew.is_empty():
		for kind in ["tank", "shooter"]:
			var rule: Dictionary = sim.guards.rule(kind)
			var gun: Dictionary = sim.combat.cfg["weapons"][rule["gun"]]
			harm += float(gun["damage"]) * float(rule["damage"]) / (float(gun["windup"]) + float(gun["recover"]))
			health += float(rule["hp"])
	return maxf(1.0, sqrt(harm * health) / float(2 if crew.is_empty() else crew.size()))
