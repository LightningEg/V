extends RefCounted
## POWDER AT WORK (owner, 2026-12-24: the second city "needs to unlock something like a weapon or a skill branch").
## Shells of a mortar or a grenade fly for a moment and hit where the target will be; with a skill the ground burns after
## them; a belt of mines lies before the land and one goes off under whoever of an attack comes over it.
## What only lasts moments (shells, fire) is not saved; how many mines lie there is. Figures: combat.json "powder".
const Rules = preload("res://scripts/core/slice_rules.gd")
const Valley = preload("res://scripts/core/valley.gd")
var _world_ref: WeakRef
var sim:
	get:
		return _world_ref.get_ref() if _world_ref != null else null
var cfg: Dictionary = {}
## In the air: {at, left, wide, amount, push, by, from, look}.
var shells: Array = []
## Burning ground: {at, blast (how wide), left, beat, amount}.
var fires: Array = []
## Mines in the belt.
var mines := 0
## Where some went off in this fight: the belt has a gap there.
var _gaps: Array = []
var _look := 0.0
var _lay := 0.0
var _belt: Array = []
var _belt_at := -1

func configure(world) -> void:
	_world_ref = weakref(world)
	cfg = world.config["content"]["combat"]["powder"]
	mines = 0
	forget()

## Blasts since the last one that went off twice.
var _echo := 0

func forget() -> void:
	_echo = 0
	shells = []
	fires = []
	_gaps = []
	_look = 0.0
	_lay = 0.0
	_belt = []
	_belt_at = -1

# --- what the Powder skills do ------------------------------------------------------------------------------
func wide() -> float:
	return (1.0 + sim.skills.power("p_blast")) * (1.0 + sim.spoils.better("gland", 1))

func might() -> float:
	return (1.0 + sim.skills.power("p_more")) * (1.0 + sim.spoils.better("gland"))

func far() -> float:
	return 1.0 + sim.skills.power("p_range")

func most_mines() -> int:
	return int(sim.skills.power("p_mines"))

# --- throwing -----------------------------------------------------------------------------------------------
## A shell on its way to `target` (a unit): it comes down where that will be then.
func throw(from: Vector3, target, reach: float, amount: int, push: float, by: Dictionary, look: String) -> void:
	var gap := Rules.planar_delta(from, target.position).length()
	var time := clampf(gap / float(cfg["speed"]), float(cfg["least"]), float(cfg["most"]))
	var at := Vector3(target.position.x, 0, target.position.z)
	if target.state == "chase" and target.stagger <= 0.0:
		at += Vector3(target.facing.x, 0, target.facing.z) * float(target.speed) * time * 0.8
	shells.append({"at": at, "left": time, "wide": reach * wide(), "amount": maxi(1, roundi(float(amount) * might())), "push": push, "by": by, "from": from, "look": look})
	sim.emit_event({"type": "shell_out", "look": look, "from": from, "to": at, "time": time, "radius": reach * wide(), "anchor": by.get("anchor", null)})

func step(delta: float) -> void:
	for s in shells.duplicate():
		s["left"] -= delta
		if s["left"] <= 0.0001:
			shells.erase(s)
			_go_off(s["at"], s["wide"], s["amount"], s["push"], s["by"], s["from"], s["look"])
	for f in fires.duplicate():
		f["left"] -= delta
		f["beat"] -= delta
		if f["beat"] <= 0.0001:
			f["beat"] += float(cfg["beat"])
			sim.combat.blast(f["at"], f["blast"], f["amount"], 0.0, {}, Vector3.INF, 1.0, false)
		if f["left"] <= 0.0001:
			fires.erase(f)
	_step_mines(delta)

func _go_off(at: Vector3, reach: float, amount: int, push: float, by: Dictionary, from: Vector3, look: String) -> void:
	sim.emit_event({"type": "blast", "look": look, "at": at, "radius": reach})
	if look != "echo" and sim.skills.has("x_echo"): # every third one goes off twice
		_echo = (_echo + 1) % 3
		if _echo == 0:
			shells.append({"at": at, "left": 0.4, "wide": reach, "amount": amount, "push": push, "by": by, "from": from, "look": "echo"})
	if sim.skills.has("x_stun"):
		for e in sim.combat.enemies():
			if e.is_alive() and Rules.planar_delta(e.position, at).length() - e.radius <= reach:
				sim.combat.stun(e, sim.skills.power("x_stun"))
	sim.combat.blast(at, reach, amount, push, by, from, 1.0 + sim.skills.power("p_nest"))
	var burns: float = sim.skills.power("p_burn")
	if burns > 0.0:
		fires.append({"at": at, "blast": reach * 0.8, "left": burns, "beat": float(cfg["beat"]), "amount": maxi(1, roundi(float(cfg["burn"]) * might()))})
		if fires.size() > int(cfg["most_fires"]):
			fires.pop_front()

# --- mines -------------------------------------------------------------------------------------------------
## Twice a second: does somebody of an attack walk over the belt? In quiet times one mine after the other is laid.
func _step_mines(delta: float) -> void:
	var most := most_mines()
	if most == 0:
		return
	_look -= delta
	if _look > 0.0:
		return
	_look = 0.5
	var foes: Array = sim.combat.enemies()
	if foes.is_empty() or sim.skills.has("x_relay"):
		if foes.is_empty():
			_gaps = []
		_lay += 0.5
		if mines < most and _lay >= float(cfg["mine"]["lay"]):
			_lay = 0.0
			if sim.inventory.available("powder") > int(cfg["mine"]["leaves"]) and sim.inventory.transact({"powder": 1}, {}):
				mines += 1
		if foes.is_empty():
			return
	if mines == 0:
		return
	for e in foes:
		if mines == 0:
			return
		if e.id < sim.raids.ID_BASE or not e.is_alive() or not _on_belt(e.position):
			continue
		var at := Vector3(e.position.x, 0, e.position.z)
		if _gaps.any(func(g): return Rules.planar_delta(g, at).length() < float(cfg["mine"]["apart"])):
			continue
		mines -= 1
		_gaps.append(at)
		_go_off(at, float(cfg["mine"]["wide"]) * wide(), roundi(float(cfg["mine"]["damage"]) * might()), 2.2, {}, at, "mine")

## Outside the land, but no further than the belt is wide.
func _on_belt(p: Vector3) -> bool:
	if sim.combat.inside(p):
		return false
	var out := float(cfg["mine"]["out"])
	for d in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		if sim.combat.inside(p + d * out):
			return true
	return false

## Where the mines are drawn: spread evenly along the belt. The same places as long as the land is the same.
func spots() -> Array:
	var town = sim.settlement
	if _belt_at != town.owned.size():
		_belt_at = town.owned.size()
		_belt = []
		var keys: Array = town.owned.keys()
		keys.sort()
		for s in keys:
			for d in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
				if town.owned.has(s + d):
					continue
				var middle := Valley.section_center(s)
				var half: float = (Valley.SECTION_SIZE.x if d.x != 0 else Valley.SECTION_SIZE.y) * 0.5 + float(cfg["mine"]["out"]) * 0.6
				for side in [-5.0, 0.0, 5.0]:
					_belt.append(middle + Vector3(d.x, 0, d.y) * half + Vector3(-d.y, 0, d.x) * side)
	var out: Array = []
	for i in mini(mines, _belt.size()):
		out.append(_belt[i * _belt.size() / mini(mines, _belt.size())])
	return out
