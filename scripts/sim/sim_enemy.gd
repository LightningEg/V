extends RefCounted
## Headless nest infected. Stage 2 (one combat): the infected are calm on every difficulty; they
## only stand in their nest and lose hp during a clearing (sim_clearing). Plain state, no hit logic.
var id := 0
var position := Vector3.ZERO
var home := Vector3.ZERO
var hp := 40
var max_hp := 40
var state := "idle"
var remaining := 0.0
var active := false
var flash := 0.0
var stagger := 0.0
## The nest's area (the infected never leave it).
var bounds := Rect2()

func configure(index: int, values: Dictionary, start: Vector3) -> void:
	id = index
	home = start
	position = home
	max_hp = int(values["walker_hp"])
	hp = max_hp

func is_alive() -> bool:
	return hp > 0

## Views only: an infected in a clearing shows as fighting, otherwise idle.
func set_engaged(value: bool) -> void:
	active = value and is_alive()
	state = "dead" if not is_alive() else ("chase" if active else "idle")
	remaining = 0.0

func returning() -> bool:
	return false

func return_step(delta: float) -> void:
	flash = maxf(0.0, flash - delta)

func damage(amount: int) -> bool:
	if not is_alive() or amount <= 0:
		return false
	hp = maxi(0, hp - amount)
	flash = 0.16
	if not is_alive():
		active = false
		state = "dead"
	return true

func restore_health(value: int) -> void:
	hp = clampi(value, 0, max_hp)
	if hp == 0:
		state = "dead"
		active = false
