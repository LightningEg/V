extends RefCounted
## Calendar in simulated time. Pure data: tick -> day -> season -> year.
## Never reads wall-clock time; only advance() moves it.
var step_seconds := 0.1
var ticks_per_day := 1200
var daylight_ticks := 900
var days_per_season := 3
## Days in each season (spring 3, summer 3, autumn 2, winter 3: an 11-day year).
var season_days: Array = [3, 3, 2, 3]:
	set(value):
		season_days = value
		_by_day.clear()
		_cold_day = -1
## Day -> index of its season, kept: this is asked more than a hundred times in every step.
var _by_day := {}
var _cold_day := -1
var _cold := 0
var season_names: Array = ["spring", "summer", "autumn", "winter"]
var ticks := 0

func configure(clock_cfg: Dictionary) -> void:
	step_seconds = float(clock_cfg["fixed_step"])
	ticks_per_day = int(roundf(float(clock_cfg["day_seconds"]) / step_seconds))
	days_per_season = int(clock_cfg["days_per_season"])
	daylight_ticks = int(roundf(float(clock_cfg["daylight_seconds"]) / step_seconds))
	season_days = []
	for count in clock_cfg["season_days"]:
		season_days.append(int(count))
	_by_day.clear()
	_cold_day = -1
	season_names = clock_cfg["seasons"].duplicate()

func advance(count: int = 1) -> void:
	ticks += maxi(count, 0)

func day_index() -> int:
	return ticks / ticks_per_day

func days_per_year() -> int:
	var total := 0
	for count in season_days:
		total += int(count)
	return total

func day_of_year() -> int:
	return day_index() % days_per_year()

func year() -> int:
	return day_index() / days_per_year()

## Season of any absolute day index (forecasts use the next day).
func season_index_at(day: int) -> int:
	var kept: int = _by_day.get(day, -1)
	if kept < 0:
		if _by_day.size() > 400:
			_by_day.clear()
		kept = _season_index_at(day)
		_by_day[day] = kept
	return kept

func _season_index_at(day: int) -> int:
	var in_year := day % days_per_year()
	var passed := 0
	for i in range(season_days.size()):
		passed += int(season_days[i])
		if in_year < passed:
			return i
	return season_days.size() - 1

func season_index() -> int:
	return season_index_at(day_index())

func season_at(day: int) -> String:
	return str(season_names[season_index_at(day)])

## 2 when it is winter today, plus 1 when it is winter today or tomorrow (kept for the day).
func cold() -> int:
	var day := day_index()
	if day != _cold_day:
		_cold_day = day
		_cold = (2 if season_at(day) == "winter" else 0)
		if _cold > 0 or season_at(day + 1) == "winter":
			_cold += 1
	return _cold

func season() -> String:
	return season_at(day_index())

## Tick within the current day (0 = dawn). Daylight is the first `daylight_ticks`.
func tick_of_day() -> int:
	return ticks % ticks_per_day

func is_night() -> bool:
	return tick_of_day() >= daylight_ticks

## 0..1 through the night (0 during the day).
func night_progress() -> float:
	if not is_night():
		return 0.0
	return clampf(float(tick_of_day() - daylight_ticks) / float(ticks_per_day - daylight_ticks), 0.0, 1.0)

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
	return {"tick": ticks, "day": day_index() + 1, "season": season(), "year": year() + 1, "day_of_year": day_of_year() + 1, "night": is_night()}
