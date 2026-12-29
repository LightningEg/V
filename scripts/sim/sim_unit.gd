extends RefCounted
## One fighter that is not the hero: an infected of a nest or an attack, or a hired guard. Plain state plus the
## few things every fighter does the same way. Who it goes for and what a hit does: sim_combat.gd.
const STEADY := 1.3
var id := 0
## Key in data/combat.json: enemies or guards.
var kind := "walker"
var position := Vector3.ZERO
var home := Vector3.ZERO
var facing := Vector3(0, 0, 1)
var hp := 40
var max_hp := 40
var speed := 2.2
var reach := 1.25
var radius := 0.35
## One of a crowd: weak, and drawn smaller.
var small := false
var damage_out := 9
## idle, chase (walking or about to), windup, recover, down, dead
var state := "idle"
## Seconds left in windup, recover or down.
var remaining := 0.0
var active := false
var flash := 0.0
## Seconds without moving or hitting after being hit.
var stagger := 0.0
## Just staggered: the next hits hurt but do not stop it again, so a crowd still reaches whoever stands still.
var steady := 0.0
var push := Vector3.ZERO
## Seconds since the last hit taken.
var calm := 99.0
var route: Array[Vector3] = []
## What it goes for: {} or {type: hero|guard|person|building|hq, id/anchor}
var focus: Dictionary = {}
var think := 0.0
var walk_timer := 0.0
var walk_goal := Vector3.INF
## The nest's area (its infected never leave it).
var bounds := Rect2()
## Where a spit or a stomp will land, fixed when the wind-up begins: whoever walks out of it is not hit.
var aims: Array = []
## What it does now (a row of data/combat.json, one of a boss's "turns" or its own), which of them comes next, how far it
## jumps forward at the end of a blow, and how long a leap takes.
var move: Dictionary = {}
var moves: Array = []
var turn := 0
var lunge := 0.0
var flight := 0.0
## Who hit it last ({type, id/anchor} like `focus`) and for how many seconds it still wants to get at them.
var foe: Dictionary = {}
var anger := 0.0
## How near it has come to the one it follows, and for how long it has not come nearer.
var closest := INF
var vain := 0.0
## Somebody it could not get at, and for how many seconds it does not care about them.
var gave_up: Dictionary = {}
var bored := 0.0
## The place in town it goes for, kept while the town and its own square stay the same.
var goal: Dictionary = {}
var goal_key := Vector3i(0, 0, -1)
## A Dragger's hook has it (Guards): it slides to this place and does nothing else (INF = free).
const DRAG_SPEED := 13.0
var dragged := Vector3.INF
## Seconds a howl still drives it on.
var fury := 0.0
## Close blows its stone still takes, and the seconds it stands open once that is broken (sim_crust.gd).
var crust := 0
var open := 0.0
var worn := 0.0 # towards the next one, by towers and blasts
## How often a brood mother has let some out.
var broods := 0
## Whom a charge has run over already (each is hit once).
var ran_over: Array = []
## Goods a looter carries off: good -> units.
var loot: Dictionary = {}
## One of a band (a few that come by now and then), and the seconds until it has enough and walks off.
var band := false
var left := 0.0
## Guards: the squad it is out with (sim_squads, 0 = none) and the fights it came back from (stripes).
var squad := 0
var fights := 0
## Guards that only stay for one attack: "" or "hired" (paid with coins) or "friend" (sent by a village).
var stay := ""
## Guards: the item id of the gun, beyond the valley, and the name shown.
var gun := 0
var away := false
var title := ""
## Guards: the village whose road they keep (sim_roads.gd), "" = the order for all.
var road := ""

func configure(index: int, values: Dictionary, start: Vector3) -> void:
	id = index
	home = start
	position = start
	max_hp = int(values.get("walker_hp", values.get("hp", 40)))
	hp = max_hp
	speed = float(values.get("speed", 2.3))
	reach = float(values.get("reach", 1.25))
	radius = float(values.get("radius", 0.35))
	damage_out = int(values.get("damage", 9))
	crust = int(values.get("crust", 0))

func is_alive() -> bool:
	return hp > 0

func busy() -> bool:
	return state == "windup" or state == "recover"

func damage(amount: int) -> bool:
	if not is_alive() or amount <= 0:
		return false
	hp = maxi(0, hp - amount)
	flash = 0.16
	calm = 0.0
	if hp == 0:
		active = false
		state = "dead"
		route.clear()
	return true

## A hit pushes it back and stops it for a moment. A blow that has begun still lands (step back!), unless the
## hit is a heavy one.
func shove(direction: Vector3, strength: float, seconds: float, heavy: bool) -> void:
	push = Vector3(direction.x, 0, direction.z).normalized() * strength * (0.4 if state == "windup" and not heavy else 1.0)
	if state == "windup":
		if not heavy:
			return
		state = "chase"
		remaining = 0.0
	if steady <= 0.0 or heavy:
		stagger = maxf(stagger, seconds)
		steady = STEADY
	else:
		push *= 0.35

func face(direction: Vector3) -> void:
	var flat := Vector3(direction.x, 0, direction.z)
	if flat.length_squared() > 0.0001:
		facing = flat.normalized()

## Timers and the slide after a hit. True while it can act.
func tick(delta: float) -> bool:
	flash = maxf(0.0, flash - delta)
	calm = minf(calm + delta, 99.0)
	think -= delta
	fury = maxf(0.0, fury - delta)
	anger = maxf(0.0, anger - delta)
	bored = maxf(0.0, bored - delta)
	steady = maxf(0.0, steady - delta)
	open = maxf(0.0, open - delta)
	walk_timer -= delta
	if push.length_squared() > 0.0001:
		position += push * minf(1.0, delta * 9.0)
		push *= maxf(0.0, 1.0 - delta * 9.0)
	if dragged.is_finite():
		position = position.move_toward(Vector3(dragged.x, position.y, dragged.z), DRAG_SPEED * delta)
		route.clear()
		if Vector2(position.x - dragged.x, position.z - dragged.z).length() < 0.05:
			dragged = Vector3.INF
		return false
	if stagger > 0.0:
		stagger = maxf(0.0, stagger - delta)
		return false
	return is_alive()

func walk(delta: float, factor: float = 1.0) -> void:
	var travel := speed * factor * delta
	while not route.is_empty() and travel > 0.00001:
		var offset := Vector3(route[0].x - position.x, 0, route[0].z - position.z)
		var distance := offset.length()
		if distance <= 0.12:
			route.pop_front()
			continue
		face(offset)
		var move := minf(travel, distance)
		position += offset / distance * move
		travel -= move

func step_to(point: Vector3, delta: float, factor: float = 1.0) -> void:
	var offset := Vector3(point.x - position.x, 0, point.z - position.z)
	var distance := offset.length()
	if distance > 0.01:
		face(offset)
		position += offset / distance * minf(distance, speed * factor * delta)

func restore_health(value: int) -> void:
	hp = clampi(value, 0, max_hp)
	if hp == 0:
		state = "dead"
		active = false
