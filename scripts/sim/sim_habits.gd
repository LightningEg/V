extends RefCounted
## EVERY WEAPON HAS ITS OWN WAY (owner, 2026-12-29: "They all feel the same, aoe but dmg is with timer as the only
## tradeoff"). What each one wants from the hero is where to stand and whom to strike, not only how long to wait
## (combat.json, weapons, "habit"):
##   cuts   Machete: stay on one, every further cut goes deeper (`more` each, `most` in all, gone after `keep` seconds)
##   tip    Spear: hard at the tip (from `far` metres on), weak when they are upon you (nearer than `near`)
##   heavy  War hammer: strikes all around and knocks them off their feet for `stun` seconds; you hardly walk meanwhile
##   close  Shotgun: `best` right in front, `least` at the end of its reach
##   run    Rifle: one target, and you walk at full speed while you shoot
##   still  Long rifle: harder after you stood still for `after` seconds, weaker on the move
## "walk" of a weapon: the part of your speed that is left while you strike. Only for the hero: Guards and towers, and so
## the attacks on the town, are as they were.
const KINDS := ["cuts", "tip", "heavy", "close", "run", "still", "area"]
var _on: WeakRef
var cuts := 0
var _left := 0.0
var still := 0.0
var _at := Vector3.INF

func reset() -> void:
	_on = null
	cuts = 0
	still = 0.0

func step(delta: float, at: Vector3) -> void:
	still = still + delta if _at.is_finite() and at.distance_squared_to(_at) < 0.0004 else 0.0
	_at = at
	if cuts > 0:
		_left -= delta
		if _left <= 0.0:
			cuts = 0

## How many times its harm this blow of the hero does to `e`. `gap`: metres between the two bodies.
func part(e, target, weapon: Dictionary, gap: float) -> float:
	var h: Dictionary = weapon.get("habit", {})
	match str(h.get("kind", "")):
		"cuts":
			return 1.0 + minf(float(h["most"]), float(h["more"]) * cuts) if e == target and _on != null and _on.get_ref() == e else 1.0
		"tip":
			return float(h["best"]) if gap >= float(h["far"]) else (float(h["least"]) if gap < float(h["near"]) else 1.0)
		"close":
			return lerpf(float(h["best"]), float(h["least"]), clampf((gap - 0.6) / maxf(0.1, float(weapon["reach"]) - 0.6), 0.0, 1.0))
		"still":
			return float(h["best"]) if still >= float(h["after"]) else float(h["least"])
	return 1.0

## After the blow: a cut is remembered.
func struck(target, weapon: Dictionary) -> void:
	var h: Dictionary = weapon.get("habit", {})
	if str(h.get("kind", "")) != "cuts" or target == null:
		cuts = 0
		return
	if _on == null or _on.get_ref() != target:
		_on = weakref(target)
		cuts = 0
	cuts += 1
	_left = float(h["keep"])

static func problem(w: Dictionary) -> String:
	if w.has("walk") and (not (w["walk"] is float or w["walk"] is int) or float(w["walk"]) < 0.2 or float(w["walk"]) > 1.0):
		return "walk: 0.2-1"
	if not w.has("habit"):
		return ""
	var h: Variant = w["habit"]
	if not h is Dictionary or not h.get("kind") in KINDS or str(h.get("text", "")) == "":
		return "habit: a known kind and a text"
	var needs: Array = {"cuts": ["more", "most", "keep"], "tip": ["best", "least", "far", "near"], "heavy": ["stun"], "close": ["best", "least"], "run": ["quick"], "area": [], "still": ["best", "least", "after"]}[h["kind"]]
	for key in needs:
		if not (h.get(key) is float or h.get(key) is int) or float(h[key]) < 0.0 or float(h[key]) > 6.0 or key == "least" and float(h[key]) < 0.3:
			return "habit.%s" % key
	return ""
