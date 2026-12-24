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
	var view: Dictionary = sim.trips.view(chosen(sim.trips.most()))
	var trip: Dictionary = view["trip"]
	if not trip.is_empty() and is_instance_valid(bar):
		bar.value = float(trip["share"])
		clock.text = _clock(int(trip["left"])) if trip["state"] == "away" else ""
	# The bar and the clock move by themselves; everything else only when something changed.
	var still := view.duplicate(true)
	still["trip"].erase("share")
	still["trip"].erase("left")
	var key := var_to_str(still)
	if key == _key:
		return
	_key = key
	Kit.clear(page)
	if trip.is_empty():
		_crew(int(view["most"]))
	else:
		_running(trip)
	if not view["parts"].is_empty():
		_parts(view["parts"], sim.trips.part_rules())
	for row in view["places"]:
		if trip.is_empty() or row["id"] != trip["place"]:
			_place(row, sim.trips.part_rules(), trip.is_empty())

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

func _running(trip: Dictionary) -> void:
	var c := Kit.card(page)
	c.get_parent().name = "Running"
	var row := Kit.row(c)
	Kit.picture(row, Kit.texture(str(trip["icon"])), 36)
	Kit.title(row, str(trip["name"]), 20)
	Kit.space(row)
	Kit.amount(row, Kit.texture("swords"), str(trip["guards"]))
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

func _parts(parts: Dictionary, rules: Dictionary) -> void:
	var c := Kit.card(page, 6)
	c.get_parent().name = "Parts"
	for id in parts:
		var row := Kit.row(c)
		Kit.picture(row, Kit.texture(str(rules[id]["icon"])), 30, Kit.TITLE)
		Kit.label(row, "%s ×%d" % [rules[id]["name"], int(parts[id])], 17)
		Kit.label(row, str(rules[id]["text"]), 15, Kit.QUIET, true)
	Kit.label(c, "Tap a machine to fit one.", 15, Kit.GOOD, true)

func _place(row: Dictionary, rules: Dictionary, free: bool) -> void:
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
		var one := Kit.amount(gain, Kit.texture(str(rules[part]["icon"])), "%d %s" % [int(row["find"][part]), rules[part]["name"]], Kit.QUIET if locked else Kit.GOOD, 17, 24, Kit.QUIET if locked else Kit.TITLE)
		one.tooltip_text = str(rules[part]["text"])
	Kit.coins(gain, str(row["coins"]))
	if locked:
		Kit.label(c, "Clear %d more nest%s." % [int(row["missing"]), "" if int(row["missing"]) == 1 else "s"], 15, Kit.QUIET, true)
		return
	var pack := Kit.flow(c, 12)
	pack.name = "Pack"
	Kit.picture(pack, Kit.texture("backpack"), 28)
	for p in row["pack"]:
		var short := int(p["have"]) < int(p["need"])
		Kit.good_amount(pack, str(p["good"]), "%d/%d" % [int(p["have"]), int(p["need"])] if short else str(p["need"]), Kit.WARN if short else Kit.TEXT)
	if not free:
		return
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
	var go := Kit.button(foot, "Send" if problem == "" else problem.trim_suffix("."), func(): command.emit({"cmd": "trips", "action": "send", "place": row["id"], "guards": chosen(int(_most()))}), problem == "" and bool(guess["won"]), null, 170)
	go.name = "Send"
	go.disabled = problem != ""

var most_now: Callable
func _most() -> int:
	return int(most_now.call()) if most_now.is_valid() else 0
