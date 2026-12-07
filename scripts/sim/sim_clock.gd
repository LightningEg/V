extends RefCounted
## Calendar in simulated time. Pure data: tick -> day -> season -> year.
## Never reads wall-clock time; only advance() moves it.
var step_seconds := 0.1
var ticks_per_day := 600
var days_per_season := 3
var season_names: Array = ["spring", "summer", "autumn", "winter"]
var ticks := 0

func configure(clock_cfg: Dictionary) -> void:
	step_seconds = float(clock_cfg["fixed_step"])
	ticks_per_day = int(roundf(float(clock_cfg["day_seconds"]) / step_seconds))
	days_per_season = int(clock_cfg["days_per_season"])
	season_names = clock_cfg["seasons"].duplicate()

func advance(count: int = 1) -> void:
	ticks += maxi(count, 0)

func day_index() -> int:
	return ticks / ticks_per_day

func days_per_year() -> int:
	return days_per_season * season_names.size()

func day_of_year() -> int:
	return day_index() % days_per_year()

func year() -> int:
	return day_index() / days_per_year()

func season_index() -> int:
	return day_of_year() / days_per_season

func season() -> String:
	return str(season_names[season_index()])

func seconds() -> float:
	return float(ticks) * step_seconds

func snapshot() -> Dictionary:
	return {"ticks": ticks}

func restore(data: Dictionary) -> bool:
	var value: Variant = data.get("ticks")
	if not value is int or int(value) < 0:
		return false
	ticks = int(value)
	return true

func describe() -> Dictionary:
	return {"tick": ticks, "day": day_index() + 1, "season": season(), "year": year() + 1, "day_of_year": day_of_year() + 1}
