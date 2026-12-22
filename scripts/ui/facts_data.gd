extends RefCounted
## Facts sheet models (M2-09, U28): Numbers and Storage, built only from sim snapshots. Every row carries
## the field it came from and where tapping it leads: a point to look at, or the tab that owns it.
const ReleaseGate = preload("res://scripts/core/release_gate.gd")

static func source_point(sim, good: String) -> Vector3:
	for id in sim.station_ids():
		var st = sim.stations[id]
		if st.recipe_out.has(good):
			return st.point
	for row in sim.facts.field_rows():
		if str(row["kind"]) == good:
			return row["point"]
	return sim.settlement.HQ

## Numbers: a row per good that is stored, made or used (no zero rows), the wood split, and the jobs.
static func numbers(sim) -> Dictionary:
	var goods: Array = []
	for r in sim.facts.rows():
		var good := str(r["good"])
		if int(r["stock"]) <= 0 and float(r["made_per_day"]) <= 0.0 and float(r["used_per_day"]) <= 0.0:
			continue
		# Stage 2 (owner Q3): a V2 good waits for its tier unless the town already holds some.
		if not ReleaseGate.good_shown(sim, good):
			continue
		goods.append({"good": good, "stock": int(r["stock"]), "made": float(r["made_per_day"]), "used": float(r["used_per_day"]), "cover_days": float(r["cover_days"]), "trip_seconds": float(r["trip_seconds"]), "point": source_point(sim, good), "open": ""})
	var split: Dictionary = sim.facts.wood_split()
	var jobs: Array = []
	var activity: Dictionary = sim.jobs_activity()
	for job in activity:
		var a: Dictionary = activity[job]
		if int(a["people"]) <= 0:
			continue
		jobs.append({"job": job, "people": int(a["people"]), "working": float(a["working"]), "walking": float(a["walking"]), "waiting": float(a["waiting"]), "reason": str(a["top_reason"]), "open": "faction"})
	return {"goods": goods, "wood_split": split if int(split["total"]) > 0 else {}, "jobs": jobs}

## Storage: used/limit, the top 3 goods, the stock limits, and whether gatherers are blocked.
static func storage(sim) -> Dictionary:
	var ledger = sim.inventory
	var stock: Dictionary = ledger.stock_snapshot()
	var goods: Array = stock.keys()
	goods.sort_custom(func(a, b): return int(stock[a]) > int(stock[b]) or (int(stock[a]) == int(stock[b]) and str(a) < str(b)))
	var top: Array = []
	for g in goods.slice(0, 3):
		if int(stock[g]) > 0:
			top.append({"good": str(g), "amount": int(stock[g]), "point": sim.settlement.HQ})
	var limits: Array = []
	var board = sim.job_board
	var limit_goods: Array = board.max_stock.keys()
	for g in board.min_stock:
		if not limit_goods.has(g):
			limit_goods.append(g)
	limit_goods.sort()
	for g in limit_goods:
		var limit: int = board.effective_limit(str(g))
		limits.append({"good": str(g), "limit": limit, "auto": board.is_auto(str(g)), "stock": int(stock.get(g, 0)), "reached": limit >= 0 and int(stock.get(g, 0)) >= limit, "point": source_point(sim, str(g))})
	var used: int = ledger.stock_total()
	var cap: int = ledger.storage_capacity
	return {"used": used, "capacity": cap, "full": used >= cap, "top": top, "limits": limits}

## "3 days left" when a good is running out (less than this many days stored), else "".
const LOW_DAYS := 3.0

static func short_line(row: Dictionary) -> String:
	if float(row["used"]) <= float(row["made"]) or float(row["cover_days"]) >= LOW_DAYS or float(row["cover_days"]) < 0.0:
		return ""
	var days := float(row["cover_days"])
	return "gone today" if days < 1.0 else "%d day%s left" % [int(days), "" if int(days) == 1 else "s"]

## A job's day in a few words: "72% working", and the reason when it mostly waits.
static func job_line(row: Dictionary) -> String:
	var text := "%d%% working" % roundi(float(row["working"]) * 100.0)
	if str(row["reason"]) != "" and float(row["waiting"]) >= 0.2:
		text += " · waits: %s" % str(row["reason"])
	return text
