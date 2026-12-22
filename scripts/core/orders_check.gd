extends RefCounted
## Checks the "orders" block of data/trade.json when the content loads ("" = fine).

static func problem(content: Dictionary) -> String:
	var data: Variant = content["trade"].get("orders")
	if not data is Dictionary or not data.get("types") is Dictionary or not data.get("gifts_def") is Dictionary:
		return "trade.orders: needs types and gifts_def"
	for key in ["worth", "gifts"]:
		if not data.get(key) is Array or data[key].size() != 3 or data[key].any(func(v): return not _number(v) or int(v) < 1):
			return "trade.orders.%s: three amounts, one for each friendship level" % key
	for key in ["pay", "friendship", "main_share", "credit_floor", "min_units", "max_units", "swap_days"]:
		if not _number(data.get(key)) or float(data[key]) <= 0.0:
			return "trade.orders.%s: must be above 0" % key
	for key in ["worth_step", "worth_step_max"]:
		if not _number(data.get(key)) or float(data[key]) < 0.0:
			return "trade.orders.%s: must not be below 0" % key
	if int(data["min_units"]) > int(data["max_units"]) or int(data["max_units"]) > 999 or float(data["main_share"]) >= 1.0 or float(data["credit_floor"]) > 1.0:
		return "trade.orders: units or shares out of range"
	for kind in data["gifts_def"]:
		var gift: Variant = data["gifts_def"][kind]
		if not gift is Dictionary or not gift.get("name") is String or not Color.html_is_valid(str(gift.get("color", ""))):
			return "trade.orders.gifts_def.%s: name and color" % str(kind)
	var ledger := {}
	for g in content["goods"]["goods"]:
		if bool(g.get("ledger", false)):
			ledger[str(g["id"])] = true
	for n in content["neighbors"]["neighbors"]:
		if not data["types"].has(str(n["type"])):
			return "trade.orders: %s has no order row" % str(n["id"])
	for type in data["types"]:
		var row: Variant = data["types"][type]
		if not content["trade"]["types"].has(type) or not row is Dictionary or not data["gifts_def"].has(str(row.get("gift", ""))):
			return "trade.orders.types.%s: a village type with a known gift" % str(type)
		if not row.get("goods") is Array:
			return "trade.orders.types.%s: goods" % str(type)
		var sold: Array = content["trade"]["types"][type]["sells"].keys()
		for n in content["neighbors"]["neighbors"]:
			if str(n["type"]) == str(type):
				sold += n["sells"].keys()
		var always := 0
		var seen := {}
		for entry in row["goods"]:
			var good := str(entry.get("good", "")) if entry is Dictionary else str(entry)
			if not ledger.has(good) or seen.has(good) or sold.has(good):
				return "trade.orders.types.%s: %s must be a stored good they do not sell" % [str(type), good]
			seen[good] = true
			if not entry is Dictionary or not bool(entry.get("made_only", false)):
				always += 1
		if always == 0:
			return "trade.orders.types.%s: needs a good that is always possible" % str(type)
	return ""

static func _number(v: Variant) -> bool:
	return v is int or v is float
