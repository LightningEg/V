extends SceneTree
## Pictures of every screen, from one town, for looking at the UI. Not a gate suite.
##   1) headless:  --script res://tests/audit/ui_tour.gd -- make minutes=14      plays a town and saves it
##   2) with xvfb: --script res://tests/audit/ui_tour.gd -- shoot tag=before [part=hud|sheets|cards|pops|place|start] [text=130] [size=540x960]
## Pictures land in res://screenshots/tour/<tag>-<name>.png.
const MAIN = preload("res://scenes/main.tscn")
const Save = preload("res://scripts/core/session_save.gd")
const Bot = preload("res://scripts/tools/reference_bot.gd")
const Orders = preload("res://scripts/tools/bot_orders.gd")
const Defence = preload("res://scripts/tools/bot_defence.gd")
const TOWN := "user://ui-tour-town.dat"
const PLAY := "user://ui-tour-play-%s.dat"
var world
var tag := "ui"
var part := ""
var text := 100
var minutes := 14.0
var screen := Vector2i(540, 960)
var make := false

func _initialize() -> void:
	call_deferred("_run")

func frames(k: int) -> void:
	for i in k:
		await process_frame

func shot(label: String) -> void:
	await frames(6)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://screenshots/tour/%s-%s.png" % [tag, label])
	print("SHOT ", label)

func _run() -> void:
	for a in OS.get_cmdline_user_args():
		match a.get_slice("=", 0):
			"make": make = true
			"minutes": minutes = float(a.get_slice("=", 1))
			"tag": tag = a.get_slice("=", 1)
			"part": part = a.get_slice("=", 1)
			"text": text = int(a.get_slice("=", 1))
			"size": screen = Vector2i(int(a.get_slice("=", 1).get_slice("x", 0)), int(a.get_slice("x", 1)))
	var path := TOWN if make else PLAY % (tag + part)
	Save.clear(path)
	world = MAIN.instantiate()
	world.save_path = path
	root.size = screen
	root.add_child(world)
	world.autosave_enabled = false
	world.close_guide()
	await frames(5)
	if make:
		_play()
		print("SAVED ", world.save_checkpoint(TOWN))
		quit()
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://screenshots/tour"))
	if part in ["", "start"]:
		await _start()
	if part != "start":
		print("LOADED ", world.load_checkpoint(TOWN))
		if world.paused_game:
			world.toggle_pause()
		world.display_profile.text_scale = text
		world.apply_text_size()
		await frames(30)
	for p in ["hud", "sheets", "sheets2", "cards", "pops", "place"]:
		if part in ["", p]:
			await call("_" + p)
	Save.clear(path)
	quit()

func _play() -> void:
	var sim = world.sim
	sim.raids.enable()
	var bot = Bot.new()
	bot.mode = "trade"
	bot.orders = Orders.new(bot)
	bot.defence = Defence.new(bot)
	bot.defence.spends = true
	bot.defence.fights = true
	for i in int(minutes * 60.0 / sim.fixed_step):
		bot.act(sim)
		sim.step()
		if i % 50 == 0:
			world._apply_sim_events()
	world._apply_sim_events()

func _start() -> void:
	await shot("start-first-minute")
	world.open_guide(true)
	await shot("start-guide")
	world.close_guide()
	world.show_title(true)
	await frames(10)
	await shot("start-title")
	for b in world.title_page.find_children("*", "Button", true, false):
		if b.text == "Settings":
			b.pressed.emit()
	await shot("start-title-settings")
	world.close_title()

func _hud() -> void:
	await shot("hud-town")
	world.inventory.accept_cargo({"wood": 4, "scrap": 3, "food": 2})
	await shot("hud-bag")
	world.toggle_pause()
	await shot("hud-paused")
	world.toggle_pause()
	world.notice = "Storage is full: goods wait outside"
	await frames(20)
	await shot("hud-toast")
	world.hud.map_requested.emit()
	await frames(30)
	await shot("hud-map")
	world.selection = {"type": "section", "id": Vector2i(2, 1)}
	world._refresh_selection()
	await frames(10)
	await shot("hud-map-land")
	world.close_card()
	world.hud.map_requested.emit()

func _sheets() -> void:
	await _tabs(["faction", "build", "routes"])

func _sheets2() -> void:
	await _tabs(["skills", "facts", "gear", "trips"])
	world.set_management(true, "gear")
	world.gear_panel.show_guards()
	await frames(20)
	await shot("sheet-guards")
	world.set_management(false)

func _tabs(keys: Array) -> void:
	for key in keys:
		world.set_management(true, key)
		await frames(20)
		await shot("sheet-" + key)
		if key == "build":
			for v in ["homes", "defence", "make", "store", "trade"]:
				world.strategy_panel._show_view(v)
				await frames(10)
				await shot("sheet-build-" + v)
		if key == "facts":
			for i in range(1, world.facts_panel.MODES.size()):
				world.facts_panel.set_mode(i)
				await frames(10)
				await shot("sheet-facts-%d" % i)
			world.facts_panel.set_mode(0)
	world.set_management(false)

func _cards() -> void:
	var seen := {}
	for i in world.settlement.buildings.size():
		var b: Dictionary = world.settlement.buildings[i]
		if seen.has(b["kind"]):
			continue
		seen[b["kind"]] = true
		world.selection = {"type": "building", "id": i}
		world._refresh_selection()
		await frames(8)
		await shot("card-" + str(b["kind"]))
	world.selection = {"type": "nest", "id": int(world.sim.nests.nests[0]["id"])}
	world._refresh_selection()
	await shot("card-nest")
	world.selection = {"type": "person", "id": 0}
	world._refresh_selection()
	await shot("card-person")
	world.selection = {}
	world._refresh_selection()

func _pops() -> void:
	world.hud.toggle_menu()
	await shot("pop-menu")
	world.hud._show_menu_page("settings")
	await shot("pop-settings")
	world.hud._open_page("clock")
	await shot("pop-clock")
	world.hud._open_page("attack")
	await shot("pop-attack")
	world.hud.open_inventory("stock")
	await shot("pop-stock")
	world.hud.open_inventory("stock", "wood")
	await shot("pop-stock-good")
	world.hud.close_menu()
	world.open_guide()
	await shot("pop-help")
	for page in [["buildings", ""], ["goods", ""], ["building", "camp"], ["building", "kiln"], ["good", "bricks"], ["good", "wood"]]:
		world.guide.turn_to(page[0], page[1])
		await shot("look-%s-%s" % page)
	world.close_guide()
	world.world_hq.ask_restart()
	await shot("pop-ask")

func _place() -> void:
	for kind in ["sawmill", "wall"]:
		world.begin_build_mode(kind)
		await frames(30)
		await shot("place-" + kind)
		world.cancel_build_mode()
