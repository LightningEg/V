extends SceneTree
## Audit capture (2026-12-17 audit, logs/14): a fresh game, then the reference bot plays while this
## captures 540x960 screenshots at set minutes. Views are rebuilt through save -> load, so shots can
## show the "Session restored" toast. Not a gate suite. Run (needs xvfb):
##   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a -s "-screen 0 1280x1280x24" "$GODOT" --path . --audio-driver Dummy \
##     --rendering-method gl_compatibility --script res://tests/audit/audit_play.gd -- --no-autosave [--out=DIR] [--autostaff]
const MAIN=preload("res://scenes/main.tscn")
const Save=preload("res://scripts/core/session_save.gd")
const Bot=preload("res://scripts/tools/reference_bot.gd")
const SAVE:="user://audit-play.dat"
var OUT:=ProjectSettings.globalize_path("res://screenshots/audit/")
var world
var bot
var mode:="legacy"
var autostaff:=false

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mode="):
			mode=a.substr(7)
		if a=="--autostaff":
			autostaff=true
		if a.begins_with("--out="):
			OUT=a.substr(6).trim_suffix("/")+"/"
	call_deferred("_run")

func frames(n: int) -> void:
	for i in range(n):
		await process_frame
	await RenderingServer.frame_post_draw

func shot(label: String) -> void:
	await frames(4)
	var img:=root.get_texture().get_image()
	img.save_png(OUT+label+".png")
	print("SHOT ",label)

func state_line() -> String:
	var sim=world.sim
	var stock:Dictionary=sim.inventory.stock_snapshot()
	var parts:=[]
	for k in stock:
		if int(stock[k])>0:
			parts.append("%s %d" % [k,int(stock[k])])
	return "t=%.1f min day %d tier %s people %d houses %d stations %d owned %d coins %s | %s" % [sim.clock.seconds()/60.0, sim.clock.day_index(), sim.housing.settlement_tier, sim.workers.size(), sim.housing.house_ids().size(), sim.station_ids().size(), sim.settlement.owned.size(), str(sim.neighbors.coins if "coins" in sim.neighbors else "?"), ", ".join(parts)]

func play_minutes(m: float) -> void:
	var sim=world.sim
	var steps:=int(m*60.0/sim.fixed_step)
	for i in range(steps):
		bot.act(world.sim)
		world.sim.step()
		if i%50==0:
			world._apply_sim_events()
	world._apply_sim_events()

func refresh_views() -> void:
	world.save_checkpoint(SAVE)
	world.load_checkpoint(SAVE)
	if world.paused_game:
		world.toggle_pause()
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	# Let walkers interpolate a little at 1x so people are not stacked.
	for i in range(20):
		world.sim.advance(0.1,1)
		world._apply_sim_events()
		for r in world.recruits:
			r._sync()
		world.player.sync_view(world.sim.step_progress_seconds())
		await process_frame

func sheet(tab: String, label: String) -> void:
	world.set_management(true, tab)
	world.hud.management_tab=tab
	world._update_hud()
	await shot(label)
	world.set_management(false)
	world._update_hud()

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	Save.clear(SAVE)
	root.size=Vector2i(540,960)
	world=MAIN.instantiate()
	world.save_path=SAVE
	root.add_child(world)
	world.autosave_enabled=false
	await frames(10)
	print("autostaff at boot: ", world.sim.autostaff.enabled if "enabled" in world.sim.autostaff else "?")
	await shot("00-first-launch")
	world.close_guide()
	await frames(4)
	await shot("01-start-hud")
	if not autostaff:
		world.sim.autostaff.set_enabled(false)
	bot=Bot.new()
	bot.mode=mode
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	var marks:=[2,5,10,15,20,30,45,60,90,120]
	var done:=0.0
	for m in marks:
		await play_minutes(m-done)
		done=m
		await refresh_views()
		print("STATE ",state_line())
		await shot("m%03d-world" % m)
		if m in [10,30,60,120]:
			world.set_overview(true)
			await frames(6)
			await shot("m%03d-overview" % m)
			world.set_overview(false)
		if m in [20,60,120]:
			await sheet("valley","m%03d-valley" % m)
			await sheet("market","m%03d-market" % m)
			await sheet("army","m%03d-army" % m)
			await sheet("explore","m%03d-explore" % m)
			await sheet("faction","m%03d-people" % m)
			await sheet("facts","m%03d-facts" % m)
			await sheet("build","m%03d-build" % m)
			await sheet("routes","m%03d-trade" % m)
	print("BOT LOG:")
	for line in bot.log:
		print("  ",line)
	print("REPORT ",bot.report)
	quit(0)
