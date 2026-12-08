extends RefCounted
const Ledger = preload("res://scripts/core/slice_inventory.gd")
const KINDS = ["wood","scrap","food"]
var ledger: Ledger
var config: Dictionary
var recruited := 0
var max_recruits := 6
var assignments := {}
var first_assigned := false
var last_result := ""
var targets := {"wood":28,"scrap":22,"food":10}
var guard_posts := {}
var health := {}

func _init(stock: Ledger, settings: Dictionary) -> void:
	ledger = stock
	config = settings
	recruited = int(settings["workers"]["initial"])
	max_recruits = int(settings["workers"].get("population_max", settings["workers"]["max"]))
	for i in range(recruited):
		assignments[i] = "idle"
		health[i]="healthy"

func assign(id: int, role: String) -> bool:
	if not is_healthy(id) or not ["idle","wood","scrap","food","guard","transporter","operator","builder","generalist","gatherer","maker"].has(role):
		last_result = "Invalid assignment."
		return false
	assignments[id] = role
	if role!="guard":
		guard_posts.erase(id)
	if KINDS.has(role) or role == "gatherer":
		first_assigned = true
	last_result = "Recruit %d assigned to %s." % [id+1,role]
	return true

## Recruit a survivor for goods (until wanderers arrive in M3). Rescues cost food only.
func recruit(rescue: bool = false) -> int:
	if living_count() >= max_recruits:
		last_result = "Population capacity reached."
		return -1
	var price_data: Dictionary = config["workers"]["recruit_cost"]
	var costs: Dictionary = {}
	for good in price_data:
		costs[good] = int(price_data[good])
	if rescue:
		costs = {"food": int(config["threats"]["rescue_food"])}
	if not ledger.transact(costs, {}):
		last_result = "Recruitment needs surplus food and wood."
		return -1
	var id := recruited
	for slot in range(recruited):
		if health.get(slot)=="dead":
			id=slot
			break
	if id==recruited:
		recruited += 1
	assignments[id] = "idle"
	health[id]="healthy"
	guard_posts.erase(id)
	last_result = "Recruit %d joined." % (id+1)
	return id

## A wanderer joins for free: housing (beds, supplies, food) decides when, never goods.
func arrive() -> int:
	if living_count() >= max_recruits:
		last_result = "Population capacity reached."
		return -1
	var id := recruited
	for slot in range(recruited):
		if health.get(slot) == "dead":
			id = slot
			break
	if id == recruited:
		recruited += 1
	assignments[id] = "idle"
	health[id] = "healthy"
	guard_posts.erase(id)
	last_result = "A wanderer joined."
	return id

func set_target(kind: String, amount: int) -> bool:
	if not KINDS.has(kind) or amount<0 or amount>ledger.storage_capacity:
		last_result="Target must be within shared storage capacity."
		return false
	targets[kind]=amount
	last_result="%s target %d." % [kind.capitalize(),amount]
	return true

func assign_guard(id: int, post: String, valid_posts: Array) -> bool:
	if not is_healthy(id) or not valid_posts.has(post):
		last_result="Choose an existing guard post."
		return false
	for other in guard_posts:
		if other!=id and guard_posts[other]==post:
			last_result="This post already has an assigned recruit."
			return false
	assignments[id]="guard"
	guard_posts[id]=post
	last_result="Recruit %d assigned to %s." % [id+1,post]
	return true

func is_healthy(id: int) -> bool:
	return health.get(id,"")=="healthy"

func healthy_count() -> int:
	return health.values().count("healthy")

func living_count() -> int:
	return recruited-health.values().count("dead")

func injured_count() -> int:
	return health.values().count("injured")

func set_casualty(id: int, status: String) -> bool:
	if not is_healthy(id) or not status in ["injured","dead"] or healthy_count()<=int(config["recovery"]["healthy_floor"]):
		return false
	health[id]=status
	assignments[id]="idle"
	guard_posts.erase(id)
	return true

func heal(id: int, alternative: bool=false) -> bool:
	if health.get(id)!="injured":
		last_result="No injury to treat."
		return false
	var cost: Dictionary={"wood":int(config["threats"]["heal_wood"])} if alternative else {"food":int(config["threats"]["heal_food"])}
	if not ledger.transact(cost,{}):
		last_result="Treatment needs surplus materials."
		return false
	health[id]="healthy"
	last_result="Recruit treated. Assign a new role."
	return true
