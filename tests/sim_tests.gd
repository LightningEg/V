extends SceneTree
## Milestone A: headless simulation core (clock, difficulty, fixed step, determinism).
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Clock = preload("res://scripts/sim/sim_clock.gd")
const Config = preload("res://scripts/core/balance_config.gd")
var n := 0
var fail := 0
func _initialize() -> void:
	call_deferred("_run")
func check(ok: bool, caption: String) -> void:
	n += 1
	if ok:
		print("PASS: ", caption)
	else:
		fail += 1
		printerr("FAIL: ", caption)
func make(seed_value: int = 7) -> SimWorld:
	var sim := SimWorld.new()
	sim.setup(Config.load_data(), seed_value)
	return sim
func _run() -> void:
	var cfg := Config.load_data()
	check(Config.validate_clock(cfg["clock"]).is_empty(), "shipped clock config validates")
	var bad: Dictionary = cfg["clock"].duplicate(true)
	bad["fixed_step"] = 0.7
	check(not Config.validate_clock(bad).is_empty(), "fixed step above 0.25 rejected")
	bad = cfg["clock"].duplicate(true)
	bad["fixed_step"] = 0.07
	check(not Config.validate_clock(bad).is_empty(), "step that does not divide a day rejected")
	bad = cfg["clock"].duplicate(true)
	bad["default_difficulty"] = "nightmare"
	check(not Config.validate_clock(bad).is_empty(), "unknown default difficulty rejected")
	bad = cfg["clock"].duplicate(true)
	bad["speeds"] = [2, 4]
	check(not Config.validate_clock(bad).is_empty(), "speed table must start at 1x")
	var sim := make()
	check(sim.difficulty == "relaxed", "difficulty defaults to relaxed")
	check(sim.set_difficulty("challenge") and sim.difficulty == "challenge" and not sim.set_difficulty("x") and sim.difficulty == "challenge", "difficulty setter validates")
	var d: Dictionary = sim.clock.describe()
	check(d["tick"] == 0 and d["day"] == 1 and d["season"] == "spring" and d["year"] == 1, "calendar starts on spring day 1 of year 1")
	var per_day: int = sim.clock.ticks_per_day
	for i in range(per_day):
		sim.step()
	check(sim.clock.describe()["day"] == 2, "one day of ticks advances the day")
	var per_season: int = per_day * sim.clock.days_per_season
	var clock := Clock.new()
	clock.configure(cfg["clock"])
	clock.advance(per_season)
	check(clock.season() == "summer", "season rolls over after days_per_season days")
	clock.advance(per_season * 3)
	check(clock.season() == "spring" and clock.year() == 1, "year rolls over after all seasons")
	check(clock.restore(clock.snapshot()) and not clock.restore({"ticks": -1}) and not clock.restore({"ticks": 1.5}), "clock restore validates")
	var frame := make()
	var ran := frame.advance(0.35, 1)
	check(ran == 3 and frame.steps_run == 3, "0.35s at 1x runs three whole fixed steps")
	ran = frame.advance(0.05, 1)
	check(ran == 1, "fractional remainder carries between frames")
	ran = frame.advance(1.0, 16)
	check(ran == frame.config["clock"]["max_steps_per_frame"], "16x frame is capped by the per-frame step budget")
	check(frame.advance(0.0, 16) == 0, "backlog dropped after a capped frame")
	print("Sim core: ", n - fail, "/", n)
	quit(0 if fail == 0 else 1)
