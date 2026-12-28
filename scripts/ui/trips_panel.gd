extends PanelContainer
## The Trips sheet: how many Guards go, the places beyond the valley, and the parts waiting for a machine.
## It draws only sim.trips.view() and knows no rules; every change is one sim command.
signal command(cmd: Dictionary)
signal open_people()
signal open_page(id: String)

const Kit = preload("res://scripts/ui/kit.gd")
const GearPanel = preload("res://scripts/ui/gear_panel.gd")
const STATE_WORDS := {"out": "On the way out", "away": "Away", "home": "Coming home"}

var page: VBoxContainer
## You, Guards, Trips: the same three on the Gear sheet, because the Guards are who goes.
var pages: Dictionary = {}
var bar: ProgressBar
var clock: Label
## How many Guards go (-1: as many as can).
var guards := -1
## Place -> the stage picked on its card; the Guards picked for it (none: the game fills); the open card; and who goes along if they can.
var stages: Dictionary = {}
var crews: Dictionary = {}
var opened := ""
var along := {"engineer": true, "pioneer": true}
const WorldOut = preload("res://scripts/world/world_out.gd")
const HOW := "Guards fetch machine parts nobody can make. Tap Send: the card says before how it ends, and nobody dies"
const HOW_FILLED := "Every place brings its own thing. Open one: the group is filled, tap a Guard to change it. Nobody dies"
const ALONG := {"engineer": ["Engineer along", "Finds more"], "pioneer": ["Pioneer along", "Again after 1 day"]}
var _key := ""

func _init() -> void:
	Kit.bare(self)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var all := Kit.column(self, 8)
	pages = GearPanel.page_tabs(all, func(id: String): open_page.emit(id))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	all.add_child(scroll)
	page = Kit.column(scroll, 8)
	hide()

func chosen(most: int) -> int:
	return most if guards < 0 else mini(guards, most)

func refresh(sim, show_panel: bool) -> void:
	visible = show_panel
	if not show_panel:
		return
	GearPanel.light(pages, "trips", sim)
	var view: Dictionary = sim.trips.view(chosen(sim.trips.most()), stages, along, crews)
	if sim.out.on() and not view["places"].any(func(row): return row["id"] == opened and int(row["missing"]) == 0):
		opened = _first(view["places"])
	var trip: Dictionary = view["trip"]
	if not trip.is_empty() and is_instance_valid(bar):
		bar.value = float(trip["share"])
		clock.text = _clock(int(trip["left"])) if trip["state"] == "away" else ""
	# The bar and the clock move by themselves; everything else only when something changed.
	var still := view.duplicate(true)
	still["trip"].erase("share")
	still["trip"].erase("left")
	still["here"] = [sim.trips.fitted, along, sim.out.on(), opened]
	var key := var_to_str(still)
	if key == _key:
		return
	_key = key
	Kit.clear(page)
	if trip.is_empty():
		var how := Kit.label(page, HOW_FILLED if sim.out.on() else HOW, 15, Kit.QUIET, true)
		how.name = "How"
		if not sim.out.on() or int(view["most"]) == 0:
			_crew(int(view["most"]))
		if sim.out.on():
			_company(view["along"])
	else:
		_running(trip)
	if not view["parts"].is_empty() or not sim.trips.fitted.is_empty():
		_parts(view["parts"], sim.trips.part_rules(), sim)
	for row in view["places"]:
		if trip.is_empty() or row["id"] != trip["place"]:
			_place(row, trip.is_empty(), view if sim.out.on() else {})

static func _clock(seconds: int) -> String:
	return "%d:%02d" % [seconds / 60, seconds % 60]

func _crew(most: int) -> void:
	var row := Kit.row(page)
	row.name = "Crew"
	Kit.picture(row, Kit.texture("swords"), 34)
	Kit.title(row, "Guards", 20)
	Kit.space(row)
	if most == 0:
		Kit.button(row, "Choose Guards", func(): open_people.emit(), true, Kit.texture("users"), 190)
		return
	var n := chosen(most)
	Kit.button(row, "−", func(): guards = maxi(1, n - 1), false, null, 52).disabled = n <= 1
	Kit.title(row, "%d/%d" % [n, most], 20)
	Kit.button(row, "+", func(): guards = mini(most, n + 1), false, null, 52).disabled = n >= most

## Who of the town goes along, one switch each.
func _company(who: Dictionary) -> void:
	var row := Kit.row(page)
	row.name = "Along"
	for job in ALONG:
		var here := str(who[job]) != ""
		var b := Kit.button(row, "%s\n%s" % [ALONG[job][0], ALONG[job][1] if here else "Nobody free"], func():
			along[job] = not along[job]
			_key = "", false, Kit.texture("check") if here and along[job] else null)
		b.name = "Along_" + job
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.disabled = not here
		if here and along[job]:
			Kit.painted(b, Kit.PICKED, Kit.PICKED_EDGE, Kit.GOOD)

func _running(trip: Dictionary) -> void:
	var c := Kit.card(page)
	c.get_parent().name = "Running"
	var row := Kit.row(c)
	Kit.picture(row, Kit.texture(str(trip["icon"])), 36)
	Kit.title(row, str(trip["name"]) + (" · stage %d" % (int(trip["stage"]) + 1) if int(trip["stage"]) > 0 else ""), 20)
	Kit.space(row)
	Kit.amount(row, Kit.texture("swords"), str(trip["guards"]))
	if int(trip["people"]) > 0:
		Kit.amount(row, Kit.texture("users"), str(trip["people"]))
	var line := Kit.row(c)
	Kit.label(line, STATE_WORDS[trip["state"]], 16, Kit.GOOD)
	clock = Kit.label(line, "", 16)
	Kit.space(line)
	bar = ProgressBar.new()
	bar.max_value = 1.0
	bar.value = float(trip["share"])
	bar.show_percentage = false
	Kit.bar_look(bar, Kit.FINE_FILL)
	bar.custom_minimum_size = Vector2(0, 16)
	c.add_child(bar)
	if trip["state"] == "out":
		Kit.button(c, "Call back", func(): command.emit({"cmd": "trips", "action": "back"}), false, Kit.texture("undo-2"))

func _parts(parts: Dictionary, rules: Dictionary, sim) -> void:
	var c := Kit.card(page, 6)
	c.get_parent().name = "Parts"
	for id in parts:
		var row := Kit.row(c)
		Kit.picture(row, Kit.texture(str(rules[id]["icon"])), 30, Kit.TITLE)
		Kit.label(row, "%s ×%d" % [rules[id]["name"], int(parts[id])], 17)
		Kit.label(row, str(rules[id]["text"]), 15, Kit.QUIET, true).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if int(parts[id]) >= 2 and sim.trips.next_tier(id) != "":
			Kit.button(row, "Join 2", func(): command.emit({"cmd": "trips", "action": "join", "part": id}), false, Kit.texture("hammer"), 124).name = "Join_" + str(id)
	Kit.label(c, "They find a place by themselves (People, By itself)" if sim.chores.does("parts") else "Tap a machine or a tower to fit one", 15, Kit.GOOD, true)
	# The two places that are no building: the wagons and your weapon.
	for spot in [["wagon", "truck", "Trade wagons", "motor"], ["gun", "sword", "Your weapon", "gauge"]]:
		var here := str(sim.trips.fitted.get(spot[0], ""))
		var free: Array = parts.keys().filter(func(id): return sim.trips.base_of(id) == spot[3])
		if here == "" and free.is_empty():
			continue
		var row := Kit.row(c)
		row.name = "Spot_" + str(spot[0])
		Kit.picture(row, Kit.texture(str(spot[1])), 30)
		var best: String = here if here != "" else free.reduce(func(a, b): return a if sim.trips.tier_of(a) >= sim.trips.tier_of(b) else b)
		Kit.label(row, "%s: %s" % [spot[2], "%s, %s" % [rules[here]["name"], sim.trips.does(spot[0], here).to_lower()] if here != "" else sim.trips.does(spot[0], best).to_lower() + " with a " + str(rules[best]["name"])], 15, Kit.TEXT, true).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		Kit.button(row, "Take out" if here != "" else "Fit", func(): command.emit({"cmd": "trips", "action": "fit", "station": spot[0], "part": "" if here != "" else best}), false, null, 110).name = "Fit"
	if not sim.trips.fitted.is_empty():
		var counts := {}
		for spot in sim.trips.fitted:
			var what := "%s in %s" % [rules[sim.trips.fitted[spot]]["name"], WorldOut.spot_name(sim, spot)]
			if spot != "wagon" and spot != "gun":
				counts[what] = int(counts.get(what, 0)) + 1
		if not counts.is_empty():
			Kit.label(c, " · ".join(counts.keys().map(func(k): return k if counts[k] == 1 else "%s ×%d" % [k, counts[k]])), 15, Kit.QUIET, true).name = "Fitted"

## The first that can be sent to, else the first that is known.
static func _first(places: Array) -> String:
	for row in places:
		if row["problem"] == "" and row["guess"]["won"]:
			return row["id"]
	return places[0]["id"] if not places.is_empty() else ""

## The dangers of a place, each with a tick or the kind of Guard it wants.
func _dangers(parent: Control, row: Dictionary) -> void:
	var line := Kit.flow(parent, 14)
	line.name = "Dangers"
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for danger in row["dangers"]:
		var one := Kit.amount(line, Kit.texture(str(danger["icon"])), str(danger["name"]), Kit.TEXT, 15, 24)
		if danger["handled"]:
			Kit.picture(one, Kit.texture("check"), 20, Kit.GOOD).name = "Handled"
		else:
			Kit.label(one, str(danger["who"]), 15, Kit.WARN).name = "Wants"

## Everybody who can go, those of the group marked: a tap takes one in or out.
func _group(parent: Control, row: Dictionary, view: Dictionary) -> void:
	var id := str(row["id"])
	var crew: Array = row["crew"]
	var head := Kit.row(parent)
	Kit.label(head, "Group", 17)
	Kit.label(head, "%d of %d" % [crew.size(), int(view["room"])], 15, Kit.QUIET)
	Kit.space(head)
	Kit.amount(head, Kit.texture("swords"), "%d against %d" % [int(row["guess"]["group"]), int(row["guess"]["points"])], Kit.TEXT, 15, 22)
	var tiles := Kit.flow(parent, 6)
	tiles.name = "Group"
	for g in view["guards"]:
		var gid := int(g["id"])
		var goes: bool = crew.has(gid)
		var b := Kit.tile(tiles, Kit.texture(str(g["icon"])), "%s %d" % [g["kind"], int(g["worth"])], goes, func():
			var now: Array = crew.duplicate()
			if goes:
				now.erase(gid)
			else:
				now.append(gid)
			crews[id] = now
			_key = "")
		b.name = "Goes_%d" % gid
		b.disabled = not goes and crew.size() >= int(view["room"])
		if int(g["stripes"]) > 0:
			b.custom_minimum_size.y = 90
			var stars := Kit.row(b.get_child(0), 0)
			stars.alignment = BoxContainer.ALIGNMENT_CENTER
			for i in int(g["stripes"]):
				Kit.picture(stars, Kit.texture("star"), 15)

## `all`: the whole view where the game fills the group and only one card is open, else empty.
func _place(row: Dictionary, free: bool, all: Dictionary) -> void:
	var c := Kit.card(page)
	c.get_parent().name = "Place_" + str(row["id"])
	var locked := int(row["missing"]) > 0
	var head := Kit.row(c)
	Kit.picture(head, Kit.texture("lock" if locked else str(row["icon"])), 40)
	Kit.title(head, str(row["name"]), 20, Kit.QUIET if locked else Kit.TITLE)
	Kit.space(head)
	Kit.amount(head, Kit.texture("swords"), str(row["guess"]["points"])).tooltip_text = "Danger"
	Kit.amount(head, Kit.texture("clock"), _clock(int(row["seconds"])))
	var gain := Kit.flow(c, 14)
	gain.name = "Find"
	for part in row["find"]:
		var one := Kit.amount(gain, Kit.good_texture(row["things"][part]["good"]) if row["things"][part].has("good") else Kit.texture(str(row["things"][part]["icon"])), "%d %s" % [int(row["find"][part]), row["things"][part]["name"]], Kit.QUIET if locked else Kit.GOOD, 17, 24, Kit.QUIET if locked else Kit.TITLE)
		one.tooltip_text = str(row["things"][part]["text"])
	Kit.coins(gain, str(row["coins"]))
	if locked:
		Kit.label(c, "Clear %d more nest%s." % [int(row["missing"]), "" if int(row["missing"]) == 1 else "s"], 15, Kit.QUIET, true)
		return
	if not all.is_empty():
		var line := Kit.row(c)
		_dangers(line, row)
		if row["id"] != opened:
			Kit.button(line, "Open", func():
				opened = str(row["id"])
				_key = "", false, null, 90).name = "Open"
			return
		Kit.label(c, "All handled: half as much again. A Guard with 3 stripes handles any one", 15, Kit.QUIET, true)
	if int(row["open"]) > 0:
		var pick := Kit.row(c)
		pick.name = "Stage"
		var at := int(row["stage"])
		Kit.label(pick, "Stage", 17)
		Kit.label(pick, "Deeper: stronger, brings more", 15, Kit.QUIET, true).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var less := Kit.button(pick, "−", func(): _to_stage(str(row["id"]), at - 1), false, null, 52)
		less.name = "Less"
		less.disabled = at <= 0
		Kit.title(pick, "%d/%d" % [at + 1, int(row["open"]) + 1], 20)
		var deeper := Kit.button(pick, "+", func(): _to_stage(str(row["id"]), at + 1), false, null, 52)
		deeper.name = "More"
		deeper.disabled = at >= int(row["open"])
	var pack := Kit.flow(c, 12)
	pack.name = "Pack"
	Kit.picture(pack, Kit.texture("backpack"), 28)
	for p in row["pack"]:
		var short := int(p["have"]) < int(p["need"])
		Kit.good_amount(pack, str(p["good"]), "%d/%d" % [int(p["have"]), int(p["need"])] if short else str(p["need"]), Kit.WARN if short else Kit.TEXT)
	if not free:
		return
	if not all.is_empty() and not all["guards"].is_empty():
		_group(c, row, all)
	var foot := Kit.row(c)
	var guess: Dictionary = row["guess"]
	if int(guess["group"]) > 0 and int(row["rest"]) == 0:
		var words := "Safe"
		var color := Kit.GOOD
		if not guess["won"]:
			words = "Too weak: danger −%d" % int(guess["group"])
			color = Kit.WARN
		elif int(guess["hurt"]) > 0:
			words = "%d hurt" % int(guess["hurt"])
			color = Kit.HEART
		Kit.label(foot, words, 17, color).name = "Result"
	Kit.space(foot)
	var problem := str(row["problem"])
	var go := Kit.button(foot, "Send" if problem == "" else problem.trim_suffix("."), func():
		crews.clear()
		command.emit({"cmd": "trips", "action": "send", "place": row["id"], "guards": chosen(int(_most())), "stage": int(row["stage"]), "along": along.duplicate(), "crew": [] if all.is_empty() else row["crew"]}), problem == "" and bool(guess["won"]), null, 170)
	go.name = "Send"
	go.disabled = problem != ""

func _to_stage(id: String, stage: int) -> void:
	stages[id] = stage
	crews.erase(id) # another stage, another group
	_key = ""

var most_now: Callable
func _most() -> int:
	return int(most_now.call()) if most_now.is_valid() else 0
