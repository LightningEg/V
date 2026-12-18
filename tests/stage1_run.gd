extends SceneTree
## Stage 1 acceptance (logs/14_AUDIT_AND_GAMEPLAN.md §5, "The town runs itself"): seeds 1-3 × the counts
## and the Balance-for-me bots, 40 simulated minutes each. Done when every run reaches Settlers within
## 25 minutes, the hero carries under 30% of the goods brought in, and workers are idle under 50% of
## their time. Idle is people-weighted over the LAST in-game day (bot.snapshot "idle": the mean of each
## healthy person's waiting share of that day's activity, where a Maker at a station that makes nothing,
## for no input, target met or output full, is waiting). The whole-run idle and both per-job splits are
## printed beside it. Its own flag: tests/run_gate.sh --accept (it fails by design until Stage 1 is met, so
## it is kept out of --long). A miss is recorded as a question for the owner, not retuned here.
## Settlers minutes: the sim evaluates the tier at dawn (every 2 min) and on a completed building or an
## arrival, so the minutes are mostly even; the bot reads the tier every step (see bot.snapshot).
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Config = preload("res://scripts/core/balance_config.gd")
const Bot = preload("res://scripts/tools/reference_bot.gd")
const MINUTES := 40
const SETTLERS_BY := 25.0
const HERO_SHARE_BELOW := 0.30
const IDLE_BELOW := 0.50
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

func play(seed_value: int, mode: String) -> Dictionary:
	var sim := SimWorld.new()
	sim.setup(Config.load_data(), seed_value)
	for i in range(3):
		sim.add_resource_node("wood_%d" % i, "wood", Vector3(-11 + i * 1.35, 0, 2))
		sim.add_resource_node("scrap_%d" % i, "scrap", Vector3(10 + i * 1.35, 0, -1))
		sim.add_resource_node("food_%d" % i, "food", Vector3(-11 + i * 1.35, 0, -6))
	var bot = Bot.new()
	bot.mode = mode
	for i in range(roundi(MINUTES * 60.0 / sim.fixed_step)):
		bot.act(sim)
		sim.step()
		sim.drain_events()
	return bot.snapshot(sim)

func _run() -> void:
	var rows: Array = []
	for mode in ["counts", "balance"]:
		for seed_value in [1, 2, 3]:
			var s := play(seed_value, mode)
			s["seed"] = seed_value
			rows.append(s)
			print("seed %d %s" % [seed_value, Bot.snapshot_text(s)])
	print("")
	print("| mode | seed | first claim | Settlers | hero carry | idle last day | idle whole run | people | tier |")
	print("|---|---|---|---|---|---|---|---|---|")
	for s in rows:
		print("| %s | %d | %s | %s | %d%% | %d%% | %d%% | %d | %s |" % [s["mode"], int(s["seed"]), Bot.minute_text(s["first_claim"]), Bot.minute_text(s["settlers"]), roundi(float(s["hero_share"]) * 100.0), roundi(float(s["idle"]) * 100.0), roundi(float(s["idle_run"]) * 100.0), int(s["people"]), s["tier"]])
	print("")
	print("Idle per job (last in-game day | whole run):")
	print("| mode | seed | job | people | idle last day | top reason | idle whole run | person-min |")
	print("|---|---|---|---|---|---|---|---|")
	for s in rows:
		var jobs: Array = []
		for job in s["idle_by_job"]:
			jobs.append(job)
		for job in s["idle_by_job_run"]:
			if not jobs.has(job):
				jobs.append(job)
		for job in jobs:
			var day: Dictionary = s["idle_by_job"].get(job, {})
			var run: Dictionary = s["idle_by_job_run"].get(job, {})
			print("| %s | %d | %s | %d | %s | %s | %s | %.0f |" % [s["mode"], int(s["seed"]), job, int(day.get("people", 0)), "-" if day.is_empty() else "%d%%" % roundi(float(day["idle"]) * 100.0), str(day.get("why", "-")), "-" if run.is_empty() else "%d%%" % roundi(float(run["idle"]) * 100.0), float(run.get("person_minutes", 0.0))])
	print("")
	for s in rows:
		var tag := "seed %d %s" % [int(s["seed"]), s["mode"]]
		check(float(s["settlers"]) >= 0.0 and float(s["settlers"]) <= SETTLERS_BY, "%s: Settlers by %.0f min (%s)" % [tag, SETTLERS_BY, Bot.minute_text(s["settlers"])])
		check(float(s["hero_share"]) < HERO_SHARE_BELOW, "%s: hero carry under %d%% (%d%%)" % [tag, roundi(HERO_SHARE_BELOW * 100.0), roundi(float(s["hero_share"]) * 100.0)])
		check(float(s["idle"]) < IDLE_BELOW, "%s: worker idle (people-weighted, last in-game day) under %d%% (%d%%)" % [tag, roundi(IDLE_BELOW * 100.0), roundi(float(s["idle"]) * 100.0)])
	print("Stage 1 acceptance run: %d/%d checks passed" % [n - fail, n])
	quit(0 if fail == 0 else 1)
