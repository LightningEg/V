extends "res://scripts/ui/v2_sheet.gd"
## V2 "Market" sheet (≡ → More → Market): the Trading post's lists, coin floor, route risk and the
## villages you know. Traders (people, Trade sheet) run the routes; there are no carts.
##   * Lists: per good — sell above a line, or buy when below a line up to an amount — with a price
##     rule (any / fair / high when selling, any / fair / cheap when buying). Visiting traders trade by
##     these lists; Traders on routes obey a list's price rule for that good.
##   * Coin floor: Traders and visitors never spend below it.
##   * Routes beyond the valley: risk per trip and escorts (each halves it, two make it safe).
##   * Villages: type, level, friendship, what they want; Friendly villages sell their blueprints.
## Every change goes through the sim command {cmd:"market", ...}.
var summary: Label
var floor_label: Label
var carts_box: VBoxContainer
var good_button: Button
var mode_button: Button
var rule_button: Button
var keep_label: Label
var below_label: Label
var upto_label: Label
var save_button: Button
var rules_box: VBoxContainer
var villages_box: VBoxContainer
var log_label: Label
## Form state.
var good_pick := 0
var form_mode := "sell"
var form_rule := "any"
var form_keep := 20
var form_below := 10
var form_upto := 30
var _floor := 0
var _goods: Array = []
var _carts_key := ""
var _rules_key := ""
var _villages_key := ""
var _sim_ref: WeakRef

func _ready() -> void:
	_build("MARKET")
	summary = _label(column, "", 15)
	_heading(column, "COIN FLOOR")
	floor_label = _stepper(column, func(d): command.emit({"cmd": "market", "action": "floor", "value": maxi(0, _floor + d)}), 10)
	_heading(column, "ROUTES BEYOND THE VALLEY")
	carts_box = VBoxContainer.new()
	carts_box.add_theme_constant_override("separation", 4)
	column.add_child(carts_box)
	_heading(column, "WHAT TO TRADE")
	rules_box = VBoxContainer.new()
	rules_box.add_theme_constant_override("separation", 4)
	column.add_child(rules_box)
	good_button = _button(column, "", func(): good_pick += 1; _load_rule())
	mode_button = _button(column, "", _next_mode)
	keep_label = _stepper(column, func(d): form_keep = clampi(form_keep + d, 0, 9999), 5)
	below_label = _stepper(column, func(d): form_below = clampi(form_below + d, 0, 9999); form_upto = maxi(form_upto, form_below), 5)
	upto_label = _stepper(column, func(d): form_upto = clampi(form_upto + d, form_below, 9999), 5)
	rule_button = _button(column, "", _next_rule)
	save_button = _button(column, "Save this line", _save_rule)
	_make_message()
	_heading(column, "VILLAGES")
	villages_box = VBoxContainer.new()
	villages_box.add_theme_constant_override("separation", 6)
	column.add_child(villages_box)
	_heading(column, "LATELY")
	log_label = _label(column, "", 14)

func _current_good() -> String:
	return "" if _goods.is_empty() else str(_goods[good_pick % _goods.size()])

func _next_mode() -> void:
	form_mode = {"off": "sell", "sell": "buy", "buy": "off"}[form_mode]
	form_rule = "any"

func _next_rule() -> void:
	var rules: Array = ["any", "fair", "high"] if form_mode == "sell" else ["any", "fair", "cheap"]
	form_rule = rules[(rules.find(form_rule) + 1) % rules.size()]

## Load the saved line of the picked good into the form.
func _load_rule() -> void:
	var sim = _sim_ref.get_ref() if _sim_ref != null else null
	if sim == null:
		return
	var r: Dictionary = sim.trade_post.rule_of(_current_good())
	form_mode = str(r["mode"]) if str(r["mode"]) != "off" else "sell"
	form_rule = str(r["rule"])
	if int(r["keep"]) > 0:
		form_keep = int(r["keep"])
	if int(r["below"]) > 0:
		form_below = int(r["below"])
	if int(r["upto"]) > 0:
		form_upto = int(r["upto"])

func edit(good: String) -> void:
	var at := _goods.find(good)
	if at >= 0:
		good_pick = at
		_load_rule()

func _save_rule() -> void:
	var good := _current_good()
	if good != "":
		command.emit({"cmd": "market", "action": "rule", "good": good, "mode": form_mode, "keep": form_keep, "below": form_below, "upto": form_upto, "rule": form_rule})

static func rule_line(good: String, r: Dictionary) -> String:
	match str(r["mode"]):
		"sell":
			return "Sell %s above %d · %s price" % [_good(good), int(r["keep"]), {"any": "any", "fair": "fair+", "high": "high"}[str(r["rule"])]]
		"buy":
			return "Buy %s below %d, up to %d · %s price" % [_good(good), int(r["below"]), int(r["upto"]), {"any": "any", "fair": "fair or cheap", "cheap": "cheap"}[str(r["rule"])]]
	return "%s: not traded" % _good(good)

func refresh(world, show_panel: bool) -> void:
	panel.visible = show_panel
	if not show_panel:
		return
	var sim = world.sim
	_sim_ref = weakref(sim)
	var post = sim.trade_post
	var nb = sim.neighbors
	_floor = post.coin_floor
	_goods = sim.inventory.KINDS.duplicate()
	var slots: int = nb.trade_slots()
	if slots == 0:
		summary.text = "%d coins. Build a Trading post (Build tab): Traders run routes from it, and Friendly villages send visitors who trade by these lists." % nb.coins
	else:
		summary.text = "%d coins · %d to spend above the floor · routes %d/%d · %d visitor%s in town." % [nb.coins, post.budget(), nb.trade_routes_used(), slots, post.visitors.size(), "" if post.visitors.size() == 1 else "s"]
	floor_label.text = "keep %d coins" % _floor
	_refresh_carts(sim)
	_refresh_rules(sim)
	var good := _current_good()
	good_button.text = "Good: %s (have %d)" % [_good(good), sim.inventory.available(good) if good != "" else 0]
	mode_button.text = {"off": "Do not trade it", "sell": "Sell it", "buy": "Buy it"}[form_mode]
	keep_label.get_parent().visible = form_mode == "sell"
	keep_label.text = "keep %d" % form_keep
	below_label.get_parent().visible = form_mode == "buy"
	below_label.text = "when below %d" % form_below
	upto_label.get_parent().visible = form_mode == "buy"
	upto_label.text = "up to %d" % form_upto
	rule_button.visible = form_mode != "off"
	rule_button.text = "Price: %s" % ({"any": "any price", "fair": "fair or better", "high": "high only", "cheap": "cheap only"}[form_rule])
	_refresh_villages(sim)
	log_label.text = _tail(post.log_lines, 5) if not post.log_lines.is_empty() else "Nothing traded yet."

func _refresh_carts(sim) -> void:
	var nb = sim.neighbors
	var post = sim.trade_post
	var rows: Array = []
	for r in nb.routes:
		var far := false
		for st in r["stops"]:
			if str(st["village"]) != "" and post.rings(str(st["village"])) > 0:
				far = true
		if far:
			rows.append({"id": int(r["id"]), "text": nb.route_sentence(r), "risk": post.route_risk(r), "base": 0.0, "escorts": post.escorts_of(int(r["id"])).size()})
	var key := str(rows) + str(sim.army.ready_ids()) + str(post.loads_lost)
	if key == _carts_key:
		return
	_carts_key = key
	_clear(carts_box)
	if rows.is_empty():
		_label(carts_box, "Routes inside the valley are safe: Traders walk around nests. A stop beyond the valley (a frontier village or your own land there) is a trip away with some risk; escorts make it safer.", 14)
	for r in rows:
		var id := int(r["id"])
		var text := "%s
escorts %d · %s" % [str(r["text"]), int(r["escorts"]), ("risk %s a trip" % _pct(float(r["risk"]))) if float(r["risk"]) > 0.0 else "safe"]
		_label(carts_box, text, 14)
		var row := _row(carts_box)
		_small(row, "Escort −", func(): command.emit({"cmd": "market", "action": "escort", "route": id, "fighters": _escorts(sim, id, -1)}), 110)
		_small(row, "Escort +", func(): command.emit({"cmd": "market", "action": "escort", "route": id, "fighters": _escorts(sim, id, 1)}), 110)
	if int(post.loads_lost) > 0:
		_label(carts_box, "Loads lost so far: %d (the Traders always came home)." % int(post.loads_lost), 14)

## The route's escort list with one more ready fighter, or one fewer.
static func _escorts(sim, route_id: int, change: int) -> Array:
	var ids: Array = (sim.trade_post.escorts_of(route_id) as Array).duplicate()
	if change < 0:
		if not ids.is_empty():
			ids.pop_back()
	else:
		var ready: Array = sim.army.ready_ids()
		if not ready.is_empty():
			ids.append(ready[0])
	return ids

func _refresh_rules(sim) -> void:
	var lists: Dictionary = sim.trade_post.lists
	var key := str(lists)
	if key == _rules_key:
		return
	_rules_key = key
	_clear(rules_box)
	if lists.is_empty():
		_label(rules_box, "No lines yet: pick a good below, choose sell or buy, then Save.", 14)
	var goods: Array = lists.keys()
	goods.sort()
	for g in goods:
		var row := _row(rules_box)
		_label(row, rule_line(str(g), lists[g]), 14)
		var good := str(g)
		_small(row, "Edit", func(): edit(good), 64)

func _refresh_villages(sim) -> void:
	var nb = sim.neighbors
	var rows: Array = nb.village_rows()
	var key := str(rows) + str(nb.coins) + str(sim.settlement.blueprints)
	if key == _villages_key:
		return
	_villages_key = key
	_clear(villages_box)
	if rows.is_empty():
		_label(villages_box, "No villages yet. Walk the valley or send an expedition (Explore).", 14)
	for r in rows:
		var id := str(r["id"])
		var text := "%s · %s, level %d\n%s" % [str(r["name"]), str(r["type_name"]), int(r["level"]), str(r["friend"])]
		if not bool(r["opened"]):
			text += "\nNot opened yet: %s" % ("visit the stall" if bool(r["valley"]) else "send an expedition there")
		text += "\nSells: %s\nWants: %s" % [", ".join((r["sells"] as Array).map(func(g): return _good(str(g)))), ", ".join((r["wants"] as Array).map(func(g): return _good(str(g))))]
		text += "\n%s" % ("in the valley" if bool(r["valley"]) else "%.0f sections away" % float(r["distance"]))
		if int(r["growth_to_next"]) > 0:
			text += " · grows after %d more coins of what they want" % int(r["growth_to_next"])
		_label(villages_box, text, 14)
		for bp in r["blueprints"]:
			if bool(bp["owned"]):
				continue
			var building := str(bp["kind"])
			var btn := _button(villages_box, "Blueprint: %s (%d coins)" % [_good(building), int(bp["price"])], func(): command.emit({"cmd": "market", "action": "blueprint", "village": id, "building": building}))
			var problem := str(bp["problem"])
			btn.disabled = problem != ""
			btn.tooltip_text = problem
			if problem != "":
				btn.text += " — " + problem
